--!strict
-- SkydiveConfig (SKYDIVE 2026-11-22, contract V; REWORKED: SKYDIVE 2 2026-11-23, contract V2: [update 2 tree/map-expansion/
-- contracts/V2_skydive_overhaul.md): every number of CLOUD NINE's PARACHUTE and SKYDIVE in one place. Data only; the rules that
-- read it are Shared/Skydive (pure functions) and Shared/SkydiveView (the camera's and the body's maths), used by
-- Services/SkydiveService, Controllers/SkydiveController, Controllers/SkydiveCamController, UI/SkydiveHud, Services/
-- MissionService's kind "skydive", the map builder 81_skydive_launch.lua and tools/v4_skydive_sim.luau.
--
-- SKYDIVE 4 2026-11-27 (contract V4: [update 2 tree/map-expansion/contracts/V4_skydive_high_varied.md; report reports/V4_S.md).
-- The user, after SKYDIVE 3's course: "make the skydiive way higher up and rings way more variesd", "theres no way you thin k
-- thats varied, and high up", "also make it so the player can go furthur left and right, they need to like skydivie in a place
-- at first where they cant even see the ground and they are just floating in the air -> make it optimized for all dervices".
--   * THE DIVE STARTS AT Y 10,000 (Launch.Apex; was 2,800). ONE AIR COLUMN, TWO STAGES, NO TELEPORT: THE SKY STAGE from the
--     apex down to THE CLOUD DECK at Sky.DeckY (only sky, clouds and rings: the diver's own client draws an opaque cloud floor
--     under them and the sky stage's rings, Controllers/SkydiveSkyController); through Sky.Band the screen goes white; under it
--     THE GROUND STAGE: the map, the islet, the canopy, the landing (SKYDIVE 3's).
--   * A FASTER FALL AND WIDE STEERING (Fall): 110 down, 176 diving, 55 flaring, 150 across (was 80 / 128 / 44 / 80).
--   * THE COURSE: 45 rings in NINE SECTIONS that each play differently, each its own ring KIND (Rings.Kinds: a colour each):
--     Course.Sections below. The quest needs a majority of them in one dive (Mission.Need).
--   * THE CANOPY OPENS ONLY UNDER Canopy.OpenMaxY (a canopy from 10,000 would hang for twenty minutes); by itself at 220.
-- The old SKYDIVE 2 / 3 comments below still describe what they say unless a SKYDIVE 4 line says otherwise.
--
-- V5 2026-11-28 (GLIDERS; design [update 2 tree/map-expansion/reports/V5_design.md, build contract contracts/V5b_gliders_build.md;
-- report reports/V5_S.md). The parachute is now a GLIDER bought in the shop (Shared/Config Cosmetics.Glider: 8 styles + the
-- event's ADMIN GLIDER); owning the old parachute = owning CLASSIC (SkydiveService's migration). No sale outside the shop
-- (Shop.Convo gone; a launch or an accept without a glider = the notice "needGlider"). The glider opens and closes AT ANY
-- HEIGHT (Canopy: OpenMaxY / CutMinY gone, Cooldown 0.35, AutoOpenH); LEAP OF FAITH needs 20 (Mission.Need); the films' cut
-- lengths (Intro.Cuts full 20.2, event 25.8); a FREE DIVE anywhere (Free); THE BOUNCER kicks a car up (Bounce); the dive's and
-- the films' sounds (Sfx, Rings.Kinds[k].sfx / .pitch). V5 lines say where they change what an older comment says.
-- Positions are world studs; "north" is -Z, "east" +X (Cloud Nine: centre (2000, 4700), streets at 420, the runway due SOUTH
-- of the city from z 5,100 to 5,400, the islet NORTH of it at (2260, 3300)).
local V3 = Vector3.new
local RGB = Color3.fromRGB

local SkydiveConfig = {}

-- Off switch: false = no launch, no bail-out (EXIT works as everywhere), no dives, no sale; the kiosk, pads and rings stand.
-- OFF SINCE 2026-11-24 (the user, before a publish: "for now remove skydiving which is very broken"). With it: JETT and
-- LEAP OF FAITH are out of Shared/Missions (66b_quests_skydive.lua "undo"; "apply" brings them back) and the pads and
-- rings are in ServerStorage.MXRemoved.SkydiveOff (move Skydive2 back under Map.MXLand). An owned parachute stays owned.
SkydiveConfig.Enabled = true -- SKYDIVE 3 2026-11-26: back on (the user: "add the parachutes back to the game")

-- Cloud Nine (30_skyrock.lua / layouts/sky.lua, fixed): the city's centre, the street level, the sea's surface.
SkydiveConfig.World = {
	Centre = V3(2000, 0, 4700),
	Street = 420.4, -- a street deck's / the runway's top
	SeaY = -3, -- the sea's surface (the south sea's water)
	Runway = { x = 2000, half = 15, z0 = 5100, z1 = 5400 }, -- the jump runway, 30 wide, due south
	-- the road up's turn (U1): a circle of radius 760 about the centre, deck 66 wide (r 727 .. 793), its height rising
	-- clockwise from y 0 at the north to 420 back at the north: (bearing deg clockwise from north, deck top) control points
	Turn = { R = 760, half = 33, heights = { { 0, 0 }, { 90, 110 }, { 180, 223 }, { 270, 330 }, { 360, 420 } } },
	Cables = { r = 800, top = 400 }, -- the cables' zone: r < 800 about the centre, below y 400
	Bend = { x0 = 1960, x1 = 2300, z0 = 3570, z1 = 4030, y1 = 100 }, -- the road's low left bend before the turn
	Pier = { x0 = 1967, x1 = 2033, z0 = 2225, z1 = 3570, y1 = 30 }, -- the level road on piers along x 2,000 (66 wide)
	Spur = { x0 = 2000, x1 = 2180, z0 = 3280, z1 = 3320, y1 = 6 }, -- the islet's 36-wide street (+2 barriers)
	Rock = { a = 620, b = 500, top = 419.8, tip = 160 }, -- the floating rock's oval (half-axes x, z) and its depth
}

-- THE SHOP: JETT's kiosk (31_skyshop.lua). The parachute is bought ONCE for cash: from JETT's talk card (OfferId: its ACCEPT
-- buys it and starts his quest, MissionService -> SkydiveService:buy), or (SKYDIVE 2) on a launch pad: armed without a
-- parachute, the pad's card shows the price and one press buys it and launches. No Robux, no pass, not in crates.
-- V5 2026-11-28 (design G2 / G5): NO SALE HERE ANY MORE. A glider is bought in the shop's GLIDER tab only (GarageService);
-- Price is CLASSIC's price there (Config.Cosmetics.Glider.Classic.cost reads it) and the old parachute's; Convo / StartsQuest
-- are gone (JETT offers LEAP OF FAITH as any giver does). OfferId is kept only to recognise an ACCEPT from a client still
-- holding an old sale card (MissionService: "needGlider" when no glider is owned, else nothing).
SkydiveConfig.Shop = {
	Price = 25000,
	OfferId = "skydive_chute", -- never a mission id (MissionAccept carries it)
	Npc = "jett",
	Title = "GLIDER", -- V5: (no card shows it any more)
	Icon = "m_cloudring", -- the quest's map glyph
	Lot = { x0 = 2046, x1 = 2106, z0 = 4660, z1 = 4720, ground = 419.8 },
}

-- SKYDIVE 2: THE LAUNCH (contract V2 1'). Two pads (81_skydive_launch.lua stands them where this says): a car whose centre
-- is within `r` of a pad (flat) and Arm.Up of its top, driven by its owner, slower than Arm.Still, for Arm.Time s = the
-- ascent (SkydiveService: the refusals of a bail-out, the parachute, the sale). THE ASCENT is a timetable anyone can work out
-- (Skydive.ascent(pad, t)): Hold x Time straight up off the pad, then up and across to Apex, the height on a smoothstep (no
-- speed at either end), the flat way ending at EndSpeed. The driver's client flies its own car along it (its own force on
-- its own car, as RaceFeatureController's LAUNCH does: Controllers/SkydiveController), Steer studs either side with the
-- steering; the server judges the car against the timetable (Corridor studs, Strikes samples in a row = put back) and at
-- Time takes the driver out by SkydiveService:bail (a forward tumble, Tumble s), the car flying on for Linger s.
SkydiveConfig.Launch = {
	Pads = {
		{ id = "airfield", pos = V3(2000, 420.4, 5346), r = 11 }, -- SKYDIVE 3: in front of THE BOUNCER at the runway's end (was z 5250)
		{ id = "islet", pos = V3(2228, 0.4, 3238), r = 11 }, -- on the islet's flat top, 70 from the bull's-eye: go again
	},
	-- SKYDIVE 4 2026-11-27 (contract V4 2.1): THE DIVE STARTS AT Y 10,000 (was 2,800), over the same flat point. Nothing of the
	-- map limits it (Map attribute WorldMax y 960 is for cars; the diver has none); up there nothing is streamed or drawn.
	Apex = V3(2650, 10000, 3900),
	Time = 12, -- s pad to apex (contract: 10 .. 14)
	Hold = 0.12, -- share of Time before the flat way begins (straight up first: clear of everything round the pad)
	EndSpeed = 30, -- studs/s flat at the apex (what the tumble out carries)
	Arm = { Time = 1.0, Still = 4, Up = 9 },
	-- SKYDIVE 3 2026-11-26: THE ASCENT IS GONE FROM THE GAME (the real car never flies: the climb is the intro's film). Only
	-- Pads, Apex, EndSpeed and Arm are still read by the server; Tumble by the client's dive; the rest is kept for
	-- Skydive.ascent (no caller now) and the film builder's reference.
	Steer = 60, SteerTau = 0.5, -- the driver's light steer: studs either side of the line, eased
	OffsetTime = 3, -- s over which where the car really stood on the pad fades into the line
	Kp = 36, Kd = 12, MaxAcc = 700, -- the client's hold on the line (studs/s^2 per stud / per stud/s; the cap)
	Corridor = 170, Strikes = 8, -- the server: studs off the timetable (the steer, lag at 350 studs/s), samples in a row
	Late = 1.5, -- s past Time the server still waits for the car near the apex before it calls the ride off
	Tumble = 0.9, -- s of forward tumble out of the car
	Linger = 1.0, -- s the car flies on after the driver is out, then it is taken away
	Out = V3(0, 3.2, -1), -- chassis space: where the driver appears (over the roof, a little ahead)
}

-- SKYDIVE 3 2026-11-26 (contract V3: [update 2 tree/map-expansion/contracts/V3_skydive_intro.md). THE OPENING IS A FILM AND
-- THE REAL CAR NEVER FLIES. The user: "add a cutsecene that appears right after you accept the quest. You should have a
-- cutscene where the player puts on a lifejacket -> make this with closeups, then car drives on a bouncer and gets shot up
-- into the air, Then we see the car flying super high up in the game and then add a button to Sky dive -> player then from
-- a really high up position should have to go through majority of the loops to finish then at end, the player needs to
-- jump back in their car and then they drive as normal".
--   * Accepting LEAP OF FAITH (or buying the parachute at JETT, which starts it), or stopping a car on a launch pad, starts
--     THE INTRO (Services/SkydiveService): the player's car is taken away, the body is held where it stands, the client
--     plays a film on copies (Controllers/SkydiveIntroController, Shared/SkydiveIntro): which CUT is the server's word:
--       "full"   the first time ever from JETT: the lifejacket close-ups, the run down the runway, the bounce, the sky
--       "run"    later accepts at JETT: the run, the bounce, the sky (can be skipped)
--       "bounce" stopped on pad 1 (in front of the bouncer): the bounce, the sky (can be skipped)
--       "jets"   stopped on pad 2 (the islet): the copy lifts off on its jets, the sky (can be skipped)
--     Cuts[cut] = s from the film's first frame to THE HOLD (the car hanging at the apex, the SKY DIVE button up).
--   * THE HOLD: the dive starts on the player's press (Net "Skydive" "dive"), never before Cuts[cut] - Early s unless the
--     film was skipped (allowed when the server said so; not before SkipAfter s); HoldMax s after the hold began it starts
--     by itself (nobody is left hanging).
--   * THE DIVE starts at Launch.Apex with no car: the body put there, EndSpeed flat along the course, the forward tumble.
--     The car is put on the islet (Car.Islet) AS THE DIVE STARTS and waits there.
--   * THE END: landed on the islet, the player gets into their car themself (attribute SkyCar while that is owed; the quest
--     clears when they are driving it, CarWait s at most then it clears anyway if the rings were enough).
-- RING RUN 2026-11-27 (contract A2b; design reports/A2_design.md 2.3 / 2.4): Admin Abuse's third event opens with the cut
-- "event" (Cuts.event: the admin's call, the convoy up the rock, Cloud Nine's avenue = 10.2 s, then the run cut's 9.0; never
-- skipped). FilmFocus: the unseen part the server points a HELD body's ReplicationFocus at during an event intro's film
-- (every shot of it lies 677 .. 823 studs from it; never on a flying body); EventLoad: s the client may wait for Cloud Nine
-- to stream in before the event cut opens (the server's hold for event intros is that much later).
SkydiveConfig.Intro = {
	-- V5 2026-11-28 (design F17): full 17.0 -> 20.2 (+ the shot G "GET IN" 3.2 s); event 19.2 -> 25.8 (E1 / E3 gone, E4 re-timed,
	-- then the gear-on and GET IN: E2 3.2 + E4 2.4 + the full cut's 20.2). Shared/SkydiveIntro.sums() must equal these.
	-- V5 ROUND 3 2026-11-28: shot G is a real walk and sit, 3.2 -> 6.0 s (Shared/SkydiveIntroClips.GetIn.Len): full 23.0, event 28.6.
	Cuts = { full = 23.0, run = 9.0, bounce = 7.0, jets = 6.0, event = 28.6 }, -- RING RUN 2026-11-27: + event
	FilmFocus = V3(2000, 420, 4650), -- RING RUN 2026-11-27
	EventLoad = 10, -- RING RUN 2026-11-27
	Early = 0.75, SkipAfter = 0.5, HoldMax = 25,
	Fade = 0.3, -- s of black at the film's start under which the server takes the car and holds the body
	CarWait = 120,
	-- THE BOUNCER (81_skydive_launch.lua stands it): Toolbox 10563852073 (an inflatable bouncy castle, ONE MeshPart
	-- "Meshes/HIELERA" 37.95 x 18.42 x 26.64 + its unseen collision parts; kept in ServerStorage.ToolboxProps.SkyIntake.Bouncer,
	-- zero scripts by the scan of the loaded model). It stands across the runway's end, its blue landing mat (the mesh's own
	-- -X end) toward the oncoming car (north, -Z), sunk Sink studs into the deck so the mat's top is MatUp over the runway.
	Bouncer = {
		Centre = V3(2000, 420.4, 5380.6), -- the model's footprint centre on the runway's top (z 5361.2 .. 5400)
		Sink = 2.5, MatUp = 1.56,
		Mat = V3(2000, 421.96, 5365), -- about the middle of the blue mat's top (where the film's car is thrown from)
		Squash = 0.45, -- the share of its height the castle loses at the deepest of the bounce (the film's, client-side)
	},
	-- THE LIFEJACKET: Toolbox 78161964260268 (three MeshParts, red with black straps, 2.16 x 2.10 x 1.24: an R15 torso's
	-- size; ServerStorage.ToolboxProps.SkyIntake.LifeJacket, zero scripts). The builder keeps a copy the clients can clone
	-- at ReplicatedStorage.RoadsterAssets.SkyProps.LifeJacket. Worn by the film's copy from the close-ups on and by the real
	-- body from the dive's start until the player is back in a car (or the dive is called off): a Model named SkyVest in
	-- the character, welded to UpperTorso.
	Vest = { Template = "LifeJacket", Name = "SkyVest" },
}

-- THE JUMP ZONE (the old way in, kept): EXIT bails out with a parachute owned while the car's centre is in this box and the
-- car is off the ground (nothing solid within AirProbe studs under it). South of the runway's end.
-- SKYDIVE 2b 2026-11-23 (the user, after driving off the runway and only falling: "wheres the skydive animation and car
-- starting in the sky making you automatically skydive"): AutoSink = studs/s. A driver with a parachute whose car is in this
-- box, off the ground and sinking at least this fast is taken out BY ITSELF (Services/SkydiveService scanEdge): no EXIT
-- press. nil = the old way only (EXIT). The number is the coordinator's.
SkydiveConfig.JumpZone = { min = V3(1850, 150, 5380), max = V3(2150, 600, 6200), AirProbe = 12, AutoSink = 20 }

-- SKYDIVE 4 2026-11-27 (contract V4 2.2, 3): THE SKY STAGE and THE CLOUD DECK. Above DeckY only sky, clouds and the sky stage's
-- rings (the diver's own client draws them: Controllers/SkydiveSkyController); the deck is an opaque white floor centred
-- under the diver (DeckSize wide, in DeckTile tiles that follow in whole-tile steps); Band = the white-out's heights (the
-- screen white at the deck, clear at both ends); Top = the sky stage's ceiling (the dive area's top); Clouds = pooled cloud
-- props recycled within CloudReach of the body. The ground stage is everything under the deck.
SkydiveConfig.Sky = { DeckY = 3400, Band = { top = 3620, bottom = 3220 }, Top = 10400, DeckSize = 16000, DeckTile = 2000, Clouds = 36, CloudReach = 900 }

-- THE DIVE AREA: a dive must stay in this box; out of it = put back. SKYDIVE 2: its top is over the apex (was 660): this,
-- not the world's bounds (y 960: cars only, and never for a car on the ascent), is the diver's ceiling.
-- SKYDIVE 4 2026-11-27: up to Sky.Top, and about 1,300 studs round the course's whole footprint (it is laid within x 2,350 ..
-- 3,750, z 3,050 .. 4,250; tools/v4_skydive_sim.luau checks every ring and every autopilot's path inside, 600+ off its walls).
SkydiveConfig.Area = { min = V3(1050, -40, 1900), max = V3(5050, 10400, 6450) }

-- FREE FALL (SKYDIVE 2: "you cant move much"). The move control, camera-relative as on foot:
--   forward = DIVE: the sink grows to Down x DiveMul and the body goes forward at up to Forward;
--   back    = FLARE: the sink falls to Down x FlareMul (and a slow drift back, Back);
--   left / right = TRACK: up to Track across (= Down: a 45 degree glide path at a neutral sink).
-- The vertical speed eases over TauV s, the steering over TauSteer s; what the body carried out of the car (Coast) dies away
-- over TauCoast s. Facing: along its flat velocity. (Was: 55 down, 40 across, nothing else.)
-- SKYDIVE 4 2026-11-27 (contract V4 2.3): FASTER AND WIDER: Down 80 -> 110 (176 diving, 55 flaring), Track 80 -> 150,
-- Forward 80 -> 150, Back 25 -> 60. A track alone glides 1.36 across per stud down; flare and track together (back and to the
-- side) glide 1.6: THE LONG GAP (Course D) needs that, a dive (0.85) never makes it.
SkydiveConfig.Fall = { Down = 110, DiveMul = 1.6, FlareMul = 0.5, Track = 150, Forward = 150, Back = 60, TauV = 0.7, TauCoast = 3, TauSteer = 0.6 }

-- THE CANOPY. THE SWITCH (one control: UI/SkydiveHud's button, Space, gamepad A) opens it and, pressed again, cuts it away
-- back to free fall: not within Cooldown s of the last switch, never a cut-away below CutMinY; below AutoOpenY it opens by
-- itself and stays ("nobody dies of forgetting"). It flies along its heading at Forward, sinking Down; left / right turns it
-- (Turn deg/s at full stick); forward = SPEED UP (SpeedForward along, SpeedDown down), back = BRAKE (BrakeForward,
-- BrakeDown); within FlareH of the surface under it (the islet's top or the sea) a pulled brake is THE FLARE (FlareForward,
-- FlareDown: a soft touch-down). The velocity eases to all that over Tau s (the opening's jolt).
-- SKYDIVE 2 numbers: the fall is 2,800 now, and a canopy that sinks 4.5 would hang ten minutes from the top: 9 (8.9 : 1).
-- SKYDIVE 4 2026-11-27 (contract V4 2.4): THE SWITCH OPENS ONLY UNDER OpenMaxY (above it it is locked: Skydive.canOpen, and
-- the server refuses an "open" from higher). It still opens by itself at AutoOpenY.
-- V5 2026-11-28 (design D10): THE GLIDER OPENS AND CLOSES AT ANY HEIGHT, ANY TIME: OpenMaxY and CutMinY are GONE; Cooldown
-- 1.5 -> 0.35 (only a debounce). THE AUTO-OPEN: at the dive's FLOOR (d.floor, set by the diver's client every frame from one
-- ray down: a course dive max(AutoOpenY, the ground under the body + AutoOpenH), a free dive the ground + AutoOpenH; nil =
-- AutoOpenY), unless the switch was touched by hand at or below that floor (d.noAuto: Skydive.markSwitch).
SkydiveConfig.Canopy = {
	Forward = 80, Down = 9, SpeedForward = 110, SpeedDown = 22, BrakeForward = 34, BrakeDown = 7,
	FlareH = 25, FlareForward = 20, FlareDown = 3,
	Turn = 70, Tau = 0.6,
	AutoOpenY = 220, -- (world Y; the sea is at -3): from a 128 studs/s dive the canopy is flying by about y 130
	AutoOpenH = 60, -- V5: studs over the ground under the body the glider opens by itself at (with AutoOpenY for a course dive)
	Ray = 300, -- V5: the client's ray down for the floor (studs)
	Cooldown = 0.35, -- s between two switches (V5: was 1.5)
	Bank = 25, -- deg the body swings into a full-rate turn (looks only)
	Dead = 0.12, -- a stick share under this does nothing
}

-- THE RINGS (SKYDIVE 2: "the rings shouldnt give you movey just boost you in the air like a speed boost"). A pass = the body's
-- path crosses a ring's plane within its radius + Slack; each counts once a dive, in any order. A pass pays NOTHING and
-- scores nothing: it BOOSTS (Boost: free fall = FallSpeed more along the body's heading, dying over FallTau, and FallLift
-- less sink, dying over LiftTau; under the canopy = CanopySpeed more forward over CanopyTau).
-- SKYDIVE 4 2026-11-27 (contract V4 2.5, 3): THE COURSE (below) IS NINE SECTIONS, each its own ring KIND; a kind has its
-- colour (the client tints the sky rings, the builder the map's) and its share of the boost:
--   boost = the share of Boost.FallSpeed pushed along the heading; lift = the share of Boost.FallLift taken off the sink
--   (below 0: a push DOWN). The slalom's and the hard line's pushes are small (a push along the heading throws a slalom
--   wide); THE CHAIN pushes nothing across and pulls DOWN (hold still and it sucks you through: "hold still, fast").
SkydiveConfig.Rings = {
	Radius = 32, -- the template ring's radius at scale 1 (ReplicatedStorage.RoadsterAssets.SkyProps.Ring) and a row's default
	Slack = 2, -- studs a pass may be outside the ring's radius
	MoveSlack = 3, MoveLag = 0.3, -- SKYDIVE 4: a moving ring: studs more, and the s before the crossing it may have been there
	From = V3(2650, 10000, 3900), -- the apex (a ring with no face of its own faces along the course)
	To = V3(2260, 0.4, 3300), -- the islet's bull's-eye
	List = {} :: { any }, -- (filled below from Course: every ring in play order)
	Boost = { FallSpeed = 45, FallTau = 1.2, FallLift = 45, LiftTau = 0.8, CanopySpeed = 60, CanopyTau = 1.5, Window = 3.5 },
	-- V5 2026-11-28 (design D13): each kind's pass sound: `sfx` = a SkydiveConfig.Sfx row, `pitch` its pitch; the chain's rings
	-- climb by `pitchStep` a ring down the column. While the row's id is 0 the ring's old boost sound plays (the client's rule).
	Kinds = {
		big = { color = RGB(64, 200, 255), boost = 1, lift = 1, word = "WARM-UP", sfx = "ringSoft", pitch = 1.0 }, -- cyan
		slalom = { color = RGB(240, 70, 190), boost = 0.3, lift = 1, word = "SLALOM", sfx = "ringSharp", pitch = 1.0 }, -- magenta
		chain = { color = RGB(255, 240, 0), boost = 0, lift = -0.9, word = "CHAIN", sfx = "ringChain", pitch = 1.0, pitchStep = 0.06 }, -- yellow
		gap = { color = RGB(255, 132, 28), boost = 1, lift = 1, word = "THE GAP", sfx = "ringSharp", pitch = 0.9 }, -- orange
		gate = { color = RGB(150, 92, 255), boost = 1, lift = 1, word = "GATES", sfx = "ringSharp", pitch = 0.95 }, -- violet
		easy = { color = RGB(46, 214, 104), boost = 1, lift = 1, word = "EASY LINE", sfx = "ringSoft", pitch = 1.05 }, -- green
		hard = { color = RGB(232, 40, 46), boost = 0.3, lift = 1, word = "HARD LINE", sfx = "ringSharp", pitch = 1.1 }, -- red
		mover = { color = RGB(48, 104, 255), boost = 1, lift = 1, word = "MOVERS", sfx = "ringSharp", pitch = 1.05 }, -- blue
		breakout = { color = RGB(250, 250, 250), boost = 1, lift = 1, word = "BREAKOUT", sfx = "ringSoft", pitch = 0.95 }, -- white (over the sea)
		canopy = { color = RGB(240, 200, 80), boost = 1, lift = 1, word = "CANOPY", sfx = "ringSoft", pitch = 0.9 }, -- gold (SKYDIVE 3's)
	},
	DrawAhead = 2200, -- studs under the diver a sky ring is drawn from (the client)
	DrawMax = 10, -- sky rings drawn at once at most (the client)
}

-- SKYDIVE 4 2026-11-27: THE COURSE (contract V4 2.5). Laid in THE COURSE'S FRAME: from the apex's flat point, f = studs FORWARD
-- along the dive's start way (Skydive.courseDir: north-north-east; the way the body and the camera face as the dive starts)
-- and r = studs to its RIGHT; y = world height of the ring's centre; size = its radius. A flat ring is fallen through; `tilt`
-- = degrees its way through leans from straight down toward `toward` ("left" / "right" of the course's frame); `move` = a
-- moving ring (axis "f" / "r" of the frame, amp studs, period s, phase rad; circle = round its rest place in its plane), a
-- pure function of the server's clock (Skydive.ringCF). The fork's two lines carry `branch`. Rings are listed by height:
-- that is the play order. The free-fall camera's yaw stays where the dive began, so f / r are the player's own forward /
-- right in free fall unless they turn the view. Every number was tuned with tools/v4_skydive_sim.luau (the real
-- Skydive.step; three autopilots; each section's character proved there).
SkydiveConfig.Course = {
	Sections = {
		-- A WARM-UP: four BIG rings straight down the drift out of the car: nobody misses
		{ id = "A", kind = "big", rings = {
			{ f = 60, r = 0, y = 9760, size = 55 },
			{ f = 110, r = -25, y = 9500, size = 55 },
			{ f = 180, r = 10, y = 9300, size = 55 },
			{ f = 240, r = 70, y = 9100, size = 55 },
		} },
		-- B SLALOM: six rings swinging hard left and right in turn (300 .. 390 across, 280 down): full track, flare on the widest
		{ id = "B", kind = "slalom", rings = {
			{ f = 290, r = 180, y = 8900, size = 30 },
			{ f = 330, r = -130, y = 8620, size = 30 },
			{ f = 370, r = 210, y = 8340, size = 30 },
			{ f = 410, r = -160, y = 8060, size = 30 },
			{ f = 450, r = 230, y = 7780, size = 30 },
			{ f = 490, r = -110, y = 7500, size = 30 },
		} },
		-- C CHAIN: six SMALL rings in one column 80 apart: hold still (each pulls you down through the next)
		{ id = "C", kind = "chain", rings = {
			{ f = 530, r = 40, y = 7300, size = 20 },
			{ f = 530, r = 40, y = 7220, size = 20 },
			{ f = 530, r = 40, y = 7140, size = 20 },
			{ f = 530, r = 40, y = 7060, size = 20 },
			{ f = 530, r = 40, y = 6980, size = 20 },
			{ f = 530, r = 40, y = 6900, size = 20 },
		} },
		-- D THE LONG GAP: 1,150 back-and-right in 820 down (the way flare + track take you, back and to the side): a dive never
		-- gets there, a plain track falls short, flare and track together make it
		{ id = "D", kind = "gap", rings = {
			{ f = 540, r = 40, y = 6800, size = 30 },
			{ f = 113, r = 1108, y = 5980, size = 40 },
		} },
		-- E GATES: five tilted rings stepping LEFT down a staircase, each more upright (50 .. 80 degrees off straight down):
		-- tracked through sideways
		{ id = "E", kind = "gate", rings = {
			{ f = 140, r = 1000, y = 5820, size = 36, tilt = 50, toward = "left" },
			{ f = 170, r = 843, y = 5615, size = 36, tilt = 60, toward = "left" },
			{ f = 200, r = 686, y = 5410, size = 36, tilt = 70, toward = "left" },
			{ f = 230, r = 529, y = 5200, size = 36, tilt = 75, toward = "left" },
			{ f = 260, r = 372, y = 4990, size = 36, tilt = 80, toward = "left" },
		} },
		-- F THE FORK: one shared ring, then two lines of four, ring for ring at the same heights (a dive passes one of each pair):
		-- EASY (big rings, gentle steps drifting right) or HARD (small rings, wide swings out to the left and back); both end
		-- over the movers
		{ id = "F", rings = {
			{ f = 300, r = 300, y = 4850, size = 42, kind = "easy" },
			{ f = 340, r = 330, y = 4695, size = 45, kind = "easy", branch = "easy" },
			{ f = 340, r = 100, y = 4695, size = 20, kind = "hard", branch = "hard" },
			{ f = 380, r = 360, y = 4540, size = 45, kind = "easy", branch = "easy" },
			{ f = 380, r = -90, y = 4540, size = 20, kind = "hard", branch = "hard" },
			{ f = 420, r = 380, y = 4385, size = 45, kind = "easy", branch = "easy" },
			{ f = 420, r = 90, y = 4385, size = 20, kind = "hard", branch = "hard" },
			{ f = 460, r = 370, y = 4230, size = 45, kind = "easy", branch = "easy" },
			{ f = 460, r = 140, y = 4230, size = 20, kind = "hard", branch = "hard" },
		} },
		-- G MOVERS: four rings that slide or circle (60 .. 80 studs, 4 .. 6 s): time them
		{ id = "G", kind = "mover", rings = {
			{ f = 470, r = 300, y = 4090, size = 30, move = { axis = "r", amp = 80, period = 5, phase = 0 } },
			{ f = 465, r = 250, y = 3965, size = 30, move = { axis = "f", amp = 70, period = 6, phase = 1.3, circle = true } },
			{ f = 455, r = 290, y = 3840, size = 30, move = { axis = "f", amp = 75, period = 5.5, phase = 2.6 } },
			{ f = 450, r = 280, y = 3715, size = 30, move = { axis = "r", amp = 60, period = 4, phase = 4.0, circle = true } },
		} },
		-- (THE CLOUD DECK at Sky.DeckY)
		-- H BREAKOUT: under the deck, six rings of mixed sizes on an arc round the south of the islet (Cloud Nine's rock on the
		-- left as it swings west), ending south-south-west of the first gold ring, moving the way the canopy's rings run
		{ id = "H", kind = "breakout", rings = {
			{ f = 450, r = 280, y = 3000, size = 40 },
			{ f = 214, r = 233, y = 2550, size = 25 },
			{ f = 13, r = 115, y = 2100, size = 45 },
			{ f = -119, r = -45, y = 1650, size = 22 },
			{ f = -185, r = -191, y = 1200, size = 35 },
			{ f = -139, r = -310, y = 750, size = 28 },
		} },
		-- I CANOPY: SKYDIVE 3's three upright gold rings round the islet's east side, flown under the canopy (bearing deg
		-- clockwise from north about the bull's-eye, radius, height), each facing along the circle (anticlockwise from above)
		{ id = "I", kind = "canopy", canopy = { { bearing = 110, r = 260, y = 160 }, { bearing = 40, r = 260, y = 118 }, { bearing = 340, r = 260, y = 82 } } },
	},
	Islet = V3(2260, 0, 3300), -- (= Land.Islet's x / z: the canopy circle's centre)
	CanopySize = 32,
}

-- the course as rows: { pos, face, r, kind, section, branch, move }, in play order (SKYDIVE 4). The frame is the one
-- Skydive.courseDir gives (from pad 1 to the apex).
local function course(): { any }
	local L, C = SkydiveConfig.Launch, SkydiveConfig.Course
	local apex = L.Apex
	local fwd = V3(apex.X - L.Pads[1].pos.X, 0, apex.Z - L.Pads[1].pos.Z).Unit -- (Skydive.courseDir)
	local right = V3(-fwd.Z, 0, fwd.X) -- (fwd x up: the frame's right)
	local origin = V3(apex.X, 0, apex.Z)
	local DOWN = V3(0, -1, 0)
	local out = {}
	for _, sec in C.Sections do
		if sec.rings then
			for _, row in sec.rings do
				local pos = origin + fwd * row.f + right * row.r + V3(0, row.y, 0)
				local face = DOWN
				if row.tilt then
					local side = if row.toward == "right" then right else -right
					local t = math.rad(row.tilt)
					face = DOWN * math.cos(t) + side * math.sin(t)
				end
				local move = nil
				if row.move then
					local m = row.move
					move = { axis = if m.axis == "f" then fwd else right, amp = m.amp, period = m.period, phase = m.phase or 0, circle = m.circle == true }
				end
				table.insert(out, { pos = pos, face = face, r = row.size, kind = row.kind or sec.kind, section = sec.id, branch = row.branch, move = move, stack = 1 })
			end
		end
		if sec.canopy then
			for _, row in sec.canopy do
				local b = math.rad(row.bearing)
				local at = C.Islet + V3(row.r * math.sin(b), 0, -row.r * math.cos(b))
				table.insert(out, { pos = V3(at.X, row.y, at.Z), face = V3(-math.cos(b), 0, -math.sin(b)), r = C.CanopySize, kind = sec.kind, section = sec.id, stack = 2 })
			end
		end
	end
	return out
end
SkydiveConfig.Rings.List = course()

-- LANDING: on the islet's flat top (flat within R of its centre, the body no more than Up over the top) = done. In the sea
-- (the body at SeaY + Wet or lower, or terrain water under it) or on anything else (solid ground within Probe) = put back.
-- THE SCORE (SKYDIVE 2: no rings in it): how near the bull's-eye: Bull at BullR or nearer, falling to 0 at Edge. Saved as
-- the player's best, shown, never paid.
SkydiveConfig.Land = {
	Islet = { x = 2260, z = 3300, r = 110, top = 0.4 }, -- the target's rings 76 / 48 / 20 across at its middle
	Up = 7, Probe = 6, Wet = 2.5,
}
SkydiveConfig.Score = { Bull = 1000, BullR = 6, Edge = 110 }

-- THE CAR: put on the islet when the dive ends there (beside the target, facing the islet's launch pad: one short drive
-- and the next ascent), or at the runway's head facing the jump and the airfield pad (a put-back: fade, the car there,
-- you in it).
SkydiveConfig.Car = {
	Islet = { x = 2200, z = 3252, look = V3(0.894, 0, -0.447) }, -- (toward the pad at (2228, 3238), 31 studs on)
	Runway = { x = 2000, z = 5128, look = V3(0, 0, 1) },
}

-- RING RUN 2026-11-27 (design 3.5): CAR SLOTS for many divers at once (Skydive.carGround(which, slot)). SkydiveService puts a
-- car on the first slot with no car within SlotClear studs (flat); slot 1 is the spot above (a lone diver: nothing changes).
--   ISLET: slot 1 = Car.Islet; then two rings round the bull's-eye (Land.Islet's centre) at IsletRings radii, a slot every
--     IsletGap studs along each, the car facing the bull's-eye (side by side along a ring; the rings' cars 3.4 apart end to end
--     for a 14.6-long chassis). Left out: within IsletPad of pad 2 (its r 11 + a car), the islet street's mouth (bearings
--     IsletStreet, west, where the 36-wide street comes in at z 3,300), within IsletOne of slot 1. Sorted nearest slot 1 first.
--   RUNWAY HEAD: slot 1 = Car.Runway; then pairs at RunwayX every RunwayGap studs north to south from z 5,128 + RunwayGap to
--     RunwayLast (clear of pad 1 at z 5,346, r 11), facing the bouncer. RunwayGap 17 (the design's 14 is under a chassis'
--     14.6 length: two cars would touch nose to tail).
-- tools/a2_sky_sim.luau proves: no two slots within SlotClear, every islet slot's car on the flat top (Land.Islet.r) and
-- off the target's rings, every runway slot's car on the runway's deck and off pad 1.
do
	local C: any = SkydiveConfig.Car
	C.SlotClear = 9
	C.IsletRings, C.IsletGap, C.IsletPad, C.IsletOne = { 77, 95 }, 12, 21, 16
	C.IsletStreet = { 245, 295 } -- bearings (deg clockwise from north about the bull's-eye) kept free
	C.RunwayX, C.RunwayGap, C.RunwayLast = { 1992, 2008 }, 17, 5296
	local bull = SkydiveConfig.Land.Islet
	local pad2 = SkydiveConfig.Launch.Pads[2].pos
	local islet = { { x = C.Islet.x, z = C.Islet.z, look = C.Islet.look } }
	local more = {}
	for _, R in C.IsletRings do
		local n = math.floor(2 * math.pi * R / C.IsletGap)
		for k = 0, n - 1 do
			local b = k * 360 / n
			local x, z = bull.x + R * math.sin(math.rad(b)), bull.z - R * math.cos(math.rad(b))
			local street = b >= C.IsletStreet[1] and b <= C.IsletStreet[2]
			local nearPad = math.sqrt((x - pad2.X) ^ 2 + (z - pad2.Z) ^ 2) < C.IsletPad
			local nearOne = math.sqrt((x - C.Islet.x) ^ 2 + (z - C.Islet.z) ^ 2) < C.IsletOne
			if not street and not nearPad and not nearOne then
				local look = V3(bull.x - x, 0, bull.z - z).Unit
				table.insert(more, { x = x, z = z, look = look, d = math.sqrt((x - C.Islet.x) ^ 2 + (z - C.Islet.z) ^ 2) })
			end
		end
	end
	table.sort(more, function(a, b)
		return a.d < b.d
	end)
	for _, s in more do
		table.insert(islet, { x = s.x, z = s.z, look = s.look })
	end
	C.IsletSlots = islet
	local runway = { { x = C.Runway.x, z = C.Runway.z, look = C.Runway.look } }
	local z = C.Runway.z + C.RunwayGap
	while z <= C.RunwayLast do
		for _, x in C.RunwayX do
			table.insert(runway, { x = x, z = z, look = C.Runway.look })
		end
		z += C.RunwayGap
	end
	C.RunwaySlots = runway
end

-- THE SERVER'S JUDGE: Hz samples a second of each diver (the character's root, replicated by its own client). The first
-- Grace s after the bail the speed rules are off. Then: flat speed at most (the most the rules above give at that moment:
-- the canopy's SpeedForward, or Fall.Track + the launch's flat speed dying away; + a ring's boost for Rings.Boost.Window s
-- after one) x Slack + Extra; never climbing faster than Rise; over Window s at least MinSink down on average. Strikes
-- samples in a row breaking one = put back. MaxTime s at most a dive (the slowest honest one: the canopy on the brake from
-- the apex, 2,800 / 7 = 400 s). Rings are judged on the swept path between samples.
-- SKYDIVE 4 2026-11-27: MaxTime 480 -> 540. The slowest honest dive now: a full flare from 10,003 to OpenMaxY (8,600 / 55 =
-- 156 s, + a ring's lift 0.65 s each), then the canopy on the brake from 1,400 (1,400 / 7 = 200 s): about 390 s.
-- V5 2026-11-28 (design D10): MaxTime 540 -> 1500. The glider opens at any height now: the slowest honest dive is the glider
-- opened at the apex and braked all the way down: (10,003 - 25) / BrakeDown 7 + 25 / FlareDown 3 = 1,434 s (+ margin).
-- OpenSlack is gone (no height test on "open"). SwitchSlack = s the server's debounce on "open" / "cut" may be early by (the
-- client's 0.35 s Cooldown, measured on the server's clock: it must stay under the Cooldown).
SkydiveConfig.Judge = {
	Hz = 10, Grace = 1.2, Slack = 1.3, Extra = 25, Rise = 10, Window = 1.5, MinSink = 2, Strikes = 3, MaxTime = 1500,
	MaxGap = 1.0, -- s: a sample older than this starts a new path (no ring swept across a hitch)
	SwitchSlack = 0.1, -- V5 (was a local 0.4 in SkydiveService)
}

-- THE QUEST: JETT's LEAP OF FAITH, kind "skydive" (Missions.Config, its block MX SKYDIVE): a dive (from the intro, a launch
-- pad or the old bail-out), Need rings passed in that one dive, a landing on the islet, then (SKYDIVE 3) the player back in
-- their own car (or Intro.CarWait s after the landing). Its pay is the quest's own (Config: $9,000, repeats by
-- Config.Repeat); a ring pays nothing. Not in an arc.
-- SKYDIVE 4 2026-11-27 (contract V4 2.5): Need = A MAJORITY OF THE WHOLE COURSE, floor(n / 2) + 1 (45 rings: 23). Both of the
-- fork's lines are in n, though a dive takes one: the most one dive can pass is n - 4.
-- V5 2026-11-28 (design R7): Need = 20, a plain number (was floor(45 / 2) + 1 = 23); the same 20 is RING RUN's goal
-- (AdminAbuse/SkyConfig.Goal). At most the course's 45.
SkydiveConfig.Mission = { Id = "leapoffaith", Need = 20 }

-- V5 2026-11-28 (design D14): THE FREE DIVE. A driver who owns a glider and presses EXIT with the car IN THE AIR (nothing
-- solid within AirProbe studs under the chassis's centre; water counts as nothing) outside JumpZone, when nothing else refuses
-- (Services/SkydiveService:canBail), dives from there: the body put at the chassis's frame x Out (over the roof) with the
-- car's velocity + Up studs/s up; the car flies on as an empty car does. No rings, no quest, no event: the dive ends where it
-- touches down (or where the judge stops it). The world's bounds are the Map's WorldMin / WorldMax (x, z; y only below).
SkydiveConfig.Free = { AirProbe = 16, Out = V3(0, 4.7, -1), Up = 8 }

-- V5 2026-11-28 (design B15): THE BOUNCER'S KICK. 81_skydive_launch.lua lays ONE RaceLaunch zone "BounceZone" (Map.MXLand.
-- Skydive2.Bounce) at Centre, Size, its LookVector +Z (the way a car drives into the castle), with these as its attributes:
-- LaunchV = V (back north along the zone's arrow), LaunchU = U (up), LaunchTime 0, MaxAngle, MinSpeed, Kick = true, KickGap,
-- SoftLand, SoftAcc, Bounce = "castle". Controllers/RaceFeatureController (D) kicks the car at the plane and brakes its fall to
-- SoftLand; Controllers/BouncerController (D) squashes the castle on every client that sees a car of workspace.Cars within
-- SeeNear of the castle's front climb at SeeRise or more, once per castle per Again s. Numbers: tools/v5_data/v5_bounce_sim.py.
SkydiveConfig.Bounce = {
	Centre = V3(2000, 425.4, 5361.2), -- the zone's middle: the castle's front face (Intro.Bouncer's footprint's near edge)
	Size = V3(30, 10, 6),
	V = -30, U = 250, MinSpeed = 30, MaxAngle = 55, KickGap = 0.3, SoftLand = 18, SoftAcc = 1260,
	SeeNear = 45, SeeRise = 150, Again = 1.5,
}

-- V5 2026-11-28 (design D13 / F18; the rows: reports/V5_sounds.md). THE SOUNDS of the dive, the bouncer and the films, by name:
-- { id, volume, pitch, loop, start } (start = the s the sound is played from). EVERY ID IS 0 HERE: the coordinator finds,
-- measures and fills them. A row with id 0 plays NOTHING and nothing breaks (Shared/SkySfx: no sound, no warning; the films
-- fall back to today's CineSounds row while the id is 0: Shared/SkydiveIntro.SoundRows). Every volume / pitch is a guess to be
-- set by ear.
local function sfx(volume: number, loop: boolean): any
	return { id = 0, volume = volume, pitch = 1, loop = loop, start = 0 }
end
SkydiveConfig.Sfx = {
	-- the dive (the diver's own client)
	windFall = sfx(0.6, true), -- free fall's roar; volume 0.25 + 0.75 x speed / 176
	windCanopy = sfx(0.45, true), -- the softer wind under a glider
	flutter = sfx(0.5, true), -- the canopy's fabric flutter
	gliderOpen = sfx(0.9, false), -- the WHUMP of the glider catching air
	gliderClose = sfx(0.7, false), -- the glider let go
	ringSoft = sfx(0.7, false), -- big / easy / breakout / canopy rings
	ringSharp = sfx(0.7, false), -- slalom / hard / gate / gap / mover rings
	ringChain = sfx(0.6, false), -- the chain's blip
	cloudBand = sfx(0.6, false), -- once per pass through the cloud deck's white-out
	landSoft = sfx(0.8, false), -- a glider's touch-down
	landThud = sfx(0.8, false), -- a free-fall touch-down
	targetSting = sfx(0.8, false), -- LAND IN TARGET
	-- the bouncer (every client that sees a bounce; the film's shot C too)
	castleBoing = sfx(1.0, false),
	castleAir = sfx(0.6, false),
	whooshUp = sfx(0.9, false),
	airBrake = sfx(0.7, false), -- the soft landing's brake starts (the driver's own client)
	bounceLand = sfx(0.8, false), -- the bounce's touch-down (the driver's own client)
	-- the films (CineAudio's rows, 2D)
	vestRustle = sfx(0.8, false),
	strapClick = sfx(1.0, false),
	strapTug = sfx(0.8, false),
	footstep = sfx(0.7, false),
	doorOpen = sfx(0.9, false),
	doorClose = sfx(1.0, false),
	seatSettle = sfx(0.7, false),
	engineStart = sfx(0.9, false),
	revRun = sfx(1.0, false),
	brakeStop = sfx(0.8, false),
	windSky = sfx(0.5, true),
	holdSting = sfx(0.7, false),
}

-- V5 2026-11-28: THE IDS (the coordinator: each chosen by its library description, then measured in Studio with
-- AudioPlayer:GetWaveformAsync: length, where its hit starts, its level; NOBODY HAS LISTENED TO ANY OF THEM). All are Roblox's
-- licensed Pro Sound Effects audio (they load in any experience). start = where its hit begins in the file; volume = set from
-- its measured level. Rows left at id 0: ringChain (the game's boost sound plays), engineStart / holdSting (nothing: the
-- library has no electric start and no short sting), windSky (its only candidate is 50 dB down: today's film wind plays).
-- A swap is one line; candidates and runners-up: [update 2 tree/map-expansion/reports/V5_sound_ids.md.
-- V5 ROUND 2 2026-11-28 (the user, playing it): the hoops keep the game's own sound; the wind and the bouncer are LOUDER (the
-- first levels were set from the files alone and came out far under the game's other sounds).
local function fill(name: string, id: number, start: number, volume: number, pitch: number?)
	local r = SkydiveConfig.Sfx[name]
	r.id, r.start, r.volume = id, start, volume
	if pitch then
		r.pitch = pitch
	end
end
fill("windFall", 9120610106, 0, 2.2) -- "Water Wake Constant 1": airy rushing, hissing roar, deep rumbling wind; 27 s, steady
fill("windCanopy", 9120610370, 0, 1.2) -- "Water Wake Constant 2": the same without the deep rumble; 29.6 s, steady
fill("flutter", 9113716663, 1.5, 2.5) -- "Cape Flap Parachute Movement 1": large canvas rustle; 9.5 s, quiet, its first 1.45 s silent
fill("gliderOpen", 9120771434, 0.05, 1.6) -- "Wing Flaps 23": big whomping impacts (two, 0.1 and 0.75 s in)
fill("gliderClose", 9119032981, 0.6, 2.4) -- "Shake Fabric 2": a cloth rustle 0.65 s in
-- (V5 ROUND 2: ringSoft stays at id 0: the user, playing it: "no need to change the hoop sfx": the game's boost sound as before; it was fill("ringSoft", 9125635430, 0.2, 0.5))
-- (V5 ROUND 2: ringSharp stays at id 0: the user, playing it: "no need to change the hoop sfx": the game's boost sound as before; it was fill("ringSharp", 9114159111, 0.2, 0.7))
fill("cloudBand", 9113079624, 0.4, 1.4) -- "Airy Pass By Fast Breathing Rush Of Air 4"
fill("landSoft", 9114523358, 0, 2.2) -- "Foot Stomp 4": steps (a carpeted floor)
fill("landThud", 9113469292, 0.2, 1.4) -- "Body Fall 1": into sand, no voice
fill("targetSting", 9125635430, 0.2, 0.8, 1.25) -- (ringSoft's chime, higher: the library's only win sting is 13 s of game-show music)
fill("castleBoing", 7043834737, 0, 1.5) -- "Bounce/Spring Effect": THE USER'S PICK (2026-11-28: "7043834737 and 123922570136163 for bounce animation, just need their audios leveled better"); 1.33 s, loud in the file (RMS 0.34). Was Pro Sound Effects 9120068050 at pitch 0.75
fill("castleAir", 123922570136163, 0, 10) -- "BouncePad": THE USER'S PICK; 0.85 s and 22 dB quieter in the file (RMS 0.026): the most a Sound can give (10) leaves it about 6 dB under the spring. Was 9117718091
fill("whooshUp", 9113067441, 0.8, 3) -- "Air Fingers Short Swooshing Bursts Sucking 2": a swelling swoosh 0.85 s in
fill("airBrake", 9120010568, 0, 1.8) -- "Thruster Blast 23" (the film's own thruster row): the jets catching the fall
fill("bounceLand", 9113969124, 0.3, 1.8) -- "Creaks And Squeaks 6": a heavy car creak
fill("vestRustle", 9114884572, 0.5, 0.9) -- "Jacket Movement 1"
fill("strapClick", 9126028257, 1.2, 1.6) -- "Switch Hard Plastic Wall Type Sharp And Defined 9": one crisp click 1.25 s in
fill("strapTug", 9121003155, 0.4, 1.3) -- "Zipper Fly On Jeans Mostly Slow Zips Cu 3"
fill("footstep", 9114523345, 0, 1.6) -- "Foot Stomp 3": one step (a carpeted floor: no asphalt step in the library)
fill("doorOpen", 9113016078, 0.5, 5) -- "2007 Dodge Charger 16": the door's latch 0.55 s in (a very quiet file)
fill("doorClose", 9113021290, 0.6, 0.8) -- "2007 Dodge Charger Passenger Door 9": the slam 0.65 s in
fill("seatSettle", 9120393514, 2.6, 0.6) -- "Vehicle Seat 7": its thump 2.65 s in
fill("revRun", 9114239752, 1.35, 0.9) -- "Electric Car Pass By Airy Whirring Whine 10" (the film's own elecPass row): the Roadster's whine
fill("brakeStop", 9120397746, 0.2, 0.6) -- "Vehicle Skid In Fast Long Skid Stop Cu 1": tyres squealing to a stop

-- THE PUT-BACK's fade: Missions.Rules.Fall's (MissionHud draws it from Net "Mission" "fall"); Retry s if the car can't go
-- down at once.
SkydiveConfig.PutBack = { Retry = 0.4, Tries = 3 }

-- STREAMING (SKYDIVE 2): the place streams 1,024 studs round the player's body; 2,800 up nothing of the islet, the sea or
-- the sky city would be there to look at. While a ride or a dive is above FocusBelow the server points the player's
-- ReplicationFocus at an unseen part at Focus (between the islet and the rock), so that ground is on the client; below it
-- the focus is the body again. (The car is a Persistent model and the character is its own client's: neither needs the
-- focus. The rings are Persistent models: 81_skydive_launch.lua.) false = off.
-- SKYDIVE 3 / 4: the far focus is the intro's HOLD's only (never on a flying body: SkydiveService); a dive asks for the ground
-- round Focus and the islet ONCE, when the diver first comes under Sky.Band.top (SKYDIVE 4: up in the sky stage nothing of
-- the ground is wanted on the client).
SkydiveConfig.Stream = { Enabled = true, Focus = V3(2200, 150, 3950), FocusBelow = 900 }

-- THE CAMERA (SKYDIVE 2, item 10: Controllers/SkydiveCamController; the maths: Shared/SkydiveView). One orbit camera for
-- the whole thing, written after the game's own cameras each frame and never changing the camera's type or subject: when
-- it stops, the driving camera or Roblox's is simply there again. The player turns it (right mouse drag, a finger on open
-- screen, the right stick: Yaw / Pitch limits); the code only keeps the car or the body framed (it never turns toward a
-- ring or the islet). Per phase: Dist studs from the subject, Pitch the resting look (deg, - = looking down), Fov, and
-- Follow = the view's yaw follows the subject's heading (the car, the canopy) or stays where the player left it (the
-- fall: the steering is camera-relative). Blend s to ease from one phase's numbers to the next's (and the subject from the
-- car to the body: no cut). FovSpeed = + deg at Fall.Down x DiveMul; Shake = studs of wind shake at that speed, at ShakeHz.
SkydiveConfig.Camera = {
	Ascent = { Dist = 34, Pitch = -24, Fov = 78, Follow = true, Up = 3 },
	Fall = { Dist = 17, Pitch = -58, Fov = 72, Follow = false, Up = 1.5 },
	Canopy = { Dist = 26, Pitch = -22, Fov = 68, Follow = true, Up = 5 },
	Land = { Dist = 15, Pitch = -6, Fov = 64, Follow = true, Up = 2.5, Time = 1.6 },
	Blend = 0.7, Out = 0.5, -- s between phases; s to hand back to the game's camera
	FovSpeed = 16, Shake = 0.28, ShakeHz = 11, ShakeFrom = 0.75, -- (shake from this share of the top speed up)
	PitchMin = -85, PitchMax = 35, Return = 1.5, ReturnRate = 3, -- (Follow phases: the turn eases back after Return s)
	Mouse = 0.006, Touch = 0.008, Stick = 2.4, -- rad per pixel / rad per s
}

-- THE LOOK (each client draws every diver near it: Controllers/SkydiveController; the body's angles: Shared/SkydiveView)
SkydiveConfig.Look = {
	DrawWithin = 700, -- studs from the camera: other divers' pose, canopy and trails
	-- the canopy: Cells boxes on an arc of radius ArcR over the root (Up studs), Span degrees wide, each Chord x Thick x
	-- Depth; Lines beams to the shoulders; colours: the car's paint (attribute SkyPaint; a galaxy paint or none = Red) in
	-- turn with White; it unfolds over Open s and sways Sway deg with the turns
	Canopy = { Cells = 9, ArcR = 10, Up = 11, Span = 120, Chord = 2.6, Thick = 0.35, Depth = 8, Open = 0.5, Sway = 14 },
	Red = Color3.fromRGB(214, 52, 48), White = Color3.fromRGB(240, 240, 236), Line = Color3.fromRGB(40, 40, 44),
	-- TRAILS (item 6; all on the watching client, nothing replicated): Hands / Feet = Trail ribbons from the wrists and
	-- ankles in free fall (from MinSpeed studs/s; Life s long), Streaks = wind streaks rushing up past the body (a
	-- ParticleEmitter, Rate at the top speed), Ribbon = two soft ribbons from the canopy's tips, Burst = particles thrown by
	-- a ring pass. LowOff: Streaks and Burst off on graphics level 1-3 (the ribbons are a few quads: kept).
	Trails = {
		MinSpeed = 55, Life = 0.55, Width = 0.5, Color = Color3.fromRGB(235, 245, 255),
		Streaks = { Rate = 55, Life = 0.4, Speed = 10, Size = 0.22, Spread = 9 },
		Ribbon = { Life = 1.6, Width = 0.9, Transparency = 0.55 },
		Burst = { Count = 26, Speed = 46, Life = 0.5, Color = Color3.fromRGB(95, 227, 255) },
		LowOff = 3,
	},
}

-- THE HUD (item 4: UI/SkydiveHud). At a pad: the arming ring (and the parachute's card). On the ascent and in the dive: the
-- height over the sea (the game's metre: 2.5 studs). In the dive: the controls as glyphs for the device in use, the SWITCH
-- button, the target's marker (on the islet when it is on screen, an arrow at the screen's edge when it is not, its
-- distance). The first dive ever: a word beside each glyph; later: the glyphs alone. The end: the bull's-eye distance and
-- the score, for EndHold s.
SkydiveConfig.Hud = { StudsPerM = 2.5, Text = 26, PhoneText = 20, EndHold = 4.5, EdgePad = 46, Switch = 76, PhoneSwitch = 64 }

return SkydiveConfig
