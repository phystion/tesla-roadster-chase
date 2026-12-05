--// References
local paintUI = script.Parent
local rgbBack = paintUI:WaitForChild("RGBBack")
local rgbPicker = rgbBack:WaitForChild("Picker")
local verticalBack = paintUI:WaitForChild("VerticalBack")
local verticalPicker = verticalBack:WaitForChild("Picker")
local verticalGradient = verticalBack:WaitForChild("UIGradient")

local UserInputService = game:GetService("UserInputService")

--// State
local hue = 0 -- 0–1
local value = 1 -- brightness
local draggingRGB = false
local draggingVertical = false

--// Utilities
local function hueToColor(h)
	return Color3.fromHSV(h, 1, 1)
end

local function getRelativeX(frame, x)
	local absPos = frame.AbsolutePosition.X
	local absSize = frame.AbsoluteSize.X
	return math.clamp((x - absPos) / absSize, 0, 1)
end

local function getRelativeY(frame, y)
	local absPos = frame.AbsolutePosition.Y
	local absSize = frame.AbsoluteSize.Y
	return math.clamp((y - absPos) / absSize, 0, 1)
end

local function updateVerticalGradient()
	local color = hueToColor(hue)
	verticalGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color),
		ColorSequenceKeypoint.new(1, Color3.new(0, 0, 0))
	})
end

local function getFinalColor()
	local color = hueToColor(hue)
	return color:Lerp(Color3.new(0, 0, 0), 1 - value)
end

--// Picker movement
local function updateRGBPicker(inputX)
	local x = getRelativeX(rgbBack, inputX)
	hue = x
	rgbPicker.Position = UDim2.new(x, 0, 0.5, 0)
	updateVerticalGradient()
end

local function updateVerticalPicker(inputY)
	local y = getRelativeY(verticalBack, inputY)
	value = 1 - y
	verticalPicker.Position = UDim2.new(0.5, 0, y, 0)
end

--// Input handling
rgbBack.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		draggingRGB = true
		updateRGBPicker(input.Position.X)
	end
end)

verticalBack.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		draggingVertical = true
		updateVerticalPicker(input.Position.Y)
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		if draggingRGB then
			updateRGBPicker(input.Position.X)
		elseif draggingVertical then
			updateVerticalPicker(input.Position.Y)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		draggingRGB = false
		draggingVertical = false
	end
end)

--// Set picker to pre-existing color
function setColor(color: Color3)
	local h, s, v = color:ToHSV()
	hue = h
	value = v

	rgbPicker.Position = UDim2.new(h, 0, 0.5, 0)
	verticalPicker.Position = UDim2.new(0.5, 0, 1 - v, 0)
	updateVerticalGradient()
end

--// Example Apply Button (optional)
if paintUI:FindFirstChild("Apply") then
	paintUI.Apply.MouseButton1Click:Connect(function()
		print("Selected Color:", getFinalColor())
	end)
end

--// Initialize
updateVerticalGradient()

--// Example: setup a pre-existing color (you can remove this)
-- setColor(Color3.fromRGB(0, 255, 255))
