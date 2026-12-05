-- build/map/escapes.lua: escape features, hideout zones and spawn points.
--   Map.Escapes: the car wash (east connector), train-track crossings with breakable gate
--                arms, breakable fences/crates/barrels opening shortcuts (alley, park paths,
--                canyon jump road), cones around the drawbridge.
--   Map.Hideouts: zone parts tagged Hideout (CarWash, ParkingGarage, Underpass).
--   Map.Spawns:   PlayerSpawn (incl. IntroExit) and PoliceSpawn parts; CFrames from
--                 RoadNetwork.edgeFrame so every spawn sits on a lane facing along the road.
--                 Every PlayerSpawn has an Area attribute (Venue, Downtown, Stunt, Forest,
--                 Highway); the Home lot stalls are home.lua's (Map.Spawns.Home, Area Home).
-- Breakables are single parts (no collision, queryable, touchable): the client flings them.

local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material
local TOP = RN.ROAD_TOP

local map = L.map()
local esc = L.folder(map, "Escapes", true)
local hide = L.folder(map, "Hideouts", true)
local spawns = L.folder(map, "Spawns")
for _, c in spawns:GetChildren() do
	if c.Name ~= "Home" then -- Map.Spawns.Home belongs to home.lua
		c:Destroy()
	end
end
local report = {}

local function breakable(props: { [string]: any }): BasePart
	props.CanCollide = false
	props.CanQuery = true
	props.CanTouch = true
	props.Tags = { "Breakable" }
	return L.part(props)
end
local function hideout(name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number)
	local z = L.zone({ Name = name, Size = V3(x1 - x0, y1 - y0, z1 - z0), CFrame = CF((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), Parent = hide, CanTouch = true, CanQuery = true, Tags = { "Hideout" } })
	z:SetAttribute("Kind", name)
	return z
end

----------------------------------------------------------------------------------------
-- Car wash on a lot south of the east connector (E_CW, x 470..610)
----------------------------------------------------------------------------------------
do
	local f = L.model(esc, "CarWash")
	L.part({ Name = "Lot", Size = V3(140, 1, 52), CFrame = CF(540, 0.3 - 0.5, -66), Material = MAT.Asphalt, MaterialVariant = L.MV.Asphalt, Color = C.Asphalt, Parent = f })
	local washLight = L.lens({ Name = "WashLight", Size = V3(50, 0.3, 1), CFrame = CF(540, 15, -66), Color = C.LampCool, Parent = f })
	local pl = Instance.new("PointLight")
	pl.Range, pl.Brightness, pl.Color, pl.Shadows = 30, 1.4, C.LampCool, false
	pl.Parent = washLight
	local X0, X1, ZN, ZS, H = 505, 575, -81, -51, 16
	L.part({ Name = "WallN", Size = V3(X1 - X0, H, 2), CFrame = CF((X0 + X1) / 2, H / 2, ZN + 1), Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = C.Stucco[3], Parent = f })
	L.part({ Name = "WallS", Size = V3(X1 - X0, H, 2), CFrame = CF((X0 + X1) / 2, H / 2, ZS - 1), Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = C.Stucco[3], Parent = f })
	L.snowTop(L.part({ Name = "Roof", Size = V3(X1 - X0 + 4, 2, ZS - ZN + 4), CFrame = CF((X0 + X1) / 2, H + 1, (ZN + ZS) / 2), Material = MAT.Metal, Color = C.DarkMetal, Parent = f }), f, 0.5)
	for _, x in { X0, X1 } do
		L.sign({ Name = "Portal", Size = V3(1, 1.2, ZS - ZN + 4), CFrame = CF(x, H - 0.5, (ZN + ZS) / 2), Color = C.Cyan, Parent = f })
	end
	L.sign({ Name = "Stripe", Size = V3(X1 - X0, 1.5, 0.6), CFrame = CF((X0 + X1) / 2, H - 3, ZS + 0.3), Color = C.LampCool, Transparency = 0.2, Parent = f })
	-- brush rollers (deco)
	for i, x in { 520, 540, 560 } do
		for _, z in { ZN + 4, ZS - 4 } do
			L.deco({ Name = "Brush", Shape = Enum.PartType.Cylinder, Size = V3(H - 4, 5, 5), CFrame = CF(x, H / 2, z) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.Fabric, Color = if i % 2 == 0 then C.Red else Color3.fromRGB(60, 120, 220), Parent = f })
		end
	end
	hideout("CarWash", X0, X1, 0, H, ZN + 2, ZS - 2)
end

hideout("ParkingGarage", 140, 270, 0, 34, -320, -150)
do
	local o = RN.Overpass
	hideout("Underpass", o.riseTo, o.fallFrom, 0, RN.OVERPASS_HEIGHT - 2.4, RN.RingBounds.N - 36, RN.RingBounds.N + 36)
end

----------------------------------------------------------------------------------------
-- Train-track crossings (x = -560) on the west connector and the desert road
----------------------------------------------------------------------------------------
do
	local f = L.model(esc, "RailCrossings")
	for _, c in { { z = -110, w = 36 }, { z = 140, w = 36 }, { z = 800, w = 28 } } do -- West, West 3, desert road
		for _, s in { -1, 1 } do
			-- posts (solid, off the road) with red lamps (TrainController flashes them while a train is near)
			local px = -560 + s * 12
			local pz = c.z + s * (c.w / 2 + 3)
			L.part({ Name = "Post", Size = V3(1.2, 10, 1.2), CFrame = CF(px, 5, pz), Material = MAT.Metal, Color = C.LineWhite, Parent = f })
			for _, dx in { -1.4, 1.4 } do
				L.sign({ Name = "Lamp", Shape = Enum.PartType.Ball, Size = V3(1.4, 1.4, 1.4), CFrame = CF(px + dx, 9, pz), Color = C.Red, Parent = f })
			end
			-- (2026-11-21, the train: no GateArm props any more. The arms are drawn by each client, Controllers/TrainController
			-- with Shared/TrainConfig.Gates: up until a train comes, then down. The six old parts are in ServerStorage.TrainRemoved.GateArms.)
		end
		-- crossbuck boards (deco)
		L.deco({ Name = "Crossbuck", Size = V3(0.3, 1, 7), CFrame = CF(-574, 12, c.z - c.w / 2 - 3) * CFrame.Angles(math.rad(35), 0, 0), Material = MAT.SmoothPlastic, Color = C.LineWhite, Parent = f })
	end
end

----------------------------------------------------------------------------------------
-- Breakable shortcuts
----------------------------------------------------------------------------------------
do
	local f = L.model(esc, "Breakables")
	local wood = Color3.fromRGB(150, 108, 74)
	local function fence(x: number, z: number, width: number, alongX: boolean, name: string)
		local p = breakable({
			Name = name, Size = if alongX then V3(width, 5, 0.8) else V3(0.8, 5, width),
			CFrame = CF(x, TOP + 2.5, z), Material = MAT.Wood, Color = wood, Parent = f,
		})
		p:SetAttribute("Kind", "Fence")
		return p
	end
	local function crate(x: number, z: number, s: number)
		local p = breakable({ Name = "Crate", Size = V3(s, s, s), CFrame = CF(x, TOP + s / 2, z) * CFrame.Angles(0, math.rad((x * 7 + z) % 40), 0), Material = MAT.WoodPlanks, Color = wood, Parent = f })
		p:SetAttribute("Kind", "Crate")
	end
	local function barrel(x: number, z: number)
		local p = breakable({ Name = "Barrel", Shape = Enum.PartType.Cylinder, Size = V3(3.4, 2.4, 2.4), CFrame = CF(x, TOP + 1.7, z) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.SmoothPlastic, Color = Color3.fromRGB(240, 110, 40), Parent = f })
		p:SetAttribute("Kind", "Cone")
	end
	-- alley: fences at both mouths, crates and bins inside
	fence(290, -331, 16, true, "AlleyFence")
	fence(290, -139, 16, true, "AlleyFence")
	crate(285, -300, 4)
	crate(294, -262, 5)
	crate(286, -205, 4)
	crate(293, -170, 4)
	-- park paths through the central block: fences at the path ends
	fence(-30, -86, 8, true, "ParkGate")
	fence(-30, 116, 8, true, "ParkGate")
	fence(-131, -60, 8, false, "ParkGate")
	fence(71, -60, 8, false, "ParkGate")
	-- canyon jump road: ranch fence and barrels at its start
	fence(-1060, -84, 28, true, "RanchGate")
	for k = -2, 2 do
		barrel(-1060 + k * 5, -70)
	end
	-- barrels lining the drawbridge approaches (outer lanes, not across the jump line)
	for _, z in { 0, 20, 40, 260, 280, 300 } do
		barrel(RN.RingBounds.W - 30, z)
		barrel(RN.RingBounds.W + 30, z)
	end
	-- stunt park entrance barrels
	for k = 0, 5 do
		barrel(660 + k * 6, -50)
	end
	table.insert(report, "Breakables: " .. #f:GetChildren())
end

----------------------------------------------------------------------------------------
-- Spawns: on lanes via RoadNetwork.edgeFrame(edge, t, lane)
----------------------------------------------------------------------------------------
local function spawnAt(tag: string, name: string, a: string, b: string, t: number, towardB: boolean, laneFromCentre: number?)
	local e, fwd = RN.edgeBetween(a, b)
	assert(e, "no edge " .. a .. "-" .. b)
	local tt = if fwd then t else 1 - t
	local goesAtoB = (fwd and towardB) or (not fwd and not towardB)
	local half = e.lanes // 2
	local k = laneFromCentre or 1
	local lane = if goesAtoB then half + k else half + 1 - k
	local cf = RN.edgeFrame(e, tt, lane)
	local p = L.zone({ Name = name, Size = V3(8, 1, 14), CFrame = cf + Vector3.yAxis * 0.5, Parent = spawns, Tags = { tag } })
	return p
end

-- the intro ends on the venue exit street (V1-VG), facing toward the city
L.tag(spawnAt("PlayerSpawn", "IntroExit", "VG", "V1", 0.45, true), "IntroExit") -- the Cinematic and the spawn code look it up by tag too
spawnAt("PlayerSpawn", "CityCentre", "B2", "C2", 0.5, true)
spawnAt("PlayerSpawn", "CityEast", "C3", "C4", 0.4, true)
spawnAt("PlayerSpawn", "CityWest", "A3", "B3", 0.5, false)
spawnAt("PlayerSpawn", "StuntPark", "E_P", "P_1", 0.6, true)
spawnAt("PlayerSpawn", "Forest", "W_DT", "W_1", 0.4, true)
do -- on the ring's east straight, just south of the east junction, heading south
	local southward
	for _, l in RN.neighbours("RE_E") do
		if l.edge.road == "Ring" and RN.Nodes[l.node].Z > RN.Nodes.RE_E.Z then
			southward = l.node
		end
	end
	spawnAt("PlayerSpawn", "RingEast", "RE_E", southward, 0.6, true, 2)
end

-- police HQ lot (facing the north connector) and the connector by the HQ
for i, z in { -610, -580, -550, -520 } do
	local p = L.zone({ Name = "HQ" .. i, Size = V3(8, 1, 14), CFrame = CFrame.lookAt(V3(405, 0.8, z), V3(395, 0.8, z)), Parent = spawns, Tags = { "PoliceSpawn" } })
	p:SetAttribute("Site", "HQ")
end
spawnAt("PoliceSpawn", "HQRoadSouth", "N1", "D1", 0.3, true)
spawnAt("PoliceSpawn", "HQRoadNorth", "N1", "N2", 0.3, true)
-- highway on-ramps: on each connector near its ring junction, facing the ring
spawnAt("PoliceSpawn", "RampNorth", "N3", "RN_N", 0.4, true)
spawnAt("PoliceSpawn", "RampWest", "W_1", "RW_W", 0.4, true)
spawnAt("PoliceSpawn", "RampSouth", "S_2", "RS_S", 0.2, true)
spawnAt("PoliceSpawn", "RampEast", "E_4", "RE_E", 0.4, true)
spawnAt("PoliceSpawn", "RampPark", "P_4", "RS_P", 0.3, true)
spawnAt("PoliceSpawn", "RampService", "SV_6", "RN_SVC", 0.4, true)
-- the coast (2026-10-20): on the Coast highway by the beach, the suburbs and the marina road
do
	local east
	for _, l in RN.neighbours("CO_B") do
		if l.edge.road == "Coast" and RN.Nodes[l.node].X > RN.Nodes.CO_B.X then
			east = l.node
		end
	end
	spawnAt("PlayerSpawn", "Beach", "CO_B", east, 0.5, true, 2)
end
spawnAt("PlayerSpawn", "Suburbs", "M1", "M2", 0.5, true)
spawnAt("PlayerSpawn", "Marina", "MR_1", "MR_2", 0.5, true)
spawnAt("PoliceSpawn", "RampCoastWest", "M3", "O3", 0.5, true)
spawnAt("PoliceSpawn", "RampMarina", "MR_2", "CO_M", 0.5, true)
local AREA = { Beach = "Beach", Suburbs = "Suburbs", Marina = "Coast", IntroExit = "Venue", CityCentre = "Downtown", CityEast = "Downtown", CityWest = "Downtown", StuntPark = "Stunt", Forest = "Forest", RingEast = "Highway" }
for name, area in AREA do
	local p = spawns:FindFirstChild(name)
	if p then
		p:SetAttribute("Area", area)
	end
end
for _, p in spawns:GetChildren() do
	if p:HasTag("PoliceSpawn") and not p:GetAttribute("Site") then
		p:SetAttribute("Site", if string.sub(p.Name, 1, 4) == "Ramp" then "OnRamp" else "HQ")
	end
end

L.sanitize(esc)
table.insert(report, string.format("Escapes %d parts, hideouts %d, spawns %d", L.count(esc), #hide:GetChildren(), #spawns:GetChildren()))
return table.concat(report, "\n")
