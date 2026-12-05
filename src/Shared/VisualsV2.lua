-- VisualsV2: the Roadster V2's look (2026-11-06, user: "add the car in upgrades as a crate item in live game. Should be named Roadster V2"). The new body made in the
-- car model local copy ([UPDATE TREES\car), taken whole from there: its own mesh rows, rear meshes, the wing as the deck's rear, the Blender wheels. The Roadster's
-- own Visuals builds every other car and forwards to this module whatever concerns a car built here (Visuals.owns); createRoadster picks by equipped.Body.
-- Visuals: hero Roadster, traffic, police and roadblock models. Presentation only;
-- motion, rewards and collision belong to Simulation / World.
-- Conventions: cars face -Z, wheels rest on y = 0, centred on x = 0 / z = 0.
-- Every model has an invisible anchored PrimaryPart "ChassisRoot". Every other part is
-- unanchored, Massless, non-colliding and joined to the root (wheel pieces to their hub)
-- with a Weld whose C0 is the built layout. Move models with Visuals.place.
--
-- Hero body: the faceted procedural Roadster, refined 2026-10-20 toward the user's reference
-- sheet (assets/reference/car-reference-sheet.webp). RoadsterGeometry lofts the shell into
-- triangle groups, one MeshPart per group: from the uploaded mesh assets (BODY_MESHES), else an
-- EditableMesh, else exact WedgePart triangles (or ReplicatedStorage.RoadsterEscape has
-- ForcePartsBody = true):
-- satin paint (SmoothPlastic, the Paint colour), dark-Metal trim, tinted glass. Parts add the
-- self-lit lamps (no Neon anywhere: nose LED bar, full-width red tail bar in a black band,
-- reverse lens), the tail panel / diffuser with four outlets (exhaust + boost anchors), black
-- six-bar wheels from Blender (WHEEL_MESHES; no side mirrors since 2026-10-24), jets, the retracting flat rear wing (WING)
-- and the cockpit (yoke, centre screen, the rear-view mirror, the headliner seen from inside).

local Visuals = {}

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Geometry = require(script.Parent:WaitForChild("RoadsterGeometryV2")) -- (Roadster V2: its own body; the Roadster everyone has is Visuals + RoadsterGeometry)
local TrafficAtlases = require(script.Parent:WaitForChild("TrafficAtlases"))
local TrafficCars = require(script.Parent:WaitForChild("TrafficCars"))
local G = Geometry.P

local V3, CF = Vector3.new, CFrame.new
local rad, cos, sin = math.rad, math.cos, math.sin
local SMOOTH, METAL, NEON = Enum.Material.SmoothPlastic, Enum.Material.Metal, Enum.Material.Neon
local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
-- Realistic materials (user: "make car materials more realistic"): built-in PBR materials
-- where Roblox has them, falling back to SmoothPlastic on engines without them.
local function material(name, fallback)
	local ok, m = pcall(function() return (Enum.Material :: any)[name] end)
	return if ok and m then m else fallback
end
-- Dark suede/alcantara is matte SmoothPlastic: the built-in Fabric shows bright speckle on
-- dark colours (checked in Studio).
local SUEDE = SMOOTH
local LEATHER = material("Leather", SMOOTH)
local RUBBER = material("Rubber", SMOOTH)
local GLASS = Enum.Material.Glass
-- Optional MaterialVariants in MaterialService (fall back to the base material when absent).
-- RE_Paint (2026-10-21 materials pass, build/tools/car_materials.lua): clear-coated paint, a
-- SmoothPlastic variant with only a polished roughness map (tight highlight, soft roll-off).
local VARIANT = { Carbon = "RE_Carbon", Chrome = "RE_Chrome", Paint = "RE_Paint" }
local WHITE = Color3.new(1, 1, 1)

local COLORS = {
	Paint = Color3.fromRGB(185, 191, 202),
	Trim = Color3.fromRGB(17, 17, 17),
	Glass = Color3.fromRGB(9, 10, 12),
	Liner = Color3.fromRGB(12, 12, 13),
	Cabin = Color3.fromRGB(28, 29, 32),
	Ivory = Color3.fromRGB(225, 220, 206),
	Boost = Color3.fromRGB(112, 223, 255),
	Tyre = Color3.fromRGB(22, 22, 24),
	RimEdge = Color3.fromRGB(38, 40, 44),
	RimFace = Color3.fromRGB(206, 210, 216),
	Spoke = Color3.fromRGB(22, 23, 26),
	Nozzle = Color3.fromRGB(38, 40, 44),
	PortBezel = Color3.fromRGB(182, 188, 196),
	Port = Color3.fromRGB(5, 5, 6),
	Splitter = Color3.fromRGB(26, 27, 30),
	GapShade = Color3.fromRGB(24, 25, 28),
	Strut = Color3.fromRGB(20, 21, 24),
	Vapor = Color3.fromRGB(232, 236, 240),
	VaporEnd = Color3.fromRGB(244, 245, 247),
	HeadLight = Color3.fromRGB(248, 248, 248),
	TailLight = Color3.fromRGB(255, 34, 44),
	Ambient = Color3.fromRGB(214, 34, 40),
	Suit = Color3.fromRGB(236, 237, 240),
	Glove = Color3.fromRGB(40, 42, 47),
	Visor = Color3.fromRGB(10, 11, 13),
	Screen = Color3.fromRGB(20, 26, 34),
	Cyan = Color3.fromRGB(95, 227, 255),
	Wheel = Color3.fromRGB(22, 22, 24),
}
-- GLASS_T 0 (twelfth round, 2026-11-06; 0.02 until then): the user's picture from the chase camera, "when driving the top glass isnt even fixed either ... see this gap",
-- showed two short light lines across the rear glass, and the roof-line picture of the tenth round the same: the white seats' tops seen through 2 % of see-through,
-- which is a lot against near-black glass in linear light. Solid from outside now; first person and the interior view still clear it (GLASS_T_INTERIOR).
local GLASS_T, GLASS_T_INTERIOR = 0, 0.75
local syncGlassShut -- (set beside applyGlassView)
-- The camera inside the cabin (car frame box): the glass shows its inner faces too
-- (applyGlassView; user 2026-10-21: "when driving first person the glass looks like cut and messed
-- up since its not smooth").
local CABIN_BOX = { x = 2.7, y0 = 0.9, y1 = 4.2, z0 = -3.7, z1 = 4.2 }
local STEER_MAX = 0.3
-- the yoke's turn at full lock and how sharply it follows the steering (DriverPose.YOKE / Arms: the
-- first-person driver's hands ride its grips)
local DriverPose = require(script.Parent:WaitForChild("DriverPose"))

-- Galaxy paints (2026-10-21, user: "instead of purple and pink make it galaxy moving skins"):
-- Config.Cosmetics.Paint rows with galaxy = "Violet" | "Rose" (ids Purple / Pink). The painted body
-- panels (the Paint-style body MeshParts) carry a seamless nebula tile, Texture objects on all six
-- faces (projected onto the curved panels), over the row's dark base colour; Visuals.animate drifts
-- the tiles every frame (user: "needs to be more smooth") for cars near the camera and on screen.
-- The WedgePart fallback body only wears the base colour.
local GALAXY = {
	-- the uploaded tiles (NC_TRL_Galaxy_<key>, North & Co. Games); "" = not uploaded yet (the car
	-- wears the paint row's base colour until then). Aurora = the ROADSTER AURORA game pass paint
	-- (2026-10-23, economy pass; user-approved): continuous teal / green / violet aurora curtains
	-- over midnight black, made by build/tools/aurora_tile.py (assets/paint/galaxy_aurora_tile.png).
	textures = { Violet = "rbxassetid://134695825351530", Rose = "rbxassetid://88085176504080", Aurora = "rbxassetid://133284443316870", AdminBlue = "rbxassetid://122513399485569", CareerGold = "rbxassetid://94800121645530" }, -- (AdminBlue, CareerGold: as the Roadster's Visuals, 11-06; CareerGold NC_TRL_Galaxy_CareerGold_B since 11-07, its stars Shared/PaintStars; AdminBlue NC_TRL_Galaxy_AdminHex since 11-07)
	-- the tiles' downloads: early (preloadGalaxy) and, after a failed one, again under a fresh id (Shared/GalaxyTiles; 2026-11-07, user:
	-- "career gold didnt load initially")
	tiles = (function()
		local m = script.Parent:WaitForChild("GalaxyTiles", 5)
		local ok, mod = pcall(function()
			return if m then require(m) else nil
		end)
		return if ok and type(mod) == "table" then mod else nil
	end)(),
	tile = 9, -- studs per tile (= StudsPerTileU / V, so the offsets wrap on a seamless tile edge)
	drift = Vector2.new(0.55, 0.22), -- studs per second
	range = 260, -- studs from the camera; farther (or off screen) the tiles hold still
	-- an event's own cosmetics (2026-11-13, Shared/EventCosmetics: the MONEY RUN's Admin Gold paint and Admin Wing; as the Roadster's
	-- Visuals): its image ids live there, in one place, and so does its fixed wing's build (WING.fixed). (A field: 200 locals.)
	event = (function()
		local m = script.Parent:WaitForChild("EventCosmetics", 5)
		local ok, mod = pcall(function()
			return if m then require(m) else nil
		end)
		return if ok and type(mod) == "table" then mod else nil
	end)(),
}
-- The event paints' tiles (every paint in EventCosmetics.Paints: Admin Gold, and Admin Green since 2026-11-20): "" until a tile is
-- uploaded, so the car wears the row's plain colour till then
if GALAXY.event and GALAXY.event.Paints then
	for key, p in GALAXY.event.Paints do
		GALAXY.textures[key] = GALAXY.event.image(p.tile)
	end
end

-- Same values as Config.Cosmetics, used only when Config is not passed.
local FALLBACK = {
	Paint = {
		Silver = { 185, 191, 202 }, Red = { 198, 35, 45 }, Black = { 27, 31, 40 }, White = { 235, 239, 244 },
		Blue = { 35, 107, 237 }, Gold = { 205, 168, 95 }, Purple = { 16, 10, 34 }, Pink = { 30, 10, 26 },
		Aurora = { 8, 12, 22 },
	},
	PaintGalaxy = { Purple = "Violet", Pink = "Rose", Aurora = "Aurora" },
	BoostColor = { Ice = { 112, 223, 255 }, Orange = { 255, 144, 49 }, Green = { 136, 255, 105 }, Violet = { 166, 119, 255 }, White = { 245, 250, 255 } },
	Interior = { Ivory = { 225, 220, 206 }, Black = { 34, 38, 45 }, Tan = { 155, 103, 62 }, Red = { 145, 34, 43 } },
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
	local fallback = FALLBACK[category] and FALLBACK[category][selection]
	return fallback and colorValue(fallback) or default
end

-- The cabin's door light lines in the paint's colour (2026-10-27, user: "when you change the paint
-- the red line on left side chagnes to respective car color"; they were always red): the paint row's
-- `accent`, else the paint's own hue and saturation at full light, so a dark paint (Obsidian, the
-- galaxies' space black) still gives a lit line.
local function paintAccent(equipped, config, paint)
	local selection = equipped and (equipped.Paint or equipped.paint)
	local list = config and config.Cosmetics and config.Cosmetics.Paint
	if selection ~= nil and list then
		for index, option in pairs(list) do
			if selection == option.id or selection == option.name or selection == index then
				local accent = colorValue(option.accent)
				if accent then return accent end
				break
			end
		end
	end
	local h, s, v = paint:ToHSV()
	return Color3.fromHSV(h, s, math.max(v, 0.9))
end

-- The galaxy key ("Violet" | "Rose") of the equipped paint, from the Paint slot only.
local function paintGalaxy(equipped, config)
	local selection = equipped and (equipped.Paint or equipped.paint)
	if selection == nil then return nil end
	local list = config and config.Cosmetics and config.Cosmetics.Paint
	if list then
		for index, option in pairs(list) do
			if selection == option.id or selection == option.name or selection == index then
				return option.galaxy
			end
		end
	end
	return FALLBACK.PaintGalaxy[selection]
end

-- Build helpers -------------------------------------------------------------------------

local function weld(part0, part1)
	local w = Instance.new("Weld")
	w.Part0 = part0
	w.Part1 = part1
	w.C0 = part0.CFrame:ToObjectSpace(part1.CFrame)
	w.Parent = part1
	return w
end

local Builder = {}
Builder.__index = Builder

local function newBuilder(name)
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "ChassisRoot"
	root.Size = V3(0.4, 0.4, 0.4)
	root.CFrame = CFrame.identity
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.CastShadow = false
	root.Parent = model
	model.PrimaryPart = root
	model:SetAttribute("FrontAxis", "-Z")
	model:SetAttribute("GeometryOnly", true)
	return setmetatable({ model = model, root = root, count = 0 }, Builder)
end

function Builder:tick()
	self.count += 1
	if self.count % 200 == 0 then task.wait() end
end

-- opts: class, shape, transparency, shadow (false), reflectance, variant (MaterialVariant name), weldTo
function Builder:part(name, size, cf, color, material, opts)
	local p = Instance.new(opts and opts.class or "Part")
	if opts and opts.shape then p.Shape = opts.shape end
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or SMOOTH
	-- A new Part has Studs on top and Inlet below: never studs (user rule).
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	-- interior parts join the LOD set (CarVisualController hides attribute Detail far away)
	if self.detail then p:SetAttribute("Detail", true) end
	if opts then
		if opts.transparency then p.Transparency = opts.transparency end
		if opts.shadow == false then p.CastShadow = false end
		if opts.reflectance then p.Reflectance = opts.reflectance end
		if opts.variant then p.MaterialVariant = opts.variant end
	end
	p.Parent = self.model
	weld(opts and opts.weldTo or self.root, p)
	self:tick()
	return p
end

function Builder:rod(name, a, b, thickness, color, material, opts)
	return self:part(name, V3(thickness, thickness, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material, opts)
end

-- Thin strip that follows a polyline on a face; side = -1 front face, +1 rear face.
function Builder:strip(name, points, height, depth, color, material, faceSign, opts)
	local parts = {}
	for i = 1, #points - 1 do
		local a, c = points[i], points[i + 1]
		local along = c - a
		local len = along.Magnitude
		local xv = along / len
		local nrm = (xv:Cross(Vector3.yAxis)) * faceSign
		local yv = nrm:Cross(xv)
		local pos = (a + c) / 2 + nrm * (depth / 2 - 0.02)
		parts[#parts + 1] = self:part(name, V3(len + 0.03, height, depth), CFrame.fromMatrix(pos, xv, yv), color, material, opts)
	end
	return parts
end

local function sphereMesh(p)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return m
end

-- Registry: cached references per model, so per-frame calls never scan descendants.
local registry = {}
local tintJets -- defined after buildJets
local function register(model, st)
	model:SetAttribute("Body", "V2") -- (Roadster V2: other scripts tell its built cars by this)
	registry[model] = st
	model.Destroying:Connect(function()
		registry[model] = nil
	end)
end

-- Body -----------------------------------------------------------------------------------

-- Paint (2026-10-21 materials pass, user: "car material needs to look better especially when
-- drivng"): clear-coated paint = SmoothPlastic with the RE_Paint variant (glossy roughness map,
-- tight highlight with a soft roll-off; the built-in Metal's brushed grain showed on the big
-- flat panels) plus a sky reflection; satin-black trim as dark Metal in a cool black (dark
-- SmoothPlastic / Plastic catch the warm day sky and read olive-tan); reflective tinted glass;
-- suede-lined cabin, carbon liner.
local TRIM_BLACK = Color3.fromRGB(8, 9, 12)
local GROUP_STYLE = {
	Paint = { color = COLORS.Paint, material = SMOOTH, variant = VARIANT.Paint, reflectance = 0.18, list = "paint" },
	Trim = { color = TRIM_BLACK, material = METAL, reflectance = 0.03, list = "trim" },
	-- 2026-11-04, the sheet's near-black glass, seen in play. Metal + RE_Chrome in near black: smooth, dark, a soft sky sheen at a grazing angle. Tried in the same view: the Glass material
	-- and SmoothPlastic mirror this sky bright blue whatever the colour; Plastic reads flat mid grey; plain Metal shows its grain. Transparency blends in linear light: 0.08 left the seats
	-- and the road plainly visible through near-black glass, 0.02 only hints at the seats. role: a Tint used to find door and roof glass by the Glass material
	Glass = { color = COLORS.Glass, material = METAL, variant = VARIANT.Chrome, transparency = GLASS_T, reflectance = 0, list = "glass", shadow = false, thick = 0.03, role = "Glass" },
	-- the canopy's tail over the rear deck (no cabin under it): the same dark glass, opaque, and
	-- tinted with the windows by the Tint item (CosmeticFxController role "Glass")
	GlassDeck = { color = COLORS.Glass, material = METAL, variant = VARIANT.Chrome, reflectance = 0, shadow = false, thick = 0.03, role = "Glass" },
	Liner = { color = TRIM_BLACK, material = Enum.Material.Plastic, shadow = false }, -- plain black: a carbon weave read as a light grid along the arches' edges in the sun, Metal mirrors the sky pale blue at a grazing angle
	Cabin = { color = COLORS.Cabin, material = SUEDE, shadow = false },
}
-- the whole glass for while both doors are shut (RoadsterGeometry "GlassShut"): the same glass, in the glass list (tint, first person, the interior view)
GROUP_STYLE.GlassShut = GROUP_STYLE.Glass

-- Door mesh groups (RoadsterGeometry's door pass: "DoorPaintL", "DoorGlassR", ...) and the base
-- style each wears; the paint / glass ones join the paint / glass lists (recolour, tint, FP).
local DOOR_GROUP_STYLE = { DoorPaint = "Paint", DoorGlass = "Glass", DoorCard = "Cabin", DoorRoofGlass = "Glass", DoorRoofFrame = "Paint",
	DoorRoofFrameIn = "Cabin" }
local function groupStyle(name)
	local base = string.match(name, "^(Door%a-)[LR]$")
	if base and DOOR_GROUP_STYLE[base] then
		return GROUP_STYLE[DOOR_GROUP_STYLE[base]], base, string.sub(name, -1) == "L" and -1 or 1
	end
	return GROUP_STYLE[name], nil, nil
end

local geoCache = {}
local function geometry(res)
	local g = geoCache[res]
	if not g then
		g = Geometry.build(res)
		geoCache[res] = g
	end
	return g
end

-- The body as uploaded Mesh assets (2026-10-21, user: "upload the car body as mesh assets to North
-- & Co. Games ... so the smooth body works without the setting"): with an id for every group the
-- body is built from them with CreateMeshPartAsync, so no EditableMesh is needed at runtime (it
-- fails in published games while "Allow Mesh / Image APIs" is off). Each entry: asset id, the
-- bounds centre its vertices were centred on, its triangle count (a geometry change since the
-- upload makes the build skip the assets; re-upload with build\tools\body_mesh_upload.lua).
-- Missing ids or a failed load fall back to the EditableMesh body, then to the WedgePart body.
-- (NC_TRC_Car8_<group>, the eighth body: the fender's top one flat face, the side crease straight over the front wheel, the window's edge only rising; 16 groups uploaded 2026-11-06 by [UPDATE TREES\car\tools\car_upload.lua, all read back, the other 6 the seventh's and the sixth's:
-- Mesh type, North & Co. Games, triangles, bounds. Older bodies' assets, NC_TRC_Car7_<group> (the 16 replaced), NC_TRC_Car6_<group>, NC_TRC_Car5_<group>, NC_TRC_Car4_<group>, NC_TRC_Car3_<group>, NC_TRC_Car2_<group>, NC_TRL_Body_<group> and the Open versions, stay on the group, unused)
local BODY_MESHES = {
	Cabin = { id = 140725730688313, center = V3(0.000000, 2.353828, -0.180000), tris = 574 }, -- (the fourteenth's: NC_TRC_Car14_Cabin)
	DoorCardL = { id = 138396755479036, center = V3(-3.043862, 1.941746, -0.856069), tris = 195 }, -- (the fourteenth's: NC_TRC_Car14_DoorCardL)
	DoorCardR = { id = 137612715402697, center = V3(3.043862, 1.941746, -0.856069), tris = 195 }, -- (the fourteenth's: NC_TRC_Car14_DoorCardR)
	DoorGlassL = { id = 75077134321596, center = V3(-2.503388, 3.409879, -1.190000), tris = 44 }, -- (the fourteenth's: NC_TRC_Car14_DoorGlassL)
	DoorGlassR = { id = 138945782957038, center = V3(2.503388, 3.409879, -1.190000), tris = 44 }, -- (the fourteenth's: NC_TRC_Car14_DoorGlassR)
	DoorPaintL = { id = 80230869815541, center = V3(-3.080741, 1.941746, -0.820662), tris = 202 }, -- (the fourteenth's: NC_TRC_Car14_DoorPaintL)
	DoorPaintR = { id = 126906846489262, center = V3(3.080741, 1.941746, -0.820662), tris = 202 }, -- (the fourteenth's: NC_TRC_Car14_DoorPaintR)
	DoorRoofFrameInL = { id = 112909684587998, center = V3(-2.140004, 3.753715, -0.395000), tris = 28 }, -- (the thirteenth's: NC_TRC_Car13_DoorRoofFrameInL)
	DoorRoofFrameInR = { id = 77791535182645, center = V3(2.140004, 3.753715, -0.395000), tris = 28 }, -- (the thirteenth's: NC_TRC_Car13_DoorRoofFrameInR)
	DoorRoofFrameL = { id = 72368886720905, center = V3(-2.140004, 3.753715, -0.395000), tris = 28 }, -- (the thirteenth's: NC_TRC_Car13_DoorRoofFrameL)
	DoorRoofFrameR = { id = 106587632009518, center = V3(2.140004, 3.753715, -0.395000), tris = 28 }, -- (the thirteenth's: NC_TRC_Car13_DoorRoofFrameR)
	DoorRoofGlassL = { id = 132030195170953, center = V3(-1.118464, 3.797097, -0.395000), tris = 168 }, -- (the thirteenth's: NC_TRC_Car13_DoorRoofGlassL)
	DoorRoofGlassR = { id = 139408464903548, center = V3(1.118464, 3.797097, -0.395000), tris = 168 }, -- (the thirteenth's: NC_TRC_Car13_DoorRoofGlassR)
	Glass = { id = 111796692552987, center = V3(0.000000, 3.447734, -0.180000), tris = 822 }, -- (the fourteenth's: NC_TRC_Car14_Glass)
	GlassDeck = { id = 96783823352219, center = V3(0.000000, 3.431242, 0.576934), tris = 936 }, -- (the fourteenth's: NC_TRC_Car14_GlassDeck)
	GlassShut = { id = 126203401565510, center = V3(0.000000, 3.455000, -0.180000), tris = 1246 }, -- (the fourteenth's: NC_TRC_Car14_GlassShut)
	Liner = { id = 84360911642157, center = V3(0.000000, 1.615000, -0.558900), tris = 666 }, -- (the fourteenth's: NC_TRC_Car14_Liner)
	Paint = { id = 98237969627861, center = V3(0.000000, 2.353828, -0.629050), tris = 1908 }, -- (the fourteenth's: NC_TRC_Car14_Paint)
	Trim = { id = 99881745230026, center = V3(0.000000, 1.920000, -0.486100), tris = 108 }, -- (the twelfth's)
	WingBlade = { id = 80878643253749, center = V3(0.000000, 3.188193, 6.336060), tris = 440 }, -- (the fourteenth's: NC_TRC_Car14_WingBlade)
	WingHole = { id = 133644026333664, center = V3(0.000000, 1.900000, 5.909800), tris = 4 }, -- (the seventh's, NC_TRC_Car7_WingDark)
	WingUnder = { id = 131708954888706, center = V3(0.000000, 2.997419, 6.335307), tris = 336 }, -- (the fourteenth's: NC_TRC_Car14_WingUnder)
	WingWell = { id = 115059623184670, center = V3(0.000000, 2.778128, 6.277500), tris = 170 }, -- (the fourteenth's: NC_TRC_Car14_WingWell)
}
local ASSET_RETRY = 20

local meshTemplates, meshFailed, meshError = nil, false, nil
local meshSource = nil -- "Asset" | "EditableMesh"
local assetFailed, assetRetryAt = false, 0
local liveMeshes = {} -- EditableMesh objects stay referenced for the whole session
local lastMode = "Parts"
-- A full editable memory budget can be momentary (seen 2026-10-21 in a crowded Studio play
-- test: the first CreateEditableMesh at load returned nil, one a minute later worked): such a
-- failure is retried after MESH_RETRY seconds instead of latching the WedgePart body for the
-- session; anything else (Allow Mesh / Image APIs off) latches.
local MESH_RETRY = 8
local meshRetryAt = 0

local function forceParts()
	local folder = ReplicatedStorage:FindFirstChild("RoadsterEscape")
	return folder ~= nil and folder:GetAttribute("ForcePartsBody") == true
end

local function makeMeshTemplates()
	local geo = geometry("hi")
	local made, created = {}, {}
	local ok, err = pcall(function()
		for name, g in pairs(geo.groups) do
			if #g.tris > 0 then
				local used, order = {}, {}
				for _, t in ipairs(g.tris) do
					for k = 1, 3 do
						local i = t[k]
						if not used[i] then
							used[i] = true
							order[#order + 1] = i
						end
					end
				end
				local mn, mx = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
				for _, i in ipairs(order) do
					mn = mn:Min(g.verts[i])
					mx = mx:Max(g.verts[i])
				end
				-- MeshParts are centred on their bounds: centre the vertices, place the part there.
				local center = (mn + mx) / 2
				local em = AssetService:CreateEditableMesh()
				if not em then error("CreateEditableMesh returned nil (editable memory budget)") end
				created[#created + 1] = em
				-- Explicit normals: area-weighted per vertex. The generator duplicates vertices at
				-- every feature line, so creases stay crisp and each panel shades flat/smooth; it
				-- hands over the whole shell's normals (g.normals), so pieces cut out for the doors
				-- shade exactly as before.
				local acc = {}
				for _, t in ipairs(g.tris) do
					local a, b, c = g.verts[t[1]], g.verts[t[2]], g.verts[t[3]]
					local n = (b - a):Cross(c - a)
					for k = 1, 3 do acc[t[k]] = (acc[t[k]] or Vector3.zero) + n end
				end
				local ids, nids = {}, {}
				for _, i in ipairs(order) do
					ids[i] = em:AddVertex(g.verts[i] - center)
					local n = (g.normals and g.normals[i]) or acc[i]
					nids[i] = em:AddNormal(n.Magnitude > 1e-9 and n.Unit or Vector3.yAxis)
				end
				local cids = {}
				if g.colors then
					for _, i in ipairs(order) do cids[i] = em:AddColor(g.colors[i], 1) end
				end
				for _, t in ipairs(g.tris) do
					local f = em:AddTriangle(ids[t[1]], ids[t[2]], ids[t[3]])
					em:SetFaceNormals(f, { nids[t[1]], nids[t[2]], nids[t[3]] })
					if g.colors then em:SetFaceColors(f, { cids[t[1]], cids[t[2]], cids[t[3]] }) end
				end
				local options = { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise }
				-- Copy the finished mesh into DataModel-scoped content and let the EditableMesh go,
				-- so the device's editable memory budget only ever holds one group's mesh at a time
				-- (2026-10-21: a crowded play-test client could not hold all 16 at once and fell
				-- back to the WedgePart body). Older engines keep the EditableMesh alive instead.
				local okC, result, content = pcall(function()
					return AssetService:CreateDataModelContentAsync(Content.fromObject(em))
				end)
				local mp
				if okC and result == Enum.CreateContentResult.Success and content then
					mp = AssetService:CreateMeshPartAsync(content, options)
					created[#created] = nil
					em:Destroy()
				else
					mp = AssetService:CreateMeshPartAsync(Content.fromObject(em), options)
				end
				made[name] = { template = mp, center = center }
			end
		end
	end)
	if not ok then
		for _, em in ipairs(created) do pcall(function() em:Destroy() end) end
		error(err, 0)
	end
	for _, em in ipairs(created) do liveMeshes[#liveMeshes + 1] = em end
	return made
end

-- One table for the back end and the paint's finish: Visuals' top level is at Luau's limit of 200 locals.
local RearMesh = {}

local function styleBodyPart(p, style)
	p.Color = style.color
	p.Material = style.material
	p.MaterialVariant = style.variant or ""
	p.Transparency = style.transparency or 0
	p.Reflectance = style.reflectance or 0
	p.CastShadow = style.shadow ~= false
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	if style.role then p:SetAttribute("CosmeticRole", style.role) end
end

local wedgeTemplates = {}
local function wedgeTemplate(name)
	local w = wedgeTemplates[name]
	if not w then
		w = Instance.new("WedgePart")
		w.Name = "Body" .. name
		styleBodyPart(w, GROUP_STYLE[name])
		w.TopSurface = Enum.SurfaceType.Smooth
		w.BottomSurface = Enum.SurfaceType.Smooth
		wedgeTemplates[name] = w
	end
	return w
end

-- Exact triangle from two right-angle WedgeParts, outer face on the triangle plane.
local function wedgeTriangle(b, st, name, a, bb, c)
	local style = GROUP_STYLE[name]
	local n = (bb - a):Cross(c - a)
	if n.Magnitude < 1e-6 then return end
	n = n.Unit
	local ab, bc, ca = (bb - a).Magnitude, (c - bb).Magnitude, (a - c).Magnitude
	local p0, q, r
	if ab >= bc and ab >= ca then
		p0, q, r = a, bb, c
	elseif bc >= ab and bc >= ca then
		p0, q, r = bb, c, a
	else
		p0, q, r = c, a, bb
	end
	local u = (q - p0).Unit
	local f = p0 + u * (r - p0):Dot(u)
	local up = r - f
	local h = up.Magnitude
	if h < 1e-3 then return end
	local yv = up / h
	local thick = style.thick or 0.05
	for _, e in ipairs({ p0, q }) do
		local leg = f - e
		local len = leg.Magnitude
		if len > 1e-3 then
			local zv = leg / len
			local w = wedgeTemplate(name):Clone()
			w.Size = V3(thick, h, len)
			w.CFrame = CFrame.fromMatrix((e + r) / 2 - n * (thick / 2), yv:Cross(zv), yv, zv)
			w.Parent = b.model
			weld(b.root, w)
			b:tick()
			if style.list then table.insert(st[style.list], w) end
		end
	end
end

-- Doors (2026-10-21, user: "for car door opening and closing add gull-wing doors butterfly
-- doors"). Each side's door (painted panel with its jambs, side window, cabin wall, mirror, shut
-- lines and sill trim) hangs on an invisible "DoorHinge" part welded to the root; opening
-- rotates that weld's C0 about the style's hinge axis in the car frame:
--   Butterfly (default)  about the A-pillar (cowl corner up the window frame), leaning in at
--                        the top, so the door swings up and forward-outward
--   GullWing             about the roof centre line; the door also takes its half of the roof
--                        glass and roof rail over the cabin (those pieces stay put otherwise)
-- Visuals.animate(info.doors = "Open" (driver's door) | "Passenger" | "Both" | nil, info.doorStyle) eases
-- them (0.6 s open, 0.5 s close), plays a hydraulic whoosh on opening and a soft thunk when a
-- door shuts, and keeps them shut while the car moves or flies. Visual only, nothing collides.
local DOOR_OPEN = { Butterfly = rad(70), GullWing = rad(72), tiltIn = 0.55, openTime = 0.6, closeTime = 0.5,
	moveClose = 4, driverSide = -1 }
-- Roblox library sound effects (Pro Sound Effects), public and loading in any experience
local DOOR_SOUND = {
	open = { id = "rbxassetid://9116495722", volume = 0.32, speed = 1.45, length = 0.75 }, -- air release
	close = { id = "rbxassetid://9113205539", volume = 0.75, speed = 1.0 }, -- door thud
}

local function doorSound(parent, spec, name)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = spec.id
	s.Volume = spec.volume
	s.PlaybackSpeed = spec.speed
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 6
	s.RollOffMaxDistance = 70
	s.Parent = parent
	return s
end

local function setupDoors(b, st, hinges)
	st.doors = {}
	st.doorHinges = hinges
	st.doorStyle = "Butterfly"
	for _, side in ipairs({ -1, 1 }) do
		local p = hinges.butterfly.base
		local hinge = b:part("DoorHinge", V3(0.1, 0.1, 0.1), CF(side * p.X, p.Y, p.Z), WHITE, SMOOTH, { transparency = 1, shadow = false })
		local w = hinge:FindFirstChildOfClass("Weld")
		st.doors[side] = {
			hinge = hinge, weld = w, base = w.C0, t = 0, want = 0, roof = {},
			open = doorSound(hinge, DOOR_SOUND.open, "DoorOpen"), close = doorSound(hinge, DOOR_SOUND.close, "DoorClose"),
		}
	end
end

-- The part a door fitting (shut lines, mirror, sill trim) welds to: the side's door hinge when
-- the car has opening doors (EditableMesh body), else nil (the root).
local function doorHinge(st, side)
	return st.doors and st.doors[side] and st.doors[side].hinge or nil
end

-- The door transform (car frame) at eased opening e (0 shut .. 1 open).
local function doorTransform(st, side, e)
	local H = st.doorHinges
	if e <= 0 then return CFrame.identity end
	if st.doorStyle == "GullWing" then
		local pivot = V3(side * 0.02, H.gull.y, H.gull.z)
		return CF(pivot) * CFrame.fromAxisAngle(Vector3.zAxis, side * DOOR_OPEN.GullWing * e) * CF(-pivot)
	end
	-- the axis runs up the A-pillar and leans in toward the car's centre at the top: turning
	-- about it lifts the door's rear end up and swings it out and a little forward
	local base = V3(side * H.butterfly.base.X, H.butterfly.base.Y, H.butterfly.base.Z)
	local top = V3(side * H.butterfly.top.X, H.butterfly.top.Y, H.butterfly.top.Z)
	local axis = ((top - base).Unit - V3(side * DOOR_OPEN.tiltIn, 0, 0)).Unit
	return CF(base) * CFrame.fromAxisAngle(axis, side * DOOR_OPEN.Butterfly * e) * CF(-base)
end

local function updateDoors(st, info, dt)
	local D = st.doors
	if not D then return end
	local style = (st.doorStyleOverride or info.doorStyle) == "GullWing" and "GullWing" or "Butterfly"
	local state = st.doorOverride or info.doors
	local moving = math.abs(info.speed or 0) > DOOR_OPEN.moveClose or st.flight == true
	-- a new style takes over once both doors are shut
	if style ~= st.doorStyle and D[-1].t <= 0 and D[1].t <= 0 then
		st.doorStyle = style
	end
	local now = os.clock()
	for side, d in pairs(D) do
		local want = 0
		if not moving and (state == "Both" or (state == "Open" and side == DOOR_OPEN.driverSide)
			or (state == "Passenger" and side == -DOOR_OPEN.driverSide)) then
			want = 1
		end
		if want ~= d.want then
			d.want = want
			if want == 1 and d.t < 0.5 then
				d.open.Volume = DOOR_SOUND.open.volume
				d.open.TimePosition = 0
				d.open:Play()
				d.openAt = now
			end
		end
		-- the whoosh is a slice of a longer air-release sample: fade it out after its slice
		if d.openAt then
			local k = (now - d.openAt) / DOOR_SOUND.open.length
			if k >= 1 then
				d.open:Stop()
				d.openAt = nil
			elseif k > 0.6 then
				d.open.Volume = DOOR_SOUND.open.volume * (1 - k) / 0.4
			end
		end
		if d.t ~= want then
			local rate = want > d.t and 1 / DOOR_OPEN.openTime or 1 / DOOR_OPEN.closeTime
			if moving then rate *= 2 end
			if want > d.t then
				d.t = math.min(want, d.t + rate * dt)
			else
				d.t = math.max(want, d.t - rate * dt)
			end
			local e = d.t * d.t * (3 - 2 * d.t)
			local T = doorTransform(st, side, e)
			d.weld.C0 = T * d.base
			local roofT = st.doorStyle == "GullWing" and T or CFrame.identity
			for _, r in ipairs(d.roof) do
				r.weld.C0 = roofT * r.base
			end
			if d.t <= 0 then
				d.close.TimePosition = 0
				d.close:Play()
			end
		end
	end
end

-- The body groups from the uploaded mesh assets (all or nothing; loaded side by side).
local function makeAssetTemplates()
	local geo = geometry("hi")
	local want = {}
	for name, g in pairs(geo.groups) do
		if #g.tris > 0 then
			local e = BODY_MESHES[name]
			if not e then error("no mesh asset for " .. name, 0) end
			if e.tris ~= #g.tris then error("mesh asset for " .. name .. " is out of date (geometry changed)", 0) end
			want[name] = e
		end
	end
	local made, pending, failure = {}, 0, nil
	local options = { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise }
	for name, e in pairs(want) do
		pending += 1
		task.spawn(function()
			local ok, mp = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. tostring(e.id)), options)
			end)
			if ok and mp then
				made[name] = { template = mp, center = e.center }
			else
				failure = failure or (name .. ": " .. tostring(mp))
			end
			pending -= 1
		end)
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < 30 do
		task.wait()
	end
	if failure or pending > 0 then
		for _, info in pairs(made) do info.template:Destroy() end
		error(failure or "mesh assets timed out", 0)
	end
	return made
end

-- true when Roadster builds get a smooth mesh body (makes the templates when due): the uploaded
-- mesh assets first, else the EditableMesh body
local function ensureMesh()
	if forceParts() then return false end
	if meshTemplates then return true end
	-- a load already under way (Visuals.prefetch, 2026-11-07): wait for it instead of loading the same meshes again
	local t0 = os.clock()
	while Visuals._bodyLoading and Visuals._bodyLoading ~= coroutine.running() and os.clock() - t0 < 30 do
		task.wait()
	end
	if meshTemplates then return true end
	if not assetFailed and os.clock() >= assetRetryAt then
		local ok, result = pcall(makeAssetTemplates)
		if ok then
			meshTemplates, meshSource, meshError = result, "Asset", nil
			return true
		end
		local err = tostring(result)
		-- missing / out-of-date ids never change in a session; a load failure is retried
		if string.find(err, "no mesh asset", 1, true) or string.find(err, "out of date", 1, true) then
			assetFailed = true
		else
			assetRetryAt = os.clock() + ASSET_RETRY
			warn("[Visuals] body mesh assets unavailable, trying the EditableMesh body: " .. err)
		end
	end
	if meshFailed then return false end
	if os.clock() < meshRetryAt then return false end
	local ok, result = pcall(makeMeshTemplates)
	if ok then
		meshTemplates, meshSource, meshError = result, "EditableMesh", nil
		return true
	end
	meshError = tostring(result)
	if string.find(meshError, "budget", 1, true) then
		meshRetryAt = os.clock() + MESH_RETRY
	else
		meshFailed = true
	end
	warn("[Visuals] EditableMesh body unavailable, using WedgePart body: " .. meshError)
	return false
end

local function buildBody(b, st)
	local useMesh = ensureMesh()
	local geo
	if useMesh then
		geo = geometry("hi")
		-- the door hinges first: every door piece is welded to its side's hinge
		if geo.doors then setupDoors(b, st, geo.doors) end
		for name, info in pairs(meshTemplates) do
			if name == "WingBlade" or name == "WingUnder" or name == "WingWell" or name == "WingHole" then continue end -- buildWing's
			local style, doorBase, side = groupStyle(name)
			local mp = info.template:Clone()
			mp.Name = doorBase and name or ("Body" .. name)
			styleBodyPart(mp, style)
			-- both sides: an open door shows its glass from behind (with the old Glass material you saw it anyway; a gull-wing door hung in the air without it)
			if doorBase == "DoorGlass" or doorBase == "DoorRoofGlass" then mp.DoubleSided = true end
			mp.CFrame = CF(info.center)
			mp.Parent = b.model
			local d = side and st.doors and st.doors[side]
			if d and (doorBase == "DoorRoofGlass" or doorBase == "DoorRoofFrame" or doorBase == "DoorRoofFrameIn") then
				-- gull-wing roof pieces: on the root, driven with the door only in that style
				local w = weld(b.root, mp)
				table.insert(d.roof, { weld = w, base = w.C0 })
			elseif d then
				weld(d.hinge, mp)
			else
				weld(b.root, mp)
			end
			b:tick()
			if style.list then table.insert(st[style.list], mp) end
			-- the whole glass and the pieces it stands for while the doors are shut (syncGlassShut)
			if name == "GlassShut" then
				st.glassWhole = mp
			elseif name == "Glass" or doorBase == "DoorGlass" or doorBase == "DoorRoofGlass" then
				st.glassPieces = st.glassPieces or {}
				table.insert(st.glassPieces, mp)
			end
			if style == GROUP_STYLE.Paint then
				-- the painted panels that wear a galaxy paint's nebula tile
				st.galaxyParts = st.galaxyParts or {}
				table.insert(st.galaxyParts, mp)
			end
		end
	else
		geo = geometry("lo")
		for name, g in pairs(geo.groups) do
			for _, t in ipairs(g.tris) do
				wedgeTriangle(b, st, name, g.verts[t[1]], g.verts[t[2]], g.verts[t[3]])
			end
		end
	end
	for _, box in ipairs(geo.boxes) do
		local style = GROUP_STYLE[box.group]
		b:part(box.name, box.size, box.cf, style.color, style.material, { shadow = false })
	end
	lastMode = useMesh and (meshSource or "EditableMesh") or "Parts"
	st.mode = lastMode
	b.model:SetAttribute("BodyMode", lastMode)
	if meshError then b.model:SetAttribute("MeshError", meshError) end
end

-- Wheels (2026-10-20 reference sheet "car-reference-sheet"): black tyre with a low-profile
-- sidewall, a gloss-black five-spoke alloy (slightly twisted blades) over a silver-grey face, a
-- small dark centre cap. No red anywhere.
-- knuckle (steers, welded to the root) -> tyre hub (spins) -> rim pieces.
local WHEEL = {
	-- black blades over a silver-grey face (sheet front 3/4 view; user: "light silver-grey face")
	lip = Color3.fromRGB(34, 35, 38), barrel = Color3.fromRGB(160, 163, 169), spoke = Color3.fromRGB(16, 16, 18),
	cap = Color3.fromRGB(24, 24, 26),
}

-- The wheel as uploaded meshes (2026-11-03, user with two photos: "lets work on the wheels on the
-- tesla roadster too. look and use the references and lets remake them in blender"): modelled in
-- Blender by build/tools/wheel_model.py from assets/references/roadster-wheels, uploaded by
-- build/tools/wheel_mesh_upload.lua. A white disc with a step, six wide gloss black bars with light
-- chamfers, dark slits with gold glints, a dark cap with a small emblem, lettering on the tyre (an
-- overlay image: the rest of the tyre is its vertex colour). One mesh per thing the shop paints, under
-- the old part names, so CosmeticFxController's roles, ItemPreview and the far-away LOD work as before:
-- Tyre (never repainted), RimEdge, RimDisc, StarSpoke (all six bars), HubCap. One mesh for all four
-- corners: +X is the outer face, left wheels turn it half way round Y (a rotation, not a mirror; the
-- photos show the same handedness on both sides of the car) and the rear tyre stretches it to TWR.
-- Each entry: asset id, triangles, its bounds' centre in the wheel frame (on a tyre WHEEL_W wide), its
-- size. A missing id, WHEEL_MESH_ON false or ReplicatedStorage.RoadsterEscape ForcePartsWheels = true
-- keep the wheel of parts below (model attribute WheelMode); a failed load retries every WHEEL_RETRY s
-- and CarVisualController swaps those cars later. Any change to the model: re-export, re-upload,
-- paste the new rows (wheel_mesh_upload W.rows()).
local WHEEL_MESH_ON = true
local WHEEL_RETRY = 20
local WHEEL_W = 0.9
local WHEEL_MESHES = {
	Tyre = { id = 84414572998550, tris = 208, center = V3(0, 0, 0), size = V3(0.9, 2.6, 2.585757) },
	RimEdge = { id = 84167542499860, tris = 60, center = V3(0.3985, 0, 0), size = V3(0.067, 2.21, 2.197893) },
	RimDisc = { id = 125661227688635, tris = 136, center = V3(0.2975, 0, 0), size = V3(0.295, 2.11, 2.4) },
	StarSpoke = { id = 104099286823260, tris = 42, center = V3(0.43, 0, 0), size = V3(0.03, 1.94, 1.789089) },
	HubCap = { id = 136910438096452, tris = 34, center = V3(0.4375, 0, 0), size = V3(0.009, 0.41, 0.41) },
}
local WHEEL_LETTERING = 71130365161778 -- the tyre's overlay image, NC_TRC_Wheel_TyreMarks (0 = none: the tyre has no marks)
-- The looks that aren't the mesh's own vertex colours (the shop's rims repaint all but the tyre).
local WHEEL_LOOK = {
	RimEdge = { color = WHEEL.lip, material = METAL, reflectance = 0.08 },
	RimDisc = { color = Color3.fromRGB(228, 230, 234), material = SMOOTH, reflectance = 0 }, -- 0: the dark cone in the slits stays dark, any more mirrors the sky on it
	-- gloss black = Metal with a little reflectance: dark SmoothPlastic mirrors the sky and reads grey-green
	-- (seen on these bars at 0.02 too), Metal at 0.05 reads flat black
	StarSpoke = { color = Color3.fromRGB(22, 23, 27), material = METAL, reflectance = 0.14 },
	HubCap = { color = Color3.fromRGB(34, 35, 38), material = METAL, reflectance = 0.08 },
}

local wheelTemplates, wheelLoading, wheelRetryAt, wheelError, wheelDebug = nil, false, 0, nil, nil
local lastWheels = "Parts"

local function wheelsWanted()
	if not WHEEL_MESH_ON then return false end
	local folder = ReplicatedStorage:FindFirstChild("RoadsterEscape")
	return not (folder and folder:GetAttribute("ForcePartsWheels") == true)
end

-- Every wheel mesh, loaded side by side, all or nothing.
local function loadWheels()
	for name, row in pairs(WHEEL_MESHES) do
		if not row.id or row.id == 0 then return nil, "no mesh asset for " .. name end
	end
	local made, pending, failure = {}, 0, nil
	local options = { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic }
	for name, row in pairs(WHEEL_MESHES) do
		pending += 1
		task.spawn(function()
			local ok, mp = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. tostring(row.id)), options)
			end)
			if ok and mp then
				made[name] = mp
			else
				failure = failure or (name .. ": " .. tostring(mp))
			end
			pending -= 1
		end)
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < 30 do
		task.wait()
	end
	if failure or pending > 0 then
		for _, mp in pairs(made) do mp:Destroy() end
		return nil, failure or "wheel meshes timed out"
	end
	if WHEEL_LETTERING ~= 0 then
		made.Tyre.TextureID = "rbxassetid://" .. tostring(WHEEL_LETTERING)
	end
	return made
end

-- Starts loading the wheel meshes without waiting (createRoadster calls it first, so they load
-- alongside the body).
local function wheelPrefetch()
	if wheelDebug or wheelTemplates or wheelLoading or not wheelsWanted() or os.clock() < wheelRetryAt then return end
	wheelLoading = true
	task.spawn(function()
		local made, err = loadWheels()
		if made then
			wheelTemplates, wheelError = made, nil
		else
			wheelError = tostring(err)
			-- a missing id never changes in a session; a failed load is retried
			if string.find(wheelError, "no mesh asset", 1, true) then
				wheelRetryAt = math.huge
			else
				wheelRetryAt = os.clock() + WHEEL_RETRY
				warn("[Visuals] wheel meshes unavailable, using the wheels of parts: " .. wheelError)
			end
		end
		wheelLoading = false
	end)
end

-- The wheel templates for a new build (waits for a load in flight), or nil = the wheels of parts.
local function ensureWheels()
	if wheelDebug then return wheelDebug end
	if not wheelsWanted() then return nil end
	wheelPrefetch()
	local t0 = os.clock()
	while wheelLoading and os.clock() - t0 < 30 do
		task.wait()
	end
	return wheelTemplates
end

local function buildMeshWheel(b, st, tpl, x, z, front)
	local side = x < 0 and -1 or 1
	local center = CF(x, G.RW, z)
	local width = front and G.TW or G.TWR
	-- the wheel frame: +X = the outer face. The knuckle keeps the car's axes (CarVisualController and
	-- Visuals.animate write its C0 and the tyre weld's C0 in them), so the half turn lives in the tyre
	-- weld's C1; the rim pieces are welded to the tyre, whose frame this is
	local turn = side < 0 and CFrame.Angles(0, math.pi, 0) or CFrame.identity
	local frame = center * turn
	local knuckle = b:part("WheelKnuckle", V3(0.2, 0.2, 0.2), center, COLORS.Trim, SMOOTH, { transparency = 1, shadow = false })
	-- the physics wheels stay at x 3.2 (AChassis Tune WheelX); the wheels you see go under this body's arches (CarVisualController adds this to the physics wheel)
	knuckle:SetAttribute("WheelOffset", V3(-side * (3.2 - G.WX), 0, 0))
	local function piece(name, cf, size)
		local mp = tpl[name]:Clone()
		mp.Name = name
		mp.Size = size
		mp.CFrame = cf
		mp.Anchored = false
		mp.Massless = true
		mp.CanCollide = false
		mp.CanTouch = false
		mp.CanQuery = false
		mp.Transparency = 0
		mp.Parent = b.model
		b:tick()
		return mp
	end
	local T = WHEEL_MESHES.Tyre
	local tyre = piece("Tyre", frame, V3(width, T.size.Y, T.size.Z))
	tyre.Color = COLORS.Tyre
	tyre.Material = RUBBER
	tyre.CastShadow = true
	local tw = weld(knuckle, tyre)
	tw.C0 = CFrame.identity
	tw.C1 = turn:Inverse()
	-- the rim pieces sit on the tyre's outer face, so a wider tyre carries them out
	local out = (width - WHEEL_W) / 2
	for _, name in ipairs({ "RimEdge", "RimDisc", "StarSpoke", "HubCap" }) do
		local row, look = WHEEL_MESHES[name], WHEEL_LOOK[name]
		local mp = piece(name, frame * CF(out + row.center.X, 0, 0), row.size)
		mp.Color = look.color
		mp.Material = look.material
		mp.Reflectance = look.reflectance
		mp.CastShadow = false
		weld(tyre, mp)
	end
	st.wheels[#st.wheels + 1] = {
		kWeld = knuckle:FindFirstChildOfClass("Weld"),
		tWeld = tw,
		base = center,
		front = front,
	}
end

local function buildWheel(b, st, x, z, front)
	local tpl = ensureWheels()
	lastWheels = tpl and "Mesh" or "Parts"
	b.model:SetAttribute("WheelMode", lastWheels)
	if tpl then
		return buildMeshWheel(b, st, tpl, x, z, front)
	end
	-- the wheel of parts: only when the meshes are unavailable
	local side = x < 0 and -1 or 1
	local center = CF(x, G.RW, z)
	local r = G.RW
	-- wide low-profile rear tyres (rear sheet); the rim pieces sit on the tyre's outer face
	local width = front and G.TW or G.TWR
	local face = width / 2
	local knuckle = b:part("WheelKnuckle", V3(0.2, 0.2, 0.2), center, COLORS.Trim, SMOOTH, { transparency = 1, shadow = false })
	knuckle:SetAttribute("WheelOffset", V3(-side * (3.2 - G.WX), 0, 0)) -- as in buildMeshWheel
	local tyre = b:part("Tyre", V3(width, 2 * r, 2 * r), center, COLORS.Tyre, RUBBER, { shape = CYL, weldTo = knuckle })
	local function onTyre(name, size, offset, color, material, opts)
		opts = opts or {}
		opts.weldTo, opts.shadow = tyre, false
		return b:part(name, size, center * offset, color, material, opts)
	end
	onTyre("RimEdge", V3(0.05, 2 * r - 0.34, 2 * r - 0.34), CF(side * (face + 0.005), 0, 0), WHEEL.lip, METAL, { shape = CYL, reflectance = 0.08 })
	onTyre("RimDisc", V3(0.04, 2 * r - 0.42, 2 * r - 0.42), CF(side * (face + 0.02), 0, 0), WHEEL.barrel, METAL, { shape = CYL, reflectance = 0.1 })
	for k = 0, 4 do
		local a = rad(k * 72 + 18)
		-- blade spokes, a little twisted, from under the centre cap out to the rim lip
		local sweep = rad(12) * side
		local pos = V3(side * (face + 0.05), 0.56 * cos(a), 0.56 * sin(a))
		local dir = V3(0, cos(a + sweep), sin(a + sweep))
		onTyre("StarSpoke", V3(0.08, 0.98, 0.21), CFrame.fromMatrix(pos, Vector3.xAxis, dir), WHEEL.spoke, METAL)
	end
	onTyre("HubCap", V3(0.06, 0.32, 0.32), CF(side * (face + 0.08), 0, 0), WHEEL.cap, METAL, { shape = CYL, reflectance = 0.08 })
	-- (no brake disc / caliper: the tyre is a solid cylinder, they could never be seen)
	st.wheels[#st.wheels + 1] = {
		kWeld = knuckle:FindFirstChildOfClass("Weld"),
		tWeld = tyre:FindFirstChildOfClass("Weld"),
		base = center,
		front = front,
	}
end

-- Lamps are self-lit lens faces, never Neon (user: "remove the remaining neon everywhere ...
-- use lit non-neon finishes"): a SurfaceGui with LightInfluence 0 on the lens shows its colour
-- at full strength by day and night, so no PointLight has to light the lens (those washed the
-- white tail pink when braking). Real light only goes where a lamp throws it: the two headlight
-- SpotLights at night, a red SpotLight from the tail bar onto the road behind (much stronger
-- while braking) and a white one from the reverse lens while reversing. Visuals.animate switches
-- them (updateLamps); braking lights the whole outer lens as well as the bar.
local LAMP = {
	Head = { color = Color3.fromRGB(246, 248, 252), face = Color3.fromRGB(236, 243, 255), bright = 1.3 },
	Tail = {
		-- brightness stays under the bloom threshold (2 by day, 2.2 at night): no Neon-like halo
		bar = Color3.fromRGB(200, 16, 24), barBrake = Color3.fromRGB(255, 40, 46), bright = 1.4, brakeBright = 2,
		-- two-tone (rear sheet): a dark red lens around the thin bright line
		-- (eleventh version, user: "1:1 with" the high rear view: a thin bright line in a black housing; the lens near black (104, 10, 16 until then, a thick red stripe). Braking still lights all of it, as the night photo's glow)
		lens = Color3.fromRGB(46, 5, 9), lensBrake = Color3.fromRGB(150, 14, 22),
		light = Color3.fromRGB(255, 28, 34), range = 12, angle = 120, brightness = 0.6, brakeBrightness = 3,
	},
	Reverse = {
		face = Color3.fromRGB(40, 41, 45), on = Color3.fromRGB(246, 246, 240), onBright = 1.6,
		light = Color3.fromRGB(255, 252, 244), range = 14, angle = 110, brightness = 2,
	},
}
local HEADLIGHT = { color = Color3.fromRGB(255, 244, 226), range = 75, angle = 58, brightness = 4.5, pitch = rad(-5) }

-- A self-lit lens face: a SurfaceGui (LightInfluence 0) holding one Frame in the lamp colour.
-- Returns the switch entry updateLamps uses ({face, off, on, offB, onB}).
local function lampFace(part, face, off, on, offB, onB)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LampFace"
	gui.Face = face
	gui.LightInfluence = 0
	gui.Brightness = offB
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(64, 16)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = off
	fill.Parent = gui
	gui.Parent = part
	return { gui = gui, fill = fill, off = off, on = on or off, offB = offB, onB = onB or offB }
end

-- A SpotLight thrown from one face of `part` (no shadows).
local function lampSpot(part, face, spec)
	local s = Instance.new("SpotLight")
	s.Face = face
	s.Color, s.Range, s.Angle, s.Brightness, s.Shadows = spec.light, spec.range, spec.angle, spec.brightness, false
	s.Parent = part
	return s
end

-- An invisible mount welded to the root (for lights and attachments).
local function mount(b, name, cf)
	return b:part(name, V3(0.1, 0.1, 0.1), cf, WHITE, SMOOTH, { transparency = 1, shadow = false })
end

-- Front: the thin full-width white light bar along the nose edge (sheet: between the hood and
-- the black fascia), self-lit, and two road SpotLights (night).
local function buildLights(b, st)
	local yFront = Geometry.NOSE_Y - 0.075
	local fEdge = Geometry.sideX(yFront, G.ZNOSE) - 0.04
	local front = {}
	for i, f in ipairs({ -1, -0.92, -0.78, -0.55, -0.27, 0, 0.27, 0.55, 0.78, 0.92, 1 }) do
		local x = f * fEdge
		front[i] = V3(x, yFront, Geometry.endZ(x, yFront, true))
	end
	local strip = b:strip("FrontLightBar", front, 0.075, 0.05, LAMP.Head.color, SMOOTH, -1, { shadow = false })
	for _, p in ipairs(strip) do
		-- a strip segment's +Z (Back) is the face normal (Builder:strip)
		lampFace(p, Enum.NormalId.Back, LAMP.Head.face, nil, LAMP.Head.bright)
		table.insert(st.lamps.head, p)
	end
	for _, f in ipairs({ -0.6, 0.6 }) do
		local x = f * fEdge
		local pos = V3(x, yFront, Geometry.endZ(x, yFront, true) - 0.3)
		local dir = (CFrame.Angles(HEADLIGHT.pitch, 0, 0) * V3(0, 0, -1)).Unit
		local spot = Instance.new("SpotLight")
		spot.Face = Enum.NormalId.Front
		spot.Color, spot.Range, spot.Angle, spot.Brightness = HEADLIGHT.color, HEADLIGHT.range, HEADLIGHT.angle, HEADLIGHT.brightness
		spot.Shadows = false
		spot.Enabled = false
		spot.Parent = mount(b, "HeadLamp", CFrame.lookAt(pos, pos + dir))
		table.insert(st.lamps.spots, spot)
	end
end

-- A frame on the (planar, forward-leaning) tail face at (x, y): X axis = outward normal,
-- Y = the face's up direction, Z = along the face.
local function onTail(x, y)
	local p = V3(x, y, Geometry.endZ(x, y, false))
	local nrm = Geometry.endNormal(x, y, false)
	local up = (Vector3.yAxis - nrm * nrm:Dot(Vector3.yAxis)).Unit
	return CFrame.fromMatrix(p, nrm, up)
end

-- Rear (2026-10-20 rear sheet; the chase camera looks at it all the time). Geometry gives the
-- wide squared tail, the silver trapezoid panel and the black rear quarters / diffuser below the
-- crease. On the face: a black strip along the top edge, then ONE perfectly straight red light
-- bar across the full width, ending exactly at the body corners (two-tone: a dark red lens with
-- a thin bright line inside), the silver panel with a recessed light-grey plate carrying the
-- owner's name (Visuals.setPlate) and a small black camera pod above it, then the black diffuser with
-- four round chrome-ringed outlets in a row, a bar under them, a small reverse lens and fins
-- running back under the car. The outlets carry ExhaustFxController's anchors (feel pass
-- contract): Attachments "Exhaust1..4" (shift pops / flames) and "Thruster1..4" (BOOST
-- afterburner), +X = outward; the parts are named RearPort1..4 (its fallback).
-- 2026-11-04, the sheet 1:1: one black block across the tail standing proud of the silver corners, the red lens set in it
local REAR = { stripTop = 3.2, stripBottom = 2.96, lensTop = 3.17, lensBottom = 3.03, barH = 0.05, barY = 3.085, blockOut = -0.04, blockT = 0.1, lensOut = 0.012, -- (lens and bar a little taller: the rear shot and the daylight photo measure about 0.13 of bright red; the eleventh version's bar 0.05, was 0.085: the high rear view's line is thin; barY 3.085, was the lens's middle 3.1, in the middle of the black band)
	stripY = 2.9, plateY = 2.41, podY = 2.76, outletY = 1.74, outlets = { -1.23, -0.41, 0.41, 1.23 }, outlet = 0.3 }
local PLATE_GREY = Color3.fromRGB(196, 199, 205)

-- The back end under the light bar, from the user's references of the real car (2026-11-03: "the exshaust and back needs improving
-- too", "we have to do this back in blender", "for the exhaust pipes keep them black"; 11-04: "bottom grill in back needs to cave in",
-- "the bottom of the grill shouldnt be there", the gap "needs to aprear over left and right brake lights"): two meshes out of Blender,
-- build/tools/rear_model.py. RearDiffuser: the black band under the bar, a thin-rimmed grill set back behind the panel and leaning in,
-- four black rings in its header, dark cells far in, the corner beams, the solid plate, no tray under it. One part, SmoothPlastic, white: every shade is a vertex
-- colour, because a plain near-black part under the sun reads as one flat black shape. RearPanel (the paint's part list): the faceted
-- body-colour panel, stopping short of the corners for the slits over the brake lights, and the pale fins.
-- It keeps the old effects' anchors: invisible RearPort1..4 in the tips' mouths, X axis outward (straight back now).
-- id 0, a failed load (retry every WHEEL_RETRY s) or ReplicatedStorage.RoadsterEscape ForcePartsRear = true keep the old rear
-- of parts below (model attribute RearMode "Mesh" | "Parts"). Any change to the model: re-export, re-upload, paste the row.
do
	local ON = true
	local ROW = { id = 138972295772017, tris = 1632, center = V3(0, 1.885, 6.246), size = V3(7.2, 2.33, 1.052) } -- NC_TRC_Car_Diffuser15 (the fourteenth: the ring band set in, the rings pipes, deep fins between the cells; the thirteenth: each back corner one thin piece, the gap beside it open, grey rings; the twelfth: the plate's frame)
	-- the panel above it (rear_model.py make_panel; user: "exhaust better but what about above it too"): in the paint's part list, the
	-- finish on it; white vertices take the paint, the scoops' stay dark on every paint
	local PANEL = { id = 110433825281915, tris = 448, center = V3(0, 2.693, 6.549), size = V3(7.2, 1.054, 0.698) } -- NC_TRC_Car_Panel12 (the thirteenth: the panel the whole width again, its ends turning forward; the eleventh: upright)
	-- the nose's mouth and splitter (rear_model.py make_mouth): one part, SmoothPlastic, white, every shade a vertex colour
	local MOUTH = { id = 114647913089892, tris = 76, center = V3(0, 1.115, -7.46), size = V3(5.7, 1.39, 1.12) } -- NC_TRC_Car_Nose4
	-- where things sit round the mesh (rear_model.py: TIPS, TIP_Y, F(TIP_Y) = 7.461, TIP_OUT, LEDGE_Y). The plate stands on the
	-- ledge: 2:1 with rounded corners and no recess round it, as on the real car (user: "look at the licence plat and
	-- exshaust in the back of the referenced image"; ours was 3.4:1 in a recess)
	-- plateOut / podOut: the panel's crown stands this proud of the old face where they sit
	-- (podY 2.79, was 2.76: the eleventh version's plate frame comes up to 2.73)
	-- (thirteenth version: the reflector sits on the corner piece's thin arm, rear_model.py ARM_BOT..ARM_TOP 1.98..2.12 on its plane z = 6.37 + 0.15 (y - 1.3), its middle at
	-- y 2.05, 0.014 proud, x 2.65..3.25; it sat on the flat black plate that filled the gap until then: 2.07 / 0.68 / 0.36 / -0.12)
	RearMesh.FIT = { plateY = 2.405, podY = 2.79, reflectorY = 2.039, reflectorW = 0.6, reflectorIn = 0.25, reflectorOut = -0.036, tipY = 1.83,
		tips = { -1.32, -0.42, 0.42, 1.32 }, faceZ = 6.463, headerOff = -0.12, portZ = 6.5, plate = V3(0.02, 0.54, 1.13), plateColor = Color3.fromRGB(222, 224, 228),
		plateRim = Color3.fromRGB(128, 132, 138), canvas = Vector2.new(300, 150), plateCorner = 20, plateOut = 0, podOut = -0.015, plateLight = 0.35,
		-- eleventh version: the panel's face stands upright (rear_model.py FACE_Z 6.726, the solid plate PLATE_STAND 0.012 proud of it), so the plate's picture stands upright just behind it
		-- headerOff (fourteenth version): the ring band's plane from the frame's face (rear_model.py RECESS; -0.03 until then). The reverse lamp sits on it
		plateZ = 6.75 }
	local template, loading, retryAt, debugTemplate = nil, false, 0, nil

	local function wanted()
		if not ON or not ROW.id or ROW.id == 0 or not PANEL.id or PANEL.id == 0 or not MOUTH.id or MOUTH.id == 0 then return false end
		local folder = ReplicatedStorage:FindFirstChild("RoadsterEscape")
		return not (folder and folder:GetAttribute("ForcePartsRear") == true)
	end

	function RearMesh.prefetch()
		if debugTemplate or template or loading or not wanted() or os.clock() < retryAt then return end
		loading = true
		task.spawn(function()
			local ok, made = pcall(function()
				local options = { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic }
				return {
					Diffuser = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. tostring(ROW.id)), options),
					Panel = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. tostring(PANEL.id)), options),
					Mouth = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. tostring(MOUTH.id)), options),
				}
			end)
			if ok and made then
				template = made
			else
				retryAt = os.clock() + WHEEL_RETRY
				warn("[Visuals] rear mesh unavailable, using the rear of parts: " .. tostring(made))
			end
			loading = false
		end)
	end

	function RearMesh.ensure()
		if debugTemplate then return debugTemplate end
		if not wanted() then return nil end
		RearMesh.prefetch()
		local t0 = os.clock()
		while loading and os.clock() - t0 < 30 do
			task.wait()
		end
		return template
	end

	function RearMesh.busy()
		return loading
	end

	function RearMesh.debug(tpl)
		debugTemplate = tpl
	end

	function RearMesh.build(b, st, tpl)
		local FIT = RearMesh.FIT
		local function piece(name, template2, size, center)
			local mp = template2:Clone()
			mp.Name = name
			mp.Size = size
			mp.CFrame = CFrame.new(center)
			mp.Anchored = false
			mp.Massless = true
			mp.CanCollide = false
			mp.CanTouch = false
			mp.CanQuery = false
			mp.CastShadow = false
			mp.Transparency = 0
			mp.Parent = b.model
			weld(b.root, mp)
			b:tick()
			return mp
		end
		local mp = piece("RearDiffuser", tpl.Diffuser, tpl.DiffuserSize or ROW.size, tpl.DiffuserCenter or ROW.center)
		mp.Color = WHITE
		mp.Material = SMOOTH -- the real back's satin black, clean faces. (Metal mirrored the sky on any face seen at a grazing angle, however black its vertex colour: the lower back read as lit lines and patches; Rubber and Plastic put their grain on it, ugly on the plate)
		mp.Reflectance = 0
		-- the wall far in behind the cells, on down between the tyres: pure black, no light on it at all, so it reads as a hole and not a panel (user: "why is there a bottom grill"). rear_model.py: ZBACK, X_LOW, Y_LOW, Y_CEIL
		b:part("RearHole", V3(5.4, 1.24, 0.02), CF(0, 1.01, 5.71), Color3.new(0, 0, 0), Enum.Material.Neon, { shadow = false }) -- (right up to the cells' ceiling)
		local mouth = piece("FrontMouth", tpl.Mouth, tpl.MouthSize or MOUTH.size, tpl.MouthCenter or MOUTH.center)
		mouth.Color = WHITE
		mouth.Material = SMOOTH -- (as the back's: Metal mirrored the sky in wavy lines along its top)
		mouth.Reflectance = 0
		local panel = piece("RearPanel", tpl.Panel, tpl.PanelSize or PANEL.size, tpl.PanelCenter or PANEL.center)
		panel.Color = COLORS.Paint
		panel.Material = GROUP_STYLE.Paint.material
		panel.MaterialVariant = GROUP_STYLE.Paint.variant
		panel.Reflectance = GROUP_STYLE.Paint.reflectance
		table.insert(st.paint, panel)
		st.galaxyParts = st.galaxyParts or {}
		table.insert(st.galaxyParts, panel)
		for i, x in ipairs(FIT.tips) do
			local frame = CFrame.fromMatrix(V3(x, FIT.tipY, FIT.portZ), Vector3.zAxis, Vector3.yAxis)
			local port = b:part("RearPort" .. i, V3(0.04, 0.24, 0.24), frame, COLORS.Port, SMOOTH, { transparency = 1, shadow = false })
			for _, name in ipairs({ "Exhaust" .. i, "Thruster" .. i }) do
				local a = Instance.new("Attachment")
				a.Name = name
				a.CFrame = CF(0.04, 0, 0)
				a.Parent = port
			end
		end
	end
end

local function buildRearFace(b, st)
	local rearTpl = RearMesh.ensure()
	local FIT = RearMesh.FIT
	b.model:SetAttribute("RearMode", if rearTpl then "Mesh" else "Parts")
	local plateY = if rearTpl then FIT.plateY else REAR.plateY
	local podY = if rearTpl then FIT.podY else REAR.podY
	local tailX = function(y) return math.min(Geometry.sideX(y, G.ZTAIL), 3.2) end -- (the body's corner, whatever the fender's rear edge does outside it)
	-- black parts are dark Metal: dark SmoothPlastic mirrors the warm sky and reads olive-tan
	local black = { shadow = false, reflectance = 0.03 }
	local stripY = (REAR.stripTop + REAR.stripBottom) / 2
	b:part("RearLightBand", V3(REAR.blockT, REAR.stripTop - REAR.stripBottom, 2 * tailX(stripY) - 0.06), onTail(0, stripY) * CF(REAR.blockOut, 0, 0),
		TRIM_BLACK, METAL, black)
	-- The light bar: one perfectly straight, level line from body corner to body corner (user:
	-- "keep red light in back of car straight"). Self-lit faces on the outward +X side; braking
	-- lights the whole lens.
	local T = LAMP.Tail
	local yBar = (REAR.lensTop + REAR.lensBottom) / 2
	local lensH = REAR.lensTop - REAR.lensBottom
	local W = tailX(yBar) - 0.04 -- reaches the body corners
	local lens = b:part("RearLightLens", V3(0.03, lensH, 2 * W), onTail(0, yBar) * CF(REAR.lensOut, 0, 0), T.lens, SMOOTH, { shadow = false })
	local bar = b:part("RearLightBar", V3(0.03, REAR.barH, 2 * W - 0.04), onTail(0, REAR.barY or yBar) * CF(REAR.lensOut + 0.015, 0, 0), T.bar, SMOOTH, { shadow = false })
	table.insert(st.lamps.tail, lampFace(lens, Enum.NormalId.Right, T.lens, T.lensBrake, 1, 1))
	table.insert(st.lamps.tail, lampFace(bar, Enum.NormalId.Right, T.bar, T.barBrake, T.bright, T.brakeBright))
	-- red light onto the road behind: the bar's +X is the tail face normal (leans ~19 degrees
	-- down), so the cone never touches the car's own white tail
	table.insert(st.lamps.tailGlow, lampSpot(bar, Enum.NormalId.Right, T))
	if not rearTpl then -- (the mesh has a black band there)
		b:part("RearTrimStrip", V3(0.02, 0.025, 2 * W - 0.06), onTail(0, REAR.stripY) * CF(0.012, 0, 0),
			Color3.fromRGB(176, 180, 186), METAL, { shadow = false, reflectance = 0.25 })
	end
	-- recessed plate area (a shade darker than the paint, hairline frame; follows Paint) holding a
	-- blank light-grey plate, and a small black camera pod just above it
	st.plateTall = rearTpl ~= nil
	if not rearTpl then
		local plate = b:part("PlateRecess", V3(0.012, 0.6, 1.8), onTail(0, plateY) * CF(0.006, 0, 0), COLORS.Paint, SMOOTH,
			{ shadow = false, reflectance = 0.05 })
		table.insert(st.plateShade, plate)
		for _, e in ipairs({ { 0, 0.3, 1.82, 0.03 }, { 0, -0.3, 1.82, 0.03 }, { 0.9, 0, 0.03, 0.6 }, { -0.9, 0, 0.03, 0.6 } }) do
			local p = b:part("DoorGap", V3(0.016, e[4], e[3]), onTail(0, plateY) * CF(0.012, e[2], e[1]), COLORS.Paint, SMOOTH, { shadow = false })
			table.insert(st.gaps, p)
		end
	end
	-- with the mesh the part is clear and the SurfaceGui draws the plate, so it can have round corners
	local plateFrame = if rearTpl then CFrame.fromMatrix(V3(0, plateY, FIT.plateZ), Vector3.zAxis, Vector3.yAxis) else onTail(0, plateY) * CF(0.016, 0, 0)
	local licence = b:part("LicensePlate", if rearTpl then FIT.plate else V3(0.02, 0.44, 1.5), plateFrame, PLATE_GREY, SMOOTH,
		{ shadow = false, reflectance = 0.05, transparency = if rearTpl then 1 else nil })
	-- the owner's name, printed dark grey on the plate (user: "Player's name"; Visuals.setPlate):
	-- a light highlight a pixel under the dark letters gives a slightly embossed look
	local plateGui = Instance.new("SurfaceGui")
	plateGui.Name = "PlateText"
	plateGui.Face = Enum.NormalId.Right
	plateGui.LightInfluence = if rearTpl then FIT.plateLight else 1 -- (the tail faces away from the sun: a plate must still read)
	plateGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	plateGui.CanvasSize = if rearTpl then FIT.canvas else Vector2.new(300, 88)
	if rearTpl then
		local plateFace = Instance.new("Frame")
		plateFace.Name = "PlateFace"
		plateFace.AnchorPoint = Vector2.new(0.5, 0.5)
		plateFace.Position = UDim2.fromScale(0.5, 0.5)
		plateFace.Size = UDim2.new(1, -8, 1, -8) -- the rim fits inside the canvas
		plateFace.BackgroundColor3 = FIT.plateColor
		plateFace.BorderSizePixel = 0
		plateFace.ZIndex = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, FIT.plateCorner)
		corner.Parent = plateFace
		local rim = Instance.new("UIStroke")
		rim.Color = FIT.plateRim
		rim.Thickness = 4
		rim.Parent = plateFace
		plateFace.Parent = plateGui
	end
	st.plateText = {}
	for _, layer in ipairs({ { Color3.fromRGB(236, 238, 242), 2 }, { Color3.fromRGB(40, 42, 47), 0 } }) do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.new(0.5, 0, 0.5, layer[2])
		label.Size = UDim2.fromScale(0.9, 0.7)
		label.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
		label.TextScaled = true
		label.TextColor3 = layer[1]
		label.Text = ""
		label.Parent = plateGui
		table.insert(st.plateText, label)
	end
	plateGui.Parent = licence
	b:part("RearCamera", V3(0.07, 0.07, 0.22), onTail(0, podY) * CF(if rearTpl then FIT.podOut else 0.035, 0, 0), TRIM_BLACK, METAL, black)
	if rearTpl then
		RearMesh.build(b, st, rearTpl)
	else
		-- valance: four round outlets with chrome rims, anchors for the exhaust / boost effects
		local chrome = { shape = CYL, reflectance = 0.32, shadow = false, variant = VARIANT.Chrome }
		for i, x in ipairs(REAR.outlets) do
			local frame = onTail(x, REAR.outletY)
			-- a chrome ring: the dark port disc sits a hair proud of the rim disc (no z-fighting)
			b:part("RearPortRim" .. i, V3(0.08, REAR.outlet, REAR.outlet), frame * CF(0.02, 0, 0), Color3.fromRGB(200, 203, 208), METAL, chrome)
			local port = b:part("RearPort" .. i, V3(0.04, REAR.outlet - 0.1, REAR.outlet - 0.1), frame * CF(0.05, 0, 0), COLORS.Port, SMOOTH,
				{ shape = CYL, shadow = false })
			for _, name in ipairs({ "Exhaust" .. i, "Thruster" .. i }) do
				local a = Instance.new("Attachment")
				a.Name = name
				a.CFrame = CF(0.04, 0, 0)
				a.Parent = port
			end
		end
		b:part("ValanceBar", V3(0.05, 0.07, 4.7), onTail(0, REAR.outletY - 0.36) * CF(0.03, 0, 0), TRIM_BLACK, METAL, black)
		-- Diffuser under the tail: a black ramp rising from the flat undertray to the tail's bottom
		-- edge, with vertical fins standing on it up into the diffuser: their bottoms stay at the
		-- undertray line, so they only show inside the diffuser opening, never hang under the car.
		local zEdge = Geometry.endZ(0, 0.6, false)
		local z0, y0, y1 = zEdge - 1.15, 0.45, 0.6
		local ramp = CFrame.lookAt(V3(0, (y0 + y1) / 2, (z0 + zEdge) / 2), V3(0, y1, zEdge))
		b:part("DiffuserPlate", V3(5.0, 0.05, (V3(0, y1, zEdge) - V3(0, y0, z0)).Magnitude), ramp, TRIM_BLACK, METAL, black)
		for _, x in ipairs({ -2.4, -1.2, 0, 1.2, 2.4 }) do
			b:part("DiffuserFin", V3(0.06, 0.34, 1.0), CF(x, 0.64, zEdge - 0.5), TRIM_BLACK, METAL, black)
		end
		-- the body's tail is open below the black line (RoadsterGeometry): closed again when the mesh isn't there
		b:part("TailCover", V3(0.02, 1.2, 6.2), onTail(0, 1.6) * CF(0.002, 0, 0), TRIM_BLACK, METAL, black)
		table.insert(st.paint, b:part("TailCoverPaint", V3(0.02, 0.76, 6.4), onTail(0, 2.58) * CF(0.002, 0, 0), COLORS.Paint, SMOOTH, { shadow = false }))
	end
	-- slim red reflectors on the black rear corners, flush on the tail face (the mesh: just under the ledge, as in the photos)
	local reflectorY = if rearTpl then FIT.reflectorY else 1.3
	for _, s in ipairs({ -1, 1 }) do
		b:part("RearReflector", V3(0.02, if rearTpl then 0.028 else 0.05, if rearTpl then FIT.reflectorW else 0.5), onTail(s * (tailX(reflectorY) - (if rearTpl then FIT.reflectorIn else 0.55)), reflectorY) * CF(if rearTpl then FIT.reflectorOut else 0.012, 0, 0),
			Color3.fromRGB(118, 9, 15), SMOOTH, { shadow = false, reflectance = 0.1 })
	end
	local R = LAMP.Reverse
	-- the mesh: in the header band between the two middle tips, facing straight back
	local revAt = if rearTpl
		then CFrame.fromMatrix(V3(0, FIT.tipY, FIT.faceZ + FIT.headerOff + 0.016), Vector3.zAxis, Vector3.yAxis)
		else onTail(0, REAR.outletY + 0.3) * CF(0.03, 0, 0)
	local rev = b:part("ReverseLens", V3(0.03, if rearTpl then 0.035 else 0.07, if rearTpl then 0.26 else 0.4), revAt, R.face, SMOOTH,
		{ shadow = false })
	table.insert(st.lamps.reverse, lampFace(rev, Enum.NormalId.Right, R.face, R.on, 1, R.onBright))
	local revLight = lampSpot(rev, Enum.NormalId.Right, R)
	revLight.Enabled = false
	table.insert(st.lamps.reverseGlow, revLight)
end

-- No side mirrors (2026-10-24, user: "remove side mirrors in the model"): the small black door
-- pods (MirrorStalk / MirrorHousing / MirrorGlass on the doors) are gone; the interior rear-view
-- mirror (buildRoof) is the car's only mirror.
local FP_EYE = V3(-1.3, 3.45, 1.05) -- CameraController.FP_EYE in the car's ground frame

-- Door shut lines: hairline panel gaps a shade darker than the paint (they follow the Paint
-- colour), sitting a hair off the surface so they never z-fight. Each door is outlined by a
-- front edge, a bottom edge just above the sill crease and a rear edge leaning back at the top.
local GAP_W, GAP_T, GAP_OFF = 0.016, 0.012, 0.008 -- (0.035 wide until the photos, user: "door lines too thick": the real car's are hairlines)
-- the same outline cuts the doors out of the shell (RoadsterGeometry.DOOR)
local DOOR = { front = Geometry.DOOR.FRONT, rearBottom = Geometry.DOOR.REAR_BOTTOM, rearTop = Geometry.DOOR.REAR_TOP,
	aboveSill = Geometry.DOOR.ABOVE_SILL, bottomSegs = 5 }

local function sidePoint(side, y, z)
	return V3(side * Geometry.sideX(y, z), y, z)
end

-- Outward normal of the painted side at (y, z), by finite differences on the body surface.
local function sideNormal(side, y, z)
	local e = 0.04
	local tz = sidePoint(side, y, z + e) - sidePoint(side, y, z - e)
	local ty = sidePoint(side, y + e, z) - sidePoint(side, y - e, z)
	local n = tz:Cross(ty).Unit
	if n.X * side < 0 then n = -n end
	return n
end

local function gapSegment(b, st, a, c, n, weldTo)
	local along = c - a
	local len = along.Magnitude
	if len < 1e-3 then return end
	local u = along / len
	n = (n - u * n:Dot(u)).Unit
	local p = b:part("DoorGap", V3(GAP_T, len + 0.03, GAP_W), CFrame.fromMatrix((a + c) / 2 + n * GAP_OFF, n, u),
		COLORS.Paint, SMOOTH, { shadow = false, weldTo = weldTo })
	table.insert(st.gaps, p)
end

-- Polyline of (y, z) stations on the painted side, one gap segment per pair.
local function gapPath(b, st, side, stations)
	for i = 1, #stations - 1 do
		local s0, s1 = stations[i], stations[i + 1]
		local n = sideNormal(side, (s0[1] + s1[1]) / 2, (s0[2] + s1[2]) / 2)
		gapSegment(b, st, sidePoint(side, s0[1], s0[2]), sidePoint(side, s1[1], s1[2]), n, doorHinge(st, side))
	end
end

-- Short gap across the beltline ledge, from the shoulder ridge K up to the window bottom B.
local function gapLedge(b, st, side, z)
	local pts, ix = Geometry.profile(z)
	local K = V3(side * pts[ix.iK][1], pts[ix.iK][2], z)
	local B = V3(side * pts[ix.iB][1], pts[ix.iB][2], z)
	local along = B - K
	local n = V3(along.Y, -along.X, 0).Unit
	if n:Dot(V3(side, 1, 0)) < 0 then n = -n end
	gapSegment(b, st, K, B, n, doorHinge(st, side))
end

-- The sheet's lines on the body (2026-11-04): the door's outline as the sheet draws it, the hood's shut lines, the thin black blade ahead of the door
-- and the red reflector on the rear quarter. The splitter is in the mouth's mesh; a plain part if that isn't there.
local function buildBodyDetails(b, st)
	if not RearMesh.ensure() then
		local ySplit = Geometry.section(G.ZNOSE).ySill
		local zFace = Geometry.endZ(0, ySplit, true)
		local halfW = Geometry.sideX(ySplit + 0.02, G.ZNOSE) - 0.06
		b:part("FrontSplitter", V3(2 * halfW, 0.07, 0.42), CF(0, ySplit - 0.035, zFace + 0.03), COLORS.Splitter, SMOOTH)
	end
	-- (the mesh body has them in the panels' vertex colours, RoadsterGeometry.bakeLines: flush, thin, every paint, no parts)
	if st.mode ~= "Parts" then return end
	local C = Geometry.curves
	local function bottomY(z) return math.max(C.yD(z), Geometry.section(z).yE) end
	local TRIM = TRIM_BLACK
	for _, side in ipairs({ -1, 1 }) do
		-- front edge: from the paint's lower edge straight up to the blade, then slanting back over the shoulder to the window's bottom
		local zf0, zf1 = DOOR.front + 0.02, DOOR.front - 0.07
		gapPath(b, st, side, { { bottomY(zf0), zf0 }, { 2.2, zf1 } })
		gapPath(b, st, side, { { 2.47, zf1 + 0.03 }, { C.yBelt(-2.77), -2.77 } })
		-- rear edge: from the paint's lower edge leaning back to the crease M, then forward a little up to the window's bottom
		local z0, z1 = DOOR.rearBottom, DOOR.rearTop
		local y0, y1 = bottomY(z0), Geometry.section(z1).yM
		local zb = G.ZBP0
		gapPath(b, st, side, { { y0, z0 }, { y1, z1 }, { C.yBelt(zb), zb } })
		-- the hood's shut line
		local zh0, zh1 = G.ZNOSE + 0.1, G.ZCOWL
		local h0 = V3(side * C.xHood(zh0), C.hoodY(zh0), zh0 + 0.08 * 0.8)
		local h1 = V3(side * C.xHood(zh1), C.hoodY(zh1), zh1)
		local hn = V3(0, 1, 0)
		gapSegment(b, st, h0, h1, hn)
		-- (2026-11-05, user: "Dont have door handles": the thin black slit that stood here read as a handle: gone from the fallback body as well)
		-- the small red reflector on the line where the rear quarter's paint meets the black (the rear mesh has its own, along the beam's top edge)
		if b.model:GetAttribute("RearMode") ~= "Mesh" then
			local q0, q1 = 6.24, 6.55
			local function quarter(z)
				local y = C.yD(z) - 0.03
				return V3(side * Geometry.sideX(y, z), y, z)
			end
			local a, c = quarter(q0), quarter(q1)
			local u = (c - a).Unit
			local n = sideNormal(side, a.Y, (a.Z + c.Z) / 2)
			n = (n - u * n:Dot(u)).Unit
			b:part("QuarterReflector", V3(0.02, (c - a).Magnitude, 0.04), CFrame.fromMatrix((a + c) / 2 + n * 0.012, n, u), Color3.fromRGB(150, 14, 20), SMOOTH, { shadow = false, reflectance = 0.1 })
		end
	end
end

-- Rear wing (2026-10-21; user: "the tesla roadster wing should extend and come out of its back
-- when player has the back part ... when player gets close tto their car the wing will extend
-- out from the back", then the rear photo assets/reference/wing-flat-reference.webp: "this is the
-- wing by the way - very flat"): a flat, thin, very wide blade on two slim black swan-neck
-- uprights, endplates bending down and outward at both tips. Deployed it stands well above the
-- red light bar, about level with the top of the rear glass; stowed it lies flush on the tail
-- deck and its uprights and endplates sink into the body (hidden). Only with a wing item equipped
-- (applyCustomization: Wing shape other than "None"); the base car has a clean deck. The blade
-- and endplates take the item's finish (CosmeticFxController, names WingBlade / WingEndplate and
-- role "WingPaint"), the thin line along each endplate's lower edge WING.accent[WingFinish].
-- Everything hangs on an invisible "WingHinge" welded to the root. In the world it opens while the
-- car moves and closes flush when it stops (2026-11-06, user: "when equipped when moving it opens.
-- When stopped it closes"; CarVisualController's wingDeploy, updateWing eases it; no sound). Until
-- then it simply stood out (10-24: "dont make it pop out in game"). The garage turntable (Showroom)
-- loops it out / in through Visuals.poseWingAt, the shop's views through UI/WingLoop.
-- 2026-11-04 night, the real car's photos (user: "for the wing also make it come up and out of the car model too", "Theres no gap in the top of the car since it doesnt have a back trunk you can see
-- it like should go into the car"): with the meshes the wing IS the deck's rear and the top of the tail's sides (RoadsterGeometry.buildWingGroups): the paint has a real hole there, "DeckLid" fills it
-- with no wing item, "WingBlade" is the same mesh in the item's finish. It slides back and up a little and tips its trailing edge up, as the real one does, on two pairs of slim black rods, and
-- you look down into the open cavity ("WingWell"). No mesh: the old flat blade below, moved up the shorter tail.
local WING = {
	half = 3.1, chord = 0.9, thick = 0.06, z0 = 6.0, -- blade half-span, chord, thickness, leading edge z
	lift = 0.68, aoa = rad(-6), -- deployed: up, trailing edge up (about the leading edge)
	-- the lid: up, back, its trailing edge up (about its front edge behind the glass). 2026-11-05 (user: "even fix back wing too"), off the daylight photo from its real low camera (horizon at y 0.83): the front edge ends up at y 3.78, the trailing edge at y 3.88 in the middle, 3.83 at its corners; how far back from the rear shot and the side photos (they differ: 1.25 is between them)
	-- 2026-11-06 (user: "wing should be less out and more up too"; at 0.337 up and 1.25 back it sat low over the red light bar and the back read bent): 0.8 up, 0.45 back, 8 degrees
	meshLift = 0.8, meshBack = 0.45, meshAoa = rad(-8),
	rods = { x = 1.67, z = 6.2, spread = 0.15, w = 0.045, footX = 1.62, footY = 2.66, footZ = 5.98 }, -- each side two rods from the lid's underside down to the cavity's floor (rear shot: x 1.67; they stand on its shelf, RoadsterGeometry YF: down to the deep part between them, 1.9, they crossed in front of the lamp). Their feet stand forward, so they go in over the tail's top edge, never in front of the lamp
	upright = { x = 1.5, z = 6.5, w = 0.07, d = 0.16, neckZ = 6.7 }, -- swan necks: post at z, neck up to the blade at neckZ
	endplate = { drop = 0.56, out = 0.2, bottomZ0 = 6.06, bottomZ1 = 6.6, thick = 0.05 },
	deployTime = 1.0, stowTime = 0.9, settle = 0.035,
	color = Color3.fromRGB(40, 43, 50), -- carbon until the item's finish is applied
	accent = { default = Color3.fromRGB(255, 34, 46), Carbon = Color3.fromRGB(95, 227, 255), Gold = Color3.fromRGB(255, 196, 86) },
	accentBright = 1.6,
}

-- The two right-angle WedgeParts that make triangle (a, b, c) with `thick` behind its plane
-- (wedgeTriangle's construction): { { size, cf }, ... }.
local function wedgePair(a, bb, c, thick)
	local n = (bb - a):Cross(c - a)
	if n.Magnitude < 1e-6 then return {} end
	n = n.Unit
	local ab, bc, ca = (bb - a).Magnitude, (c - bb).Magnitude, (a - c).Magnitude
	local p0, q, r
	if ab >= bc and ab >= ca then
		p0, q, r = a, bb, c
	elseif bc >= ab and bc >= ca then
		p0, q, r = bb, c, a
	else
		p0, q, r = c, a, bb
	end
	local u = (q - p0).Unit
	local f = p0 + u * (r - p0):Dot(u)
	local up = r - f
	local h = up.Magnitude
	if h < 1e-3 then return {} end
	local yv = up / h
	local out = {}
	for _, e in ipairs({ p0, q }) do
		local leg = f - e
		local len = leg.Magnitude
		if len > 1e-3 then
			local zv = leg / len
			out[#out + 1] = { size = V3(thick, h, len), cf = CFrame.fromMatrix((e + r) / 2 - n * (thick / 2), yv:Cross(zv), yv, zv) }
		end
	end
	return out
end

local function smoothStep(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- The wing's transform (car frame) at progress p (0 stowed .. 1 deployed): it rises, then tips
-- its trailing edge up about the leading edge; settling adds a little overshoot that comes back
-- by the end of the deploy.
local function wingTransform(W, p, settling)
	local a = smoothStep(p / 0.8)
	local r = smoothStep((p - 0.3) / 0.7)
	local lift = (W.mesh and WING.meshLift or WING.lift) * a
	if settling then
		lift += WING.settle * math.sin(math.pi * math.clamp((p - 0.6) / 0.4, 0, 1))
	end
	local pivot = W.pivot
	return CF(0, lift, (W.mesh and WING.meshBack or 0) * a) * CF(pivot) * CFrame.Angles((W.mesh and WING.meshAoa or WING.aoa) * r, 0, 0) * CF(-pivot)
end

-- Visibility: the blade lies on the deck whenever the wing is on (or still folding away after
-- the item came off); uprights, endplates and their accent lines only while it is off the deck.
local function showWing(W, p)
	-- (W.fixed, 2026-11-13: an event's fixed wing stands in its place, WING.fixed: nothing of the deck wing shows, whatever pose is asked for)
	local blade = (W.active or p > 0) and not W.fixed
	local out = p > 0 and not W.fixed
	if blade ~= W.bladeShown then
		W.bladeShown = blade
		for _, part in ipairs(W.blade) do
			part.Transparency = blade and 0 or 1
		end
		if W.deck then W.deck.Transparency = blade and 1 or 0 end
	end
	if out ~= W.shown then
		W.shown = out
		for _, part in ipairs(W.fittings) do
			part.Transparency = out and 0 or 1
		end
		for _, a in ipairs(W.accent) do
			for _, face in ipairs(a.faces) do
				face.gui.Enabled = out
			end
		end
	end
end

local function poseWing(W, p, settling)
	W.weld.C0 = wingTransform(W, p, settling) * W.base
	showWing(W, p)
end

-- How far out a wing request stands: true or nil (displays) all the way, false in, a number (fourteenth version: CarVisualController's share by the car's speed) that share.
-- (A field of WING: Visuals' top level is at Luau's limit of 200 locals.)
function WING.amountOf(v)
	if v == false then return 0 end
	if type(v) == "number" then return math.clamp(v, 0, 1) end
	return 1
end

function RearMesh.buildWing(b, st, blade, underside, well, hole) -- (in a table: Visuals' top level is at Luau's limit of 200 locals)
	-- the lid's own place on the deck: its front edge at the centre line
	local z0 = Geometry.wingFrontZ()
	local pivot = V3(0, Geometry.edgeY(0, z0), z0)
	local hinge = b:part("WingHinge", V3(0.1, 0.1, 0.1), CF(pivot), WHITE, SMOOTH, { transparency = 1, shadow = false })
	local w = hinge:FindFirstChildOfClass("Weld")
	local W = {
		hinge = hinge, weld = w, base = w.C0, pivot = pivot, mesh = true,
		t = 0, want = 0, shown = true, bladeShown = true, active = false,
		blade = {}, fittings = {}, accent = {},
	}
	st.wing = W
	local function role(p)
		p:SetAttribute("CosmeticRole", "WingPaint")
		return p
	end
	local function piece(name, info, parentWeld)
		local mp = info.template:Clone()
		mp.Name = name
		mp.Anchored, mp.Massless, mp.CanCollide, mp.CanTouch, mp.CanQuery = false, true, false, false, false
		mp.CastShadow = false
		mp.Transparency = 0
		mp.CFrame = CF(info.center)
		mp.Parent = b.model
		weld(parentWeld, mp)
		b:tick()
		return mp
	end
	local lid = role(piece("WingBlade", blade, hinge))
	lid.Color, lid.Material, lid.MaterialVariant, lid.Reflectance = WING.color, METAL, VARIANT.Carbon, 0.08
	W.blade[1] = lid
	local below = piece("WingUnder", underside, hinge)
	below.Color, below.Material, below.MaterialVariant, below.Reflectance = WHITE, SMOOTH, "", 0
	W.blade[2] = below
	-- no wing item: the same mesh shut, wearing the car's paint, so the deck is whole
	local deck = piece("DeckLid", blade, b.root)
	deck.Color, deck.Material, deck.MaterialVariant, deck.Reflectance = COLORS.Paint, GROUP_STYLE.Paint.material, GROUP_STYLE.Paint.variant, GROUP_STYLE.Paint.reflectance
	deck.CastShadow = true
	table.insert(st.paint, deck)
	st.galaxyParts = st.galaxyParts or {}
	table.insert(st.galaxyParts, deck)
	W.deck = deck
	local base = piece("WingWell", well, b.root)
	base.Color, base.Material, base.MaterialVariant, base.Reflectance = WHITE, SMOOTH, "", 0 -- (Metal mirrored the sky grey at a grazing angle; Plastic shows its grain)
	-- the floor and the back of the cavity: pure black, no light on it, so it reads as going into the car (any lit material reads as a shelf just under the deck)
	local pit = piece("WingHole", hole, b.root)
	pit.Color, pit.Material, pit.MaterialVariant, pit.Reflectance = Color3.new(0, 0, 0), NEON, "", 0
	-- two pairs of slim black rods from the lid's underside down to the cavity's floor. They're in the lid's frame, so their feet are worked out from the lid's raised pose
	local R = WING.rods
	local up = wingTransform(W, 1, false)
	for _, side in ipairs({ -1, 1 }) do
		local topAt = V3(side * R.x, Geometry.edgeY(R.x, R.z) - 0.05, R.z)
		for _, dz in ipairs({ -R.spread, R.spread }) do
			local foot = up:Inverse() * V3(side * R.footX, R.footY, R.footZ + dz)
			local mid = (topAt + foot) / 2
			local len = (topAt - foot).Magnitude
			W.fittings[#W.fittings + 1] = b:part("WingUpright", V3(R.w, R.w, len), CFrame.lookAt(mid, topAt), TRIM_BLACK, METAL, { reflectance = 0.04, weldTo = hinge, shadow = false })
		end
	end
	-- the thin accent line along each flap's lower edge (the item's colour; self-lit, no Neon)
	local topEnd = Geometry.wingEdge()
	for _, side in ipairs({ -1, 1 }) do
		for i, seg in ipairs({ { topEnd.a, topEnd.k }, { topEnd.k, topEnd.c } }) do
			local a = V3(side * seg[1].X, seg[1].Y, seg[1].Z)
			local c = V3(side * seg[2].X, seg[2].Y, seg[2].Z)
			-- a little short of the flap's two outer corners; the two pieces meet at the kink
			if i == 1 then a = a:Lerp(c, 0.04) else c = c:Lerp(a, 0.04) end
			local along = (c - a).Unit
			local out = V3(side, 0.4, 0).Unit
			out = (out - along * out:Dot(along)).Unit
			local up = out:Cross(along).Unit
			if up.Y < 0 then up = -up end
			local p = b:part("WingAccent", V3(0.012, 0.012, (c - a).Magnitude), CFrame.fromMatrix((a + c) / 2 - up * 0.026, out, up), WING.accent.default, SMOOTH, { shadow = false, weldTo = hinge })
			W.fittings[#W.fittings + 1] = p
			W.accent[#W.accent + 1] = { part = p, faces = {
				lampFace(p, Enum.NormalId.Right, WING.accent.default, nil, WING.accentBright),
				lampFace(p, Enum.NormalId.Bottom, WING.accent.default, nil, WING.accentBright),
			} }
		end
	end
	W.accentColor = WING.accent.default
	poseWing(W, 0, false)
end

local function buildWing(b, st)
	if meshTemplates and meshTemplates.WingBlade and meshTemplates.WingUnder and meshTemplates.WingWell and meshTemplates.WingHole then
		return RearMesh.buildWing(b, st, meshTemplates.WingBlade, meshTemplates.WingUnder, meshTemplates.WingWell, meshTemplates.WingHole)
	end
	-- stowed: the blade's underside just clears the highest point of the deck under it
	local zs = { WING.z0, WING.z0 + WING.chord / 2, WING.z0 + WING.chord }
	local yDeck = -math.huge
	for _, z in ipairs(zs) do
		for _, x in ipairs({ 0, 0.8, 1.6, 2.4, 2.8, 3.2, WING.half }) do
			yDeck = math.max(yDeck, Geometry.edgeY(x, z))
		end
	end
	local y0 = yDeck + 0.01 -- blade underside, stowed
	local pivot = V3(0, y0 + WING.thick / 2, WING.z0)
	local hinge = b:part("WingHinge", V3(0.1, 0.1, 0.1), CF(pivot), WHITE, SMOOTH, { transparency = 1, shadow = false })
	local w = hinge:FindFirstChildOfClass("Weld")
	local W = {
		hinge = hinge, weld = w, base = w.C0, pivot = pivot,
		t = 0, want = 0, shown = true, bladeShown = true, active = false,
		blade = {}, fittings = {}, accent = {},
	}
	st.wing = W
	-- no wing part casts a shadow (2026-10-31, user: "fix shadow coming from wing not sure if its causing lag but
	-- make it more consistent on model"): the thin blade floating just over the white deck drew a grainy,
	-- speckled band across it that crawled as the car moved, from 17 small casters (blade, lip, 8 endplate
	-- wedges, 6 upright pieces); like the other thin trim (lamps, mirrors, the cabin), none now
	local finish = { reflectance = 0.08, weldTo = hinge, variant = VARIANT.Carbon, shadow = false }
	local function role(p)
		p:SetAttribute("CosmeticRole", "WingPaint")
		return p
	end
	local function bladePart(p)
		W.blade[#W.blade + 1] = p
		return p
	end
	local function fitting(p)
		W.fittings[#W.fittings + 1] = p
		return p
	end
	-- blade: a flat plate with a rounded leading edge and a small lip at the trailing edge
	local mid = V3(0, y0 + WING.thick / 2, WING.z0 + WING.chord / 2)
	bladePart(role(b:part("WingBlade", V3(2 * WING.half, WING.thick, WING.chord - 0.04), CF(mid + V3(0, 0, 0.02)), WING.color, METAL, finish)))
	bladePart(role(b:part("WingBlade", V3(2 * WING.half, WING.thick + 0.02, WING.thick + 0.02), CF(V3(0, mid.Y, WING.z0 + 0.03)),
		WING.color, METAL, { shape = CYL, reflectance = 0.08, weldTo = hinge, variant = VARIANT.Carbon, shadow = false })))
	bladePart(role(b:part("WingLip", V3(2 * WING.half - 0.04, 0.03, 0.03), CF(V3(0, y0 + WING.thick + 0.012, WING.z0 + WING.chord - 0.03)), WING.color, METAL,
		{ reflectance = 0.08, weldTo = hinge, shadow = false })))
	-- endplates: trapezoids down and outward from the blade tips (two WedgeParts per triangle)
	local E = WING.endplate
	for _, side in ipairs({ -1, 1 }) do
		local x = side * (WING.half - E.thick / 2)
		local topF, topR = V3(x, y0 + WING.thick, WING.z0), V3(x, y0 + WING.thick, WING.z0 + WING.chord)
		local botF = V3(x + side * E.out, y0 - E.drop, E.bottomZ0)
		local botR = V3(x + side * E.out, y0 - E.drop, E.bottomZ1)
		for _, tri in ipairs({ { topF, topR, botR }, { topF, botR, botF } }) do
			for _, wp in ipairs(wedgePair(tri[1], tri[2], tri[3], E.thick)) do
				fitting(role(b:part("WingEndplate", wp.size, wp.cf, WING.color, METAL, { class = "WedgePart", reflectance = 0.08, weldTo = hinge, shadow = false })))
			end
		end
		-- the accent line along the endplate's lower edge (self-lit, no Neon)
		local along = (botR - botF).Unit
		local out = V3(side, 0, 0)
		local up = out:Cross(along).Unit
		if up.Y < 0 then up = -up end
		local p = fitting(b:part("WingAccent", V3(0.05, 0.05, (botR - botF).Magnitude), CFrame.fromMatrix((botF + botR) / 2 + V3(0, 0.02, 0), out, up),
			WING.accent.default, SMOOTH, { shadow = false, weldTo = hinge }))
		W.accent[#W.accent + 1] = { part = p, faces = {
			lampFace(p, Enum.NormalId.Right, WING.accent.default, nil, WING.accentBright),
			lampFace(p, Enum.NormalId.Bottom, WING.accent.default, nil, WING.accentBright),
		} }
	end
	W.accentColor = WING.accent.default
	-- swan-neck uprights: a slim black post rising out of the deck, curving back up to the blade's
	-- underside (stowed, the post sits down inside the body under the blade)
	local U = WING.upright
	for _, side in ipairs({ -1, 1 }) do
		local x = side * U.x
		local neckTop = V3(x, y0, U.neckZ)
		local bend = V3(x, y0 + WING.lift * 0.05 - 0.22, U.z)
		local foot = V3(x, y0 - WING.lift - 0.2, U.z) -- below the deck surface when deployed
		fitting(b:part("WingUpright", V3(U.w, (bend - foot).Magnitude, U.d), CF((bend + foot) / 2), TRIM_BLACK, METAL,
			{ reflectance = 0.04, weldTo = hinge, shadow = false }))
		local nl = (neckTop - bend).Magnitude
		fitting(b:part("WingUpright", V3(U.w, nl + 0.04, U.d * 0.8), CFrame.lookAt((bend + neckTop) / 2, neckTop) * CFrame.Angles(rad(90), 0, 0),
			TRIM_BLACK, METAL, { reflectance = 0.04, weldTo = hinge, shadow = false }))
		fitting(b:part("WingUpright", V3(U.w + 0.04, 0.03, 0.26), CF(V3(x, y0 - 0.015, U.neckZ - 0.06)), TRIM_BLACK, METAL,
			{ reflectance = 0.04, weldTo = hinge, shadow = false }))
	end
	poseWing(W, 0, false)
end

-- The accent colour for the wing item's finish, and the wing on / off (a wing item equipped).
-- The pose snaps at once (no easing anywhere but the turntable loop, which owns it while held).
local function setWingLook(st, active, finish)
	local W = st.wing
	if not W then return end
	if W.mesh then
		-- the whole lid wears the finish (CosmeticFxController sets its colour and material): the old blade's weave made a gold lid read black; Track is the body's own paint
		W.blade[1].MaterialVariant = finish == "Track" and VARIANT.Paint or ""
	end
	local color = WING.accent[finish] or WING.accent.default
	if color ~= W.accentColor then
		W.accentColor = color
		for _, a in ipairs(W.accent) do
			a.part.Color = color
			for _, face in ipairs(a.faces) do
				face.fill.BackgroundColor3 = color
			end
		end
	end
	if active ~= W.active then
		W.active = active
		if W.held then
			showWing(W, W.t) -- the turntable loop owns the pose; just show / hide the blade
		else
			local deploy = W.override
			if deploy == nil then
				deploy = W.lastDeploy
			end
			local want = if active then WING.amountOf(deploy) else 0
			W.t, W.want = want, want
			poseWing(W, want, false)
		end
	end
end

-- Per frame (Visuals.animate): out while the wing is on and info.wingDeploy is not false (or
-- Visuals.setWing's override says so). It eases out over WING.deployTime and back in over
-- WING.stowTime (2026-11-06, user: "when equipped when moving it opens. When stopped it closes";
-- CarVisualController decides from the car's speed; until then it snapped out and stayed, 10-24:
-- "dont make it pop out in game"). No sound. A turntable loop (W.held, Visuals.poseWingAt) is left alone.
-- Fourteenth version (user: "when car slows down the wing should go down too"): info.wingDeploy may be a share, 0 .. 1 (CarVisualController: by the car's speed), and
-- the wing eases to that pose at the same pace; the small overshoot only on the way all the way out.
local function updateWing(st, info, dt)
	local W = st.wing
	if not W then return end
	W.lastDeploy = info.wingDeploy
	if W.held then return end
	local want = 0
	if W.active then
		local deploy = W.override
		if deploy == nil then
			deploy = info.wingDeploy
		end
		want = WING.amountOf(deploy)
	end
	W.want = want
	if W.t ~= want then
		if want > W.t then
			W.t = math.min(want, W.t + (dt or 0) / WING.deployTime)
		else
			W.t = math.max(want, W.t - (dt or 0) / WING.stowTime)
		end
		poseWing(W, W.t, want >= 1)
	end
end

-- An event's FIXED wing (2026-11-13: the ADMIN WING, the MONEY RUN's shared prize; as the Roadster's Visuals): a wing row whose
-- `shape` is one of Shared/EventCosmetics' Wings (its numbers and its build are there, for both bodies). It never stows: its own
-- parts, welded to the root, stand on the deck as they are, and the deck wing (here the lid: the deck stays whole and shut under
-- it) stays in and hidden meanwhile (applyCustomization). Built the first time this car wears it, removed when it wears another
-- wing or none. Returns the shape while it is up, else nil. (A field of WING: this chunk is at Luau's limit of 200 locals.)
function WING.fixed(st, model, wingId, finish, Config)
	local kit = GALAXY.event
	local shape = if kit and kit.wingShape then kit.wingShape(wingId, finish, Config) else nil
	local F = st.fixedWing
	if F and F.shape ~= shape then
		for _, p in ipairs(F.parts) do p:Destroy() end
		st.fixedWing = nil
		F = nil
	end
	if shape and not F then
		local ok, parts = pcall(kit.buildWing, shape, "V2", model, st.root, Geometry.edgeY)
		if not ok or type(parts) ~= "table" then
			warn("[VisualsV2] event wing:", parts)
			return nil
		end
		st.fixedWing = { shape = shape, parts = parts }
	end
	return shape
end

-- Rocket jets: four nozzles under the sills, just behind the front wheels and just ahead of
-- the rear wheels, firing straight down relative to the body. While flying each shows a
-- white-hot glow (BoostColor tint), a widening vapor column that reaches the road at any
-- height (Visuals.animate moves its ground attachment) and vapor puffs; near the ground a
-- floor puff spreads out. Order: front-left, front-right, rear-left, rear-right.
local JET_EXIT_Y = 0.46 -- (0.2, then 0.32: the nozzles hung under the new body's sill, seen from the side)
-- (thirteenth version, 2026-11-06: x 3.0 -> 2.85. The user: "i see clipping on the side of the car": since the twelfth set the black band in under the white edge, its
-- face is at x 3.15 at the nozzles' height and the nozzles, 0.42 across, reached 3.21: a grey box poked out of the band behind each front wheel and ahead of each rear one)
local JET_SPOTS = { { -2.85, -2.95 }, { 2.85, -2.95 }, { -2.85, 3.15 }, { 2.85, 3.15 } }
local JET_CORE_Y = JET_EXIT_Y - 0.25
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

local function buildJets(b, st, spots)
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	for i, spot in ipairs(spots or JET_SPOTS) do
		local x, z = spot[1], spot[2]
		b:part("RocketNozzle" .. i, V3(0.28, 0.42, 0.42), CF(x, JET_EXIT_Y + 0.14, z) * upright, COLORS.Nozzle, METAL, { shape = CYL })
		-- no Neon (user): the hot exit disc is a self-lit round face looking down (the disc's -X
		-- face), the core a translucent plastic ball lit by the jet's PointLight
		local glow = b:part("RocketGlow" .. i, V3(0.02, 0.32, 0.32), CF(x, JET_EXIT_Y - 0.01, z) * upright, WHITE, SMOOTH,
			{ shape = CYL, transparency = 1, shadow = false })
		local glowGui = Instance.new("SurfaceGui")
		glowGui.Name = "JetGlow"
		glowGui.Face = Enum.NormalId.Left
		glowGui.LightInfluence = 0
		glowGui.Brightness = 1.6
		glowGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		glowGui.CanvasSize = Vector2.new(32, 32)
		glowGui.Enabled = false
		local glowFill = Instance.new("Frame")
		glowFill.BorderSizePixel = 0
		glowFill.Size = UDim2.fromScale(1, 1)
		glowFill.BackgroundColor3 = WHITE
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = glowFill
		glowFill.Parent = glowGui
		glowGui.Parent = glow
		local core = b:part("RocketCore" .. i, V3(0.36, 0.5, 0.36), CF(x, JET_CORE_Y, z), WHITE, SMOOTH, { transparency = 1, shadow = false })
		local coreMesh = sphereMesh(core)
		local top = Instance.new("Attachment")
		top.Name = "JetTop"
		top.Position = V3(0, JET_EXIT_Y - JET_CORE_Y, 0)
		top.Parent = core
		local ground = Instance.new("Attachment")
		ground.Name = "JetGround"
		ground.Position = V3(0, -0.3 - JET_CORE_Y, 0)
		ground.Parent = core
		-- Separate point just above the road for the floor puff and the glow pool.
		local floorAt = Instance.new("Attachment")
		floorAt.Name = "JetFloor"
		floorAt.Position = V3(0, 0.12 - JET_CORE_Y, 0)
		floorAt.Parent = core
		local beams = {}
		-- {width at nozzle, texture length, texture speed, base transparency}
		for k, spec in ipairs({ { 0.95, 2.6, 1.1, 0.12 }, { 0.65, 1.9, 1.7, 0.28 } }) do
			local beam = Instance.new("Beam")
			beam.Name = "VaporColumn" .. k
			beam.Attachment0 = top
			beam.Attachment1 = ground
			beam.Texture = SMOKE_TEX
			beam.TextureMode = Enum.TextureMode.Wrap
			beam.TextureLength = spec[2]
			beam.TextureSpeed = spec[3]
			beam.LightEmission = 0.12
			beam.LightInfluence = 0.85
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Width0 = spec[1]
			beam.Width1 = 1.2
			beam.Transparency = NumberSequence.new({ kp(0, spec[4]), kp(0.35, 0.28 + spec[4]), kp(0.85, 0.55), kp(1, 0.92) })
			beam.Enabled = false
			beam.Parent = core
			beams[k] = beam
		end
		-- The light rides on the column's ground end: a glow pool where the vapor hits the road.
		local light = Instance.new("PointLight")
		light.Name = "JetLight"
		light.Range = 9
		light.Brightness = 1.2
		light.Shadows = false
		light.Enabled = false
		light.Parent = floorAt
		local puffs = Instance.new("ParticleEmitter")
		puffs.Name = "JetPuffs"
		puffs.Texture = SMOKE_TEX
		puffs.EmissionDirection = Enum.NormalId.Bottom
		puffs.LockedToPart = true
		puffs.LightEmission = 0.1
		puffs.LightInfluence = 0.85
		puffs.Size = NumberSequence.new({ kp(0, 0.7), kp(1, 2.6) })
		puffs.Transparency = NumberSequence.new({ kp(0, 0.3), kp(1, 1) })
		puffs.Lifetime = NumberRange.new(0.4, 0.75)
		puffs.Speed = NumberRange.new(9, 13)
		puffs.SpreadAngle = Vector2.new(6, 6)
		puffs.Rate = 20
		puffs.Enabled = false
		puffs.Parent = core
		local floor = Instance.new("ParticleEmitter")
		floor.Name = "JetFloorPuff"
		floor.Texture = SMOKE_TEX
		floor.EmissionDirection = Enum.NormalId.Top
		floor.Color = ColorSequence.new(COLORS.VaporEnd)
		floor.LightInfluence = 0.85
		floor.Size = NumberSequence.new({ kp(0, 1.0), kp(1, 3.6) })
		floor.Transparency = NumberSequence.new({ kp(0, 0.35), kp(1, 1) })
		floor.Lifetime = NumberRange.new(0.6, 1.1)
		floor.Speed = NumberRange.new(3, 7)
		floor.SpreadAngle = Vector2.new(80, 80)
		floor.Drag = 2.5
		floor.Acceleration = V3(0, 1.2, 0)
		floor.Rate = 0
		floor.Enabled = false
		floor.Parent = floorAt
		st.jets[i] = {
			glow = glow, glowGui = glowGui, glowFill = glowFill, core = core, coreMesh = coreMesh, ground = ground,
			floorAt = floorAt, beams = beams, light = light, puffs = puffs, floor = floor,
		}
		-- Offset relative to ChassisRoot: at the nozzle exit, LookVector pointing down.
		st.nozzles[i] = CFrame.fromMatrix(V3(x, JET_EXIT_Y, z), Vector3.xAxis, V3(0, 0, -1), Vector3.yAxis)
	end
end

-- BoostColor tints the white-hot nozzle and the top of the vapor column only.
tintJets = function(st, boost)
	local tint = boost:Lerp(WHITE, 0.45)
	local column = ColorSequence.new({
		ColorSequenceKeypoint.new(0, tint),
		ColorSequenceKeypoint.new(0.4, COLORS.Vapor),
		ColorSequenceKeypoint.new(1, COLORS.VaporEnd),
	})
	for _, j in ipairs(st.jets) do
		j.glow.Color = boost:Lerp(WHITE, 0.75)
		j.glowFill.BackgroundColor3 = boost:Lerp(WHITE, 0.75)
		j.core.Color = boost:Lerp(WHITE, 0.6)
		j.light.Color = boost:Lerp(WHITE, 0.4)
		for _, beam in ipairs(j.beams) do beam.Color = column end
		j.puffs.Color = ColorSequence.new(tint, COLORS.Vapor)
	end
end

-- Interior (2026-10-21 interior sheet, user: "interior make look like image"; the sheet is not
-- saved as a file): two seats, a thin low alcantara dash with a carbon accent strip, a large
-- angled centre touchscreen floating on a stalk in a piano-black bezel, a long centre console
-- with a carbon top that flows down from the screen, red ambient light lines (dash edge,
-- console, doors), a yoke (buildYoke, refined 2026-10-24 toward the real yoke), dark metal
-- pedals, door panels (alcantara upper, red light line, piano-black panel, armrest, speaker) and,
-- seen only from inside, an alcantara headliner with a centre spine and the rear-view mirror
-- (buildRoof). Materials: alcantara = dark grey SmoothPlastic (the built-in Fabric
-- speckles on dark colours), smooth leather = Leather, carbon = RE_Carbon, piano black = glossy
-- SmoothPlastic, anodized metal = Metal. The light lines are self-lit faces (LightInfluence 0,
-- no Neon); one small red PointLight under the console glows on the floor at night.
local CABIN = {
	alcantara = Color3.fromRGB(38, 39, 42), suede = Color3.fromRGB(26, 26, 28),
	leather = Color3.fromRGB(22, 22, 24), white = Color3.fromRGB(232, 232, 228),
	carbon = Color3.fromRGB(30, 31, 34), piano = Color3.fromRGB(8, 9, 12),
	anodized = Color3.fromRGB(58, 60, 65), pedal = Color3.fromRGB(44, 46, 50),
	glowLens = Color3.fromRGB(60, 6, 10), glow = Color3.fromRGB(255, 34, 46), glowBright = 1.5,
	glowLight = { color = Color3.fromRGB(255, 30, 42), range = 1.5, brightness = 0.35 },
}
local CHROME_OPTS = { shadow = false, reflectance = 0.35, variant = VARIANT.Chrome }
local CARBON_OPTS = { shadow = false, reflectance = 0.08, variant = VARIANT.Carbon }
local PIANO_OPTS = { shadow = false, reflectance = 0.06 }
local ANOD_OPTS = { shadow = false, reflectance = 0.06 }

-- The front seats follow the occupant's posture in game for a standard R15 body (seat Recline
-- in VehicleService, CharacterService sits the hips down on the cushion, DriverPoseController
-- lays the thighs forward): hip joint at (hipY, hipZ), torso leaning back `recline`.
-- 2026-10-21 (user: "player model in car looks really strange but it needs to be a little lower
-- without clipping under car or sides, and also more upright"): 18 degrees (was 32), the
-- cushion and the cabin floor 0.2 lower, the seat moved to where the seated hips really are.
local SEAT = { x = 1.3, recline = rad(18), hipY = 1.35, hipZ = 0.75 }

-- A frame on the front seat back: t studs up the torso line from the hip joint, off studs
-- behind it (the occupant's back is ~0.5 behind that line); Y runs up the back, -Z faces forward.
local function seatBackCF(x, t, off)
	local R = SEAT.recline
	return CF(x, SEAT.hipY + t * cos(R) - off * sin(R), SEAT.hipZ + t * sin(R) + off * cos(R)) * CFrame.Angles(R, 0, 0)
end

-- A cylinder between two points (Shape Cylinder runs along its X axis).
local function cylinder(b, name, a, c, d, color, material, opts)
	local o = table.clone(opts or {})
	o.shape = CYL
	return b:part(name, V3((c - a).Magnitude, d, d), CFrame.lookAt((a + c) / 2, c) * CFrame.Angles(0, rad(90), 0), color, material, o)
end

-- A thin red light line: a dark lens with a self-lit face toward the cabin.
local function glowLine(b, name, size, cf, face, opts)
	local o = table.clone(opts or {})
	o.shadow = false
	local p = b:part(name, size, cf, CABIN.glowLens, SMOOTH, o)
	local lamp = lampFace(p, face, CABIN.glow, nil, CABIN.glowBright)
	return p, lamp
end

-- A door's light line, kept in st.doorLines: applyCustomization lights them in the paint's colour.
local function doorLine(b, st, size, cf, face, opts)
	local p, lf = glowLine(b, "DoorAmbient", size, cf, face, opts)
	st.doorLines = st.doorLines or {}
	table.insert(st.doorLines, { part = p, fill = lf.fill })
	return p
end

-- Static screens ("Display" SurfaceGui on the part's Back face, toward the seats), drawn once
-- and lit by LightInfluence 0: the cluster shows P and 0, the centre screen the sheet's red UI
-- with the car seen from above. In first person your own car's screens are drawn live by
-- CockpitScreenController, which hides these.
local SCREEN_BG, SCREEN_TEXT = Color3.fromRGB(12, 13, 15), Color3.fromRGB(150, 156, 166)
local SCREEN_RED, SCREEN_RED_DIM = Color3.fromRGB(232, 44, 56), Color3.fromRGB(92, 20, 26)
local function staticScreen(part, canvas, cluster)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Display"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = canvas
	gui.LightInfluence = 0
	gui.Brightness = 1
	local function box(x, y, w, h, color, round)
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = color
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(w, h)
		if round then
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, round)
			c.Parent = f
		end
		f.Parent = gui
		return f
	end
	local function text(x, y, w, h, s, size, color, align)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromOffset(x, y)
		t.Size = UDim2.fromOffset(w, h)
		t.Font = Enum.Font.GothamBold
		t.Text = s
		t.TextSize = size
		t.TextColor3 = color or SCREEN_TEXT
		t.TextXAlignment = align or Enum.TextXAlignment.Left
		t.Parent = gui
	end
	box(0, 0, canvas.X, canvas.Y, SCREEN_BG)
	if cluster then
		text(24, 0, 140, canvas.Y, "P", 64)
		text(170, 0, 260, canvas.Y, "0", 96, nil, Enum.TextXAlignment.Center)
	else
		local W, H = canvas.X, canvas.Y
		-- a dark header with a red line under it
		box(0, 0, W, 40, Color3.fromRGB(18, 19, 22))
		box(0, 40, W, 3, SCREEN_RED)
		text(W - 252, 6, 230, 28, "P   R   N   D", 20, nil, Enum.TextXAlignment.Right)
		-- the car from above, nose to the right: wheels, silver body, dark glass, light bars
		local cx, cy = 250, math.floor(43 + (H - 43) / 2)
		for _, wx in ipairs({ -78, 74 }) do
			for _, wy in ipairs({ -66, 50 }) do
				box(cx + wx, cy + wy, 40, 16, Color3.fromRGB(28, 29, 32), 4)
			end
		end
		box(cx - 120, cy - 54, 240, 108, Color3.fromRGB(196, 200, 208), 30)
		box(cx - 46, cy - 38, 104, 76, Color3.fromRGB(34, 26, 24), 18)
		box(cx - 124, cy - 46, 6, 92, SCREEN_RED, 3)
		box(cx + 116, cy - 44, 5, 88, Color3.fromRGB(240, 242, 246), 2)
		-- red telemetry on the right
		text(500, 64, 260, 90, "0", 84, Color3.fromRGB(232, 235, 239))
		text(504, 154, 120, 22, "MPH", 16)
		for i, fill in ipairs({ 0.82, 0.56, 0.34 }) do
			local y = 150 + i * 50
			box(500, y, 260, 8, SCREEN_RED_DIM, 4)
			box(500, y, math.floor(260 * fill), 8, SCREEN_RED, 4)
		end
	end
	gui.Parent = part
	-- a faint glow from the screen into the cabin
	local glow = Instance.new("SurfaceLight")
	glow.Face = Enum.NormalId.Back
	glow.Color = Color3.fromRGB(255, 196, 200)
	glow.Brightness = 0.15
	glow.Range = 3.5
	glow.Angle = 110
	glow.Shadows = false
	glow.Parent = part
end

-- Centre screen (part "CenterScreen", display = Back face; 1.5 x 0.726 keeps
-- CockpitScreenController's 800 x 387 canvas) in a piano-black bezel, floating on a stalk that
-- comes up out of the console (stalkTo).
local function buildCenterScreen(b, screenCF, size, stalkTo)
	b:part("ScreenBezel", size + V3(0.08, 0.08, 0.012), screenCF * CF(0, 0, -0.028), CABIN.piano, METAL, PIANO_OPTS)
	local screen = b:part("CenterScreen", size, screenCF, COLORS.Screen, GLASS, { shadow = false, reflectance = 0.12 })
	staticScreen(screen, Vector2.new(800, math.floor(800 * size.Y / size.X + 0.5)), false)
	b:rod("ScreenStalk", screenCF * V3(0, -size.Y * 0.12, -0.06), stalkTo, 0.09, CABIN.anodized, METAL, ANOD_OPTS)
	return screen
end


-- Yoke (interior sheet, 2026-10-21): a hexagonal dark-leather airbag hub, white smooth-leather
-- grips (rounded, dark leather inner faces), chrome spokes with button pods, paddles behind.
-- Back to this original since 2026-10-25 (user: "turn it to how it was from when we first
-- started"): the 10-24 refinement (alcantara grips with dark tops, a black shield pad on a thick
-- hub with a champagne ring, champagne accents) and a white-and-black recolour of it are gone (the
-- original is in backups\2026-10-24-headliner\Visuals.lua). Grips at x +-0.43, corners at y 0.255
-- / -0.27: the first-person framing, the hands (DriverPose aims at the grips) and the steer
-- animation rely on them.
-- Yoke frame: x right, y up, +z toward the driver. It turns with the steering: every Yoke*
-- part's weld is kept so animate() spins them.
local YOKE = { chrome = Color3.fromRGB(196, 199, 204) } -- (also the mirror's triangle edges)
local function buildYoke(b, st, yoke)
	local opts = { shadow = false }
	local function at(x, y, z)
		return (yoke * CF(x, y, z or 0)).Position
	end
	for _, a in ipairs({ 0, 60, 120 }) do
		b:part("YokeHub", V3(0.17, 0.3, 0.08), yoke * CFrame.Angles(0, 0, rad(a)), CABIN.leather, SMOOTH, opts)
	end
	for _, s in ipairs({ -1, 1 }) do
		-- the grip: a rounded bar bowed outward, its ends turning in at top and bottom
		local top, bottom = at(s * 0.425, 0.18), at(s * 0.43, -0.2)
		local grip = { shadow = false, reflectance = 0.04 }
		b:part("YokeGrip", V3(0.4, 0.13, 0.13), yoke * CF(s * 0.43, -0.01, 0) * CFrame.Angles(0, 0, rad(90 - 4 * s)), CABIN.white, SMOOTH,
			{ shape = CYL, shadow = false, reflectance = 0.04 })
		cylinder(b, "YokeGrip", top, at(s * 0.3, 0.255), 0.12, CABIN.white, SMOOTH, grip)
		cylinder(b, "YokeGrip", bottom, at(s * 0.31, -0.27), 0.12, CABIN.white, SMOOTH, grip)
		for _, p in ipairs({ top, bottom }) do
			b:part("YokeGrip", V3(0.13, 0.13, 0.13), CF(p), CABIN.white, SMOOTH, { shape = BALL, shadow = false, reflectance = 0.04 })
		end
		-- dark leather inner face
		b:part("YokeBar", V3(0.07, 0.34, 0.1), yoke * CF(s * 0.35, -0.01, 0.012), CABIN.leather, SMOOTH, opts)
		-- chrome spokes from the hub to the grip, upper and lower
		b:rod("YokeBar", at(s * 0.11, 0.05, 0.01), at(s * 0.31, 0.16, 0.01), 0.04, YOKE.chrome, METAL, CHROME_OPTS)
		b:rod("YokeBar", at(s * 0.11, -0.06, 0.01), at(s * 0.31, -0.2, 0.01), 0.04, YOKE.chrome, METAL, CHROME_OPTS)
		-- button pods on the spokes and paddles behind the grips
		b:part("YokeBar", V3(0.1, 0.07, 0.03), yoke * CF(s * 0.21, 0.0, 0.03), CABIN.piano, METAL, PIANO_OPTS)
		b:part("YokeBar", V3(0.1, 0.17, 0.02), yoke * CF(s * 0.25, 0.1, -0.07) * CFrame.Angles(0, 0, rad(-12 * s)), YOKE.chrome, METAL, CHROME_OPTS)
	end
	st.yokeFrame, st.yokeInv, st.yoke, st.yokeAngle = yoke, yoke:Inverse(), {}, 0
	for _, p in ipairs(b.model:GetChildren()) do
		local w = p:IsA("BasePart") and string.sub(p.Name, 1, 4) == "Yoke" and p:FindFirstChildOfClass("Weld")
		if w then
			table.insert(st.yoke, { weld = w, base = w.C0 })
		end
	end
end

-- Sport seats: white perforated leather in the Interior colour with dark alcantara inserts,
-- integrated headrests and sculpted side bolsters; low and reclined like the driver. Two seats only
-- (2026-10-27, user: "the tesla roadster is only a 2- person car, remove the 2 seats in back").
local function buildSeats(b, st)
	local opts = { shadow = false }
	local function leather(name, size, cf)
		local p = b:part(name, size, cf, COLORS.Ivory, LEATHER, opts)
		table.insert(st.interior, p)
		return p
	end
	for _, sx in ipairs({ -SEAT.x, SEAT.x }) do
		local cushion = CF(sx, 0.82, 0.6) * CFrame.Angles(rad(4), 0, 0)
		leather("SeatCushion", V3(1.2, 0.12, 1.6), cushion)
		b:part("SeatInsert", V3(0.6, 0.02, 1.3), cushion * CF(0, 0.065, 0.05), CABIN.suede, SUEDE, opts)
		for _, s in ipairs({ -1, 1 }) do
			leather("CushionBolster", V3(0.22, 0.26, 1.5), cushion * CF(s * 0.63, 0.1, 0) * CFrame.Angles(0, 0, rad(s * 14)))
			leather("SeatBolster", V3(0.22, 1.75, 0.34), seatBackCF(sx, 0.625, 0.5) * CF(s * 0.6, 0, 0) * CFrame.Angles(0, rad(s * 18), 0))
		end
		leather("SeatBack", V3(1.16, 2.05, 0.24), seatBackCF(sx, 0.725, 0.62))
		leather("SeatHeadrest", V3(0.78, 0.72, 0.24), seatBackCF(sx, 2.1, 0.62))
		b:part("SeatInsert", V3(0.54, 1.85, 0.02), seatBackCF(sx, 0.75, 0.495), CABIN.suede, SUEDE, opts)
		b:part("SeatInsert", V3(0.42, 0.4, 0.02), seatBackCF(sx, 2.12, 0.495), CABIN.suede, SUEDE, opts)
		b:part("SeatShell", V3(1.2, 2.6, 0.05), seatBackCF(sx, 1.1, 0.765), CABIN.carbon, METAL, CARBON_OPTS)
	end
end

-- Door panels (on the door's inner side, they swing with it): the alcantara door card above, a
-- thin red light line, a piano-black panel, a dark leather armrest and a speaker low in front.
local function buildDoorTrim(b, st)
	for _, side in ipairs({ -1, 1 }) do
		local on = doorHinge(st, side)
		local function o(base)
			local t = table.clone(base or { shadow = false })
			t.weldTo = on
			return t
		end
		local inward = side < 0 and Enum.NormalId.Right or Enum.NormalId.Left
		b:part("DoorPanel", V3(0.03, 0.58, 3.3), CF(side * 2.775, 2.08, 0.1), CABIN.piano, METAL, o(PIANO_OPTS))
		doorLine(b, st, V3(0.02, 0.022, 3.4), CF(side * 2.765, 2.4, 0.05), inward, o())
		b:part("DoorArmrest", V3(0.2, 0.12, 1.6), CF(side * 2.68, 1.92, 0.75), CABIN.leather, LEATHER, o())
		b:part("DoorSpeaker", V3(0.02, 0.5, 0.5), CF(side * 2.785, 1.32, -0.95), CABIN.anodized, METAL, o({ shape = CYL, shadow = false, reflectance = 0.06 }))
		b:part("DoorSpeaker", V3(0.03, 0.42, 0.42), CF(side * 2.775, 1.32, -0.95), Color3.fromRGB(20, 20, 22), SMOOTH, o({ shape = CYL, shadow = false }))
	end
end

-- The headliner and the rear-view mirror (2026-10-24, user: "inside car add rooftop and mirror in
-- view - make sure it doesnt obstruct the view", with three photos of the new Roadster's cabin;
-- replaces the bare glass roof seen from inside and 2026-10-23's "no rear-view mirror in first
-- person"): a dark grey alcantara lining under the roof glass with a raised centre spine, and the
-- mirror hanging from the spine's front end on a small triangular mount, as in the photos.
-- * The headliner runs from the windshield's top edge (HEAD.stations[1], ~13 degrees above the
--   driver's eye line: the windshield, the road and the side windows stay as open as before) back
--   to the rear glass (the view behind stays). Flat panels follow the glass HEAD.gap under it; a
--   narrower spine nose runs on to the mirror (HEAD.nose).
-- * Seen ONLY from inside: every headliner part (st.roof) is Transparency 1 unless the camera is in
--   this car's cabin box (st.camInside -> applyRoofView), so from outside, in the garage's top-down
--   cabin view (setInteriorView with the camera outside the car) and in every preview the car is
--   unchanged. Transparency, not LocalTransparencyModifier: CarVisualController's LOD owns that.
-- * The two front side panels and the header edge ride the gull-wing roof halves (d.roof); the
--   spine is their hinge line and stays.
-- * The mirror shows inside and outside (its stalk reaches the glass, so it never floats).
--   Live mirror display contract (CockpitScreenController, off since 2026-10-23: MIRRORS = {}): the
--   part "MirrorRear", display = its Back face (+Z, turned toward the driver), attributes
--   DisplaySize (studs), MirrorEye / MirrorLook (a camera for the view in the car's ground frame).
--   Without a live view it is dark mirror glass with a soft sheen (mirrorSheen), never a blank
--   panel. The car has no side mirrors (user, 2026-10-24).
local HEAD = {
	-- OFF since 2026-10-25 (user: "in the inner model when inside make it so player cant see the roof",
	-- "the roof obstructs too much"): no headliner part is built, so nothing of it shows anywhere; the
	-- mirror stays (its stalk reaches the glass). true brings it back, seen only from inside.
	build = false,
	stations = { -0.6, 0.3, 1.6, 2.6 }, -- z; 0.3 = the gull-wing roof halves' rear edge (ZBP0)
	gap = 0.035, thick = 0.05, -- under the glass; panel thickness
	inner = 0.06, edge = 0.03, -- side panels from |x| = inner (under the spine) to the glass edge X1 - edge
	spineW = 0.5, spineDrop = 0.075, spineNose = 0.045, -- the spine reaches past the header edge
	-- a narrower nose carries the spine on along the glass to the mirror, so the mirror hangs lower
	-- and nearer the middle of the view than the header (clear of the minimap in the top-right)
	nose = { z = -1.0, w = 0.28 },
	lip = 0.085, -- the header's rounded front edge (diameter)
	color = Color3.fromRGB(62, 63, 68), spine = Color3.fromRGB(50, 51, 55),
}
local MIRROR = {
	eye = FP_EYE,
	glass = Color3.fromRGB(26, 29, 34), -- dark mirror glass
	z = HEAD.nose.z + 0.155, -- the triangle mount's plane, just behind the sensor block on the spine's nose
	tri = { h = 0.17, w = 0.44, depth = 0.025 },
	size = Vector2.new(0.58, 0.115), -- the glass; its housing is 0.04 larger
	viewEye = V3(0, 3.55, 3.7), viewLook = V3(0, -0.06, 1),
}

-- The headliner's parts as { name, size, cf, side?, front? } (car frame), worked out once.
local roofLayout
local function headlinerLayout()
	if roofLayout then return roofLayout end
	local S = HEAD.stations
	local function glassAt(x, z) return Geometry.edgeY(x, z) end
	local function edgeX(z) return Geometry.section(z).xX1 - HEAD.edge end
	local function spineTop(z) return glassAt(0, z) - HEAD.gap - HEAD.thick + 0.02 end
	local list = {}
	for i = 1, #S - 1 do
		local z0, z1 = S[i], S[i + 1]
		for _, s in ipairs({ -1, 1 }) do
			-- a flat panel along the glass edge, tilted with the roof's crown toward the spine; its
			-- top face's corners sit HEAD.gap under the glass (the glass bows up between them)
			local function top(x, z) return V3(s * x, glassAt(x, z) - HEAD.gap, z) end
			local o0, o1 = top(edgeX(z0), z0), top(edgeX(z1), z1)
			local i0, i1 = top(HEAD.inner, z0), top(HEAD.inner, z1)
			local zAxis = (o1 - o0).Unit
			local w = (i0 + i1) / 2 - (o0 + o1) / 2
			w -= zAxis * w:Dot(zAxis)
			local up = zAxis:Cross(w.Unit)
			if up.Y < 0 then up = -up end
			local centre = (o0 + o1) / 2 + w / 2 - up * (HEAD.thick / 2)
			table.insert(list, { name = "Headliner", side = s, front = i == 1,
				size = V3(w.Magnitude, HEAD.thick, (o1 - o0).Magnitude + 0.04), cf = CFrame.fromMatrix(centre, w.Unit, up) })
			if i == 1 then
				-- the header: a rounded edge along the front of the panel, its end tucked into the spine
				local a = V3(s * 0.2, glassAt(0.2, z0) - HEAD.gap - HEAD.thick / 2, z0)
				local c = V3(s * edgeX(z0), glassAt(edgeX(z0), z0) - HEAD.gap - HEAD.thick / 2, z0)
				table.insert(list, { name = "HeadlinerLip", side = s, front = true, shape = CYL,
					size = V3((c - a).Magnitude, HEAD.lip, HEAD.lip), cf = CFrame.lookAt((a + c) / 2, c) * CFrame.Angles(0, rad(90), 0) })
			end
		end
		-- the spine: a raised beam down the centre line, its top embedded in the panels
		local za = i == 1 and z0 - HEAD.spineNose or z0
		local c0, c1 = V3(0, spineTop(za), za), V3(0, spineTop(z1), z1)
		local h = HEAD.spineDrop + 0.02
		table.insert(list, { name = "HeadlinerSpine", size = V3(HEAD.spineW, h, (c1 - c0).Magnitude + 0.02),
			cf = CFrame.lookAt((c0 + c1) / 2, c1) * CF(0, -h / 2, 0) })
	end
	-- the nose: the spine carried on, narrower, from the header edge forward along the glass to
	-- the sensor housing (the photos' small block above the mirror)
	local n0, n1 = HEAD.nose.z, S[1]
	local c0, c1 = V3(0, spineTop(n0), n0), V3(0, spineTop(n1), n1)
	local h = HEAD.spineDrop + 0.02
	table.insert(list, { name = "HeadlinerSpine", size = V3(HEAD.nose.w, h, (c1 - c0).Magnitude),
		cf = CFrame.lookAt((c0 + c1) / 2, c1) * CF(0, -h / 2, 0) })
	local zb = n0 + 0.075
	local spineBottom = spineTop(zb) - HEAD.spineDrop - 0.02
	table.insert(list, { name = "HeadlinerSpine", size = V3(0.2, 0.05, 0.13), cf = CF(0, spineBottom - 0.015, zb) })
	roofLayout = { parts = list, spineBottomAt = function(z) return spineTop(z) - HEAD.spineDrop - 0.02 end, glassAt = glassAt }
	return roofLayout
end

-- The mirror glass's sheen (no live view): a slightly brighter top fading down and two soft
-- diagonal highlights over the dark glass, so it reads as a mirror, not a blank panel (a high
-- Reflectance alone turns it white against the day sky). Half lit by the cabin, half self-lit.
local function mirrorSheen(glass, size)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sheen"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(math.floor(size.X * 1000), math.floor(size.Y * 1000))
	gui.LightInfluence = 0.5
	gui.Brightness = 1
	local W, H = gui.CanvasSize.X, gui.CanvasSize.Y
	local wash = Instance.new("Frame")
	wash.BorderSizePixel = 0
	wash.Size = UDim2.fromScale(1, 1)
	wash.BackgroundColor3 = Color3.fromRGB(150, 164, 182)
	wash.ClipsDescendants = true
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.5, 0.9), NumberSequenceKeypoint.new(1, 0.98) })
	g.Parent = wash
	wash.Parent = gui
	for i, band in ipairs({ { x = 0.3, w = 0.16, t = 0.86 }, { x = 0.44, w = 0.05, t = 0.8 } }) do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BackgroundTransparency = band.t
		f.Size = UDim2.fromOffset(math.floor(W * band.w), H * 3)
		f.Position = UDim2.fromOffset(math.floor(W * band.x), math.floor(H / 2))
		f.Rotation = 32
		f.ZIndex = 1 + i
		f.Parent = wash
	end
	gui.Parent = glass
end

-- The mirror glass's CFrame (car frame; both cabins): turned halfway between straight back and the
-- driver, below the triangle mount's apex. The whole housing stands behind the triangle's chrome
-- edges, on a short arm (2026-10-25, user: "fix the mirror inside - it has like some part
-- clipping": turned toward the driver, the housing's driver-side end swung back through the
-- triangle and its chrome edge stuck out through the glass). The mesh cabin's MirrorMount was
-- modelled around this pose: re-export it (build/tools/interior_cabin.py) if this changes.
local function mirrorPose(layout)
	local T = MIRROR.tri
	local zt = MIRROR.z
	local apexY = layout.spineBottomAt(zt)
	local size = MIRROR.size
	local pos = V3(0, apexY - T.h * 0.5, zt + 0.06)
	local n = ((MIRROR.eye - pos).Unit + V3(0, 0, 1)).Unit
	local cf = CFrame.lookAt(pos, pos - n)
	local hw, hh, front = (size.X + 0.04) / 2, (size.Y + 0.04) / 2, math.huge
	for _, c in ipairs({ V3(-hw, -hh, -0.045), V3(hw, -hh, -0.045), V3(-hw, hh, -0.045), V3(hw, hh, -0.045) }) do
		front = math.min(front, (cf.Rotation * c).Z)
	end
	pos = V3(pos.X, pos.Y, zt + T.depth / 2 + 0.016 - front)
	return CFrame.lookAt(pos, pos - n)
end

local function buildRoof(b, st)
	local layout = headlinerLayout()
	st.roof, st.roofShown = {}, false
	local liner = { shadow = false, transparency = 1 }
	for _, e in ipairs(if HEAD.build then layout.parts else {}) do
		local o = table.clone(liner)
		o.shape = e.shape
		local p = b:part(e.name, e.size, e.cf, e.name == "HeadlinerSpine" and HEAD.spine or HEAD.color, SUEDE, o)
		table.insert(st.roof, p)
		-- the front side panels and their header edge open with the gull-wing roof halves
		local d = e.front and e.side and st.doors and st.doors[e.side]
		local w = d and p:FindFirstChildOfClass("Weld")
		if w then
			table.insert(d.roof, { weld = w, base = w.C0 })
		end
	end
	-- The mirror: a dark housing with mirror glass, turned halfway between straight back and the
	-- driver, across a small triangle (apex up at the spine, dark plate, chrome edges).
	local T = MIRROR.tri
	local apexY = layout.spineBottomAt(MIRROR.z)
	local zt = MIRROR.z
	local dark = { shadow = false, reflectance = 0.04 }
	local halves = {}
	for _, s in ipairs({ -1, 1 }) do
		-- a WedgePart's right angle is at its bottom (-Y) back (+Z) edge: back edge on the centre line,
		-- its front (-Z) toward the outer base corner, its X across the triangle's thickness
		local vX = s > 0 and V3(0, 0, 1) or V3(0, 0, -1)
		halves[#halves + 1] = b:part("MirrorMount", V3(T.depth, T.h, T.w / 2), CFrame.fromMatrix(V3(s * T.w / 4, apexY - T.h / 2, zt), vX, V3(0, 1, 0)),
			TRIM_BLACK, METAL, { class = "WedgePart", shadow = false, reflectance = 0.04 })
		halves[#halves + 1] = b:rod("MirrorTrim", V3(0, apexY - 0.004, zt + T.depth / 2 + 0.004), V3(s * T.w / 2, apexY - T.h, zt + T.depth / 2 + 0.004),
			0.014, YOKE.chrome, METAL, CHROME_OPTS)
	end
	-- the stalk from the apex up to the glass (with the headliner built, it disappears into the spine)
	local glassY = layout.glassAt(0, zt) - 0.012
	local stalk = b:part("MirrorStalk", V3(0.045, glassY - apexY + 0.01, 0.03), CF(0, (glassY + apexY - 0.01) / 2, zt), TRIM_BLACK, METAL, dark)
	local size = MIRROR.size
	local cf = mirrorPose(layout)
	local back = (cf * CF(0, 0, -0.04)).Position
	local arm = cylinder(b, "MirrorArm", V3(0, back.Y, zt + T.depth / 2 - 0.004), back, 0.03, TRIM_BLACK, METAL, dark)
	local d = b:part("MirrorRear", V3(size.X, size.Y, 0.012), cf, MIRROR.glass, SMOOTH, { shadow = false, reflectance = 0.15 })
	mirrorSheen(d, size)
	d:SetAttribute("DisplaySize", size)
	d:SetAttribute("MirrorEye", MIRROR.viewEye)
	d:SetAttribute("MirrorLook", MIRROR.viewLook.Unit)
	local housing = b:part("MirrorBezel", V3(size.X + 0.04, size.Y + 0.04, 0.04), cf * CF(0, 0, -0.025), TRIM_BLACK, METAL, dark)
	st.rearMirror = { d, housing, stalk, arm, table.unpack(halves) }
	for _, p in st.rearMirror do
		p:SetAttribute("RearMirror", true)
	end
end

-- Headliner on only while the camera is inside this car's cabin (see buildRoof).
local function applyRoofView(st)
	local show = st.camInside == true
	if not st.roof or st.roofShown == show then return end
	st.roofShown = show
	for _, p in ipairs(st.roof) do
		p.Transparency = show and 0 or 1
	end
end

-- The centre screen's display part and the yoke's frame (both cabins).
local SCREEN_CF, SCREEN_SIZE = CF(0.32, 2.68, -0.81) * CFrame.Angles(0, rad(-22), 0) * CFrame.Angles(rad(-12), 0, 0), V3(1.5, 0.726, 0.04)
local YOKE_CF = CF(-SEAT.x, 2.6, -0.36) * CFrame.Angles(rad(-20), 0, 0)

-- Cabin meshes (2026-10-25, interior agent; user: "can you make a more optimized model of referenced
-- image for internal car ... most important make sure its optimized since if it looks okay and its
-- very optimized is much better than great and not"): the parts cabin below (~120 parts, 8
-- SurfaceGuis) as 8 uploaded meshes, modelled in Blender by build/tools/interior_cabin.py after the
-- user's photos (assets/reference/interior-reference-2026-10-25.webp, interior-ref-2026-10-25-*.png,
-- yoke-ref-2026-10-25-*.png) and uploaded by build/tools/interior_mesh_upload.lua (North & Co.).
-- * Every colour is a vertex colour; MeshPart.Color multiplies it, so CabinLeather (white) still
--   takes the Cabin item's colour (st.interior). It is SmoothPlastic: on the big curved seat
--   surfaces the Leather texture read as rough stone. No Neon, no SurfaceGuis on the meshes.
-- * Parts that stay: "CenterScreen" (CockpitScreenController's 800 x 387 display), "MirrorRear"
--   (the live-mirror contract, posed by mirrorPose) and the doors' red light lines ("DoorAmbient",
--   self-lit lenses on the door cards' crease; the user's photos show them).
-- * The yoke is today's yoke (the original 2026-10-21 one; user: "turn it to how it was from when
--   we first started") part for part, merged by material only: YokeSoft (hub, grips, inner faces)
--   turns (the only st.yoke weld, so steering writes one weld a frame instead of 23) and YokeMetal
--   (chrome spokes and paddles, button pods) is welded to it. Rebuild it if buildYoke changes.
-- * The door cards (and their light lines) ride the doors; no headliner (user, 2026-10-25: "the
--   roof obstructs too much"). The seats keep the occupant surfaces where the parts had them.
-- Each row: asset id, triangle count, the MeshPart's CFrame in the car frame (its bounds' centre;
-- the yoke turned with the yoke frame), material, reflectance and role. Everything is Detail
-- (LOD), never collides or casts shadows. Missing ids, CABIN_MESH_ON false or
-- ReplicatedStorage.RoadsterEscape ForcePartsCabin = true keep the parts cabin; a failed load
-- retries every CABIN_RETRY s (the parts cabin meanwhile, CarVisualController swaps cars later).
-- Any change to the model: re-export, re-upload and paste the new rows (interior_mesh_upload I.rows()).
local CABIN_MESH_ON = true -- on once every row below has its uploaded id
local CABIN_RETRY = 20
local CABIN_MESHES = { -- built in this order (the yoke's parts after YokeSoft, which they weld to)
	-- CabinShell / CabinLeather without the rear seats (2026-10-28, uploaded and read back; the four-seat
	-- ones were 70524816719344, 410 tris, z 0.316764 and 105898310178540, 560 tris, z 1.875711)
	{ name = "CabinShell", role = "static", material = SMOOTH, id = 134056492383031, tris = 342,
		cf = CFrame.new(0, 2.089149, -0.640379, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
	{ name = "CabinTrim", role = "static", material = METAL, reflectance = 0.06, id = 96285499890319, tris = 66,
		cf = CFrame.new(-0.463175, 1.941736, -0.621862, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
	{ name = "CabinLeather", role = "leather", material = SMOOTH, id = 92833357991237, tris = 424,
		cf = CFrame.new(0, 2.149157, 0.971818, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
	{ name = "DoorTrimL", role = "door", side = -1, material = SMOOTH, id = 72166247968196, tris = 210,
		cf = CFrame.new(-2.728386, 1.85, -0.21, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
	{ name = "DoorTrimR", role = "door", side = 1, material = SMOOTH, id = 88896143329799, tris = 210,
		cf = CFrame.new(2.728386, 1.85, -0.21, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
	{ name = "YokeSoft", role = "yoke", material = SMOOTH, id = 128249201898846, tris = 404,
		cf = CFrame.new(-1.3, 2.592825, -0.357292, 1, 0, 0, 0, 0.939693, 0.34202, 0, -0.34202, 0.939693) },
	{ name = "YokeMetal", role = "yokePart", material = METAL, variant = VARIANT.Chrome, reflectance = 0.35, id = 91539049056208, tris = 96,
		cf = CFrame.new(-1.3, 2.580818, -0.371642, 1, 0, 0, 0, 0.939693, 0.34202, 0, -0.34202, 0.939693) },
	{ name = "MirrorMount", role = "mirror", material = METAL, reflectance = 0.04, id = 101701425339121, tris = 84,
		cf = CFrame.new(0.007548, 3.768236, -0.721229, 1, 0, 0, 0, 1, 0, 0, 0, 1) },
}
-- the door cards' red light lines: on each card's straight crease, the lens 0.002 proud of it
local CABIN_GLOW = {
	[-1] = { cf = CFrame.new(-2.734149, 2.28, -0.225, 0.999937, 0, -0.011239, -0.00035, 0.999515, -0.031152, 0.011234, 0.031154, 0.999451), size = V3(0.0200, 0.0220, 3.8121) },
	[1] = { cf = CFrame.new(2.734149, 2.28, -0.225, 0.999937, 0, 0.011239, 0.00035, 0.999515, -0.031152, -0.011234, 0.031154, 0.999451), size = V3(0.0200, 0.0220, 3.8121) },
}

local cabinTemplates, cabinLoading, cabinRetryAt, cabinError, cabinDebug = nil, false, 0, nil, nil
local lastCabin = "Parts"

local function cabinWanted()
	if not CABIN_MESH_ON then return false end
	local folder = ReplicatedStorage:FindFirstChild("RoadsterEscape")
	return not (folder and folder:GetAttribute("ForcePartsCabin") == true)
end

-- Every cabin mesh, loaded side by side, all or nothing.
local function loadCabin()
	for _, row in ipairs(CABIN_MESHES) do
		if not row.id or row.id == 0 then return nil, "no mesh asset for " .. row.name end
	end
	local made, pending, failure = {}, 0, nil
	local options = { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic }
	for _, row in ipairs(CABIN_MESHES) do
		pending += 1
		task.spawn(function()
			local ok, mp = pcall(function()
				return AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. tostring(row.id)), options)
			end)
			if ok and mp then
				made[row.name] = mp
			else
				failure = failure or (row.name .. ": " .. tostring(mp))
			end
			pending -= 1
		end)
	end
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < 30 do
		task.wait()
	end
	if failure or pending > 0 then
		for _, mp in pairs(made) do mp:Destroy() end
		return nil, failure or "cabin meshes timed out"
	end
	return made
end

-- Starts loading the cabin meshes without waiting (createRoadster calls it first, so the first car's
-- cabin loads alongside its body).
local function cabinPrefetch()
	if cabinDebug or cabinTemplates or cabinLoading or not cabinWanted() or os.clock() < cabinRetryAt then return end
	cabinLoading = true
	task.spawn(function()
		local made, err = loadCabin()
		if made then
			cabinTemplates, cabinError = made, nil
		else
			cabinError = tostring(err)
			-- a missing id never changes in a session; a failed load is retried
			cabinRetryAt = if string.find(cabinError, "no mesh asset", 1, true) then math.huge else os.clock() + CABIN_RETRY
			warn("[Visuals] cabin meshes unavailable, using the parts cabin: " .. cabinError)
		end
		cabinLoading = false
	end)
end

-- The cabin templates for a new build (waits for a load in flight), or nil = the parts cabin.
local function ensureCabin()
	if cabinDebug then return cabinDebug end
	if not cabinWanted() then return nil end
	cabinPrefetch()
	local t0 = os.clock()
	while cabinLoading and os.clock() - t0 < 30 do
		task.wait()
	end
	return cabinTemplates
end

local function buildCabinMeshes(b, st, tpl)
	local made = {}
	for _, row in ipairs(CABIN_MESHES) do
		local mp = tpl[row.name]:Clone()
		mp.Name = row.name
		mp.Material = row.material
		mp.MaterialVariant = row.variant or ""
		mp.Reflectance = row.reflectance or 0
		mp.Color = if row.role == "leather" then COLORS.Ivory else WHITE
		mp.Transparency = 0
		mp.CastShadow = false
		mp.Anchored = false
		mp.Massless = true
		mp.CanCollide = false
		mp.CanTouch = false
		mp.CanQuery = false
		mp.CFrame = row.cf
		mp:SetAttribute("Detail", true)
		mp.Parent = b.model
		local to = b.root
		if row.role == "door" then
			to = doorHinge(st, row.side) or b.root
		elseif row.role == "yokePart" then
			to = made.YokeSoft
		end
		local w = weld(to, mp)
		b:tick()
		made[row.name] = mp
		if row.role == "leather" then
			table.insert(st.interior, mp)
		elseif row.role == "yoke" then
			-- only this weld turns with the steering; YokePad / YokeMetal ride on it
			st.yokeFrame, st.yokeInv, st.yokeAngle = YOKE_CF, YOKE_CF:Inverse(), 0
			st.yoke = { { weld = w, base = w.C0 } }
		end
	end
	-- the parts that stay: the screen's display, the mirror glass, the doors' light lines
	local screen = b:part("CenterScreen", SCREEN_SIZE, SCREEN_CF, COLORS.Screen, GLASS, { shadow = false, reflectance = 0.12 })
	staticScreen(screen, Vector2.new(800, math.floor(800 * SCREEN_SIZE.Y / SCREEN_SIZE.X + 0.5)), false)
	local size = MIRROR.size
	local d = b:part("MirrorRear", V3(size.X, size.Y, 0.012), mirrorPose(headlinerLayout()), MIRROR.glass, SMOOTH, { shadow = false, reflectance = 0.15 })
	mirrorSheen(d, size)
	d:SetAttribute("DisplaySize", size)
	d:SetAttribute("MirrorEye", MIRROR.viewEye)
	d:SetAttribute("MirrorLook", MIRROR.viewLook.Unit)
	st.rearMirror = { d, made.MirrorMount }
	for _, p in st.rearMirror do
		p:SetAttribute("RearMirror", true)
	end
	for side, g in pairs(CABIN_GLOW) do
		doorLine(b, st, g.size, g.cf, side < 0 and Enum.NormalId.Right or Enum.NormalId.Left, { weldTo = doorHinge(st, side) })
	end
	st.roof, st.roofShown = {}, false
	-- the console's small red glow on the cabin floor at night (as the parts cabin's ConsoleGlow)
	local at = Instance.new("Attachment")
	at.Name = "ConsoleGlow"
	at.CFrame = made.CabinShell.CFrame:ToObjectSpace(CF(0, 1.62, 0.7))
	at.Parent = made.CabinShell
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = CABIN.glowLight.color, CABIN.glowLight.range, CABIN.glowLight.brightness, false
	glow.Parent = at
end

-- The parts cabin (the fallback while the cabin meshes are unavailable).
local function buildInteriorParts(b, st)
	local opts = { shadow = false }
	local x0 = -SEAT.x
	-- Thin low dash: an alcantara slab from a rounded lip back to the windshield base, a carbon
	-- accent strip under the lip and a red light line under that.
	local lip, far = V3(0, 2.66, -1.27), V3(0, 2.9, -3.45)
	b:part("Dashboard", V3(4.3, 0.16, (far - lip).Magnitude), CFrame.lookAt((lip + far) / 2, far), CABIN.alcantara, SUEDE, opts)
	cylinder(b, "DashLip", V3(-2.15, lip.Y, lip.Z), V3(2.15, lip.Y, lip.Z), 0.17, CABIN.alcantara, SUEDE, opts)
	b:part("DashFace", V3(4.2, 0.1, 0.05), CF(0, 2.52, -1.23), CABIN.carbon, METAL, CARBON_OPTS)
	glowLine(b, "DashAmbient", V3(4.1, 0.022, 0.03), CF(0, 2.455, -1.235), Enum.NormalId.Back)
	-- Long centre console between the front seats (carbon top, anodized rims, red light lines
	-- along its foot), rising at the front as a waterfall up to the screen.
	-- (down to the cabin floor, 0.75 since the 2026-10-21 lower seats)
	b:part("ConsoleBody", V3(0.72, 0.78, 2.95), CF(0, 1.14, 0.72), CABIN.leather, LEATHER, opts)
	b:part("ConsoleTop", V3(0.6, 0.04, 2.85), CF(0, 1.55, 0.72), CABIN.carbon, METAL, CARBON_OPTS)
	for _, s in ipairs({ -1, 1 }) do
		b:rod("ConsoleRim", V3(s * 0.33, 1.555, -0.68), V3(s * 0.33, 1.555, 2.13), 0.035, CABIN.anodized, METAL, ANOD_OPTS)
		glowLine(b, "ConsoleAmbient", V3(0.02, 0.035, 2.8), CF(s * 0.37, 0.8, 0.72), s < 0 and Enum.NormalId.Left or Enum.NormalId.Right)
	end
	local wa, wb = V3(0, 1.42, -0.72), V3(0, 2.26, -1.6)
	local wcf, wlen = CFrame.lookAt((wa + wb) / 2, wb), (wb - wa).Magnitude
	b:part("CenterStack", V3(0.66, 0.3, wlen), wcf, CABIN.leather, LEATHER, opts)
	-- filled underneath down to the floor: a block and a wedge that follows the slab's underside
	-- (a WedgePart rises toward its +Z: turned round, its high side is at the front)
	local under0, under1 = wa - wcf.YVector * 0.15, wb - wcf.YVector * 0.15
	local depth, zMid = under0.Z - under1.Z, (under0.Z + under1.Z) / 2
	b:part("CenterStack", V3(0.62, under0.Y - 0.75, depth), CF(0, (under0.Y + 0.75) / 2, zMid), CABIN.leather, LEATHER, opts)
	b:part("CenterStack", V3(0.62, under1.Y - under0.Y, depth), CF(0, (under0.Y + under1.Y) / 2, zMid) * CFrame.Angles(0, math.pi, 0),
		CABIN.leather, LEATHER, { class = "WedgePart", shadow = false })
	b:part("ConsoleTop", V3(0.5, 0.03, wlen - 0.1), wcf * CF(0, 0.16, 0), CABIN.carbon, METAL, CARBON_OPTS)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = CABIN.glowLight.color, CABIN.glowLight.range, CABIN.glowLight.brightness, false
	-- (high on the console and short: it reaches the cabin floor but never the road under the car)
	glow.Parent = mount(b, "ConsoleGlow", CF(0, 1.62, 0.7))
	-- Large centre touchscreen right of the yoke, angled toward the driver; its top edge stays
	-- under the hood line seen from the first-person eye, so the road ahead stays clear.
	buildCenterScreen(b, SCREEN_CF, SCREEN_SIZE, (wcf * CF(0, 0.15, -wlen * 0.32)).Position)
	-- Yoke on its column, in front of the driver (left seat): the original thin rod (2026-10-25, back
	-- with the original yoke; it ends just behind the thin hub, so nothing cuts through it)
	b:rod("SteeringColumn", V3(x0, 2.62, -1.2), V3(x0, 2.6, -0.42), 0.13, CABIN.leather, SMOOTH, opts)
	buildYoke(b, st, YOKE_CF)
	-- Dark metal pedals in the driver's footwell: accelerator, brake, footrest.
	b:part("Pedal", V3(0.14, 0.42, 0.04), CF(x0 + 0.32, 1.02, -1.5) * CFrame.Angles(rad(-40), 0, 0), CABIN.pedal, METAL, ANOD_OPTS)
	b:part("Pedal", V3(0.3, 0.22, 0.05), CF(x0 - 0.06, 1.12, -1.42) * CFrame.Angles(rad(-30), 0, 0), CABIN.pedal, METAL, ANOD_OPTS)
	b:part("Pedal", V3(0.26, 0.42, 0.04), CF(x0 - 0.6, 0.96, -1.55) * CFrame.Angles(rad(-50), 0, 0), CABIN.pedal, METAL, ANOD_OPTS)
	buildSeats(b, st)
	buildDoorTrim(b, st)
	buildRoof(b, st)
end

-- The cabin: the uploaded meshes when they are available, else the parts (model attribute CabinMode).
local function buildInterior(b, st)
	local tpl = ensureCabin()
	if tpl then
		buildCabinMeshes(b, st, tpl)
	else
		buildInteriorParts(b, st)
	end
	lastCabin = if tpl then "Mesh" else "Parts"
	b.model:SetAttribute("CabinMode", lastCabin)
end

-- Seated driver in a white suit and helmet (garage displays; in game the player's own character
-- sits there), in the in-game posture: hips low on the cushion, reclined with the seat back,
-- hands on the yoke grips, feet on the pedals.
local function buildDriver(b)
	local opts = { shadow = false }
	local x0 = -SEAT.x
	local suit, glove = COLORS.Suit, COLORS.Glove
	local R = SEAT.recline
	local axis, back = V3(0, cos(R), sin(R)), V3(0, -sin(R), cos(R))
	local hip = V3(x0, SEAT.hipY - 0.12, SEAT.hipZ)
	local function along(t, off)
		return hip + axis * t + back * (off or 0)
	end
	b:part("DriverHips", V3(0.86, 0.4, 0.8), CF(along(0.05)) * CFrame.Angles(R, 0, 0), suit, SMOOTH, opts)
	b:part("DriverTorso", V3(0.9, 1.05, 0.52), CF(along(0.8)) * CFrame.Angles(R, 0, 0), suit, SMOOTH, opts)
	b:part("DriverChestPack", V3(0.5, 0.32, 0.1), CF(along(0.9, -0.3)) * CFrame.Angles(R, 0, 0), COLORS.Trim, SMOOTH, opts)
	local head = along(1.85, 0.05)
	b:part("DriverHelmet", V3(0.72, 0.72, 0.72), CF(head), suit, SMOOTH, { shape = BALL, shadow = false })
	local visor = b:part("DriverVisor", V3(0.52, 0.32, 0.16), CF(head + V3(0, 0.02, -0.34)), COLORS.Visor, SMOOTH, { shadow = false, reflectance = 0.25 })
	sphereMesh(visor)
	for _, s in ipairs({ -1, 1 }) do
		local shoulder = along(1.25) + V3(s * 0.52, 0, 0)
		local hand = V3(x0 + s * 0.39, 2.62, -0.33)
		local elbow = (shoulder + hand) / 2 + V3(s * 0.08, -0.22, 0)
		b:rod("DriverUpperArm", shoulder, elbow, 0.24, suit, SMOOTH, opts)
		b:rod("DriverForearm", elbow, hand, 0.21, suit, SMOOTH, opts)
		b:part("DriverGlove", V3(0.22, 0.22, 0.22), CF(hand), glove, SMOOTH, { shape = BALL, shadow = false })
		local h = hip + V3(s * 0.24, 0, -0.1)
		local knee = V3(x0 + s * 0.26, SEAT.hipY + 0.1, SEAT.hipZ - 1.0)
		local ankle = V3(x0 + s * 0.24, 0.96, -1.2)
		b:rod("DriverThigh", h, knee, 0.34, suit, SMOOTH, opts)
		b:rod("DriverShin", knee, ankle, 0.28, suit, SMOOTH, opts)
		b:part("DriverBoot", V3(0.3, 0.26, 0.5), CF(ankle.X, 0.94, ankle.Z - 0.14), glove, SMOOTH, opts)
	end
end

-- Galaxy paint on (key "Violet" | "Rose") or off (nil): the nebula tile on all six faces of every
-- painted body panel (see GALAXY). Nothing happens until that tile is uploaded.
local GALAXY_FACES = Enum.NormalId:GetEnumItems()
local function setGalaxy(st, key)
	local tex = key and GALAXY.textures[key] or ""
	local want = tex ~= "" and st.galaxyParts ~= nil
	if st.galaxy and st.galaxy.key == key and want then return end
	if st.galaxy then
		for _, t in ipairs(st.galaxy.list) do t:Destroy() end
		st.galaxy = nil
	end
	if not want then return end
	local list = {}
	for _, p in ipairs(st.galaxyParts) do
		for _, face in ipairs(GALAXY_FACES) do
			local t = Instance.new("Texture")
			t.Name = "Galaxy"
			t.Face = face
			t.Texture = if GALAXY.tiles then GALAXY.tiles.use(tex) else tex -- (a fresh id if this tile's download failed: GalaxyTiles)
			t.StudsPerTileU = GALAXY.tile
			t.StudsPerTileV = GALAXY.tile
			t.Parent = p
			list[#list + 1] = t
			if GALAXY.tiles then GALAXY.tiles.track(t) end
		end
	end
	st.galaxy = { key = key, list = list, u = 0, v = 0 }
end

-- Drift the nebula tiles, every frame it's called (Visuals.animate, Showroom's turntable). Only
-- near the camera and on screen (or always for displays outside the workspace). Each car keeps
-- its own phase and advances it by the real frame time, so a car that was culled carries on from
-- where it stopped instead of jumping; the phase wraps at the tile size, a seamless tile edge.
-- g = { list = textures, u, v, last }; root = the car's root part for the culling (nil = none).
local function advanceGalaxy(g, root)
	local now = os.clock()
	local last = g.last
	if last and now - last < 0.002 then return end -- the same frame's second call (garage "Rockets" view)
	g.last = now
	if not last then return end
	local dt = math.min(now - last, 0.1)
	local cam = workspace.CurrentCamera
	if cam and root and root:IsDescendantOf(workspace) then
		local pos = root.Position
		local d = (pos - cam.CFrame.Position).Magnitude
		if d > GALAXY.range then return end
		if d > 12 then
			local _, onScreen = cam:WorldToViewportPoint(pos)
			if not onScreen then return end
		end
	end
	local u = (g.u + GALAXY.drift.X * dt) % GALAXY.tile
	local v = (g.v + GALAXY.drift.Y * dt) % GALAXY.tile
	g.u, g.v = u, v
	for _, t in ipairs(g.list) do
		t.OffsetStudsU = u
		t.OffsetStudsV = v
	end
end

local function driftGalaxy(st)
	local g = st.galaxy
	if g then advanceGalaxy(g, st.root) end
end

-- Public API -----------------------------------------------------------------------------

-- The galaxy paints' nebula tile ("Violet" | "Rose") as "rbxassetid://..." (nil until uploaded),
-- for shop / crate swatches.
function Visuals.galaxyTexture(key)
	local tex = GALAXY.textures[key]
	return tex ~= nil and tex ~= "" and tex or nil
end

-- The painted shell's triangles { a, b, c } (Vector3s in the visual's root frame) from the geometry the body is built from (its Paint
-- group; the doors are their own groups: left out), for effects on the paint (Shared/PaintStars: Career Gold's stars; 2026-11-07).
-- The geometry already made for a car is reused (the hi-res one, or the WedgePart body's), so this is one pass over ~1,900 triangles.
function Visuals.paintSurface()
	local geo = geoCache.hi or geoCache.lo or geometry("hi")
	local g = geo.groups.Paint
	local out = {}
	for _, t in ipairs(g.tris) do
		out[#out + 1] = { g.verts[t[1]], g.verts[t[2]], g.verts[t[3]] }
	end
	return out
end

-- Drift a galaxy paint, called every frame, on a display car that Visuals.animate doesn't run
-- for: the garage turntable, or a copy Visuals didn't build (a ViewportFrame clone of a dressed
-- car, e.g. the shop's 3D preview). A copy's "Galaxy" textures are found once and carry on from
-- the phase they were cloned with; it is forgotten when it leaves the DataModel. Nothing happens
-- for other paints.
local cloneGalaxy = {}
function Visuals.driftGalaxy(model)
	if not model then return end
	local st = registry[model]
	if st then
		driftGalaxy(st)
		return
	end
	local g = cloneGalaxy[model]
	if not g then
		local list = {}
		for _, d in model:GetDescendants() do
			if d:IsA("Texture") and d.Name == "Galaxy" then
				list[#list + 1] = d
				if GALAXY.tiles then GALAXY.tiles.track(d) end -- (a copy made while its tile was failing moves to the fresh id too)
			end
		end
		local first = list[1]
		g = { list = list, u = first and first.OffsetStudsU or 0, v = first and first.OffsetStudsV or 0 }
		cloneGalaxy[model] = g
		local conns = {}
		local function forget()
			cloneGalaxy[model] = nil
			for _, c in conns do c:Disconnect() end
		end
		conns[1] = model.Destroying:Connect(forget)
		conns[2] = model.AncestryChanged:Connect(function(_, parent)
			if parent == nil then forget() end
		end)
	end
	if #g.list > 0 then advanceGalaxy(g, nil) end
end

-- Roadster V2 (2026-11-06, the crate car): true for a car this module built. The Roadster's Visuals hands every call about such a car to this module.
function Visuals.owns(model)
	return model ~= nil and registry[model] ~= nil
end

function Visuals.createRoadster(parent, equipped, Config)
	local b = newBuilder("TeslaRoadster")
	local m = b.model
	m:SetAttribute("VehicleType", "Roadster")
	m:SetAttribute("Length", 16)
	m:SetAttribute("Width", 7.6)
	m:SetAttribute("Height", 4.0)
	m:SetAttribute("RocketNozzles", "underWheels")
	local st = {
		kind = "Roadster", root = b.root, paint = {}, trim = {}, glass = {}, interior = {}, wheels = {},
		jets = {}, nozzles = {}, gaps = {}, flight = false, rolling = false, spin = 0, steer = 0, interiorView = false,
		lamps = { head = {}, spots = {}, tail = {}, tailGlow = {}, reverse = {}, reverseGlow = {} },
		plateShade = {},
	}
	cabinPrefetch() -- the cabin meshes load alongside the body's
	wheelPrefetch() -- and the wheel meshes
	RearMesh.prefetch() -- and the back end
	buildBody(b, st)
	for _, z in ipairs({ G.ZF, G.ZR }) do
		for _, side in ipairs({ -1, 1 }) do buildWheel(b, st, side * G.WX, z, z == G.ZF) end
	end
	buildLights(b, st)
	buildRearFace(b, st)
	buildBodyDetails(b, st)
	buildJets(b, st)
	buildWing(b, st)
	b.detail = true
	buildInterior(b, st)
	b.detail = nil
	buildDriver(b)
	m:SetAttribute("PartCount", b.count)
	register(m, st)
	syncGlassShut(st) -- (the doors start shut: the whole glass)
	Visuals.applyCustomization(m, equipped, Config)
	m.Parent = parent
	return m
end

-- Nozzle exits relative to ChassisRoot (front-left, front-right, rear-left, rear-right).
-- Each CFrame sits at the nozzle exit with its LookVector pointing straight down.
function Visuals.nozzleOffsets(model)
	local st = model and registry[model]
	if not st or not st.nozzles then return {} end
	return table.clone(st.nozzles)
end

function Visuals.place(model, cframe)
	local root = model and model.PrimaryPart
	if not root then return end
	if root.Anchored and RunService:IsRunning() and model:IsDescendantOf(workspace) then
		root.CFrame = cframe
	else
		model:PivotTo(cframe)
	end
end

-- The licence plate text: the owner's Roblox username (already approved text), upper case,
-- letters / digits / underscores only, at most 10 characters so it fits the plate.
-- VIP pass (ProgressConfig.Passes.VIP, economy v2 2026-10-23): a small gold VIP badge at the
-- plate's left and the name moved right. vip = nil reads the named player's VIP attribute (every
-- caller passes a player's name) and follows it while the car exists (bought mid-session).
-- The VIP plate is gold and shiny (2026-10-24, user: "make the plate like gold and shiny or
-- something"): the plate part turns gold with some reflectance, and the PlateText SurfaceGui gets a
-- gold face ("VipFace": a vertical light-gold -> gold -> dark-gold gradient) under the letters,
-- self-lit enough (LightInfluence 0.35) to read gold by day and night, with a white band sweeping
-- across it every 2.5 s (a UIGradient tagged PLATE_SHINE_TAG, moved by one client loop at 30 Hz for
-- plates within PLATE_SHINE_RANGE of the camera). The badge flips to ink with gold letters so it
-- still stands out on the gold. Non-VIP plates are exactly as before. No Neon. (SurfaceGuis do not
-- draw in a ViewportFrame: the shop's preview draws its own plate, UI/ItemVisual.)
local PLATE_VIP = {
	gold = Color3.fromRGB(236, 190, 70), ink = Color3.fromRGB(40, 42, 47),
	plate = Color3.fromRGB(214, 166, 58), light = Color3.fromRGB(255, 232, 160),
	faceTop = Color3.fromRGB(255, 226, 140), faceMid = Color3.fromRGB(230, 182, 66), faceLow = Color3.fromRGB(160, 114, 30),
}
local PLATE_SHINE_TAG = "VipPlateShineV2" -- (its own: Visuals runs the same 30 Hz loop over "VipPlateShine", the Roadster's plates)
local PLATE_SHINE_RANGE = 160
local PLATE_SHINE_PERIOD = 2.5
local shineLoop = false
local function startPlateShine()
	if shineLoop or not RunService:IsClient() then return end
	shineLoop = true
	local CollectionService = game:GetService("CollectionService")
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1 / 30 then return end
		acc = 0
		local cam = workspace.CurrentCamera
		if not cam then return end
		local camPos = cam.CFrame.Position
		local t = os.clock()
		for _, g in CollectionService:GetTagged(PLATE_SHINE_TAG) do
			local part = g:FindFirstAncestorWhichIsA("BasePart")
			if part and part:IsDescendantOf(workspace) and (part.Position - camPos).Magnitude < PLATE_SHINE_RANGE then
				-- the band crosses in the first ~60 % of the period, then a pause off the plate
				local u = (t / PLATE_SHINE_PERIOD) % 1
				g.Offset = Vector2.new(-1.1 + u * 3.6, 0)
			end
		end
	end)
end
local function plateFace(gui)
	local face = Instance.new("Frame")
	face.Name = "VipFace"
	face.Size = UDim2.fromScale(1, 1)
	face.BorderSizePixel = 0
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.ZIndex = 0
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, PLATE_VIP.faceTop), ColorSequenceKeypoint.new(0.45, PLATE_VIP.faceMid),
		ColorSequenceKeypoint.new(1, PLATE_VIP.faceLow),
	})
	grad.Parent = face
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = face
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.Size = UDim2.fromScale(1, 1)
	shine.BorderSizePixel = 0
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.ZIndex = 0
	local sweep = Instance.new("UIGradient")
	sweep.Rotation = 18
	sweep.Offset = Vector2.new(-1.1, 0)
	sweep.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1), NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1),
	})
	sweep:AddTag(PLATE_SHINE_TAG)
	sweep.Parent = shine
	shine.Parent = face
	face.Parent = gui
	startPlateShine()
	return face
end
function Visuals.setPlate(model, text, vip)
	local st = model and registry[model]
	if not st or not st.plateText then return end
	local name = tostring(text or "")
	local s = string.gsub(string.upper(name), "[^%w_]", "")
	if #s > 10 then s = string.sub(s, 1, 10) end
	if vip == nil then
		local p = game:GetService("Players"):FindFirstChild(name)
		vip = p ~= nil and p:IsA("Player") and p:GetAttribute("VIP") == true
		if st.plateWatchName ~= name then
			if st.plateWatch then st.plateWatch:Disconnect() end
			st.plateWatch, st.plateWatchName = nil, name
			if p ~= nil and p:IsA("Player") then
				st.plateWatch = p:GetAttributeChangedSignal("VIP"):Connect(function()
					if model.Parent ~= nil and registry[model] == st then
						Visuals.setPlate(model, name)
					end
				end)
				model.Destroying:Once(function()
					if st.plateWatch then st.plateWatch:Disconnect() end
				end)
			end
		end
	end
	-- The 2:1 plate (RearMesh; st.plateTall): the name big across it; a VIP's badge above the name, not beside it
	local tall = st.plateTall == true
	for _, label in ipairs(st.plateText) do
		label.Text = s
		if tall then
			label.Size = UDim2.fromScale(0.9, if vip then 0.5 else 0.74)
			label.Position = UDim2.new(0.5, 0, if vip then 0.68 else 0.5, label.Position.Y.Offset)
		else
			label.Size = UDim2.fromScale(vip and 0.64 or 0.9, 0.7)
			label.Position = UDim2.new(vip and 0.63 or 0.5, 0, 0.5, label.Position.Y.Offset)
		end
	end
	local gui = st.plateText[1] and st.plateText[1].Parent
	local badge = gui and gui:FindFirstChild("VipBadge")
	if vip and gui and not badge then
		-- ink badge with gold letters (it sits on the gold face)
		badge = Instance.new("Frame")
		badge.Name = "VipBadge"
		badge.AnchorPoint = if tall then Vector2.new(0.5, 0) else Vector2.new(0, 0.5)
		badge.Position = if tall then UDim2.new(0.5, 0, 0, 12) else UDim2.new(0, 12, 0.5, 0)
		badge.Size = if tall then UDim2.fromOffset(84, 40) else UDim2.fromOffset(78, 50)
		badge.BackgroundColor3 = PLATE_VIP.ink
		badge.BorderSizePixel = 0
		badge.ZIndex = 2
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = badge
		local stroke = Instance.new("UIStroke")
		stroke.Color = PLATE_VIP.faceLow
		stroke.Thickness = 2
		stroke.Parent = badge
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(0.86, 0.8)
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(0.5, 0.5)
		t.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
		t.TextScaled = true
		t.TextColor3 = PLATE_VIP.gold
		t.Text = "VIP"
		t.ZIndex = 3
		t.Parent = badge
		badge.Parent = gui
	end
	if badge then badge.Visible = vip == true end
	-- the gold, shiny plate (VIP) or the plain light-grey one
	local licence = gui and gui.Parent
	if licence and licence:IsA("BasePart") then
		st.plateBase = st.plateBase or { color = licence.Color, refl = licence.Reflectance, light = gui.LightInfluence,
			glint = st.plateText[1].TextColor3 }
		local face = gui:FindFirstChild("VipFace")
		if vip and not face then
			face = plateFace(gui)
			if tall then
				-- the same shape as the plain 2:1 plate: inside the canvas, the same round corners, a darker gold rim
				face.AnchorPoint = Vector2.new(0.5, 0.5)
				face.Position = UDim2.fromScale(0.5, 0.5)
				face.Size = UDim2.new(1, -8, 1, -8)
				local corner = face:FindFirstChildOfClass("UICorner")
				if corner then corner.CornerRadius = UDim.new(0, RearMesh.FIT.plateCorner) end
				local rim = Instance.new("UIStroke")
				rim.Color = PLATE_VIP.faceLow
				rim.Thickness = 4
				rim.Parent = face
			end
		end
		if face then face.Visible = vip == true end
		licence.Color = if vip then PLATE_VIP.plate else st.plateBase.color
		licence.Reflectance = if vip then 0.25 else st.plateBase.refl
		gui.LightInfluence = if vip then 0.35 else st.plateBase.light
		st.plateText[1].TextColor3 = if vip then PLATE_VIP.light else st.plateBase.glint -- the emboss glint
	end
end

function Visuals.applyCustomization(model, equipped, Config)
	local st = model and registry[model]
	if not st or st.kind ~= "Roadster" then return end
	local paint = resolveColor(equipped, Config, "Paint", COLORS.Paint)
	local interior = resolveColor(equipped, Config, "Interior", COLORS.Ivory)
	local boost = resolveColor(equipped, Config, "BoostColor", COLORS.Boost)
	for _, p in ipairs(st.paint) do p.Color = paint end
	setGalaxy(st, paintGalaxy(equipped, Config))
	-- door shut lines: only a shade darker than the paint, never black
	local gap = paint:Lerp(COLORS.GapShade, 0.6) -- (0.32 on the wider lines)
	for _, p in ipairs(st.gaps) do p.Color = gap end
	-- the recessed plate area on the tail: a shade darker than the paint
	for _, p in ipairs(st.plateShade or {}) do p.Color = paint:Lerp(COLORS.GapShade, 0.14) end
	for _, p in ipairs(st.interior) do p.Color = interior end
	local accent = paintAccent(equipped, Config, paint)
	for _, l in ipairs(st.doorLines or {}) do
		l.fill.BackgroundColor3 = accent
		l.part.Color = accent:Lerp(Color3.new(0, 0, 0), 0.76)
	end
	tintJets(st, boost)
	-- The active deck wing works for any equipped wing item (shape "Track"); the base car keeps
	-- a plain deck (user: "No wing on base"). The finish colours its underside
	-- (CosmeticFxController) and its accent line (here).
	local wingId = equipped and (equipped.Wing or equipped.wing)
	local wingOn = wingId ~= nil and wingId ~= "None" and wingId ~= "Clean"
	-- (2026-11-13) an event's fixed wing (WING.fixed: the Admin Wing) stands in the deck wing's place: the lid stays shut and whole
	local fixed = WING.fixed(st, model, if wingOn then wingId else nil, if wingOn and equipped then equipped.WingFinish else nil, Config)
	if st.wing then st.wing.fixed = fixed ~= nil end
	setWingLook(st, wingOn and not fixed, equipped and equipped.WingFinish)
	if fixed and st.wing and (st.wing.held or st.wing.t ~= 0) then
		-- (the lid was out, by the car's speed or the garage turntable's loop: shut now, so the two never show together)
		st.wing.held = nil
		st.wing.t, st.wing.want = 0, 0
		poseWing(st.wing, 0, false)
	end
	model:SetAttribute("Wing", wingOn and (fixed or "Track") or "None")
	st.colors = { Paint = paint, Interior = interior, BoostColor = boost }
end

-- Rockets on/off. Off disables and clears every glow, column and particle immediately.
function Visuals.setFlight(model, on, roll)
	local st = model and registry[model]
	if not st or not st.jets then return end
	on = on == true
	st.rolling = roll == true or (type(roll) == "number" and roll > 0)
	if st.flight == on then return end
	st.flight = on
	for _, j in ipairs(st.jets) do
		j.glow.Transparency = on and 0 or 1
		j.glowGui.Enabled = on
		j.core.Transparency = on and 0.35 or 1
		j.light.Enabled = on
		for _, beam in ipairs(j.beams) do beam.Enabled = on end
		j.puffs.Enabled = on
		j.floor.Enabled = on
		if not on then
			j.puffs:Clear()
			j.floor:Clear()
			j.floor.Rate = 0
		end
	end
end

-- Lamps: braking lights the whole red lens and throws a strong red light behind, the reverse
-- lens lights while reversing, the headlight SpotLights shine only when it is dark (checked
-- about once a second). Only changes are written.
local Lighting = game:GetService("Lighting")
-- A ClockTime change (the lobby showcase's daytime override coming and going on PLAY) makes every
-- car re-check its night state on its next frame instead of up to a second later.
local lampClock = 0
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
	lampClock += 1
end)
local function setFaces(list, on)
	for _, l in ipairs(list) do
		l.fill.BackgroundColor3 = on and l.on or l.off
		l.gui.Brightness = on and l.onB or l.offB
	end
end
local function updateLamps(st, info)
	local L = st.lamps
	if not L or (#L.tail == 0 and #L.head == 0) then
		return
	end
	local brake = info.brake == true or (type(info.brake) == "number" and info.brake > 0.05)
	if brake ~= st.braking then
		st.braking = brake
		setFaces(L.tail, brake)
		for _, l in ipairs(L.tailGlow) do
			l.Brightness = brake and LAMP.Tail.brakeBrightness or LAMP.Tail.brightness
		end
	end
	local reverse = info.reverse == true
	if reverse ~= st.reversing then
		st.reversing = reverse
		setFaces(L.reverse, reverse)
		for _, l in ipairs(L.reverseGlow) do
			l.Enabled = reverse
		end
	end
	local now = os.clock()
	if now >= (st.nightCheck or 0) or st.lampClock ~= lampClock then
		st.nightCheck = now + 1
		st.lampClock = lampClock
		local t = Lighting.ClockTime
		local night = t < 6.4 or t > 17.7
		if night ~= st.night then
			st.night = night
			for _, s in ipairs(L.spots) do
				s.Enabled = night
			end
		end
	end
end

-- Doors for display (garage / showroom / tests): state "Open" (driver's door) | "Passenger" | "Both" |
-- "Closed" | nil (nil hands control back to Visuals.animate's info), style "Butterfly" |
-- "GullWing" | nil. They still ease in on the next Visuals.animate calls.
function Visuals.setDoors(model, state, style)
	local st = model and registry[model]
	if not st or not st.doors then return end
	st.doorOverride = state
	st.doorStyleOverride = style
end

-- The deck wing's accent line colour for a wing item (WingFinish id), for previews.
function Visuals.wingAccent(finish)
	return WING.accent[finish] or WING.accent.default
end

-- The deck wing for displays and tests: deployed true / false, or nil to hand control back to
-- Visuals.animate's info.wingDeploy. The pose always snaps (instant kept for old callers). It
-- only ever shows with a wing item equipped.
function Visuals.setWing(model, deployed, instant)
	local st = model and registry[model]
	local W = st and st.wing
	if not W then return end
	W.override = deployed
	if not W.held then
		local deploy = deployed
		if deploy == nil then
			deploy = W.lastDeploy
		end
		local want = if W.active then WING.amountOf(deploy) else 0
		W.t, W.want = want, want
		poseWing(W, want, false)
	end
end

-- The mesh lid's transform in the car's frame at progress p (0 shut .. 1 out), settling = the small
-- overshoot of a deploy: for display cars whose wing is baked out (UI/WingLoop moves their parts).
function Visuals.wingPose(p, settling)
	local z0 = Geometry.wingFrontZ()
	return wingTransform({ mesh = true, pivot = V3(0, Geometry.edgeY(0, z0), z0) }, p, settling == true)
end

-- True while the car shows a wing (a wing item equipped / previewed).
function Visuals.wingOn(model)
	local st = model and registry[model]
	return st ~= nil and st.wing ~= nil and st.wing.active == true
end

-- The garage turntable's out / in loop (Showroom): p = 0 stowed .. 1 out, settling = the small
-- overshoot of a deploy. While posed this way Visuals.animate / setWing leave the wing alone;
-- p = nil hands it back (snaps to the normal pose: out with a wing item, hidden without).
function Visuals.poseWingAt(model, p, settling)
	local st = model and registry[model]
	local W = st and st.wing
	if not W then return end
	if p == nil then
		if not W.held then return end
		W.held = nil
		local deploy = W.override
		if deploy == nil then
			deploy = W.lastDeploy ~= false
		end
		local want = (W.active and deploy) and 1 or 0
		W.t, W.want = want, want
		poseWing(W, want, false)
		return
	end
	W.held = true
	W.t = math.clamp(p, 0, 1)
	poseWing(W, W.t, settling == true)
end

-- The glass, three looks: "out" (tinted, GLASS_T), "see" (setInteriorView without the camera
-- inside, e.g. the showroom's top-down cabin view: lighter, GLASS_T_INTERIOR) and "in" (the camera
-- inside the cabin: first person, a passenger's own camera). Inside, every glass mesh turns
-- double-sided (the faces are single-sided, so the glass vanished from inside) and plain
-- SmoothPlastic at a low reflectance: the Glass material's background distortion jumps at every
-- panel border and read as cut lines across the windows, so from inside the canopy and the windows
-- read as one clean, evenly tinted sheet. The WedgePart fallback body's glass (hundreds of thin
-- slabs that read as cut-up bands from inside) is hidden from inside instead.
local GLASS_R_INSIDE = 0.04
local function applyGlassView(st)
	local mode = st.camInside == true and "in" or (st.interiorView == true and "see" or "out")
	if st.glassMode == mode then return end
	st.glassMode = mode
	st.glassBase = st.glassBase or {}
	for _, p in ipairs(st.glass) do
		if p:IsA("MeshPart") then
			local base = st.glassBase[p]
			if mode == "in" then
				if not base then
					st.glassBase[p] = { material = p.Material, reflectance = p.Reflectance }
				end
				p.Material = SMOOTH
				p.Reflectance = GLASS_R_INSIDE
				p.DoubleSided = true
				p.Transparency = GLASS_T_INTERIOR
			else
				if base then
					p.Material = base.material
					p.Reflectance = base.reflectance
					st.glassBase[p] = nil
				end
				p.DoubleSided = string.sub(p.Name, 1, 4) == "Door" -- (see buildBody)
				p.Transparency = mode == "see" and GLASS_T_INTERIOR or GLASS_T
			end
			if st.glassHidden and st.glassHidden[p] then p.Transparency = 1 end
		else
			p.Transparency = mode == "in" and 1 or (mode == "see" and GLASS_T_INTERIOR or GLASS_T)
		end
	end
end

-- One whole glass while both doors are shut (eleventh version, 2026-11-06, user: "fix the windshield that has small gaps i can see through it like its separated
-- not one piece"). The windshield, the roof, the rear glass and the door windows are separate meshes so the doors can take theirs, and two meshes meeting along
-- an edge leave pixel cracks there; GlassShut is the same glass uncut. Shut: it shows and the pieces hide; while either door is off its seat, the pieces show.
-- (Display cars whose doors UI/DoorLoop moves swap the same way there.)
syncGlassShut = function(st)
	local whole = st.glassWhole
	if not whole or not st.glassPieces then return end
	local D = st.doors
	local shut = not D or ((D[-1] == nil or D[-1].t <= 0) and (D[1] == nil or D[1].t <= 0))
	if st.glassShutOn == shut then return end
	st.glassShutOn = shut
	st.glassHidden = st.glassHidden or {}
	st.glassHidden[whole] = not shut
	for _, p in ipairs(st.glassPieces) do st.glassHidden[p] = shut end
	st.glassMode = nil -- (apply again)
	applyGlassView(st)
end

local function cameraInside(st)
	local cam = workspace.CurrentCamera
	local root = st.root
	if not cam or not root then return false end
	local lp = root.CFrame:PointToObjectSpace(cam.CFrame.Position)
	return math.abs(lp.X) < CABIN_BOX.x and lp.Y > CABIN_BOX.y0 and lp.Y < CABIN_BOX.y1
		and lp.Z > CABIN_BOX.z0 and lp.Z < CABIN_BOX.z1
end

-- Visuals.cameraInside(model) -> whether the camera was inside this car's cabin box at its last
-- animate (first person, a passenger's own camera): the cosmetic / jet lights under the car switch
-- off then, so they never tint the cabin (CosmeticFxController, ExhaustFxController).
function Visuals.cameraInside(model)
	local st = model and registry[model]
	return st ~= nil and st.camInside == true
end

-- The yoke's frame in the model (unturned) and its turn now (radians), for the first-person driver's
-- hands (DriverPoseController); nil for a car without a cabin.
function Visuals.yoke(model)
	local st = model and registry[model]
	if not st or not st.yoke then
		return nil, 0
	end
	return st.yokeFrame, st.yokeAngle
end

-- My first-person shake on this car's yoke (radians, DriverPoseController; 0 = none): the next animate draws
-- it on top of the yoke's logical turn, which it never changes (Visuals.yoke still returns that).
function Visuals.setYokeShake(model, a)
	local st = model and registry[model]
	if st then
		st.yokeShake = a
	end
end

-- info = {speed = studs/s, steer = -1..1, thrust = 0..1, time = s, height = studs above the road,
--         brake = 0..1 or bool, reverse = bool, doors = "Open" | "Passenger" | "Both" | nil,
--         doorStyle = "Butterfly" | "GullWing" | nil,
--         wingDeploy = bool or 0..1 (the deck wing: how far out; nil = deployed, for displays),
--         skipWheels = bool (the caller poses the wheel welds itself)}
function Visuals.animate(model, dt, info)
	local st = model and registry[model]
	if not st or st.kind ~= "Roadster" then return end
	info = info or {}
	dt = math.clamp(dt or 0, 0, 0.1)
	st.animAt = os.clock()
	local inside = cameraInside(st)
	if inside ~= st.camInside then
		st.camInside = inside
		applyGlassView(st)
		-- the headliner only from inside; the rear-view mirror shows everywhere (2026-10-24, user:
		-- "inside car add rooftop and mirror in view", replacing "remove the rear view mirror in
		-- the first person view entirely")
		applyRoofView(st)
	end
	driftGalaxy(st)
	st.spin = (st.spin + (info.speed or 0) * dt / G.RW) % (2 * math.pi)
	updateLamps(st, info)
	updateDoors(st, info, dt)
	syncGlassShut(st)
	updateWing(st, info, dt)
	local target = math.clamp(info.steer or 0, -1, 1)
	st.steer += (target - st.steer) * math.min(1, dt * 10)
	-- info.skipWheels: the caller poses these wheel welds itself this frame (CarVisualController's
	-- A-Chassis cars follow their physics wheels), so writing them here would be wasted work
	if not info.skipWheels then
		local steerCF = CFrame.Angles(0, -st.steer * STEER_MAX, 0)
		local spinCF = CFrame.Angles(-st.spin, 0, 0)
		for _, w in ipairs(st.wheels) do
			w.kWeld.C0 = w.front and w.base * steerCF or w.base
			w.tWeld.C0 = spinCF
		end
	end
	if st.yoke then
		-- clockwise (as the driver sees it) for a right turn; not eased like the wheels: it snaps to the
		-- steering (2026-11-20, user: "just jerkey arm animations so make the arms sharp"), drawn with my
		-- first-person shake on top (2026-11-21, setYokeShake): DriverPose.yokeTurn keeps the logical turn
		-- (what the lock and the steering follow) apart from the drawn one
		local drawn
		st.yokeAngle, drawn = DriverPose.yokeTurn(st.yokeAngle, target, dt, st.yokeShake)
		if st.yokeDrawn == nil or math.abs(drawn - st.yokeDrawn) > 1e-4 then
			st.yokeDrawn = drawn
			local turn = st.yokeFrame * CFrame.Angles(0, 0, drawn) * st.yokeInv
			for _, y in ipairs(st.yoke) do
				y.weld.C0 = turn * y.base
			end
		end
	end
	Visuals.animateJets(model, dt, info)
end

-- The vapor columns of a model with jets (Roadster, police cruisers) while flying.
function Visuals.animateJets(model, dt, info)
	local st = model and registry[model]
	if not st or not st.jets then return end
	info = info or {}
	if st.flight then
		local thrust = math.clamp(info.thrust or 1, 0, 1)
		local t = info.time or os.clock()
		local h = math.max(0, info.height or 0)
		local gain = st.rolling and 1.15 or 1
		-- Column ends 0.3 below the road, straight down in the car's frame, streaming back with speed.
		local back = math.clamp((info.speed or 0) * 0.022, 0, 3.2) * math.clamp((h + 0.3) / 6, 0.12, 1)
		local groundPos = V3(0, -(h + 0.3) - JET_CORE_Y, back)
		local floorPos = V3(0, -h + 0.12 - JET_CORE_Y, back)
		local width = 1.1 + math.min(h, 12) * 0.21
		local floorRate = h < 1.5 and (8 + 26 * (1 - h / 1.5)) * thrust or 0
		local lightScale = math.clamp(0.35 + h / 4, 0.35, 1) -- dimmer when the light sits right under the body
		for i, j in ipairs(st.jets) do
			local n = math.clamp(math.noise(t * 9 + i * 3.7, i * 1.31), -0.5, 0.5)
			j.ground.Position = groundPos
			j.floorAt.Position = floorPos
			j.beams[1].Width1 = width * (1 + 0.08 * n)
			j.beams[2].Width1 = width * 0.75
			j.coreMesh.Scale = V3(0.9 + 0.25 * n, 0.85 + 0.35 * thrust + 0.2 * n, 0.9 + 0.25 * n)
			j.light.Brightness = (0.6 + 0.7 * thrust + 0.3 * n) * gain * lightScale
			j.puffs.Rate = 12 + 16 * thrust
			j.floor.Rate = floorRate
		end
	end
end

function Visuals.setInteriorView(model, on)
	local st = model and registry[model]
	if not st or st.kind ~= "Roadster" then return end
	on = on == true
	if st.interiorView == on then return end
	st.interiorView = on
	applyGlassView(st)
	-- (the headliner follows the camera, not this view: the garage's top-down cabin view looks in
	-- from outside, so it stays hidden there and the seats show; see buildRoof)
	applyRoofView(st)
end

function Visuals.meshMode()
	return lastMode
end

-- Visuals.ensureMesh() -> boolean: whether a new build gets a smooth mesh body (BodyMode "Asset"
-- from the uploaded mesh assets, else "EditableMesh"); after a failed asset load (every
-- ASSET_RETRY s) or a momentary editable budget failure (every MESH_RETRY s) it retries, so
-- CarVisualController can swap a WedgePart-bodied car (BodyMode "Parts") for the real body.
Visuals.ensureMesh = ensureMesh

-- In the main game (2026-11-07, user: "clicking on the roadster v2 in shop sometimes is delayed and glitched"): the first build waited for every
-- download (body, wheels, back end, cabin: about a second here, more on a phone) inside the click. prefetch starts them all without waiting (Visuals'
-- prefetch("V2"): the shop opening); ready = a build now waits for none (loaded, or the body's load done and the rest not in flight).
function Visuals.prefetch()
	Visuals._prefetched = true
	cabinPrefetch()
	wheelPrefetch()
	RearMesh.prefetch()
	if not meshTemplates and not Visuals._bodyLoading and not forceParts() then
		task.spawn(function()
			Visuals._bodyLoading = coroutine.running()
			pcall(ensureMesh)
			Visuals._bodyLoading = nil
		end)
	end
end
function Visuals.ready()
	return Visuals._prefetched == true and Visuals._bodyLoading == nil and (meshTemplates ~= nil or forceParts()) and not wheelLoading and not cabinLoading
		and not RearMesh.busy()
end

-- Visuals.ensureCabin() -> boolean: whether a new build gets the mesh cabin (never waits: it starts
-- a load when one is due); CarVisualController rebuilds a car with CabinMode "Parts" once true.
function Visuals.ensureCabin()
	if cabinDebug then return true end
	if not cabinWanted() then return false end
	if cabinTemplates then return true end
	cabinPrefetch()
	return false
end

-- "Mesh" | "Parts": the cabin of the last build.
function Visuals.cabinMode()
	return lastCabin
end

-- Edit-mode lab previews only (build/tools/interior_mesh_upload.lua I.templates()): new builds use
-- these MeshParts (made from EditableMeshes) as the cabin meshes; nil goes back to normal.
function Visuals.debugCabinTemplates(templates)
	cabinDebug = templates
end

-- Visuals.ensureWheels() -> boolean: whether a new build gets the mesh wheels (never waits: it starts
-- a load when one is due); CarVisualController rebuilds a car with WheelMode "Parts" once true.
function Visuals.ensureWheels()
	if wheelDebug then return true end
	if not wheelsWanted() then return false end
	if wheelTemplates then return true end
	wheelPrefetch()
	return false
end

-- "Mesh" | "Parts": the wheels of the last build.
function Visuals.wheelMode()
	return lastWheels
end

-- Previews before an upload (build/tools/wheel_mesh_upload.lua W.templates()): new builds use these
-- MeshParts (made from EditableMeshes) as the wheel meshes; nil goes back to normal.
function Visuals.debugWheelTemplates(templates)
	wheelDebug = templates
end

-- The same for the back end (build/tools/rear_lab.lua): new builds use this MeshPart as the rear mesh.
function Visuals.debugRearTemplate(template)
	RearMesh.debug(template)
end

-- Traffic --------------------------------------------------------------------------------
-- CarPack meshes (Kale_3d, Creator Store, inspected in the user's CarPack place), wearing
-- the car's stud-free greyscale atlas (Shared/TrafficAtlases) tinted with the body colour;
-- the pack's own textures have lego studs baked in and are never used. Each entry:
-- {meshId, part size, pivot-relative position, raw mesh size, role}. SpecialMesh Scale
-- uses the inspected raw mesh size. The atlas carries windows, grille and lights.
local TRAFFIC = {
	sedan = { length = 27.578861, ground = 4.305135, atlas = TrafficAtlases.Korolla, parts = {
		{ 100670318238513, { 12.458634, 3.807061, 11.922915 }, { 0, 2.326968, 1.16671 }, { 22.58729, 6.902136, 21.616039 }, "trim" },
		{ 118455052472772, { 10.690441, 7.53715, 27.578861 }, { 0, 0.536559, 0 }, { 19.381586, 13.664724, 50 }, "body" },
		{ 124681925929598, { 10.571978, 3.883661, 3.883661 }, { 0, -2.363304, -8.168373 }, { 19.166813, 7.041011, 7.04101 }, "wheel" },
		{ 135469103619096, { 10.571978, 3.883661, 3.883661 }, { 0, -2.363304, 7.87944 }, { 19.166813, 7.041011, 7.04101 }, "wheel" },
	} },
	suv = { length = 28.636856, ground = 5.08083, atlas = TrafficAtlases.Cully, parts = {
		{ 78784908414572, { 11.932095, 1.20512, 0.982557 }, { 0, 2.044919, -3.397644 }, { 20.833458, 2.104142, 1.715546 }, "trim" },
		{ 106123872103274, { 10.925848, 8.500276, 28.636856 }, { 0, 0.596575, 0 }, { 19.07655, 14.841496, 50 }, "body" },
		{ 94398661372826, { 10.501827, 0.378233, 3.494407 }, { 0, 0.872867, 0.634727 }, { 18.336208, 0.660395, 6.101241 }, "trim" },
		{ 132249015330811, { 10.760838, 4.482385, 4.482385 }, { 0, -2.839638, -9.496275 }, { 18.788441, 7.826251, 7.826251 }, "wheel" },
		{ 80591352074864, { 10.760838, 4.482385, 4.482385 }, { 0, -2.839638, 8.233757 }, { 18.788441, 7.826251, 7.826251 }, "wheel" },
	} },
	sports = { length = 25, ground = 3.01101, atlas = TrafficAtlases.Laventador, parts = {
		{ 84446947231777, { 11.539127, 5.379607, 25 }, { 0, 0.321207, 0 }, { 23.078255, 10.759213, 50 }, "body" },
		{ 99882710275303, { 10.593035, 3.413696, 3.394995 }, { 0, -1.304162, -6.463448 }, { 21.186069, 6.827392, 6.78999 }, "wheel" },
		{ 88927039117677, { 10.593035, 3.413696, 3.394996 }, { 0, -1.304162, 7.633232 }, { 21.186069, 6.827392, 6.789991 }, "wheel" },
	} },
}
-- Lamp placements after normalising to 15.5 studs: {x, y, z, width, height}, mirrored on x.
local LAMPS = {
	sedan = { tail = { 2.15, 2.92, 7.62, 1.0, 0.2 }, head = { 2.15, 2.25, -7.62, 0.95, 0.16 } },
	suv = { tail = { 2.62, 3.15, 7.62, 0.3, 0.9 }, head = { 2.25, 2.75, -7.66, 1.0, 0.18 } },
	sports = { tail = { 2.35, 1.95, 7.6, 1.1, 0.14 }, head = { 2.3, 1.85, -7.55, 1.0, 0.12 } },
}
-- Same values as Config.TrafficColors.
local TRAFFIC_COLORS = {
	Color3.fromRGB(211, 220, 228), Color3.fromRGB(47, 64, 91), Color3.fromRGB(191, 66, 48), Color3.fromRGB(217, 170, 63),
	Color3.fromRGB(65, 105, 101), Color3.fromRGB(98, 92, 120), Color3.fromRGB(45, 49, 57), Color3.fromRGB(164, 171, 181),
}
-- Police cruisers are the pack's Tesla Model 3 in white with navy door bands. The old
-- cruiser was the black Korolla, whose big hexagonal grille read as a black blob from the
-- front (user: "fix the police front"); the Tesla's smooth nose has no grille.
local POLICE_CAR = "Tesla"
-- Jet nozzles under the cruiser's sills, inboard of the wheels (front-left, front-right,
-- rear-left, rear-right).
local POLICE_JETS = { { -2.7, -3.3 }, { 2.7, -3.3 }, { -2.7, 3.5 }, { 2.7, 3.5 } }
local function carPackShape(name)
	local d = TrafficCars.Cars[name]
	local parts, bodyWidth, bodyVolume = {}, 0, 0
	for _, e in d.parts do
		local wheel = math.abs(e[4] - e[5]) < 0.3 and e[4] > 2.5 and e[7] < 0
		table.insert(parts, { e[1], { e[3], e[4], e[5] }, { e[6], e[7], e[8] }, { e[9], e[10], e[11] }, if wheel then "wheel" else "body" })
		if not wheel and e[3] * e[4] * e[5] > bodyVolume then
			bodyVolume, bodyWidth = e[3] * e[4] * e[5], e[3]
		end
	end
	return { length = d.size[3], ground = d.size[2] / 2, height = d.size[2], bodyWidth = bodyWidth, atlas = TrafficAtlases[name], parts = parts }
end
TRAFFIC.police = carPackShape(POLICE_CAR)
local POLICE_BODY = Color3.fromRGB(194, 199, 208) -- not pure white: that blooms in desert sun
local POLICE_PANEL = Color3.fromRGB(26, 44, 96)
local BARRIER_WHITE = Color3.fromRGB(222, 225, 230)
local RED_ON, RED_OFF = Color3.fromRGB(255, 34, 44), Color3.fromRGB(70, 12, 14)
local BLUE_ON, BLUE_OFF = Color3.fromRGB(40, 110, 255), Color3.fromRGB(12, 22, 66)
local AMBER_ON, AMBER_OFF = Color3.fromRGB(255, 176, 0), Color3.fromRGB(80, 50, 6)

local function trafficColor(colorIndex)
	if typeof(colorIndex) == "Color3" then return colorIndex end
	local n = tonumber(colorIndex) or 1
	return TRAFFIC_COLORS[(math.floor(n) - 1) % #TRAFFIC_COLORS + 1]
end

local function normaliseKind(kind)
	if type(kind) == "number" then return ({ "sedan", "suv", "sports" })[(math.floor(kind) - 1) % 3 + 1], false, false end
	local key = string.lower(tostring(kind or "sedan"))
	if key == "police" or key == "cop" then return "police", true, false end
	if key == "roadblock" then return "police", true, true end
	if key == "van" or key == "truck" or key == "suv" then return "suv", false, false end
	if key == "sports" or key == "sport" then return "sports", false, false end
	return "sedan", false, false
end

local function buildPoliceKit(b, st, roadblock, shape, scale)
	local roof = shape.height * scale
	local half = shape.bodyWidth * scale / 2
	-- Livery: navy door band on the white cruiser (kept to the widest, flattest part of the doors).
	for _, side in ipairs({ -1, 1 }) do
		b:part("LiveryDoor", V3(0.05, 0.8, 4.0), CF(side * (half - 0.07), roof * 0.4, 0.3), POLICE_PANEL, SMOOTH)
	end
	b:part("LightbarBase", V3(3.4, 0.14, 0.75), CF(0, roof + 0.02, 0.3), COLORS.Trim, SMOOTH)
	-- lit lenses, not Neon (user: no Neon bloom): the colour swaps and a PointLight does the glow
	local red = b:part("PoliceRed", V3(1.45, 0.24, 0.62), CF(-0.85, roof + 0.21, 0.3), RED_ON, SMOOTH, { shadow = false })
	local blue = b:part("PoliceBlue", V3(1.45, 0.24, 0.62), CF(0.85, roof + 0.21, 0.3), BLUE_ON, SMOOTH, { shadow = false })
	local redLight = Instance.new("PointLight")
	-- Soft: on the white body anything stronger washes the whole car pink.
	redLight.Color, redLight.Range, redLight.Brightness, redLight.Shadows = RED_ON, 11, 1.1, false
	redLight.Parent = red
	local blueLight = Instance.new("PointLight")
	blueLight.Color, blueLight.Range, blueLight.Brightness, blueLight.Shadows = BLUE_ON, 11, 1.1, false
	blueLight.Parent = blue
	st.red, st.blue, st.redLight, st.blueLight = red, blue, redLight, blueLight
	if roadblock then
		-- Low striped barrier behind the cruiser (the side the player approaches from).
		local z = 8.7
		local width, stripes = 9.2, 8
		for i = 1, stripes do
			local x = -width / 2 + (i - 0.5) * width / stripes
			b:part("BarrierStripe", V3(width / stripes, 0.55, 0.16), CF(x, 1.08, z),
				i % 2 == 0 and BARRIER_WHITE or Color3.fromRGB(214, 36, 40), SMOOTH)
		end
		st.amber = {}
		for _, x in ipairs({ -3.7, 3.7 }) do
			b:part("BarrierPost", V3(0.22, 1.36, 0.22), CF(x, 0.68, z - 0.02), COLORS.Trim, SMOOTH)
			st.amber[#st.amber + 1] = b:part("BarrierLamp", V3(0.36, 0.3, 0.3), CF(x, 1.52, z - 0.02), AMBER_ON, NEON, { shadow = false })
		end
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness, glow.Shadows = AMBER_ON, 12, 1.6, false
		glow.Parent = st.amber[1]
		st.amberLight = glow
		for _, x in ipairs({ -2.8, 0, 2.8 }) do
			b:part("RoadFlare", V3(0.5, 0.12, 0.12), CF(x, 0.07, z + 1.6) * CFrame.Angles(0, rad(x * 9), 0), RED_ON, NEON, { shadow = false })
		end
	end
end

function Visuals.createTraffic(parent, kind, colorIndex)
	local key, police, roadblock = normaliseKind(kind)
	local data = TRAFFIC[key]
	local name = roadblock and "PoliceRoadblock" or police and "PoliceCruiser" or "Traffic_" .. key
	local b = newBuilder(name)
	local m = b.model
	m:SetAttribute("VehicleType", roadblock and "Roadblock" or police and "Police" or key)
	m:SetAttribute("Length", 15.5)
	m:SetAttribute("Width", 7)
	local st = { kind = "Traffic", police = police, body = {}, phase = -1 }
	local scale = 15.5 / data.length
	local color = police and POLICE_BODY or trafficColor(colorIndex)
	for index, entry in ipairs(data.parts) do
		local sz, pos, native, role = entry[2], entry[3], entry[4], entry[5]
		local partColor = role == "body" and color or role == "wheel" and COLORS.Wheel or COLORS.Trim
		local p = b:part(role == "wheel" and "WheelAxle" or "CarPackBody" .. index, V3(sz[1], sz[2], sz[3]) * scale,
			CF(pos[1] * scale, (pos[2] + data.ground) * scale, pos[3] * scale), partColor, SMOOTH)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = "rbxassetid://" .. entry[1]
		mesh.Scale = V3(sz[1] / native[1], sz[2] / native[2], sz[3] / native[3]) * scale
		if data.atlas then
			mesh.TextureId = "rbxassetid://" .. data.atlas
			-- Wheels keep the atlas's own greys; everything else wears the paint.
			if role ~= "wheel" then
				mesh.VertexColor = V3(color.R, color.G, color.B)
			end
		end
		mesh.Parent = p
		if role ~= "wheel" then table.insert(st.body, p) end
	end
	if not data.atlas then
		-- Flat fallback only: the atlas has the lamps baked in.
		local lamps = LAMPS[key]
		for _, side in ipairs({ -1, 1 }) do
			local t, h = lamps.tail, lamps.head
			b:part("TailLight", V3(t[4], t[5], 0.12), CF(side * t[1], t[2], t[3]), COLORS.TailLight, NEON, { shadow = false })
			b:part("HeadLight", V3(h[4], h[5], 0.12), CF(side * h[1], h[2], h[3]), COLORS.HeadLight, NEON, { shadow = false })
		end
	end
	if police then buildPoliceKit(b, st, roadblock, data, scale) end
	if police and not roadblock then
		-- the same four down-firing vapor jets as the Roadster: police cruisers fly too
		st.jets, st.nozzles, st.flight = {}, {}, false
		buildJets(b, st, POLICE_JETS)
		tintJets(st, COLORS.Boost)
	end
	register(m, st)
	m.Parent = parent
	return m
end

function Visuals.setTrafficColor(model, colorIndex)
	local st = model and registry[model]
	if not st or st.kind ~= "Traffic" or st.police then return end
	local color = trafficColor(colorIndex)
	for _, p in ipairs(st.body) do
		p.Color = color
		local mesh = p:FindFirstChildOfClass("SpecialMesh")
		if mesh and mesh.TextureId ~= "" then mesh.VertexColor = V3(color.R, color.G, color.B) end
	end
end

function Visuals.setPoliceLights(model, t)
	local st = model and registry[model]
	if not st or not st.police or not st.red then return end
	local phase = math.floor((t or 0) * 8) % 8
	if phase == st.phase then return end
	st.phase = phase
	local redOn = phase == 0 or phase == 2
	local blueOn = phase == 4 or phase == 6
	st.red.Color = redOn and RED_ON or RED_OFF
	st.blue.Color = blueOn and BLUE_ON or BLUE_OFF
	st.redLight.Enabled = redOn
	st.blueLight.Enabled = blueOn
	if st.amber then
		local amberOn = phase < 4
		for _, lamp in ipairs(st.amber) do lamp.Color = amberOn and AMBER_ON or AMBER_OFF end
		st.amberLight.Enabled = amberOn
	end
end

return Visuals
