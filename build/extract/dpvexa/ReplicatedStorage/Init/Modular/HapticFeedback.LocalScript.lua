local HapticService = game:GetService("HapticService")
local isVibrationSupported = HapticService:IsVibrationSupported(Enum.UserInputType.Gamepad1)
local car = script.Parent.Car.Value
local _Tune = require(car["ECT"])
local redline = _Tune.Redline
local customPeak = nil

local tune = require(car.ECT)
local Peak = tune.Redline

if Peak ~= 0 then
	customPeak = true
else
	Peak = _Tune.PeakRPM
end

if isVibrationSupported then
	script.Parent.Values.RPM.Changed:connect(function()
		if script.Parent.Values.RPM.Value >= Peak and script.Parent.Values.RPM.Value <= _Tune.Redline then
			if HapticService:IsMotorSupported(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small) then
				HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, .5)
			end
			if HapticService:IsMotorSupported(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large) then
				HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, .5)
			end
		else
			if HapticService:IsMotorSupported(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small) then
				HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, 0)
			end
			if HapticService:IsMotorSupported(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large) then
				HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0)
			end
		end
	end)
end