local Config = {
	Keybinds = {
		ToggleCamera = Enum.KeyCode.C,
		ToggleCameraConsole = Enum.KeyCode.DPadDown
	},

	ChaseOffset = CFrame.new(-1.1, 8, 16) * CFrame.Angles(math.rad(-25), 0, 0),
	ReverseChaseOffset = CFrame.new(-1.1, 3, -18) * CFrame.Angles(math.rad(15), math.rad(180), 0),
	FirstPersonOffset = CFrame.new(0, 0.3, 0.15) * CFrame.Angles(math.rad(-12.5), 0, 0),

	BaseFov = 75,
	MaxFov = 95,

	fpReduc = 0.2
}

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")


local car = script.Parent.Car.Value
local gear = script.Parent.Values.Gear
local DriveSeat = car:WaitForChild("DriveSeat")
local player = Players.LocalPlayer
local char = player.Character or player.CharacterAdded:Wait()
local camera = workspace.CurrentCamera
local head = char:WaitForChild("Head")

local FPMuffle = SoundService.MasterSound:WaitForChild("FP_Muffle")
local RadioFPMuffle = car.Body.Radio.RadioSound:WaitForChild("FP_Muffle")

local Spring = require(game.ReplicatedStorage.Modules.FPCameraSpring)
local fpSpring = Spring.new(Vector3.new())
fpSpring.Damper, fpSpring.Speed = 0.85, 8

local modes = {"Chase", "FirstPerson"}
local modeIndex = 1
local mode = modes[modeIndex]

local dragging = false
local lastPos
local camRot, targetRot, camOffset = Vector2.new(), Vector2.new(), Vector3.new()
local IgnoreList = {"LeftHand","RightHand","LeftLowerArm","RightLowerArm","LeftUpperArm","RightUpperArm"}

function setFP(enable)
	for _,part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			if table.find(IgnoreList, part.Name) then
				part.LocalTransparencyModifier = 0
			else
				part.LocalTransparencyModifier = enable and 1 or 0
			end
		end
	end
end

UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe then return end
	if input.KeyCode == Config.Keybinds.ToggleCamera or input.KeyCode == Config.Keybinds.ToggleCameraConsole then
		modeIndex = (modeIndex % #modes) + 1
		mode = modes[modeIndex]
		FPMuffle.Enabled = (mode == "FirstPerson")
		RadioFPMuffle.Enabled = (mode == "Chase")
		script.Parent.Enabled = (mode == "Chase")
		setFP(mode == "FirstPerson")
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		dragging = true
		lastPos = UserInputService:GetMouseLocation()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		dragging = false
	end
end)

DriveSeat:GetPropertyChangedSignal("Occupant"):Connect(function()
	camera.CameraType = DriveSeat.Occupant and Enum.CameraType.Scriptable or Enum.CameraType.Custom
	if not DriveSeat.Occupant then setFP(false) end
end)

camera.CameraType = Enum.CameraType.Scriptable

local neck = head:FindFirstChild("Neck") or head:WaitForChild("Neck")
local origNeckC0 = neck.C0
local lastVel, smoothAccel = Vector3.zero, 0

RunService.RenderStepped:Connect(function(dt)
	if not DriveSeat.Occupant then return end

	local speed = DriveSeat.Velocity.Magnitude
	local maxSpeed = 220
	local baseFov, maxFov = Config.BaseFov, Config.MaxFov
	local fov = baseFov + math.clamp(speed / maxSpeed, 0, 1) * (maxFov - baseFov)
	if gear.Value < 0 then fov -= 5 end

	if neck and origNeckC0 then
		local localVel = DriveSeat.CFrame:VectorToObjectSpace(DriveSeat.Velocity)
		local rawAccel = (DriveSeat.Velocity - lastVel).Z / math.max(dt, 1 / 60)
		lastVel = DriveSeat.Velocity
		smoothAccel += (rawAccel - smoothAccel) * 0.1
		local yawOffset = math.clamp(localVel.X / 60, math.rad(-10), math.rad(10))
		local pitchOffset = math.clamp(-smoothAccel / 250, math.rad(-10), math.rad(8))
		local targetC0 = origNeckC0 * CFrame.Angles(pitchOffset, yawOffset, 0)
		neck.C0 = neck.C0:Lerp(targetC0, 0.15)
	end

	if mode == "FirstPerson" then
		local baseCF = head.CFrame * Config.FirstPersonOffset
		local vel = DriveSeat.CFrame:VectorToObjectSpace(DriveSeat.Velocity) / 50
		fpSpring.Target = Vector3.new(vel.X / 2, math.noise(tick() * 1.5, 0, 0) / 6, 0)
		camera.FieldOfView = camera.FieldOfView + ((fov - camera.FieldOfView) * 0.08)
		camera.CFrame = baseCF * CFrame.new(fpSpring.Position)
	else
		local baseOffset = (gear.Value < 0) and Config.ReverseChaseOffset or Config.ChaseOffset
		if dragging then
			local mousePos = UserInputService:GetMouseLocation()
			local delta = mousePos - lastPos
			lastPos = mousePos
			targetRot += Vector2.new(-delta.Y, -delta.X) * 0.002
			targetRot = Vector2.new(math.clamp(targetRot.X, -0.6, 0.6), targetRot.Y)
		else
			targetRot = targetRot:Lerp(Vector2.new(), 0.05)
		end
		camRot = camRot:Lerp(targetRot, 0.07)

		local targetCF = head.CFrame
		local orbit = CFrame.Angles(0, camRot.Y, 0) * CFrame.Angles(camRot.X, 0, 0)
		local baseCF = targetCF * orbit * baseOffset

		local localVel = DriveSeat.CFrame:VectorToObjectSpace(DriveSeat.Velocity)
		local speedFactor = math.clamp(speed / maxSpeed, 0, 1)
		local lateralTilt = math.clamp(localVel.X / 90, -0.06, 0.06) * speedFactor
		local verticalSway = math.noise(tick() * 0.6, 0, 0) * 0.04 * (0.4 + speedFactor)
		local forwardSway = math.noise(0, tick() * 0.6, 0) * 0.03 * (0.4 + speedFactor)
		local targetOffset = Vector3.new(localVel.X * 0.03, verticalSway * 2, -speedFactor * 0.6)

		camOffset += (targetOffset - camOffset) * 0.06
		local chaseFov = fov + (speedFactor * 4)
		camera.FieldOfView += (chaseFov - camera.FieldOfView) * 0.04

		local swayRot = CFrame.Angles(verticalSway, forwardSway, lateralTilt)
		local smoothRot = swayRot:Lerp(CFrame.new(), 0.85)
		camera.CFrame = baseCF * smoothRot * CFrame.new(camOffset)
	end
end)
