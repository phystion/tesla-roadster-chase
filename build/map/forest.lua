-- build/map/forest.lua: the FOREST, everything between the districts (fall, 2026-10-20):
-- autumn trees (Beach City meshes recoloured orange/red/yellow, fallprops.lua) lining the
-- highways and the country roads and filling the open land in noise-driven stands, bushes,
-- grass clumps and fallen trees (the North Pole template's), wooden power lines
-- with sagging Beam wires along the connectors, street lamps on the connectors outside
-- downtown, the ravine jump (the old canyon jump: a snowy track that dead-ends at the
-- ravine, kicker on the north rim, landing on the south rim).
-- Replaces desert.lua (cacti, rocks, palms are gone).
-- Owns Map.Forest and Map.StuntGates.CanyonJump(2); removes Map.Desert and Map.Props.Aurora.
-- Run after terrain.lua, npprops.lua and the district builders (it keeps clear of them).

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material
local TOP = RN.ROAD_TOP
local UP = Vector3.yAxis
local NP = ServerStorage.MapProps.NorthPole -- power poles, fallen trees
local FALL = ServerStorage.MapProps.Fall

local map = L.map()
local old = map:FindFirstChild("Desert")
if old then
	old:Destroy()
end
local forest = L.folder(map, "Forest", true)
for _, n in { "CanyonJump", "CanyonJump2" } do
	local g = map.StuntGates:FindFirstChild(n)
	if g then
		g:Destroy()
	end
end
local report = {}
local rng = Random.new(2026)

----------------------------------------------------------------------------------------
-- Ravine jump (gates keep the stunt name CanyonJump)
----------------------------------------------------------------------------------------
do
	local f = L.model(forest, "RavineJump")
	local X = -1060
	local RIM_N, RIM_S = 98.5, 201.5 -- ravine rims at x = -1060 (terrain.lua: centre 150, half-width 51.5)
	local track = { Name = "JumpRoad", Material = MAT.Ground, Color = C.Dirt, Parent = f }
	L.beam(V3(X, TOP, -92), V3(X, TOP, RIM_N - 38), 28, 1.5, UP, track, 0)
	L.beam(V3(X, TOP, RIM_S + 46), V3(X, TOP, 436), 28, 1.5, UP, track, 0)
	local function ramp(a: Vector3, b: Vector3, name: string)
		local look = (b - a).Unit
		local right = look:Cross(UP).Unit
		local up = right:Cross(look).Unit
		L.beam(a, b, 30, 2, up, { Name = name, Material = MAT.WoodPlanks, MaterialVariant = L.MV.Planks, Color = Color3.fromRGB(130, 100, 76), Parent = f, Tags = { "Ramp" } }, 0)
		local hi = if a.Y > b.Y then a else b
		-- (no Crib under the high end since 2026-11-07: its flat top stuck 1.5 studs up through the kicker 8 studs before the lip; user, on the
		-- kicker: "remove this part on the ramp and any other ramp with it")
		L.litFinish(L.beam(hi + up * 0.12, hi + up * 0.12 - look * 1.4 * (if hi == b then 1 else -1), 30, 0.25, up, { Material = MAT.SmoothPlastic, Color = C.Red, Parent = f, CanCollide = false, CanQuery = false, CastShadow = false }, 0)) -- lit, no Neon
	end
	ramp(V3(X, TOP, RIM_N - 38), V3(X, TOP + 14, RIM_N - 1), "Kicker")
	ramp(V3(X, TOP + 9, RIM_S - 8), V3(X, TOP, RIM_S + 46), "Landing")
	-- warning lamps either side of the kicker and the landing
	for _, z in { RIM_N - 30, RIM_S + 40 } do
		for _, s in { -1, 1 } do
			L.lamp(f, V3(X + s * 19, TOP, z), V3(-s, 0, 0), { height = 14, arm = 3, color = C.Lamp, light = s == 1, range = 40, name = "RampLamp" })
		end
	end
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
	table.insert(report, string.format("RavineJump: %d parts", L.count(f)))
end

----------------------------------------------------------------------------------------
-- Keep-out: districts, set pieces, the railway, hills, the ravine
----------------------------------------------------------------------------------------
local AVOID = {
	{ -480, 430, -430, 450 }, -- downtown
	{ -190, 130, -775, -455 }, -- venue and showroom
	{ 365, 585, -665, -410 }, -- police HQ
	{ 450, 640, -110, -30 }, -- car wash
	{ 615, 1505, -95, 1015 }, -- stunt park
	{ 486, 1216, -1024, -808 }, -- sky park (build/map/skypark.lua, 2026-11-07)
	{ -515, -285, -1055, -465 }, -- industrial
	{ -345, 295, 425, 675 }, -- home and upgrade
	{ -578, -542, -1600, 1000 }, -- railway
	{ -1085, -1035, -140, 480 }, -- ravine jump road
	{ -1820, -985, 25, 275 }, -- ravine
	{ -980, -90, 1480, 1880 }, -- suburbs (suburbs.lua plants its own)
	{ 2230, 2970, 2100, 2700 }, -- harbour
	{ -2710, -1690, 800, 1200 }, -- the valley under the Western Viaduct
	{ 3240, 3360, 180, 1520 }, -- the east tunnel's cutting
}
for _, z in L.load("build/map/stuntzones.lua") do
	table.insert(AVOID, { z[1], z[2], z[3], z[4] }) -- citystunts.lua's wall rides, loops and jumps
end
local HILLS = {
	{ -1060, -480, 100 }, { -1000, 650, 90 }, { -150, -950, 100 }, { 700, -700, 110 }, { -430, 640, 70 },
	{ 2300, 600, 260 }, { 2750, 1350, 220 }, { 1950, 1500, 170 }, { 2600, -600, 200 },
	{ 3300, 850, 300 }, -- Lighthouse Hill over the east tunnel
}
local COAST = RN.CoastBounds
local function beachSide(p: Vector3): boolean
	-- south of the Coast highway's beach stretch (beach, boardwalk, sea)
	local z = RN.coastZ(math.clamp(p.X, COAST.X0, COAST.X1))
	if p.X > -80 and p.X < 2190 and p.Z > z - 165 then
		return true -- the beachfront buildings on the land side
	end
	return p.Z > z + 30
end
local function roadClearance(p: Vector3): number
	local best = math.huge
	local fp = V3(p.X, 0, p.Z)
	for _, e in RN.Edges do
		local a, b = RN.Nodes[e.a], RN.Nodes[e.b]
		a, b = V3(a.X, 0, a.Z), V3(b.X, 0, b.Z)
		local d = b - a
		local t = math.clamp((fp - a):Dot(d) / d:Dot(d), 0, 1)
		local dist = (fp - (a + d * t)).Magnitude - e.width / 2
		if dist < best then
			best = dist
		end
	end
	return best
end
local function free(p: Vector3, margin: number): boolean
	if beachSide(p) then
		return false
	end
	for _, r in AVOID do
		if p.X > r[1] - margin and p.X < r[2] + margin and p.Z > r[3] - margin and p.Z < r[4] + margin then
			return false
		end
	end
	for _, h in HILLS do
		if (V3(p.X, 0, p.Z) - V3(h[1], 0, h[2])).Magnitude < h[3] * 1.3 + margin then
			return false
		end
	end
	return true
end

----------------------------------------------------------------------------------------
-- Trees
----------------------------------------------------------------------------------------
local treesF = L.folder(forest, "Pines")
local placed = {} -- grid hash for spacing
local CELL = 16
local function key(x: number, z: number): string
	return math.floor(x / CELL) .. "," .. math.floor(z / CELL)
end
local function spaced(p: Vector3, minD: number): boolean
	local cx, cz = math.floor(p.X / CELL), math.floor(p.Z / CELL)
	for dx = -1, 1 do
		for dz = -1, 1 do
			local q = placed[(cx + dx) .. "," .. (cz + dz)]
			if q and (L.flat(q) - L.flat(p)).Magnitude < minD then
				return false
			end
		end
	end
	return true
end
local nTrees, nShadow = 0, 0
local function tree(p: Vector3, scale: number, near: boolean)
	local proto = if rng:NextNumber() < 0.6 then FALL.Tree1 else FALL.Tree3
	local m = L.fallTree(proto, V3(p.X, -0.6, p.Z), rng, scale, treesF)
	if not near then
		for _, d in m:GetChildren() do
			if d:IsA("BasePart") then
				d.CastShadow = false
			end
		end
	else
		nShadow += 1
	end
	placed[key(p.X, p.Z)] = p
	nTrees += 1
	if nTrees % 60 == 0 then
		task.wait()
	end
end

-- 1. belts along every chain outside downtown: 2-3 loose rows beyond the road edge
for _, ch in RN.Chains do
	local n = #ch.nodes
	local count = if ch.closed then n else n - 1
	local edgeOff = ch.width / 2 + (if ch.kind == "highway" then 22 else 16)
	for i = 1, count do
		local a, b = RN.Nodes[ch.nodes[i]], RN.Nodes[ch.nodes[i % n + 1]]
		local dir = L.flat(b - a)
		local len = dir.Magnitude
		dir = dir.Unit
		local right = dir:Cross(UP)
		local s = rng:NextNumber(0, 20)
		while s < len do
			for _, side in { -1, 1 } do
				if rng:NextNumber() < 0.7 then
					local off = edgeOff + rng:NextNumber(0, 50)
					local p = a + dir * s + right * side * off
					p = V3(p.X, 0, p.Z)
					if free(p, 8) and roadClearance(p) > edgeOff - ch.width / 2 - 4 and spaced(p, 15) then
						tree(p, rng:NextNumber(1.0, 1.6), true)
					end
				end
			end
			s += rng:NextNumber(16, 30)
		end
	end
end
local belt = nTrees

-- 2. stands inside the ring (noise-shaped) and the wild woods outside it
local RING = RN.RingBounds
local stands = 0
for _ = 1, 14000 do
	local p = V3(rng:NextNumber(-2700, 3900), 0, rng:NextNumber(-2300, 2400))
	local inside = p.X > RING.W and p.X < RING.E and p.Z > RING.N and p.Z < RING.S
	local nz = math.noise(p.X / 380, p.Z / 380, 0.37)
	local want = if inside then nz > 0.05 else nz > -0.15
	if want and free(p, 10) and spaced(p, if inside then 20 else 26) and roadClearance(p) > 30 then
		tree(p, rng:NextNumber(1.1, 1.8), false)
		stands += 1
		if stands >= 1300 then
			break
		end
	end
end

-- 3. bushes and fallen trees along the belts
local underF = L.folder(forest, "Undergrowth")
local nBush, nFallen = 0, 0
for _ = 1, 6000 do
	local p = V3(rng:NextNumber(-2400, 3600), 0, rng:NextNumber(-1500, 2300))
	local c = roadClearance(p)
	if c > 14 and c < 70 and free(p, 6) and spaced(p, 9) then
		if rng:NextNumber() < 0.9 then
			if rng:NextNumber() < 0.45 then
				L.fallTree(FALL.Bush, V3(p.X, -0.3, p.Z), rng, rng:NextNumber(1.3, 2.2), underF)
			else
				local g = FALL["Grass" .. rng:NextInteger(1, 4)]
				L.fallTree(g, V3(p.X, -0.4, p.Z), rng, rng:NextNumber(1.2, 2.2), underF)
			end
			nBush += 1
		else
			L.place(NP.FallenTree, V3(p.X, -0.4, p.Z), rng:NextNumber(0, 6.28), rng:NextNumber(1.2, 2), underF)
			nFallen += 1
		end
		placed[key(p.X, p.Z)] = p
		if nBush >= 700 then
			break
		end
	end
end
table.insert(report, string.format("trees %d (road belts %d, stands %d; %d cast shadows), bushes/grass %d, fallen trees %d", nTrees, belt, stands, nShadow, nBush, nFallen))

----------------------------------------------------------------------------------------
-- Power lines and connector lamps (outside downtown)
----------------------------------------------------------------------------------------
local wiresF = L.folder(forest, "PowerLines")
local lampsF = L.folder(forest, "RoadLamps")
local function inside(p: Vector3, box: { number }): boolean
	return p.X > box[1] and p.X < box[2] and p.Z > box[3] and p.Z < box[4]
end
local NO_POLE = {
	{ -480, 430, -430, 450 }, { -190, 130, -775, -455 }, { 365, 585, -665, -410 }, { 450, 640, -110, -30 },
	{ 615, 1505, -95, 1015 }, { -345, 295, 425, 675 }, { -578, -542, -1600, 1000 }, { -1820, -985, 25, 275 },
	{ -980, -90, 1480, 1880 },
}
local function blockedPole(p: Vector3): boolean
	for _, b in NO_POLE do
		if inside(p, b) then
			return true
		end
	end
	return false
end
local poles, wires, lamps = 0, 0, 0
local WIRED = { North = 1, West = -1, South = 1, East = -1, Desert = 1, Detour = -1, Service = 1, Beach = 1, Marina = -1 }
local LIT_ROADS = { North = true, West = true, South = true, East = true, Beach = true, Marina = true, Maple = true, Oak = true, Elm = true, Birch = true, Pine = true }
for _, ch in RN.Chains do
	local side = WIRED[ch.name]
	if side then
		local prev
		local n = #ch.nodes
		local carry = 0
		for i = 1, n - 1 do
			local a, b = RN.Nodes[ch.nodes[i]], RN.Nodes[ch.nodes[i + 1]]
			local dir = L.flat(b - a)
			local len = dir.Magnitude
			dir = dir.Unit
			local right = dir:Cross(UP)
			local s = carry
			while s < len do
				local base = a + dir * s
				local pPole = V3(base.X, 0, base.Z) + right * side * (ch.width / 2 + 12)
				if not blockedPole(pPole) and roadClearance(pPole) > 8 then
					local yaw = math.atan2(-dir.X, -dir.Z)
					local m = L.place(NP.PowerPole, pPole, yaw, 1, wiresF)
					poles += 1
					if prev and (prev.pos - pPole).Magnitude < 130 then
						for _, an in { "WireA", "WireB" } do
							local a0 = prev.model:FindFirstChild(an, true)
							local a1 = m:FindFirstChild(an, true)
							if a0 and a1 then
								a0.Axis = Vector3.new(0, -1, 0)
								a1.Axis = Vector3.new(0, -1, 0)
								local beam = Instance.new("Beam")
								beam.Name = "Wire"
								beam.Attachment0 = a0
								beam.Attachment1 = a1
								beam.Color = ColorSequence.new(Color3.fromRGB(14, 14, 16))
								beam.Width0, beam.Width1 = 0.14, 0.14
								beam.FaceCamera = true
								beam.Segments = 12
								beam.CurveSize0, beam.CurveSize1 = 6, -6
								beam.LightInfluence = 1
								beam.Transparency = NumberSequence.new(0)
								beam.Parent = a0.Parent
								wires += 1
							end
						end
					end
					prev = { model = m, pos = pPole }
				else
					prev = nil
				end
				s += 90
			end
			carry = s - len
		end
	end
end
-- street lamps every 90 studs on the paved connectors and suburb streets (every other lit)
for _, ch in RN.Chains do
	if LIT_ROADS[ch.name] then
		local side = -(WIRED[ch.name] or 1) -- opposite the power line
		local n = #ch.nodes
		local carry = 45
		for i = 1, n - 1 do
			local a, b = RN.Nodes[ch.nodes[i]], RN.Nodes[ch.nodes[i + 1]]
			local dir = L.flat(b - a)
			local len = dir.Magnitude
			dir = dir.Unit
			local right = dir:Cross(UP)
			local s = carry
			while s < len do
				local base = a + dir * s
				local pl = V3(base.X, TOP, base.Z) + right * side * (ch.width / 2 + 4)
				if not blockedPole(pl) and roadClearance(pl) > 2 then
					L.lamp(lampsF, pl, -right * side, { height = 22, arm = 7, color = C.Lamp, light = lamps % 2 == 0, range = 55, name = "RoadLamp" })
					lamps += 1
				end
				s += 90
			end
			carry = s - len
		end
	end
end
table.insert(report, string.format("power poles %d, wire beams %d, road lamps %d", poles, wires, lamps))

do -- no aurora in fall
	local a = map.Props:FindFirstChild("Aurora")
	if a then
		a:Destroy()
	end
end

L.sanitize(forest)
table.insert(report, "Forest total parts: " .. L.count(forest))
return table.concat(report, "\n")
