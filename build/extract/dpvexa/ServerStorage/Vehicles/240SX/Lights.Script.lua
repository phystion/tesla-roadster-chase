local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local seat = script.Parent:WaitForChild("DriveSeat")
local lightsFolder = script.Parent.Body:WaitForChild("Lights")
local popupLightsFolder = script.Parent.Misc.Popups.PopupParts
local popupMotor = script.Parent.Misc.Popups.Hinge:WaitForChild("Pop")

local lowBeamsOn = false
local highBeamsFlashing = false
local gear = 0
local braking = false
local carIsOn = false
local lowToggleCount = 0

local popupTweenInfo = TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

local config = {
	Brake = {Color = Color3.new(0.67451, 0.141176, 0.14902), OnTransparency = 0.5, OffTransparency = 0.5, DimTransparency = 0.75, Brightness = 1.5, DimBrightness = 0.15},
	Reverse = {Color = Color3.new(0.882353, 0.882353, 0.882353), OnTransparency = 0.2, OffTransparency = 1, Brightness = 1.5},
	LowBeam = {Color = Color3.new(0.784314, 0.784314, 0.784314), OnTransparency = 0.5, OffTransparency = 0.5, Brightness = 1},
	HighBeam = {Color = Color3.new(1, 1, 1), OnTransparency = 0.25, OffTransparency = 0.5, Brightness = 2}
}

local lightParts = {}
for _, desc in ipairs(lightsFolder:GetDescendants()) do
	if desc:IsA("BasePart") or desc:IsA("MeshPart") then
		local tags = {}
		for tag in desc.Name:gmatch("[^/]+") do tags[tag] = true end
		local pointLights, spotLights = {}, {}
		for _, child in ipairs(desc:GetDescendants()) do
			if child:IsA("PointLight") or child:IsA("SpotLight") then
				table.insert(tags.HL and spotLights or pointLights, child)
				child.Enabled = true
				child.Brightness = 0
			end
		end
		lightParts[#lightParts+1] = {Instance = desc, Tags = tags, PointLights = pointLights, SpotLights = spotLights}
	end
end

local popupParts = {}
for _, desc in ipairs(popupLightsFolder:GetDescendants()) do
	if desc:IsA("BasePart") or desc:IsA("MeshPart") then
		local tags = {}
		for tag in desc.Name:gmatch("[^/]+") do tags[tag] = true end
		if tags.HL then
			local pointLights, spotLights = {}, {}
			for _, child in ipairs(desc:GetDescendants()) do
				if child:IsA("PointLight") or child:IsA("SpotLight") then
					table.insert(spotLights, child)
					child.Enabled = true
					child.Brightness = 0
				end
			end
			popupParts[#popupParts+1] = {Instance = desc, PointLights = pointLights, SpotLights = spotLights}
		end
	end
end

local function TweenPopupTo(angle)
	local targetC0 = CFrame.Angles(math.rad(angle), 0, 0)
	local tween = TweenService:Create(popupMotor, popupTweenInfo, {C0 = targetC0})
	tween:Play()
end

RunService.Heartbeat:Connect(function()
	for _, light in ipairs(lightParts) do
		local part = light.Instance
		local tags = light.Tags
		local targetColor, targetTransparency, targetBrightness = part.Color, 1, 0

		if carIsOn and lowToggleCount > 0 then
			if tags.HL then
				if lowBeamsOn then
					if highBeamsFlashing then
						targetColor = config.HighBeam.Color
						targetTransparency = config.HighBeam.OnTransparency
						targetBrightness = config.HighBeam.Brightness
					else
						targetColor = config.LowBeam.Color
						targetTransparency = config.LowBeam.OnTransparency
						targetBrightness = config.LowBeam.Brightness
					end
				else
					targetTransparency = config.LowBeam.OffTransparency
					targetBrightness = 0
				end
			elseif tags.BL then
				targetColor = config.Brake.Color
				if braking then
					targetTransparency = config.Brake.OnTransparency
					targetBrightness = config.Brake.Brightness
				elseif lowBeamsOn then
					targetTransparency = config.Brake.DimTransparency
					targetBrightness = config.Brake.DimBrightness
				else
					targetTransparency = config.Brake.OffTransparency
					targetBrightness = 0
				end
			elseif tags.RL then
				if gear == -1 then
					targetColor = config.Reverse.Color
					targetTransparency = config.Reverse.OnTransparency
					targetBrightness = config.Reverse.Brightness
				else
					targetTransparency = config.Reverse.OffTransparency
					targetBrightness = 0
				end
			end
		else
			targetTransparency = 0.5
			targetBrightness = 0
		end

		part.Color = part.Color:Lerp(targetColor, 0.25)
		part.Transparency = part.Transparency + (targetTransparency - part.Transparency) * 0.25
		for _, pl in ipairs(light.PointLights) do
			pl.Brightness = pl.Brightness + (targetBrightness - pl.Brightness) * 0.25
		end
		for _, sl in ipairs(light.SpotLights) do
			sl.Brightness = sl.Brightness + (targetBrightness - sl.Brightness) * 0.25
		end

		if carIsOn == false or lowBeamsOn == false then
			if part.Material ~= Enum.Material.Glass then
				part.Material = Enum.Material.Glass
			end
		else
			if part.Material ~= Enum.Material.Neon then
				part.Material = Enum.Material.Neon
			end
		end
	end

	for _, popup in ipairs(popupParts) do
		local targetBrightness = (carIsOn and lowBeamsOn) and config.LowBeam.Brightness or 0
		for _, sl in ipairs(popup.SpotLights) do
			sl.Brightness = sl.Brightness + (targetBrightness - sl.Brightness) * 0.25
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
		lowToggleCount = (lowToggleCount + 1) % 3
		if lowToggleCount == 1 then
			lowBeamsOn = true
			highBeamsFlashing = false
			TweenPopupTo(20)
		elseif lowToggleCount == 2 then
			lowBeamsOn = true
			highBeamsFlashing = false
			TweenPopupTo(45)
		else
			lowBeamsOn = false
			highBeamsFlashing = false
			TweenPopupTo(0)
		end
	end
end)
