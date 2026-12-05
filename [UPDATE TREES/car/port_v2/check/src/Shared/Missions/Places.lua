--!strict
-- Missions.Places (heist copy, WORLD agent; DESIGN.md "Contracts"). Where every mission thing is in the world.
-- Data only: nothing happens on require. Everyone else reads it at runtime; WORLD's builder
-- (tools/build_world.lua) reads the spots too and puts each spot's props and rooms round them, so a spot moved here
-- moves its dressing on the next build.
--
-- Spots: cf.Position = the floor point under the person's FEET (Y = the floor's top), cf.LookVector = where they look
--   by default (toward the player's usual approach). district = the map district; inside = a room / garage / roof
--   the player walks or drives into (DESIGN.md table).
-- Courses: start = where it begins (its marker; LookVector = the way to go first). points = token / ring centres in
--   the intended order, placed on the line the CAR'S CENTRE travels (a car rides ~2.5 over a deck; tokens sit 3 over
--   decks, mid-air ones on the hop's arc). rings: ringRadius = inner radius, each ring faces the next point.
--   finish = a box reached after the points. approach = where a course's ping goes first, the place to get up to
--   before the course when the first point can't be reached from the ground (SKYLINE: on the tower you drive up);
--   the client moves the ping on to the first point once the player is up there (MissionController).
-- Zones: reach boxes (cf = centre, size = full size).
-- v2 2026-11-06: courses built (tools/world_data.lua); points sit on the built pads / the flight line between them.
-- v3 2026-11-06: spot_boss (THE BOSS at his podium on the Sky Deck's east edge, Uptown's towers behind him) and
--   zone_home (the Home lot, GETAWAY's finish).
-- v4 2026-11-06 (the user, after visiting each person: "margo put outside, marv put outside, Rose put outside - the garage
--   literally makes you go to the garage when you go into it"; SAL and THEO stay inside, KENJI where he is): ROSA, MARV
--   and MARGO stand outside their buildings now (inside = false), on flat open ground by the front, facing where players
--   come from; their shop rooms stay as they are (furnished, nobody behind the counter).
-- v5 2026-11-06 (the user: "for the platform after the scientist up is way too hard -> the rings too if you fall off it
--   should teleport you back too"): checkpoint pads (Rules.Fall, MissionService) on the sky runs: Courses[id].pads
--   (course_skyline, course_cloudring) and Climbs (climb_nova, the climb up to NOVA during meetnova). The climb to N is
--   a ramp onto the first of ten 88 x 44 decks 13.6 up each, SKYLINE eleven 88 x 44 pieces 13.0 up each (S1 120
--   across), both made so a stock car makes every hop three ways with 3+ studs to spare under FlyFloor
--   (tools/world_reach.lua). The cloud rings are radius 20, 86-99 apart, 170-200 up (FLY never runs out on that
--   mission) and dive to 75 at the end.
--   tools/world_data.lua builds the decks from these pads, so a pad moved here moves its deck on the next build.
-- v6 2026-11-06 (the user: "for the 2nd guy you talk to make him outside", "put the guy at the pier outside too"): SAL and
--   THEO stand outside too (inside = false), like ROSA, MARV and MARGO in v4; their rooms stay as they are.
-- v7 2026-11-06 (the user: "Yes, ease them" for FIRST FLIGHT, HARBOUR HOPS and CRUSHER; then "for the falling fading
--   thing we did make sure quests in air that have it like that"): checkpoint pads on those three courses
--   (Courses[id].pads; their tokens are any order, Rules.Fall.AnyOrder), every pad a deck a stock car hops to three ways
--   with 3+ studs to spare under FlyFloor (tools/world_reach.lua), each turn on a pad 60-110 deg so a run-up across it
--   stays short and the landing runs along it. FIRST FLIGHT: the ramp onto P1, then a zigzag of four 60 x 28 decks 6 up
--   each. HARBOUR HOPS: five 88 x 44 decks in a hexagon round the lighthouse, 8.2 up each, onto IRIS's deck (now 60 x 44,
--   reaching 20 further east). CRUSHER: up W3's wall, a steel step S in line with the gantry, the catwalk, a step E3 by the
--   container stack, the west strips of W2 / W1 across the roof gap, a deck on the north tank T3; no token needs the
--   yard floor. `ground` = the map surface a run starts from, `roof` = a map surface that is a real pad, `style` /
--   `thick` = how world_data builds the deck. Climbs climb_boss (meetboss: tower I's east face, then SKYLINE's pads) and
--   climb_iris (delivery: the shore by the jetty, the jetty, HARBOUR HOPS' H1 .. H5, IRIS's deck) give those air quests
--   the fall fade too.
-- v8 2026-11-06 (the races port: "BIG RAY's workbench blocks the Industrial yard loop's way in"): spot_yard moved from
--   (-440, -900), in the middle of the lane from the yard's west gate into the loop, to (-488, -936): 20 off the lane's
--   edge, 7 inside the west barrier; his workbench follows him (world_data: 6 behind him, turned his way).
-- v9 2026-11-06, MAIN ONLY (the user, working in the live game now: "make the ping for the climbing building be on that
--   building you have to climb first then ping the first platform since its a little confusing"): course_skyline's
--   approach moved from the plaza at the foot of tower I's east wall, (404, 0.8, 200), onto the tower: the top of that
--   wall, (324, 144.31, 200); once the player is up there or on the roof, the ping moves on to S1's token.

local V3 = Vector3.new

-- a feet-level CFrame at (x, y, z) looking level toward (tx, tz)
local function at(x: number, y: number, z: number, tx: number, tz: number): CFrame
	return CFrame.lookAt(V3(x, y, z), V3(tx, y, tz))
end

local function box(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

-- A checkpoint pad (Rules.Fall): cf = the top's centre (Y = the top) looking along the way on (bearing in degrees:
-- 0 = -Z, 90 = +X), size = (w across, 0, l along) = the top's full size in cf's frame. The centre is a clear car spot
-- (the spawn guard's footprint, open to the sky, 10+ from every person). Extra keys MissionService doesn't read:
-- id (the built deck's name), ground / roof (a map surface, nothing built), builtBy (another group builds it),
-- after (rings passed before the pad, a ring course's own order).
local function pad(id: string, x: number, y: number, z: number, bearing: number, w: number, l: number, extra: any?): any
	local p = V3(x, y, z)
	local r = math.rad(bearing)
	local t = extra or {}
	t.id = id
	t.cf = CFrame.lookAt(p, p + V3(math.sin(r), 0, -math.cos(r)))
	t.size = V3(w, 0, l)
	return t
end

local P = {
	Spots = {
		-- ROSA: OUTSIDE the TuningShop on its apron (asphalt, top 0.36), 12 out from the front wall (x -232) and 18 north of
		-- the drive-in bay (z 518 .. 552), facing the South road and the Home lot (east) where players come from; her tool
		-- chest stands against the wall behind her. Never inside: a car in the bay is on the GarageZone pad (x -260 .. -236,
		-- z 523 .. 547) and the garage opens. The pad's nearest point is 28 from her, more than the car talk range (24), so
		-- no car close enough to talk to her can be on it.
		spot_tuning = { cf = at(-220, 0.36, 500, -170, 515), district = "Upgrade", inside = false },
		-- THEO (v6: outside): on the pier head (top 6.0) in front of the PierCafe's west face, 12 out from it and 11
		-- south of its door, facing down the pier toward the deck where players come from (the big wheel's legs 36 off,
		-- nothing within 4); the cafe's room stays furnished, nobody behind its counter
		spot_piercafe = { cf = at(600, 6.0, 2726, 590, 2690), district = "Coast", inside = false },
		-- MARV: OUTSIDE the FishMarket on the promenade (top 0.35), at the east end of its quay front (6.6 out from the
		-- glass, x 2925 = the market's east end), facing south-east, where players come round the corner from the coast road
		-- (over its barrier: the harbour has no road in); his fish crates beside him, the counter stays in the room
		spot_fishmarket = { cf = at(2926, 0.35, 2223, 2950, 2203), district = "Coast", inside = false },
		-- IRIS: on the new landing deck at the Lighthouse gallery (the deck reaches -Z from the tower, toward the jetty)
		spot_lighthouse = { cf = at(2990, 49.7, 2561, 2990, 2530), district = "Coast", inside = false },
		-- DEX: at the club door on the Alley side of the middle club, facing into the alley
		spot_alley = { cf = at(295.5, 0.4, -229, 280, -229), district = "Downtown", inside = false },
		-- KENJI: valet stand on the ParkingGarage top deck, facing the top of the ramp (cars come up at x 168)
		spot_parking = { cf = at(198, 28.4, -190, 168, -160), district = "Downtown", inside = false }, -- (an open deck: the user, "hes outside though")
		-- MARGO: OUTSIDE the Showroom on the Venue plaza (top 0.30), 4 in from its south edge, 21 in front of the showroom's
		-- door (x -40, z -722; the grass strip between dips 1.5 into a ditch at the plaza's edge, so not there), facing the
		-- plaza and the Venue road (north-east); her desk stays in the room
		spot_showroom = { cf = at(-46, 0.3, -701, -20, -670), district = "Venue", inside = false },
		-- SAL (v6: outside): on the grass in front of the CornerShop (flat at -0.19 from its front wall out to z 1527.5,
		-- then a shallow ditch to Maple's edge at z 1532), 3.5 out from the front, 10 east of the door and 10 from the
		-- shop's east corner, facing the junction where Maple meets the Beach road (players come down the Beach road or
		-- along Maple); the shop's room stays furnished, nobody behind its counter
		spot_cornershop = { cf = at(-196, -0.19, 1526.5, -175, 1552), district = "Suburbs", inside = false },
		-- JUNO: inside the Park gazebo (floor 1.0) by her easel, facing the street on its -Z side (z -110)
		spot_park = { cf = at(36.5, 1.0, -74, 36.5, -110), district = "Downtown", inside = false },
		-- BIG RAY (v8: out of the lane): in the Industrial yard by its west gate's barrier (x -503), 20 off the lane that
		-- runs from that gate into the yard loop (z -916 .. -884, x -503 .. -406: the plain game's way into the loop and
		-- the races' CityIndustry route), facing the lane where players come in, his work station 6 behind him
		-- (world_data); under the west end of CRUSHER's steel step S (28 up)
		spot_yard = { cf = at(-488, 0.36, -936, -470, -900), district = "Industrial", inside = false },
		-- VIX: on the StuntPark plaza, facing the Park road (x 900) where players come in
		spot_stuntpark = { cf = at(1000, 0.2, 520, 900, 520), district = "StuntPark", inside = false },
		-- HANK: on a small lookout deck at the ravine's south rim, 30 west of the jump road, facing the road
		spot_ravine = { cf = at(-1102, 0.6, 86, -1060, 86), district = "Forest", inside = false },
		-- MS. VALE: on the tallest Uptown tower's roof (K, roof 244.3, 46 x 39), beside the new helipad
		spot_penthouse = { cf = at(1289, 244.26, -493, 1272, -479), district = "Uptown", inside = false },
		-- SKYE: on the SKY DECK (top y 300, 90 x 70 at (585, -238)) at her host booth on its -Z side, facing the deck
		spot_skydeck = { cf = at(585, 300, -265, 585, -238), district = "Downtown", inside = false },
		-- THE BOSS: on the SKY DECK too, 4 studs in from its east (+X) edge behind his podium (2.5 in front of him),
		-- facing the deck and the skyline course's landing (since v5 cars come in from S11 over the deck's west edge
		-- heading east, the line from S11's centre passing ~22 north of him); 57 from SKYE. The talk camera looks past
		-- him to the east: Uptown's towers (K x3, H) behind him.
		spot_boss = { cf = at(626, 300, -225, 585, -215), district = "Downtown", inside = false },
		-- NOVA: on the cloud-ring platform high over the StuntPark (top y 150), +X side, facing where the access
		-- pads bring players in (-X) and the course (-Z)
		spot_cloudring = { cf = at(1268, 150, 575, 1230, 545), district = "StuntPark", inside = false },
	},

	Courses = {
		-- FIRST FLIGHT (beginner, south of the Home lot, corridor x -70 .. +30, clear of the Apartments' corner (-11, 681) and
		-- the pines at x <= -66): from the field (Start) up a 12 deg ramp onto P1 (7), then a zigzag of 60 x 28 decks 6 up
		-- each (13 / 19 / 25), each turned 60 deg from the last (the way on across its short side, the landing along its
		-- long side), gaps 22. Tokens: the ramp, each deck's middle, and each hop's arc (mid-gap, 10 over the deck ahead:
		-- all three ways pass within 7 of them)
		course_firstflight = {
			kind = "tokens",
			start = at(-38, -0.19, 630, -38, 680),
			points = {
				V3(-38, 6.2, 668), -- up the ramp
				V3(-38, 10, 700), -- P1
				V3(-24.4, 23, 723.6), -- the hop to P2
				V3(-4.9, 16, 757.3), -- P2
				V3(-17.4, 29, 779), -- the hop to P3
				V3(-36.9, 22, 812.7), -- P3
				V3(-24.4, 35, 834.4), -- the hop to P4
				V3(-4.9, 28, 868.1), -- P4
			},
			-- Start = the field at the ramp's foot (ground: it never arms the run); P1's back edge (z 686) is the ramp's top
			pads = {
				pad("Start", -38, -0.19, 630, 180, 24, 20, { ground = true }),
				pad("P1", -38, 7, 700, 180, 60, 28),
				pad("P2", -4.9, 13, 757.3, 210, 60, 28),
				pad("P3", -36.9, 19, 812.7, 150, 60, 28),
				pad("P4", -4.9, 25, 868.1, 210, 60, 28),
			},
		},
		-- SKYLINE: from Downtown I's roof (its east wing, top 144.31) up eleven floating pieces (13.0 up each, gaps 45-60)
		-- to the Sky Deck (300): a hexagonal spiral (each piece 60 deg round from the last; S1..S6 under S7..S11, 77.8
		-- apart). One token over each piece, set ~15 in toward the inside of its turn (a car cutting the corner passes
		-- it too, the furthest pass 6-9 from it)
		course_skyline = {
			kind = "tokens",
			start = at(308, 144.31, 230, 399.65, 98.42),
			points = {
				V3(384.65, 160.46, 91.92), -- S1
				V3(327.28, 173.42, 7.79), -- S2
				V3(350.43, 186.38, -74.34), -- S3
				V3(442.07, 199.33, -106.67), -- S4
				V3(522.07, 212.29, -39.34), -- S5
				V3(499.48, 225.25, 71.78), -- S6
				V3(395.89, 238.21, 107.1), -- S7
				V3(316.11, 251.17, 39.99), -- S8
				V3(335.26, 264.12, -59.13), -- S9
				V3(426.9, 277.08, -104.97), -- S10
				V3(476.05, 290.04, -195.09), -- S11
			},
			finish = { cf = box(585, 306, -238), size = V3(90, 12, 70) },
			-- (v9) the quest's first ping, ON tower I: the top of its east wall (the face that is all east wing: a run at
			-- z 200, clear of the street lamp at z 211 .. 219, rides it up onto the start roof), 4 in from the roof's east
			-- edge; once the player is up there or on the roof the ping moves on to the first platform's token, S1
			-- (MissionController). v7 .. v8: the plaza at the wall's foot, (404, 0.8, 200), where climb_boss's Plaza pad is
			approach = V3(324, 144.31, 200),
			-- I's east wing (x 288 .. 328.25, z 182.25 .. 249.25; its west wing is across a 13-wide gap), the pieces, the deck
			pads = {
				pad("Roof", 308.125, 144.31, 215.75, 0, 40.25, 67, { roof = true }),
				pad("S1", 399.647, 157.458, 98.42, 316, 120, 44),
				pad("S2", 316.281, 170.417, 19.285, 16, 88, 44),
				pad("S3", 347.428, 183.375, -89.338, 76, 88, 44),
				pad("S4", 457.072, 196.333, -116.675, 136, 88, 44),
				pad("S5", 537.069, 209.292, -33.835, 196, 88, 44),
				pad("S6", 502.482, 222.25, 86.785, 256, 88, 44),
				pad("S7", 380.886, 235.208, 117.103, 316, 88, 44),
				pad("S8", 301.112, 248.167, 34.495, 16, 88, 44),
				pad("S9", 332.259, 261.125, -74.128, 76, 88, 44),
				pad("S10", 441.903, 274.083, -101.465, 16, 88, 44),
				pad("S11", 473.05, 287.042, -210.088, 76, 88, 44),
				pad("Deck", 585, 300, -238, 90, 70, 90, { builtBy = "struct_skydeck" }),
			},
		},
		-- HARBOUR: from the jetty (top 0.7) five 88 x 44 decks over the water in a hexagon round the lighthouse (radius 96
		-- from the tower, anticlockwise from the jetty's west side: west-north-west, west-south-west, south, east-south-east,
		-- east-north-east), 8.2 up each (8.9 .. 41.5), gaps 29-35, never over the jetty (x 2978 .. 3002, z 2323 .. 2583),
		-- then up onto IRIS's deck (49.7, 60 x 44 since v7) from the east. H5 is 28 across its way on (a short run-up: the
		-- deck is only 60 along the landing). A car in the sea is a fall (Rules.Fall water). Tokens: each deck's middle,
		-- each hop's arc (mid-gap, 10 over the deck ahead), the lighthouse deck
		course_harbour = {
			kind = "tokens",
			start = at(2990, 0.7, 2470, 2907, 2525),
			points = {
				V3(2906.9, 11.9, 2525), -- H1
				V3(2906.9, 27, 2562), -- the hop to H2
				V3(2906.9, 20, 2621), -- H2
				V3(2938.9, 35.2, 2639.5), -- the hop to H3
				V3(2990, 28.2, 2669), -- H3
				V3(3022, 43.4, 2650.5), -- the hop to H4
				V3(3073.1, 36.4, 2621), -- H4
				V3(3073.1, 51.5, 2584.7), -- the hop to H5
				V3(3073.1, 44.5, 2525), -- H5
				V3(3000, 52.7, 2541), -- the lighthouse deck
			},
			-- the jetty north of the deck (ground), the decks, IRIS's deck (struct_lighthouse builds it)
			pads = {
				pad("Jetty", 2990, 0.7, 2480, 180, 24, 80, { ground = true }),
				pad("H1", 2906.9, 8.867, 2525, 180, 88, 44),
				pad("H2", 2906.9, 17.033, 2621, 120, 88, 44),
				pad("H3", 2990, 25.2, 2669, 60, 88, 44),
				pad("H4", 3073.1, 33.367, 2621, 0, 88, 44),
				pad("H5", 3073.1, 41.533, 2525, 255.4, 88, 28),
				pad("Deck", 3000, 49.7, 2544, 0, 60, 44, { builtBy = "struct_lighthouse" }),
			},
		},
		-- CLOUD RING: from NOVA's platform N (150) north up the Loop's east side (rings 170 / 184 / 194), west past the
		-- Loop's north end (198 / 200 / 200), then round its west side and down in a dive (192 / 170 / 125 / 75). Rings 86-99
		-- apart, turns of 3-46 deg, never over the Loop (top 128): east of it (x 1225+), north of it (z <= 215) or west of
		-- it (x <= 985). All under the FLY ceiling over the checkpoints (150 + 60 + ride height); FLY never runs out on this
		-- mission (fullJets). F1 / F2: checkpoint decks under the line after rings 3 and 6 (they count once stood on).
		course_cloudring = {
			kind = "rings",
			start = at(1255, 150, 560, 1250, 470),
			ringRadius = 20,
			points = {
				V3(1250, 170, 470), V3(1250, 184, 385), V3(1245, 194, 300),
				V3(1225, 198, 215), V3(1150, 200, 170), V3(1065, 200, 150),
				V3(985, 192, 185), V3(950, 170, 265), V3(945, 125, 350), V3(975, 75, 430),
			},
			pads = {
				pad("N", 1233, 150, 560, 0, 88, 56, { after = 0 }),
				pad("F1", 1260, 150, 265, 320, 48, 48, { after = 3 }),
				pad("F2", 995, 150, 150, 198, 48, 48, { after = 6 }),
			},
		},
		-- YARD (CRUSHER, v7: pad to pad, nothing needs the yard floor): from the floor by W3 up W3's west wall (RideWall:
		-- driven, or FLY) onto its roof (23.2), WNW to the steel step S (30, 80 x 36, in line south of the gantry, 29 south
		-- of BIG RAY's spot), onto the catwalk's south end (46.5) and along it, sideways down to the steel step E3 (35) beside
		-- the 3-high container stack (x -437, z -756), onto W2's west strip (x -391 .. -371: clear of the roof kickers), across
		-- the roof gap to W1's west strip, west onto a steel deck on the north tank T3 (23.4, resting 0.1 into the tank's
		-- top). Every turn on a pad 60-110 deg. Tokens: each pad's middle and both catwalk ends (the containers token sits on
		-- E3, the step beside the stack: over the stack it touched E3's deck)
		course_yard = {
			kind = "tokens",
			start = at(-414, 0.4, -980, -390, -980),
			points = {
				V3(-371, 26.2, -980), -- warehouse 3 roof
				V3(-453, 33, -947), -- the step south of the gantry
				V3(-453, 49.5, -860), -- catwalk, south end
				V3(-453, 49.5, -740), -- catwalk, north end
				V3(-413, 38, -756), -- E3, the step beside the container stack
				V3(-381, 26.2, -700), -- warehouse 2 roof
				V3(-381, 26.2, -560), -- warehouse 1 roof (over the roof gap)
				V3(-440, 26.4, -580), -- north tank
			},
			-- Start = the yard floor west of W3 (ground); W3 / W2 / W1 = roof footprints clear of the kickers and chimneys
			pads = {
				pad("Start", -414, 0.4, -980, 90, 18, 20, { ground = true }),
				pad("W3", -371, 23.2, -980, 270, 40, 40, { roof = true }),
				pad("S", -453, 30, -947, 180, 80, 36, { style = "steel", thick = 2 }),
				pad("Catwalk", -453, 46.5, -800, 180, 20, 164, { style = "steel", thick = 1 }),
				pad("E3", -413, 35, -756, 150, 36, 36, { style = "steel", thick = 2 }),
				pad("W2", -381, 23.2, -700, 180, 20, 92, { roof = true }),
				pad("W1", -381, 23.2, -560, 270, 92, 20, { roof = true }),
				pad("T3", -440, 23.4, -580, 270, 44, 50, { style = "steel", thick = 1.5 }),
			},
		},
	},

	-- Climbs: checkpoint pads for a stretch of sky that isn't a course (Rules.Fall: armed while one of `missions` is
	-- active; the first pad is the ground the climb starts from and never counts)
	Climbs = {
		-- THE CLIMB UP TO NOVA (meetnova): from the ground south-east of the StuntPark plaza up a ramp onto P1 (13.8), then
		-- nine more floating decks (88 x 44, 13.6 up each, gaps 48) to her platform N (150): a hexagonal spiral, P1..P6
		-- under P7..P10 and N (81.7 apart, so nothing over a deck within the spawn guard's 70 or the FLY ceiling)
		climb_nova = {
			missions = { "meetnova" },
			pads = {
				pad("Start", 1350, -0.19, 757.5, 270, 40, 40, { ground = true }), -- (the ground by the ramp's foot)
				pad("P1", 1233, 13.818, 757.5, 270, 88, 44),
				pad("P2", 1119, 27.436, 757.5, 330, 88, 44),
				pad("P3", 1062, 41.055, 658.7, 30, 88, 44),
				pad("P4", 1119, 54.673, 560, 90, 88, 44),
				pad("P5", 1233, 68.291, 560, 150, 88, 44),
				pad("P6", 1290, 81.909, 658.7, 210, 88, 44),
				pad("P7", 1233, 95.527, 757.5, 270, 88, 44),
				pad("P8", 1119, 109.145, 757.5, 330, 88, 44),
				pad("P9", 1062, 122.764, 658.7, 30, 88, 44),
				pad("P10", 1119, 136.382, 560, 90, 88, 44),
				pad("N", 1233, 150, 560, 0, 88, 56, { builtBy = "course_cloudring" }),
			},
		},
	},

	Zones = {
		-- IRIS's deck (struct_lighthouse; 60 x 44 since v7, x 2970 .. 3030)
		zone_lighthouse = { cf = box(3000, 55.7, 2544), size = V3(60, 12, 44) },
		zone_penthouse = { cf = box(1272.5, 250.5, -479), size = V3(46, 12, 39) },
		zone_skydeck = { cf = box(585, 306, -238), size = V3(90, 12, 70) },
		zone_overlook = { cf = box(-1020, 106, 640), size = V3(26, 12, 26) },
		-- the Home lot (Map.Home.HomeLot.LotSurface: X -142 .. -20, Z 445 .. 595, top 0.36), 12 tall
		zone_home = { cf = box(-81, 6.36, 520), size = V3(122, 12, 150) },
	},
}

-- Climbs that reuse a course's pads (v7; a climb's first pad is the ground it starts from and never counts):
-- THE BOSS (meetboss): the plaza at the foot of tower I's east wall (the face that is all east wing: a run at z 200 clear
-- of the street lamp at z 211 .. 219 rides it up onto the start roof), then SKYLINE's pads, roof to Sky Deck
do
	local boss = { pad("Plaza", 404, 0.8, 200, 270, 30, 30, { ground = true }) }
	for _, p in P.Courses.course_skyline.pads do
		table.insert(boss, p)
	end
	P.Climbs.climb_boss = { missions = { "meetboss" }, pads = boss }
end
-- ROADBLOCKS (delivery, to IRIS): the shore north of the jetty (sand, -0.2; the jetty stands 3.9 over the low beach at
-- its root, so a car hops onto it), the jetty's last 90 north of IRIS's deck as a real pad (standing on it arms the
-- climb: a car in the sea goes back onto it, 52 short of the deck, where the straight climb up to her starts), then
-- HARBOUR HOPS' decks H1 .. H5 (the easier way up: a fall from one goes back to the furthest stood on, not the jetty;
-- coordinator, round 6, after WORLD's note), then IRIS's deck (HARBOUR HOPS' Deck entry)
do
	local hops, deck = {}, nil
	for _, p in P.Courses.course_harbour.pads do
		if p.id == "Deck" then
			deck = p
		elseif not p.ground then
			table.insert(hops, p)
		end
	end
	local pads = {
		pad("Shore", 2990, -0.2, 2272, 180, 24, 20, { ground = true }),
		pad("Jetty", 2990, 0.7, 2470, 180, 24, 90, { roof = true }),
	}
	for _, p in hops do
		local q = table.clone(p)
		q.builtBy = "course_harbour" -- (the course builds the deck: world_data builds no second one for the climb)
		table.insert(pads, q)
	end
	table.insert(pads, deck)
	P.Climbs.climb_iris = { missions = { "delivery" }, pads = pads }
end

return P
