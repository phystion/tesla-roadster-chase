--!strict
-- CarPhysics: the arcade car simulation, shared by the client that owns a player's car
-- (DriveController) and the server for police/AI cars (the chase agent's PoliceService).
-- Ported from the user's driving game (Shared.CarPhysics there) and generalised to any
-- "up": four raycast probes find the surface, a VectorForce holds ride height and
-- supplies gravity, a plane LinearVelocity drives along the heading, AlignOrientation
-- follows the surface. On "Stick" surfaces gravity follows the surface normal, so loops
-- and walls can be driven. All state lives in one plain table per car.
--
-- PUBLIC API
--   CarPhysics.makeChassis(name, opts?) -> Model
--       Builds an unparented car Model with PrimaryPart "Chassis" (invisible collider),
--       attachments Root/ProbeFL/FR/RL/RR and the constraints Steer (AlignOrientation),
--       DriveVelocity (LinearVelocity) and HoverForce (VectorForce).
--       opts = { size: Vector3?, ride: number? } (defaults DriveConfig.ChassisSize/RideHeight).
--       Parent it, then hand network ownership to whoever steps it.
--   CarPhysics.new(model) -> Car          state table for a model built by makeChassis
--   CarPhysics.step(car, dt, throttle -1..1, steer -1..1)
--       Call every PreSimulation on the machine that owns the chassis physics.
--       Steer +1 = right. Does nothing while the chassis is anchored.
--   CarPhysics.autopilot(car) -> (throttle, steer)
--       Road-following input toward the model attribute AutopilotTarget (Vector3) at
--       AutopilotSpeed (studs/s), via Shared.RoadNetwork when present. Sets
--       AutopilotArrived. Backs up and re-routes when stuck.
--   CarPhysics.steerToward(car, point, desiredSpeed) -> (throttle, steer)
--       Direct pursuit input (no road network), e.g. a cop ramming a close target.
--   CarPhysics.fly(car, dt, point, speed)  AI flight on the jets toward a point (police)
--   CarPhysics.rocket(car, seconds?)       boost jump off the current surface
--   CarPhysics.roll(car, dir)              air barrel roll, dir +1 right / -1 left
--   CarPhysics.crash(car, impulse, severity?)  a hit: below Crash.WreckSpeed closing speed a
--       bump (speed loss + bounce, no spin); above it a wreck (see wreck)
--   CarPhysics.wreck(car, impulse, severity)  the arcade controller lets go and the chassis,
--       grown to the car's full height, tumbles as a free rigid body; once it settles it is
--       set back on its wheels. Also triggered by slamming into walls/cops at speed.
--   CarPhysics.reset(car)                  forget heading/speed (after a teleport)
--   CarPhysics.refreshFilter(car)          re-read what the probes ignore (call every few s)
--   CarPhysics.rollAngle(car) -> radians   visual barrel-roll angle about the car's Z axis
--   CarPhysics.telemetry(car?) -> { speed, steer, yawRate, grounded, mph, reversing,
--       height, airTime, stick, rocket, rolling }
--   CarPhysics.flat(v) -> unit Vector3 on the XZ plane
--   CarPhysics.config = DriveConfig
--
-- MODEL ATTRIBUTES READ (all optional)
--   TopSpeed, Accel, GripScale     upgrade stats (VehicleService sets them from Config.stats)
--   SpeedScale                     extra multiplier on the speed cap
--   RideHeight                     chassis centre above the road
--   NoStick = true                 never stick to Stick surfaces (police)
--   SpikedUntil                    workspace:GetServerTimeNow() deadline: less grip, lower top speed
--   Frozen = true                  brakes to a stop, no input
--   AutopilotTarget, AutopilotSpeed  for CarPhysics.autopilot

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local cfg = require(script.Parent:WaitForChild("DriveConfig"))
local Config = require(script.Parent:WaitForChild("Config"))

local CarPhysics = {}
CarPhysics.config = cfg

local Y = Vector3.yAxis
local PROBES = { "FL", "FR", "RL", "RR" }
local IS_CLIENT = RunService:IsClient()

export type Route = { target: Vector3, pts: { Vector3 }, i: number, made: number }
export type Car = {
	model: Model,
	chassis: BasePart,
	offWire: boolean?, -- its constraints are off replication (CarPhysics.offWire)
	ao: AlignOrientation?,
	lv: LinearVelocity?,
	vf: VectorForce?,
	probes: { Attachment },
	rayParams: RaycastParams,
	speed: number,
	lastSpeed: number,
	steer: number,
	heading: Vector3?,
	up: Vector3,
	grounded: boolean,
	near: boolean,
	height: number,
	airTime: number,
	yawRate: number,
	lastStick: number,
	stickBlockUntil: number,
	stickActive: boolean,
	rocketUntil: number,
	rollStart: number,
	rollDir: number,
	bumpUntil: number,
	wreckStart: number?,
	wreckSize: Vector3?,
	wreckPhys: PhysicalProperties?,
	route: Route?,
	stuckSince: number?,
	reverseUntil: number?,
	reverseSteer: number,
}

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude < 1e-4 then
		return Vector3.new(0, 0, -1)
	end
	return f.Unit
end
CarPhysics.flat = flat

-- v projected onto the plane perpendicular to up, normalised (fallback when degenerate).
local function tangent(v: Vector3, up: Vector3, fallback: Vector3?): Vector3
	local t = v - up * v:Dot(up)
	if t.Magnitude < 1e-3 then
		local f = fallback or Vector3.new(0, 0, -1)
		t = f - up * f:Dot(up)
		if t.Magnitude < 1e-3 then
			t = up:Cross(Vector3.xAxis)
		end
	end
	return t.Unit
end

local function isStick(part: Instance): boolean
	if CollectionService:HasTag(part, "Stick") then
		return true
	end
	local parent = part.Parent
	return parent ~= nil and parent ~= workspace and CollectionService:HasTag(parent, "Stick")
end

-- Road network (map agent's module), loaded lazily and retried if it is missing.
local roadNet: any = nil
local roadNetTried = -math.huge
local function roads(): any
	if roadNet then
		return roadNet
	end
	if os.clock() - roadNetTried < 5 then
		return nil
	end
	roadNetTried = os.clock()
	local m = script.Parent:FindFirstChild("RoadNetwork")
	if m and m:IsA("ModuleScript") then
		local ok, r = pcall(require, m)
		if ok and type(r) == "table" then
			roadNet = r
		end
	end
	return roadNet
end

-- Chassis ------------------------------------------------------------------------------

function CarPhysics.makeChassis(name: string, opts: { size: Vector3?, ride: number? }?): Model
	local size = (opts and opts.size) or cfg.ChassisSize
	local ride = (opts and opts.ride) or cfg.RideHeight
	local model = Instance.new("Model")
	model.Name = name
	local ch = Instance.new("Part")
	ch.Name = "Chassis"
	ch.Size = size
	ch.Transparency = 1
	ch.CastShadow = false
	ch.Material = Enum.Material.SmoothPlastic
	for _, face in { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" } do
		(ch :: any)[face] = Enum.SurfaceType.Smooth
	end
	ch.CustomPhysicalProperties = PhysicalProperties.new(cfg.Density, 0.15, 0, 1, 1)
	ch.CanCollide = true
	ch.CanTouch = true
	ch.CanQuery = true
	ch.Parent = model
	model.PrimaryPart = ch

	local root = Instance.new("Attachment")
	root.Name = "Root"
	root.Parent = ch
	for _, key in PROBES do
		local a = Instance.new("Attachment")
		a.Name = "Probe" .. key
		a.Position = cfg.Probes[key]
		a.Parent = ch
	end

	local ao = Instance.new("AlignOrientation")
	ao.Name = "Steer"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = root
	ao.Responsiveness = cfg.AlignResponsiveness
	ao.MaxTorque = math.huge
	ao.MaxAngularVelocity = cfg.AlignMaxAngular
	ao.RigidityEnabled = false
	ao.CFrame = CFrame.identity
	ao.Parent = ch

	local lv = Instance.new("LinearVelocity")
	lv.Name = "DriveVelocity"
	lv.Attachment0 = root
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	lv.MaxForce = 0
	lv.PlaneVelocity = Vector2.zero
	lv.Parent = ch

	local vf = Instance.new("VectorForce")
	vf.Name = "HoverForce"
	vf.Attachment0 = root
	vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.ApplyAtCenterOfMass = true
	vf.Force = Vector3.zero
	vf.Parent = ch

	model:SetAttribute("RideHeight", ride)
	return model
end

-- State --------------------------------------------------------------------------------

function CarPhysics.new(model: Model): Car
	local ch = model.PrimaryPart :: BasePart
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local probes = {}
	for i, key in PROBES do
		probes[i] = ch:FindFirstChild("Probe" .. key) :: Attachment
	end
	local car: Car = {
		model = model,
		chassis = ch,
		ao = ch:FindFirstChild("Steer") :: AlignOrientation?,
		lv = ch:FindFirstChild("DriveVelocity") :: LinearVelocity?,
		vf = ch:FindFirstChild("HoverForce") :: VectorForce?,
		probes = probes,
		rayParams = params,
		speed = 0,
		lastSpeed = 0,
		steer = 0,
		heading = nil,
		up = Y,
		grounded = false,
		near = false,
		height = 0,
		airTime = 0,
		yawRate = 0,
		lastStick = -math.huge,
		stickBlockUntil = 0,
		stickActive = false,
		rocketUntil = 0,
		rollStart = -math.huge,
		rollDir = 1,
		bumpUntil = 0,
		wreckStart = nil,
		wreckSize = nil,
		wreckPhys = nil,
		route = nil,
		stuckSince = nil,
		reverseUntil = nil,
		reverseSteer = 0,
	}
	CarPhysics.refreshFilter(car)
	return car
end

-- Probes ignore every car, character and client-local traffic/effects: only the world counts.
-- A server-driven car: step rewrites these constraints every physics frame, and every write goes to each client
-- holding the car, though clients only use the chassis' physics (3 patrols: 26.9 KB/s with them, 3.1 without, measured
-- 2026-11-03). The server's camera doesn't replicate its children and constraints work the same there. They go with
-- the model.
function CarPhysics.offWire(car: Car): Car
	local cam = workspace.CurrentCamera
	local ao, lv, vf = car.ao, car.lv, car.vf
	if cam and ao and lv and vf then
		ao.Parent = cam
		lv.Parent = cam
		vf.Parent = cam
		car.offWire = true
		car.model.Destroying:Once(function()
			ao:Destroy()
			lv:Destroy()
			vf:Destroy()
		end)
	end
	return car
end

-- Is this point under water? Terrain water, read from its 4-stud cell: a ray that starts inside water sees no water at all, so a ray only works near the
-- surface, and the sea is 17 studs deep. At least half full: the sea's top cell reads 0.25 and lies over the surface you see.
function CarPhysics.inWater(pos: Vector3): boolean
	local x, y, z = math.floor(pos.X / 4) * 4, math.floor(pos.Y / 4) * 4, math.floor(pos.Z / 4) * 4
	local cell = Region3.new(Vector3.new(x, y, z), Vector3.new(x + 4, y + 4, z + 4))
	local ok, channels = pcall(function()
		return workspace.Terrain:ReadVoxelChannels(cell, 4, { "LiquidOccupancy" })
	end)
	return ok and channels.LiquidOccupancy[1][1][1] >= 0.5
end

function CarPhysics.refreshFilter(car: Car)
	local list: { Instance } = { car.model }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects" } do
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
	if IS_CLIENT and workspace.CurrentCamera then
		table.insert(list, workspace.CurrentCamera)
	end
	car.rayParams.FilterDescendantsInstances = list
end

function CarPhysics.reset(car: Car)
	if car.wreckStart then
		local ch = car.chassis
		if car.wreckSize then
			ch.Size = car.wreckSize
		end
		ch.CustomPhysicalProperties = car.wreckPhys
		if car.ao then
			car.ao.Enabled = true
		end
		car.wreckStart, car.wreckSize, car.wreckPhys = nil, nil, nil
		car.model:SetAttribute("Wrecked", nil)
	end
	car.bumpUntil = 0
	car.speed = 0
	car.lastSpeed = 0
	car.steer = 0
	car.heading = nil
	car.up = Y
	car.lastStick = -math.huge
	car.stickActive = false
	car.rocketUntil = 0
	car.rollStart = -math.huge
	car.airTime = 0
	car.route = nil
end

-- Actions ------------------------------------------------------------------------------

function CarPhysics.rocket(car: Car, seconds: number?)
	if car.wreckStart then
		return
	end
	local ch = car.chassis
	local now = os.clock()
	local dur = seconds or car.model:GetAttribute("RocketSeconds") or cfg.Rocket.Seconds
	car.rocketUntil = now + dur
	car.speed += cfg.Rocket.SpeedBonus
	-- launch along the surface we are on, cancelling any velocity into it
	local up = car.up
	car.lastStick = -math.huge
	car.stickActive = false
	car.stickBlockUntil = now + cfg.StickBlockAfterRocket
	if not ch.Anchored then
		local v = ch.AssemblyLinearVelocity
		local into = math.min(0, v:Dot(up))
		ch.AssemblyLinearVelocity = v - up * into + up * cfg.Rocket.LaunchSpeed
	end
end

function CarPhysics.roll(car: Car, dir: number)
	if car.wreckStart then
		return
	end
	local ch = car.chassis
	car.rollStart = os.clock()
	car.rollDir = if dir < 0 then -1 else 1
	if not ch.Anchored then
		local h = car.heading or flat(ch.CFrame.LookVector)
		local right = h:Cross(car.up)
		if right.Magnitude > 1e-3 then
			ch.AssemblyLinearVelocity += right.Unit * car.rollDir * cfg.Roll.SideSpeed
		end
	end
end

function CarPhysics.rollAngle(car: Car?): number
	if not car then
		return 0
	end
	local k = (os.clock() - car.rollStart) / cfg.Roll.Time
	if k < 0 or k >= 1 then
		return 0
	end
	local e = k * k * (3 - 2 * k) -- smoothstep
	return -car.rollDir * e * 2 * math.pi
end

-- A hit. severity = closing speed in studs/s (defaults to the impulse's size). Slow hits bump
-- the car off (no spin-out: the user found that weird); fast ones wreck it.
function CarPhysics.crash(car: Car, impulse: Vector3, severity: number?)
	local sev = severity or impulse.Magnitude
	if sev >= cfg.Crash.WreckSpeed then
		CarPhysics.wreck(car, impulse, sev)
		return
	end
	local ch = car.chassis
	local h = car.heading or flat(ch.CFrame.LookVector)
	local along = impulse:Dot(h)
	car.speed = car.speed * cfg.Crash.BumpSpeedKeep + math.clamp(along * 0.5, -30, 30)
	car.bumpUntil = os.clock() + cfg.Crash.BumpLooseTime
	if not ch.Anchored then
		ch.AssemblyLinearVelocity += impulse * cfg.Crash.BumpKick
	end
end

function CarPhysics.isWrecked(car: Car?): boolean
	return car ~= nil and car.wreckStart ~= nil
end

function CarPhysics.wreck(car: Car, impulse: Vector3, severity: number)
	local ch = car.chassis
	if car.wreckStart or ch.Anchored then
		return
	end
	local W = cfg.Crash
	car.wreckStart = os.clock()
	car.rocketUntil, car.rollStart = 0, -math.huge
	car.lastStick, car.stickActive = -math.huge, false
	car.speed = 0
	-- let go: no hover, no drive, no orientation hold; real gravity takes over
	if car.ao then
		car.ao.Enabled = false
	end
	if car.lv then
		car.lv.MaxForce = 0
	end
	if car.vf then
		car.vf.Force = Vector3.zero
	end
	-- tumble on the whole body (not the thin hover slab), with grip and a little bounce
	car.wreckSize = ch.Size
	car.wreckPhys = ch.CustomPhysicalProperties
	ch.Size = Vector3.new(ch.Size.X, W.BodyHeight, ch.Size.Z)
	ch.CustomPhysicalProperties = PhysicalProperties.new(cfg.Density, W.Friction, W.Elasticity, 1, 1)
	local v = ch.AssemblyLinearVelocity
	local k = math.clamp((severity - W.WreckSpeed) / W.ViolentAbove, 0, 1)
	local fwd = flat(if v.Magnitude > 5 then v else ch.CFrame.LookVector)
	local right = fwd:Cross(Y).Unit
	local side = impulse:Dot(right)
	local hop = W.PopUp[1] + (W.PopUp[2] - W.PopUp[1]) * k
	ch.AssemblyLinearVelocity = v * W.KeepVelocity + impulse + Y * hop
	-- side hits barrel-roll away from the impact, head-on hits flip end over end
	local sideShare = math.clamp(math.abs(side) / math.max(1, impulse.Magnitude), 0.25, 1)
	local rate = W.Spin[1] + (W.Spin[2] - W.Spin[1]) * k
	local roll = rate * sideShare * (if side >= 0 then -1 else 1)
	local pitch = -rate * (1 - sideShare) * 0.8
	ch.AssemblyAngularVelocity = fwd * roll + right * pitch + Y * ((math.random() - 0.5) * rate * 0.6)
	car.model:SetAttribute("Wrecked", true)
end

-- Back on the wheels where the wreck came to rest, facing the way it was sliding.
local function recover(car: Car)
	local ch = car.chassis
	local ride = car.model:GetAttribute("RideHeight") or cfg.RideHeight
	if car.wreckSize then
		ch.Size = car.wreckSize
	end
	ch.CustomPhysicalProperties = car.wreckPhys
	local pos = ch.Position
	local look = ch.CFrame.LookVector
	local heading = flat(if math.abs(look.Y) < 0.9 then look else ch.CFrame.UpVector)
	local res = workspace:Raycast(pos + Y * 6, -Y * 40, car.rayParams)
	local groundY = if res then res.Position.Y else pos.Y - ride
	ch.AssemblyLinearVelocity = Vector3.zero
	ch.AssemblyAngularVelocity = Vector3.zero
	ch.CFrame = CFrame.lookAt(Vector3.new(pos.X, groundY + ride + 0.3, pos.Z), Vector3.new(pos.X, groundY + ride + 0.3, pos.Z) + heading)
	if car.ao then
		car.ao.Enabled = true
	end
	car.wreckStart, car.wreckSize, car.wreckPhys = nil, nil, nil
	car.heading = heading
	car.up = Y
	car.speed, car.lastSpeed = 0, 0
	car.model:SetAttribute("Wrecked", nil)
end

-- While wrecked: keep the controller off, let the camera follow the slide, and recover once
-- the car has come to rest (or after Crash.MaxSeconds).
local function stepWreck(car: Car)
	local ch = car.chassis
	local W = cfg.Crash
	if car.lv then
		car.lv.MaxForce = 0
	end
	if car.vf then
		car.vf.Force = Vector3.zero
	end
	local v = ch.AssemblyLinearVelocity
	if Vector3.new(v.X, 0, v.Z).Magnitude > 8 then
		car.heading = flat(v)
	end
	car.grounded, car.near = false, false
	local t = os.clock() - (car.wreckStart :: number)
	local settled = v.Magnitude < W.SettleSpeed and ch.AssemblyAngularVelocity.Magnitude < W.SettleSpin
	if (t > W.MinSeconds and settled) or t > W.MaxSeconds then
		recover(car)
	end
end

-- Step ---------------------------------------------------------------------------------

function CarPhysics.step(car: Car, dt: number, throttle: number, steerIn: number)
	local model = car.model
	local ch = car.chassis
	if ch.Anchored or not ch.Parent then
		return
	end
	local ao, lv, vf = car.ao, car.lv, car.vf
	if not ao or not lv or not vf or (ao.Parent ~= ch and not car.offWire) then
		car.ao = ch:FindFirstChild("Steer") :: AlignOrientation?
		car.lv = ch:FindFirstChild("DriveVelocity") :: LinearVelocity?
		car.vf = ch:FindFirstChild("HoverForce") :: VectorForce?
		ao, lv, vf = car.ao, car.lv, car.vf
		if not ao or not lv or not vf then
			return
		end
	end
	assert(ao and lv and vf)
	if car.wreckStart then
		stepWreck(car)
		return
	end
	dt = math.clamp(dt, 1 / 240, 1 / 20)
	local clock = os.clock()
	local serverNow = workspace:GetServerTimeNow()
	local ride = model:GetAttribute("RideHeight") or cfg.RideHeight
	local cf = ch.CFrame
	local mass = ch.AssemblyMass
	local g = workspace.Gravity
	local vel = ch.AssemblyLinearVelocity
	local noStick = model:GetAttribute("NoStick") == true

	-- ground probes: along the surface normal while on a surface, straight down in the air
	local probeUp = if car.grounded or car.stickActive then car.up else Y
	local reach = ride + 1.5 + cfg.ProbeLength
	local pts: { [string]: Vector3 } = {}
	local sumD, n = 0, 0
	local sumN = Vector3.zero
	local anyStick = false
	local stickPart: BasePart? = nil
	for i, key in PROBES do
		local a = car.probes[i]
		if a then
			local res = workspace:Raycast(a.WorldPosition + probeUp * 1.5, -probeUp * reach, car.rayParams)
			if res then
				pts[key] = res.Position
				sumD += res.Distance - 1.5
				sumN += res.Normal
				n += 1
				if not anyStick and not noStick and isStick(res.Instance) then
					anyStick = true
					stickPart = res.Instance :: BasePart
				end
			end
		end
	end
	local near = n >= 2
	local dist = if near then sumD / n else math.huge
	local contact = near and dist - ride <= cfg.ContactSlack

	-- surface normal: plane through the four hits (smooth over faceted loops), else the average
	local normal: Vector3? = nil
	if pts.FL and pts.FR and pts.RL and pts.RR then
		local nrm = (pts.FR - pts.RL):Cross(pts.FL - pts.RR)
		if nrm.Magnitude > 1e-3 then
			nrm = nrm.Unit
			if nrm:Dot(probeUp) < 0 then
				nrm = -nrm
			end
			normal = nrm
		end
	elseif near and sumN.Magnitude > 1e-3 then
		normal = sumN.Unit
	end

	-- Stick surfaces
	if anyStick and clock >= car.stickBlockUntil then
		car.lastStick = clock
	end
	local stickActive = not noStick and clock - car.lastStick < cfg.StickGrace
	car.stickActive = stickActive
	if normal and not stickActive and normal.Y < cfg.MinGroundNormalY then
		normal = nil -- a wall: not something to drive on
	end

	local targetUp, rate
	if normal then
		targetUp = normal
		rate = if stickActive then cfg.UpRateStick else cfg.UpRateGround
	elseif stickActive then
		targetUp = car.up
		rate = cfg.UpRateStick
	else
		targetUp = Y
		rate = cfg.UpRateAir
	end
	local prevUp = car.up
	local blended = car.up:Lerp(targetUp, math.clamp(dt * rate, 0, 1))
	car.up = if blended.Magnitude > 1e-3 then blended.Unit else targetUp
	local up = car.up
	-- how fast the surface curves under us: a loop needs this centripetal push from the wheels
	local curveAccel = -vel:Dot((up - prevUp) / dt)

	-- status
	local spiked = (model:GetAttribute("SpikedUntil") or 0) > serverNow
	local rocketOn = car.rocketUntil > clock

	if model:GetAttribute("Frozen") == true then
		throttle = if car.speed > 1 then -1 elseif car.speed < -1 then 1 else 0
		steerIn = 0
	end
	car.steer += (steerIn - car.steer) * math.clamp(dt * cfg.SteerResponse, 0, 1)

	-- speed caps (upgrades, spikes, rockets)
	local top = (model:GetAttribute("TopSpeed") or cfg.TopSpeed) * (model:GetAttribute("SpeedScale") or 1)
	local accel = (model:GetAttribute("Accel") or cfg.Accel) * cfg.AccelScale
	local grip = model:GetAttribute("GripScale") or 1
	if spiked then
		top *= cfg.Spike.TopSpeed
		grip *= cfg.Spike.Grip
	end
	local cap = top * (if rocketOn then cfg.Rocket.SpeedCap else 1)

	-- longitudinal speed (arcade)
	local look = tangent(cf.LookVector, up)
	local h = tangent(car.heading or look, up, look)
	local fwdSpeed = vel:Dot(h)
	local speed = car.speed
	if contact and not stickActive and math.abs(speed - fwdSpeed) > 12 then
		-- hit something (wall, cop, prop): a hard enough stop wrecks the car
		local lost = speed - fwdSpeed
		if lost > cfg.Crash.WreckSpeed and model:GetAttribute("Police") ~= true then
			CarPhysics.wreck(car, -h * lost * 0.3, lost)
			return
		end
		speed = fwdSpeed + math.sign(speed - fwdSpeed) * 12
	end
	if throttle > 0.05 then
		if speed < -1 then
			speed = math.min(0, speed + cfg.Brake * dt * throttle)
		elseif speed < cap then
			speed = math.min(cap, speed + accel * throttle * dt * (1 - cfg.AccelFalloff * math.max(speed, 0) / top))
		end
	elseif throttle < -0.05 then
		if speed > 1 then
			speed = math.max(0, speed - cfg.Brake * dt * -throttle)
		else
			speed = math.max(-cfg.ReverseSpeed, speed - accel * 0.7 * dt * -throttle)
		end
	elseif contact then
		local c = cfg.Coast * dt
		speed = if math.abs(speed) <= c then 0 else speed - math.sign(speed) * c
	end
	if rocketOn then
		speed = math.min(cap, math.max(speed, 0) + cfg.Rocket.Accel * dt)
	end
	if speed > cap then
		speed = math.max(cap, speed - cfg.OverSpeedDecel * dt)
	end
	if contact and not stickActive then
		-- a little real slope: slower uphill, faster downhill
		speed -= g * h.Y * 0.3 * dt
	end
	if not contact then
		speed *= 1 - cfg.AirDrag * dt
	end
	car.speed = speed

	-- heading
	if math.acos(math.clamp(h:Dot(look), -1, 1)) > cfg.MaxHeadingSlip then
		h = h:Lerp(look, 0.3).Unit
	end
	local absSpeed = math.abs(speed)
	local turnFactor = math.clamp(absSpeed / cfg.TurnFullAt, 0, 1)
	local turn = cfg.TurnRate + (cfg.TurnRateAtMax - cfg.TurnRate) * math.clamp(absSpeed / top, 0, 1)
	turn *= 0.5 + 0.5 * grip
	car.yawRate = -car.steer * turn * turnFactor * (if speed >= 0 then 1 else -1) * (if contact then 1 else cfg.AirSteer)
	if spiked and contact then
		car.yawRate += math.sin(clock * 9) * cfg.Spike.Wobble * turnFactor
	end
	h = (CFrame.fromAxisAngle(up, car.yawRate * dt) * h).Unit
	-- Stick assist: ease the heading onto the Stick part's own axis (loop and wall pieces run
	-- along one of their axes), so a helix loop or a long wall carries the car round it
	if stickPart and contact then
		local pcf = stickPart.CFrame
		local best, bestDot = nil, math.cos(cfg.StickAssistAngle)
		for _, axis in { pcf.LookVector, pcf.RightVector, pcf.UpVector } do
			if math.abs(axis:Dot(up)) < 0.45 then
				local a = tangent(axis, up)
				local d = a:Dot(h)
				if math.abs(d) > bestDot then
					best = if d > 0 then a else -a
					bestDot = math.abs(d)
				end
			end
		end
		if best then
			h = h:Lerp(best, math.clamp(dt * cfg.StickAssist, 0, 1)).Unit
		end
	end
	car.heading = h

	-- forces: cancel world gravity, apply our own (into Stick surfaces), suspension, rocket lift
	local gScale = if stickActive then cfg.StickGravity elseif contact then 1 else cfg.AirGravity
	local gravDir = if stickActive then -up else -Y
	local support = 0
	if near then
		local err = ride - dist
		local a = cfg.HoverK * err - cfg.HoverC * vel:Dot(up)
		local gIn = g * gScale * math.max(0, -gravDir:Dot(up))
		local maxG = cfg.MaxSupportG
		if stickActive then
			a += math.clamp(curveAccel, 0, g * 6)
			maxG = cfg.StickMaxSupportG
		end
		support = math.clamp(mass * (gIn + a), 0, mass * g * maxG)
	end
	local force = Y * (mass * g) + gravDir * (mass * g * gScale) + up * support
	if rocketOn then
		force += Y * (mass * g * cfg.Rocket.Lift)
	end
	vf.Force = force

	-- drive: velocity in the surface plane (horizontal plane in the air)
	local planeUp = if contact or stickActive then up else Y
	local hp = tangent(h, planeUp, look)
	local rp = hp:Cross(planeUp).Unit
	lv.PrimaryTangentAxis = rp
	lv.SecondaryTangentAxis = hp
	if contact then
		local loose = if car.bumpUntil > clock then cfg.Crash.BumpGrip else 1
		lv.MaxForce = mass * cfg.Grip * grip * loose
		lv.PlaneVelocity = Vector2.new(0, speed)
	else
		lv.MaxForce = mass * (if rocketOn then cfg.Rocket.Accel + 30 else cfg.AirGrip)
		-- keep the current sideways drift in the air (barrel-roll dodges, ramps at an angle)
		lv.PlaneVelocity = Vector2.new(vel:Dot(rp), speed)
	end

	-- orientation: follow the surface, lean into turns, squat on throttle, nose follows the arc in the air
	local accelLong = (speed - car.lastSpeed) / dt
	car.lastSpeed = speed
	local lean = math.clamp(-car.yawRate * speed * cfg.Lean, -0.09, 0.09)
	local squat = math.clamp(accelLong * cfg.Squat, -0.06, 0.06)
	local fwd = tangent(h, up, look)
	local right = fwd:Cross(up).Unit
	if not contact and not stickActive then
		local horiz = Vector3.new(vel.X, 0, vel.Z).Magnitude
		if horiz > 20 then
			local pitch = math.clamp(math.atan2(vel.Y, horiz), -0.9, 0.9) * cfg.AirPitch
			fwd = (CFrame.fromAxisAngle(right, pitch) * fwd).Unit
		end
	end
	local up2 = right:Cross(fwd).Unit
	ao.CFrame = CFrame.fromMatrix(Vector3.zero, right, up2) * CFrame.Angles(squat, 0, lean)

	-- telemetry
	car.grounded = contact
	car.near = near
	if contact then
		car.airTime = 0
		car.height = math.max(0, dist - ride)
	else
		car.airTime += dt
		if near then
			car.height = math.max(0, dist - ride)
		else
			-- far above the ground: one long ray for the rocket columns and stunt UI
			local res = workspace:Raycast(cf.Position, Vector3.new(0, -400, 0), car.rayParams)
			car.height = if res then math.max(0, res.Distance - ride) else 400
		end
	end
end

-- Flight (AI police, 2026-10-20: "cop cars can fly too like the tesla"): the four jets hold
-- the car up and it flies straight at `point` at up to `speed` studs/s, climbing or sinking
-- toward the point's height (capped under workspace.Map's WorldMax). Call instead of step
-- while airborne on purpose; when step takes over again the car simply falls and lands.
function CarPhysics.fly(car: Car, dt: number, point: Vector3, speed: number)
	local ch = car.chassis
	local ao, lv, vf = car.ao, car.lv, car.vf
	if ch.Anchored or not ch.Parent or not ao or not lv or not vf or car.wreckStart then
		return
	end
	dt = math.clamp(dt, 1 / 240, 1 / 20)
	local mass = ch.AssemblyMass
	local g = workspace.Gravity
	local pos = ch.Position
	local vel = ch.AssemblyLinearVelocity
	local map = workspace:FindFirstChild("Map")
	local mx = map and map:GetAttribute("WorldMax")
	local ceiling = if typeof(mx) == "Vector3" then mx.Y - 25 else math.huge
	local to = point - pos
	local wantY = math.clamp(to.Y * 1.6, -45, 45)
	if pos.Y > ceiling then
		wantY = math.min(wantY, -5)
	end
	local ay = math.clamp((wantY - vel.Y) * 3.5, -g, g * 1.5)
	vf.Force = Y * (mass * (g + ay))
	local horiz = Vector3.new(to.X, 0, to.Z)
	local h = car.heading or flat(ch.CFrame.LookVector)
	if horiz.Magnitude > 2 then
		local want = horiz.Unit
		h = h:Lerp(want, math.clamp(dt * 2.5, 0, 1))
		h = if h.Magnitude > 1e-3 then flat(h) else want
	end
	car.heading = h
	local desired = math.clamp(horiz.Magnitude * 1.4, 0, speed)
	local right = h:Cross(Y).Unit
	lv.PrimaryTangentAxis = right
	lv.SecondaryTangentAxis = h
	lv.MaxForce = mass * 90
	lv.PlaneVelocity = Vector2.new(0, desired)
	local pitch = math.clamp(-vel.Y / 120, -0.25, 0.25)
	ao.CFrame = CFrame.fromMatrix(Vector3.zero, right, Y) * CFrame.Angles(pitch, 0, 0)
	car.speed = desired
	car.lastSpeed = desired
	car.steer = 0
	car.up = Y
	car.grounded = false
	car.near = false
	car.stickActive = false
	car.airTime += dt
	local res = workspace:Raycast(pos, Vector3.new(0, -400, 0), car.rayParams)
	car.height = if res then math.max(0, res.Distance - (car.model:GetAttribute("RideHeight") or cfg.RideHeight)) else 400
end

-- Autopilot ----------------------------------------------------------------------------

-- keepLane (model attribute AutopilotKeepLane: patrolling police) = in the lane right of the
-- road's middle, starting toward the node ahead (RoadNetwork.route with the car's heading)
local function routePoints(from: Vector3, to: Vector3, heading: Vector3?, keepLane: boolean?): { Vector3 }
	local R = roads()
	if R then
		if type(R.route) == "function" then
			local ok, pts = pcall(R.route, from, to, heading, keepLane)
			if ok and type(pts) == "table" and #pts > 0 then
				return pts
			end
		end
		if type(R.nearestNode) == "function" and type(R.path) == "function" then
			local ok, list = pcall(function()
				return R.path(R.nearestNode(from), R.nearestNode(to))
			end)
			if ok and type(list) == "table" then
				local pts = {}
				for _, v in list do
					local p = if typeof(v) == "Vector3" then v elseif type(R.Nodes) == "table" then R.Nodes[v] else nil
					if typeof(p) == "Vector3" then
						table.insert(pts, p)
					end
				end
				table.insert(pts, to)
				return pts
			end
		end
	end
	return { to }
end

function CarPhysics.steerToward(car: Car, point: Vector3, desired: number): (number, number)
	local cf = car.chassis.CFrame
	local pos = Vector3.new(cf.Position.X, 0, cf.Position.Z)
	local h = flat(car.heading or cf.LookVector)
	local dir = flat(Vector3.new(point.X, 0, point.Z) - pos)
	local ang = math.atan2(h:Cross(dir).Y, h:Dot(dir))
	local steerOut = math.clamp(-ang * 2.4, -1, 1)
	local want = desired * (1 - math.min(math.abs(ang), 1.2) * 0.5)
	local throttle = 0
	if car.speed < want - 2 then
		throttle = 1
	elseif car.speed > want + 6 then
		throttle = -0.7
	end
	return throttle, steerOut
end

function CarPhysics.autopilot(car: Car): (number, number)
	local model = car.model
	local cf = car.chassis.CFrame
	local target = model:GetAttribute("AutopilotTarget")
	if typeof(target) ~= "Vector3" then
		return if car.speed > 2 then -1 else 0, 0
	end
	local now = os.clock()
	if model:GetAttribute("Frozen") == true then
		car.stuckSince = nil
		car.reverseUntil = nil
		return 0, 0
	end
	if (model:GetAttribute("AutopilotSpeed") or cfg.AiSpeed) <= 3 and not car.reverseUntil then
		-- told to wait or creep (a patrol at a red light or close behind traffic): hold still, never
		-- "stuck" (a crawl under 2 studs/s would set off the back-up-and-re-route recovery below)
		car.stuckSince = nil
		return if car.speed > 1.5 then -1 else 0, 0
	end
	-- stuck recovery: blocked while trying to drive -> back up and re-route
	if car.reverseUntil then
		if now < car.reverseUntil then
			return -1, car.reverseSteer
		end
		car.reverseUntil = nil
		car.route = nil
	end
	local moving = car.chassis.AssemblyLinearVelocity
	if Vector3.new(moving.X, 0, moving.Z).Magnitude < 2 and model:GetAttribute("AutopilotArrived") ~= true then
		if not car.stuckSince then
			car.stuckSince = now
		elseif now - car.stuckSince > 1.4 then
			car.stuckSince = nil
			car.reverseUntil = now + 1.3
			car.reverseSteer = if car.steer > 0 then -1 else 1
			return -1, car.reverseSteer
		end
	else
		car.stuckSince = nil
	end
	local r = car.route
	local keep = model:GetAttribute("AutopilotKeepLane") == true
	if not r or r.target ~= target or r.keep ~= keep or now - r.made > 6 then
		r = { target = target, keep = keep, pts = routePoints(cf.Position, target, if keep then cf.LookVector else nil, keep), i = 1, made = now }
		car.route = r
	end
	assert(r)
	local pos = Vector3.new(cf.Position.X, 0, cf.Position.Z)
	local wp = r.pts[r.i]
	while wp and r.i < #r.pts and (Vector3.new(wp.X, 0, wp.Z) - pos).Magnitude < 16 do
		r.i += 1
		wp = r.pts[r.i]
	end
	if not wp then
		return if car.speed > 2 then -1 else 0, 0
	end
	local distToEnd = (Vector3.new(target.X, 0, target.Z) - pos).Magnitude
	if distToEnd < 9 then
		model:SetAttribute("AutopilotArrived", true)
		return if car.speed > 1.5 then -1 else 0, 0
	end
	model:SetAttribute("AutopilotArrived", nil)
	local desired = math.min(model:GetAttribute("AutopilotSpeed") or cfg.AiSpeed, distToEnd * 0.9 + 6)
	return CarPhysics.steerToward(car, wp, desired)
end

function CarPhysics.telemetry(car: Car?)
	if not car then
		return { speed = 0, steer = 0, yawRate = 0, grounded = true, mph = 0, reversing = false, height = 0, airTime = 0, stick = false, rocket = false, rolling = false }
	end
	local now = os.clock()
	return {
		speed = car.speed,
		steer = car.steer,
		yawRate = car.yawRate,
		grounded = car.grounded,
		mph = math.floor(math.abs(car.speed) * Config.MphPerStud + 0.5),
		reversing = car.speed < -1,
		height = car.height,
		airTime = car.airTime,
		stick = car.stickActive,
		rocket = car.rocketUntil > now,
		rolling = now - car.rollStart < cfg.Roll.Time,
	}
end

return CarPhysics
