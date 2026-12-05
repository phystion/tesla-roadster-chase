local UIS = game:GetService("UserInputService")
local car = script.Parent.Car.Value
local DriveSeat = car:WaitForChild("DriveSeat")

local UnseatRemote = car:WaitForChild("Unseat")

UIS.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or UIS:GetFocusedTextBox() then return end
	if input.KeyCode == Enum.KeyCode.G or input.KeyCode == Enum.KeyCode.ButtonA then
		UnseatRemote:FireServer(DriveSeat)
	end
end)
