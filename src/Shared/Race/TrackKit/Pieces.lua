--!strict
-- TrackKit/Pieces (sky agent, races local copy 2026-11-06): builders for the placed features (SPEC 4.2),
-- checkpoint gates, start / finish arches, grid marks, catch pads and the sky road ribbon.
-- Loops and wall rides are the city's (build/map/citystunts.lua loop() and bank(), ported to runtime code):
-- loop pieces sit square to the loop (no step at any joint) with a GuideAxis attribute for Arcade's loop
-- guide; walls are Stick bands named WallRide (Arcade's wall guide), tapered band by band at both ends.

local CollectionService = game:GetService("CollectionService")

local Geo = require(script.Parent:WaitForChild("Geo"))
local FeatureConfig = require(script.Parent.Parent:WaitForChild("FeatureConfig"))

local Pieces = {}

local Y = Vector3.yAxis
local S = Geo.S
local TAU = 2 * math.pi

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function tag(inst: Instance, t: string)
	CollectionService:AddTag(inst, t)
end

---------------------------------------------------------------------------------------------------------
-- HOOP: a ring standing at cf (LookVector = through), inner radius r; its HoopZone (tag RaceHoop, attribute
-- Radius) is what RaceFeatureController reads. floor (optional) = the world Y of the surface the ring stands in:
-- only the part of the ring above it is drawn (a road ring spans the whole road with its lower part under the
-- asphalt: user, "Rings on ground should be bigger and take up entire road"). A big ring gets more segments
-- (one per Hoop.SegmentLen studs of its circle, even, so cyan and white alternate).
---------------------------------------------------------------------------------------------------------
function Pieces.hoop(parent: Instance, f: any): Model
	local H = FeatureConfig.Hoop
	local r = math.max(f.r or H.Radius, 6) -- (small rings fit the downtown alleys)
	local m = model(parent, "Hoop")
	local tube = H.Tube
	local rc = r + tube / 2
	local n = math.max(H.Segments, math.ceil(TAU * rc / (H.SegmentLen or 7)))
	n += n % 2
	local segLen = 2 * rc * math.tan(math.pi / n) + 0.04
	local cyan, white = Geo.lensStyle(Geo.Cyan), Geo.lensStyle(Geo.LED)
	-- the surface in the ring's own frame (local Y), for an upright ring: segments wholly under it are not built
	local cutY = -math.huge
	if type(f.floor) == "number" then
		local up = f.cf.UpVector.Y
		cutY = (f.floor - f.cf.Position.Y) / (if math.abs(up) > 0.2 then up else 1)
	end
	for k = 0, n - 1 do
		local a = (k + 0.5) / n * TAU
		local y0, y1 = math.sin(a - math.pi / n) * rc, math.sin(a + math.pi / n) * rc
		if math.max(y0, y1) + tube / 2 > cutY then
			local cf = f.cf * CFrame.new(math.cos(a) * rc, math.sin(a) * rc, 0) * CFrame.Angles(0, 0, a + math.pi / 2)
			-- the lit segments 0.04 deeper: their front / back faces 0.02 proud of the white ones, so the overlapping joints
			-- never share a plane (2026-11-07: they flickered)
			local seg = Geo.part(m, if k % 2 == 0 then cyan else white, Vector3.new(segLen, tube, tube * 1.25 + (if k % 2 == 0 then 0.04 else 0)), cf, "Ring", false)
			seg:SetAttribute("Lit", k % 2 == 0) -- (RaceFeatureController's flash puts each segment back to its own colour)
		end
	end
	local z = Geo.zone(m, Vector3.new(2 * r, 2 * r, 2), f.cf, "HoopZone", "RaceHoop")
	z:SetAttribute("Radius", r)
	return m
end

---------------------------------------------------------------------------------------------------------
-- FLOAT: anti-gravity box (cf = box centre, LookVector = travel); FloatZone (tag RaceFloat, attribute Lift);
-- a frame of LED posts at both ends and slow motes drifting up inside
---------------------------------------------------------------------------------------------------------
function Pieces.float(parent: Instance, f: any): Model
	local m = model(parent, "Float")
	local size: Vector3 = f.size
	local z = Geo.zone(m, size, f.cf, "FloatZone", "RaceFloat")
	z:SetAttribute("Lift", f.lift or 0)
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "Motes"
	pe.Shape = Enum.ParticleEmitterShape.Box
	pe.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Rate = math.clamp(size.X * size.Z / 260, 8, 40)
	pe.Lifetime = NumberRange.new(2.5, 4)
	pe.Speed = NumberRange.new(4, 9)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.1) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 1) })
	pe.Color = ColorSequence.new(Geo.Cyan, Geo.LED)
	pe.LightEmission = 0.6
	pe.LockedToPart = false
	pe.Parent = z
	local post = Geo.lensStyle(Geo.Cyan)
	local hx, hy, hz = size.X / 2, size.Y / 2, size.Z / 2
	-- the posts stand on the ground when the zone floats over it (floor = the ground's world Y), else they span the box
	local bottom = -hy
	if type(f.floor) == "number" then
		bottom = math.min(-hy, f.floor - f.cf.Position.Y)
	end
	for _, zz in { -hz, hz } do
		for _, xx in { -hx, hx } do
			Geo.part(m, post, Vector3.new(0.8, hy - bottom, 0.8), f.cf * CFrame.new(xx, (hy + bottom) / 2, zz), "Post", false)
		end
		Geo.part(m, post, Vector3.new(size.X + 0.8, 0.8, 0.8), f.cf * CFrame.new(0, hy, zz), "Lintel", false)
	end
	return m
end

---------------------------------------------------------------------------------------------------------
-- BOOST: a pad on the surface (cf on the surface, LookVector = push), three chevrons; the plate is the
-- trigger (tag RaceBoost). The plate stands 0.01 .. 0.13 over the surface, the chevrons 0.11 .. 0.21: their
-- tops CHEVRON_GAP over the plate's (it was 0.03, at the edge of what z-fights: map/overlaps.lua's MinSep;
-- 2026-11-07, the user's "the ground just flashes its texture"), their bottoms 0.02 into it, so none floats.
---------------------------------------------------------------------------------------------------------
local CHEVRON_GAP = 0.08
function Pieces.boost(parent: Instance, f: any): Model
	local B = FeatureConfig.Boost
	local m = model(parent, "Boost")
	local size: Vector3 = f.size or Vector3.new(B.Width, 0.12, B.Length)
	local w, len = size.X, size.Z
	local plate = Geo.part(m, S.BoostPlate, Vector3.new(w, 0.12, len), f.cf * CFrame.new(0, 0.07, 0), "BoostPad", false)
	tag(plate, "RaceBoost")
	local chev = Geo.lensStyle(Geo.Cyan)
	local up = f.cf.UpVector
	local top = 0.13 + CHEVRON_GAP -- (a chevron's top face; Geo.beam lays the box under it, 0.1 thick)
	for k = 0, 2 do
		local tipZ = -len / 2 + 3 + k * (len - 6) / 3 -- local -Z is forward
		local tip = f.cf * Vector3.new(0, top, tipZ)
		for _, sx in { -1, 1 } do
			local tail = f.cf * Vector3.new(sx * w * 0.36, top, tipZ + w * 0.3)
			Geo.beam(m, chev, tail, tip, 1.3, 0.1, up, "Chevron", false, 1.3)
		end
	end
	return m
end

---------------------------------------------------------------------------------------------------------
-- LOOP (citystunts loop()): cf at the entry on the surface (LookVector = travel); the exit lane is shifted
-- `shift` to cf's right (side +1) or left (side -1). Pieces square to the loop + GuideAxis; rails.
---------------------------------------------------------------------------------------------------------
function Pieces.loop(parent: Instance, f: any): Model
	local m = model(parent, "Loop")
	local cf: CFrame = f.cf
	local R, W, shift, seg, side = f.r or 36, f.w or 28, f.shift or 34, f.seg or 60, f.side or 1
	local right, look, up0 = cf.RightVector * side, cf.LookVector, cf.UpVector
	local function P(phi: number): Vector3
		return cf.Position + right * (shift * (phi - math.sin(phi)) / TAU) + up0 * (R * (1 - math.cos(phi))) + look * (R * math.sin(phi))
	end
	local function nrm(phi: number): Vector3
		return (up0 * math.cos(phi) - look * math.sin(phi)).Unit
	end
	local railA, railB = Geo.lensStyle(Geo.LED), S.DarkMetal
	for k = 0, seg - 1 do
		local p0, p1 = (k / seg) * TAU, ((k + 1) / seg) * TAU
		local mid = (p0 + p1) / 2
		-- each road piece square to the loop: its joints run straight across and every face meets the next
		-- across the whole width (laid along the drifting line the joints left steps up to 0.33 at the edges)
		local chord = P(p1) - P(p0)
		local drift = chord:Dot(right)
		local run = chord - right * drift
		local up = nrm(mid)
		local across = run.Unit:Cross(up).Unit
		local piece = Geo.part(m, S.Road, Vector3.new(W * chord.Magnitude / run.Magnitude + math.abs(drift) + 0.06, 2, run.Magnitude + 0.6), CFrame.fromMatrix((P(p0) + P(p1)) / 2 - up, across, up, -run.Unit), "LoopSegment", true)
		piece:SetAttribute("GuideAxis", chord.Unit)
		tag(piece, "Stick")
		-- rails over every two pieces (half the parts of the city's; the chord over 12 degrees sags 0.2)
		if k % 2 == 0 then
			local p2 = math.min(((k + 2) / seg) * TAU, TAU)
			local chord2 = P(p2) - P(p0)
			local up2 = nrm(p1)
			local r = chord2.Unit:Cross(up2).Unit
			for _, s in { -1, 1 } do
				Geo.beam(m, if k % 4 == 0 then railA else railB, P(p0) + r * (s * (W / 2 + 0.6)) + up2 * 2.6, P(p2) + r * (s * (W / 2 + 0.6)) + up2 * 2.6, 1.2, 3.2, up2, "LoopRail", true, 0.6)
			end
		end
	end
	return m
end

---------------------------------------------------------------------------------------------------------
-- WALL (citystunts bank(), the highway profile): cf = road centre at the start, LookVector along the wall;
-- side +1 = on cf's right. A quarter pipe of radius R from the road edge (o0) into a vertical band up to H,
-- open top, each band starting / ending (i-1) * step in from the ends (a staircase taper). gap = { u0, u1 }
-- studs along with no road floor: there the two lowest bands are left out (ride the wall across).
-- The top is a ridge, not the city's flat cap (2026-11-06, user: "i just got stuck in the map on one of the courses"): a
-- car that shot up the wall and came down on a flat 5-stud cap lay on it with its wheels in the air (above the road and
-- inside the off-route corridor, so nothing sent it back); on a 45-degree ridge it slides off, back down the wall or over.
---------------------------------------------------------------------------------------------------------
function Pieces.wall(parent: Instance, f: any): Model
	local m = model(parent, "Wall")
	local cf: CFrame = f.cf
	local R, H, len, nq, step, o0 = f.R or 22, f.H or 34, f.len, f.nq or 7, f.step or 8, f.o0 or 20
	local thick = f.thick or 3
	local side = f.side or 1
	local pts = {}
	for k = 0, nq do
		local th = (math.pi / 2) * k / nq
		table.insert(pts, { R * math.sin(th), R * (1 - math.cos(th)) })
	end
	if H > R + 0.5 then
		table.insert(pts, { R, H })
	end
	local right, look, up0 = cf.RightVector * side, cf.LookVector, cf.UpVector
	local function P(d: number, h: number, u: number): Vector3
		return cf.Position + right * (o0 + d) + up0 * h + look * u
	end
	local gap = f.gap
	local vertStart = 0
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local s = (i - 1) * step
		if len - 2 * s < 6 then
			continue
		end
		if i == nq + 1 then
			vertStart = s
		end
		local td, th = b[1] - a[1], b[2] - a[2]
		local segLen = math.sqrt(td * td + th * th)
		local n = (right * -th + up0 * td).Unit
		local dm, hm = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
		local t = if i > nq + 1 then 1.2 else thick
		local spans = { { s, len - s } }
		if gap and i <= 2 then
			spans = { { s, math.max(s, gap[1]) }, { math.min(len - s, gap[2]), len - s } }
		end
		for _, sp in spans do
			if sp[2] - sp[1] > 2 then
				local band = Geo.beam(m, S.Wall, P(dm, hm, sp[1]), P(dm, hm, sp[2]), segLen + 0.3, t, n, "WallRide", true, 0)
				if band then
					tag(band, "Stick")
				end
			end
		end
	end
	-- backing behind the vertical band, a cap over it, a ridge on the cap (nothing can lie on top), an LED coping strip on
	-- the ridge's road side
	local u0, u1 = vertStart, len - vertStart
	if u1 - u0 > 6 then
		local backD = R + thick
		local bh = H + 1
		local um, ul = (u0 + u1) / 2, u1 - u0
		Geo.part(m, S.Back, Vector3.new(2, bh, ul), CFrame.fromMatrix(P(backD + 1, bh / 2 - 1, um), right, up0), "Backing", true)
		-- the cap starts 0.05 behind the riding face (2026-11-07: from exactly on it, its road-side face and the vertical band's
		-- top 0.35 shared one plane and flickered along the wall's top)
		local cw = backD + 2 - R - 0.05
		local capY = H + 0.4
		Geo.part(m, S.Back, Vector3.new(cw, 1.2, ul - 0.04), CFrame.fromMatrix(P(backD + 2 - cw / 2, capY, um), right, up0), "Cap", true)
		-- the ridge: two wedges from the cap's edges (d R and R + cw, its top H + 1) up to a peak cw / 2 high over its middle
		local half = cw / 2
		local top = capY + 0.6
		local along = up0:Cross(right)
		Geo.part(m, S.Back, Vector3.new(ul, half, half), CFrame.fromMatrix(P(R + half / 2, top + half / 2, um), along, up0, right), "CapRidge", true, "WedgePart")
		Geo.part(m, S.Back, Vector3.new(ul, half, half), CFrame.fromMatrix(P(R + half * 1.5, top + half / 2, um), -along, up0, -right), "CapRidge", true, "WedgePart")
		local slope = (right + up0).Unit
		local face = (up0 - right).Unit
		Geo.part(m, Geo.lensStyle(Geo.LED), Vector3.new(0.8, 0.14, ul - 0.6), CFrame.fromMatrix(P(R, top, um) + slope * 0.55 + face * 0.07, slope, face), "Coping", false)
		-- a thin guide line along the vertical face
		Geo.beam(m, Geo.lensStyle(Geo.LED), P(R - 0.06, (R + H) / 2, u0 + 4), P(R - 0.06, (R + H) / 2, u1 - 4), 0.9, 0.2, -right, "Guide", false)
	end
	return m
end

---------------------------------------------------------------------------------------------------------
-- RAMP: a kicker wedge (tag Ramp); cf = centre of the low edge on the surface, LookVector = up the slope
---------------------------------------------------------------------------------------------------------
function Pieces.ramp(parent: Instance, f: any): BasePart
	local cf: CFrame = f.cf
	local len, w, h = f.len, f.w, f.h
	local dir, up = cf.LookVector, cf.UpVector
	local center = cf.Position + dir * (len / 2) + up * (h / 2)
	local wedge = Geo.part(parent, S.Ramp, Vector3.new(w, h, len), CFrame.fromMatrix(center, up:Cross(dir), up, dir), "Ramp", true, "WedgePart")
	tag(wedge, "Ramp")
	if f.lip ~= false then
		local along = (dir * len + up * h).Unit
		local hi = cf.Position + dir * len + up * h
		local nrm = (up * len - dir * h).Unit
		local p = hi - along * 1.2 + nrm * 0.11
		Geo.part(parent, Geo.lensStyle(Geo.Red), Vector3.new(w - 1, 0.2, 1.6), CFrame.lookAt(p, p + along, nrm), "Lip", false)
	end
	return wedge
end

---------------------------------------------------------------------------------------------------------
-- ROAD: a flat slab from a to b (surface points), w wide, bank degrees (+ raises the right)
---------------------------------------------------------------------------------------------------------
function Pieces.road(parent: Instance, f: any): BasePart?
	local a: Vector3, b: Vector3 = f.a, f.b
	local d = b - a
	if d.Magnitude < 0.1 then
		return nil
	end
	local along = d.Unit
	local rh = along:Cross(Y)
	rh = if rh.Magnitude > 1e-4 then rh.Unit else Vector3.xAxis
	local n0 = rh:Cross(along).Unit
	local beta = math.rad(f.bank or 0)
	local up = n0 * math.cos(beta) - rh * math.sin(beta)
	local right = rh * math.cos(beta) + n0 * math.sin(beta)
	local w = f.w or 36
	local slab = Geo.slab(parent, S.Road, (a + b) / 2, along, up, d.Magnitude, w, 2, "Road", true)
	for _, sx in { -1, 1 } do
		local o = right * (sx * (w / 2 - 1.6)) + up * 0.06
		Geo.beam(parent, S.Line, a + o, b + o, 0.8, 0.12, up, "EdgeLine", false)
	end
	return slab
end

---------------------------------------------------------------------------------------------------------
-- PLATFORM: a flat slab; cf = centre of its TOP face, size = (X, thickness, Z). catch = a catch pad: a
-- checkpoint flag on it when it is big enough to be seen
---------------------------------------------------------------------------------------------------------
function Pieces.platform(parent: Instance, f: any): BasePart
	local size: Vector3 = f.size
	local T = if size.Y > 0 then size.Y else FeatureConfig.Catch.Thickness
	local cf: CFrame = f.cf
	local slab = Geo.part(parent, S.Pad, Vector3.new(size.X, T, size.Z), cf * CFrame.new(0, -T / 2, 0), if f.catch then "CatchPad" else "Platform", true)
	if f.catch and math.min(size.X, size.Z) >= 60 then
		-- an LED outline: each pad reads as its own platform, not as part of the road above (small fill pads go without)
		local edge = Geo.lensStyle(Geo.Cyan)
		local hx, hz = size.X / 2, size.Z / 2
		Geo.part(parent, edge, Vector3.new(size.X, 0.1, 0.8), cf * CFrame.new(0, 0.05, -hz + 0.4), "PadEdge", false)
		Geo.part(parent, edge, Vector3.new(size.X, 0.1, 0.8), cf * CFrame.new(0, 0.05, hz - 0.4), "PadEdge", false)
		Geo.part(parent, edge, Vector3.new(0.8, 0.1, size.Z - 1.6), cf * CFrame.new(-hx + 0.4, 0.05, 0), "PadEdge", false)
		Geo.part(parent, edge, Vector3.new(0.8, 0.1, size.Z - 1.6), cf * CFrame.new(hx - 0.4, 0.05, 0), "PadEdge", false)
	end
	if f.catch and size.X * size.Z >= 6400 then
		local pole = cf * CFrame.new(0, 8, 0)
		Geo.part(parent, S.Metal, Vector3.new(0.8, 16, 0.8), pole, "FlagPole", false)
		Geo.part(parent, Geo.lensStyle(Geo.Cyan), Vector3.new(6, 3.6, 0.3), cf * CFrame.new(3.4, 14, 0), "Flag", false)
	end
	return slab
end

---------------------------------------------------------------------------------------------------------
-- Checkpoint gate (visual only; the server checks the box by maths). Gate = an arch over the road; Hoop = a
-- ring standing in the box. cp.arch (optional, FeatureConfig.Gate) = what is drawn: { w = pylon to pylon,
-- x = its centre off cf along cf's RightVector, h = the beam's height, base = how far under cf the pylons start,
-- yl / yr = where the left / right pylon's foot is (height off cf: each stands on the ground under it, a banked
-- road, a kerb, a lower verge), none = nothing; a Hoop-style gate: r = the ring's radius, cy = its centre's height
-- over cf }; without it the arch spans the box (the box is often wider than the road: it counts cars on the
-- sidewalk / lawn too).
---------------------------------------------------------------------------------------------------------
function Pieces.gate(parent: Instance, cp: any, index: number): Model
	local m = model(parent, "Gate" .. index)
	local cf: CFrame = cp.cf
	local size: Vector3 = cp.size
	local arch = cp.arch
	if arch and arch.none then
		return m
	end
	if cp.style == "Hoop" then
		local r = if arch and arch.r then arch.r else math.max(math.min(size.X, size.Y) / 2 - 1.6, 10)
		local n, tube = 16, 1.4
		local rc = r + tube / 2
		local segLen = 2 * rc * math.tan(math.pi / n) + 0.04
		local c = cf * CFrame.new(0, if arch and arch.cy then arch.cy else r + 2, 0)
		local st = Geo.lensStyle(Geo.LED)
		for k = 0, n - 1 do
			local a = (k + 0.5) / n * TAU
			Geo.part(m, st, Vector3.new(segLen, tube, tube), c * CFrame.new(math.cos(a) * rc, math.sin(a) * rc, 0) * CFrame.Angles(0, 0, a + math.pi / 2), "Ring", false)
		end
		return m
	end
	local G = FeatureConfig.Gate
	local h = (arch and arch.h) or G.ArchHeight
	local base = (arch and arch.base) or 0
	local w = (arch and arch.w) or size.X
	local hw = w / 2
	local c0 = if arch and arch.x then cf * CFrame.new(arch.x, 0, 0) else cf
	for _, sx in { -1, 1 } do
		local foot = -base
		if arch then
			local f = if sx < 0 then arch.yl else arch.yr
			if type(f) == "number" then
				foot = f
			end
		end
		-- 1.64 wide and 0.04 deeper (2026-11-07): a sky gate's pylon stands flush outside the road's edge down to the slab's
		-- underside, where a barrier's road-side face and its underside are; at 1.6 / the slab's depth those faces shared planes
		-- and flickered
		Geo.part(m, S.Metal, Vector3.new(1.64, h - foot + 0.04, 1.6), c0 * CFrame.new(sx * hw, (h + foot) / 2 - 0.02, 0), "Pylon", false)
	end
	Geo.part(m, S.Metal, Vector3.new(w + 1.6, 2, 1.6), c0 * CFrame.new(0, h, 0), "Beam", false)
	-- LED strips on both faces of the beam
	for _, sz in { -1, 1 } do
		Geo.part(m, Geo.lensStyle(Geo.LED), Vector3.new(w - 2, 0.6, 0.2), c0 * CFrame.new(0, h, sz * 0.9), "Strip", false)
	end
	return m
end

-- a checker pattern on one face of a part (rows x cols squares)
local function checker(part: BasePart, face: Enum.NormalId, rows: number, cols: number, maxDist: number)
	local g = Geo.paintGui(part, face, maxDist, 4)
	g.LightInfluence = 0.6
	local dark, light = Color3.fromRGB(26, 28, 32), Color3.fromRGB(236, 240, 246)
	for rr = 0, rows - 1 do
		for cc = 0, cols - 1 do
			Geo.paintRect(g, cc / cols, rr / rows, (cc + 1) / cols, (rr + 1) / rows, if (rr + cc) % 2 == 0 then light else dark, 1)
		end
	end
end

---------------------------------------------------------------------------------------------------------
-- Start / finish arch: cf = the line on the road surface (LookVector = race direction), width = the road's.
-- kind "start" | "finish" | "startfinish". A checkered band on the beam and on the road; four start lamps
-- (StartLight1..4, dark lenses with a disabled PointLight each) face the grid on start arches. yl / yr (optional):
-- the left / right pylon's foot height off cf (each stands on the ground under it).
---------------------------------------------------------------------------------------------------------
function Pieces.arch(parent: Instance, cf: CFrame, width: number, kind: string, yl: number?, yr: number?): Model
	local m = model(parent, if kind == "finish" then "FinishArch" else "StartArch")
	local h, hw = 34, width / 2 + 2
	for _, sx in { -1, 1 } do
		local foot = (if sx < 0 then yl else yr) or 0
		Geo.part(m, S.Metal, Vector3.new(3.2, h - foot, 3.2), cf * CFrame.new(sx * hw, (h + foot) / 2, 0), "Pylon", false)
		local cap = Geo.part(m, Geo.lensStyle(Geo.LED), Vector3.new(3.4, 0.8, 3.4), cf * CFrame.new(sx * hw, h + 4.3, 0), "PylonLight", false)
		local pl = Instance.new("PointLight")
		pl.Color, pl.Range, pl.Brightness, pl.Shadows = Geo.LED, 50, 1.4, false
		pl.Parent = cap
	end
	local beam = Geo.part(m, S.DarkMetal, Vector3.new(2 * hw + 3.2, 4, 3.2), cf * CFrame.new(0, h + 2, 0), "Beam", false)
	checker(beam, Enum.NormalId.Front, 2, math.max(8, math.floor(width / 3)), 900)
	checker(beam, Enum.NormalId.Back, 2, math.max(8, math.floor(width / 3)), 900)
	local line = Geo.part(m, S.Line, Vector3.new(width - 1, 0.08, 4), cf * CFrame.new(0, 0.05, 0), "Line", false)
	checker(line, Enum.NormalId.Top, 20, 2, 600)
	if kind ~= "finish" then
		-- lamps on the side of the beam the grid sees (+Z = behind the line)
		for k = 1, 4 do
			local lamp = Geo.part(m, Geo.lensStyle(Color3.fromRGB(70, 20, 22)), Vector3.new(2.4, 2.4, 0.6), cf * CFrame.new((k - 2.5) * 4.2, h - 2.2, 1.9), "StartLight" .. k, false)
			local pl = Instance.new("PointLight")
			pl.Color, pl.Range, pl.Brightness, pl.Shadows, pl.Enabled = Geo.Red, 24, 2, false, false
			pl.Parent = lamp
		end
	end
	return m
end

-- grid slots: a white "U" (open at the back) round each slot (cf = where a car stands, LookVector = race
-- direction)
function Pieces.grid(parent: Instance, grid: { CFrame })
	local m = model(parent, "Grid")
	local w, l = 9, 18
	for _, cf in grid do
		for _, sx in { -1, 1 } do
			Geo.part(m, S.Line, Vector3.new(0.6, 0.08, l), cf * CFrame.new(sx * w / 2, 0.05, 0), "Slot", false)
		end
		Geo.part(m, S.Line, Vector3.new(w + 0.6, 0.08, 0.6), cf * CFrame.new(0, 0.05, -l / 2), "Slot", false)
	end
end

---------------------------------------------------------------------------------------------------------
-- The sky road: the spine's road quads (Geo.quad: exact, no joint steps), white edge lines, barriers where
-- the chain asks for them, a dashed centre line on straight boxes
---------------------------------------------------------------------------------------------------------
Pieces.ROAD_THICK = 3
-- a twisted quad (two triangles folded along a diagonal) folding more than this is laid as 2..4 strips side by side
-- (2026-11-07: a steep climbing turn's own twist; Spine.FOLD keeps the rest under 3 degrees)
Pieces.FOLD_SPLIT = math.rad(3.5)

local function strips(a: Vector3, b: Vector3, c: Vector3, d: Vector3, up: Vector3): number
	local n = (b - a):Cross(c - a)
	if n.Magnitude < 1e-6 or math.abs((d - a):Dot(n.Unit)) < 0.004 then
		return 1
	end
	local n1, n2 = (b - a):Cross(d - a), (d - a):Cross(c - a)
	if n1.Magnitude < 1e-6 or n2.Magnitude < 1e-6 then
		return 1
	end
	n1, n2 = n1.Unit, n2.Unit
	if n1:Dot(up) < 0 then
		n1 = -n1
	end
	if n2:Dot(up) < 0 then
		n2 = -n2
	end
	local fold = math.acos(math.clamp(n1:Dot(n2), -1, 1))
	return math.clamp(math.ceil(fold / Pieces.FOLD_SPLIT), 1, 4)
end

function Pieces.ribbon(parent: Instance, sp: any)
	local road = model(parent, "Road")
	local lines = model(parent, "Lines")
	local rails = model(parent, "Barriers")
	local T = Pieces.ROAD_THICK
	local st = sp.stations
	for i = 1, #st - 1 do
		local a, b = st[i], st[i + 1]
		if b.q ~= "road" then
			continue
		end
		local A, B = a.p - a.r * (a.w / 2), a.p + a.r * (a.w / 2)
		local C, D = b.p - b.r * (b.w / 2), b.p + b.r * (b.w / 2)
		local up = (a.u + b.u).Unit
		local k = strips(A, B, C, D, up)
		local box: BasePart? = nil
		if k == 1 then
			box = Geo.quad(road, S.Road, A, B, C, D, T, "Road")
		else
			for j = 0, k - 1 do
				Geo.quad(road, S.Road, A:Lerp(B, j / k), A:Lerp(B, (j + 1) / k), C:Lerp(D, j / k), C:Lerp(D, (j + 1) / k), T, "Road")
			end
		end
		-- edge lines 1.2 in from each edge, just over the surface (visual only: wheels never touch them); a side with a
		-- barrier has the barrier for its edge instead
		if not b.bl then
			Geo.beam(lines, S.Line, A + a.r * 1.6 + a.u * 0.06, C + b.r * 1.6 + b.u * 0.06, 0.8, 0.12, up, "EdgeLine", false)
		end
		if not b.br then
			Geo.beam(lines, S.Line, B - a.r * 1.6 + a.u * 0.06, D - b.r * 1.6 + b.u * 0.06, 0.8, 0.12, up, "EdgeLine", false)
		end
		-- low barriers (solid), outside the edge, from the slab's underside to 2.8 over the road
		if b.bl then
			-- (0.04 deeper than the slab since 2026-11-07: its underside and the road's shared one plane and flickered)
			Geo.beam(rails, S.Barrier, A - a.r * 0.75 + a.u * 2.8, C - b.r * 0.75 + b.u * 2.8, 1.5, 2.8 + T + 0.04, up, "Barrier", true, 0)
		end
		if b.br then
			Geo.beam(rails, S.Barrier, B + a.r * 0.75 + a.u * 2.8, D + b.r * 0.75 + b.u * 2.8, 1.5, 2.8 + T + 0.04, up, "Barrier", true, 0)
		end
		-- dashed centre line on long straight boxes (Frames on the box's top face: no parts)
		if box and box.Size.Z >= 40 and (box.Size.X - a.w) ^ 2 < 0.01 then
			local g = Geo.paintGui(box, Enum.NormalId.Top, 700, 2)
			local len = box.Size.Z
			local period, dash = 24, 12
			local nD = math.floor((len - 8) / period)
			local start = (len - (nD * period - (period - dash))) / 2
			local hw = 0.4 / box.Size.X
			for k = 0, nD - 1 do
				local z0 = (start + k * period) / len
				Geo.paintRect(g, 0.5 - hw, z0, 0.5 + hw, z0 + dash / len, Color3.fromRGB(214, 220, 228))
			end
		end
	end
	return road
end

return Pieces
