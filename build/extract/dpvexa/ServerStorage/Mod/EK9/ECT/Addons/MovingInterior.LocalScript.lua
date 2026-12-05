local car = script.Parent.Car.Value
local _Tune = require(car["ECT"])
local Drive = {}
local fix = 0
local mag2 = 0
local scaling = 0

car.Wheels.FR:WaitForChild("Base")
car.Wheels.FR:WaitForChild("Arm")
car.Wheels.FL:WaitForChild("Base")
car.Wheels.FL:WaitForChild("Arm")

script.Parent.Values.RPM.Changed:Connect(function()
	wait()
	local rpm = script.Parent.Values.RPM.Value
	local rpmf = 0.0 - (rpm * 0.0004014342)
	car.Misc.Tach.M.M.CurrentAngle = rpmf
end)

script.Parent.Values.Velocity.Changed:Connect(function()
	local speedf = -(script.Parent.Values.Velocity.Value.Magnitude * 0.010)
	car.Misc.Speedo.N.N.CurrentAngle = speedf

	if car.Misc.Speedo.N.N.CurrentAngle < -4 then
		car.Misc.Speedo.N.N.CurrentAngle = -4
	end
end)

game["Run Service"].Stepped:Connect(function()
	local directionFR = car.Wheels.FR.Base.CFrame:vectorToObjectSpace(car.Wheels.FR.Arm.CFrame.lookVector)
	local directionFL = car.Wheels.FL.Base.CFrame:vectorToObjectSpace(car.Wheels.FL.Arm.CFrame.lookVector)
	local angle = ((math.atan2(-directionFR.Z, directionFR.X)) + (math.atan2(-directionFL.Z, directionFL.X))) / 2
	local anglez = (angle - 1.57) * 6
	car.Misc.Wheel.W.W.CurrentAngle = anglez
end)
