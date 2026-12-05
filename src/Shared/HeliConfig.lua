--!strict
-- HeliConfig (2026-11-14): the police helicopters of a chase. Every number, and the flight rule the server (Services/HeliService)
-- and each client (Controllers/HeliController) both run.
-- User: "5 star have 2 helicopters, 4 star 1, 3 star after 3 minutes add 1, and 2 star after 5 minutes add 1. they shouldnt
-- teleport like police , and instead, when the player is followed by the helicopter make it so that the police navigate to the
-- player more. for the current teleport system that means that dont make them teleport as much and then make them teleport as
-- normal as they do now when helicopter follows"; "actually use sfx "97463985403895" for heli"; "have police helicopter play
-- "9117797837", "9117799088" random intervals , make the helicopter have a flash too"; "cops should be able to repel to try to
-- arrest you". The model: the Urban Roleplay map's police helicopter (`ReplicatedStorage.RoadsterAssets.PoliceHeli`, a lean copy:
-- 80 parts, no scripts; backups\2026-11-14-heli\tools\build_heli.lua).
--
-- A helicopter belongs to one chase and, like that chase's police cars (Shared/CopView), only its chased player sees it. It
-- FLIES: it comes in from Fly.Arrive studs away, keeps up at up to Fly.Top studs/s, and is never moved by a teleport. A fast
-- car can leave it behind; it catches up again.
local HeliConfig = {}

-- How many, by the stars of the chase's difficulty row (ChaseConfig Difficulty.Stars: NORMAL 2, HARD 3, EXTREME 4, INSANE 5),
-- from `After` s into the chase.
-- Fly = how well it follows on that many stars (2026-11-14, user: "dont make the helicopter so fast and follow you that well",
-- "especially on 2-3 stars, so make its following ability scale up", "but still it should never follow this well and be this
-- fast"): Top studs/s, Accel studs/s2, Gain (1/s: how hard it closes on its place), Feed (the share of the player's own speed it
-- flies along with before it has to close the gap). The first version had 200 / 90 / 1.1 / 1 on every difficulty and sat on its
-- place over a moving car; now a stock Roadster (120) drives away from a 2-star helicopter, and even the 5-star one trails a
-- driving car and loses an upgraded one.
HeliConfig.ByStars = {
	[5] = { Count = 2, After = 0, Fly = { Top = 150, Accel = 48, Gain = 0.55, Feed = 0.6 } },
	[4] = { Count = 1, After = 0, Fly = { Top = 135, Accel = 40, Gain = 0.45, Feed = 0.5 } },
	[3] = { Count = 1, After = 180, Fly = { Top = 118, Accel = 32, Gain = 0.36, Feed = 0.4 } },
	[2] = { Count = 1, After = 300, Fly = { Top = 104, Accel = 26, Gain = 0.3, Feed = 0.3 } },
} :: { [number]: any }

function HeliConfig.want(stars: number?, elapsed: number): number
	local row = stars and HeliConfig.ByStars[stars]
	return if row and elapsed >= row.After then row.Count else 0
end

HeliConfig.Fly = {
	Height = 95, -- studs over the player it flies at ...
	Clear = 28, -- ... and at least this over whatever is under it and ahead of it (roofs, towers)
	Orbit = 62, -- studs to the side of the player it circles at
	OrbitRate = 0.22, -- radians a second round them
	-- (Top / Accel / Gain / Feed here are for a chase with no stars row: the 4-star numbers. Each difficulty's own: ByStars[n].Fly)
	Top = 135, -- studs/s (a stock Roadster 120)
	Accel = 40, -- studs/s2
	Gain = 0.45, -- 1/s: how hard it closes on its place
	Feed = 0.5, -- the share of the player's own speed it flies along with before it has to close the gap
	Climb = 48, -- studs/s up or down
	ClimbAccel = 60,
	Arrive = 900, -- studs away it first shows up (it flies in)
	ArriveUp = 160, -- ... and this far over the player
	Leave = 9, -- s it flies off for when the chase is over, then it is gone
	Tilt = 0.0022, -- radians of nose-down / bank per stud/s
	TiltMax = 0.38,
}

-- "The helicopter follows them": one of theirs within Range studs (flat); lost again past Lose.
HeliConfig.Follow = { Range = 320, Lose = 400 }

-- The cops' teleports WITHOUT a helicopter over the player (PoliceService): a cop left behind is moved closer (ChaseConfig
-- Recycle) only after After x as long, one per Every x as long, and OncomingShare x as many of the oncoming cops are teleported
-- into their path (Oncoming.Teleport.Share). With a helicopter following: as before (x 1).
HeliConfig.Teleports = { After = 2, Every = 2, OncomingShare = 0.5 }

HeliConfig.Sync = 0.5 -- s between two reports to the player's client

HeliConfig.Sounds = {
	Rotor = "rbxassetid://97463985403895",
	RotorVolume = 0.9,
	RotorNear = 60, -- studs: full loudness within this ...
	RotorFar = 900, -- ... silent past this
	Radio = { "rbxassetid://9117797837", "rbxassetid://9117799088" },
	RadioVolume = 0.8,
	RadioEvery = { 12, 30 }, -- s between two radio calls (random), per helicopter
	RadioFar = 700,
}

-- The lights: the strobes on the tail and sides blink. The searchlight on the player (a cone from under the nose and a pool of
-- light where it lands, blinking off now and then) is OFF since 2026-11-14 (user: "dont add a light for the helicopter"):
-- Searchlight = true builds it again.
HeliConfig.Light = {
	Searchlight = false,
	Color = { 235, 242, 255 },
	Pool = 34, -- studs across where it lands
	PoolBrightness = 2.2,
	PoolRange = 44,
	BeamWidth = { 3, 30 }, -- at the helicopter, at the ground
	BeamAlpha = 0.72, -- how see-through the cone is (1 = unseen)
	Lag = 5, -- 1/s: how fast the pool follows the player
	Flash = { Every = { 2.5, 6 }, Off = 0.09, Times = 2 }, -- off for Off s, Times in a row, every Every s
	Strobe = { Period = 1.1, On = 0.12, Colors = { { 255, 60, 50 }, { 255, 255, 255 }, { 60, 255, 90 } } },
	Within = 1400, -- studs: nothing of it is drawn further off
}

-- Rappel: over a player who has stopped where no police car is near, a helicopter comes down, drops a rope and an officer
-- slides down it; on the ground he counts as a cop for the pull-over (the bar, the arrest: ArrestService uses him).
HeliConfig.Rappel = {
	Speed = 18, -- the player slower than this ...
	Wait = 3, -- ... for this long
	Every = 30, -- s between two rappels on one player
	NoCop = 80, -- no police car of theirs within this (it would make the arrest itself)
	Reach = 160, -- the helicopter within this of them (flat)
	Side = 14, -- the officer lands this far from them
	Height = 36, -- the helicopter hovers this far over where he lands
	Arrive = 9, -- s it has to get there
	-- how it flies to that hover point, on every difficulty (the follow's numbers are lazy on purpose: with them it missed this
	-- window): a short, firm move over a player who has stopped
	Fly = { Top = 90, Accel = 60, Gain = 1.0, Feed = 0 },
	Close = 9, -- studs (flat) from its hover point = there
	Slide = 2.6, -- s down the rope
	Hold = 12, -- s he waits on the ground for the pull-over
	GiveUp = 110, -- the player this far from him: he gives up
	Away = 45, -- studs/s: the player this fast before he is down: called off
	Walk = 16, -- his walk speed toward the car
	Near = 10, -- he walks up to this far from them
}

type State = { pos: Vector3, vel: Vector3 }

-- How it flies on a chase of that many stars: { Top, Accel, Gain, Feed } (ByStars[stars].Fly; none: Fly's own)
function HeliConfig.fly(stars: any): any
	if type(stars) == "table" then
		return stars -- (a profile of its own: the rappel's)
	end
	local row = stars and HeliConfig.ByStars[stars]
	return if row and row.Fly then row.Fly else HeliConfig.Fly
end

-- The place a helicopter flies to: `slot` (1, 2 ..) of `count` round the player at server time t.
function HeliConfig.goal(tpos: Vector3, slot: number, count: number, t: number): Vector3
	local F = HeliConfig.Fly
	local a = t * F.OrbitRate + (slot - 1) * (2 * math.pi / math.max(1, count))
	return Vector3.new(tpos.X + math.cos(a) * F.Orbit, tpos.Y + F.Height, tpos.Z + math.sin(a) * F.Orbit)
end

-- One step of flight toward `goal` (a point), with the target's own speed fed forward so it keeps pace, never under floorY.
-- Pure: the server and the client run the same.
function HeliConfig.step(s: State, goal: Vector3, tvel: Vector3, floorY: number?, dt: number, stars: any)
	local F = HeliConfig.Fly
	local P = HeliConfig.fly(stars)
	local to = goal - s.pos
	-- level flight
	local feed = P.Feed or 1
	local want = Vector3.new(tvel.X * feed + to.X * P.Gain, 0, tvel.Z * feed + to.Z * P.Gain)
	if want.Magnitude > P.Top then
		want = want.Unit * P.Top
	end
	local hv = Vector3.new(s.vel.X, 0, s.vel.Z)
	local dv = want - hv
	local maxDv = P.Accel * dt
	if dv.Magnitude > maxDv then
		dv = dv.Unit * maxDv
	end
	hv += dv
	-- height
	local gy = if floorY then math.max(goal.Y, floorY) else goal.Y
	local wantY = math.clamp((gy - s.pos.Y) * 1.5, -F.Climb, F.Climb)
	local vy = s.vel.Y + math.clamp(wantY - s.vel.Y, -F.ClimbAccel * dt, F.ClimbAccel * dt)
	s.vel = Vector3.new(hv.X, vy, hv.Z)
	s.pos += s.vel * dt
end

return HeliConfig
