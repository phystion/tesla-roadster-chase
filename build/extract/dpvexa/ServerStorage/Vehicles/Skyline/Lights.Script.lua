local RunService = game:GetService("RunService")
local seat = script.Parent:WaitForChild("DriveSeat")
local lightsFolder = script.Parent.Body:WaitForChild("Lights")

local config = {
	Brake = {Color = Color3.fromRGB(172, 36, 38), OnTransparency = 0.5, OffTransparency = 0.5, DimTransparency = 0.75, Brightness = 1.5, DimBrightness = 0.15},
	Reverse = {Color = Color3.fromRGB(225, 225, 225), OnTransparency = 0.2, OffTransparency = 1, Brightness = 1.5},
	LowBeam = {Color = Color3.fromRGB(200, 200, 200), OnTransparency = 0.5, OffTransparency = 0, Brightness = 1},
	HighBeam = {Color = Color3.fromRGB(255, 255, 255), OnTransparency = 0.25, OffTransparency = 0.5, Brightness = 2}
}

local carIsOn, lowBeamsOn, highBeamsFlashing, braking = false, false, false, false
local gear = 0

local lightParts = {}
for _, part in ipairs(lightsFolder:GetDescendants()) do
	if part:IsA("BasePart") or part:IsA("MeshPart") then
		local tags = {}
		for tag in part.Name:gmatch("[^/]+") do tags[tag] = true end
		local lights = {}
		for _, light in ipairs(part:GetDescendants()) do
			if light:IsA("PointLight") or light:IsA("SpotLight") then
				light.Enabled = true
				light.Brightness = 0
				lights[#lights + 1] = light
			end
		end
		lightParts[#lightParts + 1] = {Instance = part, Tags = tags, Lights = lights}
	end
end

local lerpFactor = 0.25
RunService.Heartbeat:Connect(function()
	for _, lightData in ipairs(lightParts) do
		local part, tags = lightData.Instance, lightData.Tags
		local targetColor, targetTransparency, targetBrightness

		if not carIsOn then
			targetColor, targetTransparency, targetBrightness = part.Color, 0.5, 0
		elseif tags.HL then
			if highBeamsFlashing then
				targetColor, targetTransparency, targetBrightness = config.HighBeam.Color, config.HighBeam.OnTransparency, config.HighBeam.Brightness
			else
				local cfg = config.LowBeam
				targetColor, targetTransparency, targetBrightness =
					cfg.Color, (lowBeamsOn and cfg.OnTransparency or cfg.OffTransparency), (lowBeamsOn and cfg.Brightness or 0)
			end
		elseif lowBeamsOn and (tags.BL or tags.RL) then
			if tags.BL then
				local cfg = config.Brake
				if braking then
					targetColor, targetTransparency, targetBrightness = cfg.Color, cfg.OnTransparency, cfg.Brightness
				else
					targetColor, targetTransparency, targetBrightness = cfg.Color, cfg.DimTransparency, cfg.DimBrightness
				end
			elseif tags.RL and gear == -1 then
				local cfg = config.Reverse
				targetColor, targetTransparency, targetBrightness = cfg.Color, cfg.OnTransparency, cfg.Brightness
			else
				targetColor, targetTransparency, targetBrightness = part.Color, 1, 0
			end
		else
			targetColor, targetTransparency, targetBrightness = part.Color, 1, 0
		end

		part.Color = part.Color:Lerp(targetColor, lerpFactor)
		part.Transparency += (targetTransparency - part.Transparency) * lerpFactor

		for _, l in ipairs(lightData.Lights) do
			l.Brightness += (targetBrightness - l.Brightness) * lerpFactor
		end

		local shouldBeNeon = carIsOn and lowBeamsOn
		local targetMaterial = shouldBeNeon and Enum.Material.Neon or Enum.Material.Glass
		if part.Material ~= targetMaterial then
			part.Material = targetMaterial
		end
	end
end)

seat:GetPropertyChangedSignal("Throttle"):Connect(function()
	braking = seat.Throttle < 0
end)

script.Action.OnServerEvent:Connect(function(_, action, value)
	if action == "CarOn" then
		carIsOn = value
	elseif action == "Gear" then
		gear = value
	elseif action == "Flash" then
		highBeamsFlashing = value
	elseif action == "Lights" then
		lowBeamsOn = not lowBeamsOn
	end
end)
