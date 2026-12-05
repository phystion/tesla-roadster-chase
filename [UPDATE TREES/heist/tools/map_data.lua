-- MAP data builder: makes UI/MapData (the ground layer of the minimap and the world map) from the map in EDIT mode,
-- where the whole map exists (the client streams, so the HUD can't scan it). Reads only; changes nothing in Studio.
-- Run through execute_luau in heist.rbxl (it refuses any other place):
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/map_data.lua", true))()({ post = "http://127.0.0.1:58799/MapData.luau" })
-- It returns a summary and POSTs the generated module source to opts.post (tools/map_recv.py: `python -I map_recv.py`
-- listens on 127.0.0.1:58799 and writes tools/recv/<name>; the
-- file then goes to heist/src/StarterPlayer/StarterPlayerScripts/UI/MapData.luau and is pushed with tools/push.lua).
-- Without opts.post it returns the source itself.
-- Layers (rects are { cx, cz, w, h, rot }: studs; rot = GUI rotation in degrees, clockwise on a north-up map):
--   water      the sea (axis strips + thin caps along the shoreline, so the coast is a clean polyline), the river,
--              ponds (parts named *Water*)
--   sand       the beach band north of the shoreline (same strips + caps on the sand's north edge)
--   forest     where the pines stand thick (pines per 128-stud cell, merged into rects)
--   park       parks (Downtown.Park)
--   urban      plazas, lots, quays and decks at ground level (flat parts; road decks are left to RoadNetwork)
--   buildings  building footprints (models' and parts' boxes, small ones dropped)
--   structures stunt structures (StuntPark, CityStunts)
--   paths      { kind, w, pts = { x, z, x, z, ... } } (the boardwalk)
--   shore      the shoreline polyline { x, z, ... } (an edge line)
--   districts  marker anchors { x, z } per district (+ label words)
--   stunts     the first gate of every stunt (StuntGate tag, Order 1) { x, z }
-- The roads are not here: the map draws them from Shared/RoadNetwork at run time. Nothing under workspace.Map.Missions
-- (WORLD's sky decks, course pads, the fire tower, the lighthouse deck, the helipad) is read: those places reach the
-- map as MapMarkers (MISSION), not as footprints.
local HS = game:GetService("HttpService")
local CS = game:GetService("CollectionService")
local T = workspace.Terrain

local SEA_LAYER = { -8, -4 } -- y cells fully under the sea surface (SeaLevel -3)
local SIMPLIFY = 3 -- studs: Douglas-Peucker tolerance of the shoreline / sand edge
local FOREST_CELL = 128
local FOREST_MIN = 4 -- pines per cell (128 x 128) to count as forest

local function r1(v: number): number
	return math.floor(v * 10 + 0.5) / 10
end
local function r0(v: number): number
	return math.floor(v + 0.5)
end

-- Douglas-Peucker on a list of {x, z}
local function simplify(pts: { { number } }, tol: number): { { number } }
	if #pts <= 2 then
		return pts
	end
	local keep = table.create(#pts, false)
	keep[1], keep[#pts] = true, true
	local stack = { { 1, #pts } }
	while #stack > 0 do
		local seg = table.remove(stack)
		local a, b = seg[1], seg[2]
		local ax, az, bx, bz = pts[a][1], pts[a][2], pts[b][1], pts[b][2]
		local dx, dz = bx - ax, bz - az
		local len = math.sqrt(dx * dx + dz * dz)
		local worst, wi = -1, -1
		for i = a + 1, b - 1 do
			local px, pz = pts[i][1] - ax, pts[i][2] - az
			local d = if len > 1e-6 then math.abs(px * dz - pz * dx) / len else math.sqrt(px * px + pz * pz)
			if d > worst then
				worst, wi = d, i
			end
		end
		if worst > tol then
			keep[wi] = true
			table.insert(stack, { a, wi })
			table.insert(stack, { wi, b })
		end
	end
	local out = {}
	for i, p in pts do
		if keep[i] then
			table.insert(out, p)
		end
	end
	return out
end

-- A polyline edge z(x) over [x0, x1] with water (or sand) on its +z side, down to zDeep: axis strips from the
-- lower end of each segment to zDeep, plus a thin cap whose top edge lies on the segment. No gaps, a clean edge.
local function stripsAndCaps(line: { { number } }, zDeep: number, out: { any })
	for i = 1, #line - 1 do
		local ax, az, bx, bz = line[i][1], line[i][2], line[i + 1][1], line[i + 1][2]
		local zs = math.max(az, bz)
		if zDeep - zs > 0.5 then
			table.insert(out, { r1((ax + bx) / 2), r1((zs + zDeep) / 2 + 0.5), r1(bx - ax + 1), r1(zDeep - zs + 1), 0 })
		end
		local dz = math.abs(bz - az)
		if dz > 0.3 then
			local dx = bx - ax
			local len = math.sqrt(dx * dx + (bz - az) ^ 2)
			local th = dz * dx / len + 2 -- the slope triangle's height, measured square to the segment, + overlap
			local nx, nz = -(bz - az) / len, dx / len -- normal toward +z (the water side)
			if nz < 0 then
				nx, nz = -nx, -nz
			end
			local cx, cz = (ax + bx) / 2 + nx * th / 2, (az + bz) / 2 + nz * th / 2
			table.insert(out, { r1(cx), r1(cz), r1(len + 2), r1(th), r1(math.deg(math.atan2(bz - az, dx))) })
		end
	end
end

-- Greedy rects over a boolean grid: cells[ix][iz] = true; cell = studs; origin x0, z0. -> { {cx, cz, w, h, 0} }
local function gridRects(cells: { [number]: { [number]: boolean } }, nx: number, nz: number, cell: number, x0: number, z0: number): { any }
	local used: { [number]: boolean } = {}
	local out = {}
	for iz = 1, nz do
		local ix = 1
		while ix <= nx do
			local key = ix * 65536 + iz
			if cells[ix] and cells[ix][iz] and not used[key] then
				local ex = ix
				while ex + 1 <= nx and cells[ex + 1] and cells[ex + 1][iz] and not used[(ex + 1) * 65536 + iz] do
					ex += 1
				end
				local ez = iz
				local grow = true
				while grow and ez + 1 <= nz do
					for k = ix, ex do
						if not (cells[k] and cells[k][ez + 1]) or used[k * 65536 + ez + 1] then
							grow = false
							break
						end
					end
					if grow then
						ez += 1
					end
				end
				for k = ix, ex do
					for m = iz, ez do
						used[k * 65536 + m] = true
					end
				end
				local w, h = (ex - ix + 1) * cell, (ez - iz + 1) * cell
				table.insert(out, { r1(x0 + (ix - 1) * cell + w / 2), r1(z0 + (iz - 1) * cell + h / 2), w, h, 0 })
				ix = ex + 1
			else
				ix += 1
			end
		end
	end
	return out
end

-- A part's or box's footprint on the map: { cx, cz, w, h, rot } with rot in [-45, 45)
local function footprint(cf: CFrame, size: Vector3): { number }?
	local up = cf.UpVector
	if math.abs(up.Y) < 0.95 then
		-- tilted: its world box instead
		local rv, uv, lv = cf.RightVector, cf.UpVector, cf.LookVector
		local hx = math.abs(rv.X) * size.X / 2 + math.abs(uv.X) * size.Y / 2 + math.abs(lv.X) * size.Z / 2
		local hz = math.abs(rv.Z) * size.X / 2 + math.abs(uv.Z) * size.Y / 2 + math.abs(lv.Z) * size.Z / 2
		return { r1(cf.Position.X), r1(cf.Position.Z), r1(hx * 2), r1(hz * 2), 0 }
	end
	local rv = cf.RightVector
	local rot = math.deg(math.atan2(rv.Z, rv.X))
	local w, h = size.X, size.Z
	-- fold the turn into [-45, 45): a quarter turn swaps the sides
	while rot >= 45 do
		rot -= 90
		w, h = h, w
	end
	while rot < -45 do
		rot += 90
		w, h = h, w
	end
	if math.abs(rot) < 0.05 then
		rot = 0
	end
	return { r1(cf.Position.X), r1(cf.Position.Z), r1(w), r1(h), r1(rot) }
end

local function boxOf(inst: Instance): (CFrame?, Vector3?)
	if inst:IsA("BasePart") then
		return inst.CFrame, inst.Size
	elseif inst:IsA("Model") then
		local ok, cf, size = pcall(function()
			return inst:GetBoundingBox()
		end)
		if ok then
			return cf, size
		end
	end
	return nil, nil
end

local SKIP_NAME = { "Tree", "Bush", "Lamp", "Bench", "Sign", "Bollard", "Pole", "Light", "Planter", "Fountain", "Flag", "Hydrant", "Mast", "Rail", "Post", "Curb", "Driveway", "Lane", "Motes", "Mist" }
local function skipName(n: string): boolean
	for _, s in SKIP_NAME do
		if string.find(n, s, 1, true) then
			return true
		end
	end
	return false
end

local function find(path: string): Instance?
	local cur: Instance? = workspace:FindFirstChild("Map")
	for _, n in string.split(path, ".") do
		cur = cur and cur:FindFirstChild(n)
	end
	return cur
end

return function(opts: any?): string
	assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "map data refused: not heist.rbxl")
	local o = opts or {}
	local t0 = os.clock()
	local map = workspace:FindFirstChild("Map")
	assert(map, "no workspace.Map")
	local wmin, wmax = map:GetAttribute("WorldMin"), map:GetAttribute("WorldMax")
	assert(typeof(wmin) == "Vector3" and typeof(wmax) == "Vector3", "Map WorldMin / WorldMax missing")
	local X0, X1, Z0, Z1 = wmin.X, wmax.X, wmin.Z, wmax.Z
	local data: any = {
		water = {}, sand = {}, forest = {}, park = {}, urban = {}, buildings = {}, structures = {}, paths = {},
		shore = {}, districts = {}, stunts = {},
	}
	local notes = {}

	------------------------------------------------------------------------------------------------------------
	-- Sea: the first water cell of every 4-stud column in the layer under the sea surface
	local gx0, gz0 = math.floor(X0 / 4) * 4, math.floor(Z0 / 4) * 4
	local nx, nz = math.ceil((X1 - gx0) / 4), math.ceil((Z1 - gz0) / 4)
	local first: { [number]: number } = {}
	local STRIP = 256
	for sx = 0, nx - 1, STRIP do
		local ex = math.min(nx, sx + STRIP)
		local reg = Region3.new(Vector3.new(gx0 + sx * 4, SEA_LAYER[1], gz0), Vector3.new(gx0 + ex * 4, SEA_LAYER[2], gz0 + nz * 4)):ExpandToGrid(4)
		local mats = T:ReadVoxels(reg, 4)
		local size = mats.Size
		for i = 1, size.X do
			local col = mats[i][1]
			for k = 1, size.Z do
				if col[k] == Enum.Material.Water then
					first[sx + i] = k
					break
				end
			end
		end
	end
	local shore: { { number } } = {}
	local zMaxShore = -math.huge
	-- the voxel edge is a 4-stud staircase: smooth it (a running mean over 9 columns) before simplifying, or every
	-- step would survive Douglas-Peucker
	local raw: { [number]: number } = {}
	for i = 1, nx do
		local k = first[i]
		if k then
			raw[i] = gz0 + (k - 1) * 4
		end
	end
	for i = 1, nx do
		if raw[i] then
			local sum, n = 0, 0
			for j = i - 4, i + 4 do
				if raw[j] then
					sum += raw[j]
					n += 1
				end
			end
			local z = sum / n
			table.insert(shore, { gx0 + (i - 1) * 4, z })
			zMaxShore = math.max(zMaxShore, z)
		end
	end
	if #shore > 0 then
		-- the last column's far edge too, so the coast reaches the world's edge
		table.insert(shore, { shore[#shore][1] + 4, shore[#shore][2] })
		local line = simplify(shore, SIMPLIFY)
		for _, p in line do
			table.insert(data.shore, r1(p[1]))
			table.insert(data.shore, r1(p[2]))
		end
		local zDeep = zMaxShore + 1
		stripsAndCaps(line, zDeep, data.water)
		table.insert(data.water, 1, { r1((line[1][1] + line[#line][1]) / 2), r1((zDeep + Z1) / 2), r1(line[#line][1] - line[1][1] + 2), r1(Z1 - zDeep + 2), 0 })
		table.insert(notes, string.format("sea: shore %d columns -> %d points, water rects %d", #shore, #line, #data.water))

		-------------------------------------------------------------------------------------------------------
		-- Sand: the beach. In the sea layer the sand runs north from the water's edge (after a cell or two of
		-- sea-floor grass); its north end is the beach's north edge.
		local sandN: { { number } } = {}
		for sx = 0, nx - 1, STRIP do
			local ex = math.min(nx, sx + STRIP)
			local reg = Region3.new(Vector3.new(gx0 + sx * 4, SEA_LAYER[1], gz0), Vector3.new(gx0 + ex * 4, SEA_LAYER[2], gz0 + nz * 4)):ExpandToGrid(4)
			local mats = T:ReadVoxels(reg, 4)
			local size = mats.Size
			for i = 1, size.X do
				local k0 = first[sx + i]
				if k0 then
					local col = mats[i][1]
					local k = k0 - 1
					local skipped = 0
					while k >= 1 and col[k] ~= Enum.Material.Sand and skipped < 3 do
						k -= 1
						skipped += 1
					end
					local top = k
					while k >= 1 and col[k] == Enum.Material.Sand do
						k -= 1
					end
					if top - k >= 3 then
						table.insert(sandN, { gx0 + (sx + i - 1) * 4, gz0 + k * 4 })
					end
				end
			end
		end
		-- smooth like the shore
		do
			local sm = {}
			for i, p in sandN do
				local sum, n = 0, 0
				for j = i - 4, i + 4 do
					local q = sandN[j]
					if q and math.abs(q[1] - p[1]) <= 18 then
						sum += q[2]
						n += 1
					end
				end
				sm[i] = { p[1], sum / n }
			end
			sandN = sm
		end
		if #sandN > 0 then
			-- runs of neighbouring columns only
			local runs, cur = {}, { sandN[1] }
			for i = 2, #sandN do
				if sandN[i][1] - sandN[i - 1][1] > 4.5 then
					table.insert(runs, cur)
					cur = {}
				end
				table.insert(cur, sandN[i])
			end
			table.insert(runs, cur)
			local nRect = 0
			for _, run in runs do
				if #run >= 6 then
					table.insert(run, { run[#run][1] + 4, run[#run][2] })
					local line2 = simplify(run, SIMPLIFY)
					local before = #data.sand
					stripsAndCaps(line2, zDeep + 2, data.sand)
					nRect += #data.sand - before
				end
			end
			table.insert(notes, string.format("sand: %d columns in %d runs -> %d rects", #sandN, #runs, nRect))
		end
	end

	-- Other water (the river under the west viaduct, lakes): any water below the sea layer north of the sea
	-- (the sea's own deep water is skipped: only cells well north of that column's shore), 8-stud cells merged
	do
		local cells: { [number]: { [number]: boolean } } = {}
		local cnx, cnz = math.ceil((X1 - gx0) / 8), math.ceil((zMaxShore - gz0) / 8)
		local found = 0
		for sx = 0, nx - 1, 128 do
			local ex = math.min(nx, sx + 128)
			for y = -64, SEA_LAYER[1] - 4, 4 do
				local reg = Region3.new(Vector3.new(gx0 + sx * 4, y, gz0), Vector3.new(gx0 + ex * 4, y + 4, gz0 + cnz * 8)):ExpandToGrid(4)
				local ok, mats = pcall(function()
					return T:ReadVoxels(reg, 4)
				end)
				if ok then
					local size = mats.Size
					for i = 1, size.X do
						local col = mats[i][1]
						local shoreZ = raw[sx + i] or math.huge
						for k = 1, size.Z do
							if col[k] == Enum.Material.Water and gz0 + (k - 1) * 4 < shoreZ - 12 then
								local cx, cz = (sx + i - 1) // 2 + 1, (k - 1) // 2 + 1
								cells[cx] = cells[cx] or {}
								if not cells[cx][cz] then
									cells[cx][cz] = true
									found += 1
								end
							end
						end
					end
				end
			end
		end
		if found > 0 then
			local rects = gridRects(cells, cnx, cnz, 8, gx0, gz0)
			for _, r in rects do
				table.insert(data.water, r)
			end
			table.insert(notes, string.format("inland water: %d cells -> %d rects", found, #rects))
		end
	end

	-- Ponds and fountains: parts named *Water* (not WORLD's mission builds under Map.Missions)
	local missions = map:FindFirstChild("Missions")
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and string.find(d.Name, "Water", 1, true) and d.Size.X >= 10 and d.Size.Z >= 10
			and not (missions and d:IsDescendantOf(missions)) then
			local fp = footprint(d.CFrame, d.Size)
			if fp then
				table.insert(data.water, fp)
			end
		end
	end

	------------------------------------------------------------------------------------------------------------
	-- Forest: pines per cell
	local pines = find("Forest.Pines")
	if pines then
		local cnt: { [number]: { [number]: number } } = {}
		local fnx, fnz = math.ceil((X1 - X0) / FOREST_CELL), math.ceil((Z1 - Z0) / FOREST_CELL)
		for _, c in pines:GetChildren() do
			local cf = boxOf(c)
			if cf then
				local ix, iz = math.floor((cf.Position.X - X0) / FOREST_CELL) + 1, math.floor((cf.Position.Z - Z0) / FOREST_CELL) + 1
				if ix >= 1 and ix <= fnx and iz >= 1 and iz <= fnz then
					cnt[ix] = cnt[ix] or {}
					cnt[ix][iz] = (cnt[ix][iz] or 0) + 1
				end
			end
		end
		-- a soft round canopy per thick cell, centred on its trees, sized by how many stand there
		local sums: { [number]: { [number]: { number } } } = {}
		for _, c in pines:GetChildren() do
			local cf = boxOf(c)
			if cf then
				local ix, iz = math.floor((cf.Position.X - X0) / FOREST_CELL) + 1, math.floor((cf.Position.Z - Z0) / FOREST_CELL) + 1
				sums[ix] = sums[ix] or {}
				local s = sums[ix][iz] or { 0, 0 }
				sums[ix][iz] = s
				s[1] += cf.Position.X
				s[2] += cf.Position.Z
			end
		end
		local n = 0
		for ix, col in cnt do
			for iz, v in col do
				if v >= FOREST_MIN then
					local s = sums[ix][iz]
					local d = math.min(FOREST_CELL * 1.9, 46 * math.sqrt(v))
					table.insert(data.forest, { r1(s[1] / v), r1(s[2] / v), r0(d), r0(d), 0 })
					n += 1
				end
			end
		end
		table.insert(notes, string.format("forest: %d pines, %d cells >= %d -> %d canopies", #pines:GetChildren(), n, FOREST_MIN, #data.forest))
	end

	-- Parks: the box of the park's ground-level parts
	local park = find("Downtown.Park")
	if park then
		local lo, hi = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
		for _, d in park:GetDescendants() do
			if d:IsA("BasePart") and d.Position.Y < 4 then
				local hx, hz = d.Size.X / 2, d.Size.Z / 2
				lo = Vector2.new(math.min(lo.X, d.Position.X - hx), math.min(lo.Y, d.Position.Z - hz))
				hi = Vector2.new(math.max(hi.X, d.Position.X + hx), math.max(hi.Y, d.Position.Z + hz))
			end
		end
		if hi.X > lo.X then
			table.insert(data.park, { r1((lo.X + hi.X) / 2), r1((lo.Y + hi.Y) / 2), r1(hi.X - lo.X), r1(hi.Y - lo.Y), 0 })
		end
	end

	------------------------------------------------------------------------------------------------------------
	-- Ground-level flat parts: plazas, lots, quays, decks (not road decks: RoadNetwork draws those)
	local SKIP_TOP = { Roads = true, Ambient = true, Forest = true, StreetFurniture = true, Bounds = true, EdgeWall = true, EdgeWallNorth = true, EdgeBlock = true, Spawns = true, StuntGates = true, Hideouts = true, Props = true, Missions = true }
	local boardwalk: { BasePart } = {}
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			local top = d:GetFullName()
			local rel = string.match(top, "Workspace%.Map%.([^%.]+)")
			if rel and not SKIP_TOP[rel] then
				local cf, s = d.CFrame, d.Size
				local ty = cf.Position.Y + s.Y / 2
				local deck = string.find(d.Name, "Deck", 1, true) ~= nil and ty < 14 -- raised decks too (the pier)
				if math.abs(cf.UpVector.Y) > 0.98 and s.Y <= 4 and ty > -2 and (ty < 3 or deck) and math.min(s.X, s.Z) >= 12 and s.X * s.Z >= 500
					and not string.find(d.Name, "Water", 1, true) then
					if string.find(top, "Coast.Boardwalk", 1, true) then
						table.insert(boardwalk, d)
					elseif string.find(top, "Downtown.Park", 1, true) then
						-- the park is its own layer
					else
						local fp = footprint(cf, s)
						if fp then
							table.insert(data.urban, fp)
						end
					end
				end
			end
		end
	end
	table.insert(notes, string.format("urban flat parts: %d", #data.urban))

	-- The boardwalk: its deck pieces as one path
	if #boardwalk > 0 then
		table.sort(boardwalk, function(a, b)
			return a.Position.X < b.Position.X
		end)
		local widths = {}
		local pts = {}
		for _, d in boardwalk do
			table.insert(widths, math.min(d.Size.X, d.Size.Z))
			table.insert(pts, { d.Position.X, d.Position.Z })
		end
		table.sort(widths)
		local w = widths[math.max(1, #widths // 2)]
		local runs, cur = {}, { pts[1] }
		for i = 2, #pts do
			if pts[i][1] - pts[i - 1][1] > 80 then
				table.insert(runs, cur)
				cur = {}
			end
			table.insert(cur, pts[i])
		end
		table.insert(runs, cur)
		for _, run in runs do
			if #run >= 2 then
				local line = simplify(run, 4)
				local flat = {}
				for _, p in line do
					table.insert(flat, r1(p[1]))
					table.insert(flat, r1(p[2]))
				end
				table.insert(data.paths, { kind = "boardwalk", w = r0(w), pts = flat })
			end
		end
		table.insert(notes, string.format("boardwalk: %d decks -> %d paths, %d wide", #boardwalk, #data.paths, w))
	end

	------------------------------------------------------------------------------------------------------------
	-- Buildings: footprints of the models / tall parts in these folders (a sparse group is split into its children)
	local BUILDINGS = {
		"Downtown.Buildings", "Downtown.PoliceHQ", "Downtown.ParkingGarage", "Downtown.Alley", "Uptown.Buildings",
		"Suburbs.Houses", "Suburbs.School", "Suburbs.CornerShop", "Home.Residences", "Coast.Beachfront", "Coast.Harbour",
		"Coast.Pier", "Industrial.Warehouses", "Industrial.Tanks", "Industrial.Containers", "Industrial.Gantry",
		"Venue.Showroom", "Upgrade.TuningShop", "Escapes.CarWash",
	}
	-- (CityStunts' strips run along the highways' edges, under the road casing: left out)
	local STRUCTURES = { "StuntPark.Loop", "StuntPark.WallRideTunnel", "StuntPark.HalfPipe", "StuntPark.Bowl", "StuntPark.Ramps", "Forest.RavineJump" }
	local function collect(inst: Instance, out: { any }, depth: number, minH: number)
		if skipName(inst.Name) then
			return
		end
		local cf, size = boxOf(inst)
		if not cf or not size then
			if inst:IsA("Folder") then
				for _, c in inst:GetChildren() do
					collect(c, out, depth, minH)
				end
			end
			return
		end
		local area = size.X * size.Z
		if inst:IsA("Model") and depth < 3 then
			-- a group of separate buildings: split it when its parts cover little of its box
			local kids = inst:GetChildren()
			local sum, n = 0, 0
			for _, c in kids do
				local ccf, cs = boxOf(c)
				if ccf and cs and (c:IsA("Model") or cs.Y >= minH) then
					sum += cs.X * cs.Z
					n += 1
				end
			end
			if n >= 2 and area > 0 and sum / area < 0.45 and area > 12000 then
				for _, c in kids do
					collect(c, out, depth + 1, minH)
				end
				return
			end
		end
		if size.Y < minH or math.min(size.X, size.Z) < 8 or area < 200 then
			return
		end
		local fp = footprint(cf, size)
		if fp then
			table.insert(out, fp)
		end
	end
	for _, path in BUILDINGS do
		local f = find(path)
		if f then
			if f:IsA("Folder") then
				for _, c in f:GetChildren() do
					collect(c, data.buildings, 0, 7)
				end
			else
				collect(f, data.buildings, 0, 7)
			end
		end
	end
	for _, path in STRUCTURES do
		local f = find(path)
		if f then
			if path == "StuntPark.Ramps" then
				for _, c in f:GetChildren() do
					collect(c, data.structures, 3, 2)
				end
			else
				collect(f, data.structures, 3, 2) -- the whole structure, never split
			end
		end
	end
	table.insert(notes, string.format("buildings %d, structures %d", #data.buildings, #data.structures))

	------------------------------------------------------------------------------------------------------------
	-- District marker anchors: data first (tags / attributes / folder boxes), then the hand picks below where a
	-- folder's box centre means nothing (Forest covers the whole world, Coast is a 4,600-stud strip).
	local function avgTag(tag: string, attr: string?, value: any): Vector3?
		local sum, n = Vector3.zero, 0
		for _, inst in CS:GetTagged(tag) do
			if inst:IsDescendantOf(workspace) and (not attr or inst:GetAttribute(attr) == value) then
				local cf = boxOf(inst)
				if cf then
					sum += cf.Position
					n += 1
				end
			end
		end
		return if n > 0 then sum / n else nil
	end
	local function boxCentre(path: string): Vector3?
		local f = find(path)
		if not f then
			return nil
		end
		local lo, hi = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, 0, -math.huge)
		local n = 0
		for _, d in f:GetDescendants() do
			if d:IsA("BasePart") then
				local p = d.Position
				lo = Vector3.new(math.min(lo.X, p.X), 0, math.min(lo.Z, p.Z))
				hi = Vector3.new(math.max(hi.X, p.X), 0, math.max(hi.Z, p.Z))
				n += 1
			end
		end
		return if n > 0 then (lo + hi) / 2 else nil
	end
	local venue = map:GetAttribute("VenueCenter")
	local anchors: { [string]: Vector3? } = {
		Home = avgTag("PlayerSpawn", "Area", "Home"),
		Garage = avgTag("GarageZone"),
		Downtown = boxCentre("Downtown.Buildings"),
		Uptown = boxCentre("Uptown.Buildings"),
		StuntPark = boxCentre("StuntPark"),
		Industrial = boxCentre("Industrial"),
		Coast = boxCentre("Coast.Harbour"),
		Forest = boxCentre("Forest.RavineJump"),
		Venue = if typeof(venue) == "Vector3" then venue else boxCentre("Venue"),
		Suburbs = boxCentre("Suburbs.Houses"),
	}
	-- hand picks (studs), kept clear of the people's spots in DESIGN.md (the Downtown park gazebo, the tuning shop)
	local PICK: { [string]: Vector3 } = o.picks or {
		Downtown = Vector3.new(-160, 0, -235), -- a block west of the park, clear of spot_park / spot_alley / spot_parking
		Forest = Vector3.new(-1350, 0, -700), -- the thick woods north-west of the ring
		Coast = Vector3.new(1250, 0, 2290), -- the middle of the beach front
	}
	for name, p in PICK do
		anchors[name] = p
	end
	for name, p in anchors do
		if p then
			data.districts[name] = { r0(p.X), r0(p.Z) }
		else
			table.insert(notes, "no anchor for " .. name)
		end
	end

	-- Stunts: the first gate of each
	for _, g in CS:GetTagged("StuntGate") do
		if g:IsDescendantOf(map) and not (missions and g:IsDescendantOf(missions)) then
			local order = g:GetAttribute("Order")
			if order == nil or order == 1 then
				local cf = boxOf(g)
				if cf then
					table.insert(data.stunts, { r0(cf.Position.X), r0(cf.Position.Z) })
				end
			end
		end
	end

	------------------------------------------------------------------------------------------------------------
	-- Write the module
	local function rects(list: { any }): string
		local rows = {}
		for _, r in list do
			table.insert(rows, string.format("{%s,%s,%s,%s,%s}", r[1], r[2], r[3], r[4], r[5]))
		end
		return "{" .. table.concat(rows, ",") .. "}"
	end
	local function nums(list: { number }): string
		local p = {}
		for _, v in list do
			table.insert(p, tostring(v))
		end
		return "{" .. table.concat(p, ",") .. "}"
	end
	local lines = {
		"--!strict",
		"-- MapData (heist, MAP): GENERATED by tools/map_data.lua from heist.rbxl in edit mode (" .. os.date("!%Y-%m-%d %H:%M") .. "Z). Do not hand-edit:",
		"-- re-run the tool after the map changes. The ground layer of UI/Minimap and UI/WorldMap (drawn by UI/MapLayers);",
		"-- the roads come from Shared/RoadNetwork at run time. Rects are { cx, cz, w, h, rot } in studs, rot = GUI",
		"-- rotation in degrees (clockwise on the north-up map: x right, z down). Pure data: nothing happens on require.",
		"return {",
		string.format("\tbounds = { %s, %s, %s, %s },", X0, Z0, X1, Z1),
	}
	for _, key in { "water", "sand", "forest", "park", "urban", "buildings", "structures" } do
		table.insert(lines, string.format("\t%s = %s,", key, rects(data[key])))
	end
	local paths = {}
	for _, p in data.paths do
		table.insert(paths, string.format("{kind=%q,w=%s,pts=%s}", p.kind, p.w, nums(p.pts)))
	end
	table.insert(lines, "\tpaths = {" .. table.concat(paths, ",") .. "},")
	table.insert(lines, "\tshore = " .. nums(data.shore) .. ",")
	local ds = {}
	local names = {}
	for name in data.districts do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local d = data.districts[name]
		table.insert(ds, string.format("%s={%s,%s}", name, d[1], d[2]))
	end
	table.insert(lines, "\tdistricts = {" .. table.concat(ds, ",") .. "},")
	local st = {}
	for _, s in data.stunts do
		table.insert(st, string.format("{%s,%s}", s[1], s[2]))
	end
	table.insert(lines, "\tstunts = {" .. table.concat(st, ",") .. "},")
	table.insert(lines, "}")
	local src = table.concat(lines, "\n") .. "\n"
	local summary = {}
	local total = 0
	for _, key in { "water", "sand", "forest", "park", "urban", "buildings", "structures" } do
		table.insert(summary, key .. " " .. #data[key])
		total += #data[key]
	end
	table.insert(notes, 1, string.format("MapData: %s (%d rects), paths %d, shore pts %d, districts %d, stunts %d, %d bytes, %.2fs",
		table.concat(summary, ", "), total, #data.paths, #data.shore // 2, #names, #data.stunts, #src, os.clock() - t0))
	if o.post then
		local ok, res = pcall(function()
			return HS:PostAsync(o.post, src, Enum.HttpContentType.TextPlain)
		end)
		table.insert(notes, "post: " .. tostring(ok) .. " " .. tostring(res))
		return table.concat(notes, "\n")
	end
	return table.concat(notes, "\n") .. "\n" .. src
end
