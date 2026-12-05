-- map-expansion/layouts/south.lua (layout.lua's region "south", the one built when _G.MX_REGION is unset; until
-- 2026-11-21 this was layout.lua itself): stage 1, SOUTH (STAGE1.md), as data in City 2's layout shape (city2/layout.lua)
-- for the City 2 builders run with this folder's C: the south island and its beach, City C's ring expressway, grid and
-- links, the Coast Bridge and the Halo Bridge with their height profiles, the border.
-- The road network is the one gate G1 ran the game's traffic planner on (tools/g1_network.py "south": its ring, grid,
-- links and bridge lines are computed here the same way): the same node places in the same chains, each bridge's
-- no-traffic end pieces chains of their own. The bridges also carry nodes on those same lines for their profiles.
-- (2026-11-21, contracts/E_mainland_frame.md: Halo City moves away, so the Halo Bridge starts at a node of its own; and
-- the names every builder takes from the region's W.)
-- (2026-11-21, THE FOURTH WORLD LAYOUT, contracts/L_cities_closer.md: the user found Coral Key's bridge "a little" too
-- far and chose about 35 s for it at the stock 120 studs/s. THE ISLAND, ITS RING ROAD, GRID AND LINKS ARE MOVED AS ONE
-- by SHIFT (below); both bridges keep their start and first leg and run to the ring's north side by shorter lines;
-- node names made from places change with it. The slabs, the border and the bounds stay as built.)
local V3 = Vector3.new
local W = {}
W.TOP = 0.4
W.SURF = -0.2 -- the visible ground of the plain (City C is level)
W.SEA = -3
W.FLOOR = -22
W.OldShore = 2290 -- today's south shore, the old map's and Halo City's: land north of it
local ROOT = "MXSouth" -- Map.Roads.MXSouth (C.rootName)
-- THE REGION'S NAMES (common.lua hands them to every builder): its roads' folder, the label in waypoints, the value of
-- attribute MX on its pieces in shared folders; its road data block (60_world: markers, the line it follows, its
-- junctions' name prefix, the comment its WorldBounds line replaced; its slip-road rows stand bare in the list, as they
-- did before there were regions); its record folders under ServerStorage.MXRemoved (the old south bound and the old
-- WorldMin / WorldMax are both kept in "Bounds", as before); the traffic cap it raised (60_world "traffic")
W.root, W.label, W.tag = ROOT, "MX South", "south"
W.net = { name = "MX SOUTH", after = "-- CITY2 END\n", prefix = "MXC_", wasNote = " -- CITY2: max x was 3600", slipBare = true }
W.Records = { beds = "Beds", bounds = "Bounds", walls = "Bounds" }
W.TrafficCap = { from = "\tMaxCars = 900, -- CITY2: was 700;", to = "\tMaxCars = 1600, -- MX SOUTH: was 900; CITY2: was 700;", was = 900, now = 1600 }
-- the highways' width: six lanes, the barriers at their edge. NO BREAKDOWN LANE (the user, 2026-11-21: "for the
-- highhways dont add a breakdown lane"; until then 96 = the lanes + a 15-stud paved shoulder each side, the look of
-- Halo City's beltway, which is narrowed too). The old Ring's and Coast's width.
local RING_W = 66
local NOSE = 10 -- build/map/sliproads.lua's NOSE_PAD: a junction's flat opening in a highway's barrier = half the road + this

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
local function with(base: any, extra: any): any
	local t = table.clone(base)
	for k, v in extra do t[k] = v end
	return t
end
local function reversed(q: { Vector3 }): { Vector3 }
	local r = {}
	for i = #q, 1, -1 do table.insert(r, q[i]) end
	return r
end

----------------------------------------------------------------------------------------
-- THE SHIFT: the island and everything on it, from where stage 1 built it. North by 1,600: as far as its beach (150 off
-- the shore) still lies inside this layout's own slabs (their north edge z 3,744 east of x 4,000: the shore's
-- northmost point comes to z 3,900.6; 1,650 would put the beach on City 2's slab) with 1,400 or more of sea left to
-- the old south shore (1,610: both asserted below). West by 800 (the approved picture's). Whole multiples of 50.
----------------------------------------------------------------------------------------
local SHIFT = { x = -800, z = -1600 }
----------------------------------------------------------------------------------------
-- THE ISLAND: STAGE1's corners moved by SHIFT, counter-clockwise in (x, z) so the land is left of each edge; the
-- corners rounded with radius 500 (the polygon moved in by 500 and grown again: it is convex)
----------------------------------------------------------------------------------------
local ISLAND = { { 1800, 6900 }, { 3200, 5700 }, { 8000, 5500 }, { 13000, 5800 }, { 14600, 7300 }, { 13200, 9500 }, { 7500, 9900 }, { 3000, 9300 } }
for _, c in ISLAND do c[1], c[2] = c[1] + SHIFT.x, c[2] + SHIFT.z end
local ROUND = 500
W.Island = { corners = ISLAND, round = ROUND } -- (75_map.lua draws the beach and the shore along this outline)
local CORE = {}
for i, a in ISLAND do
	local p, q = ISLAND[(i - 2) % #ISLAND + 1], ISLAND[i % #ISLAND + 1]
	local u1, u2 = V3(a[1] - p[1], 0, a[2] - p[2]).Unit, V3(q[1] - a[1], 0, q[2] - a[2]).Unit
	local n1, n2 = V3(-u1.Z, 0, u1.X), V3(-u2.Z, 0, u2.X)
	local c = V3(a[1], 0, a[2]) + (n1 + n2) * (ROUND / (1 + n1:Dot(n2)))
	CORE[i] = { c.X, c.Z }
end
-- signed distance to a polygon (negative inside)
local function polyD(poly: { { number } }, x: number, z: number): number
	local best, inside = math.huge, false
	for i, a in poly do
		local b = poly[i % #poly + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local u = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
		local px, pz = a[1] + dx * u - x, a[2] + dz * u - z
		best = math.min(best, px * px + pz * pz)
		if (a[2] > z) ~= (b[2] > z) and x < a[1] + dx * (z - a[2]) / dz then inside = not inside end
	end
	return if inside then -math.sqrt(best) else math.sqrt(best)
end
-- signed distance to the island's shore (negative on land)
function W.sdf(x: number, z: number): number
	return polyD(CORE, x, z) - ROUND
end

-- THE TERRAIN WRITTEN (city2/20_terrain.lua): the sea from where today's ends (z 3,600 west of City 2's slab: measured
-- 2026-11-21, the old sea's last voxel row is z 3,596; 3,744 along City 2's slab), and the corner east of City 2's slab (x 11,424) that the border's diagonal takes in; so no tile here holds
-- terrain today. New terrain: a tile that does is kept, every tile written is recorded (W.TerrainRecord).
W.Slabs = {
	{ x0 = -3072, x1 = 4000, z0 = 3600, z1 = 11264 },
	{ x0 = 4000, x1 = 16384, z0 = 3744, z1 = 11264 },
	{ x0 = 11424, x1 = 12192, z0 = 2976, z1 = 3744 },
}
W.MergeX = -math.huge -- (no tile keeps old voxels: every tile far from the island is plain sea)
W.TerrainRecord = "Terrain" -- ServerStorage.MXRemoved.Terrain
-- (the shift's two limits) the beach and the sea floor's slope, 150 off the shore, lie inside these slabs: along every
-- slab edge that is not shared with another slab the shore is 150 or more away; and the old south shore is 1,400 or
-- more from the island's
do
	local function inSlab(x: number, z: number): boolean
		for _, S in W.Slabs do
			if x > S.x0 and x < S.x1 and z > S.z0 and z < S.z1 then return true end
		end
		return false
	end
	for _, S in W.Slabs do
		for _, e in { { S.x0, S.z0, S.x1, S.z0, 0, -1 }, { S.x0, S.z1, S.x1, S.z1, 0, 1 }, { S.x0, S.z0, S.x0, S.z1, -1, 0 }, { S.x1, S.z0, S.x1, S.z1, 1, 0 } } do
			local len = math.abs(e[3] - e[1]) + math.abs(e[4] - e[2])
			for t = 8, len - 8, 16 do
				local x, z = e[1] + (e[3] - e[1]) * t / len, e[2] + (e[4] - e[2]) * t / len
				if not inSlab(x + e[5], z + e[6]) then
					assert(W.sdf(x, z) >= 150, ("the island's beach reaches out of this layout's slabs at (%d, %d)"):format(x // 1, z // 1))
				end
			end
		end
	end
	for x = W.Slabs[1].x0, W.Slabs[2].x1, 16 do
		assert(W.sdf(x, W.OldShore) >= 1400, "less than 1,400 of sea between the island and the old south shore")
	end
end

----------------------------------------------------------------------------------------
-- THE BRIDGES (their chains are made below, after the city's): from an existing node straight on, two bends of radius
-- 600, on to the ring's north side
----------------------------------------------------------------------------------------
-- the Coast highway's south-east bend at C150 (RoadNetwork.CoastBounds: centre (X1, Z - R), radius R): its deck (66 wide)
-- and barrier reach 35 from its centre line (build/map/roads.lua). THE COAST FORK: the bridge's deck begins AT C150, the
-- Coast's own width, 0.05 under it (as the Bayline leaves the Coast at CO_HS), and runs straight on where the highway
-- bends north; it keeps that width for FORK.keep studs and grows to the bridge's over FORK.grow. The bend's outer barrier
-- is opened from C150 to where it crosses the bridge's own left barrier (10_clear.lua); from there the bridge's begins.
-- `start` = where a deck of the bridge's full width would clear the bend: the profile's level stretch is counted from it.
-- (the fourth layout) THE COAST BRIDGE keeps its start and its first leg on today's land exactly ((3000, 2150) to
-- (3900, 2150): the fork, its opening in the Coast's barrier and its first deck piece are as built), then runs straight
-- over the sea to the island and turns south to the ring's north side at x 5,700 (800 west of where it landed: the
-- same ring node between the same two links). Its turn stands at z 3900, on the island's shore: the farthest south
-- that keeps the climb to the full top (asserted where the profile is made); the whole bridge is under 4,300 studs
-- (asserted; it was 6,057). THE HALO BRIDGE keeps its start MXHB_01 and its first leg to (8900, 2700), then runs
-- south-west to (7450, 3700) and south to the ring at avenue 6's node (as built, 800 west).
local COAST_BEND = { x = 3000, z = 1850, r = 300, reach = 35 }
local BRIDGE_REACH = RING_W / 2 + 2
local FORK = { w0 = 66, keep = 250, grow = 150 }
local RING_NORTH = 6400 + SHIFT.z -- the ring road's north side (CITY C below)
local BRIDGES = {
	{ name = "CoastBridge", prefix = "MXCB_", from = "C150", cut0 = 450, cut1 = 150, leaves = { "Roads", "Coast" }, bend = COAST_BEND, fork = FORK,
		start = math.sqrt((COAST_BEND.r + COAST_BEND.reach) ^ 2 - (COAST_BEND.r - BRIDGE_REACH) ^ 2), longest = 4300, fullTop = true,
		verts = { V3(3000, 0, 2150), V3(3900, 0, 2150), V3(6500 + SHIFT.x, 0, 3900), V3(6500 + SHIFT.x, 0, RING_NORTH) } },
	-- (2026-11-21: Halo City and its beltway move away (35_halo_move.lua), so the Halo Bridge leaves nothing: its first
	-- node is its own, MXHB_01, where C2BS_33 stood, and its first deck piece starts there at full width with both
	-- barriers; the mainland's Halo Bridge North (layouts/main.lua) runs on north from it. `start` is the old beltway's
	-- deck edge, kept only so the profile and the nodes stand where they stood.)
	{ name = "HaloBridge", prefix = "MXHB_", cut0 = 150, cut1 = 150, start = RING_W / 2,
		verts = { V3(8900, 0, 2050), V3(8900, 0, 2700), V3(8250 + SHIFT.x, 0, 3700), V3(8250 + SHIFT.x, 0, RING_NORTH) } },
}
W.Existing = {}
for _, b in BRIDGES do
	if b.from then W.Existing[b.from] = true end
end

----------------------------------------------------------------------------------------
-- CITY C: the ring expressway's box (stage 1's, moved by SHIFT: x 4,700 .. 10,200, z 4,800 .. 7,300), the grid inset
-- 320 in it: avenues (north-south) x 5,020 + 486 k, streets (east-west) z 5,120 + 465 k; avenues 3 and 7 and street 2
-- (the Strip) are the boulevards (indexes here 1-based)
----------------------------------------------------------------------------------------
local RING = { x0 = 5500 + SHIFT.x, z0 = 6400 + SHIFT.z, x1 = 11000 + SHIFT.x, z1 = 8900 + SHIFT.z, r = 600 }
assert(RING.z0 == RING_NORTH)
local xs, zs = {}, {}
for k = 0, 10 do xs[k + 1] = RING.x0 + 320 + 486 * k end
for k = 0, 4 do zs[k + 1] = RING.z0 + 320 + 465 * k end
local WIDE_X, WIDE_Z = { [4] = true, [8] = true }, { [3] = true }
local WIDE = { kind = "road", width = 52, lanes = 4, speed = 70 }
local NARROW = { kind = "road", width = 36, lanes = 2, speed = 55 }
local WALK = { wide = 14, narrow = 12 }
W.CityC = { tag = "C", box = { xs[1], zs[1], xs[11], zs[5] }, ring = RING, xs = xs, zs = zs, wideX = WIDE_X, wideZ = WIDE_Z,
	widths = { wide = WIDE.width, narrow = NARROW.width }, sidewalk = WALK, ground = W.SURF,
	prefix = "MXC_", district = "CityC" } -- (45_signals: its crossings' names; 50_sidewalks: its chains' district)
-- the paved ground: the grid and its outermost sidewalks (its edge avenues and streets are all narrow)
local EDGE = NARROW.width / 2
local PAVED = { x0 = xs[1] - EDGE - WALK.narrow, x1 = xs[11] + EDGE + WALK.narrow, z0 = zs[1] - EDGE - WALK.narrow, z1 = zs[5] + EDGE + WALK.narrow }
W.CityC.paved = PAVED -- (75_map.lua: the city's paving on the maps)
local LAMPS = 240 -- a side's street lamps (City 2's 160 would put ~150 lights round the middle: the island's budget is 150)
local function crossName(x: number, z: number): string
	return ("MXC_%d_%d"):format(x, z)
end
-- a city street's chain: the boulevard's or the street's lanes, and its sidewalk (for the pedestrians)
-- PEDS = false (2026-11-21): the pedestrians (Shared/Peds) spread PedConfig.Count = 90 people evenly over EVERY road
-- with a `sidewalk` width in the road data, so City C's 46,700 studs of street would take most of them out of Downtown
-- and Uptown. The sidewalks are built (50_sidewalks.lua reads W.CityC.sidewalk), but the road data carries no width for
-- them until the number of people is settled with the session that owns PedConfig; then: true, and 60_world "net" again.
local PEDS = false
local function street(wide: boolean, extra: any): any
	local walk = if not PEDS then nil elseif wide then WALK.wide else WALK.narrow
	return with(with(if wide then WIDE else NARROW, { root = ROOT, lampStep = LAMPS, district = "CityC", sidewalk = walk }), extra)
end
-- THE LINKS: the grid's roads that run on to the ring (the user, 2026-11-21: "need more highway merging ... more
-- realistic in a city"; asked how many: "Every boulevard + every 2nd street"): avenues 2, 4, 6, 8, 10 (1-based; 4 and 8
-- the boulevards) north and south, streets 2, 3, 4 (3 the Strip) west and east (streets 1 and 5 would meet the ring
-- inside its rounded corners: a junction has to lie on a straight side): 16. Each { from (its grid node), to
-- (on the ring), wide, side }. None crosses the ring or stops at it: it meets it by an exit lane and a merge lane
-- (SLIP below).
local LINKS = {}
for _, i in { 2, 4, 6, 8, 10 } do
	table.insert(LINKS, { V3(xs[i], 0, zs[1]), V3(xs[i], 0, RING.z0), wide = WIDE_X[i] == true, side = "n" })
	table.insert(LINKS, { V3(xs[i], 0, zs[5]), V3(xs[i], 0, RING.z1), wide = WIDE_X[i] == true, side = "s" })
end
for _, k in { 2, 3, 4 } do
	table.insert(LINKS, { V3(xs[1], 0, zs[k]), V3(RING.x0, 0, zs[k]), wide = WIDE_Z[k] == true, side = "w" })
	table.insert(LINKS, { V3(xs[11], 0, zs[k]), V3(RING.x1, 0, zs[k]), wide = WIDE_Z[k] == true, side = "e" })
end
-- (50_sidewalks.lua) where the grid's outside sidewalk is broken: per side, each link's place along it and its width
W.CityC.links = { n = {}, s = {}, w = {}, e = {} }
for _, l in LINKS do
	table.insert(W.CityC.links[l.side], { at = if l.side == "n" or l.side == "s" then l[1].X else l[1].Z, width = (if l.wide then WIDE else NARROW).width })
end
-- EXITS AND MERGES like a real highway's (the user: "just lane merging onto highways and exits like actual highways"):
-- the game's own slip roads (RoadNetwork.SlipRoads, laid by build/map/sliproads.lua): the highway's kerb lane leaves
-- `exit` studs before the junction and curves into the road, the road's lane curves out and joins the kerb lane `merge`
-- studs after it; the road reaches its lanes `reach` studs from the junction. The Ring's own numbers of 2026-10-27.
local SLIP = { exit = 110, merge = 110, reach = 80 }
W.Slips = {} -- { node, street = the road's neighbour node | road = its chain, exit, merge, reach } for 60_world "slip"

W.Chains = {}
-- THE RING, clockwise from its north-west corner, as g1_network.py's city() lays it: on each straight side a node at
-- every junction and at most 300 apart, on each corner 5 points of its arc. (That function drops the first point of
-- every side after the first as it joins the pieces: from a corner's last arc point the ring runs straight on to the
-- side's first junction or step. Kept: these are the node places G1 ran on.) The inside is on the right.
local stops = {}
for _, b in BRIDGES do table.insert(stops, b.verts[#b.verts]) end
for _, l in LINKS do table.insert(stops, l[2]) end
for _, p in stops do -- (a junction in a corner's arc would put the ring's nodes out of order: gate G1's lesson)
	local onX = (math.abs(p.Z - RING.z0) < 1 or math.abs(p.Z - RING.z1) < 1) and p.X >= RING.x0 + RING.r + 50 and p.X <= RING.x1 - RING.r - 50
	local onZ = (math.abs(p.X - RING.x0) < 1 or math.abs(p.X - RING.x1) < 1) and p.Z >= RING.z0 + RING.r + 50 and p.Z <= RING.z1 - RING.r - 50
	assert(onX or onZ, "a ring junction off its straight sides: " .. tostring(p))
end
local corners = { V3(RING.x0, 0, RING.z0), V3(RING.x1, 0, RING.z0), V3(RING.x1, 0, RING.z1), V3(RING.x0, 0, RING.z1) }
local ringPts = {}
for c = 1, 4 do
	local a, b, nb = corners[c], corners[c % 4 + 1], corners[(c + 1) % 4 + 1]
	local u, side = (b - a).Unit, (b - a).Magnitude
	local s1 = b - u * RING.r
	local on = {}
	for _, s in stops do
		local d = s - a
		if math.abs(d.X * u.Z - d.Z * u.X) < 1 and d:Dot(u) >= -1 and d:Dot(u) <= side + 1 then table.insert(on, s) end
	end
	table.sort(on, function(p, q) return (p - a).Magnitude < (q - a).Magnitude end)
	local run = { a + u * RING.r }
	for _, s in on do table.insert(run, s) end
	table.insert(run, s1)
	for j = 2, #run do
		local q, w = run[j - 1], run[j]
		local len = (w - q).Magnitude
		if len >= 0.5 then
			local n = math.ceil(len / 300)
			local first = if #ringPts == 0 then 0 else 1
			for k = first, n do table.insert(ringPts, q:Lerp(w, k / n)) end
		end
	end
	local centre = s1 + (nb - b).Unit * RING.r
	for k = 1, 5 do
		local ang = (math.pi / 2) * k / 6
		table.insert(ringPts, centre + (s1 - centre) * math.cos(ang) + (b - s1) * math.sin(ang))
	end
end
table.insert(ringPts, ringPts[1])
local ringNames = {}
for i in ringPts do ringNames[i] = ("MXCR_%02d"):format(i) end
ringNames[#ringPts] = ringNames[1]
local function ringNode(p: Vector3): (number, string)
	for i, q in ringPts do
		if (q - p).Magnitude < 0.01 then return i, ringNames[i] end
	end
	error("no ring node at " .. tostring(p))
end
-- At each junction the ring's barrier has the flat opening the slip roads' builder expects (half the meeting road +
-- NOSE: its nose barrier fills exactly that, and it trims the barrier only where an exit or a merge lane crosses): on the
-- inside for a link, on the outside for a bridge. No lamp within 150 of a junction, where those lanes run.
local mouths, ringLampGaps = {}, {}
for _, l in LINKS do
	table.insert(mouths, { side = 1, i = (ringNode(l[2])), half = (if l.wide then WIDE else NARROW).width / 2 + NOSE })
end
for _, b in BRIDGES do table.insert(mouths, { side = -1, i = (ringNode(b.verts[#b.verts])), half = RING_W / 2 + NOSE }) end
do
	local arc, at = 0, {}
	for i = 2, #ringPts do
		arc += (ringPts[i] - ringPts[i - 1]).Magnitude
		at[i] = arc
	end
	for _, m in mouths do table.insert(ringLampGaps, { at[m.i] - 150, at[m.i] + 150 }) end
end
table.insert(W.Chains, { name = "CRing", root = ROOT, kind = "highway", width = RING_W, lanes = 6, speed = 95, pts = ringPts, nodes = ringNames,
	closed = true, lampStep = 220, lampGaps = ringLampGaps, mouths = mouths })

-- THE AVENUES: one chain each through every crossing. Avenues 3 and 7 (the boulevards) run on into links at both ends
-- (the other avenues with a link: that link starts at the avenue deck's end). Every other
-- avenue's deck reaches on over its end crossing to the edge street's far side (the street's blocks, trimmed at both
-- ends, leave the crossing to it): at a T it has its stop line (a junction box seen from the deck's end, twice the edge
-- street's half width long), at a corner of the grid none.
for i, x in xs do
	local pts, nodes, junctions = {}, {}, {}
	for k, z in zs do
		pts[k], nodes[k] = V3(x, 0, z), crossName(x, z)
		if k > 1 and k < #zs then table.insert(junctions, { i = k, half = (if WIDE_Z[k] then WIDE else NARROW).width / 2 }) end
	end
	local ch = street(WIDE_X[i] == true, { name = "CAv" .. (i - 1), pts = pts, nodes = nodes, junctions = junctions })
	if WIDE_X[i] then
		table.insert(junctions, { i = 1, half = EDGE })
		table.insert(junctions, { i = #zs, half = EDGE })
	else
		ch.trim0, ch.trim1 = -EDGE, -EDGE
		if i == 1 or i == #xs then
			local total = zs[#zs] - zs[1] + 2 * EDGE
			ch.noPaint = { { -1, 2 * EDGE + 1.5 }, { total - 2 * EDGE - 1.5, total + 1 } }
			ch.lampGaps = { { -1, 2 * EDGE + 16 }, { total - 2 * EDGE - 16, total + 1 } }
		else
			table.insert(junctions, { i = 1, half = 2 * EDGE })
			table.insert(junctions, { i = #zs, half = 2 * EDGE })
		end
	end
	table.insert(W.Chains, ch)
end
-- THE STREETS: one chain per block between two avenues, trimmed at both ends to the avenues' deck edges
for k, z in zs do
	for i = 1, #xs - 1 do
		local a, b = xs[i], xs[i + 1]
		table.insert(W.Chains, street(WIDE_Z[k] == true, { name = ("CSt%d_%d"):format(k - 1, i - 1), pts = { V3(a, 0, z), V3(b, 0, z) },
			nodes = { crossName(a, z), crossName(b, z) }, trim0 = (if WIDE_X[i] then WIDE else NARROW).width / 2,
			trim1 = (if WIDE_X[i + 1] then WIDE else NARROW).width / 2, stop0 = true, stop1 = true }))
	end
end
-- THE LINKS' CHAINS: no sidewalk, no stop line at the ring (its deck ends at the ring's: the exit and merge lanes leave
-- and join it `reach` studs before). A west / east link starts at its edge avenue's deck edge with a stop line; a
-- boulevard's north / south link at its end crossing, whose outer half it covers; another avenue's at that avenue's
-- deck end (the edge street's far side).
for n, l in LINKS do
	local _, ringName = ringNode(l[2])
	local from = crossName(l[1].X, l[1].Z)
	local ch = with(if l.wide then WIDE else NARROW, { name = "CLink" .. (n - 1), root = ROOT, lampStep = LAMPS, district = "CityC", pts = { l[1], l[2] },
		nodes = { from, ringName }, trim1 = RING_W / 2, lampGaps = { { 320 - SLIP.reach - 20, 321 } } })
	if l.side == "w" or l.side == "e" then
		ch.trim0, ch.stop0 = EDGE, true
	elseif l.wide then
		ch.junctions = { { i = 1, half = EDGE } }
	else
		ch.trim0 = EDGE
	end
	table.insert(W.Chains, ch)
	table.insert(W.Slips, { node = ringName, street = from, exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
end
W.Signals = {}
for i, x in xs do
	for k, z in zs do
		if WIDE_X[i] or WIDE_Z[k] then table.insert(W.Signals, crossName(x, z)) end
	end
end
table.sort(W.Signals) -- (G1's order: a junction's place in RoadNetwork.Signals sets its lights' offset)

----------------------------------------------------------------------------------------
-- THE BRIDGES' CHAINS. The line: g1_network.py's fillet (straights cut at most 400 apart, arcs at most 80), then its
-- no-traffic end pieces cut off (the points cut0 along and cut1 before the end become nodes). The game's highway, 96
-- wall to wall, raised, piers every 160 standing on the sea floor, lamps on the barriers every 300.
-- PROFILE (both): level with the road it leaves for the deck's first 200, up at 4 % to the top 60 over the sea (y 57),
-- a dip to y 40 at the middle of the crossing (from today's shore to the island's) and back, down at 4 % to y 0 150
-- before the island's shore; every change of grade eased over 60.
-- (the fourth layout: the crossings are short now) WHERE THE CROSSING IS TOO SHORT to climb to y 57 and come down at
-- 4 %, the top is as high as it allows: the two ramps meet (the Halo Bridge: y 44.6 at their meeting, 43.8 after the
-- easing). The dip is made only where the level top is long enough for the whole of it (850 studs): a shorter top
-- stays level (no ripple).
-- NODES: G1's, one at each end of every easing, the straights split to at most 150 (none on the stretch before the
-- deck starts: there is no deck there).
----------------------------------------------------------------------------------------
local GRADE, TOP_Y, DIP_Y, EASE, STRAIGHT, NEAR = 0.04, 57, 40, 60, 150, 12
-- g1_network.py's fillet: a polyline through `verts`, each inner corner rounded (radius up to `radius`, at most what 0.45
-- of the shorter leg allows), straights cut at most maxLine apart, arcs at most maxChord
local function fillet(verts: { Vector3 }, radius: number, maxLine: number, maxChord: number): { Vector3 }
	local out = { verts[1] }
	local function line(b: Vector3)
		local a = out[#out]
		local len = (b - a).Magnitude
		if len < 0.5 then return end
		local n = math.ceil(len / maxLine)
		for k = 1, n do table.insert(out, a:Lerp(b, k / n)) end
	end
	for i = 2, #verts do
		local v = verts[i]
		if i == #verts then
			line(v)
		else
			local au, wu = (v - verts[i - 1]).Unit, (verts[i + 1] - v).Unit
			local th = math.acos(math.clamp(au:Dot(wu), -1, 1))
			if th < 0.02 then
				line(v)
			else
				local R = math.min(radius, 0.45 * math.min((v - verts[i - 1]).Magnitude, (verts[i + 1] - v).Magnitude) / math.tan(th / 2))
				local s = v - au * (R * math.tan(th / 2))
				line(s)
				local sign = if au.X * wu.Z - au.Z * wu.X >= 0 then 1 else -1
				local r = -V3(-au.Z, 0, au.X) * (R * sign) -- from the arc's centre to its start
				local n = math.max(2, math.ceil(R * th / maxChord))
				for k = 1, n do
					local ang = sign * th * k / n
					table.insert(out, s - r + V3(r.X * math.cos(ang) - r.Z * math.sin(ang), 0, r.X * math.sin(ang) + r.Z * math.cos(ang)))
				end
			end
		end
	end
	return out
end
-- g1_network.py's stub: the point `turn` along q becomes its second point (the points before it dropped, and the next
-- one too if it lies within 60 after it)
local function stub(q: { Vector3 }, turn: number): { Vector3 }
	local left = turn
	for k = 1, #q - 1 do
		local len = (q[k + 1] - q[k]).Magnitude
		if len >= left then
			local out = { q[1], q[k]:Lerp(q[k + 1], left / len) }
			local from = if len - left > 60 then k + 1 else k + 2
			for j = from, #q do table.insert(out, q[j]) end
			return out
		end
		left -= len
	end
	error("a bridge shorter than its end pieces")
end
local function pointAt(line: { Vector3 }, S: { number }, s: number): Vector3
	for i = 2, #line do
		if S[i] >= s then return line[i - 1]:Lerp(line[i], (s - S[i - 1]) / (S[i] - S[i - 1])) end
	end
	return line[#line]
end
-- the first place along `line` where `land` changes (to 0.01 stud)
local function crossing(line: { Vector3 }, S: { number }, land: (Vector3) -> boolean): number
	for i = 2, #line do
		local was = land(line[i - 1])
		if land(line[i]) ~= was then
			local lo, hi = S[i - 1], S[i]
			while hi - lo > 0.01 do
				local mid = (lo + hi) / 2
				if land(pointAt(line, S, mid)) == was then lo = mid else hi = mid end
			end
			return (lo + hi) / 2
		end
	end
	error("a bridge that crosses no shore")
end
-- the profile's height at s: the mean of its straight-line form over the EASE studs round s, so each change of grade is a
-- parabola EASE long and the straight stretches are exact
local function profileAt(knots: { { number } }, s: number): number
	local function lineAt(t: number): number
		if t <= knots[1][1] then return knots[1][2] end
		for j = 2, #knots do
			if t <= knots[j][1] then
				local a, b = knots[j - 1], knots[j]
				return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])
			end
		end
		return knots[#knots][2]
	end
	local cuts = { s - EASE / 2 }
	for _, k in knots do
		if k[1] > s - EASE / 2 and k[1] < s + EASE / 2 then table.insert(cuts, k[1]) end
	end
	table.insert(cuts, s + EASE / 2)
	local sum = 0
	for j = 2, #cuts do sum += (lineAt(cuts[j - 1]) + lineAt(cuts[j])) / 2 * (cuts[j] - cuts[j - 1]) end
	return sum / EASE
end
W.Bridges = {} -- (10_clear.lua) each bridge's nodes, the road it leaves (its folder under Map), its opening in that road's barrier
W.Profiles = {} -- (the report, and whoever checks a profile) each bridge's knots { studs along it, y }
local BRIDGE = { kind = "highway", width = RING_W, lanes = 6, speed = 95, root = ROOT, raised = true, piers = true, pierStep = 160, seaPiers = true,
	deckLamps = true, lampStep = 300 }
for _, b in BRIDGES do
	local line = reversed(stub(reversed(stub(fillet(b.verts, 600, 400, 80), b.cut0)), b.cut1))
	local S = { 0 }
	for i = 2, #line do S[i] = S[i - 1] + (line[i] - line[i - 1]).Magnitude end
	local total = S[#line]
	local sMain = crossing(line, S, function(p: Vector3): boolean return p.Z < W.OldShore end)
	local sIsland = crossing(line, S, function(p: Vector3): boolean return W.sdf(p.X, p.Z) <= 0 end)
	-- (never later than the first piece's end: that piece is the deck on today's land, level and capped)
	assert(not b.longest or total <= b.longest, ("%s is %.0f studs long: over its %d"):format(b.name, total, b.longest or 0))
	local up = math.min(b.start + 200, b.cut0)
	local down1 = sIsland - 150
	assert(down1 - up >= 2 * EASE, b.name .. ": no room to climb at all")
	local topY = math.min(TOP_Y, GRADE * (down1 - up) / 2)
	assert(not b.fullTop or topY == TOP_Y, b.name .. ": too short to climb to its full top")
	local top = up + topY / GRADE
	local down0 = down1 - topY / GRADE
	local half = (TOP_Y - DIP_Y) / GRADE
	local list = { { 0, 0 }, { up, 0 }, { top, topY } }
	if down0 - top >= 2 * half then
		local mid = math.max(top + half, math.min((sMain + sIsland) / 2, down0 - half))
		for _, k in { { mid - half, topY }, { mid, DIP_Y }, { mid + half, topY } } do table.insert(list, k) end
	end
	for _, k in { { down0, topY }, { down1, 0 }, { total, 0 } } do table.insert(list, k) end
	local knots = {}
	for _, k in list do
		if #knots == 0 or k[1] > knots[#knots][1] + 1e-6 then table.insert(knots, k) end
	end
	W.Profiles[b.name] = knots
	local eases = {}
	for j = 2, #knots - 1 do
		table.insert(eases, knots[j][1] - EASE / 2)
		table.insert(eases, knots[j][1] + EASE / 2)
	end
	table.sort(eases)
	local pts, names, split = { line[1] }, { b.from or b.prefix .. "01" }, {}
	local function add(s: number, at: Vector3)
		table.insert(pts, V3(at.X, profileAt(knots, s), at.Z))
		table.insert(names, ("%s%02d"):format(b.prefix, #pts))
	end
	for i = 2, #line do
		local cuts = { S[i - 1] }
		-- (the fourth layout: an easing's end within NEAR of a point of the line gets no node of its own: the deck's
		-- piece there would be a few studs long, and the planner turned the Halo Bridge's traffic round at a piece 2.6
		-- long; the profile is off its parabola by under 0.05 there, the grade no steeper)
		for _, e in eases do
			if e > S[i - 1] + NEAR and e < S[i] - NEAR then table.insert(cuts, e) end
		end
		table.insert(cuts, S[i])
		for j = 2, #cuts do
			local lo = if cuts[j - 1] < b.start and b.start < cuts[j] then b.start else cuts[j - 1]
			local n = math.max(1, math.ceil((cuts[j] - lo) / STRAIGHT - 1e-9))
			for m = 1, n - 1 do
				local s = lo + (cuts[j] - lo) * m / n
				add(s, pointAt(line, S, s))
			end
			add(cuts[j], if j == #cuts then line[i] else pointAt(line, S, cuts[j]))
		end
		if i == 2 then split[1] = #pts elseif i == #line - 1 then split[2] = #pts end
	end
	-- (the layout's own check, as the west's and the east's bridges have it: the deck never steeper than GRADE)
	for i = 2, #pts do
		local run = (V3(pts[i].X, 0, pts[i].Z) - V3(pts[i - 1].X, 0, pts[i - 1].Z)).Magnitude
		assert(math.abs(pts[i].Y - pts[i - 1].Y) <= GRADE * run + 0.001, b.name .. ": steeper than its grade at " .. names[i])
	end
	local _, landing = ringNode(line[#line])
	names[#names] = landing
	local function piece(name: string, i0: number, i1: number, extra: any)
		local ch = with(BRIDGE, extra)
		ch.name, ch.pts, ch.nodes = name, table.move(pts, i0, i1, 1, {}), table.move(names, i0, i1, 1, {})
		table.insert(W.Chains, ch)
	end
	-- the first piece lies on today's land, level with the road it leaves: a ground-level deck (the road layer caps the
	-- terrain under it and culls no lamp round it), lamps beside it, no piers
	local stub0 = { traffic = false, raised = false, piers = false, deckLamps = false }
	-- (a bridge that meets its highway square on: the opening the slip roads' nose fills, as at the ring)
	local across, open, halfAt = RING_W / 2 + NOSE, nil, nil
	if b.fork then
		local f = b.fork
		local function widthAt(s: number): number
			return f.w0 + (RING_W - f.w0) * math.clamp((s - f.keep) / f.grow, 0, 1)
		end
		local along, widths = 0, {}
		for i = 1, split[1] do
			if i > 1 then along += (pts[i] - pts[i - 1]).Magnitude end
			widths[i] = widthAt(along)
		end
		-- where the bend's outer barrier (bend.r + reach - 1 from its centre; the fork leaves it at a tangent) crosses the
		-- deck's left barrier (half the deck + 1 off its line; the deck's width runs straight from node to node)
		local s2 = (pts[2] - pts[1]).Magnitude
		local function gap(s: number): number
			local h = (widths[1] + (widths[2] - widths[1]) * s / s2) / 2 + 1
			return math.sqrt(s * s + (b.bend.r - h) ^ 2) - (b.bend.r + b.bend.reach - 1)
		end
		local lo, hi = 0, s2
		assert(gap(lo) < 0 and gap(hi) > 0, b.name .. ": the fork's first deck piece does not clear the bend")
		while hi - lo > 0.01 do
			local mid = (lo + hi) / 2
			if gap(mid) < 0 then lo = mid else hi = mid end
		end
		open = hi + 3
		across = (widths[1] + (widths[2] - widths[1]) * open / s2) / 2 + 2
		halfAt = function(s: number): number return widthAt(s) / 2 end
		stub0.lowStart, stub0.widths = true, widths
		stub0.barrierGaps = { [-1] = { { -1, open } } }
		stub0.lampGaps = { { -1, open + 60 } }
	elseif b.from then
		stub0.trim0 = b.start
	end
	piece(b.name .. "Stub0", 1, split[1], stub0)
	piece(b.name .. "Stub1", split[2], #pts, { traffic = false, trim1 = RING_W / 2 })
	-- the landing on the ring, and a bridge that leaves a highway square on, by an exit and a merge lane (the Coast
	-- Bridge forks off the Coast highway: lanes that run straight on need none; the Halo Bridge leaves no road any more)
	table.insert(W.Slips, { node = landing, road = b.name .. "Stub1", exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
	if b.from and not b.fork then
		table.insert(W.Slips, { node = b.from, road = b.name .. "Stub0", exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
	end
	piece(b.name, split[1], split[2], {})
	-- (10_clear.lua) the barrier of the road it leaves (none: no opening) goes within `across` of the bridge's line, along
	-- its first `open` studs (nil: its whole first straight); trees and lamps within halfAt(along) + 12 of it (nil: the
	-- full deck's half)
	table.insert(W.Bridges, { name = b.name, pts = pts, leaves = b.leaves, bend = b.bend, across = across, open = open, halfAt = halfAt })
end
W.Beds = W.Bridges -- (10_clear.lua: the region's beds on today's land)

----------------------------------------------------------------------------------------
-- WHERE A DECK IS: every chain's deck (its ends trimmed back, or reaching on over a crossing) in a 128-stud grid
----------------------------------------------------------------------------------------
local NEAR = {}
for _, ch in W.Chains do
	for i = 2, #ch.pts do
		local a, b = ch.pts[i - 1], ch.pts[i]
		if i == 2 and ch.trim0 then a += (b - a).Unit * ch.trim0 end
		if i == #ch.pts and ch.trim1 then b += (a - b).Unit * ch.trim1 end
		local s = { ax = a.X, az = a.Z, bx = b.X, bz = b.Z, full = ch.width / 2 }
		local reach = s.full + 48
		for gx = math.floor((math.min(a.X, b.X) - reach) / 128), math.floor((math.max(a.X, b.X) + reach) / 128) do
			for gz = math.floor((math.min(a.Z, b.Z) - reach) / 128), math.floor((math.max(a.Z, b.Z) + reach) / 128) do
				local key = gx * 4096 + gz
				NEAR[key] = NEAR[key] or {}
				table.insert(NEAR[key], s)
			end
		end
	end
end
-- how far (x, z) is from the edge of the nearest deck (negative on one; math.huge where none is within ~48)
function W.roadGap(x: number, z: number): number
	local list = NEAR[math.floor(x / 128) * 4096 + math.floor(z / 128)]
	if not list then return math.huge end
	local best = math.huge
	for _, s in list do
		local dx, dz = s.bx - s.ax, s.bz - s.az
		local u = math.clamp(((x - s.ax) * dx + (z - s.az) * dz) / (dx * dx + dz * dz), 0, 1)
		best = math.min(best, math.sqrt((s.ax + dx * u - x) ^ 2 + (s.az + dz * u - z) ^ 2) - s.full)
	end
	return best
end
-- the island's ground and its material: level; bare and 1.2 lower under a deck (City 2's rule), sand by the shore,
-- paved in the city, grass elsewhere; off the shore a sand beach down to -4.6 over 36, then to the sea floor over 114
function W.height(x: number, z: number): (number, string)
	local d = W.sdf(x, z)
	if d <= 0 then
		if W.roadGap(x, z) < -5 then return W.SURF - 1.2, "Ground" end
		if d > -14 then return W.SURF, "Sand" end
		if x >= PAVED.x0 and x <= PAVED.x1 and z >= PAVED.z0 and z <= PAVED.z1 then return W.SURF, "Pavement" end
		return W.SURF, "Grass"
	elseif d < 36 then
		return W.SURF + (-4.6 - W.SURF) * (d / 36), "Sand"
	elseif d < 150 then
		return -4.6 + (W.FLOOR + 4.6) * smooth((d - 36) / 114), "Sand"
	end
	return W.FLOOR, "Sand"
end

----------------------------------------------------------------------------------------
-- THE BORDER (70_border.lua): in the sea, from the old west bound's south end round the island to the old east bound's;
-- the unseen walls' centre line. The world's box follows it.
----------------------------------------------------------------------------------------
W.Border = { V3(-2312, 0, 2962), V3(-2312, 0, 4600), V3(900, 0, 9900), V3(2500, 0, 10700), V3(13500, 0, 10700), V3(15400, 0, 9900),
	V3(15400, 0, 6400), V3(11162, 0, 3000), V3(11162, 0, 2962) }
W.Bounds = { x0 = -2300, x1 = 15412, z0 = -1550, z1 = 10712 }
W.OldBounds = { x0 = -2300, x1 = 11150, z0 = -1550, z1 = 2950 }
-- the old walls the border opens (70_border.lua): the old south bound, Map.Bounds' pieces on z 2,962 (W.OldBounds.z1 +
-- half the bounds' 24)
W.OldWalls = { folders = { "Bounds" }, boxes = { { x0 = -math.huge, x1 = math.huge, z0 = W.OldBounds.z1 + 11, z1 = W.OldBounds.z1 + 13 } } }

-- the grids the city kit builds (45_signals, 50_sidewalks, 55_buildings: W.CityC), as a list for every region
W.Grids = { W.CityC }
-- (90_check.lua "count") where a player stands in City C: its middle and the middle of each of its ring's corner arcs
do
	local k = RING.r * (1 - math.sqrt(0.5))
	W.Spots = {
		{ "the middle", V3((RING.x0 + RING.x1) / 2, 0, (RING.z0 + RING.z1) / 2) },
		{ "the ring's NW corner", V3(RING.x0 + k, 0, RING.z0 + k) }, { "the ring's NE corner", V3(RING.x1 - k, 0, RING.z0 + k) },
		{ "the ring's SE corner", V3(RING.x1 - k, 0, RING.z1 - k) }, { "the ring's SW corner", V3(RING.x0 + k, 0, RING.z1 - k) },
	}
end

----------------------------------------------------------------------------------------
-- THE MAPS (75_map.lua; 94_map_check.lua measures them): what this region adds to UI/MapData between --[[MXB]] ..
-- --[[MXE]] (`marks`), as one row of MinimapPOI's DISTRICTS and one of MapRoadNames' NAMES (comment `row`): the sea of
-- the box below the old map (`over`: in bands round the island, which is convex: one stretch of land a line; and a ring
-- along its shore), its beach, City C's paving (W.Grids' paved), the footprints standing in Map.MXBuildings (the
-- sample block is gone for good; 57_fill.lua's buildings stand in that folder now), CORAL KEY at the ring's middle, the
-- bridges' and the ring's names. Its bounds line takes City 2's place (W.Bounds).
----------------------------------------------------------------------------------------
-- (the fourth layout) THE EAST LAND'S SOUTH-WEST SHORE NOW REACHES INTO THIS BOX (x 13,900 on, down to z 3,650 at
-- x 15,412), and 75_map.lua draws a box's sea wherever this layout's own land is not: so east of x 14,000 `over`
-- begins at z 3,900 (layouts/east.lua's map takes the corner left out: its EDGE; where the two overlap both hold only
-- sea). Until the east's own 75_map.lua "apply" has run, that corner (1,412 x 950) shows as land on the maps.
W.Map = {
	marks = "MX", row = "MX SOUTH", shore = W.Island, convex = true, buildings = "MXBuildings",
	over = { { x0 = W.Bounds.x0, x1 = 14000, z0 = W.OldBounds.z1, z1 = W.Bounds.z1 }, { x0 = 14000, x1 = W.Bounds.x1, z0 = 3900, z1 = W.Bounds.z1 } },
	name = { id = "CoralKey", label = "CORAL KEY", x = (RING.x0 + RING.x1) / 2, z = (RING.z0 + RING.z1) / 2 },
	roads = { { "CoastBridge", "Coast Bridge" }, { "CoastBridgeStub0", "Coast Bridge" }, { "CoastBridgeStub1", "Coast Bridge" },
		{ "HaloBridge", "Halo Bridge" }, { "HaloBridgeStub0", "Halo Bridge" }, { "HaloBridgeStub1", "Halo Bridge" }, { "CRing", "Coral Loop" } },
}
-- (94_map_check.lua) where the minimap is looked at (true: a place of the old map, a fair yardstick for the map without
-- this region), what the canvas has to hold (the island's middle, each bridge's far end), the roads whose drawn widths
-- it reads
do
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in ISLAND do
		x0, x1, z0, z1 = math.min(x0, p[1]), math.max(x1, p[1]), math.min(z0, p[2]), math.max(z1, p[2])
	end
	local need = { { "the island's middle", (x0 + x1) / 2, (z0 + z1) / 2 } }
	for _, b in W.Bridges do
		local e = b.pts[#b.pts]
		table.insert(need, { b.name .. "'s far end", e.X, e.Z })
	end
	W.Map.check = {
		at = { { "Downtown", 0, 0, true }, { "Halo City's old ground", 8900, 576, true }, { "Coral Key's middle", W.Map.name.x, W.Map.name.z, false } },
		need = need, highway = "CRing", street = "CSt0_0",
	}
end
return W
