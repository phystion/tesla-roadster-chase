-- map-expansion/66b_quests_skydive.lua: JETT, CLOUD NINE's JUMP INSTRUCTOR, AND HIS QUEST LEAP OF FAITH, as data in the game's
-- own mission system (ReplicatedStorage.Shared.Missions: Config, Places, Cast). Contract V (contracts/V_parachute_skydive.md),
-- PS 1, 2, 6. Modelled on 67_quests_cities.lua: its own blocks "MX SKYDIVE" and the order mark --[[MXSKY]]; every other
-- block ("MX QUESTS", "MX QUESTS 2", "MX QUESTS 3", "CITY2 ...", the bank session's ROBBERY PLACES) is never touched.
--   JETT     jump instructor, on the middle avenue's east sidewalk in front of his kiosk (31_skyshop.lua), facing the avenue;
--            found in the place by rays (a part named Sidewalk under the feet, open sky, nothing in his box, a road deck
--            ahead), dressed from catalog pieces the cast already wears.
--   THE SALE his first talk while the player has no parachute is the sale (MissionService + SkydiveConfig.Shop: lines
--            "jett_sell", a card with the price; ACCEPT buys it and starts his quest). Its lines say the jump needs it.
--   LEAP OF FAITH  kind "skydive": off the runway, bail out, through 6 of the 10 rings, onto the islet; $9,000 first clear,
--            (SKYDIVE 3 2026-11-26, contract V3: the accept starts the intro's film at once, the dive starts at the apex,
--            NEED = 10 OF THE 18 RINGS in one dive, the islet, then back into your own car; JETT's lines for that flow)
--            (SKYDIVE 4 2026-11-27, contract V4: the dive starts at y 10,000 over the cloud sea; NEED = 23 OF THE 45 RINGS, a
--            majority of the whole course (SkydiveConfig.Mission.Need = floor(45 / 2) + 1); JETT says the number as a word)
--            repeats by Config.Repeat (25 %, once per 10 minutes) as every quest; no clock; NOT IN AN ARC (an arc holds
--            THE BOSS's GETAWAY back until it is cleared: Rules.arcsDone needs every arc; this quest needs a $25,000
--            parachute, so it must not gate him), `needs = "parachute"`.
--   V5 2026-11-28 (GLIDERS; design reports/V5_design.md G5 / R7; report reports/V5_S.md): THE SALE IS GONE (a glider is bought
--            in the shop's GLIDER tab only; "jett_sell" is not written any more); NEED = 20 (SkydiveConfig.Mission.Need, a plain
--            number; at most the course's 45); JETT's lines say "twenty", "glider" and "target" (the islet's target: LAND IN
--            TARGET), never "parachute". `needs = "parachute"` stays (the internal id: a glider owned).
--   C.run("66b_quests_skydive.lua", mode[, opts])   C = this folder's common.lua (any region: nothing here reads the layout)
--   mode "dry"    plans, builds the three new sources, checks them on a throw-away copy of the whole Shared folder: writes nothing
--        "apply"  the same, then writes the three scripts (ScriptEditorService) between two waypoints; refuses when JETT has no
--                 place to stand or a check failed (opts.force = true writes anyway)
--        "undo"   takes this builder's blocks out again (every other block stays)
--        "check"  reads the modules as they stand and runs every check on them
-- Run it after the push of SkydiveConfig / Skydive / MissionService (its checks read SkydiveConfig from the Shared copy).
-- Progress and the last report: _G.MX_QuestsSky.
local C, mode, opts = ...
opts = if type(opts) == "table" then opts else {}
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
local SES = game:GetService("ScriptEditorService")
local M = game:GetService("ReplicatedStorage").Shared.Missions
local map = C.map
local V3 = Vector3.new

----------------------------------------------------------------------------------------
-- THE NUMBERS
----------------------------------------------------------------------------------------
-- JETT: the east sidewalk of the middle avenue (x 2,000, 52 wide: its east kerb at 2,026, the sidewalk 14 to 2,040), in
-- front of the kiosk's lot (z 4,660 .. 4,720), looking west at the avenue
local JETT = { x = 2033, z = 4690, along = V3(0, 0, 1), toward = V3(-1, 0, 0), district = "CloudNine", lot = { x0 = 2046, z0 = 4660, z1 = 4720 } }
local QUEST = { id = "leapoffaith", giver = "jett", kind = "skydive", need = 20, reward = 9000, -- (SKYDIVE 3: 6 -> 10; SKYDIVE 4 2026-11-27: 10 -> 23; V5 2026-11-28: 23 -> 20)
 title = "LEAP OF FAITH", icon = "m_cloudring", needs = "parachute" }
local NEED_WORD, TOTAL = "twenty", 45 -- (V5 2026-11-28: the need as JETT says it; the course's whole count)
local PERSON = {
	config = 'name = "JETT", role = "Jump Instructor", spot = "spot_cloud_chute", color = C3(224, 64, 52)',
	cast = {
		"\t-- JETT, jump instructor (Cloud Nine): Fearless (VIX's), heat-vision goggles (NOVA's), the orange zip hoodie (ROSA's) shaded\n",
		"\t-- jump-suit red, motorcycle pants (VIX's, BRAM's), short black hair (MARV's)\n",
		"\tjett = {\n\t\thead = 140710522436831,\n\t\thair = \"9243992729\",\n\t\that = \"10748238\",\n",
		"\t\tlayered = { { 6984765766, \"Jacket\", 2 }, { 8721985925, \"Pants\", 1 } },\n",
		"\t\ttint = { Jacket = C3(214, 64, 52) },\n",
		"\t\tskin = SKIN[4], torso = C3(214, 64, 52), legs = C3(84, 60, 44),\n",
		"\t\theight = 1.03, width = 1.0, idle = \"superhero\", extras = { \"salute\" }, jaw = 1, gender = \"m\",\n\t},\n",
	},
	spot = "spot_cloud_chute", hello = "jett_hello",
}
-- THE LINES (only JETT talks; 4 .. 16 words; never "Tesla", no brand names)
-- SKYDIVE 3 2026-11-26 (contract V3 6.S4): the accept sends you up at once (the intro's film: the vest, the bouncer, the
-- sky); ten of his rings; back in your car at the end. The sale's card starts the quest too (Shop.StartsQuest).
-- SKYDIVE 4 2026-11-27 (contract V4 6.S): the dive starts above the cloud sea; twenty-three of his forty-five rings.
-- V5 2026-11-28 (design R7, the designer's lines): no sale ("jett_sell" gone); a glider from the shop; twenty rings; the target.
local LINES = {
	{ "jett_hello", { { "Highest jump in the world: you start above the clouds.", "wave" }, { "Get a glider at the shop, then my bouncer throws you up.", "point" } } },
	{ "jett_offer", { { "Vest on. My bouncer sends you over the cloud sea.", "point" }, { "Fly through twenty of my rings, then land in the target.", "point" } } },
	{ "jett_progress", { { "Twenty of my rings, then land in the target on the islet!", "point" }, { "Missed? My SKYDIVE pad by the bouncer sends you up again.", "point" } } },
	{ "jett_done", { { "Twenty rings and a landing in the target. Born to fly.", "cheer" } } },
}

----------------------------------------------------------------------------------------
-- TEXT: this builder's blocks in a script's source
----------------------------------------------------------------------------------------
local BEGIN, END = "-- MX SKYDIVE BEGIN (generated by [update 2 tree/map-expansion/66b_quests_skydive.lua)\n", "-- MX SKYDIVE END\n"
local ORDER_OPEN, ORDER_CLOSE = "--[[MXSKY]] ", "--[[/MXSKY]] "
local NAMES = { "Config", "Places", "Cast" }
local ROBBERY = { "-- ROBBERY PLACES BEGIN", "-- ROBBERY PLACES END\n" }

local function strip(src: string): string
	src = string.gsub(src, "\r", "")
	while true do
		local a = string.find(src, BEGIN, 1, true)
		if not a then break end
		local _, b = string.find(src, END, a, true)
		assert(b, "a MX SKYDIVE block with no end")
		src = string.sub(src, 1, a - 1) .. string.sub(src, b + 1)
	end
	local a = string.find(src, ORDER_OPEN, 1, true)
	if a then
		local _, b = string.find(src, ORDER_CLOSE, a, true)
		assert(b, "the MXSKY order mark with no end")
		src = string.sub(src, 1, a - 1) .. string.sub(src, b + 1)
	end
	return src
end
local function robbery(src: string): string
	local a = string.find(src, ROBBERY[1], 1, true)
	if not a then return "" end
	local _, b = string.find(src, ROBBERY[2], a, true)
	return string.sub(src, a, b or #src)
end
local function after(src: string, anchor: string, text: string): string
	local a, b = string.find(src, anchor, 1, true)
	assert(a, "anchor not found: " .. anchor)
	assert(not string.find(src, anchor, b + 1, true), "anchor not unique: " .. anchor)
	local r0 = string.find(src, ROBBERY[1], 1, true)
	if r0 then
		local _, r1 = string.find(src, ROBBERY[2], r0, true)
		assert(not (a >= r0 and a <= (r1 or #src)), "anchor inside the ROBBERY PLACES block: " .. anchor)
	end
	return string.sub(src, 1, b) .. BEGIN .. text .. END .. string.sub(src, b + 1)
end
local function f(n: number): string
	return (string.gsub(string.format("%.2f", n), "%.?0+$", ""))
end
local function sum(s: string): string
	local a, b = 1, 0
	for i = 1, #s do
		a = (a + string.byte(s, i)) % 65521
		b = (b + a) % 65521
	end
	return #s .. ":" .. (b * 65536 + a)
end
local function sources(): { [string]: string }
	local t = {}
	for _, name in NAMES do t[name] = (string.gsub(M[name].Source, "\r", "")) end
	return t
end
-- a throw-away copy of the WHOLE Shared folder (66's lesson), other sources in its Missions if given; the modules required from it
local function probe(src: { [string]: string }?): any
	local shared = M.Parent:Clone()
	shared.Name = "__MXSkySharedProbe"
	local tmp = shared.Missions
	local ok, res = pcall(function()
		for name, text in src or {} do
			local okSet = pcall(function() tmp[name].Source = text end)
			if not okSet then SES:UpdateSourceAsync(tmp[name], function() return text end) end
		end
		shared.Parent = M.Parent.Parent
		return { Config = require(tmp.Config), Places = require(tmp.Places), Cast = require(tmp.Cast), Rules = require(tmp.Rules),
			Sky = if shared:FindFirstChild("SkydiveConfig") then require(shared.SkydiveConfig) else nil }
	end)
	shared:Destroy()
	assert(ok, "the modules do not run: " .. tostring(res))
	return res
end

----------------------------------------------------------------------------------------
-- THE PLACE: where JETT can stand (67's rule)
----------------------------------------------------------------------------------------
local state = { stage = "start", finished = false, report = nil :: string? }
_G.MX_QuestsSky = state
local function finish(text: string): string
	state.finished, state.report, state.stage = true, text, "done"
	return text
end
local function cast(x: number, z: number, y0: number, y1: number, include: { Instance }?): RaycastResult?
	local p = RaycastParams.new()
	p.IgnoreWater = true
	if include then
		p.FilterType = Enum.RaycastFilterType.Include
		p.FilterDescendantsInstances = include
	end
	return workspace:Raycast(V3(x, y0, z), V3(0, y1 - y0, 0), p)
end
local function standAt(x: number, z: number, toward: Vector3): (number?, number?, string?)
	local hit = cast(x, z, 700, 300)
	if not hit then return nil, nil, "nothing under the spot" end
	if hit.Instance.Name ~= "Sidewalk" then return nil, nil, "stands on " .. hit.Instance:GetFullName() .. ", not a sidewalk" end
	local y = hit.Position.Y
	if cast(x, z, y + 7, y + 400) then return nil, nil, "not under the open sky" end
	local op = OverlapParams.new()
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(x, y + 3.3, z), V3(5, 6, 5), op) do
		if p.Name ~= "Sidewalk" and p ~= workspace.Terrain then return nil, nil, "in his box: " .. p:GetFullName() end
	end
	for d = 6, 20, 2 do
		local r = cast(x + toward.X * d, z + toward.Z * d, y + 12, y - 6, { map.Roads })
		if r and r.Instance.Name == "Deck" then return y, d, nil end
	end
	return nil, nil, "no road within 20 studs ahead"
end
local function findSpot(): (any?, string?)
	local why = nil
	for _, s in { 0, 6, -6, 12, -12, 18, -18, 24, -24 } do
		local x, z = JETT.x + JETT.along.X * s, JETT.z + JETT.along.Z * s
		local y, d, w = standAt(x, z, JETT.toward)
		if y then return { pos = V3(x, y, z), look = JETT.toward, road = d, moved = s }, nil end
		why = why or w
	end
	return nil, why
end

----------------------------------------------------------------------------------------
-- THE BLOCKS
----------------------------------------------------------------------------------------
local function build(base: { [string]: string }, spot: any): { [string]: string }
	local config, places, cast_ = base.Config, base.Places, base.Cast
	local p, t = spot.pos, spot.pos + spot.look * 30
	places = after(places, "\tSpots = {\n", ("\t\t-- JETT: on a sidewalk (its top) in front of his parachute kiosk, facing the avenue; found in the place by 66b_quests_skydive.lua\n\t\t%s = { cf = at(%s, %s, %s, %s, %s), district = %q, inside = false },\n"):format(
		PERSON.spot, f(p.X), f(p.Y), f(p.Z), f(t.X), f(t.Z), JETT.district))
	cast_ = after(cast_, "Cast.People = {\n", table.concat(PERSON.cast))
	config = after(config, "Config.People = {\n", "\t-- CLOUD NINE's jump instructor (66b_quests_skydive.lua): gives LEAP OF FAITH (V5 2026-11-28: no sale; gliders are in the shop)\n\tjett = { " .. PERSON.config .. " },\n")
	config = after(config, "Config.Hello = {\n", ("\tjett = %q,\n"):format(PERSON.hello))
	local Q = QUEST
	config = after(config, "Config.Missions = {\n", table.concat({
		"\t-- CLOUD NINE (66b_quests_skydive.lua, 2026-11-22; SKYDIVE 3 2026-11-26; SKYDIVE 4 2026-11-27): JETT's skydive. Kind\n",
		"\t-- \"skydive\" (MissionService + Services/SkydiveService: the intro's film, the dive from 10,000 over the cloud sea, `need`\n",
		"\t-- of the 45 rings in one dive (V5 2026-11-28: 20), the islet, back in your own car). NOT IN AN ARC: an arc would hold THE BOSS's GETAWAY back\n",
		"\t-- behind a $25,000 glider (Rules.arcsDone needs every arc). needs = \"parachute\": it can't start without a glider (MissionService).\n",
		("\t%s = { giver = %q, kind = %q, need = %d, reward = %d, title = %q, icon = %q, needs = %q,\n"):format(Q.id, Q.giver, Q.kind, Q.need, Q.reward, Q.title, Q.icon, Q.needs),
		"\t\tconvo = { offer = \"jett_offer\", progress = \"jett_progress\", done = \"jett_done\" } },\n",
	}))
	do
		local a = string.find(config, '"getaway",\n}', 1, true)
		assert(a, "Config.Order's end not found")
		assert(not string.find(config, '"getaway",\n}', a + 1, true), "Config.Order's end not unique")
		config = string.sub(config, 1, a - 1) .. ORDER_OPEN .. '"' .. Q.id .. '", ' .. ORDER_CLOSE .. string.sub(config, a)
	end
	local convos = {}
	for _, row in LINES do
		table.insert(convos, "\t" .. row[1] .. " = {\n")
		for i, l in row[2] do
			table.insert(convos, ("\t\t{ who = \"npc\", text = %q, emote = %q%s },\n"):format(l[1], l[2], if i == 1 then ', shot = "close"' else ""))
		end
		table.insert(convos, "\t},\n")
	end
	config = after(config, "Config.Convos = {\n", table.concat(convos))
	return { Config = config, Places = places, Cast = cast_ }
end

----------------------------------------------------------------------------------------
-- THE CHECKS (on a probe's modules)
----------------------------------------------------------------------------------------
local function verify(F: any, base: any?): (string, number)
	local Config, Places, Cast, Rules, Sky = F.Config, F.Places, F.Cast, F.Rules, F.Sky
	local out, n, bad = {}, 0, 0
	local function need(cond: any, what: string, info: any?)
		n += 1
		if not cond then
			bad += 1
			table.insert(out, "FAIL " .. what .. (if info ~= nil then "  (" .. tostring(info) .. ")" else ""))
		end
	end
	local function info(s: string) table.insert(out, "     " .. s) end
	local m = Config.Missions[QUEST.id]
	need(m ~= nil, "LEAP OF FAITH in Config.Missions")
	if m then
		need(m.giver == "jett" and m.kind == "skydive" and m.need == 20 and m.need == QUEST.need and m.reward == QUEST.reward and m.time == nil, "its row: JETT, skydive, need 20, $9,000, no clock", m.need)
		need(m.arc == nil and m.after == nil and m.unlock == nil, "not in an arc, nothing before it")
		need(m.needs == "parachute", "needs the parachute")
		for _, key in { "offer", "progress", "done" } do
			need(type(Config.Convos[m.convo[key]]) == "table", "its convo " .. key)
		end
		local first, isFirst = Rules.payout(m.reward, 0, QUEST.id)
		local again = Rules.payout(m.reward, 1, QUEST.id)
		need(first == 9000 and isFirst == true and again == 2250, "pays $9,000 first, then $2,250 a repeat", ("%d / %d"):format(first, again))
		need(Rules.unlocked(QUEST.id, {}), "open from the start")
		need((Rules.offers({}, nil, nil) :: any).jett == QUEST.id, "JETT has the \"!\" for a fresh player")
	end
	local order = {}
	for i, id in Config.Order do order[id] = i end
	need(order[QUEST.id] ~= nil and order.getaway == #Config.Order and order[QUEST.id] < order.getaway, "in Config.Order before GETAWAY, GETAWAY last")
	-- THE BOSS's GETAWAY: the arcs as before (no arc added)
	if base then
		local B = probe(base)
		local a0, a1 = {}, {}
		for _, a in B.Rules.arcs() do table.insert(a0, a.id .. ":" .. #a.missions) end
		for _, a in Rules.arcs() do table.insert(a1, a.id .. ":" .. #a.missions) end
		need(table.concat(a0, ",") == table.concat(a1, ","), "the arcs unchanged: THE BOSS's GETAWAY needs no more than before", table.concat(a1, ","))
	end
	local person = Config.People.jett
	need(person ~= nil and person.spot == PERSON.spot, "JETT in Config.People")
	need(Cast.People.jett ~= nil, "JETT in Cast.People")
	need(Config.Hello.jett == PERSON.hello and type(Config.Convos[PERSON.hello]) == "table", "JETT's hello")
	local spot = person and Places.Spots[person.spot]
	need(spot ~= nil and typeof(spot.cf) == "CFrame", "his spot in Places.Spots")
	if spot then
		local p = spot.cf.Position
		need(p.X < JETT.lot.x0 and JETT.lot.x0 - p.X <= 30 and p.Z >= JETT.lot.z0 - 30 and p.Z <= JETT.lot.z1 + 30, "he stands in front of the kiosk's lot", ("(%.1f, %.2f, %.1f)"):format(p.X, p.Y, p.Z))
		local y, _, why = standAt(p.X, p.Z, spot.cf.LookVector)
		need(y ~= nil and math.abs(y - p.Y) < 0.05, "his spot: on a sidewalk at its top, open sky, a road ahead (the place as it stands)", why)
	end
	-- every line only JETT's, no player lines, no "Tesla"
	local lineOk = true
	for _, row in LINES do
		local c = Config.Convos[row[1]]
		if type(c) ~= "table" then
			lineOk = false
		else
			for _, l in c do
				local words = select(2, string.gsub(l.text, "%S+", ""))
				if l.who ~= "npc" or string.find(string.lower(l.text), "tesla", 1, true) or words < 4 or words > 16 then
					lineOk = false
				end
			end
		end
	end
	need(lineOk, "JETT's lines: only his, 4 .. 16 words, no \"Tesla\"")
	-- the sale's numbers agree with the data here
	need(Sky ~= nil, "Shared.SkydiveConfig in the place (push it first)")
	if Sky then
		need(Sky.Shop.Npc == "jett" and Sky.Mission.Id == QUEST.id and Sky.Mission.Need == QUEST.need, "SkydiveConfig's Shop.Npc / Mission agree")
		-- V5 2026-11-28: no sale any more: no Shop.Convo, no "jett_sell" in the place's Convos
		need(Sky.Shop.Convo == nil and Config.Convos.jett_sell == nil, "no sale: SkydiveConfig.Shop.Convo gone, no jett_sell lines")
		-- V5 2026-11-28: twenty = SkydiveConfig.Mission.Need (a plain number) and at most the course's 45
		local total = if type(Sky.Rings) == "table" and type(Sky.Rings.List) == "table" then #Sky.Rings.List else 0
		need(total == TOTAL and QUEST.need == 20 and QUEST.need == Sky.Mission.Need and QUEST.need <= total, ("need %d = SkydiveConfig.Mission.Need, at most the %d rings"):format(QUEST.need, TOTAL), total)
		need(Sky.Enabled == true, "SkydiveConfig.Enabled is true (skydiving back on)")
		need(Sky.Launch.Apex.Y == 10000 and type(Sky.Sky) == "table", "the pushed SkydiveConfig is SKYDIVE 4's (the apex at 10,000, the Sky block)")
		need(type(Sky.Canopy) == "table" and Sky.Canopy.OpenMaxY == nil and Sky.Canopy.Cooldown == 0.35 and type(Sky.Sfx) == "table",
			"the pushed SkydiveConfig is V5's (no OpenMaxY, Cooldown 0.35, the Sfx table)")
		-- the new flow's words in JETT's lines (V5 2026-11-28): twenty rings, a glider, the target, the clouds, the vest, the
		-- bouncer; never "parachute", "twenty-three", "ten", "six" or the old ride
		local all = {}
		for _, row in LINES do
			for _, l in row[2] do
				table.insert(all, string.lower(l[1]))
			end
		end
		local text = table.concat(all, " | ")
		need(string.find(text, NEED_WORD, 1, true) ~= nil and string.find(text, "glider", 1, true) ~= nil and string.find(text, "target", 1, true) ~= nil
			and string.find(text, "cloud", 1, true) ~= nil and string.find(text, "bouncer", 1, true) ~= nil and string.find(text, "vest", 1, true) ~= nil
			and not string.find(text, "parachute", 1, true) and not string.find(text, "twenty-three", 1, true) and not string.find(text, "%f[%a]ten%f[%A]")
			and not string.find(text, "%f[%a]six%f[%A]") and not string.find(text, "ride up", 1, true) and not string.find(text, "flies you", 1, true),
			"JETT's lines are V5's (twenty, glider, target, clouds, vest, bouncer; no \"parachute\", \"twenty-three\", \"ten\")")
		need(Config.Missions[Sky.Shop.OfferId] == nil, "the old sale's id is no mission id")
	end
	info(("LEAP OF FAITH: $%d first clear, $%d a repeat (once per %d s): at most $%d an hour of repeats"):format(QUEST.reward, math.floor(QUEST.reward * Rules.Repeat.share + 0.5),
		Rules.Repeat.cooldown, math.floor(QUEST.reward * Rules.Repeat.share + 0.5) * math.floor(3600 / Rules.Repeat.cooldown)))
	table.insert(out, 1, ("CHECKS: %d, %d failed"):format(n, bad))
	return table.concat(out, "\n"), bad
end

local function recordFolder(create: boolean): Instance?
	local SS = game:GetService("ServerStorage")
	local root = SS:FindFirstChild("MXRemoved")
	local r = root and root:FindFirstChild("QuestsSky")
	if not r and create then
		if not root then
			root = Instance.new("Folder")
			root.Name = "MXRemoved"
			root.Parent = SS
		end
		r = Instance.new("Folder")
		r.Name = "QuestsSky"
		r.Parent = root
	end
	return r
end
local function oldText(cur: { [string]: string }): string
	local t = {}
	local record = recordFolder(false)
	for _, name in NAMES do
		local was = if record then record:GetAttribute(name) else nil
		local now = sum(strip(cur[name]))
		table.insert(t, ("%s outside the MX SKYDIVE blocks: %s"):format(name, if was == nil then "no fingerprint kept (never applied here)"
			elseif was == now then "identical to what stood at the last apply (" .. now .. ")" else "CHANGED since the last apply (" .. tostring(was) .. " -> " .. now .. "): another session's edit, or a fault"))
	end
	return table.concat(t, "\n")
end

local cur = sources()
if mode == "check" then
	local text = verify(probe(nil), nil)
	return finish("CHECK (the modules as they stand)\n" .. text .. "\n" .. oldText(cur))
end
local base = {}
for _, name in NAMES do base[name] = strip(cur[name]) end
if mode == "undo" then
	for name, src in base do
		local fn, err = loadstring(src, "=" .. name)
		assert(fn, name .. " does not compile without the blocks: " .. tostring(err))
	end
	assert(robbery(base.Config) == robbery(cur.Config), "taking the blocks out would change the ROBBERY PLACES block")
	C.waypoint("Before MX skydive quest (undo)")
	local sizes = {}
	for _, name in NAMES do
		if base[name] ~= cur[name] then SES:UpdateSourceAsync(M[name], function() return base[name] end) end
		table.insert(sizes, ("%s %d -> %d bytes"):format(name, #cur[name], #base[name]))
	end
	C.waypoint("MX skydive quest (undo)")
	local left = oldText(sources())
	local record = recordFolder(false)
	if record then record:Destroy() end
	return finish("skydive quest undo: " .. table.concat(sizes, ", ") .. " (blocks removed)\n" .. left)
end

-- dry / apply
local Base = probe(base)
assert(Base.Config.Missions[QUEST.id] == nil, "a mission " .. QUEST.id .. " stands outside this builder's blocks")
assert(Base.Config.People.jett == nil and Base.Cast.People.jett == nil and Base.Places.Spots[PERSON.spot] == nil, "JETT stands outside this builder's blocks")
for _, row in LINES do assert(Base.Config.Convos[row[1]] == nil, row[1] .. ": a convo of that key stands outside this builder's blocks") end
state.stage = "spot"
local spot, why = findSpot()
local head = { (if mode == "dry" then "DRY RUN (nothing written)" else "APPLY") }
if not spot then
	table.insert(head, "JETT: NO PLACE TO STAND near (" .. JETT.x .. ", " .. JETT.z .. "): " .. tostring(why))
	return finish(table.concat(head, "\n") .. "\nnothing to write")
end
table.insert(head, ("JETT stands at (%.1f, %.2f, %.1f) on a sidewalk, the road %d studs ahead%s"):format(spot.pos.X, spot.pos.Y, spot.pos.Z, spot.road,
	if spot.moved ~= 0 then (" (moved %d along the sidewalk from the planned spot)"):format(spot.moved) else ""))
local new = build(base, spot)
for _, name in NAMES do
	local fn, err = loadstring(new[name], "=" .. name)
	assert(fn, name .. " does not compile: " .. tostring(err))
	assert(strip(new[name]) == base[name], name .. ": taking the new blocks out does not give the old text back")
end
assert(robbery(new.Config) == robbery(cur.Config), "the ROBBERY PLACES block would change")
state.stage = "checks"
local text, fails = verify(probe(new), base)
table.insert(head, text)
if mode == "dry" then
	for _, name in NAMES do table.insert(head, ("%s would go %d -> %d bytes"):format(name, #cur[name], #new[name])) end
	return finish(table.concat(head, "\n"))
end
if fails > 0 and opts.force ~= true then
	return finish("REFUSED, NOTHING WRITTEN (" .. fails .. " checks failed; opts.force writes anyway)\n" .. table.concat(head, "\n"))
end
C.waypoint("Before MX skydive quest (apply)")
local record = recordFolder(true) :: Instance
for _, name in NAMES do
	SES:UpdateSourceAsync(M[name], function() return new[name] end)
	record:SetAttribute(name, sum(base[name]))
	table.insert(head, ("%s %d -> %d bytes"):format(name, #cur[name], #new[name]))
end
C.waypoint("MX skydive quest (apply)")
local back = sources()
for _, name in NAMES do
	assert(back[name] == new[name], name .. ": the script read back is not what was written")
end
table.insert(head, oldText(back))
return finish(table.concat(head, "\n"))
