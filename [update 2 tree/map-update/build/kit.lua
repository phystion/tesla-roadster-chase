-- map-update/build/kit.lua: pieces shared by the map update's builders (the look is the old map's own: build/map/lib.lua
-- and roads.lua / streetfurniture.lua).
--   local K = G.load("build/kit.lua", G, L)        -- L = G.lib()
-- Folders: new roads and everything standing on them live under Map.Roads.Expansion (so the police see them as road,
-- PoliceService standAt, and the car never wall-rides them: WallFaces NEVER_CLIMB "Roads"); the land's props under
-- Map.Expansion. K.own(parent, name) gives a builder its own folder, emptied (the builder's rebuild = run it again).
local G, L = ...
local CollectionService = game:GetService("CollectionService")
local MAT = Enum.Material
local V3 = Vector3.new
local UP = Vector3.yAxis

local K = {}
K.TOP = 0.4 -- a road's surface over its node level (RoadNetwork.ROAD_TOP)
K.THICK = 2
K.ROAD = { Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(82, 82, 84) }
K.DIRT = { Material = MAT.Ground, Color = L.C.Dirt }
K.BARRIER = { Material = MAT.Concrete, MaterialVariant = "DP Barrier", Color = Color3.fromRGB(181, 181, 185) }
K.CONCRETE = { Material = MAT.Concrete, MaterialVariant = L.MV.OldConcrete, Color = L.C.Concrete }
K.TUNNEL = { Material = MAT.Concrete, MaterialVariant = "DP Tunnel", Color = Color3.fromRGB(150, 148, 144) }
K.WALL = { Material = MAT.Concrete, MaterialVariant = "DP Wall", Color = Color3.fromRGB(150, 148, 144) }
K.SIDEWALK = { Material = MAT.Cobblestone, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk }
K.SHEET = { Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = L.C.Metal } -- corrugated roofs, canopies
-- (2026-11-14, the user on the copy: the wall textures "are not what they need to be"; a materials pass re-skins old
-- and new together by MaterialVariant afterwards. So every wall-like surface built here carries one of the place's
-- named variants (the tables above), never a bare base material; road decks keep DP Road Wet as the old roads.)
K.PANEL = Color3.fromRGB(150, 138, 118) -- the Ring's corrugated sound wall
K.SIGN_GREEN = Color3.fromRGB(0, 104, 66)
K.SIGN_BLUE = Color3.fromRGB(18, 72, 150)
K.WHITE = Color3.fromRGB(246, 246, 242)
K.SIGN_BACK = Color3.fromRGB(150, 154, 158)

function K.with(base: { [string]: any }, more: { [string]: any }): { [string]: any }
	local t = table.clone(base)
	for k, v in more do
		t[k] = v
	end
	return t
end

local map = L.map()
function K.rootRoads(): Folder
	return L.folder(map.Roads, "Expansion")
end
function K.rootLand(): Folder
	return L.folder(map, "Expansion")
end
function K.own(parent: Instance, name: string): Folder
	return L.folder(parent, name, true) :: Folder
end

-- the terrain's height at (x, z); nil where there is none
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { workspace.Terrain }
terrainParams.IgnoreWater = true
function K.groundY(x: number, z: number, from: number?): number?
	local r = workspace:Raycast(V3(x, from or 700, z), V3(0, -((from or 700) + 100), 0), terrainParams)
	return if r then r.Position.Y else nil
end

-- Day / night: lights and lamp lenses switch with the clock (DayNightController reads these, as finish.lua sets them)
local LAMP_DAY = Color3.fromRGB(190, 190, 184)
function K.nightLight(light: Light)
	CollectionService:AddTag(light, "NightLight")
end
function K.nightLens(p: BasePart)
	CollectionService:AddTag(p, "NightLight")
	p:SetAttribute("NightMaterial", p.Material.Name)
	p:SetAttribute("NightColor", p.Color)
	p:SetAttribute("NightTransparency", p.Transparency)
	p:SetAttribute("DayColor", LAMP_DAY)
	p:SetAttribute("DayMaterial", "SmoothPlastic")
end

-- A street lamp in 3 parts: Pole, Head (the arm and the lamp head in one slim box), Glow (the lens) with an unshadowed
-- SpotLight. gnd = the foot, inward = toward the road. o: height (30), arm (12), brightness (9.41), name, sink (1).
-- Named Pole / Head / Glow so breakables.lua tags it Kind "Lamp" like every other lamp.
function K.lamp(parent: Instance, gnd: Vector3, inward: Vector3, o: { [string]: any }?): Model
	local opt = o or {}
	local h, arm = opt.height or 30, opt.arm or 12
	local sink = opt.sink or 1
	local m = Instance.new("Model")
	m.Name = opt.name or "HighwayLamp"
	local dir = V3(inward.X, 0, inward.Z).Unit
	L.part({ Name = "Pole", Shape = Enum.PartType.Cylinder, Size = V3(h + sink, 0.9, 0.9),
		CFrame = CFrame.new(gnd + V3(0, (h - sink) / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Metal, Color = L.C.DarkMetal, CastShadow = false, Parent = m })
	local top = gnd + V3(0, h, 0)
	local tip = top + dir * (arm + 1.2)
	local cf = CFrame.lookAt((top + tip) / 2, tip)
	L.deco({ Name = "Head", Size = V3(1.5, 0.55, arm + 1.6), CFrame = cf, Material = MAT.Metal, Color = L.C.DarkMetal, Parent = m })
	local glow = L.deco({ Name = "Glow", Size = V3(1.3, 0.2, 3), CFrame = cf * CFrame.new(0, -0.38, -(arm + 1.6) / 2 + 1.6),
		Material = MAT.SmoothPlastic, Color = L.C.Lamp:Lerp(Color3.new(1, 1, 1), 0.35), Parent = m })
	local sp = Instance.new("SpotLight")
	sp.Face = Enum.NormalId.Bottom
	sp.Angle = 120
	sp.Range = 60
	sp.Brightness = opt.brightness or 9.41
	sp.Color = L.C.Lamp
	sp.Shadows = false
	sp.Parent = glow
	K.nightLight(sp)
	K.nightLens(glow)
	m.Parent = parent
	return m
end

-- Signs (the old map's look: streetfurniture.lua): a SurfaceGui on a panel's face
function K.signGui(part: BasePart, face: Enum.NormalId, pps: number?, maxDist: number?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = "SignFace"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps or 24
	g.LightInfluence = 0.4
	g.Brightness = 1
	g.MaxDistance = maxDist or 900
	g.ResetOnSpawn = false
	g.Parent = part
	return g
end
function K.frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end
function K.label(parent: Instance, text: string, pos: UDim2, size: UDim2, color: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBold
	t.Text = text
	t.TextScaled = true
	t.TextColor3 = color or K.WHITE
	t.Position = pos
	t.Size = size
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Parent = parent
	return t
end
-- a white arrow: angle 0 = straight up, 45 = up-right, -45 = up-left, 180 = down
function K.arrow(parent: Instance, pos: UDim2, size: UDim2, angle: number)
	local box = K.frame(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, BackgroundTransparency = 1, Rotation = angle, ZIndex = 3 })
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = box
	K.frame(box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.16, 0.84), BackgroundColor3 = K.WHITE, ZIndex = 3 })
	K.frame(box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.34, 0.27), Size = UDim2.fromScale(0.16, 0.5), Rotation = 45, BackgroundColor3 = K.WHITE, ZIndex = 3 })
	K.frame(box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.66, 0.27), Size = UDim2.fromScale(0.16, 0.5), Rotation = -45, BackgroundColor3 = K.WHITE, ZIndex = 3 })
end
-- A sign panel: centre pc, facing `face` (the side read from), w x h studs. rows = { { text, arrowAngle?, small? } }.
function K.signPanel(parent: Instance, pc: Vector3, face: Vector3, w: number, h: number, rows: { { any } }, color: Color3?): BasePart
	local panel = L.deco({ Name = "Panel", Size = V3(w, h, 0.25), CFrame = CFrame.lookAt(pc, pc + face), Material = MAT.SmoothPlastic, Color = K.SIGN_BACK, Parent = parent })
	local g = K.signGui(panel, Enum.NormalId.Front)
	local bg = K.frame(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color or K.SIGN_GREEN })
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 10)
	cr.Parent = bg
	local edge = K.frame(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -12, 1, -12), BackgroundTransparency = 1 })
	local st = Instance.new("UIStroke")
	st.Color = K.WHITE
	st.Thickness = 4
	st.Parent = edge
	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(0, 8)
	c2.Parent = edge
	local n = #rows
	for i, row in rows do
		local y = (i - 0.5) / n
		local hasArrow = row[2] ~= nil
		local tx = if hasArrow then 0.42 else 0.5
		local tw = if hasArrow then 0.72 else 0.9
		if row[3] then
			K.label(g, row[1], UDim2.fromScale(tx, y - 0.14 / n), UDim2.fromScale(tw, 0.52 / n))
			K.label(g, row[3], UDim2.fromScale(tx, y + 0.28 / n), UDim2.fromScale(tw * 0.9, 0.26 / n))
		else
			K.label(g, row[1], UDim2.fromScale(tx, y), UDim2.fromScale(tw, 0.62 / n))
		end
		if hasArrow then
			K.arrow(g, UDim2.fromScale(0.88, y), UDim2.fromScale(0.16, 0.74 / n), row[2])
		end
	end
	return panel
end

-- a breakable roadside unit with its own measures (breakables.lua keeps OwnBreakable tags as they are)
function K.breakable(m: Model, kind: string, base: Vector3, facing: Vector3, radius: number, coreTop: number, height: number)
	m.WorldPivot = CFrame.lookAt(base, base + V3(facing.X, 0, facing.Z).Unit)
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Base", base)
	m:SetAttribute("HitRadius", radius)
	m:SetAttribute("CoreTop", math.floor(coreTop * 10 + 0.5) / 10)
	m:SetAttribute("Height", math.floor(height * 10 + 0.5) / 10)
	m:SetAttribute("OwnBreakable", true)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "Breakable")
end

function K.count(inst: Instance): (number, number, number, number)
	local parts, lights, guis, inst_n = 0, 0, 0, 0
	for _, d in inst:GetDescendants() do
		inst_n += 1
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("Light") then
			lights += 1
		elseif d:IsA("SurfaceGui") then
			guis += 1
		end
	end
	return parts, lights, guis, inst_n
end

K.UP = UP
return K
