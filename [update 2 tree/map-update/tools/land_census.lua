-- map-update/tools/land_census.lua: READ ONLY. The countryside's numbers, old land against new land, measured the same way:
--   * trees (Models named Tree1 / Tree3 with a Trunk) by how far they stand from the nearest road edge: a belt
--     (within 80 studs of a road outside the city) per 1,000 studs of road, and the open country beyond, per
--     1,000 x 1,000 studs
--   * the terrain's top material on a 32-stud grid (land only: no water), as shares
-- Old land = inside the old slab (x -2800..4000, z -2400..3600) outside the city boxes; new land = the rest, inside
-- the new bounds. Returns text; _G.MU_Census = the numbers.
local G = ...
local RN = G.roads()
local W = G.load("build/world.lua", G)
local XP = RN.Expansion
local N = RN.Nodes
local map = workspace.Map

-- the built-up boxes (OUR_MAP.md section 4): not countryside
local CITY = {
	{ -600, 600, -700, 520 }, -- Downtown + venue
	{ -200, 320, 420, 700 }, -- Home
	{ -700, -280, -1060, -460 }, -- Industrial
	{ 380, 1580, -1300, -90 }, -- Uptown + SkyPark
	{ 560, 1560, -90, 1040 }, -- StuntPark
	{ -980, -150, 1440, 1960 }, -- Suburbs
	{ -1700, 3050, 1990, 2800 }, -- Coast strip
	{ 150, 1450, -3750, -2850 }, -- Northgate's lots (kept empty for the town)
}
local function inCity(x: number, z: number): boolean
	for _, b in CITY do
		if x > b[1] and x < b[2] and z > b[3] and z < b[4] then
			return true
		end
	end
	return false
end
local WB = RN.WorldBounds
local function region(x: number, z: number): string?
	if inCity(x, z) then
		return nil
	end
	if W.inOld(x, z) then
		return "old"
	end
	if x > WB.min.X and x < WB.max.X and z > WB.min.Z and z < WB.max.Z then
		return "new"
	end
	return nil
end

-- roads: every edge with a deck on the ground, as segments in a 128-stud grid
local grid = {}
local roadLen = { old = 0, new = 0 }
for i, e in RN.Edges do
	local a, b = N[e.a], N[e.b]
	local which = if i < XP.FirstEdge then "old" else "new"
	local mid = (a + b) / 2
	if region(mid.X, mid.Z) and e.deck ~= "tunnel" then
		roadLen[which] += (b - a).Magnitude
	end
	local x0, x1 = math.floor((math.min(a.X, b.X) - 150) / 128), math.floor((math.max(a.X, b.X) + 150) / 128)
	local z0, z1 = math.floor((math.min(a.Z, b.Z) - 150) / 128), math.floor((math.max(a.Z, b.Z) + 150) / 128)
	for cx = x0, x1 do
		for cz = z0, z1 do
			local k = cx * 4096 + cz
			grid[k] = grid[k] or {}
			table.insert(grid[k], { a.X, a.Z, b.X, b.Z, e.width / 2 })
		end
	end
end
local function roadDist(x: number, z: number): number
	local best = 150
	for _, s in grid[math.floor(x / 128) * 4096 + math.floor(z / 128)] or {} do
		local vx, vz = s[3] - s[1], s[4] - s[2]
		local t = math.clamp(((x - s[1]) * vx + (z - s[2]) * vz) / (vx * vx + vz * vz), 0, 1)
		local d = math.sqrt((x - s[1] - vx * t) ^ 2 + (z - s[2] - vz * t) ^ 2) - s[5]
		if d < best then
			best = d
		end
	end
	return best
end

-- trees
local trees = { old = { belt = 0, open = 0, kinds = {}, scale = 0, n = 0 }, new = { belt = 0, open = 0, kinds = {}, scale = 0, n = 0 } }
for _, m in map:GetDescendants() do
	if m:IsA("Model") and (m.Name == "Tree1" or m.Name == "Tree3") and m:FindFirstChild("Trunk") then
		local p = m:GetPivot().Position
		local r = region(p.X, p.Z)
		if r then
			local t = trees[r]
			if roadDist(p.X, p.Z) < 80 then
				t.belt += 1
			else
				t.open += 1
			end
			t.kinds[m.Name] = (t.kinds[m.Name] or 0) + 1
			t.scale += m:GetScale()
			t.n += 1
		end
	end
end

-- land: material shares and areas on a 32-stud grid
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
params.IgnoreWater = false
local STEP = 32
local land = { old = { n = 0, open = 0, mats = {} }, new = { n = 0, open = 0, mats = {} } }
local count = 0
for x = WB.min.X + STEP / 2, WB.max.X, STEP do
	for z = WB.min.Z + STEP / 2, WB.max.Z, STEP do
		local r = region(x, z)
		if r then
			local hit = workspace:Raycast(Vector3.new(x, 900, z), Vector3.new(0, -1100, 0), params)
			if hit and hit.Material ~= Enum.Material.Water then
				local l = land[r]
				l.n += 1
				l.mats[hit.Material.Name] = (l.mats[hit.Material.Name] or 0) + 1
				if roadDist(x, z) >= 80 then
					l.open += 1
				end
			end
		end
	end
	count += 1
	if count % 12 == 0 then
		task.wait()
	end
end

local out = {}
local cell = STEP * STEP / 1e6 -- one sample in units of 1,000 x 1,000 studs
for _, r in { "old", "new" } do
	local t, l = trees[r], land[r]
	local area, openArea = l.n * cell, l.open * cell
	local shares = {}
	for name, n in l.mats do
		table.insert(shares, { name, n / l.n * 100 })
	end
	table.sort(shares, function(a, b)
		return a[2] > b[2]
	end)
	local s = {}
	for _, sh in shares do
		table.insert(s, string.format("%s %.1f%%", sh[1], sh[2]))
	end
	table.insert(out, string.format("%s countryside: land %.1f (x 1,000 x 1,000 studs), of it %.1f further than 80 from a road; roads %.0f studs", string.upper(r), area, openArea, roadLen[r]))
	table.insert(out, string.format("  trees %d (Tree1 %d, Tree3 %d; mean scale %.2f): %.0f per 1,000 x 1,000 overall; belt (within 80 of a road) %d = %.1f per 1,000 studs of road; open country %d = %.0f per 1,000 x 1,000",
		t.n, t.kinds.Tree1 or 0, t.kinds.Tree3 or 0, if t.n > 0 then t.scale / t.n else 0, t.n / math.max(area, 0.001), t.belt, t.belt / math.max(roadLen[r], 1) * 1000, t.open, t.open / math.max(openArea, 0.001)))
	table.insert(out, "  terrain top material: " .. table.concat(s, ", "))
end
_G.MU_Census = { trees = trees, land = land, roadLen = roadLen }
return table.concat(out, "\n")
