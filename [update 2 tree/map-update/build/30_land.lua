-- map-update/build/30_land.lua: the new land dressed as the OLD countryside is (build/map/forest.lua's rules and the
-- old land's measured numbers: tools/land_census.lua), so the expansion reads as more of the same map.
--   Old countryside, measured 2026-11-14: trees 75 per 1,000 x 1,000 studs: 41.8 per 1,000 studs of road standing
--   within 80 studs of it (the belts), 51 per 1,000 x 1,000 in the open; Tree1 59 % / Tree3 41 %, mean scale 1.38;
--   undergrowth 17 per 1,000 x 1,000 (bushes 41 %, grass clumps 50 %, fallen trees 9 %), all beside roads.
--   * BELTS along every new road (forest.lua's own: a tree every 16-30 studs each side with a chance, 16 / 22 studs
--     off a road's / an expressway's edge + 0..50, at least 15 apart, scale 1.0-1.6, casting shadows), also where
--     the new roads run over old land
--   * STANDS in the open (forest.lua's noise field: math.noise(x / 380, z / 380, 0.37) > -0.15, at least 26 apart,
--     30 from any road, scale 1.1-1.8, no shadows), new land only (the old land has its own)
--   * more trees ON SLOPES: the rim's foot and the new hills
--   * UNDERGROWTH beside the new roads (14-70 studs off them)
--   * the same kinds in the same shares (Tree1 60 %, Tree3 40 %: ServerStorage.MapProps.Fall, placed by lib.lua's
--     L.fallTree: grounded, the autumn palette L.C.Fall)
-- Kept clear: the roads and their lamps, the railway, the sites, the lots, the parking areas, the STUNT SITES
-- (world.lua W.StuntSites), the jump mounds and the rock outcrops.
-- Trees are Models named Tree1 / Tree3 with a Trunk: 60_finish.lua tags them Breakable (Kind Tree) with
-- breakables.lua's own measures. RenderFidelity Automatic (as the old trees: tag PerfLodAuto).
-- Owns Map.Expansion.Forest / Undergrowth / Jumps. Run after 10_terrain.lua and the road builders.
local G = ...
G.check("30_land")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local L = G.lib()
local RN = G.roads()
local W = G.load("build/world.lua", G)
local K = G.load("build/kit.lua", G, L)
local RL = G.load("src/ReplicatedStorage/Shared/RailLine.lua")
local XP = RN.Expansion
local N = RN.Nodes
local V3 = Vector3.new
local UP = Vector3.yAxis
local MAT = Enum.Material
local FALL = ServerStorage.MapProps.Fall
local NP = ServerStorage.MapProps.NorthPole
local map = L.map()

local TARGET = { beltChance = 0.56, stands = 51, slopes = 240, undergrowth = 450 } -- stands: per 1,000 x 1,000 of open land

local state = { phase = "start", trees = 0 }
_G.MU_Land = state
G.waypoint("Before map update land")
local root = K.rootLand()
for _, old in { "Groves" } do -- (an earlier run's folder name)
	local f = root:FindFirstChild(old)
	if f then
		f:Destroy()
	end
end
local forestF = K.own(root, "Forest")
local underF = K.own(root, "Undergrowth")
local jumpsF = root:FindFirstChild("Jumps") or K.own(root, "Jumps")
local corr = W.corridors()
W.outcrops()
local rng = Random.new(2026)
local report = {}
local function say(fmt: string, ...)
	table.insert(report, string.format(fmt, ...))
end

-- what a tree keeps clear of -------------------------------------------------------------------------
-- every road (old and new, not in a tunnel): the distance past its edge, up to 150
local grid = {}
for _, e in RN.Edges do
	if e.deck ~= "tunnel" then
		local a, b = N[e.a], N[e.b]
		for cx = math.floor((math.min(a.X, b.X) - 150) / 128), math.floor((math.max(a.X, b.X) + 150) / 128) do
			for cz = math.floor((math.min(a.Z, b.Z) - 150) / 128), math.floor((math.max(a.Z, b.Z) + 150) / 128) do
				local k = cx * 4096 + cz
				grid[k] = grid[k] or {}
				table.insert(grid[k], { a.X, a.Z, b.X, b.Z, e.width / 2, e.deck == "air" })
			end
		end
	end
end
local function roadDist(x: number, z: number): (number, boolean)
	local best, air = 150, false
	for _, s in grid[math.floor(x / 128) * 4096 + math.floor(z / 128)] or {} do
		local vx, vz = s[3] - s[1], s[4] - s[2]
		local t = math.clamp(((x - s[1]) * vx + (z - s[2]) * vz) / (vx * vx + vz * vz), 0, 1)
		local d = math.sqrt((x - s[1] - vx * t) ^ 2 + (z - s[2] - vz * t) ^ 2) - s[5]
		if d < best then
			best, air = d, s[6]
		end
	end
	return best, air
end
local railPts = {}
for d = 0, RL.Length, 16 do
	table.insert(railPts, RL.point(d))
end
local function railDist(x: number, z: number): number
	local best = math.huge
	for _, p in railPts do
		local dd = (p.X - x) ^ 2 + (p.Z - z) ^ 2
		if dd < best then
			best = dd
		end
	end
	return math.sqrt(best)
end
-- the built-up boxes of the old map (no new trees in them) and Northgate's lots
local CITY = { { -600, 600, -700, 520 }, { -200, 320, 420, 700 }, { -700, -280, -1060, -460 }, { 380, 1580, -1300, -90 }, { 560, 1560, -90, 1040 },
	{ -980, -150, 1440, 1960 }, { -1700, 3050, 1990, 2800 } }
local function inCity(x: number, z: number): boolean
	for _, b in CITY do
		if x > b[1] and x < b[2] and z > b[3] and z < b[4] then
			return true
		end
	end
	return false
end
-- the ground: terrain only (nil when a part, a deck or water is what lies under the sky there), and its slope
local skyParams = RaycastParams.new()
skyParams.FilterType = Enum.RaycastFilterType.Exclude
skyParams.FilterDescendantsInstances = { forestF, underF }
skyParams.IgnoreWater = false
local function ground(x: number, z: number): number?
	local r = workspace:Raycast(V3(x, 700, z), V3(0, -820, 0), skyParams)
	if r and r.Instance == workspace.Terrain and r.Material ~= MAT.Water then
		return r.Position.Y
	end
	return nil
end
local function slopeAt(x: number, z: number): number?
	local a, b, c, d = ground(x - 4, z), ground(x + 4, z), ground(x, z - 4), ground(x, z + 4)
	if not (a and b and c and d) then
		return nil
	end
	return math.max(math.abs(b - a), math.abs(d - c)) / 8
end
-- margin: studs kept from any road's edge; rim: how far up the rim's slope; steep: the slope allowed
local function okSpot(x: number, z: number, margin: number, rim: number, steep: number, newOnly: boolean): boolean
	if newOnly and W.oldDist(x, z) < 24 then
		return false
	end
	if inCity(x, z) or W.siteAt(x, z, 14) then
		return false
	end
	local d, air = roadDist(x, z)
	if d < margin or (air and d < 14) then
		return false
	end
	if (W.zoneDist(x, z)) < 30 or railDist(x, z) < 30 then
		return false
	end
	if W.rimDist(x, z) > rim or W.rockAt(x, z) or W.bumpAt(W.Mounds, x, z) > 0.3 then
		return false
	end
	local s = slopeAt(x, z)
	return s ~= nil and s <= steep
end

-- placing -----------------------------------------------------------------------------------------------
local placed = {} -- spacing hash, 16-stud cells (the old trees are in it too)
local function mark(x: number, z: number)
	placed[math.floor(x / 16) * 4096 + math.floor(z / 16)] = V3(x, 0, z)
end
local function spaced(x: number, z: number, minD: number): boolean
	local cx, cz = math.floor(x / 16), math.floor(z / 16)
	local reach = math.ceil(minD / 16)
	for dx = -reach, reach do
		for dz = -reach, reach do
			local q = placed[(cx + dx) * 4096 + (cz + dz)]
			if q and (q.X - x) ^ 2 + (q.Z - z) ^ 2 < minD * minD then
				return false
			end
		end
	end
	return true
end
for _, m in map:GetDescendants() do
	if m:IsA("Model") and (m.Name == "Tree1" or m.Name == "Tree3") and not m:IsDescendantOf(root) then
		local p = m:GetPivot().Position
		mark(p.X, p.Z)
	end
end
local nTrees, nShadow = 0, 0
local kinds = { Tree1 = 0, Tree3 = 0 }
local function tree(x: number, z: number, scale: number, parent: Instance, shadow: boolean)
	local proto = if rng:NextNumber() < 0.6 then FALL.Tree1 else FALL.Tree3
	local m = L.fallTree(proto, V3(x, 0, z), rng, scale, parent)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CastShadow = shadow
			p.CanTouch = false
			if p:IsA("MeshPart") then
				p.RenderFidelity = Enum.RenderFidelity.Automatic
				CollectionService:AddTag(p, "PerfLodAuto")
			end
		end
	end
	if shadow then
		nShadow += 1
	end
	kinds[proto.Name] += 1
	mark(x, z)
	nTrees += 1
	state.trees = nTrees
	if nTrees % 50 == 0 then
		task.wait()
	end
end

-- 1. belts along the new roads (forest.lua's belt, at the old land's measured density) ----------------------------
state.phase = "belts"
local beltF = L.folder(forestF, "Belt", true)
local beltLen = 0
for i = XP.FirstChain, XP.LastChain do
	local ch = RN.Chains[i]
	local edgeOff = ch.width / 2 + (if ch.kind == "highway" then 22 else 16)
	local s = rng:NextNumber(0, 20)
	local acc = 0
	for k = 1, #ch.nodes - 1 do
		local a, b = N[ch.nodes[k]], N[ch.nodes[k + 1]]
		local e = RN.edgeBetween(ch.nodes[k], ch.nodes[k + 1])
		local len = L.flat(b - a).Magnitude
		local dir = L.flat(b - a).Unit
		local right = dir:Cross(UP)
		if e.deck ~= "tunnel" then
			beltLen += len
		end
		while s < acc + len do
			if e.deck ~= "tunnel" then
				for _, side in { -1, 1 } do
					if rng:NextNumber() < TARGET.beltChance then
						local off = edgeOff + rng:NextNumber(0, 50)
						local p = a + dir * (s - acc) + right * (side * off)
						if okSpot(p.X, p.Z, edgeOff - ch.width / 2 - 4, 40, 0.5, false) and spaced(p.X, p.Z, 15) then
							tree(p.X, p.Z, rng:NextNumber(1.0, 1.6), beltF, true)
						end
					end
				end
			end
			s += rng:NextNumber(16, 30)
		end
		acc += len
	end
end
local inBelt = nTrees

-- 2. stands in the open, new land (forest.lua's "wild woods": the same noise field) -----------------------------
state.phase = "stands"
local standsF = L.folder(forestF, "Stands", true)
do
	-- the open new land's area: samples every 64 studs that could take a stand
	local open = 0
	for x = -3540, 4540, 64 do
		for z = -4540, 2080, 64 do
			if W.oldDist(x, z) >= 24 and not inCity(x, z) and (roadDist(x, z)) >= 80 and W.rimDist(x, z) <= 0 and (W.zoneDist(x, z)) >= 30 and not W.siteAt(x, z, 14) then
				open += 1
			end
		end
	end
	local openArea = open * 64 * 64 / 1e6
	local want = math.floor(TARGET.stands * openArea + 0.5)
	local made, tries = 0, 0
	while made < want and tries < want * 40 do
		tries += 1
		local x, z = rng:NextNumber(-3540, 4540), rng:NextNumber(-4540, 2080)
		if math.noise(x / 380, z / 380, 0.37) > -0.15 and okSpot(x, z, 30, 0, 0.5, true) and spaced(x, z, 26) then
			tree(x, z, rng:NextNumber(1.1, 1.8), standsF, false)
			made += 1
		end
	end
	say("open new land (80+ from a road, off the sites): %.1f x 1,000 x 1,000 studs -> %d stand trees wanted, %d placed", openArea, want, made)
end
local inStands = nTrees - inBelt

-- 3. slopes: the rim's foot and the new hills ---------------------------------------------------------------------
state.phase = "slopes"
local slopesF = L.folder(forestF, "Slopes", true)
do
	local made, tries = 0, 0
	while made < TARGET.slopes and tries < TARGET.slopes * 60 do
		tries += 1
		local x, z = rng:NextNumber(-3690, 4690), rng:NextNumber(-4690, 2080)
		local onRim = W.rimDist(x, z) > 8 and W.rimDist(x, z) < 132
		local onHill = W.bumpAt(W.Hills, x, z) > 5
		if (onRim or onHill) and okSpot(x, z, 30, 132, 1.05, true) and spaced(x, z, 21) then
			tree(x, z, rng:NextNumber(1.1, 1.8), slopesF, false) -- (forest.lua's stand sizes)
			made += 1
		end
	end
end
local onSlopes = nTrees - inBelt - inStands

-- 4. undergrowth beside the new roads (forest.lua's: 14-70 studs off a road) --------------------------------------
state.phase = "undergrowth"
local nBush, nGrass, nFallen = 0, 0, 0
do
	local tries = 0
	while nBush + nGrass + nFallen < TARGET.undergrowth and tries < 60000 do
		tries += 1
		local x, z = rng:NextNumber(-3540, 4540), rng:NextNumber(-4540, 2080)
		local d = corr(x, z)
		if d and d > 14 and d < 70 and okSpot(x, z, 14, 20, 0.4, false) and spaced(x, z, 9) then
			local roll = rng:NextNumber()
			local m: Model
			if roll < 0.09 then
				local g = ground(x, z) :: number
				m = L.place(NP.FallenTree, V3(x, g - 0.4, z), rng:NextNumber(0, 6.28), rng:NextNumber(1.2, 2), underF)
				nFallen += 1
			elseif roll < 0.5 then
				m = L.fallTree(FALL.Bush, V3(x, 0, z), rng, rng:NextNumber(1.3, 2.2), underF)
				nBush += 1
			else
				m = L.fallTree(FALL["Grass" .. rng:NextInteger(1, 4)], V3(x, 0, z), rng, rng:NextNumber(1.2, 2.2), underF)
				nGrass += 1
			end
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					p.CastShadow = false
					p.CanTouch = false
					if p:IsA("MeshPart") then
						p.RenderFidelity = Enum.RenderFidelity.Automatic
					end
				end
			end
			mark(x, z)
		end
	end
end

-- 5. the two plank kickers (nothing more: the stunt builder fills the stunt sites) ---------------------------------
state.phase = "kickers"
local KICK = { { 2050, -3100, 90 }, { -2300, -3560, 45 } } -- x, z, heading (degrees east of north)
local kicks = 0
for _, c in jumpsF:GetChildren() do
	c:Destroy()
end
for i, k in KICK do
	local h = math.rad(k[3])
	local dir = V3(math.sin(h), 0, -math.cos(h))
	local a = V3(k[1], 0, k[2])
	local b = a + dir * 38
	local ga, gb = ground(a.X, a.Z), ground(b.X, b.Z)
	if ga and gb then
		local pa, pb = V3(a.X, ga + 0.3, a.Z), V3(b.X, math.max(ga, gb) + 13, b.Z)
		local look = (pb - pa).Unit
		local up = look:Cross(UP).Unit:Cross(look).Unit
		if up.Y < 0 then
			up = -up
		end
		local f = L.folder(jumpsF, "Kicker" .. i, true)
		L.beam(pa, pb, 30, 2, up, { Name = "Kicker", Material = MAT.WoodPlanks, MaterialVariant = L.MV.Planks, Color = Color3.fromRGB(130, 100, 76), Parent = f, Tags = { "Ramp" } }, 0)
		L.neon({ Name = "Lip", Size = V3(30, 0.25, 1.4), CFrame = CFrame.lookAt(pb + up * 0.14 - look * 0.7, pb + up * 0.14 + look), Color = L.C.Red, Parent = f })
		kicks += 1
	end
end

L.sanitize(root)
local parts, _, _, inst = K.count(root)
say("trees %d: belts %d (%.1f per 1,000 studs of new road, %.0f studs), stands %d, slopes %d; Tree1 %d / Tree3 %d; %d cast shadows",
	nTrees, inBelt, inBelt / beltLen * 1000, beltLen, inStands, onSlopes, kinds.Tree1, kinds.Tree3, nShadow)
say("undergrowth %d (bushes %d, grass clumps %d, fallen trees %d); kickers %d", nBush + nGrass + nFallen, nBush, nGrass, nFallen, kicks)
say("Map.Expansion: %d instances, %d parts", inst, parts)
G.waypoint("Map update land")
state.phase = "done"
return table.concat(report, "\n")
