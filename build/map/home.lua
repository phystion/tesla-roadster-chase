-- build/map/home.lua: the HOME and UPGRADE districts, either side of the South connector
-- (x = -160) just south of downtown.
--   HOME (east of the road): the home parking lot where players' cars spawn (30 stalls,
--     each a PlayerSpawn part with Area = "Home", facing out of the stall onto the aisle),
--     a neon house sign, a private lane of modern houses and a row of apartment blocks.
--     Stall spawns go in Map.Spawns.Home (escapes.lua keeps that subfolder).
--   UPGRADE (west of the road, opposite the lot): the drive-in tuning shop. A dark metal
--     hall with an open bay facing the road, a lit drive-in pad, and the GarageZone part
--     (tag GarageZone, 24 x 12 x 24, CanCollide false): driving in at heat 0 opens the
--     garage UI (coordinator's code). Its LookVector points out of the bay toward the
--     road (the server puts the car back on the pad facing it).
-- Nothing here is in the RoadNetwork: the lot, apron and lane are private surfaces that
-- join the South connector's edge (x = -142 / -178). terrain.lua keeps snowbanks off this
-- frontage (NOBANK box -360..60 x 410..660).
-- Owns Map.Home, Map.Upgrade and Map.Spawns.Home. Run after npprops.lua.

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material
local FALL = ServerStorage.MapProps.Fall

local map = L.map()
local home = L.folder(map, "Home", true)
local upgrade = L.folder(map, "Upgrade", true)
local homeSpawns = L.folder(map.Spawns, "Home", true)
local rng = Random.new(77)
local report = {}

local ROAD_X = -160
local EAST_EDGE = ROAD_X + 18 -- -142
local WEST_EDGE = ROAD_X - 18 -- -178
local LOT_TOP = 0.36 -- just under the road surface (0.4)

local function slab(name: string, x0: number, x1: number, z0: number, z1: number, top: number, props: { [string]: any }, parent: Instance): BasePart
	local p = table.clone(props)
	p.Name = name
	p.Size = V3(x1 - x0, 1, z1 - z0)
	p.CFrame = CF((x0 + x1) / 2, top - 0.5, (z0 + z1) / 2)
	p.Parent = parent
	return L.part(p)
end
local ASPHALT = { Material = MAT.Asphalt, MaterialVariant = L.MV.Asphalt, Color = C.Asphalt }
local function line(parent: Instance, a: Vector3, b: Vector3, width: number, color: Color3?)
	L.paintLine(a, b, width, color or C.LineWhite) -- painted on the lot surface (no line parts)
end
local function curb(parent: Instance, x0: number, x1: number, z0: number, z1: number)
	local c = L.part({ Name = "Curb", Size = V3(x1 - x0, 0.7, z1 - z0), CFrame = CF((x0 + x1) / 2, LOT_TOP + 0.35, (z0 + z1) / 2), Material = MAT.Concrete, Color = C.Curb, Parent = parent })
	L.snowTop(c, parent, 0.2)
end

----------------------------------------------------------------------------------------
-- HOME: the parking lot (x -142..-20, z 445..595)
----------------------------------------------------------------------------------------
local LX0, LX1, LZ0, LZ1 = EAST_EDGE, -20, 445, 595
do
	local lot = L.model(home, "HomeLot")
	slab("LotSurface", LX0, LX1, LZ0, LZ1, LOT_TOP, ASPHALT, lot)
	-- curb along the road with an entrance and an exit; curbs round the other sides
	curb(lot, LX0, LX0 + 2, LZ0, 470)
	curb(lot, LX0, LX0 + 2, 500, 545)
	curb(lot, LX0, LX0 + 2, 575, LZ1)
	curb(lot, LX0, LX1, LZ0 - 2, LZ0)
	curb(lot, LX0, LX1, LZ1, LZ1 + 2)
	curb(lot, LX1, LX1 + 2, LZ0 - 2, 505)
	curb(lot, LX1, LX1 + 2, 535, LZ1 + 2) -- gap at z 505..535 onto the residential lane
	-- rows of stalls: A (x -112..-92) and C (x -46..-26) face west, B (x -92..-72) faces east
	local ROWS = {
		{ name = "A", x0 = -112, x1 = -92, face = -1 },
		{ name = "B", x0 = -92, x1 = -72, face = 1 },
		{ name = "C", x0 = -46, x1 = -26, face = -1 },
	}
	local SZ0, SZ1, STALL = 462, 578, 11.6
	local n = 0
	for _, r in ROWS do
		local count = math.floor((SZ1 - SZ0) / STALL + 0.5)
		for k = 0, count do
			local z = SZ0 + k * STALL
			line(lot, V3(r.x0, LOT_TOP, z), V3(r.x1, LOT_TOP, z), 0.35)
		end
		for k = 0, count - 1 do
			local z = SZ0 + (k + 0.5) * STALL
			local cx = (r.x0 + r.x1) / 2
			local pos = V3(cx, LOT_TOP + 0.5, z)
			local sp = L.zone({ Name = string.format("Home_%s%02d", r.name, k + 1), Size = V3(8, 1, 14), CFrame = CFrame.lookAt(pos, pos + V3(r.face, 0, 0)), Parent = homeSpawns, Tags = { "PlayerSpawn" } })
			sp:SetAttribute("Area", "Home")
			sp:SetAttribute("Stall", r.name .. (k + 1))
			n += 1
		end
	end
	-- the median between rows A and B (low kerb only: lamp poles there stood within 2 studs of
	-- the stalls' ends, and a car spawned in a stall could end up on one)
	local med = L.part({ Name = "Median", Size = V3(1.6, 0.6, SZ1 - SZ0), CFrame = CF(-92, LOT_TOP + 0.3, (SZ0 + SZ1) / 2), Material = MAT.Concrete, Color = C.Curb, Parent = lot })
	L.snowTop(med, lot)
	-- lot lamps along the west kerb instead (between the entrances), clear of every stall
	for _, z in { 454, 522, 588 } do
		L.lamp(lot, V3(LX0 + 3, LOT_TOP, z), V3(1, 0, 0), { height = 20, arm = 6, color = C.Lamp, light = true, range = 60, brightness = 3, name = "LotLamp" })
	end
	for _, z in { 470, 570 } do
		L.lamp(lot, V3(-24, LOT_TOP, z), V3(-1, 0, 0), { height = 20, arm = 5, color = C.Lamp, light = z == 470, range = 60, brightness = 3, name = "LotLamp" })
	end
	-- the home sign: a neon house outline on a pylon by the entrance
	local sx, sz = EAST_EDGE + 6, 590
	L.part({ Name = "SignPylon", Size = V3(2, 26, 2), CFrame = CF(sx, LOT_TOP + 13, sz), Material = MAT.Metal, Color = C.DarkMetal, Parent = lot })
	local base = CF(sx, LOT_TOP + 30, sz) * CFrame.Angles(0, math.rad(90), 0)
	local glow = C.Lamp
	for _, e in {
		{ CF(0, -3, 0), V3(10, 0.7, 0.7) }, -- floor
		{ CF(-4.65, 0, 0), V3(0.7, 6.5, 0.7) },
		{ CF(4.65, 0, 0), V3(0.7, 6.5, 0.7) },
		{ CF(-2.6, 5.4, 0) * CFrame.Angles(0, 0, math.rad(42)), V3(8.6, 0.7, 0.7) }, -- roof
		{ CF(2.6, 5.4, 0) * CFrame.Angles(0, 0, math.rad(-42)), V3(8.6, 0.7, 0.7) },
		{ CF(0, -1, 0), V3(2.4, 3.6, 0.7) }, -- door
	} do
		L.sign({ Name = "HomeSign", Size = e[2], CFrame = base * e[1], Color = glow, Parent = lot })
	end
	table.insert(report, string.format("HomeLot: %d parts, %d stall spawns (Map.Spawns.Home)", L.count(lot), n))
end

----------------------------------------------------------------------------------------
-- HOME: the private lane east of the lot (z = 520) with modern houses both sides
----------------------------------------------------------------------------------------
do
	local f = L.folder(home, "Residences")
	local LANE_Z, LANE_W = 520, 20
	slab("Lane", LX1, 280, LANE_Z - LANE_W / 2, LANE_Z + LANE_W / 2, LOT_TOP, ASPHALT, f)
	local houses = 0
	for x = 20, 250, 46 do
		for _, side in { -1, 1 } do
			local zc = LANE_Z + side * (LANE_W / 2 + 12 + 14)
			local pos = V3(x + rng:NextNumber(-3, 3), LOT_TOP - 0.1, zc)
			local hcf = CFrame.lookAt(pos, V3(pos.X, pos.Y, LANE_Z))
			local h = L.house(f, hcf, rng)
			houses += 1
			-- driveway from the garage door to the lane
			local gx = (hcf * CF(-(h:GetAttribute("Width") :: number) / 2 + 8, 0, 0)).X
			slab("Driveway", gx - 6, gx + 6, math.min(zc - side * 13, LANE_Z + side * LANE_W / 2), math.max(zc - side * 13, LANE_Z + side * LANE_W / 2), LOT_TOP, ASPHALT, f)
			-- a pine in the yard
			L.fallTree(if rng:NextNumber() < 0.5 then FALL.Tree1 else FALL.Tree3, V3(pos.X + 19, 0, zc + side * 8), rng, rng:NextNumber(0.6, 0.85), f)
		end
		L.lamp(f, V3(x + 23, LOT_TOP, LANE_Z - LANE_W / 2 - 1.5), V3(0, 0, 1), { height = 16, arm = 3, color = C.Lamp, light = (x - 20) % 92 == 0, range = 40, name = "LaneLamp" })
	end
	-- apartment blocks behind the south row
	for i, x in { 20, 120, 240 } do
		-- real-facade apartment blocks (Roblox City Building Pack, buildings.lua)
		local BL = ServerStorage.MapProps.Buildings.Pack
		local proto = ({ BL.building_02, BL.building_03, BL.building_12 })[i]
		local m = L.realBuilding(proto, V3(x, 0, 650), V3(0, 0, -1), 0.45, f, rng)
		m.Name = "Apartments"
	end
	table.insert(report, string.format("Residences: %d houses, 3 apartment blocks, %d parts", houses, L.count(f)))
end

----------------------------------------------------------------------------------------
-- UPGRADE: the drive-in tuning shop, west of the road opposite the lot
----------------------------------------------------------------------------------------
local GARAGE_ZONE_CF
do
	local f = L.model(upgrade, "TuningShop")
	local AX0, AX1, AZ0, AZ1 = -330, WEST_EDGE, 470, 600
	slab("Apron", AX0, AX1, AZ0, AZ1, LOT_TOP, ASPHALT, f)
	curb(f, AX0, AX1, AZ0 - 2, AZ0)
	curb(f, AX0, AX1, AZ1, AZ1 + 2)
	-- the hall: x -322..-232 (90 deep), z 490..580 (90 wide), 24 tall; bay on the east face
	local HX0, HX1, HZ0, HZ1, H = -322, -232, 490, 580, 24
	local BAY_Z0, BAY_Z1, BAY_H = 518, 552, 15
	local wallP = { Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = Color3.fromRGB(34, 36, 40), Parent = f }
	local function box(name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, props: { [string]: any }?): BasePart
		local p = table.clone(props or wallP)
		p.Name = name
		p.Size = V3(x1 - x0, y1 - y0, z1 - z0)
		p.CFrame = CF((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		p.Parent = f
		return L.part(p)
	end
	box("WallBack", HX0, HX0 + 2, 0, H, HZ0, HZ1)
	box("WallNorth", HX0, HX1, 0, H, HZ0, HZ0 + 2)
	box("WallSouth", HX0, HX1, 0, H, HZ1 - 2, HZ1)
	box("FrontLeft", HX1 - 2, HX1, 0, H, HZ0, BAY_Z0)
	box("FrontRight", HX1 - 2, HX1, 0, H, BAY_Z1, HZ1)
	box("Header", HX1 - 2, HX1, BAY_H, H, BAY_Z0, BAY_Z1)
	local roof = box("Roof", HX0 - 1, HX1 + 1, H, H + 1.5, HZ0 - 1, HZ1 + 1, { Material = MAT.Metal, Color = C.DarkMetal })
	L.snowTop(roof, f, 0.5)
	box("Floor", HX0 + 2, HX1, 0, LOT_TOP + 0.02, HZ0 + 2, HZ1 - 2, { Material = MAT.Concrete, MaterialVariant = L.MV.Concrete, Color = Color3.fromRGB(120, 124, 132) })
	-- glazed showroom strip either side of the bay
	for _, z in { { HZ0 + 4, BAY_Z0 - 4 }, { BAY_Z1 + 4, HZ1 - 4 } } do
		L.deco({ Name = "Window", Size = V3(0.3, 9, z[2] - z[1]), CFrame = CF(HX1 + 0.2, 7, (z[1] + z[2]) / 2), Material = MAT.Glass, Color = Color3.fromRGB(40, 48, 58), Reflectance = 0.25, Parent = f })
	end
	-- bay frame: cyan neon portal, red roof stripe
	L.sign({ Name = "BayFrame", Size = V3(0.6, 0.8, BAY_Z1 - BAY_Z0 + 1.6), CFrame = CF(HX1 + 0.3, BAY_H + 0.4, (BAY_Z0 + BAY_Z1) / 2), Color = C.Cyan, Parent = f })
	for _, z in { BAY_Z0 - 0.4, BAY_Z1 + 0.4 } do
		L.sign({ Name = "BayFrame", Size = V3(0.6, BAY_H, 0.8), CFrame = CF(HX1 + 0.3, BAY_H / 2, z), Color = C.Cyan, Parent = f })
	end
	L.sign({ Name = "RoofStripe", Size = V3(0.6, 1, HZ1 - HZ0), CFrame = CF(HX1 + 0.35, H - 1.5, (HZ0 + HZ1) / 2), Color = C.Red, Parent = f })
	-- the wrench sign above the bay (an icon, no text)
	local wc = CF(HX1 + 0.6, BAY_H + 4.6, (BAY_Z0 + BAY_Z1) / 2) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(-30))
	local function wpart(x: number, y: number, sx: number, sy: number, rot: number?)
		L.sign({ Name = "Wrench", Size = V3(sx, sy, 0.5), CFrame = wc * CF(x, y, 0) * CFrame.Angles(0, 0, math.rad(rot or 0)), Color = C.Cyan, Parent = f })
	end
	wpart(0, 0, 9, 1.2) -- handle
	wpart(5.3, 0, 1.2, 4.2) -- open jaw: back of the U
	wpart(6.5, 1.5, 2.4, 1.2) -- upper jaw
	wpart(6.5, -1.5, 2.4, 1.2) -- lower jaw
	wpart(-5.3, 0, 1.2, 3) -- ring end
	wpart(-6.5, 1, 2.4, 1)
	wpart(-6.5, -1, 2.4, 1)
	wpart(-7.7, 0, 1, 3)
	-- lit back wall so the bay reads as open and bright from the road
	L.lens({ Name = "BackGlow", Size = V3(0.3, 10, BAY_Z1 - BAY_Z0 + 10), CFrame = CF(HX0 + 2.2, 6, (BAY_Z0 + BAY_Z1) / 2), Color = C.LampCool, Transparency = 0.25, Parent = f })
	-- inside: ceiling light bars and a lit pad in front of the lift
	for k = -1, 1 do
		local lb = L.lens({ Name = "CeilingLight", Size = V3(50, 0.3, 1.2), CFrame = CF((HX0 + HX1) / 2, BAY_H - 1.5, (BAY_Z0 + BAY_Z1) / 2 + k * 18), Color = C.LampCool, Parent = f })
		if k == 0 then
			local pl = Instance.new("PointLight")
			pl.Range, pl.Brightness, pl.Color, pl.Shadows = 55, 3, C.LampCool, false
			pl.Parent = lb
		end
	end
	-- the drive-in pad: 24 x 24 just inside the bay, outlined in cyan
	local PAD = V3(HX1 - 16, LOT_TOP, (BAY_Z0 + BAY_Z1) / 2)
	L.deco({ Name = "Pad", Size = V3(24, 0.1, 24), CFrame = CF(PAD + V3(0, 0.05, 0)), Material = MAT.SmoothPlastic, Color = Color3.fromRGB(46, 50, 58), Parent = f })
	for _, e in { { V3(0, 0, -12), V3(24, 0.12, 0.6) }, { V3(0, 0, 12), V3(24, 0.12, 0.6) }, { V3(-12, 0, 0), V3(0.6, 0.12, 24) }, { V3(12, 0, 0), V3(0.6, 0.12, 24) } } do
		L.sign({ Name = "PadEdge", Size = e[2], CFrame = CF(PAD + e[1] + V3(0, 0.1, 0)), Color = C.Cyan, Parent = f })
	end
	-- lift posts at the back of the bay
	for _, z in { PAD.Z - 9, PAD.Z + 9 } do
		L.part({ Name = "LiftPost", Size = V3(1.5, 12, 1.5), CFrame = CF(HX0 + 14, 6, z), Material = MAT.Metal, Color = C.Red, Parent = f })
	end
	local zc = PAD + V3(0, 6, 0) -- LookVector out of the bay toward the road
	local zone = L.zone({ Name = "GarageZone", Size = V3(24, 12, 24), CFrame = CFrame.lookAt(zc, zc + V3(1, 0, 0)), Parent = upgrade, CanTouch = true, CanQuery = true, Tags = { "GarageZone" } })
	zone:SetAttribute("Shop", "Tuning")
	GARAGE_ZONE_CF = zone.CFrame
	-- apron floodlights
	for _, z in { AZ0 + 8, AZ1 - 8 } do
		L.lamp(f, V3(-200, LOT_TOP, z), V3(-1, 0, 0), { height = 22, arm = 6, color = C.LampCool, light = true, range = 60, brightness = 1.8, name = "ApronLamp" })
	end
	table.insert(report, string.format("TuningShop: %d parts; GarageZone at (%.0f, %.0f, %.0f) 24x12x24", L.count(f), GARAGE_ZONE_CF.X, GARAGE_ZONE_CF.Y, GARAGE_ZONE_CF.Z))
end

L.sanitize(home)
L.sanitize(upgrade)
table.insert(report, string.format("parts: Home %d, Upgrade %d", L.count(home), L.count(upgrade)))
return table.concat(report, "\n")
