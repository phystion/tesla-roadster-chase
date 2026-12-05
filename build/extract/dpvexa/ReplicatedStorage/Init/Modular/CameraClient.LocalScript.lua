local Config = {
	Keybinds = {
		ToggleCameraConsole = Enum.KeyCode.DPadRight,
		ToggleViewMode = Enum.KeyCode.C
	},
	ChaseOffset = CFrame.new(0, 7.5, 15) * CFrame.Angles(math.rad(-20), 0, 0),
	ExtraOffsets = {
		O1 = CFrame.new(0, 2.6, -2.3) * CFrame.Angles(math.rad(-2), 0, 0),
	},
	ReverseChaseOffset = CFrame.new(0, 1, -15) * CFrame.Angles(math.rad(10), math.rad(180), 0),
	BaseFov = 65,
	MaxFov = 85,
	DipScale = 0.003,
	LiftScale = 0.002,
	SwayIntensity = 0.04,
	MinOffsetLerp = 0.02,
	MaxOffsetLerp = 0.08,
	MinRotLerp = 0.03,
	MaxRotLerp = 0.1
}

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")

local car = script.Parent.Car.Value
local gear = script.Parent.Values.Gear
local DriveSeat = car:WaitForChild("DriveSeat")
local player = Players.LocalPlayer
local char = player.Character or player.CharacterAdded:Wait()
local camera = workspace.CurrentCamera
local head = char:WaitForChild("Head")

local dragging = false
local lastPos
local camRot, targetRot, camOffset = Vector2.new(), Vector2.new(), Vector3.new()

local cameraModes = {}
table.insert(cameraModes, {Name = "Chase", Offset = Config.ChaseOffset, IsChase = true})
for name, offset in pairs(Config.ExtraOffsets) do
	table.insert(cameraModes, {Name = name, Offset = offset, IsChase = false})
end

local currentCamIndex = 1
local function getCurrentMode()
	return cameraModes[currentCamIndex]
end

UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe then return end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		dragging = true
		lastPos = UserInputService:GetMouseLocation()
	elseif input.KeyCode == Config.Keybinds.ToggleViewMode then
		currentCamIndex += 1
		if currentCamIndex > #cameraModes then
			currentCamIndex = 1
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		dragging = false
	end
end)

DriveSeat:GetPropertyChangedSignal("Occupant"):Connect(function()
	camera.CameraType = DriveSeat.Occupant and Enum.CameraType.Scriptable or Enum.CameraType.Custom
end)

camera.CameraType = Enum.CameraType.Scriptable

local neck = head:FindFirstChild("Neck") or head:WaitForChild("Neck")
local origNeckC0 = neck.C0
local lastLocalVel, smoothAccel = Vector3.zero, 0

RunService.RenderStepped:Connect(function(dt)
	if not DriveSeat.Occupant then return end

	local mode = getCurrentMode()
	local localVel = DriveSeat.CFrame:VectorToObjectSpace(DriveSeat.Velocity)
	local speed = localVel.Z
	local maxSpeed = 220
	local baseFov, maxFov = Config.BaseFov, Config.MaxFov
	local speedFactor = math.clamp(math.abs(speed) / maxSpeed, 0, 1)
	local fov = baseFov + speedFactor * (maxFov - baseFov)
	if gear.Value < 0 then fov -= 5 end

	if mode.IsChase and neck and origNeckC0 then
		local rawAccel = (localVel.Z - lastLocalVel.Z) / math.max(dt, 1 / 60)
		lastLocalVel = localVel
		smoothAccel += (rawAccel - smoothAccel) * 0.1

		local dip = -smoothAccel * Config.DipScale
		local lift = speed < 0 and -smoothAccel * Config.LiftScale or 0
		local pitchOffset = math.clamp(dip + lift, math.rad(-12), math.rad(10))
		local yawOffset = math.clamp(localVel.X / 60, math.rad(-12), math.rad(12))
		neck.Transform = neck.Transform:Lerp(
			CFrame.Angles(pitchOffset, yawOffset, 0),
			0.1 + 0.05 * speedFactor
		)
	end

	local baseOffset = gear.Value < 0 and Config.ReverseChaseOffset or mode.Offset

	if mode.IsChase then
		if dragging then
			local mousePos = UserInputService:GetMouseLocation()
			local delta = mousePos - lastPos
			lastPos = mousePos
			targetRot += Vector2.new(-delta.Y, -delta.X) * 0.002
			targetRot = Vector2.new(math.clamp(targetRot.X, -0.6, 0.6), targetRot.Y)
		else
			targetRot = targetRot:Lerp(Vector2.new(), 0.05)
		end
		local rotLerp = Config.MinRotLerp + (Config.MaxRotLerp - Config.MinRotLerp) * speedFactor
		camRot = camRot:Lerp(targetRot, rotLerp)

		local targetCF = head.CFrame
		local orbit = CFrame.Angles(0, camRot.Y, 0) * CFrame.Angles(camRot.X, 0, 0)
		local baseCF = targetCF * orbit * baseOffset

		local lateralTilt = math.clamp(localVel.X / 90, -0.06, 0.06) * speedFactor
		local verticalSway = math.noise(tick() * 0.6, 0, 0) * Config.SwayIntensity * (0.5 + speedFactor)
		local forwardSway = math.noise(0, tick() * 0.6, 0) * Config.SwayIntensity * (0.5 + speedFactor)
		local targetOffset = Vector3.new(localVel.X * 0.03, verticalSway * 2, -speedFactor * 0.7)

		local offsetLerp = Config.MinOffsetLerp + (Config.MaxOffsetLerp - Config.MinOffsetLerp) * speedFactor
		camOffset += (targetOffset - camOffset) * offsetLerp
		camera.FieldOfView += (fov + speedFactor * 5 - camera.FieldOfView) * 0.04

		local swayRot = CFrame.Angles(verticalSway, forwardSway, lateralTilt)
		local smoothRot = swayRot:Lerp(CFrame.new(), 0.85)
		camera.CFrame = baseCF * smoothRot * CFrame.new(camOffset)
	else
		camera.CFrame = DriveSeat.CFrame * mode.Offset
		camera.FieldOfView += (fov + speedFactor * 5 - camera.FieldOfView) * 0.04
	end
end)
