--!strict
-- CodeService: reward codes (2026-11-06, the "cops reward timer + community + crew" local copy; user: "add a section
-- in bottom of settings for "Codes" make it say Join Community for Reward Codes!"). SETTINGS > CODES sends
-- RedeemCode(text) (Net function) and gets { ok = true, cash?, crate?, crates? } or
-- { ok = false, why = "invalid" | "used" | "expired" | "try" }.
-- The codes: ServerScriptService.Lib.RewardCodes (server only). One use per player: profile.codes = { [CODE] =
-- os.time() } (sanitized here). A live profile that did not load from the store (a temporary session) can't redeem:
-- it would not be saved, so the code could be used again. Cash goes through DataService:addCash as it is (no
-- cash-pass multiplier, like the FREE REWARD); crates through ShopService:giveCrate.
-- Studio checks: CodeService.debugCodes = { CODE = row } replaces the table in Studio.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local CodeConfig = require(Shared:WaitForChild("CodeConfig"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local RewardCodes = require(script.Parent.Parent:WaitForChild("Lib"):WaitForChild("RewardCodes"))

local CodeService = {}
CodeService.debugCodes = nil :: { [string]: any }?

local MAX_KEPT = 300 -- used codes remembered per profile (oldest dropped past this)

local busy: { [Player]: boolean } = {}

local function codes(): { [string]: any }
	if RunService:IsStudio() and CodeService.debugCodes then
		return CodeService.debugCodes
	end
	return RewardCodes :: any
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
	if type(profile.codes) ~= "table" then
		profile.codes = {}
	end
	if profile.codes[code] then
		return { ok = false, why = "used" }
	end
	busy[player] = true
	profile.codes[code] = os.time() -- marked used before anything is given (never twice)
	local cash = math.floor(math.clamp(tonumber(row.cash) or 0, 0, 1e7))
	local crate = if type(row.crate) == "string" then row.crate else nil
	local crates = if crate then math.clamp(math.floor(tonumber(row.crates) or 1), 1, 50) else nil
	local ok, err = pcall(function()
		if cash > 0 then
			DataService:addCash(player, cash, "Code")
		end
		if crate then
			local found, ShopService = pcall(require, script.Parent:FindFirstChild("ShopService") :: any)
			if found and type(ShopService) == "table" and ShopService.giveCrate then
				ShopService:giveCrate(player, crate, crates)
			end
		end
		DataService:push(player)
	end)
	busy[player] = nil
	if not ok then
		warn("[CodeService] giving", code, err)
	end
	task.spawn(function()
		pcall(DataService.saveNow, DataService, player)
	end)
	return { ok = true, cash = if cash > 0 then cash else nil, crate = crate, crates = crates }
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
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		busy[p] = nil
	end)
end

return CodeService
