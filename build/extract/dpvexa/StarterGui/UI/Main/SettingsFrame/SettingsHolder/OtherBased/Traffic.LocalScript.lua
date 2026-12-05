local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local Terrain = Workspace.Terrain

local toggleButton = script.Parent.TrafficToggle
local OnColour = Color3.new(0.333333, 0.666667, 0.498039)
local OffColour = Color3.new(1, 0.384314, 0.396078)
local trafficOn = false

local MaxBox = script.Parent.TrafficBox
local DensityBox = script.Parent.TrafficDensity

local MaxVehiclesPerRoad = 5
local currentDensity = 1

local Config = {
	MaxSpeed = 750,
	Acceleration = 250,
	Deceleration = 250,
	SafeDistance = 30,
	WaypointProximity = 3,
	TurnLerp = 0.1,
	KnownStops = {["2"] = 3},
	RayLength = 250,
	RayOffset = Vector3.new(0, 2, 0),
	ResponseLerp = 0.15,
	StopApproach = 225,
	BreaksOn = {Transparency = 0, Brightness = 5, Range = 15},
	BreaksOff = {Transparency = 0.8, Brightness = 0, Range = 0},
	PaintColors = {Color3.fromRGB(255,0,0), Color3.fromRGB(0,255,0), Color3.fromRGB(0,0,255), Color3.fromRGB(255,255,0), Color3.fromRGB(255,165,0), Color3.fromRGB(128,0,128)}
}

local Roads = {Terrain:WaitForChild("R1"), Terrain:WaitForChild("R2")}
local AllVehicles = ReplicatedStorage:WaitForChild("TrafficVehicles")
local VehiclesFolder = AllVehicles.Standard
local Vehicles = {}

function GetWaypoints(road)
	local points = {}
	for _, a in ipairs(road:GetChildren()) do
		if a:IsA("Attachment") then table.insert(points, a) end
	end
	table.sort(points, function(a,b) return tonumber(a.Name)<tonumber(b.Name) end)
	return points
end

function PaintVehicle(vehicle)
	local paintFolder = vehicle:FindFirstChild("VehicleModel") and vehicle.VehicleModel:FindFirstChild("Paint")
	if not paintFolder then return end
	local color = Config.PaintColors[math.random(1,#Config.PaintColors)]
	for _, part in ipairs(paintFolder:GetChildren()) do
		if part:IsA("BasePart") then
			part.Color = color
		end
	end
end

function SpawnVehicle(road)
	local waypoints = GetWaypoints(road)
	if #waypoints < 2 then return end
	local pool = VehiclesFolder:GetChildren()
	if #pool == 0 then return end
	local veh = pool[math.random(1,#pool)]:Clone()
	veh.Parent = Workspace.Traffic
	veh:PivotTo(CFrame.new(waypoints[1].WorldPosition))
	PaintVehicle(veh)
	table.insert(Vehicles, {
		model = veh,
		waypoints = waypoints,
		index = 1,
		speed = 0,
		lastForward = (waypoints[2].WorldPosition - waypoints[1].WorldPosition).Unit,
		stopped = false,
		stopTimer = 0,
	})
end

task.spawn(function()
	while true do
		if trafficOn then
			for i = #Vehicles, 1, -1 do
				if not Vehicles[i].model or not Vehicles[i].model.Parent then
					table.remove(Vehicles, i)
				end
			end
			for _, road in ipairs(Roads) do
				local wp = GetWaypoints(road)
				local count = 0
				for _, v in ipairs(Vehicles) do
					if v.waypoints[1] == wp[1] then
						count += 1
					end
				end
				if count < MaxVehiclesPerRoad then
					SpawnVehicle(road)
					local minDelay = math.clamp(20 - (currentDensity - 1) * (17 / 9), 0.1, 20)
					local maxDelay = math.clamp(10 - (currentDensity - 1) * (7 / 9), 0.1, 20)
					if minDelay > maxDelay then
						minDelay, maxDelay = maxDelay, minDelay
					end
					local waitTime = math.random() * (maxDelay - minDelay) + minDelay
					local elapsed = 0
					while elapsed < waitTime do
						if not trafficOn then break end
						local dt = task.wait(0.1)
						elapsed += dt
					end
				end
			end
		end
		task.wait(1)
	end
end)

function EaseOutCubic(x)
	x = math.clamp(x,0,1)
	return 1-(1-x)^3
end

function UpdateBrakeLights(vehicle, braking)
	local lightsFolder = vehicle:FindFirstChild("VehicleModel") and vehicle.VehicleModel:FindFirstChild("Lights")
	if not lightsFolder then return end
	for _, part in ipairs(lightsFolder:GetChildren()) do
		if part.Name == "BL" then
			local targetTransparency = braking and Config.BreaksOn.Transparency or Config.BreaksOff.Transparency
			local tweenInfo = TweenInfo.new(0.2)
			TweenService:Create(part, tweenInfo, {Transparency = targetTransparency}):Play()
			for _, child in ipairs(part:GetDescendants()) do
				if child:IsA("PointLight") or child:IsA("SpotLight") then
					local targetBrightness = braking and Config.BreaksOn.Brightness or Config.BreaksOff.Brightness
					local targetRange = braking and Config.BreaksOn.Range or Config.BreaksOff.Range
					TweenService:Create(child, tweenInfo, {Brightness = targetBrightness, Range = targetRange}):Play()
				end
			end
		end
	end
end

toggleButton.MouseButton1Click:Connect(function()
	trafficOn = not trafficOn
	toggleButton.TextColor3 = trafficOn and OnColour or OffColour
	if not trafficOn then
		for _, v in ipairs(Vehicles) do
			if v.model then
				v.model:Destroy()
			end
		end
		Vehicles = {}
		Workspace.Traffic:ClearAllChildren()
	end
end)

DensityBox.FocusLost:Connect(function(enter)
	if not enter then return end
	local newDensity = tonumber(DensityBox.Text)
	if newDensity then
		newDensity = math.clamp(newDensity, 1, 10)
		currentDensity = newDensity
	end
	DensityBox.Text = ""
end)

MaxBox.FocusLost:Connect(function(enter)
	if not enter then return end
	local newCount = tonumber(MaxBox.Text)
	if newCount and newCount > 0 then
		MaxVehiclesPerRoad = math.clamp(newCount, 1, 25)
	end
	MaxBox.Text = ""
end)

RunService.RenderStepped:Connect(function(dt)
	MaxBox.PlaceholderText = "MAX VEHICLES | "..tostring(MaxVehiclesPerRoad).." PER ROAD"
	DensityBox.PlaceholderText = "TRAFFIC DENSITY (1 - 10) | "..tostring(currentDensity)
	if trafficOn then
		for _, v in ipairs(Vehicles) do
			local veh = v.model
			if not veh or not veh.PrimaryPart then continue end
			local wp = v.waypoints
			local idx = v.index
			local nextWP = wp[idx+1]

			if not nextWP then
				if v.model and v.model.Parent then
					v.model:Destroy()
				end
				table.remove(Vehicles, table.find(Vehicles, v))
				continue
			end

			local pos = veh.PrimaryPart.Position
			local goal = nextWP.WorldPosition
			local toGoal = goal - pos
			local dist = toGoal.Magnitude
			local dir = toGoal.Unit


			local targetSpeed = Config.MaxSpeed
			local braking = false

			if Config.KnownStops[nextWP.Name] then
				local approach = Config.StopApproach
				if v.stopped then
					targetSpeed = 0
					v.stopTimer -= dt
					if v.stopTimer <= 0 then v.stopped = false end
					braking = true
				else
					if dist <= approach then
						targetSpeed = Config.MaxSpeed * EaseOutCubic(dist/approach)
					end
					if dist <= Config.WaypointProximity then
						v.stopped = true
						v.stopTimer = Config.KnownStops[nextWP.Name]
						targetSpeed = 0
						braking = true
					end
				end
			end

			local rayOrigin = pos + Config.RayOffset
			local rayDirection = dir * Config.RayLength
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			local detectList = {}

			for _, v2 in ipairs(Workspace.Traffic:GetChildren()) do
				if v2 ~= veh then
					table.insert(detectList, v2)
				end
			end

			if Workspace:FindFirstChild("Spawned") then
				for _, part in ipairs(Workspace.Spawned:GetDescendants()) do
					if part:IsA("BasePart") then
						table.insert(detectList, part)
					end
				end
			end

			params.FilterDescendantsInstances = detectList

			local ray = Workspace:Raycast(rayOrigin, rayDirection, params)
			if ray and ray.Instance then
				local distToHit = (ray.Position - pos).Magnitude
				local stoppingDist = (v.speed^2)/(2*Config.Deceleration) + Config.SafeDistance
				if distToHit < stoppingDist then
					local ratio = distToHit / stoppingDist
					targetSpeed = math.min(targetSpeed, v.speed * ratio)
					braking = true
				end
			end

			if Workspace:FindFirstChild("Spawned") then
				for _, part in ipairs(Workspace.Spawned:GetDescendants()) do
					if part:IsA("BasePart") then
						local toPart = part.Position - pos
						if toPart.Magnitude < Config.RayLength then
							local angle = math.acos(math.clamp(dir:Dot(toPart.Unit), -1, 1))
							if angle < math.rad(30) then
								local distToPart = toPart.Magnitude
								local stopDist = (v.speed^2)/(2*Config.Deceleration) + Config.SafeDistance
								if distToPart < stopDist then
									targetSpeed = math.min(targetSpeed, v.speed * (distToPart / stopDist))
									braking = true
								end
							end
						end
					end
				end
			end

			if v.speed < targetSpeed then
				v.speed = math.min(v.speed + Config.Acceleration*dt, targetSpeed)
			elseif v.speed > targetSpeed then
				v.speed = math.max(v.speed - Config.Deceleration*dt, targetSpeed)
				braking = true
			end

			UpdateBrakeLights(veh, braking)

			local moveStep = math.min(v.speed*dt, dist)
			local newPos = pos + dir*moveStep
			local look = v.speed > 0.1 and CFrame.lookAt(newPos,newPos+dir) or CFrame.lookAt(newPos,newPos+v.lastForward)
			if v.speed > 0.1 then v.lastForward = dir end
			veh:PivotTo(veh.PrimaryPart.CFrame:Lerp(look, Config.TurnLerp))

			--if dist < Config.WaypointProximity and not v.stopped then
			--	v.index += 1
			--	if v.index > #wp then v.index = 1 end
			--end
			
			if dist < Config.WaypointProximity and not v.stopped then
				v.index += 1
				if v.index > #wp then
					if v.model then
						v.model:Destroy()
					end
					table.remove(Vehicles, table.find(Vehicles, v))
					continue
				end
				v.lastForward = dir
			end

		end
	end
end)
