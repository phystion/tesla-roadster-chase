-- build/map/stunts.lua: the stunt park east of downtown (fall retheme 2026-10-20: concrete
-- and asphalt, orange and white lights, autumn trees round the edges; every Stick shape unchanged) (inside the ring, either side of
-- the park boulevard x = 900): a 360 loop, a wall-ride tunnel, a half-pipe run, a bowl,
-- kickers and a mega ramp. Drivable stunt surfaces are tagged Stick, jump ramps Ramp.
-- No Neon anywhere (user, 2026-10-20: "remove the remaining neon everywhere too"): trims are
-- SmoothPlastic in the same colour (L.lens for raised trims), light comes from Lights.
-- Stunt gates (tag StuntGate; attributes Stunt, Order, Reward, Window) go in
-- Map.StuntGates.<Stunt>; two-way pieces get a reversed copy named <Stunt>2.
-- Owns Map.StuntPark and Map.StuntGates.{Loop, WallRide(2), HalfPipe(2)}. Carves the bowl
-- out of the terrain, so run it after terrain.lua.

local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material
local TOP = RN.ROAD_TOP
local UP = Vector3.yAxis

local map = L.map()
local park = L.folder(map, "StuntPark", true)
for _, n in { "Loop", "WallRide", "WallRide2", "HalfPipe", "HalfPipe2" } do
	local old = map.StuntGates:FindFirstChild(n)
	if old then
		old:Destroy()
	end
end
local report = {}

local STICK = { Material = MAT.Concrete, MaterialVariant = L.MV.Concrete, Color = Color3.fromRGB(150, 146, 142), Tags = { "Stick" } }
local function stick(extra: { [string]: any }): { [string]: any }
	local p = table.clone(STICK)
	for k, v in extra do
		p[k] = v
	end
	return p
end

local function gate(stunt: string, order: number, cf: CFrame, size: Vector3, reward: number, window: number)
	local f = map.StuntGates:FindFirstChild(stunt) or L.folder(map.StuntGates, stunt)
	local g = L.zone({ Name = "Gate" .. order, Size = size, CFrame = cf, Parent = f, CanTouch = true, Tags = { "StuntGate" } })
	g:SetAttribute("Stunt", stunt)
	g:SetAttribute("Order", order)
	g:SetAttribute("Reward", reward)
	g:SetAttribute("Window", window)
	return g
end
-- forward gates plus an optional reversed copy
local function gates(stunt: string, list: { { any } }, reward: number, window: number, twoWay: boolean)
	for i, g in list do
		gate(stunt, i, g[1], g[2], reward, window)
		if twoWay then
			gate(stunt .. "2", #list - i + 1, g[1], g[2], reward, window)
		end
	end
end

----------------------------------------------------------------------------------------
-- Plaza (top 0.2, just under the boulevard asphalt) with a hole for the bowl
----------------------------------------------------------------------------------------
-- (2026-11-07, climbs agent: 48 further east, away from NOVA's climb on the west strip; user: "move the cylinder a little
-- furtyhu away from the platform and jumps". Was x 1000: its hole x 938 .. 1062; now 986 .. 1110, 17 west of the loop's exit
-- lane (x 1127) and 127 west of the mega jump (x 1237); 48 = 12 terrain voxels, so the carve lands exactly; the plaza pieces
-- round it follow BOWL)
local BOWL = V3(1048, 0, 820)
local HOLE = 62
local plazaP = { Material = MAT.Concrete, MaterialVariant = L.MV.OldConcrete, Color = Color3.fromRGB(132, 128, 122) }
local function plaza(x0: number, x1: number, z0: number, z1: number)
	local p = table.clone(plazaP)
	p.Name = "Plaza"
	p.Size = V3(x1 - x0, 1, z1 - z0)
	p.CFrame = CF((x0 + x1) / 2, 0.2 - 0.5, (z0 + z1) / 2)
	p.Parent = park
	L.part(p)
end
plaza(640, 1470, -60, 640)
plaza(640, BOWL.X - HOLE, 640, 990)
plaza(BOWL.X + HOLE, 1130, 640, 990)
plaza(BOWL.X - HOLE, BOWL.X + HOLE, 640, BOWL.Z - HOLE)
plaza(BOWL.X - HOLE, BOWL.X + HOLE, BOWL.Z + HOLE, 990)

----------------------------------------------------------------------------------------
-- 360 loop: radius 55, 66 wide (6 lanes), entry heading +Z at x0, the loop shifts 80
-- sideways so the exit runs beside the entry.
----------------------------------------------------------------------------------------
do
	local f = L.model(park, "Loop")
	local x0, z0, R, W, SHIFT, SEG = 1080, 250, 55, 66, 80, 72
	local function P(phi: number): Vector3
		return V3(x0 + SHIFT * phi / (2 * math.pi), TOP + R * (1 - math.cos(phi)), z0 + R * math.sin(phi))
	end
	local function n(phi: number): Vector3
		return V3(0, math.cos(phi), -math.sin(phi))
	end
	for k = 0, SEG - 1 do
		local p0, p1 = (k / SEG) * 2 * math.pi, ((k + 1) / SEG) * 2 * math.pi
		local mid = (p0 + p1) / 2
		-- square to the loop, so every face meets the next across the whole width (see citystunts.lua's
		-- loop, 2026-11-02); the sides end under the rails; GuideAxis keeps the line for Arcade's guide
		local chord = P(p1) - P(p0)
		local run = V3(0, chord.Y, chord.Z)
		local pieceUp = n(mid)
		local seg = L.part(stick({
			Name = "LoopSegment", Parent = f, Color = Color3.fromRGB(56, 60, 70), Material = MAT.Asphalt, MaterialVariant = L.MV.Road,
			Size = V3(W * chord.Magnitude / run.Magnitude + math.abs(chord.X) + 0.06, 2, run.Magnitude + 0.7),
			CFrame = CFrame.fromMatrix((P(p0) + P(p1)) / 2 - pieceUp, run.Unit:Cross(pieceUp).Unit, pieceUp, -run.Unit),
		}))
		seg:SetAttribute("GuideAxis", chord.Unit)
		-- solid side rails (alternating neon) so a car drifting sideways stays on the loop
		for _, s in { -1, 1 } do
			local up = n(mid)
			local right = (P(p1) - P(p0)).Unit:Cross(up).Unit
			L.beam(P(p0) + right * s * (W / 2 + 0.6) + up * 3, P(p1) + right * s * (W / 2 + 0.6) + up * 3, 1.2, 3.6, up, {
				Name = "LoopRail", Material = if k % 2 == 0 then MAT.SmoothPlastic else MAT.Metal,
				Color = if k % 2 == 0 then (if s > 0 then Color3.fromRGB(255, 140, 40) else C.LampCool) else C.DarkMetal, Parent = f, CastShadow = false,
			}, 0.7)
		end
		L.breathe(30)
	end
	-- runways
	local run = { Material = MAT.Asphalt, MaterialVariant = L.MV.Road, Color = Color3.fromRGB(56, 60, 70), Parent = f, Name = "Runway" }
	L.beam(V3(x0, TOP, z0 - 140), V3(x0, TOP, z0 + 0.5), W, 1, UP, run, 0)
	L.beam(V3(x0 + SHIFT, TOP, z0 - 0.5), V3(x0 + SHIFT, TOP, z0 + 170), W, 1, UP, run, 0)
	for _, p in { { x0, z0 - 140, z0 }, { x0 + SHIFT, z0, z0 + 170 } } do
		for k = 0, 4 do
			local z = p[2] + (p[3] - p[2]) * (k + 0.5) / 5
			L.beam(V3(p[1], TOP + 0.06, z - 4), V3(p[1], TOP + 0.06, z + 4), 10, 0.12, UP, { Material = MAT.SmoothPlastic, Color = C.Cyan, Parent = f, CanCollide = false, CanQuery = false, CastShadow = false, Transparency = 0.3 }, 0)
		end
	end
	-- support frame: two towers outside the loop and a beam over the top
	for _, x in { x0 - 50, x0 + SHIFT + 50 } do
		L.part({ Name = "Tower", Size = V3(6, 2 * R + 14, 6), CFrame = CF(x, (2 * R + 14) / 2, z0), Material = MAT.Metal, Color = C.DarkMetal, Parent = f })
		L.lens({ Size = V3(6.4, 2, 6.4), CFrame = CF(x, 2 * R + 14, z0), Color = C.Red, Parent = f })
	end
	L.part({ Name = "TopBeam", Size = V3(SHIFT + 106, 4, 6), CFrame = CF(x0 + SHIFT / 2, 2 * R + 16, z0), Material = MAT.Metal, Color = C.DarkMetal, Parent = f, CanCollide = false })
	gates("Loop", {
		{ CF(x0, 12, z0 - 40), V3(W + 6, 24, 10) },
		{ CF(x0 + SHIFT / 2, TOP + 2 * R - 6, z0), V3(W + 6, 22, 34) },
		{ CF(x0 + SHIFT, 12, z0 + 40), V3(W + 6, 24, 10) },
	}, 150, 5, false)
	table.insert(report, string.format("Loop: %d parts at (%d, %d), radius %d, top y %.0f", L.count(f), x0, z0, R, TOP + 2 * R))
end

----------------------------------------------------------------------------------------
-- Wall-ride tunnel: a 20-sided tube, inner radius 34, along +Z at x = 740 (z 150..510)
----------------------------------------------------------------------------------------
do
	local f = L.model(park, "WallRideTunnel")
	local X, ZA, ZB, R, SIDES = 740, 150, 510, 34, 20
	local axisY = TOP + R
	local width = 2 * R * math.tan(math.pi / SIDES) + 0.4
	for k = 0, SIDES - 1 do
		local a = k * 2 * math.pi / SIDES
		local dir = V3(math.sin(a), -math.cos(a), 0)
		local pa, pb = V3(X, axisY, ZA) + dir * R, V3(X, axisY, ZB) + dir * R
		L.beam(pa, pb, width, 2, -dir, stick({ Name = "TunnelPanel", Parent = f, Color = Color3.fromRGB(70, 72, 78), MaterialVariant = L.MV.DarkConcrete }), 0)
		-- portal rings (neon) at both mouths
		for _, z in { ZA, ZB } do
			local c = V3(X, axisY, z) + dir * (R + 1)
			L.lens({ Size = V3(width, 2.4, 1.2), CFrame = CFrame.fromMatrix(c, V3(math.cos(a), math.sin(a), 0), dir), Color = if k % 2 == 0 then C.LampCool else Color3.fromRGB(255, 140, 40), Parent = f })
		end
	end
	-- neon guide lines along the inside at the four diagonals
	for _, deg in { 45, 135, 225, 315 } do
		local a = math.rad(deg)
		local dir = V3(math.sin(a), -math.cos(a), 0)
		local pa, pb = V3(X, axisY, ZA + 6) + dir * (R + 0.05), V3(X, axisY, ZB - 6) + dir * (R + 0.05)
		L.beam(pa, pb, 1.2, 0.3, -dir, { Material = MAT.SmoothPlastic, Color = C.Cyan, Parent = f, CanCollide = false, CanQuery = false, CastShadow = false }, 0)
	end
	gates("WallRide", {
		{ CF(X, 20, ZA + 10), V3(2 * R + 4, 40, 8) },
		{ CF(X, axisY + 23, (ZA + ZB) / 2), V3(2 * R - 10, 22, ZB - ZA - 80) },
		{ CF(X, 20, ZB - 10), V3(2 * R + 4, 40, 8) },
	}, 120, 6, true)
	table.insert(report, string.format("WallRide tunnel: %d parts at x %d, z %d..%d, radius %d", L.count(f), X, ZA, ZB, R))
end

----------------------------------------------------------------------------------------
-- Half-pipe run along +Z at x = 1360 (z 0..600): 40 floor, walls radius 30 that curl past
-- vertical into a 135-degree lip (the car is turned back in, never launched off the top),
-- closed behind by a full-height back wall.
----------------------------------------------------------------------------------------
do
	local f = L.model(park, "HalfPipe")
	local X, ZA, ZB, FLOOR, R, BANDS, LIP = 1360, 0, 600, 40, 30, 9, math.rad(135)
	local floorP = stick({ Name = "HalfPipeFloor", Parent = f, Color = Color3.fromRGB(56, 60, 70), Material = MAT.Asphalt, MaterialVariant = L.MV.Road })
	L.beam(V3(X, TOP, ZA), V3(X, TOP, ZB), FLOOR + 0.6, 1.5, UP, floorP, 0)
	for _, s in { -1, 1 } do
		local cx = X + s * FLOOR / 2
		local function pt(th: number, z: number): Vector3
			return V3(cx + s * R * math.sin(th), TOP + R - R * math.cos(th), z)
		end
		for k = 0, BANDS - 1 do
			local t0, t1 = LIP * k / BANDS, LIP * (k + 1) / BANDS
			local tm = (t0 + t1) / 2
			local mid0, mid1 = (pt(t0, ZA) + pt(t1, ZA)) / 2, (pt(t0, ZB) + pt(t1, ZB)) / 2
			local inward = V3(-s * math.sin(tm), math.cos(tm), 0)
			local w = (pt(t1, ZA) - pt(t0, ZA)).Magnitude + 0.5
			L.beam(mid0, mid1, w, 1.5, inward, stick({ Name = "HalfPipeWall", Parent = f }), 0)
		end
		-- coping (neon) and a support wall behind
		local lip, side = pt(LIP, 0), pt(math.pi / 2, 0)
		L.lens({ Name = "Coping", Size = V3(1, 1, ZB - ZA), CFrame = CF(lip.X, lip.Y + 0.8, (ZA + ZB) / 2), Color = if s > 0 then Color3.fromRGB(255, 140, 40) else C.LampCool, Parent = f })
		L.part({ Name = "Backing", Size = V3(3, lip.Y + 2, ZB - ZA), CFrame = CF(side.X + s * 2.5, (lip.Y + 2) / 2, (ZA + ZB) / 2), Material = MAT.Concrete, Color = C.Concrete, Parent = f })
		L.part({ Name = "LipCap", Size = V3(side.X * s - lip.X * s + 4, 2, ZB - ZA), CFrame = CF((side.X + lip.X) / 2 + s * 2, lip.Y + 2, (ZA + ZB) / 2), Material = MAT.Concrete, Color = C.Concrete, Parent = f })
	end
	gates("HalfPipe", {
		{ CF(X, 15, ZA + 12), V3(FLOOR + 2 * R + 4, 30, 8) },
		{ CF(X, TOP + 26, (ZA + ZB) / 2), V3(FLOOR + 2 * R + 4, 16, 220) },
		{ CF(X, 15, ZB - 12), V3(FLOOR + 2 * R + 4, 30, 8) },
	}, 80, 8, true)
	table.insert(report, string.format("HalfPipe: %d parts at x %d, z %d..%d", L.count(f), X, ZA, ZB))
end

----------------------------------------------------------------------------------------
-- Bowl: sunk into the ground, floor radius 34 at depth 26, quarter-circle walls to vertical
----------------------------------------------------------------------------------------
do
	local f = L.model(park, "Bowl")
	workspace.Terrain:FillCylinder(CF(BOWL.X, -15, BOWL.Z), 32, HOLE - 1, Enum.Material.Air)
	local FR, R, AROUND, BANDS = 34, 26, 24, 5
	local floorY = TOP - R
	L.part(stick({
		Name = "BowlFloor", Shape = Enum.PartType.Cylinder, Size = V3(2, 2 * FR + 4, 2 * FR + 4),
		CFrame = CF(BOWL.X, floorY - 1, BOWL.Z) * CFrame.Angles(0, 0, math.pi / 2), Parent = f,
	}))
	local function pt(th: number, phi: number): Vector3
		local r = FR + R * math.sin(th)
		return V3(BOWL.X + r * math.cos(phi), TOP - R * math.cos(th), BOWL.Z + r * math.sin(phi))
	end
	for j = 0, AROUND - 1 do
		local phi = (j + 0.5) * 2 * math.pi / AROUND
		local dphi = 2 * math.pi / AROUND
		for k = 0, BANDS - 1 do
			local t0, t1 = (math.pi / 2) * k / BANDS, (math.pi / 2) * (k + 1) / BANDS
			local tm = (t0 + t1) / 2
			local a, b = pt(t0, phi), pt(t1, phi)
			local inward = V3(-math.sin(tm) * math.cos(phi), math.cos(tm), -math.sin(tm) * math.sin(phi))
			local w = 2 * (FR + R * math.sin(t1)) * math.sin(dphi / 2) + 0.6
			L.beam(a, b, w, 1.5, inward, stick({ Name = "BowlWall", Parent = f }), 0.4)
		end
		local rim = pt(math.pi / 2, phi)
		L.lens({ Name = "Coping", Size = V3(2 * (FR + R) * math.sin(dphi / 2) + 0.4, 0.8, 1), CFrame = CFrame.lookAt(rim, V3(BOWL.X, rim.Y, BOWL.Z)) * CF(0, 0, -0.5), Color = if j % 2 == 0 then Color3.fromRGB(255, 140, 40) else C.LampCool, Parent = f })
		L.breathe(20)
	end
	table.insert(report, string.format("Bowl: %d parts at (%d, %d), depth %d", L.count(f), BOWL.X, BOWL.Z, R))
end

----------------------------------------------------------------------------------------
-- Kickers and the mega ramp (tag Ramp). A kicker is a tilted slab plus a support block.
----------------------------------------------------------------------------------------
do
	local f = L.model(park, "Ramps")
	local function kicker(x: number, z0: number, z1: number, width: number, h0: number, h1: number, name: string)
		local a, b = V3(x, TOP + h0, z0), V3(x, TOP + h1, z1)
		local dir = L.flat(b - a).Unit
		local right = dir:Cross(UP)
		local up = right:Cross((b - a).Unit).Unit
		L.beam(a, b, width, 2, up, { Name = name, Material = MAT.WoodPlanks, MaterialVariant = L.MV.Planks, Color = Color3.fromRGB(140, 110, 86), Parent = f, Tags = { "Ramp" } }, 0)
		local hi = if h1 > h0 then b else a
		local lo = if h1 > h0 then a else b
		-- (no RampBlock under the high end since 2026-11-07: its flat top stuck 0.25-0.76 up through the ramps; user: "remove this part on
		-- the ramp and any other ramp with it")
		L.beam(hi + up * 0.1, hi + up * 0.1 + (lo - hi).Unit * 1.2, width, 0.25, up, { Material = MAT.SmoothPlastic, Color = C.Red, Parent = f, CanCollide = false, CanQuery = false, CastShadow = false }, 0)
	end
	-- loop exit kicker (straight off the loop's exit runway)
	kicker(1160, 440, 476, 40, 0, 10, "Kicker")
	-- kicker field east of the boulevard
	kicker(990, 40, 72, 30, 0, 9, "Kicker")
	kicker(990, 330, 362, 30, 0, 9, "Kicker")
	kicker(1040, 600, 568, 30, 0, 9, "Kicker")
	kicker(1240, 30, 60, 26, 0, 7, "Kicker")
	-- mega ramp: launch north off the grass south of the plaza, land on the down-ramp at the plaza's south edge and run out
	-- north up the corridor between the loop (x <= 1213) and the half pipe (x >= 1306): 2026-11-07, climbs agent (user:
	-- "can you swap the position of this parkour and the ramps on other side of street"): moved by (+499, 0, -200) from the
	-- west strip (x 760: NOVA's climb stands there now) to where that climb stood; the same ramp, gap and landing (a lip 22
	-- up at 20 deg, 70 to the landing's top 16 up); 250 of flat grass behind the ramp's foot (z 700 .. 950) for the run-up;
	-- east of the loop's exit lane (x 1127 .. 1193) by 44. The STUNT PARK race jumps it (Race/Tracks/CityPark)
	kicker(1259, 700, 640, 44, 0, 22, "MegaRamp")
	kicker(1259, 570, 490, 44, 16, 0, "MegaLanding")
	table.insert(report, "Ramps: " .. L.count(f) .. " parts")
end

----------------------------------------------------------------------------------------
-- Light towers around the park
----------------------------------------------------------------------------------------
do
	local f = L.model(park, "Lights")
	for i, p in { { 660, -40 }, { 1450, -40 }, { 660, 620 }, { 1450, 620 }, { 660, 970 }, { 1110, 970 } } do
		L.part({ Size = V3(2, 44, 2), CFrame = CF(p[1], 22, p[2]), Material = MAT.Metal, Color = C.DarkMetal, Parent = f })
		local head = L.lens({ Size = V3(8, 3, 3), CFrame = CF(p[1], 44, p[2]), Color = C.LampCool, Parent = f })
		if i % 2 == 1 then
			local pl = Instance.new("PointLight")
			pl.Range, pl.Brightness, pl.Color, pl.Shadows = 80, 2, C.LampCool, false
			pl.Parent = head
		end
	end
end

----------------------------------------------------------------------------------------
-- Edges: autumn trees along the west, east and south sides of the plaza
----------------------------------------------------------------------------------------
do
	local FALL = game:GetService("ServerStorage").MapProps.Fall
	local f = L.model(park, "Edges")
	local rng = Random.new(808)
	local n = 0
	for z = -30, 970, 28 do
		for _, x in { 622, 1488 } do
			local p = V3(x + rng:NextNumber(-5, 5), -0.6, z + rng:NextNumber(-6, 6))
			L.fallTree(if rng:NextNumber() < 0.5 then FALL.Tree1 else FALL.Tree3, p, rng, rng:NextNumber(0.9, 1.3), f)
			n += 1
		end
	end
	for x = 660, 1130, 34 do
		if math.abs(x - 900) < 45 then
			continue -- the park boulevard runs south to the ring here
		end
		local p = V3(x + rng:NextNumber(-6, 6), -0.6, 1005 + rng:NextNumber(-4, 4))
		L.fallTree(if rng:NextNumber() < 0.5 then FALL.Tree1 else FALL.Tree3, p, rng, rng:NextNumber(0.9, 1.2), f)
		n += 1
	end
	table.insert(report, "Edges: " .. n .. " pines")
end

L.sanitize(park)
table.insert(report, "StuntPark total parts: " .. L.count(park))
return table.concat(report, "\n")
