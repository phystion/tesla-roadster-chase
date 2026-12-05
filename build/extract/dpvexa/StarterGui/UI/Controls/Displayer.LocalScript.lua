local UserInputService = game:GetService("UserInputService")

local UI = script.Parent

local EngineText = UI.Engine
local CameraText = UI.Camera
local ExitText = UI.Exit
local PBrakeText = UI.Handbrake
local GearText = UI.Gear
local LightsText = UI.Lights
local TCSText = UI.TCS

function DisplayPC()
	EngineText.Text = "V | ENGINE"
	CameraText.Text = "C | CAMERA"
	ExitText.Text = "V | ENGINE"
	PBrakeText.Text = "SPACE | HANDBRAKE"
	GearText.Text = "E / Q | GEAR UP / GEAR DOWN"
	LightsText.Text = "L | Lights"
	TCSText.Text = "T | Traction Control"
end

function DisplayConsole()
	EngineText.Text = "DPAD_LEFT | ENGINE"
	CameraText.Text = "DPAD_RIGHT | CAMERA"
	ExitText.Text = "A | ENGINE"
	PBrakeText.Text = "B | HANDBRAKE"
	GearText.Text = "R1 / L1 | GEAR UP / GEAR DOWN"
	LightsText.Text = "DPAD_UP | Lights"
	TCSText.Text = "DPAD_DOWN | Traction Control"
end

function IsUsingController()
	for _, inputType in ipairs(Enum.UserInputType:GetEnumItems()) do
		if inputType.Name:find("Gamepad") and UserInputService:GetConnectedGamepads()[1] then
			return true
		end
	end
	return false
end

UserInputService.GamepadConnected:Connect(function(gamepad)
	DisplayConsole()
end)

UserInputService.GamepadDisconnected:Connect(function(gamepad)
	DisplayPC()
end)
