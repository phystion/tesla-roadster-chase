--!strict
-- SkydiveConfig (SKYDIVE 2026-11-22, contract V; REWORKED: SKYDIVE 2 2026-11-23, contract V2: [update 2 tree/map-expansion/
-- contracts/V2_skydive_overhaul.md): every number of CLOUD NINE's PARACHUTE and SKYDIVE in one place. Data only; the rules that
-- read it are Shared/Skydive (pure functions) and Shared/SkydiveView (the camera's and the body's maths), used by
-- Services/SkydiveService, Controllers/SkydiveController, Controllers/SkydiveCamController, UI/SkydiveHud, Services/
-- MissionService's kind "skydive", the map builder 81_skydive_launch.lua and tools/v2_skydive_sim.luau.
--
-- THE IDEA NOW (the user, 2026-11-23, after playing the first one: "overall the skydiving was very poor"; "you cant first off
-- tell how to do it, and then you cant move much if skydiving. music raido should follow. add trail vfx for it, and make it so
-- you can change from diving to parachute"; "make it so you fly up in the roadster your roadster super high and then sky dive
-- off it"; "automatically start skydiving off it so dont make player leave car to do it"; "add a camera script + animation
-- for the skydiving"; "the rings shouldnt give you movey just boost you in the air like a speed boost"):
--   * A LAUNCH PAD on Cloud Nine's runway and one on the landing islet. Stop your car on one for Launch.Arm.Time s (a ring
--     fills): the Roadster takes off by itself, jets lit, and climbs in Launch.Time s to the APEX, 2,800 studs over the sea. At
--     the top the dive starts by itself: you tumble out forward, the car flies on a moment and is gone.
--   * FREE FALL you really steer: forward = dive (faster down, forward), back = flare (slower), left / right = track (a 45
--     degree glide path across the ground). One control opens the canopy and, pressed again, cuts it away back to free fall.
--   * RINGS in stacks down the fall: each gives a speed boost in the air (never cash). The islet below is the target; the car
--     waits there beside the second launch pad.
-- The old way in still works: EXIT in the air inside the JUMP ZONE off the runway's end.
-- Positions are world studs; "north" is -Z, "east" +X (Cloud Nine: centre (2000, 4700), streets at 420, the runway due SOUTH
-- of the city from z 5,100 to 5,400, the islet NORTH of it at (2260, 3300)).
local V3 = Vector3.new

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
SkydiveConfig.Shop = {
	Price = 25000,
	OfferId = "skydive_chute", -- never a mission id (MissionAccept carries it)
	Npc = "jett",
	Title = "PARACHUTE", -- the card's title
	Icon = "m_cloudring", -- the card's icon (a MapIcons glyph)
	Convo = "jett_sell", -- his lines before the card (Missions.Config.Convos)
	StartsQuest = true, -- the purchase at JETT also starts LEAP OF FAITH when it can start (one conversation)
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
	Apex = V3(2650, 2800, 3900), -- over open sea north-east of the rock: 2,800 over the islet's top, 716 flat from it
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
SkydiveConfig.Intro = {
	Cuts = { full = 17.0, run = 9.0, bounce = 7.0, jets = 6.0 },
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

-- THE DIVE AREA: a dive must stay in this box; out of it = put back. SKYDIVE 2: its top is over the apex (was 660): this,
-- not the world's bounds (y 960: cars only, and never for a car on the ascent), is the diver's ceiling.
SkydiveConfig.Area = { min = V3(1150, -40, 2750), max = V3(3400, 3200, 6450) }

-- FREE FALL (SKYDIVE 2: "you cant move much"). The move control, camera-relative as on foot:
--   forward = DIVE: the sink grows to Down x DiveMul and the body goes forward at up to Forward;
--   back    = FLARE: the sink falls to Down x FlareMul (and a slow drift back, Back);
--   left / right = TRACK: up to Track across (= Down: a 45 degree glide path at a neutral sink).
-- The vertical speed eases over TauV s, the steering over TauSteer s; what the body carried out of the car (Coast) dies away
-- over TauCoast s. Facing: along its flat velocity. (Was: 55 down, 40 across, nothing else.)
SkydiveConfig.Fall = { Down = 80, DiveMul = 1.6, FlareMul = 0.55, Track = 80, Forward = 80, Back = 25, TauV = 0.7, TauCoast = 3, TauSteer = 0.6 }

-- THE CANOPY. THE SWITCH (one control: UI/SkydiveHud's button, Space, gamepad A) opens it and, pressed again, cuts it away
-- back to free fall: not within Cooldown s of the last switch, never a cut-away below CutMinY; below AutoOpenY it opens by
-- itself and stays ("nobody dies of forgetting"). It flies along its heading at Forward, sinking Down; left / right turns it
-- (Turn deg/s at full stick); forward = SPEED UP (SpeedForward along, SpeedDown down), back = BRAKE (BrakeForward,
-- BrakeDown); within FlareH of the surface under it (the islet's top or the sea) a pulled brake is THE FLARE (FlareForward,
-- FlareDown: a soft touch-down). The velocity eases to all that over Tau s (the opening's jolt).
-- SKYDIVE 2 numbers: the fall is 2,800 now, and a canopy that sinks 4.5 would hang ten minutes from the top: 9 (8.9 : 1).
SkydiveConfig.Canopy = {
	Forward = 80, Down = 9, SpeedForward = 110, SpeedDown = 22, BrakeForward = 34, BrakeDown = 7,
	FlareH = 25, FlareForward = 20, FlareDown = 3,
	Turn = 70, Tau = 0.6,
	AutoOpenY = 220, -- (world Y; the sea is at -3): from a 128 studs/s dive the canopy is flying by about y 130
	CutMinY = 400, -- no cut-away below this
	Cooldown = 1.5, -- s between two switches
	Bank = 25, -- deg the body swings into a full-rate turn (looks only)
	Dead = 0.12, -- a stick share under this does nothing
}

-- THE RINGS (SKYDIVE 2: "the rings shouldnt give you movey just boost you in the air like a speed boost"). Each ring: its
-- centre and the way through it (`face`); a pass = the body's path crosses its plane within Radius + Slack; each counts once
-- a dive, in any order. A pass pays NOTHING and scores nothing: it BOOSTS (Boost: free fall = FallSpeed more along the
-- body's heading, dying over FallTau, and FallLift less sink, dying over LiftTau; under the canopy = CanopySpeed more
-- forward over CanopyTau). The count is kept for JETT's quest (Mission.Need = 10 of the 18: a majority).
-- SKYDIVE 3 2026-11-26 (contract V3 5: "go through majority of the loops"): THE COURSE RE-LAID. SKYDIVE 2's five stacks of
-- three were laid so that ONE ring a stack was easy (its sim's easy dive passed 8 of 18): ten could not be asked of anyone.
-- Now the fifteen free-fall rings are ONE WINDING LINE down the fall (Course.Fall rings, lying flat, fallen through):
-- the first Course.Lead studs on from the apex along the dive's start way (Skydive.courseDir), each Course.Drop under the
-- last and Course.Step on across, the line turning Course.Turn degrees to the left at each ring (a hook that starts
-- north-north-east and bends round toward the islet). Each ring is in reach of the one before for a player 0.35 s late at
-- 70 % stick, and a player who misses one catches the line again (tools/v3_skydive_sim.luau: three autopilots). Then three
-- upright rings on a circle round the islet (Course.Canopy: bearing deg clockwise from north about the bull's-eye, radius,
-- height), flown through under the canopy, each facing along the circle (anticlockwise seen from above), their heights
-- dropping about 0.14 a stud flown (the plain glide is 0.11, the sped-up 0.2: a fair glide from one to the next), all on
-- the islet's east side (its west is the islet's street and the road on piers). The boost in free fall is FallSpeed 45
-- (was 70: on a line whose rings are 40 studs apart a 70 push threw the body past the next ring). To re-place a ring:
-- the numbers here, tools/v3_skydive_sim.luau, then 81_skydive_launch.lua "apply".
SkydiveConfig.Course = {
	Fall = 15, Lead = 90, Top = 2600, Drop = 140, Step = 40, Turn = 12,
	Islet = V3(2260, 0, 3300), -- (= Land.Islet's x / z: the canopy circle's centre)
	Canopy = { { bearing = 110, r = 260, y = 160 }, { bearing = 40, r = 260, y = 118 }, { bearing = 340, r = 260, y = 82 } },
}
local function course(): { any }
	local L, C = SkydiveConfig.Launch, SkydiveConfig.Course
	local apex = L.Apex
	local d = V3(apex.X - L.Pads[1].pos.X, 0, apex.Z - L.Pads[1].pos.Z).Unit -- the dive's start way (Skydive.courseDir)
	local p = V3(apex.X, 0, apex.Z) + d * C.Lead
	local out = {}
	local DOWN = V3(0, -1, 0)
	local a = math.rad(-C.Turn) -- (negative = to the left, the sense Skydive.rotate turns)
	local ca, sa = math.cos(a), math.sin(a)
	for i = 1, C.Fall do
		table.insert(out, { pos = V3(p.X, C.Top - (i - 1) * C.Drop, p.Z), face = DOWN, stack = 1 })
		d = V3(d.X * ca - d.Z * sa, 0, d.X * sa + d.Z * ca)
		p += d * C.Step
	end
	for _, row in C.Canopy do
		local b = math.rad(row.bearing)
		local at = C.Islet + V3(row.r * math.sin(b), 0, -row.r * math.cos(b))
		table.insert(out, { pos = V3(at.X, row.y, at.Z), face = V3(-math.cos(b), 0, -math.sin(b)), stack = 2 })
	end
	return out
end
SkydiveConfig.Rings = {
	Radius = 32, Slack = 2,
	From = V3(2650, 2800, 3900), -- the apex (a ring with no face of its own faces along the course)
	To = V3(2260, 0.4, 3300), -- the islet's bull's-eye
	List = course(), -- (stack: 1 = the free-fall line, 2 = the canopy's three)
	Boost = { FallSpeed = 45, FallTau = 1.2, FallLift = 45, LiftTau = 0.8, CanopySpeed = 60, CanopyTau = 1.5, Window = 3.5 },
}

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

-- THE SERVER'S JUDGE: Hz samples a second of each diver (the character's root, replicated by its own client). The first
-- Grace s after the bail the speed rules are off. Then: flat speed at most (the most the rules above give at that moment:
-- the canopy's SpeedForward, or Fall.Track + the launch's flat speed dying away; + a ring's boost for Rings.Boost.Window s
-- after one) x Slack + Extra; never climbing faster than Rise; over Window s at least MinSink down on average. Strikes
-- samples in a row breaking one = put back. MaxTime s at most a dive (the slowest honest one: the canopy on the brake from
-- the apex, 2,800 / 7 = 400 s). Rings are judged on the swept path between samples.
SkydiveConfig.Judge = {
	Hz = 10, Grace = 1.2, Slack = 1.3, Extra = 25, Rise = 10, Window = 1.5, MinSink = 2, Strikes = 3, MaxTime = 480,
	MaxGap = 1.0, -- s: a sample older than this starts a new path (no ring swept across a hitch)
}

-- THE QUEST: JETT's LEAP OF FAITH, kind "skydive" (Missions.Config, its block MX SKYDIVE): a dive (from the intro, a launch
-- pad or the old bail-out), Need rings passed in that one dive, a landing on the islet, then (SKYDIVE 3) the player back in
-- their own car (or Intro.CarWait s after the landing). Its pay is the quest's own (Config: $9,000, repeats by
-- Config.Repeat); a ring pays nothing. Not in an arc.
SkydiveConfig.Mission = { Id = "leapoffaith", Need = 10 } -- SKYDIVE 3: a MAJORITY of the 18 (was 6)

-- THE PUT-BACK's fade: Missions.Rules.Fall's (MissionHud draws it from Net "Mission" "fall"); Retry s if the car can't go
-- down at once.
SkydiveConfig.PutBack = { Retry = 0.4, Tries = 3 }

-- STREAMING (SKYDIVE 2): the place streams 1,024 studs round the player's body; 2,800 up nothing of the islet, the sea or
-- the sky city would be there to look at. While a ride or a dive is above FocusBelow the server points the player's
-- ReplicationFocus at an unseen part at Focus (between the islet and the rock), so that ground is on the client; below it
-- the focus is the body again. (The car is a Persistent model and the character is its own client's: neither needs the
-- focus. The rings are Persistent models: 81_skydive_launch.lua.) false = off.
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
