--!strict
-- SkydiveConfig (SKYDIVE 2026-11-22, contract V: [update 2 tree/map-expansion/contracts/V_parachute_skydive.md): every number
-- of CLOUD NINE's PARACHUTE and SKYDIVE in one place. Data only; the rules that read it are Shared/Skydive (pure functions,
-- used by Services/SkydiveService, Controllers/SkydiveController, UI/SkydiveHud, Services/MissionService's kind "skydive",
-- the map builder 31_skyshop.lua and checks/skydive_sim.lua).
--
-- THE IDEA (the user, 2026-11-21: "add a place where you can buy a parachute, and then using that parachute have a mission
-- where the player can fly into the sky starting from a really high altitude, and sky dive from their car"; asked how:
-- "Jump out, fall on foot"): JETT sells a parachute once at his kiosk on Cloud Nine; with it, the EXIT control in the air
-- inside the JUMP ZONE (off the runway's end) bails out: the car is taken away, the player free-falls as the character,
-- steers through rings round the floating rock, opens the canopy with JUMP (or it opens by itself at AutoOpenY), glides
-- and lands on the islet, where the car then waits. The sea or anything else = a fade and back at the runway's head in the
-- car. Positions are world studs; "north" is -Z, "east" +X (Cloud Nine: centre (2000, 4700), streets at 420, the runway due
-- SOUTH of the city from z 5,100 to 5,400, the islet NORTH of it at (2260, 3300)).
local V3 = Vector3.new

local SkydiveConfig = {}

-- Off switch: false = no bail-out (EXIT works as everywhere), no dives, no sale; the kiosk and rings still stand.
SkydiveConfig.Enabled = true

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

-- THE SHOP (PS 1, 2): JETT's kiosk on the lot x 2,046 .. 2,106, z 4,660 .. 4,720 (31_skyshop.lua builds it). The parachute is
-- bought ONCE for cash from JETT's talk card: his first talk while you have none is the sale (OfferId is the card's id; its
-- ACCEPT buys it, MissionService -> SkydiveService:buy) and, bought, starts his quest at once (one conversation: the user's
-- rule "dont make it so players have to talk twice"). No Robux, no pass, not in crates.
SkydiveConfig.Shop = {
	Price = 25000,
	OfferId = "skydive_chute", -- never a mission id (MissionAccept carries it)
	Npc = "jett",
	Title = "PARACHUTE", -- the card's title
	Icon = "m_cloudring", -- the card's icon (a MapIcons glyph)
	Convo = "jett_sell", -- his lines before the card (Missions.Config.Convos)
	StartsQuest = true, -- the purchase also starts LEAP OF FAITH when it can start (one conversation)
	Lot = { x0 = 2046, x1 = 2106, z0 = 4660, z1 = 4720, ground = 419.8 },
}

-- THE JUMP ZONE (PS 3): EXIT bails out with a parachute owned while the car's centre is in this box and the car is off the
-- ground (nothing solid within AirProbe studs under it). South of the runway's end; the road's south side passes under it
-- at y ~223 (r 727 .. 793 = z 5,427 .. 5,493), which is why its floor is 150 and why a car still over that deck at under
-- 223 + AirProbe counts as on the ground there.
-- (Its top, 600, is over the contract's 520: a car can FLY up from the runway's end, and an owner bailing out of one up there
-- should get the dive, not a plain exit into the sea.)
SkydiveConfig.JumpZone = { min = V3(1850, 150, 5380), max = V3(2150, 600, 6200), AirProbe = 12 }

-- THE DIVE AREA: a dive must stay in this box; out of it = put back (no gliding to the mainland, the city or anywhere the
-- course never goes). It holds the course round the rock's east side and the islet with room either side.
SkydiveConfig.Area = { min = V3(1150, -40, 2950), max = V3(3400, 660, 6450) }

-- FREE FALL (contract: "about 55 studs/s down, about 40 across"): the character spread-eagled, falling toward Down (its
-- vertical speed easing over TauV s). Its flat velocity is two parts: what it carried out of the car (Coast: the car's
-- flat velocity at the bail, dying away over TauCoast s, so a fast car throws you a long way out) plus its own steering
-- (Steer: easing over TauSteer s toward the move control, camera-relative as on foot, x Across). Facing: along its flat
-- velocity.
SkydiveConfig.Fall = { Down = 55, Across = 40, TauV = 0.7, TauCoast = 3, TauSteer = 0.6 }

-- THE CANOPY (contract: "about 14 down, 75 forward, steered left / right"): JUMP opens it (or, below AutoOpenY, it opens by
-- itself: "nobody dies of forgetting"). It flies along its heading at Forward, sinking at Down; the move control's left /
-- right turns it (up to Turn deg/s at full stick, the way the stick points on the screen); pulling back brakes (at full
-- back: BrakeForward along, BrakeDown down: a steep way to lose height on line); the velocity eases to that over Tau s
-- (the opening's jolt). MY NUMBERS, NOT THE CONTRACT'S (reports/V.md, choice 12): the way from the runway round the rock's
-- east side to the islet is ~3,000 studs and the runway 420 up; at 14 down / 75 along (5.4 : 1) a canopy opened at once
-- covers ~2,200 and nobody could reach the islet; at 4.5 down / 80 along (17.8 : 1) a canopy opened after the two
-- free-fall rings (~310 up) still reaches it with height to spare, and the brake burns what is left over.
SkydiveConfig.Canopy = {
	Forward = 80, Down = 4.5, BrakeForward = 32, BrakeDown = 11, Turn = 70, Tau = 0.6,
	AutoOpenY = 90, -- (world Y; the sea is at -3)
	Bank = 25, -- deg the body leans into a full-rate turn (looks only)
	Dead = 0.12, -- a stick share under this does nothing
}

-- THE COURSE (PS 4): rings in the air from the jump zone EAST round the rock and NORTH to the islet (any order counts, each
-- once; the quest needs Mission.Need of them). Each ring: its centre; it faces along the course (from the ring before to the
-- ring after: Skydive.rings; ring 1 from Rings.From, the last toward Rings.To) unless its row gives its own `face` (the
-- free-fall rings face the way a body falls through them). Radius = inner radius; a pass = the body's path crosses its
-- plane within Radius + Slack. Rings 1-2 are fallen through (the free fall); 3-10 are flown through under the canopy.
-- Clearances, measured by checks/skydive_sim.lua: every ring 120+ from the road's deck, the rock, the bend, the spur and
-- each other; 3-10 also 120+ from the cables' zone (r < 800 under y 400); 1-2 hang over the road's south side, 120+ over
-- its deck but nearer that zone (the cables are slender, not solid, and none stands outside r 760: a free fall off the
-- runway can't reach r 920 before it is down near y 300). To re-place a ring: change its row here, run the sim, then
-- 31_skyshop.lua "apply", which stands the rings where this list says.
SkydiveConfig.Rings = {
	Radius = 28, Slack = 2,
	From = V3(2000, 420, 5400), -- the runway's end (a ring 1 with no face of its own faces from here)
	To = V3(2260, 0.4, 3300), -- the islet's bull's-eye (the last ring faces toward it)
	List = {
		{ pos = V3(2000, 340, 5622), face = V3(0, -0.55, 0.83) }, -- 1  fallen through, straight off the runway
		{ pos = V3(2040, 275, 5716), face = V3(0.3, -0.65, 0.7) }, -- 2  fallen through: the canopy opens after it
		-- 3-10: on bearings 160 .. 45 deg about the centre at r 950 .. 1000, each lower than the one before by its flat way /
		-- (0.8 x the canopy's best glide), so a perfect flyer has a fifth of its height to spare on every leg
		{ pos = V3(2342, 225, 5640) }, -- 3  the turn east, south-east of the rock
		{ pos = V3(2665, 197, 5413) }, -- 4
		{ pos = V3(2872, 170, 5088) }, -- 5  the rock's east side
		{ pos = V3(2950, 143, 4717) }, -- 6
		{ pos = V3(2885, 117, 4342) }, -- 7
		{ pos = V3(2697, 89, 4003) }, -- 8  round to the north-east
		{ pos = V3(2480, 61, 3660) }, -- 9  toward the islet
		{ pos = V3(2320, 35, 3335) }, -- 10 over the islet's east half
	},
}

-- LANDING (PS 4): on the islet's flat top (flat within R of its centre, the body no more than Up over the top) = done; the
-- score = rings x Ring + the bull's-eye bonus (Bull at BullR or nearer, falling to 0 at Edge). In the sea (the body at
-- SeaY + Wet or lower, or terrain water under it) or on anything else (solid ground within Probe under the body) = put back.
SkydiveConfig.Land = {
	Islet = { x = 2260, z = 3300, r = 110, top = 0.4 }, -- the target's rings 76 / 48 / 20 across at its middle
	Up = 7, Probe = 6, Wet = 2.5,
}
SkydiveConfig.Score = { Ring = 100, Bull = 300, BullR = 10, Edge = 110 }

-- THE CAR: put on the islet when the dive ends there (beside the target, facing the spur road: west), or at the runway's
-- head facing the jump (a put-back: fade, the car there, you in it).
SkydiveConfig.Car = {
	Islet = { x = 2200, z = 3252, look = V3(-1, 0, 0) },
	Runway = { x = 2000, z = 5128, look = V3(0, 0, 1) },
}

-- THE SERVER'S JUDGE: Hz samples a second of each diver (the character's root, replicated by its own client). The first
-- Grace s after the bail the speed rules are off (a car's launch). Then: flat speed at most max(Canopy.Forward, Fall.Across,
-- the launch's flat speed dying over Fall.TauH) x Slack + Extra; never climbing faster than Rise; over Window s at least
-- MinSink down on average. Strikes samples in a row breaking one = put back (an exploit, or a client stuck in something).
-- MaxTime s at most a dive (from 560 at the canopy's sink: ~95 s). Rings are judged on the swept path between samples.
SkydiveConfig.Judge = {
	Hz = 10, Grace = 1.2, Slack = 1.3, Extra = 25, Rise = 10, Window = 1.5, MinSink = 2.5, Strikes = 3, MaxTime = 130,
	MaxGap = 1.0, -- s: a sample older than this starts a new path (no ring swept across a hitch)
}

-- THE QUEST (PS 6): JETT's LEAP OF FAITH, kind "skydive" (Missions.Config, its block MX SKYDIVE): bail out, pass Need rings,
-- land on the islet. No clock. Not in an arc (an arc would hold THE BOSS's GETAWAY back behind a $25,000 purchase).
SkydiveConfig.Mission = { Id = "leapoffaith", Need = 6 }

-- THE PUT-BACK's fade: Missions.Rules.Fall's (MissionHud draws it from Net "Mission" "fall"); Retry s if the car can't go
-- down at once.
SkydiveConfig.PutBack = { Retry = 0.4, Tries = 3 }

-- THE LOOK (each client draws every diver near it: Controllers/SkydiveController)
SkydiveConfig.Look = {
	DrawWithin = 700, -- studs from the camera: other divers' pose and canopy
	-- the canopy: Cells boxes on an arc of radius ArcR over the root (Up studs), Span degrees wide, each Chord x Thick x
	-- Depth; Lines beams to the shoulders; colours: the car's paint (attribute SkyPaint, a Config.Cosmetics.Paint id; a
	-- galaxy paint or none = Red) in turn with White
	Canopy = { Cells = 7, ArcR = 9, Up = 9.5, Span = 110, Chord = 2.9, Thick = 0.35, Depth = 7, Open = 0.45 },
	Red = Color3.fromRGB(214, 52, 48), White = Color3.fromRGB(240, 240, 236), Line = Color3.fromRGB(40, 40, 44),
	-- the pose (Motor6D / AnimationConstraint .Transform, R15 joint names; degrees about the joint's own X, Y, Z)
	Pose = {
		Fall = {
			LeftShoulder = { 0, 0, -105 }, RightShoulder = { 0, 0, 105 },
			LeftElbow = { 25, 0, 0 }, RightElbow = { 25, 0, 0 },
			LeftHip = { 0, 0, -22 }, RightHip = { 0, 0, 22 },
			LeftKnee = { -45, 0, 0 }, RightKnee = { -45, 0, 0 },
			Neck = { 35, 0, 0 }, Waist = { 12, 0, 0 },
		},
		Canopy = {
			LeftShoulder = { 0, 0, -150 }, RightShoulder = { 0, 0, 150 },
			LeftElbow = { 20, 0, 0 }, RightElbow = { 20, 0, 0 },
			LeftHip = { 8, 0, 0 }, RightHip = { 8, 0, 0 },
			LeftKnee = { -15, 0, 0 }, RightKnee = { -15, 0, 0 },
			Neck = { 0, 0, 0 }, Waist = { 0, 0, 0 },
		},
	},
}

-- THE HUD (PS 7): no new button. While diving: the height (above the sea, in the game's metre: 2.5 studs) and, outside the
-- quest, the rings passed; the first dive ever: one hint (UI/Notice, key skyOpen). The end: rings, the bull's-eye distance,
-- the score, for EndHold s.
SkydiveConfig.Hud = { StudsPerM = 2.5, Y = 0.74, Text = 26, PhoneText = 20, EndHold = 4.5 }

return SkydiveConfig
