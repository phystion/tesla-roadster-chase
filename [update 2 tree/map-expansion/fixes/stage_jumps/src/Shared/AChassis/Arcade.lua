--!nonstrict
-- AChassis/Arcade (owning client): Roadster Escape's arcade layer on top of the real
-- A-Chassis rig (AChassis/Build + AChassis/Drive). Nothing here moves the wheels; it only
-- adds forces and orientation through the rig's ArcadeForce, AirAssist and Flip:
--   * contact probes per tyre: grounded, airTime, height, Stick surfaces and their normal
--   * Stick surfaces (CollectionService "Stick": loops, wall-ride tunnel, bowl): gravity
--     follows the surface while the tyres touch it (plus a short grace)
--   (no ROCKET jump any more: user 2026-10-20, "remove rocket it should just be fly and boost")
--   * BOOST: thrust along the nose (ground or air) up to top speed x (1 + TopSpeedBonus)
--   * FLY: the under-wheel jets hover the car (lift along its up, so tilting it flies that
--     way), climb and height capped, steadied vertically
--   * AIR TILT whenever airborne: steer rolls the car and banks the flight path into a turn,
--     pitch input tilts the nose; with a jet burning the velocity follows the nose; near the
--     ground it eases level for the landing. With no input on a ramp jump it just keeps the
--     car steady and lets the nose follow the arc a little.
--   * (2026-10-31) TOUCH (input.flat, the touch controls on; numbers C.TouchAir): flying, forward (stick up /
--     GAS) leans the nose down a fixed TouchAir.Lean x the stick (never further while held) and pushes the
--     car along its heading; back and the sides fly exactly as on a keyboard / gamepad (nose up, bank and
--     turn); on a ramp jump (jets off) the controls never tilt it (it eases level) and steer turns it flat
--     (its path turning with it).
--   * downforce with speed; crashes (synthetic traffic hits and detected hard impacts);
--     recovery with the flip gyro when stuck on the side or roof
--   * (2026-11-03) STEADY (C.Steady, stepSteady): with the wheels down, a weak AlignOrientation holds the
--     body's pitch and roll at a slowly eased up, which takes out the springs' 5 Hz shake and nothing bigger
--   * (2026-10-26) FLIP (Arcade.flip, FLY double-tapped in DriveController; numbers C.Flip): one
--     full turn of the car toward the held direction about its own axes (front / back / side /
--     diagonal, Rocket League's dodge), on a timed angle (smoothstep) that the whole rig is spun
--     onto every step; on the ground it hops first and comes down on its wheels. Air tilt, the
--     jets' lift, the recovery gyro and the ledge / wall-ride helpers wait until it is done.
--   * (2026-10-30) JUMP (Arcade.jump, every single FLY press in DriveController; C.Jump): a Rocket
--     League jump: an instant pop up off the ground / Stick surface, the car's speed kept; only with
--     the wheels touching (never in the air)
--   * (2026-10-23) LEDGES: AChassis/Ledge lays a short invisible ramp in front of a kerb or
--     slab edge in the car's path (or lifts a tyre pressed against one); BUILDING WALL RIDES:
--     AChassis/WallRide lays an invisible quarter-pipe + flat wall on a building face the
--     car drives into at speed. Both are AChassis/Assist parts only this car touches; the
--     probes below see them through Assist.probe, and the wall-ride ones count as Stick.
--   * (round 2) the ROLL onto a building face when flying / jumping into one (a.attach, set
--     by AChassis/WallRide): AirAssist turns the car to wheels-on-the-face, its speed into the
--     face turns uphill (same speed), gravity is held off; it ends as the tyres touch (then
--     it is a Stick wall ride). Touching a wall-ride helper ends a flight (a.endFly, read by
--     DriveController).
-- Height caps also respect workspace.Map's WorldMax attribute (minus 25 studs).
--
-- API: Arcade.new(model, tune) -> a
--      Arcade.step(a, dt, speed, topSpeed, input?)  input = { steer -1..1 (+ right),
--          pitch -1..1 (+ nose down / forward), gas -1..1 (pedals), gear (Drive's gear),
--          flat (touch controls: level flight, see TOUCH above) }
--      Arcade.setBoost(a, on, power?) ; Arcade.setFly(a, on)
--      Arcade.flip(a, fwd -1..1, side -1..1, topSpeed) -> started?   (+ = forward / right)
--      Arcade.crash(a, impulse, severity?) ; Arcade.reset(a) ; Arcade.refreshFilter(a)
--      Arcade.destroy(a)   the car is no longer driven here: clear its helper parts
--      fields: grounded, airborne, near, airTime, height, stickActive, boosting,
--              flying, heading, up, wreckUntil, impact (studs/s) and impactAt (os.clock),
--              assist / ledge / wall (the helpers' state, for tests), attach (the roll onto
--              a building face, while it runs), endFly (true: the flight was ended here;
--              DriveController clears it), flipping (the flip while it runs: start, dur, axis,
--              rot0, heading, ground)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local cfgAll = require(script.Parent.Parent:WaitForChild("DriveConfig"))
local C = cfgAll.AChassis
local Assist = require(script.Parent:WaitForChild("Assist"))
local Ledge = require(script.Parent:WaitForChild("Ledge"))
local WallRide = require(script.Parent:WaitForChild("WallRide"))

local Arcade = {}

-- heist (MISSION): MissionService's player attribute FlyFloor (a world Y: the checkpoint pad's top on a sky run
-- with pads). While it is a number, FLY's hover rule measures the height above it too, so the jets climb over the
-- gap to the next pad; nil = the old rule. Cached: read only when the attribute changes.
local heistFlyFloor: number? = nil
do
	local lp = Players.LocalPlayer
	if lp then
		local function readFloor()
			local v = lp:GetAttribute("FlyFloor")
			heistFlyFloor = if type(v) == "number" then v else nil
		end
		readFloor()
		lp:GetAttributeChangedSignal("FlyFloor"):Connect(readFloor)
	end
end
local Y = Vector3.yAxis

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude < 1e-4 then Vector3.new(0, 0, -1) else f.Unit
end

local function isStick(part: Instance): boolean
	if CollectionService:HasTag(part, "Stick") then
		return true
	end
	local p = part.Parent
	return p ~= nil and p ~= workspace and CollectionService:HasTag(p, "Stick")
end

-- Stick parts whose own axis runs along a wall ride (see the Stick guides in Arcade.step)
local WALL_GUIDE = { WallRide = true, TunnelPanel = true, HalfPipeWall = true }

-- TUBE 2026-11-24 BEGIN (contract F5: "the spin on halo spur just doesnt work"). Only a Stick part with the attribute
-- StickGuide = "tube" (the stunt bays' wall-ride tunnels' panels: 82_jump_fixes.lua) gets this guide; every other part
-- is guided exactly as before. Hands off, at Min+ studs/s, the heading eases to a corkscrew Helix off the tube's axis
-- (the part's LookVector) on the side it already leans to (straight: Side, + = the car's right); within Exit studs of
-- the tube's far end (the part's own length) it is aimed ExitDescent downhill instead, so the car is on the floor by
-- the mouth (Exit, or ExitTime seconds of its speed along the tube if that is longer). Optional per-part attributes
-- TubeHelix (degrees), TubeSide (+1 / -1), TubeExit (studs). Straight in faster than Max: no turn fits; straight on.
local TUBE = { Helix = 55, Min = 80, Exit = 180, ExitTime = 1.3, ExitDescent = math.rad(40), Rate = 2.5, Straight = math.rad(3), Side = 1,
	Max = 215 }
local function tubeAxis(part: BasePart, n: Vector3, look: Vector3, pos: Vector3, vel: Vector3): Vector3?
	if vel.Magnitude < TUBE.Min then
		return nil
	end
	local t = part.CFrame.LookVector
	t -= n * t:Dot(n)
	local hd = look - n * look:Dot(n)
	if t.Magnitude < 0.2 or hd.Magnitude < 0.2 then
		return nil
	end
	t, hd = t.Unit, hd.Unit
	local along = if hd:Dot(t) >= 0 then t else -t -- the way the car goes along the tube
	local round = along:Cross(n).Unit -- round the tube to the car's right
	local side = hd:Dot(round)
	local sideAttr = part:GetAttribute("TubeSide")
	local sgn = if math.abs(side) > math.sin(TUBE.Straight) then math.sign(side) elseif type(sideAttr) == "number" then math.sign(sideAttr) else TUBE.Side
	local exit = part:GetAttribute("TubeExit")
	local run = math.max(if type(exit) == "number" then exit else TUBE.Exit, vel:Dot(along) * TUBE.ExitTime) -- (studs: a fast car needs more)
	if part.Size.Z / 2 - (pos - part.Position):Dot(along) < run then
		if n.Y > 0.95 then
			return along -- on the floor: straight out
		end
		-- downhill; on the ceiling (no downhill) on round the way it goes
		local upT = Vector3.yAxis - n * n.Y
		local down = if upT.Magnitude > 0.1 then -upT.Unit else round * sgn
		return (along * math.cos(TUBE.ExitDescent) + down * math.sin(TUBE.ExitDescent)).Unit
	end
	local helixAttr = part:GetAttribute("TubeHelix")
	local h = math.rad(if type(helixAttr) == "number" then helixAttr else TUBE.Helix)
	-- straight in on the floor faster than Max: no turn fits in the tube; straight on
	if n.Y > 0.95 and math.abs(side) <= math.sin(TUBE.Straight) and vel.Magnitude > TUBE.Max then
		return along
	end
	return (along * math.cos(h) + round * (sgn * math.sin(h))).Unit
end
-- TUBE 2026-11-24 END

local function worldTop(): number
	local map = workspace:FindFirstChild("Map")
	local mx = map and map:GetAttribute("WorldMax")
	return if typeof(mx) == "Vector3" then mx.Y else math.huge
end

-- The body held steady on the road (C.Steady, 2026-11-03): only on the driving client, so it never
-- replicates; the car's motion it steadies does, so other players see a steady car too.
local function newSteady(ch: BasePart)
	local att = Instance.new("Attachment")
	att.Name = "#SteadyAtt"
	att.CFrame = CFrame.fromMatrix(Vector3.zero, Y, -Vector3.xAxis, Vector3.zAxis) -- its primary axis (X) along the car's up
	att.Parent = ch
	local ao = Instance.new("AlignOrientation")
	ao.Name = "#Steady"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.AlignType = Enum.AlignType.PrimaryAxisParallel -- pitch and roll only: the heading is free
	ao.Attachment0 = att
	ao.RigidityEnabled = false
	ao.ReactionTorqueEnabled = false
	ao.MaxAngularVelocity = math.huge
	ao.Responsiveness = C.Steady.Responsiveness
	ao.MaxTorque = C.Steady.Torque
	ao.PrimaryAxis = ch.CFrame.UpVector
	ao.Enabled = false
	ao.Parent = ch
	return ao
end

local function stepSteady(a, dt: number, up: Vector3, on: boolean)
	local ao = a.steady
	if not ao then
		return
	end
	local S = C.Steady
	if on and S.Torque > 0 then
		local held = (a.steadyUp or up):Lerp(up, 1 - math.exp(-dt * S.Rate))
		held = if held.Magnitude > 0.1 then held.Unit else up
		if (held - up).Magnitude > S.Release then
			-- real motion (a ramp's lip, a kerb, a landing): hands off, or it takes a little off the jump
			a.steadyUp = up
			if ao.Enabled then
				ao.Enabled = false
			end
			return
		end
		a.steadyUp = held
		ao.PrimaryAxis = held
		if ao.MaxTorque ~= S.Torque then
			ao.MaxTorque = S.Torque
		end
		if not ao.Enabled then
			ao.Enabled = true
		end
	else
		a.steadyUp = nil
		if ao.Enabled then
			ao.Enabled = false
		end
	end
end

function Arcade.new(model: Model, tune)
	local ch = model.PrimaryPart
	local weight = model:FindFirstChild("#Weight")
	local wheels = {}
	local wf = model:FindFirstChild("Wheels")
	for _, n in { "FL", "FR", "RL", "RR" } do
		local w = wf and wf:FindFirstChild(n)
		if w then
			table.insert(wheels, w)
		end
	end
	local parts = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and not p.Massless then
			table.insert(parts, p)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local a = {
		model = model,
		tune = tune,
		chassis = ch,
		weight = weight,
		wheels = wheels,
		parts = parts,
		force = weight and weight:FindFirstChild("ArcadeForce"),
		air = ch:FindFirstChild("AirAssist"),
		flip = ch:FindFirstChild("Flip"),
		mass = model:GetAttribute("RigMass") or tune.Weight / 21.952,
		g = if tune.GravComp > 0 then tune.GravComp else workspace.Gravity,
		rayParams = params,
		grounded = false,
		airborne = false,
		near = false,
		contacts = 0,
		airTime = 0,
		height = 0,
		lastStick = -math.huge,
		lastStickSeen = -math.huge,
		stickBlockUntil = 0,
		stickActive = false,
		stickNormal = Y,
		boosting = false,
		flying = false,
		wreckUntil = 0,
		upsideSince = nil,
		flipUntil = 0,
		heading = flat(ch.CFrame.LookVector),
		up = Y,
		lastVel = ch.AssemblyLinearVelocity,
		impact = 0,
		impactAt = -math.huge,
		tilt = nil, -- { yaw, pitch, roll } while air control runs
		flipping = nil, -- the flip while it runs (Arcade.flip)
		-- helpers (2026-10-23): local ramps / wall-ride pipes, only on the driving client
		assist = if RunService:IsClient() then Assist.new(model) else nil,
		ledge = Ledge.new(),
		wall = WallRide.new(),
		wheelHits = {}, -- [wheel] = this frame's ground probe result
		stickSurface = 1, -- share of Stick.SurfaceGravity on the surface being ridden
		steady = if RunService:IsClient() then newSteady(ch) else nil, -- C.Steady
	}
	Arcade.refreshFilter(a)
	return a
end

-- The car is no longer driven here (left it, gone): its helper parts go.
function Arcade.destroy(a)
	a.attach = nil
	if a.assist then
		Assist.clear(a.assist)
	end
	WallRide.release(a.wall)
	if a.steady then
		local att = a.steady.Attachment0
		a.steady:Destroy()
		if att then
			att:Destroy()
		end
		a.steady = nil
	end
end

function Arcade.refreshFilter(a)
	local list = { a.model }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	if RunService:IsClient() and workspace.CurrentCamera then
		table.insert(list, workspace.CurrentCamera)
	end
	a.rayParams.FilterDescendantsInstances = list
end

-- Add a velocity change to every assembly of the rig (chassis, wheels, carriers).
local function addVelocity(a, dv: Vector3)
	local seen = {}
	for _, p in a.parts do
		local root = p.AssemblyRootPart
		if root and not seen[root] and not root.Anchored then
			seen[root] = true
			root.AssemblyLinearVelocity += dv
		end
	end
end

-- Spin the whole rig rigidly (every assembly turns about the chassis' centre of mass), so
-- the wheels don't hold the body down when a hard hit should tumble it.
local function addSpin(a, w: Vector3)
	local center = (a.weight or a.chassis).AssemblyCenterOfMass
	local seen = {}
	for _, p in a.parts do
		local root = p.AssemblyRootPart
		if root and not seen[root] and not root.Anchored then
			seen[root] = true
			root.AssemblyAngularVelocity += w
			root.AssemblyLinearVelocity += w:Cross(root.AssemblyCenterOfMass - center)
		end
	end
end

function Arcade.reset(a)
	a.boosting = false
	a.flying = false
	a.wreckUntil = 0
	a.lastStick = -math.huge
	a.stickActive = false
	a.upsideSince = nil
	a.flipUntil = 0
	a.airTime = 0
	a.tilt = nil
	a.attach = nil
	a.flipping = nil
	a.flipLand = nil
	a.lastVel = a.chassis.AssemblyLinearVelocity
	if a.assist then
		Assist.clear(a.assist)
	end
	Ledge.reset(a.ledge)
	WallRide.reset(a.wall)
	if a.flip then
		a.flip.Enabled = false
	end
	if a.air then
		a.air.Enabled = false
	end
	if a.steady then
		a.steady.Enabled = false
		a.steadyUp = nil
	end
	if a.force then
		a.force.Force = Vector3.zero
		a.lastForce = Vector3.zero
	end
end

-- power: x on Boost.Accel and TopSpeedBonus, 1 when left out (a phone's FLY boost: DriveConfig Boost.FlyPower)
function Arcade.setBoost(a, on: boolean, power: number?)
	a.boosting = on == true
	a.boostPower = power or 1
end

function Arcade.setFly(a, on: boolean)
	on = on == true
	if on and not a.flying then
		a.stickBlockUntil = os.clock() + C.Stick.BlockAfterRocket
		a.lastStick = -math.huge
	end
	a.flying = on
end

-- Synthetic hit (traffic, ramming a cop, a cop ramming me; impulse = the shove away from the other
-- car, severity = the closing speed). Below Crash.WreckSpeed closing speed: a bump (speed loss and
-- a shove); above it a wreck: the car is thrown and tumbles on real physics. At high speed of its
-- own (Crash.SoftFrom .. SoftFull: `soft`) the hit is softened by who did the hitting (user
-- 2026-10-27, after a first version that all but removed it: "when you hit a car now, you dont
-- move, thats not what i want, it was more so if you get hit by a car, or head on it should have
-- been minimized slightly", "it shouldnt hit you back but it should slow your momentum ... it
-- should hit you back a little just not a ton"):
--   * I ran into it (the other car not coming at me: rear-ending, side-swiping, ramming a cop from
--     behind): never a wreck, but a real slowdown (SoftKeep of the speed kept) and a small shove
--     (SoftKick of it);
--   * it ran into me, or head-on (it comes at me at RamTheirs studs/s or more): only a little
--     softer, the severity and the shove x (1 - SoftHit).
-- Either way BOOST drops out for HitBoostCut s (DriveController), so it can't plough on.
-- theirs = the other car's own speed toward me (the callers know it); without it, the closing
-- speed minus mine against the shove.
-- mode: "struck" (TrafficController) = a traffic car ran into me: the hit is heard and felt (impact)
-- but my car is neither pushed nor slowed; "headon" (TrafficController) = oncoming traffic: no
-- wreck, Crash.TrafficHeadOnKeep of my forward speed kept, a shove of at most TrafficHeadOnPush;
-- "ramcop" (PoliceController ramCheck, 2026-10-29) = I rammed a cop: no wreck or spin,
-- Crash.RamCopKeep of my forward speed kept, a shove of at most RamCopPush; "block" (ramCheck) = a cop
-- chasing me in front of my car blocked it: impulse is the velocity change itself, no wreck or spin,
-- and none from an impact for Crash.BlockGrace s after; "mine" (TrafficController,
-- 2026-10-29) = a traffic car I ran into: softened at any speed as "I ran into it" is from SoftFull up
-- (never a wreck, SoftKeep kept, SoftKick of the shove; user: "coming out of lot first car i hit the
-- camera went back": at 60-80 studs/s, under SoftFrom, it was a WreckSpeed wreck that spun the car
-- round); "airhit" (PoliceController airHit, 2026-11-04) = a flying cop knocked my car out of the sky: impulse is the velocity change
-- itself, FLY out, no wreck or spin. nil = everything else (a cop ramming me included), as above.
function Arcade.crash(a, impulse: Vector3, severity: number?, theirs: number?, mode: string?)
	local sev = severity or impulse.Magnitude
	local K = C.Crash
	local ch = a.chassis
	local v = ch.AssemblyLinearVelocity
	local now = os.clock()
	if mode == "struck" then
		a.impact = sev
		a.impactAt = now
		return
	elseif mode == "headon" then
		a.impact = math.max(sev, impulse.Magnitude)
		a.impactAt = now
		a.boostCutUntil = now + K.HitBoostCut
		local push = Vector3.new(impulse.X, 0, impulse.Z)
		if push.Magnitude > K.TrafficHeadOnPush then
			push = push.Unit * K.TrafficHeadOnPush
		end
		addVelocity(a, -a.heading * v:Dot(a.heading) * (1 - K.TrafficHeadOnKeep) + push)
		a.lastVel = ch.AssemblyLinearVelocity -- (our own change: not an impact that wrecks the car)
		return
	elseif mode == "block" then
		-- a cop chasing me blocked my car (ChaseConfig.Police.BlockAngle): impulse = the change itself
		-- (my speed into the cop gone, a small ease back); never a wreck or a spin, nor from an impact in
		-- the next Crash.BlockGrace s (the contact with the cop that follows)
		a.impact = math.max(sev, impulse.Magnitude)
		a.impactAt = now
		a.boostCutUntil = now + K.HitBoostCut
		a.blockUntil = now + (K.BlockGrace or 0.6)
		addVelocity(a, Vector3.new(impulse.X, 0, impulse.Z))
		a.lastVel = ch.AssemblyLinearVelocity -- (our own change: not an impact that wrecks the car)
		return
	elseif mode == "airhit" then
		a.impact = math.max(sev, impulse.Magnitude)
		a.impactAt = now
		a.boostCutUntil = now + K.HitBoostCut
		a.flying = false
		a.endFly = true -- (DriveController: FLY stays off until let go)
		addVelocity(a, impulse)
		a.lastVel = ch.AssemblyLinearVelocity -- (our own change: not an impact that wrecks the car)
		return
	elseif mode == "ramcop" then
		-- I rammed a cop (Crash.RamCopKeep / RamCopPush): never a wreck or a spin, so the chase view
		-- stays ahead (a ram under SoftFrom used to tumble the car round)
		a.impact = math.max(sev, impulse.Magnitude)
		a.impactAt = now
		a.boostCutUntil = now + K.HitBoostCut
		local push = Vector3.new(impulse.X, 0, impulse.Z)
		if push.Magnitude > (K.RamCopPush or 10) then
			push = push.Unit * (K.RamCopPush or 10)
		end
		addVelocity(a, -a.heading * v:Dot(a.heading) * (1 - (K.RamCopKeep or 0.6)) + push)
		a.lastVel = ch.AssemblyLinearVelocity -- (our own change: not an impact that wrecks the car)
		return
	end
	a.impact = math.max(sev, impulse.Magnitude)
	a.impactAt = now
	a.boostCutUntil = now + K.HitBoostCut
	local flatV = Vector3.new(v.X, 0, v.Z)
	-- "mine" = a traffic car I ran into: softened at any speed of mine, as from SoftFull up
	local soft = if mode == "mine" then 1 else math.clamp((flatV.Magnitude - K.SoftFrom) / (K.SoftFull - K.SoftFrom), 0, 1)
	local mine = 0 -- how much of the softening is "I ran into it" (the rest: it ran into me)
	if soft > 0 then
		if not theirs then
			local push = Vector3.new(impulse.X, 0, impulse.Z)
			theirs = sev - (if push.Magnitude > 1e-3 then flatV:Dot(-push.Unit) else sev)
		end
		mine = if mode == "mine" then 1 else soft * (1 - math.clamp((theirs :: number) / K.RamTheirs, 0, 1))
		local hit = (soft - mine) * K.SoftHit
		impulse *= (1 - mine * (1 - K.SoftKick)) * (1 - hit)
		sev *= (1 - mine) * (1 - hit)
	end
	if sev < cfgAll.Crash.WreckSpeed then
		local along = v:Dot(a.heading)
		local keep = K.BumpSpeedKeep + (K.SoftKeep - K.BumpSpeedKeep) * mine
		addVelocity(a, -a.heading * along * (1 - keep) + impulse * K.BumpKick)
		return
	end
	local k = math.clamp((sev - cfgAll.Crash.WreckSpeed) / cfgAll.Crash.ViolentAbove, 0, 1)
	a.wreckUntil = now + K.Hold
	a.tilt = nil
	a.flipping = nil -- a wreck ends a flip: it tumbles
	local hop = K.PopUp[1] + (K.PopUp[2] - K.PopUp[1]) * k
	addVelocity(a, -v * 0.3 + impulse + Y * hop)
	local fwd = flat(if v.Magnitude > 5 then v else ch.CFrame.LookVector)
	local right = fwd:Cross(Y).Unit
	local side = impulse:Dot(right)
	local share = math.clamp(math.abs(side) / math.max(1, impulse.Magnitude), 0.25, 1)
	local rate = K.Spin[1] + (K.Spin[2] - K.Spin[1]) * k
	local spin = fwd * rate * share * (if side >= 0 then -1 else 1) + right * (-rate * (1 - share) * 0.8) + Y * ((math.random() - 0.5) * rate * 0.5)
	addSpin(a, spin)
end

-- A cop chasing me blocks my car (PoliceController blockHold, ChaseConfig.Police.BlockAngle): while my
-- car presses against it, no more than `along` studs/s of my velocity toward it (n, flat), however hard
-- the car is driven (with BOOST held it climbed the cop's low chassis and went through); no impact and
-- no wreck (Crash.BlockGrace)
-- (2026-11-07) ease the whole rig to a stop on the flat: every assembly's flat velocity x exp(-dt * rate), its fall and its
-- spin left alone (DriveController: a talk opened while rolling, now that the talk prompt shows while driving)
function Arcade.settle(a, dt: number, rate: number)
	local k = math.exp(-math.max(dt, 0) * rate)
	local seen = {}
	for _, p in a.parts do
		local root = p.AssemblyRootPart
		if root and not seen[root] and not root.Anchored then
			seen[root] = true
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X * k, v.Y, v.Z * k)
		end
	end
end

function Arcade.blockAt(a, n: Vector3, along: number)
	local ch = a.chassis
	local into = ch.AssemblyLinearVelocity:Dot(n) - along
	if into > 0 then
		addVelocity(a, -n * into)
		a.lastVel = ch.AssemblyLinearVelocity -- (our own change: not an impact)
	end
	a.blockUntil = math.max(a.blockUntil or 0, os.clock() + (C.Crash.BlockGrace or 0.6))
end

local function setAir(a, on: boolean, cf: CFrame?, resp: number?, torque: number?)
	local air = a.air
	if not air then
		return
	end
	if on then
		air.CFrame = cf :: CFrame
		air.Responsiveness = resp or C.AirControl.Responsiveness
		air.MaxTorque = (torque or C.AirControl.MaxTorque) * (a.mass / 77)
		if not air.Enabled then
			air.Enabled = true
		end
	elseif air.Enabled then
		air.Enabled = false
	end
end

-- FLIP (DriveController: FLY double-tapped, or pressed next to another car). fwd / side = the
-- direction (+ = forward / right; none = a front flip); topSpeed = the car's cap (the push never
-- goes past BOOST's); over = going up and over another car: the push (flat, studs/s) that puts my
-- car over it as it passes (HopOver, at most PushOverMax, from anywhere at its level). Not during
-- a flip, a wreck or a roll onto a building face.
function Arcade.flip(a, fwd: number, side: number, topSpeed: number, over: Vector3?): boolean
	local F = C.Flip
	local ch = a.chassis
	local now = os.clock()
	if a.flipping or now < a.wreckUntil or a.attach or not ch.Parent or ch.Anchored then
		return false
	end
	fwd = if math.abs(fwd) < F.DeadZone then 0 else math.clamp(fwd, -1, 1)
	side = if math.abs(side) < F.DeadZone then 0 else math.clamp(side, -1, 1)
	if fwd == 0 and side == 0 then
		fwd = 1
	end
	local cf = ch.CFrame
	local dir = (cf.LookVector * fwd + cf.RightVector * side).Unit
	-- the car's top turns toward the flip direction, about its own axes
	local axis = cf.UpVector:Cross(dir).Unit
	local nose = math.abs(fwd) / (math.abs(fwd) + math.abs(side)) -- the front / back share of it
	-- (just jumped, the FLY press before this one: still a ground flip, the hop topped up to its own)
	local ground = over ~= nil or a.grounded or a.stickActive or a.height < F.GroundHeight
		or now - (a.jumpedAt or -math.huge) < F.DoubleTap + 0.1
	local n = if a.stickActive then a.stickNormal else Y
	local hop, dur = 0, F.AirTime
	if ground then
		-- up off the surface far enough for the long car to turn over (and over another car), the
		-- turn done just before it comes back down
		hop = if over then F.HopOver else F.HopSide + (F.HopFront - F.HopSide) * nose
		dur = math.max(F.MinTime, 2 * hop / a.g * F.GroundShare)
	end
	local vel = ch.AssemblyLinearVelocity
	local cap = topSpeed * (1 + C.Boost.TopSpeedBonus * (a.tune.BoostScale or 1))
	local push = Vector3.zero
	if over then
		local o = over - n * over:Dot(n)
		local m = o.Magnitude
		if m > 1e-3 then
			local u = o / m
			push = u * math.min(m, F.PushOverMax, math.max(0, cap - vel:Dot(u)))
		end
	else
		local along = dir - n * dir:Dot(n)
		if along.Magnitude > 1e-3 then
			along = along.Unit
			push = along * math.clamp(cap - vel:Dot(along), 0, F.Push)
		end
	end
	addVelocity(a, n * math.max(0, hop - math.max(0, vel:Dot(n))) + push)
	a.lastVel = ch.AssemblyLinearVelocity -- our own change, not an impact
	if a.stickActive then
		-- off a wall or loop: the Stick pull lets go for the flip
		a.lastStick = -math.huge
		a.stickBlockUntil = now + dur
	end
	a.tilt = nil
	a.upsideSince = nil
	a.flipUntil = 0 -- (the recovery gyro's, if it was righting the car)
	-- (over: TrafficController / PoliceController skip my car's hits and rams while it goes over)
	a.flipping = { start = now, dur = dur, axis = axis, rot0 = cf.Rotation, heading = a.heading, ground = ground, over = over ~= nil }
	if a.flip then
		a.flip.Enabled = false
	end
	setAir(a, false)
	return true
end

-- JUMP (DriveController: every single FLY press that isn't a flip; C.Jump): the car pops `speed`
-- studs/s up off the ground (or the Stick surface it rides) at once, keeping its own speed, like Rocket
-- League's jump. Only with the wheels on a surface (grounded: 2+ tyres touching): never in the air (off a
-- ledge or a platform), mid-flip, in a wreck or a roll onto a building face. Its touchdown is a landing (no
-- crash sound under WreckSpeed), and a flip started right after it is a ground flip (Arcade.flip).
-- -> jumped?
function Arcade.jump(a, speed: number): boolean
	local ch = a.chassis
	local now = os.clock()
	if a.flipping or now < a.wreckUntil or a.attach or not ch.Parent or ch.Anchored then
		return false
	end
	if not a.grounded then
		return false -- (driven off a ledge: FLY just lights the jets)
	end
	local n = if a.stickActive then a.stickNormal else Y
	local vel = ch.AssemblyLinearVelocity
	local add = speed - math.max(0, vel:Dot(n))
	if add <= 0 then
		return false
	end
	addVelocity(a, n * add)
	a.lastVel = ch.AssemblyLinearVelocity -- our own change, not an impact
	local air = 2 * speed / a.g
	if a.stickActive then
		-- off a wall or loop: the Stick pull lets go for the jump
		a.lastStick = -math.huge
		a.stickBlockUntil = now + air
	end
	a.jumpedAt = now
	a.flipLand = now + air + C.Flip.LandGrace -- its touchdown is a landing
	return true
end

-- speed = the car's forward speed (studs/s); topSpeed = its cap (attribute TopSpeed)
function Arcade.step(a, dt: number, speed: number, topSpeed: number, input: any?)
	local ch = a.chassis
	if not ch.Parent or ch.Anchored then
		stepSteady(a, dt, Y, false)
		return
	end
	local now = os.clock()
	local cf = ch.CFrame
	local upC = cf.UpVector
	local vel = ch.AssemblyLinearVelocity
	local M, g = a.mass, a.g
	local r = a.tune.Rig.WheelRadius
	local AC = C.AirControl

	-- impacts: a sudden velocity change (walls, cops, landing flat); a flip's own touchdown is a
	-- landing, not a crash (no sound), unless it is hard enough to wreck
	local dv = (vel - a.lastVel).Magnitude
	a.lastVel = vel
	local pf = a.flipping
	local flipLanding = now < (a.flipLand or 0) or (pf ~= nil and now - pf.start > pf.dur * C.Flip.FinishShare)
	if dv > C.Crash.ImpactMin and now - a.impactAt > 0.25 and not (flipLanding and dv <= cfgAll.Crash.WreckSpeed) then
		a.impact = dv
		a.impactAt = now
		if dv > cfgAll.Crash.WreckSpeed and now >= (a.blockUntil or 0) then
			a.wreckUntil = now + C.Crash.Hold -- let it tumble on its own
			a.tilt = nil
		end
	end

	-- tyre contacts (the world, plus this car's own helper parts: ramps, wall-ride pipes)
	local contacts, stickHit = 0, false
	local stickPart: BasePart? = nil
	local stickScale = 1
	local sumN = Vector3.zero
	local probeDir = -upC * (r + C.Stick.Reach)
	local as = a.assist
	local onWallHelper = false
	for _, w in a.wheels do
		local res = workspace:Raycast(w.Position, probeDir, a.rayParams)
		local stuck = res ~= nil and isStick(res.Instance)
		local scale = 1
		if as then
			-- (a helper part flush with the real surface counts: a flat building's wall)
			local ar, item = Assist.probe(as, w.Position, probeDir)
			if ar and (not res or ar.Distance < res.Distance + 0.1) then
				res = ar
				local k = Assist.stickScale(as, ar.Instance)
				stuck = k ~= nil
				scale = k or 1
				if item and (item.kind == "wall" or item.kind == "wallface") then
					onWallHelper = true
				end
			end
		end
		a.wheelHits[w] = res
		if res then
			contacts += 1
			sumN += res.Normal
			if stuck then
				stickHit = true
				if not stickPart then
					stickPart = res.Instance
					stickScale = scale
				end
			end
		end
	end
	a.contacts = contacts
	local grounded = contacts >= 2
	a.grounded = grounded
	if stickHit then
		a.lastStickSeen = now
	end
	if stickHit and now >= a.stickBlockUntil then
		a.lastStick = now
		a.stickSurface = stickScale
		if sumN.Magnitude > 1e-3 then
			a.stickNormal = sumN.Unit
		end
	end
	-- the grace only bridges bumps between bands: once the surface is out of reach (driven
	-- off a lip, a wall's end or a loop's edge) gravity is world gravity again at once, or the
	-- surface pull would throw the car outward. Stalled on an overhang (wall, ceiling, loop
	-- top) the car lets go and falls instead of hanging there.
	if not stickHit and now - a.lastStick < C.Stick.Grace then
		local reach = (a.tune.Rig.ChassisY or 2) + r + C.Stick.GraceReach
		local near = workspace:Raycast(cf.Position, -upC * reach, a.rayParams)
		local nearStick = near ~= nil and isStick(near.Instance)
		if as then
			local ar = Assist.probe(as, cf.Position, -upC * reach)
			if ar and (not near or ar.Distance < near.Distance + 0.1) then
				nearStick = Assist.stickScale(as, ar.Instance) ~= nil
			end
		end
		if not nearStick then
			a.lastStick = -math.huge
		end
	end
	if now - a.lastStick < C.Stick.Grace and a.stickNormal.Y < C.Stick.OverhangY and vel.Magnitude < C.Stick.MinSpeed then
		a.slowSince = a.slowSince or now
		if now - a.slowSince > C.Stick.SlowFor then
			a.lastStick = -math.huge
			a.stickBlockUntil = now + C.Stick.DropFor
			a.slowSince = nil
		end
	else
		a.slowSince = nil
	end
	local stick = now - a.lastStick < C.Stick.Grace
	a.stickActive = stick
	a.up = if stick then a.stickNormal else Y
	local wrecked = now < a.wreckUntil

	-- FLIP (Arcade.flip): done when turned all the way (no spin left: level for the landing); a
	-- wreck, or the tyres finding ground again early, end it too (physics and the recovery gyro take
	-- over). While it runs the rig is spun onto its timed angle (orientation, below).
	-- (near the end the wheels touching is the landing: it finishes the turn; a side flip's probes
	-- reach the ground sideways before the car is level)
	local fl = a.flipping
	if fl then
		local t = now - fl.start
		if wrecked or (grounded and t > 0.15 and t < fl.dur * C.Flip.FinishShare) then
			a.flipping, fl = nil, nil
		elseif t >= fl.dur then
			a.flipping, fl = nil, nil
			a.flipLand = now + C.Flip.LandGrace
			addSpin(a, -ch.AssemblyAngularVelocity)
			a.lastVel = ch.AssemblyLinearVelocity
		end
	end

	-- (round 2) flying into a building: the tyres on its wall-ride helpers end the flight (not
	-- a flight just started off a wall: the Stick block after take-off covers that)
	if a.flying and onWallHelper and now >= a.stickBlockUntil then
		a.flying = false
		a.endFly = true
	end
	-- the roll onto a building face (AChassis/WallRide): done once the tyres are on it, else
	-- given up (timed out, crashed, came down on the street)
	local at = a.attach
	if at then
		if stick then
			at.touched = at.touched or now
		end
		local done = at.touched ~= nil and (contacts >= 3 or now - at.touched > 0.15)
		if done or wrecked or now > at.timeout or (grounded and not stick) then
			a.attach = nil
			at = nil
		end
	end

	-- heading: kept through a flip (the camera doesn't swing round as the nose goes over), along
	-- the surface when stuck to one, the slide while tumbling, else flat
	if fl then
		a.heading = fl.heading
	elseif stick then
		local l = cf.LookVector - a.up * cf.LookVector:Dot(a.up)
		a.heading = if l.Magnitude > 1e-3 then l.Unit else a.heading
	elseif at then
		a.heading = cf.LookVector -- rolling onto a face: along the car (the camera turns with it)
	elseif wrecked and Vector3.new(vel.X, 0, vel.Z).Magnitude > 8 then
		a.heading = flat(vel)
	else
		a.heading = flat(if math.abs(cf.LookVector.Y) < 0.95 then cf.LookVector else -cf.UpVector)
	end

	-- Stick guides (no steering input only):
	--   LOOPS (LoopSegment, attribute StickGuide = true): loops shift sideways as they turn
	--     (the exit lane runs beside the entry), so the heading and velocity yaw about the
	--     surface normal onto the segment's axis when within AssistAngle, and the car slides
	--     back to the centre line, or it would drift into a side rail and grind to a stop.
	--     (The axis is the segment's GuideAxis attribute: road pieces sit square to the loop so
	--     their joints leave no step, so their own LookVector doesn't follow the shift.)
	--   WALLS (WallRide, TunnelPanel, HalfPipeWall, attribute StickGuide = "wall"), on their
	--     steep part only: the heading eases back along the wall, aimed WallDescent below
	--     level, at WallAssist when within WallAssistAngle, so a car steered up a wall levels
	--     out, rides along it and arcs back down instead of climbing straight off the top.
	--   BUILDING WALLS (AChassis/WallRide's wall, attribute StickGuide = "climb", round 2,
	--     user: "make it so you can climb them driving from an angle too"): a car heading up the
	--     face (within BuildingRide.ClimbAngle of straight up) turns on up it at ClimbAssist, so
	--     an angled entry becomes a climb, IF the face has room for that turn before its end
	--     (the distance a turn like that still runs along the face is speed / ClimbAssist x
	--     Si(angle from up)); otherwise, or riding along level, it levels out and arcs back down
	--     DescendAngle below level (it never goes off a face's side end high up a tall
	--     building); one already heading down more steeply (steered down) is left alone.
	local guide: string? = nil
	if stickHit and stickPart and now >= a.stickBlockUntil and not wrecked and math.abs((input and input.steer) or 0) < 0.3 then
		local tag = stickPart:GetAttribute("StickGuide")
		if stickPart.Name == "LoopSegment" or tag == true then
			guide = "loop"
		elseif tag == "tube" then -- TUBE 2026-11-24
			guide = "tube"
		elseif (WALL_GUIDE[stickPart.Name] or tag == "wall") and math.abs(a.stickNormal.Y) < C.Stick.WallSteepY then
			guide = "wall"
		elseif tag == "climb" and math.abs(a.stickNormal.Y) < C.Stick.WallSteepY then
			guide = "climb"
		end
	end
	-- building walls: climb or arc down (see above); the target heading, rate and window
	local climbAxis, climbRate, climbMax = nil, nil, nil
	if guide == "climb" then
		guide = nil
		local BR = C.BuildingRide
		local n = a.stickNormal
		local up = Y - n * n.Y
		local hd = cf.LookVector - n * cf.LookVector:Dot(n)
		local item = as and Assist.itemOf(as, stickPart)
		local face = item and item.data and item.data.face
		if face and up.Magnitude > 0.2 and hd.Magnitude > 0.2 then
			up, hd = up.Unit, hd.Unit
			local angUp = math.acos(math.clamp(up:Dot(hd), -1, 1))
			local sgn = if hd:Dot(face.t) >= 0 then 1 else -1
			local room = face.hw - BR.EdgeMargin - sgn * (cf.Position - face.P):Dot(face.t)
			-- along-face distance a turn up at ClimbAssist still covers: speed / k x Si(angle)
			local x = angUp
			local si = x - x ^ 3 / 18 + x ^ 5 / 600 - x ^ 7 / 35280
			local run = vel.Magnitude / BR.ClimbAssist * si + BR.ClimbMargin
			if angUp < BR.ClimbAngle and room >= run then
				guide, climbAxis, climbRate, climbMax = "climb", up, BR.ClimbAssist, BR.ClimbAngle
			elseif hd:Dot(up) > -math.sin(BR.DescendAngle) then
				local dsc = BR.DescendAngle
				guide = "descend"
				climbAxis = (face.t * (sgn * math.cos(dsc)) - up * math.sin(dsc)).Unit
				climbRate, climbMax = BR.DescendAssist, C.Stick.WallAssistAngle
			end
		end
	end
	if guide == "tube" then -- TUBE 2026-11-24: the corkscrew's heading, turned to as the building walls' are
		guide = nil
		local ax = tubeAxis(stickPart :: BasePart, a.stickNormal, cf.LookVector, cf.Position, vel)
		if ax then
			guide, climbAxis, climbRate, climbMax = "tube", ax, TUBE.Rate, math.pi
		end
	end
	if guide then
		local n = a.stickNormal
		local axis
		if climbAxis then
			axis = climbAxis
		else
			axis = stickPart:GetAttribute("GuideAxis") or stickPart.CFrame.LookVector
			axis -= n * axis:Dot(n)
		end
		local hd = cf.LookVector - n * cf.LookVector:Dot(n)
		if axis.Magnitude > 0.2 and hd.Magnitude > 0.2 then
			axis, hd = axis.Unit, hd.Unit
			if not climbAxis and axis:Dot(hd) < 0 then
				axis = -axis
			end
			if guide == "wall" then
				-- aim a little downhill along the wall: the rider arcs back down to the road
				-- before the wall ends (steering up holds the line longer)
				local upT = Y - n * n.Y
				if upT.Magnitude > 0.1 then
					local b = C.Stick.WallDescent
					axis = (axis * math.cos(b) - upT.Unit * math.sin(b)).Unit
				end
			end
			local ang = math.acos(math.clamp(axis:Dot(hd), -1, 1))
			local maxAng = if guide == "loop" then C.Stick.AssistAngle elseif climbAxis then climbMax else C.Stick.WallAssistAngle
			local rate = if guide == "loop" then C.Stick.Assist elseif climbAxis then climbRate else C.Stick.WallAssist
			if ang > 1e-3 and ang < maxAng then
				local sgn = if hd:Cross(axis):Dot(n) >= 0 then 1 else -1
				local want = sgn * math.min(ang * rate, ang / math.max(dt, 1e-3))
				local have = ch.AssemblyAngularVelocity:Dot(n)
				addSpin(a, n * (want - have))
				-- turn the velocity along the surface by the same yaw this step
				local vt = vel - n * vel:Dot(n)
				local turned = CFrame.fromAxisAngle(n, want * dt):VectorToWorldSpace(vt)
				addVelocity(a, turned - vt)
			end
			-- loops: keep the car on the centre line (it never rides into the side rails)
			if guide == "loop" then
				local side = axis:Cross(n).Unit
				local off = (cf.Position - stickPart.Position):Dot(side)
				local wantLat = -off * C.Stick.Center
				local haveLat = vel:Dot(side)
				addVelocity(a, side * ((wantLat - haveLat) * math.clamp(dt * 8, 0, 1)))
			end
		end
	end

	-- height and air time
	if grounded then
		a.airTime = 0
		a.height = 0
		a.near = true
	else
		a.airTime += dt
		local res = workspace:Raycast(cf.Position, Vector3.new(0, -400, 0), a.rayParams)
		local ride = a.tune.Rig.ChassisY
		a.height = if res then math.max(0, res.Distance - ride) else 400
		a.near = a.height < 4
	end
	a.airborne = not grounded and not stick

	local jet = a.boosting or a.flying
	local top = worldTop() - 25

	-- air tilt state
	local steerIn = math.clamp((input and input.steer) or 0, -1, 1)
	local pitchIn = math.clamp((input and input.pitch) or 0, -1, 1)
	-- touch controls (C.TouchAir): the controls move the car in the air (flying: with a small fixed lean).
	-- (named touchFlat: a local `flat` hid the flat() helper below, so BOOST nose-up past the world's top
	-- errored, 14:57-16:0xZ 2026-10-31)
	local touchFlat = input ~= nil and input.flat == true
	local controlling = a.airborne and not wrecked and not at and not fl and (a.airTime > AC.Delay or jet)
	local yawRate = 0
	if at then
		a.tilt = nil -- the roll flies the car (air tilt starts afresh if it is given up)
	elseif controlling then
		local t = a.tilt
		if not t then
			local lv = cf.LookVector
			t = {
				yaw = math.atan2(-a.heading.X, -a.heading.Z),
				pitch = math.clamp(math.asin(math.clamp(lv.Y, -1, 1)), -AC.MaxPitch, AC.MaxPitch),
				roll = math.clamp(-math.asin(math.clamp(cf.RightVector.Y, -1, 1)), -AC.MaxRoll, AC.MaxRoll),
			}
			-- just off a wall or loop (Stick): the car's roll is the wall's, not a banked turn,
			-- so start level (no carve across the road; it rights itself for the landing)
			if now - a.lastStickSeen < C.Stick.AirLevelAfter then
				t.roll = 0
				t.pitch = math.clamp(t.pitch, -0.35, 0.35)
			end
			a.tilt = t
			a.flatYaw = 0
		end
		if touchFlat and a.flying then
			-- touch, flying (user, 2026-10-31: "it tilts too slow side to side and backwards it should be normal
			-- like pc/console for those just not for the foward joystick", "back isnt as bad as side to side, but
			-- it can tilt back more", "foward can even tilt foward a little more"): the sides and back work as on a
			-- keyboard / gamepad (the bank turns it, the nose comes up while held); forward (stick up / GAS) leans
			-- the nose down a fixed TouchAir.Lean x the stick and never further (the TouchAir push carries it
			-- forward: forces below), easing back level when let go (a nose-up from back stays, as on a keyboard).
			-- (For ~15 min every direction was a fixed 8-degree lean with a push / slide and no turn.)
			local TA = C.TouchAir
			if math.abs(steerIn) > 0.05 then
				t.roll += steerIn * AC.RollRate * dt
			else
				t.roll *= math.exp(-AC.RollReturn * dt)
			end
			if pitchIn > 0.05 then
				t.pitch += (-pitchIn * TA.Lean - t.pitch) * (1 - math.exp(-TA.LeanRate * dt))
			elseif pitchIn < -0.05 then
				t.pitch -= pitchIn * AC.PitchRate * dt
			elseif t.pitch < 0 then
				t.pitch *= math.exp(-TA.Level * dt)
			end
		elseif touchFlat then
			-- touch, not flying (a ramp jump; BOOST alone): whatever tilt it left the ground with eases level, and
			-- with the jets off the nose still follows its arc a little, as with no input on a keyboard
			local lv = math.exp(-C.TouchAir.Level * dt)
			t.roll *= lv
			if jet then
				t.pitch *= lv
			else
				local horiz = Vector3.new(vel.X, 0, vel.Z).Magnitude
				local arc = if horiz > 20 then math.clamp(math.atan2(vel.Y, horiz), -0.9, 0.9) * C.Air.Pitch else 0
				t.pitch += (arc - t.pitch) * math.clamp(1.5 * dt, 0, 1)
			end
		else
			-- roll (bank): steer tilts, released it eases back
			if math.abs(steerIn) > 0.05 then
				t.roll += steerIn * AC.RollRate * dt
			else
				t.roll *= math.exp(-AC.RollReturn * dt)
			end
			-- pitch: W/S tilt the nose; with no input on a plain jump the nose follows the arc a bit
			if math.abs(pitchIn) > 0.05 then
				t.pitch -= pitchIn * AC.PitchRate * dt
			elseif not jet then
				local horiz = Vector3.new(vel.X, 0, vel.Z).Magnitude
				local arc = if horiz > 20 then math.clamp(math.atan2(vel.Y, horiz), -0.9, 0.9) * C.Air.Pitch else 0
				t.pitch += (arc - t.pitch) * math.clamp(1.5 * dt, 0, 1)
			end
		end
		-- landing: ease level when coming down close to the ground (not while flying)
		if not a.flying and vel.Y < 0 and a.height < AC.AutoLevelHeight then
			local k = math.exp(-AC.AutoLevelRate * dt)
			t.roll *= k
			if touchFlat or math.abs(pitchIn) <= 0.05 then
				t.pitch *= k
			end
		end
		-- close to the ground the tilt is limited, W / S held too, unless the car is on its way up off a ramp: small
		-- within half of AutoLevelHeight, and over the rest of that height MaxPitch shrinks to it, so the nose or
		-- tail never gets there first. (2026-11-02, user asked to fix a car standing on its nose: the limit began at
		-- half the height and only while falling. With W held, a car off a wall's end came down at MaxPitch; its
		-- nose's tip holds `height` at 5.5 with no wheel down, so it stayed airborne and stood there until W let go.)
		if not a.flying and vel.Y < AC.AutoLevelClimb and a.height < AC.AutoLevelHeight then
			local half = AC.AutoLevelHeight * 0.5
			local lim = AC.LandTilt + (AC.MaxPitch - AC.LandTilt) * math.clamp((a.height - half) / half, 0, 1)
			t.pitch = math.clamp(t.pitch, -lim, lim)
			if a.height < half then
				t.roll = math.clamp(t.roll, -AC.LandTilt, AC.LandTilt)
			end
		end
		-- flying tilts less (it is a hover, the tilt steers it like a helicopter)
		local maxRoll = if a.flying then AC.FlyMaxRoll else AC.MaxRoll
		local maxPitch = if a.flying then AC.FlyMaxPitch else AC.MaxPitch
		t.roll = math.clamp(t.roll, -maxRoll, maxRoll)
		t.pitch = math.clamp(t.pitch, -maxPitch, maxPitch)
		if touchFlat and not a.flying then
			-- touch, not flying (a ramp jump): the sides turn it straight away (eased in over ~0.15 s), no bank
			-- needed (flying, the bank turns it like on a keyboard: below). The turn is spun in directly and the
			-- level-keeping target sits just ahead of the car's own heading, so it turns at that rate and stops
			-- as the stick lets go (a target integrated on its own ran ~0.7 rad ahead of the car at full turn: it
			-- kept turning ~50 degrees after release)
			local TA = C.TouchAir
			local cur = a.flatYaw or 0
			local want = -TA.TurnRate * steerIn
			a.flatYaw = cur + (want - cur) * math.clamp(TA.TurnEase * dt, 0, 1)
			yawRate = a.flatYaw
			addSpin(a, Y * (yawRate - ch.AssemblyAngularVelocity.Y))
			t.yaw = math.atan2(-a.heading.X, -a.heading.Z) + yawRate * TA.Lead
		else
			-- banking turns the heading
			yawRate = -AC.TurnRate * math.sin(t.roll) / math.sin(AC.MaxRoll)
			t.yaw += yawRate * dt
		end
	elseif not a.airborne or wrecked then
		a.tilt = nil
		a.flatYaw = 0
	end

	-- forces
	local force = Vector3.zero
	if stick then
		local n = a.stickNormal
		-- curvature: how fast the surface normal turns under the car. On a loop or a pipe the
		-- curve itself presses the car in (v x turn rate); the Stick pull backs off by that
		-- much (down to MinGravity) so tight loops at speed don't bottom the suspension.
		local pn = a.prevStickNormal or n
		local turn = math.acos(math.clamp(pn:Dot(n), -1, 1)) / math.max(dt, 1e-3)
		a.prevStickNormal = n
		a.curve = (a.curve or 0) + (turn - (a.curve or 0)) * math.clamp(dt * 12, 0, 1)
		local vt = (vel - n * vel:Dot(n)).Magnitude
		local pull = math.max(C.Stick.MinGravity, C.Stick.Gravity - vt * a.curve / g)
		force += Y * (M * g) - n * (M * g * pull)
		-- a share of real gravity along the surface: on a wall the car arcs back down unless
		-- it is steered up a little (a wall ride, not a road), loops and pipes keep a feel
		-- of up and down; zero on flat ground and at the very top of a loop
		-- (a wall-ride pipe at a building's foot carries a car on up it with less of this, but
		-- a slow one slides back down it like any other)
		local surf = if vel.Magnitude < C.Stick.MinSpeed then 1 else a.stickSurface
		force += (n * n.Y - Y) * (M * g * C.Stick.SurfaceGravity * surf)
	else
		a.prevStickNormal = nil
		a.curve = 0
	end
	if a.boosting and not fl then
		local B = C.Boost
		local power = (a.boostPower or 1) * (a.tune.BoostScale or 1) -- (x the body's BOOST, Tune.forCar)
		if vel:Dot(cf.LookVector) < topSpeed * (1 + B.TopSpeedBonus * power) then
			local nose = cf.LookVector
			if cf.Position.Y > top and nose.Y > 0 then
				nose = flat(nose)
			end
			force += nose * (M * B.Accel * power)
		end
	end
	if at then
		-- rolling onto a face: gravity held off (it goes in straight, then turns uphill); once
		-- a tyre is on it the Stick pull holds it
		if not stick then
			force += Y * (M * g)
		end
		-- where it will touch the helper surface now (the pipe's curve or the wall)
		local D, N, u = WallRide.attachSurface(at, cf.Position, vel)
		if not stick then
			at.D, at.N, at.u = D, N, u
		end
		-- its speed into the face turns uphill on the way (same speed), down to SoftIn by the time
		-- the tyres reach it (the Stick pull takes over Stick.Reach before that)
		local vN = -vel:Dot(N)
		if vN > at.soft then
			local acc = (vN * vN - at.soft * at.soft) / (2 * math.max(D - C.Stick.Reach, 0.3))
			local dvn = math.min(acc * dt, vN - at.soft)
			local nv = vel + (N + u) * dvn
			if nv.Magnitude > 1e-3 then
				nv = nv.Unit * vel.Magnitude
			end
			addVelocity(a, nv - vel)
			vel = nv
			a.lastVel = nv -- our own change, not an impact
		end
	end
	if fl then
		if a.flying then
			-- FLY held through a flip: the jets carry part of its weight the whole turn (straight up,
			-- not along the turning car), so it goes higher and flies on afterwards
			force += Y * (M * g * C.Flip.HoldLift)
		elseif not fl.ground then
			-- a flip in the air floats a little (Rocket League's dodge)
			force += Y * (M * g * (1 - C.Flip.AirGravity))
		end
	end
	if a.flying and not at and not fl then
		local F = C.Fly
		local upY = math.max(upC.Y, 0.3)
		-- the jets hold their climb when tilted (the tilt then pushes the car along)
		local lift = M * g * F.Lift / math.max(upY, 0.75)
		local vy = vel.Y
		local hoverH = if heistFlyFloor
			then math.min(a.height, math.max(0, cf.Position.Y - (a.tune.Rig.ChassisY or 2) - heistFlyFloor))
			else a.height -- (heist: the FLY floor)
		if hoverH > F.MaxHeight or cf.Position.Y > top then
			lift = M * (g - 3 * vy) / upY -- hover: hold height
		elseif vy > F.MaxRise then
			lift = M * (g - 4 * (vy - F.MaxRise)) / upY
		else
			lift -= M * F.Damping * math.max(vy, 0) / upY
		end
		lift = math.clamp(lift, 0, M * g * F.Lift * 1.4)
		force += upC * lift
	end
	if controlling and touchFlat and not a.flying then
		-- touch (C.TouchAir), not flying (a ramp jump): the flight path turns with the car (all of the turn: it
		-- goes where it faces)
		local vh = Vector3.new(vel.X, 0, vel.Z)
		force += (Y * yawRate):Cross(vh) * M
	elseif controlling then
		local vh = Vector3.new(vel.X, 0, vel.Z)
		force += (Y * (yawRate * AC.Carve)):Cross(vh) * M
		if jet and vel.Magnitude > 10 then
			-- with a jet burning the flight path swings toward the nose
			local want = cf.LookVector * vel.Magnitude
			local pull = (want - vel) * (M * AC.Follow)
			if a.flying and not a.boosting then
				pull = Vector3.new(pull.X, 0, pull.Z) * 0.5
			end
			force += pull
		end
		if touchFlat and a.flying and pitchIn > 0.05 then
			-- touch, flying forward (stick up / GAS; its small lean is set above): pushed along its heading up to
			-- its top speed (C.TouchAir). Back and the sides fly as on a keyboard / gamepad (the tilt does it)
			local TA = C.TouchAir
			local h = a.heading
			force += h * (M * TA.Accel * pitchIn * math.clamp((topSpeed - vel:Dot(h)) / TA.Soft, 0, 1))
		end
	end
	if grounded and not stick and not a.flying and not fl then
		local down = math.min(C.Downforce.PerSpeed2 * speed * speed, C.Downforce.MaxG * g)
		force += -upC * (M * down)
	end
	-- written only when it moved past 0.01 % (2026-10-25 perf pass: a write makes the engine
	-- recompute the constraint; parked or cruising it barely changes)
	local lastF = a.lastForce
	if a.force and (lastF == nil or (force - lastF).Magnitude > 1e-4 * math.max(force.Magnitude, 1)) then
		a.force.Force = force
		a.lastForce = force
	end

	-- orientation: a flip, the roll onto a face, air tilt control, else nothing (wheels on the
	-- ground, or a free tumble)
	if fl then
		-- the whole rig spun onto the flip's timed angle (smoothstep: slow off the ground, fast over
		-- the top, slow into the landing); wobble about the other axes is taken out as it goes
		setAir(a, false)
		local u = math.clamp((now - fl.start) / fl.dur, 0, 1)
		local target = CFrame.fromAxisAngle(fl.axis, 2 * math.pi * u * u * (3 - 2 * u)) * fl.rot0
		local eAxis, eAngle = (target * cf.Rotation:Inverse()):ToAxisAngle()
		if eAngle > math.pi then
			eAngle -= 2 * math.pi
		end
		local rate = 12 * math.pi * u * (1 - u) / fl.dur
		addSpin(a, fl.axis * rate + eAxis * (eAngle * C.Flip.Correction) - ch.AssemblyAngularVelocity)
		a.lastVel = ch.AssemblyLinearVelocity -- our own change, not an impact
	elseif at then
		-- (until it is done: the first tyre can touch before the turn is complete)
		local AIR = C.BuildingRide.Air
		setAir(a, true, WallRide.attachTarget(at, vel, at.D or at.D0), AIR.Responsiveness, AIR.MaxTorque)
	elseif controlling and a.tilt then
		local t = a.tilt
		local target = CFrame.fromAxisAngle(Y, t.yaw) * CFrame.Angles(t.pitch, 0, 0) * CFrame.Angles(0, 0, -t.roll)
		local active = jet or math.abs(steerIn) > 0.05 or (not touchFlat and math.abs(pitchIn) > 0.05)
		setAir(a, true, target, AC.Responsiveness, if active then AC.MaxTorque else C.Air.MaxTorque * 4)
	else
		setAir(a, false)
	end
	stepSteady(a, dt, upC, grounded and not stick and not a.flying and not fl and not at and not wrecked and now >= a.flipUntil and vel.Magnitude >= C.Steady.MinSpeed)
	if grounded and C.Awake.Nudge > 0 then
		local v = ch.AssemblyLinearVelocity
		if v.Magnitude < C.Awake.Below then
			a.awakeSign = -(a.awakeSign or 1)
			ch.AssemblyLinearVelocity = v + Y * (C.Awake.Nudge * a.awakeSign)
		end
	end

	-- recovery: stuck on its side or roof (not on a Stick surface)
	local flip = a.flip
	if flip then
		if now < a.flipUntil then
			flip.Enabled = true
		else
			flip.Enabled = false
			if not stick and not at and not fl and upC.Y < C.Recover.UpY and vel.Magnitude < C.Recover.MaxSpeed and not a.flying then
				a.upsideSince = a.upsideSince or now
				if now - a.upsideSince > C.Recover.After then
					a.upsideSince = nil
					a.flipUntil = now + C.Recover.Hold
					a.wreckUntil = 0
					addVelocity(a, Y * C.Recover.Lift)
				end
			else
				a.upsideSince = nil
			end
		end
	end

	-- helpers (2026-10-23): ramps up ledges, building wall-ride pipes (a fault in them must
	-- never stop the car: caught and reported once); none during a flip
	if a.assist and not fl then
		local okL, pop = pcall(Ledge.step, a.ledge, a, input)
		if not okL then
			if not a.ledgeWarned then
				a.ledgeWarned = true
				warn("[Arcade] Ledge: " .. tostring(pop))
			end
			pop = nil
		end
		if pop then
			-- a tyre pressed against a step: lift the leading axle at pop.up, turning about the
			-- trailing one, with a small push onto the step
			local arm = Vector3.new(pop.lead.X - pop.pivot.X, 0, pop.lead.Z - pop.pivot.Z)
			if arm.Magnitude > 1 then
				local w = arm.Unit:Cross(Y) * (pop.up / arm.Magnitude)
				if w:Cross(pop.lead - pop.pivot).Y < 0 then
					w = -w
				end
				local center = (a.weight or ch).AssemblyCenterOfMass
				addSpin(a, w)
				addVelocity(a, w:Cross(center - pop.pivot) + pop.push)
				a.lastVel = ch.AssemblyLinearVelocity -- our own change, not an impact
			end
		end
		local okW, kick = pcall(WallRide.step, a.wall, a, input)
		if not okW then
			if not a.wallWarned then
				a.wallWarned = true
				warn("[Arcade] WallRide: " .. tostring(kick))
			end
		elseif kick then
			addVelocity(a, kick) -- over the top of a building's wall: onto the roof
			a.lastVel = ch.AssemblyLinearVelocity -- our own change, not an impact
		end
	end
end

return Arcade
