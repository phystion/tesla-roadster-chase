local car = script.Parent.Car.Value
local Values = script.Parent:WaitForChild("Values")
local _Tune = require(car["ECT"])
local Handler = car:WaitForChild("MainHandler")

local UIS = game:GetService("UserInputService")
local lastGear = Values.Gear.Value
local ReadyToBackfireUp = false
local DownshiftFlamesActive = false
local UpShiftFired = false
local rpmRatio = 0
local currentGear = 0
local ignitionSFX = car.DriveSeat.StartUp
local redlining = false
local shifting = false

Values.Throttle.Changed:Connect(function(val)
	Handler:FireServer("SmokeH", val)
end)

script.Parent.IsOn.Changed:Connect(function()
	if script.Parent.IsOn.Value then
		Handler:FireServer("on")
	else
		Handler:FireServer("off")
	end
end)

car.DriveSeat.Occupant.Changed:Connect(function()
	if not car.DriveSeat.Occupant then
		script.Parent.IsOn.Value = false
		Handler:FireServer("off")
		car.Lights.Action:FireServer("CarOn", false)
	end
end)

Values.RPM.Changed:Connect(function(rpm)
	local ratio = rpm / _Tune.Redline
	rpmRatio = ratio
	currentGear = Values.Gear.Value

	if ratio >= 0.9 and not shifting and currentGear == 0 then
		if not redlining then
			redlining = true
			Handler:FireServer("BackfireLoop", true, ratio)
		else
			Handler:FireServer("BackfireLoop", true, ratio)
		end
	else
		if redlining then
			redlining = false
			Handler:FireServer("BackfireLoop", false, ratio)
		end
	end

	if DownshiftFlamesActive then
		if ratio < 0.9 then
			Handler:FireServer("Flames", false)
			DownshiftFlamesActive = false
		end
	elseif Values.Throttle.Value < 0.1 and ratio >= 0.875  and currentGear == 0 then
		DownshiftFlamesActive = true
		Handler:FireServer("Flames", true, rpmRatio, currentGear)
	end

	if ratio < 0.9 then
		UpShiftFired = false
	end
end)

Values.Gear.Changed:Connect(function(newGear)
	local oldGear = lastGear
	lastGear = newGear
	shifting = true
	Handler:FireServer("BackfireLoop", false, rpmRatio)
	task.wait(0.3)
	shifting = false
	if newGear > oldGear and rpmRatio >= 0.9 and currentGear == 0 then
		Handler:FireServer("Flames", true, rpmRatio, currentGear)
		task.wait(0.125)
		Handler:FireServer("Flames", false)
	elseif newGear < oldGear and rpmRatio >= 0.9 and currentGear == 0 then
		Handler:FireServer("Flames", true, rpmRatio, currentGear)
		task.wait(0.125)
		Handler:FireServer("Flames", false)
	end
end)

local debounce = false

UIS.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or UIS:GetFocusedTextBox() then return end  
	if (input.KeyCode == Enum.KeyCode.V or input.KeyCode == Enum.KeyCode.DPadLeft) and not debounce then
		debounce = true
		if not script.Parent.IsOn.Value then
			Handler:FireServer("Ignition")
			local minusDelay = ignitionSFX:GetAttribute("MinusDelay")
			task.wait(ignitionSFX.TimeLength - minusDelay)
			script.Parent.IsOn.Value = true
			car.Lights.Action:FireServer("CarOn", true)
		else
			script.Parent.IsOn.Value = false
			Handler:FireServer("off")
			car.Lights.Action:FireServer("CarOn", false)
		end
		task.wait(2)  
		debounce = false
	end
end)
