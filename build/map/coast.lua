-- build/map/coast.lua: the COAST district along the Coast highway's beach stretch
-- (RoadNetwork.CoastBounds / coastZ), referencing Beach City's coastal roleplay layout:
--   * Beachfront: hotels, offices and apartments on the land side of the highway (real-facade
--     buildings from buildings.lua: mostly Roblox's City Building Pack; window glow at night)
--   * Boardwalk: a wooden promenade on the sea side with lamps and benches, three beach
--     access openings (matching the gaps roads.lua leaves in the highway barrier)
--   * Beach: palms, umbrellas, lifeguard towers, a volleyball court
--   * Pier at x = 600: a drivable wooden pier with a ramp, a T-head, a cafe and a big wheel
--   * Harbour at x 2250..2950: quay, promenade, floating docks with boats, a harbour office
--     and a lighthouse on the jetty
-- Nothing here is in the RoadNetwork. Owns Map.Coast. Run after terrain.lua and fallprops.lua.

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local STUNT_ZONES = L.load("build/map/stuntzones.lua") -- citystunts.lua's features: no props inside
local function stuntZone(p: Vector3): boolean
	for _, z in STUNT_ZONES do
		if p.X > z[1] - 6 and p.X < z[2] + 6 and p.Z > z[3] - 6 and p.Z < z[4] + 6 then
			return true
		end
	end
	return false
end
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material
local UP = Vector3.yAxis
local FALL = ServerStorage.MapProps.Fall
local COAST = RN.CoastBounds

local map = L.map()
local coast = L.folder(map, "Coast", true)
local rng = Random.new(4242)
local report = {}
local HALF = 33 -- Coast highway half width
local HARBOUR = { X0 = 2250, X1 = 2950 }
local ACCESS = { -1200, 300, 1650 } -- barrier openings onto the beach (roads.lua)

local function cz(x: number): number
	return RN.coastZ(math.clamp(x, COAST.X0, COAST.X1))
end
-- frame on the highway centre at x: LookVector east along the road, RightVector = sea side
local function frame(x: number): CFrame
	local a, b = V3(x - 2, 0, cz(x - 2)), V3(x + 2, 0, cz(x + 2))
	return CFrame.lookAt(V3(x, 0, cz(x)), V3(x, 0, cz(x)) + (b - a).Unit)
end
local function near(x: number, list: { number }, d: number): boolean
	for _, v in list do
		if math.abs(x - v) < d then
			return true
		end
	end
	return false
end
local WOOD = { Material = MAT.WoodPlanks, MaterialVariant = L.MV.Planks, Color = Color3.fromRGB(122, 96, 72) }
local function props(t: { [string]: any }, extra: { [string]: any }): { [string]: any }
	local p = table.clone(t)
	for k, v in extra do
		p[k] = v
	end
	return p
end

----------------------------------------------------------------------------------------
-- Beachfront buildings on the land side (north) of the highway
----------------------------------------------------------------------------------------
do
	local f = L.folder(coast, "Beachfront")
	local n = 0
	local x = -40
	local JUNCTION_X = { -900, -160, 900 }
	local BL = ServerStorage.MapProps.Buildings
	local PICK = { "building_01", "building_02", "building_03", "building_04", "building_05", "building_07", "building_08", "building_09", "building_12" }
	local PREFAB = { "C", "E", "F", "I" }
	while x < 2150 do
		local proto
		if rng:NextNumber() < 0.75 then
			proto = BL.Pack[PICK[rng:NextInteger(1, #PICK)]]
		else
			proto = BL.Prefab[PREFAB[rng:NextInteger(1, #PREFAB)]]
		end
		local sc = if proto:GetAttribute("Kind") == "Pack" then rng:NextNumber(0.55, 0.65) else rng:NextNumber(0.95, 1.05)
		local w = (proto:GetAttribute("Width") :: number) * sc
		local d = (proto:GetAttribute("Depth") :: number) * sc
		local cx = x + w / 2
		if d < 100 and not near(cx, JUNCTION_X, w / 2 + 40) then
			local fr = frame(cx)
			local back = -fr.RightVector -- land side
			local base = fr.Position + back * (HALF + 14 + d / 2)
			local m = L.realBuilding(proto, V3(base.X, 0, base.Z), -back, sc, f, rng)
			m.Name = "Beachfront"
			n += 1
			x += w + rng:NextNumber(6, 16)
		else
			x += 20
		end
		L.breathe(2)
	end
	-- a paved strip between the highway and the buildings
	local s = -40
	while s < 2150 do
		if not near(s + 30, JUNCTION_X, 50) then
			local fr = frame(s + 30)
			local p = fr.Position - fr.RightVector * (HALF + 7)
			L.part({ Name = "Pavement", Size = V3(10, 0.4, 62), CFrame = CFrame.lookAt(p + V3(0, 0.2, 0), p + V3(0, 0.2, 0) + fr.LookVector), Material = MAT.Concrete, MaterialVariant = L.MV.Path, Color = C.Sidewalk, Parent = f })
		end
		s += 60
	end
	table.insert(report, string.format("Beachfront: %d buildings, %d parts", n, L.count(f)))
end

----------------------------------------------------------------------------------------
-- Boardwalk (sea side), x from the SW corner to the harbour
----------------------------------------------------------------------------------------
do
	local f = L.folder(coast, "Boardwalk")
	local OFF0, OFF1 = HALF + 4, HALF + 22 -- from the highway centre
	local TOPY = 0.45
	local x = COAST.X0 + 40
	local segs, lamps, benches = 0, 0, 0
	while x < HARBOUR.X0 - 20 do
		local x2 = x + 30
		local f1, f2 = frame(x), frame(x2)
		local a = f1.Position + f1.RightVector * ((OFF0 + OFF1) / 2)
		local b = f2.Position + f2.RightVector * ((OFF0 + OFF1) / 2)
		L.beam(a + V3(0, TOPY, 0), b + V3(0, TOPY, 0), OFF1 - OFF0, 1, UP, props(WOOD, { Name = "Deck", Parent = f }), 0.6)
		local mid = (x + x2) / 2
		if not near(mid, ACCESS, 30) then
			-- railing on the beach side: rail + a post
			local ra, rb = f1.Position + f1.RightVector * (OFF1 - 0.5), f2.Position + f2.RightVector * (OFF1 - 0.5)
			L.beam(ra + V3(0, TOPY + 3.2, 0), rb + V3(0, TOPY + 3.2, 0), 0.5, 0.5, UP, props(WOOD, { Name = "Rail", Parent = f, Color = Color3.fromRGB(90, 70, 54) }), 0.3)
			L.part({ Name = "Post", Size = V3(0.6, 3.2, 0.6), CFrame = CF(ra + V3(0, TOPY + 1.6, 0)), Material = MAT.Wood, Color = Color3.fromRGB(90, 70, 54), Parent = f })
		end
		if segs % 3 == 0 and not near(mid, ACCESS, 30) then
			local lp = f1.Position + f1.RightVector * (OFF1 - 1.5)
			L.lamp(f, lp + V3(0, TOPY, 0), -f1.RightVector, { height = 14, arm = 2.5, color = C.Lamp, light = lamps % 2 == 0, range = 38, brightness = 1.4, name = "BoardwalkLamp" })
			lamps += 1
		elseif segs % 4 == 1 then
			local bp = f1.Position + f1.RightVector * (OFF1 - 2.5) + V3(0, TOPY, 0)
			local bcf = CFrame.lookAt(bp, bp - f1.RightVector)
			-- (2026-11-28) one Bench model a bench (Seat + Back), so build/map/breakables.lua tags it as the park benches
			-- (the user: frozen things that look knockable; the boardwalk's were two loose parts no pass knew)
			local bm = Instance.new("Model")
			bm.Name = "Bench"
			bm.Parent = f
			L.part({ Name = "Seat", Size = V3(7, 0.5, 2), CFrame = bcf * CF(0, 1.6, 0), Material = MAT.Wood, Color = Color3.fromRGB(110, 80, 56), Parent = bm })
			L.part({ Name = "Back", Size = V3(7, 2, 0.4), CFrame = bcf * CF(0, 2.8, 1), Material = MAT.Wood, Color = Color3.fromRGB(110, 80, 56), Parent = bm })
			benches += 1
		end
		segs += 1
		x = x2
		L.breathe(20)
	end
	table.insert(report, string.format("Boardwalk: %d segments, %d lamps, %d benches, %d parts", segs, lamps, benches, L.count(f)))
end

----------------------------------------------------------------------------------------
-- The beach: palms, umbrellas, lifeguard towers, volleyball
----------------------------------------------------------------------------------------
do
	local f = L.folder(coast, "Beach")
	local palms, umbrellas = 0, 0
	local UMB = { Color3.fromRGB(220, 70, 60), Color3.fromRGB(240, 200, 70), Color3.fromRGB(60, 140, 200), Color3.fromRGB(240, 240, 236), Color3.fromRGB(70, 170, 120) }
	for x = COAST.X0 + 60, HARBOUR.X0 - 60, 34 do
		local fr = frame(x)
		local shoreZ = L.shore(RN, x)
		local depth = shoreZ - (cz(x) + HALF + 26)
		if not near(x, ACCESS, 26) and not (x > 560 and x < 640) then
			-- palms along the back of the beach
			if rng:NextNumber() < 0.6 then
				local p = fr.Position + fr.RightVector * (HALF + 30 + rng:NextNumber(0, 10))
				local palm = L.fallTree(FALL.Palm, V3(p.X, -0.6, p.Z), rng, rng:NextNumber(0.9, 1.2), f, { Color3.fromRGB(120, 140, 70), Color3.fromRGB(140, 140, 70), Color3.fromRGB(150, 130, 60) })
				palms += 1
				if stuntZone(p) then -- citystunts.lua's beach features (placed first so the rng sequence is unchanged)
					palm:Destroy()
					palms -= 1
				end
			end
			-- umbrellas mid-beach
			if rng:NextNumber() < 0.55 and depth > 60 then
				local p = fr.Position + fr.RightVector * (HALF + 40 + rng:NextNumber(10, depth - 40))
				local base = V3(p.X, -0.3, p.Z)
				-- one model per umbrella (pole + canopy) so it breaks and falls as a unit
				-- (breakables.lua Kind "Umbrella"; user: "i should be able to hit and break the umbrellas")
				local um = L.model(f, "BeachUmbrella")
				local pole = L.part({ Name = "UmbrellaPole", Size = V3(0.4, 9, 0.4), CFrame = CF(base + V3(0, 4.5, 0)), Material = MAT.Metal, Color = C.LineWhite, Parent = um })
				local canopy = L.deco({ Name = "Umbrella", Shape = Enum.PartType.Cylinder, Size = V3(0.6, 11, 11), CFrame = CF(base + V3(0, 8.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.Fabric, Color = UMB[rng:NextInteger(1, #UMB)], Parent = um, CastShadow = true })
				um.WorldPivot = CF(base)
				local towel = L.deco({ Name = "Towel", Size = V3(3.5, 0.1, 7), CFrame = CF(base + V3(4, 0.35, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), Material = MAT.Fabric, Color = UMB[rng:NextInteger(1, #UMB)], Parent = f })
				if stuntZone(base) then
					um:Destroy()
					towel:Destroy()
					umbrellas -= 1
				end
				umbrellas += 1
			end
		end
		L.breathe(10)
	end
	-- lifeguard towers
	for _, x in { -1000, 0, 1150, 1900 } do
		local fr = frame(x)
		local p = fr.Position + fr.RightVector * (HALF + 85)
		local base = CFrame.lookAt(V3(p.X, -0.3, p.Z), V3(p.X, -0.3, p.Z) + fr.RightVector)
		for _, o in { V3(-2.5, 0, -2.5), V3(2.5, 0, -2.5), V3(-2.5, 0, 2.5), V3(2.5, 0, 2.5) } do
			L.part({ Name = "Leg", Size = V3(0.6, 9, 0.6), CFrame = base * CF(o + V3(0, 4.5, 0)), Material = MAT.Wood, Color = Color3.fromRGB(230, 226, 214), Parent = f })
		end
		L.part({ Name = "Hut", Size = V3(7, 5, 7), CFrame = base * CF(0, 11.5, 0), Material = MAT.Wood, Color = Color3.fromRGB(200, 60, 50), Parent = f })
		L.part({ Name = "HutRoof", Size = V3(8.4, 0.6, 8.4), CFrame = base * CF(0, 14.3, 0), Material = MAT.Wood, Color = Color3.fromRGB(230, 226, 214), Parent = f })
		L.part({ Name = "Ramp", Size = V3(2.5, 0.4, 11), CFrame = base * CF(0, 4.5, -8) * CFrame.Angles(math.rad(-40), 0, 0), Material = MAT.Wood, Color = Color3.fromRGB(230, 226, 214), Parent = f, CanCollide = false })
	end
	-- volleyball court
	do
		local fr = frame(-500)
		local p = fr.Position + fr.RightVector * (HALF + 80)
		local base = CFrame.lookAt(V3(p.X, -0.3, p.Z), V3(p.X, -0.3, p.Z) + fr.LookVector)
		for _, s in { -1, 1 } do
			L.part({ Name = "NetPost", Size = V3(0.4, 8, 0.4), CFrame = base * CF(s * 15, 4, 0), Material = MAT.Metal, Color = C.LineWhite, Parent = f })
		end
		L.deco({ Name = "Net", Size = V3(30, 3, 0.1), CFrame = base * CF(0, 6.5, 0), Material = MAT.Fabric, Color = Color3.fromRGB(240, 240, 236), Transparency = 0.4, Parent = f })
		for _, e in { { CF(0, 0.32, -20), V3(30, 0.06, 0.4) }, { CF(0, 0.32, 20), V3(30, 0.06, 0.4) }, { CF(-15, 0.32, 0), V3(0.4, 0.06, 40) }, { CF(15, 0.32, 0), V3(0.4, 0.06, 40) } } do
			L.deco({ Name = "CourtLine", Size = e[2], CFrame = base * e[1], Material = MAT.SmoothPlastic, Color = Color3.fromRGB(60, 120, 200), Parent = f })
		end
	end
	table.insert(report, string.format("Beach: %d palms, %d umbrellas, %d parts", palms, umbrellas, L.count(f)))
end

----------------------------------------------------------------------------------------
-- The pier at x = 600 (drivable): ramp up from the boardwalk, deck on piles, T-head
----------------------------------------------------------------------------------------
do
	local f = L.folder(coast, "Pier")
	local X = 600
	local fr = frame(X)
	local south = fr.RightVector
	local start = fr.Position + south * (HALF + 22)
	local DECK_Y, W, LEN = 6, 30, 430
	local rampEnd = start + south * 40
	L.beam(start + V3(0, 0.45, 0), rampEnd + V3(0, DECK_Y, 0), W, 1.2, UP, props(WOOD, { Name = "PierRamp", Parent = f }), 0.4)
	local tip = rampEnd + south * LEN
	L.beam(rampEnd + V3(0, DECK_Y, 0), tip + V3(0, DECK_Y, 0), W, 1.2, UP, props(WOOD, { Name = "PierDeck", Parent = f }), 0.2)
	local right = south:Cross(UP)
	-- piles and rails
	for d = 10, LEN, 20 do
		for _, s in { -1, 1 } do
			local p = rampEnd + south * d + right * s * (W / 2 - 1)
			L.part({ Name = "Pile", Shape = Enum.PartType.Cylinder, Size = V3(DECK_Y + 22, 1.6, 1.6), CFrame = CF(p + V3(0, (DECK_Y - 22) / 2 - 0.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.Wood, Color = Color3.fromRGB(70, 56, 44), Parent = f })
		end
	end
	for _, s in { -1, 1 } do
		local a, b = rampEnd + right * s * (W / 2 - 0.4), tip + right * s * (W / 2 - 0.4)
		L.beam(a + V3(0, DECK_Y + 3.6, 0), b + V3(0, DECK_Y + 3.6, 0), 0.6, 0.6, UP, props(WOOD, { Name = "PierRail", Parent = f, Color = Color3.fromRGB(230, 226, 214) }), 0)
		L.beam(a + V3(0, DECK_Y + 1.6, 0), b + V3(0, DECK_Y + 1.6, 0), 0.4, 3.2, UP, props(WOOD, { Name = "PierRailBoard", Parent = f, Color = Color3.fromRGB(230, 226, 214), Transparency = 0.6 }), 0)
	end
	for d = 30, LEN, 60 do
		for _, s in { -1, 1 } do
			L.lamp(f, rampEnd + south * d + right * s * (W / 2 - 1.2) + V3(0, DECK_Y + 0.6, 0), -right * s, { height = 12, arm = 2, color = C.Lamp, light = s == 1, range = 36, brightness = 1.4, name = "PierLamp" })
		end
	end
	-- the T-head with a cafe and a big wheel
	local headC = tip + south * 30
	local head = CFrame.lookAt(headC + V3(0, DECK_Y, 0), headC + V3(0, DECK_Y, 0) + right)
	L.part(props(WOOD, { Name = "PierHead", Size = V3(110, 1.2, 60), CFrame = head * CF(0, -0.6, 0), Parent = f }))
	for _, o in { V3(-50, 0, -25), V3(50, 0, -25), V3(-50, 0, 25), V3(50, 0, 25), V3(0, 0, 25), V3(0, 0, -25) } do
		L.part({ Name = "Pile", Shape = Enum.PartType.Cylinder, Size = V3(DECK_Y + 22, 2, 2), CFrame = head * CF(o + V3(0, -(DECK_Y + 22) / 2 - 0.6, 0)) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.Wood, Color = Color3.fromRGB(70, 56, 44), Parent = f })
	end
	L.building(f, head * CF(-32, 0, 14), 34, 20, 14, rng, { style = "block", lit = 0.6, name = "PierCafe" })
	-- big wheel: rim, spokes, gondolas, A-frame
	local wheel = L.model(f, "BigWheel")
	local WC = head * CF(30, 34, 6)
	local RAD, SEGS = 28, 24
	for k = 0, SEGS - 1 do
		local a0, a1 = k / SEGS * math.pi * 2, (k + 1) / SEGS * math.pi * 2
		local p0 = (WC * CF(math.cos(a0) * RAD, math.sin(a0) * RAD, 0)).Position
		local p1 = (WC * CF(math.cos(a1) * RAD, math.sin(a1) * RAD, 0)).Position
		L.deco({ Name = "Rim", Size = V3(0.8, 0.8, (p1 - p0).Magnitude + 0.4), CFrame = CFrame.lookAt((p0 + p1) / 2, p1), Material = MAT.Metal, Color = C.LineWhite, Parent = wheel, CastShadow = true })
		if k % 2 == 0 then
			L.deco({ Name = "Spoke", Size = V3(0.4, 0.4, RAD), CFrame = CFrame.lookAt((WC.Position + p0) / 2, p0), Material = MAT.Metal, Color = C.LineWhite, Parent = wheel })
			L.lens({ Name = "WheelLight", Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), CFrame = CF(p0), Color = ({ Color3.fromRGB(255, 120, 60), Color3.fromRGB(255, 220, 120), Color3.fromRGB(230, 70, 90) })[(k // 2) % 3 + 1], Parent = wheel })
			L.deco({ Name = "Gondola", Size = V3(3, 3, 3), CFrame = CF(p0 - V3(0, 2.6, 0)), Material = MAT.Metal, Color = Color3.fromRGB(200, 70, 60), Parent = wheel, CastShadow = true })
		end
	end
	for _, s in { -1, 1 } do
		for _, t in { -1, 1 } do
			local foot = (head * CF(30 + t * 14, 0, 6 + s * 6)).Position
			L.part({ Name = "Frame", Size = V3(1.2, 1.2, (WC.Position - foot).Magnitude), CFrame = CFrame.lookAt((foot + WC.Position) / 2, WC.Position), Material = MAT.Metal, Color = C.LineWhite, Parent = wheel })
		end
	end
	table.insert(report, string.format("Pier: %d parts (deck %d long, wheel %d parts)", L.count(f), LEN, L.count(wheel)))
end

----------------------------------------------------------------------------------------
-- The harbour (x 2250..2950): quay, promenade, floating docks with boats, office,
-- lighthouse on the east jetty
----------------------------------------------------------------------------------------
do
	local f = L.folder(coast, "Harbour")
	local function shore(x: number): number
		return L.shore(RN, x)
	end
	-- promenade: paved from the highway's sea edge to the quay, in 50-stud strips
	for x = HARBOUR.X0, HARBOUR.X1 - 50, 50 do
		local mx = x + 25
		local z0 = cz(mx) + HALF + 1
		local z1 = shore(mx) - 2
		L.part({ Name = "Promenade", Size = V3(50.5, 1, z1 - z0), CFrame = CF(mx, 0.35 - 0.5, (z0 + z1) / 2), Material = MAT.Concrete, MaterialVariant = L.MV.Path, Color = C.Sidewalk, Parent = f })
		L.part({ Name = "QuayWall", Size = V3(50.5, 8, 3), CFrame = CF(mx, -3.5, z1 + 1.5), Material = MAT.Brick, MaterialVariant = L.MV.Stone, Color = Color3.fromRGB(110, 104, 96), Parent = f })
		L.part({ Name = "Bollard", Shape = Enum.PartType.Cylinder, Size = V3(1.6, 1.2, 1.2), CFrame = CF(mx, 1.1, z1 + 1) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.Metal, Color = C.DarkMetal, Parent = f })
		if (x - HARBOUR.X0) % 100 == 0 then
			L.lamp(f, V3(mx, 0.35, z1 - 4), V3(0, 0, -1), { height = 18, arm = 3, color = C.Lamp, light = true, range = 50, name = "QuayLamp" })
		end
	end
	-- floating docks with boats
	local boats = 0
	local HULL = { Color3.fromRGB(236, 236, 230), Color3.fromRGB(30, 50, 80), Color3.fromRGB(150, 40, 40), Color3.fromRGB(230, 230, 226) }
	for i, x in { 2380, 2500, 2620, 2740, 2860 } do
		local qz = shore(x) + 3
		local len = 110 + (i % 2) * 30
		L.part(props(WOOD, { Name = "Dock", Size = V3(8, 1, len), CFrame = CF(x, -0.9, qz + len / 2), Parent = f }))
		for k = 0, math.floor(len / 26) - 1 do
			for _, s in { -1, 1 } do
				if rng:NextNumber() < 0.7 then
					local bz = qz + 14 + k * 26
					local bx = x + s * 12
					local m = L.model(f, "Boat")
					local len2 = rng:NextNumber(16, 22)
					local col = HULL[rng:NextInteger(1, #HULL)]
					L.part({ Name = "Hull", Size = V3(6, 3, len2), CFrame = CF(bx, -1.6, bz), Material = MAT.SmoothPlastic, Color = col, Parent = m })
					L.part({ Name = "Bow", Size = V3(6, 3, 5), CFrame = CF(bx, -1.6, bz - len2 / 2 - 2.5) * CFrame.Angles(0, math.pi, 0), Material = MAT.SmoothPlastic, Color = col, Parent = m }, "WedgePart")
					L.part({ Name = "Cabin", Size = V3(4.6, 3, len2 * 0.4), CFrame = CF(bx, 1.4, bz + 1), Material = MAT.SmoothPlastic, Color = Color3.fromRGB(240, 240, 236), Parent = m })
					L.deco({ Name = "CabinGlass", Size = V3(4.7, 1.2, len2 * 0.3), CFrame = CF(bx, 1.8, bz + 1), Material = MAT.Glass, Color = C.Glass, Reflectance = 0.2, Parent = m })
					if rng:NextNumber() < 0.5 then
						L.deco({ Name = "Mast", Size = V3(0.4, 22, 0.4), CFrame = CF(bx, 11, bz - 2), Material = MAT.Metal, Color = C.LineWhite, Parent = m })
					end
					boats += 1
				end
			end
		end
	end
	-- harbour office and a fish market shed on the promenade
	local function onProm(x: number, depth: number): CFrame
		local z = cz(x) + HALF + 8 + depth / 2
		return CFrame.lookAt(V3(x, 0.35, z), V3(x, 0.35, z - 10))
	end
	L.building(f, onProm(2300, 26) * CF(0, 0, 0), 40, 26, 30, rng, { style = "block", name = "HarbourOffice" })
	L.building(f, onProm(2900, 24), 50, 24, 16, rng, { style = "block", name = "FishMarket" })
	-- the east jetty with the lighthouse
	local jx = HARBOUR.X1 + 40
	local jz0 = shore(jx) - 10
	L.part({ Name = "Jetty", Size = V3(24, 3, 260), CFrame = CF(jx, -0.8, jz0 + 130), Material = MAT.Rock, Color = Color3.fromRGB(96, 92, 88), Parent = f })
	local lh = L.model(f, "Lighthouse")
	local base = V3(jx, 0.7, jz0 + 250)
	for k = 0, 5 do
		local r = 9 - k * 0.8
		L.part({ Name = "Tower", Shape = Enum.PartType.Cylinder, Size = V3(8, r * 2, r * 2), CFrame = CF(base + V3(0, 4 + k * 8, 0)) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.SmoothPlastic, Color = if k % 2 == 0 then Color3.fromRGB(236, 234, 228) else Color3.fromRGB(196, 50, 44), Parent = lh })
	end
	L.part({ Name = "Gallery", Shape = Enum.PartType.Cylinder, Size = V3(1, 14, 14), CFrame = CF(base + V3(0, 48.5, 0)) * CFrame.Angles(0, 0, math.pi / 2), Material = MAT.Metal, Color = C.DarkMetal, Parent = lh })
	local lamp = L.lens({ Name = "LighthouseLamp", Shape = Enum.PartType.Cylinder, Size = V3(6, 7, 7), CFrame = CF(base + V3(0, 52, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color = C.Lamp, Transparency = 0.2, Parent = lh })
	local pl = Instance.new("PointLight")
	pl.Range, pl.Brightness, pl.Color, pl.Shadows = 60, 3, C.Lamp, false
	pl.Parent = lamp
	L.part({ Name = "Cap", Shape = Enum.PartType.Ball, Size = V3(9, 9, 9), CFrame = CF(base + V3(0, 56, 0)), Material = MAT.Metal, Color = C.DarkMetal, Parent = lh })
	table.insert(report, string.format("Harbour: %d boats, %d parts", boats, L.count(f)))
end

L.sanitize(coast)
table.insert(report, "Coast total parts: " .. L.count(coast))
return table.concat(report, "\n")
