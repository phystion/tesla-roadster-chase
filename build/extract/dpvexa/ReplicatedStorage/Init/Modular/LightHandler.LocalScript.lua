local car = script.Parent.Car.Value
local handler = car:WaitForChild("Lights").Action
local values = script.Parent.Values
local UIS = game:GetService("UserInputService")

local gear = values:WaitForChild("Gear")
local action

gear.Changed:Connect(function()
	action = "Gear"
	handler:FireServer(action, gear.Value)
end)

UIS.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or UIS:GetFocusedTextBox() then return end
	if input.KeyCode == Enum.KeyCode.F then
		handler:FireServer("Flash", true)
	elseif input.KeyCode == Enum.KeyCode.L or input.KeyCode == Enum.KeyCode.DPadUp then
		handler:FireServer("Lights")
	end
end)

UIS.InputEnded:Connect(function(input, gameProcessed)
	if gameProcessed or UIS:GetFocusedTextBox() then return end
	if input.KeyCode == Enum.KeyCode.F then
		handler:FireServer("Flash", false)
	end
end)
