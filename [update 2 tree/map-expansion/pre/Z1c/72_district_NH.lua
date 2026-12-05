-- map-expansion/72_district_NH.lua (contract Z1b, 2026-11-23: contracts/Z1b_neon_harbor_turned_district.md): everything of
-- Neon Harbor's re-laid south-west, BOWLINE, that is not a road. Its roads are chains of the layout's block "CONTRACT Z1b"
-- (layouts/west_z1b.lua: copy it over layouts/west.lua first, the built one kept as pre/Z1b/layouts/west.lua), laid by
-- the standing 40_roads.lua; this builds round them from the same layout's W.Z1b (one source: tools/z1b_gen.py and
-- z1b_blocks.py made it, tools/z1b_check.py and z1b_network.luau checked it offline). Region "west" only. The run order
-- and the undo order, with the two traps: reports/Z1b.md.
--   "dry"     what "clear" would move (the road folders of the 28 chains that go and of the three avenues laid again
--             shorter, the fill buildings, kerb palms, roadside trees and sidewalk pieces inside the seams, whatever of
--             contract Z1 stands inside), what else stands inside (listed, never moved); the catalogue buildings "apply"
--             would stand. Nothing written.
--   "clear"   BEFORE the roads: all that MOVED to ServerStorage.MXRemoved.DistrictNH (attribute MXParent: where each
--             stood), yielding every 25 (Studio's bridge answers all the while).
--   "terrain" after "clear", BEFORE the roads: the district's ground written again from the layout's W.height (the old
--             streets' lowered beds back to the plain's paving, the new decks' beds lowered, the gardens' grass), only
--             the columns inside the seams; the ground as it was kept first as one TerrainRegion in MXRemoved.DistrictNH
--             ("undo" pastes it back). Tile by tile, yielding.
--   "roads"   the new chains and the three avenues laid again (40_roads.lua "apply" one chain at a time; each waited for).
--   "apply"   AFTER the roads, 60_world "net" / "slip" (and the rural region's "net" again: the trap) and 45_signals for
--             the west: the sidewalk rings (0.8 top, as the city's), the blocks' pavings (courts, yards, car parks with
--             painted bays, the triangular square), the buildings (57_fill's catalogue by L.realBuilding, each turned to
--             its street, no light, in Bowline's colours), the trees, the stop signs at the district's own junctions
--             (city2/45_signals.lua on prefix MXWT_). Owns Map.MXBuildings.DistrictNH (every building: 80_ridewalls.lua's
--             MORE list needs { "MXBuildings", "DistrictNH" }), Map.MXLand.DistrictNH and StopSignsNHT.
--   "check"   read only, after "apply": every new chain laid, nothing of this builder on a deck, no terrain over a new
--             deck, BROADWAY's five new gates over box decks, parts and lights within 1,024 (the most), what stands.
--   "undo"    this builder's folders gone, the new chains' road folders and the three shorter avenues gone, everything
--             in MXRemoved.DistrictNH put back where it stood (the old roads as they were laid), the ground pasted back.
--             Then the layout back (pre/Z1b/layouts/west.lua over layouts/west.lua) and the network: reports/Z1b.md.
-- Nothing here touches 57_fill / 50_sidewalks / 45_signals' folders but by moving children out (undo puts them back).
local C, mode = ...
assert(C.region == "west", "72_district_NH.lua builds Neon Harbor: _G.MX_REGION = \"west\" first")
local MODES = { dry = true, clear = true, terrain = true, roads = true, apply = true, check = true, undo = true }
assert(MODES[mode], "mode: dry | clear | terrain | roads | apply | check | undo")
local W = C.world()
local ZB = assert(W.Z1b, "this west layout has no contract Z1b block: copy layouts/west_z1b.lua over layouts/west.lua first")
local L = C.lib()
local map = C.map
local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
local V3 = Vector3.new
local RGB = Color3.fromRGB
local MAT = Enum.Material
local NAME = "DistrictNH"
local REC = "DistrictNH"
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
local function pts2(flat: { number }): { Vector3 }
	local p = {}
	for i = 1, #flat, 2 do table.insert(p, V3(flat[i], 0, flat[i + 1])) end
	return p
end
local function inPoly(poly: { Vector3 }, x: number, z: number): boolean
	local ins = false
	local n = #poly
	for i = 1, n do
		local a, b = poly[i], poly[i % n + 1]
		if (a.Z > z) ~= (b.Z > z) and x < a.X + (b.X - a.X) * (z - a.Z) / (b.Z - a.Z) then ins = not ins end
	end
	return ins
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
-- the new decks' quads (the layout's own deck rule, W.Z1.deckOf), for the checks
local function newQuads(): { { Vector3 } }
	local q = {}
	local mine = {}
	for _, n in ZB.chains do mine[n] = true end
	for _, ch in W.Chains do
		if mine[ch.name] then
			local _, _, quads = W.Z1.deckOf(ch)
			for _, x in quads do table.insert(q, x) end
		end
	end
	return q
end
local function inQuad(q: { Vector3 }, p: Vector3, margin: number): boolean
	return W.Z1.inQuad(q, p, margin)
end

----------------------------------------------------------------------------------------------------------------------------
-- WHAT GOES: the road folders, the fill buildings, kerb palms, roadside trees, sidewalk pieces inside the seams, whatever
-- of contract Z1 stands inside (its V lane's folders, its swapped-in building at NH_097)
----------------------------------------------------------------------------------------------------------------------------
local AGAIN = { "WAv2", "WAv3", "WAv4" } -- (laid again shorter: their folders go too)
local function plan(): any
	local P = { roads = {}, fill = {}, trees = {}, walks = {}, z1 = {}, other = {} }
	local roads = map:FindFirstChild("Roads")
	for _, n in ZB.gone do
		local f = roads and ((roads:FindFirstChild("MXWest") and roads.MXWest:FindFirstChild(n)) or (roads:FindFirstChild("MXWestZ") and roads.MXWestZ:FindFirstChild(n)))
		if f then table.insert(P.roads, f) end
	end
	for _, n in AGAIN do
		local f = roads and roads:FindFirstChild("MXWest") and roads.MXWest:FindFirstChild(n)
		if f then table.insert(P.roads, f) end
	end
	local bld = map:FindFirstChild("MXBuildings")
	local fill = bld and bld:FindFirstChild("FillNH")
	for _, m in (if fill then fill:GetChildren() else {}) do
		local p = posOf(m)
		if p and inD(p.X, p.Z) then table.insert(P.fill, m) end
	end
	local land = map:FindFirstChild("MXLand")
	for _, fname in { "PalmsNH", "Roadsidewest" } do
		local f = land and land:FindFirstChild(fname)
		for _, t in (if f then f:GetChildren() else {}) do
			local p = posOf(t)
			if p and inD(p.X, p.Z) then table.insert(P.trees, t) end
		end
	end
	local sw = land and land:FindFirstChild("SidewalksNH")
	for _, s in (if sw then sw:GetChildren() else {}) do
		if s:IsA("BasePart") and inD(s.Position.X, s.Position.Z) then table.insert(P.walks, s) end
	end
	for _, f in { bld and bld:FindFirstChild("StructNH"), land and land:FindFirstChild("StructNH") } do
		for _, d in (if f then f:GetChildren() else {}) do
			if d:IsA("Folder") then
				for _, e in d:GetChildren() do
					local p = posOf(e)
					if p and inD(p.X, p.Z) then table.insert(P.z1, e) end
				end
			else
				local p = posOf(d)
				if p and inD(p.X, p.Z) then table.insert(P.z1, d) end
			end
		end
	end
	-- anything else standing inside (listed, never moved): the other folders of MXBuildings / MXLand, one level down
	local known = { FillNH = true, PalmsNH = true, Roadsidewest = true, SidewalksNH = true, StructNH = true, SignalsNH = true, StopSignsNH = true,
		DistrictNH = true, StopSignsNHT = true }
	for _, root in { bld, land } do
		for _, f in (if root then root:GetChildren() else {}) do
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
-- THE CATALOGUE (57_fill.lua's pack: the district stands only its nine) and Bowline's look
----------------------------------------------------------------------------------------------------------------------------
local function proto(name: string): Instance?
	local BL = SS:FindFirstChild("MapProps") and SS.MapProps:FindFirstChild("Buildings")
	if not BL then return nil end
	return (BL:FindFirstChild("Pack") and BL.Pack:FindFirstChild(name)) or (BL:FindFirstChild("Prefab") and BL.Prefab:FindFirstChild(name))
end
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
-- parallel to the kerb, else two triangles (tools/z1b_blocks.py's split_walk, the same cut)
local function walkPiece(q: { Vector3 }, top: number, thick: number, props: any, parent: Instance): number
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

----------------------------------------------------------------------------------------------------------------------------
-- PARTS AND LIGHTS WITHIN 1,024 (flat) of points: the west's part of the workspace binned in cells of 64 once (71's)
----------------------------------------------------------------------------------------------------------------------------
local function densityAt(points: { { any } }): { any }
	local CELL = 64
	local bins = {}
	local k = 0
	local function addAt(pos: Vector3, light: boolean)
		if pos.X < -17000 or pos.X > -8000 or pos.Z < -5600 or pos.Z > 2000 then return end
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
	say("DRY RUN (Bowline, contract Z1b): nothing written")
	say("road folders to move: %s (%s instances; %s of the %s chains that go found, the 3 avenues laid again shorter: %s)", n0(#P.roads), n0(rp),
		n0(#P.roads - #AGAIN), n0(#ZB.gone), table.concat(AGAIN, " "))
	say("fill buildings inside the seams: %s; kerb palms and roadside trees: %s; sidewalk pieces: %s; contract Z1's things inside: %s", n0(#P.fill),
		n0(#P.trees), n0(#P.walks), n0(#P.z1))
	for _, d in P.z1 do say("  Z1 inside: %s", d:GetFullName()) end
	say("other things standing inside (never moved: look at each): %s", n0(#P.other))
	for i, s in P.other do
		if i <= 40 then say("  %s", s) end
	end
	local missing = 0
	for _, b in ZB.buildings do
		if not proto(b[2]) then missing += 1 end
	end
	say("to lay: %s chains (Map.Roads.MXWest), %s sidewalk pieces, %s paving groups, %s bays, %s buildings (%s catalogue models missing), %s trees",
		n0(#ZB.chains), n0(#ZB.walks), n0(#ZB.pavings), n0(#ZB.bays), n0(#ZB.buildings), n0(missing), n0(#ZB.trees))
	local laid = 0
	for _, n in ZB.chains do
		if map.Roads:FindFirstChild("MXWest") and map.Roads.MXWest:FindFirstChild(n) then laid += 1 end
	end
	say("new chains laid already: %s of %s", n0(laid), n0(#ZB.chains))
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------------------------------------------
-- "clear"
----------------------------------------------------------------------------------------------------------------------------
if mode == "clear" then
	local P = plan()
	C.waypoint("Before Bowline clear")
	local k = 0
	for _, list in { P.roads, P.fill, P.trees, P.walks, P.z1 } do
		for _, inst in list do
			C.takeOut(inst, REC)
			k += 1
			breathe(k, 25)
		end
	end
	C.waypoint("Bowline clear")
	say("moved to ServerStorage.MXRemoved.%s: %s road folders, %s fill buildings, %s palms and trees, %s sidewalk pieces, %s of Z1's: %s in all",
		REC, n0(#P.roads), n0(#P.fill), n0(#P.trees), n0(#P.walks), n0(#P.z1), n0(k))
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
local Y0, Y1 = -8, 8 -- (the plain is at -0.2, a deck's bed at -1.4: everything below -4 stays solid, above 4 air)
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
-- "apply"
----------------------------------------------------------------------------------------------------------------------------
if mode == "apply" then
	local P = plan()
	if #P.fill + #P.trees + #P.walks > 0 or #P.roads > #AGAIN then
		return ("not applied: %s fill buildings, %s trees, %s sidewalk pieces, %s old road folders still stand: run \"clear\" first"):format(n0(#P.fill),
			n0(#P.trees), n0(#P.walks), n0(#P.roads))
	end
	local missingRoads = {}
	for _, n in ZB.chains do
		if not (map.Roads:FindFirstChild("MXWest") and map.Roads.MXWest:FindFirstChild(n)) then table.insert(missingRoads, n) end
	end
	if #missingRoads > 0 then return "not applied: the new roads are not laid (\"roads\" first): " .. table.concat(missingRoads, " ") end
	C.waypoint("Before Bowline apply")
	local B = L.folder(L.folder(map, "MXBuildings"), NAME, true)
	local LAND = L.folder(L.folder(map, "MXLand"), NAME, true)
	local fails, notes = {}, {}
	local function try(what: string, f: () -> ())
		local ok, err = pcall(f)
		if not ok then table.insert(fails, what .. ": " .. tostring(err)) end
	end
	local rng = Random.new(72072)
	local TOPW = W.TOP + 0.4 -- (the sidewalks' top, as the city's)
	local PAVE = { Name = "Sidewalk", Material = MAT.Cobblestone, MaterialVariant = L.MV.Path, Color = L.C.Sidewalk, CastShadow = false,
		CanTouch = false, Anchored = true, Tags = { "PerfNoRoadShadow" } }

	-- SIDEWALKS: each block's ring, piece by piece
	local nWalk = 0
	try("sidewalks", function()
		local f = L.folder(LAND, "Sidewalks")
		for i, w in ZB.walks do
			nWalk += walkPiece(pts2(w), TOPW, 2, PAVE, f)
			breathe(i, 40)
		end
	end)

	-- PAVINGS: the courts and yards (warm brick), the car parks (asphalt, painted bays), the square (granite): 0.6 top,
	-- their edges 4 under the sidewalks' inner edge
	local nPave = 0
	try("pavings", function()
		local f = L.folder(LAND, "Pavings")
		local KINDP = {
			court = { Name = "Court", Material = MAT.Brick, Color = RGB(150, 98, 78) },
			yard = { Name = "Yard", Material = MAT.Cobblestone, Color = RGB(160, 128, 104) },
			carpark = { Name = "CarPark", Material = MAT.Asphalt, Color = RGB(58, 60, 64) },
			square = { Name = "Square", Material = MAT.Granite, Color = RGB(196, 182, 160) },
		}
		for i, pv in ZB.pavings do
			local props = table.clone(KINDP[pv.kind] or KINDP.court)
			props.CastShadow = false
			props.CanTouch = false
			props.Tags = { "PerfNoRoadShadow" }
			for _, t in pv.tris do
				local p = pts2(t)
				nPave += tri(p[1], p[2], p[3], W.TOP + 0.2, 1.8, props, f)
			end
			breathe(i, 4)
		end
		-- the car parks' bays: painted on the asphalt (no parts)
		for i, b in ZB.bays do
			L.paintLine(V3(b[1], W.TOP + 0.2, b[2]), V3(b[3], W.TOP + 0.2, b[4]), 0.5, L.C.LineWhite, { up = Vector3.yAxis })
			breathe(i, 50)
		end
	end)

	-- BUILDINGS: each on its lot, its front to its street, standing as 57_fill's (kit.span / foundation), no light
	local kit = C.city2("55_buildings.lua", "kit")
	local stood, notBuilt, lightsOut = 0, {}, 0
	try("buildings", function()
		for i, b in ZB.buildings do
			local id, model, scale, cx, cz, fx, fz, w, d = b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9]
			local pr = proto(model)
			if not pr then
				table.insert(notBuilt, id .. " (" .. model .. " missing)")
				continue
			end
			local f = V3(fx, 0, fz).Unit
			local r = { cx = cx, cz = cz, ux = -f.Z, uz = f.X, hw = w / 2, hd = d / 2 }
			local lo, hi = kit.span(r)
			local rr = Random.new(i * 7919 + 72)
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
			m:SetAttribute("Style", "Bowline")
			m:SetAttribute("Block", b[11])
			m:SetAttribute("MX", true)
			m:SetAttribute("Z1b", id)
			stood += 1
			breathe(i, 4)
		end
	end)

	-- TREES: the gardens', the pocket parks', the square's, the courts' (57_fill's own trees, each on the surface under it)
	local nTree = 0
	try("trees", function()
		local FALL = SS.MapProps:FindFirstChild("Fall")
		local f = L.folder(LAND, "Trees")
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { f, B }
		for i, t in ZB.trees do
			local pr = FALL and FALL:FindFirstChild(t[3])
			if pr then
				local sc = rng:NextNumber(0.95, 1.2)
				local hit = workspace:Raycast(V3(t[1], 14, t[2]), V3(0, -30, 0), params)
				local g = if hit then hit.Position.Y else W.SURF
				local tree = L.place(pr, V3(t[1], g - (L.EMBED[pr.Name] or 0.5) * sc, t[2]), rng:NextNumber(0, math.pi * 2), sc, f)
				local base = L.C.Fall[rng:NextInteger(1, #L.C.Fall)]
				for _, d in tree:GetDescendants() do
					if d:IsA("BasePart") and d.Name == "Foliage" then d.Color = base end
				end
				tree:SetAttribute("MX", true)
				nTree += 1
			end
			breathe(i, 20)
		end
	end)

	-- STOP SIGNS at the district's own junctions (city2/45_signals.lua: what RoadNetwork.approachControl puts under
	-- "stop"; the seam's lights and signs are the west's own 45_signals run, before this)
	local signs = "not run"
	try("stop signs", function()
		signs = tostring(C.city2("45_signals.lua", { root = C.rootName, prefix = ZB.prefix, lights = {}, signals = "SignalsNHT", stops = "StopSignsNHT" }))
	end)
	C.waypoint("Bowline apply")
	say("Bowline: sidewalks %s parts, pavings %s parts, %s bays painted, buildings %s stood (%s lights taken out), %s trees", n0(nWalk), n0(nPave),
		n0(#ZB.bays), n0(stood), n0(lightsOut), n0(nTree))
	for _, s in notBuilt do say("  NOT BUILT %s", s) end
	say("stop signs: %s", signs)
	for _, s in fails do say("FAILED %s", s) end
	for _, s in notes do say("  note %s", s) end
	say("next: add { \"MXBuildings\", \"%s\" } to 80_ridewalls.lua's MORE list, run it; then build/map/breakables.lua (the trees)", NAME)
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
	-- every new chain laid, the three avenues laid shorter
	local laid, parts = 0, 0
	for _, n in ZB.chains do
		local f = map.Roads:FindFirstChild("MXWest") and map.Roads.MXWest:FindFirstChild(n)
		if f then
			laid += 1
			parts += #f:GetChildren()
		else
			flag("chain %s not laid", n)
		end
	end
	say("new chains laid: %s of %s (%s instances)", n0(laid), n0(#ZB.chains), n0(parts))
	-- nothing of this builder on a new deck (a piece's middle inside a deck's quad by 0.5)
	local quads = newQuads()
	local onDeck = 0
	for _, root in { map.MXBuildings:FindFirstChild(NAME), map.MXLand:FindFirstChild(NAME) } do
		for i, d in (if root then root:GetDescendants() else {}) do
			if d:IsA("BasePart") then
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
	local over = 0
	local samples = 0
	local mine = {}
	for _, n in ZB.chains do mine[n] = true end
	for _, ch in W.Chains do
		if mine[ch.name] then
			for i = 2, #ch.pts do
				local a, b = ch.pts[i - 1], ch.pts[i]
				local len = (b - a).Magnitude
				for s = 6, len, 12 do
					local p = a:Lerp(b, s / len)
					local v = T:ReadVoxelChannels(Region3.new(V3(p.X - 2, 0, p.Z - 2), V3(p.X + 2, 4, p.Z + 2)):ExpandToGrid(4), 4, { "SolidOccupancy" })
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
	-- BROADWAY's five new gates: the middle of each WDiagT chain's longest box deck, where the layout says
	for _, g in ZB.gates do
		local f = map.Roads:FindFirstChild("MXWest") and map.Roads.MXWest:FindFirstChild(g[1])
		local best = nil
		for _, d in (if f then f:GetChildren() else {}) do
			if d:IsA("Part") and d.Name == "Deck" and d.Shape == Enum.PartType.Block and (not best or d.Size.Z > best.Size.Z) then best = d end
		end
		if not best then
			flag("%s has no box deck (the quest BROADWAY needs one)", g[1])
		else
			local dd = (flat(best.Position) - V3(g[2], 0, g[3])).Magnitude
			say("gate over %s: its longest box deck %s long at %s from the layout's place", g[1], string.format("%.1f", best.Size.Z), string.format("%.1f", dd))
			if dd > 3 then flag("%s's longest box deck is not where the layout put its gate", g[1]) end
		end
	end
	-- what stands
	local nb, nl = 0, 0
	local b = map.MXBuildings:FindFirstChild(NAME)
	for _, m in (if b then b:GetChildren() else {}) do
		nb += 1
		local _, ls = C.count(m)
		nl += ls or 0
	end
	say("buildings standing: %s of %s (lights in them: %s)", n0(nb), n0(#ZB.buildings), n0(nl))
	if nl > 0 then flag("%s lights in Bowline's buildings", n0(nl)) end
	-- parts and lights within 1,024: a grid over the district and round it, and the spots
	local pts = {}
	for x = -15800, -12000, 200 do
		for z = -3200, 400, 200 do table.insert(pts, { ("(%s, %s)"):format(n0(x), n0(z)), V3(x, 0, z) }) end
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
C.waypoint("Before Bowline undo")
local gone = 0
for _, root in { map:FindFirstChild("MXBuildings"), map:FindFirstChild("MXLand") } do
	local f = root and root:FindFirstChild(NAME)
	if f then
		f:Destroy()
		gone += 1
	end
end
local land = map:FindFirstChild("MXLand")
for _, n in { "StopSignsNHT", "SignalsNHT" } do
	local f = land and land:FindFirstChild(n)
	if f then f:Destroy() end
end
local roadsGone = 0
local mw = map.Roads:FindFirstChild("MXWest")
for _, n in ZB.chains do
	local f = mw and mw:FindFirstChild(n)
	if f then
		f:Destroy()
		roadsGone += 1
	end
end
local rec = SS:FindFirstChild("MXRemoved") and SS.MXRemoved:FindFirstChild(REC)
-- (the three avenues laid shorter go only when their old folders are kept to put back)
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
C.waypoint("Bowline undo")
say("undone: %s folders of this builder gone, %s road folders gone, %s things put back where they stood, the ground pasted back: %s", n0(gone),
	n0(roadsGone), n0(back), tostring(pasted))
say("next (reports/Z1b.md, Undo): pre/Z1b/layouts/west.lua back over layouts/west.lua; 60_world \"net\" / \"slip\" for the west, the rural's \"net\" again; 45_signals for the west; 75_map, then the east's again")
return table.concat(out, "\n")
