--!strict
-- CarVisualController: purely cosmetic, runs for every nearby car on every
-- client — wheels roll with the car's speed, front wheels and the steering wheel
-- turn, and each wheel drops onto the road so bumps read clearly.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local CarVisualController = {}

type WheelRig = { motor: Motor6D, radius: number, front: boolean, side: number, spin: number, drop: number, rest: CFrame }
type CarRig = { model: Model, chassis: BasePart, wheels: { WheelRig }, steerMotor: Motor6D?, steer: number, lastYaw: number? }

local rigs: { [Model]: CarRig } = {}
local DriveController: any = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.RespectCanCollide = true

local function build(model: Model)
	local chassis = model.PrimaryPart
	if not chassis then
		return
	end
	local rig: CarRig = { model = model, chassis = chassis, wheels = {}, steerMotor = nil, steer = 0, lastYaw = nil }
	for _, m in chassis:GetChildren() do
		if m:IsA("Motor6D") then
			if m.Name == "WheelMotor" and m.Part1 then
				table.insert(rig.wheels, {
					motor = m,
					radius = m.Part1:GetAttribute("Radius") or 1.45,
					front = m.Part1:GetAttribute("Front") == true,
					side = m.Part1:GetAttribute("Side") or 1,
					spin = 0,
					drop = 0,
					rest = m.C0,
				})
			elseif m.Name == "SteeringMotor" then
				rig.steerMotor = m
			end
		end
	end
	rigs[model] = rig
end

local function ground(): { Instance }
	local list = {}
	local town = workspace:FindFirstChild("Town")
	if town then
		table.insert(list, town)
	end
	local lobby = workspace:FindFirstChild("Lobby")
	if lobby then
		table.insert(list, lobby)
	end
	return list
end

function CarVisualController:Init() end

function CarVisualController:Start()
	DriveController = require(script.Parent.DriveController)
	local function add(m: Instance)
		if m:IsA("Model") then
			task.defer(build, m)
		end
	end
	for _, tag in { "GlamCar", "BayCar" } do
		for _, m in CollectionService:GetTagged(tag) do
			add(m)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(add)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(m)
			rigs[m :: Model] = nil
		end)
	end
	rayParams.FilterDescendantsInstances = ground()
	task.delay(5, function()
		rayParams.FilterDescendantsInstances = ground()
	end)

	RunService.RenderStepped:Connect(function(dt)
		local cam = workspace.CurrentCamera
		local camPos = cam and cam.CFrame.Position or Vector3.zero
		local myCar = DriveController:GetCar()
		for model, rig in rigs do
			local ch = rig.chassis
			if not ch.Parent or not model.Parent then
				rigs[model] = nil
				continue
			end
			if (ch.Position - camPos).Magnitude > 260 then
				continue
			end
			local look = ch.CFrame.LookVector
			local vel = ch.AssemblyLinearVelocity
			local fwd = vel:Dot(look)
			-- steering estimate: our own car knows its input; others infer it from yaw rate
			local target
			if model == myCar then
				target = DriveController:GetSteer()
			else
				local yaw = ch.AssemblyAngularVelocity.Y
				target = if math.abs(fwd) > 2 then math.clamp(-yaw / math.max(0.4, math.abs(fwd) / 30) * 0.6, -1, 1) else 0
			end
			rig.steer += (target - rig.steer) * math.clamp(dt * 10, 0, 1)
			local steerAngle = rig.steer * math.rad(26)
			local anchored = ch.Anchored
			for _, w in rig.wheels do
				w.spin -= fwd / w.radius * dt
				-- suspension drop: how far the road is below the wheel's rest position
				local drop = 0
				if not anchored then
					local wheelWorld = ch.CFrame * w.rest
					local res = workspace:Raycast(wheelWorld.Position + Vector3.new(0, 1, 0), Vector3.new(0, -(w.radius + 2.2), 0), rayParams)
					if res then
						local bottom = wheelWorld.Position.Y - w.radius
						drop = math.clamp(res.Position.Y - bottom, -0.9, 0.9)
					else
						drop = -0.6
					end
				end
				w.drop += (drop - w.drop) * math.clamp(dt * 18, 0, 1)
				local turn = if w.front then CFrame.Angles(0, -steerAngle, 0) else CFrame.identity
				w.motor.Transform = CFrame.new(0, w.drop, 0) * turn * CFrame.Angles(w.spin, 0, 0)
			end
			if rig.steerMotor then
				rig.steerMotor.Transform = CFrame.Angles(rig.steer * 2.2, 0, 0)
			end
		end
	end)
end

return CarVisualController
