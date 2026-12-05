-- build_garage.lua: the tuning shop's new look (Workspace.Map.Upgrade.TuningShop). Run in Studio's EDIT mode, from
-- execute_luau or the command bar: re-runnable, it throws its own Skin folder away and builds it again.
-- Nothing a car, a cop or a person can touch changes: the shell (WallBack / North / South, FrontLeft / Right, Header,
-- Roof, Floor, Apron, Curb, LiftPost) keeps its size, place and collision, so the bay, GarageZone and the stored ride
-- faces stay valid. What you see is a skin of non-colliding, non-query parts round it. See PORT.md.

local CollectionService = game:GetService("CollectionService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SKIN = "Skin"
local shop = _G.GarageShop or workspace.Map.Upgrade.TuningShop -- (_G.GarageShop: a copy, to test the build on)
local pivot0 = shop:GetPivot()

ChangeHistoryService:SetWaypoint("Before garage skin")

----------------------------------------------------------------------------------------
-- The shell's numbers (home.lua): hall x -322..-232, z 490..580, 24 tall, 2 thick; bay z 518..552, 15 tall.
----------------------------------------------------------------------------------------
local FX, BX, NZ, SZ, H = -232, -322, 490, 580, 24
local BAY_Z0, BAY_Z1, BAY_H = 518, 552, 15
local MID = (BAY_Z0 + BAY_Z1) / 2

-- the design's numbers
local BAND0, TOP = 20, 27.5 -- the head band round the building (its top is the parapet)
local BAND_OUT = 1.1 -- the band stands this far out of the shell's plane (past the roof's 1 stud overhang)
local PL0, PL1 = 0.36, 1.7 -- plinth
local GLASS_TO = -254 -- the corner glazing runs back along the sides to here
local PORTAL_Z0, PORTAL_Z1, PORTAL_OUT, PORTAL_TOP = 513, 557, 2.5, 35.5
local PX = FX + PORTAL_OUT -- the portal's front plane
local CANOPY_Y, CANOPY_T, CANOPY_OUT = 16.2, 0.8, 16
local BEAMS = { -254.6, -272, -290, -308 }
local STRIPS = { MID - 26, MID - 13, MID, MID + 13, MID + 26 }
-- The hall's lamps, on day and night. Below about graphics level 5 a PointLight spreads flat over everything in its range:
-- the two strong ones this began with turned walls, ceiling and floor one grey on phones. A SpotLight keeps its falloff
-- there, so spots shape the hall at every level and the one PointLight is only a weak fill.
local FILL = { at = Vector3.new(-281, 14, MID), range = 52, brightness = 0.8 }
local DOWN_X, DOWN_Z = { -262, -292 }, { MID - 13, MID + 13 } -- four over the floor
local DOWN = { y = 14, angle = 140, range = 40, brightness = 5 }
local WASH = { at = Vector3.new(-281, 12, MID), angle = 140, range = 60, brightness = 0.7 } -- the two side walls (more goes flat grey on phones)
local GLOW = { at = Vector3.new(-310.5, 12, MID), angle = 170, range = 32, brightness = 0.8 } -- the back wall, from behind the lift, so the lift stays red at night
local LIFT_ID, LIFT_SCALE, LIFT_YAW = 10130240891, 1.25, 90
local PORTAL_VARIANT = "Roof"

-- colours
local RGB = Color3.fromRGB
local C = {
	Wall = RGB(92, 96, 104), -- ribbed metal (variant Roof)
	Band = RGB(198, 202, 208), -- light composite panel
	Plinth = RGB(66, 68, 72),
	Dark = RGB(30, 32, 37), -- anodised frames
	Portal = RGB(36, 38, 44),
	Glass = RGB(58, 80, 100),
	Canopy = RGB(216, 219, 224),
	Soffit = RGB(228, 234, 248),
	Beam = RGB(64, 68, 76),
	Ceiling = RGB(44, 46, 52),
	Floor = RGB(142, 146, 152),
	RoofDeck = RGB(96, 100, 106),
	Pad = RGB(56, 60, 68),
	Forecourt = RGB(150, 152, 156),
	Cyan = RGB(95, 227, 255),
	Red = RGB(224, 49, 59),
	Led = RGB(236, 241, 255),
	Housing = RGB(38, 40, 44),
	Joint = RGB(120, 124, 130),
}
local M = Enum.Material

----------------------------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------------------------
local SMOOTH = Enum.SurfaceType.Smooth
local skin = shop:FindFirstChild(SKIN)
if skin then
	skin:Destroy()
end
skin = Instance.new("Folder")
skin.Name = SKIN

local count = { parts = 0, guis = 0, lights = 0 }

local function box(parent: Instance, name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface, p.BottomSurface = SMOOTH, SMOOTH
	p.Size = Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0))
	p.CFrame = CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	p.Material = M.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	count.parts += 1
	return p
end

-- a strip that reads self-lit day and night, by a SurfaceGui on the one face that shows (no Neon: the user's rule)
local function litFace(p: BasePart, face: Enum.NormalId, color: Color3, bright: number?)
	local g = Instance.new("SurfaceGui")
	g.Name = "Lit"
	g.Face = face
	g.LightInfluence = 0
	g.Brightness = bright or 1.15
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 4
	g.MaxDistance = 1000
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.Parent = g
	g.Parent = p
	count.guis += 1
end
local function lit(parent: Instance, name: string, face: Enum.NormalId, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3, bright: number?): Part
	-- (the part itself stays dark: a pale strip beside a lamp blooms in blobs at phone graphics; the gui face is the light)
	local p = box(parent, name, x0, x1, y0, y1, z0, z1, { Color = C.Housing })
	litFace(p, face, color, bright)
	return p
end
local function light(parent: BasePart, range: number, brightness: number, color: Color3, nightOnly: boolean)
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = false
	l.Parent = parent
	if nightOnly then
		CollectionService:AddTag(l, "NightLight")
	end
	count.lights += 1
	return l
end
local function spot(parent: Instance, face: Enum.NormalId, angle: number, range: number, brightness: number, color: Color3)
	local l = Instance.new("SpotLight")
	l.Face = face
	l.Angle = angle
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = false
	l.Parent = parent
	count.lights += 1
	return l
end
local function lamp(parent: BasePart, at: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = "Lamp"
	a.Parent = parent
	a.WorldPosition = at
	return a
end
local function bar(parent: Instance, name: string, a: Vector3, b: Vector3, t: number, props: { [string]: any }): Part
	local p = box(parent, name, 0, t, 0, t, 0, (b - a).Magnitude, props)
	p.CFrame = CFrame.lookAt((a + b) / 2, b)
	return p
end

local Face = Enum.NormalId

----------------------------------------------------------------------------------------
-- The old look goes
----------------------------------------------------------------------------------------
for _, c in shop:GetChildren() do
	if c.Name == "Window" or c.Name == "BayFrame" or c.Name == "RoofStripe" or c.Name == "Wrench" or c.Name == "BackGlow" or c.Name == "CeilingLight" or c.Name == "PadEdge" then
		c:Destroy()
	end
end

----------------------------------------------------------------------------------------
-- The shell: same boxes. Where the skin replaces a wall the box is collision only.
----------------------------------------------------------------------------------------
for _, n in { "WallNorth", "WallSouth", "FrontLeft", "FrontRight" } do
	local w = shop[n]
	w.Transparency = 1
	w.CastShadow = false
end
local wallRibs = { Material = M.Metal, MaterialVariant = "Roof", Color = C.Wall }
shop.WallBack.Color = C.Wall
shop.Header.Color = C.Portal
shop.Roof.Color = C.RoofDeck -- colour only on anything a tyre touches (its Material stays)
shop.Floor.Color = C.Floor

----------------------------------------------------------------------------------------
-- Walls: ribbed metal behind the glass corners, plinth, pilasters
----------------------------------------------------------------------------------------
local walls = Instance.new("Folder")
walls.Name = "Walls"
walls.Parent = skin
local function solid(props)
	local t = table.clone(props)
	t.CastShadow = true
	return t
end
box(walls, "SideNorth", BX - 0.1, GLASS_TO, 0.1, H - 0.05, NZ - 0.1, NZ + 2.1, solid(wallRibs))
box(walls, "SideSouth", BX - 0.1, GLASS_TO, 0.1, H - 0.05, SZ - 2.1, SZ + 0.1, solid(wallRibs))
local plinth = { Material = M.Concrete, MaterialVariant = "Concrete 1", Color = C.Plinth }
box(walls, "Plinth", BX - 0.3, FX + 0.3, PL0, PL1, NZ - 0.3, NZ + 1, plinth)
box(walls, "Plinth", BX - 0.3, FX + 0.3, PL0, PL1, SZ - 1, SZ + 0.3, plinth)
box(walls, "Plinth", BX - 0.3, BX + 1, PL0, PL1, NZ + 1, SZ - 1, plinth)
box(walls, "Plinth", FX - 1, FX + 0.3, PL0, PL1, NZ + 1, PORTAL_Z0, plinth)
box(walls, "Plinth", FX - 1, FX + 0.3, PL0, PL1, PORTAL_Z1, SZ - 1, plinth)
local darkFrame = { Material = M.Metal, Color = C.Dark }
for _, x in { GLASS_TO - 0.55, -272, -290, -308, BX + 0.6 } do
	box(walls, "Pilaster", x - 0.6, x + 0.6, PL1, BAND0, NZ - 0.5, NZ - 0.05, darkFrame)
	box(walls, "Pilaster", x - 0.6, x + 0.6, PL1, BAND0, SZ + 0.05, SZ + 0.5, darkFrame)
end
for _, z in { NZ + 18, NZ + 36, NZ + 54, NZ + 72 } do
	box(walls, "Pilaster", BX - 0.5, BX - 0.05, PL1, BAND0, z - 0.6, z + 0.6, darkFrame)
end

----------------------------------------------------------------------------------------
-- The head band: one bright line round the building, its top the parapet
----------------------------------------------------------------------------------------
local band = Instance.new("Folder")
band.Name = "Band"
band.Parent = skin
local bandP = { Material = M.SmoothPlastic, Color = C.Band, CastShadow = true } -- (not Metal: its inner faces flared white in the sun)
box(band, "Band", FX - 1.4, FX + BAND_OUT, BAND0, TOP, NZ - BAND_OUT, SZ + BAND_OUT, bandP)
box(band, "Band", BX - BAND_OUT, BX + 1.4, BAND0, TOP, NZ - BAND_OUT, SZ + BAND_OUT, bandP)
box(band, "Band", BX + 1.4, FX - 1.4, BAND0, TOP, NZ - BAND_OUT, NZ + 0.4, bandP)
box(band, "Band", BX + 1.4, FX - 1.4, BAND0, TOP, SZ - 0.4, SZ + BAND_OUT, bandP)
-- panel joints over the pilasters, so the long sides read at the scale of the wall under them
for _, x in { GLASS_TO - 0.55, -272, -290, -308 } do
	box(band, "Joint", x - 0.08, x + 0.08, BAND0 + 1, TOP - 0.05, NZ - BAND_OUT - 0.04, NZ - BAND_OUT + 0.1, { Color = C.Joint })
	box(band, "Joint", x - 0.08, x + 0.08, BAND0 + 1, TOP - 0.05, SZ + BAND_OUT - 0.1, SZ + BAND_OUT + 0.04, { Color = C.Joint })
end
-- a thin red line along its lower edge (what is left of the old roof stripe)
lit(band, "RedLine", Face.Right, FX + BAND_OUT, FX + BAND_OUT + 0.08, BAND0 + 0.5, BAND0 + 0.9, NZ - BAND_OUT, PORTAL_Z0, C.Red)
lit(band, "RedLine", Face.Right, FX + BAND_OUT, FX + BAND_OUT + 0.08, BAND0 + 0.5, BAND0 + 0.9, PORTAL_Z1, SZ + BAND_OUT, C.Red)
lit(band, "RedLine", Face.Front, BX - BAND_OUT, FX + BAND_OUT, BAND0 + 0.5, BAND0 + 0.9, NZ - BAND_OUT - 0.08, NZ - BAND_OUT, C.Red)
lit(band, "RedLine", Face.Back, BX - BAND_OUT, FX + BAND_OUT, BAND0 + 0.5, BAND0 + 0.9, SZ + BAND_OUT, SZ + BAND_OUT + 0.08, C.Red)
lit(band, "RedLine", Face.Left, BX - BAND_OUT - 0.08, BX - BAND_OUT, BAND0 + 0.5, BAND0 + 0.9, NZ - BAND_OUT, SZ + BAND_OUT, C.Red)

----------------------------------------------------------------------------------------
-- Glass: the two front corners wrap round, see-through into the hall
----------------------------------------------------------------------------------------
local glazing = Instance.new("Folder")
glazing.Name = "Glazing"
glazing.Parent = skin
local glassP = { Material = M.SmoothPlastic, Color = C.Glass, Transparency = 0.55, Reflectance = 0.25 } -- (not Glass: the hall's lamps flare white in it)
local function corner(zOuter: number, zIn: number, sign: number)
	-- zOuter: the side wall's plane; zIn: where the front run ends at the portal; sign: +1 north (z grows inward)
	local zFront0 = zOuter + sign * 0.5
	local paneZ = zOuter + sign * 0.5
	-- front run (each piece ends inside what it meets, at its own depth: no two end faces in one plane)
	local z0, z1 = math.min(zFront0, zIn + sign * 0.1), math.max(zFront0, zIn + sign * 0.1)
	box(glazing, "Glass", FX - 0.6, FX - 0.4, PL1 - 0.2, BAND0 + 0.2, z0, z1, glassP)
	-- side run
	box(glazing, "Glass", GLASS_TO - 0.1, FX - 0.5, PL1 - 0.25, BAND0 + 0.25, paneZ - 0.1, paneZ + 0.1, glassP)
	-- corner post
	local cz0, cz1 = math.min(zOuter - sign * 0.1, zOuter + sign), math.max(zOuter - sign * 0.1, zOuter + sign)
	box(glazing, "Frame", FX - 1, FX + 0.1, PL1, BAND0, cz0, cz1, darkFrame)
	-- mullions: front run
	local nFront = 4
	for k = 1, nFront - 1 do
		local z = zFront0 + (zIn - zFront0) * k / nFront
		box(glazing, "Frame", FX - 0.9, FX + 0.1, PL1, BAND0, z - 0.2, z + 0.2, darkFrame)
	end
	-- mullions: side run
	local nSide = 4
	for k = 1, nSide - 1 do
		local x = FX - 1 + (GLASS_TO - (FX - 1)) * k / nSide
		local mz0, mz1 = zOuter - sign * 0.1, zOuter + sign * 0.9
		box(glazing, "Frame", x - 0.2, x + 0.2, PL1, BAND0, math.min(mz0, mz1), math.max(mz0, mz1), darkFrame)
	end
	-- transoms (a little shallower than the mullions they cross)
	local ty = 14
	local tzA = zOuter + sign * 0.6
	local tz0, tz1 = math.min(tzA, zIn + sign * 0.05), math.max(tzA, zIn + sign * 0.05)
	box(glazing, "Frame", FX - 0.85, FX + 0.05, ty - 0.15, ty + 0.15, tz0, tz1, darkFrame)
	local sz0, sz1 = zOuter - sign * 0.05, zOuter + sign * 0.85
	box(glazing, "Frame", GLASS_TO - 0.05, FX - 1, ty - 0.15, ty + 0.15, math.min(sz0, sz1), math.max(sz0, sz1), darkFrame)
end
corner(NZ, PORTAL_Z0, 1)
corner(SZ, PORTAL_Z1, -1)

----------------------------------------------------------------------------------------
-- The portal: a dark frame through the band, the game's own wrench + gauge on it, a thin cyan line round the door
----------------------------------------------------------------------------------------
local portal = Instance.new("Folder")
portal.Name = "Portal"
portal.Parent = skin
local portalP = { Material = M.Metal, MaterialVariant = PORTAL_VARIANT, Color = C.Portal, CastShadow = true }
local PX0 = FX - 2.1
box(portal, "Jamb", PX0, PX, PL0, PORTAL_TOP, PORTAL_Z0, BAY_Z0 + 0.1, portalP)
box(portal, "Jamb", PX0, PX, PL0, PORTAL_TOP, BAY_Z1 - 0.1, PORTAL_Z1, portalP)
box(portal, "Lintel", PX0, PX, BAY_H - 0.1, PORTAL_TOP, BAY_Z0 + 0.1, BAY_Z1 - 0.1, portalP)
box(portal, "Cap", PX0 - 0.1, PX + 0.1, PORTAL_TOP, PORTAL_TOP + 0.3, PORTAL_Z0 - 0.1, PORTAL_Z1 + 0.1, { Material = M.Metal, Color = C.Band })
local LW = 0.6
lit(portal, "DoorLine", Face.Right, PX, PX + 0.1, 0.42, BAY_H + LW - 0.1, BAY_Z0 + 0.1 - LW, BAY_Z0 + 0.1, C.Cyan)
lit(portal, "DoorLine", Face.Right, PX, PX + 0.1, 0.42, BAY_H + LW - 0.1, BAY_Z1 - 0.1, BAY_Z1 - 0.1 + LW, C.Cyan)
lit(portal, "DoorLine", Face.Right, PX, PX + 0.1, BAY_H - 0.1, BAY_H + LW - 0.1, BAY_Z0 + 0.1, BAY_Z1 - 0.1, C.Cyan)
lit(portal, "DoorSoffit", Face.Bottom, FX - 0.5, FX + 1.5, BAY_H - 0.18, BAY_H - 0.1, BAY_Z0 + 0.1, BAY_Z1 - 0.1, C.Led)
-- the sign: an existing image (ProgressConfig / MenuKit icon_upgrades), no upload
local sign = box(portal, "Sign", PX, PX + 0.08, 21, 34.5, MID - 6.75, MID + 6.75, { Transparency = 1 })
do
	local g = Instance.new("SurfaceGui")
	g.Name = "SignFace"
	g.Face = Face.Right
	g.LightInfluence = 0
	g.Brightness = 1.2
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 24
	g.MaxDistance = 1000
	local im = Instance.new("ImageLabel")
	im.BackgroundTransparency = 1
	im.Size = UDim2.fromScale(1, 1)
	im.Image = "rbxassetid://90151392002149"
	im.ScaleType = Enum.ScaleType.Fit
	im.Parent = g
	g.Parent = sign
	count.guis += 1
end

----------------------------------------------------------------------------------------
-- The canopy over the drive-in, hung from the portal on two rods; the drive under it
----------------------------------------------------------------------------------------
local canopy = Instance.new("Folder")
canopy.Name = "Canopy"
canopy.Parent = skin
local CX1 = PX + CANOPY_OUT
local slab = box(canopy, "Slab", PX - 0.1, CX1, CANOPY_Y, CANOPY_Y + CANOPY_T, BAY_Z0 - 2, BAY_Z1 + 2, { Material = M.Metal, Color = C.Canopy, CastShadow = true })
lit(canopy, "CanopyEdge", Face.Right, CX1, CX1 + 0.06, CANOPY_Y + 0.2, CANOPY_Y + 0.6, BAY_Z0 - 2, BAY_Z1 + 2, C.Cyan)
for _, z in { MID - 13, MID, MID + 13 } do
	local s = lit(canopy, "SoffitLine", Face.Bottom, PX + 1, CX1 - 1, CANOPY_Y - 0.1, CANOPY_Y, z - 0.2, z + 0.2, C.Led)
	if z == MID then
		-- night only: a pool of light on the drive. The lamp sits over the slab, so it lights the ground and not the
		-- soffit right above it (under the slab it burned a white patch there on phone graphics)
		local a = Instance.new("Attachment")
		a.Name = "Lamp"
		a.Parent = s
		a.WorldPosition = Vector3.new((PX + CX1) / 2, CANOPY_Y + 2.2, z)
		light(a :: any, 24, 1.6, C.Led, true)
	end
end
local rod = { Material = M.Metal, Color = C.Dark }
for _, z in { BAY_Z0 + 1, BAY_Z1 - 1 } do
	bar(canopy, "Rod", Vector3.new(PX, 31, z), Vector3.new(CX1 - 1.5, CANOPY_Y + CANOPY_T, z), 0.32, rod)
end
box(canopy, "Forecourt", FX, CX1 + 10, -0.1, 0.4, BAY_Z0 - 1, BAY_Z1 + 1, { Material = M.Concrete, MaterialVariant = "Concrete 1", Color = C.Forecourt })

----------------------------------------------------------------------------------------
-- Inside: dark ceiling, portal beams over the pilasters, LED lines the length of the hall, always on
----------------------------------------------------------------------------------------
local inside = Instance.new("Folder")
inside.Name = "Inside"
inside.Parent = skin
box(inside, "Ceiling", BX + 2, FX - 2.1, H - 0.6, H - 0.4, NZ + 2.1, SZ - 2.1, { Color = C.Ceiling })
for _, x in BEAMS do
	box(inside, "Beam", x - 0.6, x + 0.6, BAND0 + 0.6, H - 0.6, NZ + 2.1, SZ - 2.1, { Material = M.Metal, Color = C.Beam })
end
for _, z in STRIPS do
	local s = lit(inside, "LedLine", Face.Bottom, BX + 4, FX - 4, BAND0 + 0.3, BAND0 + 0.5, z - 0.25, z + 0.25, C.Led)
	if z == MID then
		-- the light itself, well under the ceiling (none tagged NightLight: the hall is black by day without them)
		light(lamp(s, FILL.at) :: any, FILL.range, FILL.brightness, C.Led, false)
		for _, x in DOWN_X do
			for _, dz in DOWN_Z do
				spot(lamp(s, Vector3.new(x, DOWN.y, dz)), Face.Bottom, DOWN.angle, DOWN.range, DOWN.brightness, C.Led)
			end
		end
		local wash = lamp(s, WASH.at)
		spot(wash, Face.Front, WASH.angle, WASH.range, WASH.brightness, C.Led)
		spot(wash, Face.Back, WASH.angle, WASH.range, WASH.brightness, C.Led)
		spot(lamp(s, GLOW.at), Face.Left, GLOW.angle, GLOW.range, GLOW.brightness, C.Led)
	end
end

----------------------------------------------------------------------------------------
-- The lift: where the two posts stood. A Creator Store model (no scripts, stripped again here); the old boxes stay as
-- its collision, so a car stops where it always did.
----------------------------------------------------------------------------------------
do
	local ok, objs = pcall(function()
		return game:GetObjects("rbxassetid://" .. LIFT_ID)
	end)
	local m = ok and objs and objs[1]
	if m and m:IsA("Model") then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				d.CastShadow = false
				d.Massless = true
			elseif not (d:IsA("Model") or d:IsA("DataModelMesh") or d:IsA("SurfaceAppearance") or d:IsA("Folder")) then
				d:Destroy()
			end
		end
		m.Name = "Lift"
		m:ScaleTo(LIFT_SCALE)
		local cf, size = m:GetBoundingBox()
		-- its long side across the hall, standing on the floor
		local want = CFrame.new(-308, 0.42 + size.Y / 2, MID) * CFrame.Angles(0, math.rad(LIFT_YAW), 0)
		local rel = cf:Inverse() * m:GetPivot()
		m:PivotTo(want * rel)
		m.Parent = inside
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				count.parts += 1
			end
		end
		for _, n in shop:GetChildren() do
			if n.Name == "LiftPost" then
				n.Transparency = 1
				n.CastShadow = false
			end
		end
	else
		-- no model (LIFT_ID 0, or it failed to load): the old red boxes show again
		for _, n in shop:GetChildren() do
			if n.Name == "LiftPost" then
				n.Transparency = 0
				n.CastShadow = true
			end
		end
	end
end

----------------------------------------------------------------------------------------
-- The pad: same place, one lit face a line
----------------------------------------------------------------------------------------
local padP = shop:FindFirstChild("Pad")
if padP then
	-- (nothing touches or rays this part: CanCollide and CanQuery are off. SmoothPlastic under the lamps was one big glare)
	padP.Material = M.Rubber
	padP.Color = C.Pad
end
local P = if padP then padP.Position else Vector3.new(-248, 0.41, 535)
local px0, px1, pz0, pz1 = P.X - 12, P.X + 12, P.Z - 12, P.Z + 12
local yb, yt = 0.40, 0.52
local W = 0.6
lit(skin, "PadEdge", Face.Top, px0 - W / 2, px1 + W / 2, yb, yt, pz0 - W / 2, pz0 + W / 2, C.Cyan)
lit(skin, "PadEdge", Face.Top, px0 - W / 2, px1 + W / 2, yb, yt, pz1 - W / 2, pz1 + W / 2, C.Cyan)
lit(skin, "PadEdge", Face.Top, px0 - W / 2, px0 + W / 2, yb, yt, pz0 + W / 2, pz1 - W / 2, C.Cyan)
lit(skin, "PadEdge", Face.Top, px1 - W / 2, px1 + W / 2, yb, yt, pz0 + W / 2, pz1 - W / 2, C.Cyan)

----------------------------------------------------------------------------------------
-- The roof, for whoever climbs or flies: two long skylights
----------------------------------------------------------------------------------------
-- (the real Roof keeps its Metal: a tyre touches that one. This deck, 0.06 over it, is what you see; a big flat Metal plane
-- flares white from above)
box(skin, "RoofDeck", BX + 1.3, FX - 1.3, 25.45, 25.56, NZ + 0.3, SZ - 0.3, { Material = M.Concrete, Color = C.RoofDeck })
for _, z in { MID - 22, MID + 22 } do
	box(skin, "Skylight", -312, -246, 25.5 - 0.1, 26.3, z - 4, z + 4, { Material = M.Glass, Color = RGB(34, 42, 52), Reflectance = 0.08 })
end

skin.Parent = shop
if shop:GetPivot() ~= pivot0 then
	shop.WorldPivot = pivot0 -- the stored ride faces are in this space
end

----------------------------------------------------------------------------------------
-- Ride faces: what ridewalls.lua does for this model (the collision didn't move: they must come out the same)
----------------------------------------------------------------------------------------
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DriveConfig = require(Shared.DriveConfig)
local WallFaces = require(Shared.AChassis.WallFaces)
local B = DriveConfig.AChassis.BuildingRide
local was = shop:GetAttribute(WallFaces.ATTR)
local now = was
if shop:IsDescendantOf(workspace) then -- (rays need the world)
	local res = WallFaces.analyse(shop, B)
	now = res and WallFaces.encode(res)
	if now then
		shop:SetAttribute(WallFaces.ATTR, now)
	end
	shop:SetAttribute("RideDoors", true)
	CollectionService:AddTag(shop, B.Tag)
end

ChangeHistoryService:SetWaypoint("Garage skin")
local total = 0
for _, d in shop:GetDescendants() do
	if d:IsA("BasePart") then
		total += 1
	end
end
return string.format("skin %d parts, %d SurfaceGuis, %d lights; shop %d parts; pivot kept %s; ride faces same as before: %s\nwas %s\nnow %s", count.parts, count.guis, count.lights, total, tostring(shop:GetPivot() == pivot0), tostring(was == now), tostring(was), tostring(now))
