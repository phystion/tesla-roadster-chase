-- map-expansion/layouts/south_z3b.lua (contract Z3b, 2026-11-23): layouts/south.lua as built with Coral Key's west re-laid
-- (the block CONTRACT Z3b, written by tools/z3b_layout.py). To build it, copy it over layouts/south.lua (keep the built one
-- as pre/Z3b/layouts/south.lua): reports/Z3b.md has the order.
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
-- CONTRACT Z3b (2026-11-23, contracts/Zb_city_district.md): ONE DISTRICT RE-LAID, "SEA FAN" (Coral Key's west: the grid's
-- 12 blocks between its west edge and avenue 3, and the verge out to the ring road). Its standing streets go (avenues 0,
-- 1, 2 and the five streets' west pieces, the Strip's among them); in their place A SHORE FAN round the point F = (6428,
-- 6050), 50 west of avenue 3 on the Strip's line: the SPINE, a 52-wide crescent (radius 465) that leaves avenue 3 on
-- streets 1 and 3's old lines (36 wide there, as they met it: avenue 3's junctions keep their boxes) and bows round the
-- fan's SQUARE; an outer crescent (930) on streets 0 and 4's old lines; a crescent lane (700, 24 wide) between them; short
-- streets that fan out toward the water square to the crescents, each at its own angle (degrees from due west, + north:
-- inside 62 / 35 / 0 / -29 / -52, outside 40 / 20.0 / 0 / -10.2 / -40: the halves are not mirror images, so no block is its
-- neighbour's twin), three of the outer ones bending onto the ring road's links 0, 10 and 1, the axis running on to link
-- 12; BEACH DRIVE on avenue 0's old line, its corners rounded with the ring road's, bowing 30 west between links 12 and
-- 14 (Tarpon Way's T at the bay's apex); THE LAGOON (water by terrain: W.height below), a crescent basin round F between
-- the outer crescent and Beach Drive, crossed by three small bridges (the axis, Marlin Way, Tarpon Way). Every standing
-- node the district's edge needs stays where it stands (avenue 3's five; the five links' inner ends: their slip sides
-- unchanged).
-- THE RELIEF (contract G1, 2026-11-23: no district is flat): the fan rises from the shore to a dune ridge. Beach Drive,
-- avenue 3 and every standing node stay at the sea's level (0; each join level for its first 52 studs); Pearl Lane runs
-- on the ridge (13 .. 17 at its junctions) and over LAGOON WAY's CUTTING on a level bridge at 25: the axis passes under it
-- at 4 with 19 clear, between retaining walls (no junction: the crossing is not in the network); Sea Fan Crescent climbs
-- from avenue 3 to 12 at the axis, round THE RAISED SQUARE (its plaza at 12, the east path a 9.4 % ramp up from avenue
-- 3); the short streets climb over the ridge (Ibis 4 / 13 / 5, Pelican 9 / 17 / 8 ...: hill streets, 6 .. 8 %); the three
-- lagoon bridges are humped (Lagoon Way's to 10.5, Tarpon Way's to 6) and MARLIN WAY's is a sharp crest meant to lift a
-- fast car (8 % in, 8 % out, its run-out marked by white bars). Every junction is a level plateau; between them each
-- street's grade changes at most 3 % per 16 studs (a vertical curve of 12-stud chords). The ground is the layout's own:
-- Z3.ground (from tools/z3b_ground.py: under every deck its bed, under every sidewalk 1.0 under its top, every building
-- on a pad at its door's street level, the courts and lawns relaxed between them).
-- The plan: reports/Z3b_plan.png, Z3b_plan_big.png, Z3b_relief.png; the numbers and checks: reports/Z3b.md; the data is
-- made by tools/z3b_gen.py, z3b_blocks.py and z3b_ground.py and written here by tools/z3b_layout.py (never by hand).
-- 72_district_C.lua builds everything of it that is not a road from W.Z3b.
-- How the chains are made: root MXSouth (laid by 40_roads.lua per chain); node names MXC_F.. (junctions MXC_FJ.. but the
-- two lit ones, which keep the names of the Strip's lit crossings that go, MXC_5506_6050 and MXC_5992_6050; the
-- end-to-end joins MXC_FM..: the region's own prefix, so 45_signals and 60_world treat them as City C's); a road that
-- gives way STARTS at the junction under the other's deck (lowStart, its tuck and junction box by the layout's joint
-- rule: tools/z3b_geom.py); lamps every 240 on the spine, 300 on the others, none over the lagoon.
-- AI TRAFFIC: W.Z3b.Traffic (true here): the spine, the outer crescent, the axis and Beach Drive carry street traffic
-- (variant A. B is the delivered one: the spine, the outer crescent and Beach Drive. Offline, on src's RoadNetwork as of
-- 2026-11-23 06:34Z, the traffic planner scheduled every tour in 27 of 30 seeds with it, the same seeds as the flat district
-- (the heights changed nothing), today's network 29, the fallbacks C = the spine and Beach Drive 30 and D = Beach Drive
-- alone 29; tools/z3b_data also holds A = B and the axis. Beach Drive is in every one: it carries on the ring's five links,
-- which would end dead without it. reports/Z3b.md section 6.)
----------------------------------------------------------------------------------------
do
	local Z3 = { Traffic = true } -- THE SWITCH: true = the district's main streets carry AI traffic
	W.Z3b = Z3
	Z3.variant = "A"
	Z3.F = V3(6428, 0, 6050)
	Z3.seam = { 6478, 4860, 5300, 4860, 5229.52, 4864.62, 5160.24, 4878.4, 5093.35, 4901.11, 5030, 4932.35, 4971.27, 4971.59, 4918.16, 5018.16, 4871.59, 5071.27, 4832.35, 5130, 4801.11, 5193.35, 4778.4, 5260.24, 4764.62, 5329.52, 4760, 5400, 4760, 6700, 4764.62, 6770.48, 4778.4, 6839.76, 4801.11, 6906.65, 4832.35, 6970, 4871.59, 7028.73, 4918.16, 7081.84, 4971.27, 7128.41, 5030, 7167.65, 5093.35, 7198.89, 5160.24, 7221.6, 5229.52, 7235.38, 5300, 7240, 6478, 7240 }
	Z3.prefix = "MXC_F"
	local function inPoly(s: { number }, x: number, z: number): boolean
		local ins = false
		local n = #s // 2
		for i = 1, n do
			local j = i % n + 1
			local ax, az, bx, bz = s[2 * i - 1], s[2 * i], s[2 * j - 1], s[2 * j]
			if (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end
		end
		return ins
	end
	Z3.inPoly = inPoly
	function Z3.inDistrict(x: number, z: number): boolean
		return inPoly(Z3.seam, x, z)
	end
	-- 1. THE CHAINS THAT GO (the grid's streets inside): out of W.Chains; their decks' middle lines kept as Z3.goneSegs
	-- (ax, az, bx, bz, half) for 72's "terrain" (it writes the ground again where a deck went)
	Z3.gone = { "CAv0", "CAv1", "CAv2", "CSt0_0", "CSt0_1", "CSt0_2", "CSt1_0", "CSt1_1", "CSt1_2", "CSt2_0", "CSt2_1", "CSt2_2", "CSt3_0", "CSt3_1", "CSt3_2", "CSt4_0", "CSt4_1", "CSt4_2" }
	Z3.goneSegs = { 5020, 5102, 5020, 5585, 18, 5020, 5585, 5020, 6050, 18, 5020, 6050, 5020, 6515, 18, 5020, 6515, 5020, 6998, 18, 5506, 5102, 5506, 5585, 18, 5506, 5585, 5506, 6050, 18, 5506, 6050, 5506, 6515, 18, 5506, 6515, 5506, 6998, 18, 5992, 5102, 5992, 5585, 18, 5992, 5585, 5992, 6050, 18, 5992, 6050, 5992, 6515, 18, 5992, 6515, 5992, 6998, 18, 5038, 5120, 5488, 5120, 18, 5524, 5120, 5974, 5120, 18, 6010, 5120, 6452, 5120, 18, 5038, 5585, 5488, 5585, 18, 5524, 5585, 5974, 5585, 18, 6010, 5585, 6452, 5585, 18, 5038, 6050, 5488, 6050, 26, 5524, 6050, 5974, 6050, 26, 6010, 6050, 6452, 6050, 26, 5038, 6515, 5488, 6515, 18, 5524, 6515, 5974, 6515, 18, 6010, 6515, 6452, 6515, 18, 5038, 6980, 5488, 6980, 18, 5524, 6980, 5974, 6980, 18, 6010, 6980, 6452, 6980, 18 }
	local GONE = {}
	for _, n in Z3.gone do GONE[n] = true end
	local kept = {}
	for _, ch in W.Chains do
		if not GONE[ch.name] then table.insert(kept, ch) end
	end
	assert(#W.Chains - #kept == #Z3.gone, "Z3b: a chain to go is not in the layout")
	W.Chains = kept
	-- 2. LIGHTS: the Strip's two lit crossings inside no longer stand; the district's two lit junctions (the axis at the
	-- spine and at the outer crescent) TAKE THEIR NAMES (MXC_5992_6050, 29 studs off, MXC_5506_6050, 8 studs off).
	-- A junction's place in RoadNetwork.Signals sets its lights' offset and 60_world "net" keeps a standing name in its
	-- place, so no light anywhere changes its timing. Gone / new: none.
	Z3.signalsGone = {  }
	Z3.signalsNew = {  }
	Z3.signalsKept = { "MXC_5992_6050", "MXC_5506_6050" }
	local sig = {}
	for _, n in W.Signals do
		if not table.find(Z3.signalsGone, n) then table.insert(sig, n) end
	end
	assert(#W.Signals - #sig == #Z3.signalsGone, "Z3b: a junction with lights to go is not in the list")
	for _, n in Z3.signalsKept do assert(table.find(sig, n), "Z3b: a lit name to keep is not in the list: " .. n) end
	for _, n in Z3.signalsNew do table.insert(sig, n) end
	W.Signals = sig
	-- 3. THE NEW CHAINS: n name, w width, l lanes, sp speed, tr may carry traffic (Z3.Traffic), p points (x, z), y their node
	-- heights (the deck's top 0.4 over), nd nodes, t0 / t1 trims, low lowStart, j junction marks (point index, half), s0 / s1
	-- stop lines, wd widths (the spine's throats), lg lamp gaps (studs along: none over the lagoon), ls lamp step, lab the
	-- map's name
	local CH = {
		{ n = "CZSpine", w = 52, l = 4, sp = 55, tr = true, lab = "Sea Fan Crescent", t0 = 26, t1 = 26, s0 = true, s1 = true, j = { 16, 18.03, 28, 18.03, 42, 18.03, 54, 18.08, 67, 18.01 }, wd = { 36, 36, 36, 36, 36, 44, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 44, 44, 44, 36, 36, 36 }, ls = 240, nd = { "MXC_6478_5585", "MXC_FSP_01", "MXC_FSP_02", "MXC_FSP_03", "MXC_FSP_04", "MXC_FSP_05", "MXC_FSP_06", "MXC_FSP_07", "MXC_FSP_08", "MXC_FSP_09", "MXC_FSP_10", "MXC_FSP_11", "MXC_FSP_12", "MXC_FSP_13", "MXC_FSP_14", "MXC_FJ01", "MXC_FSP_16", "MXC_FSP_17", "MXC_FSP_18", "MXC_FSP_19", "MXC_FSP_20", "MXC_FSP_21", "MXC_FSP_22", "MXC_FSP_23", "MXC_FSP_24", "MXC_FSP_25", "MXC_FSP_26", "MXC_FJ02", "MXC_FSP_28", "MXC_FSP_29", "MXC_FSP_30", "MXC_FSP_31", "MXC_FSP_32", "MXC_FSP_33", "MXC_FSP_34", "MXC_FSP_35", "MXC_FSP_36", "MXC_FSP_37", "MXC_FSP_38", "MXC_FSP_39", "MXC_FSP_40", "MXC_5992_6050", "MXC_FSP_42", "MXC_FSP_43", "MXC_FSP_44", "MXC_FSP_45", "MXC_FSP_46", "MXC_FSP_47", "MXC_FSP_48", "MXC_FSP_49", "MXC_FSP_50", "MXC_FSP_51", "MXC_FSP_52", "MXC_FJ04", "MXC_FSP_54", "MXC_FSP_55", "MXC_FSP_56", "MXC_FSP_57", "MXC_FSP_58", "MXC_FSP_59", "MXC_FSP_60", "MXC_FSP_61", "MXC_FSP_62", "MXC_FSP_63", "MXC_FSP_64", "MXC_FSP_65", "MXC_FJ05", "MXC_FSP_67", "MXC_FSP_68", "MXC_FSP_69", "MXC_FSP_70", "MXC_FSP_71", "MXC_FSP_72", "MXC_FSP_73", "MXC_FSP_74", "MXC_FSP_75", "MXC_FSP_76", "MXC_FSP_77", "MXC_FSP_78", "MXC_FSP_79", "MXC_FSP_80", "MXC_FSP_81", "MXC_FSP_82", "MXC_6478_6515" }, p = { 6478, 5585, 6448, 5585, 6428, 5585, 6420.98, 5585.21, 6413.96, 5585.43, 6399.61, 5585.87, 6371.33, 5588.47, 6343.26, 5592.79, 6315.51, 5598.81, 6288.17, 5606.52, 6261.36, 5615.89, 6253.28, 5619.27, 6247.73, 5621.6, 6242.18, 5623.93, 6235.17, 5626.87, 6209.7, 5639.43, 6185.9, 5652.99, 6178.68, 5657.69, 6170.82, 5662.81, 6162.95, 5667.93, 6140.92, 5684.2, 6119.88, 5701.74, 6099.91, 5720.48, 6081.08, 5740.37, 6075.04, 5747.55, 6069, 5754.73, 6063.46, 5761.33, 6047.09, 5783.29, 6031.52, 5807.04, 6027.75, 5813.64, 6023.86, 5820.44, 6017.43, 5831.7, 6004.87, 5857.17, 5993.89, 5883.36, 5984.52, 5910.17, 5976.81, 5937.51, 5970.79, 5965.26, 5966.47, 5993.33, 5965.28, 6006.24, 5964.56, 6014.05, 5963.87, 6021.61, 5963, 6050, 5963.93, 6079.4, 5964.55, 6085.96, 5965.2, 6092.74, 5966.72, 6108.68, 5971.35, 6137.73, 5977.81, 6166.43, 5986.07, 6194.66, 5996.1, 6222.31, 6002.51, 6236.99, 6005.23, 6243.24, 6007.86, 6249.27, 6021.3, 6275.44, 6034.89, 6298.38, 6040.1, 6306.12, 6044.94, 6313.31, 6049.77, 6320.5, 6053.43, 6325.32, 6065.9, 6341.73, 6083.21, 6362.01, 6097.48, 6376.89, 6101.66, 6381.25, 6108.01, 6387.15, 6114.35, 6393.05, 6121.19, 6399.41, 6141.72, 6416.43, 6163.51, 6432.45, 6171.01, 6437.33, 6178.6, 6442.25, 6186.19, 6447.18, 6209.7, 6460.57, 6235.17, 6473.13, 6261.36, 6484.11, 6288.17, 6493.48, 6315.51, 6501.19, 6343.26, 6507.21, 6371.33, 6511.53, 6399.61, 6514.13, 6413.6, 6514.56, 6420.8, 6514.78, 6428, 6515, 6448, 6515, 6478, 6515 }, y = { 0, 0, 0, 0.024, 0.136, 0.46, 1.101, 1.743, 2.384, 3.025, 3.666, 3.864, 3.966, 4, 4, 4, 4, 4, 4.083, 4.33, 5.412, 6.5, 7.588, 8.67, 8.917, 9, 9, 9, 9, 9, 9.058, 9.248, 9.665, 10.083, 10.5, 10.917, 11.335, 11.752, 11.942, 12, 12, 12, 12, 12, 11.956, 11.752, 11.376, 11, 10.624, 10.248, 10.044, 10, 10, 10, 10, 10, 9.93, 9.719, 9.488, 8.584, 7.416, 6.512, 6.281, 6.07, 6, 6, 6, 6, 6, 5.923, 5.723, 5.094, 4.434, 3.773, 3.112, 2.452, 1.791, 1.13, 0.47, 0.144, 0.025, 0, 0, 0 } },
		{ n = "CZOuter", w = 36, l = 2, sp = 45, tr = true, lab = "Coral Crescent", t0 = 26, t1 = 26, s0 = true, s1 = true, j = { 15, 18.02, 24, 18.01, 26, 18, 32, 18, 40, 18.01, 44, 18.02, 53, 18.04, 58, 18.03, 65, 18.02 }, ls = 300, nd = { "MXC_6478_5120", "MXC_FOC_01", "MXC_FOC_02", "MXC_FOC_03", "MXC_FOC_04", "MXC_FOC_05", "MXC_FOC_06", "MXC_FOC_07", "MXC_FOC_08", "MXC_FOC_09", "MXC_FOC_10", "MXC_FOC_11", "MXC_FOC_12", "MXC_FOC_13", "MXC_FJ10", "MXC_FOC_15", "MXC_FOC_16", "MXC_FOC_17", "MXC_FOC_18", "MXC_FOC_19", "MXC_FOC_20", "MXC_FOC_21", "MXC_FOC_22", "MXC_FJ11", "MXC_FOC_24", "MXC_FJ12", "MXC_FOC_26", "MXC_FOC_27", "MXC_FOC_28", "MXC_FOC_29", "MXC_FOC_30", "MXC_FJ13", "MXC_FOC_32", "MXC_FOC_33", "MXC_FOC_34", "MXC_FOC_35", "MXC_FOC_36", "MXC_FOC_37", "MXC_FOC_38", "MXC_5506_6050", "MXC_FOC_40", "MXC_FOC_41", "MXC_FOC_42", "MXC_FJ15", "MXC_FOC_44", "MXC_FOC_45", "MXC_FOC_46", "MXC_FOC_47", "MXC_FOC_48", "MXC_FOC_49", "MXC_FOC_50", "MXC_FOC_51", "MXC_FJ16", "MXC_FOC_53", "MXC_FOC_54", "MXC_FOC_55", "MXC_FOC_56", "MXC_FJ17", "MXC_FOC_58", "MXC_FOC_59", "MXC_FOC_60", "MXC_FOC_61", "MXC_FOC_62", "MXC_FOC_63", "MXC_FJ18", "MXC_FOC_65", "MXC_FOC_66", "MXC_FOC_67", "MXC_FOC_68", "MXC_FOC_69", "MXC_FOC_70", "MXC_FOC_71", "MXC_FOC_72", "MXC_FOC_73", "MXC_FOC_74", "MXC_FOC_75", "MXC_FOC_76", "MXC_FOC_77", "MXC_FOC_78", "MXC_FOC_79", "MXC_FOC_80", "MXC_FOC_81", "MXC_6478_6980" }, p = { 6478, 5120, 6448, 5120, 6428, 5120, 6419.5, 5120.19, 6386.7, 5120.92, 6345.48, 5123.67, 6304.42, 5128.25, 6263.6, 5134.65, 6223.11, 5142.85, 6183.03, 5152.84, 6143.42, 5164.61, 6104.38, 5178.12, 6065.98, 5193.36, 6028.29, 5210.28, 5991.39, 5228.86, 5956.77, 5248.23, 5923, 5269.06, 5890.15, 5291.3, 5858.28, 5314.93, 5827.45, 5339.9, 5797.71, 5366.16, 5769.12, 5393.67, 5741.72, 5422.37, 5715.58, 5452.21, 5690.18, 5483.85, 5666.19, 5516.57, 5643.64, 5550.33, 5622.58, 5585.03, 5603.06, 5620.62, 5585.11, 5657.02, 5568.76, 5694.18, 5554.05, 5732.01, 5541.02, 5770.43, 5529.67, 5809.37, 5520.03, 5848.77, 5512.12, 5888.56, 5505.95, 5928.65, 5501.54, 5968.97, 5498.88, 6009.45, 5498, 6050, 5498.91, 6091.2, 5501.65, 6132.31, 5506.2, 6173.26, 5512.57, 6213.97, 5519.75, 6249.25, 5521.28, 6256.79, 5531.99, 6299.15, 5544.69, 6340.96, 5559.33, 6382.13, 5575.89, 6422.56, 5594.32, 6462.17, 5597.89, 6468.99, 5614.6, 6500.87, 5632.51, 6531.77, 5651.59, 6561.95, 5671.82, 6591.37, 5693.16, 6620, 5715.58, 6647.79, 5741.24, 6677.1, 5745.69, 6681.78, 5768.1, 6705.31, 5796.12, 6732.37, 5820.42, 6753.94, 5825.25, 6758.23, 5855.43, 6782.85, 5888.39, 6807.44, 5922.39, 6830.55, 5957.39, 6852.14, 5993.3, 6872.16, 6030.07, 6890.57, 6067.61, 6907.33, 6105.86, 6922.42, 6144.73, 6935.81, 6184.16, 6947.47, 6224.07, 6957.37, 6264.38, 6965.49, 6305, 6971.83, 6345.87, 6976.37, 6386.89, 6979.09, 6420.42, 6979.83, 6428, 6980, 6448, 6980, 6478, 6980 }, y = { 0, 0, 0, 0.04, 0.44, 0.944, 1.448, 1.952, 2.455, 2.959, 3.463, 3.967, 4.471, 4.974, 5, 5.013, 5.435, 5.861, 6.287, 6.713, 7.139, 7.565, 7.987, 8, 8, 8, 7.98, 7.492, 7, 6.508, 6.02, 6, 5.981, 5.654, 5.327, 5, 4.673, 4.346, 4.019, 4, 4.025, 4.5, 4.975, 5, 5, 5.055, 5.633, 6.211, 6.789, 7.367, 7.945, 8, 8, 8, 8, 8, 8, 8, 7.992, 7.917, 7.344, 6.656, 6.083, 6.008, 6, 5.975, 5.545, 5.115, 4.684, 4.254, 3.824, 3.393, 2.963, 2.532, 2.102, 1.672, 1.241, 0.811, 0.38, 0.029, 0, 0, 0 } },
		{ n = "CZBeach", w = 36, l = 2, sp = 45, tr = true, lab = "Beach Drive", t0 = 18, t1 = 18, s0 = true, s1 = true, j = { 30, 18, 21, 18, 24, 26, 36, 18 }, ls = 300, nd = { "MXC_5506_5120", "MXC_FBD_01", "MXC_FBD_02", "MXC_FBD_03", "MXC_FBD_04", "MXC_FBD_05", "MXC_FBD_06", "MXC_FBD_07", "MXC_FBD_08", "MXC_FBD_09", "MXC_FBD_10", "MXC_FBD_11", "MXC_FBD_12", "MXC_FBD_13", "MXC_FBD_14", "MXC_FBD_15", "MXC_FBD_16", "MXC_FBD_17", "MXC_FBD_18", "MXC_FBD_19", "MXC_5020_5585", "MXC_FBD_21", "MXC_FBD_22", "MXC_5020_6050", "MXC_FBD_24", "MXC_FBD_25", "MXC_FBD_26", "MXC_FBD_27", "MXC_FBD_28", "MXC_FJ19", "MXC_FBD_30", "MXC_FBD_31", "MXC_FBD_32", "MXC_FBD_33", "MXC_FBD_34", "MXC_5020_6515", "MXC_FBD_36", "MXC_FBD_37", "MXC_FBD_38", "MXC_FBD_39", "MXC_FBD_40", "MXC_FBD_41", "MXC_FBD_42", "MXC_FBD_43", "MXC_FBD_44", "MXC_FBD_45", "MXC_FBD_46", "MXC_FBD_47", "MXC_FBD_48", "MXC_FBD_49", "MXC_FBD_50", "MXC_FBD_51", "MXC_FBD_52", "MXC_FBD_53", "MXC_FBD_54", "MXC_5506_6980" }, p = { 5506, 5120, 5454, 5120, 5403, 5120, 5300, 5120, 5270.73, 5121.53, 5241.78, 5126.12, 5213.48, 5133.7, 5186.11, 5144.21, 5160, 5157.51, 5135.42, 5173.48, 5112.64, 5191.92, 5091.92, 5212.64, 5073.48, 5235.42, 5057.51, 5260, 5044.21, 5286.11, 5033.7, 5313.48, 5026.12, 5341.78, 5021.53, 5370.73, 5020, 5400, 5020, 5492.5, 5020, 5585, 5020, 5740, 5020, 5895, 5020, 6050, 5017.99, 6088.75, 5012.5, 6127.5, 5005, 6166.25, 4997.5, 6205, 4992.01, 6243.75, 4990, 6282.5, 4992.01, 6321.25, 4997.5, 6360, 5005, 6398.75, 5012.5, 6437.5, 5017.99, 6476.25, 5020, 6515, 5020, 6607.5, 5020, 6700, 5021.53, 6729.27, 5026.12, 6758.22, 5033.7, 6786.52, 5044.21, 6813.89, 5057.51, 6840, 5073.48, 6864.58, 5091.92, 6887.36, 5112.64, 6908.08, 5135.42, 6926.52, 5160, 6942.49, 5186.11, 6955.79, 5213.48, 6966.3, 5241.78, 6973.88, 5270.73, 6978.47, 5300, 6980, 5403, 6980, 5454, 6980, 5506, 6980 }, y = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 } },
		{ n = "CZAxisa1", w = 36, l = 2, sp = 45, tr = true, lab = "Lagoon Way", t0 = 24, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_5992_6050", "MXC_FAX_01", "MXC_FAX_02", "MXC_FAX_03", "MXC_FAX_04", "MXC_FAX_05", "MXC_FAX_06", "MXC_FAX_07", "MXC_FAX_08", "MXC_FAX_09", "MXC_FAX_10", "MXC_FAX_11", "MXC_FM01" }, p = { 5963, 6050, 5917, 6050, 5907.33, 6050, 5897.66, 6050, 5888, 6050, 5878.33, 6050, 5845.5, 6050, 5806.67, 6050, 5797, 6050, 5787.34, 6050, 5777.67, 6050, 5768, 6050, 5728, 6050 }, y = { 12, 12, 11.912, 11.649, 11.211, 10.598, 8.218, 5.402, 4.789, 4.351, 4.088, 4, 4 } },
		{ n = "CZAxisa2", w = 36, l = 2, sp = 45, tr = true, lab = "Lagoon Way", t0 = 16.75, low = true, j = { 1, 0 }, ls = 300, nd = { "MXC_5506_6050", "MXC_FAX_13", "MXC_FM01" }, p = { 5498, 6050, 5613, 6050, 5728, 6050 }, y = { 4, 4, 4 } },
		{ n = "CZAxisb", w = 36, l = 2, sp = 45, tr = true, lab = "Lagoon Way", t0 = 16.25, t1 = 18, low = true, s1 = true, j = { 1, 0.25 }, lg = { 133.7, 334.84 }, ls = 300, nd = { "MXC_5506_6050", "MXC_FAX_15", "MXC_FAX_16", "MXC_FAX_17", "MXC_FAX_18", "MXC_FAX_19", "MXC_FAX_20", "MXC_FAX_21", "MXC_FAX_22", "MXC_FAX_23", "MXC_FAX_24", "MXC_FAX_25", "MXC_FAX_26", "MXC_FAX_27", "MXC_FAX_28", "MXC_FAX_29", "MXC_FAX_30", "MXC_FAX_31", "MXC_FAX_32", "MXC_FAX_33", "MXC_5020_6050" }, p = { 5498, 6050, 5462, 6050, 5453.17, 6050, 5444.34, 6050, 5378.5, 6050, 5323, 6050, 5265.66, 6050, 5259, 6050, 5248, 6050, 5237.58, 6050, 5227.15, 6050, 5216.73, 6050, 5206.3, 6050, 5173, 6050, 5139.5, 6050, 5113.7, 6050, 5103.27, 6050, 5092.85, 6050, 5082.42, 6050, 5072, 6050, 5020, 6050 }, y = { 4, 4, 4.073, 4.292, 6.472, 8.309, 10.208, 10.387, 10.5, 10.398, 10.093, 9.583, 8.87, 6.266, 3.647, 1.63, 0.917, 0.407, 0.102, 0, 0 } },
		{ n = "CZIbis1", w = 36, l = 2, sp = 45, lab = "Ibis Way", t0 = 24, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ01", "MXC_FIbis_01", "MXC_FIbis_02", "MXC_FIbis_03", "MXC_FIbis_04", "MXC_FIbis_05", "MXC_FM02" }, p = { 6209.7, 5639.43, 6188.1, 5598.81, 6183.57, 5590.3, 6179.04, 5581.78, 6174.52, 5573.27, 6169.99, 5564.75, 6154.53, 5535.68 }, y = { 4, 4, 4.087, 4.349, 4.785, 5.395, 7.777 } },
		{ n = "CZIbis2", w = 36, l = 2, sp = 45, lab = "Ibis Way", t0 = 16.75, low = true, j = { 1, 0, 11, 12.48 }, ls = 300, nd = { "MXC_FJ10", "MXC_FIbis_21", "MXC_FIbis_20", "MXC_FIbis_19", "MXC_FIbis_18", "MXC_FIbis_17", "MXC_FIbis_16", "MXC_FIbis_15", "MXC_FIbis_14", "MXC_FIbis_13", "MXC_FJ06", "MXC_FIbis_11", "MXC_FIbis_10", "MXC_FIbis_09", "MXC_FIbis_08", "MXC_FIbis_07", "MXC_FM02" }, p = { 5991.39, 5228.86, 6008.29, 5260.64, 6013.17, 5269.82, 6018.05, 5279, 6022.93, 5288.18, 6045.38, 5330.4, 6072.52, 5381.44, 6077.4, 5390.62, 6082.28, 5399.8, 6087.16, 5408.98, 6099.37, 5431.94, 6111.58, 5454.89, 6116.1, 5463.41, 6120.63, 5471.92, 6125.16, 5480.44, 6129.69, 5488.96, 6154.53, 5535.68 }, y = { 5, 5, 5.101, 5.405, 5.912, 8.708, 12.088, 12.595, 12.899, 13, 13, 13, 12.913, 12.651, 12.215, 11.605, 7.777 } },
		{ n = "CZPelican1", w = 36, l = 2, sp = 45, lab = "Pelican Way", t0 = 24.25, low = true, j = { 1, 0.25 }, ls = 300, nd = { "MXC_FJ02", "MXC_FPelican_01", "MXC_FPelican_02", "MXC_FPelican_03", "MXC_FPelican_04", "MXC_FM03" }, p = { 6047.09, 5783.29, 6009.41, 5756.9, 6000.47, 5750.64, 5991.52, 5744.38, 5982.58, 5738.11, 5950.84, 5715.89 }, y = { 9, 9, 9.112, 9.447, 10.006, 12.386 } },
		{ n = "CZPelican2", w = 36, l = 2, sp = 45, lab = "Pelican Way", t0 = 16.75, low = true, j = { 1, 0, 13, 12.03 }, ls = 300, nd = { "MXC_FJ12", "MXC_FPelican_21", "MXC_FPelican_20", "MXC_FPelican_19", "MXC_FPelican_18", "MXC_FPelican_17", "MXC_FPelican_16", "MXC_FPelican_15", "MXC_FPelican_14", "MXC_FPelican_13", "MXC_FPelican_12", "MXC_FPelican_11", "MXC_FJ07", "MXC_FPelican_09", "MXC_FPelican_08", "MXC_FPelican_07", "MXC_FPelican_06", "MXC_FM03" }, p = { 5666.19, 5516.57, 5695.68, 5537.22, 5703.15, 5542.46, 5710.63, 5547.69, 5718.1, 5552.93, 5725.58, 5558.16, 5760.39, 5582.54, 5803.39, 5612.65, 5810.87, 5617.88, 5818.34, 5623.11, 5825.82, 5628.35, 5833.3, 5633.58, 5854.59, 5648.5, 5875.89, 5663.41, 5884.84, 5669.67, 5893.78, 5675.94, 5902.73, 5682.2, 5950.84, 5715.89 }, y = { 8, 8, 8.078, 8.312, 8.703, 9.249, 12.158, 15.751, 16.297, 16.688, 16.922, 17, 17, 17, 16.888, 16.553, 15.994, 12.386 } },
		{ n = "CZHeron1", w = 36, l = 2, sp = 45, lab = "Heron Way", t0 = 24, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ04", "MXC_FHeron_01", "MXC_FHeron_02", "MXC_FHeron_03", "MXC_FHeron_04", "MXC_FM04" }, p = { 6021.3, 6275.44, 5981.07, 6297.74, 5973.03, 6302.19, 5965, 6306.65, 5956.96, 6311.1, 5918.53, 6332.4 }, y = { 10, 10, 10.079, 10.317, 10.712, 12.983 } },
		{ n = "CZHeron2", w = 36, l = 2, sp = 45, lab = "Heron Way", t0 = 16.75, low = true, j = { 1, 0, 13, 12.05 }, ls = 300, nd = { "MXC_FJ16", "MXC_FHeron_21", "MXC_FHeron_20", "MXC_FHeron_19", "MXC_FHeron_18", "MXC_FHeron_17", "MXC_FHeron_16", "MXC_FHeron_15", "MXC_FHeron_14", "MXC_FHeron_13", "MXC_FHeron_12", "MXC_FHeron_11", "MXC_FJ08", "MXC_FHeron_09", "MXC_FHeron_08", "MXC_FHeron_07", "MXC_FHeron_06", "MXC_FM04" }, p = { 5614.6, 6500.87, 5646.09, 6483.42, 5654.07, 6479, 5662.05, 6474.57, 5670.03, 6470.15, 5678.02, 6465.72, 5715.18, 6445.12, 5761.1, 6419.67, 5769.08, 6415.24, 5777.06, 6410.82, 5785.04, 6406.4, 5793.03, 6401.97, 5815.77, 6389.37, 5838.51, 6376.76, 5846.54, 6372.31, 5854.58, 6367.85, 5862.62, 6363.4, 5918.53, 6332.4 }, y = { 8, 8, 8.078, 8.312, 8.703, 9.249, 12.158, 15.751, 16.297, 16.688, 16.922, 17, 17, 17, 16.921, 16.683, 16.288, 12.983 } },
		{ n = "CZEgret1", w = 36, l = 2, sp = 45, lab = "Egret Way", t0 = 24.25, low = true, j = { 1, 0.25 }, ls = 300, nd = { "MXC_FJ05", "MXC_FEgret_01", "MXC_FEgret_02", "MXC_FEgret_03", "MXC_FEgret_04", "MXC_FM05" }, p = { 6141.72, 6416.43, 6113.4, 6452.67, 6106.67, 6461.28, 6099.95, 6469.88, 6093.23, 6478.49, 6069.38, 6509.02 }, y = { 6, 6, 6.112, 6.447, 7.006, 9.386 } },
		{ n = "CZEgret2", w = 36, l = 2, sp = 45, lab = "Egret Way", t0 = 16.75, low = true, j = { 1, 0, 11, 12.46 }, ls = 300, nd = { "MXC_FJ18", "MXC_FEgret_19", "MXC_FEgret_18", "MXC_FEgret_17", "MXC_FEgret_16", "MXC_FEgret_15", "MXC_FEgret_14", "MXC_FEgret_13", "MXC_FEgret_12", "MXC_FEgret_11", "MXC_FJ09", "MXC_FEgret_09", "MXC_FEgret_08", "MXC_FEgret_07", "MXC_FEgret_06", "MXC_FM05" }, p = { 5855.43, 6782.85, 5877.6, 6754.48, 5884, 6746.29, 5890.4, 6738.1, 5896.8, 6729.91, 5926.24, 6692.23, 5961.83, 6646.67, 5968.23, 6638.48, 5974.63, 6630.29, 5981.03, 6622.1, 5997.04, 6601.61, 6013.04, 6581.12, 6019.77, 6572.51, 6026.49, 6563.91, 6033.21, 6555.3, 6069.38, 6509.02 }, y = { 6, 6, 6.101, 6.405, 6.912, 9.708, 13.088, 13.595, 13.899, 14, 14, 14, 13.888, 13.553, 12.994, 9.386 } },
		{ n = "CZLanea1", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ06", "MXC_FLN_01", "MXC_FLN_02", "MXC_FLN_03", "MXC_FLN_04", "MXC_FLN_05", "MXC_FM06" }, p = { 6099.37, 5431.94, 6067.47, 5449.98, 6060.8, 5454.23, 6036.56, 5469.67, 6006.73, 5490.96, 5978.05, 5513.77, 5964.32, 5525.91 }, y = { 13, 13, 13.069, 13.53, 14.118, 14.706, 15 } },
		{ n = "CZLanea2", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ07", "MXC_FLN_11", "MXC_FLN_10", "MXC_FLN_09", "MXC_FLN_08", "MXC_FLN_07", "MXC_FM06" }, p = { 5854.59, 5648.5, 5876.39, 5619.04, 5881.42, 5612.93, 5899.7, 5590.76, 5924.46, 5563.74, 5950.6, 5538.05, 5964.32, 5525.91 }, y = { 17, 17, 16.931, 16.47, 15.882, 15.294, 15 } },
		{ n = "CZLaneb1", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ07", "MXC_FLN_13", "MXC_FLN_14", "MXC_FLN_15", "MXC_FLN_16", "MXC_FM07" }, p = { 5854.59, 5648.5, 5833.19, 5680.94, 5828.12, 5689.64, 5813.62, 5714.53, 5795.95, 5749.14, 5780.23, 5784.69 }, y = { 17, 17.008, 17.157, 17.856, 18.799, 19.742 } },
		{ n = "CZLaneb2", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, lg = { 263.86, 413.34 }, ls = 300, nd = { "MXC_FJ08", "MXC_FLN_40", "MXC_FLN_39", "MXC_FLN_38", "MXC_FLN_37", "MXC_FLN_36", "MXC_FLN_35", "MXC_FLN_34", "MXC_FLN_33", "MXC_FLN_32", "MXC_FLN_31", "MXC_FLN_30", "MXC_FLN_29", "MXC_FLN_28", "MXC_FLN_27", "MXC_FLN_26", "MXC_FLN_25", "MXC_FLN_24", "MXC_FLN_23", "MXC_FLN_22", "MXC_FLN_21", "MXC_FLN_20", "MXC_FLN_19", "MXC_FLN_18", "MXC_FM07" }, p = { 5815.77, 6389.37, 5797.66, 6354.42, 5794.89, 6348.24, 5792.12, 6342.07, 5781.54, 6318.51, 5767.47, 6281.74, 5755.49, 6244.25, 5745.64, 6206.14, 5737.94, 6167.54, 5732.42, 6128.57, 5731.33, 6115.66, 5730.62, 6107.24, 5729.91, 6098.82, 5729.11, 6089.35, 5728, 6050, 5729.08, 6011.15, 5729.91, 6001.18, 5730.45, 5994.73, 5730.99, 5988.29, 5732.31, 5972.41, 5737.69, 5933.92, 5745.2, 5895.78, 5754.81, 5858.12, 5766.5, 5821.05, 5780.23, 5784.69 }, y = { 17, 17.011, 17.096, 17.268, 18.086, 19.333, 20.58, 21.827, 23.075, 24.322, 24.732, 24.933, 25, 25, 25, 25, 25, 24.961, 24.843, 24.457, 23.514, 22.571, 21.628, 20.685, 19.742 } },
		{ n = "CZLanec1", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ08", "MXC_FLN_42", "MXC_FLN_43", "MXC_FLN_44", "MXC_FLN_45", "MXC_FM08" }, p = { 5815.77, 6389.37, 5833.56, 6419.65, 5838.41, 6427.03, 5852.85, 6449, 5873.58, 6477.34, 5895.72, 6504.61 }, y = { 17, 17, 16.941, 16.548, 16.024, 15.5 } },
		{ n = "CZLanec2", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.5, low = true, j = { 1, 0.25 }, ls = 300, nd = { "MXC_FJ09", "MXC_FLN_50", "MXC_FLN_49", "MXC_FLN_48", "MXC_FLN_47", "MXC_FM08" }, p = { 5997.04, 6601.61, 5969.91, 6579.3, 5963.38, 6573.35, 5943.94, 6555.65, 5919.19, 6530.74, 5895.72, 6504.61 }, y = { 14, 14, 14.059, 14.452, 14.976, 15.5 } },
		{ n = "CZMarlin", w = 36, l = 2, sp = 45, lab = "Marlin Way", t0 = 16.25, t1 = 18, low = true, s1 = true, j = { 1, 0.25 }, lg = { 133.57, 334.76 }, ls = 300, nd = { "MXC_FJ13", "MXC_FMarlin_01", "MXC_FMarlin_02", "MXC_FMarlin_03", "MXC_FMarlin_04", "MXC_FMarlin_05", "MXC_FMarlin_06", "MXC_FMarlin_07", "MXC_FMarlin_08", "MXC_FMarlin_09", "MXC_FMarlin_10", "MXC_FMarlin_11", "MXC_FMarlin_12", "MXC_FMarlin_13", "MXC_FMarlin_14", "MXC_FMarlin_15", "MXC_FMarlin_16", "MXC_FMarlin_17", "MXC_FMarlin_18", "MXC_FMarlin_19", "MXC_FMarlin_20", "MXC_FMarlin_21", "MXC_FMarlin_22", "MXC_FMarlin_23", "MXC_FMarlin_24", "MXC_FMarlin_25", "MXC_FMarlin_26", "MXC_5020_5585" }, p = { 5554.05, 5732.01, 5520.22, 5719.71, 5510.48, 5716.16, 5435.93, 5689.04, 5399.34, 5675.72, 5389.6, 5672.18, 5379.58, 5668.53, 5369.55, 5664.88, 5359.53, 5661.24, 5349.5, 5657.59, 5323.82, 5648.24, 5317.81, 5646.06, 5298.13, 5638.9, 5288.11, 5635.25, 5278.09, 5631.6, 5268.06, 5627.96, 5258.04, 5624.31, 5248.64, 5620.89, 5199.69, 5603.08, 5183.13, 5597.6, 5166.28, 5593.08, 5149.2, 5589.55, 5131.94, 5587.03, 5114.56, 5585.51, 5097.12, 5585, 5082.28, 5585, 5072, 5585, 5020, 5585 }, y = { 6, 6, 5.899, 4.358, 3.601, 3.5, 3.607, 3.927, 4.46, 5.207, 7.393, 6.882, 5.207, 4.46, 3.927, 3.607, 3.5, 3.406, 2.402, 2.066, 1.73, 1.394, 1.058, 0.721, 0.385, 0.099, 0, 0 } },
		{ n = "CZTarpon1", w = 36, l = 2, sp = 45, lab = "Tarpon Way", t0 = 16.25, low = true, j = { 1, 0.25 }, lg = { 133.27, 335.32 }, ls = 300, nd = { "MXC_FJ15", "MXC_FTarpon_01", "MXC_FTarpon_02", "MXC_FTarpon_03", "MXC_FTarpon_04", "MXC_FTarpon_05", "MXC_FTarpon_06", "MXC_FTarpon_07", "MXC_FTarpon_08", "MXC_FTarpon_09", "MXC_FTarpon_10", "MXC_FTarpon_11", "MXC_FTarpon_12", "MXC_FTarpon_13", "MXC_FTarpon_14", "MXC_FTarpon_15", "MXC_FTarpon_16", "MXC_FTarpon_17", "MXC_FTarpon_18", "MXC_FTarpon_19", "MXC_FTarpon_20", "MXC_FTarpon_21", "MXC_FTarpon_22", "MXC_FTarpon_23", "MXC_FTarpon_24", "MXC_FTarpon_25", "MXC_FTarpon_26", "MXC_FM09" }, p = { 5512.57, 6213.97, 5477.13, 6220.32, 5467.89, 6221.98, 5458.65, 6223.63, 5393.79, 6235.25, 5384.28, 6236.95, 5374.76, 6238.66, 5366.51, 6240.14, 5358.27, 6241.61, 5350.02, 6243.09, 5340.31, 6244.83, 5291.23, 6253.62, 5283.12, 6255.07, 5275.02, 6256.52, 5266.49, 6258.05, 5258.24, 6259.53, 5249.99, 6261.01, 5241.74, 6262.48, 5192.66, 6271.28, 5182.95, 6273.01, 5174.05, 6274.61, 5165.14, 6276.2, 5156.24, 6277.8, 5149.7, 6278.77, 5138.71, 6280.41, 5121.06, 6281.98, 5103.34, 6282.5, 5085.76, 6282.5 }, y = { 5, 5, 4.917, 4.67, 2.35, 2.088, 2, 2.066, 2.263, 2.592, 3.057, 5.408, 5.732, 5.93, 6, 5.934, 5.737, 5.408, 3.057, 2.592, 2.243, 2.047, 1.996, 1.931, 1.751, 1.465, 1.179, 0.895 } },
		{ n = "CZTarpon2", w = 36, l = 2, sp = 45, lab = "Tarpon Way", t0 = 16.75, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ19", "MXC_FTarpon_29", "MXC_FTarpon_28", "MXC_FM09" }, p = { 4990, 6282.5, 5026, 6282.5, 5034.61, 6282.5, 5085.76, 6282.5 }, y = { 0, 0, 0.069, 0.895 } },
		{ n = "CZSandpiper", w = 36, l = 2, sp = 45, lab = "Sandpiper Way", t0 = 16.25, t1 = -18, low = true, j = { 1, 0.25, 16, 18 }, ls = 300, nd = { "MXC_FJ11", "MXC_FSandpiper_01", "MXC_FSandpiper_02", "MXC_FSandpiper_03", "MXC_FSandpiper_04", "MXC_FSandpiper_05", "MXC_FSandpiper_06", "MXC_FSandpiper_07", "MXC_FSandpiper_08", "MXC_FSandpiper_09", "MXC_FSandpiper_10", "MXC_FSandpiper_11", "MXC_FSandpiper_12", "MXC_FSandpiper_13", "MXC_FSandpiper_14", "MXC_5506_5120" }, p = { 5715.58, 5452.21, 5688, 5429.07, 5682.92, 5424.8, 5677.83, 5420.53, 5632.22, 5382.26, 5548.87, 5312.32, 5536.36, 5300.17, 5525.74, 5286.33, 5517.24, 5271.11, 5511.04, 5254.81, 5507.27, 5237.79, 5506, 5220.39, 5506, 5185.28, 5506, 5178.64, 5506, 5172, 5506, 5120 }, y = { 8, 8, 7.959, 7.835, 6.353, 3.644, 3.21, 2.776, 2.342, 1.908, 1.474, 1.039, 0.165, 0.041, 0, 0 } },
		{ n = "CZPlover", w = 36, l = 2, sp = 45, lab = "Plover Way", t0 = 16.25, t1 = -18, low = true, j = { 1, 0.25, 16, 18 }, ls = 300, nd = { "MXC_FJ17", "MXC_FPlover_01", "MXC_FPlover_02", "MXC_FPlover_03", "MXC_FPlover_04", "MXC_FPlover_05", "MXC_FPlover_06", "MXC_FPlover_07", "MXC_FPlover_08", "MXC_FPlover_09", "MXC_FPlover_10", "MXC_FPlover_11", "MXC_FPlover_12", "MXC_FPlover_13", "MXC_FPlover_14", "MXC_5506_6980" }, p = { 5715.58, 6647.79, 5688, 6670.93, 5682.92, 6675.2, 5677.83, 6679.47, 5632.22, 6717.74, 5548.87, 6787.68, 5536.36, 6799.83, 5525.74, 6813.67, 5517.24, 6828.89, 5511.04, 6845.19, 5507.27, 6862.21, 5506, 6879.61, 5506, 6914.72, 5506, 6921.36, 5506, 6928, 5506, 6980 }, y = { 8, 8, 7.959, 7.835, 6.353, 3.644, 3.21, 2.776, 2.342, 1.908, 1.474, 1.039, 0.165, 0.041, 0, 0 } },
	}
	Z3.chains, Z3.names = {}, {}
	for _, c in CH do
		local pts = {}
		for i = 1, #c.p, 2 do table.insert(pts, V3(c.p[i], c.y[(i + 1) // 2], c.p[i + 1])) end
		assert(#pts == #c.nd and #c.y == #c.nd, "Z3b: " .. c.n .. ": points, heights and nodes differ")
		local js = {}
		for i = 1, #c.j, 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end
		local gaps = nil
		if c.lg then
			gaps = {}
			for i = 1, #c.lg, 2 do table.insert(gaps, { c.lg[i], c.lg[i + 1] }) end
		end
		local ch = { name = c.n, kind = "road", width = c.w, lanes = c.l, speed = c.sp, root = ROOT, district = "CityC",
			traffic = if c.tr then Z3.Traffic else false, lampStep = c.ls, lampGaps = gaps, pts = pts, nodes = c.nd,
			trim0 = c.t0, trim1 = c.t1, lowStart = c.low, stop0 = c.s0, stop1 = c.s1, junctions = js, widths = c.wd }
		table.insert(W.Chains, ch)
		table.insert(Z3.chains, c.n)
		table.insert(Z3.names, { c.n, c.lab })
	end
	-- the district's junctions: name, x, z, kind (cross | tee), the street that runs through, lit, height (each a level
	-- plateau: the crossing street's width and sidewalks and 6 more each way)
	Z3.junctions = {
		{ "MXC_FJ01", 6209.7, 5639.43, "tee", "Spine", false, 4 },
		{ "MXC_FJ02", 6047.09, 5783.29, "tee", "Spine", false, 9 },
		{ "MXC_5992_6050", 5963, 6050, "tee", "Spine", true, 12 },
		{ "MXC_FJ04", 6021.3, 6275.44, "tee", "Spine", false, 10 },
		{ "MXC_FJ05", 6141.72, 6416.43, "tee", "Spine", false, 6 },
		{ "MXC_FJ06", 6099.37, 5431.94, "tee", "Ibis", false, 13 },
		{ "MXC_FJ07", 5854.59, 5648.5, "cross", "Pelican", false, 17 },
		{ "MXC_FJ08", 5815.77, 6389.37, "cross", "Heron", false, 17 },
		{ "MXC_FJ09", 5997.04, 6601.61, "tee", "Egret", false, 14 },
		{ "MXC_FJ10", 5991.39, 5228.86, "tee", "Outer", false, 5 },
		{ "MXC_FJ11", 5715.58, 5452.21, "tee", "Outer", false, 8 },
		{ "MXC_FJ12", 5666.19, 5516.57, "tee", "Outer", false, 8 },
		{ "MXC_FJ13", 5554.05, 5732.01, "tee", "Outer", false, 6 },
		{ "MXC_5506_6050", 5498, 6050, "cross", "Outer", true, 4 },
		{ "MXC_FJ15", 5512.57, 6213.97, "tee", "Outer", false, 5 },
		{ "MXC_FJ16", 5614.6, 6500.87, "tee", "Outer", false, 8 },
		{ "MXC_FJ17", 5715.58, 6647.79, "tee", "Outer", false, 8 },
		{ "MXC_FJ18", 5855.43, 6782.85, "tee", "Outer", false, 6 },
		{ "MXC_FJ19", 4990, 6282.5, "tee", "Beach", false, 0 },
	}
	-- THE UNDERPASS (no junction): Pearl Lane over Lagoon Way at 25 over 4 (19 clear under its deck); Z3.cut: the cutting's
	-- walls (the axis's sidewalks' inner edges, edge off its middle line, wall thick), between radii r0 .. r1 from F
	Z3.cut = { r0 = 480, r1 = 935, edge = 30, wall = 6.5, rl = 700, laneY = 25, axisY = 4 }
	-- 4. THE LAGOON: a crescent round F at radius r, +-span degrees (0 = due west), its ends round; from its middle line out
	-- to `water` the water's surface (y -3, the sea's), the floor at `bed` within `floor`, sand banks up to the plain (-0.2)
	-- at `half` (the bank's top: the lots and walks end there)
	Z3.lagoon = { r = 1180, half = 75, water = 55, floor = 40, span = 31, bed = -6 }
	function Z3.lagoonDist(x: number, z: number): number
		local dx, dz = Z3.F.X - x, Z3.F.Z - z
		local r = math.sqrt(dx * dx + dz * dz)
		local t = math.deg(math.atan2(dz, dx))
		local G = Z3.lagoon
		if math.abs(t) <= G.span then return math.abs(r - G.r) end
		local a = math.rad(if t > 0 then G.span else -G.span)
		local ex, ez = Z3.F.X - G.r * math.cos(a), Z3.F.Z - G.r * math.sin(a)
		return math.sqrt((x - ex) ^ 2 + (z - ez) ^ 2)
	end
	-- the lagoon's ground at distance d from its middle line (nil: not the lagoon's)
	function Z3.lagoonGround(d: number): number?
		local G = Z3.lagoon
		if d >= G.half then return nil end
		if d >= G.water then return W.SURF + (W.SEA - W.SURF) * (G.half - d) / (G.half - G.water) end
		if d >= G.floor then return W.SEA + (G.bed - W.SEA) * (G.water - d) / (G.water - G.floor) end
		return G.bed
	end
	-- 5. THE GROUND (W.height asks this first): the district's own, on its voxel columns (4 studs: x = x0 + 4 i + 2, z = z0
	-- + 4 k + 2), from tools/z3b_ground.py: under every new deck its bed (the node height - 1.4), under every sidewalk 1.0 under
	-- its top, under every building its pad (its door's street level - 0.2), the plaza at 12, the lagoon's basin; the lawns,
	-- courts, banks and verges relaxed between (Laplace's equation: no step); the cutting's floor does not pull the land
	-- beside it (its walls stand there). Packed: per column of x its first z column (k0) and count (n); the heights in
	-- tenths: a mark of 82 and two digits = the value + 1000, a mark of 81 and a digit = that many + 2 of no change, any other
	-- = the change + 40 (digits: the 92 printable characters from '!' but the quote and the backslash); the materials as
	-- runs (a letter: P Pavement, G Grass, S Sand, D Ground, C Cobblestone (the courts), A Asphalt (the car parks), R Rock (a
	-- bank steeper than 0.8 : 1); a digit: the run - 1). The courts and car parks are this ground, paved: no part.
	Z3.grid = { x0 = 4752, z0 = 4852, nx = 434, nz = 599 }
	Z3.grid.k0 = { 0, 0, 129, 118, 113, 108, 103, 99, 96, 94, 91, 88, 85, 83, 81, 79, 77, 75, 73, 71, 69, 67, 66, 64, 63, 61, 60, 58, 57, 55, 54, 53, 52, 51, 50, 48, 47, 46, 45, 44, 43, 42, 41, 40, 39, 38, 37, 36, 35, 35, 34, 33, 32, 31, 30, 29, 29, 28, 27, 27, 26, 25, 25, 24, 23, 23, 22, 21, 21, 20, 20, 19, 19, 18, 18, 17, 17, 16, 16, 15, 15, 14, 14, 13, 13, 12, 12, 12, 11, 11, 11, 10, 10, 10, 9, 9, 8, 8, 8, 7, 7, 7, 7, 6, 6, 6, 6, 6, 5, 5, 5, 5, 5, 4, 4, 4, 4, 4, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 0, 0, 0 }
	Z3.grid.n = { 0, 0, 341, 363, 373, 383, 393, 401, 407, 411, 417, 423, 429, 433, 437, 441, 445, 449, 453, 457, 461, 465, 467, 471, 473, 477, 479, 483, 485, 489, 491, 493, 495, 497, 499, 503, 505, 507, 509, 511, 513, 515, 517, 519, 521, 523, 525, 527, 529, 529, 531, 533, 535, 537, 539, 541, 541, 543, 545, 545, 547, 549, 549, 551, 553, 553, 555, 557, 557, 559, 559, 561, 561, 563, 563, 565, 565, 567, 567, 569, 569, 571, 571, 573, 573, 575, 575, 575, 577, 577, 577, 579, 579, 579, 581, 581, 583, 583, 583, 585, 585, 585, 585, 587, 587, 587, 587, 587, 589, 589, 589, 589, 589, 591, 591, 591, 591, 591, 593, 593, 593, 593, 593, 593, 593, 593, 593, 593, 593, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 595, 0, 0, 0 }
	Z3.grid.h = "u,qtR>t%Vt~t.>t*Vt~t.>t%VtRu,qtJIt*Kt'>t%Vt'It,KteIt(Kt(>t*Vt(It(KtfIt*Kt(>t%Vt'It*KtJu,qtGIt4Kt%>t%Vt%It6KtSIt3Kt&>t*Vt&It2KtUIt4Kt&>t%Vt%It4KtGu,qtGIt2It$Kt#Kt#>t%Vt#It!It'Kt4KtEIt<Kt$>t*Vt$It:KtIIt3It$Kt#Kt$>t%Vt$It#It#Kt2KtGu,qtHIt1It,KJKt!>t%Vt#IIt.Kt4Kt:It6It*KJKt#>t*Vt#IJIt*Kt3Kt?It3It,KJKt#>t%Vt#IIt,Kt1KtHu,qtIIt1It+It!Kt!Lt!>t%Vt!HIt'Kt*Kt8Kt,It9It0KKt!>t*Vt!IIt0Kt4Kt6It4It+It#KJLt#>t%Vt!IIt!IKt,Kt1KtIu,qtIIt1It*It&It#HDt(PKKt$Kt%Kt*KtYIt+It&KJLt!>t*Vt!HJIt&Kt+Kt6Kt+It7It)It&It$HDt(PLt!Kt'Kt*Kt1KtIu,qtIIt0It*It%It$IIIHGt(MLKKt!Kt#Kt%Kt*KtSIt+It&It%HDt,PLt%Kt&Kt*KtUIt*It%It#IJIIHGt(MMKJKt$Kt%Kt*Kt0KtIu,qtJIt0It*It$It$IJIJIIHHt(LLKKJKt!Kt#Kt%Kt*KtOIt*It&It$IJIIHGt,MLKKJKt$Kt%Kt*KtQIt*It$It$IJIJIIHHt(LLKKKt!Kt$Kt$Kt*Kt0KtJu,qtKIt1It)It%It#It!IJIIIIHt(LKKKKt!KJKt$Kt%Kt*KtJIt+It%It%IJIJIIHHt,LLKKJKJKt$Kt%Kt*KtMIt*It%It#It!IJIIIIHt(LKKKKJKt!Kt#Kt%Kt)Kt1KtKu,qtLIt1It)It%It$It!IJIIJHIIt(KKKKKKt!Kt!Kt$Kt$Kt+KtFIt,It%It$It!IJIIIIHt,LKKKKJKt!Kt$Kt%Kt*KtIIt*It%It$IJIt!IIJHIIt(KLKJKKJKt!Kt$Kt$Kt*Kt1KtLu,qtMIt1It)It%It#It!It!IJIIIIIt(KKKKJKKt!Kt!Kt$Kt%Kt+KtBIt,It%It$It!It!IIJHIIt,KKLJKKt!Kt!Kt$Kt$Kt+KtFIt*It%It#It!It!IJIIIIIt(KKKKKJKt!KJKt$Kt%Kt)Kt1KtMu,qtNIt0It*It$It$It!It!IJIJIIIIt(KKKJKKJKt!Kt!Kt$Kt%Kt,Kt?It,It%It$It!It!IIJIIIIt,KKKKJKKt!Kt!Kt$Kt%Kt*KtCIt+It$It$It!It!IJIJIIIIt(KKKKJKJKt!Kt!Kt$Kt$Kt*Kt0KtNu,qtOIt0It*It$It$It!It!IJIJIIJIIt(KKJKKJKJKt!Kt!Kt$Kt%Kt-Kt;It,It%It%It!It!IJIIJIIIt,KKKJKKJKt!Kt!Kt$Kt%Kt*KtAIt+It$It$It!It!IJIJIIJIIt(KKJKKJKJKt!Kt!Kt$Kt$Kt*Kt0KtOu,qtPIt0It*It$It$It!It#IJIJIIJIIt(KJKKJKJKJKt!Kt!Kt$Kt%Kt-Kt8It-It%It%It!It!IJIJIIJIIt,KKJKKJKJKt!Kt!Kt$Kt%Kt+Kt>It+It$It$It#It!IJIJIIJIIt(KKJKKJKJKt!Kt#Kt$Kt$Kt*Kt0KtPu,qtQIt0It*It$It%It!It!IJIJIJIIJIt(KJKKJKJKJKt#Kt!Kt$Kt&Kt-Kt5It-It%It%It!It!IJIJIJIJIIt,KKJKKt!KJKt!Kt!Kt$Kt%Kt+Kt<It+It%It$It!It!IJIJIJIIJIt(KJKKJKJKJKt!Kt!Kt%Kt$Kt*Kt0KtQu,qtRIt0It*It%It$It!It!IJIt!IIJIJIt(KJKJKKt!KJKt!Kt#Kt$Kt%Kt/Kt1It.It%It%It!It#IJIJIJIIJIt,KJKKJKJKJKt!Kt#Kt$Kt%Kt+Kt:It+It%It$It!It!IJIt!IIJIJIt(KJKJKKt!KJKt!Kt!Kt$Kt%Kt*Kt0KtRu,qtSIt1It)It%It$It!It#IJIJIJIJIJIt(KJKJKJKJKt!Kt!Kt!Kt%Kt%Kt/Kt.It/It&It$It#It!IJIt!IIJIJIt,KJKJKKt!KJKt!Kt!Kt$Kt%Kt,Kt8It+It%It$It!It#IJIJIJIJIJIt(KJKJKJKJKJKt#Kt!Kt$Kt%Kt)Kt1KtSu,qtTIt1It*It$It$It#It!It!IJIJIJIJIt(KJKJKJKt!KJKt#Kt!Kt%Kt%Kt0Kt*It0It&It$It#It!It!IJIJIJIJIt,KJKJKJKJKJKt#Kt!Kt$Kt%Kt,Kt6It,It$It%It!It!It!IJIJIJIJIt(KJKJKJKJKt!Kt!Kt#Kt$Kt$Kt*Kt1KtTu,qtVIt0It*It%It$It!It#IJIt!IJIJIIt*KKJKJKt!Kt!Kt!Kt#Kt$Kt&Kt2Kt$It3It%It%It!It#IJIt!IJIJIJIt,KJKJKJKJKt!Kt!Kt#Kt$Kt%Kt,Kt4It,It%It$It!It#IJIt!IJIJIIt*KKJKJKt!KJKt#Kt!Kt$Kt%Kt*Kt0KtVu,qtVIt1It*It$It$It#It!It!IJIJIt!IIt*KKt!KJKJKt!Kt#Kt!Kt%Kt%KtJIt&It$It#It!It!It!IJIJIIt.KKJKJKt!KJKt#Kt!Kt$Kt%Kt,Kt3It,It%It%It!It!It!It!IIt!IIt*KKt!KJKJKt!Kt!Kt#Kt$Kt$Kt*Kt1KtVu,qtXIt0It*It%It$It!It#IJIt!IJIt!IIt*KKt!KJKt!KJKt#Kt#Kt$Kt&KtIIt%It%It!It#It!IJIJIt!IIt.KKt!KJKJKt!Kt!Kt!Kt%Kt%Kt,Kt2It,It%It$It#It!It!IJIJIt!IIt*KKt!KJKJKt!Kt#Kt!Kt$Kt%Kt)Kt1KtXu,qtXIt1It*It$It%It!It#IJIt!IJIJIJIt*KJKJKJKt!Kt!Kt!Kt#Kt%Kt%KtHIt&It$It#It#IJIt!IJIt!IIt.KKt!KJKJKt!Kt!Kt#Kt$Kt%Kt,Kt1It-It%It$It!It#IJIt!IJIt!IIt*KJKJKJKt!KJKt#Kt!Kt%Kt$Kt*Kt1KtXu,qtZIt1It)It%It$It#It!It!It!IJIJIJIt*KJKJKJKt!Kt!Kt#Kt!Kt%Kt&KtGIt%It%It#It!It!It!IJIJIJIt.KKt!KJKt!KJKt#Kt!Kt$Kt%Kt-Kt0It,It%It%It!It#IJIt!IJIJIJIt*KJKJKJKt!Kt!Kt!Kt#Kt$Kt%Kt)Kt1KtZu,qt[It0It*It%It$It#It!It!It!IJIJIJIt*KJKJKt!KJKt!Kt#Kt#Kt$Kt&KtFIt&It%It!It#It!It!IJIJIJIt.KJKJKJKt!KJKt#Kt!Kt%Kt$Kt-Kt/It-It%It$It#It!It!It!IJIJIJIt*KJKJKJKt!Kt!Kt!Kt#Kt$Kt%Kt)Kt1Kt[u,qt]It1It*It%It$It!It#It!It!IJIJIJIt*KJKJKt!Kt!KJKt#Kt#Kt%Kt%KtFIt&It%It!It#It!It!IJIJIJIt.KJKJKJKt!Kt!Kt!Kt#Kt$Kt%Kt,Kt/It-It%It$It#It!It!It!IJIJIJIt*KJKJKJKt!Kt!Kt#Kt!Kt$Kt%Kt*Kt1Kt]u,qt^It1It*It$It%It!It#IJIt!It!IJIJIt*KJKJKt!Kt!KJKt#Kt#Kt%Kt&KtEIt&It$It#It#IJIt!It!IJIJIt.KJKJKJKt!Kt!Kt!Kt#Kt$Kt%Kt,Kt/It-It%It$It!It#It!It!IJIJIJIt*KJKJKt!Kt!KJKt#Kt!Kt%Kt$Kt*Kt1Kt^u,qt`It1It*It$It%It!It#IJIt!It!IJIJIt*KJKt!KJKt!Kt!Kt!Kt#Kt%Kt&KtEIt%It%It#It#IJIt!It!IJIJIt.KJKJKJKt!Kt!Kt!Kt#Kt$Kt%Kt,Kt/It-It%It$It!It#It!IJIt!IJIJIt*KJKJKt!Kt!KJKt#Kt!Kt%Kt$Kt*Kt1Kt`u,qtaIt1It)It%It$It#It#IJIt!It!IJIJIt*KJKt!KJKt!Kt!Kt!Kt#Kt%Kt&KtEIt%It%It#It#IJIt!It!IJIJIt.KJKJKJKt!Kt!Kt!Kt#Kt$Kt%Kt,Kt/It-It%It$It!It#It!IJIt!IJIJIt*KJKJKt!Kt!KJKt#Kt#Kt$Kt$Kt*Kt1Ktau,qtbIt1It)It%It$It#It#IJIt!It!IJIJIt*KJKt!KJKt!Kt!Kt!Kt#Kt%Kt&KtDIt&It%It#It#IJIt!It!IJIJIt.KJKJKJKt!Kt!Kt!Kt#Kt$Kt%Kt,Kt0It,It%It$It!It#It!IJIt!IJIJIt*KJKJKt!Kt!KJKt#Kt#Kt$Kt%Kt)Kt1Ktbu,qtcIt1It*It$It$It#It#IJIt!It!IJIJIt*KJKt!KJKt!Kt!Kt!Kt#Kt%Kt&KtEIt%It%It#It#IJIt!IJIt!IJIt.KJKJKJKt!Kt!Kt!Kt#Kt$Kt$Kt,Kt1It,It%It$It!It#It!IJIt!IJIJIt*KJKJKt!Kt!KJKt#Kt#Kt$Kt$Kt*Kt1Ktcu,qtdIt1It*It$It%It!It#IJIt!It!IJIJIt*KJKt!KJKt!Kt!Kt!Kt#Kt%Kt&KtEIt%It%It#It#IJIt!It!IJIJIt.KJKJKJKt!Kt!Kt!Kt#Kt$Kt$Kt,Kt2It+It%It$It#It!It!IJIt!IJIJIt*KJKJKt!Kt!KJKt#Kt!Kt%Kt$Kt*Kt1Ktdu,qteIt1It*It$It%It!It#IJIt!It!IJIJIt*KJKt!KJKt!Kt!Kt!Kt#Kt%Kt%KtFIt&It$It#It#IJIt!It!IJIJIt.KJKJKJKt!Kt!Kt!Kt!Kt$Kt%Kt+Kt3It,It$It$It#It!It!It!IJIJIJIt*KJKJKt!Kt!KJKt#Kt!Kt%Kt$Kt*Kt1Kteu,qtgIt1It*It%It$It!It#IJIt!It!IJIJIt*KJKJKt!Kt!KJKt#Kt#Kt$Kt&KtFIt&It$It#It#IJIt!It!IJIJIt.KJKJKJKt!Kt!Kt!Kt!Kt$Kt%Kt*Kt5It+It%It$It!It!It!It!IJIJIJIt*KJKJKt!KJKt!Kt#Kt!Kt$Kt%Kt*Kt1Ktgu,qtiIt1It)It%It$It!It#It!It!IJIJIJIt*KJKJKt!Kt!KJKt#Kt#Kt$Kt&KtFIt&It%It!It#It!IJIt!IJIJIt.KJKJKJKt!KJKt#Kt!Kt$Kt$Kt+Kt6It*It%It$It!It!It!It!IJIJIJIt*KJKJKJKt!Kt!Kt#Kt!Kt$Kt%Kt)Kt1Ktiu,qtjIt1It*It$It$It#It!It!It!IJIJIJIt*KJKJKJKt!Kt!Kt#Kt!Kt%Kt%KtHIt%It%It!It#It!It!IJIJIJIt.KJKJKJKt!KJKt!Kt#Kt#Kt%Kt*Kt8It*It$It$It!It#IJIt!IJIJIJIt*KJKJKJKt!Kt!Kt!Kt#Kt$Kt$Kt*Kt1Ktju,qtkIt1It*It$It%It!It!It!It!IJIJIJIt*KJKJKJKt!Kt!Kt!Kt#Kt$Kt&KtHIt&It$It#It!It!It!IJIJIJIt.KKt!KJKJKt!Kt!Kt!Kt$Kt$Kt*Kt:It)It%It#It#It!IJIt!IJIJIJIt*KJKJKJKt!Kt!Kt!Kt!Kt%Kt$Kt*Kt1Ktku,qtmIt1It)It%It$It!It#IJIt!IJIJIJIt*KJKJKJKt!KJKt#Kt#Kt$Kt%KtJIt%It%It!It#IJIt!IJIJIJIt.KKt!KJKJKt!Kt!Kt!Kt$Kt$Kt)Kt<It)It$It$It!It!It!IJIJIt!IIt*KJKJKJKt!KJKt#Kt!Kt$Kt%Kt)Kt1Ktmu,qtnIt1It*It$It$It#It!IJIt!IJIt!IIt*KJKJKJKt!KJKt#Kt!Kt$Kt&Kt0Kt(It0It&It$It!It#IJIt!IJIt!IIt.KKt!KKt!KJKt!Kt!Kt$Kt$Kt)Kt>It)It$It#It!It#IJIJIJIt!IIt*KKt!KJKt!KJKt!Kt#Kt$Kt$Kt*Kt1Ktnu,qtpIt1It)It%It$It!It!It!IJIJIt!IIt*KKt!KJKJKt!Kt!Kt#Kt$Kt%Kt/Kt,It/It%It%It!It!It!IJIJIt!IIt.KKJKJKt!KJKt!Kt!Kt#Kt$Kt)Kt@It(It$It$It!It!IJIt!IJIJIIt*KKt!KJKJKt!Kt!Kt!Kt$Kt%Kt)Kt1Ktpu,qtqIt2It)It$It$It#It!IJIt!IJIJIIt*KKt!KKt!KJKt#Kt!Kt$Kt%Kt.Kt0It.It%It$It!It#IJIt!IJIJIIt-KJKJKJKJKJKt!Kt!Kt$Kt#Kt)KtBIt(It$It#It!It!It!IJIJIJIIt*KKJKJKt!KJKt!Kt#Kt$Kt$Kt)Kt2Ktqu,qtsIt1It*It$It$It!It!IJIt!IJIJIIt*KKJKJKt!KJKt!Kt!Kt%Kt$Kt.Kt3It-It%It$It!It!IJIt!IJIJIIt-KJKJKJKJKJKt!Kt!Kt#Kt$Kt'KtEIt(It$It#It!It!IJIJIJIJIJIt)KKJKJKt!KJKt!Kt!Kt$Kt$Kt)Kt2Ktsu,qtuIt1It*It$It$It!It!IJIJIJIJIJIt(KJKJKJKJKJKt#Kt!Kt$Kt%Kt,Kt6It-It$It$It!It#IJIJIJIJIJIt,KJKJKKt!KJKJKt!Kt#Kt$Kt'KtGIt(It#It$IJIt!IJIJIJIJIJIt(KJKJKJKJKJKt!Kt!Kt$Kt$Kt*Kt1Ktuu,qtwIt1It)It%It#It!It!IJIt!IIJIJIt(KJKJKJKJKJKt!Kt!Kt$Kt%Kt+Kt:It,It$It$It!It!IJIJIJIJIJIt,KJKJKKJKJKt!KJKt#Kt$Kt'KtIIt(It#It#It!It!IJIJIIJIJIt(KJKJKKt!KJKt!Kt!Kt#Kt%Kt)Kt1Ktwu,qtyIt1It)It$It$It!It!IJIJIIJIJIt(KJKJKKJKJKt!Kt!Kt$Kt$Kt,Kt<It,It$It$It!It!IJIJIIJIJIt,KJKKJKJKJKJKt!Kt!Kt$Kt&Kt1Kt)It1It'It#It#It!IJIJIJIJIIJIt(KJKJKKJKJKt!Kt!Kt$Kt$Kt)Kt1Ktyu,qt{It2It(It$It$It!IJIJIJIJIIJIt(KJKKJKJKJKt!KJKt$Kt$Kt+Kt@It+It$It$IJIt!IJIJIJIIJIt,KJKKKJKJKJKt!Kt!Kt#Kt'Kt.Kt1It.It'It#It#IJIt!IJIIJIIJIt(KJKKJKJKJKJKt!Kt$Kt$Kt(Kt2Kt{u,qt}It2It)It#It$IJIt!IJIJIIJIIt(KKJKKJKJKt!KJKt$Kt$Kt*KtDIt*It$It$IJIt!IJIJIIJIIt,KKJKKJKKt!KJKt!Kt#Kt&Kt,Kt9It,It&It#It#IJIJIJIJIIJIIt(KKJKKJKJKt!KJKt$Kt#Kt)Kt1Kt~u,qt~JIt1It)It$It#IJIt!IIJIIJIIt(KKJKKJKKt!KJKt$Kt$Kt)KtHIt)It$It$IJIt!IIJIIJIIt,KKJKKKJKJKJKt!Kt#Kt&Kt*Kt?It+It&It!It#IJIJIJIIIJIIt(KKJKKJKKt!KJKt#Kt$Kt)Kt1Kt~Ju,qt~t$It1It(It$It#IJIJIJIIJIIIt(KKKJKKJKJKJKt#Kt$Kt)KtLIt)It$It#IJIJIJIIJIIIt,KKKKJKKJKJKt!Kt#Kt%Kt)KtEIt)It&It!It#IJIJIIJIIIIt(KKKJKKJKJKJKt#Kt$Kt(Kt1Kt~t$u,qt~t'It1It(It#It#IJIJIIJIIIIt(KKKKJKKJKJKt#Kt$Kt(KtPIt)It#It#IJIJIIJIIIIt,KKKKKJKKJKt!Kt!Kt%Kt(KtJIt)It%It#It!IIJIJIIIIIt(KKKKJKKJKJKt#Kt#Kt(Kt1Kt~t'u,qt~t*It1It'It$It!IJIJIIIIIIt(KKKKKKJKJKt#Kt#Kt(KtTIt(It$It!IJIJIIIIIIt,KKKKKKKJKt!Kt!Kt$Kt'KtPIt(It%It!It!IIJIIIIIIt(KKKKKKJKJKt!Kt#Kt(Kt1Kt~t*u,qt~t.It0It'It#It!IJIIJIHIIt(KKLKJKKJKt!Kt#Kt'Kt8Kt)It7It'It#It!IJIIJIHIIt,KLKKKJKKJKt!Kt$Kt&KtVIt'It%IJIt!IIJIIIHIt(KKLKJKKJKt!Kt#Kt'Kt0Kt~t.u,qt~t2It0It&It#IJIJIIIIIHt(LKKKKKJKJKt#Kt'Kt2Kt8It2It'It#IJIJIIIIIHt,LKKLJKKJKJKt$Kt%Kt]It'It#It!IJIIIIIIHt(LKKKKKJKJKt#Kt&Kt0Kt~t2u,qt~t7It/It&It!IJIIIIHHt(LLKKKKJKt!Kt&Kt1KtBIt1It&It!IJIIIIHHt,LLKKKKKJKt#Kt%Kt7>t2Vt8It%It#IJIJIIIIHHt(LLKKKKJKt!Kt&Kt/Kt~t7u,qt~t<It-It%IJIJIIHHHt(LLLKKJKJKt%Kt.KtNIt.It%IJIJIIHHHt,MLKKKKKt#Kt#Kt4>tAVt4It$It!IJIIIIGHt(LLLKKJKJKt%Kt-Kt~t<u,qt~tDIt+It#IIJHHFt(NLLJKKt#Kt,Kt]It,It#IIJHHFt,NLLKJKKt$Kt1>tMVt1It$IJIIJHHFt(NLLJKKt#Kt+Kt~tDu,qt~tNIt&It!HHDt(PLLt!Kt&KtqIt&It!HHDt,PLLJKJKt0>tXVt0It#IJHHDt(PLLt!Kt&Kt~tNu,qt~tZ>t(Vt~t+>t,Vt1>tcVt3>t(Vt~tZu,qt~t[>t(Vt~t+>t,Vt,>tmVt.>t(Vt~t[u,qt~t]>t(Vt~t+>t,Vt%>t{Vt'>t(Vt~t]u,qt~t2>t~t~t~tMVt~t2u,qt~t'>t~t~t~tfVt~t'u,qt~t#>t~t~tIVt$>t(Vt$>t~t2Vt~t#u,qt}>t~t~tFVt+>t(Vt+>t~t/Vt}u,qt{>t~t~tCVt1>t(Vt1>t~t,Vt{u,qty>t~t~tAVt6>t(Vt6>t~t*Vtyu,qtw>t~t~t>Vt/KKt$It!It!>t(Vt;>t~t'Vtwu,qtv>t~t~t;Vt/LJKt!Kt$IJIIIt!>t(Vt#Kt!It9>t~t$Vtvu,qtt>t~t~t6Vt1LKJKt!KJKt&IIIIIt!>t(Vt)It=>t}Vttu,qts>tBVtI>t(Vt~t->t(Vt4KKJKKLKt$Kt)IIIHHt!>t(Vt+Itx>tBVtsu,qtq>t9VtT>t(Vt~t->t(Vt/Kt#KKKKKMOGIt#Kt(IIIIHGt!>t(Vt&It%It~t$>t9Vtqu,qtp>t6VtY>t(Vt~t->t(Vt*Kt$Kt!KJKKKLLNt.HIJIHDt!>t(Vt(It#It~t)>t6Vtpu,qto>t4Vt]>t(Vt~t->t(Vt'Kt#Kt$KJKJKKLKLMt3?t!>t(Vt$It$It!It~t,>t4Vtou,qtn>t3Vt`>t(VtyKt)It'>t(Vt$Kt#Kt$Kt!KJKKJKLKLLt3@t!>t(Vt#It!It#It!It~t.>t3Vtnu,qtm>t1Vtc>t(Vt&Kt1ItZKt1It$>t(Vt#Kt!Kt#Kt!Kt!KJKJKKKLKLt3@t!>t(Vt$It!It!It!It~t1>t1Vtmu,qtl>t1Vte>t(Vt$Kt8ItRKt5It#>t(Vt#KJKt!Kt!Kt!KJKJKJKKKKKLt3At!>t(Vt#It!IJIJIt!It~t3>t1Vtlu,qtk>t0Vtg>t(Vt#Kt<ItMKt*Kt)It!It#>t(Vt!KJKJKt!Kt!Kt!KJKJKKKJKKLt3Bt!>t(Vt!IJIJIJIt!IJIt~t5>t0Vtku,qtk>t/Vti>t(Vt#Kt#Kt*It/ItJKt(Kt.IJIt!>t(Vt!KKJKJKt!Kt!Kt!KJKJKKKKKKt3Bt!>t(Vt#IJIJIJIJIJIt~t7>t/Vtku,qtj>t.Vtk>t(Vt!Kt!Kt0It-ItGKt'Kt(Kt$It#IIt!>t(Vt!KKKJKJKt!Kt!KJKt!KKJKKKKt3Ct!>t(Vt!IJIJIJIIJIJIt~t9>t.Vtju,qti>t.VtjKt!>t(Vt$Kt4It+ItEKt'Kt&Kt)IJIt#>t(Vt!KKJKJKJKt!Kt!Kt!KKJKJKKKt3Dt!>t(Vt!IIJIIJIIJIJIt~t;>t.Vtiu,qth>t.VtkKt!>t(Vt!Kt$Kt&It+It+ItCKt'Kt%Kt$Kt&IJIIt!>t(Vt!KKKKJKt!Kt!Kt!KJKt!KKJKKt3Dt!>t(Vt#IIJIIIJIIJIt~t<>t.Vthu,qth>t-VtmLt!>t(Vt$Kt-It)It*ItBKt&Kt%Kt#Kt*IIt!>t(Vt!KKKKt!Kt!Kt#KJKt!KJKJKKt3Et!>t(Vt!IIJIIIJIIIJIt~t>>t-Vthu,qtg>t-VtnLt!>t(Wt'Kt#It(It(It)ItBKt&Kt$Kt!Kt#Kt(IIt!>t(Vt!KKKKt!Kt$Kt!Kt!KJKJKJKt3Ft!>t(Vt!IIIIIJIIIIJIt~t?>t-Vtgu,qtg>t-VtoMt!>t(Vt!Kt,It&It'It)ItAKt%Kt$Kt!Kt#Kt!Kt&It#>t(Vt!KKJKt#Kt$Kt#Kt!KJKJKt3Ft!>t(Vt!IIJIIIIIIIIt~tA>t-Vtgu,qtf>t,VtqNt!>t(Vt1It%It'It(ItAKt%Kt$Kt!Kt!KJKt!Kt!KJIt$>t(Vt#KKt$Kt'Kt!Kt!KKt4Gt!>t(Vt!IIIIIIIIIIIt~tC>t,Vtfu,qte>t,VtrOt!>t(Vt,It&It$It'It'ItAKt%Kt#Kt!Kt!KJKJKJKt!Kt#It!>t(Vt!KKt,Kt!Kt!KJKt4Ht!>t(Vt!HIIIIIIIIIIt~tD>t,Vteu,qtf>t+VtsOt!?t(Vt)It%It$It$It&It'ItAKt%Kt#Kt!KJKJKJKJKKJKJKt%>t(Vt!Kt%It*Kt!KJKt4Ht!>t(Vt!IIIIIIHIIIIt~tE>t+Vtfu,qte>t+VttPt!>t(VKt#It'It#It%It#It&It&ItAKt%Kt#KJKt!KKJKJKKKJKKJKJKt!>t(Vt%It!It!It&Kt#KJKt4It!>t(Vt!IHIIIIIIHIIt~tF>t+Vteu,qtd>t+VtuQt!>t(VKJIt&It$It#It#It$It%It&ItBKt$Kt#KJKJKJKJKKKKJKKKKKKt#>t(Vt$IJIJIJIt#It!Kt$KJKt7>t'IVt!IIIIHIIIHIIt~tG>t+Vtdu,qtd>t+VtvQKJ>t(Vt'It#It$It!It#It#It%It&ItBKt$Kt#KJKJKJKKKJKKKKLKKKKLt!>t(Vt!IIIIJIIIJIt*KJKt7>t(Vt!IIHIIIHIHHt~tI>t+Vtdu,qtc>t+VtwRt!>t!Kt%Vt%It$It!It#It!It#It#It$It&ItCKt#Kt#KJKJKJKKKKKKKLKKLLKLt!>t(Vt!IHIIIIIIIJIt)KJKt4Kt!>t(Vt!HIIIHIIHIIIJIt~tG>t+Vtcu,qtc>t*VtxSt!>t$Kt#Vt$It#It#IJIt#It!It!It#It%It%ItCKt$Kt!KJKJKKJKKKKLKKLLLLLLt!>t(Vt!HIHHIIIIIIIt)KJKt3KKt!>t#It$Vt!IHIIIHIIIIIJIJIt~tF>t*Vtcu,qtc>t*VtyTt!>t(Wt#It#It!It!IJIt#IJIt#It!It%It%ItDKt#Kt!KJKJKJKKKKLKLKLLMLLMt!>t(Vt!HHHHHIHIIIIt!It!Kt#KJKt3KKt!>t(Vt!HIIHIIIIHJIIJIt#It~tD>t*Vtcu,qtb>t*VtzTt!?t(Wt#It!It!IJIt!IJIt!It!It!It#It$It$It0It'Kt-Kt#Kt!KJKKJKKKKLKLLLMLMMMt!>t(Vt!HGGHHHHIIIIJIt$Kt!KJKt3LKt!>t'IVt!IHIIHIIIIIIJIJIt#It~tD>t*Vtbu,qtc>t*VtzRMJ>JKt'VJKIt!IJIJIt!IJIJIt!IJIt!It#It#It%It.It-Kt*Kt!Kt!KJKJKKKKKLKLLMMMMNMt!>t(Vt!GGGGHGIHIIIIt&KJKJKt3Nt!DDt!It%Vt!HIHIIHIIIIJIIt!It#It~tC>t*Vtcu,qtb>t*VtVKt,Kt,Kt&KJLMMt!>t#Kt$Vt$IJIJIt!IJIJIJIJIt!It!It!It#It%It,It1Kt)Kt!Kt!KJKKKJLKKLLMLNMNNNt!>t(Vt!FFGGGGHIHIIJIt$KJKJKKt3OIJ>t)VJIHIHIIIIIIIIIJIt!It#It~tC>t*Vtbu,qta>t*VtSKt&Kt&Kt%Kt&Kt$Kt#KJKKLLt!>t$Kt#Vt$IJIJIJIJIIJIJIt!IJIt!It!It#It$It+It5Kt(Kt!Kt!KKJKKKKLLLLNMNONPt!>t(Vt!EEFFGGHHIIIIJIJKt!KKJKKt3Ot!>t%It!Vt!IIHIHIIIIIIIJIIt!It$It~tC>t*Vtau,qtb>t)VtQKt$Kt&Kt#Kt#Kt#Kt$Kt!Kt#KJKt!KKKt!K>t&KJVt#IJIJIJIJIIJIJIJIJIJIt!It!It#It$It*It9Kt&Kt!Kt!KKJKKLKLLMMNNPOQt!>t(Vt!DDEFFGHHIHJIJIJKJKJKKKKt3Pt!>t!It%Vt!HIHIIHIIIIIIJIJIt!It#It~tD>t)Vtbu,qta>t*VtOKt$Kt$Kt#Kt#Kt!Kt!Kt!Kt!Kt!Kt!KJKt!KKJKJIt!>t!Kt$KVt#IJIJIIJIIJIJIIJIJIJIt!It!It#It#It)It=Kt%Kt!Kt!KKJKLKLLMMNOPQRt!>t(Vt!BDDEFGHHHIIt!IKt!KKKKLt4Pt!>t(VIJIHHIIHIIIIIIJIJIt!It#It~tD>t*Vtau,qta>t)VtMKt%Kt$Kt!Kt#KJKt!KJKt!KJKt!KJKt!KJKJKKJKKt!FKJ>t!Kt%PQt!IJIIJIIJIIJIIJIIJIJIt!IJIt#It$It(ItAKt$Kt!KJKJKKLKLMMNPQRTt!>t(Vt!@BCEFGHHHIJIt#KJKKKLLt4Pt!>t(Vt!HHHIIHIIIIIIJIJIt!It#It~tE>t)Vtau,qt`>t)VtLKt%Kt$Kt!Kt#KJKJKJKJKJKJKJKt!KJKJKJKJKKJKKKKLAJK>t%Kt#VKJIIJIIJIIIJIIIJIJIIJIt!IJIt#It#It(ItDKt$Kt!KJKKKKLLMNPQUWt!>t(Vt!=@BEFGHIHJIJIJKJKKKLKMt4QJI>t(Vt!HHHIHIIIIIIIJIJIt!It#It~tF>t)Vt`u,qta>t)VtJKt%Kt$Kt!Kt#KJKJKJKJKKJKJKJKKJKJKJKJKJKKKJKLt$Bt!?t$Kt#VJKIIJIIIJIIIIIJIIJIIJIt!IJIt!It#It(It8IJKt,Kt&KJKKKKLMMORV^t!>t(Vt!7>BEGHHIIIt%KJKLKMMt3Rt!=t%It#Vt!HHHHIIHIIJIIJIIt!It#It~tG>t)Vtau,qt`>t)VtIKt&Kt$Kt!Kt!KJKt!KKJKJKKKJKKJKKJKJKJKKJKKJLt'Ct!>JKt$KJVt#IJIIIIIIIIJIIIJIIJIJIJIt#It#It'It0It$KIt'KIt&Kt)Kt!KKKLLMPVkt!>t(Vt!*>DGHIHJIt&KJKLLMNt3SJI>t$It#VJIIIHHHIHIIIIIJIJIt!It#It~tH>t)Vt`u,qt`>t)VtGKt&Kt$Kt#Kt!KJKJKJKJKKJKKKKKKJKKJKJKJKKJLt*Dt!>t!Kt$KVt#IIJIIIIIIIIIIIJIIJIJIJIt!It#It&It-It8IKJKt#It)KKt!It2Kt!IJIt$Kt!KJKKLMQt3Tt!>It!It$VJIHHHHIHIIHJIIJIIt!It#It/It#Kt~t5>t)Vt`u,qt_>t)VtGKt&Kt$Kt#Kt!KJKJKJKJKKKKJLJLJKKKKJKKJKKt-DJK>t#Kt%Wt!IJHIIIIIIIIIIIJIIJIJIJIt!It!It&It-It*KIt&KJIt!It$MIJIJIt!It!It!It%It.Kt%Kt!Kt!Kt!KJKJKKMJKt!Kt!KJKJLNt&VJI>JIt#It!VIJHGHGIHIIIIIJIJIt!It!It+It3Kt~t+>t)Vt_u,qt_>t)VtEKt'Kt$Kt#Kt!KJKJKJKJKKKKJLKKKKKKKKJKKt1EJK>t$Kt#Wt#IHIIIIIHIIIIIIJIIJIJIt!It!It%It+It.KJIJIt#MIIJIJIJIIt!IJIJIt!It!It#It(It$Kt(Kt#Kt!Kt!KJKJKt!KKJKJKJKKKKJLKKJKKMOVIJ>It#It!IVt!FFHGIHIIIIJIJIJIt#It*It=Kt~t#>t)Vt_u,qt_>t)VtEKt'Kt$Kt#Kt!KJKt!KKJKKJKKKKLKLLKJKKt4Ft!>Kt#Kt#VKt!IHIIHIIIHIIIIIJIIJIIt!It!It%It+It)KIt!IKLIIJIIJIIIJIJIIJIJIJIt!IJIt!It#It#It2Kt#Kt#Kt!KJKt!KJKJKJKKJKJKKKJKKJKKLMQ]IJ>It!It!IJVIJEEGHHIIIIJIIt!It#It(ItGKt{>t)Vt_u,qt_>t)VtCKt(Kt$Kt#Kt!KJKt!KKJKJKKKKKKLLLMt8FKJ>JKt$Kt!VKJIHIHIIHIIHIIIIIJIIJIJIt!It$It)It'KIt!IJMIIIIIIJIIIJIIIJIJIIJIJIJIJIt!It!IJIt$It$It,Kt$Kt$KJKt!Kt!KJKJKJKJKKJKJKKKJKKKJKKKKKKQUJIt!It!Ut!AEGHHIIJIJIJIt#It(ItNKtv>t)Vt_u,qt^>t)VtCKt(Kt%Kt!Kt#KJKJKJKJKKKKJLKKLKLMt8GJKJ>t!Kt#KJVJKIHIHIHHIIHIIIIIIJIIJIt!It#It+It!KIt#LIIIIIIIIIIJIIIIJIIJIIJIIJIJIJIJIJIt!It!It!It#It#It,Kt#Kt#Kt!Kt!Kt!KJKJKJKJKJKKJKKJKKJKKKKJKKKKKKKKKKQUGXJ?DGHHIJIIt!It#It(ItUKtr>t)Vt^u,qt^>t)VtBKt(Kt%Kt!Kt#KJKt!KKJKKJKKKKKLKLLLt9Ht!?t#Kt#KVt!KHHHHHIHHIIIHIIJIIt!IJIt#It'It!KJIt!LIIHIIIIIIIIJIIIIIIJIIJIIIJIJIIJIJIJIIJIIJIJIJIJIt#It#It,Kt#Kt#KJKJKJKJKKJKKJKJKJKKJKJKKKJKKJKKKKKKJKKKKKKKKLKKNJIJIt!It#It)It]Ktn>t)Vt^u,qt^>t(VtBKt(Kt%Kt#Kt!Kt!KJKJKJKKKJKKKLKKLLLt9It!>Kt#Kt#KVt!IHHHHHHHIHIIIIIJIIt!It!It%It!KIt!LIIHIIIIIIIIIIIIIIIIJIIIIIJIIIJIIIIIIJIIJIIJIIJIJIJIt!It!It#It,Kt#Kt!Kt!KJKJKJKKJKKJKKJKKKKKKJKKKJKKKKKJKKKKKKKKKKKKKKKKLKKIJKt%IthKtl>t(Vt^u,qt^>t)VtBKt'Kt&Kt!Kt#KJKt!KKJKJKKKKKKKKKLLKKt8IKt!>Kt#Kt#Wt!IHHGHHHHHIHIIIJIIJIt#It#It%KIIIHIIIIIIHIIIIIIIIJIIIIIIIIIIIIIIIIIIIJIIIJIIJIIJIJIJIt!It!It#It,Kt#Kt!Kt!KJKJKJKKJKKJKKKJKKKKKKKKKKKKKKKKKKKJKKKKKKKKLKKKKKKLKKKIJKtmKti>t)Vt^u,qt^>t)VtAKt(Kt%Kt#Kt#KJKJKJKJKKJKKKKKKKKLKLKt:KJ>JKt#Kt!PQt!GGHGHGHIHIHJIIIJIt!It!IKIt!KIHIIIHIIIIIHIIIIIIIIIIIIIHIIIHIIIIIIIIIIIIIJIIIJIIJIIJIJItDKJKJKKJKKJKKKJKKKKKKKKKKKKKLKKKLKKKKKKKKKKKKKLKKKKKLKKKLKIt!KIJKtgKtg>t)Vt^u,qt^>t(VtBKt'Kt&Kt#Kt!Kt!KJKJKJKKJKKKKKKKKLKKLt9KJK>t#Kt!Kt!VKJGGGGGHHHHIIIIIIt!It#IJKIHIIHIIHIIIIHIIIIIIHIIIIHIHIIHIIIHIIIIIIIIIIIIJIIt]KKJKKKKKKKKKKKKLKKKLKKLKLKKKKLKKKKKKLKKKKLKKLKKLKIt!KIt1KtTKtf>t(Vt^u,qt]>t)VtAKt(Kt%Kt#Kt#KJKt!KJKJKKJKKKKKKKKKLKKKt9LJK>t!Kt#KJVJKHFGFGGGHIIHJIIIt!IJLHIHIHIIHIIHIIHIIIIHIIIHIHIHIHIIHIIHIIIIHIIIItoKKKKLKKKKLKKLKKLKLKLKLKKKLKKKKLKKLKKLKKLKLKLHt5KtRKtd>t)Vt]u,qt]>t)Vt@Kt(Kt&Kt#Kt#KJKt!KJKJKKJKKKKKKKKKKLKKt9Mt!?t$Kt!KJVJKEEFFGGHHIIIJIIJKHIHIHIHIIHIIHIIHIIIHHIHHIHIHIHIHIIHIIHIIt}KKLKKLKKLKLKLKLKLLKLLKKKLKKLKKLKKLKLKLKLHKJKIt0KtQKtc>t)Vt]u,qt^>t(VtAKt(Kt&Kt#Kt#KJKt!KJKJKKJKKKKKKKKKKKKLt9Nt!>JKt!Kt#KVt!GCEEGGHIIIIKHHIHIHIHIHIIHIHIIHIHIHHHIHHIHIHHIHIHIIt~t+KKLKLKLLKLKLLKLLLKLKLKKLKLKKLKLKLKLKLLHt4KtOKtb>t(Vt^u,qt^>t(VtAKt(Kt&Kt#Kt#KJKt!KJKJKKJKKKKJKKLKKKKKKt9NKJ>JKt#Kt!Wt#?BEGGHIJIHHIHIHHIHIHIIHIHIHHHHIHHHIHHHIHIHHt~t7LLKLKLLLKLLLKLLLLKLKLKKLKLKLLKLKLLKIt4KtMKta>t(Vt^u,qt]>t)Vt@Kt(Kt'Kt#Kt#KJKt!KJKJKKJKKJKKKKKKKKLKKt9OKJ>t!Kt!Kt#VKJ:AFGHHIHHIHHIHIHIHHIIHHHHHHHHIHHHHIHHIIt~t?KKLLKLLLLKLLLLLLLLKKLLKLKLKLLKLLKLIt4KtKKt`>t)Vt]u,qt]>t(VtAKt(Kt&Kt$Kt#KJKt!KJKJKJKKJKKKKKKKKKKKLt9Pt!?t#Kt#KJVK:?BHHIHHHIHIHHIHIHIHHGHHHHHHIHHHHHIt~tIKLLLLLKLLLLLLMLLKLKLKLLKLKLLLKLLHKt4KtHKt`>t(Vt]u,qt]>t(VtAKt(Kt&Kt$Kt#Kt!KJKJKJKJKJKKKKJKKKKLKKKKt9Qt!?t#Kt!KJ@=HHIHHHHIHIHHIHHIHGHHHHHHHHHHHHIt~tQKLLLLLLLLLLLLMLKLLKLLKLKLLLLKLLIt6KtEKt_>t(Vt]u,qt]>t(Vt@Kt)Kt'Kt#Kt#Kt!Kt!KJKJKKJKKJKKKKKKKKLKKt9Rt!>Kt#K=@HHIHHHHIHHIHHHIHHGHHHHGHHHHHHIt~tYKLLLLLLMLLLLMLLKLLLKLLKLLLLKLLIJKIt2KtCKt_>t(Vt<It&Kt8u,qt7It(Kt;>t(Vt@Kt)Kt'Kt#Kt#Kt!Kt!KJKJKJKJKKKKJKKLKKKKLt9RKt!>KJ4HHHHHHHIHHHIHHHHHHGHHGHHHHHGIt~tbKMLLLLLMLLMLLLLLLKLLLKLLLLLLLHt4KtBKt^>t(Vt8It.Kt4u,qt4It.Kt7>t)Vt@Kt)Kt'Kt#Kt$Kt!Kt!KJKJKKJKKJKKKKKKKKLKKt9SK:@@HHHHIHHHHHIHHHHHGHGHHGHHGHHt~tjLLMLLMLLMLMLLLLLKLLLLLKLLLLIKt3KtAKt]>t)Vt5It2Kt2u,qt2It2Kt5>t(VtAKt)Kt'Kt$Kt#Kt!Kt!KJKJKJKJKKJKKKKKKLKKLt7AGH?HHHHHHHHIHHHHHHGHGHGHHGHHGIt~tpKMLLMLLMLMLMLLLLLLKLLLLLLLLIJKIt/Kt@Kt^>t(Vt4It4Kt1u,qt0It5Kt4>t(VtAKt)Kt'Kt$Kt$Kt!Kt!KJKJKJKJKKKKJLJLKKLLt4BFFBHHHHHHHHHHHHHHHGHGHGHGHGHHIt~tvKLLMLMLMLMLMLLLLLLLLLLLLLLLHt0Kt@Kt]>t(Vt2It8Kt/u,qt/It8Kt2>t(Vt@Kt*Kt(Kt$Kt$Kt!Kt!KJKJKJKKJKKKKKKKLKLKt0CGFEDHHHHGHHHHIHHHGHGGHGHGHGHGt~t~MLMLMLMLMMLMLLLKLLLLMLLLLIt0Kt>Kt]>t(Vt1It:Kt.u,qt.It;Kt1>t(Vt@Kt*Kt(Kt%Kt#Kt!Kt#KJKJKJKJKKKKKKKLKLLt-DFGFGDHHHHGHHHHHHHHGHGGHGGHGGHt~t~t&LMMLMMLMMLMLLLLLLLLMLLLLIKt0Kt;Kt]>t(Vt0It<Kt.u,qt-It=Kt0>t(Vt@Kt*Kt)Kt$Kt$Kt#Kt!KJKJKJKJKKKKKKKLLMt*DHGEGDHHHHGHHHHHHHHGGHGGGHGGHGt~t~t,MLMMLMMMLMMLLLLLLLLMLLLLIt1Kt9Kt[>t(Vt/It>Kt-u,qt,It?Kt/>t(Vt@Kt+Kt)Kt$Kt%Kt!Kt!KJKt!KKJKKJKKLLLNt&FGIHFGGEGHHHHHGHHHHHGHGGGGGHGGGt~t~t2MMMLMMMMMLMLLLLLMLLLLLMIt1Kt7Kt[>t(Vt.It@Kt,u,qt+ItAKt.>t(Vt@Kt+Kt*Kt%Kt$Kt!Kt#KJKt!KKJKKKKLLLNt!FHHGGHGGFHHGHHHGHHHHHGGGGGGGHGGIt~t~t6KMMLMMMMMMMLLLLLMLLLMLLIKKIt.Kt5Kt[>t(Vt-ItBKt+u,qt+ItAKt.>t(Vt@Kt,Kt*Kt%Kt%Kt!Kt#KJKt!KKJKKKKLKJIHGHGGGGHHHGHHHHGHHGGGGGHGGGGHt~t~t<LMMMMLMMMMMLLMLLLLMLLLMHKIt-Kt5KtZ>t(Vt-ItCKt*u,qt*ItCKt->t(Vt@Kt,Kt+Kt&Kt%Kt#Kt#KJKt!KJKKt#IHGGGHHGHHHGHHGHHGGGGGGGGGGt~JKJKt!Kt#Kt,It#It!IJIt~JMMMMMMMMMMLLMLLMLLLMLLIt.Kt4KtZ>t(Vt,ItDKt*u,qt)ItEKt,>t(Vt@Kt-Kt,Kt&Kt&Kt#Kt%Kt%IHHGHGHHGHHGHHHGGGGGGFHFHHttKKJKKJKKJKJKJKJKt!Kt#Kt,It#It!IJIJIJIJIIJIIJIIttLLNLNMMMMMMLLLMLLMLLMLIt-Kt3KtZ>t(Vt+ItFKt)u,qt)ItEKt,>t(Vt@Kt.Kt.Kt'Kt(Kt%IJIIIHGHHGHGHHHGHGGGGFGGGGGtnKKKKKKJKKKKJKKJKKJKJKJKJKt!Kt#Kt,It#It!IJIJIJIJIIJIIJIIIIJIIIIIItnMMMMMNMMMMLMLLLMLMLLMIt,Kt2KtZ>t(Vt+ItGKt(u,qt(ItGKt*>t(VtAKt/Kt1Kt1IJIIIGHGHGHHGHHGGGGGFGGGGHtiKKKKKKLKKKKKKJKKKKJKKJKKJKJKJKJKt!Kt#Kt,It#It!IJIJIJIJIIJIIJIIIIJIIIIIIHIIIIIItiLMMMMNMMMMMLLMLLMLMLMIt,Kt0KtZ>t(Vt*ItHKt(u,qt'ItHKt*>t(VtAKt1Kt?IJIIJGHGHGHGHHGHGFGGGFGGGIteKKKLKKLKKKKKLKKKKJKKKKKKJKKJKKJKt!Kt#Kt#Kt0It#It#It!IJIIJIIJIIIIIIJIIIIHIIIIIHIIHIIIteKMMMNMMMNMLMLLMLMLMLMIt-Kt.KtY>t(Vt*ItIKt'u,qt'ItIKt)>t(VtAKt5Kt7It!IJIJGHGHGHGHGHGGGFGGFGGGtcKLKLKKLKLKKKLKKKKKKLJLJKKKJKJKKt!KJKJKt!Kt#Kt%Kt*It%It#It!IJIJIt!IIJIJIIIJHJHIIIIIIHIIIHIHIIHIHItcMMMNMMNMMMLMLMLMLMLMIt-Kt,KtY>t(Vt)ItJKt'u,qt&ItJKt)>t(VtAKtMIt!IJGHGHGHGHGHGGFGFGGFGHt`KLKLKLKLLKKLKKLKKLKKKKKKJKKJKKJKKJKJKt!KJKt!Kt!Kt#Kt2It#It!It!IJIt!IJIJIIJIIJIIJIIIIIIHIIHIIHIIHHIHIHIHIt`LMNMMNMNMMLMLMLMLMLMIt,Kt+Kt.Kt&ItC>t(Vt)ItKKt&u,qt&ItJKt)>t(VtAKtGIt&IJGHGHGHGHGHGFGFGGFGFIt^LLKLLKLLKLKLKLKLKKLKKJKKKKJKKKJKKJKJKKJKJKJKt!Kt!Kt!Kt%Kt,It%It!It!It!IJIJIJIIJIJIIJIIIJIIIIJIIHIIHIHIHIHIHHIHHIHHt^KNMNMMNMNMLMLMLMLMLMIKIt)Kt*Kt,Kt*ItA>t(Vt(It3It%Kt2Kt&u,qt&It0It)Kt0Kt(>t(Vt@KtBIt*IJHGGHGHGHGHGFGFGFGFGIt[LLLLLKLLKLLLKLKLKKLJKKKKKKKKJKKKKJKKJKKJKJKJKJKJKt!Kt!Kt#Kt'Kt$It'It#It!It!IJIJIJIJIJIIJIIJIIIIJIIIIIIIIJHIIHIHIHHHIHHIHHHHHt[KMNMNMNMNMLMLMLMLMMLIKIt(Kt)Kt*Kt-It@>t(Vt(It/It,Kt0Kt%u,qt%It.It.Kt.Kt(>t(Vt@Kt<It*It$KGGHGGHGHGHGFGFFGFGFtZLLLLLLLLKLLLKLLKLKKKKKKKKKKKKKJKKKKJKKJKKJKKJKJKJKJKt!KJKKKLKMNR[u-gt!>t(Vt!u-;9BFGHIIIIIJIKIJIJIJIJIIJIIJIIJIIIIJIIIIIIIIIIIIIHIHHIHHHIHHHHHHHHtZNMNMNNMNMLMLMLMMLMMHt*Kt'Kt)Kt/It?>t(Vt(It-It1Kt-Kt%u,qt%It,It3Kt,Kt'>t(Vt@Kt9It+It!IJIJHGGHGHGGHGFGFFGFGFtXKMLLLLLLLLKLLLLKLKKKKKKKKLJLJKKKKKKKKJKKKJKKt!KJKJKJKJKJKJKKKLKMMNQT[et!>t(Vt!09@CEGGIHIIIJIJIJIJIJIt$IIJIIIJIIIIIIIIJHJHIIIIIIIIHIHHHHIHHHHHHHHGItXNMNMNNMNMLMMLMLMMLJKt)Kt&Kt(Kt1It>>t(Vt'It,It4Kt,Kt%u,qt$It,It5Kt+Kt'>t(Vt@Kt7It)It%It!GGHGGHGGHGFGFFGFGFtWMLLLLLLMLLKLLLLKKKLKKKKLKKKKKKKKKKKKKJKKKt!KJKKJKt!KKJKJKJKKJKKLLLMNOQUX]t!>t(Vt!8;@BEFGGHIIIIIJIJIIJIt!It#IJIt!IIIJIIIIIIIIIIIIIHIIIIHIIIHHHHIHHGHHHHHHGtWNMNMNNMNMLMMLMMLMMIKt'Kt&Kt'Kt2It>>t(Vt'It*It8Kt+Kt$u,qt$It*It8Kt*Kt'>t(Vt?Kt6It)It&IKGGGHGGHGGGGFFFGFGFtUKLMLLLMLLLLLLLLKLKKLKKKKLKKKKKKLJLJLJKJKJKKKJKJKJKKJKJKJKKJKJKKJKKLKLMMNPQSVWt!>t(Vt!=>ABDFFGHHIIIIIJIIJIJIt#It%KMOY=FDCIJHJHJHIIIIIIHIIIIHIIHIHHHHHHHHGHHHGHItUNMNMNNNMMMMLMMLMMMIt'Kt%Kt&Kt4It=>t(Vt'It)It:Kt*Kt$u,qt$It)It;Kt(Kt'>t(Vt?Kt5It(It$It!KGHGGHGGGHGFFGFFFGFtTLLLMLLMLLLLMLLKLKKLKKLKKLKKKKLKKKKKJKJKKKJKJKKJKJKKJKKJKKJKJKKJKJKKKKKLLMMOOQRSUt!>t(Vt!?@BCDFFGHHHIIIIIIJIJIt!It!It!KKLMPQt!?t!KJAFDIIIIIHIIIIHIIHIIHIIHIHHGHHHHGHHGHHHtTNMNNNMNNMLMMMLMMLMIt&Kt%Kt%Kt4It=>t(Vt&It)It<Kt)Kt$u,qt$It(It=Kt(Kt&>t(Vt?Kt4It'It%IJIJGHGGGHGGGGFFFGFFFtSLLMLMLLMLLMLLLKKLLKKLKKLKKLKKKLKKJKKJKKJKKKJKJKKJKJKKJKKKKJKKJKJKJKKJKKKLKMLNNOPQRSt!>t(Vt!AACDDFFGGHIHIIIJIIJIJIJIt&LLMQt!>Kt!Kt!Kt!FHDDIIHIIIHIIHIIHIIHHIIHHHGHHGHHGHGHHtSNNNMNNNMMMMLMMMLMJKt%Kt$Kt$Kt'Kt&It'It<>t(Vt&It(It>Kt)Kt#u,qt#It(It?Kt'Kt&>t(Vt>Kt5It&It%It!GGHGGGGHGGFFFFFFGItQLLMMLLMLMLLMLKLKLKLKLKLKKLKKLKKLt!KKKKJKKJKKJKKJKKJKKJKKJKKKKJKKKJKJKKJKKJLKLLLMNNPPQQt!>t(Vt!CCCDEFFGHHHIIIIIIJIJIJIt!It#KJLLNt!?t!Kt#KJWt!?EGGHFHIIHIIHIIHIHIHIHIHIHGHHGHGHHGGHHtQKMNNNNNNMMLMMMMLMMt&Kt#Kt$Kt$Kt+It%It<>t(Vt&It'It@Kt(Kt#u,qt#It'It@Kt'Kt&>t(Vt>Kt5It%It#It!KGGGHGGGGHFFFGFFFFItPLLMLMLMMLLMLLLKLLKLKLKLKLKKLKLKJKKKKJKKJKKKKJKKJKKJKJKKJKKJKKKKKKKJKKJKJKJKKKKKKLLMMNOPOQt!>t(Vt!CDDEEFGGHHHIIIIIJIJIIJIt!It$KKKKKJ>Kt#Kt#Wt!HGHGGHHHGFIHIHIIHIHIHIHIHHIHHHGHHGGHGHGHHtPKNNNNMNNNLMMMMLMMMIt#Kt#Kt#Kt$Kt-It%It;>t(Vt&It&ItBKt'Kt#u,qt#It'ItAKt'Kt%>t(Vt>Kt4It&It!It#FGGHGGGGGFFFGFFFHtOKMLMMLMMLMLMLKLKLLKLLKLKLKLKLKJKKKKKKJKKKJKKKJKKKJKKJKJKKJKKJKKKKKKKKKKJKJKJKJKJKKLKLMLNNNPPt!>t(Vt!DDEEFFGGHIHIIIJIIIJIJIJIJIt!It#KKt!>t#Kt!KJVJKPt!DGIIHGFIHGEIHIHIHIHIHHIHHIHIHGHGHGGHGGHGItOLNNNMNNNMMMMMLMMNt$Kt!Kt#Kt#Kt/It$It;>t(Vt%It'ItCKt&Kt#u,qt#It&It0IJKt0Kt&Kt%>t(Vt=Kt5It%It!IJIJFGGGGGGGFFFFFFGGtOMMLMMMLMLMMLKLLKLLLKLKLLKLKLJKKKKKKKKJKKKKJKKKJKKKJKKJKKJKJKJKKKKKKKKLKKJKJKt!KJKJKKKKLKMLNNOOt!>t(Vt!EEFEFGGGHIIIIJIIIJIIJIJIJIJIJIJIt$>JKt&Wt!Rt'CHHIIGFGGEHIHIHHIHIHHHIHHIHGGHGHGGGHGGtOMMNNNNNNMMMMMMMNJKJKt!Kt!Kt#Kt1It#It;>t(Vt%It&It-It(Kt-Kt&Kt#u,qt!It&It,It+Kt,Kt%Kt%>t(Vt=Kt'Kt&It&It%It!IJIFFGFGGGGFFEFGFFtNLMMLMMMLMMMLKLLLKLLLKLKLLKLKKKKKKKKKJKKKKKKJKKKKJKKKJKKJKKJKJKJKKJKKKLKLLKKJKt#Kt!Kt!KKJLKKLMMOPt!>t(Vt!EFFFFGGHHIIJIJIIIJIJIJIJIJIIIIIIHt!>JKt&KVt!St-BGHGHEEFHIHHIHIHHHIHHHIHGGGHGGGHGGHtNNNMNONNMMMMNMNNKJKt!Kt!Kt!Kt%Kt&It&It!It;>t(Vt%It%It+It.Kt+Kt&Kt!u,qt!It&It)It1Kt)Kt%Kt%>t(Vt=Kt%Kt)It%It%It!IIFFFFGFGFFFFEFFtNMMMMMMMLMMLLLLLKLLLLKLLKLLJLKKKKKKJLJKKKKKKJKKKKJKKKKJKKJKKJKKJKJKJKJKLKLLMKKt$Kt$Kt#KJKKKKLNSt!>t(Vt!EFGFFGHGIt%HIJIJIIJIJIJIIIIHHGt!>t'KVt!Tt3=CEGHIHHIHHIHHHHIHHHHHGGHGGGGGGGtNNNONNNNMNMNNNNKKJKt#KJKt$Kt*It$It#It:>t(Vt%It%It)It2Kt*Kt%Kt!u,qt!It%It)It4Kt(Kt$Kt%>t(Vt<Kt%Kt+It%It$It!IFEFFFFFEFFFFFHtLLMMMMMMLMMMLKLLLLLLLKLLKLLKLKKKKKJLJKKKKKKKKJKKKKJKKKKJKKKKJKKJKJKJKt!KJKLKLNOt7Yt!>t(Vt!FGFGFHGHHt*HIJIt!IIIIIGGFt!>t(Vt!Ut3ADEGGIHIIHHIHHIHHHHHHHIHGGGHGGGGGGHtLLNNNNNONNNNNONKJKt!Kt!Kt#Kt,It$It!It:>t(Vt%It$It(It6Kt(Kt%Kt!u,qt!It$It(It7Kt'Kt%Kt$>t(Vt<Kt$Kt-It$It$IJKEEFFEFEDFEFFGtLMMMMMMMMMMLLLLLLLLKLLLLKOKKKKKJKKKKJKKKKKKKKJKKKKKJKKKKJKKKKJKKKJKJKt$KJKKLLLNt7Xt!>t(Vt!FGGFGHGGIt0HIIIIGFEt!>It'Vt!Ut3CEFGGHIHIIHIIIHHHHIHHHHHHHHGGGGGGGGGGtLMNNONPONONNOOIKt!KJKt!Kt#Kt'It#It#It!It:>t(Vt$It%It&It9Kt(Kt$Kt!u,qt!It$It'It9Kt'Kt$Kt$>t(Vt<Kt#Kt/It#It#It!HEEFEFDDDEEFtKKMMMNMMMMMLLLLLLLLLLLLKLWNKHIIt#KJKKKJKKKKKJKKKKKKJKKKKKJKKKKJKKKJKKJKt&KKKKLMt7Wt!>t(Vt!FGGGGGGHIt5EFBIJ>t%It!Vt!Ut2HFFGGHHHIHIIHIIIIHIHHHHHHHHHHHHGGGGGFGGGItKNOOPPPNONOOLJKJKJKt!KJKt+It!It#IJIt:>t(Vt$It$It&It;Kt'Kt$Kt!u,qJIt$It'It*It&Kt*Kt%Kt$Kt$>t(Vt<Kt!Kt0It#It#IJKEEEEEECDDDGtJLMMNMMMMMMLLLLLLLLLLLLLLUVVKJ?FHIIt!KJKJKKKKJKKKKKKJKKKKKJKKKKJKKKKKJKKJKt!IIt!KJKLKLt7Ut!>t(Vt!GGGGGHGGt8:IJ>t#It$Vt!Tt2GHGGHHHHIIHIIIIHIIJHHHHHHHHHHHHHHGGGGGGFGGHtJMPPPQOOOOOOIKJKJKJKJKt$Kt!It%It!It!IJIt:>t(Vt$It$It%It)It*Kt)Kt&Kt$KJu,qJIt$It&It'It.Kt'Kt%Kt#Kt$>t(Vt;Kt#Kt%Kt%It%It!It!IJIJDEEEECCDDFtIMMMMNMMMMMLLLLMLLLLLLLLUVJKJVt!DGGIIt$KJKKKJKKKKJKKKKKKJKKKKJKKKKKKJKKKKt#HIJIJKKKKKt7Tt!>t(Vt!GGGHGGGHt7;t!=t#It%Ut!Tt2HHGHHIHIHIIHIIIIIIIHIJHHHHHHHHGHHHHGGGGGFGGGGtINPPQQOOOOPKKJKKJKJKt!Kt(It#It!IJIJIt:>t(Vt$It#It%It'It0Kt&Kt&Kt$KJu,qJIt$It%It&It2Kt&Kt$Kt#Kt$>t(Vt;Kt!Kt$Kt)It$IJIt!IJIHDEEECCCCEtHMNMMNMMMMMLLLLLMLLLLLLUWJKt$VJKGGHHIt%KKJKKKKJKKKKKKJKKKKJKKKKKKKKJKKLt$GIHt#KJKKt7St!>t(Vt!GGHGGHGHt7<t!>It#It#VIJSt3HIHHIHIHIIIIHIIIIIIIHIIIIHHHHHHGHHHHHGGGGGFGGFGtHOQQQQOOOPLKKKKJKKJKt#Kt$It#It!IJIt!IIt:>t(Vt$It#It$It&It4Kt%Kt%Kt$KJu,qJIt#It%It%It6Kt$Kt%Kt!Kt$>t(Vt;Kt!Kt#Kt+It#IJIt!It!EEDEEBCCBItFNMNMMNMMMLMLLLMLLLLLLWPPJKt%KJVKJFHIIIt!KJKJKKKJKKKKKKJKKKKJKKKKKKKJKLt(HIIJIJKt!Kt7Qt!>t(Vt!HGHGHGHHt7>IJ>t!It!It!VJIRt3IIIHIIIHIIIIIHIIIIIIIIHIIHIIHHHHHHGHHHGHGGGFGGFGFtFKRQQROOPOOKJKKKKJKJKt)It!It!IJIJIIt:>t(Vt$It!It$It%It7Kt%Kt%Kt#KJu,qJIt#It$It%It8Kt$Kt$Kt!Kt$>t(Vt;KJKt#Kt#Kt%It#It!It!IJIJIEDEDDCBCDtDKMNMMNMNMMLLMLLLLMLLLLWbJK>t$Kt#KVt!IHIIt$KJKKJKKKKKKJKKKKKJKKKKJKLt,IIIIt$Kt8Pt!>t(Vt!GHHGHHGIt7?t!=t#It#IVt!Pt3IJIIIIIIIIIIIIIIHIIIIIIHIIHIIIHHHHGHHHHGHHGGFGFGGFGItDPQRQPPOPOKKKKKKKJKJKt&It#IJIJIJIJIJIt9>t(Vt$It!It$It$It:Kt$Kt$Kt#KJu,qJIt!It$It$It,It!Kt+Kt$Kt#Kt#Kt#>t(Vt;KJKt!Kt!Kt)It!It!IJIJIIIEDEDDBBBGtBKMNNMMNMMMMLLLMLLLMLLMMOSVPt!>Kt#Kt#Wt!KHIIt#KJKKJKKKKKJKKKKKKJKJKLt1IIIt=Ot!>t(Vt!GHHGHHHIt7AIJ>JIt#It!VIJOt6IJIIIIIIIIIIIIIIHIIIIHIIHIIHIIHHGHHHGHHHGGGGFGGFFGItBMRRRPPOPOLKLKKKKJKt!Kt$It!It!IJIJIIJIJIt9>t(Vt#It#It#It#It*It'Kt*Kt$Kt$Kt!KJu,qJIt!It$It#It(It,Kt(Kt#Kt#Kt!Kt#>t(Vt;KKt!KJKt-IJIJIJIIJIIDDEDCBCBHt@KNMNMNMNMMLLMLLMLLLMLLMMMPPRPJK>JKt#Kt#Wt!It$KJKJKKKJKKKKKKKJKLt6IJIJIt;Mt!>t(Vt!HHHHHGHt7Bt!I>t!It#IJVt!Mt2KJKt!IJIIIIJHIIIIIIIIHIIIIHIIIHIHIIIHGHHHGHHGHHGGFGFGFGFIt@LRQRQPOPPLKLKKLJKKt#KJIt$IJIJIJIIJIIJIt9>t(Vt#It!It#It#It'It/Kt'Kt#Kt$Kt!KJu,qJIt!It#It#It&It2Kt&Kt!Kt#Kt!Kt#>t(Vt:KJKJKJKt#Kt'It#IJIJIIJIIHEDDECBBBIt>KMNNMNMNMMLMLMLLLMLLMKMLMMMOOPPJK>t!Kt#Kt!VKt%KKJKKKJKKKKKJKLt;IIt!It:Lt!>t(Vt!HHHHHHHt7DIJ>JIt#It!VIt!Lt2KLJKt#IIIJIIIIHJHIIIIIHIIIHIIIHIIHIHJGHHGHHHGHGHGGFGFGFFGIt>KRRRQOPPOMLKLKKKKKt!Kt!It#IJIJIJIIJIIJIIt9>t(Vt#It!It#It!It&It3Kt&Kt#Kt#Kt!KJu,qIt#It#It!It%It6Kt%Kt!Kt!Kt!Kt#>t(Vt:KJKJKKt!Kt+It!IJIIIJIIHEDDECBBBIt<KMNNMNMNNLMLLMLMLLMLLLLLLLMMNMONNLt!?t!Kt#KJVJKt!KKKKKKJKKKJKLt?IJIt!It9Kt!>t(Vt!HHHHHHIt7Et!=t!It$IVJIKt3LLKKKt!IIJIIIIIIIIHIIIIIIHIIIHIIHIIHIIHHIHGHHGHGHHGHFFGFGFFGIt<KRRRQOPPOMLLLKLKJKt!KJIt#IJIJIJIJIIIIJIIt9>t(Vt#It!It!It!It%It7Kt%Kt!Kt#Kt#Ku,qIt!It#It#It$It'It)Kt&Kt$Kt#Kt!KJKt#>t(Vt:KKJKKt!Kt!Kt'It!It!IIJIIIIHEDEDCBBBIt;NNMNNMNNLMLMLLMLMLLLLLLLLLMLMMMNMMMt!?t#Kt#KJVJKJKLLKKKKJLtDIJIt!It8It!>t(Vt!IHHIHHIt7Ft!>It#It#Ut!It3NLLKKt!IJIIIIIIIIIIIIHIIIIHIIIHIIIHIHIHIHIHHHGHGHHGHGHFFGFFGFFt;KRRRQPOPONLLLLKKKJKt$It!IJIJIIJIIIJIIIIt9>t(Vt#IJIt!It!It$It&It,Kt&Kt%Kt!Kt#Kt!Ku,qIt!It#It!It#It%It0Kt%Kt#Kt!Kt!KJKt#>t(Vt:KKKJKJKJKt+It!IJIIIIIIIEDDECBBCGt9NMNNMNNNLMLMLMLMLLMKLLLLLLMLLMLMMLMLLKt!>Kt!Kt#KVt!KLLLLLtHIJIt!It8Ht!>t(Vt!IHHIHIIt7HIJ>t!It!It!VJIHt2MMMLLt$IIJIIIIIHIIIIIIHIIIIHIIIHIIHIHIHIHIHIGHHGHGHGHGHFFFGFFGFt9MQRRQOPPOMMMLKLKJKt%It!IJIJIIIIJIIIIIIt9>t(Vt#IJIt!It!It#It%It1Kt%Kt#Kt!Kt#Kt!Ku,qIt!It!It!It#It$It4Kt$Kt#Kt!KJKJKt#>t(Vt:KKKKJKKt!Kt)It!IJIIJIIIIIDEDEDBBCEt7MNMNNNNMMMLMLMLMLMLLLLLLLLLLLLLLMLLMLLKJKJ>Kt#Kt#KVt!MMNtJIJIt!It8Gt!>t(Vt!HIIHHIt8It!=t#It#IVt!Ft2OOMLLt$IIIIIIIIIIIHIIIIIHIIIIHIIHIIHIIHHIHIHHIHGHGHGHGHGGGFFFFGFGt7OQRRPOPOPNMMLKLKt!KJIt#IJIJIIJIIIIIIIIIIt9>t(Vt#IJIJIt!It#It#It6Kt$Kt#Kt!Kt!Kt!Ku,qIt!It!IJIt#It#It8Kt#Kt#KJKt!KKt#>t(Vt:LKKJKKJKt!Kt'It!IJIJIIIJHJIEDEEDCBCBt5LNNNNMNNMLMMLMLMLMLLLLLLLLLLLLLLLLLMLLKKKt!K>t!Kt!Kt#Wt!LMMKtJIJIJIt8Et!>t(Vt!IIIIHIt7KJI>JIt$It!Ut!Et2QQNMKt!IIJIIIIIHIIIIIIHIIIIIHIIIHIIIHIHIIHHIHIHHIHHGHGHGHGGHGFFGFFFFHt5RQRQPOOPOONLLLKKt&IJIJIJIIIIJIIIIIHIIt9>t(Vt#IIt!IJIt#It#It)It$Kt*Kt#Kt#KJKt!Kt!Ku,qIt!IJIt!It!It#It&It-Kt&Kt!Kt!Kt!KJKKt#>t(Vt:LKKKKJKJKt#Kt#It$IJIJIIIIIIHGEDEEDBCCFt2KNNNNNNMNLMLMMLMLMLLLLLLLLLLLLLLLLLLLLLKLKJIt!K>JKt$KJVKJLLLLtJIJIJIt8Dt!>t(Vt!IIIIIIt7Lt!=t#It#IVt!Ct3UTNLt!IIIIIIIIIIIIHIIIIIIHIIIIHIIIIHIIHIHIHIHHIHHIHHHGHGHGGHGHFGFFFFFFIt2NQQRPOOPOQONMLKKt&IJIJIIJIIIIIIIIIIHIIt9>t(Vt#IIJIt!It!It!It&It.Kt&Kt#Kt!Kt!KJKt!Ku,qIJIt!IJIt!It!It%It3Kt$Kt!Kt!KJKJKJKt!>t(Vt/Kt'Kt!KKKKKJKJKt$KJIt$It!IIJIIIIHIHEEDEECCDCHt0NNNNNNNMMLMMLMMLMLLLLLLLMLLLLLKLLLLLLLKLLKKt!Gt!?t#Kt!Kt!VKJMLLtJIJIJIt8Ct!>t(Vt!IIIIJIt7Mt!>JIt!It#VIJBt3[]t#GHJHIIIIIHIIIIIIHIIIIHIIIIIIHIIHIIHIHIHIHHIHHHIHHHGHGGHGGHGGFFFFFFFt0LQPQQOOPOORQMMKKJKJIt!IJIJIIIJIIIIIIIIHIIHIt9>t(Vt!IJIJIJIt!It!It$It4Kt%Kt!Kt!KJKt!KJKu,qIJIt!IJIt!IJIt$It'It'Kt'Kt$KJKt!KKJKJKt!>t(Vt+Kt%Kt$Kt!KKKJKKJKJKt+IJIJIIJIIIHIIEEEEEDDCDEHt-MNNNNNNNLMMLMMLMMLLLLLLLMLLLLLLLLLKLLLLKLLKKKKMAt!>Kt!Kt$KVJKKMLtJIJIJIt8At!>t(Vt$IIIt8OJI>t!It#IJVJIAt2RWXt&GIIIHIIIIHIIIIIHIIIIIHIIIIIIHIIHIHIHHIHHIHHHIHHHHGGHGGHGGHFFFFFFFGt-LOPQPPOOOOOWPMLKt#IJIJIIJIIIJIIIIIIIHIIHIIHt9>t(Vt!IJIJIIt!IJIt$It&It*Kt&Kt$KJKt!KJKt!KJKu,qIJIt!IIt!IJIt#It$It1Kt$Kt#KJKJKJKKJKt!>t(Vt)Kt$Kt#Kt!Kt!KJKKJKKJKt!Kt)It!IJIJIIIIHIHGFEEEFDDDEEGt*LNNNNNNNMMLMMLMMLMKLLLMLLLMLLLLLLLLLLKLLLKLKKMt$Bt!>Kt#Kt!KVt!KLLKtIIJIJIt8At!>t(Vt!IJIJIt8Pt!=t$It#Ut!?t2WWSt)GIHIIIIIHIIIIIHIIIIIIIIHIIIHIHIHIHHIHHIHHHHHIHHGHGGHGGHGGFFFFFFFHt*MOOPPPNOOONYWOt!IJIIJIIJIIIIJIIIIIIIIHIIHIHIHt9>t(Vt!IJIIJIJIJIt#It$It2Kt$Kt#KJKJKJKt!KJKu,qIJIJIJIJIJIt!It$It6Kt#Kt!KJKJKKJKKt!>t(Vt(Kt#Kt#KJKt!KJKJKJKKJKJKt!Kt*IJIJIJIIIIIHIHEFEEFFDEEEFGHt&KNNNNNNNMMMLMMMLMMKLLLLLLMLLMLLMLLLLKLLLKLKLMt'BKJ>JKt!Kt$Wt!LLKtIIJIJIt8@t!>t(Vt#IJIt8RJIJ>JIt#It!VIJ>t2Z^t,HHJHIIIIHIIIIIIHIIIIIIIIHIIHIHIHHIHHHIHHHHHHHHIGGHGGGHGGGFFFFFFFIt&LMNOOOPNNOONOd^JEGHIHJIIIIIIIIIIIIIIIIIHIIHIHHHt9>t(Vt!IIJIIJIJIt!It#It8Kt#Kt!KJKJKKt!KJKu,qIJIJIJIJIIt!It!It(It)Kt(Kt!Kt!KJKKJKKKt!>t(Vt(Kt!Kt!KJKt!KJKJKJKKJKJKJKt!Kt*It!IIJIIIIIHIHGFEFFFFEEFFGGHIt!KLMMNNNNMMMMLMMMMLLKLLLLLMLLMMLLMLLLLLLKLLKKMt)CJK>t!Kt#Kt!Wt!KLKtIIJIJIt8?t!>t(Vt%It8St!=t$It#IVt!<t2][t/GIJHIIIIHIIIIIIIIIIIIHIIHIHHIHHIHHHIHHHHHHHHHHHGGGGHGGGGFFFFGGHIt!KLMMNNOONNNNONcat#GGHIHIIIIIIIIHIIIIIIIIHIIHHHHHt9>t(Vt!IIIJIIJIt!It!It(It*Kt(Kt!Kt!KKJKJKJKJKu,qJIIJIJIIJIJIJIt%It3Kt%Kt!KJKJKKKKKt!>t(Vt(Kt!KJKJKJKJKJKKJKJKJKKt!KJKt,IJIJIIIIIIIHHHGFFFFFGFFGGGHIt!KLLMNMNMMMMMLMMMKLLKLLLLMLMLMMLMLMLLLLKLKMt-DJK>t!Kt!Kt!VJKJLKtIIIJIt9?t!>t(Vt&It7Tt!=t%It!VIJ;t3aWt2GIJHIIHIIIIIIIIJHIIIHIHIHIHHHIHHHHIHHHHHHHHHHGGGHGGGGGFGFGHHIt!KLMMMNNMNNNNNcbt%HGIHIHIIIHIIIIHIIIIIIHIIHHHHGt9>t(Vt!IIIIIJIJIt!It%It4Kt%KJKJKJKKJKKJKJu,qJIJIIIJIIJIJIt#It+IJKt+Kt$KJKJKKJLKKt!>t(Vt(Kt!KJKKJKJKKJKKJKJKKJKJKt!Kt#Kt$It#It!IIJIIIIHIHIHFFFFGGGGGGHHIt!KLLLNLMMMMMLMMMKKLLKLLLLMLMMMMMMLLMLKLMt0Et!?t#Kt#KJVKJKKtIIIIt:?t!>t(Vt,It1Tt!>t$It#VJI:t3nt6GIIIHIIJIIIIIIIIIHIHIHIHHHIHHHHHHIHHHHHHHHHGGGHGGGGGHFHHHIt!KLLMMMMMMNNNNu-?t'HIHHIHIHIIHIIIHIIIIIHIIHHHGGt9>t(Vt!IIHJIIJIJIt#It*It&Kt)Kt#KJKJKKKJKKJKJu,qJIJIIIIIJIIt#It$It3Kt%Kt#KJKKKKKLt!>t(Vt(Kt!KKJKKJKKKJKKJKKJKKt!KJKt#Kt&It#IJIJIIJIIHIIHHHFFGFGHGHHIHIt!KLKLLLMMMMMLMKLLKLKLLLLLMLMMMNNLMLLNt3EKt!?t#Kt!KJVt!KKtIIIHt#It#It#It$IJIFt!It&>t(Vt&KJKIt$Kt!IHt+Ut!>t!It%VJI9t2X`t8HIIIIIIIJIIIIIIIHHIHHIHHHIHHHHHHHHHHHHHHHHHGHGGGGGHHHIHIt!KLKLLMLMNMNNu-?t*HHHIHHIHIHIIHIIIIIIHIIHHFFt9>t(Vt!HIIIIIJIt#It%It4Kt$Kt!KJKJLJLJKKt!u,qt!IIJHIIIIJIt#It<Kt#KJKJKKKLLt!>t(Vt)KJKKKJKKKKKJKKKKJKJKJKJKt#Kt)It!IJIJIIIJHIIHHHGGGGGHGHIHIJIKJKKLLLMMMMLLLKLKLLKLLLLLMLMMNNOLLNt6Gt!>Kt#Kt#KVJKtJHIHJIt#IJHJIt#It!It!It!It&>t(Vt&KJKJKJKt!KJKJKJGHGt&Ut!>t(Ut!8t2`Xt;HIIIJIt!IIHIIHHIHHIHHHHIHHHHHHHHHHHHHHHHGHHGGGGHHHIIJIKJKLKLMLMMMYW^t+HHIHHHIHIHIHIIIIIIIIIHHGCt9>t(Vt!HHIIIJIJIt#It=Kt!Kt!KKKKLKJKt!u,qt#IIHHIIJIJIt(It/Kt)Kt!KJKKLLLt!>t(Vt*KKKKKKKKKKJKKKKKt!KKJKt#Kt+It!IJIJIIJHIIIHHHGHGGHHHHIIIt!KKKKLLMLMLLLKLLKLKLLLKMLLMMMNOSt9GJK>JKt#Kt#WtLGHIIt!It!It!It#It!It!It!It&>t(Vt&KJKJKJKt!KJKJKJKt!KJKt%>t)Vt!7t2nt?Ht$IIIHIHIHHHIHHHHHHIHHHHHHHHHHHHHHGHHGGHGHHIIIIt!KKKLLLLMMYYYt-HIHHHHIHHIHIIIIIIJIIIHJLIIIIIJIIIIIIIIIIt)>t(Vt!HHHIIJIt!It)It0Kt(KJKJKKLLKKt#u,qt%FGIIIt$It>Kt%KKJLLNt!>t(Vt*KKKKKKKKKKJKKKKKKJKKKt#Kt#Kt$It%IJIt!IIJIIIIHHIHGHGHHHHIIt$KKLKLMLLLKLKLKLKLLKLLLLLMMMNNOMt8HJKJ>JKt#Kt!VKt!ItDFIt!It!It!It!It!It#It!It!=t!It6KJKVKJKt!KJKJKJKJKJKt&>t(Vt!7t3nt@KKt#IHIHHIHHHIHHHHHHHHIHHHHHHHHHHHHGHHHGHGHIHIIt$KKLLLLMXXYt/IHHHHHHHIHIIIIIIt!IIIJIIIIIIJIIIIIIIIIIt)>t(Vt!FHHJIIt%It?Kt$KKKMNt%u,qt%DGIJIt(It6Kt)Kt!LLPt!>t(Vt*KKKKKKKKKKKKJKKKKKJKKKJKJKt*It#It!IJIJIIJIHIIHHHHGHHIIIIt!KKKKLLKLKLKLKLKLKLKLKLLLMLMMMNMNt9It!?t!Kt#Kt!VKJIIt>GJIt#It!It!It!It#=JIt#It!It!It!It6KJKJKJKJKJKt!KJWJKJKt&>t(Vt!BGIIJHFt,nt?KKLLLJIIHHHIHHHHIHHHHHHHHHHHIHHHHHHHHGHHHHHHHHHIIIIt!KKKKLLSSVWt1IHHHGHHHIHIIJIIJIIIJIIIIIJIIIIIIIIIIIIt)>t(Vt!DHHt!It)It7Kt(KJKMPt%u,qt%>tjKKKKKKKKKKJLJLJKWKKJKKKKJKt#KJIt'It#It!IJIIJIIIHIHIHHHIGIt$KKKLKKLKKLKKLKKLKLKLLKLLMLMMMMLLt;?t#Kt#KJVJKIHt8IJIt!It!It#It!IJ>It!It#It!It!It!It!It!It6KJKJKJKJKJKt!KJKJKJKt#Vt!>t(Vt#FHt!HHIIIHFt'nt?LLLMOt!GHHHHHHHHIHHHHHHHHHHHHHHHHHHHHHIHHHHHHHIHIIt$KNMNNRTUt3HHHHGHHHIIIIJIIIIJII=IJHJHJIIIIIIIIIItjVt%u,etpKKKKKKKKKKKKKKJKKKKKWJKKKJKKt'It'It#It!IIJIIIIIHIHIHIIt$KJKKKKLKKKKKLKKLKLKLKLLLMLMLLMLt9Kt!>Kt!Kt#KVt!KFt7It!It#It!IJ>It!It!It!It#It!It!It!It!It!It6KKt!KJKJKJKt!KJKJKJKt/Vt&KJFIIJGHIJIJHEJnt?MMLNLt$GHHHHHHIHHHHHHHHHHHHHHHHHHHHHIHHHHIHHIIIJIKJKLNMOPRSt5HHGGGHHIIIJIIIJ=IIIIIJIIIIIIIIIIIIIItpu,etpKKKKKKKKKKKKKKKJKKKKKJLVKKJKKKIt+It'It!IJIJIIIIHIIHJIt#KJKKJKKKKKKKKLKKLKLKLLLLLLLLMLt9KKJ>Kt#Kt#KVt!Ft0LIt!It!It!It#=t!It!It!It#It!It!It!It!It!It!It!It5KJKt!KJKJKJKt!KJKJKJKt/Vt%KJKt!KKFHIJIIKNZt?LLNLNt'GHHHHIHHHHHHHHHHHHHHHHHHHHHIHHIHHIIHJIIKJKLLMOOPRt7HHEFGIIIJII>HJIIIIIJIIIIIIIIIIIIIIItpu,etpKKKKKKKKKKKKKKKKJKKKKKKKJWKKJKKt$It)Kt*It!IIIHIHIIJIt!Kt!KKKJKKKKKKKLKKLKLLKLLLLKLLKt8LJK>t!Kt!Kt#Wt!HGt+MIt#It!It#I>JIt!It!It!It!It#It!It!It!It!It!It#IJIt5KJKt!KJKJKJKJKJKt!KJKt3VJKJKJKJKJKJKFJKNSt?MMMMLt)GIGIHHHHHHHHHHHHHHHHHHHHHIHHIHIIHJIIt!KKLMMOPPt:@EIIJII=JIIIIIIIJIIIIIIIIIIIIIIIItpu,etpKKKKKKKKKKKKKKKKKKKJKKKKKJKWKKJKt,Kt#Kt!Kt#KJKt!IHIHHIHIJIt$KJKJKKKKKKKKKKLKLKLKLLKLKLKt9MJK>JKt#Kt!Vt!KDt(NJIt!It!It!I>t!It!It!It!It#IJIt#It!It!It!It!It!It#IJIt5KJKt!KJKJKJKJKJKt!KJKt5KJWJKJKJKJKJKJLQt?NNMMt,GIHHHHHHHHHHHHHHHHHHHHHIHIHIHIIIJIJKJLLMMPOt:CCIJII=IJIIIIIJIIIIIIIIIIIIIIIIIIItpu,etpKKKKKKKKKKKKKKKKKKKKKKJKKKKKKVKJKKIt&Kt!Kt!KKJKJKKJKKKKKIHHHGIHIIIJIt#Kt!KKJKKKKKKKKLKKLKLKLKKLKt9Nt!?t#Kt$KVt!Dt$OJIt#It!It!>IJIt#It!It!It!It#It!It!It!It!It!It!It!It#IJIt5KJKt!KJKJKJKJKJKt!KJKt5KJKJKJWJKJKJKJKJKQt<LNNNt/GIHHHHHHHHHHHGHHHIHHHIHIHIIIIIIt#KKMMMPt:>IIJI>IIIIIIJIIIIIIIIIIIIIIIIIIIIIItpu,etpKKKKKKKKKKKKKKKKKKKKKKKKJKKKKJWKKJKt'KJKJKKJKKKKKKLKLLLJGFGHGHIIHJIt&KJKKJKKKKKKKLKKKLKKKKKKKt8Ot#?t$Kt#Vt!DMMt!It!It!IJ>It#It!It!It!It#IJIt#It!It!It!It!It!It#IJIt#It!It4KJKt!KJKJKJKJKJKJKJKt6KKt!KKJKJKVKJKt!KKt!KOt8NNMMt1GIHHHHHHHGHHHHHHHIHHIIHIIIIIJIt!KLLLMMt9?IJII=JIIIIJIIIIIIIIIIIIIIIIIIIIIIIItpu,etpKKKKKKKKKKKKKKKKKKLJKKKKKKKKJKKVKKJKt$Kt!KKJKKKKKKLKLLLLNPJCFFFHHHHIIIIt%KJKJKJKKKKKKKKKKKLKKKJKKt9Pt!>JKt'Vt&It!I>t!IJIt#It!It!It!It#It!It!It!It!It!It!It!It#IJIt!VIJIJ>t2VKJKJ?JKt!KJKJKJKJKJKt5KJKJKJKJKJKJKJKVKJKJKJKJKMt4LNNNt4GIHHHHGHHHHHHHHHIHIIHIIIIJIIt!KKLLMt9@IJII>IIJIIIIIIIIJHIIIIIIIIIIIIIIIIIItpu,qt%>tjKKKKKKKKKKKKKKLKKJLKKKKKKJKKKKJKKVKKt#KJKJKKKKKKKKLLKLLMMNt#EEGGGHHIIIIJIt$Kt!KKJKKKKJLJLJLJKKKKJKt9Pt!?t)Vt&I>JIt#It!It!It!It#It!It!It!It!It!It#IJIt#UJIt#IJIt#It!I>Vt#>t(Vt#>VKJKJKJKt!KJKJKJ?JKJKt5KJKJKJKJKJKJKJKJKJWJKJKJKJKJLt1NNMMt6GIGHHHHHGHHHHIHIHIIJIIIIIIIJKKLLt9AJII>IIJIIIIJIIIIIIHJIIHIIIIIIIIIIIIIItjVt%u,qt%DGIJItNKt$KKLPt.KKKKKKKKKKKKKKL?KKKKKKKKKKKJKKKKJKWJKJKt!KKJLKKKKLLKLLLMLMt%EGFGHHHIIIJIt&KJKJKKJKKKKKKJKKKJKJKt9Qt#>t(Vt$>t!It!It!It!It#IJIt#It!It!It!It!It!IJVJIJIt#IJIt#It!It!It!I>Vt#>t(Vt#>VKJKJKJKt!KKt!KJKJKJKt#>t1KJKJKJKJKKt!KKt!KKt!KWt!KJKJKJKt/ONOt9GIGHHHGHHGIHHIIIIJIIIIHIIt!LKt9BJIJ=IJIIIIJIIIIIIIIIIIUHIIIIIIIIIIIIIIt.DHIIJItQKJKMPt%u,qt%FHHIJIt)It'Kt8Kt$Kt!KKMMt.KKKKKKKKKKKKKKLKKKK@JLKKJKKKKKKJKJKWJKJKKJKKKKLLKLKLLMMMt(FFGHHHHIIJIIt%KJKJKKJKKJKKKJKKJKt!Kt:Qt!>t)V>t%It!It!It!It#It!It!It!It!It!IJVJIJIt#IJIt#It!It!It!IJNt!GGFNt#>t(Vt#FNKKJKt!Kt!KKt!KJKJKJKt)>t+KKt!KKJKJKJKJKJKJKJKJKJKVKJKJKt!KIt+LONMt;GHHGHGHGIHIHJIIJIJIHHHIIJKt9CJIJ=IJIJIIIIIIJIIHJTIIIIHIIIIIIIIIIIIIIt.FHIIIJIt)It?Kt%KJKLLNt%u,qt#IIHIHIJIt#It7Kt+Kt&KJKJKKLKKJKt%It%KKKKKKKKKKKKLKKKKLKKK?KKKKKKJKKKJKKKVKJKJKKLKKLLLKLLMLMt*FGGHHIHIIJIt!IJKt!KJKJKJKKJKKJKKt!Kt<Qt!>t0It!It#It!It!It!It!It!It!VIJIt#It!It!It!It0HHHt$>t(Vt$KKKKJKKKMt'HJKJKt.>t%KJKJKJKJKJKJKJKJKJKJKJKJKJKJWJKJKJKJKGt(NOOt>GHFGHGHIHJIIt$IGGGHIt:EIJI>IIIJIIIJIIIIIIUIIIHIIIIHIIIIIIIIIIIIt.HHHIIt!It#ItGKt!KJKLKLKKt#u,qt#IIIHIJIIt#It8Kt*Kt$Kt!KJKKKKKKt!Kt)KJKKKKKKKKKKKKKJLKKKKLKK?JLKJKKKJKKKJKVKKJKKLKLLLLLLLLMt+HGHHHHIIIIJIt&Kt!KJKKJKJKKt!Kt>Qt#>t0IJIt#It!It!It!It#UJIt#It!It!It!IIIt4IIIGt#>t(Vt#LKJKKJKLLt@>KJKJKJKJKJKJKJKJKKt!KKt!KJKJKJKVKJKJKJKFt&POMt@DGGHHHIIt%KJGEEGHt9FJII>IJIIIJIIIJIHJUIIHIIIIHHGFCt9HIHIJIIt#It,It4Kt&Kt!KJKKKLKJKt!u,qt!IIJIIIIJIJIt=Kt&Kt$Kt!KJKJKKKKJKJKt%Kt#KKJKKKKKKKKKKKKKKKKJKKKKK@JKKKKJKKKJKJKWJKKKLLLLLLMKMLt-HGHHIHIIIJIt'Kt!KKJKJKJKt!Kt$It6Qt&>t0It!It!It!It#IJUt#It!It!It!IFt<IIFt#>t(Vt#NJKJKJKKLtAKJK>KJKJKKJKJKJKJKJKJKJKJKJKJKJKJKVJKKt!KJEt!MOPtAFFHHHIIIIJKKKLNCBBEt:GIJ=IJIJIIIJIIIIJTIIIIIHHIHGGFEt9IHIIIJIt!It'It>Kt$KJKKKKKJKKt!u,qt!IIJIIJIIt!It#It/Kt)Kt&Kt#Kt#KJKKJKKKJKJKt#Kt!Kt!KKJKKKKKKKKLJLKKJKKKt!KKKKK?KKJKKKJKJKKWJKJLKLMMLMLLLt/HHHHIHIJIIt(KJKJKt!KJKt!Kt#IJIt2NNJIt%>t1It!It#IJIJVJIt!It!It!IJDtBIEt#>t(Vt#Pt#KJKKKtAKKt!KKJ?JKJKJKJKJKJKJKJKJKJKJKJKJKJKVKJKJKJKCONOtAFHGHIHJIt!KKLLt!@8t:HJIJ=IIJIJIIIJIIUIIIIIHIHHHHGGFFt9IIIIIJIt!It#ItDKt!KJKJKKKJKJKJu,qJIJIJIIJIJIt#It3Kt(Kt$Kt$Kt!KJKJKJKKJKKJKJKt#KJKJKKJKKKKKKKKLKKKKKKKKJKJHLKKK?KJKKJKKJKKJWKJKLLMNMMMt2HHHIHJIIIt!It!Kt#KJKJKt!Kt!Kt$IIJIt.NLMt!IJIJ>t4It!It#Ut!It!It!It!PFGHEtDDt#>t(Vt#Qt!Kt!KJKtAKKJKJKJKJKJ?JKJKJKJKJKJKKt!KKt!KKt!KJKJWJKJKJKJPt@IGHHHIIIt#KKLt$<<t9IJI=JIIJIIJIIJIUIIIHIIIHHHHGGGGFt9IIIJIIJIt$It(It9Kt#Kt!KJKJKKJKJKJu,qJIJIJIJIJIt!It8Kt%Kt%Kt!Kt!KJKt!KKJKKJKJKJKJKt!KKJKKJKKKKKKKLKKKKKLKKKKKKJFJKKK?KKJKKJKKJKKVKKJMNNOMt4HHIHIIJIJIt%Kt!Kt!KJKt!Kt$IJIIIt,OPJIJIJIJ=t7It!Ut!It!It!IJOt$GGFFtDDt#>t(Vt#Rt#Kt!KtEMJKJKJKJKKJ>KKJKJKJKJKJKJKJKJKJKJKt!KKVJKJKJKJOt>HHHIHIIJIJKKKt'.t6KJII>IIJIIJIIJIIUIIIJHIIHHHHGHGGFGt9IIJIIt!It!It&It?Kt#KJKJKJKJKJKJu,qJIJIt!IJIt!It#It.Kt'Kt%Kt#Kt#Kt!KJKJKJKJKKJKJKKt!KKJKJKKJKKKKKKKLKKKKLKKKLKLLLNt!>KKK?JKKJKKJKKJKWJKKNROt6HHIIIIJIt(KJKt!Kt!Kt&IIIIIt(OLOIt!IJI>JIJIt5VIt!It!It!INt(HFGEtDDt#>t(Vt#TtONKKJKJKJKJKJ?JKJKJKJKJKJKJKJKJKJKJKJKJWJKJKt!Nt;IIHIHIIIt$Kt).t4MIIJ=IJIIJIIJIIJUIIIJIHIHHIGHHGGGFGt9IJIJIJIt!It#It-It0Kt&Kt!Kt!KJKJKt!Ku,qJIJIt!It!It#It2Kt'Kt#Kt$Kt!Kt!KJKJKJKKJKJKKJKJKJKKJKKJKKKKKKKKLKKKKLKKLKLLLMt$@KKJ?KKJKJKKJKKJWKJKZt7IIHIJIIt!It$Kt!Kt!Kt!Kt!Kt!It!IIHHt%NMKOJIJIJI>It!IJIt2Vt#It!It!KKt,FFGGtCDt#>t(Vt#Ut!ItKLMMNOJ@KJKJKJKJK>KKt!KKt!KKt!KKt!KJKJKJKJWJKJKJKLt9IHIIIHJIIt!Kt+.t2NIJI=JIIJIIJIJIIUJIIJIIHIHHHHGHGGGFGt9IJIt!IJIt$It&It=Kt#Kt!KJKt!Kt!Ku,qJIt!It!It!It(It#Kt+Kt$Kt$Kt!Kt#KJKt!KJKJKKJKKJKJKJKKJKKJKKKKKKKKKKLKKKLKLKKLLLLt&BKJK?JKKJKJKKJKKVKKYt8IIIIIJIt(Kt!KJKt!Kt&IJIHFt!NLLLNJIJIJI>JIJIJIJIt/Vt'It!Kt/FGGFtCDt#>t(Vt#Vt#IJItHMNOOt%BKJKJKJKJK>KJKJKJKJKJKJKJKJKJKt!KJWJKJKJKKt6IIIIIIIIJIt/.t1OII>IIJIIJIJIIJUIJIJIIIIHHHHHGGGGGFGt:IJIt!It!It&It,It/Kt%Kt#Kt!Kt!Kt!Ku,qJIt!It#It$It/Kt&Kt$Kt#Kt#Kt!KJKJKt!KKJKJKKJKJKKJKKJKKKKKKKKKKKKLKKKLKLKLKLLt(CKKJ?KJKKJKKJKJWKJKXt8IIIIJIt'KJKt!Kt!Kt#Kt#IJIIIJKMKNJIJIt!=JIJIJIt!IJIt+Vt=HFFFtCDt#>t(Vt#XIJIJIJItGNNONt(DJKJKJKJKJ?JKJKJKJKJKJKJKJKJKJKJKVKt!KJKt4IJIIIIIIIJIt0<<t.PIJI=JIJIIJIIJIUJIIKIJIIIHHHGHGGGFGGFt:It!It!It$It+It8Kt$Kt!Kt#Kt!Ku,qJIt#It$It4Kt&Kt#Kt#Kt!Kt!KJKJKJKJKJKJKKJKKJKKJKKKKJKKKKKKLKKKLKLKKLLKLKt*EJK?KJKJKKJKKJKWJKKVt8IIIt!It$Kt!Kt!KJKt!Kt$KJIt$KKMJIJIt!=JIJIt!IJIJIJIt)Vt@EFEtCDt#>t(Vt#YJIJIIIItGOONMt+EKKt!KKJK>KJKJKJKJKt!KKt!KJKJKJKVKJKt5IIIIIIJIIt!It1.t,RIIJ=IJIIJIIJIJIUIt%IIHIGHGHGGFGFGFt:It#It$It'It0It'Kt)Kt!Kt#Kt!KJu,qJIt$It%It-Kt'Kt#Kt$Kt!Kt!Kt!KJKJKJKJKJKKJKJKKKJKKJKKKKKKKKKKLKKKLKLKLKLLt,FJKK>KKJKKJKJKKJWKJKUt8IIJIt%KJKt!KJKt!KJKt$Kt#KJLJIJIt!=JIt!IJIJIJIt!IJIt%VtCFEEtCDt#>t(Vt#[JIIIHIItGPOPt.IHKJKJKJKJ?JKJKJKJKJKJKJKJKJKt!KVKt4IJIIIIIJIIJIt3.t*SIJI=JIIJIJIIJIIVIIJKKJIIIIHGHGGGFGFGFFt;It#It(It)It8Kt$Kt$Kt!KJu,qt!It$It5Kt%Kt$Kt!Kt#KJKt!KJKJKJKJKJKKJKJKKKJKKKKJKKKKKLKKKKLKKLKLLKLt.GKJK?JKKJKKJKJKKWJKJTt8IJIt$Kt!KJKJKJKt!KJKt#KJKJKJIt!IJ=JIJIt!IJIt!IJIJIJIt!VtFGEDtCDt#>t(Vt#_IIHIHHItGQOOt1It!KJKJKK>JKKt!KJKJKJKJKJKJKJKJVt3IIJIIIIIJIJIt4.t(TJIJ=IIJIJIIJIIJUIJILKKJIIIHHGHGFGGFFFFFt<It&It*It,It+Kt'Kt$Kt#KJu,qt!It&It/Kt%Kt%Kt!Kt#Kt!Kt!KJKJKJKJKJKJKKJKKJKKJKKKKKKKKKKKKLKKLKKLKLKLt0HKKJ?KJKKJKKJKKJWKJKRt7It&KJKJKJKJKJKt!KJKt!KJKJIt!IJ=JIt!IJIt!IJIJIJIt!IJUtICCtCDt#>t(Vt#aJHHHGGtGNOOMt5KJKJKJKJ?JKJKJKJKJKJKt!KJKt#Vt1IIIIIIJIIJIt6.t&VIJI=JIIJIIJIIJIUJIILLKKt!IHHGHGGFGFFFEFFt?It(It,It7Kt%Kt$KJu,qt#It*It!Kt)Kt%Kt#Kt#Kt!Kt!Kt!KJKJKJKJKJKJKKJKKJKKKJKKKKKKKKLKKKLKKLKLKLKt4KK>KKJKKJKKJKKVKKQt9It!KJKJKJKKJKJKJKt!KJKt!KIt!IJ=t!IJIJIJIt!IJIJIt!IJUJItIDBtCDt#>t(Vt#eIHHFGFtGOPPt7KKJKJKJKJ?JKJKJKJKJKJKJKt&Vt.IIJIIIIIIJIt8.t$QPII>IIJIIJIIJIIVIIJLLLKKt!HHHGGGGFFFFFEFEtEIt)It.It)Kt)Kt$Kt!u,qt$It2Kt&Kt#Kt$Kt!Kt!Kt!KJKJKt!KKJKJKJKKJKKJKKKKJKKKKKLKKKLKKLKKLKLKt4KKJK?JKKJKKJKKJWKJKPt;KJKJKKJKKJKJKJKJKt!KJIJIJ=t!IJIJIt!IJIt!IIt!IVIJIJItIFDFtBDt#>t(Vt#jHHGEFEtGQPNt:LLJKJKJKJ?JKt!KKt!KJKt(Vt,IIJHJIIIIIt:.t!QQIJI=JIIJIIJIIJUIJILMLLLKKIHGHGFGFFFFEEFEEtLIt)It:Kt%Kt!u,qt'It)Kt)Kt#Kt$Kt!Kt#KJKt!KJKt!KJKJKKJKJKKJKKKJKKKKKKJLKKKKLKKLKLKLKKt6MJKJ?KKJKJKKJKKVKKJOt:KKKJKKKKJKJKJKKt!KJIJIJ=t!IJIt!IJIJIJIt!IJIVIJIt!IJItIBDtBDt#>t(Vt#oIGEEDDtGRSt>OJKJKJKJ?JKJKJKJKt+Vt*IIIIIIIIIt<.RQJII>IIJIIJIJIIUJIJKMLMLMLKHHGGFFGFEFEFEDEEt>Kt&It,It*It0Kt'Kt#u,qt7Kt%Kt#Kt#Kt!Kt!Kt!KJKt!KJKJKJKJKKJKKJKKJKKKKKKKKKKKKLKLKLKLKKKt7MKKJ?KJKKJKJKKJKWJKKMt9KKKLJKKKKJKKJKJKJIJIJ>IJIt!IJIJIJIt!IJIJIVIt!IJIIItKCCtBDt#>t(Vt#u-iHFDBCCtGSRt@MNt!KKt!?Kt!KJKt-Vt(IIIIIIHIt>?IIJ=IJIIJIJIIJIUJIINMMMMMMOEFFGFFFFEEEEEDEDt;Kt1It*It<Kt$u,qt4Kt%Kt$Kt!Kt#Kt!Kt!KJKt!KJKJKJKJKJKKJKKJKKKJKKKKKKKKKKLKKLLKLKLt:OJKK>KKJKKJKKJKJWKJKLt8LKKLKKKJKKKJKJKIt!I>IJIt!IJIJIt!IJIJIJIVJIJIJIt!HItKEAtBDt#>t(Vt#u-rHEB@>DtGUPtCRJKJKJK>KJKt/Vt'IIJHIHHt>@IJI=JIJIIJIIJIIVIIJMMMMMMMNt!FFFFEFEFEDEDDDDt:Kt$Kt*It(It*It5Kt%u,qt0Kt&Kt$Kt#Kt#Kt!Kt!KJKt!KJKJKJKJKJKJKKJKKJKKJKKKKKKKKKKLKKLLKLLKt<PKKJ?KJKJKKJKKJKWJKJKt7LLKLKKKKKKKJKIJIt!=JIt!IJIt!IJIJIJIt!UJIJIJIPFIIHHtL<tBDt#>t(Vt#u-~GE@;4tGPUtFSJKJKJK>Kt1Vt&IIIHHHt=AJIJ=IJIIJIIJIJIUJIIMMLMMMNMt$FFFEEFEDEDDCDCt:Kt!Kt2It'It+It,Kt(u,qt,Kt'Kt%Kt#Kt#Kt!Kt!Kt!KJKJKt!KJKJKKJKJKJKKJKKKKJKKKKKKKKKKLKLLLLKt>RJKK>KKJKJKKJKKJWKJKIt6MLLKKLKKKKKIt!IJ=t!IJIt!IJIJIJIt!IJUJIJIt!Nt!HHHIHItK<t:u-q]UT9<BFu-<t#>t(Vt#u./HE@9'tGSRtHTKJKJKJ>t2Vt%IHHFt=CIJI=JIIJIIJIJIIVIIJLMLMMMMMt&FFEEEEDDDCCCCt:KJKt#Kt+It(It&It=u,qt)Kt'Kt&Kt#Kt#Kt!Kt!Kt!KJKt!KJKJKJKJKJKKJKJKKJKKKJKKKKKKKKKKKLKLLLLt@SKJK?JKKJKKJKJKWJKKHt5LMLKLKKKLJKt!IJ=t!IJIJIt!IJIt!IJIJUJIt!IJMt%HHHHHtK<t2u-q]WZOKKOYW]u/Pu.k+<Cu-<t#>t(Vt#u.?IGD?;CC@1tCUPtJUKJKt#>t2Vt$IHGGt<DIIJ=IJIJIIJIIJUIJIMLMLMLMMt(FEEEEDCDCBBBt9KJKJKt$Kt&It'It'It'It8u,qt&Kt(Kt%Kt#Kt$Kt!Kt!Kt!Kt!KJKJKJKt!KKJKJKJKKJKKJKKJKKKKKKKKKKKKLKLLMtBTKKJ?KJKKJKKJKKVKJKGt2KLLLKLKLKKLt!IJI>JIJIt!IJIt!IJIJIJUt!IJIJLt'HHHHHtL<t)u-q]WZOKKOYX[u/Pt(#1;Cu-<t#>t(Vt#u.Qt!IGBBA@?EGGD@0t=[tLQMMt%>t1Vt%GHIGt9EIJI>IIJIIJIIJIUJIIMMMLLLLMt*FDEECDCBBAAt9KKJKJKt0It%It'It'It4u,qt%Kt&Kt&Kt#Kt$Kt!Kt!Kt!Kt!KJKt!KJKJKJKJKJKKJKJKKJKKKJKKKKKJKKKKLKKLKLLKtAUKJK?JKKJKKJKKJKWJKKEt0LKLLLKLKLKKt$=JIt!IJIJIt!IJIJIJVIJIJIKt+HGHHItK<J_TSU]bQPZW]u/Pt028=Du-<t#>t(Vt#u.dKMPQG>ABCEFEB?>EGGE?/t7[tLPMMKt#>t4Vt$HHHGt7GIIJ=IJIIJIIJIIJUIJIONNKKLLt,EEDDCBBA@@t9KKKJKt!Kt*It'It%It&It)It/u,qt$Kt&Kt%Kt$Kt#Kt!Kt#KJKt!Kt!KJKJKt!KKJKJKJKJKKJKKJKKJKKKKKJKKKKKKLKKLKKLtBWJKJ?KJKKJKKJKKJWKJKDt.LLLKLLKLKLt%>It!IJIJIt!IJIt!IVIJIJIt.HHHHHtKSUYVX_mu/Pt6=<@Eu-<t#>t(Vt#u.tMPVgJ2@EFGGE>?BEFFD><DGGE?.t1[tKMMMLLt#>t5Vt%GGGt5HIJI=JIIJIIJIIJIUJIJMONOJIKt.EDCCBB@?>t9LKKJKt#Kt'It&It%It%It'It)It+u,qt#Kt%Kt&Kt#Kt#Kt!Kt#Kt!Kt!KJKt!KJKJKJKJKJKJKKJKJKKJKKKJKKKJKKKKKKKKKKKLKKKKtBXKJK?JKJKKJKKJKKVKKJCt,LLLLKLLKKLt$>t#IJIt!IJIt!IJIVIJIt!IIt/GHHGtKi`XVX_iu/Pt7;AFu-<t#>t(Vt#u/%MPUYt(1?EFHGD<?CFFDA;BFGE?-t*[tLNMMLKt!>t8Vt$GHFt3IJII>IIJIIJIIJIJUIJINMONt3DDBBAA>:t9LLJKKt0It$It%It%It'It)It(u,qt!Kt%Kt%Kt#Kt$Kt!Kt!Kt!Kt!KJKt!KJKt!KKt!KKJKJKJKKJKKJKKJKKKJKKKKKKKKKKKKKKKKJKt?MMPMKKJ?KJKKJKJKKJKWJKKAt*LLLLLLKLLt%>t%IJIJIt!IJIJUt!IJIHt1HHHGItJu..kRPUZbit7ACGu-<t#>t(Vt#u/0LPRRt//?EGGGB;ADEEA;ABBA@8t$[tLOMMMIt!>t9Vt%FEt1KIIJ=IJIIJIJIIJIUJIINMNNt5DBBAA@AFGIIJIJIt#It'It#KJKKKt!Kt,It%It$It%It$It'It)It&u,qt!Kt$Kt%Kt#Kt#Kt!Kt#Kt!Kt!KJKt!KJKJKJKJKJKJKJKJKKJKKJKKJKKKJKKKKKJKKKKKKKKKKKJKt>NLMNLLJKK>KKJKKJKJKKVKKJAt)LMLLKLLKLt$>t'IJIt!IJIJVIJIJIGt4GHGHtGu.-[Ugu/23GOV[at7DFHu-<t#>t(Vt#u/8LOSt7.?EFGE@:;;;<=DEGItLMNMMKt!=t*V>t0Vt$FEt0KJII>IIJIJIIJIIVIIJMMMNt7CAAABBEGHHIIIJIJIJIt$It'KJKJKt,It$It$It$It%It$It'It'It%u,qJKt$Kt%Kt!Kt$Kt!Kt!Kt!Kt!Kt!KJKJKt!KJKJKJKJKKJKJKJKKJKKJKKKJKKKJKKKKKKKKJKKKKKJKt=NMMLLLKKKKJ?KJKJKKJKKJWJKK?t&LKLLLLLLLt%>t)IJIt!IVIJIJIFt6HHGGtDu..^^u/2t$AGNRUVQt6FGIu-<t#>t(Vt#u/=LNOt>)7259<ABB:tLONMNIJI>It(Vt#>t/Vt%FEt-MIIJ=JIIJIIJIJIUJIIMMMMt9A@ABCEFHHHIIIIIJIJIt!It#It$Kt!Kt+It%It#It$It#It%It$It'It&It$u,qJKt$Kt$Kt!Kt#Kt#Kt!Kt!Kt!KJKt!KJKJKJKt!KKJKJKJKJKKJKJKKJKKKJKKKJKKKKKJKKKKKKJKKJKt<PMLLKLKKKKJK?JKKJKJKKJKKVKKJ>t$LLLLLKLLLt$>t+It!IJUJIt!Dt9GGHHt@u..^^u/2t'GIMPRSRt6GIIu-<t#>t(Vt#u/AKMMt@u.x/7<?BBCGD5tIPONLII>JIJIt%Vt%>t0Vt$FEt+NJII>IIJIIJIJIIJUIJLLMMt;<@CDEFGHHHIIIIIJIIJIt!It#It!Kt-It$It$It!It$It#It%It$It&It&It#u,qJKt#Kt$Kt!Kt#Kt!Kt#KJKt#KJKt!KJKJKJKJKJKJKJKJKKJKJKKJKKJKKJKKKJKKKKJKKKKJKKKKJKJKt;UMKKJKKKKt!KKJ?KJKKJKKJKJKWJKK<t!MLLLKLLKLt$>t-IJUt!IJIHFt9HGGHt<u..^^u/2t-MOQQRt6HIIu-<t#>t(Vt#u/DKKLt@,27<@BEGJKI?u-WtFOOONIIJ=IJIt!It#Vt'>t/Vt$FEt)PIIJ=IJIJIIJIIJIUJIINMMt;EBBDDFFGGHIHIIIIIIIJIJIJIt#It.It$It#It#It#It#It#It%It$It%It%It#u,qJKt#Kt#Kt!Kt#Kt!Kt#KJKt!Kt!KJKJKt!KJKJKJKJKJKJKKJKJKKJKKJKKJKKKJKKKJKKKKJKKKJKKJKKt;hJDHIt#Kt!Kt!KK>KKJKKJKKJKJWKJK;OLKLKLLLt$>t/VIJIJIIIHGt:FGGt9u..^^u/2t/LNNPQQt6IIJu-<t#>t(Vt#u/EKKKt@379>@DFJOWeJu.G;;u-WtCQPOMII=IIJIJIt!IVt*>t/Vt$At'QIJI=JIJIIJIIJIIVIIJLMMt;GEDEDEFGGHGIHHIIIIIIJIIJIJIt!It'It%It#It$It!It#It#It#It#It$It$It%It%It!u,qJKt!Kt#Kt#Kt!Kt!Kt#KJKt!KJKt!KJKt!KJKJKJKJKJKKJKJKKJKJKKJKKJKKKJKKKJKKKJKKKKJKKJKJKt!Kt#It3ht#GHIIt#Kt#KJK?JKKJKKJKKJKWJKJFIJKKLLt$>t/VJIJIJIIIHHIt9HFFt6u..^^u/2t2LNOPPQt6IJIu-<t#>t(Vt#u/FKJKt@8:<?AEHLR]t%u.G;;u-Wt?OQPPIII<JIIIJIJIJVIt*>t/Vt$At%RJIJ=IJIIJIIJIIJUIJILLMt;HGFEFEFGFHGHHIHIHIIIIIJIIJIIt!It!It%It#It$It!It#It!It#It#It#It#It$It#It%It$It!u,qJKt!Kt#Kt!Kt!Kt!Kt#KJKt!KJKt!KJKt!KKt!KJKJKKJKJKJKKJKJKKJKKJKKKJKKJKKKKJKKKJKKKJKJKJKt&It0ht&HIIIt&KJKJ?KJKKJKKJKKJWJKHIJKJLt$>t.Vt$IJIIIIHIHt:GFGt2u.2ju/2t7POPPQt7IJu-<t#>t(Vt#u/GJKtA;<>ACEILPRt(u.D2u-Wt=SRPMII=HIIJIIIJIVIt!It*>t.Vt$FEt#SIJ=JIIJIIJIIJIUJIJKLLt;HHGGFGFGFHGHHHHIHIHIIIIIIJIIJIJIJIt#It!It$It!It#It!It!It!It#It!It$It!It$It#It%It$IJu,qKt#Kt!Kt!Kt#KJKt#KJKt!KJKt!KJKJKJKt!KKt!KKJKJKJKKJKKJKJKKKJKKJKKJKKKJKKKJKKKJKKJKJKt!Kt#IJIt.ht(IHJIt%KJKJK?JKJKKJKKJKVKt!IJKt$>t/Vt%IJIJHIIHIIt:EEt/u.2ju/2t:OOPQQt7IJu-<t#>t(Vt#u/HtC<?@BCFILPt+u.G;;u-Wt:WTQIH=IHIIIIIJIIUt!IJIt*>t/Vt$AJSt!I>IJIIJIIJIJUIJIKKLt;IHHGHFGGGHGHHHHIHHIHIIIIIIIIIJIJIIt!It!It!It!It#IJIt#It!It!It!It#It!It#It#It#It#It$It$IJu,qKt!Kt#Kt!Kt!Kt!Kt!KJKt!KJKt!KJKJKJKt!KKJKJKJKJKJKKJKKJKKJKKJKKJKKJKKKJKKKJKKJKKJKKJKJKt'IIt,ht*IIJIt%KJKK>KKJKKJKJKJKVt(>t0Vt&IJIIIIHIHt:FDt,u.2ju/2t=NOPQRt7IJu-<t#>t(Vt#u/HtBEAAACEFHJMt.u.D2u-Wt7SVWHII<IIIHIIIIIUJIIIJIt,>t.Vt(>IJIJIJIIJIIVIIKKKt;IIHHHGHGHGHHHHHIHHHIHIIHIIIIIJIIIJIJIJIt!IJIt!It!It!It!It!IJIt#It!It!It!It#It#It#It#It$It#IJu,qKt!Kt!Kt!Kt!Kt!Kt!KJKt!KJKt!KJKJKJKt!KKJKJKJKJKJKKJKKJKKJKKJKKJKKJKKKJKKKJKKJKKJKKJKJKJKt%IJHt+ht,IJIt%KJKKJ?JKKJKJKKt#Vt&>t2Vt&IJIIIHIHIt:DFt(u.Au/2tBRPPPNt6IJu-<t#>t(Vt#u/HtBDBBCCEFHIKt1u.D2u-Wt4ZVRIH=IHIIHIIIIIUIIIIIIt->t.Vt&>t#IIJIJIIJUJIIKKt;IIIHHHHHHHHHHIHIHHHIHHIHIIIHIIJIIIIJIJIJIJIt!IJIt!IJIt!IJIt#IJIt!It!It#It!It#It!It#It#It#It#IJu,qKt!Kt!Kt!Kt!KJKt!Kt!KJKJKt!KJKJKJKt!KKJKJKJKJKJKKJKKJKKJKKJKKJKKJKKJKKKJKKKJKKJKKJKKt!KJKt$IJIHt)ht.It'KKJKK>KKJKJKt%Vt#>t4Vt(IIIHIHHt:FDt%d^iu/2tCPQPOPt6IJu-<t#>t(Vt#u/HtBCCCCDEFGIt4u.G;;u-Wt0UXYHII<IIHIIIHIIUIIHHHIt0>t.Vt#>t%IJIJIIVIIt?IIHIHHHHIHHIIHIIIHHHHHIHHIIIIHJIIIIIJIJIIt!IIt!IJIt!IJIt!IJIt!It!It!It!It!It!It#It!It#It!It$It!IJu,qKt!Kt!KJKt!Kt!Kt!KJKt!KJKJKJKJKJKt!KKJKJKJKJKJKKJKKJKKJKJKKKJKKJKKJKKKJKKKJKKJKKJKKJKJKt!Kt$IIIHt'ht1It#KJKJKKJK?JKJKt'VJ>t6Vt!Kt$IIIHIHHIt:@t!eUQX[do]tBPPPPPt6IJu-<t#>t(Vt#u/HtBCCDCDEFGHt7u.D2u-Wt.[YTIH=IHIIHIIHIUIIHGHHIt1>t.VJ>t'IJIJUIJIIt>IIHHHIHIHIHIJIJIHHHHHHHHIIHIIHIIJIIIIJIIJIJIJIJIJIJIt!IJIt!IJIt!IJIt!It!It!It!It#It!It#It!It#It!IJu,qKJKt#KJKt!KJKt!KJKt!KJKJKJKt!KKt!KKt!KKJKJKJKKJKKJKJKKJKKKJKKJKKJKKKJKKKJKKJKKJKKJKJKJKJKt%IIIGt%ht7KJKKJKKJ?JKtBWJKt$IIIIHIGHt:[VU^SONT[a]tBNPPQQt6IJu-<t#>t(Vt#u/HtBCCDCEDFGHt:u.D2u-Wt+d`IHI=HIIHIIHIITIIFFHHt3>t8IJUJIIIIt?GHIHHIIHIIJIJKLFGHGHHIHHIHIIHIIIIIIJIIJIIJIJIJIIt!IJIJIJIt!IJIt!IJIt!It!It!It!It!It!It#It!It#It!IJu,qKJKt!Kt!KJKt!KJKt!KJKJKt!KKt!KJKJKJKJKKJKJKJKKJKKJKJKKJKKJKKKJKKJKKKJKKKJKKJKKJKKJKKJKJKJKJKt$IIHFt!YXt8KJKKKKJKJ?t7VJ>t(KJWJKKt!IIIIHHHHHt8i_^Xht!>MUYYtCRQQRt6IJu-<t#>t(Vt#u/HtBCCCDDEEFt=u.G;;u-Wt'Y_WII<IIHIIHIIHUIHIDEGt6>t7UJIJHHt?HHIHHIIIIIIt#Kt!FGHHHHHIHHIIHIIIIIIIIJIIIJIJIIJIJIJIJIt!IJIJIt!IJIt!It!IJIt!It!It!It!It#It!It!It#Iu,qKJKt!KJKt!KJKt!KJKJKJKt!KJKJKJKJKJKJKKJKJKJKKJKJKKJKKJKKJKKKJKKJKKJKKKJKKKJKKJKKJKKJKKJKJKJKKt%IGDYXt8Kt!KKKKKKJ>t6Vt!>t&Kt!KWJKKKIJIIIHHHGGt6g[b]et$GMQVWtCQQRRt6IJu-<t#>t(Vt#u/HtBBCCDDEEGt@u.D2u-Wt%dfIHI=HIIHIIHIITIIDDDt8>t6VJIGHt?IHHIHIIHJIIt'HHGHHHHIHHIIHIIHIIIIJIIIIJIJIIJIJIJIJIJIJIJIt!IJIt!IJIt!IJIt!It!It!It!It!It!It#It!Iu,qKJKt!KJKt!KJKJKJKt!KJKJKJKJKJKJKJKJKJKKJKJKKJKJKKJKKJKKJKKJKKKJKKJKKKJKKKJKKJKKJKKJKKJKKJKKJKKKJKJKKMTt9Kt!KKKKLt#>t4Vt$>t$KJKJKKWKKKJIJIHHHHGGHt3g[a[gt'MPSSOtBORRSt7Iu-<t#>t(Vt#u/HtAFDDCDDDDtDu.2-0t!n^II<IIHIIHIIHUIHIACFt9>t4Vt#Dt?IHIHHIIIIIJIt(HHHGIHHHHIHIHIIIIIIIIIIJIIJIIJIIJIJIJIJIt!IIt!IJIt!IJIt!IJIt!It!It!IJIt#IJIt#It!Iu,qKJKt!KJKJKJKt!KJKJKJKJKJKt!KKJKJKJKJKJKKJKJKKJKJKKJKKJKKKJKKKJKKJKKKJKKKJKKJKKJKKJKKJKKKKJKKKKKKKLLMOt;KJKKKKKKt#>t1Vt'>JKt!KJKKKKWKLt!IIIHHGHFFt1e[c[gt)MPQSQtCTTTt7Gu-<t#>t(Vt#u/IIt@EDCDDDDEtC9*3:GQ_IH=IHIIHIIHIITIIBACt<>t1Vt#Dt?IHIHIHIIIJIJIt)HHHHHHHHHIIHIIHIIIIIIJIIIIJIIJIJIJIJIJIIt!IJIJIJIt!IJIt!IJIt!IJIt!It!It!It!It!It!Iu,qKJKJKJKt!KJKJKJKt!KJKJKJKJKJKJKKJKJKJKKJKJKJKKJKKJKKJKKJKKKJKKKJKKJKKKKJKKJKKJKKJKKJKKKKJLJLKKKLLLMMt<KJKKKKKKt$>t/Vt(>KJKJKKJKKLWKLKJIIIHHHFGFGt.cY_bit,QRRStCSSQOt3Pt!>u-<t#>t(Vt#u/JVt!<t=DDCDCDDGtC759?ISIHI=HIIHIIHIITIIH<>t>>t/Vt#Dt?IHIHIHIIIIt!It+HHHHHHHHIHIHIIHIIIIIIJIIIJIIJIJIIJIJIJIJIJIJIJIJIt!IJIt!IJIt!IJIt!IJIt!It!It!It!Iu,qKJKJKJKt!KJKJKJKJKJKJKJKJKJKJKJKJKKJKJKKJKJKKJKKJKKJKKJKKKJKKKJKKJKKKJKKKJKKJKKJKKJKKKKJLJLKKLLLLLMt>KKKKKKKt%>t-Vt)K>KJKKKKKKLKWLKLIIHIGHGFFDt,cX]]Ybt-OQRQOtBSQQQt)IKJKKKKKKt$>u-<t#>t(Vt#u/JVt$IIIIIHIIEt3CDCDCCCtD8:=AGKIH=IIHIIHIIHIUHI??Bt?>t-Vt$Dt>IHIHHIIIHIt0HHGHIHHHHIIHIIHIIIIJIIIIJIIJIIJIIJIJIJIJIJIJIJIJIt!IJIJIt!IJIt!IJIt!It!IJIt!It!Iu,qKJKJKJKJKJKt!KKt!KJKJKJKJKKJKJKJKJKKJKJKKJKKJKKJKKJKKJKKJKKKJKKKJKKKJKKKJKKJKKJKKJKKKKJKKLKKLLLLMLt@KKLKKKt$>t,Vt)KJKJ?JKKKKLKLKKXLKJIIHHHGFFEEt)bY]]Ybt0SRRQtBTPPRt!BKKKKKKJKKKKKKKKJ>t!Fu-<t#>t(Vt#u/FNt!VJIIIIHIIIIHIIIHINt,BDCCDCDtCB>>@BFIHI=HIIHIIHIITII?=@tB>t,Vt$Dt<HIHIHIHIIIt2GHHHHHIHHIHIIIHIIIIJIIIIJIIJIIJIIJIJIJIJIJIJIJIJIJIt!IJIJIt!IJIt!IJIt!It!It!IJIu,qKJKJKJKJKJKJKJKJKJKJKJKJKJKJKKJKJKJKKJKKJKJKKJKKJKKKJKKJKKKJKKKJKKKJKKKJKKJKKJKKJKKKJKKKKKLKLLMLMtBKMKLt#>t-Vt$It!Kt!KKJK?KKKKKLKLKLWLKLIIHIGHFFDAt'bY]]Xct2PRSStAQOOKKKKKKKKKJK?KKKKKKKKt$Fu-<t#>t(Vt#u/FNt$IIIIHIIITIIIHIIIIHIITt'ACDCCCFtC?@@ACEII<IIHIIHIIHUIHI79t=IKt%>t-Vt#Dt:HIHIHIHIHt4HIHHHHHHIHIHIIIHIIIIJIIIIJIIJIIJIJIIJIJIJIJIJIJIJIJIJIt!IJIJIt!IJIt!IJIt!It!IJIu,qKJKJKJKJKJKJKJKJKJKJKKJKJKJKJKJKKJKJKKJKKJKJKKJKKKJKKKJKKJKKKKJKKJKKKKJKKJKKJKKJKKJKKKKKKKKLLLMNtDNLJKJ>t-Vt$It$KJKLJKK?KKLKLKLKLKXLKLHIHHHHFDBBt%ib_Yct5TTVt>VKKKKKKKKK?JLJKKKKKKKKKKKKt$Fu-<t#>t(Vt#u/FNt$IIIIHIIHIIIIHIIUHIIIHIIIIRRJ>DDDC@tCEAABABIHI=HIIHIIHIITII<;?t<IJIKKt$>t-VJIJEt8HIHIHIHIHt6HHHHHHHIHIHIIHIIIIIIJIIIIJIIJIIJIJIIJIJIJIJIJIJIJIJIJIJIJIt!IJIt!IJIt!IJIt!IJIu,qKKt!KKt!KKt!KKJKJKJKJKJKJKJKKJKJKKJKJKKJKKJKKJKKJKKKJKKKJKKKJKKKJKKKKJKKJKKJKKJKKJKKJKKKKLKKLMMMtDOKt!?t-Vt$It%KJKLLKKK?KLKLKLLKLKXLKJIIIIHGEA:t#g[b]et7QSTPt9RKKKKKKKK?KKKKJKKKKKKKKKKKKKKKt$Fu-<t#>t(Vt#u/FNt#IJIIHIIIHIIIHIIIHIIIITIIIHIIIIIGFD>tCBBBBBDII<IIIHIIHIITIIH19t<IIJIIJNt$>t-UJIJFt6HIHHIHIIHt8HHHHHHHHIHIIHIIIIIIIJIIIIJIIJIIJIJIIJIJIJIJIIt!IIt!IJIJIJIt!IJIJIJIt!IJIt!IJIu,qKKt!KKJKJKJKJKJKJKJKKJKJKJKJKKJKJKKJKKJKKJKKJKKJKKJKKKJKKKJKKKKJKKKJKKKJKKKJKJKKJKKJKKKKKKKLLLMMtCOJKJ>Kt,Vt#It(KKLLLKLK?LLKLKLKLLKXKLIt#IIHD?5hZa[gt:VTTt5NKKKKKKK?KKKKKKJKKKKKKKKKKKKKKKKKJKt#Fu-<t#>t(Vt#u/FNt#IJIHIIIHIIIHIIIHIIIHIIIIHIUIIHIIII?@tBABBBAIHI=HIIHIIHIIUHI9-t<IIJIIt$Nt#>t+IJUt!IGt4HIHHIHHIIt:HGHHHHHIHIIHIIIIIIIIJIIIIJIIJIIJIIJIJIJIIJIJIJIJIJIJIt!IJIJIJIt!IJIJIJIt!IJIu,qKKJKJKJKJKJKJKJKKJKJKJKJKKJKJKKJKJKKJKKJKKJKKJKKKJKKJKKKKJKKKJKKKKJKKKJKKKJKKJKJKKJKKJKKKKKLKLMLLtANKt!?t!Kt)Vt$It*KLLMMLK@KLKLKLLKLKXLKLIKKLLLJIJ[Yft<RUWt1KKJKKKKK?KKKKKKJKKKKKKKKKKKKKKKKKKKKKJKt#Fu-<t#>t(Vt#u/FNt#IIJHIIHIIIIHIIHIIIIHIIHIIIIHIIUIHIIIIH;t>ECCBCEHI=HIIHIIHIITIIH7-t;IJIIIt&Nt$>t(IJIJVIIJHt2HIHHHIHHt=FHHGIHHIIHIIIIIIIIIIIJIIIJIIJIIJIIJIJIJIIJIJIJIJIJIJIJIJIJIJIt!IJIJIt!IJIJIu,qKKJKJKJKJKJKKJKJKJKJKJKKJKKJKJKJKKJKKJKKJKKJKKJKKKJKKKJKKKKJKKKKJKKKKJKKKKJKJKJKKJKJKJKKKKKKLLLLKLt?Nt!K>JKt!Kt'Vt$It,LMMOLKL?LLKLKLLKLKXKLKLMNPPOQQat?WURt-HJKKKKK?KKKKKKJLJKKKKKKKKKKKKKKKKKKKKKKKJKVt!>u-<t#>t(Vt#u/JVt!>IIJHIIHIIIHIIIHIIHIIIIHIIHIIIIHIIIUHIIIIH?t;CCCBCII<IIHIIHIIHIUHIF@95t:IIIIt(Nt$>t&It!IJIVIJIIt0HHIHHIHHt>GGHHHIHIHIIIIHIIJIIIIIIJIIJIIJIIJIIJIIJIJIJIJIJIIt!IIt!IJIJIJIJIJIt!IJIJIJIu,qKKJKJKJKJKJKKJKJKJKKJKJKKJKJKKJKKJKJKKJKKKJKKJKKJKKKKJKKKJKKKKKJKKKKJKKKKJKKJKJKJKJKJKJKKKKKKLKLLLKt=MJKJ>Kt!Kt!Kt%Vt$It.MNNPLKL?LKLLKLKLKLXKLLOQTWRXtARVVt*EKJKKKK?KKKKKJLJKKKKKKKKKKKKKKKKKKKWKKKKKKJKKt#>u-<t#>t(Vt#u/JVt#IIIIIIHII<IIIHIIIHIIHIIIIHIIIHIIIHIIIUHIIIIIBt8ACCAIHI=HIIHIIHIITIIHKGE;*t8IIIJIt)Nt$>t%IJIJIIJVIJIt/HHIHHIHHt?GGHHIHIHIIHIIIIIIIIJIIIIJIIIJIIJIIJIJIIJIJIJIIJIJIJIJIJIJIJIJIt!IIt!IJIJIJIu,rJKJKJKJKKJKJKJKKJKJKJKKJKJKKJKKJKJKKJKKJKKKJKKKJKKJKKKKJKKKKJKKKKKKJKKKKJKKJKKt!KJKt!KKJKJKKKKLKLLKLt;Mt#?t!Kt!Kt!Kt#Vt$It0NOPPKL@KLKLKLLKLKXKLKPTYdtDZZt'BKJKKK?KKKKKJLJKKKKKKKKKKKKKKKKWKKKKKJLJLJLJLJKKFJHGu-<t#>t(Vt#u/MNKLLIIIIIIHIIHIIHIII<IIIHIIHIIIIHIIIHIIIIHIIIUHIIIIFt4EDCDDII<IIHIIHIIIHUIHMNOVJ'50t5IIJIIt+Nt$>t#IJIJIJIJIVIJIKt,HHHHIHIHt?HHHHIHIHIIHIIIIIIIIIIIIJIIIJIIJIIIJIJIIJIJIIJIJIJIJIJIIt!IIt!IJIJIJIJIJIJIJIu,rJKJKJKJKKJKJKJKKJKKJKJKJKKJKKJKKJKKJKKJKKJKKJKKKJKKKJKKKKKJKKKKKJKKKKKKJKKKJKJKt!Kt!KJKt!KJKKKLKKLLKLt9LJKJ>JKt!Kt!Kt!KJVt#It3ORTLKL?LLKLKLKLKLXKLKVXZTtCTWSt#?KJKKK?KKKKKKJKKKKKKKKKKKKKKKWKKJLJLJLJKKFDt'SLt!Iu-<t#>t(Vt#u/MKKKKJIJIIHIIIKIIHIIHIIHII=IHIIHIIIIHIIIHIIIIHIIIUIHIIIt2CDDBIII=HIIHIIHIITIILNOSt#04(t4IIIIt-LLt#>JIJIJIJIJIJIVIJILt*HHHHHIIHt?IIHHHIHIHIIIIHIIIIJIIIIIIJIIIIJIIJIIJIIJIJIIJIJIIJIJIJIJIJIJIJIJIJIJIJIJIJIJIu,rJKJKJKKJKJKKJKJKJKKJKKJKJKKJKKJKJKKJKKKJKKJKKKJKKKJKKKKKJKKKKJKKKKKKKKJKKKKJKJKt$Kt!Kt#KILKKKLKLKLKKt6KKt!?t#Kt!Kt!Kt!Wt#It5SSSLKL?LKLKLLKLKLWLLRVXYtD]XCDJKKK?KKKKKJKKKKKKKKKKKKKKJXJLJKKKKKKIJGt,NMKt!u-<t#>t(Vt#u/KJKKt#IIIIIIHGBt$RIIHIIHIIIH=IIHIIIIHIIIHIIIIHIIIUIHIIMt.FEDEEII=IIIHIIHIITIIHONNOt%'41t1IIIIt/LLt#=JIJIJIJIJIJIVIJIMt(HHHHHHHt?IJIIHIHIIHIIHIIIIIIIIIIIJIIIIIJIIJIIJIIJIIJIIJIJIIJIJIJIJIIJIJIJIJIJIJIJIJIt!IIu,rJKJKKJKJKJKKJKKJKJKJKKJKKJKKJKKJKKJKKJKKJKKKJKKKJKKKKJKKKKJKKKKKKKKJKKKKKKKKt$Kt$Kt'KKLKLKLKKLKt4Kt!K>JKt#Kt!Kt!KVJKJIt6PQSSKL?LLKLKLKLLKXKLKVWVStCZJKKKK?KKKJKKKKKKKKKKKKKKJXJKKKKKKLJKIt2NKKJu-<t#>t(Vt#u/HKt!KJIJIJHIIHFFt)LHIIHIIIH=IIHIIIHIIIIHIIIIIHIUIIHIIQt+EDDDJII=IIIHIIIHIUHILMONt'.0.t/IIIIt1LLJIJ=JIJIJIJIJIJIVIJINt&HHHHHHHt?IJIIIIIHIIHIIIIIIHJHJIIIIIIJIIIIJIIIJIIJIIJIIJIJIIJIJIIJIJIJIJIJIJIIt!IIt!IIt!IIu,rJKJKKJKJKKJKJKKJKKJKJKKJKKJKJKKJKKKJKKJKKKJKKJKKKKJKKKKJKKKKKKKKJKKKKKKKKKKKKJIt%Kt*LKLKLKKLLKt3Kt!>Kt!Kt#Kt!KJVKt;RTYLKL?LKLKLLKLKLXKLKYWXtAXJKKK?KKKKJKKKKKKKKKKJKKWKKKKKKKMKLt7LLJKu-<t#>t(Vt#u/Ft'IJIIHHHGt.EIHIIHII=IHIIIHIIIIHIIIIIHIUIIIISt)CDEGII=JIIIIHIIITIIHNNNt)2992t,IIIIt3LKJIJ=JIJIJIJIJIJIVIJIOt$HHHHHHHt@IIIIJHIIIIIHIIIIIIIIIIIIIJIIIIJIIIJIIIJIIJIIJIIJIJIIJIJIJIJIIJIJIJIJIJIJIJIIt!IIu,rJKJKKJKKJKJKJKKJKKJKKJKKJKKJKKJKKJKKJKKJKKKJKKKJKKKKJKKKKKKJKKKKKKKKKKKKKKKKt4LKKLKLKLKLt3K>t!Kt!Kt#KJKVt!Kt;TWXKLK@LKLKLLKLKLWLKTUURt>UKKKK?KKJKKKKKKKKKKJKKWKKKKKKKPNt<LKJKu-<t#>t(Vt#u/Ct(IIIIIHHt2@HIIHIII=HIIIHIIIIHIIIIIHUIIIIVt&FEDEIJI>IIIJIIHIIUHIKMNt,.//t+HIIt5KKJIJ=JIJIJIJIJIJIVIJIPt!HGHHHIHt@IIJIIIIIIIIIIIIHJHJHJIIIIIIIIJIIIJIIIJIIJIIIJIJIIJIIJIJIIJIJIJIJIIJIJIJIJIJIJIJIIu,rJKJKKJKKJKJKKJKKJKJKKJKKJKKJKKJKKJKKKJKKKJKKKJKKKJKKKKKKJKKKKKKKKKKKKKKKKKKt6LJLKLKLLKLt.IJKJ>Kt#Kt!Kt!KJVKt!Kt<VXYKLK@KLLKLKLKLLWLKUVWt;RKKKK?KJKKKKKKKKKKJKKKWKKKKKKXtAKKJKu-<t#>t(Vt#u/@t)IIJHIIt6:IIHIII=HIIHIIIIIHIIIIIHUIIIIZt#CEFFt!=JIJIIIIIIUIIHLLLt-//.t)IHIt8KJIJ=JIJIJIJIJIJIVIJIQGHHHGHtAIJIIIJIIIIIIIIIIIIIIIIIIIIJIIIIIJIIIJIIIJIIIJIIJIIJIJIIJIJIIJIJIJIIJIJIJIJIJIJIJIIu,rJKJKKJKKJKKJKKJKJKKJKKJKKJKKJKKKJKKJKKJKKKKJKKJKKKKKJKKKKKKKKKJLJKKLJLJLJLt9LLKKLLKLLt,It#?t!Kt#Kt!Kt!VKJKKt>X]VLK@LKLKLLKLKLWLKLVVRt8PKKKK?KJKKKKKKKKJKKKKWKKKKKK[tDKJKJu-=t#>t(Vt#u/=t#Kt%IJIIIt7@DGIIIHIII<IIIHIIIIIHIIIIITIIIJ]J@EFt!=t!IJIJIIIIUIIt!Lt/2992t&IHIt<IJ=JIJIJIJIJIJIVIJIKIHHHtBIIJIIIIJIIIIIIIIIIIIJIIIIIIIIJIIIIJIIIIJIIJIIJIIJIIJIIJIIJIJIJIIJIJIJIIJIJIJIJIJIIu,rJKJKKJKKJKKJKKJKKJKKJKKJKKJKKJKKJKKKJKKKJKKKJKKKKJKKKKKJKKKKKKKKKKKKKKKKKKt:LKKLLLKLLt*Ht!K>JKt!Kt#Kt!KVJKJLt@f_KLK@LKLKLKLKLLWLKLYWt6NKKKK>KKKKKKKKJKKKKKWKKKKKKRVtGKt!u->t#>t(Vt#u/:t$Kt!Kt!IJIt8@CDDCJVIHIIIH=IIIHIIIIIIHIIIUIIt!LHt#>JIt!IJIIJUIIIIKt2.0.t%HHt<IJIJ=JIJIJIJIJIJIVIJIJGHtCIIIIJIIIJIIIIIIIJIIIIIIIIJIIIIIIJIIIIJIIIJIIJIIIJIIJIJIIJIJIIJIJIIJIJIJIJIIJIJIJIIu,rJKKJKJKKJKKJKKJKKJKKJKKJKKJKKKJKKKJKKJKKKJKKKKJKKKKKJKKKKKKKKKKKKKKKKKKKKt=LLLKLLLLt(GKt!>Kt!Kt!Kt#KJVKt!Mt@XZWQLLK@KLKLLKLKLKXLKSTQt3LKKKK>KKKKKKJKKKKKKKWKKJKKIMNRTtGKt!u-?t#>t(Vt#u/7t#Kt!KJKt<@AC@t&PIIII<IIIIHIIIIIIHJIUt&>t$IJIt!IUIJHIt405;6t!HHt>HJIJ=JIJIJIJIJIJIVIJIFtCIIJIIIJIIIJIIIIJIIIIIIJIIIIIIIIJIIIIJIIIJIIIJIIJIIJIIJIIJIIJIIJIJIJIIJIJIJIIJIJIJIJu,rJKKJKKJKKJKKJKKJKKJKKJKKJKKKJKKJKKJKKKKJKKKJKKKKJKKKKKJKKKKKKKKKKKKLKKKKt?LLKLLLLLt&Gt!K>t!Kt!Kt!Kt#Wt!KMt@XVUSOMLK@LKLKLKLKLLWLKLTVt2KKJK?KKKKJKKKKKKKKWKJKKK<t!TPQRTtGKt!u-At#>t(Vt#u/3Kt!KJKJKKJKJKt7EBBBCt(NHIIII<IIIIHIIIIIJIJVt$>t%It!IVIJHHIt55<50OAt@GJIJ=JIJIJIJIJIJIVIJIGt@IJIJIIJIIJIIJIIJIIIIJIIIIIIIIJIIIIIIJIIIIJIIIJIIJIIIJIIJIIJIJIIJIJIIJIIJIJIJIIJIJIJIJu,rJKKJKKJKKJKKJKKJKKKJKKJKKJKKJKKKJKKKJKKKJKKKJKKKKKJKKKKKKKKKKKKKKKKKKKLtALKLLLLLLt$FJKJ>JKt!Kt!Kt!KJVJKJNt@[WSQONLKLK@KLKLLKLKLLWKLKVQt.HKKJK?KKKKJKKKKKKKKVKKKK?t%PQRSUtHKJu-Bt#>t(Vt#u/0t!KKJKKKKKKKKt7BBBCEt,HIII<IIIIIHJIIt$VJ>t(IJVIJFHt806?=:t@FJIJ=JIJIJIJIJIJIVIJIHt>IJIJIIJIJIJIIJIIJIIJIIIIIIJIIIIIIJIIIIIIJIIIJIIIJIIJIIIJIIJIIJIJIIJIIJIJIJIIJIJIIJIJIJu,rJKKJKKJKKJKKKJKKJKKJKKJKKKJKKKJKKJKKKJKKKJKKKKJKKKKKKJKKKKKKKKKKLKKKKKKtCLLLLLMLt!EKt!?t#Kt!Kt#KJVKt!Ot?XTXWMLLKKJLKL@KLKLKLLKKLWKKRTt,FKJKK?KKJKKKKKKKKJKWKKKKAt(SSSSOtIu-Dt#>t(Vt#u/,KJKJKKLKKLKKLt7@BAAt.GHIII=HIIIIJIt0VIJFGt:5;<97t@EIt!=JIJIJIJIJIJIVIJIIt<IJIIJIJIJIJIJIJIJIIJIIIJIIIIIIIJIIIIIIJIIIIIJIIIJIIIJIIJIIJIIJIIJIIJIJIIJIJIIJIJIJIIJIJu,rJKKJKKKJKKJKKJKKJKKJKKKJKKKJKKJKKKKJKKJKKKKJKKKKJKKKKKKKKKKKKKKKKKKLKKtELLLLLLMJEJKJ>Kt#Kt!Kt#Wt!KOt?YYYZ_@FHJIt!LK@KLKLLKLKKLWKKKRQt*DKKK?KKJKKKKKKJKKWKKKKGGt*PSSSRtIu-Gt#>t(Vt#u/)t!KKKKLLKLLLLt7>AADt1BIIII=IIIt0Vt#Bt<:>875t@DJII>JIJIJIJIJIJUJIJIt;IIJIIt!IJIt!IJIJIJIJIIJIIIIJIIIIIIIIJIIIIIIJIIIIJIIJIIIJIIJIIJIIJIIJIIJIJIIJIIJIJIJIIJIJu,rJKKKJKKJKKJKKJKKKJKKJKKKJKKJKKKKJKKJKKKKJKKKKJKKKKKKJKKKKKKKKKKKLKKKKKtGMLLMKIt#?t!Kt#Kt!KJVJKJPt?ZZZZ[t!DGHIIHLKL@KLKLKLKKKKWKKJXt(BKKK?JKKKKKKJKKKKWKKKJIHt-UTTTtIu-Jt#>t(Vt#u/%JKJKLKLLMLMLLt6DA@?t4@HIII>It0Vt!FFt>4554t@CIt!=It!IJIJIJIJUt!It9IJIJIIJIt!It#IJIt!IIJIJIIIJIIIIIIJIIIIIIIIJIIIIJIIIJIIIJIIJIIJIIIJIJIIJIIJIIJIJIIJIJIIJIJu,rJKKKJKKJKKJKKKJKKJKKKJKKKJKKKJKKKJKKKJKKKKJKKKKJKKKKKKJKKKKKKLKKKKLKKtILLNKJKJ>JKt!Kt#Kt!Wt#Qt?ZZZ[Zt$FGIHIJLKL@KKLKLKKKKJWJKQPt%@KKK?JKKKKKJKKKKKWKJKKIt0QUUVtIu-Lt#>t(Vt#u.~t!KKLLLMMMMMLt6AAAAt6=IIIJ>t.Vt#Bt@5562t@BJII>JIIt!IJIJIJUt:IIJIJIIJIt%It!It!IJIJIJIIIIIJIIIIIIIIJIIIIIIJIIIIJIIIJIIIJIIJIIJIIJIIJIIJIJIIJIJIIJIIJIJu,rJKKKJKKJKKJKKKJKKKJKKJKKKKJKKJKKKKJKKKKJKKKKJKKKKJKKKKKKKKKKKKKKLKLKtLRKt!?t#Kt!Kt#KVJKJQt?[ZZZZt&GHHJIKLKL?KLKKKKKKJKVKJVt$?KJK?KKKKJKKKKKKVKKKKKt3XWXtIu-Ot#>t(Vt#u.yJKKKLLMMNNNOt7@@@Dt8;It#>t,Vt!HDtA7:2/t@AIt!=It!IJIJIJIJVt8IIJIIJIIJIJKt!It#It#IJIJIIJIIIIIIIIJIIIIIIIIJIIIIJIIIIJIIIJIIJIIIJIIJIIJIJIIJIIJIJIIJIIJIJu,rJKKKJKKJKKKJKKKJKKJKKKKJKKJKKKKJKKKJKKKKJKKKKJKKKKKJKKKKKKKKKKKLKLKKtKRt!K>JKt#Kt!Kt!VKt!Rt?][YYZt(GIIJKKKL?KLJLJKKJKJWt#VJ>JKJ?KKKJKKKKKKJWKKKLLt5SY[tIu-Rt#>t(Vt#u.tKJKKLMMNNOOPt7>>>t8FCGIIt#>t+Vt#BtB--.t@@IJI>JIIt!IJIt#Vt6IIIJIIJIJIt)It$IJIJIIIIJIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIJIIIJIIJIIJIIJIIJIJIIJIIJIIJIJu,rKJKKJKKKJKKKJKKJKKKJKKKJKKKKJKKKJKKKJKKKKJKKKKKJKKKKKKKJKKKKKKLKKLLtKQKt!>Kt#Kt!Kt#Wt!KRt?_][VXt)IIIJKKKLK?KKKKJKt!KJVt&>KKJKKKKKJKKWKKKKOt8[XTtHu-Ut#>t(Vt#u.oJKKKLMMOOPQPt7<>@t8EEGHIt!>t.Vt!ICtA,,0t@?It!=It!IJIt%Vt3IJIIIJIIJIt+It&IJIIIIIIIIIIIJIIIIIIIIJIIIIIIJIIIJIIIJIIJIIJIIJIIJIIJIIJIIJIIJIIJIJu,rKJKKJKKKJKKKJKKKJKKKJKKKJKKKJKKKKJKKKKJKKKKJKKKKKJKKKKKKKJLJLKKKKLKKtJQJK>t!Kt#Kt#KVJKJSt?___`t,It#KLKKK?KKJKJKt$Vt$>JKJKKKJKKKWKKJKRt:UYYtGIu-Xt#>t(Vt#u.jJKJLLLNOPRRQt6B@?Ct7GGFFHt#>t/VJIJCtA!06t@>IJI>JIJIt'Vt1IIJIIIJIJIt-It$KJIHJHJIIIIIIIIIIIIIIJIIIIIIJIIIIJIIIJIIIJIIJIIJIIJIIJIIJIIJIIJIIJIJu,rKJKKJKKKKJKKJKKKKJKKKJKKKJKKKKJKKKKJKKKKJKKKKJKKKKKJKKKKKKKKKKKKKKKKKtHPKt!>Kt#Kt!Kt!VKt!LNNt=__`_t1KLLKK>KKt!Kt%Vt!>t$KKJKKKKVKKKTt=`_tGHu-[t#>t(Vt#u.dKt!KLLNORTVPt6?>=t8FFFGIt!>t1IVIJIEt?+38<t@=IJI>JIt(Vt0IIIIJIIJIt6IIIIIIIIIIIIIIIJIIIIIIIIJIIIIJIIIIJIIIJIIJIIIJIIJIIJIIJIIJIIJIJIIJu,rKJKKJKKKKJKKKJKKKJKKKKJKKKJKKKKJKKKKJKKKKKJKKKKJKKKKKJKKKKKKKKKKKKKKKtGPt!K>t!Kt#Kt!KJVJKt!MMNt;__`_t1KKLLKKJ?JKt/KJKKJWKKKVt?ZdtGDu-_t#>t(Vt#u._t#KKKMOSY`t7<=At8DFFGt!K>t0IJIJUJIFt=?78;=@t?<JIJ>It*Vt.IIIIIJIIt9IIIIIIIIIIIIIIIIIIIIIJIIIIIIJIIIJIIIJIIJIIIJIIJIIIJIIJIIJIJIIJIIJu,rKJKKKJKKKJKKKKJKKKJKKKJKKKKJKKKKJKKKKJKKKKKJKKKKKJKKKKJKKKKKKKKKKKKJKKtEOJKJ>JKt!Kt#Kt!Wt#FJMMNOt9__`_t2KKKMLJKJ?t1KJWKKKXtBu/BtB?GIt!Hu-bt#>t(Vt#u.Xt#IKJKNR]jt788t8FFFFHJK>JKt'VJ>t%IJIJIVIJIGt;;;<=?BEEt>;JIJ>t+Vt,IIIIIIJIt:IIIIIIIIIIIIIIIIIJHJIIIIIIJIIIIJIIIJIIIJIIJIIIJIIJIIJIIJIIJIIJIIJu,rKJKKKJKKKJKKKKJKKKKJKKKKJKKKKJKKKKJKKKKJKKKKKJKKKKKJKKKKJKKKKKKKKJKKKJKtCOt#?t#Kt!Kt#KVJKJFt$OOOt7_`__t4KLLLLKJ>t1VKKJ[tDdZt<:DGHIHIJKt!u-et#>t(Vt#u.Rt!IIIIHIM]u/:t76:t8DEEFKJK>KJKt&Vt#>t!IJIJIJIJUJIHt9B??>@@BDEEt=@Dt#>t+Vt)IIIIIIJIt=IIIIIIIIIIIIIIIIIIIIIIIJIIIIIJIIIJIIIIJIIJIIJIIIJIIJIIJIIJIIJIIJu,rKJKKKJKKKKJKKKJKKKKJKKKKJKKKKJKKKKKKJKKKKJKKKKJKKKKKJKKKKKJKKKKKJKKKJKJKtBNKJ>JKt#Kt!Kt!VKt!Gt&OOOt5_`__t6LLLNt#>t/VJKJ]tE[ct7:CFGGBCFHJLMLLLJu-gt#>t(Vt#u.MIJIHHGDB;t!u.Sbu/:t3?;@t7FDEFHKJ?Kt!KJKt#Vt%>IJIJIJIt!IUt!Ht7DCB@AAACDEEEt;FEEHt#>t+Vt'IIIIIIIt@IHIIIIIIIIIIIIIIIIIIJIIIIIIJIIIIJIIIJIIIJIIJIIJIIJIIIJIIJIIJIIJu,rKJKKKKJKKKJKKKKJKKKKJKKKKKJKKKKJKKKKKJKKKKKJKKKKJKKKKJKKKKJKKKKJKKKKJKJKtANt#?t!Kt#Kt#Wt#Ht(OOOt3`___t8LMMLt#>t,Vt#MNRNtEu/Bt2:CFGFBCDFFECCHKSQONLKu-jt#>t(Vt#u.GJIIHGEC=t'u.QWXu/:t.97t8CCDFKK?KJKKJKt!KJVt&I>IJIJIJIJIVIJIt5FECCBBBCCDEEEFt9GGFGHIt#>t*Vt&IIHIIJItAIIIIIIIIIHIIIIIIIIJIIIIIIJIIIIIJIIIJIIIJIIIJIIJIIJIIJIIIJIIJIIJu,rKJKKKKJKKKKJKKKKJKKKKJKKKKJKKKKKKJKKKKKJKKKKKJKKKKJKKKKJKKKJKKKJKKKJKKJKt@MJKJ>JKt#Kt#KVJKJHt*ONPt0XU]]_t:MMMKt#>t*Vt#KMNOPtEu/Bt-:CFGFBCDFFDCBFGFC:t!bVQOMKu-mt#>t(Vt#u.BJIIGGFCBt+u.QWXu/:t*4<t8@BAKKK?KKKKJKJKJVKt!It$I>IJIJIJIJIJUJIKt3DDDDCCCCDDEEFFFt7GGGGHHt$>t+Vt$IIHIIItDIIIHIIIIIIIIIIIIIIIIIIIIJIIIIJIIIIJIIJIIIJIIIJIIJIIJIIJIIIJIIJu,rKJKKKKJKKKKJKKKKJKKKKKJKKKKKJKKKKKKJKKKKJKKKKKKJKKKJKKKJKKKJKKKJKKKJKKJKt?LKt!?t#Kt#Kt#Wt!It-QRt.ZYY[]t<PMKt!>t+Vt#KMMONMtEu/Bt';CGFFACEEFDCBFGFC:t'XTQOMLu-pt#>t(Vt#u.>JIHHGFEDt/u.PVOVu/:t%&t8CBBEKK?KKKJKKKJKJWt#It%IJ=JIJIt!IIJVIJKt1FEEEDDCDDEDEFEFGFt5HGGGHGt$>t-Vt#HHHItFIIIIIIHIIIIIIIIIIIIIIIJIIIIIJIIIIJIIIJIIIJIIIJIIJIIJIIJIIIJIIJu,rKJKKKKJKKKKJKKKKKJKKKKKJKKKKKKJKKKKKKJKKKKJKKKKKJKKKJKKKJKKKJKKJKKKJKKJKt?LJK>JKt$Kt!KJVJKJIt.QRt,ZZZZ[t=Tt#>t-Vt#LNNNOtDQmt!;DFGFBDDEEDBBFGFC:t,QSQOMKu-st#>t(Vt#oJIHHGFFGt4u.PVOVu/:&t8?@@KKK?KKKKKJKKKVKJKIJIt&I>IJIJIJIJIVIJIMt.GFFEEEDEDEEEEFFFFFGt3HHGFGIJIJ>t0Vt!HGHtHIIIHIIIIHIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIJIIIJIIIJIIJIIJIIJIIIJu,rKJKKKKJKKKKKJKKKKKJKKKKKKJKKKKKJKKKKKKKJKKKKJKKKKJKKKKJKKJKKJKKJKKKJKKJKt>Lt#?t#Kt#Kt!Wt4QRt*ZZZ[Zt=SKJ>t0VJILMMONMtA-NU[OJDDDEEEDDBFEC:t2TPOLL!t#>t(Vt#iIJHHGGEt9qLRft5C@@DKK?KKKKKKKKKKVKKIJIt(IJ=JIJIJIJIJVIINt,HGFFFEFEEDFEEFFFFFGFGt1IGHGFIJIJ=t1Vt#CtJHIIIHIIIIHIIIIIIJIIIIIIIJIIIIIJIIIJIIIJIIJIIIJIIIJIIJIIJIIIJu,rKJKKKKKJKKKKKJKKKKKJKKKKKJKKKKKKKJKKKKKKKJKKKKJKKKKJKKJKKJKKJKKJKKKJKKKt>KJKJ>t!Kt!Kt#KVt!Kt3Yt)ZZ[ZZt=SJK>t1Ut!IMMOOOt?u-vt!m^WQJFDCBFGFC;t6PONMK+t#>t(Vt#cJIHIGGGt=qpt3>>>KKK?KKKKKKKKKWKKJIt#It#Kt#IJ=JIJIJIt!IVIJNt+FGFGFFEFEFEFEFFFGFGFGGt/IIHGGHIII>It2Vt#CtIIIHIIHIIIIIHJHJIIIIIIIIJIIIIJIIIIJIIIIJIIJIIIJIIIJIIJIIJIIIJu,rKJKKKKKKJKKKKJKKKKKKJKKKKKKJKKKKKKKKJKKKKKKJKKKKJKKKJKKJKJKKJKKJKKKJKKKt>Kt!>Kt#Kt!Kt!VJKJKt5Yt&ZZZ[Zt=RJK>Kt0IJVIIJNNOONt<u-vt$[ZVPKEBB:t;NNMLK3t#>t(Vt#^IIIIHHGtAu.st09=BKK?KKKKKKKKKWKKKt#It(Kt!I=t!IJIJIJIVIJOt)GGGGFGFFFFEFFFFGFFGGFGGGt.IHHGIHI=IIJIt2Vt!FGtIHIHIIHIIIIIIIIIIIIIIIIJIIIIJIIIIJIIIJIIIJIIJIIIJIIIJIIJIIIJu,rKJKKKKKKJKKKKKJKKKKKKJKKKKKKKJKKKKKKKKJKKKKKKJKKKKJKKJKKJKJKJKKJKKKKJLt@K>t!Kt#Kt#KVt!Lt7Yt$YZ[[Zt<PKJK>KJKt%VJ>t%It!IJUIJLNNPQt9u-vt([UPKE;t=MMLLK9t#>t(Vt#XIJIHHIHtAs][t-?<;KKK?KKKKKKKKKWKKt/KJIJ=JIJIJIJIVIt!Pt&HGHGGGFGFFFGFFFFGFGGGFGGGGt+KIIHIHHH=IIIIJIt2VIJDtIIHIHIHIIIIIIIIIIIIIIJIIIIIJIIIIJIIIJIIIIJIIJIIIJIIIJIIJIIIJu,rKJKKKKKKJKKKKKKJKKKKKKJKKKKKKKKJKKKKKKKKJKKKKKKJKKKJKKJKJKJKJKKJKKJKKLtA>Kt!Kt$KJVKt!Lt8Yt!V[][[t<Pt!?JKJKJKt#Vt!>t$It!IIJUIIIMPPPOt6u-vt*SRPKGDt=LLLKK>t#>t(Vt#TJIIIHHtBd]XPOQt*8<@KK?KKKKKKKKKWKKKt0KKIJ=JIJIt!IJIVIJQt$HHHGGHGGFGGFFGFGFGGGGFGGGGGGt)Lt!IHHHH=HIIIIIJIt1Ut!IEtIGIHIHIIIIIIIIIIIIIIJIIIIJIIIIJIIIIJIIIJIIIJIIIJIIIJIIJIIIJu,rKJKKKKKKJKKKKKKJKKKKKKKKJKKKKKKKKJKKKKKKKKKKJKKKKJKKJKKt!KJKJKKJKJKKKKKt;It!K>t!Kt#Kt#Wt!KLt:YK^b_]t<OJK>JKKt!KJKJVt$>t!IJIJIIJIUHIIQPQSt4u-vt-SPLJHt>LLKKCt#>t(Vt#PIJIIIHtB^XVRPOMMOt'.9KK?KKKKKKKKKKWKKKt!Kt)It%MIJ>IIt!IJIJIVIJRt#GGHHGHGGGGGGFGGGFGGGGGGGGHGFGt'MKt!HHHI<HHIHIIIJIt$Vt!>t'It!VIt!EtHGIHIIHIIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIIJIIIJIIJIIIIJIIJIIIJu,rKKJKKKKKKJKKKKKKKJKKKKKKKKJKKKKKKKKKKJKKKKKKKKKJKKKJKJKJKJKt!KJKJKKKJKKKt:It!>Kt$Kt!KJVJKJMt=skct<NJK>KJKJKJKJWt'=t!IJIIIIIIUHINOQSPt1u-vt/PNMKKt>LKKJGt#>t(Vt#MJIIIIItBYVTRPNNNMMPt$6.KKK?KKKKKKKKKWKKKKJKt!Kt&IJIJIIGJSJIJ=JIJIJIJIVJISJGHHHGHHHGGGGGGGGGGGGHGGGGHGGGGFt%NMLHHIH<HHHIHIHIIIJIt!Vt$>t%It!IJVt!EtFIIIHIIHIIIIIIIIIIIIJIIIIIJIIIIIJIIIJIIIJIIIIJIIJIIIJIIIJIIJIu,rKKKJKKKKKKJKKKKKKJKKKKKKKKKKJKKKKKKKKKKKKJKKKKKKKKJKJKt!KJKt!KJKJKJKKKJKKt8Ht!K>JKt$Kt!KVt!Nt=`lu.Xt<MJK>KJKJKJKJWJKHJKKJIJ>IIIJIIHIIITIHPRSVt.u-vt2MNMLMt>KKJKt$>t(Vt%IJIIItAOSSRQOONMMMLLLRJ,6KK?KKKKKKKKKKWKKKKJKKt)IJIIHt$RIJ=JIt!IJIJUJIMJIIHHIGHHGHGGGGHGGGHGGHGHGGHGGFFt#ONMHIHH<HHIHHHIHIIIIJIVt%>t#It#It!VJIJFtDIIIIIIIHIIIIIIIIIIJIIIIIIJIIIIIJIIIJIIIIJIIIJIIIJIIIJIIIJIIJIu,rKKKJKKKKKKJKKKKKKKKJKKKKKKKKKKJKKKKKKKKKKKKKKKKJKKKKt!Kt#Kt!Kt!KJKJKKJKKJKt5GKt!>Kt#Kt#KJVJKJNt=kecXt:LJK>KJKJKJKJWJKFJKKKKJI>IIJHIIIIHITIHIRUTSt+u-vt5NNMLLt=KJKJMt#>t(Vt#Gt!IIJItAPQQPPONNLMLKKJIB4JLJ@JLJLJLJLJXJLJKKKKt!Kt'IIIIt&QIJ=t!IJIJIJUt$IIHIHHHGHGHGHGGHGHGHGHHGHHGGGGDJQONHHHH<IHHHHHIHHIIIIUJIt&>JIt!It$IVt!IGtAIJIJIIIHIIIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIIIJIIIJIIIJIIIJIIJIu,rKKKJKKKKKKJKKKKKKKKKKJKKKKKKKKKKKKJLJKKKKKKKKKKKKKKJKt$Kt$Kt!KJKJKKJKJKKt4GJK>t#Kt!Kt#VKt!Ot=j[ZXUQt8KKJ>KJKJKJKJWJK@JMLKLMIIJ=IIIIHIIHIHUHIIWWYt)u-vt7MMMMMt>KJKNt#>t(Vt#FJIJIItBPOPPNOMMMKLt!HFC@KK?KKKKKKKKKKWKKKKKJKKJKt'IIIt(PIJ>IJIJIJIJVIt!IIIHHIHGHHHGHGHHGHHGHHHHHGHHHHIKLNHHHI<HHHHHIHHHIHHIUJIJIJIKt!I>t!It$It!VIJGt@IJIJIIIIIIIIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIIJIIIJIIIIJIIIJIIIJIIJIu,rKKKJKKKKKKKKJKKKKKKKKJKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKIt#Kt'KJKJKJKJKKJKJKt1FKt!>Kt#Kt#KJVJKOt=pqBNQQPOt7KJ?t!KKt!KVKJKAt#LLLLKIJH=IIIHIIHIHITIIRUXTt'u-vt9NNMNt?KJPt#>t(Vt#EJIJIItBOOONNNMLLKKJIGEAKKK?KKKKKKKKKWKKKKKKKKJKJKt&IIt*OJIJ=JIJIt!IJUJIIIIHIHHHHGHHHHGHHHHHHHHHHIHIIKMHHHI<HHHHIHHHHHHIHITIIIJHJIKKIJ>JIt#It#IVt#Gt>It!IIJIIIIIIIIIIIIIIIJIIIIIJIIIIIJIIIIJIIIIJIIIJIIIIJIIJIIIIJIIJIu,rKKKJKKKKKKKKJKKKKKKKKKKJLJKKKKKKKKKKKKKKKKKKKKKKKKLt.Kt!KJKKJKJKJKKt/Ft!K>t!Kt$Kt!Wt#NLt;pqt#LOONOt3IJK>KJKt!KKJVKKBt&LLKKKII=HIIHIIHIHITIIHV[]t%:8$6t8MMONt?KJPt#>t(Vt#EJIJIItALMNNMMMMLKKt!HGFFKK?KKKKKKKKKWKKKKLJLJKKKJKt!KIt!It,LLIJ=JIt!IJIJVIIIIHIHHHHHHHHHHHHHHHIHHHIIIIJKIHHH<HHIHHHHHIHHHHHUHIIHHIIt!Lt!I>t#It#It!VIt!Ht<It!IJIIIJIIIIIIIIIIIIJIIIIIIJIIIIJIIIIIJIIIJIIIIJIIIIJIIJIIIIJIIJIu,rKKKJKKKKKKKKKKJKKKKKKKKKKKKJKKKKKKKKKKKKKKKKLJLKKKKt0KJKJKJKJKKJKJKt-Ft!>JKt#Kt#KVt!KKLLKt9pqt%NNNNOt1HJK>KJKJKJKJWt!Dt(LKKLHII=HIHIIHIHIHUIHIbft!AED>:35t9ONPt>Kt!Qt#>t(Vt#Dt!IIItALMMMMLMLKKt!IIGEKKK?KKKKKKKKKWKKLKKKKKKKKJKKt%It.MJI>IJIJIt!IVIIIIHHIHHHHHHIHHHHIHHIHIIIIIKHHHH<IHHHHHHIHHHHHUHHIHGHHHIIJKNIt!>It#It$IVt!Ht<It!IIJIIIIIIJIIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIIIIJIIIJIIIJIIIIJIIJIu,rKKKJKKKKKKKKKKJKKKKKKKKKKKKKKKKJLJLJLKKKKKKKKKKKKKKt2KJKJKJKJKKJKKt+EJKJ>t!Kt#Kt#VKJKLKKKKt8u.Ct'MNNOOt0HJ>KJKJKJKJWJKDt*KKKJHII<IHIIHIHIHIUHIVXOKGED@>;=Bt8MNOMt=KKIQt#>t(Vt#CKJIHtBLLMLLLLLKt#IHHHLJ@JLJLJLJLJXJLJLKKLKKKKKKJKJKJIt1LJI>IJIt!IJIVIIIHIHHIHHIHHHIHIHHIIHIIIIJHHH<IHHHHIHHHHHHIHTHHHIFFHHHHJHt!Rt!=t#It#It!VIt!It<IJIIJIIIIIIIIJIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIIIIJIIIJIIIJIIIIJIIJIu,rKKKJKKKKKKKKKKKKJKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKLKKt5KJKJKKJKJKKJKt)Et!>Kt$Kt!KJVt!KKLKKKKt7pqt)OOOPt.GJ?t!KJKJKJWJKEt,KJIIIH=IHIIHIHIHIUHIHUQMIGDC@@?At9PONt=MJGRt#>t(Vt#BNJIFtBLLKLLLKKKt!IIIHKK?KKKKKKKKKKWKKKKLKKLKKKKKKJKt5KJI>It!IJIJIVJHIHIHIHHIHIHHIIHIIHIIIJHHIH<HHHHIHHHHHIHHHTHHIHEEGHHHHt%Qt!>It$It#IVt!It<IJIIIIJIIIIIIIIJIIIIJIIIIIJIIIIIJIIIIJIIIIJIIIJIIIJIIIIJIIIJIIIJIu,rKKKKKJKKKKKKKKKKJKKKKKKKKKKKKKKKKKKKKKKKKLKKKKKKKKt7KKt!KKJKKJKKt'DJKJ>JKt$Kt!VKt!LKKKKKJKt5pqt+ONOQt,FJ?JKt!KJKJWJKFt/IHIHI=HIIHIHIHIITIHIRNJHFDCBCCFt8OOOt;QJKJ>Vt#>t(Vt#>VJIJGHGt>KKKKLKKKKt#IIHKKK?KKKKKKKKKWKKKKLKLKKLKKKKKKKt8I>JIJIJIt!UJHIHIHIHIHIIHIIIHIIIIIHIHH<HHIHHHHHHIHHHTHIHHDFFFHGHIt&Qt!I>t!It#It!VJIt=IJIIIIIIJIIIIIIJIIIIJIIIIJIIIIIJIIIIJIIIIJIIIIJIIIJIIIIJIIIJIIIJIu,rKKKKKJKKKKKKKKKKKKJKKKKKKKKKKKKKKKKKKKKLKKKKKKLKKt:KKJKJKKJKKJKt$Dt#>Kt#Kt$KVt!KLKKKKKKt5pqt.QQQt*EJ?JKJKt!KJWJKGt0HIGHII<IIHIHIHIIHUHIMLKHGFDDEDEt8MPPt4MKJKJKJKJKJ>Vt#>t(Vt#>VJIJIt!IIt!Et9KJKKKKKJKt#IIIKK?KKKKKKKKKKWKKKLKLKLKKLKLKKKKt7It!=JIJIt!IJUJIHHIIHIIHIIIIIIIIHJHHHH<HIHHHHIHHHHHHUHHHHCDFFFHHt)Pt!>JIt#It$Ut?IIIIIIIIIJIIIIIJIIIJIIIIJIIIIJIIIIJIIIIJIIIIJIIIIJIIIIJIIIJIIIJIu,rKKKKKJKKKKKKKKKKKKKKJKKKKKKKKKKKKKKLKKKKKKKLKKKKKt<KKJKJKKKJKKt#CJK>t#Kt#Kt!VKJKKKKKLJKKJKJIt0iu.Ct0QQQt(DJ?JKJKJKt!WJKHt1IHGFIIH=IHIHIHIIHITIHLKIHFFFEFFHt8QRt0KJKJKJKJKKJKJKJ>Vt#>t(Vt#>VJIJIJIJIt!IIt!IHt5KJKJKJKt#IJHKKK?KKKKKKKKKWKKKLKLKLKLKLKLLKKKt8IIJ=JIt!IJIJUJIHIHIIIIIIIIIIIJHHHH=HHHHHHIHHHHHIHTHHHHBCDEGGt,PJI>t!It$It!VIJKt;IIIIIIIIIIIJIIIIJIIJIIIIJIIIIJIIIIJIIIIJIIIIJIIIIJIIIIJIIIJIIIJIu,rKKKKKJKKKKKKKKKKKKKKKKJLJLJKKKKLJLKKKKKKKLKKKKKLt>KJKJKKJKJKKKCt#?t$Kt#KVt#LKKLKKKKJKJKIJIt.u.%it1QOSt&CK>JKJKJKJKVJKIt3HGFFIH=HIIHIHIIHITIHIKIHHGFFGGGt8NQNt)GKJKKJKJKJKJKJKKJKJKJ>t2VJIJIJIJIJIJIt!IJIJIt5Kt!KJIt!IIKK?KKKKKKKKKKWKKLKLKLKLKLLLLLLKt:HIJ=t!IJIJIJVIIHIIIIIIIJIIJIHHHI<HHHHIHHHHHHIHHTHHIADDDDEt.PIt!=t$It$Ut#Kt;IHIIIIIIIIIJIIIJIIJIIIIJIIIIJIIIIJIIIIJIIIIJIIIIJIIIIJIIIJIIIJIu,rKKKKKJLJKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKLKKKLKKKt@KJKJKJKt!IGJK>t!Kt$Kt!VKJKKLKKKKKKKKJKJIJIIt+pqt4`t%BK>Kt!KJKJKVKt7GECIHI<IIHIHIIHIHUHIIIIHGGGGHGt9RQt%EKJKJKJKKJKJKJKJK>KKt!KKt6IJIJIJUJIJIt!IIt!IJIJIJLt+It*IIKKK?KKKKKKKKKWKKKKLKLKLLKLLLLLNt<GIJ>IJIJIt!IVIIIIIIIJIIJIJHIHH<HHHIHHHHIHHHHTHIHH?BCDFEt0OJI>t#It#It!VJILt<GIHIIIJIIIIJIIJIIJIIIIJIIIJIIIIJIIIIIJIIIIJIIIIJIIIIJIIIJIIIJIu,rKKKKKKKJKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKLKKKLKKKLtCKJKt$Ht!>JKt#Kt$Wt!KKKLKKLKKKKKKt$IIHt)ku.Ct6`t#AKJ?JKt!KJKVKJKt7EDCHIH=IHIHIIHIHITIIIHHHHGHHHIt8PSt!Dt!KKJKJKJKJKJ?JKKJKJKKt!KKt6IJIJIJIJIJIJUJIt!IIt!IJIJINt'IIt!IKt!It!IIJKK?KKKKKKKKKWKKKKLKLKLKLLLKLMLMLt<FJI>IJIt!IJUt!HIJIIJIt#HHI<HIHHHHHHIHHHHHUHHHH=@AECt2Nt#>It#It$IVt!Lt:HIHIIIIIIJIIJIIJIIJIIIJIIIJIIIIJIIIIIJIIIIIJIIIIJIIIJIIIIJIIIJIu,rKKKKKKKJKKKKKKKKKKKKKKKKKKKKKKKKKKKKKLKKKLKKLKKtFKt!It#>t!Kt#Kt!VJKJKKLKLKKLKKKKKJKt!IIIGt'dfbt7`J@KJ?JKJKt!KVKJLt9DACIH=IHIHIIHIHITIIHIHHHHIHHIt9QJKJKJKKt!KKJ?JKJKJKJKKJKJKJKKt6IJIJIJIJIJIJIJIJUJIt!IJIJIJIJOt$HIIt&IJIIJKK?KKKKKKKKKWKKKLKLKLKLLKLLLLLMLLt<EJI>It!IJIJVIJIIJIt#IIII<IHHHHHIHHHHHHITHHHH:=AAt5Nt!I>t!It$IJVJIJMt7IIIHIIIIIJIIJIIJIJIIJIIIJIIIJIIIIJIIIIJIIIIIJIIIIJIIIIJIIIJIIIIJIu,rKKKKKKKJLJKKKKKKKKKKKKKKKKKKKKKKKKKKLKKKKLKLKLtM>t%Kt#KVt!KKLKLKLKKLKKKKKKt$HHFt%bfdt9Ut!?JKt!KJKVKJMt;=?IHI=HIHIIHIHIHUIHIHIHHIIHIt6OKJKJKJKJKJK>KJKJKKJKJKJKKJKJKJKKt6IIt!IJIJIJIJIJIJIJIJUJIt!IJIJIJILKIt%It#IIt!K?KJKKKKKKKWKKKLKLKLKLKLLKLLLLMLLLt<DJI>JIJIt!IVIt!It$III=HIHHHIHHHHIHHTHHHI;=?<t7LKt!>It$It#IVt!Mt5IIIIIIIIIJIIJIIJIJIIJIJIIJIIIIJIIIIJIIIIJIIIIIJIIIIJIIIIJIIIJIIIIJIu,rKKKKKKKKKJKKKKKKKKKKKKKKKKKKKKKKKKKKLKKKLKLKLKtM>t&Kt!VJKJKLKLKKLLKKLKLKKKKKt!IIHGEt#u.#kt9TJK>JKJKt!KVKJNt<>ADHII<IHIIHIHIHIUHIHIHIIIIIt3MKJKJKKt!KK>KJKJKJKJKKJKJKJKKJKJKJKKt6IIt!IIt!IIt!IJIJIJIJIJIJUJIt!IJIJIJKt'IIIKJ?JKKKJKKKKKWKKLKLKLKLKLLKLLKLLMLLLLt<Ct!=JIt!IJIVt&IJI=IIHIHHHHHIHHHTHIHH=81t:MJIJ>t!It$IJVt!INt3IIIIIIIIIJIIJIIJIJIJIJIJIIJIIIJIIIIJIIIIIJIIIIJIIIIIJIIIIJIIIJIIIIJIu,rKKKKKKKKKJLJKKKKKKKKKKKKKKKKKKKKKKKLKKKKLKLLLtM>t)KVt!KLKKLKLLKLLKLKLKKLKKt#IIF@Jku.Ct9SJK>JKJKJKJVKJOt<DCCDEIH=IHIIHIHIHIUHIHIIIIIJIt1LKJKJKJKJK>KJKJKKJKJKJKJKKJKJKJKKJKJKJKt4IJIJIJIJIJIt!IIt!IIt!IJIJIJIVIJIt!IJIt(It#?JKJKKKKKKWKKKKLKLKLKLKLKLLLLLLLLLLLt<CIJ=t!IJIt!Vt&=JIIIHIHHIHHHHHTIHHHA>95t;Lt!>JIt#It$Ut!Nt1IIIIIJIIIIIJIJIIt!IJIJIJIJIIJIIJIIIIJIIIIIIJIIIIJIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKJLJKKKKKKKKKKKKKKKKKKKKLKKKKKLKLLLtM>t)VJKKKKKLKLKLLLKLLLLKLLKLKKKKJKKR_`t8RJK>JKJKJKJWt!Pt<FDDDEDIHI=HIIHIHIHIITIHIIIJIt1KJKKt!KKJ>KKJKJKJKJKJKKJKJKJKKJKJKJKKJKJKt4IJIJIJIJIJIJIJIJIJIt!IIt!IJIJIJUJIJIt!It&It!?t!KJKKJKKKWKKKLKLKLKLKLKLKLLLKLLLMLLLt<BIJ=t!It$Vt$>IJIJIIHHIHHHIHTHHHHDA?=<At:KKJI>t!It%IVt!IOt.IIIJIIIIIJIIIJIJIt!IJIt!IJIJIJIIIJIIIIJIIIIIJIIIIIJIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKJLJLJKKKKKKKKKKKKKKKKLKKKKKLKLKMtL>t)Vt#LKKKLKLLLKLLLLLMLLLLLLLLMLNQV[t9QK>Kt!KJKJWJKPt<FFEEEEFFHII<IIHIHIHIIHUIHJIIt$Kt*IKJKJKJKJ?JKJKKJKJKJKJKJKKJKJKJKKJKJKJKKJKJKt4IJIJIJIJIJIJIJIJIJIJIJIJIJIt!IJIJIVIt!IJIt'>JKJKt!KKJWKKKLKLKLKLKKLKLLKLLKLLLLLMLLt<AIJ>It&Vt!>t!IJIIIIIHHIHTHHHIGGCB@?==t;Kt#=t%It#Ut!Ot-IHJIIIIJIIIJIIJIt!It#It!It!IJIIJIIIIIJIIIIIJIIIIIIJIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKJLJLJLJKKKKKKKKKKLJLKKKKKKLKLKKKtI>t*Vt!KKJLKLKLLLLLLLMLLMLMMLMMMNNPSYt9QJ>KJKt!KJWJKQt<FGFEFFEFGFIIH=IHIHIHIIHIUIIIt$KJKt'HKJKJKt!K?JKJKJKJKJKJKJKKJKJKJKKJKJKJKKJKJKKJKt4IJIJIJIJIJIJIJIJIJIJIJIJIJIJIJIt!IIJVIJIt'>t$KJKJKJWKKKLKLKKLKKLKLKLKLLKLLLLLLLMLt<@JI>t-IJIIIIHIHTHHIHIHEDBA??@Bt;KJI>t#It#It!Vt!Ot*IIIIIIIJIIJIIIJIJIt%It$IJIJIIJIIIIJIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKKKJLJLJLJLJLJLJLKKKKKKKKLKKKJKtG>t)Vt$KKLKLKLLLLMLLMLMMMMMMNNNNPPQRt8PJK>JKJKt!WJKRt<FGGFFFFFFGGGIH=IHIHIHIIHIUIIIKt#KKKt%GJKJKJKJK>KJKJKJKJKKJKJKJKKJKJKJKKJKJKJKKJKJKKJKt4IJIJIJIJIJIJIIt!IIt!IJIJIJIJIJIJIJIt!IVIt'>t%Kt!KVKJLKLKKLKKKLKKLKLKLKLLLLLLLLLLMt:GEGt!>t-IJIIIHITIHHHNHFDDBAA@@BDt>>It$It#VIJPt)HIIIJIIIIJIIIJIJIIt-IIJIIIIIJIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJLJLJLJLKKKKKKKKJKJKtD>t*Vt$KKKLKLLLMLLMLMMMMMNNMONOOPQQt8OJK>JKJKJKJVKSt;HHGGGFGFFGFGFGIHI<IIHIHIIIIHVIIt!KKJKKKt!FJKJKJKJ?JKJKJKJKJKJKJKJKKJKJKJKKJKJKJKKJKKJKJKKJKt4IJIJIIt!IIJIJIJIJIJIJIJIJIt!IJIJIJIJIJIt!Vt$>t(KVJKJLKKLKKKKLKKLKKLKLKLLKLLLLLLMLKLt7HGGHIJ>t.IIJIITIHHUt!CDDBCAAA@A@t=I>t#It$IJVt!Pt&IIIIIIIIIJIIIJIIJIt0IIIIIIJIIIIIIJIIIIIIIJIIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJLJKKKKKKKKKKKKJKJKtC>t*Vt%KKLLLLLMLMLMMMMNNNNNOOPOQQt8NJK>JKJKt!KVKTt;GHHGGGGFGFGGFGGHHIH=IHIIIHIIJIUIt!KJKKJMJEJKJKJK>KJKJKJKKt!KKJKJKJKKJKJKJKKJKJKJKKJKJKKJKJKKt4IJIJIIJIJIJIJIJIJIJIJIJIJIJIJIJIJIt!IJIt$Vt!>t)VKJKKKLKKKKKKKKLKKLKKLLKLLLKLLLMLLLLt5HHGHIIt!>t-IJIUIIIHRt$CCBBBAA@AADt;It!>It$It#VIt!Qt#IIIIIIIIIIJIIIJIJIt2IIIIJIIIIIIIIJIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKKKKKKKKKJKKKJKJKtA>t-Vt!KJKKMLLLMLMMMMMNMONOOOPOQRt9MK>Kt!KJKJVKUt;GHGHGGGGGGGFGGGGHGIH=IHIIIIIIIJUt!IKJKt!IJKJKJK>KJKJKJKJKJKJKJKJKKJKJKJKKJKJKKJKJKKJKJKJKKJKKt!Vt.>t!IJIIJIJIJIJIJIJIJIJIJIJIJIJIJIJIJIJIJIt1Vt#LKKKKJKKKKLKKKKLKKLKLLKLLLLLLLLLMLt3HHHHHIt$>t-IVIIIIOt&ABBBAAA@@@t:It!I>t$It#IJVt!Qt!HIIIIIIIIJIIIJIIt6HJIIIIIIIIJIIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKKKKKKJKKKKJKKJKKtA>t/VKKKKKMLLMMLMMMNNNNOPOPPPOOt8MJ>KJKt!KJWt!RNt9GHGHGGHGGGGGGGGGGGGIHI=IHIIJIIIt!Ut(KJKJ?JKJKJKJKJKJKKJKJKJKJKJKKJKJKKJKJKKJKKJKJWJKKJKKt4IIJIJI>IJIJIJIJIJIJIIt!IIt!IIt!IJIJIJIt1Vt!KJKKKJKKKKKKKKKKKLKKLKLLKLLLLLLLLMLMt2FGHIHKt#>t.VIJIIMt'ECBBAAAA@@Dt:IIt!>JIt#It#VJIJMKIJIIIIIIJIIIJIt8IIIIIIIIIIJIIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKKKKJKKKJKKKJKKKKt@>t0KJWKKLLKMMMLMMNMNONPPPQQPOt8Lt!?JKt!KJWt!MNMMt7GHGHGGHGGGGHGGGGHGGGHIHI=IIIJIIt!IJVt'KJ?t!KKJKJKJKJKJKJKJKKJKJKJKKJKJKJKKJKKJWJKJKKJKKJKKt4IIJIJIJIJIJ=It!IIJIJIJIJIJIJIJIJIt!IIt1Vt$KKJKJKKJKKKKKKKKKLKKLLKLKLLLLLLLMLMMt0FGHHHKJKJ>t-Vt#IKt*DBBAAA@@@?t;Ht!I>t!It%IVt!Kt#IIIIIJIIJIt:IIIIIIJHJIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKJKKKJKKKJKKJKKLt@>t0KKKKWLLKMLMLMMNMNOOPQQRRPt8Kt!?JKt!KJKVJLLMMLLt5GHGGHGHGGHGGHGGHGGHGGHHII<JIIJIt!It!Vt(?JKJKJKJKJKJKKJKJKJKJKJKKJKJKJKKJKWJKJKKJKJKKJKKJKKt4IIJIJIJIJIJIIJIJ=JIJIJIJIJIJIJIJIJIJIt1Vt$Kt!KJKJKJKKKKKKKKKLKKLKLLKLLLLLLMLMMMt.EFGIIKKJK>t-Vt1CAAAA@@@@Ct:IHt!>It%It!VJIJKIJIIIIJIIt>IIIIIIIIIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKJKKJKKJKKJKKKKLt?>t0KJKKKLLXLLLLLMMMNNOOQQSSTt:K>JKJKt!KVKKKLLLLLLt3GGHGHGHGGHGHGHGGHGHGHHGGIII>IIt!It%Vt%>JKJKt!KKJKJKJKJKJKJKJKKJKJKJKKJWKJKJKKJKJKKJKKJKJKJKJKt0It!IJIJIJIIJIJIJIJIJIJ=JIJIJIIt!IJIJIJIt0VHKKt%Kt!KJKJKKKJLJLKKKLKLKLKLLLLLLLMMLNMt,EEFFLKKK?JKt,Vt3B@@A@@@?>t;GJIJ>t#It$IVt#IIIIIJIt@IIIIIIIIIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKJKJKJKKJKKJKKKKKKt=>t0KKKKKLLLLXLLLLLNMNOOQRTUQt8IK>Kt!KJKJVKJKLKLLLKLLt1GGHGGHGHGHHGGHHGHGHHGHHGHHIIJ=t!It'Vt!>t$KJKJKJKJKJKJKKJKJKJKKJKJKJWKJKJKKJKJKKJKKJKJKKJKt!Kt#Kt+It#It!IIt!IIJIJIJIJIJIIJIJ=JIJIJIJIJIJIt2OOLt*KJKKJKKKKKLKKKLKLKLLKLLLMLMMMMNt*CEEFLLKK?KKJKt*Vt5>A@@@@?@Bt:HHt!>JIt$It!Vt!IIHIItDHIIIIIIIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKKKKKKKLJKKKKKKKKJKKt!KKJKJKJKJKKKKKJKKt:>t0KJKKKLLLLLLXLLLLLLONPPSV[t8It!?t!Kt!KVKJKKKKLLKLKLLt/GGHGGHGHGHGHHGHHGHHGHHHHHHHHIt!=t*V>t&KKt!KKJKJKJKJKJKKJKJKJWKJKJKKJKJKKJKKJKKJKJKJKJKJKt%Kt'It$It!IJIJIJIJIJIJIIJIJIJIJIJI>IJIJIJIJIt3Vt$IJIt$KJKJKKKKKKKKKKLKLKLLKLLLLLMMMMNNt(BDEELLKL@JKKKJKt'Vt7CBA@?@@@ADt:Ft!I>t#It%Ut!HGtFIIHIIIIIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKKKLJLKKKKKKJKKKKJKJKJKJKt!KJKJKKKJKKKJKKt8>t)V>t$KJKKKKLLLLLLLLXLLLLMLPOSTVUt7HJ?t!KJKJVKJKJKKLKKLKLKLLt-GGGHGHGGHHGHGHHHGHHHHHHHHHHIHIJI>t2KJKJKJKJKJKJKKJKJKJWKJKJKKJKJKKJKKJKKJKKJKJKJKJKt!Kt1It!IJIJIJIJIJIJIIJIJIJIJIJIIJI>IJIJIt6VJIJIIt!IJKJKJKJKKKKKKKLKKLKLKLLKLLLMLMMNNOt&@AFELLL@LKLKKKt!Kt%Vt9BA?@?@?@@t:HGt!>JIt%IJVt!IFtFIIIIHIIIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKKKLJLKKKKKKKKKKJKKKt!Kt!KJKt!KJKJKKJKKJKKJKKt2It!?t)Vt#>t!KJKKKLLLLLLLLLLLXLLMLLLSSSRPQt4GJ?JKt!KJKVJKJKJKKLKKLKLKLLt+GGGGHGHGHGHHGHHHGHHHHHHHIHHIHIHt#>t2KJKJKKJKJKJKJKJKWJKJKKJKJKKJKKJKKJKKJKJKJKKJKt!Kt!Kt/It#IJIJIJIJIJIJIIJIJIJIIJIJIJIJI>IJIt7VIIJIIIIJKt!KJKKJKKKKLKKKLKKLKLLKLLLMLMMNOPt$>?@LLLL@LKLLKKKKJKt$Vt;@????@@@Dt:Et!I>t$It$Ut!FtGHIIIHIIIIIIIIIIIJIIIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKLJLKKKKKKKKKKKKKKJKt!Kt#Kt#KJKJKJKKJKJKKJKKKt0It!>JKt'Vt%?JKKKKLLLLLLLLLLLMLXLLLLLRQRQQRt2FKJ>KJKt!KVJKt!KKJKKKKLKLKLLLt)GGGGGHGHGHGHHHHGHHHHHHHIHHIHIIIIIt#>t1KJKJKJKJKJKJKKVKJKJKKJKKJKKJKKJKKJKKJKJKJKKt!KJKt#Kt-It#It!IJIJIJIJIJIJIIJIJIIJIJIJIJIJI=t8IIVIIIIHt#KJKJKKKKKKKKKKKLKKLKLKLLLLLLMMNPRt!<??KLLL@LLLLKLKKKKJKJVt>=>>??@?@t;Dt!>t!It$IJVt!FtGIHIIHIIIIIIIIIIIIIJIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKKKLKKKKKKKKKKKKKKKKKt#Kt&Kt!Kt!KKJKJKKJKKJKKKt-Ht!>Kt#Kt$Vt&KJ?KLKLLLLLLLLLLLMLLLXLLLLLSPRPOPt0FJ>KJKt!KVJKt!Kt!KKKKKKKLKLLLLt'FGGHGGHGHGHHGHHHHHHHHHHIHHIIHIIIJIt#>t2KJKJKKJKJKVKJKKJKJKKJKKJKKJKKJKKJKKJKJKJKKt!KJKt#Kt-It#IJIt!IJIJIJIJIJIJIIJIJIIJIIJIJIJIt!>t4IJIIUIIIHIt$KKJKKKKKKKKKKKLKKKLKLKLLLLLLLMLIED@LLLL@LLLLKLLKKKKKJWt?B?>>??@ADt:Dt#=t$It$VIJGtGHHIHIIIIIIIIIIIIIJIIIIJIIIIJIIIIJIIIIJIu,rKKKKKKKKKKKKKKKLJLKKKKKKKKKKLJLKKKt'Kt$IKJKJKJKJKKJKJKKJKKKKt+Ht!>t!Kt#Kt!Vt!IKJKJKKK@KLLLLLLLLMLLLLLLLLXLLLLLSPPQQt.EJ?t!Kt!KJWt%KJKJKKKKKKLKLLLMt%FGGGGHGGHHGHHHGHHHHHHIHHIHIIHIIJIIt%>t1KJKJKJKJWJKKJKJKKJKKJKKKJKKJKJKKJKKJKJKJKJKJKJKt#Kt-It#IJIt!IJIJIJIJIJIJIIJIJIJIIJIIJIJIt$>t2IIIJIHUIHIIJIKJKKJKKKKKKKKKKKKLKKKKLKLKKLKKKIFALLLL@KLLLLLLLKLLKKJWJKt??<<??@A@t;DIJ>t!It%IVt!GtGHHIHIIIIIIIIIIIIIJIIIIIJIIIIJIIIJIIIIJIu,rKKKKKKKKKKKKKKKLKKKKKKKKKKLKKKKKKKt*KJIt#KKJKJKJKJKKJKKJKKKKt(Gt#?t$Kt#Wt#It!LJKKLKL@LLLLLLLMLLLLLLLLLLXLLMLLRPQRt,DJK>JKJKt!Wt&Kt!KKJKKKKKLKLLMMt#FFGGGHGHGHGHHHHHHHHHHHHIHIHIIIIJIIt#IGGEt2KJKJKWJKJKJKKJKKJKKKJKKJKKJKKJKJKKJKJKJKJKJKJKt$Kt,It#IJIt!IJIJIJIJIJIJIJIJIIJIIJIIJIIt'>t/IIJIIHIITIIHIIKJKKJKKKKKKKKKKKKKKKKKKKKKKKKJIHDLLLL@LLLLLLLLKLLKLKWKJKt@5;>@@BBDt:Ct!I>t%It!VJIJHtFHHHIIIIIIIIIIIIIIJIIIIIJIIIIJIIIJIIIIJIu,rKKKKKKKKKKKKKKKLKKKKKKKKLKKKKKKKKKt3KKJKJKJKKJKKKJKKKKt&FKJ>t!Kt$KJVt(NKLKLL@LLLMLLLLLLLLLLLLLLLXMLLLLRPOOt*CK>Kt!Kt!Wt(Kt!KJKKKKKKKLLLMNJEFGGGHGHGHHGHHHHHHHHHIHHIHIIIHJIIt&CEt4KKVKJKJKKJKKJKKKJKKJKKKJKJKKJKJKKJKJKJKJKJKJKt#Kt-It#IJIt!IJIJIJIJIJIJIJIJIIJIJIJIIJIJIt'>t,IJIIIIIHIHUIIHIIJKKJKKKKKKJLJKKKKKKKKKKJKJKJIIGLLLL@KLLLLLLLLLLLKXKKKKKt?@=>?@ABCDFt:Bt!>t!It%IVt!HtFGIHIIHIIIIJIIIIIIIJIIIIIJIIIJIIIIJIIIJIu,rKKKKKKKKKKKKKKKLKKKKKKKKLKKKKKKLKt7KKJKJKKJKKKJKKKKKt#Ft#?t$Kt$Wt*RKLLLL@LMLLLLLLLLLLLLLMLLXLLLLLLQOQt(CJ>Kt!Kt!WJKIt(Kt!KKJKKKKKLKLLIHGGHGHGHHGHHHHHHHHHHIHHIHIIHJIIJIt!Kt!>t6KVKJKKJKKJKKKJKKKJKKJKKJKKJKJKKJKJKJKJKJKJKJKt#Kt-It#It!IJIJIt!IIt!IIJIJIJIJIJIIJIJIJIJIt(>t*IIIIIIHIIHIITIIIIJKKJKKKKJKKKKKKKJKKKJKJKt!IJHLLL@LLLLLLLLLKLLLLXLKKKMt?CA@@@ABBCDDt:Bt!>It$It#Vt!IItBIIJHIIHIIIIIIIIJIIIIIIJIIIIJIIIJIIIIJIIIJIu,rKKKKKKKKKKKKKKKLKKKKKKKLKKKKKLKKKt:KKJKKKJKKJKKKKJLJEKJ>t#Kt#KJVt!Kt)QOLLMLL@LLLLLLLLLLLLLMLLLLXLLLLLLQQt&Bt!?t!KJKJVKIt,KJKJKKKKKKKJIIHHGHHHHGHHHHHHHHHHIHHIHIHIIJIIt#KJK>t6VJKKJKJKKKJKKKKJKKJKKJKKJKKJKJKKJKJKJKJKKt!KJKt#Kt-It#It!IJIJIt!IJIJIJIJIIt!IIJIJIJIJIJIt!It'>t(IIJIIHIHIIHIIITIIHIKKJKKKJKKKKKKJKKJKJKt%HLLLL@LLLLKLLLLLLLLLXLKLKOt?DCBBABBBCCDEGt:BIJ>t!It&Ut!It@IIJIIIIIIIIIIIIIIIJIIIIIJIIIIJIIIIJIIIJIIIJIu,rKKKKKKKKKKKKKKKLKKKKKKLKKKKLKKKKKt=KKKKJKKJKKKt!It#?t%Kt#Wt!Kt(LNNMNMLLLL@LLLLLLLLMLLLLLLLLLXLLLLKKPOt$AK>JKt!KJVKt!It#It'Kt!KJKJKKJKJIIHHHHHHHHHHHHHHHHHHIHIHIHIIIIJIJKKJK?t5Vt#KJKKKJKKKKJKKJKKJKKJKKJKKJKKJKJKJKKt!KKt!KJKt#Kt$Kt#It%It!It!It!IJIJIJIJIJIJIJIJIJIJIIt!IIt!It#It'>t%IJIIIHIIHIIHIIHIUIHIIKJKKJKKKKKKJKJKJKt!Kt#IKLLL@LLLLLLLLLLLLKXLLLLSt?FGEDCCBCCCCDDEEt:At!>It%It!Vt!It=It!IJIIIIJHJHJIIIIIIIIJIIIIJIIIIJIIIIJIIIJIIIJIu,rKKKKKKKKKKKKKKKLKKKKKKLKKKKLKKLKt@KKJKKKJKKJKIJK>t#Kt$KVt!Lt)LMMMNMOLLLLL@LLLLLLMLLLLLLLLLLLXLKKKKJTt!AJ>JKt!Kt!Wt#It!It#It%Kt#Kt!Kt!IJIHIHHHHHHHHHHIHHHHIHHIHIIHIJIIJKKKK>KKt3Vt%KKKKKKJKKJKKKJKKJKKJKJKKJKKJKJKJKKJKJKt!KJKt!Kt#Kt'It#It#IJIt!IJIJIJIJIJIJIJIJIJIJIJIJIJIt#It!It(>t#IIIIIHIIHIHIIIHIIUHIIIJKKJKKKKKJKKt!Kt'LLLL@LLLLKLLLLLLLLXLLLLVt?FFFEEDCDCDCDDEEEHt:AIJ>t#It$IVt>IJIJIJIIIJIIIIIIIIJIIIIJIIIIJIIIIJIIIIJIIIJIIIJIu,rKKKKKKKKKKKKKKKLKKKKKKLKKKLKKLKKtCKKKJKKKKt#>Kt$Kt#VKJLt)LLLMNMOOLLLLLL@LMLLLLLLLLLLLLLLLLWKKJKJMJGJ>t!Kt!KVt$IJIt!It!It)Kt#IJIIIHIHHHIHHHHHHIHHHIHIHHIIIIIIJKKKK?KKJKt0Vt&KKKKJKKKJKKJKKKJKKJKJKKJKJKKJKKJKJKJKJKJKJKt!Kt#Kt)It#It!IJIt!IJIJIJIt!IIt!IIt!IIt!IJIJIt!It!It!It(>JIIJHIIHIIHIIHIIHIIHUIIIHKKJKKKKJKKt!Kt$IJLLLL?LLLLLLLLLLLLLKXLLLLNQOt=FFFFEEEDDDDDEDEFEFt:@t!>JIt$It!Vt>IIJIIJIIJIIIIJIIIIIIJIIIIJIIIJIIIJIIIIJIIIJIIIJIu,rKKKKKKKKKKKKKKKLKKKKKKLKKLKKLKKKtFLJKLKKJ>t#Kt$KVt$Mt'IKLLMMMNONOLLLLLLALLLLLLLLLLLLLLLKKKWKt%>t%KVJKIt!IJIJIt!IJIt$It'IJIIIHIHHIHHHIHHHHIHHIHHIIHIIHt!KKKK@KJKKJKt-Vt&KJKJKKKJKKKJKKJKKJKKJKKJKJKKJKJKKJKJKJKJKJKJKt!Kt!Kt+It!It!It!IJIJIt!IJIJIJIJIJIJIJIJIJIt!It!It!It!It(I>IIHIIHIHIIHIIHIIHIIUIHIIJKKKKKKJKt'ILLLL@LLLLLLLLKLLLLLXLLLLLNONNt;FFFFFFEEEDEDEEEEFFFHt7GGFt!I>t#It%VIJKt:IIIIJIIJIIJIIIIJIIIIJIIIIJIIIIJIIIJIIIJIIIJIIIJIu,rKKKKKKKKKKKKKKKLKKKKKKLKKLKKLKKKtINLt!>Kt%Kt!VKJ?OLLOt$HJKKLLMMNNNONOLMLLLL@LLLLLLLLLLLLLKKKJKVt$>t&Wt#IJIJIJIIJIJIt!It!It$IJIJIIIHIHIHHIHHHIHHIHHIHIHIHIHIKKKKK?KLKJKKJKt+Vt&KJKJKKJKKJKKJKKJKKJKKJKKJKKJKJKJKKJKJKJKJKJKJKJKt!Kt-It!It!IJIt!IJIJIJIJIJIJIJIJIJIt!IJIt!It!It!IJIt(II=IHIIHIIHIHIIHIIHIIITIIIIHLLKKKJKt%IJLLLL?LLLLLLLLLLLLLXLLLKKLMNNOPt9GHGFGFFFEFEEDFEEEFFFFGt5GHHHIIt!>JIt%IJVt!Kt:HIIJIIJIIJIIIJIIIJIIIIJIIJIIIIJIIIJIIIJIIIJIIIJIu,rKKKKKKKKKKKKKKKLKKKKKKLKKLKLKLKtJOJKJ>t!Kt%Wt#@t#PLPt!FIKKLLLNMNNNOOOOLLLLL@LLLLLLLMLKLKKKKKt#VJ>t&Vt%IIJIIJIIJIIJIJIt!IJIt!IIJIIIHIHIHIHHIHHIHHIHIHIHIHIHKKKKK?KKKLKJKKJKt)Vt%KJKt!KKJKKJKJKKJKKJKKJKKJKJKKJKKJKJKJKJKJKKJKJKt!KJKt%Kt#It%IJIt!IJIt!IJIJIJIJIJIt!IJIJIJIJIt!It!It!IJIIt#IJKt!IIJH=HIIHIHIHIIHIIHIIIIHUIIHJILKKKKt#It#LKL@LLLLLLLLLKLLLLXLLLLJKLMMNOOOt7GGGGGFGFFFEEFEFEFFEGFGGHt3FGHIHJKJIJ>t$It#VJIJLt8HIIIJIIJIJIIJIIJIIIJIIIJIIIJIIIJIIIJIIIJIIIIJIIJIu,rKKKKKKKKKKKKKKKKKLKKKKLKKLKLKLKtJOt!>JKt$Kt!Vt!At(Ot!KLKLMLNMNOOPOONNLLLLL@LLLLLMKLLKKKJKt+Vt$IJIJIIIIIIJIIJIIJIJIJIJIIJIIIIIHIHIHIHHIHHIHIHHIIHIIHJKKK?KKKKKLKKKJKJKt&Vt%Kt!Kt!KKJKJKJKKJKKJKKJKKJKJKKJKJKKJKJKJKKJKJKJKJKJKJKt#Kt)It#IJIt!IJIJIJIJIJIt!IJIJIJIJIJIt!IJIt#IIJIJIJIt'IHIIH=IHIHIHIIHIIHIIIHIIITJIIKKKKt$IIKLKL@LLLLKLLLLLLLLLXLLLKt!KLMMNOONOt5GGGGGGFGFFFFFEFFFEGFFGGGHIt0FHGHHIHJKMt!>JIt%IJVt!Lt6HJIIIIJIJIIJIJIIJIIJIIJIIIJIIIJIIJIIIIJIIJIIIIJIIJIu,rKKKKKKKKKKKKKKKKKLKKKKLKKLKLLKKtJNKJ>t#Kt$KVt!At+MKKLLMMMNOPPPPPOMKLLLLL@MLLLKLKLJKKt,Vt$IIJIIIIIIIIIIIIJIIJIJIIJIIIIIIIHIIHIHIHHIHIHHIHIHIIIIKKK?KKKKKKLKKKKJKKt%Vt&KJKJKJKt!KKJKJKKJKKJKJKKJKKJKJKKJKJKKJKJKJKJKJKJKJKKt!Kt-IJIJIt!IJIJIJIt!IJIJIJIJIJIt!IJIt!IJIt!IIJIIt!IJIt#It!HIIHI<IHIHIIHIIHIIIIHIIHIVIJIKKKt#IIKKKL@KLLLLLLLLLLLKLXLLLIKJKKLLNNNOOONt2HHGGGGGGGGFFFGFFFFFFFGFGGHHHt.EHGHHHIIGt!St!=t%It#Vt!Lt3IIJIIJIIIJIJIJIJIIJIJIIJIIJIIJIIIJIIIJIIIJIIJIIIIJIIJIu,rKKKKKKKKKKKKKKKKKKLKKKKLKLKLLLtJNt#>Kt%KJVt!Bt/MLLMMNOPQRQRPPPJELLLLM@LKLLKKKJKt+Vt$IJIIIIIHIIIIIIIIIIJIIIJIIIJHJHIIIIHIHIHIHIHHIHIHIHIIIJLK?KKKKKKKKLKKKKKJKt#Vt&KJKJKJKt!KKJKJKJKKJKJKKJKJKKJKKJKJKJKKJKJKJKKt!KKJKJKJKJKt*It!IJIJIJIJIt!IJIJIJIJIJIt!IJIJIJIt!It!IJIIIJIJIJIJIt!IJIIIIHIH<IIHIIHIIHIIIHIIHIJIUJIJKKt#IJKKK@KLLLKLLLLLLLLXLLLLHIt!KKLMNNNOPORt1GHGHGGGGGGGFGFGFFFGFFGGFHGGHIIt+EGGGIHFt'Rt!>JIt&Ut#Mt0HJIJIJIIJIIJIJIt!IIJIJIJIIJIIJIIJIIJIIIJIIIJIIJIIIIJIIJIu,rKKKKKKKKKKKKKKKKKKKLKKKLKKLLLLtJMJK>t#Kt%Wt!Bt2NMMOQSSTSRSt$KLLLLL?LKLJKKt,Vt$IJIHIIHIIHIIIIIIIIIIIIJIIIIIIIIIHIIHIHIHIHIHIHHIHIIHKKKL?KKKKKKKKKLKKKKKJKJVt'KJKJKKt!KJKJKKJKJKJKKJKKJKJKJKKJKJKKJKJKJKJKKJKJKJKKJKKt.IIJIJIt!IJIJIJIJIJIt!IJIJIJIt!IJIt!IJIIJIIIJIJIJIJIJIIJIIHIIHH=IHIIHIHIIIHIIIIIIJUIt#KJIJKJK>LJLLKLLLLLLLLKXLLLLHIIIJKKLMNNOOPPPPt/GGGHGHGGGGGGGFGFGGFFGGFGGHGHHHIt*CEHGFt*Rt!=t&It!Vt!Mt-IIJIIJIIJIJIJIJIt!IJIt!IIJIJIJIIJIIJIIJIIIJIIIJIIIJIIIJIIJIu,rKKKKKKKKKKKKKKKKKKKKKLKKLKLKLMtIMt#>JKt$KJVt#Ct5QQVVVUSPt%NLLLLKL?KKJKt.Vt!IIJHIHHIHIHIIHIIIIIIIIIIIJHJHIIIIHIIHIIHHIHIHIHIHIHKKKK?LKKKKKKKKKKLKKKKKVKt(KJKKJKJKJKJKJKJKKJKJKJKKJKKJKJKJKKJKJKJKKJKJKJKJKJKKJKKt.IJIJIIt!IJIJIJIt!IJIJIJIt!IJIJIt!It!IIIIJIIJIIJIIJIJIIIIIIIHIHIH=IHIHIIIHIIIIIIIJIVt(K>KKKKKLLLKLLLLLXLLLLGHIIIt!KLNNNOOPPPPPt-GGGGHGGHGGGGGGGGFGGGFGGGGGGHHHHIt(BGFDt-Qt#>t!It%Ut!Nt+HJIIJIJIJIIJIJIt#It!It!IJIJIIJIJIJIIJIIIJIIIJIIJIIIJIIIJIIJIu,rKKKKKKKKKKKKKKKKKKKKKLKKKLKLKLKJKtFLJK>t$Kt$Wt!Ct8`ZXWVt(SLLKKLK>Kt1UJIIIHHHHIHHIHIIHIIIIIIIIIIIIIIIIHIIHIIHIHIHHIHIHIHKKKK?KKKKLKKKKKKKLKKKKWKJKt'KJKKJKKJKt!KKJKJKJKKJKJKJKKJKJKKJKJKKJKJKJKJKJKKJKJKKJKt.IJIJIJIJIJIt!IJIJIJIJIJIt!IJIt!It!IIIJIIIJIIIJIIJIIJIIIIIIHIIHIHI=HIHIIHIIIIIIIJIt!Vt'>KJKKKKLKLLLLLXLLKLIIIHHIIIKJMMNPOPPPPPOPt*GHHGGHGHGHGGGHGGGGGFGGGGGGGHGGHHIIt&AFBt1Qt!>It%It!Vt!Nt'HJIJIIJIJIIJIJIt!It!It$It!IJIJIJIJIIJIIJIIJIIIJIIJIIIJIIIJIIJIu,rKKKKKKKKKKKKKKKKKKKKKKKLKKKLKKKKKJKtDLt!>Kt&KJVt!Dt8_[ZXSt)^DLKKKJK>t0IIUIIHIGHHHHIHHIIHIIIIIIIIIIIIHIIIIHIIHIHIHIHIHHIHKKKK?KKKKKKLKKKKKKLKKKWKKKt%Kt!KJKJKKKJKJKJKJKKJKJKJKKJKJKJKKJKJKJKKJKJKJKKJKJKJKJKKJKt.IJIJIJIJIJIt!IJIJIJIt!IJIJIJIt#IJIIIIJIIIJIIIJIIIJIIIIIIIHIHIHIIH=HIIHIIIIIIIJIt$VHKKt!>t!KJKKKLKLKLLXLLLLHHIHHHIHJIJLOOPPPPPPPPPOt(GGHGGHGHGHHGGHGGGGHGGGGGGGGGHGHHHHIILt!?@t4QIJ>t#It%VJIOt%HJIIJIIJIIJIJIJIJIt&It#It!It!IJIIJIJIIJIIIJIIJIIJIIIJIIIJIIJIu,rKKKKKKKKKJLJLJLJLKKKKKKKKKLKKKKKJKKt!Kt@Kt!K>t#Kt$VJKGGt8`[]_t)^t#HKJKt#>t-IJIIITHHHHGHHHIHHIIHIIIIIIHIIIIIIIIHIIHIIHIHIHHIHHKKKK?KKKKKKKKKKLKKKKLKWKKLt$Kt#KJKKJKKKJKKJKJKJKJKJKJKKJKKJKJKJKKJKJKJKJKJKKJKJKJKKJKJKt/IIJIJIt!IJIJIJIt!IJIJIJIt!IJIt!IIJIIIIIJIIIJIIIJIIIIIIIIIHIIHHIHII<IHIIIIIIIJIt&OOL>t$Kt!KKKLLKLXLLKLHHHHHHHHIHIIKPQQPQPPQPPQSt'FGGHGHGHHGHGHHGGHGGHGGGGGHGGHGHGHHHHIJN5t7Pt!=t'IVt#Ot!HIIJIIJIIJIJIJIJIJIt!It!Kt#It$IJIJIJIJIIJIIJIIJIIJIIJIIIJIIIJIIJIu,rKKKKKKKJLJKKKKKKKKKKKKLKKKKKKKKKJKJKKJKt?Kt!>t!Kt$KJVt!Et8SYZ[^t)^t%IKt$>t,IIIIIHHTHGHGHHHHIHIIHIIIHIIIIIIIHIIIIHIIHIIHHIHIGKKKK?KKKKKKKKKKKKLKKKKXKKKKKt!Kt#KKJKJKKKJKKKKt!KJKJKKJKJKJKKJKJKJKKJKJKJKKJKJKJKJKJKKJKJKt/IIt!IJIJIJIJIJIt!IJIJIt!IJIt!IJIIIIJIIIIJIIIIJIIIIIIJHIIIIHIHHIHIHI=HIIIHJIJIt(V>t&KJKKKKKLWLLLIJHHHHHHGHGIHDJTSSQQPQPPQQQQt$GGHGGHGHHHGHHHGHGHGHGHGGHGGGHGHGHGHHHGGFAt8PIJ>t$It$VJILKJIIIJIIJIIt!IJIJIJIt!IIJKKt'IJIt!IJIJIIJIIJIIJIIJIIJIIIJIIIJIIJIu,rKKKKKKKJKKKKKKKKKKKKKKKKKKKKKKKKJKJKJKKKt@K>t$Kt#VJKJEt8WWYZ^t(^t.>t)IJIIIHHHHTGGHGHGIHHIHIIIHIIIIIHIIIIIIHIIIHIHIHIHIIKKK?KKKKKKKKKKKKKKLKKWKLKKKKt!KJKt!KKJKKJKKKKKJKKJKJKJKJKKJKJKJKKJKJKJKKJKJKJKJKJKKJKJKJKJKt/IIt!IJIJIJIt!IJIJIJIt!IJIt!IJIIIJIIIIJIIIIJIIIIIIJIIIIHIIIHIHHIHHIIH=IIHJIJIt2KJKKKWKLLLHIIHHHHHGGHEt%VSRQQPQPPQPQQt!EGGHGHHHHGHHHHHGHHGHGHHGGHGHGHGHGHGHHGGGFCt8Ot#>It&IVt!Kt!IIIJIIJIJIJIJIt!IIt%KJKt$It#It!IJIJIIJIIJIIJIIJIIIJIIIJIIJIIJIu,rKKKKKJKKKKKKKKKKKKKKKKKKKKJKKKKJKKJKKJKKKt@>Kt&KVt!HHt8YWWWUPOt&^t0>t'IIIIIHHHHGHSHGHGGHHIHIIHIIIHIIIIIIIIHIIIIHIHIHIHIKKK?JLKKKKKKKKKKKKKKKXKKKLKKJKJKJKJKKJKKJKKKJKKKKKKJKJKJKJKJKKJKJKJKKJKJKJKJKJKKJKJKJKJKJKJKt/IJIJIJIJIt!IJIJIt!IJIJIt!It!IIIIIJIIIIIJIIIIIIJIIIIIIIIIHIIHIHHHHIIHI=HJIJIt4KJKWKKLKIIHIHHHGHGFt'SRQQQPPPPPPPQRDFFHHHHHHHHHHHHHHGHHHGHHGHGHGHGHHGHGHHGGGFFHt8OJI>t$It#Vt#IJIIIJIIJIJIt!IIt*Kt(It#IJIJIIJIIJIIJIIJIIIJIIIJIIJIIIJu,rKKKKKJKKKKKKKKKKKKJLJKKKKKKKKJKKJKJKJKKJKKJKt9It!?t$Kt$VJKFt8QUUUUTQOLKt#^t3>t$IJIIHIHHHGHGHGTGHGGHGIIIHIIHIIIIIIHIIIIIIHIIHIHHIKKJL>KKKKKKKKLKKKKKKKWLKKKKKKKKJKKJKJKKJKKKJKKKKKKKJKKJKJKJKJKKJKJKJKKJKJKJKKJKJKJKJKJKJKJKJKt/IJIJIJIt!IJIJIJIt!IJIt!IJIJIIJIIIIIJIIIIIJIIIIIIIIIIIIIIIHIHIHIHHHHIIH>IJIt6KVKKKLHHIHIHHGHFt)OQQQQPPPOPOOONHHIHHHHIHHHHIHHHHHHGHHHHGHHGHHGHHGHHGHGGGGGGt8Nt!>JIt'Ut!IIIIIJIIt!Ht/Kt(It#IIt!IIJIIJIIJIIJIIIJIIIJIIJIIIJu,rKKKKKJKKKKKKKKKKJKKKKKKKKJKKKJKKJKJKJKJKJKJKKJKt6It!>t!Kt$KVt#Gt8TTTUSSQONMKG^t6>t!IIIIHIHHHGHGGHGHSHGGHGIHIIHIIHIIIIIIIIIIIHIIHIHHKKJK?KKKKKKKKKKLKKKKKWKKLKKKKKKKJKKKJKKJKKJKKKKKKJKKKKKKJKJKJKJKJKKJKJKJKKJKJKJKJKJKJKJKJKJKJKt/IJIJIJIt!IJIt!IJIJIJIt#IJIIIIIJIIIIIIJIIIIIIJIIIIIIIIHIIIHIHIHHHHHIHJI>It6VKJKJIJIHHIHGHGt,RQQPPPOPONOMMt!HIIIHIHHIHHIHHHHHHHHHHHGHHGHHHHGHHGHGHGGGGt8NJIJ>t%It!Vt!IHHIIJHt4Kt&It$IJIJIIJIIJIIJIIJIIIJIIIJIIJIIIJu,rKKKJKKKKKKKKKKJKKKKKKKJKKKKJKKJKJKJKt!KJKt!KJKKJKKt2HJKJ>t$Kt#VJKIHt8VTTSSSQPONPRt9=JIIHIHHHGHGHGGHGHGTGHGHGIHIHIIIIIIIIIIIIIHIIHIIIKJK?KKKKKKKKKKKKKKLKWKKKKLKKKKKKJKKKKJKKJKKKKKJKKKKKKKKKJKKt!KKJKJKJKJKKJKJKJKJKJKJKKt!KJKJKJKt/IJIJIt!IJIJIt!IJIt!IJIt!IIJIIIIIIJIIIIIIJIIIIIIIIIIIIIIIIHIHIHIHHHHGJIJI>t5Vt!KJHIIHIHHHGt.OPPPPPOOONNMLKt!IIIIIHIHIHIHHHIHHHHHHHHHGHHHHGHHHHGHGHGGGt8LKt!>t!It%VIt!FFt9Kt$It%IJIJIIJIIJIIJIIIJIIJIIIJIIJIIIJu,rKKKJKKKKKKKKJKKKKKKKJKKKKJKKJKJKJKt!Kt!Kt#KJKJKKKJKKt/Ht!>JKt&KVt!Ht8PSSTSRRRPPPOOt8IJI=IHIHHGHGHGHGHGHGGHSHGHGGIIIHIIIIIJIIIIIIHIHIHKKK?KKKKKKKKKKKKKKKKWKLKKKKLKKKKKKJKKKKJKKKKJKKKKKKKKJKKKKKKJKJKJKJKJKKJKJKJKKJKJKJKJKJKJKt!KJKt/IJIt!IJIt!IJIJIJIt!It!IJIIIIJIIIIIIJIIIIIIIIJIIIIIIIIIHIIIHIIHHIHHHHHIt#>t3Vt$HHHIHHIGt1QPPPOOONNMMLLt#IJIIHIIIHIHHIHHIHHHHHHHHHHHHHGHHHHGHHGHGIt8Mt!=t&It!Vt!Bt;Kt!It&IJIJIIJIIJIIJIIIJIIJIIIJIIJIIIJu,rKKKJKKKKKKKKJKKKKKKJKKKJKKKJKJKJKt!Kt'KJKJKJKKKJKKKt,GJK>t$Kt#Vt!KHt8SRTSRSRQQQPQt9IJIIH=HHHGHGGHGHGHGHGGHGTGHGHGIIHJIIIIJIIIIIIHHHKKKK?KKKKKJLJLJLKKKKWKKKLKKLKKKKKKKKJKKKKKKJKKKKKKJKKKKKKKKKKKJKt!KKJKJKJKKJKJKJKJKJKJKJKJKt!KJKt.It!It!IJIt!IJIt!IJIt!IJIJIIIIIIJIIIIIIJIIIIIIIIIIIIIIIIIIIHIIHIHIHHIHHHt$>t1Vt#IHGHHIIGt3NPOPOONNNMLMKKt#IJIIIIHIIHIHIHHIHHHHHHHHHHHHHHHHHHHHGHHHt8Lt#>t!It%Vt!BtFIIJIIJIIJIIJIIIJIIJIIIJIIJIIIJu,rKKKJKKKKKKJKKKKKKJKKKKJKKJKKJKJKt,KJKJKKJKKJKKKKKt(Gt#>JKt%KVt#It8USSSSRRQQQQNt9IIIIHI<GHHGHGHGGHGHGHGGHGHSHGHGHIIIIJIIJIIJHIHHJKKK?KKKJKKKKKKKKKKKXKKKKKLKKLKKKKKKKKKKJKKKKKKJKKKKKKKKKKJLJKKKKJKJKJKKJKJKJKJKJKJKJKJKJKJKt!KJKt.It!It!It!IJIt!IJIJIt#IIIIJIIIIIIJIIIIIIIIJIIIIIIIIIIIIHIIIIHIIHIHIHHIHIt$>t/LONKJHFFHGt7PPOONOMNMLLLKJKJIJIIIIIIIIHIHIHHIHHHIHHHHHHIHHHHHHHGHHHHt8KKt!=t(Ut#CtEIIJIIJIIJIIJIIIJIIIJIIJIIJIIIJu,rKKKJKKKKKKJKKKKKJKKKJKKKJKKJKt!Kt!Kt!IJIt%KKt!KKJKKJKKKKKKKt%FJK>t&Kt!VJKIt8PRSSRSRRRQQRt<GHIHHG<GHGHGHGGHGHGHGHGHGSHGHGHGJIt!It!IIIIHIKJK>KKKKKKKKKKKKKKKWKKKKLLKKLKKKKKKKKKKKKKKJKKKKKKKKJLJKKKKKKKKKKKJKJKJKJKJKJKKJKJKJKJKt!KJKt!Kt!Kt-It!It#IJIt!IJIt!IJIJIJIIIIIJIIIIIIJIIIIIIIIIIIIJHJHIIIIIIIHIIIHIHIHIIHIIt$>t/OQt!HDCt9NOONONMMMMLKKKt$IJIIIIIIIHIHIHIHHIHHIHHHHHIHHHHHHHHIHHIt8Kt!>t$It$Vt!CtEIIJIIJIIJIIJIIIJIIIJIIJIIJIIIJu,rKKJKKKKKKJKKKKKJKKKKJKKJKKJKJKt#Kt#IJIHt$LJKt!KKJKKJKKKKKKKLt#Ft!>JKt&VKt;RSSRSRSRRQQOt<BBSHGHHG;HGHGHGHGHGGHGHGHGGTGHGHHHKIt$IIIHJKJ?JKKKKKKKKKKKKKKKWKKKLKLKKLKKKKKLJLJKKKKKKKKKKJKKKKKKKKKKKKKKJKKKKJKJKJKKJKJKJKJKJKJKJKJKt!Kt#Kt-It!It#IJIt!IJIt!It!IIIJIIIIIIJIIIIIIIIJIIIIIIIIIIIIIIIIIHIIIIHIIHIIIHIIIIt#>t0Vt#CBt:PNONNMMMLLLKKJKJIt!IIIIIIIIIHIHIHIHHIHHIHHIHHHHIHHHIHHHIt8Kt#>It'Ut!DtEIJIIIJIIJIIJIIIJIIIJIIJIIJIIIJu,rKKJKKKKKJKKKKKKJKKKJKKJKKJKJKt!Kt&IIIt)LKt!KKJKKKKKKKKKLEJK>t%Kt!Vt!Kt9URSSSRSRRRRt<EDEt!MHGHGH;HGGHGHGHGGHGHGHGHGTGHHIHIKt#IIIIKJK>KJKKKKKJLJKKKLKVLKKKLKLKKLKKKLKKKKKKKKKJKKKKKKKKKKKKKKJKKKKKKKKKKKJKJKJKJKJKJKKt!KKt!KJKt!Kt#Kt-It#It!It!It!IJIt!IJIIIIIJIIIIIIJIIIIIIIIIIJHJIIIIIIIIHIIIIIIHIIIIHIIIIIIIIt#>t/Vt#DAt:MONNMNMLLLLKKKt%IIJIIIIHIIIHIHIHIHIHIHHHIHIHHHIHIHHIHt9KIJ>t$It#Vt!DtFIIIJIIIJIIJIIIJIIIJIIJIIJIIIJu,rKJKKKKKKJKKKKJKKKKJKKJKKJKKt!Kt#KJIt!IJIt.LKJKJKKKKKLt#>t!Kt&Wt!Kt8PRRSSSRSRRROt<BBt%GGHGHG<GGHGHGHGHGGHGHGHGHTHIHIIJKt!IIt!K>JKJKKJKKKKKKKKKWKKKKLLKLKLKKLKKKKKKKKKKKKKKKKKKJLJKKKKKKKKKKKKKKJKKKKJKKt!KKJKJKJKJKJKJKt#Kt!Kt.It#It#IJIt!It!IJIIJIIIIIJIIIIIIIJIIIIIIIIIIIIIIIIIIIIIIIIIIHIIIIIIHIIJIIHt$>t/VJIJCCt:ONNMMMMLLKKKKKt#It!IIIIIIIIIHIIHIHIHIHIHIHHIHIHHIHIHIIIt;>JIt'VIJEtEIIIJIIIJIIJIIIJIIIJIIJIIJIIIJu,rKJKKKKKKJKKKKJKKKKJKKJKKJKJKt!Kt&It!It3LKKKKLLJK>t&KJVt#Lt8RSRSSSSRSRSt<EDEt&CGHGHGH;GHGHGHGHGHGGHGHHHHUIIIIJKJIt#>JKJKJKJKKKKKKKKWKKKKLKLLKLKKLKKKKKKKKLJLJKKKKKKKKKKKKKKKKKKKKJKKKKKKKKKJKJKJKJKJKJKKt!KJKt!Kt!Kt0It#It!It!It!It!IIIIJIIIIIJIIIIIIIIIIJIIIIIIIIIIIIIIIIIIHJHIIIIIIIIIIIIJIIHt$>t/UJIJ=t:MNMMNLMLKLKKKJKt#IJIJIIIIIIIIHIIHIHIIHIHIHIHIHIHIHIIHIIt:IJ>t&IJVt!EtEIIJIIIIJIIJIIIJIIIJIIJIIJIIIJu,rKJKKKKKJKKKKKJKKKJKKKJKJKJKJKt#Kt!It#It9QMt!>JKt&VKJKKt8TSSSSSSSRRPt<BBt)<HGHGHG<GHGGHGHGHGGHHHHIHIUJIt'>t!Kt!KJKKKKKKJKWKKKLLLKLKLKLKKKKLKKKKKKKKKKKKKKKKKKJLJKKKKKKKKKKKKKKKKJKKKJKJKJKJKJKJKJKt!Kt#Kt1It#It!IJIt#IIJIIIIJIIIIIIJIIIIIIIIIIIIIIJHJHJHJHJHIIIIIIIIIIIIIIIIJIIIIIIt#DDt,IJVIJIDDt:NNMMMLLKLKKKJKt$IJIIJIIIIIIHIIIHIIHIHIIHIIHIHIHIIIIHIt9It!>t!It%VJIFtEIIJIIIIJIIJIIIIJIIJIIJIIJIIIJu,rKJKKKKKJKKKKJKKKJKKKJKKJKJKJKt*It9St!?t&Kt!Vt!Mt8ORSRSTSSTRTt<EDEt)2JNHGGHGH;HGGHGHGHGHHHHIIIIIVt$IK>t%KJKJKJKKKKWKKKLLKLLKLKKLKKLKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKKKKKJKJKJKJKJKJKJKJKt!Kt4It!It!It!It!IIIJIIIIIJIIIIIIIIJIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIJIIIIIIIIt$>t+IJIJVIJI?t:MMMMLLLLKKKKKt&IJIIJIIIIIIIHIIIHIIHIIHIIHIIIHIIIIIIIt8It!=t'IJVt!FtDIIJIIIIJIIIJIIIJIIJIIJIIIJIIJu,rKJKKKKJKKKKJKKKKJKKKJKKJKJKt!Kt)It9St!>t#Kt%Wt!Mt8RQSSSSTTTRPt<CAt)2t$HGGHGH;HGHGHGGHHHHHIIIJIt!Vt!ECt'Kt!KJKKKWKKKKLLLKLKLKLKKLKKKKKLKKKKKKKKKKKKKKKKKKKKKKKKJLJKKKKKKKKKKKJKKJKJKJKJKJKt!KJKt6It!It!It!IIJIIIJIIIIJIIIIIIIIIIJHJIIIIIIIIIIIIIIIIIIIIIIIIIIIIIIJIIIIIIJIIt$>t(It!IJIJUt!I@t9LMLMLLLKLKKJKKt$IJIJIIJIIIIIIIIHIIIIHIIIHIIIHIIIIIIIIIt8Ht!>t#It%Vt!FtDIJIIIIIJIIIJIIIJIIJIIJIIIJIIJu,rKJKKKKJKKKKJKKKKJKKJKKJKKJKt!Kt)It9RKJ>t&KJVt!LLt8SRSRSTUUUSt<GDCt)2t&AGHGHG<GHGHGHHHHIIIIIt%VCEt)Kt!KKVKKKKMLKLLKLKLKLKKKKLKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKKKKt!KKt!KKt!KJKt8It!It!IJIIJIIIJIIIIIIJIIIIIIIIIIIIIIIIIIIIJHIIJHJHIIJIIIIIIIIJIIIIIIIIJIIt%>t&IJIJIt!IVIJIAt:MLMLLKLKKKKKt'IJIIJIIIIIIIIIIIIHIIIIHIIIIIIIIIIIIIt8IIt!=t(Ut!GtEIIIIIIJIIIJIIIJIIJIIJIIIJIIJu,rKJKKKKJKKKKJKKKKJKKJKKJKKJKt$Kt&It:Rt!>JKt&VKJNt8OQQRSSTUWZt=EFFGt'2t);GHGGH;HGHHHHHIIIJIt3KJKVKKKLLLLLKLKLKLKKLKKKKKKLKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKKKKKKJKJKJKJKJKJKt:It!IJIJIIJIIIIJIIIIIIIJIIIIIIIIIIIIIIIIIIIIIIIIIIJIIIIIIIIJHIIIIIIJIIJIIt%>t$It!IJIJIt!IUt!IBt9LLLLLKLKKKKJKt&IJIIJIIJIIIIIIIIHIIIIIIIIHIIIIJIIIIJIt8Gt!>t%It!Vt!GtEIIIIIIJIIIJIIIJIIJIIIJIIJIIJu,rKJKKKKJKKKKJKKKJKKKJKKJKKJKtEQt!?t&Kt!Vt!Ot8QPRRRRTUWZt<HFFGHIt%2t)A>ARHGGHG<HGIHIIIIIt5KVJKKLLLLLKLKLKLKKLKKKLKKKKKKKKKKKKKLJLJLJLJLJLJLJLJLJKKKKKKKKKKKKJKKKKJKJKJKJKt<It!IIJIIIJIIIIJIIIIIIIIIIJIIIIIIIIIIIIIIIIIIIIJIIIIIIIIIIIIIIIIIIIJIIJIt&>t!IJIJIJIt!IJIVIJICt:MLKLLKKKKKJKt%It!IJIIIJIIIIIIIIIIIIIIIIIIIIIIIIJIIJIt8Gt!>JIt'Ut!HtDIIIIIIJIIIIJIIJIIIJIIJIIJIIJu,rKJKKKKJKKKJKKKJKKKKJKKJKKKtFQt!>t!Kt%VJKJOt8RQQQRRSTUUSt;FGGGGIIJLt!2t);;t#LGHGHH<HHIIIJIt5VJKJKLMLKLLLKKLKLKKKLKKKKKKLKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKKJKJKJKJKt=IJIIJIIIJIIIIJIIIIIIIIIIIIIIIIJHIIJIIIIIIIIJIIIIHIIIIIIIIIIIIIJIIIJIJIt'=t!IJIJIJIJIJIJUt!IDt9KLLLKKKKKKJKt&IJIJIJIIIIJIIIIIIIIIIIIIIIIJIIIIJIIJIt8GJIJ>t%It!Vt!HtDIIIIIIJIIIIJIIJIIIJIIJIIJIIJu,rKJKKKKJKKKJKKKJKKKKJKKJKKKtFPKJ>t&KJVt!Pt8NPPQPRRRRSSQNOt8HFGGHGHIIHE>t)@?At%EHHGIH<IJIIt6Vt!KLLLLKLLKLKLKKLKKKKLKKKKKKKKKKLJLKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKKKKJKKJKJKt>IJIJIIIIJIIIIIIJIIIIIIIIIIIIIIIIJIIIIIIIIJIIHIIIIIIHJHIIIIJIIIIIJIIJIt'I>IJIJIJIJIt!IJIVIt!Dt:LLKLKKKJKJKt&It!IIJIIJIIIIJIIIIIIIIIIJIIIIJIIIJIJIt8HHt!>JIt&Vt!HtDIIIIIIJIIIIJIIIJIIJIIJIIJIIJu,rKJKKKJKKKJKKKKJKKKKJKKJKKKtFPt!>JKt&VJKPt8OPPPPQQRQRQPOOPt7FGGGGHGHHHFDHIt&B@>t'BGHIHII=JIt5Vt#LKLLLKLLKKLKKLKKLKKKKKKLKKKKKKKKKKKKKKKKKKKKLJLJLJLKKJLJLJKKKKKKKKKKJKKJKKt@IIJIIIIJIIIIIIJHJIIIIIIIIIIIIJIIIIIIIIIIHJHIIIIIIIIIIIIIIIIIIJIIJIIt!It%IJ>IIJIJIt!IJIJIJVIJIFt9KLKKKKKKJKt(IJIJIJIIIJIIIIJIIIIIIIJIIIIJIIJIJIJIt9FIJ>t(Ut!ItDIIIIIIIJIIIJIIIJIIJIIJIIJIIJu,rKJKKKJKKKJKKKKJKKKKJKKKJKKtEOJK>t&Kt!Vt!Qt8PPOPPPQQPQPPOONMNt4GGGGGGHGHHGGFHIIKt$=ABt)<IHIJII>t4Vt$LLLKLKLKLKLKKLKKKKLKKKKKKKKKKLKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKJKt@IIJIIIIJIIIIIIIIJHJIIIIIIIIJIIIIIHIIIIIIIHIIIIIIIIIIIIIIIIIIJIIJIIt!It%IJIJ=JIJIJIJIJIt!IVIt!Ft:LKKKKKJKt!Kt#It!It!IIJIJIIIJIIIIJIIIIJIIIJIIJIJIIt!It9Et!>t#It%Vt!ItDHIIIIIIJIIIJIIIJIIJIIJIJIIJu,rKJKKKJKKKJKKKKJKKKJKKKKJKKtEOt!>t!Kt%VJKJQt7MNOPOPOPPPPPOONNNMLNt2FFGGGGGHGHHGGHIIJLt!A?@t)7t!LIIJIt!>t2Vt#KLKLLKKLKLKKLKKKLKKKKKKLKKKKKKKKKKKKKKKKLKKKKKKKKKKKKKKKKKKKKKKKKKKKKJKKKKtBIIIIIJIIIIIIIIIJIIIIIIIIJIIIHIIIHIIIIIIHIIIIIIIIIIIIIIIIJIIIIJIIJIt!It$IJIJ=JIJIJIt!IJIt!IVIt!Gt9KKKKKJKJKt'IJIt!IIJIIJIIJIIIJIIIJIIIJIIJIJIJIt!It9Et!I>t'IVtGHIIIIIIIJIIIJIIJIIJIIJIIJIJu,rKJKKJKKKKJKKKJKKKKJKKKKKJKtENKJ>t&KJVt!Rt8NNOOOOOPOOPOONNNNMMLMMt/GFGFGGHGHGHGHHHIIIJKM;;t)A@t%It$>t0Vt#KKLKKLKKLKKLKKLKKKKLKKKKKKKKKKLKKKKKKKKKKKKKKKKLJLKKKKKKKKKKKKKKKKKKKKJKKKKtBIIIIJIIIIIIIIIJIIIIIIIIIHIIIIIIHIIIIIIHIIIIIIIIIIIIIIIIJIIIIJIIJIJIt!It#IJIJI>JIJIJIJIt!IJIVJIJHt:KKKKJKt*IJIJIJIJIIJIIJIIJIIIJIIJIIJIJIJIt#It:Dt!>t#It$VtEIJIHJHJIIIIJIIJIIJIIJIIJIIJIJu,rKJKKJKKKKJKKKJKKKKJKKKKKJKtENt!>JKt&Vt!St8ONNONOOOOONOONNNMMMMLMLMt,GGGFGGGGHGHGHHHHIHIIIHB?t)7t'It%>t.Vt#LKKLKKKLKKKLKKKKLKKKKKKLKKKKKKKKKKKKKKLKKKKKKKKKKKKKKLJLKKKKKKKKKKKKKKJLJKKtBIIIIJIIIIIIIIJIIIIIHIIIHIIIIIIHIIIIIIHIIIIIIIIIIIIIIIIJIIIIJIIJIJIJIt!It!IJIt!=JIJIJIt!IJIJIJVIt!It9KJKKt!Kt'It!IJIJIJIJIIJIIJIIJIIJIIJIJIJIJIt#It;Dt!=t(VtCIJIJIIIIIJIIIJIIJIIJIIJIIJIIJIJu,rKJKKJKKKJKKKJKKKKJKKKKKKJKtDMJK>t&Kt!Vt!St7LNMNNONNONOONNNNMMMMMMLLMLMt*EGFFGGGHGHGHHHHHHIHIHGEEGIt&A@t)It#>t-Vt#KKLKKKKLKKKKLKKKKKKLKKKKKKKKKKLKKKKKKKKKKKKKKLKKKKKKKKKKKKKKLJLJLKKKKKKKKKKtCIIJIIIIIIIIJIIHIIIIHIIHIIIIIHIIIIIIIHIIIIIIIIIIIIIIIIJIIIIJIIJIIJIJIt!It!It!IJI>IJIt!IJIJIt!IVJIt<KJKJKt&It!It!IJIJIJIJIIJIJIIJIIJIJIIt!IJIt!It=Ct!>t&It!Vt!Kt=It!IJIIIJIIIJIIIJIIJIIJIJIIJIIJIJu,rKJKKJKKKJKKKJKKKKJKKKKKKJKtDMt!>t!Kt%VJKJSt7MMNMNNNNNNNNNNNNMMMMLMLMLLMLMt'GEGFGFHGGHGHGHHHIHHIHHGFGHHt&7t)It#>t.Vt#LLJLKKKKKKKKKKLKKKKKKKKLKKKKKKKKKKKKLKKKKKKKKKKKKLKKKKKKKKKKKKKKKKLJLKKKKKKtDIIIIIIIIIIHIIIIHIIIIHIIIIHIIIIIIHIIIIIIIIIIIIIIIIIIJIIIIJIIJIIJIJIJIt!It!IJIJI>It!IJIJIt!IJIJVIt!Kt:Kt+It!IJIJIJIJIJIJIIJIJIIJIJIJIJIt!It?Ct#>JIt&Vt!Kt;It!It!IIJIIIJIIIJIIJIJIIJIJIIJIIJIJu,rJKKKJKKJKKKKJKKKKJKKKKKKKtEMt!>t'KVt!Tt8MNMMMNNMNNNNMNMNMMMLMLMLLMLLMLMt%DFFFFGGHGHGHHHHHHHIHHHGHGHIIt!KJA@t)It#>t-Vt#KKLKKKKKKKKKKKKLJLKKKKKKKKKKKKLKKKKKKKKKKKKLKKKKKKKKLKKKKKKKKKKKKKKKKLKKKKKKtDIIIIIIHIIIHIIIHIIIIHIIIIHIIIIIIHIIIIIIIIIIIIIIIIIIJIIIIJIIJIIJIIJIt!IJIt!It!IIJ>IJIJIt!IJIJIJVJIJLt;Kt#It$It#IJIt!IJIJIIJIJIJIIJIJIJIJIt!It#It#Kt:CIJ>t'IVt!Lt:It!IJIJIJIIJIIJIIJIIJIIJIJIIJIJIIJIJu,rJKKKJKKJKKKJKKKKJKKKKKKKKtELt!>JKt&Vt!Ut7LLMLNMMMNMNNMMNMMMMMLMLLMLLLLMLNNt#FDFFFGGGHGHHGHHHIHHHHHHHHHHIIIIIF@t)It#>t.Vt#KKLKKKKKKKKKKKKLKKKKKKKKKKKKKKLKKKKKKKKKKKKLKKKKKKKKKKKKLKKKKKKKKKKKKLKKKKKKtDIIHIIIHIIIHIIHIIIIHIIIHIIIIIHIIIIIIIIIIIIIIIIIIIIJIIIIJIIIJIIJIJIJIJIJIt!IJIt!I>IJIt!IJIJIt#IVIt!Mt=It$It!It!It!IJIJIJIJIJIIJIJIJIJIt!It!It'Kt9Bt!>t!It%Vt!Lt:IJIJIJIJIIJIJIIJIIJIJIIJIIJIJIJIIJIJu,rJKKKJKKJKKKJKKKJKKKKKKKKKtEKKJ>t&KJVt!OKLMt4LLMLMMMMMMNMMNMMLMMMLMLLLLLLLMLMMLOJBDFFGGGGHGHHHHHHHHHIHHHHHHIHIIHHGFHIt'It#>t-Vt$KKLKKKKKKKKKKKKLKKKKKKKKKKKKLKKKKKKKKKKKKKKLKKKKKKKKKKKKLKKKKKKKKKKKKLKKKKKKtDIHIIHIHIIHIIHIIIHIIIHIIIIIHIIIIIIIIIIIIIIIIIIIIIIJIIIIJIIIJIIJIJIJIJIt!IJIt!IJIJ=JIt!IJIt!It!IVJIJNt;It!It!It!It!It!IJIJIJIJIJIJIJIJIJIt!IJIt$It!Kt#Kt8BIJ>t(VJIMt:IIJIJIJIJIIJIJIIJIIJIJIJIIJIJIJIIJIJu,rJKKJKKKJKKJKKKKJKKKKKKKKKtDKt!>t!Kt&VJKKKKKLLMt1LLLMLMMMMMMMMMMLMMLMLLMLLLLLLLLLLKLIFFGGGGGHGHHHHHHHHIHHIHHHHIHIHIHHHHHIIt%IIt!?t.Vt#KKJKKKKKKKKKKLJLKKKKKKKKKKKKKKLLKKKKKKKKKKLKKKKKKKKKKKKKKLKKKKKKKKKKKKLKKKKKKtDHIHIHIIHIHIIHIIHIIIHIIIIHIIIIIIIIHJHJHJHJIIIIIIIIJIIIIJIIJIIJIIt!IIt!IJIJIt!IJIJ=t!IJIt!It!It!IVIJOt:IJIJIt!IJIt!It!IJIJIt!IJIJIJIJIJIJIt!It!It(Kt!Kt7At!>t%It#Vt!Mt9IIJIIJIJIJIIJIJIIJIJIJIIJIJIJIIJIJIJu,rJKKJKKKJKKJKKKJKKKKKKKKKKtDKt!>t'KVt!Ht$NKLKMMt.LLLLMLLMMMMLMMLMMLMLLLLLLLLLKLLLKKt!HGGGGHHGHHHHHHHHIHHIHHIHHIHIHIIHHHIIIt$IHt!K>JKt+Vt$KKJKKKKKKKKKKKKKKKKKKKKKKKKKKKLKKKKKLKKKKKKKKKKKKKKLKKKKKKKKKKLKKKLKKKLKKKKKKtDHHIHIHHIIHIHIIHIIIHIIIHIIIIIIIHIIIIIIIIIIJIIIIIIIJIIIJIIIJIIJIJIJIJIJIJIJIt!IJIt!=JIt!IJIt!It!IVJIJPt9IIIJIJIt!IJIt!IJIt!IJIJIJIJIJIt!IJIt!It!It(KJKKt7CHt!=t(VJINt9IIIJIIJIJIIJIJIJIJIJIIJIJIJIIJIJIJIJu,rJKKJKKJKKKJKKJKKKKJKKKKLKtG>JKt&Vt!It(PMLKLt*KKLKLMLLMLMLMLMMLLMLLLLLLLLKLLKKLKt#HHHGHHHHGHIHHHHIHHIHIHIHHIIHIHIHIIHIJIt!KGIJKJ>Kt#Kt(Vt$KJKKKJKKKKKKKKKKKKKKKKKKKKKKKKKLKKKKKKKKKKKKKLKKKKKKKKKKKKLKKKKKLKKLKKKLKKKLKtDHHHHIHIHHIIHIHIIHIIIHIIIIIIHIIIIIIIIIIIIIIIJIIIIIJIIIIJIIJIIJIJIJIJIJIJIt!IJIt!IJ=JIt!It!IJIt!IVJIJQt8IIIIIJIt!IJIt!It!IJIJIJIt!IJIJIJIt!It!It#It%Kt!KKJKt2GIIIHHt!>t%It!Vt!Nt9IIIIIJIJIIt!IIJIJIJIJIJIJIJIIJIJIJIJu,rJKKJKKJKKJKKKJKKJKKKKKKLKtG>t&KJVt!It'KMMKKLJKLt'KKKLLLLLLLMLMLLMLLLMLLLKLLKLKLKKKKt!IIIHHHHHHHHHHIHHIHIHIHIHIHIIHIIHIIIIIIIt!IHJKJ>Kt#Kt!Kt%Vt%KJKJKKKKJKKKKKKKKKKKKKKKKKKKKKKKKKKLJLKKKKKKKKKKKKKKKKLKKKKKKKKLKKLKKLKKLKLKLtDHHHHHHHIHIHIHIIHIIIHIIIIHIIIIIIIIIIIIIIIIIIIJIIIIIJIIJIIJIIJIIJIJIJIJIt!IJIt!IJIJI>It!It!It!It!IVt!IRt5IIIIIJIJIJIJIt!IJIt!IJIt!IJIt!IJIJIt!It!It#It%Kt!KKKKt/GHIIHIJIKt!>It'Vt!Nt9HIIJIIJIIt!IIt!IJIJIIt!IIJIJIJIJIJIIu,rJKKJKJKKJKKKJKKKJKKKKKKKKt!Kt@It#>JKt&Vt*KLKLKKKKKJKLt$KJKLKLLLLLMLLMLLLLLLLLLKLKLKLKKKJKt!IJHIHHIHHHHIHIHHIIHIHIHIIHIIIIHIIIIHJIIJIIIKt!?t#Kt!Kt!Kt#Vt%KJKJKKJKKKKJKKKKKKKKKKKKJLJLKKKKKKKKKKKKKKKKKKKKKKLKKKKKKKKKLKKKLKKLKKLKLKLLLtDGHHHHHHIHHIIHIHIIHIIIHIIIIIIIIHJHJHJIIIIIIIIJIIIIJIIIJIIIJIJIJIIJIJIt!IJIJIJIt!IJI>JIt!It!IJIt#Ut!ISt3IIIJIIIJIIJIt!IJIt!IJIt!IJIt!IJIJIt!It!It!It$It$Kt!KKKLt,EIIHIIIHIJKMt!>t(VIt!Ot8HIIIIJIIt!IJIJIJIJIJIJIJIJIJIJIJIJIIu,rJKJKKJKKJKKJKKJKKKKJKKKKKJKt!Kt>It!>t'KJVt*KJKKKKKKKKJLJKLIJKKLKLLLLLLLLLLLLLLLLKLLKKLKKKKKJKt!IIIIHIHIHIHIHHIIHIHIIIHIIHIIIIIIHIIIJIIIJIIKJ?t#Kt!Kt!Kt#Wt'KJKJKKJKKKKJKKKKKKKKJKKKKKKKKKKLJLKKKKKKKKKKKKKKKKKKKKKKLKKKKKLKKLKLKKLLKLLMtDGGHHHHHHIHIHIHIHIIIHIIIIIHIIIIIIIIIIIIJIIIIIIJIIIIJIIJIIJIIJIJIJIIt!IJIJIJIt!IJIt!I>It!It!It!It!IVt!St1IIIJIIIJIIJIJIJIJIt!IJIt!IJIt!IJIt!It!IJIt#It$It%KJKJLKLt(CHIHIIJIIIGt#St!>t#It%Vt!Ot7IHIIIJIIJIJIt!IJIt!IJIJIJIJIJIJIJIJIIu,rJKJKKJKKJKKJKKJKKJKKKKJKKJKKt#Kt<Ht!>Kt'Vt!Kt+KJKKKKJKKLKKJKKKKLLKLLLLLLKLLLLLLKLKLKKLKKKJKJKJIJIIIIIHIHIIHIHIIHIIHIIIIIHIIIIIIIIIIIJIIIIKt!?t!Kt#Kt!Kt!KVJKJIJKt!KJKJKKJKKKKJKKKKKKJKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKLKKKKKKLKKLKKLLKLKLLLLLtBHHGHHHHHHHIHIHIHIIHIIIIHIIIIIIIIIIIIIIIIIIJIIIIJIIIJIIIJIJIIJIJIJIJIJIJIJIt!IJIJIt!I>JIJIt!It!It#Ut!IUt-IIJIIJIIIJIIJIJIJIJIt!IJIt!IJIt!IJIt!It!It!It#It$It%Kt!KKLMt%BFBt/SIJ>t(VIJPt3IJIJIIIIIJIJIJIt!IJIt!IJIt!IJIJIJIJIJIJIIu,rJKJKKJKJKKJKKJKKJKKKJKKJKKJKJKt!Kt;Ht!>t'KVt!Kt(IIt!KJKKJKKKKLKKKKLKKLLKLLLKLLLLKLLKLKLKKKLJKKKJKt#IIJIIHIIIHIIHIIIHIIIIIIHIIIIIIIIJIIIIJIIIt$?t!Kt!Kt#KJKJVKt&KJKJKJKKJKKKKJKKKKJKKKKKKKKKKKKKKKKKKKKJLJLJLJLJLKKKKKKKKKKLKKKLKLKKLLKLLLLLMtBGGHHGHHHIHHIHIHIIHIIHIIIIIIIIHJHJHJIIIIIIIIJIIIIJIIJIIJIIJIIJIJIJIJIJIJIJIJIt!IJIt!I>JIt!It!It!It!Ut#Ut+IIIJIIJIIJIIJIIJIJIt!IJIt!IJIt!IJIt!IJIt#IJIt$It#It*KLPt!6t4Rt!>t#It$Vt!Pt/IJIJIJIJIIJIIJIJIt#IJIt#IJIJIJIt!IJIJIIt!IIu,rJKJKKJKJKJKKJKKJKKJKKJKKJKKJKJKJKt;Gt!>JKt&Vt!Lt'HHIt!KJKJKKKKKLKLKKLKLKLLKLKLLLKLLKLKKLKKLKKJKKJKt$IJIIIIIIIIHIIIIHIIIIIIIIIIIIJIIIIIIJIIJIIt#?t!Kt#Kt!Kt#WJKt%KJKt!KKJKKJKKKJKKKKKJKKKKKKKKJKKKKKKKKKKKKKKKKKKKKKKKKKKKKLKKKKLKKLKLKLLLKLMLLLt@HHGGHHHHHHHIHIHIHIIIHIIIIHIIIIIIIIIIIIJIIIIIIJIIIJIIIJIIJIIJIJIJIJIJIJIJIJIt!IJIt!IJIJ>It!It!It!It#Ut!PPt(IIIIJIIJIIJIIJIJIIt!IIt!IJIt!It!IJIt!It!It!It!It#It$It'It!IHDt7RJI>t(Vt!Pt*IJIt!IJIt!IJIJIIJIJIt#It!It#IJIt!IJIJIJIt!IIt!IIu,rJKJKJKKJKJKKJKJKKJKKJKKJKJKKJKJKJKt:Gt!>t'KVt!IMt&EHIt!KJKJKJKKLLLLKLKLKLKLKLKLLKLKLKLKKKLKKKKJKKt!Kt!IJIJIIIIIIIIIIIHJHIIJHJIIIIIIJIIIJIIIJIIJIt!K>t!Kt!Kt#Kt!KVJKt#Kt#KJKJKKJKKJKKJKKKKJKKKKKKJKKKKKKKKKKKKJKKKKKKKKKKKKKKKKLKKKKLKKKLKLKLKLLLLLLMMt@GGGHHGHHHIHHIHIHIHIIIIHIIIIIIIIIIIIIIIIIIJIIIIJIIIJIIJIIJIJIIJIJIJIJIJIJIt!IJIJIt!IJIJ>It!It!It#It!Ut#Wt&IIIIIJIIJIIJIIJIJIJIIt!IJIt!IJIt!IJIt!It!It!It!It$It#It'It!IIGGt7Qt!>t(Ut!Qt&IIt!IJIt!IJIt!IJIJIJIt#It#It$It!It!IJIJIJIt!IIt!IIu,rJKJKJKJKKJKJKJKKJKKJKKJKJKKJKJKKJKt:Ft!?t(Vt!At+LJKt#KJKMMLLKLKLKLKLKLKLKLKLKKLKKKKKKKKJKKt'IIJIIIIIIIIIIIIJHJIIIIIJIIIJIIJIIJIIJIJIt!K>JKt#Kt!Kt#WJKt$Kt!KJKJKJKJKKJKKKJKKJKKKKKKJKKKKKKJKKKKKKKKKKKKKKJLJLJLKKKKKKKKLKKLKKLKLLKLLLLMLMLt>HGGHGHHHHHHHIHIHIHIIHIIIIHIIIIIIIIIIJIIIIIIJIIIIJIIJIIJIIJIIJIJIJIJIJIJIJIJIt!IJIt!IJIt!>IJIt#It!It!VIt!RPt#HIIJIIIJIIJIIJIJIJIIt!IJIJIJIt!It!It!IJIt!It!It#It#It$It%It#IIIHHt7Qt!>JIt&Vt!MNJIIJIJIJIJIt!It!It#IJIt!It#It'It!It#IJIJIJIJIJIt!IIu,qKKJKJKJKJKJKKJKJKJKKJKKJKJKKJKKKJKt9Ft!>t'KVt#At4OMMLLKLKLKLKLKKLKKLKKLKKKKKKKKJKJKt&IJIJIIIIJIIIIIIIIJIIIIJIIJIIJIJIJIIJIJIJIKJ>t!Kt!Kt#Kt!KVJKt#Kt!Kt!KJKJKJKKJKKJKKKKJKKKJKKKKKJKKKKKKKKJKKKKKKKKKKKKKKKKKKKKLKKKKLKLKLKLLKLLMLMLNt>FGGHGHHHHHHIHHIIHIHIIIHIIIIIIIIIIIIIIIIJIIIIJIIIIJIIJIIJIIJIJIJIJIJIJIJIJIt!IJIt!IJIt!IJ>It!It!It#It!VIJPSJGJIIIIJIIJIIJIJIJIIt!IIt!IJIt!IJIt!IJIt#IJIt#It!It#It$It&It!IJIIHIt7Pt#>t(Ut!MKJIJIt!It!It!It!It$IJIt+It$It!IJIt!IJIJIJIJIJIu,qKKJKJKJKJKJKJKJKKJKJKJKKJKJKKKJKKKt9Et!>JKt&Vt!Bt5MMMLLLKLKLKKLKKLKKKLKKKKKKKKJKKJKt'IJIJIIJIIIIJIIIIJIIIJIIJIJIIt!IIt!IIt!IIJKJ>Kt$Kt!Kt#KVJKt!Kt!Kt!KJKt!KKJKKJKKJKKJKKKKJKKKKJKKKKKJKKKKKKKJLJKKKKKKKKKKKKKLKKKKLKKLKLKLLKLLMLMLMMt<GGGGHHGHHHHIHHIHIHIIHIIIIHIIIIIIIIIIJIIIIIIJIIIJIIJIIIJIJIIJIJIJIJIJIJIJIJIt!IJIJIt!It!IJ>It!It#It#IJVJIJQLKIJIJIJIIJIJIJIIJIJIt!IIt!IJIt!It!It!IJIt#IJIt#It#It%It%It#IJIIIIt8Pt!>JIt&Vt!Kt!It#It#It!IJIt&IIt%Kt)It#IJIt!IJIJIJIJIJIu,qKKt!KKt!KKJKJKJKJKJKJKJKKJKKJKKKKKt9Et!>t(Wt!Bt5MLMLKLLKKLKKLKKKLKKKKKKKKKKJKKJKt(IJIJIIJIIJIIIIJIIJIIJIJIJIJIt!IJIt!IJIJIKt!>Kt#Kt#Kt!KVt!Kt!Kt!Kt!KJKJKJKJKKJKJKKKJKKKJKKKJKKKKKJKKKKJKKKKKKKKKKJKKKKKKKKLKKKKLKKKLKLKLLKLLMLLMLMMt:GGGHGHGHHHHIHHHIIHIHIIIHIIIIIIIIIIIIIIIIJIIIIJIIIJIIJIIJIJIIJIJIJIJIJIJIJIJIt!IJIt!IJIt!It!=t#It!It#IJVJIJNLKt#It!IIJIJIJIJIJIJIt!IJIJIt!It!IJIt#IJIt#It!It#It$It'It#IJIIJIt8Ot!>t(Vt!IJIJIt%It#Ht/Kt(It$IJIt!IJIJIJIJIJIu,qKKt!KJKJKJKJKJKJKJKJKJKJKKJKKJKKLKt9Dt!?t(Vt!Ct5LMLKLLKLKKKLKKKKKLKKKKJKKKKJKJKt)IJIJIIJIJIIJIIJIIJIJIJIt!IJIt#It!It!IJIKJ>Kt$Kt#Kt!KVJKt#Kt!Kt!KJKJKJKJKKJKKJKKJKKJKKKJKKKJKKKKJKKKKKKJKKKKKKKKKKKKKKKKKKKKLKKLKKLKLLKLLLLMLMLMMt8GGHGGHHGHHHHIHHIHIHIIHIIIIHIIIIIIIIIIJIIIIIJIIIJIIJIIJIIJIIJIJIJIIt!IIt!IJIJIt!IJIt!It!IJIt!>IJIt$It!It!VJIMKKJKIt!IJIt!IIt!IJIJIJIt!IJIt!IJIt#IJIt!It!It#It#It%It&It$It!IIt9Ot!>t%It!Vt!HJIHtHIJIt!IJIJIJIJIJIu,qKJKJKJKJKJKJKJKt!KJKJKJKJKKJKKKKKLt9Dt!>t&KJVt!Ct5LLLKLKLKKKLKKKKKKKKKKKKJKKJKKt#Kt#It#IJIJIJIJIIJIIJIJIJIJIt!It#It$It#It%>Kt#Kt#Kt#KVJKt!Kt!Kt!Kt!KJKJKKJKJKJKKJKKJKKKJKKKJKKKKJKKKKJKKKKKJKKKKKKKKKKKKKKKKKLKKLKKLKLKLLLLLLLMLMMMt6GGGHGHGHHHHHHIHHIHIHIIHIIIIIIHJHJIIIIIIIIJIIIIJIIJIIJIIJIIJIJIJIIJIJIt!IJIJIJIt!IJIt!IJIt#IJ=t#It#It#IJVJILKKt%IJIt!IJIJIJIt!IJIt!IJIt#IJIt!It!It!It#It#It$It(It%It!It9Ot!=t(Vt!EtKIJIt!IJIJIJIJIJIu,qKJKJKJKt!KJKJKJKt!KJKJKJKJKJKKKKLLt9Ct!>Kt'Vt!Dt5LKLKLKLKKKKKKKKKKKKKKJKKJKKt!Kt'It!IJIJIJIJIJIJIJIJIJIt!It$It(It&?t$Kt!Kt$Wt!Kt!Kt!Kt!KJKt!KKJKJKJKJKKJKKJKKJKKKJKKJKKKKJKKKKJKKKKKKJKKKKKKKKKKKKKKLKKLKKLKLKLLLLLLLLLMLMKMt2GHHGHHGHHHHHHHHIHHIHIHIIIIHIIIIIIIIIIIIIIJIIIJIIIJIIJIIJIIJIJIJIIJIJIJIJIt!IJIJIt!IJIt!It!IJIt#=t!It$It!IJVt!ILKt%It!IJIJIt!IJIt!IJIt!It!It!It!It!It!It#It!It%It'It)It:Nt!>t'IVt!FtKIJIJIJIt!IJIJIJIu,qKJKJKJKt!KJKt!KJKt!KJKJKJKt!KKKKKKKt!KKt3Ct!>t(KVt!Dt5KLKLKKKKKKKKKKKKKKKJKKJKKJKt!Kt%It!It!IIt!IJIJIJIJIJIt!It#It3?t#Kt#Kt#KVt!Kt!Kt!KJKt!KJKJKJKJKJKJKKJKKJKKJKKJKKJKKKJKKKJKKKKJKKKKKKJKKKKKKKKKKKKLKKKLKLKKLLKLLLLLLLLMLLLKMt.GIHHGHHHGHHHHHHIHHIHIHIIHIIIHIIIIIIIIIIJIIIIIJIIIJIIJIIJIIJIIJIJIJIJIJIJIJIJIt!IJIt!IJIt!It!It!It!=t#It#It#IVt!IKKt&IJIJIt!IJIt!It!It!It!It!It!It!It!It!It#It$It)ItDNt!>It(Vt!FtJIJIJIJIt!IJIJIJIu,qKJKt!KJKt!KJKt!KJKt!KJKt!KJKJKJKKKt!KJKt!KJKKt-BJK>t(Vt!HGt5KKLKKKKKKKKKKJKKKKJKKJKJKJKt!Kt#It#IJIJIJIJIJIt!IJIt!It!It*Kt*K>t$Kt!Kt$KVJKt#KJKt!Kt!KJKJKJKJKJKJKJKKJKKJKKJKKJKKJKKKJKKKJKKKKJKKKKKKJKKKKKKKKKKLKKKLKKLKLKLLKLLLLLLLLLLLLKMt*GIHHHHHHHHGHHIHHHHIHIHIHIIHIIIIIHJHJHJIIIIIIJIIIIJIIJIIJIIJIIJIJIJIJIJIJIJIJIJIt!IJIt!It!IJIt!It!It!>It!It#It#IJVt$KJIt#IJIt!IJIt!It!It!It!It#It!It!It!It!It!It%It&It,Kt;LKt!>t(Vt!FtJIJIJIJIt!IJIJIJIu,qKJKt!KJKt!KJKt!Kt!Kt!Kt!Kt!Kt!KJKJKt!KJKt#KKt!KJLt(Bt!>t'KVt!Et6KKKKKKKKKJKKKKJKKJKKJKJKJKt!Kt#It!It!IIJIJIJIt!It!IJIt$It&Kt!Kt$Kt&K>t!Kt$Kt#KJVt!KJKt!Kt!Kt!KJKJKJKJKJKJKJKKJKJKKJKKJKKJKKJKKKJKKKJKKKKJKKKKKKJKKKKKKKKLKKKKLKKLKLKLLKLLLLLKLLLLKLLJKt&IJHHIHHHHHHHHIHHHHIHHIHIIHIIHIIIIIIIIIIIIIIIJIIIIJIIJIIJIIJIIJIJIJIIJIJIt!IIt!IJIt!IJIt!IJIt!It!It!It!>It#It#It$Ut'It!IJIt!It!It!It!It#It!It#It!It!It!It!It#It(It)Kt&Kt8KLt!>t#It$Vt!GtJIJIJIJIt!IJIJIJIu,qKJKt!Kt!Kt!KJKt#KJKt#Kt#Kt$Kt!Kt#Kt#KJKJKJKKt!KLt#At!?t(Vt!Ft6KKKJKKKKJKKJKKJKKJKKt!KJKt#Kt!It#IIJIIJIJIt!It!It!It#It'KJKJKt!Kt#Kt!Kt!>t!Kt$Kt#KVt!Kt!Kt!Kt!KJKt!KJKJKJKJKJKJKJKKJKJKKJKKJKKJKKJKKJKKKJKKKKJKKKKKJKKKKKKKKKLKKKKLKKLKLKLLKLLLKLLKLLKLKKKt&IIIHIHHHIHHHIHHHHIHIHIHIHIIIHIIIIIIIIIIIIIJIIIIJIIIJIIJIJIIJIIJIJIJIJIJIJIJIt!IJIJIt!It!It!IJIt!It!It#=t#It$It#Ut%It!IJIt!It!IJIt#It!It#It#It#It!It!IJIt$It%It.Kt!Kt#Kt7KKt!>t(Vt!GtJIJIJIJIt!IJIJIJIu,qKJKt#KJKt!Kt!Kt#Kt!Kt%Kt)Kt%Kt!KJKKJKJKJKIJFt!>t(Wt!Ft6KJKKJKKJKKJKJKKJKJKJKt!KJKt&IJIJIIJIIIJIt!It#It$It'KJKKJKKt#Kt!KJKt!>JKt$Kt$KVt!Kt!Kt!Kt!KJKt!KJKJKt!KKJKJKJKJKJKKJKKJKKJKJKKKJKKJKKJKKKKJKKKKKKJKKKKKKKKLKKKKLKKLKLKLKLLKLLKLKLKLKKKKt$IIIIHIHIHHIHHHIHHIHIHIHIIHIIHIIIIIIIIIIIIJIIIIJIIIJIIJIIJIJIIJIJIJIIt!IJIJIJIt!IJIJIt!It!IJIt!It!It!It#=t#It$It#VIt#It!IIt!IJIt!It!It#It#It$It!It#It!IJIt!It&It/Kt!KJKt!Kt7KKt!>t%It!Vt!HtJIJIJIJIJIt!IJIJIu,qKt!Kt!Kt!Kt!Kt!Kt$Kt#Kt%It,Kt#KKJKJKt(>t(Vt!Gt6Kt!KKJKJKJKJKJKJKJKt!Kt!Kt'IJIJIIIIIIJIt#It$It*KJKLKJKJKt#KKKt!>t!Kt#Kt%KVt!Kt!Kt!Kt!KJKt!KJKJKJKt!KKt!KKJKJKJKKJKJKKJKKJKKJKKJKKKJKKKJKKKKKJKKKKKKKKKKLKKKKLKLKKLKLLKLKLKLKLKKKKKt$IIIIHIHIHIHIHHIHIHIHIHIIHIIIHIIIIIIIIIIJIIIIIJIIIJIIJIIJIJIJIIJIJIJIJIJIJIt!IJIt!IJIt!IJIt#IJIt!It!It#=t#It%It#Ut#IJIIJIJIJIt#It!It$It#It$It#It!IJIt!It#It4KKJKJKJKt8Kt!>t(Vt!HtJIJIJIJIJIJIt!IJIu,qKt!Kt!Kt!Kt#Kt!Kt%Kt&IJHt/LKJKt%KJLt!>t%Kt!Vt!Gt7Kt!Kt!KJKJKt!KJKt!KJKt%KJIt#IIJIHIHJIJIt%It-KJLLLJKt#Kt!LKt!>Kt%Kt$KJVt!Kt!Kt!KJKt!Kt!KJKJKt!KJKJKJKJKJKJKKJKJKKJKJKKJKKJKKJKKJKKKKJKKKKJKKKKKKKKKKKKLKKKLKKLKLKKLKLKLKKLKKKKKt$IIIIIHIHIHIHIHIHIHIIHIIHIIIHIIIIIIIIIIIJIIIIJIIJIIJIIJIIJIJIJIIt!IIt!IJIJIJIt!IJIt!It!It!IJIt!It!It!It#=t$It$It#VJIJIIIJIIJIJIt#It#It%It$It$It!It!IIt!It*It(Kt#KKKJKKJKt8Kt!>t(Vt!HtJIJIJIJIJIJIt!IJIu,qKt!Kt#Kt!Kt#Kt#Kt+IIt:PKJ>t(Vt!Ht8Kt$Kt!Kt!Kt!Kt!Kt!Kt)IIJIIHHHIJIt*It(Kt!LNNt(Nt#>Kt$Kt%KVt!Kt#KJKt!Kt!Kt!KJKt!KJKJKJKJKJKJKJKJKJKKJKJKKJKJKKJKKJKKKJKKJKKKKJKKKKKKKKKKKKKKKLKKKLKKLKLKKLKKLKKKKKLt$HIIIIHIIHIIHIHIHIIHIIHIIIIHIIIIIIIIIIJIIIIJIIIJIIJIIJIJIIJIJIJIJIJIJIJIJIt!IJIt!It!It!IJIt!It!It!It!It$=t#It%It!VJIJIIIIIIJIJIt$It#It'It$It$IJIJIIt%It1KJKKKKJKKKt8Kt!>t!It%Vt!ItJIJIJIJIJIJIt!IJIu,qKt!Kt#Kt!Kt$Kt&Kt%It!It:Pt!>t'KVt!Ht>Kt$Kt!Kt!Kt$Kt%IJIJIIIHHEt:RPt(Mt!K>t%Kt$KJVt!Kt!Kt!Kt!Kt!Kt!KJKt!KJKJKt!KKt!KJKJKKJKJKJKJKKJKJKKJKKJKKJKKJKKKKJKKKKKKJLJKKLKKKKKKLKKLKKKLKKLKKKKKLKKt$IIHIIIIHIIHIIHIIHIIHIIIHIIIIIIIIIIIIIJIIIIJIIJIIJIIJIJIJIIJIJIJIJIt!IJIJIJIt!It!It!IJIt!It!It!It!It#It!I>t$It$It!Vt#HHIIIIJIJIt$It&It'It%It!IJIHt9LKKKKKKKt;>t(Vt!ItJIJIJIIt!IJIt!IJIu,qKt#Kt#Kt!Kt$Kt.It9Pt!>t)Vt!It7It)Kt#Kt$Kt+IJIIIHHGt:QQt(Lt!K>t$Kt%KJVt!Kt!Kt!Kt!Kt!Kt!KJKt!KJKt!KJKJKJKJKJKJKJKJKJKJKKJKJKKJKJKKJKKKJKKKJKKKKJKKKKKKKKKKKKLKKKKLKKKLKKKLKKKKKKt$IIIIHIIIIHIIHIIIHIIIHIIIIIIIIIIIIIIIIJIIIJIIJIIJIIJIJIIJIJIJIJIt!IJIJIJIt!It!It!IJIt!It!It!It!It#IJIt$=t$It&IVt#HHHIIIIt!It&It(It(It#IJIIt9LKKKKKKKt;>t#It%VtLIJIJIIt!IJIt!IJIu,qJKt!Kt#Kt#KtLOt!>t%Kt!Vt#It6It!It+Kt%Kt)It!IIIIHHt:QQt(Lt#>t#Kt%Kt!Vt!Kt!Kt!Kt!Kt!Kt!Kt!KJKt!KJKJKJKt!KJKJKJKJKJKJKKJKJKJKKJKJKKJKKJKKKJKKKJKKKKKKKKKKKKKKKKKKLKKKKKLKKKKKKKKt$IIIIIIHIIIIHIIIIHIIIIIIHIIIIJHJIIIIIJIIIJIIJIIJIIJIJIJIIJIJIt!IJIJIJIt!IJIt!It!It!It!It!It!It!It!It#It#=t%It%IVt#GHGIIIt!It)It-It%It!It9KKLKKKKJKt8It!>t(VtLIIJIJIJIt!IJIt!Iu,qJKt!Kt$Kt!KtLOt!>t(Vt9It!IJIJIt&Kt)Kt%It$IIJHIIt:SOt(Kt!>t#Kt'KJVJKt#Kt!Kt!Kt!Kt!KJKt!Kt!KJKt!KJKJKt!KJKJKJKJKJKJKKJKJKJKKJKJKKJKKKJKKJKKKKJKKKKKKKKKKKKKKLKKKKKKKKKKKKLt%IIIIIIIIIIHIIIIIIHIIIIIIIIIIIIIJIIIIJIIIJIIJIIJIJIJIIt!IIt!IJIJIJIt!IJIt!It!It!It!It!It!It!It!It#IJIt$=t$It'IVt!GFGIIJIt4It+It;KKKKKKKKKt7It#>t(VJIKtIIIJIJIJIJIt!It!Iu,qJKt#Kt#Kt#KtKNt!>t(Wt9IJIIJIJIt;IJIJIIt:Xt,>t#Kt%Kt!Vt#Kt!Kt!Kt!Kt!Kt!Kt!KJKt!Kt!KJKt!KJKJKt!KJKJKJKJKJKJKKJKJKJKKJKJKKJKKKJKKJKKKKKKJKKKKKKKKKKLJLKKKKKKKKKKKt$IIIIIIIHIIIIIIIIIIHJHIIJHJIIIIIIJIIIJIIIJIIJIJIJIIJIJIJIJIt!IJIt!IJIt!IJIt!It!It#IJIt#It!It!It!It#It!IJ>t%It%IVt!GEDtaKKKKKKKKKt7IJIJ>t(Vt!KtIIIJIIt!IJIt!It!Iu,qJKt#Kt$Kt#KtJNt!>t(Vt!Kt6IIJIIIIIt<It!It;Xt)It!>JKt'Kt!Vt#Kt!Kt!Kt!Kt!Kt!Kt!Kt!KJKt!Kt!Kt!KJKJKJKt!KJKJKJKJKJKJKJKJKKJKJKKJKKJKKKJKKJKKKKKKKKJKKKKKKKKKKKKKKKKKKKt$IIIIIIIIIIIIIIIIIIIIIIIIIIIIJIIIIJIIJIIJIIJIJIIJIJIJIJIJIt!IJIJIt!It!It!It!It!It!It#It!It!It!It#IJIt$I>t%It&VIJGFDtaKKKKKKKKKt7IIt!>t(Vt!KtIIIIJIJIJIt#It!Iu,qJKt#Kt$Kt$KtIMt!>t%Kt!Vt!Kt5IJIIIIIIHt[Xt(Ht#>JKt&Kt#Vt#KJKt#Kt!Kt!Kt!Kt!Kt!Kt!Kt!Kt!KJKt!KJKt!KJKJKJKt!KKt!KKJKJKJKJKKJKJKKJKKKJKKKJKKKKKKJKKKKKKKKKKKKKKJKKKt$IIIIIJIIIIIIIIIIIIIIIIIIJIIIIJIIIJIIIJIJIIJIJIJIJIJIJIJIt!IJIt!IJIt!It!It!It!It#It!It#It!It#IJIt#It!IJ>t&It%VJIJDDtaKKKKKKKKKt7IIt!=t(Vt!LtGIJIJIIJIt!It!It!IJu,qJKt$Kt$Kt#KtIMt!>t(Vt!Lt5IIJIIIIIHt[Xt(Gt!K=Kt'Kt#Vt!Kt#KJKt#Kt!Kt!Kt!Kt#KJKt#KJKt!Kt!KJKt!KJKJKt!KJKJKJKJKJKJKJKJKKJKKJKKJKKJKKKJKKKKKJKKKKKKKKJKKKKKKKt%IJIIIIIIIIIIJIIIIIIIIJIIIIIJIIIJIIJIIJIJIJIIJIJIt!IIt!IJIt!IJIt!It!It!It!It#It!It#It!It#It!It#It!It!IJ>t&It%Vt#DDtaKKKKKKKKKt8Gt!>t(Vt!LtDIt!It!IIt!IJIt#It!IJu,qt!Kt$Kt$Kt#KtHLt!>t'KVt!Lt5IIIIIJHIIt[QMKKJLt#Gt!ECt&Kt%Vt#KJKt#KJKt#Kt!Kt#Kt!Kt!Kt!Kt!Kt!Kt!KJKt!KJKt!KJKt!KJKJKJKJKJKJKKJKJKKJKJKKKJKKKJKKKKJKKKKJKKKKKKJKKKKt$IIIIIIJIIIIIIJIIIIIIJIIIIJIIJIIJIIJIIJIJIJIJIJIJIJIJIt!IJIt!It!It!It!It#It!It#It!It#It#It#It!It!It!IJ>t'It$QOt!DEtaKKKKKKKKKt8Gt!>t(Ut!Mt>It%It#IJIt!IJIt#It#IJu,qt!Kt$Kt$Kt#KtHLt!>t(Vt!Mt5IIIIIIIIIt[NMKLJKKJIIt!CEt'Kt$Vt!Kt!Kt!Kt#Kt!Kt#Kt!Kt#Kt!Kt!Kt!Kt!Kt!Kt!KJKt!KJKt!KJKt!KJKJKJKJKJKJKKJKKJKJKKJKKKJKKJKKKKJKKKKJKKKKJKKt$IIJIIIIIIJIIIIJIIIIJIIIJIIIJIIJIJIJIIJIJIJIJIJIJIt!IJIt!It!It!It!It!It#It#It!It#It#It#It!It#It!IJIJGBIt&It$OQt!EEtaKKKKKKKKKt8Ft!>t(Vt!Mt=IJIt%It!It!It!It#It$IJu,qt#Kt$Kt$Kt!KtHKt!>t#Kt$Vt!Mt5IIIIIIIIIt[MLKLKJKt!It!>t%Kt&NRt!Kt!Kt!Kt!Kt#Kt!Kt#Kt#Kt#Kt!Kt!Kt!Kt!Kt!Kt!Kt!KJKt!KJKJKt!KJKJKJKJKJKJKKJKKJKJKKJKKKJKKJKKKJKKKJKKKJKt$IJIIIJIIIIJIIIIJIIJIIIJIIJIIJIJIIJIJIJIJIJIJIt!IJIt!IJIt!It!It#It!It#It!It$It!It$It#It#It!It!It!IJCEt)It!Vt!FEtaKKKKKKKKKt8Ft!>t(Vt!Mt6It&It#It#It$It!It#It$It!u,qt#Kt%Kt$Kt!KtGKt!>t(Vt!Nt5IIIHJIIIIt[LLKKKKt&>t%Kt&PPt!Kt!Kt!Kt!Kt#Kt#Kt#Kt#Kt!Kt#Kt!Kt#Kt!Kt!Kt!Kt!KJKt!KJKt!KJKJKJKt!KKJKJKJKKJKJKJKKJKKJKKKJKKJKKKJKKt&IIJIIIIJIIJIIJIIIJIIJIIJIJIIJIJIJIJIJIJIJIt!IJIt!It!IJIt#It!It#It!It$It#It#It#It$It#It!It!It#IDDt(It#Vt!FFtaKKKKKKKKKt8Et!>t(Vt!Nt+It*It&It#It%It!It$It%It#u,qt$Kt%Kt#Kt!KtJ>t%Kt!Vt!Nt5IHIIIIJIIt[LKKKKJKt!KIJ>t#Kt(PPt!KJKt#Kt!Kt#Kt#Kt#Kt#Kt#Kt#Kt#Kt!Kt#Kt!Kt!Kt!Kt!KJKt!KJKt!KJKJKJKJKJKJKJKJKKJKKJKJKKJKKJKKJKKJKKt$IIJIIIJIIJIIJIIJIIJIJIIJIJIIt!IIJIJIt!IJIt!IJIt!It!It!It!It#It!It$It!It$It#It%It#It#It!It#It!IECt*IJVt!GFtaKKKKKKJKKKt7Et!>t(Vt!LKt*It+It%It$It$It%It&It$u,qt&Kt$Kt#KJKtJ>t(Vt!Ot5HIIIIIIJIt[KKKKJKJKJKt!=t#Kt(QOt!KJKt!Kt#Kt#Kt#Kt#Kt$Kt#Kt$Kt!Kt#Kt!Kt#Kt!Kt!Kt!Kt!KJKt!KJKt!KJKJKJKJKJKJKJKJKKJKJKKJKJKKJKKJKt$IJIIJIIJIIJIIJIJIJIIJIJIJIJIJIJIJIJIt!IJIt!IJIt#IJIt#It#It#It#It$It#It$It$It$It#It#It!It#EBt*IJVt!GGtaKKKKJKKKKKt7Et!>t'IVt!KKKt*It)It'It$It&It&It'u,qt'Kt$Kt!KJKtGIt!?t(Vt!Ot5HHIIIJIIt]KKJKJKJKJKt!=Kt+UKt!KJKt!Kt!Kt$Kt#Kt$Kt$Kt$Kt#Kt#Kt#Kt#Kt!Kt#Kt!Kt!Kt!Kt!KJKt!KJKJKJKt!KJKJKKt!KKJKJKJKKJKJKKt%IJIJIJIIJIIJIJIJIJIJIIt!IIt!IJIJIt!IJIt!It!It!It!It#It#It!It$It$It$It$It%It$It$It!It#It!I>t,Ut!HGtaKKKKJKKKKKt7Dt!>t(Vt!KJKt)It*It&It&It'It,u,qt)Kt#Kt!KKtGIt!>t(Vt!Pt5GHIIJIJIt^KJKt!KJKKt!>t+KTKt!KJKJKt#Kt#Kt%Kt$Kt$Kt$Kt$Kt#Kt$Kt!Kt#Kt!Kt#Kt!Kt!Kt!Kt!KJKt!KJKJKJKt!KJKJKJKJKKJKJKJKt&IJIIJIJIJIJIJIJIJIJIJIJIt!IJIt!IJIt!It!It!It!It#It#It$It#It%It$It%It$It%It$It#It!It#>JIt*Ut!HHtaKKJKKKKKKKt7Dt!>t(Vt$Kt)It)It(It&It3u,qt+Kt!KJKKtGHt!>t%Kt!Vt!Pt5EIIIt!It`Kt#KJKKt!>t,Vt!KJKt!Kt#Kt$Kt$Kt%Kt$Kt%Kt$Kt$Kt#Kt$Kt!Kt#Kt!Kt#Kt!Kt!KJKt!Kt!KJKt!KJKJKJKJKt!KKJKJKt$IJIJIIJIJIJIJIt!IJIJIt!IJIt!It!IJIt#It!It#It!It$It#It$It$It&It$It&It%It$It#It#It!=t,Vt!HHtaKKJKKKKKKKt7Ct!>t(Vt#Kt)It+It'It*It%Kt)u,qt-KJKJKKtFHt!>t(Vt!Qt4AtmLKKI>t,VJKt!KJKt#Kt$Kt&Kt%Kt%Kt%Kt%Kt$Kt$Kt#Kt#Kt#Kt#Kt!Kt#KJKt!Kt!Kt!KJKt!KJKt!KJKJKJKt$IJIJIJIt!IJIJIJIt!It!It!IJIt#IJIt#It!It$It#It$It$It%It%It'It%It'It$It#IJIt#=t,Vt!HItaKKJKKKKKKKt7Ct!>t(Vt-It)It*It3Kt%u,qt'IJKt$KJKKKtFHt!>t(Vt!Qt4AtmKKKI>t,VKJKt#Kt!Kt%Kt&Kt'Kt%Kt&Kt%Kt%Kt#Kt%Kt#Kt#Kt#Kt!Kt#Kt!Kt!Kt!KJKt!Kt!KJKJKt&IJIJIJIt!It!It!IJIt#IJIt#It!It#It#It$It$It%It%It&It&It)It%It&It!It!It!=t,Vt!IItaKJKKKKKKKKt7CJI>t(Vt,It+It)It/Kt%Kt#u,qt$It(KJKJKLtFGt!>t(Vt!Rt4AtmKt#>t)Kt!Vt!KJKt$Kt$Kt(Kt'Kt'Kt&Kt&Kt%Kt%Kt$Kt$Kt#Kt#Kt!Kt#Kt!Kt#KJKt!KJKt'It!IJIt!It!It!It#It!It#It#It$It#It%It$It'It&It(It(It)It$It#IJIt!>t!It)Vt#ItaKJKKKJKKLKt7Bt!>t(Vt%It&It)It-It)Kt%Kt#Kt#u,qt#It$It#Kt!KJKKJKt&Kt=Ft!>Kt'Vt!Rt4AtoKJ>t,VJKJKt#Kt&Kt(Kt*Kt'Kt)Kt%Kt'Kt$Kt%Kt#Kt$Kt#Kt$Kt!Kt!Kt!KJKt$IJIJIt#It!It#It#It$It#It$It$It&It&It(It)It+It(It&It#IJIJ>t,VJItcKJKJKKKKKLt7Bt!>t#It$Vt&It$It+It,It(Kt$Kt!Kt#Kt!u,qt#It!It(KJKJKt$Kt#KKt;Ft!>t(Vt!St4Atq>t,VKJKt#Kt&Kt+Kt+Kt+Kt'Kt(Kt&Kt&Kt$Kt%Kt$Kt#Kt!Kt!Kt$It!It!It#It#It%It$It%It&It'It(It,It+It-It%It#IIJ>t,VtfKKJKKJLKLt7At!>t(Vt$IJIt%It(It;KJKt!Kt!Kt!u,qt#It!It!It%Kt!Kt!Kt$KKJKKt:Ft!>t(Vt!St4Atq>t,VKt#Kt'Kt-Kt1Kt+Kt+Kt'Kt(Kt%Kt&Kt#Kt!Kt&It!It#It%It%It'It'It+It+It3It.It&It!IJ>t,VtfKJKJKKKKMt7At!>t(Vt#IIt!It!It*It9Kt!KJKJKt!Kt!u,qt#IJIJIJIt'Kt!Kt#KJKJKKLt9Ft!>t(Vt!St5Atq>t,VJKt&Kt7Kt3Kt2Kt*Kt+Kt&Kt#Kt&It#It&It*It*It0It5It8It%It!>t,VtgKJKJKKKLLt6At!>t(Vt!IIJIJIt!It(It;KJKJKJKKt!Kt!u,qt#IJIJIIJIt'Kt$Kt!KKKKMt9Ft!>t(Vt!MKt&KKMt+Atq>t,Vt%KtCKtDKt2Kt'KKt$IIt'It1ItCItEIt%>t,VthKt#KKLNt,GIIt&IGt!>t(Vt!IIIIJIJIt)It:Kt!KJKKKKJKt#u,qt#IJIIIIIt+Kt#KJKKKKKt+KJLt*Ft!>t(Vt~t,>t,Vt~t~t@>t,Vt~t+>t(Vt!HIIIIt!It&It=Kt!KKKKKKJKt#u,qt$IJHHIIJIt&Kt%Kt!KJKKJKt+KKt'Kt!It!>t(Vt~t,>t,Vt~t~t@>t,Vt~t+>t(Vt!HHIIIJIt&It>Kt!KKKKLKKt$u,qt&FHIIIt+Kt$Kt!Kt&Kt'Kt'KJKLt!>t(Vt~t,>t,Vt~t~t@>t,Vt~t+>t(Vt!FHIIJIt#ItCKJKJLLNt&u,qt&DHHt%IKt-Kt-Kt*KLOt!>t(Vt~t,>t,Vt~t~t@>t,Vt~t+>t(Vt!DHIIt#ItFKt!LLPt&u,qt&>t~t~t~t~t~t~t6Vt&u,et~t~t~t~t~t~tDu,et~t~t~t~t~t~tDu,et~t~t~t~t~t~tDu,et~t~t~t~t~t~tDu,et~t~t~t~t~t~tD"
	Z3.grid.m = "GTD'G~G1D,G~G1D'GTG`D'G~G1D,G~G1D'G`GeD'G~G1D,G~G1D'GeGjD'G~G1D,G~G1D'GjGoD'G~G1D,G~G1D'GoGsD'G~G1D,G~G1D'GsGuD*G~G/D,G~G/D*GuGwD*G~G.D.G~G.D*GwGzD*G~G.D.G~G.D*GzG}D*G~G.D.G~G.D*G}G~G#D*G~G.D.G~G.D*G~G#G~G%D*G~G.D.G~G.D*G~G%G~G'D*G~G.D.G~G.D*G~G'G~G)D*G~G.D.G~G.D*G~G)G~G+D*G~G.D.G~G.D*G~G+G~G-D*G~G.D.G~G.D*G~G-G~G/D*G~G.D.G~G.D*G~G/G~G1D*G~G.D.G~G.D*G~G1G~G3D*G~G.D.G~G.D*G~G3G~G5D*G~G.D.G~G.D*G~G5G~G6D*G~G.D.G~G.D*G~G6G~G8D*G~G.D.G~G.D*G~G8G~G9D*G~G.D.G~G.D*G~G9G~G;D*G~G.D.G~G.D*G~G;G~G<D*G~G.D.G~G.D*G~G<G~G>D*G~G.D.G~G.D*G~G>G~G?D*G~G.D.G~G.D*G~G?G~GAD*G~G.D.G~G.D*G~GAG~GBD*G~G.D.G~G.D*G~GBG~GCD*G~G.D.G~G.D*G~GCG~GDD*G~G.D.G~G.D*G~GDG~GED*G~G.D.G~G.D*G~GEG~GFD*G~G.D.G~G.D*G~GFG~GHD*G~G.D.G~G.D*G~GHG~GID*G~G.D.G~G.D*G~GIG~GJD*G~G.D.G~G.D*G~GJG~GKD*G~G.D.G~G.D*G~GKG~GLD*G~G.D.G~G.D*G~GLG~GMD*G~G.D.G~G.D*G~GMG~GND*G~G.D.G~G.D*G~GNG~GOD*G~G.D.G~G.D*G~GOG~GPD*G~G.D.G~G.D*G~GPG~GQD*G~G.D.G~G.D*G~GQG~GRD*G~G.D.G~G.D*G~GRG~GSD*G~G.D.G~G.D*G~GSG~GTD*G~G.D.G~G.D*G~GTG~GUD*G~G.D.G~G.D*G~GUG~GUD*G~G.D.G~G.D*G~GUG~GVD*G~G.D.G~G.D*G~GVG~GWD*G~G.D.G~G.D*G~GWG~GXD*G~G.D.GKP4GMD*G~GXG~GYD*G~G.D.GCPDGED*G~GYG~GZD*G~G.D.G=PPG?D*G~GZG~G[D*G~G.D.G8P4D4P4G:D*G~G[G~G[D*G~G.D.G3P2DCP1G5D*G~G[G~G]D*G~G.D.G.P1DOP0G0D*G~G]G~G^D*G~G.D.G'P2DZP2G)D*G~G^G~G3PKD*P~P.D.P3DeP5D*PKG~G3G~G(PWD*P~P.D.P.DoP0D*PWG~G(G~G$P]D*P~P.D.P'D}P)D*P]G~G$G}P6D~D~D~DRP6G}GzP.D~D~D~DkP.GzGyP+D~D~DMP&D*P&D~D5P+GyGvP*D~D~DJP-D*P-D~D2P*GvGuP)D~D~DGP3D*P3D~D/P)GuGtP(D~D~DEP3G#P$D*P$G#P3D~D-P(GtGrP(D~D~DBP1G*P$D*P$G*P1D~D*P(GrGqP(D~D~D?P1G/P$D*P$G.P2D~D'P(GqGoP(D~D~D:P3G4P$D*P$G.P9D~D!P(GoGoP'DDPKD*P~P0D*P6G:P$D*P$G.PvDDP'GoGmP'D;PVD*P~P0D*P1G+P!G4P$D*P$G.P~P$D;P'GmGmP&D8P[D*P~P0D*P*G2P0G&P$D*P$G.P8G!PnD8P&GmGkP'D6P_D*P$G~G*P$D*P$G8P8D*P$G.P8G#PMG!P(G(P4D6P'GkGkP&D5P.G(PMD*P$G~G*P$D*P$G8P8D*P$G-P9G#PMG!P3G(P,D5P&GkGjP&D3P1G(PMD*P$G~G*P$D*P$G8P8D*P$G-P9G#PMG!PHD3P&GjGiP&D3P)G#P)G(PMD*P$G~G*P$D*P$G8P8D*P$G-P8G$PMG!PJD3P&GiGhP&D2P(G#P-G'PMD*P$G~G*P$D*P$G8P8D*P$G-P8G$PMG!PBG$P(D2P&GhGhP&D1P(G!P0G'PMD*P$G~G*P$D*P$G8P8D*P$G-P8G$PMG!PBG&P(D1P&GhGgP&D0P'G!P4G&PMD*P$G~G*P$D*P$G8P8D*P$G,P9G$PMG!PBG)P'D0P&GgGgP%D0P=G&PMD*P$G~G*P$D*P$G8P8D*P$G,P9G$PpG+P'D0P%GgGfP%D0P>G&PMD*P$G~G*P$D*P$G8P8D*P$G,P9G$PpG+P(D0P%GfGfP%D/PAG%PMD*P$G~G*P$D*P$G8P8D*P$G,P8G%PpG+P*D/P%GfGeP%D/P&G#P;G%PMD*P$G~G*P$D*P$G8P8D*P$G,P8G%PpG*P,D/P%GeGeP%D/P&G%P:G%PMD*P$G~G*P$D*P$G8P8D*P$G,P8G%PoG*P.D/P%GeGdP%D.P&G'P;G$PMD*P$G~G*P$D*P$G7P9D*P$G+P9G%PoG)P+G!P&D.P%GdGcP%D.P&G(P;G$PMD*P$G~G*P$D*P$G7P9D*P$G+P9G%PoG(P-G!P&D.P%GcGdP%D-P&G*P:G$PMD*P$G~G*P$D*P$G7P9D*P$G+P9G%PoG'P/G!P&D-P%GdGcP%D-P%G,P;G#PMD*P$G~G*P$D*P$G7P9D*P$G+P8G&PoG&P2G!P%D-P%GcGbP%D-P%G-P;G#PMD*P$G~G*P$D*P$G7P9D*P$G+P8G&PoG&P3G!P%D-P%GbGbP%D-P'G-P:G#PMD*P$G~G*P$D*P$G7P5G!P$D*P$G*P9G&PoG%P5G!P%D-P%GbGbP$D-P)G,P;G!PMD*P$G~G*P$D*P$G7P5G!P$D*P$G.P5G&PoG$P7G!P%D-P$GbGaP%D,P,G*P;G!PMD*P$G~G*P$D*P$G7P5G!P$D*P$G4P/G&PoG#P9G!P%D,P%GaGaP%D,P%G!P)G*PhD*P$G~G*P$D*P$G7P5G!P$D*P$G9P)G'PMG$P?G!P@D,P%GaGaP$D,P%G!P,G(PhD*P$G~G*P$D*P$G7P5G!P$D*P$G?P#G'PMG0PTD,P$GaGaP%D,P$G!P/G'PdG!P#D+P$G~G)P$D*P$G7P8G!D*P$GGPMG;P'G!PBD,P%GaG`P%D,P%G!P0G&P;GJP$D*P$G~G)P$D*P$G7P8D+P#GHPMGAPDD,P%G`G`P$D,P%G!P3G$P8GMP$D*P$G~G)P$D*P$G7P8D*P$GIPLG@PFD,P$G`G`P%D+P%G#P4G$P4GPP$D*P$G~G)P$D*P$G7P8D*P$G~G6PBG#P%D+P%G`G`P$D,P$G#P7G!P1GSP$D*P$G~G)P$D*P$G6P9D*P$G~G5PBG%P$D,P$G`G_P%D+P%G!PFGVP$D*G!P$G~G(P$D*P$G6P9D*P$G~G6P@G&P%D+P%G_G_P$D+P%G#P9G!P+GWP%D+P$G~G(P$D*P$G6P9D*P$G~G7P>G(P%D+P$G_G_P%D+P$G#P9G#P(GWP)D*P$G~G(P$D*P$G6P8D+P$G~G8P<G*P$D+P%G_G_P$D+P%G!P:G#P%GWP,D*P$G~G'R!P$D*P$G6P8D*P$G~G;P:G*P%D+P$G_G^P%D+P$G#P9G[P/D*P%G~G!S:G1P8D*P$G~G<P8G,P$D+P%G^G^P$D+P%G!P9GYP2D+P$GpSXG/P+D*P$G~G=P6G-P%D+P$G^G]P%D+P$G#P9GVP6D*P$GfSmG,P$D*P$G~G>P4G/P$D+P%G]G^P$D+P$G#P9GTP9D*P%G]S}G$P$D*P$G~G?P2G0P%D+P$G^G^P$D+P$G!P9GQP=D+P$GVS~S,G!D)P$G~GAP/G.P(D+P$G^G]P$D+P$G#P9GQP>D*P$GPS~S8G!D!G!P#G~GCP-G+P-D+P$G]G]P$D+P$G!P9GRP>D*P%GJS~SBG~GDP,G(P0D+P$G]G[P%D*P>GRP>D+P$GES~SLG~G@P*G&P4D*P%G[G]P$D+P$G!P9GTP>D*P$GAS~STG~G=P(G#P8D+P$G]G]P$D+P<GUP>D*G!P$G<S~S]G~G:P@D+P$G]G]P$D*P$G!P9GUP>D+P$G8S~SeG~G8P;G!P$D*P$G]G[P$D+P<GWP>D*P$G4S~SmG~G6P=D+P$G[G[P$D+P;GXP>D+P$G0S~SsG~G3P=D+P$G[G]P$D*P<GXP>D+P$G,S~S{G~G/P:G!P$D*P$G]G]P$D*P;GZP>D*P%G(S~S~S$G~G-P9G!P$D*P$G]G[P$D+P$G#P6GZP>D+P$G%S~S~S*G~G*P=D+P$G[G[P$D*P%G%P3G[P>D+P#G#S~S~S0G~G'P>D*P$G[G[P$D*P$G'P1G^P>D*G!S~S~S6G~G%P9G!P$D*P$G[G[P$D*P$G)P/G^P>D'G!S~S~S<G~G!P=D*P$G[G[P$D*P$G*P-G_P?D$S~S~SBG|P=D*P$G[GZP$D+P$G,P*GaP=G#S~S~SFG{P<D+P$GZGZP$D*P$G/P(GaP9G$S~S~SLGxP=D*P$GZGZP$D*P$G0P&GbP6G$S~S~SRGuP=D*P$GZGZP$D*P$G2P$GcP2G%S~S~SVGsP=D*P$GZG[P$D*P;G`P/G&S~S~SZGrP<D*P$G[G[P$D*P;G`P,G&S~S~SaGoP<D*P$G[G[P$D*P;G`P(G(S~S~SeGmP8G!P$D*P$G[G[P$D*P;GaP$G)S~S~SiGlP3G&P$D*P$G[G[P$D*P;GiS~S~SoGiP0G)P$D*P$G[G[P$D*P;GgS~S~SsGgP,G-P$D*P$G[G[P$D*P;GeS~S~SwGfP(G0P$D*P$G[G[P$D*P;GcS~S~S{GdP%G3P$D*P$G[GZP$D*P<GaS~S~S~S!GaP;D*P$G[GZP$D*P<G_S~S~S~S&G_P;D*P$G[GZP$D*P<G]S~S~S~S*G]P;D*P$G[GZP$D*P<GZS~S~S~S.GZP;D*P$G[GZP$D*P<GXS~S~S~S2GXP;D*P$G[GZP$D*P<GVS~S~S~S6GVP;D*P$G[GZP$D*P<GTS~SGG-R!P$D*P$R!G-S~SGGTP;D*P$G[GZP$D*P<GSS~S=G9P$D*P$G9S~S=GSP;D*P$G[GZP$D*P<GQS~S8G@P$D*P$G@S~S8GQP;D*P$G[GZP$D*P<GOS~S3GGP$D*P$GCP!G$S~S3GOP;D*P$G[GZP$D*P<GMS~S/GMP$D*P$GCP$D&G#S~S/GMP;D*P$G[GZP$D*P<GLS~S+GRP$D*P$GBP$D+G$S~S+GLP;D*P$G[GZP$D*P<GJS~S)GVP$D*P$GBP$D*P$G&S~S)GJP;D*P$G[GZP$D*P<GHS~S'GZP$D*P$GBP$D*P$G*S~S'GHP;D*P$G[GZP$D*P<GGS~S$G_P$D*P$GBP$D*P'G+S~S$GGP;D*P$G[GZP$D*P<GFS~GcP$D*P$GBP$D*P,G*S~GFP;D*P$G[GZP$D*P<GES{GgP$D*P$GAP$D+P2G(S{GEP;D*P$G[GZP$D*P<GDSyGjP$D*P$G)P'G3P$D*P8G&SyGDP;D*P$G[GZP$D*P<GCSwGTP<D*P$G)P,G.P$D*P8G)SwGCP;D*P$G[GZP$D*P<GBStGXP<D*P$G)P2G(P$D*P8G-StGBP;D*P$G[GZP$D*P<GBSqG[P<D*P$G)P7G#P$D*P7G1SqGBP;D*P$G[GZP$D*P<GASpG!D!P$GXP<D*P$G(P=D*P7G3SpGAP;D*P$G[GZP$D*P<GASmG!D%P$GXP<D*P$G(P<D+P7G6SmGAP;D*P$G[GZP$D*P<GASjG!D(P$GJP&G*P<D*P$G(P<D*P8G9SjGAP;D*P$G[GZP$D*P<G@ShG#D+P$GEP*G*P<D*P$G(P<D*P8G<ShG@P;D*P$G[GZP$D*P<G@SfG!P$D+P$GAP.G*P<D*P$G(P<D*P7G?SfG@P;D*P$G[GZP$D*P<G@ScG&P$D*P%G<P2G*P<D*P$G(P<D*P7GBScG@P;D*P$G[GZP$D*P<G@SaG(P$D+P$G7P8G)P<D*P$G'P=D*P7GDSaG@P;D*P$G[GZP$D*P<G@S_G*P$D+P$G3P<G)P<D*P$G'P<D*P8GFS_G@P;D*P$G[GZP$D*P<G@S[G.P$D*P%G.P@G)P<D*P$G'P<D*P8GIS[G@P;D*P$G[GZP$D*P<G@SYG0P$D+P$G*PDG)P<D*P$G'P<D*P8GKSYG@P;D*P$G[GZP$D*P<G@SWG2P%D*P$G&PIG(P<D*P$G'P<D*P7GNSWG@P;D*P$G[GZP$D*P<G@SUG5P$D+P$G#PKG(P<D*P$G&P=D*P7GPSUG@P;D*P$G[GZP$D*P<G@SSG7P$D+P$G$PJG(P<D*P$G&P<D+P7GRSSG@P;D*P$G[GZP$D*P<GASPG9P%D*P$G$PJG(P<D*P$G&P<D*P8GTSPGAP;D*P$G[GZP$D*P$GYSNG<P$D+P$G#PJG(P<D*P$G&P<D*P8G!P%GQSNGAP;D*P$G[GZP$D*P$GYSLG=P%D+P$G#PKG'P<D*P$G&P<D*P7G#P(GPSLGAP;D*P$G[GZP$D*P$GZSIG<P)D*P%G#PJG'P<D*P$G&P<D*P7G#P+GOSIGBP;D*P$G[GZP$D*P$GZSGG;P,D+P$G#PJG'P<D*P$G%P=D*P7G!P.GOSGG!P#G?P;D*P$G[GZP$D*P$G[SDG;P.D+P$G#PJG'P<D*P$G%P<D+P7G!P1GNSDG!P%G>P;D*P$G[GZP$D*P$G]SAG:P2D*P%G!PKG&P<D*P$G&P;D*P8G!P4GMSAG!P'G=P;D*P$G[GZP$D*P$G]S@G8P5D+P$G#PJG&P<D*P$G+P6D*POGKS@P)G<P;D*P$G[GZP$D*P$G^S=G7P9D*P$G#PJG7P+D*P+G*P0D*P7G!P:GKS=P,G:P;D*P$G[GZP$D*P$G`S9G7P;D+P$G!PJG+P7D*P7G#P+D*P7G!P=GJS9G#P-G9P;D*P$G[GZP$D*P<GHS6G6P>D+P$G!PJG#P?D*PBD+PWGIS6G#P/G8P;D*P$G[GZP$D*PAGDS4G8P>D*P$G!PaD>P8D*PXGJS4G#P1G2P@D*P$G[GZP$D*PCGDS0G:P>D+P$G!PSDVP,D*P$G'PNGMS0G$P3G/PBD*P$G[G'D|P+GES(G?P=D+P$G!PKDgP$D*P%G+PIG%P$GJS(G'P5G+P+D|G'D~D)P)GiP>D*PIDyP*G,PCG%P&GTP7G(P)D~D)D~D,P(GgP>D+PCD~P.G)PAG%P)GQP9G%P(D~D,D~D.P'GgP=D+P$G!P:D~D*P.G%PAG%P+GNP<G!P'D~D.D~D0P&GfP>D*P:D~D2P-G!PAG$P.GKP<G!P&D~D0D~D2P&GdP>D+P5D~D:PIG$P1GHPAD~D2D~D3P&GdP>D*P%G!P,D~DBPEG$P3GFP@D~D3D~D4P&G8P#GIP>D+P,DUP&G&D*G&P&DUP@G$P6GCP@D~D4G'D~D0P%G6P%GHP>D+P)DMP1G!D$P!D*P!D$G!P1DMP=G$P8G@P?D~D0G'GcP?D4P%G4P'GHP>D*P&DHP9G!D#P#D*P#D#G!P9DHP:G#P;G=P?D4P?GcGcPCD1P%G1P*GGP>D+P!DEP=A#G!D!P$D*P$D!G'P:DEP6G$P=G:P?D1PCGcGlP<D0P%G/P,GGP=DKP4A!P.A#G!D!P$D*P$D!G*P<DCP3G#P@G7P?D0P<G)P!GcG~G#P*D/P%G-P-GGP>DEP1A!P6A#G!D!P$D*P$D!G)P0G#P1DAP0G#PBG4P?D/P*G$P;GcG~G'P'D/P$G,P/GFP>DAPKA#G!D!P$D*P$D!G)P6G#P/D@P,G#PCG/P!G$P?D/P'G(P;GcG~G)P'D-P%G*P1GFP3G!P)D>PPA!G!D!P$D*P$D!G)P<G!P.D>P*G#PCG.P$G!P@D-P'G*P;GcG~G+P&D-P%G'P4GEP0G#P(D=P.A$PDA!G!D!P$D*P$D!G)PND=PJG.P&G!P>D-P&G,P;GcG~G,P&D-P%G%P6GDP.G!P)D<P1A$PDA!G!D!P$D*P$D!G)PQD<PHG-PDD-P&G-P;GcG~G+P(D-P%G#P8GDP*G#P(D;P5A$PDA!G!D!P$D*P$D!G)PIG!P,D;PDG.PCD-P%G/P;GcG~G*P*D-P=GDP'G$P(D:P+A!P.A$PCA!G!D!P$D*P$D!G(PIG%P-D:PBG-PCD-P%G0P;GcG~G)P,D-P=GCP$G%P(D9P+A!P1A$PCA!G!D!P$D*P$D!G(PIG$P1D9P?G-PCD-P%G1P;GcG~G(P.D,P>GGP(D8P+A!P4A$PCA!G!D!P$D*P$D!G(PIG$P4D8P<G-P0G!P4D,P%G2P;GcG~G'P/D-P>GDP(D8P*A!P8A#PCA!G!D!P$D*P$D!G(PIG$P6D8P:G,PDD-P$G3P;GcG~G%P2D-P>GAP(D7P*A!P;A#PDG!D!P$D*P$D!G(PIG#P0G!P*D7P7G,PDD-P%G3P;GcG~G$P4D-P>G>P(D6P*A!P>A#PDG!D!P$D*P$D!G(PIG#P3G!P)D7P5G,PCD-P%G4P;GcG~G#P6D-P=G<P(D6P)A!PBA!PDG!D!P$D*P$D!G'PIG$P6G!P)D6P2G,PCD-P%G5P;GcG~G!P8D-P=G:P'D6PMA!PDG!D!P$D*P$D!G'PIG#P9G!P)D6P0G+P?G!P$D-P%G6P;GcG~P:D,P>G7P'D5PPA#PCG!D!P$D*P$D!G'PIG#P<G!P)D5P-G+P?G!P%D,P%G7P;GcG}P<D,P>G4P'D5PSA!PCG!D!P$D*P$D!G'PIG!PHD5P+G*P?G!P%D,P%G8P;GcG|P=D-P>G1P'D5P(A!PMA!PCG!D!P$D*P$D!G'PIG!PBG!P(D5P(G*PDD-P%G(P!G0P;GcGzP@D-P>G/P&D5P(A$PMA!PCG!D!P$D*P$D!G'PIG!PLD4P'G)PDD-P%G(P$G/P;GcGyPBD-P=G-P'D4P)A%PrD!P$D*P$D!G&PIG!POD4P'G'PCD-P%G(P&G.P;GcGxPDD-P<G+P'D4P+A&PiR)D!P$D*P$D!G%R!PIG!PQD4P'G$PCD-P%G(P(G-P;GcGwPFD,P;G+P&D4P.A%PaR,P!R%D!P$D*P$D!G%R&PEG!PSD4P&G$PBD,P%G(P*G,P;GcGvPHD,P8G+P'D3P0A%PXR,P*R$G!D!P$D*P$D!G%R,PmG#P'D3P'G$P?D,P%G(P,G+P;GcGwPGD-P6G+P&D3P3A%POA#R*P2A$G!D!P$D*P$D!G%R2PgG$P%D6P&G$P=D-P%G'P.G*P;GcGxPGD-P4G*P'D2P5A%PMA!R!A#R$P8A$G!D!P$D*P$D!G%P#R6P`G&P$D7P'G#P;D-P%G$P#G!P0G)P;GcGyPGD-P2G*P&D2P8A$PMA!R#A$R!P9A#G!D!P$D*P$D!G%P*R5PYG%P$D:P&G#P9D-P%G$P5G(P;GcGzP@G$P%D-P0G)P'D2P9A%PLR$A%P9A#G!D!P$D*P$D!G%P1R2G#PSG$P%D;P'G!P7D-P%G$P7G~G&G{P>G&P%D,P/G)P&D2P<A$PIR%P!R!A%P9A#G!D!P$D*P$D!G$P9R+G#R!G$PNG%P$D,P!D2P&G!P6D,P%G$P9G~G%G{P=G(P%D,P,G)P'D1P>A$PFR$P&A'P8A#G!D!P$D*P$D!G$P@R$G'PNG$P%D+P%D1P'G!P3D,P%G$P;G~G$G|P;G*P$D-P*G)P&D2P@A$PBR$P)A'P8A#G!D!P$D*P$D!G$PBR!G)R!PKG$P$D+P'D2P&G!P1D-P$G$P=G~G#G}P9G+P%D-P(G)P&D1P'A!P;A$P>R$P.A&P8A#G!D!P$D*P$D!G$PBG*R$PHG$P%D+P)D1P&G!P/D-P%G#P=G~G$G~P9G+P%D-P&G(P&D1P'A$P<A#P;R$P1A&P8A#G!D!P$D*P$D!G$PBG*R!P#R$PEG$P$D+P%C!P'D1P2D-P%G#P=G~G%G~G!P9G+P%D-P%G'P&D1P&A'P;A#P8R$P4A&P8A#G!D!P$D*P$D!G$PBG*P'R$PAG$P%D+P$C%P&D1P0D-P%G#P=G~G&G~G#P9G+P%D-P$G&P&D0P'A(P<A#P4R#P9A%P9A!G!D!P$D*P$D!G$PBG*P*R#P?G$P$D+P%C$P)D0P&G!P(D-P%G#P=G~G'G~G$P9G+P%D,P%G#P&D1P&A+P<A!P1R#P<A%P9A!G!D!P$D*P$D!G#PCG)P-R$P<G#P$D,P$C$P+D1P,D,P%G#P=G~G(G~G%P9G+P$D-P*D2P%A,P<A!P.R#P?A%P9A!G!D!P$D*P$D!G#PBG*P0R#P9G#P%D+P%C$P-D0P*D-P$G#P=G~G)G~G%P:G*P%D-P(D4P$A-P<A!P*R!PDA%P8A!G!D!P$D*P$D!G#PBG*P3R#P6G#P$D,P$C$P/D0P(D-P%G!P=G~G*G~G&P:G*P%D-P%D6P%A,P<A!P'R$PEA%P8A!G!D!P$D*P$D!G#PBG)P6R$P2G#P%D+P$C$P2D0P%D-P%G!P=G~G+G~G'P:G*P%D-P#D8P%A,P?R%A!R#PDA%P8A!G!D!P$D*P$D!G#PBG)P9R#P0G#P$D+P%C$P3D0P#D-P%G!P?G~G*G~G(P:G*P%DFP$A,P<R'A%PDA%P8A!G!D!P$D*P$D!G#PBG)P<R#P-G!P%D+P$C$P5D<P%G!PAG/P!GwG~G)P$G!P6G*P%D9P#D,P$A,P:R%P$A%PEA$P8A!G!D!P$D*P$D!G#PBG(P?R$P)G#P$D+P%C#P8D9P%G!PAG/P$GvG~G*P!G!P8G*P$D8P$D,P%A+P8R%P&A%PEA$P8A!G!D!P$D*P$D!G!PCG(PBR#P'G!P%D+P$C#P:D8P$G!PAG.P&GvG~G+P:G)P%D6P&D,P%A+P5R%P)A%PDA$P9G!D!P$D*P$D!G!PBG(PFR!G!P$R!P$D+P%C#P;D6PEG.P(GuG~G*P<G)P%D3P)D,P$A+P3R%P+A%PEA#P9G!D!P$D*P$D!G!PBG(PEG$R!G!R!P$D,P$C#P>D3PEG.P*GtG~G)P>G)P%D1P&C!P$D,P%A+P0R%P.A$PEA$P8G!D!P$D*P$D!G!PBG(PEG&P%D+P%C!P@D1PEG.P,GsG~G(P@G(P&D/P&C#P%D,P%A*P.R%A!P/A%PDA$P8G!D!P$D*P$D!G!PBG'PFG&P$D,P$C#PAD/PEG*P#G!P/GrG~G'PBG&P&D.P&C&P%D,P$A+P+R&P2A$PDA$P5D$G!D!P$D*P$D!G!D$P?G'PEG&P%D+P$C#P>C!P&D.PCG*P4GqG~G&PDG$P%D/P(C&P$D,P%A*P)A!R%P4A$PCA#P-D.G!D!P$D*P$D!G!D.P5G'PEG&P$D+P%C!P>C$P&D/P@G)P6GqG~G%PFG!P%D/P*C%P%D,P%A*P'R%P7A#PJD5G!D!P$D*P$D!G!D5P+G!P#G&PEG&P%D+P$C#P=C&P&D/P>G)P8GpG~G%PJD/P,C%P%D,P$A*P%R%P9A$PDD:G!D!P$D*P$D!G!D:P*G%PEG&P$D+P%C!P>C%P(D/P<G)P:GoG~G%PID/P.C%P%D,P$A*P!R%P<A#P?D?G!D!P$D*P$D!G!D?P)G!PDG%P%D+P$C!P>C%P*D/P:G)P<GnG~G&PGD.P1C%P$D,P%A)R$P>A#P;DCG!D!P$D*P$D!G!DCPHG&P$D+P%C!P=C%P-D.P8G(P?GmG~G'PED.P3C$P%D,P%A(R!PAA#P6DDP$G!D!P$D*P$D!G!P$DDPDG%P$D,P$C$P<C$P/D.P6G(P@GmG~G(PCD.P5C$P%D,P$A'PCA#P3D=P.G!D!P$D*P$D!G!P.D=PAG$P%D+P%C#R#P:C%P0D.P4G(PAGmG~G)PAD.P7C$P$D,P%A$PFA!P/D:P2C$G!D!P$D*P$D!G%P2D:P<G%P$D,P$C$P#R!C!P7C%P2D.P2G(PAGnG~G*P?D.P%C!P4C#P%D,P%A$PEA#P+D8P-C!P)C%G!D!P$D*P$D!G/P-D8P9G$P%D+P$C$P%C!R!P6C$P/C!P%D.P0G(PAGoG~P!G+P<D.P%C!P6C#P%D,P$A$PFA!P!A!P&D7P+C#P.C%G!D!P$D*P$D!G0P1D6P5G%P$D+P%C$P'R!C!P3C$P1C!P%D.P.G'PAGqG}P$G+P:D.P%C!P7C$P$D,P%A$PKD5P)C$P4C$G!D!P$D*P$D!G0P4D5P3G$P%D+P$C$P)C#P1C$P3C!P%D.P,G'PAGrGoP!G.P&G*P8D.P%C!P9C#P%D,P%A#PHD4P)C#P9C$G!D!P$D*P$D!G0P8D4P0G$P$D+P%C#P+C!R!C!P.C$P5C!P%D.P*G'PAGsGnP$G,P(G*P6D.P@C#P%D,P$A$PED2P)C!P>C$G!D!P$D*P$D!G0P<D2P-G$P%D+P$C#P.C#P-C#P7C!P%D.P(G'PAGtGmP'G)P*G*P4D.PBC#P%D,P$A#PBD$G!D.PJC$G!D!P$D*P$D!G0P?D2P*G$P$D+P%C#P/C#P+C#P>D.P&G&PBGuGmP(G(P,G)P2D.PDC#P$D,P%A#P?D1PMC$G!D!P$D*P$D!G/P9G$P(D1P(G#P$D,P$C#P1C!R!C!P(C#P@D.P%G%PDGtGlP*G&P.G)P0D.PFC!P%D,P%A!P=D0P(C!PIC#G!D!P$D*P$D!G/P9G%P*D0P&G!P%D+P%C!P4C#P'C!PBD.P%G#PEGtGkP-G#P1G(P.D.PFC$P%D,P$A#P:D0P'C%PIC#G!D!P$D*P$D!G/P9G$P-D0P(D,P$C!P6C!R!C!P$C!PDD.PHGvGjP/G!P2G(P,D.PFC&P$D,P%A!P8D/P*C%PIC#G!D!P$D*P$D!G/P8G%P0D/P&D+P$C#P7C!R!C!P!C!PFD.PFGwGjPBG(P*D.PFC'P%D,P%A!P5D/P,C%PIC#G!D!P$D*P$D!G.P9G%P2D/P#D,P$C!P:C!R!C#PFD.PDGxGiPEG'P(D.PEC*P%D,P$A!P3D/P/C%PHC#G!D!P$D*P$D!G.P9G$P5D9P$C!P<C%PFD.PBGyGhPGG'P'D-PEC%P!C'P$D,P%A!P0D.P&C!P,C%PIC!G!D!P$D*P$D!G.P9G$P8D5PBC%PFD-PAGzGhPIG&P%D-PEC%P$C&P%D,P2D.P&C!P/C$PIC!G!D!P$D*P$D!G.P8G$P;D3P$C!P@C$PFD-P>G|GgPKG$P%D-PEC%P&C&P%D,P$A!P+D.P7C$PIC!G!D!P$D*P$D!G.P8G$P=D0PFC$PFD-P<G}GfPRD-PEC%P(C&P%D,P-D-P%C!P5C#PIC!G!D!P$D*P$D!G-P9G$P?D.P$C!PCC!R!C!PFD-P:G*P!GtGfPQD-PEC%P*C&P$D,P+D-P%C!P7C#PIC!G!D!P$D*P$D!G-P9G#P:G%P%D-PHC#PFD-P8G*P$GsGePQD-PEC%P+C&P%D,P(D-P?C#PIG!D!P$D*P$D!G-P9G#P:G%P$D0PGC#PFD-P5G*P&GsGfPOD-PEC$P.C&P%D,P&D,PAC#PIG!D!P$D*P$D!G-P8G$P9G%P%D1PGR!C!PFD-P3G*P(G-P#GdGgPND,P%C#P?C$P0C&P$D,P$D-PCC!PIG!D!P$D*P$D!G-P8G#P:G%P$D4PEC$PFD,P2G)P+G*P%GdGiPKD-P%C$P=C$P2C%P%D8PEC!PIG!D!P$D*P$D!G,P9G#P:G$P%D6PBC&PED-P0G(P-G)P'GcGjPID-P'C$P;C$P4C%P%D5PlC&G!D!P$D*P$D!G,P9G!P:G%P$D+P#D,PAC(PDD-P.G(P/G&P)GcGkPGD-P*C#P9C$P6C%P$D3PJC!P>C+G!D!P$D*P$D!G*R#P9G!P:G$P%D+P%D,P>C*P?C!P%D-P+G(P1G$P,GbGmPDD-P,C#P7C$P8C$P%D1PKC!P9C%R!C+G!D!P$D*P$D!G*P$R#P5G#P9G%P$D+P'D,P<C,P=C$P%D-P)G'P4G!P.GaGnPCD,P.C#P5C$P:C$P%D.P%C$PZC%R!C(R$C&G!D!P$D*P$D!G)P)R$P0G!P:G$P$D,P$A!P%D+P:C.P;C&P%D,P(G'PCGaGmPCD,P0C#P2C%P<C$P%D,P$C&PUC%R!C(R!C%P$C&G!D!P$D*P$D!G)P-R$P,G!P:G#P%D+P%A$P$D,P8C/P9C&P&D-P&G&PFG`GmPBD-P2C!P0C%P>C#P$D-P%C&POC%R!C(R!C%P)C&G!D!P$D*P$D!G)P1R%P@G$P$D,P$A&P%D+P6C1P7C&P&D/P%G$PHG`GlPBD-P4C!P.C%PCD/P%C%PFR!P$C%R!C(R!C%P.C&G!D!P$D*P$D!G)P6R%P;G#P%D+P%A(P$D+P4C3P5C%P&D2P$G#PJG_GkPCD,P6C!P,C%PBD2P$C&PCR#C!R$C)R!C$P4C%G!D!P$D*P$D!G(P;R$P7G$P$D,P$A*P%D+P1C5P3C%P&D3PPG^GjPCD,PBC%PBD3P%C%PDR!C(R!C%P8C%G!D!P$D*P$D!G(P?R!P5G#P%D+P$A-P$D+P0C6P1C%P&D5POG^GjPBD,PBC%PBD5P%C%PCC)P=C%G!D!P$D*P$D!G(PTG#P$D+P%A.P$D+P.C8P/C%P%D8P$G!PKG]GiPBD-PAC%PBD*P#D,P$C%PDC&P?C%G!D!P$D*P$D!G(PCR!G!P/G#P%D+P$A0P%D*P,C:P-C$P&D:PNG]GhPCD,PAC%PAD+P$D,P%C%PCC&P?C%G!D!P$D*P$D!G'PDG&P,G#P$D+P%A2P$D+P)C<P+C$P&D;POG[GiPAD,PAC%PAD+P&D,P%C$PDC%P@C$G!D!P$D*P$D!G'PDG)P)G!P$D,P$A4P$D+P(C=P)C$P&D/P$D,PNG[GkP>D,PCR#PAD*P)D,P$C%PCC%P@C$G!D!P$D*P$D!G'PDG+P&G!P%D+P%A3P'D*P&C?P'C#P&D0P&D,PKG^GlP=D,PBR#PAD*P$G$P%D,P$C$PCC%P@C$G!D!P$D*P$D!G'PCG/P#G!P$D,P$A3P)D*P$CAP%C#P&D0P'D,PJG_GmP;D,PCR!C#P?D*P$G&P$D,P%C$PCC%P?C$G!D!P$D*P$D!G'PCG1P%D+P%A2P+D*P$CAP#C#P&D/P*D,PGGaGoP8D,PCR!C%P=D*P&G%P%D,P%C#PCC%P?C$G!D!P$D*P$D!G&PDG1P$D,P$A2P-D*P$CCP&D/P&G#P%D,PDGcGUP!G:P7D,PBR!P!C&P;D)P)G%P%D,P$C$PCC$P@C#G!D!P$D*P$D!G&PDG0P%D+P$A2P0D*P#C@P&D0P&G%P$D,PCGdGTP%G*P!G0P4D,P%C!P=R!P%C%P8D*P+G%P$D,P%C#P'C!R#P:C$P@C#G!D!P$D*P$D!G&PCG1P$D+P%A1P.A!P$D*P#C>P&D0P%G'P%D,PAGeGTP'G(P$G/P2D,P%C$P;R!P'C%P6D*P-G$P%D,P%C!P$C'P;C#P@C#G!D!P$D*P$D!G&PCG0P%D+P$A2P3D*P#C<P&D/P&G)P%D,P@GeGTP)G%P'G/P0D,P$C&PBC%P4D*P/G$P%D,P$C,P:C$P?C#G!D!P$D*P$D!G%PDG0P$D+P%A1P5D*P#C:P%D0P&G(P'D,PAGdGSP,G#P)G.P.D,P$C(P8R!P+C$P2D*P1G$P$D,P%C+P;C#P?C#G!D!P$D*P$D!G%PDG/P$D,P$A1P7D*P#C7P&D0P&G'P*D,PAGcGSP8G-P-D+P%C*P5R!P-C$P0D*P3G#P%D,P%C+P:C#PAG!D!P$D*P$D!G!P%G#P@G/P%D+P%A0P9D*P#C5P&D/P&G(P,D+PAGcGRP;G-P*D,P$C,P3R!P0C#P.D*P4G$P%D,P$C+P:C#PAG!D#P#D*P#D#G!PFG/P$D,P$A0P;D*P#C3P&D/P&G'P.D,PAGbGRP=G,P(D,P$C.P1R!P2C#P,D*P6G$P%D,P$C+P:C!PAG!D$P!D*P!D$G!PFG.P%D+P%A/P=D*P#C0P&D0P&G&P1D,P@GbGQP@G,P&D+P%C/P0R!P3C#P*D*P8G$P$D,P%C*P:C#P@G#D0G#PFG.P$D,P$A/P?D*P#C.P&D0P%G&P4D+PAGaGQPBG+P$D,P$C2P-R!P>D*P:G#P%D,P%C)P;C!P8DDP=G.P%D+P$A/PAD*P#C,P&D/P&G&P5D,PAG`GPPEG(P$D,P%C3P+R!P?D)P<G#P%D,P$C*P:C!P2DPP7G.P$D+P%A0PAD)P$C*P%D0P&G%P8D,P?GaGPPGG%P%D+P%C5P)C#P>D)P>G#P$D,P%C)PHDXP3G-P%D+P$A2PAD)P$C'P&D0P&G$P;D+P=GcGOPJG#P$D,P$C7P'C#P>D)P@G!P%D,P%C)PCDaP-G/P$D+P%A3PAD)P$C%P&D/P&G$P9G!P$D,P:GeGOPOD+P%C9P%R!P>D)PAG#P%D,P$C)P?DiP,G+P$D,P$A5PAD)P$C#P&D/P&G#P@D+P9GfGNPOD,P$C;P#R!P>D)PAG%P$D,P%C)P;DoP+G)P$D+P%A6PAD)P(D0P&G$P@D,P6GhGNPOD+P$C=R!C!P=D)PAG&P%D,P%C(P8DuP*G&P$D,P$A8PAD)P&D0P&G&P<G!P$D+P4GjGNPND+P%C>P=D)PAG(P%D,P$C)P4D{P*G!P%D+P%A9PAD)P$D/P&G(PAD+P2GkGPPKD,P$C>P=D)PAG*P%D,P$C(P2D~D!P,D,P$A;PAD8P&G*P<G!P$D,P/GmGRPID+P%C>P=D(PAG,P$D,P%C'P0D~D&P*D+P$A=P<A#P$D6P&G,P@D+P.G3P!G*P$GNGTPFD,P&C<P=D)P?G.P%D,P%C'P,D~D,P&D+P%A?P9A%P#D5P(G+P<G!P$D,P+G3P$G(P'GMGVPDD,P(C9P=D)P?G0P%D,P$C'P*D~D0P$D+P$AAP7A'P#D2P+G+P@D+P)G2P(G$P*GMGWPBD/P(C6P=D)P?G2P$D,P%C&P(DQP0D[P%ABP5A&P&D0P-G*P<G!P$D,P'G1P*G!P-GLGWPBD1P'C5P<D)P$G!P;G3P%D,P%C#P(DJPBDRP$ADP4A%P&D0P.G+P<G!P$D+P%G0P:GLGVPBD4P'C2P=D(P$G$P9G5P%D,P+DGPLDLP%AEP2A%P&D/P1G*PAD+P$G.P<GLGVPBD6P'C/P=D)P#G&P7G7P$D,P*DCPVDGP$AGP0A%P&D/P3G*P<G!P$D+P%G*P@GKGVPAD9P'C,P=D)P#G(P5G8P%D,P'DAP3G:P3DBP!G#P$AFP.A$P&D0P5G)PAD+P$G(PBGKGXP?D;P'C*P<D)P#G*P3G:P%D,P$D@P/GHP/D@G#P%AFP,A$P&D0P7G)P<G!P$D+P%G$PFGJGZP<D=P(C'P=D(P$G+P1G<P%D,P!D>P.GPP.D>P(AEP*A$P&D/P9G*P@D+P$G!PHGJG]P:D+P!D4P(C&P;D(P$G-P/G>P$DGP-GXP-D=P'AEP(A$P%D0P;G)P<G!P$D+PLGJG_P7D+P%D4P(C&P8D)P#G/P-G?P%DDP+GaP+D<P(ADP&A#P&D0P=G)P@D+PLGIGaP5D+P'D4P'C&P7D(P#G1P+GAP%DAP*GgP*D<P'ADP$A#P&D/P@G(P@D+PLGIGDP%G;P2D+P*D4P'C&P4D(P$G2P)GCP$D>P*GmP*D:P'AGP&D/PAG)P@D+PLGHGDP(G&P!G4P0D+P,D4P'C%P2D)P#G4P'GFP#D;P*GqP*D:P&ADP&D0PCG(P@D+PLGHGCP,G#P%G3P.D*P/D4P'C$P1D(P#G6P%GCP$G$D9P)GwP)D9P'AAP&D0PEG(P@D*PLGHGCP5G2P+D+P0D5P'C$P.D(P$G7P#GCP&G!D8P)G{P)D8P'A?P&D/PFG*P?D+PKGHGCP8G1P)D+P2D4P(C#P,D(P$G[P&D9P(G~G!P)D8P&A=P%D0PFG+P?D+PHGKGBP<G0P&D+P.C!P'D4P(C!P+D(P#G[P&D8P(G~G&P(D8P&A:P&D0PFG-P?D+PEGMGBP?G.P%D+P-C%P'D4P(C!P(D(P$GZP&D7P(G~G)P)D7P&A8P&D/PFG/P?D+PBGPGBPAG,P$D+P.C'P'D4P-D)P#GZP&D7P'G~G*P,D6P&A6P&D/PFG1P?D+P?GRGAPEG)P$D+P-C)P(D4P'C#P#D(P#GZP&D6P(G~G*P&G!P(D6P&A3P&D0P&G#P?G2P?D+P@GQGAPHG%P$D+P%C!P)C+P(D4P(D(P$GYP&D5P(G~G*P'G%P(D5P&A1P&D0P&G%P=G4P9G#P%D+P?GQGAPKG!P$D+P%C$P&C.P(D4P&D(P#GXP'D5P'G~G+P'G(P'D5P'A.P&D/P&G'P;G6P7G&P$D+P?GQG@PPD*P)C#P$C0P'D5P#D(P#GXP'D5P'G~G+P&G+P'D5P'A,P%D0P&G)P9G8P5G'P%D*P>GRG@POD+P-C3P'D;P$GXP%D5P)G~G*P&G.P'D5P%A*P&D0P&G+P7G:P2G*P$D+P;GTG@POD+P0C2P'D9P#GXP%D5P,G~G'P&G0P'D5P%A(P&D0P%G.P4G<P0G)P'D+P8GWG?PPD*P4C/P)D6P&GUP%D5P'G!P'G~G%P&G3P&D5P%A&P&D/P&G/P3G>P-G'P,D*P6GYG?POD+P7C+P,D4P(GRP&D4P&G&P'GOP0GAP&G5P&D4P&A#P&D0P&G1P1G?P,G%P/D+P2G]G?POD*P;C(P.D4P'GPP&D3P'G(P(GMP0G@P&G7P'D3P+D0P&G3P/GAP)G$P3D*P0G_GBPKD+P=C%P1D4P'GMP&D3P'G+P'GLP0G>P'G9P'D3P$G!P%D/P&G6P,GCP'G#P6D+P,GbGEPHD+P=C%P3D4P'GJP&D3P&G.P(GJP0G=P'G<P&D3P!G#P$D/P&G8P*GEP$G!P9D+P*GdGHPED*P$C!P:C$P6D4P'GGP&D3P&G1P'GIP0G<P&G?P&D3G#P!D0P&G9P)GGP=D*P(GfGIPCD+P=C%P7D5P'GDP&D3P&G3P(GGP0G;P&GAP&D3P!D0P%G.P#G-P&GIP=D+P$G9P#GNGIPCD*P>C%P9D4P(GBP%D3P&G6P'GFP0G:P&GCP&D@P&G,P'G-P$GJP>D*P$G5P'GNGJPBD*P$C!P:C'P9D4P(G?P%D3P&G8P(GDP0G9P&GEP&D>P&G+P)G.P!GLP=D*P%G0P,GMGMP>D+P=C*P9D4P(G<P&D2P&G;P'GCP0G8P&GGP&D<P&G*P+GZP=D+P$G+P1GMGPP;D*P>C,P9D4P'G:P&D2P&G=P(GAP0G6P'GIP&D9P&G*P.GYP>D*P$G'P5GMGSP8D*P$C!P:C,P;D4P'G8P%D2P&G@P'G@P0G5P'GKP&D7P&G)P0GYP:G!P$D*P%G!P9GMGVP4D+P=C-P=D4P'G5P%D2P&GBP(G>P0G4P'GMP&D5P&G(P3GYP=D+P>GLGYP1D*P>C,P@D4P'G2P&D1P&GEP'G_P&GPP&D3P%G(P5GYP>D*P>G+P#G@G]P.D*P$C!P:C,PAD5P'G/P&D1P&GGP(G[P&GRP&D1G%P!G%P9GXP:G!P$D*P>G'P'G@G`P*D+P=C,PDD4P(G-P%D1P&GJP'GYP&GTP&D1G!P$G#P;GYP=D+P=G#P+G@GJP&G3P(D*P>C,P>C!P(D4P(G*P%D2P%GMP'GVP&GVP%D2P%G!P<GXP>D*PIG@GJP+G1P%D*P$C!P:C+P>C#P*D4P(G(P%D1P%GOP'GTP&GXP%D1P%G!P<GXP:G!P$D*PJG?GJP0G,P$D+P=C,P>C!P-D4P(G%P%D1P&GQP'GPP'GYP&D1P%G!P<GXP=D+PIG?GJP5G'P$D*P>C+P>C#P/D4P'G#P%D1P&GSP(GMP'GXP)D1P@GXP>D*PIA<G$GIP;G!P$D*P$C!P:C+P>C!P2D4P+D1P%GVP'G4P,G-P'GTP.G!D0P%G!P<GWP:G!P$D*PIA<G$GIP>D+P=C+P>C#P4D4P%G#P!D1P%GXP(G0P0G*P&GRP3D1P@GXP=D+PIA;G$GIP>D+P=C+P>C!P6D5P$G!D1P%G[P'G-P4G'P&GNP2G$P%D1P?GXP=D+PIA;G$GIP>D*P$C!P:C*P>C#P8D5P!G!D0P&G]P(G)P8G$P&GKP1G)P&D0P@GWP:G!P$D*PIA;G$G=P$G*P>D*P=C*P?C$P9DDP%G`P'G'P:G!P&GGP1G/P%D1P?GXP=D*PIA;G$G=P)G$P>D+P=C*P>C'P0C#P(DAP%GbP(G$P@GCP2G4P%D0P@GWP=D+PHA;G$G<PJD*P>C+P=C)P.C!P+D>P&GdP'G!P@G@P1G9P&D0P?GWP>D*PIA:G$G<PJD*P=C.P:C,P+C#P-D<P%GfPEG<P2G>P%D0P@GVP:G!P$D*PIA:G$G<PJD*P=C/P9C.P(C#P0D9P%GiPCG8P1GDP%D0P?GWP=D*PIA:G$G<PID+P=C1P6C1P&C#P2D6P&GjPCG2P1GIP&D/P@GVP=D+PHA:G$G<PID*P=C4P4C2P$C#P5D4P%GlPBG-P2GNP%D0P?GVP>D*PIA9G$G;PJD*P=C6P1C5P!C!P+C!P,D2P%GlPDG(P1GTP%D/P@GVP=D*PFA<G$G;PJD*P=C8P.C8P9D0P%GlPDG#P2GXP%D0P?GVP=D*PAAAG$G;PID+P<C;P,C:P(C!P/D/P%GlPSG_P%D/P@GUP=D+P=ADG$G;PID*P=C=P)C=P4D0P0GaPNGdP%D0P?GVP=D*P=ADG$G;PID*P=C?P'C?P#C!P/D/PUG<PJGiP%D/P@GUP=D*P=ADG$G;PID*P<CAP%CBP/D0P~P9GmP%D0P?GUP=D*P=ADG$G:PJD*P$C$P6CCP#CDP-D/P~P:GnP%D/P?GVP<D*P=ADG$G:PID+P$C'P3CkP&C!P$D0P%G@PtGnP%D0P?GUP<D+P=ACG$G:PID*P)C&P0ClP$C!P%D/P%GePPGoP%D/P?GUP9G!P$D*P=ACG$G:PID*P-C%P,CoP!C!P%D/P%GoPFGoP%D/P>GWP4G&P$D*P=ACG$G:PID*P,C)P)CpP%D/P%GpPFGpP%D/P;GYP1G)P$D*P=ACG$G>PED*P,C,P&CpP%D/P%GpPFGpP%D/P9G[P.G,P$D*P>ABG$GCP?D+P,C/P!CqP$D/P%GqPFGqP%D/P6G_P*G+P(D+P<ACG$GEP=D*P-C~C!P%D/P%GrPDGrP%D/P3GbP'G#P4D*P8AGG$GDP>D*P-C~C!P%D/P$GsPDGsP$D/P1GdP<D*P4AKG$GDP>D*P,C~C#P$D/P%GtPBGtP%D/P$G!P*GfP<D*P/APG$GDP>D*P$C!P(C~C!P%D/P$GuPBGuP$D/P,GhP<D*P+ATG$GDP>D*P0C{P%D.P%GvP@GvP%D.P%G!P%GjP<D*P$A!P#AXG$GDP=D*P:CrP$D/P%GvP@GvP%D/P$G!P#GlP=D*P$AZG$GCP>D*P:CqP%D/P$GxP>GxP$D/P%GnP=D*P$A9P'A<G$GCP>D*P:CqP%D.P%GyP<GyP%D.P%GnP=D*P$A/P1A+P#A0G$GCP>D*P:CqP$D/P%GzP:GzP%D/P$GnP=D*P$A$PHA0G$GCP>D*P:CqP$D/P$G|P8G|P$D/P$GnP=D*PNA0G$GCP>D*P:CpP%D.P%G~P4G~P%D.P%GnP<D*PNA0G$GHP8D+P:CpP%D.P%G~G#P0G~G#P%D.P%GnP<D+PMA0G$GNP2D*P$C!P7CpP$D/P$G~G&P,G~G&P$D/P$GnP9G!P$D*PMA0G$GSP-D*P;CpP$D/P$G~G)P&G~G)P$D/P$GnP9G!P$D*PNA/G$GXP(D*P:CpP%D.P%G~G)P&G~G)P%D.P%GmP9G!P$D*PNA/G$G]P$D*P:CpP%D.P%G~G)P&G~G)P%D.P%GmP9G!P$D*PNA/G$G]P$D*P:CpP$D/P$G~G*P&G~G*P$D/P$GmP=D*PNA/G$GAP1G,P$D*P:CfP#C)P$D/P$G~G*P&G~G*P$D/P$GmP=D*PNA/G$GAP?D*P:CfP.D.P%G~G*P&G~G*P%D.P%GlP=D*PNA/G$GAP?D*P:CIP<C!P.D.P%G~G*P&G~G*P%D.P%GJP;G(P=D*PNA/G$GAP>D+P:CIP<C!P.D.P$G~G+P&G~G+P$D.P%GJP;G(P=D+PMA/G$G5PJD*P$C!P7CIP<C!P.D.P$G~G+P&G~G+P$D.P%GJP;G)P9G!P$D*PMA/G$G5PJD*P$C!P7CIP<C!P-D/P$G~G+P&G~G+P$D/P$GJP;G)P9G!P$D*PMA/G$G5PJD*P$C!P7CIPID.P%G~G+P&G~G+P%D.P$G#PcG)P9G!P$D*PMA/G$G5PJD*P;CIPID.P%G~G+P&G~G+P%D.P$G#PcG)P9G!P$D*PNA.G$G5PJD*P:C)PkD.P%G~G+P&G~G+P%D.P%G!PcG)P9G!P$D*PKA1G$G5PJD*P:C)PkD.P$G~G,P&G~G,P$D.P%G!PcG)P=D*PBA:G$G5PJD*P:C)P^C&P(G!D.P$G~G,P&G~G,P$D.G!P$G!PcG)P=D*PBA:G$G5PJD*P:C)P^C*P$G!D.P$G~G,P&G~G,P#G!D.G!P$G!PcG)P=D*PBA:G$G5PJD*P:C)P^C*P$D.G!P$G~G,P&G~G,P$G!D.P$G!PcG)P=D*P9ACG$G5PJD*P:C)P^C*P$D.G!P$G~G,P&G~G,P$G!D.P$G!PcG)P=D*P.ANG$G5PJD*P:C)P^C*P$D.G!P#G~G-P&G~G-P#G!D.P$G!PcG*P<D*P$AXG$G5PJD*P:C)P^C*P$D.G!P#G~G-P&G~G-P#G!D.P$G!PcG*P<D*P$AXG$G5PJD*P:C)P^C*P$D.P$G~G-P&G~G-P$D.P$G!PcG*P<D*P$AXG$G5PJD*P:C)P^C+P#D.P$G~G-P&G~G-P$D.P$G!PcG*P<D*P$AXG$G4PKD*P:C)P^C+P#D.P#G~G.P&G~G.P#D.P$G!PcG*P<D*P$AXG$G4PKD*P~P*C#P#D.P#G~G.P&G~G.P#D.P$G!PcG*P<D*P$AXG$G4PKD*P~P*C#P#D.P#G~G.P&G~G.P#D.P$G!PcG*P<D*P$AXG$G4PKD*P~P*C#P#D.P!G~G/P&G~G.P#D.P$G!PcG*P<D*P$AXG$G@P?D*P~P*C#P#D.P!G~G/P&G~G.P#D.P$G!PcG*P<D*P$AXG$G@P?D*P~P*C#P#D.P!G~G/P&G~G.P#D.P#G#PcG*P<D*P$AXG$G@P?D*P~P*C#P#D.P!G~G/P&G~G.P#D.P#G#PcG*P<D*P$AXG$G@P>D*P~P+C#P#D.P!G~G/P&G~G/P!D.P#G#PcG+P;D*P$AXG$G@P>D*P$C+P{C#P#D.P!G~G/P&G~G/P!D.P#G#PcG+P.G+P$D*P$AXG$GOP/D*P~P/D.P~P~PDD.P~P.D*P$AXG$GZP$D*P~P/D.P~P~PDD.P~P.D*P$G[GZP$D*P~P/D.P~P~PDD.P~P.D*P$G[GZP$D*P~P/D.P~P~PDD.P~P.D*P$G[G(D~D~D~D~D~D~D>G(D~D~D~D~D~D~DLD~D~D~D~D~D~DLD~D~D~D~D~D~DLD~D~D~D~D~D~DLD~D~D~D~D~D~DL"
	do
		local A = {}
		local alpha = "!#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]^_`abcdefghijklmnopqrstuvwxyz{|}~"
		for i = 1, #alpha do A[string.byte(alpha, i)] = i - 1 end
		local g = Z3.grid
		local H, M = table.create(g.nx), table.create(g.nx)
		local hp, mp = 1, 1
		local hs, ms = g.h, g.m
		for i = 1, g.nx do
			local n = g.n[i]
			local col, mc = table.create(n), table.create(n)
			local v = 0
			while #col < n do
				local c = A[string.byte(hs, hp)]
				hp += 1
				if c == 82 then
					v = A[string.byte(hs, hp)] * 92 + A[string.byte(hs, hp + 1)] - 1000
					hp += 2
					table.insert(col, v)
				elseif c == 81 then
					for _ = 1, A[string.byte(hs, hp)] + 2 do table.insert(col, v) end
					hp += 1
				else
					v += c - 40
					table.insert(col, v)
				end
			end
			while #mc < n do
				local letter = string.sub(ms, mp, mp)
				for _ = 1, A[string.byte(ms, mp + 1)] + 1 do table.insert(mc, letter) end
				mp += 2
			end
			assert(#col == n and #mc == n, "Z3b: the ground's column " .. i .. " does not unpack")
			H[i], M[i] = col, mc
		end
		assert(hp == #hs + 1 and mp == #ms + 1, "Z3b: the ground does not unpack to its end")
		g.H, g.M = H, M
	end
	local NAME = { P = "Pavement", G = "Grass", S = "Sand", D = "Ground", C = "Cobblestone", A = "Asphalt", R = "Rock" }
	local PLAIN = { Cobblestone = "Pavement", Asphalt = "Pavement" } -- (W.height's names: the ones City 2's 20_terrain.lua knows)
	-- the column (i, k) of the district holding (x, z), or nil
	local function cell(i: number, k: number): number?
		local g = Z3.grid
		if i < 1 or i > g.nx then return nil end
		local kk = k - g.k0[i]
		if kk < 1 or kk > g.n[i] then return nil end
		return g.H[i][kk] / 10
	end
	-- the ground at (x, z): its height between the four column middles round it (each that is the district's), and the
	-- nearest column's material (fine: Cobblestone, Asphalt; W.height gets Pavement for those); nil outside the district
	function Z3.groundFine(x: number, z: number): (number?, string?)
		local g = Z3.grid
		if not Z3.inDistrict(x, z) then return nil, nil end
		local fx, fz = (x - g.x0 - 2) / 4, (z - g.z0 - 2) / 4
		local i0, k0 = math.floor(fx), math.floor(fz)
		local u, v = fx - i0, fz - k0
		local sum, wsum = 0, 0
		for _, c in { { 0, 0, (1 - u) * (1 - v) }, { 1, 0, u * (1 - v) }, { 0, 1, (1 - u) * v }, { 1, 1, u * v } } do
			local h = cell(i0 + c[1] + 1, k0 + c[2] + 1)
			if h and c[3] > 1e-9 then
				sum += h * c[3]
				wsum += c[3]
			end
		end
		local ni, nk = math.floor(fx + 0.5) + 1, math.floor(fz + 0.5) + 1
		local hn = cell(ni, nk)
		if wsum < 1e-9 then
			if not hn then return nil, nil end
			sum, wsum = hn, 1
		end
		local m = "Grass"
		if hn then m = NAME[g.M[ni][nk - g.k0[ni]]] or "Grass" end
		return sum / wsum, m
	end
	function Z3.ground(x: number, z: number): (number?, string?)
		local h, m = Z3.groundFine(x, z)
		if not h then return nil, nil end
		return h, PLAIN[m :: string] or m
	end
	-- how far (x, z) is from the edge of a deck that went (Z3.goneSegs); 72's "terrain" writes the ground again within 4
	local GB = {}
	for i = 1, #Z3.goneSegs, 5 do
		local s = { ax = Z3.goneSegs[i], az = Z3.goneSegs[i + 1], bx = Z3.goneSegs[i + 2], bz = Z3.goneSegs[i + 3], full = Z3.goneSegs[i + 4] }
		for gx = math.floor((math.min(s.ax, s.bx) - s.full - 48) / 128), math.floor((math.max(s.ax, s.bx) + s.full + 48) / 128) do
			for gz = math.floor((math.min(s.az, s.bz) - s.full - 48) / 128), math.floor((math.max(s.az, s.bz) + s.full + 48) / 128) do
				local key = gx * 4096 + gz
				GB[key] = GB[key] or {}
				table.insert(GB[key], s)
			end
		end
	end
	function Z3.goneGap(x: number, z: number): number
		local list = GB[math.floor(x / 128) * 4096 + math.floor(z / 128)]
		if not list then return math.huge end
		local best = math.huge
		for _, s in list do
			local dx, dz = s.bx - s.ax, s.bz - s.az
			local u = math.clamp(((x - s.ax) * dx + (z - s.az) * dz) / (dx * dx + dz * dz), 0, 1)
			best = math.min(best, math.sqrt((s.ax + dx * u - x) ^ 2 + (s.az + dz * u - z) ^ 2) - s.full)
		end
		return best
	end
	-- 6. WHAT STANDS (72_district_C.lua builds it). BLOCKS: id, kind, lot (inside the sidewalks)
	Z3.blocks = {
		{ id = "B01", kind = "court", lot = { 6438, 5553, 6427.51, 5553, 6420.01, 5553.23, 6412.99, 5553.44, 6399.73, 5550.18, 6367.3, 5548.62, 6335.97, 5553.44, 6305.82, 5559.98, 6276.14, 5568.36, 6247.02, 5578.52, 6237.81, 5582.38, 6232.26, 5584.71, 6226.71, 5587.04, 6218.57, 5590.45, 6217.83, 5590.82, 6214.59, 5584.73, 6210.06, 5576.21, 6205.53, 5567.7, 6201, 5559.18, 6196.48, 5550.67, 6181.02, 5521.6, 6156.18, 5474.87, 6151.65, 5466.36, 6147.12, 5457.84, 6142.59, 5449.32, 6138.06, 5440.81, 6125.86, 5417.85, 6113.65, 5394.9, 6108.77, 5385.72, 6103.89, 5376.54, 6099.01, 5367.36, 6071.87, 5316.31, 6049.42, 5274.1, 6044.54, 5264.92, 6039.66, 5255.74, 6034.78, 5246.56, 6032.28, 5241.86, 6041.19, 5237.37, 6077.66, 5221, 6114.82, 5206.25, 6152.6, 5193.18, 6190.93, 5181.79, 6229.72, 5172.12, 6268.91, 5164.18, 6308.4, 5157.99, 6348.14, 5153.56, 6388.03, 5150.9, 6420.16, 5150.18, 6428.33, 5150, 6438, 5150 } },
		{ id = "B02", kind = "square", lot = { 6228.46, 5674.77, 6251.76, 5663.28, 6257.64, 5660.82, 6263.2, 5658.49, 6268.75, 5656.16, 6275.7, 5653.25, 6300.21, 5644.69, 6325.19, 5637.64, 6350.55, 5632.14, 6374.07, 5628.52, 6395.67, 5623.42, 6414.94, 5617.41, 6421.96, 5617.2, 6428.49, 5617, 6438, 5617, 6438, 6050, 6438, 6483, 6428.95, 6483, 6421.9, 6478.8, 6414.7, 6478.58, 6402.58, 6478.21, 6374.07, 6471.48, 6350.55, 6467.86, 6325.19, 6462.36, 6300.21, 6455.31, 6275.7, 6446.75, 6251.76, 6436.72, 6228.46, 6425.22, 6207, 6413, 6200.39, 6408.71, 6192.8, 6403.78, 6186.27, 6399.54, 6166.35, 6384.89, 6147.59, 6369.34, 6141.59, 6363.77, 6135.25, 6357.87, 6129.75, 6352.75, 6126.35, 6349.21, 6112.89, 6335.16, 6097.06, 6316.63, 6085.29, 6301.13, 6082.32, 6297.22, 6078.13, 6290.98, 6073.29, 6283.8, 6068.72, 6277, 6056.33, 6256.09, 6044.02, 6232.12, 6041.89, 6227.25, 6039.17, 6221, 6033.27, 6207.48, 6024.11, 6182.21, 6016.56, 6156.41, 6010.65, 6130.18, 6006.42, 6103.63, 6005.02, 6088.95, 6004.37, 6082.17, 6003.87, 6076.87, 6003.02, 6049.98, 6003.81, 6024.06, 6004.39, 6017.71, 6005.11, 6009.9, 6006.19, 5998.21, 6010.14, 5972.55, 6015.64, 5947.19, 6022.69, 5922.21, 6031.25, 5897.7, 6041.28, 5873.76, 6052.76, 5850.48, 6058.59, 5840.29, 6062.48, 5833.48, 6065.64, 5827.95, 6079.89, 5806.22, 6094.83, 5786.17, 6099.61, 5780.48, 6105.66, 5773.29, 6110.94, 5767.01, 6128.15, 5748.84, 6146.4, 5731.71, 6165.62, 5715.68, 6185.76, 5700.81, 6192.64, 5696.34, 6200.51, 5691.22, 6206.74, 5687.16 } },
		{ id = "B03", kind = "terrace", lot = { 6164.84, 5618.97, 6156.86, 5624.17, 6149, 5629.29, 6140.14, 5635.05, 6116.21, 5652.72, 6093.37, 5671.76, 6071.68, 5692.12, 6051.23, 5713.72, 6044.43, 5721.8, 6038.39, 5728.99, 6032.26, 5736.28, 6026.62, 5732.33, 6017.68, 5726.06, 6008.73, 5719.8, 5999.79, 5713.54, 5968.05, 5691.32, 5919.93, 5657.63, 5910.99, 5651.36, 5902.04, 5645.1, 5893.1, 5638.83, 5888.83, 5635.85, 5892.16, 5631.35, 5896.86, 5625.65, 5914.8, 5603.88, 5938.85, 5577.64, 5964.25, 5552.68, 5977.58, 5540.89, 5990.91, 5529.1, 6018.77, 5506.93, 6047.75, 5486.26, 6071.55, 5471.1, 6077.78, 5467.13, 6082.64, 5464.38, 6085.09, 5468.98, 6089.62, 5477.49, 6094.14, 5486.01, 6098.67, 5494.52, 6103.2, 5503.04, 6128.04, 5549.77, 6143.5, 5578.83, 6148.03, 5587.35, 6152.56, 5595.87, 6157.08, 5604.38, 6161.61, 5612.9 } },
		{ id = "B04", kind = "court", lot = { 5997.86, 5785.43, 5997.4, 5786.13, 5993.02, 5793.79, 5989.14, 5800.59, 5982.09, 5812.91, 5968.45, 5840.57, 5956.52, 5869.02, 5946.36, 5898.14, 5937.98, 5927.82, 5931.44, 5957.97, 5926.75, 5988.45, 5925.45, 6002.58, 5924.73, 6010.38, 5923.92, 6019.17, 5923.9, 6020, 5917, 6020, 5907.33, 6020, 5897.66, 6020, 5888, 6020, 5878.33, 6020, 5845.5, 6020, 5806.67, 6020, 5797, 6020, 5787.34, 6020, 5777.67, 6020, 5768, 6020, 5748.84, 6020, 5749.06, 6012.26, 5749.84, 6002.84, 5750.38, 5996.4, 5750.92, 5989.95, 5752.2, 5974.63, 5757.42, 5937.24, 5764.72, 5900.19, 5774.05, 5863.61, 5785.41, 5827.6, 5798.74, 5792.27, 5814.02, 5757.74, 5831.19, 5724.11, 5845.4, 5699.71, 5850.19, 5691.49, 5854.46, 5685.02, 5858.68, 5687.98, 5867.63, 5694.25, 5876.57, 5700.51, 5885.52, 5706.77, 5933.64, 5740.47, 5965.37, 5762.69, 5974.32, 5768.95, 5983.26, 5775.21, 5992.21, 5781.48 } },
		{ id = "B05", kind = "deco", lot = { 5923.93, 6080, 5923.99, 6081.93, 5924.73, 6089.75, 5925.38, 6096.53, 5927.02, 6113.73, 5932.05, 6145.28, 5939.07, 6176.45, 5948.04, 6207.11, 5958.93, 6237.14, 5965.84, 6252.98, 5968.56, 6259.23, 5971.7, 6266.42, 5972.59, 6268.14, 5966.53, 6271.5, 5958.49, 6275.95, 5950.45, 6280.41, 5942.42, 6284.86, 5903.99, 6306.16, 5848.07, 6337.16, 5840.04, 6341.61, 5832, 6346.07, 5823.96, 6350.52, 5819.46, 6353.02, 5815.68, 6345.72, 5813.13, 6340.05, 5810.36, 6333.88, 5800.02, 6310.83, 5786.35, 6275.12, 5774.71, 6238.7, 5765.14, 6201.68, 5757.66, 6164.18, 5752.3, 6126.32, 5751.26, 6113.97, 5750.55, 6105.55, 5749.84, 6097.13, 5749.08, 6088.22, 5748.85, 6080, 5768, 6080, 5777.67, 6080, 5787.34, 6080, 5797, 6080, 5806.67, 6080, 5845.5, 6080, 5878.33, 6080, 5888, 6080, 5897.66, 6080, 5907.33, 6080, 5917, 6080 } },
		{ id = "B06", kind = "carpark", lot = { 6001.65, 6320.63, 6006.91, 6328.45, 6011.75, 6335.64, 6017.22, 6343.78, 6021.58, 6349.51, 6034.74, 6366.84, 6053.54, 6388.86, 6068.6, 6404.57, 6073.58, 6409.76, 6080.76, 6416.44, 6087.11, 6422.34, 6094.01, 6428.76, 6089.76, 6434.2, 6083.03, 6442.81, 6076.31, 6451.41, 6069.59, 6460.02, 6045.74, 6490.55, 6009.57, 6536.83, 6002.85, 6545.44, 5996.13, 6554.04, 5989.4, 6562.65, 5986.18, 6566.78, 5983, 6564.17, 5976.84, 6558.56, 5957.78, 6541.2, 5933.73, 6517, 5910.93, 6491.62, 5889.43, 6465.13, 5869.29, 6437.59, 5855.13, 6416.05, 5850.55, 6409.08, 5848.47, 6405.54, 5853.05, 6403, 5861.09, 6398.55, 5869.12, 6394.09, 5877.16, 6389.64, 5933.08, 6358.64, 5971.5, 6337.34, 5979.54, 6332.89, 5987.58, 6328.43, 5995.61, 6323.98 } },
		{ id = "B07", kind = "deco", lot = { 6141.28, 6465.71, 6149.23, 6470.87, 6156.82, 6475.8, 6165.38, 6481.36, 6190.93, 6495.92, 6218.57, 6509.55, 6247.02, 6521.48, 6276.14, 6531.64, 6305.82, 6540.02, 6335.97, 6546.56, 6367.3, 6551.38, 6395.47, 6550.02, 6412.5, 6550.54, 6419.7, 6550.76, 6426.99, 6547, 6438, 6547, 6438, 6950, 6428.33, 6950, 6421.08, 6949.84, 6388.22, 6949.11, 6348.52, 6946.48, 6308.97, 6942.09, 6269.66, 6935.95, 6230.65, 6928.09, 6192.03, 6918.51, 6153.87, 6907.23, 6116.25, 6894.27, 6079.24, 6879.67, 6042.91, 6863.44, 6007.33, 6845.63, 5972.57, 6826.26, 5938.71, 6805.37, 5905.8, 6783, 5897.96, 6777.15, 5901.24, 6772.95, 5907.64, 6764.76, 5914.04, 6756.57, 5920.44, 6748.38, 5949.88, 6710.7, 5985.47, 6665.14, 5991.87, 6656.95, 5998.27, 6648.76, 6004.67, 6640.57, 6020.68, 6620.08, 6036.68, 6599.59, 6043.41, 6590.98, 6050.13, 6582.38, 6056.85, 6573.77, 6093.02, 6527.49, 6116.87, 6496.96, 6123.59, 6488.35, 6130.31, 6479.75, 6137.04, 6471.14 } },
		{ id = "B08", kind = "hotelrow", lot = { 6440, 5090, 6427.67, 5090, 6418.83, 5090.2, 6385.36, 5090.94, 6342.81, 5093.78, 6300.43, 5098.51, 6258.3, 5105.11, 6216.5, 5113.58, 6175.12, 5123.9, 6134.24, 5136.04, 6093.94, 5149.99, 6054.3, 5165.71, 6015.39, 5183.18, 5977.32, 5202.36, 5941.56, 5222.36, 5906.71, 5243.86, 5872.8, 5266.83, 5839.9, 5291.22, 5808.07, 5316.99, 5777.37, 5344.1, 5747.86, 5372.49, 5719.58, 5402.12, 5712.37, 5410.35, 5707.28, 5406.09, 5702.2, 5401.82, 5697.11, 5397.55, 5651.51, 5359.28, 5568.99, 5290.04, 5558.83, 5280.17, 5550.87, 5269.81, 5544.5, 5258.4, 5539.86, 5246.18, 5537.03, 5233.43, 5536, 5219.3, 5536, 5185.28, 5536, 5178.64, 5536, 5172, 5536, 5120, 5536, 4870, 5700, 4870, 5959.33, 4870, 6218.67, 4870, 6440, 4870 } },
		{ id = "B09", kind = "yard", lot = { 5738.57, 5471.49, 5763.87, 5442.62, 5790.38, 5414.84, 5818.05, 5388.23, 5846.83, 5362.81, 5876.66, 5338.65, 5907.5, 5315.78, 5939.29, 5294.25, 5971.97, 5274.1, 5979.29, 5270, 5981.8, 5274.73, 5986.68, 5283.91, 5991.56, 5293.09, 5996.44, 5302.26, 6018.89, 5344.48, 6046.03, 5395.53, 6050.91, 5404.71, 6055.79, 5413.89, 6060.68, 5423.06, 6063.86, 5429.05, 6057.17, 5432.83, 6050.06, 5437.37, 6025.38, 5453.09, 5994.69, 5474.98, 5965.19, 5498.44, 5951.07, 5510.93, 5936.96, 5523.42, 5910.07, 5549.84, 5884.6, 5577.63, 5865.99, 5600.21, 5860.63, 5606.72, 5856.06, 5612.9, 5850.5, 5609.01, 5843.03, 5603.77, 5835.55, 5598.54, 5828.08, 5593.31, 5820.6, 5588.07, 5777.6, 5557.96, 5742.79, 5533.59, 5735.31, 5528.35, 5727.84, 5523.12, 5720.36, 5517.88, 5712.89, 5512.65, 5708.51, 5509.59, 5713.99, 5502.12 } },
		{ id = "B10", kind = "lagoonhead", lot = { 5673.81, 5456.32, 5666.38, 5465.58, 5641.61, 5499.36, 5618.33, 5534.2, 5596.59, 5570.03, 5576.44, 5606.76, 5557.91, 5644.35, 5541.04, 5682.7, 5536.73, 5693.79, 5530.48, 5691.51, 5520.74, 5687.97, 5446.19, 5660.84, 5409.6, 5647.53, 5399.86, 5643.99, 5389.83, 5640.34, 5379.81, 5636.69, 5369.79, 5633.04, 5359.76, 5629.4, 5334.08, 5620.05, 5328.07, 5617.87, 5308.39, 5610.71, 5298.37, 5607.06, 5288.34, 5603.41, 5278.32, 5599.76, 5268.3, 5596.12, 5258.9, 5592.7, 5209.54, 5574.74, 5191.74, 5568.84, 5173.2, 5563.88, 5154.41, 5560, 5135.42, 5557.22, 5116.3, 5555.55, 5097.55, 5555, 5082.28, 5555, 5072, 5555, 5050, 5555, 5050, 5492.5, 5050, 5400.79, 5051.41, 5373.87, 5055.5, 5348.03, 5062.28, 5322.76, 5071.65, 5298.33, 5083.53, 5275.02, 5097.78, 5253.08, 5114.24, 5232.74, 5132.74, 5214.24, 5153.08, 5197.78, 5175.02, 5183.53, 5198.33, 5171.65, 5222.76, 5162.28, 5248.03, 5155.5, 5273.87, 5151.41, 5300.79, 5150, 5403, 5150, 5454, 5150, 5476, 5150, 5476, 5172, 5476, 5178.64, 5476, 5185.28, 5476, 5221.48, 5477.51, 5242.14, 5482.23, 5263.44, 5489.98, 5283.82, 5500.61, 5302.86, 5513.89, 5320.17, 5528.75, 5334.6, 5612.94, 5405.24, 5658.55, 5443.51, 5663.63, 5447.78, 5668.72, 5452.05 } },
		{ id = "B11", kind = "carpark", lot = { 5582.25, 5742.27, 5596.48, 5705.66, 5612.3, 5669.7, 5629.67, 5634.47, 5648.57, 5600.03, 5668.95, 5566.45, 5674.1, 5558.74, 5678.47, 5561.8, 5685.95, 5567.03, 5693.42, 5572.27, 5700.9, 5577.5, 5708.37, 5582.73, 5743.18, 5607.11, 5786.19, 5637.22, 5793.66, 5642.46, 5801.14, 5647.69, 5808.61, 5652.92, 5816.09, 5658.16, 5821.68, 5662.07, 5816.19, 5670.39, 5810.84, 5679.58, 5796.06, 5704.94, 5777.89, 5740.54, 5761.71, 5777.11, 5747.59, 5814.51, 5735.57, 5852.64, 5725.68, 5891.37, 5717.96, 5930.6, 5712.43, 5970.2, 5711.06, 5986.62, 5710.52, 5993.07, 5709.98, 5999.52, 5709.1, 6010.04, 5708.83, 6020, 5613, 6020, 5528.66, 6020, 5528.86, 6010.75, 5531.43, 5971.58, 5535.7, 5932.56, 5541.67, 5893.77, 5549.33, 5855.26, 5558.66, 5817.13, 5569.64, 5779.45 } },
		{ id = "B12", kind = "lido", lot = { 5516.21, 5750.17, 5512.4, 5761.41, 5500.68, 5801.61, 5490.74, 5842.28, 5482.57, 5883.35, 5476.2, 5924.73, 5471.64, 5966.36, 5468.91, 6008.14, 5468.65, 6020, 5462, 6020, 5453.17, 6020, 5444.34, 6020, 5378.5, 6020, 5323, 6020, 5265.66, 6020, 5259, 6020, 5248, 6020, 5237.58, 6020, 5227.15, 6020, 5216.73, 6020, 5206.3, 6020, 5173, 6020, 5139.5, 6020, 5113.7, 6020, 5103.27, 6020, 5092.85, 6020, 5082.42, 6020, 5072, 6020, 5050, 6020, 5050, 5895, 5050, 5740, 5050, 5615, 5072, 5615, 5082.28, 5615, 5096.68, 5615, 5112.81, 5615.47, 5128.45, 5616.84, 5143.99, 5619.11, 5159.36, 5622.29, 5174.53, 5626.35, 5189.85, 5631.42, 5238.38, 5649.08, 5247.78, 5652.5, 5257.8, 5656.15, 5267.83, 5659.8, 5277.85, 5663.44, 5287.88, 5667.09, 5307.56, 5674.25, 5313.56, 5676.44, 5339.25, 5685.78, 5349.27, 5689.43, 5359.29, 5693.08, 5369.32, 5696.72, 5379.34, 5700.37, 5389.08, 5703.91, 5425.68, 5717.23, 5500.22, 5744.35, 5509.96, 5747.9 } },
		{ id = "B13", kind = "waterfront", lot = { 5468.66, 6080, 5468.93, 6092.52, 5471.76, 6134.97, 5476.46, 6177.24, 5478.4, 6189.62, 5471.84, 6190.79, 5462.6, 6192.45, 5453.36, 6194.1, 5388.5, 6205.72, 5378.99, 6207.42, 5369.47, 6209.13, 5361.23, 6210.61, 5352.98, 6212.08, 5344.73, 6213.56, 5335.02, 6215.3, 5285.94, 6224.09, 5277.83, 6225.54, 5269.73, 6226.99, 5261.2, 6228.52, 5252.95, 6230, 5244.7, 6231.48, 5236.45, 6232.95, 5187.37, 6241.75, 5177.67, 6243.48, 5168.76, 6245.08, 5159.85, 6246.67, 5151.39, 6248.19, 5145.29, 6249.1, 5135.17, 6250.6, 5119.29, 6252.02, 5102.9, 6252.5, 5085.76, 6252.5, 5034.61, 6252.5, 5026, 6252.5, 5021.6, 6252.5, 5021.9, 6246.64, 5027.1, 6209.96, 5034.45, 6171.95, 5042.1, 6132.46, 5047.88, 6091.64, 5048.48, 6080, 5072, 6080, 5082.42, 6080, 5092.85, 6080, 5103.27, 6080, 5113.7, 6080, 5139.5, 6080, 5173, 6080, 5206.3, 6080, 5216.73, 6080, 5227.15, 6080, 5237.58, 6080, 5248, 6080, 5259, 6080, 5265.66, 6080, 5323, 6080, 5378.5, 6080, 5444.34, 6080, 5453.17, 6080, 5462, 6080 } },
		{ id = "B14", kind = "garden", lot = { 5542.1, 6208.66, 5535.95, 6169.29, 5531.54, 6129.65, 5528.89, 6089.87, 5528.67, 6080, 5613, 6080, 5708.84, 6080, 5709.13, 6090.47, 5709.98, 6100.5, 5710.69, 6108.92, 5711.4, 6117.34, 5712.54, 6130.81, 5718.22, 6170.9, 5726.13, 6210.61, 5736.27, 6249.8, 5748.59, 6288.37, 5763.07, 6326.18, 5773.87, 6350.25, 5776.64, 6356.43, 5779.64, 6363.12, 5784.46, 6372.42, 5778.48, 6375.73, 5770.5, 6380.16, 5762.52, 6384.58, 5754.54, 6389.01, 5746.56, 6393.43, 5700.64, 6418.88, 5663.47, 6439.48, 5655.49, 6443.91, 5647.51, 6448.33, 5639.53, 6452.76, 5631.55, 6457.18, 5626.92, 6459.74, 5624.47, 6455.06, 5621.22, 6448.87, 5603.38, 6410.54, 5587.36, 6371.41, 5573.19, 6331.57, 5560.91, 6291.11, 5550.54, 6250.12, 5549.15, 6243.27 } },
		{ id = "B15", kind = "lagoonhead", lot = { 5489.01, 6248.67, 5490.35, 6255.23, 5492.02, 6263.46, 5503.08, 6307.19, 5516.18, 6350.35, 5531.3, 6392.84, 5548.39, 6434.58, 5567.42, 6475.47, 5571.32, 6482.91, 5588.33, 6515.36, 5606.85, 6547.31, 5626.54, 6578.46, 5647.42, 6608.84, 5669.45, 6638.39, 5673.75, 6643.73, 5668.72, 6647.95, 5663.63, 6652.22, 5658.55, 6656.49, 5612.94, 6694.76, 5528.75, 6765.4, 5513.89, 6779.83, 5500.61, 6797.14, 5489.98, 6816.18, 5482.23, 6836.56, 5477.51, 6857.86, 5476, 6878.52, 5476, 6914.72, 5476, 6921.36, 5476, 6928, 5476, 6950, 5454, 6950, 5403, 6950, 5300.79, 6950, 5273.87, 6948.59, 5248.03, 6944.5, 5222.76, 6937.72, 5198.33, 6928.35, 5175.02, 6916.47, 5153.08, 6902.22, 5132.74, 6885.76, 5114.24, 6867.26, 5097.78, 6846.92, 5083.53, 6824.98, 5071.65, 6801.67, 5062.28, 6777.24, 5055.5, 6751.97, 5051.41, 6726.13, 5050, 6699.21, 5050, 6607.5, 5050, 6514.22, 5047.88, 6473.36, 5042.1, 6432.54, 5034.45, 6393.05, 5027.1, 6355.04, 5021.9, 6318.36, 5021.6, 6312.5, 5026, 6312.5, 5034.61, 6312.5, 5085.76, 6312.5, 5103.79, 6312.5, 5122.83, 6311.94, 5142.25, 6310.21, 5154.12, 6308.45, 5161.09, 6307.41, 5170.43, 6305.73, 5179.34, 6304.14, 5188.24, 6302.54, 5197.95, 6300.81, 5247.03, 6292.01, 5255.28, 6290.54, 5263.53, 6289.06, 5271.78, 6287.58, 5280.31, 6286.05, 5288.41, 6284.6, 5296.52, 6283.15, 5345.6, 6274.36, 5355.31, 6272.62, 5363.56, 6271.14, 5371.8, 6269.67, 5380.05, 6268.19, 5389.57, 6266.48, 5399.08, 6264.78, 5463.94, 6253.16, 5473.18, 6251.51, 5482.42, 6249.85 } },
		{ id = "B16", kind = "court", lot = { 5738.55, 6628.48, 5716.86, 6601.61, 5696.21, 6573.91, 5676.64, 6545.43, 5658.18, 6516.22, 5655.9, 6512.29, 5660.63, 6509.66, 5668.62, 6505.23, 5676.6, 6500.81, 5684.58, 6496.39, 5692.56, 6491.96, 5729.73, 6471.36, 5775.64, 6445.91, 5783.63, 6441.48, 5791.61, 6437.06, 5799.59, 6432.63, 5807.57, 6428.21, 5813.47, 6424.94, 5816.57, 6430.21, 5821.7, 6438.02, 5836.41, 6460.4, 5857.74, 6489.56, 5880.5, 6517.61, 5904.65, 6544.48, 5930.11, 6570.11, 5949.91, 6588.14, 5956.82, 6594.42, 5961.54, 6598.31, 5957.39, 6603.63, 5950.99, 6611.82, 5944.59, 6620.01, 5938.19, 6628.2, 5902.6, 6673.76, 5873.16, 6711.44, 5866.76, 6719.63, 5860.36, 6727.82, 5853.96, 6736.01, 5850.66, 6740.24, 5844.7, 6735.38, 5840.34, 6731.51, 5816.51, 6710.35, 5789.39, 6684.17, 5767.41, 6661.09, 5763.4, 6656.87 } },
		{ id = "B17", kind = "resort", lot = { 5712.36, 6689.66, 5719.08, 6697.33, 5723.96, 6702.47, 5746.81, 6726.45, 5775.73, 6754.39, 5800.5, 6776.38, 5805.8, 6781.08, 5836.97, 6806.51, 5870.98, 6831.88, 5906.08, 6855.74, 5942.2, 6878.02, 5979.28, 6898.68, 6017.23, 6917.69, 6055.98, 6935, 6095.46, 6950.57, 6135.59, 6964.39, 6176.3, 6976.42, 6217.49, 6986.64, 6259.1, 6995.03, 6301.03, 7001.57, 6343.22, 7006.26, 6385.57, 7009.07, 6419.76, 7009.83, 6427.67, 7010, 6440, 7010, 6440, 7230, 6235, 7230, 5992, 7230, 5749, 7230, 5536, 7230, 5536, 6980, 5536, 6928, 5536, 6921.36, 5536, 6914.72, 5536, 6880.7, 5537.03, 6866.57, 5539.86, 6853.82, 5544.5, 6841.6, 5550.87, 6830.19, 5558.83, 6819.83, 5568.99, 6809.96, 5651.51, 6740.72, 5697.11, 6702.45, 5702.2, 6698.18, 5707.28, 6693.91 } },
		{ id = "B18", kind = "verge", lot = { 5476, 5090, 5454, 5090, 5403, 5090, 5299.21, 5090, 5267.59, 5091.66, 5235.54, 5096.73, 5204.19, 5105.13, 5173.89, 5116.76, 5144.98, 5131.5, 5117.76, 5149.17, 5092.54, 5169.59, 5069.59, 5192.54, 5049.17, 5217.76, 5031.5, 5244.98, 5016.76, 5273.89, 5005.13, 5304.19, 4996.73, 5335.54, 4991.66, 5367.59, 4990, 5399.21, 4990, 5492.5, 4990, 5555, 4770, 5555, 4770, 5404.59, 4788.64, 5262.98, 4841.53, 5135.3, 4925.66, 5025.66, 5035.3, 4941.53, 5162.98, 4888.64, 5304.59, 4870, 5476, 4870 } },
		{ id = "B19", kind = "verge", lot = { 4990, 5615, 4990, 5740, 4990, 5895, 4990, 6012, 4770, 6012, 4770, 5817.5, 4770, 5615 } },
		{ id = "B20", kind = "verge", lot = { 4987.8, 6088, 4982.9, 6122.54, 4975.55, 6160.55, 4967.9, 6200.04, 4962.12, 6240.86, 4959.96, 6282.5, 4962.12, 6324.14, 4967.9, 6364.96, 4975.55, 6404.45, 4982.9, 6442.46, 4988.1, 6479.14, 4988.4, 6485, 4770, 6485, 4770, 6282.5, 4770, 6088 } },
		{ id = "B21", kind = "verge", lot = { 4990, 6545, 4990, 6607.5, 4990, 6700.79, 4991.66, 6732.41, 4996.73, 6764.46, 5005.13, 6795.81, 5016.76, 6826.11, 5031.5, 6855.02, 5049.17, 6882.24, 5069.59, 6907.46, 5092.54, 6930.41, 5117.76, 6950.83, 5144.98, 6968.5, 5173.89, 6983.24, 5204.19, 6994.87, 5235.54, 7003.27, 5267.59, 7008.34, 5299.21, 7010, 5403, 7010, 5454, 7010, 5476, 7010, 5476, 7230, 5304.59, 7230, 5162.98, 7211.36, 5035.3, 7158.47, 4925.66, 7074.34, 4841.53, 6964.7, 4789.61, 6839.36, 4771.93, 6545 } },
	}
	-- the sidewalks: each piece's kerb k0 k1 and inner l1 l0, its top at its two mitred ends (h0 at k0 / l0, h1 at k1 / l1:
	-- 0.8 over its street's node height there; level across each end, a box between them climbing, a right-angled end
	-- piece level: no step at any joint), its thickness (2, or down to 0.3 into the ground at its inner edge where its lot
	-- falls away: its own retaining wall); b = a bridge's walk (over the lagoon or the cutting: its inner edge gets the
	-- parapet, nothing under it)
	Z3.walks = {
		{ 6452, 5567, 6427.73, 5567, 6427.51, 5553, 6438, 5553, 0.8, 0.8, 2 },
		{ 6427.73, 5567, 6420.43, 5567.22, 6420.01, 5553.23, 6427.51, 5553, 0.8, 0.82, 2 },
		{ 6420.43, 5567.22, 6413.41, 5567.44, 6412.99, 5553.44, 6420.01, 5553.23, 0.82, 0.94, 2 },
		{ 6413.28, 5562.98, 6399.7, 5559.6, 6399.73, 5550.18, 6412.99, 5553.44, 0.94, 1.26, 2 },
		{ 6399.7, 5559.6, 6368.26, 5558.13, 6367.3, 5548.62, 6399.73, 5550.18, 1.26, 1.9, 2 },
		{ 6368.71, 5562.56, 6338.52, 5567.21, 6335.97, 5553.44, 6367.3, 5548.62, 1.9, 2.54, 2 },
		{ 6338.52, 5567.21, 6309.21, 5573.57, 6305.82, 5559.98, 6335.97, 5553.44, 2.54, 3.18, 2 },
		{ 6309.21, 5573.57, 6280.35, 5581.71, 6276.14, 5568.36, 6305.82, 5559.98, 3.18, 3.83, 2 },
		{ 6280.35, 5581.71, 6252.04, 5591.6, 6247.02, 5578.52, 6276.14, 5568.36, 3.83, 4.47, 2 },
		{ 6252.04, 5591.6, 6243.23, 5595.3, 6237.81, 5582.38, 6247.02, 5578.52, 4.47, 4.66, 2 },
		{ 6243.23, 5595.3, 6237.67, 5597.62, 6232.26, 5584.71, 6237.81, 5582.38, 4.66, 4.77, 2 },
		{ 6237.67, 5597.62, 6232.12, 5599.95, 6226.71, 5587.04, 6232.26, 5584.71, 4.77, 4.8, 2 },
		{ 6232.12, 5599.95, 6224.38, 5603.2, 6218.57, 5590.45, 6226.71, 5587.04, 4.8, 4.8, 2 },
		{ 6224.38, 5603.2, 6213.64, 5608.5, 6217.83, 5590.82, 6218.57, 5590.45, 4.8, 4.8, 2 },
		{ 6213.64, 5608.5, 6203.99, 5590.36, 6214.59, 5584.73, 6217.83, 5590.82, 4.8, 4.8, 2 },
		{ 6203.99, 5590.36, 6199.47, 5581.85, 6210.06, 5576.21, 6214.59, 5584.73, 4.8, 4.89, 2 },
		{ 6199.47, 5581.85, 6194.94, 5573.33, 6205.53, 5567.7, 6210.06, 5576.21, 4.89, 5.15, 2 },
		{ 6194.94, 5573.33, 6190.41, 5564.82, 6201, 5559.18, 6205.53, 5567.7, 5.15, 5.58, 2 },
		{ 6190.41, 5564.82, 6185.88, 5556.3, 6196.48, 5550.67, 6201, 5559.18, 5.58, 6.2, 2 },
		{ 6185.88, 5556.3, 6170.43, 5527.23, 6181.02, 5521.6, 6196.48, 5550.67, 6.2, 8.58, 2 },
		{ 6170.43, 5527.23, 6145.58, 5480.51, 6156.18, 5474.87, 6181.02, 5521.6, 8.58, 12.4, 2 },
		{ 6145.58, 5480.51, 6141.05, 5471.99, 6151.65, 5466.36, 6156.18, 5474.87, 12.4, 13.02, 2 },
		{ 6141.05, 5471.99, 6136.53, 5463.47, 6147.12, 5457.84, 6151.65, 5466.36, 13.02, 13.45, 2.13 },
		{ 6136.53, 5463.47, 6132, 5454.96, 6142.59, 5449.32, 6147.12, 5457.84, 13.45, 13.71, 2 },
		{ 6132, 5454.96, 6127.47, 5446.44, 6138.06, 5440.81, 6142.59, 5449.32, 13.71, 13.8, 2 },
		{ 6127.47, 5446.44, 6115.26, 5423.49, 6125.86, 5417.85, 6138.06, 5440.81, 13.8, 13.8, 2 },
		{ 6115.26, 5423.49, 6103.06, 5400.53, 6113.65, 5394.9, 6125.86, 5417.85, 13.8, 13.8, 2 },
		{ 6103.06, 5400.53, 6098.18, 5391.35, 6108.77, 5385.72, 6113.65, 5394.9, 13.8, 13.7, 2 },
		{ 6098.18, 5391.35, 6093.3, 5382.17, 6103.89, 5376.54, 6108.77, 5385.72, 13.7, 13.39, 2 },
		{ 6093.3, 5382.17, 6088.42, 5372.99, 6099.01, 5367.36, 6103.89, 5376.54, 13.39, 12.89, 2 },
		{ 6088.42, 5372.99, 6038.83, 5279.73, 6049.42, 5274.1, 6099.01, 5367.36, 12.89, 6.71, 2 },
		{ 6038.83, 5279.73, 6033.95, 5270.55, 6044.54, 5264.92, 6049.42, 5274.1, 6.71, 6.21, 2 },
		{ 6033.95, 5270.55, 6029.07, 5261.37, 6039.66, 5255.74, 6044.54, 5264.92, 6.21, 5.9, 2 },
		{ 6029.07, 5261.37, 6024.19, 5252.19, 6034.78, 5246.56, 6039.66, 5255.74, 5.9, 5.8, 2 },
		{ 6024.19, 5252.19, 6015.92, 5236.66, 6032.28, 5241.86, 6034.78, 5246.56, 5.8, 5.8, 2 },
		{ 6015.92, 5236.66, 6036.03, 5226.54, 6041.19, 5237.37, 6032.28, 5241.86, 5.8, 5.77, 2 },
		{ 6036.03, 5226.54, 6072.99, 5209.94, 6077.66, 5221, 6041.19, 5237.37, 5.77, 5.27, 2 },
		{ 6072.99, 5209.94, 6110.65, 5195, 6114.82, 5206.25, 6077.66, 5221, 5.27, 4.77, 2 },
		{ 6110.65, 5195, 6148.93, 5181.75, 6152.6, 5193.18, 6114.82, 5206.25, 4.77, 4.26, 2 },
		{ 6148.93, 5181.75, 6187.77, 5170.21, 6190.93, 5181.79, 6152.6, 5193.18, 4.26, 3.76, 2 },
		{ 6187.77, 5170.21, 6227.08, 5160.41, 6229.72, 5172.12, 6190.93, 5181.79, 3.76, 3.26, 2 },
		{ 6227.08, 5160.41, 6266.78, 5152.37, 6268.91, 5164.18, 6229.72, 5172.12, 3.26, 2.75, 2 },
		{ 6266.78, 5152.37, 6306.81, 5146.09, 6308.4, 5157.99, 6268.91, 5164.18, 2.75, 2.25, 2 },
		{ 6306.81, 5146.09, 6347.07, 5141.6, 6348.14, 5153.56, 6308.4, 5157.99, 2.25, 1.74, 2 },
		{ 6347.07, 5141.6, 6387.5, 5138.9, 6388.03, 5150.9, 6348.14, 5153.56, 1.74, 1.24, 2 },
		{ 6387.5, 5138.9, 6419.9, 5138.18, 6420.16, 5150.18, 6388.03, 5150.9, 1.24, 0.84, 2 },
		{ 6419.9, 5138.18, 6428.2, 5138, 6428.33, 5150, 6420.16, 5150.18, 0.84, 0.8, 2 },
		{ 6428.2, 5138, 6452, 5138, 6438, 5150, 6428.33, 5150, 0.8, 0.8, 2 },
		{ 6452, 5138, 6452, 5567, 6438, 5553, 6438, 5150, 0.8, 0.8, 2 },
		{ 6221.89, 5662.4, 6245.95, 5650.54, 6251.76, 5663.28, 6228.46, 5674.77, 4.8, 4.8, 2 },
		{ 6245.95, 5650.54, 6252.23, 5647.91, 6257.64, 5660.82, 6251.76, 5663.28, 4.8, 4.8, 2 },
		{ 6252.23, 5647.91, 6257.78, 5645.58, 6263.2, 5658.49, 6257.64, 5660.82, 4.8, 4.77, 2 },
		{ 6257.78, 5645.58, 6263.33, 5643.25, 6268.75, 5656.16, 6263.2, 5658.49, 4.77, 4.66, 2 },
		{ 6263.33, 5643.25, 6270.68, 5640.17, 6275.7, 5653.25, 6268.75, 5656.16, 4.66, 4.47, 2 },
		{ 6270.68, 5640.17, 6295.99, 5631.33, 6300.21, 5644.69, 6275.7, 5653.25, 4.47, 3.83, 2 },
		{ 6295.99, 5631.33, 6321.8, 5624.05, 6325.19, 5637.64, 6300.21, 5644.69, 3.83, 3.18, 2 },
		{ 6321.8, 5624.05, 6348, 5618.36, 6350.55, 5632.14, 6325.19, 5637.64, 3.18, 2.54, 2 },
		{ 6348, 5618.36, 6373.11, 5614.5, 6374.07, 5628.52, 6350.55, 5632.14, 2.54, 1.9, 2 },
		{ 6373.36, 5618.11, 6396.83, 5612.41, 6395.67, 5623.42, 6374.07, 5628.52, 1.9, 1.26, 2 },
		{ 6396.83, 5612.41, 6414.62, 5607.04, 6414.94, 5617.41, 6395.67, 5623.42, 1.26, 0.94, 2 },
		{ 6414.51, 5603.42, 6421.53, 5603.21, 6421.96, 5617.2, 6414.94, 5617.41, 0.94, 0.82, 2 },
		{ 6421.53, 5603.21, 6428.27, 5603, 6428.49, 5617, 6421.96, 5617.2, 0.82, 0.8, 2 },
		{ 6428.27, 5603, 6452, 5603, 6438, 5617, 6428.49, 5617, 0.8, 0.8, 2 },
		{ 6452, 5603, 6452, 6050, 6438, 6050, 6438, 5617, 0.8, 0.8, 2 },
		{ 6452, 6050, 6452, 6497, 6438, 6483, 6438, 6050, 0.8, 0.8, 2 },
		{ 6452, 6497, 6428.54, 6497, 6428.95, 6483, 6438, 6483, 0.8, 0.8, 2 },
		{ 6428.54, 6497, 6421.47, 6492.79, 6421.9, 6478.8, 6428.95, 6483, 0.8, 0.83, 2 },
		{ 6421.47, 6492.79, 6414.27, 6492.57, 6414.7, 6478.58, 6421.9, 6478.8, 0.83, 0.94, 2 },
		{ 6414.39, 6488.82, 6401.73, 6488.44, 6402.58, 6478.21, 6414.7, 6478.58, 0.94, 1.27, 2 },
		{ 6401.73, 6488.44, 6373.37, 6481.76, 6374.07, 6471.48, 6402.58, 6478.21, 1.27, 1.93, 2 },
		{ 6373.11, 6485.5, 6348, 6481.64, 6350.55, 6467.86, 6374.07, 6471.48, 1.93, 2.59, 2 },
		{ 6348, 6481.64, 6321.8, 6475.95, 6325.19, 6462.36, 6350.55, 6467.86, 2.59, 3.25, 2 },
		{ 6321.8, 6475.95, 6295.99, 6468.67, 6300.21, 6455.31, 6325.19, 6462.36, 3.25, 3.91, 2 },
		{ 6295.99, 6468.67, 6270.68, 6459.83, 6275.7, 6446.75, 6300.21, 6455.31, 3.91, 4.57, 2 },
		{ 6270.68, 6459.83, 6245.95, 6449.46, 6251.76, 6436.72, 6275.7, 6446.75, 4.57, 5.23, 2 },
		{ 6245.95, 6449.46, 6221.89, 6437.59, 6228.46, 6425.22, 6251.76, 6436.72, 5.23, 5.89, 2 },
		{ 6221.89, 6437.59, 6199.72, 6424.97, 6207, 6413, 6228.46, 6425.22, 5.89, 6.52, 2 },
		{ 6199.72, 6424.97, 6192.76, 6420.45, 6200.39, 6408.71, 6207, 6413, 6.52, 6.72, 2 },
		{ 6192.76, 6420.45, 6185.65, 6415.83, 6193.53, 6404.26, 6200.39, 6408.71, 6.72, 6.8, 2 },
		{ 6185.65, 6415.83, 6157.58, 6395.8, 6166.12, 6384.7, 6193.53, 6404.26, 6.8, 6.8, 2 },
		{ 6157.58, 6395.8, 6138.35, 6379.87, 6147.59, 6369.34, 6166.12, 6384.7, 6.8, 6.8, 2 },
		{ 6138.35, 6379.87, 6132.06, 6374.02, 6141.59, 6363.77, 6147.59, 6369.34, 6.8, 6.8, 2 },
		{ 6132.06, 6374.02, 6125.71, 6368.12, 6135.25, 6357.87, 6141.59, 6363.77, 6.8, 6.87, 2 },
		{ 6125.71, 6368.12, 6119.92, 6362.73, 6129.75, 6352.75, 6135.25, 6357.87, 6.87, 7.08, 2 },
		{ 6119.92, 6362.73, 6116.25, 6358.9, 6126.35, 6349.21, 6129.75, 6352.75, 7.08, 7.31, 2 },
		{ 6116.25, 6358.9, 6102.5, 6344.55, 6112.89, 6335.16, 6126.35, 6349.21, 7.31, 8.22, 2 },
		{ 6102.5, 6344.55, 6086.15, 6325.41, 6097.06, 6316.63, 6112.89, 6335.16, 8.22, 9.38, 2 },
		{ 6086.15, 6325.41, 6074.14, 6309.59, 6085.29, 6301.13, 6097.06, 6316.63, 9.38, 10.29, 2 },
		{ 6074.14, 6309.59, 6070.93, 6305.37, 6082.32, 6297.22, 6085.29, 6301.13, 10.29, 10.52, 2 },
		{ 6070.93, 6305.37, 6066.51, 6298.8, 6078.13, 6290.98, 6082.32, 6297.22, 10.52, 10.73, 2 },
		{ 6066.51, 6298.8, 6061.68, 6291.61, 6073.29, 6283.8, 6078.13, 6290.98, 10.73, 10.8, 2 },
		{ 6061.68, 6291.61, 6056.88, 6284.48, 6068.72, 6277, 6073.29, 6283.8, 10.8, 10.8, 2 },
		{ 6056.88, 6284.48, 6044.07, 6262.86, 6056.33, 6256.09, 6068.72, 6277, 10.8, 10.8, 2 },
		{ 6044.07, 6262.86, 6031.37, 6238.12, 6044.02, 6232.12, 6056.33, 6256.09, 10.8, 10.8, 2 },
		{ 6031.37, 6238.12, 6029.06, 6232.84, 6041.89, 6227.25, 6044.02, 6232.12, 10.8, 10.8, 2 },
		{ 6029.06, 6232.84, 6026.34, 6226.59, 6039.17, 6221, 6041.89, 6227.25, 10.8, 10.84, 2 },
		{ 6026.34, 6226.59, 6020.26, 6212.67, 6033.27, 6207.48, 6039.17, 6221, 10.84, 11.05, 2 },
		{ 6020.26, 6212.67, 6010.8, 6186.56, 6024.11, 6182.21, 6033.27, 6207.48, 11.05, 11.42, 2 },
		{ 6010.8, 6186.56, 6003, 6159.91, 6016.56, 6156.41, 6024.11, 6182.21, 11.42, 11.8, 2 },
		{ 6003, 6159.91, 5996.9, 6132.82, 6010.65, 6130.18, 6016.56, 6156.41, 11.8, 12.18, 2 },
		{ 5996.9, 6132.82, 5992.52, 6105.4, 6006.42, 6103.63, 6010.65, 6130.18, 12.18, 12.55, 2 },
		{ 5992.52, 6105.4, 5991.08, 6090.28, 6005.02, 6088.95, 6006.42, 6103.63, 12.55, 12.76, 2 },
		{ 5991.08, 6090.28, 5990.44, 6083.49, 6004.37, 6082.17, 6005.02, 6088.95, 12.76, 12.8, 2 },
		{ 5990.44, 6083.49, 5989.89, 6077.76, 6003.87, 6076.87, 6004.37, 6082.17, 12.8, 12.8, 2 },
		{ 5989.89, 6077.76, 5989.01, 6049.99, 6003.02, 6049.98, 6003.87, 6076.87, 12.8, 12.8, 2 },
		{ 5989.01, 6049.99, 5989.83, 6023.2, 6003.81, 6024.06, 6003.02, 6049.98, 12.8, 12.8, 2 },
		{ 5989.83, 6023.2, 5990.45, 6016.42, 6004.39, 6017.71, 6003.81, 6024.06, 12.8, 12.8, 2 },
		{ 5990.45, 6016.42, 5991.17, 6008.62, 6005.11, 6009.9, 6004.39, 6017.71, 12.8, 12.74, 2 },
		{ 5991.17, 6008.62, 5992.28, 5996.5, 6006.19, 5998.21, 6005.11, 6009.9, 12.74, 12.55, 2 },
		{ 5992.28, 5996.5, 5996.36, 5970, 6010.14, 5972.55, 6006.19, 5998.21, 12.55, 12.13, 2 },
		{ 5996.36, 5970, 6002.05, 5943.8, 6015.64, 5947.19, 6010.14, 5972.55, 12.13, 11.72, 2 },
		{ 6002.05, 5943.8, 6009.33, 5917.99, 6022.69, 5922.21, 6015.64, 5947.19, 11.72, 11.3, 2 },
		{ 6009.33, 5917.99, 6018.17, 5892.68, 6031.25, 5897.7, 6022.69, 5922.21, 11.3, 10.88, 2 },
		{ 6018.17, 5892.68, 6028.54, 5867.95, 6041.28, 5873.76, 6031.25, 5897.7, 10.88, 10.47, 2 },
		{ 6028.54, 5867.95, 6040.4, 5843.91, 6052.76, 5850.48, 6041.28, 5873.76, 10.47, 10.05, 2 },
		{ 6040.4, 5843.91, 6046.44, 5833.34, 6058.59, 5840.29, 6052.76, 5850.48, 10.05, 9.86, 2 },
		{ 6046.44, 5833.34, 6050.32, 5826.54, 6062.48, 5833.48, 6058.59, 5840.29, 9.86, 9.8, 2 },
		{ 6050.32, 5826.54, 6053.7, 5820.63, 6065.64, 5827.95, 6062.48, 5833.48, 9.8, 9.8, 2 },
		{ 6053.7, 5820.63, 6068.41, 5798.2, 6079.89, 5806.22, 6065.64, 5827.95, 9.8, 9.8, 2 },
		{ 6068.41, 5798.2, 6083.85, 5777.47, 6094.83, 5786.17, 6079.89, 5806.22, 9.8, 9.8, 2 },
		{ 6083.85, 5777.47, 6088.9, 5771.47, 6099.61, 5780.48, 6094.83, 5786.17, 9.8, 9.8, 2 },
		{ 6088.9, 5771.47, 6094.94, 5764.28, 6105.66, 5773.29, 6099.61, 5780.48, 9.8, 9.72, 2 },
		{ 6094.94, 5764.28, 6100.49, 5757.69, 6110.94, 5767.01, 6105.66, 5773.29, 9.72, 9.47, 2 },
		{ 6100.49, 5757.69, 6118.27, 5738.91, 6128.15, 5748.84, 6110.94, 5767.01, 9.47, 8.39, 2 },
		{ 6118.27, 5738.91, 6137.12, 5721.22, 6146.4, 5731.71, 6128.15, 5748.84, 8.39, 7.3, 2 },
		{ 6137.12, 5721.22, 6156.98, 5704.66, 6165.62, 5715.68, 6146.4, 5731.71, 7.3, 6.21, 2 },
		{ 6156.98, 5704.66, 6177.78, 5689.31, 6185.76, 5700.81, 6165.62, 5715.68, 6.21, 5.13, 2 },
		{ 6177.78, 5689.31, 6185, 5684.6, 6192.64, 5696.34, 6185.76, 5700.81, 5.13, 4.88, 2 },
		{ 6185, 5684.6, 6192.87, 5679.48, 6200.51, 5691.22, 6192.64, 5696.34, 4.88, 4.8, 2 },
		{ 6192.87, 5679.48, 6199.45, 5675.2, 6206.74, 5687.16, 6200.51, 5691.22, 4.8, 4.8, 2 },
		{ 6199.45, 5675.2, 6221.89, 5662.4, 6228.46, 5674.77, 6206.74, 5687.16, 4.8, 4.8, 2 },
		{ 6172.36, 5630.79, 6164.5, 5635.9, 6156.86, 5624.17, 6165.07, 5618.83, 4.8, 4.8, 2 },
		{ 6164.5, 5635.9, 6156.63, 5641.02, 6149, 5629.29, 6156.86, 5624.17, 4.8, 4.88, 2 },
		{ 6156.63, 5641.02, 6148.13, 5646.56, 6140.14, 5635.05, 6149, 5629.29, 4.88, 5.13, 2 },
		{ 6148.13, 5646.56, 6124.86, 5663.74, 6116.21, 5652.72, 6140.14, 5635.05, 5.13, 6.21, 2 },
		{ 6124.86, 5663.74, 6102.65, 5682.25, 6093.37, 5671.76, 6116.21, 5652.72, 6.21, 7.3, 2 },
		{ 6102.65, 5682.25, 6081.56, 5702.05, 6071.68, 5692.12, 6093.37, 5671.76, 7.3, 8.39, 2 },
		{ 6081.56, 5702.05, 6061.68, 5723.04, 6051.23, 5713.72, 6071.68, 5692.12, 8.39, 9.47, 2 },
		{ 6061.68, 5723.04, 6055.14, 5730.81, 6044.43, 5721.8, 6051.23, 5713.72, 9.47, 9.72, 2 },
		{ 6055.14, 5730.81, 6049.1, 5738, 6038.39, 5728.99, 6044.43, 5721.8, 9.72, 9.8, 2 },
		{ 6049.1, 5738, 6043.06, 5745.18, 6032.08, 5736.48, 6038.39, 5728.99, 9.8, 9.8, 2 },
		{ 6036.55, 5753.93, 6019.74, 5742.16, 6026.62, 5732.33, 6032.25, 5736.27, 9.8, 9.8, 2 },
		{ 6019.74, 5742.16, 6010.79, 5735.89, 6017.68, 5726.06, 6026.62, 5732.33, 9.8, 9.91, 2 },
		{ 6010.79, 5735.89, 6001.85, 5729.63, 6008.73, 5719.8, 6017.68, 5726.06, 9.91, 10.25, 2 },
		{ 6001.85, 5729.63, 5992.9, 5723.37, 5999.79, 5713.54, 6008.73, 5719.8, 10.25, 10.81, 2 },
		{ 5992.9, 5723.37, 5961.17, 5701.15, 5968.05, 5691.32, 5999.79, 5713.54, 10.81, 13.19, 2 },
		{ 5961.17, 5701.15, 5913.05, 5667.46, 5919.93, 5657.63, 5968.05, 5691.32, 13.19, 16.79, 2 },
		{ 5913.05, 5667.46, 5904.11, 5661.19, 5910.99, 5651.36, 5919.93, 5657.63, 16.79, 17.35, 2 },
		{ 5904.11, 5661.19, 5895.16, 5654.93, 5902.04, 5645.1, 5910.99, 5651.36, 17.35, 17.69, 2 },
		{ 5895.16, 5654.93, 5886.22, 5648.66, 5893.1, 5638.83, 5902.04, 5645.1, 17.69, 17.8, 2 },
		{ 5886.22, 5648.66, 5875.14, 5640.91, 5888.83, 5635.85, 5893.1, 5638.83, 17.8, 17.8, 2 },
		{ 5875.14, 5640.91, 5885.85, 5626.43, 5892.16, 5631.35, 5888.83, 5635.85, 17.8, 17.8, 2 },
		{ 5885.85, 5626.43, 5890.68, 5620.57, 5896.86, 5625.65, 5892.16, 5631.35, 17.8, 17.73, 2 },
		{ 5890.68, 5620.57, 5908.76, 5598.63, 5914.8, 5603.88, 5896.86, 5625.65, 17.73, 17.27, 2 },
		{ 5908.76, 5598.63, 5933.1, 5572.08, 5938.85, 5577.64, 5914.8, 5603.88, 17.27, 16.68, 2 },
		{ 5933.1, 5572.08, 5958.79, 5546.83, 5964.25, 5552.68, 5938.85, 5577.64, 16.68, 16.09, 2 },
		{ 5958.79, 5546.83, 5972.28, 5534.9, 5977.58, 5540.89, 5964.25, 5552.68, 16.09, 15.8, 2 },
		{ 5972.28, 5534.9, 5985.76, 5522.96, 5990.91, 5529.1, 5977.58, 5540.89, 15.8, 15.51, 2 },
		{ 5985.76, 5522.96, 6013.95, 5500.54, 6018.77, 5506.93, 5990.91, 5529.1, 15.51, 14.92, 2 },
		{ 6013.95, 5500.54, 6043.28, 5479.63, 6047.75, 5486.26, 6018.77, 5506.93, 14.92, 14.33, 2 },
		{ 6043.28, 5479.63, 6067.25, 5464.35, 6071.55, 5471.1, 6047.75, 5486.26, 14.33, 13.87, 2 },
		{ 6067.25, 5464.35, 6073.66, 5460.27, 6077.78, 5467.13, 6071.55, 5471.1, 13.87, 13.8, 2 },
		{ 6073.66, 5460.27, 6089.33, 5451.4, 6082.64, 5464.38, 6077.78, 5467.13, 13.8, 13.8, 2 },
		{ 6089.33, 5451.4, 6095.68, 5463.34, 6085.09, 5468.98, 6082.64, 5464.38, 13.8, 13.8, 2 },
		{ 6095.68, 5463.34, 6100.21, 5471.86, 6089.62, 5477.49, 6085.09, 5468.98, 13.8, 13.71, 2 },
		{ 6100.21, 5471.86, 6104.74, 5480.38, 6094.14, 5486.01, 6089.62, 5477.49, 13.71, 13.45, 2 },
		{ 6104.74, 5480.38, 6109.27, 5488.89, 6098.67, 5494.52, 6094.14, 5486.01, 13.45, 13.02, 2 },
		{ 6109.27, 5488.89, 6113.79, 5497.41, 6103.2, 5503.04, 6098.67, 5494.52, 13.02, 12.4, 2 },
		{ 6113.79, 5497.41, 6138.64, 5544.13, 6128.04, 5549.77, 6103.2, 5503.04, 12.4, 8.58, 2 },
		{ 6138.64, 5544.13, 6154.1, 5573.2, 6143.5, 5578.83, 6128.04, 5549.77, 8.58, 6.2, 2 },
		{ 6154.1, 5573.2, 6158.62, 5581.72, 6148.03, 5587.35, 6143.5, 5578.83, 6.2, 5.58, 2 },
		{ 6158.62, 5581.72, 6163.15, 5590.23, 6152.56, 5595.87, 6148.03, 5587.35, 5.58, 5.15, 2 },
		{ 6163.15, 5590.23, 6167.68, 5598.75, 6157.08, 5604.38, 6152.56, 5595.87, 5.15, 4.89, 2 },
		{ 6167.68, 5598.75, 6172.21, 5607.26, 6161.61, 5612.9, 6157.08, 5604.38, 4.89, 4.8, 2 },
		{ 6172.21, 5607.26, 6181.84, 5625.38, 6164.84, 5618.96, 6161.61, 5612.9, 4.8, 4.8, 2 },
		{ 6015.91, 5783.43, 6009.34, 5793.45, 5997.4, 5786.13, 5997.86, 5785.43, 9.8, 9.8, 2 },
		{ 6009.34, 5793.45, 6005.18, 5800.73, 5993.02, 5793.79, 5997.4, 5786.13, 9.8, 9.8, 2 },
		{ 6005.18, 5800.73, 6001.29, 5807.54, 5989.14, 5800.59, 5993.02, 5793.79, 9.8, 9.86, 2 },
		{ 6001.29, 5807.54, 5994.46, 5819.48, 5982.09, 5812.91, 5989.14, 5800.59, 9.86, 10.05, 2 },
		{ 5994.46, 5819.48, 5981.2, 5846.38, 5968.45, 5840.57, 5982.09, 5812.91, 10.05, 10.47, 2 },
		{ 5981.2, 5846.38, 5969.6, 5874.04, 5956.52, 5869.02, 5968.45, 5840.57, 10.47, 10.88, 2 },
		{ 5969.6, 5874.04, 5959.71, 5902.35, 5946.36, 5898.14, 5956.52, 5869.02, 10.88, 11.3, 2 },
		{ 5959.71, 5902.35, 5951.57, 5931.21, 5937.98, 5927.82, 5946.36, 5898.14, 11.3, 11.72, 2 },
		{ 5951.57, 5931.21, 5945.21, 5960.52, 5931.44, 5957.97, 5937.98, 5927.82, 11.72, 12.13, 2 },
		{ 5945.21, 5960.52, 5940.65, 5990.16, 5926.75, 5988.45, 5931.44, 5957.97, 12.13, 12.55, 2 },
		{ 5940.65, 5990.16, 5939.39, 6003.86, 5925.45, 6002.58, 5926.75, 5988.45, 12.55, 12.74, 2 },
		{ 5939.39, 6003.86, 5938.67, 6011.67, 5924.73, 6010.38, 5925.45, 6002.58, 12.74, 12.8, 2 },
		{ 5938.67, 6011.67, 5937.9, 6020.02, 5923.92, 6019.17, 5924.73, 6010.38, 12.8, 12.8, 2.13 },
		{ 5937.9, 6020.02, 5937.54, 6032, 5923.9, 6020, 5923.92, 6019.17, 12.8, 12.8, 2 },
		{ 5937.54, 6032, 5917, 6032, 5917, 6020, 5923.9, 6020, 12.8, 12.8, 2 },
		{ 5917, 6032, 5907.33, 6032, 5907.33, 6020, 5917, 6020, 12.8, 12.71, 2 },
		{ 5907.33, 6032, 5897.66, 6032, 5897.66, 6020, 5907.33, 6020, 12.71, 12.45, 2 },
		{ 5897.66, 6032, 5888, 6032, 5888, 6020, 5897.66, 6020, 12.45, 12.01, 2 },
		{ 5888, 6032, 5878.33, 6032, 5878.33, 6020, 5888, 6020, 12.01, 11.4, 2 },
		{ 5878.33, 6032, 5806.67, 6032, 5806.67, 6020, 5878.33, 6020, 11.4, 6.2, 2 },
		{ 5806.67, 6032, 5797, 6032, 5797, 6020, 5806.67, 6020, 6.2, 5.59, 2 },
		{ 5797, 6032, 5787.34, 6032, 5787.34, 6020, 5797, 6020, 5.59, 5.15, 2 },
		{ 5787.34, 6032, 5777.67, 6032, 5777.67, 6020, 5787.34, 6020, 5.15, 4.89, 2 },
		{ 5777.67, 6032, 5768, 6032, 5768, 6020, 5777.67, 6020, 4.89, 4.8, 2 },
		{ 5768, 6032, 5728.5, 6032, 5728.83, 6020, 5768, 6020, 4.8, 4.8, 2 },
		{ 5740, 6050, 5741.01, 6013.83, 5749.01, 6014.06, 5748.01, 6050, 25.8, 25.8, 2, b = true },
		{ 5741.01, 6013.83, 5741.07, 6011.81, 5749.06, 6012.26, 5749.01, 6014.06, 25.8, 25.8, 2, b = true },
		{ 5741.07, 6011.81, 5741.87, 6002.18, 5749.84, 6002.84, 5749.06, 6012.26, 25.8, 25.8, 2.05 },
		{ 5741.87, 6002.18, 5742.41, 5995.73, 5750.38, 5996.4, 5749.84, 6002.84, 25.8, 25.76, 2 },
		{ 5742.41, 5995.73, 5742.95, 5989.28, 5750.92, 5989.95, 5750.38, 5996.4, 25.76, 25.64, 2 },
		{ 5742.95, 5989.28, 5744.24, 5973.74, 5752.2, 5974.63, 5750.92, 5989.95, 25.64, 25.26, 2.08 },
		{ 5744.24, 5973.74, 5749.53, 5935.91, 5757.42, 5937.24, 5752.2, 5974.63, 25.26, 24.31, 2.25 },
		{ 5749.53, 5935.91, 5756.91, 5898.43, 5764.72, 5900.19, 5757.42, 5937.24, 24.31, 23.37, 2 },
		{ 5756.91, 5898.43, 5766.36, 5861.41, 5774.05, 5863.61, 5764.72, 5900.19, 23.37, 22.43, 2 },
		{ 5766.36, 5861.41, 5777.84, 5824.98, 5785.41, 5827.6, 5774.05, 5863.61, 22.43, 21.48, 2 },
		{ 5777.84, 5824.98, 5791.34, 5789.24, 5798.74, 5792.27, 5785.41, 5827.6, 21.48, 20.54, 2.33 },
		{ 5791.34, 5789.24, 5806.79, 5754.3, 5814.02, 5757.74, 5798.74, 5792.27, 20.54, 19.6, 2 },
		{ 5806.79, 5754.3, 5824.16, 5720.28, 5831.19, 5724.11, 5814.02, 5757.74, 19.6, 18.66, 2 },
		{ 5824.16, 5720.28, 5838.49, 5695.69, 5845.4, 5699.71, 5831.19, 5724.11, 18.66, 17.96, 2 },
		{ 5838.49, 5695.69, 5843.39, 5687.27, 5850.19, 5691.49, 5845.4, 5699.71, 17.96, 17.81, 2 },
		{ 5843.39, 5687.27, 5854.51, 5670.41, 5854.46, 5685.02, 5850.19, 5691.49, 17.81, 17.8, 2 },
		{ 5854.51, 5670.41, 5865.57, 5678.15, 5858.68, 5687.98, 5854.46, 5685.02, 17.8, 17.8, 2 },
		{ 5865.57, 5678.15, 5874.51, 5684.42, 5867.63, 5694.25, 5858.68, 5687.98, 17.8, 17.69, 2 },
		{ 5874.51, 5684.42, 5883.46, 5690.68, 5876.57, 5700.51, 5867.63, 5694.25, 17.69, 17.35, 2 },
		{ 5883.46, 5690.68, 5892.4, 5696.94, 5885.52, 5706.77, 5876.57, 5700.51, 17.35, 16.79, 2 },
		{ 5892.4, 5696.94, 5940.52, 5730.64, 5933.64, 5740.47, 5885.52, 5706.77, 16.79, 13.19, 2 },
		{ 5940.52, 5730.64, 5972.25, 5752.86, 5965.37, 5762.69, 5933.64, 5740.47, 13.19, 10.81, 2 },
		{ 5972.25, 5752.86, 5981.2, 5759.12, 5974.32, 5768.95, 5965.37, 5762.69, 10.81, 10.25, 2 },
		{ 5981.2, 5759.12, 5990.14, 5765.38, 5983.26, 5775.21, 5974.32, 5768.95, 10.25, 9.91, 2 },
		{ 5990.14, 5765.38, 5999.09, 5771.65, 5992.21, 5781.48, 5983.26, 5775.21, 9.91, 9.8, 2 },
		{ 5999.09, 5771.65, 6015.91, 5783.43, 5997.86, 5785.43, 5992.21, 5781.48, 9.8, 9.8, 2 },
		{ 5937.56, 6068, 5937.97, 6081.04, 5923.99, 6081.93, 5923.93, 6080, 12.8, 12.8, 2 },
		{ 5937.97, 6081.04, 5938.67, 6088.42, 5924.73, 6089.75, 5923.99, 6081.93, 12.8, 12.8, 2.28 },
		{ 5938.67, 6088.42, 5939.32, 6095.2, 5925.38, 6096.53, 5924.73, 6089.75, 12.8, 12.76, 2 },
		{ 5939.32, 6095.2, 5940.91, 6111.97, 5927.02, 6113.73, 5925.38, 6096.53, 12.76, 12.55, 2 },
		{ 5940.91, 6111.97, 5945.81, 6142.64, 5932.05, 6145.28, 5927.02, 6113.73, 12.55, 12.18, 2 },
		{ 5945.81, 6142.64, 5952.63, 6172.94, 5939.07, 6176.45, 5932.05, 6145.28, 12.18, 11.8, 2 },
		{ 5952.63, 6172.94, 5961.35, 6202.75, 5948.04, 6207.11, 5939.07, 6176.45, 11.8, 11.42, 2 },
		{ 5961.35, 6202.75, 5971.94, 6231.95, 5958.93, 6237.14, 5948.04, 6207.11, 11.42, 11.05, 2 },
		{ 5971.94, 6231.95, 5978.67, 6247.38, 5965.84, 6252.98, 5958.93, 6237.14, 11.05, 10.84, 2 },
		{ 5978.67, 6247.38, 5981.4, 6253.63, 5968.56, 6259.23, 5965.84, 6252.98, 10.84, 10.8, 2 },
		{ 5981.4, 6253.63, 5984.36, 6260.42, 5971.7, 6266.42, 5968.56, 6259.23, 10.8, 10.8, 2 },
		{ 5984.36, 6260.42, 5990.32, 6272.03, 5972.59, 6268.14, 5971.7, 6266.42, 10.8, 10.8, 2 },
		{ 5990.32, 6272.03, 5972.34, 6281.99, 5966.53, 6271.5, 5972.59, 6268.14, 10.8, 10.8, 2 },
		{ 5972.34, 6281.99, 5964.31, 6286.45, 5958.49, 6275.95, 5966.53, 6271.5, 10.8, 10.88, 2 },
		{ 5964.31, 6286.45, 5956.27, 6290.9, 5950.45, 6280.41, 5958.49, 6275.95, 10.88, 11.12, 2 },
		{ 5956.27, 6290.9, 5948.23, 6295.36, 5942.42, 6284.86, 5950.45, 6280.41, 11.12, 11.51, 2 },
		{ 5948.23, 6295.36, 5909.81, 6316.66, 5903.99, 6306.16, 5942.42, 6284.86, 11.51, 13.78, 2 },
		{ 5909.81, 6316.66, 5853.89, 6347.65, 5848.07, 6337.16, 5903.99, 6306.16, 13.78, 17.09, 2 },
		{ 5853.89, 6347.65, 5845.85, 6352.11, 5840.04, 6341.61, 5848.07, 6337.16, 17.09, 17.48, 2 },
		{ 5845.85, 6352.11, 5837.82, 6356.56, 5832, 6346.07, 5840.04, 6341.61, 17.48, 17.72, 2 },
		{ 5837.82, 6356.56, 5829.78, 6361.02, 5823.96, 6350.52, 5832, 6346.07, 17.72, 17.8, 2 },
		{ 5829.78, 6361.02, 5817.98, 6367.56, 5819.46, 6353.02, 5823.96, 6350.52, 17.8, 17.8, 2 },
		{ 5817.98, 6367.56, 5808.47, 6349.2, 5815.68, 6345.72, 5819.46, 6353.02, 17.8, 17.81, 2 },
		{ 5808.47, 6349.2, 5805.84, 6343.33, 5813.13, 6340.05, 5815.68, 6345.72, 17.81, 17.9, 2 },
		{ 5805.84, 6343.33, 5803.07, 6337.15, 5810.36, 6333.88, 5813.13, 6340.05, 17.9, 18.07, 2 },
		{ 5803.07, 6337.15, 5792.63, 6313.9, 5800.02, 6310.83, 5810.36, 6333.88, 18.07, 18.89, 2 },
		{ 5792.63, 6313.9, 5778.8, 6277.77, 5786.35, 6275.12, 5800.02, 6310.83, 18.89, 20.13, 2 },
		{ 5778.8, 6277.77, 5767.03, 6240.92, 5774.71, 6238.7, 5786.35, 6275.12, 20.13, 21.38, 2.15 },
		{ 5767.03, 6240.92, 5757.34, 6203.46, 5765.14, 6201.68, 5774.71, 6238.7, 21.38, 22.63, 2 },
		{ 5757.34, 6203.46, 5749.77, 6165.53, 5757.66, 6164.18, 5765.14, 6201.68, 22.63, 23.87, 2 },
		{ 5749.77, 6165.53, 5744.35, 6127.22, 5752.3, 6126.32, 5757.66, 6164.18, 23.87, 25.12, 2.01 },
		{ 5744.35, 6127.22, 5743.29, 6114.65, 5751.26, 6113.97, 5752.3, 6126.32, 25.12, 25.53, 2 },
		{ 5743.29, 6114.65, 5742.58, 6106.23, 5750.55, 6105.55, 5751.26, 6113.97, 25.53, 25.73, 2 },
		{ 5742.58, 6106.23, 5741.87, 6097.81, 5749.84, 6097.13, 5750.55, 6105.55, 25.73, 25.8, 2 },
		{ 5741.87, 6097.81, 5741.09, 6088.67, 5749.08, 6088.22, 5749.84, 6097.13, 25.8, 25.8, 2 },
		{ 5741.09, 6088.67, 5741.02, 6086.16, 5749.02, 6085.94, 5749.08, 6088.22, 25.8, 25.8, 2, b = true },
		{ 5741.02, 6086.16, 5740, 6050, 5748.01, 6050, 5749.02, 6085.94, 25.8, 25.8, 2, b = true },
		{ 5728.51, 6068, 5768, 6068, 5768, 6080, 5728.84, 6080, 4.8, 4.8, 2 },
		{ 5768, 6068, 5777.67, 6068, 5777.67, 6080, 5768, 6080, 4.8, 4.89, 2 },
		{ 5777.67, 6068, 5787.34, 6068, 5787.34, 6080, 5777.67, 6080, 4.89, 5.15, 2 },
		{ 5787.34, 6068, 5797, 6068, 5797, 6080, 5787.34, 6080, 5.15, 5.59, 2 },
		{ 5797, 6068, 5806.67, 6068, 5806.67, 6080, 5797, 6080, 5.59, 6.2, 2 },
		{ 5806.67, 6068, 5878.33, 6068, 5878.33, 6080, 5806.67, 6080, 6.2, 11.4, 2 },
		{ 5878.33, 6068, 5888, 6068, 5888, 6080, 5878.33, 6080, 11.4, 12.01, 2 },
		{ 5888, 6068, 5897.66, 6068, 5897.66, 6080, 5888, 6080, 12.01, 12.45, 2 },
		{ 5897.66, 6068, 5907.33, 6068, 5907.33, 6080, 5897.66, 6080, 12.45, 12.71, 2 },
		{ 5907.33, 6068, 5917, 6068, 5917, 6080, 5907.33, 6080, 12.71, 12.8, 2 },
		{ 5917, 6068, 5937.56, 6068, 5923.93, 6080, 5917, 6080, 12.8, 12.8, 2 },
		{ 6012.9, 6312.27, 6018.53, 6320.64, 6006.91, 6328.45, 6001.06, 6319.75, 10.8, 10.8, 2 },
		{ 6018.53, 6320.64, 6023.37, 6327.82, 6011.75, 6335.64, 6006.91, 6328.45, 10.8, 10.73, 2 },
		{ 6023.37, 6327.82, 6028.62, 6335.63, 6017.22, 6343.78, 6011.75, 6335.64, 10.73, 10.52, 2 },
		{ 6028.62, 6335.63, 6032.73, 6341.04, 6021.58, 6349.51, 6017.22, 6343.78, 10.52, 10.29, 2 },
		{ 6032.73, 6341.04, 6045.64, 6358.05, 6034.74, 6366.84, 6021.58, 6349.51, 10.29, 9.38, 2 },
		{ 6045.64, 6358.05, 6063.93, 6379.46, 6053.54, 6388.86, 6034.74, 6366.84, 9.38, 8.22, 2 },
		{ 6063.93, 6379.46, 6078.71, 6394.88, 6068.6, 6404.57, 6053.54, 6388.86, 8.22, 7.31, 2 },
		{ 6078.71, 6394.88, 6083.41, 6399.78, 6073.58, 6409.76, 6068.6, 6404.57, 7.31, 7.08, 2 },
		{ 6083.41, 6399.78, 6090.3, 6406.19, 6080.76, 6416.44, 6073.58, 6409.76, 7.08, 6.87, 2 },
		{ 6090.3, 6406.19, 6096.64, 6412.09, 6087.11, 6422.34, 6080.76, 6416.44, 6.87, 6.8, 2 },
		{ 6096.64, 6412.09, 6104.02, 6418.96, 6094.78, 6429.48, 6087.11, 6422.34, 6.8, 6.8, 2 },
		{ 6111.84, 6425.43, 6099.21, 6441.59, 6089.76, 6434.2, 6093.97, 6428.81, 6.8, 6.8, 2 },
		{ 6099.21, 6441.59, 6092.49, 6450.2, 6083.03, 6442.81, 6089.76, 6434.2, 6.8, 6.91, 2 },
		{ 6092.49, 6450.2, 6085.77, 6458.8, 6076.31, 6451.41, 6083.03, 6442.81, 6.91, 7.25, 2 },
		{ 6085.77, 6458.8, 6079.04, 6467.41, 6069.59, 6460.02, 6076.31, 6451.41, 7.25, 7.81, 2 },
		{ 6079.04, 6467.41, 6055.19, 6497.93, 6045.74, 6490.55, 6069.59, 6460.02, 7.81, 10.19, 2 },
		{ 6055.19, 6497.93, 6019.03, 6544.22, 6009.57, 6536.83, 6045.74, 6490.55, 10.19, 13.79, 2 },
		{ 6019.03, 6544.22, 6012.31, 6552.83, 6002.85, 6545.44, 6009.57, 6536.83, 13.79, 14.35, 2 },
		{ 6012.31, 6552.83, 6005.58, 6561.43, 5996.13, 6554.04, 6002.85, 6545.44, 14.35, 14.69, 2 },
		{ 6005.58, 6561.43, 5998.86, 6570.04, 5989.4, 6562.65, 5996.13, 6554.04, 14.69, 14.8, 2 },
		{ 5998.86, 6570.04, 5990.52, 6580.71, 5986.18, 6566.78, 5989.4, 6562.65, 14.8, 14.8, 2 },
		{ 5990.52, 6580.71, 5977.77, 6570.22, 5983, 6564.17, 5986.18, 6566.78, 14.8, 14.8, 2 },
		{ 5977.77, 6570.22, 5971.45, 6564.47, 5976.84, 6558.56, 5983, 6564.17, 14.8, 14.86, 2 },
		{ 5971.45, 6564.47, 5952.24, 6546.98, 5957.78, 6541.2, 5976.84, 6558.56, 14.86, 15.25, 2 },
		{ 5952.24, 6546.98, 5927.91, 6522.5, 5933.73, 6517, 5957.78, 6541.2, 15.25, 15.78, 2 },
		{ 5927.91, 6522.5, 5904.84, 6496.82, 5910.93, 6491.62, 5933.73, 6517, 15.78, 16.3, 2 },
		{ 5904.84, 6496.82, 5883.09, 6470.02, 5889.43, 6465.13, 5910.93, 6491.62, 16.3, 16.82, 2 },
		{ 5883.09, 6470.02, 5862.71, 6442.16, 5869.29, 6437.59, 5889.43, 6465.13, 16.82, 17.35, 2 },
		{ 5862.71, 6442.16, 5848.44, 6420.44, 5855.13, 6416.05, 5869.29, 6437.59, 17.35, 17.74, 2 },
		{ 5848.44, 6420.44, 5843.75, 6413.31, 5850.55, 6409.08, 5855.13, 6416.05, 17.74, 17.8, 2 },
		{ 5843.75, 6413.31, 5835.39, 6399.07, 5848.47, 6405.54, 5850.55, 6409.08, 17.8, 17.8, 2 },
		{ 5835.39, 6399.07, 5847.23, 6392.5, 5853.05, 6403, 5848.47, 6405.54, 17.8, 17.8, 2 },
		{ 5847.23, 6392.5, 5855.27, 6388.05, 5861.09, 6398.55, 5853.05, 6403, 17.8, 17.72, 2 },
		{ 5855.27, 6388.05, 5863.31, 6383.6, 5869.12, 6394.09, 5861.09, 6398.55, 17.72, 17.48, 2 },
		{ 5863.31, 6383.6, 5871.34, 6379.14, 5877.16, 6389.64, 5869.12, 6394.09, 17.48, 17.09, 2 },
		{ 5871.34, 6379.14, 5927.26, 6348.14, 5933.08, 6358.64, 5877.16, 6389.64, 17.09, 13.78, 2 },
		{ 5927.26, 6348.14, 5965.69, 6326.85, 5971.5, 6337.34, 5933.08, 6358.64, 13.78, 11.51, 2 },
		{ 5965.69, 6326.85, 5973.72, 6322.39, 5979.54, 6332.89, 5971.5, 6337.34, 11.51, 11.12, 2 },
		{ 5973.72, 6322.39, 5981.76, 6317.94, 5987.58, 6328.43, 5979.54, 6332.89, 11.12, 10.88, 2 },
		{ 5981.76, 6317.94, 5989.8, 6313.48, 5995.61, 6323.98, 5987.58, 6328.43, 10.88, 10.8, 2 },
		{ 5989.8, 6313.48, 6007.73, 6303.54, 6001.6, 6320.66, 5995.61, 6323.98, 10.8, 10.8, 2 },
		{ 6148.71, 6453.84, 6156.85, 6459.13, 6149.23, 6470.87, 6140.75, 6465.36, 6.8, 6.8, 2 },
		{ 6156.85, 6459.13, 6164.44, 6464.06, 6156.82, 6475.8, 6149.23, 6470.87, 6.8, 6.72, 2 },
		{ 6164.44, 6464.06, 6172.67, 6469.4, 6165.38, 6481.36, 6156.82, 6475.8, 6.72, 6.52, 2 },
		{ 6172.67, 6469.4, 6197.5, 6483.55, 6190.93, 6495.92, 6165.38, 6481.36, 6.52, 5.89, 2 },
		{ 6197.5, 6483.55, 6224.38, 6496.8, 6218.57, 6509.55, 6190.93, 6495.92, 5.89, 5.23, 2 },
		{ 6224.38, 6496.8, 6252.04, 6508.4, 6247.02, 6521.48, 6218.57, 6509.55, 5.23, 4.57, 2 },
		{ 6252.04, 6508.4, 6280.35, 6518.29, 6276.14, 6531.64, 6247.02, 6521.48, 4.57, 3.91, 2 },
		{ 6280.35, 6518.29, 6309.21, 6526.43, 6305.82, 6540.02, 6276.14, 6531.64, 3.91, 3.25, 2 },
		{ 6309.21, 6526.43, 6338.52, 6532.79, 6335.97, 6546.56, 6305.82, 6540.02, 3.25, 2.59, 2 },
		{ 6338.52, 6532.79, 6368.71, 6537.44, 6367.3, 6551.38, 6335.97, 6546.56, 2.59, 1.93, 2 },
		{ 6368.29, 6541.59, 6396.6, 6540.22, 6395.47, 6550.02, 6367.3, 6551.38, 1.93, 1.27, 2 },
		{ 6396.6, 6540.22, 6412.8, 6540.73, 6412.5, 6550.54, 6395.47, 6550.02, 1.27, 0.94, 2 },
		{ 6412.93, 6536.55, 6420.13, 6536.77, 6419.7, 6550.76, 6412.5, 6550.54, 0.94, 0.83, 2 },
		{ 6420.13, 6536.77, 6427.43, 6533, 6426.99, 6547, 6419.7, 6550.76, 0.83, 0.8, 2 },
		{ 6427.43, 6533, 6452, 6533, 6438, 6547, 6426.99, 6547, 0.8, 0.8, 2 },
		{ 6452, 6533, 6452, 6962, 6438, 6950, 6438, 6547, 0.8, 0.8, 2 },
		{ 6452, 6962, 6428.2, 6962, 6428.33, 6950, 6438, 6950, 0.8, 0.8, 2 },
		{ 6428.2, 6962, 6420.82, 6961.84, 6421.08, 6949.84, 6428.33, 6950, 0.8, 0.83, 2 },
		{ 6420.82, 6961.84, 6387.69, 6961.1, 6388.22, 6949.11, 6421.08, 6949.84, 0.83, 1.18, 2 },
		{ 6387.69, 6961.1, 6347.46, 6958.43, 6348.52, 6946.48, 6388.22, 6949.11, 1.18, 1.61, 2 },
		{ 6347.46, 6958.43, 6307.38, 6953.98, 6308.97, 6942.09, 6348.52, 6946.48, 1.61, 2.04, 2 },
		{ 6307.38, 6953.98, 6267.54, 6947.77, 6269.66, 6935.95, 6308.97, 6942.09, 2.04, 2.47, 2 },
		{ 6267.54, 6947.77, 6228.02, 6939.8, 6230.65, 6928.09, 6269.66, 6935.95, 2.47, 2.9, 2 },
		{ 6228.02, 6939.8, 6188.88, 6930.09, 6192.03, 6918.51, 6230.65, 6928.09, 2.9, 3.33, 2 },
		{ 6188.88, 6930.09, 6150.22, 6918.66, 6153.87, 6907.23, 6192.03, 6918.51, 3.33, 3.76, 2 },
		{ 6150.22, 6918.66, 6112.09, 6905.53, 6116.25, 6894.27, 6153.87, 6907.23, 3.76, 4.19, 2 },
		{ 6112.09, 6905.53, 6074.59, 6890.74, 6079.24, 6879.67, 6116.25, 6894.27, 4.19, 4.62, 2 },
		{ 6074.59, 6890.74, 6037.77, 6874.29, 6042.91, 6863.44, 6079.24, 6879.67, 4.62, 5.05, 2 },
		{ 6037.77, 6874.29, 6001.72, 6856.24, 6007.33, 6845.63, 6042.91, 6863.44, 5.05, 5.48, 2 },
		{ 6001.72, 6856.24, 5966.5, 6836.61, 5972.57, 6826.26, 6007.33, 6845.63, 5.48, 5.91, 2 },
		{ 5966.5, 6836.61, 5932.18, 6815.44, 5938.71, 6805.37, 5972.57, 6826.26, 5.91, 6.35, 2 },
		{ 5932.18, 6815.44, 5898.83, 6792.78, 5905.8, 6783, 5938.71, 6805.37, 6.35, 6.78, 2.08 },
		{ 5898.83, 6792.78, 5880.95, 6779.43, 5897.96, 6777.15, 5905.8, 6783, 6.78, 6.8, 2 },
		{ 5880.95, 6779.43, 5891.78, 6765.56, 5901.24, 6772.95, 5897.96, 6777.15, 6.8, 6.8, 2 },
		{ 5891.78, 6765.56, 5898.18, 6757.37, 5907.64, 6764.76, 5901.24, 6772.95, 6.8, 6.9, 2 },
		{ 5898.18, 6757.37, 5904.58, 6749.18, 5914.04, 6756.57, 5907.64, 6764.76, 6.9, 7.21, 2 },
		{ 5904.58, 6749.18, 5910.98, 6740.99, 5920.44, 6748.38, 5914.04, 6756.57, 7.21, 7.71, 2 },
		{ 5910.98, 6740.99, 5976.01, 6657.75, 5985.47, 6665.14, 5920.44, 6748.38, 7.71, 13.89, 2.4 },
		{ 5976.01, 6657.75, 5982.41, 6649.56, 5991.87, 6656.95, 5985.47, 6665.14, 13.89, 14.39, 2 },
		{ 5982.41, 6649.56, 5988.81, 6641.37, 5998.27, 6648.76, 5991.87, 6656.95, 14.39, 14.7, 2 },
		{ 5988.81, 6641.37, 5995.21, 6633.18, 6004.67, 6640.57, 5998.27, 6648.76, 14.7, 14.8, 2 },
		{ 5995.21, 6633.18, 6011.22, 6612.69, 6020.68, 6620.08, 6004.67, 6640.57, 14.8, 14.8, 2 },
		{ 6011.22, 6612.69, 6027.23, 6592.2, 6036.68, 6599.59, 6020.68, 6620.08, 14.8, 14.8, 2 },
		{ 6027.23, 6592.2, 6033.95, 6583.6, 6043.41, 6590.98, 6036.68, 6599.59, 14.8, 14.69, 2 },
		{ 6033.95, 6583.6, 6040.67, 6574.99, 6050.13, 6582.38, 6043.41, 6590.98, 14.69, 14.35, 2 },
		{ 6040.67, 6574.99, 6047.4, 6566.39, 6056.85, 6573.77, 6050.13, 6582.38, 14.35, 13.79, 2 },
		{ 6047.4, 6566.39, 6083.56, 6520.1, 6093.02, 6527.49, 6056.85, 6573.77, 13.79, 10.19, 2 },
		{ 6083.56, 6520.1, 6107.41, 6489.57, 6116.87, 6496.96, 6093.02, 6527.49, 10.19, 7.81, 2 },
		{ 6107.41, 6489.57, 6114.14, 6480.97, 6123.59, 6488.35, 6116.87, 6496.96, 7.81, 7.25, 2 },
		{ 6114.14, 6480.97, 6120.86, 6472.36, 6130.31, 6479.75, 6123.59, 6488.35, 7.25, 6.91, 2 },
		{ 6120.86, 6472.36, 6127.58, 6463.76, 6137.04, 6471.14, 6130.31, 6479.75, 6.91, 6.8, 2 },
		{ 6127.58, 6463.76, 6140.21, 6447.59, 6141.26, 6465.74, 6137.04, 6471.14, 6.8, 6.8, 2 },
		{ 6452, 5102, 6427.8, 5102, 6427.67, 5090, 6452, 5090, 0.8, 0.8, 2 },
		{ 6427.8, 5102, 6419.1, 5102.19, 6418.83, 5090.2, 6427.67, 5090, 0.8, 0.84, 2 },
		{ 6419.1, 5102.19, 6385.9, 5102.93, 6385.36, 5090.94, 6418.83, 5090.2, 0.84, 1.24, 2 },
		{ 6385.9, 5102.93, 6343.88, 5105.74, 6342.81, 5093.78, 6385.36, 5090.94, 1.24, 1.74, 2 },
		{ 6343.88, 5105.74, 6302.02, 5110.4, 6300.43, 5098.51, 6342.81, 5093.78, 1.74, 2.25, 2 },
		{ 6302.02, 5110.4, 6260.42, 5116.92, 6258.3, 5105.11, 6300.43, 5098.51, 2.25, 2.75, 2 },
		{ 6260.42, 5116.92, 6219.14, 5125.29, 6216.5, 5113.58, 6258.3, 5105.11, 2.75, 3.26, 2 },
		{ 6219.14, 5125.29, 6178.28, 5135.48, 6175.12, 5123.9, 6216.5, 5113.58, 3.26, 3.76, 2 },
		{ 6178.28, 5135.48, 6137.91, 5147.47, 6134.24, 5136.04, 6175.12, 5123.9, 3.76, 4.26, 2 },
		{ 6137.91, 5147.47, 6098.12, 5161.24, 6093.94, 5149.99, 6134.24, 5136.04, 4.26, 4.77, 2 },
		{ 6098.12, 5161.24, 6058.97, 5176.77, 6054.3, 5165.71, 6093.94, 5149.99, 4.77, 5.27, 2 },
		{ 6058.97, 5176.77, 6020.55, 5194.02, 6015.39, 5183.18, 6054.3, 5165.71, 5.27, 5.77, 2 },
		{ 6020.55, 5194.02, 5982.95, 5212.96, 5977.32, 5202.36, 6015.39, 5183.18, 5.77, 5.8, 2 },
		{ 5982.95, 5212.96, 5947.64, 5232.71, 5941.56, 5222.36, 5977.32, 5202.36, 5.8, 5.81, 2 },
		{ 5947.64, 5232.71, 5913.22, 5253.94, 5906.71, 5243.86, 5941.56, 5222.36, 5.81, 6.23, 2 },
		{ 5913.22, 5253.94, 5879.74, 5276.62, 5872.8, 5266.83, 5906.71, 5243.86, 6.23, 6.66, 2 },
		{ 5879.74, 5276.62, 5847.25, 5300.7, 5839.9, 5291.22, 5872.8, 5266.83, 6.66, 7.09, 2 },
		{ 5847.25, 5300.7, 5815.82, 5326.16, 5808.07, 5316.99, 5839.9, 5291.22, 7.09, 7.51, 2 },
		{ 5815.82, 5326.16, 5785.51, 5352.92, 5777.37, 5344.1, 5808.07, 5316.99, 7.51, 7.94, 2 },
		{ 5785.51, 5352.92, 5756.36, 5380.96, 5747.86, 5372.49, 5777.37, 5344.1, 7.94, 8.37, 2 },
		{ 5756.36, 5380.96, 5728.44, 5410.22, 5719.58, 5402.12, 5747.86, 5372.49, 8.37, 8.79, 2 },
		{ 5728.44, 5410.22, 5713.65, 5427.09, 5712.37, 5410.35, 5719.58, 5402.12, 8.79, 8.8, 2 },
		{ 5713.65, 5427.09, 5699.57, 5415.28, 5707.28, 5406.09, 5712.37, 5410.35, 8.8, 8.8, 2 },
		{ 5699.57, 5415.28, 5694.49, 5411.01, 5702.2, 5401.82, 5707.28, 5406.09, 8.8, 8.76, 2 },
		{ 5694.49, 5411.01, 5689.4, 5406.74, 5697.11, 5397.55, 5702.2, 5401.82, 8.76, 8.63, 2 },
		{ 5689.4, 5406.74, 5560.94, 5298.95, 5568.99, 5290.04, 5697.11, 5397.55, 8.63, 4.44, 2 },
		{ 5560.94, 5298.95, 5549.84, 5288.17, 5558.83, 5280.17, 5568.99, 5290.04, 4.44, 4.01, 2 },
		{ 5549.84, 5288.17, 5540.82, 5276.42, 5550.87, 5269.81, 5558.83, 5280.17, 4.01, 3.58, 2 },
		{ 5540.82, 5276.42, 5533.6, 5263.48, 5544.5, 5258.4, 5550.87, 5269.81, 3.58, 3.14, 2 },
		{ 5533.6, 5263.48, 5528.33, 5249.63, 5539.86, 5246.18, 5544.5, 5258.4, 3.14, 2.71, 2 },
		{ 5528.33, 5249.63, 5525.12, 5235.17, 5537.03, 5233.43, 5539.86, 5246.18, 2.71, 2.27, 2 },
		{ 5525.12, 5235.17, 5524, 5219.74, 5536, 5219.3, 5537.03, 5233.43, 2.27, 1.84, 2 },
		{ 5524, 5219.74, 5524, 5185.28, 5536, 5185.28, 5536, 5219.3, 1.84, 0.97, 2 },
		{ 5524, 5185.28, 5524, 5178.64, 5536, 5178.64, 5536, 5185.28, 0.97, 0.84, 2 },
		{ 5524, 5178.64, 5524, 5172, 5536, 5172, 5536, 5178.64, 0.84, 0.8, 2 },
		{ 5524, 5172, 5524, 5120, 5530, 5120, 5536, 5172, 0.8, 0.8, 2 },
		{ 5729.37, 5463.78, 5755.01, 5434.52, 5763.87, 5442.62, 5738.57, 5471.49, 8.8, 8.79, 2 },
		{ 5755.01, 5434.52, 5781.87, 5406.37, 5790.38, 5414.84, 5763.87, 5442.62, 8.79, 8.37, 2 },
		{ 5781.87, 5406.37, 5809.91, 5379.4, 5818.05, 5388.23, 5790.38, 5414.84, 8.37, 7.94, 2 },
		{ 5809.91, 5379.4, 5839.08, 5353.65, 5846.83, 5362.81, 5818.05, 5388.23, 7.94, 7.51, 2 },
		{ 5839.08, 5353.65, 5869.31, 5329.17, 5876.66, 5338.65, 5846.83, 5362.81, 7.51, 7.09, 2 },
		{ 5869.31, 5329.17, 5900.56, 5305.99, 5907.5, 5315.78, 5876.66, 5338.65, 7.09, 6.66, 2 },
		{ 5900.56, 5305.99, 5932.78, 5284.17, 5939.29, 5294.25, 5907.5, 5315.78, 6.66, 6.23, 2 },
		{ 5932.78, 5284.17, 5965.89, 5263.75, 5971.97, 5274.1, 5939.29, 5294.25, 6.23, 5.81, 2 },
		{ 5965.89, 5263.75, 5984.13, 5253.54, 5979.29, 5270, 5971.97, 5274.1, 5.81, 5.8, 2 },
		{ 5984.13, 5253.54, 5992.4, 5269.1, 5981.8, 5274.73, 5979.29, 5270, 5.8, 5.8, 2 },
		{ 5992.4, 5269.1, 5997.28, 5278.27, 5986.68, 5283.91, 5981.8, 5274.73, 5.8, 5.9, 2 },
		{ 5997.28, 5278.27, 6002.16, 5287.45, 5991.56, 5293.09, 5986.68, 5283.91, 5.9, 6.21, 2 },
		{ 6002.16, 5287.45, 6007.04, 5296.63, 5996.44, 5302.26, 5991.56, 5293.09, 6.21, 6.71, 2 },
		{ 6007.04, 5296.63, 6056.63, 5389.89, 6046.03, 5395.53, 5996.44, 5302.26, 6.71, 12.89, 2 },
		{ 6056.63, 5389.89, 6061.51, 5399.07, 6050.91, 5404.71, 6046.03, 5395.53, 12.89, 13.39, 2 },
		{ 6061.51, 5399.07, 6066.39, 5408.25, 6055.79, 5413.89, 6050.91, 5404.71, 13.39, 13.7, 2 },
		{ 6066.39, 5408.25, 6071.27, 5417.43, 6060.68, 5423.06, 6055.79, 5413.89, 13.7, 13.8, 2 },
		{ 6071.27, 5417.43, 6078.06, 5430.2, 6063.86, 5429.05, 6060.68, 5423.06, 13.8, 13.8, 2 },
		{ 6078.06, 5430.2, 6061.29, 5439.69, 6057.17, 5432.83, 6063.86, 5429.05, 13.8, 13.8, 2 },
		{ 6061.29, 5439.69, 6054.35, 5444.11, 6050.06, 5437.37, 6057.17, 5432.83, 13.8, 13.87, 2 },
		{ 6054.35, 5444.11, 6029.85, 5459.72, 6025.38, 5453.09, 6050.06, 5437.37, 13.87, 14.33, 2 },
		{ 6029.85, 5459.72, 5999.51, 5481.37, 5994.69, 5474.98, 6025.38, 5453.09, 14.33, 14.92, 2 },
		{ 5999.51, 5481.37, 5970.33, 5504.57, 5965.19, 5498.44, 5994.69, 5474.98, 14.92, 15.51, 2 },
		{ 5970.33, 5504.57, 5956.37, 5516.92, 5951.07, 5510.93, 5965.19, 5498.44, 15.51, 15.8, 2 },
		{ 5956.37, 5516.92, 5942.41, 5529.27, 5936.96, 5523.42, 5951.07, 5510.93, 15.8, 16.09, 2 },
		{ 5942.41, 5529.27, 5915.83, 5555.4, 5910.07, 5549.84, 5936.96, 5523.42, 16.09, 16.68, 2 },
		{ 5915.83, 5555.4, 5890.64, 5582.88, 5884.6, 5577.63, 5910.07, 5549.84, 16.68, 17.27, 2 },
		{ 5890.64, 5582.88, 5872.16, 5605.3, 5865.99, 5600.21, 5884.6, 5577.63, 17.27, 17.73, 2 },
		{ 5872.16, 5605.3, 5866.93, 5611.65, 5860.63, 5606.72, 5865.99, 5600.21, 17.73, 17.8, 2 },
		{ 5866.93, 5611.65, 5855.47, 5627.14, 5856.06, 5612.9, 5860.63, 5606.72, 17.8, 17.8, 2 },
		{ 5855.47, 5627.14, 5843.62, 5618.84, 5850.5, 5609.01, 5856.06, 5612.9, 17.8, 17.8, 2 },
		{ 5843.62, 5618.84, 5836.14, 5613.6, 5843.03, 5603.77, 5850.5, 5609.01, 17.8, 17.72, 2 },
		{ 5836.14, 5613.6, 5828.67, 5608.37, 5835.55, 5598.54, 5843.03, 5603.77, 17.72, 17.49, 2 },
		{ 5828.67, 5608.37, 5821.19, 5603.14, 5828.08, 5593.31, 5835.55, 5598.54, 17.49, 17.1, 2 },
		{ 5821.19, 5603.14, 5813.72, 5597.9, 5820.6, 5588.07, 5828.08, 5593.31, 17.1, 16.55, 2 },
		{ 5813.72, 5597.9, 5735.9, 5543.42, 5742.79, 5533.59, 5820.6, 5588.07, 16.55, 10.05, 2 },
		{ 5735.9, 5543.42, 5728.43, 5538.18, 5735.31, 5528.35, 5742.79, 5533.59, 10.05, 9.5, 2 },
		{ 5728.43, 5538.18, 5720.95, 5532.95, 5727.84, 5523.12, 5735.31, 5528.35, 9.5, 9.11, 2 },
		{ 5720.95, 5532.95, 5713.48, 5527.71, 5720.36, 5517.88, 5727.84, 5523.12, 9.11, 8.88, 2 },
		{ 5713.48, 5527.71, 5706, 5522.48, 5712.89, 5512.65, 5720.36, 5517.88, 8.88, 8.8, 2 },
		{ 5706, 5522.48, 5691.58, 5512.38, 5708.51, 5509.59, 5712.89, 5512.65, 8.8, 8.8, 2 },
		{ 5691.58, 5512.38, 5704.47, 5494.81, 5713.99, 5502.12, 5708.51, 5509.59, 8.8, 8.8, 2 },
		{ 5704.47, 5494.81, 5729.37, 5463.78, 5738.57, 5471.49, 5713.99, 5502.12, 8.8, 8.8, 2 },
		{ 5690.52, 5454.68, 5675.9, 5472.89, 5666.38, 5465.58, 5673.81, 5456.32, 8.8, 8.8, 2 },
		{ 5675.9, 5472.89, 5651.44, 5506.25, 5641.61, 5499.36, 5666.38, 5465.58, 8.8, 8.8, 2 },
		{ 5651.44, 5506.25, 5628.45, 5540.65, 5618.33, 5534.2, 5641.61, 5499.36, 8.8, 8.78, 2 },
		{ 5628.45, 5540.65, 5606.99, 5576.03, 5596.59, 5570.03, 5618.33, 5534.2, 8.78, 8.29, 2 },
		{ 5606.99, 5576.03, 5587.09, 5612.31, 5576.44, 5606.76, 5596.59, 5570.03, 8.29, 7.8, 2 },
		{ 5587.09, 5612.31, 5568.79, 5649.42, 5557.91, 5644.35, 5576.44, 5606.76, 7.8, 7.31, 2 },
		{ 5568.79, 5649.42, 5552.13, 5687.29, 5541.04, 5682.7, 5557.91, 5644.35, 7.31, 6.82, 2 },
		{ 5552.13, 5687.29, 5543.66, 5709.08, 5536.73, 5693.79, 5541.04, 5682.7, 6.82, 6.8, 2 },
		{ 5543.66, 5709.08, 5526.38, 5702.79, 5530.48, 5691.51, 5536.73, 5693.79, 6.8, 6.8, 2 },
		{ 5526.38, 5702.79, 5516.64, 5699.25, 5520.74, 5687.97, 5530.48, 5691.51, 6.8, 6.7, 2 },
		{ 5516.64, 5699.25, 5405.49, 5658.81, 5409.6, 5647.53, 5520.74, 5687.97, 6.7, 4.4, 2 },
		{ 5405.49, 5658.81, 5397.63, 5655.95, 5401.74, 5644.67, 5409.6, 5647.53, 4.4, 4.32, 2.26 },
		{ 5397.63, 5655.95, 5395.75, 5655.26, 5399.86, 5643.99, 5401.74, 5644.67, 4.32, 4.3, 2, b = true },
		{ 5395.75, 5655.26, 5385.73, 5651.62, 5389.83, 5640.34, 5399.86, 5643.99, 4.3, 4.41, 2, b = true },
		{ 5385.73, 5651.62, 5375.71, 5647.97, 5379.81, 5636.69, 5389.83, 5640.34, 4.41, 4.73, 2, b = true },
		{ 5375.71, 5647.97, 5365.68, 5644.32, 5369.79, 5633.04, 5379.81, 5636.69, 4.73, 5.26, 2, b = true },
		{ 5365.68, 5644.32, 5355.66, 5640.67, 5359.76, 5629.4, 5369.79, 5633.04, 5.26, 6.01, 2, b = true },
		{ 5355.66, 5640.67, 5329.97, 5631.33, 5334.08, 5620.05, 5359.76, 5629.4, 6.01, 8.19, 2, b = true },
		{ 5329.97, 5631.33, 5304.29, 5621.98, 5308.39, 5610.71, 5334.08, 5620.05, 8.19, 6.01, 2, b = true },
		{ 5304.29, 5621.98, 5294.26, 5618.34, 5298.37, 5607.06, 5308.39, 5610.71, 6.01, 5.26, 2, b = true },
		{ 5294.26, 5618.34, 5284.24, 5614.69, 5288.34, 5603.41, 5298.37, 5607.06, 5.26, 4.73, 2, b = true },
		{ 5284.24, 5614.69, 5274.22, 5611.04, 5278.32, 5599.76, 5288.34, 5603.41, 4.73, 4.41, 2, b = true },
		{ 5274.22, 5611.04, 5254.79, 5603.98, 5258.9, 5592.7, 5278.32, 5599.76, 4.41, 4.21, 2, b = true },
		{ 5254.79, 5603.98, 5252.85, 5603.27, 5256.91, 5591.98, 5258.9, 5592.7, 4.21, 4.17, 2, b = true },
		{ 5252.85, 5603.27, 5188.24, 5580.31, 5191.64, 5568.78, 5256.91, 5591.98, 4.17, 2.87, 3.1 },
		{ 5188.24, 5580.31, 5152.33, 5571.8, 5154.41, 5559.96, 5191.64, 5568.78, 2.87, 2.19, 2 },
		{ 5152.33, 5571.8, 5115.75, 5567.52, 5116.54, 5555.53, 5154.41, 5559.96, 2.19, 1.52, 2 },
		{ 5115.75, 5567.52, 5082.42, 5567, 5082.52, 5555, 5116.54, 5555.53, 1.52, 0.9, 2 },
		{ 5082.42, 5567, 5072, 5567, 5072, 5555, 5082.52, 5555, 0.9, 0.8, 2 },
		{ 5072, 5567, 5038, 5567, 5050, 5555, 5072, 5555, 0.8, 0.8, 2 },
		{ 5038, 5567, 5038, 5400.47, 5050, 5400.79, 5050, 5555, 0.8, 0.8, 2 },
		{ 5038, 5400.47, 5039.46, 5372.62, 5051.41, 5373.87, 5050, 5400.79, 0.8, 0.8, 2 },
		{ 5039.46, 5372.62, 5043.75, 5345.53, 5055.5, 5348.03, 5051.41, 5373.87, 0.8, 0.8, 2 },
		{ 5043.75, 5345.53, 5050.85, 5319.05, 5062.28, 5322.76, 5055.5, 5348.03, 0.8, 0.8, 2 },
		{ 5050.85, 5319.05, 5060.67, 5293.45, 5071.65, 5298.33, 5062.28, 5322.76, 0.8, 0.8, 2 },
		{ 5060.67, 5293.45, 5073.12, 5269.01, 5083.53, 5275.02, 5071.65, 5298.33, 0.8, 0.8, 2 },
		{ 5073.12, 5269.01, 5088.06, 5246.01, 5097.78, 5253.08, 5083.53, 5275.02, 0.8, 0.8, 2 },
		{ 5088.06, 5246.01, 5105.31, 5224.7, 5114.24, 5232.74, 5097.78, 5253.08, 0.8, 0.8, 2 },
		{ 5105.31, 5224.7, 5124.7, 5205.31, 5132.74, 5214.24, 5114.24, 5232.74, 0.8, 0.8, 2 },
		{ 5124.7, 5205.31, 5146.01, 5188.06, 5153.08, 5197.78, 5132.74, 5214.24, 0.8, 0.8, 2 },
		{ 5146.01, 5188.06, 5169.01, 5173.12, 5175.02, 5183.53, 5153.08, 5197.78, 0.8, 0.8, 2 },
		{ 5169.01, 5173.12, 5193.45, 5160.67, 5198.33, 5171.65, 5175.02, 5183.53, 0.8, 0.8, 2 },
		{ 5193.45, 5160.67, 5219.05, 5150.85, 5222.76, 5162.28, 5198.33, 5171.65, 0.8, 0.8, 2 },
		{ 5219.05, 5150.85, 5245.53, 5143.75, 5248.03, 5155.5, 5222.76, 5162.28, 0.8, 0.8, 2 },
		{ 5245.53, 5143.75, 5272.62, 5139.46, 5273.87, 5151.41, 5248.03, 5155.5, 0.8, 0.8, 2 },
		{ 5272.62, 5139.46, 5300.47, 5138, 5300.79, 5150, 5273.87, 5151.41, 0.8, 0.8, 2 },
		{ 5300.47, 5138, 5488, 5138, 5476, 5150, 5300.79, 5150, 0.8, 0.8, 2 },
		{ 5488, 5138, 5488, 5172, 5476, 5172, 5476, 5150, 0.8, 0.8, 2 },
		{ 5488, 5172, 5488, 5178.64, 5476, 5178.64, 5476, 5172, 0.8, 0.84, 2 },
		{ 5488, 5178.64, 5488, 5185.28, 5476, 5185.28, 5476, 5178.64, 0.84, 0.97, 2 },
		{ 5488, 5185.28, 5488, 5221.05, 5476, 5221.48, 5476, 5185.28, 0.97, 1.84, 2 },
		{ 5488, 5221.05, 5489.41, 5240.4, 5477.51, 5242.14, 5476, 5221.48, 1.84, 2.27, 2 },
		{ 5489.41, 5240.4, 5493.75, 5259.99, 5482.23, 5263.44, 5477.51, 5242.14, 2.27, 2.71, 2 },
		{ 5493.75, 5259.99, 5500.89, 5278.73, 5489.98, 5283.82, 5482.23, 5263.44, 2.71, 3.14, 2 },
		{ 5500.89, 5278.73, 5510.66, 5296.25, 5500.61, 5302.86, 5489.98, 5283.82, 3.14, 3.58, 2 },
		{ 5510.66, 5296.25, 5522.87, 5312.17, 5513.89, 5320.17, 5500.61, 5302.86, 3.58, 4.01, 2 },
		{ 5522.87, 5312.17, 5536.79, 5325.69, 5528.75, 5334.6, 5513.89, 5320.17, 4.01, 4.44, 2 },
		{ 5536.79, 5325.69, 5666.26, 5434.32, 5658.55, 5443.51, 5528.75, 5334.6, 4.44, 8.63, 2 },
		{ 5666.26, 5434.32, 5671.35, 5438.59, 5663.63, 5447.78, 5658.55, 5443.51, 8.63, 8.76, 2 },
		{ 5671.35, 5438.59, 5676.43, 5442.86, 5668.72, 5452.05, 5663.63, 5447.78, 8.76, 8.8, 2 },
		{ 5676.43, 5442.86, 5690.52, 5454.68, 5673.81, 5456.32, 5668.72, 5452.05, 8.8, 8.8, 2 },
		{ 5570.97, 5738.17, 5585.39, 5701.07, 5596.48, 5705.66, 5582.25, 5742.27, 6.8, 6.82, 2 },
		{ 5585.39, 5701.07, 5601.42, 5664.63, 5612.3, 5669.7, 5596.48, 5705.66, 6.82, 7.31, 2 },
		{ 5601.42, 5664.63, 5619.03, 5628.93, 5629.67, 5634.47, 5612.3, 5669.7, 7.31, 7.8, 2 },
		{ 5619.03, 5628.93, 5638.17, 5594.03, 5648.57, 5600.03, 5629.67, 5634.47, 7.8, 8.29, 2 },
		{ 5638.17, 5594.03, 5658.82, 5560, 5668.95, 5566.45, 5648.57, 5600.03, 8.29, 8.78, 2 },
		{ 5658.82, 5560, 5670.93, 5541.87, 5674.1, 5558.74, 5668.95, 5566.45, 8.78, 8.8, 2 },
		{ 5670.93, 5541.87, 5685.35, 5551.97, 5678.47, 5561.8, 5674.1, 5558.74, 8.8, 8.8, 2 },
		{ 5685.35, 5551.97, 5692.83, 5557.2, 5685.95, 5567.03, 5678.47, 5561.8, 8.8, 8.88, 2 },
		{ 5692.83, 5557.2, 5700.3, 5562.44, 5693.42, 5572.27, 5685.95, 5567.03, 8.88, 9.11, 2 },
		{ 5700.3, 5562.44, 5707.78, 5567.67, 5700.9, 5577.5, 5693.42, 5572.27, 9.11, 9.5, 2 },
		{ 5707.78, 5567.67, 5715.26, 5572.9, 5708.37, 5582.73, 5700.9, 5577.5, 9.5, 10.05, 2 },
		{ 5715.26, 5572.9, 5793.07, 5627.39, 5786.19, 5637.22, 5708.37, 5582.73, 10.05, 16.55, 2 },
		{ 5793.07, 5627.39, 5800.55, 5632.63, 5793.66, 5642.46, 5786.19, 5637.22, 16.55, 17.1, 2 },
		{ 5800.55, 5632.63, 5808.02, 5637.86, 5801.14, 5647.69, 5793.66, 5642.46, 17.1, 17.49, 2 },
		{ 5808.02, 5637.86, 5815.5, 5643.09, 5808.61, 5652.92, 5801.14, 5647.69, 17.49, 17.72, 2 },
		{ 5815.5, 5643.09, 5822.97, 5648.33, 5816.09, 5658.16, 5808.61, 5652.92, 17.72, 17.8, 2 },
		{ 5822.97, 5648.33, 5834.85, 5656.64, 5821.68, 5662.07, 5816.09, 5658.16, 17.8, 17.8, 2 },
		{ 5834.85, 5656.64, 5822.99, 5674.61, 5816.19, 5670.39, 5821.68, 5662.07, 17.8, 17.81, 2 },
		{ 5822.99, 5674.61, 5817.75, 5683.6, 5810.84, 5679.58, 5816.19, 5670.39, 17.81, 17.96, 2 },
		{ 5817.75, 5683.6, 5803.09, 5708.77, 5796.06, 5704.94, 5810.84, 5679.58, 17.96, 18.66, 2 },
		{ 5803.09, 5708.77, 5785.11, 5743.98, 5777.89, 5740.54, 5796.06, 5704.94, 18.66, 19.6, 2 },
		{ 5785.11, 5743.98, 5769.12, 5780.14, 5761.71, 5777.11, 5777.89, 5740.54, 19.6, 20.54, 2.14 },
		{ 5769.12, 5780.14, 5755.16, 5817.13, 5747.59, 5814.51, 5761.71, 5777.11, 20.54, 21.48, 2 },
		{ 5755.16, 5817.13, 5743.27, 5854.83, 5735.57, 5852.64, 5747.59, 5814.51, 21.48, 22.43, 2 },
		{ 5743.27, 5854.83, 5733.49, 5893.14, 5725.68, 5891.37, 5735.57, 5852.64, 22.43, 23.37, 2.06 },
		{ 5733.49, 5893.14, 5725.85, 5931.93, 5717.96, 5930.6, 5725.68, 5891.37, 23.37, 24.31, 2.07 },
		{ 5725.85, 5931.93, 5720.38, 5971.08, 5712.43, 5970.2, 5717.96, 5930.6, 24.31, 25.26, 2 },
		{ 5720.38, 5971.08, 5719.03, 5987.29, 5711.06, 5986.62, 5712.43, 5970.2, 25.26, 25.64, 2 },
		{ 5719.03, 5987.29, 5718.49, 5993.73, 5710.52, 5993.07, 5711.06, 5986.62, 25.64, 25.76, 2 },
		{ 5718.49, 5993.73, 5717.95, 6000.18, 5709.98, 5999.52, 5710.52, 5993.07, 25.76, 25.8, 2 },
		{ 5717.95, 6000.18, 5717.09, 6010.48, 5709.1, 6010.04, 5709.98, 5999.52, 25.8, 25.8, 2 },
		{ 5717.09, 6010.48, 5717.02, 6013.17, 5709.02, 6012.94, 5709.1, 6010.04, 25.8, 25.8, 2.17 },
		{ 5717.02, 6013.17, 5716, 6050, 5707.99, 6050, 5709.02, 6012.94, 25.8, 25.8, 2, b = true },
		{ 5728.5, 6032, 5516.4, 6032, 5528.66, 6020, 5728.83, 6020, 4.8, 4.8, 2 },
		{ 5516.4, 6032, 5516.87, 6010.23, 5528.86, 6010.75, 5528.66, 6020, 4.8, 4.82, 2 },
		{ 5516.87, 6010.23, 5519.47, 5970.54, 5531.43, 5971.58, 5528.86, 6010.75, 4.82, 5.15, 2 },
		{ 5519.47, 5970.54, 5523.8, 5931, 5535.7, 5932.56, 5531.43, 5971.58, 5.15, 5.47, 2 },
		{ 5523.8, 5931, 5529.85, 5891.68, 5541.67, 5893.77, 5535.7, 5932.56, 5.47, 5.8, 2 },
		{ 5529.85, 5891.68, 5537.61, 5852.67, 5549.33, 5855.26, 5541.67, 5893.77, 5.8, 6.13, 2 },
		{ 5537.61, 5852.67, 5547.06, 5814.03, 5558.66, 5817.13, 5549.33, 5855.26, 6.13, 6.45, 2 },
		{ 5547.06, 5814.03, 5558.19, 5775.84, 5569.64, 5779.45, 5558.66, 5817.13, 6.45, 6.78, 2 },
		{ 5558.19, 5775.84, 5570.97, 5738.17, 5582.25, 5742.27, 5569.64, 5779.45, 6.78, 6.8, 2 },
		{ 5531.35, 5742.91, 5523.85, 5765.01, 5512.4, 5761.41, 5516.21, 5750.17, 6.8, 6.78, 2 },
		{ 5523.85, 5765.01, 5512.28, 5804.71, 5500.68, 5801.61, 5512.4, 5761.41, 6.78, 6.45, 2 },
		{ 5512.28, 5804.71, 5502.45, 5844.88, 5490.74, 5842.28, 5500.68, 5801.61, 6.45, 6.13, 2 },
		{ 5502.45, 5844.88, 5494.39, 5885.43, 5482.57, 5883.35, 5490.74, 5842.28, 6.13, 5.8, 2 },
		{ 5494.39, 5885.43, 5488.1, 5926.3, 5476.2, 5924.73, 5482.57, 5883.35, 5.8, 5.47, 2 },
		{ 5488.1, 5926.3, 5483.6, 5967.4, 5471.64, 5966.36, 5476.2, 5924.73, 5.47, 5.15, 2 },
		{ 5483.6, 5967.4, 5480.9, 6008.66, 5468.91, 6008.14, 5471.64, 5966.36, 5.15, 4.82, 2 },
		{ 5480.9, 6008.66, 5480.39, 6032, 5468.65, 6020, 5468.91, 6008.14, 4.82, 4.8, 2 },
		{ 5480.39, 6032, 5462, 6032, 5462, 6020, 5468.65, 6020, 4.8, 4.8, 2 },
		{ 5462, 6032, 5453.17, 6032, 5453.17, 6020, 5462, 6020, 4.8, 4.87, 2 },
		{ 5453.17, 6032, 5444.34, 6032, 5444.34, 6020, 5453.17, 6020, 4.87, 5.09, 2 },
		{ 5444.34, 6032, 5325, 6032, 5325, 6020, 5444.34, 6020, 5.09, 9.04, 5.04 },
		{ 5325, 6032, 5265.66, 6032, 5265.66, 6020, 5325, 6020, 9.04, 11.01, 2, b = true },
		{ 5265.66, 6032, 5259, 6032, 5259, 6020, 5265.66, 6020, 11.01, 11.19, 2, b = true },
		{ 5259, 6032, 5248, 6032, 5248, 6020, 5259, 6020, 11.19, 11.3, 2, b = true },
		{ 5248, 6032, 5237.58, 6032, 5237.58, 6020, 5248, 6020, 11.3, 11.2, 2, b = true },
		{ 5237.58, 6032, 5227.15, 6032, 5227.15, 6020, 5237.58, 6020, 11.2, 10.89, 2, b = true },
		{ 5227.15, 6032, 5216.73, 6032, 5216.73, 6020, 5227.15, 6020, 10.89, 10.38, 2, b = true },
		{ 5216.73, 6032, 5206.3, 6032, 5206.3, 6020, 5216.73, 6020, 10.38, 9.67, 2, b = true },
		{ 5206.3, 6032, 5171, 6032, 5171, 6020, 5206.3, 6020, 9.67, 6.91, 2, b = true },
		{ 5171, 6032, 5113.7, 6032, 5113.7, 6020, 5171, 6020, 6.91, 2.43, 4.11 },
		{ 5113.7, 6032, 5103.27, 6032, 5103.27, 6020, 5113.7, 6020, 2.43, 1.72, 2 },
		{ 5103.27, 6032, 5092.85, 6032, 5092.85, 6020, 5103.27, 6020, 1.72, 1.21, 2 },
		{ 5092.85, 6032, 5082.42, 6032, 5082.42, 6020, 5092.85, 6020, 1.21, 0.9, 2 },
		{ 5082.42, 6032, 5072, 6032, 5072, 6020, 5082.42, 6020, 0.9, 0.8, 2 },
		{ 5072, 6032, 5038, 6032, 5050, 6020, 5072, 6020, 0.8, 0.8, 2 },
		{ 5038, 6032, 5038, 5603, 5050, 5615, 5050, 6020, 0.8, 0.8, 2 },
		{ 5038, 5603, 5072, 5603, 5072, 5615, 5050, 5615, 0.8, 0.8, 2 },
		{ 5072, 5603, 5082.14, 5603, 5082.04, 5615, 5072, 5615, 0.8, 0.9, 2 },
		{ 5082.14, 5603, 5113.37, 5603.49, 5112.57, 5615.48, 5082.04, 5615, 0.9, 1.52, 2 },
		{ 5113.37, 5603.49, 5146.07, 5607.31, 5143.98, 5619.15, 5112.57, 5615.48, 1.52, 2.19, 2 },
		{ 5146.07, 5607.31, 5178.03, 5614.88, 5174.63, 5626.41, 5143.98, 5619.15, 2.19, 2.87, 2 },
		{ 5178.03, 5614.88, 5240.67, 5637.14, 5236.61, 5648.44, 5174.63, 5626.41, 2.87, 4.17, 3.11 },
		{ 5240.67, 5637.14, 5242.49, 5637.81, 5238.38, 5649.08, 5236.61, 5648.44, 4.17, 4.21, 2, b = true },
		{ 5242.49, 5637.81, 5261.91, 5644.87, 5257.8, 5656.15, 5238.38, 5649.08, 4.21, 4.41, 2, b = true },
		{ 5261.91, 5644.87, 5271.93, 5648.52, 5267.83, 5659.8, 5257.8, 5656.15, 4.41, 4.73, 2, b = true },
		{ 5271.93, 5648.52, 5281.95, 5652.17, 5277.85, 5663.44, 5267.83, 5659.8, 4.73, 5.26, 2, b = true },
		{ 5281.95, 5652.17, 5291.98, 5655.81, 5287.88, 5667.09, 5277.85, 5663.44, 5.26, 6.01, 2, b = true },
		{ 5291.98, 5655.81, 5317.66, 5665.16, 5313.56, 5676.44, 5287.88, 5667.09, 6.01, 8.19, 2, b = true },
		{ 5317.66, 5665.16, 5343.35, 5674.5, 5339.25, 5685.78, 5313.56, 5676.44, 8.19, 6.01, 2, b = true },
		{ 5343.35, 5674.5, 5353.37, 5678.15, 5349.27, 5689.43, 5339.25, 5685.78, 6.01, 5.26, 2, b = true },
		{ 5353.37, 5678.15, 5363.4, 5681.8, 5359.29, 5693.08, 5349.27, 5689.43, 5.26, 4.73, 2, b = true },
		{ 5363.4, 5681.8, 5373.42, 5685.45, 5369.32, 5696.72, 5359.29, 5693.08, 4.73, 4.41, 2, b = true },
		{ 5373.42, 5685.45, 5383.44, 5689.09, 5379.34, 5700.37, 5369.32, 5696.72, 4.41, 4.3, 2, b = true },
		{ 5383.44, 5689.09, 5385.32, 5689.78, 5381.22, 5701.05, 5379.34, 5700.37, 4.3, 4.32, 2, b = true },
		{ 5385.32, 5689.78, 5393.19, 5692.64, 5389.08, 5703.91, 5381.22, 5701.05, 4.32, 4.4, 3.61 },
		{ 5393.19, 5692.64, 5504.33, 5733.08, 5500.22, 5744.35, 5389.08, 5703.91, 4.4, 6.7, 2 },
		{ 5504.33, 5733.08, 5514.07, 5736.62, 5509.96, 5747.9, 5500.22, 5744.35, 6.7, 6.8, 2 },
		{ 5514.07, 5736.62, 5531.35, 5742.91, 5516.21, 5750.17, 5509.96, 5747.9, 6.8, 6.8, 2 },
		{ 5480.39, 6068, 5480.93, 6091.99, 5468.93, 6092.52, 5468.66, 6080, 4.8, 4.83, 2 },
		{ 5480.93, 6091.99, 5483.72, 6133.9, 5471.76, 6134.97, 5468.93, 6092.52, 4.83, 5.3, 2 },
		{ 5483.72, 6133.9, 5488.36, 6175.65, 5476.46, 6177.24, 5471.76, 6134.97, 5.3, 5.77, 2 },
		{ 5488.36, 6175.65, 5492.07, 6199.36, 5478.4, 6189.62, 5476.46, 6177.24, 5.77, 5.8, 2 },
		{ 5492.07, 6199.36, 5473.96, 6202.6, 5471.84, 6190.79, 5478.4, 6189.62, 5.8, 5.8, 2.3 },
		{ 5473.96, 6202.6, 5464.72, 6204.26, 5462.6, 6192.45, 5471.84, 6190.79, 5.8, 5.72, 2.22 },
		{ 5464.72, 6204.26, 5455.48, 6205.91, 5453.36, 6194.1, 5462.6, 6192.45, 5.72, 5.47, 2 },
		{ 5455.48, 6205.91, 5390.62, 6217.53, 5388.5, 6205.72, 5453.36, 6194.1, 5.47, 3.15, 2 },
		{ 5390.62, 6217.53, 5381.1, 6219.24, 5378.99, 6207.42, 5388.5, 6205.72, 3.15, 2.89, 2 },
		{ 5381.1, 6219.24, 5371.59, 6220.94, 5369.47, 6209.13, 5378.99, 6207.42, 2.89, 2.8, 2 },
		{ 5371.59, 6220.94, 5363.34, 6222.42, 5361.23, 6210.61, 5369.47, 6209.13, 2.8, 2.87, 2 },
		{ 5363.34, 6222.42, 5355.09, 6223.89, 5352.98, 6212.08, 5361.23, 6210.61, 2.87, 3.06, 2 },
		{ 5355.09, 6223.89, 5346.84, 6225.37, 5344.73, 6213.56, 5352.98, 6212.08, 3.06, 3.39, 2 },
		{ 5346.84, 6225.37, 5339.11, 6226.76, 5336.99, 6214.95, 5344.73, 6213.56, 3.39, 3.76, 2.98 },
		{ 5339.11, 6226.76, 5288.06, 6235.9, 5285.94, 6224.09, 5336.99, 6214.95, 3.76, 6.21, 2, b = true },
		{ 5288.06, 6235.9, 5279.95, 6237.35, 5277.83, 6225.54, 5285.94, 6224.09, 6.21, 6.53, 2, b = true },
		{ 5279.95, 6237.35, 5271.84, 6238.81, 5269.73, 6226.99, 5277.83, 6225.54, 6.53, 6.73, 2, b = true },
		{ 5271.84, 6238.81, 5263.31, 6240.33, 5261.2, 6228.52, 5269.73, 6226.99, 6.73, 6.8, 2, b = true },
		{ 5263.31, 6240.33, 5255.06, 6241.81, 5252.95, 6230, 5261.2, 6228.52, 6.8, 6.73, 2, b = true },
		{ 5255.06, 6241.81, 5246.82, 6243.29, 5244.7, 6231.48, 5252.95, 6230, 6.73, 6.54, 2, b = true },
		{ 5246.82, 6243.29, 5238.57, 6244.77, 5236.45, 6232.95, 5244.7, 6231.48, 6.54, 6.21, 2, b = true },
		{ 5238.57, 6244.77, 5187.52, 6253.91, 5185.4, 6242.1, 5236.45, 6232.95, 6.21, 3.76, 2, b = true },
		{ 5187.52, 6253.91, 5179.78, 6255.3, 5177.67, 6243.48, 5185.4, 6242.1, 3.76, 3.39, 2.97 },
		{ 5179.78, 6255.3, 5170.88, 6256.89, 5168.76, 6245.08, 5177.67, 6243.48, 3.39, 3.04, 2.08 },
		{ 5170.88, 6256.89, 5161.97, 6258.49, 5159.85, 6246.67, 5168.76, 6245.08, 3.04, 2.85, 2 },
		{ 5161.97, 6258.49, 5153.33, 6260.04, 5151.39, 6248.19, 5159.85, 6246.67, 2.85, 2.8, 2 },
		{ 5153.33, 6260.04, 5147.38, 6260.92, 5145.83, 6249.02, 5151.39, 6248.19, 2.8, 2.73, 2 },
		{ 5147.38, 6260.92, 5119.92, 6263.99, 5119.16, 6252, 5145.83, 6249.02, 2.73, 2.27, 2 },
		{ 5119.92, 6263.99, 5085.62, 6264.5, 5085.53, 6252.5, 5119.16, 6252, 2.27, 1.7, 2 },
		{ 5085.62, 6264.5, 5034.61, 6264.5, 5034.61, 6252.5, 5085.53, 6252.5, 1.7, 0.87, 2 },
		{ 5034.61, 6264.5, 5026, 6264.5, 5026, 6252.5, 5034.61, 6252.5, 0.87, 0.8, 2 },
		{ 5026, 6264.5, 5008.96, 6264.5, 5021.6, 6252.5, 5026, 6252.5, 0.8, 0.8, 2 },
		{ 5008.96, 6264.5, 5009.94, 6245.48, 5021.9, 6246.64, 5021.6, 6252.5, 0.8, 0.8, 2 },
		{ 5009.94, 6245.48, 5015.26, 6207.97, 5027.1, 6209.96, 5021.9, 6246.64, 0.8, 0.8, 2 },
		{ 5015.26, 6207.97, 5030.26, 6130.47, 5042.1, 6132.46, 5027.1, 6209.96, 0.8, 0.8, 2 },
		{ 5030.26, 6130.47, 5035.92, 6090.48, 5047.88, 6091.64, 5042.1, 6132.46, 0.8, 0.8, 2 },
		{ 5035.92, 6090.48, 5037.09, 6068, 5048.48, 6080, 5047.88, 6091.64, 0.8, 0.8, 2 },
		{ 5037.09, 6068, 5072, 6068, 5072, 6080, 5048.48, 6080, 0.8, 0.8, 2 },
		{ 5072, 6068, 5082.42, 6068, 5082.42, 6080, 5072, 6080, 0.8, 0.9, 2 },
		{ 5082.42, 6068, 5092.85, 6068, 5092.85, 6080, 5082.42, 6080, 0.9, 1.21, 2 },
		{ 5092.85, 6068, 5103.27, 6068, 5103.27, 6080, 5092.85, 6080, 1.21, 1.72, 2 },
		{ 5103.27, 6068, 5113.7, 6068, 5113.7, 6080, 5103.27, 6080, 1.72, 2.43, 2 },
		{ 5113.7, 6068, 5171, 6068, 5171, 6080, 5113.7, 6080, 2.43, 6.91, 4.11 },
		{ 5171, 6068, 5206.3, 6068, 5206.3, 6080, 5171, 6080, 6.91, 9.67, 2, b = true },
		{ 5206.3, 6068, 5216.73, 6068, 5216.73, 6080, 5206.3, 6080, 9.67, 10.38, 2, b = true },
		{ 5216.73, 6068, 5227.15, 6068, 5227.15, 6080, 5216.73, 6080, 10.38, 10.89, 2, b = true },
		{ 5227.15, 6068, 5237.58, 6068, 5237.58, 6080, 5227.15, 6080, 10.89, 11.2, 2, b = true },
		{ 5237.58, 6068, 5248, 6068, 5248, 6080, 5237.58, 6080, 11.2, 11.3, 2, b = true },
		{ 5248, 6068, 5259, 6068, 5259, 6080, 5248, 6080, 11.3, 11.19, 2, b = true },
		{ 5259, 6068, 5265.66, 6068, 5265.66, 6080, 5259, 6080, 11.19, 11.01, 2, b = true },
		{ 5265.66, 6068, 5325, 6068, 5325, 6080, 5265.66, 6080, 11.01, 9.04, 2, b = true },
		{ 5325, 6068, 5444.34, 6068, 5444.34, 6080, 5325, 6080, 9.04, 5.09, 5.04 },
		{ 5444.34, 6068, 5453.17, 6068, 5453.17, 6080, 5444.34, 6080, 5.09, 4.87, 2 },
		{ 5453.17, 6068, 5462, 6068, 5462, 6080, 5453.17, 6080, 4.87, 4.8, 2 },
		{ 5462, 6068, 5480.39, 6068, 5468.66, 6080, 5462, 6080, 4.8, 4.8, 2 },
		{ 5530.29, 6210.79, 5524.05, 6170.88, 5535.95, 6169.29, 5542.1, 6208.66, 5.8, 5.77, 2 },
		{ 5524.05, 6170.88, 5519.58, 6130.72, 5531.54, 6129.65, 5535.95, 6169.29, 5.77, 5.3, 2 },
		{ 5519.58, 6130.72, 5516.9, 6090.4, 5528.89, 6089.87, 5531.54, 6129.65, 5.3, 4.83, 2 },
		{ 5516.9, 6090.4, 5516.4, 6068, 5528.67, 6080, 5528.89, 6089.87, 4.83, 4.8, 2 },
		{ 5516.4, 6068, 5728.51, 6068, 5728.84, 6080, 5528.67, 6080, 4.8, 4.8, 2 },
		{ 5716, 6050, 5717.03, 6086.84, 5709.03, 6087.06, 5707.99, 6050, 25.8, 25.8, 2, b = true },
		{ 5717.03, 6086.84, 5717.12, 6090.02, 5709.13, 6090.47, 5709.03, 6087.06, 25.8, 25.8, 2.29 },
		{ 5717.12, 6090.02, 5717.95, 6099.83, 5709.98, 6100.5, 5709.13, 6090.47, 25.8, 25.8, 2.17 },
		{ 5717.95, 6099.83, 5718.66, 6108.25, 5710.69, 6108.92, 5709.98, 6100.5, 25.8, 25.73, 2.61 },
		{ 5718.66, 6108.25, 5719.37, 6116.67, 5711.4, 6117.34, 5710.69, 6108.92, 25.73, 25.53, 2.39 },
		{ 5719.37, 6116.67, 5720.49, 6129.92, 5712.54, 6130.81, 5711.4, 6117.34, 25.53, 25.12, 2.03 },
		{ 5720.49, 6129.92, 5726.1, 6169.56, 5718.22, 6170.9, 5712.54, 6130.81, 25.12, 23.87, 2 },
		{ 5726.1, 6169.56, 5733.93, 6208.82, 5726.13, 6210.61, 5718.22, 6170.9, 23.87, 22.63, 2 },
		{ 5733.93, 6208.82, 5743.96, 6247.58, 5736.27, 6249.8, 5726.13, 6210.61, 22.63, 21.38, 2.05 },
		{ 5743.96, 6247.58, 5756.15, 6285.72, 5748.59, 6288.37, 5736.27, 6249.8, 21.38, 20.13, 2.24 },
		{ 5756.15, 6285.72, 5770.46, 6323.11, 5763.07, 6326.18, 5748.59, 6288.37, 20.13, 18.89, 2 },
		{ 5770.46, 6323.11, 5781.17, 6346.98, 5773.87, 6350.25, 5763.07, 6326.18, 18.89, 18.07, 2 },
		{ 5781.17, 6346.98, 5783.94, 6353.15, 5776.64, 6356.43, 5773.87, 6350.25, 18.07, 17.9, 2 },
		{ 5783.94, 6353.15, 5786.85, 6359.64, 5779.64, 6363.12, 5776.64, 6356.43, 17.9, 17.81, 2 },
		{ 5786.85, 6359.64, 5796.98, 6379.2, 5784.46, 6372.42, 5779.64, 6363.12, 17.81, 17.8, 2 },
		{ 5796.98, 6379.2, 5784.3, 6386.23, 5778.48, 6375.73, 5784.46, 6372.42, 17.8, 17.8, 2 },
		{ 5784.3, 6386.23, 5776.32, 6390.65, 5770.5, 6380.16, 5778.48, 6375.73, 17.8, 17.72, 2 },
		{ 5776.32, 6390.65, 5768.34, 6395.08, 5762.52, 6384.58, 5770.5, 6380.16, 17.72, 17.49, 2 },
		{ 5768.34, 6395.08, 5760.35, 6399.5, 5754.54, 6389.01, 5762.52, 6384.58, 17.49, 17.1, 2 },
		{ 5760.35, 6399.5, 5752.37, 6403.93, 5746.56, 6393.43, 5754.54, 6389.01, 17.1, 16.55, 2 },
		{ 5752.37, 6403.93, 5669.29, 6449.98, 5663.47, 6439.48, 5746.56, 6393.43, 16.55, 10.05, 2.79 },
		{ 5669.29, 6449.98, 5661.31, 6454.4, 5655.49, 6443.91, 5663.47, 6439.48, 10.05, 9.5, 2 },
		{ 5661.31, 6454.4, 5653.33, 6458.83, 5647.51, 6448.33, 5655.49, 6443.91, 9.5, 9.11, 2 },
		{ 5653.33, 6458.83, 5645.34, 6463.25, 5639.53, 6452.76, 5647.51, 6448.33, 9.11, 8.88, 2 },
		{ 5645.34, 6463.25, 5637.36, 6467.68, 5631.55, 6457.18, 5639.53, 6452.76, 8.88, 8.8, 2 },
		{ 5637.36, 6467.68, 5621.99, 6476.2, 5626.92, 6459.74, 5631.55, 6457.18, 8.8, 8.8, 2 },
		{ 5621.99, 6476.2, 5613.84, 6460.63, 5624.47, 6455.06, 5626.92, 6459.74, 8.8, 8.8, 2 },
		{ 5613.84, 6460.63, 5610.46, 6454.19, 5621.22, 6448.87, 5624.47, 6455.06, 8.8, 8.74, 2 },
		{ 5610.46, 6454.19, 5592.38, 6415.35, 5603.38, 6410.54, 5621.22, 6448.87, 8.74, 8.17, 2 },
		{ 5592.38, 6415.35, 5576.14, 6375.7, 5587.36, 6371.41, 5603.38, 6410.54, 8.17, 7.59, 2 },
		{ 5576.14, 6375.7, 5561.79, 6335.33, 5573.19, 6331.57, 5587.36, 6371.41, 7.59, 7.01, 2 },
		{ 5561.79, 6335.33, 5549.34, 6294.33, 5560.91, 6291.11, 5573.19, 6331.57, 7.01, 6.43, 2 },
		{ 5549.34, 6294.33, 5538.84, 6252.79, 5550.54, 6250.12, 5560.91, 6291.11, 6.43, 5.86, 2 },
		{ 5538.84, 6252.79, 5537.39, 6245.66, 5549.15, 6243.27, 5550.54, 6250.12, 5.86, 5.8, 2 },
		{ 5537.39, 6245.66, 5530.29, 6210.79, 5542.1, 6208.66, 5549.15, 6243.27, 5.8, 5.8, 2 },
		{ 5498.44, 6234.79, 5502.11, 6252.84, 5490.35, 6255.23, 5489.01, 6248.67, 5.8, 5.8, 2 },
		{ 5502.11, 6252.84, 5503.73, 6260.79, 5492.02, 6263.46, 5490.35, 6255.23, 5.8, 5.86, 2 },
		{ 5503.73, 6260.79, 5514.65, 6303.97, 5503.08, 6307.19, 5492.02, 6263.46, 5.86, 6.43, 2 },
		{ 5514.65, 6303.97, 5527.58, 6346.59, 5516.18, 6350.35, 5503.08, 6307.19, 6.43, 7.01, 2 },
		{ 5527.58, 6346.59, 5542.51, 6388.56, 5531.3, 6392.84, 5516.18, 6350.35, 7.01, 7.59, 2 },
		{ 5542.51, 6388.56, 5559.39, 6429.77, 5548.39, 6434.58, 5531.3, 6392.84, 7.59, 8.17, 2 },
		{ 5559.39, 6429.77, 5578.18, 6470.15, 5567.42, 6475.47, 5548.39, 6434.58, 8.17, 8.74, 2 },
		{ 5578.18, 6470.15, 5581.95, 6477.34, 5571.32, 6482.91, 5567.42, 6475.47, 8.74, 8.8, 2 },
		{ 5581.95, 6477.34, 5598.84, 6509.57, 5588.33, 6515.36, 5571.32, 6482.91, 8.8, 8.8, 2 },
		{ 5598.84, 6509.57, 5617.11, 6541.09, 5606.85, 6547.31, 5588.33, 6515.36, 8.8, 8.8, 2 },
		{ 5617.11, 6541.09, 5636.56, 6571.86, 5626.54, 6578.46, 5606.85, 6547.31, 8.8, 8.8, 2 },
		{ 5636.56, 6571.86, 5657.18, 6601.85, 5647.42, 6608.84, 5626.54, 6578.46, 8.8, 8.8, 2 },
		{ 5657.18, 6601.85, 5678.93, 6631.04, 5669.45, 6638.39, 5647.42, 6608.84, 8.8, 8.8, 2 },
		{ 5678.93, 6631.04, 5690.48, 6645.35, 5673.75, 6643.73, 5669.45, 6638.39, 8.8, 8.8, 2 },
		{ 5690.48, 6645.35, 5676.43, 6657.14, 5668.72, 6647.95, 5673.75, 6643.73, 8.8, 8.8, 2 },
		{ 5676.43, 6657.14, 5671.35, 6661.41, 5663.63, 6652.22, 5668.72, 6647.95, 8.8, 8.76, 2.09 },
		{ 5671.35, 6661.41, 5666.26, 6665.68, 5658.55, 6656.49, 5663.63, 6652.22, 8.76, 8.63, 2 },
		{ 5666.26, 6665.68, 5536.79, 6774.31, 5528.75, 6765.4, 5658.55, 6656.49, 8.63, 4.44, 2 },
		{ 5536.79, 6774.31, 5522.87, 6787.83, 5513.89, 6779.83, 5528.75, 6765.4, 4.44, 4.01, 2 },
		{ 5522.87, 6787.83, 5510.66, 6803.75, 5500.61, 6797.14, 5513.89, 6779.83, 4.01, 3.58, 2 },
		{ 5510.66, 6803.75, 5500.89, 6821.27, 5489.98, 6816.18, 5500.61, 6797.14, 3.58, 3.14, 2 },
		{ 5500.89, 6821.27, 5493.75, 6840.01, 5482.23, 6836.56, 5489.98, 6816.18, 3.14, 2.71, 2 },
		{ 5493.75, 6840.01, 5489.41, 6859.6, 5477.51, 6857.86, 5482.23, 6836.56, 2.71, 2.27, 2 },
		{ 5489.41, 6859.6, 5488, 6878.95, 5476, 6878.52, 5477.51, 6857.86, 2.27, 1.84, 2 },
		{ 5488, 6878.95, 5488, 6914.72, 5476, 6914.72, 5476, 6878.52, 1.84, 0.97, 2 },
		{ 5488, 6914.72, 5488, 6921.36, 5476, 6921.36, 5476, 6914.72, 0.97, 0.84, 2 },
		{ 5488, 6921.36, 5488, 6928, 5476, 6928, 5476, 6921.36, 0.84, 0.8, 2 },
		{ 5488, 6928, 5488, 6962, 5476, 6950, 5476, 6928, 0.8, 0.8, 2 },
		{ 5488, 6962, 5300.47, 6962, 5300.79, 6950, 5476, 6950, 0.8, 0.8, 2 },
		{ 5300.47, 6962, 5272.62, 6960.54, 5273.87, 6948.59, 5300.79, 6950, 0.8, 0.8, 2 },
		{ 5272.62, 6960.54, 5245.53, 6956.25, 5248.03, 6944.5, 5273.87, 6948.59, 0.8, 0.8, 2 },
		{ 5245.53, 6956.25, 5219.05, 6949.15, 5222.76, 6937.72, 5248.03, 6944.5, 0.8, 0.8, 2 },
		{ 5219.05, 6949.15, 5193.45, 6939.33, 5198.33, 6928.35, 5222.76, 6937.72, 0.8, 0.8, 2 },
		{ 5193.45, 6939.33, 5169.01, 6926.88, 5175.02, 6916.47, 5198.33, 6928.35, 0.8, 0.8, 2 },
		{ 5169.01, 6926.88, 5146.01, 6911.94, 5153.08, 6902.22, 5175.02, 6916.47, 0.8, 0.8, 2 },
		{ 5146.01, 6911.94, 5124.7, 6894.69, 5132.74, 6885.76, 5153.08, 6902.22, 0.8, 0.8, 2 },
		{ 5124.7, 6894.69, 5105.31, 6875.3, 5114.24, 6867.26, 5132.74, 6885.76, 0.8, 0.8, 2 },
		{ 5105.31, 6875.3, 5088.06, 6853.99, 5097.78, 6846.92, 5114.24, 6867.26, 0.8, 0.8, 2 },
		{ 5088.06, 6853.99, 5073.12, 6830.99, 5083.53, 6824.98, 5097.78, 6846.92, 0.8, 0.8, 2 },
		{ 5073.12, 6830.99, 5060.67, 6806.55, 5071.65, 6801.67, 5083.53, 6824.98, 0.8, 0.8, 2 },
		{ 5060.67, 6806.55, 5050.85, 6780.95, 5062.28, 6777.24, 5071.65, 6801.67, 0.8, 0.8, 2 },
		{ 5050.85, 6780.95, 5043.75, 6754.47, 5055.5, 6751.97, 5062.28, 6777.24, 0.8, 0.8, 2 },
		{ 5043.75, 6754.47, 5039.46, 6727.38, 5051.41, 6726.13, 5055.5, 6751.97, 0.8, 0.8, 2 },
		{ 5039.46, 6727.38, 5038, 6699.53, 5050, 6699.21, 5051.41, 6726.13, 0.8, 0.8, 2 },
		{ 5038, 6699.53, 5038, 6514.53, 5050, 6514.22, 5050, 6699.21, 0.8, 0.8, 2 },
		{ 5038, 6514.53, 5035.92, 6474.52, 5047.88, 6473.36, 5050, 6514.22, 0.8, 0.8, 2 },
		{ 5035.92, 6474.52, 5030.26, 6434.53, 5042.1, 6432.54, 5047.88, 6473.36, 0.8, 0.8, 2 },
		{ 5030.26, 6434.53, 5015.26, 6357.03, 5027.1, 6355.04, 5042.1, 6432.54, 0.8, 0.8, 2 },
		{ 5015.26, 6357.03, 5009.94, 6319.52, 5021.9, 6318.36, 5027.1, 6355.04, 0.8, 0.8, 2 },
		{ 5009.94, 6319.52, 5008.96, 6300.5, 5021.6, 6312.5, 5021.9, 6318.36, 0.8, 0.8, 2 },
		{ 5008.96, 6300.5, 5026, 6300.5, 5026, 6312.5, 5021.6, 6312.5, 0.8, 0.8, 2 },
		{ 5026, 6300.5, 5034.61, 6300.5, 5034.61, 6312.5, 5026, 6312.5, 0.8, 0.87, 2 },
		{ 5034.61, 6300.5, 5085.89, 6300.5, 5085.98, 6312.5, 5034.61, 6312.5, 0.87, 1.7, 2 },
		{ 5085.89, 6300.5, 5122.19, 6299.96, 5122.95, 6311.95, 5085.98, 6312.5, 1.7, 2.27, 2 },
		{ 5122.19, 6299.96, 5152.03, 6296.62, 5153.58, 6308.53, 5122.95, 6311.95, 2.27, 2.73, 2 },
		{ 5152.03, 6296.62, 5159.15, 6295.56, 5161.09, 6307.41, 5153.58, 6308.53, 2.73, 2.8, 2 },
		{ 5159.15, 6295.56, 5168.32, 6293.92, 5170.43, 6305.73, 5161.09, 6307.41, 2.8, 2.85, 2 },
		{ 5168.32, 6293.92, 5177.22, 6292.33, 5179.34, 6304.14, 5170.43, 6305.73, 2.85, 3.04, 2 },
		{ 5177.22, 6292.33, 5186.13, 6290.73, 5188.24, 6302.54, 5179.34, 6304.14, 3.04, 3.39, 2 },
		{ 5186.13, 6290.73, 5193.87, 6289.35, 5195.98, 6301.16, 5188.24, 6302.54, 3.39, 3.76, 3.07 },
		{ 5193.87, 6289.35, 5244.91, 6280.2, 5247.03, 6292.01, 5195.98, 6301.16, 3.76, 6.21, 2, b = true },
		{ 5244.91, 6280.2, 5253.16, 6278.73, 5255.28, 6290.54, 5247.03, 6292.01, 6.21, 6.54, 2, b = true },
		{ 5253.16, 6278.73, 5261.41, 6277.25, 5263.53, 6289.06, 5255.28, 6290.54, 6.54, 6.73, 2, b = true },
		{ 5261.41, 6277.25, 5269.66, 6275.77, 5271.78, 6287.58, 5263.53, 6289.06, 6.73, 6.8, 2, b = true },
		{ 5269.66, 6275.77, 5278.19, 6274.24, 5280.31, 6286.05, 5271.78, 6287.58, 6.8, 6.73, 2, b = true },
		{ 5278.19, 6274.24, 5286.3, 6272.79, 5288.41, 6284.6, 5280.31, 6286.05, 6.73, 6.53, 2, b = true },
		{ 5286.3, 6272.79, 5294.41, 6271.34, 5296.52, 6283.15, 5288.41, 6284.6, 6.53, 6.21, 2, b = true },
		{ 5294.41, 6271.34, 5345.45, 6262.19, 5347.57, 6274.01, 5296.52, 6283.15, 6.21, 3.76, 2, b = true },
		{ 5345.45, 6262.19, 5353.19, 6260.81, 5355.31, 6272.62, 5347.57, 6274.01, 3.76, 3.39, 3.26 },
		{ 5353.19, 6260.81, 5361.44, 6259.33, 5363.56, 6271.14, 5355.31, 6272.62, 3.39, 3.06, 2 },
		{ 5361.44, 6259.33, 5369.69, 6257.85, 5371.8, 6269.67, 5363.56, 6271.14, 3.06, 2.87, 2 },
		{ 5369.69, 6257.85, 5377.94, 6256.38, 5380.05, 6268.19, 5371.8, 6269.67, 2.87, 2.8, 2 },
		{ 5377.94, 6256.38, 5387.45, 6254.67, 5389.57, 6266.48, 5380.05, 6268.19, 2.8, 2.89, 2 },
		{ 5387.45, 6254.67, 5396.97, 6252.97, 5399.08, 6264.78, 5389.57, 6266.48, 2.89, 3.15, 2 },
		{ 5396.97, 6252.97, 5461.83, 6241.35, 5463.94, 6253.16, 5399.08, 6264.78, 3.15, 5.47, 2.56 },
		{ 5461.83, 6241.35, 5471.07, 6239.69, 5473.18, 6251.51, 5463.94, 6253.16, 5.47, 5.72, 2.56 },
		{ 5471.07, 6239.69, 5480.31, 6238.04, 5482.42, 6249.85, 5473.18, 6251.51, 5.72, 5.8, 3.04 },
		{ 5480.31, 6238.04, 5498.44, 6234.79, 5489.01, 6248.67, 5482.42, 6249.85, 5.8, 5.8, 3.04 },
		{ 5729.36, 6636.21, 5707.38, 6608.97, 5716.86, 6601.61, 5738.55, 6628.48, 8.8, 8.8, 2 },
		{ 5707.38, 6608.97, 5686.45, 6580.89, 5696.21, 6573.91, 5716.86, 6601.61, 8.8, 8.8, 2 },
		{ 5686.45, 6580.89, 5666.62, 6552.04, 5676.64, 6545.43, 5696.21, 6573.91, 8.8, 8.8, 2 },
		{ 5666.62, 6552.04, 5647.91, 6522.44, 5658.18, 6516.22, 5676.64, 6545.43, 8.8, 8.8, 2 },
		{ 5647.91, 6522.44, 5639.38, 6507.72, 5655.9, 6512.29, 5658.18, 6516.22, 8.8, 8.8, 2 },
		{ 5639.38, 6507.72, 5654.82, 6499.16, 5660.63, 6509.66, 5655.9, 6512.29, 8.8, 8.8, 2 },
		{ 5654.82, 6499.16, 5662.8, 6494.74, 5668.62, 6505.23, 5660.63, 6509.66, 8.8, 8.88, 2 },
		{ 5662.8, 6494.74, 5670.78, 6490.31, 5676.6, 6500.81, 5668.62, 6505.23, 8.88, 9.11, 2 },
		{ 5670.78, 6490.31, 5678.76, 6485.89, 5684.58, 6496.39, 5676.6, 6500.81, 9.11, 9.5, 2 },
		{ 5678.76, 6485.89, 5686.74, 6481.47, 5692.56, 6491.96, 5684.58, 6496.39, 9.5, 10.05, 2 },
		{ 5686.74, 6481.47, 5769.83, 6435.41, 5775.64, 6445.91, 5692.56, 6491.96, 10.05, 16.55, 2.43 },
		{ 5769.83, 6435.41, 5777.81, 6430.99, 5783.63, 6441.48, 5775.64, 6445.91, 16.55, 17.1, 2 },
		{ 5777.81, 6430.99, 5785.79, 6426.56, 5791.61, 6437.06, 5783.63, 6441.48, 17.1, 17.49, 2 },
		{ 5785.79, 6426.56, 5793.77, 6422.14, 5799.59, 6432.63, 5791.61, 6437.06, 17.49, 17.72, 2 },
		{ 5793.77, 6422.14, 5801.75, 6417.71, 5807.57, 6428.21, 5799.59, 6432.63, 17.72, 17.8, 2 },
		{ 5801.75, 6417.71, 5814.39, 6410.71, 5813.47, 6424.94, 5807.57, 6428.21, 17.8, 17.8, 2 },
		{ 5814.39, 6410.71, 5823.36, 6425.99, 5816.57, 6430.21, 5813.47, 6424.94, 17.8, 17.8, 2 },
		{ 5823.36, 6425.99, 5828.38, 6433.62, 5821.7, 6438.02, 5816.57, 6430.21, 17.8, 17.74, 2 },
		{ 5828.38, 6433.62, 5842.98, 6455.84, 5836.41, 6460.4, 5821.7, 6438.02, 17.74, 17.35, 2 },
		{ 5842.98, 6455.84, 5864.08, 6484.67, 5857.74, 6489.56, 5836.41, 6460.4, 17.35, 16.82, 2 },
		{ 5864.08, 6484.67, 5886.59, 6512.41, 5880.5, 6517.61, 5857.74, 6489.56, 16.82, 16.3, 2 },
		{ 5886.59, 6512.41, 5910.46, 6538.98, 5904.65, 6544.48, 5880.5, 6517.61, 16.3, 15.78, 2 },
		{ 5910.46, 6538.98, 5935.64, 6564.33, 5930.11, 6570.11, 5904.65, 6544.48, 15.78, 15.25, 2 },
		{ 5935.64, 6564.33, 5955.3, 6582.22, 5949.91, 6588.14, 5930.11, 6570.11, 15.25, 14.86, 2 },
		{ 5955.3, 6582.22, 5962.06, 6588.37, 5956.82, 6594.42, 5949.91, 6588.14, 14.86, 14.8, 2 },
		{ 5962.06, 6588.37, 5975.74, 6599.63, 5961.54, 6598.31, 5956.82, 6594.42, 14.8, 14.8, 2 },
		{ 5975.74, 6599.63, 5966.85, 6611.01, 5957.39, 6603.63, 5961.54, 6598.31, 14.8, 14.8, 2 },
		{ 5966.85, 6611.01, 5960.45, 6619.21, 5950.99, 6611.82, 5957.39, 6603.63, 14.8, 14.7, 2 },
		{ 5960.45, 6619.21, 5954.05, 6627.4, 5944.59, 6620.01, 5950.99, 6611.82, 14.7, 14.39, 2 },
		{ 5954.05, 6627.4, 5947.65, 6635.59, 5938.19, 6628.2, 5944.59, 6620.01, 14.39, 13.89, 2 },
		{ 5947.65, 6635.59, 5882.61, 6718.82, 5873.16, 6711.44, 5938.19, 6628.2, 13.89, 7.71, 2 },
		{ 5882.61, 6718.82, 5876.21, 6727.02, 5866.76, 6719.63, 5873.16, 6711.44, 7.71, 7.21, 2 },
		{ 5876.21, 6727.02, 5869.81, 6735.21, 5860.36, 6727.82, 5866.76, 6719.63, 7.21, 6.9, 2 },
		{ 5869.81, 6735.21, 5863.41, 6743.4, 5853.96, 6736.01, 5860.36, 6727.82, 6.9, 6.8, 2 },
		{ 5863.41, 6743.4, 5852.57, 6757.28, 5850.66, 6740.24, 5853.96, 6736.01, 6.8, 6.8, 2 },
		{ 5852.57, 6757.28, 5836.92, 6744.52, 5844.7, 6735.38, 5850.66, 6740.24, 6.8, 6.81, 2 },
		{ 5836.92, 6744.52, 5832.37, 6740.48, 5840.34, 6731.51, 5844.7, 6735.38, 6.81, 6.88, 2 },
		{ 5832.37, 6740.48, 5808.35, 6719.16, 5816.51, 6710.35, 5840.34, 6731.51, 6.88, 7.46, 2 },
		{ 5808.35, 6719.16, 5780.87, 6692.62, 5789.39, 6684.17, 5816.51, 6710.35, 7.46, 8.14, 2 },
		{ 5780.87, 6692.62, 5758.72, 6669.36, 5767.41, 6661.09, 5789.39, 6684.17, 8.14, 8.72, 2 },
		{ 5758.72, 6669.36, 5754.53, 6664.96, 5763.4, 6656.87, 5767.41, 6661.09, 8.72, 8.79, 2 },
		{ 5754.53, 6664.96, 5729.36, 6636.21, 5738.55, 6628.48, 5763.4, 6656.87, 8.79, 8.8, 2 },
		{ 5713.65, 6672.91, 5727.94, 6689.24, 5719.08, 6697.33, 5712.36, 6689.66, 8.8, 8.79, 2 },
		{ 5727.94, 6689.24, 5732.65, 6694.19, 5723.96, 6702.47, 5719.08, 6697.33, 8.79, 8.72, 2 },
		{ 5732.65, 6694.19, 5755.32, 6718, 5746.81, 6726.45, 5723.96, 6702.47, 8.72, 8.14, 2 },
		{ 5755.32, 6718, 5783.89, 6745.58, 5775.73, 6754.39, 5746.81, 6726.45, 8.14, 7.46, 2 },
		{ 5783.89, 6745.58, 5808.47, 6767.4, 5800.5, 6776.38, 5775.73, 6754.39, 7.46, 6.88, 2 },
		{ 5808.47, 6767.4, 5813.58, 6771.94, 5805.8, 6781.08, 5800.5, 6776.38, 6.88, 6.81, 2 },
		{ 5813.58, 6771.94, 5844.36, 6797.04, 5836.97, 6806.51, 5805.8, 6781.08, 6.81, 6.8, 2 },
		{ 5844.36, 6797.04, 5877.94, 6822.11, 5870.98, 6831.88, 5836.97, 6806.51, 6.8, 6.78, 2 },
		{ 5877.94, 6822.11, 5912.61, 6845.66, 5906.08, 6855.74, 5870.98, 6831.88, 6.78, 6.35, 2 },
		{ 5912.61, 6845.66, 5948.28, 6867.67, 5942.2, 6878.02, 5906.08, 6855.74, 6.35, 5.91, 2 },
		{ 5948.28, 6867.67, 5984.89, 6888.07, 5979.28, 6898.68, 5942.2, 6878.02, 5.91, 5.48, 2 },
		{ 5984.89, 6888.07, 6022.36, 6906.84, 6017.23, 6917.69, 5979.28, 6898.68, 5.48, 5.05, 2 },
		{ 6022.36, 6906.84, 6060.63, 6923.93, 6055.98, 6935, 6017.23, 6917.69, 5.05, 4.62, 2 },
		{ 6060.63, 6923.93, 6099.62, 6939.31, 6095.46, 6950.57, 6055.98, 6935, 4.62, 4.19, 2 },
		{ 6099.62, 6939.31, 6139.25, 6952.96, 6135.59, 6964.39, 6095.46, 6950.57, 4.19, 3.76, 2 },
		{ 6139.25, 6952.96, 6179.44, 6964.84, 6176.3, 6976.42, 6135.59, 6964.39, 3.76, 3.33, 2 },
		{ 6179.44, 6964.84, 6220.12, 6974.93, 6217.49, 6986.64, 6176.3, 6976.42, 3.33, 2.9, 2 },
		{ 6220.12, 6974.93, 6261.21, 6983.22, 6259.1, 6995.03, 6217.49, 6986.64, 2.9, 2.47, 2 },
		{ 6261.21, 6983.22, 6302.62, 6989.68, 6301.03, 7001.57, 6259.1, 6995.03, 2.47, 2.04, 2 },
		{ 6302.62, 6989.68, 6344.28, 6994.3, 6343.22, 7006.26, 6301.03, 7001.57, 2.04, 1.61, 2 },
		{ 6344.28, 6994.3, 6386.1, 6997.08, 6385.57, 7009.07, 6343.22, 7006.26, 1.61, 1.18, 2 },
		{ 6386.1, 6997.08, 6420.02, 6997.83, 6419.76, 7009.83, 6385.57, 7009.07, 1.18, 0.83, 2 },
		{ 6420.02, 6997.83, 6427.8, 6998, 6427.67, 7010, 6419.76, 7009.83, 0.83, 0.8, 2 },
		{ 6427.8, 6998, 6452, 6998, 6452, 7010, 6427.67, 7010, 0.8, 0.8, 2.2 },
		{ 5524, 6980, 5524, 6928, 5536, 6928, 5530, 6980, 0.8, 0.8, 2 },
		{ 5524, 6928, 5524, 6921.36, 5536, 6921.36, 5536, 6928, 0.8, 0.84, 2 },
		{ 5524, 6921.36, 5524, 6914.72, 5536, 6914.72, 5536, 6921.36, 0.84, 0.97, 2 },
		{ 5524, 6914.72, 5524, 6880.26, 5536, 6880.7, 5536, 6914.72, 0.97, 1.84, 2 },
		{ 5524, 6880.26, 5525.12, 6864.83, 5537.03, 6866.57, 5536, 6880.7, 1.84, 2.27, 2 },
		{ 5525.12, 6864.83, 5528.33, 6850.37, 5539.86, 6853.82, 5537.03, 6866.57, 2.27, 2.71, 2 },
		{ 5528.33, 6850.37, 5533.6, 6836.52, 5544.5, 6841.6, 5539.86, 6853.82, 2.71, 3.14, 2 },
		{ 5533.6, 6836.52, 5540.82, 6823.58, 5550.87, 6830.19, 5544.5, 6841.6, 3.14, 3.58, 2 },
		{ 5540.82, 6823.58, 5549.84, 6811.83, 5558.83, 6819.83, 5550.87, 6830.19, 3.58, 4.01, 2 },
		{ 5549.84, 6811.83, 5560.94, 6801.05, 5568.99, 6809.96, 5558.83, 6819.83, 4.01, 4.44, 2 },
		{ 5560.94, 6801.05, 5689.4, 6693.26, 5697.11, 6702.45, 5568.99, 6809.96, 4.44, 8.63, 2 },
		{ 5689.4, 6693.26, 5694.49, 6688.99, 5702.2, 6698.18, 5697.11, 6702.45, 8.63, 8.76, 2 },
		{ 5694.49, 6688.99, 5699.57, 6684.72, 5707.28, 6693.91, 5702.2, 6698.18, 8.76, 8.8, 2 },
		{ 5699.57, 6684.72, 5713.65, 6672.91, 5712.36, 6689.66, 5707.28, 6693.91, 8.8, 8.8, 2 },
		{ 5488, 5102, 5299.53, 5102, 5299.21, 5090, 5488, 5090, 0.8, 0.8, 2 },
		{ 5299.53, 5102, 5268.85, 5103.61, 5267.59, 5091.66, 5299.21, 5090, 0.8, 0.8, 2 },
		{ 5268.85, 5103.61, 5238.04, 5108.49, 5235.54, 5096.73, 5267.59, 5091.66, 0.8, 0.8, 2 },
		{ 5238.04, 5108.49, 5207.91, 5116.56, 5204.19, 5105.13, 5235.54, 5096.73, 0.8, 0.8, 2 },
		{ 5207.91, 5116.56, 5178.78, 5127.74, 5173.89, 5116.76, 5204.19, 5105.13, 0.8, 0.8, 2 },
		{ 5178.78, 5127.74, 5150.99, 5141.9, 5144.98, 5131.5, 5173.89, 5116.76, 0.8, 0.8, 2 },
		{ 5150.99, 5141.9, 5124.83, 5158.89, 5117.76, 5149.17, 5144.98, 5131.5, 0.8, 0.8, 2 },
		{ 5124.83, 5158.89, 5100.58, 5178.52, 5092.54, 5169.59, 5117.76, 5149.17, 0.8, 0.8, 2 },
		{ 5100.58, 5178.52, 5078.52, 5200.58, 5069.59, 5192.54, 5092.54, 5169.59, 0.8, 0.8, 2 },
		{ 5078.52, 5200.58, 5058.89, 5224.83, 5049.17, 5217.76, 5069.59, 5192.54, 0.8, 0.8, 2 },
		{ 5058.89, 5224.83, 5041.9, 5250.99, 5031.5, 5244.98, 5049.17, 5217.76, 0.8, 0.8, 2 },
		{ 5041.9, 5250.99, 5027.74, 5278.78, 5016.76, 5273.89, 5031.5, 5244.98, 0.8, 0.8, 2 },
		{ 5027.74, 5278.78, 5016.56, 5307.91, 5005.13, 5304.19, 5016.76, 5273.89, 0.8, 0.8, 2 },
		{ 5016.56, 5307.91, 5008.49, 5338.04, 4996.73, 5335.54, 5005.13, 5304.19, 0.8, 0.8, 2 },
		{ 5008.49, 5338.04, 5003.61, 5368.85, 4991.66, 5367.59, 4996.73, 5335.54, 0.8, 0.8, 2 },
		{ 5003.61, 5368.85, 5002, 5399.53, 4990, 5399.21, 4991.66, 5367.59, 0.8, 0.8, 2 },
		{ 5002, 5399.53, 5002, 5567, 4990, 5567, 4990, 5399.21, 0.8, 0.8, 2 },
		{ 5002, 5603, 5002, 6024, 4990, 6024, 4990, 5603, 0.8, 0.8, 2.2 },
		{ 5000.63, 6076, 5000.06, 6087.02, 4988.1, 6085.86, 4988.61, 6076, 0.8, 0.8, 2 },
		{ 5000.06, 6087.02, 4994.74, 6124.53, 4982.9, 6122.54, 4988.1, 6085.86, 0.8, 0.8, 2 },
		{ 4994.74, 6124.53, 4979.74, 6202.03, 4967.9, 6200.04, 4982.9, 6122.54, 0.8, 0.8, 2 },
		{ 4979.74, 6202.03, 4974.08, 6242.02, 4962.12, 6240.86, 4967.9, 6200.04, 0.8, 0.8, 2 },
		{ 4974.08, 6242.02, 4971.98, 6282.5, 4959.96, 6282.5, 4962.12, 6240.86, 0.8, 0.8, 2 },
		{ 4971.98, 6282.5, 4974.08, 6322.98, 4962.12, 6324.14, 4959.96, 6282.5, 0.8, 0.8, 2 },
		{ 4974.08, 6322.98, 4979.74, 6362.97, 4967.9, 6364.96, 4962.12, 6324.14, 0.8, 0.8, 2 },
		{ 4979.74, 6362.97, 4994.74, 6440.47, 4982.9, 6442.46, 4967.9, 6364.96, 0.8, 0.8, 2 },
		{ 4994.74, 6440.47, 5000.06, 6477.98, 4988.1, 6479.14, 4982.9, 6442.46, 0.8, 0.8, 2 },
		{ 5000.06, 6477.98, 5001.04, 6497, 4989.03, 6497, 4988.1, 6479.14, 0.8, 0.8, 2.24 },
		{ 5002, 6533, 5002, 6700.47, 4990, 6700.79, 4990, 6533, 0.8, 0.8, 2 },
		{ 5002, 6700.47, 5003.61, 6731.15, 4991.66, 6732.41, 4990, 6700.79, 0.8, 0.8, 2 },
		{ 5003.61, 6731.15, 5008.49, 6761.96, 4996.73, 6764.46, 4991.66, 6732.41, 0.8, 0.8, 2 },
		{ 5008.49, 6761.96, 5016.56, 6792.09, 5005.13, 6795.81, 4996.73, 6764.46, 0.8, 0.8, 2 },
		{ 5016.56, 6792.09, 5027.74, 6821.22, 5016.76, 6826.11, 5005.13, 6795.81, 0.8, 0.8, 2 },
		{ 5027.74, 6821.22, 5041.9, 6849.01, 5031.5, 6855.02, 5016.76, 6826.11, 0.8, 0.8, 2 },
		{ 5041.9, 6849.01, 5058.89, 6875.17, 5049.17, 6882.24, 5031.5, 6855.02, 0.8, 0.8, 2 },
		{ 5058.89, 6875.17, 5078.52, 6899.42, 5069.59, 6907.46, 5049.17, 6882.24, 0.8, 0.8, 2 },
		{ 5078.52, 6899.42, 5100.58, 6921.48, 5092.54, 6930.41, 5069.59, 6907.46, 0.8, 0.8, 2 },
		{ 5100.58, 6921.48, 5124.83, 6941.11, 5117.76, 6950.83, 5092.54, 6930.41, 0.8, 0.8, 2 },
		{ 5124.83, 6941.11, 5150.99, 6958.1, 5144.98, 6968.5, 5117.76, 6950.83, 0.8, 0.8, 2 },
		{ 5150.99, 6958.1, 5178.78, 6972.26, 5173.89, 6983.24, 5144.98, 6968.5, 0.8, 0.8, 2 },
		{ 5178.78, 6972.26, 5207.91, 6983.44, 5204.19, 6994.87, 5173.89, 6983.24, 0.8, 0.8, 2 },
		{ 5207.91, 6983.44, 5238.04, 6991.51, 5235.54, 7003.27, 5204.19, 6994.87, 0.8, 0.8, 2 },
		{ 5238.04, 6991.51, 5268.85, 6996.39, 5267.59, 7008.34, 5235.54, 7003.27, 0.8, 0.8, 2 },
		{ 5268.85, 6996.39, 5299.53, 6998, 5299.21, 7010, 5267.59, 7008.34, 0.8, 0.8, 2 },
		{ 5299.53, 6998, 5488, 6998, 5488, 7010, 5299.21, 7010, 0.8, 0.8, 2.2 },
	}
	-- the pavings (courts, yards, car parks): the ground itself, paved (Z3.ground's Cobblestone and Asphalt): their kind and
	-- block, for the count; the car parks' bays (a, b of each line) are painted on that ground where a ray finds it
	Z3.pavings = {
		{ kind = "court", block = "B01" },
		{ kind = "court", block = "B04" },
		{ kind = "carpark", block = "B06" },
		{ kind = "yard", block = "B09" },
		{ kind = "carpark", block = "B11" },
		{ kind = "court", block = "B16" },
		{ kind = "carpark", block = "B17" },
	}
	Z3.bays = { 5863.91, 6412.99, 5874.58, 6432.23, 5872.66, 6408.14, 5883.32, 6427.38, 5881.4, 6403.29, 5892.07, 6422.53, 5890.15, 6398.44, 5900.82, 6417.68, 5898.9, 6393.59, 5909.56, 6412.84, 5907.64, 6388.75, 5918.31, 6407.99, 5916.39, 6383.9, 5927.05, 6403.14, 5925.13, 6379.05, 5935.8, 6398.29, 5933.88, 6374.2, 5944.55, 6393.44, 5942.63, 6369.35, 5953.29, 6388.6, 5951.37, 6364.51, 5962.04, 6383.75, 5960.12, 6359.66, 5970.79, 6378.9, 5968.87, 6354.81, 5979.53, 6374.05, 5977.61, 6349.96, 5988.28, 6369.2, 5986.36, 6345.11, 5997.02, 6364.36, 5995.1, 6340.27, 6005.77, 6359.51, 6003.85, 6335.42, 6014.52, 6354.66, 5967.35, 6413.96, 5978.02, 6433.2, 5976.1, 6409.11, 5986.76, 6428.35, 5984.84, 6404.26, 5995.51, 6423.51, 5993.59, 6399.42, 6004.26, 6418.66, 6002.34, 6394.57, 6013, 6413.81, 6011.08, 6389.72, 6021.75, 6408.96, 6019.83, 6384.87, 6030.5, 6404.11, 6028.58, 6380.02, 6039.24, 6399.26, 6037.32, 6375.17, 6047.99, 6394.42, 6000.82, 6453.72, 6011.49, 6472.96, 6009.57, 6448.87, 6020.24, 6468.11, 6018.32, 6444.02, 6028.98, 6463.26, 6027.06, 6439.17, 6037.73, 6458.41, 6035.81, 6434.32, 6046.47, 6453.57, 6044.56, 6429.48, 6055.22, 6448.72, 6053.3, 6424.63, 6063.97, 6443.87, 6062.05, 6419.78, 6072.71, 6439.02, 6070.79, 6414.93, 6081.46, 6434.17, 6426, 7212, 6426, 7190, 6416, 7212, 6416, 7190, 6406, 7212, 6406, 7190, 6396, 7212, 6396, 7190, 6386, 7212, 6386, 7190, 6376, 7212, 6376, 7190, 6366, 7212, 6366, 7190, 6356, 7212, 6356, 7190, 6346, 7212, 6346, 7190, 6336, 7212, 6336, 7190, 6326, 7212, 6326, 7190, 6316, 7212, 6316, 7190, 6306, 7212, 6306, 7190, 6296, 7212, 6296, 7190, 6286, 7212, 6286, 7190, 6276, 7212, 6276, 7190, 6266, 7212, 6266, 7190, 6256, 7212, 6256, 7190, 6246, 7212, 6246, 7190, 6236, 7212, 6236, 7190, 6226, 7212, 6226, 7190, 6216, 7212, 6216, 7190, 6206, 7212, 6206, 7190, 6196, 7212, 6196, 7190, 6186, 7212, 6186, 7190, 6176, 7212, 6176, 7190, 6166, 7212, 6166, 7190, 6426, 7161, 6426, 7139, 6416, 7161, 6416, 7139, 6406, 7161, 6406, 7139, 6396, 7161, 6396, 7139, 6386, 7161, 6386, 7139, 6376, 7161, 6376, 7139, 6366, 7161, 6366, 7139, 6356, 7161, 6356, 7139, 6346, 7161, 6346, 7139, 6336, 7161, 6336, 7139, 6326, 7161, 6326, 7139, 6316, 7161, 6316, 7139, 6306, 7161, 6306, 7139, 6296, 7161, 6296, 7139, 6286, 7161, 6286, 7139, 6276, 7161, 6276, 7139, 6266, 7161, 6266, 7139, 6256, 7161, 6256, 7139, 6246, 7161, 6246, 7139, 6236, 7161, 6236, 7139, 6226, 7161, 6226, 7139, 6216, 7161, 6216, 7139, 6206, 7161, 6206, 7139, 6196, 7161, 6196, 7139, 6186, 7161, 6186, 7139, 6176, 7161, 6176, 7139, 6166, 7161, 6166, 7139, 6426, 7110, 6426, 7088, 6416, 7110, 6416, 7088, 6406, 7110, 6406, 7088, 6396, 7110, 6396, 7088, 6386, 7110, 6386, 7088, 6276, 7110, 6276, 7088, 6266, 7110, 6266, 7088, 6216, 7110, 6216, 7088, 6206, 7110, 6206, 7088, 6196, 7110, 6196, 7088, 6186, 7110, 6186, 7088, 6176, 7110, 6176, 7088, 6166, 7110, 6166, 7088, 6426, 7059, 6426, 7037, 6416, 7059, 6416, 7037, 6406, 7059, 6406, 7037, 6396, 7059, 6396, 7037, 6386, 7059, 6386, 7037, 6286, 7059, 6286, 7037, 6276, 7059, 6276, 7037 }
	-- the pool decks: centre, front (the hotel's way), deck width / depth, pool width / depth, the ground under the deck
	-- (its hotel's pad: the deck's top 0.8 over it)
	Z3.pools = {
		{ 6380.09, 4962.9, 0.05, 1, 70, 46, 56, 22, 0.24 },
		{ 6219.68, 4988.49, 0.19, 0.98, 70, 46, 56, 22, 1.93 },
		{ 6066.99, 5013.31, 0.33, 0.94, 70, 46, 56, 22, 3.54 },
		{ 5947.43, 5074.28, 0.44, 0.9, 70, 46, 56, 22, 4.78 },
		{ 5807.31, 5166.95, 0.58, 0.82, 70, 46, 56, 22, 5.63 },
		{ 5642.23, 6822.24, 0.71, -0.7, 70, 46, 56, 22, 7.22 },
		{ 5731.05, 6901.72, 0.63, -0.77, 70, 46, 56, 22, 5.8 },
		{ 5866.42, 6970.53, 0.52, -0.85, 70, 46, 56, 22, 5.08 },
		{ 6015.84, 7050.94, 0.38, -0.93, 70, 46, 56, 22, 3.56 },
		{ 6177.54, 7099.17, 0.23, -0.97, 70, 46, 56, 22, 2.03 },
		{ 6327.23, 7147.22, 0.09, -1, 70, 46, 56, 22, 0.64 },
	}
	-- the buildings (57_fill's catalogue): id, model, scale, centre x, z, front x, z, width, depth, height, block, group, kind,
	-- PAD (its base: its door's street level - 0.2, level; where the ground under it is lower its foundation reaches down)
	-- (each at its proper scale: a Pack design x0.62 or more, a Prefab x0.9 or more: the assert after the list)
	Z3.buildings = {
		{ "CF_001", "M", 0.9032, 6054.79, 5248.52, -0.4193, -0.9079, 29.3, 29.17, 70, "B01", "U", "Prefab", 4.67 },
		{ "CF_002", "building_09", 0.6284, 6163.67, 5241.59, -0.3113, -0.9503, 164.63, 89.23, 65.66, "B01", "U", "Pack", 3.33 },
		{ "CF_003", "M", 0.9032, 6258.61, 5182.19, -0.1971, -0.9804, 29.3, 29.17, 70, "B01", "U", "Prefab", 1.93 },
		{ "CF_004", "building_12", 0.6259, 6355.97, 5198.33, -0.0852, -0.9964, 151.48, 82.04, 65.41, "B01", "U", "Pack", 0.69 },
		{ "CF_005", "M", 0.9032, 6422.42, 5255.65, 1.0000, -0.0000, 29.3, 29.17, 70, "B01", "U", "Prefab", -0.2 },
		{ "CF_006", "building_03", 0.6904, 6399.37, 5336.94, 1.0000, -0.0000, 126.98, 75.26, 54.57, "B01", "U", "Pack", -0.2 },
		{ "CF_007", "building_02", 0.7115, 6387.34, 5458.43, 1.0000, -0.0000, 99.32, 99.32, 56.21, "B01", "U", "Pack", -0.2 },
		{ "CF_008", "M", 0.9032, 6422.42, 5526.39, 1.0000, -0.0000, 29.3, 29.17, 70, "B01", "U", "Prefab", -0.2 },
		{ "CF_009", "M", 0.9032, 6223.3, 5567.92, -0.8829, 0.4695, 29.3, 29.17, 70, "B01", "U", "Prefab", 3.92 },
		{ "CF_010", "M", 0.9032, 6206.28, 5535.91, -0.8829, 0.4695, 29.3, 29.17, 70, "B01", "U", "Prefab", 5.8 },
		{ "CF_011", "M", 0.9032, 6187.05, 5499.74, -0.8829, 0.4695, 29.3, 29.17, 70, "B01", "U", "Prefab", 8.77 },
		{ "CF_012", "M", 0.9032, 6171.16, 5469.86, -0.8829, 0.4695, 29.3, 29.17, 70, "B01", "U", "Prefab", 11.22 },
		{ "CF_013", "building_02", 0.6976, 6166.54, 5388.53, -0.8829, 0.4695, 97.37, 97.37, 55.11, "B01", "U", "Pack", 12.8 },
		{ "CF_014", "M", 0.9032, 6104.84, 5345.13, -0.8829, 0.4695, 29.3, 29.17, 70, "B01", "U", "Prefab", 10.9 },
		{ "CF_015", "M", 1., 6350.96, 5533.62, 0.1391, 0.9903, 32.44, 32.29, 77.5, "B01", "U", "Prefab", 1.17 },
		{ "CF_016", "building_03", 0.6826, 5971.82, 5602.9, -0.7150, -0.6991, 125.54, 74.41, 53.95, "B03", "row", "Pack", 15.59 },
		{ "CF_017", "building_12", 0.6221, 5806.17, 5927.45, -0.9811, -0.1934, 150.57, 81.55, 65.01, "B04", "U", "Pack", 22.84 },
		{ "CF_018", "building_03", 0.7156, 5851.29, 5780.38, -0.9055, -0.4244, 131.61, 78, 56.56, "B04", "U", "Pack", 18.73 },
		{ "CF_019", "building_02", 0.62, 5926.72, 5825.64, 0.9129, 0.4081, 86.54, 86.54, 48.98, "B04", "U", "Pack", 9.5 },
		{ "CF_020", "building_03", 0.62, 5899.73, 5940.04, 0.9791, 0.2031, 114.03, 67.58, 49, "B04", "U", "Pack", 10.99 },
		{ "CF_021", "building_02", 0.62, 5836.91, 6279.57, -0.9324, 0.3615, 86.54, 86.54, 48.98, "B05", "U", "Pack", 18.41 },
		{ "CF_022", "building_02", 0.62, 5807.8, 6182.32, -0.9783, 0.2070, 86.54, 86.54, 48.98, "B05", "U", "Pack", 21.97 },
		{ "CF_023", "building_03", 0.6987, 5898.67, 6174.95, 0.9733, -0.2297, 128.5, 76.16, 55.22, "B05", "U", "Pack", 10.92 },
		{ "CF_024", "building_03", 0.6775, 5957.7, 6482.7, -0.7351, 0.6780, 124.6, 73.85, 53.54, "B06", "row", "Pack", 14.92 },
		{ "CF_025", "building_09", 0.644, 6347.61, 6895.4, -0.0956, 0.9954, 168.74, 91.45, 67.3, "B07", "U", "Pack", 0.68 },
		{ "CF_026", "building_09", 0.629, 6173.01, 6861.36, -0.2992, 0.9542, 164.79, 89.31, 65.73, "B07", "U", "Pack", 2.71 },
		{ "CF_027", "building_09", 0.6271, 6010.07, 6790.75, -0.4912, 0.8710, 164.31, 89.06, 65.54, "B07", "U", "Pack", 4.75 },
		{ "CF_028", "building_12", 0.63, 6395.71, 6634.24, 1.0000, -0.0000, 152.48, 82.59, 65.84, "B07", "U", "Pack", -0.2 },
		{ "CF_029", "building_02", 0.7054, 6387.77, 6763.98, 1.0000, -0.0000, 98.46, 98.46, 55.73, "B07", "U", "Pack", -0.2 },
		{ "CF_030", "building_03", 0.6863, 6047.72, 6647.84, -0.7880, -0.6157, 126.21, 74.8, 54.23, "B07", "U", "Pack", 13.8 },
		{ "CF_031", "building_04", 0.6828, 6195.24, 6550.12, 0.4222, -0.9065, 144.94, 91.44, 92.52, "B07", "U", "Pack", 4.3 },
		{ "CF_032", "building_01", 0.7101, 6383.56, 5038.9, 0.0456, 0.9990, 102.16, 102.16, 83.08, "B08", "pair", "Pack", 0.24 },
		{ "CF_033", "building_04", 0.7167, 6233.69, 5060.12, 0.1919, 0.9814, 152.13, 95.97, 97.11, "B08", "pair", "Pack", 1.93 },
		{ "CF_034", "building_07", 0.6911, 6093.63, 5089.78, 0.3289, 0.9444, 82.24, 111.95, 123.72, "B08", "pair", "Pack", 3.54 },
		{ "CF_035", "building_01", 0.7072, 5981.03, 5142.3, 0.4429, 0.8966, 101.74, 101.74, 82.74, "B08", "pair", "Pack", 4.78 },
		{ "CF_036", "building_04", 0.6977, 5848.59, 5225.6, 0.5756, 0.8178, 148.1, 93.43, 94.54, "B08", "pair", "Pack", 5.63 },
		{ "CF_037", "building_01", 0.7125, 5728.9, 5318.16, 0.6912, 0.7226, 102.52, 102.52, 83.37, "B08", "pair", "Pack", 7.12 },
		{ "CF_038", "building_02", 0.713, 5626.5, 5270.64, -0.6592, 0.7519, 99.52, 99.52, 56.33, "B08", "row", "Pack", 4.23 },
		{ "CF_039", "building_12", 0.6302, 5802.95, 5467.62, -0.7318, -0.6816, 152.52, 82.61, 65.85, "B09", "pair", "Pack", 7.69 },
		{ "CF_040", "building_02", 0.6403, 5898.75, 5380.95, -0.6217, -0.7832, 89.37, 89.37, 50.58, "B09", "pair", "Pack", 6.19 },
		{ "CF_041", "building_03", 0.7144, 5982.98, 5434.27, 0.5865, 0.8100, 131.38, 77.87, 56.46, "B09", "pair", "Pack", 13.7 },
		{ "CF_042", "building_03", 0.7007, 5876.37, 5528.62, 0.7259, 0.6878, 128.87, 76.38, 55.38, "B09", "pair", "Pack", 15.8 },
		{ "CF_043", "building_12", 0.6426, 5093.23, 5474.3, -1.0000, -0.0015, 155.53, 84.24, 67.16, "B10", "row", "Pack", -0.2 },
		{ "CF_044", "building_02", 0.6521, 5112.67, 5332.49, -0.9421, -0.3352, 91.02, 91.02, 51.52, "B10", "row", "Pack", -0.2 },
		{ "CF_045", "building_03", 0.695, 5192.7, 5227.95, -0.5300, -0.8480, 127.82, 75.75, 54.92, "B10", "row", "Pack", -0.2 },
		{ "CF_046", "building_09", 0.6282, 5353.47, 5196.56, -0.0116, -0.9999, 164.58, 89.2, 65.65, "B10", "row", "Pack", -0.2 },
		{ "CF_047", "building_02", 0.6626, 5506.6, 5632.55, -0.3419, 0.9397, 92.49, 92.49, 52.34, "B10", "row", "Pack", 5.07 },
		{ "CF_048", "building_02", 0.6717, 5223.42, 5528.78, -0.3052, 0.9523, 93.76, 93.76, 53.06, "B10", "row", "Pack", 2.19 },
		{ "CF_049", "building_03", 0.6601, 5587.37, 5432.05, 0.6428, -0.7660, 121.4, 71.95, 52.17, "B10", "row", "Pack", 6.09 },
		{ "CF_050", "building_03", 0.7117, 5577.28, 5941.23, -0.9919, -0.1272, 130.9, 77.58, 56.25, "B11", "row", "Pack", 4.44 },
		{ "CF_051", "building_09", 0.62, 5618.05, 5788.26, -0.9514, -0.3080, 162.44, 88.04, 64.79, "B11", "row", "Pack", 5.78 },
		{ "CF_052", "building_02", 0.6402, 5670.88, 5656.87, -0.8877, -0.4605, 89.36, 89.36, 50.57, "B11", "row", "Pack", 6.78 },
		{ "CF_053", "building_03", 0.6772, 5755.37, 5701.07, 0.8873, 0.4612, 124.55, 73.82, 53.52, "B11", "row", "Pack", 18.01 },
		{ "CF_054", "building_03", 0.7101, 5700.02, 5833.4, 0.9587, 0.2843, 130.6, 77.4, 56.12, "B11", "row", "Pack", 21.24 },
		{ "CF_055", "building_02", 0.62, 5669.19, 5959.82, 0.9928, 0.1195, 86.54, 86.54, 48.98, "B11", "row", "Pack", 24.15 },
		{ "CF_056", "building_02", 0.6541, 5420, 5973.35, 0.0000, 1.0000, 91.3, 91.3, 51.67, "B12", "row", "Pack", 4.9 },
		{ "CF_057", "building_12", 0.6408, 5452.48, 5817.7, 0.9729, 0.2312, 155.09, 84, 66.97, "B12", "row", "Pack", 5.24 },
		{ "CF_058", "building_02", 0.6517, 5422.48, 6152.41, 0.1763, 0.9843, 90.96, 90.96, 51.48, "B13", "row", "Pack", 3.66 },
		{ "CF_059", "building_03", 0.6899, 5111.06, 6209.56, 0.0701, 0.9975, 126.87, 75.2, 54.52, "B13", "row", "Pack", 1.16 },
		{ "CF_060", "building_09", 0.62, 5631.74, 6350.97, -0.9351, 0.3544, 162.44, 88.04, 64.79, "B14", "row", "Pack", 6.53 },
		{ "CF_061", "building_12", 0.6269, 5585.01, 6189.93, -0.9864, 0.1645, 151.71, 82.17, 65.51, "B14", "row", "Pack", 4.79 },
		{ "CF_062", "building_03", 0.6824, 5677.88, 6158.9, 0.9895, -0.1444, 125.5, 74.38, 53.93, "B14", "row", "Pack", 23.42 },
		{ "CF_063", "building_03", 0.7045, 5717.13, 6316.6, 0.9368, -0.3500, 129.56, 76.79, 55.67, "B14", "row", "Pack", 18.66 },
		{ "CF_064", "building_09", 0.6431, 5388.75, 6903.34, 0.0000, 1.0000, 168.49, 91.32, 67.2, "B15", "row", "Pack", -0.2 },
		{ "CF_065", "building_02", 0.6341, 5243.51, 6892.48, -0.2854, 0.9584, 88.51, 88.51, 50.09, "B15", "row", "Pack", -0.2 },
		{ "CF_066", "building_02", 0.6731, 5148.73, 6826.72, -0.7650, 0.6441, 93.96, 93.96, 53.18, "B15", "row", "Pack", -0.2 },
		{ "CF_067", "building_03", 0.6896, 5094.04, 6707, -0.9960, 0.0889, 126.82, 75.17, 54.5, "B15", "row", "Pack", -0.2 },
		{ "CF_068", "building_09", 0.6542, 5097.97, 6552.5, -0.9999, 0.0171, 171.39, 92.89, 68.36, "B15", "row", "Pack", -0.2 },
		{ "CF_069", "building_02", 0.62, 5081.82, 6403.38, -0.9841, 0.1776, 86.54, 86.54, 48.98, "B15", "row", "Pack", -0.2 },
		{ "CF_070", "building_03", 0.6641, 5425.82, 6297.77, -0.1763, -0.9843, 122.13, 72.38, 52.48, "B15", "row", "Pack", 2.87 },
		{ "CF_071", "building_03", 0.62, 5492.35, 6387.3, 0.9410, -0.3383, 114.03, 67.58, 49, "B15", "row", "Pack", 6.36 },
		{ "CF_072", "building_03", 0.62, 5544.82, 6507.43, 0.8880, -0.4598, 114.03, 67.58, 49, "B15", "row", "Pack", 7.8 },
		{ "CF_073", "building_02", 0.6444, 5607.45, 6639.35, 0.6428, 0.7660, 89.94, 89.94, 50.9, "B15", "row", "Pack", 6.93 },
		{ "CF_074", "building_03", 0.6772, 5524.96, 6717.94, 0.6687, 0.7436, 124.55, 73.82, 53.52, "B15", "row", "Pack", 4.14 },
		{ "CF_075", "building_12", 0.645, 5813.35, 6641.7, -0.7204, 0.6935, 156.11, 84.55, 67.41, "B16", "U", "Pack", 7.4 },
		{ "CF_076", "building_02", 0.635, 5726.31, 6535.86, -0.8226, 0.5686, 88.64, 88.64, 50.17, "B16", "U", "Pack", 7.8 },
		{ "CF_077", "building_03", 0.6995, 5819.9, 6504.08, 0.8006, -0.5992, 128.65, 76.24, 55.28, "B16", "U", "Pack", 15.98 },
		{ "CF_078", "building_07", 0.7149, 5701.4, 6764.18, 0.7137, -0.7004, 85.07, 115.81, 127.98, "B17", "L", "Pack", 7.22 },
		{ "CF_079", "building_07", 0.7081, 5783.19, 6837.96, 0.6331, -0.7741, 84.27, 114.72, 126.77, "B17", "L", "Pack", 5.8 },
		{ "CF_080", "building_04", 0.6907, 5903.48, 6909.68, 0.5202, -0.8540, 146.62, 92.5, 93.6, "B17", "L", "Pack", 5.08 },
		{ "CF_081", "building_01", 0.6714, 6043.64, 6983.12, 0.3793, -0.9253, 96.59, 96.59, 78.55, "B17", "L", "Pack", 3.56 },
		{ "CF_082", "building_04", 0.6933, 6194.04, 7029.68, 0.2310, -0.9729, 147.16, 92.84, 93.94, "B17", "L", "Pack", 2.03 },
		{ "CF_083", "building_07", 0.7154, 6334.82, 7064.62, 0.0915, -0.9958, 85.13, 115.89, 128.07, "B17", "L", "Pack", 0.64 },
		{ "CF_084", "building_01", 0.6768, 5585.72, 6928.36, -1.0000, -0.0008, 97.37, 97.37, 79.18, "B17", "L", "Pack", -0.2 },
	}
	Z3.leastScale = { Pack = 0.62, Prefab = 0.9 }
	for _, b in Z3.buildings do
		assert(Z3.leastScale[b[13]] and b[3] >= Z3.leastScale[b[13]] - 1e-6, "Z3b: building " .. b[1] .. " under its proper scale")
	end
	-- the palms: x, z (the lawns, the square, the lagoon's banks, the lido, the verges)
	Z3.trees = { 6253.83, 5965.52, 6217.84, 5966.54, 6252.98, 5935.53, 6216.99, 5936.55, 6252.13, 5905.54, 6216.14, 5906.56, 6251.28, 5875.55, 6215.29, 5876.57, 6250.43, 5845.57, 6214.44, 5846.59, 6249.58, 5815.58, 6213.59, 5816.6, 6248.73, 5785.59, 6212.75, 5786.61, 6247.88, 5755.6, 6211.9, 5756.62, 6247.03, 5725.61, 6211.05, 5726.63, 6246.18, 5695.63, 6210.2, 5696.65, 6177.18, 5989.4, 6190.9, 5944.59, 6160.77, 5964.29, 6174.49, 5919.48, 6144.36, 5939.18, 6158.08, 5894.37, 6127.94, 5914.06, 6141.67, 5869.26, 6111.53, 5888.95, 6125.25, 5844.14, 6095.12, 5863.84, 6108.84, 5819.03, 6078.71, 5838.73, 6168.95, 6101.02, 6195.87, 6124.92, 6149.03, 6123.46, 6175.95, 6147.36, 6129.12, 6145.89, 6156.04, 6169.79, 6109.2, 6168.33, 6136.12, 6192.23, 6089.28, 6190.76, 6116.2, 6214.66, 6069.37, 6213.2, 6096.29, 6237.1, 6076.37, 6259.53, 6237.98, 6135.96, 6196.43, 6157.63, 6231.61, 6165.27, 6190.06, 6186.94, 6225.24, 6194.59, 6183.69, 6216.26, 6218.86, 6223.9, 6177.31, 6245.57, 6212.49, 6253.22, 6170.94, 6274.89, 6206.12, 6282.53, 6164.57, 6304.2, 6199.75, 6311.85, 6158.2, 6333.52, 6193.38, 6341.17, 6187.01, 6370.48, 6322, 6070, 6322, 6030, 6352, 6070, 6352, 6030, 6382, 6070, 6382, 6030, 6412, 6070, 6412, 6030, 6132.03, 5336.17, 6225.74, 5312.22, 6201.13, 5464.24, 6273.4, 5250.46, 6256.68, 5305.44, 6278.74, 5387.13, 6294.2, 5469.87, 6286.28, 5524.62, 6355.64, 5267.32, 6331.67, 5306.78, 6025.4, 5958.14, 6035.51, 6031.3, 6026.02, 6072.63, 6026.9, 6124.02, 6043.11, 6172.16, 6092.81, 5908.39, 6082.83, 5978.01, 6070.95, 6012.73, 6079.88, 6115.97, 6084.68, 6281.72, 6137.65, 5765.78, 6141.92, 5800.36, 6136.78, 5974.48, 6146.39, 6035.83, 6130.28, 6244.63, 6145.93, 6284.55, 6184.43, 5737.31, 6194.57, 5863.05, 6185.29, 5904.8, 6195.94, 6388.73, 6258.94, 6136.47, 6254.65, 6188.04, 6261.28, 6241.06, 6246.52, 6294.7, 6260.83, 6336.2, 6243.83, 6401.17, 6316.1, 5708.64, 6303.06, 5755.23, 6289.96, 5819.25, 6291.08, 5843.98, 6294.47, 5906.06, 6288.96, 5955.81, 6294.98, 6123.51, 6284.12, 6181.39, 6303.71, 6253.48, 6304.35, 6291.57, 6306.29, 6353.35, 6301.41, 6411.49, 6361.42, 5657.87, 6341.27, 5711.24, 6349.14, 5738.62, 6344.78, 5811.46, 6369.37, 5850.41, 6339.28, 5913.67, 6348.35, 5954.65, 6349.15, 6116.81, 6348.89, 6189.93, 6341.07, 6235.33, 6358.74, 6276.21, 6340.41, 6346.71, 6367.52, 6407.22, 6347.12, 6439.01, 6403.06, 5632.73, 6406.28, 5687.71, 6411.34, 5766.22, 6409.89, 5790.26, 6391.9, 5866.25, 6410.55, 5928.71, 6420.03, 5962.86, 6399.67, 6122.78, 6418.72, 6198.03, 6393.56, 6244.24, 6391.89, 6285.59, 6403.58, 6352.98, 6409.44, 6409.03, 6402.29, 6454.24, 6000.12, 5658, 6006.56, 5689.62, 6066.25, 5503.85, 6066.84, 5571.02, 6075.11, 5618.4, 6115.81, 5569.1, 6134.24, 5623.65, 5856.51, 6006.17, 5791.86, 6106.15, 5916.42, 6250.18, 6088.49, 6583.01, 6088.26, 6717.87, 6086.96, 6768.89, 6138.22, 6642.97, 6139.57, 6720.92, 6132.5, 6770.07, 6204.56, 6643.35, 6221.44, 6725.12, 6205.18, 6769.88, 6295.19, 6553.03, 6262.04, 6638.99, 6282.86, 6712.45, 6285.38, 6785.91, 6336.37, 6656.92, 6337.35, 6693.75, 5550.94, 4884.51, 5566.47, 4923.56, 5567.74, 4972.63, 5567.09, 5012.11, 5549.14, 5051, 5553.31, 5128.52, 5551.13, 5181.24, 5548.61, 5221.62, 5600.33, 4896.23, 5599.51, 4923.05, 5590.97, 4963.39, 5587.43, 5021.5, 5592.46, 5042.72, 5599.51, 5091.22, 5605.68, 5134.24, 5591.87, 5172.44, 5607.07, 5202.99, 5630.34, 4891.26, 5626.45, 4922.11, 5643.54, 4965.76, 5634.68, 5004.76, 5647.38, 5044.54, 5638.18, 5081.31, 5625.29, 5125.83, 5632.08, 5168.51, 5644.68, 5338.39, 5670.12, 4891.05, 5676.19, 4918.88, 5668.57, 4975.83, 5679.18, 5021.3, 5672.17, 5050.09, 5664.8, 5090.48, 5677.39, 5122.95, 5684.99, 5181.81, 5673.91, 5213.46, 5684, 5360.34, 5722.77, 4887, 5706.92, 4935.7, 5718.95, 4966.57, 5717.71, 5020.23, 5724.94, 5040.88, 5712.63, 5080.87, 5713.97, 5120.65, 5720.35, 5174.27, 5707.83, 5198.23, 5704.58, 5256.48, 5757.67, 4884.37, 5751.2, 4929.08, 5745.62, 4969.46, 5757.55, 5015.58, 5752.15, 5061.45, 5763.94, 5089.03, 5757.45, 5120.48, 5746.58, 5161.6, 5761.09, 5207.51, 5793.87, 4888.49, 5797.36, 4919.82, 5805.75, 4959.77, 5789.72, 5019.4, 5806.43, 5039.1, 5786.75, 5086.1, 5807.73, 5126.28, 5826.78, 4889.41, 5825.07, 4928.66, 5841.64, 4964.45, 5839.11, 5011.77, 5836.67, 5044.07, 5841.22, 5089.72, 5839.64, 5136.94, 5884.19, 4900.16, 5864.81, 4923.32, 5882.84, 4968.13, 5883.07, 5020.51, 5871.32, 5044.98, 5880.62, 5085.89, 5869.96, 5138.34, 5910.71, 4881.02, 5918.84, 4936.53, 5911.68, 4980.36, 5923.12, 4998.52, 5905.04, 5056.56, 5922.76, 5165.95, 5966.25, 4890.33, 5961.7, 4922.09, 5944.83, 4968.55, 5960.63, 5010.94, 6004.77, 4884.14, 6007.42, 4935.65, 5988.19, 4966.59, 5996.33, 5015.59, 5984.88, 5046.05, 6030.99, 4886.88, 6043.25, 4937.38, 6035.33, 4967.2, 6034.91, 5099.96, 6047.94, 5124.51, 6077.93, 4886.17, 6080.34, 4919, 6080.68, 4978.7, 6111.94, 4884.64, 6110.28, 4925.13, 6105.87, 4973.04, 6120.78, 5004.16, 6159.25, 4882.25, 6158.41, 4933.02, 6149.2, 4967.77, 6161.03, 4999.01, 6150.72, 5084.26, 6196.06, 4880.11, 6201.79, 4937.92, 6229.51, 4880.21, 6239.79, 4938.42, 6266.97, 4899.89, 6270.72, 4921.16, 6284.62, 4966.2, 6326.1, 4893.78, 6305.2, 4931.71, 6309.8, 4966.06, 6320.95, 5010.59, 6352.37, 4898.49, 6367.95, 4927.34, 6398.46, 4882.38, 6425.67, 4932.4, 5937.25, 5307.92, 5959.5, 5363.05, 5156.44, 5397.36, 5162.95, 5438.65, 5165.32, 5473.02, 5153.23, 5523.66, 5216.55, 5310.56, 5205.14, 5354.19, 5202.73, 5382.75, 5193.65, 5444.73, 5253.49, 5180.64, 5240.65, 5256.07, 5236.88, 5296.93, 5239.73, 5355.79, 5238.62, 5378.98, 5251.87, 5435.45, 5298.21, 5255.15, 5299.48, 5308.36, 5298.39, 5359.49, 5289.03, 5390.85, 5300.31, 5434.04, 5299.65, 5480.68, 5331.63, 5258.39, 5324.05, 5305.1, 5344.29, 5349.72, 5324.13, 5382.44, 5368.65, 5249.17, 5367.74, 5294.62, 5373.54, 5357.24, 5422.65, 5264.68, 5422.46, 5291.92, 5414.27, 5359.69, 5456.36, 5210.69, 5462.08, 5269.92, 5462.49, 5291.13, 5465.74, 5354.49, 5456.59, 5533.1, 5467.82, 5560.38, 5510.36, 5359.19, 5512.51, 5383.43, 5499.48, 5444.26, 5507.21, 5475.2, 5508.22, 5535.59, 5559.64, 5487.31, 5555.17, 5522.73, 5549.94, 5570.68, 5598.32, 5525.29, 5062.27, 5634.58, 5076.43, 5710.67, 5082.1, 5747.61, 5072.24, 5824.79, 5090.45, 5871.98, 5096.05, 5962.62, 5078.47, 5996.75, 5139.53, 5637.71, 5132.79, 5697.16, 5140.92, 5750.14, 5156.82, 5820.52, 5137.56, 5871.01, 5127.3, 5939.45, 5139.67, 5987.15, 5202.95, 5700.96, 5190.04, 5777.4, 5379.97, 5720.36, 5371.45, 5770.93, 5381.76, 5817.28, 5380.93, 5889.58, 5556.31, 6100.44, 5635.11, 6187.42, 5650.92, 6247.18, 5713.77, 6236.16, 5097.95, 6794.16, 5131.73, 6369.61, 5175.53, 6318.79, 5166.96, 6354.49, 5173.64, 6411.42, 5164.66, 6442.53, 5187.58, 6498.45, 5186.45, 6531.73, 5170.75, 6572.04, 5176.98, 6632.62, 5171.24, 6667.72, 5178.44, 6714.56, 5177.82, 6751, 5183.32, 6873.6, 5221.18, 6443.33, 5229.74, 6498.27, 5227.7, 6546.64, 5209.74, 6569.73, 5210.08, 6628.62, 5219.14, 6653.58, 5208.65, 6723.08, 5216.47, 6754.87, 5219.99, 6805.55, 5254.97, 6525.81, 5267.19, 6588.13, 5267.9, 6632.7, 5269.3, 6668.55, 5274.88, 6711.09, 5259.8, 6760.92, 5272.25, 6786.67, 5265.96, 6842.2, 5297.88, 6671.11, 5299.78, 6710.97, 5318.73, 6752.38, 5313.52, 6802.29, 5296.82, 6839.66, 5352.09, 6714.96, 5353.72, 6748.57, 5342.02, 6811.74, 5361.46, 6842.26, 5382.77, 6352.23, 5394.31, 6391.14, 5407.23, 6442.16, 5390.68, 6759.21, 5397.3, 6808.28, 5406.54, 6843.99, 5444.23, 6392.11, 5437.13, 6436.29, 5428.28, 6497.6, 5440.27, 6746.56, 5443.21, 6807.03, 5430.31, 6845.51, 5480.39, 6502.06, 5496.13, 6523.94, 5477.81, 6587.74, 5486.59, 6795.32, 5538.54, 6585.6, 5526.21, 6615.96, 5566.78, 6580.9, 5897.42, 6579.63, 4791.27, 5328.69, 4798.44, 5378.5, 4784.86, 5485.3, 4814.96, 5538.35, 4871.87, 5197.12, 4862.5, 5241.36, 4895.14, 5321.8, 4881.09, 5397.41, 4870.58, 5484.58, 4861.46, 5521.97, 4948.65, 5123.11, 4947.09, 5203.48, 4947.72, 5269.62, 4959.32, 5325.75, 4957.23, 5400.34, 4930.58, 5483.38, 4931.66, 5542.49, 5010.28, 5048.7, 5016.62, 5128.61, 4995.74, 5193.11, 5005.26, 5237.77, 5066.33, 4979.21, 5070.66, 5033.01, 5096.71, 5120.62, 5156.41, 4960.16, 5156.91, 5046.09, 5218.05, 4924.35, 5243.2, 4989.69, 5225.39, 5037.15, 5313.5, 4916.37, 5274.99, 4986.52, 5291.41, 5047.64, 5370.72, 4923.66, 5368.57, 4958.08, 5382.21, 5037.4, 5437.76, 4919.66, 5430.22, 4959.11, 5415.32, 5036.36, 4789.03, 5664.55, 4795.25, 5734.78, 4800.59, 5793, 4784.24, 5847.72, 4810.41, 5924.37, 4817.59, 5997.55, 4877.08, 5634.05, 4895.25, 5723.44, 4890.64, 5800.43, 4887.26, 5874.92, 4869.13, 5939.18, 4941.64, 5632.83, 4949, 5725.18, 4965.62, 5803.32, 4938.6, 5861.99, 4926.19, 5914.6, 4958.47, 5980.57, 4813, 6137.51, 4797.02, 6198.32, 4797.27, 6277.55, 4803.93, 6348.86, 4801.46, 6394.7, 4864.25, 6104.23, 4861.74, 6202.28, 4859.55, 6254.66, 4877.57, 6346.99, 4877.64, 6382.11, 4875.26, 6464.99, 4938.17, 6116.41, 4959.96, 6179.51, 4935.69, 6283.01, 4935.5, 6351.7, 4949.03, 6401.31, 4824.49, 6575.83, 4801.75, 6634.9, 4808.84, 6718.79, 4810.31, 6792.49, 4825.89, 6865.38, 4877.71, 6579.61, 4884.08, 6635.87, 4875.36, 6701.88, 4883.2, 6770.46, 4863.58, 6856.2, 4874.34, 6944.57, 4932.77, 6591.44, 4940.23, 6658.02, 4959.02, 6709.08, 4943.32, 6794.68, 4966.3, 6839.38, 4966.67, 6912.04, 4937.21, 6998.02, 5001.13, 6874.58, 4996.43, 6948.39, 5037.87, 7007.02, 5028.78, 7085.54, 5090.66, 6995.36, 5096.27, 7055.58, 5083.32, 7154.48, 5173.45, 7062.93, 5136.11, 7127.29, 5221.03, 7074.16, 5209.92, 7141.91, 5209.98, 7193.99, 5290.57, 7050.47, 5291.76, 7128.12, 5385.49, 7079.28, 5361.39, 7137.11, 5347.58, 7196.79, 5439.68, 7063.65, 5435.11, 7159.96, 5426.43, 7190.47, 5485.97, 6616.03, 5464.05, 6577.83, 5443.68, 6538.78, 5407.7, 6458.4, 5392.16, 6417.19, 5378.28, 6375.39, 5339.79, 6203.65, 5334.51, 6159.93, 5330.99, 6116.03, 5330.99, 5983.97, 5334.51, 5940.07, 5339.79, 5896.35, 5346.82, 5852.87, 5355.59, 5809.71, 5424.88, 5601.05, 5443.68, 5561.22, 5464.05, 5522.17, 5485.97, 5483.97, 5347.11, 6699.46, 5325.1, 6661.34, 5304.44, 6622.48, 5285.15, 6582.92, 5267.24, 6542.71, 5250.76, 6501.9, 5235.7, 6460.54, 5222.1, 6418.68, 5209.97, 6376.37, 5199.32, 6333.66, 5168.73, 6116, 5168.73, 5984, 5171.8, 5940.1, 5176.4, 5896.32, 5182.53, 5852.74, 5190.17, 5809.39, 5199.32, 5766.34, 5209.97, 5723.63, 5222.1, 5681.32, 5285.15, 5517.08, 5325.1, 5438.66, 5347.11, 5400.54 }
	-- the kerb palms: x, z on a sidewalk, the way to its street (ax, az), the sidewalk's top there (its ground): 72 drops one
	-- that reaches over the lanes
	Z3.kerb = { 6352.96, 5558.42, 0.1, 0.99, 2.21, 6183.89, 5538.71, -0.88, 0.47, 7.39, 6163.74, 5500.82, -0.88, 0.47, 10.49, 6069.36, 5323.31, -0.88, 0.47, 9.8, 6057.3, 5224.11, -0.43, -0.9, 5.52, 6094.35, 5208.46, -0.39, -0.92, 5.02, 6132.05, 5194.47, -0.35, -0.94, 4.51, 6170.34, 5182.17, -0.31, -0.95, 4.01, 6209.13, 5171.58, -0.26, -0.96, 3.51, 6248.36, 5162.73, -0.22, -0.98, 3, 6287.95, 5155.63, -0.18, -0.98, 2.5, 6327.8, 5150.29, -0.13, -0.99, 1.99, 6367.86, 5146.73, -0.09, -1, 1.49, 6403.99, 5145.04, -0.04, -1, 1.04, 6447.06, 5195.86, 0.76, -0.65, 0.8, 6447.06, 5303.11, 0.76, -0.65, 0.8, 6447.06, 5410.36, 0.76, -0.65, 0.8, 6447.06, 5517.61, 0.76, -0.65, 0.8, 6447.4, 5663.47, 0.71, -0.71, 0.8, 6447.4, 5775.22, 0.71, -0.71, 0.8, 6447.4, 5886.97, 0.71, -0.71, 0.8, 6447.4, 5998.72, 0.71, -0.71, 0.8, 6445.5, 6105.88, 1, 0, 0.8, 6445.5, 6217.62, 1, 0, 0.8, 6445.5, 6329.38, 1, 0, 0.8, 5980.76, 5706.93, -0.57, 0.82, 12, 5940.84, 5678.98, -0.57, 0.82, 14.99, 6120.48, 5523.82, 0.88, -0.47, 10.49, 6140.63, 5561.72, 0.88, -0.47, 7.39, 5912.73, 5719.12, 0.57, -0.82, 14.99, 5952.66, 5747.07, 0.57, -0.82, 12, 5936.91, 6128.12, 0.99, -0.13, 12.37, 5942.83, 6159.02, 0.98, -0.19, 11.99, 5950.7, 6189.47, 0.97, -0.25, 11.62, 5960.47, 6219.37, 0.95, -0.31, 11.24, 5925.87, 6300.32, 0.48, 0.87, 12.65, 5878.7, 6326.47, 0.48, 0.87, 15.44, 6062, 6478.67, 0.79, 0.62, 9, 6031.99, 6517.08, 0.79, 0.62, 11.99, 5902.45, 6369.33, -0.48, -0.87, 15.44, 5949.62, 6343.18, -0.48, -0.87, 12.65, 6352.43, 6541.5, 0.18, -0.98, 2.27, 6447.4, 6591.22, 0.71, -0.71, 0.8, 6447.4, 6698.47, 0.71, -0.71, 0.8, 6447.4, 6805.72, 0.71, -0.71, 0.8, 6447.4, 6912.97, 0.71, -0.71, 0.8, 6404.4, 6954.97, -0.02, 1, 1, 6367.86, 6953.27, -0.04, 1, 1.4, 6327.99, 6949.73, -0.09, 1, 1.83, 6288.32, 6944.43, -0.13, 0.99, 2.26, 6248.93, 6937.39, -0.18, 0.98, 2.69, 6209.88, 6928.6, -0.22, 0.98, 3.12, 6171.26, 6918.1, -0.26, 0.97, 3.55, 6133.14, 6905.91, -0.3, 0.95, 3.98, 6095.59, 6892.04, -0.35, 0.94, 4.41, 6058.7, 6876.52, -0.39, 0.92, 4.84, 6022.53, 6859.39, -0.43, 0.9, 5.27, 5987.15, 6840.68, -0.47, 0.88, 5.7, 5952.63, 6820.42, -0.51, 0.86, 6.13, 5919.04, 6798.65, -0.54, 0.84, 6.56, 5948.62, 6703.37, -0.79, -0.62, 10.8, 6070.6, 6547.24, -0.79, -0.62, 11.99, 6100.61, 6508.84, -0.79, -0.62, 9, 6402.35, 5096.06, 0.02, 1, 1.04, 6364.6, 5097.84, 0.04, 1, 1.49, 6322.37, 5101.59, 0.09, 1, 1.99, 6280.36, 5107.22, 0.13, 0.99, 2.5, 6238.63, 5114.71, 0.18, 0.98, 3, 6197.28, 5124.04, 0.22, 0.98, 3.51, 6156.39, 5135.2, 0.26, 0.96, 4.01, 6116.03, 5148.17, 0.31, 0.95, 4.51, 6076.28, 5162.91, 0.35, 0.94, 5.02, 6037.23, 5179.41, 0.39, 0.92, 5.52, 5927.14, 5237.72, 0.51, 0.86, 6.02, 5892.95, 5259.82, 0.54, 0.84, 6.45, 5859.74, 5283.36, 0.58, 0.82, 6.87, 5827.56, 5308.29, 0.61, 0.79, 7.3, 5796.47, 5334.58, 0.65, 0.76, 7.72, 5766.53, 5362.16, 0.68, 0.74, 8.15, 5737.79, 5391, 0.71, 0.71, 8.57, 5629.35, 5347.87, -0.64, 0.77, 6.54, 5530.5, 5202.27, -1, 0.04, 1.4, 5773.24, 5424.83, -0.74, -0.67, 8.57, 5800.5, 5397.47, -0.71, -0.71, 8.15, 5828.9, 5371.3, -0.68, -0.74, 7.72, 5858.39, 5346.37, -0.65, -0.76, 7.3, 5888.92, 5322.72, -0.61, -0.79, 6.87, 5920.43, 5300.39, -0.58, -0.82, 6.45, 5952.86, 5279.42, -0.54, -0.84, 6.02, 6026.1, 5346.31, 0.88, -0.47, 9.8, 5778.54, 5565.33, -0.57, 0.82, 13.3, 5612.24, 5554.85, 0.84, 0.54, 8.54, 5591.41, 5590.92, 0.87, 0.5, 8.05, 5572.17, 5627.86, 0.89, 0.46, 7.56, 5554.57, 5665.61, 0.91, 0.42, 7.07, 5463.29, 5672.92, -0.34, 0.94, 5.55, 5222.74, 5585.67, -0.34, 0.94, 3.52, 5172.12, 5569.82, -0.28, 0.96, 2.54, 5135.16, 5563.26, -0.17, 0.98, 1.86, 5099.51, 5560.78, -0.07, 1, 1.22, 5055, 5560.5, 0, 1, 0.8, 5042.6, 5479.14, -0.71, 0.71, 0.8, 5394.41, 5144.5, -0.03, -1, 0.8, 5483.4, 5159.6, 0.71, -0.71, 0.8, 5481.5, 5203.16, 1, 0, 1.4, 5597.17, 5384.83, 0.67, -0.74, 6.53, 5599.41, 5685.34, -0.92, -0.38, 7.07, 5616.12, 5649.53, -0.91, -0.42, 7.56, 5634.37, 5614.48, -0.89, -0.46, 8.05, 5654.13, 5580.26, -0.87, -0.5, 8.54, 5750.43, 5605.47, 0.57, -0.82, 13.3, 5524.67, 5990.67, -1, -0.04, 4.98, 5528.11, 5951.33, -1, -0.09, 5.31, 5533.27, 5912.19, -0.99, -0.13, 5.64, 5540.13, 5873.3, -0.98, -0.17, 5.96, 5548.68, 5834.75, -0.98, -0.22, 6.29, 5558.9, 5796.62, -0.97, -0.26, 6.62, 5511.86, 5782.91, 0.95, 0.3, 6.62, 5501.09, 5823.11, 0.97, 0.26, 6.29, 5492.08, 5863.75, 0.98, 0.22, 5.96, 5484.84, 5904.74, 0.98, 0.17, 5.64, 5479.41, 5946, 0.99, 0.13, 5.31, 5475.77, 5987.46, 1, 0.09, 4.98, 5384.67, 6025.5, 0, 1, 7.07, 5142.35, 6025.5, 0, 1, 4.67, 5055, 6025.5, 0, 1, 0.8, 5042.6, 5973.78, -0.71, 0.71, 0.8, 5042.6, 5866.53, -0.71, 0.71, 0.8, 5042.6, 5759.28, -0.71, 0.71, 0.8, 5042.6, 5652.03, -0.71, 0.71, 0.8, 5059.6, 5607.6, -0.71, -0.71, 0.8, 5097.7, 5609.75, 0.01, -1, 1.21, 5129.29, 5611.89, 0.07, -1, 1.86, 5160.92, 5617.5, 0.17, -0.98, 2.54, 5207.51, 5632.25, 0.28, -0.96, 3.52, 5446.53, 5718.97, 0.34, -0.94, 5.55, 5475.83, 6113.24, 1, -0.04, 5.06, 5479.56, 6155.35, 1, -0.09, 5.54, 5421.9, 6205.32, 0.18, 0.98, 4.31, 5102.36, 6257.76, 0.06, 1, 1.98, 5060.07, 6258, 0.01, 1, 1.28, 5019.07, 6227.35, -1, -0.1, 0.8, 5029.17, 6170.3, -0.99, -0.17, 0.8, 5039.5, 6111.55, -0.99, -0.17, 0.8, 5059.02, 6072.71, -0.69, -0.73, 0.8, 5142.35, 6074.5, 0, -1, 4.67, 5384.67, 6074.5, 0, -1, 7.07, 5528.26, 6149.93, -0.99, 0.13, 5.54, 5524.72, 6109.98, -1, 0.09, 5.06, 5707.68, 6421.27, 0.48, 0.87, 13.3, 5607.25, 6431.89, -0.9, 0.44, 8.45, 5590.22, 6392.92, -0.92, 0.4, 7.88, 5575.04, 6353.19, -0.93, 0.36, 7.3, 5561.74, 6312.79, -0.95, 0.31, 6.72, 5550.35, 6271.81, -0.96, 0.27, 6.14, 5502.85, 6283.83, 0.97, -0.22, 6.14, 5514.85, 6327.02, 0.96, -0.27, 6.72, 5528.87, 6369.61, 0.95, -0.31, 7.3, 5544.88, 6411.48, 0.93, -0.36, 7.88, 5562.83, 6452.57, 0.92, -0.4, 8.45, 5621.28, 6559.84, 0.86, -0.52, 8.8, 5641.44, 6590.43, 0.83, -0.55, 8.8, 5662.77, 6620.23, 0.81, -0.58, 8.8, 5597.35, 6715.02, 0.64, 0.77, 6.54, 5481.5, 6896.6, 1, 0.04, 1.41, 5481.5, 6945, 1, 0, 0.8, 5389.64, 6957.4, 0.71, 0.71, 0.8, 5044.5, 6606.86, -1, 0.03, 0.8, 5039.56, 6453.9, -1, 0.1, 0.8, 5029.17, 6394.7, -0.99, 0.17, 0.8, 5019.01, 6337.2, -0.99, 0.17, 0.8, 5060.25, 6307, 0, -1, 1.28, 5104.09, 6306.73, -0.01, -1, 1.98, 5137.52, 6304.78, -0.06, -1, 2.49, 5430.54, 6253.56, -0.18, -0.98, 4.31, 5702.05, 6590.95, -0.79, 0.61, 8.8, 5681.82, 6562.68, -0.81, 0.58, 8.8, 5662.69, 6533.66, -0.83, 0.55, 8.8, 5731.44, 6464.12, -0.48, -0.87, 13.3, 5910.01, 6673.21, 0.79, 0.62, 10.8, 5824.68, 6724.96, -0.66, 0.75, 7.17, 5799.03, 6701.12, -0.68, 0.73, 7.8, 5774.41, 6676.41, -0.71, 0.7, 8.43, 5739.28, 6710.58, 0.72, -0.69, 8.43, 5764.99, 6736.37, 0.71, -0.7, 7.8, 5791.76, 6761.26, 0.68, -0.73, 7.17, 5891.5, 6839.18, 0.58, -0.81, 6.56, 5926.91, 6862.12, 0.54, -0.84, 6.13, 5963.29, 6883.48, 0.51, -0.86, 5.7, 6000.59, 6903.2, 0.47, -0.88, 5.27, 6038.72, 6921.26, 0.43, -0.9, 4.84, 6077.61, 6937.61, 0.39, -0.92, 4.41, 6117.18, 6952.23, 0.35, -0.94, 3.98, 6157.37, 6965.09, 0.3, -0.95, 3.55, 6198.08, 6976.16, 0.26, -0.97, 3.12, 6239.24, 6985.42, 0.22, -0.98, 2.69, 6280.77, 6992.85, 0.18, -0.98, 2.26, 6322.59, 6998.43, 0.13, -0.99, 1.83, 6364.61, 7002.16, 0.09, -1, 1.4, 6402.77, 7003.95, 0.04, -1, 1.01, 5530.5, 6897.49, -1, 0, 1.4, 5629.53, 6751.98, -0.67, -0.74, 6.54, 5393.76, 5095.5, 0, 1, 0.8, 5284.02, 5096.31, 0.03, 1, 0.8, 5252.76, 5099.58, 0.1, 0.99, 0.8, 5221.62, 5106.17, 0.21, 0.98, 0.8, 5191.34, 5115.97, 0.31, 0.95, 0.8, 5162.24, 5128.88, 0.41, 0.91, 0.8, 5134.66, 5144.77, 0.5, 0.87, 0.8, 5108.88, 5163.45, 0.59, 0.81, 0.8, 5085.2, 5184.72, 0.67, 0.74, 0.8, 5063.88, 5208.35, 0.74, 0.67, 0.8, 5045.14, 5234.09, 0.81, 0.59, 0.8, 5029.19, 5261.64, 0.87, 0.5, 0.8, 5016.21, 5290.7, 0.91, 0.41, 0.8, 5006.34, 5320.96, 0.95, 0.31, 0.8, 4999.69, 5352.09, 0.98, 0.21, 0.8, 4996.34, 5383.51, 0.99, 0.1, 0.8, 4995.5, 5483.09, 1, 0.03, 0.8, 4995.5, 5655.62, 1, 0, 0.8, 4995.5, 5760.88, 1, 0, 0.8, 4995.5, 5866.12, 1, 0, 0.8, 4995.5, 5971.38, 1, 0, 0.8, 4990.93, 6105.15, 1, 0.1, 0.8, 4980.83, 6162.2, 0.99, 0.17, 0.8, 4970.5, 6220.95, 0.99, 0.17, 0.8, 4970.44, 6343.6, 1, -0.1, 0.8, 4980.83, 6402.8, 0.99, -0.17, 0.8, 4990.99, 6460.3, 0.99, -0.17, 0.8, 4995.5, 6616.74, 1, 0, 0.8, 4996.31, 6715.98, 1, -0.03, 0.8, 4999.58, 6747.24, 0.99, -0.1, 0.8, 5006.17, 6778.38, 0.98, -0.21, 0.8, 5015.97, 6808.66, 0.95, -0.31, 0.8, 5028.88, 6837.76, 0.91, -0.41, 0.8, 5044.77, 6865.34, 0.87, -0.5, 0.8, 5063.45, 6891.12, 0.81, -0.59, 0.8, 5084.72, 6914.8, 0.74, -0.67, 0.8, 5108.35, 6936.12, 0.67, -0.74, 0.8, 5134.09, 6954.86, 0.59, -0.81, 0.8, 5161.64, 6970.81, 0.5, -0.87, 0.8, 5190.7, 6983.79, 0.41, -0.91, 0.8, 5220.96, 6993.66, 0.31, -0.95, 0.8, 5252.09, 7000.31, 0.21, -0.98, 0.8, 5283.51, 7003.66, 0.1, -0.99, 0.8, 5393.59, 7004.5, 0.03, -1, 0.8 }
	-- the props (each a unit the breakables pass knows): kind (lamp | bench | umbrella), x, z, facing x, z, and on the plaza its
	-- top (its ground; elsewhere the layout's ground)
	Z3.props = {
		{ "lamp", 6245.46, 5952.75, -1, 0.03 },
		{ "lamp", 6225.47, 5953.32, 1, -0.03 },
		{ "bench", 6244.05, 5902.77, -1, 0.03 },
		{ "bench", 6224.05, 5903.34, 1, -0.03 },
		{ "lamp", 6242.63, 5852.79, -1, 0.03 },
		{ "lamp", 6222.64, 5853.36, 1, -0.03 },
		{ "bench", 6241.22, 5802.81, -1, 0.03 },
		{ "bench", 6221.22, 5803.38, 1, -0.03 },
		{ "lamp", 6239.8, 5752.83, -1, 0.03 },
		{ "lamp", 6219.81, 5753.4, 1, -0.03 },
		{ "bench", 6238.39, 5702.85, -1, 0.03 },
		{ "bench", 6218.39, 5703.42, 1, -0.03 },
		{ "lamp", 6193.51, 5963.2, -0.84, 0.55 },
		{ "lamp", 6176.77, 5974.14, 0.84, -0.55 },
		{ "bench", 6166.15, 5921.35, -0.84, 0.55 },
		{ "bench", 6149.41, 5932.29, 0.84, -0.55 },
		{ "lamp", 6138.8, 5879.49, -0.84, 0.55 },
		{ "lamp", 6122.06, 5890.43, 0.84, -0.55 },
		{ "bench", 6111.45, 5837.64, -0.84, 0.55 },
		{ "bench", 6094.7, 5848.58, 0.84, -0.55 },
		{ "lamp", 6166.3, 6116.06, 0.75, 0.66 },
		{ "lamp", 6181.26, 6129.33, -0.75, -0.66 },
		{ "bench", 6133.11, 6153.45, 0.75, 0.66 },
		{ "bench", 6148.06, 6166.73, -0.75, -0.66 },
		{ "lamp", 6099.91, 6190.84, 0.75, 0.66 },
		{ "lamp", 6114.87, 6204.12, -0.75, -0.66 },
		{ "bench", 6066.72, 6228.23, 0.75, 0.66 },
		{ "bench", 6081.67, 6241.51, -0.75, -0.66 },
		{ "lamp", 6207.85, 6142.71, 0.98, 0.21 },
		{ "lamp", 6227.4, 6146.96, -0.98, -0.21 },
		{ "bench", 6197.24, 6191.57, 0.98, 0.21 },
		{ "bench", 6216.78, 6195.82, -0.98, -0.21 },
		{ "lamp", 6186.62, 6240.43, 0.98, 0.21 },
		{ "lamp", 6206.16, 6244.68, -0.98, -0.21 },
		{ "bench", 6176, 6289.29, 0.98, 0.21 },
		{ "bench", 6195.54, 6293.54, -0.98, -0.21 },
		{ "lamp", 6165.38, 6338.15, 0.98, 0.21 },
		{ "lamp", 6184.93, 6342.4, -0.98, -0.21 },
		{ "lamp", 6335, 6062, 0, -1 },
		{ "lamp", 6335, 6038, 0, 1 },
		{ "bench", 6385, 6062, 0, -1 },
		{ "bench", 6385, 6038, 0, 1 },
		{ "bench", 6294.89, 6061.32, -0.98, -0.2, 12.8 },
		{ "lamp", 6292.88, 6086.67, -0.83, -0.56, 12.8 },
		{ "bench", 6270.22, 6098.23, -0.56, -0.83, 12.8 },
		{ "lamp", 6250.88, 6114.73, -0.2, -0.98, 12.8 },
		{ "bench", 6226.68, 6106.89, 0.2, -0.98, 12.8 },
		{ "lamp", 6201.33, 6104.88, 0.56, -0.83, 12.8 },
		{ "bench", 6189.77, 6082.22, 0.83, -0.56, 12.8 },
		{ "lamp", 6173.27, 6062.88, 0.98, -0.2, 12.8 },
		{ "bench", 6181.11, 6038.68, 0.98, 0.2, 12.8 },
		{ "lamp", 6183.12, 6013.33, 0.83, 0.56, 12.8 },
		{ "bench", 6205.78, 6001.77, 0.56, 0.83, 12.8 },
		{ "lamp", 6225.12, 5985.27, 0.2, 0.98, 12.8 },
		{ "bench", 6249.32, 5993.11, -0.2, 0.98, 12.8 },
		{ "lamp", 6274.67, 5995.12, -0.56, 0.83, 12.8 },
		{ "bench", 6286.23, 6017.78, -0.83, 0.56, 12.8 },
		{ "lamp", 6302.73, 6037.12, -0.98, 0.2, 12.8 },
		{ "bench", 5395.75, 6424.25, -0.94, 0.34 },
		{ "bench", 5337.37, 6177.02, -0.99, 0.12 },
		{ "bench", 5337.37, 5922.98, -0.99, -0.12 },
		{ "bench", 5350.44, 5839.15, -0.98, -0.19 },
		{ "bench", 5369.93, 5756.57, -0.96, -0.27 },
		{ "bench", 5252.31, 6508.68, 0.93, -0.36 },
		{ "bench", 5224, 6428.18, 0.95, -0.3 },
		{ "bench", 5201.19, 6345.95, 0.97, -0.23 },
		{ "bench", 5172.49, 5922.19, 0.99, 0.1 },
		{ "bench", 5184, 5837.64, 0.99, 0.17 },
		{ "bench", 5201.19, 5754.05, 0.97, 0.23 },
		{ "bench", 5224, 5671.82, 0.95, 0.3 },
		{ "umbrella", 5145.49, 5910.68, 1, 0 },
		{ "umbrella", 5216.35, 5700.71, 1, 0 },
		{ "umbrella", 5155.7, 5924.42, 1, 0 },
		{ "umbrella", 5158.67, 5963.33, 1, 0 },
		{ "umbrella", 5206.23, 5662.42, 1, 0 },
		{ "umbrella", 5168.16, 5747.76, 1, 0 },
		{ "umbrella", 5154.45, 5725.72, 1, 0 },
		{ "umbrella", 5143.65, 5800.79, 1, 0 },
		{ "umbrella", 5151.04, 5991.97, 1, 0 },
		{ "umbrella", 5172.38, 5951.17, 1, 0 },
		{ "umbrella", 5166.04, 6003.77, 1, 0 },
		{ "umbrella", 5187.92, 5643.1, 1, 0 },
		{ "umbrella", 5173.94, 5688.19, 1, 0 },
		{ "umbrella", 5171.08, 5905.38, 1, 0 },
		{ "umbrella", 5195.71, 5722.35, 1, 0 },
		{ "umbrella", 5151.47, 5862.94, 1, 0 },
	}
	-- THE RAISED SQUARE (the fan's square inside the spine, furnished, its plaza at the crescent's crest, y): its middle,
	-- the plaza's and the fountain's radii, the paths (a at the plaza's rim, b at a sidewalk, width, the ground at a and at b:
	-- each a ramp, the east one from avenue 3 the car's way up), the bandshell (centre, front, width, depth)
	Z3.square = { x = 6238, z = 6050, y = 12, plaza = 74, fountain = 24, paths = { { 6236.17, 5978.02, 6227.54, 5672.98, 12, 12, 3.8 }, { 6198.82, 5989.6, 6078.22, 5805.08, 12, 12, 8.8 }, { 6190.38, 6104, 6054.54, 6257.01, 12, 12, 9.8 }, { 6222.94, 6120.41, 6165.11, 6386.48, 12, 12, 5.8 }, { 6310, 6050, 6440, 6050, 16, 12, -0.2 } },
		bandshell = { x = 6114, z = 6050, fx = 1, fz = 0, w = 56, d = 44 } }
	-- the bridges: the chain, its stretch over the lagoon (a, b on its middle line), deck width; its piers' rows (x, z, the
	-- node height of its deck there: the pier's top 1.6 under it)
	Z3.bridges = {
		{ chain = "CZAxisb", ax = 5323, az = 6050, bx = 5173, bz = 6050, width = 36, piers = { 5293, 6050, 9.3, 5203, 6050, 8.61 } },
		{ chain = "CZMarlin", ax = 5389.6, az = 5672.18, bx = 5248.64, bz = 5620.89, width = 36, piers = { 5361.41, 5661.92, 4.36, 5276.83, 5631.15, 3.89 } },
		{ chain = "CZTarpon1", ax = 5340.31, az = 6244.83, bx = 5192.66, bz = 6271.28, width = 36, piers = { 5310.78, 6250.12, 4.47, 5222.19, 6265.99, 4.47 } },
	}
	-- THE CUTTING's retaining walls: each piece a box whose top runs from a to b (x, top, z: its middle line, the wall's
	-- face on the axis sidewalk's inner edge, `thick` into the land), `height` deep from its higher end (to 2.2 under the
	-- sidewalk): 3.2 over the land (a parapet) or, under Pearl Lane's bridge, up to its deck's or its walk's underside
	Z3.walls = {
		{ 5609, 7.64, 6016.75, 5625, 21.23, 6016.75, 6.5, 18.63 },
		{ 5625, 21.23, 6016.75, 5641, 26.22, 6016.75, 6.5, 23.62 },
		{ 5641, 26.22, 6016.75, 5657, 27.16, 6016.75, 6.5, 24.56 },
		{ 5657, 27.16, 6016.75, 5673, 27.33, 6016.75, 6.5, 24.73 },
		{ 5673, 27.33, 6016.75, 5689, 27.34, 6016.75, 6.5, 24.74 },
		{ 5689, 27.34, 6016.75, 5705, 27.32, 6016.75, 6.5, 24.74 },
		{ 5705, 23.75, 6016.75, 5709, 23.75, 6016.75, 6.5, 21.15 },
		{ 5709, 23.75, 6016.75, 5713, 23.75, 6016.75, 6.5, 21.15 },
		{ 5713, 23.35, 6016.75, 5717, 23.35, 6016.75, 6.5, 20.75 },
		{ 5717, 23.35, 6016.75, 5733, 23.35, 6016.75, 6.5, 20.75 },
		{ 5733, 23.35, 6016.75, 5741, 23.35, 6016.75, 6.5, 20.75 },
		{ 5741, 23.35, 6016.75, 5745, 23.35, 6016.75, 6.5, 20.75 },
		{ 5745, 23.75, 6016.75, 5749, 23.75, 6016.75, 6.5, 21.15 },
		{ 5749, 23.75, 6016.75, 5753, 23.75, 6016.75, 6.5, 21.15 },
		{ 5753, 27.16, 6016.75, 5769, 26.36, 6016.75, 6.5, 24.56 },
		{ 5769, 26.36, 6016.75, 5785, 26.1, 6016.75, 6.5, 23.75 },
		{ 5785, 26.1, 6016.75, 5801, 26.05, 6016.75, 6.5, 23.21 },
		{ 5801, 26.05, 6016.75, 5817, 26.03, 6016.75, 6.5, 22.4 },
		{ 5817, 26.03, 6016.75, 5833, 25.97, 6016.75, 6.5, 21.28 },
		{ 5833, 25.97, 6016.75, 5849, 20.7, 6016.75, 6.5, 20.06 },
		{ 5849, 20.7, 6016.75, 5865, 16.74, 6016.75, 6.5, 13.63 },
		{ 5865, 16.74, 6016.75, 5881, 14.98, 6016.75, 6.5, 8.51 },
		{ 5565, 8.17, 6083.25, 5581, 8.85, 6083.25, 6.5, 6.25 },
		{ 5581, 8.85, 6083.25, 5597, 10.37, 6083.25, 6.5, 7.77 },
		{ 5597, 10.37, 6083.25, 5613, 14.33, 6083.25, 6.5, 11.73 },
		{ 5613, 14.33, 6083.25, 5629, 21.51, 6083.25, 6.5, 18.91 },
		{ 5629, 21.51, 6083.25, 5645, 25.57, 6083.25, 6.5, 22.97 },
		{ 5645, 25.57, 6083.25, 5661, 26.45, 6083.25, 6.5, 23.85 },
		{ 5661, 26.45, 6083.25, 5677, 26.6, 6083.25, 6.5, 24 },
		{ 5677, 26.6, 6083.25, 5693, 26.62, 6083.25, 6.5, 24.02 },
		{ 5693, 26.62, 6083.25, 5705, 26.63, 6083.25, 6.5, 24.03 },
		{ 5705, 23.75, 6083.25, 5709, 23.75, 6083.25, 6.5, 21.15 },
		{ 5709, 23.75, 6083.25, 5713, 23.75, 6083.25, 6.5, 21.15 },
		{ 5713, 23.35, 6083.25, 5717, 23.35, 6083.25, 6.5, 20.75 },
		{ 5717, 23.35, 6083.25, 5733, 23.35, 6083.25, 6.5, 20.75 },
		{ 5733, 23.35, 6083.25, 5741, 23.35, 6083.25, 6.5, 20.75 },
		{ 5741, 23.35, 6083.25, 5745, 23.35, 6083.25, 6.5, 20.75 },
		{ 5745, 23.75, 6083.25, 5749, 23.75, 6083.25, 6.5, 21.15 },
		{ 5749, 23.75, 6083.25, 5753, 23.75, 6083.25, 6.5, 21.15 },
		{ 5753, 27.25, 6083.25, 5769, 26.17, 6083.25, 6.5, 24.65 },
		{ 5769, 26.17, 6083.25, 5785, 24.95, 6083.25, 6.5, 23.56 },
		{ 5785, 24.95, 6083.25, 5801, 23.58, 6083.25, 6.5, 22.07 },
		{ 5801, 23.58, 6083.25, 5817, 21.88, 6083.25, 6.5, 19.94 },
		{ 5817, 21.88, 6083.25, 5833, 19.71, 6083.25, 6.5, 17.13 },
		{ 5833, 19.71, 6083.25, 5849, 17.43, 6083.25, 6.5, 13.8 },
		{ 5849, 17.43, 6083.25, 5865, 15.74, 6083.25, 6.5, 10.36 },
		{ 5865, 15.74, 6083.25, 5881, 14.82, 6083.25, 6.5, 7.51 },
	}
	-- the underpass's lamps: on the walls' faces under the bridge (x, y, z, facing x, z): 4 lights
	Z3.lamps = { { 5720.64, 17.8, 6020.3, 0, 1 }, { 5736.64, 17.8, 6020.3, 0, 1 }, { 5720.64, 17.8, 6079.7, 0, -1 }, { 5736.64, 17.8, 6079.7, 0, -1 } }
	-- THE JUMP's run-out: white bars across Marlin Way's deck past its crest each way (x, y, z of each end: on the deck's top)
	Z3.marks = { { 5352.1, 5.79, 5643.64, 5342.52, 5.79, 5669.95 }, { 5366.19, 4.76, 5648.76, 5356.62, 4.76, 5675.08 }, { 5380.29, 4.14, 5653.89, 5370.72, 4.14, 5680.21 }, { 5305.11, 5.79, 5626.54, 5295.54, 5.79, 5652.85 }, { 5291.02, 4.76, 5621.41, 5281.44, 4.76, 5647.72 }, { 5276.92, 4.14, 5616.28, 5267.35, 4.14, 5642.59 } }
	-- Sea Fan's look: the walls (pastel Art Deco: coral, mint, sky, lemon, shell white, peach, lilac, flamingo), the trim
	Z3.look = { walls = { { 246, 148, 130 }, { 156, 222, 196 }, { 150, 202, 238 }, { 248, 226, 150 }, { 248, 244, 236 }, { 255, 196, 156 },
		{ 204, 186, 236 }, { 255, 170, 196 } }, trim = { 252, 250, 244 }, accent = { 32, 170, 178 } }
	-- where a player stands in Sea Fan (90_check.lua "count")
	Z3.spots = { { "Sea Fan Square", V3(6238, 0, 6050) }, { "the lagoon's middle", V3(5248, 0, 6050) }, { "the hotel row", V3(5980, 0, 5000) } }
end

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
		local zh, zm = W.Z3b.ground(x, z) -- (contract Z3b: Sea Fan's own ground, its relief: W.Z3b.grid)
		if zh then return zh, zm :: string end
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
-- (contract Z3b) Sea Fan's places and its streets' names
for _, s in W.Z3b.spots do table.insert(W.Spots, s) end
for _, r in W.Z3b.names do table.insert(W.Map.roads, r) end
return W
