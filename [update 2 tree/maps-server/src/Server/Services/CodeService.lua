--!strict
-- CodeService: reward codes (2026-11-06, the "cops reward timer + community + crew" local copy; user: "add a section
-- in bottom of settings for "Codes" make it say Join Community for Reward Codes!"). SETTINGS > CODES sends
-- RedeemCode(text) (Net function) and gets { ok = true, gave = { ... }, cash?, crate?, crates? } or
-- { ok = false, why = "invalid" | "used" | "expired" | "try" }.
--   gave (2026-11-07, the first real codes): what was given, in order: { kind = "cash", n }, { kind = "crate", id, n } per crate
--   kind, { kind = "boost", mult, seconds }, { kind = "item", slot, id }. cash / crate / crates (the one crate kind) stay for older
--   callers.
-- The codes: ServerScriptService.Lib.RewardCodes (server only; its header has the row format). One use per player: profile.codes =
-- { [CODE] = os.time() } (sanitized here), marked before anything is given. A live profile that did not load from the store (a
-- temporary session) can't redeem: it would not be saved, so the code could be used again. Cash goes through DataService:addCash as
-- it is (no cash-pass or boost multiplier, like the FREE REWARD); crates through ShopService:giveCrate (into the inventory: the
-- shop's OPEN); a timed cash boost through CashBoostService:give; items straight into profile.owned (not equipped).
-- NEVER a free Premium crate (user, 2026-11-07: "we should NEVER give premium crates for free"): a row that names a crate only a
-- Robux purchase may give (ProgressConfig.neverFree: Premium) is refused whole, INVALID CODE, nothing given or marked used, a warn
-- in the log; ShopService:giveCrate refuses it too, whoever asks.
-- The client shows what a code gave in Admin Abuse's escape reward popup (UI/AdminRunResults.showRewards, from SettingsPanel).
-- Also (2026-11-07): Lib/OwnerGrants, items named accounts own on every join (Cedar_RB: the two Admin Blue items), given here as
-- each profile loads.
-- Studio checks: CodeService.debugCodes = { CODE = row } replaces the table in Studio.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local CodeConfig = require(Shared:WaitForChild("CodeConfig"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Lib = script.Parent.Parent:WaitForChild("Lib")
local RewardCodes = require(Lib:WaitForChild("RewardCodes"))

local CodeService = {}
CodeService.debugCodes = nil :: { [string]: any }?

local MAX_KEPT = 300 -- used codes remembered per profile (oldest dropped past this)

local busy: { [Player]: boolean } = {}

-- Optional modules (nil where they aren't there: a check's stand-in world has only what it needs).
local function optional(parent: Instance, name: string): any
	local m = parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: any)
	return if ok and type(mod) == "table" then mod else nil
end
local function service(name: string): any
	return optional(script.Parent, name)
end

local function codes(): { [string]: any }
	if RunService:IsStudio() and CodeService.debugCodes then
		return CodeService.debugCodes
	end
	return RewardCodes :: any
end

-- A crate only a Robux purchase may give (ProgressConfig.neverFree: Premium; "Premium" itself if ProgressConfig can't be read).
local function neverFree(id: any): boolean
	local PC = optional(Shared, "ProgressConfig")
	if PC and type(PC.neverFree) == "function" then
		return PC.neverFree(id) == true
	end
	return id == "Premium"
end

-- Does this row name a crate that is never free (a mistake in RewardCodes: the whole code is refused)?
local function namesNeverFree(row: any): boolean
	if type(row.crates) == "table" then
		for id in row.crates do
			if neverFree(id) then
				return true
			end
		end
	end
	return type(row.crate) == "string" and neverFree(row.crate)
end

-- The crate kinds of a row, in the shop's order: crates = { Street = 3, Pro = 1 } (or the first format: crate = "Street",
-- crates = 2). Each 1 .. 50; ids the game doesn't know, and crates that are never free, are left out.
local function crateRows(row: any): { { id: string, n: number } }
	local PC = optional(Shared, "ProgressConfig")
	local known = PC and PC.Crates
	local out = {}
	local function add(id: any, n: any)
		local count = tonumber(n)
		if type(id) == "string" and count and count >= 1 and (not known or known[id] ~= nil) and not neverFree(id) then
			table.insert(out, { id = id, n = math.clamp(math.floor(count), 1, 50) })
		end
	end
	if type(row.crates) == "table" then
		for id, n in row.crates do
			add(id, n)
		end
	elseif type(row.crate) == "string" then
		add(row.crate, row.crates or 1)
	end
	local order = PC and PC.CrateOrder or {}
	table.sort(out, function(a, b)
		local ia, ib = table.find(order, a.id) or 99, table.find(order, b.id) or 99
		return if ia ~= ib then ia < ib else a.id < b.id
	end)
	return out
end

-- The items of a row: items = { { slot, id }, ... } (Config.Cosmetics; ones the game doesn't know are left out).
local function itemRows(row: any): { { slot: string, id: string } }
	local Config = optional(Shared, "Config")
	local out = {}
	if type(row.items) == "table" then
		for _, it in row.items do
			local slot, id = type(it) == "table" and it[1], type(it) == "table" and it[2]
			if type(slot) == "string" and type(id) == "string" and (not Config or Config.findCosmetic(slot, id) ~= nil) then
				table.insert(out, { slot = slot, id = id })
			end
		end
	end
	return out
end

-- An item into the profile's owned list (not equipped).
local function own(profile: any, slot: string, id: string)
	if type(profile.owned) ~= "table" then
		profile.owned = {}
	end
	local owned = profile.owned[slot]
	if type(owned) ~= "table" then
		owned = {}
		profile.owned[slot] = owned
	end
	owned[id] = true
end

local function redeem(player: Player, text: string): any
	local profile = DataService:get(player)
	if not profile or busy[player] then
		return { ok = false, why = "try" }
	end
	if not RunService:IsStudio() and not DataService:isPersistent(player) then
		return { ok = false, why = "try" }
	end
	local code = CodeConfig.normalize(text)
	local row = code and codes()[code :: string]
	if not code or type(row) ~= "table" then
		return { ok = false, why = "invalid" }
	end
	if type(row.expires) == "number" and os.time() > row.expires then
		return { ok = false, why = "expired" }
	end
	if namesNeverFree(row) then
		warn("[CodeService] code", code, "names a crate that is never free (Premium: only a Robux purchase gives one): refused, nothing given")
		return { ok = false, why = "invalid" }
	end
	if type(profile.codes) ~= "table" then
		profile.codes = {}
	end
	if profile.codes[code] then
		return { ok = false, why = "used" }
	end
	busy[player] = true
	profile.codes[code] = os.time() -- marked used before anything is given (never twice)
	local gave = {}
	local function give(what: string, fn: () -> boolean?, entry: any)
		local ok, res = pcall(fn)
		if ok and res ~= false then
			table.insert(gave, entry)
		elseif not ok then
			warn("[CodeService] giving", code, what, res)
		end
	end
	local cash = math.floor(math.clamp(tonumber(row.cash) or 0, 0, 1e7))
	if cash > 0 then
		give("cash", function()
			DataService:addCash(player, cash, "Code")
			return true
		end, { kind = "cash", n = cash })
	end
	local crates = crateRows(row)
	if #crates > 0 then
		local Shop = service("ShopService")
		for _, c in crates do
			if Shop and Shop.giveCrate then
				give("crate " .. c.id, function()
					return Shop:giveCrate(player, c.id, c.n) ~= false -- (false: ShopService refused it)
				end, { kind = "crate", id = c.id, n = c.n })
			end
		end
	end
	local b = row.boost
	if type(b) == "table" then
		local Boost = service("CashBoostService")
		local mult, seconds = tonumber(b.mult), tonumber(b.seconds)
		if Boost and Boost.give and mult and seconds then
			give("boost", function()
				return Boost:give(player, mult, seconds)
			end, { kind = "boost", mult = mult, seconds = math.floor(seconds) })
		end
	end
	for _, it in itemRows(row) do
		give("item " .. it.slot .. "." .. it.id, function()
			own(profile, it.slot, it.id)
			return true
		end, { kind = "item", slot = it.slot, id = it.id })
	end
	pcall(DataService.push, DataService, player)
	busy[player] = nil
	task.spawn(function()
		pcall(DataService.saveNow, DataService, player)
	end)
	local out: { [string]: any } = { ok = true, gave = gave }
	local crateN = 0
	for _, g in gave do
		if g.kind == "cash" then
			out.cash = g.n
		elseif g.kind == "crate" then
			crateN += 1
			out.crate, out.crates = g.id, g.n
		end
	end
	if crateN ~= 1 then
		out.crate, out.crates = nil, nil -- (the first answer's fields: one crate kind only)
	end
	return out
end

-- Lib/OwnerGrants: the items this account owns on every join (none for everyone else).
local function ownerGrant(player: Player, profile: any)
	local grants = optional(Lib, "OwnerGrants")
	local list = grants and grants[player.UserId]
	if type(list) ~= "table" or type(profile) ~= "table" then
		return
	end
	local Config = optional(Shared, "Config")
	local changed = false
	for _, g in list do
		local slot, id = type(g) == "table" and g[1], type(g) == "table" and g[2]
		if type(slot) == "string" and type(id) == "string" and (not Config or Config.findCosmetic(slot, id) ~= nil) then
			local owned = type(profile.owned) == "table" and profile.owned[slot]
			if not (type(owned) == "table" and owned[id] == true) then
				own(profile, slot, id)
				changed = true
			end
		end
	end
	if changed then
		pcall(DataService.push, DataService, player)
	end
end

function CodeService:Init()
	DataService:addSanitizer(function(profile, raw)
		local out, list = {}, {}
		if type(raw) == "table" and type(raw.codes) == "table" then
			for k, v in raw.codes do
				if type(k) == "string" and #k <= CodeConfig.MaxLength and type(v) == "number" and v == v then
					table.insert(list, { k = k, v = v })
				end
			end
		end
		table.sort(list, function(a, b)
			return a.v > b.v
		end)
		for i = 1, math.min(#list, MAX_KEPT) do
			out[list[i].k] = list[i].v
		end
		profile.codes = out
	end, "CodeService")
	Net.handle("RedeemCode", redeem)
end

function CodeService:Start()
	Players.PlayerRemoving:Connect(function(p)
		busy[p] = nil
	end)
	DataService:OnProfileReady(ownerGrant)
	for _, p in Players:GetPlayers() do
		local profile = DataService:get(p)
		if profile then
			ownerGrant(p, profile)
		end
	end
end

return CodeService
