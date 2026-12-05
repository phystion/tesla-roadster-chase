-- build/map/terrain.lua: the fall ground for the big coastal map (2026-10-20).
--   * dry late-season grass everywhere (surface at about Y = -0.2), drifts of fallen leaves
--     (LeafyGrass patches), paved ground under downtown, grass in the central park
--   * the ravine the ring's drawbridge crosses (same rims as before at the ring, so the
--     bridge and the ravine jump still line up); it now ends at x = -1800 so the Coast
--     highway passes west of it
--   * the sea along the south (RoadNetwork.coastZ: the beach starts 40 studs past the
--     Coast highway's south edge and the water ~150 studs out), a harbour basin
--   * rolling hills inside the ring and in the east, a mountain range round the outside
--   * low leafy verges beside the ring and the old connectors
-- Run before stunts.lua (which carves the bowl) and coast.lua (which builds on the beach).
-- Run: loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/terrain.lua", true))()

local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local T = workspace.Terrain
local M = Enum.Material
local V3, CF = L.V3, L.CF

T:Clear()
T:SetMaterialColor(M.Grass, Color3.fromRGB(134, 122, 62))
-- LeafyGrass's built-in texture is grass dotted with pink flowers; tinted orange (172,98,38)
-- the lawns read salmon-pink with magenta speckles (2026-10-20). Olive-gold autumn grass,
-- close to Grass, keeps the flowers a muted straw colour.
T:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(122, 112, 60))
T:SetMaterialColor(M.Ground, Color3.fromRGB(104, 82, 60))
T:SetMaterialColor(M.Mud, Color3.fromRGB(78, 62, 48))
T:SetMaterialColor(M.Rock, Color3.fromRGB(96, 90, 84))
T:SetMaterialColor(M.Slate, Color3.fromRGB(80, 76, 72))
T:SetMaterialColor(M.Basalt, Color3.fromRGB(60, 58, 56))
T:SetMaterialColor(M.Sand, Color3.fromRGB(214, 190, 140))
T:SetMaterialColor(M.Pavement, Color3.fromRGB(128, 126, 122))
T:SetMaterialColor(M.Snow, Color3.fromRGB(236, 240, 246))
T.WaterColor = Color3.fromRGB(38, 84, 96)
T.WaterTransparency = 0.6
T.WaterReflectance = 0.6
T.WaterWaveSize = 0.12
T.WaterWaveSpeed = 8

local X0, X1, Z0, Z1 = -2800, 4000, -2400, 3600
-- Smooth terrain renders its surface ~2 studs above a FillBlock's top (measured), so fill
-- to SURF = -2.2 for a visible surface at about Y = -0.2, just under roads (0.4) and plazas (0.2).
local SURF = -2.2
local CH = 400

for x = X0, X1 - 1, CH do
	for z = Z0, Z1 - 1, CH do
		T:FillBlock(CF(x + CH / 2, (-20 + SURF) / 2, z + CH / 2), V3(CH, 20 + SURF, CH), M.Grass)
	end
	task.wait()
end

-- fallen leaves: noise-placed patches replacing the top layer (no height change)
local rng = Random.new(1907)
local leaves = 0
for _ = 1, 1400 do
	local x, z = rng:NextNumber(X0, X1), rng:NextNumber(Z0, 2300)
	if math.noise(x / 260, z / 260, 4.2) > -0.12 then
		T:FillCylinder(CF(x, SURF - 1.6, z), 3, rng:NextNumber(25, 70), M.LeafyGrass)
		leaves += 1
		if leaves % 150 == 0 then
			task.wait()
		end
	end
end

-- downtown is paved; the central park is grass with leaves and keeps its pond basin
T:FillBlock(CF(-40, (-8 + SURF) / 2, 20), V3(920, 8 + SURF, 920), M.Pavement)
T:FillBlock(CF(-30, (-8 + SURF) / 2, 15), V3(220, 8 + SURF, 210), M.LeafyGrass)
T:FillCylinder(CF(-90, -2, -40), 4, 27, M.Air)

-- the ravine (x -1800..-1000): rock body, then carve
local CZ = 150
T:FillBlock(CF(-1400, -36, CZ), V3(800, 56, 320), M.Slate)
local function ravineAt(x: number): (number, number)
	local u = math.clamp((-1000 - x) / 200, 0, 1) * math.clamp((x + 1800) / 220, 0, 1)
	return 50 * u, 35 + 55 * math.clamp((-1000 - x) / 200, 0, 1)
end
local carved = 0
for x = -1800, -1000, 8 do
	local depth, hw = ravineAt(x + 4)
	if depth > 1 then
		local floorHw = hw * 0.45
		local d = 0
		while d < depth do
			local dd = math.min(4, depth - d)
			local frac = (d + dd / 2) / depth
			local w = hw - (hw - floorHw) * frac
			T:FillBlock(CF(x + 4, -d - dd / 2, CZ), V3(8, dd, w * 2), M.Air)
			carved += 1
			d += 4
		end
		T:FillBlock(CF(x + 4, -depth - 3, CZ), V3(8, 2, floorHw * 2), M.Mud) -- a muddy creek bed
		T:FillBlock(CF(x + 4, -depth - 1.5, CZ), V3(8, 1.5, floorHw * 1.2), M.Water)
	end
	if carved % 200 == 0 then
		task.wait()
	end
end

----------------------------------------------------------------------------------------
-- The coast: beach and sea south of the Coast highway
----------------------------------------------------------------------------------------
local COAST = RN.CoastBounds
local HALF = 33 -- Coast highway half width
local function shore(x: number): number
	return L.shore(RN, x)
end

local STRIPE = 16
for x = X0, X1 - 1, STRIPE do
	local cx = x + STRIPE / 2
	local zs = shore(cx)
	local beach0 = RN.coastZ(math.clamp(cx, COAST.X0, COAST.X1)) + HALF + 40
	if cx < COAST.W - 80 or cx > COAST.E + 80 then
		beach0 = zs - 120 -- beyond the loop the sand simply runs down to the sea
	end
	-- sand from the beach line to the water, sloping gently
	T:FillBlock(CF(cx, (-20 + SURF) / 2, (beach0 + zs) / 2), V3(STRIPE, 20 + SURF, zs - beach0), M.Sand)
	T:FillBlock(CF(cx, SURF - 1.5, zs - 20), V3(STRIPE, 3, 40), M.Air)
	T:FillBlock(CF(cx, SURF - 3.2, zs - 20), V3(STRIPE, 0.4, 40), M.Sand)
	-- the sea
	local zEnd = Z1
	T:FillBlock(CF(cx, -12, (zs + zEnd) / 2), V3(STRIPE, 24, zEnd - zs), M.Air)
	T:FillBlock(CF(cx, -26, (zs + zEnd) / 2), V3(STRIPE, 8, zEnd - zs), M.Sand)
	T:FillBlock(CF(cx, -12.5, (zs + zEnd) / 2), V3(STRIPE, 19, zEnd - zs), M.Water)
	if (x - X0) % 400 == 0 then
		task.wait()
	end
end

----------------------------------------------------------------------------------------
-- Hills and mountains
----------------------------------------------------------------------------------------
-- inside the ring (forest.lua keeps clear of these): { x, z, radius, height }
local HILLS = {
	-- (2026-10-21: the hill at (700, -700) gave way to Uptown, the one at (2600, -600) to the
	-- Skyway; L.flattenGround levels them in a live place)
	{ -1060, -480, 100, 70 }, { -1000, 650, 90, 55 }, { -150, -950, 100, 60 }, { -430, 640, 70, 45 },
	-- the east, between the ring and the Coast highway's east side
	{ 2300, 600, 260, 120 }, { 2750, 1350, 220, 100 }, { 1950, 1500, 170, 70 },
}
L.HILLS = HILLS
local MOUNTAINS = {
	{ -2450, -1750, 320, 260 }, { -1450, -1950, 320, 240 }, { -300, -2100, 300, 220 }, { 900, -2050, 330, 250 },
	{ 2100, -1950, 300, 230 }, { 3300, -1850, 330, 270 }, { 3850, -800, 280, 220 }, { 3850, 450, 260, 200 },
	{ 3850, 1550, 240, 180 }, { -2600, -500, 260, 210 }, { -2600, 800, 240, 180 }, { -2650, 1850, 220, 150 },
}
local hrng = Random.new(611)
local function hill(x: number, z: number, r: number, h: number)
	T:FillCylinder(CF(x, h * 0.1, z), h * 0.2, r * 1.3, M.LeafyGrass) -- leafy apron
	local R = (r * r + h * h) / (2 * h) -- sphere radius giving height h over base radius r
	T:FillBall(V3(x, h - R, z), R, M.Grass)
	for k = 1, 5 do
		local a = hrng:NextNumber(0, math.pi * 2)
		local d = r * hrng:NextNumber(0.35, 0.75)
		local y = h - R + math.sqrt(math.max(0, R * R - d * d))
		T:FillBall(V3(x + math.cos(a) * d, y - r * 0.12, z + math.sin(a) * d), r * hrng:NextNumber(0.14, 0.24), if k % 2 == 0 then M.Slate else M.Rock)
	end
	T:FillBall(V3(x, h - R, z), R - 2.5, M.Grass)
end
for _, m in HILLS do
	hill(m[1], m[2], m[3], m[4])
	task.wait()
end
local function mountain(x: number, z: number, r: number, h: number)
	local steps = 5
	for k = 0, steps - 1 do
		local f = k / steps
		T:FillBall(V3(x, h * f, z), r * (1 - f * 0.8), if f < 0.6 then M.Grass else M.Rock)
	end
	T:FillBall(V3(x, h * 0.92, z), r * 0.16, M.Snow) -- a first dusting on the peaks
	for k = 1, 4 do
		local a = hrng:NextNumber(0, math.pi * 2)
		T:FillBall(V3(x + math.cos(a) * r * 0.7, h * 0.15, z + math.sin(a) * r * 0.7), r * hrng:NextNumber(0.25, 0.4), if k % 2 == 0 then M.Slate else M.Rock)
	end
end
for _, m in MOUNTAINS do
	mountain(m[1], m[2], m[3], m[4])
	task.wait()
end

----------------------------------------------------------------------------------------
-- Lighthouse Hill over the Coast highway's east tunnel, bored for the road; the valley and
-- creek under the Western Viaduct
----------------------------------------------------------------------------------------
do
	local TN = RN.Tunnel
	local zc = (TN.z0 + TN.z1) / 2
	hill(TN.x, zc, 300, 95)
	-- the bore, and an open cut either side until the hill's apron is behind (DP VEXA's cuttings)
	T:FillBlock(CF(TN.x, 22, zc), V3(84, 48, 820), M.Air)
	T:FillBlock(CF(TN.x, SURF - 1, zc), V3(84, 2, 820), M.Ground) -- floor under the road
	local VIA = RN.Viaduct
	local vz = (VIA.z1 + VIA.z2) / 2
	for x = -2700, -1700, 20 do
		local u = math.clamp(1 - math.abs(x - VIA.x) / 900, 0, 1)
		local w = 200 + 160 * u
		T:FillBlock(CF(x + 10, -5, vz), V3(20, 8, w), M.Air) -- shallow valley
		T:FillBlock(CF(x + 10, -13, vz), V3(20, 10, w * 0.55), M.Air) -- creek bed
		T:FillBlock(CF(x + 10, -19, vz), V3(20, 2, w * 0.4), M.Mud)
		T:FillBlock(CF(x + 10, -16.5, vz), V3(20, 3, w * 0.28), M.Water)
		task.wait()
	end
end

----------------------------------------------------------------------------------------
-- Leafy verges beside the ring and the old connectors (never across junctions, lots or
-- crossings). The coast roads, the beach side and the suburbs get none.
----------------------------------------------------------------------------------------
local degree = {}
for _, e in RN.Edges do
	degree[e.a] = (degree[e.a] or 0) + 1
	degree[e.b] = (degree[e.b] or 0) + 1
end
local junctions = {}
for name, n in degree do
	if n >= 3 then
		table.insert(junctions, RN.Nodes[name])
	end
end
local NOBANK = {
	{ -470, 410, -420, 440 }, -- downtown grid
	{ -180, 120, -780, -455 }, -- venue
	{ 340, 600, -700, -400 }, -- police HQ frontage
	{ 440, 640, -320, -40 }, -- car wash and the east lots
	{ -360, 60, 410, 660 }, -- home lot and upgrade shop frontage
	{ 620, 1500, -90, 1010 }, -- stunt park
	{ -600, -480, -1600, 1000 }, -- railway and the service road crossings
	{ -560, -470, -1080, -460 }, -- industrial gates on the service road
	{ -1300, -1000, 30, 270 }, -- ravine rims (bridge, ravine jump)
	{ -1080, -1040, -130, 470 }, -- ravine jump road
}
local SKIP = { Coast = true, Beach = true, Marina = true, Maple = true, Oak = true, Elm = true, Birch = true, Pine = true }
local function blocked(p: Vector3): boolean
	for _, b in NOBANK do
		if p.X > b[1] and p.X < b[2] and p.Z > b[3] and p.Z < b[4] then
			return true
		end
	end
	for _, j in junctions do
		if (L.flat(j) - L.flat(p)).Magnitude < 55 then
			return true
		end
	end
	return false
end
local banks = 0
for _, ch in RN.Chains do
	if SKIP[ch.name] then
		continue
	end
	local n = #ch.nodes
	local count = if ch.closed then n else n - 1
	local off = ch.width / 2 + (if ch.kind == "highway" then 9 else 5)
	for i = 1, count do
		if ch.gapAfter and ch.nodes[i] == ch.gapAfter then
			continue
		end
		local a, b = RN.Nodes[ch.nodes[i]], RN.Nodes[ch.nodes[i % n + 1]]
		if a.Y > 0.5 or b.Y > 0.5 then
			continue -- overpass
		end
		local dir = L.flat(b - a)
		local len = dir.Magnitude
		dir = dir.Unit
		local right = dir:Cross(Vector3.yAxis)
		local s = 0
		while s < len do
			local seg = math.min(16, len - s)
			for _, side in { -1, 1 } do
				local c = a + dir * (s + seg / 2) + right * side * off
				if not blocked(c) then
					T:FillBlock(CFrame.lookAt(V3(c.X, SURF + 0.4, c.Z), V3(c.X, SURF + 0.4, c.Z) + dir), V3(5, 1.2, seg + 2), M.LeafyGrass)
					banks += 1
				end
			end
			s += 16
		end
		if banks % 150 == 0 then
			task.wait()
		end
	end
end

-- last: no terrain over any road surface (the verges and hills above would otherwise bury
-- the low inner edge of the ring's banked corners; user, 2026-10-21: "the outside highway
-- has grass covering the street ground")
local cuts = L.cutTerrainForRoads(RN, 3)

return string.format("terrain: %dx%d, leaf patches %d, ravine blocks %d, hills %d, mountains %d, verge pieces %d, road cuts %d", X1 - X0, Z1 - Z0, leaves, carved, #HILLS, #MOUNTAINS, banks, cuts)
