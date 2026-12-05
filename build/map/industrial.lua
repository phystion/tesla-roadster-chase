-- build/map/industrial.lua: the INDUSTRIAL district (fall: no snow; lit parts tagged by finish.lua), a freight yard east of the railway
-- and the rail service road (x = -520), north-west of downtown (x -504..-300,
-- z -1040..-480): warehouses with lit loading docks, stacked shipping containers, fuel
-- tanks, a gantry crane and sodium floodlights. Two gates open onto the service road
-- (z -640 and -900); the yard is a private paved surface, not in the RoadNetwork.
-- Owns Map.Industrial. Run after materials.lua.

local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material

local map = L.map()
local ind = L.folder(map, "Industrial", true)
local rng = Random.new(1313)
local report = {}

local X0, X1, Z0, Z1 = -505, -300, -1040, -480
local TOPY = 0.36
L.part({ Name = "Yard", Size = V3(X1 - X0, 1, Z1 - Z0), CFrame = CF((X0 + X1) / 2, TOPY - 0.5, (Z0 + Z1) / 2), Material = MAT.Concrete, MaterialVariant = L.MV.OldConcrete, Color = Color3.fromRGB(92, 94, 100), Parent = ind })

-- jersey barriers along the service road, open at the two gates
local SODIUM = L.C.Lamp -- white LED floodlights (was sodium orange)
local function barrier(z0: number, z1: number)
	local b = L.part({ Name = "Barrier", Size = V3(2, 3, z1 - z0), CFrame = CF(X0 + 2, TOPY + 1.5, (z0 + z1) / 2), Material = MAT.Concrete, Color = C.Barrier, Parent = ind })
	L.snowTop(b, ind, 0.3)
end
barrier(Z0, -915)
barrier(-885, -655)
barrier(-625, Z1)
for _, z in { -640, -900 } do
	for _, s in { -1, 1 } do
		L.lens({ Name = "GateLight", Shape = Enum.PartType.Ball, Size = V3(1.2, 1.2, 1.2), CFrame = CF(X0 + 2, TOPY + 3.8, z + s * 15.5), Color = SODIUM, Parent = ind })
	end
end

-- warehouses: long corrugated sheds with lit roller doors facing the yard (west)
local sheds = L.folder(ind, "Warehouses")
for i, w in { { -350, -560, 90 }, { -350, -700, 90 }, { -350, -980, 110 } } do
	local x, z, len = w[1], w[2], w[3]
	local m = L.model(sheds, "Warehouse")
	local body = L.part({ Name = "Body", Size = V3(80, 22, len), CFrame = CF(x, 11, z), Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = ({ Color3.fromRGB(52, 56, 62), Color3.fromRGB(70, 66, 60), Color3.fromRGB(44, 50, 58) })[i], Parent = m })
	L.tag(body, "RideWall") -- the car can drive on its walls (ridewalls.lua stores the faces)
	local roof = L.part({ Name = "Roof", Size = V3(82, 1.2, len + 2), CFrame = CF(x, 22.6, z), Material = MAT.Metal, Color = C.DarkMetal, Parent = m })
	L.snowTop(roof, m, 0.6)
	local doors = math.floor(len / 22)
	for k = 0, doors - 1 do
		local dz = z - len / 2 + (k + 0.5) * len / doors
		local lit = rng:NextNumber() < 0.6
		L.deco({ Name = if lit then "DockLit" else "Door", Size = V3(0.3, 12, 14), CFrame = CF(x - 40.2, 6, dz), Material = if lit then MAT.SmoothPlastic else MAT.Metal,
			Color = if lit then SODIUM else Color3.fromRGB(80, 82, 88), Transparency = if lit then 0.45 else 0, Parent = m })
		L.lens({ Name = "DockLamp", Size = V3(1, 0.5, 2), CFrame = CF(x - 40.8, 13.5, dz), Color = SODIUM, Parent = m })
	end
	L.lens({ Name = "RoofLine", Size = V3(0.4, 0.5, len), CFrame = CF(x - 40.3, 21, z), Color = L.C.Lamp, Transparency = 0.3, Parent = m })
	-- two roof stacks; ambient.lua puts a slow smoke plume on each
	for _, s in { -1, 1 } do
		L.part({ Name = "Stack", Shape = Enum.PartType.Cylinder, Size = V3(9, 2.6, 2.6), CFrame = CF(x + 22, 23.2 + 4.5, z + s * len / 4) * CFrame.Angles(0, 0, math.pi / 2),
			Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = Color3.fromRGB(96, 92, 88), Parent = m })
	end
	local _ = body
end

-- shipping containers in stacks (1-3 high), muted colours
local boxes = L.folder(ind, "Containers")
local COLS = { Color3.fromRGB(122, 44, 38), Color3.fromRGB(36, 70, 110), Color3.fromRGB(46, 92, 64), Color3.fromRGB(150, 98, 40), Color3.fromRGB(90, 92, 98), Color3.fromRGB(110, 40, 60) }
local nBoxes = 0
for row = 0, 3 do
	for col = 0, 5 do
		local x = -470 + row * 11
		local z = -860 + col * 26
		if not (row == 3 and col % 2 == 1) then
			local stack = rng:NextInteger(1, 3)
			for k = 0, stack - 1 do
				local c = L.part({ Name = "Container", Size = V3(8.4, 8.6, 24), CFrame = CF(x, TOPY + 4.3 + k * 8.6, z) * CFrame.Angles(0, math.rad(rng:NextNumber(-1.5, 1.5)), 0),
					Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = COLS[rng:NextInteger(1, #COLS)], Parent = boxes })
				if k == stack - 1 then
					L.snowTop(c, boxes, 0.4)
				end
				nBoxes += 1
			end
		end
	end
end

-- gantry crane over the containers
do
	local m = L.model(ind, "Gantry")
	for _, z in { -880, -720 } do
		for _, x in { -482, -424 } do
			L.part({ Name = "Leg", Size = V3(2.4, 40, 2.4), CFrame = CF(x, 20, z), Material = MAT.Metal, Color = Color3.fromRGB(200, 150, 40), Parent = m })
		end
		L.part({ Name = "Sill", Size = V3(62, 3, 3), CFrame = CF(-453, 40, z), Material = MAT.Metal, Color = Color3.fromRGB(200, 150, 40), Parent = m })
	end
	local beam = L.part({ Name = "Girder", Size = V3(4, 4, 168), CFrame = CF(-453, 43.5, -800), Material = MAT.Metal, Color = Color3.fromRGB(200, 150, 40), Parent = m })
	L.snowTop(beam, m)
	L.part({ Name = "Trolley", Size = V3(10, 5, 8), CFrame = CF(-453, 39, -780), Material = MAT.Metal, Color = C.DarkMetal, Parent = m })
	for _, z in { -884, -716 } do
		L.sign({ Name = "Beacon", Shape = Enum.PartType.Ball, Size = V3(1.6, 1.6, 1.6), CFrame = CF(-453, 46.5, z), Color = C.Red, Parent = m })
	end
end

-- fuel tanks with snowy domes
do
	local m = L.model(ind, "Tanks")
	for i, p in { { -440, -1000 }, { -470, -1015 }, { -440, -580 } } do
		local r, h = 13 + i, 22
		L.part({ Name = "Tank", Shape = Enum.PartType.Cylinder, Size = V3(h, r * 2, r * 2), CFrame = CF(p[1], h / 2, p[2]) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.Metal, MaterialVariant = L.MV.ShinyMetal, Color = Color3.fromRGB(180, 184, 190), Parent = m })
		L.deco({ Name = "Dome", Shape = Enum.PartType.Cylinder, Size = V3(1.2, r * 2 + 0.4, r * 2 + 0.4), CFrame = CF(p[1], h + 0.6, p[2]) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.Metal, Color = Color3.fromRGB(150, 154, 160), Parent = m, CastShadow = true })
		L.deco({ Name = "Band", Shape = Enum.PartType.Cylinder, Size = V3(1.5, r * 2 + 0.3, r * 2 + 0.3), CFrame = CF(p[1], h * 0.7, p[2]) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.Metal, Color = C.Red, Parent = m })
	end
end

-- sodium floodlights
for k, p in { { -490, -1020 }, { -490, -770 }, { -490, -500 }, { -320, -640 }, { -320, -840 } } do
	L.lamp(ind, V3(p[1], TOPY, p[2]), if p[1] < -400 then V3(1, 0, 0) else V3(-1, 0, 0), { height = 30, arm = 4, color = SODIUM, light = k % 2 == 1, range = 70, brightness = 1.8, name = "Floodlight" })
end

L.sanitize(ind)
table.insert(report, string.format("Industrial: %d parts (3 warehouses, %d containers, crane, 3 tanks)", L.count(ind), nBoxes))
return table.concat(report, "\n")
