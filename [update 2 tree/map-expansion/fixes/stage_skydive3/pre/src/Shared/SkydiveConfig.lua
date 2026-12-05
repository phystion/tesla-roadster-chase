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
SkydiveConfig.Enabled = false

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
		{ id = "airfield", pos = V3(2000, 420.4, 5250), r = 11 }, -- on the jump runway's centre line, 150 before its end
		{ id = "islet", pos = V3(2228, 0.4, 3238), r = 11 }, -- on the islet's flat top, 70 from the bull's-eye: go again
	},
	Apex = V3(2650, 2800, 3900), -- over open sea north-east of the rock: 2,800 over the islet's top, 716 flat from it
	Time = 12, -- s pad to apex (contract: 10 .. 14)
	Hold = 0.12, -- share of Time before the flat way begins (straight up first: clear of everything round the pad)
	EndSpeed = 30, -- studs/s flat at the apex (what the tumble out carries)
	Arm = { Time = 1.0, Still = 4, Up = 9 },
	Steer = 60, SteerTau = 0.5, -- the driver's light steer: studs either side of the line, eased
	OffsetTime = 3, -- s over which where the car really stood on the pad fades into the line
	Kp = 36, Kd = 12, MaxAcc = 700, -- the client's hold on the line (studs/s^2 per stud / per stud/s; the cap)
	Corridor = 170, Strikes = 8, -- the server: studs off the timetable (the steer, lag at 350 studs/s), samples in a row
	Late = 1.5, -- s past Time the server still waits for the car near the apex before it calls the ride off
	Tumble = 0.9, -- s of forward tumble out of the car
	Linger = 1.0, -- s the car flies on after the driver is out, then it is taken away
	Out = V3(0, 3.2, -1), -- chassis space: where the driver appears (over the roof, a little ahead)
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
-- body's heading, dying over FallTau, and FallLift less sink, dying over LiftTau, so the next ring of the stack is in reach;
-- under the canopy = CanopySpeed more forward over CanopyTau). The count is kept only for JETT's quest (Mission.Need).
-- The layout: five STACKS down the fall (rows 1-15: three rings each, lying flat, fallen through; the stack's rings step
-- down and across, so one is easy, two take a hard track and all three need the boosts), then three upright rings round
-- the islet's east side flown through under the canopy (16-18). Every ring is over open sea, 400+ from the road and the
-- rock. To re-place one: its row here, tools/v2_skydive_sim.luau, then 81_skydive_launch.lua "apply".
local function stacks(): { any }
	local out = {}
	local apex, last = V3(2650, 0, 3900), V3(2330, 0, 3380) -- the stacks' line on the sea: from under the apex toward the islet
	local along = (last - apex).Unit
	local across = V3(-along.Z, 0, along.X)
	local DOWN = V3(0, -1, 0)
	for i = 1, 5 do
		local c = apex + (last - apex) * (i / 6)
		local y = 2800 - 400 * i
		local side = if i % 2 == 1 then 1 else -1 -- the stacks lean left and right in turn
		table.insert(out, { pos = V3(c.X, y + 70, c.Z) - across * (150 * side), face = DOWN, stack = i })
		table.insert(out, { pos = V3(c.X, y - 30, c.Z), face = DOWN, stack = i })
		table.insert(out, { pos = V3(c.X, y - 130, c.Z) + across * (150 * side), face = DOWN, stack = i })
	end
	-- round the islet (centre (2260, 3300)), radius 260, anticlockwise seen from above: south-south-east, east, north-north-east
	table.insert(out, { pos = V3(2390, 300, 3525), face = V3(0.866, 0, -0.5), stack = 6 })
	table.insert(out, { pos = V3(2520, 205, 3300), face = V3(0, 0, -1), stack = 6 })
	table.insert(out, { pos = V3(2390, 120, 3075), face = V3(-0.866, 0, -0.5), stack = 6 })
	return out
end
SkydiveConfig.Rings = {
	Radius = 32, Slack = 2,
	From = V3(2650, 2800, 3900), -- the apex (a ring with no face of its own faces along the course)
	To = V3(2260, 0.4, 3300), -- the islet's bull's-eye
	List = stacks(),
	Boost = { FallSpeed = 70, FallTau = 1.2, FallLift = 45, LiftTau = 0.8, CanopySpeed = 60, CanopyTau = 1.5, Window = 3.5 },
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

-- THE QUEST: JETT's LEAP OF FAITH, kind "skydive" (Missions.Config, its block MX SKYDIVE): a dive (from a launch pad or the
-- old bail-out), Need rings passed, a landing on the islet. Its pay is the quest's own (Config: $9,000, repeats by
-- Config.Repeat); a ring pays nothing. Not in an arc.
SkydiveConfig.Mission = { Id = "leapoffaith", Need = 6 }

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
