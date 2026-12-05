--!strict
--[[
	PoliceController: visuals for the AI police (workspace.Cars models with attribute Police)
	and roadblock cruisers (workspace.ChaseFx.Roadblock.Cruiser parts), client side.
	Bodies are Shared/PoliceCar (2026-10-21: the vetted police car model the user picked,
	asset 9462704594, prepared by build/tools/police_model.lua) placed on the invisible server
	chassis every frame (RideHeight below its centre). PoliceCar rolls and steers the wheels
	from the chassis speed and yaw, flashes the lightbar and plays the siren while the cop is in
	pursuit and near the camera (SIREN_RANGE), and shows the vapour jets while it flies
	(model attribute Flying). Spinning cops (SpinUntil) trail smoke; a pursuing cop flooring it
	(BOOST_ON x its TopSpeed) trails the Roadster's BOOST smoke. Beyond FAR the body goes back to the
	pool. Visuals live in workspace.LocalEffects.Police (ignored by the car probes).
	Never inside the road (user: "make it so when cars get hit they dont clip into ground"): if
	a hit, a spin-out or a car landing on a cop presses its server chassis down or tips it, the
	visual is lifted so the body box's lowest corner stays on the surface below (continuous,
	so no pop; eases back to 0).
	Until ReplicatedStorage.RoadsterAssets.PoliceCar exists the old Visuals cruiser is used.
	Out of view (2026-10-24 perf pass): a body that could not show in the camera (Shared/ViewCull:
	where the cop is and where its body stands) isn't moved or animated, which is most of the cost
	of a ~240-part body; only its siren follows the cop (PoliceCar.placeSound), and it is placed
	again on the frame it comes back into view.
	Ramming (2026-10-25, user: "make it so cop cars fly like regular cars when hit. They just
	eventually get up and keep chasing you if hit"): when my car, closing on a cop at
	Police.KnockSpeed+, is a few frames from touching it (ramCheck), my car passes through that cop
	for RAM_PASS s and on while the two still overlap (the cop is the server's: it would stop my car
	dead), and my car is slowed with a small shove (Arcade.crash "ramcop": never a wreck or a spin).
	Since 2026-10-29 (user: "soften but make it when hit at max speed only while boosting cop flies
	otherwise no", then "for police cars in chase, we can make interaction and hits the way they were
	before. The current one is good though for police just like roadming street not chasing you")
	PoliceService (RamCop) flings a cop chasing me from any ram, as before, and a roaming one (a patrol,
	one driving off after its chase) only from a full-speed BOOST ram (Police.KnockTopShare); from any
	other ram on it my car passes through it on the server too, it drives on, and here its body jolts
	like a traffic car's (Traffic.HitJolt).
	Blocking (2026-10-29, user: "cops - especially 4-5 star when they drive in front of you should be
	able to block you without knockblack really causing a reset in the handcuffing or letting you go
	through the cop car"): a cop chasing me within Police.BlockAngle of my car's nose (blockAhead) is
	solid (never ghosted, no passing through) and a ram on it is a block, not a fling: my speed into it
	goes, a small ease back, never a wreck or a spin (Arcade.crash "block"), and pressing on against it
	gets my car nowhere (blockHold); the server holds the arrest timers. One coming at me head-on stops
	my car the same way but is flung (passing through it). A full-speed BOOST ram breaks through any of
	them (user: "make it if its full speed and boosted it can hit a cop car").
	Many cops (2026-10-28, user asked for "a lot more police": INSANE packs of 16+; the Studio client
	ran 37 fps with 11 cops within 600 studs vs 58 with 2). Measured per cop on the dev PC: moving a
	full body ~100 us a frame, its wheel welds ~40 us, a lightbar step ~150 us, a new body ~18 ms,
	bringing an unparented one back ~11 ms. Now:
	  * the nearest FULL_MAX cops in view within FULL_RANGE get the full PoliceCar, every other cop
	    the light one (PoliceCar.create opts.lod: ~70 parts, no PointLights, wheels not rolled, one
	    red / one blue lens box); a cop swaps only while in view (at most SWITCH_MAX a frame), and
	    one that has the full body ranks at HOLD x its distance (no trading bodies back and forth);
	  * bodies are pooled: a removed or far (FAR) cop's body is hidden in Police.Pool
	    (PoliceCar.setShown) and reused (the cockpit mirror only looks at Police's own children);
	  * each cop has its own siren (PoliceCar.newSiren), playing for the nearest SIREN_MAX pursuing
	    cops within SIREN_RANGE only.
	Test hook: PoliceController.debugPerf(opts?) (counts; opts.force "full" / "lod", opts.sirens,
	opts.everyone = every player's police like before 2026-10-29).
	Only the viewer's police (2026-10-29, Shared/CopView; user: "you can only see your own cops, and
	someone else can only see yours if they sit in your seat. You should not be able to collid with
	other peoples cops", for performance on full 12-player servers): another player's cops and
	roadblock cruisers get no record here (no body, siren, lights, smoke, ram / ghost / hit checks),
	and their server parts are made non-solid on this client (CanCollide / CanQuery / CanTouch off,
	the server's values back once they are ours). Re-checked every second (a patrol joining my chase,
	getting into someone's passenger seat).
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Visuals = require(Shared:WaitForChild("Visuals"))
local PoliceCar = require(Shared:WaitForChild("PoliceCar"))
local ViewCull = require(Shared:WaitForChild("ViewCull"))
local Traffic = require(Shared:WaitForChild("Traffic"))
local ChaseConfig = require(Shared:WaitForChild("ChaseConfig"))
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))
local Net = require(Shared:WaitForChild("Net"))
local CopView = require(Shared:WaitForChild("CopView"))
local BodyKits = require(Shared:WaitForChild("BodyKits"))

local PoliceController = {}

type Rec = {
	src: Instance,
	visual: Model?, -- its body now (a PoliceCar: nil while it has none)
	modern: boolean, -- PoliceCar bodies (else the old Visuals cruiser)
	tier: string?, -- the PoliceCar body it has: "full" | "lod"
	chassis: BasePart?,
	fixed: CFrame?, -- a roadblock cruiser's spot
	cf: CFrame?, -- this frame: where its body goes (before the lift), how far from the camera,
	dist: number?, -- in view or not, fading, pursuing
	inView: boolean?,
	fading: boolean?,
	chasing: boolean?,
	score: number?, -- ranking (distance, HOLD x for a cop holding a full body / playing siren)
	sirenScore: number?,
	wantFull: boolean?,
	wantSiren: boolean?,
	siren: BasePart?, -- its own siren emitter (PoliceCar.newSiren)
	sirenSound: Sound?,
	sirenOn: boolean?,
	sirenAt: CFrame?,
	flyAt: number?, -- a flying cop's ground ray (FLY_RAY)
	flyGround: number?,
	ride: number,
	static: boolean,
	smoke: boolean,
	flying: boolean?,
	groundY: number?,
	groundAt: number,
	lift: number,
	steer: number,
	fadeAt: number?, -- FadeOut: os.clock() when the fade started
	fadeParts: { Instance }?, -- FadeOut: the body's parts / decals and SurfaceGuis, collected once
	fadeGuis: { SurfaceGui }?,
	fadeF: number?, -- the fade last written (0..1)
	shown: CFrame?, -- where the body was last placed (nil = not yet)
	boosting: boolean?, -- flooring it (the BOOST smoke rule, with its hysteresis)
	jolt: { t: number, pitch: number, roll: number, shove: number, dur: number }?, -- rammed, not flung (ramCheck)
}

local FAR = 900
local COP_RADIUS = 9 + ViewCull.MARGIN -- the body box's half diagonal + shadow / light margin
local SIREN_RANGE = 600 -- lights and siren only this close to the camera (the siren rolls off by 700)
-- BOOST smoke (user 2026-10-27: "make cops have it too"): a pursuing cop on the road at BOOST_ON x
-- its TopSpeed or more (racing after you: a straight run, or catching up) trails the Roadster's
-- boost smoke until it drops under BOOST_OFF x; drawn only within BOOST_RANGE of the camera. (0.9
-- first: in a real chase the cops' best was 0.87 of top speed, they slow for turns and searches.)
local BOOST_ON, BOOST_OFF = 0.78, 0.7
local BOOST_RANGE = 320
local PHONE = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").KeyboardEnabled
-- Many cops (see the header)
local FULL_MAX = if PHONE then 3 else 5 -- the nearest cops in view with the full body
local FULL_RANGE = if PHONE then 140 else 180 -- studs from the camera (x1.25 to keep one)
local HOLD = 0.8 -- a cop holding the full body / a playing siren ranks at this x its distance
local SWITCH_MAX = 2 -- body swaps a frame (~0.2 ms each)
local SIREN_MAX = 6 -- sirens playing at once: the nearest pursuing cops
local POOL_MAX = 24 -- hidden bodies kept per kind
local FLY_RAY = 0.05 -- s between a flying cop's ground rays (its jets' length)
local recs: { [Instance]: Rec } = {}
local folder: Folder
local poolFolder: Folder
local pool: { [string]: { Model } } = { full = {}, lod = {} }
local effects: any = nil

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = true
local groundFilterAt = 0
local function refreshFilter()
	groundFilterAt = os.clock()
	local list: { Instance } = {}
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	if workspace.CurrentCamera then
		table.insert(list, workspace.CurrentCamera)
	end
	groundParams.FilterDescendantsInstances = list
end
-- The ray starts at the physics chassis (which can't go through the road) rather than high
-- above it, so an overpass, sign gantry or roof over a cop never reads as its ground.
local function groundUnder(from: Vector3, reach: number?): RaycastResult?
	if os.clock() - groundFilterAt > 2 then
		refreshFilter()
	end
	return workspace:Raycast(from, Vector3.new(0, -(reach or 60), 0), groundParams)
end

local function bodyHalf(r: Rec): Vector3
	if r.modern then
		local d = PoliceCar.dims()
		return d / 2
	end
	return Vector3.new(3.5, 2.35, 7.75)
end

-- Lift (studs) that puts the body box's lowest corner on the ground.
local function liftFor(r: Rec, cf: CFrame, from: Vector3): number
	local half = bodyHalf(r)
	local centre = cf * CFrame.new(0, half.Y, 0)
	local now = os.clock()
	if now - r.groundAt > 0.1 then
		r.groundAt = now
		local res = groundUnder(from)
		r.groundY = if res then res.Position.Y else nil
	end
	if not r.groundY then
		return 0
	end
	local reach = math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z
	return math.max(0, (r.groundY :: number) + 0.03 - (centre.Position.Y - reach))
end

local KNOCK_SPEED = ChaseConfig.Police.KnockSpeed or 25
local KNOCK_TOP = ChaseConfig.Police.KnockTopShare or 0.95
local RAM_PASS = 0.8 -- s my car passes through the cop it rams, and on while the two overlap...
local RAM_PASS_MAX = 3 -- ...up to this
local RAM_EVERY = 1.5 -- s, per cop
local JOLT = ChaseConfig.Traffic.HitJolt -- a cop rammed but not flung jolts like a traffic car
local BLOCK_COS = math.cos(math.rad(ChaseConfig.Police.BlockAngle or 40)) -- (blockAhead)
local BLOCK_ONCOMING = ChaseConfig.Police.BlockOncoming or 20
local BLOCK_PUSH = ChaseConfig.Police.BlockPush or 3
local BODY_REACH = 3.5 -- studs my car's body reaches past ME_HALF's box in front (it stopped that far out on a cop)
-- my chassis box (7 x 15) and a cop's (7 x 14.6), half sizes; mine (2026-11-21) = my car's body's traffic box (BodyKits.hit, set each frame)
-- 0.1 / 0.3 bigger, so the Roadster's stays 3.6 x 7.6 (its traffic box 3.5 x 7.3)
local function meHalf(body: any): Vector2
	local hw, hl = BodyKits.hit(body)
	return Vector2.new(hw + 0.1, hl + 0.3)
end
local ME_HALF = meHalf(nil)
local COP_HALF = Vector2.new(3.6, 7.4)
local rammedAt: { [Instance]: number } = {}
local passing: { [Instance]: { at: number, cons: { NoCollisionConstraint } } } = {} -- (ramCheck)
local driveCtl: any = nil

local function fx(): any
	if effects then
		return effects
	end
	local m = script.Parent:FindFirstChild("EffectsController")
	if m then
		local ok, mod = pcall(require, m)
		if ok and type(mod) == "table" then
			effects = mod
		end
	end
	return effects
end

local function driveController(): any
	if not driveCtl then
		local m = script.Parent:FindFirstChild("DriveController")
		local ok, mod = pcall(require, m :: any)
		driveCtl = if ok and type(mod) == "table" then mod else nil
	end
	return driveCtl
end

-- A cop chasing me within BlockAngle of my car's nose (n: the flat way from my car to it): it blocks
-- me (ChaseConfig.Police.BlockAngle). Returns (ahead, oncoming): oncoming = coming at me head-on at
-- BLOCK_ONCOMING+ studs/s of its own (stops my car too, but is flung).
local BLOCK_BELOW = ChaseConfig.Police.BlockBelow -- (2026-11-06: from this speed of mine I crash through a cop ahead and go past it)
-- my chase's difficulty says no going through a cop in front at all (EXTREME, INSANE: Difficulty.NoRamThrough, 2026-11-06)
local function noRamThrough(): boolean
	local d = ChaseConfig.Difficulty[Players.LocalPlayer:GetAttribute("ChaseDifficulty") or ""]
	return d ~= nil and d.NoRamThrough == true
end
-- BOOST on in my car now (DriveController's sim: Arcade.boosting)
local function boostingNow(): boolean
	local dcs = driveController()
	local sim = dcs and dcs.sim and dcs.sim()
	return sim ~= nil and sim.arcade ~= nil and sim.arcade.boosting == true
end
local function blockAhead(cop: Instance, ch: BasePart, mine: BasePart, n: Vector3): (boolean, boolean)
	if cop:GetAttribute("TargetId") ~= Players.LocalPlayer.UserId then
		return false, false
	end
	local mv = mine.AssemblyLinearVelocity
	-- (NoPass, 2026-11-06: one of HARD's oncoming cops that my car, with an upgrade track under 3, doesn't crash through at any speed, unless BOOST
	-- is on: ChaseConfig Difficulty.NoPass, PoliceService ramCop)
	local noPass = cop:GetAttribute("NoPass") == true and not boostingNow()
	if BLOCK_BELOW and Vector3.new(mv.X, 0, mv.Z).Magnitude >= BLOCK_BELOW and not noRamThrough() and not noPass then
		return false, false
	end
	local f = mine.CFrame.LookVector
	local ff = Vector3.new(f.X, 0, f.Z)
	if ff.Magnitude < 1e-3 or ff.Unit:Dot(n) < BLOCK_COS then
		return false, false
	end
	return true, -ch.AssemblyLinearVelocity:Dot(n) >= BLOCK_ONCOMING
end

-- My car (mine = its chassis) is about to ram this cop: where my box will be in ~3 frames
-- overlaps the cop's while closing at KNOCK_SPEED+.
local function ramCheck(cop: Instance, r: Rec, ch: BasePart, myCar: Model, mine: BasePart, now: number)
	local rel = ch.Position - mine.Position
	if rel.Magnitude > 26 or math.abs(rel.Y) > 6 or cop:GetAttribute("Wrecked") == true then
		return
	end
	-- an over-flip (FLY pressed next to a car, AChassis/Arcade.flip) goes over the cop: no ram
	local dcs = driveController()
	local sim = dcs and dcs.sim and dcs.sim()
	local fl = sim and sim.arcade and sim.arcade.flipping
	if fl and fl.over then
		return
	end
	local n = Vector3.new(rel.X, 0, rel.Z)
	if n.Magnitude < 0.1 then
		return
	end
	n = n.Unit
	local myVel = mine.AssemblyLinearVelocity -- (read before the crash kick below changes it)
	local v = myVel - ch.AssemblyLinearVelocity
	local closing = v:Dot(n)
	-- MY car has to be the one doing the hitting: a cop ramming / PIT-ing a slow or parked car
	-- closes just as fast but isn't flung (else every pursuit ram would send the cop flying)
	if myVel:Dot(n) < KNOCK_SPEED or closing < KNOCK_SPEED then
		return
	end
	if now - (rammedAt[cop] or -math.huge) < RAM_EVERY or passing[cop] then
		return
	end
	local lead = math.clamp(closing * 0.05, 0.5, 8) + BODY_REACH
	if not Traffic.overlap(mine.CFrame + n * lead, ME_HALF, ch.CFrame, COP_HALF) then
		return
	end
	rammedAt[cop] = now
	-- flat out with BOOST on (Police.KnockTopShare): the server flings any cop (PoliceService ramCop)
	local top = tonumber(myCar:GetAttribute("TopSpeed"))
	local fullBoost = sim ~= nil and sim.arcade ~= nil and sim.arcade.boosting == true and top ~= nil
		and Vector3.new(myVel.X, 0, myVel.Z).Magnitude >= top * KNOCK_TOP
	-- a cop chasing me in front of my car blocks it: my speed into it goes (down to its own speed away
	-- from me) with a small ease back, never a wreck or a spin; it stays solid and isn't flung unless it
	-- came at me head-on (PoliceService ramCop, which also holds the arrest timers). A full-speed
	-- BOOST ram goes through it (user: "make it if its full speed and boosted it can hit a cop car")
	local ahead, oncoming = blockAhead(cop, ch, mine, n)
	ahead = ahead and not (fullBoost and not noRamThrough())
	local dc = driveController()
	if ahead then
		local into = myVel:Dot(n) - math.max(ch.AssemblyLinearVelocity:Dot(n), 0)
		if dc and dc.crash then
			pcall(dc.crash, -n * (math.max(into, 0) + BLOCK_PUSH), closing, -ch.AssemblyLinearVelocity:Dot(n), "block")
		end
		if not oncoming then
			pcall(Net.send, "RamCop", cop, myVel)
			return
		end
	end
	local cons = {}
	for _, part in myCar:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and part.CollisionGroup ~= "CarWheels" then
			local c = Instance.new("NoCollisionConstraint")
			c.Part0, c.Part1 = part, ch
			c.Parent = part
			Debris:AddItem(c, RAM_PASS_MAX)
			table.insert(cons, c)
		end
	end
	passing[cop] = { at = now, cons = cons }
	-- chasing me, or flat out with BOOST on, the server flings it (PoliceService ramCop decides; else
	-- my car passes through it there too), else its body jolts here
	local flies = fullBoost or cop:GetAttribute("TargetId") == Players.LocalPlayer.UserId
	if dc and dc.crash and not ahead then
		local flatV = Vector3.new(v.X, 0, v.Z)
		pcall(dc.crash, -n * (closing * (ChaseConfig.Traffic.CrashImpulse or 0.6) + 8) - flatV * 0.35, closing, -ch.AssemblyLinearVelocity:Dot(n), "ramcop")
	end
	pcall(Net.send, "RamCop", cop, myVel) -- the velocity it hit with, not the kicked one
	if not flies and JOLT then
		local side = if (mine.Position - ch.Position):Dot(ch.CFrame.RightVector) >= 0 then 1 else -1
		local k = math.clamp(closing / JOLT.Full, 0.25, 1)
		r.jolt = { t = now, pitch = JOLT.Pitch * k, roll = JOLT.Roll * k * side, shove = -JOLT.Shove * k * side, dur = JOLT.Time }
	end
end

-- Pressing against a cop that blocks me (blockAhead), my car gets no faster toward it than the cop
-- moves away (Arcade.blockAt), however hard it is driven: with BOOST held a stopped car climbed the
-- cop's low chassis and went through it. Not while my car passes through it (a full-speed BOOST ram).
local function blockHold(cop: Instance, ch: BasePart, mine: BasePart)
	if passing[cop] then
		return
	end
	local rel = ch.Position - mine.Position
	local n = Vector3.new(rel.X, 0, rel.Z)
	if n.Magnitude < 0.1 or n.Magnitude > 26 or math.abs(rel.Y) > 6 then
		return
	end
	n = n.Unit
	local ahead, oncoming = blockAhead(cop, ch, mine, n)
	if not ahead or oncoming then
		return
	end
	local along = math.max(ch.AssemblyLinearVelocity:Dot(n), 0)
	local closing = mine.AssemblyLinearVelocity:Dot(n) - along
	if closing <= 0 then
		return
	end
	local lead = math.clamp(closing * 0.05, 0.5, 8) + BODY_REACH
	if not Traffic.overlap(mine.CFrame + n * lead, ME_HALF, ch.CFrame, COP_HALF) then
		return
	end
	local dc = driveController()
	if dc and dc.block then
		pcall(dc.block, n, along)
	end
end

-- The pass through a rammed cop ends once RAM_PASS is over and the two no longer overlap (a cop that
-- didn't fly is often still beside my car: let go inside it, physics would throw the two apart).
local function passCheck(cop: Instance, ch: BasePart, mine: BasePart, now: number)
	local p = passing[cop]
	if p and (now - p.at > RAM_PASS_MAX or now - p.at >= RAM_PASS and not Traffic.overlap(mine.CFrame, ME_HALF, ch.CFrame, COP_HALF)) then
		passing[cop] = nil
		for _, c in p.cons do
			c:Destroy()
		end
	end
end

-- Very fast, cops can't knock my car about (user 2026-10-27: "when a you hit a car, poliece hits
-- you, the knockback isnt there or its verry minimal at very high speeds"): from Crash.GhostOn
-- studs/s of my own speed, a cop within GHOST_NEAR passes through my car on this client (the
-- server's cop still bounces off it) until I'm under Crash.SoftFrom again or it is GHOST_FAR away,
-- and never while the two still overlap (they'd be shoved apart). My own rams stay ramCheck's and
-- the cop's rams on me become copHitCheck's synthetic hits (both softened by Arcade.crash). Never a
-- cop chasing me in front of my car (since 2026-10-29: it blocks me, blockAhead).
local CRASH = DriveConfig.AChassis.Crash
local GHOST_NEAR, GHOST_FAR = 26, 40
local ghosts: { [Instance]: { NoCollisionConstraint } } = {}
local ghostFast = false

local function unghost(cop: Instance)
	local list = ghosts[cop]
	if list then
		ghosts[cop] = nil
		for _, c in list do
			c:Destroy()
		end
	end
end

local function ghostCheck(cop: Instance, ch: BasePart, myCar: Model, mine: BasePart)
	local rel = ch.Position - mine.Position
	local d = rel.Magnitude
	-- a cop chasing me in front of my car stays solid at speed too: it blocks me (blockAhead; one coming
	-- at me head-on still passes through, it is flung when rammed)
	local flat = Vector3.new(rel.X, 0, rel.Z)
	local ahead, oncoming = false, false
	if flat.Magnitude > 0.1 then
		ahead, oncoming = blockAhead(cop, ch, mine, flat.Unit)
	end
	local solid = ahead and not oncoming
	if ghostFast and d < GHOST_NEAR and not solid then
		if not ghosts[cop] then
			local list = {}
			for _, part in myCar:GetDescendants() do
				if part:IsA("BasePart") and part.CanCollide and part.CollisionGroup ~= "CarWheels" then
					local c = Instance.new("NoCollisionConstraint")
					c.Part0, c.Part1 = part, ch
					c.Parent = part
					table.insert(list, c)
				end
			end
			ghosts[cop] = list
		end
	elseif ghosts[cop] and (not ghostFast or d > GHOST_FAR or solid) and not Traffic.overlap(mine.CFrame, ME_HALF, ch.CFrame, COP_HALF) then
		unghost(cop)
	end
end

-- A cop ramming MY car while it passes through it (ghostCheck) still hits it: the hit it would
-- have been, as a synthetic one, which Arcade.crash softens only a little for a car coming at me
-- (user 2026-10-27: "if you get hit by a car, or head on it should have been minimized slightly").
-- Not within RAM_EVERY of my own ram on that cop (ramCheck already hit).
local hitByAt: { [Instance]: number } = {}
local function copHitCheck(cop: Instance, ch: BasePart, mine: BasePart, now: number)
	if not ghosts[cop] then
		return
	end
	local rel = ch.Position - mine.Position
	local n = Vector3.new(rel.X, 0, rel.Z)
	if n.Magnitude < 0.1 or math.abs(rel.Y) > 6 then
		return
	end
	n = n.Unit
	local copVel = ch.AssemblyLinearVelocity
	local v = mine.AssemblyLinearVelocity - copVel
	local closing = v:Dot(n)
	if -copVel:Dot(n) < KNOCK_SPEED or closing < KNOCK_SPEED then
		return
	end
	if now - (hitByAt[cop] or -math.huge) < RAM_EVERY or now - (rammedAt[cop] or -math.huge) < RAM_EVERY or passing[cop] then
		return
	end
	if not Traffic.overlap(mine.CFrame + n * math.clamp(closing * 0.05, 0.5, 6), ME_HALF, ch.CFrame, COP_HALF) then
		return
	end
	hitByAt[cop] = now
	local dc = driveController()
	if dc and dc.crash then
		pcall(dc.crash, -n * (closing * (ChaseConfig.Traffic.CrashImpulse or 0.6) + 8) - Vector3.new(v.X, 0, v.Z) * 0.35, closing, -copVel:Dot(n))
	end
end

-- Knocked out of the sky (2026-11-04, user: "make it so cop cars in air can hit you down", "for the 5 star, make it so it has these mechanics";
-- the difficulty's AirHit, ChaseConfig.Police.AirHit): a flying cop chasing me that touches my car while it is in the air knocks it down, with no
-- wreck or spin. FLY goes out and stays out for NoFly s or until the wheels are down (frame: Arcade's endFly, which DriveController holds until let go).
-- While this applies a cop neither blocks nor is rammed: no full-speed BOOST ram in the air either.
local AIR_HIT = ChaseConfig.Police.AirHit
local airHitAt, noFlyUntil = -math.huge, 0
-- This cop can knock me down now: -> my car's Arcade, else nil.
local function airHitApplies(cop: Instance): any
	local me = Players.LocalPlayer
	if cop:GetAttribute("Flying") ~= true or cop:GetAttribute("TargetId") ~= me.UserId then
		return nil
	end
	local d = ChaseConfig.Difficulty[me:GetAttribute("ChaseDifficulty")]
	if not d or not d.AirHit then
		return nil
	end
	local dc = driveController()
	local sim = dc and dc.sim and dc.sim()
	local a = sim and sim.arcade
	return if a and a.airborne == true then a else nil
end

local function airHit(ch: BasePart, mine: BasePart, now: number, cop: Instance?, myCar: Model?)
	if now - airHitAt < AIR_HIT.Every then
		return
	end
	local rel = ch.Position - mine.Position
	if math.abs(rel.Y) > AIR_HIT.Reach or rel.Magnitude > 40 then
		return
	end
	local n = Vector3.new(rel.X, 0, rel.Z)
	local look = mine.CFrame.LookVector
	n = if n.Magnitude > 0.1 then n.Unit else Vector3.new(look.X, 0, look.Z).Unit
	local v = mine.AssemblyLinearVelocity
	local closing = (v - ch.AssemblyLinearVelocity):Dot(n)
	if not Traffic.overlap(mine.CFrame + n * math.clamp(closing * 0.05, 0, 6), ME_HALF, ch.CFrame, COP_HALF) then
		return
	end
	local dc = driveController()
	if not dc or not dc.crash then
		return
	end
	-- EXTREME's air pass (2026-11-06: ChaseConfig Difficulty.AirPass; my chance in the player attribute AirPass): this cop's roll now says my car goes
	-- through it, as a ram does (passing for RAM_PASS s, on while the two overlap), and the server flings it (PoliceService airPassCop)
	local chance = tonumber(Players.LocalPlayer:GetAttribute("AirPass"))
	local id = if cop then tonumber(string.match(cop.Name, "(%d+)$")) else nil
	if cop and myCar and chance and chance > 0 and id and ChaseConfig.passRoll(id, workspace:GetServerTimeNow()) < chance then
		airHitAt = now
		if not passing[cop] then
			local cons = {}
			for _, part in myCar:GetDescendants() do
				if part:IsA("BasePart") and part.CanCollide and part.CollisionGroup ~= "CarWheels" then
					local c = Instance.new("NoCollisionConstraint")
					c.Part0, c.Part1 = part, ch
					c.Parent = part
					Debris:AddItem(c, RAM_PASS_MAX)
					table.insert(cons, c)
				end
			end
			passing[cop] = { at = now, cons = cons }
		end
		pcall(Net.send, "AirPassCop", cop)
		return
	end
	airHitAt, noFlyUntil = now, now + AIR_HIT.NoFly
	local change = -Vector3.new(v.X, 0, v.Z) * (1 - AIR_HIT.Keep) - n * AIR_HIT.Side + Vector3.new(0, -math.max(v.Y, 0) - AIR_HIT.Down, 0)
	pcall(dc.crash, change, math.abs(closing), nil, "airhit")
end

-- A body of this kind for a cop: a hidden one from the pool, else a new one (no siren of its own:
-- the cop has one).
local function takeBody(kind: string, name: string): Model?
	local body = table.remove(pool[kind])
	if body then
		body.Parent = folder
		PoliceCar.setShown(body, true)
	else
		local ok, made = pcall(PoliceCar.create, folder, { lod = kind == "lod", siren = false })
		if not ok then
			warn("[PoliceController] no police body:", made)
		end
		body = if ok then made else nil
	end
	if body then
		body.Name = name
	end
	return body
end

-- Back to the pool, hidden where it stands (or destroyed when the pool is full).
local function giveBody(body: Model, kind: string)
	local list = pool[kind]
	if not list or #list >= POOL_MAX then
		body:Destroy()
		return
	end
	PoliceCar.setShown(body, false)
	body.Name = "Pooled"
	body.Parent = poolFolder
	table.insert(list, body)
end

-- The cop's body becomes one of this kind (placed on this frame); jets and spin smoke follow.
local function setTier(r: Rec, kind: string)
	local body = takeBody(kind, r.src.Name .. "_Visual")
	if not body then
		return
	end
	local old, oldKind = r.visual, r.tier
	r.visual, r.tier = body, kind
	r.shown = nil
	r.flying = nil -- (setFlight again for the new body)
	if r.smoke and body.PrimaryPart then
		local e = fx()
		if e and e.smoke then
			pcall(e.smoke, body.PrimaryPart, true)
		end
	end
	if old then
		giveBody(old, oldKind or kind)
	end
end

-- The old Visuals cruiser (only while the PoliceCar asset is missing).
local function oldBody(kind: string): Model?
	local ok, old = pcall(Visuals.createTraffic, folder, kind)
	if ok and old then
		return old
	end
	warn("[PoliceController] no police body:", old)
	return nil
end

local function newRec(src: Instance, visual: Model?, modern: boolean, chassis: BasePart?, ride: number, static: boolean): Rec
	local r: Rec = {
		src = src,
		visual = visual,
		modern = modern,
		chassis = chassis,
		ride = ride,
		static = static,
		smoke = false,
		flying = nil,
		groundY = nil,
		groundAt = 0,
		lift = 0,
		steer = 0,
		fadeAt = nil,
	}
	if modern then
		local siren = PoliceCar.newSiren(folder)
		r.siren = siren
		r.sirenSound = siren:FindFirstChild("Siren") :: Sound?
	end
	return r
end

-- Another player's police (Shared/CopView): my car passes through its server parts. The values they
-- had are kept to put back when it is ours again (a part the server rewrites is switched off again by
-- the next sweep).
local unsolid: { [BasePart]: { boolean } } = {}
local function setSolid(inst: Instance, on: boolean)
	local list: { Instance } = if inst:IsA("BasePart") then { inst } else inst:GetDescendants()
	for _, p in list do
		if p:IsA("BasePart") then
			local was = unsolid[p]
			if on then
				if was then
					unsolid[p] = nil
					p.CanCollide, p.CanQuery, p.CanTouch = was[1], was[2], was[3]
				end
			elseif not was or p.CanCollide or p.CanQuery or p.CanTouch then
				if not was then
					unsolid[p] = { p.CanCollide, p.CanQuery, p.CanTouch }
				end
				p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
			end
		end
	end
end
local cruisers: { [BasePart]: boolean } = {} -- every roadblock cruiser part, shown or not

local function addCop(model: Instance)
	if recs[model] or not model:IsA("Model") or model:GetAttribute("Police") ~= true then
		return
	end
	if not CopView.shows(model) then
		setSolid(model, false) -- another player's cop
		return
	end
	local ch = (model :: Model).PrimaryPart or model:FindFirstChild("Chassis")
	if not ch then
		return
	end
	-- a PoliceCar body comes on its first frame (full or light); the old cruiser now
	local modern = PoliceCar.available()
	local visual = if modern then nil else oldBody("police")
	if not modern and not visual then
		return
	end
	if visual then
		visual.Name = model.Name .. "_Visual"
	end
	recs[model] = newRec(model, visual, modern, ch :: BasePart, (model:GetAttribute("RideHeight") :: number?) or 2.2, false)
end

local function addCruiser(part: Instance)
	if recs[part] or not part:IsA("BasePart") or part.Name ~= "Cruiser" then
		return
	end
	cruisers[part :: BasePart] = true
	if not CopView.shows(part) then
		setSolid(part, false) -- another player's roadblock
		return
	end
	local ride = (part:GetAttribute("Ride") :: number?) or 2.6
	local cf = (part :: BasePart).CFrame * CFrame.new(0, -ride, 0)
	local modern = PoliceCar.available()
	local visual = if modern then nil else oldBody("roadblock")
	if not modern then
		if not visual then
			return
		end
		Visuals.place(visual, cf)
	end
	local r = newRec(part, visual, modern, nil, ride, true)
	r.fixed = cf
	recs[part] = r
end

local function remove(inst: Instance)
	local r = recs[inst]
	rammedAt[inst], hitByAt[inst], passing[inst] = nil, nil, nil
	unghost(inst)
	if r then
		recs[inst] = nil
		local body = r.visual
		r.visual = nil
		if body then
			if r.modern and r.tier then
				giveBody(body, r.tier)
			else
				body:Destroy()
			end
		end
		if r.siren then
			r.siren:Destroy()
		end
	end
end

local sweepAt = 0
local fullList: { Rec } = {} -- this frame's candidates for the full body / a siren
local sirenList: { Rec } = {}
local forceTier: string? = nil -- debugPerf: every cop "full" / "lod"
local forceSirens = false -- debugPerf: every pursuing cop within SIREN_RANGE plays its siren

local function byScore(a: Rec, b: Rec): boolean
	return (a.score :: number) < (b.score :: number)
end

local function bySirenScore(a: Rec, b: Rec): boolean
	return (a.sirenScore :: number) < (b.sirenScore :: number)
end

local function frame(dt: number)
	local t = workspace:GetServerTimeNow()
	-- cars stream in after ChildAdded: pick up any police model that wasn't ready then; and whose
	-- police are shown (Shared/CopView: a patrol joins someone's chase, I get into or out of another
	-- player's passenger seat)
	if os.clock() - sweepAt > 1 then
		sweepAt = os.clock()
		local cars = workspace:FindFirstChild("Cars")
		if cars then
			for _, m in cars:GetChildren() do
				if m:GetAttribute("Police") ~= true then
					continue
				end
				if CopView.shows(m) then
					setSolid(m, true)
					if not recs[m] then
						addCop(m)
					end
				else
					if recs[m] then
						remove(m)
					end
					setSolid(m, false)
				end
			end
		end
		for part in cruisers do
			if not part.Parent then
				cruisers[part] = nil
			elseif CopView.shows(part) then
				setSolid(part, true)
				if not recs[part] then
					addCruiser(part)
				end
			else
				if recs[part] then
					remove(part)
				end
				setSolid(part, false)
			end
		end
		for p in unsolid do
			if not p.Parent then
				unsolid[p] = nil
			end
		end
	end
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local view = ViewCull.frame()
	-- my car while I drive it (ramming cops: ramCheck)
	local me = Players.LocalPlayer
	local carsFolder = workspace:FindFirstChild("Cars")
	local myCar = if me:GetAttribute("ClientMode") == "Driving" and carsFolder then carsFolder:FindFirstChild("Roadster_" .. me.UserId) else nil
	-- racing (races local copy 2026-11-06): racers ghost through every car; the server's RaceCars collision group turns the real
	-- collisions off, and here the synthetic cop hits (ram, block, air hit, the hit check, passing) stop while my car has RaceGhost
	local raceGhost = myCar ~= nil and myCar:GetAttribute("RaceGhost") ~= nil
	local mine = if myCar and myCar:IsA("Model") then myCar.PrimaryPart else nil
	local clock = os.clock()
	if mine then
		ME_HALF = meHalf((myCar :: Model):GetAttribute("Body"))
		local v = mine.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		ghostFast = if ghostFast then speed >= CRASH.SoftFrom else speed >= CRASH.GhostOn
	elseif next(ghosts) then
		ghostFast = false
		for cop in ghosts do
			unghost(cop)
		end
	end
	if noFlyUntil > 0 then
		-- knocked out of the sky (airHit): FLY stays out until NoFly is over or the wheels are down
		local dcs = driveController()
		local sim = dcs and dcs.sim and dcs.sim()
		local a = sim and sim.arcade
		if clock >= noFlyUntil or not a or a.airborne ~= true then
			noFlyUntil = 0
		else
			a.endFly = true
		end
	end
	if not mine and next(passing) then
		table.clear(passing) -- (Debris ends their constraints)
	end
	-- the BOOST smoke's particle scale (as ExhaustFxController: phones half, x the GRAPHICS level's)
	local particleK = (if PHONE then 0.5 else 1) * (tonumber(me:GetAttribute("SettingParticles")) or 1)
	-- pass 1: where each body goes, how far, in view or not; the nearest few in view get the full
	-- body, the nearest pursuing ones their sirens
	table.clear(fullList)
	table.clear(sirenList)
	for inst, r in recs do
		if not inst.Parent then
			remove(inst)
			continue
		end
		local ch = r.chassis
		if ch and mine and myCar and not raceGhost then
			local outOfSky = airHitApplies(inst) ~= nil
			if outOfSky then
				airHit(ch, mine, clock, inst, myCar :: Model)
			else
				ramCheck(inst, r, ch, myCar :: Model, mine, clock)
			end
			passCheck(inst, ch, mine, clock)
			if not outOfSky then
				blockHold(inst, ch, mine)
			end
			ghostCheck(inst, ch, myCar :: Model, mine)
			if not outOfSky then
				copHitCheck(inst, ch, mine, clock)
			end
		end
		local cf = if ch then ch.CFrame * CFrame.new(0, -r.ride, 0) else r.fixed or CFrame.identity
		local j = r.jolt
		if j then
			local age = clock - j.t
			if age >= j.dur then
				r.jolt = nil
			else
				local f = math.sin(math.pi * age / j.dur) -- out and back (as TrafficController's jolt)
				cf = cf * CFrame.new(j.shove * f, 0, 0) * CFrame.Angles(-j.pitch * f, 0, j.roll * f)
			end
		end
		local dist = (cf.Position - camPos).Magnitude
		local fading = ch ~= nil and inst:GetAttribute("FadeOut") ~= nil
		r.cf, r.dist, r.fading = cf, dist, fading
		r.chasing = ch == nil or inst:GetAttribute("Mode") == "pursuit"
		r.inView = ViewCull.visible(view, cf.Position, COP_RADIUS)
		r.wantFull, r.wantSiren = false, false
		if r.modern and not fading then
			local full = r.tier == "full"
			if r.inView and dist < FULL_RANGE * (if full then 1.25 else 1) then
				r.score = dist * (if full then HOLD else 1)
				table.insert(fullList, r)
			end
			if r.chasing and dist < SIREN_RANGE then
				r.sirenScore = dist * (if r.sirenOn then HOLD else 1)
				table.insert(sirenList, r)
			end
		end
	end
	table.sort(fullList, byScore)
	for i = 1, math.min(FULL_MAX, #fullList) do
		fullList[i].wantFull = true
	end
	table.sort(sirenList, bySirenScore)
	for i = 1, if forceSirens then #sirenList else math.min(SIREN_MAX, #sirenList) do
		sirenList[i].wantSiren = true
	end
	-- pass 2: sirens, bodies
	local swaps = 0
	for inst, r in recs do
		local cf = r.cf :: CFrame
		local dist = r.dist :: number
		local fading = r.fading == true
		-- its own siren, where the cop is (off screen too)
		local snd = r.sirenSound
		if r.siren and snd then
			local on = r.wantSiren == true and snd.SoundId ~= ""
			if on ~= r.sirenOn then
				r.sirenOn = on
				if on then
					snd:Play()
				else
					snd:Stop()
				end
			end
			if on and cf ~= r.sirenAt then
				r.sirenAt = cf
				r.siren.CFrame = cf
			end
		end
		if dist > FAR then
			-- far away: the body goes back to the pool (the old cruiser is unparented)
			local body = r.visual
			if body and r.modern then
				giveBody(body, r.tier or "lod")
				r.visual, r.tier, r.shown = nil, nil, nil
			elseif body and body.Parent then
				body.Parent = nil
			end
			continue
		end
		if r.modern then
			-- the full body for the nearest few in view, the light one for the rest: swapped while in
			-- view (SWITCH_MAX a frame), at once for a cop with none; never while fading
			local want = forceTier or (if r.wantFull then "full" else "lod")
			if want ~= r.tier and not fading and (r.visual == nil or (r.inView and swaps < SWITCH_MAX)) then
				if r.visual then
					swaps += 1
				end
				setTier(r, want)
			end
		elseif r.visual and not r.visual.Parent then
			r.visual.Parent = folder
			r.shown = nil -- unparented far away: place it on its first frame back
		end
		local body = r.visual
		if not body then
			continue
		end
		local ch = r.chassis
		if not ch then
			-- roadblock cruiser: parked with its lights on
			if r.modern then
				PoliceCar.place(body, cf)
				PoliceCar.animate(body, dt, { speed = 0, steer = 0, chasing = true, near = dist < SIREN_RANGE, time = t, hidden = not r.inView })
			else
				Visuals.setPoliceLights(body, t)
			end
			continue
		end
		-- out of view, where it is and where its body stands (fading cops always update)
		local shown = r.shown
		local hidden = r.modern and shown ~= nil and not fading
			and not r.inView
			and not ViewCull.visible(view, shown.Position, COP_RADIUS)
		-- keep the body out of the road (lift up at once as it sinks, ease back down)
		if not hidden then
			local need = liftFor(r, cf, ch.Position)
			r.lift = if need >= r.lift then need else r.lift + (need - r.lift) * math.min(1, dt * 6)
		end
		if r.lift > 0.005 then
			cf = cf + Vector3.new(0, r.lift, 0)
		end
		-- the server fades a removed cop out over ~1 s (FadeOut): body transparent, lights off.
		-- The body's pieces are collected once when the fade starts (it gains none while fading,
		-- and nothing turns its lights or siren back on: animate isn't called for it any more).
		if fading then
			if not r.fadeAt then
				r.fadeAt = os.clock()
				local parts, guis = {}, {}
				for _, d in body:GetDescendants() do
					if d:IsA("BasePart") or d:IsA("Decal") then
						table.insert(parts, d)
					elseif d:IsA("SurfaceGui") then
						table.insert(guis, d)
					elseif d:IsA("Light") or d:IsA("ParticleEmitter") then
						d.Enabled = false -- (its BOOST smoke and jet puffs stop with it)
					elseif d:IsA("Sound") and d.IsPlaying then
						d:Stop()
					end
				end
				r.fadeParts, r.fadeGuis = parts, guis
			end
			local f = math.clamp((os.clock() - (r.fadeAt :: number)) / 1, 0, 1)
			if f ~= r.fadeF then
				r.fadeF = f
				for _, d in r.fadeParts :: { Instance } do
					(d :: any).LocalTransparencyModifier = f
				end
				for _, g in r.fadeGuis :: { SurfaceGui } do
					g.Enabled = f < 0.5
				end
			end
			if r.modern then
				PoliceCar.place(body, cf)
			else
				Visuals.place(body, cf)
			end
			continue
		end
		local flying = inst:GetAttribute("Flying") == true
		if r.modern then
			if not hidden then
				PoliceCar.place(body, cf)
				r.shown = cf
			end
			if flying ~= r.flying then
				r.flying = flying
				PoliceCar.setFlight(body, flying)
			end
			local v = ch.AssemblyLinearVelocity
			local fwd = v:Dot(ch.CFrame.LookVector)
			-- steering from the yaw rate (the server owns the real input)
			local yaw = ch.AssemblyAngularVelocity:Dot(ch.CFrame.UpVector)
			local target = if math.abs(fwd) > 2 then math.clamp(-yaw / math.max(0.4, math.abs(fwd) / 30) * 0.6, -1, 1) else 0
			r.steer += (target - r.steer) * math.min(1, dt * 10)
			if math.abs(target - r.steer) < 1e-4 then
				r.steer = target -- settled (a stopped cop's wheels then stop being written)
			end
			-- a flying cop's jets reach the ground under it (the ground found every FLY_RAY s)
			local height = 0
			if flying and not hidden then
				if clock - (r.flyAt or -math.huge) > FLY_RAY then
					r.flyAt = clock
					local res = groundUnder(ch.Position, 400)
					r.flyGround = if res then res.Position.Y else nil
				end
				local g = r.flyGround
				height = if g then math.max(0, ch.Position.Y - r.ride - g) else 400
			end
			local chasing = r.chasing == true
			local topSpeed = inst:GetAttribute("TopSpeed")
			local boosting = chasing and not flying and type(topSpeed) == "number" and topSpeed > 0
				and fwd > topSpeed * (if r.boosting then BOOST_OFF else BOOST_ON)
			r.boosting = boosting
			PoliceCar.animate(body, dt, {
				speed = fwd,
				steer = r.steer,
				chasing = chasing,
				near = dist < SIREN_RANGE,
				time = t,
				height = height,
				hidden = hidden,
				boost = if boosting and dist < BOOST_RANGE then particleK else 0,
			})
		else
			Visuals.place(body, cf)
			if flying ~= r.flying then
				r.flying = flying
				Visuals.setFlight(body, flying)
			end
			Visuals.setPoliceLights(body, t)
		end
		local spin = inst:GetAttribute("SpinUntil")
		local spinning = type(spin) == "number" and spin > t
		if spinning ~= r.smoke then
			r.smoke = spinning
			local e = fx()
			local root = body.PrimaryPart
			if e and e.smoke and root then
				pcall(e.smoke, root, spinning)
			end
		end
	end
end

-- (tests: build/tools/police_sim.lua)
PoliceController.debugAirHit = { applies = airHitApplies, hit = airHit }
PoliceController.debugBlock = blockAhead -- (tests: police_sim airhit)

function PoliceController.debugPerf(opts: any?): { [string]: number }
	if type(opts) == "table" then
		forceTier = if opts.force == "full" or opts.force == "lod" then opts.force else nil
		forceSirens = opts.sirens == true
		if opts.everyone ~= nil then
			CopView.everyone = opts.everyone == true -- (every client reader of CopView follows)
			sweepAt = 0
		end
	end
	local others = 0
	local cars = workspace:FindFirstChild("Cars")
	for _, m in if cars then cars:GetChildren() else {} do
		if m:GetAttribute("Police") == true and not recs[m] then
			others += 1
		end
	end
	local n = { cops = 0, full = 0, lod = 0, none = 0, inView = 0, sirens = 0, poolFull = #pool.full, poolLod = #pool.lod, others = others }
	for _, r in recs do
		n.cops += 1
		if r.tier == "full" then
			n.full += 1
		elseif r.tier == "lod" then
			n.lod += 1
		else
			n.none += 1
		end
		if r.inView then
			n.inView += 1
		end
		if r.sirenOn then
			n.sirens += 1
		end
	end
	return n
end

function PoliceController:Init()
	local effectsFolder = workspace:FindFirstChild("LocalEffects")
	if not effectsFolder then
		effectsFolder = Instance.new("Folder")
		effectsFolder.Name = "LocalEffects"
		effectsFolder.Parent = workspace
	end
	local f = Instance.new("Folder")
	f.Name = "Police"
	f.Parent = effectsFolder
	folder = f
	-- pooled bodies, hidden (a Folder: the cockpit mirror's search skips it)
	local p = Instance.new("Folder")
	p.Name = "Pool"
	p.Parent = f
	poolFolder = p
end

function PoliceController:Start()
	task.spawn(function()
		local cars = workspace:WaitForChild("Cars", 60)
		if cars then
			-- whose cop it is changed (a patrol joining someone's chase): sort it out at once, not at
			-- the next sweep (Shared/CopView)
			local function watch(m: Instance)
				m:GetAttributeChangedSignal("ChaseOf"):Connect(function()
					sweepAt = 0
				end)
			end
			for _, m in cars:GetChildren() do
				addCop(m)
				watch(m)
			end
			cars.ChildAdded:Connect(function(m)
				-- attributes arrive with the model; wait a frame for PrimaryPart under streaming
				task.defer(addCop, m)
				watch(m)
			end)
			cars.ChildRemoved:Connect(remove)
		end
	end)
	task.spawn(function()
		local chaseFx = workspace:WaitForChild("ChaseFx", 60)
		if chaseFx then
			for _, d in chaseFx:GetDescendants() do
				addCruiser(d)
			end
			chaseFx.DescendantAdded:Connect(addCruiser)
			chaseFx.DescendantRemoving:Connect(remove)
		end
	end)
	RunService:BindToRenderStep("RoadsterPolice", Enum.RenderPriority.Last.Value - 1, function(dt)
		local ok, err = pcall(frame, dt)
		if not ok then
			warn("[PoliceController]", err)
		end
	end)
end

return PoliceController
