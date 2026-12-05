-- map-expansion/72_district_H.lua (contract Z5, PHASE 2, 2026-11-24: contracts/Z5_halo_city.md; the plan reports/Z5_plan.png and
-- reports/Z5_design.md, the user: "Yes, build it"; the build reports/Z5.md): HALO CITY's east side re-laid as "DOUBLE
-- HELIX". Two boulevards, CYAN WAY and MAGENTA WAY, wind round each other on an arc east of the core and four times one
-- climbs over the other on a bridge (DOCK, LAB, CAPE, GARDEN BRIDGE: +15 over -9, 22 clear, no junction); AeroEast keeps its
-- line and level and crosses both at grade in HALO GREEN under THE RING; two rungs at +3, four lanes, six courts.
-- Its roads are chains of the mainland's layout block "CONTRACT Z5" (layouts/main_z5.lua: copy it over layouts/main.lua;
-- the built one is kept as pre/Z5/layouts/main.lua), laid AT THEIR HEIGHTS by the standing 40_roads.lua; this builds
-- round them from W.Z5 (one source: tools/z5_gen.py made it, tools/z5_layout.py wrote it). Region "main" only
-- (_G.MX_MAIN = true, _G.MX_REGION = "main"). The run order and the undo order, with the traps: reports/Z5.md.
-- Halo City's own roads are text in Shared/RoadNetwork's -- CITY2 BEGIN .. END block and physical parts under
-- Map.Roads.City2: this takes the ones that go out of both (the text step "netcut", the parts "clear"); nothing is
-- deleted: every part and model it takes goes to ServerStorage.MXRemoved.DistrictH (attribute MXParent: where it stood).
--   "dry"      nothing written. What "clear" would move (City 2's road folders AeroEast, Av9800N, Av9800S, St0E, St1152E;
--              OuterN's and OuterS's pieces east of x 11,478; the lights' poles of the two old crossings; the stop signs of
--              the junctions that go; the grove trees inside; the 46 standing buildings), WHAT ELSE STANDS INSIDE (each
--              listed: "clear" refuses while any stands, unless _G.MX_Z5Force = true), what stands within 40 of each fork
--              and within 60 of the beltway's inner barrier, anything standing in a new deck's way (STOP), the catalogue,
--              the kit and its look "halo", and THE BUDGET as "apply" will measure it within 1,024 of the district's seven
--              circles (THE RING, the four bridges, the two forks). Works with nothing else of phase 2 applied: without the
--              layout copied it reads layouts/main_z5.lua itself.
--   "netcut"   THE TEXT STEP on Shared/RoadNetwork (tools/z5_cut.lua): the CITY2 block's lines of AeroEast, Av9800N /
--              S, St0E, St1152E and the Outer Avenue's east part commented out in place, OuterN / OuterS cut at their
--              standing junctions, the node lines no chain names any more commented out (C2G9800_576 and C2G10250_576
--              among them: the Z5 block defines them at the new crossings; their names stay in RoadNetwork.Signals, in
--              their places). BEFORE 60_world "net" (which refuses the Z5 block while the CITY2 lines stand: duplicate
--              nodes). "netuncut" puts every line back byte for byte (AFTER 60_world "net" with the old layout).
--   "clear"    the things "dry" lists moved to ServerStorage.MXRemoved.DistrictH, yielding every 25.
--   "terrain"  after "clear", BEFORE "roads": the district's own ground (W.height asks W.Z5.groundAt first: the decks' beds,
--              the sidewalks', the pads, the banks 1 up for 2 across, the walls' steps), every voxel column inside the
--              district written, y -40 .. 32; the ground before kept first as one TerrainRegion (MXRemoved.DistrictH.Ground).
--   "roads"    the 20 chains at their heights (40_roads.lua "apply" one at a time, each waited for).
--   "apply"    AFTER "roads", "netcut", 60_world "net" (and the rural's "net" again: trap 1): the budget measured; the
--              sidewalks; the retaining walls (a Model per run in Map.MXBuildings.DistrictH: the ride-wall pass measures each);
--              the bridges' parapets; the courts' and the three lots' pavings (the lots finished small squares: no sign);
--              HALO GREEN (the plaza, its fountain, two paths); THE RING; the 74 buildings (the catalogue's Pack by
--              L.realBuilding, lights out; the city kit's by Kit.build, look "halo"); the trees; the benches; the lights at the
--              two crossings and the stop signs at the district's own junctions (city2/45_signals.lua). NO NEW LIGHT.
--   "mapcut"   UI/MapData's City 2 footprints of the 46 buildings that go (and the same in ServerStorage.MT2Assets.
--              MapOriginals.MapData), each piece's text before kept in the record; "mapuncut" puts the kept text back.
--   "check"    read only, after "apply" (and ride walls, breakables): every chain laid, no terrain at or over a new deck,
--              each bridge's clear height, the walls standing and solid, the props crashable, nothing floating or sunk, no
--              building under the scale rule, the counts within 1,024 of the seven circles, the forks' tucks, the lit
--              crossings' poles, AeroEast's stop sign at C2JE standing.
--   "undo"     this builder's folders and its 20 road folders gone, everything in MXRemoved.DistrictH put back where it
--              stood, the ground pasted back. Then the layout back, 60_world "net", "netuncut", "mapuncut": reports/Z5.md.
-- "dry", "netcut" / "netuncut", "mapcut" / "mapuncut", "clear" and "undo" run with or without the layout copied (they
-- read layouts/main_z5.lua themselves when layouts/main.lua has no Z5 block); "terrain", "roads", "apply" and "check"
-- need it copied. AI traffic: the delivered layout is the block's set B (Cyan Way and AeroEast); tools/z5_data/ holds
-- set A (both boulevards) and C (AeroEast alone) as whole layouts (reports/Z5.md, section 6).
-- Offline: tools/z5_builder_test.luau runs every mode here in order on the real layouts and a fake place built from the
-- planning session's measure (its "dry" finds nothing unplanned; RESULT 0 failed).
local C, mode, opt = ...
assert(C.region == "main", "72_district_H.lua builds Halo City's east side: _G.MX_REGION = \"main\" first")
local MODES = { dry = true, netcut = true, netuncut = true, clear = true, terrain = true, roads = true, apply = true, mapcut = true, mapuncut = true,
	check = true, undo = true }
assert(MODES[mode], "mode: dry | netcut | netuncut | clear | terrain | roads | apply | mapcut | mapuncut | check | undo")
local W = C.world()
local Z = W.Z5
local NEEDS_COPY = { terrain = true, roads = true, apply = true, check = true }
if not Z and not NEEDS_COPY[mode] then
	-- (before the layout is copied over layouts/main.lua, or after it is put back: the block from its own file)
	local W5 = C.load("layouts/main_z5.lua", C)
	W5.region = "main"
	Z = W5.Z5
	W = W5
end
assert(Z, "this main layout has no contract Z5 block: copy layouts/main_z5.lua over layouts/main.lua first")
local L = C.lib()
local map = C.map
local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local SES = game:GetService("ScriptEditorService")
local V3 = Vector3.new
local RGB = Color3.fromRGB
local MAT = Enum.Material
local NAME = "DistrictH" -- Map.MXBuildings.DistrictH / Map.MXLand.DistrictH
local REC = "DistrictH" -- ServerStorage.MXRemoved.DistrictH
local ROOT = "MXMain"
local BUDGET, LIGHTS_CAP, MARGIN = 12500, 165, 100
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
local function posOf(inst: Instance): Vector3?
	if inst:IsA("BasePart") then return inst.Position end
	if inst:IsA("Model") then return inst:GetPivot().Position end
	return nil
end
local MINE = Z.mine
local inD = Z.inDistrict
local Cut = C.load("tools/z5_cut.lua")

----------------------------------------------------------------------------------------------------------------------------
-- THE NEW DECKS' QUADS (40_roads' sections: lib's L.sections, the trims as it lays them; per point widths), for the checks
----------------------------------------------------------------------------------------------------------------------------
local function chainOf(name: string): any
	return Z.byName[name]
end
local function deckQuads(ch: any, extra: number?): { any }
	local pts = {}
	for i, p in ch.pts do pts[i] = V3(p.X, 0, p.Z) end
	local ys = {}
	for i, p in ch.pts do ys[i] = p.Y end
	local widths = if ch.widths then table.clone(ch.widths) else nil
	-- (40_roads' own rule: a trim longer than the first / last segment swallows that segment's far point)
	while ch.trim0 and #pts > 2 and (pts[2] - pts[1]).Magnitude < ch.trim0 + 0.5 do
		table.remove(pts, 2)
		table.remove(ys, 2)
		if widths then table.remove(widths, 2) end
	end
	while ch.trim1 and #pts > 2 and (pts[#pts - 1] - pts[#pts]).Magnitude < ch.trim1 + 0.5 do
		table.remove(pts, #pts - 1)
		table.remove(ys, #ys - 1)
		if widths then table.remove(widths, #widths - 1) end
	end
	local n = #pts
	if ch.trim0 then
		local L0 = (pts[2] - pts[1]).Magnitude
		ys[1] += (ys[2] - ys[1]) * ch.trim0 / L0
		pts[1] += (pts[2] - pts[1]).Unit * ch.trim0
	end
	if ch.trim1 then
		local L1 = (pts[n - 1] - pts[n]).Magnitude
		ys[n] += (ys[n - 1] - ys[n]) * ch.trim1 / L1
		pts[n] += (pts[n - 1] - pts[n]).Unit * ch.trim1
	end
	local secs = L.sections(pts, nil, false)
	local q = {}
	for i = 1, n - 1 do
		local w1 = if widths then widths[i] else ch.width
		local w2 = if widths then widths[i + 1] else ch.width
		local h1, h2 = w1 / 2 + (extra or 0), w2 / 2 + (extra or 0)
		local quad: any = { L.secPoint(secs[i], -h1), L.secPoint(secs[i], h1), L.secPoint(secs[i + 1], h2), L.secPoint(secs[i + 1], -h2) }
		quad.y1, quad.y2, quad.chain, quad.a, quad.b = ys[i], ys[i + 1], ch.name, pts[i], pts[i + 1]
		table.insert(q, quad)
	end
	return q
end
local function quadTop(q: any, p: Vector3): number
	local d = q.b - q.a
	local t = if d.Magnitude > 1e-6 then math.clamp((p - q.a):Dot(d) / d:Dot(d), 0, 1) else 0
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
local QUADS: { any }? = nil
local function newQuads(): { any }
	if not QUADS then
		local q = {}
		for _, n in Z.chains do
			for _, x in deckQuads(chainOf(n)) do table.insert(q, x) end
		end
		QUADS = q
	end
	return QUADS :: { any }
end

----------------------------------------------------------------------------------------------------------------------------
-- WHAT GOES (the plan: by name and by place) AND WHAT ELSE STANDS
----------------------------------------------------------------------------------------------------------------------------
local function findPath(path: string): Instance?
	local cur: Instance? = workspace
	for _, seg in string.split(path, ".") do cur = cur and cur:FindFirstChild(seg) end
	return cur
end
local function near(p: Vector3, xz: { number }, r: number): boolean
	return (p.X - xz[1]) ^ 2 + (p.Z - xz[2]) ^ 2 <= r * r
end
local function plan(): any
	local P = { roads = {}, pieces = {}, signals = {}, stops = {}, woods = {}, buildings = {}, missing = {}, keepStop = nil, lights = 0, other = {} }
	local c2 = map:FindFirstChild("Roads") and map.Roads:FindFirstChild("City2")
	for _, n in Z.goneChains do
		local f = c2 and c2:FindFirstChild(n)
		if f then table.insert(P.roads, f) else table.insert(P.missing, "Map.Roads.City2." .. n) end
	end
	for n in Z.cutChains do
		local f = c2 and c2:FindFirstChild(n)
		if not f then
			table.insert(P.missing, "Map.Roads.City2." .. n)
			continue
		end
		for _, d in f:GetChildren() do
			local p = posOf(d)
			if p and p.X > Z.cutX + 0.5 then table.insert(P.pieces, d) end
		end
	end
	local land = map:FindFirstChild("City2Land")
	local sig = land and land:FindFirstChild("Signals")
	for _, m in (if sig then sig:GetChildren() else {}) do
		if table.find(Z.goneSignals, m:GetAttribute("SignalJunction")) then table.insert(P.signals, m) end
	end
	local st = land and land:FindFirstChild("StopSigns")
	for _, m in (if st then st:GetChildren() else {}) do
		local b = m:GetAttribute("Base")
		local p = if typeof(b) == "Vector3" then b else posOf(m)
		if not p then continue end
		if near(p, Z.keepStop, 3) then
			P.keepStop = m
			continue
		end
		for _, xz in Z.oldJunctions do
			if near(p, xz, 45) then
				table.insert(P.stops, m)
				break
			end
		end
	end
	local woods = land and land:FindFirstChild("Woods")
	for _, m in (if woods then woods:GetChildren() else {}) do
		local p = posOf(m)
		if p and inD(p.X, p.Z) then table.insert(P.woods, m) end
	end
	local outer = map:FindFirstChild("City2Buildings") and map.City2Buildings:FindFirstChild("Outer")
	for _, n in Z.goesBuildings do
		local m = outer and outer:FindFirstChild(n)
		if m then table.insert(P.buildings, m) else table.insert(P.missing, "Map.City2Buildings.Outer." .. n) end
	end
	for _, list in { P.roads, P.pieces, P.signals, P.stops, P.woods, P.buildings } do
		for _, inst in list do
			local _, ls = C.count(inst) -- (its descendants' lights: a part's own lights are its children)
			P.lights += ls
		end
	end
	-- anything else standing inside the district (its own ground): every part under Map that none of the above holds
	local planned = {}
	for _, list in { P.roads, P.pieces, P.signals, P.stops, P.woods, P.buildings } do
		for _, inst in list do
			planned[inst] = true
			for _, d in inst:GetDescendants() do planned[d] = true end
		end
	end
	local mine = {}
	for _, f in { map:FindFirstChild("MXBuildings") and map.MXBuildings:FindFirstChild(NAME), map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild(NAME),
		map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild("SignalsDH"), map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild("StopSignsDH") } do
		if f then
			mine[f] = true
			for _, d in f:GetDescendants() do mine[d] = true end
		end
	end
	local mxm = map:FindFirstChild("Roads") and map.Roads:FindFirstChild(ROOT)
	for _, n in Z.chains do
		local f = mxm and mxm:FindFirstChild(n)
		if f then
			mine[f] = true
			for _, d in f:GetDescendants() do mine[d] = true end
		end
	end
	local k = 0
	for _, d in map:GetDescendants() do
		k += 1
		breathe(k, 20000)
		if d:IsA("BasePart") and not planned[d] and not mine[d] then
			local p = d.Position
			if inD(p.X, p.Z) then
				table.insert(P.other, d)
			end
		end
	end
	return P
end

----------------------------------------------------------------------------------------------------------------------------
-- THE CATALOGUE (57_fill's pack), THE KIT (78_citykit.lua, look "halo"), THE PROPS
----------------------------------------------------------------------------------------------------------------------------
local function proto(name: string): Instance?
	local BL = SS:FindFirstChild("MapProps") and SS.MapProps:FindFirstChild("Buildings")
	return BL and BL:FindFirstChild("Pack") and BL.Pack:FindFirstChild(name)
end
local Kit = nil
local function cityKit(): any
	if Kit == nil then
		local ok, K = pcall(C.run, "78_citykit.lua", "lib")
		Kit = if ok and type(K) == "table" and K.Looks and K.Looks.halo then K else false
	end
	return Kit
end
local function kitSpec(b: any, cap: number?): any
	return { name = b.id, look = "halo", w = b.w, d = b.d, storeys = b.storeys, seed = b.seed, scale = 1, maxParts = cap or b.maxParts }
end
local function fall(name: string): Model?
	local F = SS:FindFirstChild("MapProps") and SS.MapProps:FindFirstChild("Fall")
	return F and F:FindFirstChild(name) :: Model?
end
local function partsIn(inst: Instance?): number
	local n = 0
	for _, d in (if inst then inst:GetDescendants() else {}) do
		if d:IsA("BasePart") then n += 1 end
	end
	return n
end

----------------------------------------------------------------------------------------------------------------------------
-- PIECES: a right-angled wedge, a triangle on its three corners' plane (lib's two wedges), a sidewalk piece climbing with
-- its street (Bowline's walkPiece3), a retaining wall piece (a box + a wedge for a sloped top), a bench (Bowline's)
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
-- (the part count walkPiece3 makes, for the budget)
local function walkCount(r: { number }): number
	local k0, k1, l1, l0 = V3(r[1], 0, r[2]), V3(r[3], 0, r[4]), V3(r[5], 0, r[6]), V3(r[7], 0, r[8])
	local Lk = (k1 - k0).Magnitude
	if Lk < 0.1 then return 2 end
	local t = (k1 - k0).Unit
	local nrm = V3(-t.Z, 0, t.X)
	if (l0 - k0):Dot(nrm) < 0 then nrm = -nrm end
	local w0, w1 = (l0 - k0):Dot(nrm), (l1 - k0):Dot(nrm)
	if math.abs(w0 - w1) > 0.05 or w0 < 0.5 then return 4 end
	local u0, u1 = (l0 - k0):Dot(t), (l1 - k0):Dot(t)
	if math.abs(r[10] - r[9]) >= 0.01 and (math.abs(u0) > 0.5 or math.abs(u1 - Lk) > 0.5) then return 4 end
	return 1 + (if math.abs(u0) > 0.05 then 1 else 0) + (if math.abs(u1 - Lk) > 0.05 then 1 else 0)
end
local function wallPiece(ax: number, az: number, bx: number, bz: number, nx: number, nz: number, thick: number, bottom: number, top0: number, top1: number,
	props: any, parent: Instance): number
	local a, b = V3(ax, 0, az), V3(bx, 0, bz)
	local along = b - a
	local len = along.Magnitude
	if len < 0.05 then return 0 end
	local t = along.Unit
	local n = V3(nx, 0, nz).Unit
	local mid = (a + b) / 2 + n * (thick / 2)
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
-- THE RING's segments (an upright ring in the plane square to AeroEast at x = ring.x): the ones that show over the ground
local function ringSegments(): { any }
	local R = Z.ring
	local segs = {}
	local rm = (R.rOut + R.rIn) / 2
	for a = 0, 359, R.step do
		local a0, a1 = math.rad(a), math.rad(a + R.step)
		local y0, y1 = R.hc + rm * math.sin(a0), R.hc + rm * math.sin(a1)
		if math.max(y0, y1) < -2 then continue end
		local p0 = V3(R.x, y0, R.z + rm * math.cos(a0))
		local p1 = V3(R.x, y1, R.z + rm * math.cos(a1))
		table.insert(segs, { p0 = p0, p1 = p1, a = (a0 + a1) / 2 })
	end
	return segs
end

----------------------------------------------------------------------------------------------------------------------------
-- THE BUDGET: every part and light under the workspace binned in cells of 64 round the district (once), the sums within
-- 1,024 of the seven circles and of a 128 grid over the district
----------------------------------------------------------------------------------------------------------------------------
local CELL = 64
local BOX = { x0 = 11400 - 1100, x1 = 12950 + 1100, z0 = -6250 - 1100, z1 = -3000 + 1100 }
local function binsOf(roots: { Instance }, skip: { [Instance]: boolean }?): any
	local bins = {}
	local k = 0
	local function addAt(pos: Vector3, light: boolean)
		if pos.X < BOX.x0 or pos.X > BOX.x1 or pos.Z < BOX.z0 or pos.Z > BOX.z1 then return end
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
local function sumAt(bins: any, x: number, z: number): (number, number)
	local np, nl = 0, 0
	for gx = math.floor((x - 1024) / CELL), math.floor((x + 1024) / CELL) do
		local cx = (gx + 0.5) * CELL
		for gz = math.floor((z - 1024) / CELL), math.floor((z + 1024) / CELL) do
			local e = bins[(gx + 1000) * 4000 + (gz + 1000)]
			if e then
				local cz = (gz + 0.5) * CELL
				if (cx - x) ^ 2 + (cz - z) ^ 2 <= 1024 * 1024 then
					np += e[1]
					nl += e[2]
				end
			end
		end
	end
	return np, nl
end
local function points(): { { number } }
	local pts = {}
	for _, c in Z.circles do table.insert(pts, { c[2], c[3], 1, c[1] }) end
	for x = 11500, 12900, 128 do
		for z = -6200, -3000, 128 do table.insert(pts, { x, z, 0, "" }) end
	end
	return pts
end
-- what "apply" lays, as { x, z, parts, kind, index }
local PARTS_CACHE = {}
local function buildingParts(b: any, cap: number?): number
	local key = b.id .. "|" .. tostring(cap or b.maxParts)
	if PARTS_CACHE[key] then return PARTS_CACHE[key] end
	local n = b.parts or 40
	if b.kind == "Pack" then
		local pr = proto(b.model)
		if pr then n = partsIn(pr) end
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
	for i, r in Z.walkQ do table.insert(items, { (r[1] + r[5]) / 2, (r[2] + r[6]) / 2, walkCount({ r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10] }), "walk", i }) end
	for i, r in Z.walkP do
		local nv = (#r - 1) // 3
		table.insert(items, { r[2], r[3], 2 * (nv - 2), "walk", i })
	end
	for i, w in Z.walls do table.insert(items, { (w[1] + w[3]) / 2, (w[2] + w[4]) / 2, if math.abs(w[9] - w[10]) > 0.05 then 2 else 1, "wall", i }) end
	for i, p in Z.parapets do table.insert(items, { (p[1] + p[3]) / 2, (p[2] + p[4]) / 2, 1, "parapet", i }) end
	for i, pv in Z.pavings do table.insert(items, { (pv.q[1] + pv.q[5]) / 2, (pv.q[2] + pv.q[6]) / 2, 1, "paving", i }) end
	table.insert(items, { Z.plaza.x, Z.plaza.z, 1 + #Z.paths + 30, "plaza", 1 })
	table.insert(items, { Z.ring.x, Z.ring.z, 2 * #ringSegments(), "ring", 1 })
	for i, b in Z.buildings do
		if not dropped["b" .. i] then table.insert(items, { b.x, b.z, buildingParts(b, caps[b.id]), "building", i }) end
	end
	for i, t in Z.trees do
		if not dropped["t" .. i] then table.insert(items, { t[1], t[2], if t[4] == "Tree3" then 3 else 2, "tree", i }) end
	end
	for i, bn in Z.benches do table.insert(items, { bn[1], bn[2], 3, "bench", i }) end
	-- (45_signals' after them: four poles of 6 parts at each lit crossing, a stop sign of 2 at each give-way approach of the
	-- district's own junctions: tools/z5_gen.py's junction report, 12 of them)
	for _, key in { "XM", "XC" } do
		local j = Z.junctions[key]
		table.insert(items, { j.x, j.z, 24, "light poles", 1 })
	end
	for key, k in { FN = 1, FS = 1, RCN = 2, RMN = 2, RMS = 2, LT = 1, CT = 1, DK = 1, GD = 1 } do
		local j = Z.junctions[key]
		if j then table.insert(items, { j.x, j.z, 2 * k, "stop signs", 1 }) end
	end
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
-- fit what apply lays into what the place leaves (12,500 - MARGIN per circle): first the kit buildings' dressing (their
-- cap back to the kit's own), then the gardens' trees, then the smallest buildings
local function fitBudget(now: any): ({ [string]: number }, { [string]: boolean }, { string }, number, { number })
	local caps, dropped, log = {}, {}, {}
	local pts = points()
	local nowAt = {}
	for i, p in pts do
		nowAt[i] = (sumAt(now, p[1], p[2]))
		breathe(i, 200)
	end
	for _ = 1, 400 do
		local bins = binItems(plannedItems(caps, dropped))
		local worst, wp = -math.huge, pts[1]
		for i, p in pts do
			local over = nowAt[i] + (sumAt(bins, p[1], p[2])) - (BUDGET - MARGIN)
			if over > worst then worst, wp = over, p end
		end
		if worst <= 0 then return caps, dropped, log, worst, wp end
		local function nearIt(x: number, z: number): boolean
			return (x - wp[1]) ^ 2 + (z - wp[2]) ^ 2 <= 1024 * 1024
		end
		local done = false
		for _, b in Z.buildings do
			if b.kind == "Kit" and not caps[b.id] and nearIt(b.x, b.z) then
				caps[b.id] = math.floor(b.maxParts / 1.6 + 0.5)
				table.insert(log, ("%s: the kit's own cap %d (the circle at (%s, %s) %s over)"):format(b.id, caps[b.id], n0(wp[1]), n0(wp[2]), n0(worst)))
				done = true
				break
			end
		end
		if not done then
			for i, t in Z.trees do
				if not dropped["t" .. i] and nearIt(t[1], t[2]) then
					dropped["t" .. i] = true
					table.insert(log, ("a tree at (%s, %s) left out (the circle at (%s, %s) %s over)"):format(n0(t[1]), n0(t[2]), n0(wp[1]), n0(wp[2]), n0(worst)))
					done = true
					break
				end
			end
		end
		if not done then
			local best, bi = math.huge, nil
			for i, b in Z.buildings do
				if not dropped["b" .. i] and nearIt(b.x, b.z) and not b.group and b.w * b.d < best then best, bi = b.w * b.d, i end
			end
			if bi then
				dropped["b" .. bi] = true
				table.insert(log, ("%s left out (the smallest in the circle at (%s, %s), %s over)"):format(Z.buildings[bi].id, n0(wp[1]), n0(wp[2]), n0(worst)))
			else
				table.insert(log, ("NOTHING LEFT TO DROP: the circle at (%s, %s) stays %s over"):format(n0(wp[1]), n0(wp[2]), n0(worst)))
				return caps, dropped, log, worst, wp
			end
		end
		task.wait()
	end
	return caps, dropped, log, math.huge, pts[1]
end

----------------------------------------------------------------------------------------------------------------------------
-- "netcut" / "netuncut": THE TEXT STEP on Shared/RoadNetwork (tools/z5_cut.lua)
----------------------------------------------------------------------------------------------------------------------------
if mode == "netcut" or mode == "netuncut" then
	local module = game.ReplicatedStorage.Shared.RoadNetwork
	local src = string.gsub(SES:GetEditorSource(module), "\r", "")
	local text, rep
	if mode == "netcut" then
		if Cut.isNetCut(src) then return "RoadNetwork's CITY2 block is cut already (nothing written)" end
		text, rep = Cut.net(src)
	else
		if not Cut.isNetCut(src) then return "RoadNetwork's CITY2 block is not cut (nothing written)" end
		text = Cut.netUndo(src)
	end
	local fn, err = loadstring(text, "=RoadNetwork")
	assert(fn, "the new RoadNetwork does not compile: " .. tostring(err))
	local ran, why = pcall(fn)
	assert(ran, "the new RoadNetwork does not run (" .. mode .. "): " .. tostring(why))
	C.waypoint("Before Halo City DOUBLE HELIX road data (" .. mode .. ")")
	SES:UpdateSourceAsync(module, function() return text end)
	C.waypoint("Halo City DOUBLE HELIX road data (" .. mode .. ")")
	if mode == "netcut" then
		return ("RoadNetwork: %d -> %d bytes; City 2's chains commented out %s; shortened %s; node lines commented out %d (kept %d). Next: 60_world.lua \"net\" (main), then the rural's \"net\" again")
			:format(#src, #text, table.concat(rep.chainsOut, " "), table.concat(rep.shortened, ", "), #rep.nodesOut, rep.kept)
	end
	return ("RoadNetwork: %d -> %d bytes; every City 2 line back as it was"):format(#src, #text)
end

----------------------------------------------------------------------------------------------------------------------------
-- "mapcut" / "mapuncut": UI/MapData's City 2 footprints (and the stored copy in MT2Assets.MapOriginals)
----------------------------------------------------------------------------------------------------------------------------
if mode == "mapcut" or mode == "mapuncut" then
	local targets = { { key = "MapData", script = game:GetService("StarterPlayer").StarterPlayerScripts.UI.MapData } }
	local mt2 = SS:FindFirstChild("MT2Assets")
	local orig = mt2 and mt2:FindFirstChild("MapOriginals")
	local copy = orig and orig:FindFirstChild("MapData")
	if copy and copy:IsA("StringValue") then table.insert(targets, { key = "MapOriginalsMapData", value = copy }) end
	local rec = C.removed(REC)
	local lines = {}
	C.waypoint("Before Halo City DOUBLE HELIX map footprints (" .. mode .. ")")
	for _, t in targets do
		local src = if t.value then t.value.Value else string.gsub(SES:GetEditorSource(t.script), "\r", "")
		local kept = rec:FindFirstChild("Piece_" .. t.key)
		local text, n
		if mode == "mapcut" then
			if kept then
				table.insert(lines, t.key .. ": cut already (its piece is kept: nothing written)")
				continue
			end
			local piece = Cut.mapPiece(src)
			text, n = Cut.map(src, Z.mapCut)
			local sv = Instance.new("StringValue")
			sv.Name = "Piece_" .. t.key
			sv.Value = piece
			sv.Parent = rec
		else
			if not kept then
				table.insert(lines, t.key .. ": not cut (no piece kept: nothing written)")
				continue
			end
			text = Cut.mapRestore(src, (kept :: StringValue).Value)
			n = 0
		end
		if t.script then
			local fn, err = loadstring(text, "=MapData")
			assert(fn, "the new MapData does not compile: " .. tostring(err))
			SES:UpdateSourceAsync(t.script, function() return text end)
		else
			t.value.Value = text
		end
		if mode == "mapuncut" and kept then kept:Destroy() end
		table.insert(lines, ("%s: %d -> %d chars (%s footprints out)"):format(t.key, #src, #text, n0(n)))
	end
	C.waypoint("Halo City DOUBLE HELIX map footprints (" .. mode .. ")")
	return table.concat(lines, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "dry"
----------------------------------------------------------------------------------------------------------------------------
if mode == "dry" then
	local P = plan()
	say("DRY RUN (Halo City, DOUBLE HELIX, contract Z5): nothing written; the layout %s", if C.world().Z5 then "copied (layouts/main.lua holds the Z5 block)" else "NOT copied yet (read from layouts/main_z5.lua)")
	say("to move: %s of City 2's road folders (%s), %s pieces of OuterN / OuterS east of x %s, %s light poles of the two old crossings (expect 8), %s stop signs of the junctions that go (expect 6), %s grove trees inside (expect 41), %s of %s standing buildings; %s lights in all",
		n0(#P.roads), table.concat(Z.goneChains, " "), n0(#P.pieces), n0(Z.cutX), n0(#P.signals), n0(#P.stops), n0(#P.woods), n0(#P.buildings), n0(#Z.goesBuildings), n0(P.lights))
	say("AeroEast's stop sign at C2JE (it stays): %s", if P.keepStop then "found" else "NOT FOUND")
	for _, m in P.missing do say("  missing (moved or renamed since the measure?): %s", m) end
	if #P.other > 0 then
		say("STOP: %s parts stand inside the district that no plan names (\"clear\" refuses: look at each; _G.MX_Z5Force = true to go on):", n0(#P.other))
		for i, d in P.other do
			if i <= 40 then say("  %s at (%s, %s, %s)", d:GetFullName(), n0(d.Position.X), n0(d.Position.Y), n0(d.Position.Z)) end
		end
	else
		say("unplanned things inside the district: none")
	end
	-- what stands within 40 of each fork and within 60 of the beltway's inner barrier
	local forks = { Z.junctions.FN, Z.junctions.FS }
	local nearF, nearB = {}, {}
	local belt = Z.belt
	local function beltD(x: number, z: number): number
		local best = math.huge
		for i = 1, #belt // 2 - 1 do
			local ax, az, bx, bz = belt[2 * i - 1], belt[2 * i], belt[2 * i + 1], belt[2 * i + 2]
			local dx, dz = bx - ax, bz - az
			local l2 = dx * dx + dz * dz
			local u = if l2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / l2, 0, 1) else 0
			best = math.min(best, math.sqrt((ax + dx * u - x) ^ 2 + (az + dz * u - z) ^ 2))
		end
		return best
	end
	local k = 0
	for _, d in map:GetDescendants() do
		k += 1
		breathe(k, 20000)
		if not (d:IsA("BasePart") or (d:IsA("Model") and d.Parent and not d.Parent:IsA("Model"))) then continue end
		local p = posOf(d)
		if not p then continue end
		for fi, f in forks do
			if near(p, { f.x, f.z }, 40) then
				local key = d.Parent and d.Parent:GetFullName() .. " " .. d.Name or d.Name
				nearF[fi .. " " .. key] = (nearF[fi .. " " .. key] or 0) + 1
			end
		end
		if Z.inOutline(p.X, p.Z) then
			local bd = beltD(p.X, p.Z)
			if bd > 33 and bd < 33 + 2 + 60 then
				local key = (if d.Parent then d.Parent:GetFullName() else "?") .. " " .. d.Name
				nearB[key] = (nearB[key] or 0) + 1
			end
		end
	end
	say("within 40 of the forks (1 north, 2 south):")
	local rows = {}
	for key, n in nearF do table.insert(rows, ("  %s x%d"):format(key, n)) end
	table.sort(rows)
	for _, r in rows do table.insert(out, r) end
	say("within 60 of the beltway's inner barrier (inside the edge):")
	rows = {}
	for key, n in nearB do table.insert(rows, ("  %s x%d"):format(key, n)) end
	table.sort(rows)
	for _, r in rows do table.insert(out, r) end
	-- anything standing in a new deck's way at its height (what "clear" leaves)
	local planned = {}
	for _, list in { P.roads, P.pieces, P.signals, P.stops, P.woods, P.buildings } do
		for _, inst in list do
			planned[inst] = true
			for _, d in inst:GetDescendants() do planned[d] = true end
		end
	end
	local quads = newQuads()
	local inWay = {}
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace.Terrain }
	for qi, q in quads do
		local c = (q[1] + q[3]) / 2
		local d = q[3] - q[1]
		local len = math.max((q[2] - q[1]).Magnitude, (q[4] - q[1]).Magnitude, d.Magnitude)
		local y = (q.y1 + q.y2) / 2 + W.TOP
		for _, part in workspace:GetPartBoundsInRadius(V3(c.X, y + 4, c.Z), len / 2 + 2, params) do
			if planned[part] or not part:IsDescendantOf(map) then continue end
			local p = part.Position
			if inQuad(q, flat(p), 0.5) and math.abs(p.Y - quadTop(q, flat(p))) < 6 then
				local full = part:GetFullName()
				-- (City 2's own ground-level pieces where the new decks begin: the seam junctions' decks, Shore Drive, the beltway)
				if not (string.find(full, "Roads.City2.", 1, true) and (p.X < Z.cutX + 30 or p.X > 12840)) then inWay[full] = true end
			end
		end
		breathe(qi, 40)
	end
	local wayList = {}
	for f in inWay do table.insert(wayList, f) end
	table.sort(wayList)
	if #wayList > 0 then
		say("STOP: %s things stand in a new deck's way at its height (after \"clear\"):", n0(#wayList))
		for i, f in wayList do
			if i <= 30 then say("  %s", f) end
		end
	else
		say("in a new deck's way: nothing")
	end
	-- the catalogue and the kit
	local missing = {}
	for _, b in Z.buildings do
		if b.kind == "Pack" and not proto(b.model) then table.insert(missing, b.id .. " (" .. b.model .. ")") end
	end
	local K = cityKit()
	say("to lay: %s chains at their heights, %s sidewalk pieces (%s whole, %s cut), %s wall pieces, %s parapets, %s pavings, %s buildings (%s Pack missing %s; the kit with its look \"halo\": %s), %s trees (Fall %s / %s), %s benches, THE RING (%s segments), the plaza and fountain",
		n0(#Z.chains), n0(#Z.walkQ + #Z.walkP), n0(#Z.walkQ), n0(#Z.walkP), n0(#Z.walls), n0(#Z.parapets), n0(#Z.pavings), n0(#Z.buildings), n0(#missing),
		table.concat(missing, " "), if K then "found" else "MISSING (78_citykit.lua without the halo row: the kit buildings would be left out)", n0(#Z.trees),
		if fall("Tree1") then "Tree1" else "NO Tree1", if fall("Tree3") then "Tree3" else "NO Tree3", n0(#Z.benches), n0(#ringSegments()))
	-- THE BUDGET (forecast): now - what clear takes + the new roads (40_roads' rule: a box chord 1 part, a curved one 4;
	-- its lamps 3 parts and 1 light every lampStep a side) + what apply lays
	local skip = {}
	for inst in planned do skip[inst] = true end
	local now = binsOf({ workspace }, skip)
	local roadItems, lampItems = {}, {}
	for _, n in Z.chains do
		local ch = chainOf(n)
		local pts = {}
		for i, p in ch.pts do pts[i] = V3(p.X, 0, p.Z) end
		local secs = L.sections(pts, nil, false)
		local along = 0
		for i = 1, #pts - 1 do
			local mid = (pts[i] + pts[i + 1]) / 2
			table.insert(roadItems, { mid.X, mid.Z, if L.isBox(secs[i], secs[i + 1]) then 1 else 4, "deck", i })
			along += (pts[i + 1] - pts[i]).Magnitude
		end
		local nl = math.floor(2 * along / (ch.lampStep or 170))
		for kk = 1, nl do
			local s, acc = (kk - 0.5) * along / nl, 0
			for i = 1, #pts - 1 do
				local l = (pts[i + 1] - pts[i]).Magnitude
				if acc + l >= s then
					local p = pts[i]:Lerp(pts[i + 1], (s - acc) / math.max(l, 1e-6))
					table.insert(roadItems, { p.X, p.Z, 3, "lamp", kk })
					table.insert(lampItems, { p.X, p.Z, 1, "light", kk })
					break
				end
				acc += l
			end
		end
	end
	local rbins, lbins = binItems(roadItems), binItems(lampItems)
	local pbins = binItems(plannedItems({}, {}))
	say("THE BUDGET (forecast; the caps 12,500 parts and 165 lights within 1,024; apply keeps %s parts of margin and drops what does not fit):", n0(MARGIN))
	local worst, wl = 0, 0
	for _, p in points() do
		local np, nl = sumAt(now, p[1], p[2])
		local tot = np + (sumAt(rbins, p[1], p[2])) + (sumAt(pbins, p[1], p[2]))
		local lights = nl + (sumAt(lbins, p[1], p[2]))
		worst, wl = math.max(worst, tot), math.max(wl, lights)
		if p[3] == 1 then say("  %-14s (%s, %s): now without what goes %s parts / %s lights -> after %s / %s", p[4], n0(p[1]), n0(p[2]), n0(np), n0(nl), n0(tot), n0(lights)) end
	end
	say("  the most over the district's grid: %s parts, %s lights", n0(worst), n0(wl))
	local laid = 0
	local root = map.Roads:FindFirstChild(ROOT)
	for _, n in Z.chains do
		if root and root:FindFirstChild(n) then laid += 1 end
	end
	say("chains of these names standing now: %s of %s; RoadNetwork's CITY2 block cut: %s", n0(laid), n0(#Z.chains),
		tostring(Cut.isNetCut(string.gsub(SES:GetEditorSource(game.ReplicatedStorage.Shared.RoadNetwork), "\r", ""))))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "clear"
----------------------------------------------------------------------------------------------------------------------------
if mode == "clear" then
	local P = plan()
	if #P.other > 0 and not _G.MX_Z5Force then
		return ("not cleared: %s unplanned parts stand inside the district (run \"dry\" to see them; _G.MX_Z5Force = true to go on)"):format(n0(#P.other))
	end
	local rec = C.removed(REC)
	rec:SetAttribute("OldLights", (rec:GetAttribute("OldLights") or 0) + P.lights)
	C.waypoint("Before Halo City DOUBLE HELIX clear")
	local k = 0
	local counts = {}
	for key, list in { roads = P.roads, pieces = P.pieces, signals = P.signals, stops = P.stops, woods = P.woods, buildings = P.buildings } do
		counts[key] = #list
		for _, inst in list do
			C.takeOut(inst, REC)
			k += 1
			breathe(k, 25)
		end
	end
	C.waypoint("Halo City DOUBLE HELIX clear")
	say("moved to ServerStorage.MXRemoved.%s: %s road folders, %s pieces of OuterN / OuterS, %s light poles, %s stop signs, %s grove trees, %s buildings: %s in all; their lights %s",
		REC, n0(counts.roads), n0(counts.pieces), n0(counts.signals), n0(counts.stops), n0(counts.woods), n0(counts.buildings), n0(k), n0(P.lights))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "terrain": every voxel column of the district from W.height (its own ground first), the ground before kept once
----------------------------------------------------------------------------------------------------------------------------
local Y0, Y1 = -40, 32
local function gridBox(): (number, number, number, number)
	local g = Z.grid
	return g.x0, g.x0 + 4 * g.nx, g.z0, g.z0 + 4 * g.nz
end
if mode == "terrain" then
	local T = workspace.Terrain
	local x0, x1, z0, z1 = gridBox()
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
	local MATS = { Ground = MAT.Ground, Grass = MAT.Grass, Pavement = MAT.Pavement, Rock = MAT.Rock }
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
							mats[i][j][k] = if o > 0 then (MATS[m] or MAT.Grass) else MAT.Air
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
	say("ground written: %s columns in %s tiles (the district's; every other column of each tile written back as it was), from %.1f to %.1f",
		n0(cols), n0(tiles), lo, hi)
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "roads": 40_roads.lua one chain at a time (its own background job, waited for)
----------------------------------------------------------------------------------------------------------------------------
if mode == "roads" then
	local fails = {}
	for i, n in Z.chains do
		C.run("40_roads.lua", "apply", n)
		local st = _G.MX_Roads
		local t0 = os.clock()
		while st and not st.finished and os.clock() - t0 < 300 do task.wait(0.2) end
		if not st or not st.finished or st.err then table.insert(fails, n .. ": " .. tostring(st and st.err or "not finished")) end
	end
	say("laid: %s chains (40_roads.lua \"apply\" each, at their heights, into Map.Roads.%s); failed: %s", n0(#Z.chains), ROOT, if #fails == 0 then "none" else table.concat(fails, "; "))
	say("next: \"netcut\", then 60_world.lua \"net\" (main), then the rural's \"net\" again (trap 1), the pole sync (tools/z5_sync_poles.lua), then \"apply\"")
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "apply"
----------------------------------------------------------------------------------------------------------------------------
if mode == "apply" then
	local root = map.Roads:FindFirstChild(ROOT)
	local missingRoads = {}
	for _, n in Z.chains do
		if not (root and root:FindFirstChild(n)) then table.insert(missingRoads, n) end
	end
	if #missingRoads > 0 then return "not applied: the new roads are not laid (\"roads\" first): " .. table.concat(missingRoads, " ") end
	local RN = require(game.ReplicatedStorage.Shared.RoadNetwork:Clone())
	if not (RN.Nodes[Z.prefix .. "FN"] and RN.Nodes.C2G10250_576 and (RN.Nodes.C2G10250_576 - V3(Z.junctions.XC.x, 0, Z.junctions.XC.z)).Magnitude < 1) then
		return "not applied: the road data has not the district's network (\"netcut\", then 60_world.lua \"net\" for main first)"
	end
	local existing = map:FindFirstChild("MXBuildings") and map.MXBuildings:FindFirstChild(NAME)
	if existing and #existing:GetChildren() > 0 then return "not applied: Map.MXBuildings." .. NAME .. " stands already (\"undo\" first)" end
	local now = binsOf({ workspace })
	local caps, dropped, log, worst, wp = fitBudget(now)
	C.waypoint("Before Halo City DOUBLE HELIX apply")
	local B = L.folder(L.folder(map, "MXBuildings"), NAME, true)
	local LAND = L.folder(L.folder(map, "MXLand"), NAME, true)
	local fails = {}
	local function try(what: string, f: () -> ())
		local ok, err = pcall(f)
		if not ok then table.insert(fails, what .. ": " .. tostring(err)) end
	end
	local rng = Random.new(20261124)
	local counts = { walk = 0, cut = 0, bridgeWalk = 0, walls = 0, wallParts = 0, parapets = 0, pave = 0, plaza = 0, ring = 0, fountain = 0, trees = 0, benches = 0 }
	local PAVE = { Name = "Sidewalk", Material = MAT.Cobblestone, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk, CastShadow = false, CanTouch = false,
		Anchored = true, Tags = { "PerfNoRoadShadow" } }

	-- SIDEWALKS: whole pieces climbing with their street (level across), cut pieces as triangles through their corners' tops
	try("sidewalks", function()
		local f = L.folder(LAND, "Sidewalks")
		for i, r in Z.walkQ do
			local q = { V3(r[1], 0, r[2]), V3(r[3], 0, r[4]), V3(r[5], 0, r[6]), V3(r[7], 0, r[8]) }
			counts.walk += walkPiece3(q, r[9], r[10], r[11], PAVE, f)
			if r[11] > 2 then counts.bridgeWalk += 1 end
			breathe(i, 40)
		end
		for i, r in Z.walkP do
			local thick = r[1]
			local vs = {}
			for k = 2, #r, 3 do table.insert(vs, V3(r[k], r[k + 2], r[k + 1])) end
			for k = 2, #vs - 1 do counts.walk += tri3(vs[1], vs[k], vs[k + 1], thick, PAVE, f) end
			counts.cut += 1
			breathe(i, 20)
		end
	end)

	-- THE RETAINING WALLS (a Model per run: the ride-wall pass measures each as a building), the bridges' parapets
	try("walls", function()
		local runs = {}
		for i, w in Z.walls do
			local run = runs[w[11]]
			if not run then
				run = L.model(B, ("Wall_%03d"):format(w[11]))
				run:SetAttribute("MX", true)
				run:SetAttribute("Z5", "retaining wall")
				runs[w[11]] = run
				counts.walls += 1
			end
			counts.wallParts += wallPiece(w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8], w[9], w[10],
				C.with(C.WALL, { Name = "RetainingWall", CanCollide = true, CanTouch = false, Anchored = true, CastShadow = true }), run)
			breathe(i, 40)
		end
		local pf = L.folder(LAND, "Parapets")
		for i, p in Z.parapets do
			local a, b = V3(p[1], p[5] + 3.5, p[2]), V3(p[3], p[6] + 3.5, p[4])
			L.beam(a, b, 1.2, 4.7, Vector3.yAxis, { Name = "Parapet", Material = MAT.Concrete, Color = RGB(204, 208, 214), CastShadow = false, CanTouch = false,
				Anchored = true, Parent = pf }, 0.02)
			counts.parapets += 1
		end
	end)

	-- PAVINGS: the six courts at their pads, the three lots (finished small squares, no sign: their door kept as attributes for
	-- the later bank / shops job), HALO GREEN's plaza (one disc) and its two paths; all 1.8 thick, their tops flush with the
	-- sidewalks
	try("pavings", function()
		local f = L.folder(LAND, "Pavings")
		for _, pv in Z.pavings do
			local q = pv.q
			local a, b, d = V3(q[1], 0, q[2]), V3(q[3], 0, q[4]), V3(q[7], 0, q[8])
			local c = V3((q[1] + q[5]) / 2, pv.top - 0.9, (q[2] + q[6]) / 2)
			local u = (b - a)
			local p = L.part({ Name = if pv.kind == "lot" then "Lot" else "Court", Size = V3(u.Magnitude, 1.8, (d - a).Magnitude),
				CFrame = CFrame.lookAt(c, c + (d - a).Unit), Material = if pv.kind == "lot" then MAT.Concrete else MAT.Cobblestone,
				Color = if pv.kind == "lot" then RGB(178, 182, 190) else RGB(150, 154, 162), CastShadow = false, CanTouch = false, Anchored = true, Parent = f })
			p:SetAttribute("Z5", pv.name)
			counts.pave += 1
		end
		for _, lot in Z.lots do
			for _, p in f:GetChildren() do
				if p:GetAttribute("Z5") == lot.id then
					p:SetAttribute("LotId", lot.id)
					p:SetAttribute("LotDoor", V3(lot.door[1], 0.8, lot.door[2]))
					p:SetAttribute("LotFront", V3(lot.front[1], 0, lot.front[2]))
				end
			end
		end
		local pl = Z.plaza
		L.part({ Name = "Plaza", Shape = Enum.PartType.Cylinder, Size = V3(1.8, pl.r * 2, pl.r * 2), CFrame = CFrame.new(pl.x, pl.top - 0.9, pl.z) * CFrame.Angles(0, 0, math.pi / 2),
			Material = MAT.Cobblestone, Color = RGB(196, 200, 206), CastShadow = false, CanTouch = false, Anchored = true, Parent = f })
		counts.plaza += 1
		for _, pa in Z.paths do
			local a, b = V3(pa[1], pl.top, pa[2]), V3(pa[3], pl.top, pa[4])
			L.beam(a, b, pa[5], 1.8, Vector3.yAxis, { Name = "Path", Material = MAT.Cobblestone, Color = RGB(196, 200, 206), CastShadow = false, CanTouch = false,
				Anchored = true, Parent = f }, 0)
			counts.plaza += 1
		end
	end)

	-- THE FOUNTAIN on the plaza: a rim of twelve stones, the water, and in the middle a small double helix (two strands of
	-- cubes round a pole, a cyan and a pink, the district's own sign: lit by self, no Light)
	try("the fountain", function()
		local fo = Z.fountain
		local m = L.model(B, "Fountain")
		m:SetAttribute("MX", true)
		m:SetAttribute("Z5", "HALO GREEN's fountain")
		local top = Z.plaza.top
		local c = V3(fo.x, top, fo.z)
		local STONE = { Material = MAT.Concrete, Color = RGB(206, 210, 216), CanTouch = false, Anchored = true, CastShadow = false, Parent = m }
		for k = 0, 11 do
			local a0, a1 = math.rad(k * 30), math.rad(k * 30 + 30)
			local p0 = c + V3(math.cos(a0), 0, math.sin(a0)) * (fo.r - 0.8)
			local p1 = c + V3(math.cos(a1), 0, math.sin(a1)) * (fo.r - 0.8)
			local mid = (p0 + p1) / 2
			L.part(C.with(STONE, { Name = "FountainRim", Size = V3(1.6, 1.8, (p1 - p0).Magnitude + 0.4), CFrame = CFrame.lookAt(mid + V3(0, 0.9, 0), p1 + V3(0, 0.9, 0)) }))
			counts.fountain += 1
		end
		L.part({ Name = "FountainWater", Shape = Enum.PartType.Cylinder, Size = V3(1.2, (fo.r - 1.6) * 2, (fo.r - 1.6) * 2), CFrame = CFrame.new(c + V3(0, 0.55, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Material = MAT.Glass, Color = RGB(90, 170, 210), Transparency = 0.25, CanCollide = false, CanTouch = false, Anchored = true, CastShadow = false, Parent = m })
		L.part(C.with(STONE, { Name = "HelixPole", Shape = Enum.PartType.Cylinder, Size = V3(16, 1.2, 1.2), CFrame = CFrame.new(c + V3(0, 8, 0)) * CFrame.Angles(0, 0, math.pi / 2) }))
		counts.fountain += 2
		for s = 0, 1 do
			local col = if s == 0 then RGB(70, 226, 255) else RGB(255, 96, 200)
			for j = 0, 7 do
				local a = math.rad(j * 45 + s * 180)
				local p = c + V3(math.cos(a) * 2.6, 2 + j * 1.8, math.sin(a) * 2.6)
				-- (L.neon: the lib's matte stand-in for Neon, user 2026-10-20: no Neon on the map, no Light)
				L.neon({ Name = "HelixBead", Size = V3(1.1, 1.1, 1.1), CFrame = CFrame.new(p) * CFrame.Angles(0, a, math.rad(45)), Color = col, Parent = m })
				counts.fountain += 1
			end
		end
	end)

	-- THE RING: an upright ring astride AeroEast (its plane square to the road; its feet beside the sidewalks, its lowest
	-- arc in the ground), its segments solid, a cyan line round its outer rim (L.neon: matte, no Light)
	try("THE RING", function()
		local R = Z.ring
		local m = L.model(B, "TheRing")
		m:SetAttribute("MX", true)
		m:SetAttribute("Z5", "THE RING")
		local thick = R.rOut - R.rIn
		local centre = V3(R.x, R.hc, R.z)
		for _, sg in ringSegments() do
			local mid = (sg.p0 + sg.p1) / 2
			local along = (sg.p1 - sg.p0)
			local outward = (mid - centre).Unit
			-- (its local Y outward, its local X along the road (the ring's depth); the Z axis right-handed from those two:
			-- along the ring)
			local cf = CFrame.fromMatrix(mid, outward:Cross(along.Unit).Unit, outward)
			L.part({ Name = "RingSegment", Size = V3(R.depth, thick, along.Magnitude + 0.6), CFrame = cf, Material = MAT.Metal, Color = RGB(214, 218, 226),
				CanCollide = true, CanTouch = false, Anchored = true, CastShadow = true, Parent = m })
			L.neon({ Name = "RingLine", Size = V3(R.depth * 0.5, 0.4, along.Magnitude + 0.6), CFrame = cf * CFrame.new(0, thick / 2 + 0.15, 0),
				Color = RGB(70, 226, 255), Parent = m })
			counts.ring += 2
		end
	end)

	-- BUILDINGS: each on its pad, its front to its street or its court; the Pack's by L.realBuilding (lights out), the kit's
	-- by Kit.build (look "halo", its seed, its part cap)
	local K = cityKit()
	local stood, notBuilt, lightsOut, kitParts = 0, {}, 0, 0
	try("buildings", function()
		for i, b in Z.buildings do
			if dropped["b" .. i] then
				table.insert(notBuilt, b.id .. " (left out: the budget)")
				continue
			end
			local f = V3(b.fx, 0, b.fz).Unit
			local u = V3(-f.Z, 0, f.X)
			local m
			local door = 7.5
			if b.kind == "Pack" then
				local pr = proto(b.model)
				if not pr then
					table.insert(notBuilt, b.id .. " (" .. b.model .. " missing)")
					continue
				end
				local rr = Random.new(i * 7919 + 55)
				m = L.realBuilding(pr, V3(b.x, b.pad, b.z), f, b.scale, B, rr, 0.12)
				for _, x in m:GetDescendants() do
					if x:IsA("Light") then
						x:Destroy()
						lightsOut += 1
					end
				end
				door = b.door or 10 * b.scale
			else
				if not K then
					table.insert(notBuilt, b.id .. " (the city kit with its look \"halo\" is not there)")
					continue
				end
				local km, info = K.build(kitSpec(b, caps[b.id]))
				km:PivotTo(CFrame.fromMatrix(V3(b.x, b.pad, b.z), u, Vector3.yAxis, -f))
				km.Parent = B
				m = km
				door = (info and info.door) or 7.5
				kitParts += (info and info.parts) or 0
			end
			m.Name = b.id
			m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(b.x, b.z, u.X, u.Z, b.w / 2, b.d / 2))
			m:SetAttribute("Kind", b.kind)
			m:SetAttribute("Scale", if b.kind == "Pack" then b.scale else 1)
			m:SetAttribute("Door", door)
			m:SetAttribute("Base", b.pad)
			m:SetAttribute("Style", "Helix")
			m:SetAttribute("Street", b.street)
			m:SetAttribute("MX", true)
			m:SetAttribute("Z5", b.id)
			if b.kind == "Pack" then m:SetAttribute("Model", b.model) else m:SetAttribute("Look", "halo") end
			stood += 1
			breathe(i, 3)
		end
	end)

	-- TREES (MapProps.Fall on the ground the layout wrote: no ray at a part laid in this run), BENCHES
	try("trees", function()
		local f = L.folder(LAND, "Trees")
		for i, t in Z.trees do
			if dropped["t" .. i] then continue end
			local pr = fall(t[4])
			if pr then
				local sc = rng:NextNumber(0.95, 1.2)
				local g = t[3]
				local tree = L.place(pr, V3(t[1], g - (L.EMBED[pr.Name] or 0.5) * sc, t[2]), rng:NextNumber(0, math.pi * 2), sc, f)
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
			breathe(i, 10)
		end
		local bf = L.folder(LAND, "Benches")
		for _, bn in Z.benches do
			local p = V3(bn[1], bn[3], bn[2])
			bench(CFrame.lookAt(p, p + V3(bn[4], 0, bn[5])), bf)
			counts.benches += 1
		end
	end)

	-- LIGHTS at the two crossings (the poles built from the road data: SignalJunction / SignalPhase / SignalOffset), STOP
	-- signs at the district's own junctions (city2/45_signals.lua: what RoadNetwork.approachControl puts under "stop")
	local signs = "not run"
	try("lights and stop signs", function()
		signs = tostring(C.city2("45_signals.lua", { root = ROOT, prefix = Z.prefix, lights = { "C2G9800_576", "C2G10250_576" }, signals = "SignalsDH", stops = "StopSignsDH" }))
	end)
	C.waypoint("Halo City DOUBLE HELIX apply")
	say("DOUBLE HELIX: sidewalks %s parts (%s cut pieces, %s on the bridges), retaining walls %s runs (%s parts), parapets %s, pavings %s, the plaza %s parts, the fountain %s, THE RING %s",
		n0(counts.walk), n0(counts.cut), n0(counts.bridgeWalk), n0(counts.walls), n0(counts.wallParts), n0(counts.parapets), n0(counts.pave), n0(counts.plaza),
		n0(counts.fountain), n0(counts.ring))
	say("buildings %s stood of %s (%s lights taken out; the kit's %s parts), trees %s, benches %s", n0(stood), n0(#Z.buildings), n0(lightsOut), n0(kitParts),
		n0(counts.trees), n0(counts.benches))
	say("THE BUDGET: after the drops the most within 1,024 is %s under %s (%s of margin kept) at (%s, %s); drops: %s", n0(-worst), n0(BUDGET - MARGIN), n0(MARGIN),
		n0(wp[1]), n0(wp[2]), n0(#log))
	for _, s in log do say("  DROP %s", s) end
	for _, s in notBuilt do say("  NOT BUILT %s", s) end
	say("lights and stop signs: %s", signs)
	for _, s in fails do say("FAILED %s", s) end
	say("next: \"mapcut\"; 75_map.lua \"apply\" (main), then the east's again (trap 2); 80_ridewalls.lua (its MORE list must name { \"MXBuildings\", \"%s\" }), then build/map/breakables.lua; then \"check\"", NAME)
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
	for _, n in Z.chains do
		local f = root and root:FindFirstChild(n)
		if f then
			laid += 1
			parts += #f:GetDescendants()
		else
			flag("chain %s not laid", n)
		end
	end
	say("new chains laid: %s of %s (%s instances)", n0(laid), n0(#Z.chains), n0(parts))
	local c2 = map.Roads:FindFirstChild("City2")
	for _, n in Z.goneChains do
		if c2 and c2:FindFirstChild(n) then flag("City 2's %s still stands", n) end
	end
	local landF = map.MXLand:FindFirstChild(NAME)
	local bldF = map.MXBuildings:FindFirstChild(NAME)
	-- nothing of this builder on a new deck at its height (the bridges' sidewalks and parapets stand over the lower road)
	local quads = newQuads()
	local onDeck = 0
	for _, r in { bldF, landF } do
		for i, d in (if r then r:GetDescendants() else {}) do
			if d:IsA("BasePart") then
				local p = flat(d.Position)
				for _, q in quads do
					if inQuad(q, p, 0.5) and math.abs(d.Position.Y - quadTop(q, p)) < 2.5 and d.Name ~= "RingSegment" and d.Name ~= "RingLine" then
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
	-- no terrain at or over a new deck at its height: its middle line every 12 studs
	local T = workspace.Terrain
	local over, samples, worstGap = 0, 0, math.huge
	local function columnGround(x: number, z: number, nearY: number): number?
		local x0, z0 = 4 * math.floor(x / 4), 4 * math.floor(z / 4)
		local y0 = 4 * math.floor((nearY - 10) / 4)
		local v = T:ReadVoxelChannels(Region3.new(V3(x0, y0, z0), V3(x0 + 4, y0 + 20, z0 + 4)), 4, { "SolidOccupancy" })
		local occ = v.SolidOccupancy
		local g: number? = nil
		for j = 1, 5 do
			local o = occ[1][j][1]
			if o > 0.02 then g = y0 + 4 * j - 2 + 4 * o end
		end
		return g
	end
	for _, n in Z.chains do
		local ch = chainOf(n)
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
						if over <= 10 then flag("terrain over %s at (%s, %s): the ground %.2f, the deck's top %.2f", n, n0(p.X), n0(p.Z), g, top) end
					end
				end
			end
		end
		task.wait()
	end
	say("terrain over a new deck: %s of %s samples (the ground nearest under a deck's top: %.2f)", n0(over), n0(samples), worstGap)
	-- THE BRIDGES: from the lower deck up to the first thing over it (18 at least); the upper deck there; its parapets
	local up = RaycastParams.new()
	up.FilterType = Enum.RaycastFilterType.Include
	up.FilterDescendantsInstances = { map.Roads, landF or map.Roads, bldF or map.Roads }
	for _, b in Z.bridges do
		-- (probes ON the lower road's deck: along it 20 either side of the crossing, across it 18 either side of its middle)
		local lo = chainOf(b.lower)
		local X = V3(b.x, 0, b.z)
		local best, along = math.huge, Vector3.xAxis
		for i = 2, #lo.pts do
			local a, c = flat(lo.pts[i - 1]), flat(lo.pts[i])
			local d = c - a
			local u = math.clamp((X - a):Dot(d) / math.max(1e-6, d:Dot(d)), 0, 1)
			local dist = (a + d * u - X).Magnitude
			if dist < best then best, along = dist, d.Unit end
		end
		local across = V3(-along.Z, 0, along.X)
		local clearMin = math.huge
		local floorY = b.yLo + W.TOP
		for _, s in { -20, 0, 20 } do
			for _, t in { -18, 0, 18 } do
				local p = X + along * s + across * t
				local hit = workspace:Raycast(V3(p.X, floorY + 0.6, p.Z), V3(0, 40, 0), up)
				if hit and hit.Position.Y - floorY < 30 then clearMin = math.min(clearMin, hit.Position.Y - floorY) end
			end
		end
		local deckHit = workspace:Raycast(V3(b.x, b.yUp + 6, b.z), V3(0, -8, 0), up)
		say("%s: %s over %s, clear at the least %.2f (18 at least), the upper deck at the crossing %s", b.name, b.upper, b.lower, if clearMin < math.huge then clearMin else -1,
			if deckHit then ("%.2f"):format(deckHit.Position.Y) else "NOT FOUND")
		if clearMin < 18 then flag("%s: only %.2f clear", b.name, clearMin) end
		if not deckHit or math.abs(deckHit.Position.Y - (b.yUp + W.TOP)) > 0.2 then flag("%s: the upper deck is not at its height", b.name) end
	end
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
	for _, w in Z.walls do expectParts += if math.abs(w[9] - w[10]) > 0.05 then 2 else 1 end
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
	-- ON THE GROUND: trees and benches by their lowest point against their ground (the layout's at their spot; a lot's paving
	-- under a lot's), none 0.3+ over or 0.6+ into it; buildings by their own parts' lowest point against their pad
	local floating, sunk, judged = 0, 0, 0
	-- (what a prop may stand on: the decks, the sidewalks, the pavings, the plaza; never another prop)
	local floorList = { map.Roads }
	for _, f in (if landF then landF:GetChildren() else {}) do
		if f.Name ~= "Trees" and f.Name ~= "Benches" then table.insert(floorList, f) end
	end
	local floors = RaycastParams.new()
	floors.FilterType = Enum.RaycastFilterType.Include
	floors.FilterDescendantsInstances = floorList
	for _, fname in { "Trees", "Benches" } do
		local f = landF and landF:FindFirstChild(fname)
		for i, m in (if f then f:GetChildren() else {}) do
			local low = lowestOf(footParts(m))
			if low then
				local pv = m:GetPivot().Position
				local g = W.height(pv.X, pv.Z)
				local ray = workspace:Raycast(V3(pv.X, low.Y + 3, pv.Z), V3(0, -8, 0), floors)
				if ray and ray.Position.Y > g and ray.Position.Y < low.Y + 3 then g = ray.Position.Y end
				judged += 1
				if low.Y - g > 0.3 then
					floating += 1
					if floating <= 6 then flag("floating: %s %.2f over its ground", m:GetFullName(), low.Y - g) end
				elseif g - low.Y > 0.6 and fname == "Benches" then
					sunk += 1
					if sunk <= 6 then flag("sunk: %s %.2f into its ground", m:GetFullName(), g - low.Y) end
				end
			end
			breathe(i, 200)
		end
	end
	local bFloat, bSunk, underScale, packN, kitN = 0, 0, 0, 0, 0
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
				if bFloat <= 5 then flag("floating: building %s, its lowest part %.2f over its pad", m.Name, o) end
			elseif o < -3 then
				bSunk += 1
				if bSunk <= 5 then flag("sunk: building %s, its lowest part %.2f under its pad", m.Name, -o) end
			end
		end
		local sc = tonumber(m:GetAttribute("Scale"))
		local door = tonumber(m:GetAttribute("Door")) or 0
		if kind == "Pack" then
			packN += 1
			if not (sc and sc >= 0.62 - 1e-6) or door < 6.2 - 1e-6 then
				underScale += 1
				flag("building %s (Pack x%s, door %.1f): under the scale rule", m.Name, tostring(sc), door)
			end
		else
			kitN += 1
			if not (sc and sc >= 0.9 - 1e-6 and sc <= 1.1 + 1e-6) or door < 6.2 - 1e-6 then
				underScale += 1
				flag("building %s (the kit's x%s, door %.1f): under the scale rule", m.Name, tostring(sc), door)
			end
		end
		breathe(i, 20)
	end
	say("on the ground: %s props judged, %s floating, %s sunk; buildings %s floating, %s sunk", n0(judged), n0(floating), n0(sunk), n0(bFloat), n0(bSunk))
	say("buildings: Pack %s (x0.62 and more), the kit's %s (x1, doors 7.5); under the scale rule: %s", n0(packN), n0(kitN), n0(underScale))
	-- THE FORKS: Magenta Way's start under Cyan Way's deck (a ray down at its start face's two corners meets Cyan's first)
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Include
	down.FilterDescendantsInstances = { map.Roads }
	for _, pair in { { "FN", "HelixMagentaN", "HelixCyanN" }, { "FS", "HelixMagentaS", "HelixCyanS" } } do
		local mg = chainOf(pair[2])
		local p0, p1 = flat(mg.pts[1]), flat(mg.pts[2])
		local d = (p1 - p0).Unit
		local r = V3(-d.Z, 0, d.X)
		local hits = {}
		for _, s in { -24, 0, 24 } do
			local p = p0 + d * ((mg.trim0 or 0) + 0.5) + r * s
			local hit = workspace:Raycast(V3(p.X, 6, p.Z), V3(0, -12, 0), down)
			table.insert(hits, if hit then hit.Instance.Parent.Name else "nothing")
		end
		say("the fork %s: over Magenta Way's start face: %s", pair[1], table.concat(hits, ", "))
		for _, h in hits do
			if h ~= pair[3] then flag("the fork %s: %s over Magenta Way's start, not %s", pair[1], h, pair[3]) end
		end
	end
	-- THE LIGHTS: 4 poles at each new crossing, none left at the old ones; AeroEast's stop sign at C2JE
	local sig = map.MXLand:FindFirstChild("SignalsDH")
	local byJ = {}
	for _, m in (if sig then sig:GetChildren() else {}) do
		local j = m:GetAttribute("SignalJunction")
		byJ[j] = (byJ[j] or 0) + 1
	end
	say("light poles: C2G9800_576 %s, C2G10250_576 %s (4 each)", n0(byJ.C2G9800_576 or 0), n0(byJ.C2G10250_576 or 0))
	if (byJ.C2G9800_576 or 0) ~= 4 or (byJ.C2G10250_576 or 0) ~= 4 then flag("the lit crossings' poles") end
	local oldSig = map:FindFirstChild("City2Land") and map.City2Land:FindFirstChild("Signals")
	for _, m in (if oldSig then oldSig:GetChildren() else {}) do
		if table.find(Z.goneSignals, m:GetAttribute("SignalJunction")) then flag("an old pole of %s still stands at (%s, %s)", m:GetAttribute("SignalJunction"), n0(m:GetPivot().X), n0(m:GetPivot().Z)) end
	end
	local st = map:FindFirstChild("City2Land") and map.City2Land:FindFirstChild("StopSigns")
	local keep = false
	for _, m in (if st then st:GetChildren() else {}) do
		local b = m:GetAttribute("Base")
		if typeof(b) == "Vector3" and near(b, Z.keepStop, 3) then keep = true end
	end
	say("AeroEast's stop sign at C2JE: %s", if keep then "stands" else "MISSING")
	if not keep then flag("AeroEast's stop sign at C2JE is gone") end
	-- the lights of the district against what went
	local nl = 0
	for _, n in Z.chains do
		local f = root and root:FindFirstChild(n)
		if f then
			local _, ls = C.count(f)
			nl += ls
		end
	end
	for _, r in { bldF, landF, sig, map.MXLand:FindFirstChild("StopSignsDH") } do
		if r then
			local _, ls = C.count(r)
			nl += ls
		end
	end
	local rec = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
	local oldL = rec and rec:GetAttribute("OldLights")
	say("lights of the district: %s (what it took: %s)", n0(nl), if oldL then n0(oldL) else "not recorded")
	-- parts and lights within 1,024 of the seven circles and over the district
	local bins = binsOf({ workspace })
	local mp, ml, mpp, mlp = -1, -1, { 0, 0 }, { 0, 0 }
	for _, p in points() do
		local np, nll = sumAt(bins, p[1], p[2])
		if p[3] == 1 then say("  within 1,024 of %-14s %s parts, %s lights", p[4], n0(np), n0(nll)) end
		if np > mp then mp, mpp = np, p end
		if nll > ml then ml, mlp = nll, p end
	end
	say("the most within 1,024 over the district: %s parts at (%s, %s), %s lights at (%s, %s) (the budget: 12,500 and 165)", n0(mp), n0(mpp[1]), n0(mpp[2]), n0(ml), n0(mlp[1]), n0(mlp[2]))
	if mp > BUDGET then flag("parts over 12,500 within 1,024 of (%s, %s)", n0(mpp[1]), n0(mpp[2])) end
	if ml > LIGHTS_CAP then flag("lights over 165 within 1,024 of (%s, %s)", n0(mlp[1]), n0(mlp[2])) end
	say("RESULT: %s things to look at", n0(look))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "undo"
----------------------------------------------------------------------------------------------------------------------------
C.waypoint("Before Halo City DOUBLE HELIX undo")
local gone = 0
for _, f in { map:FindFirstChild("MXBuildings") and map.MXBuildings:FindFirstChild(NAME), map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild(NAME),
	map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild("SignalsDH"), map:FindFirstChild("MXLand") and map.MXLand:FindFirstChild("StopSignsDH") } do
	if f then
		f:Destroy()
		gone += 1
	end
end
local roadsGone = 0
local mm = map.Roads:FindFirstChild(ROOT)
for _, n in Z.chains do
	local f = mm and mm:FindFirstChild(n)
	if f then
		f:Destroy()
		roadsGone += 1
	end
end
local recF = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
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
if recF then recF:SetAttribute("OldLights", nil) end
C.waypoint("Halo City DOUBLE HELIX undo")
say("undone: %s folders of this builder gone, %s road folders gone, %s things of City 2 put back where they stood, the ground pasted back: %s", n0(gone), n0(roadsGone),
	n0(back), tostring(pasted))
say("next (reports/Z5.md, Undo): pre/Z5/layouts/main.lua back over layouts/main.lua; 60_world \"net\" (main), then \"netuncut\", then the rural's \"net\" again; the pole sync; \"mapuncut\"; 75_map for main, then the east's again; ride walls; breakables")
return table.concat(out, "\n")
