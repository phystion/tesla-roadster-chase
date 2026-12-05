-- map-expansion/72_district_C.lua (contract Zb / Z3b, 2026-11-23: contracts/Zb_city_district.md; revised the same day for
-- contract G1, the relief rule: contracts/G1_relief_rule.md): everything of Coral Key's re-laid west, SEA FAN, that is not a
-- road. Its roads are chains of the layout's block "CONTRACT Z3b" (layouts/south_z3b.lua: copy it over layouts/south.lua
-- first, the built one kept as pre/Z3b/layouts/south.lua), laid by the standing 40_roads.lua AT THEIR HEIGHTS (the chains'
-- points carry them); this builds round them from the same layout's W.Z3b (one source: tools/z3b_gen.py, z3b_blocks.py and
-- z3b_ground.py made it, tools/z3b_check.py and z3b_network.luau checked it offline). Region "south" only. The run order
-- and the undo order, with the two traps: reports/Z3b.md. Modelled on contract Z1b's 72_district_NH.lua (its modes, its
-- clear / undo records, its ground copy, its sidewalk cut) and, for the heights, on contract Z4b's 72_district_E.lua (its
-- walls, its sidewalks down to the ground); what it builds is this district's.
--   "dry"     what "clear" would move (the road folders of the 18 standing chains that go, the fill buildings, kerb palms,
--             roadside trees and sidewalk pieces inside the district), what else stands inside (listed, never moved); the
--             catalogue buildings "apply" would stand. Nothing written.
--   "clear"   BEFORE the roads: all that MOVED to ServerStorage.MXRemoved.DistrictC (attribute MXParent: where each stood),
--             yielding every 25 (Studio's bridge answers all the while).
--   "terrain" after "clear", BEFORE the roads: THE DISTRICT's OWN GROUND written from the layout's W.Z3b.grid (every voxel
--             column of the district: the new decks' beds at their heights, the sidewalks' and the pads' ground, the courts
--             and car parks as paved ground (Cobblestone, Asphalt), the lawns and banks relaxed between them from the shore
--             to the ridge, the raised square, the cutting's floor, THE LAGOON's basin and water (the sea's own rule: water
--             up to y -3 where the ground is under -2.6), steep banks as Rock), from y -16 to 40, never within 6 of a slip
--             lane's part; the ground as it was kept first as one TerrainRegion in MXRemoved.DistrictC ("undo" pastes it
--             back). Tile by tile, yielding.
--   "roads"   the 27 new chains (40_roads.lua "apply" one chain at a time; each waited for).
--   "apply"   AFTER the roads, 60_world "net" (and the rural region's "net" again: the trap) and 45_signals for the south:
--             the sidewalk rings (0.8 over their street, climbing with it: each piece level across its mitred ends, as
--             thick as reaches 0.3 into the ground at its inner edge; the bridges' walks with a parapet), THE CUTTING's
--             retaining walls (Lagoon Way under Pearl Lane: solid, 3.2 over the land, up to the bridge's underside under
--             it) and its four lamps, the car parks' bays (painted on the paved ground where a ray finds it), the pool
--             decks and pools (at their hotel's pad), THE RAISED SQUARE (its plaza at 12, the SEA FAN fountain, the bandshell,
--             its paths ramping down to the sidewalks), the bridges' piers (up to each bridge's own underside), THE JUMP's
--             run-out bars on Marlin Way's deck, the buildings (57_fill's catalogue by L.realBuilding, each turned to its
--             street and standing at its PAD: its door's street level; a foundation down to the lowest ground under it; no
--             light, in Sea Fan's colours), the palms (lawns, square, banks, lido) and kerb palms (dropped where one reaches
--             over its street's lanes, as 57_fill's), the props (lamps, benches, umbrellas: every one a unit
--             build/map/breakables.lua knows). Owns Map.MXBuildings.DistrictC (every building: 80_ridewalls.lua's MORE list
--             needs { "MXBuildings", "DistrictC" }) and Map.MXLand.DistrictC.
--   "check"   read only, after "apply" (and after breakables.lua): every new chain laid, nothing of this builder on a new
--             deck, no terrain at or over a new deck at its height, the clear height under Pearl Lane's bridge (18+), the
--             cutting's walls and lamps, the lagoon's water (present, under every bridge's own deck by 1.2+, never within 4
--             of another deck), every prop crashable, every prop and building on the ground the build wrote (none more than
--             0.3 over it or 0.6 into it: a palm by its trunk's foot, settled 0.4 under at "apply"), every building's door at
--             its street's level (its pad 1.0 under the sidewalk in front of it, within 0.6), the buildings standing with no
--             light, parts and lights within 1,024 (the most), what stands.
--   "undo"    this builder's folders gone, the new chains' road folders gone, everything in MXRemoved.DistrictC put back
--             where it stood (the old roads as they were laid), the ground pasted back. Then the layout back
--             (pre/Z3b/layouts/south.lua over layouts/south.lua) and the network: reports/Z3b.md.
-- Nothing here touches 57_fill / 50_sidewalks / 45_signals' folders but by moving children out (undo puts them back).
local C, mode = ...
assert(C.region == "south", "72_district_C.lua builds Coral Key: _G.MX_REGION = nil (or \"south\") first")
local MODES = { dry = true, clear = true, terrain = true, roads = true, apply = true, check = true, undo = true }
assert(MODES[mode], "mode: dry | clear | terrain | roads | apply | check | undo")
local W = C.world()
local Z3 = assert(W.Z3b, "this south layout has no contract Z3b block: copy layouts/south_z3b.lua over layouts/south.lua first")
local L = C.lib()
local map = C.map
local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local V3 = Vector3.new
local RGB = Color3.fromRGB
local MAT = Enum.Material
local NAME = "DistrictC"
local REC = "DistrictC"
local ROOTF = "MXSouth"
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
local function pts2(fl: { number }, from: number?, to: number?): { Vector3 }
	local p = {}
	for i = from or 1, to or #fl, 2 do table.insert(p, V3(fl[i], 0, fl[i + 1])) end
	return p
end
local inD = Z3.inDistrict
local function posOf(inst: Instance): Vector3?
	if inst:IsA("BasePart") then return inst.Position end
	if inst:IsA("Model") then return inst:GetPivot().Position end
	return nil
end
local MINE = {}
for _, n in Z3.chains do MINE[n] = true end

----------------------------------------------------------------------------------------------------------------------------
-- THE NEW DECKS' QUADS (40_roads' sections: build/map/lib.lua's L.sections, the trims and the lowStart as it lays them), for
-- the checks and the terrain mask
----------------------------------------------------------------------------------------------------------------------------
local function deckQuads(ch: any): { { Vector3 } }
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
		-- (flat corners; y1 / y2: the node heights at its two sections: the deck's top W.TOP over them)
		local quad: any = { L.secPoint(secs[i], -hw), L.secPoint(secs[i], hw), L.secPoint(secs[i + 1], hw), L.secPoint(secs[i + 1], -hw) }
		quad.y1, quad.y2 = ch.pts[i].Y, ch.pts[i + 1].Y
		table.insert(q, quad)
	end
	return q
end
-- the deck's top over a plan point inside its quad
local function quadTop(q: any, p: Vector3): number
	local a, b = (q[1] + q[2]) / 2, (q[3] + q[4]) / 2
	local d = b - a
	local t = if d.Magnitude > 1e-6 then math.clamp((p - a):Dot(d) / d:Dot(d), 0, 1) else 0
	return (q.y1 or 0) + ((q.y2 or 0) - (q.y1 or 0)) * t + W.TOP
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
local function newQuads(): { { Vector3 } }
	local q = {}
	for _, ch in W.Chains do
		if MINE[ch.name] then
			for _, x in deckQuads(ch) do table.insert(q, x) end
		end
	end
	return q
end
-- how far (x, z) is from the edge of a new deck (math.huge where none is within ~48): its segments binned as W.roadGap's
local NEW = {}
for _, ch in W.Chains do
	if MINE[ch.name] then
		for i = 2, #ch.pts do
			local a, b = ch.pts[i - 1], ch.pts[i]
			if i == 2 and ch.trim0 then a += (b - a).Unit * ch.trim0 end
			if i == #ch.pts and ch.trim1 then b += (a - b).Unit * ch.trim1 end
			local wmax = ch.width
			if ch.widths then wmax = math.max(table.unpack(ch.widths)) end
			local s = { ax = a.X, az = a.Z, bx = b.X, bz = b.Z, full = wmax / 2 }
			for gx = math.floor((math.min(a.X, b.X) - s.full - 48) / 128), math.floor((math.max(a.X, b.X) + s.full + 48) / 128) do
				for gz = math.floor((math.min(a.Z, b.Z) - s.full - 48) / 128), math.floor((math.max(a.Z, b.Z) + s.full + 48) / 128) do
					local key = gx * 4096 + gz
					NEW[key] = NEW[key] or {}
					table.insert(NEW[key], s)
				end
			end
		end
	end
end
local function newGap(x: number, z: number): number
	local list = NEW[math.floor(x / 128) * 4096 + math.floor(z / 128)]
	if not list then return math.huge end
	local best = math.huge
	for _, s in list do
		local dx, dz = s.bx - s.ax, s.bz - s.az
		local u = math.clamp(((x - s.ax) * dx + (z - s.az) * dz) / (dx * dx + dz * dz), 0, 1)
		best = math.min(best, math.sqrt((s.ax + dx * u - x) ^ 2 + (s.az + dz * u - z) ^ 2) - s.full)
	end
	return best
end

----------------------------------------------------------------------------------------------------------------------------
-- WHAT GOES: the road folders of the chains that go, the fill buildings, kerb palms, roadside trees and sidewalk pieces
-- inside the district
----------------------------------------------------------------------------------------------------------------------------
local function plan(): any
	local P = { roads = {}, fill = {}, trees = {}, walks = {}, other = {} }
	local roads = map:FindFirstChild("Roads")
	local root = roads and roads:FindFirstChild(ROOTF)
	for _, n in Z3.gone do
		local f = root and root:FindFirstChild(n)
		if f then table.insert(P.roads, f) end
	end
	local bld = map:FindFirstChild("MXBuildings")
	local fill = bld and bld:FindFirstChild("FillC")
	for _, m in (if fill then fill:GetChildren() else {}) do
		local p = posOf(m)
		if p and inD(p.X, p.Z) then table.insert(P.fill, m) end
	end
	local land = map:FindFirstChild("MXLand")
	for _, fname in { "PalmsC", "Roadsidesouth" } do
		local f = land and land:FindFirstChild(fname)
		for _, t in (if f then f:GetChildren() else {}) do
			local p = posOf(t)
			if p and inD(p.X, p.Z) then table.insert(P.trees, t) end
		end
	end
	local sw = land and land:FindFirstChild("SidewalksC")
	for _, s in (if sw then sw:GetChildren() else {}) do
		if s:IsA("BasePart") and inD(s.Position.X, s.Position.Z) then table.insert(P.walks, s) end
	end
	-- anything else standing inside (listed, never moved): the other folders of MXBuildings / MXLand, one level down
	local known = { FillC = true, PalmsC = true, Roadsidesouth = true, SidewalksC = true, SignalsC = true, StopSignsC = true, [NAME] = true }
	for _, r in { bld, land } do
		for _, f in (if r then r:GetChildren() else {}) do
			if not known[f.Name] then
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
-- THE CATALOGUE (57_fill.lua's pack) and Sea Fan's look
----------------------------------------------------------------------------------------------------------------------------
local function proto(name: string): Instance?
	local BL = SS:FindFirstChild("MapProps") and SS.MapProps:FindFirstChild("Buildings")
	if not BL then return nil end
	return (BL:FindFirstChild("Pack") and BL.Pack:FindFirstChild(name)) or (BL:FindFirstChild("Prefab") and BL.Prefab:FindFirstChild(name))
end
local LOOK = { walls = {}, trim = RGB(Z3.look.trim[1], Z3.look.trim[2], Z3.look.trim[3]) }
for _, c in Z3.look.walls do table.insert(LOOK.walls, RGB(c[1], c[2], c[3])) end
local ACCENT = RGB(Z3.look.accent[1], Z3.look.accent[2], Z3.look.accent[3])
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

----------------------------------------------------------------------------------------------------------------------------
-- PIECES: a box from four corners (a rectangle), a right-angled wedge (one WedgePart), a triangle (lib's two wedges)
----------------------------------------------------------------------------------------------------------------------------
local function boxOf(c: { Vector3 }, top: number, thick: number, props: any, parent: Instance): BasePart
	local along = flat(c[2] - c[1])
	local across = flat(c[4] - c[1])
	local mid = (c[1] + c[2] + c[3] + c[4]) / 4
	local p = table.clone(props)
	p.Size = V3(across.Magnitude, thick, along.Magnitude)
	p.CFrame = CFrame.fromMatrix(V3(mid.X, top - thick / 2, mid.Z), across.Unit, Vector3.yAxis)
	p.Parent = parent
	return L.part(p)
end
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
-- a triangle on the plane of its three corners (their heights), the solid hanging `thick` under it
local function tri3(a: Vector3, b: Vector3, c: Vector3, thick: number, props: any, parent: Instance): number
	local pr = table.clone(props)
	pr.Parent = parent
	return #L.triangle(a, b, c, thick, pr)
end
-- a sidewalk piece (kerb k0 k1, inner l1 l0, flat) with its top at its two mitred ends (h0 at k0 / l0, h1 at k1 / l1):
-- tools/z3b_blocks.py's split_walk3, the same cut. Where its inner side runs parallel to the kerb: one box climbing from h0
-- to h1 along the kerb (its top a plane, level across) and at most two right-angled wedges, each level at its end's
-- height; else two triangles through the corners' heights. Every joint of a ring is one level line: no step.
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
	local a, b = math.max(0, u0), math.min(Lk, u1)
	if b - a <= 0.05 then return two() end
	local pa, pb = k0 + t * a + nrm * (w / 2), k0 + t * b + nrm * (w / 2)
	L.beam(P(pa, h0), P(pb, h1), w, thick, Vector3.yAxis, C.with(props, { Parent = parent }), 0)
	local n = 1
	local function rw(pc: Vector3, x: Vector3, y: Vector3, top: number)
		if rightWedge(pc, x, y, top, thick, props, parent) then n += 1 end
	end
	if u0 > 0.05 then rw(k0 + t * u0, k0, l0, h0) elseif u0 < -0.05 then rw(k0 + nrm * w, k0, l0, h0) end
	if u1 < Lk - 0.05 then rw(k0 + t * u1, k1, l1, h1) elseif u1 > Lk + 0.05 then rw(k1 + nrm * w, k1, l1, h1) end
	return n
end
-- a crashable unit's look: as 68_rural_places.lua makes them
local WOOD = RGB(124, 92, 64)
local function bench(cf: CFrame, folder: Instance)
	local m = Instance.new("Model")
	m.Name = "Bench"
	m:SetAttribute("MX", true)
	L.part({ Name = "Seat", Size = V3(5, 0.4, 1.6), CFrame = cf * CFrame.new(0, 1.6, 0), Material = MAT.WoodPlanks, Color = WOOD, CanCollide = true, CastShadow = false, Parent = m })
	L.part({ Name = "Back", Size = V3(5, 1.4, 0.3), CFrame = cf * CFrame.new(0, 2.7, 0.75), Material = MAT.WoodPlanks, Color = WOOD, CastShadow = false, Parent = m })
	L.part({ Name = "Legs", Size = V3(4.4, 1.5, 1.2), CFrame = cf * CFrame.new(0, 0.65, 0), Material = MAT.Metal, Color = RGB(52, 54, 58), CanCollide = false, CastShadow = false, Parent = m })
	m.Parent = folder
end
local UMB = { RGB(244, 92, 92), RGB(255, 196, 70), RGB(70, 196, 220), RGB(250, 250, 246), RGB(255, 140, 180) }
local function umbrella(base: Vector3, folder: Instance, rr: Random)
	local um = Instance.new("Model")
	um.Name = "BeachUmbrella"
	L.part({ Name = "UmbrellaPole", Size = V3(0.4, 9, 0.4), CFrame = CFrame.new(base + V3(0, 4.3, 0)), Material = MAT.Metal, Color = L.C.LineWhite, CastShadow = false, Parent = um })
	L.deco({ Name = "Umbrella", Shape = Enum.PartType.Cylinder, Size = V3(0.6, 11, 11), CFrame = CFrame.new(base + V3(0, 8.4, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Material = MAT.Fabric, Color = UMB[rr:NextInteger(1, #UMB)], Parent = um, CastShadow = false })
	um.WorldPivot = CFrame.new(base)
	um:SetAttribute("MX", true)
	um.Parent = folder
end
-- ON THE GROUND (the contract's rule: no prop more than 0.3 over the ground under it, none more than 0.6 into it): a set
-- of parts' lowest point (each part by its own turned box); a tree by its trunk's parts only (its foliage hangs lower
-- than its foot on a slope), read at the tree's own spot
local TREE_SINK = 0.4 -- (a palm's trunk's lowest point under the ground at its spot)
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
-- PARTS AND LIGHTS WITHIN 1,024 (flat) of points: Coral Key's part of the workspace binned in cells of 64 once
----------------------------------------------------------------------------------------------------------------------------
local function densityAt(points: { { any } }): { any }
	local CELL = 64
	local bins = {}
	local k = 0
	local function addAt(pos: Vector3, light: boolean)
		if pos.X < 2500 or pos.X > 12500 or pos.Z < 2500 or pos.Z > 9500 then return end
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
	local res = {}
	for _, pt in points do
		local x, z = pt[2].X, pt[2].Z
		local np, nl = 0, 0
		for _, e in bins do
			local cx, cz = (e[3] + 0.5) * CELL, (e[4] + 0.5) * CELL
			if (cx - x) ^ 2 + (cz - z) ^ 2 <= 1024 * 1024 then
				np += e[1]
				nl += e[2]
			end
		end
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
	say("DRY RUN (Sea Fan, contract Z3b): nothing written")
	say("road folders to move: %s (%s instances; %s of the %s chains that go found)", n0(#P.roads), n0(rp), n0(#P.roads), n0(#Z3.gone))
	say("fill buildings inside the district: %s; kerb palms and roadside trees: %s; sidewalk pieces: %s", n0(#P.fill), n0(#P.trees), n0(#P.walks))
	say("other things standing inside (never moved: look at each): %s", n0(#P.other))
	for i, s in P.other do
		if i <= 40 then say("  %s", s) end
	end
	local missing = 0
	for _, b in Z3.buildings do
		if not proto(b[2]) then missing += 1 end
	end
	local FALL = SS:FindFirstChild("MapProps") and SS.MapProps:FindFirstChild("Fall")
	say("to lay: %s chains (Map.Roads.%s, at their heights), %s sidewalk pieces, %s paved grounds (terrain), %s bays, %s pool decks, %s buildings (%s catalogue models missing), %s palms + %s kerb palms (Palm %s), %s props, the cutting's %s wall pieces and %s lamps, %s run-out bars",
		n0(#Z3.chains), ROOTF, n0(#Z3.walks), n0(#Z3.pavings), n0(#Z3.bays / 4), n0(#Z3.pools), n0(#Z3.buildings), n0(missing), n0(#Z3.trees / 2), n0(#Z3.kerb / 5),
		if FALL and FALL:FindFirstChild("Palm") then "found" else "MISSING", n0(#Z3.props), n0(#Z3.walls), n0(#Z3.lamps), n0(#Z3.marks))
	local laid = 0
	for _, n in Z3.chains do
		if map.Roads:FindFirstChild(ROOTF) and map.Roads[ROOTF]:FindFirstChild(n) then laid += 1 end
	end
	say("new chains laid already: %s of %s", n0(laid), n0(#Z3.chains))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "clear"
----------------------------------------------------------------------------------------------------------------------------
if mode == "clear" then
	local P = plan()
	C.waypoint("Before Sea Fan clear")
	local k = 0
	for _, list in { P.roads, P.fill, P.trees, P.walks } do
		for _, inst in list do
			C.takeOut(inst, REC)
			k += 1
			breathe(k, 25)
		end
	end
	C.waypoint("Sea Fan clear")
	say("moved to ServerStorage.MXRemoved.%s: %s road folders, %s fill buildings, %s palms and trees, %s sidewalk pieces: %s in all", REC, n0(#P.roads),
		n0(#P.fill), n0(#P.trees), n0(#P.walks), n0(k))
	if #P.other > 0 then say("still standing inside (never moved): %s: run \"dry\" to see them", n0(#P.other)) end
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "terrain": the district's columns where the ground changes, from W.height (the layout's ground rule, the lagoon's
-- included), written as 20_terrain.lua writes a shaped tile (solid occupancy from the height, water up to W.SEA where the
-- ground is under W.SEA + 0.4); the ground before kept once
----------------------------------------------------------------------------------------------------------------------------
local function seamBox(): (number, number, number, number)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for i = 1, #Z3.seam, 2 do
		x0, x1 = math.min(x0, Z3.seam[i]), math.max(x1, Z3.seam[i])
		z0, z1 = math.min(z0, Z3.seam[i + 1]), math.max(z1, Z3.seam[i + 1])
	end
	return 4 * math.floor((x0 - 8) / 4), 4 * math.ceil((x1 + 8) / 4), 4 * math.floor((z0 - 8) / 4), 4 * math.ceil((z1 + 8) / 4)
end
local Y0, Y1 = -16, 40 -- (the lagoon's bed is at -6, the ridge's land under 26: everything below -16 stays solid, above 40 air)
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
	-- the slip lanes' parts: no column within 6 of one is written (their ground is the slip roads builder's)
	local slips = {}
	local sr = map.Roads:FindFirstChild("SlipRoads")
	for _, p in (if sr then sr:GetDescendants() else {}) do
		if p:IsA("BasePart") then
			local cf, s = p.CFrame, p.Size
			local hx = math.abs(cf.RightVector.X) * s.X / 2 + math.abs(cf.UpVector.X) * s.Y / 2 + math.abs(cf.LookVector.X) * s.Z / 2
			local hz = math.abs(cf.RightVector.Z) * s.X / 2 + math.abs(cf.UpVector.Z) * s.Y / 2 + math.abs(cf.LookVector.Z) * s.Z / 2
			if cf.X + hx > x0 - 8 and cf.X - hx < x1 + 8 and cf.Z + hz > z0 - 8 and cf.Z - hz < z1 + 8 then
				table.insert(slips, { cf.X - hx - 6, cf.X + hx + 6, cf.Z - hz - 6, cf.Z + hz + 6 })
			end
		end
	end
	local function nearSlip(x: number, z: number): boolean
		for _, b in slips do
			if x >= b[1] and x <= b[2] and z >= b[3] and z <= b[4] then return true end
		end
		return false
	end
	local MATS = { Pavement = MAT.Pavement, Ground = MAT.Ground, Grass = MAT.Grass, Sand = MAT.Sand, Cobblestone = MAT.Cobblestone,
		Asphalt = MAT.Asphalt, Rock = MAT.Rock }
	local cols, tiles, water, skipped = 0, 0, 0, 0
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
						local own = Z3.ground(x, z)
						if own or newGap(x, z) < 4 or Z3.goneGap(x, z) < 4 then
							if nearSlip(x, z) then
								skipped += 1
							else
								-- (the district's own ground with its fine materials: the courts' Cobblestone, the car parks' Asphalt)
								local h, m = Z3.groundFine(x, z)
								if not h then h, m = W.height(x, z) end
								for j = 1, ny do
									local yc = Y0 + 4 * j - 2
									local o = math.clamp((h - yc) / 4, 0, 1)
									local wl = math.clamp((W.SEA - (yc - 2)) / 4, 0, 1)
									mats[i][j][k] = if o > 0 then (MATS[m] or MAT.Pavement) else MAT.Air
									occs[i][j][k] = o
									liq[i][j][k] = if h < W.SEA + 0.4 and o < 1 then wl else 0
									if liq[i][j][k] > 0 then water += 1 end
								end
								cols += 1
								any = true
							end
						end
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
	say("ground written: %s columns in %s tiles (inside the district, where it changes; outside each tile's columns written back as they were); %s water voxels (the lagoon); %s columns by a slip lane left alone",
		n0(cols), n0(tiles), n0(water), n0(skipped))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "roads": 40_roads.lua one chain at a time (its own background job, waited for)
----------------------------------------------------------------------------------------------------------------------------
if mode == "roads" then
	local fails = {}
	for _, n in Z3.chains do
		C.run("40_roads.lua", "apply", n)
		local st = _G.MX_Roads
		local t0 = os.clock()
		while st and not st.finished and os.clock() - t0 < 300 do task.wait(0.2) end
		if not st or not st.finished or st.err then table.insert(fails, n .. ": " .. tostring(st and st.err or "not finished")) end
	end
	say("laid: %s chains (40_roads.lua \"apply\" each); failed: %s", n0(#Z3.chains), if #fails == 0 then "none" else table.concat(fails, "; "))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "apply"
----------------------------------------------------------------------------------------------------------------------------
if mode == "apply" then
	local P = plan()
	if #P.fill + #P.trees + #P.walks > 0 or #P.roads > 0 then
		return ("not applied: %s fill buildings, %s trees, %s sidewalk pieces, %s old road folders still stand: run \"clear\" first"):format(n0(#P.fill),
			n0(#P.trees), n0(#P.walks), n0(#P.roads))
	end
	local missingRoads = {}
	for _, n in Z3.chains do
		if not (map.Roads:FindFirstChild(ROOTF) and map.Roads[ROOTF]:FindFirstChild(n)) then table.insert(missingRoads, n) end
	end
	if #missingRoads > 0 then return "not applied: the new roads are not laid (\"roads\" first): " .. table.concat(missingRoads, " ") end
	C.waypoint("Before Sea Fan apply")
	local B = L.folder(L.folder(map, "MXBuildings"), NAME, true)
	local LAND = L.folder(L.folder(map, "MXLand"), NAME, true)
	local fails = {}
	local counts = { walk = 0, thick = 0, parapet = 0, bays = 0, pools = 0, piers = 0, square = 0, lamps = 0, benches = 0, umbrellas = 0, palms = 0, kerb = 0,
		kerbDropped = 0, walls = 0, underLights = 0, marks = 0 }
	local function try(what: string, f: () -> ())
		local ok, err = pcall(f)
		if not ok then table.insert(fails, what .. ": " .. tostring(err)) end
	end
	local rng = Random.new(72073)
	local PAVE = { Name = "Sidewalk", Material = MAT.Cobblestone, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk, CastShadow = false,
		CanTouch = false, Anchored = true, Tags = { "PerfNoRoadShadow" } }
	local CONC = { Material = MAT.Concrete, MaterialVariant = L.MV.Concrete, Color = RGB(236, 232, 222), CastShadow = false, CanTouch = false, Anchored = true }

	-- SIDEWALKS: each block's ring, piece by piece, at its street's heights (0.8 over it), as thick as the layout says (2, or
	-- down to 0.3 into the ground at its inner edge); a bridge's walk (b) gets a parapet on its inner edge (over the water,
	-- over the cutting), 3.5 high, its top 3.2 over the walk all along
	try("sidewalks", function()
		local f = L.folder(LAND, "Sidewalks")
		local par = L.folder(LAND, "Parapets")
		for i, w in Z3.walks do
			local q = pts2(w, 1, 8)
			local h0, h1, th = w[9], w[10], w[11]
			counts.walk += walkPiece3(q, h0, h1, th, PAVE, f)
			if th > 2.01 then counts.thick += 1 end
			if w.b then
				local l1, l0 = q[3], q[4]
				local d = flat(l1 - l0)
				if d.Magnitude > 0.2 then
					local nrm = V3(-d.Unit.Z, 0, d.Unit.X)
					local inward = flat((q[1] + q[2]) / 2 - (l0 + l1) / 2)
					if nrm:Dot(inward) < 0 then nrm = -nrm end
					local a, b = l0 + nrm * 0.6, l1 + nrm * 0.6
					L.beam(V3(a.X, h0 + 3.2, a.Z), V3(b.X, h1 + 3.2, b.Z), 1.2, 3.5, Vector3.yAxis, { Name = "Parapet", Material = MAT.Concrete,
						MaterialVariant = L.MV.Concrete, Color = RGB(240, 236, 226), CastShadow = false, CanTouch = false, Parent = par }, 0)
					counts.parapet += 1
				end
			end
			breathe(i, 40)
		end
	end)

	-- THE CUTTING (Lagoon Way under Pearl Lane, no junction): its retaining walls (solid stone, the face on the sidewalk's
	-- inner edge, 3.2 over the land: a parapet; under the bridge up to its underside) and the underpass's four lamps on them
	local WALLSTONE = { Name = "CuttingWall", Material = MAT.Limestone, Color = RGB(222, 210, 188), CastShadow = true, CanTouch = false, Anchored = true }
	try("cutting", function()
		local f = L.folder(LAND, "Walls")
		for i, wl in Z3.walls do
			L.beam(V3(wl[1], wl[2], wl[3]), V3(wl[4], wl[5], wl[6]), wl[7], wl[8], Vector3.yAxis, C.with(WALLSTONE, { Parent = f }), 0)
			counts.walls += 1
			breathe(i, 40)
		end
		local lf = L.folder(LAND, "UnderpassLamps")
		for _, lp in Z3.lamps do
			local pos, face = V3(lp[1], lp[2], lp[3]), V3(lp[4], 0, lp[5])
			local fix = L.part({ Name = "UnderpassLamp", Size = V3(3, 0.8, 0.6), CFrame = CFrame.lookAt(pos, pos + face), Material = MAT.SmoothPlastic,
				Color = RGB(255, 244, 214), CastShadow = false, CanTouch = false, CanCollide = false, Parent = lf })
			local light = Instance.new("SurfaceLight")
			light.Face = Enum.NormalId.Front
			light.Range = 26
			light.Brightness = 2.2
			light.Angle = 120
			light.Color = Color3.fromRGB(255, 236, 200)
			light.Parent = fix
			counts.underLights += 1
		end
	end)

	-- THE JUMP's run-out: white bars across Marlin Way's deck past its crest (on the deck where a ray finds it)
	try("jump marks", function()
		local roads = RaycastParams.new()
		roads.FilterType = Enum.RaycastFilterType.Include
		roads.FilterDescendantsInstances = { map.Roads }
		for _, mk in Z3.marks do
			local a, b = V3(mk[1], mk[2], mk[3]), V3(mk[4], mk[5], mk[6])
			local ha = workspace:Raycast(a + V3(0, 3, 0), V3(0, -6, 0), roads)
			local hb = workspace:Raycast(b + V3(0, 3, 0), V3(0, -6, 0), roads)
			if ha and hb then
				L.paintLine(ha.Position, hb.Position, 1.2, L.C.LineWhite, { up = ((ha.Normal + hb.Normal) / 2).Unit })
				counts.marks += 1
			end
		end
	end)

	-- THE COURTS AND CAR PARKS are the paved ground ("terrain" wrote them); the car parks' bays painted on it where a ray
	-- finds the terrain
	try("pavings", function()
		local f = L.folder(LAND, "Pavings")
		local tp = RaycastParams.new()
		tp.FilterType = Enum.RaycastFilterType.Include
		tp.FilterDescendantsInstances = { workspace.Terrain }
		tp.IgnoreWater = true
		for i = 1, #Z3.bays, 4 do
			local ha = workspace:Raycast(V3(Z3.bays[i], 80, Z3.bays[i + 1]), V3(0, -120, 0), tp)
			local hb = workspace:Raycast(V3(Z3.bays[i + 2], 80, Z3.bays[i + 3]), V3(0, -120, 0), tp)
			if ha and hb then
				L.paintLine(ha.Position + V3(0, 0.02, 0), hb.Position + V3(0, 0.02, 0), 0.5, L.C.LineWhite, { up = ((ha.Normal + hb.Normal) / 2).Unit })
				counts.bays += 1
			end
			breathe(i, 200)
		end
		-- the pool decks (pale stone, 0.8 over their hotel's pad) and their pools (0.05 proud of the deck: no face in one plane)
		for i, pl in Z3.pools do
			local c, fr = V3(pl[1], 0, pl[2]), V3(pl[3], 0, pl[4])
			local top = pl[9] + 0.8
			local cf = CFrame.lookAt(V3(c.X, top - 0.9, c.Z), V3(c.X, top - 0.9, c.Z) + fr)
			L.part({ Name = "PoolDeck", Size = V3(pl[5], 1.8, pl[6]), CFrame = cf, Material = MAT.Limestone, Color = RGB(236, 228, 210), CastShadow = false, CanTouch = false, Parent = f })
			L.part({ Name = "Pool", Size = V3(pl[7], 0.3, pl[8]), CFrame = cf * CFrame.new(0, 0.9 - 0.15 + 0.05, 0), Material = MAT.SmoothPlastic, Color = RGB(64, 176, 222),
				Reflectance = 0.25, Transparency = 0.15, CastShadow = false, CanTouch = false, Parent = f })
			counts.pools += 1
			breathe(i, 10)
		end
	end)

	-- THE SQUARE: the plaza (one disc), the SEA FAN fountain (a ring of 16 stones, the water, the fan of coral ribs on a
	-- pedestal), the paths, the bandshell (a stage and a shell of nine leaning petals)
	try("square", function()
		local f = L.folder(LAND, "Square")
		local S = Z3.square
		local c = V3(S.x, 0, S.z)
		local top = S.y + 0.8 -- (THE RAISED SQUARE: its plaza at the crescent's crest)
		local stone = { Material = MAT.Limestone, Color = RGB(232, 222, 200), CastShadow = false, CanTouch = false }
		-- the plaza
		L.part({ Name = "Plaza", Shape = Enum.PartType.Cylinder, Size = V3(1.8, S.plaza * 2, S.plaza * 2), CFrame = CFrame.new(c.X, top - 0.9, c.Z) * CFrame.Angles(0, 0, math.pi / 2),
			Material = MAT.Limestone, Color = RGB(236, 226, 204), CastShadow = false, CanTouch = false, Parent = f })
		counts.square += 1
		-- the paths: ramps from the plaza's rim down to the sidewalks (boxes, 0.8 over the ground at each end, 2.4 thick so
		-- the climbing box stays in the ground along it); the east one from avenue 3 is the car's way up
		for _, p in S.paths do
			local a, b = V3(p[1], p[6] + 0.8, p[2]), V3(p[3], p[7] + 0.8, p[4])
			L.beam(a, b, p[5], 2.4, Vector3.yAxis, { Name = "Path", Material = MAT.Limestone, Color = RGB(226, 214, 190), CastShadow = false, CanTouch = false, Parent = f }, 0)
			counts.square += 1
		end
		-- the fountain's ring: 16 stones, 1.6 high over the plaza, between radius R - 1.5 and R
		local R = S.fountain
		for k = 0, 15 do
			local a0, a1 = 2 * math.pi * k / 16, 2 * math.pi * (k + 1) / 16
			local p0 = c + V3(math.cos(a0), 0, math.sin(a0)) * (R - 0.75)
			local p1 = c + V3(math.cos(a1), 0, math.sin(a1)) * (R - 0.75)
			local len = (p1 - p0).Magnitude + 0.6
			local mid = (p0 + p1) / 2
			L.part(C.with(stone, { Name = "FountainRim", Size = V3(1.5, 1.6, len), CFrame = CFrame.lookAt(V3(mid.X, top + 0.8, mid.Z), V3(p1.X, top + 0.8, p1.Z)), Parent = f }))
			counts.square += 1
		end
		L.part({ Name = "FountainWater", Shape = Enum.PartType.Cylinder, Size = V3(1.1, (R - 1.5) * 2, (R - 1.5) * 2), CFrame = CFrame.new(c.X, top + 0.55, c.Z) * CFrame.Angles(0, 0, math.pi / 2),
			Material = MAT.SmoothPlastic, Color = RGB(70, 178, 220), Reflectance = 0.3, Transparency = 0.2, CastShadow = false, CanTouch = false, Parent = f })
		-- THE SEA FAN: a pedestal and nine coral ribs fanned 140 degrees in the plane facing the Strip (east), the middle ones
		-- the longest (38), two bands across them (the coral's lattice), coral pink with a teal base
		local CORAL = RGB(250, 112, 104)
		local ped = L.part({ Name = "SeaFanBase", Shape = Enum.PartType.Cylinder, Size = V3(5, 7, 7), CFrame = CFrame.new(c.X, top + 2.5, c.Z) * CFrame.Angles(0, 0, math.pi / 2),
			Material = MAT.Limestone, Color = ACCENT, CastShadow = false, CanTouch = false, Parent = f })
		local hub = V3(c.X, top + 5, c.Z)
		local across = Vector3.zAxis -- (the fan's plane: north-south, facing east)
		for k = 0, 8 do
			local ang = math.rad(-70 + 140 * k / 8)
			local len = 26 + 12 * math.cos(math.rad(-70 + 140 * k / 8) * 1.1)
			local dir = (Vector3.yAxis * math.cos(ang) + across * math.sin(ang)).Unit
			local tip = hub + dir * len
			local mid = (hub + tip) / 2
			L.part({ Name = "SeaFanRib", Size = V3(1.2, 1.2, len), CFrame = CFrame.lookAt(mid, tip), Material = MAT.SmoothPlastic, Color = CORAL, CastShadow = true, CanTouch = false, Parent = f })
			counts.square += 1
		end
		for _, rr in { 16, 27 } do
			for k = 0, 3 do
				local a0, a1 = math.rad(-70 + 35 * k), math.rad(-70 + 35 * (k + 1))
				local p0 = hub + (Vector3.yAxis * math.cos(a0) + across * math.sin(a0)) * rr
				local p1 = hub + (Vector3.yAxis * math.cos(a1) + across * math.sin(a1)) * rr
				L.part({ Name = "SeaFanBand", Size = V3(0.8, 0.8, (p1 - p0).Magnitude), CFrame = CFrame.lookAt((p0 + p1) / 2, p1), Material = MAT.SmoothPlastic, Color = CORAL:Lerp(Color3.new(1, 1, 1), 0.15),
					CastShadow = false, CanTouch = false, Parent = f })
				counts.square += 1
			end
		end
		ped.Name = "SeaFanBase"
		-- the bandshell: a stage 4 high, its front to the plaza, a step; nine petals round its back half leaning in
		local bs = S.bandshell
		local bc, bf = V3(bs.x, 0, bs.z), V3(bs.fx, 0, bs.fz).Unit
		local right = bf:Cross(Vector3.yAxis)
		local cf = CFrame.lookAt(V3(bc.X, top + 2, bc.Z), V3(bc.X, top + 2, bc.Z) + bf)
		L.part(C.with(stone, { Name = "Stage", Size = V3(bs.w, 4, bs.d), CFrame = cf, Parent = f }))
		L.part(C.with(stone, { Name = "StageStep", Size = V3(bs.w * 0.6, 2, 6), CFrame = cf * CFrame.new(0, -1, -(bs.d / 2 + 3)), Parent = f }))
		local back = bc - bf * (bs.d / 2 - 6)
		for k = 0, 8 do
			local ang = math.rad(-80 + 160 * k / 8)
			local out = (-bf * math.cos(ang) + right * math.sin(ang)).Unit -- (from the shell's middle out to its rim)
			local foot = back + out * 16 + V3(0, top + 4, 0)
			local lean = (Vector3.yAxis * math.cos(math.rad(28)) - out * math.sin(math.rad(28))).Unit
			local tip = foot + lean * 30
			local mid = (foot + tip) / 2
			L.part({ Name = "ShellPetal", Size = V3(9.5, 0.8, 30), CFrame = CFrame.lookAt(mid, tip, out), Material = MAT.SmoothPlastic, Color = RGB(250, 246, 236),
				CastShadow = true, CanTouch = false, Parent = f })
			counts.square += 1
		end
		counts.square += 2
	end)

	-- THE BRIDGES' PIERS: under each bridge's deck, a row of three columns in the water near each bank, from the bed to the
	-- deck's own underside there (a humped bridge's)
	try("piers", function()
		local f = L.folder(LAND, "Piers")
		for _, br in Z3.bridges do
			local a, b = V3(br.ax, 0, br.az), V3(br.bx, 0, br.bz)
			local d = (b - a)
			local u = d.Unit
			local right = u:Cross(Vector3.yAxis)
			for k = 1, #br.piers, 3 do
				local p, ny = V3(br.piers[k], 0, br.piers[k + 1]), br.piers[k + 2]
				for _, o in { -br.width / 2 + 4, 0, br.width / 2 - 4 } do
					local q = p + right * o
					local bottom, topY = Z3.lagoon.bed - 2, ny + W.TOP - 2 - 0.02
					L.part({ Name = "BridgePier", Size = V3(4, topY - bottom, 4), CFrame = CFrame.lookAt(V3(q.X, (bottom + topY) / 2, q.Z), V3(q.X, (bottom + topY) / 2, q.Z) + u),
						Material = MAT.Concrete, MaterialVariant = L.MV.Concrete, Color = RGB(214, 210, 200), CastShadow = false, CanTouch = false, Parent = f })
					counts.piers += 1
				end
			end
		end
	end)

	-- BUILDINGS: each on its lot, its front to its street, its base AT ITS PAD (its door's street level - 0.2: the layout's,
	-- level), a foundation (kit.foundation, flush with its walls) down to 1 under the lowest ground under it and 3 round it
	-- (the layout's W.height, never a ray), no light
	local kit = C.city2("55_buildings.lua", "kit")
	local stood, notBuilt, lightsOut, founded = 0, {}, 0, 0
	try("buildings", function()
		for i, b in Z3.buildings do
			local id, model, scale, cx, cz, fx, fz, w, d = b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9]
			local pr = proto(model)
			if not pr then
				table.insert(notBuilt, id .. " (" .. model .. " missing)")
				continue
			end
			local f = V3(fx, 0, fz).Unit
			local r = { cx = cx, cz = cz, ux = -f.Z, uz = f.X, hw = w / 2, hd = d / 2 }
			local hi = b[14]
			local lo = hi
			for ii = -4, 4 do
				for jj = -4, 4 do
					local a, bb = (r.hw + 3) * ii / 4, (r.hd + 3) * jj / 4
					local x, z = r.cx + a * r.ux - bb * r.uz, r.cz + a * r.uz + bb * r.ux
					local y = W.height(x, z)
					lo = math.min(lo, y)
				end
			end
			if hi - lo > 0.05 then founded += 1 end
			local rr = Random.new(i * 7919 + 73)
			local m = L.realBuilding(pr, V3(cx, hi - kit.SINK, cz), f, scale, B, rr, 0.1)
			for _, x in m:GetDescendants() do
				if x:IsA("Light") then
					x:Destroy()
					lightsOut += 1
				end
			end
			m.Name = id
			kit.foundation(m, r, lo, hi)
			dress(m, rr)
			m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(r.cx, r.cz, r.ux, r.uz, r.hw, r.hd))
			m:SetAttribute("Height", b[10])
			m:SetAttribute("Style", "SeaFan")
			m:SetAttribute("Block", b[11])
			m:SetAttribute("Group", b[12])
			-- (its catalogue model, kind and scale, for "check": no Pack design under x0.62, no Prefab under x0.9)
			m:SetAttribute("Model", model)
			m:SetAttribute("Kind", if pr.Parent then pr.Parent.Name else tostring(b[13]))
			m:SetAttribute("Scale", scale)
			m:SetAttribute("MX", true)
			m:SetAttribute("Z3b", id)
			m:SetAttribute("Pad", hi) -- (its base: its door's street level - 0.2; "check" finds the sidewalk in front of its door 1.0 over it)
			stood += 1
			breathe(i, 4)
		end
	end)

	-- the ground under a point: the first of this builder's land parts (a sidewalk, the plaza, a path) a ray finds, else the
	-- layout's own ground (the terrain was written by "terrain" long before); the walls, piers, parapets and lamps are not
	-- ground
	local down = RaycastParams.new()
	down.FilterType = Enum.RaycastFilterType.Include
	local groundParts: { Instance } = {}
	for _, c in LAND:GetChildren() do
		if not ({ Walls = true, Piers = true, Parapets = true, UnderpassLamps = true, Palms = true, KerbPalms = true, Props = true } :: any)[c.Name] then
			table.insert(groundParts, c)
		end
	end
	down.FilterDescendantsInstances = groundParts
	local function groundAt(x: number, z: number): number
		local hit = workspace:Raycast(V3(x, 80, z), V3(0, -120, 0), down)
		if hit then return hit.Position.Y end
		return (W.height(x, z))
	end
	local FALL = SS.MapProps:FindFirstChild("Fall")
	local PALM = FALL and FALL:FindFirstChild("Palm")
	local GREENS = { RGB(58, 132, 62), RGB(72, 150, 70), RGB(48, 118, 66), RGB(86, 158, 78) }
	local function palm(x: number, z: number, parent: Instance, sc: number, yaw: number, gy: number?): Model?
		if not PALM then return nil end
		local g = gy or groundAt(x, z) -- (a kerb palm's ground is its sidewalk's top, given by the layout)
		local m = L.place(PALM, V3(x, g - (L.EMBED.Palm or 0.8) * sc, z), yaw, sc, parent)
		-- (settled: its trunk's lowest point TREE_SINK under the ground at its spot, whatever its scale)
		local low = lowestOf(footParts(m))
		if low then m:PivotTo(m:GetPivot() + V3(0, (g - TREE_SINK) - low.Y, 0)) end
		local base = GREENS[rng:NextInteger(1, #GREENS)]
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
				if d.Name == "Foliage" then
					local j = rng:NextNumber(-0.08, 0.08)
					d.Color = Color3.new(math.clamp(base.R + j, 0, 1), math.clamp(base.G + j * 0.8, 0, 1), math.clamp(base.B + j * 0.5, 0, 1))
				end
			end
		end
		m:SetAttribute("MX", true)
		return m
	end

	-- PALMS: the lawns', the square's, the lagoon's banks', the lido's, the verges'
	try("palms", function()
		local f = L.folder(LAND, "Palms")
		for i = 1, #Z3.trees, 2 do
			if palm(Z3.trees[i], Z3.trees[i + 1], f, rng:NextNumber(0.95, 1.3), rng:NextNumber(0, math.pi * 2)) then counts.palms += 1 end
			breathe(i, 40)
		end
	end)

	-- KERB PALMS: on the sidewalks; one whose solid parts reach over its street's lanes at a car's height is turned, then
	-- dropped (57_fill.lua's test: rays across the lanes toward it at 1.5 .. 7.5 over the road, 24 either way of it)
	try("kerb palms", function()
		local f = L.folder(LAND, "KerbPalms")
		for i = 1, #Z3.kerb, 5 do
			local x, z, ax, az, gy = Z3.kerb[i], Z3.kerb[i + 1], Z3.kerb[i + 2], Z3.kerb[i + 3], Z3.kerb[i + 4]
			local sc = rng:NextNumber(0.95, 1.35)
			local m = palm(x, z, f, sc, rng:NextNumber(0, math.pi * 2), gy)
			if m then
				local probe = RaycastParams.new()
				probe.FilterType = Enum.RaycastFilterType.Include
				probe.FilterDescendantsInstances = { m }
				local road = gy - 0.4 -- (its street's deck top beside it: the sidewalk is 0.4 over it, level across)
				local foot = m:GetPivot()
				local function reaches(): boolean
					local inX, inZ = x + ax * 22.5, z + az * 22.5
					local back = V3(-ax, 0, -az) * 16
					for a = -24, 24, 2 do
						for _, h in { 1.5, 3, 4.5, 6, 7.5 } do
							if workspace:Raycast(V3(inX - az * a, road + h, inZ + ax * a), back, probe) then return true end
						end
					end
					return false
				end
				local reach = reaches()
				for _, turn in { 0, math.pi / 2, math.pi / 4, 3 * math.pi / 4 } do
					if not reach then break end
					m:PivotTo(CFrame.new(foot.Position) * CFrame.Angles(0, turn, 0))
					reach = reaches()
				end
				if reach then
					m:Destroy()
					counts.kerbDropped += 1
				else
					m:SetAttribute("Kerb", true)
					counts.kerb += 1
				end
			end
			breathe(i, 20)
		end
	end)

	-- PROPS: the square's and the lagoon's lamps and benches, the lido's umbrellas (each a unit breakables.lua knows)
	try("props", function()
		local f = L.folder(LAND, "Props")
		for i, pp in Z3.props do
			local kind, x, z, fx, fz = pp[1], pp[2], pp[3], pp[4], pp[5]
			local g = pp[6] or groundAt(x, z) -- (on the plaza: its top, given by the layout)
			local face = V3(fx, 0, fz)
			if face.Magnitude < 0.01 then face = Vector3.xAxis end
			face = face.Unit
			if kind == "lamp" then
				local m = C.lamp(f, V3(x, g, z), face, { height = 16, arm = 3, name = "StreetLamp", brightness = 3, sink = 0.4 })
				m:SetAttribute("MX", true)
				counts.lamps += 1
			elseif kind == "bench" then
				-- (the sitter looks the way it faces: the bench's back, at its local +Z, behind them)
				bench(CFrame.lookAt(V3(x, g, z), V3(x, g, z) + face), f)
				counts.benches += 1
			elseif kind == "umbrella" then
				umbrella(V3(x, g - 0.3, z), f, rng)
				counts.umbrellas += 1
			end
			breathe(i, 20)
		end
	end)
	C.waypoint("Sea Fan apply")
	say("Sea Fan: sidewalks %s parts (%s pieces thicker than 2: their own retaining walls; %s parapets), the cutting's walls %s and its lamps %s, the jump's bars %s of %s, bays painted %s of %s, %s pool decks, %s piers, the square %s parts, buildings %s stood (%s on a foundation; %s lights taken out)",
		n0(counts.walk), n0(counts.thick), n0(counts.parapet), n0(counts.walls), n0(counts.underLights), n0(counts.marks), n0(#Z3.marks), n0(counts.bays),
		n0(#Z3.bays / 4), n0(counts.pools), n0(counts.piers), n0(counts.square), n0(stood), n0(founded), n0(lightsOut))
	say("palms %s, kerb palms %s (dropped as reaching over a street's lanes: %s), lamps %s, benches %s, umbrellas %s", n0(counts.palms), n0(counts.kerb),
		n0(counts.kerbDropped), n0(counts.lamps), n0(counts.benches), n0(counts.umbrellas))
	for _, s in notBuilt do say("  NOT BUILT %s", s) end
	for _, s in fails do say("FAILED %s", s) end
	say("next: add { \"MXBuildings\", \"%s\" } to 80_ridewalls.lua's MORE list, run it; then build/map/breakables.lua (palms, lamps, benches, umbrellas)", NAME)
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
	local root = map.Roads:FindFirstChild(ROOTF)
	local laid, parts = 0, 0
	for _, n in Z3.chains do
		local f = root and root:FindFirstChild(n)
		if f then
			laid += 1
			parts += #f:GetChildren()
		else
			flag("chain %s not laid", n)
		end
	end
	say("new chains laid: %s of %s (%s instances)", n0(laid), n0(#Z3.chains), n0(parts))
	for _, n in Z3.gone do
		if root and root:FindFirstChild(n) then flag("a chain that goes still stands: %s", n) end
	end
	-- nothing of this builder on a new deck (a piece's middle inside a deck's quad by 0.5)
	local quads = newQuads()
	local onDeck = 0
	for _, r in { map.MXBuildings:FindFirstChild(NAME), map.MXLand:FindFirstChild(NAME) } do
		for i, d in (if r then r:GetDescendants() else {}) do
			if d:IsA("BasePart") and d.Name ~= "BridgePier" then
				local p = flat(d.Position)
				for _, q in quads do
					-- (in its plan and at its height: the lane's walks over the cutting, the axis's under the bridge, the
					-- cutting's walls under it stand in a deck's plan at another level)
					if inQuad(q, p, 0.5) and math.abs(d.Position.Y - quadTop(q, p)) < 3 then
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
	-- voxels round the deck's top (the writers' rule: a voxel's occupancy is (ground - its middle) / 4), none within 0.3 of
	-- the top (the bed stands 1.8 under it)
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

	-- THE UNDERPASS: Pearl Lane's bridge over Lagoon Way, no junction: the clear height from the axis's deck and from its
	-- sidewalks up to the bridge's underside (18 at least), the cutting's walls standing (solid), its four lamps lit
	local cut = Z3.cut
	local roadsOnly = RaycastParams.new()
	roadsOnly.FilterType = Enum.RaycastFilterType.Include
	roadsOnly.FilterDescendantsInstances = { map.Roads, map.MXLand:FindFirstChild(NAME) or map.Roads }
	local xc = Z3.F.X - cut.rl
	local clearMin = math.huge
	for _, dz in { -24, -12, 0, 12, 24 } do
		local floorY = cut.axisY + W.TOP + (if math.abs(dz) > 18 then 0.4 else 0)
		local hit = workspace:Raycast(V3(xc, floorY + 0.5, Z3.F.Z + dz), V3(0, 40, 0), roadsOnly)
		local clear = if hit then hit.Position.Y - floorY else math.huge
		clearMin = math.min(clearMin, clear)
		if clear < 18 then flag("the underpass is %.2f clear at %s off its middle line (18 at least)", clear, n0(dz)) end
	end
	local land = map.MXLand:FindFirstChild(NAME)
	local wf = land and land:FindFirstChild("Walls")
	local wallsN, wallsSoft = 0, 0
	for _, p in (if wf then wf:GetChildren() else {}) do
		if p:IsA("BasePart") then
			wallsN += 1
			if not p.CanCollide then wallsSoft += 1 end
		end
	end
	if wallsN ~= #Z3.walls then flag("the cutting's walls: %s of %s stand", n0(wallsN), n0(#Z3.walls)) end
	if wallsSoft > 0 then flag("%s of the cutting's walls are not solid", n0(wallsSoft)) end
	local lf = land and land:FindFirstChild("UnderpassLamps")
	local lit = 0
	for _, d in (if lf then lf:GetDescendants() else {}) do
		if d:IsA("Light") and d.Enabled then lit += 1 end
	end
	if lit ~= #Z3.lamps then flag("the underpass's lamps: %s of %s lit", n0(lit), n0(#Z3.lamps)) end
	say("the underpass: %.2f clear at the least (18 at least), the cutting's walls %s of %s (%s not solid), its lamps %s of %s lit",
		if clearMin < math.huge then clearMin else -1, n0(wallsN), n0(#Z3.walls), n0(wallsSoft), n0(lit), n0(#Z3.lamps))
	-- THE LAGOON's water: present in its middle; under each bridge no higher than 1.2 under the deck (y -2.8); never in a
	-- column within 4 of a deck but under a bridge
	local G = Z3.lagoon
	local wetCols, nearDeck, high, middle = 0, 0, 0, 0
	local x0, x1, z0, z1 = seamBox()
	for tx = x0, x1 - 1, 256 do
		for tz = z0, z1 - 1, 256 do
			local ax1, az1 = math.min(tx + 256, x1), math.min(tz + 256, z1)
			local region = Region3.new(V3(tx, -8, tz), V3(ax1, 4, az1))
			local v = T:ReadVoxelChannels(region, 4, { "LiquidOccupancy" })
			local liq = v.LiquidOccupancy
			for i = 1, (ax1 - tx) / 4 do
				for k = 1, (az1 - tz) / 4 do
					local x, z = tx + 4 * i - 2, tz + 4 * k - 2
					local top = -math.huge
					for j = 1, 3 do
						if liq[i][j][k] > 0.001 then top = -8 + 4 * (j - 1) + 4 * liq[i][j][k] end
					end
					if top > -math.huge then
						wetCols += 1
						if Z3.lagoonDist(x, z) < G.floor then middle += 1 end
						local gap = W.roadGap(x, z)
						local bridge = false
						for _, br in Z3.bridges do
							local a, b = V3(br.ax, 0, br.az), V3(br.bx, 0, br.bz)
							local d = b - a
							local u = math.clamp((V3(x, 0, z) - a):Dot(d) / d:Dot(d), 0, 1)
							if (a + d * u - V3(x, 0, z)).Magnitude < br.width / 2 + 16 then bridge = true end
						end
						if bridge then
							-- (under the bridge's own deck: its top where a ray finds it, its underside 2 under)
							local hit = workspace:Raycast(V3(x, 60, z), V3(0, -70, 0), roadsOnly)
							local under = if hit and hit.Instance:IsDescendantOf(map.Roads) then hit.Position.Y - 2 else W.TOP - 2
							if top > under - 1.2 then
								high += 1
								if high <= 5 then flag("water at %.2f under a bridge at (%s, %s) (its underside %.2f)", top, n0(x), n0(z), under) end
							end
						elseif gap < 4 then
							nearDeck += 1
							if nearDeck <= 5 then flag("water %.1f from a deck at (%s, %s)", gap, n0(x), n0(z)) end
						end
					end
				end
			end
			task.wait()
		end
	end
	say("the lagoon: %s columns hold water (%s in its middle), %s too high under a bridge, %s within 4 of another deck", n0(wetCols), n0(middle), n0(high), n0(nearDeck))
	if middle == 0 then flag("no water in the lagoon's middle: run \"terrain\"") end
	-- every prop crashable (after breakables.lua): a part tagged Breakable, or a part of a Model it knows
	local KNOWN = { Palm = true, Bench = true, StreetLamp = true, BeachUmbrella = true }
	local units, notCrash = 0, 0
	local land = map.MXLand:FindFirstChild(NAME)
	for _, fname in { "Palms", "KerbPalms", "Props" } do
		local f = land and land:FindFirstChild(fname)
		for _, m in (if f then f:GetChildren() else {}) do
			units += 1
			if not (KNOWN[m.Name] and CS:HasTag(m, "Breakable")) then
				notCrash += 1
				if notCrash <= 5 then flag("%s is not tagged Breakable (run build/map/breakables.lua)", m:GetFullName()) end
			end
		end
	end
	say("props: %s units, %s not crashable", n0(units), n0(notCrash))
	-- EVERY PROP AND BUILDING ON THE GROUND THE BUILD WROTE (the contract's rule: nothing more than 0.3 over the ground under
	-- it, nothing more than 0.6 into it): a palm by its trunk's lowest point against the ground at its own spot; a lamp, a
	-- bench, an umbrella by its lowest point against the ground under that point; a building by its lowest point against
	-- the ground at nine points of its footprint (none 0.3+ over: no gap under a side; none 3+ under: a yard not level).
	-- The ground: what a ray from above finds of the terrain and this builder's sidewalks, pavings and square.
	local gp = RaycastParams.new()
	gp.FilterType = Enum.RaycastFilterType.Include
	local inc: { Instance } = { workspace.Terrain }
	for _, c in (if land then land:GetChildren() else {}) do
		if not ({ Palms = true, KerbPalms = true, Props = true, Piers = true, Parapets = true, Walls = true, UnderpassLamps = true } :: any)[c.Name] then table.insert(inc, c) end
	end
	gp.FilterDescendantsInstances = inc
	gp.IgnoreWater = true
	local function groundY(x: number, z: number): number?
		local hit = workspace:Raycast(V3(x, 80, z), V3(0, -120, 0), gp)
		return if hit then hit.Position.Y else nil
	end
	local judged, floating, sunk, worstOver, worstInto = 0, 0, 0, -math.huge, -math.huge
	local function judge(what: string, low: Vector3, gx: number, gz: number)
		local g = groundY(gx, gz)
		if not g then return end
		judged += 1
		local o, i = low.Y - g, g - low.Y
		worstOver, worstInto = math.max(worstOver, o), math.max(worstInto, i)
		if o > 0.3 then
			floating += 1
			if floating <= 8 then flag("floating: %s %.2f over the ground at (%s, %s)", what, o, n0(gx), n0(gz)) end
		elseif i > 0.6 then
			sunk += 1
			if sunk <= 8 then flag("sunk: %s %.2f into the ground at (%s, %s)", what, i, n0(gx), n0(gz)) end
		end
	end
	for _, fname in { "Palms", "KerbPalms", "Props" } do
		local f = land and land:FindFirstChild(fname)
		for i, m in (if f then f:GetChildren() else {}) do
			local low = lowestOf(footParts(m))
			if low then
				if m.Name == "Palm" and m:IsA("Model") then
					local pv = m:GetPivot().Position
					judge(m:GetFullName(), low, pv.X, pv.Z)
				else
					judge(m:GetFullName(), low, low.X, low.Z)
				end
			end
			breathe(i, 200)
		end
	end
	-- a building: its base (its own parts' lowest point, its Foundation apart) against the ground at nine points of its
	-- footprint (floating: the ground 0.3+ under its base where no foundation reaches down to it; sunk: the ground 3+ over its
	-- base); ITS DOOR AT ITS STREET's LEVEL: the sidewalk 3 in front of its front's middle 1.0 over its pad (within 0.6)
	local walkRays = RaycastParams.new()
	walkRays.FilterType = Enum.RaycastFilterType.Include
	walkRays.FilterDescendantsInstances = { (land and land:FindFirstChild("Sidewalks")) or map.Roads }
	local bFloat, bDeep, doorsOff, doorsNone, doorWorst = 0, 0, 0, 0, 0
	for i, m in (if map.MXBuildings:FindFirstChild(NAME) then map.MXBuildings[NAME]:GetChildren() else {}) do
		local f = string.split(tostring(m:GetAttribute("C2Rect") or ""), ",")
		local cx, cz, ux, uz, hw, hd = tonumber(f[1]), tonumber(f[2]), tonumber(f[3]), tonumber(f[4]), tonumber(f[5]), tonumber(f[6])
		local own, fnd = {}, {}
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then table.insert(if d.Name == "Foundation" then fnd else own, d) end
		end
		local low = lowestOf(own)
		local fl = lowestOf(fnd)
		if low and cx and cz and ux and uz and hw and hd then
			local gap, deep = -math.huge, -math.huge
			for _, a in { -1, 0, 1 } do
				for _, b in { -1, 0, 1 } do
					local x, z = cx + ux * a * hw - uz * b * hd, cz + uz * a * hw + ux * b * hd
					local g = groundY(x, z)
					if g then
						if not (fl and fl.Y <= g + 0.3) then gap = math.max(gap, low.Y - g) end
						deep = math.max(deep, g - low.Y)
					end
				end
			end
			if gap > 0.3 then
				bFloat += 1
				if bFloat <= 5 then flag("floating: building %s, its base %.2f over the ground under its footprint (no foundation down to it)", m.Name, gap) end
			end
			if deep > 3 then
				bDeep += 1
				if bDeep <= 5 then flag("sunk: building %s, its base %.2f under the ground under its footprint", m.Name, deep) end
			end
			local pad = tonumber(m:GetAttribute("Pad"))
			-- (the first sidewalk straight out from its front's middle, 3 .. 21 out: on a bowed street a building stands
			-- back from the bulge of the curve)
			local hit = nil
			for out_ = 3, 21, 3 do
				local dx, dz = cx + uz * (hd + out_), cz - ux * (hd + out_)
				hit = workspace:Raycast(V3(dx, 80, dz), V3(0, -120, 0), walkRays)
				if hit then break end
			end
			if pad and hit then
				local off = hit.Position.Y - (pad + 1.0)
				doorWorst = math.max(doorWorst, math.abs(off))
				if math.abs(off) > 0.6 then
					doorsOff += 1
					if doorsOff <= 5 then flag("a door off its street's level: building %s, the sidewalk in front %.2f off its pad + 1", m.Name, off) end
				end
			else
				doorsNone += 1
			end
		end
		breathe(i, 20)
	end
	say("on the ground: %s props judged, %s floating (over 0.3), %s sunk (over 0.6), the most over %.2f, the most into %.2f; buildings: %s floating, %s sunk 3+",
		n0(judged), n0(floating), n0(sunk), worstOver, worstInto, n0(bFloat), n0(bDeep))
	say("doors at their street's level: %s off by 0.6+ (the most %.2f), %s with no sidewalk found in front", n0(doorsOff), doorWorst, n0(doorsNone))
	-- what stands
	local nb, nl = 0, 0
	local bf = map.MXBuildings:FindFirstChild(NAME)
	-- EVERY BUILDING AT ITS PROPER SCALE (the coordinator's rule of 2026-11-23): a Pack design x0.62 or more (its door 6.2+),
	-- a Prefab x0.9 or more; the kind is the catalogue folder its model came from
	local LEAST = { Pack = 0.62, Prefab = 0.9 }
	local underScale, packN, prefabN, leastSeen = 0, 0, 0, math.huge
	for _, m in (if bf then bf:GetChildren() else {}) do
		nb += 1
		local _, ls = C.count(m)
		nl += ls or 0
		local kind, sc = m:GetAttribute("Kind"), tonumber(m:GetAttribute("Scale"))
		if kind == "Pack" then packN += 1 elseif kind == "Prefab" then prefabN += 1 end
		if sc then leastSeen = math.min(leastSeen, sc) end
		if not (LEAST[kind] and sc and sc >= LEAST[kind] - 1e-6) then
			underScale += 1
			if underScale <= 8 then flag("building %s (%s, %s) at x%s: under its proper scale (Pack x0.62, Prefab x0.9)", m.Name, tostring(m:GetAttribute("Model")), tostring(kind), tostring(sc)) end
		end
	end
	say("buildings standing: %s of %s (lights in them: %s); Pack %s, Prefab %s, the least scale x%.3f, under the proper scale: %s", n0(nb), n0(#Z3.buildings), n0(nl),
		n0(packN), n0(prefabN), if leastSeen < math.huge then leastSeen else 0, n0(underScale))
	if nl > 0 then flag("%s lights in Sea Fan's buildings", n0(nl)) end
	-- parts and lights within 1,024: a grid over the district and round it, and Coral Key's middle
	local pts = {}
	for x = 4400, 8400, 200 do
		for z = 4600, 7600, 200 do table.insert(pts, { ("(%s, %s)"):format(n0(x), n0(z)), V3(x, 0, z) }) end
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
C.waypoint("Before Sea Fan undo")
local gone = 0
for _, r in { map:FindFirstChild("MXBuildings"), map:FindFirstChild("MXLand") } do
	local f = r and r:FindFirstChild(NAME)
	if f then
		f:Destroy()
		gone += 1
	end
end
local roadsGone = 0
local mw = map.Roads:FindFirstChild(ROOTF)
for _, n in Z3.chains do
	local f = mw and mw:FindFirstChild(n)
	if f then
		f:Destroy()
		roadsGone += 1
	end
end
local rec = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
local back, k = 0, 0
local ground = rec and rec:FindFirstChild("Ground")
for _, inst in (if rec then rec:GetChildren() else {}) do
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
C.waypoint("Sea Fan undo")
say("undone: %s folders of this builder gone, %s road folders gone, %s things put back where they stood, the ground pasted back: %s", n0(gone),
	n0(roadsGone), n0(back), tostring(pasted))
say("next (reports/Z3b.md, Undo): pre/Z3b/layouts/south.lua back over layouts/south.lua; 60_world \"net\" for the south, then the rural's \"net\" again; 45_signals for the south; 75_map for the south, then the east's again; ride walls; breakables")
return table.concat(out, "\n")
