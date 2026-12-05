--!strict
-- CosmeticFxController: the shop's item looks that Visuals does not draw itself, on every
-- player Roadster (car attributes from VehicleService) and on the garage showroom car.
--   Rims        rim face / lip / spokes / hub cap recoloured (material / reflectance from the
--               item; `spoke` = the spoke colour). `glow` items (Cyber, Aurora) light the spokes'
--               outward faces with self-lit SurfaceGuis (LightInfluence 0, under the bloom
--               threshold), never Neon (user's no-Neon rule; Cyber was Neon until 2026-10-23);
--               `ring` items (Aurora) add lit rings round the face edge (+ a faint halo), the lip
--               and the smoked hub cap (`hub`); a palette `anim` (Config.AnimPalettes, e.g.
--               "aurora") sweeps every lit part with the underglow (RIM_GLOW.Rate, near cars)
--   Tint        window glass colour (and reflectance)
--   WingFinish  the retracting rear wing's blade and endplates (Visuals' WingBlade / WingLip /
--               WingEndplate, role "WingPaint"): Sport satin black, Track follows the paint,
--               Carbon / Gold their own finish
--   Underglow   an LED kit (2026-10-26, like the user's GTA garage photo): thin self-lit strips
--               just under the body's edges (sills, nose, tail), lights under and beside the
--               car, and a smooth self-lit glow on the road hugging the body (fades out in the
--               air); "Pulse" beats, a palette anim ("aurora") sweeps its colours. Tiers
--               (Shared/CosmeticTiers): Rare+ breathes, Epic+ a light chases round the strips
--   Trail       two ribbons lying flat on the road from just behind the rear tyres, each a soft
--               additive glow round a solid bright core (readable by day), on only while the car
--               is on the ground with the gas (or BOOST) down; Rare shimmers, Epic adds pulses
--               running back along the core, Legendary / crate / pass items add sparkles left on
--               the road; Rainbow / Aurora flow their colours back along the ribbons; a row's own
--               `sparkle` (the Admin Blue trail: CosmeticTiers.Sparkle) sheds twinkles and glints instead
-- Data-driven targets (TARGETS below): parts are found by name in the visual model, or by the
-- attribute CosmeticRole on any part ("RimFace", "RimSpoke", "Glass", "WingPaint"), so a new
-- car model only needs to name or tag its parts. Changed parts remember their original look
-- and get it back when the default item is equipped.
-- API: CosmeticFxController.applyTo(visual, attrs)   attrs = Config.lookAttributes(equipped)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CosmeticTiers = require(Shared:WaitForChild("CosmeticTiers"))
local Visuals = require(Shared:WaitForChild("Visuals"))
local PaintStars = require(Shared:WaitForChild("PaintStars")) -- a paint's own stars (Career Gold's twinkles on the body; 2026-11-07)
local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local CosmeticFxController = {}

-- names: the procedural car (RimDisc / StarSpoke ...) and the Creator Store model car
-- (Visuals.buildModelWheel: WheelRim / WheelDisc / WheelHub; buildModelBody: BodyGlass).
-- Glass by material skips the model's other "Body*" glass (roof, head lamps).
-- The rim is four roles: face (the disc), lip (the outer ring), spokes, hub cap. Items without
-- `ring` paint the lip like the face and the hub like the spokes (one look per pair, as before).
local TARGETS = {
	RimFace = { names = { RimDisc = true, WheelRim = true } },
	RimLip = { names = { RimEdge = true } },
	RimSpoke = { names = { StarSpoke = true, WheelDisc = true } },
	RimHub = { names = { HubCap = true, WheelHub = true } },
	Glass = { names = { BodyGlass = true }, material = Enum.Material.Glass, skipPrefix = "Body" },
	WingPaint = { names = { WingBlade = true, WingTip = true, WingEndplate = true, WingLip = true } },
}
local SLOTS = { "Rims", "Tint", "WingFinish", "Underglow", "Trail", "Paint" }
-- Underglow (2026-10-26 rework, user with a GTA garage photo: "Underglow make it more realistic like
-- in referenced image"): an LED kit under the body, placed by CosmeticTiers.Kit (the strips, the
-- body outline the road glow hugs, its fade profile and where the trail starts, shared with the
-- shop's 3D preview). Never Neon: self-lit SurfaceGuis (LightInfluence 0) and lights.
local KIT = CosmeticTiers.Kit
-- a car's own body's kit (2026-11-06: the Roadster V2 sits on its own geometry; the visual's Body attribute, CosmeticTiers.kitFor)
local function kitOf(visual: Instance?): any
	return if visual and CosmeticTiers.kitFor then CosmeticTiers.kitFor(visual:GetAttribute("Body")) else KIT
end
-- STRIPS (KIT.strips): the light source you see, a thin bright line just under the body's edge
local STRIP = {
	Hot = 0.3, -- the tube's colour: the item colour this far toward white
	PixelsPerStud = 40,
	Range = 300, -- the strips' MaxDistance
}
-- LIGHTS: a PointLight beside each sill (the lower body, the tyres, the road and whatever stands
-- beside the car); x the tier's `light`. The costly part of the kit, so only for cars within Range
-- studs of the camera and never on Low graphics / phones (CosmeticTiers.lite): the strips and the
-- road glow carry the look there (user 2026-10-26: "make sure that it doenst cause too much lag").
-- Off while the camera is inside that car's cabin (first person; Visuals.cameraInside).
local LIGHTS = {
	HolderY = 0.7,
	Side = { X = 3.95, Y = 0.35, Z = 0, Range = 8, Brightness = 2.4 },
	Range = 180,
}
-- POOL: the glow on the road, readable by day too (the lights barely show then, and Voxel lighting
-- smears them into blocks): a thin invisible part at the road under the tyres carrying a SurfaceGui
-- (LightInfluence 0, under the bloom threshold 2) of fine stacked rounded rings in the item colour,
-- hugging the body's outline (KIT.outline) with KIT.glow's profile: Peak right under its edge, a
-- bright core plus a soft wide halo that fades to nothing by its Margin (user 2026-10-26: "the edge
-- of the glow needs to be faded on ground"); no visible steps (Rings rings of ~0.1 studs; the
-- 10-24 pool's 10 rings over 4.4 studs read as stacked bands). World cars fade it with their height
-- over the ground (one ray every Rate s), so it never floats under a jumping or flying car;
-- showroom / lobby / preview cars keep it on.
local POOL = {
	Rings = 30,
	Brightness = 1.85,
	Lift = 0.12, -- studs above the root (= the road under the tyres)
	PixelsPerStud = 24,
	FadeFrom = 1.2, FadeTo = 4, -- root height over the ground (studs): full .. gone
	FadeRate = 6, -- per s, eased
	Rate = 0.05, -- ground rays for cars in the world (s)
	Range = 320, -- no rays beyond this from the camera; also the gui's MaxDistance
}
-- TRAIL: where the ribbons start (KIT.trail: just behind where each rear tyre meets the road; the
-- trail used to start at the visual's bounding-box corners, which the underglow's road glow part
-- widened by its margin, 3+ studs out from the wheels); ground checks for other players' cars.
local TRAIL = {
	Ray = 0.1, -- s between ground rays under another player's car
	Ground = 1.3, -- studs: the road this close under the root = on the ground
}
-- trail and underglow tiers (sizes, rates, layers): Shared/CosmeticTiers

-- self-lit rim parts (glow items): every brightness stays under Lighting's bloom threshold (2),
-- like Visuals' lamp faces. `ring` items (ROADSTER AURORA, user 2026-10-23: "for robux car make
-- the wheels look cooler") add lit rings: the face's outer edge (+ a faint inner halo), the lip
-- and the hub cap. Ring thickness = a share of that cylinder's diameter; canvases in pixels.
local RIM_GLOW = {
	-- 1.3 (checked in play, day and garage): brighter washes the palette out to pale cyan, 1.0
	-- reads like flat paint by day
	Brightness = 1.3, -- spokes
	Tube = 0.45, -- spoke faces: a tube-light gradient across the width (edges this transparent)
	-- FaceInset (studs) = how much the face disc shrinks so the lip shows as a ring; Lip = the lit
	-- ring's width on the lip (a share of its diameter, a little wider than the band that shows);
	-- Halo = a faint lit band just inside the face edge; Hub = the hub cap's ring
	Ring = { Brightness = 1.3, Canvas = 256, FaceInset = 0.08, Lip = 0.07, Halo = 0.05, HaloAlpha = 0.8, Hub = 0.16, HubCanvas = 64 },
	-- The mesh wheel (the Roadster V2's six-bar wheel, 2026-11-03 in the car model local copy): a mesh takes no SurfaceGui on its surface, so
	-- every lit piece of a wheel is drawn on ONE clear plate just in front of the bars (1 canvas a wheel
	-- where the parts wheel had 8): the six bars (Frames along them) and, for `ring` items, the rings.
	-- Studs, measured on the model (wheel_model.py): Diameter = the lip's outside.
	Plate = { Diameter = 2.21, Lift = 0.006, BarFrom = 0.23, BarTo = 0.97, BarWidth = 0.18, LipWidth = 0.07, HaloWidth = 0.05, HubRadius = 0.205, HubWidth = 0.035 },
	Rate = 0.05, -- palette colour writes every 0.05 s (an 8 s sweep needs no 60 Hz)
	Range = 300, -- no colour writes for cars farther than this from the camera
}

type Rec = {
	visual: Model,
	parts: { [string]: { BasePart } }?,
	sig: string,
	glow: any?,
	trail: any?, -- { id, style, tier, base, glows, cores, sparks, made, on, wantAt }
	gNext: number?, -- next ground ray under another player's car (trail)
	gOn: boolean?, -- that car was on the ground at the last ray
	fxNext: number?, -- next glow / trail animation write (os.clock)
	car: Model?,
	rimGuis: { SurfaceGui }?, -- every lit rim surface (cleared together)
	rimFills: { Frame }?, -- spoke faces (BackgroundColor3 follows the palette)
	rimStrokes: { UIStroke }?, -- rings (Color follows the palette)
	rimPlates: { BasePart }?, -- the mesh wheels' clear plates (destroyed with the glow)
	rimAnim: string?,
	rimNext: number?,
	root: BasePart?,
	stars: any?, -- a paint's own stars (PaintStars: Career Gold), nil = none
}
local recs: { [Model]: Rec } = {}
local originals: { [BasePart]: { Color: Color3, Material: Enum.Material, Reflectance: number } } = {}
local CarVisual: any = nil

local function rgb(c: any): Color3
	return if type(c) == "table" then Color3.fromRGB(c[1], c[2], c[3]) else Color3.new(1, 1, 1)
end

local function collect(visual: Model): { [string]: { BasePart } }
	local out = { RimFace = {}, RimLip = {}, RimSpoke = {}, RimHub = {}, Glass = {}, WingPaint = {} }
	for _, d in visual:GetDescendants() do
		if d:IsA("BasePart") then
			local role = d:GetAttribute("CosmeticRole")
			if type(role) == "string" and out[role] then
				table.insert(out[role], d)
			else
				for name, t in TARGETS do
					local byMaterial = t.material and d.Material == t.material
						and not (t.skipPrefix and string.sub(d.Name, 1, #t.skipPrefix) == t.skipPrefix)
					if (t.names and t.names[d.Name]) or byMaterial then
						table.insert(out[name], d)
						break
					end
				end
			end
		end
	end
	return out
end

local function remember(p: BasePart)
	if not originals[p] then
		originals[p] = { Color = p.Color, Material = p.Material, Reflectance = p.Reflectance, Size = p.Size }
		p.Destroying:Connect(function()
			originals[p] = nil
		end)
	end
end

local function restore(list: { BasePart })
	for _, p in list do
		local o = originals[p]
		if o then
			p.Color, p.Material, p.Reflectance = o.Color, o.Material, o.Reflectance
			if p.Size ~= o.Size then
				p.Size = o.Size
			end
		end
	end
end

-- `ring` rims shrink the face disc by `inset` studs all round, so a band of the (lit) lip shows
-- round it: a real ring, also in the shop's ViewportFrame previews, where SurfaceGuis don't
-- draw. 0 = the size the car was built with.
local function setFaceInset(list: { BasePart }, inset: number)
	for _, p in list do
		remember(p)
		local o = originals[p]
		if o and p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
			local want = if inset > 0 then o.Size - Vector3.new(0, 2 * inset, 2 * inset) else o.Size
			if p.Size ~= want then
				p.Size = want
			end
		end
	end
end

-- An item without material / reflectance gets the part's own (built) ones, so a look never
-- depends on the item worn before it.
local function paint(list: { BasePart }, color: Color3, material: string?, reflectance: number?)
	for _, p in list do
		remember(p)
		local o = originals[p]
		p.Color = color
		local m: Enum.Material? = nil
		if material then
			local ok, found = pcall(function()
				return (Enum.Material :: any)[material]
			end)
			if ok and found then
				m = found
			end
		end
		p.Material = m or o.Material
		p.Reflectance = reflectance or o.Reflectance
	end
end

local function rootOf(visual: Model): BasePart?
	return visual.PrimaryPart or visual:FindFirstChildWhichIsA("BasePart")
end

-- Glowing rims: a self-lit face (SurfaceGui, LightInfluence 0, one Frame) on the outward side of
-- every block spoke. Outward = away from the model's centre, so it works on the whole car and on
-- the shop's single-wheel preview (whose centre is the tyre's). Cylinders / meshes only take the
-- colour (a SurfaceGui would draw a rectangle across their box face).
local function clearRimGlow(rec: Rec)
	for _, gui in rec.rimGuis or {} do
		gui:Destroy()
	end
	for _, plate in rec.rimPlates or {} do
		plate:Destroy()
	end
	rec.rimGuis, rec.rimFills, rec.rimStrokes, rec.rimPlates = nil, nil, nil, nil
	rec.rimAnim, rec.rimNext = nil, nil
end

-- A self-lit SurfaceGui on the part's outward side face (+X / -X: block spokes lie flat on the
-- wheel, the rim cylinders' axis is X, so that face is their round cap).
local function rimSurface(rec: Rec, p: BasePart, mid: Vector3, canvas: Vector2, brightness: number): SurfaceGui
	local outward = (p.Position - mid):Dot(p.CFrame.RightVector) >= 0
	local gui = Instance.new("SurfaceGui")
	gui.Name = "RimGlow"
	gui.Face = if outward then Enum.NormalId.Right else Enum.NormalId.Left
	gui.LightInfluence = 0
	gui.Brightness = brightness
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = canvas
	gui.ClipsDescendants = true
	table.insert(rec.rimGuis :: { SurfaceGui }, gui)
	return gui
end

-- A lit ring on a round cap: its outer edge `inset` canvas px inside the cap's edge, `width` px
-- wide (a UIStroke round a circle; the stroke grows outward from the frame's border).
local function rimRing(rec: Rec, gui: SurfaceGui, color: Color3, width: number, inset: number, alpha: number?)
	local c = gui.CanvasSize.X
	local d = c - 2 * (inset + width)
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.BackgroundTransparency = 1
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromOffset(d, d)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = width
	stroke.Color = color
	stroke.Transparency = alpha or 0
	stroke.Parent = ring
	ring.Parent = gui
	table.insert(rec.rimStrokes :: { UIStroke }, stroke)
end

-- The mesh wheel's lit plate, welded to the tyre in front of the bars (see RIM_GLOW.Plate). Nothing to
-- do in a ViewportFrame preview (no weld there, and no SurfaceGuis draw): the painted meshes show.
local function meshGlowPlate(rec: Rec, spokes: BasePart, mid: Vector3, color: Color3, ring: boolean)
	local w = spokes:FindFirstChildOfClass("Weld")
	local tyre = w and w.Part0
	if not tyre then
		return
	end
	local P = RIM_GLOW.Plate
	local plate = Instance.new("Part")
	plate.Name = "RimGlowPlate"
	-- (x the wheel's scale: a kit car's Roadster wheel is scaled to its own radius, KitCar; 1.94 = the StarSpoke mesh's height)
	plate.Size = Vector3.new(0.02, P.Diameter, P.Diameter) * Vector3.new(1, spokes.Size.Y / 1.94, spokes.Size.Y / 1.94)
	plate.CFrame = spokes.CFrame * CFrame.new(spokes.Size.X / 2 + P.Lift + 0.01, 0, 0)
	plate.Transparency = 1
	plate.Anchored = false
	plate.Massless = true
	plate.CanCollide, plate.CanTouch, plate.CanQuery, plate.CastShadow = false, false, false, false
	plate.Parent = spokes.Parent
	local weld = Instance.new("Weld")
	weld.Part0 = tyre
	weld.Part1 = plate
	weld.C0 = tyre.CFrame:ToObjectSpace(plate.CFrame)
	weld.Parent = plate
	table.insert(rec.rimPlates :: { BasePart }, plate)
	local canvas = RIM_GLOW.Ring.Canvas
	local px = canvas / P.Diameter
	local gui = rimSurface(rec, plate, mid, Vector2.new(canvas, canvas), RIM_GLOW.Brightness)
	gui.MaxDistance = RIM_GLOW.Range
	local rm = (P.BarFrom + P.BarTo) / 2
	for k = 0, 5 do
		local a = math.rad(60 * k)
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BorderSizePixel = 0
		fill.AnchorPoint = Vector2.new(0.5, 0.5)
		fill.Position = UDim2.fromOffset(canvas / 2 + math.sin(a) * rm * px, canvas / 2 - math.cos(a) * rm * px)
		fill.Size = UDim2.fromOffset(P.BarWidth * px, (P.BarTo - P.BarFrom) * px)
		fill.Rotation = 60 * k
		fill.BackgroundColor3 = color
		if ring then
			local tube = Instance.new("UIGradient")
			tube.Name = "Tube"
			tube.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, RIM_GLOW.Tube),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, RIM_GLOW.Tube),
			})
			tube.Parent = fill
		end
		fill.Parent = gui
		table.insert(rec.rimFills :: { Frame }, fill)
	end
	if ring then
		local lip = math.max(2, math.floor(P.LipWidth * px + 0.5))
		rimRing(rec, gui, color, lip, 0)
		rimRing(rec, gui, color, math.max(2, math.floor(P.HaloWidth * px + 0.5)), lip, RIM_GLOW.Ring.HaloAlpha)
		local hub = math.max(2, math.floor(P.HubWidth * px + 0.5))
		rimRing(rec, gui, color, hub, math.floor((P.Diameter / 2 - P.HubRadius) * px + 0.5))
	end
	gui.Parent = plate
end

local function setRimGlow(rec: Rec, parts: { [string]: { BasePart } }, color: Color3, anim: string?, ring: boolean)
	clearRimGlow(rec)
	local ok, centre = pcall(function()
		return (rec.visual:GetBoundingBox()).Position
	end)
	local mid: Vector3 = if ok then centre else Vector3.zero
	rec.rimGuis, rec.rimFills, rec.rimStrokes, rec.rimPlates = {}, {}, {}, {}
	for _, p in parts.RimSpoke do
		if p:IsA("MeshPart") then
			meshGlowPlate(rec, p, mid, color, ring)
		elseif p:IsA("Part") and p.Shape == Enum.PartType.Block then
			local gui = rimSurface(rec, p, mid, Vector2.new(32, 8), RIM_GLOW.Brightness)
			local fill = Instance.new("Frame")
			fill.Name = "Fill"
			fill.BorderSizePixel = 0
			fill.Size = UDim2.fromScale(1, 1)
			fill.BackgroundColor3 = color
			if ring then
				-- on a spoke's side face the canvas X runs across the blade (part Z, 0.21 wide) and Y
				-- along it (part Y): Rotation 0 = a bright core line with softer long edges (measured in
				-- play: Rotation 90 only brightened the middle of the length)
				local tube = Instance.new("UIGradient")
				tube.Name = "Tube"
				tube.Rotation = 0
				tube.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, RIM_GLOW.Tube),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(1, RIM_GLOW.Tube),
				})
				tube.Parent = fill
			end
			fill.Parent = gui
			gui.Parent = p
			table.insert(rec.rimFills :: { Frame }, fill)
		end
	end
	if ring then
		local R = RIM_GLOW.Ring
		local function round(p: BasePart): boolean
			return p:IsA("Part") and p.Shape == Enum.PartType.Cylinder
		end
		-- the lip: the band of it that shows round the (shrunk) face is the bright ring; the spoke
		-- tips run into it
		for _, p in parts.RimLip do
			if round(p) then
				local gui = rimSurface(rec, p, mid, Vector2.new(R.Canvas, R.Canvas), R.Brightness)
				rimRing(rec, gui, color, math.max(2, math.floor(R.Canvas * R.Lip + 0.5)), 0)
				gui.Parent = p
			end
		end
		-- the face: a faint lit band just inside its edge (the ring's light on the smoked chrome)
		for _, p in parts.RimFace do
			if round(p) then
				local gui = rimSurface(rec, p, mid, Vector2.new(R.Canvas, R.Canvas), R.Brightness)
				rimRing(rec, gui, color, math.max(2, math.floor(R.Canvas * R.Halo + 0.5)), 0, R.HaloAlpha)
				gui.Parent = p
			end
		end
		-- the hub cap: a small lit ring round the smoked-chrome centre
		for _, p in parts.RimHub do
			if round(p) then
				local gui = rimSurface(rec, p, mid, Vector2.new(R.HubCanvas, R.HubCanvas), R.Brightness)
				rimRing(rec, gui, color, math.max(2, math.floor(R.HubCanvas * R.Hub + 0.5)), 1)
				gui.Parent = p
			end
		end
	end
	rec.root = rootOf(rec.visual)
	rec.rimAnim = if type(anim) == "string" and Config.AnimPalettes[anim] ~= nil then anim else nil
end

-- The road glow's rings, outermost first: inset (studs in from the outer edge), own opacity, heat.
-- Each ring's opacity makes the combined opacity of rings 1..k equal the profile in the middle of
-- band k (CosmeticTiers.glowAt of how far that band lies outside the body's edge); a last ring
-- fills the body's own outline (under the car) at the profile's peak.
local poolRings: { { inset: number, alpha: number, hot: number } }? = nil
local function ringsOfPool(): { { inset: number, alpha: number, hot: number } }
	if poolRings then
		return poolRings
	end
	local out = {}
	local n, band = POOL.Rings, KIT.glow.Margin / POOL.Rings
	local prev = 0
	for k = 1, n + 1 do
		local dOut = if k > n then 0 else KIT.glow.Margin - (k - 0.5) * band
		local want, hot = CosmeticTiers.glowAt(dOut)
		table.insert(out, {
			inset = math.min(k - 1, n) * band,
			alpha = math.clamp(1 - (1 - want) / (1 - prev), 0, 1),
			hot = hot,
		})
		prev = want
	end
	poolRings = out
	return out
end

local WHITE = Color3.new(1, 1, 1)
local function poolColor(pool: any, c: Color3)
	for i, f in pool.frames do
		f.BackgroundColor3 = c:Lerp(WHITE, pool.rings[i].hot)
	end
end

-- fade 0..1 (a world car's height over the ground); writes only on a visible change
local function poolFade(pool: any, fade: number)
	if math.abs(fade - (pool.shown or -1)) < 0.02 and not (fade == 0 and pool.shown ~= 0) then
		return
	end
	pool.shown = fade
	pool.gui.Enabled = fade > 0.01
	local gain = pool.gain or 1 -- the item tier's opacity gain (CosmeticTiers.Underglow)
	for i, f in pool.frames do
		f.BackgroundTransparency = 1 - math.min(0.95, pool.rings[i].alpha * gain) * fade
	end
end

local function kp(t: number, v: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(t, v)
end

-- an invisible, massless helper welded to the visual's root at `c0` (root frame)
local function helper(name: string, size: Vector3, root: BasePart, c0: CFrame, holder: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Transparency = 1
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CFrame = root.CFrame * c0
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = root, p, c0
	weld.Parent = p
	p.Parent = holder
	return p
end

-- The glow on the road: a part at the road under the tyres (the visual's root) carrying the rings,
-- each a rounded rectangle offset out from the body's outline (KIT.outline).
local function makePool(root: BasePart, holder: BasePart, kit: any?): any
	local O = (kit or KIT).outline
	local w = 2 * (O.halfX + KIT.glow.Margin)
	local l = (O.back - O.front) + 2 * KIT.glow.Margin
	local p = helper("UnderglowPool", Vector3.new(w, 0.05, l), root, CFrame.new(0, POOL.Lift, (O.front + O.back) / 2), holder)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Pool"
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.Brightness = POOL.Brightness
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = POOL.PixelsPerStud
	gui.MaxDistance = POOL.Range
	gui.ClipsDescendants = true
	local rings = ringsOfPool()
	local frames = {}
	local pps = POOL.PixelsPerStud
	for i, r in rings do
		local f = Instance.new("Frame")
		f.Name = "Ring" .. i
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.new(1, -2 * r.inset * pps, 1, -2 * r.inset * pps)
		f.BackgroundTransparency = 1 - r.alpha
		f.ZIndex = i
		-- an offset outline of the body: its corners round by how far out the ring lies
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, (O.corner + KIT.glow.Margin - r.inset) * pps)
		corner.Parent = f
		f.Parent = gui
		frames[i] = f
	end
	gui.Parent = p
	return { part = p, gui = gui, frames = frames, rings = rings, fade = 1, target = 1, shown = 1, next = 0 }
end

-- The LED strips (KIT.strips): thin invisible helpers under the body's edges, each with a self-lit
-- SurfaceGui on its outward face (the lit tube: the item colour toward white) and a CHASE overlay
-- (a bright band running along it, shown by the Epic+ tiers).
local function makeStrips(root: BasePart, holder: BasePart, kit: any?): { any }
	local out = {}
	for _, s in (kit or KIT).strips do
		local p = helper("UnderglowStrip", s.size, root, CFrame.new(s.pos), holder)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Strip"
		gui.Face = s.face
		gui.LightInfluence = 0
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = STRIP.PixelsPerStud
		gui.MaxDistance = STRIP.Range
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BorderSizePixel = 0
		fill.Size = UDim2.fromScale(1, 1)
		fill.Parent = gui
		local chase = Instance.new("Frame")
		chase.Name = "Chase"
		chase.BorderSizePixel = 0
		chase.Size = UDim2.fromScale(1, 1)
		chase.BackgroundColor3 = WHITE
		chase.ZIndex = 2
		chase.Visible = false
		local grad = Instance.new("UIGradient")
		grad.Transparency = NumberSequence.new({ kp(0, 1), kp(0.32, 1), kp(0.44, 0.35), kp(0.5, 0), kp(0.56, 0.35), kp(0.68, 1), kp(1, 1) })
		grad.Parent = chase
		chase.Parent = gui
		gui.Parent = p
		table.insert(out, { gui = gui, fill = fill, chase = chase, grad = grad, from = s.from, len = s.len })
	end
	return out
end

-- The item's look on a built underglow (CosmeticTiers.Underglow by rarity): opacity and brightness
-- of the road glow, the strips' brightness and chase, the lights.
local function dressGlow(g: any, item: any)
	local U = CosmeticTiers.Underglow
	local st = CosmeticTiers.style(item)
	local tier = U[math.clamp(st.level, 1, 4)]
	g.style, g.tier, g.base, g.itemId = st, tier, rgb(item.color), item.id
	g.animated = st.flow ~= nil or tier.breathe ~= nil or tier.chase ~= nil
	local pool = g.pool
	pool.gain = tier.gain
	pool.shown = -1 -- rewrite the rings with the new gain
	pool.gui.Brightness = tier.bright
	for _, s in g.strips do
		s.gui.Brightness = tier.strip
		s.chase.Visible = tier.chase ~= nil
	end
	for _, L in g.lights do
		L.light.Brightness = L.base * tier.light
	end
end

local function glowColor(g: any, c: Color3)
	poolColor(g.pool, c)
	local hot = c:Lerp(WHITE, STRIP.Hot)
	for _, s in g.strips do
		s.fill.BackgroundColor3 = hot
	end
	for _, L in g.lights do
		L.light.Color = c
	end
end

-- One animation write of an animated underglow (CosmeticTiers.Anim rates): flowing colour, the
-- breathing brightness of all of it and the chase running round the strips (one lap = every strip
-- in turn: left side to the tail, across it, right side to the nose, across it).
local function glowTick(g: any, t: number)
	local st, tier, pool = g.style, g.tier, g.pool
	if not st then
		return
	end
	if st.flow then
		local c = CosmeticTiers.colorAt(st.flow, g.base, t)
		if (pool.shown or 0) > 0 then
			poolColor(pool, c)
		end
		local hot = c:Lerp(WHITE, STRIP.Hot)
		for _, s in g.strips do
			s.fill.BackgroundColor3 = hot
		end
		for _, L in g.lights do
			L.light.Color = c
		end
	end
	local k = 1
	if tier.breathe then
		-- Pulse beats like a heart (a sharp rise every 0.8 s), the rest breathe at 0.5 Hz
		local w = if st.flow == "cycle" then math.exp(-((t % 0.8) / 0.8) * 6) * 2 - 1 else math.sin(t * math.pi)
		k = 1 + tier.breathe * w
	end
	pool.gui.Brightness = math.min(tier.bright * k, 1.98)
	for _, s in g.strips do
		s.gui.Brightness = tier.strip * k
	end
	for _, L in g.lights do
		L.light.Brightness = L.base * tier.light * k
	end
	if tier.chase then
		local lap = g.lap or KIT.lap
		local at = ((t * tier.chase) % 1) * lap -- where the light is round the lap (studs)
		for _, s in g.strips do
			-- 0..1 along this strip, the shorter way round the lap (the band sits at 0.5 of the
			-- gradient: offset it there; off the strip it is out of view)
			local d = ((at - s.from + lap / 2) % lap) - lap / 2
			s.grad.Offset = Vector2.new(math.clamp(d / s.len, -0.2, 1.2) - 0.5, 0)
		end
	end
end

local function setGlow(rec: Rec, item: any?)
	if not item or item.default then
		if rec.glow then
			rec.glow.part:Destroy()
			rec.glow = nil
		end
		return
	end
	local root = rootOf(rec.visual)
	if not root then
		return
	end
	if not rec.glow then
		-- holder: an invisible plate under the middle of the car (everything else hangs off it, so
		-- it all goes with it); the point lights sit beside the sills
		local p = helper("Underglow", Vector3.new(4.4, 0.2, 10), root, CFrame.new(0, LIGHTS.HolderY, 0), rec.visual)
		local lights = {}
		for _, side in { -1, 1 } do
			local a = Instance.new("Attachment")
			a.Name = "UnderglowSide"
			a.Position = Vector3.new(side * LIGHTS.Side.X, LIGHTS.Side.Y - LIGHTS.HolderY, LIGHTS.Side.Z)
			a.Parent = p
			local pl = Instance.new("PointLight")
			pl.Range, pl.Brightness, pl.Shadows = LIGHTS.Side.Range, LIGHTS.Side.Brightness, false
			pl.Parent = a
			table.insert(lights, { light = pl, base = LIGHTS.Side.Brightness })
		end
		local kit = kitOf(rec.visual)
		rec.glow = { part = p, lights = lights, pool = makePool(root, p, kit), strips = makeStrips(root, p, kit), lap = kit.lap }
	end
	local g = rec.glow
	glowColor(g, rgb(item.color))
	if g.itemId ~= item.id then
		dressGlow(g, item)
	end
end

-- The lights on or off (LIGHTS.Range, Low graphics / phones), written only on a change.
local function glowLights(g: any, on: boolean)
	if g.lightsOn ~= on then
		g.lightsOn = on
		for _, L in g.lights do
			L.light.Enabled = on
		end
	end
end

-- World cars: the road glow fades with the car's height over the ground (ray along the car's down,
-- so a wall ride keeps it on the wall; the strips and lights are on the car and stay lit).
-- CanCollide decides what is ground (RespectCanCollide: map pieces with CanQuery off still count);
-- cars and the camera's effects are skipped.
local poolParams = RaycastParams.new()
poolParams.FilterType = Enum.RaycastFilterType.Exclude
poolParams.RespectCanCollide = true
poolParams.IgnoreWater = false
local function poolStep(rec: Rec, g: any, t: number, dt: number, camPos: Vector3?, lite: boolean)
	local pool = g.pool
	if not pool then
		return
	end
	if rec.car == nil then
		poolFade(pool, 1) -- showroom / lobby / previews: always on
		glowLights(g, not lite)
		return
	end
	local root = rec.root or rootOf(rec.visual)
	rec.root = root
	if not root then
		return
	end
	if t >= pool.next then
		pool.next = t + POOL.Rate
		local dist = if camPos then (root.Position - camPos).Magnitude else 0
		-- off while the camera is in this car's cabin: the lights reach through the body (no shadows)
		-- and tinted the cabin in first person (user 2026-10-27: "when in first person dont make the
		-- underglow and trail affect highlight colors")
		glowLights(g, not lite and dist <= LIGHTS.Range and not Visuals.cameraInside(rec.visual))
		if dist > POOL.Range then
			pool.target = 0
		else
			local cars = workspace:FindFirstChild("Cars")
			poolParams.FilterDescendantsInstances = { cars or rec.car, workspace.CurrentCamera }
			local up = root.CFrame.UpVector
			local hit = workspace:Raycast(root.Position + up * 1.5, up * -(POOL.FadeTo + 2), poolParams)
			local h = if hit then hit.Distance - 1.5 else math.huge
			local x = math.clamp((h - POOL.FadeFrom) / (POOL.FadeTo - POOL.FadeFrom), 0, 1)
			pool.target = 1 - x * x * (3 - 2 * x)
		end
	end
	local step = POOL.FadeRate * dt
	pool.fade = if pool.fade < pool.target then math.min(pool.target, pool.fade + step) else math.max(pool.target, pool.fade - step)
	poolFade(pool, pool.fade)
end

-- Trails (CosmeticTiers.Trail): per rear tyre a soft additive GLOW ribbon round a solid bright CORE
-- ribbon (LightInfluence 0, so it reads on a bright day road), both lying flat on the road from just
-- behind the tyre (FaceCamera off, the two attachments side by side: never up in front of the
-- chase camera); sparkle items a sparkle emitter there too. On only while that car is on the ground
-- with the gas (or BOOST) down and moving (trailWant); rebuilt when the item changes; animated by
-- trailTick.
local function clearTrail(rec: Rec)
	local tr = rec.trail
	if tr then
		for _, i in tr.made do
			i:Destroy()
		end
	end
	rec.trail = nil
end

-- The Admin Blue trail's sparkle (a trail row's `sparkle`, CosmeticTiers.Sparkle; 2026-11-07): TWINKLES, small stars shed on the road
-- along and behind the ribbons (VelocityInheritance 0: they stay where they are born while the car drives on), blinking a few times as
-- they fade and rising a little; GLINTS, a few brighter stars that flash and are gone. Additive, LightInfluence 0, Roblox's own
-- sparkle texture; their Rates come from trailTick (0 = none: far, Low graphics, off the gas).
local TWINKLE_BLINK = NumberSequence.new({
	kp(0, 1), kp(0.06, 0), kp(0.2, 0.72), kp(0.32, 0.04), kp(0.46, 0.78), kp(0.58, 0.1), kp(0.74, 0.82), kp(0.86, 0.35), kp(1, 1),
})
local function twinkleEmitter(f: any, at: Attachment): ParticleEmitter
	local T = f.twinkle
	local e = Instance.new("ParticleEmitter")
	e.Name = "TrailTwinkles"
	e.Texture = CosmeticTiers.SPARKLE
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rgb(f.colors[1])), ColorSequenceKeypoint.new(0.35, rgb(f.colors[2])), ColorSequenceKeypoint.new(1, rgb(f.colors[3])),
	})
	e.LightEmission, e.LightInfluence, e.Brightness = 1, 0, T.brightness
	e.Size = NumberSequence.new({
		kp(0, 0), NumberSequenceKeypoint.new(0.08, T.size, T.spread), NumberSequenceKeypoint.new(0.6, T.size * 0.75, T.spread * 0.75), kp(1, 0),
	})
	e.Transparency = TWINKLE_BLINK
	e.Lifetime = NumberRange.new(T.life[1], T.life[2])
	e.Speed = NumberRange.new(0.3, 1.2)
	e.SpreadAngle = Vector2.new(80, 80)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, 0.6, 0)
	e.Drag = 1.5
	e.VelocityInheritance = 0 -- shed: left on the road behind the car
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Rate = 0
	e.Parent = at
	return e
end
local function glintEmitter(f: any, at: Attachment): ParticleEmitter
	local G = f.glint
	local e = Instance.new("ParticleEmitter")
	e.Name = "TrailGlints"
	e.Texture = CosmeticTiers.SPARKLE
	e.Color = ColorSequence.new(WHITE, rgb(f.colors[2]))
	e.LightEmission, e.LightInfluence, e.Brightness = 1, 0, G.brightness
	e.Size = NumberSequence.new({ kp(0, 0), NumberSequenceKeypoint.new(0.3, G.size, G.size * 0.25), kp(1, 0) })
	e.Transparency = NumberSequence.new({ kp(0, 0.1), kp(1, 0.5) })
	e.Lifetime = NumberRange.new(G.life[1], G.life[2])
	e.Speed = NumberRange.new(0, 0.3)
	e.VelocityInheritance = 0
	e.Rotation = NumberRange.new(0, 90)
	e.RotSpeed = NumberRange.new(-160, 160)
	e.ZOffset = 0.3 -- (drawn over the twinkles and the ribbon)
	e.Rate = 0
	e.Parent = at
	return e
end

local function setTrail(rec: Rec, item: any?)
	if not item or item.default then
		clearTrail(rec)
		return
	end
	local root = rootOf(rec.visual)
	if not root then
		return
	end
	if rec.trail and rec.trail.id == item.id then
		return
	end
	clearTrail(rec)
	local T = CosmeticTiers.Trail
	local st = CosmeticTiers.style(item)
	local tier = T[math.clamp(st.level, 1, 4)]
	local base = rgb(item.color)
	local fancy = CosmeticTiers.sparkleOf and CosmeticTiers.sparkleOf(item) or nil -- (a row's own sparkle: the Admin Blue trail)
	local tr = { id = item.id, style = st, tier = tier, base = base, glows = {}, cores = {}, sparks = {}, made = {}, on = true, wantAt = -math.huge,
		fancy = fancy, twinkles = {}, glints = {}, twRate = 0, glRate = 0 }
	local function att(name: string, pos: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Name = name
		a.Position = pos
		a.Parent = root
		table.insert(tr.made, a)
		return a
	end
	local function ribbon(name: string, a0: Attachment, a1: Attachment, props: { [string]: any }): Trail
		local t = Instance.new("Trail")
		t.Name = name
		t.Attachment0, t.Attachment1 = a0, a1
		t.MinLength = 0.1
		t.LightInfluence = 0
		t.FaceCamera = false
		for k, v in props do
			(t :: any)[k] = v
		end
		t.Parent = a0
		return t
	end
	local now = os.clock()
	local glowSeq = if st.flow then CosmeticTiers.flowSequence(st.flow, base, now, 0.25) else CosmeticTiers.hotSequence(base, 0.35)
	local coreSeq = if st.flow then CosmeticTiers.flowSequence(st.flow, base, now, 0.6) else CosmeticTiers.hotSequence(base, 0.6)
	local KT = kitOf(rec.visual).trail -- (the car's own body's)
	for _, side in { -1, 1 } do
		local x = side * KT.X
		-- (the glow a little lower than the core, so the two never fight over which draws on top)
		local glow = ribbon("CosmeticTrailGlow", att("TrailGlowA", Vector3.new(x - tier.glow / 2, KT.GlowY, KT.Z)), att("TrailGlowB", Vector3.new(x + tier.glow / 2, KT.GlowY, KT.Z)), {
			Lifetime = tier.life, LightEmission = 1, Brightness = 1.4, Color = glowSeq,
			Transparency = NumberSequence.new({ kp(0, tier.glowT), kp(0.5, tier.glowT + (1 - tier.glowT) * 0.45), kp(1, 1) }),
			WidthScale = NumberSequence.new({ kp(0, 1), kp(1, 0.4) }),
		})
		local core = ribbon("CosmeticTrail", att("TrailA", Vector3.new(x - tier.core / 2, KT.CoreY, KT.Z)), att("TrailB", Vector3.new(x + tier.core / 2, KT.CoreY, KT.Z)), {
			Lifetime = tier.life * 0.85, LightEmission = 0.35, Brightness = 1.5, Color = coreSeq,
			Transparency = NumberSequence.new({ kp(0, 0.02), kp(0.7, 0.45), kp(1, 1) }),
			WidthScale = NumberSequence.new({ kp(0, 1), kp(1, 0.3) }),
		})
		table.insert(tr.glows, glow)
		table.insert(tr.cores, core)
		if fancy then
			local a = att("TrailTwinkle", Vector3.new(x, KT.CoreY + 0.12, KT.Z))
			table.insert(tr.twinkles, twinkleEmitter(fancy, a))
			table.insert(tr.glints, glintEmitter(fancy, a))
		elseif st.sparkle then
			local e = Instance.new("ParticleEmitter")
			e.Name = "TrailSparkles"
			e.Texture = CosmeticTiers.SPARKLE
			e.Lifetime = NumberRange.new(0.4, 0.7)
			e.Speed = NumberRange.new(0.5, 2)
			e.SpreadAngle = Vector2.new(70, 70)
			e.EmissionDirection = Enum.NormalId.Top
			e.Acceleration = Vector3.new(0, 1, 0)
			e.Size = NumberSequence.new({ kp(0, 0), kp(0.25, 0.4), kp(1, 0) })
			e.Transparency = NumberSequence.new({ kp(0, 0), kp(1, 0.4) })
			e.LightEmission, e.LightInfluence, e.Brightness = 1, 0, 2
			e.Color = ColorSequence.new(base:Lerp(WHITE, 0.35))
			e.VelocityInheritance = 0 -- left on the road behind the car
			e.Rotation = NumberRange.new(0, 360)
			e.RotSpeed = NumberRange.new(-120, 120)
			e.Rate = 0
			e.Parent = att("TrailSpark", Vector3.new(x, KT.CoreY + 0.15, KT.Z))
			table.insert(tr.sparks, e)
		end
	end
	rec.trail = tr
end

-- Should this car's trail be on: on the ground with the gas (or BOOST) down and moving. My own car
-- from DriveController; another player's from its replicated EngineLoad / BoostActive and a ray
-- under it (every TRAIL.Ray s). Showroom / lobby / preview cars (no car): always.
local trailParams = RaycastParams.new()
trailParams.FilterType = Enum.RaycastFilterType.Exclude
trailParams.RespectCanCollide = true
local Drive: any = nil -- DriveController (lazy)
local function trailWant(rec: Rec, t: number): boolean
	local car = rec.car
	if not car then
		return true
	end
	local ch = car.PrimaryPart
	if not ch or ch.AssemblyLinearVelocity.Magnitude < CosmeticTiers.Trail.MinSpeed then
		return false
	end
	if car:GetAttribute("Owner") == Players.LocalPlayer.UserId then
		if Drive == nil then
			local ok, mod = pcall(function()
				return require(script.Parent:WaitForChild("DriveController") :: ModuleScript)
			end)
			Drive = if ok then mod else false
		end
		if Drive then
			local ok, s = pcall(Drive.state)
			if ok and s and s.inCar then
				-- (the pedal, not the throttle: that dips to 0 in every gear shift and blinked it off)
				return s.grounded == true and ((s.pedal or s.throttle or 0) > 0.05 or s.boostActive == true)
			end
		end
	end
	if car:GetAttribute("EngineLoad") ~= 1 and car:GetAttribute("BoostActive") ~= true then
		return false
	end
	if t >= (rec.gNext or 0) then
		rec.gNext = t + TRAIL.Ray
		local root = rec.root or rootOf(rec.visual)
		rec.root = root
		if root then
			local cars = workspace:FindFirstChild("Cars")
			trailParams.FilterDescendantsInstances = { cars or car, workspace.CurrentCamera }
			local up = root.CFrame.UpVector
			rec.gOn = workspace:Raycast(root.Position + up, up * -(TRAIL.Ground + 1), trailParams) ~= nil
		end
	end
	return rec.gOn == true
end

-- One write of a trail: on / off (trailWant, kept on OffDelay s after it stops wanting), flowing
-- colours, the core's shimmer and pulses, the sparkle rate. k = particle share (0 when far).
local function trailTick(rec: Rec, tr: any, t: number, k: number, lite: boolean)
	local st, tier = tr.style, tr.tier
	if trailWant(rec, t) then
		tr.wantAt = t
	end
	local on = t - tr.wantAt <= CosmeticTiers.Trail.OffDelay
	if on ~= tr.on then
		tr.on = on
		for _, g in tr.glows do
			g.Enabled = on
		end
		for _, c in tr.cores do
			c.Enabled = on
		end
	end
	if st.flow then
		local gs = CosmeticTiers.flowSequence(st.flow, tr.base, t, 0.25)
		local cs = CosmeticTiers.flowSequence(st.flow, tr.base, t, 0.6)
		for _, g in tr.glows do
			g.Color = gs
		end
		for _, c in tr.cores do
			c.Color = cs
		end
		local sc = ColorSequence.new(CosmeticTiers.colorAt(st.flow, tr.base, t):Lerp(WHITE, 0.35))
		for _, e in tr.sparks do
			e.Color = sc
		end
	end
	if tier.shimmer then
		local b = 1.5 * (1 + tier.shimmer * math.sin(t * 9))
		for _, c in tr.cores do
			c.Brightness = b
		end
	end
	if tier.band then
		local seq = CosmeticTiers.bandSequence((t * tier.band) % 1)
		for _, c in tr.cores do
			c.Transparency = seq
		end
	end
	if tr.fancy then
		-- the Admin Blue trail: twinkles by the car's speed (a standing garage / lobby car: `display`), a few glints
		local tw, gl = 0, 0
		if on and not lite and k > 0 then
			local ch = rec.car and rec.car.PrimaryPart
			tw = CosmeticTiers.twinkleRate(tr.fancy, if ch then ch.AssemblyLinearVelocity.Magnitude else nil, k)
			gl = tr.fancy.glint.rate * k
		end
		if tw ~= tr.twRate then
			tr.twRate = tw
			for _, e in tr.twinkles do
				e.Rate = tw
			end
		end
		if gl ~= tr.glRate then
			tr.glRate = gl
			for _, e in tr.glints do
				e.Rate = gl
			end
		end
	end
	if #tr.sparks > 0 then
		local rate = if lite or not on then 0 else (tier.sparkle or CosmeticTiers.Trail.exclusiveSparkle) * k
		for _, e in tr.sparks do
			e.Rate = rate
		end
	end
end

-- A paint's own stars (Shared/PaintStars; 2026-11-07, user: "make the stars like a vfx on top not in the decal itself": Career Gold's
-- twinkles and glints on the body), made when the paint changes; emitted from the frame loop (a car in view, near, not on Low graphics).
local function setStars(rec: Rec, item: any?)
	local look = PaintStars.of(item)
	local key = if look then (item :: any).id else nil
	if rec.stars and rec.stars.key == key then
		return
	end
	if rec.stars then
		PaintStars.clear(rec.stars)
		rec.stars = nil
	end
	if look then
		rec.stars = PaintStars.attach(rec.visual, look, key)
	end
end

-- Studio checks: the trail built on a visual (nil = none), and with t one write of it (k = the particle share, lite = Low graphics).
function CosmeticFxController.debugTrail(visual: Model, t: number?, k: number?, lite: boolean?): any
	local rec = recs[visual]
	local tr = rec and rec.trail
	if rec and tr and t then
		trailTick(rec, tr, t, k or 1, lite == true)
	end
	return tr
end

-- Applies every slot this controller owns to a visual model.
function CosmeticFxController.applyTo(visual: Model?, attrs: { [string]: any })
	if not visual or not visual.Parent then
		return
	end
	local rec = recs[visual]
	if not rec then
		rec = { visual = visual, parts = nil, sig = "" }
		recs[visual] = rec
		visual.Destroying:Connect(function()
			recs[visual] = nil
		end)
	end
	if not rec.parts then
		rec.parts = collect(visual)
	end
	local parts = rec.parts :: { [string]: { BasePart } }
	local rims = Config.findCosmetic("Rims", attrs.Rims)
	if rims and not rims.default then
		local c = rgb(rims.color)
		paint(parts.RimFace, c, rims.material, rims.reflectance)
		if rims.glow then
			-- lit spokes: the part keeps the glow colour (that is also what a ViewportFrame preview
			-- shows, where SurfaceGuis don't draw), the outward face is self-lit
			local sc = if rims.spoke then rgb(rims.spoke) else c
			paint(parts.RimSpoke, sc, "SmoothPlastic", 0)
			if rims.ring then
				-- lit lip ring (glow colour for previews too) showing round the shrunk face, smoked
				-- hub with its own lit ring
				setFaceInset(parts.RimFace, RIM_GLOW.Ring.FaceInset)
				paint(parts.RimLip, sc, "SmoothPlastic", 0)
				paint(parts.RimHub, if rims.hub then rgb(rims.hub) else c, rims.material, rims.reflectance)
			else
				setFaceInset(parts.RimFace, 0)
				paint(parts.RimLip, c, rims.material, rims.reflectance)
				paint(parts.RimHub, sc, "SmoothPlastic", 0)
			end
			setRimGlow(rec, parts, sc, rims.anim, rims.ring == true)
		else
			clearRimGlow(rec)
			setFaceInset(parts.RimFace, 0)
			paint(parts.RimLip, c, rims.material, rims.reflectance)
			local spoke = if rims.spoke then rgb(rims.spoke) else c:Lerp(Color3.new(0, 0, 0), 0.55)
			paint(parts.RimSpoke, spoke, rims.material, 0)
			paint(parts.RimHub, spoke, rims.material, 0)
		end
	else
		clearRimGlow(rec)
		restore(parts.RimFace)
		restore(parts.RimLip)
		restore(parts.RimSpoke)
		restore(parts.RimHub)
	end
	local tint = Config.findCosmetic("Tint", attrs.Tint)
	if tint and not tint.default then
		for _, p in parts.Glass do
			remember(p)
			p.Color = rgb(tint.color)
			p.Reflectance = tint.reflectance or (originals[p] :: any).Reflectance
		end
	else
		restore(parts.Glass)
	end
	-- The retracting rear wing (Visuals, with any wing item): its blade and endplates are carbon
	-- by default, Track wears the body paint, Sport / Carbon / Gold their own finish (Visuals
	-- colours the endplates' accent line by WingFinish).
	local wing = Config.findCosmetic("Wing", attrs.WingFinish)
	if wing and wing.shape and wing.id ~= "Track" then
		paint(parts.WingPaint, rgb(wing.color), wing.material or "SmoothPlastic", wing.reflectance or 0)
	elseif wing and wing.id == "Track" then
		local p = Config.findCosmetic("Paint", attrs.Paint) or Config.defaultItem("Paint")
		-- (the Roadster V2's wing is the deck's rear: the body's own 0.18, as in the car model local copy)
		paint(parts.WingPaint, rgb(p.color), "SmoothPlastic", if visual:GetAttribute("Body") == "V2" then 0.18 else 0.12)
	else
		restore(parts.WingPaint)
	end
	setGlow(rec, Config.findCosmetic("Underglow", attrs.Underglow))
	setTrail(rec, Config.findCosmetic("Trail", attrs.Trail))
	setStars(rec, Config.findCosmetic("Paint", attrs.Paint))
end

local function attrsOf(car: Model): { [string]: any }
	local a = {}
	for _, k in SLOTS do
		a[k] = car:GetAttribute(k)
	end
	return a
end

local function sigOf(a: { [string]: any }): string
	local s = ""
	for _, k in SLOTS do
		s ..= tostring(a[k]) .. "|"
	end
	return s
end

local function visualOf(car: Model): Model?
	if not CarVisual then
		local ok, mod = pcall(function()
			return require(script.Parent:WaitForChild("CarVisualController") :: ModuleScript)
		end)
		CarVisual = if ok then mod else false
	end
	if CarVisual and CarVisual.visualOf then
		local ok, v = pcall(CarVisual.visualOf, car)
		if ok and v then
			return v
		end
	end
	local v = car:FindFirstChild("Visual")
	return if v and v:IsA("Model") then v else nil
end

local watched: { [Model]: boolean } = {}
local function sweep()
	local cars = workspace:FindFirstChild("Cars")
	if not cars then
		return
	end
	for _, car in cars:GetChildren() do
		if car:IsA("Model") and car:GetAttribute("Owner") and car:GetAttribute("Police") ~= true then
			local visual = visualOf(car)
			if visual then
				local a = attrsOf(car)
				local sig = sigOf(a)
				local rec = recs[visual]
				if not rec or rec.sig ~= sig then
					CosmeticFxController.applyTo(visual, a)
					local r = recs[visual]
					if r then
						r.sig, r.car = sig, car
					end
				end
				if not watched[car] then
					watched[car] = true
					car.AttributeChanged:Connect(function(name)
						if table.find(SLOTS, name) then
							-- after CarVisualController re-applied the paint (deferred)
							task.defer(function()
								local v = visualOf(car)
								if v then
									local a2 = attrsOf(car)
									CosmeticFxController.applyTo(v, a2)
									local r2 = recs[v]
									if r2 then
										r2.sig = sigOf(a2)
									end
								end
							end)
						end
					end)
					car.Destroying:Connect(function()
						watched[car] = nil
					end)
				end
			end
		end
	end
end

function CosmeticFxController:Start()
	local A = CosmeticTiers.Anim
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil
		local k = CosmeticTiers.particleK(PHONE, Players.LocalPlayer:GetAttribute("SettingParticles"))
		local lite = CosmeticTiers.lite(k)
		for _, rec in recs do
			local g = rec.glow
			if g then
				poolStep(rec, g, t, dt, camPos, lite)
			end
			-- tiered glow / trail animation (CosmeticTiers.Anim): 30 Hz near, 12 Hz to Range, none
			-- beyond it or for copies outside the workspace (shop templates)
			local tr = rec.trail
			if ((g and g.animated) or tr or rec.stars) and t >= (rec.fxNext or 0) then
				local root = rec.root or rootOf(rec.visual)
				rec.root = root
				local dist = math.huge
				if root and camPos and root:IsDescendantOf(workspace) then
					dist = (root.Position - camPos).Magnitude
				end
				if dist <= A.Range then
					rec.fxNext = t + (if dist <= A.NearDist then A.Near else A.Mid)
					local pk = if dist <= A.ParticleDist then k else 0
					if g and g.animated then
						glowTick(g, t)
					end
					if tr then
						trailTick(rec, tr, t, pk, lite)
					end
					if rec.stars then
						-- a paint's own stars: only on a car in view (its root on screen), never on Low graphics or the car the camera is in
						local sk = 0
						if pk > 0 and not lite and root and cam then
							local _, onScreen = cam:WorldToViewportPoint(root.Position)
							if onScreen and not Visuals.cameraInside(rec.visual) then
								sk = pk
							end
						end
						PaintStars.step(rec.stars, t, sk)
					end
				else
					rec.fxNext = t + 0.5
					if tr then
						for _, e in tr.sparks do
							e.Rate = 0
						end
						if tr.fancy and (tr.twRate ~= 0 or tr.glRate ~= 0) then
							tr.twRate, tr.glRate = 0, 0
							for _, e in tr.twinkles do
								e.Rate = 0
							end
							for _, e in tr.glints do
								e.Rate = 0
							end
						end
					end
				end
			end
			-- palette rims (Aurora): the lit spokes and rings follow the same sweep as the underglow,
			-- at RIM_GLOW.Rate, only for cars in the world near the camera (SurfaceGuis don't draw
			-- in ViewportFrame previews, so those keep their parts' colours)
			if rec.rimAnim and t >= (rec.rimNext or 0) then
				rec.rimNext = t + RIM_GLOW.Rate
				local root = rec.root
				local cam = workspace.CurrentCamera
				local near = root ~= nil and cam ~= nil and root:IsDescendantOf(workspace)
					and (root.Position - cam.CFrame.Position).Magnitude <= RIM_GLOW.Range
				local c: Color3? = nil
				if near then
					c = Config.animColor(rec.rimAnim, t)
				end
				if c then
					for _, fill in rec.rimFills or {} do
						fill.BackgroundColor3 = c
					end
					for _, s in rec.rimStrokes or {} do
						s.Color = c
					end
				end
			end
		end
	end)
	while true do
		local ok, err = pcall(sweep)
		if not ok then
			warn("[CosmeticFxController]", err)
		end
		task.wait(0.5)
	end
end

local _ = Players
return CosmeticFxController
