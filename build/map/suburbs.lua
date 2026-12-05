-- build/map/suburbs.lua: the SUBURBS between the ring and the coast (the RoadNetwork
-- streets Maple and Oak, crossed by Elm, Birch and Pine): rows of modern houses (the shared
-- L.house kit) facing the streets, driveways, autumn trees in the yards, a corner shop and
-- a small school with a car park. Street lamps come from forest.lua.
-- Owns Map.Suburbs. Run after fallprops.lua.

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material
local FALL = ServerStorage.MapProps.Fall
local TOP = RN.ROAD_TOP

local map = L.map()
local sub = L.folder(map, "Suburbs", true)
local rng = Random.new(5151)
local report = {}
local N = RN.Nodes
local ASPHALT = { Material = MAT.Asphalt, MaterialVariant = L.MV.Asphalt, Color = C.Asphalt }

-- cross streets (x) and the ends of the east-west streets; houses keep 44 studs from them
local CROSS_X = { N.SB_1.X, N.M1.X, N.M2.X, N.M3.X }
local function nearCross(x: number, d: number): boolean
	for _, cx in CROSS_X do
		if math.abs(x - cx) < d then
			return true
		end
	end
	return false
end

local houses, trees = 0, 0
local housesF = L.folder(sub, "Houses")
-- one row: along z = streetZ, houses on `side` (-1 north, +1 south), facing the street
local function row(streetZ: number, side: number)
	local x = N.M3.X + 30
	while x < N.SB_1.X - 30 do
		local reserved = (side == 1 and streetZ == N.O1.Z and math.abs(x - (N.O1.X + N.O2.X) / 2) < 100) -- school
			or (side == -1 and streetZ == N.M1.Z and x > N.SB_1.X - 110) -- corner shop
		if not nearCross(x, 44) and not reserved then
			local zc = streetZ + side * (18 + 10 + 14)
			local pos = V3(x + rng:NextNumber(-2, 2), TOP - 0.3, zc)
			local hcf = CFrame.lookAt(pos, V3(pos.X, pos.Y, streetZ))
			local h = L.house(housesF, hcf, rng)
			houses += 1
			local gx = (hcf * CF(-(h:GetAttribute("Width") :: number) / 2 + 8, 0, 0)).X
			local z0, z1 = streetZ + side * 18, zc - side * 13
			L.part({ Name = "Driveway", Size = V3(12, 1, math.abs(z1 - z0)), CFrame = CF(gx, TOP - 0.55, (z0 + z1) / 2), Material = MAT.Concrete, MaterialVariant = L.MV.Path, Color = C.Sidewalk, Parent = housesF })
			-- a yard tree beside the house and one behind it
			local tx = (hcf * CF((h:GetAttribute("Width") :: number) / 2 + 8, 0, 0)).X
			L.fallTree(if rng:NextNumber() < 0.6 then FALL.Tree1 else FALL.Tree3, V3(tx, -0.6, zc + side * 4), rng, rng:NextNumber(0.75, 1.05), housesF)
			if rng:NextNumber() < 0.6 then
				L.fallTree(FALL.Tree1, V3(pos.X + rng:NextNumber(-8, 8), -0.6, zc + side * 30), rng, rng:NextNumber(0.9, 1.2), housesF)
				trees += 1
			end
			trees += 1
			x += 48
		else
			x += 12
		end
		L.breathe(10)
	end
end
row(N.M1.Z, -1) -- Maple, north side
row(N.M1.Z, 1) -- Maple, south side
row(N.O1.Z, -1) -- Oak, north side
row(N.O1.Z, 1) -- Oak, south side

-- the school (between Elm and Birch, south of Oak) with a car park
do
	local f = L.model(sub, "School")
	local x = (N.O1.X + N.O2.X) / 2
	local z = N.O1.Z + 18 + 10 + 60
	L.building(f, CFrame.lookAt(V3(x, 0, z + 40), V3(x, 0, N.O1.Z)), 150, 40, 24, rng, { style = "block", lit = 0.3, name = "School" })
	L.part({ Name = "CarPark", Size = V3(150, 1, 46), CFrame = CF(x, TOP - 0.55, N.O1.Z + 18 + 24), Material = MAT.Asphalt, MaterialVariant = L.MV.Asphalt, Color = C.Asphalt, Parent = f })
	for k = -6, 6 do
		L.paintPart(L.deco({ Name = "Stall", Size = V3(0.4, 0.06, 16), CFrame = CF(x + k * 11, TOP + 0.02, N.O1.Z + 18 + 30), Material = MAT.SmoothPlastic, Color = C.LineWhite, Parent = f })) -- painted, no part
	end
	for _, dx in { -60, 60 } do
		L.lamp(f, V3(x + dx, TOP, N.O1.Z + 18 + 44), V3(0, 0, -1), { height = 18, arm = 4, color = C.Lamp, light = true, range = 50, name = "CarParkLamp" })
	end
end

-- a corner shop at Maple and the Beach road
do
	local f = L.model(sub, "CornerShop")
	local pos = V3(N.SB_1.X - 18 - 8 - 20, 0, N.SB_1.Z - 18 - 8 - 16)
	L.building(f, CFrame.lookAt(pos, V3(pos.X, 0, N.SB_1.Z)), 40, 30, 14, rng, { style = "block", lit = 0.6, name = "CornerShop" })
end

-- trees between the rows (behind the back gardens) and along Elm/Birch/Pine
local strip = L.folder(sub, "Trees")
for _, x in { N.M1.X, N.M2.X, N.M3.X } do
	for z = N.M1.Z + 60, N.O1.Z - 60, 34 do
		for _, s in { -1, 1 } do
			if rng:NextNumber() < 0.8 then
				L.fallTree(if rng:NextNumber() < 0.5 then FALL.Tree1 else FALL.Tree3, V3(x + s * (18 + 14 + rng:NextNumber(0, 6)), -0.6, z + rng:NextNumber(-6, 6)), rng, rng:NextNumber(0.9, 1.3), strip)
				trees += 1
			end
		end
	end
end

L.sanitize(sub)
table.insert(report, string.format("Suburbs: %d houses, %d trees, school, corner shop, %d parts", houses, trees, L.count(sub)))
return table.concat(report, "\n")
