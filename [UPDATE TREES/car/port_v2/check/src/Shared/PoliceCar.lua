--!strict
-- PoliceCar: the AI police car visual (2026-10-21, user: "didnt need to make a model just use
-- "9462704594" for poliece just make sure scripts arent harmful"). Clones
-- ReplicatedStorage.RoadsterAssets.PoliceCar (built by build/tools/police_model.lua from the
-- vetted, script-free ServerStorage.PoliceModel_Vetted.T488: anchored invisible ChassisRoot on
-- the ground centre facing -Z, every other part welded to it, no Neon, two PointLights) and
-- drives it from our code, client side:
--   * wheels roll with the real speed (angle += distance / radius, backwards when reversing)
--     and the front pair steers (Weld "Wheel" per hub, attributes Corner, Radius)
--   * lightbar: lens parts (attribute Lens = Red / Blue / Amber / White, BaseColor) flash in
--     an 8-step pattern while chasing, dark otherwise; the two PointLights alternate red/blue
--   * siren: one looped Sound (Config.Sounds.Siren) while chasing, near the camera only
--   * jets: four down-firing vapour columns under the sills for flying cops (no Neon)
-- API: PoliceCar.create(parent?) -> Model?        (nil until the asset exists)
--      PoliceCar.place(model, cf)                  ground-level CFrame
--      PoliceCar.placeSound(model, cf)             only the siren (body out of view, not moved)
--      PoliceCar.animate(model, dt, info)          info = { speed (studs/s, + forward),
--          steer (-1..1), chasing (bool), time (s), near (bool: within sound/light range),
--          height (studs above the ground, for the jets), hidden (bool: out of view, so only
--          the siren and the wheel / lightbar clocks run), boost (number: the BOOST smoke's
--          particle scale, 0 / nil = off) }
--   * BOOST smoke (2026-10-27, user: "make cops have it too"): the Roadster's thin straight boost
--     stream and smoke trail out of the two exhaust tips, while PoliceController says the cop
--     floors it (info.boost); ~8 live particles per outlet on a PC
-- Perf (2026-10-24): the body is ~240 parts welded to the root, so every wheel weld write moves
-- work through the whole assembly: a wheel is only written when its pose changed (a stopped cop
-- writes nothing), and the siren rides its own unwelded SirenEmitter part so the sound can follow
-- a cop whose body PoliceController isn't moving. 2026-10-25: place / placeSound skip a CFrame
-- that is exactly where the part already is (a held, parked or fading cop isn't rewritten every
-- frame), and the flying jets' columns are written only when the height changes. Only this
-- module moves a PoliceCar (Cinematic and PoliceController both go through place).
--      PoliceCar.setFlight(model, on)
--      PoliceCar.dims() -> Vector3                 (width, height, length) of the body box
-- Perf (2026-10-28, INSANE packs of 16+ cops; old code, 16 cops within 121 studs of a parked car:
-- the dev PC client 19.3 ms a frame vs 10.2 with the bodies taken out of the world). Measured: in
-- play a moving full body costs ~180 us a frame to place and ~130 us for its 4 wheel weld C0 writes,
-- a lightbar step (70 lenses) ~150 us, creating a body ~18 ms (clone ~5, into the world ~11); the
-- 16 bodies' shadow casters drew 12.5M extra shadow triangles a frame (scene +0.9M).
-- Each kind of body is prepared once from the asset and cloned from there:
--   * "full": the asset without the source model's 20 empty invisible light housings (216 parts);
--     its wheels are their own little assemblies (anchored hub + meshes: no weld writes through the
--     body), shadows from the paint and the shell pieces of SHADOW_SHELL_SIZE+ only;
--   * "lod" (opts.lod; PoliceController's cops past the nearest few): the paint, the shell pieces of
--     LOD_MIN_SIZE+, the tail lights, the lightbar housing with ONE red and ONE blue lens box over
--     its red / blue LEDs, the wheels (welded, never rolled) and the livery; no interior, plates,
--     PointLights or small trim (~70 parts); shadows from the paint only;
--   * both: SurfaceGuis draw within PLATE_DISTANCE (plates) / LIVERY_DISTANCE (livery) only.
-- The lightbar writes only the lens kinds whose on / off changed (same look).
--      PoliceCar.create(parent?, opts?)            opts = { lod = bool, siren = bool (default true) }
--      PoliceCar.setShown(model, on)               pools: hide in place (~0.1 ms; a reparent into the
--          world costs ~11 ms) / show again as a fresh body (lights dark, jets / BOOST off)
--      PoliceCar.newSiren(parent?) -> BasePart     a siren of its own (Sound child "Siren"), so a
--          cop keeps one siren while its body changes
--      PoliceCar.available() -> boolean            the asset is there

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent:WaitForChild("Config"))
-- the boost stream's vapour (the Roadster's BoostVapor numbers: ExhaustFxController buildBoost)
local VP = require(script.Parent:WaitForChild("CarFeelConfig")).Fly.Vapor

local PoliceCar = {}

-- weld: the root -> hub weld whose C0 rolls / steers it (the light body); hub: a full body's wheel
-- is its own little assembly instead (the anchored hub, its meshes welded to it), written directly
type Wheel = { weld: Weld?, hub: BasePart?, base: CFrame, c1i: CFrame, front: boolean, radius: number, last: CFrame? }
type Jet = { glow: BasePart, beams: { Beam }, ground: Attachment, puffs: ParticleEmitter }
type Boost = { at: Attachment, stream: ParticleEmitter, trail: ParticleEmitter }
type State = {
	root: BasePart,
	lod: boolean, -- the light body: wheels never rolled
	wheels: { Wheel },
	spin: number,
	steer: number,
	lens: { [string]: { BasePart } },
	lit: { [BasePart]: Color3 }, -- a lens's colour when on
	lensOn: { [string]: boolean }, -- each lens kind's on / off last written
	red: PointLight?,
	blue: PointLight?,
	phase: number,
	siren: Sound?, -- nil: no siren of its own (PoliceController's bodies; newSiren)
	emitter: BasePart?,
	parts: { Instance }, -- every part / decal (setShown)
	guis: { SurfaceGui },
	shown: boolean,
	jets: { Jet },
	flying: boolean,
	boosts: { Boost },
	boostK: number, -- the BOOST smoke scale last written (0 = off)
	placed: CFrame?, -- where place() last put the root
	sounded: CFrame?, -- where the siren emitter was last put
	jetH: number?, -- the height the jet columns were last sized for (nil = never)
}

local states: { [Model]: State } = {}
local DARK = Color3.fromRGB(32, 30, 34)
local WHITE = Color3.new(1, 1, 1)
local VAPOR = Color3.fromRGB(232, 236, 240)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local MAX_STEER = math.rad(28)

local function template(): Model?
	local folder = ReplicatedStorage:FindFirstChild("RoadsterAssets")
	local t = folder and folder:FindFirstChild("PoliceCar")
	return if t and t:IsA("Model") then t else nil
end

local dimsOf: Vector3? = nil -- the template's box, read once (PoliceController asks every frame)

function PoliceCar.dims(): Vector3
	if dimsOf then
		return dimsOf
	end
	local t = template()
	if t then
		dimsOf = Vector3.new(t:GetAttribute("Width") or 7.3, t:GetAttribute("Height") or 5.3, t:GetAttribute("Length") or 15.5)
		return dimsOf :: Vector3
	end
	return Vector3.new(7.3, 5.3, 15.5)
end

function PoliceCar.available(): boolean
	return template() ~= nil
end

local PLATE_DISTANCE = 90 -- studs: the plates' characters (SurfaceGuis) are drawn this close only
local LIVERY_DISTANCE = 400 -- the POLICE / EMBER BAY livery
local LOD_MIN_SIZE = 1 -- studs: the light body leaves off shell pieces with every side under this
local SHADOW_SHELL_SIZE = 3 -- the full body's shell pieces cast shadows from this size up
local preparedOf: { [string]: Model } = {}

-- Shadows from the paint (and the shell pieces of SHADOW_SHELL_SIZE+ when shell) only: the
-- interior, wheels and small trim were most of a body's shadow triangles and add nothing to its
-- shadow's shape.
local function trimShadows(m: Model, shell: boolean)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow then
			local s = d.Size
			d.CastShadow = d:FindFirstAncestor("Paint") ~= nil
				or (shell and d:FindFirstAncestor("CarShell") ~= nil and math.max(s.X, s.Y, s.Z) >= SHADOW_SHELL_SIZE)
		end
	end
end

-- The asset without the source model's empty helpers: invisible parts nothing hangs on (no weld
-- to a part other than the root, no gui / light / attachment), e.g. its stripped light housings.
-- Every SurfaceGui gets a MaxDistance.
local function trimHelpers(m: Model)
	local root = m.PrimaryPart
	local held: { [Instance]: boolean } = {}
	for _, j in m:GetDescendants() do
		if j:IsA("JointInstance") then
			local a, b = (j :: any).Part0, (j :: any).Part1
			if a and b and a ~= root and b ~= root then
				held[a], held[b] = true, true -- (a wheel hub and its meshes)
			end
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d ~= root and d.Transparency >= 1 and not held[d] then
			local empty = true
			for _, c in d:GetDescendants() do
				if not c:IsA("JointInstance") or ((c :: any).Part0 ~= d and (c :: any).Part1 ~= d) then
					empty = false
					break
				end
			end
			if empty then
				d:Destroy()
			end
		end
	end
	for _, g in m:GetDescendants() do
		if g:IsA("SurfaceGui") then
			local livery = g.Parent ~= nil and string.sub(g.Parent.Name, 1, 6) == "Livery"
			g.MaxDistance = if livery then LIVERY_DISTANCE else PLATE_DISTANCE
		end
	end
end

-- The light body (see the header): from the trimmed full body.
local function lodOf(full: Model): Model
	local m = full:Clone()
	local root = m.PrimaryPart :: BasePart
	local rootCf = root.CFrame
	-- the roof bar = the topmost lenses: its red LEDs -> one box, its blue ones -> another
	local top = -math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Lens") ~= nil then
			top = math.max(top, rootCf:PointToObjectSpace(d.Position).Y)
		end
	end
	local boxes: { [string]: { lo: Vector3, hi: Vector3, color: Color3 } } = {}
	for _, d in m:GetDescendants() do
		local kind = if d:IsA("BasePart") then d:GetAttribute("Lens") else nil
		if (kind == "Red" or kind == "Blue") and rootCf:PointToObjectSpace((d :: BasePart).Position).Y > top - 0.5 then
			local p = d :: BasePart
			local cf, h = rootCf:ToObjectSpace(p.CFrame), p.Size / 2
			local b = boxes[kind]
			if not b then
				b = { lo = Vector3.one * math.huge, hi = -Vector3.one * math.huge, color = (p:GetAttribute("BaseColor") :: Color3?) or p.Color }
				boxes[kind] = b
			end
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local c = cf * Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)
						b.lo, b.hi = b.lo:Min(c), b.hi:Max(c)
					end
				end
			end
		end
	end
	-- what stays: the root, wheels, livery panels, paint, tail lights, and every other visible
	-- piece of the body (not the interior, not a lens) with a side of LOD_MIN_SIZE+
	local keep: { [Instance]: boolean } = { [root] = true }
	local function keepAll(inst: Instance?)
		if inst then
			keep[inst] = true
			for _, d in inst:GetDescendants() do
				keep[d] = true
			end
		end
	end
	keepAll(m:FindFirstChild("Wheels"))
	for _, name in { "LiveryRight", "LiveryLeft", "LiveryRear" } do
		keepAll(m:FindFirstChild(name))
	end
	local body = m:FindFirstChild("Body")
	if body then
		keepAll(body:FindFirstChild("Paint"))
		keepAll(body:FindFirstChild("Brakes"))
		for _, d in body:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 and d:GetAttribute("Lens") == nil then
				local inside = false
				local a = d.Parent
				while a and a ~= body do
					if string.find(a.Name, "Interior") then
						inside = true
						break
					end
					a = a.Parent
				end
				local s = d.Size
				if not inside and math.max(s.X, s.Y, s.Z) >= LOD_MIN_SIZE then
					keep[d] = true
				end
			end
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and not keep[d] then
			d:Destroy() -- (its welds, lights and guis go with it)
		end
	end
	trimShadows(m, false)
	for kind, b in boxes do
		local centre = (b.lo + b.hi) / 2
		local p = Instance.new("Part")
		p.Name = "Lens" .. kind
		p.Size = b.hi - b.lo -- (inside the lightbar's see-through cover, like the LEDs)
		p.CFrame = rootCf * CFrame.new(centre)
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless, p.Anchored = false, false, false, false, true, false
		p:SetAttribute("Lens", kind)
		p:SetAttribute("BaseColor", b.color)
		local w = Instance.new("Weld")
		w.Part0, w.Part1 = root, p
		w.C0 = rootCf:ToObjectSpace(p.CFrame)
		w.Parent = p
		p.Parent = m
	end
	return m
end

-- The prepared copy a body of this kind ("full" | "lod") is cloned from (built once, at the origin).
local function prepared(kind: string): Model?
	local p = preparedOf[kind]
	if p then
		return p
	end
	local t = template()
	if not t then
		return nil
	end
	local full = preparedOf.full
	if not full then
		full = t:Clone()
		full:PivotTo(CFrame.identity)
		trimHelpers(full)
		trimShadows(full, true)
		preparedOf.full = full
	end
	if kind == "lod" then
		p = lodOf(full)
		preparedOf.lod = p
		return p
	end
	return full
end

local function kp(t: number, v: number): NumberSequenceKeypoint
	return NumberSequenceKeypoint.new(t, v)
end

-- Four down-firing vapour jets at the given root-space spots.
local function buildJets(model: Model, root: BasePart, spots: { Vector3 }): { Jet }
	local list = {}
	for i, at in spots do
		local glow = Instance.new("Part")
		glow.Name = "JetGlow" .. i
		glow.Shape = Enum.PartType.Cylinder
		glow.Size = Vector3.new(0.05, 0.42, 0.42)
		glow.Material = Enum.Material.SmoothPlastic
		glow.Color = Color3.fromRGB(200, 238, 255)
		glow.Transparency = 1
		glow.CanCollide, glow.CanQuery, glow.CanTouch, glow.CastShadow, glow.Massless, glow.Anchored = false, false, false, false, true, false
		glow.TopSurface, glow.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		glow.CFrame = root.CFrame * CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
		local w = Instance.new("Weld")
		w.Part0, w.Part1 = root, glow
		w.C0 = root.CFrame:ToObjectSpace(glow.CFrame)
		w.Parent = glow
		glow.Parent = model
		local top = Instance.new("Attachment")
		top.Name = "JetTop"
		top.Parent = glow
		local ground = Instance.new("Attachment")
		ground.Name = "JetGround"
		ground.Parent = glow
		local beams = {}
		for k, spec in { { 0.9, 0.12 }, { 0.6, 0.28 } } do
			local b = Instance.new("Beam")
			b.Name = "Vapor" .. k
			b.Attachment0, b.Attachment1 = top, ground
			b.Texture = SMOKE
			b.TextureMode = Enum.TextureMode.Wrap
			b.TextureLength, b.TextureSpeed = 2.4, 1.2 + k * 0.4
			b.FaceCamera = true
			b.LightEmission, b.LightInfluence = 0.12, 0.85
			b.Width0, b.Width1 = spec[1], 1.2
			b.Color = ColorSequence.new(VAPOR)
			b.Transparency = NumberSequence.new({ kp(0, spec[2]), kp(0.4, 0.3 + spec[2]), kp(0.85, 0.55), kp(1, 0.92) })
			b.Segments = 1
			b.Enabled = false
			b.Parent = glow
			table.insert(beams, b)
		end
		local puffs = Instance.new("ParticleEmitter")
		puffs.Texture = SMOKE
		puffs.EmissionDirection = Enum.NormalId.Left -- the cylinder's -X faces down
		puffs.LockedToPart = true
		puffs.Color = ColorSequence.new(VAPOR)
		puffs.LightInfluence = 0.85
		puffs.Size = NumberSequence.new({ kp(0, 0.7), kp(1, 2.6) })
		puffs.Transparency = NumberSequence.new({ kp(0, 0.3), kp(1, 1) })
		puffs.Lifetime = NumberRange.new(0.4, 0.75)
		puffs.Speed = NumberRange.new(9, 13)
		puffs.Rate = 22
		puffs.Enabled = false
		puffs.Parent = glow
		table.insert(list, { glow = glow, beams = beams, ground = ground, puffs = puffs })
	end
	return list
end

-- BOOST smoke: the two exhaust tips under the rear bumper (root space; the root faces -Z, so the
-- rear is +Z). Per tip the Roadster's boost look without its afterburner: a thin straight vapour
-- stream riding with the car (LockedToPart, ~5 studs) and a narrow trail of smoke left along the
-- path. Rates stay 0 until animate's info.boost.
local BOOST_SPOTS = { Vector3.new(-1.5, 0.95, 7.55), Vector3.new(1.5, 0.95, 7.55) }
local BOOST_TRAIL_RATE = 6 -- puffs a second per tip (the Roadster's on the road)
local function buildBoost(root: BasePart): { Boost }
	local list = {}
	for i, spot in BOOST_SPOTS do
		local at = Instance.new("Attachment")
		at.Name = "BoostSmoke" .. i
		at.Position = spot
		at.Parent = root
		local stream = Instance.new("ParticleEmitter")
		stream.Name = "BoostVapor"
		stream.Texture = SMOKE
		stream.EmissionDirection = Enum.NormalId.Back
		stream.Orientation = Enum.ParticleOrientation.VelocityParallel
		stream.LockedToPart = true
		stream.VelocityInheritance = 0
		stream.Squash = NumberSequence.new({ kp(0, -1.9), kp(0.5, -1.6), kp(1, -1.2) })
		stream.Size = NumberSequence.new({ kp(0, 0.4), kp(0.35, 0.55), kp(1, 0.8) })
		stream.Transparency = NumberSequence.new({ kp(0, 0.12), kp(0.5, 0.4), kp(1, 1) })
		stream.Color = ColorSequence.new(VP.Hot, VP.Cool)
		stream.LightEmission, stream.LightInfluence = 0.85, 0.35
		stream.Lifetime = NumberRange.new(VP.Life * 0.12, VP.Life * 0.15)
		stream.Speed = NumberRange.new(VP.Speed * 0.92, VP.Speed * 1.08)
		stream.Drag = VP.Drag
		stream.SpreadAngle = Vector2.new(0.8, 0.8)
		stream.Rotation = NumberRange.new(0, 0)
		stream.Rate = 0
		stream.Parent = at
		local trail = Instance.new("ParticleEmitter")
		trail.Name = "BoostTrail"
		trail.Texture = SMOKE
		trail.EmissionDirection = Enum.NormalId.Back
		trail.Lifetime = NumberRange.new(0.6, 0.9)
		trail.Speed = NumberRange.new(16, 24)
		trail.SpreadAngle = Vector2.new(2.5, 2.5)
		trail.Size = NumberSequence.new({ kp(0, 0.4), kp(0.5, 1.2), kp(1, 2.4) })
		trail.Transparency = NumberSequence.new({ kp(0, 0.35), kp(0.5, 0.65), kp(1, 1) })
		trail.Color = ColorSequence.new(Color3.fromRGB(205, 215, 232), Color3.fromRGB(168, 176, 192))
		trail.LightInfluence = 0.6
		trail.Drag = 1.6
		trail.Rotation = NumberRange.new(0, 360)
		trail.Rate = 0
		trail.Parent = at
		table.insert(list, { at = at, stream = stream, trail = trail })
	end
	return list
end

local function sirenSound(): Sound
	local siren = Instance.new("Sound")
	siren.Name = "Siren"
	siren.SoundId = Config.Sounds.Siren or ""
	siren.Looped = true
	-- positional and clearly audible over the engine (user: "cops also when chasing you need
	-- their sirens on")
	siren.Volume = 1.1
	siren.RollOffMode = Enum.RollOffMode.InverseTapered
	siren.RollOffMinDistance = 45
	siren.RollOffMaxDistance = 700
	local sfx = game:GetService("SoundService"):FindFirstChild("RoadsterSfx")
	if sfx and sfx:IsA("SoundGroup") then
		siren.SoundGroup = sfx
	end
	return siren
end

-- The siren's own small unwelded part (placeSound moves just this one part).
local function sirenEmitter(cf: CFrame): BasePart
	local emitter = Instance.new("Part")
	emitter.Name = "SirenEmitter"
	emitter.Size = Vector3.new(0.2, 0.2, 0.2)
	emitter.Transparency = 1
	emitter.Anchored = true
	emitter.CanCollide, emitter.CanQuery, emitter.CanTouch, emitter.CastShadow = false, false, false, false
	emitter.CFrame = cf
	return emitter
end

function PoliceCar.newSiren(parent: Instance?): BasePart
	local emitter = sirenEmitter(CFrame.identity)
	sirenSound().Parent = emitter
	emitter.Parent = parent
	return emitter
end

function PoliceCar.create(parent: Instance?, opts: any?): Model?
	local lod = type(opts) == "table" and opts.lod == true
	local withSiren = not (type(opts) == "table" and opts.siren == false)
	local src = prepared(if lod then "lod" else "full")
	if not src then
		return nil
	end
	local model = src:Clone()
	local root = model.PrimaryPart :: BasePart
	local st: State = {
		root = root,
		lod = lod,
		wheels = {},
		spin = 0,
		steer = 0,
		lens = { Red = {}, Blue = {}, Amber = {}, White = {} },
		lit = {},
		lensOn = { Red = false, Blue = false, Amber = false, White = false },
		red = nil,
		blue = nil,
		phase = -1,
		siren = nil,
		parts = {},
		guis = {},
		shown = true,
		jets = {},
		flying = false,
		boosts = {},
		boostK = 0,
	}
	local corners = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Weld") and d.Name == "Wheel" then
			local corner = tostring(d:GetAttribute("Corner") or "")
			local w: Wheel = {
				weld = d,
				hub = d.Part1,
				base = d.C0,
				c1i = d.C1:Inverse(),
				front = string.sub(corner, 1, 1) == "F",
				radius = math.max(0.3, (d:GetAttribute("Radius") :: number?) or 1.2),
			}
			table.insert(st.wheels, w)
			table.insert(corners, d.C0.Position)
		elseif d:IsA("BasePart") then
			table.insert(st.parts, d)
			local kind = d:GetAttribute("Lens")
			if type(kind) == "string" and st.lens[kind] then
				table.insert(st.lens[kind], d)
				st.lit[d] = ((d:GetAttribute("BaseColor") :: Color3?) or d.Color):Lerp(WHITE, 0.3)
			end
		elseif d:IsA("Decal") then
			table.insert(st.parts, d)
		elseif d:IsA("SurfaceGui") then
			table.insert(st.guis, d)
		elseif d:IsA("PointLight") then
			if d.Name == "RedLight" then
				st.red = d
			elseif d.Name == "BlueLight" then
				st.blue = d
			end
		end
	end
	-- a full body's wheels: each its own little assembly (the hub anchored, no weld to the root), so a
	-- rolling / steering wheel doesn't push a weld write through the whole body; the light body keeps
	-- its welds (its wheels never move)
	for _, w in st.wheels do
		local weld, hub = w.weld, w.hub
		if lod or not weld or not hub then
			w.hub = nil
		else
			hub.Anchored = true
			weld:Destroy()
			w.weld = nil
		end
	end
	-- jets inboard of the wheels, under the sills
	local spots = {}
	for _, p in corners do
		table.insert(spots, Vector3.new(p.X * 0.62, 0.35, p.Z * 0.8))
	end
	st.jets = buildJets(model, root, spots)
	for _, j in st.jets do
		table.insert(st.parts, j.glow)
	end
	st.boosts = buildBoost(root)
	if withSiren then
		local siren = sirenSound()
		local emitter = sirenEmitter(root.CFrame)
		emitter.Parent = model
		st.emitter = emitter
		siren.Parent = emitter
		st.siren = siren
	end
	states[model] = st
	model.Destroying:Connect(function()
		states[model] = nil
	end)
	-- lights start dark
	for kind, list in st.lens do
		for _, p in list do
			p.Color = DARK
		end
	end
	model.Parent = parent
	return model
end

-- The root is anchored and nothing else moves it, so a CFrame equal to the last one changes nothing.
-- A full body's wheels follow it at their last pose (animate writes a changed pose).
function PoliceCar.place(model: Model, cf: CFrame)
	local st = states[model]
	if st then
		if cf ~= st.placed then
			st.placed = cf
			st.root.CFrame = cf
			for _, w in st.wheels do
				local hub = w.hub
				if hub then
					hub.CFrame = cf * (w.last or w.base) * w.c1i
				end
			end
		end
		if st.emitter and cf ~= st.sounded then
			st.sounded = cf
			st.emitter.CFrame = cf
		end
	else
		model:PivotTo(cf)
	end
end

-- The siren only (the body stays where it is): a cop out of view still sounds where it really is.
function PoliceCar.placeSound(model: Model, cf: CFrame)
	local st = states[model]
	if st and st.emitter and cf ~= st.sounded then
		st.sounded = cf
		st.emitter.CFrame = cf
	end
end

-- Only a kind whose on / off changed is written (a step changes 1-3 of the 4 kinds).
local function setLens(st: State, kind: string, on: boolean)
	if st.lensOn[kind] == on then
		return
	end
	st.lensOn[kind] = on
	for _, p in st.lens[kind] do
		p.Color = if on then st.lit[p] :: Color3 else DARK
	end
end

function PoliceCar.setFlight(model: Model, on: boolean)
	local st = states[model]
	if not st or st.flying == on then
		return
	end
	st.flying = on
	for _, j in st.jets do
		j.glow.Transparency = if on then 0.1 else 1
		for _, b in j.beams do
			b.Enabled = on
		end
		j.puffs.Enabled = on
		if not on then
			j.puffs:Clear()
		end
	end
end

-- Pools (PoliceController): hide a body in place (every part / decal LocalTransparencyModifier 1,
-- guis off) or show it again as a fresh one. Either way its lights go dark, the jets / BOOST / spin
-- smoke off (a FadeOut switches every emitter off: BOOST's come back on here), and a shown body's
-- next place() and wheel poses are written.
function PoliceCar.setShown(model: Model, on: boolean)
	local st = states[model]
	if not st or st.shown == on then
		return
	end
	st.shown = on
	local k = if on then 0 else 1
	for _, p in st.parts do
		(p :: any).LocalTransparencyModifier = k
	end
	for _, g in st.guis do
		g.Enabled = on
	end
	PoliceCar.setFlight(model, false)
	for _, b in st.boosts do
		b.stream.Rate, b.trail.Rate = 0, 0
		b.stream.Enabled, b.trail.Enabled = true, true
		b.stream:Clear() -- (locked to the part; the trail's puffs fade where they are)
	end
	st.boostK = 0
	local smoke = st.root:FindFirstChild("SpinSmoke")
	if smoke and smoke:IsA("ParticleEmitter") then
		smoke.Enabled = false
	end
	for kind in st.lens do
		st.lensOn[kind] = true -- (written dark below whatever it was)
		setLens(st, kind, false)
	end
	st.phase = -1
	if st.red then
		st.red.Enabled = false
	end
	if st.blue then
		st.blue.Enabled = false
	end
	if st.siren and st.siren.IsPlaying then
		st.siren:Stop()
	end
	if on then
		st.placed, st.sounded, st.jetH = nil, nil, nil
		for _, w in st.wheels do
			w.last = nil
		end
	end
end

function PoliceCar.animate(model: Model, dt: number, info: any)
	local st = states[model]
	if not st then
		return
	end
	dt = math.clamp(dt, 0, 0.1)
	-- wheels: roll by the distance travelled, front pair steers
	local speed = tonumber(info.speed) or 0
	if math.abs(speed) < 0.05 then
		speed = 0 -- a resting chassis creeps a little: its wheels stay put (and aren't rewritten)
	end
	st.spin = (st.spin + speed * dt) % (2 * math.pi * 64)
	local target = math.clamp(tonumber(info.steer) or 0, -1, 1) * MAX_STEER
	st.steer += (target - st.steer) * math.min(1, dt * 8)
	if math.abs(target - st.steer) < 1e-4 then
		st.steer = target -- settled: the pose stops changing, so nothing is written
	end
	-- out of view: the clocks above keep running, nothing on the body is written (the light body's
	-- wheels never roll: too far to see)
	local hidden = info.hidden == true
	if not hidden and not st.lod then
		for _, w in st.wheels do
			local roll = CFrame.Angles(-st.spin / w.radius, 0, 0)
			local steer = if w.front then CFrame.Angles(0, -st.steer, 0) else CFrame.identity
			local c0 = CFrame.new(w.base.Position) * steer * roll * w.base.Rotation
			if c0 ~= w.last then
				w.last = c0
				local hub, weld = w.hub, w.weld
				if hub then
					hub.CFrame = (st.placed or st.root.CFrame) * c0 * w.c1i
				elseif weld then
					weld.C0 = c0
				end
			end
		end
	end
	-- lightbar: 8 steps a second while chasing (R R . . B B . .), amber / white blink with them
	local chasing = info.chasing == true
	local near = info.near ~= false
	local phase = if chasing and near then math.floor((tonumber(info.time) or 0) * 8) % 8 else -1
	if phase ~= st.phase and not hidden then
		st.phase = phase
		local redOn = phase == 0 or phase == 2
		local blueOn = phase == 4 or phase == 6
		setLens(st, "Red", redOn)
		setLens(st, "Blue", blueOn)
		setLens(st, "Amber", phase >= 0 and phase < 4)
		setLens(st, "White", phase == 1 or phase == 5)
		if st.red then
			st.red.Enabled = redOn
		end
		if st.blue then
			st.blue.Enabled = blueOn
		end
	end
	-- BOOST smoke at info.boost's scale (out of view: off, the body isn't being moved); rates are
	-- written only when it changes
	local bk = if hidden then 0 else math.max(0, tonumber(info.boost) or 0)
	if bk ~= st.boostK then
		st.boostK = bk
		for _, b in st.boosts do
			b.stream.Rate = VP.Rate * 0.5 * bk
			b.trail.Rate = BOOST_TRAIL_RATE * bk
		end
	end
	-- siren near the camera only
	local siren = st.siren
	if siren then
		local sirenOn = chasing and near and siren.SoundId ~= ""
		if sirenOn and not siren.IsPlaying then
			siren:Play()
		elseif not sirenOn and siren.IsPlaying then
			siren:Stop()
		end
	end
	-- jets: columns reach the ground below (rewritten only when the height changes: a hovering
	-- cop's stay as they are)
	if st.flying and not hidden then
		local h = math.max(0, tonumber(info.height) or 0)
		if h ~= st.jetH then
			st.jetH = h
			local reach = h + 0.6
			local width = 1.1 + math.min(h, 12) * 0.21
			for _, j in st.jets do
				-- the glow's X axis points down (rotated cylinder): the ground point is along -X
				j.ground.Position = Vector3.new(-reach, 0, 0)
				j.beams[1].Width1 = width
				j.beams[2].Width1 = width * 0.75
			end
		end
	end
end

return PoliceCar
