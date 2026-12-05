--!strict
-- CarPhysics: the arcade car simulation, shared so the same feel runs in two
-- places — DriveController on the client that owns a player's car, and
-- AiCarService on the server for cars driven by AI friends.
--
-- Four raycast probes find the road, a VectorForce holds ride height (so bumps
-- really bump), LinearVelocity drives along the heading, AlignOrientation
-- follows the ground with a little lean and squat. All state lives in one plain
-- table per car; nothing here touches input or UI.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Config = require(script.Parent.Config)
local RoadNetwork = require(script.Parent.RoadNetwork)

local cfg = Config.Drive

local CarPhysics = {}

export type Route = { target: Vector3, pts: { Vector3 }, i: number, made: number }
export type Car = {
	model: Model,
	chassis: BasePart,
	speed: number,
	lastSpeed: number,
	steer: number,
	heading: Vector3?,
	up: Vector3,
	grounded: boolean,
	yawRate: number,
	route: Route?,
	rayParams: RaycastParams,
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

function CarPhysics.new(model: Model): Car
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local car: Car = {
		model = model,
		chassis = model.PrimaryPart :: BasePart,
		speed = 0,
		lastSpeed = 0,
		steer = 0,
		heading = nil,
		up = Vector3.yAxis,
		grounded = false,
		yawRate = 0,
		route = nil,
		rayParams = params,
		stuckSince = nil,
		reverseUntil = nil,
		reverseSteer = 0,
	}
	CarPhysics.refreshFilter(car)
	return car
end

-- Probes ignore every car, character and NPC: only the world counts as road.
function CarPhysics.refreshFilter(car: Car)
	local list: { Instance } = {}
	for _, m in CollectionService:GetTagged("GlamCar") do
		table.insert(list, m)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local npcs = workspace:FindFirstChild("NPCs")
	if npcs then
		table.insert(list, npcs)
	end
	car.rayParams.FilterDescendantsInstances = list
end

-- Throttle/steer for the road-following autopilot, toward AutopilotTarget.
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
	if not r or r.target ~= target or now - r.made > 6 then
		r = { target = target, pts = RoadNetwork.route(cf.Position, target), i = 1, made = now }
		car.route = r
	end
	assert(r)
	local pos = Vector3.new(cf.Position.X, 0, cf.Position.Z)
	local wp = r.pts[r.i]
	while wp and r.i < #r.pts and (wp - pos).Magnitude < 16 do
		r.i += 1
		wp = r.pts[r.i]
	end
	if not wp then
		return if car.speed > 2 then -1 else 0, 0
	end
	local h = car.heading or flat(cf.LookVector)
	local dir = flat(wp - pos)
	local cross = h:Cross(dir).Y
	local ang = math.atan2(cross, h:Dot(dir))
	local steerOut = math.clamp(-ang * 2.4, -1, 1)
	local finalTarget = Vector3.new(target.X, 0, target.Z)
	local distToEnd = (finalTarget - pos).Magnitude
	if distToEnd < 9 then
		model:SetAttribute("AutopilotArrived", true)
		return if car.speed > 1.5 then -1 else 0, 0
	end
	model:SetAttribute("AutopilotArrived", nil)
	local turnSlow = 1 - math.min(math.abs(ang), 1.2) * 0.6
	local desired = math.min(model:GetAttribute("AutopilotSpeed") or 50, distToEnd * 0.9 + 6) * turnSlow
	local throttle = 0
	if car.speed < desired - 2 then
		throttle = 1
	elseif car.speed > desired + 6 then
		throttle = -0.7
	end
	return throttle, steerOut
end

function CarPhysics.step(car: Car, dt: number, throttle: number, steerIn: number)
	local model = car.model
	local ch = car.chassis
	if ch.Anchored or not ch.Parent then
		return
	end
	local ao = ch:FindFirstChild("Steer") :: AlignOrientation?
	local lv = ch:FindFirstChild("DriveVelocity") :: LinearVelocity?
	local vf = ch:FindFirstChild("HoverForce") :: VectorForce?
	if not ao or not lv or not vf then
		return
	end
	dt = math.min(dt, 1 / 20)
	local ride = model:GetAttribute("RideHeight") or 2.7
	local cf = ch.CFrame
	local mass = ch.AssemblyMass
	local g = workspace.Gravity

	-- ground probes
	local pts: { [string]: Vector3 } = {}
	local sumY, n = 0, 0
	for _, name in { "FL", "FR", "RL", "RR" } do
		local a = ch:FindFirstChild("Probe" .. name) :: Attachment?
		if a then
			local origin = a.WorldPosition + Vector3.new(0, 1.5, 0)
			local res = workspace:Raycast(origin, Vector3.new(0, -(ride + 1.5 + cfg.ProbeLength), 0), car.rayParams)
			if res then
				pts[name] = res.Position
				sumY += res.Position.Y
				n += 1
			end
		end
	end
	car.grounded = n >= 2
	local normal = Vector3.yAxis
	if pts.FL and pts.FR and pts.RL and pts.RR then
		local nrm = (pts.FR - pts.RL):Cross(pts.FL - pts.RR)
		if nrm.Magnitude > 1e-3 then
			nrm = nrm.Unit
			if nrm.Y < 0 then
				nrm = -nrm
			end
			if nrm.Y > 0.6 then
				normal = nrm
			end
		end
	end
	car.up = car.up:Lerp(normal, math.clamp(dt * 9, 0, 1)).Unit

	if model:GetAttribute("Frozen") == true then
		throttle = if car.speed > 1 then -1 elseif car.speed < -1 then 1 else 0
		steerIn = 0
	end
	car.steer += (steerIn - car.steer) * math.clamp(dt * cfg.SteerResponse, 0, 1)

	-- longitudinal speed (arcade)
	local vel = ch.AssemblyLinearVelocity
	local look = flat(cf.LookVector)
	local fwdSpeed = vel:Dot(look)
	local speed = car.speed
	if math.abs(speed - fwdSpeed) > 12 then
		speed = fwdSpeed + math.sign(speed - fwdSpeed) * 12
	end
	local maxSpeed = cfg.MaxSpeed * (model:GetAttribute("SpeedScale") or 1)
	if throttle > 0.05 then
		if speed < -1 then
			speed = math.min(0, speed + cfg.Brake * dt * throttle)
		else
			speed = math.min(maxSpeed, speed + cfg.Accel * throttle * dt * (1 - 0.55 * math.max(speed, 0) / maxSpeed))
		end
	elseif throttle < -0.05 then
		if speed > 1 then
			speed = math.max(0, speed - cfg.Brake * dt * -throttle)
		else
			speed = math.max(-cfg.ReverseSpeed, speed - cfg.Accel * 0.7 * dt * -throttle)
		end
	else
		local c = cfg.Coast * dt
		if math.abs(speed) <= c then
			speed = 0
		else
			speed -= math.sign(speed) * c
		end
	end
	if not car.grounded then
		speed *= 1 - 0.2 * dt
	end
	car.speed = speed

	-- heading
	local h = car.heading or look
	local dev = math.acos(math.clamp(h:Dot(look), -1, 1))
	if dev > math.rad(28) then
		h = h:Lerp(look, 0.3).Unit
	end
	local abs = math.abs(speed)
	local turnFactor = math.clamp(abs / 9, 0, 1)
	local rate = cfg.TurnRate + (cfg.TurnRateAtMax - cfg.TurnRate) * math.clamp(abs / cfg.MaxSpeed, 0, 1)
	car.yawRate = -car.steer * rate * turnFactor * (if speed >= 0 then 1 else -1)
	if car.grounded then
		h = (CFrame.Angles(0, car.yawRate * dt, 0) * h).Unit
	end
	car.heading = h

	-- suspension (hover spring) + drive force
	if car.grounded then
		local targetY = sumY / n + ride
		local err = targetY - cf.Position.Y
		local accel = cfg.HoverK * err - cfg.HoverC * vel.Y
		vf.Force = Vector3.new(0, math.clamp(mass * (g + accel), 0, mass * g * 5), 0)
		lv.MaxForce = mass * cfg.Grip
	else
		vf.Force = Vector3.zero
		lv.MaxForce = mass * cfg.AirGrip
	end
	local planar = h * speed
	lv.PlaneVelocity = Vector2.new(planar.X, planar.Z)

	-- orientation: follow the ground, lean into turns, squat on throttle
	local accelLong = (speed - car.lastSpeed) / math.max(dt, 1e-3)
	car.lastSpeed = speed
	local lean = math.clamp(-car.yawRate * speed * cfg.Lean, -0.09, 0.09)
	local squat = math.clamp(accelLong * cfg.Squat, -0.06, 0.06)
	local up = car.up
	local lookOnPlane = h - up * h:Dot(up)
	if lookOnPlane.Magnitude < 1e-3 then
		lookOnPlane = h
	end
	lookOnPlane = lookOnPlane.Unit
	local right = lookOnPlane:Cross(up).Unit
	ao.CFrame = CFrame.fromMatrix(Vector3.zero, right, up) * CFrame.Angles(squat, 0, lean)
end

function CarPhysics.telemetry(car: Car?)
	if not car then
		return { speed = 0, steer = 0, yawRate = 0, grounded = true, mph = 0, reversing = false }
	end
	return {
		speed = car.speed,
		steer = car.steer,
		yawRate = car.yawRate,
		grounded = car.grounded,
		mph = math.floor(math.abs(car.speed) * cfg.MphPerStud + 0.5),
		reversing = car.speed < -1,
	}
end

return CarPhysics
