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
-- The plan: reports/Z3b_plan.png, Z3b_plan_big.png; the numbers and checks: reports/Z3b.md; the data is made by
-- tools/z3b_gen.py and z3b_blocks.py and written here by tools/z3b_layout.py (never by hand). 72_district_C.lua builds
-- everything of it that is not a road from W.Z3b.
-- How the chains are made: root MXSouth (laid by 40_roads.lua per chain); node names MXC_F.. (junctions MXC_FJ.. but the
-- two lit ones, which keep the names of the Strip's lit crossings that go, MXC_5506_6050 and MXC_5992_6050; the
-- end-to-end joins MXC_FM..: the region's own prefix, so 45_signals and 60_world treat them as City C's); a road that
-- gives way STARTS at the junction under the other's deck (lowStart, its tuck and junction box by the layout's joint
-- rule: tools/z3b_geom.py); lamps every 240 on the spine, 300 on the others, none over the lagoon.
-- AI TRAFFIC: W.Z3b.Traffic (true here): the spine, the outer crescent, the axis and Beach Drive carry street traffic
-- (variant A. B is the delivered one: the spine, the outer crescent and Beach Drive, which the traffic planner scheduled
-- fully in 25 of 30 seeds offline against today's network's 22; tools/z3b_data also holds A = those and the axis (21
-- of 30), the fallbacks C = the spine and Beach Drive (22 of 30) and D = Beach Drive alone (25). Beach Drive is in every
-- one: it carries on the ring's five links, which would end dead without it.)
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
	-- 3. THE NEW CHAINS: n name, w width, l lanes, sp speed, tr may carry traffic (Z3.Traffic), p points (x, z), nd nodes,
	-- t0 / t1 trims, low lowStart, j junction marks (point index, half), s0 / s1 stop lines, wd widths (the spine's throats),
	-- lg lamp gaps (studs along: none over the lagoon), ls lamp step, lab the map's name
	local CH = {
		{ n = "CZSpine", w = 52, l = 4, sp = 55, tr = true, lab = "Sea Fan Crescent", t0 = 26, t1 = 26, s0 = true, s1 = true, j = { 11, 18.03, 19, 18.03, 29, 18.03, 37, 18.08, 44, 18.01 }, wd = { 36, 36, 36, 44, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 44, 36, 36, 36 }, ls = 240, nd = { "MXC_6478_5585", "MXC_FSP_01", "MXC_FSP_02", "MXC_FSP_03", "MXC_FSP_04", "MXC_FSP_05", "MXC_FSP_06", "MXC_FSP_07", "MXC_FSP_08", "MXC_FSP_09", "MXC_FJ01", "MXC_FSP_11", "MXC_FSP_12", "MXC_FSP_13", "MXC_FSP_14", "MXC_FSP_15", "MXC_FSP_16", "MXC_FSP_17", "MXC_FJ02", "MXC_FSP_19", "MXC_FSP_20", "MXC_FSP_21", "MXC_FSP_22", "MXC_FSP_23", "MXC_FSP_24", "MXC_FSP_25", "MXC_FSP_26", "MXC_FSP_27", "MXC_5992_6050", "MXC_FSP_29", "MXC_FSP_30", "MXC_FSP_31", "MXC_FSP_32", "MXC_FSP_33", "MXC_FSP_34", "MXC_FSP_35", "MXC_FJ04", "MXC_FSP_37", "MXC_FSP_38", "MXC_FSP_39", "MXC_FSP_40", "MXC_FSP_41", "MXC_FSP_42", "MXC_FJ05", "MXC_FSP_44", "MXC_FSP_45", "MXC_FSP_46", "MXC_FSP_47", "MXC_FSP_48", "MXC_FSP_49", "MXC_FSP_50", "MXC_FSP_51", "MXC_FSP_52", "MXC_FSP_53", "MXC_FSP_54", "MXC_FSP_55", "MXC_6478_6515" }, p = { 6478, 5585, 6448, 5585, 6428, 5585, 6399.61, 5585.87, 6371.33, 5588.47, 6343.26, 5592.79, 6315.51, 5598.81, 6288.17, 5606.52, 6261.36, 5615.89, 6235.17, 5626.87, 6209.7, 5639.43, 6185.9, 5652.99, 6162.95, 5667.93, 6140.92, 5684.2, 6119.88, 5701.74, 6099.91, 5720.48, 6081.08, 5740.37, 6063.46, 5761.33, 6047.09, 5783.29, 6031.52, 5807.04, 6017.43, 5831.7, 6004.87, 5857.17, 5993.89, 5883.36, 5984.52, 5910.17, 5976.81, 5937.51, 5970.79, 5965.26, 5966.47, 5993.33, 5963.87, 6021.61, 5963, 6050, 5963.93, 6079.4, 5966.72, 6108.68, 5971.35, 6137.73, 5977.81, 6166.43, 5986.07, 6194.66, 5996.1, 6222.31, 6007.86, 6249.27, 6021.3, 6275.44, 6034.89, 6298.38, 6049.77, 6320.5, 6065.9, 6341.73, 6083.21, 6362.01, 6101.66, 6381.25, 6121.19, 6399.41, 6141.72, 6416.43, 6163.51, 6432.45, 6186.19, 6447.18, 6209.7, 6460.57, 6235.17, 6473.13, 6261.36, 6484.11, 6288.17, 6493.48, 6315.51, 6501.19, 6343.26, 6507.21, 6371.33, 6511.53, 6399.61, 6514.13, 6428, 6515, 6448, 6515, 6478, 6515 } },
		{ n = "CZOuter", w = 36, l = 2, sp = 45, tr = true, lab = "Coral Crescent", t0 = 26, t1 = 26, s0 = true, s1 = true, j = { 14, 18.02, 23, 18.01, 25, 18, 31, 18, 39, 18.01, 43, 18.02, 50, 18.08, 55, 18.03, 60, 18.02 }, ls = 300, nd = { "MXC_6478_5120", "MXC_FOC_01", "MXC_FOC_02", "MXC_FOC_03", "MXC_FOC_04", "MXC_FOC_05", "MXC_FOC_06", "MXC_FOC_07", "MXC_FOC_08", "MXC_FOC_09", "MXC_FOC_10", "MXC_FOC_11", "MXC_FOC_12", "MXC_FJ11", "MXC_FOC_14", "MXC_FOC_15", "MXC_FOC_16", "MXC_FOC_17", "MXC_FOC_18", "MXC_FOC_19", "MXC_FOC_20", "MXC_FOC_21", "MXC_FJ12", "MXC_FOC_23", "MXC_FJ13", "MXC_FOC_25", "MXC_FOC_26", "MXC_FOC_27", "MXC_FOC_28", "MXC_FOC_29", "MXC_FJ14", "MXC_FOC_31", "MXC_FOC_32", "MXC_FOC_33", "MXC_FOC_34", "MXC_FOC_35", "MXC_FOC_36", "MXC_FOC_37", "MXC_5506_6050", "MXC_FOC_39", "MXC_FOC_40", "MXC_FOC_41", "MXC_FJ16", "MXC_FOC_43", "MXC_FOC_44", "MXC_FOC_45", "MXC_FOC_46", "MXC_FOC_47", "MXC_FOC_48", "MXC_FJ17", "MXC_FOC_50", "MXC_FOC_51", "MXC_FOC_52", "MXC_FOC_53", "MXC_FJ18", "MXC_FOC_55", "MXC_FOC_56", "MXC_FOC_57", "MXC_FOC_58", "MXC_FJ19", "MXC_FOC_60", "MXC_FOC_61", "MXC_FOC_62", "MXC_FOC_63", "MXC_FOC_64", "MXC_FOC_65", "MXC_FOC_66", "MXC_FOC_67", "MXC_FOC_68", "MXC_FOC_69", "MXC_FOC_70", "MXC_FOC_71", "MXC_FOC_72", "MXC_FOC_73", "MXC_FOC_74", "MXC_FOC_75", "MXC_6478_6980" }, p = { 6478, 5120, 6448, 5120, 6428, 5120, 6386.7, 5120.92, 6345.48, 5123.67, 6304.42, 5128.25, 6263.6, 5134.65, 6223.11, 5142.85, 6183.03, 5152.84, 6143.42, 5164.61, 6104.38, 5178.12, 6065.98, 5193.36, 6028.29, 5210.28, 5991.39, 5228.86, 5956.77, 5248.23, 5923, 5269.06, 5890.15, 5291.3, 5858.28, 5314.93, 5827.45, 5339.9, 5797.71, 5366.16, 5769.12, 5393.67, 5741.72, 5422.37, 5715.58, 5452.21, 5690.18, 5483.85, 5666.19, 5516.57, 5643.64, 5550.33, 5622.58, 5585.03, 5603.06, 5620.62, 5585.11, 5657.02, 5568.76, 5694.18, 5554.05, 5732.01, 5541.02, 5770.43, 5529.67, 5809.37, 5520.03, 5848.77, 5512.12, 5888.56, 5505.95, 5928.65, 5501.54, 5968.97, 5498.88, 6009.45, 5498, 6050, 5498.91, 6091.2, 5501.65, 6132.31, 5506.2, 6173.26, 5512.57, 6213.97, 5521.28, 6256.79, 5531.99, 6299.15, 5544.69, 6340.96, 5559.33, 6382.13, 5575.89, 6422.56, 5594.32, 6462.17, 5614.6, 6500.87, 5632.51, 6531.77, 5651.59, 6561.95, 5671.82, 6591.37, 5693.16, 6620, 5715.58, 6647.79, 5741.24, 6677.1, 5768.1, 6705.31, 5796.12, 6732.37, 5825.25, 6758.23, 5855.43, 6782.85, 5888.39, 6807.44, 5922.39, 6830.55, 5957.39, 6852.14, 5993.3, 6872.16, 6030.07, 6890.57, 6067.61, 6907.33, 6105.86, 6922.42, 6144.73, 6935.81, 6184.16, 6947.47, 6224.07, 6957.37, 6264.38, 6965.49, 6305, 6971.83, 6345.87, 6976.37, 6386.89, 6979.09, 6428, 6980, 6448, 6980, 6478, 6980 } },
		{ n = "CZBeach", w = 36, l = 2, sp = 45, tr = true, lab = "Beach Drive", t0 = 18, t1 = 18, s0 = true, s1 = true, j = { 29, 18, 20, 18, 23, 26, 35, 18 }, ls = 300, nd = { "MXC_5506_5120", "MXC_FBD_01", "MXC_FBD_02", "MXC_FBD_03", "MXC_FBD_04", "MXC_FBD_05", "MXC_FBD_06", "MXC_FBD_07", "MXC_FBD_08", "MXC_FBD_09", "MXC_FBD_10", "MXC_FBD_11", "MXC_FBD_12", "MXC_FBD_13", "MXC_FBD_14", "MXC_FBD_15", "MXC_FBD_16", "MXC_FBD_17", "MXC_FBD_18", "MXC_5020_5585", "MXC_FBD_20", "MXC_FBD_21", "MXC_5020_6050", "MXC_FBD_23", "MXC_FBD_24", "MXC_FBD_25", "MXC_FBD_26", "MXC_FBD_27", "MXC_FJ20", "MXC_FBD_29", "MXC_FBD_30", "MXC_FBD_31", "MXC_FBD_32", "MXC_FBD_33", "MXC_5020_6515", "MXC_FBD_35", "MXC_FBD_36", "MXC_FBD_37", "MXC_FBD_38", "MXC_FBD_39", "MXC_FBD_40", "MXC_FBD_41", "MXC_FBD_42", "MXC_FBD_43", "MXC_FBD_44", "MXC_FBD_45", "MXC_FBD_46", "MXC_FBD_47", "MXC_FBD_48", "MXC_FBD_49", "MXC_FBD_50", "MXC_FBD_51", "MXC_FBD_52", "MXC_5506_6980" }, p = { 5506, 5120, 5403, 5120, 5300, 5120, 5270.73, 5121.53, 5241.78, 5126.12, 5213.48, 5133.7, 5186.11, 5144.21, 5160, 5157.51, 5135.42, 5173.48, 5112.64, 5191.92, 5091.92, 5212.64, 5073.48, 5235.42, 5057.51, 5260, 5044.21, 5286.11, 5033.7, 5313.48, 5026.12, 5341.78, 5021.53, 5370.73, 5020, 5400, 5020, 5492.5, 5020, 5585, 5020, 5740, 5020, 5895, 5020, 6050, 5017.99, 6088.75, 5012.5, 6127.5, 5005, 6166.25, 4997.5, 6205, 4992.01, 6243.75, 4990, 6282.5, 4992.01, 6321.25, 4997.5, 6360, 5005, 6398.75, 5012.5, 6437.5, 5017.99, 6476.25, 5020, 6515, 5020, 6607.5, 5020, 6700, 5021.53, 6729.27, 5026.12, 6758.22, 5033.7, 6786.52, 5044.21, 6813.89, 5057.51, 6840, 5073.48, 6864.58, 5091.92, 6887.36, 5112.64, 6908.08, 5135.42, 6926.52, 5160, 6942.49, 5186.11, 6955.79, 5213.48, 6966.3, 5241.78, 6973.88, 5270.73, 6978.47, 5300, 6980, 5403, 6980, 5506, 6980 } },
		{ n = "CZAxisa1", w = 36, l = 2, sp = 45, tr = true, lab = "Lagoon Way", t0 = 24, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_5992_6050", "MXC_FM01" }, p = { 5963, 6050, 5845.5, 6050 } },
		{ n = "CZAxisa2", w = 36, l = 2, sp = 45, tr = true, lab = "Lagoon Way", t0 = 16.75, low = true, j = { 1, 0, 3, 12.01 }, ls = 300, nd = { "MXC_5506_6050", "MXC_FAX_03", "MXC_FJ08", "MXC_FM01" }, p = { 5498, 6050, 5613, 6050, 5728, 6050, 5845.5, 6050 } },
		{ n = "CZAxisb", w = 36, l = 2, sp = 45, tr = true, lab = "Lagoon Way", t0 = 16.25, t1 = 18, low = true, s1 = true, j = { 1, 0.25 }, lg = { 133.7, 334.84 }, ls = 300, nd = { "MXC_5506_6050", "MXC_FAX_05", "MXC_FAX_06", "MXC_FAX_07", "MXC_FAX_08", "MXC_FAX_09", "MXC_5020_6050" }, p = { 5498, 6050, 5378.5, 6050, 5323, 6050, 5259, 6050, 5173, 6050, 5139.5, 6050, 5020, 6050 } },
		{ n = "CZIbis1", w = 36, l = 2, sp = 45, lab = "Ibis Way", t0 = 24, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ01", "MXC_FM02" }, p = { 6209.7, 5639.43, 6154.53, 5535.68 } },
		{ n = "CZIbis2", w = 36, l = 2, sp = 45, lab = "Ibis Way", t0 = 16.75, low = true, j = { 1, 0, 3, 12.48 }, ls = 300, nd = { "MXC_FJ11", "MXC_FIbis_03", "MXC_FJ06", "MXC_FM02" }, p = { 5991.39, 5228.86, 6045.38, 5330.4, 6099.37, 5431.94, 6154.53, 5535.68 } },
		{ n = "CZPelican1", w = 36, l = 2, sp = 45, lab = "Pelican Way", t0 = 24.25, low = true, j = { 1, 0.25 }, ls = 300, nd = { "MXC_FJ02", "MXC_FM03" }, p = { 6047.09, 5783.29, 5950.84, 5715.89 } },
		{ n = "CZPelican2", w = 36, l = 2, sp = 45, lab = "Pelican Way", t0 = 16.75, low = true, j = { 1, 0, 3, 12.03 }, ls = 300, nd = { "MXC_FJ13", "MXC_FPelican_03", "MXC_FJ07", "MXC_FM03" }, p = { 5666.19, 5516.57, 5760.39, 5582.54, 5854.59, 5648.5, 5950.84, 5715.89 } },
		{ n = "CZHeron1", w = 36, l = 2, sp = 45, lab = "Heron Way", t0 = 24, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ04", "MXC_FM04" }, p = { 6021.3, 6275.44, 5918.53, 6332.4 } },
		{ n = "CZHeron2", w = 36, l = 2, sp = 45, lab = "Heron Way", t0 = 16.75, low = true, j = { 1, 0, 3, 12.05 }, ls = 300, nd = { "MXC_FJ17", "MXC_FHeron_03", "MXC_FJ09", "MXC_FM04" }, p = { 5614.6, 6500.87, 5715.18, 6445.12, 5815.77, 6389.37, 5918.53, 6332.4 } },
		{ n = "CZEgret1", w = 36, l = 2, sp = 45, lab = "Egret Way", t0 = 24.25, low = true, j = { 1, 0.25 }, ls = 300, nd = { "MXC_FJ05", "MXC_FM05" }, p = { 6141.72, 6416.43, 6069.38, 6509.02 } },
		{ n = "CZEgret2", w = 36, l = 2, sp = 45, lab = "Egret Way", t0 = 16.75, low = true, j = { 1, 0, 3, 12.46 }, ls = 300, nd = { "MXC_FJ19", "MXC_FEgret_03", "MXC_FJ10", "MXC_FM05" }, p = { 5855.43, 6782.85, 5926.24, 6692.23, 5997.04, 6601.61, 6069.38, 6509.02 } },
		{ n = "CZLanea1", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ06", "MXC_FLN_01", "MXC_FLN_02", "MXC_FLN_03", "MXC_FLN_04", "MXC_FM06" }, p = { 6099.37, 5431.94, 6067.47, 5449.98, 6036.56, 5469.67, 6006.73, 5490.96, 5978.05, 5513.77, 5964.32, 5525.91 } },
		{ n = "CZLanea2", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ07", "MXC_FLN_09", "MXC_FLN_08", "MXC_FLN_07", "MXC_FLN_06", "MXC_FM06" }, p = { 5854.59, 5648.5, 5876.39, 5619.04, 5899.7, 5590.76, 5924.46, 5563.74, 5950.6, 5538.05, 5964.32, 5525.91 } },
		{ n = "CZLaneb1", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ07", "MXC_FLN_11", "MXC_FLN_12", "MXC_FLN_13", "MXC_FLN_14", "MXC_FLN_15", "MXC_FM07" }, p = { 5854.59, 5648.5, 5833.19, 5680.94, 5813.62, 5714.53, 5795.95, 5749.14, 5780.23, 5784.69, 5766.5, 5821.05, 5760.66, 5839.59 } },
		{ n = "CZLaneb2", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ08", "MXC_FLN_21", "MXC_FLN_20", "MXC_FLN_19", "MXC_FLN_18", "MXC_FLN_17", "MXC_FM07" }, p = { 5728, 6050, 5729.08, 6011.15, 5732.31, 5972.41, 5737.69, 5933.92, 5745.2, 5895.78, 5754.81, 5858.12, 5760.66, 5839.59 } },
		{ n = "CZLanec1", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ08", "MXC_FLN_23", "MXC_FLN_24", "MXC_FLN_25", "MXC_FLN_26", "MXC_FM08" }, p = { 5728, 6050, 5729.11, 6089.35, 5732.42, 6128.57, 5737.94, 6167.54, 5745.64, 6206.14, 5750.56, 6225.2 } },
		{ n = "CZLanec2", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ09", "MXC_FLN_31", "MXC_FLN_30", "MXC_FLN_29", "MXC_FLN_28", "MXC_FM08" }, p = { 5815.77, 6389.37, 5797.66, 6354.42, 5781.54, 6318.51, 5767.47, 6281.74, 5755.49, 6244.25, 5750.56, 6225.2 } },
		{ n = "CZLaned1", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.25, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ09", "MXC_FLN_33", "MXC_FLN_34", "MXC_FLN_35", "MXC_FM09" }, p = { 5815.77, 6389.37, 5833.56, 6419.65, 5852.85, 6449, 5873.58, 6477.34, 5895.72, 6504.61 } },
		{ n = "CZLaned2", w = 24, l = 2, sp = 30, lab = "Pearl Lane", t0 = 16.5, low = true, j = { 1, 0.25 }, ls = 300, nd = { "MXC_FJ10", "MXC_FLN_39", "MXC_FLN_38", "MXC_FLN_37", "MXC_FM09" }, p = { 5997.04, 6601.61, 5969.91, 6579.3, 5943.94, 6555.65, 5919.19, 6530.74, 5895.72, 6504.61 } },
		{ n = "CZMarlin", w = 36, l = 2, sp = 45, lab = "Marlin Way", t0 = 16.25, t1 = 18, low = true, s1 = true, j = { 1, 0.25 }, lg = { 133.72, 334.76 }, ls = 300, nd = { "MXC_FJ14", "MXC_FMarlin_01", "MXC_FMarlin_02", "MXC_FMarlin_03", "MXC_FMarlin_04", "MXC_FMarlin_05", "MXC_FMarlin_06", "MXC_FMarlin_07", "MXC_FMarlin_08", "MXC_FMarlin_09", "MXC_FMarlin_10", "MXC_FMarlin_11", "MXC_5020_5585" }, p = { 5554.05, 5732.01, 5435.93, 5689.04, 5389.6, 5672.18, 5317.81, 5646.06, 5248.64, 5620.89, 5199.69, 5603.08, 5183.13, 5597.6, 5166.28, 5593.08, 5149.2, 5589.55, 5131.94, 5587.03, 5114.56, 5585.51, 5097.12, 5585, 5020, 5585 } },
		{ n = "CZTarpon1", w = 36, l = 2, sp = 45, lab = "Tarpon Way", t0 = 16.25, low = true, j = { 1, 0.25 }, lg = { 133.72, 334.75 }, ls = 300, nd = { "MXC_FJ16", "MXC_FTarpon_01", "MXC_FTarpon_02", "MXC_FTarpon_03", "MXC_FTarpon_04", "MXC_FTarpon_05", "MXC_FTarpon_06", "MXC_FTarpon_07", "MXC_FTarpon_08", "MXC_FM10" }, p = { 5512.57, 6213.97, 5393.79, 6235.25, 5340.31, 6244.83, 5275.02, 6256.52, 5192.66, 6271.28, 5156.24, 6277.8, 5138.71, 6280.41, 5121.06, 6281.98, 5103.34, 6282.5, 5085.76, 6282.5 } },
		{ n = "CZTarpon2", w = 36, l = 2, sp = 45, lab = "Tarpon Way", t0 = 16.75, low = true, j = { 1, 0.5 }, ls = 300, nd = { "MXC_FJ20", "MXC_FM10" }, p = { 4990, 6282.5, 5085.76, 6282.5 } },
		{ n = "CZSandpiper", w = 36, l = 2, sp = 45, lab = "Sandpiper Way", t0 = 16.25, t1 = -18, low = true, j = { 1, 0.25, 10, 18 }, ls = 300, nd = { "MXC_FJ12", "MXC_FSandpiper_01", "MXC_FSandpiper_02", "MXC_FSandpiper_03", "MXC_FSandpiper_04", "MXC_FSandpiper_05", "MXC_FSandpiper_06", "MXC_FSandpiper_07", "MXC_FSandpiper_08", "MXC_5506_5120" }, p = { 5715.58, 5452.21, 5632.22, 5382.26, 5548.87, 5312.32, 5536.36, 5300.17, 5525.74, 5286.33, 5517.24, 5271.11, 5511.04, 5254.81, 5507.27, 5237.79, 5506, 5220.39, 5506, 5120 } },
		{ n = "CZPlover", w = 36, l = 2, sp = 45, lab = "Plover Way", t0 = 16.25, t1 = -18, low = true, j = { 1, 0.25, 10, 18 }, ls = 300, nd = { "MXC_FJ18", "MXC_FPlover_01", "MXC_FPlover_02", "MXC_FPlover_03", "MXC_FPlover_04", "MXC_FPlover_05", "MXC_FPlover_06", "MXC_FPlover_07", "MXC_FPlover_08", "MXC_5506_6980" }, p = { 5715.58, 6647.79, 5632.22, 6717.74, 5548.87, 6787.68, 5536.36, 6799.83, 5525.74, 6813.67, 5517.24, 6828.89, 5511.04, 6845.19, 5507.27, 6862.21, 5506, 6879.61, 5506, 6980 } },
	}
	Z3.chains, Z3.names = {}, {}
	for _, c in CH do
		local pts = {}
		for i = 1, #c.p, 2 do table.insert(pts, V3(c.p[i], 0, c.p[i + 1])) end
		assert(#pts == #c.nd, "Z3b: " .. c.n .. ": points and nodes differ")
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
	-- the district's junctions: name, x, z, kind (cross | tee), the street that runs through, lit
	Z3.junctions = {
		{ "MXC_FJ01", 6209.7, 5639.43, "tee", "Spine", false },
		{ "MXC_FJ02", 6047.09, 5783.29, "tee", "Spine", false },
		{ "MXC_5992_6050", 5963, 6050, "tee", "Spine", true },
		{ "MXC_FJ04", 6021.3, 6275.44, "tee", "Spine", false },
		{ "MXC_FJ05", 6141.72, 6416.43, "tee", "Spine", false },
		{ "MXC_FJ06", 6099.37, 5431.94, "tee", "Ibis", false },
		{ "MXC_FJ07", 5854.59, 5648.5, "cross", "Pelican", false },
		{ "MXC_FJ08", 5728, 6050, "cross", "Axis", false },
		{ "MXC_FJ09", 5815.77, 6389.37, "cross", "Heron", false },
		{ "MXC_FJ10", 5997.04, 6601.61, "tee", "Egret", false },
		{ "MXC_FJ11", 5991.39, 5228.86, "tee", "Outer", false },
		{ "MXC_FJ12", 5715.58, 5452.21, "tee", "Outer", false },
		{ "MXC_FJ13", 5666.19, 5516.57, "tee", "Outer", false },
		{ "MXC_FJ14", 5554.05, 5732.01, "tee", "Outer", false },
		{ "MXC_5506_6050", 5498, 6050, "cross", "Outer", true },
		{ "MXC_FJ16", 5512.57, 6213.97, "tee", "Outer", false },
		{ "MXC_FJ17", 5614.6, 6500.87, "tee", "Outer", false },
		{ "MXC_FJ18", 5715.58, 6647.79, "tee", "Outer", false },
		{ "MXC_FJ19", 5855.43, 6782.85, "tee", "Outer", false },
		{ "MXC_FJ20", 4990, 6282.5, "tee", "Beach", false },
	}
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
	-- 5. THE GROUND (W.height asks this first): the lagoon; then the district's paved ground (under its walks, pavings,
	-- pools, the square's paths, plaza and bandshell, and its buildings: Pavement, so no grass blade shows through a part);
	-- its lawns (Grass) and the lido (Sand). nil = the layout's own rule.
	Z3.ground_polys = {
		Pavement = {
			{ 6447.96, 5561.77, 6374.37, 5558.77, 6364.8, 5548.49, 6438, 5551.42 },
			{ 6368.71, 5562.56, 6338.52, 5567.21, 6335.97, 5553.44, 6367.3, 5548.62 },
			{ 6338.52, 5567.21, 6309.21, 5573.57, 6305.82, 5559.98, 6335.97, 5553.44 },
			{ 6309.21, 5573.57, 6280.35, 5581.71, 6276.14, 5568.36, 6305.82, 5559.98 },
			{ 6280.35, 5581.71, 6252.04, 5591.6, 6247.02, 5578.52, 6276.14, 5568.36 },
			{ 6252.04, 5591.6, 6224.38, 5603.2, 6218.57, 5590.45, 6247.02, 5578.52 },
			{ 6224.38, 5603.2, 6213.64, 5608.5, 6217.83, 5590.82, 6218.57, 5590.45 },
			{ 6213.64, 5608.5, 6170.43, 5527.23, 6181.02, 5521.6, 6217.83, 5590.82 },
			{ 6170.43, 5527.23, 6115.26, 5423.49, 6125.86, 5417.85, 6181.02, 5521.6 },
			{ 6115.26, 5423.49, 6015.92, 5236.66, 6032.28, 5241.86, 6125.86, 5417.85 },
			{ 6015.92, 5236.66, 6036.03, 5226.54, 6041.19, 5237.37, 6032.28, 5241.86 },
			{ 6036.03, 5226.54, 6072.99, 5209.94, 6077.66, 5221, 6041.19, 5237.37 },
			{ 6072.99, 5209.94, 6110.65, 5195, 6114.82, 5206.25, 6077.66, 5221 },
			{ 6110.65, 5195, 6148.93, 5181.75, 6152.6, 5193.18, 6114.82, 5206.25 },
			{ 6148.93, 5181.75, 6187.77, 5170.21, 6190.93, 5181.79, 6152.6, 5193.18 },
			{ 6187.77, 5170.21, 6227.08, 5160.41, 6229.72, 5172.12, 6190.93, 5181.79 },
			{ 6227.08, 5160.41, 6266.78, 5152.37, 6268.91, 5164.18, 6229.72, 5172.12 },
			{ 6266.78, 5152.37, 6306.81, 5146.09, 6308.4, 5157.99, 6268.91, 5164.18 },
			{ 6306.81, 5146.09, 6347.07, 5141.6, 6348.14, 5153.56, 6308.4, 5157.99 },
			{ 6347.07, 5141.6, 6387.39, 5138.91, 6387.85, 5150.91, 6348.14, 5153.56 },
			{ 6387.39, 5138.91, 6452, 5138.26, 6438, 5150.4, 6387.85, 5150.91 },
			{ 6452, 5138.26, 6452, 5565.97, 6438, 5551.42, 6438, 5150.4 },
			{ 6221.89, 5662.4, 6245.95, 5650.54, 6251.76, 5663.28, 6228.46, 5674.77 },
			{ 6245.95, 5650.54, 6270.68, 5640.17, 6275.7, 5653.25, 6251.76, 5663.28 },
			{ 6270.68, 5640.17, 6295.99, 5631.33, 6300.21, 5644.69, 6275.7, 5653.25 },
			{ 6295.99, 5631.33, 6321.8, 5624.05, 6325.19, 5637.64, 6300.21, 5644.69 },
			{ 6321.8, 5624.05, 6348, 5618.36, 6350.55, 5632.14, 6325.19, 5637.64 },
			{ 6348, 5618.36, 6373.11, 5614.5, 6374.07, 5628.52, 6350.55, 5632.14 },
			{ 6373.41, 5618.81, 6402.15, 5612.05, 6403.09, 5621.67, 6374.07, 5628.52 },
			{ 6402.26, 5613.17, 6448.27, 5608.59, 6438, 5619.51, 6403.09, 5621.67 },
			{ 6452, 5604.63, 6452, 6050, 6438, 6050, 6438, 5619.51 },
			{ 6452, 6050, 6452, 6495.37, 6438, 6480.49, 6438, 6050 },
			{ 6448.27, 6491.41, 6402.26, 6486.83, 6403.09, 6478.33, 6438, 6480.49 },
			{ 6402.15, 6487.95, 6373.41, 6481.19, 6374.07, 6471.48, 6403.09, 6478.33 },
			{ 6373.11, 6485.5, 6348, 6481.64, 6350.55, 6467.86, 6374.07, 6471.48 },
			{ 6348, 6481.64, 6321.8, 6475.95, 6325.19, 6462.36, 6350.55, 6467.86 },
			{ 6321.8, 6475.95, 6295.99, 6468.67, 6300.21, 6455.31, 6325.19, 6462.36 },
			{ 6295.99, 6468.67, 6270.68, 6459.83, 6275.7, 6446.75, 6300.21, 6455.31 },
			{ 6270.68, 6459.83, 6245.95, 6449.46, 6251.76, 6436.72, 6275.7, 6446.75 },
			{ 6245.95, 6449.46, 6221.89, 6437.59, 6228.46, 6425.22, 6251.76, 6436.72 },
			{ 6221.89, 6437.59, 6199.72, 6424.97, 6207, 6413, 6228.46, 6425.22 },
			{ 6199.72, 6424.97, 6178.3, 6411.06, 6186.27, 6399.54, 6207, 6413 },
			{ 6178.3, 6411.06, 6157.73, 6395.92, 6166.35, 6384.89, 6186.27, 6399.54 },
			{ 6157.73, 6395.92, 6138.35, 6379.87, 6147.59, 6369.34, 6166.35, 6384.89 },
			{ 6138.35, 6379.87, 6119.92, 6362.73, 6129.75, 6352.75, 6147.59, 6369.34 },
			{ 6119.92, 6362.73, 6102.5, 6344.55, 6112.89, 6335.16, 6129.75, 6352.75 },
			{ 6102.5, 6344.55, 6086.15, 6325.41, 6097.06, 6316.63, 6112.89, 6335.16 },
			{ 6086.15, 6325.41, 6070.93, 6305.37, 6082.32, 6297.22, 6097.06, 6316.63 },
			{ 6070.93, 6305.37, 6056.88, 6284.48, 6068.72, 6277, 6082.32, 6297.22 },
			{ 6056.88, 6284.48, 6044.07, 6262.86, 6056.33, 6256.09, 6068.72, 6277 },
			{ 6044.07, 6262.86, 6031.37, 6238.12, 6044.02, 6232.12, 6056.33, 6256.09 },
			{ 6031.37, 6238.12, 6020.26, 6212.67, 6033.27, 6207.48, 6044.02, 6232.12 },
			{ 6020.26, 6212.67, 6010.8, 6186.56, 6024.11, 6182.21, 6033.27, 6207.48 },
			{ 6010.8, 6186.56, 6003, 6159.91, 6016.56, 6156.41, 6024.11, 6182.21 },
			{ 6003, 6159.91, 5996.9, 6132.82, 6010.65, 6130.18, 6016.56, 6156.41 },
			{ 5996.9, 6132.82, 5992.52, 6105.4, 6006.42, 6103.63, 6010.65, 6130.18 },
			{ 5992.52, 6105.4, 5989.89, 6077.76, 6003.87, 6076.87, 6006.42, 6103.63 },
			{ 5989.89, 6077.76, 5989.01, 6049.99, 6003.02, 6049.98, 6003.87, 6076.87 },
			{ 5989.01, 6049.99, 5989.83, 6023.2, 6003.81, 6024.06, 6003.02, 6049.98 },
			{ 5989.83, 6023.2, 5992.28, 5996.5, 6006.19, 5998.21, 6003.81, 6024.06 },
			{ 5992.28, 5996.5, 5996.36, 5970, 6010.14, 5972.55, 6006.19, 5998.21 },
			{ 5996.36, 5970, 6002.05, 5943.8, 6015.64, 5947.19, 6010.14, 5972.55 },
			{ 6002.05, 5943.8, 6009.33, 5917.99, 6022.69, 5922.21, 6015.64, 5947.19 },
			{ 6009.33, 5917.99, 6018.17, 5892.68, 6031.25, 5897.7, 6022.69, 5922.21 },
			{ 6018.17, 5892.68, 6028.54, 5867.95, 6041.28, 5873.76, 6031.25, 5897.7 },
			{ 6028.54, 5867.95, 6040.4, 5843.91, 6052.76, 5850.48, 6041.28, 5873.76 },
			{ 6040.4, 5843.91, 6053.7, 5820.63, 6065.64, 5827.95, 6052.76, 5850.48 },
			{ 6053.7, 5820.63, 6068.41, 5798.2, 6079.89, 5806.22, 6065.64, 5827.95 },
			{ 6068.41, 5798.2, 6083.85, 5777.47, 6094.83, 5786.17, 6079.89, 5806.22 },
			{ 6083.85, 5777.47, 6100.49, 5757.69, 6110.94, 5767.01, 6094.83, 5786.17 },
			{ 6100.49, 5757.69, 6118.27, 5738.91, 6128.15, 5748.84, 6110.94, 5767.01 },
			{ 6118.27, 5738.91, 6137.12, 5721.22, 6146.4, 5731.71, 6128.15, 5748.84 },
			{ 6137.12, 5721.22, 6156.98, 5704.66, 6165.62, 5715.68, 6146.4, 5731.71 },
			{ 6156.98, 5704.66, 6177.78, 5689.31, 6185.76, 5700.81, 6165.62, 5715.68 },
			{ 6177.78, 5689.31, 6199.45, 5675.2, 6206.74, 5687.16, 6185.76, 5700.81 },
			{ 6199.45, 5675.2, 6221.89, 5662.4, 6228.46, 5674.77, 6206.74, 5687.16 },
			{ 6172.36, 5630.79, 6148.13, 5646.56, 6140.14, 5635.05, 6165.07, 5618.83 },
			{ 6148.13, 5646.56, 6124.86, 5663.74, 6116.21, 5652.72, 6140.14, 5635.05 },
			{ 6124.86, 5663.74, 6102.65, 5682.25, 6093.37, 5671.76, 6116.21, 5652.72 },
			{ 6102.65, 5682.25, 6081.56, 5702.05, 6071.68, 5692.12, 6093.37, 5671.76 },
			{ 6081.56, 5702.05, 6061.68, 5723.04, 6051.23, 5713.72, 6071.68, 5692.12 },
			{ 6061.68, 5723.04, 6043.06, 5745.18, 6032.08, 5736.48, 6051.23, 5713.72 },
			{ 6036.55, 5753.93, 5961.17, 5701.15, 5968.05, 5691.32, 6032.25, 5736.27 },
			{ 5961.17, 5701.15, 5875.14, 5640.91, 5888.83, 5635.85, 5968.05, 5691.32 },
			{ 5875.14, 5640.91, 5885.85, 5626.43, 5892.16, 5631.35, 5888.83, 5635.85 },
			{ 5885.85, 5626.43, 5908.76, 5598.63, 5914.8, 5603.88, 5892.16, 5631.35 },
			{ 5908.76, 5598.63, 5933.1, 5572.08, 5938.85, 5577.64, 5914.8, 5603.88 },
			{ 5933.1, 5572.08, 5958.79, 5546.83, 5964.25, 5552.68, 5938.85, 5577.64 },
			{ 5958.79, 5546.83, 5972.28, 5534.9, 5977.58, 5540.89, 5964.25, 5552.68 },
			{ 5972.28, 5534.9, 5985.76, 5522.96, 5990.91, 5529.1, 5977.58, 5540.89 },
			{ 5985.76, 5522.96, 6013.95, 5500.54, 6018.77, 5506.93, 5990.91, 5529.1 },
			{ 6013.95, 5500.54, 6043.28, 5479.63, 6047.75, 5486.26, 6018.77, 5506.93 },
			{ 6043.28, 5479.63, 6073.66, 5460.27, 6077.78, 5467.13, 6047.75, 5486.26 },
			{ 6073.66, 5460.27, 6089.33, 5451.4, 6082.64, 5464.38, 6077.78, 5467.13 },
			{ 6089.33, 5451.4, 6138.64, 5544.13, 6128.04, 5549.77, 6082.64, 5464.38 },
			{ 6138.64, 5544.13, 6181.84, 5625.38, 6164.84, 5618.96, 6128.04, 5549.77 },
			{ 6015.91, 5783.43, 6009.34, 5793.45, 5997.4, 5786.13, 5997.86, 5785.43 },
			{ 6009.34, 5793.45, 5994.46, 5819.48, 5982.09, 5812.91, 5997.4, 5786.13 },
			{ 5994.46, 5819.48, 5981.2, 5846.38, 5968.45, 5840.57, 5982.09, 5812.91 },
			{ 5981.2, 5846.38, 5969.6, 5874.04, 5956.52, 5869.02, 5968.45, 5840.57 },
			{ 5969.6, 5874.04, 5959.71, 5902.35, 5946.36, 5898.14, 5956.52, 5869.02 },
			{ 5959.71, 5902.35, 5951.57, 5931.21, 5937.98, 5927.82, 5946.36, 5898.14 },
			{ 5951.57, 5931.21, 5945.21, 5960.52, 5931.44, 5957.97, 5937.98, 5927.82 },
			{ 5945.21, 5960.52, 5940.65, 5990.16, 5926.75, 5988.45, 5931.44, 5957.97 },
			{ 5940.65, 5990.16, 5937.9, 6020.02, 5923.92, 6019.17, 5926.75, 5988.45 },
			{ 5937.9, 6020.02, 5937.54, 6032, 5923.9, 6020, 5923.92, 6019.17 },
			{ 5937.54, 6032, 5845.5, 6032, 5845.5, 6020, 5923.9, 6020 },
			{ 5845.5, 6032, 5740.5, 6032, 5748.84, 6020, 5845.5, 6020 },
			{ 5740.5, 6032, 5741.07, 6011.81, 5749.06, 6012.26, 5748.84, 6020 },
			{ 5741.07, 6011.81, 5744.24, 5973.74, 5752.2, 5974.63, 5749.06, 6012.26 },
			{ 5744.24, 5973.74, 5749.53, 5935.91, 5757.42, 5937.24, 5752.2, 5974.63 },
			{ 5749.53, 5935.91, 5756.91, 5898.43, 5764.72, 5900.19, 5757.42, 5937.24 },
			{ 5756.91, 5898.43, 5766.36, 5861.41, 5774.05, 5863.61, 5764.72, 5900.19 },
			{ 5766.36, 5861.41, 5772.1, 5843.2, 5779.73, 5845.6, 5774.05, 5863.61 },
			{ 5772.1, 5843.2, 5777.84, 5824.98, 5785.41, 5827.6, 5779.73, 5845.6 },
			{ 5777.84, 5824.98, 5791.34, 5789.24, 5798.74, 5792.27, 5785.41, 5827.6 },
			{ 5791.34, 5789.24, 5806.79, 5754.3, 5814.02, 5757.74, 5798.74, 5792.27 },
			{ 5806.79, 5754.3, 5824.16, 5720.28, 5831.19, 5724.11, 5814.02, 5757.74 },
			{ 5824.16, 5720.28, 5843.39, 5687.27, 5850.19, 5691.49, 5831.19, 5724.11 },
			{ 5843.39, 5687.27, 5854.51, 5670.41, 5854.46, 5685.02, 5850.19, 5691.49 },
			{ 5854.51, 5670.41, 5940.52, 5730.64, 5933.64, 5740.47, 5854.46, 5685.02 },
			{ 5940.52, 5730.64, 6015.91, 5783.43, 5997.86, 5785.43, 5933.64, 5740.47 },
			{ 5937.56, 6068, 5937.97, 6081.04, 5923.99, 6081.93, 5923.93, 6080 },
			{ 5937.97, 6081.04, 5940.91, 6111.97, 5927.02, 6113.73, 5923.99, 6081.93 },
			{ 5940.91, 6111.97, 5945.81, 6142.64, 5932.05, 6145.28, 5927.02, 6113.73 },
			{ 5945.81, 6142.64, 5952.63, 6172.94, 5939.07, 6176.45, 5932.05, 6145.28 },
			{ 5952.63, 6172.94, 5961.35, 6202.75, 5948.04, 6207.11, 5939.07, 6176.45 },
			{ 5961.35, 6202.75, 5971.94, 6231.95, 5958.93, 6237.14, 5948.04, 6207.11 },
			{ 5971.94, 6231.95, 5984.36, 6260.42, 5971.7, 6266.42, 5958.93, 6237.14 },
			{ 5984.36, 6260.42, 5990.32, 6272.03, 5972.59, 6268.14, 5971.7, 6266.42 },
			{ 5990.32, 6272.03, 5909.81, 6316.66, 5903.99, 6306.16, 5972.59, 6268.14 },
			{ 5909.81, 6316.66, 5817.98, 6367.56, 5819.46, 6353.02, 5903.99, 6306.16 },
			{ 5817.98, 6367.56, 5808.47, 6349.2, 5815.68, 6345.72, 5819.46, 6353.02 },
			{ 5808.47, 6349.2, 5792.63, 6313.9, 5800.02, 6310.83, 5815.68, 6345.72 },
			{ 5792.63, 6313.9, 5778.8, 6277.77, 5786.35, 6275.12, 5800.02, 6310.83 },
			{ 5778.8, 6277.77, 5767.03, 6240.92, 5774.71, 6238.7, 5786.35, 6275.12 },
			{ 5767.03, 6240.92, 5762.18, 6222.19, 5769.93, 6220.19, 5774.71, 6238.7 },
			{ 5762.18, 6222.19, 5757.34, 6203.46, 5765.14, 6201.68, 5769.93, 6220.19 },
			{ 5757.34, 6203.46, 5749.77, 6165.53, 5757.66, 6164.18, 5765.14, 6201.68 },
			{ 5749.77, 6165.53, 5744.35, 6127.22, 5752.3, 6126.32, 5757.66, 6164.18 },
			{ 5744.35, 6127.22, 5741.09, 6088.67, 5749.08, 6088.22, 5752.3, 6126.32 },
			{ 5741.09, 6088.67, 5740.51, 6068, 5748.85, 6080, 5749.08, 6088.22 },
			{ 5740.51, 6068, 5845.5, 6068, 5845.5, 6080, 5748.85, 6080 },
			{ 5845.5, 6068, 5937.56, 6068, 5923.93, 6080, 5845.5, 6080 },
			{ 6012.9, 6312.27, 6028.62, 6335.63, 6017.22, 6343.78, 6001.06, 6319.75 },
			{ 6028.62, 6335.63, 6045.64, 6358.05, 6034.74, 6366.84, 6017.22, 6343.78 },
			{ 6045.64, 6358.05, 6063.93, 6379.46, 6053.54, 6388.86, 6034.74, 6366.84 },
			{ 6063.93, 6379.46, 6083.41, 6399.78, 6073.58, 6409.76, 6053.54, 6388.86 },
			{ 6083.41, 6399.78, 6104.02, 6418.96, 6094.78, 6429.48, 6073.58, 6409.76 },
			{ 6111.84, 6425.43, 6055.19, 6497.93, 6045.74, 6490.55, 6093.97, 6428.81 },
			{ 6055.19, 6497.93, 5990.52, 6580.71, 5986.18, 6566.78, 6045.74, 6490.55 },
			{ 5990.52, 6580.71, 5977.77, 6570.22, 5983, 6564.17, 5986.18, 6566.78 },
			{ 5977.77, 6570.22, 5952.24, 6546.98, 5957.78, 6541.2, 5983, 6564.17 },
			{ 5952.24, 6546.98, 5927.91, 6522.5, 5933.73, 6517, 5957.78, 6541.2 },
			{ 5927.91, 6522.5, 5904.84, 6496.82, 5910.93, 6491.62, 5933.73, 6517 },
			{ 5904.84, 6496.82, 5883.09, 6470.02, 5889.43, 6465.13, 5910.93, 6491.62 },
			{ 5883.09, 6470.02, 5862.71, 6442.16, 5869.29, 6437.59, 5889.43, 6465.13 },
			{ 5862.71, 6442.16, 5843.75, 6413.31, 5850.55, 6409.08, 5869.29, 6437.59 },
			{ 5843.75, 6413.31, 5835.39, 6399.07, 5848.47, 6405.54, 5850.55, 6409.08 },
			{ 5835.39, 6399.07, 5927.26, 6348.14, 5933.08, 6358.64, 5848.47, 6405.54 },
			{ 5927.26, 6348.14, 6007.73, 6303.54, 6001.6, 6320.66, 5933.08, 6358.64 },
			{ 6148.71, 6453.84, 6172.67, 6469.4, 6165.38, 6481.36, 6140.75, 6465.36 },
			{ 6172.67, 6469.4, 6197.5, 6483.55, 6190.93, 6495.92, 6165.38, 6481.36 },
			{ 6197.5, 6483.55, 6224.38, 6496.8, 6218.57, 6509.55, 6190.93, 6495.92 },
			{ 6224.38, 6496.8, 6252.04, 6508.4, 6247.02, 6521.48, 6218.57, 6509.55 },
			{ 6252.04, 6508.4, 6280.35, 6518.29, 6276.14, 6531.64, 6247.02, 6521.48 },
			{ 6280.35, 6518.29, 6309.21, 6526.43, 6305.82, 6540.02, 6276.14, 6531.64 },
			{ 6309.21, 6526.43, 6338.52, 6532.79, 6335.97, 6546.56, 6305.82, 6540.02 },
			{ 6338.52, 6532.79, 6368.71, 6537.44, 6367.3, 6551.38, 6335.97, 6546.56 },
			{ 6374.37, 6541.23, 6447.96, 6538.23, 6438, 6548.58, 6364.8, 6551.51 },
			{ 6452, 6534.03, 6452, 6961.74, 6438, 6949.6, 6438, 6548.58 },
			{ 6452, 6961.74, 6387.58, 6961.1, 6388.04, 6949.1, 6438, 6949.6 },
			{ 6387.58, 6961.1, 6347.46, 6958.43, 6348.52, 6946.48, 6388.04, 6949.1 },
			{ 6347.46, 6958.43, 6307.38, 6953.98, 6308.97, 6942.09, 6348.52, 6946.48 },
			{ 6307.38, 6953.98, 6267.54, 6947.77, 6269.66, 6935.95, 6308.97, 6942.09 },
			{ 6267.54, 6947.77, 6228.02, 6939.8, 6230.65, 6928.09, 6269.66, 6935.95 },
			{ 6228.02, 6939.8, 6188.88, 6930.09, 6192.03, 6918.51, 6230.65, 6928.09 },
			{ 6188.88, 6930.09, 6150.22, 6918.66, 6153.87, 6907.23, 6192.03, 6918.51 },
			{ 6150.22, 6918.66, 6112.09, 6905.53, 6116.25, 6894.27, 6153.87, 6907.23 },
			{ 6112.09, 6905.53, 6074.59, 6890.74, 6079.24, 6879.67, 6116.25, 6894.27 },
			{ 6074.59, 6890.74, 6037.77, 6874.29, 6042.91, 6863.44, 6079.24, 6879.67 },
			{ 6037.77, 6874.29, 6001.72, 6856.24, 6007.33, 6845.63, 6042.91, 6863.44 },
			{ 6001.72, 6856.24, 5966.5, 6836.61, 5972.57, 6826.26, 6007.33, 6845.63 },
			{ 5966.5, 6836.61, 5932.18, 6815.44, 5938.71, 6805.37, 5972.57, 6826.26 },
			{ 5932.18, 6815.44, 5898.83, 6792.78, 5905.8, 6783, 5938.71, 6805.37 },
			{ 5898.83, 6792.78, 5880.95, 6779.43, 5897.96, 6777.15, 5905.8, 6783 },
			{ 5880.95, 6779.43, 6011.22, 6612.69, 6020.68, 6620.08, 5897.96, 6777.15 },
			{ 6011.22, 6612.69, 6083.56, 6520.1, 6093.02, 6527.49, 6020.68, 6620.08 },
			{ 6083.56, 6520.1, 6140.21, 6447.59, 6141.26, 6465.74, 6093.02, 6527.49 },
			{ 6452, 5102.26, 6386.01, 5102.92, 6385.55, 5090.93, 6452, 5090.26 },
			{ 6386.01, 5102.92, 6343.88, 5105.74, 6342.81, 5093.78, 6385.55, 5090.93 },
			{ 6343.88, 5105.74, 6302.02, 5110.4, 6300.43, 5098.51, 6342.81, 5093.78 },
			{ 6302.02, 5110.4, 6260.42, 5116.92, 6258.3, 5105.11, 6300.43, 5098.51 },
			{ 6260.42, 5116.92, 6219.14, 5125.29, 6216.5, 5113.58, 6258.3, 5105.11 },
			{ 6219.14, 5125.29, 6178.28, 5135.48, 6175.12, 5123.9, 6216.5, 5113.58 },
			{ 6178.28, 5135.48, 6137.91, 5147.47, 6134.24, 5136.04, 6175.12, 5123.9 },
			{ 6137.91, 5147.47, 6098.12, 5161.24, 6093.94, 5149.99, 6134.24, 5136.04 },
			{ 6098.12, 5161.24, 6058.97, 5176.77, 6054.3, 5165.71, 6093.94, 5149.99 },
			{ 6058.97, 5176.77, 6020.55, 5194.02, 6015.39, 5183.18, 6054.3, 5165.71 },
			{ 6020.55, 5194.02, 5982.95, 5212.96, 5977.32, 5202.36, 6015.39, 5183.18 },
			{ 5982.95, 5212.96, 5947.64, 5232.71, 5941.56, 5222.36, 5977.32, 5202.36 },
			{ 5947.64, 5232.71, 5913.22, 5253.94, 5906.71, 5243.86, 5941.56, 5222.36 },
			{ 5913.22, 5253.94, 5879.74, 5276.62, 5872.8, 5266.83, 5906.71, 5243.86 },
			{ 5879.74, 5276.62, 5847.25, 5300.7, 5839.9, 5291.22, 5872.8, 5266.83 },
			{ 5847.25, 5300.7, 5815.82, 5326.16, 5808.07, 5316.99, 5839.9, 5291.22 },
			{ 5815.82, 5326.16, 5785.51, 5352.92, 5777.37, 5344.1, 5808.07, 5316.99 },
			{ 5785.51, 5352.92, 5756.36, 5380.96, 5747.86, 5372.49, 5777.37, 5344.1 },
			{ 5756.36, 5380.96, 5728.44, 5410.22, 5719.58, 5402.12, 5747.86, 5372.49 },
			{ 5728.44, 5410.22, 5713.65, 5427.09, 5712.37, 5410.35, 5719.58, 5402.12 },
			{ 5713.65, 5427.09, 5560.94, 5298.95, 5568.99, 5290.04, 5712.37, 5410.35 },
			{ 5560.94, 5298.95, 5549.84, 5288.17, 5558.83, 5280.17, 5568.99, 5290.04 },
			{ 5549.84, 5288.17, 5540.82, 5276.42, 5550.87, 5269.81, 5558.83, 5280.17 },
			{ 5540.82, 5276.42, 5533.6, 5263.48, 5544.5, 5258.4, 5550.87, 5269.81 },
			{ 5533.6, 5263.48, 5528.33, 5249.63, 5539.86, 5246.18, 5544.5, 5258.4 },
			{ 5528.33, 5249.63, 5525.12, 5235.17, 5537.03, 5233.43, 5539.86, 5246.18 },
			{ 5525.12, 5235.17, 5524, 5219.74, 5536, 5219.3, 5537.03, 5233.43 },
			{ 5524, 5219.74, 5524, 5120, 5530, 5120, 5536, 5219.3 },
			{ 5729.37, 5463.78, 5755.01, 5434.52, 5763.87, 5442.62, 5738.57, 5471.49 },
			{ 5755.01, 5434.52, 5781.87, 5406.37, 5790.38, 5414.84, 5763.87, 5442.62 },
			{ 5781.87, 5406.37, 5809.91, 5379.4, 5818.05, 5388.23, 5790.38, 5414.84 },
			{ 5809.91, 5379.4, 5839.08, 5353.65, 5846.83, 5362.81, 5818.05, 5388.23 },
			{ 5839.08, 5353.65, 5869.31, 5329.17, 5876.66, 5338.65, 5846.83, 5362.81 },
			{ 5869.31, 5329.17, 5900.56, 5305.99, 5907.5, 5315.78, 5876.66, 5338.65 },
			{ 5900.56, 5305.99, 5932.78, 5284.17, 5939.29, 5294.25, 5907.5, 5315.78 },
			{ 5932.78, 5284.17, 5965.89, 5263.75, 5971.97, 5274.1, 5939.29, 5294.25 },
			{ 5965.89, 5263.75, 5984.13, 5253.54, 5979.29, 5270, 5971.97, 5274.1 },
			{ 5984.13, 5253.54, 6078.06, 5430.2, 6063.86, 5429.05, 5979.29, 5270 },
			{ 6078.06, 5430.2, 6061.29, 5439.69, 6057.17, 5432.83, 6063.86, 5429.05 },
			{ 6061.29, 5439.69, 6029.85, 5459.72, 6025.38, 5453.09, 6057.17, 5432.83 },
			{ 6029.85, 5459.72, 5999.51, 5481.37, 5994.69, 5474.98, 6025.38, 5453.09 },
			{ 5999.51, 5481.37, 5970.33, 5504.57, 5965.19, 5498.44, 5994.69, 5474.98 },
			{ 5970.33, 5504.57, 5956.37, 5516.92, 5951.07, 5510.93, 5965.19, 5498.44 },
			{ 5956.37, 5516.92, 5942.41, 5529.27, 5936.96, 5523.42, 5951.07, 5510.93 },
			{ 5942.41, 5529.27, 5915.83, 5555.4, 5910.07, 5549.84, 5936.96, 5523.42 },
			{ 5915.83, 5555.4, 5890.64, 5582.88, 5884.6, 5577.63, 5910.07, 5549.84 },
			{ 5890.64, 5582.88, 5866.93, 5611.65, 5860.63, 5606.72, 5884.6, 5577.63 },
			{ 5866.93, 5611.65, 5855.47, 5627.14, 5856.06, 5612.9, 5860.63, 5606.72 },
			{ 5855.47, 5627.14, 5691.58, 5512.38, 5708.51, 5509.59, 5856.06, 5612.9 },
			{ 5691.58, 5512.38, 5704.47, 5494.81, 5713.99, 5502.12, 5708.51, 5509.59 },
			{ 5704.47, 5494.81, 5729.37, 5463.78, 5738.57, 5471.49, 5713.99, 5502.12 },
			{ 5690.52, 5454.68, 5675.9, 5472.89, 5666.38, 5465.58, 5673.81, 5456.32 },
			{ 5675.9, 5472.89, 5651.44, 5506.25, 5641.61, 5499.36, 5666.38, 5465.58 },
			{ 5651.44, 5506.25, 5628.45, 5540.65, 5618.33, 5534.2, 5641.61, 5499.36 },
			{ 5628.45, 5540.65, 5606.99, 5576.03, 5596.59, 5570.03, 5618.33, 5534.2 },
			{ 5606.99, 5576.03, 5587.09, 5612.31, 5576.44, 5606.76, 5596.59, 5570.03 },
			{ 5587.09, 5612.31, 5568.79, 5649.42, 5557.91, 5644.35, 5576.44, 5606.76 },
			{ 5568.79, 5649.42, 5552.13, 5687.29, 5541.04, 5682.7, 5557.91, 5644.35 },
			{ 5552.13, 5687.29, 5543.65, 5709.1, 5536.71, 5693.82, 5541.04, 5682.7 },
			{ 5543.65, 5709.1, 5188.29, 5580.32, 5191.73, 5568.8, 5536.71, 5693.82 },
			{ 5188.29, 5580.32, 5152.33, 5571.8, 5154.41, 5559.96, 5191.73, 5568.8 },
			{ 5152.33, 5571.8, 5115.65, 5567.51, 5116.38, 5555.52, 5154.41, 5559.96 },
			{ 5115.65, 5567.51, 5038, 5567.1, 5050, 5555.16, 5116.38, 5555.52 },
			{ 5038, 5567.1, 5038, 5400.47, 5050, 5400.79, 5050, 5555.16 },
			{ 5038, 5400.47, 5039.46, 5372.62, 5051.41, 5373.87, 5050, 5400.79 },
			{ 5039.46, 5372.62, 5043.75, 5345.53, 5055.5, 5348.03, 5051.41, 5373.87 },
			{ 5043.75, 5345.53, 5050.85, 5319.05, 5062.28, 5322.76, 5055.5, 5348.03 },
			{ 5050.85, 5319.05, 5060.67, 5293.45, 5071.65, 5298.33, 5062.28, 5322.76 },
			{ 5060.67, 5293.45, 5073.12, 5269.01, 5083.53, 5275.02, 5071.65, 5298.33 },
			{ 5073.12, 5269.01, 5088.06, 5246.01, 5097.78, 5253.08, 5083.53, 5275.02 },
			{ 5088.06, 5246.01, 5105.31, 5224.7, 5114.24, 5232.74, 5097.78, 5253.08 },
			{ 5105.31, 5224.7, 5124.7, 5205.31, 5132.74, 5214.24, 5114.24, 5232.74 },
			{ 5124.7, 5205.31, 5146.01, 5188.06, 5153.08, 5197.78, 5132.74, 5214.24 },
			{ 5146.01, 5188.06, 5169.01, 5173.12, 5175.02, 5183.53, 5153.08, 5197.78 },
			{ 5169.01, 5173.12, 5193.45, 5160.67, 5198.33, 5171.65, 5175.02, 5183.53 },
			{ 5193.45, 5160.67, 5219.05, 5150.85, 5222.76, 5162.28, 5198.33, 5171.65 },
			{ 5219.05, 5150.85, 5245.53, 5143.75, 5248.03, 5155.5, 5222.76, 5162.28 },
			{ 5245.53, 5143.75, 5272.62, 5139.46, 5273.87, 5151.41, 5248.03, 5155.5 },
			{ 5272.62, 5139.46, 5300.47, 5138, 5300.79, 5150, 5273.87, 5151.41 },
			{ 5300.47, 5138, 5488, 5138, 5476, 5150, 5300.79, 5150 },
			{ 5488, 5138, 5488, 5221.05, 5476, 5221.48, 5476, 5150 },
			{ 5488, 5221.05, 5489.41, 5240.4, 5477.51, 5242.14, 5476, 5221.48 },
			{ 5489.41, 5240.4, 5493.75, 5259.99, 5482.23, 5263.44, 5477.51, 5242.14 },
			{ 5493.75, 5259.99, 5500.89, 5278.73, 5489.98, 5283.82, 5482.23, 5263.44 },
			{ 5500.89, 5278.73, 5510.66, 5296.25, 5500.61, 5302.86, 5489.98, 5283.82 },
			{ 5510.66, 5296.25, 5522.87, 5312.17, 5513.89, 5320.17, 5500.61, 5302.86 },
			{ 5522.87, 5312.17, 5536.79, 5325.69, 5528.75, 5334.6, 5513.89, 5320.17 },
			{ 5536.79, 5325.69, 5690.52, 5454.68, 5673.81, 5456.32, 5528.75, 5334.6 },
			{ 5570.97, 5738.17, 5585.39, 5701.07, 5596.48, 5705.66, 5582.25, 5742.27 },
			{ 5585.39, 5701.07, 5601.42, 5664.63, 5612.3, 5669.7, 5596.48, 5705.66 },
			{ 5601.42, 5664.63, 5619.03, 5628.93, 5629.67, 5634.47, 5612.3, 5669.7 },
			{ 5619.03, 5628.93, 5638.17, 5594.03, 5648.57, 5600.03, 5629.67, 5634.47 },
			{ 5638.17, 5594.03, 5658.82, 5560, 5668.95, 5566.45, 5648.57, 5600.03 },
			{ 5658.82, 5560, 5670.93, 5541.87, 5674.1, 5558.74, 5668.95, 5566.45 },
			{ 5670.93, 5541.87, 5834.85, 5656.64, 5821.68, 5662.07, 5674.1, 5558.74 },
			{ 5834.85, 5656.64, 5822.99, 5674.61, 5816.19, 5670.39, 5821.68, 5662.07 },
			{ 5822.99, 5674.61, 5803.09, 5708.77, 5796.06, 5704.94, 5816.19, 5670.39 },
			{ 5803.09, 5708.77, 5785.11, 5743.98, 5777.89, 5740.54, 5796.06, 5704.94 },
			{ 5785.11, 5743.98, 5769.12, 5780.14, 5761.71, 5777.11, 5777.89, 5740.54 },
			{ 5769.12, 5780.14, 5755.16, 5817.13, 5747.59, 5814.51, 5761.71, 5777.11 },
			{ 5755.16, 5817.13, 5749.21, 5835.98, 5741.58, 5833.57, 5747.59, 5814.51 },
			{ 5749.21, 5835.98, 5743.27, 5854.83, 5735.57, 5852.64, 5741.58, 5833.57 },
			{ 5743.27, 5854.83, 5733.49, 5893.14, 5725.68, 5891.37, 5735.57, 5852.64 },
			{ 5733.49, 5893.14, 5725.85, 5931.93, 5717.96, 5930.6, 5725.68, 5891.37 },
			{ 5725.85, 5931.93, 5720.38, 5971.08, 5712.43, 5970.2, 5717.96, 5930.6 },
			{ 5720.38, 5971.08, 5717.09, 6010.48, 5709.1, 6010.04, 5712.43, 5970.2 },
			{ 5717.09, 6010.48, 5716.5, 6032, 5708.83, 6020, 5709.1, 6010.04 },
			{ 5716.5, 6032, 5516.4, 6032, 5528.66, 6020, 5708.83, 6020 },
			{ 5516.4, 6032, 5516.87, 6010.23, 5528.86, 6010.75, 5528.66, 6020 },
			{ 5516.87, 6010.23, 5519.47, 5970.54, 5531.43, 5971.58, 5528.86, 6010.75 },
			{ 5519.47, 5970.54, 5523.8, 5931, 5535.7, 5932.56, 5531.43, 5971.58 },
			{ 5523.8, 5931, 5529.85, 5891.68, 5541.67, 5893.77, 5535.7, 5932.56 },
			{ 5529.85, 5891.68, 5537.61, 5852.67, 5549.33, 5855.26, 5541.67, 5893.77 },
			{ 5537.61, 5852.67, 5547.06, 5814.03, 5558.66, 5817.13, 5549.33, 5855.26 },
			{ 5547.06, 5814.03, 5558.19, 5775.84, 5569.64, 5779.45, 5558.66, 5817.13 },
			{ 5558.19, 5775.84, 5570.97, 5738.17, 5582.25, 5742.27, 5569.64, 5779.45 },
			{ 5531.34, 5742.93, 5523.85, 5765.01, 5512.4, 5761.41, 5516.2, 5750.21 },
			{ 5523.85, 5765.01, 5512.28, 5804.71, 5500.68, 5801.61, 5512.4, 5761.41 },
			{ 5512.28, 5804.71, 5502.45, 5844.88, 5490.74, 5842.28, 5500.68, 5801.61 },
			{ 5502.45, 5844.88, 5494.39, 5885.43, 5482.57, 5883.35, 5490.74, 5842.28 },
			{ 5494.39, 5885.43, 5488.1, 5926.3, 5476.2, 5924.73, 5482.57, 5883.35 },
			{ 5488.1, 5926.3, 5483.6, 5967.4, 5471.64, 5966.36, 5476.2, 5924.73 },
			{ 5483.6, 5967.4, 5480.9, 6008.66, 5468.91, 6008.14, 5471.64, 5966.36 },
			{ 5480.9, 6008.66, 5480.39, 6032, 5468.65, 6020, 5468.91, 6008.14 },
			{ 5480.39, 6032, 5038, 6032, 5050, 6020, 5468.65, 6020 },
			{ 5038, 6032, 5038, 5603.1, 5050, 5615.16, 5050, 6020 },
			{ 5038, 5603.1, 5113.46, 5603.5, 5112.73, 5615.5, 5050, 5615.16 },
			{ 5113.46, 5603.5, 5146.07, 5607.31, 5143.98, 5619.15, 5112.73, 5615.5 },
			{ 5146.07, 5607.31, 5177.98, 5614.87, 5174.54, 5626.39, 5143.98, 5619.15 },
			{ 5177.98, 5614.87, 5531.34, 5742.93, 5516.2, 5750.21, 5174.54, 5626.39 },
			{ 5480.39, 6068, 5480.93, 6091.99, 5468.93, 6092.52, 5468.66, 6080 },
			{ 5480.93, 6091.99, 5483.72, 6133.9, 5471.76, 6134.97, 5468.93, 6092.52 },
			{ 5483.72, 6133.9, 5488.36, 6175.65, 5476.46, 6177.24, 5471.76, 6134.97 },
			{ 5488.36, 6175.65, 5492.07, 6199.36, 5478.4, 6189.62, 5476.46, 6177.24 },
			{ 5492.07, 6199.36, 5153.59, 6259.99, 5151.82, 6248.11, 5478.4, 6189.62 },
			{ 5153.59, 6259.99, 5119.86, 6263.99, 5119.06, 6252, 5151.82, 6248.11 },
			{ 5119.86, 6263.99, 5085.62, 6264.5, 5085.53, 6252.5, 5119.06, 6252 },
			{ 5085.62, 6264.5, 5008.96, 6264.5, 5021.6, 6252.5, 5085.53, 6252.5 },
			{ 5008.96, 6264.5, 5009.94, 6245.48, 5021.9, 6246.64, 5021.6, 6252.5 },
			{ 5009.94, 6245.48, 5015.26, 6207.97, 5027.1, 6209.96, 5021.9, 6246.64 },
			{ 5015.26, 6207.97, 5030.26, 6130.47, 5042.1, 6132.46, 5027.1, 6209.96 },
			{ 5030.26, 6130.47, 5035.92, 6090.48, 5047.88, 6091.64, 5042.1, 6132.46 },
			{ 5035.92, 6090.48, 5037.09, 6068, 5048.48, 6080, 5047.88, 6091.64 },
			{ 5037.09, 6068, 5480.39, 6068, 5468.66, 6080, 5048.48, 6080 },
			{ 5530.29, 6210.79, 5524.05, 6170.88, 5535.95, 6169.29, 5542.1, 6208.66 },
			{ 5524.05, 6170.88, 5519.58, 6130.72, 5531.54, 6129.65, 5535.95, 6169.29 },
			{ 5519.58, 6130.72, 5516.9, 6090.4, 5528.89, 6089.87, 5531.54, 6129.65 },
			{ 5516.9, 6090.4, 5516.4, 6068, 5528.67, 6080, 5528.89, 6089.87 },
			{ 5516.4, 6068, 5716.5, 6068, 5708.84, 6080, 5528.67, 6080 },
			{ 5716.5, 6068, 5717.12, 6090.02, 5709.13, 6090.47, 5708.84, 6080 },
			{ 5717.12, 6090.02, 5720.49, 6129.92, 5712.54, 6130.81, 5709.13, 6090.47 },
			{ 5720.49, 6129.92, 5726.1, 6169.56, 5718.22, 6170.9, 5712.54, 6130.81 },
			{ 5726.1, 6169.56, 5733.93, 6208.82, 5726.13, 6210.61, 5718.22, 6170.9 },
			{ 5733.93, 6208.82, 5738.95, 6228.2, 5731.2, 6230.2, 5726.13, 6210.61 },
			{ 5738.95, 6228.2, 5743.96, 6247.58, 5736.27, 6249.8, 5731.2, 6230.2 },
			{ 5743.96, 6247.58, 5756.15, 6285.72, 5748.59, 6288.37, 5736.27, 6249.8 },
			{ 5756.15, 6285.72, 5770.46, 6323.11, 5763.07, 6326.18, 5748.59, 6288.37 },
			{ 5770.46, 6323.11, 5786.85, 6359.64, 5779.64, 6363.12, 5763.07, 6326.18 },
			{ 5786.85, 6359.64, 5796.98, 6379.2, 5784.46, 6372.42, 5779.64, 6363.12 },
			{ 5796.98, 6379.2, 5621.99, 6476.2, 5626.92, 6459.74, 5784.46, 6372.42 },
			{ 5621.99, 6476.2, 5610.46, 6454.19, 5621.22, 6448.87, 5626.92, 6459.74 },
			{ 5610.46, 6454.19, 5592.38, 6415.35, 5603.38, 6410.54, 5621.22, 6448.87 },
			{ 5592.38, 6415.35, 5576.14, 6375.7, 5587.36, 6371.41, 5603.38, 6410.54 },
			{ 5576.14, 6375.7, 5561.79, 6335.33, 5573.19, 6331.57, 5587.36, 6371.41 },
			{ 5561.79, 6335.33, 5549.34, 6294.33, 5560.91, 6291.11, 5573.19, 6331.57 },
			{ 5549.34, 6294.33, 5538.84, 6252.79, 5550.54, 6250.12, 5560.91, 6291.11 },
			{ 5538.84, 6252.79, 5530.29, 6210.79, 5542.1, 6208.66, 5550.54, 6250.12 },
			{ 5498.44, 6234.79, 5503.73, 6260.79, 5492.02, 6263.46, 5489.01, 6248.67 },
			{ 5503.73, 6260.79, 5514.65, 6303.97, 5503.08, 6307.19, 5492.02, 6263.46 },
			{ 5514.65, 6303.97, 5527.58, 6346.59, 5516.18, 6350.35, 5503.08, 6307.19 },
			{ 5527.58, 6346.59, 5542.51, 6388.56, 5531.3, 6392.84, 5516.18, 6350.35 },
			{ 5542.51, 6388.56, 5559.39, 6429.77, 5548.39, 6434.58, 5531.3, 6392.84 },
			{ 5559.39, 6429.77, 5578.18, 6470.15, 5567.42, 6475.47, 5548.39, 6434.58 },
			{ 5578.18, 6470.15, 5598.84, 6509.57, 5588.33, 6515.36, 5567.42, 6475.47 },
			{ 5598.84, 6509.57, 5617.11, 6541.09, 5606.85, 6547.31, 5588.33, 6515.36 },
			{ 5617.11, 6541.09, 5636.56, 6571.86, 5626.54, 6578.46, 5606.85, 6547.31 },
			{ 5636.56, 6571.86, 5657.18, 6601.85, 5647.42, 6608.84, 5626.54, 6578.46 },
			{ 5657.18, 6601.85, 5678.93, 6631.04, 5669.45, 6638.39, 5647.42, 6608.84 },
			{ 5678.93, 6631.04, 5690.48, 6645.35, 5673.75, 6643.73, 5669.45, 6638.39 },
			{ 5690.48, 6645.35, 5536.79, 6774.31, 5528.75, 6765.4, 5673.75, 6643.73 },
			{ 5536.79, 6774.31, 5522.87, 6787.83, 5513.89, 6779.83, 5528.75, 6765.4 },
			{ 5522.87, 6787.83, 5510.66, 6803.75, 5500.61, 6797.14, 5513.89, 6779.83 },
			{ 5510.66, 6803.75, 5500.89, 6821.27, 5489.98, 6816.18, 5500.61, 6797.14 },
			{ 5500.89, 6821.27, 5493.75, 6840.01, 5482.23, 6836.56, 5489.98, 6816.18 },
			{ 5493.75, 6840.01, 5489.41, 6859.6, 5477.51, 6857.86, 5482.23, 6836.56 },
			{ 5489.41, 6859.6, 5488, 6878.95, 5476, 6878.52, 5477.51, 6857.86 },
			{ 5488, 6878.95, 5488, 6962, 5476, 6950, 5476, 6878.52 },
			{ 5488, 6962, 5300.47, 6962, 5300.79, 6950, 5476, 6950 },
			{ 5300.47, 6962, 5272.62, 6960.54, 5273.87, 6948.59, 5300.79, 6950 },
			{ 5272.62, 6960.54, 5245.53, 6956.25, 5248.03, 6944.5, 5273.87, 6948.59 },
			{ 5245.53, 6956.25, 5219.05, 6949.15, 5222.76, 6937.72, 5248.03, 6944.5 },
			{ 5219.05, 6949.15, 5193.45, 6939.33, 5198.33, 6928.35, 5222.76, 6937.72 },
			{ 5193.45, 6939.33, 5169.01, 6926.88, 5175.02, 6916.47, 5198.33, 6928.35 },
			{ 5169.01, 6926.88, 5146.01, 6911.94, 5153.08, 6902.22, 5175.02, 6916.47 },
			{ 5146.01, 6911.94, 5124.7, 6894.69, 5132.74, 6885.76, 5153.08, 6902.22 },
			{ 5124.7, 6894.69, 5105.31, 6875.3, 5114.24, 6867.26, 5132.74, 6885.76 },
			{ 5105.31, 6875.3, 5088.06, 6853.99, 5097.78, 6846.92, 5114.24, 6867.26 },
			{ 5088.06, 6853.99, 5073.12, 6830.99, 5083.53, 6824.98, 5097.78, 6846.92 },
			{ 5073.12, 6830.99, 5060.67, 6806.55, 5071.65, 6801.67, 5083.53, 6824.98 },
			{ 5060.67, 6806.55, 5050.85, 6780.95, 5062.28, 6777.24, 5071.65, 6801.67 },
			{ 5050.85, 6780.95, 5043.75, 6754.47, 5055.5, 6751.97, 5062.28, 6777.24 },
			{ 5043.75, 6754.47, 5039.46, 6727.38, 5051.41, 6726.13, 5055.5, 6751.97 },
			{ 5039.46, 6727.38, 5038, 6699.53, 5050, 6699.21, 5051.41, 6726.13 },
			{ 5038, 6699.53, 5038, 6514.53, 5050, 6514.22, 5050, 6699.21 },
			{ 5038, 6514.53, 5035.92, 6474.52, 5047.88, 6473.36, 5050, 6514.22 },
			{ 5035.92, 6474.52, 5030.26, 6434.53, 5042.1, 6432.54, 5047.88, 6473.36 },
			{ 5030.26, 6434.53, 5015.26, 6357.03, 5027.1, 6355.04, 5042.1, 6432.54 },
			{ 5015.26, 6357.03, 5009.94, 6319.52, 5021.9, 6318.36, 5027.1, 6355.04 },
			{ 5009.94, 6319.52, 5008.96, 6300.5, 5021.6, 6312.5, 5021.9, 6318.36 },
			{ 5008.96, 6300.5, 5085.89, 6300.5, 5085.98, 6312.5, 5021.6, 6312.5 },
			{ 5085.89, 6300.5, 5122.26, 6299.96, 5123.05, 6311.95, 5085.98, 6312.5 },
			{ 5122.26, 6299.96, 5158.89, 6295.61, 5160.66, 6307.49, 5123.05, 6311.95 },
			{ 5158.89, 6295.61, 5498.44, 6234.79, 5489.01, 6248.67, 5160.66, 6307.49 },
			{ 5729.36, 6636.21, 5707.38, 6608.97, 5716.86, 6601.61, 5738.55, 6628.48 },
			{ 5707.38, 6608.97, 5686.45, 6580.89, 5696.21, 6573.91, 5716.86, 6601.61 },
			{ 5686.45, 6580.89, 5666.62, 6552.04, 5676.64, 6545.43, 5696.21, 6573.91 },
			{ 5666.62, 6552.04, 5647.91, 6522.44, 5658.18, 6516.22, 5676.64, 6545.43 },
			{ 5647.91, 6522.44, 5639.38, 6507.72, 5655.9, 6512.29, 5658.18, 6516.22 },
			{ 5639.38, 6507.72, 5814.39, 6410.71, 5813.47, 6424.94, 5655.9, 6512.29 },
			{ 5814.39, 6410.71, 5823.36, 6425.99, 5816.57, 6430.21, 5813.47, 6424.94 },
			{ 5823.36, 6425.99, 5842.98, 6455.84, 5836.41, 6460.4, 5816.57, 6430.21 },
			{ 5842.98, 6455.84, 5864.08, 6484.67, 5857.74, 6489.56, 5836.41, 6460.4 },
			{ 5864.08, 6484.67, 5886.59, 6512.41, 5880.5, 6517.61, 5857.74, 6489.56 },
			{ 5886.59, 6512.41, 5910.46, 6538.98, 5904.65, 6544.48, 5880.5, 6517.61 },
			{ 5910.46, 6538.98, 5935.64, 6564.33, 5930.11, 6570.11, 5904.65, 6544.48 },
			{ 5935.64, 6564.33, 5962.06, 6588.37, 5956.82, 6594.42, 5930.11, 6570.11 },
			{ 5962.06, 6588.37, 5975.74, 6599.63, 5961.54, 6598.31, 5956.82, 6594.42 },
			{ 5975.74, 6599.63, 5852.57, 6757.28, 5850.66, 6740.24, 5961.54, 6598.31 },
			{ 5852.57, 6757.28, 5836.92, 6744.52, 5844.7, 6735.38, 5850.66, 6740.24 },
			{ 5836.92, 6744.52, 5808.35, 6719.16, 5816.51, 6710.35, 5844.7, 6735.38 },
			{ 5808.35, 6719.16, 5780.87, 6692.62, 5789.39, 6684.17, 5816.51, 6710.35 },
			{ 5780.87, 6692.62, 5754.53, 6664.96, 5763.4, 6656.87, 5789.39, 6684.17 },
			{ 5754.53, 6664.96, 5729.36, 6636.21, 5738.55, 6628.48, 5763.4, 6656.87 },
			{ 5713.65, 6672.91, 5727.94, 6689.24, 5719.08, 6697.33, 5712.36, 6689.66 },
			{ 5727.94, 6689.24, 5755.32, 6718, 5746.81, 6726.45, 5719.08, 6697.33 },
			{ 5755.32, 6718, 5783.89, 6745.58, 5775.73, 6754.39, 5746.81, 6726.45 },
			{ 5783.89, 6745.58, 5813.58, 6771.94, 5805.8, 6781.08, 5775.73, 6754.39 },
			{ 5813.58, 6771.94, 5844.36, 6797.04, 5836.97, 6806.51, 5805.8, 6781.08 },
			{ 5844.36, 6797.04, 5877.94, 6822.11, 5870.98, 6831.88, 5836.97, 6806.51 },
			{ 5877.94, 6822.11, 5912.61, 6845.66, 5906.08, 6855.74, 5870.98, 6831.88 },
			{ 5912.61, 6845.66, 5948.28, 6867.67, 5942.2, 6878.02, 5906.08, 6855.74 },
			{ 5948.28, 6867.67, 5984.89, 6888.07, 5979.28, 6898.68, 5942.2, 6878.02 },
			{ 5984.89, 6888.07, 6022.36, 6906.84, 6017.23, 6917.69, 5979.28, 6898.68 },
			{ 6022.36, 6906.84, 6060.63, 6923.93, 6055.98, 6935, 6017.23, 6917.69 },
			{ 6060.63, 6923.93, 6099.62, 6939.31, 6095.46, 6950.57, 6055.98, 6935 },
			{ 6099.62, 6939.31, 6139.25, 6952.96, 6135.59, 6964.39, 6095.46, 6950.57 },
			{ 6139.25, 6952.96, 6179.44, 6964.84, 6176.3, 6976.42, 6135.59, 6964.39 },
			{ 6179.44, 6964.84, 6220.12, 6974.93, 6217.49, 6986.64, 6176.3, 6976.42 },
			{ 6220.12, 6974.93, 6261.21, 6983.22, 6259.1, 6995.03, 6217.49, 6986.64 },
			{ 6261.21, 6983.22, 6302.62, 6989.68, 6301.03, 7001.57, 6259.1, 6995.03 },
			{ 6302.62, 6989.68, 6344.28, 6994.3, 6343.22, 7006.26, 6301.03, 7001.57 },
			{ 6344.28, 6994.3, 6386.21, 6997.09, 6385.75, 7009.08, 6343.22, 7006.26 },
			{ 6386.21, 6997.09, 6452, 6997.74, 6452, 7009.74, 6385.75, 7009.08 },
			{ 5524, 6980, 5524, 6880.26, 5536, 6880.7, 5530, 6980 },
			{ 5524, 6880.26, 5525.12, 6864.83, 5537.03, 6866.57, 5536, 6880.7 },
			{ 5525.12, 6864.83, 5528.33, 6850.37, 5539.86, 6853.82, 5537.03, 6866.57 },
			{ 5528.33, 6850.37, 5533.6, 6836.52, 5544.5, 6841.6, 5539.86, 6853.82 },
			{ 5533.6, 6836.52, 5540.82, 6823.58, 5550.87, 6830.19, 5544.5, 6841.6 },
			{ 5540.82, 6823.58, 5549.84, 6811.83, 5558.83, 6819.83, 5550.87, 6830.19 },
			{ 5549.84, 6811.83, 5560.94, 6801.05, 5568.99, 6809.96, 5558.83, 6819.83 },
			{ 5560.94, 6801.05, 5713.65, 6672.91, 5712.36, 6689.66, 5568.99, 6809.96 },
			{ 5488, 5102, 5299.53, 5102, 5299.21, 5090, 5488, 5090 },
			{ 5299.53, 5102, 5268.85, 5103.61, 5267.59, 5091.66, 5299.21, 5090 },
			{ 5268.85, 5103.61, 5238.04, 5108.49, 5235.54, 5096.73, 5267.59, 5091.66 },
			{ 5238.04, 5108.49, 5207.91, 5116.56, 5204.19, 5105.13, 5235.54, 5096.73 },
			{ 5207.91, 5116.56, 5178.78, 5127.74, 5173.89, 5116.76, 5204.19, 5105.13 },
			{ 5178.78, 5127.74, 5150.99, 5141.9, 5144.98, 5131.5, 5173.89, 5116.76 },
			{ 5150.99, 5141.9, 5124.83, 5158.89, 5117.76, 5149.17, 5144.98, 5131.5 },
			{ 5124.83, 5158.89, 5100.58, 5178.52, 5092.54, 5169.59, 5117.76, 5149.17 },
			{ 5100.58, 5178.52, 5078.52, 5200.58, 5069.59, 5192.54, 5092.54, 5169.59 },
			{ 5078.52, 5200.58, 5058.89, 5224.83, 5049.17, 5217.76, 5069.59, 5192.54 },
			{ 5058.89, 5224.83, 5041.9, 5250.99, 5031.5, 5244.98, 5049.17, 5217.76 },
			{ 5041.9, 5250.99, 5027.74, 5278.78, 5016.76, 5273.89, 5031.5, 5244.98 },
			{ 5027.74, 5278.78, 5016.56, 5307.91, 5005.13, 5304.19, 5016.76, 5273.89 },
			{ 5016.56, 5307.91, 5008.49, 5338.04, 4996.73, 5335.54, 5005.13, 5304.19 },
			{ 5008.49, 5338.04, 5003.61, 5368.85, 4991.66, 5367.59, 4996.73, 5335.54 },
			{ 5003.61, 5368.85, 5002, 5399.53, 4990, 5399.21, 4991.66, 5367.59 },
			{ 5002, 5399.53, 5002, 5567, 4990, 5567, 4990, 5399.21 },
			{ 5002, 5603, 5002, 6024, 4990, 6024, 4990, 5603 },
			{ 5000.63, 6076, 5000.06, 6087.02, 4988.1, 6085.86, 4988.61, 6076 },
			{ 5000.06, 6087.02, 4994.74, 6124.53, 4982.9, 6122.54, 4988.1, 6085.86 },
			{ 4994.74, 6124.53, 4979.74, 6202.03, 4967.9, 6200.04, 4982.9, 6122.54 },
			{ 4979.74, 6202.03, 4974.08, 6242.02, 4962.12, 6240.86, 4967.9, 6200.04 },
			{ 4974.08, 6242.02, 4971.98, 6282.5, 4959.96, 6282.5, 4962.12, 6240.86 },
			{ 4971.98, 6282.5, 4974.08, 6322.98, 4962.12, 6324.14, 4959.96, 6282.5 },
			{ 4974.08, 6322.98, 4979.74, 6362.97, 4967.9, 6364.96, 4962.12, 6324.14 },
			{ 4979.74, 6362.97, 4994.74, 6440.47, 4982.9, 6442.46, 4967.9, 6364.96 },
			{ 4994.74, 6440.47, 5000.06, 6477.98, 4988.1, 6479.14, 4982.9, 6442.46 },
			{ 5000.06, 6477.98, 5001.04, 6497, 4989.03, 6497, 4988.1, 6479.14 },
			{ 5002, 6533, 5002, 6700.47, 4990, 6700.79, 4990, 6533 },
			{ 5002, 6700.47, 5003.61, 6731.15, 4991.66, 6732.41, 4990, 6700.79 },
			{ 5003.61, 6731.15, 5008.49, 6761.96, 4996.73, 6764.46, 4991.66, 6732.41 },
			{ 5008.49, 6761.96, 5016.56, 6792.09, 5005.13, 6795.81, 4996.73, 6764.46 },
			{ 5016.56, 6792.09, 5027.74, 6821.22, 5016.76, 6826.11, 5005.13, 6795.81 },
			{ 5027.74, 6821.22, 5041.9, 6849.01, 5031.5, 6855.02, 5016.76, 6826.11 },
			{ 5041.9, 6849.01, 5058.89, 6875.17, 5049.17, 6882.24, 5031.5, 6855.02 },
			{ 5058.89, 6875.17, 5078.52, 6899.42, 5069.59, 6907.46, 5049.17, 6882.24 },
			{ 5078.52, 6899.42, 5100.58, 6921.48, 5092.54, 6930.41, 5069.59, 6907.46 },
			{ 5100.58, 6921.48, 5124.83, 6941.11, 5117.76, 6950.83, 5092.54, 6930.41 },
			{ 5124.83, 6941.11, 5150.99, 6958.1, 5144.98, 6968.5, 5117.76, 6950.83 },
			{ 5150.99, 6958.1, 5178.78, 6972.26, 5173.89, 6983.24, 5144.98, 6968.5 },
			{ 5178.78, 6972.26, 5207.91, 6983.44, 5204.19, 6994.87, 5173.89, 6983.24 },
			{ 5207.91, 6983.44, 5238.04, 6991.51, 5235.54, 7003.27, 5204.19, 6994.87 },
			{ 5238.04, 6991.51, 5268.85, 6996.39, 5267.59, 7008.34, 5235.54, 7003.27 },
			{ 5268.85, 6996.39, 5299.53, 6998, 5299.21, 7010, 5267.59, 7008.34 },
			{ 5299.53, 6998, 5488, 6998, 5488, 7010, 5299.21, 7010 },
			{ 6442, 5555.58, 6367.7, 5552.6, 6336.7, 5557.37, 6277.34, 5572.17, 6216.12, 5596.12, 6026.83, 5240.12, 6113.43, 5202.5, 6228.84, 5168.22, 6347.78, 5149.57, 6442, 5146.36 },
			{ 6003.33, 5784.38, 5972.09, 5842.23, 5950.17, 5899.34, 5935.37, 5958.7, 5927.78, 6024, 5744.73, 6024, 5753.48, 5936.57, 5770.2, 5862.51, 5781.63, 5826.29, 5810.4, 5756.02, 5853.38, 5679.39 },
			{ 6003.06, 6315.28, 6056.51, 6386.17, 6099.52, 6428.21, 5986.8, 6572.47, 5955.01, 6544.09, 5907.89, 6494.22, 5866, 6439.87, 5842.94, 6404.03 },
			{ 5735.5, 5468.92, 5787.54, 5412.02, 5844.24, 5359.76, 5905.19, 5312.52, 5980.9, 5264.52, 6069.22, 5430.61, 6027.61, 5456.4, 5967.76, 5501.51, 5912.95, 5552.62, 5856.95, 5618.41, 5702.87, 5510.52 },
			{ 5578.49, 5740.91, 5626.13, 5632.62, 5673.04, 5553.11, 5827.16, 5661.03, 5781.5, 5742.26, 5751.37, 5815.82, 5729.59, 5892.26, 5721.91, 5931.26, 5712.72, 6024, 5524.57, 6024, 5527.44, 5971.24, 5537.73, 5893.07, 5554.79, 5816.1 },
			{ 5735.49, 6631.06, 5692.96, 6576.24, 5650.39, 6510.76, 5814.94, 6419.55, 5839.7, 6458.12, 5883.55, 6515.01, 5932.87, 6567.22, 5967.1, 6597.7, 5851.29, 6745.92, 5786.55, 6686.99 },
			{ 6160, 6966.59, 6177.35, 6972.56, 6259.8, 6991.09, 6343.57, 7002.27, 6440, 7005.62, 6440, 7230, 6160, 7230 },
			{ 6417.03, 4985.04, 6345.11, 4988.33, 6342.91, 4940.38, 6414.84, 4937.09 },
			{ 6288.3, 4980.27, 6217.26, 4991.97, 6209.46, 4944.6, 6280.5, 4932.9 },
			{ 6170.86, 5003.91, 6101.56, 5023.42, 6088.55, 4977.21, 6157.86, 4957.71 },
			{ 6035, 5072.44, 5969.13, 5101.5, 5949.75, 5057.59, 6015.63, 5028.52 },
			{ 5878.72, 5152.45, 5818.58, 5192.04, 5792.19, 5151.94, 5852.33, 5112.35 },
			{ 5760.86, 6863.91, 5818.03, 6907.68, 5788.85, 6945.79, 5731.68, 6902.03 },
			{ 5887.99, 6962.03, 5951.13, 6996.65, 5928.05, 7038.74, 5864.92, 7004.12 },
			{ 6004.22, 7024.59, 6071.18, 7051.05, 6053.55, 7095.69, 5986.58, 7069.24 },
			{ 6138.65, 7069.35, 6208.54, 7086.65, 6197.01, 7133.25, 6127.12, 7115.95 },
			{ 6296.99, 7094.38, 6368.7, 7100.87, 6364.37, 7148.68, 6292.66, 7142.18 },
			{ 6032.72, 5240.44, 6062.95, 5226.48, 6076.86, 5256.59, 6046.63, 5270.55 },
			{ 6069.03, 5223.53, 6229.29, 5171.04, 6258.31, 5259.64, 6098.05, 5312.13 },
			{ 6239.01, 5169.21, 6271.66, 5162.65, 6278.2, 5195.17, 6245.55, 5201.73 },
			{ 6274.85, 5162.09, 6429.76, 5148.84, 6437.1, 5234.57, 6282.19, 5247.82 },
			{ 6439, 5239, 6439, 5272.3, 6405.83, 5272.3, 6405.83, 5239 },
			{ 6439, 5271.45, 6439, 5402.43, 6359.74, 5402.43, 6359.74, 5271.45 },
			{ 6439, 5406.77, 6439, 5510.09, 6335.68, 5510.09, 6335.68, 5406.77 },
			{ 6439, 5509.75, 6439, 5543.04, 6405.83, 5543.04, 6405.83, 5509.75 },
			{ 6216.47, 5590.41, 6136.22, 5439.46, 6219.64, 5395.11, 6299.9, 5546.05 },
			{ 6134.83, 5436.86, 6087.48, 5347.81, 6176.53, 5300.46, 6223.88, 5389.51 },
			{ 6363.35, 5549.89, 6327.41, 5555.9, 6321.43, 5520.1, 6357.37, 5514.1 },
			{ 5888.58, 5634.35, 5909.64, 5608.56, 5935.33, 5629.54, 5914.27, 5655.33 },
			{ 5909.68, 5608.39, 5931.96, 5583.65, 5956.61, 5605.85, 5934.32, 5630.59 },
			{ 5936.83, 5577.95, 6061.76, 5475.85, 6118.22, 5544.94, 5993.29, 5647.03 },
			{ 6161.99, 5616.73, 6057.3, 5702.26, 6005.58, 5638.95, 6110.27, 5553.42 },
			{ 6059.81, 5705.42, 6033.33, 5735.89, 5999.48, 5706.48, 6025.95, 5676.01 },
			{ 5991.55, 5708.99, 5964.27, 5689.89, 5983.29, 5662.72, 6010.57, 5681.82 },
			{ 5965.07, 5690.45, 5937.8, 5671.35, 5956.82, 5644.18, 5984.09, 5663.28 },
			{ 5748.65, 6002.96, 5771.52, 5868.79, 5852.65, 5882.62, 5829.77, 6016.79 },
			{ 5775.78, 5854.24, 5824.05, 5735.5, 5895.93, 5764.72, 5847.66, 5883.46 },
			{ 5993.71, 5785.37, 5938.92, 5911.14, 5858.22, 5875.99, 5913.01, 5750.21 },
			{ 5939.41, 5918.59, 5923.88, 6007.79, 5834.68, 5992.26, 5850.21, 5903.06 },
			{ 5811, 6338.26, 5761.73, 6191.06, 5843.2, 6163.79, 5892.47, 6310.99 },
			{ 5920.58, 6083.43, 5947.8, 6217.03, 5867.02, 6233.48, 5839.8, 6099.89 },
			{ 5972.68, 6556.43, 5868.88, 6439.07, 5933.82, 6381.63, 6037.62, 6499 },
			{ 6429.03, 6951.18, 6251.19, 6933.46, 6260.98, 6835.25, 6438.81, 6852.97 },
			{ 6235.9, 6930.31, 6139.72, 6903.54, 6166.49, 6807.36, 6262.68, 6834.13 },
			{ 6128.74, 6899.83, 5987.55, 6835.95, 6022.91, 6757.81, 6164.1, 6821.7 },
			{ 6439, 6556, 6439, 6724.34, 6345.93, 6724.34, 6345.93, 6556 },
			{ 6439, 6726.7, 6439, 6831.02, 6334.67, 6831.02, 6334.67, 6726.7 },
			{ 5902.71, 6769.44, 5982.97, 6666.72, 6045.13, 6715.29, 5964.87, 6818.01 },
			{ 5985.33, 6663.7, 6088.63, 6531.47, 6161.74, 6588.59, 6058.44, 6720.82 },
			{ 6140.44, 6469.14, 6259.72, 6529.49, 6223.22, 6601.64, 6103.93, 6541.29 },
			{ 6439, 5089.5, 6332.76, 5094.36, 6327.9, 4988.11, 6434.14, 4983.25 },
			{ 6316.3, 5096.6, 6228.04, 5111.13, 6208.48, 4992.4, 6296.75, 4977.86 },
			{ 6210.59, 5115.05, 6125.61, 5138.96, 6093.45, 5024.66, 6178.43, 5000.74 },
			{ 6108.05, 5143.18, 5972.12, 5203.15, 5933.7, 5116.04, 6069.62, 5056.07 },
			{ 5960.87, 5209.54, 5838.56, 5290.06, 5786.95, 5211.67, 5909.26, 5131.15 },
			{ 5825.07, 5302.71, 5749.19, 5370.69, 5681.2, 5294.81, 5757.09, 5226.83 },
			{ 5637.41, 5348.77, 5562.25, 5285.07, 5625.95, 5209.91, 5701.11, 5273.61 },
			{ 5713.01, 5501.65, 5772, 5432.48, 5841.17, 5491.48, 5782.17, 5560.64 },
			{ 5780.04, 5423.94, 5901.47, 5318.82, 5959.6, 5385.97, 5838.17, 5491.09 },
			{ 6061.84, 5427.77, 5953.41, 5506.08, 5906.04, 5440.5, 6014.47, 5362.18 },
			{ 5949.36, 5509.59, 5856.41, 5608.74, 5796.46, 5552.54, 5889.4, 5453.39 },
			{ 5048.99, 5554, 5049.84, 5382.96, 5144.37, 5383.43, 5143.53, 5554.47 },
			{ 5053.38, 5350.28, 5110.35, 5235.08, 5180.09, 5269.57, 5123.12, 5384.77 },
			{ 5146.8, 5200.96, 5233.06, 5158.03, 5276, 5244.29, 5189.74, 5287.22 },
			{ 5265.91, 5151.38, 5394.8, 5148.96, 5396.26, 5226.98, 5267.38, 5229.4 },
			{ 5535.44, 5694.38, 5442.41, 5660.53, 5476.26, 5567.5, 5569.29, 5601.35 },
			{ 5250.2, 5588.48, 5161.27, 5560.28, 5189.47, 5471.35, 5278.4, 5499.55 },
			{ 5470.71, 5150.99, 5481.83, 5278.07, 5404.89, 5284.8, 5393.77, 5157.72 },
			{ 5564.56, 5363.34, 5666.75, 5449.1, 5614.88, 5510.91, 5512.69, 5425.16 },
			{ 5527.79, 6010.92, 5536.39, 5920.79, 5626.52, 5929.38, 5617.92, 6019.52 },
			{ 5537.95, 5910.7, 5556.35, 5822.05, 5645, 5840.45, 5626.6, 5929.1 },
			{ 5559, 5812.12, 5587.34, 5726.12, 5673.34, 5754.47, 5644.99, 5840.46 },
			{ 5593.06, 5711.12, 5665.43, 5570.04, 5743.47, 5610.07, 5671.11, 5751.15 },
			{ 5818.22, 5661.28, 5748.62, 5802.52, 5670.48, 5764.01, 5740.08, 5622.78 },
			{ 5748.57, 5802.79, 5711.46, 5954.08, 5627.74, 5933.55, 5664.85, 5782.26 },
			{ 5467.65, 6021, 5334.36, 6021, 5334.36, 5940.38, 5467.65, 5940.38 },
			{ 5163.16, 6021, 5068.79, 6021, 5068.79, 5926.63, 5163.16, 5926.63 },
			{ 5513.08, 5750.34, 5474.24, 5918.7, 5381.21, 5897.24, 5420.05, 5728.88 },
			{ 5477.59, 6190.78, 5346.3, 6214.3, 5332.07, 6134.88, 5463.36, 6111.36 },
			{ 5181.51, 6243.97, 5086.7, 6253.71, 5076.95, 6158.89, 5171.77, 6149.15 },
			{ 5621.67, 6452.27, 5573.12, 6334.65, 5644.33, 6305.25, 5692.89, 6422.87 },
			{ 5569.25, 6322.59, 5533.69, 6159.99, 5623.61, 6140.33, 5659.16, 6302.93 },
			{ 5706.87, 6081.17, 5724.56, 6212.51, 5645.1, 6223.21, 5627.41, 6091.87 },
			{ 5727.88, 6225.75, 5770.23, 6347.29, 5696.65, 6372.92, 5654.31, 6251.38 },
			{ 5475, 6951, 5307.7, 6951, 5307.7, 6858.5, 5475, 6858.5 },
			{ 5283.47, 6950.55, 5189.98, 6925.73, 5214.79, 6832.25, 5308.28, 6857.06 },
			{ 5145.51, 6898.2, 5066.34, 6792.61, 5130.23, 6744.71, 5209.39, 6850.3 },
			{ 5052.97, 6744.07, 5048.95, 6588.21, 5135.19, 6585.99, 5139.22, 6741.84 },
			{ 5054.28, 6582.91, 5042.68, 6412.47, 5136.88, 6406.05, 5148.49, 6576.5 },
			{ 5030.65, 6316.61, 5190.12, 6306.48, 5195.72, 6394.68, 5036.26, 6404.81 },
			{ 5356.61, 6271.37, 5452.47, 6254.2, 5469.64, 6350.06, 5373.78, 6367.23 },
			{ 5510.52, 6335.05, 5552.34, 6445.42, 5485.41, 6470.78, 5443.58, 6360.42 },
			{ 5554.41, 6449.53, 5610.15, 6554.21, 5546.67, 6588.01, 5490.92, 6483.33 },
			{ 5673.63, 6645.14, 5602.2, 6705.07, 5542.26, 6633.64, 5613.69, 6573.71 },
			{ 5597.98, 6703.44, 5497.89, 6795.42, 5442.28, 6734.9, 5542.36, 6642.93 },
			{ 5843, 6735.3, 5776.53, 6672.25, 5839.57, 6605.78, 5906.04, 6668.82 },
			{ 5767.5, 6662.94, 5666.09, 6530.96, 5739.07, 6474.89, 5840.48, 6606.86 },
			{ 5811.19, 6427.75, 5907.46, 6552.11, 5838.66, 6605.37, 5742.39, 6481.01 },
			{ 5713.01, 6690.39, 5773.29, 6751.94, 5690.54, 6832.99, 5630.26, 6771.44 },
			{ 5787.75, 6767.4, 5904.18, 6856.53, 5847.05, 6931.16, 5730.62, 6842.03 },
			{ 5923.38, 6866.88, 6012.33, 6915.65, 5963.56, 7004.6, 5874.6, 6955.83 },
			{ 6027.15, 6922.53, 6124.2, 6960.87, 6085.86, 7057.92, 5988.81, 7019.58 },
			{ 6148.55, 6968.54, 6246.82, 6992.87, 6222.49, 7091.14, 6124.22, 7066.81 },
			{ 6268.23, 6998.41, 6414.24, 7011.65, 6405.76, 7105.24, 6259.74, 7092 },
			{ 5534.75, 6979.78, 5548.18, 6830.73, 5643.68, 6839.34, 5630.25, 6988.39 },
			{ 6243.17, 5977.83, 6234.53, 5672.78, 6220.54, 5673.18, 6229.18, 5978.22 },
			{ 6204.67, 5985.77, 6084.08, 5801.25, 6072.36, 5808.91, 6192.96, 5993.43 },
			{ 6185.14, 6099.35, 6049.3, 6252.37, 6059.77, 6261.66, 6195.61, 6108.65 },
			{ 6216.1, 6118.92, 6158.27, 6384.99, 6171.95, 6387.97, 6229.78, 6121.89 },
			{ 6310, 6059, 6440, 6059, 6440, 6041, 6310, 6041 },
			{ 6313, 6050, 6310.44, 6069.41, 6302.95, 6087.5, 6291.03, 6103.03, 6275.5, 6114.95, 6257.41, 6122.44, 6238, 6125, 6218.59, 6122.44, 6200.5, 6114.95, 6184.97, 6103.03, 6173.05, 6087.5, 6165.56, 6069.41, 6163, 6050, 6165.56, 6030.59, 6173.05, 6012.5, 6184.97, 5996.97, 6200.5, 5985.05, 6218.59, 5977.56, 6238, 5975, 6257.41, 5977.56, 6275.5, 5985.05, 6291.03, 5996.97, 6302.95, 6012.5, 6310.44, 6030.59 },
			{ 6138, 6020, 6138, 6080, 6090, 6080, 6090, 6020 },
		},
		Grass = {
			{ 6228.46, 5674.77, 6275.7, 5653.25, 6325.19, 5637.64, 6406.73, 5620.81, 6428.89, 5617, 6438, 5617, 6438, 6483, 6428.89, 6483, 6406.73, 6479.19, 6325.19, 6462.36, 6275.7, 6446.75, 6228.46, 6425.22, 6186.27, 6399.54, 6166.35, 6384.89, 6129.75, 6352.75, 6112.89, 6335.16, 6097.06, 6316.63, 6068.72, 6277, 6044.02, 6232.12, 6033.27, 6207.48, 6016.56, 6156.41, 6006.42, 6103.63, 6003.87, 6076.87, 6003.81, 6024.06, 6010.14, 5972.55, 6015.64, 5947.19, 6022.69, 5922.21, 6041.28, 5873.76, 6065.64, 5827.95, 6079.89, 5806.22, 6110.94, 5767.01, 6128.15, 5748.84, 6165.62, 5715.68, 6185.76, 5700.81 },
			{ 6164.84, 5618.97, 6116.21, 5652.72, 6093.37, 5671.76, 6071.68, 5692.12, 6032.26, 5736.28, 5888.83, 5635.85, 5914.8, 5603.88, 5964.25, 5552.68, 6018.77, 5506.93, 6047.75, 5486.26, 6082.64, 5464.38 },
			{ 5923.93, 6080, 5927.02, 6113.73, 5932.05, 6145.28, 5939.07, 6176.45, 5948.04, 6207.11, 5958.93, 6237.14, 5972.59, 6268.14, 5819.46, 6353.02, 5800.02, 6310.83, 5786.35, 6275.12, 5774.71, 6238.7, 5765.14, 6201.68, 5757.66, 6164.18, 5752.3, 6126.32, 5748.85, 6080 },
			{ 6141.28, 6465.71, 6190.93, 6495.92, 6218.57, 6509.55, 6247.02, 6521.48, 6305.82, 6540.02, 6367.3, 6551.38, 6438, 6547, 6438, 6950, 6388.22, 6949.11, 6308.97, 6942.09, 6230.65, 6928.09, 6153.87, 6907.23, 6079.24, 6879.67, 6007.33, 6845.63, 5938.71, 6805.37, 5897.96, 6777.15 },
			{ 6440, 5090, 6385.36, 5090.94, 6342.81, 5093.78, 6258.3, 5105.11, 6175.12, 5123.9, 6134.24, 5136.04, 6054.3, 5165.71, 5977.32, 5202.36, 5941.56, 5222.36, 5872.8, 5266.83, 5839.9, 5291.22, 5777.37, 5344.1, 5747.86, 5372.49, 5712.37, 5410.35, 5568.99, 5290.04, 5550.87, 5269.81, 5539.86, 5246.18, 5536, 5219.3, 5536, 4870, 6440, 4870 },
			{ 5673.81, 5456.32, 5641.61, 5499.36, 5596.59, 5570.03, 5557.91, 5644.35, 5536.73, 5693.79, 5191.74, 5568.84, 5154.41, 5560, 5135.42, 5557.22, 5097.55, 5555, 5050, 5555, 5050, 5400.79, 5051.41, 5373.87, 5055.5, 5348.03, 5062.28, 5322.76, 5071.65, 5298.33, 5083.53, 5275.02, 5097.78, 5253.08, 5114.24, 5232.74, 5132.74, 5214.24, 5153.08, 5197.78, 5175.02, 5183.53, 5198.33, 5171.65, 5222.76, 5162.28, 5248.03, 5155.5, 5273.87, 5151.41, 5300.79, 5150, 5476, 5150, 5476, 5221.48, 5477.51, 5242.14, 5482.23, 5263.44, 5489.98, 5283.82, 5500.61, 5302.86, 5513.89, 5320.17, 5528.75, 5334.6 },
			{ 5542.1, 6208.66, 5531.54, 6129.65, 5528.67, 6080, 5708.84, 6080, 5712.54, 6130.81, 5718.22, 6170.9, 5726.13, 6210.61, 5736.27, 6249.8, 5748.59, 6288.37, 5763.07, 6326.18, 5784.46, 6372.42, 5626.92, 6459.74, 5603.38, 6410.54, 5573.19, 6331.57, 5550.54, 6250.12 },
			{ 5489.01, 6248.67, 5503.08, 6307.19, 5516.18, 6350.35, 5531.3, 6392.84, 5548.39, 6434.58, 5567.42, 6475.47, 5606.85, 6547.31, 5647.42, 6608.84, 5673.75, 6643.73, 5528.75, 6765.4, 5513.89, 6779.83, 5500.61, 6797.14, 5489.98, 6816.18, 5482.23, 6836.56, 5477.51, 6857.86, 5476, 6878.52, 5476, 6950, 5300.79, 6950, 5273.87, 6948.59, 5248.03, 6944.5, 5222.76, 6937.72, 5198.33, 6928.35, 5175.02, 6916.47, 5153.08, 6902.22, 5132.74, 6885.76, 5114.24, 6867.26, 5097.78, 6846.92, 5083.53, 6824.98, 5071.65, 6801.67, 5062.28, 6777.24, 5055.5, 6751.97, 5051.41, 6726.13, 5050, 6699.21, 5050, 6514.22, 5047.88, 6473.36, 5042.1, 6432.54, 5027.1, 6355.04, 5021.6, 6312.5, 5103.79, 6312.5, 5142.25, 6310.21 },
			{ 5712.36, 6689.66, 5746.81, 6726.45, 5775.73, 6754.39, 5836.97, 6806.51, 5870.98, 6831.88, 5942.2, 6878.02, 6017.23, 6917.69, 6055.98, 6935, 6135.59, 6964.39, 6176.3, 6976.42, 6259.1, 6995.03, 6343.22, 7006.26, 6385.57, 7009.07, 6440, 7010, 6440, 7230, 5536, 7230, 5536, 6880.7, 5539.86, 6853.82, 5550.87, 6830.19, 5568.99, 6809.96 },
			{ 5476, 5090, 5299.21, 5090, 5267.59, 5091.66, 5235.54, 5096.73, 5204.19, 5105.13, 5173.89, 5116.76, 5144.98, 5131.5, 5117.76, 5149.17, 5092.54, 5169.59, 5069.59, 5192.54, 5049.17, 5217.76, 5031.5, 5244.98, 5016.76, 5273.89, 5005.13, 5304.19, 4996.73, 5335.54, 4991.66, 5367.59, 4990, 5399.21, 4990, 5555, 4770, 5555, 4770, 5404.59, 4788.64, 5262.98, 4841.53, 5135.3, 4925.66, 5025.66, 5035.3, 4941.53, 5162.98, 4888.64, 5304.59, 4870, 5476, 4870 },
			{ 4990, 5615, 4990, 6012, 4770, 6012, 4770, 5615 },
			{ 4987.8, 6088, 4982.9, 6122.54, 4967.9, 6200.04, 4962.12, 6240.86, 4959.96, 6282.5, 4962.12, 6324.14, 4967.9, 6364.96, 4982.9, 6442.46, 4988.4, 6485, 4770, 6485, 4770, 6088 },
			{ 4990, 6545, 4990, 6700.79, 4991.66, 6732.41, 4996.73, 6764.46, 5005.13, 6795.81, 5016.76, 6826.11, 5031.5, 6855.02, 5049.17, 6882.24, 5069.59, 6907.46, 5092.54, 6930.41, 5117.76, 6950.83, 5144.98, 6968.5, 5173.89, 6983.24, 5204.19, 6994.87, 5235.54, 7003.27, 5267.59, 7008.34, 5299.21, 7010, 5476, 7010, 5476, 7230, 5304.59, 7230, 5162.98, 7211.36, 5035.3, 7158.47, 4925.66, 7074.34, 4841.53, 6964.7, 4789.61, 6839.36, 4771.93, 6545 },
		},
		Sand = {
			{ 5516.21, 5750.17, 5500.68, 5801.61, 5482.57, 5883.35, 5471.64, 5966.36, 5468.65, 6020, 5050, 6020, 5050, 5615, 5096.68, 5615, 5128.45, 5616.84, 5174.53, 5626.35 },
		},
	}
	-- (each polygon's box, binned in cells of 128: the ground is asked for every voxel column of the district)
	local BIN = {}
	for _, mat in { "Pavement", "Grass", "Sand" } do
		for _, p in Z3.ground_polys[mat] do
			local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
			for i = 1, #p, 2 do
				x0, x1, z0, z1 = math.min(x0, p[i]), math.max(x1, p[i]), math.min(z0, p[i + 1]), math.max(z1, p[i + 1])
			end
			local e = { p = p, mat = mat, x0 = x0, x1 = x1, z0 = z0, z1 = z1 }
			for gx = math.floor(x0 / 128), math.floor(x1 / 128) do
				for gz = math.floor(z0 / 128), math.floor(z1 / 128) do
					local key = gx * 4096 + gz
					BIN[key] = BIN[key] or {}
					table.insert(BIN[key], e)
				end
			end
		end
	end
	local RANK = { Pavement = 1, Grass = 2, Sand = 3 }
	function Z3.ground(x: number, z: number): (number?, string?)
		local lg = Z3.lagoonGround(Z3.lagoonDist(x, z))
		if lg then return lg, "Sand" end
		local list = BIN[math.floor(x / 128) * 4096 + math.floor(z / 128)]
		if not list then return nil, nil end
		local best = nil
		for _, e in list do
			if x >= e.x0 and x <= e.x1 and z >= e.z0 and z <= e.z1 and (not best or RANK[e.mat] < RANK[best]) and inPoly(e.p, x, z) then best = e.mat end
		end
		if best then return W.SURF, best end
		return nil, nil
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
		{ id = "B01", kind = "court", lot = { 6438, 5553, 6426.89, 5553, 6402.42, 5550.31, 6367.3, 5548.62, 6335.97, 5553.44, 6305.82, 5559.98, 6276.14, 5568.36, 6247.02, 5578.52, 6218.57, 5590.45, 6217.83, 5590.82, 6181.02, 5521.6, 6125.86, 5417.85, 6071.87, 5316.31, 6032.28, 5241.86, 6041.19, 5237.37, 6077.66, 5221, 6114.82, 5206.25, 6152.6, 5193.18, 6190.93, 5181.79, 6229.72, 5172.12, 6268.91, 5164.18, 6308.4, 5157.99, 6348.14, 5153.56, 6388.03, 5150.9, 6428.33, 5150, 6438, 5150 } },
		{ id = "B02", kind = "square", lot = { 6228.46, 5674.77, 6251.76, 5663.28, 6275.7, 5653.25, 6300.21, 5644.69, 6325.19, 5637.64, 6350.55, 5632.14, 6374.07, 5628.52, 6406.73, 5620.81, 6428.89, 5617, 6438, 5617, 6438, 6050, 6438, 6483, 6428.89, 6483, 6406.73, 6479.19, 6374.07, 6471.48, 6350.55, 6467.86, 6325.19, 6462.36, 6300.21, 6455.31, 6275.7, 6446.75, 6251.76, 6436.72, 6228.46, 6425.22, 6207, 6413, 6186.27, 6399.54, 6166.35, 6384.89, 6147.59, 6369.34, 6129.75, 6352.75, 6112.89, 6335.16, 6097.06, 6316.63, 6082.32, 6297.22, 6068.72, 6277, 6056.33, 6256.09, 6044.02, 6232.12, 6033.27, 6207.48, 6024.11, 6182.21, 6016.56, 6156.41, 6010.65, 6130.18, 6006.42, 6103.63, 6003.87, 6076.87, 6003.02, 6049.98, 6003.81, 6024.06, 6006.19, 5998.21, 6010.14, 5972.55, 6015.64, 5947.19, 6022.69, 5922.21, 6031.25, 5897.7, 6041.28, 5873.76, 6052.76, 5850.48, 6065.64, 5827.95, 6079.89, 5806.22, 6094.83, 5786.17, 6110.94, 5767.01, 6128.15, 5748.84, 6146.4, 5731.71, 6165.62, 5715.68, 6185.76, 5700.81, 6206.74, 5687.16 } },
		{ id = "B03", kind = "terrace", lot = { 6164.84, 5618.97, 6140.14, 5635.05, 6116.21, 5652.72, 6093.37, 5671.76, 6071.68, 5692.12, 6051.23, 5713.72, 6032.26, 5736.28, 5968.05, 5691.32, 5888.83, 5635.85, 5892.16, 5631.35, 5914.8, 5603.88, 5938.85, 5577.64, 5964.25, 5552.68, 5977.58, 5540.89, 5990.91, 5529.1, 6018.77, 5506.93, 6047.75, 5486.26, 6077.78, 5467.13, 6082.64, 5464.38, 6128.04, 5549.77 } },
		{ id = "B04", kind = "court", lot = { 5997.86, 5785.43, 5997.4, 5786.13, 5982.09, 5812.91, 5968.45, 5840.57, 5956.52, 5869.02, 5946.36, 5898.14, 5937.98, 5927.82, 5931.44, 5957.97, 5926.75, 5988.45, 5923.92, 6019.17, 5923.9, 6020, 5845.5, 6020, 5748.84, 6020, 5749.06, 6012.26, 5752.2, 5974.63, 5757.42, 5937.24, 5764.72, 5900.19, 5774.05, 5863.61, 5779.73, 5845.6, 5785.41, 5827.6, 5798.74, 5792.27, 5814.02, 5757.74, 5831.19, 5724.11, 5850.19, 5691.49, 5854.46, 5685.02, 5933.64, 5740.47 } },
		{ id = "B05", kind = "deco", lot = { 5923.93, 6080, 5923.99, 6081.93, 5927.02, 6113.73, 5932.05, 6145.28, 5939.07, 6176.45, 5948.04, 6207.11, 5958.93, 6237.14, 5971.7, 6266.42, 5972.59, 6268.14, 5903.99, 6306.16, 5819.46, 6353.02, 5815.68, 6345.72, 5800.02, 6310.83, 5786.35, 6275.12, 5774.71, 6238.7, 5769.93, 6220.19, 5765.14, 6201.68, 5757.66, 6164.18, 5752.3, 6126.32, 5749.08, 6088.22, 5748.85, 6080, 5845.5, 6080 } },
		{ id = "B06", kind = "carpark", lot = { 6001.65, 6320.63, 6017.22, 6343.78, 6034.74, 6366.84, 6053.54, 6388.86, 6073.58, 6409.76, 6094.01, 6428.76, 6045.74, 6490.55, 5986.18, 6566.78, 5983, 6564.17, 5957.78, 6541.2, 5933.73, 6517, 5910.93, 6491.62, 5889.43, 6465.13, 5869.29, 6437.59, 5850.55, 6409.08, 5848.47, 6405.54, 5933.08, 6358.64 } },
		{ id = "B07", kind = "deco", lot = { 6141.28, 6465.71, 6165.38, 6481.36, 6190.93, 6495.92, 6218.57, 6509.55, 6247.02, 6521.48, 6276.14, 6531.64, 6305.82, 6540.02, 6335.97, 6546.56, 6367.3, 6551.38, 6402.42, 6549.69, 6426.89, 6547, 6438, 6547, 6438, 6950, 6428.33, 6950, 6388.22, 6949.11, 6348.52, 6946.48, 6308.97, 6942.09, 6269.66, 6935.95, 6230.65, 6928.09, 6192.03, 6918.51, 6153.87, 6907.23, 6116.25, 6894.27, 6079.24, 6879.67, 6042.91, 6863.44, 6007.33, 6845.63, 5972.57, 6826.26, 5938.71, 6805.37, 5905.8, 6783, 5897.96, 6777.15, 5949.88, 6710.7, 6020.68, 6620.08, 6093.02, 6527.49 } },
		{ id = "B08", kind = "hotelrow", lot = { 6440, 5090, 6427.67, 5090, 6385.36, 5090.94, 6342.81, 5093.78, 6300.43, 5098.51, 6258.3, 5105.11, 6216.5, 5113.58, 6175.12, 5123.9, 6134.24, 5136.04, 6093.94, 5149.99, 6054.3, 5165.71, 6015.39, 5183.18, 5977.32, 5202.36, 5941.56, 5222.36, 5906.71, 5243.86, 5872.8, 5266.83, 5839.9, 5291.22, 5808.07, 5316.99, 5777.37, 5344.1, 5747.86, 5372.49, 5719.58, 5402.12, 5712.37, 5410.35, 5651.51, 5359.28, 5568.99, 5290.04, 5558.83, 5280.17, 5550.87, 5269.81, 5544.5, 5258.4, 5539.86, 5246.18, 5537.03, 5233.43, 5536, 5219.3, 5536, 5120, 5536, 4870, 5700, 4870, 5959.33, 4870, 6218.67, 4870, 6440, 4870 } },
		{ id = "B09", kind = "yard", lot = { 5738.57, 5471.49, 5763.87, 5442.62, 5790.38, 5414.84, 5818.05, 5388.23, 5846.83, 5362.81, 5876.66, 5338.65, 5907.5, 5315.78, 5939.29, 5294.25, 5971.97, 5274.1, 5979.29, 5270, 6018.89, 5344.48, 6063.86, 5429.05, 6057.17, 5432.83, 6025.38, 5453.09, 5994.69, 5474.98, 5965.19, 5498.44, 5951.07, 5510.93, 5936.96, 5523.42, 5910.07, 5549.84, 5884.6, 5577.63, 5860.63, 5606.72, 5856.06, 5612.9, 5777.6, 5557.96, 5708.51, 5509.59, 5713.99, 5502.12 } },
		{ id = "B10", kind = "lagoonhead", lot = { 5673.81, 5456.32, 5666.38, 5465.58, 5641.61, 5499.36, 5618.33, 5534.2, 5596.59, 5570.03, 5576.44, 5606.76, 5557.91, 5644.35, 5541.04, 5682.7, 5536.73, 5693.79, 5446.19, 5660.84, 5399.86, 5643.99, 5328.07, 5617.87, 5258.9, 5592.7, 5209.54, 5574.74, 5191.74, 5568.84, 5173.2, 5563.88, 5154.41, 5560, 5135.42, 5557.22, 5116.3, 5555.55, 5097.55, 5555, 5050, 5555, 5050, 5492.5, 5050, 5400.79, 5051.41, 5373.87, 5055.5, 5348.03, 5062.28, 5322.76, 5071.65, 5298.33, 5083.53, 5275.02, 5097.78, 5253.08, 5114.24, 5232.74, 5132.74, 5214.24, 5153.08, 5197.78, 5175.02, 5183.53, 5198.33, 5171.65, 5222.76, 5162.28, 5248.03, 5155.5, 5273.87, 5151.41, 5300.79, 5150, 5403, 5150, 5476, 5150, 5476, 5221.48, 5477.51, 5242.14, 5482.23, 5263.44, 5489.98, 5283.82, 5500.61, 5302.86, 5513.89, 5320.17, 5528.75, 5334.6, 5612.94, 5405.24 } },
		{ id = "B11", kind = "carpark", lot = { 5582.25, 5742.27, 5596.48, 5705.66, 5612.3, 5669.7, 5629.67, 5634.47, 5648.57, 5600.03, 5668.95, 5566.45, 5674.1, 5558.74, 5743.18, 5607.11, 5821.68, 5662.07, 5816.19, 5670.39, 5796.06, 5704.94, 5777.89, 5740.54, 5761.71, 5777.11, 5747.59, 5814.51, 5741.58, 5833.57, 5735.57, 5852.64, 5725.68, 5891.37, 5717.96, 5930.6, 5712.43, 5970.2, 5709.1, 6010.04, 5708.83, 6020, 5613, 6020, 5528.66, 6020, 5528.86, 6010.75, 5531.43, 5971.58, 5535.7, 5932.56, 5541.67, 5893.77, 5549.33, 5855.26, 5558.66, 5817.13, 5569.64, 5779.45 } },
		{ id = "B12", kind = "lido", lot = { 5516.21, 5750.17, 5512.4, 5761.41, 5500.68, 5801.61, 5490.74, 5842.28, 5482.57, 5883.35, 5476.2, 5924.73, 5471.64, 5966.36, 5468.91, 6008.14, 5468.65, 6020, 5378.5, 6020, 5323, 6020, 5259, 6020, 5173, 6020, 5139.5, 6020, 5050, 6020, 5050, 5895, 5050, 5740, 5050, 5615, 5096.68, 5615, 5112.81, 5615.47, 5128.45, 5616.84, 5143.99, 5619.11, 5159.36, 5622.29, 5174.53, 5626.35, 5189.85, 5631.42, 5238.38, 5649.08, 5307.56, 5674.25, 5379.34, 5700.37, 5425.68, 5717.23 } },
		{ id = "B13", kind = "waterfront", lot = { 5468.66, 6080, 5468.93, 6092.52, 5471.76, 6134.97, 5476.46, 6177.24, 5478.4, 6189.62, 5388.5, 6205.72, 5335.02, 6215.3, 5269.73, 6226.99, 5187.37, 6241.75, 5151.39, 6248.19, 5135.17, 6250.6, 5119.29, 6252.02, 5102.9, 6252.5, 5085.76, 6252.5, 5021.6, 6252.5, 5021.9, 6246.64, 5027.1, 6209.96, 5034.45, 6171.95, 5042.1, 6132.46, 5047.88, 6091.64, 5048.48, 6080, 5139.5, 6080, 5173, 6080, 5259, 6080, 5323, 6080, 5378.5, 6080 } },
		{ id = "B14", kind = "garden", lot = { 5542.1, 6208.66, 5535.95, 6169.29, 5531.54, 6129.65, 5528.89, 6089.87, 5528.67, 6080, 5613, 6080, 5708.84, 6080, 5709.13, 6090.47, 5712.54, 6130.81, 5718.22, 6170.9, 5726.13, 6210.61, 5731.2, 6230.2, 5736.27, 6249.8, 5748.59, 6288.37, 5763.07, 6326.18, 5779.64, 6363.12, 5784.46, 6372.42, 5700.64, 6418.88, 5626.92, 6459.74, 5621.22, 6448.87, 5603.38, 6410.54, 5587.36, 6371.41, 5573.19, 6331.57, 5560.91, 6291.11, 5550.54, 6250.12 } },
		{ id = "B15", kind = "lagoonhead", lot = { 5489.01, 6248.67, 5492.02, 6263.46, 5503.08, 6307.19, 5516.18, 6350.35, 5531.3, 6392.84, 5548.39, 6434.58, 5567.42, 6475.47, 5588.33, 6515.36, 5606.85, 6547.31, 5626.54, 6578.46, 5647.42, 6608.84, 5669.45, 6638.39, 5673.75, 6643.73, 5612.94, 6694.76, 5528.75, 6765.4, 5513.89, 6779.83, 5500.61, 6797.14, 5489.98, 6816.18, 5482.23, 6836.56, 5477.51, 6857.86, 5476, 6878.52, 5476, 6950, 5403, 6950, 5300.79, 6950, 5273.87, 6948.59, 5248.03, 6944.5, 5222.76, 6937.72, 5198.33, 6928.35, 5175.02, 6916.47, 5153.08, 6902.22, 5132.74, 6885.76, 5114.24, 6867.26, 5097.78, 6846.92, 5083.53, 6824.98, 5071.65, 6801.67, 5062.28, 6777.24, 5055.5, 6751.97, 5051.41, 6726.13, 5050, 6699.21, 5050, 6607.5, 5050, 6514.22, 5047.88, 6473.36, 5042.1, 6432.54, 5034.45, 6393.05, 5027.1, 6355.04, 5021.9, 6318.36, 5021.6, 6312.5, 5085.76, 6312.5, 5103.79, 6312.5, 5122.83, 6311.94, 5142.25, 6310.21, 5161.09, 6307.41, 5197.95, 6300.81, 5280.31, 6286.05, 5345.6, 6274.36, 5399.08, 6264.78 } },
		{ id = "B16", kind = "court", lot = { 5738.55, 6628.48, 5716.86, 6601.61, 5696.21, 6573.91, 5676.64, 6545.43, 5658.18, 6516.22, 5655.9, 6512.29, 5729.73, 6471.36, 5813.47, 6424.94, 5816.57, 6430.21, 5836.41, 6460.4, 5857.74, 6489.56, 5880.5, 6517.61, 5904.65, 6544.48, 5930.11, 6570.11, 5956.82, 6594.42, 5961.54, 6598.31, 5902.6, 6673.76, 5850.66, 6740.24, 5844.7, 6735.38, 5816.51, 6710.35, 5789.39, 6684.17, 5763.4, 6656.87 } },
		{ id = "B17", kind = "resort", lot = { 5712.36, 6689.66, 5719.08, 6697.33, 5746.81, 6726.45, 5775.73, 6754.39, 5805.8, 6781.08, 5836.97, 6806.51, 5870.98, 6831.88, 5906.08, 6855.74, 5942.2, 6878.02, 5979.28, 6898.68, 6017.23, 6917.69, 6055.98, 6935, 6095.46, 6950.57, 6135.59, 6964.39, 6176.3, 6976.42, 6217.49, 6986.64, 6259.1, 6995.03, 6301.03, 7001.57, 6343.22, 7006.26, 6385.57, 7009.07, 6427.67, 7010, 6440, 7010, 6440, 7230, 6235, 7230, 5992, 7230, 5749, 7230, 5536, 7230, 5536, 6980, 5536, 6880.7, 5537.03, 6866.57, 5539.86, 6853.82, 5544.5, 6841.6, 5550.87, 6830.19, 5558.83, 6819.83, 5568.99, 6809.96, 5651.51, 6740.72 } },
		{ id = "B18", kind = "verge", lot = { 5476, 5090, 5403, 5090, 5299.21, 5090, 5267.59, 5091.66, 5235.54, 5096.73, 5204.19, 5105.13, 5173.89, 5116.76, 5144.98, 5131.5, 5117.76, 5149.17, 5092.54, 5169.59, 5069.59, 5192.54, 5049.17, 5217.76, 5031.5, 5244.98, 5016.76, 5273.89, 5005.13, 5304.19, 4996.73, 5335.54, 4991.66, 5367.59, 4990, 5399.21, 4990, 5492.5, 4990, 5555, 4770, 5555, 4770, 5404.59, 4788.64, 5262.98, 4841.53, 5135.3, 4925.66, 5025.66, 5035.3, 4941.53, 5162.98, 4888.64, 5304.59, 4870, 5476, 4870 } },
		{ id = "B19", kind = "verge", lot = { 4990, 5615, 4990, 5740, 4990, 5895, 4990, 6012, 4770, 6012, 4770, 5817.5, 4770, 5615 } },
		{ id = "B20", kind = "verge", lot = { 4987.8, 6088, 4982.9, 6122.54, 4975.55, 6160.55, 4967.9, 6200.04, 4962.12, 6240.86, 4959.96, 6282.5, 4962.12, 6324.14, 4967.9, 6364.96, 4975.55, 6404.45, 4982.9, 6442.46, 4988.1, 6479.14, 4988.4, 6485, 4770, 6485, 4770, 6282.5, 4770, 6088 } },
		{ id = "B21", kind = "verge", lot = { 4990, 6545, 4990, 6607.5, 4990, 6700.79, 4991.66, 6732.41, 4996.73, 6764.46, 5005.13, 6795.81, 5016.76, 6826.11, 5031.5, 6855.02, 5049.17, 6882.24, 5069.59, 6907.46, 5092.54, 6930.41, 5117.76, 6950.83, 5144.98, 6968.5, 5173.89, 6983.24, 5204.19, 6994.87, 5235.54, 7003.27, 5267.59, 7008.34, 5299.21, 7010, 5403, 7010, 5476, 7010, 5476, 7230, 5304.59, 7230, 5162.98, 7211.36, 5035.3, 7158.47, 4925.66, 7074.34, 4841.53, 6964.7, 4789.61, 6839.36, 4771.93, 6545 } },
	}
	-- the sidewalks: each piece's kerb k0 k1 and inner l1 l0 (0.8 top, as the city's); b = over the lagoon (a bridge's walk:
	-- its inner edge gets the parapet)
	Z3.walks = {
		{ 6447.96, 5561.77, 6374.37, 5558.77, 6364.8, 5548.49, 6438, 5551.42 },
		{ 6368.71, 5562.56, 6338.52, 5567.21, 6335.97, 5553.44, 6367.3, 5548.62 },
		{ 6338.52, 5567.21, 6309.21, 5573.57, 6305.82, 5559.98, 6335.97, 5553.44 },
		{ 6309.21, 5573.57, 6280.35, 5581.71, 6276.14, 5568.36, 6305.82, 5559.98 },
		{ 6280.35, 5581.71, 6252.04, 5591.6, 6247.02, 5578.52, 6276.14, 5568.36 },
		{ 6252.04, 5591.6, 6224.38, 5603.2, 6218.57, 5590.45, 6247.02, 5578.52 },
		{ 6224.38, 5603.2, 6213.64, 5608.5, 6217.83, 5590.82, 6218.57, 5590.45 },
		{ 6213.64, 5608.5, 6170.43, 5527.23, 6181.02, 5521.6, 6217.83, 5590.82 },
		{ 6170.43, 5527.23, 6115.26, 5423.49, 6125.86, 5417.85, 6181.02, 5521.6 },
		{ 6115.26, 5423.49, 6015.92, 5236.66, 6032.28, 5241.86, 6125.86, 5417.85 },
		{ 6015.92, 5236.66, 6036.03, 5226.54, 6041.19, 5237.37, 6032.28, 5241.86 },
		{ 6036.03, 5226.54, 6072.99, 5209.94, 6077.66, 5221, 6041.19, 5237.37 },
		{ 6072.99, 5209.94, 6110.65, 5195, 6114.82, 5206.25, 6077.66, 5221 },
		{ 6110.65, 5195, 6148.93, 5181.75, 6152.6, 5193.18, 6114.82, 5206.25 },
		{ 6148.93, 5181.75, 6187.77, 5170.21, 6190.93, 5181.79, 6152.6, 5193.18 },
		{ 6187.77, 5170.21, 6227.08, 5160.41, 6229.72, 5172.12, 6190.93, 5181.79 },
		{ 6227.08, 5160.41, 6266.78, 5152.37, 6268.91, 5164.18, 6229.72, 5172.12 },
		{ 6266.78, 5152.37, 6306.81, 5146.09, 6308.4, 5157.99, 6268.91, 5164.18 },
		{ 6306.81, 5146.09, 6347.07, 5141.6, 6348.14, 5153.56, 6308.4, 5157.99 },
		{ 6347.07, 5141.6, 6387.39, 5138.91, 6387.85, 5150.91, 6348.14, 5153.56 },
		{ 6387.39, 5138.91, 6452, 5138.26, 6438, 5150.4, 6387.85, 5150.91 },
		{ 6452, 5138.26, 6452, 5565.97, 6438, 5551.42, 6438, 5150.4 },
		{ 6221.89, 5662.4, 6245.95, 5650.54, 6251.76, 5663.28, 6228.46, 5674.77 },
		{ 6245.95, 5650.54, 6270.68, 5640.17, 6275.7, 5653.25, 6251.76, 5663.28 },
		{ 6270.68, 5640.17, 6295.99, 5631.33, 6300.21, 5644.69, 6275.7, 5653.25 },
		{ 6295.99, 5631.33, 6321.8, 5624.05, 6325.19, 5637.64, 6300.21, 5644.69 },
		{ 6321.8, 5624.05, 6348, 5618.36, 6350.55, 5632.14, 6325.19, 5637.64 },
		{ 6348, 5618.36, 6373.11, 5614.5, 6374.07, 5628.52, 6350.55, 5632.14 },
		{ 6373.41, 5618.81, 6402.15, 5612.05, 6403.09, 5621.67, 6374.07, 5628.52 },
		{ 6402.26, 5613.17, 6448.27, 5608.59, 6438, 5619.51, 6403.09, 5621.67 },
		{ 6452, 5604.63, 6452, 6050, 6438, 6050, 6438, 5619.51 },
		{ 6452, 6050, 6452, 6495.37, 6438, 6480.49, 6438, 6050 },
		{ 6448.27, 6491.41, 6402.26, 6486.83, 6403.09, 6478.33, 6438, 6480.49 },
		{ 6402.15, 6487.95, 6373.41, 6481.19, 6374.07, 6471.48, 6403.09, 6478.33 },
		{ 6373.11, 6485.5, 6348, 6481.64, 6350.55, 6467.86, 6374.07, 6471.48 },
		{ 6348, 6481.64, 6321.8, 6475.95, 6325.19, 6462.36, 6350.55, 6467.86 },
		{ 6321.8, 6475.95, 6295.99, 6468.67, 6300.21, 6455.31, 6325.19, 6462.36 },
		{ 6295.99, 6468.67, 6270.68, 6459.83, 6275.7, 6446.75, 6300.21, 6455.31 },
		{ 6270.68, 6459.83, 6245.95, 6449.46, 6251.76, 6436.72, 6275.7, 6446.75 },
		{ 6245.95, 6449.46, 6221.89, 6437.59, 6228.46, 6425.22, 6251.76, 6436.72 },
		{ 6221.89, 6437.59, 6199.72, 6424.97, 6207, 6413, 6228.46, 6425.22 },
		{ 6199.72, 6424.97, 6178.3, 6411.06, 6186.27, 6399.54, 6207, 6413 },
		{ 6178.3, 6411.06, 6157.73, 6395.92, 6166.35, 6384.89, 6186.27, 6399.54 },
		{ 6157.73, 6395.92, 6138.35, 6379.87, 6147.59, 6369.34, 6166.35, 6384.89 },
		{ 6138.35, 6379.87, 6119.92, 6362.73, 6129.75, 6352.75, 6147.59, 6369.34 },
		{ 6119.92, 6362.73, 6102.5, 6344.55, 6112.89, 6335.16, 6129.75, 6352.75 },
		{ 6102.5, 6344.55, 6086.15, 6325.41, 6097.06, 6316.63, 6112.89, 6335.16 },
		{ 6086.15, 6325.41, 6070.93, 6305.37, 6082.32, 6297.22, 6097.06, 6316.63 },
		{ 6070.93, 6305.37, 6056.88, 6284.48, 6068.72, 6277, 6082.32, 6297.22 },
		{ 6056.88, 6284.48, 6044.07, 6262.86, 6056.33, 6256.09, 6068.72, 6277 },
		{ 6044.07, 6262.86, 6031.37, 6238.12, 6044.02, 6232.12, 6056.33, 6256.09 },
		{ 6031.37, 6238.12, 6020.26, 6212.67, 6033.27, 6207.48, 6044.02, 6232.12 },
		{ 6020.26, 6212.67, 6010.8, 6186.56, 6024.11, 6182.21, 6033.27, 6207.48 },
		{ 6010.8, 6186.56, 6003, 6159.91, 6016.56, 6156.41, 6024.11, 6182.21 },
		{ 6003, 6159.91, 5996.9, 6132.82, 6010.65, 6130.18, 6016.56, 6156.41 },
		{ 5996.9, 6132.82, 5992.52, 6105.4, 6006.42, 6103.63, 6010.65, 6130.18 },
		{ 5992.52, 6105.4, 5989.89, 6077.76, 6003.87, 6076.87, 6006.42, 6103.63 },
		{ 5989.89, 6077.76, 5989.01, 6049.99, 6003.02, 6049.98, 6003.87, 6076.87 },
		{ 5989.01, 6049.99, 5989.83, 6023.2, 6003.81, 6024.06, 6003.02, 6049.98 },
		{ 5989.83, 6023.2, 5992.28, 5996.5, 6006.19, 5998.21, 6003.81, 6024.06 },
		{ 5992.28, 5996.5, 5996.36, 5970, 6010.14, 5972.55, 6006.19, 5998.21 },
		{ 5996.36, 5970, 6002.05, 5943.8, 6015.64, 5947.19, 6010.14, 5972.55 },
		{ 6002.05, 5943.8, 6009.33, 5917.99, 6022.69, 5922.21, 6015.64, 5947.19 },
		{ 6009.33, 5917.99, 6018.17, 5892.68, 6031.25, 5897.7, 6022.69, 5922.21 },
		{ 6018.17, 5892.68, 6028.54, 5867.95, 6041.28, 5873.76, 6031.25, 5897.7 },
		{ 6028.54, 5867.95, 6040.4, 5843.91, 6052.76, 5850.48, 6041.28, 5873.76 },
		{ 6040.4, 5843.91, 6053.7, 5820.63, 6065.64, 5827.95, 6052.76, 5850.48 },
		{ 6053.7, 5820.63, 6068.41, 5798.2, 6079.89, 5806.22, 6065.64, 5827.95 },
		{ 6068.41, 5798.2, 6083.85, 5777.47, 6094.83, 5786.17, 6079.89, 5806.22 },
		{ 6083.85, 5777.47, 6100.49, 5757.69, 6110.94, 5767.01, 6094.83, 5786.17 },
		{ 6100.49, 5757.69, 6118.27, 5738.91, 6128.15, 5748.84, 6110.94, 5767.01 },
		{ 6118.27, 5738.91, 6137.12, 5721.22, 6146.4, 5731.71, 6128.15, 5748.84 },
		{ 6137.12, 5721.22, 6156.98, 5704.66, 6165.62, 5715.68, 6146.4, 5731.71 },
		{ 6156.98, 5704.66, 6177.78, 5689.31, 6185.76, 5700.81, 6165.62, 5715.68 },
		{ 6177.78, 5689.31, 6199.45, 5675.2, 6206.74, 5687.16, 6185.76, 5700.81 },
		{ 6199.45, 5675.2, 6221.89, 5662.4, 6228.46, 5674.77, 6206.74, 5687.16 },
		{ 6172.36, 5630.79, 6148.13, 5646.56, 6140.14, 5635.05, 6165.07, 5618.83 },
		{ 6148.13, 5646.56, 6124.86, 5663.74, 6116.21, 5652.72, 6140.14, 5635.05 },
		{ 6124.86, 5663.74, 6102.65, 5682.25, 6093.37, 5671.76, 6116.21, 5652.72 },
		{ 6102.65, 5682.25, 6081.56, 5702.05, 6071.68, 5692.12, 6093.37, 5671.76 },
		{ 6081.56, 5702.05, 6061.68, 5723.04, 6051.23, 5713.72, 6071.68, 5692.12 },
		{ 6061.68, 5723.04, 6043.06, 5745.18, 6032.08, 5736.48, 6051.23, 5713.72 },
		{ 6036.55, 5753.93, 5961.17, 5701.15, 5968.05, 5691.32, 6032.25, 5736.27 },
		{ 5961.17, 5701.15, 5875.14, 5640.91, 5888.83, 5635.85, 5968.05, 5691.32 },
		{ 5875.14, 5640.91, 5885.85, 5626.43, 5892.16, 5631.35, 5888.83, 5635.85 },
		{ 5885.85, 5626.43, 5908.76, 5598.63, 5914.8, 5603.88, 5892.16, 5631.35 },
		{ 5908.76, 5598.63, 5933.1, 5572.08, 5938.85, 5577.64, 5914.8, 5603.88 },
		{ 5933.1, 5572.08, 5958.79, 5546.83, 5964.25, 5552.68, 5938.85, 5577.64 },
		{ 5958.79, 5546.83, 5972.28, 5534.9, 5977.58, 5540.89, 5964.25, 5552.68 },
		{ 5972.28, 5534.9, 5985.76, 5522.96, 5990.91, 5529.1, 5977.58, 5540.89 },
		{ 5985.76, 5522.96, 6013.95, 5500.54, 6018.77, 5506.93, 5990.91, 5529.1 },
		{ 6013.95, 5500.54, 6043.28, 5479.63, 6047.75, 5486.26, 6018.77, 5506.93 },
		{ 6043.28, 5479.63, 6073.66, 5460.27, 6077.78, 5467.13, 6047.75, 5486.26 },
		{ 6073.66, 5460.27, 6089.33, 5451.4, 6082.64, 5464.38, 6077.78, 5467.13 },
		{ 6089.33, 5451.4, 6138.64, 5544.13, 6128.04, 5549.77, 6082.64, 5464.38 },
		{ 6138.64, 5544.13, 6181.84, 5625.38, 6164.84, 5618.96, 6128.04, 5549.77 },
		{ 6015.91, 5783.43, 6009.34, 5793.45, 5997.4, 5786.13, 5997.86, 5785.43 },
		{ 6009.34, 5793.45, 5994.46, 5819.48, 5982.09, 5812.91, 5997.4, 5786.13 },
		{ 5994.46, 5819.48, 5981.2, 5846.38, 5968.45, 5840.57, 5982.09, 5812.91 },
		{ 5981.2, 5846.38, 5969.6, 5874.04, 5956.52, 5869.02, 5968.45, 5840.57 },
		{ 5969.6, 5874.04, 5959.71, 5902.35, 5946.36, 5898.14, 5956.52, 5869.02 },
		{ 5959.71, 5902.35, 5951.57, 5931.21, 5937.98, 5927.82, 5946.36, 5898.14 },
		{ 5951.57, 5931.21, 5945.21, 5960.52, 5931.44, 5957.97, 5937.98, 5927.82 },
		{ 5945.21, 5960.52, 5940.65, 5990.16, 5926.75, 5988.45, 5931.44, 5957.97 },
		{ 5940.65, 5990.16, 5937.9, 6020.02, 5923.92, 6019.17, 5926.75, 5988.45 },
		{ 5937.9, 6020.02, 5937.54, 6032, 5923.9, 6020, 5923.92, 6019.17 },
		{ 5937.54, 6032, 5845.5, 6032, 5845.5, 6020, 5923.9, 6020 },
		{ 5845.5, 6032, 5740.5, 6032, 5748.84, 6020, 5845.5, 6020 },
		{ 5740.5, 6032, 5741.07, 6011.81, 5749.06, 6012.26, 5748.84, 6020 },
		{ 5741.07, 6011.81, 5744.24, 5973.74, 5752.2, 5974.63, 5749.06, 6012.26 },
		{ 5744.24, 5973.74, 5749.53, 5935.91, 5757.42, 5937.24, 5752.2, 5974.63 },
		{ 5749.53, 5935.91, 5756.91, 5898.43, 5764.72, 5900.19, 5757.42, 5937.24 },
		{ 5756.91, 5898.43, 5766.36, 5861.41, 5774.05, 5863.61, 5764.72, 5900.19 },
		{ 5766.36, 5861.41, 5772.1, 5843.2, 5779.73, 5845.6, 5774.05, 5863.61 },
		{ 5772.1, 5843.2, 5777.84, 5824.98, 5785.41, 5827.6, 5779.73, 5845.6 },
		{ 5777.84, 5824.98, 5791.34, 5789.24, 5798.74, 5792.27, 5785.41, 5827.6 },
		{ 5791.34, 5789.24, 5806.79, 5754.3, 5814.02, 5757.74, 5798.74, 5792.27 },
		{ 5806.79, 5754.3, 5824.16, 5720.28, 5831.19, 5724.11, 5814.02, 5757.74 },
		{ 5824.16, 5720.28, 5843.39, 5687.27, 5850.19, 5691.49, 5831.19, 5724.11 },
		{ 5843.39, 5687.27, 5854.51, 5670.41, 5854.46, 5685.02, 5850.19, 5691.49 },
		{ 5854.51, 5670.41, 5940.52, 5730.64, 5933.64, 5740.47, 5854.46, 5685.02 },
		{ 5940.52, 5730.64, 6015.91, 5783.43, 5997.86, 5785.43, 5933.64, 5740.47 },
		{ 5937.56, 6068, 5937.97, 6081.04, 5923.99, 6081.93, 5923.93, 6080 },
		{ 5937.97, 6081.04, 5940.91, 6111.97, 5927.02, 6113.73, 5923.99, 6081.93 },
		{ 5940.91, 6111.97, 5945.81, 6142.64, 5932.05, 6145.28, 5927.02, 6113.73 },
		{ 5945.81, 6142.64, 5952.63, 6172.94, 5939.07, 6176.45, 5932.05, 6145.28 },
		{ 5952.63, 6172.94, 5961.35, 6202.75, 5948.04, 6207.11, 5939.07, 6176.45 },
		{ 5961.35, 6202.75, 5971.94, 6231.95, 5958.93, 6237.14, 5948.04, 6207.11 },
		{ 5971.94, 6231.95, 5984.36, 6260.42, 5971.7, 6266.42, 5958.93, 6237.14 },
		{ 5984.36, 6260.42, 5990.32, 6272.03, 5972.59, 6268.14, 5971.7, 6266.42 },
		{ 5990.32, 6272.03, 5909.81, 6316.66, 5903.99, 6306.16, 5972.59, 6268.14 },
		{ 5909.81, 6316.66, 5817.98, 6367.56, 5819.46, 6353.02, 5903.99, 6306.16 },
		{ 5817.98, 6367.56, 5808.47, 6349.2, 5815.68, 6345.72, 5819.46, 6353.02 },
		{ 5808.47, 6349.2, 5792.63, 6313.9, 5800.02, 6310.83, 5815.68, 6345.72 },
		{ 5792.63, 6313.9, 5778.8, 6277.77, 5786.35, 6275.12, 5800.02, 6310.83 },
		{ 5778.8, 6277.77, 5767.03, 6240.92, 5774.71, 6238.7, 5786.35, 6275.12 },
		{ 5767.03, 6240.92, 5762.18, 6222.19, 5769.93, 6220.19, 5774.71, 6238.7 },
		{ 5762.18, 6222.19, 5757.34, 6203.46, 5765.14, 6201.68, 5769.93, 6220.19 },
		{ 5757.34, 6203.46, 5749.77, 6165.53, 5757.66, 6164.18, 5765.14, 6201.68 },
		{ 5749.77, 6165.53, 5744.35, 6127.22, 5752.3, 6126.32, 5757.66, 6164.18 },
		{ 5744.35, 6127.22, 5741.09, 6088.67, 5749.08, 6088.22, 5752.3, 6126.32 },
		{ 5741.09, 6088.67, 5740.51, 6068, 5748.85, 6080, 5749.08, 6088.22 },
		{ 5740.51, 6068, 5845.5, 6068, 5845.5, 6080, 5748.85, 6080 },
		{ 5845.5, 6068, 5937.56, 6068, 5923.93, 6080, 5845.5, 6080 },
		{ 6012.9, 6312.27, 6028.62, 6335.63, 6017.22, 6343.78, 6001.06, 6319.75 },
		{ 6028.62, 6335.63, 6045.64, 6358.05, 6034.74, 6366.84, 6017.22, 6343.78 },
		{ 6045.64, 6358.05, 6063.93, 6379.46, 6053.54, 6388.86, 6034.74, 6366.84 },
		{ 6063.93, 6379.46, 6083.41, 6399.78, 6073.58, 6409.76, 6053.54, 6388.86 },
		{ 6083.41, 6399.78, 6104.02, 6418.96, 6094.78, 6429.48, 6073.58, 6409.76 },
		{ 6111.84, 6425.43, 6055.19, 6497.93, 6045.74, 6490.55, 6093.97, 6428.81 },
		{ 6055.19, 6497.93, 5990.52, 6580.71, 5986.18, 6566.78, 6045.74, 6490.55 },
		{ 5990.52, 6580.71, 5977.77, 6570.22, 5983, 6564.17, 5986.18, 6566.78 },
		{ 5977.77, 6570.22, 5952.24, 6546.98, 5957.78, 6541.2, 5983, 6564.17 },
		{ 5952.24, 6546.98, 5927.91, 6522.5, 5933.73, 6517, 5957.78, 6541.2 },
		{ 5927.91, 6522.5, 5904.84, 6496.82, 5910.93, 6491.62, 5933.73, 6517 },
		{ 5904.84, 6496.82, 5883.09, 6470.02, 5889.43, 6465.13, 5910.93, 6491.62 },
		{ 5883.09, 6470.02, 5862.71, 6442.16, 5869.29, 6437.59, 5889.43, 6465.13 },
		{ 5862.71, 6442.16, 5843.75, 6413.31, 5850.55, 6409.08, 5869.29, 6437.59 },
		{ 5843.75, 6413.31, 5835.39, 6399.07, 5848.47, 6405.54, 5850.55, 6409.08 },
		{ 5835.39, 6399.07, 5927.26, 6348.14, 5933.08, 6358.64, 5848.47, 6405.54 },
		{ 5927.26, 6348.14, 6007.73, 6303.54, 6001.6, 6320.66, 5933.08, 6358.64 },
		{ 6148.71, 6453.84, 6172.67, 6469.4, 6165.38, 6481.36, 6140.75, 6465.36 },
		{ 6172.67, 6469.4, 6197.5, 6483.55, 6190.93, 6495.92, 6165.38, 6481.36 },
		{ 6197.5, 6483.55, 6224.38, 6496.8, 6218.57, 6509.55, 6190.93, 6495.92 },
		{ 6224.38, 6496.8, 6252.04, 6508.4, 6247.02, 6521.48, 6218.57, 6509.55 },
		{ 6252.04, 6508.4, 6280.35, 6518.29, 6276.14, 6531.64, 6247.02, 6521.48 },
		{ 6280.35, 6518.29, 6309.21, 6526.43, 6305.82, 6540.02, 6276.14, 6531.64 },
		{ 6309.21, 6526.43, 6338.52, 6532.79, 6335.97, 6546.56, 6305.82, 6540.02 },
		{ 6338.52, 6532.79, 6368.71, 6537.44, 6367.3, 6551.38, 6335.97, 6546.56 },
		{ 6374.37, 6541.23, 6447.96, 6538.23, 6438, 6548.58, 6364.8, 6551.51 },
		{ 6452, 6534.03, 6452, 6961.74, 6438, 6949.6, 6438, 6548.58 },
		{ 6452, 6961.74, 6387.58, 6961.1, 6388.04, 6949.1, 6438, 6949.6 },
		{ 6387.58, 6961.1, 6347.46, 6958.43, 6348.52, 6946.48, 6388.04, 6949.1 },
		{ 6347.46, 6958.43, 6307.38, 6953.98, 6308.97, 6942.09, 6348.52, 6946.48 },
		{ 6307.38, 6953.98, 6267.54, 6947.77, 6269.66, 6935.95, 6308.97, 6942.09 },
		{ 6267.54, 6947.77, 6228.02, 6939.8, 6230.65, 6928.09, 6269.66, 6935.95 },
		{ 6228.02, 6939.8, 6188.88, 6930.09, 6192.03, 6918.51, 6230.65, 6928.09 },
		{ 6188.88, 6930.09, 6150.22, 6918.66, 6153.87, 6907.23, 6192.03, 6918.51 },
		{ 6150.22, 6918.66, 6112.09, 6905.53, 6116.25, 6894.27, 6153.87, 6907.23 },
		{ 6112.09, 6905.53, 6074.59, 6890.74, 6079.24, 6879.67, 6116.25, 6894.27 },
		{ 6074.59, 6890.74, 6037.77, 6874.29, 6042.91, 6863.44, 6079.24, 6879.67 },
		{ 6037.77, 6874.29, 6001.72, 6856.24, 6007.33, 6845.63, 6042.91, 6863.44 },
		{ 6001.72, 6856.24, 5966.5, 6836.61, 5972.57, 6826.26, 6007.33, 6845.63 },
		{ 5966.5, 6836.61, 5932.18, 6815.44, 5938.71, 6805.37, 5972.57, 6826.26 },
		{ 5932.18, 6815.44, 5898.83, 6792.78, 5905.8, 6783, 5938.71, 6805.37 },
		{ 5898.83, 6792.78, 5880.95, 6779.43, 5897.96, 6777.15, 5905.8, 6783 },
		{ 5880.95, 6779.43, 6011.22, 6612.69, 6020.68, 6620.08, 5897.96, 6777.15 },
		{ 6011.22, 6612.69, 6083.56, 6520.1, 6093.02, 6527.49, 6020.68, 6620.08 },
		{ 6083.56, 6520.1, 6140.21, 6447.59, 6141.26, 6465.74, 6093.02, 6527.49 },
		{ 6452, 5102.26, 6386.01, 5102.92, 6385.55, 5090.93, 6452, 5090.26 },
		{ 6386.01, 5102.92, 6343.88, 5105.74, 6342.81, 5093.78, 6385.55, 5090.93 },
		{ 6343.88, 5105.74, 6302.02, 5110.4, 6300.43, 5098.51, 6342.81, 5093.78 },
		{ 6302.02, 5110.4, 6260.42, 5116.92, 6258.3, 5105.11, 6300.43, 5098.51 },
		{ 6260.42, 5116.92, 6219.14, 5125.29, 6216.5, 5113.58, 6258.3, 5105.11 },
		{ 6219.14, 5125.29, 6178.28, 5135.48, 6175.12, 5123.9, 6216.5, 5113.58 },
		{ 6178.28, 5135.48, 6137.91, 5147.47, 6134.24, 5136.04, 6175.12, 5123.9 },
		{ 6137.91, 5147.47, 6098.12, 5161.24, 6093.94, 5149.99, 6134.24, 5136.04 },
		{ 6098.12, 5161.24, 6058.97, 5176.77, 6054.3, 5165.71, 6093.94, 5149.99 },
		{ 6058.97, 5176.77, 6020.55, 5194.02, 6015.39, 5183.18, 6054.3, 5165.71 },
		{ 6020.55, 5194.02, 5982.95, 5212.96, 5977.32, 5202.36, 6015.39, 5183.18 },
		{ 5982.95, 5212.96, 5947.64, 5232.71, 5941.56, 5222.36, 5977.32, 5202.36 },
		{ 5947.64, 5232.71, 5913.22, 5253.94, 5906.71, 5243.86, 5941.56, 5222.36 },
		{ 5913.22, 5253.94, 5879.74, 5276.62, 5872.8, 5266.83, 5906.71, 5243.86 },
		{ 5879.74, 5276.62, 5847.25, 5300.7, 5839.9, 5291.22, 5872.8, 5266.83 },
		{ 5847.25, 5300.7, 5815.82, 5326.16, 5808.07, 5316.99, 5839.9, 5291.22 },
		{ 5815.82, 5326.16, 5785.51, 5352.92, 5777.37, 5344.1, 5808.07, 5316.99 },
		{ 5785.51, 5352.92, 5756.36, 5380.96, 5747.86, 5372.49, 5777.37, 5344.1 },
		{ 5756.36, 5380.96, 5728.44, 5410.22, 5719.58, 5402.12, 5747.86, 5372.49 },
		{ 5728.44, 5410.22, 5713.65, 5427.09, 5712.37, 5410.35, 5719.58, 5402.12 },
		{ 5713.65, 5427.09, 5560.94, 5298.95, 5568.99, 5290.04, 5712.37, 5410.35 },
		{ 5560.94, 5298.95, 5549.84, 5288.17, 5558.83, 5280.17, 5568.99, 5290.04 },
		{ 5549.84, 5288.17, 5540.82, 5276.42, 5550.87, 5269.81, 5558.83, 5280.17 },
		{ 5540.82, 5276.42, 5533.6, 5263.48, 5544.5, 5258.4, 5550.87, 5269.81 },
		{ 5533.6, 5263.48, 5528.33, 5249.63, 5539.86, 5246.18, 5544.5, 5258.4 },
		{ 5528.33, 5249.63, 5525.12, 5235.17, 5537.03, 5233.43, 5539.86, 5246.18 },
		{ 5525.12, 5235.17, 5524, 5219.74, 5536, 5219.3, 5537.03, 5233.43 },
		{ 5524, 5219.74, 5524, 5120, 5530, 5120, 5536, 5219.3 },
		{ 5729.37, 5463.78, 5755.01, 5434.52, 5763.87, 5442.62, 5738.57, 5471.49 },
		{ 5755.01, 5434.52, 5781.87, 5406.37, 5790.38, 5414.84, 5763.87, 5442.62 },
		{ 5781.87, 5406.37, 5809.91, 5379.4, 5818.05, 5388.23, 5790.38, 5414.84 },
		{ 5809.91, 5379.4, 5839.08, 5353.65, 5846.83, 5362.81, 5818.05, 5388.23 },
		{ 5839.08, 5353.65, 5869.31, 5329.17, 5876.66, 5338.65, 5846.83, 5362.81 },
		{ 5869.31, 5329.17, 5900.56, 5305.99, 5907.5, 5315.78, 5876.66, 5338.65 },
		{ 5900.56, 5305.99, 5932.78, 5284.17, 5939.29, 5294.25, 5907.5, 5315.78 },
		{ 5932.78, 5284.17, 5965.89, 5263.75, 5971.97, 5274.1, 5939.29, 5294.25 },
		{ 5965.89, 5263.75, 5984.13, 5253.54, 5979.29, 5270, 5971.97, 5274.1 },
		{ 5984.13, 5253.54, 6078.06, 5430.2, 6063.86, 5429.05, 5979.29, 5270 },
		{ 6078.06, 5430.2, 6061.29, 5439.69, 6057.17, 5432.83, 6063.86, 5429.05 },
		{ 6061.29, 5439.69, 6029.85, 5459.72, 6025.38, 5453.09, 6057.17, 5432.83 },
		{ 6029.85, 5459.72, 5999.51, 5481.37, 5994.69, 5474.98, 6025.38, 5453.09 },
		{ 5999.51, 5481.37, 5970.33, 5504.57, 5965.19, 5498.44, 5994.69, 5474.98 },
		{ 5970.33, 5504.57, 5956.37, 5516.92, 5951.07, 5510.93, 5965.19, 5498.44 },
		{ 5956.37, 5516.92, 5942.41, 5529.27, 5936.96, 5523.42, 5951.07, 5510.93 },
		{ 5942.41, 5529.27, 5915.83, 5555.4, 5910.07, 5549.84, 5936.96, 5523.42 },
		{ 5915.83, 5555.4, 5890.64, 5582.88, 5884.6, 5577.63, 5910.07, 5549.84 },
		{ 5890.64, 5582.88, 5866.93, 5611.65, 5860.63, 5606.72, 5884.6, 5577.63 },
		{ 5866.93, 5611.65, 5855.47, 5627.14, 5856.06, 5612.9, 5860.63, 5606.72 },
		{ 5855.47, 5627.14, 5691.58, 5512.38, 5708.51, 5509.59, 5856.06, 5612.9 },
		{ 5691.58, 5512.38, 5704.47, 5494.81, 5713.99, 5502.12, 5708.51, 5509.59 },
		{ 5704.47, 5494.81, 5729.37, 5463.78, 5738.57, 5471.49, 5713.99, 5502.12 },
		{ 5690.52, 5454.68, 5675.9, 5472.89, 5666.38, 5465.58, 5673.81, 5456.32 },
		{ 5675.9, 5472.89, 5651.44, 5506.25, 5641.61, 5499.36, 5666.38, 5465.58 },
		{ 5651.44, 5506.25, 5628.45, 5540.65, 5618.33, 5534.2, 5641.61, 5499.36 },
		{ 5628.45, 5540.65, 5606.99, 5576.03, 5596.59, 5570.03, 5618.33, 5534.2 },
		{ 5606.99, 5576.03, 5587.09, 5612.31, 5576.44, 5606.76, 5596.59, 5570.03 },
		{ 5587.09, 5612.31, 5568.79, 5649.42, 5557.91, 5644.35, 5576.44, 5606.76 },
		{ 5568.79, 5649.42, 5552.13, 5687.29, 5541.04, 5682.7, 5557.91, 5644.35 },
		{ 5552.13, 5687.29, 5543.65, 5709.1, 5536.71, 5693.82, 5541.04, 5682.7 },
		{ 5543.65, 5709.1, 5188.29, 5580.32, 5191.73, 5568.8, 5536.71, 5693.82, b = true },
		{ 5188.29, 5580.32, 5152.33, 5571.8, 5154.41, 5559.96, 5191.73, 5568.8 },
		{ 5152.33, 5571.8, 5115.65, 5567.51, 5116.38, 5555.52, 5154.41, 5559.96 },
		{ 5115.65, 5567.51, 5038, 5567.1, 5050, 5555.16, 5116.38, 5555.52 },
		{ 5038, 5567.1, 5038, 5400.47, 5050, 5400.79, 5050, 5555.16 },
		{ 5038, 5400.47, 5039.46, 5372.62, 5051.41, 5373.87, 5050, 5400.79 },
		{ 5039.46, 5372.62, 5043.75, 5345.53, 5055.5, 5348.03, 5051.41, 5373.87 },
		{ 5043.75, 5345.53, 5050.85, 5319.05, 5062.28, 5322.76, 5055.5, 5348.03 },
		{ 5050.85, 5319.05, 5060.67, 5293.45, 5071.65, 5298.33, 5062.28, 5322.76 },
		{ 5060.67, 5293.45, 5073.12, 5269.01, 5083.53, 5275.02, 5071.65, 5298.33 },
		{ 5073.12, 5269.01, 5088.06, 5246.01, 5097.78, 5253.08, 5083.53, 5275.02 },
		{ 5088.06, 5246.01, 5105.31, 5224.7, 5114.24, 5232.74, 5097.78, 5253.08 },
		{ 5105.31, 5224.7, 5124.7, 5205.31, 5132.74, 5214.24, 5114.24, 5232.74 },
		{ 5124.7, 5205.31, 5146.01, 5188.06, 5153.08, 5197.78, 5132.74, 5214.24 },
		{ 5146.01, 5188.06, 5169.01, 5173.12, 5175.02, 5183.53, 5153.08, 5197.78 },
		{ 5169.01, 5173.12, 5193.45, 5160.67, 5198.33, 5171.65, 5175.02, 5183.53 },
		{ 5193.45, 5160.67, 5219.05, 5150.85, 5222.76, 5162.28, 5198.33, 5171.65 },
		{ 5219.05, 5150.85, 5245.53, 5143.75, 5248.03, 5155.5, 5222.76, 5162.28 },
		{ 5245.53, 5143.75, 5272.62, 5139.46, 5273.87, 5151.41, 5248.03, 5155.5 },
		{ 5272.62, 5139.46, 5300.47, 5138, 5300.79, 5150, 5273.87, 5151.41 },
		{ 5300.47, 5138, 5488, 5138, 5476, 5150, 5300.79, 5150 },
		{ 5488, 5138, 5488, 5221.05, 5476, 5221.48, 5476, 5150 },
		{ 5488, 5221.05, 5489.41, 5240.4, 5477.51, 5242.14, 5476, 5221.48 },
		{ 5489.41, 5240.4, 5493.75, 5259.99, 5482.23, 5263.44, 5477.51, 5242.14 },
		{ 5493.75, 5259.99, 5500.89, 5278.73, 5489.98, 5283.82, 5482.23, 5263.44 },
		{ 5500.89, 5278.73, 5510.66, 5296.25, 5500.61, 5302.86, 5489.98, 5283.82 },
		{ 5510.66, 5296.25, 5522.87, 5312.17, 5513.89, 5320.17, 5500.61, 5302.86 },
		{ 5522.87, 5312.17, 5536.79, 5325.69, 5528.75, 5334.6, 5513.89, 5320.17 },
		{ 5536.79, 5325.69, 5690.52, 5454.68, 5673.81, 5456.32, 5528.75, 5334.6 },
		{ 5570.97, 5738.17, 5585.39, 5701.07, 5596.48, 5705.66, 5582.25, 5742.27 },
		{ 5585.39, 5701.07, 5601.42, 5664.63, 5612.3, 5669.7, 5596.48, 5705.66 },
		{ 5601.42, 5664.63, 5619.03, 5628.93, 5629.67, 5634.47, 5612.3, 5669.7 },
		{ 5619.03, 5628.93, 5638.17, 5594.03, 5648.57, 5600.03, 5629.67, 5634.47 },
		{ 5638.17, 5594.03, 5658.82, 5560, 5668.95, 5566.45, 5648.57, 5600.03 },
		{ 5658.82, 5560, 5670.93, 5541.87, 5674.1, 5558.74, 5668.95, 5566.45 },
		{ 5670.93, 5541.87, 5834.85, 5656.64, 5821.68, 5662.07, 5674.1, 5558.74 },
		{ 5834.85, 5656.64, 5822.99, 5674.61, 5816.19, 5670.39, 5821.68, 5662.07 },
		{ 5822.99, 5674.61, 5803.09, 5708.77, 5796.06, 5704.94, 5816.19, 5670.39 },
		{ 5803.09, 5708.77, 5785.11, 5743.98, 5777.89, 5740.54, 5796.06, 5704.94 },
		{ 5785.11, 5743.98, 5769.12, 5780.14, 5761.71, 5777.11, 5777.89, 5740.54 },
		{ 5769.12, 5780.14, 5755.16, 5817.13, 5747.59, 5814.51, 5761.71, 5777.11 },
		{ 5755.16, 5817.13, 5749.21, 5835.98, 5741.58, 5833.57, 5747.59, 5814.51 },
		{ 5749.21, 5835.98, 5743.27, 5854.83, 5735.57, 5852.64, 5741.58, 5833.57 },
		{ 5743.27, 5854.83, 5733.49, 5893.14, 5725.68, 5891.37, 5735.57, 5852.64 },
		{ 5733.49, 5893.14, 5725.85, 5931.93, 5717.96, 5930.6, 5725.68, 5891.37 },
		{ 5725.85, 5931.93, 5720.38, 5971.08, 5712.43, 5970.2, 5717.96, 5930.6 },
		{ 5720.38, 5971.08, 5717.09, 6010.48, 5709.1, 6010.04, 5712.43, 5970.2 },
		{ 5717.09, 6010.48, 5716.5, 6032, 5708.83, 6020, 5709.1, 6010.04 },
		{ 5716.5, 6032, 5516.4, 6032, 5528.66, 6020, 5708.83, 6020 },
		{ 5516.4, 6032, 5516.87, 6010.23, 5528.86, 6010.75, 5528.66, 6020 },
		{ 5516.87, 6010.23, 5519.47, 5970.54, 5531.43, 5971.58, 5528.86, 6010.75 },
		{ 5519.47, 5970.54, 5523.8, 5931, 5535.7, 5932.56, 5531.43, 5971.58 },
		{ 5523.8, 5931, 5529.85, 5891.68, 5541.67, 5893.77, 5535.7, 5932.56 },
		{ 5529.85, 5891.68, 5537.61, 5852.67, 5549.33, 5855.26, 5541.67, 5893.77 },
		{ 5537.61, 5852.67, 5547.06, 5814.03, 5558.66, 5817.13, 5549.33, 5855.26 },
		{ 5547.06, 5814.03, 5558.19, 5775.84, 5569.64, 5779.45, 5558.66, 5817.13 },
		{ 5558.19, 5775.84, 5570.97, 5738.17, 5582.25, 5742.27, 5569.64, 5779.45 },
		{ 5531.34, 5742.93, 5523.85, 5765.01, 5512.4, 5761.41, 5516.2, 5750.21 },
		{ 5523.85, 5765.01, 5512.28, 5804.71, 5500.68, 5801.61, 5512.4, 5761.41 },
		{ 5512.28, 5804.71, 5502.45, 5844.88, 5490.74, 5842.28, 5500.68, 5801.61 },
		{ 5502.45, 5844.88, 5494.39, 5885.43, 5482.57, 5883.35, 5490.74, 5842.28 },
		{ 5494.39, 5885.43, 5488.1, 5926.3, 5476.2, 5924.73, 5482.57, 5883.35 },
		{ 5488.1, 5926.3, 5483.6, 5967.4, 5471.64, 5966.36, 5476.2, 5924.73 },
		{ 5483.6, 5967.4, 5480.9, 6008.66, 5468.91, 6008.14, 5471.64, 5966.36 },
		{ 5480.9, 6008.66, 5480.39, 6032, 5468.65, 6020, 5468.91, 6008.14 },
		{ 5480.39, 6032, 5038, 6032, 5050, 6020, 5468.65, 6020, b = true },
		{ 5038, 6032, 5038, 5603.1, 5050, 5615.16, 5050, 6020 },
		{ 5038, 5603.1, 5113.46, 5603.5, 5112.73, 5615.5, 5050, 5615.16 },
		{ 5113.46, 5603.5, 5146.07, 5607.31, 5143.98, 5619.15, 5112.73, 5615.5 },
		{ 5146.07, 5607.31, 5177.98, 5614.87, 5174.54, 5626.39, 5143.98, 5619.15 },
		{ 5177.98, 5614.87, 5531.34, 5742.93, 5516.2, 5750.21, 5174.54, 5626.39, b = true },
		{ 5480.39, 6068, 5480.93, 6091.99, 5468.93, 6092.52, 5468.66, 6080 },
		{ 5480.93, 6091.99, 5483.72, 6133.9, 5471.76, 6134.97, 5468.93, 6092.52 },
		{ 5483.72, 6133.9, 5488.36, 6175.65, 5476.46, 6177.24, 5471.76, 6134.97 },
		{ 5488.36, 6175.65, 5492.07, 6199.36, 5478.4, 6189.62, 5476.46, 6177.24 },
		{ 5492.07, 6199.36, 5153.59, 6259.99, 5151.82, 6248.11, 5478.4, 6189.62, b = true },
		{ 5153.59, 6259.99, 5119.86, 6263.99, 5119.06, 6252, 5151.82, 6248.11 },
		{ 5119.86, 6263.99, 5085.62, 6264.5, 5085.53, 6252.5, 5119.06, 6252 },
		{ 5085.62, 6264.5, 5008.96, 6264.5, 5021.6, 6252.5, 5085.53, 6252.5 },
		{ 5008.96, 6264.5, 5009.94, 6245.48, 5021.9, 6246.64, 5021.6, 6252.5 },
		{ 5009.94, 6245.48, 5015.26, 6207.97, 5027.1, 6209.96, 5021.9, 6246.64 },
		{ 5015.26, 6207.97, 5030.26, 6130.47, 5042.1, 6132.46, 5027.1, 6209.96 },
		{ 5030.26, 6130.47, 5035.92, 6090.48, 5047.88, 6091.64, 5042.1, 6132.46 },
		{ 5035.92, 6090.48, 5037.09, 6068, 5048.48, 6080, 5047.88, 6091.64 },
		{ 5037.09, 6068, 5480.39, 6068, 5468.66, 6080, 5048.48, 6080, b = true },
		{ 5530.29, 6210.79, 5524.05, 6170.88, 5535.95, 6169.29, 5542.1, 6208.66 },
		{ 5524.05, 6170.88, 5519.58, 6130.72, 5531.54, 6129.65, 5535.95, 6169.29 },
		{ 5519.58, 6130.72, 5516.9, 6090.4, 5528.89, 6089.87, 5531.54, 6129.65 },
		{ 5516.9, 6090.4, 5516.4, 6068, 5528.67, 6080, 5528.89, 6089.87 },
		{ 5516.4, 6068, 5716.5, 6068, 5708.84, 6080, 5528.67, 6080 },
		{ 5716.5, 6068, 5717.12, 6090.02, 5709.13, 6090.47, 5708.84, 6080 },
		{ 5717.12, 6090.02, 5720.49, 6129.92, 5712.54, 6130.81, 5709.13, 6090.47 },
		{ 5720.49, 6129.92, 5726.1, 6169.56, 5718.22, 6170.9, 5712.54, 6130.81 },
		{ 5726.1, 6169.56, 5733.93, 6208.82, 5726.13, 6210.61, 5718.22, 6170.9 },
		{ 5733.93, 6208.82, 5738.95, 6228.2, 5731.2, 6230.2, 5726.13, 6210.61 },
		{ 5738.95, 6228.2, 5743.96, 6247.58, 5736.27, 6249.8, 5731.2, 6230.2 },
		{ 5743.96, 6247.58, 5756.15, 6285.72, 5748.59, 6288.37, 5736.27, 6249.8 },
		{ 5756.15, 6285.72, 5770.46, 6323.11, 5763.07, 6326.18, 5748.59, 6288.37 },
		{ 5770.46, 6323.11, 5786.85, 6359.64, 5779.64, 6363.12, 5763.07, 6326.18 },
		{ 5786.85, 6359.64, 5796.98, 6379.2, 5784.46, 6372.42, 5779.64, 6363.12 },
		{ 5796.98, 6379.2, 5621.99, 6476.2, 5626.92, 6459.74, 5784.46, 6372.42 },
		{ 5621.99, 6476.2, 5610.46, 6454.19, 5621.22, 6448.87, 5626.92, 6459.74 },
		{ 5610.46, 6454.19, 5592.38, 6415.35, 5603.38, 6410.54, 5621.22, 6448.87 },
		{ 5592.38, 6415.35, 5576.14, 6375.7, 5587.36, 6371.41, 5603.38, 6410.54 },
		{ 5576.14, 6375.7, 5561.79, 6335.33, 5573.19, 6331.57, 5587.36, 6371.41 },
		{ 5561.79, 6335.33, 5549.34, 6294.33, 5560.91, 6291.11, 5573.19, 6331.57 },
		{ 5549.34, 6294.33, 5538.84, 6252.79, 5550.54, 6250.12, 5560.91, 6291.11 },
		{ 5538.84, 6252.79, 5530.29, 6210.79, 5542.1, 6208.66, 5550.54, 6250.12 },
		{ 5498.44, 6234.79, 5503.73, 6260.79, 5492.02, 6263.46, 5489.01, 6248.67 },
		{ 5503.73, 6260.79, 5514.65, 6303.97, 5503.08, 6307.19, 5492.02, 6263.46 },
		{ 5514.65, 6303.97, 5527.58, 6346.59, 5516.18, 6350.35, 5503.08, 6307.19 },
		{ 5527.58, 6346.59, 5542.51, 6388.56, 5531.3, 6392.84, 5516.18, 6350.35 },
		{ 5542.51, 6388.56, 5559.39, 6429.77, 5548.39, 6434.58, 5531.3, 6392.84 },
		{ 5559.39, 6429.77, 5578.18, 6470.15, 5567.42, 6475.47, 5548.39, 6434.58 },
		{ 5578.18, 6470.15, 5598.84, 6509.57, 5588.33, 6515.36, 5567.42, 6475.47 },
		{ 5598.84, 6509.57, 5617.11, 6541.09, 5606.85, 6547.31, 5588.33, 6515.36 },
		{ 5617.11, 6541.09, 5636.56, 6571.86, 5626.54, 6578.46, 5606.85, 6547.31 },
		{ 5636.56, 6571.86, 5657.18, 6601.85, 5647.42, 6608.84, 5626.54, 6578.46 },
		{ 5657.18, 6601.85, 5678.93, 6631.04, 5669.45, 6638.39, 5647.42, 6608.84 },
		{ 5678.93, 6631.04, 5690.48, 6645.35, 5673.75, 6643.73, 5669.45, 6638.39 },
		{ 5690.48, 6645.35, 5536.79, 6774.31, 5528.75, 6765.4, 5673.75, 6643.73 },
		{ 5536.79, 6774.31, 5522.87, 6787.83, 5513.89, 6779.83, 5528.75, 6765.4 },
		{ 5522.87, 6787.83, 5510.66, 6803.75, 5500.61, 6797.14, 5513.89, 6779.83 },
		{ 5510.66, 6803.75, 5500.89, 6821.27, 5489.98, 6816.18, 5500.61, 6797.14 },
		{ 5500.89, 6821.27, 5493.75, 6840.01, 5482.23, 6836.56, 5489.98, 6816.18 },
		{ 5493.75, 6840.01, 5489.41, 6859.6, 5477.51, 6857.86, 5482.23, 6836.56 },
		{ 5489.41, 6859.6, 5488, 6878.95, 5476, 6878.52, 5477.51, 6857.86 },
		{ 5488, 6878.95, 5488, 6962, 5476, 6950, 5476, 6878.52 },
		{ 5488, 6962, 5300.47, 6962, 5300.79, 6950, 5476, 6950 },
		{ 5300.47, 6962, 5272.62, 6960.54, 5273.87, 6948.59, 5300.79, 6950 },
		{ 5272.62, 6960.54, 5245.53, 6956.25, 5248.03, 6944.5, 5273.87, 6948.59 },
		{ 5245.53, 6956.25, 5219.05, 6949.15, 5222.76, 6937.72, 5248.03, 6944.5 },
		{ 5219.05, 6949.15, 5193.45, 6939.33, 5198.33, 6928.35, 5222.76, 6937.72 },
		{ 5193.45, 6939.33, 5169.01, 6926.88, 5175.02, 6916.47, 5198.33, 6928.35 },
		{ 5169.01, 6926.88, 5146.01, 6911.94, 5153.08, 6902.22, 5175.02, 6916.47 },
		{ 5146.01, 6911.94, 5124.7, 6894.69, 5132.74, 6885.76, 5153.08, 6902.22 },
		{ 5124.7, 6894.69, 5105.31, 6875.3, 5114.24, 6867.26, 5132.74, 6885.76 },
		{ 5105.31, 6875.3, 5088.06, 6853.99, 5097.78, 6846.92, 5114.24, 6867.26 },
		{ 5088.06, 6853.99, 5073.12, 6830.99, 5083.53, 6824.98, 5097.78, 6846.92 },
		{ 5073.12, 6830.99, 5060.67, 6806.55, 5071.65, 6801.67, 5083.53, 6824.98 },
		{ 5060.67, 6806.55, 5050.85, 6780.95, 5062.28, 6777.24, 5071.65, 6801.67 },
		{ 5050.85, 6780.95, 5043.75, 6754.47, 5055.5, 6751.97, 5062.28, 6777.24 },
		{ 5043.75, 6754.47, 5039.46, 6727.38, 5051.41, 6726.13, 5055.5, 6751.97 },
		{ 5039.46, 6727.38, 5038, 6699.53, 5050, 6699.21, 5051.41, 6726.13 },
		{ 5038, 6699.53, 5038, 6514.53, 5050, 6514.22, 5050, 6699.21 },
		{ 5038, 6514.53, 5035.92, 6474.52, 5047.88, 6473.36, 5050, 6514.22 },
		{ 5035.92, 6474.52, 5030.26, 6434.53, 5042.1, 6432.54, 5047.88, 6473.36 },
		{ 5030.26, 6434.53, 5015.26, 6357.03, 5027.1, 6355.04, 5042.1, 6432.54 },
		{ 5015.26, 6357.03, 5009.94, 6319.52, 5021.9, 6318.36, 5027.1, 6355.04 },
		{ 5009.94, 6319.52, 5008.96, 6300.5, 5021.6, 6312.5, 5021.9, 6318.36 },
		{ 5008.96, 6300.5, 5085.89, 6300.5, 5085.98, 6312.5, 5021.6, 6312.5 },
		{ 5085.89, 6300.5, 5122.26, 6299.96, 5123.05, 6311.95, 5085.98, 6312.5 },
		{ 5122.26, 6299.96, 5158.89, 6295.61, 5160.66, 6307.49, 5123.05, 6311.95 },
		{ 5158.89, 6295.61, 5498.44, 6234.79, 5489.01, 6248.67, 5160.66, 6307.49, b = true },
		{ 5729.36, 6636.21, 5707.38, 6608.97, 5716.86, 6601.61, 5738.55, 6628.48 },
		{ 5707.38, 6608.97, 5686.45, 6580.89, 5696.21, 6573.91, 5716.86, 6601.61 },
		{ 5686.45, 6580.89, 5666.62, 6552.04, 5676.64, 6545.43, 5696.21, 6573.91 },
		{ 5666.62, 6552.04, 5647.91, 6522.44, 5658.18, 6516.22, 5676.64, 6545.43 },
		{ 5647.91, 6522.44, 5639.38, 6507.72, 5655.9, 6512.29, 5658.18, 6516.22 },
		{ 5639.38, 6507.72, 5814.39, 6410.71, 5813.47, 6424.94, 5655.9, 6512.29 },
		{ 5814.39, 6410.71, 5823.36, 6425.99, 5816.57, 6430.21, 5813.47, 6424.94 },
		{ 5823.36, 6425.99, 5842.98, 6455.84, 5836.41, 6460.4, 5816.57, 6430.21 },
		{ 5842.98, 6455.84, 5864.08, 6484.67, 5857.74, 6489.56, 5836.41, 6460.4 },
		{ 5864.08, 6484.67, 5886.59, 6512.41, 5880.5, 6517.61, 5857.74, 6489.56 },
		{ 5886.59, 6512.41, 5910.46, 6538.98, 5904.65, 6544.48, 5880.5, 6517.61 },
		{ 5910.46, 6538.98, 5935.64, 6564.33, 5930.11, 6570.11, 5904.65, 6544.48 },
		{ 5935.64, 6564.33, 5962.06, 6588.37, 5956.82, 6594.42, 5930.11, 6570.11 },
		{ 5962.06, 6588.37, 5975.74, 6599.63, 5961.54, 6598.31, 5956.82, 6594.42 },
		{ 5975.74, 6599.63, 5852.57, 6757.28, 5850.66, 6740.24, 5961.54, 6598.31 },
		{ 5852.57, 6757.28, 5836.92, 6744.52, 5844.7, 6735.38, 5850.66, 6740.24 },
		{ 5836.92, 6744.52, 5808.35, 6719.16, 5816.51, 6710.35, 5844.7, 6735.38 },
		{ 5808.35, 6719.16, 5780.87, 6692.62, 5789.39, 6684.17, 5816.51, 6710.35 },
		{ 5780.87, 6692.62, 5754.53, 6664.96, 5763.4, 6656.87, 5789.39, 6684.17 },
		{ 5754.53, 6664.96, 5729.36, 6636.21, 5738.55, 6628.48, 5763.4, 6656.87 },
		{ 5713.65, 6672.91, 5727.94, 6689.24, 5719.08, 6697.33, 5712.36, 6689.66 },
		{ 5727.94, 6689.24, 5755.32, 6718, 5746.81, 6726.45, 5719.08, 6697.33 },
		{ 5755.32, 6718, 5783.89, 6745.58, 5775.73, 6754.39, 5746.81, 6726.45 },
		{ 5783.89, 6745.58, 5813.58, 6771.94, 5805.8, 6781.08, 5775.73, 6754.39 },
		{ 5813.58, 6771.94, 5844.36, 6797.04, 5836.97, 6806.51, 5805.8, 6781.08 },
		{ 5844.36, 6797.04, 5877.94, 6822.11, 5870.98, 6831.88, 5836.97, 6806.51 },
		{ 5877.94, 6822.11, 5912.61, 6845.66, 5906.08, 6855.74, 5870.98, 6831.88 },
		{ 5912.61, 6845.66, 5948.28, 6867.67, 5942.2, 6878.02, 5906.08, 6855.74 },
		{ 5948.28, 6867.67, 5984.89, 6888.07, 5979.28, 6898.68, 5942.2, 6878.02 },
		{ 5984.89, 6888.07, 6022.36, 6906.84, 6017.23, 6917.69, 5979.28, 6898.68 },
		{ 6022.36, 6906.84, 6060.63, 6923.93, 6055.98, 6935, 6017.23, 6917.69 },
		{ 6060.63, 6923.93, 6099.62, 6939.31, 6095.46, 6950.57, 6055.98, 6935 },
		{ 6099.62, 6939.31, 6139.25, 6952.96, 6135.59, 6964.39, 6095.46, 6950.57 },
		{ 6139.25, 6952.96, 6179.44, 6964.84, 6176.3, 6976.42, 6135.59, 6964.39 },
		{ 6179.44, 6964.84, 6220.12, 6974.93, 6217.49, 6986.64, 6176.3, 6976.42 },
		{ 6220.12, 6974.93, 6261.21, 6983.22, 6259.1, 6995.03, 6217.49, 6986.64 },
		{ 6261.21, 6983.22, 6302.62, 6989.68, 6301.03, 7001.57, 6259.1, 6995.03 },
		{ 6302.62, 6989.68, 6344.28, 6994.3, 6343.22, 7006.26, 6301.03, 7001.57 },
		{ 6344.28, 6994.3, 6386.21, 6997.09, 6385.75, 7009.08, 6343.22, 7006.26 },
		{ 6386.21, 6997.09, 6452, 6997.74, 6452, 7009.74, 6385.75, 7009.08 },
		{ 5524, 6980, 5524, 6880.26, 5536, 6880.7, 5530, 6980 },
		{ 5524, 6880.26, 5525.12, 6864.83, 5537.03, 6866.57, 5536, 6880.7 },
		{ 5525.12, 6864.83, 5528.33, 6850.37, 5539.86, 6853.82, 5537.03, 6866.57 },
		{ 5528.33, 6850.37, 5533.6, 6836.52, 5544.5, 6841.6, 5539.86, 6853.82 },
		{ 5533.6, 6836.52, 5540.82, 6823.58, 5550.87, 6830.19, 5544.5, 6841.6 },
		{ 5540.82, 6823.58, 5549.84, 6811.83, 5558.83, 6819.83, 5550.87, 6830.19 },
		{ 5549.84, 6811.83, 5560.94, 6801.05, 5568.99, 6809.96, 5558.83, 6819.83 },
		{ 5560.94, 6801.05, 5713.65, 6672.91, 5712.36, 6689.66, 5568.99, 6809.96 },
		{ 5488, 5102, 5299.53, 5102, 5299.21, 5090, 5488, 5090 },
		{ 5299.53, 5102, 5268.85, 5103.61, 5267.59, 5091.66, 5299.21, 5090 },
		{ 5268.85, 5103.61, 5238.04, 5108.49, 5235.54, 5096.73, 5267.59, 5091.66 },
		{ 5238.04, 5108.49, 5207.91, 5116.56, 5204.19, 5105.13, 5235.54, 5096.73 },
		{ 5207.91, 5116.56, 5178.78, 5127.74, 5173.89, 5116.76, 5204.19, 5105.13 },
		{ 5178.78, 5127.74, 5150.99, 5141.9, 5144.98, 5131.5, 5173.89, 5116.76 },
		{ 5150.99, 5141.9, 5124.83, 5158.89, 5117.76, 5149.17, 5144.98, 5131.5 },
		{ 5124.83, 5158.89, 5100.58, 5178.52, 5092.54, 5169.59, 5117.76, 5149.17 },
		{ 5100.58, 5178.52, 5078.52, 5200.58, 5069.59, 5192.54, 5092.54, 5169.59 },
		{ 5078.52, 5200.58, 5058.89, 5224.83, 5049.17, 5217.76, 5069.59, 5192.54 },
		{ 5058.89, 5224.83, 5041.9, 5250.99, 5031.5, 5244.98, 5049.17, 5217.76 },
		{ 5041.9, 5250.99, 5027.74, 5278.78, 5016.76, 5273.89, 5031.5, 5244.98 },
		{ 5027.74, 5278.78, 5016.56, 5307.91, 5005.13, 5304.19, 5016.76, 5273.89 },
		{ 5016.56, 5307.91, 5008.49, 5338.04, 4996.73, 5335.54, 5005.13, 5304.19 },
		{ 5008.49, 5338.04, 5003.61, 5368.85, 4991.66, 5367.59, 4996.73, 5335.54 },
		{ 5003.61, 5368.85, 5002, 5399.53, 4990, 5399.21, 4991.66, 5367.59 },
		{ 5002, 5399.53, 5002, 5567, 4990, 5567, 4990, 5399.21 },
		{ 5002, 5603, 5002, 6024, 4990, 6024, 4990, 5603 },
		{ 5000.63, 6076, 5000.06, 6087.02, 4988.1, 6085.86, 4988.61, 6076 },
		{ 5000.06, 6087.02, 4994.74, 6124.53, 4982.9, 6122.54, 4988.1, 6085.86 },
		{ 4994.74, 6124.53, 4979.74, 6202.03, 4967.9, 6200.04, 4982.9, 6122.54 },
		{ 4979.74, 6202.03, 4974.08, 6242.02, 4962.12, 6240.86, 4967.9, 6200.04 },
		{ 4974.08, 6242.02, 4971.98, 6282.5, 4959.96, 6282.5, 4962.12, 6240.86 },
		{ 4971.98, 6282.5, 4974.08, 6322.98, 4962.12, 6324.14, 4959.96, 6282.5 },
		{ 4974.08, 6322.98, 4979.74, 6362.97, 4967.9, 6364.96, 4962.12, 6324.14 },
		{ 4979.74, 6362.97, 4994.74, 6440.47, 4982.9, 6442.46, 4967.9, 6364.96 },
		{ 4994.74, 6440.47, 5000.06, 6477.98, 4988.1, 6479.14, 4982.9, 6442.46 },
		{ 5000.06, 6477.98, 5001.04, 6497, 4989.03, 6497, 4988.1, 6479.14 },
		{ 5002, 6533, 5002, 6700.47, 4990, 6700.79, 4990, 6533 },
		{ 5002, 6700.47, 5003.61, 6731.15, 4991.66, 6732.41, 4990, 6700.79 },
		{ 5003.61, 6731.15, 5008.49, 6761.96, 4996.73, 6764.46, 4991.66, 6732.41 },
		{ 5008.49, 6761.96, 5016.56, 6792.09, 5005.13, 6795.81, 4996.73, 6764.46 },
		{ 5016.56, 6792.09, 5027.74, 6821.22, 5016.76, 6826.11, 5005.13, 6795.81 },
		{ 5027.74, 6821.22, 5041.9, 6849.01, 5031.5, 6855.02, 5016.76, 6826.11 },
		{ 5041.9, 6849.01, 5058.89, 6875.17, 5049.17, 6882.24, 5031.5, 6855.02 },
		{ 5058.89, 6875.17, 5078.52, 6899.42, 5069.59, 6907.46, 5049.17, 6882.24 },
		{ 5078.52, 6899.42, 5100.58, 6921.48, 5092.54, 6930.41, 5069.59, 6907.46 },
		{ 5100.58, 6921.48, 5124.83, 6941.11, 5117.76, 6950.83, 5092.54, 6930.41 },
		{ 5124.83, 6941.11, 5150.99, 6958.1, 5144.98, 6968.5, 5117.76, 6950.83 },
		{ 5150.99, 6958.1, 5178.78, 6972.26, 5173.89, 6983.24, 5144.98, 6968.5 },
		{ 5178.78, 6972.26, 5207.91, 6983.44, 5204.19, 6994.87, 5173.89, 6983.24 },
		{ 5207.91, 6983.44, 5238.04, 6991.51, 5235.54, 7003.27, 5204.19, 6994.87 },
		{ 5238.04, 6991.51, 5268.85, 6996.39, 5267.59, 7008.34, 5235.54, 7003.27 },
		{ 5268.85, 6996.39, 5299.53, 6998, 5299.21, 7010, 5267.59, 7008.34 },
		{ 5299.53, 6998, 5488, 6998, 5488, 7010, 5299.21, 7010 },
	}
	-- the pavings: kind, triangles (x, z three times); 0.6 top, their edges 4 under the sidewalks
	Z3.pavings = {
		{ kind = "court", tris = { { 6442, 5146.36, 6442, 5555.58, 6367.7, 5552.6 }, { 6442, 5146.36, 6367.7, 5552.6, 6336.7, 5557.37 }, { 6442, 5146.36, 6336.7, 5557.37, 6277.34, 5572.17 }, { 6442, 5146.36, 6277.34, 5572.17, 6216.12, 5596.12 }, { 6442, 5146.36, 6216.12, 5596.12, 6026.83, 5240.12 }, { 6442, 5146.36, 6026.83, 5240.12, 6113.43, 5202.5 }, { 6442, 5146.36, 6113.43, 5202.5, 6228.84, 5168.22 }, { 6228.84, 5168.22, 6347.78, 5149.57, 6442, 5146.36 } } },
		{ kind = "court", tris = { { 5853.38, 5679.39, 6003.33, 5784.38, 5972.09, 5842.23 }, { 5853.38, 5679.39, 5972.09, 5842.23, 5950.17, 5899.34 }, { 5853.38, 5679.39, 5950.17, 5899.34, 5935.37, 5958.7 }, { 5853.38, 5679.39, 5935.37, 5958.7, 5927.78, 6024 }, { 5853.38, 5679.39, 5927.78, 6024, 5744.73, 6024 }, { 5853.38, 5679.39, 5744.73, 6024, 5753.48, 5936.57 }, { 5853.38, 5679.39, 5753.48, 5936.57, 5770.2, 5862.51 }, { 5853.38, 5679.39, 5770.2, 5862.51, 5781.63, 5826.29 }, { 5781.63, 5826.29, 5810.4, 5756.02, 5853.38, 5679.39 } } },
		{ kind = "carpark", tris = { { 5842.94, 6404.03, 6003.06, 6315.28, 6056.51, 6386.17 }, { 5842.94, 6404.03, 6056.51, 6386.17, 6099.52, 6428.21 }, { 5842.94, 6404.03, 6099.52, 6428.21, 5986.8, 6572.47 }, { 5842.94, 6404.03, 5986.8, 6572.47, 5955.01, 6544.09 }, { 5842.94, 6404.03, 5955.01, 6544.09, 5907.89, 6494.22 }, { 5907.89, 6494.22, 5866, 6439.87, 5842.94, 6404.03 } } },
		{ kind = "yard", tris = { { 5702.87, 5510.52, 5735.5, 5468.92, 5787.54, 5412.02 }, { 5702.87, 5510.52, 5787.54, 5412.02, 5844.24, 5359.76 }, { 5702.87, 5510.52, 5844.24, 5359.76, 5905.19, 5312.52 }, { 5702.87, 5510.52, 5905.19, 5312.52, 5980.9, 5264.52 }, { 5702.87, 5510.52, 5980.9, 5264.52, 6069.22, 5430.61 }, { 5702.87, 5510.52, 6069.22, 5430.61, 6027.61, 5456.4 }, { 5702.87, 5510.52, 6027.61, 5456.4, 5967.76, 5501.51 }, { 5702.87, 5510.52, 5967.76, 5501.51, 5912.95, 5552.62 }, { 5912.95, 5552.62, 5856.95, 5618.41, 5702.87, 5510.52 } } },
		{ kind = "carpark", tris = { { 5554.79, 5816.1, 5578.49, 5740.91, 5626.13, 5632.62 }, { 5554.79, 5816.1, 5626.13, 5632.62, 5673.04, 5553.11 }, { 5554.79, 5816.1, 5673.04, 5553.11, 5827.16, 5661.03 }, { 5554.79, 5816.1, 5827.16, 5661.03, 5781.5, 5742.26 }, { 5554.79, 5816.1, 5781.5, 5742.26, 5751.37, 5815.82 }, { 5554.79, 5816.1, 5751.37, 5815.82, 5729.59, 5892.26 }, { 5554.79, 5816.1, 5729.59, 5892.26, 5721.91, 5931.26 }, { 5554.79, 5816.1, 5721.91, 5931.26, 5712.72, 6024 }, { 5554.79, 5816.1, 5712.72, 6024, 5524.57, 6024 }, { 5554.79, 5816.1, 5524.57, 6024, 5527.44, 5971.24 }, { 5527.44, 5971.24, 5537.73, 5893.07, 5554.79, 5816.1 } } },
		{ kind = "court", tris = { { 5786.55, 6686.99, 5735.49, 6631.06, 5692.96, 6576.24 }, { 5786.55, 6686.99, 5692.96, 6576.24, 5650.39, 6510.76 }, { 5786.55, 6686.99, 5650.39, 6510.76, 5814.94, 6419.55 }, { 5786.55, 6686.99, 5814.94, 6419.55, 5839.7, 6458.12 }, { 5786.55, 6686.99, 5839.7, 6458.12, 5883.55, 6515.01 }, { 5786.55, 6686.99, 5883.55, 6515.01, 5932.87, 6567.22 }, { 5786.55, 6686.99, 5932.87, 6567.22, 5967.1, 6597.7 }, { 5967.1, 6597.7, 5851.29, 6745.92, 5786.55, 6686.99 } } },
		{ kind = "carpark", tris = { { 6160, 7230, 6160, 6966.59, 6177.35, 6972.56 }, { 6160, 7230, 6177.35, 6972.56, 6259.8, 6991.09 }, { 6160, 7230, 6259.8, 6991.09, 6343.57, 7002.27 }, { 6160, 7230, 6343.57, 7002.27, 6440, 7005.62 }, { 6440, 7005.62, 6440, 7230, 6160, 7230 } } },
	}
	Z3.bays = { 5863.91, 6412.99, 5874.58, 6432.23, 5942.63, 6369.35, 5953.29, 6388.6, 5951.37, 6364.51, 5962.04, 6383.75, 5960.12, 6359.66, 5970.79, 6378.9, 5968.87, 6354.81, 5979.53, 6374.05, 5977.61, 6349.96, 5988.28, 6369.2, 5986.36, 6345.11, 5997.02, 6364.36, 5995.1, 6340.27, 6005.77, 6359.51, 6003.85, 6335.42, 6014.52, 6354.66, 5976.1, 6409.11, 5986.76, 6428.35, 5984.84, 6404.26, 5995.51, 6423.51, 5993.59, 6399.42, 6004.26, 6418.66, 6002.34, 6394.57, 6013, 6413.81, 6011.08, 6389.72, 6021.75, 6408.96, 6019.83, 6384.87, 6030.5, 6404.11, 6028.58, 6380.02, 6039.24, 6399.26, 6037.32, 6375.17, 6047.99, 6394.42, 6009.57, 6448.87, 6020.24, 6468.11, 6018.32, 6444.02, 6028.98, 6463.26, 6027.06, 6439.17, 6037.73, 6458.41, 6035.81, 6434.32, 6046.47, 6453.57, 6044.56, 6429.48, 6055.22, 6448.72, 6053.3, 6424.63, 6063.97, 6443.87, 6062.05, 6419.78, 6072.71, 6439.02, 6070.79, 6414.93, 6081.46, 6434.17, 5698.72, 6006, 5698.72, 5984, 5688.72, 6006, 5688.72, 5984, 5678.72, 6006, 5678.72, 5984, 5668.72, 6006, 5668.72, 5984, 5658.72, 6006, 5658.72, 5984, 5648.72, 6006, 5648.72, 5984, 5638.72, 6006, 5638.72, 5984, 5628.72, 6006, 5628.72, 5984, 6426, 7212, 6426, 7190, 6416, 7212, 6416, 7190, 6406, 7212, 6406, 7190, 6396, 7212, 6396, 7190, 6386, 7212, 6386, 7190, 6376, 7212, 6376, 7190, 6366, 7212, 6366, 7190, 6356, 7212, 6356, 7190, 6346, 7212, 6346, 7190, 6336, 7212, 6336, 7190, 6326, 7212, 6326, 7190, 6316, 7212, 6316, 7190, 6306, 7212, 6306, 7190, 6296, 7212, 6296, 7190, 6286, 7212, 6286, 7190, 6276, 7212, 6276, 7190, 6266, 7212, 6266, 7190, 6256, 7212, 6256, 7190, 6246, 7212, 6246, 7190, 6236, 7212, 6236, 7190, 6226, 7212, 6226, 7190, 6216, 7212, 6216, 7190, 6206, 7212, 6206, 7190, 6196, 7212, 6196, 7190, 6186, 7212, 6186, 7190, 6176, 7212, 6176, 7190, 6166, 7212, 6166, 7190, 6426, 7161, 6426, 7139, 6416, 7161, 6416, 7139, 6406, 7161, 6406, 7139, 6396, 7161, 6396, 7139, 6386, 7161, 6386, 7139, 6376, 7161, 6376, 7139, 6366, 7161, 6366, 7139, 6356, 7161, 6356, 7139, 6346, 7161, 6346, 7139, 6336, 7161, 6336, 7139, 6326, 7161, 6326, 7139, 6316, 7161, 6316, 7139, 6306, 7161, 6306, 7139, 6296, 7161, 6296, 7139, 6286, 7161, 6286, 7139, 6276, 7161, 6276, 7139, 6266, 7161, 6266, 7139, 6256, 7161, 6256, 7139, 6246, 7161, 6246, 7139, 6236, 7161, 6236, 7139, 6226, 7161, 6226, 7139, 6216, 7161, 6216, 7139, 6206, 7161, 6206, 7139, 6196, 7161, 6196, 7139, 6186, 7161, 6186, 7139, 6176, 7161, 6176, 7139, 6166, 7161, 6166, 7139, 6426, 7110, 6426, 7088, 6416, 7110, 6416, 7088, 6256, 7110, 6256, 7088, 6246, 7110, 6246, 7088, 6236, 7110, 6236, 7088, 6226, 7110, 6226, 7088, 6196, 7110, 6196, 7088, 6186, 7110, 6186, 7088, 6176, 7110, 6176, 7088, 6166, 7110, 6166, 7088, 6426, 7059, 6426, 7037, 6416, 7059, 6416, 7037, 6256, 7059, 6256, 7037, 6246, 7059, 6246, 7037 }
	-- the pool decks: centre, front (the hotel's way), deck width / depth, pool width / depth
	Z3.pools = {
		{ 6379.97, 4962.71, 0.05, 1, 70, 46, 56, 22 },
		{ 6248.88, 4962.43, 0.16, 0.99, 70, 46, 56, 22 },
		{ 6129.71, 4990.56, 0.27, 0.96, 70, 46, 56, 22 },
		{ 5992.38, 5065.01, 0.4, 0.91, 70, 46, 56, 22 },
		{ 5835.46, 5152.2, 0.55, 0.84, 70, 46, 56, 22 },
		{ 5774.85, 6904.85, 0.61, -0.79, 70, 46, 56, 22 },
		{ 5908.02, 7000.39, 0.48, -0.88, 70, 46, 56, 22 },
		{ 6028.88, 7060.14, 0.37, -0.93, 70, 46, 56, 22 },
		{ 6167.83, 7101.3, 0.24, -0.97, 70, 46, 56, 22 },
		{ 6330.68, 7121.53, 0.09, -1, 70, 46, 56, 22 },
	}
	-- the buildings (57_fill's catalogue): id, model, scale, centre x, z, front x, z, width, depth, height, block, group, kind
	-- (each at its proper scale: a Pack design x0.62 or more, a Prefab x0.9 or more: the assert after the list)
	Z3.buildings = {
		{ "CF_001", "M", 0.9032, 6054.79, 5248.52, -0.4193, -0.9079, 29.3, 29.17, 70, "B01", "U", "Prefab" },
		{ "CF_002", "building_09", 0.6284, 6163.67, 5241.59, -0.3113, -0.9503, 164.63, 89.23, 65.66, "B01", "U", "Pack" },
		{ "CF_003", "M", 0.9032, 6258.61, 5182.19, -0.1971, -0.9804, 29.3, 29.17, 70, "B01", "U", "Prefab" },
		{ "CF_004", "building_12", 0.6259, 6355.97, 5198.33, -0.0852, -0.9964, 151.48, 82.04, 65.41, "B01", "U", "Pack" },
		{ "CF_005", "M", 0.9032, 6422.42, 5255.65, 1.0000, -0.0000, 29.3, 29.17, 70, "B01", "U", "Prefab" },
		{ "CF_006", "building_03", 0.6904, 6399.37, 5336.94, 1.0000, -0.0000, 126.98, 75.26, 54.57, "B01", "U", "Pack" },
		{ "CF_007", "building_02", 0.7115, 6387.34, 5458.43, 1.0000, -0.0000, 99.32, 99.32, 56.21, "B01", "U", "Pack" },
		{ "CF_008", "M", 0.9032, 6422.42, 5526.39, 1.0000, -0.0000, 29.3, 29.17, 70, "B01", "U", "Prefab" },
		{ "CF_009", "building_09", 0.6372, 6218.06, 5492.76, -0.8829, 0.4695, 166.95, 90.49, 66.59, "B01", "U", "Pack" },
		{ "CF_010", "building_02", 0.6939, 6155.68, 5368.66, -0.8829, 0.4695, 96.85, 96.85, 54.82, "B01", "U", "Pack" },
		{ "CF_011", "M", 1., 6342.39, 5535, 0.1649, 0.9863, 32.44, 32.29, 77.5, "B01", "U", "Prefab" },
		{ "CF_012", "M", 0.9032, 5911.95, 5631.95, -0.7746, -0.6325, 29.3, 29.17, 70, "B03", "row", "Prefab" },
		{ "CF_013", "M", 0.9032, 5933.14, 5607.12, -0.7430, -0.6693, 29.3, 29.17, 70, "B03", "row", "Prefab" },
		{ "CF_014", "building_12", 0.6501, 6027.53, 5561.44, -0.6328, -0.7743, 157.34, 85.22, 67.94, "B03", "row", "Pack" },
		{ "CF_015", "building_03", 0.7133, 6083.79, 5627.84, 0.6327, 0.7744, 131.18, 77.75, 56.37, "B03", "row", "Pack" },
		{ "CF_016", "G", 0.9263, 6029.64, 5705.95, 0.7549, 0.6558, 36.37, 40.85, 96.49, "B03", "row", "Prefab" },
		{ "CF_017", "M", 0.9032, 5987.42, 5685.86, -0.5736, 0.8192, 29.3, 29.17, 70, "B03", "row", "Prefab" },
		{ "CF_018", "M", 0.9032, 5960.95, 5667.32, -0.5736, 0.8192, 29.3, 29.17, 70, "B03", "row", "Prefab" },
		{ "CF_019", "building_03", 0.7183, 5800.65, 5942.79, -0.9858, -0.1681, 132.1, 78.29, 56.77, "B04", "U", "Pack" },
		{ "CF_020", "building_03", 0.6751, 5835.86, 5809.48, -0.9264, -0.3766, 124.17, 73.59, 53.36, "B04", "U", "Pack" },
		{ "CF_021", "building_04", 0.6275, 5925.96, 5830.68, 0.9168, 0.3994, 133.19, 84.03, 85.02, "B04", "U", "Pack" },
		{ "CF_022", "building_02", 0.62, 5887.05, 5955.43, 0.9852, 0.1716, 86.54, 86.54, 48.98, "B04", "U", "Pack" },
		{ "CF_023", "building_12", 0.6249, 5827.1, 6251.03, -0.9483, 0.3174, 151.23, 81.91, 65.3, "B05", "U", "Pack" },
		{ "CF_024", "building_03", 0.7196, 5893.8, 6158.46, 0.9799, -0.1996, 132.34, 78.44, 56.87, "B05", "U", "Pack" },
		{ "CF_025", "building_12", 0.6309, 5953.25, 6469.03, -0.7491, 0.6625, 152.68, 82.69, 65.93, "B06", "row", "Pack" },
		{ "CF_026", "building_09", 0.6669, 6345, 6893.22, -0.0991, 0.9951, 174.72, 94.7, 69.69, "B07", "U", "Pack" },
		{ "CF_027", "building_02", 0.6866, 6201.2, 6868.84, -0.2682, 0.9634, 95.84, 95.84, 54.24, "B07", "U", "Pack" },
		{ "CF_028", "building_12", 0.6238, 6075.83, 6828.82, -0.4123, 0.9111, 150.97, 81.77, 65.19, "B07", "U", "Pack" },
		{ "CF_029", "building_09", 0.6273, 6392.46, 6640.17, 1.0000, -0.0000, 164.34, 89.07, 65.55, "B07", "U", "Pack" },
		{ "CF_030", "building_02", 0.7188, 6386.84, 6778.86, 1.0000, -0.0000, 100.33, 100.33, 56.78, "B07", "U", "Pack" },
		{ "CF_031", "building_03", 0.687, 5973.92, 6742.37, -0.7880, -0.6157, 126.35, 74.89, 54.3, "B07", "U", "Pack" },
		{ "CF_032", "building_09", 0.6252, 6073.54, 6626.15, -0.7880, -0.6157, 163.8, 88.78, 65.33, "B07", "U", "Pack" },
		{ "CF_033", "building_03", 0.7051, 6181.83, 6535.39, 0.4515, -0.8923, 129.68, 76.86, 55.73, "B07", "U", "Pack" },
		{ "CF_034", "building_01", 0.7114, 6383.45, 5038.81, 0.0457, 0.9990, 102.36, 102.36, 83.24, "B08", "pair", "Pack" },
		{ "CF_035", "building_07", 0.7181, 6262.39, 5044.5, 0.1625, 0.9867, 85.46, 116.34, 128.56, "B08", "pair", "Pack" },
		{ "CF_036", "building_07", 0.7083, 6152.02, 5069.85, 0.2709, 0.9626, 84.28, 114.74, 126.8, "B08", "pair", "Pack" },
		{ "CF_037", "building_04", 0.6811, 6020.87, 5129.61, 0.4036, 0.9149, 144.57, 91.21, 92.29, "B08", "pair", "Pack" },
		{ "CF_038", "building_04", 0.671, 5873.91, 5210.6, 0.5499, 0.8353, 142.44, 89.86, 90.92, "B08", "pair", "Pack" },
		{ "CF_039", "building_01", 0.6803, 5753.14, 5298.76, 0.6673, 0.7448, 97.88, 97.88, 79.6, "B08", "pair", "Pack" },
		{ "CF_040", "building_02", 0.6772, 5631.68, 5279.34, -0.6465, 0.7629, 94.53, 94.53, 53.5, "B08", "row", "Pack" },
		{ "CF_041", "building_02", 0.6226, 5777.09, 5496.56, -0.7608, -0.6490, 86.91, 86.91, 49.19, "B09", "pair", "Pack" },
		{ "CF_042", "building_12", 0.6471, 5869.82, 5404.96, -0.6545, -0.7561, 156.61, 84.82, 67.62, "B09", "pair", "Pack" },
		{ "CF_043", "building_03", 0.7055, 5983.94, 5434.13, 0.5855, 0.8107, 129.76, 76.9, 55.76, "B09", "pair", "Pack" },
		{ "CF_044", "building_03", 0.7172, 5872.91, 5531.06, 0.7296, 0.6839, 131.9, 78.18, 56.68, "B09", "pair", "Pack" },
		{ "CF_045", "building_09", 0.6376, 5096.68, 5468.72, -1.0000, -0.0050, 167.05, 90.54, 66.63, "B10", "row", "Pack" },
		{ "CF_046", "building_03", 0.6771, 5116.73, 5309.93, -0.8964, -0.4433, 124.52, 73.8, 53.51, "B10", "row", "Pack" },
		{ "CF_047", "building_02", 0.6616, 5211.4, 5222.63, -0.4456, -0.8952, 92.35, 92.35, 52.27, "B10", "row", "Pack" },
		{ "CF_048", "building_03", 0.6792, 5331.09, 5189.18, -0.0188, -0.9998, 124.91, 74.03, 53.67, "B10", "row", "Pack" },
		{ "CF_049", "building_02", 0.6806, 5505.85, 5630.94, -0.3419, 0.9397, 95, 95, 53.77, "B10", "row", "Pack" },
		{ "CF_050", "building_02", 0.6397, 5219.83, 5529.91, -0.3023, 0.9532, 89.3, 89.3, 50.54, "B10", "row", "Pack" },
		{ "CF_051", "building_03", 0.6719, 5437.8, 5217.9, 0.9962, -0.0872, 123.56, 73.23, 53.1, "B10", "row", "Pack" },
		{ "CF_052", "building_03", 0.7036, 5589.72, 5437.13, 0.6428, -0.7660, 129.41, 76.7, 55.61, "B10", "row", "Pack" },
		{ "CF_053", "building_02", 0.62, 5577.15, 5970.15, -0.9955, -0.0949, 86.54, 86.54, 48.98, "B11", "row", "Pack" },
		{ "CF_054", "building_02", 0.62, 5591.48, 5875.57, -0.9791, -0.2032, 86.54, 86.54, 48.98, "B11", "row", "Pack" },
		{ "CF_055", "building_02", 0.62, 5616.17, 5783.29, -0.9497, -0.3130, 86.54, 86.54, 48.98, "B11", "row", "Pack" },
		{ "CF_056", "building_12", 0.6386, 5668.27, 5660.59, -0.8898, -0.4564, 154.55, 83.71, 66.73, "B11", "row", "Pack" },
		{ "CF_057", "building_12", 0.6341, 5744.35, 5712.65, 0.8970, 0.4420, 153.45, 83.11, 66.26, "B11", "row", "Pack" },
		{ "CF_058", "building_12", 0.6271, 5688.16, 5868.17, 0.9712, 0.2382, 151.77, 82.2, 65.53, "B11", "row", "Pack" },
		{ "CF_059", "building_03", 0.703, 5401.01, 5980.69, 0.0000, 1.0000, 129.28, 76.62, 55.55, "B12", "row", "Pack" },
		{ "CF_060", "building_02", 0.6475, 5115.97, 5973.81, 0.0000, 1.0000, 90.37, 90.37, 51.15, "B12", "row", "Pack" },
		{ "CF_061", "building_09", 0.6442, 5447.15, 5823.79, 0.9744, 0.2248, 168.78, 91.48, 67.32, "B12", "row", "Pack" },
		{ "CF_062", "building_03", 0.7035, 5404.83, 6162.83, 0.1763, 0.9843, 129.38, 76.68, 55.6, "B13", "row", "Pack" },
		{ "CF_063", "building_02", 0.6542, 5129.23, 6201.43, 0.1022, 0.9948, 91.31, 91.31, 51.68, "B13", "row", "Pack" },
		{ "CF_064", "building_03", 0.6702, 5633, 6378.76, -0.9243, 0.3816, 123.25, 73.05, 52.96, "B14", "row", "Pack" },
		{ "CF_065", "building_09", 0.62, 5596.43, 6231.46, -0.9769, 0.2136, 162.44, 88.04, 64.79, "B14", "row", "Pack" },
		{ "CF_066", "building_03", 0.6988, 5675.98, 6152.19, 0.9911, -0.1335, 128.52, 76.17, 55.23, "B14", "row", "Pack" },
		{ "CF_067", "building_03", 0.6781, 5712.27, 6299.33, 0.9443, -0.3290, 124.7, 73.91, 53.59, "B14", "row", "Pack" },
		{ "CF_068", "building_09", 0.6233, 5391.35, 6904.75, 0.0000, 1.0000, 163.3, 88.5, 65.13, "B15", "row", "Pack" },
		{ "CF_069", "building_02", 0.6643, 5249.13, 6891.4, -0.2565, 0.9665, 92.72, 92.72, 52.48, "B15", "row", "Pack" },
		{ "CF_070", "building_03", 0.6959, 5137.87, 6821.46, -0.8001, 0.5999, 127.98, 75.85, 54.99, "B15", "row", "Pack" },
		{ "CF_071", "building_12", 0.6277, 5094.08, 6665.03, -0.9997, 0.0258, 151.9, 82.27, 65.59, "B15", "row", "Pack" },
		{ "CF_072", "building_09", 0.6368, 5095.58, 6494.48, -0.9977, 0.0679, 166.84, 90.42, 66.55, "B15", "row", "Pack" },
		{ "CF_073", "building_12", 0.6437, 5113.19, 6355.65, -0.0634, -0.9980, 155.79, 84.38, 67.27, "B15", "row", "Pack" },
		{ "CF_074", "building_02", 0.669, 5413.13, 6310.71, -0.1763, -0.9843, 93.39, 93.39, 52.85, "B15", "row", "Pack" },
		{ "CF_075", "building_03", 0.62, 5497.96, 6402.92, 0.9351, -0.3544, 114.03, 67.58, 49, "B15", "row", "Pack" },
		{ "CF_076", "building_03", 0.6231, 5550.54, 6518.77, 0.8827, -0.4700, 114.6, 67.92, 49.25, "B15", "row", "Pack" },
		{ "CF_077", "building_02", 0.6394, 5607.94, 6639.39, 0.6428, 0.7660, 89.25, 89.25, 50.51, "B15", "row", "Pack" },
		{ "CF_078", "building_03", 0.7173, 5520.13, 6719.17, 0.6767, 0.7363, 131.93, 78.19, 56.69, "B15", "row", "Pack" },
		{ "CF_079", "building_02", 0.6277, 5841.28, 6670.54, -0.6881, 0.7256, 87.61, 87.61, 49.59, "B16", "U", "Pack" },
		{ "CF_080", "building_09", 0.62, 5753.29, 6568.91, -0.7930, 0.6093, 162.44, 88.04, 64.79, "B16", "U", "Pack" },
		{ "CF_081", "building_12", 0.6333, 5824.93, 6516.56, 0.7908, -0.6121, 153.27, 83.01, 66.18, "B16", "U", "Pack" },
		{ "CF_082", "building_07", 0.6903, 5701.77, 6761.69, 0.7144, -0.6997, 82.15, 111.83, 123.59, "B17", "L", "Pack" },
		{ "CF_083", "building_04", 0.6719, 5817.4, 6849.28, 0.6079, -0.7941, 142.63, 89.98, 91.05, "B17", "L", "Pack" },
		{ "CF_084", "building_01", 0.6773, 5943.47, 6935.74, 0.4808, -0.8768, 97.45, 97.45, 79.24, "B17", "L", "Pack" },
		{ "CF_085", "building_01", 0.6975, 6056.5, 6990.22, 0.3674, -0.9301, 100.35, 100.35, 81.61, "B17", "L", "Pack" },
		{ "CF_086", "building_01", 0.6758, 6185.52, 7029.84, 0.2403, -0.9707, 97.24, 97.24, 79.07, "B17", "L", "Pack" },
		{ "CF_087", "building_04", 0.6719, 6336.99, 7051.83, 0.0902, -0.9959, 142.62, 89.97, 91.04, "B17", "L", "Pack" },
		{ "CF_088", "building_04", 0.6862, 5589.21, 6909.56, -0.9960, -0.0898, 145.66, 91.89, 92.98, "B17", "L", "Pack" },
	}
	Z3.leastScale = { Pack = 0.62, Prefab = 0.9 }
	for _, b in Z3.buildings do
		assert(Z3.leastScale[b[13]] and b[3] >= Z3.leastScale[b[13]] - 1e-6, "Z3b: building " .. b[1] .. " under its proper scale")
	end
	-- the palms: x, z (the lawns, the square, the lagoon's banks, the lido, the verges)
	Z3.trees = { 6253.83, 5965.52, 6217.84, 5966.54, 6252.98, 5935.53, 6216.99, 5936.55, 6252.13, 5905.54, 6216.14, 5906.56, 6251.28, 5875.55, 6215.29, 5876.57, 6250.43, 5845.57, 6214.44, 5846.59, 6249.58, 5815.58, 6213.59, 5816.6, 6248.73, 5785.59, 6212.75, 5786.61, 6247.88, 5755.6, 6211.9, 5756.62, 6247.03, 5725.61, 6211.05, 5726.63, 6246.18, 5695.63, 6210.2, 5696.65, 6177.18, 5989.4, 6190.9, 5944.59, 6160.77, 5964.29, 6174.49, 5919.48, 6144.36, 5939.18, 6158.08, 5894.37, 6127.94, 5914.06, 6141.67, 5869.26, 6111.53, 5888.95, 6125.25, 5844.14, 6095.12, 5863.84, 6108.84, 5819.03, 6078.71, 5838.73, 6168.95, 6101.02, 6195.87, 6124.92, 6149.03, 6123.46, 6175.95, 6147.36, 6129.12, 6145.89, 6156.04, 6169.79, 6109.2, 6168.33, 6136.12, 6192.23, 6089.28, 6190.76, 6116.2, 6214.66, 6069.37, 6213.2, 6096.29, 6237.1, 6076.37, 6259.53, 6237.98, 6135.96, 6196.43, 6157.63, 6231.61, 6165.27, 6190.06, 6186.94, 6225.24, 6194.59, 6183.69, 6216.26, 6218.86, 6223.9, 6177.31, 6245.57, 6212.49, 6253.22, 6170.94, 6274.89, 6206.12, 6282.53, 6164.57, 6304.2, 6199.75, 6311.85, 6158.2, 6333.52, 6193.38, 6341.17, 6187.01, 6370.48, 6322, 6070, 6322, 6030, 6352, 6070, 6352, 6030, 6382, 6070, 6382, 6030, 6412, 6070, 6412, 6030, 6225.74, 5305.48, 6273.06, 5260.84, 6295.71, 5330.58, 6267.26, 5410.58, 6283.38, 5473.81, 6346.02, 5252.18, 6343.17, 5305.02, 6028.86, 5958.95, 6024.59, 6016.99, 6035.71, 6070.16, 6030.52, 6120.55, 6039.93, 6191.63, 6075.5, 5919.92, 6081.57, 5967.56, 6073.61, 6131.18, 6079.33, 6174.74, 6154.18, 5981.39, 6137.69, 6240.49, 6146.06, 6294.45, 6181.25, 5765.84, 6178.28, 5817.19, 6180.77, 5872.68, 6245.51, 6225.58, 6240.79, 6305.09, 6230.59, 6359.44, 6252.08, 6407.53, 6300.77, 5695.41, 6295.63, 5737.89, 6291.19, 5819.77, 6312.28, 5871.8, 6307.54, 5908.27, 6312.72, 5976.47, 6298.45, 6116.31, 6292.85, 6171.04, 6289.26, 6248.49, 6301.73, 6295.19, 6290.54, 6347.62, 6315.47, 6407.77, 6312.35, 6443.15, 6355.44, 5709.18, 6360.52, 5759.98, 6348.3, 5819.23, 6361.58, 5844.76, 6349.15, 5898.86, 6352.94, 5954.13, 6343.89, 6089.9, 6359.4, 6125.63, 6361.29, 6195.22, 6351.14, 6253.93, 6361.35, 6287.95, 6362.64, 6346.68, 6352.51, 6385.21, 6369.71, 6459.11, 6419.03, 5655.19, 6406.78, 5707.66, 6415.56, 5766.24, 6398.16, 5819.71, 6408.15, 5855.26, 6407.44, 5911.3, 6396.86, 5975.67, 6392.93, 6131.13, 6401.95, 6197.05, 6411.78, 6244.94, 6400.01, 6276.18, 6416.6, 6352.45, 6417.52, 6387.95, 6393.96, 6464.98, 5853.67, 5734.26, 5788.07, 6115.86, 5916.5, 6253.39, 6088.68, 6695.91, 6092.18, 6770.09, 6157.81, 6716.78, 6150.54, 6783.4, 6203.69, 6654.65, 6220.63, 6705.8, 6218.69, 6790.46, 6286.93, 6571.37, 6286.46, 6659.92, 6270.25, 6707.87, 6284.47, 6787.53, 6332.19, 6703.52, 5546.74, 4895.48, 5566.27, 4920.56, 5565.81, 4966.38, 5546.09, 5003.15, 5560.04, 5061.37, 5548.9, 5079.08, 5555.75, 5125.8, 5546.11, 5175.03, 5563.53, 5200.64, 5596.53, 4900, 5601.35, 4924.89, 5584.9, 4966.32, 5587.65, 5008.71, 5588.38, 5052.46, 5606.53, 5091.39, 5584.34, 5118.06, 5600.63, 5171.87, 5606.9, 5218.89, 5631.25, 4926.71, 5641.17, 4971.05, 5642.69, 5005.76, 5636.17, 5045.59, 5637.54, 5088.48, 5637.99, 5132.3, 5629.93, 5166.24, 5638.03, 5198.05, 5676.94, 4896.44, 5664.01, 4931.16, 5670.95, 4977.4, 5676.62, 4999.7, 5675.84, 5050.23, 5667.01, 5089.15, 5676.86, 5136.75, 5683.91, 5158.24, 5677.47, 5206.42, 5673.56, 5332.56, 5720.1, 4887.52, 5719.17, 4931.52, 5719.51, 4973.79, 5718.36, 5002.63, 5724.74, 5056.46, 5716.83, 5090.13, 5712.86, 5132.94, 5709.93, 5171.35, 5720.76, 5208.69, 5705.27, 5374.58, 5748.36, 4882.05, 5747.49, 4920.41, 5767.96, 4977.63, 5759.98, 5019.93, 5766.18, 5039.63, 5764.53, 5084.74, 5766.45, 5134.75, 5766.55, 5174.87, 5760.35, 5205.75, 5794.3, 4932.66, 5801.5, 4968.83, 5784.4, 5015.45, 5794.54, 5052.33, 5795.18, 5096.72, 5796.27, 5136.68, 5795.44, 5164.26, 5840.09, 4898, 5829.25, 4933.86, 5843.95, 4976.2, 5836.89, 5007.58, 5835.06, 5059.08, 5832.55, 5087.29, 5884.24, 4885.56, 5869.81, 4933.6, 5876.96, 4981.56, 5887.09, 5019.05, 5878.25, 5056.99, 5865.9, 5078.05, 5875.02, 5129.94, 5906.31, 4886.97, 5905.63, 4922.33, 5910.99, 4965.21, 5922.56, 5009.3, 5918.63, 5052.36, 5919.7, 5091.24, 5924.64, 5136.31, 5958.11, 4883.14, 5957, 4918.41, 5967.71, 4967.31, 5954.52, 5005.13, 5967.24, 5042.61, 6007.5, 4886.46, 5988.72, 4933.51, 5997.22, 4979.68, 6000.24, 5005.87, 6030.76, 4901.38, 6030.54, 4932.18, 6027.31, 4959.29, 6031.83, 5006.08, 6034.51, 5040.5, 6087.3, 4886.17, 6076.09, 4918.8, 6076.48, 4971.39, 6068.95, 5018.99, 6087.81, 5047.91, 6126.23, 4898.94, 6106.88, 4926.63, 6106.87, 4967.97, 6161.58, 4886.15, 6167.45, 4937.94, 6205.4, 4900.43, 6185.1, 4920.75, 6192.1, 4981.73, 6192.28, 5007.71, 6199.64, 5049.94, 6237.77, 4890.67, 6230.07, 4935.22, 6286.51, 4885.32, 6322.56, 4933.71, 6321.02, 4978.16, 6311.77, 5016.76, 6356.94, 4900.62, 6367.42, 4934.07, 6392.05, 4921.15, 5151.97, 5228.94, 5149.23, 5352.17, 5169.26, 5385.9, 5170.45, 5438.42, 5151.52, 5522.32, 5203.45, 5297.37, 5193.23, 5335.91, 5211.97, 5382.07, 5214.88, 5430.2, 5240.92, 5304.16, 5261.08, 5348.71, 5261.09, 5397.4, 5242.63, 5448.58, 5302.47, 5256.56, 5283.15, 5298.28, 5300.96, 5354.78, 5280.22, 5383.69, 5283.76, 5441.51, 5297.5, 5489.57, 5332.96, 5258.76, 5331.53, 5293.62, 5348.18, 5336.92, 5346.45, 5382.29, 5385.27, 5247.59, 5372.76, 5295.09, 5379.42, 5345.42, 5426.64, 5311.55, 5420.55, 5361.15, 5428.92, 5612.76, 5435.25, 5642.84, 5480.09, 5305.92, 5466.87, 5358.87, 5474.49, 5388.27, 5520.26, 5358.13, 5507.75, 5403.64, 5513.83, 5483.76, 5504.49, 5535.14, 5506.04, 5555.21, 5543.97, 5468.35, 5567.98, 5537.06, 5568.67, 5561.02, 5600.48, 5528, 5070.49, 5635.76, 5079.53, 5707.69, 5063.69, 5749.22, 5070.17, 5820.65, 5079.1, 5869.45, 5127.39, 5662.12, 5148.95, 5706.55, 5148.44, 5763.27, 5127.38, 5810.89, 5151.9, 5882.39, 5214.55, 5662.77, 5212.85, 5687.4, 5380.93, 5721.45, 5389.36, 5754.46, 5388.78, 5813.61, 5541.29, 6095.54, 5602.78, 6109.64, 5737.9, 6367.29, 5079.96, 6752.05, 5164.22, 6446.84, 5176.01, 6485.72, 5187.28, 6535.19, 5175.52, 6579.5, 5173.88, 6632.33, 5163.61, 6674.54, 5184.03, 6718.92, 5177.94, 6760.15, 5188.76, 6886.65, 5216.42, 6495.75, 5213.84, 6527.88, 5208.53, 6581.25, 5209.72, 6616.1, 5222.96, 6679.14, 5206.4, 6714.8, 5228.22, 6752.87, 5213.74, 6794.74, 5270.21, 6570.97, 5274.46, 6625.88, 5270.51, 6658.43, 5263.89, 6698.13, 5254.12, 6759.07, 5275.07, 6788.39, 5299.52, 6666.25, 5311.29, 6700.54, 5303.06, 6751.95, 5303.14, 6785.83, 5341.1, 6753.58, 5347.6, 6810.66, 5395.32, 6392.68, 5389.16, 6766.22, 5388.61, 6802.05, 5387.38, 6842.09, 5441.87, 6442.23, 5434.87, 6478.28, 5442.4, 6533.79, 5434.22, 6742.06, 5449.39, 6803.14, 5431.35, 6832.71, 5485.28, 6303.97, 5479.08, 6500.88, 5472, 6527.64, 5489.03, 6574.38, 5495.98, 6621.94, 5486.95, 6796.68, 5521.41, 6590.06, 5523.44, 6631.1, 5558.53, 6590.92, 5677.43, 6514.49, 5885.63, 6591.06, 4799.15, 5304.59, 4794.76, 5392.95, 4786.66, 5483.51, 4797.83, 5536.2, 4865.77, 5174.48, 4874.48, 5247.17, 4882.23, 5327.71, 4890.28, 5412.41, 4877.09, 5475.46, 4946.09, 5064.21, 4927.42, 5122.38, 4928.19, 5181.08, 4928.49, 5237, 4956.02, 5328.22, 4962.78, 5413.16, 4927.46, 5459.79, 5002.09, 5050.75, 5028.29, 5100.22, 5019.52, 5184.58, 4997.85, 5246.77, 5091.11, 4969.9, 5103.12, 5064.94, 5067.93, 5105.79, 5171.73, 4995.34, 5165.42, 5036.47, 5158.15, 5104.21, 5236.02, 4902.8, 5214.32, 4993.94, 5228.5, 5061.81, 5297.89, 4918.34, 5312.86, 4963.42, 5303.69, 5042.76, 5348.96, 4884.79, 5346.51, 4984.57, 5357.27, 5065.89, 5422.48, 4898.49, 5429.84, 4968.69, 5416.66, 5060.14, 4806.9, 5670.45, 4815.18, 5715.18, 4786.63, 5783.98, 4808.05, 5872.13, 4815.49, 5915.22, 4857, 5651.58, 4854.33, 5723.67, 4880.51, 5807.45, 4886.41, 5856.87, 4875, 5940.23, 4870.31, 5994.66, 4935.84, 5666.23, 4962.48, 5736.81, 4924.1, 5790.26, 4955.47, 5853.88, 4934.13, 5926.78, 4957.14, 5999.37, 4822.22, 6142.35, 4801.32, 6198.56, 4792.57, 6243.07, 4788.95, 6352.07, 4793.93, 6389.94, 4873.54, 6106.6, 4895.61, 6173.38, 4884.39, 6250.78, 4868.81, 6318.04, 4882.7, 6382.12, 4892.09, 6459.53, 4927.08, 6113.25, 4956.58, 6178.55, 4947.69, 6270.45, 4925.21, 6329.52, 4924.69, 6402.7, 4959.97, 6469.87, 4793.47, 6575.49, 4800.8, 6661.27, 4817.57, 6705.38, 4798.71, 6771.5, 4880.28, 6568.11, 4862.6, 6655.66, 4866.3, 6709.87, 4880.42, 6787.25, 4865.92, 6856.87, 4889.05, 6917.5, 4933.9, 6580.71, 4940.01, 6659.88, 4935.84, 6707.93, 4929.5, 6793.65, 4955.04, 6862.09, 4965.41, 6932.72, 4961.55, 7014.32, 5025.03, 6920.26, 4999.7, 7016.27, 5018.37, 7082.14, 5107.2, 7012.36, 5083.58, 7086.01, 5067.5, 7146.95, 5162.86, 6997.98, 5176.5, 7074.12, 5148.61, 7133.93, 5237.4, 7086.35, 5206.36, 7134.41, 5285.37, 7052.72, 5304.66, 7119.01, 5364.97, 7058.36, 5370.5, 7124.74, 5347.27, 7191.02, 5437.73, 7064.02, 5450.65, 7154.06, 5425.31, 7199.11, 5464.05, 6577.83, 5424.88, 6498.95, 5407.7, 6458.4, 5392.16, 6417.19, 5378.28, 6375.39, 5330.99, 6116.03, 5339.79, 5896.35, 5346.82, 5852.87, 5355.59, 5809.71, 5366.08, 5766.93, 5424.88, 5601.05, 5443.68, 5561.22, 5464.05, 5522.17, 5485.97, 5483.97, 5347.11, 6699.46, 5325.1, 6661.34, 5304.44, 6622.48, 5285.15, 6582.92, 5267.24, 6542.71, 5250.76, 6501.9, 5235.7, 6460.54, 5222.1, 6418.68, 5209.97, 6376.37, 5199.32, 6333.66, 5168.73, 6116, 5171.8, 5940.1, 5176.4, 5896.32, 5182.53, 5852.74, 5190.17, 5809.39, 5199.32, 5766.34, 5209.97, 5723.63, 5267.24, 5557.29, 5285.15, 5517.08, 5304.44, 5477.52, 5325.1, 5438.66, 5347.11, 5400.54 }
	-- the kerb palms: x, z on a sidewalk, and the way to its street (ax, az): 72 drops one that reaches over the lanes
	Z3.kerb = { 6406.66, 5555.59, 0.69, 0.72, 6352.96, 5558.42, 0.1, 0.99, 6193.53, 5561.54, -0.23, 0.97, 6148.58, 5472.31, -0.88, 0.47, 6096.17, 5373.73, -0.88, 0.47, 6046.5, 5280.31, -0.88, 0.47, 6057.3, 5224.11, -0.43, -0.9, 6094.35, 5208.46, -0.39, -0.92, 6132.05, 5194.47, -0.35, -0.94, 6170.34, 5182.17, -0.31, -0.95, 6209.13, 5171.58, -0.26, -0.96, 6248.36, 5162.73, -0.22, -0.98, 6287.95, 5155.63, -0.18, -0.98, 6327.8, 5150.29, -0.13, -0.99, 6367.81, 5146.73, -0.09, -1, 6419.94, 5145.08, -0.04, -1, 6447.09, 5195.98, 0.76, -0.66, 6447.09, 5302.91, 0.76, -0.66, 6447.09, 5409.84, 0.76, -0.66, 6447.09, 5516.77, 0.76, -0.66, 6425.89, 5617.35, -0.1, -1, 6447.55, 5665.03, 0.69, -0.73, 6447.55, 5776.38, 0.69, -0.73, 6447.55, 5887.72, 0.69, -0.73, 6447.55, 5999.06, 0.69, -0.73, 6445.5, 6105.67, 1, 0, 6445.5, 6217.02, 1, 0, 6445.5, 6328.36, 1, 0, 6420.81, 6484.39, 0.69, 0.73, 5997.32, 5721.22, 0.24, 0.97, 5921.88, 5665.7, -0.57, 0.82, 6111.01, 5503.55, 0.46, -0.89, 6154.5, 5587.81, 0.88, -0.47, 5886.64, 6027.71, 0.75, 0.66, 5793, 6025.5, 0, 1, 5897.49, 5707.02, 0, -1, 5974.49, 5762.36, 0.57, -0.82, 5932.95, 6096.92, 1, -0.06, 5936.91, 6128.12, 0.99, -0.13, 5942.83, 6159.02, 0.98, -0.19, 5950.7, 6189.47, 0.97, -0.25, 5960.47, 6219.37, 0.95, -0.31, 5972.11, 6248.59, 0.93, -0.37, 5943.72, 6292.95, 0.98, 0.21, 5860.74, 6336.42, 0.48, 0.87, 5796.72, 6073.34, -0.57, -0.82, 5891.53, 6074.5, 0, -1, 6077.13, 6462.89, 0.98, -0.19, 6017.73, 6535.32, 0.79, 0.62, 5887.15, 6376.49, -0.9, -0.44, 5970.65, 6331.53, -0.48, -0.87, 6352.43, 6541.5, 0.18, -0.98, 6406.73, 6544.49, 0.68, -0.73, 6447.49, 6592.18, 0.69, -0.72, 6447.49, 6699.1, 0.69, -0.72, 6447.49, 6806.03, 0.69, -0.72, 6447.49, 6912.96, 0.69, -0.72, 6414.88, 6957.16, 0.76, 0.66, 6367.77, 6953.27, -0.04, 1, 6327.99, 6949.73, -0.09, 1, 6288.32, 6944.43, -0.13, 0.99, 6248.93, 6937.39, -0.18, 0.98, 6209.88, 6928.6, -0.22, 0.98, 6171.26, 6918.1, -0.26, 0.97, 6133.14, 6905.91, -0.3, 0.95, 6095.59, 6892.04, -0.35, 0.94, 6058.7, 6876.52, -0.39, 0.92, 6022.53, 6859.39, -0.43, 0.9, 5987.15, 6840.68, -0.47, 0.88, 5952.63, 6820.42, -0.51, 0.86, 5919.04, 6798.65, -0.54, 0.84, 5919.96, 6736.88, -0.99, 0.13, 5985.1, 6653.51, -0.99, 0.13, 6052.51, 6570.4, -0.79, -0.62, 6117.01, 6487.85, -0.79, -0.62, 6419, 5096.09, 0, 1, 6364.69, 5097.83, 0.04, 1, 6322.37, 5101.59, 0.09, 1, 6280.36, 5107.22, 0.13, 0.99, 6238.63, 5114.71, 0.18, 0.98, 6197.28, 5124.04, 0.22, 0.98, 6156.39, 5135.2, 0.26, 0.96, 6116.03, 5148.17, 0.31, 0.95, 6076.28, 5162.91, 0.35, 0.94, 6037.23, 5179.41, 0.39, 0.92, 5927.14, 5237.72, 0.51, 0.86, 5892.95, 5259.82, 0.54, 0.84, 5859.74, 5283.36, 0.58, 0.82, 5827.56, 5308.29, 0.61, 0.79, 5796.47, 5334.58, 0.65, 0.76, 5766.53, 5362.16, 0.68, 0.74, 5737.79, 5391, 0.71, 0.71, 5636.8, 5356.54, 0.08, 1, 5773.24, 5424.83, -0.74, -0.67, 5800.5, 5397.47, -0.71, -0.71, 5828.9, 5371.3, -0.68, -0.74, 5858.39, 5346.37, -0.65, -0.76, 5888.92, 5322.72, -0.61, -0.79, 5920.43, 5300.39, -0.58, -0.82, 5952.86, 5279.42, -0.54, -0.84, 6029.26, 5348.11, 0.28, -0.96, 5773.79, 5563.26, -0.04, 1, 5612.24, 5554.85, 0.84, 0.54, 5591.41, 5590.92, 0.87, 0.5, 5572.17, 5627.86, 0.89, 0.46, 5554.57, 5665.61, 0.91, 0.42, 5172.17, 5569.83, -0.29, 0.96, 5135.12, 5563.25, -0.17, 0.98, 5077.22, 5560.82, -0.06, 1, 5042.61, 5479.2, -0.71, 0.71, 5394.41, 5144.5, -0.03, -1, 5483.4, 5184.12, 0.71, -0.71, 5609.3, 5395.01, 0.67, -0.74, 5599.41, 5685.34, -0.92, -0.38, 5616.12, 5649.53, -0.91, -0.42, 5634.37, 5614.48, -0.89, -0.46, 5654.13, 5580.26, -0.87, -0.5, 5754.09, 5605.65, -0.18, -0.98, 5612.95, 6026.52, 0.54, 0.84, 5524.67, 5990.67, -1, -0.04, 5528.11, 5951.33, -1, -0.09, 5533.27, 5912.19, -0.99, -0.13, 5540.13, 5873.3, -0.98, -0.17, 5548.68, 5834.75, -0.98, -0.22, 5558.9, 5796.62, -0.97, -0.26, 5511.86, 5782.91, 0.95, 0.3, 5501.09, 5823.11, 0.97, 0.26, 5492.08, 5863.75, 0.98, 0.22, 5484.84, 5904.74, 0.98, 0.17, 5479.41, 5946, 0.99, 0.13, 5475.77, 5987.46, 1, 0.09, 5042.6, 5973.79, -0.71, 0.71, 5042.6, 5866.57, -0.71, 0.71, 5042.6, 5759.34, -0.71, 0.71, 5042.6, 5652.11, -0.71, 0.71, 5080.31, 5607.91, -0.71, -0.71, 5129.37, 5611.89, 0.06, -1, 5160.89, 5617.49, 0.17, -0.98, 5475.83, 6113.24, 1, -0.04, 5479.56, 6155.35, 1, -0.09, 5135.77, 6255.56, 0.15, 0.99, 5102.31, 6257.76, 0.07, 1, 5047.24, 6258, 0.01, 1, 5019.07, 6227.35, -1, -0.1, 5029.17, 6170.3, -0.99, -0.17, 5039.5, 6111.55, -0.99, -0.17, 5528.26, 6149.93, -0.99, 0.13, 5524.72, 6109.98, -1, 0.09, 5621.1, 6072.54, -0.71, -0.7, 5703.77, 6424.6, 0.88, 0.48, 5607.25, 6431.89, -0.9, 0.44, 5590.22, 6392.92, -0.92, 0.4, 5575.04, 6353.19, -0.93, 0.36, 5561.74, 6312.79, -0.95, 0.31, 5550.35, 6271.81, -0.96, 0.27, 5502.85, 6283.83, 0.97, -0.22, 5514.85, 6327.02, 0.96, -0.27, 5528.87, 6369.61, 0.95, -0.31, 5544.88, 6411.48, 0.93, -0.36, 5562.83, 6452.57, 0.92, -0.4, 5621.28, 6559.84, 0.86, -0.52, 5641.44, 6590.43, 0.83, -0.55, 5662.77, 6620.23, 0.81, -0.58, 5607.17, 6709.21, 1, 0.1, 5481.5, 6920.24, 1, 0.04, 5389.64, 6957.4, 0.71, 0.71, 5044.5, 6606.86, -1, 0.03, 5039.56, 6453.9, -1, 0.1, 5029.17, 6394.7, -0.99, 0.17, 5019.01, 6337.2, -0.99, 0.17, 5052.14, 6304.98, -0.73, -0.69, 5104.12, 6306.73, -0.01, -1, 5141, 6304.27, -0.07, -1, 5702.05, 6590.95, -0.79, 0.61, 5681.82, 6562.68, -0.81, 0.58, 5662.69, 6533.66, -0.83, 0.55, 5733.15, 6460.95, -0.96, -0.27, 5907.68, 6677.85, 1, 0.09, 5826.85, 6726.89, -0.65, 0.76, 5799.03, 6701.12, -0.68, 0.73, 5772.32, 6674.21, -0.71, 0.7, 5736.83, 6708, 0.74, -0.67, 5764.99, 6736.37, 0.71, -0.7, 5794.32, 6763.53, 0.68, -0.73, 5891.5, 6839.18, 0.58, -0.81, 5926.91, 6862.12, 0.54, -0.84, 5963.29, 6883.48, 0.51, -0.86, 6000.59, 6903.2, 0.47, -0.88, 6038.72, 6921.26, 0.43, -0.9, 6077.61, 6937.61, 0.39, -0.92, 6117.18, 6952.23, 0.35, -0.94, 6157.37, 6965.09, 0.3, -0.95, 6198.08, 6976.16, 0.26, -0.97, 6239.24, 6985.42, 0.22, -0.98, 6280.77, 6992.85, 0.18, -0.98, 6322.59, 6998.43, 0.13, -0.99, 6364.67, 7002.17, 0.09, -1, 6418.86, 7003.91, 0.04, -1, 5641.65, 6741.8, -0.67, -0.74, 5393.76, 5095.5, 0, 1, 5284.02, 5096.31, 0.03, 1, 5252.76, 5099.58, 0.1, 0.99, 5221.62, 5106.17, 0.21, 0.98, 5191.34, 5115.97, 0.31, 0.95, 5162.24, 5128.88, 0.41, 0.91, 5134.66, 5144.77, 0.5, 0.87, 5108.88, 5163.45, 0.59, 0.81, 5085.2, 5184.72, 0.67, 0.74, 5063.88, 5208.35, 0.74, 0.67, 5045.14, 5234.09, 0.81, 0.59, 5029.19, 5261.64, 0.87, 0.5, 5016.21, 5290.7, 0.91, 0.41, 5006.34, 5320.96, 0.95, 0.31, 4999.69, 5352.09, 0.98, 0.21, 4996.34, 5383.51, 0.99, 0.1, 4995.5, 5483.09, 1, 0.03, 4995.5, 5655.62, 1, 0, 4995.5, 5760.88, 1, 0, 4995.5, 5866.12, 1, 0, 4995.5, 5971.38, 1, 0, 4990.93, 6105.15, 1, 0.1, 4980.83, 6162.2, 0.99, 0.17, 4970.5, 6220.95, 0.99, 0.17, 4970.44, 6343.6, 1, -0.1, 4980.83, 6402.8, 0.99, -0.17, 4990.99, 6460.3, 0.99, -0.17, 4995.5, 6616.74, 1, 0, 4996.31, 6715.98, 1, -0.03, 4999.58, 6747.24, 0.99, -0.1, 5006.17, 6778.38, 0.98, -0.21, 5015.97, 6808.66, 0.95, -0.31, 5028.88, 6837.76, 0.91, -0.41, 5044.77, 6865.34, 0.87, -0.5, 5063.45, 6891.12, 0.81, -0.59, 5084.72, 6914.8, 0.74, -0.67, 5108.35, 6936.12, 0.67, -0.74, 5134.09, 6954.86, 0.59, -0.81, 5161.64, 6970.81, 0.5, -0.87, 5190.7, 6983.79, 0.41, -0.91, 5220.96, 6993.66, 0.31, -0.95, 5252.09, 7000.31, 0.21, -0.98, 5283.51, 7003.66, 0.1, -0.99, 5393.59, 7004.5, 0.03, -1 }
	-- the props (each a unit the breakables pass knows): kind (lamp | bench | umbrella), x, z, facing x, z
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
		{ "bench", 6294.89, 6061.32, -0.98, -0.2 },
		{ "lamp", 6292.88, 6086.67, -0.83, -0.56 },
		{ "bench", 6270.22, 6098.23, -0.56, -0.83 },
		{ "lamp", 6250.88, 6114.73, -0.2, -0.98 },
		{ "bench", 6226.68, 6106.89, 0.2, -0.98 },
		{ "lamp", 6201.33, 6104.88, 0.56, -0.83 },
		{ "bench", 6189.77, 6082.22, 0.83, -0.56 },
		{ "lamp", 6173.27, 6062.88, 0.98, -0.2 },
		{ "bench", 6181.11, 6038.68, 0.98, 0.2 },
		{ "lamp", 6183.12, 6013.33, 0.83, 0.56 },
		{ "bench", 6205.78, 6001.77, 0.56, 0.83 },
		{ "lamp", 6225.12, 5985.27, 0.2, 0.98 },
		{ "bench", 6249.32, 5993.11, -0.2, 0.98 },
		{ "lamp", 6274.67, 5995.12, -0.56, 0.83 },
		{ "bench", 6286.23, 6017.78, -0.83, 0.56 },
		{ "lamp", 6302.73, 6037.12, -0.98, 0.2 },
		{ "bench", 5391.99, 6425.61, -0.94, 0.34 },
		{ "bench", 5366.08, 6344.5, -0.96, 0.27 },
		{ "bench", 5333.4, 6177.48, -0.99, 0.12 },
		{ "bench", 5326.82, 6092.58, -1, 0.04 },
		{ "bench", 5326.82, 6007.42, -1, -0.04 },
		{ "bench", 5333.4, 5922.52, -0.99, -0.12 },
		{ "bench", 5346.51, 5838.38, -0.98, -0.19 },
		{ "bench", 5366.08, 5755.5, -0.96, -0.27 },
		{ "bench", 5256.03, 6507.23, 0.93, -0.36 },
		{ "bench", 5227.81, 6426.98, 0.95, -0.3 },
		{ "bench", 5205.08, 6345.01, 0.97, -0.23 },
		{ "bench", 5170.72, 6092.53, 1, -0.03 },
		{ "bench", 5170.72, 6007.47, 1, 0.03 },
		{ "bench", 5176.47, 5922.6, 0.99, 0.1 },
		{ "bench", 5187.94, 5838.31, 0.99, 0.17 },
		{ "bench", 5205.08, 5754.99, 0.97, 0.23 },
		{ "bench", 5227.81, 5673.02, 0.95, 0.3 },
		{ "umbrella", 5146.78, 5869.71, 1, 0 },
		{ "umbrella", 5161.87, 5782.66, 1, 0 },
		{ "umbrella", 5196.14, 5688.61, 1, 0 },
		{ "umbrella", 5142.01, 5835.97, 1, 0 },
		{ "umbrella", 5173.19, 5866.13, 1, 0 },
		{ "umbrella", 5169.31, 5979.09, 1, 0 },
		{ "umbrella", 5179.47, 5813.15, 1, 0 },
		{ "umbrella", 5174.39, 5676.85, 1, 0 },
		{ "umbrella", 5136.36, 5914.97, 1, 0 },
		{ "umbrella", 5161.86, 5911.21, 1, 0 },
		{ "umbrella", 5180.45, 5881.37, 1, 0 },
		{ "umbrella", 5176.46, 5702.78, 1, 0 },
		{ "umbrella", 5151.07, 5814.17, 1, 0 },
		{ "umbrella", 5182.92, 5758.15, 1, 0 },
		{ "umbrella", 5182.76, 5724.51, 1, 0 },
		{ "umbrella", 5182.15, 5657.59, 1, 0 },
	}
	-- THE SQUARE (the fan's square inside the spine, furnished): its middle, the plaza's and the fountain's radii, the paths
	-- (a, b, width), the bandshell (centre, front, width, depth)
	Z3.square = { x = 6238, z = 6050, plaza = 74, fountain = 24, paths = { { 6236.17, 5978.02, 6227.54, 5672.98, 12 }, { 6198.82, 5989.6, 6078.22, 5805.08, 12 }, { 6190.38, 6104, 6054.54, 6257.01, 12 }, { 6222.94, 6120.41, 6165.11, 6386.48, 12 }, { 6310, 6050, 6440, 6050, 16 } },
		bandshell = { x = 6114, z = 6050, fx = 1, fz = 0, w = 56, d = 44 } }
	-- the bridges: the chain, its stretch over the lagoon (a, b on its middle line), deck width; piers at the water's edges
	Z3.bridges = {
		{ chain = "CZAxisb", ax = 5323, az = 6050, bx = 5173, bz = 6050, width = 36 },
		{ chain = "CZMarlin", ax = 5389.6, az = 5672.18, bx = 5248.64, bz = 5620.89, width = 36 },
		{ chain = "CZTarpon1", ax = 5340.31, az = 6244.83, bx = 5192.66, bz = 6271.28, width = 36 },
	}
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
		local zh, zm = W.Z3b.ground(x, z) -- (contract Z3b: the lagoon, Sea Fan's pavings, lawns and lido)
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
