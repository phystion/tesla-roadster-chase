-- map-update/build/world.lua: the DESIGN of the new land (no Instances are made here). Every builder loads it:
--   local W = G.load("build/world.lua", G)        -- G = tools/guard.lua
-- What it holds:
--   W.Old, W.Extent        the old terrain slab and the new terrain's extent (studs)
--   W.Rim                  the mountain rim round the new perimeter
--   W.Hills, W.Mounds      new hills and small jump mounds in the open country
--   W.RidgeB, W.RidgeC     the two new ridges that close the Divide (Summit Pass / North Tunnel)
--   W.Zones                flat zones: the two sites, the parking areas, the toll plaza, Northgate's lots, the stunt sites
--   W.StuntSites           14 clear flat areas kept free for the stunt builder (loops, jumps, wall rides, rings)
--   W.leafAt / W.rockAt / W.material   the ground's material: the old countryside's mix (measured: tools/land_census.lua)
--   W.natural(x, z)        the land's height with no roads (new land)
--   W.ridge(x, z)          the new ridges' height alone (old land: raise only)
--   W.corridors()          -> lookup(x, z) -> d, y, paved   distance past the nearest new road / rail edge that
--                          sits on the ground, that road's level there
--   W.shape(nat, x, z)     -> height, material   the land's final height at a column whose natural / existing
--                          height is nat: under a road, a verge, a blend back to nat
--   W.feature              where the loop's things stand (parking areas, toll plaza), from the network's nodes
local G = ...
local RN = G.roads()
local RL = G.load("src/ReplicatedStorage/Shared/RailLine.lua")
local XP = RN.Expansion
local N = RN.Nodes
local MAT = Enum.Material

local W = {}
W.Old = XP.OldTerrain -- x -2800..4000, z -2400..3600
W.Extent = { x0 = -3968, x1 = 4992, z0 = -4992, z1 = 3584 } -- multiples of 128 (the terrain builder's tiles)
W.SURF = -0.2 -- the plain's surface (as the old map: 0.6 under a road's top)
W.BASE = -20 -- new terrain's underside (as the old slab)

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
W.smooth = smooth
local function softfoot(v: number): number
	if v <= -6 then
		return 0
	elseif v >= 6 then
		return v
	end
	return (v + 6) ^ 2 / 24
end

----------------------------------------------------------------------------------------
-- The rim: a mountain ridge round the west, north and east of the new world. It starts RIM.inset inside the
-- bounds, its crest stands RIM.crest past its foot; the invisible bounds cut through its inner slope.
----------------------------------------------------------------------------------------
local WB = RN.WorldBounds
W.Rim = { inset = 140, crest = 290, low = 120, high = 240 }
local RIM = W.Rim
local rx0, rx1, rz0 = WB.min.X + RIM.inset, WB.max.X - RIM.inset, WB.min.Z + RIM.inset
function W.rimDist(x: number, z: number): number
	local dx = math.max(rx0 - x, x - rx1, 0)
	local dz = math.max(rz0 - z, 0)
	return math.sqrt(dx * dx + dz * dz)
end
local function rim(x: number, z: number): number
	local d = W.rimDist(x, z)
	if d <= 0 then
		return 0
	end
	local n = math.noise(x / 520, z / 520, 7.31) -- about -0.6 .. 0.6
	local h = RIM.low + (RIM.high - RIM.low) * math.clamp(0.5 + n * 0.9, 0, 1)
	local crag = 22 * math.noise(x / 90, z / 90, 3.3) * smooth(d / 160)
	return h * smooth(d / RIM.crest) + crag
end

----------------------------------------------------------------------------------------
-- Hills and jump mounds (x, z, radius, height). Hills: broad and drivable. Mounds: short, steep enough to
-- launch a car (about 30 degrees), in open ground beside the trails.
----------------------------------------------------------------------------------------
-- (all on new land: old land is only changed for the ridges and the road beds, so a hill across the old slab's edge
-- would end in a cliff there; the assert below keeps them clear of it)
W.Hills = {
	{ -2650, -3750, 240, 70 }, { -2560, -2650, 190, 55 }, { -350, -3990, 200, 50 }, { 1950, -3880, 250, 75 },
	{ 2950, -3600, 210, 60 }, { 3050, -2770, 270, 90 }, { 3650, -3740, 170, 50 }, { 2250, -2750, 180, 45 },
	{ -1900, -3900, 210, 60 }, { 3450, -3950, 170, 50 },
}
W.Mounds = {
	{ -1830, -2620, 46, 15 }, { -2450, -3050, 44, 14 }, { 1620, -2700, 48, 16 }, { 1900, -2560, 44, 14 }, { 2800, -3040, 48, 16 },
	{ 3600, -2820, 46, 15 }, { 900, -4050, 44, 14 }, { 2450, -4150, 46, 15 },
}
function W.bumpAt(list: { { number } }, x: number, z: number): number
	local h = 0
	for _, b in list do
		local dx, dz = x - b[1], z - b[2]
		local q = (dx * dx + dz * dz) / (b[3] * b[3])
		if q < 1 then
			h += b[4] * (1 - q) ^ 2
		end
	end
	return h
end
local function bumps(list: { { number } }, x: number, z: number): number
	local h = 0
	for _, b in list do
		local dx, dz = x - b[1], z - b[2]
		local q = (dx * dx + dz * dz) / (b[3] * b[3])
		if q < 1 then
			h += b[4] * (1 - q) ^ 2
		end
	end
	return h
end

----------------------------------------------------------------------------------------
-- The Divide's new ridges (the six old mountains stand in a row with flat gaps between them).
--   RidgeB  between the 2nd and 3rd mountain: the Summit Pass climbs it; the railway tunnels through its east end
--   RidgeC  between the 3rd and 4th: the North Tunnel goes under it
----------------------------------------------------------------------------------------
local P = XP.Pass
W.RidgeB = { x0 = -1290, x1 = -450, zc = P.crestZ, top = P.saddle + 4, south = 0.413, north = 0.463 }
W.RidgeC = { x0 = -260, x1 = 880, zc = -1950, top = 125, half = 360, slope = 0.75 }
local RB, RC = W.RidgeB, W.RidgeC
local function ridgeB(x: number, z: number): number
	if x <= RB.x0 or x >= RB.x1 then
		return 0
	end
	local along = smooth((x - RB.x0) / 60) * smooth((RB.x1 - x) / 60)
	local dz = z - RB.zc
	local s = if dz > 0 then RB.south else RB.north
	return softfoot(RB.top + s * 10 - s * math.sqrt(dz * dz + 100)) * along
end
local function ridgeC(x: number, z: number): number
	if x <= RC.x0 or x >= RC.x1 then
		return 0
	end
	local along = smooth((x - RC.x0) / 80) * smooth((RC.x1 - x) / 80)
	local raw = RC.slope * (RC.half - math.abs(z - RC.zc))
	if raw <= -6 then
		return 0
	end
	-- a rounded plateau: the faces rise at `slope` and level out at `top`
	local k = 22
	local capped = if raw < RC.top - k then raw elseif raw > RC.top + k then RC.top else RC.top - (RC.top + k - raw) ^ 2 / (4 * k)
	local rough = 13 * math.noise(x / 110, z / 110, 1.7) * smooth((capped - 70) / 40)
	return (softfoot(capped) + rough) * along
end
-- the new ridges' height over the plain (0 = no ridge here; the land's surface there is this + W.SURF)
function W.ridge(x: number, z: number): number
	return math.max(ridgeB(x, z), ridgeC(x, z))
end
W.RidgeBox = { -1300, 890, -2420, -1560 } -- x0, x1, z0, z1 round both

----------------------------------------------------------------------------------------
-- Features on the Outer Loop (from the network's pin nodes) and the flat zones
----------------------------------------------------------------------------------------
local HW = 33 -- the loop's half width
local function at(name: string): Vector3
	return N[name]
end
W.feature = {
	-- parking areas: one paved rectangle `length` along the road and `depth` deep, against the loop's edge; the
	-- loop's barrier is open for `open` studs at each end (the slip lanes in and out), closed between.
	-- `out` = the unit vector from the road to the lot, `along` = the road's direction there
	PA1 = { name = "Northgate PA", node = "LP_PA1", pos = at("LP_PA1"), out = Vector3.new(0, 0, -1), along = Vector3.new(1, 0, 0), length = 420, depth = 96, open = 100 },
	PA2 = { name = "West Gap PA", node = "LP_PA2", pos = at("LP_PA2"), out = Vector3.new(-1, 0, 0), along = Vector3.new(0, 0, -1), length = 420, depth = 96, open = 100 },
	-- the toll plaza: a paved apron `side` wide either side of the loop's deck, `length` long
	Toll = { name = "East Toll", node = "LP_TOLL", pos = at("LP_TOLL"), along = Vector3.new(0, 0, 1), out = Vector3.new(1, 0, 0), side = 20, length = 200 },
}
-- flat zones: { x0, x1, z0, z1, y, paved, name }: the land is level at y there (paved: under a hard surface)
W.Zones = {}
local function zone(name: string, x0: number, x1: number, z0: number, z1: number, y: number, paved: boolean)
	table.insert(W.Zones, { name = name, x0 = math.min(x0, x1), x1 = math.max(x0, x1), z0 = math.min(z0, z1), z1 = math.max(z0, z1), y = y, paved = paved })
end
for name, s in XP.Sites do
	zone(name, s.x0, s.x1, s.z0, s.z1, s.y, false)
end
do
	local g = XP.Northgate
	zone("Northgate", g.cols.A - 60, g.cols.D + 60, g.rows[3] - 60, g.rows[1] + 60, 0, false)
end
for _, key in { "PA1", "PA2" } do
	local f = W.feature[key]
	local a = f.pos + f.out * HW - f.along * (f.length / 2)
	local b = f.pos + f.out * (HW + f.depth) + f.along * (f.length / 2)
	zone(key, a.X, b.X, a.Z, b.Z, f.pos.Y, true)
end
do
	local f = W.feature.Toll
	local a = f.pos - f.out * (HW + f.side) - f.along * (f.length / 2)
	local b = f.pos + f.out * (HW + f.side) + f.along * (f.length / 2)
	zone("Toll", a.X, b.X, a.Z, b.Z, f.pos.Y, true)
end
-- the Summit Pass's viewpoint: a lay-by platform on the drop (south) side of the top row, by the saddle
W.feature.Viewpoint = { name = "Summit viewpoint", rowZ = P.rows[3], x0 = -1040, x1 = -940, side = "south", depth = 18 }

----------------------------------------------------------------------------------------
-- Stunt sites (user, 2026-11-14: "in the open space add more things to do for the car like loops, jumps, wall rides,
-- flying"): another builder puts the stunts up. Here each site is only RESERVED: a clear, level rectangle with no
-- tree, rock, mound or road in it and open ground to it from the road named. x, z = the centre; sx, sz = its size
-- along x and z; old = on the old land (already level: nothing is changed there but the old trees standing in it,
-- which 00_clear.lua takes out); road = the RoadNetwork chain it is reached from; around = what the stunt builder
-- finds there. New-land sites are level at the plain's height (surface y -0.2).
----------------------------------------------------------------------------------------
W.StuntSites = {
	{ id = 1, name = "Valley South", x = -200, z = -2640, sx = 300, sz = 300, road = "SportsRoad", around = "the Divide's 3rd mountain rises 150 studs south (a cliff for a wall ride); Sports Road 90 studs north; open sky" },
	{ id = 2, name = "Divide Gap", x = 1790, z = -2960, sx = 500, sz = 300, road = "DivideRoad", around = "long east-west run-up; a hill (45 high) just past its east end to jump onto; Divide Road 120 west, East Road 170 north" },
	{ id = 3, name = "North Plain", x = -1200, z = -3900, sx = 300, sz = 300, road = "SportsRoad", around = "open plain between the sports sites and the loop: open sky for rings; reached across the grass between the two sites" },
	{ id = 4, name = "Rail Curve", x = -200, z = -3180, sx = 300, sz = 300, road = "SportsRoad", around = "inside the railway viaduct's curve (deck 28 up, arches to fly through, 67+ studs clear of it); Sports Road 110 south" },
	{ id = 5, name = "North-East Plain", x = 2600, z = -3900, sx = 300, sz = 300, road = "EastRoad", around = "open plain inside the loop's north side with hills 450 either side: open sky, a place to fly to" },
	{ id = 6, name = "East Plain", x = 3700, z = -2600, sx = 300, sz = 300, road = "EastRoad", around = "open flat ground west of the toll plaza, a jump mound 70 studs north-west; the 6th mountain's north face 300 south" },
	{ id = 7, name = "East Road", x = 3980, z = -3350, sx = 300, sz = 300, road = "EastRoad", around = "beside East Road (180 south of it) and the loop's east side (140 west of it): seen from both; hills to the south-west" },
	{ id = 8, name = "West Field", x = -2500, z = -3300, sx = 300, sz = 300, road = "SportsRoad", around = "north of Sports Road where it starts its dip to the underpass (250 away); a jump mound to the south; open sky" },
	{ id = 9, name = "Twin Hills", x = -2260, z = -4060, sx = 300, sz = 300, road = "OuterLoop", around = "a saddle between two hills (70 and 60 high) inside the loop's north-west bend: a valley for a long jump hill to hill" },
	{ id = 10, name = "Tunnel Meadow", x = 90, z = -1430, sx = 300, sz = 250, old = true, road = "NorthRoad", around = "old land beside North Road just before the North Tunnel: the new ridge's south face (125 high) 30 studs north for a wall ride or hill climb" },
	{ id = 11, name = "West Divide Foot", x = -1450, z = -1370, sx = 500, sz = 300, old = true, road = "WestRoad", around = "old land under the Divide's 2nd mountain (a 240-high cliff 80 studs north: wall ride); long east-west run-up; West Road 250 west" },
	{ id = 12, name = "East Divide Foot", x = 2650, z = -1400, sx = 500, sz = 300, old = true, road = "DivideRoad", around = "old land between the Divide's 5th and 6th mountain, no road near (900 from Divide Road): a place to fly to, long run-up, the gap north of it for a jump line" },
	{ id = 13, name = "East Hidden Valley", x = 4330, z = 300, sx = 300, sz = 500, road = "Coast", around = "a corridor between the old east mountain (cliff 45 studs west) and the rim (80 east): wall rides both sides; no road in (fly in over the mountain from the Coast highway's east side)" },
	{ id = 14, name = "West Hidden Valley", x = -3200, z = 300, sx = 300, sz = 500, road = "Coast", around = "open ground behind the old west mountains, the rim 210 west: a place to fly to from the Western Viaduct, long north-south run-up" },
}
for _, s in W.StuntSites do
	s.x0, s.x1, s.z0, s.z1 = s.x - s.sx / 2, s.x + s.sx / 2, s.z - s.sz / 2, s.z + s.sz / 2
	if not s.old then
		zone("Stunt" .. s.id, s.x0, s.x1, s.z0, s.z1, 0, false)
	end
end
-- is (x, z) in a stunt site (or within `margin` of one)?
function W.siteAt(x: number, z: number, margin: number?): any
	local m = margin or 0
	for _, s in W.StuntSites do
		if x > s.x0 - m and x < s.x1 + m and z > s.z0 - m and z < s.z1 + m then
			return s
		end
	end
	return nil
end

local function zoneAt(x: number, z: number): (any, number)
	-- the zone this point is in or nearest to, and its distance outside it (0 inside)
	local best, bd = nil, math.huge
	for _, zn in W.Zones do
		local dx = math.max(zn.x0 - x, x - zn.x1, 0)
		local dz = math.max(zn.z0 - z, z - zn.z1, 0)
		local d = math.sqrt(dx * dx + dz * dz)
		if d < bd then
			best, bd = zn, d
		end
	end
	return best, bd
end

-- how far (x, z) is outside the nearest flat zone (0 inside), and that zone's name
function W.zoneDist(x: number, z: number): (number, string?)
	local zn, zd = zoneAt(x, z)
	return zd, if zn then zn.name else nil
end

----------------------------------------------------------------------------------------
-- The land with no roads on it
----------------------------------------------------------------------------------------
local OLD = W.Old
local function oldDist(x: number, z: number): number
	-- distance outside the old slab (0 inside)
	local dx = math.max(OLD.x0 - x, x - OLD.x1, 0)
	local dz = math.max(OLD.z0 - z, z - OLD.z1, 0)
	return math.sqrt(dx * dx + dz * dz)
end
W.oldDist = oldDist
for _, list in { W.Hills, W.Mounds } do
	for _, b in list do
		assert(oldDist(b[1], b[2]) > b[3], string.format("world.lua: the hill / mound at (%d, %d) reaches the old slab", b[1], b[2]))
	end
end
for _, s in W.StuntSites do
	local inOld = s.x0 >= OLD.x0 and s.x1 <= OLD.x1 and s.z0 >= OLD.z0 and s.z1 <= OLD.z1
	local inNew = oldDist(s.x0, s.z0) > 30 and oldDist(s.x1, s.z0) > 30 and oldDist(s.x0, s.z1) > 30 and oldDist(s.x1, s.z1) > 30
	assert(if s.old then inOld else inNew, "world.lua: stunt site " .. s.name .. " straddles the old slab's edge")
	for _, b in W.Mounds do
		assert(not (b[1] > s.x0 - b[3] and b[1] < s.x1 + b[3] and b[2] > s.z0 - b[3] and b[2] < s.z1 + b[3]), "world.lua: a mound in stunt site " .. s.name)
	end
end

-- Every stunt site clear of the new roads (20 studs), the railway (40) and the other zones. -> problems (text)
function W.checkSites(): { string }
	local corr = W.corridors()
	local bad = {}
	local railPts = {}
	for d = 0, RL.Length, 20 do
		table.insert(railPts, RL.point(d))
	end
	for _, s in W.StuntSites do
		local worst, rail = math.huge, math.huge
		for x = s.x0, s.x1, 12 do
			for z = s.z0, s.z1, 12 do
				local d = corr(x, z)
				if d and d < worst then
					worst = d
				end
			end
		end
		for _, p in railPts do
			local dx = math.max(s.x0 - p.X, p.X - s.x1, 0)
			local dz = math.max(s.z0 - p.Z, p.Z - s.z1, 0)
			rail = math.min(rail, math.sqrt(dx * dx + dz * dz))
		end
		if worst < 20 then
			table.insert(bad, string.format("site %d %s: a road %.0f studs from it", s.id, s.name, worst))
		end
		if rail < 40 then
			table.insert(bad, string.format("site %d %s: the railway %.0f studs from it", s.id, s.name, rail))
		end
		for _, zn in W.Zones do
			if zn.name ~= "Stunt" .. s.id and s.x0 < zn.x1 + 20 and s.x1 > zn.x0 - 20 and s.z0 < zn.z1 + 20 and s.z1 > zn.z0 - 20 then
				table.insert(bad, string.format("site %d %s: overlaps zone %s", s.id, s.name, zn.name))
			end
		end
	end
	return bad
end
function W.inOld(x: number, z: number): boolean
	return x >= OLD.x0 and x < OLD.x1 and z >= OLD.z0 and z < OLD.z1
end

-- rock outcrops (set by W.outcrops(), further down: their places need the roads)
local outcrop: (number, number) -> number = function()
	return 0
end

function W.natural(x: number, z: number): number
	local h = W.SURF
	-- gentle relief, none at the old slab's edge (the two meet level) and none on the flat zones
	local mask = smooth((oldDist(x, z) - 60) / 320)
	local _, zd = zoneAt(x, z)
	mask *= smooth((zd - 20) / 120)
	if mask > 0 then
		h += mask * (16 * math.noise(x / 760, z / 760, 0.11) + 7 * math.noise(x / 230, z / 230, 5.9))
	end
	h += bumps(W.Hills, x, z) + bumps(W.Mounds, x, z) + outcrop(x, z)
	local r = W.ridge(x, z)
	if r > 0 then
		h = math.max(h, r + W.SURF)
	end
	h += rim(x, z)
	return h
end

----------------------------------------------------------------------------------------
-- Corridors: the new roads (and the railway's climb) that sit on the ground. Edges on piers (deck "air") and in
-- tunnels shape nothing; a ground edge that ends at a tunnel mouth stops square there.
----------------------------------------------------------------------------------------
W.Corridor = { verge = 6, bare = 4, under = 0.8, reachMax = 116 }
local corrCache = nil
function W.corridors()
	if corrCache then
		return corrCache
	end
	local C = W.Corridor
	local segs = {}
	local tunnelNode = {}
	for i = XP.FirstEdge, XP.LastEdge do
		local e = RN.Edges[i]
		if e.deck == "tunnel" then
			tunnelNode[e.a], tunnelNode[e.b] = true, true
		end
	end
	-- an old road's node (a junction with the old network): the new road's bed starts at the old road's edge, square
	local oldHalf = {}
	for i = 1, XP.FirstEdge - 1 do
		local e = RN.Edges[i]
		oldHalf[e.a] = math.max(oldHalf[e.a] or 0, e.width / 2)
		oldHalf[e.b] = math.max(oldHalf[e.b] or 0, e.width / 2)
	end
	W.oldHalf = oldHalf
	for i = XP.FirstEdge, XP.LastEdge do
		local e = RN.Edges[i]
		if e.deck == nil then
			local a, b = N[e.a], N[e.b]
			local dir = (b - a).Unit
			local capA, capB = not tunnelNode[e.a], not tunnelNode[e.b]
			if oldHalf[e.a] then
				a += dir * oldHalf[e.a]
				capA = false
			end
			if oldHalf[e.b] then
				b -= dir * oldHalf[e.b]
				capB = false
			end
			table.insert(segs, { ax = a.X, az = a.Z, ay = a.Y, bx = b.X, bz = b.Z, by = b.Y, hw = e.width / 2, capA = capA, capB = capB, paved = e.kind ~= "dirt" })
		end
	end
	-- the railway from the old spur's end up to the tunnel's south portal (an embankment, then a cut)
	do
		local d0, d1 = RL.OldSpur.d1, RL.Tunnels[1].d0
		local n = math.ceil((d1 - d0) / 20)
		for k = 0, n - 1 do
			local a, b = RL.point(d0 + (d1 - d0) * k / n), RL.point(d0 + (d1 - d0) * (k + 1) / n)
			table.insert(segs, { ax = a.X, az = a.Z, ay = a.Y, bx = b.X, bz = b.Z, by = b.Y, hw = RL.BallastWidth / 2 + 2, capA = false, capB = k < n - 1, paved = true, rail = true })
		end
	end
	local reach = C.verge + C.reachMax
	local dOf, yOf, pOf = {}, {}, {} -- keyed by column: (cx + 4096) * 8192 + (cz + 4096)
	local tiles = {} -- 128-stud tiles with a corridor column: (tx + 512) * 1024 + (tz + 512)
	W.corridorTiles = tiles
	for _, s in segs do
		local vx, vz = s.bx - s.ax, s.bz - s.az
		local len2 = vx * vx + vz * vz
		local r = s.hw + reach
		local cx0, cx1 = math.floor((math.min(s.ax, s.bx) - r) / 4), math.floor((math.max(s.ax, s.bx) + r) / 4)
		local cz0, cz1 = math.floor((math.min(s.az, s.bz) - r) / 4), math.floor((math.max(s.az, s.bz) + r) / 4)
		for cx = cx0, cx1 do
			local x = cx * 4 + 2
			for cz = cz0, cz1 do
				local z = cz * 4 + 2
				local t = ((x - s.ax) * vx + (z - s.az) * vz) / len2
				if (t >= 0 or s.capA) and (t <= 1 or s.capB) then
					local tc = math.clamp(t, 0, 1)
					local qx, qz = s.ax + vx * tc, s.az + vz * tc
					local d = math.sqrt((x - qx) ^ 2 + (z - qz) ^ 2) - s.hw
					if d < reach then
						tiles[(cx // 32 + 512) * 1024 + (cz // 32 + 512)] = true
						local key = (cx + 4096) * 8192 + (cz + 4096)
						local old = dOf[key]
						if old == nil or d < old then
							dOf[key] = d
							yOf[key] = s.ay + (s.by - s.ay) * tc
							pOf[key] = s.paved
						end
					end
				end
			end
		end
	end
	corrCache = function(x: number, z: number): (number?, number?, boolean?)
		local key = (math.floor(x / 4) + 4096) * 8192 + (math.floor(z / 4) + 4096)
		local d = dOf[key]
		if d == nil then
			return nil, nil, nil
		end
		return d, yOf[key], pOf[key]
	end
	W.corridorCount = #segs
	return corrCache
end

----------------------------------------------------------------------------------------
-- Rock outcrops: boulders and ledges as TERRAIN (no parts), seeded, on open new land clear of the roads, the zones,
-- the hills' tops and the rim. W.outcrops() -> the list { x, z, r, h }; W.rockAt(x, z) -> true on one.
----------------------------------------------------------------------------------------
W.Outcrop = { count = 170, seed = 20261114, rMin = 7, rMax = 17 }
local outcropList = nil
local outcropGrid = {}
function W.outcrops()
	if outcropList then
		return outcropList
	end
	local corr = W.corridors()
	local O = W.Outcrop
	local rng = Random.new(O.seed)
	local list = {}
	local tries = 0
	while #list < O.count and tries < 20000 do
		tries += 1
		local x, z = rng:NextNumber(-3520, 4520), rng:NextNumber(-4520, 2050)
		local r = rng:NextNumber(O.rMin, O.rMax)
		local h = r * rng:NextNumber(0.55, 0.95)
		local _, zd = zoneAt(x, z)
		local d = corr(x, z)
		if oldDist(x, z) > 40 and W.rimDist(x, z) < 40 and zd > 50 and not W.siteAt(x, z, 30) and (d == nil or d > 26 + r) and W.ridge(x, z) <= 0
			and bumps(W.Mounds, x, z) <= 0 and bumps(W.Hills, x, z) < 30 then
			local rail = math.abs(x + 560) < 40 or (z < -3440 and z > -3600 and x > -700 and x < 2460) or ((x + 40) ^ 2 + (z + 3000) ^ 2 < 580 ^ 2 and (x + 40) ^ 2 + (z + 3000) ^ 2 > 460 ^ 2 and x < -40 and z < -3000)
			if not rail then
				table.insert(list, { x, z, r, h })
			end
		end
	end
	for _, b in list do
		for cx = math.floor((b[1] - b[3]) / 64), math.floor((b[1] + b[3]) / 64) do
			for cz = math.floor((b[2] - b[3]) / 64), math.floor((b[2] + b[3]) / 64) do
				local key = (cx + 512) * 1024 + (cz + 512)
				outcropGrid[key] = outcropGrid[key] or {}
				table.insert(outcropGrid[key], b)
			end
		end
	end
	outcropList = list
	outcrop = function(x: number, z: number): number
		local cell = outcropGrid[(math.floor(x / 64) + 512) * 1024 + (math.floor(z / 64) + 512)]
		return if cell then bumps(cell, x, z) else 0
	end
	return list
end
function W.rockAt(x: number, z: number): boolean
	return outcrop(x, z) > 0.6
end

-- The land's final height at a column whose natural (new land) or existing (old land) height is `nat`, the
-- material a road bed or a paved zone forces there (nil: W.material decides), and whether a road or zone shaped it.
function W.shape(nat: number, x: number, z: number): (number, Enum.Material?, boolean)
	local C = W.Corridor
	local h = nat
	local mat: Enum.Material? = nil
	local touched = false
	-- flat zones
	local zn, zd = zoneAt(x, z)
	if zn and zd < 60 and zn.name ~= "Northgate" then
		local level = zn.y + (if zn.paved then -C.under else W.SURF)
		if zd <= 0 then
			h = level
			if zn.paved then
				mat = MAT.Ground
			end
		else
			h = level + (h - level) * smooth(zd / 60)
		end
		touched = true
	end
	-- roads
	local d, y, paved = W.corridors()(x, z)
	if d then
		local verge = (y :: number) + W.SURF
		if d <= 0 then
			h = (y :: number) - C.under
			mat = MAT.Ground
			touched = true
		elseif d <= C.verge then
			h = verge
			if d <= C.bare or not paved then
				mat = MAT.Ground
			end
			touched = true
		else
			local B = math.clamp(2.2 * math.abs(h - verge), 24, C.reachMax)
			local u = (d - C.verge) / B
			if u < 1 then
				h = verge + (h - verge) * smooth(u)
				touched = true
			end
		end
	end
	return h, mat, touched
end

----------------------------------------------------------------------------------------
-- Leaf patches: the old land's drifts of fallen leaves (terrain.lua: LeafyGrass discs placed by a noise field).
-- Measured on the old countryside (tools/land_census.lua): LeafyGrass 2.9 % of the ground (7 % where it clusters),
-- patches 80-190 studs across. Here: seeded discs of radius 40-95 where the same noise field allows, about 4 %.
----------------------------------------------------------------------------------------
W.Leaf = { count = 110, seed = 1907, rMin = 40, rMax = 95 }
local leafGrid = nil
function W.leaves()
	if leafGrid then
		return leafGrid
	end
	local grid = {}
	local rng = Random.new(W.Leaf.seed)
	local made, tries = 0, 0
	local list = {}
	while made < W.Leaf.count and tries < 8000 do
		tries += 1
		local x, z = rng:NextNumber(W.Extent.x0, W.Extent.x1), rng:NextNumber(W.Extent.z0, 2250)
		local r = rng:NextNumber(W.Leaf.rMin, W.Leaf.rMax)
		if oldDist(x, z) > r and W.rimDist(x, z) < 120 and math.noise(x / 260, z / 260, 4.2) > -0.12 then
			made += 1
			table.insert(list, { x, z, r })
			for cx = math.floor((x - r) / 128), math.floor((x + r) / 128) do
				for cz = math.floor((z - r) / 128), math.floor((z + r) / 128) do
					local key = (cx + 512) * 1024 + (cz + 512)
					grid[key] = grid[key] or {}
					table.insert(grid[key], { x, z, r * r })
				end
			end
		end
	end
	W.leafList = list
	leafGrid = grid
	return grid
end
function W.leafAt(x: number, z: number): boolean
	local cell = W.leaves()[(math.floor(x / 128) + 512) * 1024 + (math.floor(z / 128) + 512)]
	if cell then
		for _, d in cell do
			if (x - d[1]) ^ 2 + (z - d[2]) ^ 2 < d[3] then
				return true
			end
		end
	end
	-- the leafy skirt round a hill's foot (terrain.lua's hills have one)
	for _, b in W.Hills do
		local q = ((x - b[1]) ^ 2 + (z - b[2]) ^ 2) / (b[3] * b[3])
		if q > 0.9 and q < 1.25 then
			return true
		end
	end
	return false
end
-- how high up the rim (x, z) is: 0 at its foot .. 1 at its crest
function W.rimFrac(x: number, z: number): number
	return smooth(W.rimDist(x, z) / RIM.crest)
end

-- The land's material where no road bed or paved zone forces one. The old countryside's mix, by the old builder's
-- own rules (terrain.lua): grass everywhere; a mountain is grass on its lower 60 %, rock above, a little snow on
-- top (the rim: its grass part is all that lies inside the bounds); rock and slate lumps (the outcrops); leaf
-- patches. Rock on a face only where a road's cut left it steeper than 45 degrees.
function W.material(h: number, s: number, x: number, z: number): Enum.Material
	local n = math.noise(x / 37, z / 37, 9.1)
	local f = W.rimFrac(x, z)
	if f > 0.97 and math.noise(x / 140, z / 140, 2.2) > 0.1 then
		return MAT.Snow
	elseif f > 0.6 + 0.06 * n then
		return if math.noise(x / 55, z / 55, 6.6) > 0.28 then MAT.Slate else MAT.Rock
	elseif W.rockAt(x, z) then
		return if n > 0 then MAT.Rock else MAT.Slate
	elseif s > 1.0 then
		return MAT.Rock
	elseif s < 0.35 and W.leafAt(x, z) then
		return MAT.LeafyGrass
	end
	return MAT.Grass
end


return W
