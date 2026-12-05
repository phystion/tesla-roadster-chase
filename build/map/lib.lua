-- build/map/lib.lua: shared helpers for the Roadster Escape map builders.
-- Run builders from Studio (Edit mode, Place1) through execute_luau:
--   local H = game:GetService("HttpService")
--   return loadstring(H:GetAsync("http://127.0.0.1:58761/build/map/<file>.lua", true))()
-- Full rebuild order (2026-10-20 late): materials -> npprops, fallprops and buildings (only
-- if ServerStorage.MapProps.NorthPole / .Fall / .Buildings are missing) -> terrain -> roads ->
-- city -> home -> industrial -> suburbs -> coast -> stunts -> escapes -> forest -> lighting
-- -> citystunts (the stunts agent's; reopens barriers, widens the tunnel) -> ground ->
-- finish -> ambient (VFX emitters, manholes) -> breakables (the props agent's) -> bounds -> verify. Terrain is not in
-- assets/Map.rbxm; terrain.lua regenerates it (then rerun stunts.lua, which carves the
-- bowl). Check workspace PlayLock first (Play blocks Edit).
-- Districts (Map folders): Downtown, Home, Upgrade, Industrial, Suburbs, Coast, Forest,
-- StuntPark, Venue.
-- Every builder owns one or more folders under workspace.Map and rebuilds them from
-- scratch, so a rebuild is always "run the file again". Hand edits made in Studio inside
-- a builder-owned folder are lost on rebuild: port them into the builder first.

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")

local L = {}
L.BASE = "http://127.0.0.1:58761/"

local V3, CF = Vector3.new, CFrame.new
L.V3, L.CF = V3, CF

function L.fetch(path: string): string
	return HttpService:GetAsync(L.BASE .. path, true)
end

-- Load a project Lua file as a function result (modules that need no require()).
function L.load(path: string)
	local src = L.fetch(path)
	local fn, err = loadstring(src, "=" .. path)
	assert(fn, err)
	return fn()
end

function L.roads()
	return L.load("src/Shared/RoadNetwork.lua")
end

----------------------------------------------------------------------------------------
-- Palette: fall city with a day-night cycle (2026-10-20; replaces the snowy palette, same keys)
----------------------------------------------------------------------------------------
local C = Color3.fromRGB
L.C = {
	Red = C(224, 49, 59), -- Roadster signal red #E0313B
	Cyan = C(95, 227, 255), -- Roadster cyan #5FE3FF
	Asphalt = C(44, 46, 52),
	AsphaltHwy = C(40, 42, 48),
	Shoulder = C(64, 66, 72),
	Sidewalk = C(150, 146, 140), -- warm grey paving
	Curb = C(132, 138, 148),
	Concrete = C(88, 92, 100),
	Barrier = C(150, 156, 166),
	LineWhite = C(214, 220, 228),
	LineYellow = C(222, 172, 58),
	Sand = C(214, 190, 140), -- beach sand
	DarkSand = C(176, 150, 106),
	Sandstone = C(84, 88, 98), -- old key: now dark rock
	Rock = C(70, 74, 84),
	Metal = C(54, 58, 66),
	DarkMetal = C(24, 26, 30),
	Glass = C(16, 20, 28),
	GlassWarm = C(70, 52, 44),
	Stucco = { -- old key: dark modern facades
		C(46, 48, 54), C(58, 58, 62), C(34, 36, 40), C(70, 68, 66),
		C(40, 44, 52), C(52, 50, 48), C(28, 30, 34), C(62, 64, 70),
	},
	Neon = { C(255, 190, 120), C(214, 228, 255), C(255, 214, 160), C(150, 200, 255) },
	Dirt = C(112, 88, 64), -- dirt track
	Snow = C(234, 240, 248), -- unused in fall (L.SNOW = false)
	SnowShade = C(200, 212, 228),
	Ice = C(176, 208, 228),
	Grass = C(112, 110, 58), -- dry late-season grass
	Leaves = C(150, 96, 46), -- fallen-leaf ground
	Wood = C(96, 72, 54),
	Water = C(46, 86, 104),
	-- autumn foliage (trees pick one and vary it a little)
	Fall = { C(214, 110, 40), C(186, 58, 38), C(226, 170, 60), C(200, 130, 50), C(160, 40, 40), C(170, 150, 60), C(232, 140, 50) },
	Bush = { C(112, 104, 56), C(128, 96, 54), C(98, 84, 50), C(140, 118, 62), C(120, 72, 44) },
	GrassClump = { C(150, 132, 78), C(138, 120, 70), C(162, 140, 86) },
	Lamp = C(225, 232, 255), -- clean white LED (user, 2026-10-20: "at night lets not have the orange glow")
	LampCool = C(225, 232, 255), -- LED street light
	Sodium = C(225, 232, 255), -- was DP VEXA's orange sodium; now the same white LED (no orange at night)
	WindowWarm = C(240, 168, 96),
	WindowCool = C(186, 200, 228),
	Police = C(40, 90, 255),
}

-- PBR MaterialVariants (build/map/materials.lua creates them; never a studded one)
L.MV = {
	Road = "Road", -- Asphalt
	Asphalt = "Asphalt 2", -- Asphalt
	WornAsphalt = "Painted Worn Asphalt", -- Asphalt
	Path = "Concrete 1", -- Concrete (square paving)
	DarkConcrete = "Fine Particles Concrete", -- Concrete
	OldConcrete = "Degraded Concrete", -- Concrete
	Concrete = "Concrete 1", -- Concrete
	MetalSheet = "Roof", -- Metal (corrugated)
	ShinyMetal = "Worn Shiny Metal", -- Metal
	Spruce = "White Spruce", -- Wood
	Planks = "Old Planks", -- WoodPlanks
	Bricks = "Gray Bricks", -- Brick
	RedBricks = "Dirty Bricks", -- Brick
	Stone = "Stone Wall", -- Brick
	IceGround = "Iced Over Ground", -- Ice
}

----------------------------------------------------------------------------------------
-- Instances
----------------------------------------------------------------------------------------
function L.map(): Folder
	local map = workspace:FindFirstChild("Map")
	if not map then
		map = Instance.new("Folder")
		map.Name = "Map"
		map.Parent = workspace
	end
	for _, name in { "Roads", "Downtown", "Home", "Upgrade", "Industrial", "Suburbs", "Coast", "Forest", "StuntPark", "Venue", "Props", "Spawns", "Hideouts", "StuntGates", "Escapes" } do
		if not map:FindFirstChild(name) then
			local f = Instance.new("Folder")
			f.Name = name
			f.Parent = map
		end
	end
	return map
end

function L.folder(parent: Instance, name: string, clear: boolean?): Instance
	local f = parent:FindFirstChild(name)
	if f and clear then
		f:Destroy()
		f = nil
	end
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

function L.model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- User rule: no studded texture anywhere on the map. Every face is Smooth.
local SMOOTH = Enum.SurfaceType.Smooth
local DEFAULTS = {
	Anchored = true,
	CanTouch = false,
	TopSurface = SMOOTH,
	BottomSurface = SMOOTH,
	FrontSurface = SMOOTH,
	BackSurface = SMOOTH,
	LeftSurface = SMOOTH,
	RightSurface = SMOOTH,
}
local FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

-- Sanitize imported content (reference Town, Toolbox props): every BasePart face Smooth,
-- no Studs material variants, no stud decals/textures, no scripts or package links.
-- Returns counts so builders can report what they changed.
function L.sanitize(root: Instance): { [string]: number }
	local n = { faces = 0, variants = 0, decals = 0, scripts = 0 }
	local list = root:GetDescendants()
	table.insert(list, root)
	for _, d in list do
		if d:IsA("BasePart") then
			for _, face in FACES do
				if (d :: any)[face] ~= SMOOTH then
					(d :: any)[face] = SMOOTH
					n.faces += 1
				end
			end
			if d.MaterialVariant ~= "" and string.find(string.lower(d.MaterialVariant), "stud") then
				d.MaterialVariant = ""
				n.variants += 1
			end
		elseif d:IsA("Decal") or d:IsA("Texture") then
			-- Stud decals/textures must go; the map never relies on imported decals, so
			-- every Decal/Texture in imported content is dropped (SurfaceAppearance stays).
			d:Destroy()
			n.decals += 1
		elseif d:IsA("LuaSourceContainer") or d:IsA("PackageLink") then
			d:Destroy()
			n.scripts += 1
		elseif d:IsA("MaterialVariant") and string.find(string.lower(d.Name), "stud") then
			d:Destroy()
			n.variants += 1
		end
	end
	return n
end

-- Solid geometry: collides, queryable (cameras, line of sight), never touch events.
function L.part(props: { [string]: any }, class: string?): BasePart
	local p = Instance.new(class or "Part")
	for k, v in DEFAULTS do
		(p :: any)[k] = v
	end
	local parent = props.Parent
	for k, v in props do
		if k ~= "Parent" and k ~= "Tags" then
			(p :: any)[k] = v
		end
	end
	if props.Tags then
		for _, t in props.Tags do
			CollectionService:AddTag(p, t)
		end
	end
	p.Parent = parent
	return p
end

-- Decorative clutter: no collision, no queries, no touch, no shadow.
function L.deco(props: { [string]: any }, class: string?): BasePart
	props.CanCollide = false
	props.CanQuery = false
	if props.CastShadow == nil then
		props.CastShadow = false
	end
	return L.part(props, class)
end

-- Invisible zone/marker part (spawns, gates, hideouts).
function L.zone(props: { [string]: any }): BasePart
	props.Transparency = 1
	props.CanCollide = false
	if props.CanQuery == nil then
		props.CanQuery = false
	end
	if props.CanTouch == nil then
		props.CanTouch = false
	end
	props.CastShadow = false
	props.Material = props.Material or Enum.Material.SmoothPlastic
	local p = L.part(props)
	return p
end

function L.tag(inst: Instance, tag: string)
	CollectionService:AddTag(inst, tag)
end

-- A light fixture's visible part (lens, tube, panel) without Neon: SmoothPlastic, colour
-- lifted towards white so it reads as a lit diffuser; the actual light comes from a Light.
function L.lens(props: { [string]: any }): BasePart
	props.Material = Enum.Material.SmoothPlastic
	if props.Color then
		props.Color = (props.Color :: Color3):Lerp(Color3.new(1, 1, 1), 0.35)
	end
	props.Transparency = 0
	return L.deco(props)
end

-- Lit finish instead of Neon (user, 2026-10-20: "remove the remaining neon everywhere too
-- ... Use lit non-neon finishes instead"). A block keeps its colour on SmoothPlastic and
-- wears a SurfaceGui ("Lit") on each face: a flat Frame at LightInfluence 0, so it reads
-- self-lit day and night without Neon's bloom. Balls/cylinders (lamps, beacons) can't carry
-- a flat gui, so they become a frosted lens (colour lifted towards white). `light`: add a
-- PointLight of the same colour, night only (tagged NightLight); nil = automatic (balls
-- and parts at least 5 studs long).
L.LIT_BRIGHTNESS = 1.15
local function faceDims(size: Vector3, face: Enum.NormalId): Vector2
	if face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then
		return Vector2.new(size.X, size.Z)
	elseif face == Enum.NormalId.Left or face == Enum.NormalId.Right then
		return Vector2.new(size.Z, size.Y)
	end
	return Vector2.new(size.X, size.Y)
end
function L.litFinish(p: BasePart, light: boolean?): BasePart
	local col = p.Color
	p.Material = Enum.Material.SmoothPlastic
	p.CastShadow = false
	local block = p:IsA("Part") and (p :: Part).Shape == Enum.PartType.Block
	if block then
		for _, face in Enum.NormalId:GetEnumItems() do
			local f = faceDims(p.Size, face)
			if f.X * f.Y > 0.04 then
				local g = Instance.new("SurfaceGui")
				g.Name = "Lit"
				g.Face = face
				g.LightInfluence = 0
				g.Brightness = L.LIT_BRIGHTNESS
				g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				g.PixelsPerStud = 4
				g.MaxDistance = 1200
				local fr = Instance.new("Frame")
				fr.BorderSizePixel = 0
				fr.Size = UDim2.fromScale(1, 1)
				fr.BackgroundColor3 = col
				fr.BackgroundTransparency = p.Transparency
				fr.Parent = g
				g.Parent = p
			end
		end
	else
		p.Color = col:Lerp(Color3.new(1, 1, 1), 0.3)
	end
	local s = p.Size
	if light == nil then
		light = (not block) or math.max(s.X, s.Y, s.Z) >= 5
	end
	if light then
		local pl = Instance.new("PointLight")
		pl.Color = col
		pl.Range = math.clamp(math.max(s.X, s.Y, s.Z), 8, 16)
		pl.Brightness = 0.9
		pl.Shadows = false
		pl.Parent = p
		CollectionService:AddTag(pl, "NightLight")
	end
	return p
end

-- A lit sign / marker / warning light: the lit finish above (signs read illuminated).
function L.sign(props: { [string]: any }): BasePart
	local light = props.Light
	props.Light = nil
	props.Material = Enum.Material.SmoothPlastic
	return L.litFinish(L.deco(props), light)
end

-- Former Neon strips (stunt coping, guide strips, rails): a matte SmoothPlastic in the
-- same colour, no glow and no light. Use L.sign for things that should read lit.
function L.neon(props: { [string]: any }): BasePart
	props.Light = nil
	props.Material = Enum.Material.SmoothPlastic
	return L.deco(props)
end

----------------------------------------------------------------------------------------
-- Maths helpers
----------------------------------------------------------------------------------------
function L.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- CFrame of a box whose top face centre line runs from a to b (both on the top surface),
-- rolled by bankDeg (positive raises the right side, looking from a to b).
function L.slabCF(a: Vector3, b: Vector3, thickness: number, bankDeg: number?): CFrame
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, b)
	if bankDeg and bankDeg ~= 0 then
		cf = cf * CFrame.Angles(0, 0, math.rad(bankDeg))
	end
	return cf * CFrame.new(0, -thickness / 2, 0)
end

-- Flat triangle a,b,c from two WedgeParts whose top faces lie on the triangle's plane
-- (the solid hangs `thickness` below it). props are applied to both wedges.
function L.triangle(a: Vector3, b: Vector3, c: Vector3, thickness: number, props: { [string]: any }): { BasePart }
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab)
	if right.Magnitude < 1e-6 then
		return {}
	end
	right = right.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local down = if right.Y > 0 then -right else right
	local shift = down * (thickness / 2)
	local out = {}
	local function wedge(size: Vector3, cf: CFrame)
		if size.Y < 0.05 or size.Z < 0.05 then
			return
		end
		local p = table.clone(props)
		p.Size = size
		p.CFrame = cf + shift
		table.insert(out, L.part(p, "WedgePart"))
	end
	wedge(Vector3.new(thickness, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2, right, up, back))
	wedge(Vector3.new(thickness, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, up, -back))
	return out
end

-- Box between two points on its top face centre line, `width` wide, its up vector `up`.
function L.beam(a: Vector3, b: Vector3, width: number, thickness: number, up: Vector3, props: { [string]: any }, extend: number?): BasePart
	local dir = b - a
	local len = dir.Magnitude + (extend or 0)
	local look = dir.Unit
	local rightV = look:Cross(up).Unit
	local upV = rightV:Cross(look).Unit
	local cf = CFrame.fromMatrix((a + b) / 2 - upV * (thickness / 2), rightV, upV, -look)
	local p = table.clone(props)
	p.Size = Vector3.new(width, thickness, len)
	p.CFrame = cf
	return L.part(p)
end

----------------------------------------------------------------------------------------
-- Ribbons: continuous road surfaces along a polyline of cross-sections.
-- A section is { c = centre (surface), r = horizontal right unit, m = miter factor,
-- bank = degrees (+ raises the right side) }. point(sec, s) is the surface point s studs
-- right of the centre (measured across the road, so the width stays true at bends).
----------------------------------------------------------------------------------------
function L.sections(points: { Vector3 }, banks: { number }?, closed: boolean?): { any }
	local n = #points
	local secs = {}
	for i = 1, n do
		local prev = points[i - 1] or (closed and points[n]) or nil
		local nxt = points[i + 1] or (closed and points[1]) or nil
		local tin = prev and L.flat(points[i] - prev).Unit or nil
		local tout = nxt and L.flat(nxt - points[i]).Unit or nil
		local t = if tin and tout then (tin + tout) else (tin or tout)
		if t.Magnitude < 1e-4 then
			t = tout or tin
		end
		t = t.Unit
		local r = t:Cross(Vector3.yAxis).Unit
		local m = 1
		if tin and tout then
			local rin = tin:Cross(Vector3.yAxis).Unit
			m = 1 / math.max(0.5, r:Dot(rin))
		end
		secs[i] = { c = points[i], r = r, m = m, bank = banks and banks[i] or 0, t = t }
	end
	return secs
end

function L.secPoint(sec: any, s: number): Vector3
	local b = math.rad(sec.bank)
	return sec.c + sec.r * (s * sec.m * math.cos(b)) + Vector3.yAxis * (s * math.sin(b))
end

-- Up vector of the banked surface at a section.
function L.secUp(sec: any): Vector3
	return (L.secPoint(sec, 1) - sec.c):Cross(sec.t).Unit
end

-- True when the quad between two sections is a plain rectangle (box slab is exact).
function L.isBox(s1: any, s2: any): boolean
	local d = L.flat(s2.c - s1.c).Unit
	return s1.r:Dot(s2.r) > 0.99999 and math.abs(s1.bank - s2.bank) < 1e-3 and math.abs(d:Dot(s1.r)) < 1e-3 and s1.m < 1.0001 and s2.m < 1.0001
end

-- Surface between two sections from lateral s0 to s1 (s0 < s1).
function L.quad(s1: any, s2: any, s0: number, sw: number, thickness: number, props: { [string]: any }): { BasePart }
	if L.isBox(s1, s2) then
		local a = (L.secPoint(s1, s0) + L.secPoint(s1, sw)) / 2
		local b = (L.secPoint(s2, s0) + L.secPoint(s2, sw)) / 2
		local up = L.secUp(s1)
		return { L.beam(a, b, sw - s0, thickness, up, props, 0.02) }
	end
	local a, b = L.secPoint(s1, s0), L.secPoint(s1, sw)
	local c, d = L.secPoint(s2, s0), L.secPoint(s2, sw)
	local out = L.triangle(a, b, d, thickness, props)
	for _, w in L.triangle(a, d, c, thickness, props) do
		table.insert(out, w)
	end
	return out
end

----------------------------------------------------------------------------------------
-- Kits: street lamp, modern building, modern house, prop placement. Shared by the
-- district builders so every area uses the same pieces.
----------------------------------------------------------------------------------------
local MATK = Enum.Material

-- Place a library prop (pivot at its bottom centre, LookVector = front) on the ground.
function L.place(proto: Model, pos: Vector3, yaw: number, scale: number?, parent: Instance): Model
	local m = proto:Clone()
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(CFrame.new(pos) * CFrame.Angles(0, yaw, 0))
	m.Parent = parent
	return m
end

-- Snow layer on top of a box part's upper face (decoration). Only when L.SNOW is true
-- (the snowy pass); in fall it does nothing and returns nil.
L.SNOW = false
function L.snowTop(p: BasePart, parent: Instance?, inset: number?): BasePart?
	if not L.SNOW then
		return nil
	end
	local i = inset or 0
	return L.deco({
		Name = "Snow", Size = Vector3.new(math.max(0.5, p.Size.X - i), 0.5, math.max(0.5, p.Size.Z - i)),
		CFrame = p.CFrame * CFrame.new(0, p.Size.Y / 2 + 0.24, 0), Material = MATK.Snow, Color = L.C.Snow,
		Parent = parent or p.Parent, CastShadow = true,
	})
end

-- Modern street lamp at ground point `gnd`, its arm reaching along `inward` (toward the road).
-- opts: height (22), arm (7), color (LampCool), light (bool: add a PointLight), range (48),
-- brightness (1.6), name. 4 parts (+1 PointLight). Shadows are always off on map lights.
function L.lamp(parent: Instance, gnd: Vector3, inward: Vector3, opts: { [string]: any }?): Model
	local o = opts or {}
	local h = o.height or 22
	local arm = o.arm or 7
	local col = o.color or L.C.LampCool
	local m = L.model(parent, o.name or "StreetLamp")
	local dir = Vector3.new(inward.X, 0, inward.Z).Unit
	L.part({ Name = "Pole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 0.9, 0.9),
		CFrame = CFrame.new(gnd + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MATK.Metal, Color = L.C.DarkMetal, Parent = m, CanCollide = true })
	local top = gnd + Vector3.new(0, h, 0)
	local tip = top + dir * arm
	L.beam(top + Vector3.new(0, 0.3, 0), tip + Vector3.new(0, 0.3, 0), 0.6, 0.6, Vector3.yAxis,
		{ Name = "Arm", Material = MATK.Metal, Color = L.C.DarkMetal, Parent = m, CanCollide = false, CanQuery = false }, 0.3)
	local headCF = CFrame.lookAt(tip, tip + dir)
	L.deco({ Name = "Head", Size = Vector3.new(1.8, 0.7, 3.6), CFrame = headCF * CFrame.new(0, 0.05, -0.6), Material = MATK.Metal, Color = L.C.DarkMetal, Parent = m })
	-- the lens: no Neon (user, 2026-10-20: "not a big fan of the neon for the lights"). A warm
	-- frosted SmoothPlastic lens tinted towards the light colour; the light does the lighting.
	-- finish.lua tags it NightLight (NightMaterial SmoothPlastic, NightColor = this lens colour).
	local lens = col:Lerp(Color3.new(1, 1, 1), 0.35)
	local glow = L.deco({ Name = "Glow", Size = Vector3.new(1.4, 0.2, 3), CFrame = headCF * CFrame.new(0, -0.35, -0.6), Material = MATK.SmoothPlastic, Color = lens, Parent = m })
	if o.light then
		-- a downward SpotLight like DP VEXA's highway lamps (wide 120 degree cone) casts a pool
		-- of light on the road; opts.spot = false keeps an all-round PointLight
		local pl: Light
		if o.spot ~= false then
			local sp = Instance.new("SpotLight")
			sp.Face = Enum.NormalId.Bottom
			sp.Angle = 120
			pl = sp
		else
			pl = Instance.new("PointLight")
		end
		pl.Range = o.range or 48
		-- SpotLight pools need more than the old PointLights; x1.6 again 2026-10-21 (user: "make the
		-- lights actually give more light the map is a little too dark")
		pl.Brightness = (o.brightness or 1.6) * 2.24
		pl.Color = col
		pl.Shadows = false
		pl.Parent = glow
	end
	return m
end

-- Modern building (exterior only). cf: bottom centre, LookVector = street front.
-- w (along the front) x d (depth) x h. style "glass" (black glass tower with metal fins)
-- or "block" (dark concrete, glass behind pilasters and floor spandrels). Lit windows are
-- Neon pieces only when L.LIT_WINDOWS (off since the user disliked Neon); glass is one panel
-- per face. opts: style, lit (0..1), shop (false = no lit storefront), crown, name.
local FLOOR = 9
L.FLOOR = FLOOR
local function facePart0(m: Model, cf: CFrame, f: any, usable: number, h: number, glassCol: Color3)
	L.deco({ Name = "Glass", Size = Vector3.new(usable, h - 4, 0.2), CFrame = cf * CFrame.new(f.n * (f.half + 0.08) + Vector3.new(0, h / 2, 0)) * CFrame.lookAt(Vector3.zero, -f.n),
		Material = MATK.Glass, Color = glassCol, Reflectance = 0.2, Parent = m })
end
function L.building(parent: Instance, cf: CFrame, w: number, d: number, h: number, rng: Random, opts: { [string]: any }?): Model
	local o = opts or {}
	local m = L.model(parent, o.name or "Building")
	L.tag(m, "RideWall") -- the car can drive on its walls (ridewalls.lua stores the faces)
	local style = o.style or (if h > 75 then "glass" else "block")
	local floors = math.max(2, math.floor((h - 3) / FLOOR))
	h = floors * FLOOR + 3
	local V = Vector3.new
	local glassCol = ({ Color3.fromRGB(14, 18, 26), Color3.fromRGB(18, 20, 24), Color3.fromRGB(12, 16, 22) })[rng:NextInteger(1, 3)]
	local bodyCol = L.C.Stucco[rng:NextInteger(1, #L.C.Stucco)]
	if style == "glass" then
		L.part({ Name = "Body", Size = V(w, h, d), CFrame = cf * CFrame.new(0, h / 2, 0), Material = MATK.Glass, Color = glassCol, Reflectance = 0.14, Parent = m })
	else
		-- DP VEXA's roadside concrete: PBR wall/tunnel concrete in muted mid greys
		local mv = ({ "DP Wall", "DP Tunnel", L.MV.OldConcrete })[rng:NextInteger(1, 3)]
		bodyCol = ({ Color3.fromRGB(150, 148, 144), Color3.fromRGB(128, 126, 122), Color3.fromRGB(110, 108, 106), Color3.fromRGB(96, 96, 98) })[rng:NextInteger(1, 4)]
		L.part({ Name = "Body", Size = V(w, h, d), CFrame = cf * CFrame.new(0, h / 2, 0), Material = MATK.Concrete, MaterialVariant = mv, Color = bodyCol, Parent = m })
	end
	local lit = o.lit or (if style == "glass" then 0.15 else 0.2)
	local warm = rng:NextNumber() < 0.6
	local faces = {
		{ n = V(0, 0, -1), r = V(1, 0, 0), len = w, half = d / 2, front = true },
		{ n = V(0, 0, 1), r = V(-1, 0, 0), len = w, half = d / 2, back = true },
		{ n = V(1, 0, 0), r = V(0, 0, 1), len = d, half = w / 2 },
		{ n = V(-1, 0, 0), r = V(0, 0, -1), len = d, half = w / 2 },
	}
	local finCol = if style == "glass" then L.C.DarkMetal else bodyCol:Lerp(Color3.new(1, 1, 1), 0.06)
	for _, f in faces do
		local usable = f.len - 3
		if f.back and style == "block" and not o.back then
			-- the back faces the block's hidden courtyard: one plain glass panel
			facePart0(m, cf, f, usable, h, glassCol)
			continue
		end
		local cols = math.max(1, math.floor(usable / 7))
		local bay = usable / cols
		local y0 = FLOOR -- upper floors start above the ground floor
		local upperH = h - y0 - 2
		local faceRot = CFrame.lookAt(Vector3.zero, -f.n) -- local Z along the outward normal
		local function facePart(props: { [string]: any }, s: number, y: number, out: number, width: number, height: number, depth: number): BasePart
			props.Size = V(width, height, depth)
			props.CFrame = cf * CFrame.new(f.r * s + f.n * (f.half + out) + V(0, y, 0)) * faceRot
			props.Parent = m
			return L.deco(props)
		end
		if style == "block" then
			facePart({ Name = "Glass", Material = MATK.Glass, Color = glassCol, Reflectance = 0.2 }, 0, y0 + upperH / 2, 0.08, usable, upperH, 0.2)
			for c = 0, cols, 2 do
				facePart({ Name = "Pilaster", Material = MATK.Concrete, Color = finCol }, -usable / 2 + c * bay, y0 + upperH / 2, 0.45, 1.4, upperH, 0.9)
			end
			for fl = 1, floors - 1, 2 do
				facePart({ Name = "Spandrel", Material = MATK.Concrete, Color = finCol }, 0, y0 + (fl - 1) * FLOOR + 0.6, 0.3, usable, 1.2, 0.6)
			end
		else
			for c = 0, cols, 2 do
				facePart({ Name = "Fin", Material = MATK.Metal, Color = finCol }, -usable / 2 + c * bay, y0 + upperH / 2, 0.35, 0.5, upperH, 0.7)
			end
		end
		-- lit windows, merged along each floor
		for fl = 1, floors - 1 do
			local y = y0 + (fl - 1) * FLOOR + FLOOR / 2 + 0.6
			local c = 0
			while c < cols do
				if L.LIT_WINDOWS and rng:NextNumber() < lit then
					local run = 1
					while c + run < cols and rng:NextNumber() < 0.7 do
						run += 1
					end
					local s = -usable / 2 + (c + run / 2) * bay
					local col = if (rng:NextNumber() < 0.8) == warm then L.C.WindowWarm else L.C.WindowCool
					facePart({ Name = "Lit", Material = MATK.SmoothPlastic, Color = col, Transparency = rng:NextNumber(0.35, 0.65) }, s, y, 0.18, run * bay - 1.6, FLOOR - 3.6, 0.12)
					c += run + 1
				else
					c += 1
				end
			end
		end
		-- ground floor
		if f.front and o.shop ~= false then
			local accent = ({ L.C.WindowWarm, L.C.WindowCool, Color3.fromRGB(70, 190, 220), Color3.fromRGB(200, 60, 70), L.C.WindowWarm })[rng:NextInteger(1, 5)]
			facePart({ Name = "ShopWindow", Material = MATK.Glass, Color = Color3.fromRGB(46, 42, 38), Reflectance = 0.25 }, 0, 3.4, 0.15, usable - 4, 4.2, 0.12)
			local _ = accent
			facePart({ Name = "Canopy", Material = MATK.Metal, Color = L.C.DarkMetal }, 0, 7.6, 2, usable + 1, 0.6, 4)
			if L.SNOW then
				facePart({ Name = "Snow", Material = MATK.Snow, Color = L.C.Snow }, 0, 8.1, 2, usable + 0.6, 0.4, 3.6)
			end
		else
			facePart({ Name = "Glass", Material = MATK.Glass, Color = glassCol, Reflectance = 0.2 }, 0, 3.8, 0.08, usable, 6, 0.2)
		end
	end
	-- roof: snow, parapet, a plant room, a crown light and antenna on towers
	local roofY = h
	if L.SNOW then
		L.deco({ Name = "RoofSnow", Size = V(w - 1.2, 0.5, d - 1.2), CFrame = cf * CFrame.new(0, roofY + 0.25, 0), Material = MATK.Snow, Color = L.C.Snow, Parent = m, CastShadow = true })
	end
	for _, e in { { V(0, 0, -d / 2 + 0.5), V(w, 2.2, 1) }, { V(0, 0, d / 2 - 0.5), V(w, 2.2, 1) }, { V(-w / 2 + 0.5, 0, 0), V(1, 2.2, d - 2) }, { V(w / 2 - 0.5, 0, 0), V(1, 2.2, d - 2) } } do
		L.deco({ Name = "Parapet", Size = e[2], CFrame = cf * CFrame.new(e[1] + V(0, roofY + 1.1, 0)), Material = MATK.Concrete, Color = L.C.DarkMetal, Parent = m, CastShadow = true })
	end
	if w > 16 and d > 16 then
		local pw, pd = math.min(w * 0.4, 18), math.min(d * 0.35, 14)
		local ph = rng:NextNumber(4, 7)
		local px, pz = rng:NextNumber(-w / 2 + pw / 2 + 2, w / 2 - pw / 2 - 2), rng:NextNumber(-d / 2 + pd / 2 + 2, d / 2 - pd / 2 - 2)
		local room = L.deco({ Name = "PlantRoom", Size = V(pw, ph, pd), CFrame = cf * CFrame.new(px, roofY + ph / 2, pz), Material = MATK.Metal, MaterialVariant = L.MV.MetalSheet, Color = L.C.Metal, Parent = m, CastShadow = true })
		L.snowTop(room, m)
	end
	if L.LIT_WINDOWS and (o.crown or h > 110) then
		local cc = if warm then L.C.WindowWarm else L.C.LampCool
		for _, e in { { V(0, 0, -d / 2 - 0.2), V(w, 0.5, 0.3) }, { V(0, 0, d / 2 + 0.2), V(w, 0.5, 0.3) }, { V(-w / 2 - 0.2, 0, 0), V(0.3, 0.5, d) }, { V(w / 2 + 0.2, 0, 0), V(0.3, 0.5, d) } } do
			L.sign({ Name = "Crown", Size = e[2], CFrame = cf * CFrame.new(e[1] + V(0, roofY - 1.2, 0)), Color = cc, Parent = m })
		end
	end
	if h > 130 then
		local ah = rng:NextNumber(14, 26)
		L.deco({ Name = "Antenna", Size = V(0.5, ah, 0.5), CFrame = cf * CFrame.new(0, roofY + ah / 2, 0), Material = MATK.Metal, Color = L.C.Metal, Parent = m })
		L.deco({ Name = "Beacon", Shape = Enum.PartType.Ball, Size = V(1.4, 1.4, 1.4), CFrame = cf * CFrame.new(0, roofY + ah, 0), Material = MATK.SmoothPlastic, Color = Color3.fromRGB(150, 40, 40), Parent = m })
	end
	m:SetAttribute("Height", h)
	return m
end

-- Modern two-storey house (exterior only), cf: bottom centre, LookVector = street.
-- Dark concrete ground floor, a cantilevered upper box in spruce or black metal, big lit
-- windows, flat roofs under snow, a garage door and a porch light. About 14 parts.
function L.house(parent: Instance, cf: CFrame, rng: Random, name: string?): Model
	local V = Vector3.new
	local m = L.model(parent, name or "House")
	L.tag(m, "RideWall") -- the car can drive on its walls (ridewalls.lua stores the faces)
	local w, d = rng:NextNumber(26, 34), rng:NextNumber(22, 28)
	local dark = L.C.Stucco[rng:NextInteger(1, #L.C.Stucco)]
	local lower = L.part({ Name = "Lower", Size = V(w, 10, d), CFrame = cf * CFrame.new(0, 5, 0), Material = MATK.Concrete, MaterialVariant = "DP Wall", Color = dark:Lerp(Color3.fromRGB(150, 148, 144), 0.7), Parent = m })
	local shift = rng:NextNumber(-5, 5)
	local spruce = rng:NextNumber() < 0.5
	local uw, ud = w * rng:NextNumber(0.7, 0.85), d * 0.9
	local upper = L.part({ Name = "Upper", Size = V(uw, 9, ud), CFrame = cf * CFrame.new(shift, 14.5, -1.5),
		Material = if spruce then MATK.Wood else MATK.Brick, MaterialVariant = if spruce then L.MV.Spruce else "DP Brick",
		Color = if spruce then Color3.fromRGB(120, 92, 70) else Color3.fromRGB(150, 128, 112), Parent = m })
	L.snowTop(lower, m, 0.4)
	L.snowTop(upper, m, 0.4)
	local warmish = if rng:NextNumber() < 0.75 then L.C.WindowWarm else L.C.WindowCool
	local function pane(x: number, y: number, z: number, sw: number, sh: number, litOn: boolean)
		L.deco({ Name = if litOn then "Lit" else "Glass", Size = V(sw, sh, 0.2), CFrame = cf * CFrame.new(x, y, z),
			Material = MATK.Glass, Color = if litOn then Color3.fromRGB(70, 60, 50) else L.C.Glass,
			Transparency = if litOn then 0.3 else 0, Reflectance = if litOn then 0 else 0.2, Parent = m })
	end
	-- the front is -Z (LookVector)
	pane(shift, 14.5, -(ud / 2 + 1.5 + 0.1), uw * 0.7, 5.5, rng:NextNumber() < 0.8)
	pane(w / 2 - 6, 5, -(d / 2 + 0.1), 7, 7, rng:NextNumber() < 0.7)
	L.deco({ Name = "SideGlass", Size = V(0.2, 4.5, d * 0.4), CFrame = cf * CFrame.new(w / 2 + 0.1, 5.5, 2), Material = MATK.Glass, Color = L.C.Glass, Reflectance = 0.2, Parent = m })
	L.deco({ Name = "GarageDoor", Size = V(11, 8, 0.3), CFrame = cf * CFrame.new(-w / 2 + 8, 4, -(d / 2 + 0.15)), Material = MATK.Metal, MaterialVariant = L.MV.MetalSheet, Color = Color3.fromRGB(64, 66, 72), Parent = m })
	local porch = L.deco({ Name = "PorchLight", Size = V(0.6, 0.6, 0.6), CFrame = cf * CFrame.new(w / 2 - 12, 8.2, -(d / 2 + 0.4)), Material = MATK.SmoothPlastic, Color = L.C.Lamp:Lerp(Color3.new(1, 1, 1), 0.35), Parent = m })
	local pl = Instance.new("PointLight")
	pl.Range, pl.Brightness, pl.Color, pl.Shadows = 14, 1.2, L.C.Lamp, false
	pl.Parent = porch
	m:SetAttribute("Width", w)
	return m
end

-- Place an autumn tree from ServerStorage.MapProps.Fall (fallprops.lua): its foliage
-- (the Grass-material meshes) gets a fall colour, varied a little per tree.
-- Ground height under a point: the first collidable, queryable surface (terrain, roads,
-- sidewalks, plazas, decks), skipping trees and other vegetation. nil if nothing below.
local VEG = { Trunk = true, Foliage = true, FallenTree = true }
function L.groundAt(p: Vector3, from: number?): (number?, Instance?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, n in { "LocalTraffic", "Cars", "LocalEffects", "_MapLab" } do
		local f = workspace:FindFirstChild(n)
		if f then
			table.insert(ignore, f)
		end
	end
	local map = workspace:FindFirstChild("Map")
	for _, n in { "Bounds", "StuntGates", "Hideouts", "Spawns" } do
		local f = map and map:FindFirstChild(n)
		if f then
			table.insert(ignore, f)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local origin = Vector3.new(p.X, (from or p.Y + 80), p.Z)
	for _ = 1, 6 do
		local hit = workspace:Raycast(origin, Vector3.new(0, -(origin.Y + 120), 0), params)
		if not hit then
			return nil
		end
		if VEG[hit.Instance.Name] then
			table.insert(ignore, hit.Instance)
			params.FilterDescendantsInstances = ignore
		else
			return hit.Position.Y, hit.Instance
		end
	end
	return nil, nil
end

-- Kinds of ground prop and how deep their base sits in the ground (studs).
L.EMBED = { Tree1 = 0.8, Tree3 = 0.8, Palm = 0.8, Bush = 0.35, Grass1 = 0.25, Grass2 = 0.25, Grass3 = 0.25, Grass4 = 0.25, FallenTree = 0.4 }

function L.fallTree(proto: Model, pos: Vector3, rng: Random, scale: number?, parent: Instance, palette: { Color3 }?): Model
	-- grounded: the base sits on whatever is below (terrain on hills, a sidewalk, a deck),
	-- slightly embedded, never floating (user, 2026-10-20: "trees and bushes floating")
	local g = L.groundAt(pos, 700) -- from above the highest mountain
	if g then
		pos = Vector3.new(pos.X, g - (L.EMBED[proto.Name] or 0.5) * (scale or 1), pos.Z)
	end
	local m = L.place(proto, pos, rng:NextNumber(0, math.pi * 2), scale, parent)
	-- shrubs and grass clumps: muted late-season olive/ochre/brown, not the trees' bright
	-- crowns (user: "bushes look weird")
	local pal = palette or (if proto.Name == "Bush" then L.C.Bush elseif string.match(proto.Name, "^Grass") then L.C.GrassClump else L.C.Fall)
	local base = pal[rng:NextInteger(1, #pal)]
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Foliage" then
			local k = rng:NextNumber(-0.08, 0.08)
			d.Color = Color3.new(math.clamp(base.R + k, 0, 1), math.clamp(base.G + k * 0.8, 0, 1), math.clamp(base.B + k * 0.5, 0, 1))
		end
	end
	return m
end

-- The waterline z at column x (terrain.lua carves the sea from here; coast.lua builds the
-- quay on it): 150 studs past the Coast highway's sea edge, and a harbour basin that bites
-- 80 studs into the shore at x 2250..2950.
function L.shore(RN: any, x: number): number
	return RN.shoreZ(x)
end

----------------------------------------------------------------------------------------
-- Real-facade buildings (buildings.lua library: Roblox's Modular Building Kit prefabs and
-- City Building Pack). L.realBuilding places one with its front along `front`; window glow
-- panels for the night are added by raycasting the facade (L.windowGlow): Neon "LitGlow"
-- pieces on the glass, hidden by day (finish.lua tags them NightLight with DayTransparency 1).
----------------------------------------------------------------------------------------
L.LIT_WINDOWS = false -- user 2026-10-20: no Neon lights; lit-window pieces are off
function L.windowGlow(m: Model, rng: Random, floorH: number, lit: number?)
	if not L.LIT_WINDOWS then
		return 0
	end
	local cf, size = m:GetBoundingBox()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { m }
	local chance = lit or 0.3
	local warm = rng:NextNumber() < 0.65
	local n = 0
	local function panel(pos: Vector3, normal: Vector3, w: number, h: number, ground: boolean)
		local col = if ground then L.C.WindowWarm elseif (rng:NextNumber() < 0.8) == warm then L.C.WindowWarm else L.C.WindowCool
		local p = L.sign({ Name = "LitGlow", Size = Vector3.new(w, h, 0.1), CFrame = CFrame.lookAt(pos + normal * 0.14, pos + normal * 2), Color = col, Transparency = if ground then 0.62 else 0.72, Parent = m })
		p.CastShadow = false
		n += 1
	end
	local faces = {
		{ n = cf.LookVector, r = cf.RightVector, w = size.X, half = size.Z / 2, front = true },
		{ n = -cf.LookVector, r = -cf.RightVector, w = size.X, half = size.Z / 2 },
		{ n = cf.RightVector, r = -cf.LookVector, w = size.Z, half = size.X / 2 },
		{ n = -cf.RightVector, r = cf.LookVector, w = size.Z, half = size.X / 2 },
	}
	local bottom = cf.Position.Y - size.Y / 2
	for _, f in faces do
		local y = bottom + floorH * 1.5
		while y < bottom + size.Y - floorH do
			if rng:NextNumber() < chance then
				local off = rng:NextNumber(-0.25, 0.25) * f.w
				local origin = cf.Position + f.n * (f.half + 25) + f.r * off
				origin = Vector3.new(origin.X, y, origin.Z)
				local hit = workspace:Raycast(origin, -f.n * (f.half + 30), params)
				if hit and hit.Normal:Dot(f.n) > 0.7 then
					panel(hit.Position, hit.Normal, f.w * rng:NextNumber(0.12, 0.3), floorH * 0.38, false)
				end
			end
			y += floorH
		end
		if f.front then
			local origin = cf.Position + f.n * (f.half + 25)
			origin = Vector3.new(origin.X, bottom + floorH * 0.35, origin.Z)
			local hit = workspace:Raycast(origin, -f.n * (f.half + 30), params)
			if hit and hit.Normal:Dot(f.n) > 0.7 then
				panel(hit.Position, hit.Normal, f.w * 0.5, floorH * 0.28, true)
			end
		end
	end
	return n
end

-- Place a library building: base = ground point under its centre, front = facing direction.
function L.realBuilding(proto: Model, base: Vector3, front: Vector3, scale: number, parent: Instance, rng: Random, lit: number?): Model
	local m = proto:Clone()
	if scale ~= 1 then
		m:ScaleTo(scale)
	end
	local f = Vector3.new(front.X, 0, front.Z).Unit
	m:PivotTo(CFrame.lookAt(base, base + f))
	m.Parent = parent
	L.tag(m, "RideWall") -- the car can drive on its walls (ridewalls.lua stores the faces)
	local floorH = (if proto:GetAttribute("Kind") == "Pack" then 14.6 else 13) * scale
	L.windowGlow(m, rng, floorH, lit)
	return m
end

-- Keep terrain off every driving surface (user, 2026-10-21: "the outside highway has grass
-- covering the street ground"). The ring's banked corners tip their inner edge up to 2.3
-- studs below ground, and FillBlock can't shave a 4-stud voxel by a fraction, so this
-- works on the voxels themselves: along every RoadNetwork edge it samples the (banked)
-- road plane every 2 studs and records, per 4x4 voxel column, the highest the terrain may
-- reach there: 0.8 under the road surface across the deck (1 under the edge over the margin); on banked pieces also over a
-- `margin` past each edge, then a shoulder rising at 30 degrees for 10 studs back up to the
-- ground, so a banked corner sits in a shallow cutting. Each column's voxels are then
-- capped (occupancy trimmed so the surface ends at that height; never raised).
-- Returns the number of voxel columns lowered.
function L.cutTerrainForRoads(RN: any, margin: number?): number
	local T = workspace.Terrain
	local m = margin or 3
	local SHOULDER, SLOPE = 10, math.tan(math.rad(30))
	local cap: { [number]: { [number]: number } } = {}
	local function limit(x: number, z: number, h: number)
		local cx, cz = math.floor(x / 4), math.floor(z / 4)
		local row = cap[cx]
		if not row then
			row = {}
			cap[cx] = row
		end
		local old = row[cz]
		if not old or h < old then
			row[cz] = h
		end
	end
	-- the built deck can sit a little below the RoadNetwork plane (wedge pairs on banked
	-- bends), so each sample takes the lower of the plane and the deck under it
	local deckParams = RaycastParams.new()
	deckParams.FilterType = Enum.RaycastFilterType.Exclude
	deckParams.FilterDescendantsInstances = { T }
	deckParams.RespectCanCollide = true
	local function surfaceAt(q: Vector3): number
		local r = workspace:Raycast(q + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0), deckParams)
		return if r then math.min(r.Position.Y, q.Y) else q.Y
	end
	for _, e in RN.Edges do
		local pa, pb = RN.Nodes[e.a], RN.Nodes[e.b]
		local d = pb - pa
		local len = d.Magnitude
		if len > 0.5 then
			local banked = math.abs(e.bank) > 0.5 or math.abs(e.bank2) > 0.5
			local hw = e.width / 2
			-- level roads: also a 4-stud strip past each edge, de-grassed only (cap 999 trims
			-- nothing): verge grass right at a deck's edge shows blades under its lip
			local outer = if banked then hw + m + SHOULDER else hw + 4
			local steps = math.max(1, math.ceil(len / 2))
			for k = 0, steps do
				local t = k / steps
				local p = pa:Lerp(pb, t) + Vector3.new(0, RN.ROAD_TOP, 0)
				local base = CFrame.lookAt(p, p + d) * CFrame.Angles(0, 0, math.rad(e.bank + (e.bank2 - e.bank) * t))
				for s = -outer, outer, 2 do
					local a = math.abs(s)
					local q
					if a <= hw then
						q = (base * CFrame.new(s, 0, 0)).Position
						limit(q.X, q.Z, surfaceAt(q) - 0.8)
					elseif not banked then
						q = (base * CFrame.new(s, 0, 0)).Position
						limit(q.X, q.Z, 999)
					else
						local sign = if s < 0 then -1 else 1
						local edgeQ = (base * CFrame.new(sign * math.min(a, hw + m), 0, 0)).Position
						local lip = surfaceAt((base * CFrame.new(sign * (hw - 0.5), 0, 0)).Position)
						q = (base * CFrame.new(s, 0, 0)).Position
						local h = math.min(edgeQ.Y, lip) - 1.0
						if a > hw + m then
							h += (a - hw - m) * SLOPE
						end
						limit(q.X, q.Z, h)
					end
				end
			end
		end
	end
	return L.applyTerrainCaps(cap)
end

-- Apply per-column terrain caps { [cx] = { [cz] = maxSurfaceY } } (4x4 voxel columns):
-- trim each column's voxels so its surface ends at the cap (never raised), and turn any
-- Grass / LeafyGrass left in it into Ground: under a road or a paved floor grass blades
-- (Terrain decoration) would otherwise poke up through the part (user, 2026-10-21: "fix
-- grass clipping in this hole"). Works in 32x32-stud tiles. Returns the columns changed.
local GRASSY = { [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true }
function L.applyTerrainCaps(cap: { [number]: { [number]: number } }): number
	local T = workspace.Terrain
	local tiles: { [string]: { number } } = {}
	for cx, row in cap do
		for cz in row do
			local key = (cx // 8) .. "," .. (cz // 8)
			tiles[key] = tiles[key] or { cx // 8, cz // 8 }
		end
	end
	local lowered = 0
	local Y0, Y1 = -16, 48
	for _, tile in tiles do
		local x0, z0 = tile[1] * 32, tile[2] * 32
		local region = Region3.new(Vector3.new(x0, Y0, z0), Vector3.new(x0 + 32, Y1, z0 + 32)):ExpandToGrid(4)
		local mats, occs = T:ReadVoxels(region, 4)
		local size = mats.Size
		local changed = false
		for ix = 1, size.X do
			local cx = tile[1] * 8 + ix - 1
			local row = cap[cx]
			if row then
				for iz = 1, size.Z do
					local h = row[tile[2] * 8 + iz - 1]
					if h then
						local colChanged = false
						for iy = 1, size.Y do
							local bottom = Y0 + (iy - 1) * 4
							local m = mats[ix][iy][iz]
							if m ~= Enum.Material.Air and m ~= Enum.Material.Water then
								-- measured: a voxel under air renders its surface at bottom + 2.9 + 2 x occupancy
								local maxOcc = math.clamp((h - bottom - 2.9) / 2, 0, 1)
								if occs[ix][iy][iz] > maxOcc + 0.01 then
									occs[ix][iy][iz] = maxOcc
									if maxOcc <= 0 then
										mats[ix][iy][iz] = Enum.Material.Air
									end
									colChanged = true
								end
								if GRASSY[mats[ix][iy][iz]] and bottom < h + 2 then
									mats[ix][iy][iz] = Enum.Material.Ground
									colChanged = true
								end
							end
						end
						if colChanged then
							lowered += 1
							changed = true
						end
					end
				end
			end
		end
		if changed then
			T:WriteVoxels(region, 4, mats, occs)
		end
	end
	return lowered
end

-- Terrain off every hard surface that is not a RoadNetwork road (city streets and
-- sidewalks, block floors, plazas, car parks, lots, yards, pads): every level-topped
-- collidable Part under `roots` with its top below 40 caps the voxel columns under its
-- footprint (+1 stud) at its top - `clear`, and grass there becomes Ground.
function L.clearTerrainUnderSurfaces(roots: { Instance }, clear: number?): (number, number)
	local c = clear or 1.2
	local cap: { [number]: { [number]: number } } = {}
	local parts = 0
	local function limit(cx: number, cz: number, h: number)
		local row = cap[cx]
		if not row then
			row = {}
			cap[cx] = row
		end
		if not row[cz] or h < row[cz] then
			row[cz] = h
		end
	end
	for _, root in roots do
		for _, p in root:GetDescendants() do
			local solid = (p:IsA("Part") and p.Shape == Enum.PartType.Block) or p:IsA("MeshPart") or p:IsA("UnionOperation")
			if solid and p.CanCollide and math.abs(p.CFrame.UpVector.Y) > 0.985 then
				local cf, s = p.CFrame, p.Size
				local top = cf.Position.Y + math.abs(cf.UpVector.Y) * s.Y / 2
				if top < 40 and top > -6 and s.X >= 3 and s.Z >= 3 and s.Y <= 12 then
					parts += 1
					local hx = math.abs(cf.RightVector.X) * s.X / 2 + math.abs(cf.LookVector.X) * s.Z / 2
					local hz = math.abs(cf.RightVector.Z) * s.X / 2 + math.abs(cf.LookVector.Z) * s.Z / 2
					for cx = math.floor((cf.X - hx) / 4), math.floor((cf.X + hx) / 4) do
						for cz = math.floor((cf.Z - hz) / 4), math.floor((cf.Z + hz) / 4) do
							local x, z = cx * 4 + 2, cz * 4 + 2
							local q = cf:PointToObjectSpace(Vector3.new(x, cf.Y, z))
							if math.abs(q.X) <= s.X / 2 + 1 and math.abs(q.Z) <= s.Z / 2 + 1 then
								-- the top face's height at this column (gentle ramps are not level)
								local n = cf.UpVector * math.sign(cf.UpVector.Y)
								local p0 = cf.Position + n * (s.Y / 2)
								local y = p0.Y - (n.X * (x - p0.X) + n.Z * (z - p0.Z)) / n.Y
								limit(cx, cz, math.min(y, top) - c)
							end
						end
					end
					if parts % 400 == 0 then
						task.wait()
					end
				end
			end
		end
	end
	return L.applyTerrainCaps(cap), parts
end

-- Level the terrain in a box to the plain ground (top at ~0): every voxel above y 0 becomes
-- air and the -4..0 layer is set to the map's usual ground occupancy (surface ~-0.2). Water
-- is left alone. Returns the voxel columns changed.
function L.flattenGround(x0: number, x1: number, z0: number, z1: number, top: number?): number
	local T = workspace.Terrain
	local Y1 = top or 140
	local region = Region3.new(Vector3.new(x0, -4, z0), Vector3.new(x1, Y1, z1)):ExpandToGrid(4)
	local mats, occs = T:ReadVoxels(region, 4)
	local size = mats.Size
	local n = 0
	for ix = 1, size.X do
		for iz = 1, size.Z do
			local changed = false
			for iy = 1, size.Y do
				local m = mats[ix][iy][iz]
				if m ~= Enum.Material.Water then
					if iy == 1 then
						local want = 0.45
						if m == Enum.Material.Air or occs[ix][iy][iz] < 0.3 then
							mats[ix][iy][iz] = Enum.Material.Grass
						end
						if math.abs(occs[ix][iy][iz] - want) > 0.02 then
							occs[ix][iy][iz] = want
							changed = true
						end
					elseif m ~= Enum.Material.Air then
						mats[ix][iy][iz] = Enum.Material.Air
						occs[ix][iy][iz] = 0
						changed = true
					end
				end
			end
			if changed then
				n += 1
			end
		end
	end
	T:WriteVoxels(region, 4, mats, occs)
	return n
end

-- Grass in the gaps: around every level-topped hard surface under `roots`, a point 1.5
-- studs past each edge that shows grass terrain sunk below the surface, with another hard
-- surface 4 studs further on (a slot between kerb and floor, road and rail bed, deck and
-- boardwalk) gets its 4x4 voxel column and the 8 around it turned from grass to Ground (no
-- grass blades), without moving the ground. Returns the columns changed and the gaps found.
function L.degrassGaps(roots: { Instance }): (number, number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	local map = workspace:FindFirstChild("Map")
	for _, n in { "StuntGates", "Hideouts", "Spawns" } do
		local f = map and map:FindFirstChild(n)
		if f then
			table.insert(ignore, f)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local cap: { [number]: { [number]: number } } = {}
	local gaps = 0
	local seen = {}
	for _, root in roots do
		for _, p in root:GetDescendants() do
			if p:IsA("BasePart") and p.CanCollide and p.Size.X >= 6 and p.Size.Z >= 6 and math.abs(p.CFrame.UpVector.Y) > 0.985 then
				local cf, s = p.CFrame, p.Size
				local top = p.Position.Y + s.Y / 2
				if top < 6 and top > -3 then
					for _, e in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
						local span = if e[1] ~= 0 then s.Z else s.X
						local n = math.max(1, math.floor(span / 8))
						for k = 0, n do
							local t = (k / n - 0.5) * 0.96
							local lx = if e[1] ~= 0 then e[1] * (s.X / 2 + 1.5) else t * s.X
							local lz = if e[2] ~= 0 then e[2] * (s.Z / 2 + 1.5) else t * s.Z
							local w = cf:PointToWorldSpace(Vector3.new(lx, 0, lz))
							local r = workspace:Raycast(Vector3.new(w.X, top + 8, w.Z), Vector3.new(0, -20, 0), params)
							if r and r.Instance == workspace.Terrain and GRASSY[r.Material] and r.Position.Y < top - 0.4 then
								local o = cf:PointToWorldSpace(Vector3.new(lx + e[1] * 4, 0, lz + e[2] * 4))
								local r2 = workspace:Raycast(Vector3.new(o.X, top + 8, o.Z), Vector3.new(0, -20, 0), params)
								if r2 and r2.Instance ~= workspace.Terrain and math.abs(r2.Position.Y - top) < 1.2 then
									local cx, cz = math.floor(w.X / 4), math.floor(w.Z / 4)
									local key = cx .. "," .. cz
									if not seen[key] then
										seen[key] = true
										gaps += 1
										for dx = -1, 1 do
											for dz = -1, 1 do
												cap[cx + dx] = cap[cx + dx] or {}
												cap[cx + dx][cz + dz] = 999 -- no trimming, grass swap only
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end
		task.wait()
	end
	return L.applyTerrainCaps(cap), gaps
end

-- Yield every n calls so long builds stay responsive.
local tick = 0
function L.breathe(n: number?)
	tick += 1
	if tick % (n or 200) == 0 then
		task.wait()
	end
end

function L.count(inst: Instance): number
	local n = 0
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

----------------------------------------------------------------------------------------
-- Painted markings (user, 2026-10-20: "make street lines painted not parts on top of
-- road"). Lines are Frames in a SurfaceGui ("Paint") on the upward face of the road part
-- under them: lit like the asphalt (LightInfluence 1), not AlwaysOnTop, no parts at all.
-- L.paintLine raycasts down along the line, so a line crossing several deck pieces (box
-- slabs, the wedge pairs of bends and banks, junction pads) is split exactly where the
-- surface below changes and each piece is drawn on its own part.
----------------------------------------------------------------------------------------
L.PAINT_PPS = 10 -- canvas density (sizes and positions are Scale, so this is only raster detail)
L.PAINT_TONE = 0.78 -- flat Frames read brighter than the PBR asphalt: paint colour x 0.78
local paintRng = Random.new(20261020) -- per-stroke wear (transparency 0.24..0.34)
L.PAINT_MAXDIST = 1400
-- per face, in part space: outward normal, the canvas' right (ex) and down (ey) axes.
-- Top and Right were checked in Studio (2026-10-20: Top's canvas X runs along -Z, its Y
-- along +X); a SurfaceGui on a wedge's triangular side draws over the whole rectangle,
-- so strokes are cut to the triangle by L.paintLine's runs. Bottom is never painted.
local PAINT_FACE = {
	[Enum.NormalId.Top] = { n = V3(0, 1, 0), ex = V3(0, 0, -1), ey = V3(1, 0, 0) },
	[Enum.NormalId.Right] = { n = V3(1, 0, 0), ex = V3(0, 0, -1), ey = V3(0, -1, 0) },
	[Enum.NormalId.Left] = { n = V3(-1, 0, 0), ex = V3(0, 0, 1), ey = V3(0, -1, 0) },
	[Enum.NormalId.Front] = { n = V3(0, 0, -1), ex = V3(1, 0, 0), ey = V3(0, -1, 0) },
	[Enum.NormalId.Back] = { n = V3(0, 0, 1), ex = V3(-1, 0, 0), ey = V3(0, -1, 0) },
}
L.PAINT_FACE = PAINT_FACE
local function absDot(a: Vector3, b: Vector3): number
	return math.abs(a.X * b.X) + math.abs(a.Y * b.Y) + math.abs(a.Z * b.Z)
end
L.paintStats = { guis = 0, frames = 0, misses = 0 }

-- The face of `part` whose outward normal is closest to world direction `up`.
function L.paintFace(part: BasePart, up: Vector3): Enum.NormalId
	local lu = part.CFrame:VectorToObjectSpace(up)
	local best, bd = Enum.NormalId.Top, -2
	for id, f in PAINT_FACE do
		local d = f.n:Dot(lu)
		if d > bd then
			best, bd = id, d
		end
	end
	return best
end

function L.paintGui(part: BasePart, face: Enum.NormalId): SurfaceGui
	for _, g in part:GetChildren() do
		if g:IsA("SurfaceGui") and g.Name == "Paint" and g.Face == face then
			return g
		end
	end
	local g = Instance.new("SurfaceGui")
	g.Name = "Paint"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = L.PAINT_PPS
	g.LightInfluence = 1
	g.AlwaysOnTop = false
	g.MaxDistance = L.PAINT_MAXDIST
	g.ClipsDescendants = true
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.Parent = part
	L.paintStats.guis += 1
	return g
end

-- One straight stroke a -> b (world points on or just above the face), `width` studs wide.
function L.paintSeg(part: BasePart, face: Enum.NormalId, a: Vector3, b: Vector3, width: number, color: Color3, transparency: number?): Frame?
	local f = PAINT_FACE[face]
	local size = part.Size
	local W, H = absDot(size, f.ex), absDot(size, f.ey)
	local origin = f.n * (absDot(size, f.n) / 2) - f.ex * (W / 2) - f.ey * (H / 2)
	local la, lb = part.CFrame:PointToObjectSpace(a) - origin, part.CFrame:PointToObjectSpace(b) - origin
	local ua, va, ub, vb = la:Dot(f.ex), la:Dot(f.ey), lb:Dot(f.ex), lb:Dot(f.ey)
	local du, dv = ub - ua, vb - va
	local len = math.sqrt(du * du + dv * dv)
	if len < 0.05 or W < 0.01 or H < 0.01 then
		return nil
	end
	-- Scale sizes would squash under Rotation on a non-square canvas, so the size is in
	-- canvas pixels (fractional offsets are rounded; PPS 10 = 0.1 stud steps).
	local pps = L.PAINT_PPS
	local fr = Instance.new("Frame")
	fr.Name = "Line"
	fr.BorderSizePixel = 0
	fr.BackgroundColor3 = Color3.new(color.R * L.PAINT_TONE, color.G * L.PAINT_TONE, color.B * L.PAINT_TONE)
	fr.BackgroundTransparency = transparency or (0.24 + paintRng:NextNumber(0, 0.1))
	fr.AnchorPoint = Vector2.new(0.5, 0.5)
	fr.Position = UDim2.fromScale(((ua + ub) / 2) / W, ((va + vb) / 2) / H)
	fr.Size = UDim2.fromOffset(math.max(1, math.floor(len * pps + 0.5)), math.max(1, math.floor(width * pps + 0.5)))
	fr.Rotation = math.deg(math.atan2(dv, du))
	fr.Parent = L.paintGui(part, face)
	L.paintStats.frames += 1
	return fr
end

local paintParams = RaycastParams.new()
paintParams.FilterType = Enum.RaycastFilterType.Exclude
paintParams.RespectCanCollide = true -- only the drivable surface (old line parts never collide)
paintParams.FilterDescendantsInstances = { workspace.Terrain } -- a SurfaceGui on Terrain draws nothing useful

-- A painted line a -> b following whatever road surface lies under it.
-- opts: up (surface normal, default world up), transparency, step (sampling, default 1.5)
function L.paintLine(a: Vector3, b: Vector3, width: number, color: Color3, opts: { [string]: any }?): number
	local o = opts or {}
	local up = o.up or Vector3.yAxis
	local len = (b - a).Magnitude
	if len < 0.05 then
		return 0
	end
	local function probe(t: number): (BasePart?, Vector3?)
		local p = a:Lerp(b, t)
		local r = workspace:Raycast(p + up * 1.2, -up * 2.6, paintParams)
		if r and r.Instance:IsA("BasePart") then
			return r.Instance :: BasePart, r.Normal
		end
		return nil, nil
	end
	local n = math.max(1, math.ceil(len / (o.step or 1.5)))
	local runs = {} -- { part, normal, t0, t1 }
	local prevPart, prevN = probe(0)
	local runStart = 0
	for i = 1, n do
		local t = i / n
		local pt, nt = probe(t)
		if pt ~= prevPart then
			-- bisect the change between (i-1)/n and t to ~1/100 stud
			local lo, hi = (i - 1) / n, t
			for _ = 1, 8 do
				local mid = (lo + hi) / 2
				if probe(mid) == prevPart then
					lo = mid
				else
					hi = mid
				end
			end
			if prevPart then
				table.insert(runs, { prevPart, prevN, runStart, (lo + hi) / 2 })
			end
			runStart = (lo + hi) / 2
			prevPart, prevN = pt, nt
		end
	end
	if prevPart then
		table.insert(runs, { prevPart, prevN, runStart, 1 })
	end
	local drawn = 0
	for _, r in runs do
		if (r[4] - r[3]) * len > 0.05 then
			local face = L.paintFace(r[1], r[2])
			-- a hair of overlap so neighbouring pieces meet without a seam
			local e = 0.02 / len
			if L.paintSeg(r[1], face, a:Lerp(b, math.max(0, r[3] - e)), a:Lerp(b, math.min(1, r[4] + e)), width, color, o.transparency) then
				drawn += 1
			end
		end
	end
	if drawn == 0 then
		L.paintStats.misses += 1
	end
	return drawn
end

-- Repaint an existing thin marking part (a template's EdgeLine / Dash / Crosswalk) onto the
-- surface under it, then remove the part. Its long horizontal axis is the stroke.
function L.paintPart(p: BasePart, color: Color3?, opts: { [string]: any }?): number
	local cf, s = p.CFrame, p.Size
	-- the part's local axis closest to world up is its thickness
	local axes = { { cf.RightVector, s.X }, { cf.UpVector, s.Y }, { -cf.LookVector, s.Z } }
	table.sort(axes, function(x, y)
		return math.abs(x[1].Y) > math.abs(y[1].Y)
	end)
	local upA, thick = axes[1][1], axes[1][2]
	if upA.Y < 0 then
		upA = -upA
	end
	local long, short = axes[2], axes[3]
	if long[2] < short[2] then
		long, short = short, long
	end
	local top = cf.Position + upA * (thick / 2)
	local a, b = top - long[1] * (long[2] / 2), top + long[1] * (long[2] / 2)
	local col = color or p.Color
	p:Destroy()
	local o = table.clone(opts or {})
	o.up = o.up or upA
	return L.paintLine(a, b, short[2], col, o)
end

return L
