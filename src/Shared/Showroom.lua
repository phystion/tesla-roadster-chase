--[[
	Showroom.lua (client presentation, owned by the world agent)

	The garage scene behind the title and garage screens: a closed showroom with a
	turntable, softboxes, rim lights and a polished floor, holding the preview Roadster.

	  local showroom = Showroom.new(Visuals, Config)
	  showroom:show()                        -- parent the set and apply the garage lighting
	  showroom:hide()                        -- unparent it and restore the map's own Lighting
	  showroom:car() -> Model                -- the preview Roadster
	  showroom:garageCamera(view, t) -> CFrame, fov
	      view: "Menu" (slow spin), "Exterior", "Rockets" (thrusters lit), "Aero" (rear deck,
	      wing), "Interior" (top-down cabin, clear glass), "Performance"
	  showroom:update(dt)                    -- turntable, flames for "Rockets", ambience
	  showroom:applyLook(equipped)           -- {Paint, BoostColor, Interior, Wing}
	  showroom:setDoorLoop(style?)           -- "GullWing" / "Butterfly": the doors open / close in a loop; nil stops
	  showroom:setWingLoop(on)               -- true while a Wing item is picked: the wing pops in / out
	  showroom:revEngine(engine)             -- one rev swell of that engine from the turntable (garage views)
	  showroom:setGlider(id?)                -- V5 2026-11-28: that glider (Shared/Gliders.model) open over the car, turned with
	                                         -- the turntable (view "Glider"); nil takes it away
	                                         -- G6 2026-11-28 (the user: "make it so it displays the player holding them, not the
	                                         -- car"): the glider with a copy of the player hanging under it (Shared/GliderHold)
	                                         -- over the turntable INSTEAD of the car (the car is taken out of the set while it
	                                         -- shows; nil puts the car back as it was); no copy = the glider alone, never the car.
	                                         -- The Glider view has its own room light (Ambient) and its own framings for
	                                         -- phones, consoles and 4:3 tablets (viewFor)
	  showroom:setExternalJets(on)           -- true: "Rockets" lifts the car JET_LIFT and leaves the
	                                         -- jets to the caller (MenuController: the world's FLY jets)
	  showroom.look                          -- the last equipped table applied
	  showroom:isShown() -> bool
	  showroom:destroy()

	The set lives far above the map (ORIGIN) and is parented only while shown. Everything
	is client-side and anchored or welded (Weld with explicit C0) to an anchored root,
	with CanCollide/CanTouch/CanQuery off. show() snapshots every Lighting property and
	effect it changes; hide() puts them back exactly (effects it had to create are removed).
]]

local Lighting = game:GetService("Lighting")

local Showroom = {}
Showroom.__index = Showroom

local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local C = Color3.fromRGB
local PI, TAU = math.pi, math.pi*2
local sin, floor, max, clamp = math.sin, math.floor, math.max, math.clamp
local MAT = Enum.Material
local SHAPE = Enum.PartType
local IDENTITY = CFrame.identity
local VERTICAL = ANG(0, 0, PI/2) -- turns a cylinder's axis (X) upright
local SIDE_LIST = {-1, 1}

-- Far above the map (ground is around Y = 0): a closed room, so nothing outside shows.
Showroom.ORIGIN = CF(0, 3000, 0)

local function lerp(a, b, t) return a + (b - a)*t end

-- Critically damped spring, implicit Euler: stable for any dt.
local function spring(x, v, target, omega, dt)
	local f = 1 + 2*dt*omega
	local hoo = dt*omega*omega
	local hhoo = dt*hoo
	local detInv = 1/(f + hhoo)
	return (f*x + dt*v + hhoo*target)*detInv, (v + hoo*(target - x))*detInv
end

----------------------------------------------------------------------------------------
-- Instance builders (batched: a short yield every 200 parts)
----------------------------------------------------------------------------------------
local built = 0
local function tickBuild()
	built += 1
	if built%200 == 0 then task.wait() end
end

local function part(parent, name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Size = size
	p.CFrame = cf or IDENTITY
	p.Color = color or C(160, 160, 160)
	p.Material = material or MAT.SmoothPlastic
	p.Parent = parent
	tickBuild()
	return p
end

local function cylinder(parent, name, height, diameter, cf, color, material)
	return part(parent, name, V3(height, diameter, diameter), cf*VERTICAL, color, material, SHAPE.Cylinder)
end

local function weld(root, p, c0)
	p.Anchored = false
	p.Massless = true
	local w = Instance.new("Weld")
	w.C0 = c0 or root.CFrame:ToObjectSpace(p.CFrame)
	w.C1 = IDENTITY
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	tickBuild()
	return w
end

local function weldAll(model, root)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= root and d.Anchored then weld(root, d) end
	end
end

local function light(class, parentPart, props)
	local l = Instance.new(class)
	for k, v in pairs(props) do l[k] = v end
	l.Parent = parentPart
	return l
end

local function surfaceGui(onPart, face, pps)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps or 30
	g.LightInfluence = 0.15
	g.ResetOnSpawn = false
	g.Parent = onPart
	return g
end

local function label(parent, txt, color, font, pos, size)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = pos or UDim2.fromScale(0.5, 0.5)
	l.Size = size or UDim2.fromScale(1, 1)
	l.Text = txt
	l.TextColor3 = color
	l.Font = font or Enum.Font.GothamBold
	l.TextScaled = true
	l.Parent = parent
	return l
end

local function newModel(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function rootPart(model, cf)
	local root = part(model, "Root", V3(0.2, 0.2, 0.2), cf or IDENTITY, C(0, 0, 0))
	root.Transparency = 1
	model.PrimaryPart = root
	return root
end

----------------------------------------------------------------------------------------
-- Garage lighting (applied on show, the map's own Lighting restored exactly on hide)
----------------------------------------------------------------------------------------
local GARAGE_LIGHTING = {
	lighting = {Ambient = C(92, 94, 104), OutdoorAmbient = C(92, 94, 104), Brightness = 0, ClockTime = 21.6,
		EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 0.9, ExposureCompensation = 0.2,
		ShadowSoftness = 0.45, ColorShift_Top = C(0, 0, 0), ColorShift_Bottom = C(0, 0, 0),
		FogStart = 0, FogEnd = 100000},
	-- class -> {props, create when the map has none}
	effects = {
		Atmosphere = {{Density = 0, Offset = 0, Glare = 0, Haze = 0}, false},
		BloomEffect = {{Enabled = true, Intensity = 0.5, Size = 30, Threshold = 1.35}, true},
		ColorCorrectionEffect = {{Enabled = true, Brightness = 0.01, Contrast = 0.12, Saturation = -0.04, TintColor = C(242, 246, 255)}, true},
		SunRaysEffect = {{Intensity = 0}, false},
		DepthOfFieldEffect = {{Enabled = false}, false},
	},
}
Showroom.Lighting = GARAGE_LIGHTING

function Showroom:_applyLighting()
	if self.lightSnap then return end
	local snap = {props = {}, effects = {}}
	for key, value in pairs(GARAGE_LIGHTING.lighting) do
		local ok, old = pcall(function() return Lighting[key] end)
		if ok then
			snap.props[key] = old
			pcall(function() Lighting[key] = value end)
		end
	end
	for class, spec in pairs(GARAGE_LIGHTING.effects) do
		local props, create = spec[1], spec[2]
		local list = {}
		for _, child in ipairs(Lighting:GetChildren()) do
			if child.ClassName == class then table.insert(list, child) end
		end
		if #list == 0 and create then
			local inst = Instance.new(class)
			inst.Name = "Showroom"..class
			table.insert(snap.effects, {inst = inst, created = true})
			for key, value in pairs(props) do pcall(function() inst[key] = value end) end
			inst.Parent = Lighting
		end
		-- The first of each class carries the garage look; any extra copies are muted.
		for i, inst in ipairs(list) do
			local saved = {}
			for key in pairs(props) do
				local ok, old = pcall(function() return inst[key] end)
				if ok then saved[key] = old end
			end
			if i > 1 then
				local ok, enabled = pcall(function() return inst.Enabled end)
				if ok then saved.Enabled = enabled end
			end
			table.insert(snap.effects, {inst = inst, saved = saved})
			if i == 1 then
				for key, value in pairs(props) do pcall(function() inst[key] = value end) end
			else
				pcall(function() inst.Enabled = false end)
			end
		end
	end
	self.lightSnap = snap
end

function Showroom:_restoreLighting()
	local snap = self.lightSnap
	if not snap then return end
	self.lightSnap = nil
	for key, value in pairs(snap.props) do pcall(function() Lighting[key] = value end) end
	for _, e in ipairs(snap.effects) do
		if e.created then
			e.inst:Destroy()
		elseif e.inst.Parent then
			for key, value in pairs(e.saved) do pcall(function() e.inst[key] = value end) end
		end
	end
end

----------------------------------------------------------------------------------------
-- Visuals access (pcall-safe)
----------------------------------------------------------------------------------------
function Showroom:_vis(name, ...)
	local f = self.visuals and self.visuals[name]
	if type(f) ~= "function" then return nil end
	local ok, a = pcall(f, ...)
	if not ok then
		if not self.visWarned[name] then
			self.visWarned[name] = true
			warn("[Showroom] Visuals."..name.." failed: "..tostring(a))
		end
		return nil
	end
	return a
end

function Showroom:_place(model, cf)
	if not model then return end
	local f = self.visuals and self.visuals.place
	if type(f) == "function" and pcall(f, model, cf) then return end
	pcall(model.PivotTo, model, cf)
end

----------------------------------------------------------------------------------------
-- The room (built in local space around the turntable, then moved to ORIGIN)
----------------------------------------------------------------------------------------
local FLOOR_Y = -0.6

function Showroom:_build()
	local g = Instance.new("Model")
	g.Name = "RoadsterShowroom"
	self.set = g
	self.finLights = {}

	-- Polished resin floor with faint tile seams.
	local floorPart = part(g, "Floor", V3(100, 1, 96), CF(0, FLOOR_Y - 0.5, -3), C(38, 40, 46))
	floorPart.Reflectance = 0.2
	for i = -3, 3 do
		part(g, "SeamX", V3(0.07, 0.02, 94), CF(i*13, FLOOR_Y + 0.006, -3), C(16, 17, 20))
		part(g, "SeamZ", V3(98, 0.02, 0.07), CF(0, FLOOR_Y + 0.006, -3 + i*13), C(16, 17, 20))
	end

	-- Turntable (one assembly; the car pivots with it in update).
	local tt = newModel(g, "Turntable")
	local ttRoot = rootPart(tt)
	cylinder(tt, "Deck", 0.6, 26, CF(0, -0.3, 0), C(40, 42, 48), MAT.Metal).Reflectance = 0.1
	cylinder(tt, "Inlay", 0.02, 23.2, CF(0, 0.004, 0), C(25, 26, 30))
	cylinder(tt, "RimLight", 0.12, 26.3, CF(0, -0.33, 0), C(150, 170, 200), MAT.Neon)
	for i = 0, 11 do
		part(tt, "Marker", V3(0.16, 0.02, 1.1), ANG(0, i*TAU/12, 0)*CF(0, 0.006, -12.35), C(132, 138, 148), MAT.Metal)
	end
	weldAll(tt, ttRoot)
	self.turntable = ttRoot
	part(g, "Plinth", V3(0.04, 31, 31), CF(0, FLOOR_Y + 0.02, 0)*VERTICAL, C(30, 31, 36), MAT.SmoothPlastic, SHAPE.Cylinder)

	-- Room shell.
	local wall = C(46, 48, 54)
	part(g, "BackWall", V3(100, 32, 1), CF(0, 15, -48.5), wall)
	part(g, "FrontWall", V3(100, 32, 1), CF(0, 15, 42.5), wall)
	part(g, "WallL", V3(1, 32, 92), CF(-48.5, 15, -3), wall)
	part(g, "WallR", V3(1, 32, 92), CF(48.5, 15, -3), wall)
	part(g, "Ceiling", V3(98, 1, 92), CF(0, 27.5, -3), C(20, 21, 24))
	part(g, "Underside", V3(100, 1, 96), CF(0, FLOOR_Y - 1.5, -3), C(20, 21, 24))
	for i = -7, 7 do
		part(g, "CeilingSlat", V3(0.6, 1.4, 90), CF(i*6.2, 26.5, -3), C(28, 29, 33))
	end

	-- Feature wall: fins with warm light slots, a restrained wordmark, a red hairline.
	for i = -6, 6 do
		local x = i*6.6
		part(g, "Fin", V3(1.2, 25, 2.4), CF(x, 11.9, -46.8), C(60, 63, 70))
		if i < 6 then
			local strip = part(g, "FinLight", V3(0.32, 20, 0.2), CF(x + 3.3, 11.2, -47.85), C(255, 232, 208), MAT.Neon)
			table.insert(self.finLights, strip)
		end
	end
	local header = part(g, "Header", V3(64, 5, 0.7), CF(0, 20.8, -45.3), C(20, 21, 25))
	local hg = surfaceGui(header, Enum.NormalId.Back, 24)
	hg.LightInfluence = 0
	label(hg, "R O A D S T E R", C(226, 230, 236), Enum.Font.Michroma, UDim2.fromScale(0.5, 0.46), UDim2.fromScale(0.62, 0.5))
	part(g, "Hairline", V3(13, 0.1, 0.08), CF(0, 18.95, -44.92), C(224, 49, 59), MAT.Neon)
	-- Wall wash from the header, plus grazing uplights at the base of the fins.
	light("SurfaceLight", header, {Face = Enum.NormalId.Bottom, Brightness = 1.2, Range = 24, Angle = 80, Color = C(255, 232, 210)})
	for i = -1, 1 do
		local pos = V3(i*19.8 + 3.3, FLOOR_Y + 0.25, -45.4)
		local can = part(g, "Uplight", V3(1, 0.4, 1), CFrame.lookAt(pos, pos + V3(0, 20, -2.3)), C(20, 20, 23), MAT.Metal)
		light("SpotLight", can, {Face = Enum.NormalId.Front, Brightness = 2, Range = 26, Angle = 45, Color = C(255, 226, 196)})
	end

	-- Side walls: pilasters with cool light coves, a glowing baseboard and a wall washer.
	for _, side in ipairs(SIDE_LIST) do
		for j = 0, 7 do
			local z = -42 + j*11
			part(g, "Pilaster", V3(1.6, 26, 3.2), CF(side*47.3, 12.4, z), C(54, 57, 64))
			part(g, "Cove", V3(0.22, 19, 0.3), CF(side*47.85, 12, z + 5.5), C(214, 228, 248), MAT.Neon)
		end
		part(g, "Baseboard", V3(0.2, 0.22, 88), CF(side*47.8, FLOOR_Y + 0.35, -3), C(190, 206, 230), MAT.Neon)
		local washer = part(g, "WallWasher", V3(0.6, 0.3, 86), CF(side*46.6, 25.6, -3), C(30, 31, 35), MAT.Metal)
		light("SurfaceLight", washer, {Face = Enum.NormalId.Bottom, Brightness = 1, Range = 28, Angle = 70, Color = C(230, 236, 248)})
	end
	part(g, "FrontBaseboard", V3(94, 0.22, 0.2), CF(0, FLOOR_Y + 0.35, 41.9), C(190, 206, 230), MAT.Neon)

	-- Ceiling softbox frame and a diffuser over the car (the key light).
	local sbY = 20.5
	local function softbox(size, cf)
		part(g, "SoftboxFrame", size + V3(0.5, 0.3, 0.5), cf*CF(0, 0.22, 0), C(30, 32, 36), MAT.Metal)
		return part(g, "Softbox", size, cf, C(244, 247, 255), MAT.Neon)
	end
	softbox(V3(30, 0.22, 2), CF(0, sbY, -12))
	softbox(V3(30, 0.22, 2), CF(0, sbY, 12))
	softbox(V3(2, 0.22, 22), CF(-15, sbY, 0))
	softbox(V3(2, 0.22, 22), CF(15, sbY, 0))
	for _, x in ipairs({-15, 15}) do
		for _, z in ipairs({-12, 12}) do
			part(g, "Rod", V3(0.1, 6.5, 0.1), CF(x, sbY + 3.4, z), C(46, 48, 52), MAT.Metal)
		end
	end
	local diffuser = part(g, "Diffuser", V3(18, 0.15, 11), CF(0, sbY + 1, 0), C(226, 232, 244), MAT.Neon)
	diffuser.Transparency = 0.3
	light("SurfaceLight", diffuser, {Face = Enum.NormalId.Bottom, Brightness = 1.1, Range = 30, Angle = 110, Color = C(242, 246, 255), Shadows = true})
	-- Downlights pooling on the floor around the turntable.
	for _, p in ipairs({V3(-17, 26.9, 14), V3(17, 26.9, 14), V3(-17, 26.9, -14), V3(17, 26.9, -14), V3(0, 26.9, 22)}) do
		local can = part(g, "Downlight", V3(1.4, 0.2, 1.4), CFrame.lookAt(p, p - V3(0, 1, 0)), C(240, 240, 235), MAT.Neon)
		light("SpotLight", can, {Face = Enum.NormalId.Front, Brightness = 2, Range = 32, Angle = 50, Color = C(255, 244, 232)})
	end

	-- Rim lights: ceiling spots behind and beside the turntable, aimed at the car's edges.
	for _, spec in ipairs({{V3(-20, 26.6, -24), 1.3}, {V3(21, 26.6, -22), 1.2}, {V3(-24, 26.6, 18), 0.7}}) do
		local pos = spec[1]
		local can = part(g, "RimSpot", V3(1.3, 1.3, 1.8), CFrame.lookAt(pos, V3(0, 2, 0)), C(26, 27, 31), MAT.Metal)
		light("SpotLight", can, {Face = Enum.NormalId.Front, Brightness = spec[2], Range = 48, Angle = 32, Color = C(236, 242, 255)})
	end

	g.WorldPivot = IDENTITY
	g:PivotTo(self.origin)
end

----------------------------------------------------------------------------------------
-- Garage cameras
----------------------------------------------------------------------------------------
-- Eyes are room-fixed (local to the showroom); the turntable turns the car to present the
-- requested side, while "Menu" keeps it spinning. `present` is the car's yaw relative to
-- facing the camera head-on (0 = nose to camera, PI = tail to camera, negative = the
-- driver's side turned toward the camera). screenX puts the car right of centre, so the
-- UI panels on the left never cover it.
local GARAGE_VIEWS = {
	Menu = {eye = V3(10, 6.6, 27.5), look = V3(0, 1.9, 0), screenX = 0.36, fov = 50},
	Exterior = {eye = V3(9.5, 5.4, 24), look = V3(0, 1.8, 0), screenX = 0.34, fov = 46, present = -0.72},
	-- (look 1.5 -> 2.4 on 2026-10-27: the car hovers JET_LIFT here, its jets down to the floor)
	Rockets = {eye = V3(9.5, 5.2, 24.5), look = V3(0, 2.4, 0), screenX = 0.3, fov = 46, present = PI + 0.75},
	-- (2026-10-24, user: "cabin view in garage is messed up its blocked": the old eye (5, 21, 15) sat
	-- on top of the key-light softbox frame (y 20.5, bars at z +-12), so the view was solid black;
	-- now under the softbox and inside its ring, about the same top-down angle)
	Interior = {eye = V3(4, 17.5, 9.5), look = V3(0, 2, 0.3), screenX = 0.3, fov = 46, present = 0.35},
	Performance = {eye = V3(7, 2.1, 20), look = V3(0, 1.8, 0), screenX = 0.32, fov = 40, present = -0.42},
	-- Wing tab: a raised rear three-quarter look down onto the deck where the wing mounts.
	Aero = {eye = V3(10, 9.8, 22.5), look = V3(0, 2.4, 0), screenX = 0.32, fov = 44, present = PI + 0.62},
	-- V5 2026-11-28 (reports/V5_design.md G3): the GLIDER tab, a step back and up, the glider open over the car (setGlider)
	-- G6 2026-11-28: the copy hanging under the glider over the turntable (HOLD below): framed whole, clear of the shop's
	-- panels (the left column and the options box; on phones also the tab row and the card row along the bottom). screenY
	-- lifts the subject that share of the half height. Its variants (viewFor): `phone` while the screen's short side is under
	-- 520 px (the UI's phone rule), `tv` on a console (the 10-foot UI is a step larger), `narrow` on a 4:3 screen (iPads);
	-- `ambient` = the room's Ambient while this view shows (eased; Showroom:_viewLight). Numbers: checks/g6_frame.luau
	Glider = {eye = V3(12, 12, 35), look = V3(0, 9.6, 0), screenX = 0.30, screenY = -0.12, fov = 54, present = -0.55,
		ambient = C(150, 152, 160),
		phone = {eye = V3(12, 12, 35), look = V3(0, 9.6, 0), screenX = 0.11, screenY = 0.056, fov = 63},
		tv = {eye = V3(14, 12, 40), look = V3(0, 9.6, 0), screenX = 0.37, screenY = -0.12, fov = 59},
		narrow = {eye = V3(14, 12, 40), look = V3(0, 9.6, 0), screenX = 0.345, screenY = -0.1, fov = 62}},
}
for _, spec in pairs(GARAGE_VIEWS) do
	if spec.present then
		local toCamera = spec.eye - spec.look
		spec.yaw = math.atan2(-toCamera.X, -toCamera.Z) + spec.present
	end
end
Showroom.Views = GARAGE_VIEWS

local function framedCamera(eye, subject, screenX, fov, screenY)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(16, 9)
	local aspect = vp.X/max(1, vp.Y)
	local halfW = math.tan(math.rad(fov)/2)*aspect
	local offset = subject - eye
	local flat = V3(offset.X, 0, offset.Z)
	if flat.Magnitude < 1e-3 then return CFrame.lookAt(eye, subject) end
	-- Shift the aim point left so the subject lands at screenX (right of centre).
	local right = flat.Unit:Cross(V3(0, 1, 0))
	local target = subject - right*(offset.Magnitude*screenX*halfW)
	if screenY and screenY ~= 0 then
		-- G6 2026-11-28 (the Glider view): and down, so the subject lands screenY of the half height above the middle
		target -= CFrame.lookAt(eye, target).UpVector*(offset.Magnitude*screenY*math.tan(math.rad(fov)/2))
	end
	return CFrame.lookAt(eye, target)
end

-- G6 2026-11-28: a view's framing for this screen: its `phone` variant on a phone (the UI's rule: the screen's short side under
-- 520 px), `tv` on a console, `narrow` on a screen under 1.5 : 1 (4:3 tablets); the view itself otherwise (and for every view
-- without variants: all but Glider)
local tenFoot = nil
local function viewFor(spec)
	if not (spec.phone or spec.tv or spec.narrow) then return spec end
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize
	if not vp or vp.X <= 10 or vp.Y <= 10 then return spec end
	if spec.phone and math.min(vp.X, vp.Y) < 520 then return spec.phone end
	if tenFoot == nil then
		local ok, ten = pcall(function() return game:GetService("GuiService"):IsTenFootInterface() end)
		tenFoot = ok and ten == true
	end
	if spec.tv and tenFoot then return spec.tv end
	if spec.narrow and vp.X/vp.Y < 1.5 then return spec.narrow end
	return spec
end

-- Camera for a garage view at time t (seconds, drives a slow drift). Also selects the
-- view the turntable presents and whether the thrusters burn ("Rockets").
function Showroom:garageCamera(view, t)
	view = GARAGE_VIEWS[view] and view or "Menu"
	if view ~= self.view then
		self.view = view
		self:_vis("setInteriorView", self.carModel, view == "Interior")
		if view ~= "Rockets" then self:_vis("setFlight", self.carModel, false, 0) end
	end
	local spec = GARAGE_VIEWS[view]
	spec = viewFor(spec) -- G6 2026-11-28 (the Glider view's phone / console / 4:3 framings; every other view is itself)
	t = t or 0
	local arm = spec.eye - spec.look
	local drift = ANG(0, 0.075*sin(t*0.21), 0)
	local eye = spec.look + drift*arm + V3(0, 0.25*sin(t*0.17), 0)
	local o = self.origin
	return framedCamera(o*eye, o*spec.look, spec.screenX, spec.fov, spec.screenY), spec.fov
end

----------------------------------------------------------------------------------------
-- Lifecycle
----------------------------------------------------------------------------------------
function Showroom.new(visuals, config, opts)
	opts = opts or {}
	local self = setmetatable({}, Showroom)
	self.visuals = visuals
	self.config = config or {}
	self.visWarned = {}
	self.origin = opts.origin or Showroom.ORIGIN
	self.view = "Menu"
	self.time = 0
	self.tableAngle = 0.6
	self.tableVel = 0.16
	self.shown = false
	self.look = {Paint = "Silver", BoostColor = "Ice", Interior = "Ivory", Wing = "None"}
	self:_build()
	self.carModel = visuals.createRoadster(self.set, self.look, self.config)
	self.carModel.Parent = self.set
	self:_vis("setFlight", self.carModel, false, 0)
	-- licence plate: the local player's name (Visuals.setPlate)
	local lp = game:GetService("Players").LocalPlayer
	if lp then self:_vis("setPlate", self.carModel, lp.Name) end
	self:_poseTable()
	return self
end

function Showroom:car()
	return self.carModel
end

function Showroom:isShown()
	return self.shown
end

function Showroom:applyLook(equipped)
	if type(equipped) ~= "table" then return end
	local look = {}
	for key, value in pairs(equipped) do look[key] = value end
	local otherCar = (look.Body or "Roadster") ~= (self.look.Body or "Roadster")
	self.look = look
	if otherCar then self:_rebuildCar() end
	self:_vis("applyCustomization", self.carModel, look, self.config)
end

-- Another car on the turntable (2026-11-06: the Roadster or the Roadster V2, the look's Body): built by its own module (Visuals picks it) and kept,
-- so switching back and forth is instant (2026-11-07, user: "clicking on the roadster v2 in shop sometimes is delayed and glitched": it was built
-- again at every switch). One build at a time; a look that changed while it built is shown when it is done. MenuController reads the car through
-- :car() each time, so it follows.
function Showroom:_rebuildCar()
	self.cars = self.cars or {}
	if self.carModel then self.cars[self.carBody or "Roadster"] = self.carModel end
	local want = self.look.Body or "Roadster"
	if not self.cars[want] then
		if self.carBuilding then return end
		self.carBuilding = want
		local ok, made = pcall(self.visuals.createRoadster, nil, self.look, self.config)
		self.carBuilding = nil
		if not ok or not made then
			warn("[Showroom] car:", made)
			return
		end
		local lp = game:GetService("Players").LocalPlayer
		if lp then self:_vis("setPlate", made, lp.Name) end
		self.cars[want] = made
		want = self.look.Body or "Roadster"
		if not self.cars[want] then return self:_rebuildCar() end
	end
	local car = self.cars[want]
	if car == self.carModel then return end
	if self.carModel then self.carModel.Parent = nil end
	car.Parent = if self.carHidden then nil else self.set -- (G6 2026-11-28: out of the set while the Glider view's copy shows)
	self.carModel, self.carBody = car, want
	self:_vis("setFlight", car, false, 0)
	self:_vis("setDoors", car, nil, nil)
	self:_vis("setInteriorView", car, self.view == "Interior")
	self:_vis("applyCustomization", car, self.look, self.config)
	self:_poseTable()
end

function Showroom:_poseTable()
	local cf = self.origin*ANG(0, self.tableAngle, 0)
	self.turntable.CFrame = cf
	self:_place(self.carModel, cf*CF(0, self.jetLift or 0, 0))
	if self.glider then
		-- V5 2026-11-28: one PivotTo a frame, the glider turning with the car
		self.glider:PivotTo(cf*self.gliderAt)
	end
end

-- V5 2026-11-28: the GLIDER tab's glider: ONE static model (its parts anchored, no collision, no shadow) built on the pick and
-- destroyed on the next; nil (or an id it can't build) = none. Nothing per frame but the turntable's PivotTo.
-- G6 2026-11-28: the model is Shared/GliderHold's (the glider with the player's copy hanging under it, posed once), standing on
-- the turntable in the car's place (the car out of the set while it shows): its lowest point HOLD.clear over the deck, its
-- highest at most HOLD.ceil (under the softbox frames at 20.5: a taller one is scaled down, never over HOLD.scale); with no
-- copy the glider hangs where a standard body's glider would (HOLD.feet = a body's hanging depth under its root).
local HOLD = {clear = 1.4, ceil = 19.6, scale = 1, feet = 3}
Showroom.Hold = HOLD
function Showroom:_showCar(on)
	self.carHidden = not on
	local car = self.carModel
	if car then
		local want = if on then self.set else nil
		if car.Parent ~= want then car.Parent = want end
	end
end

function Showroom:_dropGlider()
	if self.glider then
		self.glider:Destroy()
		self.glider = nil
	end
	self.gliderHeld = nil
end

function Showroom:setGlider(id)
	if type(id) ~= "string" or id == "" then id = nil end
	if id == self.gliderId and (id == nil or self.glider ~= nil) then return end
	self:_dropGlider()
	self.gliderId = id
	if not id then
		self:_showCar(true)
		return
	end
	local ok, m, info = pcall(function()
		local mod = script.Parent:FindFirstChild("GliderHold")
		if not mod then return nil end
		local GH = require(mod)
		-- (seated, the copy is fetched once in the background: when it lands and this glider still shows alone, again)
		local body = GH.avatar(function()
			if self.gliderId == id and self.glider ~= nil and not self.gliderHeld then
				self.gliderId = nil
				self:setGlider(id)
			end
		end)
		local g, gi = GH.pose(id, body)
		if typeof(g) ~= "Instance" or not g:IsA("Model") then return nil end
		local lo = if gi.holder then gi.minY else math.min(gi.minY, -HOLD.feet)
		local k = math.min(HOLD.scale, (HOLD.ceil - HOLD.clear)/max(1, gi.maxY - lo))
		if k < 0.999 then pcall(function() g:ScaleTo(k) end) end
		self.gliderAt = CF(0, HOLD.clear - lo*k, 0)
		self.gliderScale = k
		g.Name = "ShowroomGlider"
		g.Parent = self.set
		return g, gi
	end)
	if ok and m then
		self.glider = m
		self.gliderHeld = info and info.holder == true
		self:_showCar(false)
		self:_poseTable()
	else
		self:_showCar(true)
		if not ok and not self.visWarned.glider then
			self.visWarned.glider = true
			warn("[Showroom] glider:", m)
		end
	end
end

-- JETS view with the world's jets (2026-10-27, user: "if you update anything make sure you update
-- shop and garage too"): MenuController draws the car's FLY jets with ExhaustFxController (the
-- same vapour as in the world), so "Rockets" no longer lights Visuals' own jet look; the car hovers
-- JET_LIFT over the turntable (eased) so the jets show, like the shop's showcase (ItemVisual LIFT).
local JET_LIFT, JET_LIFT_RATE = 2.6, 5
function Showroom:setExternalJets(on)
	self.externalJets = on == true
	if self.externalJets then self:_vis("setFlight", self.carModel, false, 0) end
end

function Showroom:show()
	if self.shown then return end
	self.shown = true
	self.set.Parent = workspace
	self:_applyLighting()
	self:_poseTable()
end

-- Engine sound on the turntable car (2026-10-24, user: "play engine sounds in garage"; every engine,
-- Config.engineSoundInShop): ONE rev from the stage each time an engine card is clicked (revEngine,
-- from MenuController on Garage's
-- "engineRev"; 2026-10-31, user: "Play the sound just once when clicking on card"), in the garage views
-- (never on the title menu); Shared/ShowcaseEngine, the same samples as in the world. Until then the
-- picked engine's idle looped (setEngineSound) with a rev on each change.
local ShowcaseEngine = nil
function Showroom:revEngine(engine)
	if not self.shown or self.view == "Menu" then
		return
	end
	if not self.engineAudio then
		ShowcaseEngine = ShowcaseEngine or require(script.Parent:WaitForChild("ShowcaseEngine"))
		self.engineAudio = ShowcaseEngine.new(self.turntable, "Garage", function(s)
			s.RollOffMinDistance = 30
			s.RollOffMaxDistance = 200
		end)
	end
	self.engineAudio:rev(engine)
end

function Showroom:_engineSound(dt)
	if self.engineAudio then
		if self.shown then
			self.engineAudio:step(dt)
		else
			self.engineAudio:stop()
		end
	end
end

function Showroom:hide()
	if not self.shown then return end
	self.shown = false
	self:_engineSound(0) -- (not shown) stops a rev
	self:_wingLoop(0) -- (not shown) lets the wing loop go
	self:_vis("setFlight", self.carModel, false, 0)
	self:_restoreLighting()
	self.ambNow = nil -- G6 2026-11-28 (the next show starts from the garage's own Ambient)
	self.set.Parent = nil
end

-- G6 2026-11-28: a view's own room Ambient (GARAGE_VIEWS[view].ambient: the Glider view's, so the glider's undersides and the
-- copy read in their own colours), eased in and back out at AMB_RATE; the garage's Ambient everywhere else. Nothing is
-- written while no view has asked for one (every other view's frame as before); the snapshot of show() restores the map's.
local AMB_RATE = 5
function Showroom:_viewLight(dt)
	local base = GARAGE_LIGHTING.lighting.Ambient
	local spec = GARAGE_VIEWS[self.view]
	local want = (spec and spec.ambient) or base
	local cur = self.ambNow
	if cur == nil then
		if want == base then return end
		cur = base
	end
	local nxt = cur:Lerp(want, 1 - math.exp(-dt*AMB_RATE))
	if math.abs(nxt.R - want.R) + math.abs(nxt.G - want.G) + math.abs(nxt.B - want.B) < 0.006 then nxt = want end
	pcall(function()
		Lighting.Ambient = nxt
		Lighting.OutdoorAmbient = nxt
	end)
	self.ambNow = if nxt == base then nil else nxt
end

-- Door loop (economy agent, 2026-10-24; user: "gull wing show what hte gull wing animation looks
-- like in the display looped"): while the Gull-Wing item is previewed the doors open, hold ~1 s,
-- close and pause, over and over, through Visuals.setDoors + Visuals.animate (the car's own door
-- code, 0.6 s open / 0.5 s close). setDoorLoop(nil) lets them close, then hands them back to
-- Visuals. The door whoosh / thud play every cycle (muted until 2026-10-24, user: "make the fly
-- doors have a sound too when they open and close"); _muteDoors stays for anything that wants quiet.
local DOOR_PERIOD, DOOR_OPEN_AT, DOOR_CLOSE_AT = 2.9, 0.8, 2.4
function Showroom:_muteDoors(on)
	if not self.carModel then return end
	if on and not self.doorMute then
		local g = Instance.new("SoundGroup")
		g.Name = "ShowroomDoorMute"
		g.Volume = 0
		g.Parent = game:GetService("SoundService")
		self.doorMute = g
	end
	self.doorSoundGroups = self.doorSoundGroups or {}
	for _, s in ipairs(self.carModel:GetDescendants()) do
		if s:IsA("Sound") and (s.Name == "DoorOpen" or s.Name == "DoorClose") then
			if on then
				if self.doorSoundGroups[s] == nil then
					self.doorSoundGroups[s] = s.SoundGroup or false
				end
				s.SoundGroup = self.doorMute
			elseif self.doorSoundGroups[s] ~= nil then
				s.SoundGroup = self.doorSoundGroups[s] or nil
				self.doorSoundGroups[s] = nil
			end
		end
	end
end

function Showroom:setDoorLoop(style)
	if style == self.doorLoop then return end
	if style then
		self.doorLoop, self.doorLoopT, self.doorRelease = style, 0, nil
		if self.view ~= "Rockets" then self:_vis("setFlight", self.carModel, false, 0) end -- flying doors stay shut
	elseif self.doorLoop then
		self.doorLoop = nil
		self.doorRelease = 1 -- s for the doors to close before Visuals gets them back
	end
end

-- Wing loop (2026-10-24, user: "make the display pop out and pop in though", then "wing should
-- only go up and down if selected in the menu. not if equipped"): while a Wing item is PICKED in
-- the garage menu (setWingLoop(true), from MenuController's preview) the turntable wing stands
-- out ~1 s, folds in, pauses and comes back out, over and over, through Visuals.poseWingAt (the
-- wing's own pose curve; silent). Starts on the out-hold, so a fresh pick never pops. A merely
-- equipped wing just stands out. Unpicked mid-cycle, the cycle finishes (back out), then the loop
-- lets go; no wing any more = Visuals snaps it to the normal pose.
local WING_HOLD, WING_STOW, WING_PAUSE, WING_DEPLOY = 1.0, 0.9, 0.8, 1.0
local WING_PERIOD = WING_HOLD + WING_STOW + WING_PAUSE + WING_DEPLOY
function Showroom:setWingLoop(on)
	self.wingLoopOn = on == true
end
function Showroom:_wingLoop(dt)
	local car = self.carModel
	local want = self.wingLoopOn or (self.wingLooping and (self.wingLoopT or 0) >= WING_HOLD - 1e-3)
	if car and self.shown and want and self:_vis("wingOn", car) then
		local u = ((self.wingLoopT or 0) + dt) % WING_PERIOD
		self.wingLoopT = u
		local p, settling = 0, false
		if u < WING_HOLD then
			p = 1
		elseif u < WING_HOLD + WING_STOW then
			p = 1 - (u - WING_HOLD)/WING_STOW
		elseif u >= WING_HOLD + WING_STOW + WING_PAUSE then
			p, settling = (u - WING_HOLD - WING_STOW - WING_PAUSE)/WING_DEPLOY, true
		end
		self:_vis("poseWingAt", car, p, settling)
		self.wingLooping = true
	elseif self.wingLooping then
		self.wingLooping, self.wingLoopT = nil, nil
		self:_vis("poseWingAt", car, nil)
	end
end

-- Turntable motion (spin on "Menu", swing to present the view's side otherwise), the
-- thrusters for "Rockets", and the slow light wave on the feature wall.
function Showroom:update(dt)
	dt = clamp(dt or 0, 0, 0.1)
	self.time += dt
	self:_engineSound(dt)
	local spec = GARAGE_VIEWS[self.view] or GARAGE_VIEWS.Menu
	if spec.yaw == nil then
		self.tableVel = lerp(self.tableVel, 0.16, 1 - math.exp(-dt*1.4))
		self.tableAngle += self.tableVel*dt
	else
		local target = spec.yaw + TAU*floor((self.tableAngle - spec.yaw)/TAU + 0.5)
		self.tableAngle, self.tableVel = spring(self.tableAngle, self.tableVel, target, 2.3, dt)
	end
	if self.tableAngle > 1000 then self.tableAngle -= TAU*floor(self.tableAngle/TAU) end
	local lift = if self.view == "Rockets" and self.externalJets then JET_LIFT else 0
	self.jetLift = lerp(self.jetLift or 0, lift, 1 - math.exp(-dt*JET_LIFT_RATE))
	if math.abs(self.jetLift - lift) < 1e-3 then self.jetLift = lift end
	if not self.shown then return end
	self:_poseTable()
	self:_viewLight(dt) -- G6 2026-11-28
	local doors, doorStyle = nil, nil
	if self.doorLoop then
		self.doorLoopT = (self.doorLoopT or 0) + dt
		local u = self.doorLoopT % DOOR_PERIOD
		doors = (u >= DOOR_OPEN_AT and u < DOOR_CLOSE_AT) and "Both" or "Closed"
		doorStyle = self.doorLoop
		self.doorLoopStyle = doorStyle
	elseif self.doorRelease then
		self.doorRelease -= dt
		doors, doorStyle = "Closed", self.doorLoopStyle
		if self.doorRelease <= 0 then
			self.doorRelease = nil
			self:_vis("setDoors", self.carModel, nil, nil)
			self:_muteDoors(false)
			doors = nil
		end
	end
	if doors then
		self:_vis("setDoors", self.carModel, doors, doorStyle)
	end
	if self.view == "Rockets" and not self.externalJets then
		self:_vis("setFlight", self.carModel, true, 0)
		self:_vis("animate", self.carModel, dt, {speed = 0, steer = 0, thrust = 0.85, time = self.time, height = 0, doors = doors, doorStyle = doorStyle})
	elseif doors then
		self:_vis("animate", self.carModel, dt, {speed = 0, steer = 0, thrust = 0, time = self.time, height = 0, doors = doors, doorStyle = doorStyle})
	end
	self:_wingLoop(dt)
	self:_vis("driftGalaxy", self.carModel) -- galaxy paints drift on the turntable too (model agent)
	for i, strip in ipairs(self.finLights) do
		strip.Transparency = 0.12 + 0.18*(0.5 + 0.5*sin(self.time*0.7 - i*0.55))
	end
end

function Showroom:destroy()
	self:hide()
	if self.glider then self.glider:Destroy() end -- V5 2026-11-28
	self.glider, self.gliderId = nil, nil
	if self.carModel and self.carModel.Parent == nil then self.carModel:Destroy() end -- G6 2026-11-28 (out of the set for a glider)
	for _, c in self.cars or {} do c:Destroy() end -- (the kept cars not on the turntable)
	if self.set then self.set:Destroy() end
	self.set, self.carModel = nil, nil
end

return Showroom
