local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:WaitForChild("Modules")
local GFXModule = require(Modules.GFXPresets)

local ColorCorrection = Lighting:WaitForChild("ColorCorrection")
local Atmosphere = Lighting:WaitForChild("Atmosphere")
local RenderingFolder = workspace:WaitForChild("Rendering")

local RenderStorage = ReplicatedStorage:FindFirstChild("RenderStorage")

local UI = script.Parent
local SettingsFrame = UI.SettingsFrame
local SettingsHolder = SettingsFrame.SettingsHolder
local TimeUI = SettingsHolder.GraphicsBased:WaitForChild("Time")
local BrightnessUI = SettingsHolder.GraphicsBased:WaitForChild("Brightness")
local ContrastUI = SettingsHolder.GraphicsBased:WaitForChild("Contrast")
local SaturationUI = SettingsHolder.GraphicsBased:WaitForChild("Saturation")
local ExposureUI = SettingsHolder.GraphicsBased:WaitForChild("Exposure")
local RenderingUI = SettingsHolder.OtherBased:WaitForChild("LightRendering")

local GraphicsPresetButton = SettingsHolder.GraphicsBased.GraphicsToggle

local GSRButton = SettingsHolder.OtherBased.GSRToggle
local DOFButton = SettingsHolder.OtherBased.DOFToggle

local SETTINGS = 
	{
		Brightness = {Min = -0.5, Max = 5},
		Contrast = {Min = -0.5, Max = 5},
		Saturation = {Min = -1, Max = 5},
		Exposure = {Min = -1, Max = 3},
		Time = {Min = 0, Max = 24},
		Render = {Min = 1000, Max = 2500},
	}

local BrightnessSlider, ContrastSlider, SaturationSlider, ExposureSlider = nil, nil, nil, nil

local currentPreset = "Default"

function Lerp(a, b, t)
	return a + (b - a) * t
end

function LerpColor(c1, c2, t)
	return Color3.new(
		Lerp(c1.R, c2.R, t),
		Lerp(c1.G, c2.G, t),
		Lerp(c1.B, c2.B, t)
	)
end

function GetSurroundingTimes(preset, time)
	local times = {}
	for t in pairs(preset) do
		table.insert(times, t)
	end
	table.sort(times)

	local lower, upper = times[1], times[#times]

	for i = 1, #times - 1 do
		if time >= times[i] and time < times[i + 1] then
			lower = times[i]
			upper = times[i + 1]
			return lower, upper
		end
	end

	if time >= times[#times] or time < times[1] then
		lower = times[#times]
		upper = times[1] + 24
	end

	return lower, upper
end


function ApplyPreset(presetName, time)
	local preset = GFXModule[presetName]
	if not preset then return end

	local lower, upper = GetSurroundingTimes(preset, time)
	local lowerData, upperData = preset[lower], preset[upper % 24]
	if not (lowerData and upperData) then return end

	local t = (time - lower) / (upper - lower)
	t = math.clamp(t, 0, 1)

	local function interpColor(key)
		local lowerVal, upperVal = lowerData[key], upperData[key]
		if lowerVal and upperVal then
			return LerpColor(lowerVal, upperVal, t)
		end
		return lowerVal or upperVal
	end

	local function interpNumber(key)
		local lowerVal, upperVal = lowerData[key], upperData[key]
		if lowerVal and upperVal then
			return Lerp(lowerVal, upperVal, t)
		end
		return lowerVal or upperVal
	end

	Lighting.Ambient = interpColor("Ambient")
	Lighting.Brightness = interpNumber("Brightness")
	Lighting.ColorShift_Bottom = interpColor("ColorShift_Bottom")
	Lighting.ColorShift_Top = interpColor("ColorShift_Top")
	Lighting.EnvironmentDiffuseScale = interpNumber("EnvironmentDiffuseScale")
	Lighting.OutdoorAmbient = interpColor("OutdoorAmbient")
	Atmosphere.Color = interpColor("AtmosphereColor")
	Atmosphere.Decay = interpColor("AtmosphereDecay")
	Atmosphere.Density = interpNumber("AtmosphereDensity")
	ColorCorrection.TintColor = interpColor("TintColor")
	ColorCorrection.Contrast = interpNumber("Contrast")
	ColorCorrection.Brightness = interpNumber("BrightnessCC")
	ColorCorrection.Saturation = interpNumber("Saturation")

	Lighting.TimeOfDay = string.format("%02d:00:00", math.floor(time % 24))

	if BrightnessSlider then
		BrightnessSlider.Set(Lighting.Brightness)
		ContrastSlider.Set(ColorCorrection.Contrast)
		SaturationSlider.Set(ColorCorrection.Saturation)
		ExposureSlider.Set(Lighting.ExposureCompensation)
	end
end

function CreateSlider(sliderUI, propertyName, callback)
	local config = SETTINGS[propertyName]
	local minValue, maxValue = config.Min, config.Max
	local settingDisplay = sliderUI:WaitForChild("SettingDisplay")
	local settingNumber = settingDisplay:WaitForChild("SettingNumber")
	local sliderBack = sliderUI:WaitForChild("SliderBack")
	local bar = sliderBack:WaitForChild("Back")
	local pointer = sliderBack:WaitForChild("Pointer")
	local dragging = false
	local currentValue
	if propertyName == "Brightness" then currentValue = ColorCorrection.Brightness
	elseif propertyName == "Contrast" then currentValue = ColorCorrection.Contrast
	elseif propertyName == "Saturation" then currentValue = ColorCorrection.Saturation
	elseif propertyName == "Time" then currentValue = 12
	elseif propertyName == "Render" then currentValue = 500 end
	local offsetX = 0

	local function getValueFromX(x)
		local rel = math.clamp((x - sliderBack.AbsolutePosition.X) / sliderBack.AbsoluteSize.X, 0, 1)
		return minValue + (maxValue - minValue) * rel
	end

	local function valueToRelative(value)
		return (value - minValue) / (maxValue - minValue)
	end

	local function applyValue(value)
		local clamped = math.clamp(value, minValue, maxValue)
		currentValue = clamped
		local rel = valueToRelative(clamped)
		pointer.Position = UDim2.new(rel, 0, 0.5, 0)
		bar.Size = UDim2.new(rel, 0, 1, 0)
		settingNumber.Text = string.format("%.2f", clamped)
		if callback then callback(clamped) end
	end

	pointer.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			offsetX = input.Position.X - pointer.AbsolutePosition.X
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = false
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
			local x = input.Position.X - offsetX + (pointer.AbsoluteSize.X * (pointer.AnchorPoint.X or 0))
			local val = getValueFromX(x)
			applyValue(val)
		end
	end)

	applyValue(currentValue)

	return {
		Set = applyValue,
		Get = function() return currentValue end,
	}
end

local TimeSlider = CreateSlider(TimeUI, "Time", function(value)
	ApplyPreset(currentPreset, value)
end)

BrightnessSlider = CreateSlider(BrightnessUI, "Brightness", function(value)
	Lighting.Brightness = value
end)
ContrastSlider = CreateSlider(ContrastUI, "Contrast", function(value)
	ColorCorrection.Contrast = value
end)
SaturationSlider = CreateSlider(SaturationUI, "Saturation", function(value)
	ColorCorrection.Saturation = value
end)
ExposureSlider = CreateSlider(ExposureUI, "Saturation", function(value)
	Lighting.ExposureCompensation = value
end)

GraphicsPresetButton.MouseButton1Click:Connect(function()
	currentPreset = currentPreset == "Default" and "GFX1" or "Default"
	GraphicsPresetButton.DisplayText.Text = currentPreset
	ApplyPreset(currentPreset, TimeSlider.Get())
end)

GSRButton.MouseButton1Click:Connect(function()
	game.Lighting.GlobalShadows =not game.Lighting.GlobalShadows
	local isGSR = game.Lighting.GlobalShadows
	GSRButton.DisplayText.TextColor3 = (isGSR and Color3.new(0.333333, 0.666667, 0.498039) or Color3.new(1, 0.384314, 0.396078))
	GSRButton.DisplayText.Text = tostring(isGSR and "ON" or "OFF")
end)

DOFButton.MouseButton1Click:Connect(function()
	game.Lighting.DepthOfField.Enabled =not game.Lighting.DepthOfField.Enabled
	local isDOF = game.Lighting.DepthOfField.Enabled
	DOFButton.DisplayText.TextColor3 = (isDOF and Color3.new(0.333333, 0.666667, 0.498039) or Color3.new(1, 0.384314, 0.396078))
	DOFButton.DisplayText.Text = tostring(isDOF and "ON" or "OFF")
end)

BrightnessSlider.Set(Lighting.Brightness)
ContrastSlider.Set(ColorCorrection.Contrast)
SaturationSlider.Set(ColorCorrection.Saturation)
ExposureSlider.Set(Lighting.ExposureCompensation)

GraphicsPresetButton.DisplayText.Text = currentPreset

ApplyPreset(currentPreset, 0)
TimeSlider.Set(0)

local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera
local MAX_RENDER_DISTANCE = SETTINGS.Render.Max
local MIN_RENDER_DISTANCE = SETTINGS.Render.Min

local RenderSlider = CreateSlider(RenderingUI, "Render", function(value)
	MAX_RENDER_DISTANCE = value
	MIN_RENDER_DISTANCE = value * 0.75
end)

local function GetDistance(obj)
	local p = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart")
	if not p then return math.huge end
	return (camera.CFrame.Position - p.Position).Magnitude
end

RunService.RenderStepped:Connect(function()
	for _, model in ipairs(RenderingFolder:GetChildren()) do
		local dist = GetDistance(model)
		if dist > MAX_RENDER_DISTANCE then
			model.Parent = RenderStorage
		end
	end
	for _, model in ipairs(RenderStorage:GetChildren()) do
		local dist = GetDistance(model)
		if dist < MIN_RENDER_DISTANCE then
			model.Parent = RenderingFolder
		end
	end
end)
