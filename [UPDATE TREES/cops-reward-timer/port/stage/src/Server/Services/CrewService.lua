--!strict
-- CrewService: crews and the TOP GANGS board (2026-11-06, the "cops reward timer + community + crew" local copy;
-- Shared/CrewConfig has the rules and the user's words). The server side of UI/CrewPanel:
--   CrewCreate(name, tag) / CrewJoin(code) / CrewLeave() / CrewInfo() / CrewTop()   (Net functions)
-- Each answers { ok = true, crew = snapshot? } or { ok = false, why = ... } (CrewTop: { ok, rows, mine }).
--   why: "name" / "tag" (break the rules), "filtered" (Roblox's text filter would hide part of it), "taken" (another
--   crew has that name), "code" (no crew with that invite code), "full", "increw" (leave yours first), "nocrew",
--   "cash", "try" (a store / filter error or a temporary profile: try again), "busy".
-- snapshot = { id, name, tag, code, owner, total, max, count, members = { { id, name, display, best, owner } } }
-- (members by Best Chase, best first).
-- Data: profile.crew = the crew's id (sanitized here); the crews in Lib/CrewStore (every server sees the same).
-- Player attributes: CrewId, CrewName, CrewTag (the panel, the names). Names: while in a crew the character's
-- Humanoid.DisplayName is "[TAG] DisplayName" (the name Roblox draws over the character, seen by everyone);
-- CarVisualController puts the same tag on the floating name over the car (from CrewTag).
-- Best Chase: the crew record keeps each member's (b); a change (player attribute BestChase, DataService:push) goes
-- in CrewConfig.SyncDelay s later, and the crew's total (the sum) goes on the board. A profile whose crew is gone,
-- or that the crew no longer lists, is cleared as it loads.
-- Studio checks: CrewService.debug (filter override, clock), CrewService:state().
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local CrewConfig = require(Shared:WaitForChild("CrewConfig"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local CrewStore = require(script.Parent.Parent:WaitForChild("Lib"):WaitForChild("CrewStore"))

local CrewService = {}

-- Studio checks: filter = function(text) -> true | false | nil (nil = a filter error), replaces Roblox's filter
CrewService.debug = { filter = nil :: ((string) -> boolean?)? }

local INFO_FRESH = 10 -- s the panel's CrewInfo answers from the server's last read of the crew

type Rec = { [string]: any }

local mine: { [Player]: Rec } = {} -- the crew record as last read / written for this player
local mineAt: { [Player]: number } = {}
local busy: { [Player]: boolean } = {}
local syncDue: { [Player]: number } = {}
local info: { [string]: { name: string, tag: string, n: number, at: number } } = {}
local top = { at = -math.huge, rows = {} :: { any }, loading = false }
-- a crew made, joined or left here: the next CrewTop reads the board again (the player sees their crew on it at once;
-- other servers see it within Top.Refresh)
local function topStale()
	top.at = -math.huge
end

local function fail(why: string): any
	return { ok = false, why = why }
end

local function count(members: any): number
	local n = 0
	for _ in members or {} do
		n += 1
	end
	return n
end

local function totalOf(members: any): number
	local t = 0
	for _, m in members or {} do
		t += math.max(0, math.floor(tonumber(m.b) or 0))
	end
	return t
end

local function bestOf(player: Player): number
	local p = DataService:get(player)
	return if p then math.clamp(math.floor(tonumber(p.bestChase) or 0), 0, 2 ^ 31 - 1) else 0
end

-- the member who takes over a crew: the best chase, then the longest in it, then the lowest UserId
local function nextOwner(members: any): number?
	local bestId, bestM = nil, nil
	for uid, m in members do
		local id = tonumber(uid)
		if id then
			local better = bestM == nil
				or (m.b or 0) > (bestM.b or 0)
				or ((m.b or 0) == (bestM.b or 0) and ((m.j or 0) < (bestM.j or 0) or ((m.j or 0) == (bestM.j or 0) and id < (bestId :: number))))
			if better then
				bestId, bestM = id, m
			end
		end
	end
	return bestId
end

local function snapshot(rec: Rec): any
	local members = {}
	for uid, m in rec.members or {} do
		local id = tonumber(uid)
		table.insert(members, { id = id, name = m.n, display = m.d, best = m.b or 0, owner = id == rec.owner })
	end
	table.sort(members, function(a, b)
		if a.best ~= b.best then
			return a.best > b.best
		end
		return tostring(a.name) < tostring(b.name)
	end)
	return {
		id = rec.id, name = rec.name, tag = rec.tag, code = rec.code, owner = rec.owner, total = rec.total or 0,
		max = CrewConfig.MaxMembers, count = #members, members = members,
	}
end

local function remember(rec: Rec?)
	if type(rec) == "table" and type(rec.id) == "string" then
		info[rec.id] = { name = rec.name, tag = rec.tag, n = count(rec.members), at = os.clock() }
	end
end

-- The name Roblox draws over the character: "[TAG] DisplayName" in a crew.
local function applyName(player: Player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local want = CrewConfig.tagText(player:GetAttribute("CrewTag")) .. player.DisplayName
	if hum.DisplayName ~= want then
		hum.DisplayName = want
	end
end

local function setCrew(player: Player, rec: Rec?)
	if rec then
		mine[player], mineAt[player] = rec, os.clock()
		remember(rec)
	else
		mine[player], mineAt[player] = nil, nil
	end
	player:SetAttribute("CrewId", if rec then rec.id else nil)
	player:SetAttribute("CrewName", if rec then rec.name else nil)
	player:SetAttribute("CrewTag", if rec then rec.tag else nil)
	applyName(player)
end

local function save(player: Player)
	DataService:push(player)
	task.spawn(function()
		pcall(DataService.saveNow, DataService, player)
	end)
end

local function writeScore(rec: Rec)
	if type(rec.id) == "string" then
		CrewStore.setScore(rec.id, rec.total or 0)
	end
end

-- A live profile that did not load from the store (a temporary session) never touches crews: its change of crew
-- would not be saved.
local function storeOk(player: Player): boolean
	return CrewStore.mode ~= "live" or DataService:isPersistent(player)
end

-- true = fine, false = Roblox's filter would hide part of it, nil = the filter failed (try again)
local function passesFilter(player: Player, text: string): boolean?
	local f = CrewService.debug.filter
	if RunService:IsStudio() and f then
		return f(text)
	end
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId, Enum.TextFilterContext.PublicChat)
	end)
	if not ok or not result then
		return nil
	end
	local ok2, out = pcall(function()
		return (result :: TextFilterResult):GetNonChatStringForBroadcastAsync()
	end)
	if not ok2 then
		return nil
	end
	return out == text
end

local rng = Random.new()
local function randomCode(): string
	local a = CrewConfig.Code.Alphabet
	local t = {}
	for i = 1, CrewConfig.Code.Length do
		local k = rng:NextInteger(1, #a)
		t[i] = string.sub(a, k, k)
	end
	return table.concat(t)
end

local function newId(): string
	return string.lower(string.sub((string.gsub(HttpService:GenerateGUID(false), "-", "")), 1, 16))
end

-- Frees a name / code key only while it still points at this crew (never someone else's).
local function freeKey(key: string, id: string)
	CrewStore.update(key, function(old)
		return if old == id then "" else nil
	end)
end

-- Re-reads the player's crew (writing their Best Chase into it when `best`): fills the cache and attributes, clears
-- profile.crew when the crew is gone or no longer lists them. Returns the record (nil: no crew / not read).
local function refresh(player: Player, best: boolean): Rec?
	local profile = DataService:get(player)
	local id = profile and profile.crew
	if type(id) ~= "string" then
		setCrew(player, nil)
		return nil
	end
	local key, b = tostring(player.UserId), bestOf(player)
	local state, seen = "ok", nil
	local ok, rec = CrewStore.update("c_" .. id, function(old)
		seen = old
		if type(old) ~= "table" then
			state = "gone"
			return nil
		end
		local m = old.members and old.members[key]
		if not m then
			state = "gone"
			return nil
		end
		state = "ok"
		if not best or (m.b == b and m.n == player.Name and m.d == player.DisplayName) then
			return nil -- nothing new to write
		end
		m.b, m.n, m.d = b, player.Name, player.DisplayName
		old.total = totalOf(old.members)
		return old
	end)
	if not ok then
		return mine[player]
	end
	if state == "gone" then
		if profile.crew == id then
			profile.crew = nil
			save(player)
		end
		setCrew(player, nil)
		return nil
	end
	if rec then
		writeScore(rec)
	end
	local now = rec or seen
	setCrew(player, now)
	return now
end

local function create(player: Player, nameIn: string, tagIn: string): any
	local profile = DataService:get(player)
	if not profile or not storeOk(player) then
		return fail("try")
	end
	if type(profile.crew) == "string" then
		return fail("increw")
	end
	local name = CrewConfig.cleanName(nameIn)
	if not name then
		return fail("name")
	end
	local tag = CrewConfig.cleanTag(tagIn)
	if not tag then
		return fail("tag")
	end
	for _, text in { name, tag } do
		local okF = passesFilter(player, text)
		if okF == nil then
			return fail("try")
		elseif not okF then
			return fail("filtered")
		end
	end
	local cost = CrewConfig.Create.Cost
	if cost > 0 and (tonumber(profile.cash) or 0) < cost then
		return fail("cash")
	end
	local id = newId()
	-- the name: free, or held by a crew that no longer exists
	local nameKey = "name_" .. string.lower(name)
	local okN, held = CrewStore.get(nameKey)
	if not okN then
		return fail("try")
	end
	if type(held) == "string" and held ~= "" then
		local okC, other = CrewStore.get("c_" .. held)
		if not okC then
			return fail("try")
		end
		if type(other) == "table" then
			return fail("taken")
		end
	end
	local got = false
	local okR = CrewStore.update(nameKey, function(old)
		got = old == nil or old == "" or old == held
		return if got then id else nil
	end)
	if not okR then
		return fail("try")
	end
	if not got then
		return fail("taken")
	end
	-- its invite code
	local code = nil
	for _ = 1, 8 do
		local c, ours = randomCode(), false
		local okC = CrewStore.update("code_" .. c, function(old)
			ours = old == nil or old == ""
			return if ours then id else nil
		end)
		if okC and ours then
			code = c
			break
		end
	end
	if not code then
		freeKey(nameKey, id)
		return fail("try")
	end
	local uid = tostring(player.UserId)
	local b = bestOf(player)
	local rec: Rec = {
		v = 1, id = id, name = name, tag = tag, code = code, owner = player.UserId, created = os.time(), total = b,
		members = { [uid] = { n = player.Name, d = player.DisplayName, b = b, j = os.time() } },
	}
	local made = false
	local okW = CrewStore.update("c_" .. id, function(old)
		made = old == nil
		return if made then rec else nil
	end)
	if not okW or not made then
		freeKey(nameKey, id)
		freeKey("code_" .. code, id)
		return fail("try")
	end
	if cost > 0 then
		DataService:spendCash(player, cost)
	end
	profile.crew = id
	save(player)
	writeScore(rec)
	topStale()
	setCrew(player, rec)
	return { ok = true, crew = snapshot(rec) }
end

local function join(player: Player, codeIn: string): any
	local profile = DataService:get(player)
	if not profile or not storeOk(player) then
		return fail("try")
	end
	if type(profile.crew) == "string" then
		return fail("increw")
	end
	local code = CrewConfig.cleanCode(codeIn)
	if not code then
		return fail("code")
	end
	local okC, id = CrewStore.get("code_" .. code)
	if not okC then
		return fail("try")
	end
	if type(id) ~= "string" or id == "" then
		return fail("code")
	end
	local uid, b = tostring(player.UserId), bestOf(player)
	local state, seen = "ok", nil
	local okU, rec = CrewStore.update("c_" .. id, function(old)
		seen = old
		if type(old) ~= "table" or old.code ~= code then
			state = "code"
			return nil
		end
		old.members = old.members or {}
		if old.members[uid] then
			state = "listed" -- already listed (a crash between the two writes last time): theirs again
			return nil
		end
		if count(old.members) >= CrewConfig.MaxMembers then
			state = "full"
			return nil
		end
		state = "ok"
		old.members[uid] = { n = player.Name, d = player.DisplayName, b = b, j = os.time() }
		old.total = totalOf(old.members)
		return old
	end)
	if not okU then
		return fail("try")
	end
	if state == "code" or state == "full" then
		return fail(state)
	end
	local now = rec or seen
	profile.crew = id
	save(player)
	writeScore(now)
	topStale()
	setCrew(player, now)
	return { ok = true, crew = snapshot(now) }
end

local function leave(player: Player): any
	local profile = DataService:get(player)
	if not profile or not storeOk(player) then
		return fail("try")
	end
	local id = profile.crew
	if type(id) ~= "string" then
		return fail("nocrew")
	end
	local uid = tostring(player.UserId)
	local empty = false
	local okU, rec = CrewStore.update("c_" .. id, function(old)
		if type(old) ~= "table" then
			return nil -- already gone
		end
		old.members = old.members or {}
		old.members[uid] = nil
		empty = count(old.members) == 0
		if not empty and old.owner == player.UserId then
			old.owner = nextOwner(old.members)
		end
		old.total = totalOf(old.members)
		return old
	end)
	if not okU then
		return fail("try")
	end
	profile.crew = nil
	save(player)
	if rec and empty then
		-- the last one out: the crew is gone, its name and code free again
		CrewStore.remove("c_" .. id)
		freeKey("name_" .. string.lower(tostring(rec.name)), id)
		freeKey("code_" .. tostring(rec.code), id)
		CrewStore.removeScore(id)
		info[id] = nil
	elseif rec then
		writeScore(rec)
		remember(rec)
	end
	topStale()
	setCrew(player, nil)
	return { ok = true }
end

local function crewInfo(player: Player): any
	local profile = DataService:get(player)
	if not profile then
		return fail("try")
	end
	if type(profile.crew) ~= "string" then
		return { ok = true }
	end
	local rec = mine[player]
	if not rec or os.clock() - (mineAt[player] or 0) > INFO_FRESH then
		rec = refresh(player, false)
	end
	return { ok = true, crew = if rec then snapshot(rec) else nil }
end

-- A crew's name / tag / size for TOP GANGS (cached; a board entry whose crew is gone is taken off the board).
local function infoOf(id: string): any
	local i = info[id]
	if i and os.clock() - i.at < CrewConfig.Top.InfoLife then
		return i
	end
	local ok, rec = CrewStore.get("c_" .. id)
	if not ok then
		return i
	end
	if type(rec) ~= "table" or count(rec.members) == 0 then
		info[id] = nil
		CrewStore.removeScore(id)
		return nil
	end
	remember(rec)
	return info[id]
end

local function readTop()
	local ok, list = CrewStore.top(CrewConfig.Top.Count)
	if not ok then
		return
	end
	-- each crew's name / tag / size, all read at once (with a cold cache this is up to Top.Count store reads, which one
	-- after another would keep the player waiting several seconds)
	local infos, left = {}, #list
	for k, e in list do
		task.spawn(function()
			local okI, i = pcall(infoOf, tostring(e.key))
			infos[k] = if okI then i else nil
			left -= 1
		end)
	end
	local giveUp = os.clock() + 15
	while left > 0 and os.clock() < giveUp do
		task.wait()
	end
	local rows = {}
	for k, e in list do
		local i = infos[k]
		if i then
			table.insert(rows, { rank = #rows + 1, id = tostring(e.key), name = i.name, tag = i.tag, n = i.n, total = tonumber(e.value) or 0 })
		end
	end
	top.rows, top.at = rows, os.clock()
end

local function crewTop(player: Player): any
	if os.clock() - top.at >= CrewConfig.Top.Refresh and not top.loading then
		top.loading = true
		pcall(readTop)
		top.loading = false
	end
	local p = DataService:get(player)
	return { ok = true, rows = top.rows, mine = p and p.crew or nil }
end

-- one action at a time per player (the remotes are rate limited too, NetDefs)
local function guarded(fn: (Player, ...any) -> any): (Player, ...any) -> any
	return function(player: Player, ...): any
		if busy[player] then
			return fail("busy")
		end
		busy[player] = true
		local ok, result = pcall(fn, player, ...)
		busy[player] = nil
		if not ok then
			warn("[CrewService]", result)
			return fail("try")
		end
		return result
	end
end

-- Studio checks
function CrewService:state(): any
	local out = { mode = CrewStore.mode, players = {}, top = top.rows }
	for p, rec in mine do
		out.players[p.Name] = snapshot(rec)
	end
	return out
end
function CrewService:syncNow(player: Player): any
	syncDue[player] = nil
	return refresh(player, true)
end

function CrewService:Init()
	DataService:addSanitizer(function(profile, raw)
		local id = raw and raw.crew
		profile.crew = if type(id) == "string" and #id > 0 and #id <= 64 then id else nil
	end, "CrewService")
	Net.handle("CrewCreate", guarded(create))
	Net.handle("CrewJoin", guarded(join))
	Net.handle("CrewLeave", guarded(leave))
	Net.handle("CrewInfo", guarded(crewInfo))
	Net.handle("CrewTop", crewTop)
end

function CrewService:Start()
	local function added(player: Player)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("Humanoid", 10)
			applyName(player)
		end)
		if player.Character then
			task.spawn(applyName, player)
		end
		player:GetAttributeChangedSignal("BestChase"):Connect(function()
			local p = DataService:get(player)
			if p and type(p.crew) == "string" and not syncDue[player] then
				syncDue[player] = os.clock() + CrewConfig.SyncDelay
			end
		end)
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		added(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		mine[p], mineAt[p], busy[p], syncDue[p] = nil, nil, nil, nil
	end)
	DataService:OnProfileReady(function(player: Player, profile: any)
		if type(profile.crew) == "string" then
			task.spawn(refresh, player, true) -- their crew as it is now, with their Best Chase in it
		end
	end)
	-- (a profile that loaded before this listener was there: the same)
	for _, p in Players:GetPlayers() do
		local profile = DataService:get(p)
		if profile and type(profile.crew) == "string" then
			task.spawn(refresh, p, true)
		end
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for p, at in syncDue do
				if now >= at and p.Parent then
					syncDue[p] = nil
					task.spawn(refresh, p, true)
				end
			end
		end
	end)
end

return CrewService
