-- build/map/uptown.lua: UPTOWN, the new spread-out district north of the East boulevard
-- (user, 2026-10-21: "overall make the city bigger and more spread out between both larger
-- roads and more space between buildings"). RoadNetwork.Uptown lays out the streets
-- (roads.lua builds them with sidewalks and crosswalks): Grand Avenue (x 900, 4 lanes),
-- Uptown North street (z -760, 4 lanes, ends at the Skyway), avenues x 640 / x 1200 and the
-- cross street z -420. This builder fills the blocks between them:
--   * paved block floors, buildings from the City Building Pack / Modular Kit set back 10
--     studs from the sidewalk with 10-24 stud gaps between them (downtown: 1-4)
--   * a plaza (paving, planted trees, benches) on the first block, a surface car park on
--     the east block, a small green on the north-east block
--   * LED street lamps along both sides of every Uptown street (every other one lit), trees
--     in planters on the sidewalk edges, kept clear of the lanes
-- Clears the forest, undergrowth and power poles inside the district first.
-- Owns Map.Uptown. Run after roads.lua and buildings.lua; then ground -> finish -> ambient
-- -> breakables -> bounds -> verify.

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material

local map = L.map()
local up = L.folder(map, "Uptown", true)
local rng = Random.new(1021)
local report = {}
local U = RN.Uptown
local BL = ServerStorage.MapProps:FindFirstChild("Buildings")
assert(BL, "ServerStorage.MapProps.Buildings missing: run build/map/buildings.lua")
local FALL = ServerStorage.MapProps:FindFirstChild("Fall")
assert(FALL, "ServerStorage.MapProps.Fall missing: run build/map/fallprops.lua")

-- street centre lines and their half widths (+ sidewalk)
local XS = { { x = 640, half = 18 + 12 }, { x = 900, half = 26 + 14 }, { x = 1200, half = 18 + 12 } }
local ZS = { { z = -110, half = 26 }, { z = -420, half = 18 + 12 }, { z = -760, half = 26 + 14 } }
local EAST_EDGE = 1468 -- the ring's inner wall ride starts at x 1487
local NORTH_EDGE = -738 -- east blocks stop short of the Skyway's descent

----------------------------------------------------------------------------------------
-- 1. clear the land
----------------------------------------------------------------------------------------
local X0, X1, Z0, Z1 = U.x0 - 40, EAST_EDGE + 4, U.z0 - 50, U.z1 + 10
local cleared = 0
for _, folderName in { "Forest", "Escapes" } do
	local f = map:FindFirstChild(folderName)
	if f then
		for _, m in f:GetDescendants() do
			if (m:IsA("Model") or (m:IsA("BasePart") and m.Parent == f)) and m.Parent then
				local p = if m:IsA("Model") then m:GetPivot().Position else m.Position
				if p.X > X0 and p.X < X1 and p.Z > Z0 and p.Z < Z1 then
					m:Destroy()
					cleared += 1
				end
			end
		end
	end
end
table.insert(report, "cleared " .. cleared .. " forest/escape props from the district")

----------------------------------------------------------------------------------------
-- 2. blocks
----------------------------------------------------------------------------------------
local blocks = {}
local cols = { XS[1], XS[2], XS[3], { x = EAST_EDGE, half = 0 } }
for i = 1, 3 do
	for j = 1, 2 do
		local b = {
			x0 = cols[i].x + cols[i].half + 2, x1 = cols[i + 1].x - cols[i + 1].half - 2,
			z0 = ZS[j + 1].z + ZS[j + 1].half + 2, z1 = ZS[j].z - ZS[j].half - (if j == 1 then 14 else 2),
			i = i, j = j,
		}
		if i == 3 then
			b.x1 = EAST_EDGE
			if j == 2 then
				b.z0 = math.max(b.z0, NORTH_EDGE)
			end
		end
		table.insert(blocks, b)
	end
end

local floors = L.folder(up, "Blocks")
-- the floor reaches 2.5 past the block on every side, under the sidewalks' outer edge: no
-- strip of open ground (with grass blades) between the sidewalk and the block
local function paving(b: any)
	-- top 0.85: just under the sidewalks (0.9) it slips beneath, so the overlap never z-fights
	L.part({ Name = "BlockFloor", Size = V3(b.x1 - b.x0 + 5, 1, b.z1 - b.z0 + 5), CFrame = CF((b.x0 + b.x1) / 2, 0.35, (b.z0 + b.z1) / 2),
		Material = MAT.Concrete, MaterialVariant = L.MV.Path, Color = Color3.fromRGB(120, 118, 114), Parent = floors })
end

-- catalogue (as city.lua): width along the front, depth back from it
local CAT = {}
for _, n in { "building_01", "building_02", "building_03", "building_04", "building_05", "building_07", "building_08", "building_09", "building_12" } do
	if BL.Pack:FindFirstChild(n) then
		table.insert(CAT, { proto = BL.Pack[n], s0 = 0.6, s1 = 0.72, weight = 3 })
	end
end
for _, n in { "A", "B", "C", "E", "F", "G", "M", "H", "I", "J", "K" } do
	if BL.Prefab:FindFirstChild(n) then
		table.insert(CAT, { proto = BL.Prefab[n], s0 = 0.95, s1 = 1.1, weight = 0.8 })
	end
end
local function choose(maxW: number, maxD: number): any?
	local options, total = {}, 0
	for _, c in CAT do
		local s = rng:NextNumber(c.s0, c.s1)
		local w = (c.proto:GetAttribute("Width") :: number) * s
		local d = (c.proto:GetAttribute("Depth") :: number) * s
		local h = (c.proto:GetAttribute("Height") :: number) * s
		if w <= maxW and d <= maxD then
			local wt = c.weight * (if h > 110 then 2.2 else 1) -- uptown leans tall
			table.insert(options, { c = c, s = s, w = w, d = d, h = h, wt = wt })
			total += wt
		end
	end
	if #options == 0 then
		return nil
	end
	local r = rng:NextNumber(0, total)
	for _, o in options do
		r -= o.wt
		if r <= 0 then
			return o
		end
	end
	return options[#options]
end

local bfolder = L.folder(up, "Buildings")
local nBuild, nParts, tallest = 0, 0, 0
local SETBACK = 10
-- one street edge of a block: from a along dir, fronts facing `front`, set back from it
local function fillEdge(a: Vector3, dir: Vector3, length: number, front: Vector3, maxD: number, skip0: number?, skip1: number?): number
	local cursor, deepest = skip0 or 0, 0
	local stop = length - (skip1 or 0)
	while stop - cursor > 30 do
		local o = choose(stop - cursor, maxD - SETBACK)
		if not o then
			break
		end
		local c = a + dir * (cursor + o.w / 2) - front * (SETBACK + o.d / 2)
		local m = L.realBuilding(o.c.proto, V3(c.X, 0.85, c.Z), front, o.s, bfolder, rng)
		nBuild += 1
		nParts += L.count(m)
		tallest = math.max(tallest, o.h)
		deepest = math.max(deepest, o.d + SETBACK)
		cursor += o.w + rng:NextNumber(10, 24)
		L.breathe(2)
	end
	return deepest
end

-- trees in planters / greens (small enough that no crown reaches a lane)
local green = L.folder(up, "Greenery")
local function tree(p: Vector3, scale: number)
	local proto = if rng:NextNumber() < 0.5 then FALL.Tree3 else FALL.Tree1
	L.fallTree(proto, p, rng, scale, green)
end
local function planter(p: Vector3)
	L.part({ Name = "Planter", Size = V3(7, 1.6, 7), CFrame = CF(p.X, 0.9 + 0.8, p.Z), Material = MAT.Concrete, MaterialVariant = L.MV.DarkConcrete, Color = Color3.fromRGB(90, 90, 94), Parent = green })
	L.part({ Name = "PlanterSoil", Size = V3(6, 0.2, 6), CFrame = CF(p.X, 2.45, p.Z), Material = MAT.Ground, Color = C.Dirt, Parent = green, CanCollide = false })
	tree(V3(p.X, 2.5, p.Z), rng:NextNumber(0.42, 0.52))
end

-- bench: a seat and back on two legs, named like the park's benches (breakables.lua tags them)
local function bench(cf: CFrame)
	local m = L.model(green, "Bench")
	L.part({ Name = "Seat", Size = V3(6, 0.4, 1.8), CFrame = cf * CF(0, 1.6, 0), Material = MAT.Wood, Color = Color3.fromRGB(110, 80, 56), Parent = m })
	L.part({ Name = "Back", Size = V3(6, 1.6, 0.3), CFrame = cf * CF(0, 2.6, 0.8), Material = MAT.Wood, Color = Color3.fromRGB(110, 80, 56), Parent = m })
	for _, s in { -1, 1 } do
		L.part({ Name = "Legs", Size = V3(0.4, 1.4, 1.6), CFrame = cf * CF(s * 2.6, 0.7, 0.1), Material = MAT.Metal, Color = C.DarkMetal, Parent = m })
	end
	m.WorldPivot = cf
end

local plazas, lots = 0, 0
for _, b in blocks do
	paving(b)
	local w, d = b.x1 - b.x0, b.z1 - b.z0
	local c = V3((b.x0 + b.x1) / 2, 0, (b.z0 + b.z1) / 2)
	if b.i == 1 and b.j == 1 then
		-- PLAZA block (on the East boulevard, by Grand Avenue): buildings only at the back,
		-- an open square of paving with trees, benches and a low fountain basin in front
		fillEdge(V3(b.x0, 0, b.z0), V3(1, 0, 0), w, V3(0, 0, -1), d * 0.45)
		local sq = { x0 = b.x0 + 12, x1 = b.x1 - 12, z0 = c.Z - 20, z1 = b.z1 - 10 }
		L.part({ Name = "Fountain", Shape = Enum.PartType.Cylinder, Size = V3(2.2, 26, 26), CFrame = CF((sq.x0 + sq.x1) / 2, 1.5, (sq.z0 + sq.z1) / 2) * CFrame.Angles(0, 0, math.pi / 2),
			Material = MAT.Concrete, MaterialVariant = L.MV.DarkConcrete, Color = Color3.fromRGB(96, 96, 100), Parent = green })
		L.part({ Name = "FountainWater", Shape = Enum.PartType.Cylinder, Size = V3(0.2, 23, 23), CFrame = CF((sq.x0 + sq.x1) / 2, 2.55, (sq.z0 + sq.z1) / 2) * CFrame.Angles(0, 0, math.pi / 2),
			Material = MAT.Glass, Color = Color3.fromRGB(46, 70, 84), Transparency = 0.25, Reflectance = 0.15, Parent = green, CanCollide = false })
		for x = sq.x0 + 10, sq.x1 - 10, 36 do
			for _, z in { sq.z0 + 6, sq.z1 - 6 } do
				planter(V3(x, 0, z))
			end
		end
		for x = sq.x0 + 28, sq.x1 - 28, 36 do
			bench(CF(x, 0.9, (sq.z0 + sq.z1) / 2 + 22))
			bench(CF(x, 0.9, (sq.z0 + sq.z1) / 2 - 22) * CFrame.Angles(0, math.pi, 0))
		end
		plazas += 1
	elseif b.i == 3 and b.j == 1 then
		-- CAR PARK on the ring side: asphalt with painted bays, lamps, one building at the back
		fillEdge(V3(b.x1, 0, b.z0), V3(-1, 0, 0), w, V3(0, 0, -1), d * 0.4, 0, w * 0.35)
		local lot = { x0 = b.x0 + 6, x1 = b.x1 - 6, z0 = c.Z - 6, z1 = b.z1 - 6 }
		local slab = L.part({ Name = "CarPark", Size = V3(lot.x1 - lot.x0, 1, lot.z1 - lot.z0), CFrame = CF((lot.x0 + lot.x1) / 2, 0.52, (lot.z0 + lot.z1) / 2),
			Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(82, 82, 84), Parent = floors })
		for _, rowZ in { lot.z0 + 12, lot.z1 - 12 } do
			for x = lot.x0 + 8, lot.x1 - 8, 11 do
				L.paintLine(V3(x, 1.02, rowZ - 9), V3(x, 1.02, rowZ + 9), 0.4, C.LineWhite)
			end
		end
		for x = lot.x0 + 30, lot.x1 - 30, 70 do
			L.lamp(green, V3(x, 1.02, (lot.z0 + lot.z1) / 2), V3(0, 0, 1), { height = 20, arm = 4, color = C.Lamp, light = true, spot = true, range = 55, brightness = 2.2, name = "LotLamp" })
		end
		local _ = slab
		lots += 1
	elseif b.i == 3 and b.j == 2 then
		-- a small green by the Skyway with a few trees, buildings on the avenue side
		local dW = fillEdge(V3(b.x0, 0, b.z1), V3(0, 0, -1), d, V3(-1, 0, 0), w * 0.5)
		for k = 1, 6 do
			tree(V3(rng:NextNumber(b.x0 + dW + 20, b.x1 - 20), 0.9, rng:NextNumber(b.z0 + 20, b.z1 - 20)), rng:NextNumber(0.7, 0.95))
		end
		plazas += 1
	else
		-- ordinary blocks: buildings on the two long street sides, the other two filled
		-- between them, every one set back with gaps
		local dN = fillEdge(V3(b.x0, 0, b.z0), V3(1, 0, 0), w, V3(0, 0, -1), d / 2 - 4)
		local dS = fillEdge(V3(b.x1, 0, b.z1), V3(-1, 0, 0), w, V3(0, 0, 1), d / 2 - 4)
		local z0, z1 = b.z0 + dN + 8, b.z1 - dS - 8
		if z1 - z0 > 40 then
			fillEdge(V3(b.x0, 0, z1), V3(0, 0, -1), z1 - z0, V3(-1, 0, 0), w / 2 - 4)
			fillEdge(V3(b.x1, 0, z0), V3(0, 0, 1), z1 - z0, V3(1, 0, 0), w / 2 - 4)
		end
	end
end
table.insert(report, string.format("blocks %d: %d buildings (%d parts, tallest %d), %d plazas/greens, %d car parks", #blocks, nBuild, nParts, tallest, plazas, lots))

----------------------------------------------------------------------------------------
-- 3. street lamps and sidewalk trees along every Uptown street
----------------------------------------------------------------------------------------
local lampsF = L.folder(up, "StreetLamps")
local nLamps, nTrees = 0, 0
for _, ch in RN.Chains do
	if ch.district == "Uptown" then
		local sw = ch.sidewalk or 12
		for i = 1, #ch.nodes - 1 do
			local a, b = RN.Nodes[ch.nodes[i]], RN.Nodes[ch.nodes[i + 1]]
			local dir = L.flat(b - a)
			local len = dir.Magnitude
			dir = dir.Unit
			local right = dir:Cross(Vector3.yAxis)
			local d = 46
			while d < len - 46 do
				for _, side in { 1, -1 } do
					local p = a + dir * d + right * side * (ch.width / 2 + 1.5)
					L.lamp(lampsF, V3(p.X, 0.9, p.Z), -right * side, { height = 22, arm = 6, color = C.Lamp, light = nLamps % 2 == 0, range = 50, brightness = 1.6, name = "StreetLamp" })
					nLamps += 1
					-- a planter tree half way to the next lamp, on the outer edge of the sidewalk
					local q = a + dir * (d + 23) + right * side * (ch.width / 2 + sw - 3)
					if d + 23 < len - 46 then
						planter(V3(q.X, 0, q.Z))
						nTrees += 1
					end
				end
				d += 50
				L.breathe(6)
			end
		end
	end
end
table.insert(report, string.format("street lamps %d, sidewalk trees %d", nLamps, nTrees))

-- no grass anywhere in the district's ground (it shows between kerbs and floors)
do
	local cap = {}
	for cx = math.floor(X0 / 4), math.floor(X1 / 4) do
		cap[cx] = {}
		for cz = math.floor(Z0 / 4), math.floor(Z1 / 4) do
			cap[cx][cz] = -0.3
		end
	end
	table.insert(report, "district ground de-grassed: " .. L.applyTerrainCaps(cap) .. " columns")
end

L.sanitize(up)
table.insert(report, "Uptown parts " .. L.count(up))
return table.concat(report, "\n")
