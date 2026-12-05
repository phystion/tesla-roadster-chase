--!strict
-- CrewService: crews and the TOP GANGS board (2026-11-06, the "cops reward timer + community + crew" local copy;
-- Shared/CrewConfig has the rules and the user's words). The server side of UI/CrewPanel:
--   CrewCreate(name, tag) / CrewJoin(code) / CrewLeave() / CrewInfo() / CrewTop() / CrewView(id) / CrewImage(id) /
--   CrewColor(id) / CrewKick(userId) / CrewLeader(userId)   (Net functions)
-- Each answers { ok = true, crew = snapshot? } or { ok = false, why = ... } (CrewTop: { ok, rows, mine }).
--   why: "name" / "tag" (break the rules), "filtered" (Roblox's text filter would hide part of it), "taken" (another
--   crew has that name), "code" (no crew with that invite code), "full", "increw" (leave yours first), "nocrew",
--   "cash", "try" (a store / filter error or a temporary profile: try again), "busy"; CrewImage also "owner" (only the
--   crew's owner sets it), "picid" (no id), "pictype" (that asset is no Image or Decal), "picnone" (Roblox has no asset
--   with that id); CrewColor "color" (not one of CrewConfig.Colors) and "owner".
-- snapshot = { id, name, tag, code, owner, total, max, count, pic?, picType?, color, members = { { id, name, display,
-- best, owner } } } (members by Best Chase, best first; color = a CrewConfig.Colors id, Default when none was picked).
-- CrewColor(id) (11-07, the crew's colour): the owner's pick of CrewConfig.Colors, kept on the record as `color` (nil =
-- Default); the caches here at once, and the player attribute CrewColor of every member on this server (the names
-- over characters and cars follow it). Members on other servers get it at their next read of the crew: a join, a
-- Best Chase sync, the panel, or the recheck every CrewConfig.Color.Recheck s (one store read per crew per server).
-- CrewCreate(name, tag, color?, pic?) (since 11-07 CREATE asks the colour and the picture once, after the tag; MY CREW
-- no longer asks them): a colour that isn't the palette's = "color", a picture as CrewImage checks it (picid / pictype /
-- picnone / try), all before anything is written. CrewImage / CrewColor stay (owner only) with no UI calling them.
-- CrewImage(id) (11-07, the crew's picture; rules in CrewConfig.Picture): the owner's id of an Image or Decal (0 = no
-- picture), looked up with MarketplaceService:GetProductInfo (each id's type kept Picture.InfoLife s), kept on the
-- crew's record as pic / picType; this server's caches (the board's rows, CrewView, its members' CrewInfo) take it at
-- once. Answers { ok = true, crew = snapshot } or a why above.
-- CrewView(id) (11-07, a crew opened from the LEADERBOARD) answers { ok = true, crew = public }: the snapshot less its
-- invite code (the owner shows as the member marked owner), public = { id, name, tag, total, max, count, members }
-- (members as above). Only crews this server has seen (the board, a crew of its players) are read; each read is kept
-- CrewConfig.View.Life s for every player here, and one player reads the store at most once per View.ReadGap s (a
-- cached crew answers at once).
-- CrewKick(userId) / CrewLeader(userId) (11-12, the leader's options; CrewConfig.Manage): only the crew's owner, on a
-- member the record lists who isn't themself ("member" otherwise; the answer carries the crew as it is). Kick: off the
-- record's members and onto its `out` list (join refuses them: "kicked"), the total and the board follow; a member in
-- this server loses the crew at once (profile, attributes, the name over them) and is told (Notices crewOut); one in
-- another server at that server's next read of the crew (the recheck every Color.Recheck s, a Best Chase sync, their
-- panel: `changed` sends anyone the record no longer lists through refresh). Leader: the record's owner = that member;
-- they are told (crewLead) when they are here.
-- Data: profile.crew = the crew's id (sanitized here); the crews in Lib/CrewStore (every server sees the same).
-- Player attributes: CrewId, CrewName, CrewTag, CrewColor (the panel, the names; CrewColor = a CrewConfig.Colors id). Names: while in a crew the character's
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
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local CrewConfig = require(Shared:WaitForChild("CrewConfig"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local CrewStore = require(script.Parent.Parent:WaitForChild("Lib"):WaitForChild("CrewStore"))
local Notices = require(script.Parent.Parent:WaitForChild("Lib"):WaitForChild("Notices"))

local CrewService = {}

-- Studio checks: filter = function(text) -> true | false | nil (nil = a filter error), replaces Roblox's filter;
-- productInfo = function(id) -> GetProductInfo's table (or an error), replaces MarketplaceService's
CrewService.debug = { filter = nil :: ((string) -> boolean?)?, productInfo = nil :: ((number) -> any)? }

local INFO_FRESH = 10 -- s the panel's CrewInfo answers from the server's last read of the crew

type Rec = { [string]: any }

local mine: { [Player]: Rec } = {} -- the crew record as last read / written for this player
local mineAt: { [Player]: number } = {}
local busy: { [Player]: boolean } = {}
local syncDue: { [Player]: number } = {}
local info: { [string]: { name: string, tag: string, n: number, at: number, pic: number?, picType: number?, color: string? } } = {}
-- the colour recheck: when each crew of this server's players was last read for it (crew id -> os.clock())
local checkedAt: { [string]: number } = {}
-- CrewImage: each looked-up id's AssetTypeId ({ at, t }), so a repeated SET asks Roblox once per Picture.InfoLife
local picInfo: { [number]: { at: number, t: number } } = {}
local picCount = 0
local top = { at = -math.huge, rows = {} :: { any }, loading = false }
-- CrewView: each crew's public snapshot as last read or written here ({ at, crew } or { at, gone = true }); a read in
-- flight per crew (others wait for it); one request at a time per player and their last store read
local views: { [string]: { at: number, crew: any?, gone: boolean? } } = {}
local viewLoading: { [string]: boolean } = {}
local viewBusy: { [Player]: boolean } = {}
local viewReadAt: { [Player]: number } = {}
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

-- the record's picture, when it is one the rules allow: (id, type) or (nil, nil)
local function pictureOf(rec: Rec): (number?, number?)
	local id = CrewConfig.pictureId(rec.pic)
	if id and CrewConfig.Picture.Types[rec.picType] then
		return id, rec.picType
	end
	return nil, nil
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
	local pic, picType = pictureOf(rec)
	return {
		id = rec.id, name = rec.name, tag = rec.tag, code = rec.code, owner = rec.owner, total = rec.total or 0,
		max = CrewConfig.MaxMembers, count = #members, members = members, pic = pic, picType = picType,
		color = CrewConfig.colorId(rec.color),
	}
end

-- what anyone may see of a crew (CrewView): no invite code
local function public(rec: Rec): any
	local s = snapshot(rec)
	return {
		id = s.id, name = s.name, tag = s.tag, total = s.total, max = s.max, count = s.count, members = s.members,
		pic = s.pic, picType = s.picType, color = s.color,
	}
end

local function remember(rec: Rec?)
	if type(rec) == "table" and type(rec.id) == "string" then
		local pic, picType = pictureOf(rec)
		info[rec.id] = {
			name = rec.name, tag = rec.tag, n = count(rec.members), at = os.clock(), pic = pic, picType = picType,
			color = CrewConfig.colorId(rec.color),
		}
		views[rec.id] = { at = os.clock(), crew = public(rec) }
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
	player:SetAttribute("CrewColor", if rec then CrewConfig.colorId(rec.color) else nil)
	applyName(player)
end

-- (refresh, below: `changed` sends a player the record no longer lists through it)
local refresh: (Player, boolean) -> Rec?

-- A crew's record changed here or was read again (its picture, colour, owner): every cache on this server that shows
-- it takes the new one at once (the board's rows, CrewView, CrewTop's names, the members' CrewInfo) and so do its
-- members' attributes (CrewColor: the names over them). Only players the record still lists; one it no longer lists
-- (kicked on another server, 11-12) is read again, which takes the crew off them.
local function changed(rec: Rec)
	remember(rec)
	local pic, picType = pictureOf(rec)
	for _, r in top.rows do
		if r.id == rec.id then
			r.pic, r.picType, r.color = pic, picType, CrewConfig.colorId(rec.color)
		end
	end
	local listed = if type(rec.members) == "table" then rec.members else {}
	for p, m in mine do
		if type(m) == "table" and m.id == rec.id then
			if listed[tostring(p.UserId)] then
				setCrew(p, rec)
			elseif p.Parent then
				task.spawn(refresh, p, false)
			end
		end
	end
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
function refresh(player: Player, best: boolean): Rec?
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
		-- (shown as in that crew until now, and the crew still there: the leader kicked them from another server)
		if player:GetAttribute("CrewId") == id and type(seen) == "table" then
			Notices.tell(player, "crewOut")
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

-- An id's AssetTypeId from Roblox (cached): (type) or (nil, "picnone" | "try").
local function assetType(id: number): (number?, string?)
	if table.find(CrewConfig.Picture.Defaults, id) then
		return 1, nil -- (the game's own emblems: Images)
	end
	local c = picInfo[id]
	if c and os.clock() - c.at < CrewConfig.Picture.InfoLife then
		return c.t, nil
	end
	local f = CrewService.debug.productInfo
	local ok, res = pcall(function(): any
		if RunService:IsStudio() and f then
			return f(id)
		end
		return MarketplaceService:GetProductInfo(id, Enum.InfoType.Asset)
	end)
	if not ok then
		-- (Roblox answers HTTP 404 for an id it has no asset for; anything else may pass on a second try)
		return nil, if string.find(tostring(res), "404", 1, true) then "picnone" else "try"
	end
	local t = if type(res) == "table" then tonumber(res.AssetTypeId) else nil
	if not t then
		return nil, "try"
	end
	if picCount >= 500 then -- (a long-lived server: start the list again)
		table.clear(picInfo)
		picCount = 0
	end
	if not picInfo[id] then
		picCount += 1
	end
	picInfo[id] = { at = os.clock(), t = t }
	return t, nil
end

-- (colorIn / picIn since 11-07: the colour and picture CREATE asks for; nil = the Default / none, 0 = none)
local function create(player: Player, nameIn: string, tagIn: string, colorIn: any?, picIn: any?): any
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
	-- the colour (the palette's; the Default isn't written) and the picture (an Image or a Decal, looked up as CrewImage does)
	local color: string? = nil
	if colorIn ~= nil then
		local cl = CrewConfig.validColor(colorIn)
		if not cl then
			return fail("color")
		end
		color = if cl == CrewConfig.Color.Default then nil else cl
	end
	local pic: number?, picType: number? = nil, nil
	if picIn ~= nil and picIn ~= 0 then
		if type(picIn) ~= "number" or picIn ~= picIn then
			return fail("picid")
		end
		pic = CrewConfig.pictureId(picIn)
		if not pic then
			return fail("picid")
		end
		local t, why = assetType(pic :: number)
		if not t then
			return fail(why or "try")
		end
		if not CrewConfig.Picture.Types[t] then
			return fail("pictype")
		end
		picType = t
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
		color = color, pic = pic, picType = picType,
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
		if type(old.out) == "table" and old.out[uid] then
			state = "kicked" -- (11-12: the leader kicked them; the code no longer lets them in)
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
	if state == "code" or state == "full" or state == "kicked" then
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
		views[id] = { at = os.clock(), gone = true }
	elseif rec then
		writeScore(rec)
		changed(rec) -- (was remember: the members still here now see who owns it at once, 11-07)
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
		views[id] = { at = os.clock(), gone = true }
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
			table.insert(rows, {
				rank = #rows + 1, id = tostring(e.key), name = i.name, tag = i.tag, n = i.n, total = tonumber(e.value) or 0,
				pic = i.pic, picType = i.picType, color = i.color or CrewConfig.Color.Default,
			})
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

-- One crew's members for the LEADERBOARD (CrewView): from the cache while it's fresh, else one store read (shared by
-- every player asking for that crew meanwhile). An old cached copy answers when the store fails.
local function viewAnswer(v: any): any
	if v.gone then
		return fail("gone")
	end
	return { ok = true, crew = v.crew }
end

local function crewView(player: Player, id: string): any
	if type(id) ~= "string" or #id < 1 or #id > 64 or not string.match(id, "^%w+$") then
		return fail("gone")
	end
	local life = CrewConfig.View.Life
	local v = views[id]
	if v and os.clock() - v.at < life then
		return viewAnswer(v)
	end
	-- only a crew this server has seen (on the board, or a player's own): no store reads for made-up ids
	local p = DataService:get(player)
	if not (v or info[id] or (p and p.crew == id)) then
		return fail("gone")
	end
	if viewBusy[player] then
		return fail("busy")
	end
	viewBusy[player] = true
	local reading = false -- (this call's own store read: only it clears viewLoading)
	local ok, result = pcall(function(): any
		-- someone's read of this crew under way: its answer
		local function others(): any
			local giveUp = os.clock() + 20
			while viewLoading[id] and os.clock() < giveUp do
				task.wait(0.1)
			end
			local w = views[id]
			return if w then viewAnswer(w) else fail("try")
		end
		if viewLoading[id] then
			return others()
		end
		-- this player's reads at most one per ReadGap
		local wait = (viewReadAt[player] or -math.huge) + CrewConfig.View.ReadGap - os.clock()
		if wait > 0 then
			task.wait(wait)
			if viewLoading[id] then
				return others()
			end
		end
		local again = views[id] -- (read meanwhile by someone else?)
		if again and os.clock() - again.at < life then
			return viewAnswer(again)
		end
		viewLoading[id], reading = true, true
		viewReadAt[player] = os.clock()
		local okR, rec = CrewStore.get("c_" .. id)
		viewLoading[id], reading = nil, false
		if not okR then
			return if v then viewAnswer(v) else fail("try")
		end
		if type(rec) ~= "table" or count(rec.members) == 0 then
			info[id] = nil
			views[id] = { at = os.clock(), gone = true }
			return fail("gone")
		end
		remember(rec)
		return viewAnswer(views[id])
	end)
	if reading then
		viewLoading[id] = nil
	end
	viewBusy[player] = nil
	if not ok then
		warn("[CrewService]", result)
		return fail("try")
	end
	return result
end

-- The owner sets the crew's picture (an Image or Decal id; 0 = none).
local function setPicture(player: Player, idIn: any): any
	local profile = DataService:get(player)
	if not profile or not storeOk(player) then
		return fail("try")
	end
	local cid = profile.crew
	if type(cid) ~= "string" then
		return fail("nocrew")
	end
	if type(idIn) ~= "number" or idIn ~= idIn then
		return fail("picid")
	end
	local pic: number?, kind: number? = nil, nil
	if idIn ~= 0 then
		pic = CrewConfig.pictureId(idIn)
		if not pic then
			return fail("picid")
		end
		-- (not the owner as this server read it in the last INFO_FRESH s: no lookup at all; the write below checks it again)
		local known = mine[player]
		if known and known.id == cid and known.owner ~= player.UserId and os.clock() - (mineAt[player] or -math.huge) < INFO_FRESH then
			return fail("owner")
		end
		local t, why = assetType(pic :: number)
		if not t then
			return fail(why or "try")
		end
		if not CrewConfig.Picture.Types[t] then
			return fail("pictype")
		end
		kind = t
	end
	local state, seen = "ok", nil
	local ok, rec = CrewStore.update("c_" .. cid, function(old)
		seen = old
		if type(old) ~= "table" or type(old.members) ~= "table" or not old.members[tostring(player.UserId)] then
			state = "gone"
			return nil
		end
		if old.owner ~= player.UserId then
			state = "owner"
			return nil
		end
		if old.pic == pic and old.picType == kind then
			state = "same"
			return nil
		end
		state = "ok"
		old.pic, old.picType = pic, kind
		return old
	end)
	if not ok then
		return fail("try")
	end
	if state == "gone" then
		refresh(player, false)
		return fail("nocrew")
	end
	if state == "owner" then
		if type(seen) == "table" then
			changed(seen)
		end
		return fail("owner")
	end
	local now = rec or seen
	changed(now)
	return { ok = true, crew = snapshot(now) }
end

-- The owner sets the crew's colour (a CrewConfig.Colors id).
local function setColor(player: Player, idIn: any): any
	local profile = DataService:get(player)
	if not profile or not storeOk(player) then
		return fail("try")
	end
	local cid = profile.crew
	if type(cid) ~= "string" then
		return fail("nocrew")
	end
	local want = CrewConfig.validColor(idIn)
	if not want then
		return fail("color")
	end
	local known = mine[player]
	if known and known.id == cid and known.owner ~= player.UserId and os.clock() - (mineAt[player] or -math.huge) < INFO_FRESH then
		return fail("owner")
	end
	local store = if want == CrewConfig.Color.Default then nil else want -- (the Default isn't written: old records read the same)
	local state, seen = "ok", nil
	local ok, rec = CrewStore.update("c_" .. cid, function(old)
		seen = old
		if type(old) ~= "table" or type(old.members) ~= "table" or not old.members[tostring(player.UserId)] then
			state = "gone"
			return nil
		end
		if old.owner ~= player.UserId then
			state = "owner"
			return nil
		end
		if CrewConfig.colorId(old.color) == want then
			state = "same"
			return nil
		end
		state = "ok"
		old.color = store
		return old
	end)
	if not ok then
		return fail("try")
	end
	if state == "gone" then
		refresh(player, false)
		return fail("nocrew")
	end
	if state == "owner" then
		if type(seen) == "table" then
			changed(seen)
		end
		return fail("owner")
	end
	local now = rec or seen
	changed(now)
	return { ok = true, crew = snapshot(now) }
end

-- The leader's options (11-12; CrewConfig.Manage). Both: the crew's owner, on a member the record lists who isn't
-- themself. apply(old, key) changes the record. Returns (the record now, nil) or (nil, the refusal).
local function manage(player: Player, targetIn: any, apply: (Rec, string) -> ()): (Rec?, any)
	local profile = DataService:get(player)
	if not profile or not storeOk(player) then
		return nil, fail("try")
	end
	local cid = profile.crew
	if type(cid) ~= "string" then
		return nil, fail("nocrew")
	end
	local target = CrewConfig.memberId(targetIn)
	if not target or target == player.UserId then
		return nil, fail("member")
	end
	local known = mine[player]
	if known and known.id == cid and known.owner ~= player.UserId and os.clock() - (mineAt[player] or -math.huge) < INFO_FRESH then
		return nil, fail("owner")
	end
	local key = tostring(target)
	local state, seen = "ok", nil
	local ok, rec = CrewStore.update("c_" .. cid, function(old)
		seen = old
		if type(old) ~= "table" or type(old.members) ~= "table" or not old.members[tostring(player.UserId)] then
			state = "gone"
			return nil
		end
		if old.owner ~= player.UserId then
			state = "owner"
			return nil
		end
		if not old.members[key] then
			state = "member"
			return nil
		end
		state = "ok"
		apply(old, key)
		return old
	end)
	if not ok then
		return nil, fail("try")
	end
	if state == "gone" then
		refresh(player, false)
		return nil, fail("nocrew")
	end
	if state == "owner" or state == "member" then
		if type(seen) == "table" then
			changed(seen)
		end
		return nil, { ok = false, why = state, crew = if type(seen) == "table" then snapshot(seen) else nil }
	end
	return rec or seen, nil
end

-- The leader kicks a member: off the record and onto its `out` list (the newest Manage.OutMax of them).
local function kick(player: Player, targetIn: any): any
	local rec, no = manage(player, targetIn, function(old, key)
		old.members[key] = nil
		old.total = totalOf(old.members)
		local list = if type(old.out) == "table" then old.out else {}
		list[key] = os.time()
		local n = count(list)
		while n > CrewConfig.Manage.OutMax do
			local oldest, at = nil, math.huge
			for k, t in list do
				local v = tonumber(t) or 0
				if v < at then
					oldest, at = k, v
				end
			end
			if not oldest then
				break
			end
			list[oldest] = nil
			n -= 1
		end
		old.out = list
	end)
	if not rec then
		return no
	end
	local cid = rec.id
	-- the member, when they are in this server: the crew is off them at once
	local gone = Players:GetPlayerByUserId(CrewConfig.memberId(targetIn) :: number)
	if gone then
		local gp = DataService:get(gone)
		if gp and gp.crew == cid then
			gp.crew = nil
			save(gone)
		end
		syncDue[gone] = nil
		local m = mine[gone]
		if (type(m) == "table" and m.id == cid) or gone:GetAttribute("CrewId") == cid then
			setCrew(gone, nil)
			Notices.tell(gone, "crewOut")
		end
	end
	writeScore(rec)
	topStale()
	changed(rec)
	return { ok = true, crew = snapshot(rec) }
end

-- The leader makes a member the leader.
local function makeLeader(player: Player, targetIn: any): any
	local rec, no = manage(player, targetIn, function(old, key)
		old.owner = tonumber(key)
	end)
	if not rec then
		return no
	end
	changed(rec)
	local now = Players:GetPlayerByUserId(rec.owner)
	if now then
		Notices.tell(now, "crewLead")
	end
	return { ok = true, crew = snapshot(rec) }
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
	Net.handle("CrewView", crewView)
	Net.handle("CrewImage", guarded(setPicture))
	Net.handle("CrewColor", guarded(setColor))
	Net.handle("CrewKick", guarded(kick))
	Net.handle("CrewLeader", guarded(makeLeader))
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
		viewBusy[p], viewReadAt[p] = nil, nil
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
			-- the colour recheck: each crew with players here read again every Color.Recheck s (a colour, picture or
			-- owner changed on another server reaches its members here; one GetAsync per crew, never a write)
			local due: { [string]: boolean } = {}
			for p, m in mine do
				local id = type(m) == "table" and m.id
				if type(id) == "string" and p.Parent and not due[id] then
					local last = math.max(checkedAt[id] or -math.huge, mineAt[p] or -math.huge)
					if now - last >= CrewConfig.Color.Recheck then
						due[id] = true
					end
				end
			end
			for id in due do
				checkedAt[id] = now
				task.spawn(function()
					local okG, rec = CrewStore.get("c_" .. id)
					if okG and type(rec) == "table" and rec.id == id and type(rec.members) == "table" then
						changed(rec)
					end
				end)
			end
			if next(checkedAt) ~= nil and math.random() < 0.01 then
				-- (crews nobody here is in any more: forgotten)
				local live = {}
				for _, m in mine do
					if type(m) == "table" and type(m.id) == "string" then
						live[m.id] = true
					end
				end
				for id in checkedAt do
					if not live[id] then
						checkedAt[id] = nil
					end
				end
			end
		end
	end)
end

return CrewService
