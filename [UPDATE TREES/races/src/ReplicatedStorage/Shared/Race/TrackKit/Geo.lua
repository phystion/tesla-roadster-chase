--!strict
-- TrackKit/Geo (sky agent, races local copy 2026-11-06): the part factory and road-surface geometry every
-- race track is built from at runtime (no HTTP, no build library).
--
-- Every part: Anchored, CanTouch off (checkpoints are maths on the server), Smooth top / bottom (a new Part
-- has Studs / Inlet), CastShadow off (sky tracks: no giant shadows on the city). `solid` parts collide and
-- are queryable (drivable surfaces, barriers: wheels and Arcade raycast them); visual parts neither.
--
-- Road surfaces (Geo.quad) are exact: a quad between two cross-sections is split into a box plus right-angle
-- wedges (planar trapezoids: flat or evenly banked turns, tapers) or into triangles (twisted quads: banks
-- easing in / out, climbing turns). Neighbouring pieces share their edges exactly, so a joint never leaves a
-- step (memory "track joint steps": a 0.08-stud step stops a bottomed-out car dead) and never overlaps in
-- one plane (no z-fighting on the asphalt).

local CollectionService = game:GetService("CollectionService")

local Geo = {}

local SMOOTH = Enum.SurfaceType.Smooth
local MAT = Enum.Material
local WHITE = Color3.new(1, 1, 1)

export type Style = { mat: Enum.Material, mv: string?, color: Color3 }

local function style(mat: Enum.Material, mv: string?, color: Color3): Style
	return { mat = mat, mv = mv, color = color }
end

-- the map's own look (build/map/citystunts.lua palette: DP VEXA concrete, LED white trims, no Neon)
Geo.LED = Color3.fromRGB(225, 232, 255)
Geo.Cyan = Color3.fromRGB(95, 227, 255)
Geo.Red = Color3.fromRGB(224, 49, 59)
Geo.S = {
	Road = style(MAT.Concrete, "DP Asphalt", Color3.fromRGB(60, 60, 62)),
	Wall = style(MAT.Concrete, "DP Tunnel", Color3.fromRGB(150, 148, 144)),
	Back = style(MAT.Concrete, "DP Wall", Color3.fromRGB(118, 116, 112)),
	Ramp = style(MAT.Concrete, "Concrete 1", Color3.fromRGB(146, 142, 136)),
	Barrier = style(MAT.Concrete, "DP Barrier", Color3.fromRGB(181, 181, 185)),
	Pad = style(MAT.Concrete, "Fine Particles Concrete", Color3.fromRGB(112, 128, 140)), -- cool, unlike the asphalt
	Metal = style(MAT.Metal, nil, Color3.fromRGB(54, 58, 66)),
	DarkMetal = style(MAT.Metal, nil, Color3.fromRGB(24, 26, 30)),
	Line = style(MAT.SmoothPlastic, nil, Color3.fromRGB(214, 220, 228)),
	Zone = style(MAT.SmoothPlastic, nil, Color3.fromRGB(255, 255, 255)),
	BoostPlate = style(MAT.SmoothPlastic, nil, Color3.fromRGB(22, 52, 62)),
}

-- parts made since the last Geo.reset() (build reports)
Geo.count = 0
function Geo.reset()
	Geo.count = 0
end

-- A light fixture's visible part / a trim without Neon: SmoothPlastic, colour lifted toward white so it reads
-- as a lit diffuser (lib.lua L.lens)
function Geo.lensStyle(color: Color3): Style
	return style(MAT.SmoothPlastic, nil, color:Lerp(WHITE, 0.35))
end

function Geo.part(parent: Instance, st: Style, size: Vector3, cf: CFrame, name: string, solid: boolean, class: string?): BasePart
	local p = Instance.new(class or "Part") :: BasePart
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = SMOOTH
	p.BottomSurface = SMOOTH
	p.Material = st.mat
	if st.mv then
		p.MaterialVariant = st.mv
	end
	p.Color = st.color
	if not solid then
		p.CanCollide = false
		p.CanQuery = false
	end
	p.Size = size
	p.CFrame = cf
	p.Name = name
	p.Parent = parent
	Geo.count += 1
	return p
end

-- an invisible marker / trigger part (feature zones read by RaceFeatureController)
function Geo.zone(parent: Instance, size: Vector3, cf: CFrame, name: string, tag: string?): BasePart
	local p = Geo.part(parent, Geo.S.Zone, size, cf, name, false)
	p.Transparency = 1
	if tag then
		CollectionService:AddTag(p, tag)
	end
	return p
end

-- A box whose TOP face is centred on `top`, `length` along `along`, `width` across, hanging `thick` below
-- along `up` (up is made square to along).
function Geo.slab(parent: Instance, st: Style, top: Vector3, along: Vector3, up: Vector3, length: number, width: number, thick: number, name: string, solid: boolean): BasePart
	local right = along:Cross(up).Unit
	local u = right:Cross(along).Unit
	local cf = CFrame.fromMatrix(top - u * (thick / 2), right, u, -along)
	return Geo.part(parent, st, Vector3.new(width, thick, length), cf, name, solid)
end

-- A box whose top face's centre line runs from a to b (lib.lua L.beam), extended by `extend` in total.
function Geo.beam(parent: Instance, st: Style, a: Vector3, b: Vector3, width: number, thick: number, up: Vector3, name: string, solid: boolean, extend: number?): BasePart?
	local d = b - a
	local len = d.Magnitude
	if len < 0.02 then
		return nil
	end
	return Geo.slab(parent, st, (a + b) / 2, d / len, up, len + (extend or 0), width, thick, name, solid)
end

-- A right-angle triangle slab (one WedgePart): the right angle at q, legs q->p1 and q->p2 in the plane whose
-- normal is n; the triangle is the wedge's top face, the solid hangs `thick` below along n.
function Geo.rightWedge(parent: Instance, st: Style, q: Vector3, p1: Vector3, p2: Vector3, n: Vector3, thick: number, name: string, solid: boolean): BasePart?
	local l1, l2 = p1 - q, p2 - q
	local a1 = l1.Magnitude
	if a1 < 0.02 then
		return nil
	end
	local yA = l1 / a1
	local l2p = l2 - yA * l2:Dot(yA) -- exactly square to the first leg
	local a2 = l2p.Magnitude
	if a2 < 0.02 then
		return nil
	end
	local zA = -(l2p / a2)
	local xA = yA:Cross(zA)
	local nU = n.Unit
	-- a WedgePart's right angle sits at local (y = -Y/2, z = +Z/2); +Y runs up one leg, -Z along the other
	local c = q + yA * (a1 / 2) - zA * (a2 / 2) - nU * (thick / 2)
	return Geo.part(parent, st, Vector3.new(thick, a1, a2), CFrame.fromMatrix(c, xA, yA, zA), name, solid, "WedgePart")
end

-- Any triangle a, b, c: split at the foot of the altitude onto its longest side into two right triangles.
function Geo.triangle(parent: Instance, st: Style, a: Vector3, b: Vector3, c: Vector3, n: Vector3, thick: number, name: string, solid: boolean)
	local ab, bc, ca = (b - a).Magnitude, (c - b).Magnitude, (a - c).Magnitude
	local v, s1, s2
	if ab >= bc and ab >= ca then
		v, s1, s2 = c, a, b
	elseif bc >= ab and bc >= ca then
		v, s1, s2 = a, b, c
	else
		v, s1, s2 = b, c, a
	end
	local e = s2 - s1
	local k = math.clamp((v - s1):Dot(e) / e:Dot(e), 0, 1)
	local foot = s1 + e * k
	Geo.rightWedge(parent, st, foot, v, s1, n, thick, name, solid)
	Geo.rightWedge(parent, st, foot, v, s2, n, thick, name, solid)
end

-- Trapezoid with p0->p1 parallel to q0->q1 (same direction): a box over the shared span plus a right-angle
-- wedge at each end where one side runs on. Returns the box (nil if the shape is too thin to be one).
local function trapezoid(parent: Instance, st: Style, p0: Vector3, p1: Vector3, q0: Vector3, q1: Vector3, n: Vector3, thick: number, name: string, solid: boolean): BasePart?
	local e = (p1 - p0).Unit
	local pa0, pa1 = 0, (p1 - p0):Dot(e)
	local qb0, qb1 = (q0 - p0):Dot(e), (q1 - p0):Dot(e)
	local perp = (q0 - p0) - e * qb0 -- from line p to line q, square to both
	local lo, hi = math.max(pa0, qb0), math.min(pa1, qb1)
	if hi - lo < 0.05 or perp.Magnitude < 0.05 then
		Geo.triangle(parent, st, p0, q0, q1, n, thick, name, solid)
		Geo.triangle(parent, st, p0, q1, p1, n, thick, name, solid)
		return nil
	end
	local box = Geo.slab(parent, st, p0 + perp / 2 + e * ((lo + hi) / 2), e, n, hi - lo, perp.Magnitude, thick, name, solid)
	-- start end
	if qb0 > pa0 + 0.02 then
		Geo.rightWedge(parent, st, p0 + e * qb0, p0, q0, n, thick, name, solid)
	elseif pa0 > qb0 + 0.02 then
		Geo.rightWedge(parent, st, p0 + perp + e * pa0, q0, p0, n, thick, name, solid)
	end
	-- far end
	if pa1 > qb1 + 0.02 then
		Geo.rightWedge(parent, st, p0 + e * qb1, p1, q1, n, thick, name, solid)
	elseif qb1 > pa1 + 0.02 then
		Geo.rightWedge(parent, st, p0 + perp + e * pa1, q1, p1, n, thick, name, solid)
	end
	return box
end

local function parallel(a: Vector3, b: Vector3): boolean
	local la, lb = a.Magnitude, b.Magnitude
	if la < 1e-4 or lb < 1e-4 then
		return false
	end
	return (a / la):Dot(b / lb) > 0.999995
end

-- The road surface between two cross-sections: a, b = start section (left, right edge points on the
-- surface), c, d = end section (left, right). Returns the box when the quad became one (straights), else nil.
function Geo.quad(parent: Instance, st: Style, a: Vector3, b: Vector3, c: Vector3, d: Vector3, thick: number, name: string): BasePart?
	local n = (b - a):Cross(c - a)
	if n.Magnitude < 1e-6 then
		n = (d - c):Cross(c - a)
	end
	if n.Magnitude < 1e-6 then
		return nil
	end
	n = n.Unit
	if math.abs((d - a):Dot(n)) < 0.004 then
		-- planar: edges along the road parallel (turns), or the cross-sections parallel (tapers)
		if parallel(c - a, d - b) then
			return trapezoid(parent, st, a, c, b, d, n, thick, name, true)
		elseif parallel(b - a, d - c) then
			return trapezoid(parent, st, a, b, c, d, n, thick, name, true)
		end
		Geo.triangle(parent, st, a, b, d, n, thick, name, true)
		Geo.triangle(parent, st, a, d, c, n, thick, name, true)
		return nil
	end
	-- twisted: two triangles, each in its own plane, sharing the diagonal a-d
	local n1 = (b - a):Cross(d - a)
	local n2 = (d - a):Cross(c - a)
	Geo.triangle(parent, st, a, b, d, if n1.Magnitude > 1e-6 then n1.Unit else n, thick, name, true)
	Geo.triangle(parent, st, a, d, c, if n2.Magnitude > 1e-6 then n2.Unit else n, thick, name, true)
	return nil
end

-- Road paint on a part's face (lib.lua paintGui: canvas X = the part's X, canvas Y = its Z on Top / Bottom)
Geo.PAINT_TONE = 0.78 -- flat Frames read brighter than the PBR asphalt
function Geo.paintGui(part: BasePart, face: Enum.NormalId, maxDistance: number, pps: number?): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Name = "Paint"
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = pps or 2
	g.LightInfluence = 1
	g.MaxDistance = maxDistance
	g.Parent = part
	return g
end

-- a filled rectangle in the canvas, in Scale (x0, y0) .. (x1, y1)
function Geo.paintRect(g: SurfaceGui, x0: number, y0: number, x1: number, y1: number, color: Color3, tone: number?)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	local k = tone or Geo.PAINT_TONE
	f.BackgroundColor3 = Color3.new(color.R * k, color.G * k, color.B * k)
	f.Position = UDim2.fromScale(x0, y0)
	f.Size = UDim2.fromScale(x1 - x0, y1 - y0)
	f.Parent = g
end

return Geo
