-- map-expansion/72_district_NH.lua (contract Z1b, 2026-11-23, REVISED for contract Z1c the same day:
-- contracts/Z1c_bowline_relief.md): everything of Neon Harbor's south-west, BOWLINE, that is not a road, now ON ITS
-- GROUND: the same district and street plan as the flat Bowline built this morning, with real height (THE BLUFF, Broadway
-- passing under THE CHANDLER BRIDGE, THE CHANDLER RAMP, THE BASIN, THE MARKET sunk to -12, THE QUARTERDECK raised to +6) and
-- its buildings at the game's scale (contract F4's rule: Pack x0.62+, the city kit's "harbor" look). Its roads are chains of
-- the layout's block "CONTRACT Z1c" (layouts/west_z1c.lua: copy it over layouts/west.lua first, the built one kept as
-- pre/Z1c/layouts/west.lua), laid AT THEIR HEIGHTS by the standing 40_roads.lua; this builds round them from W.Z1c (one
-- source: tools/z1c_roads.py, z1c_blocks.py, z1c_fill.py made it, tools/z1c_check.py and z1c_network.luau checked it).
-- Region "west" only. The run order and the undo order, with the traps: reports/Z1c.md. The file before this revision:
-- pre/Z1c/72_district_NH.lua (contract Z1b's, which built the flat Bowline from the old grid).
-- IT WORKS FROM THE PLACE AS IT STANDS: the flat Bowline built. Its own record is ServerStorage.MXRemoved.DistrictNHZ1c
-- (the flat Bowline's things, so "undo" puts the flat Bowline back); the flat build's record MXRemoved.DistrictNH (the old
-- grid's things) is never touched here.
--   "dry"     what "clear" would move (the flat Bowline's 45 road folders, its buildings and land folders, its stop signs),
--             what else stands in the district's footprints (each listed: "clear" refuses while any stands, unless
--             _G.MX_Z1cForce = true), the catalogue designs and the kit apply needs, and THE BUDGET as it will measure it:
--             within 1,024 of every point of a 128 grid over the district and round it, the parts and lights standing now,
--             less the flat Bowline's own, plus the revision's (its roads by 40_roads' own rule, everything apply lays).
--   "clear"   BEFORE the roads: the flat Bowline MOVED to ServerStorage.MXRemoved.DistrictNHZ1c (attribute MXParent:
--             where each stood; the lights it held counted onto the record: FlatLights), yielding every 25.
--   "terrain" after "clear", BEFORE the roads: THE DISTRICT's OWN GROUND, every voxel column inside the seams written from
--             the layout's W.height (which asks W.Z1c.groundAt first: the decks' beds, the sidewalks', every lot at its
--             terrace's level, the walls' and banks' steps, the market's ramp), y -28 .. 40; the ground as it stood (the
--             flat Bowline's) kept first as one TerrainRegion, MXRemoved.DistrictNHZ1c.Ground ("undo" pastes it back).
--             Tile by tile, yielding.
--   "roads"   the 43 chains at their heights (40_roads.lua "apply" one chain at a time; each waited for).
--   "apply"   AFTER the roads, 60_world "net" for the west (and the rural region's "net" again: the trap) and 45_signals
--             for the west: THE BUDGET measured in the place first (now: the new roads standing, the flat Bowline gone),
--             what fits laid (over it, dropped in order, each within 1,024 of the circle that is over: the courts' and
--             yards' trees, then a kit building's part cap 75 -> 62 -> 52, then the optional buildings, then the smallest,
--             last the gardens' and the square's trees and benches: every drop listed); the sidewalks
--             (climbing with their streets, the bridge's walks with parapets), the retaining walls (a Model per run in
--             Map.MXBuildings.DistrictNH: the ride-wall pass measures each), THE CHANDLER BRIDGE's abutments, the pavings
--             (car parks, the market, THE QUARTERDECK), the bays, THE MARKET's ramp, the buildings (Pack: 57_fill's
--             catalogue by L.realBuilding, lights out; the kit's: Kit.build, look "harbor"), the trees, the benches, THE
--             CAPSTAN, the stop signs at the district's own junctions (city2/45_signals.lua, prefix MXWT_). NO NEW LIGHT.
--   "bays"    the bays painted again on the pavings alone (when "apply" says the rays did not see its pavings in time).
--   "check"   read only, after "apply" (and ride walls, breakables): every chain laid, nothing of this builder on a new
--             deck at its height, no terrain at or over a new deck, THE BRIDGE (18+ clear over Broadway, its abutments
--             solid), every wall standing and solid, props crashable and on the ground, buildings neither floating nor sunk,
--             every building at its proper scale (Pack x0.62+, the kit's at x1 with its 7.5 door), BROADWAY's five gates
--             over their box decks with nothing over them, the lights of the district no more than the flat's, the most
--             within 1,024 (12,500 parts, 165 lights).
--   "undo"    this builder's folders and the 43 new road folders gone, everything in MXRemoved.DistrictNHZ1c put back where
--             it stood (the flat Bowline as it was laid), its ground pasted back. Then the layout back
--             (pre/Z1c/layouts/west.lua over layouts/west.lua) and the network: reports/Z1c.md.
local C, mode = ...
assert(C.region == "west", "72_district_NH.lua builds Neon Harbor: _G.MX_REGION = \"west\" first")
local MODES = { dry = true, clear = true, terrain = true, roads = true, apply = true, bays = true, check = true, undo = true }
assert(MODES[mode], "mode: dry | clear | terrain | roads | apply | bays | check | undo")
local W = C.world()
local ZC = assert(W.Z1c, "this west layout has no contract Z1c block: copy layouts/west_z1c.lua over layouts/west.lua first")
local L = C.lib()
local map = C.map
local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local V3 = Vector3.new
local RGB = Color3.fromRGB
local MAT = Enum.Material
local NAME = "DistrictNH" -- Map.MXBuildings.DistrictNH / Map.MXLand.DistrictNH (the flat Bowline's, then the revision's)
local REC = "DistrictNHZ1c" -- what "clear" takes of the flat Bowline
local ROOT = "MXWest"
local BUDGET, LIGHTS_CAP, MARGIN = 12500, 165, 60
local out = {}
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end
local function n0(v: number): string
	return string.format("%.0f", v)
end
local function breathe(k: number, every: number)
	if k % every == 0 then task.wait() end
end
local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end
local inD = ZC.inDistrict
local function posOf(inst: Instance): Vector3?
	if inst:IsA("BasePart") then return inst.Position end
	if inst:IsA("Model") then return inst:GetPivot().Position end
	return nil
end
local MINE = {}
for _, n in ZC.chains do MINE[n] = true end
local FLATC = {}
for _, n in ZC.flat do FLATC[n] = true end

----------------------------------------------------------------------------------------------------------------------------
-- THE NEW DECKS' QUADS (40_roads' sections: lib's L.sections, the trims as it lays them), for the checks
----------------------------------------------------------------------------------------------------------------------------
local function deckQuads(ch: any): { any }
	local pts = {}
	for i, p in ch.pts do pts[i] = V3(p.X, 0, p.Z) end
	local n = #pts
	if ch.trim0 then pts[1] += (pts[2] - pts[1]).Unit * ch.trim0 end
	if ch.trim1 then pts[n] += (pts[n - 1] - pts[n]).Unit * ch.trim1 end
	local secs = L.sections(pts, nil, false)
	local q = {}
	for i = 1, n - 1 do
		local w1 = if ch.widths then ch.widths[i] else ch.width
		local w2 = if ch.widths then ch.widths[i + 1] else ch.width
		local hw = math.max(w1, w2) / 2
		local quad: any = { L.secPoint(secs[i], -hw), L.secPoint(secs[i], hw), L.secPoint(secs[i + 1], hw), L.secPoint(secs[i + 1], -hw) }
		quad.y1, quad.y2, quad.chain = ch.pts[i].Y, ch.pts[i + 1].Y, ch.name
		table.insert(q, quad)
	end
	return q
end
local function quadTop(q: any, p: Vector3): number
	local a, b = (q[1] + q[2]) / 2, (q[3] + q[4]) / 2
	local d = b - a
	local t = if d.Magnitude > 1e-6 then math.clamp((p - a):Dot(d) / d:Dot(d), 0, 1) else 0
	return q.y1 + (q.y2 - q.y1) * t + W.TOP
end
local function inQuad(q: { Vector3 }, p: Vector3, margin: number): boolean
	local area = 0
	for k = 1, 4 do
		local a, b = q[k], q[k % 4 + 1]
		area += a.X * b.Z - b.X * a.Z
	end
	local o = if area >= 0 then 1 else -1
	for k = 1, 4 do
		local a, b = q[k], q[k % 4 + 1]
		local e = b - a
		local l = e.Magnitude
		if l > 1e-6 and o * (e.X * (p.Z - a.Z) - e.Z * (p.X - a.X)) / l < margin then return false end
	end
	return true
end
local function newQuads(): { any }
	local q = {}
	for _, ch in W.Chains do
		if MINE[ch.name] then
			for _, x in deckQuads(ch) do table.insert(q, x) end
		end
	end
	return q
end

----------------------------------------------------------------------------------------------------------------------------
-- WHAT GOES: the flat Bowline (its road folders, its two folders, its stop signs); what else stands in the district
----------------------------------------------------------------------------------------------------------------------------
local function plan(): any
	local P = { roads = {}, folders = {}, other = {}, flatLights = 0 }
	local roads = map:FindFirstChild("Roads")
	local root = roads and roads:FindFirstChild(ROOT)
	for _, n in ZC.flat do
		local f = root and root:FindFirstChild(n)
		if f then table.insert(P.roads, f) end
	end
	local bld = map:FindFirstChild("MXBuildings")
	local land = map:FindFirstChild("MXLand")
	for _, f in { bld and bld:FindFirstChild(NAME), land and land:FindFirstChild(NAME), land and land:FindFirstChild("StopSignsNHT"),
		land and land:FindFirstChild("SignalsNHT") } do
		if f then table.insert(P.folders, f) end
	end
	-- (is it the flat Bowline? its buildings carry the attribute Z1b; this revision's Z1c)
	P.flatBuilt = false
	P.revBuilt = false
	local db = bld and bld:FindFirstChild(NAME)
	for _, m in (if db then db:GetChildren() else {}) do
		if m:GetAttribute("Z1b") then P.flatBuilt = true end
		if m:GetAttribute("Z1c") then P.revBuilt = true end
	end
	for _, f in P.roads do
		local _, ls = C.count(f)
		P.flatLights += ls
	end
	for _, f in P.folders do
		local _, ls = C.count(f)
		P.flatLights += ls
	end
	-- anything else standing in the district's footprints (20 in from its seams' middle lines: the seam streets' own
	-- decks, lamps, sidewalks and signals stand on that edge): every part under Map but the known folders
	local known = { [NAME] = true, StopSignsNHT = true, SignalsNHT = true, SignalsNH = true, StopSignsNH = true }
	local inner = function(p: Vector3): boolean
		if not inD(p.X, p.Z) then return false end
		for _, d in { V3(20, 0, 0), V3(-20, 0, 0), V3(0, 0, 20), V3(0, 0, -20) } do
			if not inD(p.X + d.X, p.Z + d.Z) then return false end
		end
		return true
	end
	local standing = {}
	for _, ch in W.Chains do standing[ch.name] = true end
	local k = 0
	for _, top in { bld, land } do
		for _, f in (if top then top:GetChildren() else {}) do
			if known[f.Name] then continue end
			for _, d in f:GetDescendants() do
				k += 1
				breathe(k, 5000)
				if d:IsA("BasePart") and inner(d.Position) then
					table.insert(P.other, d:GetFullName())
				end
			end
		end
	end
	for _, f in (if root then root:GetChildren() else {}) do
		if standing[f.Name] or FLATC[f.Name] then continue end
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") and inner(d.Position) then
				table.insert(P.other, d:GetFullName())
				break
			end
		end
	end
	return P
end

----------------------------------------------------------------------------------------------------------------------------
-- THE CATALOGUE (57_fill.lua's pack), THE KIT (78_citykit.lua), Bowline's look
----------------------------------------------------------------------------------------------------------------------------
local function proto(name: string): Instance?
	local BL = SS:FindFirstChild("MapProps") and SS.MapProps:FindFirstChild("Buildings")
	if not BL then return nil end
	return (BL:FindFirstChild("Pack") and BL.Pack:FindFirstChild(name)) or (BL:FindFirstChild("Prefab") and BL.Prefab:FindFirstChild(name))
end
local Kit = nil
local function cityKit(): any
	if Kit == nil then
		local ok, K = pcall(C.run, "78_citykit.lua", "lib")
		Kit = if ok and type(K) == "table" then K else false
	end
	return Kit
end
local LOOK = { walls = {}, trim = RGB(ZC.look.trim[1], ZC.look.trim[2], ZC.look.trim[3]) }
for _, c in ZC.look.walls do table.insert(LOOK.walls, RGB(c[1], c[2], c[3])) end
local function dress(m: Model, rr: Random)
	local wall = LOOK.walls[rr:NextInteger(1, #LOOK.walls)]
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Material ~= MAT.Glass and d.Material ~= MAT.Neon then
			local nm = string.lower(d.Name)
			if string.find(nm, "wall", 1, true) then
				local k = rr:NextNumber(-0.03, 0.03)
				d.Color = Color3.new(math.clamp(wall.R + k, 0, 1), math.clamp(wall.G + k, 0, 1), math.clamp(wall.B + k, 0, 1))
			elseif string.find(nm, "trim", 1, true) or string.find(nm, "divider", 1, true) or string.find(nm, "cap", 1, true) then
				d.Color = LOOK.trim
			end
		end
	end
end
local function kitSpec(b: any, cap: number?): any
	return { name = b.id, look = "harbor", w = b.kw, d = b.kd, storeys = b.storeys, seed = b.seed, scale = 1, maxParts = cap or b.maxParts }
end

----------------------------------------------------------------------------------------------------------------------------
-- PIECES: a right-angled wedge (one WedgePart), a triangle on its three corners' plane (lib's two wedges), a sidewalk piece
-- climbing with its street (Sea Fan's walkPiece3), a retaining wall piece (a box + a wedge for a sloped top)
----------------------------------------------------------------------------------------------------------------------------
local function rightWedge(pc: Vector3, a: Vector3, b: Vector3, top: number, thick: number, props: any, parent: Instance): BasePart?
	local ya, zb = flat(a - pc), flat(pc - b)
	if ya.Magnitude < 0.05 or zb.Magnitude < 0.05 then return nil end
	local Y, Zv = ya.Unit, zb.Unit
	local X = Y:Cross(Zv)
	local mid = (flat(a) + flat(b)) / 2
	local p = table.clone(props)
	p.Size = V3(thick, ya.Magnitude, zb.Magnitude)
	p.CFrame = CFrame.fromMatrix(V3(mid.X, top - thick / 2, mid.Z), X, Y, Zv)
	p.Parent = parent
	return L.part(p, "WedgePart")
end
local function tri3(a: Vector3, b: Vector3, c: Vector3, thick: number, props: any, parent: Instance): number
	local pr = table.clone(props)
	pr.Parent = parent
	return #L.triangle(a, b, c, thick, pr)
end
-- a sidewalk piece (kerb k0 k1, inner l1 l0, flat) with its top at its two ends (h0 at k0 / l0, h1 at k1 / l1): where its
-- inner side runs parallel to the kerb one box climbing from h0 to h1 along the kerb (its top a plane, level across) and at
-- most two right-angled wedges, each level at its end's height; else two triangles through the corners' heights. (Z1c: a
-- CLIMBING piece whose inner side starts or ends more than 0.5 along from its kerb's ends is two triangles too: a box's
-- level-across top would put its inner corners at other heights than its neighbours' and leave a step at a corner.)
local function walkPiece3(q: { Vector3 }, h0: number, h1: number, thick: number, props: any, parent: Instance): number
	local k0, k1, l1, l0 = q[1], q[2], q[3], q[4]
	local function P(p: Vector3, y: number): Vector3
		return V3(p.X, y, p.Z)
	end
	local function two(): number
		return tri3(P(k0, h0), P(k1, h1), P(l1, h1), thick, props, parent) + tri3(P(k0, h0), P(l1, h1), P(l0, h0), thick, props, parent)
	end
	local Lk = (k1 - k0).Magnitude
	if Lk < 0.1 then return tri3(P(k0, h0), P(l1, h1), P(l0, h0), thick, props, parent) end
	local t = (k1 - k0).Unit
	local nrm = V3(-t.Z, 0, t.X)
	if (l0 - k0):Dot(nrm) < 0 then nrm = -nrm end
	local w0, w1 = (l0 - k0):Dot(nrm), (l1 - k0):Dot(nrm)
	if math.abs(w0 - w1) > 0.05 or w0 < 0.5 then return two() end
	local w = (w0 + w1) / 2
	local u0, u1 = (l0 - k0):Dot(t), (l1 - k0):Dot(t)
	if math.abs(h1 - h0) >= 0.01 and (math.abs(u0) > 0.5 or math.abs(u1 - Lk) > 0.5) then return two() end
	local a, b = math.max(0, u0), math.min(Lk, u1)
	if b - a <= 0.05 then return two() end
	local pa, pb = k0 + t * a + nrm * (w / 2), k0 + t * b + nrm * (w / 2)
	local ya, yb = h0 + (h1 - h0) * (a / Lk), h0 + (h1 - h0) * (b / Lk)
	L.beam(P(pa, ya), P(pb, yb), w, thick, Vector3.yAxis, C.with(props, { Parent = parent }), 0)
	local n = 1
	local function rw(pc: Vector3, x: Vector3, y: Vector3, top: number)
		if rightWedge(pc, x, y, top, thick, props, parent) then n += 1 end
	end
	if u0 > 0.05 then rw(k0 + t * u0, k0, l0, h0) elseif u0 < -0.05 then rw(k0 + nrm * w, k0, l0, h0) end
	if u1 < Lk - 0.05 then rw(k0 + t * u1, k1, l1, h1) elseif u1 > Lk + 0.05 then rw(k1 + nrm * w, k1, l1, h1) end
	return n
end
-- a vertical wall piece along a -> b, `thick` on the side of n (or centred on the line), its foot at `bottom`, its top
-- top0 at a and top1 at b: a box up to the lower top and a wedge for the slope over it (its right angle at the high end's
-- foot: WedgePart's local -Y +Z)
local function wallPiece(ax: number, az: number, bx: number, bz: number, nx: number, nz: number, thick: number, bottom: number, top0: number, top1: number,
	centred: boolean, props: any, parent: Instance): number
	local a, b = V3(ax, 0, az), V3(bx, 0, bz)
	local along = b - a
	local len = along.Magnitude
	if len < 0.05 then return 0 end
	local t = along.Unit
	local n = V3(nx, 0, nz).Unit
	local mid = (a + b) / 2 + (if centred then Vector3.zero else n * (thick / 2))
	local lo, hi = math.min(top0, top1), math.max(top0, top1)
	if lo - bottom < 0.05 then return 0 end
	local p = table.clone(props)
	local cy = (bottom + lo) / 2
	p.Size = V3(thick, lo - bottom, len + 0.02)
	p.CFrame = CFrame.lookAt(V3(mid.X, cy, mid.Z), V3(mid.X, cy, mid.Z) + t)
	p.Parent = parent
	L.part(p)
	if hi - lo <= 0.05 then return 1 end
	local toHigh = if top1 > top0 then t else -t
	local c = V3(mid.X, (lo + hi) / 2, mid.Z)
	local q = table.clone(props)
	q.Size = V3(thick, hi - lo, len)
	q.CFrame = CFrame.lookAt(c, c - toHigh)
	q.Parent = parent
	L.part(q, "WedgePart")
	return 2
end
local WOOD = RGB(124, 92, 64)
local function bench(cf: CFrame, folder: Instance)
	local m = Instance.new("Model")
	m.Name = "Bench"
	m:SetAttribute("MX", true)
	L.part({ Name = "Seat", Size = V3(5, 0.4, 1.6), CFrame = cf * CFrame.new(0, 1.6, 0), Material = MAT.WoodPlanks, Color = WOOD, CanCollide = true, CastShadow = false, Parent = m })
	L.part({ Name = "Back", Size = V3(5, 1.4, 0.3), CFrame = cf * CFrame.new(0, 2.7, 0.75), Material = MAT.WoodPlanks, Color = WOOD, CastShadow = false, Parent = m })
	L.part({ Name = "Legs", Size = V3(4.4, 1.5, 1.2), CFrame = cf * CFrame.new(0, 0.65, 0), Material = MAT.Metal, Color = RGB(52, 54, 58), CanCollide = false, CastShadow = false, Parent = m })
	m.WorldPivot = cf
	m.Parent = folder
end
local CORNERS = { V3(1, 1, 1), V3(-1, 1, 1), V3(1, -1, 1), V3(1, 1, -1), V3(-1, -1, 1), V3(-1, 1, -1), V3(1, -1, -1), V3(-1, -1, -1) }
local function lowestOf(parts: { BasePart }): Vector3?
	local best: Vector3? = nil
	for _, p in parts do
		local h = p.Size / 2
		for _, c in CORNERS do
			local w = p.CFrame:PointToWorldSpace(h * c)
			if not best or w.Y < (best :: Vector3).Y then best = w end
		end
	end
	return best
end
local function footParts(m: Instance): { BasePart }
	local trunk, all = {}, {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(all, d)
			if d.Name == "Trunk" then table.insert(trunk, d) end
		end
	end
	return if #trunk > 0 then trunk else all
end

----------------------------------------------------------------------------------------------------------------------------
-- THE BUDGET: the workspace's parts and lights binned in cells of 64 over the west (once); the sums within 1,024 of the
-- points of a 128 grid over the district's box and 1,024 round it
----------------------------------------------------------------------------------------------------------------------------
local CELL = 64
local function boxOfDistrict(): (number, number, number, number)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for i = 1, #ZC.seam, 2 do
		x0, x1 = math.min(x0, ZC.seam[i]), math.max(x1, ZC.seam[i])
		z0, z1 = math.min(z0, ZC.seam[i + 1]), math.max(z1, ZC.seam[i + 1])
	end
	return x0, x1, z0, z1
end
local function binsOf(roots: { Instance }, skip: { [Instance]: boolean }?): ({ [number]: { number } })
	local bins = {}
	local k = 0
	local function addAt(pos: Vector3, light: boolean)
		if pos.X < -17500 or pos.X > -9500 or pos.Z < -5200 or pos.Z > 2600 then return end
		local key = (math.floor(pos.X / CELL) + 1000) * 4000 + (math.floor(pos.Z / CELL) + 1000)
		local e = bins[key]
		if not e then
			e = { 0, 0 }
			bins[key] = e
		end
		if light then e[2] += 1 else e[1] += 1 end
	end
	for _, r in roots do
		for _, d in r:GetDescendants() do
			k += 1
			breathe(k, 20000)
			if skip and skip[d] then continue end
			if d:IsA("BasePart") then
				if d ~= workspace.Terrain then addAt(d.Position, false) end
			elseif d:IsA("Light") then
				local h = d.Parent
				local pos = if h and h:IsA("BasePart") then h.Position elseif h and h:IsA("Attachment") then h.WorldPosition else nil
				if pos then addAt(pos, true) end
			end
		end
	end
	return bins
end
local function gridPoints(): { Vector3 }
	local x0, x1, z0, z1 = boxOfDistrict()
	local pts = {}
	for x = x0 - 1024, x1 + 1024, 128 do
		for z = z0 - 1024, z1 + 1024, 128 do table.insert(pts, V3(x, 0, z)) end
	end
	return pts
end
-- the sums within 1,024 of p (parts, lights)
local function sumAt(bins: any, p: Vector3): (number, number)
	local np, nl = 0, 0
	local gx0, gz0 = math.floor((p.X - 1024) / CELL), math.floor((p.Z - 1024) / CELL)
	local gx1, gz1 = math.floor((p.X + 1024) / CELL), math.floor((p.Z + 1024) / CELL)
	for gx = gx0, gx1 do
		local cx = (gx + 0.5) * CELL
		for gz = gz0, gz1 do
			local e = bins[(gx + 1000) * 4000 + (gz + 1000)]
			if e then
				local cz = (gz + 0.5) * CELL
				if (cx - p.X) ^ 2 + (cz - p.Z) ^ 2 <= 1024 * 1024 then
					np += e[1]
					nl += e[2]
				end
			end
		end
	end
	return np, nl
end
-- WHAT APPLY LAYS (its pieces' places and part counts: the same shapes it lays): { x, z, parts, kind, ref }
local function walkCount(wk: any): number
	if wk[13] == "b" then return 1 end
	local k0, k1, l1, l0 = V3(wk[1], 0, wk[2]), V3(wk[3], 0, wk[4]), V3(wk[5], 0, wk[6]), V3(wk[7], 0, wk[8])
	local Lk = (k1 - k0).Magnitude
	if Lk < 0.1 then return 2 end
	local t = (k1 - k0).Unit
	local nrm = V3(-t.Z, 0, t.X)
	if (l0 - k0):Dot(nrm) < 0 then nrm = -nrm end
	local w0, w1 = (l0 - k0):Dot(nrm), (l1 - k0):Dot(nrm)
	if math.abs(w0 - w1) > 0.05 or w0 < 0.5 then return 4 end
	local u0, u1 = (l0 - k0):Dot(t), (l1 - k0):Dot(t)
	-- (walkPiece3's rule: a climbing piece with its inner side's ends 0.5+ along from its kerb's is two triangles)
	if math.abs(wk[10] - wk[9]) >= 0.01 and (math.abs(u0) > 0.5 or math.abs(u1 - Lk) > 0.5) then return 4 end
	return 1 + (if math.abs(u0) > 0.05 then 1 else 0) + (if math.abs(u1 - Lk) > 0.05 then 1 else 0)
end
-- a building's parts: the Pack design's own count, the kit's Kit.estimate at its cap (cached)
local PARTS_CACHE = {}
local function buildingParts(b: any, cap: number?): number
	local key = b.id .. "|" .. tostring(cap or b.maxParts)
	if PARTS_CACHE[key] then return PARTS_CACHE[key] end
	local n = b.parts
	if b.kind == "Pack" then
		local pr = proto(b.model)
		if pr then
			n = 0
			for _, d in pr:GetDescendants() do
				if d:IsA("BasePart") then n += 1 end
			end
		end
	else
		local K = cityKit()
		if K then
			local ok, est = pcall(K.estimate, kitSpec(b, cap))
			if ok and type(est) == "number" then n = est end
		end
	end
	PARTS_CACHE[key] = n
	return n
end
local function plannedItems(caps: { [string]: number }, dropped: { [string]: boolean }): { any }
	local items = {}
	for i, wk in ZC.walks do
		table.insert(items, { (wk[1] + wk[5]) / 2, (wk[2] + wk[6]) / 2, walkCount(wk), "walk", i })
	end
	for i, w in ZC.walls do
		table.insert(items, { (w[1] + w[3]) / 2, (w[2] + w[4]) / 2, if math.abs(w[9] - w[10]) > 0.05 then 2 else 1, "wall", i })
	end
	for i, a in ZC.abutments do table.insert(items, { (a[1] + a[3]) / 2, (a[2] + a[4]) / 2, 1, "abutment", i }) end
	for i, p in ZC.parapets do table.insert(items, { (p[1] + p[3]) / 2, (p[2] + p[4]) / 2, 1, "parapet", i }) end
	local R = ZC.ramp
	table.insert(items, { R.x + R.dx * R.len / 2, R.z + R.dz * R.len / 2, 3 * (#R.profile / 2 - 1), "ramp", 1 })
	for i, pv in ZC.pavings do
		for k = 1, #pv.tris, 6 do
			table.insert(items, { (pv.tris[k] + pv.tris[k + 2] + pv.tris[k + 4]) / 3, (pv.tris[k + 1] + pv.tris[k + 3] + pv.tris[k + 5]) / 3, 2, "paving", i })
		end
	end
	for i, b in ZC.buildings do
		if dropped["b" .. i] then continue end
		table.insert(items, { b.x, b.z, buildingParts(b, caps[b.id]), "building", i })
	end
	for i = 1, #ZC.trees, 4 do
		if not dropped["t" .. i] then table.insert(items, { ZC.trees[i], ZC.trees[i + 1], 3, "tree", i }) end
	end
	for i, bn in ZC.benches do
		if not dropped["n" .. i] then table.insert(items, { bn[1], bn[2], 3, "bench", i }) end
	end
	table.insert(items, { ZC.capstan.x, ZC.capstan.z, 12, "capstan", 1 })
	return items
end
local function binItems(items: { any }): any
	local bins = {}
	for _, it in items do
		local key = (math.floor(it[1] / CELL) + 1000) * 4000 + (math.floor(it[2] / CELL) + 1000)
		local e = bins[key]
		if not e then
			e = { 0, 0 }
			bins[key] = e
		end
		e[1] += it[3]
	end
	return bins
end
-- the flat Bowline's own parts and lights (what "clear" takes), binned: from the place while it stands
local function flatRoots(P: any): { Instance }
	local r = {}
	for _, f in P.roads do table.insert(r, f) end
	for _, f in P.folders do table.insert(r, f) end
	return r
end
-- the block whose lot holds (x, z) (the layout made each block's outline lists px / pz for its ground)
local function blockAt(x: number, z: number): any
	for _, b in ZC.blocks do
		local px, pz = b.px, b.pz
		if px then
			local ins, n = false, #px
			for i = 1, n do
				local j = i % n + 1
				if (pz[i] > z) ~= (pz[j] > z) and x < px[i] + (px[j] - px[i]) * (z - pz[i]) / (pz[j] - pz[i]) then ins = not ins end
			end
			if ins then return b end
		end
	end
	return nil
end
-- fit what apply lays into the room the place leaves (12,500 - MARGIN less what stands now, per circle): the drops
local function fitBudget(now: any, pts: { Vector3 }): ({ [string]: number }, { [string]: boolean }, { string }, number, Vector3)
	local caps, dropped, log = {}, {}, {}
	-- (what stands now does not change while this decides: its sums once)
	local nowAt = {}
	for i, p in pts do
		nowAt[i] = (sumAt(now, p))
		breathe(i, 200)
	end
	for _ = 1, 600 do
		local items = plannedItems(caps, dropped)
		local bins = binItems(items)
		local worst, wp = -math.huge, nil
		for i, p in pts do
			local add = sumAt(bins, p)
			local over = nowAt[i] + add - (BUDGET - MARGIN)
			if over > worst then worst, wp = over, p end
		end
		if worst <= 0 then return caps, dropped, log, worst, wp end
		-- the cheapest thing to give up within 1,024 of the worst point, in order
		local function nearIt(it: any): boolean
			return (it[1] - wp.X) ^ 2 + (it[2] - wp.Z) ^ 2 <= 1024 * 1024
		end
		-- (1) the courts' and yards' trees (court props), (2) a kit building's part cap, (3) the optional buildings, then the
		-- smallest, (4) last: the gardens' and the square's trees and benches
		local done = false
		local function dropProp(courtsOnly: boolean): boolean
			for _, kind in { "tree", "bench" } do
				for _, it in items do
					if it[4] == kind and nearIt(it) then
						local b = blockAt(it[1], it[2])
						local court = b ~= nil and (b.kind == "court" or b.kind == "yard")
						if court == courtsOnly then
							local key = (if kind == "bench" then "n" else "t") .. it[5]
							dropped[key] = true
							table.insert(log, ("%s at (%s, %s) left out (%s; the circle at (%s, %s) %s over)"):format(kind, n0(it[1]), n0(it[2]),
								if b then b.kind .. " " .. b.id else "?", n0(wp.X), n0(wp.Z), n0(worst)))
							return true
						end
					end
				end
			end
			return false
		end
		done = dropProp(true)
		if not done then
			for _, step in { 62, 52 } do
				for _, it in items do
					if it[4] == "building" and nearIt(it) then
						local b = ZC.buildings[it[5]]
						if b.kind == "Kit" and (caps[b.id] or b.maxParts) > step then
							caps[b.id] = step
							table.insert(log, ("%s: the kit's part cap %d (the circle at (%s, %s) %s over)"):format(b.id, step, n0(wp.X), n0(wp.Z), n0(worst)))
							done = true
							break
						end
					end
				end
				if done then break end
			end
		end
		if not done then
			-- (the optional tier first: the plan's buildings beyond the flat Bowline's own parts; then the smallest)
			local best, bi = math.huge, nil
			for _, it in items do
				if it[4] == "building" and nearIt(it) then
					local b = ZC.buildings[it[5]]
					local area = b.w * b.d + (if b.opt == 1 then 0 else 1e7)
					if area < best then best, bi = area, it[5] end
				end
			end
			if bi then
				dropped["b" .. bi] = true
				local b = ZC.buildings[bi]
				table.insert(log, ("%s left out (%s in the circle at (%s, %s), %s over)"):format(b.id, if b.opt == 1 then "an optional building" else "the smallest building",
					n0(wp.X), n0(wp.Z), n0(worst)))
			elseif not dropProp(false) then
				table.insert(log, ("NOTHING LEFT TO DROP: the circle at (%s, %s) stays %s over"):format(n0(wp.X), n0(wp.Z), n0(worst)))
				return caps, dropped, log, worst, wp
			end
		end
		task.wait()
	end
	return caps, dropped, log, math.huge, V3()
end

----------------------------------------------------------------------------------------------------------------------------
-- THE BAYS: lines painted on the pavings (L.paintLine: a Frame in a SurfaceGui "Paint" on the part its ray finds). Rays do
-- not see parts made in the same step: it waits until a ray finds the first bay's paving (20 s at most), clearing the
-- pavings' old paint first (so a second run never paints twice)
----------------------------------------------------------------------------------------------------------------------------
local function paintBays(): (number, string?)
	local land = map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild(NAME)
	local pav = land and land:FindFirstChild("Pavings")
	if not pav then return 0, "no pavings stand (\"apply\" first)" end
	if #ZC.bays < 5 then return 0, nil end
	local probe = RaycastParams.new()
	probe.FilterType = Enum.RaycastFilterType.Include
	probe.FilterDescendantsInstances = { pav }
	local x, z, y = (ZC.bays[1] + ZC.bays[3]) / 2, (ZC.bays[2] + ZC.bays[4]) / 2, ZC.bays[5]
	local t0 = os.clock()
	while not workspace:Raycast(V3(x, y + 1.2, z), V3(0, -2.6, 0), probe) do
		if os.clock() - t0 > 20 then return 0, "the rays did not see the pavings within 20 s: run \"bays\" as its own step" end
		task.wait(0.2)
	end
	for _, d in pav:GetDescendants() do
		if d:IsA("SurfaceGui") and d.Name == "Paint" then d:Destroy() end
	end
	local n = 0
	for i = 1, #ZC.bays, 5 do
		if L.paintLine(V3(ZC.bays[i], ZC.bays[i + 4], ZC.bays[i + 1]), V3(ZC.bays[i + 2], ZC.bays[i + 4], ZC.bays[i + 3]), 0.5, L.C.LineWhite, { up = Vector3.yAxis }) > 0 then
			n += 1
		end
		breathe((i + 4) // 5, 50) -- (i steps by 5: every 50th bay)
	end
	return n, nil
end
if mode == "bays" then
	local n, why = paintBays()
	say("bays painted: %s of %s%s", n0(n), n0(#ZC.bays / 5), if why then " (" .. why .. ")" else "")
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "dry"
----------------------------------------------------------------------------------------------------------------------------
if mode == "dry" then
	local P = plan()
	local rp = 0
	for _, f in P.roads do rp += #f:GetDescendants() end
	say("DRY RUN (Bowline revised, contract Z1c): nothing written")
	say("the place: the flat Bowline %s, the revision %s", if P.flatBuilt then "STANDS" else "not found", if P.revBuilt then "STANDS (run \"undo\" first)" else "not built")
	say("to move: %s of the flat's %s road folders (%s instances), %s folders (its buildings, its land, its stop signs), %s lights in all",
		n0(#P.roads), n0(#ZC.flat), n0(rp), n0(#P.folders), n0(P.flatLights))
	if #P.other > 0 then
		say("STOP: %s unplanned parts stand in the district's footprints (\"clear\" refuses: look at each; _G.MX_Z1cForce = true to go on):", n0(#P.other))
		for i, s in P.other do
			if i <= 40 then say("  %s", s) end
		end
	else
		say("unplanned things in the district's footprints: none")
	end
	local missing = {}
	for _, b in ZC.buildings do
		if b.kind == "Pack" and not proto(b.model) then table.insert(missing, b.id .. " (" .. b.model .. ")") end
	end
	local K = cityKit()
	say("to lay: %s chains at their heights (Map.Roads.%s), %s sidewalk pieces, %s wall pieces, %s abutments, %s pavings, %s bays, the market's ramp, %s buildings (%s Pack missing: %s; the kit %s), %s trees, %s benches, the capstan",
		n0(#ZC.chains), ROOT, n0(#ZC.walks), n0(#ZC.walls), n0(#ZC.abutments), n0(#ZC.pavings), n0(#ZC.bays / 5), n0(#ZC.buildings), n0(#missing),
		table.concat(missing, " "), if K then "found" else "MISSING (78_citykit.lua: the kit's buildings would be left out)", n0(#ZC.trees / 4), n0(#ZC.benches))
	-- THE BUDGET as "apply" will measure it: now - the flat Bowline + the revision (its roads by 40_roads' rule, its lamps)
	local flatSkip = {}
	for _, r in flatRoots(P) do
		flatSkip[r] = true
		for _, d in r:GetDescendants() do flatSkip[d] = true end
	end
	local now = binsOf({ workspace }, flatSkip)
	local roadItems = {}
	for _, ch in W.Chains do
		if not MINE[ch.name] then continue end
		local pts = {}
		for i, p in ch.pts do pts[i] = V3(p.X, 0, p.Z) end
		local secs = L.sections(pts, nil, false)
		local along = 0
		for i = 1, #pts - 1 do
			local box = L.isBox(secs[i], secs[i + 1])
			local mid = (pts[i] + pts[i + 1]) / 2
			table.insert(roadItems, { mid.X, mid.Z, if box then 1 else 4, "deck", i })
			along += (pts[i + 1] - pts[i]).Magnitude
		end
		-- (its lamps, roughly: 40_roads' one a lampStep, 3 parts each, spread along it; "apply" measures them standing)
		local nl = math.floor(along / (ch.lampStep or 300))
		for k = 1, nl do
			local s, acc = (k - 0.5) * along / nl, 0
			for i = 1, #pts - 1 do
				local l = (pts[i + 1] - pts[i]).Magnitude
				if acc + l >= s then
					local p = pts[i]:Lerp(pts[i + 1], (s - acc) / math.max(l, 1e-6))
					table.insert(roadItems, { p.X, p.Z, 3, "lamp", k })
					break
				end
				acc += l
			end
		end
	end
	local rbins = binItems(roadItems)
	local items = plannedItems({}, {})
	local pbins = binItems(items)
	local worst, wp, wl, wlp = -math.huge, nil, -math.huge, nil
	for _, p in gridPoints() do
		local np, nl = sumAt(now, p)
		local tot = np + sumAt(rbins, p) + sumAt(pbins, p)
		if tot > worst then worst, wp = tot, p end
		if nl > wl then wl, wlp = nl, p end
	end
	say("THE BUDGET (forecast): the most within 1,024 after the revision %s parts at (%s, %s) (the cap %s; apply keeps %s of margin and drops what does not fit); its roads' lamps and lights as the flat's (no light added by apply); the most lights within 1,024 without the flat's lamps %s at (%s, %s) (+ the new roads' 64 or so)",
		n0(worst), n0(wp.X), n0(wp.Z), n0(BUDGET), n0(MARGIN), n0(wl), n0(wlp.X), n0(wlp.Z))
	local laid = 0
	local root = map.Roads:FindFirstChild(ROOT)
	for _, n in ZC.chains do
		if root and root:FindFirstChild(n) then laid += 1 end
	end
	say("chains of these names standing now: %s of %s (the flat Bowline's Broadway WDiagT1..5 share their names: \"clear\" takes them, \"roads\" lays them again, the same decks)", n0(laid), n0(#ZC.chains))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "clear"
----------------------------------------------------------------------------------------------------------------------------
if mode == "clear" then
	local P = plan()
	if #P.other > 0 and not _G.MX_Z1cForce then
		return ("not cleared: %s unplanned parts stand in the district's footprints (run \"dry\" to see them; _G.MX_Z1cForce = true to go on)"):format(n0(#P.other))
	end
	if P.revBuilt then return "not cleared: the revision stands already (\"undo\" first)" end
	local rec = C.removed(REC)
	rec:SetAttribute("FlatLights", (rec:GetAttribute("FlatLights") or 0) + P.flatLights)
	C.waypoint("Before Bowline (Z1c) clear")
	local k = 0
	for _, list in { P.roads, P.folders } do
		for _, inst in list do
			C.takeOut(inst, REC)
			k += 1
			breathe(k, 25)
		end
	end
	C.waypoint("Bowline (Z1c) clear")
	say("moved to ServerStorage.MXRemoved.%s: %s road folders of the flat Bowline, %s folders (its buildings, land, stop signs): %s in all; its lights counted: %s",
		REC, n0(#P.roads), n0(#P.folders), n0(k), n0(P.flatLights))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "terrain": every column inside the seams from W.height (the district's own ground first), the ground before kept once
----------------------------------------------------------------------------------------------------------------------------
local Y0, Y1 = -28, 40 -- (the market's floor -12.2, the walls' feet to -13.4; the embankment's top 22.6, the bluff's lots 19.3)
local function seamBox(): (number, number, number, number)
	local x0, x1, z0, z1 = boxOfDistrict()
	return 4 * math.floor((x0 - 8) / 4), 4 * math.ceil((x1 + 8) / 4), 4 * math.floor((z0 - 8) / 4), 4 * math.ceil((z1 + 8) / 4)
end
if mode == "terrain" then
	local T = workspace.Terrain
	local x0, x1, z0, z1 = seamBox()
	local rec = C.removed(REC)
	if not rec:FindFirstChild("Ground") then
		local copy = T:CopyRegion(Region3int16.new(Vector3int16.new(x0 // 4, Y0 // 4, z0 // 4), Vector3int16.new(x1 // 4 - 1, Y1 // 4 - 1, z1 // 4 - 1)))
		copy.Name = "Ground"
		copy:SetAttribute("Corner", V3(x0 // 4, Y0 // 4, z0 // 4))
		copy.Parent = rec
		say("the ground before kept: MXRemoved.%s.Ground (x %s .. %s, z %s .. %s, y %s .. %s)", REC, n0(x0), n0(x1), n0(z0), n0(z1), n0(Y0), n0(Y1))
	else
		say("the ground before was kept by an earlier run (left as it is)")
	end
	local MATS = { Pavement = MAT.Pavement, Ground = MAT.Ground, Grass = MAT.Grass, Sand = MAT.Sand, Cobblestone = MAT.Cobblestone, Asphalt = MAT.Asphalt, Rock = MAT.Rock }
	local cols, tiles, lo, hi = 0, 0, math.huge, -math.huge
	for tx = x0, x1 - 1, 256 do
		for tz = z0, z1 - 1, 256 do
			local ax1, az1 = math.min(tx + 256, x1), math.min(tz + 256, z1)
			local region = Region3.new(V3(tx, Y0, tz), V3(ax1, Y1, az1))
			local v = T:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
			local mats, occs, liq = v.SolidMaterial, v.SolidOccupancy, v.LiquidOccupancy
			local nx, nz = (ax1 - tx) / 4, (az1 - tz) / 4
			local ny = (Y1 - Y0) / 4
			local any = false
			for i = 1, nx do
				local x = tx + 4 * i - 2
				for k = 1, nz do
					local z = tz + 4 * k - 2
					if inD(x, z) then
						local h, m = W.height(x, z)
						lo, hi = math.min(lo, h), math.max(hi, h)
						for j = 1, ny do
							local yc = Y0 + 4 * j - 2
							local o = math.clamp((h - yc) / 4, 0, 1)
							mats[i][j][k] = if o > 0 then (MATS[m] or MAT.Pavement) else MAT.Air
							occs[i][j][k] = o
							liq[i][j][k] = 0
						end
						cols += 1
						any = true
					end
				end
			end
			if any then
				T:WriteVoxelChannels(region, 4, { SolidMaterial = mats, SolidOccupancy = occs, LiquidOccupancy = liq })
				tiles += 1
			end
			task.wait()
		end
	end
	say("ground written: %s columns in %s tiles (inside the seams; outside them each tile's columns written back as they were), from %.1f to %.1f",
		n0(cols), n0(tiles), lo, hi)
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "roads": 40_roads.lua one chain at a time (its own background job, waited for)
----------------------------------------------------------------------------------------------------------------------------
if mode == "roads" then
	local fails = {}
	for _, n in ZC.chains do
		C.run("40_roads.lua", "apply", n)
		local st = _G.MX_Roads
		local t0 = os.clock()
		while st and not st.finished and os.clock() - t0 < 300 do task.wait(0.2) end
		if not st or not st.finished or st.err then table.insert(fails, n .. ": " .. tostring(st and st.err or "not finished")) end
	end
	say("laid: %s chains (40_roads.lua \"apply\" each, at their heights); failed: %s", n0(#ZC.chains), if #fails == 0 then "none" else table.concat(fails, "; "))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "apply"
----------------------------------------------------------------------------------------------------------------------------
if mode == "apply" then
	local P = plan()
	if P.flatBuilt or #P.roads > 0 then
		-- (Broadway's five chains share their names with the flat's: a flat road folder of another name must be gone)
		local left = 0
		for _, f in P.roads do
			if not MINE[f.Name] then left += 1 end
		end
		if P.flatBuilt or left > 0 then
			return ("not applied: the flat Bowline still stands (%s of its own road folders, its buildings %s): run \"clear\" first"):format(n0(left), tostring(P.flatBuilt))
		end
	end
	if P.revBuilt then return "not applied: the revision stands already (\"undo\" first)" end
	local missingRoads = {}
	for _, n in ZC.chains do
		if not (map.Roads:FindFirstChild(ROOT) and map.Roads[ROOT]:FindFirstChild(n)) then table.insert(missingRoads, n) end
	end
	if #missingRoads > 0 then return "not applied: the new roads are not laid (\"roads\" first): " .. table.concat(missingRoads, " ") end
	-- THE BUDGET in the place: what stands now (the new roads in, the flat gone) and what this lays; over: the drops
	local now = binsOf({ workspace })
	local caps, dropped, log, worst, wp = fitBudget(now, gridPoints())
	C.waypoint("Before Bowline (Z1c) apply")
	local B = L.folder(L.folder(map, "MXBuildings"), NAME, true)
	local LAND = L.folder(L.folder(map, "MXLand"), NAME, true)
	local fails = {}
	local function try(what: string, f: () -> ())
		local ok, err = pcall(f)
		if not ok then table.insert(fails, what .. ": " .. tostring(err)) end
	end
	local rng = Random.new(72074)
	local counts = { walk = 0, deep = 0, bridge = 0, parapet = 0, walls = 0, wallParts = 0, abut = 0, pave = 0, bays = 0, ramp = 0, trees = 0, benches = 0, capstan = 0 }
	local PAVE = { Name = "Sidewalk", Material = MAT.Cobblestone, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk, CastShadow = false,
		CanTouch = false, Anchored = true, Tags = { "PerfNoRoadShadow" } }

	-- SIDEWALKS: every ring piece at its street's heights (0.8 over it, level across), the thickened ones down to their
	-- lot's ground, Broadway's walks under the bridge, Chandler's on it
	try("sidewalks", function()
		local f = L.folder(LAND, "Sidewalks")
		for i, wk in ZC.walks do
			local q = { V3(wk[1], 0, wk[2]), V3(wk[3], 0, wk[4]), V3(wk[5], 0, wk[6]), V3(wk[7], 0, wk[8]) }
			counts.walk += walkPiece3(q, wk[9], wk[10], wk[11], PAVE, f)
			if wk[13] == "d" then counts.deep += 1 elseif wk[13] == "b" then counts.bridge += 1 end
			breathe(i, 40)
		end
	end)

	-- THE CHANDLER BRIDGE: its walks' parapets, its two abutments (solid: their faces on Broadway's walks' outer edges, up
	-- to the deck's underside)
	try("the bridge", function()
		local f = L.model(B, "ChandlerBridge")
		f:SetAttribute("MX", true)
		f:SetAttribute("Z1c", "the Chandler bridge")
		for _, p in ZC.parapets do
			local a, b = V3(p[1], 0, p[2]), V3(p[3], 0, p[4])
			local d = (b - a).Unit
			local out = V3(-d.Z, 0, d.X)
			-- (outward: away from the bridge's middle line)
			local mid = (a + b) / 2
			if (mid - V3(ZC.bridge.x, 0, ZC.bridge.z)):Dot(out) < 0 then out = -out end
			local a2, b2 = a + out * (-p[7] / 2), b + out * (-p[7] / 2)
			L.beam(V3(a2.X, p[5], a2.Z), V3(b2.X, p[5], b2.Z), p[7], p[6], Vector3.yAxis, { Name = "Parapet", Material = MAT.Concrete, MaterialVariant = L.MV.Concrete,
				Color = RGB(214, 206, 192), CastShadow = false, CanTouch = false, Parent = f }, 0)
			counts.parapet += 1
		end
		local col = RGB(ZC.look.abutment[1], ZC.look.abutment[2], ZC.look.abutment[3])
		for _, a in ZC.abutments do
			wallPiece(a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9], a[9], false, { Name = "Abutment", Material = MAT.Slate, Color = col,
				CanCollide = true, CanTouch = false, Anchored = true, CastShadow = true }, f)
			counts.abut += 1
		end
	end)

	-- THE RETAINING WALLS: a Model per run (Map.MXBuildings.DistrictNH: the ride-wall pass measures each as a building)
	try("walls", function()
		local runs = {}
		local col = RGB(ZC.look.wall[1], ZC.look.wall[2], ZC.look.wall[3])
		for i, w in ZC.walls do
			local run = runs[w[11]]
			if not run then
				run = L.model(B, ("Wall_%s_%03d"):format(w[13], w[11]))
				run:SetAttribute("MX", true)
				run:SetAttribute("Z1c", "retaining wall")
				runs[w[11]] = run
				counts.walls += 1
			end
			counts.wallParts += wallPiece(w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8], w[9], w[10], w[12] == 1,
				{ Name = "RetainingWall", Material = MAT.Sandstone, Color = col, CanCollide = true, CanTouch = false, Anchored = true, CastShadow = true }, run)
			breathe(i, 40)
		end
	end)

	-- PAVINGS: the car parks' and the market's asphalt, the Quarterdeck's granite (1.8 thick, their top at their level + 0.6)
	try("pavings", function()
		local f = L.folder(LAND, "Pavings")
		local KINDP = {
			carpark = { Name = "CarPark", Material = MAT.Asphalt, Color = RGB(58, 60, 64) },
			market = { Name = "Market", Material = MAT.Asphalt, Color = RGB(66, 62, 60) },
			square = { Name = "Quarterdeck", Material = MAT.Granite, Color = RGB(196, 182, 160) },
		}
		for i, pv in ZC.pavings do
			local props = table.clone(KINDP[pv.kind] or KINDP.carpark)
			props.CastShadow = false
			props.CanTouch = false
			props.Tags = { "PerfNoRoadShadow" }
			for k = 1, #pv.tris, 6 do
				local a, b, c = V3(pv.tris[k], pv.top, pv.tris[k + 1]), V3(pv.tris[k + 2], pv.top, pv.tris[k + 3]), V3(pv.tris[k + 4], pv.top, pv.tris[k + 5])
				counts.pave += tri3(a, b, c, 1.8, props, f)
			end
			breathe(i, 2)
		end
	end)

	-- THE MARKET's ramp: concrete pieces 20 wide from the sidewalk's top down to the court's paving, a wall each side from the
	-- court's floor to 1 over the ramp
	try("the market's ramp", function()
		local R = ZC.ramp
		local m = L.model(B, "MarketRamp")
		m:SetAttribute("MX", true)
		m:SetAttribute("Z1c", "the market's ramp")
		local d = V3(R.dx, 0, R.dz).Unit
		local side = V3(-d.Z, 0, d.X)
		local s0 = V3(R.x, 0, R.z)
		local pr = R.profile
		local floor = pr[#pr]
		for i = 1, #pr - 2, 2 do
			local a = s0 + d * pr[i] + V3(0, pr[i + 1], 0)
			local b = s0 + d * pr[i + 2] + V3(0, pr[i + 3], 0)
			L.beam(a, b, R.w, 2, Vector3.yAxis, { Name = "Ramp", Material = MAT.Concrete, Color = RGB(150, 146, 140), CanTouch = false, Anchored = true, Parent = m }, 0.02)
			counts.ramp += 1
			for _, sg in { -1, 1 } do
				local off = side * sg * (R.w / 2 + R.side / 2)
				local q0, q1 = flat(a) + off, flat(b) + off
				local h0, h1 = floor - 1.2 - 0.6, math.max(pr[i + 1], pr[i + 3]) + 1
				local mid = (q0 + q1) / 2
				L.part({ Name = "RampWall", Material = MAT.Sandstone, Color = RGB(ZC.look.wall[1], ZC.look.wall[2], ZC.look.wall[3]), CanTouch = false, Anchored = true,
					Parent = m, Size = V3(R.side, h1 - h0, (q1 - q0).Magnitude + 0.2), CFrame = CFrame.lookAt(V3(mid.X, (h0 + h1) / 2, mid.Z), V3(q1.X, (h0 + h1) / 2, q1.Z)) })
				counts.ramp += 1
			end
		end
	end)

	-- BUILDINGS: each on its terrace's ground, its front to its street; the Pack's by L.realBuilding (lights out, Bowline's
	-- colours), the kit's by Kit.build (look "harbor", its seed, its part cap)
	local kit = C.city2("55_buildings.lua", "kit")
	local K = cityKit()
	local stood, notBuilt, lightsOut, kitParts = 0, {}, 0, 0
	try("buildings", function()
		for i, b in ZC.buildings do
			if dropped["b" .. i] then
				table.insert(notBuilt, b.id .. " (left out: the budget)")
				continue
			end
			local f = V3(b.fx, 0, b.fz).Unit
			local u = V3(-f.Z, 0, f.X)
			local m
			local door = 0
			if b.kind == "Pack" then
				local pr = proto(b.model)
				if not pr then
					table.insert(notBuilt, b.id .. " (" .. b.model .. " missing)")
					continue
				end
				local rr = Random.new(i * 7919 + 74)
				m = L.realBuilding(pr, V3(b.x, b.base - kit.SINK, b.z), f, b.scale, B, rr, 0.1)
				for _, x in m:GetDescendants() do
					if x:IsA("Light") then
						x:Destroy()
						lightsOut += 1
					end
				end
				dress(m, rr)
				door = 10 * b.scale -- (the Pack's doors 10 .. 10.7 at x1)
			else
				if not K then
					table.insert(notBuilt, b.id .. " (the city kit, 78_citykit.lua, is not there)")
					continue
				end
				local km, info = K.build(kitSpec(b, caps[b.id]))
				km:PivotTo(CFrame.fromMatrix(V3(b.x, b.base, b.z), u, Vector3.yAxis, -f))
				km.Parent = B
				m = km
				door = (info and info.door) or 7.5
				kitParts += (info and info.parts) or 0
			end
			m.Name = b.id
			m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(b.x, b.z, u.X, u.Z, b.w / 2, b.d / 2))
			m:SetAttribute("Kind", b.kind)
			m:SetAttribute("Scale", b.scale)
			m:SetAttribute("Door", door)
			m:SetAttribute("Base", b.base)
			m:SetAttribute("Fronts", b.fronts == 1)
			m:SetAttribute("Style", "Bowline")
			m:SetAttribute("Block", b.block)
			m:SetAttribute("MX", true)
			m:SetAttribute("Z1c", b.id)
			if b.kind == "Pack" then m:SetAttribute("Model", b.model) else m:SetAttribute("Look", "harbor") end
			stood += 1
			breathe(i, 3)
		end
	end)

	-- TREES (57_fill's Fall trees on their lot's ground, given by the layout: no ray at a part laid in this run), BENCHES,
	-- THE CAPSTAN on the Quarterdeck
	try("trees", function()
		local FALL = SS.MapProps:FindFirstChild("Fall")
		local f = L.folder(LAND, "Trees")
		for i = 1, #ZC.trees, 4 do
			if dropped["t" .. i] then continue end
			local pr = FALL and FALL:FindFirstChild(ZC.trees[i + 3])
			if pr then
				local sc = rng:NextNumber(0.95, 1.2)
				local g = ZC.trees[i + 2]
				local tree = L.place(pr, V3(ZC.trees[i], g - (L.EMBED[pr.Name] or 0.5) * sc, ZC.trees[i + 1]), rng:NextNumber(0, math.pi * 2), sc, f)
				local low = lowestOf(footParts(tree))
				if low then tree:PivotTo(tree:GetPivot() + V3(0, (g - 0.4) - low.Y, 0)) end
				local base = L.C.Fall[rng:NextInteger(1, #L.C.Fall)]
				for _, d in tree:GetDescendants() do
					if d:IsA("BasePart") then
						d.CastShadow = false
						if d.Name == "Foliage" then d.Color = base end
					end
				end
				tree:SetAttribute("MX", true)
				counts.trees += 1
			end
			breathe((i + 3) // 4, 10) -- (i steps by 4: every 10th tree)
		end
		local bf = L.folder(LAND, "Benches")
		for i, bn in ZC.benches do
			if dropped["n" .. i] then continue end
			local p = V3(bn[1], bn[5], bn[2])
			bench(CFrame.lookAt(p, p + V3(bn[3], 0, bn[4])), bf)
			counts.benches += 1
		end
		-- THE CAPSTAN: a stone drum, a brass head and eight bars, on the Quarterdeck's middle
		local cp = ZC.capstan
		local m = L.model(B, "Capstan")
		m:SetAttribute("MX", true)
		m:SetAttribute("Z1c", "the capstan")
		local c = V3(cp.x, cp.top, cp.z)
		local STONE = { Material = MAT.Slate, Color = RGB(112, 106, 100), CanTouch = false, Anchored = true, Parent = m }
		local BRASS = { Material = MAT.Metal, Color = RGB(190, 150, 70), Reflectance = 0.1, CanTouch = false, Anchored = true, Parent = m }
		L.part(C.with(STONE, { Name = "Drum", Shape = Enum.PartType.Cylinder, Size = V3(4, 16, 16), CFrame = CFrame.new(c + V3(0, 2, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
		L.part(C.with(BRASS, { Name = "Barrel", Shape = Enum.PartType.Cylinder, Size = V3(7, 7, 7), CFrame = CFrame.new(c + V3(0, 7.5, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
		L.part(C.with(BRASS, { Name = "Cap", Shape = Enum.PartType.Cylinder, Size = V3(1.2, 9, 9), CFrame = CFrame.new(c + V3(0, 11.6, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
		for k = 0, 3 do
			local a = k * math.pi / 4
			local d = V3(math.cos(a), 0, math.sin(a))
			L.part(C.with(BRASS, { Name = "Bar", Size = V3(0.8, 0.8, 18), CFrame = CFrame.lookAt(c + V3(0, 9.5, 0), c + V3(0, 9.5, 0) + d), CastShadow = false }))
		end
		counts.capstan = #m:GetChildren()
	end)

	-- the bays: painted on the pavings once rays see them (queries do not see parts made in the same step: it waits up to
	-- 20 s; else "bays" as its own step)
	local baysWhy = nil
	try("bays", function()
		local n, why = paintBays()
		counts.bays = n
		baysWhy = why
	end)

	-- STOP SIGNS at the district's own junctions (city2/45_signals.lua: what RoadNetwork.approachControl puts under "stop";
	-- each on the ground its ray finds: the terrain the "terrain" step wrote at its junction's height)
	local signs = "not run"
	try("stop signs", function()
		signs = tostring(C.city2("45_signals.lua", { root = C.rootName, prefix = ZC.prefix, lights = {}, signals = "SignalsNHT", stops = "StopSignsNHT" }))
	end)
	C.waypoint("Bowline (Z1c) apply")
	say("Bowline revised: sidewalks %s parts (%s thickened, %s on the bridge), the bridge's parapets %s and abutments %s, retaining walls %s runs (%s parts), pavings %s parts, bays %s, the market's ramp %s parts",
		n0(counts.walk), n0(counts.deep), n0(counts.bridge), n0(counts.parapet), n0(counts.abut), n0(counts.walls), n0(counts.wallParts), n0(counts.pave), n0(counts.bays), n0(counts.ramp))
	say("buildings %s stood of %s (%s lights taken out; the kit's %s parts), trees %s, benches %s, the capstan %s parts", n0(stood), n0(#ZC.buildings), n0(lightsOut),
		n0(kitParts), n0(counts.trees), n0(counts.benches), n0(counts.capstan))
	say("THE BUDGET: after the drops the most within 1,024 is %s under %s (%s of margin kept) at (%s, %s); drops: %s", n0(-worst), n0(BUDGET - MARGIN), n0(MARGIN),
		n0(wp.X), n0(wp.Z), n0(#log))
	for _, s in log do say("  DROP %s", s) end
	for _, s in notBuilt do say("  NOT BUILT %s", s) end
	say("stop signs: %s", signs)
	if baysWhy then say("BAYS NOT PAINTED: %s", baysWhy) end
	for _, s in fails do say("FAILED %s", s) end
	say("next: 80_ridewalls.lua (its MORE list names { \"MXBuildings\", \"%s\" }: the buildings, the wall runs, the bridge), then build/map/breakables.lua (trees, benches)", NAME)
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "check"
----------------------------------------------------------------------------------------------------------------------------
if mode == "check" then
	local look = 0
	local function flag(fmt: string, ...)
		look += 1
		say("LOOK: " .. fmt, ...)
	end
	local root = map.Roads:FindFirstChild(ROOT)
	local laid, parts = 0, 0
	for _, n in ZC.chains do
		local f = root and root:FindFirstChild(n)
		if f then
			laid += 1
			parts += #f:GetChildren()
		else
			flag("chain %s not laid", n)
		end
	end
	say("new chains laid: %s of %s (%s instances)", n0(laid), n0(#ZC.chains), n0(parts))
	for _, n in ZC.flat do
		if not MINE[n] and root and root:FindFirstChild(n) then flag("a chain of the flat Bowline still stands: %s", n) end
	end
	local landF = map.MXLand:FindFirstChild(NAME)
	local bldF = map.MXBuildings:FindFirstChild(NAME)
	-- nothing of this builder on a new deck AT ITS HEIGHT (a piece's middle in a deck's plan and within 3 of its top; the
	-- bridge's walks over Broadway, the abutments and walls under the bridge stand in its plan at another height)
	local quads = newQuads()
	local onDeck = 0
	for _, r in { bldF, landF } do
		for i, d in (if r then r:GetDescendants() else {}) do
			if d:IsA("BasePart") then
				local p = flat(d.Position)
				for _, q in quads do
					if inQuad(q, p, 0.5) and math.abs(d.Position.Y - quadTop(q, p)) < 3 and d.Name ~= "Abutment" then
						onDeck += 1
						if onDeck <= 10 then flag("%s stands on a deck at (%s, %s)", d:GetFullName(), n0(p.X), n0(p.Z)) end
						break
					end
				end
			end
			breathe(i, 2000)
		end
	end
	say("pieces of this builder on a new deck: %s", n0(onDeck))
	-- no terrain at or over a new deck AT ITS HEIGHT: its middle line every 12 studs, the column's ground read back from the
	-- voxels round the deck's top; none within 0.3 of the top (the bed stands 1.8 under it)
	local T = workspace.Terrain
	local over, samples, worstGap = 0, 0, math.huge
	local function columnGround(x: number, z: number, near: number): number?
		local x0, z0 = 4 * math.floor(x / 4), 4 * math.floor(z / 4)
		local y0 = 4 * math.floor((near - 10) / 4)
		local v = T:ReadVoxelChannels(Region3.new(V3(x0, y0, z0), V3(x0 + 4, y0 + 20, z0 + 4)), 4, { "SolidOccupancy" })
		local occ = v.SolidOccupancy
		local g: number? = nil
		for j = 1, 5 do
			local o = occ[1][j][1]
			if o > 0.02 then g = y0 + 4 * j - 2 + 4 * o end
		end
		return g
	end
	for _, ch in W.Chains do
		if MINE[ch.name] then
			for i = 2, #ch.pts do
				local a, b = ch.pts[i - 1], ch.pts[i]
				local len = (b - a).Magnitude
				for s = 6, len, 12 do
					local p = a:Lerp(b, s / len)
					local top = p.Y + W.TOP
					local g = columnGround(p.X, p.Z, top)
					samples += 1
					if g then
						worstGap = math.min(worstGap, top - g)
						if g > top - 0.3 then
							over += 1
							if over <= 10 then flag("terrain over %s at (%s, %s): the ground %.2f, the deck's top %.2f", ch.name, n0(p.X), n0(p.Z), g, top) end
						end
					end
				end
			end
			task.wait()
		end
	end
	say("terrain over a new deck: %s of %s samples (the ground nearest under a deck's top: %.2f)", n0(over), n0(samples), worstGap)
	-- THE BRIDGE: from Broadway's deck and its walks under Chandler's, up to the first thing over them (18 at least); the
	-- abutments standing and solid
	local up = RaycastParams.new()
	up.FilterType = Enum.RaycastFilterType.Include
	up.FilterDescendantsInstances = { map.Roads, landF or map.Roads }
	local bx, bz = ZC.bridge.x, ZC.bridge.z
	local wd3 = nil
	for _, ch in W.Chains do
		if ch.name == ZC.bridge.under then wd3 = ch end
	end
	local clearMin = math.huge
	if wd3 then
		local k = table.find(wd3.nodes, ZC.bridge.node)
		local a, b = wd3.pts[math.max(1, k - 1)], wd3.pts[math.min(#wd3.pts, k + 1)]
		local u = flat(b - a).Unit
		local v = V3(-u.Z, 0, u.X)
		for _, du in { -12, 0, 12 } do
			for _, dv in { -33, -20, 0, 20, 33 } do
				local p = V3(bx, 0, bz) + u * du + v * dv
				local floorY = if math.abs(dv) > 26 then 0.8 else 0.4
				local hit = workspace:Raycast(V3(p.X, floorY + 0.5, p.Z), V3(0, 40, 0), up)
				local clear = if hit then hit.Position.Y - floorY else math.huge
				clearMin = math.min(clearMin, clear)
				if clear < 18 then flag("under the bridge only %.2f clear at (%s, %s)", clear, n0(p.X), n0(p.Z)) end
			end
		end
	end
	local bridgeM = bldF and bldF:FindFirstChild("ChandlerBridge")
	local abN, abSoft = 0, 0
	for _, p in (if bridgeM then bridgeM:GetChildren() else {}) do
		if p.Name == "Abutment" then
			abN += 1
			if not p.CanCollide then abSoft += 1 end
		end
	end
	if abN < #ZC.abutments then flag("the bridge's abutments: %s of %s stand", n0(abN), n0(#ZC.abutments)) end
	say("THE CHANDLER BRIDGE: %.2f clear at the least over Broadway (18 at least); abutments %s of %s (%s not solid)", if clearMin < math.huge then clearMin else -1,
		n0(abN), n0(#ZC.abutments), n0(abSoft))
	-- THE WALLS: every piece standing (by runs), solid
	local wallN, wallSoft, runs = 0, 0, 0
	for _, m in (if bldF then bldF:GetChildren() else {}) do
		if string.sub(m.Name, 1, 5) == "Wall_" then
			runs += 1
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") then
					wallN += 1
					if not p.CanCollide then wallSoft += 1 end
				end
			end
		end
	end
	local expectParts = 0
	for _, w in ZC.walls do expectParts += if math.abs(w[9] - w[10]) > 0.05 then 2 else 1 end
	if wallN < expectParts then flag("retaining walls: %s parts of %s stand", n0(wallN), n0(expectParts)) end
	if wallSoft > 0 then flag("%s retaining wall parts are not solid", n0(wallSoft)) end
	say("retaining walls: %s runs, %s parts of %s (%s not solid)", n0(runs), n0(wallN), n0(expectParts), n0(wallSoft))
	-- every prop crashable (after breakables.lua)
	local KNOWN = { Tree1 = true, Tree3 = true, Bench = true }
	local units, notCrash = 0, 0
	for _, fname in { "Trees", "Benches" } do
		local f = landF and landF:FindFirstChild(fname)
		for _, m in (if f then f:GetChildren() else {}) do
			units += 1
			if not (KNOWN[m.Name] and CS:HasTag(m, "Breakable")) then
				notCrash += 1
				if notCrash <= 5 then flag("%s is not tagged Breakable (run build/map/breakables.lua)", m:GetFullName()) end
			end
		end
	end
	say("props: %s units, %s not crashable", n0(units), n0(notCrash))
	-- ON THE GROUND: trees and benches by their lowest point against the layout's ground at their spot (none 0.3+ over,
	-- none 0.6+ into it); buildings by their own parts' lowest point against their base (their terrace's ground)
	local floating, sunk, judged = 0, 0, 0
	for _, fname in { "Trees", "Benches" } do
		local f = landF and landF:FindFirstChild(fname)
		for i, m in (if f then f:GetChildren() else {}) do
			local low = lowestOf(footParts(m))
			if low then
				local pv = m:GetPivot().Position
				local g = W.height(pv.X, pv.Z)
				judged += 1
				if low.Y - g > 0.3 then
					floating += 1
					if floating <= 6 then flag("floating: %s %.2f over its ground", m:GetFullName(), low.Y - g) end
				elseif g - low.Y > 0.6 then
					sunk += 1
					if sunk <= 6 then flag("sunk: %s %.2f into its ground", m:GetFullName(), g - low.Y) end
				end
			end
			breathe(i, 200)
		end
	end
	local bFloat, bSunk = 0, 0
	local LEAST = { Pack = 0.62 }
	local underScale, packN, kitN, others = 0, 0, 0, 0
	for i, m in (if bldF then bldF:GetChildren() else {}) do
		local kind = m:GetAttribute("Kind")
		if kind ~= "Pack" and kind ~= "Kit" then continue end
		local own = {}
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Foundation" and d.Name ~= "Core" then table.insert(own, d) end
		end
		local low = lowestOf(own)
		local base = tonumber(m:GetAttribute("Base"))
		if low and base then
			local o = low.Y - base
			if o > 0.3 then
				bFloat += 1
				if bFloat <= 5 then flag("floating: building %s, its lowest part %.2f over its base", m.Name, o) end
			elseif o < -3 then
				bSunk += 1
				if bSunk <= 5 then flag("sunk: building %s, its lowest part %.2f under its base", m.Name, -o) end
			end
		end
		local sc = tonumber(m:GetAttribute("Scale"))
		local door = tonumber(m:GetAttribute("Door")) or 0
		if kind == "Pack" then
			packN += 1
			if not (sc and sc >= LEAST.Pack - 1e-6) or door < 6.2 - 1e-6 then
				underScale += 1
				flag("building %s (Pack x%s, door %.1f): under the scale rule", m.Name, tostring(sc), door)
			end
		elseif kind == "Kit" then
			kitN += 1
			if not (sc and sc >= 0.9 - 1e-6 and sc <= 1.1 + 1e-6) or door < 6.2 - 1e-6 then
				underScale += 1
				flag("building %s (the kit's x%s, door %.1f): under the scale rule", m.Name, tostring(sc), door)
			end
		else
			others += 1
		end
		breathe(i, 20)
	end
	say("on the ground: %s props judged, %s floating, %s sunk; buildings %s floating, %s sunk", n0(judged), n0(floating), n0(sunk), n0(bFloat), n0(bSunk))
	say("buildings: Pack %s (x0.62 and more), the kit's %s (x1, doors 7.5), others %s; under the scale rule: %s", n0(packN), n0(kitN), n0(others), n0(underScale))
	-- BROADWAY's gates: the middle of each WDiag* chain's longest box deck where the layout says, nothing over it for 60
	for _, g in ZC.gates do
		local f = root and root:FindFirstChild(g[1])
		local best = nil
		for _, d in (if f then f:GetChildren() else {}) do
			if d:IsA("Part") and d.Name == "Deck" and d.Shape == Enum.PartType.Block and (not best or d.Size.Z > best.Size.Z) then best = d end
		end
		if not best then
			flag("%s has no box deck (the quest BROADWAY needs one)", g[1])
		else
			local dd = (flat(best.Position) - V3(g[2], 0, g[3])).Magnitude
			local top = best.CFrame * V3(0, best.Size.Y / 2, 0)
			local all = workspace:Raycast(V3(top.X, top.Y + 60, top.Z), V3(0, -61, 0))
			local clear = all ~= nil and math.abs(all.Position.Y - top.Y) <= 0.6
			say("BROADWAY's gate over %s: its longest box deck %.1f long, %.1f from the layout's place, nothing over it: %s", g[1], best.Size.Z, dd, tostring(clear))
			if dd > 3 then flag("%s's longest box deck is not where the layout put its gate", g[1]) end
			if not clear then flag("something over %s's gate: %s", g[1], if all then all.Instance:GetFullName() else "?") end
		end
	end
	-- the lights: the district's (its roads' lamps and anything of this builder) against the flat's
	local nl = 0
	for _, n in ZC.chains do
		local f = root and root:FindFirstChild(n)
		if f then
			local _, ls = C.count(f)
			nl += ls
		end
	end
	for _, r in { bldF, landF, map.MXLand:FindFirstChild("StopSignsNHT") } do
		if r then
			local _, ls = C.count(r)
			nl += ls
		end
	end
	local rec = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
	local flatL = rec and rec:GetAttribute("FlatLights")
	say("lights of the district: %s (the flat Bowline's: %s)", n0(nl), if flatL then n0(flatL) else "not recorded")
	if flatL and nl > flatL then flag("the revision holds %s lights, the flat %s: more", n0(nl), n0(flatL)) end
	-- parts and lights within 1,024: the grid over the district and round it
	local bins = binsOf({ workspace })
	local mp, mpp, ml, mlp = -1, V3(), -1, V3()
	for _, p in gridPoints() do
		local np, nll = sumAt(bins, p)
		if np > mp then mp, mpp = np, p end
		if nll > ml then ml, mlp = nll, p end
	end
	say("the most within 1,024: %s parts at (%s, %s), %s lights at (%s, %s) (the budget: 12,500 and 165)", n0(mp), n0(mpp.X), n0(mpp.Z), n0(ml), n0(mlp.X), n0(mlp.Z))
	if mp > BUDGET then flag("parts over 12,500 within 1,024 of (%s, %s)", n0(mpp.X), n0(mpp.Z)) end
	if ml > LIGHTS_CAP then flag("lights over 165 within 1,024 of (%s, %s)", n0(mlp.X), n0(mlp.Z)) end
	say("RESULT: %s things to look at", n0(look))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "undo"
----------------------------------------------------------------------------------------------------------------------------
C.waypoint("Before Bowline (Z1c) undo")
local gone = 0
for _, r in { map:FindFirstChild("MXBuildings"), map:FindFirstChild("MXLand") } do
	local f = r and r:FindFirstChild(NAME)
	if f and f:GetAttribute("MXParent") == nil then
		local mine = false
		for _, d in f:GetChildren() do
			if d:GetAttribute("Z1c") then mine = true break end
			if d:IsA("Folder") and (d.Name == "Sidewalks" or d.Name == "Trees" or d.Name == "Pavings") then
				for _, e in d:GetChildren() do
					mine = true
					break
				end
			end
		end
		local rec0 = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
		-- (only the revision's own folders go: the flat Bowline's stand only when nothing of it was taken)
		if mine and rec0 and rec0:FindFirstChild(NAME) then
			f:Destroy()
			gone += 1
		end
	end
end
local land = map:FindFirstChild("MXLand")
local recF = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
for _, n in { "StopSignsNHT", "SignalsNHT" } do
	local f = land and land:FindFirstChild(n)
	if f and recF and recF:FindFirstChild(n) then f:Destroy() end
end
local roadsGone = 0
local mw = map.Roads:FindFirstChild(ROOT)
for _, n in ZC.chains do
	local f = mw and mw:FindFirstChild(n)
	-- (a road folder of the revision goes; Broadway's names go only when the flat's are kept to put back)
	if f and (not FLATC[n] or (recF and recF:FindFirstChild(n))) then
		f:Destroy()
		roadsGone += 1
	end
end
local back, k = 0, 0
local ground = recF and recF:FindFirstChild("Ground")
for _, inst in (if recF then recF:GetChildren() else {}) do
	if inst ~= ground and inst:GetAttribute("MXParent") then
		C.putBack(inst)
		back += 1
		k += 1
		breathe(k, 25)
	end
end
local pasted = false
if ground then
	local c = ground:GetAttribute("Corner")
	workspace.Terrain:PasteRegion(ground, Vector3int16.new(c.X, c.Y, c.Z), true)
	ground:Destroy()
	pasted = true
end
if recF then recF:SetAttribute("FlatLights", nil) end
C.waypoint("Bowline (Z1c) undo")
say("undone: %s folders of this builder gone, %s road folders gone, %s things of the flat Bowline put back where they stood, its ground pasted back: %s", n0(gone),
	n0(roadsGone), n0(back), tostring(pasted))
say("next (reports/Z1c.md, Undo): pre/Z1c/layouts/west.lua back over layouts/west.lua; 60_world \"net\" for the west, then the rural's \"net\" again; the pole sync; 45_signals for the west; 75_map for the west, then the east's again; ride walls; breakables")
return table.concat(out, "\n")
