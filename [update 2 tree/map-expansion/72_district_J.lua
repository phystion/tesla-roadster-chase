-- map-expansion/72_district_J.lua (contract Z2b, 2026-11-23: contracts/Zb_city_district.md): everything of Jackpot City's
-- re-laid south half, STARBURST, that is not a road. Its roads are chains of the layout's block "CONTRACT Z2b"
-- (layouts/main_z2b.lua: copy it over layouts/main.lua first, the built one kept as pre/Z2b/layouts/main.lua), laid by the
-- standing 40_roads.lua; this builds round them from the same layout's W.Z2b (one source: tools/z2b_gen.py,
-- z2b_blocks.py and z2b_fill.py made it, tools/z2b_check.py and z2b_network.luau checked it offline). Region "main"
-- only. The run order and the undo order, with the two traps: reports/Z2b.md.
--   "dry"     what "clear" would move (the road folders of the four chains that go and of the Strip, laid again from its
--             joint north, the fill buildings, kerb palms, roadside trees and sidewalk pieces inside the seams, whatever of
--             contract Z2 stands inside), what else stands inside (listed, never moved); the catalogue buildings "apply"
--             would stand. Nothing written.
--   "clear"   BEFORE the roads: all that MOVED to ServerStorage.MXRemoved.DistrictJ (attribute MXParent: where each
--             stood), yielding every 25.
--   "terrain" after "clear", BEFORE the roads: the district's ground written again from the layout's W.height (the old
--             streets' lowered beds back to the plain's paving, the new decks' beds lowered, the gardens' grass), only the
--             columns inside the seams; the ground as it was kept first as one TerrainRegion in MXRemoved.DistrictJ.Ground
--             ("undo" pastes it back). Tile by tile, yielding.
--   "roads"   the new chains and the Strip laid again (40_roads.lua "apply" one chain at a time; each waited for).
--   "apply"   AFTER the roads, 60_world "net" / "slip" (then the rural's "net" again: trap 1) and 45_signals for the main
--             region (its Jackpot pass, prefix MXJ_, stands the district's stop signs): the sidewalk
--             rings (0.8 top, as the city's), the turning courts, the blocks' pavings (courts, car parks with painted bays,
--             the yard, the island), the buildings (57_fill's pack by L.realBuilding, each turned to its street or court, no
--             light, in Starburst's colours), JACKPOT CIRCUS's island (the Lucky Star, the fountain basin, benches, lamps),
--             the trees and benches. Owns Map.MXBuildings.DistrictJ (every building and the Lucky Star: 80_ridewalls.lua's
--             MORE list needs { "MXBuildings", "DistrictJ" }) and Map.MXLand.DistrictJ.
--   "check"   read only, after "apply": every new chain laid, nothing of this builder on a deck, no terrain over a new deck,
--             NEON MILE's four gates over a deck with nothing over them, every prop on the ground (at most 0.3 over, 0.6
--             into it), parts and lights within 1,024 (the most), what stands.
--   "undo"    this builder's folders gone, the new chains' road folders and the new Strip gone, everything in
--             MXRemoved.DistrictJ put back where it stood (the old roads as they were laid), the ground pasted back. Then
--             the layout back (pre/Z2b/layouts/main.lua over layouts/main.lua) and the network: reports/Z2b.md.
-- Nothing here touches 57_fill / 50_sidewalks / 45_signals / 71_structure_J's folders but by moving children out (undo
-- puts them back).
-- THE RELIEF (contract G1, 2026-11-23: no city district is flat): the layout's chains carry their heights (THE CREST east
-- of the Strip, THE WASH west of it, THE CAUSEWAY across the wash); its ground is its own (W.Z2b.groundAt: every lot at its
-- level, every sidewalk and deck with its street); "terrain" writes it from y -28 to 28; "apply" lays each sidewalk piece
-- with its street (a sloped piece as two of lib's triangles), each lot's paving at its level, THE RETAINING WALLS where a
-- lot is more than a step off its sidewalk (a Model per run in Map.MXBuildings.DistrictJ: the ride-wall pass measures
-- them), THE MOUND (the island's plaza at +6 in its ring wall, a spiral ramp and its landing, the Lucky Star on it), THE
-- PIT's ramp (in4 sunk to -8), THE KICKER's stripes (painted on Chip Lane past its crest).
-- THE CITY KIT (contract H1, 2026-11-23): every building that is not a catalogue design is Kit.build's (78_citykit.lua,
-- mode "lib": no other generator here; a missing kit = those buildings listed NOT BUILT).
local C, mode = ...
assert(C.region == "main", "72_district_J.lua builds Jackpot City: _G.MX_REGION = \"main\" first")
local MODES = { dry = true, clear = true, terrain = true, roads = true, apply = true, check = true, undo = true }
assert(MODES[mode], "mode: dry | clear | terrain | roads | apply | check | undo")
local W = C.world()
local ZB = assert(W.Z2b, "this main layout has no contract Z2b block: copy layouts/main_z2b.lua over layouts/main.lua first")
local L = C.lib()
local map = C.map
local SS = game:GetService("ServerStorage")
local V3 = Vector3.new
local RGB = Color3.fromRGB
local MAT = Enum.Material
local NAME = "DistrictJ"
local REC = "DistrictJ"
local ROOT = "MXMain"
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

----------------------------------------------------------------------------------------------------------------------------
-- FLAT GEOMETRY
----------------------------------------------------------------------------------------------------------------------------
local function pts2(flatList: { number }): { Vector3 }
	local p = {}
	for i = 1, #flatList, 2 do table.insert(p, V3(flatList[i], 0, flatList[i + 1])) end
	return p
end
local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end
local inD = ZB.inDistrict
local function posOf(inst: Instance): Vector3?
	if inst:IsA("BasePart") then return inst.Position end
	if inst:IsA("Model") then return inst:GetPivot().Position end
	return nil
end
-- the new decks' quads (the layout's own deck rule, W.Z2.quadsOf), for the checks
local function newQuads(): { { Vector3 } }
	local q = {}
	local mine = {}
	for _, n in ZB.chains do mine[n] = true end
	for _, n in ZB.again do mine[n] = true end
	for _, ch in W.Chains do
		if mine[ch.name] then
			for _, x in W.Z2.quadsOf(ch) do table.insert(q, x) end
		end
	end
	return q
end
local function inQuad(q: { Vector3 }, p: Vector3, margin: number): boolean
	local n = #q
	local area = 0
	for k = 1, n do
		local a, b = q[k], q[k % n + 1]
		area += a.X * b.Z - b.X * a.Z
	end
	local o = if area >= 0 then 1 else -1
	for k = 1, n do
		local a, b = q[k], q[k % n + 1]
		local e = b - a
		local l = e.Magnitude
		if l > 1e-6 and o * (e.X * (p.Z - a.Z) - e.Z * (p.X - a.X)) / l < margin then return false end
	end
	return true
end

----------------------------------------------------------------------------------------------------------------------------
-- WHAT GOES: the road folders, the fill buildings, kerb palms, roadside trees, sidewalk pieces inside the seams, whatever
-- of contract Z2 stands inside (its podium resort, Palm Park, the fountain court and Chip Stack, the U hotel, the
-- convention hall and its service alley, the two court streets' courts, plates and fills)
----------------------------------------------------------------------------------------------------------------------------
local AGAIN = ZB.again -- (laid again from its joint: its folder goes too)
local function plan(): any
	local P = { roads = {}, fill = {}, trees = {}, walks = {}, z2 = {}, other = {} }
	local roads = map:FindFirstChild("Roads")
	local root = roads and roads:FindFirstChild(ROOT)
	for _, n in ZB.gone do
		local f = root and root:FindFirstChild(n)
		if f then table.insert(P.roads, f) end
	end
	for _, n in AGAIN do
		local f = root and root:FindFirstChild(n)
		if f then table.insert(P.roads, f) end
	end
	local bld = map:FindFirstChild("MXBuildings")
	local fill = bld and bld:FindFirstChild("FillJ")
	for _, m in (if fill then fill:GetChildren() else {}) do
		local p = posOf(m)
		if p and inD(p.X, p.Z) then table.insert(P.fill, m) end
	end
	local land = map:FindFirstChild("MXLand")
	for _, fname in { "PalmsJ", "Roadsidemain" } do
		local f = land and land:FindFirstChild(fname)
		for _, t in (if f then f:GetChildren() else {}) do
			local p = posOf(t)
			if p and inD(p.X, p.Z) then table.insert(P.trees, t) end
		end
	end
	local sw = land and land:FindFirstChild("SidewalksJ")
	for _, s in (if sw then sw:GetChildren() else {}) do
		if s:IsA("BasePart") and inD(s.Position.X, s.Position.Z) then table.insert(P.walks, s) end
	end
	for _, f in { bld and bld:FindFirstChild("StructJ"), land and land:FindFirstChild("StructJ") } do
		for _, d in (if f then f:GetChildren() else {}) do
			if d:IsA("Folder") then
				for _, e in d:GetChildren() do
					local p = posOf(e)
					if p and inD(p.X, p.Z) then table.insert(P.z2, e) end
				end
			else
				local p = posOf(d)
				if p and inD(p.X, p.Z) then table.insert(P.z2, d) end
			end
		end
	end
	-- anything else standing inside (listed, never moved): the other folders of MXBuildings / MXLand, one level down
	local known = { FillJ = true, PalmsJ = true, Roadsidemain = true, SidewalksJ = true, StructJ = true, SignalsJ = true, StopSignsJ = true,
		DistrictJ = true }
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
-- THE CATALOGUE (57_fill.lua's pack) and Starburst's look
----------------------------------------------------------------------------------------------------------------------------
local function proto(name: string): Instance?
	local BL = SS:FindFirstChild("MapProps") and SS.MapProps:FindFirstChild("Buildings")
	if not BL then return nil end
	return (BL:FindFirstChild("Pack") and BL.Pack:FindFirstChild(name)) or (BL:FindFirstChild("Prefab") and BL.Prefab:FindFirstChild(name))
end
-- THE SCALE RULE (2026-11-23, measured in the place: Pack doors 10 .. 10.7 at x1, Prefab doors 11.3 .. 12.5): no Pack design
-- under x0.62, no Prefab under x0.9, no door under 6.2; a part-built building of the district's own: storeys 10.5, a door 7.8
local SMIN = { Pack = 0.62, Prefab = 0.9 }
local DOOR_MIN = 6.2
local STOREY, DOORH = 10.5, 7.8
local LOOK = { walls = {}, trim = RGB(ZB.look.trim[1], ZB.look.trim[2], ZB.look.trim[3]) }
for _, c in ZB.look.walls do table.insert(LOOK.walls, RGB(c[1], c[2], c[3])) end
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

-- a part-built building of the district's own: f its front (the way it faces), base its foot's height
local function builtBody(id: string, cx: number, cz: number, f: Vector3, w: number, d: number, storeys: number, base: number, parent: Instance,
	rr: Random): Model
	local m = Instance.new("Model")
	m.Name = id
	local u = V3(-f.Z, 0, f.X)
	local cf = CFrame.fromMatrix(V3(cx, base, cz), u, Vector3.yAxis, -f) -- (its LookVector is f: its front at local -Z)
	local h = storeys * STOREY + 1.2
	local wall = LOOK.walls[rr:NextInteger(1, #LOOK.walls)]
	local GLASS = { Material = MAT.Glass, Color = RGB(52, 70, 84), Reflectance = 0.2 }
	local function part(props: any, name: string, size: Vector3, at: CFrame)
		local p = table.clone(props)
		p.Name, p.Size, p.CFrame, p.Parent = name, size, cf * at, m
		return L.part(p)
	end
	-- (the body stops 0.4 under the roof line, inside the cornice: no two tops in one plane to flicker from above)
	part({ Material = MAT.Concrete, Color = wall }, "Wall", V3(w, h - 0.4, d), CFrame.new(0, (h - 0.4) / 2, 0))
	for s = 1, storeys do
		-- (the ground floor's band a transom over the door; the others mid-storey)
		local y = if s == 1 then 9.95 else 1.2 + (s - 1) * STOREY + 5.5
		local hh = if s == 1 then 1.8 else 4
		part(GLASS, "Glass", V3(math.max(4, w - 6), hh, 0.4), CFrame.new(0, y, -(d / 2 + 0.15)))
		part(GLASS, "Glass", V3(math.max(4, w - 6), hh, 0.4), CFrame.new(0, y, d / 2 + 0.15))
	end
	part({ Material = MAT.Metal, Color = RGB(40, 40, 44) }, "Door", V3(6, DOORH, 0.6), CFrame.new(0, 0.2 + DOORH / 2, -(d / 2 + 0.2)))
	part({ Material = MAT.Metal, Color = LOOK.trim }, "Canopy", V3(10, 0.6, 3), CFrame.new(0, DOORH + 0.8, -(d / 2 + 1.4)))
	part({ Material = MAT.Concrete, Color = LOOK.trim }, "Cornice", V3(w + 1.2, 1, d + 1.2), CFrame.new(0, h - 0.5, 0))
	part({ Material = MAT.Metal, Color = RGB(150, 152, 156) }, "RoofBox", V3(math.min(10, w / 3), 3, math.min(8, d / 3)), CFrame.new(0, h + 1.5, d / 6))
	m.WorldPivot = cf
	m.Parent = parent
	return m
end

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
local function tri(a: Vector3, b: Vector3, c: Vector3, top: number, thick: number, props: any, parent: Instance): number
	local ab, ac = flat(b - a), flat(c - a)
	if math.abs(ab.X * ac.Z - ab.Z * ac.X) < 0.02 then return 0 end -- (no part for a sliver of no area)
	local pr = table.clone(props)
	pr.Parent = parent
	return #L.triangle(V3(a.X, top, a.Z), V3(b.X, top, b.Z), V3(c.X, top, c.Z), thick, pr)
end
-- a sidewalk piece (kerb k0 k1, inner l1 l0) as one box and at most two right-angled wedges when its inner side runs
-- parallel to the kerb, else two triangles; three points (a collapsed edge's corner) = one triangle
local function walkPiece(q: { Vector3 }, top: number, thick: number, props: any, parent: Instance): number
	if #q == 3 then return tri(q[1], q[2], q[3], top, thick, props, parent) end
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

-- a sidewalk piece with its corners' own tops (x, top, z): level = the flat piece above; sloped = two of lib's triangles
-- (their solid hangs `thick` under the piece's own plane)
local function walkPiece3(row: { number }, thick: number, props: any, parent: Instance): number
	local q, tops = {}, {}
	for i = 1, #row, 3 do
		table.insert(q, V3(row[i], 0, row[i + 2]))
		table.insert(tops, row[i + 1])
	end
	local lo, hi = math.min(table.unpack(tops)), math.max(table.unpack(tops))
	if hi - lo < 0.01 then return walkPiece(q, (lo + hi) / 2, thick, props, parent) end
	-- (a sloped rectangle: the flat piece's own box, laid in the piece's plane: x across the kerb, z along it up the slope)
	if #q == 4 then
		local k0, k1, l1, l0 = q[1], q[2], q[3], q[4]
		local t = flat(k1 - k0)
		local Lk = t.Magnitude
		if Lk > 0.1 then
			t = t.Unit
			local nrm = V3(-t.Z, 0, t.X)
			if (l0 - k0):Dot(nrm) < 0 then nrm = -nrm end
			local w0, w1 = (l0 - k0):Dot(nrm), (l1 - k0):Dot(nrm)
			local u0, u1 = (l0 - k0):Dot(t), (l1 - k0):Dot(t)
			-- (a plain rectangle only: square ends, so its plane meets its neighbours' along whole edges; a mitred piece is two
			-- triangles, its inner corners at their kerb corners' height like its neighbours')
			if math.abs(w0 - w1) <= 0.05 and w0 >= 0.5 and math.abs(u0) < 0.05 and math.abs(u1 - Lk) < 0.05 then
				local a3 = V3(k0.X, tops[1], k0.Z)
				local b3 = V3(k1.X, tops[2], k1.Z)
				local dir = (b3 - a3).Unit
				local L3 = (b3 - a3).Magnitude
				local sx = 1
				local up = dir:Cross(nrm)
				if up.Y < 0 then
					sx = -1
					up = -up
				end
				local frame = CFrame.fromMatrix(a3, nrm * sx, up)
				-- the piece's corners in its own plane (x across, z along: stretched by the slope)
				local function loc(v: Vector3): Vector3
					local d = v - k0
					return V3(sx * d:Dot(nrm), 0, d:Dot(t) * L3 / Lk)
				end
				local tmp = Instance.new("Folder")
				local n = walkPiece({ loc(k0), loc(k1), loc(l1), loc(l0) }, 0, thick, props, tmp)
				for _, part in tmp:GetChildren() do
					part.CFrame = frame * part.CFrame
					part.Parent = parent
				end
				tmp:Destroy()
				return n
			end
		end
	end
	local P3 = {}
	for i, v in q do P3[i] = V3(v.X, tops[i], v.Z) end
	local function tri3(a: Vector3, b: Vector3, c: Vector3): number
		local ab, ac = flat(b - a), flat(c - a)
		if math.abs(ab.X * ac.Z - ab.Z * ac.X) < 0.02 then return 0 end
		local pr = table.clone(props)
		pr.Parent = parent
		return #L.triangle(a, b, c, thick, pr)
	end
	if #P3 == 3 then return tri3(P3[1], P3[2], P3[3]) end
	return tri3(P3[1], P3[2], P3[3]) + tri3(P3[1], P3[3], P3[4])
end

----------------------------------------------------------------------------------------------------------------------------
-- PARTS AND LIGHTS WITHIN 1,024 (flat) of points: the mainland's Jackpot end of the workspace binned in cells of 64 once
----------------------------------------------------------------------------------------------------------------------------
local function densityAt(points: { { any } }): { any }
	local CELL = 64
	local bins = {}
	local k = 0
	local function addAt(pos: Vector3, light: boolean)
		if pos.X < -2400 or pos.X > 3400 or pos.Z < -9000 or pos.Z > -2600 then return end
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
	say("DRY RUN (Starburst, contract Z2b): nothing written")
	say("road folders to move: %s (%s instances; %s of the %s chains that go found, laid again from its joint: %s)", n0(#P.roads), n0(rp),
		n0(#P.roads - #AGAIN), n0(#ZB.gone), table.concat(AGAIN, " "))
	say("fill buildings inside the seams: %s; kerb palms and roadside trees: %s; sidewalk pieces: %s; contract Z2's things inside: %s", n0(#P.fill),
		n0(#P.trees), n0(#P.walks), n0(#P.z2))
	for i, d in P.z2 do
		if i <= 60 then say("  Z2 inside: %s", d:GetFullName()) end
	end
	say("other things standing inside (never moved: look at each): %s", n0(#P.other))
	for i, s in P.other do
		if i <= 40 then say("  %s", s) end
	end
	local missing = 0
	local built = 0
	for _, b in ZB.buildings do
		if b[13] == "Kit" then
			built += 1
		elseif not proto(b[2]) then
			missing += 1
		end
	end
	local kitOk = pcall(C.run, "78_citykit.lua", "lib")
	say("of the buildings %s are the city kit's (78_citykit.lua, look casino: %s)", n0(built), if kitOk then "found" else "NOT FOUND: those would not be built")
	say("relief: %s retaining wall pieces, THE MOUND's ramp %s pieces, THE PIT's ramp %s pieces, THE KICKER's %s stripes", n0(#ZB.walls),
		n0(#ZB.mound.ramp - 1), n0(#ZB.pit.ramp - 1), n0(#ZB.kicker.marks))
	say("to lay: %s chains (Map.Roads.%s) and the Strip again, %s sidewalk pieces, %s paving groups, %s bays, %s buildings (%s catalogue models missing), %s trees, %s benches",
		n0(#ZB.chains), ROOT, n0(#ZB.walks), n0(#ZB.pavings), n0(#ZB.bays), n0(#ZB.buildings), n0(missing), n0(#ZB.trees), n0(#ZB.benches))
	local laid = 0
	for _, n in ZB.chains do
		if map.Roads:FindFirstChild(ROOT) and map.Roads[ROOT]:FindFirstChild(n) then laid += 1 end
	end
	say("new chains laid already: %s of %s", n0(laid), n0(#ZB.chains))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "clear"
----------------------------------------------------------------------------------------------------------------------------
if mode == "clear" then
	local P = plan()
	C.waypoint("Before Starburst clear")
	local k = 0
	for _, list in { P.roads, P.fill, P.trees, P.walks, P.z2 } do
		for _, inst in list do
			C.takeOut(inst, REC)
			k += 1
			breathe(k, 25)
		end
	end
	C.waypoint("Starburst clear")
	say("moved to ServerStorage.MXRemoved.%s: %s road folders, %s fill buildings, %s palms and trees, %s sidewalk pieces, %s of Z2's: %s in all",
		REC, n0(#P.roads), n0(#P.fill), n0(#P.trees), n0(#P.walks), n0(#P.z2), n0(k))
	if #P.other > 0 then say("still standing inside (never moved): %s: run \"dry\" to see them", n0(#P.other)) end
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "terrain": the columns inside the seams from W.height (the layout's ground rule), the ground before kept once
----------------------------------------------------------------------------------------------------------------------------
local function seamBox(): (number, number, number, number)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for i = 1, #ZB.seam, 2 do
		x0, x1 = math.min(x0, ZB.seam[i]), math.max(x1, ZB.seam[i])
		z0, z1 = math.min(z0, ZB.seam[i + 1]), math.max(z1, ZB.seam[i + 1])
	end
	return 4 * math.floor((x0 - 8) / 4), 4 * math.ceil((x1 + 8) / 4), 4 * math.floor((z0 - 8) / 4), 4 * math.ceil((z1 + 8) / 4)
end
local Y0, Y1 = -28, 28 -- (the relief: THE WELL's bed at -13.4, THE CREST's ground at 16: below -24 stays solid, above 24 air)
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
	local MATS = { Pavement = MAT.Pavement, Ground = MAT.Ground, Grass = MAT.Grass, Sand = MAT.Sand }
	local cols, tiles = 0, 0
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
	say("ground written: %s columns in %s tiles (inside the seams only; outside each tile's columns written back as they were)", n0(cols), n0(tiles))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "roads": 40_roads.lua one chain at a time (its own background job, waited for)
----------------------------------------------------------------------------------------------------------------------------
if mode == "roads" then
	local names = table.clone(ZB.chains)
	for _, n in AGAIN do table.insert(names, n) end
	local fails = {}
	for i, n in names do
		C.run("40_roads.lua", "apply", n)
		local st = _G.MX_Roads
		local t0 = os.clock()
		while st and not st.finished and os.clock() - t0 < 300 do task.wait(0.2) end
		if not st or not st.finished or st.err then table.insert(fails, n .. ": " .. tostring(st and st.err or "not finished")) end
	end
	say("laid: %s chains (40_roads.lua \"apply\" each); failed: %s", n0(#names), if #fails == 0 then "none" else table.concat(fails, "; "))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- the ground under a point, from the build's own data (what "apply" lays there): the island and the paved blocks' tops,
-- a sidewalk's, else the layout's ground (a garden's grass). Rays only confirm it (freshly written terrain is not seen by
-- rays for a few frames: lesson 5)
----------------------------------------------------------------------------------------------------------------------------
local function inPolyFlat(poly: { number }, x: number, z: number): boolean
	local ins = false
	local n = #poly // 2
	for i = 1, n do
		local j = i % n + 1
		local ax, az, bx, bz = poly[2 * i - 1], poly[2 * i], poly[2 * j - 1], poly[2 * j]
		if (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end
	end
	return ins
end
local TOPW = W.TOP + 0.4 -- (the sidewalks' top over their street's y, as the city's)
local TOPP = W.TOP + 0.2 -- (the pavings' over their block's level)
local LEVEL = {}
for _, b in ZB.blocks do LEVEL[b.id] = b.level end
local M = ZB.mound
local function blockAt(x: number, z: number): any?
	for _, b in ZB.blocks do
		if inPolyFlat(b.lot, x, z) then return b end
	end
	return nil
end
local function groundOf(x: number, z: number): number
	local b = blockAt(x, z)
	if b then
		local g = W.height(x, z) -- (the layout's own ground: the island's plaza, ramp and landing, the Pit's ramp)
		if b.kind == "garden" then return g end
		if b.id == "island" then
			local r = math.sqrt((x - M.c.X) ^ 2 + (z - M.c.Z) ^ 2)
			if r <= M.r + M.wall then return M.y + TOPP end
			return g + 0.2 + TOPP
		end
		return math.max(b.level + TOPP, g + 0.2 + TOPP)
	end
	local y, d, half = ZB.streetAt(x, z)
	if y and d and half and d > half then return y + TOPW end
	return (W.height(x, z))
end

----------------------------------------------------------------------------------------------------------------------------
-- "apply"
----------------------------------------------------------------------------------------------------------------------------
if mode == "apply" then
	local P = plan()
	if #P.fill + #P.trees + #P.walks + #P.z2 > 0 or #P.roads > #AGAIN then
		return ("not applied: %s fill buildings, %s trees, %s sidewalk pieces, %s of Z2's things, %s old road folders still stand: run \"clear\" first")
			:format(n0(#P.fill), n0(#P.trees), n0(#P.walks), n0(#P.z2), n0(#P.roads))
	end
	local missingRoads = {}
	for _, n in ZB.chains do
		if not (map.Roads:FindFirstChild(ROOT) and map.Roads[ROOT]:FindFirstChild(n)) then table.insert(missingRoads, n) end
	end
	if #missingRoads > 0 then return "not applied: the new roads are not laid (\"roads\" first): " .. table.concat(missingRoads, " ") end
	C.waypoint("Before Starburst apply")
	local B = L.folder(L.folder(map, "MXBuildings"), NAME, true)
	local LAND = L.folder(L.folder(map, "MXLand"), NAME, true)
	local fails, notes = {}, {}
	local function try(what: string, f: () -> ())
		local ok, err = pcall(f)
		if not ok then table.insert(fails, what .. ": " .. tostring(err)) end
	end
	local rng = Random.new(72073)
	local PAVE = { Name = "Sidewalk", Material = MAT.Cobblestone, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk, CastShadow = false,
		CanTouch = false, Anchored = true, Tags = { "PerfNoRoadShadow" } }

	-- SIDEWALKS: each block's ring, piece by piece
	local nWalk = 0
	try("sidewalks", function()
		local f = L.folder(LAND, "Sidewalks")
		for i, w in ZB.walks do
			nWalk += walkPiece3(w, 2, PAVE, f)
			breathe(i, 40)
		end
	end)

	-- THE TURNING COURTS at the west lanes' ends: the road's own surface, 0.05 under the decks' top (as Z2's courts)
	local nCourt = 0
	try("courts", function()
		local f = L.folder(LAND, "Courts")
		local props = table.clone(C.ROAD)
		props.Name = "CourtPad"
		props.CastShadow = false
		props.CanTouch = false
		for _, c in ZB.courts do
			local y = 0
			for _, ch in W.Chains do
				if ch.name == c[1] then y = ch.pts[#ch.pts].Y end
			end
			for _, t in c.tris do
				local p = pts2(t)
				nCourt += tri(p[1], p[2], p[3], y + W.TOP - 0.05, 2, props, f)
			end
		end
	end)

	-- PAVINGS: the courts (warm brick), the car parks (asphalt, painted bays), the yard (cobbles), the island (granite):
	-- 0.6 top, under the sidewalks' inner edge
	local nPave = 0
	try("pavings", function()
		local f = L.folder(LAND, "Pavings")
		local KINDP = {
			court = { Name = "Court", Material = MAT.Brick, Color = RGB(176, 112, 84) },
			yard = { Name = "Yard", Material = MAT.Cobblestone, Color = RGB(186, 156, 120) },
			carpark = { Name = "CarPark", Material = MAT.Asphalt, Color = RGB(58, 60, 64) },
			square = { Name = "Square", Material = MAT.Granite, Color = RGB(214, 200, 176) },
		}
		for i, pv in ZB.pavings do
			local props = table.clone(KINDP[pv.kind] or KINDP.court)
			props.CastShadow = false
			props.CanTouch = false
			props.Tags = { "PerfNoRoadShadow" }
				local top = (LEVEL[pv.block] or 0) + TOPP
			for _, t in pv.tris do
				local p = pts2(t)
				nPave += tri(p[1], p[2], p[3], top, 1.8, props, f)
			end
			breathe(i, 2)
		end
		for i, b in ZB.bays do
			local blk = blockAt((b[1] + b[3]) / 2, (b[2] + b[4]) / 2)
			local top = (if blk then blk.level else 0) + TOPP
			L.paintLine(V3(b[1], top, b[2]), V3(b[3], top, b[4]), 0.5, L.C.LineWhite, { up = Vector3.yAxis })
			breathe(i, 50)
		end
	end)

	-- THE RETAINING WALLS: a Model per run (Map.MXBuildings.DistrictJ: the ride-wall pass measures each as it does a
	-- building), each piece a solid box 5 thick on the lot's edge from 1.2 under the lower ground to 1 over the higher top
	local WALLP = { Name = "RetainingWall", Material = MAT.Limestone, Color = RGB(206, 184, 148), CanTouch = false, Anchored = true }
	local nWall = 0
	try("walls", function()
		local runs = {}
		for i, w in ZB.walls do
			local run = runs[w[10]]
			if not run then
				run = L.model(B, ("Wall_%03d"):format(w[10]))
				run:SetAttribute("MX", true)
				run:SetAttribute("Z2b", "retaining wall")
				runs[w[10]] = run
			end
			local a, c = V3(w[2], 0, w[3]), V3(w[4], 0, w[5])
			local along = c - a
			if along.Magnitude > 0.05 then
				local bot, top = math.min(w[6], w[7]), math.max(w[8], w[9])
				local mid = (a + c) / 2
				local pr = table.clone(WALLP)
				pr.Size = V3(5, top - bot, along.Magnitude + 0.1)
				pr.CFrame = CFrame.lookAt(V3(mid.X, (top + bot) / 2, mid.Z), V3(c.X, (top + bot) / 2, c.Z))
				pr.Parent = run
				L.part(pr)
				nWall += 1
			end
			breathe(i, 40)
		end
	end)

	-- THE MOUND: the island's plaza (a granite disc at +6 in its ring wall), the spiral ramp (two of lib's triangles a piece)
	-- with its outer wall, the landing and its end wall; the ring wall open over the landing
	local nMound = 0
	try("the Mound", function()
		local mm = L.model(B, "TheMound")
		mm:SetAttribute("MX", true)
		mm:SetAttribute("Z2b", "the Mound")
		local GRAN = { Material = MAT.Granite, Color = RGB(214, 200, 176), CanTouch = false, Anchored = true }
		local STONE = { Material = MAT.Limestone, Color = RGB(206, 184, 148), CanTouch = false, Anchored = true }
		local function part(props: any, name: string, size: Vector3, cf: CFrame, shape: Enum.PartType?)
			local pr = table.clone(props)
			pr.Name, pr.Size, pr.CFrame, pr.Parent = name, size, cf, mm
			if shape then pr.Shape = shape end
			nMound += 1
			return L.part(pr)
		end
		local c = M.c
		local base = TOPP -- (the island's paving)
		local top = M.y + TOPP
		part(GRAN, "Plaza", V3(2, 2 * (M.r + 0.5), 2 * (M.r + 0.5)), CFrame.new(c.X, top - 1, c.Z) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		local function polar(r: number, a: number, y: number): Vector3
			local t = math.rad(a)
			return V3(c.X + r * math.sin(t), y, c.Z - r * math.cos(t))
		end
		-- the ring wall: 30 pieces round, none over the landing
		local n = 30
		for k = 0, n - 1 do
			local a0, a1 = k * 360 / n, (k + 1) * 360 / n
			local am = (a0 + a1) / 2
			local inGap = ((am - M.a1) % 360) <= (M.a2 - M.a1) + 3 or ((M.a1 - am) % 360) <= 3
			if not inGap then
				local rm = M.r + M.wall / 2
				local len = 2 * (M.r + M.wall) * math.tan(math.rad(360 / n / 2)) + 0.3
				local pm = polar(rm, am, 0)
				local h0, h1 = base - 1.2, top + 1
				part(STONE, "RingWall", V3(M.wall, h1 - h0, len), CFrame.lookAt(V3(pm.X, (h0 + h1) / 2, pm.Z), V3(pm.X, (h0 + h1) / 2, pm.Z) + (polar(1, am + 90, 0) - polar(0, am, 0))))
			end
		end
		-- the ramp: each piece between two of its azimuths, its inner and outer edge at that piece's heights
		local pieces = table.clone(M.ramp)
		for a = M.a1 + 5, M.a2 + 1e-6, 5 do table.insert(pieces, { a, M.y }) end
		for k = 1, #pieces - 1 do
			local p0, p1 = pieces[k], pieces[k + 1]
			local y0, y1 = base + p0[2], base + p1[2]
			local rin = if k >= #M.ramp then M.r else M.rIn -- (the landing reaches in over the ring wall's gap to the plaza)
			local A, Bv = polar(rin, p0[1], y0), polar(M.rOut, p0[1], y0)
			local Cv, D = polar(M.rOut, p1[1], y1), polar(rin, p1[1], y1)
			local pr = table.clone(GRAN)
			pr.Name, pr.Parent = "Ramp", mm
			nMound += #L.triangle(A, Bv, Cv, 2, pr)
			pr = table.clone(GRAN)
			pr.Name, pr.Parent = "Ramp", mm
			nMound += #L.triangle(A, Cv, D, 2, pr)
			-- its outer wall: from the island's paving to 1 over the ramp's higher end
			local rm = M.rOut + M.side / 2
			local q0, q1 = polar(rm, p0[1], 0), polar(rm, p1[1], 0)
			local h0, h1 = base - 1.2, math.max(y0, y1) + 1
			local mid = (q0 + q1) / 2
			part(STONE, "RampWall", V3(M.side, h1 - h0, (q1 - q0).Magnitude + 0.3), CFrame.lookAt(V3(mid.X, (h0 + h1) / 2, mid.Z), V3(q1.X, (h0 + h1) / 2, q1.Z)))
		end
		-- the landing's far end: a wall across it, ring wall to outer wall
		local e0, e1 = polar(M.r, M.a2, 0), polar(M.rOut + M.side, M.a2, 0)
		local mid = (e0 + e1) / 2
		part(STONE, "LandingWall", V3(3, top + 1 - (base - 1.2), (e1 - e0).Magnitude), CFrame.lookAt(V3(mid.X, (top + 1 + base - 1.2) / 2, mid.Z), V3(e1.X, (top + 1 + base - 1.2) / 2, e1.Z)))
	end)

	-- THE PIT's ramp: straight pieces 24 wide (lib's beam: a tilted box each) down from the causeway's sidewalk, a wall
	-- along each side from the pit's floor to 1 over the ramp
	local nPit = 0
	try("the Pit", function()
		local pm = L.model(B, "ThePitRamp")
		pm:SetAttribute("MX", true)
		pm:SetAttribute("Z2b", "the Pit's ramp")
		local CONC = { Name = "Ramp", Material = MAT.Concrete, Color = RGB(150, 148, 142), CanTouch = false, Anchored = true, Parent = pm }
		local dir = V3(ZB.pit.dx, 0, ZB.pit.dz)
		local side = V3(-ZB.pit.dz, 0, ZB.pit.dx)
		local floor = (LEVEL[ZB.pit.block] or -8) + TOPP
		local c = ZB.centre
		for k = 1, #ZB.pit.ramp - 1 do
			local r0, r1 = ZB.pit.ramp[k], ZB.pit.ramp[k + 1]
			local a = V3(c.X, r0[2], c.Z) + dir * r0[1]
			local b = V3(c.X, r1[2], c.Z) + dir * r1[1]
			L.beam(a, b, ZB.pit.w, 2, Vector3.yAxis, CONC, 0.02)
			nPit += 1
			for _, sg in { -1, 1 } do
				local off = side * sg * (ZB.pit.w / 2 + ZB.pit.side / 2)
				local q0, q1 = flat(a) + off, flat(b) + off
				local h0, h1 = floor - 1.2, math.max(r0[2], r1[2]) + 1
				local mid = (q0 + q1) / 2
				L.part({ Name = "RampWall", Material = MAT.Limestone, Color = RGB(206, 184, 148), CanTouch = false, Anchored = true, Parent = pm,
					Size = V3(ZB.pit.side, h1 - h0, (q1 - q0).Magnitude + 0.2), CFrame = CFrame.lookAt(V3(mid.X, (h0 + h1) / 2, mid.Z), V3(q1.X, (h0 + h1) / 2, q1.Z)) })
				nPit += 1
			end
		end
	end)

	-- THE KICKER: its run-out's stripes painted across Chip Lane past the crest (on the lane's own deck)
	local nKick = 0
	try("the Kicker", function()
		for _, k in ZB.kicker.marks do
			local col = if k[6] == "red" then RGB(196, 40, 40) else L.C.LineWhite
			nKick += L.paintLine(V3(k[1], k[5], k[2]), V3(k[3], k[5], k[4]), 1.6, col, { up = Vector3.yAxis })
		end
	end)

	-- BUILDINGS: each on its lot, its front to its street (or its court), standing as 57_fill's (kit.span / foundation),
	-- no light; its foot its block's paving (the layout's base)
	local kit = C.city2("55_buildings.lua", "kit")
	local kitOk, Kit = pcall(C.run, "78_citykit.lua", "lib")
	local stood, notBuilt, lightsOut = 0, {}, 0
	-- THE KIT'S BUDGET: Kit.estimate against the offline count's own figures (ZB.kitSlack to spare); over it, the frontage
	-- kit buildings go, the last laid first
	local skipKit = {}
	local function specOf(b: any): any
		return { name = b[1], w = b[8], d = b[9], storeys = b[14], style = b[17], look = "casino", seed = b[18], scale = 1 }
	end
	if kitOk and type(Kit) == "table" and type(Kit.estimate) == "function" then
		local extra, order = 0, {}
		for i, b in ZB.buildings do
			if b[13] == "Kit" then
				local ok, est = pcall(Kit.estimate, specOf(b))
				local mine = if b[14] <= 2 then (if b[8] * b[9] <= 30 * 37.5 + 1e-6 then 60 else 75) else 30 * b[14]
				if ok and type(est) == "number" then
					extra += est - mine
					if b[12] == "" then table.insert(order, { i, est }) end
				end
			end
		end
		local k = #order
		while extra > (ZB.kitSlack or 0) and k >= 1 do
			skipKit[order[k][1]] = true
			extra -= order[k][2]
			k -= 1
		end
		table.insert(notes, ("the kit's budget: its estimates %+d parts against the offline count (%d to spare): %d frontage kit buildings left out"):format(
			math.floor(extra + 0.5), ZB.kitSlack or 0, #order - k))
	end
	try("buildings", function()
		for i, b in ZB.buildings do
			local id, model, scale, cx, cz, fx, fz, w, d = b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9]
			local kind, storeys, door, base = b[13], b[14], b[15], b[16]
			local f = V3(fx, 0, fz).Unit
			local r = { cx = cx, cz = cz, ux = -f.Z, uz = f.X, hw = w / 2, hd = d / 2 }
			local lo, hi = kit.span(r)
			hi = base or hi
			local rr = Random.new(i * 7919 + 73)
			local m
			if kind == "Kit" then
				if not kitOk or type(Kit) ~= "table" then
					table.insert(notBuilt, id .. " (the city kit, 78_citykit.lua, is not there)")
					continue
				end
				if skipKit[i] then
					table.insert(notBuilt, id .. " (left out: the kit's budget)")
					continue
				end
				local km, info = Kit.build({ name = id, w = w, d = d, storeys = storeys, style = b[17], look = "casino", seed = b[18], scale = 1 })
				local u = V3(-f.Z, 0, f.X)
				km:PivotTo(CFrame.fromMatrix(V3(cx, hi, cz), u, Vector3.yAxis, -f))
				km.Parent = B
				m = km
				door = (info and info.door) or door
			elseif kind == "Built" then
				m = builtBody(id, cx, cz, f, w, d, storeys, hi, B, rr)
			else
				-- (the scale rule, again here: a row under it is not built)
				if scale < (SMIN[kind] or 1) - 1e-6 or door < DOOR_MIN - 1e-6 then
					table.insert(notBuilt, ("%s (%s x%.2f, door %.1f: under the scale rule)"):format(id, model, scale, door))
					continue
				end
				local pr = proto(model)
				if not pr then
					table.insert(notBuilt, id .. " (" .. model .. " missing)")
					continue
				end
				m = L.realBuilding(pr, V3(cx, hi - kit.SINK, cz), f, scale, B, rr, 0.1)
				for _, x in m:GetDescendants() do
					if x:IsA("Light") then
						x:Destroy()
						lightsOut += 1
					end
				end
				dress(m, rr)
			end
			m.Name = id
			kit.foundation(m, r, lo, hi)
			m:SetAttribute("Kind", kind)
			m:SetAttribute("Scale", scale)
			m:SetAttribute("Door", door)
			if kind == "Built" then
				m:SetAttribute("Storeys", storeys)
				m:SetAttribute("Storey", STOREY)
			elseif kind == "Kit" then
				m:SetAttribute("Storeys", storeys)
				m:SetAttribute("Look", "casino")
			end
			m:SetAttribute("C2Rect", ("%.1f,%.1f,%.4f,%.4f,%.1f,%.1f"):format(r.cx, r.cz, r.ux, r.uz, r.hw, r.hd))
			m:SetAttribute("Height", b[10])
			m:SetAttribute("Style", "Starburst")
			m:SetAttribute("Block", b[11])
			if b[12] ~= "" then m:SetAttribute("Group", b[12]) end
			m:SetAttribute("MX", true)
			m:SetAttribute("Z2b", id)
			stood += 1
			breathe(i, 4)
		end
	end)

	-- JACKPOT CIRCUS'S ISLAND: the Lucky Star (a gilded five-pointed star, both ways, on a marble obelisk on a stepped
	-- plinth) in a fountain basin; benches and palms below (with the other trees and benches); eight lamps
	local nStar = 0
	try("the Lucky Star", function()
		local CI = ZB.circus
		local c = CI.centre
		local m = L.model(B, "LuckyStar")
		local GOLD = { Material = MAT.Metal, Color = RGB(214, 170, 64), Reflectance = 0.1 }
		local MARBLE = { Material = MAT.Marble, Color = RGB(238, 232, 222) }
		local STONE = { Material = MAT.Limestone, Color = RGB(206, 192, 168) }
		local function part(props: any, name: string, size: Vector3, cf: CFrame, shape: Enum.PartType?, cls: string?)
			local p = table.clone(props)
			p.Name, p.Size, p.CFrame, p.Parent, p.Anchored = name, size, cf, m, true
			if shape then p.Shape = shape end
			nStar += 1
			return L.part(p, cls)
		end
		local y = M.y + TOPP -- (on THE MOUND's plaza)
		-- the basin: a low round wall of segments and its water (glass, no collision)
		local bs = CI.basin
		local seg = 2 * math.pi / bs.n
		for k = 0, bs.n - 1 do
			local a = (k + 0.5) * seg
			local rm = (bs.rOut + bs.rIn) / 2
			local len = 2 * bs.rOut * math.tan(seg / 2) + 0.2
			local pos = c + V3(math.cos(a) * rm, y + bs.h / 2, math.sin(a) * rm)
			part(STONE, "BasinWall", V3(bs.rOut - bs.rIn, bs.h, len), CFrame.lookAt(pos, pos + V3(math.cos(a), 0, math.sin(a))) * CFrame.Angles(0, math.pi / 2, 0))
		end
		local water = part({ Material = MAT.Glass, Color = RGB(70, 150, 170), Transparency = 0.25, Reflectance = 0.2 }, "Water",
			V3(0.4, 2 * bs.rIn, 2 * bs.rIn), CFrame.new(c + V3(0, y + bs.h - 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
		water.CanCollide = false
		-- the plinth: three round tiers
		local top = y
		for _, t in CI.plinth do
			part(STONE, "Plinth", V3(t[2], 2 * t[1], 2 * t[1]), CFrame.new(c + V3(0, top + t[2] / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder)
			top += t[2]
		end
		-- the obelisk: square marble stages, a gold band on each joint, a gilded cap
		for _, s in CI.shaft do
			part(MARBLE, "Shaft", V3(s[1], s[2], s[1]), CFrame.new(c + V3(0, top + s[2] / 2, 0)))
			top += s[2]
			part(GOLD, "Band", V3(s[1] + 0.8, 0.8, s[1] + 0.8), CFrame.new(c + V3(0, top - 0.4, 0)))
		end
		part(GOLD, "Cap", V3(4, 4, 4), CFrame.new(c + V3(0, top + 2, 0)) * CFrame.Angles(math.pi / 4, 0, math.pi / 4))
		top += 4
		-- the star: five points (each two right wedges) round a gold disc, in two planes at right angles
		local st = CI.star
		local sc = c + V3(0, top + st.gap + st.r, 0)
		for _, yaw in { 0, math.pi / 2 } do
			local plane = CFrame.new(sc) * CFrame.Angles(0, yaw, 0)
			part(GOLD, "StarHeart", V3(1.6, 2 * st.inner + 1, 2 * st.inner + 1), plane * CFrame.Angles(0, math.pi / 2, 0), Enum.PartType.Cylinder)
			for k = 0, 4 do
				local a = math.pi / 2 + k * 2 * math.pi / 5
				-- (each point a triangle tip - l1 - l2 standing in the star's plane: lib's triangle takes any plane; its 1.4 of
				-- thickness hangs to one side of the plane, inside the heart's 1.6)
				local tip = plane:PointToWorldSpace(Vector3.new(math.cos(a) * st.r, math.sin(a) * st.r, 0))
				local l1 = plane:PointToWorldSpace(Vector3.new(math.cos(a - math.pi / 5) * st.inner, math.sin(a - math.pi / 5) * st.inner, 0))
				local l2 = plane:PointToWorldSpace(Vector3.new(math.cos(a + math.pi / 5) * st.inner, math.sin(a + math.pi / 5) * st.inner, 0))
				local pr = table.clone(GOLD)
				pr.Parent = m
				pr.Name = "StarPoint"
				nStar += #L.triangle(tip, l1, l2, 1.4, pr)
			end
		end
		m:SetAttribute("MX", true)
		m:SetAttribute("Z2b", "the Lucky Star")
		-- the lamps round the fountain
		local lf = L.folder(LAND, "Lamps")
		for _, l in CI.lamps do
			L.lamp(lf, V3(l[1], groundOf(l[1], l[2]), l[2]), V3(l[3], 0, l[4]), { light = true, height = 16, arm = 3, range = 36, brightness = 1.2 })
		end
	end)

	-- TREES: the gardens', the courts', the yard's, the island's palms (57_fill's own trees, each on the ground the build
	-- laid under it)
	local nTree = 0
	try("trees", function()
		local FALL = SS.MapProps:FindFirstChild("Fall")
		local f = L.folder(LAND, "Trees")
		for i, t in ZB.trees do
			local pr = FALL and FALL:FindFirstChild(t[3])
			if pr then
				local sc = rng:NextNumber(0.95, 1.15)
				local g = groundOf(t[1], t[2])
				local tree = L.place(pr, V3(t[1], g - (L.EMBED[pr.Name] or 0.5) * sc, t[2]), rng:NextNumber(0, math.pi * 2), sc, f)
				tree:SetAttribute("MX", true)
				nTree += 1
			end
			breathe(i, 20)
		end
	end)

	-- BENCHES: a seat and back on two legs (named as the park's: breakables.lua tags them)
	local nBench = 0
	try("benches", function()
		local f = L.folder(LAND, "Benches")
		for i, bn in ZB.benches do
			local g = groundOf(bn[1], bn[2])
			local face = V3(bn[3], 0, bn[4]).Unit
			local cf = CFrame.lookAt(V3(bn[1], g, bn[2]), V3(bn[1], g, bn[2]) + face) -- (it looks the way it faces; its back behind)
			local m = L.model(f, "Bench")
			L.part({ Name = "Seat", Size = V3(6, 0.4, 1.8), CFrame = cf * CFrame.new(0, 1.6, 0), Material = MAT.Wood, Color = RGB(110, 80, 56), Parent = m })
			L.part({ Name = "Back", Size = V3(6, 1.6, 0.3), CFrame = cf * CFrame.new(0, 2.6, 0.8), Material = MAT.Wood, Color = RGB(110, 80, 56), Parent = m })
			for _, s in { -1, 1 } do
				L.part({ Name = "Legs", Size = V3(0.4, 1.4, 1.6), CFrame = cf * CFrame.new(s * 2.6, 0.7, 0.1), Material = MAT.Metal, Color = L.C.DarkMetal, Parent = m })
			end
			m.WorldPivot = cf
			nBench += 1
			breathe(i, 20)
		end
	end)
	C.waypoint("Starburst apply")
	say("Starburst: sidewalks %s parts, courts %s parts, pavings %s parts, %s bays painted, retaining walls %s parts, the Mound %s parts, the Pit's ramp %s parts, the Kicker's stripes %s, buildings %s stood (%s lights taken out), the Lucky Star %s parts, %s trees, %s benches",
		n0(nWalk), n0(nCourt), n0(nPave), n0(#ZB.bays), n0(nWall), n0(nMound), n0(nPit), n0(nKick), n0(stood), n0(lightsOut), n0(nStar), n0(nTree), n0(nBench))
	for _, s in notBuilt do say("  NOT BUILT %s", s) end
	for _, s in fails do say("FAILED %s", s) end
	for _, s in notes do say("  note %s", s) end
	say("next: 80_ridewalls.lua (its MORE list names { \"MXBuildings\", \"%s\" }: the buildings and the retaining walls' runs), then build/map/breakables.lua (the trees, benches, lamps)", NAME)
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
	-- every new chain laid, the Strip laid again
	local laid, parts = 0, 0
	local names = table.clone(ZB.chains)
	for _, n in AGAIN do table.insert(names, n) end
	for _, n in names do
		local f = root and root:FindFirstChild(n)
		if f then
			laid += 1
			parts += #f:GetDescendants()
		else
			flag("chain %s not laid", n)
		end
	end
	say("new chains laid: %s of %s (%s instances)", n0(laid), n0(#names), n0(parts))
	-- nothing of this builder on a new deck (a piece's middle inside a deck's quad by 0.5)
	local quads = newQuads()
	local onDeck = 0
	for _, r in { map.MXBuildings:FindFirstChild(NAME), map.MXLand:FindFirstChild(NAME) } do
		for i, d in (if r then r:GetDescendants() else {}) do
			if d:IsA("BasePart") and d.Name ~= "CourtPad" then
				local p = flat(d.Position)
				for _, q in quads do
					if inQuad(q, p, 0.5) then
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
	-- no terrain at or over a new deck: its middle line every 12 studs, the voxels from the deck's top up
	local T = workspace.Terrain
	local over, samples = 0, 0
	local mine = {}
	for _, n in names do mine[n] = true end
	for _, ch in W.Chains do
		if mine[ch.name] then
			for i = 2, #ch.pts do
				local a, b = ch.pts[i - 1], ch.pts[i]
				local len = (b - a).Magnitude
				for s = 6, len, 12 do
					local p = a:Lerp(b, s / len)
					local y0 = 4 * math.floor((p.Y + W.TOP + 0.2) / 4 + 0.5) -- (the voxel band from the deck's top up)
					local v = T:ReadVoxelChannels(Region3.new(V3(p.X - 2, y0, p.Z - 2), V3(p.X + 2, y0 + 4, p.Z + 2)):ExpandToGrid(4), 4, { "SolidOccupancy" })
					samples += 1
					if v.SolidOccupancy[1][1][1] > 0.02 then
						over += 1
						if over <= 10 then flag("terrain over %s at (%s, %s)", ch.name, n0(p.X), n0(p.Z)) end
					end
				end
			end
			task.wait()
		end
	end
	say("terrain over a new deck: %s of %s samples", n0(over), n0(samples))
	-- NEON MILE's four gates inside: a part named Deck under each (the quest's own roadTop: the highest Deck of Map.Roads,
	-- nothing over it for 60 studs)
	for _, g in ZB.gates do
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map.Roads }
		local hit = workspace:Raycast(V3(g[2], 600, g[3]), V3(0, -640, 0), params)
		if not hit or hit.Instance.Name ~= "Deck" then
			flag("NEON MILE's gate at (%s, %s): no Deck under it (%s)", n0(g[2]), n0(g[3]), if hit then hit.Instance:GetFullName() else "nothing")
		else
			local y = hit.Position.Y
			local all = workspace:Raycast(V3(g[2], y + 60, g[3]), V3(0, -61, 0))
			if not all or math.abs(all.Position.Y - y) > 0.6 then
				flag("NEON MILE's gate at (%s, %s): something over the road: %s", n0(g[2]), n0(g[3]), if all then all.Instance:GetFullName() else "?")
			else
				say("NEON MILE's gate at (%s, %s): over %s's Deck, its top %.2f, nothing over it", n0(g[2]), n0(g[3]), hit.Instance.Parent.Name, y)
			end
		end
	end
	-- every prop on the ground the build laid (the lowest point of its parts against the ground under it: at most 0.3
	-- over, 0.6 into it)
	local props, floating, sunk = 0, 0, 0
	local landF = map.MXLand:FindFirstChild(NAME)
	for _, fname in { "Trees", "Benches", "Lamps" } do
		local f = landF and landF:FindFirstChild(fname)
		for i, m in (if f then f:GetChildren() else {}) do
			if m:IsA("Model") then
				local low, at = math.huge, nil
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") and d.CanCollide then
						local cf, s = d.CFrame, d.Size / 2
						for _, sx in { -1, 1 } do
							for _, sy in { -1, 1 } do
								for _, sz in { -1, 1 } do
									local w = cf:PointToWorldSpace(V3(s.X * sx, s.Y * sy, s.Z * sz))
									if w.Y < low then low, at = w.Y, w end
								end
							end
						end
					end
				end
				if at then
					props += 1
					local base = m:GetPivot().Position
					local params = RaycastParams.new()
					params.FilterType = Enum.RaycastFilterType.Exclude
					params.FilterDescendantsInstances = { landF:FindFirstChild("Trees"), landF:FindFirstChild("Benches"), landF:FindFirstChild("Lamps") }
					local hit = workspace:Raycast(V3(base.X, low + 6, base.Z), V3(0, -14, 0), params)
					local g = if hit then hit.Position.Y else groundOf(base.X, base.Z)
					if low - g > 0.3 then
						floating += 1
						if floating <= 10 then flag("%s stands %.2f over the ground", m:GetFullName(), low - g) end
					elseif g - low > 0.6 then
						sunk += 1
						if sunk <= 10 then flag("%s stands %.2f into the ground", m:GetFullName(), g - low) end
					end
				end
			end
			breathe(i, 50)
		end
	end
	say("props measured: %s; more than 0.3 over the ground: %s; more than 0.6 into it: %s", n0(props), n0(floating), n0(sunk))
	-- what stands, and every building at its proper scale
	local nb, nl = 0, 0
	local under, kinds = 0, { Pack = 0, Prefab = 0, Built = 0, Kit = 0 }
	local b = map.MXBuildings:FindFirstChild(NAME)
	for _, m in (if b then b:GetChildren() else {}) do
		if m.Name ~= "LuckyStar" and m.Name ~= "TheMound" and m.Name ~= "ThePitRamp" and string.sub(m.Name, 1, 5) ~= "Wall_" then
			nb += 1
			local kind, sc, door = m:GetAttribute("Kind"), m:GetAttribute("Scale"), m:GetAttribute("Door")
			kinds[kind or "Pack"] = (kinds[kind or "Pack"] or 0) + 1
			local bad = nil
			if kind == "Built" then
				local st = m:GetAttribute("Storey")
				if not door or door < 7.5 or door > 8 or not st or st < 10 or st > 11 then bad = ("part-built: door %s, storey %s"):format(tostring(door), tostring(st)) end
			elseif kind == "Kit" then
				if not sc or sc < 0.9 - 1e-6 or sc > 1.1 + 1e-6 or not door or door < DOOR_MIN - 1e-6 then bad = ("the kit's: x%s, door %s"):format(tostring(sc), tostring(door)) end
			elseif not sc or not kind or sc < (SMIN[kind] or 1) - 1e-6 then
				bad = ("%s at x%s"):format(tostring(kind), tostring(sc))
			elseif not door or door < DOOR_MIN - 1e-6 then
				bad = ("its door %s"):format(tostring(door))
			end
			if bad then
				under += 1
				flag("%s is under the scale rule: %s", m.Name, bad)
			end
		end
		local _, ls = C.count(m)
		nl += ls or 0
	end
	say("buildings: Pack %s (x0.62 and more), Prefab %s (x0.9 and more), the city kit's %s (x0.9 .. 1.1, doors 6.2 and more); under the scale rule: %s",
		n0(kinds.Pack or 0), n0(kinds.Prefab or 0), n0(kinds.Kit or 0), n0(under))
	local walls = 0
	for _, m in (if b then b:GetChildren() else {}) do
		if string.sub(m.Name, 1, 5) == "Wall_" then walls += #m:GetChildren() end
	end
	say("retaining walls standing: %s pieces of %s; THE MOUND: %s; THE PIT's ramp: %s", n0(walls), n0(#ZB.walls),
		tostring(b and b:FindFirstChild("TheMound") ~= nil), tostring(b and b:FindFirstChild("ThePitRamp") ~= nil))
	if walls < #ZB.walls then flag("%s retaining wall pieces missing", n0(#ZB.walls - walls)) end
	say("buildings standing: %s of %s (lights in them: %s)", n0(nb), n0(#ZB.buildings), n0(nl))
	if nl > 0 then flag("%s lights in Starburst's buildings", n0(nl)) end
	-- parts and lights within 1,024: a grid over the district and round it, and the spots
	local pts = {}
	for x = -900, 1900, 200 do
		for z = -6400, -3600, 200 do table.insert(pts, { ("(%s, %s)"):format(n0(x), n0(z)), V3(x, 0, z) }) end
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
C.waypoint("Before Starburst undo")
local gone = 0
for _, r in { map:FindFirstChild("MXBuildings"), map:FindFirstChild("MXLand") } do
	local f = r and r:FindFirstChild(NAME)
	if f then
		f:Destroy()
		gone += 1
	end
end
local roadsGone = 0
local mw = map.Roads:FindFirstChild(ROOT)
for _, n in ZB.chains do
	local f = mw and mw:FindFirstChild(n)
	if f then
		f:Destroy()
		roadsGone += 1
	end
end
local rec = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
-- (the Strip laid again goes only when its old folder is kept to put back)
for _, n in AGAIN do
	local kept = rec and rec:FindFirstChild(n)
	local f = mw and mw:FindFirstChild(n)
	if kept and f then
		f:Destroy()
		roadsGone += 1
	end
end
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
C.waypoint("Starburst undo")
say("undone: %s folders of this builder gone, %s road folders gone, %s things put back where they stood, the ground pasted back: %s", n0(gone),
	n0(roadsGone), n0(back), tostring(pasted))
say("next (reports/Z2b.md, Undo): pre/Z2b/layouts/main.lua back over layouts/main.lua; 60_world \"net\" / \"slip\" for the main region, the rural's \"net\" again; 45_signals for the main region; 75_map, then the east's again")
return table.concat(out, "\n")
