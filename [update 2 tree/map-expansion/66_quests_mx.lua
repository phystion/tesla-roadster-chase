-- map-expansion/66_quests_mx.lua: MORE QUESTS FOR JACKPOT CITY AND CORAL KEY, as data in the game's own mission system
-- (ReplicatedStorage.Shared.Missions: Config, Places, Cast). No new code, no new parts: six quests of the kinds the game
-- already has, on what the two cities have. Contract: contracts/M_quests_new_cities.md with the coordinator's change of
-- 2026-11-21 (reports/M.md "CHANGE TO THE CONTRACT"): the cities already hold the coordinator's five quests (blocks
-- "MX QUESTS": ACE, DICE, REEF, KAI; deliver and escape quests; arcs "jackpot" and "coral"). This builder ADDS to those two
-- arcs, after their quests, in its own blocks "MX QUESTS 2", and never touches the "MX QUESTS" blocks:
--   JACKPOT CITY  NEON MILE     ACE   rings   ten gates over the Strip, two a block, both ways from his table, on a clock
--                 LONG ODDS     DICE  reach   out the Mesa Road into its nearest stunt bay, on a clock
--                 HIGH WIRE     LUX   tokens  a roof run: up a wall, then roof to roof over the neon roofs, every roof a
--                                             checkpoint pad (a fall fades back onto the last roof), every hop flown for a
--                                             stock car by the game's own reach rules ([UPDATE TREES/heist/tools/world_reach.lua)
--   CORAL KEY     BEACH BALLS   KAI   tokens  beach balls (the tokens' "balloon" look) in a slalom down the boulevard, on a clock
--                 OVER THE TOP  FINN  reach   north off the island up to the top of the sea bridge, on a clock
--                 ISLAND RECORD REEF  rings   one lap of the ring road through twelve gates, either way round, on a clock
-- Two new people (LUX, neon fitter, on the Strip's west sidewalk; FINN, ferry captain, on a Coral Key avenue's sidewalk),
-- dressed from catalog pieces the cast already wears. Only they talk.
-- WHAT IS READ FROM THE PLACE WHEN IT RUNS (never assumed): the sidewalk under each new person and the road beside them; the
-- road under every gate and ball; Map.MXBuildings.FillJ's roofs (attribute C2Rect, a ray grid for the flat top) and the
-- chain of roofs whose every hop passes world_reach; the stunt bays standing in Map.MXLand.StuntBays*; the sea bridge's
-- decks in Map.Roads (the highest stretch nearest FINN); ACE's, DICE's, REEF's and KAI's spots (from the modules).
--   C.run("66_quests_mx.lua", mode[, opts])   C = this folder's common.lua (any region; nothing here reads the layout)
--   mode "dry"    plans, builds the three new sources, checks them on a throw-away copy of the modules: writes nothing
--        "apply"  the same, then writes the three scripts (ScriptEditorService) between two waypoints; refuses when a quest
--                 could not be placed or a check failed (opts.force = true writes anyway)
--        "undo"   takes this builder's blocks out again (the "MX QUESTS" blocks stay)
--        "check"  reads the modules as they stand and runs every check on them
--   opts.skip = { highwire = true, ... }: leave a quest out (the arc's chain closes over it; a person left with no quest
--   is left out too). Progress and the last report: _G.MX_Quests2 (the MCP's waiter may give up after ~30 s: poll it).
local C, mode, opts = ...
opts = if type(opts) == "table" then opts else {}
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
local SES = game:GetService("ScriptEditorService")
local M = game:GetService("ReplicatedStorage").Shared.Missions
local map = C.map
local V3 = Vector3.new

----------------------------------------------------------------------------------------
-- THE NUMBERS (everything the planning session may want to change is in this section)
----------------------------------------------------------------------------------------
-- CORAL KEY MOVES (the fourth world layout, layouts/south.lua SHIFT: (-800, -1600) from where stage 1 built it): every
-- Coral Key place below is the island AS FIRST BUILT (ring box x 5,500 .. 11,000, z 6,400 .. 8,900) plus this ONE offset
-- (x and z). "auto" = read from the place when it runs: where the ring road's decks (Map.Roads.MXSouth.CRing) stand
-- against where they were first built. To force it, write a Vector3 here, e.g. V3(-800, 0, -1600). After any move of
-- the island: "apply" again. (The sea bridge is found in the place, not from numbers.)
local CORAL_OFFSET: any = Vector3.new(-800, 0, -1600) -- (the planning session, 2026-11-22: "auto" read (-831, -1631) from the fourth layout's ring decks and put FINN on a road)

local JACKPOT = {
	-- layouts/main.lua: the Strip x 400 (52 wide), z -4,200 .. -7,400, cross streets every 640
	strip = { x = 400, cross = { -4200, -4840, -5480, -6120, -6760, -7400 }, ringRadius = 18, over = 7 },
	-- LUX: the Strip's west sidewalk (x 360 .. 374), in the block north of ACE's, between two kerb palms
	lux = { x = 367, z = -6440, along = V3(0, 0, 1), toward = V3(1, 0, 0) },
	-- the Mesa Road's line (layouts/main.lua MesaRoad's verts): a stunt bay within `near` of it is "on the Mesa Road"
	mesa = { V3(8998, 0, -4544), V3(7200, 0, -4544), V3(4600, 0, -5480), V3(1300, 0, -5480) },
}
local CORALKEY = {
	-- layouts/south.lua: the ring road's box (66 wide, corners radius 600); the gates stand mid-way between its junctions
	ring = { x0 = 5500, z0 = 6400, x1 = 11000, z1 = 8900, r = 600, half = 33, ringRadius = 20, over = 7 },
	gatesX = { 6792, 7764, 8736, 9708 }, -- on the north and the south side
	gatesZ = { 7417, 7882 }, -- on the west and the east side
	-- the boulevard z 7,650 (52 wide) between the two wide avenues; a ball every `step`, `sway` either side of the middle
	boulevard = { z = 7650, x0 = 7800, x1 = 9180, step = 60, sway = 12, over = 3.5, avenues = { 7278, 7764, 8250, 8736, 9222 }, clear = 30, least = 12 },
	-- FINN: the east sidewalk (x 8268 .. 8280) of the avenue x 8,250, whose north end runs on over the ring to the bridge
	finn = { x = 8274, z = 6930, along = V3(0, 0, 1), toward = V3(-1, 0, 0) },
}
-- THE ROOF RUN (HIGH WIRE): which roofs, how far a hop may be before it is even flown, what a hop must pass
local ROOF = {
	folder = "FillJ", -- Map.MXBuildings.<folder>
	count = 6, least = 4, -- roofs in the run: as many as `count`, never fewer than `least`
	shares = { 0.7, 0.5 }, -- the pad tried: this share of the building's footprint, flat within `flat` at 9 rays
	flat = 0.75, padMin = 26, padMax = 60,
	firstMax = 170, -- the first roof (driven up its wall from the street) no higher than this
	gapMax = 80, riseMax = 45, dropMax = 60, maxEdges = 420, -- the hops worth flying (footprint to footprint, studs)
	need = { "A", "B", "C" }, spare = 0.5, -- world_reach's techniques a hop must pass; FLY left after technique A (s)
	token = 3, -- a token this far over each roof
}
local BAY = { near = 150, maxAway = 9000, at = { 70, 60, 80, 90, 100, 110, 120 }, size = V3(52, 12, 40) } -- (at: studs along the apron tried for the zone)
-- the sea bridge FINN sends you up: the road folders whose name holds `name` (HaloBridge, HaloBridgeStub0 / 1: it lands on
-- the ring at his avenue; "CoastBridge" is the other one), its decks `minTop`+ up (the fourth layout's Halo Bridge tops
-- out at y 43.8, stage 1's at 57; the mainland's HaloBridgeNorth is a ground road and falls out by its height)
local BRIDGE = { name = "HaloBridge", minTop = 30, size = V3(72, 14, 72), over = 7 }
-- The clocks: seconds = the way's length x slack / pace, rounded up to 5. pace 48 studs/s = 40 % of a stock car's top
-- speed (120), the game's own standard (Config's note on OPENING NIGHT); the lap is on a highway: 60 (50 %).
local CLOCK = {
	neonmile = { pace = 48, slack = 1 }, longodds = { pace = 48, slack = 1.15 }, beachballs = { pace = 48, slack = 1.25 },
	overthetop = { pace = 48, slack = 1.15 }, coralloop = { pace = 60, slack = 1 },
}
local STOCK_TOP = 120 -- studs/s, for the checks' pace lines only
-- THE ARCS: each city's quests hang after the last quest of the coordinator's arc there (nil = open from the start)
local AFTER = { jackpot = "hotstreak", coral = "islandhop" }
-- THE QUESTS, each arc's in its order (every one after the one before it). key = its convo keys' stem.
local QUESTS = {
	{ id = "neonmile", arc = "jackpot", giver = "ace", kind = "rings", course = "course_neonmile", reward = 5400, title = "NEON MILE", icon = "m_megajump", key = "ace_mile" },
	{ id = "longodds", arc = "jackpot", giver = "dice", kind = "reach", zone = "zone_mesabay", reward = 6600, title = "LONG ODDS", icon = "m_lookout", key = "dice_odds" },
	{ id = "highwire", arc = "jackpot", giver = "lux", kind = "tokens", course = "course_highwire", reward = 10000, title = "HIGH WIRE", icon = "m_skyline", key = "lux" },
	{ id = "beachballs", arc = "coral", giver = "kai", kind = "tokens", course = "course_beachballs", reward = 5400, title = "BEACH BALLS", icon = "m_firstflight", key = "kai_balls" },
	{ id = "overthetop", arc = "coral", giver = "finn", kind = "reach", zone = "zone_bridgetop", reward = 6600, title = "OVER THE TOP", icon = "m_lookout", key = "finn" },
	{ id = "coralloop", arc = "coral", giver = "reef", kind = "rings", course = "course_coralloop", reward = 9000, title = "ISLAND RECORD", icon = "m_megajump", key = "reef_loop" },
}
local REWARD = { min = 5000, max = 10000 } -- (the coordinator's range for these six)
-- THE NEW PEOPLE (their Config row, their Cast row as text: every catalog id is one the existing cast wears)
local PEOPLE = {
	lux = {
		spot = "spot_jackpot_neon", district = "JackpotCity", hello = "lux_hello",
		config = 'name = "LUX", role = "Neon Fitter", spot = "spot_jackpot_neon", color = C3(255, 96, 200)',
		cast = {
			"\t-- LUX, neon fitter (Jackpot City): orange zip hoodie, black sweats, goggles pushed up, blonde ponytail\n",
			"\tlux = {\n\t\thead = 140710522436831,\n\t\thair = \"9244095135\",\n\t\that = \"10748238\",\n",
			"\t\tlayered = { { 6984765766, \"Jacket\", 2 }, { 6984763785, \"Pants\", 1 } },\n",
			"\t\tskin = SKIN[2], torso = SKIN[2], legs = SKIN[2],\n",
			"\t\theight = 0.99, width = 0.96, idle = \"rthro\", extras = { \"think\" }, jaw = 1, gender = \"f\",\n\t},\n",
		},
	},
	finn = {
		spot = "spot_coral_ferry", district = "CoralKey", hello = "finn_hello",
		config = 'name = "FINN", role = "Ferry Captain", spot = "spot_coral_ferry", color = C3(96, 170, 255)',
		cast = {
			"\t-- FINN, ferry captain (Coral Key): captain's hat, beard, black leather jacket over a striped T-shirt, white trousers\n",
			"\tfinn = {\n\t\thead = 97709344552035,\n\t\thair = \"9244021842\",\n\t\that = \"1098283\",\n",
			"\t\tlayered = { { 9119670803, \"TShirt\", 1 }, { 7192549218, \"Jacket\", 2 }, { 7192681239, \"Pants\", 1 } },\n",
			"\t\tskin = SKIN[3], torso = SKIN[3], legs = SKIN[3],\n",
			"\t\theight = 1.03, width = 1.06, idle = \"elder\", extras = { \"salute\" }, jaw = 0.95, gender = \"m\",\n\t},\n",
		},
	},
}
local PEOPLE_ORDER = { "lux", "finn" }
-- THE LINES (only people talk; 4 .. 16 words; never "Tesla"; no thanks line says to come back). lead = a last thanks
-- line that names the next quest's person: said only while that quest (`to`) is the next one of the arc.
local LINES = {
	ace_mile_offer = { { "The Strip's lights went dark. Bad for business, worse for my mood.", "think" }, { "Drive through every gate, both ways from my table. Light it up!", "point" } },
	ace_mile_progress = { { "Every gate on the Strip, north and south. The house is watching!", "point" } },
	ace_mile_done = { { "Look at that glow. The Strip hasn't shone like this in years.", "happy" }, lead = { to = "longodds", "Dice has a wager with your name on it.", "point" } },
	dice_odds_offer = { { "I bet the whole table you'd reach the stunt bay in time.", "laugh" }, { "It's out on the Mesa Road. Don't make me lose my shoes!", "point" } },
	dice_odds_progress = { { "East on the Mesa Road, then pull into the stunt bay. Go, go!", "point" } },
	dice_odds_done = { { "You made it! Double or nothing just paid double!", "cheer" }, lead = { to = "highwire", "Lux fixes the neon up on the roofs. She needs a driver.", "point" } },
	lux_hello = { { "Every sign on the Strip is my work. Mind the wet paint.", "wave" }, { "Dice knows everybody in this town. Start with her.", "point" } },
	lux_offer = { { "My roof signs keep blowing fuses. Every one on a different roof.", "think" }, { "Drive up the wall and hop roof to roof. Grab every fuse!", "point" } },
	lux_progress = { { "Up the wall, then roof to roof. Don't look down!", "point" } },
	lux_done = { { "Every sign is buzzing! Jackpot City never looked so bright.", "cheer" }, { "You've got a head for heights. And for neon.", "laugh" } },
	kai_balls_offer = { { "A gust blew every beach ball off my beach. Every single one.", "confused" }, { "They're bouncing down the boulevard. Pop them before the traffic does!", "point" } },
	kai_balls_progress = { { "Beach balls, all along the boulevard. Drive right through them!", "point" } },
	kai_balls_done = { { "All popped. My beach is officially ball free.", "laugh" }, lead = { to = "overthetop", "Finn by the north bridge keeps grumbling. Go cheer him up.", "point" } },
	finn_hello = { { "Thirty years I ran the ferry. Then they built that bridge.", "shrug" }, { "Kai the lifeguard might have work for you first.", "point" } },
	finn_offer = { { "They say the bridge beats my old ferry. I timed that ferry.", "disagree" }, { "Get to the very top of the bridge before my watch runs out!", "point" } },
	finn_progress = { { "North off the island, up to the top of the bridge. Hurry!", "point" } },
	finn_done = { { "Faster than my ferry ever was. Fine. It's a good bridge.", "laugh" }, lead = { to = "coralloop", "Reef times laps of the island road. Show him that speed.", "point" } },
	reef_loop_offer = { { "The Coral Loop runs right round the island. Nobody holds the record.", "think" }, { "One full lap, through every gate, either way round. Go!", "point" } },
	reef_loop_progress = { { "Every gate on the loop road, all the way round!", "point" } },
	reef_loop_done = { { "A full lap! That's the island record, and it's all yours.", "cheer" } },
}

----------------------------------------------------------------------------------------
-- TEXT: this builder's blocks in a script's source
----------------------------------------------------------------------------------------
local BEGIN, END = "-- MX QUESTS 2 BEGIN (generated by [update 2 tree/map-expansion/66_quests_mx.lua)\n", "-- MX QUESTS 2 END\n"
local ORDER_OPEN, ORDER_CLOSE = "--[[MX2]] ", "--[[/MX2]] "
local NAMES = { "Config", "Places", "Cast" }

local function strip(src: string): string
	src = string.gsub(src, "\r", "")
	while true do
		local a = string.find(src, BEGIN, 1, true)
		if not a then break end
		local _, b = string.find(src, END, a, true)
		assert(b, "a MX QUESTS 2 block with no end")
		src = string.sub(src, 1, a - 1) .. string.sub(src, b + 1)
	end
	local a = string.find(src, ORDER_OPEN, 1, true)
	if a then
		local _, b = string.find(src, ORDER_CLOSE, a, true)
		assert(b, "the MX2 order mark with no end")
		src = string.sub(src, 1, a - 1) .. string.sub(src, b + 1)
	end
	return src
end
local function after(src: string, anchor: string, text: string): string
	local a, b = string.find(src, anchor, 1, true)
	assert(a, "anchor not found: " .. anchor)
	return string.sub(src, 1, b) .. BEGIN .. text .. END .. string.sub(src, b + 1)
end
local function f(n: number): string
	return (string.gsub(string.format("%.2f", n), "%.?0+$", ""))
end
local function v3(p: Vector3): string
	return ("V3(%s, %s, %s)"):format(f(p.X), f(p.Y), f(p.Z))
end
local function atText(p: Vector3, look: Vector3): string
	local t = p + look * 30
	return ("at(%s, %s, %s, %s, %s)"):format(f(p.X), f(p.Y), f(p.Z), f(t.X), f(t.Z))
end
local function lookText(p: Vector3, dir: Vector3): string
	return ("CFrame.lookAt(%s, %s)"):format(v3(p), v3(p + dir * 10))
end
-- a text's fingerprint (Adler-32), to say later whether the scripts outside this builder's blocks are still the same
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
-- a throw-away copy of the Missions folder beside the real one (a module that reaches up to Shared still finds it),
-- with other sources if given; the four modules required from it
local function probe(src: { [string]: string }?): any
	-- (the planning session, 2026-11-22: a copy of the whole Shared folder, not of Missions alone: Config requires
	-- Shared.BankHeist, and in edit mode a plain require of the standing module hands back the copy cached before
	-- the bank session's last push (no Places table: "Config:279: attempt to iterate over a nil value"))
	local shared = M.Parent:Clone()
	shared.Name = "__MX2SharedProbe"
	local tmp = shared.Missions
	local ok, res = pcall(function()
		for name, text in src or {} do
			local okSet = pcall(function() tmp[name].Source = text end)
			if not okSet then SES:UpdateSourceAsync(tmp[name], function() return text end) end
		end
		shared.Parent = M.Parent.Parent
		return { Config = require(tmp.Config), Places = require(tmp.Places), Cast = require(tmp.Cast), Rules = require(tmp.Rules) }
	end)
	shared:Destroy()
	assert(ok, "the modules do not run: " .. tostring(res))
	return res
end

----------------------------------------------------------------------------------------
-- THE PLACE: vertical rays, what a person stands on, a road under a point
----------------------------------------------------------------------------------------
local state = { stage = "start", done = 0, total = 0, finished = false, report = nil :: string? }
_G.MX_Quests2 = state
local sliceAt = os.clock()
local function breathe()
	if os.clock() - sliceAt > 0.05 then
		task.wait()
		sliceAt = os.clock()
	end
end
-- a ray straight down (or up) at (x, z) from y0 to y1; include = only these instances' descendants
local function cast(x: number, z: number, y0: number, y1: number, include: { Instance }?): RaycastResult?
	local p = RaycastParams.new()
	p.IgnoreWater = true
	if include then
		p.FilterType = Enum.RaycastFilterType.Include
		p.FilterDescendantsInstances = include
	end
	return workspace:Raycast(V3(x, y0, z), V3(0, y1 - y0, 0), p)
end
local function flat(v: Vector3): Vector3
	local q = V3(v.X, 0, v.Z)
	return if q.Magnitude > 1e-3 then q.Unit else V3(0, 0, -1)
end
local function flatDist(a: Vector3, b: Vector3): number
	return V3(a.X - b.X, 0, a.Z - b.Z).Magnitude
end
local function seconds(id: string, way: number): number
	local c = CLOCK[id]
	return math.max(30, math.ceil(way * c.slack / c.pace / 5) * 5)
end
-- A road's top at (x, z): (y, nil) or (nil, why). The highest part named Deck of Map.Roads there (the new roads' and the
-- bridges' surface: city2/40_roads.lua), nothing over it for 60 studs (a lamp's head, a sign, a building, a stunt).
local function roadTop(x: number, z: number): (number?, string?)
	local hit, from = nil, 600
	for _ = 1, 6 do
		hit = cast(x, z, from, -40, { map.Roads })
		if not hit or hit.Instance.Name == "Deck" then break end
		from = hit.Position.Y - 0.05
	end
	if not hit then return nil, "no road under it" end
	if hit.Instance.Name ~= "Deck" then return nil, "no road deck under it (" .. hit.Instance:GetFullName() .. ")" end
	local y = hit.Position.Y
	local over = cast(x, z, y + 60, y - 1)
	if not over or math.abs(over.Position.Y - y) > 0.6 then
		return nil, "over the road there: " .. (if over then over.Instance:GetFullName() else "nothing hit")
	end
	return y, nil
end
-- Can a person stand at (x, z), looking `toward`? (feet y, how far the road is, nil) or (nil, nil, why): a part named
-- Sidewalk under the feet (a ray), open sky, nothing in their box, a road surface within 20 studs ahead.
local function standAt(x: number, z: number, toward: Vector3): (number?, number?, string?)
	local hit = cast(x, z, 30, -12)
	if not hit then return nil, nil, "nothing under the spot" end
	if hit.Instance.Name ~= "Sidewalk" then return nil, nil, "stands on " .. hit.Instance:GetFullName() .. ", not a sidewalk" end
	local y = hit.Position.Y
	if cast(x, z, y + 7, y + 400) then return nil, nil, "not under the open sky" end
	local op = OverlapParams.new()
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(x, y + 3.3, z), V3(5, 6, 5), op) do
		if p.Name ~= "Sidewalk" and p ~= workspace.Terrain then return nil, nil, "in their box: " .. p:GetFullName() end
	end
	for d = 6, 20, 2 do
		local r = cast(x + toward.X * d, z + toward.Z * d, y + 12, y - 6, { map.Roads })
		if r and r.Instance.Name == "Deck" then return y, d, nil end
	end
	return nil, nil, "no road within 20 studs ahead"
end
-- the first place along a sidewalk, from the nominal one outwards, where a person can stand
local function findSpot(nom: any, off: Vector3): (any?, string?)
	local why = nil
	for _, s in { 0, 12, -12, 24, -24, 36, -36, 48, -48, 60, -60 } do
		local x, z = nom.x + off.X + nom.along.X * s, nom.z + off.Z + nom.along.Z * s
		local y, d, w = standAt(x, z, nom.toward)
		if y then return { pos = V3(x, y, z), look = nom.toward, road = d, moved = s }, nil end
		why = why or w
	end
	return nil, why
end

----------------------------------------------------------------------------------------
-- THE REACH RULES: the heist tools' world_reach flies each hop three ways for a stock car, on the place's real modules
----------------------------------------------------------------------------------------
local reachFn
-- hops = { { a = pad, b = pad } } (pad = { cf = top centre looking on, size = (w, 0, l) }) -> per hop { A, B, C = passed?,
-- spare = FLY left after A, lines = world_reach's own lines }
local function reach(hops: { any }): { any }
	if not reachFn then
		local fn, err = loadstring(C.fetch(C.ROOT .. "%5BUPDATE%20TREES/heist/tools/world_reach.lua"), "=world_reach")
		assert(fn, err)
		reachFn = fn()
	end
	local out = {}
	for from = 1, #hops, 12 do
		local pads, list = {}, {}
		for k = from, math.min(#hops, from + 11) do
			local h = hops[k]
			pads["A" .. k] = { top = h.a.cf, w = h.a.size.X, l = h.a.size.Z, roof = true }
			pads["B" .. k] = { top = h.b.cf, w = h.b.size.X, l = h.b.size.Z, roof = true }
			table.insert(list, { "A" .. k, "B" .. k })
		end
		local text = reachFn({ courses = { mx2 = { pads = pads, hops = list } }, withC = true })
		local cur = nil
		for line in string.gmatch(text, "[^\n]+") do
			local k = string.match(line, "^%s+A(%d+)%s+%->%s+B%d+%s+rise")
			if k then
				cur = { lines = { line } }
				out[tonumber(k) :: number] = cur
			elseif cur then
				local t, verdict = string.match(line, "^%s+([ABC]): (%u+)")
				if t then
					cur[t] = verdict == "OK"
					table.insert(cur.lines, line)
					if t == "A" then cur.spare = tonumber(string.match(line, "([%d%.]+) s left")) end
				end
			end
		end
		state.done = math.min(#hops, from + 11)
		task.wait()
	end
	return out
end
local function hopPasses(r: any?): boolean
	if not r then return false end
	for _, t in ROOF.need do
		if r[t] ~= true then return false end
	end
	return (r.spare or 0) >= ROOF.spare
end

----------------------------------------------------------------------------------------
-- THE PLAN: every place of the six quests, read from the place. P.problems[id] = why that quest cannot be placed.
----------------------------------------------------------------------------------------
local function plan(Base: any): any
	local P = { spots = {}, courses = {}, zones = {}, times = {}, notes = {}, problems = {} }
	local function note(s: string) table.insert(P.notes, s) end
	-- where Coral Key stands: the ring road's decks against the box they were first built on (their outer edges are the
	-- box's sides, half the road's 66 out)
	if CORAL_OFFSET == "auto" then
		local R = CORALKEY.ring
		local minX, minZ, n = math.huge, math.huge, 0
		for _, root in map.Roads:GetChildren() do
			local ring = root:FindFirstChild("CRing")
			for _, d in (if ring then ring:GetChildren() else {}) do
				if d:IsA("BasePart") and d.Name == "Deck" then
					n += 1
					local s, cf = d.Size / 2, d.CFrame
					for _, sx in { -1, 1 } do
						for _, sz in { -1, 1 } do
							local p = cf * V3(s.X * sx, 0, s.Z * sz)
							minX, minZ = math.min(minX, p.X), math.min(minZ, p.Z)
						end
					end
				end
			end
		end
		if n > 0 then
			CORAL_OFFSET = V3(math.floor(minX + R.half - R.x0 + 0.5), 0, math.floor(minZ + R.half - R.z0 + 0.5))
			note(("Coral Key's offset, read from the ring road's %d decks: (%d, %d) from where stage 1 built it"):format(n, CORAL_OFFSET.X, CORAL_OFFSET.Z))
		else
			CORAL_OFFSET = Vector3.zero
			note("Coral Key's offset: NO RING ROAD FOUND (Map.Roads.*.CRing has no Deck): its quests will find no road")
		end
	else
		note(("Coral Key's offset, as written in the file: (%s, %s)"):format(f(CORAL_OFFSET.X), f(CORAL_OFFSET.Z)))
	end
	local function spotOf(person: string): Vector3?
		local row = Base.Config.People[person]
		local s = row and Base.Places.Spots[row.spot]
		return if s then s.cf.Position else nil
	end
	local function guard(id: string, fn: () -> string?)
		state.stage = id
		local ok, why = pcall(fn)
		if not ok then
			P.problems[id] = "error: " .. tostring(why)
		elseif why then
			P.problems[id] = why
		end
	end
	-- the new people
	for _, id in PEOPLE_ORDER do
		local nom = if id == "lux" then JACKPOT.lux else CORALKEY.finn
		local s, why = findSpot(nom, if id == "finn" then CORAL_OFFSET else Vector3.zero)
		if s then
			P.spots[id] = s
			note(("%s stands at (%.1f, %.2f, %.1f) on a sidewalk, the road %d studs ahead%s"):format(string.upper(id), s.pos.X, s.pos.Y, s.pos.Z, s.road,
				if s.moved ~= 0 then (" (moved %d along the sidewalk from the planned spot)"):format(s.moved) else ""))
		else
			P.spots[id] = false
			note(("%s: NO PLACE TO STAND near (%d, %d): %s"):format(string.upper(id), nom.x, nom.z, tostring(why)))
		end
	end

	-- NEON MILE: two gates a block along the Strip
	guard("neonmile", function(): string?
		local S = JACKPOT.strip
		local ace = spotOf("ace")
		if not ace then return "ACE has no spot" end
		local dir = V3(0, 0, if S.cross[#S.cross] < S.cross[1] then -1 else 1)
		local pts, frames, ground = {}, {}, nil
		for i = 1, #S.cross - 1 do
			for _, share in { 1 / 3, 2 / 3 } do
				local z = S.cross[i] + (S.cross[i + 1] - S.cross[i]) * share
				local y, why = roadTop(S.x, z)
				if not y then return ("the gate at (%d, %.0f): %s"):format(S.x, z, tostring(why)) end
				ground = ground or y
				table.insert(pts, V3(S.x, y + S.over, z))
				table.insert(frames, dir)
			end
		end
		local z0, z1 = pts[1].Z, pts[#pts].Z
		local way = math.min(math.abs(ace.Z - z0), math.abs(ace.Z - z1)) + math.abs(z1 - z0)
		P.times.neonmile = seconds("neonmile", way)
		P.courses.course_neonmile = { kind = "rings", ringRadius = S.ringRadius, points = pts, frames = frames,
			start = { pos = V3(S.x, ground, ace.Z), look = dir },
			about = ("NEON MILE (Jackpot City, ACE): %d gates %s over the Strip's middle line (x %s), two a block, radius %s, each across the road; from ACE to the nearer end and the whole Strip ~%.0f studs"):format(#pts, f(S.over), f(S.x), f(S.ringRadius), way) }
		return nil
	end)

	-- LONG ODDS: the nearest stunt bay on the Mesa Road
	guard("longodds", function(): string?
		local dice = spotOf("dice")
		if not dice then return "DICE has no spot" end
		local land = map:FindFirstChild("MXLand")
		local best, bestD, bestOn, count = nil, math.huge, false, 0
		for _, folder in (if land then land:GetChildren() else {}) do
			if string.sub(folder.Name, 1, 9) == "StuntBays" then
				for _, bay in folder:GetChildren() do
					local apron = nil
					for _, d in bay:GetChildren() do
						if d:IsA("BasePart") and d.Name == "Apron" and (not apron or d.Size.Z > apron.Size.Z) then apron = d end
					end
					if apron then
						count += 1
						local p = apron.Position
						local off = math.huge
						for i = 1, #JACKPOT.mesa - 1 do
							local a, b = JACKPOT.mesa[i], JACKPOT.mesa[i + 1]
							local ab = b - a
							local u = math.clamp((V3(p.X, 0, p.Z) - a):Dot(ab) / ab:Dot(ab), 0, 1)
							off = math.min(off, flatDist(a + ab * u, p))
						end
						local on = off <= BAY.near
						local d = flatDist(dice, p)
						if d <= BAY.maxAway and ((on and not bestOn) or (on == bestOn and d < bestD)) then
							best, bestD, bestOn = { apron = apron, name = folder.Name .. "." .. bay.Name }, d, on
						end
					end
				end
			end
		end
		if not best then return ("no stunt bay within %d studs of DICE (%d stand in Map.MXLand.StuntBays*)"):format(BAY.maxAway, count) end
		local apron = best.apron
		local dir = flat(apron.CFrame.LookVector)
		local top, at, why = nil, nil, nil
		for _, s in BAY.at do
			local p = apron.CFrame * V3(0, apron.Size.Y / 2, apron.Size.Z / 2 - s)
			local hit = cast(p.X, p.Z, p.Y + 60, p.Y - 3)
			if hit and hit.Instance == apron then
				top, at = hit.Position, s
				break
			end
			why = why or (if hit then hit.Instance:GetFullName() else "nothing") .. " at " .. s .. " along it"
		end
		if not top then return "the bay " .. best.name .. " has no clear apron for the zone: " .. tostring(why) end
		local size = V3(math.min(BAY.size.X, apron.Size.X - 4), BAY.size.Y, BAY.size.Z)
		local c = top + V3(0, size.Y / 2, 0)
		P.zones.zone_mesabay = { pos = c, dir = dir, size = size,
			about = ("the stunt bay %s: over its apron's lane %d along it (its top %.2f), across the lane"):format(best.name, at, top.Y) }
		P.times.longodds = seconds("longodds", bestD)
		note(("LONG ODDS: the stunt bay %s, %.0f studs from DICE in a straight line%s"):format(best.name, bestD,
			if bestOn then ", on the Mesa Road" else " - NOT ON THE MESA ROAD (none of the " .. count .. " bays is): DICE's lines name the Mesa Road"))
		return nil
	end)

	-- HIGH WIRE: a chain of roofs
	guard("highwire", function(): string?
		local folder = map:FindFirstChild("MXBuildings") and map.MXBuildings:FindFirstChild(ROOF.folder)
		if not folder then return "Map.MXBuildings." .. ROOF.folder .. " does not stand" end
		local models = folder:GetChildren()
		table.sort(models, function(a, b) return a.Name < b.Name end)
		local cands, noFlat = {}, 0
		for _, m in models do
			local rect = m:GetAttribute("C2Rect")
			local n = {}
			for s in string.gmatch(if type(rect) == "string" then rect else "", "[^,]+") do table.insert(n, tonumber(s)) end
			if #n == 6 then
				local cx, cz, ux, uz, hw, hd = n[1], n[2], n[3], n[4], n[5], n[6]
				local mid = cast(cx, cz, 1500, -50, { m })
				local found = false
				if mid then
					local y = mid.Position.Y
					local sky = cast(cx, cz, 1500, y - 1)
					if sky and math.abs(sky.Position.Y - y) <= 0.3 then
						for _, share in ROOF.shares do
							local pw, pd = math.min(2 * hw * share, ROOF.padMax), math.min(2 * hd * share, ROOF.padMax)
							if not found and pw >= ROOF.padMin and pd >= ROOF.padMin then
								local level = true
								for i = -1, 1 do
									for k = -1, 1 do
										local lx, lz = i * pw / 2, k * pd / 2
										local h = cast(cx + ux * lx - uz * lz, cz + uz * lx + ux * lz, 1500, -50, { m })
										if not h or math.abs(h.Position.Y - y) > ROOF.flat then level = false end
									end
								end
								if level then
									found = true
									table.insert(cands, { name = m.Name, pos = V3(cx, y, cz), u = V3(ux, 0, uz), v = V3(-uz, 0, ux), pw = pw, pd = pd,
										hx = math.abs(ux) * hw + math.abs(uz) * hd, hz = math.abs(uz) * hw + math.abs(ux) * hd })
								end
							end
						end
					end
				end
				if not found then noFlat += 1 end
			end
			breathe()
		end
		if #cands < ROOF.least then return ("only %d of %d buildings have a flat open roof %d+ across"):format(#cands, #models, ROOF.padMin) end
		-- a roof's pad for a hop in direction d: its frame along the building's own axis nearest d
		local function padOf(c: any, d: Vector3): any
			local axis, l, w = c.u, c.pw, c.pd
			if math.abs(d:Dot(c.v)) > math.abs(d:Dot(c.u)) then axis, l, w = c.v, c.pd, c.pw end
			if d:Dot(axis) < 0 then axis = -axis end
			return { cf = CFrame.lookAt(c.pos, c.pos + axis), size = V3(w, 0, l) }
		end
		local edges = {}
		for i, a in cands do
			for j, b in cands do
				if i ~= j then
					local dx = math.max(math.abs(a.pos.X - b.pos.X) - a.hx - b.hx, 0)
					local dz = math.max(math.abs(a.pos.Z - b.pos.Z) - a.hz - b.hz, 0)
					local gap, rise = math.sqrt(dx * dx + dz * dz), b.pos.Y - a.pos.Y
					if gap <= ROOF.gapMax and rise <= ROOF.riseMax and rise >= -ROOF.dropMax then
						local d = flat(b.pos - a.pos)
						table.insert(edges, { i = i, j = j, gap = gap, a = padOf(a, d), b = padOf(b, d) })
					end
				end
			end
		end
		table.sort(edges, function(p, q)
			if p.gap ~= q.gap then return p.gap < q.gap end
			if p.i ~= q.i then return p.i < q.i end
			return p.j < q.j
		end)
		while #edges > ROOF.maxEdges do table.remove(edges) end
		state.stage, state.done, state.total = "highwire: flying " .. #edges .. " hops", 0, #edges
		local res = reach(edges)
		local nbrs, passed = {}, 0
		for k, e in edges do
			if hopPasses(res[k]) then
				passed += 1
				nbrs[e.i] = nbrs[e.i] or {}
				table.insert(nbrs[e.i], { j = e.j, k = k })
			end
		end
		-- the longest chain (up to ROOF.count), starting from the lowest roof that gives one
		local starts = {}
		for i, c in cands do
			if c.pos.Y <= ROOF.firstMax and nbrs[i] then table.insert(starts, i) end
		end
		table.sort(starts, function(p, q) return cands[p].pos.Y < cands[q].pos.Y end)
		local best = {}
		local function walk(path: { any }, used: { [number]: boolean }): boolean
			if #path > #best then best = table.clone(path) end
			if #path >= ROOF.count then return true end
			for _, nb in nbrs[path[#path].i] or {} do
				if not used[nb.j] then
					used[nb.j] = true
					table.insert(path, { i = nb.j, k = nb.k })
					if walk(path, used) then return true end
					table.remove(path)
					used[nb.j] = nil
				end
			end
			return false
		end
		for _, s in starts do
			if walk({ { i = s } }, { [s] = true }) then break end
		end
		note(("HIGH WIRE: %d buildings, %d with a flat open roof, %d hops flown, %d passed %s with %.1f s of FLY to spare; the longest chain has %d roofs"):format(
			#models, #cands, #edges, passed, table.concat(ROOF.need, " / "), ROOF.spare, #best))
		if #best < ROOF.least then return ("no chain of %d roofs (the longest: %d)"):format(ROOF.least, #best) end
		local pads, pts, hops = {}, {}, {}
		for n, step in best do
			local c = cands[step.i]
			local e = if best[n + 1] then edges[best[n + 1].k] else edges[step.k]
			local p = if best[n + 1] then e.a else e.b -- (the last roof keeps the frame it was flown onto)
			local look = p.cf.LookVector
			table.insert(pads, { id = "R" .. n, pos = c.pos, bearing = math.deg(math.atan2(look.X, -look.Z)), w = p.size.X, l = p.size.Z, building = c.name })
			table.insert(pts, c.pos + V3(0, ROOF.token, 0))
			if step.k then table.insert(hops, table.concat(res[step.k].lines, "\n")) end
		end
		local first = cands[best[1].i]
		P.courses.course_highwire = { kind = "tokens", padOrder = "last", points = pts, pads = pads,
			start = { pos = first.pos, look = flat(cands[best[2].i].pos - first.pos) },
			about = ("HIGH WIRE (Jackpot City, LUX): a token %d over each of %d roofs of Map.MXBuildings.%s, every roof a checkpoint pad (roof = a map surface: nothing is built; any order, the last roof stood on is the checkpoint); the first roof (%.0f up) is driven up by its wall"):format(
				ROOF.token, #pads, ROOF.folder, first.pos.Y) }
		note("HIGH WIRE's hops (world_reach):\n" .. table.concat(hops, "\n"))
		return nil
	end)

	-- BEACH BALLS: a slalom down the boulevard
	guard("beachballs", function(): string?
		local B, O = CORALKEY.boulevard, CORAL_OFFSET
		local kai = spotOf("kai")
		if not kai then return "KAI has no spot" end
		local pts, left, n, ground = {}, 0, 0, nil
		for x = B.x0, B.x1, B.step do
			n += 1
			local clear = true
			for _, av in B.avenues do
				if math.abs(x - av) < B.clear then clear = false end
			end
			if clear then
				local px, pz = x + O.X, B.z + O.Z + B.sway * (if n % 2 == 0 then 1 else -1)
				local y = roadTop(px, pz)
				if y then
					ground = ground or V3(px, y, pz)
					table.insert(pts, V3(px, y + B.over, pz))
				else
					left += 1
				end
			end
		end
		if #pts < B.least then return ("only %d balls found a road under them (%d did not)"):format(#pts, left) end
		local x0, x1 = pts[1].X, pts[#pts].X
		P.times.beachballs = seconds("beachballs", math.min(math.abs(kai.X - x0), math.abs(kai.X - x1)) + math.abs(x1 - x0))
		P.courses.course_beachballs = { kind = "tokens", look = "balloon", points = pts, start = { pos = ground, look = V3(1, 0, 0) },
			about = ("BEACH BALLS (Coral Key, KAI): %d beach balls %s over the boulevard (z %.0f), one every %d studs, %d either side of its middle line, none at a crossing; look = \"balloon\": MissionController draws these tokens as coloured balls"):format(
				#pts, f(B.over), B.z + O.Z, B.step, B.sway) }
		if left > 0 then note(("BEACH BALLS: %d balls left out (no clear road under them)"):format(left)) end
		return nil
	end)

	-- OVER THE TOP: the highest stretch of the sea bridge nearest FINN
	guard("overthetop", function(): string?
		local finn = P.spots.finn
		if not finn then return "FINN has no place to stand" end
		local decks = {}
		for _, root in map.Roads:GetChildren() do
			for _, chain in root:GetChildren() do
				if string.find(chain.Name, BRIDGE.name, 1, true) then
					for _, d in chain:GetChildren() do
						if d:IsA("BasePart") and d.Name == "Deck" and d.Position.Y >= BRIDGE.minTop - 6 then table.insert(decks, d) end
					end
				end
			end
		end
		local tops, highest = {}, -math.huge
		for _, d in decks do
			local y = roadTop(d.Position.X, d.Position.Z)
			if y and y >= BRIDGE.minTop then
				table.insert(tops, { deck = d, y = y })
				highest = math.max(highest, y)
			end
			breathe()
		end
		local best, bestD = nil, math.huge
		for _, t in tops do
			local d = flatDist(finn.pos, t.deck.Position)
			if t.y >= highest - 1.5 and d < bestD then best, bestD = t, d end
		end
		if not best then return ("no bridge deck %d+ up in a Map.Roads folder named *%s* (%d decks looked at)"):format(BRIDGE.minTop, BRIDGE.name, #decks) end
		local p = best.deck.Position
		P.zones.zone_bridgetop = { pos = V3(p.X, best.y + BRIDGE.over, p.Z), dir = flat(best.deck.CFrame.LookVector), size = BRIDGE.size,
			about = ("the top of the sea bridge (%s, its deck %.2f up): the highest stretch nearest FINN, wall to wall"):format(best.deck.Parent.Name, best.y) }
		P.times.overthetop = seconds("overthetop", bestD)
		note(("OVER THE TOP: the deck of %s at (%.0f, %.1f, %.0f), %.0f studs from FINN in a straight line"):format(best.deck.Parent.Name, p.X, best.y, p.Z, bestD))
		return nil
	end)

	-- ISLAND RECORD: twelve gates round the ring road
	guard("coralloop", function(): string?
		local R, O = CORALKEY.ring, CORAL_OFFSET
		local reef = spotOf("reef")
		if not reef then return "REEF has no spot" end
		local list = {}
		for _, x in CORALKEY.gatesX do table.insert(list, { V3(x, 0, R.z0), V3(1, 0, 0) }) end
		for _, z in CORALKEY.gatesZ do table.insert(list, { V3(R.x1, 0, z), V3(0, 0, 1) }) end
		for i = #CORALKEY.gatesX, 1, -1 do table.insert(list, { V3(CORALKEY.gatesX[i], 0, R.z1), V3(-1, 0, 0) }) end
		for i = #CORALKEY.gatesZ, 1, -1 do table.insert(list, { V3(R.x0, 0, CORALKEY.gatesZ[i]), V3(0, 0, -1) }) end
		local pts, frames, ground, near = {}, {}, nil, math.huge
		for _, g in list do
			local x, z = g[1].X + O.X, g[1].Z + O.Z
			local y, why = roadTop(x, z)
			if not y then return ("the gate at (%.0f, %.0f): %s"):format(x, z, tostring(why)) end
			ground = ground or V3(x, y, z)
			table.insert(pts, V3(x, y + R.over, z))
			table.insert(frames, g[2])
			near = math.min(near, flatDist(reef, V3(x, 0, z)))
		end
		local lap = 2 * ((R.x1 - R.x0) + (R.z1 - R.z0)) - 8 * R.r + 2 * math.pi * R.r
		P.times.coralloop = seconds("coralloop", lap + near * 1.3)
		P.courses.course_coralloop = { kind = "rings", ringRadius = R.ringRadius, points = pts, frames = frames, start = { pos = ground, look = V3(1, 0, 0) },
			about = ("ISLAND RECORD (Coral Key, REEF): %d gates %s over the ring road's middle line, mid-way between its junctions, radius %s, each across the road; any order, so either way round; the lap is %.0f studs, the nearest gate %.0f from REEF"):format(
				#pts, f(R.over), f(R.ringRadius), lap, near) }
		return nil
	end)
	return P
end

----------------------------------------------------------------------------------------
-- THE SOURCES: the plan as this builder's blocks in the three scripts
----------------------------------------------------------------------------------------
-- the quests that go in, each with its `after` (the arc's chain closes over a quest left out)
local function kept(P: any): { any }
	local list, last = {}, table.clone(AFTER)
	for _, q in QUESTS do
		if not opts.skip or not opts.skip[q.id] then
			if not P.problems[q.id] and (not PEOPLE[q.giver] or P.spots[q.giver]) then
				local row = table.clone(q)
				row.after = last[q.arc]
				last[q.arc] = q.id
				table.insert(list, row)
			end
		end
	end
	return list
end
local function build(base: { [string]: string }, P: any, quests: { any }): { [string]: string }
	local config, places, cast = base.Config, base.Places, base.Cast
	local has, people = {}, {}
	for _, q in quests do
		has[q.id] = true
		people[q.giver] = true
	end
	-- Places
	local spots, casts, peopleRows, hellos = {}, {}, {}, {}
	for _, id in PEOPLE_ORDER do
		local row, s = PEOPLE[id], P.spots[id]
		if people[id] and s then
			table.insert(spots, ("\t\t-- %s: on a sidewalk (its top), facing the street beside it; found in the place by 66_quests_mx.lua\n"):format(string.upper(id)))
			table.insert(spots, ("\t\t%s = { cf = %s, district = %q, inside = false },\n"):format(row.spot, atText(s.pos, s.look), row.district))
			table.insert(casts, table.concat(row.cast))
			table.insert(peopleRows, ("\t%s = { %s },\n"):format(id, row.config))
			table.insert(hellos, ("%s = %q,"):format(id, row.hello))
		end
	end
	local courses, zones = {}, {}
	for _, q in quests do
		local c = q.course and P.courses[q.course]
		if c then
			local t = { "\t\t-- " .. c.about .. "\n", ("\t\t%s = {\n\t\t\tkind = %q,\n"):format(q.course, c.kind) }
			if c.look then table.insert(t, ("\t\t\tlook = %q,\n"):format(c.look)) end
			if c.padOrder then table.insert(t, ("\t\t\tpadOrder = %q,\n"):format(c.padOrder)) end
			table.insert(t, ("\t\t\tstart = %s,\n"):format(atText(c.start.pos, c.start.look)))
			if c.ringRadius then table.insert(t, ("\t\t\tringRadius = %s,\n"):format(f(c.ringRadius))) end
			table.insert(t, "\t\t\tpoints = {\n")
			for _, p in c.points do table.insert(t, ("\t\t\t\t%s,\n"):format(v3(p))) end
			table.insert(t, "\t\t\t},\n")
			if c.frames then
				table.insert(t, "\t\t\tframes = {\n")
				for i, d in c.frames do table.insert(t, ("\t\t\t\t%s,\n"):format(lookText(c.points[i], d))) end
				table.insert(t, "\t\t\t},\n")
			end
			if c.pads then
				table.insert(t, "\t\t\tpads = {\n")
				for _, p in c.pads do
					table.insert(t, ("\t\t\t\tpad(%q, %s, %s, %s, %s, %s, %s, { roof = true }), -- %s\n"):format(p.id, f(p.pos.X), f(p.pos.Y), f(p.pos.Z), f(p.bearing), f(p.w), f(p.l), p.building))
				end
				table.insert(t, "\t\t\t},\n")
			end
			table.insert(t, "\t\t},\n")
			table.insert(courses, table.concat(t))
		end
		local z = q.zone and P.zones[q.zone]
		if z then
			table.insert(zones, ("\t\t-- %s\n\t\t%s = { cf = %s, size = %s },\n"):format(z.about, q.zone, lookText(z.pos, z.dir), v3(z.size)))
		end
	end
	if #spots > 0 then places = after(places, "\tSpots = {\n", table.concat(spots)) end
	if #courses > 0 then places = after(places, "\tCourses = {\n", table.concat(courses)) end
	if #zones > 0 then places = after(places, "\tZones = {\n", table.concat(zones)) end
	-- Cast
	if #casts > 0 then cast = after(cast, "Cast.People = {\n", table.concat(casts)) end
	-- Config
	if #peopleRows > 0 then
		config = after(config, "Config.People = {\n", "\t-- JACKPOT CITY's and CORAL KEY's second round of quests (66_quests_mx.lua): one more person in each city\n" .. table.concat(peopleRows))
		config = after(config, "Config.Hello = {\n", "\t" .. table.concat(hellos, " ") .. "\n")
	end
	do
		local a = string.find(config, '"getaway",\n}', 1, true)
		assert(a, "Config.Order's end not found")
		local list = {}
		for _, q in quests do table.insert(list, '"' .. q.id .. '", ') end
		config = string.sub(config, 1, a - 1) .. ORDER_OPEN .. table.concat(list) .. ORDER_CLOSE .. string.sub(config, a)
	end
	local rows = { "\t-- JACKPOT CITY's and CORAL KEY's second round (66_quests_mx.lua, 2026-11-21): added to the arcs \"jackpot\" and \"coral\" after\n",
		"\t-- their quests, of the kinds those arcs did not have (rings, reach, tokens). Rewards on the scale of that day (story quests x3).\n" }
	for _, q in quests do
		local parts = { ("giver = %q, kind = %q"):format(q.giver, q.kind) }
		if q.course then table.insert(parts, ("course = %q"):format(q.course)) end
		if q.zone then table.insert(parts, ("zone = %q"):format(q.zone)) end
		if P.times[q.id] then table.insert(parts, ("time = %d"):format(P.times[q.id])) end
		table.insert(parts, ("reward = %d, arc = %q"):format(q.reward, q.arc))
		if q.after then table.insert(parts, ("after = %q"):format(q.after)) end
		table.insert(parts, ("title = %q, icon = %q"):format(q.title, q.icon))
		table.insert(rows, ("\t%s = { %s,\n\t\tconvo = { offer = %q, progress = %q, done = %q } },\n"):format(q.id, table.concat(parts, ", "), q.key .. "_offer", q.key .. "_progress", q.key .. "_done"))
	end
	config = after(config, "Config.Missions = {\n", table.concat(rows))
	local convos = {}
	local function convo(key: string)
		local lines = LINES[key]
		local t = { "\t" .. key .. " = {\n" }
		local all = table.clone(lines)
		all.lead = nil
		if lines.lead and has[lines.lead.to] then table.insert(all, lines.lead) end
		for i, l in all do
			table.insert(t, ("\t\t{ who = \"npc\", text = %q, emote = %q%s },\n"):format(l[1], l[2], if i == 1 then ', shot = "close"' else ""))
		end
		table.insert(t, "\t},\n")
		table.insert(convos, table.concat(t))
	end
	for _, id in PEOPLE_ORDER do
		if people[id] and P.spots[id] then convo(PEOPLE[id].hello) end
	end
	for _, q in quests do
		for _, part in { "_offer", "_progress", "_done" } do convo(q.key .. part) end
	end
	config = after(config, "Config.Convos = {\n", table.concat(convos))
	return { Config = config, Places = places, Cast = cast }
end

----------------------------------------------------------------------------------------
-- THE CHECKS, on the modules given (a probe's): the rows as MissionService, the UI and mission_sim read them; every
-- place in the real world; the rewards and repeats as Rules pays them
----------------------------------------------------------------------------------------
local function verify(F: any): (string, number)
	local Config, Places, Cast, Rules = F.Config, F.Places, F.Cast, F.Rules
	local out, n, bad = {}, 0, 0
	local function need(cond: any, what: string)
		n += 1
		if not cond then
			bad += 1
			table.insert(out, "FAIL " .. what)
		end
	end
	local function info(s: string) table.insert(out, "     " .. s) end
	local inOrder = {}
	for i, id in Config.Order do inOrder[id] = i end
	need(inOrder.getaway == #Config.Order, "GETAWAY is no longer the last of Config.Order")
	local function spotPos(person: string): Vector3?
		local row = Config.People[person]
		local s = row and Places.Spots[row.spot]
		return if s then s.cf.Position else nil
	end
	-- the new people
	for _, id in PEOPLE_ORDER do
		local row = Config.People[id]
		if row then
			local s = Places.Spots[row.spot]
			need(Cast.People[id] and Cast.describe, id .. ": no Cast row")
			local look = Cast.People[id]
			need(look and Cast.Idles[look.idle] and (look.gender == "f" or look.gender == "m"), id .. ": Cast idle / gender")
			for _, e in (look and look.extras) or {} do need(Cast.Emotes[e], id .. ": extra " .. tostring(e)) end
			need(Config.Hello[id] and Config.Convos[Config.Hello[id]], id .. ": no hello")
			need(s and s.inside == false, id .. ": spot " .. tostring(row.spot))
			if s then
				local p = s.cf.Position
				local y, d, why = standAt(p.X, p.Z, flat(s.cf.LookVector))
				need(y ~= nil, ("%s at (%.1f, %.1f): %s"):format(id, p.X, p.Z, tostring(why)))
				need(y == nil or math.abs(y - p.Y) <= 0.05, ("%s: feet at %.2f, the sidewalk's top is %.2f"):format(id, p.Y, y or 0))
				local nearest, who = math.huge, ""
				for other, o in Places.Spots do
					if other ~= row.spot and flatDist(o.cf.Position, p) < nearest then nearest, who = flatDist(o.cf.Position, p), other end
				end
				need(nearest >= 40, ("%s stands %.0f from %s"):format(id, nearest, who))
				info(("%s (%s): on a sidewalk at (%.1f, %.2f, %.1f), the road %s studs ahead, talk reach from a car %d; the nearest other person %.0f away (%s)"):format(
					row.name, row.role, p.X, p.Y, p.Z, tostring(d), Rules.Talk.Car, nearest, who))
			end
			for name, other in Config.People do
				need(name == id or (other.name ~= row.name and other.spot ~= row.spot), id .. " shares a name or a spot with " .. name)
			end
		end
	end
	-- the quests
	local mine, total = {}, 0
	for _, q in QUESTS do
		if Config.Missions[q.id] then table.insert(mine, q) end
	end
	need(#mine >= 1, "none of this builder's quests is in Config.Missions")
	local kinds = {}
	for _, q in mine do
		local id, m = q.id, Config.Missions[q.id]
		total += m.reward
		need(inOrder[id] and inOrder[id] < inOrder.getaway, id .. ": not in Config.Order before GETAWAY")
		local g = Config.People[m.giver]
		need(g and Cast.People[m.giver] and Places.Spots[g.spot], id .. ": giver " .. tostring(m.giver))
		need(Config.Hello[m.giver] and Config.Convos[Config.Hello[m.giver]], id .. ": the giver's hello")
		need(type(m.icon) == "string" and string.sub(m.icon, 1, 2) == "m_" and type(m.title) == "string", id .. ": icon / title")
		need(m.kind ~= "deliver" and m.kind ~= "escape" and m.chase == nil, id .. ": a deliver / escape / chase quest (those kinds are the MX QUESTS block's)")
		need(m.reward >= REWARD.min and m.reward <= REWARD.max and m.reward <= 20000, id .. ": reward " .. tostring(m.reward))
		kinds[m.arc] = kinds[m.arc] or {}
		need(not kinds[m.arc][m.kind], id .. ": a second " .. m.kind .. " quest of this builder's in " .. tostring(m.arc))
		kinds[m.arc][m.kind] = true
		for key, name in m.convo do
			local c = Config.Convos[name]
			need(c and #c >= 1 and #c <= 4, id .. ": convo " .. key .. " = " .. tostring(name))
			for _, line in c or {} do
				local words = #string.split(line.text, " ")
				local low = string.lower(line.text)
				need(line.who == "npc", id .. ": who " .. tostring(line.who) .. " (only the person talks)")
				need(words >= 4 and words <= 16, ("%s: a line of %d words in %s"):format(id, words, name))
				need(not string.find(low, "tesla", 1, true), id .. ": the word Tesla in " .. name)
				need(line.emote == nil or Cast.Emotes[line.emote], id .. ": emote " .. tostring(line.emote))
				if key == "done" or key == "arrive" then
					need(not (string.find(low, "again", 1, true) or string.find(low, "come back", 1, true) or string.find(low, "talk to me", 1, true)),
						id .. ": a thanks line says to come back: " .. line.text)
				end
			end
		end
		need(m.convo.offer and m.convo.progress and m.convo.done, id .. ": offer / progress / done")
		-- the arc
		local before = m.after and Config.Missions[m.after]
		need(m.after == nil or (before and before.arc == m.arc and inOrder[m.after] and inOrder[m.after] < inOrder[id]), id .. ": after " .. tostring(m.after))
		need(Rules.unlocked(id, {}) == (m.after == nil), id .. ": open from the start only without `after`")
		if m.after then need(Rules.unlocked(id, { [m.after] = 1 }), id .. ": opens once " .. m.after .. " is cleared") end
		local nextGiver, nextId = Rules.nextAfter(m.after or "", { [m.after or ""] = 1 })
		if m.after and Config.Missions[m.after].arc == m.arc and (function()
			for _, other in Config.Order do
				if Config.Missions[other] and Config.Missions[other].after == m.after and inOrder[other] < inOrder[id] then return false end
			end
			return true
		end)() then
			need(nextId == id and nextGiver == m.giver, ("%s: after %s the ping goes to %s, not to it"):format(id, m.after, tostring(nextId)))
		end
		-- pay and repeats, as Rules pays them
		local first = Rules.payout(m.reward, 0, id)
		local again = Rules.payout(m.reward, 1, id)
		need(first == m.reward and again == math.floor(m.reward * Config.Repeat.share + 0.5), ("%s: pays %s then %s"):format(id, tostring(first), tostring(again)))
		need(Rules.cooldownLeft(1000, 1000, id) == Config.Repeat.cooldown and m.cooldown == nil and m.fullRepeat == nil, id .. ": its repeat is not Config.Repeat's")
		need((Rules.deadline(id, 0) ~= nil) == (m.time ~= nil), id .. ": deadline")
		-- its places
		local from = spotPos(m.giver)
		local way = nil
		if m.kind == "tokens" or m.kind == "rings" then
			local c = Places.Courses[m.course]
			need(c and c.kind == m.kind and #c.points >= 2 and typeof(c.start) == "CFrame", id .. ": course " .. tostring(m.course))
			if c then
				need(Rules.goal(id, Places) == #c.points, id .. ": goal")
				if c.frames then
					need(#c.frames == #c.points, id .. ": frames")
					for i, fr in c.frames do need(typeof(fr) == "CFrame" and (fr.Position - c.points[i]).Magnitude < 0.01 and math.abs(fr.LookVector.Y) < 0.01, id .. ": frame " .. i) end
				end
				if c.pads then
					-- a roof run: each pad on a roof (the server's own ray: 3 over the pad's centre, 6 down), a token over each,
					-- every hop flown
					need(#c.pads == #c.points and c.padOrder == "last", id .. ": pads / padOrder")
					local hops = {}
					for i, pad in c.pads do
						need(typeof(pad.cf) == "CFrame" and typeof(pad.size) == "Vector3" and pad.roof == true, id .. ": pad " .. tostring(pad.id))
						local p = pad.cf.Position
						local hit = cast(p.X, p.Z, p.Y + 3, p.Y - 3)
						need(hit and hit.Instance:IsA("BasePart") and hit.Instance ~= workspace.Terrain and math.abs(hit.Position.Y - p.Y) <= 0.3,
							("%s: pad %s at (%.1f, %.1f, %.1f) is not on a roof (%s)"):format(id, tostring(pad.id), p.X, p.Y, p.Z, if hit then hit.Instance:GetFullName() .. " at " .. f(hit.Position.Y) else "nothing"))
						need(not cast(p.X, p.Z, p.Y + 7, p.Y + 600), ("%s: pad %s is not under the open sky"):format(id, tostring(pad.id)))
						local t = c.points[i]
						need(t and flatDist(t, p) < 1 and t.Y - p.Y >= 2 and t.Y - p.Y <= 4, ("%s: token %d is not over pad %s"):format(id, i, tostring(pad.id)))
						if c.pads[i + 1] then table.insert(hops, { a = pad, b = c.pads[i + 1] }) end
					end
					state.stage, state.done, state.total = id .. ": flying its hops", 0, #hops
					local res = reach(hops)
					for i, h in hops do
						need(hopPasses(res[i]), ("%s: the hop %s -> %s does not pass world_reach %s with %.1f s to spare:\n%s"):format(id, tostring(h.a.id), tostring(h.b.id),
							table.concat(ROOF.need, " / "), ROOF.spare, if res[i] then table.concat(res[i].lines, "\n") else "(no result)"))
						if res[i] then info(table.concat(res[i].lines, "\n     ")) end
					end
					info(("%s: %d roofs, the first %.0f up, the highest %.0f"):format(id, #c.pads, c.pads[1].cf.Position.Y, (function()
						local hi = -math.huge
						for _, pad in c.pads do hi = math.max(hi, pad.cf.Position.Y) end
						return hi
					end)()))
				else
					-- on a road: a road surface under every gate / ball, the car's centre (2.5 up) inside its reach
					local reachUp = if m.kind == "rings" then Rules.ringRadius(c) else Rules.pickupRadius(true)
					for i, p in c.points do
						local y, why = roadTop(p.X, p.Z)
						need(y ~= nil, ("%s: point %d at (%.0f, %.0f): %s"):format(id, i, p.X, p.Z, tostring(why)))
						if y then need(p.Y - (y + 2.5) < reachUp - 2 and p.Y > y, ("%s: point %d is %.1f over the road"):format(id, i, p.Y - y)) end
					end
				end
				-- the way: from the giver through every point, nearest first
				if from then
					local left, at = table.clone(c.points), from
					way = 0
					while #left > 0 do
						local bi, bd = 1, math.huge
						for i, p in left do
							if flatDist(at, p) < bd then bi, bd = i, flatDist(at, p) end
						end
						way += bd
						at = table.remove(left, bi) :: Vector3
					end
				end
			end
		elseif m.kind == "reach" then
			local z = Places.Zones[m.zone]
			need(z and typeof(z.cf) == "CFrame" and typeof(z.size) == "Vector3", id .. ": zone " .. tostring(m.zone))
			if z then
				local p = z.cf.Position
				local hit = cast(p.X, p.Z, p.Y + 60, p.Y - z.size.Y)
				local bottom = p.Y - z.size.Y / 2
				need(hit and hit.Instance:IsA("BasePart") and hit.Instance ~= workspace.Terrain and (hit.Instance.Name == "Apron" or hit.Instance:IsDescendantOf(map.Roads)),
					("%s: no road or apron under its zone (%s)"):format(id, if hit then hit.Instance:GetFullName() else "nothing"))
				need(hit and math.abs(hit.Position.Y - bottom) <= 1.5, ("%s: the zone's bottom is %.1f, the surface %.1f"):format(id, bottom, if hit then hit.Position.Y else 0))
				need(math.abs(z.cf.LookVector.Y) < 0.01 and z.size.X >= 30 and z.size.Z >= 30, id .. ": the zone's frame / size")
				if from then way = flatDist(from, p) end
				info(("%s: its zone at (%.0f, %.1f, %.0f) on %s"):format(id, p.X, p.Y, p.Z, if hit then hit.Instance:GetFullName() else "?"))
			end
		else
			need(false, id .. ": kind " .. tostring(m.kind))
		end
		if way and m.time then
			local pace = way / m.time
			need(pace <= STOCK_TOP * 0.65, ("%s: %.0f studs (straight lines) in %d s needs %.0f studs/s, over 65 %% of a stock car's top speed"):format(id, way, m.time, pace))
			info(("%s (%s, %s): $%d, then $%d once per %d s; %.0f studs in straight lines, %d s = %.0f studs/s (%.0f %% of a stock car's %d)"):format(
				m.title, m.kind, g and g.name or "?", first, again, Config.Repeat.cooldown, way, m.time, pace, pace / STOCK_TOP * 100, STOCK_TOP))
		else
			info(("%s (%s, %s): $%d, then $%d once per %d s; no clock"):format(m.title, m.kind, g and g.name or "?", first, again, Config.Repeat.cooldown))
		end
	end
	-- the arcs as a whole
	local done, arcs = {}, {}
	for id, m in Config.Missions do
		if m.unlock ~= "arcs" then done[id] = 1 end
	end
	need(Rules.arcsDone(done), "every arc complete with every mission cleared")
	for _, a in Rules.arcs() do
		if AFTER[a.id] ~= nil or a.id == "jackpot" or a.id == "coral" then table.insert(arcs, a.id .. ": " .. table.concat(a.missions, " -> ")) end
	end
	local all = 0
	for _, a in Rules.arcs() do
		if a.id == "jackpot" or a.id == "coral" then
			for _, id in a.missions do all += Config.Missions[id].reward end
		end
	end
	table.insert(out, 1, ("%d checks, %d failed; this builder's %d quests pay $%d in first clears, the two arcs $%d; a repeat round of the two arcs $%d"):format(
		n, bad, #mine, total, all, math.floor(all * Config.Repeat.share + 0.5)))
	table.insert(out, 2, "     " .. table.concat(arcs, "\n     "))
	return table.concat(out, "\n"), bad
end

----------------------------------------------------------------------------------------
-- THE MODES
----------------------------------------------------------------------------------------
local function finish(text: string): string
	state.finished, state.report, state.stage = true, text, "done"
	return text
end
-- where the fingerprints of the scripts outside this builder's blocks are kept: attributes of the folder
-- ServerStorage.MXRemoved.Quests2, made by "apply" only ("dry" and "check" make nothing)
local function recordFolder(create: boolean): Instance?
	local SS = game:GetService("ServerStorage")
	local root = SS:FindFirstChild("MXRemoved")
	local r = root and root:FindFirstChild("Quests2")
	if not r and create then
		if not root then
			root = Instance.new("Folder")
			root.Name = "MXRemoved"
			root.Parent = SS
		end
		r = Instance.new("Folder")
		r.Name = "Quests2"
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
		table.insert(t, ("%s outside the MX QUESTS 2 blocks: %s"):format(name, if was == nil then "no fingerprint kept (never applied here)"
			elseif was == now then "identical to what stood at the last apply (" .. now .. ")" else "CHANGED since the last apply (" .. tostring(was) .. " -> " .. now .. "): another session's edit, or a fault"))
	end
	return table.concat(t, "\n")
end

local cur = sources()
if mode == "check" then
	local text = verify(probe(nil))
	return finish("CHECK (the modules as they stand)\n" .. text .. "\n" .. oldText(cur))
end
local base = {}
for _, name in NAMES do base[name] = strip(cur[name]) end
if mode == "undo" then
	for name, src in base do
		local fn, err = loadstring(src, "=" .. name)
		assert(fn, name .. " does not compile without the blocks: " .. tostring(err))
	end
	C.waypoint("Before MX quests 2 (undo)")
	local sizes = {}
	for _, name in NAMES do
		if base[name] ~= cur[name] then SES:UpdateSourceAsync(M[name], function() return base[name] end) end
		table.insert(sizes, ("%s %d -> %d bytes"):format(name, #cur[name], #base[name]))
	end
	C.waypoint("MX quests 2 (undo)")
	local left = oldText(sources())
	local record = recordFolder(false)
	if record then record:Destroy() end
	return finish("quests 2 undo: " .. table.concat(sizes, ", ") .. " (blocks removed)\n" .. left)
end

-- dry / apply
local Base = probe(base)
for arc, id in AFTER do
	assert(Base.Config.Missions[id] and Base.Config.Missions[id].arc == arc, ("the quest %s of the arc %s is not in Config: this builder adds to the MX QUESTS block's arcs (set AFTER.%s = nil to stand alone)"):format(id, arc, arc))
end
for _, q in QUESTS do
	assert(PEOPLE[q.giver] or Base.Config.People[q.giver], q.id .. ": its giver " .. q.giver .. " is not in Config.People (the MX QUESTS block's person)")
	assert(Base.Config.Missions[q.id] == nil, q.id .. ": a quest of that id stands outside this builder's blocks")
end
for id in PEOPLE do
	assert(Base.Config.People[id] == nil and Base.Cast.People[id] == nil, id .. ": a person of that id stands outside this builder's blocks")
end
local P = plan(Base)
local quests = kept(P)
local head = { (if mode == "dry" then "DRY RUN (nothing written)" else "APPLY") .. ": " .. #quests .. " of " .. #QUESTS .. " quests" }
local unplaced = 0
for _, q in QUESTS do
	local why = P.problems[q.id] or (if PEOPLE[q.giver] and not P.spots[q.giver] then "its giver " .. string.upper(q.giver) .. " has no place to stand" else nil)
	if opts.skip and opts.skip[q.id] then
		table.insert(head, ("left out by opts.skip: %s%s"):format(q.id, if why then " (it could not be placed either: " .. why .. ")" else ""))
	elseif why then
		unplaced += 1
		table.insert(head, ("COULD NOT BE PLACED: %s: %s"):format(q.id, why))
	end
end
for _, s in P.notes do table.insert(head, s) end
if #quests == 0 then return finish(table.concat(head, "\n") .. "\nnothing to write") end
local new = build(base, P, quests)
for _, name in NAMES do
	local fn, err = loadstring(new[name], "=" .. name)
	assert(fn, name .. " does not compile: " .. tostring(err))
	assert(strip(new[name]) == base[name], name .. ": taking the new blocks out does not give the old text back")
end
state.stage = "checks"
local text, fails = verify(probe(new))
table.insert(head, text)
if mode == "dry" then
	for _, name in NAMES do table.insert(head, ("%s would go %d -> %d bytes"):format(name, #cur[name], #new[name])) end
	return finish(table.concat(head, "\n"))
end
if (unplaced > 0 or fails > 0) and opts.force ~= true then
	return finish("REFUSED, NOTHING WRITTEN (" .. unplaced .. " quests not placed, " .. fails .. " checks failed; opts.skip leaves a quest out, opts.force writes anyway)\n" .. table.concat(head, "\n"))
end
C.waypoint("Before MX quests 2 (apply)")
local record = recordFolder(true) :: Instance
for _, name in NAMES do
	SES:UpdateSourceAsync(M[name], function() return new[name] end)
	record:SetAttribute(name, sum(base[name]))
	table.insert(head, ("%s %d -> %d bytes"):format(name, #cur[name], #new[name]))
end
C.waypoint("MX quests 2 (apply)")
local back = sources()
for _, name in NAMES do
	assert(back[name] == new[name], name .. ": the script read back is not what was written")
end
table.insert(head, oldText(back))
return finish(table.concat(head, "\n"))
