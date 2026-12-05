-- build/map/streetfurniture.lua (props agent): traffic lights and street signs, placed from
-- Shared/RoadNetwork. Owns Map.StreetFurniture only; re-running clears and rebuilds it.
-- Run order: after every map builder (it reads the built roads, sidewalks and props to find
-- clear spots) and after breakables.lua; then bounds -> verify.
--   loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/streetfurniture.lua", true))()
--
-- What it places (user 2026-10-21: "add signs to streets too and traffic lights"):
--   Signals   at the city's real junctions (downtown 4-ways and boulevard T's, Uptown, the
--             suburb crossings on Beach Rd): one mast-arm pole per approach on the far-right
--             corner, a signal head over every inbound lane (4-lane boulevards get longer
--             arms and two heads), one pole-mounted head, a street-name blade on the arm.
--             Lenses are a SurfaceGui (LightInfluence 0) on the head: no Neon, no lights.
--             Model tag TrafficSignal + attributes SignalJunction / SignalPhase (0 = the first
--             axis, 1 = the crossing one; opposing approaches share a phase) / SignalOffset
--             (s): Controllers/TrafficSignalController cycles them.
--   StopSign  at every junction without lights: the stem of each T, and every road, ramp
--             and flyover end where it joins the Ring / Coast highway (user: "add stop signs
--             at all intersections - mainly talking about the ones on the high way"), with
--             two crossed street-name blades on top.
--   SpeedSign right side of the road; the cockpit screen's limits (highway 65, connectors
--             and 4-lane boulevards 45, Uptown 4-lane 40, city 35, suburbs 25).
--   GuideSign green direction signs before the highway junctions (DOWNTOWN, UPTOWN, COAST
--             HWY, ...) and before the ramps onto the highway and the Skyway.
-- Breakable: every unit is a Model tagged Breakable with Kind (Signal / Sign / GuideSign in
-- Shared/PropConfig), Base, HitRadius, CoreTop, Height and WorldPivot at the base, measured
-- here; attribute OwnBreakable tells breakables.lua to keep the tag on its re-runs.
-- Placement: never in a lane or on a junction pad (RoadNetwork widths + margin), never on a
-- flyover, never within 30 studs of a stunt zone or a Ramp/Stick part, and never into
-- another solid prop (lamps, trees, hydrants: the spot slides outward along the curb).
-- Every part is Smooth (L.part defaults); no Neon; text is SurfaceGui sized in studs.

local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local ZONES = L.load("build/map/stuntzones.lua")
local C, V3 = L.C, L.V3
local MAT = Enum.Material
local N = RN.Nodes
local UP = Vector3.yAxis

local map = L.map()
local root = L.folder(map, "StreetFurniture", true)
local F = {
	Signals = L.folder(root, "Signals", true),
	Stops = L.folder(root, "StopSigns", true),
	Speed = L.folder(root, "SpeedSigns", true),
	Guide = L.folder(root, "GuideSigns", true),
}
local report = {}
local skipped = {}

----------------------------------------------------------------------------------------
-- Names, junctions, limits
----------------------------------------------------------------------------------------
local COLNAME = { A = "ASPEN AVE", B = "BROADWAY", C = "CENTRAL AVE", D = "DUNMORE AVE" }
local ROWNAME = { ["1"] = "1ST ST", ["2"] = "2ND ST", ["3"] = "3RD ST", ["4"] = "4TH ST" }
local ROADNAME = {
	North = "NORTH BLVD", East = "EAST BLVD", West = "WEST RD", South = "SOUTH RD", Park = "PARK BLVD",
	Venue = "VENUE DR", Beach = "BEACH RD", Marina = "MARINA RD", Maple = "MAPLE ST", Oak = "OAK ST",
	Elm = "ELM ST", Birch = "BIRCH ST", Pine = "PINE ST", Grand = "GRAND AVE", UptownNorth = "SUMMIT BLVD",
	UptownAve1 = "GALLERY ST", UptownAve3 = "TOWER ST", UptownCrossW = "CHESTNUT ST", UptownCrossE = "CHESTNUT ST",
	West3 = "MESA RD", Detour = "DETOUR RD", Desert = "DESERT RD", Service = "RAIL RD", Skyway = "SKYWAY",
	EastViaduct = "EAST VIADUCT", Ring = "RING HWY", Coast = "COAST HWY",
}
local function isGrid(n: string): boolean
	return string.match(n, "^[ABCD][1234]$") ~= nil
end
local function streetName(e: any): string
	if e.road == "City" then
		if (e.a == "V1" and e.b == "VG") or (e.a == "VG" and e.b == "V1") then
			return "VENUE DR"
		end
		if isGrid(e.a) and isGrid(e.b) and string.sub(e.a, 1, 1) == string.sub(e.b, 1, 1) then
			return COLNAME[string.sub(e.a, 1, 1)]
		end
		local g = if isGrid(e.a) then e.a else e.b
		return ROWNAME[string.sub(g, 2, 2)] or "1ST ST"
	end
	return ROADNAME[e.road] or string.upper(e.road)
end

local SIGNALS = { "A2", "A3", "B2", "B3", "B4", "C2", "C3", "D1", "D2", "E_P", "E_UA", "E_UC", "N2", "UA3", "UB1", "UB3", "UC3", "SB_1", "SB_2" }
local signalSet = {}
for _, n in SIGNALS do
	signalSet[n] = true
end

local function limitOf(e: any): number?
	-- the same mapping as the cockpit screen's SPEED LIMIT sign (CockpitScreenController):
	-- highway 65, edge speed >= 70 -> 45, >= 60 -> 40, >= 50 -> 35, else 25; no signs on
	-- dirt roads, flyovers or the venue drive
	if e.kind == "highway" then
		return 65
	elseif e.kind == "dirt" or e.road == "Skyway" or e.road == "EastViaduct" or e.road == "Venue" then
		return nil
	elseif e.speed >= 70 then
		return 45
	elseif e.speed >= 60 then
		return 40
	elseif e.speed >= 50 then
		return 35
	end
	return 25
end

----------------------------------------------------------------------------------------
-- Placement checks
----------------------------------------------------------------------------------------
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local segs = {}
for _, e in RN.Edges do
	local a, b = N[e.a], N[e.b]
	table.insert(segs, { a = a, b = b, hw = e.width / 2 })
end
-- round junction pads (roads.lua): non-city, non-ring nodes shared by 2+ chains
local pads = {}
do
	local members = {}
	for _, ch in RN.Chains do
		for _, name in ch.nodes do
			members[name] = members[name] or {}
			table.insert(members[name], ch)
		end
	end
	for name, list in members do
		local w, hw = 0, false
		for _, ch in list do
			w = math.max(w, ch.width)
			hw = hw or ch.kind == "highway"
		end
		if #list >= 2 and not hw and not isGrid(name) then
			table.insert(pads, { p = N[name], r = (w + 6) / 2 })
		end
	end
end
-- the road surface nearest to p (XZ, decks within 10 studs of p's height only), minus its half width
local function roadGap(p: Vector3): number
	local best = math.huge
	for _, s in segs do
		local ab = flat(s.b - s.a)
		local t = math.clamp(flat(p - s.a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		local q = s.a:Lerp(s.b, t)
		if math.abs(q.Y - p.Y) < 10 then
			best = math.min(best, flat(p - q).Magnitude - s.hw)
		end
	end
	for _, pd in pads do
		best = math.min(best, flat(p - pd.p).Magnitude - pd.r)
	end
	return best
end

-- stunt keep-outs: stuntzones.lua boxes and every Ramp / Stick part, grown by 30 studs
local keepOut = {}
for _, z in ZONES do
	table.insert(keepOut, { z[1] - 30, z[2] + 30, z[3] - 30, z[4] + 30 })
end
for _, tag in { "Ramp", "Stick" } do
	for _, t in CollectionService:GetTagged(tag) do
		local cf, size
		if t:IsA("BasePart") then
			cf, size = t.CFrame, t.Size
		elseif t:IsA("Model") then
			cf, size = t:GetBoundingBox()
		end
		if cf then
			local ext = (cf.RightVector * size.X):Abs() + (cf.UpVector * size.Y):Abs() + (cf.LookVector * size.Z):Abs()
			local h = ext / 2
			table.insert(keepOut, { cf.X - h.X - 30, cf.X + h.X + 30, cf.Z - h.Z - 30, cf.Z + h.Z + 30 })
		end
	end
end
local function stunty(p: Vector3): boolean
	for _, z in keepOut do
		if p.X > z[1] and p.X < z[2] and p.Z > z[3] and p.Z < z[4] then
			return true
		end
	end
	return false
end

local IGNORE_MODELS = { Bush = true, Grass1 = true, Grass2 = true, Grass3 = true, Grass4 = true }
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.FilterDescendantsInstances = { map }
-- something solid or visible (lamp post, tree, hydrant, wall, bench) in the column
-- `radius` around p from 1.2 above the ground to `height`
local function blocked(p: Vector3, groundY: number, radius: number, height: number): Instance?
	local box = CFrame.new(p.X, groundY + 1.2 + height / 2, p.Z)
	for _, q in workspace:GetPartBoundsInBox(box, Vector3.new(radius * 2, height, radius * 2), overlap) do
		if q.Transparency < 1 and not q:IsDescendantOf(root) and not q:IsDescendantOf(map.Roads) then
			local m = q:FindFirstAncestorOfClass("Model")
			if not (m and IGNORE_MODELS[m.Name]) and not IGNORE_MODELS[q.Name] then
				return q
			end
		end
	end
	return nil
end

-- the first spot (base point on the ground) among the candidates that passes every check
type Spot = { base: Vector3, why: string? }
local function findSpot(cands: { Vector3 }, clearance: number, radius: number, height: number, refY: number): (Vector3?, string)
	local why = "no candidate"
	for _, c in cands do
		if stunty(c) then
			why = "stunt zone"
			continue
		end
		local gap = roadGap(Vector3.new(c.X, refY, c.Z))
		if gap < clearance then
			why = string.format("road %.1f", gap)
			continue
		end
		local gy = L.groundAt(Vector3.new(c.X, refY, c.Z), refY + 40)
		if not gy or gy < refY - 2.5 or gy > refY + 1.6 then
			why = "ground " .. tostring(gy and math.floor(gy * 10) / 10)
			continue
		end
		local b = blocked(c, gy, radius, height)
		if b then
			why = "blocked by " .. b:GetFullName():gsub("Workspace%.Map%.", "")
			continue
		end
		return Vector3.new(c.X, gy, c.Z), "ok"
	end
	return nil, why
end

----------------------------------------------------------------------------------------
-- Look
----------------------------------------------------------------------------------------
local POLE = L.C.DarkMetal
local SIGN_GREEN = Color3.fromRGB(0, 104, 66)
local WHITE = Color3.fromRGB(246, 246, 242)
local BACK = Color3.fromRGB(150, 154, 158) -- galvanised sign backs
local HOUSING = Color3.fromRGB(22, 24, 24)
local SIGN_LIGHT = 0.4 -- SurfaceGui LightInfluence: readable at night, not glowing
local SIGN_BRIGHT = 1
local FONT = Enum.Font.GothamBold

local function gui(part: BasePart, face: Enum.NormalId, pps: number, maxDist: number, influence: number?, bright: number?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = "SignFace"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps
	g.LightInfluence = influence or SIGN_LIGHT
	g.Brightness = bright or SIGN_BRIGHT
	g.MaxDistance = maxDist
	g.ResetOnSpawn = false
	g.Parent = part
	return g
end
local function frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end
local function label(parent: Instance, text: string, pos: UDim2, size: UDim2, color: Color3?, anchor: Vector2?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = FONT
	t.Text = text
	t.TextScaled = true
	t.TextColor3 = color or WHITE
	t.Position = pos
	t.Size = size
	t.AnchorPoint = anchor or Vector2.new(0.5, 0.5)
	t.Parent = parent
	return t
end
local function border(parent: Instance, color: Color3, inset: number, thick: number, corner: number?)
	local f = frame(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -inset * 2, 1, -inset * 2), BackgroundTransparency = 1 })
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thick
	s.Parent = f
	if corner then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, corner)
		c.Parent = f
	end
end
-- a regular octagon as the union of four rotated bars (each spans two opposite edges)
local function octagon(parent: Instance, scale: number, color: Color3, z: number)
	for _, rot in { 0, 45, 90, 135 } do
		frame(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(scale, scale * 0.4142 * 1.03), Rotation = rot, BackgroundColor3 = color, ZIndex = z })
	end
end
-- a white arrow in a square box: angle 0 = straight up, 45 = up-right, -45 = up-left
local function arrow(parent: Instance, pos: UDim2, size: UDim2, angle: number)
	local box = frame(parent, { AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Size = size, BackgroundTransparency = 1, Rotation = angle, ZIndex = 3 })
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = box
	frame(box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.53), Size = UDim2.fromScale(0.16, 0.84), BackgroundColor3 = WHITE, ZIndex = 3 })
	frame(box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.34, 0.27), Size = UDim2.fromScale(0.16, 0.5), Rotation = 45, BackgroundColor3 = WHITE, ZIndex = 3 })
	frame(box, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.66, 0.27), Size = UDim2.fromScale(0.16, 0.5), Rotation = -45, BackgroundColor3 = WHITE, ZIndex = 3 })
end

local partCount = 0
local function P(props: { [string]: any }, deco: boolean?): BasePart
	partCount += 1
	if deco then
		return L.deco(props)
	end
	props.CanTouch = false
	return L.part(props)
end
local function pole(m: Model, base: Vector3, h: number, dia: number)
	return P({ Name = "Pole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, dia, dia),
		CFrame = CFrame.new(base + Vector3.new(0, h / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Metal, Color = POLE, CanCollide = true, CastShadow = true, Parent = m })
end
-- a green street-name blade: centre p, long axis `along`, white text on both faces
local function blade(m: Model, p: Vector3, along: Vector3, len: number, text: string)
	local face = along:Cross(UP).Unit -- normal of the front face
	local b = P({ Name = "Blade", Size = Vector3.new(len, 1.15, 0.08), CFrame = CFrame.lookAt(p, p + face),
		Material = MAT.SmoothPlastic, Color = SIGN_GREEN, Parent = m }, true)
	for _, f in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = gui(b, f, 40, 260)
		frame(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = SIGN_GREEN })
		border(g, WHITE, 3, 2)
		label(g, text, UDim2.fromScale(0.5, 0.52), UDim2.fromScale(0.92, 0.7))
	end
	return b
end

-- tag a finished unit as a breakable prop (the attributes breakables.lua would measure)
local kindCount = {}
local function breakable(m: Model, kind: string, base: Vector3, facing: Vector3, radius: number, coreTop: number, height: number)
	m.WorldPivot = CFrame.lookAt(base, base + flat(facing))
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Base", base)
	m:SetAttribute("HitRadius", radius)
	m:SetAttribute("CoreTop", math.floor(coreTop * 10 + 0.5) / 10)
	m:SetAttribute("Height", math.floor(height * 10 + 0.5) / 10)
	m:SetAttribute("OwnBreakable", true) -- breakables.lua: keep this tag, don't re-measure
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(m, "Breakable")
	kindCount[kind] = (kindCount[kind] or 0) + 1
end

----------------------------------------------------------------------------------------
-- 1. Traffic lights
----------------------------------------------------------------------------------------
local POLE_H, ARM_Y = 19.6, 18.6
local HEAD = Vector3.new(1.7, 4.8, 1.3)
local LENS_DARK = { Red = Color3.fromRGB(52, 14, 12), Amber = Color3.fromRGB(56, 38, 10), Green = Color3.fromRGB(10, 44, 30) }
local function signalHead(m: Model, cf: CFrame, plate: boolean)
	local h = P({ Name = "SignalHead", Size = HEAD, CFrame = cf, Material = MAT.SmoothPlastic, Color = HOUSING, Parent = m }, true)
	local g = gui(h, Enum.NormalId.Front, 30, 700, 0, 1.6)
	g.Name = "Lenses"
	for i, name in { "Red", "Amber", "Green" } do
		local f = frame(g, { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, (2 * i - 1) / 6),
			Size = UDim2.fromScale(0.76, 0.76 * HEAD.X / HEAD.Y), BackgroundColor3 = LENS_DARK[name] })
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
	end
	if plate then
		P({ Name = "Backplate", Size = Vector3.new(2.9, 6, 0.1), CFrame = cf * CFrame.new(0, 0, HEAD.Z / 2 + 0.06),
			Material = MAT.SmoothPlastic, Color = Color3.fromRGB(14, 14, 14), Parent = m }, true)
	end
end

local signalCount, signalJunctions = 0, 0
for ji, jn in SIGNALS do
	local c = N[jn]
	local adj = RN.Adjacency[jn]
	if not c or not adj then
		table.insert(skipped, "signal junction " .. jn .. " missing")
		continue
	end
	signalJunctions += 1
	local ref = flat(N[adj[1].node] - c).Unit
	local offset = (ji * 7.3) % 33
	for _, a in adj do
		local d = flat(N[a.node] - c).Unit -- towards the approaching driver
		local h = -d -- the driver's heading
		local r = h:Cross(UP).Unit -- the driver's right
		local cross, ahead = 0, 0
		for _, b in adj do
			local db = flat(N[b.node] - c).Unit
			local dot = db:Dot(h)
			if math.abs(dot) < 0.5 then
				cross = math.max(cross, b.edge.width / 2)
			elseif dot > 0.9 then
				ahead = b.edge.width / 2
			end
		end
		local aw = a.edge.width / 2
		local side = math.max(aw, ahead)
		local cands = {}
		for _, k in { { 3, 3 }, { 3, 5 }, { 5, 3 }, { 5, 5 }, { 3, 7.5 }, { 7.5, 3 }, { 7, 7 } } do
			table.insert(cands, c + h * (cross + k[1]) + r * (side + k[2]))
		end
		local base, why = findSpot(cands, 2.2, 1.4, 9, c.Y)
		if not base then
			table.insert(skipped, string.format("signal %s from %s: %s", jn, a.node, why))
			continue
		end
		local m = L.model(F.Signals, "TrafficSignal")
		pole(m, base, POLE_H, 1.1)
		-- inbound lanes: the right half of the approach, lane centres right of its centre line
		local lanes = a.edge.lanes
		local lw = a.edge.width / lanes
		local poleR = (base - c):Dot(r)
		local far = 0
		local heads = {}
		for i = 1, lanes / 2 do
			local off = (i - 0.5) * lw
			table.insert(heads, poleR - off)
			far = math.max(far, poleR - off)
		end
		local armLen = far + 1.4
		local armMid = base + Vector3.new(0, ARM_Y, 0) - r * (armLen / 2)
		P({ Name = "Arm", Shape = Enum.PartType.Cylinder, Size = Vector3.new(armLen, 0.55, 0.55),
			CFrame = CFrame.fromMatrix(armMid, -r, UP), Material = MAT.Metal, Color = POLE, Parent = m }, true)
		for _, dist in heads do
			local hp = base + Vector3.new(0, ARM_Y - 0.28 - HEAD.Y / 2, 0) - r * dist
			signalHead(m, CFrame.lookAt(hp, hp + d), true)
		end
		-- pole-mounted head facing the approach
		local ph = base + Vector3.new(0, 10.5, 0) + d * (0.55 + HEAD.Z / 2)
		signalHead(m, CFrame.lookAt(ph, ph + d), false)
		-- name blade on the arm: the street the driver is about to cross
		local crossName = nil
		for _, b in adj do
			local db = flat(N[b.node] - c).Unit
			if math.abs(db:Dot(h)) < 0.5 then
				crossName = streetName(b.edge)
			end
		end
		if crossName then
			local len = math.clamp(#crossName * 0.72 + 1.6, 6.5, 10)
			blade(m, base + Vector3.new(0, ARM_Y + 0.28 + 0.7, 0) - r * (1.3 + len / 2), r, len, crossName)
		end
		m:SetAttribute("SignalJunction", jn)
		m:SetAttribute("SignalPhase", if math.abs(d:Dot(ref)) > 0.7 then 0 else 1)
		m:SetAttribute("SignalOffset", offset)
		CollectionService:AddTag(m, "TrafficSignal")
		breakable(m, "Signal", base, d, 0.6, POLE_H, POLE_H + 1)
		signalCount += 1
	end
	if ji % 4 == 0 then
		task.wait()
	end
end
table.insert(report, string.format("signals: %d poles at %d junctions", signalCount, signalJunctions))

----------------------------------------------------------------------------------------
-- 2. Stop signs on the minor approach of unsignalled T junctions
----------------------------------------------------------------------------------------
local function stopSign(base: Vector3, d: Vector3, stemName: string, crossName: string)
	local m = L.model(F.Stops, "StopSign")
	local H = 10.2
	pole(m, base, H, 0.32)
	local pp = base + Vector3.new(0, 7.6, 0) + d * 0.22
	local plate = P({ Name = "Plate", Size = Vector3.new(3.6, 3.6, 0.06), CFrame = CFrame.lookAt(pp, pp + d),
		Material = MAT.SmoothPlastic, Color = BACK, Transparency = 1, Parent = m }, true)
	local g = gui(plate, Enum.NormalId.Front, 50, 300)
	octagon(g, 1, WHITE, 1)
	octagon(g, 0.9, Color3.fromRGB(196, 22, 28), 2)
	local t = label(g, "STOP", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.78, 0.36))
	t.ZIndex = 3
	local gb = gui(plate, Enum.NormalId.Back, 20, 200)
	octagon(gb, 1, BACK, 1)
	-- crossed name blades on top: one along each street
	local r = (-d):Cross(UP).Unit
	blade(m, base + Vector3.new(0, H + 0.7, 0), d, math.clamp(#stemName * 0.72 + 1.6, 6.5, 9), stemName)
	blade(m, base + Vector3.new(0, H + 1.95, 0), r, math.clamp(#crossName * 0.72 + 1.6, 6.5, 9), crossName)
	breakable(m, "Sign", base, d, 0.4, H, H + 2.6)
end

local stops = 0
-- one stop sign on the near-right corner of approach `a` into junction jn; `cross` = half
-- width of the road being joined (a highway: its barrier is at 36, so the sign stands past it)
local function stopFor(jn: string, a: any, cross: number, crossName: string): boolean
	local c = N[jn]
	local d = flat(N[a.node] - c).Unit
	local h = -d
	local r = h:Cross(UP).Unit
	local aw = a.edge.width / 2
	local cands = {}
	for _, k in { { 4, 3 }, { 6, 3 }, { 4, 5 }, { 8, 3 }, { 6, 5 }, { 10, 4 }, { 14, 3 }, { 18, 4 } } do
		table.insert(cands, c + d * (cross + k[1]) + r * (aw + k[2]))
	end
	-- right corner taken (stunt approach, a lamp): the left corner, as a real junction does
	for _, k in { { 4, 3 }, { 8, 3 }, { 14, 3 } } do
		table.insert(cands, c + d * (cross + k[1]) - r * (aw + k[2]))
	end
	local base, why = findSpot(cands, 1.8, 0.9, 8, c.Y)
	if base then
		stopSign(base, d, streetName(a.edge), crossName)
		stops += 1
		return true
	end
	table.insert(skipped, string.format("stop %s from %s: %s", jn, a.node, why))
	return false
end
local highwayStops = 0
for jn, adj in RN.Adjacency do
	if signalSet[jn] or #adj < 3 then
		continue
	end
	local hwHalf, hwName = 0, nil
	for _, a in adj do
		if a.edge.kind == "highway" then
			hwHalf = math.max(hwHalf, a.edge.width / 2)
			hwName = streetName(a.edge)
		end
	end
	if hwName then
		-- user 2026-10-21: "add stop signs at all intersections - mainly talking about the ones
		-- on the high way": every road, ramp and flyover end that joins a highway stops there
		-- (past the barrier line: highway half width + 3)
		for _, a in adj do
			if a.edge.kind ~= "highway" and stopFor(jn, a, hwHalf + 3, hwName) then
				highwayStops += 1
			end
		end
		continue
	end
	-- streets: the approaches with no straight-through partner (a T's stem; every approach
	-- of a junction without a through road)
	for _, a in adj do
		local d = flat(N[a.node] - N[jn]).Unit
		local through = false
		for _, b in adj do
			if b ~= a and flat(N[b.node] - N[jn]).Unit:Dot(d) < -0.9 then
				through = true
			end
		end
		if not through then
			local cross, crossName = 0, "STREET"
			for _, b in adj do
				if b ~= a then
					cross = math.max(cross, b.edge.width / 2)
					crossName = streetName(b.edge)
				end
			end
			stopFor(jn, a, cross, crossName)
		end
	end
end
table.insert(report, string.format("stop signs: %d (%d where roads join a highway)", stops, highwayStops))
task.wait()

----------------------------------------------------------------------------------------
-- 3. Speed limit signs
----------------------------------------------------------------------------------------
local function speedSign(base: Vector3, faceDir: Vector3, limit: number)
	local m = L.model(F.Speed, "SpeedSign")
	local H = 9
	pole(m, base, H, 0.3)
	local pp = base + Vector3.new(0, H - 1.9, 0) + faceDir * 0.2
	local plate = P({ Name = "Plate", Size = Vector3.new(2.7, 3.5, 0.06), CFrame = CFrame.lookAt(pp, pp + faceDir),
		Material = MAT.SmoothPlastic, Color = BACK, Parent = m }, true)
	local g = gui(plate, Enum.NormalId.Front, 50, 260)
	frame(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE })
	border(g, Color3.fromRGB(16, 16, 16), 5, 4, 8)
	local black = Color3.fromRGB(16, 16, 16)
	label(g, "SPEED", UDim2.fromScale(0.5, 0.19), UDim2.fromScale(0.78, 0.16), black)
	label(g, "LIMIT", UDim2.fromScale(0.5, 0.37), UDim2.fromScale(0.72, 0.16), black)
	label(g, tostring(limit), UDim2.fromScale(0.5, 0.7), UDim2.fromScale(0.82, 0.42), black)
	breakable(m, "Sign", base, faceDir, 0.4, H, H)
end

local speed = { [25] = 0, [35] = 0, [40] = 0, [45] = 0, [65] = 0 }
local placedSpeed: { { p: Vector3, h: Vector3, limit: number } } = {}
local function nearSpeed(p: Vector3, h: Vector3, limit: number, spacing: number): boolean
	for _, s in placedSpeed do
		if s.limit == limit and s.h:Dot(h) > 0.5 and flat(s.p - p).Magnitude < spacing then
			return true
		end
	end
	return false
end
local function tryLimitSign(p: Vector3, h: Vector3, hw: number, limit: number, spacing: number, tag: string)
	if nearSpeed(p, h, limit, spacing) then
		return
	end
	local r = h:Cross(UP).Unit
	local cands = {}
	for _, k in { { 0, 3.5 }, { 8, 3.5 }, { 16, 3.5 }, { 0, 6 }, { 24, 3.5 }, { 8, 6 }, { -8, 3.5 } } do
		table.insert(cands, p + h * k[1] + r * (hw + k[2]))
	end
	local base, why = findSpot(cands, 1.8, 0.9, 8, p.Y)
	if base then
		speedSign(base, -h, limit)
		speed[limit] += 1
		table.insert(placedSpeed, { p = p, h = h, limit = limit })
	else
		table.insert(skipped, string.format("speed %d %s: %s", limit, tag, why))
	end
end

-- streets: just past a junction, in each direction, at most one per ~520 studs per limit
local streetEdges = {}
for _, e in RN.Edges do
	local lim = limitOf(e)
	if lim and lim < 65 and e.length >= 140 then
		table.insert(streetEdges, e)
	end
end
table.sort(streetEdges, function(x, y)
	return x.index < y.index
end)
for i, e in streetEdges do
	local lim = limitOf(e) :: number
	for _, dir in { { e.a, e.b }, { e.b, e.a } } do
		local s, t = N[dir[1]], N[dir[2]]
		local h = flat(t - s).Unit
		-- half width of the widest road crossing at the start node
		local cross = 18
		for _, b in RN.Adjacency[dir[1]] or {} do
			if math.abs(flat(N[b.node] - s).Unit:Dot(h)) < 0.5 then
				cross = math.max(cross, b.edge.width / 2)
			end
		end
		local dist = math.min(cross + 45, e.length * 0.45)
		tryLimitSign(s + h * dist, h, e.width / 2, lim, 520, e.road .. " " .. dir[1] .. ">" .. dir[2])
	end
	if i % 20 == 0 then
		task.wait()
	end
end

-- highways: on straights (segments >= 100 studs), outside the barrier, every ~1100 studs
local function chainList(name: string): ({ string }, boolean)
	for _, ch in RN.Chains do
		if ch.name == name then
			return ch.nodes, ch.closed == true
		end
	end
	return {}, false
end
-- the polyline bends less than 4 degrees at both ends of segment i
local function straightAt(pts: { Vector3 }, i: number): boolean
	local h = flat(pts[i + 1] - pts[i]).Unit
	for _, j in { i - 1, i + 1 } do
		if pts[j] and pts[j + 1] then
			local hj = flat(pts[j + 1] - pts[j])
			if hj.Magnitude > 0.1 and hj.Unit:Dot(h) < math.cos(math.rad(4)) then
				return false
			end
		end
	end
	return true
end
local function junctionNear(p: Vector3, dist: number): boolean
	for n, adj in RN.Adjacency do
		if #adj >= 3 and flat(N[n] - p).Magnitude < dist then
			return true
		end
	end
	return false
end
for _, name in { "Ring", "Coast" } do
	local list, closed = chainList(name)
	for _, dirn in { 1, -1 } do
		local seq = {}
		for i = 1, #list do
			seq[i] = if dirn == 1 then list[i] else list[#list + 1 - i]
		end
		if closed then
			table.insert(seq, seq[1])
		end
		local pts = {}
		for i, n in seq do
			pts[i] = N[n]
		end
		local acc, mark = 0, 350
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local len = (b - a).Magnitude
			while acc + len >= mark do
				local p = a:Lerp(b, (mark - acc) / len)
				local h = flat(b - a).Unit
				-- on a straight or a gentle bend, on the ground, away from junctions; else
				-- try again 150 studs on
				if straightAt(pts, i) and p.Y < 1 and not junctionNear(p, 180) and not nearSpeed(p, h, 65, 700) then
					-- outside the barrier (it reaches 36 from the centre line): pole at 40+
					tryLimitSign(p, h, 36.5, 65, 700, name)
				end
				mark += if nearSpeed(p, h, 65, 700) then 1100 else 150
			end
			acc += len
		end
	end
end
table.insert(report, string.format("speed signs: 25 x%d, 35 x%d, 40 x%d, 45 x%d, 65 x%d", speed[25], speed[35], speed[40], speed[45], speed[65]))
task.wait()

----------------------------------------------------------------------------------------
-- 4. Green guide signs
----------------------------------------------------------------------------------------
local function guideSign(base: Vector3, h: Vector3, width: number, rows: { { any } })
	local m = L.model(F.Guide, "GuideSign")
	local r = h:Cross(UP).Unit
	local rowH = 4.2
	local panelH = #rows * rowH + 1.4
	local bottom = 7.5
	local postH = bottom + panelH - 0.4
	local half = width / 2 - 2.2
	for _, s in { -1, 1 } do
		P({ Name = "Pole", Size = Vector3.new(0.55, postH, 0.55), CFrame = CFrame.lookAt(base + r * (s * half) + Vector3.new(0, postH / 2, 0), base + r * (s * half) + Vector3.new(0, postH / 2, 0) - h),
			Material = MAT.Metal, Color = BACK, CanCollide = true, CastShadow = true, Parent = m })
	end
	local pc = base + Vector3.new(0, bottom + panelH / 2, 0) - h * 0.45
	local panel = P({ Name = "Panel", Size = Vector3.new(width, panelH, 0.25), CFrame = CFrame.lookAt(pc, pc - h),
		Material = MAT.SmoothPlastic, Color = BACK, Parent = m }, true)
	local g = gui(panel, Enum.NormalId.Front, 24, 900)
	local bg = frame(g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = SIGN_GREEN })
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0, 10)
	cr.Parent = bg
	border(g, WHITE, 6, 4, 8)
	for i, row in rows do
		local y0 = (0.7 + (i - 1) * rowH) / panelH
		local yH = rowH / panelH
		local angle = row[2]
		local arrowLeft = angle < 0
		local textX = if arrowLeft then 0.56 else 0.44
		label(g, row[1], UDim2.fromScale(textX, y0 + yH * 0.34), UDim2.fromScale(0.7, yH * 0.5))
		if row[3] then
			label(g, row[3], UDim2.fromScale(textX, y0 + yH * 0.78), UDim2.fromScale(0.6, yH * 0.3))
		end
		local ax = if arrowLeft then 0.1 else 0.9
		arrow(g, UDim2.fromScale(ax, y0 + yH * 0.5), UDim2.fromScale(0.14, yH * 0.8), angle)
	end
	breakable(m, "GuideSign", base, -h, half + 0.4, postH, postH)
	return m
end

-- points along a node path from its first node outward: dist studs away from path[1]
local function along(path: { Vector3 }, dist: number): (Vector3?, Vector3?, boolean)
	local acc = 0
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local len = (b - a).Magnitude
		if acc + len >= dist then
			return a:Lerp(b, (dist - acc) / len), flat(a - b).Unit, straightAt(path, i)
		end
		acc += len
	end
	return nil, nil, false
end
local function tryGuide(path: { Vector3 }, dists: { number }, hw: number, width: number, rows: { { any } }, tag: string)
	local why = "no spot"
	for _, dist in dists do
		local p, h, straight = along(path, dist)
		if not p or not h then
			break
		end
		if not straight or p.Y > 1 then
			why = "curve/deck"
			continue
		end
		local r = h:Cross(UP).Unit
		local half = width / 2 - 2.2
		local off = hw + 3 + half + 1.6 -- the inner post 1.6 past the barrier / curb + 3
		local cands = { p + r * off, p + r * (off + 3) }
		for _, cnd in cands do
			-- both posts and the middle must be clear
			local ok = true
			local gy0
			for _, s in { -1, 0, 1 } do
				local q = cnd + r * (s * half)
				local base, w = findSpot({ q }, 2, 0.9, 10, p.Y)
				if not base then
					ok = false
					why = w
					break
				end
				if s == 0 then
					gy0 = base.Y
				end
			end
			if ok and gy0 then
				guideSign(Vector3.new(cnd.X, gy0, cnd.Z), h, width, rows)
				return true
			end
		end
	end
	table.insert(skipped, "guide " .. tag .. ": " .. why)
	return false
end

local DEST = {
	N3 = { "DOWNTOWN", "NORTH BLVD" }, E_4 = { "UPTOWN", "EAST BLVD" }, C186 = { "COAST HWY" },
	S_2 = { "DOWNTOWN", "SOUTH RD" }, BC_1 = { "SUBURBS", "BEACH RD" }, P_4 = { "STUNT PARK", "PARK BLVD" },
	MR_1 = { "MARINA", "MARINA RD" }, W_1 = { "DOWNTOWN", "WEST RD" }, C001 = { "COAST HWY" },
	SK02 = { "UPTOWN", "SKYWAY" }, SB_2 = { "SUBURBS", "BEACH RD" }, MR_2 = { "MARINA", "MARINA RD" },
}
local guides = 0
for _, spec in { { "Ring", { "RN_N", "RE_E", "RS_S", "RS_P", "RW_W" } }, { "Coast", { "CO_SK", "CO_B", "CO_M" } } } do
	local list, closed = chainList(spec[1])
	local idx = {}
	for i, n in list do
		idx[n] = i
	end
	for _, jn in spec[2] do
		local i = idx[jn]
		if not i then
			continue
		end
		local c = N[jn]
		for _, step in { -1, 1 } do
			-- the path back from the junction towards where the driver comes from
			local path = { c }
			local k = i
			for _ = 1, 14 do
				k += step
				if closed then
					k = (k - 1) % #list + 1
				end
				if k < 1 or k > #list then
					break
				end
				table.insert(path, N[list[k]])
			end
			if #path < 2 then
				continue
			end
			local own = { [list[(i - 2) % #list + 1]] = true, [list[i % #list + 1]] = true }
			local h = flat(c - path[2]).Unit
			local r = h:Cross(UP).Unit
			local rows = {}
			for _, a in RN.Adjacency[jn] do
				if not own[a.node] and DEST[a.node] then
					local bd = flat(N[a.node] - c).Unit
					local dst = DEST[a.node]
					table.insert(rows, { dst[1], if bd:Dot(r) > 0 then 45 else -45, dst[2] })
				end
			end
			if #rows > 0 then
				table.sort(rows, function(x, y)
					return x[2] > y[2]
				end)
				if tryGuide(path, { 300, 260, 340, 220, 380, 180, 420 }, 33, 24, rows, spec[1] .. " " .. jn .. " " .. step) then
					guides += 1
				end
			end
		end
		task.wait()
	end
end
-- ramps onto the highway and the Skyway, from the city side
for _, spec in {
	{ { "SKJ", "UC3", "UB3" }, { { "SKYWAY", 0, "COAST HWY" } } },
	{ { "RE_E", "E_4", "E_UC" }, { { "RING HWY", 0 }, { "COAST HWY", 0 } } },
	{ { "RN_N", "N3", "N2" }, { { "RING HWY", 0 } } },
	{ { "RS_S", "S_2", "S_DR" }, { { "RING HWY", 0, "BEACH RD" } } },
	{ { "RS_P", "P_4", "P_3" }, { { "RING HWY", 0, "MARINA RD" } } },
} do
	local path = {}
	for _, n in spec[1] do
		table.insert(path, N[n])
	end
	local e = RN.edgeBetween(spec[1][1], spec[1][2]) or RN.edgeBetween(spec[1][2], spec[1][3])
	local hw = if e then e.width / 2 else 18
	-- the 2-lane approaches have sidewalks or verges; 4-lane ones a 14-stud sidewalk
	if tryGuide(path, { 170, 140, 200, 120, 230 }, hw, 16, spec[2], "ramp " .. spec[1][1]) then
		guides += 1
	end
end
table.insert(report, "guide signs: " .. guides)

----------------------------------------------------------------------------------------
-- Report
----------------------------------------------------------------------------------------
local kinds = {}
for k, v in kindCount do
	table.insert(kinds, k .. " " .. v)
end
table.sort(kinds)
table.insert(report, string.format("parts %d (counted %d); breakable units: %s", L.count(root), partCount, table.concat(kinds, ", ")))
table.insert(report, string.format("skipped %d:", #skipped))
for i, s in skipped do
	if i > 40 then
		table.insert(report, "  ...")
		break
	end
	table.insert(report, "  " .. s)
end
return table.concat(report, "\n")
