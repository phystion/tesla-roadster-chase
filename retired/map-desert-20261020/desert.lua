-- build/map/desert.lua: desert dressing and the canyon jump. The canyon jump road (dirt,
-- not in the RoadNetwork: it dead-ends at the canyon) leaves the west connector at W_1
-- (x = -1060), launches off a kicker on the north rim and lands on the south rim.
-- Rock groups and cacti come from the vetted props in ServerStorage.MapProps.
-- Owns Map.Desert and Map.StuntGates.CanyonJump(2). Run after terrain.lua.

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material
local TOP = RN.ROAD_TOP
local UP = Vector3.yAxis

local map = L.map()
local desert = L.folder(map, "Desert", true)
for _, n in { "CanyonJump", "CanyonJump2" } do
	local old = map.StuntGates:FindFirstChild(n)
	if old then
		old:Destroy()
	end
end
local props = ServerStorage:FindFirstChild("MapProps")
assert(props, "ServerStorage.MapProps missing: run build/map/props.lua")
local report = {}

----------------------------------------------------------------------------------------
-- Canyon jump road
----------------------------------------------------------------------------------------
do
	local f = L.model(desert, "CanyonJump")
	local X = -1060
	local RIM_N, RIM_S = 98.5, 201.5 -- canyon rims at x = -1060 (terrain.lua: centre 150, half-width 51.5)
	local dirt = { Name = "JumpRoad", Material = MAT.Ground, Color = C.Dirt, Parent = f }
	L.beam(V3(X, TOP, -92), V3(X, TOP, RIM_N - 38), 28, 1.5, UP, dirt, 0)
	L.beam(V3(X, TOP, RIM_S + 46), V3(X, TOP, 436), 28, 1.5, UP, dirt, 0)
	local function ramp(a: Vector3, b: Vector3, name: string)
		local look = (b - a).Unit
		local right = look:Cross(UP).Unit
		local up = right:Cross(look).Unit
		L.beam(a, b, 30, 2, up, { Name = name, Material = MAT.Wood, Color = Color3.fromRGB(150, 110, 78), Parent = f, Tags = { "Ramp" } }, 0)
		local hi = if a.Y > b.Y then a else b
		local hb = hi.Y - 1.5
		L.part({ Name = "Crib", Size = V3(28, hb + 6, 8), CFrame = CF(hi.X, (hb - 6) / 2, hi.Z + (if hi == b then -4 else 4) * math.sign(b.Z - a.Z)), Material = MAT.Wood, Color = Color3.fromRGB(120, 86, 60), Parent = f })
		L.beam(hi + up * 0.12, hi + up * 0.12 - look * 1.4 * (if hi == b then 1 else -1), 30, 0.25, up, { Material = MAT.Neon, Color = C.Red, Parent = f, CanCollide = false, CanQuery = false, CastShadow = false }, 0)
	end
	-- kicker: 36 long, rising 14 to the north rim; landing: from 9 high just over the south rim
	ramp(V3(X, TOP, RIM_N - 38), V3(X, TOP + 14, RIM_N - 1), "Kicker")
	ramp(V3(X, TOP + 9, RIM_S - 8), V3(X, TOP, RIM_S + 46), "Landing")
	local function gate(stunt: string, order: number, z0: number, z1: number)
		local fo = map.StuntGates:FindFirstChild(stunt) or L.folder(map.StuntGates, stunt)
		local g = L.zone({ Name = "Gate" .. order, Size = V3(40, 40, z1 - z0), CFrame = CF(X, 26, (z0 + z1) / 2), Parent = fo, CanTouch = true, Tags = { "StuntGate" } })
		g:SetAttribute("Stunt", stunt)
		g:SetAttribute("Order", order)
		g:SetAttribute("Reward", 100)
		g:SetAttribute("Window", 4)
	end
	gate("CanyonJump", 1, RIM_N - 20, RIM_N + 4)
	gate("CanyonJump", 2, RIM_S - 8, RIM_S + 30)
	gate("CanyonJump2", 1, RIM_S - 8, RIM_S + 30)
	gate("CanyonJump2", 2, RIM_N - 20, RIM_N + 4)
	table.insert(report, string.format("CanyonJump: %d parts, gap %.0f (kicker top z %.0f, landing top z %.0f)", L.count(f), (RIM_S - 8) - (RIM_N - 1), RIM_N - 1, RIM_S - 8))
end

----------------------------------------------------------------------------------------
-- Rock groups and cacti (kept clear of roads, set pieces and the canyon)
----------------------------------------------------------------------------------------
local rockPieces = {}
for _, d in props.Rocks:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(rockPieces, d)
	end
end
local rng = Random.new(2026)

local AVOID = {
	{ -500, 420, -440, 480 }, -- city
	{ -170, 115, -715, -460 }, -- venue
	{ 370, 575, -660, -420 }, -- police HQ
	{ 460, 620, -100, -30 }, -- car wash
	{ 620, 1490, -80, 1000 }, -- stunt park
	{ -1800, -980, 30, 270 }, -- canyon
	{ -600, -440, -1200, -1100 }, -- underpass
}
local MESAS = { { -1060, -480, 135 }, { -1000, 650, 120 }, { -150, -950, 135 }, { 700, -700, 150 }, { -400, 600, 110 } }
local RING = RN.RingBounds
local function clear(p: Vector3, margin: number): boolean
	-- inside the ring's inner edge
	if p.X < RING.W + 50 or p.X > RING.E - 50 or p.Z < RING.N + 50 or p.Z > RING.S - 50 then
		return false
	end
	for _, r in AVOID do
		if p.X > r[1] - margin and p.X < r[2] + margin and p.Z > r[3] - margin and p.Z < r[4] + margin then
			return false
		end
	end
	for _, m in MESAS do
		if (V3(p.X, 0, p.Z) - V3(m[1], 0, m[2])).Magnitude < m[3] + margin then
			return false
		end
	end
	local q = RN.nearestOnRoad(p)
	if (L.flat(q) - L.flat(p)).Magnitude < 24 + margin then
		return false
	end
	if math.abs(p.X - (-560)) < 12 + margin or math.abs(p.X - (-1060)) < 18 + margin and p.Z > -100 and p.Z < 450 then
		return false
	end
	return true
end

local rocks = L.folder(desert, "Rocks")
local groups = 0
local tries = 0
while groups < 16 and tries < 400 do
	tries += 1
	local c = V3(rng:NextNumber(RING.W, RING.E), 0, rng:NextNumber(RING.N, RING.S))
	if clear(c, 40) then
		groups += 1
		local g = L.model(rocks, "RockGroup")
		for _ = 1, rng:NextInteger(3, 5) do
			local src = rockPieces[rng:NextInteger(1, #rockPieces)]
			local r = src:Clone()
			local s = rng:NextNumber(0.5, 1.4)
			r.Size = r.Size * s
			local off = V3(rng:NextNumber(-25, 25), 0, rng:NextNumber(-25, 25))
			r.CFrame = CF(c + off + V3(0, r.Size.Y * 0.35, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
			r.Anchored = true
			r.CanCollide = true
			r.CanQuery = true
			r.Parent = g
		end
		g:SetAttribute("AssetId", props.Rocks:GetAttribute("AssetId"))
	end
end

local cacti = L.folder(desert, "Cacti")
local nCacti = 0
tries = 0
while nCacti < 70 and tries < 1500 do
	tries += 1
	local p = V3(rng:NextNumber(RING.W, RING.E), 0, rng:NextNumber(RING.N, RING.S))
	if clear(p, 8) then
		nCacti += 1
		local key = if rng:NextNumber() < 0.6 then "Cactus" else "Cactuses"
		local m = props[key]:Clone()
		m:ScaleTo(rng:NextNumber(0.8, 1.6))
		local cf, size = m:GetBoundingBox()
		local lift = m:GetPivot().Position.Y - (cf.Position.Y - size.Y / 2)
		m:PivotTo(CF(p.X, lift - 0.3, p.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		m.Parent = cacti
	end
end
-- a few palms along the connectors near the city
local palms = L.folder(desert, "Palms")
local nPalms = 0
for _, e in RN.Edges do
	if e.road == "North" or e.road == "South" or e.road == "East" or e.road == "West" then
		local a, b = RN.Nodes[e.a], RN.Nodes[e.b]
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local right = dir:Cross(UP)
		local d = 40
		while d < len - 30 do
			for _, s in { -1, 1 } do
				local p = a + dir * d + right * s * 30
				if clear(p, -30) and (L.flat(RN.nearestOnRoad(p)) - L.flat(p)).Magnitude > 24 then
					local m = props.PalmSimple:Clone()
					m:ScaleTo(rng:NextNumber(0.9, 1.2))
					local cf, size = m:GetBoundingBox()
					local lift = m:GetPivot().Position.Y - (cf.Position.Y - size.Y / 2)
					m:PivotTo(CF(p.X, lift, p.Z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
					m.Parent = palms
					nPalms += 1
				end
			end
			d += 120
		end
	end
end

L.sanitize(desert)
table.insert(report, string.format("rock groups %d, cacti %d, palms %d", groups, nCacti, nPalms))
table.insert(report, "Desert total parts: " .. L.count(desert))
return table.concat(report, "\n")
