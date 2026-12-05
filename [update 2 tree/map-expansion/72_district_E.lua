-- map-expansion/72_district_E.lua (contract Z4b, 2026-11-23: contracts/Zb_city_district.md): everything of Summit City's
-- re-laid district HIGHSTEP (the terraces) that is not a road. Its roads are chains of the layout's block "CONTRACT Z4b"
-- (layouts/east_z4b.lua: copy it over layouts/east.lua first, the built one kept as pre/Z4b/layouts/east.lua), laid by
-- the standing 40_roads.lua; this builds round them from the same layout's W.Z4b (one source: tools/z4b_gen.py and
-- z4b_blocks.py made it, tools/z4b_check.py, z4b_network.luau, z4b_roadlay.luau and z4b_traffic.luau checked it
-- offline). Region "east" only. The run order and the undo order, with the two traps: reports/Z4b.md.
--   "dry"     what "clear" would move (the road folders of the 5 chains that go and of the 3 streets over the ridge laid
--             again whole, the fill buildings, kerb pines, roadside trees and sidewalk pieces inside the outline but
--             those on the seam's kept strips), what else stands inside (listed, never moved), what "apply" would lay.
--             Nothing written.
--   "clear"   BEFORE the terrain and the roads: all that MOVED to ServerStorage.MXRemoved.DistrictE (attribute
--             MXParent: where each stood), yielding every 25. Run again it moves only what still stands.
--   "terrain" after "clear", BEFORE the roads: the ground inside the outline written again from the layout's W.height
--             (the ridge's west flank as steps: the foot at 0, the terraces at 30 and 60, the crest at 90; the decks'
--             beds and benches), tile by tile (256 x 256 studs, y -8 .. 104), each tile's ground as it was kept first
--             (Terrain:CopyRegion, MXRemoved.DistrictE.Ground, attribute Corner; a tile kept once is never copied
--             again); only the columns inside the outline change. Yields after every tile.
--   "roads"   the 23 new chains and the 3 streets over the ridge (40_roads.lua "apply" one chain at a time, each waited
--             for). Refused while an old road folder of the district still stands ("clear" first).
--   "apply"   AFTER the roads, 60_world "net" / "slip" for the east (then the rural's "net": the trap) and 45_signals for
--             the east (its grid ET: the district's stop signs): the terrace walls and their piers, the sidewalks (0.8
--             over their street, 2 thick or down to the ground under them), the pavings (courts, yards, car parks with
--             painted bays, Bell Square), the buildings (chalets, the town hall, the inn and the barns of parts; the
--             lower town's catalogue buildings by L.realBuilding in Summit's colours, no light), the bell tower, the
--             fountain, the pines, the props (benches, lamps, market umbrellas and their tables, fences panel by panel,
--             crates, woodpiles, planters: each a crashable unit). Owns Map.MXBuildings.DistrictE (every building and
--             the bell tower: 80_ridewalls.lua's MORE list needs { "MXBuildings", "DistrictE" }) and Map.MXLand.DistrictE.
--   "check"   read only, after "apply", the ride walls and build/map/breakables.lua: every chain laid, the east halves
--             of the 3 streets over the ridge part for part as they were, nothing of this builder on a deck, no terrain
--             over a deck, every terrace wall standing on its step, every prop crashable and on its ground (0.3 over,
--             0.6 into), BRAM's spot, the bank and stores, parts and lights within 1,024 (the most).
--   "undo"    this builder's folders (and 45_signals' SignalsET / StopSignsET: the district's grid) gone, the new chains'
--             road folders and the 3 streets' new folders gone, everything
--             in MXRemoved.DistrictE put back where it stood, the ground tiles pasted back. Then the layout back
--             (pre/Z4b/layouts/east.lua over layouts/east.lua) and the network: reports/Z4b.md "Undo".
-- Nothing here touches 57_fill / 50_sidewalks / 58_roadside / 45_signals' folders but by moving children out (undo puts
-- them back). Never run 57_fill, 50_sidewalks or 58_roadside for the east again while Highstep stands.
--
-- CONTRACT H1 (2026-11-23, contracts/H1_city_kit.md, report reports/H1.md section 8; the pre-H1 file: pre/H1/72_district_E.lua):
-- the user, shown the 10-part chalets: "these building models are way too basic referenece the models in the city and
-- make them more like that". Every part-built building of the district (the chalets, the town hall, the inn, the barns)
-- is now a building of the CITY KIT (78_citykit.lua, look "alpine": the Prefab kit's own walls, windows, doors, corners
-- and trims, a stone ground storey, timber or render above, steep snow roofs, balconies, shutters): front to its street,
-- foot on its shelf, inside its lot; two lots side by side in one row are ONE bigger building where they fit (the user:
-- "less buildings"). The plan is pure (kitPlan below: the lots, the merges, every building's size, place and part cap,
-- checked against the district's sidewalks, decks, terrace walls and piers, pavings, pines, props, the square's
-- landmarks, the catalogue buildings and its neighbours), so "apply" builds the kit buildings on a fresh place and:
--   "rebuild"     on a place where Highstep stands with its part-built buildings: each moved to
--                 ServerStorage.MXRemoved.DistrictE.Chalets (attribute MXParent), the kit buildings laid in
--                 Map.MXBuildings.DistrictE (attribute H1 = true). Its budget is the place's own: at every point of a
--                 64 grid 12,500 less the parts within 1,024 now less KP.margin; it tries KP.passes from the first (or
--                 from _G.MX_H1Pass) and takes the first that holds; if even the last breaks 12,500 itself it lays
--                 nothing and says where (_G.MX_H1Over = true lays it anyway). It refuses to run on a district where kit
--                 buildings already stand or part-built ones are held: "unrebuild" first.
--   "unrebuild"   the kit buildings gone, the part-built ones put back where they stood (refused when none are held:
--                 kit buildings laid by "apply" have nothing to go back to; "undo" takes the district away).
--   "rebuildplan" (read only, no instance touched; Lune runs it offline) the plan, as a table.
--   "check"       also: every building of the district is a kit building or a catalogue one (or the bell tower), each
--                 kit building's door 6.2+, its foot on its ground (rays), no two kit buildings' boxes overlapping.
local C, mode = ...
assert(C.region == "east", "72_district_E.lua builds Summit City: _G.MX_REGION = \"east\" first")
local MODES = { dry = true, clear = true, terrain = true, roads = true, apply = true, check = true, undo = true, rebuild = true, unrebuild = true, rebuildplan = true }
assert(MODES[mode], "mode: dry | clear | terrain | roads | apply | check | undo | rebuild | unrebuild | rebuildplan")
local W = C.world()
local ZE = assert(W.Z4b, "this east layout has no contract Z4b block: copy layouts/east_z4b.lua over layouts/east.lua first")
local L = C.lib()
local map = C.map
local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local V3 = Vector3.new
local RGB = Color3.fromRGB
local MAT = Enum.Material
local UP = Vector3.yAxis
local NAME = "DistrictE"
local REC = "DistrictE"
local out = {}
local function say(fmt: string, ...)
	table.insert(out, string.format(fmt, ...))
end
local function n0(v: number): string
	return string.format("%.0f", v)
end
local function f1(v: number): string
	return string.format("%.1f", v)
end
local function breathe(k: number, every: number)
	if k % every == 0 then task.wait() end
end

----------------------------------------------------------------------------------------------------------------------------
-- FLAT GEOMETRY
----------------------------------------------------------------------------------------------------------------------------
local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end
local inD = ZE.inside
-- a piece or a kerb pine on the seam's kept sidewalk strips stays where it stands
local function kept(x: number, z: number): boolean
	for _, k in ZE.keep do
		if x >= k[1] - 1 and x <= k[2] + 1 and z >= k[3] - 1 and z <= k[4] + 1 then return true end
	end
	return false
end
local function posOf(inst: Instance): Vector3?
	if inst:IsA("BasePart") then return inst.Position end
	if inst:IsA("Model") then return inst:GetPivot().Position end
	return nil
end
-- the ground the build wrote (the layout's own rule: "terrain" writes exactly this)
local function ground(x: number, z: number): number
	return (W.height(x, z))
end
local ROADS_ROOT = C.rootName -- (MXEast)
local function roadFolder(n: string): Instance?
	local r = map:FindFirstChild("Roads")
	local f = r and r:FindFirstChild(ROADS_ROOT)
	return f and f:FindFirstChild(n)
end
local OLD = {} -- the road folders "clear" takes out: the chains that go and the 3 streets over the ridge laid again
for _, n in ZE.gone do table.insert(OLD, n) end
for _, n in ZE.relaid do table.insert(OLD, n) end
local LAY = {} -- the road folders "roads" lays: the new chains, then the 3 streets over the ridge whole
for _, n in ZE.chains do table.insert(LAY, n) end
for _, n in ZE.relaid do table.insert(LAY, n) end

----------------------------------------------------------------------------------------------------------------------------
-- WHAT GOES: the road folders (kept once: a folder already in the record is not taken again), the fill buildings, the
-- kerb pines (but those on the seam's kept strips), the roadside trees and the sidewalk pieces (but the kept strips')
-- inside the outline
----------------------------------------------------------------------------------------------------------------------------
local function record(): Folder
	return C.removed(REC)
end
local function plan(): any
	local P = { roads = {}, fill = {}, pines = {}, trees = {}, walks = {}, other = {}, keptPines = 0, keptWalks = 0 }
	local rec = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
	for _, n in OLD do
		local f = roadFolder(n)
		if f and not (rec and rec:FindFirstChild(n)) then table.insert(P.roads, f) end
	end
	local bld = map:FindFirstChild("MXBuildings")
	local land = map:FindFirstChild("MXLand")
	-- (the fill buildings: 57_fill's FillEW, and any other Fill<tag> folder a later re-scaling of the city's fill may make)
	for _, fill in (if bld then bld:GetChildren() else {}) do
		if string.sub(fill.Name, 1, 4) == "Fill" then
			for _, m in fill:GetChildren() do
				local p = posOf(m)
				if p and inD(p.X, p.Z) then table.insert(P.fill, m) end
			end
		end
	end
	local palms = land and land:FindFirstChild("PalmsEW")
	for _, t in (if palms then palms:GetChildren() else {}) do
		local p = posOf(t)
		if p and inD(p.X, p.Z) then
			if kept(p.X, p.Z) then P.keptPines += 1 else table.insert(P.pines, t) end
		end
	end
	local rs = land and land:FindFirstChild("Roadsideeast")
	for _, t in (if rs then rs:GetChildren() else {}) do
		local p = posOf(t)
		if p and inD(p.X, p.Z) then table.insert(P.trees, t) end
	end
	local sw = land and land:FindFirstChild("SidewalksEW")
	for _, s in (if sw then sw:GetChildren() else {}) do
		local p = posOf(s)
		if p and inD(p.X, p.Z) then
			if kept(p.X, p.Z) then P.keptWalks += 1 else table.insert(P.walks, s) end
		end
	end
	-- anything else standing inside (listed, never moved): the other folders of MXBuildings / MXLand, one level down
	local known = { FillEW = true, PalmsEW = true, Roadsideeast = true, SidewalksEW = true, DistrictE = true, SignalsEW = true, StopSignsEW = true,
		SignalsER = true, StopSignsER = true, SignalsET = true, StopSignsET = true }
	for _, root in { bld, land } do
		for _, f in (if root then root:GetChildren() else {}) do
			if not known[f.Name] and string.sub(f.Name, 1, 4) ~= "Fill" then
				for _, d in f:GetChildren() do
					local p = posOf(d)
					if p and inD(p.X, p.Z) then table.insert(P.other, f.Name .. "." .. d.Name) end
				end
			end
		end
	end
	return P
end

----------------------------------------------------------------------------------------------------------------------------
-- THE CATALOGUE (57_fill.lua's pack) and Summit City's look (57_fill.lua's style "summit": pale stone and dark timber,
-- dark trim, no neon); the chalets' own colours
----------------------------------------------------------------------------------------------------------------------------
local function proto(name: string): Instance?
	local BL = SS:FindFirstChild("MapProps") and SS.MapProps:FindFirstChild("Buildings")
	if not BL then return nil end
	return (BL:FindFirstChild("Pack") and BL.Pack:FindFirstChild(name)) or (BL:FindFirstChild("Prefab") and BL.Prefab:FindFirstChild(name))
end
local LOOK = {
	walls = { RGB(232, 236, 240), RGB(176, 184, 196), RGB(120, 96, 80), RGB(92, 70, 58), RGB(200, 206, 212), RGB(150, 120, 98) },
	trim = RGB(60, 48, 42),
}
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
local STONE = { RGB(150, 146, 140), RGB(136, 132, 126), RGB(164, 158, 148), RGB(124, 122, 120) }
local TIMBER = { RGB(120, 86, 60), RGB(98, 70, 52), RGB(136, 100, 72), RGB(84, 62, 48), RGB(150, 112, 80) }
local SNOWROOF = RGB(238, 242, 246)
local DARKWOOD = RGB(70, 50, 38)
local WINDOW = RGB(70, 86, 102)
local WALLSTONE = { Material = MAT.Slate, Color = RGB(124, 120, 114) }
local PIERSTONE = { Material = MAT.Slate, Color = RGB(104, 100, 96) }
local WOOD = RGB(124, 92, 64)

----------------------------------------------------------------------------------------------------------------------------
-- PIECES: a box from four corners (a rectangle), a right-angled wedge (one WedgePart), a triangle (lib's two wedges)
-- (the pilot's, 72_district_NH.lua)
----------------------------------------------------------------------------------------------------------------------------
local function boxOf(c: { Vector3 }, top: number, thick: number, props: any, parent: Instance): BasePart
	local along = flat(c[2] - c[1])
	local across = flat(c[4] - c[1])
	local mid = (c[1] + c[2] + c[3] + c[4]) / 4
	local p = table.clone(props)
	p.Size = V3(across.Magnitude, thick, along.Magnitude)
	p.CFrame = CFrame.fromMatrix(V3(mid.X, top - thick / 2, mid.Z), across.Unit, UP)
	p.Parent = parent
	return L.part(p)
end
-- (a WedgePart's right angle is at its back bottom edge: local -Y, +Z; its legs run +Y and -Z from there; laid flat:
-- its X up or down, its two legs along the ground)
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
local function tri(a: Vector3, b: Vector3, c: Vector3, top: number, thick: number, props: any, parent: Instance): number
	local pr = table.clone(props)
	pr.Parent = parent
	return #L.triangle(V3(a.X, top, a.Z), V3(b.X, top, b.Z), V3(c.X, top, c.Z), thick, pr)
end
-- a sidewalk piece (kerb k0 k1, inner l1 l0) as one box and at most two right-angled wedges when its inner side runs
-- parallel to the kerb, else two triangles (tools/z4b_walks.py, the same cut)
local function walkPiece(q: { Vector3 }, top: number, thick: number, props: any, parent: Instance): number
	if #q ~= 4 then
		local n = 0
		for i = 2, #q - 1 do n += tri(q[1], q[i], q[i + 1], top, thick, props, parent) end
		return n
	end
	local k0, k1, l1, l0 = q[1], q[2], q[3], q[4]
	local Lk = (k1 - k0).Magnitude
	local n = 0
	if Lk < 0.1 then return tri(k0, l1, l0, top, thick, props, parent) end
	local t = (k1 - k0).Unit
	local nrm = V3(-t.Z, 0, t.X)
	if (l0 - k0):Dot(nrm) < 0 then nrm = -nrm end
	local w0, w1 = (l0 - k0):Dot(nrm), (l1 - k0):Dot(nrm)
	if math.abs(w0 - w1) > 0.05 or w0 < 0.5 then
		return tri(k0, k1, l1, top, thick, props, parent) + tri(k0, l1, l0, top, thick, props, parent)
	end
	local w = (w0 + w1) / 2
	local u0, u1 = (l0 - k0):Dot(t), (l1 - k0):Dot(t)
	local a, b = math.max(0, u0), math.min(Lk, u1)
	if b - a > 0.05 then
		boxOf({ k0 + t * a, k0 + t * b, k0 + t * b + nrm * w, k0 + t * a + nrm * w }, top, thick, props, parent)
		n += 1
	end
	local function rw(pc: Vector3, x: Vector3, y: Vector3)
		if rightWedge(pc, x, y, top, thick, props, parent) then n += 1 end
	end
	if u0 > 0.05 then rw(k0 + t * u0, k0, l0) elseif u0 < -0.05 then rw(k0 + nrm * w, k0, l0) end
	if u1 < Lk - 0.05 then rw(k0 + t * u1, k1, l1) elseif u1 > Lk + 0.05 then rw(k1 + nrm * w, k1, l1) end
	return n
end
-- a slab's thickness: 2 (or `least`), or down to 0.3 under the lowest ground at its corners (0.5 in) and its middle
local function reachDown(q: { Vector3 }, top: number, least: number): number
	local c = V3(0, 0, 0)
	for _, p in q do c += p end
	c /= #q
	local lo = ground(c.X, c.Z)
	for _, p in q do
		local d = flat(c - p)
		local s = if d.Magnitude > 0.5 then p + d.Unit * 0.5 else p
		lo = math.min(lo, ground(s.X, s.Z))
	end
	return math.max(least, top - lo + 0.3)
end
-- an oriented box: centre (bottom middle), the unit its width runs along, width, height, depth
local function obox(props: any, base: Vector3, u: Vector3, w: number, h: number, d: number, parent: Instance, class: string?): BasePart
	local p = table.clone(props)
	p.Size = V3(w, h, d)
	p.CFrame = CFrame.fromMatrix(base + V3(0, h / 2, 0), u, UP)
	p.Parent = parent
	return L.part(p, class)
end

----------------------------------------------------------------------------------------------------------------------------
-- (CONTRACT H1: the part-built chalet and barn of contract Z4b are gone from here: every lot of a part-built building
-- gets a building of the city kit, 78_citykit.lua's alpine look; kitPlan below. Their code: pre/H1/72_district_E.lua.)
----------------------------------------------------------------------------------------------------------------------------

----------------------------------------------------------------------------------------------------------------------------
-- CRASHABLE UNITS (as 68_rural_places.lua and the other districts make them): one part tagged Breakable with its Kind;
-- or a Model build/map/breakables.lua knows by name (Bench: Seat; BeachUmbrella: UmbrellaPole; Pine1 / Pine2: Trunk;
-- a lamp: Pole + Head + Glow; PowerPole: Pole)
----------------------------------------------------------------------------------------------------------------------------
local function prop(props: { [string]: any }, kind: string, class: string?): BasePart
	props.CanCollide = false
	props.CanQuery = true
	props.CanTouch = true
	props.Tags = { "Breakable" }
	props.CastShadow = false
	local p = L.part(props, class)
	p:SetAttribute("Kind", kind)
	p:SetAttribute("MX", true)
	return p
end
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
local CANOPY = { RGB(196, 48, 44), RGB(236, 232, 224), RGB(40, 104, 70), RGB(200, 150, 60) }
local function umbrella(base: Vector3, folder: Instance, rr: Random)
	local um = Instance.new("Model")
	um.Name = "BeachUmbrella" -- (breakables.lua's Umbrella: a market stall's umbrella)
	L.part({ Name = "UmbrellaPole", Size = V3(0.4, 9, 0.4), CFrame = CFrame.new(base + V3(0, 4.3, 0)), Material = MAT.Metal, Color = L.C.DarkMetal, CastShadow = false, Parent = um })
	L.deco({ Name = "Umbrella", Shape = Enum.PartType.Cylinder, Size = V3(0.6, 11, 11), CFrame = CFrame.new(base + V3(0, 8.4, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Fabric, Color = CANOPY[rr:NextInteger(1, #CANOPY)], Parent = um, CastShadow = false })
	um.WorldPivot = CFrame.new(base)
	um:SetAttribute("MX", true)
	um.Parent = folder
end
-- a fence from a to b on the ground: panels of at most 12 (each a crashable part, Kind Fence), each from the ground
-- under its one end to the other's (its foot 0.3 into the ground at both); a gate's 8 left open in the middle
local function fence(a: Vector3, b: Vector3, h: number, gate: boolean, picket: boolean, folder: Instance): number
	local L0 = flat(b - a).Magnitude
	if L0 < 1 then return 0 end
	local t = flat(b - a).Unit
	local n = 0
	local segs = {}
	if gate and L0 > 14 then
		table.insert(segs, { 0, L0 / 2 - 4 })
		table.insert(segs, { L0 / 2 + 4, L0 })
	else
		table.insert(segs, { 0, L0 })
	end
	for _, sg in segs do
		local k = math.max(1, math.ceil((sg[2] - sg[1]) / 12))
		for i = 0, k - 1 do
			local s0 = sg[1] + (sg[2] - sg[1]) * i / k
			local s1 = sg[1] + (sg[2] - sg[1]) * (i + 1) / k
			local p0, p1 = a + t * s0, a + t * s1
			local g0, g1 = ground(p0.X, p0.Z), ground(p1.X, p1.Z)
			local q0, q1 = V3(p0.X, g0 - 0.3, p0.Z), V3(p1.X, g1 - 0.3, p1.Z)
			local mid = (q0 + q1) / 2
			local along = q1 - q0
			local len = along.Magnitude
			if len > 0.5 then
				local right = along.Unit:Cross(UP).Unit
				local upv = right:Cross(along.Unit).Unit
				prop({ Name = "Fence", Size = V3(if picket then 0.3 else 0.4, h + 0.3, len - 0.1), CFrame = CFrame.fromMatrix(mid + upv * ((h + 0.3) / 2), right, upv, -along.Unit),
					Material = MAT.WoodPlanks, Color = if picket then RGB(236, 230, 220) else RGB(110, 80, 56), Parent = folder }, "Fence")
				n += 1
			end
		end
	end
	return n
end

----------------------------------------------------------------------------------------------------------------------------
-- THE BELL TOWER (Bell Square's landmark): a stone shaft, a cornice, an open belfry on four posts with its bell, a
-- pyramid roof of four corner wedges, a clock face, a door; 15 parts, in MXBuildings (ride walls)
-- THE FOUNTAIN: an octagonal stone basin (8 rim stones), its water, a column with the ibex on it (one crashable unit,
-- Kind Pole: a Model "PowerPole" whose Pole is the column)
----------------------------------------------------------------------------------------------------------------------------
local function bellTower(parent: Instance, s: any): (Model, number)
	local m = Instance.new("Model")
	m.Name = "BellTower"
	local base = V3(s.x, s.y - 0.6, s.z)
	local f = V3(s.fx, 0, s.fz).Unit
	local u = V3(-f.Z, 0, f.X)
	local w = s.s
	local shaftH = s.h - 24
	local stone = { Material = MAT.Slate, Color = RGB(150, 146, 140), CastShadow = true }
	obox(C.with(stone, { Name = "WallTower" }), base, u, w, shaftH, w, m)
	obox(C.with(stone, { Name = "Cornice", Color = RGB(120, 116, 110) }), base + V3(0, shaftH, 0), u, w + 1.6, 1.2, w + 1.6, m)
	local bel0 = base + V3(0, shaftH + 1.2, 0)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			obox(C.with(stone, { Name = "Post" }), bel0 + u * sx * (w / 2 - 1) + f * sz * (w / 2 - 1), u, 2, 10, 2, m)
		end
	end
	L.part({ Name = "Bell", Shape = Enum.PartType.Ball, Size = V3(5, 5, 5), Material = MAT.Metal, Color = RGB(176, 140, 64), CastShadow = false,
		CFrame = CFrame.new(bel0 + V3(0, 5.5, 0)), Parent = m })
	local roof0 = bel0 + V3(0, 10, 0)
	obox(C.with(stone, { Name = "Cap", Color = RGB(120, 116, 110) }), roof0, u, w + 1, 1, w + 1, m)
	-- the pyramid: four corner wedges round the apex (each a quarter, turned a quarter turn more than the last)
	local a = (w + 1) / 2
	local hr = 24 - 10 - 1.2 - 1
	local apex = roof0 + V3(0, 1 + hr, 0)
	for q = 0, 3 do
		local sx = if q == 0 or q == 3 then -1 else 1
		local sz = if q < 2 then 1 else -1
		local p = Instance.new("CornerWedgePart")
		p.Name = "Roof"
		p.Size = V3(a, hr, a)
		p.CFrame = CFrame.new(apex + V3(sx * a / 2, -hr / 2, sz * a / 2)) * CFrame.Angles(0, q * math.pi / 2, 0)
		p.Material = MAT.Slate
		p.Color = RGB(70, 66, 66)
		p.Anchored = true
		p.CanTouch = false
		p.CastShadow = true
		for _, face in { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" } do (p :: any)[face] = Enum.SurfaceType.Smooth end
		p.Parent = m
	end
	L.part({ Name = "Clock", Shape = Enum.PartType.Cylinder, Size = V3(0.4, 8, 8), Material = MAT.SmoothPlastic, Color = RGB(238, 230, 210), CastShadow = false,
		CFrame = CFrame.fromMatrix(base + f * (w / 2 + 0.2) + V3(0, shaftH - 7, 0), f, UP), Parent = m })
	obox({ Name = "Door", Material = MAT.Wood, Color = DARKWOOD, CastShadow = false }, base + f * (w / 2 + 0.15) + V3(0, 0.6, 0), u, 5, 9, 0.4, m)
	m.Parent = parent
	return m, s.h
end
local function fountain(parent: Instance, s: any): number
	local f = L.folder(parent, "Fountain")
	local c = V3(s.x, s.y, s.z)
	local R = s.r
	local n = 0
	for k = 0, 7 do
		local a0, a1 = k * math.pi / 4, (k + 1) * math.pi / 4
		local p0 = c + V3(math.cos(a0), 0, math.sin(a0)) * (R - 0.8)
		local p1 = c + V3(math.cos(a1), 0, math.sin(a1)) * (R - 0.8)
		local mid = (p0 + p1) / 2
		L.part({ Name = "Rim", Size = V3(1.6, 2.2, (p1 - p0).Magnitude + 1.2), CFrame = CFrame.lookAt(mid + V3(0, 0.6, 0), p1 + V3(0, 0.6, 0)), Material = MAT.Slate,
			Color = RGB(150, 146, 140), CastShadow = false, Parent = f })
		n += 1
	end
	L.deco({ Name = "Water", Shape = Enum.PartType.Cylinder, Size = V3(0.6, (R - 1.4) * 2, (R - 1.4) * 2), CFrame = CFrame.new(c + V3(0, 0.25, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Glass, Color = RGB(150, 200, 226), Transparency = 0.25, Parent = f })
	n += 1
	-- the column and the ibex: one crashable unit
	local pole = Instance.new("Model")
	pole.Name = "PowerPole"
	pole:SetAttribute("MX", true)
	pole:SetAttribute("Sculpture", "the ibex of Bell Square")
	local stone = RGB(176, 170, 160)
	L.part({ Name = "Pole", Shape = Enum.PartType.Cylinder, Size = V3(11, 2.6, 2.6), CFrame = CFrame.new(c + V3(0, 5.3, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Slate, Color = stone, CanCollide = true, CastShadow = false, Parent = pole })
	local top = c + V3(0, 10.8, 0)
	L.part({ Name = "Plinth", Size = V3(4, 0.8, 5), CFrame = CFrame.new(top + V3(0, 0.4, 0)), Material = MAT.Slate, Color = stone, CanCollide = false, CastShadow = false, Parent = pole })
	local bronze = RGB(96, 82, 64)
	local body = top + V3(0, 0.8, 0)
	L.deco({ Name = "IbexLegs", Size = V3(1.4, 2.2, 3.2), CFrame = CFrame.new(body + V3(0, 1.1, 0)), Material = MAT.Metal, Color = bronze, Parent = pole })
	L.deco({ Name = "IbexBody", Size = V3(1.8, 1.8, 4), CFrame = CFrame.new(body + V3(0, 3.0, 0)), Material = MAT.Metal, Color = bronze, Parent = pole })
	L.deco({ Name = "IbexHead", Size = V3(1.1, 1.4, 1.8), CFrame = CFrame.new(body + V3(0, 4.4, -2.4)) * CFrame.Angles(math.rad(-20), 0, 0), Material = MAT.Metal, Color = bronze, Parent = pole })
	for _, sx in { -1, 1 } do
		L.deco({ Name = "IbexHorn", Size = V3(0.35, 3.2, 0.5), CFrame = CFrame.new(body + V3(sx * 0.35, 5.6, -1.9)) * CFrame.Angles(math.rad(35), 0, math.rad(sx * 8)),
			Material = MAT.Metal, Color = RGB(72, 62, 50), Parent = pole })
	end
	pole.WorldPivot = CFrame.new(c)
	pole.Parent = f
	return n + 7
end

----------------------------------------------------------------------------------------------------------------------------
-- PINES (57_fill / 68_rural_places': any Model Pine1 / Pine2 under ServerStorage.MapProps), each with its trunk's foot
-- 0.5 under the ground (or the paving) under it
----------------------------------------------------------------------------------------------------------------------------
local PINE = {}
for _, d in (if SS:FindFirstChild("MapProps") then SS.MapProps:GetDescendants() else {}) do
	if d:IsA("Model") and (d.Name == "Pine1" or d.Name == "Pine2") and not PINE[d.Name] then PINE[d.Name] = d end
end
local TREE_SINK = 0.5
local function pine(kind: string, x: number, z: number, scale: number, g: number, rr: Random, folder: Instance): Model?
	local pr = PINE[kind] or PINE.Pine1 or PINE.Pine2
	if not pr then return nil end
	local m = L.place(pr, V3(x, g, z), rr:NextNumber(0, math.pi * 2), scale, folder)
	local trunk = m:FindFirstChild("Trunk", true)
	if trunk and trunk:IsA("BasePart") then
		local cf, sz = trunk.CFrame, trunk.Size / 2
		local lo = math.huge
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, s3 in { -1, 1 } do lo = math.min(lo, (cf * V3(sz.X * sx, sz.Y * sy, sz.Z * s3)).Y) end
			end
		end
		m:PivotTo(m:GetPivot() + V3(0, (g - TREE_SINK) - lo, 0))
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then d.CastShadow = false end
	end
	m:SetAttribute("MX", true)
	return m
end

----------------------------------------------------------------------------------------------------------------------------
-- THE KIT BUILDINGS (contract H1): the plan, pure (plain numbers; no instance touched). A lot = a part-built building of
-- the layout (ZE.buildings, kind chalet / hall / inn / barn) in its own frame: f its front (toward its street), u along
-- its street (f turned right), its old footprint u L .. R, f Bk .. F (F its front face). A ROW = neighbours of one block
-- facing within 12 degrees, fronts within 6, on one shelf, gaps up to 40; two chalets side by side in a row (gap <= 30,
-- 72 across at most, fronts within 4) are ONE group (one building). A group's TERRITORY: its lots' span with half the gap
-- to each row neighbour (6 where it has none), the front open (the sidewalks and decks stop it), the back 7.5 + 4 past
-- its shallowest lot's back. Its building: the biggest kit footprint (7.5 cells at x1 .. x0.9 .. x1.1) whose WALLS stay
-- within the old span and whose whole EXTENT (eaves, verges, balconies, cornices: Kit.extent) stays in the territory,
-- off every sidewalk, deck (W.roadGap), terrace wall and pier, the square's landmarks, the catalogue buildings, the other
-- lots' old footprints and the new buildings laid before it; its walls off the pavings, props and pines; its ground level
-- within 0.9 (W.height); its front pulled back 0 .. 6 and moved 0 .. 3 sideways until it fits. The budget: the kit
-- buildings less the old ones within 1,024 of any point at most KP.budget, else every building's part cap scaled down.
----------------------------------------------------------------------------------------------------------------------------
local KP = {
	look = "alpine",
	scales = { 1, 1.05, 0.95, 1.1, 0.9 },
	frontSets = { 0, 1, 2, 3, 4.5, 6 },
	shifts = { 0, -1.5, 1.5, -3, 3 },
	deeper = 7.5, -- a building may reach this much deeper than its lot where it is free
	side = 6, -- a lot's reach sideways where it has no row neighbour (half the gap where it has one)
	back = 4, -- the territory behind (past `deeper`) for the back verge
	mergeGap = 34,
	span2 = 96, -- two lots as one building: their span at most this
	span3 = 124, -- three lots as one: at most this
	mergeFront = 6,
	mergeAngle = 12,
	walkClear = 0.25, -- the extent off a sidewalk piece
	deckClear = 0.6, -- the extent off a deck's edge
	pineFoot = 4.5, -- the walls off a pine's trunk
	pineEnv = 2.5, -- the extent off a pine's trunk
	propFoot = 0.6, -- the walls off a prop
	oldClear = 1.0, -- the extent off another lot's old footprint
	newClear = 0.6, -- the extent off a new building's extent
	bram = 25, -- the extent off BRAM's spot
	level = 0.9, -- the ground under the walls level within this
	-- THE BUDGET (the rule: at most 12,500 parts within 1,024 of any point). In the place ("rebuild") every point of the
	-- budget's grid is measured as it stands (the workspace's parts, binned once) and the kit buildings less the old ones
	-- may add at most 12,500 - that - margin there. Offline and in "apply" (the district not yet standing) one number: the
	-- most they may add anywhere, `budget`: the place's check measured its most, 8,503, at (16200, 400) inside Highstep;
	-- tools/h1_density.py's model (the east's place dump less what Highstep took out plus what it laid, lifted to that
	-- measure) has room for 4,645 at the tightest point of the kit buildings, (16400, 200): less the margin, 4,300.
	-- _G.MX_H1Budget sets another
	budget = (if type(_G.MX_H1Budget) == "number" then _G.MX_H1Budget else 4300),
	margin = 300,
	-- the passes, until the budget holds: { runs of up to this many lots per building, each building's part cap (Kit.cap)
	-- scaled by this, its storeys at most this }; _G.MX_H1Pass = n starts at pass n (the offline run says which holds)
	passes = { { 2, 1, 3 }, { 3, 1, 3 }, { 3, 0.85, 3 }, { 3, 0.75, 3 }, { 3, 1, 2 }, { 3, 0.85, 2 }, { 3, 0.7, 2 }, { 3, 0.55, 2 } },
	maxTries = 48, -- kit footprints tried per group
}
local function kitPlan(Kit: any, limitAt: ((number, number) -> number)?): any
	local function nrm(x: number, z: number): (number, number)
		local l = math.sqrt(x * x + z * z)
		return x / l, z / l
	end
	-- a rectangle in a frame (u, f unit vectors): u-range a0 .. a1, f-range b0 .. b1 -> world points { x, z }
	local function rect(ux: number, uz: number, fx: number, fz: number, a0: number, a1: number, b0: number, b1: number): { { number } }
		local pts = {}
		for _, ab in { { a0, b0 }, { a1, b0 }, { a1, b1 }, { a0, b1 } } do
			table.insert(pts, { ab[1] * ux + ab[2] * fx, ab[1] * uz + ab[2] * fz })
		end
		return pts
	end
	local function bbOf(poly: { { number } }): { number }
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, p in poly do
			x0, x1, z0, z1 = math.min(x0, p[1]), math.max(x1, p[1]), math.min(z0, p[2]), math.max(z1, p[2])
		end
		return { x0, x1, z0, z1 }
	end
	-- two convex polygons nearer than `gap` (separating axes of both: overlap, or a margin on an edge's normal)
	local function near(P: { { number } }, Q: { { number } }, gap: number): boolean
		for _, poly in { P, Q } do
			local n = #poly
			for i = 1, n do
				local a, b = poly[i], poly[i % n + 1]
				local ax, az = b[2] - a[2], a[1] - b[1]
				local len = math.sqrt(ax * ax + az * az)
				if len > 1e-9 then
					ax, az = ax / len, az / len
					local p0, p1, q0, q1 = math.huge, -math.huge, math.huge, -math.huge
					for _, p in P do
						local v = p[1] * ax + p[2] * az
						p0, p1 = math.min(p0, v), math.max(p1, v)
					end
					for _, q in Q do
						local v = q[1] * ax + q[2] * az
						q0, q1 = math.min(q0, v), math.max(q1, v)
					end
					if p1 + gap <= q0 or q1 + gap <= p0 then return false end
				end
			end
		end
		return true
	end
	-- THE OBSTACLES, in a grid of 48
	local CELLG = 48
	local grid = {}
	local function addObs(poly: { { number } }, kind: string, owner: any?)
		local bb = bbOf(poly)
		local o = { poly = poly, kind = kind, owner = owner, bb = bb }
		for gx = math.floor(bb[1] / CELLG), math.floor(bb[2] / CELLG) do
			for gz = math.floor(bb[3] / CELLG), math.floor(bb[4] / CELLG) do
				local key = gx * 100000 + gz
				local list = grid[key]
				if not list then
					list = {}
					grid[key] = list
				end
				table.insert(list, o)
			end
		end
		return o
	end
	local function removeObs(o: any)
		o.dead = true
	end
	local function hits(poly: { { number } }, gaps: { [string]: number }, skipOwner: any?): string?
		local bb = bbOf(poly)
		local g = 0
		for _, v in gaps do g = math.max(g, v) end
		local seen = {}
		for gx = math.floor((bb[1] - g) / CELLG), math.floor((bb[2] + g) / CELLG) do
			for gz = math.floor((bb[3] - g) / CELLG), math.floor((bb[4] + g) / CELLG) do
				for _, o in grid[gx * 100000 + gz] or {} do
					if not seen[o] and not o.dead then
						seen[o] = true
						local gp = gaps[o.kind]
						if gp ~= nil and not (skipOwner and o.owner == skipOwner) then
							if o.bb[2] + gp > bb[1] and o.bb[1] - gp < bb[2] and o.bb[4] + gp > bb[3] and o.bb[3] - gp < bb[4] and near(poly, o.poly, gp) then
								return o.kind
							end
						end
					end
				end
			end
		end
		return nil
	end
	-- the district's things: sidewalks, terrace walls and piers, pavings, pines, props (fences as panels), the square's
	-- landmarks, the catalogue buildings
	for _, w in ZE.walks do
		local q = {}
		for k = 2, #w, 2 do table.insert(q, { w[k], w[k + 1] }) end
		if #q <= 4 then
			addObs(q, "walk")
		else
			for i = 2, #q - 1 do addObs({ q[1], q[i], q[i + 1] }, "walk") end
		end
	end
	for _, wl in ZE.walls do
		local ax, az, bx, bz, t = wl[2], wl[3], wl[4], wl[5], wl[8]
		local dx, dz = bx - ax, bz - az
		local l = math.sqrt(dx * dx + dz * dz)
		if l > 0.2 then
			local nx, nz = -dz / l * t / 2, dx / l * t / 2
			addObs({ { ax + nx, az + nz }, { bx + nx, bz + nz }, { bx - nx, bz - nz }, { ax - nx, az - nz } }, "wall")
		end
	end
	for _, pr in ZE.piers do
		local tx, tz = pr[3], pr[4]
		if math.abs(tx) + math.abs(tz) < 0.01 then tx, tz = 1, 0 end
		tx, tz = nrm(tx, tz)
		local nx2, nz2 = -tz, tx
		local s = pr[7] / 2
		local q = {}
		for _, ab in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
			table.insert(q, { pr[1] + (tx * ab[1] + nx2 * ab[2]) * s, pr[2] + (tz * ab[1] + nz2 * ab[2]) * s })
		end
		addObs(q, "wall")
	end
	for _, pv in ZE.pavings do
		if pv.box then
			local bx = pv.box
			local ux, uz = bx[3], bx[4]
			local nx2, nz2 = -uz, ux
			local cx, cz = bx[1], bx[2]
			addObs({ { cx - ux * bx[5] - nx2 * bx[6], cz - uz * bx[5] - nz2 * bx[6] }, { cx + ux * bx[5] - nx2 * bx[6], cz + uz * bx[5] - nz2 * bx[6] },
				{ cx + ux * bx[5] + nx2 * bx[6], cz + uz * bx[5] + nz2 * bx[6] }, { cx - ux * bx[5] + nx2 * bx[6], cz - uz * bx[5] + nz2 * bx[6] } }, "pave")
		else
			local t = pv.tris
			for k = 1, #t, 6 do addObs({ { t[k], t[k + 1] }, { t[k + 2], t[k + 3] }, { t[k + 4], t[k + 5] } }, "pave") end
		end
	end
	for _, t in ZE.trees do
		addObs({ { t[2] - 0.5, t[3] - 0.5 }, { t[2] + 0.5, t[3] - 0.5 }, { t[2] + 0.5, t[3] + 0.5 }, { t[2] - 0.5, t[3] + 0.5 } }, "pine")
	end
	for _, p in ZE.props do
		if p.kind == "fence" then
			local dx, dz = p.bx - p.ax, p.bz - p.az
			local l = math.sqrt(dx * dx + dz * dz)
			if l > 0.2 then
				local nx2, nz2 = -dz / l * 0.3, dx / l * 0.3
				addObs({ { p.ax + nx2, p.az + nz2 }, { p.bx + nx2, p.bz + nz2 }, { p.bx - nx2, p.bz - nz2 }, { p.ax - nx2, p.az - nz2 } }, "prop")
			end
		else
			local r = if p.kind == "stall" then 5.5 elseif p.kind == "bench" then 2.8 else 1.6
			addObs({ { p.x - r, p.z - r }, { p.x + r, p.z - r }, { p.x + r, p.z + r }, { p.x - r, p.z + r } }, "prop")
		end
	end
	for _, s in ZE.structs do
		local r = if s.kind == "belltower" then s.s / 2 + 2 else s.r + 1
		addObs({ { s.x - r, s.z - r }, { s.x + r, s.z - r }, { s.x + r, s.z + r }, { s.x - r, s.z + r } }, "struct")
	end
	-- THE LOTS (and the catalogue buildings as obstacles)
	local lots, byId = {}, {}
	for _, b in ZE.buildings do
		local fx, fz = nrm(b.fx, b.fz)
		local ux, uz = -fz, fx
		local cu, cf = b.cx * ux + b.cz * uz, b.cx * fx + b.cz * fz
		local poly = rect(ux, uz, fx, fz, cu - b.w / 2, cu + b.w / 2, cf - b.d / 2, cf + b.d / 2)
		if b.kind == "pack" then
			addObs(rect(ux, uz, fx, fz, cu - b.w / 2 - 2, cu + b.w / 2 + 2, cf - b.d / 2 - 2, cf + b.d / 2 + 2), "pack")
		else
			local st = b.st or 1
			local lot = { b = b, id = b.id, kind = b.kind, block = b.block, y = b.y, st = st, fx = fx, fz = fz, ux = ux, uz = uz, cx = b.cx, cz = b.cz, w = b.w, d = b.d,
				poly = poly, old = (if b.kind == "barn" then 6 else 10 + (if st >= 2 then 2 else 0) + (if b.kind == "hall" then 4 elseif b.kind == "inn" then 2 else 0)) }
			lot.obs = addObs(poly, "old", lot)
			table.insert(lots, lot)
			byId[b.id] = lot
		end
	end
	-- ROW NEIGHBOURS: the nearest lot on each side along u (same block, facing within KP.mergeAngle .. 12, same shelf)
	local cosA = math.cos(math.rad(12))
	for _, a in lots do
		local cua = a.cx * a.ux + a.cz * a.uz
		local Fa = a.cx * a.fx + a.cz * a.fz + a.d / 2
		for _, b in lots do
			if b ~= a and b.block == a.block and math.abs(b.y - a.y) < 0.5 and a.fx * b.fx + a.fz * b.fz >= cosA then
				local du = (b.cx * a.ux + b.cz * a.uz) - cua
				local gap = math.abs(du) - (a.w + b.w) / 2
				local fd = (b.cx * a.fx + b.cz * a.fz + b.d / 2) - Fa
				if gap >= -0.5 and gap <= 40 and math.abs(fd) <= 6 then
					if du < 0 and (not a.left or gap < a.gapL) then a.left, a.gapL, a.fdL = b, gap, fd end
					if du > 0 and (not a.right or gap < a.gapR) then a.right, a.gapR, a.fdR = b, gap, fd end
				end
			end
		end
	end
	-- THE CHAINS: each row as its lots left to right (mutual neighbour links)
	local chains = {}
	do
		local starts = {}
		for _, l in lots do
			if not (l.left and l.left.right == l) then table.insert(starts, l) end
		end
		table.sort(starts, function(p, q) return p.id < q.id end)
		local seen = {}
		for _, l0 in starts do
			local ch, l = {}, l0
			while l and not seen[l] do
				seen[l] = true
				table.insert(ch, l)
				l = if l.right and l.right.left == l then l.right else nil
			end
			table.insert(chains, ch)
		end
		for _, l in lots do
			if not seen[l] then
				seen[l] = true
				table.insert(chains, { l })
			end
		end
	end
	-- a group's frame and territory
	local function frameOf(g: any)
		local fx, fz = 0, 0
		for _, l in g.lots do fx, fz = fx + l.fx, fz + l.fz end
		fx, fz = nrm(fx, fz)
		local ux, uz = -fz, fx
		local L, R, F, Bk = math.huge, -math.huge, math.huge, -math.huge
		for _, l in g.lots do
			for _, p in l.poly do
				local pu = p[1] * ux + p[2] * uz
				L, R = math.min(L, pu), math.max(R, pu)
			end
			-- the lot's front and back edges' middles, in the group's frame
			local fm = (l.cx + l.fx * l.d / 2) * fx + (l.cz + l.fz * l.d / 2) * fz
			local bm = (l.cx - l.fx * l.d / 2) * fx + (l.cz - l.fz * l.d / 2) * fz
			F, Bk = math.min(F, fm), math.max(Bk, bm)
		end
		local first, last = g.lots[1], g.lots[#g.lots]
		local tL = if first.left then math.min(first.gapL / 2 - 0.25, KP.side) else KP.side
		local tR = if last.right then math.min(last.gapR / 2 - 0.25, KP.side) else KP.side
		g.fx, g.fz, g.ux, g.uz = fx, fz, ux, uz
		g.L, g.R, g.F, g.Bk = L, R, F, Bk
		g.tL, g.tR = math.max(0, tL), math.max(0, tR)
		g.y = first.y
		local st, kind = 0, "chalet"
		for _, l in g.lots do
			st = math.max(st, l.st)
			if l.kind ~= "chalet" then kind = l.kind end
		end
		g.st, g.kind = st, kind
		local ids = {}
		for _, l in g.lots do table.insert(ids, l.id) end
		g.ids = ids
		g.name = ids[1]
		for k = 2, #ids do g.name ..= "_" .. string.sub(ids[k], 2) end
	end
	-- may lots i .. j of a chain be one building: all chalets, each gap at most mergeGap, fronts within mergeFront,
	-- facing within mergeAngle, the whole span at most span2 (two lots) / span3 (three)
	local cosM = math.cos(math.rad(KP.mergeAngle))
	local function runOk(ch: { any }, i: number, j: number): boolean
		if j == i then return true end
		local span = ch[i].w
		for k = i, j - 1 do
			local a, b = ch[k], ch[k + 1]
			if a.kind ~= "chalet" or b.kind ~= "chalet" then return false end
			if a.gapR > KP.mergeGap or math.abs(a.fdR) > KP.mergeFront or a.fx * b.fx + a.fz * b.fz < cosM then return false end
			span += a.gapR + b.w
		end
		if ch[i].fx * ch[j].fx + ch[i].fz * ch[j].fz < cosM then return false end
		return span <= (if j - i == 1 then KP.span2 else KP.span3)
	end
	-- each chain cut into runs of 1 .. maxRun lots: the fewest buildings, then the fewest alone, then the fewest of three
	local function groupsFor(maxRun: number): { any }
		local out = {}
		for _, ch in chains do
			local n = #ch
			local best = {}
			best[n + 1] = { 0, 0, 0, 0 }
			for i = n, 1, -1 do
				local b = nil
				for r = 1, math.min(maxRun, n - i + 1) do
					if runOk(ch, i, i + r - 1) then
						local nx = best[i + r]
						local c = { nx[1] + 1, nx[2] + (if r == 1 then 1 else 0), nx[3] + (if r == 3 then 1 else 0), r }
						if not b or c[1] < b[1] or (c[1] == b[1] and (c[2] < b[2] or (c[2] == b[2] and c[3] < b[3]))) then b = c end
					end
				end
				best[i] = b
			end
			local i = 1
			while i <= n do
				local r = best[i][4]
				local g = { lots = {} }
				for k = i, i + r - 1 do table.insert(g.lots, ch[k]) end
				table.insert(out, g)
				i += r
			end
		end
		for _, g in out do frameOf(g) end
		table.sort(out, function(p, q) return p.ids[1] < q.ids[1] end)
		return out
	end

	local function specFor(g: any, k: number, m: number, s: number, capScale: number, salt: number, maxSt: number): any
		local spec = { name = g.name, w = 7.5 * k, d = 7.5 * m, storeys = math.min(g.st + 1, maxSt), look = KP.look,
			seed = Kit.hash("Highstep:" .. table.concat(g.ids, "+") .. ":" .. salt), scale = s, doors = #g.lots }
		if g.kind == "barn" then
			spec.garage = true
			spec.storeys = 2
		elseif g.kind == "hall" then
			spec.features = { "clock" }
			spec.storeys = 3
			spec.ridge = "depth" -- (its gable to the square, the clock in it)
		elseif g.kind == "inn" then
			spec.features = { "sign" }
		end
		spec.maxParts = math.max(30, math.floor(Kit.cap(spec) * capScale))
		return spec
	end
	-- the ground under a footprint: its lowest and highest (corners, edges' middles, a 7.5 grid inside)
	local function groundSpan(g: any, a0: number, a1: number, b0: number, b1: number): (number, number, boolean)
		local lo, hi, inside = math.huge, -math.huge, true
		local na = math.max(1, math.ceil((a1 - a0) / 7.5))
		local nb = math.max(1, math.ceil((b1 - b0) / 7.5))
		for i = 0, na do
			for j = 0, nb do
				local a = a0 + (a1 - a0) * i / na
				local b = b0 + (b1 - b0) * j / nb
				local x, z = a * g.ux + b * g.fx, a * g.uz + b * g.fz
				local h = ground(x, z)
				lo, hi = math.min(lo, h), math.max(hi, h)
				if (i == 0 or i == na) and (j == 0 or j == nb) and not inD(x, z) then inside = false end
			end
		end
		return lo, hi, inside
	end
	local function deckClear(g: any, a0: number, a1: number, b0: number, b1: number): boolean
		local na = math.max(1, math.ceil((a1 - a0) / 2.5))
		local nb = math.max(1, math.ceil((b1 - b0) / 2.5))
		for i = 0, na do
			for j = 0, nb do
				local a = a0 + (a1 - a0) * i / na
				local b = b0 + (b1 - b0) * j / nb
				if W.roadGap(a * g.ux + b * g.fx, a * g.uz + b * g.fz) < KP.deckClear then return false end
			end
		end
		return true
	end
	local BRAMX, BRAMZ = 15784, 400
	-- one group's building: the first kit footprint that fits, biggest first
	local function placeGroup(g: any, capScale: number, salt: number, maxSt: number): any?
		local U, Dd = g.R - g.L, g.F - g.Bk
		local cands = {}
		for _, s in KP.scales do
			local kmax = math.floor((U + 0.5) / (7.5 * s))
			local mmax = math.floor((Dd + KP.deeper) / (7.5 * s))
			for k = math.min(kmax, 16), 2, -1 do
				for m = math.min(mmax, 7), 2, -1 do
					table.insert(cands, { k = k, m = m, s = s, area = k * m * s * s })
				end
			end
		end
		table.sort(cands, function(p, q)
			if math.abs(p.area - q.area) > 1e-6 then return p.area > q.area end
			if math.abs(p.s - q.s) > 1e-6 then return math.abs(p.s - 1) < math.abs(q.s - 1) end
			return p.k > q.k
		end)
		local tried = 0
		for _, c in cands do
			tried += 1
			if tried > KP.maxTries then break end
			local spec = specFor(g, c.k, c.m, c.s, capScale, salt, maxSt)
			local P = Kit.plan(spec)
			local E = Kit.extent(P)
			local s = c.s
			local Wk, Dk = 7.5 * c.k * s, 7.5 * c.m * s
			for _, fs in KP.frontSets do
				for _, sh in KP.shifts do
					local ou = (g.L + g.R) / 2 + sh
					local of = (g.F - fs) - Dk / 2
					-- the walls within the old span; the footprint and the extent in the group's frame
					local fa0, fa1, fb0, fb1 = ou - Wk / 2, ou + Wk / 2, of - Dk / 2, of + Dk / 2
					local ea0, ea1, eb0, eb1 = ou + E[1] * s, ou + E[2] * s, of - E[4] * s, of - E[3] * s
					local ok = fa0 >= g.L - 0.25 and fa1 <= g.R + 0.25
					ok = ok and ea0 >= g.L - g.tL and ea1 <= g.R + g.tR and eb0 >= g.Bk - KP.deeper - KP.back and fb0 >= g.Bk - KP.deeper
					if ok then
						local foot = rect(g.ux, g.uz, g.fx, g.fz, fa0, fa1, fb0, fb1)
						local env = rect(g.ux, g.uz, g.fx, g.fz, ea0, ea1, eb0, eb1)
						-- the walls off pavings, props and pines; the extent off sidewalks, walls, piers, landmarks,
						-- catalogue buildings, other lots (not its own) and new buildings, pines
						for _, l in g.lots do l.obs.dead = true end
						local hitF = hits(foot, { pave = 0.01, prop = KP.propFoot, pine = KP.pineFoot })
						local hitE = hitF or hits(env, { walk = KP.walkClear, wall = 0.25, struct = 0.5, pack = 0.5, old = KP.oldClear, new = KP.newClear, pine = KP.pineEnv })
						for _, l in g.lots do l.obs.dead = false end
						ok = hitE == nil
						if ok then ok = deckClear(g, ea0, ea1, eb0, eb1) end
						local lo, hi, inside
						if ok then
							lo, hi, inside = groundSpan(g, fa0, fa1, fb0, fb1)
							ok = inside and hi - lo <= KP.level
						end
						if ok then
							-- BRAM's spot
							local bu, bf = BRAMX * g.ux + BRAMZ * g.uz, BRAMX * g.fx + BRAMZ * g.fz
							local du = math.max(ea0 - bu, 0, bu - ea1)
							local df = math.max(eb0 - bf, 0, bf - eb1)
							ok = math.sqrt(du * du + df * df) >= KP.bram
						end
						if ok then
							local cx, cz = ou * g.ux + of * g.fx, ou * g.uz + of * g.fz
							return { spec = spec, plan = P, k = c.k, m = c.m, s = s, frontSet = fs, shift = sh, ou = ou, of = of, x = cx, z = cz, foot = lo - 0.05,
								level = hi - lo, parts = P.parts, foot4 = foot, env4 = env, roof = P.roofKind, style = P.style, planKind = P.planKind, lean = P.lean, tried = tried }
						end
					end
				end
			end
		end
		return nil
	end

	local result = nil
	local limitCache = {}
	local yieldNow = if typeof(task) == "table" and task.wait then task.wait else nil
	local firstPass = if type(_G.MX_H1Pass) == "number" then math.clamp(math.floor(_G.MX_H1Pass), 1, #KP.passes) else 1
	for passNo, pass in KP.passes do
		if passNo < firstPass then continue end
		-- (each pass from scratch: the new buildings of a pass are its obstacles)
		local maxRun, capScale, maxSt = pass[1], pass[2], pass[3]
		local groups = groupsFor(maxRun)
		local newObs = {}
		local placed, kept, split = {}, {}, 0
		local queue = {}
		for _, g in groups do table.insert(queue, g) end
		local qi = 1
		local prevSig = nil
		local function sigOf(b: any): string
			return ("%d/%d/%.2f/%d/%s/%s"):format(b.k, b.m, b.s, b.spec.storeys, tostring(b.roof), tostring(b.style))
		end
		while qi <= #queue do
			local g = queue[qi]
			qi += 1
			if yieldNow and qi % 6 == 0 then yieldNow() end
			-- no two neighbours the same (the size, storeys, roof and style of the one laid before it): another seed
			local best, first = nil, nil
			for salt = 0, 4 do
				local cand = placeGroup(g, capScale, salt, maxSt)
				if cand then
					first = first or cand
					if sigOf(cand) ~= prevSig then
						best = cand
						break
					end
				elseif salt == 0 then
					break
				end
			end
			best = best or first
			if best then prevSig = sigOf(best) end
			if best then
				best.group = g
				table.insert(placed, best)
				table.insert(newObs, addObs(best.env4, "new"))
			elseif #g.lots > 1 then
				-- a pair that fits no kit building: each lot alone
				split += 1
				for _, l in g.lots do
					local s1 = { lots = { l } }
					frameOf(s1)
					table.insert(queue, s1)
				end
			else
				table.insert(kept, g)
			end
		end
		-- the budget: within 1,024 of any point the kit buildings less the old ones
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, l in lots do
			x0, x1, z0, z1 = math.min(x0, l.cx), math.max(x1, l.cx), math.min(z0, l.cz), math.max(z1, l.cz)
		end
		-- (worst: the most any point goes over its limit; the limit KP.budget, or the place's own room there)
		local worst, at, atDp, atLim = -math.huge, nil, 0, 0
		local keptLot = {}
		for _, g2 in kept do
			for _, l2 in g2.lots do keptLot[l2] = true end
		end
		for x = x0 - 256, x1 + 256, 64 do
			for z = z0 - 256, z1 + 256, 64 do
				local dp = 0
				for _, pb in placed do
					if (pb.x - x) ^ 2 + (pb.z - z) ^ 2 <= 1024 * 1024 then dp += pb.parts end
				end
				-- (a lot kept as it was keeps its old parts: neither added nor taken)
				for _, l in lots do
					if not keptLot[l] and (l.cx - x) ^ 2 + (l.cz - z) ^ 2 <= 1024 * 1024 then dp -= l.old end
				end
				local key = x * 100000 + z
				local lim = limitCache[key]
				if lim == nil then
					lim = if limitAt then limitAt(x, z) else KP.budget
					limitCache[key] = lim
				end
				if dp - lim > worst then worst, at, atDp, atLim = dp - lim, { x, z }, dp, lim end
			end
		end
		for _, o in newObs do removeObs(o) end
		local partsNew, merged, merged3 = 0, 0, 0
		for _, pb in placed do
			partsNew += pb.parts
			if #pb.group.lots > 1 then merged += 1 end
			if #pb.group.lots > 2 then merged3 += 1 end
		end
		local partsOld = 0
		for _, l in lots do partsOld += l.old end
		result = { buildings = placed, kept = kept, split = split, capScale = capScale, maxRun = maxRun, maxStoreys = maxSt, pass = passNo, worstDelta = atDp, worstOver = worst,
			worstLimit = atLim, worstAt = at, lots = #lots, groups = #groups, merged = merged, merged3 = merged3, partsNew = partsNew, partsOld = partsOld,
			budget = if limitAt then "measured" else KP.budget }
		if worst <= 0 then break end
	end
	return result
end
-- the city kit (78_citykit.lua), loaded once a run
local KITLIB = nil
local function cityKit(): any
	if not KITLIB then KITLIB = C.run("78_citykit.lua", "lib") end
	return KITLIB
end
if mode == "rebuildplan" then
	return kitPlan(cityKit())
end
-- a kit building of the plan, built, turned to its street and stood on its foot: its world frame (X along its street,
-- its front -Z toward the street) and the attributes the district's other tools read
local function standKit(pb: any, parent: Instance): (Model, any)
	local model, info = cityKit().build(pb.spec)
	local g = pb.group
	local fwd = V3(g.fx, 0, g.fz)
	local right = V3(g.ux, 0, g.uz)
	model:PivotTo(CFrame.fromMatrix(V3(pb.x, pb.foot, pb.z), right, UP, -fwd))
	model.Name = pb.spec.name
	local s = pb.spec.scale
	model:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(pb.x, pb.z, g.ux, g.uz, pb.spec.w * s / 2, pb.spec.d * s / 2))
	model:SetAttribute("Height", math.floor(info.size.Y * 10 + 0.5) / 10)
	model:SetAttribute("Style", "Highstep")
	model:SetAttribute("Block", g.lots[1].block)
	model:SetAttribute("MX", true)
	model:SetAttribute("Z4b", table.concat(g.ids, "+"))
	model:SetAttribute("H1", true)
	model:SetAttribute("Lots", #g.ids)
	if g.lots[1].b.court then model:SetAttribute("Court", g.lots[1].b.court) end
	model.Parent = parent
	return model, info
end

----------------------------------------------------------------------------------------------------------------------------
-- PARTS AND LIGHTS WITHIN 1,024 (flat) of points: Summit City's part of the workspace binned in cells of 64 once
----------------------------------------------------------------------------------------------------------------------------
-- (densityBins: the binning once, then sumAt(x, z) -> parts, lights within 1,024 of (x, z); contract H1's rebuild uses it
-- for its budget)
local function densityBins(): (number, number) -> (number, number)
	local CELL = 64
	local bins = {}
	local k = 0
	local function addAt(pos: Vector3, light: boolean)
		if pos.X < 13900 or pos.X > 20700 or pos.Z < -2800 or pos.Z > 3200 then return end
		local gx, gz = math.floor(pos.X / CELL), math.floor(pos.Z / CELL)
		local key = (gx + 1000) * 4000 + (gz + 1000)
		local e = bins[key]
		if not e then
			e = { 0, 0, gx, gz }
			bins[key] = e
		end
		if light then e[2] += 1 else e[1] += 1 end
	end
	for _, d in workspace:GetDescendants() do
		k += 1
		breathe(k, 20000)
		if d:IsA("BasePart") then
			if d ~= workspace.Terrain then addAt(d.Position, false) end
		elseif d:IsA("Light") then
			local h = d.Parent
			local pos = if h and h:IsA("BasePart") then h.Position elseif h and h:IsA("Attachment") then h.WorldPosition else nil
			if pos then addAt(pos, true) end
		end
	end
	local list = {}
	for _, e in bins do table.insert(list, e) end
	return function(x: number, z: number): (number, number)
		local np, nl = 0, 0
		for _, e in list do
			local cx, cz = (e[3] + 0.5) * CELL, (e[4] + 0.5) * CELL
			if (cx - x) ^ 2 + (cz - z) ^ 2 <= 1024 * 1024 then
				np += e[1]
				nl += e[2]
			end
		end
		return np, nl
	end
end
local function densityAt(points: { { any } }): { any }
	local sumAt = densityBins()
	local res = {}
	for _, pt in points do
		local x, z = pt[2].X, pt[2].Z
		local np, nl = sumAt(x, z)
		table.insert(res, { label = pt[1], x = x, z = z, parts = np, lights = nl })
	end
	return res
end

----------------------------------------------------------------------------------------------------------------------------
-- "dry"
----------------------------------------------------------------------------------------------------------------------------
if mode == "dry" then
	local P = plan()
	local rp = 0
	for _, f in P.roads do rp += #f:GetDescendants() end
	say("DRY RUN (Highstep, contract Z4b): nothing written")
	say("road folders to move: %s (%s instances) of the %s (the %s chains that go: %s; the 3 streets over the ridge laid again whole: %s)", n0(#P.roads), n0(rp), n0(#OLD),
		n0(#ZE.gone), table.concat(ZE.gone, " "), table.concat(ZE.relaid, " "))
	say("fill buildings inside the outline: %s; kerb pines: %s (and %s on the seam's kept strips stay); roadside trees: %s; sidewalk pieces: %s (and %s on the kept strips stay)",
		n0(#P.fill), n0(#P.pines), n0(P.keptPines), n0(#P.trees), n0(#P.walks), n0(P.keptWalks))
	say("other things standing inside (never moved: look at each): %s", n0(#P.other))
	for i, s in P.other do
		if i <= 40 then say("  %s", s) end
	end
	local missing, nPack = {}, 0
	for _, b in ZE.buildings do
		if b.kind == "pack" then
			nPack += 1
			if not proto(b.model) then missing[b.model] = true end
		end
	end
	local ms = {}
	for k in missing do table.insert(ms, k) end
	say("to lay: %s chains (Map.Roads.%s), %s terrace walls + %s piers, %s sidewalk pieces, %s pavings, %s bays, %s buildings (%s catalogue; models missing: %s), %s trees (Pine1 %s, Pine2 %s), %s props",
		n0(#LAY), ROADS_ROOT, n0(#ZE.walls), n0(#ZE.piers), n0(#ZE.walks), n0(#ZE.pavings), n0(#ZE.bays), n0(#ZE.buildings), n0(nPack), if #ms == 0 then "none" else table.concat(ms, " "),
		n0(#ZE.trees), tostring(PINE.Pine1 ~= nil), tostring(PINE.Pine2 ~= nil), n0(#ZE.props))
	local laid = 0
	for _, n in ZE.chains do
		if roadFolder(n) then laid += 1 end
	end
	say("new chains laid already: %s of %s; AI traffic: ZE.Traffic %s, ZE.Streets %s", n0(laid), n0(#ZE.chains), tostring(ZE.Traffic), n0(ZE.Streets))
	-- contract H1: what "apply" / "rebuild" would lay in the part-built lots
	local okK, R = pcall(kitPlan, cityKit())
	if okK then
		local kinds = {}
		for _, pb in R.buildings do
			local k = ("%s %d st"):format(pb.roof or "?", pb.spec.storeys)
			kinds[k] = (kinds[k] or 0) + 1
		end
		local ks = {}
		for k, v in kinds do table.insert(ks, k .. " " .. v) end
		table.sort(ks)
		say("the city kit (contract H1): %s lots of part-built buildings -> %s kit buildings (%s two or three lots merged, %s groups split, %s lots no kit building fits); %s parts (the old %s); the most added within 1,024 %s (budget %s: %s; \"rebuild\" measures the place instead); pass %s; %s",
			n0(R.lots), n0(#R.buildings), n0(R.merged), n0(R.split), n0(#R.kept), n0(R.partsNew), n0(R.partsOld), n0(R.worstDelta), tostring(R.budget),
			if R.worstOver <= 0 then "within" else "OVER by " .. n0(R.worstOver), n0(R.pass), table.concat(ks, ", "))
	else
		say("the city kit (contract H1): its plan FAILED: %s", tostring(R))
	end
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "clear"
----------------------------------------------------------------------------------------------------------------------------
if mode == "clear" then
	local P = plan()
	C.waypoint("Before Highstep clear")
	local k = 0
	for _, list in { P.roads, P.fill, P.pines, P.trees, P.walks } do
		for _, inst in list do
			C.takeOut(inst, REC)
			k += 1
			breathe(k, 25)
		end
	end
	C.waypoint("Highstep clear")
	say("moved to ServerStorage.MXRemoved.%s: %s road folders, %s fill buildings, %s kerb pines, %s roadside trees, %s sidewalk pieces: %s in all (kept where they stand: %s pines and %s sidewalk pieces on the seam's strips)",
		REC, n0(#P.roads), n0(#P.fill), n0(#P.pines), n0(#P.trees), n0(#P.walks), n0(k), n0(P.keptPines), n0(P.keptWalks))
	if #P.other > 0 then say("still standing inside (never moved): %s: run \"dry\" to see them", n0(#P.other)) end
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "terrain": the columns inside the outline from W.height, tile by tile, each tile's ground before kept once
----------------------------------------------------------------------------------------------------------------------------
local function outlineBox(): (number, number, number, number)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	local p = ZE.ground.poly
	for i = 1, #p, 2 do
		x0, x1 = math.min(x0, p[i]), math.max(x1, p[i])
		z0, z1 = math.min(z0, p[i + 1]), math.max(z1, p[i + 1])
	end
	return 4 * math.floor((x0 - 8) / 4), 4 * math.ceil((x1 + 8) / 4), 4 * math.floor((z0 - 8) / 4), 4 * math.ceil((z1 + 8) / 4)
end
local Y0, Y1 = -8, 104 -- (the foot at -0.2, the decks' beds 1.2 under their tops, the crest at 89.8: all inside)
local TILE = 256
if mode == "terrain" then
	local T = workspace.Terrain
	local x0, x1, z0, z1 = outlineBox()
	local rec = record()
	local held = L.folder(rec, "Ground")
	local MATS = { Snow = MAT.Snow, Ground = MAT.Ground, Pavement = MAT.Pavement, Rock = MAT.Rock, Grass = MAT.Grass, Sand = MAT.Sand }
	local cols, tiles, keptNow, keptBefore = 0, 0, 0, 0
	for tx = x0, x1 - 1, TILE do
		for tz = z0, z1 - 1, TILE do
			local ax1, az1 = math.min(tx + TILE, x1), math.min(tz + TILE, z1)
			-- does the tile reach inside the outline at all (a column every 16)
			local any = false
			for x = tx + 2, ax1 - 2, 16 do
				for z = tz + 2, az1 - 2, 16 do
					if inD(x, z) then any = true break end
				end
				if any then break end
			end
			if not any then continue end
			local name = ("Ground_%d_%d"):format(tx, tz)
			if not held:FindFirstChild(name) then
				local copy = T:CopyRegion(Region3int16.new(Vector3int16.new(tx // 4, Y0 // 4, tz // 4), Vector3int16.new(ax1 // 4 - 1, Y1 // 4 - 1, az1 // 4 - 1)))
				copy.Name = name
				copy:SetAttribute("Corner", V3(tx // 4, Y0 // 4, tz // 4))
				copy.Parent = held
				keptNow += 1
			else
				keptBefore += 1
			end
			local region = Region3.new(V3(tx, Y0, tz), V3(ax1, Y1, az1))
			local v = T:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
			local mats, occs, liq = v.SolidMaterial, v.SolidOccupancy, v.LiquidOccupancy
			local nx, nz = (ax1 - tx) / 4, (az1 - tz) / 4
			local ny = (Y1 - Y0) / 4
			for i = 1, nx do
				local x = tx + 4 * i - 2
				for k = 1, nz do
					local z = tz + 4 * k - 2
					if inD(x, z) then
						local h, m = W.height(x, z)
						for j = 1, ny do
							local yc = Y0 + 4 * j - 2
							-- (City 2's tile writer's occupancy: the same ground it writes everywhere)
							local o = math.clamp((h - yc) / 4, 0, 1)
							mats[i][j][k] = if o > 0 then (MATS[m] or MAT.Snow) else MAT.Air
							occs[i][j][k] = o
							liq[i][j][k] = 0
						end
						cols += 1
					end
				end
			end
			T:WriteVoxelChannels(region, 4, { SolidMaterial = mats, SolidOccupancy = occs, LiquidOccupancy = liq })
			tiles += 1
			task.wait()
		end
	end
	say("the ground written: %s columns in %s tiles of %s (inside the outline only; outside each tile's columns written back as they were); tiles kept before writing: %s now, %s by an earlier run (MXRemoved.%s.Ground)",
		n0(cols), n0(tiles), n0(TILE), n0(keptNow), n0(keptBefore), REC)
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "roads": 40_roads.lua one chain at a time (its own background job, waited for)
----------------------------------------------------------------------------------------------------------------------------
if mode == "roads" then
	local P = plan()
	if #P.roads > 0 then
		local names = {}
		for _, f in P.roads do table.insert(names, f.Name) end
		return "not laid: the old road folders still stand (\"clear\" first): " .. table.concat(names, " ")
	end
	local fails = {}
	for i, n in LAY do
		C.run("40_roads.lua", "apply", n)
		local st = _G.MX_Roads
		local t0 = os.clock()
		while st and not st.finished and os.clock() - t0 < 300 do task.wait(0.2) end
		if not st or not st.finished or st.err then table.insert(fails, n .. ": " .. tostring(st and st.err or "not finished")) end
		task.wait()
	end
	say("laid: %s chains (40_roads.lua \"apply\" each: the %s new and the 3 streets over the ridge); failed: %s", n0(#LAY), n0(#ZE.chains),
		if #fails == 0 then "none" else table.concat(fails, "; "))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "apply"
----------------------------------------------------------------------------------------------------------------------------
if mode == "apply" then
	local P = plan()
	if #P.fill + #P.pines + #P.trees + #P.walks + #P.roads > 0 then
		return ("not applied: %s fill buildings, %s kerb pines, %s roadside trees, %s sidewalk pieces, %s old road folders still stand: run \"clear\" first"):format(n0(#P.fill),
			n0(#P.pines), n0(#P.trees), n0(#P.walks), n0(#P.roads))
	end
	local missingRoads = {}
	for _, n in LAY do
		if not roadFolder(n) then table.insert(missingRoads, n) end
	end
	if #missingRoads > 0 then return "not applied: the new roads are not laid (\"roads\" first): " .. table.concat(missingRoads, " ") end
	C.waypoint("Before Highstep apply")
	local B = L.folder(L.folder(map, "MXBuildings"), NAME, true)
	local LAND = L.folder(L.folder(map, "MXLand"), NAME, true)
	local fails, notes = {}, {}
	local function try(what: string, f: () -> ())
		local ok, err = pcall(f)
		if not ok then table.insert(fails, what .. ": " .. tostring(err)) end
	end
	local rng = Random.new(72074)
	local counts = { walls = 0, walk = 0, thick = 0, pave = 0, bays = 0, chalets = 0, pack = 0, parts = 0, trees = 0, fence = 0, props = 0, lights = 0 }

	-- THE TERRACE WALLS and their piers: solid stone from 2.2 under the lower shelf to 1 over the upper (the ground's
	-- step lies inside the wall's thickness); a pier at every joint and free end
	try("walls", function()
		local f = L.folder(LAND, "Walls")
		for i, wl in ZE.walls do
			local a, b = V3(wl[2], 0, wl[3]), V3(wl[4], 0, wl[5])
			local top, bottom, t = wl[6], wl[7], wl[8]
			local along = b - a
			local len = along.Magnitude
			if len > 0.2 then
				local mid = (a + b) / 2
				L.part(C.with(WALLSTONE, { Name = "TerraceWall", Size = V3(t, top - bottom, len), CFrame = CFrame.lookAt(V3(mid.X, (top + bottom) / 2, mid.Z), V3(b.X, (top + bottom) / 2, b.Z)),
					CastShadow = true, Parent = f }))
				counts.walls += 1
			end
			breathe(i, 40)
		end
		for i, pr in ZE.piers do
			local x, z, tx, tz, top, bottom, s = pr[1], pr[2], pr[3], pr[4], pr[5], pr[6], pr[7]
			local u = V3(tx, 0, tz)
			if u.Magnitude < 0.01 then u = V3(1, 0, 0) end
			L.part(C.with(PIERSTONE, { Name = "TerracePier", Size = V3(s, top - bottom, s), CFrame = CFrame.fromMatrix(V3(x, (top + bottom) / 2, z), u.Unit, UP), CastShadow = true, Parent = f }))
			counts.walls += 1
			breathe(i, 40)
		end
	end)

	-- SIDEWALKS: 0.8 over their street, 2 thick or down to 0.3 under the ground under them
	local PAVE = { Name = "Sidewalk", Material = MAT.Cobblestone, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk, CastShadow = false,
		CanTouch = false, Anchored = true, Tags = { "PerfNoRoadShadow" } }
	try("sidewalks", function()
		local f = L.folder(LAND, "Sidewalks")
		for i, w in ZE.walks do
			local top = w[1]
			local q = {}
			for k = 2, #w, 2 do table.insert(q, V3(w[k], 0, w[k + 1])) end
			local th = reachDown(q, top, 2)
			if th > 2 then counts.thick += 1 end
			counts.walk += walkPiece(q, top, th, PAVE, f)
			breathe(i, 40)
		end
	end)

	-- PAVINGS: the courts (cobbles), the yards (packed earth and cobbles), the car parks (asphalt, painted bays), Bell
	-- Square (granite), each down to the ground under it
	try("pavings", function()
		local f = L.folder(LAND, "Pavings")
		local KINDP = {
			court = { Name = "Court", Material = MAT.Cobblestone, Color = RGB(150, 140, 128) },
			yard = { Name = "Yard", Material = MAT.Cobblestone, Color = RGB(132, 112, 92) },
			carpark = { Name = "CarPark", Material = MAT.Asphalt, Color = RGB(58, 60, 64) },
			square = { Name = "Square", Material = MAT.Granite, Color = RGB(196, 190, 182) },
		}
		for i, pv in ZE.pavings do
			local props = table.clone(KINDP[pv.kind] or KINDP.court)
			props.CastShadow = false
			props.CanTouch = false
			props.Tags = { "PerfNoRoadShadow" }
			if pv.box then
				local bx = pv.box
				local c, u = V3(bx[1], 0, bx[2]), V3(bx[3], 0, bx[4])
				local n = V3(-u.Z, 0, u.X)
				local q = { c - u * bx[5] - n * bx[6], c + u * bx[5] - n * bx[6], c + u * bx[5] + n * bx[6], c - u * bx[5] + n * bx[6] }
				local th = reachDown(q, pv.top, 1.8)
				local p = table.clone(props)
				p.Size = V3(bx[5] * 2, th, bx[6] * 2)
				p.CFrame = CFrame.fromMatrix(V3(c.X, pv.top - th / 2, c.Z), u.Unit, UP)
				p.Parent = f
				L.part(p)
				counts.pave += 1
			else
				local t = pv.tris
				for k = 1, #t, 6 do
					local a, b, c = V3(t[k], 0, t[k + 1]), V3(t[k + 2], 0, t[k + 3]), V3(t[k + 4], 0, t[k + 5])
					counts.pave += tri(a, b, c, pv.top, reachDown({ a, b, c }, pv.top, 1.8), props, f)
				end
			end
			breathe(i, 4)
		end
		-- the car parks' bays: painted on the asphalt (no parts)
		for i, b in ZE.bays do
			L.paintLine(V3(b[1], b[5], b[2]), V3(b[3], b[5], b[4]), 0.5, L.C.LineWhite, { up = UP })
			counts.bays += 1
			breathe(i, 50)
		end
	end)

	-- BUILDINGS: the lower town's catalogue buildings (57_fill's pack, each turned to its street, standing as 57_fill's:
	-- kit.span / foundation), no light in any; every other lot a CITY KIT building (contract H1: kitPlan, standKit)
	local kit = C.city2("55_buildings.lua", "kit")
	local stood, notBuilt, lightsOut = 0, {}, 0
	local kitResult = nil
	try("kit buildings", function()
		kitResult = kitPlan(cityKit())
		for i, pb in kitResult.buildings do
			standKit(pb, B)
			counts.chalets += 1
			stood += 1
			breathe(i, 3)
		end
		for _, g in kitResult.kept do table.insert(notBuilt, table.concat(g.ids, "+") .. " (no kit building fits its lot)") end
	end)
	try("buildings", function()
		for i, b in ZE.buildings do
			local rr = Random.new(i * 7919 + 74)
			local m, h
			if b.kind ~= "pack" then
				continue
			end
			if b.kind == "pack" then
				local pr = proto(b.model)
				if not pr then
					table.insert(notBuilt, b.id .. " (" .. b.model .. " missing)")
					continue
				end
				local f = V3(b.fx, 0, b.fz).Unit
				local r = { cx = b.cx, cz = b.cz, ux = -f.Z, uz = f.X, hw = b.w / 2, hd = b.d / 2 }
				local lo, hi = kit.span(r)
				m = L.realBuilding(pr, V3(b.cx, hi - kit.SINK, b.cz), f, b.scale, B, rr, 0.1)
				for _, x in m:GetDescendants() do
					if x:IsA("Light") then
						x:Destroy()
						lightsOut += 1
					end
				end
				kit.foundation(m, r, lo, hi)
				dress(m, rr)
				h = b.h
				m:SetAttribute("Scale", b.scale)
				m:SetAttribute("Catalogue", b.model)
				counts.pack += 1
			end
			m.Name = b.id
			local f = V3(b.fx, 0, b.fz).Unit
			m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(b.cx, b.cz, -f.Z, f.X, b.w / 2, b.d / 2))
			m:SetAttribute("Height", math.floor(h * 10 + 0.5) / 10)
			m:SetAttribute("Style", "Highstep")
			m:SetAttribute("Block", b.block)
			if b.court then m:SetAttribute("Court", b.court) end
			m:SetAttribute("MX", true)
			m:SetAttribute("Z4b", b.id)
			stood += 1
			breathe(i, 4)
		end
	end)

	-- BELL SQUARE's bell tower (a building: MXBuildings, ride walls) and fountain
	try("the square's landmarks", function()
		local f = L.folder(LAND, "Square")
		for _, s in ZE.structs do
			if s.kind == "belltower" then
				local m = bellTower(B, s)
				m:SetAttribute("MX", true)
				m:SetAttribute("Z4b", "BellTower")
				m:SetAttribute("Style", "Highstep")
				m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(s.x, s.z, -s.fz, s.fx, s.s / 2, s.s / 2))
			elseif s.kind == "fountain" then
				fountain(f, s)
			end
		end
	end)

	-- TREES: the pines of the gardens, groves, courts, the square and the back land, each on the ground (or paving) under it
	try("trees", function()
		local f = L.folder(LAND, "Trees")
		for i, t in ZE.trees do
			local g = if t[6] == "paving" then t[5] else ground(t[2], t[3])
			if pine(t[1], t[2], t[3], t[4], g, rng, f) then counts.trees += 1 end
			breathe(i, 20)
		end
	end)

	-- PROPS: every one a crashable unit on the ground (or paving) under it
	try("props", function()
		local f = L.folder(LAND, "Props")
		for i, p in ZE.props do
			local k = p.kind
			if k == "fence" then
				counts.fence += fence(V3(p.ax, 0, p.az), V3(p.bx, 0, p.bz), p.h, p.gate == true, p.picket == true, f)
			else
				local g = if p.on == "ground" then ground(p.x, p.z) else p.y
				local at = V3(p.x, g, p.z)
				if k == "bench" then
					local look = V3(p.fx, 0, p.fz)
					bench(CFrame.lookAt(at, at + look), f) -- (its back on local +Z: the seat faces fx, fz)
				elseif k == "lamp" then
					C.lamp(f, at, V3(p.fx, 0, p.fz), { height = 16, arm = 3, sink = 0.5, name = "StreetLamp", brightness = 6 })
					counts.lights += 1
				elseif k == "stall" then
					umbrella(at, f, rng)
					local fd = V3(p.fx, 0, p.fz)
					local u = if fd.Magnitude > 0.01 then fd.Unit else V3(0, 0, 1)
					prop({ Name = "StallTable", Size = V3(7, 3, 3.2), CFrame = CFrame.fromMatrix(at + u * 2.4 + V3(0, 1.5 - 0.3, 0), u:Cross(UP).Unit, UP), Material = MAT.WoodPlanks,
						Color = WOOD, Parent = f }, "Crate")
				elseif k == "crate" then
					local s = p.s
					prop({ Name = "Crate", Size = V3(s, s, s), CFrame = CFrame.new(at + V3(0, s / 2 - 0.2, 0)) * CFrame.Angles(0, p.turn or 0, 0), Material = MAT.WoodPlanks, Color = WOOD, Parent = f }, "Crate")
				elseif k == "woodpile" then
					local s = p.s
					prop({ Name = "Woodpile", Shape = Enum.PartType.Cylinder, Size = V3(s * 1.6, s * 0.8, s * 0.8), CFrame = CFrame.new(at + V3(0, s * 0.4 - 0.2, 0)) * CFrame.Angles(0, p.turn or 0, 0),
						Material = MAT.Wood, Color = RGB(118, 84, 56), Parent = f }, "Crate")
				elseif k == "planter" then
					local s = p.s
					prop({ Name = "Planter", Size = V3(s, 1.8, s), CFrame = CFrame.new(at + V3(0, 0.9 - 0.2, 0)), Material = MAT.WoodPlanks, Color = RGB(92, 70, 52), Parent = f }, "Crate")
				else
					table.insert(notes, "a prop of kind " .. tostring(k) .. " left out")
				end
				counts.props += 1
			end
			breathe(i, 25)
		end
	end)
	C.waypoint("Highstep apply")
	local nb, nl = C.count(B)
	local np2, nl2 = C.count(LAND)
	say("Highstep: terrace walls and piers %s parts; sidewalks %s parts (%s pieces made thicker to reach the ground); pavings %s parts, %s bays painted; buildings %s stood (%s city-kit, %s catalogue; %s lights taken out); %s pines; %s fence panels, %s props (%s lamps)",
		n0(counts.walls), n0(counts.walk), n0(counts.thick), n0(counts.pave), n0(counts.bays), n0(stood + counts.pack), n0(counts.chalets), n0(counts.pack), n0(lightsOut), n0(counts.trees),
		n0(counts.fence), n0(counts.props), n0(counts.lights))
	if kitResult then
		say("the city kit (contract H1): %s lots of part-built buildings -> %s kit buildings (%s of them two or three lots merged), %s lots kept as they were; their parts %s (the old ones %s); the most added within 1,024 of a point %s (budget %s: %s); pass %s",
			n0(kitResult.lots), n0(#kitResult.buildings), n0(kitResult.merged), n0(#kitResult.kept), n0(kitResult.partsNew), n0(kitResult.partsOld), n0(kitResult.worstDelta),
			tostring(kitResult.budget), if kitResult.worstOver <= 0 then "within" else "OVER by " .. n0(kitResult.worstOver), n0(kitResult.pass))
	end
	say("Map.MXBuildings.%s: %s parts, %s lights; Map.MXLand.%s: %s parts, %s lights", NAME, n0(nb), n0(nl), NAME, n0(np2), n0(nl2))
	for _, s in notBuilt do say("  NOT BUILT %s", s) end
	for _, s in fails do say("FAILED %s", s) end
	for _, s in notes do say("  note %s", s) end
	say("next: add { \"MXBuildings\", \"%s\" } to 80_ridewalls.lua's MORE list and run it; then build/map/breakables.lua; then this builder's \"check\"", NAME)
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "rebuild" / "unrebuild" (contract H1): the part-built buildings of a standing Highstep swapped for the kit's, and back
----------------------------------------------------------------------------------------------------------------------------
if mode == "rebuild" or mode == "unrebuild" then
	local B = map:FindFirstChild("MXBuildings") and map.MXBuildings:FindFirstChild(NAME)
	if not B then return "not done: Map.MXBuildings." .. NAME .. " is not there (Highstep is not built)" end
	local held = L.folder(record(), "Chalets")
	local standing, heldN = 0, 0
	for _, m in B:GetChildren() do
		if m:GetAttribute("H1") then standing += 1 end
	end
	for _, m in held:GetChildren() do
		if m:GetAttribute("MXParent") then heldN += 1 end
	end
	if mode == "unrebuild" and heldN == 0 then
		return ("not done: no part-built building is held in ServerStorage.MXRemoved.%s.Chalets, so there is nothing to put back (%s city-kit buildings stand: laid by \"apply\", not by \"rebuild\"; \"undo\" takes the district away)"):format(REC, n0(standing))
	end
	if mode == "rebuild" and (standing > 0 or heldN > 0) then
		return ("not done: %s city-kit buildings stand in Map.MXBuildings.%s and %s part-built ones are held in ServerStorage.MXRemoved.%s.Chalets: a rebuild has run (or stopped half way), or \"apply\" laid the kit already. \"unrebuild\" first (it puts the part-built ones back), then \"rebuild\""):format(
			n0(standing), NAME, n0(heldN), REC)
	end
	if mode == "unrebuild" then
		C.waypoint("Before Highstep unrebuild")
		local gone, back = 0, 0
		for _, m in B:GetChildren() do
			if m:GetAttribute("H1") then
				m:Destroy()
				gone += 1
			end
		end
		for i, m in held:GetChildren() do
			if m:GetAttribute("MXParent") then
				C.putBack(m)
				back += 1
			end
			breathe(i, 25)
		end
		C.waypoint("Highstep unrebuild")
		say("unrebuilt: %s city-kit buildings gone, %s part-built buildings put back where they stood (from ServerStorage.MXRemoved.%s.Chalets)", n0(gone), n0(back), REC)
		say("next: 80_ridewalls.lua \"apply\"; this builder's \"check\"")
		return table.concat(out, "\n")
	end
	-- the budget from the place as it stands: every point's room = 12,500 - its parts within 1,024 now - the margin
	local sumAt = densityBins()
	local R = kitPlan(cityKit(), function(x: number, z: number): number
		local np = sumAt(x, z)
		return 12500 - KP.margin - np
	end)
	-- (over the margin only: 12,500 itself still holds, laid with a word; over 12,500 itself: nothing laid)
	if R.worstOver > KP.margin and _G.MX_H1Over ~= true then
		return ("not done: even the last pass (%s: runs of up to %s lots, part caps x%s, storeys at most %s) adds %s parts within 1,024 of (%s, %s) where the place has room for %s before 12,500 (its parts there now %s): OVER 12,500 BY %s. Nothing laid. _G.MX_H1Over = true lays it anyway; _G.MX_H1Budget does not apply here (the place is measured)"):format(
			n0(R.pass), n0(R.maxRun), f1(R.capScale), n0(R.maxStoreys), n0(R.worstDelta), n0(R.worstAt and R.worstAt[1] or 0), n0(R.worstAt and R.worstAt[2] or 0),
			n0(R.worstLimit + KP.margin), n0(12500 - KP.margin - R.worstLimit), n0(R.worstOver - KP.margin))
	end
	C.waypoint("Before Highstep rebuild")
	local moved, laid, already, missing, parts, partsOld = 0, 0, 0, {}, 0, 0
	for i, pb in R.buildings do
		local exists = B:FindFirstChild(pb.spec.name)
		if exists and exists:GetAttribute("H1") then
			already += 1
		else
			for _, id in pb.group.ids do
				local old = B:FindFirstChild(id)
				if old and not old:GetAttribute("H1") and not old:GetAttribute("Catalogue") then
					partsOld += (C.count(old))
					old:SetAttribute("MXParent", (old.Parent :: Instance):GetFullName())
					old.Parent = held
					moved += 1
				elseif not held:FindFirstChild(id) then
					table.insert(missing, id)
				end
			end
			local _, info = standKit(pb, B)
			parts += info.parts
			laid += 1
		end
		breathe(i, 3)
	end
	C.waypoint("Highstep rebuild")
	say("REBUILD (contract H1): %s lots of part-built buildings -> %s city-kit buildings (%s of them two lots merged); laid now %s (%s parts), there already %s; part-built buildings moved to ServerStorage.MXRemoved.%s.Chalets: %s (%s parts)",
		n0(R.lots), n0(#R.buildings), n0(R.merged), n0(laid), n0(parts), n0(already), REC, n0(moved), n0(partsOld))
	say("the plan's parts: kit %s, the old ones %s; at its tightest point (%s, %s) it adds %s where the place had room for %s (12,500 less its parts within 1,024 now less %s): %s; pass %s (runs of up to %s lots, part caps x%s, storeys at most %s); groups split for want of a fit %s",
		n0(R.partsNew), n0(R.partsOld), n0(R.worstAt and R.worstAt[1] or 0), n0(R.worstAt and R.worstAt[2] or 0), n0(R.worstDelta), n0(R.worstLimit), n0(KP.margin),
		if R.worstOver <= 0 then "WITHIN"
			elseif R.worstOver <= KP.margin then "into the margin by " .. n0(R.worstOver) .. " (12,500 itself holds)"
			else "OVER 12,500 BY " .. n0(R.worstOver - KP.margin) .. " (laid on _G.MX_H1Over)",
		n0(R.pass), n0(R.maxRun), f1(R.capScale), n0(R.maxStoreys), n0(R.split))
	for _, g in R.kept do say("  KEPT AS IT WAS (no kit building fits its lot): %s", table.concat(g.ids, "+")) end
	if #missing > 0 then say("  lots whose old building was not found: %s", table.concat(missing, " ")) end
	for _, nte in cityKit().NOTES do say("  kit note: %s", nte) end
	say("next: 80_ridewalls.lua \"apply\" (DistrictE is in its MORE list); build/map/breakables.lua (no change expected: no prop added); this builder's \"check\"")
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
	local rec = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
	-- every chain laid
	local laid, inst = 0, 0
	for _, n in LAY do
		local f = roadFolder(n)
		if f then
			laid += 1
			inst += #f:GetDescendants()
		else
			flag("chain %s not laid", n)
		end
	end
	say("chains laid: %s of %s (%s instances)", n0(laid), n0(#LAY), n0(inst))
	-- the streets over the ridge: east of the crest (x 17,330 on) every part as it was (class, size, place to 0.01)
	for _, n in ZE.relaid do
		local new, old = roadFolder(n), rec and rec:FindFirstChild(n)
		if not (new and old) then
			flag("%s: %s", n, if not old then "its old folder is not in MXRemoved." .. REC else "not laid")
			continue
		end
		local keys = {}
		local function key(p: BasePart): string
			return ("%s|%.2f,%.2f,%.2f|%.2f,%.2f,%.2f"):format(p.ClassName, p.Position.X, p.Position.Y, p.Position.Z, p.Size.X, p.Size.Y, p.Size.Z)
		end
		local nOld, nNew, same = 0, 0, 0
		for _, d in old:GetDescendants() do
			if d:IsA("BasePart") and d.Position.X > 17330 then
				keys[key(d)] = (keys[key(d)] or 0) + 1
				nOld += 1
			end
		end
		for _, d in new:GetDescendants() do
			if d:IsA("BasePart") and d.Position.X > 17330 then
				nNew += 1
				local k = key(d)
				if (keys[k] or 0) > 0 then
					keys[k] -= 1
					same += 1
				end
			end
		end
		say("%s east of the crest: %s parts as built, %s now, %s the same to 0.01", n, n0(nOld), n0(nNew), n0(same))
		if same ~= nOld or same ~= nNew then flag("%s's east half is not part for part as it was (%s / %s / %s)", n, n0(nOld), n0(nNew), n0(same)) end
		task.wait()
	end
	-- nothing of this builder on a deck (a part's middle inside a deck by 0.5: the layout's W.roadGap)
	local B = map.MXBuildings:FindFirstChild(NAME)
	local LAND = map.MXLand:FindFirstChild(NAME)
	local onDeck, k = 0, 0
	for _, root in { B, LAND } do
		for _, d in (if root then root:GetDescendants() else {}) do
			if d:IsA("BasePart") then
				k += 1
				if W.roadGap(d.Position.X, d.Position.Z) < -0.5 then
					onDeck += 1
					if onDeck <= 10 then flag("%s stands on a deck at (%s, %s)", d:GetFullName(), n0(d.Position.X), n0(d.Position.Z)) end
				end
				breathe(k, 1500)
			end
		end
	end
	say("pieces of this builder on a deck: %s of %s", n0(onDeck), n0(k))
	-- no terrain over a deck: each new chain's (and the 3 streets' west halves') middle line every 12 studs, the voxels
	-- whose middle is 1 or more over the deck's top
	local T = workspace.Terrain
	local over, samples = 0, 0
	local mine = {}
	for _, n in LAY do mine[n] = true end
	for _, ch in W.Chains do
		if mine[ch.name] then
			for i = 2, #ch.pts do
				local a, b = ch.pts[i - 1], ch.pts[i]
				if not (inD(a.X, a.Z) or inD(b.X, b.Z)) then continue end
				local len = (b - a).Magnitude
				for s = 6, len, 12 do
					local p = a:Lerp(b, s / len)
					local top = p.Y + W.TOP
					local region = Region3.new(V3(p.X - 2, top + 0.5, p.Z - 2), V3(p.X + 2, top + 8.5, p.Z + 2)):ExpandToGrid(4)
					local v = T:ReadVoxelChannels(region, 4, { "SolidOccupancy" })
					local lowY = region.CFrame.Position.Y - region.Size.Y / 2
					samples += 1
					local bad = false
					for ix = 1, #v.SolidOccupancy do
						for iy = 1, #v.SolidOccupancy[ix] do
							local yc = lowY + 4 * iy - 2
							for iz = 1, #v.SolidOccupancy[ix][iy] do
								if yc >= top + 1 and v.SolidOccupancy[ix][iy][iz] > 0.02 then bad = true end
							end
						end
					end
					if bad then
						over += 1
						if over <= 10 then flag("terrain over %s at (%s, %s)", ch.name, n0(p.X), n0(p.Z)) end
					end
				end
				breathe(i, 8)
			end
		end
	end
	say("terrain over a deck: %s of %s samples", n0(over), n0(samples))
	-- the terrace walls on their steps: the terrain 10 off each face (a ray) between the wall's foot and its top
	local wallBad, wallN = 0, 0
	for i, wl in ZE.walls do
		local a, b = V3(wl[2], 0, wl[3]), V3(wl[4], 0, wl[5])
		local t = (b - a)
		if t.Magnitude < 0.2 then continue end
		local nrm = V3(-t.Unit.Z, 0, t.Unit.X)
		for _, u in { 0.1, 0.5, 0.9 } do
			local c = a:Lerp(b, u)
			for _, sgn in { 1, -1 } do
				local q = c + nrm * sgn * 10
				local g = C.groundY(q.X, q.Z, wl[6] + 30)
				wallN += 1
				if not g or g < wl[7] + 0.4 or g > wl[6] - 0.2 then
					wallBad += 1
					if wallBad <= 10 then flag("terrace wall %s at (%s, %s): the ground %s off its face is %s (the wall %s .. %s)", n0(wl[1]), n0(c.X), n0(c.Z), n0(10),
						if g then f1(g) else "none", f1(wl[7]), f1(wl[6])) end
				end
			end
		end
		breathe(i, 20)
	end
	say("the terrace walls: the ground off their faces between foot and top at %s of %s rays", n0(wallN - wallBad), n0(wallN))
	-- every prop crashable (tagged Breakable, or a part of a Model breakables.lua knows) and on its ground
	local KNOWN = { Bench = true, BeachUmbrella = true, PowerPole = true, Pine1 = true, Pine2 = true, StreetLamp = true }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true -- (the ground under a prop: terrain, a paving, a sidewalk; never a pine's foliage, another fence panel or an umbrella)
	local notCrash, high, deep, units = 0, 0, 0, 0
	local worstHigh, worstDeep = 0, 0
	local function unitOf(d: BasePart): Instance
		local m = d.Parent
		while m and m ~= LAND and not m:IsA("Model") do m = m.Parent end
		return if m and m:IsA("Model") then m else d
	end
	local seen = {}
	for _, sub in { "Props", "Trees", "Square" } do
		local f = LAND and LAND:FindFirstChild(sub)
		for i, d in (if f then f:GetDescendants() else {}) do
			if d:IsA("BasePart") then
				local u = unitOf(d)
				local ok = CS:HasTag(d, "Breakable") or (u:IsA("Model") and (KNOWN[u.Name] == true or CS:HasTag(u, "Breakable")))
				-- (the fountain's basin and water are a structure, not a prop)
				if not ok and not (d.Name == "Rim" or d.Name == "Water") then
					notCrash += 1
					if notCrash <= 10 then flag("%s is not crashable", d:GetFullName()) end
				end
				if not seen[u] and not (d.Name == "Rim" or d.Name == "Water") then
					seen[u] = true
					units += 1
					-- its foot: the lowest point of any of its parts; the ground: the first surface under its middle, the unit
					-- itself left out
					local lo = math.huge
					local parts = if u:IsA("Model") then u:GetDescendants() else { u }
					for _, p in parts do
						if p:IsA("BasePart") then
							local cf, sz = p.CFrame, p.Size / 2
							for _, sx in { -1, 1 } do
								for _, sy in { -1, 1 } do
									for _, sz3 in { -1, 1 } do lo = math.min(lo, (cf * V3(sz.X * sx, sz.Y * sy, sz.Z * sz3)).Y) end
								end
							end
						end
					end
					local pos = posOf(u) or d.Position
					params.FilterDescendantsInstances = { u }
					-- (a fence panel follows the ground from end to end: its bottom edge against the ground at its two ends
					-- and its middle, the worst of the three)
					local samples = { { pos, lo } }
					if u:IsA("BasePart") and u.Name == "Fence" then
						samples = {}
						for _, s in { -0.5, 0, 0.5 } do
							local e = u.CFrame * V3(0, -u.Size.Y / 2, u.Size.Z * s)
							table.insert(samples, { e, e.Y })
						end
					end
					local dyMin, dyMax, any = math.huge, -math.huge, false
					for _, sm in samples do
						local h2 = workspace:Raycast(V3(sm[1].X, sm[2] + 6, sm[1].Z), V3(0, -40, 0), params)
						if h2 then
							any = true
							dyMin = math.min(dyMin, sm[2] - h2.Position.Y)
							dyMax = math.max(dyMax, sm[2] - h2.Position.Y)
						end
					end
					local hit = if any then true else nil
					if hit then
						local dy = if dyMax > 0.3 then dyMax else dyMin
						if dy > 0.3 then
							high += 1
							worstHigh = math.max(worstHigh, dy)
							if high <= 6 then flag("%s stands %s over the ground at (%s, %s)", u:GetFullName(), string.format("%.2f", dy), n0(pos.X), n0(pos.Z)) end
						elseif dy < -0.6 and not (u:IsA("Model") and (u.Name == "Pine1" or u.Name == "Pine2")) then
							deep += 1
							worstDeep = math.min(worstDeep, dy)
							if deep <= 6 then flag("%s stands %s into the ground at (%s, %s)", u:GetFullName(), string.format("%.2f", -dy), n0(pos.X), n0(pos.Z)) end
						end
					end
				end
			end
			breathe(i, 400)
		end
	end
	say("props and trees: %s units; parts not crashable: %s; over the ground by more than 0.3: %s (the most %.2f); into it by more than 0.6 (pines' trunks stand 0.5 in): %s",
		n0(units), n0(notCrash), n0(high), worstHigh, n0(deep))
	-- BRAM's spot: nothing of this builder within 6, his sidewalk (avenue 2's east strip) standing under him
	local bram = V3(15784, 0.8, 400)
	local nearest = math.huge
	for _, root in { B, LAND } do
		for _, d in (if root then root:GetDescendants() else {}) do
			if d:IsA("BasePart") then nearest = math.min(nearest, (flat(d.Position) - flat(bram)).Magnitude - math.max(d.Size.X, d.Size.Z) / 2) end
		end
	end
	local under = workspace:Raycast(bram + V3(0, 5, 0), V3(0, -8, 0))
	say("BRAM (15784, 400): the nearest piece of this builder about %s away; under him: %s at %s", f1(nearest), if under then under.Instance:GetFullName() else "nothing",
		if under then string.format("%.2f", under.Position.Y) else "-")
	if nearest < 6 then flag("a piece of this builder within 6 of BRAM") end
	if not under or not string.find(under.Instance:GetFullName(), "Sidewalk", 1, true) then flag("no sidewalk under BRAM") end
	-- the bank and the two stores stand
	for _, p in { { "Banks", "summit" }, { "Stores", "summit1" }, { "Stores", "summit2" } } do
		local f = map:FindFirstChild(p[1])
		if not (f and f:FindFirstChild(p[2])) then flag("Map.%s.%s is missing", p[1], p[2]) end
	end
	-- what stands
	local nb, nl = 0, 0
	for _, m in (if B then B:GetChildren() else {}) do
		nb += 1
		local _, ls = C.count(m)
		nl += ls or 0
	end
	say("buildings standing: %s (of %s + the bell tower; lights in them: %s)", n0(nb), n0(#ZE.buildings), n0(nl))
	if nl > 0 then flag("%s lights in Highstep's buildings", n0(nl)) end
	-- the scale rule (the coordinator, 2026-11-23): no Pack design under x0.62, no Prefab under x0.9, no door under 6.2
	-- (a catalogue building's scale is its attribute Scale; a kit building's door its attribute DoorHeight, set by the kit:
	-- 7.5 x its scale). Contract H1: every building of the district a kit building or a catalogue one (or the bell tower)
	local small, lowDoor, nCat, nKit, nOther = 0, 0, 0, 0, 0
	for _, m in (if B then B:GetChildren() else {}) do
		local sc = m:GetAttribute("Scale")
		if typeof(sc) == "number" and m:GetAttribute("Catalogue") then
			nCat += 1
			local cat = tostring(m:GetAttribute("Catalogue") or "")
			local least = if string.sub(cat, 1, 9) == "building_" then 0.62 else 0.9
			if sc < least - 1e-6 then
				small += 1
				if small <= 6 then flag("%s (%s) stands at x%s: under x%s", m.Name, cat, string.format("%.2f", sc), string.format("%.2f", least)) end
			end
		elseif m:GetAttribute("CityKit") then
			nKit += 1
			local door = m:GetAttribute("DoorHeight")
			if typeof(door) ~= "number" or door < 6.2 then
				lowDoor += 1
				if lowDoor <= 6 then flag("%s's door is %s (under 6.2)", m.Name, tostring(door)) end
			end
		elseif m.Name ~= "BellTower" then
			nOther += 1
			if nOther <= 6 then flag("%s is neither a city-kit building nor a catalogue one", m.Name) end
		end
	end
	say("the scale rule and contract H1: %s catalogue buildings (under their scale %s), %s city-kit buildings (doors under 6.2: %s), %s others (want 0)", n0(nCat), n0(small),
		n0(nKit), n0(lowDoor), n0(nOther))
	-- contract H1: each kit building's foot on its ground (rays down at its footprint's corners and middle, the building
	-- itself left out: the ground at most 0.3 under its foot, at most KP.level + 0.1 over it: the planner sets the foot 0.05
	-- under the lowest ground it samples on a 7.5 grid and allows the walls' ground a spread of KP.level) and no two kit
	-- buildings' boxes overlapping
	do
		local sunkMax = KP.level + 0.1
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.RespectCanCollide = true
		local floatN, sunkN, worstF, worstS, boxes = 0, 0, 0, 0, {}
		for i, m in (if B then B:GetChildren() else {}) do
			if m:GetAttribute("CityKit") then
				local pv = m:GetPivot()
				local rect = string.split(tostring(m:GetAttribute("C2Rect") or ""), ",")
				local hw, hd = tonumber(rect[5]) or 10, tonumber(rect[6]) or 10
				rp.FilterDescendantsInstances = { m }
				for _, sxz in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
					local p = pv * V3(sxz[1] * (hw - 1.5), 0, sxz[2] * (hd - 1.5))
					local hit = workspace:Raycast(p + V3(0, 6, 0), V3(0, -20, 0), rp)
					if hit then
						local dy = pv.Position.Y - hit.Position.Y
						if dy > 0.3 then
							floatN += 1
							worstF = math.max(worstF, dy)
							if floatN <= 4 then flag("kit building %s's foot %s over the ground at (%s, %s) (the ray met %s)", m.Name, string.format("%.2f", dy), n0(p.X), n0(p.Z), hit.Instance:GetFullName()) end
						elseif dy < -sunkMax then
							sunkN += 1
							worstS = math.max(worstS, -dy)
							if sunkN <= 4 then flag("kit building %s's foot %s under the ground at (%s, %s) (the ray met %s)", m.Name, string.format("%.2f", -dy), n0(p.X), n0(p.Z), hit.Instance:GetFullName()) end
						end
					end
				end
				-- (its box in its own frame: every part's corners in the pivot's axes, eaves, balconies and signs included;
				-- GetBoundingBox's orientation is not relied on)
				local lo, hi = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						local h = d.Size / 2
						for c = 0, 7 do
							local q = pv:PointToObjectSpace(d.CFrame:PointToWorldSpace(V3(if c % 2 == 0 then -h.X else h.X, if c % 4 < 2 then -h.Y else h.Y, if c < 4 then -h.Z else h.Z)))
							lo, hi = lo:Min(q), hi:Max(q)
						end
					end
				end
				table.insert(boxes, { m = m, cf = pv * CFrame.new((lo + hi) / 2), size = hi - lo })
				breathe(i, 20)
			end
		end
		local overlapN = 0
		for i = 1, #boxes do
			for j = i + 1, #boxes do
				local a, b = boxes[i], boxes[j]
				local dpos = b.cf.Position - a.cf.Position
				if math.abs(dpos.X) < (a.size.Magnitude + b.size.Magnitude) / 2 and math.abs(dpos.Z) < (a.size.Magnitude + b.size.Magnitude) / 2 then
					-- separating axes in plan: each box's two horizontal axes
					local sep = false
					for _, ax in { a.cf.RightVector, a.cf.LookVector, b.cf.RightVector, b.cf.LookVector } do
						local axf = V3(ax.X, 0, ax.Z)
						if axf.Magnitude > 0.1 then
							axf = axf.Unit
							local function ext(o: any): number
								return math.abs(o.cf.RightVector:Dot(axf)) * o.size.X / 2 + math.abs(o.cf.LookVector:Dot(axf)) * o.size.Z / 2
							end
							if math.abs(dpos:Dot(axf)) >= ext(a) + ext(b) - 0.05 then sep = true end
						end
					end
					if not sep then
						overlapN += 1
						if overlapN <= 4 then flag("kit buildings %s and %s: their boxes overlap", a.m.Name, b.m.Name) end
					end
				end
			end
		end
		say("kit buildings on their ground: %s feet over it by more than 0.3 (the most %s), %s under it by more than %s (the most %s); boxes overlapping: %s pairs",
			n0(floatN), string.format("%.2f", worstF), n0(sunkN), string.format("%.2f", sunkMax), string.format("%.2f", worstS), n0(overlapN))
	end
	-- parts and lights within 1,024: a grid over Summit City
	local pts = {}
	for x = 15000, 19600, 200 do
		for z = -1600, 2000, 200 do table.insert(pts, { ("(%s, %s)"):format(n0(x), n0(z)), V3(x, 0, z) }) end
	end
	local res = densityAt(pts)
	local mp, ml = res[1], res[1]
	for _, r in res do
		if r.parts > mp.parts then mp = r end
		if r.lights > ml.lights then ml = r end
	end
	say("the most within 1,024: %s parts at %s, %s lights at %s (the budget: 12,500 and 165)", n0(mp.parts), mp.label, n0(ml.lights), ml.label)
	if mp.parts > 12500 then flag("parts over 12,500 within 1,024 of %s", mp.label) end
	if ml.lights > 165 then flag("lights over 165 within 1,024 of %s", ml.label) end
	say("RESULT: %s things to look at", n0(look))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "undo"
----------------------------------------------------------------------------------------------------------------------------
C.waypoint("Before Highstep undo")
local gone = 0
for _, root in { map:FindFirstChild("MXBuildings"), map:FindFirstChild("MXLand") } do
	local f = root and root:FindFirstChild(NAME)
	if f then
		f:Destroy()
		gone += 1
	end
end
-- (the district's own stop signs: 45_signals.lua's grid ET, which the old layout does not have)
local landF = map:FindFirstChild("MXLand")
for _, n in { "SignalsET", "StopSignsET" } do
	local f = landF and landF:FindFirstChild(n)
	if f then
		f:Destroy()
		gone += 1
	end
end
local rec = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
-- (contract H1: the part-built buildings a "rebuild" kept belong to the district that is going: gone with it)
local heldChalets = rec and rec:FindFirstChild("Chalets")
if heldChalets then
	heldChalets:Destroy()
	gone += 1
end
local roadsGone = 0
for _, n in ZE.chains do
	local f = roadFolder(n)
	if f then
		f:Destroy()
		roadsGone += 1
	end
end
-- (the 3 streets over the ridge: their new folders go only when their old ones are kept to put back)
for _, n in ZE.relaid do
	local kept0 = rec and rec:FindFirstChild(n)
	local f = roadFolder(n)
	if kept0 and f then
		f:Destroy()
		roadsGone += 1
	end
end
local back, k = 0, 0
local groundF = rec and rec:FindFirstChild("Ground")
for _, inst in (if rec then rec:GetChildren() else {}) do
	if inst ~= groundF and inst:GetAttribute("MXParent") then
		C.putBack(inst)
		back += 1
		k += 1
		breathe(k, 25)
	end
end
local pasted = 0
for _, tr in (if groundF then groundF:GetChildren() else {}) do
	local c = tr:GetAttribute("Corner")
	if typeof(c) == "Vector3" then
		workspace.Terrain:PasteRegion(tr :: any, Vector3int16.new(c.X, c.Y, c.Z), true)
		tr:Destroy()
		pasted += 1
		task.wait()
	end
end
C.waypoint("Highstep undo")
say("undone: %s folders of this builder gone, %s road folders gone, %s things put back where they stood, %s ground tiles pasted back", n0(gone), n0(roadsGone), n0(back), n0(pasted))
say("next (reports/Z4b.md, Undo): pre/Z4b/layouts/east.lua back over layouts/east.lua; 60_world \"net\" / \"slip\" for the east, the rural's \"net\" again; 45_signals for the east; 75_map for the east; ride walls; breakables")
return table.concat(out, "\n")
