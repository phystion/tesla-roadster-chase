--!strict
--[[
	PedConfig: every number of the pedestrians (2026-11-20, user: "add running npc's in the game, have them
	abide by rules like no going when cars are going in a green light. Npc cars on road should never hit walking
	npc's , but collisions should occur if a car like a police car or client vehicle , or a hit npc car runs
	into a npc").

	Shared/Peds          who walks where and when: pure maths on the RoadNetwork and the traffic plan, the same on
	                     every machine (like Shared/Traffic: nothing is replicated).
	Controllers/PedController   draws the nearest ones on each client, tests cars against them, throws the ones hit.
	Hits on pedestrians and traffic cars raise the police stars: ChaseConfig.Wanted (Services/WantedService).

	The design contract (what each number means and the rules behind it):
	backups\2026-11-20-peds-wanted-daynight\SPEC.md.
]]

local PedConfig = {}

PedConfig.Enabled = true
PedConfig.Seed = 20261120 -- the plan's seed: every machine builds the same people from it
PedConfig.Count = 90 -- pedestrians in the whole plan (the roads with sidewalks: the Downtown grid and Uptown)

-- Walking. A ped keeps one pace for good: most walk, RunShare of them jog. Jitter = +- share of the pace per ped.
PedConfig.Walk = { Speed = 7, RunSpeed = 15, RunShare = 0.3, Jitter = 0.12 }

-- A route is a walk of MovesMin..MovesMax moves out from a sidewalk corner and the same way back (a closed lap).
-- A move = along a sidewalk to the next corner, or across a road (CrossShare of the moves where a crossing is on
-- offer; never two crossings in a row). Rest = seconds standing at each end of the lap. Lateral = how far (studs)
-- a ped keeps from the sidewalk's middle line, its own fixed amount, so people do not walk in single file.
-- Line = where the walking line runs across a sidewalk: { share of its width out from the kerb, share of Lateral used }.
-- City = the Downtown grid (bare sidewalks: down the middle). Chain = the roads with their own sidewalk width (Uptown):
-- 7-stud planters fill the building half there (their centres 3 / 4 studs past the middle), so people keep to the
-- kerb half.
PedConfig.Route = { MovesMin = 3, MovesMax = 6, CrossShare = 0.45, Rest = { 6, 14 }, Lateral = 2.5, Line = { City = { 0.5, 1 }, Chain = { 0.25, 0.6 } } }

-- Crossing a road at a junction (SPEC "Crossing rule").
--   Past      the crossing line runs this far outside the kerb of the road the ped walks along
--   Zone      a traffic car whose centre path comes within this of the crossing line is "on the crossing"
--   Margin    seconds kept clear before a car enters the zone and after it leaves
--   WalkLead  at lights: seconds after the walk phase starts before a ped may step off
--   ClearBy   at lights: seconds before the crossed road's green by which the ped must be across
--   Look      no lights: seconds a ped looks before stepping off (min, max)
--   Budget    seconds of waiting a lap is planned with: BudgetBase + Budget per crossing (the rest at the lap's
--             start soaks up what is not used); a lap that waits longer than that runs over (PedController fades)
--   MaxWait   a ped that could not cross within this stays put until the lap ends (never steps into traffic)
--   MaxWidth  never across a road wider than this (studs)
--   NoWalkOut a leg without a sidewalk: its corner line sits this far outside the kerb (it can be crossed, not walked)
PedConfig.Cross = { Past = 3.5, Zone = 9.5, Margin = 0.6, WalkLead = 0.5, ClearBy = 1, Look = { 0.4, 1.2 }, Budget = 16, BudgetBase = 10, MaxWait = 70, MaxWidth = 60, NoWalkOut = 4 }

-- PEDS EVERYWHERE 2026-11-24 (user: "add walking npcs in all cities like main one"): the other cities' people. Which
-- streets they walk, each side's sidewalk width and each city's head count are Shared/PedWalks (GENERATED from the
-- measured sidewalk parts by [update 2 tree\map-expansion\tools\p1_walks.py: run it again after a city is re-laid).
--   MaxGrade  no city leg steeper than this (rise / flat run) is walked or crossed; the steepest walked street ramp is
--             10.5 % (Highstep's EOver climbs), so every street with a sidewalk passes and nothing steeper ever would
--   ClientSlice  seconds of a city's build per frame on a client (2026-11-24, the planning session: "a city's plan built
--             on demand must NEVER be felt"; the user had reported "sometimes leaving a city or going to a new one, my
--             game freezes for a second"). Downtown and Uptown are built at start as before (10 ms slices). The cities
--             are built after them one at a time, nearest to the camera first, from the start of the session: a
--             desktop builds them all and keeps them; a phone (touch, no keyboard) keeps only the PhoneKeep nearest and
--             drops the farthest when another becomes one of them (its build is the same sliced build again)
--   LookAhead    a phone ranks the cities from where the camera will be in this many seconds at its present speed, so
--             the city a fast car is heading for starts building early enough (replayed on every drive between two
--             places at 310 studs/s: tools\p1_trigger.py)
--   SwapMargin   a phone swaps a kept city for another only when that one is this many studs nearer than the farthest
--             it keeps (no drop-and-rebuild back and forth for a camera halfway between two cities)
--   KeepNear     a phone never drops a city within this many studs of the camera (its people may be in sight)
--   PickLaps     seconds a pick (every Draw.PickEvery) may spend working out new lap schedules for a city's people (0.1 ms
--             each; coming into a city dozens are due at once): the rest are found by the next pick, 0.25 s later
PedConfig.Walks = { MaxGrade = 0.12, ClientSlice = 0.002, PhoneKeep = 2, LookAhead = 5, SwapMargin = 300, KeepNear = 600, PickLaps = 0.001 }

-- Drawing (per client). Shown = most bodies at once; In / Out = studs from the camera a body is built / removed.
PedConfig.Draw = {
	Shown = 14,
	PhoneShown = 8,
	In = 240,
	Out = 280,
	PhoneIn = 170,
	PhoneOut = 200,
	-- x1.3 = the size of the people you talk to (Missions.Cast.Npc.Scale), who stand in the same streets. Measured by
	-- the joints the body is 5.43 studs at x1 (a default player's 5.46), so a ped stands 7.06: 1 = a player's height.
	Scale = 1.3,
	PickEvery = 0.25, -- seconds between picks of who is drawn
	GroundEvery = 0.25, -- seconds between a body's ground rays
	GroundEase = 0.12, -- seconds: time constant of a body's height following the floor (a 0.8 kerb in ~0.3 s)
	Fade = 0.6, -- seconds a body takes to come in / go out
	BuildsAtOnce = 2,
	Looks = 24, -- different looks among the people (a pooled body serves every ped of its look)
	Keep = 8, -- spare bodies kept in the pool at most
	-- ClientModes with nobody on the streets (PedController also hides them in a ground race and a film)
	Away = { Menu = true, Intro = true, Title = true, Garage = true },
}

-- Roblox's own R15 animations (they play in every game). 2026-11-21 (user: "for their walking animation make it look more
-- like walking not what it is now -> not sure if you made it but pull default walking animation"): Walk and Run are the
-- clips of the stock Animate script now (Players:CreateHumanoidModelFromDescription's walk / run; Idle was already its
-- idle). Before: 507777826 / 507767714, the 2017 R15 clips, played as if made for 8 / 16 studs/s; measured they are made
-- for 13.1 / 13.1, so a walker's feet slid back 4.5 studs a second.
-- WalkAt / RunAt = the ground speed a clip is made for on a x1 rig, measured (mine, 2026-11-21): the speed backwards,
-- relative to the root, of the foot that is on the ground (its centre within 0.1 of the lowest any foot gets), from the
-- clip's keyframes through the pedestrians' own body (tools\ped_walk_measure.lua): walk 6.36, run 12.41 (the stock
-- Animate script itself takes 6.4 and 12.8). A clip plays at pace / (that x Draw.Scale): a walker at 7 studs/s x0.85
-- (x0.75 .. x0.95 with Walk.Jitter), a jogger at 15 x0.93 (x0.82 .. x1.04), running back after a hit (Hit.Back: 14 ..
-- 26.9 studs/s) x0.87 .. x1.67; the walk clip would be x1.81 for a jogger, so joggers keep the run.
PedConfig.Anims = {
	Walk = "rbxassetid://913402848",
	Run = "rbxassetid://913376220",
	Idle = "rbxassetid://507766388",
	WalkAt = 6.36,
	RunAt = 12.41,
}

-- A car hits a pedestrian (PedController). Cars = my car, other players' cars, the police cars this client
-- shows, and traffic wrecks in flight. Traffic on its timetable never does (the crossing rule).
--   MinSpeed  flat studs/s under which a car passes through a ped (no hit, like slow traffic contacts)
--   Radius    the ped's body circle against the car's box; Level = studs of height difference that still hits
--   Carry / Up { base, per studs/s, max } / Side / Spin   the throw: share of the car's velocity, the hop, the
--             shove away from the car's centre line, the tumble (rad/s). 2026-11-21 (user: "add more velocity when
--             hitting a dummy"): Carry 0.85 -> 1.2, Up { 18, 0.22, 55 } -> { 24, 0.32, 80 }, Side 8 -> 12, Spin 9 -> 12
--             (the coordinator's numbers). At 100 studs/s a body leaves at 120 along, 56 up (0.57 s in the air at the
--             place's gravity 196.2, ~68 studs before it lands); from 175 studs/s on the hop is the cap, 80 (0.82 s in the
--             air: a car at 250 throws it 300 along, ~245 studs before it lands).
--   Down / GetUp / Back   2026-11-20 (user: "for npcs when you run into them make them ragdoll but dont make them go limp, they
--             should get back up"; before, the body lay 6 s, faded and that ped was gone for 45 s): the thrown body gets up once it
--             has come to rest (under Down.Still studs/s for Down.Rest s, not before Down.Min s after the hit, at the latest
--             Down.Max), gets up where it lies (GetUp), and runs back to where its route has it by now (Back.Pace x its own
--             pace, at least Back.MinSpeed; on its route again within Back.Near studs; after Back.Max s it fades over to it).
--             Every number here is the coordinator's, but Down.Max: 4.5 -> 6 on 2026-11-21 (mine, with the harder throw:
--             a body is in the air up to 0.82 s and lands at up to 300 studs/s, so it slides and tumbles longer before
--             it rests; one still moving at Down.Max is stopped where it is and gets up).
--   GetUp     2026-11-21 (user: "add a getting up animation for the npc's with them pushing off ground with hands";
--             Shared/PedGetUp plays it, every number mine): seconds of each stage. Roll = (a) for a body already face
--             down, RollOver = (a) for one on its back or side (it rolls over by its side first); Push = (b), the hands
--             planted, chest up; Stand = (c) { knees under it, the right foot's step, rising over it, up }; it turns to
--             face its route from Plant s after the step until it is up. 1.88 s in all face down, 2.18 rolling over.
--   FadeOut   seconds a body that can't get up (no ground under it, the people rebuilt, a menu) fades over
--   Ragdolls  most bodies lying at once on a client (the oldest gets up early)
--   Density   of a thrown body's parts (Roblox's least: the whole body ~0.45 mass units against the Roadster's ~77,
--             so a body touching a car can't shove, lift or slow it)
PedConfig.Hit = {
	Density = 0.01,
	MinSpeed = 10,
	Radius = 1.3,
	Level = 6,
	Carry = 1.2,
	Up = { 24, 0.32, 80 },
	Side = 12,
	Spin = 12,
	Down = { Min = 1.2, Rest = 0.5, Still = 3, Max = 6 },
	GetUp = { Roll = 0.6, RollOver = 0.9, Push = 0.34, Stand = { 0.22, 0.24, 0.22, 0.26 }, Plant = 0.12 },
	Back = { Pace = 1.6, MinSpeed = 14, Near = 1.2, Max = 12 },
	FadeOut = 0.8,
	Ragdolls = 4,
}

return PedConfig
