-- map-expansion/67_quests_cities.lua: PEOPLE AND QUESTS FOR NEON HARBOR AND SUMMIT CITY, as data in the game's own mission
-- system (ReplicatedStorage.Shared.Missions: Config, Places, Cast). No new code, no new parts: eight quests of the kinds the
-- game already has, on what the two cities have. Contract: contracts/R_quests_neon_summit.md. Modelled on 66_quests_mx.lua
-- (run in the main place on 2026-11-22): its own blocks "MX QUESTS 3" and order mark --[[MX3]]; the "MX QUESTS" (the
-- coordinator's) and "MX QUESTS 2" (66's) blocks and the bank session's ROBBERY PLACES block are never touched.
-- Two NEW arcs, each open from the start, each quest after the one before it; in Config.Order before GETAWAY:
--   NEON HARBOR (arc "neon")
--     CARGO SPILL   NIKO  tokens   crates spilled along the three dock roads, out to the quay ends, on a clock
--     MARKET RUN    NIKO  deliver  fish to OPAL's stall on the central park's west edge, on a clock
--     BROADWAY      OPAL  rings    a gate over every stretch of the diagonal avenue, both sides of the park, on a clock
--     LIGHTS OUT    OPAL  escape   the police after you (a chase row): lead them round the long ring road by night
--   SUMMIT CITY (arc "summit")
--     HIGH PASS     BRAM  reach    from the west flank over the ridge up to the crest road, on a clock
--     HAIRPINS      ELKE  rings    a gate on every leg of the switchback (no AI traffic there), climbing, on a clock
--     SNOWDRIFT     ELKE  tokens   the snow plough's lights along the ring road's cutting through the ridge, on a clock
--     LONG HAUL     BRAM  deliver  a parcel to NIKO in Neon Harbor: over both sea bridges and the mainland, no clock
-- Four new people (NIKO crane operator and OPAL night-market cook in Neon Harbor; BRAM ski patrol and ELKE hut keeper in
-- Summit City), each OUTSIDE on a sidewalk beside a street, dressed from catalog pieces the cast already wears.
-- WHAT IS READ FROM THE PLACE WHEN IT RUNS (never assumed, never a bounding corner): the sidewalk under each person and the
-- road ahead of them; every gate, token and zone from the road decks where they stand (Map.Roads.MXWest / MXEast, parts
-- named Deck, by chain folder): a point's height from the road surface under it (roadTop), a gate's frame from the deck's
-- own CFrame there (a box deck's length runs along its own Z: build/map/lib.lua L.beam), so the switchback's gates lean
-- with its climb and the diagonal's face along its skew line.
--   C.run("67_quests_cities.lua", mode[, opts])   C = this folder's common.lua (any region: nothing here reads the layout)
--   mode "dry"    plans, builds the three new sources, checks them on a throw-away copy of the whole Shared folder:
--                 writes nothing
--        "apply"  the same, then writes the three scripts (ScriptEditorService) between two waypoints; refuses when a quest
--                 could not be placed or a check failed (opts.force = true writes anyway)
--        "undo"   takes this builder's blocks out again (every other block stays)
--        "check"  reads the modules as they stand and runs every check on them
--   opts.skip = { lightsout = true, ... }: leave a quest out (the arc's chain closes over it; a person left with no quest
--   and no delivery to them is left out too). Progress and the last report: _G.MX_Quests3 (the MCP's waiter may give up
--   after ~30 s: poll it).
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
-- NEON HARBOR (layouts/west.lua, the fourth layout): ring road WRing round the box x -15,300 .. -10,900, z -3,600 .. 0;
-- avenues x -14,980, -14,443, -13,906 (wide), -13,369, -12,831, -12,294 (wide), -11,757, -11,220; streets z -3,280 ..
-- -320 every 296 (street 6, z -1,800, wide); the park between avenues 4 and 6, streets 4 and 8; the diagonal "Broadway"
-- (chains WDiag<avenue><E|W>, two legs: avenues 1 .. 4 and 6 .. 8) from (-14,980, -468) to (-11,220, -2,540); three dock
-- roads WDock1 .. 3 east off the ring at z -2,760, -1,208, -840 to the shore. `offset` = how far the city has moved since
-- (x, z): ONLY the people's planned spots use it (every other place is read from the decks where they stand).
local NEON = {
	root = "MXWest", district = "NeonHarbor", offset = V3(0, 0, 0),
	middle = V3(-13100, 0, -1800), -- the ring box's middle: a dock road's quay end is its end away from here
	-- NIKO: the east sidewalk (x -11,202 .. -11,190) of avenue 8, the grid's edge toward the docks, between streets 8 and 9
	niko = { x = -11196, z = -1060, along = V3(0, 0, 1), toward = V3(-1, 0, 0) },
	-- OPAL: the east sidewalk of avenue 4 = the central park's west edge (the grass starts at its outer edge), between
	-- streets 5 and 6
	opal = { x = -13345, z = -1950, along = V3(0, 0, 1), toward = V3(-1, 0, 0) },
	-- CARGO SPILL: on each dock road, a token at each share of its length from the ring end, `sway` either side of its
	-- middle line in turn, `over` over the deck
	docks = { chains = { "WDock1", "WDock2", "WDock3" }, shares = { 0.35, 0.55, 0.75, 0.92 }, sway = 7, over = 3.5, least = 9 },
	-- BROADWAY: one gate over the middle of each chain whose name starts with `prefix` (its longest box deck), `over` over
	-- the road, facing along the deck; ordered along `way` (south-west to north-east)
	diag = { prefix = "WDiag", way = V3(3760, 0, -2072), over = 7, ringRadius = 18, least = 8 },
}
-- SUMMIT CITY (layouts/east.lua): ring road ERing round x 15,000 .. 19,600, z -1,700 .. 2,100; the ridge along x 17,300
-- (90 high; its feet x 16,200 and 18,400); flank grids EW (avenues 15,320, 15,760, 16,200) and EE (18,400, 18,840, 19,280),
-- streets z -1,380 .. 1,780 every 395 (z 200 the boulevard); three streets over the ridge EOver1 .. 3; the crest road
-- ECrestN / ECrestS at y 90 along x 17,300 (z -985 .. 1,385); the switchback ESwitchback (no AI traffic) from the east foot
-- avenue at street 4 (18,400, -195) up to the crest road at (17,300, -825); the ring's north side (z -1,700) level at y 0
-- through the ridge in an open cutting between the feet.
local SUMMIT = {
	root = "MXEast", district = "SummitCity", offset = V3(0, 0, 0),
	-- BRAM: the east sidewalk of the west flank's middle avenue (x 15,760), between the boulevard and street 6
	bram = { x = 15784, z = 400, along = V3(0, 0, 1), toward = V3(-1, 0, 0) },
	-- ELKE: the east sidewalk of the east foot avenue (x 18,400), between streets 3 and 4, by the switchback's foot
	elke = { x = 18424, z = -400, along = V3(0, 0, 1), toward = V3(-1, 0, 0) },
	-- HIGH PASS: the crest road's box deck nearest `near` (planned: half way along its north half), a zone over it
	crest = { chain = "ECrestN", near = V3(17300, 0, -450), size = V3(44, 14, 60) },
	-- HAIRPINS: the switchback's decks in order from the one nearest `foot`; a gate on the first box deck past each
	-- `step` studs along it, from `first` on, none within `endClear` of its top end
	switchback = { chain = "ESwitchback", foot = V3(18382, 0, -195), first = 100, step = 170, endClear = 90, over = 7, ringRadius = 16, least = 7 },
	-- SNOWDRIFT: the ring's north side in the cutting: its line read from the ring's box decks between the feet
	-- (`from` .. `to`, within `near` of `line`); a token every `step` from x0 to x1, `sway` either side in turn
	cutting = { chain = "ERing", line = -1700, near = 120, from = 16200, to = 18400, x0 = 16300, x1 = 18300, step = 200, sway = 14, over = 3.5, least = 9 },
}
-- The clocks: seconds = the straight-line way x slack / pace, rounded up to 5 (at least 30). pace 48 studs/s = 40 % of a
-- stock car's top speed (120), the game's own standard (Config's note on OPENING NIGHT); the slack is for what a straight
-- line leaves out, each set so the way by road (estimated from the layouts, reports/R.md) asks 36 .. 45 studs/s: the
-- dock roads are dead ends driven out and back and reached over the ring's exit lanes (2.0); the park lies across the
-- market run (1.5); Broadway's two legs are joined round the park (1.25); the ridge climbs 12 % (1.5); the switchback's
-- hairpins (1.7); the cutting is reached by the east flank's north link (1.4).
local CLOCK = {
	cargospill = { pace = 48, slack = 2.0 }, marketrun = { pace = 48, slack = 1.5 }, broadway = { pace = 48, slack = 1.25 },
	highpass = { pace = 48, slack = 1.5 }, switchback = { pace = 48, slack = 1.7 }, snowdrift = { pace = 48, slack = 1.4 },
}
local STOCK_TOP = 120 -- studs/s, for the checks' pace lines only (a clock may ask at most 65 % of it)
-- THE QUESTS, each arc's in its order (every one after the one before it; the first of an arc open from the start).
-- key = its convo keys' stem; a deliver's `arrive` = the convo its target says on arrival; cross = a cross-map delivery
-- (paid up to $15,000); clock = a deliver on a clock.
local QUESTS = {
	{ id = "cargospill", arc = "neon", giver = "niko", kind = "tokens", course = "course_cargospill", reward = 6000, title = "CARGO SPILL", icon = "m_harbour", key = "niko" },
	{ id = "marketrun", arc = "neon", giver = "niko", kind = "deliver", target = "opal", arrive = "opal_fish", clock = true, reward = 5400, title = "MARKET RUN", icon = "m_coffee", key = "niko_run" },
	{ id = "broadway", arc = "neon", giver = "opal", kind = "rings", course = "course_broadway", reward = 7500, title = "BROADWAY", icon = "m_megajump", key = "opal_ring" },
	{ id = "lightsout", arc = "neon", giver = "opal", kind = "escape", escape = 150, chase = { from = 2, to = 4, every = 45, grace = 10 }, reward = 9000, title = "LIGHTS OUT", icon = "m_escape", iconAlt = "m_getaway", key = "opal_escape" },
	{ id = "highpass", arc = "summit", giver = "bram", kind = "reach", zone = "zone_crestroad", reward = 5400, title = "HIGH PASS", icon = "m_lookout", key = "bram" },
	{ id = "switchback", arc = "summit", giver = "elke", kind = "rings", course = "course_switchback", reward = 6600, title = "HAIRPINS", icon = "m_megajump", key = "elke_switch" },
	{ id = "snowdrift", arc = "summit", giver = "elke", kind = "tokens", course = "course_snowdrift", reward = 6000, title = "SNOWDRIFT", icon = "m_firstflight", key = "elke_snow" },
	{ id = "longhaul", arc = "summit", giver = "bram", kind = "deliver", target = "niko", arrive = "niko_haul", cross = true, reward = 15000, title = "LONG HAUL", icon = "m_key", key = "bram_haul" },
}
local REWARD = { min = 5000, max = 10000, cross = 15000, cityMin = 24000, cityMax = 34000 } -- (the contract's scale)
local CHASE_TOP = 4 -- the highest chase stage a quest of this builder may reach (HOT STREAK's, SHORE LEAVE's: fair for a stock car)
-- THE NEW PEOPLE (their Config row, their Cast row as text: every catalog id is one the existing cast wears; the comment
-- names who wears it)
local PEOPLE = {
	niko = {
		spot = "spot_neon_docks", city = NEON, hello = "niko_hello",
		config = 'name = "NIKO", role = "Crane Operator", spot = "spot_neon_docks", color = C3(255, 170, 40)',
		cast = {
			"\t-- NIKO, crane operator (Neon Harbor): hard hat (BIG RAY's), brown parka (MARV's) over a grey T-shirt, brown cargo pants\n",
			"\tniko = {\n\t\thead = 11236434712,\n\t\thair = \"9243992729\",\n\t\that = \"11844853\",\n",
			"\t\tlayered = { { 9112474888, \"TShirt\", 1 }, { 8648397446, \"Jacket\", 2 }, { 6984740059, \"Pants\", 1 } },\n",
			"\t\tskin = SKIN[6], torso = SKIN[6], legs = SKIN[6],\n",
			"\t\theight = 1.05, width = 1.1, idle = \"default\", extras = { \"nod\" }, jaw = 0.9, gender = \"m\",\n\t},\n",
		},
	},
	opal = {
		spot = "spot_neon_park", city = NEON, hello = "opal_hello",
		config = 'name = "OPAL", role = "Night Market Cook", spot = "spot_neon_park", color = C3(170, 110, 255)',
		cast = {
			"\t-- OPAL, night-market cook (Neon Harbor): freckles, wavy brown hair, black knit sweater under a light denim jacket, black jeans\n",
			"\topal = {\n\t\thead = 11244608373,\n\t\thair = \"7193448258\",\n",
			"\t\tlayered = { { 9240757332, \"Sweater\", 1 }, { 8516609675, \"Jacket\", 2 } },\n",
			"\t\tpants = 382538503,\n",
			"\t\tskin = SKIN[4], torso = SKIN[4], legs = SKIN[4],\n",
			"\t\theight = 0.97, width = 0.97, idle = \"bubbly\", extras = { \"happy\" }, jaw = 1, gender = \"f\",\n\t},\n",
		},
	},
	bram = {
		spot = "spot_summit_west", city = SUMMIT, hello = "bram_hello",
		config = 'name = "BRAM", role = "Ski Patrol", spot = "spot_summit_west", color = C3(235, 60, 60)',
		cast = {
			"\t-- BRAM, ski patrol (Summit City): goggles (ZED's), teal zip hoodie (NOVA's), brown motorcycle pants, side-parted hair\n",
			"\tbram = {\n\t\thead = 107792872043245,\n\t\thair = \"7193419595\",\n\t\that = \"29296054\",\n",
			"\t\tlayered = { { 8648389231, \"Jacket\", 2 }, { 8721985925, \"Pants\", 1 } },\n",
			"\t\tskin = SKIN[1], torso = SKIN[1], legs = SKIN[1],\n",
			"\t\theight = 1.04, width = 1.02, idle = \"superhero\", extras = { \"salute\" }, jaw = 0.9, gender = \"m\",\n\t},\n",
		},
	},
	elke = {
		spot = "spot_summit_east", city = SUMMIT, hello = "elke_hello",
		config = 'name = "ELKE", role = "Hut Keeper", spot = "spot_summit_east", color = C3(120, 210, 255)',
		cast = {
			"\t-- ELKE, hut keeper (Summit City): blonde side part (MS. VALE's), grey knit sweater under a white trench coat, black jeans\n",
			"\telke = {\n\t\thead = 10723855306,\n\t\thair = \"7193386173\",\n",
			"\t\tlayered = { { 9240758221, \"Sweater\", 1 }, { 8648380153, \"Jacket\", 2 } },\n",
			"\t\tpants = 382537569,\n",
			"\t\tskin = SKIN[2], torso = SKIN[2], legs = SKIN[2],\n",
			"\t\theight = 0.98, width = 0.97, idle = \"default\", extras = { \"think\" }, jaw = 0.95, gender = \"f\",\n\t},\n",
		},
	},
}
local PEOPLE_ORDER = { "niko", "opal", "bram", "elke" }
-- THE LINES (only people talk; 4 .. 16 words; never "Tesla", no brand names; no thanks line says to come back). lead = a
-- last thanks line that names the next quest's person: said only while that quest (`to`) is in.
local LINES = {
	niko_hello = { { "Biggest cranes on the coast, and I run every one of them.", "wave" }, { "Busy night on the docks. It's always a busy night.", "laugh" } },
	niko_offer = { { "A crane swung wide and dropped crates all over the docks.", "confused" }, { "Three dock roads, cargo everywhere. Grab it before the tide does!", "point" } },
	niko_progress = { { "All three dock roads, right out to the quay and back!", "point" } },
	niko_done = { { "Every crate back on a pallet. You'd make a fine crane driver.", "cheer" } },
	niko_run_offer = { { "Opal's stall by the park needs this fish while it's fresh.", "happy" }, { "Round the park to its west side. The ice is melting!", "point" } },
	niko_run_progress = { { "West side of the park, right by the grass. Hurry!", "point" } },
	opal_fish = { { "Fresh fish, still cold! The night market opens on time.", "cheer" } },
	niko_run_done = { { "Opal says the soup sold out in an hour. Nice driving.", "laugh" } },
	niko_haul = { { "A parcel from Summit City? Bram finally sent my snow chains!", "laugh" }, { "All the way over both sea bridges. That's a proper delivery.", "happy" } },
	opal_hello = { { "Best noodles in Neon Harbor, right here on the park's edge.", "wave" }, { "Niko down by the docks always has work. Start with him.", "point" } },
	opal_ring_offer = { { "Broadway cuts across the whole city at a slant. Nobody drives it right.", "think" }, { "Through every gate along it, on both sides of the park. Go!", "point" } },
	opal_ring_progress = { { "Every gate on Broadway, the slanted avenue, both sides of the park!", "point" } },
	opal_ring_done = { { "Corner to corner! The whole market was cheering for you.", "clap" } },
	opal_escape_offer = { { "The police shut my stall the minute the neon comes on.", "disagree" }, { "Lead them round the ring road until they give up!", "point" } },
	opal_escape_progress = { { "Keep them busy out on the ring road. Don't stop moving!", "point" } },
	opal_escape_done = { { "Not a siren in sight. The market stays open all night!", "cheer" } },
	bram_hello = { { "Ski patrol. If it's snowing up here, I'm working.", "salute" }, { "Watch the ice on the ridge roads. It bites.", "point" } },
	bram_offer = { { "My radio on the crest road went quiet an hour ago.", "think" }, { "Get over the ridge and up to the crest road. Quick!", "point" } },
	bram_progress = { { "Up over the ridge, then along the crest road. Go!", "point" } },
	bram_done = { { "You made the crest that fast? The radio works fine now.", "happy" }, lead = { to = "switchback", "Elke by the switchback needs a fast driver. Go see her.", "point" } },
	bram_haul_offer = { { "Niko in Neon Harbor ordered snow chains. Don't ask me why.", "shrug" }, { "Over the Eastway, across the mainland, over the Westway. Long drive.", "point" } },
	bram_haul_progress = { { "Neon Harbor, far out west. Follow the highways over both bridges.", "point" } },
	bram_haul_done = { { "Niko radioed. He says the chains fit perfectly.", "laugh" } },
	elke_hello = { { "My hut sits at the foot of the switchback. Tea's always on.", "wave" }, { "Bram on the west side knows the ridge best. Ask him first.", "point" } },
	elke_switch_offer = { { "The switchback has no traffic, only hairpins. Perfect for a time trial.", "think" }, { "Through every gate, all the way up to the crest. Go!", "point" } },
	elke_switch_progress = { { "Up the switchback, through every gate, round every hairpin!", "point" } },
	elke_switch_done = { { "Hairpin to hairpin, clean. That's the fastest climb I've seen.", "clap" } },
	elke_snow_offer = { { "The snow plough spilled its marker lights all through the cutting.", "confused" }, { "Collect every one along the cutting before the snow buries them!", "point" } },
	elke_snow_progress = { { "Every light along the cutting, on the ring road's north side!", "point" } },
	elke_snow_done = { { "All of them! The plough can find its way home now.", "cheer" }, lead = { to = "longhaul", "Bram has a parcel going all the way to Neon Harbor.", "point" } },
}

----------------------------------------------------------------------------------------
-- TEXT: this builder's blocks in a script's source
----------------------------------------------------------------------------------------
local BEGIN, END = "-- MX QUESTS 3 BEGIN (generated by [update 2 tree/map-expansion/67_quests_cities.lua)\n", "-- MX QUESTS 3 END\n"
local ORDER_OPEN, ORDER_CLOSE = "--[[MX3]] ", "--[[/MX3]] "
local NAMES = { "Config", "Places", "Cast" }
local ROBBERY = { "-- ROBBERY PLACES BEGIN", "-- ROBBERY PLACES END\n" } -- (the bank session's block in Config: never inside it, never changed)

local function strip(src: string): string
	src = string.gsub(src, "\r", "")
	while true do
		local a = string.find(src, BEGIN, 1, true)
		if not a then break end
		local _, b = string.find(src, END, a, true)
		assert(b, "a MX QUESTS 3 block with no end")
		src = string.sub(src, 1, a - 1) .. string.sub(src, b + 1)
	end
	local a = string.find(src, ORDER_OPEN, 1, true)
	if a then
		local _, b = string.find(src, ORDER_CLOSE, a, true)
		assert(b, "the MX3 order mark with no end")
		src = string.sub(src, 1, a - 1) .. string.sub(src, b + 1)
	end
	return src
end
-- the bank session's block, as it stands in a Config source ("" when there is none)
local function robbery(src: string): string
	local a = string.find(src, ROBBERY[1], 1, true)
	if not a then return "" end
	local _, b = string.find(src, ROBBERY[2], a, true)
	return string.sub(src, a, b or #src)
end
-- `text` as a block right after `anchor`, which must stand once in `src` and never inside the bank session's block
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
-- a throw-away copy of the WHOLE Shared folder beside the real one, with other sources if given; the modules required
-- from it (66's lesson, 2026-11-22: Config requires Shared.BankHeist, and in edit mode a plain require of the standing
-- module hands back a copy cached before another session's push)
local function probe(src: { [string]: string }?): any
	local shared = M.Parent:Clone()
	shared.Name = "__MX3SharedProbe"
	local tmp = shared.Missions
	local ok, res = pcall(function()
		for name, text in src or {} do
			local okSet = pcall(function() tmp[name].Source = text end)
			if not okSet then SES:UpdateSourceAsync(tmp[name], function() return text end) end
		end
		shared.Parent = M.Parent.Parent
		return { Config = require(tmp.Config), Places = require(tmp.Places), Cast = require(tmp.Cast), Rules = require(tmp.Rules),
			ChaseRules = require(tmp.ChaseRules) }
	end)
	shared:Destroy()
	assert(ok, "the modules do not run: " .. tostring(res))
	return res
end

----------------------------------------------------------------------------------------
-- THE PLACE: vertical rays, what a person stands on, a road under a point, the decks of a road chain
----------------------------------------------------------------------------------------
local state = { stage = "start", done = 0, total = 0, finished = false, report = nil :: string? }
_G.MX_Quests3 = state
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
-- The way through a set of points from `from`, nearest first, in straight flat lines: (studs, the points in that order).
-- The same in the plan (the clocks) and in the checks (the pace each clock asks).
local function tour(from: Vector3, pts: { Vector3 }): (number, { Vector3 })
	local left, at, way, order = table.clone(pts), from, 0, {}
	while #left > 0 do
		local bi, bd = 1, math.huge
		for i, p in left do
			if flatDist(at, p) < bd then bi, bd = i, flatDist(at, p) end
		end
		way += bd
		at = table.remove(left, bi) :: Vector3
		table.insert(order, at)
	end
	return way, order
end
-- A road's top at (x, z): (y, nil) or (nil, why). The highest part named Deck of Map.Roads there (the new roads' surface:
-- city2/40_roads.lua), nothing over it for 60 studs (a lamp's head, a sign, a building, a deck crossing over, a tunnel).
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
	local hit = cast(x, z, 200, -12)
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
-- the first place along a sidewalk, from the planned one outwards, where a person can stand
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
-- the parts named Deck of the road chain Map.Roads.<root>.<chain> (nil + why when it does not stand)
local function decksOf(root: string, chain: string): ({ BasePart }?, string?)
	local r = map:FindFirstChild("Roads") and map.Roads:FindFirstChild(root)
	if not r then return nil, "Map.Roads." .. root .. " does not stand" end
	local ch = r:FindFirstChild(chain)
	if not ch then return nil, "Map.Roads." .. root .. "." .. chain .. " does not stand" end
	local out = {}
	for _, d in ch:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Deck" then table.insert(out, d) end
	end
	if #out == 0 then return nil, "Map.Roads." .. root .. "." .. chain .. " has no part named Deck" end
	return out, nil
end
-- a box deck (L.beam: a Part, its length along its own Z, its top face up): its top's centre and its direction along
local function isBox(d: BasePart): boolean
	return d.ClassName == "Part"
end
local function deckTop(d: BasePart): Vector3
	return d.CFrame * V3(0, d.Size.Y / 2, 0)
end
-- a straight chain's centre line from its box decks: { a = its end nearer `near` (flat), u = flat unit along it, len,
-- right = flat unit across }; nil + why when it has no box deck or is not straight
local function chainLine(decks: { BasePart }, near: Vector3): (any?, string?)
	local longest = nil
	for _, d in decks do
		if isBox(d) and (not longest or d.Size.Z > longest.Size.Z) then longest = d end
	end
	if not longest then return nil, "no box deck" end
	local c, u = deckTop(longest), flat(longest.CFrame.LookVector)
	local right = V3(-u.Z, 0, u.X)
	local lo, hi = math.huge, -math.huge
	for _, d in decks do
		if isBox(d) then
			local t = deckTop(d)
			local du = flat(d.CFrame.LookVector)
			if math.abs(du:Dot(u)) < 0.999 then return nil, "not straight: " .. d:GetFullName() .. " turns off its line" end
			local off = (V3(t.X, 0, t.Z) - V3(c.X, 0, c.Z)):Dot(right)
			if math.abs(off) > 2 then return nil, ("not straight: a deck %.1f off its line"):format(off) end
			for _, s in { -1, 1 } do
				local e = (V3(t.X, 0, t.Z) - V3(c.X, 0, c.Z)):Dot(u) + s * d.Size.Z / 2 * math.abs(du:Dot(u))
				lo, hi = math.min(lo, e), math.max(hi, e)
			end
		end
	end
	local a, b = V3(c.X, 0, c.Z) + u * lo, V3(c.X, 0, c.Z) + u * hi
	if flatDist(b, near) < flatDist(a, near) then
		a, b, u, right = b, a, -u, -right
	end
	return { a = a, u = u, len = hi - lo, right = right }, nil
end
-- the decks of a chain in their order along it: from the one nearest `start`, each next the nearest not yet taken
-- (the pieces of a road follow end to end; a hairpin's other leg lies 2 x its radius away or more)
local function walk(decks: { BasePart }, start: Vector3): { BasePart }
	local left, out, at = table.clone(decks), {}, start
	while #left > 0 do
		local bi, bd = 1, math.huge
		for i, d in left do
			local q = d.Position
			local dist = V3(q.X - at.X, 0, q.Z - at.Z).Magnitude
			if dist < bd then bi, bd = i, dist end
		end
		local d = table.remove(left, bi) :: BasePart
		table.insert(out, d)
		at = d.Position
	end
	return out
end

----------------------------------------------------------------------------------------
-- THE PLAN: every place of the eight quests, read from the place. P.problems[id] = why that quest cannot be placed.
----------------------------------------------------------------------------------------
local function plan(Base: any): any
	local P = { spots = {}, courses = {}, zones = {}, times = {}, notes = {}, problems = {} }
	local function note(s: string) table.insert(P.notes, s) end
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
		local row = PEOPLE[id]
		local nom = row.city[id]
		local s, why = findSpot(nom, row.city.offset)
		if s then
			P.spots[id] = s
			note(("%s stands at (%.1f, %.2f, %.1f) on a sidewalk, the road %d studs ahead%s"):format(string.upper(id), s.pos.X, s.pos.Y, s.pos.Z, s.road,
				if s.moved ~= 0 then (" (moved %d along the sidewalk from the planned spot)"):format(s.moved) else ""))
		else
			P.spots[id] = false
			note(("%s: NO PLACE TO STAND near (%d, %d): %s"):format(string.upper(id), nom.x + row.city.offset.X, nom.z + row.city.offset.Z, tostring(why)))
		end
	end

	-- CARGO SPILL: tokens along the three dock roads, toward their quay ends
	guard("cargospill", function(): string?
		local D = NEON.docks
		local niko = P.spots.niko
		if not niko then return "NIKO has no place to stand" end
		local pts, left, lines = {}, 0, {}
		for _, name in D.chains do
			local decks, why = decksOf(NEON.root, name)
			if not decks then return why end
			local line, why2 = chainLine(decks, NEON.middle + NEON.offset)
			if not line then return name .. ": " .. tostring(why2) end
			table.insert(lines, ("%s %.0f long from (%.0f, %.0f)"):format(name, line.len, line.a.X, line.a.Z))
			for i, share in D.shares do
				local q = line.a + line.u * (share * line.len) + line.right * (D.sway * (if i % 2 == 0 then 1 else -1))
				local y = roadTop(q.X, q.Z)
				if y then table.insert(pts, V3(q.X, y + D.over, q.Z)) else left += 1 end
			end
		end
		if #pts < D.least then return ("only %d crates found a road under them (%d did not)"):format(#pts, left) end
		local way, order = tour(niko.pos, pts)
		P.times.cargospill = seconds("cargospill", way)
		local first = order[1]
		P.courses.course_cargospill = { kind = "tokens", points = order, start = { pos = first - V3(0, D.over, 0), look = flat(first - niko.pos) },
			about = ("CARGO SPILL (Neon Harbor, NIKO): %d crates %s over the dock roads (%s), at %s of each one's length from the ring, %s either side of its middle in turn; nearest first from NIKO, ~%.0f studs in straight lines"):format(
				#order, f(D.over), table.concat(lines, ", "), table.concat(D.shares, " / "), f(D.sway), way) }
		if left > 0 then note(("CARGO SPILL: %d crates left out (no clear road under them)"):format(left)) end
		return nil
	end)

	-- MARKET RUN: NIKO's fish to OPAL, on a clock
	guard("marketrun", function(): string?
		local niko, opal = P.spots.niko, P.spots.opal
		if not niko then return "NIKO has no place to stand" end
		if not opal then return "OPAL has no place to stand" end
		local way = flatDist(niko.pos, opal.pos)
		P.times.marketrun = seconds("marketrun", way)
		note(("MARKET RUN: NIKO to OPAL %.0f studs in a straight line"):format(way))
		return nil
	end)

	-- BROADWAY: a gate over the middle of every stretch of the diagonal avenue
	guard("broadway", function(): string?
		local D = NEON.diag
		local opal = P.spots.opal
		if not opal then return "OPAL has no place to stand" end
		local root = map:FindFirstChild("Roads") and map.Roads:FindFirstChild(NEON.root)
		if not root then return "Map.Roads." .. NEON.root .. " does not stand" end
		local way = flat(D.way)
		local gates, names = {}, {}
		for _, ch in root:GetChildren() do
			if string.sub(ch.Name, 1, #D.prefix) == D.prefix then
				local longest = nil
				for _, d in ch:GetChildren() do
					if d:IsA("BasePart") and d.Name == "Deck" and isBox(d) and (not longest or d.Size.Z > longest.Size.Z) then longest = d end
				end
				if longest then
					local c = deckTop(longest)
					local y, why = roadTop(c.X, c.Z)
					if not y then return ("the gate over %s at (%.0f, %.0f): %s"):format(ch.Name, c.X, c.Z, tostring(why)) end
					local along = longest.CFrame.LookVector
					if along:Dot(way) < 0 then along = -along end
					table.insert(gates, { p = V3(c.X, y + D.over, c.Z), dir = along, name = ch.Name })
				end
			end
		end
		if #gates < D.least then return ("only %d stretches of the diagonal (chains %s*) stand with a box deck"):format(#gates, D.prefix) end
		table.sort(gates, function(a, b) return a.p:Dot(way) < b.p:Dot(way) end)
		local pts, frames = {}, {}
		for _, g in gates do
			table.insert(pts, g.p)
			table.insert(frames, g.dir)
			table.insert(names, g.name)
		end
		local length = 0
		for i = 2, #pts do length += flatDist(pts[i - 1], pts[i]) end
		local w = tour(opal.pos, pts)
		P.times.broadway = seconds("broadway", w)
		P.courses.course_broadway = { kind = "rings", ringRadius = D.ringRadius, points = pts, frames = frames,
			start = { pos = pts[1] - V3(0, D.over, 0), look = flat(frames[1]) },
			about = ("BROADWAY (Neon Harbor, OPAL): %d gates %s over the diagonal avenue's middle line, one over each stretch's deck (%s), radius %s, each facing along its own deck; any order; first to last gate %.0f studs, from OPAL nearest first ~%.0f"):format(
				#pts, f(D.over), table.concat(names, " "), f(D.ringRadius), length, w) }
		return nil
	end)

	-- LIGHTS OUT: an escape; nothing to place (its chase row is data)
	guard("lightsout", function(): string?
		if not P.spots.opal then return "OPAL has no place to stand" end
		return nil
	end)

	-- HIGH PASS: a zone on the crest road
	guard("highpass", function(): string?
		local S = SUMMIT.crest
		local bram = P.spots.bram
		if not bram then return "BRAM has no place to stand" end
		local decks, why = decksOf(SUMMIT.root, S.chain)
		if not decks then return why end
		local near = S.near + SUMMIT.offset
		local best, bestD = nil, math.huge
		for _, d in decks do
			if isBox(d) and flatDist(deckTop(d), near) < bestD then best, bestD = d, flatDist(deckTop(d), near) end
		end
		if not best then return S.chain .. " has no box deck" end
		local c = deckTop(best)
		local y, why2 = roadTop(c.X, c.Z)
		if not y then return ("the crest road at (%.0f, %.0f): %s"):format(c.X, c.Z, tostring(why2)) end
		local along = best.CFrame.LookVector
		if along:Dot(V3(0, 0, -1)) < 0 then along = -along end -- (facing north: the way a car from the boulevard turns)
		local centre = V3(c.X, y + S.size.Y / 2, c.Z)
		P.zones.zone_crestroad = { pos = centre, dir = along, size = S.size,
			about = ("the crest road %s: over its box deck nearest (%.0f, %.0f) (its top %.2f), %s across, %s along"):format(S.chain, near.X, near.Z, y, f(S.size.X), f(S.size.Z)) }
		local way = flatDist(bram.pos, centre)
		P.times.highpass = seconds("highpass", way)
		note(("HIGH PASS: the crest road's deck at (%.0f, %.1f, %.0f), %.0f studs from BRAM in a straight line, %.0f from the planned point"):format(c.X, y, c.Z, way, bestD))
		return nil
	end)

	-- HAIRPINS: gates up the switchback, leaning with its climb
	guard("switchback", function(): string?
		local S = SUMMIT.switchback
		local elke = P.spots.elke
		if not elke then return "ELKE has no place to stand" end
		local decks, why = decksOf(SUMMIT.root, S.chain)
		if not decks then return why end
		local list = walk(decks, S.foot + SUMMIT.offset)
		local arc, total = { 0 }, 0
		for i = 2, #list do
			total += (list[i].Position - list[i - 1].Position).Magnitude
			arc[i] = total
		end
		local pts, frames, mark, rise = {}, {}, S.first, {}
		for i, d in list do
			if arc[i] >= mark and arc[i] <= total - S.endClear and isBox(d) then
				local c = deckTop(d)
				local y, why2 = roadTop(c.X, c.Z)
				if not y then return ("the gate at (%.0f, %.0f): %s"):format(c.X, c.Z, tostring(why2)) end
				local along = d.CFrame.LookVector
				local nextAt = if list[i + 1] then list[i + 1].Position else c
				if along:Dot(nextAt - d.Position) < 0 then along = -along end
				table.insert(pts, V3(c.X, y + S.over, c.Z))
				table.insert(frames, flat(along)) -- (the planning session, 2026-11-22: level frames, as every ring the game has; the deck leans 4 degrees at most)
				table.insert(rise, ("%.1f"):format(math.deg(math.asin(math.clamp(along.Y, -1, 1)))))
				mark = arc[i] + S.step
			end
		end
		if #pts < S.least then return ("only %d gates on the switchback's %d decks (%.0f studs along)"):format(#pts, #list, total) end
		local w = tour(elke.pos, pts)
		P.times.switchback = seconds("switchback", w)
		P.courses.course_switchback = { kind = "rings", ringRadius = S.ringRadius, points = pts, frames = frames,
			start = { pos = pts[1] - V3(0, S.over, 0), look = flat(frames[1]) },
			about = ("HAIRPINS (Summit City, ELKE): %d gates %s over the switchback (%s, no AI traffic), one about every %s studs of its %d decks (%.0f along), radius %s, each facing along its own deck and leaning with it (degrees: %s); any order; from ELKE nearest first ~%.0f studs"):format(
				#pts, f(S.over), S.chain, f(S.step), #list, total, f(S.ringRadius), table.concat(rise, " "), w) }
		return nil
	end)

	-- SNOWDRIFT: tokens along the ring road's north side in the cutting
	guard("snowdrift", function(): string?
		local S = SUMMIT.cutting
		local elke = P.spots.elke
		if not elke then return "ELKE has no place to stand" end
		local decks, why = decksOf(SUMMIT.root, S.chain)
		if not decks then return why end
		local O = SUMMIT.offset
		local zs, n = 0, 0
		for _, d in decks do
			local t = deckTop(d)
			if isBox(d) and t.X >= S.from + O.X and t.X <= S.to + O.X and math.abs(t.Z - (S.line + O.Z)) <= S.near then
				zs += t.Z
				n += 1
			end
		end
		if n == 0 then return ("no box deck of %s between x %d and %d within %d of z %d"):format(S.chain, S.from + O.X, S.to + O.X, S.near, S.line + O.Z) end
		local line = zs / n
		local pts, left, k = {}, 0, 0
		for x = S.x0 + O.X, S.x1 + O.X, S.step do
			k += 1
			local z = line + S.sway * (if k % 2 == 0 then 1 else -1)
			local y = roadTop(x, z)
			if y then table.insert(pts, V3(x, y + S.over, z)) else left += 1 end
		end
		if #pts < S.least then return ("only %d lights found a road under them (%d did not)"):format(#pts, left) end
		local way, order = tour(elke.pos, pts)
		P.times.snowdrift = seconds("snowdrift", way)
		P.courses.course_snowdrift = { kind = "tokens", points = order, start = { pos = order[1] - V3(0, S.over, 0), look = flat(order[#order] - order[1]) },
			about = ("SNOWDRIFT (Summit City, ELKE): %d lights %s over the ring road's north side in the cutting (its line z %.1f, read from %d decks), one every %d studs from x %d to %d, %d either side of the middle in turn; nearest first from ELKE ~%.0f studs"):format(
				#order, f(S.over), line, n, S.step, S.x0 + O.X, S.x1 + O.X, S.sway, way) }
		if left > 0 then note(("SNOWDRIFT: %d lights left out (no clear road under them)"):format(left)) end
		return nil
	end)

	-- LONG HAUL: BRAM's parcel to NIKO, no clock
	guard("longhaul", function(): string?
		local bram, niko = P.spots.bram, P.spots.niko
		if not bram then return "BRAM has no place to stand" end
		if not niko then return "NIKO has no place to stand" end
		note(("LONG HAUL: BRAM to NIKO %.0f studs in a straight line (no clock)"):format(flatDist(bram.pos, niko.pos)))
		return nil
	end)
	return P
end

----------------------------------------------------------------------------------------
-- THE SOURCES: the plan as this builder's blocks in the three scripts
----------------------------------------------------------------------------------------
-- the quests that go in, each with its `after` (the arc's chain closes over a quest left out)
local function kept(P: any): { any }
	local list, last = {}, {}
	for _, q in QUESTS do
		if not opts.skip or not opts.skip[q.id] then
			local placed = not P.problems[q.id] and (not PEOPLE[q.giver] or P.spots[q.giver]) and (not q.target or not PEOPLE[q.target] or P.spots[q.target])
			if placed then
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
		if q.target then people[q.target] = true end
	end
	-- Places
	local spots, casts, peopleRows, hellos = {}, {}, {}, {}
	for _, id in PEOPLE_ORDER do
		local row, s = PEOPLE[id], P.spots[id]
		if people[id] and s then
			table.insert(spots, ("\t\t-- %s: on a sidewalk (its top), facing the street beside it; found in the place by 67_quests_cities.lua\n"):format(string.upper(id)))
			table.insert(spots, ("\t\t%s = { cf = %s, district = %q, inside = false },\n"):format(row.spot, atText(s.pos, s.look), row.city.district))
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
		config = after(config, "Config.People = {\n", "\t-- NEON HARBOR's and SUMMIT CITY's people (67_quests_cities.lua): two in each city\n" .. table.concat(peopleRows))
		config = after(config, "Config.Hello = {\n", "\t" .. table.concat(hellos, " ") .. "\n")
	end
	do
		local a = string.find(config, '"getaway",\n}', 1, true)
		assert(a, "Config.Order's end not found")
		assert(not string.find(config, '"getaway",\n}', a + 1, true), "Config.Order's end not unique")
		local list = {}
		for _, q in quests do table.insert(list, '"' .. q.id .. '", ') end
		config = string.sub(config, 1, a - 1) .. ORDER_OPEN .. table.concat(list) .. ORDER_CLOSE .. string.sub(config, a)
	end
	local rows = { "\t-- NEON HARBOR (arc \"neon\") and SUMMIT CITY (arc \"summit\"), 67_quests_cities.lua (2026-11-22): two new arcs, each open\n",
		"\t-- from the start, each quest after the one before; four kinds in each city. Rewards on the scale of 2026-11-21 (story quests x3).\n" }
	for _, q in quests do
		local parts = { ("giver = %q, kind = %q"):format(q.giver, q.kind) }
		if q.course then table.insert(parts, ("course = %q"):format(q.course)) end
		if q.zone then table.insert(parts, ("zone = %q"):format(q.zone)) end
		if q.target then table.insert(parts, ("target = %q"):format(q.target)) end
		if q.escape then table.insert(parts, ("escape = %d"):format(q.escape)) end
		if P.times[q.id] then table.insert(parts, ("time = %d"):format(P.times[q.id])) end
		table.insert(parts, ("reward = %d, arc = %q"):format(q.reward, q.arc))
		if q.after then table.insert(parts, ("after = %q"):format(q.after)) end
		table.insert(parts, ("title = %q, icon = %q"):format(q.title, q.icon))
		if q.iconAlt then table.insert(parts, ("iconAlt = %q"):format(q.iconAlt)) end
		local chase = ""
		if q.chase then
			chase = ("\n\t\tchase = { from = %d, to = %d, every = %d, grace = %d },"):format(q.chase.from, q.chase.to, q.chase.every, q.chase.grace)
		end
		local convo = ("offer = %q, progress = %q, "):format(q.key .. "_offer", q.key .. "_progress")
		if q.arrive then convo ..= ("arrive = %q, "):format(q.arrive) end
		convo ..= ("done = %q"):format(q.key .. "_done")
		table.insert(rows, ("\t%s = { %s,%s\n\t\tconvo = { %s } },\n"):format(q.id, table.concat(parts, ", "), chase, convo))
	end
	config = after(config, "Config.Missions = {\n", table.concat(rows))
	local convos = {}
	local function convo(key: string)
		local lines = assert(LINES[key], "no lines for " .. key)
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
		convo(q.key .. "_offer")
		convo(q.key .. "_progress")
		if q.arrive then convo(q.arrive) end
		convo(q.key .. "_done")
	end
	config = after(config, "Config.Convos = {\n", table.concat(convos))
	return { Config = config, Places = places, Cast = cast }
end

----------------------------------------------------------------------------------------
-- THE CHECKS, on the modules given (a probe's): the rows as MissionService, the UI and mission_sim read them; every
-- place in the real world; the rewards and repeats as Rules pays them; the hour's income
----------------------------------------------------------------------------------------
local function verify(F: any, base: { [string]: string }?, new: { [string]: string }?): (string, number)
	local Config, Places, Cast, Rules, ChaseRules = F.Config, F.Places, F.Cast, F.Rules, F.ChaseRules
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
	-- nothing outside the blocks changed (the sources given: the old ones and the new ones)
	if base and new then
		for _, name in NAMES do
			need(strip(new[name]) == base[name], name .. ": taking this builder's blocks out does not give the old text back")
		end
		need(robbery(new.Config) == robbery(base.Config) and robbery(base.Config) ~= "", "Config: the bank session's ROBBERY PLACES block is not as it was (or is gone)")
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
	local mine = {}
	for _, q in QUESTS do
		if Config.Missions[q.id] then table.insert(mine, q) end
	end
	need(#mine >= 1, "none of this builder's quests is in Config.Missions")
	local kinds, cities = {}, {}
	for _, q in mine do
		local id, m = q.id, Config.Missions[q.id]
		cities[m.arc] = cities[m.arc] or { total = 0, count = 0 }
		cities[m.arc].total += m.reward
		cities[m.arc].count += 1
		need(inOrder[id] and inOrder[id] < inOrder.getaway, id .. ": not in Config.Order before GETAWAY")
		local g = Config.People[m.giver]
		need(g and Cast.People[m.giver] and Places.Spots[g.spot], id .. ": giver " .. tostring(m.giver))
		need(Config.Hello[m.giver] and Config.Convos[Config.Hello[m.giver]], id .. ": the giver's hello")
		need(type(m.icon) == "string" and string.sub(m.icon, 1, 2) == "m_" and type(m.title) == "string", id .. ": icon / title")
		need(m.iconAlt == nil or string.sub(m.iconAlt, 1, 2) == "m_", id .. ": iconAlt")
		local cap = if q.cross then REWARD.cross else REWARD.max
		need(m.reward >= REWARD.min and m.reward <= cap and m.reward <= 20000, id .. ": reward " .. tostring(m.reward))
		need(m.kind == q.kind and m.arc == q.arc, id .. ": kind / arc as planned")
		kinds[m.arc] = kinds[m.arc] or {}
		need(not kinds[m.arc][m.kind], id .. ": a second " .. m.kind .. " quest in " .. tostring(m.arc))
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
		need((m.kind == "deliver") == (m.convo.arrive ~= nil), id .. ": an arrive convo exactly when it is a delivery")
		-- the arc: the first open from the start, each after the one before
		local before = m.after and Config.Missions[m.after]
		need(m.after == nil or (before and before.arc == m.arc and inOrder[m.after] and inOrder[m.after] < inOrder[id]), id .. ": after " .. tostring(m.after))
		need(Rules.unlocked(id, {}) == (m.after == nil), id .. ": open from the start only without `after`")
		if m.after then
			need(Rules.unlocked(id, { [m.after] = 1 }), id .. ": opens once " .. m.after .. " is cleared")
			local nextGiver, nextId = Rules.nextAfter(m.after, { [m.after] = 1 })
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
			need(m.time ~= nil, id .. ": a course quest of this builder has a clock")
			if c then
				need(Rules.goal(id, Places) == #c.points, id .. ": goal")
				if m.kind == "rings" then need(c.frames and #c.frames == #c.points, id .. ": every gate has its own frame") end
				-- on a road: a road surface under every gate / token, the car's centre (2.5 up) inside its reach; a gate
				-- facing along the deck under it, level across
				local reachUp = if m.kind == "rings" then Rules.ringRadius(c) else Rules.pickupRadius(true)
				for i, p in c.points do
					local y, why = roadTop(p.X, p.Z)
					need(y ~= nil, ("%s: point %d at (%.0f, %.0f): %s"):format(id, i, p.X, p.Z, tostring(why)))
					if y then need(p.Y - (y + 2.5) < reachUp - 2 and p.Y > y + 2.5, ("%s: point %d is %.1f over the road"):format(id, i, p.Y - y)) end
					local fr = c.frames and c.frames[i]
					if fr then
						need(typeof(fr) == "CFrame" and (fr.Position - p).Magnitude < 0.01 and math.abs(fr.LookVector.Y) < 0.25, id .. ": frame " .. i)
						need(math.abs(fr.RightVector.Y) < 0.01, id .. ": frame " .. i .. " tilts across the road")
						local hit = cast(p.X, p.Z, p.Y, p.Y - 20, { map.Roads })
						if hit and hit.Instance.Name == "Deck" and hit.Instance.ClassName == "Part" then
							need(math.abs(fr.LookVector:Dot(hit.Instance.CFrame.LookVector)) >= 0.97,
								("%s: gate %d faces %.0f degrees off the deck under it"):format(id, i, math.deg(math.acos(math.clamp(math.abs(fr.LookVector:Dot(hit.Instance.CFrame.LookVector)), 0, 1)))))
						end
					end
				end
				if from then way = tour(from, c.points) end
			end
		elseif m.kind == "reach" then
			local z = Places.Zones[m.zone]
			need(z and typeof(z.cf) == "CFrame" and typeof(z.size) == "Vector3", id .. ": zone " .. tostring(m.zone))
			need(m.time ~= nil, id .. ": a reach quest of this builder has a clock")
			if z then
				local p = z.cf.Position
				local hit = cast(p.X, p.Z, p.Y + 60, p.Y - z.size.Y)
				local bottom = p.Y - z.size.Y / 2
				need(hit and hit.Instance:IsA("BasePart") and hit.Instance.Name == "Deck" and hit.Instance:IsDescendantOf(map.Roads),
					("%s: no road deck under its zone (%s)"):format(id, if hit then hit.Instance:GetFullName() else "nothing"))
				need(hit and math.abs(hit.Position.Y - bottom) <= 1.5, ("%s: the zone's bottom is %.1f, the surface %.1f"):format(id, bottom, if hit then hit.Position.Y else 0))
				need(math.abs(z.cf.LookVector.Y) < 0.15 and z.size.X >= 30 and z.size.Z >= 30, id .. ": the zone's frame / size")
				if from then way = flatDist(from, p) end
				info(("%s: its zone at (%.0f, %.1f, %.0f) on %s"):format(id, p.X, p.Y, p.Z, if hit then hit.Instance:GetFullName() else "?"))
			end
		elseif m.kind == "deliver" then
			-- a delivery ends at a person's spot
			local t = Config.People[m.target]
			local s = t and Places.Spots[t.spot]
			need(s and Cast.People[m.target] and m.zone == nil, id .. ": its target " .. tostring(m.target) .. " is no person with a spot")
			need(m.target ~= m.giver, id .. ": delivers to its own giver")
			need(Config.Convos[m.convo.arrive or ""] ~= nil, id .. ": no arrive lines")
			need((m.time ~= nil) == (q.clock == true), id .. ": a clock where planned")
			if s and from then way = flatDist(from, s.cf.Position) end
		elseif m.kind == "escape" then
			local ch = m.chase
			need(type(m.escape) == "number" and m.escape >= 60 and m.time == nil, id .. ": escape seconds")
			need(type(ch) == "table" and type(ch.from) == "number" and type(ch.to) == "number" and type(ch.every) == "number" and type(ch.grace) == "number"
				and ch.from >= 0 and ch.from <= ch.to and ch.to <= CHASE_TOP and ch.every > 0, id .. ": its chase row")
			if type(ch) == "table" then
				need(ChaseRules.stageAt(ch, 0) == ch.from and ChaseRules.stageAt(ch, m.escape) <= ch.to, id .. ": its chase stages")
				info(("%s (escape, %s): $%d, then $%d once per %d s; %d s counted, the police from stage %d to %d a stage every %d s (stage %d by the end), %d s of grace"):format(
					m.title, g and g.name or "?", first, again, Config.Repeat.cooldown, m.escape, ch.from, ch.to, ch.every, ChaseRules.stageAt(ch, m.escape), ch.grace))
			end
		else
			need(false, id .. ": kind " .. tostring(m.kind))
		end
		if way and m.time then
			local pace = way / m.time
			need(pace <= STOCK_TOP * 0.65, ("%s: %.0f studs (straight lines) in %d s needs %.0f studs/s, over 65 %% of a stock car's top speed"):format(id, way, m.time, pace))
			info(("%s (%s, %s): $%d, then $%d once per %d s; %.0f studs in straight lines, %d s = %.0f studs/s (%.0f %% of a stock car's %d)"):format(
				m.title, m.kind, g and g.name or "?", first, again, Config.Repeat.cooldown, way, m.time, pace, pace / STOCK_TOP * 100, STOCK_TOP))
		elseif m.kind ~= "escape" then
			info(("%s (%s, %s): $%d, then $%d once per %d s; %s no clock"):format(m.title, m.kind, g and g.name or "?", first, again, Config.Repeat.cooldown,
				if way then ("%.0f studs in a straight line,"):format(way) else ""))
		end
	end
	-- each city: four of four kinds, its total on the scale
	for arc, c in cities do
		local k = 0
		for _ in kinds[arc] or {} do k += 1 end
		if c.count == 4 then
			need(k == 4, arc .. ": four quests of " .. k .. " kinds")
			need(c.total >= REWARD.cityMin and c.total <= REWARD.cityMax, ("%s: its four pay $%d"):format(arc, c.total))
		end
		info(("arc %s: %d quests of %d kinds, $%d of first clears"):format(arc, c.count, k, c.total))
	end
	-- the arcs as a whole
	local done = {}
	for id, m in Config.Missions do
		if m.unlock ~= "arcs" then done[id] = 1 end
	end
	need(Rules.arcsDone(done), "every arc complete with every mission cleared")
	local arcs, newCity = {}, { neon = true, summit = true, jackpot = true, coral = true }
	local firsts, round, count = 0, 0, 0
	for _, a in Rules.arcs() do
		if newCity[a.id] then
			table.insert(arcs, a.id .. ": " .. table.concat(a.missions, " -> "))
			for _, id in a.missions do
				local r = Config.Missions[id].reward
				firsts += r
				round += Rules.payout(r, 1, id)
				count += 1
			end
		end
	end
	local perHour = math.floor(3600 / Config.Repeat.cooldown)
	table.insert(out, 1, ("%d checks, %d failed; the new cities' %d quests pay $%d in first clears; a repeat round of them $%d; repeating all of them as often as Config.Repeat allows (once per %d s each) = $%d an hour at most"):format(
		n, bad, count, firsts, round, Config.Repeat.cooldown, round * perHour))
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
-- ServerStorage.MXRemoved.Quests3, made by "apply" only ("dry" and "check" make nothing)
local function recordFolder(create: boolean): Instance?
	local SS = game:GetService("ServerStorage")
	local root = SS:FindFirstChild("MXRemoved")
	local r = root and root:FindFirstChild("Quests3")
	if not r and create then
		if not root then
			root = Instance.new("Folder")
			root.Name = "MXRemoved"
			root.Parent = SS
		end
		r = Instance.new("Folder")
		r.Name = "Quests3"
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
		table.insert(t, ("%s outside the MX QUESTS 3 blocks: %s"):format(name, if was == nil then "no fingerprint kept (never applied here)"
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
	assert(robbery(base.Config) == robbery(cur.Config), "taking the blocks out would change the ROBBERY PLACES block")
	C.waypoint("Before MX quests 3 (undo)")
	local sizes = {}
	for _, name in NAMES do
		if base[name] ~= cur[name] then SES:UpdateSourceAsync(M[name], function() return base[name] end) end
		table.insert(sizes, ("%s %d -> %d bytes"):format(name, #cur[name], #base[name]))
	end
	C.waypoint("MX quests 3 (undo)")
	local left = oldText(sources())
	local record = recordFolder(false)
	if record then record:Destroy() end
	return finish("quests 3 undo: " .. table.concat(sizes, ", ") .. " (blocks removed)\n" .. left)
end

-- dry / apply
local Base = probe(base)
for _, q in QUESTS do
	assert(PEOPLE[q.giver] or Base.Config.People[q.giver], q.id .. ": its giver " .. q.giver .. " is neither new nor in Config.People")
	assert(not q.target or PEOPLE[q.target] or Base.Config.People[q.target], q.id .. ": its target " .. tostring(q.target) .. " is neither new nor in Config.People")
	assert(Base.Config.Missions[q.id] == nil, q.id .. ": a quest of that id stands outside this builder's blocks")
	for _, key in { q.key .. "_offer", q.key .. "_progress", q.key .. "_done", q.arrive } do
		assert(Base.Config.Convos[key] == nil, key .. ": a convo of that key stands outside this builder's blocks")
	end
	if q.course then assert(Base.Places.Courses[q.course] == nil, q.course .. ": a course of that id stands outside this builder's blocks") end
	if q.zone then assert(Base.Places.Zones[q.zone] == nil, q.zone .. ": a zone of that id stands outside this builder's blocks") end
end
for id, row in PEOPLE do
	assert(Base.Config.People[id] == nil and Base.Cast.People[id] == nil, id .. ": a person of that id stands outside this builder's blocks")
	assert(Base.Places.Spots[row.spot] == nil and Base.Config.Convos[row.hello] == nil, id .. ": its spot or hello stands outside this builder's blocks")
end
assert(robbery(base.Config) ~= "", "Config has no ROBBERY PLACES block: the bank session's work is not as the contract says")
local P = plan(Base)
local quests = kept(P)
local head = { (if mode == "dry" then "DRY RUN (nothing written)" else "APPLY") .. ": " .. #quests .. " of " .. #QUESTS .. " quests" }
local unplaced = 0
for _, q in QUESTS do
	local why = P.problems[q.id]
	if not why and PEOPLE[q.giver] and not P.spots[q.giver] then why = "its giver " .. string.upper(q.giver) .. " has no place to stand" end
	if not why and q.target and PEOPLE[q.target] and not P.spots[q.target] then why = "its target " .. string.upper(q.target) .. " has no place to stand" end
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
local text, fails = verify(probe(new), base, new)
table.insert(head, text)
if mode == "dry" then
	for _, name in NAMES do table.insert(head, ("%s would go %d -> %d bytes"):format(name, #cur[name], #new[name])) end
	return finish(table.concat(head, "\n"))
end
if (unplaced > 0 or fails > 0) and opts.force ~= true then
	return finish("REFUSED, NOTHING WRITTEN (" .. unplaced .. " quests not placed, " .. fails .. " checks failed; opts.skip leaves a quest out, opts.force writes anyway)\n" .. table.concat(head, "\n"))
end
C.waypoint("Before MX quests 3 (apply)")
local record = recordFolder(true) :: Instance
for _, name in NAMES do
	SES:UpdateSourceAsync(M[name], function() return new[name] end)
	record:SetAttribute(name, sum(base[name]))
	table.insert(head, ("%s %d -> %d bytes"):format(name, #cur[name], #new[name]))
end
C.waypoint("MX quests 3 (apply)")
local back = sources()
for _, name in NAMES do
	assert(back[name] == new[name], name .. ": the script read back is not what was written")
end
table.insert(head, oldText(back))
return finish(table.concat(head, "\n"))
