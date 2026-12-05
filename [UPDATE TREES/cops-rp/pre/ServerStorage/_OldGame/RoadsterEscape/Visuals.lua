-- Geometry only. All motion, rewards and collision rules belong to the game chassis.
-- CarPack mesh IDs below were inspected in the user's local CarPack place.
-- The optional wheel hub is geometry from the sanitized 4812411796 reference.
local Visuals = {}

local V3, CF = Vector3.new, CFrame.new
local COLORS = {
	Silver = Color3.fromRGB(193, 202, 214), Black = Color3.fromRGB(13, 17, 23),
	Glass = Color3.fromRGB(17, 29, 39), Ivory = Color3.fromRGB(232, 226, 208),
	Ice = Color3.fromRGB(111, 226, 255), Tire = Color3.fromRGB(18, 19, 22),
	Metal = Color3.fromRGB(97, 108, 121), White = Color3.fromRGB(242, 249, 255),
}
local PAINT_FALLBACK = {
	Silver = COLORS.Silver, Red = Color3.fromRGB(181, 26, 38), White = Color3.fromRGB(237, 239, 241),
	Black = Color3.fromRGB(25, 29, 36), Blue = Color3.fromRGB(30, 92, 184),
	Gold = Color3.fromRGB(207, 163, 67), Orange = Color3.fromRGB(239, 112, 32),
}

local function colorValue(value)
	if typeof(value) == "Color3" then return value end
	if type(value) == "table" then
		local r, g, b = value.r or value.R or value[1], value.g or value.G or value[2], value.b or value.B or value[3]
		if r and g and b then
			if math.max(r, g, b) > 1 then return Color3.fromRGB(r, g, b) end
			return Color3.new(r, g, b)
		end
	end
	return nil
end

local function resolveColor(equipped, config, category, default)
	local selection = equipped and (equipped[category] or equipped[string.lower(category)])
	local direct = colorValue(selection)
	if direct then return direct end
	local list = config and config.Cosmetics and config.Cosmetics[category]
	if list then
		for index, option in pairs(list) do
			if selection == option.id or selection == option.name or selection == index then
				return colorValue(option.color or option.Color) or default
			end
		end
	end
	if category == "Paint" and PAINT_FALLBACK[selection] then return PAINT_FALLBACK[selection] end
	return default
end

local function part(model, name, size, frame, color, material, class)
	local p = Instance.new(class or "Part")
	p.Name = name
	p.Size = size
	p.CFrame = frame
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = true
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color or COLORS.Black
	if p:IsA("Part") then
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
	end
	p.Parent = model
	return p
end

local function paint(model, name, size, frame, class)
	local p = part(model, name, size, frame, COLORS.Silver, Enum.Material.Metal, class)
	p:SetAttribute("Customization", "Paint")
	p.Reflectance = 0.08
	return p
end

local function interior(model, name, size, frame)
	local p = part(model, name, size, frame, COLORS.Ivory)
	p:SetAttribute("Customization", "Interior")
	return p
end

local function glass(model, name, size, frame, transparency)
	local p = part(model, name, size, frame, COLORS.Glass, Enum.Material.Glass)
	p.Transparency = transparency or 0.28
	p.Reflectance = 0.12
	return p
end

local function beam(model, name, a, b, thickness, color, isPaint)
	local frame = CFrame.lookAt((a+b)/2, b)
	if isPaint then return paint(model, name, V3(thickness, thickness, (a-b).Magnitude), frame) end
	return part(model, name, V3(thickness, thickness, (a-b).Magnitude), frame, color)
end

local function cylinder(model, name, size, frame, color, material)
	local p = part(model, name, size, frame, color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function label(onPart, face, text, color, textSize)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Badge"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 100
	gui.LightInfluence = 0.3
	gui.Parent = onPart
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextColor3 = color or COLORS.White
	l.TextSize = textSize or 32
	l.TextScaled = true
	l.Font = Enum.Font.GothamMedium
	l.Parent = gui
	return gui
end

local function newModel(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	local root = part(m, "ChassisRoot", V3(1, 1, 1), CF(), COLORS.Black)
	root.Transparency = 1
	root.CastShadow = false
	m.PrimaryPart = root
	m:SetAttribute("FrontAxis", "-Z")
	m:SetAttribute("GeometryOnly", true)
	m.Parent = parent
	return m
end

local function wheel(model, x, z)
	local side = x < 0 and -1 or 1
	local center = V3(x, 1.31, z)
	local tire = cylinder(model, "PerformanceTire", V3(0.78, 2.62, 2.62), CF(center), COLORS.Tire)
	tire:SetAttribute("Wheel", true)
	local rimX = x + side*0.41
	cylinder(model, "AlloyRim", V3(0.07, 2.05, 2.05), CF(rimX, 1.31, z), COLORS.Metal, Enum.Material.Metal)
	cylinder(model, "RecessedHub", V3(0.08, 1.81, 1.81), CF(rimX + side*0.045, 1.31, z), COLORS.Black, Enum.Material.Metal)
	for i = 0, 4 do
		local angle = math.rad(i*72 + 15)
		local frame = CF(rimX + side*0.1, 1.31, z) * CFrame.Angles(angle, 0, 0) * CF(0, 0.48, 0)
		part(model, "TurbineSpoke", V3(0.12, 0.9, 0.17), frame, Color3.fromRGB(167, 178, 192), Enum.Material.Metal)
	end
	-- This small hub is the only mesh used from the Cybertruck reference. No source scripts are cloned.
	local hub = part(model, "ReferenceWheelHub", V3(0.14, 0.57, 0.57), CF(rimX + side*0.17, 1.31, z) * CFrame.Angles(0, math.pi/2, 0), COLORS.Metal, Enum.Material.Metal)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = "rbxassetid://4459838829"
	mesh.Scale = V3(0.25, 0.25, 0.12)
	mesh.Parent = hub
	cylinder(model, "HubCap", V3(0.14, 0.3, 0.3), CF(rimX + side*0.21, 1.31, z), COLORS.Black, Enum.Material.Metal)
	part(model, "BrakeCaliper", V3(0.12, 0.66, 0.24), CF(rimX, 1.38, z+0.55), Color3.fromRGB(186, 30, 39), Enum.Material.Metal)
end

local function seat(model, x)
	part(model, "SeatBlackShell", V3(1.57, 1.83, 0.42), CF(x, 2.34, 1.23) * CFrame.Angles(math.rad(-11), 0, 0), COLORS.Black)
	interior(model, "SeatCushion", V3(1.34, 0.3, 1.61), CF(x, 1.61, 0.52))
	interior(model, "SeatBack", V3(1.31, 1.53, 0.29), CF(x, 2.35, 1.03) * CFrame.Angles(math.rad(-11), 0, 0))
	interior(model, "Headrest", V3(0.89, 0.49, 0.34), CF(x, 3.09, 1.18))
	for _, side in {-1, 1} do
		interior(model, "SeatBolster", V3(0.16, 0.43, 1.32), CF(x+side*0.66, 1.83, 0.59))
	end
	part(model, "Seatbelt", V3(0.11, 1.52, 0.04), CF(x+0.36, 2.36, 0.84) * CFrame.Angles(math.rad(-11), 0, math.rad(14)), COLORS.Black)
end

function Visuals.createRoadster(parent, equipped, Config)
	local m = newModel(parent, "TeslaRoadster")
	m:SetAttribute("VehicleType", "Roadster")
	m:SetAttribute("Width", 7.6)
	m:SetAttribute("Length", 16)
	m:SetAttribute("ReferenceAsset", 4812411796)
	m:SetAttribute("ReferenceScriptsIncluded", false)

	-- Low floor and sharply raked nose; the rear deck is completely enclosed.
	part(m, "CarbonUnderbody", V3(6.6, 0.35, 14.8), CF(0, 0.8, 0), COLORS.Black)
	part(m, "FrontSplitter", V3(7.05, 0.15, 1.6), CF(0, 0.92, -7.13), COLORS.Black)
	paint(m, "SlopingHood", V3(6.75, 1.05, 5.6), CF(0, 1.72, -4.72), "WedgePart")
	paint(m, "FrontNose", V3(6.72, 0.37, 0.34), CF(0, 1.2, -7.63))
	part(m, "LowerAirIntake", V3(5.7, 0.39, 0.08), CF(0, 1.04, -7.83), COLORS.Black)
	paint(m, "ClosedRearDeck", V3(6.86, 0.55, 4.45), CF(0, 2.12, 5.4))
	paint(m, "ClosedRearPanel", V3(6.76, 1.28, 0.43), CF(0, 1.64, 7.56))
	part(m, "RearDiffuser", V3(6.75, 0.52, 1.32), CF(0, 0.86, 7.13), COLORS.Black)
	for _, x in {-2.65, -1.33, 0, 1.33, 2.65} do
		part(m, "DiffuserFin", V3(0.09, 0.45, 1.25), CF(x, 0.62, 7.16), COLORS.Black)
	end
	for _, side in {-1, 1} do
		paint(m, "Door", V3(0.32, 1.08, 6.65), CF(side*3.15, 1.75, 0.12))
		paint(m, "SculptedShoulder", V3(0.53, 0.28, 7.25), CF(side*3.12, 2.34, 0.25))
		part(m, "CarbonSill", V3(0.48, 0.35, 7.26), CF(side*3.18, 0.97, 0.18), COLORS.Black)
		for _, z in {-4.67, 4.79} do
			for a=0,8 do
				local t0=a*math.pi/9;local t1=(a+1)*math.pi/9
				local p0=V3(side*3.14,1.31+math.sin(t0)*1.48,z+math.cos(t0)*1.48)
				local p1=V3(side*3.14,1.31+math.sin(t1)*1.48,z+math.cos(t1)*1.48)
				paint(m,'SculptedWheelArch',V3(.65,.22,(p1-p0).Magnitude+.08),CFrame.lookAt((p0+p1)/2,p1))
			end
		end
		paint(m, "FrontOuterWing", V3(0.6, 1.12, 5.7), CF(side*3.13, 1.69, -4.73), "WedgePart")
		paint(m, "RearOuterWing", V3(0.61, 0.66, 4.22), CF(side*3.13, 2.13, 5.45))
		part(m, "FlushDoorHandle", V3(0.04, 0.065, 0.67), CF(side*3.325, 2.28, 1.16), COLORS.Black)
		part(m, "SideIntake", V3(0.04, 0.36, 0.88), CF(side*3.326, 1.69, 2.43), COLORS.Black)
		paint(m, "MirrorArm", V3(0.36, 0.09, 0.2), CF(side*3.37, 2.61, -1.7))
		paint(m, "Mirror", V3(0.52, 0.22, 0.56), CF(side*3.58, 2.65, -1.6))
		part(m, "MirrorGlass", V3(0.41, 0.14, 0.02), CF(side*3.58, 2.66, -1.31), COLORS.Glass, Enum.Material.Glass)
		wheel(m, side*3.31, -4.63)
		wheel(m, side*3.31, 4.75)
	end

	-- Openly modeled cabin, visible through smoked glass.
	part(m, "CabinFloor", V3(5.55, 0.17, 5.4), CF(0, 1.26, 0.25), COLORS.Black)
	seat(m, -1.32)
	seat(m, 1.32)
	-- A seated driver makes the getaway readable from the cinematic camera.
	-- This is a lightweight visual mannequin, independent of character spawning.
	local driverSuit = Color3.fromRGB(27, 36, 48)
	local driverSkin = Color3.fromRGB(194, 145, 112)
	part(m, "DriverTorso", V3(0.86, 0.94, 0.48), CF(-1.32, 2.38, 0.57) * CFrame.Angles(math.rad(-9), 0, 0), driverSuit)
	part(m, "DriverCollar", V3(0.4, 0.14, 0.31), CF(-1.32, 2.86, 0.56), COLORS.Black)
	local driverHead = part(m, "DriverHead", V3(0.61, 0.7, 0.6), CF(-1.32, 3.13, 0.48), driverSkin)
	driverHead.Shape = Enum.PartType.Ball
	local driverHair = part(m, "DriverHair", V3(0.64, 0.27, 0.61), CF(-1.32, 3.38, 0.51), Color3.fromRGB(34, 28, 26))
	driverHair.Shape = Enum.PartType.Ball
	part(m, "DriverShades", V3(0.51, 0.13, 0.045), CF(-1.32, 3.17, 0.185), COLORS.Black)
	for _, side in {-1, 1} do
		local x = -1.32 + side*0.24
		part(m, "DriverThigh", V3(0.34, 0.31, 0.9), CF(x, 1.91, 0.1), driverSuit)
		part(m, "DriverLowerLeg", V3(0.3, 0.45, 0.32), CF(x, 1.63, -0.33) * CFrame.Angles(math.rad(-18), 0, 0), driverSuit)
		part(m, "DriverShoe", V3(0.34, 0.19, 0.58), CF(x, 1.43, -0.53), COLORS.Black)
		local shoulder = V3(-1.32 + side*0.48, 2.65, 0.39)
		local elbow = V3(-1.32 + side*0.54, 2.32, -0.27)
		local hand = V3(-1.32 + side*0.37, 2.54, -0.96)
		beam(m, "DriverUpperArm", shoulder, elbow, 0.25, driverSuit)
		beam(m, "DriverForearm", elbow, hand, 0.21, driverSuit)
		local handPart = part(m, "DriverHand", V3(0.21, 0.23, 0.22), CF(hand), driverSkin)
		handPart.Shape = Enum.PartType.Ball
	end
	beam(m, "DriverSeatbelt", V3(-1.72, 2.83, 0.28), V3(-0.98, 1.96, 0.25), 0.1, Color3.fromRGB(75, 86, 101))
	part(m, "Dashboard", V3(5.36, 0.38, 0.95), CF(0, 2.21, -1.78), COLORS.Black)
	interior(m, "DashboardInlay", V3(5.15, 0.095, 0.14), CF(0, 2.22, -1.25))
	part(m, "DashboardAmbientStrip", V3(5.12, 0.035, 0.04), CF(0, 2.3, -1.25), Color3.fromRGB(211, 47, 46), Enum.Material.Neon)
	interior(m, "CenterConsole", V3(0.65, 0.55, 2.9), CF(0, 1.83, 0.09))
	part(m, "ConsoleTop", V3(0.57, 0.06, 2.58), CF(0, 2.14, 0.08), COLORS.Black)
	local screen = part(m, "CenterDisplay", V3(0.81, 0.74, 0.08), CF(0, 2.53, -1.22) * CFrame.Angles(math.rad(-11), 0, 0), COLORS.Black)
	label(screen, Enum.NormalId.Back, "R\nREADY", COLORS.Ice)
	local steeringCenter = V3(-1.32, 2.49, -0.99)
	for i = 0, 11 do
		local a, b = i*math.pi/6, (i+1)*math.pi/6
		beam(m, "SteeringRim", steeringCenter+V3(math.cos(a)*0.46, math.sin(a)*0.38, 0), steeringCenter+V3(math.cos(b)*0.46, math.sin(b)*0.38, 0), 0.085, COLORS.Black)
	end
	part(m, "SteeringHub", V3(0.43, 0.2, 0.12), CF(steeringCenter), COLORS.Black)
	beam(m, "SteeringSpoke", steeringCenter, steeringCenter+V3(0, -0.36, 0), 0.07, COLORS.Metal)

	glass(m, "Windshield", V3(5.31, 0.075, 2.66), CF(0, 2.95, -1.5) * CFrame.Angles(math.rad(-32), 0, 0), 0.3)
	glass(m, "PanoramicCanopy", V3(5.18, 0.095, 2.57), CF(0, 3.69, 0.81), 0.31)
	glass(m, "RearGlass", V3(5.17, 0.075, 2.28), CF(0, 3.05, 2.84) * CFrame.Angles(math.rad(34), 0, 0), 0.27)
	for _, side in {-1, 1} do
		glass(m, "SideWindow", V3(0.055, 0.96, 3.2), CF(side*2.66, 2.92, 0.55), 0.42)
		beam(m, "APillar", V3(side*2.76, 2.2, -2.63), V3(side*2.57, 3.72, -0.36), 0.13, nil, true)
		beam(m, "RoofRail", V3(side*2.57, 3.72, -0.36), V3(side*2.57, 3.72, 2.04), 0.12, nil, true)
		beam(m, "RearPillar", V3(side*2.57, 3.72, 2.04), V3(side*2.81, 2.39, 3.77), 0.27, nil, true)
		part(m, "WindowSill", V3(0.12, 0.12, 5.1), CF(side*2.77, 2.32, 0.35), COLORS.Black)
	end

	part(m, "FrontLightBar", V3(6.34, 0.075, 0.065), CF(0, 1.59, -7.82), COLORS.White, Enum.Material.Neon)
	for _, side in {-1, 1} do
		part(m, "FrontLightWing", V3(0.075, 0.075, 1.02), CF(side*3.17, 1.65, -7.35) * CFrame.Angles(math.rad(-7), 0, 0), COLORS.White, Enum.Material.Neon)
	end
	part(m, "RearLightBar", V3(6.42, 0.12, 0.065), CF(0, 2.24, 7.805), Color3.fromRGB(255, 35, 42), Enum.Material.Neon)
	part(m, "RearLightBrow", V3(6.47, 0.05, 0.09), CF(0, 2.33, 7.805), COLORS.Black)
	for _, x in {-2.15, 2.15} do
		part(m, "SpoilerMount", V3(0.15, 0.36, 0.55), CF(x, 2.56, 6.73), COLORS.Black, Enum.Material.Metal)
	end
	part(m, "ActiveSpoiler", V3(6.72, 0.11, 0.87), CF(0, 2.8, 6.75) * CFrame.Angles(math.rad(-5), 0, 0), COLORS.Black, Enum.Material.Metal)
	local badge = part(m, "TeslaBadge", V3(0.47, 0.025, 0.62), CF(0, 1.77, -5.27) * CFrame.Angles(math.rad(-10.5), 0, 0), COLORS.Silver, Enum.Material.Metal)
	label(badge, Enum.NormalId.Top, "T", COLORS.White)
	local rearBadge = part(m, "RoadsterWordmark", V3(2.2, 0.23, 0.015), CF(0, 1.87, 7.79), COLORS.Black)
	label(rearBadge, Enum.NormalId.Back, "R O A D S T E R", COLORS.White)

	-- Rear/downward rockets. They are visual-only; the arcade chassis owns lift.
	local exhaustDirection = V3(0, -0.68, 0.73).Unit
	for i, x in {-2.55, -0.87, 0.87, 2.55} do
		local pos = V3(x, 0.91, 7.39)
		local orient = CFrame.lookAt(pos, pos+exhaustDirection) * CFrame.Angles(0, math.pi/2, 0)
		cylinder(m, "RocketNozzle"..i, V3(0.64, 0.63, 0.63), orient, COLORS.Metal, Enum.Material.Metal)
		local throat = cylinder(m, "RocketThroat"..i, V3(0.055, 0.46, 0.46), orient * CF(0.335, 0, 0), COLORS.Black)
		local light = Instance.new("PointLight")
		light.Name = "RocketGlow"
		light.Color = COLORS.Ice
		light.Brightness = 1.5
		light.Range = 10
		light.Enabled = false
		light:SetAttribute("FlightVisual", true)
		light:SetAttribute("Customization", "BoostColor")
		light.Parent = throat
		for layer = 1, 2 do
			local length = layer == 1 and 3.1 or 1.9
			local width = layer == 1 and 0.55 or 0.26
			local origin = pos + exhaustDirection*(0.43+length/2)
			local flame = part(m, layer == 1 and "RocketFlame" or "RocketCore", V3(width, width, length), CFrame.lookAt(origin, origin+exhaustDirection), layer == 1 and COLORS.Ice or COLORS.White, Enum.Material.Neon)
			flame.Shape = Enum.PartType.Ball
			flame.CastShadow = false
			flame.Transparency = 1
			flame:SetAttribute("FlightVisual", true)
			flame:SetAttribute("FlightTransparency", layer == 1 and 0.28 or 0.05)
			flame:SetAttribute("Customization", layer == 1 and "BoostColor" or "BoostCore")
		end
	end
	Visuals.applyCustomization(m, equipped, Config)
	return m
end

function Visuals.applyCustomization(model, equipped, Config)
	local colors = {
		Paint = resolveColor(equipped, Config, "Paint", COLORS.Silver),
		Interior = resolveColor(equipped, Config, "Interior", COLORS.Ivory),
		BoostColor = resolveColor(equipped, Config, "BoostColor", COLORS.Ice),
	}
	for _, item in model:GetDescendants() do
		local category = item:GetAttribute("Customization")
		if colors[category] and (item:IsA("BasePart") or item:IsA("Light")) then
			item.Color = colors[category]
		elseif category == "BoostCore" and item:IsA("BasePart") then
			item.Color = colors.BoostColor:Lerp(COLORS.White, 0.78)
		end
	end
end

function Visuals.setFlight(model, on, roll)
	-- State caching avoids rescanning the car every render frame.
	if model:GetAttribute("RocketsOn") == (on == true) then return end
	model:SetAttribute("RocketsOn", on == true)
	for _, item in model:GetDescendants() do
		if item:GetAttribute("FlightVisual") then
			if item:IsA("BasePart") then item.Transparency = on and (item:GetAttribute("FlightTransparency") or 0) or 1 end
			if item:IsA("Light") or item:IsA("ParticleEmitter") then item.Enabled = on == true end
		end
	end
end

-- Each entry is {mesh ID, texture ID, original size, original pivot-relative position,
-- raw mesh size}. SpecialMesh Scale uses the inspected mesh size, not guessed extents.
local TRAFFIC = {
	sedan = {length=27.578861, ground=4.305135, parts={
		{100670318238513,117924685055139,{12.458634,3.807061,11.922915},{0,2.326968,1.16671},{22.58729,6.902136,21.616039}},
		{118455052472772,100303818290874,{10.690441,7.53715,27.578861},{0,0.536559,0},{19.381586,13.664724,50}},
		{124681925929598,130330829339997,{10.571978,3.883661,3.883661},{0,-2.363304,-8.168373},{19.166813,7.041011,7.04101},true},
		{135469103619096,71096219672999,{10.571978,3.883661,3.883661},{0,-2.363304,7.87944},{19.166813,7.041011,7.04101},true},
	}},
	suv = {length=28.636856, ground=5.08083, parts={
		{78784908414572,121093773248844,{11.932095,1.20512,0.982557},{0,2.044919,-3.397644},{20.833458,2.104142,1.715546}},
		{106123872103274,118897318947836,{10.925848,8.500276,28.636856},{0,0.596575,0},{19.07655,14.841496,50}},
		{94398661372826,114379914052235,{10.501827,0.378233,3.494407},{0,0.872867,0.634727},{18.336208,0.660395,6.101241}},
		{132249015330811,123955859292618,{10.760838,4.482385,4.482385},{0,-2.839638,-9.496275},{18.788441,7.826251,7.826251},true},
		{80591352074864,130946768363717,{10.760838,4.482385,4.482385},{0,-2.839638,8.233757},{18.788441,7.826251,7.826251},true},
	}},
	sports = {length=25, ground=3.01101, parts={
		{84446947231777,114550155517158,{11.539127,5.379607,25},{0,0.321207,0},{23.078255,10.759213,50}},
		{99882710275303,97486857039745,{10.593035,3.413696,3.394995},{0,-1.304162,-6.463448},{21.186069,6.827392,6.78999},true},
		{88927039117677,124729638717700,{10.593035,3.413696,3.394996},{0,-1.304162,7.633232},{21.186069,6.827392,6.789991},true},
	}},
}
local TRAFFIC_COLORS = {
	Color3.fromRGB(203, 211, 220), Color3.fromRGB(178, 71, 66), Color3.fromRGB(86, 120, 163),
	Color3.fromRGB(216, 187, 94), Color3.fromRGB(85, 108, 98), Color3.fromRGB(121, 128, 139),
}

function Visuals.createTraffic(parent, kind, colorIndex)
	local key = type(kind) == "number" and ({"sedan", "suv", "sports"})[(kind-1)%3+1] or string.lower(tostring(kind or "sedan"))
	local police = key == "police" or key == "cop"
	if key == "truck" or key == "van" or key == "roadblock" then key = "suv" end
	local data = TRAFFIC[key] or TRAFFIC.sedan
	local m = newModel(parent, police and "PoliceCruiser" or "Traffic_"..key)
	m:SetAttribute("CarPackReference", key == "suv" and "Cully" or key == "sports" and "Laventador" or "Korolla")
	m:SetAttribute("Width", 7)
	m:SetAttribute("Length", 15.5)
	local scale = 15.5/data.length
	local color = typeof(colorIndex) == "Color3" and colorIndex or TRAFFIC_COLORS[((tonumber(colorIndex) or 1)-1)%#TRAFFIC_COLORS+1]
	if police then color = Color3.fromRGB(198, 205, 219) end
	for index, entry in data.parts do
		local sz, pos, native = entry[3], entry[4], entry[5]
		local p = part(m, entry[6] and "WheelAxle" or "CarPackBody"..index, V3(sz[1],sz[2],sz[3])*scale, CF(pos[1]*scale,(pos[2]+data.ground)*scale,pos[3]*scale), entry[6] and Color3.new(1,1,1) or color)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = "rbxassetid://"..entry[1]
		mesh.TextureId = "rbxassetid://"..entry[2]
		mesh.Scale = V3(sz[1]/native[1],sz[2]/native[2],sz[3]/native[3])*scale
		mesh.Parent = p
	end
	if police then
		part(m, "PoliceLightMount", V3(3.6, 0.12, 0.8), CF(0, 4.82, 0), COLORS.Black)
		local red = part(m, "PoliceRed", V3(1.48, 0.24, 0.66), CF(-0.86, 5, 0), Color3.fromRGB(255, 35, 42), Enum.Material.Neon)
		local blue = part(m, "PoliceBlue", V3(1.48, 0.24, 0.66), CF(0.86, 5, 0), Color3.fromRGB(40, 114, 255), Enum.Material.Neon)
		for _, lamp in {red, blue} do
			local light = Instance.new("PointLight")
			light.Name = "PoliceSirenGlow"
			light.Color = lamp.Color
			light.Brightness = 1.3
			light.Range = 12
			light.Parent = lamp
		end
	end
	return m
end

return Visuals
