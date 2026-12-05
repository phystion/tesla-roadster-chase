-- map-expansion/layouts/west.lua: the WEST (contracts/I_west_frame.md; layout.lua's region "west", built after the
-- mainland), as data in south's and the mainland's layout shape for the same builders: the west land and the sea round
-- it, NEON HARBOR's ring road, its grid of long narrow blocks with a central park and one diagonal avenue, the docks on
-- its east shore, the Westway's sea bridge from the mainland's Westway, and the world's border carried round it.
-- Frames only: no buildings, props, tunnels, signals, signs or sidewalks (the city kit builds those from W.Grids); the
-- underground level under the city's core is a later stage (nothing here stands in its way: every road is at y 0).
-- Every number is world studs, +x east, +z south.
-- THE FOURTH WORLD LAYOUT (contracts/L_cities_closer.md, 2026-11-21: the user drove the built frame and found Neon
-- Harbor "way too far"; the approved picture: tools/frame_overview_v4.py): EVERYTHING HERE STANDS 10,400 EAST OF WHERE
-- IT WAS FIRST BUILT (the land, the ring road's box x -15,300 .. -10,900, the grid, the park, the diagonal, the links,
-- the dock roads: the designs are the third layout's, only moved; node names made from places change with it). The
-- mainland's west end is trimmed (layouts/main.lua), so the Westway's bridge is short: about 3,640 studs from the
-- Westway's new end. The land now reaches east of x -11,008 into tiles the mainland's slabs wrote as sea: W.Reshape.
-- _G.MX_RESHAPE = "sea" (nil for every ordinary run): W.height gives the sea floor everywhere, so 20_terrain.lua
-- "reshape" run with it set writes W.Reshape's tiles back as the sea they were (the reshape's undo).
local V3 = Vector3.new
local W = {}
local SEA_ONLY = _G.MX_RESHAPE == "sea"
W.root, W.label, W.tag = "MXWest", "MX West", "west"
-- its road data block right after the mainland's; its junctions with lights are the grid's (MXW_...); the WorldBounds
-- line it replaces is the one the mainland's block wrote; its slip-road rows stand between its own comment lines; it
-- names a node of the mainland's block (the Westway's last), so the new module is run before it is written
W.net = { name = "MX WEST", after = "-- MX MAIN END\n", prefix = "MXW_", wasNote = " -- MX MAIN: max was x 15412, z 10712", run = true }
W.Records = { beds = "WestBeds", bounds = "WestBounds", walls = "WestWalls" }
W.TerrainRecord = "WestTerrain"
-- (60_world.lua "traffic") the planning session's, after its gate: 2,353 cars planned with the west in
W.TrafficCap = { from = "	MaxCars = 2000, -- MX MAIN: was 1600; MX SOUTH: was 900; CITY2: was 700;", to = "	MaxCars = 2600, -- MX WEST: was 2000; MX MAIN: was 1600; MX SOUTH: was 900; CITY2: was 700;", was = 2000, now = 2600 }
W.TOP = 0.4
W.SURF = -0.2 -- the plain's visible ground
W.SEA = -3
W.FLOOR = -22
-- (10_clear.lua walks a bed's line until it is past this shore, going south: the west's one bed is given only where
-- it lies on today's land, so no segment of it is ever past)
W.OldShore = math.huge
local ROOT = W.root
local HALF = 33 -- a highway's half width: six lanes, no breakdown lane (the user, 2026-11-21)
local NOSE = 10 -- build/map/sliproads.lua's NOSE_PAD: a junction's opening in a highway's barrier = half the road + this
local SLIP = { exit = 110, merge = 110, reach = 80 } -- south's (the old Ring's own numbers of 2026-10-27)
-- RoadNetwork.slipSides caps an exit or a merge lane to 80 % of the highway edge it runs on, less 2: the least edge
-- beside a junction that keeps the lanes whole (140; in whole studs: a dock road's node is named by it)
local LANE_EDGE = math.ceil((math.max(SLIP.exit, SLIP.merge) + 2) / 0.8 - 1e-9)
local WIDE = { kind = "road", width = 52, lanes = 4, speed = 70 } -- south's boulevard
local NARROW = { kind = "road", width = 36, lanes = 2, speed = 55 } -- south's street
local WALK = { wide = 14, narrow = 12 }
local EDGE = NARROW.width / 2 -- (the grid's edge avenues and edge streets are all narrow)
local LAMPS = 240 -- a street's lamps (south's)
-- PEDS = false, as south's: Shared/Peds spreads PedConfig.Count people over every road with a sidewalk width in the road
-- data; the widths stand in W.Grids for the kit
local PEDS = false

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
-- (x, z) as a flat point
local function P(x: number, z: number): Vector3
	return V3(x, 0, z)
end
-- signed distance to a polygon { { x, z } } (negative inside)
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
-- distance from (x, z) to the segment (ax, az) - (bx, bz), and the place along it (0 .. 1)
local function segD(ax: number, az: number, bx: number, bz: number, x: number, z: number): (number, number)
	local dx, dz = bx - ax, bz - az
	local l2 = dx * dx + dz * dz
	local u = if l2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / l2, 0, 1) else 0
	return math.sqrt((ax + dx * u - x) ^ 2 + (az + dz * u - z) ^ 2), u
end
-- distance from (x, z) to a box { x0, x1, z0, z1 } (0 inside)
local function boxD(b: any, x: number, z: number): number
	local dx, dz = math.max(b.x0 - x, 0, x - b.x1), math.max(b.z0 - z, 0, z - b.z1)
	return math.sqrt(dx * dx + dz * dz)
end
-- a place's node name, prefix .. x .. "_" .. z, a minus written "m" (the mainland's: 60_world keeps junction names of
-- letters, digits and _ in RoadNetwork.Signals); whole studs only ("%d" takes no fraction)
local function nodeName(prefix: string, x: number, z: number): string
	local function n(v: number): string
		return if v < 0 then ("m%d"):format(-v) else ("%d"):format(v)
	end
	return prefix .. n(x) .. "_" .. n(z)
end
-- a polygon's corners moved in by `round` (the land is the polygon grown again by it, so its corners are rounded: south's
-- and the mainland's method). The corners run counter-clockwise in (x, z): the land is left of each edge.
local function core(corners: { { number } }, round: number): { { number } }
	local out, area = {}, 0
	for i, a in corners do
		local p, q = corners[(i - 2) % #corners + 1], corners[i % #corners + 1]
		local u1, u2 = V3(a[1] - p[1], 0, a[2] - p[2]).Unit, V3(q[1] - a[1], 0, q[2] - a[2]).Unit
		local n1, n2 = V3(-u1.Z, 0, u1.X), V3(-u2.Z, 0, u2.X)
		local c = V3(a[1], 0, a[2]) + (n1 + n2) * (round / (1 + n1:Dot(n2)))
		out[i] = { c.X, c.Z }
		area += a[1] * q[2] - q[1] * a[2]
	end
	assert(area > 0, "a land's corners are not counter-clockwise")
	return out
end

----------------------------------------------------------------------------------------
-- THE LAND: the third layout's corners (counter-clockwise from the east shore's south end), each 10,400 further east,
-- rounded with radius 600; south's beach and sea floor outside it. The mainland's shore (a copy of layouts/main.lua's
-- LAND_V4, the same rounding: if that land changes, this must follow) is here for the bridge's profile (where its deck
-- leaves the mainland) and for the sea between the two lands.
----------------------------------------------------------------------------------------
local LAND = { { -10800, 2700 }, { -15100, 3000 }, { -18100, 600 }, { -18300, -3500 }, { -15600, -6400 }, { -12100, -6600 }, { -10100, -4300 },
	{ -9800, -400 } }
local ROUND = 600
W.Land = { corners = LAND, round = ROUND } -- (75_map.lua draws the beach and the shore along this outline)
local CORE = core(LAND, ROUND)
-- signed distance to the west land's shore (negative on land)
function W.sdf(x: number, z: number): number
	return polyD(CORE, x, z) - ROUND
end
local MAIN_CORE = core({ { -7600, 2290 }, { -8300, 300 }, { -7700, -2200 }, { -6500, -4200 }, { -4200, -6900 }, { -1600, -8400 }, { -900, -9500 },
	{ 1500, -9500 }, { 2200, -8400 }, { 6500, -8200 }, { 12300, -7800 }, { 14600, -5800 }, { 14600, -3300 }, { 13000, -2600 }, { 12300, -200 },
	{ 12000, 2290 } }, 600)
local function mainD(x: number, z: number): number
	return polyD(MAIN_CORE, x, z) - 600
end
-- the points of a rounded land's shore: every `step` along each side and round each corner (the land is convex)
local function shorePoints(corners: { { number } }, round: number, step: number): { Vector3 }
	local c = core(corners, round)
	local out = {}
	for i, a in c do
		local b, p = c[i % #c + 1], c[(i - 2) % #c + 1]
		local A, B = P(a[1], a[2]), P(b[1], b[2])
		local u, before = (B - A).Unit, (A - P(p[1], p[2])).Unit
		-- (the land is left of each side: the sea is on its right, which is (-u.Z, 0, u.X) turned round)
		local n0, n1 = V3(before.Z, 0, -before.X), V3(u.Z, 0, -u.X)
		local turn = math.acos(math.clamp(n0:Dot(n1), -1, 1))
		for k = 0, math.ceil(turn * round / step) do
			local f = k / math.max(1, math.ceil(turn * round / step))
			table.insert(out, A + (n0 + (n1 - n0) * f).Unit * round)
		end
		for t = 0, (B - A).Magnitude, step do table.insert(out, A + u * t + n1 * round) end
	end
	return out
end
-- THE SEA BETWEEN THE TWO LANDS: 1,400 or more everywhere (the contract's)
for _, q in shorePoints(LAND, ROUND, 16) do
	assert(math.abs(W.sdf(q.X, q.Z)) < 0.05, "a shore point that is not on the shore")
	assert(mainD(q.X, q.Z) >= 1400, ("less than 1,400 of sea to the mainland at (%.0f, %.0f)"):format(q.X, q.Z))
end

-- THE TERRAIN WRITTEN (city2/20_terrain.lua): NEW (W.Slabs: recorded, "undo" clears it): everything west of the
-- mainland's slabs (their west edge x -11,008) to x -19,968, 768 past the border, where nothing stands once the third
-- layout's west is undone: a tile that holds any terrain is kept (expect none).
-- WRITTEN AGAIN (W.Reshape, 20_terrain.lua "reshape": no record): the mainland's own tiles, plain sea today, that the
-- west land or its beach reaches: every tile of the mainland's three western slabs (their grids: a copy of
-- layouts/main.lua's W.Slabs 1 .. 3) with a point of its 9 x 9 lattice within 190 of the shore, which is the tile
-- writer's own test for a tile it lays voxel by voxel. So no tile outside the list holds any beach (150 wide), and the
-- mainland's own shore is nowhere near one (asserted: 600 or more). Written to y 40 at least (the hills end at 30).
-- Its undo: "reshape" with _G.MX_RESHAPE = "sea".
W.Slabs = { { x0 = -19968, x1 = -11008, z0 = -8448, z1 = 5120 } }
W.MergeX = -math.huge -- (every tile far from the land is plain sea)
do
	local MAIN_SLABS = { { x0 = -11008, x1 = 15616, z0 = -10496, z1 = -2400 }, { x0 = -11008, x1 = -2800, z0 = -2400, z1 = 3600 },
		{ x0 = -11008, x1 = -3072, z0 = 3600, z1 = 5120 } }
	local tiles = {}
	for _, S in MAIN_SLABS do
		assert(S.x0 == W.Slabs[1].x1, "the mainland's slabs do not begin where this layout's ends")
		for x = S.x0, S.x1 - 1, 256 do
			for z = S.z0, S.z1 - 1, 256 do
				local x1, z1 = math.min(x + 256, S.x1), math.min(z + 256, S.z1)
				-- (cheap first: a tile's half diagonal is 182)
				if W.sdf((x + x1) / 2, (z + z1) / 2) <= 190 + 182 then
					local nearest, main = math.huge, math.huge
					for i = 0, 8 do
						for k = 0, 8 do
							local px, pz = x + (x1 - x) * i / 8, z + (z1 - z) * k / 8
							nearest, main = math.min(nearest, W.sdf(px, pz)), math.min(main, mainD(px, pz))
						end
					end
					if nearest <= 190 then
						assert(main >= 600, "a tile the west land reaches holds the mainland's shore")
						table.insert(tiles, { x0 = x, x1 = x1, z0 = z, z1 = z1 })
					end
				end
			end
		end
	end
	W.Reshape = { tiles = tiles, clearTo = 40 }
end

----------------------------------------------------------------------------------------
-- NEON HARBOR: the ring road's box, the grid inset 320 in it: 8 avenues (north-south; 7 gaps of 537, one of them 538:
-- whole studs, for the nodes' names) and 11 streets (east-west; 10 gaps of 296): long narrow blocks. Avenues 3 and 6 and
-- street 6 are the boulevards (indexes 1-based, as the contract counts them). THE PARK: no street inside the rectangle
-- between avenues 4 and 6 and streets 4 and 8: avenue 5 stops at streets 4 and 8, streets 5, 6 and 7 at avenues 4 and 6.
----------------------------------------------------------------------------------------
local RING = { x0 = -15300, z0 = -3600, x1 = -10900, z1 = 0, r = 700 }
local INSET = 320
local xs, zs = {}, {}
for i = 1, 8 do xs[i] = math.round(RING.x0 + INSET + (i - 1) * (RING.x1 - RING.x0 - 2 * INSET) / 7) end
for k = 1, 11 do zs[k] = RING.z0 + INSET + (k - 1) * (RING.z1 - RING.z0 - 2 * INSET) / 10 end
local WIDE_X, WIDE_Z = { [3] = true, [6] = true }, { [6] = true }
local PARK = { i0 = 4, i1 = 6, k0 = 4, k1 = 8 }
local function halfX(i: number): number
	return (if WIDE_X[i] then WIDE else NARROW).width / 2
end
local function halfZ(k: number): number
	return (if WIDE_Z[k] then WIDE else NARROW).width / 2
end
local function at(i: number, k: number): Vector3
	return P(xs[i], zs[k])
end
local function crossName(i: number, k: number): string
	return nodeName("MXW_", xs[i], zs[k])
end
-- the paved ground: the grid and its outermost sidewalks; the park's grass, inside its edge streets' sidewalks
local PAVED = { x0 = xs[1] - EDGE - WALK.narrow, x1 = xs[#xs] + EDGE + WALK.narrow, z0 = zs[1] - EDGE - WALK.narrow, z1 = zs[#zs] + EDGE + WALK.narrow }
local function verge(wide: boolean?): number
	return if wide then WIDE.width / 2 + WALK.wide else NARROW.width / 2 + WALK.narrow
end
local PARK_GRASS = { x0 = xs[PARK.i0] + verge(WIDE_X[PARK.i0]), x1 = xs[PARK.i1] - verge(WIDE_X[PARK.i1]),
	z0 = zs[PARK.k0] + verge(WIDE_Z[PARK.k0]), z1 = zs[PARK.k1] - verge(WIDE_Z[PARK.k1]) }
-- signed distance to the ring road's centre line (negative inside it)
local function ringD(x: number, z: number): number
	local qx = math.abs(x - (RING.x0 + RING.x1) / 2) - ((RING.x1 - RING.x0) / 2 - RING.r)
	local qz = math.abs(z - (RING.z0 + RING.z1) / 2) - ((RING.z1 - RING.z0) / 2 - RING.r)
	return math.sqrt(math.max(qx, 0) ^ 2 + math.max(qz, 0) ^ 2) + math.min(math.max(qx, qz), 0) - RING.r
end
-- a city street's chain: the boulevard's or the street's lanes (and its sidewalk width once PEDS is on)
local function street(wide: boolean, extra: any): any
	local walk = if not PEDS then nil elseif wide then WALK.wide else WALK.narrow
	return with(with(if wide then WIDE else NARROW, { root = ROOT, lampStep = LAMPS, district = "NeonHarbor", sidewalk = walk }), extra)
end

W.Chains, W.Slips, W.Signals, W.Existing = {}, {}, {}, {}

----------------------------------------------------------------------------------------
-- THE LINKS on to the ring (the user, 2026-11-21: "Every boulevard + every 2nd street"; each meets the ring by an exit
-- and a merge lane, never square on): the boulevards 3 and 6 north and south and every second of the other avenues the
-- ring's straight sides can take (2, 4, 5, 7: the 1st and the 3rd), street 6 west and east and every second street
-- beside it (4 and 8, the park's edge streets). Avenues 1 and 8 and streets 1, 2, 10 and 11 would meet the ring inside
-- its rounded corners. Each { from (its grid node), to (on the ring), wide, side }.
----------------------------------------------------------------------------------------
local LINKS = {}
for _, i in { 2, 3, 5, 6 } do
	table.insert(LINKS, { at(i, 1), P(xs[i], RING.z0), wide = WIDE_X[i] == true, side = "n" })
	table.insert(LINKS, { at(i, #zs), P(xs[i], RING.z1), wide = WIDE_X[i] == true, side = "s" })
end
for _, k in { 4, 6, 8 } do
	table.insert(LINKS, { at(1, k), P(RING.x0, zs[k]), wide = WIDE_Z[k] == true, side = "w" })
	table.insert(LINKS, { at(#xs, k), P(RING.x1, zs[k]), wide = WIDE_Z[k] == true, side = "e" })
end
-- THE DOCK ROADS leave the ring's east side outward. The contract's z -3,000, -1,200 and -500 cannot be had: that side
-- is straight only from z -2,900 to -700 (the corners' radius 700), and an exit and a merge lane need LANE_EDGE of
-- straight ring before and after their junction. So each stands at the nearest place that takes its lanes whole: the
-- north one LANE_EDGE inside the straight's north end, the south one LANE_EDGE inside its south end, the middle one on
-- street 8's node (8 from the asked -1,200: two junctions 8 apart would leave no room for either's lanes).
local DOCKS = { RING.z0 + RING.r + LANE_EDGE, zs[8], RING.z1 - RING.r - LANE_EDGE }
-- THE WESTWAY BRIDGE: on from the mainland's Westway, whose last node MXWW_36 (-7950, 0) stands short of its trimmed
-- west shore (layouts/main.lua's "Westway", 36 nodes in the fourth layout; chain WestwayStub1 in RoadNetwork), due west
-- to (-8500, 0), south-west over the sea to (-10300, -1800) on the docks' apron and due west to the ring's east side at
-- street 6's node: the boulevard runs on from the bridge to the park. About 3,640 studs (it was 12,114).
local BRIDGE_FROM = "MXWW_36"
local BRIDGE_VERTS = { P(-7950, 0), P(-8500, 0), P(-10300, -1800), P(RING.x1, zs[6]) }
assert(zs[6] == -1800, "street 6 does not lie on the bridge's landing line")
W.Existing[BRIDGE_FROM] = true

----------------------------------------------------------------------------------------
-- THE RING ROAD [MXWR_], the game's highway, closed, clockwise from its north-west corner as south's CRing (the inside
-- on the right): on each straight side a node at each end, at every junction and at most 300 apart; round each corner
-- 6 points of its arc (chords of 157, south's). A junction lies on a straight side, 50+ clear of the corners (gate
-- G1's lesson: one in a corner's arc puts the ring's nodes out of order), with LANE_EDGE of ring on both its sides.
----------------------------------------------------------------------------------------
local stops = {}
local function stop(p: Vector3)
	for _, s in stops do
		if (s - p).Magnitude < 0.01 then return end -- (two roads at one node: street 6's link and the bridge, street 8's and a dock road)
	end
	table.insert(stops, p)
end
stop(BRIDGE_VERTS[#BRIDGE_VERTS])
for _, l in LINKS do stop(l[2]) end
for _, z in DOCKS do stop(P(RING.x1, z)) end
for _, p in stops do
	local onX = (math.abs(p.Z - RING.z0) < 1 or math.abs(p.Z - RING.z1) < 1) and p.X >= RING.x0 + RING.r + 50 and p.X <= RING.x1 - RING.r - 50
	local onZ = (math.abs(p.X - RING.x0) < 1 or math.abs(p.X - RING.x1) < 1) and p.Z >= RING.z0 + RING.r + 50 and p.Z <= RING.z1 - RING.r - 50
	assert(onX or onZ, "a ring junction off its straight sides: " .. tostring(p))
end
local ringPts = {}
do
	local corners = { P(RING.x0, RING.z0), P(RING.x1, RING.z0), P(RING.x1, RING.z1), P(RING.x0, RING.z1) }
	local chords = math.round(math.pi / 2 * RING.r / 157)
	for c = 1, 4 do
		local a, b, nb = corners[c], corners[c % 4 + 1], corners[(c + 1) % 4 + 1]
		local u, side = (b - a).Unit, (b - a).Magnitude
		local s0, s1 = a + u * RING.r, b - u * RING.r
		local on = {}
		for _, s in stops do
			local d = s - a
			if math.abs(d.X * u.Z - d.Z * u.X) < 1 and d:Dot(u) >= -1 and d:Dot(u) <= side + 1 then table.insert(on, s) end
		end
		table.sort(on, function(p, q) return (p - a).Magnitude < (q - a).Magnitude end)
		local run = { s0 }
		for _, s in on do table.insert(run, s) end
		table.insert(run, s1)
		table.insert(ringPts, s0)
		for j = 2, #run do
			local q, w = run[j - 1], run[j]
			local len = (w - q).Magnitude
			assert(len >= LANE_EDGE - 0.01, "a ring junction with no room for its lanes at " .. tostring(if j == #run then q else w))
			local n = math.ceil(len / 300)
			for k = 1, n do table.insert(ringPts, if k == n then w else q:Lerp(w, k / n)) end
		end
		local centre = s1 + (nb - b).Unit * RING.r
		for k = 1, chords - 1 do
			local ang = (math.pi / 2) * k / chords
			table.insert(ringPts, centre + (s1 - centre) * math.cos(ang) + (b - s1) * math.sin(ang))
		end
	end
	table.insert(ringPts, ringPts[1])
end
local ringNames = {}
for i in ringPts do ringNames[i] = ("MXWR_%02d"):format(i) end
ringNames[#ringPts] = ringNames[1]
local function ringNode(p: Vector3): (number, string)
	for i, q in ringPts do
		if (q - p).Magnitude < 0.01 then return i, ringNames[i] end
	end
	error("no ring node at " .. tostring(p))
end
-- At each junction the ring's barrier has the flat opening the slip roads' builder expects (half the meeting road +
-- NOSE: its nose barrier fills exactly that, and it trims the barrier only where an exit or a merge lane crosses): on
-- the inside for a link, on the outside for a dock road and the bridge. No lamp within 150 of a junction, where those
-- lanes run.
local mouths, ringLampGaps = {}, {}
for _, l in LINKS do
	table.insert(mouths, { side = 1, i = (ringNode(l[2])), half = (if l.wide then WIDE else NARROW).width / 2 + NOSE })
end
for _, z in DOCKS do table.insert(mouths, { side = -1, i = (ringNode(P(RING.x1, z))), half = EDGE + NOSE }) end
table.insert(mouths, { side = -1, i = (ringNode(BRIDGE_VERTS[#BRIDGE_VERTS])), half = HALF + NOSE })
do
	local arc, along = 0, {}
	for i = 2, #ringPts do
		arc += (ringPts[i] - ringPts[i - 1]).Magnitude
		along[i] = arc
	end
	for _, m in mouths do table.insert(ringLampGaps, { along[m.i] - 150, along[m.i] + 150 }) end
end
table.insert(W.Chains, { name = "WRing", root = ROOT, kind = "highway", width = 2 * HALF, lanes = 6, speed = 95, pts = ringPts, nodes = ringNames,
	closed = true, lampStep = 220, lampGaps = ringLampGaps, mouths = mouths })

----------------------------------------------------------------------------------------
-- THE DIAGONAL AVENUE ("Broadway"), a boulevard: one straight line from avenue 1, half a block north of the grid's
-- south-west corner, to avenue 8 between streets 3 and 4, climbing one street's gap per avenue's gap. So it meets every
-- avenue and every street it crosses in the middle of a block: 148 from the nearest grid node on an avenue, 268 on a
-- street (the contract asks 90), its junctions 307 apart. It is cut at the park: it stops on avenue 4 and starts again
-- on avenue 6, the park's west and east edge streets. DIAG.legs: the avenues each built stretch runs between.
-- HOW A SKEW JOINT IS LAID (the road layer cuts a deck square to its own line, so two decks that cross at an angle and
-- are trimmed clear of each other leave a three-cornered hole): one road's deck runs THROUGH the junction; the other's
-- two decks START at the junction's node, each pushed under the through deck (`lowStart`: its first point 0.05 lower,
-- as the Bayline starts under the Coast highway and the Westway under the Coast's bend) just far enough that its square
-- end lies wholly under that deck (`tuck`). No hole, and the two tops 0.04 or more apart wherever one lies over the
-- other (the game's rule for surfaces that overlap). Seen from the minor road, the junction is its deck's first stretch
-- (`junctions` at point 1, as south's avenues' ends): no paint and no lamp until its deck is wholly clear of the through
-- road, its stop line 2.5 further. On the through road the junction's box is as long as the minor road's deck reaches
-- along it at its edges (`half`), a stop line 4 outside it each way.
-- The road with room for the other's end under it runs through: every AVENUE over the diagonal (they meet at 61
-- degrees: the diagonal's end reaches 25 across, under 36), the DIAGONAL over every street (29 degrees: a street's end
-- reaches 32 across, under 52; the diagonal's would reach 46 across a 36 street). So the avenues stay one chain each,
-- and the diagonal and the streets it crosses are cut into chains: each stretch of the diagonal between two avenues is
-- two chains that start under their avenues and meet end to end on the street between them.
----------------------------------------------------------------------------------------
local DIAG = { a = P(xs[1], (zs[10] + zs[11]) / 2), b = P(xs[#xs], (zs[3] + zs[4]) / 2), half = WIDE.width / 2, legs = { { 1, PARK.i0 }, { PARK.i1, #xs } } }
do
	local u = (DIAG.b - DIAG.a).Unit
	DIAG.u = u
	DIAG.sin, DIAG.cos = math.abs(u.Z), math.abs(u.X) -- of its angle with the streets; with the avenues the other way round
end
-- a skew joint's numbers: `through` and `minor` are the two roads' half widths, sin / cos of the angle between them.
-- tuck = where the minor deck starts, along its line from the node (a stud deeper than its far corner needs, so no
-- hairline shows); box = its junction's half (seen from its deck's start); half = the through road's junction's.
local function skew(through: number, minor: number, sin: number, cos: number): (number, number, number)
	local tuck = (through - minor * cos) / sin - 1
	assert(tuck >= 0, "a skew joint whose minor road is too wide to end under the other's deck")
	local clear = (through + minor * cos) / sin
	return tuck, clear - tuck - 1.5, (minor + through * cos) / sin
end
-- where it meets avenue i (onAv[i]) and, between avenues i and i + 1, the one street it crosses (onSt[k], its block i)
local onAv, onSt = {}, {}
for _, leg in DIAG.legs do
	for i = leg[1], leg[2] do
		local z = DIAG.a.Z + (DIAG.b.Z - DIAG.a.Z) * (xs[i] - DIAG.a.X) / (DIAG.b.X - DIAG.a.X)
		for _, zk in zs do assert(math.abs(z - zk) >= 90, "the diagonal meets avenue " .. i .. " within 90 of a grid node") end
		local tuck, box, half = skew(halfX(i), DIAG.half, DIAG.cos, DIAG.sin)
		onAv[i] = { p = P(xs[i], z), name = "MXWX_A" .. i, tuck = tuck, box = box, half = half }
	end
	for i = leg[1], leg[2] - 1 do
		local found = 0
		for k, z in zs do
			if (z - onAv[i].p.Z) * (z - onAv[i + 1].p.Z) < 0 then
				local x = DIAG.a.X + (DIAG.b.X - DIAG.a.X) * (z - DIAG.a.Z) / (DIAG.b.Z - DIAG.a.Z)
				assert(x - xs[i] >= 90 and xs[i + 1] - x >= 90, "the diagonal crosses street " .. k .. " within 90 of a grid node")
				local tuck, box, half = skew(DIAG.half, halfZ(k), DIAG.sin, DIAG.cos)
				onSt[k] = { p = P(x, z), name = "MXWX_S" .. k, i = i, tuck = tuck, box = box, half = half }
				found += 1
			end
		end
		assert(found == 1, "the diagonal does not cross exactly one street between avenues " .. i .. " and " .. i + 1)
	end
end
-- (it stops on the park's edge AVENUES, inside the park's span)
for _, i in { PARK.i0, PARK.i1 } do
	assert(onAv[i].p.Z > zs[PARK.k0] + 90 and onAv[i].p.Z < zs[PARK.k1] - 90, "the diagonal does not stop on the park's edge avenue " .. i)
end

----------------------------------------------------------------------------------------
-- THE AVENUES: one chain each through every crossing, as south's (avenue 5 two: north and south of the park), with a
-- node where the diagonal meets it. A boulevard runs on into its links at both ends. Every other end reaches on over
-- its last crossing to that street's far side (the street's blocks, trimmed at both ends, leave the crossing to it): at
-- a T (the grid's edge, the park's) it has its stop line (a junction box seen from the deck's end, twice that street's
-- half width long), at a corner of the grid none.
----------------------------------------------------------------------------------------
for i in xs do
	local cut = i > PARK.i0 and i < PARK.i1
	for n, span in (if cut then { { 1, PARK.k0 }, { PARK.k1, #zs } } else { { 1, #zs } }) do
		local pts, nodes, junctions = {}, {}, {}
		local d = onAv[i]
		for k = span[1], span[2] do
			table.insert(pts, at(i, k))
			table.insert(nodes, crossName(i, k))
			if k > span[1] and k < span[2] then table.insert(junctions, { i = #pts, half = halfZ(k) }) end
			if d and k < span[2] and d.p.Z > zs[k] and d.p.Z < zs[k + 1] then
				table.insert(pts, d.p)
				table.insert(nodes, d.name)
				table.insert(junctions, { i = #pts, half = d.half })
			end
		end
		local ch = street(WIDE_X[i] == true, { name = "WAv" .. i .. (if cut then (if n == 1 then "N" else "S") else ""), pts = pts, nodes = nodes,
			junctions = junctions })
		local total = zs[span[2]] - zs[span[1]]
		for e, k in span do
			local h = halfZ(k)
			if WIDE_X[i] and (k == 1 or k == #zs) then
				table.insert(junctions, { i = if e == 1 then 1 else #pts, half = h })
			else
				if e == 1 then ch.trim0 = -h else ch.trim1 = -h end
				total += h
			end
		end
		-- (the deck's own length now: its ends' boxes are counted from its start)
		for e, k in span do
			local h = halfZ(k)
			if WIDE_X[i] and (k == 1 or k == #zs) then continue end
			if (i == 1 or i == #xs) and (k == 1 or k == #zs) then
				ch.noPaint = ch.noPaint or {}
				ch.lampGaps = ch.lampGaps or {}
				table.insert(ch.noPaint, if e == 1 then { -1, 2 * h + 1.5 } else { total - 2 * h - 1.5, total + 1 })
				table.insert(ch.lampGaps, if e == 1 then { -1, 2 * h + 16 } else { total - 2 * h - 16, total + 1 })
			else
				table.insert(junctions, { i = if e == 1 then 1 else #pts, half = 2 * h })
			end
		end
		table.insert(W.Chains, ch)
	end
end
-- THE DIAGONAL'S CHAINS [WDiag<avenue><E | W>]: from under avenue i's deck east or west to the street it crosses on the
-- way to the next avenue, where it meets the chain from that avenue end to end (both decks cut square at the node: one
-- deck through the street's crossing). (Before the streets: a node's height in the road data is the first chain's that
-- names it.)
for _, leg in DIAG.legs do
	for i = leg[1], leg[2] - 1 do
		local d
		for _, s in onSt do
			if s.i == i then d = s end
		end
		for _, e in { { i, "E" }, { i + 1, "W" } } do
			local a = onAv[e[1]]
			table.insert(W.Chains, street(true, { name = "WDiag" .. e[1] .. e[2], pts = { a.p, d.p }, nodes = { a.name, d.name },
				lowStart = true, trim0 = a.tuck, junctions = { { i = 1, half = a.box }, { i = 2, half = d.half } } }))
		end
	end
end
-- THE STREETS: one chain per block between two avenues, trimmed at both ends to the avenues' deck edges, a stop line at
-- each; none inside the park. A block the diagonal crosses is two chains, each from under the diagonal's deck (a skew
-- joint's minor road) to its avenue. Such a chain's own first point lies UNDER lower again than lowStart's 0.05: the
-- diagonal's two decks over it are themselves on their way up from under their avenues, and the street's start lies
-- under them for 87 studs, so with 0.05 alone the two tops would be 0.02 apart at the far tip of the overlap; this way
-- they are 0.05 or more apart all along it.
local UNDER = 0.05
for k in zs do
	for i = 1, #xs - 1 do
		if k > PARK.k0 and k < PARK.k1 and i >= PARK.i0 and i < PARK.i1 then continue end
		local name = ("WSt%d_%d"):format(k, i)
		local d = onSt[k]
		if d and d.i == i then
			for _, e in { { "W", i }, { "E", i + 1 } } do
				table.insert(W.Chains, street(WIDE_Z[k] == true, { name = name .. e[1], pts = { d.p - V3(0, UNDER, 0), at(e[2], k) },
					nodes = { d.name, crossName(e[2], k) }, lowStart = true, trim0 = d.tuck, junctions = { { i = 1, half = d.box } }, trim1 = halfX(e[2]),
					stop1 = true }))
			end
		else
			table.insert(W.Chains, street(WIDE_Z[k] == true, { name = name, pts = { at(i, k), at(i + 1, k) }, nodes = { crossName(i, k), crossName(i + 1, k) },
				trim0 = halfX(i), trim1 = halfX(i + 1), stop0 = true, stop1 = true }))
		end
	end
end
-- THE LINKS' CHAINS, as south's: no sidewalk, no stop line at the ring (its deck ends at the ring's: the exit and merge
-- lanes leave and join it `reach` studs before; no lamp along them). A west / east link starts at its edge avenue's deck
-- edge with a stop line; a boulevard's north / south link at its end crossing, whose outer half it covers; another
-- avenue's at that avenue's deck end (the edge street's far side).
local linkSides = { n = {}, s = {}, w = {}, e = {} }
for _, l in LINKS do
	local _, ringName = ringNode(l[2])
	local from = nodeName("MXW_", l[1].X, l[1].Z)
	local name = "WLink" .. string.upper(l.side) .. (if l.side == "n" or l.side == "s" then table.find(xs, l[1].X) else table.find(zs, l[1].Z))
	local ch = with(if l.wide then WIDE else NARROW, { name = name, root = ROOT, lampStep = LAMPS, district = "NeonHarbor", pts = { l[1], l[2] },
		nodes = { from, ringName }, trim1 = HALF })
	if l.side == "w" or l.side == "e" then
		ch.trim0, ch.stop0 = EDGE, true
	elseif l.wide then
		ch.junctions = { { i = 1, half = EDGE } }
	else
		ch.trim0 = EDGE
	end
	ch.lampGaps = { { INSET - (ch.trim0 or 0) - SLIP.reach - 20, INSET + 1 } }
	table.insert(W.Chains, ch)
	table.insert(W.Slips, { node = ringName, street = from, exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
	-- (50_sidewalks.lua) where the grid's outside sidewalk is broken: per side, each link's place along it and its width
	table.insert(linkSides[l.side], { at = if l.side == "n" or l.side == "s" then l[1].X else l[1].Z, width = (if l.wide then WIDE else NARROW).width })
end
-- THE DOCK ROADS' CHAINS: from the ring's deck edge (the lanes leave and join there) east to 60 short of the shore, a
-- dead end (no piers yet). Not in W.Grids: the kit lays them no sidewalk.
for n, z in DOCKS do
	local lo, hi = RING.x1, RING.x1 + 3000
	while hi - lo > 0.01 do
		local mid = (lo + hi) / 2
		if W.sdf(mid, z) <= 0 then lo = mid else hi = mid end
	end
	local x = math.floor(lo - 60)
	local _, ringName = ringNode(P(RING.x1, z))
	local last = nodeName("MXWD_", x, z)
	table.insert(W.Chains, with(NARROW, { name = "WDock" .. n, root = ROOT, lampStep = LAMPS, district = "NeonHarbor", pts = { P(RING.x1, z), P(x, z) },
		nodes = { ringName, last }, trim0 = HALF, lampGaps = { { -1, SLIP.reach + 20 - HALF } } }))
	table.insert(W.Slips, { node = ringName, street = last, exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
end
-- LIGHTS where a boulevard of the grid is involved (avenues 3 and 6, street 6). None on the diagonal's own junctions:
-- RoadNetwork.signalPhase gives two roads one phase when they cross under 45.6 degrees, and the kit's builder
-- (city2/45_signals.lua) stands its poles and signs for a square corner. Their names carry no grid prefix (MXWX_), so the
-- kit leaves them alone until both know a skew junction.
for i in xs do
	for k in zs do
		local inPark = i > PARK.i0 and i < PARK.i1 and k > PARK.k0 and k < PARK.k1
		if not inPark and (WIDE_X[i] or WIDE_Z[k]) then table.insert(W.Signals, crossName(i, k)) end
	end
end
table.sort(W.Signals) -- (south's way: a junction's place in RoadNetwork.Signals sets its lights' offset)

----------------------------------------------------------------------------------------
-- THE BRIDGE'S CHAINS, as south's bridges: the line by g1_network.py's fillet (bends of radius 600, straights cut at
-- most 400 apart, arcs at most 80), its no-traffic end pieces (150 each, gate G1's rule) cut off as chains of their own.
-- The game's highway, raised, piers every 160 standing on the sea floor, lamps on the barriers every 300.
-- PROFILE (south's rule): level with the Westway over its first piece (the deck on the mainland, on the ground), up at
-- 4 % to the top, down at 4 % to y 0 150 before the west land's shore, then level over the docks to the ring; every
-- change of grade eased over 60. The top is 60 over the sea (y 57) where the crossing is long enough to climb to it and
-- come down, else as high as the crossing allows: the two ramps meet (here: the sea is 1,630 wide; they meet at
-- y 43.4, the top after the easing y 42.2); a dip to y 40 at the middle of the crossing is made only where the level
-- top is long enough for the whole of it (850 studs: not here).
-- NODES: one at each end of every easing, the straights split to at most 150.
-- Its first piece carries straight on from the mainland's deck, which ends at that node with an end wall
-- (W.EndWalls: 10_clear.lua takes it out). On the ring it lands by an exit and a merge lane.
----------------------------------------------------------------------------------------
local GRADE, TOP_Y, DIP_Y, EASE, STRAIGHT, CUT = 0.04, 57, 40, 60, 150, 150
-- south's fillet: a polyline through `verts`, each inner corner rounded (radius up to `radius`, at most what 0.45 of the
-- shorter leg allows), straights cut at most maxLine apart, arcs at most maxChord
local function fillet(verts: { Vector3 }, radius: number, maxLine: number, maxChord: number): { Vector3 }
	local out = { verts[1] }
	local function line(b: Vector3)
		local a = out[#out]
		local len = (b - a).Magnitude
		if len < 0.5 then return end
		local n = math.ceil(len / maxLine)
		for k = 1, n do table.insert(out, if k == n then b else a:Lerp(b, k / n)) end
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
-- south's stub: the point `turn` along q becomes its second point (the points before it dropped, and the next one too
-- if it lies within 60 after it)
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
do
	local NAME = "WestwayBridge"
	local BRIDGE = { kind = "highway", width = 2 * HALF, lanes = 6, speed = 95, root = ROOT, raised = true, piers = true, pierStep = 160, seaPiers = true,
		deckLamps = true, lampStep = 300 }
	local line = reversed(stub(reversed(stub(fillet(BRIDGE_VERTS, 600, 400, 80), CUT)), CUT))
	local S = { 0 }
	for i = 2, #line do S[i] = S[i - 1] + (line[i] - line[i - 1]).Magnitude end
	local total = S[#line]
	local sMain = crossing(line, S, function(p: Vector3): boolean return mainD(p.X, p.Z) <= 0 end)
	local sWest = crossing(line, S, function(p: Vector3): boolean return W.sdf(p.X, p.Z) <= 0 end)
	assert(sMain > CUT, "the bridge's first piece is not all on the mainland")
	local up = CUT
	local down1 = sWest - 150
	assert(down1 - up >= 2 * EASE, NAME .. ": no room to climb at all")
	local topY = math.min(TOP_Y, GRADE * (down1 - up) / 2)
	local top = up + topY / GRADE
	local down0 = down1 - topY / GRADE
	local half = (TOP_Y - DIP_Y) / GRADE
	local list = { { 0, 0 }, { up, 0 }, { top, topY } }
	if down0 - top >= 2 * half then
		local mid = math.max(top + half, math.min((sMain + sWest) / 2, down0 - half))
		for _, k in { { mid - half, topY }, { mid, DIP_Y }, { mid + half, topY } } do table.insert(list, k) end
	end
	for _, k in { { down0, topY }, { down1, 0 }, { total, 0 } } do table.insert(list, k) end
	local knots = {}
	for _, k in list do
		if #knots == 0 or k[1] > knots[#knots][1] + 1e-6 then table.insert(knots, k) end
	end
	W.Profiles = { [NAME] = knots } -- (the report, and whoever checks a profile: the bridge's knots { studs along it, y })
	local eases = {}
	for j = 2, #knots - 1 do
		table.insert(eases, knots[j][1] - EASE / 2)
		table.insert(eases, knots[j][1] + EASE / 2)
	end
	table.sort(eases)
	local pts, names, split = { line[1] }, { BRIDGE_FROM }, {}
	local bed = { line[1] } -- (its nodes on the mainland, to the first one past its shore)
	local function add(s: number, p: Vector3)
		table.insert(pts, V3(p.X, profileAt(knots, s), p.Z))
		table.insert(names, ("MXWB_%03d"):format(#pts)) -- (three digits, as the third layout's long bridge had)
		if s < sMain + STRAIGHT then table.insert(bed, pts[#pts]) end
	end
	for i = 2, #line do
		local cuts = { S[i - 1] }
		for _, e in eases do
			if e > S[i - 1] + 1 and e < S[i] - 1 then table.insert(cuts, e) end
		end
		table.insert(cuts, S[i])
		for j = 2, #cuts do
			local n = math.max(1, math.ceil((cuts[j] - cuts[j - 1]) / STRAIGHT - 1e-9))
			for m = 1, n - 1 do
				local s = cuts[j - 1] + (cuts[j] - cuts[j - 1]) * m / n
				add(s, pointAt(line, S, s))
			end
			add(cuts[j], if j == #cuts then line[i] else pointAt(line, S, cuts[j]))
		end
		if i == 2 then split[1] = #pts elseif i == #line - 1 then split[2] = #pts end
	end
	-- (the layout's own check: the deck never steeper than GRADE)
	for i = 2, #pts do
		local run = (P(pts[i].X, pts[i].Z) - P(pts[i - 1].X, pts[i - 1].Z)).Magnitude
		assert(math.abs(pts[i].Y - pts[i - 1].Y) <= GRADE * run + 0.001, NAME .. ": steeper than its grade at " .. names[i])
	end
	local _, landing = ringNode(line[#line])
	names[#names] = landing
	local function piece(name: string, i0: number, i1: number, extra: any)
		local ch = with(BRIDGE, extra)
		ch.name, ch.pts, ch.nodes = name, table.move(pts, i0, i1, 1, {}), table.move(names, i0, i1, 1, {})
		table.insert(W.Chains, ch)
	end
	-- the first piece lies on the mainland, level with the Westway: a ground-level deck from that node at full width
	-- (the road layer caps the terrain under it), lamps beside it, no piers
	piece(NAME .. "Stub0", 1, split[1], { traffic = false, raised = false, piers = false, deckLamps = false })
	piece(NAME .. "Stub1", split[2], #pts, { traffic = false, trim1 = HALF })
	table.insert(W.Slips, { node = landing, road = NAME .. "Stub1", exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
	-- (density: the share of the old Coast highway's AI traffic a trunk carries: the mainland's HW's)
	piece(NAME, split[1], split[2], { density = 0.35 })
	-- (10_clear.lua) the one bed on today's land: the bridge from the Westway's end to the mainland's shore (per bed the
	-- tallest terrain and thing over its deck's line: the mainland's ground there); and the Westway's end wall, which goes
	W.Beds = { { name = NAME, pts = bed, half = HALF } }
	W.TallestInBeds = true
	W.EndWalls = { { "Roads", "MXMain", "WestwayStub1" } }
end

----------------------------------------------------------------------------------------
-- CONTRACT Z1 (2026-11-22, contracts/Z_city_structure.md): NEON HARBOR'S STRUCTURE, ADDED to the city that stands and
-- never changing it: every chain above keeps its nodes, names, points and options, and the slip rows, the junctions
-- with lights and the grid's data stay as they are (tools/z1_check.py, section A, proves it on this file's offline dump
-- against the copy in pre/Z1/layouts/west.lua; tools/z1_network.luau on the RoadNetwork both make). What is added
-- (reports/Z1.md; the plan: reports/Z1_plan.png):
--   THE HARBOR LINE, an elevated road on a deck along the city's east side, the docks' side (71_structure_NH.lua stands
--     its bents): it leaves the ring road's east side by an exit and a merge lane across the ring from dock road 1,
--     climbs at 9 % into the east band, crosses OVER the three east links (the bridge's boulevard among them: a stacked
--     crossing where the Westway lands) 24 studs clear, comes down at 9 % and joins the ring again by an exit and a merge
--     lane across the ring from dock road 3;
--   THE COMMONS: a circus in the park's middle (the clock tower in it); the boulevard (street 6) runs on through the
--     park into it from both sides, and Broadway's two cut ends (the diagonal stops at the park) run into it as curving
--     park drives;
--   THE VILLAGE: two crescents bowing into the west band between avenue 1's T's, two short streets ending in a court;
--     the north and the south band one court each from avenue 4's ends, and one from avenue 7's south end;
--   THE DOCKS: dock roads 1 and 3 run on over the water as finger piers ending in a court (the lighthouse in pier 1's);
--     between dock roads 2 and 3 the wharf (a paving, 71_structure_NH.lua);
--   LANES through three long blocks along Broadway's slope; and the places (buildings, landmarks, pavings, props) that
--     71_structure_NH.lua builds from Z1.lots, pavings, landmarks, props (THE PLACES, below).
-- How each new chain is made:
--   * it lies in Map.Roads.MXWestZ (root MXWestZ: ONE 40_roads.lua run lays them all, mode "apply" with the chain
--     argument "MXWestZ"; its undo is that folder alone), carries no AI traffic (traffic = false) and no sidewalk width
--     (PEDS stays off); its node names start MXWZ_ (45_signals' stop signs at its own junctions: 71_structure_NH.lua);
--   * it meets a standing chain only at a node that chain already has, and never as the straight partner of a standing
--     approach (RoadNetwork.approachControl: the controls AI traffic obeys stay as they are), unless the junction has
--     lights (tools/z1_network.luau checks every node on the real RoadNetwork, before and after);
--   * where it leaves such a node at an angle, or leaves its own circus, it starts UNDER the decks there (lowStart: 0.05
--     lower; trim0 = tuck: the farthest its square end still lies wholly under them, less 1; its junction box until it is
--     wholly clear of them, its stop line 2.5 further), as the diagonal's joints do; where it meets a road square it
--     simply ends at that deck's edge (trim), as the grid's streets do;
--   * it meets the ring road only by an exit and a merge lane (W.Slips); the ring's barrier is opened for it by
--     71_structure_NH.lua "clear" (cut out of the standing barrier, the pieces kept for its "undo"), as 40_roads.lua
--     opened it for the links; the Harbor Line crosses roads only over them (Z1.overpasses: the check at the end).
----------------------------------------------------------------------------------------
do
	local ZROOT = "MXWestZ"
	local Z = { root = ZROOT, prefix = "MXWZ_", chains = {}, joints = {}, mouths = {}, slips = {}, bents = {}, overpasses = {}, walks = {},
		names = {}, spots = {}, courts = {}, crescents = {}, piers = {}, lanes = {} }
	W.Z1 = Z
	local STANDING = #W.Chains -- (every chain up to this one stands: none of them is touched below)
	Z.standing = STANDING
	-- LAMPS: none on the new streets west of the east band (lampStep beyond any chain's length): the place as it stands
	-- (the main place downloaded 2026-11-22 21:02Z, tools/z1_place_dump.py) already has 175 .. 190 lights within 1,024 of
	-- the city's west-central blocks (x -14,300 .. -13,700, z -2,500 .. -1,900), over the contract's 165, and those
	-- circles reach the park and the west band; the Harbor Line and the piers (the east: 105 .. 150) have them
	local DARK = 1e6
	local ZST = { kind = "road", width = 36, lanes = 2, speed = 45, root = ZROOT, traffic = false, lampStep = DARK }
	local ZCOURT = { kind = "road", width = 30, lanes = 2, speed = 35, root = ZROOT, traffic = false, lampStep = DARK }
	local ZLANE = { kind = "road", width = 24, lanes = 2, speed = 30, root = ZROOT, traffic = false, lampStep = DARK }
	local ZBLVD = { kind = "road", width = 52, lanes = 4, speed = 55, root = ZROOT, traffic = false, lampStep = DARK }
	local function zadd(ch: any): any
		table.insert(W.Chains, ch)
		table.insert(Z.chains, ch.name)
		return ch
	end
	local function flatV(v: Vector3): Vector3
		return V3(v.X, 0, v.Z)
	end
	-- right of travel (40_roads' section `r`)
	local function right(d: Vector3): Vector3
		return V3(-d.Z, 0, d.X)
	end
	-- A CHAIN'S DECK as 40_roads.lua lays it (lib's L.sections: the trims first, every joint mitred): the trimmed points
	-- with their deck tops (lowStart 0.05 lower at the first), the sections, and per segment the deck's four corners, flat
	local function deckOf(ch: any): ({ Vector3 }, { any }, { { Vector3 } })
		local pts = {}
		for i, p in ch.pts do
			pts[i] = V3(p.X, p.Y + W.TOP - (if ch.lowStart and i == 1 then 0.05 else 0), p.Z)
		end
		local n = #pts
		if ch.trim0 then pts[1] += (pts[2] - pts[1]).Unit * ch.trim0 end
		if ch.trim1 then pts[n] += (pts[n - 1] - pts[n]).Unit * ch.trim1 end
		local function sec(prev: Vector3?, p: Vector3, nxt: Vector3?): any
			local tin = if prev then flatV(p - prev).Unit else nil
			local tout = if nxt then flatV(nxt - p).Unit else nil
			local t = (if tin and tout then tin + tout else (tin or tout)) :: Vector3
			if t.Magnitude < 1e-4 then t = (tout or tin) :: Vector3 end
			t = t.Unit
			local r = right(t)
			local m = if tin and tout then 1 / math.max(0.5, r:Dot(right(tin :: Vector3))) else 1
			return { c = flatV(p), r = r, m = m, t = t, y = p.Y }
		end
		local secs = {}
		for i = 1, n do secs[i] = sec(pts[i - 1], pts[i], pts[i + 1]) end
		if ch.closed then
			local j = sec(pts[n - 1], pts[1], pts[2])
			secs[1], secs[n] = j, j
		end
		local hw, quads = ch.width / 2, {}
		for i = 1, n - 1 do
			local a, b = secs[i], secs[i + 1]
			quads[i] = { a.c - a.r * (hw * a.m), a.c + a.r * (hw * a.m), b.c + b.r * (hw * b.m), b.c - b.r * (hw * b.m) }
		end
		return pts, secs, quads
	end
	Z.deckOf = deckOf
	-- a point inside a convex quad by `margin` or more
	local function inQuad(q: { Vector3 }, p: Vector3, margin: number): boolean
		local area = 0
		for k = 1, 4 do
			local a, b = q[k], q[k % 4 + 1]
			area += a.X * b.Z - b.X * a.Z
		end
		local o = if area >= 0 then 1 else -1
		for k = 1, 4 do
			local a, b = q[k], q[k % 4 + 1]
			local e = b - a
			local len = e.Magnitude
			if len > 1e-6 and o * (e.X * (p.Z - a.Z) - e.Z * (p.X - a.X)) / len < margin then return false end
		end
		return true
	end
	Z.inQuad = inQuad
	-- the standing decks' quads
	local standingQuads = {}
	for c = 1, STANDING do
		local _, _, quads = deckOf(W.Chains[c])
		for _, q in quads do table.insert(standingQuads, q) end
	end
	local function nearQuads(list: { { Vector3 } }, p: Vector3, reach: number): { { Vector3 } }
		local out = {}
		for _, q in list do
			for _, c in q do
				if (c - flatV(p)).Magnitude < reach then
					table.insert(out, q)
					break
				end
			end
		end
		return out
	end
	-- A JOINT: a new chain of half width h leaving `node` along `dir` (flat unit) from under `quads`: its trim0 (tuck: the
	-- farthest its square end lies wholly under them by 0.25, less 1) and its junction box (from the deck's start to 1.5
	-- short of where it is wholly clear of them: 40_roads paints and lamps from there on, its stop line 2.5 further)
	-- (a point 0.25 or more inside the quads' union: it and the four points 0.25 from it each in one of them; a point on the
	-- joint line between two quads of one deck counts)
	local NUDGE = { V3(0, 0, 0), V3(0.25, 0, 0), V3(-0.25, 0, 0), V3(0, 0, 0.25), V3(0, 0, -0.25) }
	local function underAll(quads: { { Vector3 } }, p: Vector3): boolean
		for _, n in NUDGE do
			local found = false
			for _, q in quads do
				if inQuad(q, p + n, -0.001) then
					found = true
					break
				end
			end
			if not found then return false end
		end
		return true
	end
	Z.underAll = underAll
	local function joint(node: Vector3, dir: Vector3, h: number, quads: { { Vector3 } }): (number, number)
		local perp = right(dir)
		local function count(t: number): number
			local c = flatV(node) + dir * t
			local k = 0
			for j = -4, 4 do
				if underAll(quads, c + perp * (h * j / 4)) then k += 1 end
			end
			return k
		end
		assert(count(0) == 9, "Z1: a joint whose node is not wholly under the decks there: " .. tostring(node))
		local t = 0
		while count(t + 0.25) == 9 do
			t += 0.25
			assert(t < 200, "Z1: a joint with no end")
		end
		local tuck = math.max(0, t - 1)
		local clear = t
		while count(clear) > 0 do
			clear += 0.25
			assert(clear < 300, "Z1: a joint never clear of the decks")
		end
		return tuck, clear - tuck - 1.5
	end
	-- a new chain that STARTS tucked at `node` (a standing node or one of the circus's): its first point there, the joint
	-- measured along its first leg under `quads`; names: the node's, then prefix_01 .. (the last given)
	local function tucked(base: any, name: string, pts: { Vector3 }, first: string, lastName: string?, prefix: string, quads: { { Vector3 } }, extra: any?): any
		local dir = flatV(pts[2] - pts[1]).Unit
		local tuck, box = joint(pts[1], dir, base.width / 2, quads)
		local nodes = { first }
		for i = 2, #pts do nodes[i] = ("%s_%02d"):format(prefix, i - 1) end
		if lastName then nodes[#pts] = lastName end
		local ch = with(base, { name = name, pts = pts, nodes = nodes, lowStart = true, trim0 = tuck, junctions = { { i = 1, half = box } } })
		for k, v in extra or {} do ch[k] = v end
		table.insert(Z.joints, { chain = name, node = first, tuck = tuck, box = box })
		return zadd(ch)
	end
	local function chainNamed(name: string): any
		for _, ch in W.Chains do
			if ch.name == name then return ch end
		end
		error("Z1: no chain " .. name)
	end
	-- the ring road's node at a place (asserted within 2 studs)
	local function ringAt(x: number, z: number): (number, string, Vector3)
		for i, q in ringPts do
			if math.abs(q.X - x) < 2 and math.abs(q.Z - z) < 2 then return i, ringNames[i], q end
		end
		error(("Z1: no ring node near (%.0f, %.0f)"):format(x, z))
	end

	----------------------------------------------------------------------------------------
	-- THE HARBOR LINE (ZHarborLine): 52 wide, four lanes, barriers both sides with lamps on them (none in its first and
	-- last 160, where the exit and merge lanes cross), on its own bents (no 40_roads piers: a pier ray would find the
	-- links' decks under it). It leaves the ring's east side on the inside at MXWR_21 (dock road 1's node: its outer side
	-- holds dock 1's lanes, its inner side was free: 110 of exit lane from the corner's end, 30 to spare, and its merge
	-- lane ends 148 before link E4's exit begins), runs west 210, turns south (radius 94) into the east band and runs
	-- down it along x -11110 (54 off avenue 8's sidewalk, 151 off the ring: the inner exit and merge lanes of the three
	-- links stay east of it), turns east at z -840 and joins the ring at MXWR_29 (dock road 3's node, the same way: 110 of
	-- exit lane to the north, 110 of merge lane to the corner's start). (The north-east corner between the grid and the
	-- ring is 87 wide: no room for a deck 52 wide round it.) Straights cut every 40 (the profile's points), bends' chords
	-- at most 20.
	-- PROFILE (the bridge's easing: each change of grade a parabola EASE long): at grade for its first 110 (the exit and
	-- merge lanes meet it 80 along), up at 9 % through the bend to y 26, level over E4 (z -2392) and E6 (-1800), down at
	-- 9 % from z -1262 (y 19.5 over E8's south edge at -1190: 17.5 clear) to grade by z -973 (the easing done by -943),
	-- before the bend to the ring (from z -934).
	----------------------------------------------------------------------------------------
	do
		local HL = { kind = "road", width = 52, lanes = 4, speed = 70, root = ZROOT, traffic = false, barriers = true, deckLamps = true, lampStep = 420 }
		local iN, nameN, JN = ringAt(-10900, -2760)
		local iS, nameS, JS = ringAt(-10900, -840)
		local X_EAST = -11110
		local line = fillet({ JN, P(X_EAST, JN.Z), P(X_EAST, JS.Z), JS }, 250, 100000, 20)
		local S = { 0 }
		for i = 2, #line do S[i] = S[i - 1] + (line[i] - line[i - 1]).Magnitude end
		-- s where the down-the-east-band straight (x = X_EAST, heading +z) reaches z
		local function sOfZ(z: number): number
			for i = 2, #line do
				local a, b = line[i - 1], line[i]
				if math.abs(a.X - X_EAST) < 0.01 and math.abs(b.X - X_EAST) < 0.01 and a.Z <= z and b.Z >= z then
					return S[i - 1] + (z - a.Z)
				end
			end
			error("Z1: the Harbor Line's east straight does not reach z " .. z)
		end
		local TOP_HL, GR = 26, 0.09
		-- (the climb's easing starts 105 along: its first node there, so the edge the exit and merge lanes meet is 102.5+
		-- long and they reach their full 80 along it, RoadNetwork.slipSides' cap)
		local s1, s3 = 135, sOfZ(-1262)
		assert(s1 + TOP_HL / GR + EASE / 2 < sOfZ(zs[4] - halfZ(4) - 30), "Z1: the Harbor Line is not up before link E4")
		local knots = { { 0, 0 }, { s1, 0 }, { s1 + TOP_HL / GR, TOP_HL }, { s3, TOP_HL }, { s3 + TOP_HL / GR, 0 }, { S[#line], 0 } }
		assert(s3 + TOP_HL / GR + EASE / 2 < sOfZ(JS.Z - 96), "Z1: the Harbor Line is not down before its bend to the ring")
		Z.harborKnots = knots
		-- points: the line's, plus one at each end of every easing, every straight cut to 40 at most (as the bridge's) but
		-- the first and the last, where the exit and merge lanes meet it (one edge each, 102.5+ long: their full reach)
		local eases = {}
		for j = 2, #knots - 1 do
			table.insert(eases, knots[j][1] - EASE / 2)
			table.insert(eases, knots[j][1] + EASE / 2)
		end
		local pts, ss = {}, {}
		local function addP(s: number, p: Vector3)
			table.insert(pts, V3(p.X, profileAt(knots, s), p.Z))
			table.insert(ss, s)
		end
		addP(0, line[1])
		for i = 2, #line do
			local cuts = { S[i - 1] }
			for _, e in eases do
				if e > S[i - 1] + 1 and e < S[i] - 1 then table.insert(cuts, e) end
			end
			table.sort(cuts)
			table.insert(cuts, S[i])
			local step = if i == 2 or i == #line then math.huge else 40
			for j = 2, #cuts do
				local n = math.max(1, math.ceil((cuts[j] - cuts[j - 1]) / step - 1e-9))
				for m = 1, n - 1 do
					local s = cuts[j - 1] + (cuts[j] - cuts[j - 1]) * m / n
					addP(s, pointAt(line, S, s))
				end
				addP(cuts[j], if j == #cuts then line[i] else pointAt(line, S, cuts[j]))
			end
		end
		pts[1], pts[#pts] = V3(JN.X, 0, JN.Z), V3(JS.X, 0, JS.Z)
		for i = 2, #pts do
			local run = (flatV(pts[i]) - flatV(pts[i - 1])).Magnitude
			assert(math.abs(pts[i].Y - pts[i - 1].Y) <= GR * run + 0.001, "Z1: the Harbor Line steeper than 9 % near point " .. i)
		end
		local names = { nameN }
		for i = 2, #pts - 1 do names[i] = ("MXWZ_HL_%03d"):format(i - 1) end
		names[#pts] = nameS
		local ch = zadd(with(HL, { name = "ZHarborLine", pts = pts, nodes = names, trim0 = HALF, trim1 = HALF,
			gapStart = { side = 1, len = 160 }, gapStart2 = { side = -1, len = 160 }, gapEnd = { side = 1, len = 160 }, gapEnd2 = { side = -1, len = 160 } }))
		Z.harbor = { name = ch.name, s = ss, top = TOP_HL, grade = GR }
		-- its two junctions with the ring: an exit and a merge lane each (the slip-road path), the barrier opened inside
		for _, j in { { nameN, iN, names[2] }, { nameS, iS, names[#names - 1] } } do
			local row = { node = j[1], street = j[3], exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach }
			table.insert(W.Slips, row)
			table.insert(Z.slips, row)
			table.insert(Z.mouths, { node = j[1], i = j[2], side = 1, half = HL.width / 2 + NOSE, ring = "WRing" })
		end
		-- the roads it crosses over, and its bents: one every 80 along it where its deck's underside is 4+ over the ground,
		-- none within a link's deck + 10 (a hammerhead: one column on its middle line, a cap across under the deck)
		for _, k in { 4, 6, 8 } do table.insert(Z.overpasses, { over = ch.name, under = "WLinkE" .. k, z = zs[k], half = halfZ(k) }) end
		local D = 0
		for i = 2, #pts do D += (flatV(pts[i]) - flatV(pts[i - 1])).Magnitude end
		local along, i = 80, 2
		local walked = 0
		while along < D - 40 do
			while i < #pts and walked + (flatV(pts[i]) - flatV(pts[i - 1])).Magnitude < along do
				walked += (flatV(pts[i]) - flatV(pts[i - 1])).Magnitude
				i += 1
			end
			local a, b = pts[i - 1], pts[i]
			local seg = (flatV(b) - flatV(a)).Magnitude
			local u = math.clamp((along - walked) / seg, 0, 1)
			local p = a:Lerp(b, u)
			local bottom = p.Y + W.TOP - 2
			local free = bottom - W.SURF >= 4
			for _, o in Z.overpasses do
				if math.abs(p.Z - o.z) < o.half + 10 then free = false end
			end
			if free then
				local d = flatV(b - a).Unit
				table.insert(Z.bents, { x = p.X, z = p.Z, dx = d.X, dz = d.Z, bottom = bottom, width = HL.width })
			end
			along += 80
		end
		table.insert(Z.names, { ch.name, "Harbor Line" })
		table.insert(Z.spots, { "the Harbor Line's middle (Z1)", P(X_EAST, zs[6]) })
	end

	----------------------------------------------------------------------------------------
	-- THE COMMONS: the CIRCUS (ZCircus) round the park's middle, where avenue 5's line crosses street 6's (-12831, -1800):
	-- a closed ring 40 wide on a centre line of radius 70 (24 points: each turn 15 degrees, so its own approaches run
	-- straight on through its nodes and only the spokes stop), the island inside 50 across its kerb (71_structure_NH.lua:
	-- the clock tower). No stop line on the ring; no paint across a spoke's mouth. Its four spokes each start under it:
	--   ZParkW / ZParkE: street 6 carried on through the park, 52 wide, from the circus west / east square to avenues 4 / 6
	--     (both junctions have lights: the boulevard's approach is the lights', whatever joins it);
	--   ZParkSW / ZParkNE: Broadway's park drives, 36 wide: from the circus out along its radius, then a bend onto a line
	--     square to avenue 4 / 6, ending at the diagonal's own nodes there (MXWX_A4, MXWX_A6) from due east / west, 28.9
	--     degrees off the diagonal's line, so the diagonal's approach keeps its stop.
	----------------------------------------------------------------------------------------
	do
		local C0 = P(xs[5], zs[6])
		local RC, CW, NPT = 70, 40, 24
		local cpts, cnames = {}, {}
		for k = 1, NPT do
			local a = (k - 1) * 2 * math.pi / NPT
			cpts[k] = C0 + V3(math.cos(a), 0, math.sin(a)) * RC
			cnames[k] = ("MXWZ_CC_%02d"):format(k)
		end
		table.insert(cpts, cpts[1])
		table.insert(cnames, cnames[1])
		local chord = (cpts[2] - cpts[1]).Magnitude
		local total = chord * NPT
		local entries = { { k = 1, half = 26 }, { k = 13, half = 26 }, { k = 22, half = 18 }, { k = 10, half = 18 } }
		local noPaint, lampGaps = {}, {}
		for _, e in entries do
			local at0 = (e.k - 1) * chord
			for _, base in { at0, at0 + total, at0 - total } do
				table.insert(noPaint, { base - e.half - 3, base + e.half + 3 })
				table.insert(lampGaps, { base - e.half - 16, base + e.half + 16 })
			end
		end
		local circus = zadd(with(ZST, { name = "ZCircus", width = CW, lanes = 2, speed = 35, pts = cpts, nodes = cnames, closed = true,
			noPaint = noPaint, lampGaps = lampGaps }))
		local _, _, cquads = deckOf(circus)
		Z.circus = { name = circus.name, x = C0.X, z = C0.Z, r = RC, width = CW, island = RC - CW / 2 }
		table.insert(Z.names, { circus.name, "Commons Circus" })
		table.insert(Z.spots, { "the Commons Circus (Z1)", C0 })
		-- the boulevard's two halves
		tucked(ZBLVD, "ZParkW", { cpts[13], at(4, 6) }, cnames[13], crossName(4, 6), "MXWZ_PW", cquads, { trim1 = halfX(4), stop1 = true })
		tucked(ZBLVD, "ZParkE", { cpts[1], at(6, 6) }, cnames[1], crossName(6, 6), "MXWZ_PE", cquads, { trim1 = halfX(6), stop1 = true })
		table.insert(Z.names, { "ZParkW", "Commons Way" })
		table.insert(Z.names, { "ZParkE", "Commons Way" })
		-- Broadway's park drives: out along the circus's radius to the diagonal node's line, then square to the avenue. Each
		-- leg one segment (straights never cut: a start under the circus needs its first segment 100+ long, so the deck
		-- climbs out from 0.05 under the circus's top slowly enough to stay 0.04 under it wherever the two overlap)
		local function drive(name: string, k: number, av: number, r: number)
			local out = (cpts[k] - C0).Unit
			local d = onAv[av]
			local t = (d.p.Z - cpts[k].Z) / out.Z
			local bend = cpts[k] + out * t
			local line = fillet({ cpts[k], bend, d.p }, r, 2000, 20)
			tucked(ZST, name, line, cnames[k], d.name, "MXWZ_" .. string.upper(string.sub(name, 6)), cquads, { trim1 = halfX(av), stop1 = true })
			table.insert(Z.names, { name, "Broadway" })
		end
		drive("ZParkNE", 22, PARK.i1, 80)
		drive("ZParkSW", 10, PARK.i0, 100)
	end

	----------------------------------------------------------------------------------------
	-- THE BANDS: crescents and courts in the land between the grid and the ring road, each leaving a T of the grid's edge
	-- where its standing approaches are a through road and a stem that stops: never along the stem's line (35 or 30
	-- degrees off it), so the stem keeps its stop and nothing standing changes.
	--   CRESCENTS (ZCrescentNW, ZCrescentSW), 36 wide: from two T's of avenue 1 296 apart out 30 degrees off the stem's
	--     line into the west band, round two bends of radius 50 onto a short straight along x -15150 (99 off the ring)
	--     whose middle is where the two halves meet end to end on one line (each half starts under avenue 1's deck); its
	--     outer side holds a crescent of buildings, its inner side a garden (71_structure_NH.lua).
	--   COURTS (ZCourt*), 30 wide, 170 long in one segment, ending in a round court 64 across (40_roads' endPad).
	-- (Straights are never cut: a start under a standing deck needs its first segment long, see the drives above.)
	----------------------------------------------------------------------------------------
	do
		local function crescent(name: string, k0: number, k1: number, label: string)
			local a, b = at(1, k0), at(1, k1)
			local mid = (zs[k0] + zs[k1]) / 2
			local XW = -15150
			-- (bends of radius 50: the first leg 167 long, so the start under avenue 1 climbs out slowly enough to stay 0.04
			-- under its deck to the end of the overlap, 31.5 along)
			local line = fillet({ a, P(XW, mid - 50), P(XW, mid + 50), b }, 50, 2000, 15)
			-- the middle of the straight along x XW: a point of its own, where the halves meet
			local m
			for i = 2, #line do
				local p, q = line[i - 1], line[i]
				if math.abs(p.X - XW) < 0.01 and math.abs(q.X - XW) < 0.01 and p.Z < mid and q.Z > mid then
					table.insert(line, i, P(XW, mid))
					m = i
					break
				end
			end
			assert(m, "Z1: the crescent " .. name .. " has no straight at its apex")
			local half1 = table.move(line, 1, m, 1, {})
			local half2 = reversed(table.move(line, m, #line, 1, {}))
			local apex = ("MXWZ_%s_APEX"):format(string.upper(string.sub(name, 10)))
			local quads = nearQuads(standingQuads, a, 120)
			tucked(ZST, name .. "N", half1, crossName(1, k0), apex, "MXWZ_" .. string.upper(string.sub(name, 10)) .. "N", quads)
			quads = nearQuads(standingQuads, b, 120)
			tucked(ZST, name .. "S", half2, crossName(1, k1), apex, "MXWZ_" .. string.upper(string.sub(name, 10)) .. "S", quads)
			table.insert(Z.crescents, { name = name, north = name .. "N", south = name .. "S", apex = line[m], ends = { a, b } })
			table.insert(Z.names, { name .. "N", label })
			table.insert(Z.names, { name .. "S", label })
			-- (71_structure_NH.lua) its sidewalk on the outer (west) side, the crescent row's
			table.insert(Z.walks, { chain = name .. "N", side = "west", w = 12 })
			table.insert(Z.walks, { chain = name .. "S", side = "west", w = 12 })
		end
		crescent("ZCrescentNW", 2, 3, "Linden Crescent")
		crescent("ZCrescentSW", 9, 10, "Ash Crescent")
		local function court(name: string, i: number, k: number, deg: number, label: string)
			local node = at(i, k)
			local d = V3(math.cos(math.rad(deg)), 0, math.sin(math.rad(deg)))
			local e = node + d * 170
			local R = 32
			tucked(ZCOURT, name, { node, e }, crossName(i, k), nil, "MXWZ_" .. string.upper(string.sub(name, 2)), nearQuads(standingQuads, node, 120),
				{ endPad = R, lampGaps = { { 170 - R - 20, 400 } } })
			table.insert(Z.courts, { name = name, x = e.X, z = e.Z, r = R, dx = d.X, dz = d.Z, from = crossName(i, k) })
			table.insert(Z.names, { name, label })
			table.insert(Z.walks, { chain = name, side = "both", w = 10, court = R })
		end
		court("ZCourtW5", 1, 5, 145, "Mercer Court")
		court("ZCourtW7", 1, 7, 215, "Bleeker Court")
		court("ZCourtN4", 4, 1, 240, "Tower Court")
		court("ZCourtN7", 7, 1, 300, "Pine Court")
		court("ZCourtS4", 4, 11, 120, "Garden Court")
		court("ZCourtS7", 7, 11, 60, "Anchor Court")
	end

	----------------------------------------------------------------------------------------
	-- LANES THROUGH THE BLOCKS (ZLane*), 24 wide, unlit: three blocks cut corner to corner along Broadway's own slope, a
	-- second street direction that leaves each block as two wedges. A lane joins a standing crossing of two plain streets
	-- (no lights) as its fifth leg, or a T of the grid's edge as its fourth / fifth, never along a standing approach's
	-- line; it is two chains, each starting under the decks of its crossing, meeting end to end in the block's middle (one
	-- line). The corners it crosses lose a piece of sidewalk to it (71_structure_NH.lua "clear", as a driveway is cut).
	--   ZLaneV (the Village) from (1,8) to (2,7); ZLaneU (Uptown) from (4,2) to (5,1); ZLaneE (the docks' side) from (7,9)
	--   to (8,10), the other diagonal. (Not from (1,5): Mercer Court leaves that T 6 degrees off the lane's line, so the two
	--   would be each other's straight partners and neither would get a stop; not into (8,9) from the south-west: street
	--   9's stop sign stands in that corner. A T's stem keeps its sign on its own right, the corner a lane never uses.)
	----------------------------------------------------------------------------------------
	do
		local function lane(name: string, i0: number, k0: number, i1: number, k1: number, label: string)
			local a, b = at(i0, k0), at(i1, k1)
			local m = (a + b) / 2
			local tag = string.upper(string.sub(name, 6))
			local mid = ("MXWZ_%s_MID"):format(tag)
			tucked(ZLANE, name .. "A", { a, m }, crossName(i0, k0), mid, "MXWZ_" .. tag .. "A", nearQuads(standingQuads, a, 120))
			tucked(ZLANE, name .. "B", { b, m }, crossName(i1, k1), mid, "MXWZ_" .. tag .. "B", nearQuads(standingQuads, b, 120))
			table.insert(Z.lanes, { name = name, a = a, b = b, from = crossName(i0, k0), to = crossName(i1, k1), width = ZLANE.width })
			table.insert(Z.names, { name .. "A", label })
			table.insert(Z.names, { name .. "B", label })
		end
		lane("ZLaneV", 1, 8, 2, 7, "Grove Lane")
		lane("ZLaneU", 4, 2, 5, 1, "Hudson Lane")
		lane("ZLaneE", 7, 9, 8, 10, "Water Lane")
	end

	----------------------------------------------------------------------------------------
	-- THE DOCKS: two finger piers. A pier runs straight on from its dock road's dead end (one line: its deck starts where
	-- the dock road's ends) over the shore and out over the water on 40_roads' sea piers every 90, barriers both sides with
	-- lamps on them, ending in a round court (endPad 40 / 34) the barriers stop short of. Pier 1 holds the lighthouse in
	-- its court's middle (71_structure_NH.lua), on dock road 1's line. Dock road 2's line is out of reach (the Westway
	-- bridge crosses it 215 off its end, 15 up): THE WHARF instead (71_structure_NH.lua, a paving flush with the roads),
	-- the whole stretch between dock roads 2 and 3 along the shore. (A quay as a road between the two dead ends was tried
	-- and dropped: a street leaving a dead end's side starts under that deck with a step of 0.055 at its end face.)
	----------------------------------------------------------------------------------------
	do
		local PIER = with(ZST, { lanes = 2, speed = 40, raised = true, piers = true, seaPiers = true, pierStep = 90, barriers = true, deckLamps = true,
			lampStep = 180 })
		local function pier(name: string, dock: string, toX: number, R: number, label: string)
			local d = chainNamed(dock)
			local p0 = d.pts[#d.pts]
			local pts, names = { p0 }, { d.nodes[#d.nodes] }
			local n = math.ceil((toX - p0.X) / 90)
			for m = 1, n do
				table.insert(pts, P(p0.X + (toX - p0.X) * m / n, p0.Z))
				table.insert(names, ("MXWZ_%s_%02d"):format(string.upper(string.sub(name, 2)), m))
			end
			zadd(with(PIER, { name = name, pts = pts, nodes = names, endPad = R, gapEnd = { side = 1, len = R }, gapEnd2 = { side = -1, len = R } }))
			table.insert(Z.piers, { name = name, dock = dock, x = toX, z = p0.Z, r = R })
			table.insert(Z.names, { name, label })
		end
		pier("ZPier1", "WDock1", -9640, 40, "Pier 1")
		pier("ZPier3", "WDock3", -9560, 34, "Pier 3")
		table.insert(Z.spots, { "the docks (Z1)", P(-10300, -1500) })
	end

	----------------------------------------------------------------------------------------
	-- THE PLACES (71_structure_NH.lua builds them; tools/z1_check.py checks every one against the roads, the sidewalks,
	-- the quest spots, the lots kept for the banks and stores and what stands): FOUR DISTRICTS, each its own mix of block
	-- recipes, heights and dressing, and one landmark seen down a street.
	--   MIDTOWN (the park and the boulevards round it; tall, the harbour's dark glass and cold neon): THE COMMONS (the
	--     circus's island with THE CLOCK TOWER, seen down street 6 from both ends of the city and down avenue 5 from north
	--     and south; the reservoir; tree rows; benches); a PODIUM block on the boulevard by the bridge's landing (block
	--     avenues 6-7, streets 6-7: a plinth 18 high over most of the block, its roof a plaza reached by a ramp from avenue
	--     7, three towers standing on it, a forecourt on the boulevard).
	--   THE VILLAGE (west of avenue 3; low brick, water tanks on the roofs, no neon): the NIGHT MARKET (block avenues 3-4,
	--     streets 5-6, across avenue 4 from OPAL: a lane through the block's middle between avenues 3 and 4, crashable
	--     stalls along it, small fronts facing it both sides, THE MARKET ARCH over its mouth on avenue 4: the district's
	--     landmark, seen down the lane and from the park); a COURTYARD block (avenues 1-2, streets 2-3: a U of buildings
	--     round a paved court entered from street 3), the crescents' rows and gardens, the west courts' houses.
	--   UPTOWN (north of street 3; pale stone, mid-rise): a COURTYARD block (avenues 5-6, streets 1-2, its court open to
	--     street 1), a PARKING DECK in the north band (three decks over a ground floor, a ramp up to the roof), the north
	--     courts, THE MAST (a radio mast on Tower Court, seen up avenue 4).
	--   THE DOCKS (the east band, the apron and the piers; rust, teal, steel): the Harbor Line, WAREHOUSES set at 45
	--     degrees on the apron (the bridge's own direction) with a yard of crashable crates, a crane on the wharf, THE HARBOR
	--     LIGHT (a lighthouse in pier 1's court, seen down dock road 1 from the ring).
	-- Each place: { id, recipe, district, rect (cx, cz, ux, uz = its face's way, hw, hd), fx, fz (it faces), maxH, y (its
	-- floor; nil: the ground) }; recipes' own fields after that.
	----------------------------------------------------------------------------------------
	do
		Z.lots, Z.pavings, Z.props, Z.landmarks, Z.districts = {}, {}, {}, {}, {}
		local function walkOf(wide: boolean?): number
			return if wide then WALK.wide else WALK.narrow
		end
		-- a block's land inside its four sidewalks (the block east of avenue i, south of street k) less a setback
		local function blockLand(i: number, k: number, set: number): (number, number, number, number)
			return xs[i] + halfX(i) + walkOf(WIDE_X[i]) + set, xs[i + 1] - halfX(i + 1) - walkOf(WIDE_X[i + 1]) - set,
				zs[k] + halfZ(k) + walkOf(WIDE_Z[k]) + set, zs[k + 1] - halfZ(k + 1) - walkOf(WIDE_Z[k + 1]) - set
		end
		local function boxRect(x0: number, x1: number, z0: number, z1: number): any
			return { cx = (x0 + x1) / 2, cz = (z0 + z1) / 2, ux = 1, uz = 0, hw = (x1 - x0) / 2, hd = (z1 - z0) / 2 }
		end
		local function lot(t: any): any
			table.insert(Z.lots, t)
			return t
		end
		local function building(id: string, district: string, r: any, fx: number, fz: number, maxH: number, extra: any?): any
			local t = with(r, { id = id, recipe = "building", district = district, fx = fx, fz = fz, maxH = maxH })
			for k, v in extra or {} do t[k] = v end
			return lot(t)
		end
		-- paving: a slab whose top is `top` (0.4: flush with the roads; 0.8: with the sidewalks), and the sidewalk it
		-- crosses cut (71_structure_NH.lua "clear") when cut = true
		local function paving(id: string, r: any, top: number, cut: boolean?)
			table.insert(Z.pavings, with(r, { id = id, top = top, cut = cut == true }))
		end
		Z.districts = {
			{ name = "Midtown", look = "glass", landmark = "THE CLOCK TOWER" },
			{ name = "Village", look = "brick", landmark = "THE MARKET ARCH" },
			{ name = "Uptown", look = "stone", landmark = "THE MAST" },
			{ name = "Docks", look = "steel", landmark = "THE HARBOR LIGHT" },
		}

		-- MIDTOWN: THE COMMONS
		do
			local c = Z.circus
			table.insert(Z.landmarks, { id = "ClockTower", kind = "clocktower", district = "Midtown", x = c.x, z = c.z, island = c.island - 1 })
			-- the reservoir: a stadium (two half discs joined by a straight) north of the circus, west of the north-east drive
			lot({ id = "Reservoir", recipe = "reservoir", district = "Midtown", cx = -12900, cz = -2160, ux = 1, uz = 0, hw = 280, hd = 110, len = 340, r = 110 })
			-- trees: rows 24 off both edges of the boulevard's park stretches (a fall tree's solid branches reach up to 17
			-- out), every 46; a ring round the reservoir 30 off it
			local trees = {}
			for _, x0x1 in { { xs[4] + halfX(4) + 30, c.x - c.r - c.width / 2 - 24 }, { c.x + c.r + c.width / 2 + 24, xs[6] - halfX(6) - 30 } } do
				local n = math.floor((x0x1[2] - x0x1[1]) / 46)
				for m = 0, n do
					local x = x0x1[1] + (x0x1[2] - x0x1[1]) * m / math.max(1, n)
					for _, s in { -1, 1 } do table.insert(trees, { x = x, z = zs[6] + s * (26 + 24) }) end
				end
			end
			for a = 0, 330, 30 do
				local t = math.rad(a)
				table.insert(trees, { x = -12900 + math.cos(t) * (340 / 2 + 110 + 30), z = -2160 + math.sin(t) * (110 + 30) })
			end
			table.insert(Z.props, { id = "CommonsTrees", kind = "trees", district = "Midtown", list = trees })
			local benches = {}
			for _, x in { -13120, -13000, -12880, -12760, -12640 } do
				table.insert(benches, { x = x, z = -2160 + 110 + 12, fx = 0, fz = -1 })
				table.insert(benches, { x = x, z = -2160 - 110 - 12, fx = 0, fz = 1 })
			end
			table.insert(Z.props, { id = "CommonsBenches", kind = "benches", district = "Midtown", list = benches })
		end

		-- MIDTOWN: THE PODIUM (block avenues 6-7, streets 6-7: its land x -12248 .. -11793, z -1754 .. -1540)
		do
			local x0, x1, z0, z1 = blockLand(6, 6, 6)
			-- the plinth's east face; east of it the forecourt and the ramp up from avenue 7 (176 long from the road's top to
			-- the roof's: 10 %)
			local px1 = x0 + 279
			lot(with(boxRect(x0, px1, z0, z1), { id = "Podium", recipe = "podium", district = "Midtown", height = 18, fx = 0, fz = -1,
				ramp = { x0 = x1, x1 = px1, z = (z0 + z1) / 2 + 20, width = 30 } }))
			-- the towers on its roof (floor y 18)
			for n, t in { { x0 + 50, z0 + 50 }, { x0 + 165, z1 - 45 }, { x0 + 230, z0 + 50 } } do
				building(("PodiumTower%d"):format(n), "Midtown", { cx = t[1], cz = t[2], ux = 1, uz = 0, hw = 36, hd = 36 }, 0, -1, 230,
					{ y = 18, tall = true })
			end
			-- the forecourt (with the sidewalks' top) east of the plinth, north and south of the ramp; the ramp's drive across
			-- avenue 7's sidewalk (with the road's top, the sidewalk cut)
			local rz = (z0 + z1) / 2 + 20
			local sx1 = xs[7] - halfX(7) - walkOf(WIDE_X[7])
			paving("PodiumForecourtN", boxRect(px1, sx1, zs[6] + halfZ(6) + walkOf(true), rz - 15), 0.8)
			paving("PodiumForecourtS", boxRect(px1, sx1, rz + 15, zs[7] - halfZ(7) - walkOf(false)), 0.8)
			paving("PodiumDrive", boxRect(x1, xs[7] - halfX(7), rz - 15, rz + 15), 0.4, true)
		end

		-- THE VILLAGE: THE NIGHT MARKET (block avenues 3-4, streets 5-6: its land x -13860 .. -13405, z -2060 .. -1846)
		do
			local x0, x1, z0, z1 = blockLand(3, 5, 6)
			local mz = (z0 + z1) / 2
			-- the lane, flush with both avenues' decks, the sidewalks it crosses cut; a pavement each side of it (with the
			-- sidewalks' top, from avenue 3's sidewalk to the last shop) under the stalls
			paving("MarketLane", boxRect(xs[3] + halfX(3), xs[4] - halfX(4), mz - 13, mz + 13), 0.4, true)
			local s3x = xs[3] + halfX(3) + walkOf(WIDE_X[3]) -- avenue 3's east sidewalk's back edge
			paving("MarketWalkN", boxRect(s3x, x1 - 20, mz - 25, mz - 13), 0.8)
			paving("MarketWalkS", boxRect(s3x, x1 - 20, mz + 13, mz + 25), 0.8)
			local stalls = {}
			for x = x0 + 18, x1 - 40, 24 do
				table.insert(stalls, { x = x, z = mz - 18, fx = 0, fz = 1 })
				table.insert(stalls, { x = x, z = mz + 18, fx = 0, fz = -1 })
			end
			table.insert(Z.props, { id = "MarketStalls", kind = "stalls", district = "Village", list = stalls })
			-- (the shops stop 20 short of the land's east edge: the arch stands there)
			local w = (x1 - 20 - x0 - 4 * 6) / 5
			for n = 0, 4 do
				local a = x0 + n * (w + 6)
				building(("MarketN%d"):format(n + 1), "Village", boxRect(a, a + w, z0, mz - 26), 0, 1, 60, { small = true })
				building(("MarketS%d"):format(n + 1), "Village", boxRect(a, a + w, mz + 26, z1), 0, -1, 60, { small = true })
			end
			-- (its two pillars, 4 square, 22 either side of the lane's middle line, 10 inside the land's east edge: 8 past the
			-- last shop, 14 short of avenue 4's sidewalk)
			table.insert(Z.landmarks, { id = "MarketArch", kind = "arch", district = "Village", x = x1 - 10, z = mz, span = 44, clear = 18, axis = "z" })
		end

		-- THE VILLAGE: THE COURTYARD (block avenues 1-2, streets 2-3: its land x -14944 .. -14479, z -2948 .. -2724)
		do
			local x0, x1, z0, z1 = blockLand(1, 2, 6)
			local w = (x1 - x0 - 2 * 6) / 3
			for n = 0, 2 do
				local a = x0 + n * (w + 6)
				building(("CourtyardVN%d"):format(n + 1), "Village", boxRect(a, a + w, z0, z0 + 76), 0, -1, 75)
			end
			building("CourtyardVW", "Village", boxRect(x0, x0 + 70, z0 + 82, z1), -1, 0, 75)
			building("CourtyardVE", "Village", boxRect(x1 - 70, x1, z0 + 82, z1), 1, 0, 75)
			local s3 = zs[3] - halfZ(3) - walkOf(false) -- street 3's north sidewalk's back edge
			paving("CourtyardV", boxRect(x0 + 76, x1 - 76, z0 + 82, s3), 0.4)
			paving("CourtyardVGate", boxRect((x0 + x1) / 2 - 50, (x0 + x1) / 2 + 50, s3, zs[3] - halfZ(3)), 0.4, true)
		end

		-- UPTOWN: THE COURTYARD (block avenues 5-6, streets 1-2: its land x -12795 .. -12340, z -3244 .. -3020), open to
		-- street 1 across from the parking deck
		do
			local x0, x1, z0, z1 = blockLand(5, 1, 6)
			local w = (x1 - x0 - 2 * 6) / 3
			for n = 0, 2 do
				local a = x0 + n * (w + 6)
				building(("CourtyardUS%d"):format(n + 1), "Uptown", boxRect(a, a + w, z1 - 76, z1), 0, 1, 140)
			end
			building("CourtyardUW", "Uptown", boxRect(x0, x0 + 70, z0, z1 - 82), -1, 0, 140)
			building("CourtyardUE", "Uptown", boxRect(x1 - 70, x1, z0, z1 - 82), 1, 0, 140)
			local s1 = zs[1] + halfZ(1) + walkOf(false) -- street 1's south sidewalk's back edge
			paving("CourtyardU", boxRect(x0 + 76, x1 - 76, s1, z1 - 82), 0.4)
			paving("CourtyardUGate", boxRect((x0 + x1) / 2 - 50, (x0 + x1) / 2 + 50, zs[1] + halfZ(1), s1), 0.4, true)
		end

		-- UPTOWN: THE PARKING DECK in the north band between links N5 and N6 (decks at 12, 24 and 36 over a paved ground
		-- floor; a ramp 30 wide along its south side, 6 off it, from its east end up to the roof's height (371 long: 9.6 %)
		-- and a level landing 24 long at its west end, a bridge across into each deck it passes (the roof's off the
		-- landing); east of it a paved turning space between the deck and link N6, entered from street 1 by a drive across
		-- its sidewalk (between the kerb palm, which "clear" moves, and the lights' pole at avenue 6), the ground floor open
		-- to it)
		do
			local px0, px1 = xs[5] + 70, xs[6] - 66
			local pz0, pz1 = -3520, -3384
			lot(with(boxRect(px0, px1, pz0, pz1), { id = "ParkingDeck", recipe = "parking", district = "Uptown", levels = { 12, 24, 36 }, fx = 0, fz = 1,
				ramp = { x0 = px1, x1 = px0 + 6, z = pz1 + 21, width = 30, landing = 24 } }))
			local sN = zs[1] - halfZ(1) - walkOf(false) -- street 1's north sidewalk's back edge
			paving("ParkingApron", boxRect(px0, px1, pz1, sN), 0.4)
			paving("ParkingTurn", boxRect(px1, xs[6] - halfX(6) - 2, pz0, sN), 0.4)
			paving("ParkingDrive", boxRect(px1 + 8, px1 + 32, sN, zs[1] - halfZ(1)), 0.4, true)
		end

		-- THE COURTS' PLACES: three lots round each court (beyond its end and either side), facing it; Tower Court's far
		-- lot holds THE MAST instead
		for _, ct in Z.courts do
			local d = V3(ct.dx, 0, ct.dz)
			local n = right(d)
			local e = P(ct.x, ct.z)
			local district = if string.find(ct.name, "W") then "Village" elseif string.find(ct.name, "N") then "Uptown" elseif ct.name == "ZCourtS7" then "Docks" else "Village"
			for m, off in { { d, 0 }, { n, 1 }, { -n, 2 } } do
				local dir, which = off[1], off[2]
				local c = e + dir * (ct.r + 16 + 28)
				if ct.name == "ZCourtN4" and which == 0 then
					table.insert(Z.landmarks, { id = "Mast", kind = "mast", district = "Uptown", x = c.X, z = c.Z })
				else
					building(("%s_%d"):format(ct.name, m), district, { cx = c.X, cz = c.Z, ux = -dir.Z, uz = dir.X, hw = 28, hd = 28 }, -dir.X, -dir.Z, 60, { small = true })
				end
			end
		end

		-- THE CRESCENTS: a row on the outer side (one lot off the apex's straight, one off the middle of each bend), a
		-- garden of trees on the inner side
		for _, cr in Z.crescents do
			local a = cr.apex
			building(cr.name .. "_Apex", "Village", { cx = a.X - 18 - 12 - 8 - 26, cz = a.Z, ux = 0, uz = 1, hw = 40, hd = 26 }, 1, 0, 70)
			local trees = {}
			for t = -1, 1 do table.insert(trees, { x = a.X + 18 + 40, z = a.Z + t * 50 }) end
			for t = -1, 1, 2 do table.insert(trees, { x = a.X + 18 + 95, z = a.Z + t * 40 }) end
			table.insert(Z.props, { id = cr.name .. "Garden", kind = "trees", district = "Village", list = trees })
		end

		-- THE DOCKS: four warehouses set at 45 degrees (the bridge's way) between dock road 1 and the bridge, a yard of
		-- crashable crates between them and the shore, a crane on the wharf, THE HARBOR LIGHT in pier 1's court
		do
			local u = V3(1, 0, 1).Unit
			for n, c in { { -10640, -2520 }, { -10420, -2520 }, { -10640, -2250 }, { -10420, -2250 } } do
				lot({ id = ("Warehouse%d"):format(n), recipe = "warehouse", district = "Docks", cx = c[1], cz = c[2], ux = u.X, uz = u.Z, hw = 62, hd = 30,
					fx = -u.Z, fz = u.X, height = 26 })
			end
			local crates = {}
			for gx = 0, 5 do
				for gz = 0, 4 do
					table.insert(crates, { x = -10230 + gx * 22, z = -2560 + gz * 34, s = 6 + (gx * 7 + gz * 3) % 4 })
				end
			end
			table.insert(Z.props, { id = "DockCrates", kind = "crates", district = "Docks", list = crates })
			-- the apron they and the warehouses stand on (flush with the roads), and a drive onto it from dock road 1 (which
			-- has no sidewalk: the drive meets its deck's south edge; 33 off its lamp at x -10507, into the gap between the
			-- two north warehouses)
			paving("DockApron", boxRect(-10715, -10105, -2595, -2175), 0.4)
			local d1 = chainNamed("WDock1")
			paving("DockDrive", boxRect(-10580, -10540, d1.pts[1].Z + d1.width / 2, -2595), 0.4)
			-- THE WHARF: flush with both dock roads (its north and south edges on their deck edges), from 280 west of the
			-- dead ends to 10 short of the shore; the crane on it, crate stacks and fish stalls along its shore side
			local d2, d3 = chainNamed("WDock2"), chainNamed("WDock3")
			local wz0, wz1 = d2.pts[1].Z + d2.width / 2, d3.pts[1].Z - d3.width / 2
			paving("Wharf", boxRect(-10150, -9874, wz0, wz1), 0.4)
			local wcr, wst = {}, {}
			for gz = 0, 7 do
				table.insert(wcr, { x = -9905, z = wz0 + 30 + gz * 38, s = 5 + gz % 3 })
				table.insert(wcr, { x = -9925, z = wz0 + 44 + gz * 38, s = 4 + (gz + 1) % 3 })
			end
			table.insert(Z.props, { id = "WharfCrates", kind = "crates", district = "Docks", list = wcr })
			for gz = 0, 5 do table.insert(wst, { x = -10110, z = wz0 + 40 + gz * 46, fx = 1, fz = 0 }) end
			table.insert(Z.props, { id = "FishStalls", kind = "stalls", district = "Docks", list = wst })
			table.insert(Z.landmarks, { id = "Crane", kind = "crane", district = "Docks", x = -10010, z = (wz0 + wz1) / 2, fx = 1, fz = 0 })
			local p1 = Z.piers[1]
			table.insert(Z.landmarks, { id = "HarborLight", kind = "lighthouse", district = "Docks", x = p1.x, z = p1.z, court = p1.r })
		end

		-- LIGHTS: the contract allows 165 within 1,024 of any point; the place as it stands (the download of 2026-11-22
		-- 21:02Z) has up to 190 round the west-central blocks, most of them in a few fill buildings of the Modular Kit (6 ..
		-- 17 lights each). The recipes above put 35 of those lights away with the buildings they replace; ONE MORE lit fill
		-- building is swapped for an unlit one (71_structure_NH.lua: put away, a catalogue building with no light stood in
		-- its footprint, facing as it faced): NH_097 (block avenues 2-3, streets 5-6, on the boulevard; 17 lights, 285
		-- parts), and every circle has 165 or fewer (tools/z1_check.py, G)
		Z.swaps = { "NH_097" }
		-- THE VILLAGE'S ROOFS: a water tank on each of these standing fill buildings (low brick ones west of avenue 3), by
		-- name (71_structure_NH.lua finds each in Map.MXBuildings.FillNH and stands it on the roof)
		table.insert(Z.props, { id = "WaterTanks", kind = "watertanks", district = "Village",
			list = { "NH_015", "NH_019", "NH_020", "NH_029", "NH_031", "NH_041", "NH_042", "NH_045", "NH_051", "NH_064" } })
	end
	table.insert(Z.spots, { "the Village (Z1)", P(-14700, -1900) })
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
	for _, s in list do best = math.min(best, (segD(s.ax, s.az, s.bx, s.bz, x, z)) - s.full) end
	return best
end

----------------------------------------------------------------------------------------
-- THE GROUND. Level at the plain's height inside the ring road and within 250 of its outer edge, and on the docks'
-- apron (from the ring to the shore between z -3,300 and -300: every deck outside the ring lies on it); elsewhere low
-- rolling hills (the mainland's rule 5 manner, a noise of its own, at most 30 high) growing in over 260 and fading out
-- toward the shore. Bare and 1.2 lower under a deck (City 2's rule); Pavement in the grid's box and on the apron (to
-- the waterline: a dock has no beach of its own), Grass in the park and elsewhere, Sand within 14 of the shore. Off
-- the shore south's beach: down to -4.6 over 36, then to the sea floor over 114.
----------------------------------------------------------------------------------------
local APRON = { x0 = RING.x1 - RING.r, x1 = math.huge, z0 = -3300, z1 = -300 } -- (east of the ring's east corners' centres)
local function hills(x: number, z: number): number
	local f = 0.5 * math.sin(x / 610 - 0.4) * math.cos(z / 540 + 1.1) + 0.32 * math.sin((x + z) / 350 + 0.8) + 0.18 * math.cos((x - 1.4 * z) / 210 + 2.3)
	return 30 * (math.max(0, f + 0.25) / 1.25) ^ 1.4
end
function W.height(x: number, z: number): (number, string)
	if SEA_ONLY then return W.FLOOR, "Sand" end -- (the reshape's undo: the header)
	local d = W.sdf(x, z)
	if d > 0 then
		if d < 36 then return W.SURF + (-4.6 - W.SURF) * (d / 36), "Sand" end
		if d < 150 then return -4.6 + (W.FLOOR + 4.6) * smooth((d - 36) / 114), "Sand" end
		return W.FLOOR, "Sand"
	end
	if W.roadGap(x, z) < -5 then return W.SURF - 1.2, "Ground" end
	if boxD(PARK_GRASS, x, z) <= 0 then return W.SURF, "Grass" end
	if boxD(PAVED, x, z) <= 0 then return W.SURF, "Pavement" end
	local rd, apron = ringD(x, z), boxD(APRON, x, z)
	if apron <= 0 and rd > 0 then return W.SURF, "Pavement" end
	-- how far outside the level ground
	local off = math.min(rd - HALF - 250, apron)
	local h = W.SURF
	if off > 0 then h += hills(x, z) * smooth(off / 260) * smooth((-d - 120) / 400) end
	return h, if d > -14 then "Sand" else "Grass"
end

----------------------------------------------------------------------------------------
-- THE BORDER (70_border.lua), closed round the world: the mainland's line (layouts/main.lua's W.Border, as built) with
-- its two corners off its old west shore, (-10000, -2700) and (-10700, 300), replaced by the run round the west land:
-- from the mainland's corner (-7200, -4900) to the third layout's six corners round the land, each 10,400 further east
-- (750 or more off the land's corners), and back to the mainland's corner (-9600, 3300). So every piece of the
-- mainland's border from (900, 9900) round the north to (-7200, -4900), and from (-9600, 3300) on, stands where this
-- line wants one and stays (70_border.lua keeps a piece that stands exactly so). 600 or more off both lands' shores
-- (asserted). The world's box follows it. No old wall stands in the way.
----------------------------------------------------------------------------------------
W.Border = { V3(900, 0, 9900), V3(2500, 0, 10700), V3(13500, 0, 10700), V3(15400, 0, 9900), V3(15400, 0, 6400), V3(15000, 0, 2900),
	V3(15400, 0, -2500), V3(15400, 0, -6200), V3(12600, 0, -8700), V3(6500, 0, -8900), V3(2700, 0, -9100), V3(1800, 0, -10300),
	V3(-1200, 0, -10300), V3(-2000, 0, -9200), V3(-4900, 0, -7500), V3(-7200, 0, -4900), V3(-11400, 0, -7700), V3(-16600, 0, -7300),
	V3(-19200, 0, -3700), V3(-18900, 0, 900), V3(-15400, 0, 3900), V3(-10600, 0, 3900), V3(-9600, 0, 3300), V3(-2312, 0, 4600) }
W.BorderClosed = true
for i, a in W.Border do
	local b = W.Border[i % #W.Border + 1]
	for t = 0, (b - a).Magnitude, 16 do
		local q = a + (b - a).Unit * t
		assert(W.sdf(q.X, q.Z) >= 600 and mainD(q.X, q.Z) >= 600, ("the border within 600 of a shore at (%.0f, %.0f)"):format(q.X, q.Z))
	end
end
W.Bounds = { x0 = -19212, x1 = 15412, z0 = -10312, z1 = 10712 }
W.OldBounds = { x0 = -10712, x1 = 15412, z0 = -10312, z1 = 10712 } -- (the mainland's W.Bounds)
W.OldWalls = { folders = {}, boxes = {} }

----------------------------------------------------------------------------------------
-- THE KIT'S DATA (45_signals, 50_sidewalks, later the buildings): the grid in the mainland's shape. Its runs are the
-- avenues (they own the crossings), its crosses the streets; a line the park cuts is two lines. `park` = the rectangle
-- between the centre lines of its edge streets (avenues 4 and 6, streets 4 and 8).
-- `diagonal`: its built legs and, for the sidewalks, `cuts`: the stretch (lo .. hi along the line) of each grid line's
-- sidewalk strip on `side` (-1 toward lower x / z, 1 toward higher) that the diagonal's deck lies on. 50_sidewalks.lua
-- does not read them yet: until it does, its strips run across the diagonal.
----------------------------------------------------------------------------------------
do
	local runs, crosses = {}, {}
	for i, x in xs do
		local cut = i > PARK.i0 and i < PARK.i1
		for _, span in (if cut then { { 1, PARK.k0 }, { PARK.k1, #zs } } else { { 1, #zs } }) do
			table.insert(runs, { at = x, from = zs[span[1]], to = zs[span[2]], wide = WIDE_X[i] })
		end
	end
	for k, z in zs do
		local cut = k > PARK.k0 and k < PARK.k1
		for _, span in (if cut then { { 1, PARK.i0 }, { PARK.i1, #xs } } else { { 1, #xs } }) do
			table.insert(crosses, { at = z, from = xs[span[1]], to = xs[span[2]], wide = WIDE_Z[k] })
		end
	end
	local n = V3(-DIAG.u.Z, 0, DIAG.u.X) -- across the diagonal
	local cuts = {}
	local function mark(ew: boolean, line: number, half: number, walk: number, side: number)
		local lo, hi = math.huge, -math.huge
		for _, lat in { half, half + walk } do
			for _, off in { -DIAG.half, DIAG.half } do
				-- the point of the strip, `lat` off the line's centre, that lies `off` off the diagonal's
				local t = if ew then DIAG.a.X + (off - (line + side * lat - DIAG.a.Z) * n.Z) / n.X
					else DIAG.a.Z + (off - (line + side * lat - DIAG.a.X) * n.X) / n.Z
				lo, hi = math.min(lo, t), math.max(hi, t)
			end
		end
		table.insert(cuts, { ew = ew, at = line, side = side, lo = lo, hi = hi })
	end
	local legs = {}
	for _, leg in DIAG.legs do
		local a, b = onAv[leg[1]].p, onAv[leg[2]].p
		table.insert(legs, { x0 = a.X, z0 = a.Z, x1 = b.X, z1 = b.Z })
		for i = leg[1], leg[2] do
			-- (where it ends on an avenue, only the side it comes from)
			local walk = if WIDE_X[i] then WALK.wide else WALK.narrow
			if i > leg[1] then mark(false, xs[i], halfX(i), walk, -1) end
			if i < leg[2] then mark(false, xs[i], halfX(i), walk, 1) end
		end
	end
	for k in onSt do
		local walk = if WIDE_Z[k] then WALK.wide else WALK.narrow
		mark(true, zs[k], halfZ(k), walk, -1)
		mark(true, zs[k], halfZ(k), walk, 1)
	end
	table.sort(cuts, function(p, q) return if p.at ~= q.at then p.at < q.at else p.side < q.side end)
	W.Grids = { { tag = "NH", district = "NeonHarbor", prefix = "MXW_", axis = "z", runs = runs, crosses = crosses, box = { xs[1], zs[1], xs[#xs], zs[#zs] },
		xs = xs, zs = zs, wideX = WIDE_X, wideZ = WIDE_Z, widths = { wide = WIDE.width, narrow = NARROW.width }, sidewalk = WALK, ground = W.SURF,
		paved = PAVED, links = linkSides, park = { x0 = xs[PARK.i0], x1 = xs[PARK.i1], z0 = zs[PARK.k0], z1 = zs[PARK.k1] },
		diagonal = { width = WIDE.width, legs = legs, cuts = cuts } } }
end
-- (90_check.lua "count") where a player stands in the city: its middle, the middle of each of the ring's corner arcs,
-- the bridge's landing
do
	local k = RING.r * (1 - math.sqrt(0.5))
	W.Spots = {
		{ "Neon Harbor's middle", P((RING.x0 + RING.x1) / 2, (RING.z0 + RING.z1) / 2) },
		{ "the ring's NW corner", P(RING.x0 + k, RING.z0 + k) }, { "the ring's NE corner", P(RING.x1 - k, RING.z0 + k) },
		{ "the ring's SE corner", P(RING.x1 - k, RING.z1 - k) }, { "the ring's SW corner", P(RING.x0 + k, RING.z1 - k) },
		{ "the bridge's landing", BRIDGE_VERTS[#BRIDGE_VERTS] },
	}
end

----------------------------------------------------------------------------------------
-- THE MAPS (75_map.lua; 94_map_check.lua measures them): what this region adds to UI/MapData between --[[MXWB]] ..
-- --[[MXWE]], as one row of MinimapPOI's DISTRICTS and one of MapRoadNames' NAMES (comment `row`). It draws west of
-- x -9,050 only (`over`: MAP_EDGE, the middle of the sea between the two lands; the mainland's own map draws from
-- there east: layouts/main.lua's W.Map, the same number): the sea round the west land (convex: one stretch of land a
-- line) and the ring along its
-- shore, the beach, the grid's paving (W.Grids' paved; the park and the docks' apron are not told apart there yet),
-- NEON HARBOR at the city's middle, the bridge under the Westway's name (the two draw as one road). The ring road has
-- no name yet (south's is "Coral Loop": a row { "WRing", <name> } in `roads` gives it one).
-- Its bounds are laid over whatever line stands (`overBounds`: its box holds every other), as the mainland's.
----------------------------------------------------------------------------------------
do
	local B = W.Bounds
	local MAP_EDGE = -9050
	local mid = W.Spots[1][2]
	local need = {}
	for _, s in W.Spots do table.insert(need, { s[1], s[2].X, s[2].Z }) end
	table.insert(need, { "the west land's far shore", -18300, -3500 })
	-- (no land of the mainland in this map's box, and the west land's shore, with the ring of water the map draws 117
	-- off it, wholly inside it)
	for z = B.z0, B.z1, 16 do assert(mainD(MAP_EDGE, z) >= 150 and W.sdf(MAP_EDGE, z) >= 150, "the maps' edge between the two lands does not lie in the sea") end
	W.Map = {
		marks = "MXW", row = "MX WEST", shore = W.Land, convex = true, overBounds = true,
		over = { { x0 = B.x0, x1 = MAP_EDGE, z0 = B.z0, z1 = B.z1 } },
		name = { id = "NeonHarbor", label = "NEON HARBOR", x = mid.X, z = mid.Z },
		roads = { { "WestwayBridge", "Westway" }, { "WestwayBridgeStub0", "Westway" }, { "WestwayBridgeStub1", "Westway" } },
		-- (94_map_check.lua) where the minimap is looked at (true: inside the mainland's canvas, a fair yardstick for the
		-- map without this region), what the canvas has to hold, the roads whose drawn widths it reads
		check = {
			at = { { "Downtown", 0, 0, true }, { "the west town's middle", -6800, 600, true }, { "Neon Harbor's middle", mid.X, mid.Z, false },
				{ "the bridge's middle", (BRIDGE_VERTS[2].X + BRIDGE_VERTS[3].X) / 2, (BRIDGE_VERTS[2].Z + BRIDGE_VERTS[3].Z) / 2, false } },
			need = need, highway = "WRing", street = "WSt1_1",
		},
	}
end
-- (contract Z1) its places for 90_check.lua "count" after the region's own, and its roads' names on the maps after the
-- bridge's (75_map.lua "apply" writes them into UI/MapRoadNames: names only); W.Map's own data is made before this
for _, s in W.Z1.spots do table.insert(W.Spots, s) end
for _, r in W.Z1.names do table.insert(W.Map.roads, r) end

----------------------------------------------------------------------------------------
-- THE LAYOUT'S OWN CHECK (the mainland's; the junction rule and the bridge's grade are asserted where they are made):
-- no two decks overlap but round a node both chains use (there one is trimmed to the other's edge, or starts under it)
-- (contract Z1: or where one crosses over the other as W.Z1.overpasses declares, its underside 16 or more over the
-- other's top wherever the two decks overlap)
----------------------------------------------------------------------------------------
do
	local segs = {}
	for _, ch in W.Chains do
		for i = 2, #ch.pts do
			local a, b = P(ch.pts[i - 1].X, ch.pts[i - 1].Z), P(ch.pts[i].X, ch.pts[i].Z)
			if i == 2 and ch.trim0 then a += (b - a).Unit * ch.trim0 end
			if i == #ch.pts and ch.trim1 then b += (a - b).Unit * ch.trim1 end
			table.insert(segs, { a = a, b = b, half = ch.width / 2, ch = ch, ya = ch.pts[i - 1].Y, yb = ch.pts[i].Y })
		end
	end
	local overs = {}
	for _, o in W.Z1.overpasses do overs[o.over .. "|" .. o.under] = true end
	-- a declared overpass: every point of the upper segment's middle line whose cross-section lies over the lower deck
	-- (within the lower's half width + the upper's half width times the cosine between the two) stands 18 or more over
	-- it (the decks are 2 thick: 16 clear), checked every stud
	local function overpass(p: any, q: any): boolean
		local up, lo = p, q
		if not overs[p.ch.name .. "|" .. q.ch.name] then
			if not overs[q.ch.name .. "|" .. p.ch.name] then return false end
			up, lo = q, p
		end
		local len = (up.b - up.a).Magnitude
		local reach = lo.half + up.half * math.abs((up.b - up.a).Unit:Dot((lo.b - lo.a).Unit))
		for s = 0, len, 1 do
			local u = s / len
			local pt = up.a:Lerp(up.b, u)
			local d, v = segD(lo.a.X, lo.a.Z, lo.b.X, lo.b.Z, pt.X, pt.Z)
			if d <= reach then
				local yUp = up.ya + (up.yb - up.ya) * u
				local yLo = lo.ya + (lo.yb - lo.ya) * v
				assert(yUp - yLo >= 18 - 1e-6, ("Z1: %s only %.2f over %s near (%.0f, %.0f)"):format(up.ch.name, yUp - yLo - 2, lo.ch.name, pt.X, pt.Z))
			end
		end
		return true
	end
	local function cross(o: Vector3, p: Vector3, q: Vector3): number
		return (p.X - o.X) * (q.Z - o.Z) - (p.Z - o.Z) * (q.X - o.X)
	end
	-- the shortest flat distance between the segments p0-p1 and q0-q1, and a point of the first where it is
	local function between(p0: Vector3, p1: Vector3, q0: Vector3, q1: Vector3): (number, Vector3)
		local c0, c1 = cross(p0, p1, q0), cross(p0, p1, q1)
		if c0 * c1 < 0 and cross(q0, q1, p0) * cross(q0, q1, p1) < 0 then return 0, q0:Lerp(q1, c0 / (c0 - c1)) end
		local best, near = math.huge, p0
		for _, c in { { q0, p0, p1, true }, { q1, p0, p1, true }, { p0, q0, q1, false }, { p1, q0, q1, false } } do
			local dist, u = segD(c[2].X, c[2].Z, c[3].X, c[3].Z, c[1].X, c[1].Z)
			if dist < best then best, near = dist, if c[4] then c[2]:Lerp(c[3], u) else c[1] end
		end
		return best, near
	end
	local where = {}
	for _, ch in W.Chains do
		for i, n in ch.nodes do where[n] = P(ch.pts[i].X, ch.pts[i].Z) end
	end
	local function shares(c1: any, c2: any, p: Vector3, reach: number): boolean
		for _, n in c1.nodes do
			if table.find(c2.nodes, n) and (where[n] - p).Magnitude <= reach then return true end
		end
		return false
	end
	for i = 1, #segs do
		local p = segs[i]
		for j = i + 1, #segs do
			local q = segs[j]
			if p.ch == q.ch then continue end
			local dist, near = between(p.a, p.b, q.a, q.b)
			assert(dist >= p.half + q.half - 0.01 or shares(p.ch, q.ch, near, p.half + q.half + 60) or overpass(p, q),
				("decks overlap: %s and %s near (%.0f, %.0f)"):format(p.ch.name, q.ch.name, near.X, near.Z))
		end
	end
end
return W
