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
--   decks, mid-air ones on the hop's arc). rings: ringRadius = inner radius, each ring faces the next point (v18: or
--   `frames[i]`, its own frame, when the course lists them; `worldRings` = the rings stand in the world: nothing is drawn).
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
-- v10 2026-11-07, MAIN ONLY (the user: "makes the platform jumps easier. -> the initial jumps were good, but the ones after
--   are too hard / confusing"; FIRST FLIGHT's hops are the initial ones and stay as they are): the climb to NOVA and
--   SKYLINE rebuilt in FIRST FLIGHT's pattern instead of the stacked hexagonal spirals (13.0-13.6 up and 45-60 across a
--   hop, P7 .. N / S7 .. S11 right over the decks below, NOVA straight above P5): 64 x 36 decks (FIRST FLIGHT's 60 x 28),
--   22 apart edge to edge (was 45-60), 7.6 / 7.8 up each (was 13.6 / 13.0; FIRST FLIGHT 6), every deck turned 60 deg from
--   the one before so the landing runs along its long side (FIRST FLIGHT's rule), never one deck over another (53+ apart
--   in plan). The climb: a ramp onto P1 right under NOVA's platform (south of it), P1 .. P18 down the east side, along the
--   south, up the west side and in onto N from the west. SKYLINE: off tower I's roof flat onto S1 (south-east of the roof),
--   then S2 .. S20 back and forth over the streets east of the tower (east, north, back west, north, east) onto the Sky Deck
--   from the south-west, one token over each deck (20 + the deck). Every hop passes tools/world_reach's A / B / C (A 6.0+,
--   C 5.9+, B 4.1+ except SKYLINE's roof -> S1 -> S2 2.6 and S20 -> the deck 3.5); FLY needed about half of before (A
--   1.2 s a hop, was 2.5). And MARV faces the water (user: "make marv face toward the water"): his spot looks out over
--   the harbour (+Z) instead of south-east up the promenade.
-- v11 2026-11-07, MAIN ONLY (climbs agent; the user, play-testing: "For the row of jumps for the area by the loops and its
--   higher than the first jumps but lower than the highest end jumps, Make it so that you add some wall rides going up, or
--   ramps in air that are flat and you can drive up so theres less low platform jumps. Make it so you can climb on side of
--   platforms", and "for the platforms on the bulding can you chose a building that has flat sides so you know easily you
--   can climb on its walls up / like visually you know"):
--   * THE CLIMB UP TO NOVA: 18 hops -> 3. A pad's `via` says how it is reached (tools/world_data.lua builds it): the
--     ground ramp onto P1 (a block standing on the grass), a SKY RAMP (a straight 12 deg slab, 28 wide) up to the runway
--     P2, a WALL RIDE up tower T1's flat north face (46 tall), three hops (H1 .. H3), a sky ramp up to the runway P3, a wall
--     ride up NOVA's platform N (its south face, 30 tall; N is 31 thick since v11). The two legs run side by side south of
--     N: down (south) to T1, the hops across, back up (north) into N's south face, landing ~46 from NOVA.
--   * SKYLINE starts on Uptown K (the tower at (816, -490)): its east end is ONE plain concrete wall (45 wide, 233 tall,
--     nothing on it), driven up from Grand Avenue onto the top cap (240.09); then eight 64 x 36 decks 7 up each (S1 4 up)
--     west and south-west onto the Sky Deck from the west (landing ~45 from SKYE and THE BOSS). 21 hops -> 9; one token
--     over each deck (8 + the deck = 9). Its ping (approach) is the top of that wall; THE BOSS's climb starts on the street
--     in front of it.
--   * Every deck of both (and the Sky Deck, N) is 13 thick (P1 16, the towers to their runways), its sides wall-rideable
--     like a building's (world_data deck o.ride: tag RideWall + RideFaces): a car that comes up short of a deck, or drives
--     into a block's side, climbs onto it. (13: a deck's bottom stays 4+ below the deck before it, AChassis/WallRide's
--     BaseTolerance, so no wall ride is laid across a gap.)
--   Every hop passes tools/world_reach's A / B / C with the decks 13 thick: NOVA A 6.1+, B 3.3+, C 6.1+; SKYLINE A 6.0+,
--   B 4.7+, C 6.0+.
-- v12 2026-11-07, MAIN ONLY (climbs agent; the user: "can you swap the position of this parkour and the ramps on other side
--   of street. I dont like how the loop leads to this parkour you may need to adjust the parkour so it doesnt go over the
--   middle street -> also may need to move the guy and cones too"): THE CLIMB UP TO NOVA, NOVA's platform N (NOVA on it)
--   and CLOUD RINGS (its rings and F1 / F2) moved together by one step, (-463, 0, +40), from the StuntPark's east side (the
--   Loop's exit lane ran into the climb's ground ramp) to its west side, west of the Park road (x 882 .. 918, the middle
--   street): every climb piece x 669 .. 856, every ring (radius 20) and deck x 462 .. 831. Every hop, ramp, wall ride and
--   ring the same, so nothing got easier or harder. VIX (who sends players up to NOVA) and her three cones moved to the
--   climb's foot. The StuntPark's mega jump went the other way: build/map/stunts.lua (east, between the Loop and the half
--   pipe).
-- v14 2026-11-07, MAIN ONLY (arcs agent; the user, asked "Should Theo, Marv, Iris and Ms. Vale get quests of their own?":
--   "Yes, give them quests"): HARBOUR HOPS' five decks 13 thick with wall-rideable sides (v11's platforms; tops unchanged)
--   for MARV's FRESH CATCH, which arms climb_iris (missions; and its `people` IRIS, while her PIER LIGHT can start);
--   zone_megajump (MS. VALE's OPENING NIGHT: through the Sky Park's big ring over the mega jump).
-- v15 2026-11-07, MAIN ONLY (arcs agent; the user: "move dex so hes not in an allyway"): DEX (spot_alley, the id kept) from
--   the middle club's alley door to its front door on the street face: the sidewalk of Road_D1_D2, facing the street;
--   world_data moves his club door and velvet rope with him.
-- v16 2026-11-07, MAIN ONLY (arcs agent; the user: "For the final quest make the ping on the start of the parkour first the
--   building not the floating patform", "Yes, SKYE too"): climb_boss `pingVia` (a ping on THE BOSS or SKYE: the top of K's
--   east wall first, then S1 from the roof, then them).
-- v17 2026-11-07, MAIN ONLY (arcs agent; the user: "make the con guy vix and his cones face the other way ."): VIX
--   (spot_stuntpark) stands where she stood but faces west (-X), toward the climb's ground ramp (was east, toward the Park
--   road); world_data's three cones stand 4 in front of the spot's look and turn with it: now on her west side, facing west.
-- v18 2026-11-07, MAIN ONLY (climbs agent; the user: "you made the opening night still 1 ring i said make it like go through
--   10 rins"): course_skypark, MS. VALE's OPENING NIGHT through the Sky Park's own 10 air rings (any order, each once), with
--   `frames` (each ring's own frame: the park's rings face where they were built to face, not the next point) and
--   `worldRings` (they stand in the world: the quest draws none). zone_megajump is no quest's any more (kept: data only).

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
-- after (rings passed before the pad, a ring course's own order), thick (the deck's thickness, default 3), via (v11: how
-- the pad is reached from the one before, tools/world_data.lua builds it: "gramp" the ground ramp, "ramp" a sky ramp
-- from the pad before's front edge to this pad's back edge (both pads on one line, same bearing), "wall" a wall ride up
-- this pad's back face from the pad before, a runway that runs 1 stud into it; none = a hop).
local function pad(id: string, x: number, y: number, z: number, bearing: number, w: number, l: number, extra: any?): any
	local p = V3(x, y, z)
	local r = math.rad(bearing)
	local t = extra or {}
	t.id = id
	t.cf = CFrame.lookAt(p, p + V3(math.sin(r), 0, -math.cos(r)))
	t.size = V3(w, 0, l)
	return t
end

-- (v18) rings that stand in the world, { { name, centre, the way through it }, ... } -> a course's points and frames (each
-- ring's own frame: its centre, LookVector through it; Rules.ringFrameAt)
local function ringList(list: { any }): ({ Vector3 }, { CFrame })
	local pts, frames = {}, {}
	for i, r in list do
		pts[i] = r[2]
		frames[i] = CFrame.lookAt(r[2], r[2] + r[3])
	end
	return pts, frames
end

-- THE SKY PARK's 10 air rings (v18; build/map/skypark.lua's RINGS = Map.SkyPark.Rings.Ring01 .. Ring10: Models tagged
-- StuntRing, Radius 14, the pivot their centre with its LookVector through the ring), in the way OPENING NIGHT runs from MS.
-- VALE's roof (any order counts): Ring04 first (the east turn, the nearest: off her roof onto UptownAve3 and north into the
-- park's east end), west along the half pipes' axis (05 .. 09), round the west end (10), east along the jump line (01, 02),
-- the big ring over the mega jump last (03). That way is ~1,980 studs from her spot (Ring04 .. Ring03 ~1,270).
local SKY_PARK_POINTS, SKY_PARK_FRAMES = ringList({
	{ "Ring04", V3(1195, 34, -915), V3(0, 0, -1) }, -- the east turn (north through it)
	{ "Ring05", V3(1085, 42, -968), V3(-1, 0, 0) }, -- inside half pipe B, on its axis (west)
	{ "Ring06", V3(990, 42, -968), V3(-1, 0, 0) },
	{ "Ring07", V3(890, 38, -968), V3(-1, 0, 0) }, -- between the two half pipes
	{ "Ring08", V3(790, 42, -968), V3(-1, 0, 0) }, -- inside half pipe A
	{ "Ring09", V3(655, 42, -968), V3(-1, 0, 0) },
	{ "Ring10", V3(530, 34, -915), V3(0, 0, 1) }, -- the west turn (south)
	{ "Ring01", V3(656, 25, -861), V3(1, 0, 0) }, -- past the first kicker's lip (east)
	{ "Ring02", V3(816, 25, -861), V3(1, 0, 0) }, -- past the second kicker
	{ "Ring03", V3(1045, 31, -861), V3(1, 0, 0) }, -- the big ring over the mega jump's gap
})

local P = {
	Spots = {
-- MX SKYDIVE BEGIN (generated by [update 2 tree/map-expansion/66b_quests_skydive.lua)
		-- JETT: on a sidewalk (its top) in front of his parachute kiosk, facing the avenue; found in the place by 66b_quests_skydive.lua
		spot_cloud_chute = { cf = at(2033, 420.8, 4690, 2003, 4690), district = "CloudNine", inside = false },
-- MX SKYDIVE END
-- MX QUESTS 3 BEGIN (generated by [update 2 tree/map-expansion/67_quests_cities.lua)
		-- NIKO: on a sidewalk (its top), facing the street beside it; found in the place by 67_quests_cities.lua
		spot_neon_docks = { cf = at(-11196, 0.8, -1060, -11226, -1060), district = "NeonHarbor", inside = false },
		-- OPAL: on a sidewalk (its top), facing the street beside it; found in the place by 67_quests_cities.lua
		spot_neon_park = { cf = at(-13345, 0.8, -1950, -13375, -1950), district = "NeonHarbor", inside = false },
		-- BRAM: on a sidewalk (its top), facing the street beside it; found in the place by 67_quests_cities.lua
		spot_summit_west = { cf = at(15784, 0.8, 400, 15754, 400), district = "SummitCity", inside = false },
		-- ELKE: on a sidewalk (its top), facing the street beside it; found in the place by 67_quests_cities.lua
		spot_summit_east = { cf = at(18424, 0.8, -400, 18394, -400), district = "SummitCity", inside = false },
-- MX QUESTS 3 END
-- MX QUESTS 2 BEGIN (generated by [update 2 tree/map-expansion/66_quests_mx.lua)
		-- FINN: on a sidewalk (its top), facing the street beside it; found in the place by 66_quests_mx.lua
		spot_coral_ferry = { cf = at(7474, 0.8, 5330, 7444, 5330), district = "CoralKey", inside = false },
-- MX QUESTS 2 END
-- MX QUESTS BEGIN (backups/2026-11-21-getup-radio-admin/tools/mx_quests.py)
		-- JACKPOT CITY and CORAL KEY (2026-11-21): each on a sidewalk's middle line (top y 0.80), open to the sky, facing the
		-- road beside it; measured in the place at 18:0xZ. If the map session moves or rebuilds a city (Coral Key's move is
		-- planned), these four move with it: measure again.
		spot_jackpot_strip = { cf = at(433, 0.80, -5923, 403, -5923), district = "JackpotCity", inside = false },
		spot_jackpot_east = { cf = at(1021, 0.80, -5513, 1021, -5483), district = "JackpotCity", inside = false },
		spot_coral_north = { cf = at(7426, 0.80, 6208, 7456, 6208), district = "CoralKey", inside = false },
		spot_coral_east = { cf = at(7783, 0.80, 6083, 7783, 6053), district = "CoralKey", inside = false },
-- MX QUESTS END
-- CITY2 QUESTS BEGIN (generated by [update 2 tree/city2/65_quests.lua)
		-- PIPER: on the balloon field's paved strip, west of the first launch pad, facing the way in from the highway
		spot_balloonfield = { cf = at(4380, 16.36, 492, 4430, 470), district = "City2", inside = false },
		-- ARIA: on the Spire's plaza, west of the helix (its rail is 57 from the middle), facing the west boulevard
		spot_spire = { cf = at(10878, 32.36, -4544, 10838, -4544), district = "City2", inside = false },
		-- ZED: on the charge plaza's lot between its apron and the canopy's ramp, facing the highway
		spot_chargeplaza = { cf = at(4396, 16.36, 690, 4440, 650), district = "City2", inside = false },
-- CITY2 QUESTS END
		-- ROSA: OUTSIDE the TuningShop on its apron (asphalt, top 0.36), 12 out from the front wall (x -232) and 18 north of
		-- the drive-in bay (z 518 .. 552), facing the South road and the Home lot (east) where players come from; her tool
		-- chest stands against the wall behind her. Never inside: a car in the bay is on the GarageZone pad (x -260 .. -236,
		-- z 523 .. 547) and the garage opens. The pad's nearest point is 28 from her (25 with the shop's 2-stud margin): inside the
		-- car talk range since 2026-11-07 (36), so no talk from the pad is a rule (MissionService's talk check, NpcController).
		spot_tuning = { cf = at(-220, 0.36, 500, -170, 515), district = "Upgrade", inside = false },
		-- THEO (v6: outside): on the pier head (top 6.0) in front of the PierCafe's west face, 12 out from it and 11
		-- south of its door, facing down the pier toward the deck where players come from (the big wheel's legs 36 off,
		-- nothing within 4); the cafe's room stays furnished, nobody behind its counter
		spot_piercafe = { cf = at(600, 6.0, 2726, 590, 2690), district = "Coast", inside = false },
		-- MARV: OUTSIDE the FishMarket on the promenade (top 0.35), at the east end of its quay front (6.6 out from the
		-- glass, x 2925 = the market's east end), facing the water (v10, user: "make marv face toward the water"): out over
		-- the promenade to the harbour (+Z; the quay's edge ~100 off, the basin's boats and docks, the lighthouse beyond; was
		-- south-east, up the promenade); his fish crates beside him (world_data: at his left, a little behind), the counter
		-- stays in the room
		spot_fishmarket = { cf = at(2926, 0.35, 2223, 2926, 2330), district = "Coast", inside = false },
		-- IRIS: on the new landing deck at the Lighthouse gallery (the deck reaches -Z from the tower, toward the jetty)
		spot_lighthouse = { cf = at(2990, 49.7, 2561, 2990, 2530), district = "Coast", inside = false },
		-- DEX: at the middle club's front door on its street face (the glass at x 331.2 on Road_D1_D2), on the sidewalk (top
		-- 0.8), facing the street; a car coming down the road sees him (2026-11-07, user: "move dex so hes not in an
		-- allyway": until v15 he stood at the club's alley door, (295.5, 0.4, -229), facing into the alley; the id stays)
		spot_alley = { cf = at(335.4, 0.8, -229, 360, -229), district = "Downtown", inside = false },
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
		-- VIX: on the StuntPark plaza at the foot of NOVA's climb (v12; was (1000, 520), east of the Park road), 22 east of
		-- its ground ramp's lane (x 680 .. 704), facing west toward that lane (v17; v12 .. v16 faced the Park road, x 900);
		-- NOVA's platform is right above, 32 to the north (her line: "Look up! Nova's platform, right over the park!")
		spot_stuntpark = { cf = at(726, 0.2, 660, 692, 660), district = "StuntPark", inside = false },
		-- HANK: on a small lookout deck at the ravine's south rim, 30 west of the jump road, facing the road
		spot_ravine = { cf = at(-1102, 0.6, 86, -1060, 86), district = "Forest", inside = false },
		-- MS. VALE: on the tallest Uptown tower's roof (K, roof 244.3, 46 x 39), beside the new helipad
		spot_penthouse = { cf = at(1289, 244.26, -493, 1272, -479), district = "Uptown", inside = false },
		-- SKYE: on the SKY DECK (top y 300, 90 x 70 at (585, -238)) at her host booth on its -Z side, facing the deck
		spot_skydeck = { cf = at(585, 300, -265, 585, -238), district = "Downtown", inside = false },
		-- THE BOSS: on the SKY DECK too, 4 studs in from its east (+X) edge behind his podium (2.5 in front of him),
		-- facing the deck and the skyline course's landing (since v11 cars come in from S8 over the deck's west edge
		-- heading east-north-east and come down ~45 from him and from SKYE); 57 from SKYE. The talk camera looks past
		-- him to the east: Uptown's towers (K x3, H) behind him.
		spot_boss = { cf = at(626, 300, -225, 585, -215), district = "Downtown", inside = false },
		-- NOVA: on the cloud-ring platform high over the StuntPark (top y 150; v12: moved with it, west of the Park road),
		-- +X side, facing where the climb brings players in (-X: up the platform's south face at x 759) and the course (-Z)
		spot_cloudring = { cf = at(805, 150, 615, 767, 585), district = "StuntPark", inside = false },
	},

	Courses = {
-- MX QUESTS 3 BEGIN (generated by [update 2 tree/map-expansion/67_quests_cities.lua)
		-- CARGO SPILL (Neon Harbor, NIKO): 12 crates 3.5 over the dock roads (WDock1 825 long from (-10867, -2760), WDock2 944 long from (-10867, -1208), WDock3 973 long from (-10867, -840)), at 0.35 / 0.55 / 0.75 / 0.92 of each one's length from the ring, 7 either side of its middle in turn; nearest first from NIKO, ~4688 studs in straight lines
		course_cargospill = {
			kind = "tokens",
			start = at(-10536.6, 0.4, -1215, -10507.4, -1221.86),
			points = {
				V3(-10536.6, 3.9, -1215),
				V3(-10347.8, 3.9, -1201),
				V3(-10159, 3.9, -1215),
				V3(-9998.51, 3.9, -1201),
				V3(-9971.83, 3.9, -833),
				V3(-10137.25, 3.9, -847),
				V3(-10331.85, 3.9, -833),
				V3(-10526.45, 3.9, -847),
				V3(-10413.25, 3.9, -2753),
				V3(-10578.25, 3.9, -2767),
				V3(-10248.25, 3.9, -2767),
				V3(-10107.99, 3.9, -2753),
			},
		},
		-- BROADWAY (Neon Harbor, OPAL): 10 gates 7 over the diagonal avenue's middle line, one over each stretch's deck (WDiag1E WDiag2W WDiag2E WDiag3W WDiag3E WDiag4W WDiag6E WDiag7W WDiag7E WDiag8W), radius 18, each facing along its own deck; any order; first to last gate 3981 studs, from OPAL nearest first ~6197
		course_broadway = {
			kind = "rings",
			start = at(-14843.43, 0.38, -543.26, -14817.15, -557.74),
			ringRadius = 18,
			points = {
				V3(-14843.43, 7.38, -543.26),
				V3(-14579.5, 7.38, -688.7),
				V3(-14306.36, 7.38, -839.22),
				V3(-14046.43, 7.38, -982.46),
				V3(-13765.28, 7.38, -1137.39),
				V3(-13505.36, 7.38, -1280.62),
				V3(-12153.57, 7.38, -2025.54),
				V3(-11893.64, 7.38, -2168.78),
				V3(-11620.5, 7.38, -2319.3),
				V3(-11356.57, 7.38, -2464.74),
			},
			frames = {
				CFrame.lookAt(V3(-14843.43, 7.38, -543.26), V3(-14834.67, 7.38, -548.09)),
				CFrame.lookAt(V3(-14579.5, 7.38, -688.7), V3(-14570.74, 7.37, -693.53)),
				CFrame.lookAt(V3(-14306.36, 7.38, -839.22), V3(-14297.6, 7.38, -844.05)),
				CFrame.lookAt(V3(-14046.43, 7.38, -982.46), V3(-14037.67, 7.37, -987.28)),
				CFrame.lookAt(V3(-13765.28, 7.38, -1137.39), V3(-13756.53, 7.38, -1142.21)),
				CFrame.lookAt(V3(-13505.36, 7.38, -1280.62), V3(-13496.6, 7.37, -1285.45)),
				CFrame.lookAt(V3(-12153.57, 7.38, -2025.54), V3(-12144.81, 7.38, -2030.37)),
				CFrame.lookAt(V3(-11893.64, 7.38, -2168.78), V3(-11884.89, 7.37, -2173.6)),
				CFrame.lookAt(V3(-11620.5, 7.38, -2319.3), V3(-11611.74, 7.38, -2324.13)),
				CFrame.lookAt(V3(-11356.57, 7.38, -2464.74), V3(-11347.82, 7.37, -2469.57)),
			},
		},
		-- HAIRPINS (Summit City, ELKE): 10 gates 7 over the switchback (ESwitchback, no AI traffic), one about every 170 studs of its 194 decks (5671 along), radius 16, each facing along its own deck and leaning with it (degrees: 1.2 1.5 1.8 3.0 2.4 2.4 2.2 1.6 1.3 -0.0); any order; from ELKE nearest first ~1890 studs
		course_switchback = {
			kind = "rings",
			start = at(18244.93, 5.29, -321.54, 18234.67, -349.73),
			ringRadius = 16,
			points = {
				V3(18244.93, 12.29, -321.54),
				V3(18186.35, 16.29, -482.49),
				V3(18127.77, 21.23, -643.45),
				V3(17918.17, 43.7, -697.3),
				V3(17859.74, 51.21, -536.76),
				V3(17801.3, 58.36, -376.21),
				V3(17591.76, 81.6, -322.9),
				V3(17533.18, 86.96, -483.86),
				V3(17474.6, 91.29, -644.81),
				V3(17324, 97.4, -825),
			},
			frames = {
				CFrame.lookAt(V3(18244.93, 12.29, -321.54), V3(18241.51, 12.29, -330.93)),
				CFrame.lookAt(V3(18186.35, 16.29, -482.49), V3(18182.93, 16.29, -491.89)),
				CFrame.lookAt(V3(18127.77, 21.23, -643.45), V3(18124.35, 21.23, -652.84)),
				CFrame.lookAt(V3(17918.17, 43.7, -697.3), V3(17914.75, 43.7, -687.9)),
				CFrame.lookAt(V3(17859.74, 51.21, -536.76), V3(17856.32, 51.21, -527.36)),
				CFrame.lookAt(V3(17801.3, 58.36, -376.21), V3(17797.88, 58.36, -366.82)),
				CFrame.lookAt(V3(17591.76, 81.6, -322.9), V3(17588.34, 81.6, -332.3)),
				CFrame.lookAt(V3(17533.18, 86.96, -483.86), V3(17529.76, 86.96, -493.25)),
				CFrame.lookAt(V3(17474.6, 91.29, -644.81), V3(17471.18, 91.29, -654.21)),
				CFrame.lookAt(V3(17324, 97.4, -825), V3(17334, 97.4, -825)),
			},
		},
		-- SNOWDRIFT (Summit City, ELKE): 11 lights 3.5 over the ring road's north side in the cutting (its line z -1700.0, read from 8 decks), one every 200 studs from x 16300 to 18300, 14 either side of the middle in turn; nearest first from ELKE ~3339 studs
		course_snowdrift = {
			kind = "tokens",
			start = at(18300, 0.4, -1714, 18270, -1714),
			points = {
				V3(18300, 3.9, -1714),
				V3(18100, 3.9, -1686),
				V3(17900, 3.9, -1714),
				V3(17700, 3.9, -1686),
				V3(17500, 3.9, -1714),
				V3(17300, 3.9, -1686),
				V3(17100, 3.9, -1714),
				V3(16900, 3.9, -1686),
				V3(16700, 3.9, -1714),
				V3(16500, 3.9, -1686),
				V3(16300, 3.9, -1714),
			},
		},
-- MX QUESTS 3 END
-- MX QUESTS 2 BEGIN (generated by [update 2 tree/map-expansion/66_quests_mx.lua)
		-- NEON MILE (Jackpot City, ACE): 10 gates 7 over the Strip's middle line (x 400), two a block, radius 18, each across the road; from ACE to the nearer end and the whole Strip ~4037 studs
		course_neonmile = {
			kind = "rings",
			start = at(400, 0.4, -5923, 400, -5953),
			ringRadius = 18,
			points = {
				V3(400, 7.4, -4413.33),
				V3(400, 7.4, -4626.67),
				V3(400, 7.4, -5053.33),
				V3(400, 7.4, -5266.67),
				V3(400, 7.4, -5693.33),
				V3(400, 7.4, -5906.67),
				V3(400, 7.4, -6333.33),
				V3(400, 7.4, -6546.67),
				V3(400, 7.4, -6973.33),
				V3(400, 7.4, -7186.67),
			},
			frames = {
				CFrame.lookAt(V3(400, 7.4, -4413.33), V3(400, 7.4, -4423.33)),
				CFrame.lookAt(V3(400, 7.4, -4626.67), V3(400, 7.4, -4636.67)),
				CFrame.lookAt(V3(400, 7.4, -5053.33), V3(400, 7.4, -5063.33)),
				CFrame.lookAt(V3(400, 7.4, -5266.67), V3(400, 7.4, -5276.67)),
				CFrame.lookAt(V3(400, 7.4, -5693.33), V3(400, 7.4, -5703.33)),
				CFrame.lookAt(V3(400, 7.4, -5906.67), V3(400, 7.4, -5916.67)),
				CFrame.lookAt(V3(400, 7.4, -6333.33), V3(400, 7.4, -6343.33)),
				CFrame.lookAt(V3(400, 7.4, -6546.67), V3(400, 7.4, -6556.67)),
				CFrame.lookAt(V3(400, 7.4, -6973.33), V3(400, 7.4, -6983.33)),
				CFrame.lookAt(V3(400, 7.4, -7186.67), V3(400, 7.4, -7196.67)),
			},
		},
		-- BEACH BALLS (Coral Key, KAI): 23 beach balls 3.5 over the boulevard (z 6050), one every 60 studs, 12 either side of its middle line, none at a crossing; look = "balloon": MissionController draws these tokens as coloured balls
		course_beachballs = {
			kind = "tokens",
			look = "balloon",
			start = at(7000, 0.4, 6038, 7030, 6038),
			points = {
				V3(7000, 3.9, 6038),
				V3(7060, 3.9, 6062),
				V3(7120, 3.9, 6038),
				V3(7180, 3.9, 6062),
				V3(7240, 3.9, 6038),
				V3(7300, 3.9, 6062),
				V3(7360, 3.9, 6038),
				V3(7420, 3.9, 6062),
				V3(7480, 3.9, 6038),
				V3(7540, 3.9, 6062),
				V3(7600, 3.9, 6038),
				V3(7660, 3.9, 6062),
				V3(7720, 3.9, 6038),
				V3(7780, 3.9, 6062),
				V3(7840, 3.9, 6038),
				V3(7900, 3.9, 6062),
				V3(8020, 3.9, 6062),
				V3(8080, 3.9, 6038),
				V3(8140, 3.9, 6062),
				V3(8200, 3.9, 6038),
				V3(8260, 3.9, 6062),
				V3(8320, 3.9, 6038),
				V3(8380, 3.9, 6062),
			},
		},
		-- ISLAND RECORD (Coral Key, REEF): 12 gates 7 over the ring road's middle line, mid-way between its junctions, radius 20, each across the road; any order, so either way round; the lap is 14970 studs, the nearest gate 1186 from REEF
		course_coralloop = {
			kind = "rings",
			start = at(5992, 0.4, 4800, 6022, 4800),
			ringRadius = 20,
			points = {
				V3(5992, 7.4, 4800),
				V3(6964, 7.4, 4800),
				V3(7936, 7.4, 4800),
				V3(8908, 7.4, 4800),
				V3(10200, 7.4, 5817),
				V3(10200, 7.4, 6282),
				V3(8908, 7.4, 7300),
				V3(7936, 7.4, 7300),
				V3(6964, 7.4, 7300),
				V3(5992, 7.4, 7300),
				V3(4700, 7.4, 6282),
				V3(4700, 7.4, 5817),
			},
			frames = {
				CFrame.lookAt(V3(5992, 7.4, 4800), V3(6002, 7.4, 4800)),
				CFrame.lookAt(V3(6964, 7.4, 4800), V3(6974, 7.4, 4800)),
				CFrame.lookAt(V3(7936, 7.4, 4800), V3(7946, 7.4, 4800)),
				CFrame.lookAt(V3(8908, 7.4, 4800), V3(8918, 7.4, 4800)),
				CFrame.lookAt(V3(10200, 7.4, 5817), V3(10200, 7.4, 5827)),
				CFrame.lookAt(V3(10200, 7.4, 6282), V3(10200, 7.4, 6292)),
				CFrame.lookAt(V3(8908, 7.4, 7300), V3(8898, 7.4, 7300)),
				CFrame.lookAt(V3(7936, 7.4, 7300), V3(7926, 7.4, 7300)),
				CFrame.lookAt(V3(6964, 7.4, 7300), V3(6954, 7.4, 7300)),
				CFrame.lookAt(V3(5992, 7.4, 7300), V3(5982, 7.4, 7300)),
				CFrame.lookAt(V3(4700, 7.4, 6282), V3(4700, 7.4, 6272)),
				CFrame.lookAt(V3(4700, 7.4, 5817), V3(4700, 7.4, 5807)),
			},
		},
-- MX QUESTS 2 END
-- CITY2 CODE QUESTS BEGIN (generated by [update 2 tree/city2/66_codequests.lua)
		-- POP FESTIVAL (City 2): forty party balloons 3.5 over the balloon field (its strip, its three pads, the grass
		-- north of them), 17 x 25 apart; look = "balloon": MissionController draws these tokens as coloured balls
		course_popfest = {
			kind = "tokens",
			look = "balloon",
			start = at(4402, 16.36, 478, 4440, 440),
			points = {
				V3(4396, 19.86, 396),
				V3(4413.1, 19.86, 396),
				V3(4430.2, 19.86, 396),
				V3(4447.3, 19.86, 396),
				V3(4464.4, 19.86, 396),
				V3(4481.5, 19.86, 396),
				V3(4498.6, 19.86, 396),
				V3(4515.7, 19.86, 396),
				V3(4396, 19.86, 421),
				V3(4413.1, 19.86, 421),
				V3(4430.2, 19.86, 421),
				V3(4447.3, 19.86, 421),
				V3(4464.4, 19.86, 421),
				V3(4481.5, 19.86, 421),
				V3(4498.6, 19.86, 421),
				V3(4515.7, 19.86, 421),
				V3(4396, 19.86, 446),
				V3(4413.1, 19.86, 446),
				V3(4430.2, 19.86, 446),
				V3(4447.3, 19.86, 446),
				V3(4464.4, 19.86, 446),
				V3(4481.5, 19.86, 446),
				V3(4498.6, 19.86, 446),
				V3(4515.7, 19.86, 446),
				V3(4396, 19.86, 471),
				V3(4413.1, 19.86, 471),
				V3(4430.2, 19.86, 471),
				V3(4447.3, 19.86, 471),
				V3(4464.4, 19.86, 471),
				V3(4481.5, 19.86, 471),
				V3(4498.6, 19.86, 471),
				V3(4515.7, 19.86, 471),
				V3(4396, 19.86, 496),
				V3(4413.1, 19.86, 496),
				V3(4430.2, 19.86, 496),
				V3(4447.3, 19.86, 496),
				V3(4464.4, 19.86, 496),
				V3(4481.5, 19.86, 496),
				V3(4498.6, 19.86, 496),
				V3(4515.7, 19.86, 496),
			},
		},
-- CITY2 CODE QUESTS END
-- CITY2 QUESTS BEGIN (generated by [update 2 tree/city2/65_quests.lua)
		-- BALLOON STAIR (City 2): a token 3 over each of the five stair balloons' decks (56 across), from the balloon
		-- field's first launch pad up to the balloon by the summit pad; every deck is a checkpoint pad (roof = a map
		-- surface: nothing is built), hops ~125 across and 11-48 up; FLY never runs out on this quest
		course_balloonstair = {
			kind = "tokens",
			start = at(4402, 16.36, 478, 4395, 440),
			points = {
				V3(4395, 65, 430),
				V3(4450, 113, 250),
				V3(4420, 153, 70),
				V3(4390, 179, -110),
				V3(4360, 189.95, -280),
			},
			pads = {
				pad("Start", 4402, 16.36, 478, 0, 24, 20, { ground = true }),
				pad("B1", 4395, 62, 430, 16.99, 38, 38, { roof = true }),
				pad("B2", 4450, 110, 250, -9.46, 38, 38, { roof = true }),
				pad("B3", 4420, 150, 70, -9.46, 38, 38, { roof = true }),
				pad("B4", 4390, 176, -110, -10.01, 38, 38, { roof = true }),
				pad("B5", 4360, 186.95, -280, -10.01, 38, 38, { roof = true }),
			},
		},
		-- THREAD THE NEEDLE (City 2): seven rings round the Spire, 95 from its middle, 14 up each, the eighth on its deck
		course_needle = {
			kind = "rings",
			start = at(10873, 32.36, -4520, 10881, -4477),
			ringRadius = 16,
			points = {
				V3(10880.83, 52, -4611.18),
				V3(10948, 66, -4639),
				V3(11015.17, 80, -4611.18),
				V3(11043, 94, -4544),
				V3(11015.17, 108, -4476.82),
				V3(10948, 122, -4449),
				V3(10880.83, 136, -4476.82),
				V3(10902, 126, -4544), -- on the deck's west side (its open side)
			},
		},
		-- HALO LAP (City 2): a ring 7 over the road at the middle of each of the Halo's six sides, each across its road
		course_halo = {
			kind = "rings",
			start = at(10873, 32.36, -4568, 10852, -4599),
			ringRadius = 18,
			points = {
				V3(10518, 47.4, -4544),
				V3(10733, 47.4, -4916.39),
				V3(11163, 47.4, -4916.39),
				V3(11378, 47.4, -4544),
				V3(11163, 47.4, -4171.61),
				V3(10733, 47.4, -4171.61),
			},
			frames = {
				CFrame.lookAt(V3(10518, 47.4, -4544), V3(10518, 47.4, -4554)),
				CFrame.lookAt(V3(10733, 47.4, -4916.39), V3(10741.66, 47.4, -4921.39)),
				CFrame.lookAt(V3(11163, 47.4, -4916.39), V3(11171.66, 47.4, -4911.39)),
				CFrame.lookAt(V3(11378, 47.4, -4544), V3(11378, 47.4, -4534)),
				CFrame.lookAt(V3(11163, 47.4, -4171.61), V3(11154.34, 47.4, -4166.61)),
				CFrame.lookAt(V3(10733, 47.4, -4171.61), V3(10724.34, 47.4, -4176.61)),
			},
		},
-- CITY2 QUESTS END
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
		-- SKYLINE (v11): up the plain concrete east wall of Uptown K (the tower at (816, -490): its east end is one flat
		-- 45-wide wall from the street to the top, nothing on it; Grand Avenue runs in front of it) onto its top cap
		-- (240.09), then eight floating 64 x 36 decks 13 thick (sides wall-rideable) in FIRST FLIGHT's pattern to the Sky
		-- Deck (300): S1 4 up and 20 off the cap's west edge (the way the wall ride lands you: west), S2 .. S8 6.99 up each,
		-- 22 apart edge to edge, the turn on a deck 60 deg (S1 74, S5 108, S8 95): west over Uptown, then south-west, onto
		-- the Sky Deck over its west edge (heading east-north-east, down ~45 from SKYE and THE BOSS; S8 faces the deck).
		-- Never one deck over another or within 20 of the Sky Deck. One token 3 over each deck's middle (8 + the deck = 9).
		-- (v5 .. v10: from Downtown I's roof (144.31), up tower I's east wall; v10's 20 decks)
		course_skyline = {
			kind = "tokens",
			start = at(835.36, 240.09, -492.136, 762.644, -518.603),
			points = {
				V3(762.644, 247.09, -518.603), -- S1
				V3(717.972, 254.079, -457.117), -- S2
				V3(642.388, 261.067, -465.061), -- S3
				V3(597.717, 268.056, -403.576), -- S4
				V3(524.473, 275.045, -411.274), -- S5
				V3(540.275, 282.034, -336.935), -- S6
				V3(483.796, 289.022, -286.081), -- S7
				V3(498.791, 296.011, -215.535), -- S8
			},
			finish = { cf = box(585, 306, -238), size = V3(90, 12, 70) },
			-- (v11) the quest's first ping, ON tower K: the top of its east wall (x 857.3; the cap 0.7 proud of it, its edge at
			-- x 858.0), 4 in from the cap's east edge; once the player is up there or on the roof the ping moves on to the first
			-- platform's token, S1 (MissionController). (v9 .. v10: on tower I, (324, 144.31, 200))
			approach = V3(854, 240.09, -492.35),
			-- K's top cap (45.8 x 45.3: x 812.72 .. 858.0, z -515.02 .. -469.25, one part: the whole cap counts as the pad),
			-- the decks, the Sky Deck (13 thick since v11)
			pads = {
				pad("Roof", 835.36, 240.09, -492.136, 270, 45.769, 45.281, { roof = true }),
				pad("S1", 762.644, 244.09, -518.603, 216, 64, 36, { thick = 13 }),
				pad("S2", 717.972, 251.079, -457.117, 276, 64, 36, { thick = 13 }),
				pad("S3", 642.388, 258.067, -465.061, 216, 64, 36, { thick = 13 }),
				pad("S4", 597.717, 265.056, -403.576, 276, 64, 36, { thick = 13 }),
				pad("S5", 524.473, 272.045, -411.274, 168, 64, 36, { thick = 13 }),
				pad("S6", 540.275, 279.034, -336.935, 228, 64, 36, { thick = 13 }),
				pad("S7", 483.796, 286.022, -286.081, 168, 64, 36, { thick = 13 }),
				pad("S8", 498.791, 293.011, -215.535, 73, 64, 36, { thick = 13 }),
				pad("Deck", 585, 300, -238, 90, 70, 90, { builtBy = "struct_skydeck", thick = 13 }),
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
			-- the jetty north of the deck (ground), the decks, IRIS's deck (struct_lighthouse builds it). v14 (2026-11-07, the
			-- dock arc: MARV's FRESH CATCH climbs these to IRIS): the five decks 13 thick (were 3), so their sides are
			-- wall-rideable like v11's platforms (a hop that comes up short rolls onto the deck's side and up); each deck's
			-- bottom stays 4.8 under the one before's top (> WallRide's BaseTolerance 4), the rise per hop 8.2 under ANY
			-- WALL's MinHeight 9; tops, places and gaps unchanged
			pads = {
				pad("Jetty", 2990, 0.7, 2480, 180, 24, 80, { ground = true }),
				pad("H1", 2906.9, 8.867, 2525, 180, 88, 44, { thick = 13 }),
				pad("H2", 2906.9, 17.033, 2621, 120, 88, 44, { thick = 13 }),
				pad("H3", 2990, 25.2, 2669, 60, 88, 44, { thick = 13 }),
				pad("H4", 3073.1, 33.367, 2621, 0, 88, 44, { thick = 13 }),
				pad("H5", 3073.1, 41.533, 2525, 255.4, 88, 28, { thick = 13 }),
				pad("Deck", 3000, 49.7, 2544, 0, 60, 44, { builtBy = "struct_lighthouse" }),
			},
		},
		-- CLOUD RING (v12: moved with NOVA's platform N by (-463, 0, +40), west of the Park road; the same line): from N (150)
		-- north over the WallRideTunnel (rings 170 / 184 / 194), west past the tunnel's north end (198 / 200 / 200), over
		-- the CityStunts plaza west of the park and down in a dive (192 / 170 / 125 / 75). Rings 86-99 apart, turns of 3-46
		-- deg; every ring's bottom 55+ over anything within 30 of it (the tunnel 70.6 under rings 1 .. 5, the plaza loop's
		-- top 85 under ring 7, open grass under ring 10); never over the Park road (x <= 807). All under the FLY ceiling
		-- over the checkpoints (150 + 60 + ride height); FLY never runs out on this mission (fullJets). F1 / F2: checkpoint
		-- decks under the line after rings 3 and 6 (they count once stood on). (v5 .. v11: from N at (1233, 560) up the
		-- Loop's east side, never over the Loop.)
		course_cloudring = {
			kind = "rings",
			start = at(792, 150, 600, 787, 510),
			ringRadius = 20,
			points = {
				V3(787, 170, 510), V3(787, 184, 425), V3(782, 194, 340),
				V3(762, 198, 255), V3(687, 200, 210), V3(602, 200, 190),
				V3(522, 192, 225), V3(487, 170, 305), V3(482, 125, 390), V3(512, 75, 470),
			},
			-- (v11: N is 31 thick, its bottom at 119: THE ENGINEER's climb ends with a wall ride up its south face from the
			-- runway P3 (120); all four of its sides are wall-rideable)
			pads = {
				pad("N", 770, 150, 600, 0, 88, 56, { after = 0, thick = 31 }),
				pad("F1", 797, 150, 305, 320, 48, 48, { after = 3 }),
				pad("F2", 532, 150, 190, 198, 48, 48, { after = 6 }),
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
		-- THE SKY PARK (v18, MS. VALE's OPENING NIGHT): the park's own 10 rings (SKY_PARK_POINTS above), any order, each once.
		-- A pass is judged on each ring's own frame within ringRadius 14 + Rules.Ring.Slack 2 = its Radius + ChaseConfig.Rewards
		-- .Ring.Margin 2, where the park's RingService pays a pass and RingSoundController sounds it. worldRings: the quest
		-- draws no ring of its own (no second copy of any). No pads: the park is on the ground (no fall fade). start = the
		-- plaza under Ring04 (the maps' course marker).
		course_skypark = {
			kind = "rings",
			start = at(1195, 0.2, -840, 1195, -915),
			ringRadius = 14,
			worldRings = true,
			points = SKY_PARK_POINTS,
			frames = SKY_PARK_FRAMES,
		},
	},

	-- Climbs: checkpoint pads for a stretch of sky that isn't a course (Rules.Fall: armed while one of `missions` is
	-- active; the first pad is the ground the climb starts from and never counts)
	Climbs = {
		-- THE CLIMB UP TO NOVA (meetnova; v11's shape, v12's place): two legs side by side south of NOVA's platform, 3 hops.
		--   v12: moved with N and CLOUD RINGS by (-463, 0, +40) to the west side of the StuntPark (the user: "swap the
		--   position of this parkour and the ramps on other side of street ... adjust the parkour so it doesnt go over the
		--   middle street"): every piece x 669 .. 856 (the Park road x 882 .. 918), z 572 .. 949, on the west strip of the
		--   plaza where the mega jump stood, between the WallRideTunnel's south end (z 511) and the Ring; the light tower at
		--   (660, 620) 20 west of the ground ramp's lane, the one at (660, 970) 38 from T1.
		--   down: the 12 deg ground ramp from the plaza (the Start, 55 south and 79 west of N's centre) onto P1 (13.8, a 44 x 36
		--     block standing on the plaza: its sides are climbable from the ground), a sky ramp (12 deg, rise 16, 75 long) up to
		--     the runway P2 (29.8, 64 long), a WALL RIDE up tower T1's flat north face (46 tall) onto its top (75.8, 44 x 40; the
		--     tower's bottom 1 under P2's top, P2 running 1 into it), all on one line heading 175;
		--   across: three hops of 7.6 (gap 22) east and back north-west, H1 (83.4), H2 (91), H3 (98.6);
		--   up: a sky ramp (rise 21.4, 101 long) north from H3 to the runway P3 (120, 72 long, x 759), a WALL RIDE up N's
		--     south face (30 tall: N is 31 thick) onto N (150), coming down ~15 in at x 759, 46 from NOVA.
		-- Every deck 13 thick, its sides wall-rideable (tools/world_data.lua). Never one piece over another (6+ apart in plan),
		-- none over a person. On the ground only the Start, the ramp and P1 (x 669 .. 723): the STUNT PARK race's line to the
		-- WallRideTunnel passes x 750+, the rest stands 16.8+ (P2) up. N is the last pad
		climb_nova = {
			missions = { "meetnova" },
			pads = {
				pad("Start", 690.924, 0.2, 654.913, 175, 40, 40, { ground = true }), -- (the plaza at the ground ramp's foot)
				pad("P1", 699.453, 13.8, 752.406, 175, 44, 36, { via = "gramp", thick = 16 }),
				pad("P2", 710.197, 29.8, 875.211, 175, 36, 64, { via = "ramp", thick = 13 }),
				pad("T1", 714.642, 75.8, 926.016, 175, 44, 40, { via = "wall", thick = 47 }),
				pad("H1", 794.338, 83.4, 919.044, 25, 64, 36, { thick = 13 }),
				pad("H2", 824.818, 91, 853.679, 300, 64, 36, { thick = 13 }),
				pad("H3", 759, 98.6, 815.679, 0, 64, 36, { thick = 13 }),
				pad("P3", 759, 120, 663, 0, 36, 72, { via = "ramp", thick = 13 }),
				pad("N", 770, 150, 600, 0, 88, 56, { via = "wall", builtBy = "course_cloudring", thick = 31 }),
			},
		},
	},

-- CITY2 CODE QUESTS BEGIN (generated by [update 2 tree/city2/66_codequests.lua)
	Ferry = { a = V3(10360, 60, -4544), b = V3(10858, 120.4, -4544), speed = 20, dwell = 8, radius = 28 },
-- CITY2 CODE QUESTS END
	Zones = {
-- MX QUESTS 3 BEGIN (generated by [update 2 tree/map-expansion/67_quests_cities.lua)
		-- the crest road ECrestN: over its box deck nearest (17300, -450) (its top 90.40), 44 across, 60 along
		zone_crestroad = { cf = CFrame.lookAt(V3(17300, 97.4, -325.5), V3(17300, 97.4, -335.5)), size = V3(44, 14, 60) },
-- MX QUESTS 3 END
-- MX QUESTS 2 BEGIN (generated by [update 2 tree/map-expansion/66_quests_mx.lua)
		-- the stunt bay StuntBaysmain.pipe_04: over its apron's lane 70 along it (its top 0.37), across the lane
		zone_mesabay = { cf = CFrame.lookAt(V3(2748.95, 6.37, -5385.5), V3(2758.95, 6.37, -5385.5)), size = V3(52, 12, 40) },
		-- the top of the sea bridge (HaloBridge, its deck 44.01 up): the highest stretch nearest FINN, wall to wall
		zone_bridgetop = { cf = CFrame.lookAt(V3(8336.72, 51.01, 3088.47), V3(8328.49, 51.01, 3094.14)), size = V3(72, 14, 72) },
-- MX QUESTS 2 END
-- CITY2 CODE QUESTS BEGIN (generated by [update 2 tree/city2/66_codequests.lua)
		-- the Spire's deck (112 across, its top 120.4)
		zone_spiredeck = { cf = box(10948, 126.4, -4544), size = V3(112, 12, 112) },
-- CITY2 CODE QUESTS END
-- CITY2 QUESTS BEGIN (generated by [update 2 tree/city2/65_quests.lua)
		-- the mountain's summit pad (a disc 92 across, its top 125.34)
		zone_summit = { cf = box(4330, 131.34, -250), size = V3(84, 12, 84) },
-- CITY2 QUESTS END
		-- IRIS's deck (struct_lighthouse; 60 x 44 since v7, x 2970 .. 3030)
		zone_lighthouse = { cf = box(3000, 55.7, 2544), size = V3(60, 12, 44) },
		zone_penthouse = { cf = box(1272.5, 250.5, -479), size = V3(46, 12, 39) },
		zone_skydeck = { cf = box(585, 306, -238), size = V3(90, 12, 70) },
		zone_overlook = { cf = box(-1020, 106, 640), size = V3(26, 12, 26) },
		-- the Home lot (Map.Home.HomeLot.LotSurface: X -142 .. -20, Z 445 .. 595, top 0.36), 12 tall
		zone_home = { cf = box(-81, 6.36, 520), size = V3(122, 12, 150) },
		-- (no quest's since v18: OPENING NIGHT goes through all 10 of the park's rings, course_skypark; kept, data only)
		-- v14 (2026-11-07, MS. VALE's OPENING NIGHT): round the Sky Park's big ring over the mega jump (Map.SkyPark.Rings.Ring03,
		-- centre (1045, 31, -861), radius 14, facing east along the jump line z -861): x 1030 .. 1060 in the gap between the
		-- mega ramp's lip (x 1010, 22 up) and the landing (x 1080, 16 up), y 14 .. 48, z -883 .. -839 (the ramps' 44 width).
		-- With Rules.Zone.Pad 2 its bottom is 12 over the plaza (0.2): a car driving under it (centre ~2.5) never touches it; a
		-- jump off the mega ramp at 40+ studs/s passes through it (Tune.GravComp 90), slower ones drop into the gap first; FLY
		-- gets there too
		zone_megajump = { cf = box(1045, 31, -861), size = V3(30, 34, 44) },
	},
}

-- Climbs that reuse a course's pads (v7; a climb's first pad is the ground it starts from and never counts):
-- THE CLIMB TO THE SKY DECK (THE BOSS and SKYE): (v11) Grand Avenue in front of Uptown K's flat east wall (a run west at z
-- ~-505, between the street lamp at z -516 and the planter at z -492 .. -485, rides it up onto the top cap), then SKYLINE's
-- pads, roof to Sky Deck. (v7 .. v10: the plaza at the foot of tower I's east wall, (404, 0.8, 200))
-- v13 2026-11-07 (climbs agent): `people` instead of `missions` (it was armed by MARGO's THE BOSS, meetboss, gone with the
-- quest arcs: nothing turned it on, and nothing ever did for SKYE's THE GALA): armed while no quest runs and THE BOSS or
-- SKYE has a quest the player can start now (their "!": THE BOSS's GETAWAY, SKYE's THE GALA; Rules.offerClimb)
do
	local boss = { pad("Street", 895, 0.4, -503, 270, 30, 30, { ground = true }) }
	for _, p in P.Courses.course_skyline.pads do
		table.insert(boss, p)
	end
	-- v16 2026-11-07 (arcs agent; user: "For the final quest make the ping on the start of the parkour first the building not
	-- the floating patform", then for SKYE: "Yes, SKYE too"): pingVia = a ping on THE BOSS or SKYE guides first to the top
	-- of K's east wall (SKYLINE's approach), then, once the player is on the roof, the first jump (S1), then them
	-- (Rules.pingVia; MapPing's marker, arrow and metres; the ping itself stays on the person)
	P.Climbs.climb_boss = { people = { "boss", "skye" }, pads = boss,
		pingVia = { approach = P.Courses.course_skyline.approach, roof = "Roof", jump = "S1" } }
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
	-- v14 (2026-11-07, the dock arc): armed by MARV's FRESH CATCH (the climb up to IRIS with his fish; ROADBLOCKS, "delivery",
	-- went 11-06), and while no quest runs and IRIS has a quest to start (her "!": PIER LIGHT; Rules.offerClimb, v13's `people`)
	P.Climbs.climb_iris = { missions = { "freshcatch" }, people = { "iris" }, pads = pads }
end

return P
