-- layouts/west_z1c.lua (contract Z1c, 2026-11-23): a COPY of layouts/west.lua as built this morning (the flat Bowline,
-- traffic variant B; SHA-256 D51FA22418B7817A1E58C600F7D67C3BA491655FCF69B42702D8D69F7DD44799, kept as pre/Z1c/layouts/west.lua) with its
-- block CONTRACT Z1b replaced by CONTRACT Z1c (Bowline with its relief and its buildings at the game's scale), written by
-- tools/z1c_layout.py. To build it, copy it over layouts/west.lua: reports/Z1c.md, "Run order".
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
-- CONTRACT Z1c (2026-11-23, contracts/Z1c_bowline_relief.md): BOWLINE REVISED: THE SAME DISTRICT (Neon Harbor's
-- south-west inside the same SEAMS, the same street plan, names, block kinds, the five-way and its triangular square)
-- WITH REAL HEIGHT AND ITS BUILDINGS AT THE GAME'S SCALE. It replaces contract Z1b's flat block (the flat Bowline as built
-- this morning: pre/Z1c/layouts/west.lua); the old grid's chains go as they went then.
--   THE BLUFF: the land north-west of Broadway rises from the seams (0) to a crest of 22 on Chandler Avenue at Linden Row;
--     Rigging Row, Linden Row, Mill Street, Cooper Street and Grove Avenue's north half are hill streets over it.
--   BROADWAY keeps its line AND its level (0 all along: the quest BROADWAY's gates stand where they stand) and runs along
--     the bluff's foot; it passes UNDER THE CHANDLER BRIDGE: Chandler Avenue crosses over it at 24 (22 clear), no
--     junction there (MXWT_J01 is a plain node of Broadway's now), an abutment on each side.
--   THE CHANDLER RAMP: Chandler Avenue comes down from the bridge on an embankment between walls to Wharf Street (0).
--   THE BASIN south-east of Broadway: Wharf Street and Quay Street dip to -5 / -5.5 round Grove Avenue's south half;
--     THE MARKET, the yard between them, sunk to -12 behind walls, a ramp down from Grove Avenue.
--   THE QUARTERDECK: the triangular square at the five-way raised to +6 behind its walls (the hill streets meet it at its
--     level), THE CAPSTAN on it.
-- Every junction a level plateau; between them each street's grade changes 0.25 % a stud at most (vertical curves of
-- chords of 11 or less); streets 8 % at most, lanes 10 %; every seam leg level for 60. Every block's lot levelled (one
-- level or two to four terraces cut square to its long axis); where a lot meets its street more than 1 off: a paved bank
-- (the lot higher, by 3.5 at most), the sidewalk thickened down (the lot lower, by 3 at most) or a retaining wall (6
-- thick, solid, a Model per run in Map.MXBuildings.DistrictNH: the ride-wall pass measures each).
-- The plan: reports/Z1c_plan.png, Z1c_relief.png; the numbers and checks: reports/Z1c.md; the data is made by
-- tools/z1c_roads.py, z1c_blocks.py (+ z1c_levels.py), z1c_fill.py and written here by tools/z1c_layout.py (never by hand).
-- 72_district_NH.lua (revised) builds everything of it that is not a road from W.Z1c.
-- AI TRAFFIC: W.Z1c.Traffic (true: variant B, as built this morning: Broadway, Mill Street, Quay Street and all of
-- Chandler Avenue carry street traffic); no traffic edge under 6.
----------------------------------------------------------------------------------------
do
	local Z1 = W.Z1
	local ZC = { Traffic = true } -- THE SWITCH: true = the district's main streets carry AI traffic (variant B)
	W.Z1c = ZC
	ZC.seam = { -14980, -2392, -13906, -2392, -13906, -1504, -13369, -1504, -13369, -1208, -12831, -1208, -12831, -320, -14980, -320 }
	ZC.prefix = "MXWT_"
	ZC.turn = 28.86
	-- a point inside the seams' middle lines
	local function inDistrict(x: number, z: number): boolean
		local s, ins = ZC.seam, false
		local n = #s // 2
		for i = 1, n do
			local j = i % n + 1
			local ax, az, bx, bz = s[2 * i - 1], s[2 * i], s[2 * j - 1], s[2 * j]
			if (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end
		end
		return ins
	end
	ZC.inDistrict = inDistrict
	-- 1. THE CHAINS THAT GO (the standing ones and Z1's V lane): out of W.Chains; Z1's own lists lose the V lane and
	-- whatever of Z1 stood inside (W.Z1.standing: the standing chains before Z1's, less those gone)
	ZC.gone = { "WSt5_1", "WSt5_2", "WSt6_1", "WSt6_2", "WSt7_1", "WSt7_2", "WSt8_1", "WSt8_2", "WSt8_3W", "WSt8_3E", "WSt9_1", "WSt9_2W", "WSt9_2E", "WSt9_3", "WSt9_4", "WSt10_1W", "WSt10_1E", "WSt10_2", "WSt10_3", "WSt10_4", "WDiag1E", "WDiag2W", "WDiag2E", "WDiag3W", "WDiag3E", "WDiag4W", "ZLaneVA", "ZLaneVB" }
	local GONE = {}
	for _, n in ZC.gone do GONE[n] = true end
	local kept, fewer = {}, 0
	for i, ch in W.Chains do
		if GONE[ch.name] then
			if i <= Z1.standing then fewer += 1 end
		else
			table.insert(kept, ch)
		end
	end
	assert(#W.Chains - #kept == #ZC.gone, "Z1c: a chain to go is not in the layout")
	W.Chains = kept
	Z1.standing -= fewer
	local function drop(list: { any }, bad: (any) -> boolean): { any }
		local out = {}
		for _, v in list do
			if not bad(v) then table.insert(out, v) end
		end
		return out
	end
	Z1.chains = drop(Z1.chains, function(n) return GONE[n] end)
	Z1.joints = drop(Z1.joints, function(j) return GONE[j.chain] end)
	Z1.names = drop(Z1.names, function(r) return GONE[r[1]] end)
	Z1.walks = drop(Z1.walks, function(k) return GONE[k.chain] end)
	Z1.lanes = drop(Z1.lanes, function(l) return GONE[l.name .. "A"] end)
	Z1.lots = drop(Z1.lots, function(l) return inDistrict(l.cx, l.cz) end)
	Z1.pavings = drop(Z1.pavings, function(p) return inDistrict(p.cx, p.cz) end)
	Z1.landmarks = drop(Z1.landmarks, function(l) return inDistrict(l.x, l.z) end)
	for _, pr in Z1.props do
		if pr.list then pr.list = drop(pr.list, function(q) return type(q) == "table" and q.x ~= nil and inDistrict(q.x, q.z) end) end
	end
	Z1.swaps = drop(Z1.swaps, function(id) return id == "NH_097" end) -- (its footprint is inside: the swapped-in building goes)
	-- 2. THE AVENUES CUT at the seam: avenue 2 at street 4, avenue 3 at street 7, avenue 4 at street 8; each now ends
	-- 18 past its last node (over the box there, as each ended at street 11), no paint over its last 37.5
	ZC.cut = { WAv2 = "MXW_m14443_m2392", WAv3 = "MXW_m13906_m1504", WAv4 = "MXW_m13369_m1208" }
	for name, node in ZC.cut do
		local ch
		for _, c in W.Chains do
			if c.name == name then ch = c end
		end
		local k = assert(table.find(ch.nodes, node), "Z1c: no node " .. node .. " on " .. name)
		ch.pts = table.move(ch.pts, 1, k, 1, {})
		ch.nodes = table.move(ch.nodes, 1, k, 1, {})
		ch.trim1 = -18
		ch.junctions = drop(ch.junctions, function(j) return j.i >= k end)
		table.insert(ch.junctions, { i = k, half = 36 })
	end
	-- 3. LIGHTS: the junctions that no longer stand leave W.Signals; the seam's lit junctions keep theirs (45_signals
	-- for the west, run again after "net", sets their poles to the new legs); the district's own: stop signs by rule
	ZC.signalsGone = { "MXW_m14443_m1800", "MXW_m13906_m1208", "MXW_m13906_m912", "MXW_m13906_m616" }
	W.Signals = drop(W.Signals, function(n) return table.find(ZC.signalsGone, n) ~= nil end)
	-- 4. THE FLAT BOWLINE's own chains ("clear" takes their road folders out of Map.Roads.MXWest; "undo" puts them back)
	ZC.flat = { "WDiagT1", "WDiagT2", "WDiagT3", "WDiagT4", "WDiagT5", "TL5", "TL6", "TL7", "TL4", "TL8", "TL9", "TL10", "TC1a", "TC1b1", "TC1b2", "TC1c1", "TC1c2", "TC1d1", "TC1d2", "TC1e1", "TC1e2", "TC1f", "TC2Na", "TC2Nb1", "TC2Nb2", "TC2Nc1", "TC2Nc2", "TC2Sa", "TC2Sb1", "TC2Sb2", "TC2Sc1", "TC2Sc2", "TC4", "TC0", "TAsh", "TRopeA1", "TRopeA2", "TRopeB1", "TRopeB2", "TRopeC1", "TRopeC2", "TTar1", "TTar2", "TNet1", "TNet2" }
	-- 5. THE NEW CHAINS WITH THEIR HEIGHTS: n name, w width, l lanes, sp speed, tr may carry traffic (ZC.Traffic), lab the map's
	-- name, p points (x, y, z: y the node line's height), nd nodes, t0 / t1 trims, low lowStart, j junction marks (point, half),
	-- s0 / s1 stop lines, wd widths, lg lamp gaps (studs along, from the trimmed start)
	local CH = {
		{ n = "WDiagT1", w = 52, l = 4, sp = 55, tr = true, lab = "Broadway", t0 = 4.75, low = true, j = { 1, 28.5, 9, 27.39 }, nd = { "MXWX_A1", "MXWT_BW_01", "MXWT_BW_02", "MXWT_BW_03", "MXWT_BW_04", "MXWT_BW_05", "MXWT_BW_06", "MXWT_BW_07", "MXWT_J16", "MXWT_BW_09", "MXWT_BW_10", "MXWT_BW_11", "MXWT_BW_12", "MXWT_BW_13", "MXWT_BW_14", "MXWT_BW_15", "MXWT_BM1" }, p = { -14980, 0, -468, -14947.89, 0, -485.7, -14915.77, 0, -503.39, -14883.66, 0, -521.09, -14866.46, 0, -530.96, -14849.61, 0, -541.43, -14833.14, 0, -552.48, -14817.07, 0, -564.1, -14808.77, 0, -570.55, -14801.41, 0, -576.27, -14786.18, 0, -588.99, -14771.41, 0, -602.22, -14757.11, 0, -615.96, -14743.29, 0, -630.2, -14716.43, 0, -658.86, -14689.56, 0, -687.53, -14681.75, 0, -695.86 } },
		{ n = "WDiagT2", w = 52, l = 4, sp = 55, tr = true, lab = "Broadway", j = { 5, 28.5 }, nd = { "MXWT_BM1", "MXWT_BW_17", "MXWT_BW2_h01", "MXWT_BW_18", "MXWT_J15", "MXWT_BW_20", "MXWT_BW_21", "MXWT_BW_22", "MXWT_BW_23", "MXWT_BW_24", "MXWT_BW_25", "MXWT_BW_26", "MXWT_BW_27", "MXWT_BW_28", "MXWT_BW_29", "MXWT_BW2_h13", "MXWT_BW_30", "MXWT_BM2" }, p = { -14681.75, 0, -695.86, -14662.7, 0, -716.19, -14649.27, 0, -730.52, -14635.84, 0, -744.86, -14615.03, 0, -767.06, -14608.97, 0, -773.52, -14596.27, 0, -786.73, -14583.22, 0, -799.6, -14569.84, 0, -812.12, -14556.14, 0, -824.29, -14542.12, 0, -836.09, -14527.8, 0, -847.53, -14513.19, 0, -858.58, -14498.29, 0, -869.25, -14466.53, 0, -891.38, -14450.64, 0, -902.44, -14434.76, 0, -913.5, -14403, 0, -935.63 } },
		{ n = "WDiagT3", w = 52, l = 4, sp = 55, tr = true, lab = "Broadway", j = {  }, lg = { 204.34, 304.34 }, nd = { "MXWT_BM2", "MXWT_BW3_h00", "MXWT_BW_32", "MXWT_BW3_h01", "MXWT_BW_33", "MXWT_BW_34", "MXWT_BW_35", "MXWT_BW_36", "MXWT_BW_37", "MXWT_BW_38", "MXWT_BW_39", "MXWT_BW_40", "MXWT_BW_41", "MXWT_J01", "MXWT_BW_43", "MXWT_BW_44", "MXWT_BW3_h13", "MXWT_BW_45", "MXWT_BM3" }, p = { -14403, 0, -935.63, -14387.11, 0, -946.69, -14371.23, 0, -957.75, -14355.35, 0, -968.81, -14339.47, 0, -979.87, -14307.7, 0, -1002, -14292.53, 0, -1012.27, -14277.09, 0, -1022.15, -14261.4, 0, -1031.62, -14245.47, 0, -1040.67, -14229.31, 0, -1049.3, -14212.92, 0, -1057.51, -14196.33, 0, -1065.29, -14187.23, 0, -1069.26, -14179.54, 0, -1072.63, -14143.87, 0, -1087.66, -14126.03, 0, -1095.18, -14108.2, 0, -1102.7, -14072.53, 0, -1117.74 } },
		{ n = "WDiagT4", w = 52, l = 4, sp = 55, tr = true, lab = "Broadway", j = { 15, 26.22 }, nd = { "MXWT_BM3", "MXWT_BW4_h00", "MXWT_BW_47", "MXWT_BW4_h01", "MXWT_BW_48", "MXWT_BW_49", "MXWT_BW_50", "MXWT_BW_51", "MXWT_BW_52", "MXWT_BW_53", "MXWT_BW_54", "MXWT_BW_55", "MXWT_BW_56", "MXWT_BW_57", "MXWT_J02", "MXWT_BW_59", "MXWT_BW_60", "MXWT_BM4" }, p = { -14072.53, 0, -1117.74, -14054.69, 0, -1125.25, -14036.86, 0, -1132.77, -14019.02, 0, -1140.29, -14001.19, 0, -1147.81, -13965.52, 0, -1162.85, -13948.54, 0, -1169.74, -13931.38, 0, -1176.19, -13914.07, 0, -1182.19, -13896.6, 0, -1187.73, -13879, 0, -1192.82, -13861.26, 0, -1197.44, -13843.41, 0, -1201.6, -13825.46, 0, -1205.28, -13811.51, 0, -1207.96, -13786.88, 0, -1212.68, -13748.3, 0, -1220.08, -13720.94, 0, -1225.33 } },
		{ n = "WDiagT5", w = 52, l = 4, sp = 55, tr = true, lab = "Broadway", t0 = 4.75, low = true, j = { 1, 28.5 }, nd = { "MXWX_A4", "MXWT_BW_75", "MXWT_BW_74", "MXWT_BW_73", "MXWT_BW_72", "MXWT_BW_71", "MXWT_BW_70", "MXWT_BW_69", "MXWT_BW_68", "MXWT_BW_67", "MXWT_BW_66", "MXWT_BW_65", "MXWT_BW_64", "MXWT_BW_63", "MXWT_BW5_h13", "MXWT_BW_62", "MXWT_BM4" }, p = { -13369, 0, -1355.76, -13401.11, 0, -1338.07, -13433.23, 0, -1320.37, -13465.34, 0, -1302.67, -13482.88, 0, -1293.41, -13500.72, 0, -1284.76, -13518.86, 0, -1276.73, -13537.27, 0, -1269.35, -13555.93, 0, -1262.61, -13574.81, 0, -1256.53, -13593.89, 0, -1251.11, -13613.14, 0, -1246.36, -13632.55, 0, -1242.28, -13671.14, 0, -1234.88, -13690.43, 0, -1231.18, -13709.72, 0, -1227.48, -13720.94, 0, -1225.33 } },
		{ n = "TL5", w = 36, l = 2, sp = 45, lab = "Linden Row", t0 = 26, t1 = 18, s0 = true, s1 = true, j = { 22, 19.79, 36, 17.07, 40, 19.75, 51, 24.37 }, nd = { "MXW_m13906_m2096", "MXWT_L5_01", "MXWT_VL5_01", "MXWT_L5_02", "MXWT_L5_03", "MXWT_L5_04", "MXWT_L5_05", "MXWT_L5_06", "MXWT_L5_07", "MXWT_L5_08", "MXWT_L5_09", "MXWT_L5_10", "MXWT_L5_11", "MXWT_L5_12", "MXWT_L5_13", "MXWT_L5_14", "MXWT_L5_15", "MXWT_VL5_02", "MXWT_VL5_03", "MXWT_L5_16", "MXWT_L5_17", "MXWT_J04", "MXWT_L5_19", "MXWT_L5_20", "MXWT_VL5_04", "MXWT_L5_21", "MXWT_VL5_05", "MXWT_L5_22", "MXWT_L5_23", "MXWT_L5_24", "MXWT_L5_25", "MXWT_VL5_06", "MXWT_VL5_07", "MXWT_VL5_08", "MXWT_L5_26", "MXWT_J20", "MXWT_L5_28", "MXWT_L5_29", "MXWT_L5_30", "MXWT_J17", "MXWT_L5_32", "MXWT_VL5_09", "MXWT_VL5_10", "MXWT_VL5_11", "MXWT_L5_33", "MXWT_L5_34", "MXWT_L5_35", "MXWT_VL5_12", "MXWT_VL5_13", "MXWT_L5_36", "MXWT_J03", "MXWT_L5_38", "MXWT_VL5_14", "MXWT_VL5_15", "MXWT_VL5_16", "MXWT_L5_39", "MXWT_L5_40", "MXWT_L5_41", "MXWT_L5_42", "MXWT_L5_43", "MXWT_L5_44", "MXWT_L5_45", "MXWT_L5_46", "MXWT_L5_47", "MXWT_L5_48", "MXWT_L5_49", "MXWT_L5_50", "MXWT_L5_51", "MXWT_L5_52", "MXWT_VL5_17", "MXWT_L5_53", "MXWT_VL5_18", "MXWT_VL5_19", "MXWT_L5_54", "MXW_m14980_m1504" }, p = { -13906, 0, -2096, -13941.23, 0, -2096, -13966, 0, -2096, -13976.47, 0.14, -2096, -14011.7, 1.31, -2096, -14016, 1.46, -2096.02, -14020.3, 1.6, -2096.09, -14058.24, 2.88, -2096.86, -14096.19, 4.16, -2097.64, -14134.14, 5.43, -2098.42, -14152.76, 6.06, -2098.28, -14171.34, 6.69, -2097.09, -14189.83, 7.31, -2094.87, -14208.16, 7.94, -2091.61, -14226.29, 8.57, -2087.33, -14244.14, 9.19, -2082.04, -14261.67, 9.82, -2075.76, -14267.23, 9.95, -2073.41, -14272.8, 10, -2071.05, -14278.82, 10, -2068.5, -14299.58, 10, -2059.02, -14305.55, 10, -2056.12, -14317.36, 10, -2050.4, -14334.7, 10, -2040.94, -14343.15, 10.06, -2035.81, -14351.59, 10.35, -2030.69, -14360.95, 10.97, -2024.38, -14367.97, 11.57, -2019.65, -14383.82, 12.94, -2007.85, -14399.09, 14.32, -1995.32, -14413.76, 15.7, -1982.09, -14420.31, 16.31, -1975.89, -14426.87, 16.74, -1969.69, -14433.43, 16.96, -1963.49, -14439.98, 17, -1957.29, -14456.3, 17, -1941.85, -14466.21, 17, -1932.48, -14477.42, 17, -1921.47, -14488.21, 17, -1910.05, -14499.88, 17, -1896.62, -14508.48, 17, -1886.04, -14516.1, 17, -1876.3, -14521.31, 17.09, -1869.62, -14526.53, 17.36, -1862.95, -14531.74, 17.77, -1856.28, -14555, 19.68, -1826.53, -14578.27, 21.59, -1796.77, -14583.86, 21.9, -1789.62, -14589.46, 22, -1782.46, -14601.53, 22, -1767.02, -14611.63, 22, -1754.1, -14624.79, 22, -1737.27, -14633.81, 22, -1725.74, -14638.56, 21.93, -1719.66, -14643.31, 21.7, -1713.59, -14648.06, 21.33, -1707.51, -14671.32, 18.98, -1677.76, -14694.58, 16.62, -1648, -14704.49, 15.64, -1635.8, -14714.85, 14.66, -1623.99, -14725.64, 13.68, -1612.57, -14736.86, 12.69, -1601.56, -14765.54, 10.23, -1574.42, -14794.23, 7.76, -1547.29, -14809.58, 6.52, -1534.51, -14826.41, 5.27, -1523.76, -14844.47, 4.02, -1515.22, -14863.45, 2.78, -1509.02, -14883.07, 1.53, -1505.26, -14895.04, 0.78, -1504.5, -14903, 0.36, -1504, -14911.5, 0.09, -1504, -14920, 0, -1504, -14941.5, 0, -1504, -14980, 0, -1504 } },
		{ n = "TL6", w = 36, l = 2, sp = 45, tr = true, lab = "Mill Street", t0 = 26, t1 = 18, s0 = true, s1 = true, j = { 16, 27.96, 31, 12.89, 38, 16.58, 48, 22.77 }, nd = { "MXW_m13906_m1800", "MXWT_L6_01", "MXWT_L6_02", "MXWT_VL6_01", "MXWT_VL6_02", "MXWT_L6_03", "MXWT_L6_04", "MXWT_L6_05", "MXWT_L6_06", "MXWT_VL6_03", "MXWT_VL6_04", "MXWT_L6_07", "MXWT_VL6_05", "MXWT_VL6_06", "MXWT_L6_08", "MXWT_J06", "MXWT_L6_10", "MXWT_L6_11", "MXWT_VL6_07", "MXWT_L6_12", "MXWT_VL6_08", "MXWT_L6_13", "MXWT_L6_14", "MXWT_L6_15", "MXWT_L6_16", "MXWT_VL6_09", "MXWT_VL6_10", "MXWT_L6_17", "MXWT_VL6_11", "MXWT_L6_18", "MXWT_J19", "MXWT_L6_20", "MXWT_VL6_12", "MXWT_L6_21", "MXWT_L6_22", "MXWT_VL6_13", "MXWT_L6_23", "MXWT_J22", "MXWT_L6_25", "MXWT_VL6_14", "MXWT_VL6_15", "MXWT_VL6_16", "MXWT_VL6_17", "MXWT_L6_26", "MXWT_VL6_18", "MXWT_L6_27", "MXWT_L6_28", "MXWT_J05", "MXWT_L6_30", "MXWT_VL6_19", "MXWT_L6_31", "MXWT_L6_32", "MXWT_L6_33", "MXWT_L6_34", "MXWT_L6_35", "MXWT_L6_36", "MXWT_L6_37", "MXWT_L6_38", "MXWT_L6_39", "MXWT_L6_40", "MXWT_L6_41", "MXWT_L6_42", "MXWT_L6_43", "MXWT_L6_44", "MXWT_L6_45", "MXWT_L6_46", "MXWT_L6_47", "MXWT_L6_48", "MXWT_L6_49", "MXWT_L6_50", "MXWT_VL6_20", "MXWT_VL6_21", "MXWT_L6_51", "MXW_m14980_m1208" }, p = { -13906, 0, -1800, -13937.69, 0, -1800, -13969.38, 0, -1800, -13979.94, 0.14, -1800, -13990.5, 0.56, -1800, -14001.06, 1.25, -1800, -14015.99, 2.34, -1799.73, -14030.9, 3.43, -1798.94, -14062.28, 5.72, -1796.7, -14078.89, 6.94, -1795.52, -14086.27, 7.41, -1794.99, -14093.65, 7.74, -1794.47, -14100.83, 7.94, -1793.96, -14108, 8, -1793.45, -14125.03, 8, -1792.24, -14143.87, 8, -1790.42, -14162.08, 8, -1787.77, -14180.4, 8, -1784.2, -14189.46, 8.11, -1781.96, -14198.52, 8.44, -1779.73, -14205.64, 8.85, -1777.61, -14216.41, 9.58, -1774.39, -14234.01, 10.8, -1768.18, -14251.29, 12.02, -1761.13, -14268.2, 13.24, -1753.24, -14287.6, 14.65, -1743.61, -14293.28, 15.01, -1740.79, -14298.96, 15.28, -1737.97, -14307.48, 15.48, -1733.5, -14315.99, 15.5, -1729.03, -14333.38, 15.5, -1718.8, -14348.74, 15.5, -1708.84, -14355, 15.5, -1704.36, -14364.39, 15.66, -1697.64, -14379.51, 16.11, -1685.74, -14385.92, 16.2, -1680.2, -14394.07, 16.2, -1673.16, -14405.36, 16.2, -1662.94, -14426.55, 16.2, -1643.76, -14432.63, 16.28, -1638.26, -14438.71, 16.54, -1632.75, -14444.79, 16.96, -1627.25, -14453.63, 17.62, -1619.25, -14459.02, 17.87, -1614.37, -14466.34, 18, -1607.45, -14472, 18, -1602.11, -14484.44, 18, -1589.31, -14491.35, 18, -1581.58, -14496.33, 18, -1576, -14514.87, 18, -1554.32, -14521.12, 17.88, -1547.01, -14545.92, 16.62, -1518.03, -14570.71, 15.34, -1489.05, -14595.5, 14.06, -1460.07, -14620.29, 12.79, -1431.09, -14645.08, 11.51, -1402.11, -14669.87, 10.23, -1373.13, -14694.66, 8.95, -1344.15, -14706.55, 8.35, -1330.83, -14719, 7.75, -1318.04, -14731.97, 7.15, -1305.78, -14762.63, 5.76, -1278.03, -14793.29, 4.38, -1250.28, -14806.61, 3.8, -1239.44, -14820.99, 3.23, -1230.06, -14836.28, 2.65, -1222.23, -14852.31, 2.07, -1216.06, -14868.89, 1.5, -1211.6, -14885.85, 0.92, -1208.9, -14903, 0.35, -1208, -14911.5, 0.09, -1208, -14920, 0, -1208, -14941.5, 0, -1208, -14980, 0, -1208 } },
		{ n = "TL7", w = 36, l = 2, sp = 45, lab = "Cooper Street", t0 = 26, t1 = 18, s0 = true, s1 = true, j = { 23, 13.44, 30, 20.2 }, nd = { "MXW_m13906_m1504", "MXWT_L7_01", "MXWT_L7_02", "MXWT_VL7_01", "MXWT_VL7_02", "MXWT_L7_03", "MXWT_L7_04", "MXWT_L7_05", "MXWT_L7_06", "MXWT_L7_07", "MXWT_L7_08", "MXWT_L7_09", "MXWT_L7_10", "MXWT_L7_11", "MXWT_L7_12", "MXWT_L7_13", "MXWT_L7_14", "MXWT_VL7_03", "MXWT_L7_15", "MXWT_VL7_04", "MXWT_L7_16", "MXWT_L7_17", "MXWT_J21", "MXWT_L7_19", "MXWT_L7_20", "MXWT_L7_21", "MXWT_VL7_05", "MXWT_L7_22", "MXWT_L7_23", "MXWT_J07", "MXWT_L7_25", "MXWT_L7_26", "MXWT_L7_27", "MXWT_VL7_06", "MXWT_L7_28", "MXWT_L7_29", "MXWT_L7_30", "MXWT_L7_31", "MXWT_L7_32", "MXWT_L7_33", "MXWT_L7_34", "MXWT_L7_35", "MXWT_L7_36", "MXWT_L7_37", "MXWT_L7_38", "MXWT_L7_39", "MXWT_L7_40", "MXWT_L7_41", "MXWT_L7_42", "MXWT_L7_43", "MXWT_L7_44", "MXWT_L7_45", "MXWT_L7_46", "MXWT_L7_47", "MXWT_L7_48", "MXWT_L7_49", "MXWT_L7_50", "MXWT_L7_51", "MXWT_L7_52", "MXWT_L7_53", "MXWT_VL7_07", "MXWT_VL7_08", "MXWT_L7_54", "MXW_m14980_m912" }, p = { -13906, 0, -1504, -13936.54, 0, -1504, -13967.09, 0, -1504, -13978, 0.15, -1504, -13988.9, 0.59, -1504, -13997.63, 1.07, -1504, -14015.98, 2.07, -1504.4, -14034.3, 3.07, -1505.6, -14070.13, 5.03, -1508.74, -14105.95, 6.99, -1511.88, -14141.78, 8.96, -1515.02, -14160.35, 9.97, -1516.08, -14178.95, 10.98, -1516, -14197.51, 12, -1514.78, -14215.97, 13.01, -1512.42, -14234.24, 14.03, -1508.94, -14252.27, 15.04, -1504.35, -14262.11, 15.61, -1501.2, -14269.98, 15.97, -1498.67, -14278.65, 16.18, -1495.29, -14287.31, 16.2, -1491.91, -14302.84, 16.2, -1485.3, -14306.54, 16.2, -1483.62, -14319.93, 16.2, -1477.55, -14336.64, 16.2, -1469.02, -14352.93, 15.99, -1459.71, -14362.86, 15.83, -1453.41, -14368.78, 15.8, -1449.66, -14384.14, 15.8, -1438.88, -14396.37, 15.8, -1429.41, -14398.98, 15.8, -1427.4, -14413.27, 15.8, -1415.23, -14426.97, 15.8, -1402.42, -14433.35, 15.7, -1396.17, -14449.59, 15.19, -1380.28, -14472.2, 14.49, -1358.14, -14484.43, 14.1, -1345.65, -14496.12, 13.71, -1332.67, -14507.27, 13.32, -1319.22, -14517.85, 12.93, -1305.31, -14539.98, 12.09, -1274.93, -14562.1, 11.25, -1244.54, -14584.23, 10.41, -1214.16, -14606.36, 9.57, -1183.78, -14628.48, 8.73, -1153.4, -14650.61, 7.89, -1123.01, -14672.74, 7.05, -1092.63, -14694.86, 6.21, -1062.25, -14705.44, 5.82, -1048.34, -14716.59, 5.43, -1034.88, -14728.29, 5.04, -1021.9, -14740.52, 4.65, -1009.42, -14767.75, 3.8, -982.75, -14794.99, 2.95, -956.08, -14810.09, 2.5, -943.09, -14826.75, 2.06, -932.15, -14844.67, 1.61, -923.44, -14863.57, 1.17, -917.12, -14883.12, 0.72, -913.29, -14903, 0.28, -912, -14911.07, 0.1, -912, -14920, 0, -912, -14941.5, 0, -912, -14980, 0, -912 } },
		{ n = "TL4", w = 36, l = 2, sp = 45, lab = "Rigging Row", t0 = 8.75, t1 = 18, low = true, s1 = true, j = { 1, 20.75, 20, 20.04, 32, 27.46 }, nd = { "MXWT_J10", "MXWT_L4_01", "MXWT_L4_02", "MXWT_VL4_01", "MXWT_L4_03", "MXWT_VL4_02", "MXWT_L4_04", "MXWT_L4_05", "MXWT_L4_06", "MXWT_L4_07", "MXWT_L4_08", "MXWT_L4_09", "MXWT_L4_10", "MXWT_L4_11", "MXWT_VL4_03", "MXWT_L4_12", "MXWT_VL4_04", "MXWT_VL4_05", "MXWT_L4_13", "MXWT_J18", "MXWT_L4_15", "MXWT_L4_16", "MXWT_VL4_06", "MXWT_L4_17", "MXWT_L4_18", "MXWT_L4_19", "MXWT_L4_20", "MXWT_L4_21", "MXWT_VL4_07", "MXWT_L4_22", "MXWT_L4_23", "MXWT_J08", "MXWT_L4_25", "MXWT_L4_26", "MXWT_VL4_08", "MXWT_L4_27", "MXWT_VL4_09", "MXWT_L4_28", "MXWT_L4_29", "MXWT_L4_30", "MXWT_L4_31", "MXWT_L4_32", "MXWT_L4_33", "MXWT_L4_34", "MXWT_L4_35", "MXWT_VL4_10", "MXWT_VL4_11", "MXWT_L4_36", "MXWT_L4_37", "MXW_m14980_m1800" }, p = { -14411.5, 2.5, -2230.24, -14427.75, 2.5, -2230.39, -14439.57, 2.5, -2230.14, -14447.43, 2.5, -2229.15, -14458.19, 2.65, -2227.8, -14467.55, 3.02, -2225.61, -14476.46, 3.49, -2223.53, -14494.19, 4.45, -2217.38, -14511.18, 5.41, -2209.42, -14520.6, 5.96, -2204.39, -14537, 6.93, -2194.83, -14552.66, 7.9, -2184.08, -14567.47, 8.87, -2172.21, -14581.36, 9.84, -2159.27, -14589.82, 10.48, -2150.13, -14594.26, 10.76, -2145.33, -14598.8, 10.94, -2140.05, -14603.33, 11, -2134.77, -14615.51, 11, -2120.6, -14620.19, 11, -2114.93, -14626.08, 11, -2107.79, -14636.14, 11, -2094.58, -14640.19, 11.06, -2088.79, -14645.66, 11.22, -2080.97, -14654.64, 11.51, -2067, -14670.26, 12.02, -2041.63, -14685.87, 12.53, -2016.26, -14701.48, 13.05, -1990.88, -14713.48, 13.44, -1971.37, -14717.09, 13.5, -1965.51, -14732.71, 13.5, -1940.13, -14736.75, 13.5, -1933.56, -14748.32, 13.5, -1914.76, -14757.3, 13.5, -1900.79, -14762.06, 13.41, -1893.99, -14766.83, 13.16, -1887.19, -14771.85, 12.72, -1880.58, -14776.88, 12.13, -1873.97, -14787.45, 10.83, -1861.16, -14806.59, 8.53, -1838.88, -14820.31, 7.03, -1825.45, -14836.13, 5.53, -1814.57, -14853.57, 4.03, -1806.56, -14872.14, 2.53, -1801.65, -14891.26, 1.03, -1800, -14901.12, 0.45, -1800, -14910.98, 0.1, -1800, -14920.84, 0, -1800, -14950.42, 0, -1800, -14980, 0, -1800 } },
		{ n = "TL8", w = 36, l = 2, sp = 45, lab = "Wharf Street", t0 = 9.5, t1 = 18, low = true, s1 = true, j = { 1, 19, 16, 15.53, 27, 32.43 }, nd = { "MXWT_J11", "MXWT_L8_39", "MXWT_L8_38", "MXWT_VL8_03", "MXWT_VL8_02", "MXWT_L8_37", "MXWT_L8_36", "MXWT_L8_35", "MXWT_L8_34", "MXWT_L8_33", "MXWT_L8_32", "MXWT_L8_31", "MXWT_VL8_01", "MXWT_L8_30", "MXWT_L8_29", "MXWT_J24", "MXWT_L8_27", "MXWT_L8_26", "MXWT_L8_25", "MXWT_L8_24", "MXWT_L8_23", "MXWT_L8_22", "MXWT_L8_21", "MXWT_L8_20", "MXWT_L8_19", "MXWT_L8_18", "MXWT_J09", "MXWT_L8_16", "MXWT_L8_15", "MXWT_L8_14", "MXWT_L8_13", "MXWT_L8_12", "MXWT_L8_11", "MXWT_L8_10", "MXWT_L8_09", "MXWT_L8_08", "MXWT_L8_07", "MXWT_L8_06", "MXWT_L8_05", "MXWT_L8_04", "MXWT_L8_03", "MXWT_L8_02", "MXWT_L8_01", "MXW_m13369_m1208" }, p = { -14015.36, 0, -677.52, -13998.16, 0, -676.19, -13986.2, 0, -675.57, -13979.43, 0, -675.84, -13973.04, -0.05, -676.09, -13966.65, -0.19, -676.35, -13947.25, -0.62, -678.9, -13928.17, -1.05, -683.21, -13909.56, -1.49, -689.23, -13891.57, -1.92, -696.93, -13879.52, -2.22, -702.74, -13862, -2.66, -711.95, -13852.7, -2.9, -717.66, -13845.13, -3, -722.31, -13829.01, -3, -733.8, -13818.27, -3, -742.6, -13813.7, -3, -746.34, -13799.27, -3, -759.89, -13785.79, -3.2, -774.39, -13770.73, -3.47, -791.72, -13755.67, -3.73, -809.06, -13744.13, -3.94, -822.93, -13733.19, -4.15, -837.3, -13722.88, -4.36, -852.12, -13713.22, -4.57, -867.36, -13692.86, -5, -901.06, -13672.65, -5, -934.53, -13652.15, -5, -968.46, -13631.79, -4.46, -1002.16, -13611.43, -3.87, -1035.86, -13591.08, -3.28, -1069.56, -13581.41, -3, -1084.81, -13571.1, -2.73, -1099.63, -13560.16, -2.46, -1113.99, -13548.62, -2.19, -1127.87, -13530.04, -1.77, -1149.25, -13511.47, -1.35, -1170.63, -13498.14, -1.07, -1183.55, -13482.82, -0.79, -1194.01, -13465.93, -0.51, -1201.7, -13447.99, -0.23, -1206.41, -13429.5, 0, -1208, -13399.25, 0, -1208, -13369, 0, -1208 } },
		{ n = "TL9", w = 36, l = 2, sp = 45, tr = true, lab = "Quay Street", t0 = 10, t1 = 18, low = true, s1 = true, j = { 1, 14.25, 12, 15.19, 21, 21.64, 34, 13.7, 39, 20.61 }, nd = { "MXWT_J12", "MXWT_L9_46", "MXWT_VL9_08", "MXWT_VL9_07", "MXWT_L9_45", "MXWT_L9_44", "MXWT_L9_43", "MXWT_L9_42", "MXWT_L9_41", "MXWT_L9_40", "MXWT_VL9_06", "MXWT_J23", "MXWT_L9_38", "MXWT_VL9_05", "MXWT_VL9_04", "MXWT_L9_37", "MXWT_L9_36", "MXWT_L9_35", "MXWT_VL9_03", "MXWT_L9_34", "MXWT_J13", "MXWT_L9_32", "MXWT_VL9_02", "MXWT_L9_31", "MXWT_L9_30", "MXWT_L9_29", "MXWT_L9_28", "MXWT_L9_27", "MXWT_L9_26", "MXWT_L9_25", "MXWT_L9_24", "MXWT_L9_23", "MXWT_L9_22", "MXWT_J26", "MXWT_L9_20", "MXWT_L9_19", "MXWT_VL9_01", "MXWT_L9_18", "MXWT_J14", "MXWT_L9_16", "MXWT_L9_15", "MXWT_L9_14", "MXWT_L9_13", "MXWT_L9_12", "MXWT_L9_11", "MXWT_L9_10", "MXWT_L9_09", "MXWT_L9_08", "MXWT_L9_07", "MXWT_L9_06", "MXWT_L9_05", "MXWT_L9_04", "MXWT_L9_03", "MXWT_L9_02", "MXWT_L9_01", "MXW_m12831_m912" }, p = { -13908.86, 0, -422.69, -13885.55, 0, -437.41, -13878.42, 0, -441.91, -13872.31, -0.07, -445.77, -13850.07, -0.54, -459.81, -13814.59, -1.3, -482.21, -13802.06, -1.57, -490.44, -13789.83, -1.84, -499.1, -13777.92, -2.11, -508.2, -13744.58, -2.88, -534.63, -13736.48, -3, -541.05, -13716.1, -3, -557.2, -13711.24, -3, -561.05, -13695.72, -3, -573.35, -13690.26, -3.06, -577.68, -13677.9, -3.34, -587.48, -13644.56, -4.08, -613.91, -13611.21, -4.82, -640.33, -13583.33, -5.44, -662.43, -13577.87, -5.5, -666.76, -13545.81, -5.5, -692.17, -13528.5, -5.5, -705.89, -13517.6, -5.5, -714.53, -13511.19, -5.44, -719.61, -13499.28, -5.3, -728.71, -13487.05, -5.15, -737.38, -13474.52, -5.01, -745.6, -13440.03, -4.61, -767.38, -13405.54, -4.22, -789.15, -13371.05, -3.83, -810.93, -13355.53, -3.66, -820.27, -13339.61, -3.5, -828.93, -13323.34, -3.5, -836.9, -13313.2, -3.5, -841.33, -13306.73, -3.5, -844.16, -13289.83, -3.5, -850.69, -13281.32, -3.5, -853.77, -13268.65, -3.5, -858.36, -13247.47, -3.5, -866.03, -13210.17, -3.5, -879.54, -13193.47, -3.33, -885.19, -13176.55, -3.13, -890.14, -13159.44, -2.93, -894.37, -13142.16, -2.73, -897.88, -13124.75, -2.54, -900.67, -13107.24, -2.34, -902.71, -13089.66, -2.14, -904.03, -13055.31, -1.75, -905.87, -13020.95, -1.37, -907.71, -12986.59, -0.98, -909.56, -12952.24, -0.6, -911.4, -12941, -0.47, -911.85, -12929.75, -0.34, -912, -12896.83, 0, -912, -12863.92, 0, -912, -12831, 0, -912 } },
		{ n = "TL10", w = 36, l = 2, sp = 45, lab = "Net Street", t0 = 18, t1 = -18, s0 = true, j = { 30, 36, 14, 15.98 }, nd = { "MXW_m12831_m616", "MXWT_L10_01", "MXWT_L10_02", "MXWT_L10_03", "MXWT_L10_04", "MXWT_L10_05", "MXWT_L10_06", "MXWT_L10_07", "MXWT_L10_08", "MXWT_L10_09", "MXWT_L10_10", "MXWT_VL10_01", "MXWT_L10_11", "MXWT_J25", "MXWT_L10_13", "MXWT_L10_14", "MXWT_L10_15", "MXWT_L10_16", "MXWT_L10_17", "MXWT_L10_18", "MXWT_L10_19", "MXWT_L10_20", "MXWT_L10_21", "MXWT_L10_22", "MXWT_L10_23", "MXWT_L10_24", "MXWT_L10_25", "MXWT_VL10_02", "MXWT_L10_26", "MXW_m13369_m320" }, p = { -12831, 0, -616, -12860.66, 0, -616, -12890.32, 0, -616, -12919.98, -0.17, -616, -12933.96, -0.25, -615.62, -12947.89, -0.33, -614.5, -12961.74, -0.42, -612.62, -13003.7, -0.67, -605.8, -13045.65, -0.92, -598.97, -13087.6, -1.18, -592.14, -13129.56, -1.43, -585.31, -13139.64, -1.49, -583.31, -13147.17, -1.5, -581.82, -13167.11, -1.5, -576.21, -13181.45, -1.5, -571.24, -13197.96, -1.5, -564.2, -13213.95, -1.41, -556.04, -13245.96, -1.2, -538.27, -13277.97, -1, -520.51, -13309.98, -0.8, -502.75, -13324.52, -0.7, -493.17, -13337.44, -0.6, -481.5, -13348.45, -0.51, -468, -13357.28, -0.41, -453, -13363.74, -0.31, -436.83, -13367.68, -0.22, -419.86, -13369, -0.12, -402.5, -13369, -0.01, -382.22, -13369, 0, -361.25, -13369, 0, -320 } },
		{ n = "TC1a", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 10.5, t1 = 18, low = true, s1 = true, j = { 1, 15.25 }, nd = { "MXWT_J08", "MXWT_C1_10", "MXWT_VC1_05", "MXWT_VC1_04", "MXWT_VC1_03", "MXWT_C1_09", "MXWT_C1_08", "MXWT_C1_07", "MXWT_C1_06", "MXWT_C1_05", "MXWT_C1_04", "MXWT_C1_03", "MXWT_C1_02", "MXWT_VC1_02", "MXWT_VC1_01", "MXWT_C1_01", "MXW_m14980_m2096" }, p = { -14736.75, 13.5, -1933.56, -14747.67, 13.5, -1949.22, -14757.34, 13.5, -1963.09, -14762.44, 13.4, -1970.4, -14767.53, 13.1, -1977.71, -14772.63, 12.61, -1985.02, -14797.58, 9.62, -2020.82, -14822.54, 6.62, -2056.62, -14833.99, 5.41, -2070.08, -14847.81, 4.2, -2081.1, -14863.48, 2.99, -2089.27, -14880.42, 1.78, -2094.3, -14898.01, 0.6, -2096, -14909, 0.15, -2096, -14920, 0, -2096, -14939.01, 0, -2096, -14980, 0, -2096 } },
		{ n = "TC1b1", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 10.5, low = true, j = { 1, 15.25 }, nd = { "MXWT_J08", "MXWT_C1_12", "MXWT_VC1_06", "MXWT_VC1_07", "MXWT_VC1_08", "MXWT_C1_13", "MXWT_M01" }, p = { -14736.75, 13.5, -1933.56, -14722.71, 13.5, -1913.43, -14716.16, 13.5, -1904.03, -14710.02, 13.64, -1895.23, -14703.89, 14.08, -1886.43, -14697.75, 14.78, -1877.63, -14675.29, 17.61, -1845.41 } },
		{ n = "TC1b2", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 12, low = true, j = { 1, 10.75 }, nd = { "MXWT_J03", "MXWT_C1_16", "MXWT_VC1_11", "MXWT_VC1_10", "MXWT_VC1_09", "MXWT_C1_15", "MXWT_C1_14", "MXWT_M01" }, p = { -14611.63, 22, -1754.1, -14622.88, 22, -1770.24, -14632.22, 22, -1783.63, -14637.43, 21.9, -1791.1, -14642.63, 21.59, -1798.56, -14647.84, 21.07, -1806.03, -14661.57, 19.34, -1825.72, -14675.29, 17.61, -1845.41 } },
		{ n = "TC1c1", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 12, low = true, j = { 1, 10.75 }, nd = { "MXWT_J03", "MXWT_C1_18", "MXWT_VC1_12", "MXWT_VC1_13", "MXWT_VC1_14", "MXWT_C1_19", "MXWT_M02" }, p = { -14611.63, 22, -1754.1, -14597.92, 22, -1734.44, -14591.04, 22, -1724.57, -14587.4, 21.95, -1719.34, -14583.75, 21.8, -1714.12, -14572.97, 21.2, -1698.64, -14551.49, 20, -1667.84 } },
		{ n = "TC1c2", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 12.75, low = true, j = { 1, 8 }, nd = { "MXWT_J05", "MXWT_C1_22", "MXWT_VC1_17", "MXWT_VC1_16", "MXWT_VC1_15", "MXWT_C1_21", "MXWT_C1_20", "MXWT_M02" }, p = { -14491.35, 18, -1581.58, -14503.22, 18, -1598.6, -14511.94, 18, -1611.11, -14515.58, 18.05, -1616.34, -14519.23, 18.2, -1621.56, -14523.05, 18.42, -1627.05, -14548.01, 19.81, -1662.84, -14551.49, 20, -1667.84 } },
		{ n = "TC1d1", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 13, low = true, j = { 1, 8.5 }, nd = { "MXWT_J05", "MXWT_C1_24", "MXWT_C1_25", "MXWT_C1_26", "MXWT_M03" }, p = { -14491.35, 18, -1581.58, -14473.14, 18, -1555.45, -14468.77, 18, -1548.96, -14464.61, 17.92, -1542.33, -14444.43, 17.02, -1508.94 } },
		{ n = "TC1d2", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 14.25, low = true, j = { 1, 4.25 }, nd = { "MXWT_J07", "MXWT_C1_29", "MXWT_VC1_18", "MXWT_C1_28", "MXWT_C1_27", "MXWT_M03" }, p = { -14396.37, 15.8, -1429.41, -14407.87, 15.8, -1448.46, -14414.98, 15.8, -1460.22, -14419.76, 15.91, -1468.12, -14432.09, 16.46, -1488.53, -14444.43, 17.02, -1508.94 } },
		{ n = "TC1e", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 14.75, low = true, j = { 1, 4.75, 47, 18, 31, 30.71, 43, 27.62 }, wd = { 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 44, 52 }, lg = { 352.08, 452.08 }, nd = { "MXWT_J07", "MXWT_C1_31", "MXWT_VC1_19", "MXWT_C1_32", "MXWT_C1_33", "MXWT_C1_34", "MXWT_M04", "MXWT_C1_35", "MXWT_C1_36", "MXWT_C1_37", "MXWT_C1_38", "MXWT_C1_39", "MXWT_VC1_20", "MXWT_C1_40", "MXWT_C1_42", "MXWT_C1_43", "MXWT_VC1_21", "MXWT_VC1_22", "MXWT_VC1_23", "MXWT_C1_44", "MXWT_C1_45", "MXWT_C1_46", "MXWT_C1_47", "MXWT_C1_48", "MXWT_C1_49", "MXWT_C1_50", "MXWT_VC1_24", "MXWT_VC1_25", "MXWT_VC1_26", "MXWT_C1_51", "MXWT_J11", "MXWT_C1_53", "MXWT_VC1_27", "MXWT_C1_54", "MXWT_C1_55", "MXWT_C1_57", "MXWT_C1_58", "MXWT_C1_59", "MXWT_C1_60", "MXWT_C1_61", "MXWT_C1_62", "MXWT_C1_63", "MXWT_J12", "MXWT_C1_65", "MXWT_C1_66", "MXWT_C1_67", "MXW_m13906_m320" }, p = { -14396.37, 15.8, -1429.41, -14374.91, 15.8, -1393.91, -14369.56, 15.93, -1385.05, -14352.48, 16.79, -1356.8, -14330.05, 17.91, -1319.69, -14307.63, 19.03, -1282.59, -14288.56, 19.98, -1251.05, -14285.2, 20.15, -1245.48, -14262.77, 21.27, -1208.37, -14240.35, 22.4, -1171.27, -14217.92, 23.52, -1134.16, -14210.28, 23.92, -1120.54, -14206.73, 24, -1113.12, -14203.54, 24, -1106.44, -14174.07, 24, -1039.27, -14168.73, 24, -1027.09, -14164.35, 23.9, -1017.11, -14159.98, 23.51, -1007.14, -14155.6, 22.82, -997.16, -14151.32, 22, -987.41, -14133.91, 18.67, -947.74, -14116.5, 15.34, -908.06, -14099.1, 12.01, -868.38, -14081.69, 8.68, -828.71, -14064.28, 5.36, -789.03, -14046.87, 2.03, -749.35, -14042.45, 1.18, -739.29, -14038.12, 0.5, -729.42, -14033.79, 0.11, -719.55, -14029.46, 0, -709.68, -14015.36, 0, -677.52, -14012.06, 0, -670, -14000.61, 0, -643.9, -13994.65, 0, -630.32, -13977.24, 0, -590.65, -13974.37, 0, -584.34, -13959.28, 0, -552.48, -13944.19, 0, -520.63, -13929.1, 0, -488.77, -13922.12, 0, -472.51, -13916.36, 0, -455.79, -13911.85, 0, -438.69, -13908.86, 0, -422.69, -13906.65, 0, -403.71, -13906, 0, -386.04, -13906, 0, -353.02, -13906, 0, -320 } },
		{ n = "TC2Na", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 14.75, t1 = 18, low = true, s1 = true, j = { 1, 3.25, 14, 33.24 }, nd = { "MXWT_J04", "MXWT_C2N_13", "MXWT_VC2N_10", "MXWT_C2N_12", "MXWT_VC2N_09", "MXWT_VC2N_08", "MXWT_C2N_11", "MXWT_C2N_10", "MXWT_VC2N_07", "MXWT_VC2N_06", "MXWT_VC2N_05", "MXWT_VC2N_04", "MXWT_C2N_09", "MXWT_J10", "MXWT_C2N_07", "MXWT_C2N_06", "MXWT_VC2N_03", "MXWT_C2N_05", "MXWT_VC2N_02", "MXWT_C2N_04", "MXWT_C2N_03", "MXWT_VC2N_01", "MXWT_C2N_02", "MXWT_C2N_01", "MXW_m14443_m2392" }, p = { -14305.55, 10, -2056.12, -14317.38, 10, -2075.56, -14324.26, 10, -2086.87, -14330.43, 9.82, -2097.01, -14335.31, 9.44, -2105.02, -14340.18, 8.83, -2113.04, -14352.14, 7.07, -2132.69, -14373.85, 3.87, -2168.36, -14378.16, 3.27, -2175.45, -14382.48, 2.84, -2182.54, -14386.79, 2.59, -2189.63, -14391.1, 2.5, -2196.72, -14395.56, 2.5, -2204.04, -14411.5, 2.5, -2230.24, -14417.27, 2.5, -2239.71, -14426.38, 2.5, -2256.72, -14429.69, 2.5, -2264.93, -14433.59, 2.36, -2274.62, -14436.5, 1.94, -2285.01, -14438.8, 1.48, -2293.2, -14441.95, 0.47, -2312.23, -14442.48, 0.12, -2321.86, -14443, 0, -2331.5, -14443, 0, -2361.75, -14443, 0, -2392 } },
		{ n = "TC2Nb1", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 15.25, low = true, j = { 1, 3.25 }, nd = { "MXWT_J04", "MXWT_C2N_15", "MXWT_C2N_16", "MXWT_C2N_17", "MXWT_M05" }, p = { -14305.55, 10, -2056.12, -14287.02, 10, -2025.66, -14265.31, 9.66, -1989.99, -14243.6, 9.31, -1954.31, -14224.71, 9, -1923.27 } },
		{ n = "TC2Nb2", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 10, low = true, j = { 1, 15.25 }, nd = { "MXWT_J06", "MXWT_C2N_21", "MXWT_VC2N_11", "MXWT_C2N_20", "MXWT_C2N_19", "MXWT_C2N_18", "MXWT_M05" }, p = { -14143.87, 8, -1790.42, -14156.77, 8, -1811.61, -14164.35, 8.01, -1824.07, -14178.47, 8.25, -1847.29, -14200.18, 8.6, -1882.96, -14221.89, 8.95, -1918.64, -14224.71, 9, -1923.27 } },
		{ n = "TC2Nc1", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 10.5, low = true, j = { 1, 16.75 }, nd = { "MXWT_J06", "MXWT_C2N_23", "MXWT_VC2N_12", "MXWT_VC2N_13", "MXWT_C2N_24", "MXWT_C2N_25", "MXWT_C2N_26", "MXWT_C2N_27", "MXWT_M06" }, p = { -14143.87, 8, -1790.42, -14135.06, 8, -1775.94, -14125.16, 8, -1759.67, -14118.94, 7.82, -1749.45, -14113.35, 7.5, -1740.26, -14091.64, 6.25, -1704.59, -14069.93, 5, -1668.91, -14048.22, 3.75, -1633.24, -14045.57, 3.61, -1629.19 } },
		{ n = "TC2Nc2", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 31, low = true, j = { 1, 21.75 }, nd = { "MXW_m13906_m1504", "MXWT_C2N_35", "MXWT_C2N_34", "MXWT_VC2N_14", "MXWT_C2N_33", "MXWT_C2N_32", "MXWT_C2N_31", "MXWT_C2N_30", "MXWT_C2N_29", "MXWT_C2N_28", "MXWT_M06" }, p = { -13906, 0, -1504, -13937.34, 0, -1527.22, -13955.93, 0, -1540.99, -13965.54, 0.18, -1548.11, -13980.89, 0.75, -1559.48, -13994.02, 1.25, -1569.88, -14006.45, 1.75, -1581.1, -14018.13, 2.25, -1593.1, -14029.02, 2.75, -1605.82, -14039.06, 3.25, -1619.22, -14045.57, 3.61, -1629.19 } },
		{ n = "TC2Sa", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 20.5, t1 = 18, low = true, s1 = true, j = { 1, 10 }, nd = { "MXWT_J02", "MXWT_C2S_10", "MXWT_VC2S_01", "MXWT_C2S_09", "MXWT_C2S_08", "MXWT_C2S_07", "MXWT_C2S_06", "MXWT_C2S_05", "MXWT_C2S_04", "MXWT_C2S_03", "MXWT_C2S_02", "MXWT_C2S_01", "MXW_m13906_m1504" }, p = { -13811.51, 0, -1207.96, -13826.79, 0, -1238.04, -13832.34, 0, -1248.97, -13845.72, 0, -1275.31, -13864.65, 0, -1312.59, -13883.59, 0, -1349.87, -13891.56, 0, -1367.58, -13897.83, 0, -1385.97, -13902.36, 0, -1404.86, -13905.09, 0, -1424.09, -13906, 0, -1443.5, -13906, 0, -1473.75, -13906, 0, -1504 } },
		{ n = "TC2Sb1", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 20.5, low = true, j = { 1, 10 }, nd = { "MXWT_J02", "MXWT_C2S_12", "MXWT_C2S_13", "MXWT_VC2S_02", "MXWT_C2S_14", "MXWT_C2S_15", "MXWT_M07" }, p = { -13811.51, 0, -1207.96, -13798.61, 0, -1182.55, -13788.93, 0, -1163.49, -13784.64, -0.11, -1155.05, -13770, -0.88, -1126.21, -13751.07, -1.87, -1088.94, -13742.08, -2.34, -1071.24 } },
		{ n = "TC2Sb2", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 8.5, low = true, j = { 1, 22.25 }, nd = { "MXWT_J09", "MXWT_C2S_19", "MXWT_VC2S_03", "MXWT_C2S_18", "MXWT_C2S_17", "MXWT_C2S_16", "MXWT_M07" }, p = { -13672.65, -5, -934.53, -13680.12, -5, -949.24, -13688.95, -5, -966.63, -13694.27, -4.83, -977.11, -13713.2, -3.84, -1014.38, -13732.13, -2.86, -1051.66, -13742.08, -2.34, -1071.24 } },
		{ n = "TC2Sc1", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 8.5, low = true, j = { 1, 22.25 }, nd = { "MXWT_J09", "MXWT_C2S_21", "MXWT_C2S_22", "MXWT_C2S_23", "MXWT_M08" }, p = { -13672.65, -5, -934.53, -13656.41, -5, -902.56, -13637.48, -5.1, -865.28, -13617.42, -5.21, -827.4, -13609.82, -5.25, -813.04 } },
		{ n = "TC2Sc2", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 13.75, low = true, j = { 1, 6.25 }, nd = { "MXWT_J13", "MXWT_C2S_26", "MXWT_VC2S_04", "MXWT_C2S_25", "MXWT_C2S_24", "MXWT_M08" }, p = { -13545.81, -5.5, -692.17, -13557.24, -5.5, -713.76, -13563.12, -5.5, -724.87, -13577.3, -5.42, -751.64, -13597.36, -5.32, -789.52, -13609.82, -5.25, -813.04 } },
		{ n = "TC4", w = 36, l = 2, sp = 45, lab = "Pier Lane", t0 = 14.25, t1 = 18, low = true, s1 = true, j = { 1, 4.75 }, nd = { "MXWT_J14", "MXWT_C4_11", "MXWT_C4_10", "MXWT_C4_09", "MXWT_C4_08", "MXWT_C4_07", "MXWT_C4_06", "MXWT_C4_05", "MXWT_C4_04", "MXWT_C4_03", "MXWT_C4_02", "MXWT_C4_01", "MXW_m13369_m1208" }, p = { -13247.47, -3.5, -866.03, -13267.17, -3.5, -903.62, -13286.88, -2.97, -941.25, -13306.6, -2.4, -978.89, -13326.31, -1.83, -1016.52, -13346.03, -1.26, -1054.15, -13354.2, -1, -1071.76, -13360.63, -0.74, -1090.07, -13365.26, -0.48, -1108.91, -13368.06, -0.22, -1128.12, -13369, 0, -1147.5, -13369, 0, -1177.75, -13369, 0, -1208 } },
		{ n = "TC0", w = 36, l = 2, sp = 45, lab = "Tackle Street", t0 = 19.75, t1 = -18, low = true, j = { 1, 12.75, 17, 36 }, nd = { "MXWT_J15", "MXWT_C0_14", "MXWT_VC0_01", "MXWT_C0_13", "MXWT_C0_12", "MXWT_C0_11", "MXWT_C0_10", "MXWT_C0_09", "MXWT_C0_08", "MXWT_C0_07", "MXWT_C0_06", "MXWT_C0_05", "MXWT_C0_04", "MXWT_C0_03", "MXWT_C0_02", "MXWT_C0_01", "MXW_m14443_m320" }, p = { -14615.03, 0, -767.06, -14600.17, 0, -737.95, -14594.12, 0, -726.09, -14580.93, 0, -700.25, -14561.69, 0, -662.56, -14542.46, 0, -624.86, -14523.22, 0, -587.17, -14503.98, 0, -549.48, -14484.74, 0, -511.78, -14465.5, 0, -474.09, -14457.5, 0, -456.39, -14451.2, 0, -438.02, -14446.66, 0, -419.13, -14443.92, 0, -399.9, -14443, 0, -380.5, -14443, 0, -350.25, -14443, 0, -320 } },
		{ n = "TAsh", w = 24, l = 2, sp = 30, lab = "Ash Lane", t0 = 21.75, t1 = 18, low = true, s1 = true, j = { 1, 13.25 }, nd = { "MXWT_J16", "MXWT_Ash_06", "MXWT_Ash_05", "MXWT_Ash_04", "MXWT_Ash_03", "MXWT_Ash_02", "MXWT_Ash_01", "MXW_m14980_m616" }, p = { -14808.77, 0, -570.55, -14847.93, 0, -588.13, -14886.55, 0, -605.47, -14902.39, 0, -611.28, -14918.88, 0, -614.81, -14935.71, 0, -616, -14957.85, 0, -616, -14980, 0, -616 } },
		{ n = "TRopeA1", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 13.25, low = true, j = { 1, 8.75 }, nd = { "MXWT_J17", "MXWT_RopeA_01", "MXWT_VRA_01", "MXWT_VRA_02", "MXWT_VRA_03", "MXWT_RopeA_02", "MXWT_RopeA_03", "MXWT_M09" }, p = { -14499.88, 17, -1896.62, -14511.59, 17, -1917.86, -14517.26, 17, -1928.15, -14520.82, 16.93, -1934.62, -14524.38, 16.73, -1941.08, -14532.7, 16.09, -1956.18, -14553.82, 14.48, -1994.5, -14560.03, 14, -2005.78 } },
		{ n = "TRopeA2", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 13.25, low = true, j = { 1, 9.75 }, nd = { "MXWT_J18", "MXWT_RopeA_06", "MXWT_VRA_05", "MXWT_VRA_04", "MXWT_RopeA_05", "MXWT_RopeA_04", "MXWT_M09" }, p = { -14620.19, 11, -2114.93, -14609.93, 11, -2096.32, -14602.81, 11, -2083.4, -14599.43, 11.06, -2077.27, -14596.05, 11.25, -2071.13, -14574.93, 12.86, -2032.81, -14560.03, 14, -2005.78 } },
		{ n = "TRopeB1", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 15.75, low = true, j = { 1, 1 }, nd = { "MXWT_J19", "MXWT_RopeB_01", "MXWT_RopeB_02", "MXWT_RopeB_03", "MXWT_M10" }, p = { -14333.38, 15.5, -1718.8, -14352.36, 15.5, -1753.24, -14372.11, 15.83, -1789.07, -14391.85, 16.18, -1824.9, -14394.84, 16.24, -1830.33 } },
		{ n = "TRopeB2", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 14.25, low = true, j = { 1, 6 }, nd = { "MXWT_J20", "MXWT_RopeB_06", "MXWT_VRB_01", "MXWT_RopeB_05", "MXWT_RopeB_04", "MXWT_M10" }, p = { -14456.3, 17, -1941.85, -14445.56, 17, -1922.37, -14437.28, 16.99, -1907.34, -14431.34, 16.88, -1896.56, -14411.6, 16.53, -1860.73, -14394.84, 16.24, -1830.33 } },
		{ n = "TRopeC1", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 15.5, low = true, j = { 1, 2 }, nd = { "MXWT_J21", "MXWT_RopeC_01", "MXWT_VRC_01", "MXWT_RopeC_02", "MXWT_RopeC_03", "MXWT_M11" }, p = { -14306.54, 16.2, -1483.62, -14317.89, 16.2, -1504.2, -14323.92, 16.2, -1515.15, -14330.27, 16.2, -1526.68, -14350.02, 16.2, -1562.51, -14355.95, 16.2, -1573.28 } },
		{ n = "TRopeC2", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 14.25, low = true, j = { 1, 5.5 }, nd = { "MXWT_J22", "MXWT_RopeC_05", "MXWT_RopeC_04", "MXWT_M11" }, p = { -14405.36, 16.2, -1662.94, -14389.51, 16.2, -1634.17, -14369.76, 16.2, -1598.34, -14355.95, 16.2, -1573.28 } },
		{ n = "TTar1", w = 24, l = 2, sp = 30, lab = "Tar Lane", t0 = 15, low = true, j = { 1, 3.75 }, nd = { "MXWT_J23", "MXWT_Tar_01", "MXWT_Tar_02", "MXWT_M12" }, p = { -13716.1, -3, -557.2, -13735.44, -3, -592.28, -13756.06, -3, -629.71, -13767.19, -3, -649.9 } },
		{ n = "TTar2", w = 24, l = 2, sp = 30, lab = "Tar Lane", t0 = 14.5, low = true, j = { 1, 4.25 }, nd = { "MXWT_J24", "MXWT_Tar_04", "MXWT_Tar_03", "MXWT_M12" }, p = { -13818.27, -3, -742.6, -13797.3, -3, -704.55, -13776.68, -3, -667.13, -13767.19, -3, -649.9 } },
		{ n = "TNet1", w = 24, l = 2, sp = 30, lab = "Net Lane", t0 = 14.25, low = true, j = { 1, 4.5 }, nd = { "MXWT_J25", "MXWT_Net_01", "MXWT_Net_02", "MXWT_Net_03", "MXWT_M13" }, p = { -13167.11, -1.5, -576.21, -13183.53, -1.5, -606.02, -13203.95, -1.84, -643.08, -13224.37, -2.21, -680.13, -13240.15, -2.5, -708.77 } },
		{ n = "TNet2", w = 24, l = 2, sp = 30, lab = "Net Lane", t0 = 15.5, low = true, j = { 1, 2.25 }, nd = { "MXWT_J26", "MXWT_Net_07", "MXWT_VN_01", "MXWT_Net_06", "MXWT_Net_05", "MXWT_Net_04", "MXWT_M13" }, p = { -13313.2, -3.5, -841.33, -13301.86, -3.5, -820.75, -13294.13, -3.48, -806.72, -13285.63, -3.33, -791.29, -13265.21, -2.96, -754.24, -13244.79, -2.58, -717.18, -13240.15, -2.5, -708.77 } },
	}
	ZC.chains, ZC.names = {}, {}
	for _, c in CH do
		local pts = {}
		for i = 1, #c.p, 3 do table.insert(pts, V3(c.p[i], c.p[i + 1], c.p[i + 2])) end
		assert(#pts == #c.nd, "Z1c: " .. c.n .. ": points and nodes differ")
		local js = {}
		for i = 1, #c.j, 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end
		local lg = nil
		if c.lg then
			lg = {}
			for i = 1, #c.lg, 2 do table.insert(lg, { c.lg[i], c.lg[i + 1] }) end
		end
		local ch = { name = c.n, kind = "road", width = c.w, lanes = c.l, speed = c.sp, root = "MXWest", district = "NeonHarbor",
			traffic = if c.tr then ZC.Traffic else false, lampStep = if c.w >= 52 then 240 else 300, pts = pts, nodes = c.nd,
			trim0 = c.t0, trim1 = c.t1, lowStart = c.low, stop0 = c.s0, stop1 = c.s1, junctions = js, widths = c.wd, lampGaps = lg }
		table.insert(W.Chains, ch)
		table.insert(ZC.chains, c.n)
		table.insert(ZC.names, { c.n, c.lab })
	end
	-- THE CHANDLER BRIDGE: Chandler Avenue (TC1e) over Broadway (WDiagT3) at the old crossing MXWT_J01, no junction (the layout's
	-- own deck check below is told of it: its node lines 18+ apart where the decks overlap)
	ZC.bridge = { node = "MXWT_J01", x = -14187.23, z = -1069.26, y = 24, over = "TC1e", under = "WDiagT3", clear = 22 }
	ZC.overpasses = { { over = "TC1e", under = "WDiagT3" } }
	-- under the bridge: between its abutments' faces (the four corner blocks' lot corners) the ground is Broadway's
	ZC.underBridge = { px = { -14198.27, -14143.52, -14175.85, -14230.6 }, pz = { -1019.75, -1044.31, -1117.5, -1092.96 } }
	-- the district's junctions and their heights: name, x, z, kind, the road that runs on, y
	ZC.junctions = {
		{ "MXWT_J02", -13811.51, -1207.96, "cross", "Broadway", 0 },
		{ "MXWT_J03", -14611.63, -1754.1, "cross", "TL5", 22 },
		{ "MXWT_J04", -14305.55, -2056.12, "cross", "TL5", 10 },
		{ "MXWT_J05", -14491.35, -1581.58, "cross", "TL6", 18 },
		{ "MXWT_J06", -14143.87, -1790.42, "cross", "TL6", 8 },
		{ "MXWT_J07", -14396.37, -1429.41, "cross", "TL7", 15.8 },
		{ "MXWT_J08", -14736.75, -1933.56, "cross", "TL4", 13.5 },
		{ "MXWT_J09", -13672.65, -934.53, "cross", "TL8", -5 },
		{ "MXWT_J10", -14411.5, -2230.24, "tee", "TC2N", 2.5 },
		{ "MXWT_J11", -14015.36, -677.52, "tee", "TC1", 0 },
		{ "MXWT_J12", -13908.86, -422.69, "tee", "TC1", 0 },
		{ "MXWT_J13", -13545.81, -692.17, "tee", "TL9", -5.5 },
		{ "MXWT_J14", -13247.47, -866.03, "tee", "TL9", -3.5 },
		{ "MXWT_J15", -14615.03, -767.06, "tee", "Broadway", 0 },
		{ "MXWT_J16", -14808.77, -570.55, "tee", "Broadway", 0 },
		{ "MXWT_J17", -14499.88, -1896.62, "tee", "TL5", 17 },
		{ "MXWT_J18", -14620.19, -2114.93, "tee", "TL4", 11 },
		{ "MXWT_J19", -14333.38, -1718.8, "tee", "TL6", 15.5 },
		{ "MXWT_J20", -14456.3, -1941.85, "tee", "TL5", 17 },
		{ "MXWT_J21", -14306.54, -1483.62, "tee", "TL7", 16.2 },
		{ "MXWT_J22", -14405.36, -1662.94, "tee", "TL6", 16.2 },
		{ "MXWT_J23", -13716.1, -557.2, "tee", "TL9", -3 },
		{ "MXWT_J24", -13818.27, -742.6, "tee", "TL8", -3 },
		{ "MXWT_J25", -13167.11, -576.21, "tee", "TL10", -1.5 },
		{ "MXWT_J26", -13313.2, -841.33, "tee", "TL9", -3.5 },
	}
	ZC.fiveWay = "MXW_m13906_m1504"
	-- BROADWAY's gates (the quest finds them itself: the middle of each WDiag* chain's longest box deck; Broadway's points are
	-- as built, so they stand where they stand): chain, x, z
	ZC.gates = {
		{ "WDiagT1", -14703, -673.19 },
		{ "WDiagT2", -14418.88, -924.56 },
		{ "WDiagT3", -14090.36, -1110.22 },
		{ "WDiagT4", -13767.59, -1216.38 },
		{ "WDiagT5", -13417.17, -1329.22 },
	}
	-- 6. THE BLOCKS: id, kind, ground (the lot's terrain), the lot (inside the sidewalk ring), its long axis (x, z), its
	-- terraces (from, to along the axis: -1e9 / 1e9 open; the level L: the lot's ground L - 0.2, a paving's top L + 0.6), the
	-- steps between terraces (at, lower, higher, kind 0 none / 1 wall / 2 bank, a bank's width)
	ZC.blocks = {
		{ id = "B20", kind = "court", ground = "Cobblestone", axis = { -1.000000000, 0.000000000 }, terraces = { -1e9, 1e9, 0 }, cuts = {  }, lot = { -14950, -438.9, -14845.89, -496.63, -14810.35, -519.58, -14784.2, -538.97, -14759.9, -558.8, -14728.93, -587.54, -14652.61, -668.46, -14617.51, -705.92, -14492.54, -461.09, -14485.42, -445.32, -14480.04, -429.63, -14476.16, -413.5, -14473.82, -397.07, -14473, -379.79, -14473, -350, -14950, -350 } },
		{ id = "B01", kind = "pocket", ground = "Grass", axis = { 1.000000000, 0.000000000 }, terraces = { -1e9, 1e9, 0 }, cuts = {  }, lot = { -14870.16, -576.19, -14887.03, -565.29, -14950, -530.37, -14950, -596, -14936.42, -596, -14921.69, -594.96, -14907.95, -592.02, -14894.1, -586.94 } },
		{ id = "B28", kind = "court", ground = "Cobblestone", axis = { -0.774672730, 0.632362366 }, terraces = { -1e9, 10355.31, 18.75, 10355.31, 1e9, 1 }, cuts = { 10355.31, 18.75, 1, 1, 0 }, lot = { -14710.89, -723.26, -14785.29, -644.38, -14812.46, -619.18, -14832.25, -603.02, -14879, -624, -14896.83, -630.54, -14916.07, -634.66, -14935, -636, -14950, -636, -14950, -882, -14920, -882, -14902.03, -882, -14879.25, -883.48, -14855.9, -888.05, -14833.31, -895.61, -14811.9, -906.01, -14792, -919.08, -14774.65, -934.01, -14706.37, -1001.38, -14681.94, -1029.66, -14493.98, -1287.13, -14473.4, -1313.04, -14450.76, -1337.14, -14412.53, -1374.57, -14403.47, -1383.17, -14395.23, -1369.54, -14244.02, -1119.35, -14233.72, -1099.96, -14230.6, -1092.96, -14247.79, -1084.81, -14297.99, -1056.28, -14330.13, -1035.12, -14425.86, -968.45, -14521.58, -901.77, -14552.57, -878.97, -14596.61, -841.87, -14624.61, -814.97, -14644.1, -794.54 } },
		{ id = "B29", kind = "court", ground = "Cobblestone", axis = { 0.401875224, 0.915694438 }, terraces = { -1e9, 1e9, 1 }, cuts = {  }, lot = { -14573.82, -752.31, -14567.93, -758.49, -14543.07, -782.37, -14503.03, -816.09, -14475, -836.73, -14380.14, -902.81, -14285.27, -968.88, -14256.19, -988.02, -14210.83, -1013.79, -14198.27, -1019.75, -14196.2, -1015.04, -14191.82, -1005.06, -14187.45, -995.08, -14183.07, -985.1, -14069.92, -727.23, -14065.59, -717.36, -14061.26, -707.5, -14042.83, -665.47, -14004.57, -578.28, -13949.97, -461.25, -13945.09, -447.07, -13941.14, -432.1, -13938.54, -418.2, -13936.59, -401.42, -13936.02, -385.91, -13940.37, -350, -14413, -350, -14413, -381.21, -14414.02, -402.73, -14417.16, -424.76, -14422.36, -446.41, -14429.58, -467.46, -14438.46, -487.09 } },
		{ id = "B26", kind = "carpark", ground = "Asphalt", axis = { -0.401787620, -0.915732880 }, terraces = { -1e9, 1e9, -1 }, cuts = {  }, lot = { -14143.52, -1044.31, -14056.98, -1080.89, -13950.71, -1125.69, -13901.46, -1144.2, -13851.56, -1158.61, -13823.15, -1164.61, -13811.39, -1141.47, -13768.83, -1057.65, -13721.02, -963.53, -13715.7, -953.05, -13706.94, -935.79, -13718.54, -916.57, -13738.56, -883.42, -13757.47, -854.98, -13778.74, -828.25, -13808.11, -794.45, -13820.39, -781.23, -13837.45, -765.71, -13862.06, -747.12, -13876.67, -738.15, -13904.28, -724.12, -13920.1, -717.35, -13936.11, -712.17, -13952.52, -708.47, -13969.21, -706.27, -13985.8, -705.61, -13995.2, -706.24, -14006.32, -731.6, -14010.65, -741.47, -14014.98, -751.34, -14128.13, -1009.21, -14132.5, -1019.19, -14136.88, -1029.17, -14141.26, -1039.14 } },
		{ id = "B25", kind = "garden", ground = "Grass", axis = { -0.936050692, 0.351865176 }, terraces = { -1e9, 12870.15, 1, 12870.15, 1e9, 19.25 }, cuts = { 12870.15, 1, 19.25, 1, 0 }, lot = { -14088.09, -1154.59, -14175.85, -1117.5, -14179.75, -1126.27, -14191.82, -1148.97, -14343.88, -1400.57, -14356.51, -1421.46, -14351.85, -1424.87, -14337.45, -1434.01, -14322.63, -1442.47, -14294.2, -1456.27, -14267.4, -1467.47, -14260.37, -1470.22, -14227.72, -1479.6, -14194.16, -1484.94, -14178.36, -1485.97, -14143.44, -1485.05, -14017.4, -1474.41, -13978.15, -1474, -13967.09, -1474, -13936, -1474, -13936, -1442.8, -13934.99, -1421.27, -13931.86, -1399.24, -13926.68, -1377.61, -13919.5, -1356.56, -13910.66, -1336.91, -13860.65, -1238.45, -13870.96, -1236.27, -13926.68, -1220.18, -13980.33, -1200.01 } },
		{ id = "B11", kind = "yard", ground = "Cobblestone", axis = { 0.891605197, -0.452813618 }, terraces = { -1e9, 1e9, -1 }, cuts = {  }, lot = { -13762, -1176.73, -13713.34, -1186.06, -13604.17, -1207.36, -13563.2, -1218.23, -13523.35, -1231.83, -13503, -1240, -13464.84, -1257.68, -13399, -1293.73, -13399, -1238, -13430.79, -1238, -13453.12, -1236.08, -13476.03, -1230.07, -13497.6, -1220.24, -13517.18, -1206.88, -13533.27, -1191.28, -13571.69, -1147.06, -13595.37, -1117.31, -13616.42, -1085.62, -13670.37, -996.31, -13715.33, -1084.83, -13757.9, -1168.63 } },
		{ id = "B16", kind = "carpark", ground = "Asphalt", axis = { 1.000000000, 0.000000000 }, terraces = { -1e9, 1e9, 0 }, cuts = {  }, lot = { -13728.54, -1264.6, -13799.7, -1250.95, -13856.52, -1362.83, -13863.62, -1378.6, -13868.98, -1394.33, -13872.86, -1410.48, -13875.19, -1426.91, -13876, -1444.2, -13876, -1474, -13399, -1474, -13399, -1384.94, -13500.92, -1329.14, -13534.73, -1313.46, -13551.18, -1306.87, -13586.42, -1294.83, -13622.11, -1285.36 } },
		{ id = "B22", kind = "court", ground = "Cobblestone", axis = { -1.000000000, 0.000000000 }, terraces = { -1e9, 1e9, 1 }, cuts = {  }, lot = { -13946, -2126, -13976.24, -2126, -14134.45, -2128.43, -14174.09, -2127.01, -14214.24, -2121.04, -14253.27, -2110.65, -14278.67, -2101.16, -14293.71, -2094.37, -14298.63, -2102.47, -14304.8, -2112.6, -14309.68, -2120.62, -14348.22, -2183.96, -14356.85, -2198.13, -14365.48, -2212.31, -14385.6, -2245.39, -14399.28, -2269.73, -14405.15, -2284.3, -14409.47, -2299.72, -14412.08, -2315.51, -14412.48, -2322.79, -14412.77, -2362, -13946, -2362 } },
		{ id = "B14", kind = "carpark", ground = "Asphalt", axis = { 1.000000000, 0.000000000 }, terraces = { -1e9, -14062.29, 7.75, -14062.29, 1e9, 1 }, cuts = { -14062.29, 7.75, 1, 1, 0 }, lot = { -14262.29, -2042.73, -14255.8, -2045.65, -14235.01, -2053.43, -14202.08, -2062.19, -14168.59, -2067.17, -14133.83, -2068.41, -13976.7, -2066, -13946, -2066, -13946, -1830, -13979.94, -1830, -13990.5, -1830, -14001.59, -1830, -14032.5, -1828.9, -14088.4, -1824.92, -14103.12, -1823.87, -14127.87, -1821.84, -14138.72, -1839.67, -14199.08, -1938.87, -14261.39, -2041.25 } },
		{ id = "B10", kind = "carpark", ground = "Asphalt", axis = { 0.519816068, 0.854278207 }, terraces = { -1e9, -9289.55, 6, -9289.55, 1e9, 14 }, cuts = { -9289.55, 6, 14, 1, 0 }, lot = { -14347.6, -2067.51, -14358.06, -2061.85, -14368.07, -2055.78, -14402.03, -2031.71, -14418.75, -2018, -14440.75, -1997.85, -14447.48, -1991.49, -14454.04, -1985.28, -14477.02, -1963.54, -14498.99, -1942.35, -14501.01, -1940.11, -14503.3, -1944.27, -14542.51, -2015.43, -14581.92, -2086.92, -14590.85, -2103.13, -14580.52, -2115.29, -14571.87, -2125.36, -14560.1, -2138.08, -14547.84, -2149.5, -14534.77, -2159.98, -14520.94, -2169.47, -14506.41, -2177.94, -14482.61, -2189.64, -14468.11, -2194.67, -14452.89, -2198.23, -14437.64, -2200.15, -14428.33, -2200.18, -14416.73, -2181.12, -14408.11, -2166.94, -14399.48, -2152.77, -14360.93, -2089.43, -14356.06, -2081.42, -14349.89, -2071.28 } },
		{ id = "B08", kind = "garden", ground = "Grass", axis = { 0.519819848, 0.854275907 }, terraces = { -1e9, 1e9, 11.5 }, cuts = {  }, lot = { -14426.33, -1928.91, -14412.81, -1941.7, -14406.26, -1947.89, -14399.88, -1953.93, -14379.43, -1972.64, -14365.61, -1983.99, -14335.11, -2005.6, -14328.23, -2009.78, -14316.37, -2016.18, -14312.65, -2010.07, -14250.34, -1907.67, -14192.16, -1812.06, -14196.48, -1811.14, -14214.28, -1806.35, -14244.42, -1796.33, -14263.51, -1788.55, -14306.67, -1767.64, -14321.74, -1759.9, -14330.47, -1754.95, -14334.84, -1762.89, -14377.32, -1839.98, -14419.76, -1916.99 } },
		{ id = "B06", kind = "yard", ground = "Cobblestone", axis = { -0.571921916, -0.820308065 }, terraces = { -1e9, 1e9, 19 }, cuts = {  }, lot = { -14477, -1877.19, -14456.19, -1900.22, -14454.79, -1897.68, -14412.36, -1820.68, -14369.88, -1743.59, -14364.52, -1733.87, -14382.32, -1721.73, -14405.33, -1703.09, -14425.39, -1685.28, -14452.76, -1660.5, -14479.39, -1636.4, -14487.59, -1628.65, -14490.97, -1633.49, -14526.88, -1685, -14562.79, -1736.5, -14574.35, -1753.08, -14560.23, -1771.14, -14554.64, -1778.29, -14502.89, -1844.48, -14492.55, -1857.7 } },
		{ id = "B04", kind = "garden", ground = "Grass", axis = { -0.571872044, -0.820342834 }, terraces = { -1e9, 9931.56, 19, 9931.56, 1e9, 12.75 }, cuts = { 9931.56, 19, 12.75, 1, 0 }, lot = { -14529.07, -1908.14, -14539.64, -1894.89, -14550.16, -1881.43, -14601.9, -1815.25, -14607.5, -1808.09, -14610.25, -1804.57, -14618.02, -1815.72, -14650.68, -1862.57, -14679.28, -1903.59, -14685.41, -1912.39, -14700.89, -1934.59, -14687.93, -1955.65, -14629.36, -2050.84, -14617.53, -2068.67, -14616.95, -2067.61, -14577.55, -1996.13, -14538.34, -1924.96 } },
		{ id = "B13", kind = "carpark", ground = "Asphalt", axis = { -0.820342834, 0.571872044 }, terraces = { -1e9, 11165.43, 16.5, 11165.43, 1e9, 1 }, cuts = { 11165.43, 16.5, 1, 1, 0 }, lot = { -14648.91, -1755.12, -14662.19, -1738.14, -14671.69, -1725.99, -14717.87, -1666.92, -14737.05, -1644.2, -14757.88, -1622.97, -14814.16, -1569.74, -14827.32, -1558.77, -14840.96, -1550.07, -14855.58, -1543.15, -14870.96, -1538.13, -14886.86, -1535.08, -14903.95, -1534, -14911.5, -1534, -14950, -1534, -14950, -1770, -14920.84, -1770, -14910.98, -1770, -14900.27, -1770, -14867.4, -1771.87, -14843.4, -1778.22, -14821.26, -1788.39, -14801.18, -1802.2, -14784.6, -1818.42, -14753.47, -1855.19, -14742.6, -1869.5, -14735.61, -1879.47, -14734.63, -1878.07, -14728.5, -1869.27, -14699.9, -1828.25, -14667.24, -1781.41, -14656.83, -1766.47 } },
		{ id = "B18", kind = "court", ground = "Cobblestone", axis = { -0.820320907, 0.571903496 }, terraces = { -1e9, 11101.05, 19, 11101.05, 11213.05, 13.5, 11213.05, 11333.05, 8.5, 11333.05, 1e9, 1 }, cuts = { 11101.05, 19, 13.5, 1, 0, 11213.05, 13.5, 8.5, 1, 0, 11333.05, 8.5, 1, 1, 0 }, lot = { -14950, -1474, -14911.5, -1474, -14902.05, -1474, -14879.29, -1475.44, -14855.94, -1479.91, -14833.36, -1487.29, -14811.86, -1497.45, -14791.84, -1510.25, -14774.3, -1524.84, -14715.84, -1580.15, -14692.65, -1603.78, -14671.29, -1629.08, -14624.43, -1689.03, -14614.92, -1701.18, -14613.01, -1703.63, -14612.01, -1702.18, -14576.1, -1650.68, -14540.19, -1599.18, -14529.27, -1583.52, -14543.87, -1566.56, -14728.5, -1351.32, -14752.57, -1327.6, -14812.84, -1273.05, -14824.32, -1263.7, -14836.06, -1256.05, -14848.54, -1249.66, -14861.62, -1244.62, -14875.16, -1240.98, -14888.74, -1238.82, -14912.03, -1238, -14950, -1238 } },
		{ id = "B03", kind = "square", ground = "Pavement", axis = { -0.000000000, 1.000000000 }, terraces = { -1e9, 1e9, 6 }, cuts = {  }, lot = { -14092.95, -1764.44, -14084.14, -1765.07, -14029.3, -1768.98, -14000.53, -1770, -13990.5, -1770, -13979.94, -1770, -13946, -1770, -13946, -1570.97, -13947.5, -1572.08, -13974.44, -1592.68, -13996.28, -1613.71, -14005.33, -1624.28, -14020.49, -1645.69 } },
		{ id = "B12", kind = "carpark", ground = "Asphalt", axis = { -0.482647575, -0.875814660 }, terraces = { -1e9, 8187.17, 4.25, 8187.17, 1e9, 13.25 }, cuts = { 8187.17, 4.25, 13.25, 1, 0 }, lot = { -14317.5, -1693.32, -14293.21, -1707.1, -14279.89, -1713.94, -14239.07, -1733.71, -14223.6, -1740.03, -14197, -1748.86, -14182.44, -1752.79, -14159.1, -1757.74, -14150.79, -1744.07, -14144.56, -1733.84, -14070.65, -1612.69, -14052.71, -1587.36, -14039.98, -1572.49, -14013.6, -1547.09, -13996.74, -1534.2, -14014.56, -1534.39, -14140.12, -1544.99, -14179.54, -1546.03, -14200.86, -1544.62, -14240.76, -1538.28, -14279.59, -1527.12, -14289.89, -1523.11, -14302.55, -1517.81, -14338.43, -1582.93, -14375.18, -1649.62, -14366.51, -1657.32, -14346.46, -1673.55 } },
		{ id = "B02", kind = "pocket", ground = "Grass", axis = { -0.496197791, -0.868209509 }, terraces = { -1e9, 1e9, 17 }, cuts = {  }, lot = { -14452.98, -1578.55, -14450.77, -1580.9, -14438.65, -1592.34, -14412.5, -1616.02, -14405.72, -1622.15, -14373.47, -1563.63, -14339.06, -1501.19, -14350.64, -1495.57, -14368.41, -1485.41, -14385.71, -1474.45, -14387.66, -1473.01, -14394.08, -1483.64, -14418.75, -1524.46, -14439.36, -1558.55 } },
		{ id = "B21", kind = "court", ground = "Cobblestone", axis = { 0.775619784, -0.631200404 }, terraces = { -1e9, -10760.92, 1, -10760.92, -10616.92, 5.75, -10616.92, -10440.92, 10, -10440.92, 1e9, 15.25 }, cuts = { -10760.92, 1, 5.75, 1, 0, -10616.92, 5.75, 10, 1, 0, -10440.92, 10, 15.25, 1, 0 }, lot = { -14950, -1178, -14910.97, -1178, -14882.95, -1178.98, -14862.62, -1182.22, -14843, -1187.5, -14824.02, -1194.8, -14805.92, -1204.07, -14788.9, -1215.18, -14773.74, -1227.51, -14711.37, -1283.96, -14684.6, -1310.34, -14498.37, -1527.46, -14494.13, -1532.38, -14489.86, -1526.11, -14470.1, -1493.42, -14445.44, -1452.6, -14435.24, -1435.74, -14454.17, -1417.77, -14493.64, -1379.14, -14518.84, -1352.3, -14541.72, -1323.49, -14728.94, -1067.02, -14750.21, -1042.42, -14815.33, -978.15, -14828.18, -967.1, -14841.6, -958.29, -14856.03, -951.27, -14871.24, -946.19, -14886.99, -943.1, -14903.97, -942, -14920, -942, -14950, -942 } },
		{ id = "B24", kind = "court", ground = "Cobblestone", axis = { -1.000000000, 0.000000000 }, terraces = { -1e9, 1e9, 1 }, cuts = {  }, lot = { -14459.2, -2257.91, -14463.49, -2257.37, -14484.81, -2252.39, -14505.77, -2245.12, -14534.79, -2230.84, -14553.06, -2220.19, -14570.56, -2208.18, -14587.1, -2194.92, -14602.62, -2180.46, -14616.65, -2165.3, -14626.14, -2154.26, -14643.55, -2133.77, -14664.63, -2106.22, -14679.92, -2083.16, -14738.32, -1988.26, -14742.92, -1994.87, -14798.75, -2074.96, -14813.02, -2091.73, -14831.37, -2106.36, -14852.17, -2117.21, -14874.65, -2123.88, -14896.56, -2126, -14909, -2126, -14920, -2126, -14950, -2126, -14950, -2362, -14472.78, -2362, -14472.47, -2320.94, -14471.82, -2308.95, -14468.13, -2286.68, -14462.03, -2264.94 } },
		{ id = "B09", kind = "garden", ground = "Grass", axis = { -0.000000000, -1.000000000 }, terraces = { -1e9, 1e9, 3.5 }, cuts = {  }, lot = { -14772.71, -1932.68, -14782.31, -1917.38, -14791.06, -1904.88, -14800.29, -1892.75, -14828.58, -1859.34, -14839.44, -1848.7, -14851, -1840.75, -14863.74, -1834.9, -14876.87, -1831.43, -14901.97, -1830, -14910.98, -1830, -14920.84, -1830, -14950, -1830, -14950, -2066, -14920, -2066, -14909, -2066, -14899.46, -2066, -14886.19, -2064.72, -14874.79, -2061.33, -14864.25, -2055.84, -14854.96, -2048.43, -14846.33, -2038.28, -14792.14, -1960.55, -14781.95, -1945.93 } },
		{ id = "B05", kind = "garden", ground = "Grass", axis = { -0.422810572, -0.906218087 }, terraces = { -1e9, 1e9, -1 }, cuts = {  }, lot = { -13968.87, -646.24, -13964.09, -646.43, -13941.98, -649.33, -13920.23, -654.25, -13899.02, -661.11, -13878.86, -669.74, -13847.33, -685.75, -13828.2, -697.5, -13819.77, -703.87, -13784.71, -640.25, -13746.68, -571.25, -13763.21, -558.14, -13796.13, -532.04, -13819.02, -515.21, -13888.37, -471.11, -13889.63, -470.31, -13894.27, -483.77, -13949.91, -603.02 } },
		{ id = "B07", kind = "yard", ground = "Cobblestone", axis = { -0.482601395, -0.875840107 }, terraces = { -1e9, 1e9, -12 }, cuts = {  }, lot = { -13788.17, -729.42, -13778.15, -738.55, -13763.47, -754.33, -13732.6, -789.87, -13708.92, -819.62, -13687.88, -851.3, -13674.68, -873.14, -13636.4, -799.13, -13584, -700.18, -13601.97, -685.94, -13708.89, -601.19, -13714.89, -596.44, -13749.67, -659.55 } },
		{ id = "B15", kind = "garden", ground = "Grass", axis = { -0.468006185, -0.883725190 }, terraces = { -1e9, 1e9, -3 }, cuts = {  }, lot = { -13638.29, -933.39, -13626.47, -952.95, -13565.74, -1053.5, -13546.83, -1081.95, -13525.55, -1108.68, -13489.67, -1149.98, -13479.1, -1160.22, -13468.04, -1167.78, -13455.83, -1173.33, -13442.86, -1176.74, -13428.21, -1178, -13399, -1178, -13399, -1146.77, -13397.95, -1125.22, -13394.74, -1103.15, -13389.42, -1081.5, -13382.02, -1060.45, -13372.94, -1040.87, -13293.74, -889.7, -13289.8, -882.17, -13324.87, -868.99, -13353.16, -855.71, -13370.69, -846.18, -13490.95, -770.71, -13516.93, -752.99, -13536.1, -738.15, -13536.18, -738.08, -13583.24, -826.95 } },
		{ id = "B27", kind = "court", ground = "Cobblestone", axis = { 0.805487459, -0.592612820 }, terraces = { -1e9, 1e9, -2 }, cuts = {  }, lot = { -13876.88, -407.4, -13856.26, -420.43, -13785.1, -465.67, -13759.71, -484.36, -13725.95, -511.12, -13697.47, -533.69, -13671.63, -554.17, -13564.7, -638.92, -13527.17, -668.66, -13499.1, -690.91, -13481.63, -704.43, -13458.09, -720.49, -13340.37, -794.36, -13326.06, -802.15, -13316.83, -806.48, -13311.64, -797.06, -13257.67, -699.12, -13201.05, -596.37, -13200.51, -595.4, -13210.25, -591.61, -13228.05, -582.52, -13325.53, -528.43, -13342.93, -516.96, -13359.24, -502.23, -13373.14, -485.19, -13384.29, -466.25, -13392.45, -445.84, -13397.42, -424.42, -13399, -403.64, -13399, -350, -13871.63, -350, -13875.97, -385.8, -13876.71, -406 } },
		{ id = "B17", kind = "carpark", ground = "Asphalt", axis = { 0.990569315, -0.137012526 }, terraces = { -1e9, 1e9, -1 }, cuts = {  }, lot = { -13279.65, -821.89, -13237.08, -837.88, -13200.55, -851.12, -13168.73, -861.15, -13136.8, -868.34, -13104.36, -872.82, -12940.13, -881.85, -12896.78, -882, -12861, -882, -12861, -646, -12920.79, -646, -12951.08, -644.37, -13134.86, -614.84, -13154.16, -611.02, -13162.2, -608.76, -13166.01, -615.67, -13222.63, -718.42, -13276.61, -816.37 } },
		{ id = "B23", kind = "court", ground = "Cobblestone", axis = { -1.000000000, 0.000000000 }, terraces = { -1e9, 1e9, -1 }, cuts = {  }, lot = { -12861, -942, -12896.88, -942, -12941.87, -941.85, -13110.12, -932.6, -13147.52, -927.42, -13184.37, -919.13, -13219.79, -907.96, -13233.06, -903.16, -13240.6, -917.54, -13319.12, -1067.43, -13326.38, -1083.07, -13331.84, -1098.64, -13335.78, -1114.67, -13338.16, -1131.02, -13339, -1148.23, -13339, -1178, -12861, -1178 } },
		{ id = "B19", kind = "court", ground = "Cobblestone", axis = { 1.000000000, 0.000000000 }, terraces = { -1e9, 1e9, -0.5 }, cuts = {  }, lot = { -13157.58, -547.73, -13140.18, -552.62, -13124.26, -555.78, -12944.7, -584.63, -12919.17, -586, -12861, -586, -12861, -350, -13339, -350, -13339, -401.36, -13337.94, -415.3, -13335.03, -427.82, -13330.27, -439.75, -13323.76, -450.81, -13315.64, -460.77, -13306.11, -469.38, -13294.43, -477.07, -13199.85, -529.56, -13185.67, -536.79 } },
	}
	-- 7. THE SIDEWALKS: the four corners (kerb k0 k1, lot side l1 l0), the top at k0 / l0 and at k1 / l1 (level across), the
	-- thickness, the block, a flag ("": a piece of a ring; "b": a bridge's walk, a parapet on its lot side, no ground under
	-- it; "u": Broadway's walk under the bridge; "d": thickened down to its lot's ground: its own retaining wall)
	ZC.walks = {
		{ -14962, -448.25, -14853.09, -508.65, -14845.89, -496.63, -14950, -438.9, 0.8, 0.8, 2, "B20", "" },
		{ -14853.09, -508.65, -14818.33, -531.09, -14810.35, -519.58, -14845.89, -496.63, 0.8, 0.8, 2, "B20", "" },
		{ -14818.33, -531.09, -14792.8, -550.03, -14784.2, -538.97, -14810.35, -519.58, 0.8, 0.8, 2, "B20", "" },
		{ -14792.8, -550.03, -14769.1, -569.37, -14759.9, -558.8, -14784.2, -538.97, 0.8, 0.8, 2, "B20", "" },
		{ -14769.1, -569.37, -14738.79, -597.49, -14728.93, -587.54, -14759.9, -558.8, 0.8, 0.8, 2, "B20", "" },
		{ -14738.79, -597.49, -14662.81, -678.05, -14652.61, -668.46, -14728.93, -587.54, 0.8, 0.8, 2, "B20", "" },
		{ -14662.81, -678.05, -14615.55, -728.48, -14617.51, -705.92, -14652.61, -668.46, 0.8, 0.8, 2, "B20", "" },
		{ -14615.55, -728.48, -14481.73, -466.29, -14492.54, -461.09, -14617.51, -705.92, 0.8, 0.8, 2, "B20", "" },
		{ -14481.73, -466.29, -14474.25, -449.75, -14485.42, -445.32, -14492.54, -461.09, 0.8, 0.8, 2, "B20", "" },
		{ -14474.25, -449.75, -14468.5, -432.99, -14480.04, -429.63, -14485.42, -445.32, 0.8, 0.8, 2, "B20", "" },
		{ -14468.5, -432.99, -14464.36, -415.75, -14476.16, -413.5, -14480.04, -429.63, 0.8, 0.8, 2, "B20", "" },
		{ -14464.36, -415.75, -14461.86, -398.2, -14473.82, -397.07, -14476.16, -413.5, 0.8, 0.8, 2, "B20", "" },
		{ -14461.86, -398.2, -14461, -380.07, -14473, -379.79, -14473.82, -397.07, 0.8, 0.8, 2, "B20", "" },
		{ -14461, -380.07, -14461, -338, -14473, -350, -14473, -379.79, 0.8, 0.8, 2, "B20", "" },
		{ -14461, -338, -14962, -338, -14950, -350, -14473, -350, 0.8, 0.8, 2, "B20", "" },
		{ -14962, -338, -14962, -448.25, -14950, -438.9, -14950, -350, 0.8, 0.8, 2, "B20", "" },
		{ -14847.01, -574.56, -14847.95, -573.87, -14870.16, -576.19, -14870.16, -576.19, 0.8, 0.8, 2, "B01", "" },
		{ -14847.95, -573.87, -14879.83, -553.27, -14887.03, -565.29, -14870.16, -576.19, 0.8, 0.8, 2, "B01", "" },
		{ -14879.83, -553.27, -14962, -507.71, -14950, -530.37, -14887.03, -565.29, 0.8, 0.8, 2, "B01", "" },
		{ -14962, -507.71, -14962, -604, -14950, -596, -14950, -530.37, 0.8, 0.8, 2, "B01", "" },
		{ -14962, -604, -14936.13, -604, -14936.42, -596, -14950, -596, 0.8, 0.8, 2, "B01", "" },
		{ -14936.13, -604, -14920.57, -602.9, -14921.69, -594.96, -14936.42, -596, 0.8, 0.8, 2, "B01", "" },
		{ -14920.57, -602.9, -14905.73, -599.72, -14907.95, -592.02, -14921.69, -594.96, 0.8, 0.8, 2, "B01", "" },
		{ -14905.73, -599.72, -14891.08, -594.35, -14894.1, -586.94, -14907.95, -592.02, 0.8, 0.8, 2, "B01", "" },
		{ -14891.08, -594.35, -14847.01, -574.56, -14870.16, -576.19, -14894.1, -586.94, 0.8, 0.8, 2, "B01", "" },
		{ -14700.69, -713.67, -14775.43, -634.43, -14785.29, -644.38, -14710.89, -723.26, 0.8, 0.8, 2, "B28", "" },
		{ -14775.43, -634.43, -14803.26, -608.61, -14812.46, -619.18, -14785.29, -644.38, 0.8, 0.8, 2, "B28", "" },
		{ -14803.26, -608.61, -14824.9, -590.95, -14832.25, -603.02, -14812.46, -619.18, 0.8, 0.8, 2, "B28", "" },
		{ -14824.9, -590.95, -14882.02, -616.59, -14879, -624, -14832.25, -603.02, 0.8, 0.8, 2, "B28", "" },
		{ -14882.02, -616.59, -14899.05, -622.84, -14896.83, -630.54, -14879, -624, 0.8, 0.8, 2, "B28", "" },
		{ -14899.05, -622.84, -14917.19, -626.72, -14916.07, -634.66, -14896.83, -630.54, 0.8, 0.8, 2, "B28", "" },
		{ -14917.19, -626.72, -14935.29, -628, -14935, -636, -14916.07, -634.66, 0.8, 0.8, 2, "B28", "" },
		{ -14935.29, -628, -14962, -628, -14950, -636, -14935, -636, 0.8, 0.8, 2, "B28", "" },
		{ -14962, -628, -14962, -894, -14950, -882, -14950, -636, 0.8, 0.8, 2, "B28", "" },
		{ -14962, -894, -14920, -894, -14920, -882, -14950, -882, 0.8, 0.8, 2, "B28", "" },
		{ -14920, -894, -14902.42, -894, -14902.03, -882, -14920, -882, 0.8, 1.08, 2, "B28", "" },
		{ -14902.42, -894, -14880.8, -895.4, -14879.25, -883.48, -14902.03, -882, 1.08, 1.52, 2, "B28", "" },
		{ -14880.8, -895.4, -14858.97, -899.68, -14855.9, -888.05, -14879.25, -883.48, 1.52, 1.97, 2, "B28", "" },
		{ -14858.97, -899.68, -14837.85, -906.74, -14833.31, -895.61, -14855.9, -888.05, 1.97, 2.41, 2, "B28", "" },
		{ -14837.85, -906.74, -14817.84, -916.47, -14811.9, -906.01, -14833.31, -895.61, 2.41, 2.86, 2.36, "B28", "d" },
		{ -14817.84, -916.47, -14799.23, -928.68, -14792, -919.08, -14811.9, -906.01, 2.86, 3.3, 2.8, "B28", "d" },
		{ -14799.23, -928.68, -14782.78, -942.84, -14774.65, -934.01, -14792, -919.08, 3.3, 3.75, 3.25, "B28", "d" },
		{ -14782.78, -942.84, -14715.14, -1009.59, -14706.37, -1001.38, -14774.65, -934.01, 3.75, 5.84, 5.34, "B28", "d" },
		{ -14715.14, -1009.59, -14691.34, -1037.13, -14681.94, -1029.66, -14706.37, -1001.38, 5.84, 6.62, 2, "B28", "" },
		{ -14691.34, -1037.13, -14503.53, -1294.4, -14493.98, -1287.13, -14681.94, -1029.66, 6.62, 13.73, 2, "B28", "" },
		{ -14503.53, -1294.4, -14482.49, -1320.89, -14473.4, -1313.04, -14493.98, -1287.13, 13.73, 14.51, 2, "B28", "" },
		{ -14482.49, -1320.89, -14459.34, -1345.54, -14450.76, -1337.14, -14473.4, -1313.04, 14.51, 15.29, 2, "B28", "" },
		{ -14459.34, -1345.54, -14420.86, -1383.21, -14412.53, -1374.57, -14450.76, -1337.14, 15.29, 16.5, 2, "B28", "" },
		{ -14420.86, -1383.21, -14401.28, -1401.79, -14403.47, -1383.17, -14412.53, -1374.57, 16.5, 16.6, 2, "B28", "" },
		{ -14401.28, -1401.79, -14400.9, -1402.11, -14403.47, -1383.17, -14403.47, -1383.17, 16.6, 16.6, 2, "B28", "" },
		{ -14400.9, -1402.11, -14384.96, -1375.74, -14395.23, -1369.54, -14403.47, -1383.17, 16.6, 16.73, 2, "B28", "" },
		{ -14384.96, -1375.74, -14233.58, -1125.27, -14244.02, -1119.35, -14395.23, -1369.54, 16.73, 24.32, 6.07, "B28", "d" },
		{ -14233.58, -1125.27, -14222.92, -1105.23, -14233.72, -1099.96, -14244.02, -1119.35, 24.32, 24.8, 2, "B28", "" },
		{ -14222.92, -1105.23, -14214.07, -1085.31, -14230.6, -1092.96, -14233.72, -1099.96, 24.8, 24.8, 2.4, "B28", "" },
		{ -14214.61, -1085.56, -14241.59, -1072.91, -14247.79, -1084.81, -14230.6, -1092.96, 0.8, 0.8, 2, "B28", "" },
		{ -14241.32, -1072.38, -14290.67, -1044.34, -14297.99, -1056.28, -14247.79, -1084.81, 0.8, 0.8, 2, "B28", "" },
		{ -14290.67, -1044.34, -14322.28, -1023.53, -14330.13, -1035.12, -14297.99, -1056.28, 0.8, 0.8, 2, "B28", "" },
		{ -14322.28, -1023.53, -14417.86, -956.96, -14425.86, -968.45, -14330.13, -1035.12, 0.8, 0.8, 2, "B28", "" },
		{ -14417.86, -956.96, -14513.43, -890.39, -14521.58, -901.77, -14425.86, -968.45, 0.8, 0.8, 2, "B28", "" },
		{ -14513.43, -890.39, -14543.9, -867.96, -14552.57, -878.97, -14521.58, -901.77, 0.8, 0.8, 2, "B28", "" },
		{ -14543.9, -867.96, -14587.24, -831.46, -14596.61, -841.87, -14552.57, -878.97, 0.8, 0.8, 2, "B28", "" },
		{ -14587.24, -831.46, -14614.69, -805.09, -14624.61, -814.97, -14596.61, -841.87, 0.8, 0.8, 2, "B28", "" },
		{ -14614.69, -805.09, -14633.92, -784.92, -14644.1, -794.54, -14624.61, -814.97, 0.8, 0.8, 2, "B28", "" },
		{ -14633.92, -784.92, -14700.69, -713.67, -14710.89, -723.26, -14644.1, -794.54, 0.8, 0.8, 2, "B28", "" },
		{ -14589.34, -756.32, -14577.85, -768.37, -14567.93, -758.49, -14573.82, -752.31, 0.8, 0.8, 2, "B29", "" },
		{ -14577.85, -768.37, -14552.44, -792.78, -14543.07, -782.37, -14567.93, -758.49, 0.8, 0.8, 2, "B29", "" },
		{ -14552.44, -792.78, -14511.7, -827.1, -14503.03, -816.09, -14543.07, -782.37, 0.8, 0.8, 2, "B29", "" },
		{ -14511.7, -827.1, -14483.15, -848.11, -14475, -836.73, -14503.03, -816.09, 0.8, 0.8, 2, "B29", "" },
		{ -14483.15, -848.11, -14388.14, -914.3, -14380.14, -902.81, -14475, -836.73, 0.8, 0.8, 2, "B29", "" },
		{ -14388.14, -914.3, -14293.12, -980.47, -14285.27, -968.88, -14380.14, -902.81, 0.8, 0.8, 2, "B29", "" },
		{ -14293.12, -980.47, -14263.5, -999.97, -14256.19, -988.02, -14285.27, -968.88, 0.8, 0.8, 2, "B29", "" },
		{ -14263.5, -999.97, -14217.3, -1026.22, -14210.83, -1013.79, -14256.19, -988.02, 0.8, 0.8, 2, "B29", "" },
		{ -14217.3, -1026.22, -14193.05, -1037.72, -14198.27, -1019.75, -14210.83, -1013.79, 0.8, 0.8, 2, "B29", "" },
		{ -14193.05, -1037.72, -14185.21, -1019.86, -14196.2, -1015.04, -14198.27, -1019.75, 24.8, 24.8, 2.4, "B29", "" },
		{ -14185.21, -1019.86, -14180.84, -1009.88, -14191.82, -1005.06, -14196.2, -1015.04, 24.8, 24.7, 2, "B29", "" },
		{ -14180.84, -1009.88, -14176.46, -999.9, -14187.45, -995.08, -14191.82, -1005.06, 24.7, 24.31, 2, "B29", "" },
		{ -14176.46, -999.9, -14172.08, -989.93, -14183.07, -985.1, -14187.45, -995.08, 24.31, 23.62, 2, "B29", "" },
		{ -14172.08, -989.93, -14058.94, -732.05, -14069.92, -727.23, -14183.07, -985.1, 23.62, 1.98, 23.12, "B29", "d" },
		{ -14058.94, -732.05, -14054.6, -722.18, -14065.59, -717.36, -14069.92, -727.23, 1.98, 1.3, 2, "B29", "" },
		{ -14054.6, -722.18, -14050.27, -712.32, -14061.26, -707.5, -14065.59, -717.36, 1.3, 0.91, 2, "B29", "" },
		{ -14050.27, -712.32, -14031.84, -670.29, -14042.83, -665.47, -14061.26, -707.5, 0.91, 0.8, 2, "B29", "" },
		{ -14031.84, -670.29, -13993.64, -583.23, -14004.57, -578.28, -14042.83, -665.47, 0.8, 0.8, 2, "B29", "" },
		{ -13993.64, -583.23, -13938.83, -465.75, -13949.97, -461.25, -14004.57, -578.28, 0.8, 0.8, 2, "B29", "" },
		{ -13938.83, -465.75, -13933.6, -450.56, -13945.09, -447.07, -13949.97, -461.25, 0.8, 0.8, 2, "B29", "" },
		{ -13933.6, -450.56, -13929.42, -434.74, -13941.14, -432.1, -13945.09, -447.07, 0.8, 0.8, 2, "B29", "" },
		{ -13929.42, -434.74, -13926.67, -419.99, -13938.54, -418.2, -13941.14, -432.1, 0.8, 0.8, 2, "B29", "" },
		{ -13926.67, -419.99, -13924.61, -402.34, -13936.59, -401.42, -13938.54, -418.2, 0.8, 0.8, 2, "B29", "" },
		{ -13924.61, -402.34, -13924.01, -385.96, -13936.02, -385.91, -13936.59, -401.42, 0.8, 0.8, 2, "B29", "" },
		{ -13927.27, -385.95, -13931.97, -340.45, -13940.37, -350, -13936.02, -385.91, 0.8, 0.8, 2, "B29", "" },
		{ -13931.97, -340.45, -14422.7, -340.3, -14413, -350, -13940.37, -350, 0.8, 0.8, 2, "B29", "" },
		{ -14425, -338, -14425, -380.93, -14413, -381.21, -14413, -350, 0.8, 0.8, 2, "B29", "" },
		{ -14425, -380.93, -14425.98, -401.6, -14414.02, -402.73, -14413, -381.21, 0.8, 0.8, 2, "B29", "" },
		{ -14425.98, -401.6, -14428.96, -422.51, -14417.16, -424.76, -14414.02, -402.73, 0.8, 0.8, 2, "B29", "" },
		{ -14428.96, -422.51, -14433.9, -443.05, -14422.36, -446.41, -14417.16, -424.76, 0.8, 0.8, 2, "B29", "" },
		{ -14433.9, -443.05, -14440.75, -463.03, -14429.58, -467.46, -14422.36, -446.41, 0.8, 0.8, 2, "B29", "" },
		{ -14440.75, -463.03, -14449.27, -481.89, -14438.46, -487.09, -14429.58, -467.46, 0.8, 0.8, 2, "B29", "" },
		{ -14449.27, -481.89, -14589.34, -756.32, -14573.82, -752.31, -14438.46, -487.09, 0.8, 0.8, 2, "B29", "" },
		{ -14160.2, -1052.46, -14062.42, -1093.79, -14056.98, -1080.89, -14143.52, -1044.31, 0.8, 0.8, 2, "B26", "" },
		{ -14062.42, -1093.79, -13955.89, -1138.69, -13950.71, -1125.69, -14056.98, -1080.89, 0.8, 0.8, 2, "B26", "" },
		{ -13955.89, -1138.69, -13905.88, -1157.49, -13901.46, -1144.2, -13950.71, -1125.69, 0.8, 0.8, 2, "B26", "" },
		{ -13905.88, -1157.49, -13854.96, -1172.2, -13851.56, -1158.61, -13901.46, -1144.2, 0.8, 0.8, 2, "B26", "" },
		{ -13854.96, -1172.2, -13817.55, -1180.11, -13823.15, -1164.61, -13851.56, -1158.61, 0.8, 0.8, 2, "B26", "" },
		{ -13817.55, -1180.11, -13800.69, -1146.9, -13811.39, -1141.47, -13823.15, -1164.61, 0.8, 0.69, 2, "B26", "" },
		{ -13800.69, -1146.9, -13758.13, -1063.09, -13768.83, -1057.65, -13811.39, -1141.47, 0.69, -1.54, 2, "B26", "" },
		{ -13758.13, -1063.09, -13710.32, -968.96, -13721.02, -963.53, -13768.83, -1057.65, -1.54, -4.03, 2, "B26", "" },
		{ -13710.32, -968.96, -13705, -958.48, -13715.7, -953.05, -13721.02, -963.53, -4.03, -4.2, 2, "B26", "" },
		{ -13705, -958.48, -13693.22, -935.29, -13706.94, -935.79, -13715.7, -953.05, -4.2, -4.2, 2, "B26", "" },
		{ -13693.22, -935.29, -13708.27, -910.37, -13718.54, -916.57, -13706.94, -935.79, -4.2, -4.2, 2, "B26", "" },
		{ -13708.27, -910.37, -13728.43, -877, -13738.56, -883.42, -13718.54, -916.57, -4.2, -3.77, 2, "B26", "" },
		{ -13728.43, -877, -13747.76, -847.91, -13757.47, -854.98, -13738.56, -883.42, -3.77, -3.35, 2, "B26", "" },
		{ -13747.76, -847.91, -13769.51, -820.57, -13778.74, -828.25, -13757.47, -854.98, -3.35, -2.93, 2, "B26", "" },
		{ -13769.51, -820.57, -13799.18, -786.42, -13808.11, -794.45, -13778.74, -828.25, -2.93, -2.4, 2, "B26", "" },
		{ -13799.18, -786.42, -13811.94, -772.7, -13820.39, -781.23, -13808.11, -794.45, -2.4, -2.2, 2, "B26", "" },
		{ -13811.94, -772.7, -13829.78, -756.47, -13837.45, -765.71, -13820.39, -781.23, -2.2, -2.2, 2, "B26", "" },
		{ -13829.78, -756.47, -13855.29, -737.2, -13862.06, -747.12, -13837.45, -765.71, -2.2, -2.2, 2, "B26", "" },
		{ -13855.29, -737.2, -13870.8, -727.67, -13876.67, -738.15, -13862.06, -747.12, -2.2, -1.86, 2, "B26", "" },
		{ -13870.8, -727.67, -13899.2, -713.25, -13904.28, -724.12, -13876.67, -738.15, -1.86, -1.12, 2, "B26", "" },
		{ -13899.2, -713.25, -13915.88, -706.1, -13920.1, -717.35, -13904.28, -724.12, -1.12, -0.69, 2, "B26", "" },
		{ -13915.88, -706.1, -13932.93, -700.59, -13936.11, -712.17, -13920.1, -717.35, -0.69, -0.25, 2, "B26", "" },
		{ -13932.93, -700.59, -13950.41, -696.64, -13952.52, -708.47, -13936.11, -712.17, -0.25, 0.18, 2, "B26", "" },
		{ -13950.41, -696.64, -13968.19, -694.3, -13969.21, -706.27, -13952.52, -708.47, 0.18, 0.61, 2, "B26", "" },
		{ -13968.19, -694.3, -13985.96, -693.59, -13985.8, -705.61, -13969.21, -706.27, 0.61, 0.8, 2, "B26", "" },
		{ -13985.96, -693.59, -14003.26, -694.75, -13995.2, -706.24, -13985.8, -705.61, 0.8, 0.8, 2, "B26", "" },
		{ -14003.26, -694.75, -14017.31, -726.78, -14006.32, -731.6, -13995.2, -706.24, 0.8, 0.91, 2.41, "B26", "d" },
		{ -14017.31, -726.78, -14021.64, -736.65, -14010.65, -741.47, -14006.32, -731.6, 0.91, 1.3, 2.8, "B26", "d" },
		{ -14021.64, -736.65, -14025.97, -746.52, -14014.98, -751.34, -14010.65, -741.47, 1.3, 1.98, 3.48, "B26", "d" },
		{ -14025.97, -746.52, -14139.11, -1004.39, -14128.13, -1009.21, -14014.98, -751.34, 1.98, 23.62, 25.12, "B26", "d" },
		{ -14139.11, -1004.39, -14143.49, -1014.37, -14132.5, -1019.19, -14128.13, -1009.21, 23.62, 24.31, 2, "B26", "" },
		{ -14143.49, -1014.37, -14147.87, -1024.34, -14136.88, -1029.17, -14132.5, -1019.19, 24.31, 24.7, 2, "B26", "" },
		{ -14147.87, -1024.34, -14152.25, -1034.32, -14141.26, -1039.14, -14136.88, -1029.17, 24.7, 24.8, 2, "B26", "" },
		{ -14152.25, -1034.32, -14160.2, -1052.46, -14143.52, -1044.31, -14141.26, -1039.14, 24.8, 24.8, 2.4, "B26", "" },
		{ -14082.64, -1141.69, -14181.21, -1100.03, -14175.85, -1117.5, -14088.09, -1154.59, 0.8, 0.8, 2, "B25", "" },
		{ -14181.21, -1100.03, -14190.54, -1121.01, -14179.75, -1126.27, -14175.85, -1117.5, 24.8, 24.8, 2.4, "B25", "" },
		{ -14190.54, -1121.01, -14202.26, -1143.05, -14191.82, -1148.97, -14179.75, -1126.27, 24.8, 24.32, 2, "B25", "" },
		{ -14202.26, -1143.05, -14354.15, -1394.37, -14343.88, -1400.57, -14191.82, -1148.97, 24.32, 16.73, 5.57, "B25", "d" },
		{ -14354.15, -1394.37, -14372.45, -1424.64, -14356.51, -1421.46, -14343.88, -1400.57, 16.73, 16.6, 2, "B25", "" },
		{ -14372.45, -1424.64, -14358.62, -1434.79, -14351.85, -1424.87, -14356.51, -1421.46, 16.6, 16.6, 2, "B25", "" },
		{ -14358.62, -1434.79, -14343.64, -1444.29, -14337.45, -1434.01, -14351.85, -1424.87, 16.6, 16.79, 2, "B25", "" },
		{ -14343.64, -1444.29, -14328.24, -1453.09, -14322.63, -1442.47, -14337.45, -1434.01, 16.79, 17, 2, "B25", "" },
		{ -14328.24, -1453.09, -14299.13, -1467.21, -14294.2, -1456.27, -14322.63, -1442.47, 17, 17, 2, "B25", "" },
		{ -14299.13, -1467.21, -14271.9, -1478.6, -14267.4, -1467.47, -14294.2, -1456.27, 17, 16.98, 2, "B25", "" },
		{ -14271.9, -1478.6, -14264.21, -1481.6, -14260.37, -1470.22, -14267.4, -1467.47, 16.98, 16.77, 2, "B25", "" },
		{ -14264.21, -1481.6, -14230.33, -1491.34, -14227.72, -1479.6, -14260.37, -1470.22, 16.77, 14.83, 2, "B25", "" },
		{ -14230.33, -1491.34, -14195.5, -1496.87, -14194.16, -1484.94, -14227.72, -1479.6, 14.83, 12.8, 2, "B25", "" },
		{ -14195.5, -1496.87, -14178.6, -1497.98, -14178.36, -1485.97, -14194.16, -1484.94, 12.8, 11.78, 2, "B25", "" },
		{ -14178.6, -1497.98, -14142.78, -1497.04, -14143.44, -1485.05, -14178.36, -1485.97, 11.78, 9.76, 2, "B25", "" },
		{ -14142.78, -1497.04, -14016.83, -1486.41, -14017.4, -1474.41, -14143.44, -1485.05, 9.76, 2.87, 9.26, "B25", "d" },
		{ -14016.83, -1486.41, -13978.09, -1486, -13978.15, -1474, -14017.4, -1474.41, 2.87, 0.95, 2.37, "B25", "d" },
		{ -13978.09, -1486, -13967.09, -1486, -13967.09, -1474, -13978.15, -1474, 0.95, 0.8, 2, "B25", "" },
		{ -13967.09, -1486, -13924, -1486, -13936, -1474, -13967.09, -1474, 0.8, 0.8, 2, "B25", "" },
		{ -13924, -1486, -13924, -1443.08, -13936, -1442.8, -13936, -1474, 0.8, 0.8, 2, "B25", "" },
		{ -13924, -1443.08, -13923.03, -1422.4, -13934.99, -1421.27, -13936, -1442.8, 0.8, 0.8, 2, "B25", "" },
		{ -13923.03, -1422.4, -13920.06, -1401.49, -13931.86, -1399.24, -13934.99, -1421.27, 0.8, 0.8, 2, "B25", "" },
		{ -13920.06, -1401.49, -13915.14, -1380.96, -13926.68, -1377.61, -13931.86, -1399.24, 0.8, 0.8, 2, "B25", "" },
		{ -13915.14, -1380.96, -13908.32, -1360.97, -13919.5, -1356.56, -13926.68, -1377.61, 0.8, 0.8, 2, "B25", "" },
		{ -13908.32, -1360.97, -13899.83, -1342.1, -13910.66, -1336.91, -13919.5, -1356.56, 0.8, 0.8, 2, "B25", "" },
		{ -13900.36, -1341.84, -13842.44, -1228.39, -13860.65, -1238.45, -13910.66, -1336.91, 0.8, 0.8, 2, "B25", "" },
		{ -13842.44, -1228.39, -13867.71, -1223.25, -13870.96, -1236.27, -13860.65, -1238.45, 0.8, 0.8, 2, "B25", "" },
		{ -13867.56, -1222.68, -13922.26, -1206.89, -13926.68, -1220.18, -13870.96, -1236.27, 0.8, 0.8, 2, "B25", "" },
		{ -13922.26, -1206.89, -13975.15, -1187.01, -13980.33, -1200.01, -13926.68, -1220.18, 0.8, 0.8, 2, "B25", "" },
		{ -13975.15, -1187.01, -14082.64, -1141.69, -14088.09, -1154.59, -13980.33, -1200.01, 0.8, 0.8, 2, "B25", "" },
		{ -13780.86, -1187.36, -13716, -1199.8, -13713.34, -1186.06, -13762, -1176.73, 0.8, 0.8, 2, "B11", "" },
		{ -13716, -1199.8, -13607.31, -1221.01, -13604.17, -1207.36, -13713.34, -1186.06, 0.8, 0.8, 2, "B11", "" },
		{ -13607.31, -1221.01, -13567.27, -1231.63, -13563.2, -1218.23, -13604.17, -1207.36, 0.8, 0.8, 2, "B11", "" },
		{ -13567.27, -1231.63, -13528.22, -1244.96, -13523.35, -1231.83, -13563.2, -1218.23, 0.8, 0.8, 2, "B11", "" },
		{ -13528.22, -1244.96, -13508.55, -1252.85, -13503, -1240, -13523.35, -1231.83, 0.8, 0.8, 2, "B11", "" },
		{ -13508.55, -1252.85, -13471.16, -1270.19, -13464.84, -1257.68, -13503, -1240, 0.8, 0.8, 2, "B11", "" },
		{ -13471.16, -1270.19, -13387, -1316.26, -13399, -1293.73, -13464.84, -1257.68, 0.8, 0.8, 2, "B11", "" },
		{ -13387, -1316.26, -13387, -1226, -13399, -1238, -13399, -1293.73, 0.8, 0.8, 2, "B11", "" },
		{ -13387, -1226, -13430.27, -1226, -13430.79, -1238, -13399, -1238, 0.8, 0.8, 2, "B11", "" },
		{ -13430.27, -1226, -13451.07, -1224.21, -13453.12, -1236.08, -13430.79, -1238, 0.8, 0.57, 2, "B11", "" },
		{ -13451.07, -1224.21, -13471.99, -1218.72, -13476.03, -1230.07, -13453.12, -1236.08, 0.57, 0.29, 2, "B11", "" },
		{ -13471.99, -1218.72, -13491.69, -1209.75, -13497.6, -1220.24, -13476.03, -1230.07, 0.29, 0.01, 2, "B11", "" },
		{ -13491.69, -1209.75, -13509.56, -1197.55, -13517.18, -1206.88, -13497.6, -1220.24, 0.01, -0.27, 2, "B11", "" },
		{ -13509.56, -1197.55, -13524.55, -1183.02, -13533.27, -1191.28, -13517.18, -1206.88, -0.27, -0.55, 2, "B11", "" },
		{ -13524.55, -1183.02, -13562.46, -1139.38, -13571.69, -1147.06, -13533.27, -1191.28, -0.55, -1.39, 2, "B11", "" },
		{ -13562.46, -1139.38, -13585.66, -1110.24, -13595.37, -1117.31, -13571.69, -1147.06, -1.39, -1.93, 2, "B11", "" },
		{ -13585.66, -1110.24, -13606.29, -1079.2, -13616.42, -1085.62, -13595.37, -1117.31, -1.93, -2.48, 2, "B11", "" },
		{ -13606.29, -1079.2, -13667.56, -977.77, -13670.37, -996.31, -13616.42, -1085.62, -2.48, -4.2, 2, "B11", "" },
		{ -13667.56, -977.77, -13671.28, -971.6, -13670.37, -996.31, -13670.37, -996.31, -4.2, -4.2, 2, "B11", "" },
		{ -13671.28, -971.6, -13672.9, -974.78, -13670.37, -996.31, -13670.37, -996.31, -4.2, -4.2, 2, "B11", "" },
		{ -13672.9, -974.78, -13678.22, -985.26, -13670.37, -996.31, -13670.37, -996.31, -4.2, -4.03, 2, "B11", "" },
		{ -13678.22, -985.26, -13726.03, -1079.39, -13715.33, -1084.83, -13670.37, -996.31, -4.03, -1.54, 2, "B11", "" },
		{ -13726.03, -1079.39, -13768.6, -1163.2, -13757.9, -1168.63, -13715.33, -1084.83, -1.54, 0.69, 2, "B11", "" },
		{ -13768.6, -1163.2, -13780.86, -1187.36, -13762, -1176.73, -13757.9, -1168.63, 0.69, 0.8, 2, "B11", "" },
		{ -13725.88, -1250.86, -13805.37, -1235.61, -13799.7, -1250.95, -13728.54, -1264.6, 0.8, 0.8, 2, "B16", "" },
		{ -13805.37, -1235.61, -13867.35, -1357.64, -13856.52, -1362.83, -13799.7, -1250.95, 0.8, 0.8, 2, "B16", "" },
		{ -13867.35, -1357.64, -13874.8, -1374.19, -13863.62, -1378.6, -13856.52, -1362.83, 0.8, 0.8, 2, "B16", "" },
		{ -13874.8, -1374.19, -13880.52, -1390.98, -13868.98, -1394.33, -13863.62, -1378.6, 0.8, 0.8, 2, "B16", "" },
		{ -13880.52, -1390.98, -13884.66, -1408.23, -13872.86, -1410.48, -13868.98, -1394.33, 0.8, 0.8, 2, "B16", "" },
		{ -13884.66, -1408.23, -13887.15, -1425.78, -13875.19, -1426.91, -13872.86, -1410.48, 0.8, 0.8, 2, "B16", "" },
		{ -13887.15, -1425.78, -13888, -1443.92, -13876, -1444.2, -13875.19, -1426.91, 0.8, 0.8, 2, "B16", "" },
		{ -13888, -1443.92, -13888, -1486, -13876, -1474, -13876, -1444.2, 0.8, 0.8, 2, "B16", "" },
		{ -13888, -1486, -13387, -1486, -13399, -1474, -13876, -1474, 0.8, 0.8, 2, "B16", "" },
		{ -13387, -1486, -13387, -1375.55, -13399, -1384.94, -13399, -1474, 0.8, 0.8, 2, "B16", "" },
		{ -13387, -1375.55, -13494.6, -1316.63, -13500.92, -1329.14, -13399, -1384.94, 0.8, 0.8, 2, "B16", "" },
		{ -13494.6, -1316.63, -13529.17, -1300.61, -13534.73, -1313.46, -13500.92, -1329.14, 0.8, 0.8, 2, "B16", "" },
		{ -13529.17, -1300.61, -13546.31, -1293.74, -13551.18, -1306.87, -13534.73, -1313.46, 0.8, 0.8, 2, "B16", "" },
		{ -13546.31, -1293.74, -13582.35, -1281.43, -13586.42, -1294.83, -13551.18, -1306.87, 0.8, 0.8, 2, "B16", "" },
		{ -13582.35, -1281.43, -13618.97, -1271.71, -13622.11, -1285.36, -13586.42, -1294.83, 0.8, 0.8, 2, "B16", "" },
		{ -13618.97, -1271.71, -13725.88, -1250.86, -13728.54, -1264.6, -13622.11, -1285.36, 0.8, 0.8, 2, "B16", "" },
		{ -13932, -2114, -13976.33, -2114, -13976.24, -2126, -13946, -2126, 0.8, 0.94, 2, "B22", "" },
		{ -13976.33, -2114, -14134.32, -2116.42, -14134.45, -2128.43, -13976.24, -2126, 0.94, 6.23, 5.73, "B22", "d" },
		{ -14134.32, -2116.42, -14172.99, -2115.04, -14174.09, -2127.01, -14134.45, -2128.43, 6.23, 7.49, 2, "B22", "" },
		{ -14172.99, -2115.04, -14211.81, -2109.27, -14214.24, -2121.04, -14174.09, -2127.01, 7.49, 8.74, 2, "B22", "" },
		{ -14211.81, -2109.27, -14249.62, -2099.21, -14253.27, -2110.65, -14214.24, -2121.04, 8.74, 9.99, 2, "B22", "" },
		{ -14249.62, -2099.21, -14274.09, -2090.06, -14278.67, -2101.16, -14253.27, -2110.65, 9.99, 10.75, 2, "B22", "" },
		{ -14274.09, -2090.06, -14298.45, -2079.07, -14293.71, -2094.37, -14278.67, -2101.16, 10.75, 10.8, 2, "B22", "" },
		{ -14298.45, -2079.07, -14308.89, -2096.23, -14298.63, -2102.47, -14293.71, -2094.37, 10.8, 10.8, 2, "B22", "" },
		{ -14308.89, -2096.23, -14315.05, -2106.37, -14304.8, -2112.6, -14298.63, -2102.47, 10.8, 10.62, 2, "B22", "" },
		{ -14315.05, -2106.37, -14319.93, -2114.38, -14309.68, -2120.62, -14304.8, -2112.6, 10.62, 10.24, 2, "B22", "" },
		{ -14319.93, -2114.38, -14358.47, -2177.72, -14348.22, -2183.96, -14309.68, -2120.62, 10.24, 4.67, 9.74, "B22", "d" },
		{ -14358.47, -2177.72, -14367.1, -2191.9, -14356.85, -2198.13, -14348.22, -2183.96, 4.67, 3.64, 4.17, "B22", "d" },
		{ -14367.1, -2191.9, -14375.73, -2206.07, -14365.48, -2212.31, -14356.85, -2198.13, 3.64, 3.3, 3.14, "B22", "d" },
		{ -14375.73, -2206.07, -14395.96, -2239.33, -14385.6, -2245.39, -14365.48, -2212.31, 3.3, 3.3, 2.8, "B22", "d" },
		{ -14395.96, -2239.33, -14410.12, -2264.52, -14399.28, -2269.73, -14385.6, -2245.39, 3.3, 3.3, 2.8, "B22", "d" },
		{ -14410.12, -2264.52, -14416.52, -2280.43, -14405.15, -2284.3, -14399.28, -2269.73, 3.3, 3.16, 2.8, "B22", "d" },
		{ -14416.52, -2280.43, -14421.2, -2297.11, -14409.47, -2299.72, -14405.15, -2284.3, 3.16, 2.28, 2.66, "B22", "d" },
		{ -14421.2, -2297.11, -14424.03, -2314.2, -14412.08, -2315.51, -14409.47, -2299.72, 2.28, 1.27, 2, "B22", "" },
		{ -14424.03, -2314.2, -14424.48, -2322.42, -14412.48, -2322.79, -14412.08, -2315.51, 1.27, 0.92, 2, "B22", "" },
		{ -14424.48, -2322.42, -14424.86, -2374, -14412.77, -2362, -14412.48, -2322.79, 0.92, 0.8, 2, "B22", "" },
		{ -14424.86, -2374, -13932, -2374, -13946, -2362, -14412.77, -2362, 0.8, 0.8, 2, "B22", "" },
		{ -13932, -2374, -13932, -2114, -13946, -2126, -13946, -2362, 0.8, 0.8, 2, "B22", "" },
		{ -14279.59, -2048.08, -14260.37, -2056.75, -14255.8, -2045.65, -14262.29, -2042.73, 10.8, 10.75, 3.55, "B14", "d" },
		{ -14260.37, -2056.75, -14238.66, -2064.87, -14235.01, -2053.43, -14255.8, -2045.65, 10.75, 9.99, 3.5, "B14", "d" },
		{ -14238.66, -2064.87, -14204.51, -2073.96, -14202.08, -2062.19, -14235.01, -2053.43, 9.99, 8.74, 2.74, "B14", "d" },
		{ -14204.51, -2073.96, -14169.69, -2079.14, -14168.59, -2067.17, -14202.08, -2062.19, 8.74, 7.49, 2, "B14", "" },
		{ -14169.69, -2079.14, -14133.96, -2080.41, -14133.83, -2068.41, -14168.59, -2067.17, 7.49, 6.23, 2, "B14", "" },
		{ -14133.96, -2080.41, -13976.61, -2078, -13976.7, -2066, -14133.83, -2068.41, 6.23, 0.94, 5.73, "B14", "d" },
		{ -13976.61, -2078, -13932, -2078, -13946, -2066, -13976.7, -2066, 0.94, 0.8, 2, "B14", "" },
		{ -13932, -2078, -13932, -1818, -13946, -1830, -13946, -2066, 0.8, 0.8, 2, "B14", "" },
		{ -13932, -1818, -13979.94, -1818, -13979.94, -1830, -13946, -1830, 0.8, 0.94, 2, "B14", "" },
		{ -13979.94, -1818, -13990.5, -1818, -13990.5, -1830, -13979.94, -1830, 0.94, 1.36, 2, "B14", "" },
		{ -13990.5, -1818, -14001.38, -1818, -14001.59, -1830, -13990.5, -1830, 1.36, 2.05, 2, "B14", "" },
		{ -14001.38, -1818, -14031.86, -1816.92, -14032.5, -1828.9, -14001.59, -1830, 2.05, 4.23, 3.73, "B14", "d" },
		{ -14031.86, -1816.92, -14087.55, -1812.95, -14088.4, -1824.92, -14032.5, -1828.9, 4.23, 8.21, 7.71, "B14", "d" },
		{ -14087.55, -1812.95, -14102.2, -1811.91, -14103.12, -1823.87, -14088.4, -1824.92, 8.21, 8.74, 2, "B14", "" },
		{ -14102.2, -1811.91, -14134.27, -1809.27, -14127.87, -1821.84, -14103.12, -1823.87, 8.74, 8.8, 2, "B14", "" },
		{ -14134.27, -1809.27, -14148.97, -1833.43, -14138.72, -1839.67, -14127.87, -1821.84, 8.8, 8.81, 2, "B14", "" },
		{ -14148.97, -1833.43, -14209.33, -1932.63, -14199.08, -1938.87, -14138.72, -1839.67, 8.81, 9.8, 2.55, "B14", "d" },
		{ -14209.33, -1932.63, -14271.64, -2035.02, -14261.39, -2041.25, -14199.08, -1938.87, 9.8, 10.8, 3.55, "B14", "d" },
		{ -14271.64, -2035.02, -14279.59, -2048.08, -14262.29, -2042.73, -14261.39, -2041.25, 10.8, 10.8, 3.55, "B14", "d" },
		{ -14331.55, -2063.16, -14352.5, -2052.14, -14358.06, -2061.85, -14347.6, -2067.51, 10.8, 10.86, 2, "B10", "" },
		{ -14352.1, -2051.44, -14361.48, -2045.75, -14368.07, -2055.78, -14358.06, -2061.85, 10.86, 11.15, 2, "B10", "" },
		{ -14361.48, -2045.75, -14394.75, -2022.17, -14402.03, -2031.71, -14368.07, -2055.78, 11.15, 13.74, 2, "B10", "" },
		{ -14394.75, -2022.17, -14410.88, -2008.93, -14418.75, -2018, -14402.03, -2031.71, 13.74, 15.12, 2, "B10", "" },
		{ -14410.88, -2008.93, -14432.58, -1989.07, -14440.75, -1997.85, -14418.75, -2018, 15.12, 17.11, 3.61, "B10", "d" },
		{ -14432.58, -1989.07, -14439.24, -1982.77, -14447.48, -1991.49, -14440.75, -1997.85, 17.11, 17.54, 4.04, "B10", "d" },
		{ -14439.24, -1982.77, -14445.79, -1976.57, -14454.04, -1985.28, -14447.48, -1991.49, 17.54, 17.76, 4.26, "B10", "d" },
		{ -14445.79, -1976.57, -14468.73, -1954.86, -14477.02, -1963.54, -14454.04, -1985.28, 17.76, 17.8, 4.3, "B10", "d" },
		{ -14468.73, -1954.86, -14490.36, -1934, -14498.99, -1942.35, -14477.02, -1963.54, 17.8, 17.8, 4.3, "B10", "d" },
		{ -14490.78, -1934.4, -14500.57, -1923.29, -14501.01, -1940.11, -14498.99, -1942.35, 17.8, 17.8, 4.3, "B10", "d" },
		{ -14500.57, -1923.29, -14509.81, -1940.69, -14503.3, -1944.27, -14501.01, -1940.11, 17.8, 17.73, 4.3, "B10", "d" },
		{ -14510.31, -1940.41, -14549.52, -2011.57, -14542.51, -2015.43, -14503.3, -1944.27, 17.73, 14.8, 4.23, "B10", "d" },
		{ -14549.52, -2011.57, -14588.92, -2083.06, -14581.92, -2086.92, -14542.51, -2015.43, 14.8, 11.86, 2, "B10", "" },
		{ -14588.92, -2083.06, -14602.59, -2107.85, -14590.85, -2103.13, -14581.92, -2086.92, 11.86, 11.8, 2, "B10", "" },
		{ -14602.59, -2107.85, -14589.65, -2123.08, -14580.52, -2115.29, -14590.85, -2103.13, 11.8, 11.8, 2, "B10", "" },
		{ -14589.65, -2123.08, -14580.82, -2133.35, -14571.87, -2125.36, -14580.52, -2115.29, 11.8, 11.56, 2, "B10", "" },
		{ -14580.82, -2133.35, -14568.6, -2146.55, -14560.1, -2138.08, -14571.87, -2125.36, 11.56, 10.64, 2, "B10", "" },
		{ -14568.6, -2146.55, -14555.69, -2158.58, -14547.84, -2149.5, -14560.1, -2138.08, 10.64, 9.67, 5.14, "B10", "d" },
		{ -14555.69, -2158.58, -14541.92, -2169.62, -14534.77, -2159.98, -14547.84, -2149.5, 9.67, 8.7, 4.17, "B10", "d" },
		{ -14541.92, -2169.62, -14527.36, -2179.61, -14520.94, -2169.47, -14534.77, -2159.98, 8.7, 7.73, 3.2, "B10", "d" },
		{ -14527.36, -2179.61, -14512.08, -2188.52, -14506.41, -2177.94, -14520.94, -2169.47, 7.73, 6.76, 2, "B10", "" },
		{ -14512.08, -2188.52, -14487.24, -2200.74, -14482.61, -2189.64, -14506.41, -2177.94, 6.76, 5.25, 2, "B10", "" },
		{ -14487.24, -2200.74, -14471.45, -2206.22, -14468.11, -2194.67, -14482.61, -2189.64, 5.25, 4.29, 2, "B10", "" },
		{ -14471.45, -2206.22, -14455.01, -2210.06, -14452.89, -2198.23, -14468.11, -2194.67, 4.29, 3.45, 2, "B10", "" },
		{ -14455.01, -2210.06, -14438.41, -2212.14, -14437.64, -2200.15, -14452.89, -2198.23, 3.45, 3.3, 2, "B10", "" },
		{ -14438.41, -2212.14, -14421.6, -2212.2, -14428.33, -2200.18, -14437.64, -2200.15, 3.3, 3.3, 2, "B10", "" },
		{ -14421.6, -2212.2, -14406.48, -2187.36, -14416.73, -2181.12, -14428.33, -2200.18, 3.3, 3.3, 2, "B10", "" },
		{ -14406.48, -2187.36, -14397.85, -2173.18, -14408.11, -2166.94, -14416.73, -2181.12, 3.3, 3.64, 2, "B10", "" },
		{ -14397.85, -2173.18, -14389.23, -2159, -14399.48, -2152.77, -14408.11, -2166.94, 3.64, 4.67, 2, "B10", "" },
		{ -14389.23, -2159, -14350.68, -2095.67, -14360.93, -2089.43, -14399.48, -2152.77, 4.67, 10.24, 2, "B10", "" },
		{ -14350.68, -2095.67, -14345.81, -2087.65, -14356.06, -2081.42, -14360.93, -2089.43, 10.24, 10.62, 2, "B10", "" },
		{ -14345.81, -2087.65, -14339.64, -2077.52, -14349.89, -2071.28, -14356.06, -2081.42, 10.62, 10.8, 2, "B10", "" },
		{ -14340.33, -2077.1, -14331.55, -2063.16, -14347.6, -2067.51, -14349.89, -2071.28, 10.8, 10.8, 2, "B10", "" },
		{ -14438.32, -1934.08, -14421.06, -1950.41, -14412.81, -1941.7, -14426.33, -1928.91, 17.8, 17.76, 2, "B08", "" },
		{ -14421.06, -1950.41, -14414.5, -1956.61, -14406.26, -1947.89, -14412.81, -1941.7, 17.76, 17.54, 2, "B08", "" },
		{ -14414.5, -1956.61, -14408.05, -1962.71, -14399.88, -1953.93, -14406.26, -1947.89, 17.54, 17.11, 2, "B08", "" },
		{ -14408.05, -1962.71, -14387.3, -1981.71, -14379.43, -1972.64, -14399.88, -1953.93, 17.11, 15.12, 6.11, "B08", "d" },
		{ -14387.3, -1981.71, -14372.89, -1993.53, -14365.61, -1983.99, -14379.43, -1972.64, 15.12, 13.74, 4.12, "B08", "d" },
		{ -14372.89, -1993.53, -14341.7, -2015.63, -14335.11, -2005.6, -14365.61, -1983.99, 13.74, 11.15, 2.74, "B08", "d" },
		{ -14341.7, -2015.63, -14334.19, -2020.19, -14328.23, -2009.78, -14335.11, -2005.6, 11.15, 10.86, 2, "B08", "" },
		{ -14334.19, -2020.19, -14312.04, -2032.16, -14316.37, -2016.18, -14328.23, -2009.78, 10.86, 10.8, 2, "B08", "" },
		{ -14312.04, -2032.16, -14302.4, -2016.3, -14312.65, -2010.07, -14316.37, -2016.18, 10.8, 10.8, 2, "B08", "" },
		{ -14302.4, -2016.3, -14240.09, -1913.91, -14250.34, -1907.67, -14312.65, -2010.07, 10.8, 9.8, 2, "B08", "" },
		{ -14240.09, -1913.91, -14179.73, -1814.72, -14192.16, -1812.06, -14250.34, -1907.67, 9.8, 8.81, 2, "B08", "" },
		{ -14179.73, -1814.72, -14173.1, -1803.83, -14192.16, -1812.06, -14192.16, -1812.06, 8.81, 8.8, 2, "B08", "" },
		{ -14173.1, -1803.83, -14193.67, -1799.47, -14196.48, -1811.14, -14192.16, -1812.06, 8.8, 8.91, 2, "B08", "" },
		{ -14193.67, -1799.47, -14210.82, -1794.85, -14214.28, -1806.35, -14196.48, -1811.14, 8.91, 9.65, 2, "B08", "" },
		{ -14210.82, -1794.85, -14240.25, -1785.07, -14244.42, -1796.33, -14214.28, -1806.35, 9.65, 11.6, 2, "B08", "" },
		{ -14240.25, -1785.07, -14258.62, -1777.58, -14263.51, -1788.55, -14244.42, -1796.33, 11.6, 12.82, 2, "B08", "" },
		{ -14258.62, -1777.58, -14301.32, -1756.9, -14306.67, -1767.64, -14263.51, -1788.55, 12.82, 15.81, 4.81, "B08", "d" },
		{ -14301.32, -1756.9, -14316.03, -1749.34, -14321.74, -1759.9, -14306.67, -1767.64, 15.81, 16.28, 2, "B08", "" },
		{ -14316.03, -1749.34, -14331.63, -1740.49, -14330.47, -1754.95, -14321.74, -1759.9, 16.28, 16.3, 2, "B08", "" },
		{ -14331.63, -1740.49, -14341.85, -1759.03, -14334.84, -1762.89, -14330.47, -1754.95, 16.3, 16.3, 2, "B08", "" },
		{ -14341.85, -1759.03, -14384.33, -1836.12, -14377.32, -1839.98, -14334.84, -1762.89, 16.3, 17.04, 2, "B08", "" },
		{ -14384.33, -1836.12, -14426.77, -1913.13, -14419.76, -1916.99, -14377.32, -1839.98, 17.04, 17.79, 2, "B08", "" },
		{ -14426.77, -1913.13, -14438.32, -1934.08, -14426.33, -1928.91, -14419.76, -1916.99, 17.79, 17.8, 2, "B08", "" },
		{ -14486.15, -1884.96, -14464.48, -1908.94, -14456.19, -1900.22, -14477, -1877.19, 17.8, 17.8, 2, "B06", "" },
		{ -14464.48, -1908.94, -14456.24, -1916.89, -14456.19, -1900.22, -14456.19, -1900.22, 17.8, 17.8, 2, "B06", "" },
		{ -14456.24, -1916.89, -14447.79, -1901.54, -14454.79, -1897.68, -14456.19, -1900.22, 17.8, 17.79, 2, "B06", "" },
		{ -14447.79, -1901.54, -14405.35, -1824.54, -14412.36, -1820.68, -14454.79, -1897.68, 17.79, 17.04, 2, "B06", "" },
		{ -14405.35, -1824.54, -14362.87, -1747.45, -14369.88, -1743.59, -14412.36, -1820.68, 17.04, 16.3, 2, "B06", "" },
		{ -14362.87, -1747.45, -14352.06, -1727.84, -14364.52, -1733.87, -14369.88, -1743.59, 16.3, 16.3, 2, "B06", "" },
		{ -14352.06, -1727.84, -14375.15, -1712.09, -14382.32, -1721.73, -14364.52, -1733.87, 16.3, 16.46, 2, "B06", "" },
		{ -14375.15, -1712.09, -14397.57, -1693.93, -14405.33, -1703.09, -14382.32, -1721.73, 16.46, 17, 2, "B06", "" },
		{ -14397.57, -1693.93, -14417.38, -1676.34, -14425.39, -1685.28, -14405.33, -1703.09, 17, 17, 2, "B06", "" },
		{ -14417.38, -1676.34, -14444.71, -1651.6, -14452.76, -1660.5, -14425.39, -1685.28, 17, 17.08, 2, "B06", "" },
		{ -14444.71, -1651.6, -14471.24, -1627.59, -14479.39, -1636.4, -14452.76, -1660.5, 17.08, 18.67, 2, "B06", "" },
		{ -14471.24, -1627.59, -14484.74, -1614.84, -14487.59, -1628.65, -14479.39, -1636.4, 18.67, 18.8, 2, "B06", "" },
		{ -14484.74, -1614.84, -14489.25, -1610.05, -14487.59, -1628.65, -14487.59, -1628.65, 18.8, 18.8, 2, "B06", "" },
		{ -14489.25, -1610.05, -14500.82, -1626.63, -14490.97, -1633.49, -14487.59, -1628.65, 18.8, 18.85, 2, "B06", "" },
		{ -14500.82, -1626.63, -14536.72, -1678.13, -14526.88, -1685, -14490.97, -1633.49, 18.85, 20.8, 2, "B06", "" },
		{ -14536.72, -1678.13, -14572.63, -1729.64, -14562.79, -1736.5, -14526.88, -1685, 20.8, 22.75, 4.25, "B06", "d" },
		{ -14572.63, -1729.64, -14589.26, -1753.49, -14574.35, -1753.08, -14562.79, -1736.5, 22.75, 22.8, 4.3, "B06", "d" },
		{ -14589.26, -1753.49, -14569.68, -1778.53, -14560.23, -1771.14, -14574.35, -1753.08, 22.8, 22.7, 4.3, "B06", "d" },
		{ -14569.68, -1778.53, -14564.09, -1785.68, -14554.64, -1778.29, -14560.23, -1771.14, 22.7, 22.39, 4.2, "B06", "d" },
		{ -14564.09, -1785.68, -14512.34, -1851.87, -14502.89, -1844.48, -14554.64, -1778.29, 22.39, 18.16, 3.89, "B06", "d" },
		{ -14512.34, -1851.87, -14501.97, -1865.14, -14492.55, -1857.7, -14502.89, -1844.48, 18.16, 17.8, 2, "B06", "" },
		{ -14501.97, -1865.14, -14486.15, -1884.96, -14477, -1877.19, -14492.55, -1857.7, 17.8, 17.8, 2, "B06", "" },
		{ -14517.39, -1903.53, -14530.22, -1887.45, -14539.64, -1894.89, -14529.07, -1908.14, 17.8, 17.8, 2, "B04", "" },
		{ -14530.22, -1887.45, -14540.71, -1874.04, -14550.16, -1881.43, -14539.64, -1894.89, 17.8, 18.16, 2, "B04", "" },
		{ -14540.71, -1874.04, -14592.45, -1807.86, -14601.9, -1815.25, -14550.16, -1881.43, 18.16, 22.39, 3.89, "B04", "d" },
		{ -14592.45, -1807.86, -14598.04, -1800.7, -14607.5, -1808.09, -14601.9, -1815.25, 22.39, 22.7, 4.2, "B04", "d" },
		{ -14598.04, -1800.7, -14610.8, -1784.38, -14610.25, -1804.57, -14607.5, -1808.09, 22.7, 22.8, 4.3, "B04", "d" },
		{ -14610.8, -1784.38, -14617.45, -1793.93, -14610.25, -1804.57, -14610.25, -1804.57, 22.8, 22.8, 2, "B04", "" },
		{ -14617.45, -1793.93, -14627.87, -1808.86, -14618.02, -1815.72, -14610.25, -1804.57, 22.8, 22.39, 4.3, "B04", "d" },
		{ -14627.87, -1808.86, -14660.52, -1855.7, -14650.68, -1862.57, -14618.02, -1815.72, 22.39, 18.41, 3.89, "B04", "d" },
		{ -14660.52, -1855.7, -14689.12, -1896.72, -14679.28, -1903.59, -14650.68, -1862.57, 18.41, 14.88, 6.16, "B04", "d" },
		{ -14689.12, -1896.72, -14695.26, -1905.53, -14685.41, -1912.39, -14679.28, -1903.59, 14.88, 14.44, 2.63, "B04", "d" },
		{ -14695.26, -1905.53, -14715.24, -1934.18, -14700.89, -1934.59, -14685.41, -1912.39, 14.44, 14.3, 2, "B04", "" },
		{ -14715.24, -1934.18, -14698.15, -1961.94, -14687.93, -1955.65, -14700.89, -1934.59, 14.3, 14.24, 2, "B04", "" },
		{ -14698.15, -1961.94, -14639.47, -2057.31, -14629.36, -2050.84, -14687.93, -1955.65, 14.24, 12.31, 2, "B04", "" },
		{ -14639.47, -2057.31, -14625.52, -2078.34, -14617.53, -2068.67, -14629.36, -2050.84, 12.31, 11.86, 2, "B04", "" },
		{ -14625.52, -2078.34, -14618.66, -2087.3, -14617.53, -2068.67, -14617.53, -2068.67, 11.86, 11.8, 2, "B04", "" },
		{ -14618.66, -2087.3, -14609.94, -2071.47, -14616.95, -2067.61, -14617.53, -2068.67, 11.8, 11.86, 2, "B04", "" },
		{ -14609.94, -2071.47, -14570.54, -1999.99, -14577.55, -1996.13, -14616.95, -2067.61, 11.86, 14.8, 2.55, "B04", "d" },
		{ -14570.54, -1999.99, -14531.33, -1928.82, -14538.34, -1924.96, -14577.55, -1996.13, 14.8, 17.73, 5.48, "B04", "d" },
		{ -14531.33, -1928.82, -14517.39, -1903.53, -14529.07, -1908.14, -14538.34, -1924.96, 17.73, 17.8, 2, "B04", "" },
		{ -14634, -1754.71, -14652.74, -1730.75, -14662.19, -1738.14, -14648.91, -1755.12, 22.8, 22.73, 2, "B13", "" },
		{ -14652.74, -1730.75, -14662.24, -1718.6, -14671.69, -1725.99, -14662.19, -1738.14, 22.73, 22.13, 2, "B13", "" },
		{ -14662.24, -1718.6, -14708.55, -1659.35, -14717.87, -1666.92, -14671.69, -1725.99, 22.13, 17.42, 6.13, "B13", "d" },
		{ -14708.55, -1659.35, -14728.17, -1636.12, -14737.05, -1644.2, -14717.87, -1666.92, 17.42, 15.46, 2, "B13", "" },
		{ -14728.17, -1636.12, -14749.47, -1614.41, -14757.88, -1622.97, -14737.05, -1644.2, 15.46, 13.49, 2, "B13", "" },
		{ -14749.47, -1614.41, -14806.19, -1560.76, -14814.16, -1569.74, -14757.88, -1622.97, 13.49, 8.56, 2, "B13", "" },
		{ -14806.19, -1560.76, -14820.23, -1549.07, -14827.32, -1558.77, -14814.16, -1569.74, 8.56, 7.32, 2, "B13", "" },
		{ -14820.23, -1549.07, -14835.14, -1539.54, -14840.96, -1550.07, -14827.32, -1558.77, 7.32, 6.07, 2, "B13", "" },
		{ -14835.14, -1539.54, -14851.14, -1531.98, -14855.58, -1543.15, -14840.96, -1550.07, 6.07, 4.82, 2, "B13", "" },
		{ -14851.14, -1531.98, -14867.96, -1526.48, -14870.96, -1538.13, -14855.58, -1543.15, 4.82, 3.58, 4.32, "B13", "d" },
		{ -14867.96, -1526.48, -14885.34, -1523.15, -14886.86, -1535.08, -14870.96, -1538.13, 3.58, 2.33, 3.08, "B13", "d" },
		{ -14885.34, -1523.15, -14903.57, -1522, -14903.95, -1534, -14886.86, -1535.08, 2.33, 1.16, 2, "B13", "" },
		{ -14903.57, -1522, -14911.5, -1522, -14911.5, -1534, -14903.95, -1534, 1.16, 0.89, 2, "B13", "" },
		{ -14911.5, -1522, -14962, -1522, -14950, -1534, -14911.5, -1534, 0.89, 0.8, 2, "B13", "" },
		{ -14962, -1522, -14962, -1782, -14950, -1770, -14950, -1534, 0.8, 0.8, 2, "B13", "" },
		{ -14962, -1782, -14920.84, -1782, -14920.84, -1770, -14950, -1770, 0.8, 0.8, 2, "B13", "" },
		{ -14920.84, -1782, -14910.98, -1782, -14910.98, -1770, -14920.84, -1770, 0.8, 0.9, 2, "B13", "" },
		{ -14910.98, -1782, -14900.61, -1782, -14900.27, -1770, -14910.98, -1770, 0.9, 1.25, 2, "B13", "" },
		{ -14900.61, -1782, -14869.3, -1783.78, -14867.4, -1771.87, -14900.27, -1770, 1.25, 3.33, 2.83, "B13", "d" },
		{ -14869.3, -1783.78, -14847.47, -1789.55, -14843.4, -1778.22, -14867.4, -1771.87, 3.33, 4.83, 4.33, "B13", "d" },
		{ -14847.47, -1789.55, -14827.21, -1798.86, -14821.26, -1788.39, -14843.4, -1778.22, 4.83, 6.33, 2, "B13", "" },
		{ -14827.21, -1798.86, -14808.83, -1811.5, -14801.18, -1802.2, -14821.26, -1788.39, 6.33, 7.83, 2, "B13", "" },
		{ -14808.83, -1811.5, -14793.4, -1826.61, -14784.6, -1818.42, -14801.18, -1802.2, 7.83, 9.33, 2, "B13", "" },
		{ -14793.4, -1826.61, -14762.84, -1862.7, -14753.47, -1855.19, -14784.6, -1818.42, 9.33, 12.93, 2, "B13", "" },
		{ -14762.84, -1862.7, -14752.29, -1876.57, -14742.6, -1869.5, -14753.47, -1855.19, 12.93, 13.96, 2, "B13", "" },
		{ -14752.29, -1876.57, -14742.29, -1890.84, -14735.61, -1879.47, -14742.6, -1869.5, 13.96, 14.3, 2, "B13", "" },
		{ -14742.29, -1890.84, -14735.95, -1900.95, -14735.61, -1879.47, -14735.61, -1879.47, 14.3, 14.3, 2, "B13", "" },
		{ -14735.95, -1900.95, -14724.79, -1884.94, -14734.63, -1878.07, -14735.61, -1879.47, 14.3, 14.44, 2, "B13", "" },
		{ -14724.79, -1884.94, -14718.65, -1876.14, -14728.5, -1869.27, -14734.63, -1878.07, 14.44, 14.88, 2, "B13", "" },
		{ -14718.65, -1876.14, -14690.06, -1835.12, -14699.9, -1828.25, -14728.5, -1869.27, 14.88, 18.41, 2.41, "B13", "d" },
		{ -14690.06, -1835.12, -14657.4, -1788.27, -14667.24, -1781.41, -14699.9, -1828.25, 18.41, 22.39, 6.39, "B13", "d" },
		{ -14657.4, -1788.27, -14646.98, -1773.34, -14656.83, -1766.47, -14667.24, -1781.41, 22.39, 22.8, 2, "B13", "" },
		{ -14646.98, -1773.34, -14634, -1754.71, -14648.91, -1755.12, -14656.83, -1766.47, 22.8, 22.8, 2, "B13", "" },
		{ -14962, -1486, -14911.5, -1486, -14911.5, -1474, -14950, -1474, 0.8, 0.89, 2, "B18", "" },
		{ -14911.5, -1486, -14902.43, -1486, -14902.05, -1474, -14911.5, -1474, 0.89, 1.16, 2, "B18", "" },
		{ -14902.43, -1486, -14880.8, -1487.37, -14879.29, -1475.44, -14902.05, -1474, 1.16, 2.33, 2, "B18", "" },
		{ -14880.8, -1487.37, -14858.94, -1491.56, -14855.94, -1479.91, -14879.29, -1475.44, 2.33, 3.58, 3.08, "B18", "d" },
		{ -14858.94, -1491.56, -14837.8, -1498.46, -14833.36, -1487.29, -14855.94, -1479.91, 3.58, 4.82, 4.32, "B18", "d" },
		{ -14837.8, -1498.46, -14817.68, -1507.98, -14811.86, -1497.45, -14833.36, -1487.29, 4.82, 6.07, 2, "B18", "" },
		{ -14817.68, -1507.98, -14798.93, -1519.95, -14791.84, -1510.25, -14811.86, -1497.45, 6.07, 7.32, 2, "B18", "" },
		{ -14798.93, -1519.95, -14782.27, -1533.82, -14774.3, -1524.84, -14791.84, -1510.25, 7.32, 8.56, 2, "B18", "" },
		{ -14782.27, -1533.82, -14724.25, -1588.71, -14715.84, -1580.15, -14774.3, -1524.84, 8.56, 13.49, 5.49, "B18", "d" },
		{ -14724.25, -1588.71, -14701.53, -1611.86, -14692.65, -1603.78, -14715.84, -1580.15, 13.49, 15.46, 2.46, "B18", "d" },
		{ -14701.53, -1611.86, -14680.61, -1636.65, -14671.29, -1629.08, -14692.65, -1603.78, 15.46, 17.42, 4.42, "B18", "d" },
		{ -14680.61, -1636.65, -14633.88, -1696.42, -14624.43, -1689.03, -14671.29, -1629.08, 17.42, 22.13, 3.63, "B18", "d" },
		{ -14633.88, -1696.42, -14624.38, -1708.58, -14614.92, -1701.18, -14624.43, -1689.03, 22.13, 22.73, 4.23, "B18", "d" },
		{ -14624.38, -1708.58, -14612.46, -1723.82, -14613.01, -1703.63, -14614.92, -1701.18, 22.73, 22.8, 4.3, "B18", "d" },
		{ -14612.46, -1723.82, -14602.16, -1709.05, -14612.01, -1702.18, -14613.01, -1703.63, 22.8, 22.75, 4.3, "B18", "d" },
		{ -14602.16, -1709.05, -14566.26, -1657.55, -14576.1, -1650.68, -14612.01, -1702.18, 22.75, 20.8, 4.25, "B18", "d" },
		{ -14566.26, -1657.55, -14530.35, -1606.04, -14540.19, -1599.18, -14576.1, -1650.68, 20.8, 18.85, 2, "B18", "" },
		{ -14530.35, -1606.04, -14514.1, -1582.74, -14529.27, -1583.52, -14540.19, -1599.18, 18.85, 18.8, 2, "B18", "" },
		{ -14514.1, -1582.74, -14534.77, -1558.74, -14543.87, -1566.56, -14529.27, -1583.52, 18.8, 18.68, 2, "B18", "" },
		{ -14534.77, -1558.74, -14719.72, -1343.12, -14728.5, -1351.32, -14543.87, -1566.56, 18.68, 9.15, 10.68, "B18", "d" },
		{ -14719.72, -1343.12, -14744.33, -1318.87, -14752.57, -1327.6, -14728.5, -1351.32, 9.15, 7.95, 2, "B18", "" },
		{ -14744.33, -1318.87, -14805.02, -1263.94, -14812.84, -1273.05, -14752.57, -1327.6, 7.95, 5.18, 2, "B18", "" },
		{ -14805.02, -1263.94, -14817.24, -1254, -14824.32, -1263.7, -14812.84, -1273.05, 5.18, 4.6, 4.68, "B18", "d" },
		{ -14817.24, -1254, -14830.03, -1245.65, -14836.06, -1256.05, -14824.32, -1263.7, 4.6, 4.03, 4.1, "B18", "d" },
		{ -14830.03, -1245.65, -14843.64, -1238.69, -14848.54, -1249.66, -14836.06, -1256.05, 4.03, 3.45, 3.53, "B18", "d" },
		{ -14843.64, -1238.69, -14857.9, -1233.2, -14861.62, -1244.62, -14848.54, -1249.66, 3.45, 2.87, 2.95, "B18", "d" },
		{ -14857.9, -1233.2, -14872.65, -1229.23, -14875.16, -1240.98, -14861.62, -1244.62, 2.87, 2.3, 2.37, "B18", "d" },
		{ -14872.65, -1229.23, -14887.59, -1226.85, -14888.74, -1238.82, -14875.16, -1240.98, 2.3, 1.72, 2, "B18", "" },
		{ -14887.59, -1226.85, -14911.82, -1226, -14912.03, -1238, -14888.74, -1238.82, 1.72, 0.89, 2, "B18", "" },
		{ -14911.82, -1226, -14962, -1226, -14950, -1238, -14912.03, -1238, 0.89, 0.8, 2, "B18", "" },
		{ -14962, -1226, -14962, -1486, -14950, -1474, -14950, -1238, 0.8, 0.8, 2, "B18", "" },
		{ -14113.34, -1774.87, -14099.45, -1776.01, -14092.95, -1764.44, -14092.95, -1764.44, 8.8, 8.74, 2, "B03", "" },
		{ -14099.45, -1776.01, -14084.99, -1777.04, -14084.14, -1765.07, -14092.95, -1764.44, 8.74, 8.21, 3.24, "B03", "d" },
		{ -14084.99, -1777.04, -14029.94, -1780.96, -14029.3, -1768.98, -14084.14, -1765.07, 8.21, 4.23, 2.71, "B03", "d" },
		{ -14029.94, -1780.96, -14000.74, -1782, -14000.53, -1770, -14029.3, -1768.98, 4.23, 2.05, 2, "B03", "" },
		{ -14000.74, -1782, -13990.5, -1782, -13990.5, -1770, -14000.53, -1770, 2.05, 1.36, 2, "B03", "" },
		{ -13990.5, -1782, -13979.94, -1782, -13979.94, -1770, -13990.5, -1770, 1.36, 0.94, 2, "B03", "" },
		{ -13979.94, -1782, -13932, -1782, -13946, -1770, -13979.94, -1770, 0.94, 0.8, 2, "B03", "" },
		{ -13932, -1782, -13932, -1545.66, -13946, -1570.97, -13946, -1770, 0.8, 0.8, 2, "B03", "" },
		{ -13932, -1545.66, -13945.21, -1555.45, -13946, -1570.97, -13946, -1570.97, 0.8, 0.8, 2, "B03", "" },
		{ -13945.21, -1555.45, -13954.72, -1562.49, -13947.5, -1572.08, -13946, -1570.97, 0.8, 0.98, 2, "B03", "" },
		{ -13954.72, -1562.49, -13982.27, -1583.56, -13974.44, -1592.68, -13947.5, -1572.08, 0.98, 2.05, 2, "B03", "" },
		{ -13982.27, -1583.56, -14005.02, -1605.46, -13996.28, -1613.71, -13974.44, -1592.68, 2.05, 3.05, 2, "B03", "" },
		{ -14005.02, -1605.46, -14014.81, -1616.9, -14005.33, -1624.28, -13996.28, -1613.71, 3.05, 3.55, 2, "B03", "" },
		{ -14014.81, -1616.9, -14030.53, -1639.09, -14020.49, -1645.69, -14005.33, -1624.28, 3.55, 4.41, 2, "B03", "" },
		{ -14030.53, -1639.09, -14103.57, -1758.81, -14092.95, -1764.44, -14020.49, -1645.69, 4.41, 8.62, 3.12, "B03", "d" },
		{ -14103.57, -1758.81, -14109.78, -1769.02, -14092.95, -1764.44, -14092.95, -1764.44, 8.62, 8.8, 2, "B03", "" },
		{ -14109.78, -1769.02, -14113.34, -1774.87, -14092.95, -1764.44, -14092.95, -1764.44, 8.8, 8.8, 2, "B03", "" },
		{ -14323.85, -1703.51, -14298.92, -1717.66, -14293.21, -1707.1, -14317.5, -1693.32, 16.3, 16.28, 3.55, "B12", "d" },
		{ -14298.92, -1717.66, -14285.24, -1724.68, -14279.89, -1713.94, -14293.21, -1707.1, 16.28, 15.81, 3.53, "B12", "d" },
		{ -14285.24, -1724.68, -14243.96, -1744.68, -14239.07, -1733.71, -14279.89, -1713.94, 15.81, 12.82, 3.06, "B12", "d" },
		{ -14243.96, -1744.68, -14227.77, -1751.29, -14223.6, -1740.03, -14239.07, -1733.71, 12.82, 11.6, 2, "B12", "" },
		{ -14227.77, -1751.29, -14200.46, -1760.36, -14197, -1748.86, -14223.6, -1740.03, 11.6, 9.65, 2, "B12", "" },
		{ -14200.46, -1760.36, -14185.25, -1764.46, -14182.44, -1752.79, -14197, -1748.86, 9.65, 8.91, 2, "B12", "" },
		{ -14185.25, -1764.46, -14158.91, -1770.04, -14159.1, -1757.74, -14182.44, -1752.79, 8.91, 8.8, 2, "B12", "" },
		{ -14158.91, -1770.04, -14153.06, -1770.89, -14159.1, -1757.74, -14159.1, -1757.74, 8.8, 8.8, 2, "B12", "" },
		{ -14153.06, -1770.89, -14140.53, -1750.31, -14150.79, -1744.07, -14159.1, -1757.74, 8.8, 8.8, 2, "B12", "" },
		{ -14140.53, -1750.31, -14134.31, -1740.08, -14144.56, -1733.84, -14150.79, -1744.07, 8.8, 8.62, 2, "B12", "" },
		{ -14134.31, -1740.08, -14060.62, -1619.29, -14070.65, -1612.69, -14144.56, -1733.84, 8.62, 4.41, 2, "B12", "" },
		{ -14060.62, -1619.29, -14043.23, -1594.74, -14052.71, -1587.36, -14070.65, -1612.69, 4.41, 3.55, 2, "B12", "" },
		{ -14043.23, -1594.74, -14031.24, -1580.74, -14039.98, -1572.49, -14052.71, -1587.36, 3.55, 3.05, 2, "B12", "" },
		{ -14031.24, -1580.74, -14005.77, -1556.2, -14013.6, -1547.09, -14039.98, -1572.49, 3.05, 2.05, 2, "B12", "" },
		{ -14005.77, -1556.2, -13976.36, -1533.73, -13996.74, -1534.2, -14013.6, -1547.09, 2.05, 0.98, 2, "B12", "" },
		{ -13976.36, -1533.73, -13966.64, -1526.53, -13996.74, -1534.2, -13996.74, -1534.2, 0.98, 0.8, 2, "B12", "" },
		{ -13966.64, -1526.53, -13960.53, -1522, -13996.74, -1534.2, -13996.74, -1534.2, 0.8, 0.8, 2, "B12", "" },
		{ -13960.53, -1522, -13967.09, -1522, -13996.74, -1534.2, -13996.74, -1534.2, 0.8, 0.8, 2, "B12", "" },
		{ -13967.09, -1522, -13977.9, -1522, -13996.74, -1534.2, -13996.74, -1534.2, 0.8, 0.95, 2, "B12", "" },
		{ -13977.9, -1522, -14015.13, -1522.39, -14014.56, -1534.39, -13996.74, -1534.2, 0.95, 2.87, 2, "B12", "" },
		{ -14015.13, -1522.39, -14140.79, -1533, -14140.12, -1544.99, -14014.56, -1534.39, 2.87, 9.76, 6.01, "B12", "d" },
		{ -14140.79, -1533, -14179.3, -1534.02, -14179.54, -1546.03, -14140.12, -1544.99, 9.76, 11.78, 2, "B12", "" },
		{ -14179.3, -1534.02, -14199.52, -1532.69, -14200.86, -1544.62, -14179.54, -1546.03, 11.78, 12.8, 2, "B12", "" },
		{ -14199.52, -1532.69, -14238.15, -1526.54, -14240.76, -1538.28, -14200.86, -1544.62, 12.8, 14.83, 2, "B12", "" },
		{ -14238.15, -1526.54, -14275.75, -1515.74, -14279.59, -1527.12, -14240.76, -1538.28, 14.83, 16.77, 4.02, "B12", "d" },
		{ -14275.75, -1515.74, -14285.39, -1511.98, -14289.89, -1523.11, -14279.59, -1527.12, 16.77, 16.98, 4.23, "B12", "d" },
		{ -14285.39, -1511.98, -14304.14, -1504.13, -14302.55, -1517.81, -14289.89, -1523.11, 16.98, 17, 4.25, "B12", "d" },
		{ -14304.14, -1504.13, -14345.44, -1579.07, -14338.43, -1582.93, -14302.55, -1517.81, 17, 17, 4.25, "B12", "d" },
		{ -14345.44, -1579.07, -14387.25, -1654.95, -14375.18, -1649.62, -14338.43, -1582.93, 17, 17, 4.25, "B12", "d" },
		{ -14387.25, -1654.95, -14374.27, -1666.47, -14366.51, -1657.32, -14375.18, -1649.62, 17, 17, 4.25, "B12", "d" },
		{ -14374.27, -1666.47, -14353.63, -1683.19, -14346.46, -1673.55, -14366.51, -1657.32, 17, 16.46, 4.25, "B12", "d" },
		{ -14353.63, -1683.19, -14323.85, -1703.51, -14317.5, -1693.32, -14346.46, -1673.55, 16.46, 16.3, 3.71, "B12", "d" },
		{ -14468.33, -1579.76, -14459.26, -1589.38, -14450.77, -1580.9, -14452.98, -1578.55, 18.8, 18.8, 2, "B02", "" },
		{ -14459.26, -1589.38, -14446.8, -1601.15, -14438.65, -1592.34, -14450.77, -1580.9, 18.8, 18.67, 2, "B02", "" },
		{ -14446.8, -1601.15, -14420.55, -1624.91, -14412.5, -1616.02, -14438.65, -1592.34, 18.67, 17.08, 2, "B02", "" },
		{ -14420.55, -1624.91, -14405.58, -1638.47, -14405.72, -1622.15, -14412.5, -1616.02, 17.08, 17, 2, "B02", "" },
		{ -14405.58, -1638.47, -14366.46, -1567.49, -14373.47, -1563.63, -14405.72, -1622.15, 17, 17, 2, "B02", "" },
		{ -14366.98, -1567.2, -14326.57, -1494.44, -14339.06, -1501.19, -14373.47, -1563.63, 17, 17, 2, "B02", "" },
		{ -14326.57, -1494.44, -14345.32, -1485.47, -14350.64, -1495.57, -14339.06, -1501.19, 17, 17, 2, "B02", "" },
		{ -14345.04, -1484.95, -14362.22, -1475.13, -14368.41, -1485.41, -14350.64, -1495.57, 17, 16.79, 2, "B02", "" },
		{ -14362.22, -1475.13, -14378.94, -1464.53, -14385.71, -1474.45, -14368.41, -1485.41, 16.79, 16.6, 2, "B02", "" },
		{ -14379.25, -1465, -14391.04, -1456.12, -14387.66, -1473.01, -14385.71, -1474.45, 16.6, 16.6, 2, "B02", "" },
		{ -14391.04, -1456.12, -14403.87, -1477.72, -14394.08, -1483.64, -14387.66, -1473.01, 16.6, 16.71, 2, "B02", "" },
		{ -14404.35, -1477.43, -14429.02, -1518.25, -14418.75, -1524.46, -14394.08, -1483.64, 16.71, 17.82, 2, "B02", "" },
		{ -14429.02, -1518.25, -14449.46, -1552.06, -14439.36, -1558.55, -14418.75, -1524.46, 17.82, 18.72, 2, "B02", "" },
		{ -14449.46, -1552.06, -14468.33, -1579.76, -14452.98, -1578.55, -14439.36, -1558.55, 18.72, 18.8, 2, "B02", "" },
		{ -14962, -1190, -14911.18, -1190, -14910.97, -1178, -14950, -1178, 0.8, 0.89, 2, "B21", "" },
		{ -14911.18, -1190, -14884.11, -1190.95, -14882.95, -1178.98, -14910.97, -1178, 0.89, 1.72, 2, "B21", "" },
		{ -14884.11, -1190.95, -14865.13, -1193.97, -14862.62, -1182.22, -14882.95, -1178.98, 1.72, 2.3, 2, "B21", "" },
		{ -14865.13, -1193.97, -14846.72, -1198.92, -14843, -1187.5, -14862.62, -1182.22, 2.3, 2.87, 2.37, "B21", "d" },
		{ -14846.72, -1198.92, -14828.92, -1205.77, -14824.02, -1194.8, -14843, -1187.5, 2.87, 3.45, 2.95, "B21", "d" },
		{ -14828.92, -1205.77, -14811.95, -1214.47, -14805.92, -1204.07, -14824.02, -1194.8, 3.45, 4.03, 2, "B21", "" },
		{ -14811.95, -1214.47, -14795.98, -1224.88, -14788.9, -1215.18, -14805.92, -1204.07, 4.03, 4.6, 2, "B21", "" },
		{ -14795.98, -1224.88, -14781.56, -1236.62, -14773.74, -1227.51, -14788.9, -1215.18, 4.6, 5.18, 2, "B21", "" },
		{ -14781.56, -1236.62, -14719.61, -1292.69, -14711.37, -1283.96, -14773.74, -1227.51, 5.18, 7.95, 2, "B21", "" },
		{ -14719.61, -1292.69, -14693.38, -1318.54, -14684.6, -1310.34, -14711.37, -1283.96, 7.95, 9.15, 2, "B21", "" },
		{ -14693.38, -1318.54, -14507.47, -1535.28, -14498.37, -1527.46, -14684.6, -1310.34, 9.15, 18.68, 9.18, "B21", "d" },
		{ -14507.47, -1535.28, -14493.02, -1552.06, -14494.13, -1532.38, -14498.37, -1527.46, 18.68, 18.8, 4.05, "B21", "d" },
		{ -14493.02, -1552.06, -14479.76, -1532.6, -14489.86, -1526.11, -14494.13, -1532.38, 18.8, 18.72, 4.05, "B21", "d" },
		{ -14479.76, -1532.6, -14459.83, -1499.63, -14470.1, -1493.42, -14489.86, -1526.11, 18.72, 17.82, 3.97, "B21", "d" },
		{ -14459.83, -1499.63, -14435.17, -1458.81, -14445.44, -1452.6, -14470.1, -1493.42, 17.82, 16.71, 3.07, "B21", "d" },
		{ -14435.17, -1458.81, -14419.75, -1433.29, -14435.24, -1435.74, -14445.44, -1452.6, 16.71, 16.6, 2, "B21", "" },
		{ -14419.75, -1433.29, -14425.26, -1428.67, -14435.24, -1435.74, -14435.24, -1435.74, 16.6, 16.6, 2, "B21", "" },
		{ -14425.26, -1428.67, -14445.84, -1409.13, -14454.17, -1417.77, -14435.24, -1435.74, 16.6, 16.5, 2, "B21", "" },
		{ -14445.84, -1409.13, -14485.06, -1370.74, -14493.64, -1379.14, -14454.17, -1417.77, 16.5, 15.29, 2, "B21", "" },
		{ -14485.06, -1370.74, -14509.75, -1344.45, -14518.84, -1352.3, -14493.64, -1379.14, 15.29, 14.51, 2, "B21", "" },
		{ -14509.75, -1344.45, -14532.17, -1316.22, -14541.72, -1323.49, -14518.84, -1352.3, 14.51, 13.73, 5.01, "B21", "d" },
		{ -14532.17, -1316.22, -14719.54, -1059.55, -14728.94, -1067.02, -14541.72, -1323.49, 13.73, 6.62, 8.48, "B21", "d" },
		{ -14719.54, -1059.55, -14741.44, -1034.21, -14750.21, -1042.42, -14728.94, -1067.02, 6.62, 5.84, 2, "B21", "" },
		{ -14741.44, -1034.21, -14807.2, -969.32, -14815.33, -978.15, -14750.21, -1042.42, 5.84, 3.75, 5.34, "B21", "d" },
		{ -14807.2, -969.32, -14820.94, -957.5, -14828.18, -967.1, -14815.33, -978.15, 3.75, 3.3, 3.25, "B21", "d" },
		{ -14820.94, -957.5, -14835.66, -947.83, -14841.6, -958.29, -14828.18, -967.1, 3.3, 2.86, 2.8, "B21", "d" },
		{ -14835.66, -947.83, -14851.49, -940.14, -14856.03, -951.27, -14841.6, -958.29, 2.86, 2.41, 2.36, "B21", "d" },
		{ -14851.49, -940.14, -14868.17, -934.56, -14871.24, -946.19, -14856.03, -951.27, 2.41, 1.97, 2, "B21", "" },
		{ -14868.17, -934.56, -14885.44, -931.18, -14886.99, -943.1, -14871.24, -946.19, 1.97, 1.52, 2, "B21", "" },
		{ -14885.44, -931.18, -14903.58, -930, -14903.97, -942, -14886.99, -943.1, 1.52, 1.08, 2, "B21", "" },
		{ -14903.58, -930, -14920, -930, -14920, -942, -14903.97, -942, 1.08, 0.8, 2, "B21", "" },
		{ -14920, -930, -14962, -930, -14950, -942, -14920, -942, 0.8, 0.8, 2, "B21", "" },
		{ -14962, -930, -14962, -1190, -14950, -1178, -14950, -942, 0.8, 0.8, 2, "B21", "" },
		{ -14442.11, -2247.96, -14461.37, -2245.54, -14463.49, -2257.37, -14459.2, -2257.91, 3.3, 3.45, 2.95, "B24", "d" },
		{ -14461.37, -2245.54, -14481.47, -2240.84, -14484.81, -2252.39, -14463.49, -2257.37, 3.45, 4.29, 3.79, "B24", "d" },
		{ -14481.47, -2240.84, -14501.14, -2234.02, -14505.77, -2245.12, -14484.81, -2252.39, 4.29, 5.25, 4.75, "B24", "d" },
		{ -14501.14, -2234.02, -14529.11, -2220.26, -14534.79, -2230.84, -14505.77, -2245.12, 5.25, 6.76, 2, "B24", "" },
		{ -14529.11, -2220.26, -14546.64, -2210.05, -14553.06, -2220.19, -14534.79, -2230.84, 6.76, 7.73, 2, "B24", "" },
		{ -14546.64, -2210.05, -14563.4, -2198.54, -14570.56, -2208.18, -14553.06, -2220.19, 7.73, 8.7, 2, "B24", "" },
		{ -14563.4, -2198.54, -14579.25, -2185.84, -14587.1, -2194.92, -14570.56, -2208.18, 8.7, 9.67, 2, "B24", "" },
		{ -14579.25, -2185.84, -14594.12, -2171.99, -14602.62, -2180.46, -14587.1, -2194.92, 9.67, 10.64, 2, "B24", "" },
		{ -14594.12, -2171.99, -14607.7, -2157.31, -14616.65, -2165.3, -14602.62, -2180.46, 10.64, 11.56, 2, "B24", "" },
		{ -14607.7, -2157.31, -14617.02, -2146.47, -14626.14, -2154.26, -14616.65, -2165.3, 11.56, 11.8, 2, "B24", "" },
		{ -14617.02, -2146.47, -14634.21, -2126.23, -14643.55, -2133.77, -14626.14, -2154.26, 11.8, 11.8, 2, "B24", "" },
		{ -14634.21, -2126.23, -14654.85, -2099.25, -14664.63, -2106.22, -14643.55, -2133.77, 11.8, 11.86, 2, "B24", "" },
		{ -14654.85, -2099.25, -14669.81, -2076.69, -14679.92, -2083.16, -14664.63, -2106.22, 11.86, 12.31, 2, "B24", "" },
		{ -14669.81, -2076.69, -14728.81, -1980.8, -14738.32, -1988.26, -14679.92, -2083.16, 12.31, 14.24, 2, "B24", "" },
		{ -14728.81, -1980.8, -14737.69, -1966.38, -14738.32, -1988.26, -14738.32, -1988.26, 14.24, 14.3, 2, "B24", "" },
		{ -14737.69, -1966.38, -14742.58, -1973.39, -14738.32, -1988.26, -14738.32, -1988.26, 14.3, 14.3, 2, "B24", "" },
		{ -14742.58, -1973.39, -14752.77, -1988, -14742.92, -1994.87, -14738.32, -1988.26, 14.3, 13.9, 2, "B24", "" },
		{ -14752.77, -1988, -14808.27, -2067.62, -14798.75, -2074.96, -14742.92, -1994.87, 13.9, 7.42, 2, "B24", "" },
		{ -14808.27, -2067.62, -14821.41, -2083.07, -14813.02, -2091.73, -14798.75, -2074.96, 7.42, 6.21, 2, "B24", "" },
		{ -14821.41, -2083.07, -14837.95, -2096.26, -14831.37, -2106.36, -14813.02, -2091.73, 6.21, 5, 2, "B24", "" },
		{ -14837.95, -2096.26, -14856.7, -2106.03, -14852.17, -2117.21, -14831.37, -2106.36, 5, 3.79, 4.5, "B24", "d" },
		{ -14856.7, -2106.03, -14876.96, -2112.05, -14874.65, -2123.88, -14852.17, -2117.21, 3.79, 2.58, 3.29, "B24", "d" },
		{ -14876.96, -2112.05, -14897.14, -2114, -14896.56, -2126, -14874.65, -2123.88, 2.58, 1.4, 2, "B24", "" },
		{ -14897.14, -2114, -14909, -2114, -14909, -2126, -14896.56, -2126, 1.4, 0.95, 2, "B24", "" },
		{ -14909, -2114, -14920, -2114, -14920, -2126, -14909, -2126, 0.95, 0.8, 2, "B24", "" },
		{ -14920, -2114, -14962, -2114, -14950, -2126, -14920, -2126, 0.8, 0.8, 2, "B24", "" },
		{ -14962, -2114, -14962, -2374, -14950, -2362, -14950, -2126, 0.8, 0.8, 2, "B24", "" },
		{ -14962, -2374, -14460.87, -2374, -14472.78, -2362, -14950, -2362, 0.8, 0.8, 2, "B24", "" },
		{ -14460.87, -2374, -14460.47, -2321.31, -14472.47, -2320.94, -14472.78, -2362, 0.8, 0.92, 2, "B24", "" },
		{ -14460.47, -2321.31, -14459.87, -2310.26, -14471.82, -2308.95, -14472.47, -2320.94, 0.92, 1.27, 2, "B24", "" },
		{ -14459.87, -2310.26, -14456.4, -2289.29, -14468.13, -2286.68, -14471.82, -2308.95, 1.27, 2.28, 2, "B24", "" },
		{ -14456.4, -2289.29, -14450.65, -2268.81, -14462.03, -2264.94, -14468.13, -2286.68, 2.28, 3.16, 2.66, "B24", "d" },
		{ -14450.65, -2268.81, -14442.64, -2248.92, -14459.2, -2257.91, -14462.03, -2264.94, 3.16, 3.3, 2.8, "B24", "d" },
		{ -14442.64, -2248.92, -14442.11, -2247.96, -14459.2, -2257.91, -14459.2, -2257.91, 3.3, 3.3, 2, "B24", "" },
		{ -14758.33, -1933.03, -14772.3, -1910.74, -14782.31, -1917.38, -14772.71, -1932.68, 14.3, 14.3, 2, "B09", "" },
		{ -14772.3, -1910.74, -14781.37, -1897.81, -14791.06, -1904.88, -14782.31, -1917.38, 14.3, 13.96, 2, "B09", "" },
		{ -14781.37, -1897.81, -14790.92, -1885.24, -14800.29, -1892.75, -14791.06, -1904.88, 13.96, 12.93, 2, "B09", "" },
		{ -14790.92, -1885.24, -14819.78, -1851.15, -14828.58, -1859.34, -14800.29, -1892.75, 12.93, 9.33, 2, "B09", "" },
		{ -14819.78, -1851.15, -14831.79, -1839.4, -14839.44, -1848.7, -14828.58, -1859.34, 9.33, 7.83, 2, "B09", "" },
		{ -14831.79, -1839.4, -14845.05, -1830.28, -14851, -1840.75, -14839.44, -1848.7, 7.83, 6.33, 4.83, "B09", "d" },
		{ -14845.05, -1830.28, -14859.67, -1823.57, -14863.74, -1834.9, -14851, -1840.75, 6.33, 4.83, 3.33, "B09", "d" },
		{ -14859.67, -1823.57, -14874.98, -1819.52, -14876.87, -1831.43, -14863.74, -1834.9, 4.83, 3.33, 2, "B09", "" },
		{ -14874.98, -1819.52, -14901.63, -1818, -14901.97, -1830, -14876.87, -1831.43, 3.33, 1.25, 2, "B09", "" },
		{ -14901.63, -1818, -14910.98, -1818, -14910.98, -1830, -14901.97, -1830, 1.25, 0.9, 2, "B09", "" },
		{ -14910.98, -1818, -14920.84, -1818, -14920.84, -1830, -14910.98, -1830, 0.9, 0.8, 2, "B09", "" },
		{ -14920.84, -1818, -14962, -1818, -14950, -1830, -14920.84, -1830, 0.8, 0.8, 2, "B09", "" },
		{ -14962, -1818, -14962, -2078, -14950, -2066, -14950, -1830, 0.8, 0.8, 2, "B09", "" },
		{ -14962, -2078, -14920, -2078, -14920, -2066, -14950, -2066, 0.8, 0.8, 2, "B09", "" },
		{ -14920, -2078, -14909, -2078, -14909, -2066, -14920, -2066, 0.8, 0.95, 2, "B09", "" },
		{ -14909, -2078, -14898.88, -2078, -14899.46, -2066, -14909, -2066, 0.95, 1.4, 2, "B09", "" },
		{ -14898.88, -2078, -14883.88, -2076.55, -14886.19, -2064.72, -14899.46, -2066, 1.4, 2.58, 2, "B09", "" },
		{ -14883.88, -2076.55, -14870.27, -2072.51, -14874.79, -2061.33, -14886.19, -2064.72, 2.58, 3.79, 2, "B09", "" },
		{ -14870.27, -2072.51, -14857.67, -2065.94, -14864.25, -2055.84, -14874.79, -2061.33, 3.79, 5, 2, "B09", "" },
		{ -14857.67, -2065.94, -14846.57, -2057.09, -14854.96, -2048.43, -14864.25, -2055.84, 5, 6.21, 3.21, "B09", "d" },
		{ -14846.57, -2057.09, -14836.81, -2045.62, -14846.33, -2038.28, -14854.96, -2048.43, 6.21, 7.42, 4.42, "B09", "d" },
		{ -14836.81, -2045.62, -14782.3, -1967.42, -14792.14, -1960.55, -14846.33, -2038.28, 7.42, 13.9, 2, "B09", "" },
		{ -14782.3, -1967.42, -14772.11, -1952.8, -14781.95, -1945.93, -14792.14, -1960.55, 13.9, 14.3, 2, "B09", "" },
		{ -14772.11, -1952.8, -14758.33, -1933.03, -14772.71, -1932.68, -14781.95, -1945.93, 14.3, 14.3, 2, "B09", "" },
		{ -13986.95, -657.58, -13986.44, -657.55, -13968.87, -646.24, -13968.87, -646.24, 0.8, 0.8, 2, "B05", "" },
		{ -13986.44, -657.55, -13965.12, -658.4, -13964.09, -646.43, -13968.87, -646.24, 0.8, 0.61, 2, "B05", "" },
		{ -13965.12, -658.4, -13944.09, -661.16, -13941.98, -649.33, -13964.09, -646.43, 0.61, 0.18, 2, "B05", "" },
		{ -13944.09, -661.16, -13923.41, -665.83, -13920.23, -654.25, -13941.98, -649.33, 0.18, -0.25, 2, "B05", "" },
		{ -13923.41, -665.83, -13903.23, -672.36, -13899.02, -661.11, -13920.23, -654.25, -0.25, -0.69, 2, "B05", "" },
		{ -13903.23, -672.36, -13883.94, -680.61, -13878.86, -669.74, -13899.02, -661.11, -0.69, -1.12, 2, "B05", "" },
		{ -13883.94, -680.61, -13853.2, -696.23, -13847.33, -685.75, -13878.86, -669.74, -1.12, -1.86, 2, "B05", "" },
		{ -13853.2, -696.23, -13834.97, -707.42, -13828.2, -697.5, -13847.33, -685.75, -1.86, -2.2, 2, "B05", "" },
		{ -13834.53, -706.78, -13819.2, -718.58, -13819.77, -703.87, -13828.2, -697.5, -2.2, -2.2, 2, "B05", "" },
		{ -13819.2, -718.58, -13778.38, -643.73, -13784.71, -640.25, -13819.77, -703.87, -2.2, -2.2, 2, "B05", "" },
		{ -13777.7, -644.11, -13734.45, -565.63, -13746.68, -571.25, -13784.71, -640.25, -2.2, -2.2, 2, "B05", "" },
		{ -13734.45, -565.63, -13755.76, -548.74, -13763.21, -558.14, -13746.68, -571.25, -2.2, -2.08, 2, "B05", "" },
		{ -13755.76, -548.74, -13788.85, -522.51, -13796.13, -532.04, -13763.21, -558.14, -2.08, -1.31, 2, "B05", "" },
		{ -13788.85, -522.51, -13812.23, -505.3, -13819.02, -515.21, -13796.13, -532.04, -1.31, -0.77, 2, "B05", "" },
		{ -13812.23, -505.3, -13881.95, -460.97, -13888.37, -471.11, -13819.02, -515.21, -0.77, 0.73, 2, "B05", "" },
		{ -13881.95, -460.97, -13896.66, -451.68, -13889.63, -470.31, -13888.37, -471.11, 0.73, 0.8, 2, "B05", "" },
		{ -13896.66, -451.68, -13899.13, -461.02, -13889.63, -470.31, -13889.63, -470.31, 0.8, 0.8, 2, "B05", "" },
		{ -13899.13, -461.02, -13905.41, -479.27, -13894.27, -483.77, -13889.63, -470.31, 0.8, 0.8, 2, "B05", "" },
		{ -13905.41, -479.27, -13960.84, -598.07, -13949.91, -603.02, -13894.27, -483.77, 0.8, 0.8, 2, "B05", "" },
		{ -13960.84, -598.07, -13986.95, -657.58, -13968.87, -646.24, -13949.91, -603.02, 0.8, 0.8, 2, "B05", "" },
		{ -13800.21, -734.69, -13786.6, -747.08, -13778.15, -738.55, -13788.17, -729.42, -2.2, -2.2, 2, "B07", "" },
		{ -13786.6, -747.08, -13772.4, -762.36, -13763.47, -754.33, -13778.15, -738.55, -2.2, -2.4, 2, "B07", "" },
		{ -13772.4, -762.36, -13741.83, -797.55, -13732.6, -789.87, -13763.47, -754.33, -2.4, -2.93, 2, "B07", "" },
		{ -13741.83, -797.55, -13718.63, -826.69, -13708.92, -819.62, -13732.6, -789.87, -2.93, -3.35, 2, "B07", "" },
		{ -13718.63, -826.69, -13698.01, -857.72, -13687.88, -851.3, -13708.92, -819.62, -3.35, -3.77, 2, "B07", "" },
		{ -13698.01, -857.72, -13677.45, -891.75, -13674.68, -873.14, -13687.88, -851.3, -3.77, -4.2, 2, "B07", "" },
		{ -13677.45, -891.75, -13673.87, -897.69, -13674.68, -873.14, -13674.68, -873.14, -4.2, -4.2, 2, "B07", "" },
		{ -13673.87, -897.69, -13625.77, -804.69, -13636.4, -799.13, -13674.68, -873.14, -4.2, -4.45, 2, "B07", "" },
		{ -13625.77, -804.69, -13568.72, -696.98, -13584, -700.18, -13636.4, -799.13, -4.45, -4.7, 2, "B07", "" },
		{ -13568.72, -696.98, -13594.51, -676.54, -13601.97, -685.94, -13584, -700.18, -4.7, -4.64, 2, "B07", "" },
		{ -13594.51, -676.54, -13701.44, -591.79, -13708.89, -601.19, -13601.97, -685.94, -4.64, -2.26, 2, "B07", "" },
		{ -13701.44, -591.79, -13715.37, -580.74, -13714.89, -596.44, -13708.89, -601.19, -2.26, -2.2, 2, "B07", "" },
		{ -13715.37, -580.74, -13756.68, -655.69, -13749.67, -659.55, -13714.89, -596.44, -2.2, -2.2, 2, "B07", "" },
		{ -13756.68, -655.69, -13800.21, -734.69, -13788.17, -729.42, -13749.67, -659.55, -2.2, -2.2, 2, "B07", "" },
		{ -13652.03, -933.85, -13636.74, -959.15, -13626.47, -952.95, -13638.29, -933.39, -4.2, -4.2, 2, "B15", "" },
		{ -13636.74, -959.15, -13575.87, -1059.92, -13565.74, -1053.5, -13626.47, -952.95, -4.2, -2.48, 2, "B15", "" },
		{ -13575.87, -1059.92, -13556.54, -1089.02, -13546.83, -1081.95, -13565.74, -1053.5, -2.48, -1.93, 2, "B15", "" },
		{ -13556.54, -1089.02, -13534.78, -1116.36, -13525.55, -1108.68, -13546.83, -1081.95, -1.93, -1.39, 2, "B15", "" },
		{ -13534.78, -1116.36, -13498.39, -1158.24, -13489.67, -1149.98, -13525.55, -1108.68, -1.39, -0.55, 2.95, "B15", "d" },
		{ -13498.39, -1158.24, -13486.72, -1169.55, -13479.1, -1160.22, -13489.67, -1149.98, -0.55, -0.27, 3.23, "B15", "d" },
		{ -13486.72, -1169.55, -13473.95, -1178.27, -13468.04, -1167.78, -13479.1, -1160.22, -0.27, 0.01, 3.51, "B15", "d" },
		{ -13473.95, -1178.27, -13459.87, -1184.68, -13455.83, -1173.33, -13468.04, -1167.78, 0.01, 0.29, 3.79, "B15", "d" },
		{ -13459.87, -1184.68, -13444.91, -1188.61, -13442.86, -1176.74, -13455.83, -1173.33, 0.29, 0.57, 4.07, "B15", "d" },
		{ -13444.91, -1188.61, -13428.73, -1190, -13428.21, -1178, -13442.86, -1176.74, 0.57, 0.8, 4.3, "B15", "d" },
		{ -13428.73, -1190, -13387, -1190, -13399, -1178, -13428.21, -1178, 0.8, 0.8, 4.3, "B15", "d" },
		{ -13387, -1190, -13387, -1147.06, -13399, -1146.77, -13399, -1178, 0.8, 0.8, 4.3, "B15", "d" },
		{ -13387, -1147.06, -13386, -1126.38, -13397.95, -1125.22, -13399, -1146.77, 0.8, 0.58, 4.3, "B15", "d" },
		{ -13386, -1126.38, -13382.95, -1105.46, -13394.74, -1103.15, -13397.95, -1125.22, 0.58, 0.32, 4.08, "B15", "d" },
		{ -13382.95, -1105.46, -13377.9, -1084.93, -13389.42, -1081.5, -13394.74, -1103.15, 0.32, 0.06, 3.82, "B15", "d" },
		{ -13377.9, -1084.93, -13370.89, -1064.97, -13382.02, -1060.45, -13389.42, -1081.5, 0.06, -0.2, 3.56, "B15", "d" },
		{ -13370.89, -1064.97, -13362.18, -1046.18, -13372.94, -1040.87, -13382.02, -1060.45, -0.2, -0.46, 3.3, "B15", "d" },
		{ -13362.18, -1046.18, -13283.11, -895.27, -13293.74, -889.7, -13372.94, -1040.87, -0.46, -2.7, 3.04, "B15", "d" },
		{ -13283.11, -895.27, -13272.87, -875.72, -13289.8, -882.17, -13293.74, -889.7, -2.7, -2.7, 2, "B15", "" },
		{ -13272.87, -875.72, -13320.2, -857.93, -13324.87, -868.99, -13289.8, -882.17, -2.7, -2.7, 2, "B15", "" },
		{ -13320.2, -857.93, -13347.74, -845, -13353.16, -855.71, -13324.87, -868.99, -2.7, -2.7, 2, "B15", "" },
		{ -13347.74, -845, -13364.62, -835.81, -13370.69, -846.18, -13353.16, -855.71, -2.7, -2.86, 2, "B15", "" },
		{ -13364.62, -835.81, -13484.38, -760.66, -13490.95, -770.71, -13370.69, -846.18, -2.86, -4.21, 2, "B15", "" },
		{ -13484.38, -760.66, -13509.87, -743.28, -13516.93, -752.99, -13490.95, -770.71, -4.21, -4.5, 2, "B15", "" },
		{ -13509.87, -743.28, -13528.7, -728.7, -13536.1, -738.15, -13516.93, -752.99, -4.5, -4.7, 2, "B15", "" },
		{ -13528.7, -728.7, -13540.03, -719.72, -13536.18, -738.08, -13536.1, -738.15, -4.7, -4.7, 2, "B15", "" },
		{ -13540.03, -719.72, -13593.87, -821.39, -13583.24, -826.95, -13536.18, -738.08, -4.7, -4.45, 2, "B15", "" },
		{ -13593.87, -821.39, -13652.03, -933.85, -13638.29, -933.39, -13583.24, -826.95, -4.45, -4.2, 2, "B15", "" },
		{ -13889.67, -413.52, -13862.68, -430.56, -13856.26, -420.43, -13876.88, -407.4, 0.8, 0.73, 3.3, "B27", "d" },
		{ -13862.68, -430.56, -13791.89, -475.58, -13785.1, -465.67, -13856.26, -420.43, 0.73, -0.77, 3.23, "B27", "d" },
		{ -13791.89, -475.58, -13766.99, -493.89, -13759.71, -484.36, -13785.1, -465.67, -0.77, -1.31, 2, "B27", "" },
		{ -13766.99, -493.89, -13733.4, -520.52, -13725.95, -511.12, -13759.71, -484.36, -1.31, -2.08, 2, "B27", "" },
		{ -13733.4, -520.52, -13704.92, -543.09, -13697.47, -533.69, -13725.95, -511.12, -2.08, -2.2, 2, "B27", "" },
		{ -13704.92, -543.09, -13679.08, -563.58, -13671.63, -554.17, -13697.47, -533.69, -2.2, -2.26, 2, "B27", "" },
		{ -13679.08, -563.58, -13572.15, -648.32, -13564.7, -638.92, -13671.63, -554.17, -2.26, -4.64, 2, "B27", "" },
		{ -13572.15, -648.32, -13534.63, -678.06, -13527.17, -668.66, -13564.7, -638.92, -4.64, -4.7, 2, "B27", "" },
		{ -13534.63, -678.06, -13506.5, -700.36, -13499.1, -690.91, -13527.17, -668.66, -4.7, -4.7, 2, "B27", "" },
		{ -13506.5, -700.36, -13488.69, -714.14, -13481.63, -704.43, -13499.1, -690.91, -4.7, -4.5, 2, "B27", "" },
		{ -13488.69, -714.14, -13464.66, -730.54, -13458.09, -720.49, -13481.63, -704.43, -4.5, -4.21, 2, "B27", "" },
		{ -13464.66, -730.54, -13346.44, -804.73, -13340.37, -794.36, -13458.09, -720.49, -4.21, -2.86, 2, "B27", "" },
		{ -13346.44, -804.73, -13331.48, -812.86, -13326.06, -802.15, -13340.37, -794.36, -2.86, -2.7, 2, "B27", "" },
		{ -13331.48, -812.86, -13315.38, -820.42, -13316.83, -806.48, -13326.06, -802.15, -2.7, -2.7, 2, "B27", "" },
		{ -13315.38, -820.42, -13304.64, -800.92, -13311.64, -797.06, -13316.83, -806.48, -2.7, -2.68, 2, "B27", "" },
		{ -13304.64, -800.92, -13250.66, -702.98, -13257.67, -699.12, -13311.64, -797.06, -2.68, -1.7, 2, "B27", "" },
		{ -13250.66, -702.98, -13194.04, -600.23, -13201.05, -596.37, -13257.67, -699.12, -1.7, -0.7, 2, "B27", "" },
		{ -13194.75, -599.84, -13187.85, -588.13, -13200.51, -595.4, -13201.05, -596.37, -0.7, -0.7, 2, "B27", "" },
		{ -13187.85, -588.13, -13205.67, -581.38, -13210.25, -591.61, -13200.51, -595.4, -0.7, -0.7, 2, "B27", "" },
		{ -13205.33, -580.64, -13222.41, -571.93, -13228.05, -582.52, -13210.25, -591.61, -0.7, -0.61, 2, "B27", "" },
		{ -13222.41, -571.93, -13319.31, -518.16, -13325.53, -528.43, -13228.05, -582.52, -0.61, 0, 2.5, "B27", "d" },
		{ -13319.31, -518.16, -13335.57, -507.45, -13342.93, -516.96, -13325.53, -528.43, 0, 0.1, 2.6, "B27", "d" },
		{ -13335.57, -507.45, -13350.52, -493.94, -13359.24, -502.23, -13342.93, -516.96, 0.1, 0.2, 2.7, "B27", "d" },
		{ -13350.52, -493.94, -13363.27, -478.31, -13373.14, -485.19, -13359.24, -502.23, 0.2, 0.29, 2.79, "B27", "d" },
		{ -13363.27, -478.31, -13373.49, -460.95, -13384.29, -466.25, -13373.14, -485.19, 0.29, 0.39, 2.89, "B27", "d" },
		{ -13373.49, -460.95, -13380.96, -442.24, -13392.45, -445.84, -13384.29, -466.25, 0.39, 0.49, 2.99, "B27", "d" },
		{ -13380.96, -442.24, -13385.52, -422.59, -13397.42, -424.42, -13392.45, -445.84, 0.49, 0.58, 3.08, "B27", "d" },
		{ -13385.52, -422.59, -13387, -403.18, -13399, -403.64, -13397.42, -424.42, 0.58, 0.68, 3.18, "B27", "d" },
		{ -13387, -403.18, -13387, -338, -13399, -350, -13399, -403.64, 0.68, 0.8, 3.3, "B27", "d" },
		{ -13389.3, -340.3, -13880.03, -340.45, -13871.63, -350, -13399, -350, 0.8, 0.8, 3.3, "B27", "d" },
		{ -13879.49, -341.06, -13883.91, -385.86, -13875.97, -385.8, -13871.63, -350, 0.8, 0.8, 3.3, "B27", "d" },
		{ -13884.16, -385.86, -13884.87, -405.38, -13876.71, -406, -13875.97, -385.8, 0.8, 0.8, 3.3, "B27", "d" },
		{ -13888.69, -405.08, -13889.67, -413.52, -13876.88, -407.4, -13876.71, -406, 0.8, 0.8, 3.3, "B27", "d" },
		{ -13293.07, -829.66, -13241.24, -849.14, -13237.08, -837.88, -13279.65, -821.89, -2.7, -2.7, 2, "B17", "" },
		{ -13241.24, -849.14, -13204.4, -862.49, -13200.55, -851.12, -13237.08, -837.88, -2.7, -2.7, 2, "B17", "" },
		{ -13204.4, -862.49, -13171.86, -872.75, -13168.73, -861.15, -13200.55, -851.12, -2.7, -2.33, 2, "B17", "" },
		{ -13171.86, -872.75, -13138.95, -880.15, -13136.8, -868.34, -13168.73, -861.15, -2.33, -1.93, 2, "B17", "" },
		{ -13138.95, -880.15, -13105.51, -884.78, -13104.36, -872.82, -13136.8, -868.34, -1.93, -1.54, 2, "B17", "" },
		{ -13105.51, -884.78, -12940.48, -893.85, -12940.13, -881.85, -13104.36, -872.82, -1.54, 0.33, 2, "B17", "" },
		{ -12940.48, -893.85, -12896.8, -894, -12896.78, -882, -12940.13, -881.85, 0.33, 0.8, 2, "B17", "" },
		{ -12896.8, -894, -12849, -894, -12861, -882, -12896.78, -882, 0.8, 0.8, 2, "B17", "" },
		{ -12849, -894, -12849, -634, -12861, -646, -12861, -882, 0.8, 0.8, 2, "B17", "" },
		{ -12849, -634, -12920.46, -634, -12920.79, -646, -12861, -646, 0.8, 0.63, 2, "B17", "" },
		{ -12920.46, -634, -12949.81, -632.42, -12951.08, -644.37, -12920.79, -646, 0.63, 0.47, 2, "B17", "" },
		{ -12949.81, -632.42, -13132.74, -603.03, -13134.86, -614.84, -12951.08, -644.37, 0.47, -0.63, 2, "B17", "" },
		{ -13132.74, -603.03, -13151.36, -599.34, -13154.16, -611.02, -13134.86, -614.84, -0.63, -0.7, 2, "B17", "" },
		{ -13151.36, -599.34, -13164.17, -595.74, -13162.2, -608.76, -13154.16, -611.02, -0.7, -0.7, 2, "B17", "" },
		{ -13164.17, -595.74, -13173.02, -611.81, -13166.01, -615.67, -13162.2, -608.76, -0.7, -0.7, 2, "B17", "" },
		{ -13173.02, -611.81, -13229.64, -714.56, -13222.63, -718.42, -13166.01, -615.67, -0.7, -1.7, 2, "B17", "" },
		{ -13229.64, -714.56, -13283.62, -812.51, -13276.61, -816.37, -13222.63, -718.42, -1.7, -2.68, 2, "B17", "" },
		{ -13283.62, -812.51, -13293.07, -829.66, -13279.65, -821.89, -13276.61, -816.37, -2.68, -2.7, 2, "B17", "" },
		{ -12849, -930, -12896.86, -930, -12896.88, -942, -12861, -942, 0.8, 0.8, 2, "B23", "" },
		{ -12896.86, -930, -12941.52, -929.85, -12941.87, -941.85, -12896.88, -942, 0.8, 0.33, 2, "B23", "" },
		{ -12941.52, -929.85, -13108.97, -920.64, -13110.12, -932.6, -12941.87, -941.85, 0.33, -1.54, 2, "B23", "" },
		{ -13108.97, -920.64, -13145.38, -915.61, -13147.52, -927.42, -13110.12, -932.6, -1.54, -1.93, 2, "B23", "" },
		{ -13145.38, -915.61, -13181.24, -907.53, -13184.37, -919.13, -13147.52, -927.42, -1.93, -2.33, 2, "B23", "" },
		{ -13181.24, -907.53, -13215.94, -896.59, -13219.79, -907.96, -13184.37, -919.13, -2.33, -2.7, 2, "B23", "" },
		{ -13215.94, -896.59, -13238.82, -888.31, -13233.06, -903.16, -13219.79, -907.96, -2.7, -2.7, 2, "B23", "" },
		{ -13238.82, -888.31, -13251.23, -911.97, -13240.6, -917.54, -13233.06, -903.16, -2.7, -2.7, 2, "B23", "" },
		{ -13251.23, -911.97, -13329.88, -1062.12, -13319.12, -1067.43, -13240.6, -917.54, -2.7, -0.46, 2, "B23", "" },
		{ -13329.88, -1062.12, -13337.51, -1078.55, -13326.38, -1083.07, -13319.12, -1067.43, -0.46, -0.2, 2, "B23", "" },
		{ -13337.51, -1078.55, -13343.36, -1095.21, -13331.84, -1098.64, -13326.38, -1083.07, -0.2, 0.06, 2, "B23", "" },
		{ -13343.36, -1095.21, -13347.57, -1112.36, -13335.78, -1114.67, -13331.84, -1098.64, 0.06, 0.32, 2, "B23", "" },
		{ -13347.57, -1112.36, -13350.12, -1129.86, -13338.16, -1131.02, -13335.78, -1114.67, 0.32, 0.58, 2, "B23", "" },
		{ -13350.12, -1129.86, -13351, -1147.94, -13339, -1148.23, -13338.16, -1131.02, 0.58, 0.8, 2, "B23", "" },
		{ -13351, -1147.94, -13351, -1190, -13339, -1178, -13339, -1148.23, 0.8, 0.8, 2, "B23", "" },
		{ -13351, -1190, -12849, -1190, -12861, -1178, -13339, -1178, 0.8, 0.8, 2, "B23", "" },
		{ -12849, -1190, -12849, -930, -12861, -942, -12861, -1178, 0.8, 0.8, 2, "B23", "" },
		{ -13161.39, -559.12, -13142.98, -564.3, -13140.18, -552.62, -13157.58, -547.73, -0.7, -0.7, 2, "B19", "" },
		{ -13142.98, -564.3, -13126.38, -567.59, -13124.26, -555.78, -13140.18, -552.62, -0.7, -0.63, 2, "B19", "" },
		{ -13126.38, -567.59, -12945.97, -596.58, -12944.7, -584.63, -13124.26, -555.78, -0.63, 0.47, 2, "B19", "" },
		{ -12945.97, -596.58, -12919.5, -598, -12919.17, -586, -12944.7, -584.63, 0.47, 0.63, 2, "B19", "" },
		{ -12919.5, -598, -12849, -598, -12861, -586, -12919.17, -586, 0.63, 0.8, 2, "B19", "" },
		{ -12849, -598, -12849, -338, -12861, -350, -12861, -586, 0.8, 0.8, 2, "B19", "" },
		{ -12849, -338, -13351, -338, -13339, -350, -12861, -350, 0.8, 0.8, 2, "B19", "" },
		{ -13351, -338, -13351, -401.82, -13339, -401.36, -13339, -350, 0.8, 0.68, 2, "B19", "" },
		{ -13351, -401.82, -13349.84, -417.13, -13337.94, -415.3, -13339, -401.36, 0.68, 0.58, 2, "B19", "" },
		{ -13349.84, -417.13, -13346.52, -431.42, -13335.03, -427.82, -13337.94, -415.3, 0.58, 0.49, 2, "B19", "" },
		{ -13346.52, -431.42, -13341.07, -445.05, -13330.27, -439.75, -13335.03, -427.82, 0.49, 0.39, 2, "B19", "" },
		{ -13341.07, -445.05, -13333.63, -457.69, -13323.76, -450.81, -13330.27, -439.75, 0.39, 0.29, 2, "B19", "" },
		{ -13333.63, -457.69, -13324.36, -469.06, -13315.64, -460.77, -13323.76, -450.81, 0.29, 0.2, 2, "B19", "" },
		{ -13324.36, -469.06, -13313.47, -478.89, -13306.11, -469.38, -13315.64, -460.77, 0.2, 0.1, 2, "B19", "" },
		{ -13313.47, -478.89, -13300.65, -487.34, -13294.43, -477.07, -13306.11, -469.38, 0.1, 0, 2, "B19", "" },
		{ -13300.65, -487.34, -13205.49, -540.15, -13199.85, -529.56, -13294.43, -477.07, 0, -0.61, 2, "B19", "" },
		{ -13205.49, -540.15, -13190.59, -547.76, -13185.67, -536.79, -13199.85, -529.56, -0.61, -0.7, 2, "B19", "" },
		{ -13190.59, -547.76, -13161.39, -559.12, -13157.58, -547.73, -13185.67, -536.79, -0.7, -0.7, 2, "B19", "" },
		{ -14193.05, -1037.72, -14160.2, -1052.46, -14143.52, -1044.31, -14198.27, -1019.75, 0.8, 0.8, 2, "bridge", "u" },
		{ -14214.07, -1085.31, -14181.21, -1100.03, -14175.85, -1117.5, -14230.6, -1092.96, 0.8, 0.8, 2, "bridge", "u" },
		{ -14193.05, -1037.72, -14214.07, -1085.31, -14230.6, -1092.96, -14198.27, -1019.75, 24.8, 24.8, 2.4, "bridge", "b" },
		{ -14160.2, -1052.46, -14181.21, -1100.03, -14175.85, -1117.5, -14143.52, -1044.31, 24.8, 24.8, 2.4, "bridge", "b" },
	}
	-- 8. EACH LOT's EDGE where it is not at its street's level: per block { a x, a z, b x, b z, the street's node height at a
	-- and at b, kind (1 wall: the ground switches 3 inside it; 2 bank: eased over w; 3 thickened sidewalk), w }
	ZC.edges = {
		B01 = {  },
		B02 = { -14367.57, -1485.9, -14368.41, -1485.41, 16, 15.99, 2, 4, -14368.41, -1485.41, -14385.71, -1474.45, 15.99, 15.8, 2, 4, -14385.71, -1474.45, -14387.66, -1473.01, 15.8, 15.8, 2, 4, -14387.66, -1473.01, -14394.08, -1483.64, 15.85, 15.91, 2, 4, -14394.08, -1483.64, -14396.14, -1487.04, 15.91, 16, 2, 4 },
		B03 = { -14092.95, -1764.44, -14084.14, -1765.07, 7.73, 7.41, 3, 0, -14084.14, -1765.07, -14078.16, -1765.5, 7.41, 6.97, 3, 0, -14051.24, -1767.41, -14029.3, -1768.98, 5.03, 3.44, 2, 4, -14029.3, -1768.98, -14017.39, -1769.4, 3.41, 2.52, 2, 6.48, -14017.39, -1769.4, -14000.53, -1770, 2.52, 1.26, 1, 0, -14000.53, -1770, -13990.5, -1770, 1.23, 0.56, 1, 0, -13990.5, -1770, -13979.94, -1770, 0.56, 0.14, 1, 0, -13979.94, -1770, -13946, -1770, 0.14, 0.04, 1, 0, -13946, -1770, -13946, -1570.97, 0, 0, 1, 0, -13946, -1570.97, -13947.5, -1572.08, 0.15, 0.18, 1, 0, -13947.5, -1572.08, -13974.44, -1592.68, 0.18, 1.23, 1, 0, -13974.44, -1592.68, -13996.28, -1613.71, 1.27, 2.23, 1, 0, -13996.28, -1613.71, -14000.81, -1618.99, 2.27, 2.5, 1, 0, -14000.81, -1618.99, -14005.33, -1624.28, 2.5, 2.73, 2, 8.16, -14005.33, -1624.28, -14020.49, -1645.69, 2.77, 3.6, 2, 6.01, -14020.49, -1645.69, -14044.3, -1684.71, 3.62, 4.99, 2, 4, -14078.97, -1741.54, -14092.95, -1764.44, 6.99, 7.8, 3, 0 },
		B04 = { -14529.07, -1908.14, -14539.64, -1894.89, 17, 17, 2, 5, -14539.64, -1894.89, -14550.16, -1881.43, 17, 17.36, 2, 4.1, -14550.16, -1881.43, -14558.07, -1871.31, 17.36, 18.01, 2, 4, -14582.42, -1840.16, -14601.9, -1815.25, 20, 21.59, 3, 0, -14601.9, -1815.25, -14607.5, -1808.09, 21.59, 21.9, 3, 0, -14607.5, -1808.09, -14610.25, -1804.57, 21.9, 21.92, 3, 0, -14610.25, -1804.57, -14618.02, -1815.72, 21.9, 21.59, 3, 0, -14618.02, -1815.72, -14630.97, -1834.3, 21.59, 20.01, 3, 0, -14647.3, -1857.72, -14650.68, -1862.57, 18.02, 17.61, 2, 4, -14650.68, -1862.57, -14665.26, -1883.48, 17.61, 15.81, 2, 4, -14665.26, -1883.48, -14665.82, -1884.28, 15.81, 15.74, 1, 0, -14665.82, -1884.28, -14679.28, -1903.59, 15.74, 14.08, 3, 0, -14679.28, -1903.59, -14683.74, -1909.99, 14.08, 13.76, 3, 0, -14636.68, -2038.94, -14629.36, -2050.84, 11.75, 11.51, 2, 4, -14629.36, -2050.84, -14617.53, -2068.67, 11.51, 11.12, 2, 4, -14617.53, -2068.67, -14616.95, -2067.61, 11.06, 11.06, 2, 4.22, -14616.95, -2067.61, -14607.82, -2051.05, 11.06, 11.74, 2, 4, -14580.91, -2002.23, -14577.55, -1996.13, 13.75, 14, 3, 0, -14577.55, -1996.13, -14556.99, -1958.81, 14, 15.54, 3, 0, -14556.99, -1958.81, -14538.34, -1924.96, 15.54, 16.93, 2, 5.17, -14538.34, -1924.96, -14529.07, -1908.14, 16.93, 16.98, 2, 5.06 },
		B05 = { -13875.36, -671.52, -13847.33, -685.75, -2, -2.66, 2, 4, -13847.33, -685.75, -13828.2, -697.5, -2.66, -3, 2, 4.15, -13828.2, -697.5, -13819.77, -703.87, -3, -3, 2, 5, -13819.77, -703.87, -13784.71, -640.25, -3, -3, 2, 5, -13784.71, -640.25, -13746.68, -571.25, -3, -3, 2, 5, -13746.68, -571.25, -13763.21, -558.14, -2.97, -2.88, 2, 4.7, -13763.21, -558.14, -13796.13, -532.04, -2.88, -2.11, 2, 4, -13796.13, -532.04, -13800.87, -528.56, -2.11, -2, 2, 4 },
		B06 = { -14477, -1877.19, -14456.19, -1900.22, 17, 17, 2, 5, -14456.19, -1900.22, -14454.79, -1897.68, 16.99, 16.99, 2, 5.03, -14454.79, -1897.68, -14412.36, -1820.68, 16.99, 16.24, 2, 5.04, -14412.36, -1820.68, -14369.88, -1743.59, 16.24, 15.5, 2, 6.91, -14369.88, -1743.59, -14364.52, -1733.87, 15.5, 15.5, 2, 8.75, -14364.52, -1733.87, -14382.32, -1721.73, 15.54, 15.66, 2, 8.35, -14382.32, -1721.73, -14405.33, -1703.09, 15.66, 16.2, 2, 7, -14405.33, -1703.09, -14425.39, -1685.28, 16.2, 16.2, 2, 7, -14425.39, -1685.28, -14452.76, -1660.5, 16.2, 16.28, 2, 6.79, -14452.76, -1660.5, -14479.39, -1636.4, 16.28, 17.87, 2, 4, -14479.39, -1636.4, -14487.59, -1628.65, 17.87, 17.95, 2, 4, -14526.88, -1685, -14562.79, -1736.5, 20, 21.95, 3, 0, -14562.79, -1736.5, -14574.35, -1753.08, 21.95, 21.98, 3, 0, -14574.35, -1753.08, -14560.23, -1771.14, 21.97, 21.9, 3, 0, -14560.23, -1771.14, -14554.64, -1778.29, 21.9, 21.59, 3, 0, -14554.64, -1778.29, -14535.15, -1803.21, 21.59, 20, 3, 0, -14510.8, -1834.35, -14502.89, -1844.48, 18.01, 17.36, 2, 4, -14502.89, -1844.48, -14492.55, -1857.7, 17.36, 17, 2, 4.1, -14492.55, -1857.7, -14477, -1877.19, 17, 17, 2, 5 },
		B07 = { -13788.17, -729.42, -13778.15, -738.55, -3, -3, 1, 0, -13778.15, -738.55, -13763.47, -754.33, -3, -3.2, 1, 0, -13763.47, -754.33, -13732.6, -789.87, -3.2, -3.73, 1, 0, -13732.6, -789.87, -13708.92, -819.62, -3.73, -4.15, 1, 0, -13708.92, -819.62, -13687.88, -851.3, -4.15, -4.57, 1, 0, -13687.88, -851.3, -13674.68, -873.14, -4.57, -4.84, 1, 0, -13674.68, -873.14, -13636.4, -799.13, -5.05, -5.25, 1, 0, -13636.4, -799.13, -13584, -700.18, -5.25, -5.48, 1, 0, -13584, -700.18, -13601.97, -685.94, -5.48, -5.44, 1, 0, -13601.97, -685.94, -13708.89, -601.19, -5.44, -3.06, 1, 0, -13708.89, -601.19, -13714.89, -596.44, -3.06, -3.03, 1, 0, -13714.89, -596.44, -13749.67, -659.55, -3, -3, 1, 0, -13749.67, -659.55, -13788.17, -729.42, -3, -3, 1, 0 },
		B08 = { -14426.33, -1928.91, -14412.81, -1941.7, 16.99, 16.96, 1, 0, -14412.81, -1941.7, -14406.26, -1947.89, 16.96, 16.74, 1, 0, -14406.26, -1947.89, -14399.88, -1953.93, 16.74, 16.31, 1, 0, -14399.88, -1953.93, -14380.89, -1971.31, 16.3, 14.49, 1, 0, -14380.89, -1971.31, -14379.43, -1972.64, 14.49, 14.35, 3, 0, -14379.43, -1972.64, -14365.61, -1983.99, 14.3, 12.98, 3, 0, -14365.61, -1983.99, -14360.79, -1987.4, 12.92, 12.51, 3, 0, -14336.72, -2004.46, -14335.11, -2005.6, 10.51, 10.37, 2, 4, -14335.11, -2005.6, -14328.23, -2009.78, 10.33, 10.07, 2, 4, -14328.23, -2009.78, -14316.37, -2016.18, 10.06, 10.03, 2, 4, -14316.37, -2016.18, -14312.65, -2010.07, 10, 10, 2, 4, -14312.65, -2010.07, -14250.34, -1907.67, 10, 9, 2, 4, -14250.34, -1907.67, -14192.16, -1812.06, 9, 8.05, 2, 6.25, -14192.16, -1812.06, -14196.48, -1811.14, 8.09, 8.11, 2, 8.48, -14196.48, -1811.14, -14214.28, -1806.35, 8.11, 8.85, 2, 6.62, -14214.28, -1806.35, -14239.71, -1797.9, 8.85, 10.51, 2, 4, -14270.7, -1785.06, -14299.48, -1771.12, 12.5, 14.52, 3, 0, -14299.48, -1771.12, -14306.67, -1767.64, 14.52, 15.01, 1, 0, -14306.67, -1767.64, -14321.74, -1759.9, 15.01, 15.48, 1, 0, -14321.74, -1759.9, -14330.47, -1754.95, 15.48, 15.49, 1, 0, -14330.47, -1754.95, -14334.84, -1762.89, 15.5, 15.5, 1, 0, -14334.84, -1762.89, -14377.32, -1839.98, 15.5, 16.24, 1, 0, -14377.32, -1839.98, -14419.76, -1916.99, 16.24, 16.99, 1, 0, -14419.76, -1916.99, -14426.33, -1928.91, 16.99, 16.99, 1, 0 },
		B09 = { -14772.71, -1932.68, -14782.31, -1917.38, 13.5, 13.5, 1, 0, -14782.31, -1917.38, -14791.06, -1904.88, 13.49, 13.16, 1, 0, -14791.06, -1904.88, -14800.29, -1892.75, 13.14, 12.15, 1, 0, -14800.29, -1892.75, -14828.58, -1859.34, 12.1, 8.58, 1, 0, -14828.58, -1859.34, -14839.44, -1848.7, 8.48, 7.12, 1, 0, -14839.44, -1848.7, -14843.3, -1846.05, 6.93, 6.5, 1, 0, -14843.3, -1846.05, -14851, -1840.75, 6.5, 5.62, 3, 0, -14851, -1840.75, -14860.34, -1836.46, 5.43, 4.47, 3, 0, -14876.87, -1831.43, -14901.97, -1830, 2.43, 0.47, 2, 4, -14901.97, -1830, -14910.98, -1830, 0.43, 0.1, 2, 7.67, -14910.98, -1830, -14920.84, -1830, 0.1, 0, 2, 8.5, -14920.84, -1830, -14950, -1830, 0, 0, 2, 8.75, -14950, -1830, -14950, -2066, 0, 0, 2, 8.75, -14950, -2066, -14920, -2066, 0, 0, 2, 8.75, -14920, -2066, -14909, -2066, 0, 0.15, 2, 8.37, -14909, -2066, -14899.46, -2066, 0.15, 0.58, 2, 7.3, -14899.46, -2066, -14886.19, -2064.72, 0.65, 1.69, 2, 4.53, -14886.19, -2064.72, -14879.54, -2062.74, 1.88, 2.47, 2, 4, -14862.7, -2054.6, -14854.96, -2048.43, 4.47, 5.31, 3, 0, -14854.96, -2048.43, -14846.94, -2039.01, 5.51, 6.5, 3, 0, -14846.94, -2039.01, -14846.33, -2038.28, 6.5, 6.58, 1, 0, -14846.33, -2038.28, -14792.14, -1960.55, 6.66, 13.1, 1, 0, -14792.14, -1960.55, -14781.95, -1945.93, 13.1, 13.5, 1, 0, -14781.95, -1945.93, -14772.71, -1932.68, 13.5, 13.5, 1, 0 },
		B10 = { -14347.6, -2067.51, -14358.06, -2061.85, 10.03, 10.06, 1, 0, -14358.06, -2061.85, -14368.07, -2055.78, 10.06, 10.35, 1, 0, -14368.07, -2055.78, -14370.49, -2054.06, 10.35, 10.51, 1, 0, -14370.49, -2054.06, -14402.03, -2031.71, 10.51, 12.94, 2, 4, -14402.03, -2031.71, -14402.79, -2031.09, 12.94, 12.98, 2, 4, -14426.08, -2011.28, -14440.75, -1997.85, 14.97, 16.31, 3, 0, -14440.75, -1997.85, -14447.48, -1991.49, 16.31, 16.74, 3, 0, -14447.48, -1991.49, -14454.04, -1985.28, 16.74, 16.96, 3, 0, -14454.04, -1985.28, -14477.02, -1963.54, 16.96, 17, 3, 0, -14477.02, -1963.54, -14498.99, -1942.35, 17, 17, 3, 0, -14498.99, -1942.35, -14501.01, -1940.11, 17, 17, 3, 0, -14501.01, -1940.11, -14503.3, -1944.27, 16.95, 16.93, 3, 0, -14503.3, -1944.27, -14529.13, -1991.13, 16.93, 15, 3, 0, -14546.36, -2022.41, -14581.92, -2086.92, 13.71, 11.06, 1, 0, -14581.92, -2086.92, -14590.85, -2103.13, 11.06, 11.02, 1, 0, -14590.85, -2103.13, -14580.52, -2115.29, 11, 11, 1, 0, -14580.52, -2115.29, -14571.87, -2125.36, 11, 10.76, 1, 0, -14571.87, -2125.36, -14560.1, -2138.08, 10.75, 9.86, 1, 0, -14560.1, -2138.08, -14549.28, -2148.16, 9.82, 9, 1, 0, -14549.28, -2148.16, -14547.84, -2149.5, 9, 8.89, 3, 0, -14547.84, -2149.5, -14534.77, -2159.98, 8.84, 7.92, 3, 0, -14534.77, -2159.98, -14521.75, -2168.91, 7.87, 7.01, 3, 0, -14491.42, -2185.31, -14482.61, -2189.64, 5.03, 4.49, 2, 4, -14482.61, -2189.64, -14468.11, -2194.67, 4.41, 3.53, 2, 4, -14468.11, -2194.67, -14452.89, -2198.23, 3.46, 2.68, 2, 6.35, -14452.89, -2198.23, -14437.64, -2200.15, 2.64, 2.51, 2, 8.4, -14437.64, -2200.15, -14428.33, -2200.18, 2.5, 2.5, 2, 8.75, -14428.33, -2200.18, -14416.73, -2181.12, 2.5, 2.5, 2, 8.75, -14416.73, -2181.12, -14408.11, -2166.94, 2.5, 2.84, 2, 7.89, -14408.11, -2166.94, -14399.48, -2152.77, 2.84, 3.87, 2, 5.33, -14399.48, -2152.77, -14391.77, -2140.1, 3.87, 4.98, 2, 4, -14381.49, -2123.21, -14360.93, -2089.43, 6.47, 9.44, 1, 0, -14360.93, -2089.43, -14356.06, -2081.42, 9.44, 9.82, 1, 0, -14356.06, -2081.42, -14349.89, -2071.28, 9.82, 10, 1, 0, -14349.89, -2071.28, -14347.6, -2067.51, 10, 10, 1, 0 },
		B11 = { -13562.57, -1157.55, -13571.69, -1147.06, -1.99, -2.19, 2, 4, -13571.69, -1147.06, -13595.37, -1117.31, -2.19, -2.73, 2, 4, -13595.37, -1117.31, -13616.42, -1085.62, -2.73, -3.28, 2, 4.34, -13616.42, -1085.62, -13660.1, -1013.32, -3.28, -4.5, 2, 5.69, -13660.1, -1013.32, -13670.37, -996.31, -4.5, -4.79, 1, 0, -13670.37, -996.31, -13673.97, -1003.39, -4.68, -4.5, 1, 0, -13673.97, -1003.39, -13715.33, -1084.83, -4.5, -2.34, 2, 4, -13715.33, -1084.83, -13721.67, -1097.31, -2.34, -2, 2, 4 },
		B12 = { -14317.5, -1693.32, -14293.21, -1707.1, 15.5, 15.48, 3, 0, -14293.21, -1707.1, -14279.89, -1713.94, 15.47, 15.02, 3, 0, -14279.89, -1713.94, -14269.24, -1719.1, 15, 14.23, 3, 0, -14241.73, -1732.42, -14239.07, -1733.71, 12.24, 12.04, 2, 4, -14239.07, -1733.71, -14223.6, -1740.03, 11.99, 10.83, 2, 4, -14223.6, -1740.03, -14208.93, -1744.9, 10.77, 9.73, 2, 6.19, -14208.93, -1744.9, -14197, -1748.86, 9.73, 8.87, 1, 0, -14197, -1748.86, -14182.44, -1752.79, 8.83, 8.12, 1, 0, -14182.44, -1752.79, -14159.1, -1757.74, 8.11, 8.01, 1, 0, -14159.1, -1757.74, -14150.79, -1744.07, 8, 8, 1, 0, -14150.79, -1744.07, -14144.56, -1733.84, 8, 7.82, 1, 0, -14144.56, -1733.84, -14070.65, -1612.69, 7.82, 3.61, 1, 0, -14070.65, -1612.69, -14061.11, -1599.23, 3.61, 3.15, 1, 0, -14061.11, -1599.23, -14052.71, -1587.36, 3.15, 2.75, 2, 4, -14052.71, -1587.36, -14039.98, -1572.49, 2.75, 2.25, 2, 4, -14039.98, -1572.49, -14013.6, -1547.09, 2.25, 1.25, 2, 4.99, -14013.6, -1547.09, -13999.04, -1535.96, 1.25, 0.74, 2, 7.5, -13999.04, -1535.96, -13996.74, -1534.2, 0.74, 0.66, 1, 0, -13996.74, -1534.2, -14014.56, -1534.39, 1.13, 2.05, 2, 5.5, -14014.56, -1534.39, -14035.32, -1536.14, 2.1, 3.23, 2, 4, -14071.9, -1539.23, -14108.48, -1542.32, 5.24, 7.24, 3, 0, -14108.48, -1542.32, -14140.12, -1544.99, 7.24, 8.96, 1, 0, -14140.12, -1544.99, -14158.85, -1545.48, 8.96, 9.92, 1, 0, -14158.85, -1545.48, -14179.54, -1546.03, 9.92, 10.98, 2, 5.66, -14179.54, -1546.03, -14200.86, -1544.62, 10.98, 12, 2, 4, -14200.86, -1544.62, -14205.72, -1543.85, 12, 12.23, 2, 4, -14245.5, -1536.92, -14279.59, -1527.12, 14.24, 15.97, 3, 0, -14279.59, -1527.12, -14289.89, -1523.11, 15.97, 16.18, 3, 0, -14289.89, -1523.11, -14302.55, -1517.81, 16.18, 16.19, 3, 0, -14302.55, -1517.81, -14338.43, -1582.93, 16.2, 16.2, 3, 0, -14338.43, -1582.93, -14375.18, -1649.62, 16.2, 16.2, 3, 0, -14375.18, -1649.62, -14366.51, -1657.32, 16.2, 16.2, 3, 0, -14366.51, -1657.32, -14346.46, -1673.55, 16.19, 15.67, 3, 0, -14346.46, -1673.55, -14317.5, -1693.32, 15.66, 15.5, 3, 0 },
		B13 = { -14648.91, -1755.12, -14662.19, -1738.14, 21.98, 21.93, 1, 0, -14662.19, -1738.14, -14671.69, -1725.99, 21.93, 21.33, 1, 0, -14671.69, -1725.99, -14689.55, -1703.15, 21.33, 19.51, 1, 0, -14689.55, -1703.15, -14709.25, -1677.95, 19.51, 17.51, 3, 0, -14728.74, -1654.05, -14737.05, -1644.2, 15.52, 14.69, 2, 4, -14737.05, -1644.2, -14748.85, -1632.17, 14.63, 13.54, 2, 4.68, -14748.85, -1632.17, -14757.88, -1622.97, 13.54, 12.71, 1, 0, -14757.88, -1622.97, -14814.16, -1569.74, 12.68, 7.79, 1, 0, -14814.16, -1569.74, -14827.32, -1558.77, 7.74, 6.57, 1, 0, -14827.32, -1558.77, -14840.96, -1550.07, 6.46, 5.32, 1, 0, -14840.96, -1550.07, -14855.58, -1543.15, 5.22, 4.08, 1, 0, -14855.58, -1543.15, -14870.96, -1538.13, 3.97, 2.83, 3, 0, -14870.96, -1538.13, -14881.25, -1536.16, 2.72, 1.98, 3, 0, -14876.37, -1771.36, -14867.4, -1771.87, 2.01, 2.53, 3, 0, -14867.4, -1771.87, -14849.16, -1776.69, 2.53, 3.7, 3, 0, -14849.16, -1776.69, -14843.4, -1778.22, 3.7, 4.03, 1, 0, -14843.4, -1778.22, -14821.26, -1788.39, 4.03, 5.53, 1, 0, -14821.26, -1788.39, -14801.18, -1802.2, 5.53, 7.03, 1, 0, -14801.18, -1802.2, -14784.6, -1818.42, 7.03, 8.53, 1, 0, -14784.6, -1818.42, -14753.47, -1855.19, 8.53, 12.13, 1, 0, -14753.47, -1855.19, -14744.41, -1867.11, 12.13, 12.99, 1, 0, -14744.41, -1867.11, -14742.6, -1869.5, 12.99, 13.16, 2, 8.36, -14742.6, -1869.5, -14735.61, -1879.47, 13.16, 13.39, 2, 7.77, -14735.61, -1879.47, -14734.63, -1878.07, 13.63, 13.64, 2, 7.14, -14734.63, -1878.07, -14728.5, -1869.27, 13.64, 14.08, 2, 6.06, -14728.5, -1869.27, -14716.72, -1852.38, 14.08, 15.53, 2, 4, -14701.02, -1829.86, -14699.9, -1828.25, 17.47, 17.61, 3, 0, -14699.9, -1828.25, -14684.13, -1805.64, 17.61, 19.53, 3, 0, -14684.13, -1805.64, -14667.24, -1781.41, 19.53, 21.59, 1, 0, -14667.24, -1781.41, -14656.83, -1766.47, 21.59, 22, 1, 0, -14656.83, -1766.47, -14648.91, -1755.12, 22, 22, 1, 0 },
		B14 = { -14262.29, -2042.73, -14255.8, -2045.65, 9.97, 9.96, 3, 0, -14255.8, -2045.65, -14235.01, -2053.43, 9.94, 9.21, 3, 0, -14235.01, -2053.43, -14223.72, -2056.43, 9.17, 8.76, 3, 0, -14169.57, -2067.02, -14168.59, -2067.17, 6.75, 6.71, 2, 4, -14168.59, -2067.17, -14133.83, -2068.41, 6.66, 5.44, 2, 4, -14133.83, -2068.41, -14099.03, -2067.88, 5.42, 4.25, 2, 5.82, -14099.03, -2067.88, -14062.23, -2067.31, 4.25, 3.01, 1, 0, -14062.23, -2067.31, -14032.39, -2066.85, 3.01, 2.01, 3, 0, -14012.56, -1829.61, -14032.5, -1828.9, 2.02, 3.43, 3, 0, -14032.5, -1828.9, -14040.35, -1828.34, 3.43, 3.97, 3, 0, -14040.35, -1828.34, -14061.92, -1826.81, 3.97, 5.51, 1, 0, -14061.92, -1826.81, -14079.57, -1825.55, 5.51, 6.78, 2, 4, -14183.6, -1913.43, -14199.08, -1938.87, 8.75, 9, 3, 0, -14199.08, -1938.87, -14261.39, -2041.25, 9, 10, 3, 0, -14261.39, -2041.25, -14262.29, -2042.73, 10, 10, 3, 0 },
		B15 = { -13638.29, -933.39, -13626.47, -952.95, -5, -5, 2, 5, -13626.47, -952.95, -13590.96, -1011.74, -5, -3.99, 2, 4, -13517.72, -1117.69, -13489.67, -1149.98, -2.01, -1.35, 3, 0, -13489.67, -1149.98, -13479.1, -1160.22, -1.34, -1.08, 3, 0, -13479.1, -1160.22, -13468.04, -1167.78, -1.05, -0.81, 3, 0, -13468.04, -1167.78, -13455.83, -1173.33, -0.77, -0.53, 3, 0, -13455.83, -1173.33, -13442.86, -1176.74, -0.49, -0.25, 3, 0, -13442.86, -1176.74, -13428.21, -1178, -0.22, -0.01, 3, 0, -13428.21, -1178, -13399, -1178, 0, 0, 3, 0, -13399, -1178, -13399, -1146.77, 0, 0, 3, 0, -13399, -1146.77, -13397.95, -1125.22, 0, -0.22, 3, 0, -13397.95, -1125.22, -13394.74, -1103.15, -0.22, -0.48, 3, 0, -13394.74, -1103.15, -13389.42, -1081.5, -0.48, -0.74, 3, 0, -13389.42, -1081.5, -13382.02, -1060.45, -0.74, -1, 3, 0, -13382.02, -1060.45, -13372.94, -1040.87, -1, -1.26, 3, 0, -13372.94, -1040.87, -13346.54, -990.48, -1.26, -2.01, 3, 0, -13401.18, -827.04, -13490.95, -770.71, -4, -5.01, 2, 4, -13490.95, -770.71, -13516.93, -752.99, -5.01, -5.3, 2, 5.02, -13516.93, -752.99, -13536.1, -738.15, -5.3, -5.5, 2, 5.74, -13536.18, -738.08, -13583.24, -826.95, -5.47, -5.25, 2, 5.63, -13583.24, -826.95, -13638.29, -933.39, -5.25, -5.01, 2, 5.03 },
		B16 = {  },
		B17 = { -13279.65, -821.89, -13237.08, -837.88, -3.5, -3.5, 2, 6.25, -13237.08, -837.88, -13200.55, -851.12, -3.5, -3.5, 2, 6.25, -13200.55, -851.12, -13168.73, -861.15, -3.5, -3.14, 2, 5.34, -13168.73, -861.15, -13136.8, -868.34, -3.12, -2.74, 2, 4.35, -13136.8, -868.34, -13104.36, -872.82, -2.73, -2.34, 2, 4, -13104.36, -872.82, -13074.5, -874.46, -2.33, -1.99, 2, 4, -13194.32, -667.05, -13222.63, -718.42, -2, -2.5, 2, 4, -13222.63, -718.42, -13276.61, -816.37, -2.5, -3.48, 2, 4, -13276.61, -816.37, -13279.65, -821.89, -3.48, -3.49, 2, 6.21 },
		B18 = { -14870.53, -1477.12, -14855.94, -1479.91, 1.99, 2.78, 3, 0, -14855.94, -1479.91, -14848.41, -1482.37, 2.78, 3.18, 3, 0, -14848.41, -1482.37, -14833.36, -1487.29, 3.18, 4.02, 1, 0, -14833.36, -1487.29, -14817.24, -1494.91, 4.02, 4.98, 1, 0, -14817.24, -1494.91, -14811.86, -1497.45, 4.98, 5.27, 2, 8.08, -14811.86, -1497.45, -14791.84, -1510.25, 5.27, 6.52, 2, 4.96, -14791.84, -1510.25, -14778.12, -1521.67, 6.52, 7.5, 2, 4, -14753.37, -1544.64, -14749.04, -1548.74, 9.52, 9.89, 3, 0, -14749.04, -1548.74, -14747.6, -1550.11, 9.89, 10.01, 1, 0, -14747.6, -1550.11, -14718, -1578.1, 10.01, 12.52, 2, 4, -14694.7, -1601.69, -14692.65, -1603.78, 14.51, 14.66, 3, 0, -14692.65, -1603.78, -14672.55, -1627.59, 14.66, 16.51, 3, 0, -14672.55, -1627.59, -14671.29, -1629.08, 16.51, 16.62, 1, 0, -14671.29, -1629.08, -14669.47, -1631.41, 16.62, 16.79, 1, 0, -14669.47, -1631.41, -14657.29, -1646.99, 16.79, 18.02, 2, 4, -14637.82, -1671.9, -14624.43, -1689.03, 19.98, 21.33, 3, 0, -14624.43, -1689.03, -14614.92, -1701.18, 21.33, 21.93, 3, 0, -14614.92, -1701.18, -14613.01, -1703.63, 21.93, 21.94, 3, 0, -14613.01, -1703.63, -14612.01, -1702.18, 21.95, 21.95, 3, 0, -14612.01, -1702.18, -14576.1, -1650.68, 21.95, 20, 3, 0, -14529.27, -1583.52, -14543.87, -1566.56, 17.97, 17.88, 2, 4, -14543.87, -1566.56, -14588.73, -1514.27, 17.88, 15.57, 2, 4, -14588.73, -1514.27, -14609.53, -1490.01, 15.57, 14.5, 3, 0, -14648.54, -1444.54, -14663.49, -1427.11, 12.49, 11.72, 2, 4, -14663.49, -1427.11, -14667.39, -1422.56, 11.72, 11.52, 1, 0, -14667.39, -1422.56, -14706.4, -1377.08, 11.52, 9.51, 3, 0, -14745.49, -1334.57, -14752.57, -1327.6, 7.5, 7.16, 1, 0, -14752.57, -1327.6, -14812.84, -1273.05, 7.14, 4.39, 1, 0, -14812.84, -1273.05, -14820.49, -1266.82, 4.37, 4, 1, 0, -14820.49, -1266.82, -14824.32, -1263.7, 4, 3.82, 3, 0, -14824.32, -1263.7, -14836.06, -1256.05, 3.78, 3.25, 3, 0, -14836.06, -1256.05, -14848.54, -1249.66, 3.2, 2.67, 3, 0, -14848.54, -1249.66, -14861.62, -1244.62, 2.63, 2.1, 3, 0, -14861.62, -1244.62, -14862.52, -1244.38, 2.05, 2.01, 3, 0 },
		B19 = {  },
		B20 = {  },
		B21 = { -14845.8, -1186.74, -14843, -1187.5, 2, 2.07, 3, 0, -14843, -1187.5, -14841.19, -1188.19, 2.07, 2.11, 3, 0, -14841.19, -1188.19, -14836.67, -1189.93, 2.11, 2.26, 1, 0, -14836.67, -1189.93, -14824.02, -1194.8, 2.26, 2.65, 2, 7.75, -14824.02, -1194.8, -14805.92, -1204.07, 2.65, 3.23, 2, 6.31, -14805.92, -1204.07, -14788.9, -1215.18, 3.23, 3.8, 2, 4.87, -14788.9, -1215.18, -14773.74, -1227.51, 3.8, 4.38, 2, 4, -14773.74, -1227.51, -14764.94, -1235.48, 4.38, 4.76, 2, 4, -14723.84, -1272.67, -14711.37, -1283.96, 6.6, 7.15, 2, 7.12, -14711.37, -1283.96, -14684.6, -1310.34, 7.15, 8.35, 2, 4.13, -14684.6, -1310.34, -14671.62, -1325.47, 8.35, 9, 2, 4, -14632.69, -1370.86, -14604.14, -1404.15, 10.99, 12.46, 3, 0, -14604.14, -1404.15, -14569.1, -1445, 12.46, 14.26, 2, 4, -14530.16, -1490.39, -14498.37, -1527.46, 16.25, 17.88, 3, 0, -14498.37, -1527.46, -14494.13, -1532.38, 17.88, 17.92, 3, 0, -14494.13, -1532.38, -14489.86, -1526.11, 17.95, 17.92, 3, 0, -14489.86, -1526.11, -14470.1, -1493.42, 17.92, 17.02, 3, 0, -14470.1, -1493.42, -14453.14, -1465.36, 17.02, 16.25, 3, 0, -14501.13, -1371.16, -14518.84, -1352.3, 14.26, 13.71, 2, 4, -14518.84, -1352.3, -14539.87, -1325.83, 13.71, 12.99, 2, 4, -14539.87, -1325.83, -14541.72, -1323.49, 12.99, 12.93, 3, 0, -14541.72, -1323.49, -14592.94, -1253.33, 12.93, 10.99, 3, 0, -14645.34, -1181.55, -14647.7, -1178.32, 9, 8.91, 2, 4, -14647.7, -1178.32, -14651.82, -1172.68, 8.91, 8.76, 1, 0, -14651.82, -1172.68, -14704.81, -1100.09, 8.76, 6.75, 3, 0, -14736.03, -1058.82, -14750.21, -1042.42, 5.56, 5.05, 1, 0, -14750.21, -1042.42, -14782.77, -1010.29, 5.03, 3.99, 1, 0, -14782.77, -1010.29, -14815.33, -978.15, 3.99, 2.96, 3, 0, -14815.33, -978.15, -14828.18, -967.1, 2.94, 2.52, 3, 0, -14828.18, -967.1, -14841.6, -958.29, 2.48, 2.08, 3, 0, -14841.6, -958.29, -14843.3, -957.46, 2.04, 1.99, 3, 0 },
		B22 = { -14031.96, -2126.86, -14091.66, -2127.77, 2.01, 4.01, 3, 0, -14091.66, -2127.77, -14134.45, -2128.43, 4.01, 5.43, 1, 0, -14134.45, -2128.43, -14174.09, -2127.01, 5.43, 6.69, 1, 0, -14174.09, -2127.01, -14214.24, -2121.04, 6.69, 7.94, 1, 0, -14214.24, -2121.04, -14253.27, -2110.65, 7.94, 9.19, 1, 0, -14253.27, -2110.65, -14278.67, -2101.16, 9.19, 9.95, 1, 0, -14278.67, -2101.16, -14293.71, -2094.37, 9.95, 9.98, 1, 0, -14293.71, -2094.37, -14298.63, -2102.47, 10, 10, 1, 0, -14298.63, -2102.47, -14304.8, -2112.6, 10, 9.82, 1, 0, -14304.8, -2112.6, -14309.68, -2120.62, 9.82, 9.44, 1, 0, -14309.68, -2120.62, -14347.19, -2182.27, 9.44, 4.02, 1, 0, -14347.19, -2182.27, -14348.22, -2183.96, 4.02, 3.87, 3, 0, -14348.22, -2183.96, -14356.85, -2198.13, 3.87, 2.84, 3, 0, -14356.85, -2198.13, -14365.48, -2212.31, 2.84, 2.5, 3, 0, -14365.48, -2212.31, -14385.6, -2245.39, 2.5, 2.5, 3, 0, -14385.6, -2245.39, -14399.28, -2269.73, 2.5, 2.5, 3, 0, -14399.28, -2269.73, -14405.15, -2284.3, 2.49, 2.37, 3, 0, -14405.15, -2284.3, -14406.93, -2290.65, 2.33, 2, 3, 0 },
		B23 = { -13079.26, -934.29, -13110.12, -932.6, -2, -2.34, 2, 4, -13110.12, -932.6, -13147.52, -927.42, -2.34, -2.73, 2, 4, -13147.52, -927.42, -13184.37, -919.13, -2.73, -3.13, 2, 4.34, -13184.37, -919.13, -13219.79, -907.96, -3.13, -3.5, 2, 5.32, -13219.79, -907.96, -13233.06, -903.16, -3.5, -3.5, 2, 6.25, -13233.06, -903.16, -13240.6, -917.54, -3.5, -3.5, 2, 6.25, -13240.6, -917.54, -13293.25, -1018.06, -3.5, -2, 2, 4 },
		B24 = { -14459.2, -2257.91, -14463.49, -2257.37, 2.62, 2.65, 3, 0, -14463.49, -2257.37, -14484.81, -2252.39, 2.65, 3.49, 3, 0, -14484.81, -2252.39, -14495.75, -2248.59, 3.49, 4, 3, 0, -14495.75, -2248.59, -14505.77, -2245.12, 4, 4.45, 1, 0, -14505.77, -2245.12, -14534.79, -2230.84, 4.45, 5.96, 1, 0, -14534.79, -2230.84, -14553.06, -2220.19, 5.96, 6.93, 1, 0, -14553.06, -2220.19, -14570.56, -2208.18, 6.93, 7.9, 1, 0, -14570.56, -2208.18, -14587.1, -2194.92, 7.9, 8.87, 1, 0, -14587.1, -2194.92, -14602.62, -2180.46, 8.87, 9.84, 1, 0, -14602.62, -2180.46, -14616.65, -2165.3, 9.84, 10.76, 1, 0, -14616.65, -2165.3, -14626.14, -2154.26, 10.76, 11, 1, 0, -14626.14, -2154.26, -14643.55, -2133.77, 11, 11, 1, 0, -14643.55, -2133.77, -14664.63, -2106.22, 11, 11.06, 1, 0, -14664.63, -2106.22, -14679.92, -2083.16, 11.06, 11.51, 1, 0, -14679.92, -2083.16, -14738.32, -1988.26, 11.51, 13.42, 1, 0, -14738.32, -1988.26, -14742.92, -1994.87, 13.28, 13.1, 1, 0, -14742.92, -1994.87, -14798.75, -2074.96, 13.1, 6.62, 1, 0, -14798.75, -2074.96, -14813.02, -2091.73, 6.62, 5.41, 1, 0, -14813.02, -2091.73, -14831.37, -2106.36, 5.41, 4.2, 1, 0, -14831.37, -2106.36, -14835.7, -2108.62, 4.2, 3.99, 1, 0, -14835.7, -2108.62, -14852.17, -2117.21, 3.99, 2.99, 3, 0, -14852.17, -2117.21, -14869.97, -2122.49, 2.99, 1.99, 3, 0, -14464.68, -2274.39, -14462.03, -2264.94, 1.99, 2.36, 3, 0, -14462.03, -2264.94, -14459.2, -2257.91, 2.36, 2.41, 3, 0 },
		B25 = { -14170.36, -1119.82, -14175.85, -1117.5, 0, 0, 1, 0, -14175.85, -1117.5, -14179.75, -1126.27, 24, 24, 1, 0, -14179.75, -1126.27, -14191.82, -1148.97, 24, 23.52, 1, 0, -14191.82, -1148.97, -14217.16, -1190.91, 23.52, 22.26, 1, 0, -14217.16, -1190.91, -14257.51, -1257.66, 22.26, 20.25, 3, 0, -14297.33, -1323.55, -14343.88, -1400.57, 18.26, 15.93, 2, 4, -14343.88, -1400.57, -14356.51, -1421.46, 15.93, 15.84, 2, 8.29, -14356.51, -1421.46, -14351.85, -1424.87, 15.8, 15.8, 2, 8.62, -14351.85, -1424.87, -14337.45, -1434.01, 15.8, 15.99, 2, 8.16, -14337.45, -1434.01, -14322.63, -1442.47, 15.99, 16.2, 2, 7.64, -14322.63, -1442.47, -14296.86, -1454.97, 16.2, 16.2, 2, 7.63, -14296.86, -1454.97, -14294.2, -1456.27, 16.2, 16.2, 1, 0, -14294.2, -1456.27, -14267.4, -1467.47, 16.2, 16.18, 1, 0, -14267.4, -1467.47, -14260.37, -1470.22, 16.17, 15.98, 1, 0, -14260.37, -1470.22, -14227.72, -1479.6, 15.94, 14.07, 1, 0, -14227.72, -1479.6, -14194.16, -1484.94, 13.99, 12.03, 1, 0, -14194.16, -1484.94, -14178.36, -1485.97, 11.97, 11.02, 1, 0, -14178.36, -1485.97, -14143.44, -1485.05, 10.95, 8.98, 1, 0, -14143.44, -1485.05, -14053.13, -1477.43, 8.94, 4, 1, 0, -14053.13, -1477.43, -14017.4, -1474.41, 4, 2.07, 3, 0, -14017.4, -1474.41, -14015.44, -1474.39, 2.07, 2, 3, 0 },
		B26 = { -13775.1, -1070.01, -13768.83, -1057.65, -2.01, -2.34, 2, 4, -13768.83, -1057.65, -13727.33, -975.96, -2.34, -4.5, 2, 4, -13727.33, -975.96, -13721.02, -963.53, -4.5, -4.83, 1, 0, -13721.02, -963.53, -13715.7, -953.05, -4.83, -5, 1, 0, -13715.7, -953.05, -13706.94, -935.79, -5, -5, 1, 0, -13706.94, -935.79, -13718.54, -916.57, -5, -5, 1, 0, -13718.54, -916.57, -13738.56, -883.42, -5, -4.57, 1, 0, -13738.56, -883.42, -13741.8, -878.55, -4.57, -4.5, 1, 0, -13741.8, -878.55, -13757.47, -854.98, -4.5, -4.16, 2, 7.89, -13757.47, -854.98, -13778.74, -828.25, -4.14, -3.74, 2, 6.84, -13778.74, -828.25, -13808.11, -794.45, -3.73, -3.2, 2, 5.5, -13808.11, -794.45, -13820.39, -781.23, -3.2, -3.01, 2, 5.01, -13820.39, -781.23, -13837.45, -765.71, -3, -3, 2, 5, -13837.45, -765.71, -13862.06, -747.12, -3, -3, 2, 5, -13862.06, -747.12, -13876.67, -738.15, -2.99, -2.67, 2, 4.17, -13876.67, -738.15, -13901.61, -725.48, -2.65, -2, 2, 4, -13995.2, -706.24, -14006.32, -731.6, 0.02, 0.11, 3, 0, -14006.32, -731.6, -14010.65, -741.47, 0.11, 0.5, 3, 0, -14010.65, -741.47, -14014.98, -751.34, 0.5, 1.18, 3, 0, -14014.98, -751.34, -14019.39, -761.4, 1.18, 2.02, 3, 0, -14019.39, -761.4, -14128.13, -1009.21, 2.02, 22.82, 1, 0, -14128.13, -1009.21, -14132.5, -1019.19, 22.82, 23.51, 1, 0, -14132.5, -1019.19, -14136.88, -1029.17, 23.51, 23.9, 1, 0, -14136.88, -1029.17, -14141.26, -1039.14, 23.9, 24, 1, 0, -14141.26, -1039.14, -14143.52, -1044.31, 24, 24, 1, 0 },
		B27 = { -13876.88, -407.4, -13856.26, -420.43, -0.02, -0.07, 3, 0, -13856.26, -420.43, -13811.89, -448.64, -0.07, -1.01, 3, 0, -13697.47, -533.69, -13671.63, -554.17, -3, -3.06, 2, 4, -13671.63, -554.17, -13564.7, -638.92, -3.06, -5.44, 2, 4, -13564.7, -638.92, -13527.17, -668.66, -5.44, -5.5, 2, 8.6, -13527.17, -668.66, -13499.1, -690.91, -5.5, -5.5, 2, 8.75, -13499.1, -690.91, -13481.63, -704.43, -5.5, -5.3, 2, 8.25, -13481.63, -704.43, -13458.09, -720.49, -5.29, -5.01, 2, 7.52, -13458.09, -720.49, -13340.37, -794.36, -5.01, -3.66, 2, 4.15, -13340.37, -794.36, -13326.06, -802.15, -3.65, -3.5, 2, 4, -13326.06, -802.15, -13316.83, -806.48, -3.5, -3.5, 2, 4, -13316.83, -806.48, -13311.64, -797.06, -3.49, -3.48, 2, 4, -13311.64, -797.06, -13285.14, -748.96, -3.48, -3, 2, 4, -13292.46, -546.78, -13325.53, -528.43, -1, -0.8, 3, 0, -13325.53, -528.43, -13342.93, -516.96, -0.8, -0.7, 3, 0, -13342.93, -516.96, -13359.24, -502.23, -0.7, -0.6, 3, 0, -13359.24, -502.23, -13373.14, -485.19, -0.6, -0.51, 3, 0, -13373.14, -485.19, -13384.29, -466.25, -0.51, -0.41, 3, 0, -13384.29, -466.25, -13392.45, -445.84, -0.41, -0.31, 3, 0, -13392.45, -445.84, -13397.42, -424.42, -0.31, -0.22, 3, 0, -13397.42, -424.42, -13399, -403.64, -0.22, -0.12, 3, 0, -13399, -403.64, -13399, -350, -0.12, -0.02, 3, 0, -13399, -350, -13871.63, -350, 0, 0, 3, 0, -13871.63, -350, -13875.97, -385.8, 0, 0, 3, 0, -13875.97, -385.8, -13876.71, -406, 0, 0, 3, 0, -13876.71, -406, -13876.88, -407.4, 0, 0, 3, 0 },
		B28 = { -14815.47, -904.28, -14811.9, -906.01, 2, 2.06, 3, 0, -14811.9, -906.01, -14792, -919.08, 2.06, 2.5, 3, 0, -14792, -919.08, -14774.65, -934.01, 2.5, 2.95, 3, 0, -14774.65, -934.01, -14740.51, -967.69, 2.95, 4, 3, 0, -14740.51, -967.69, -14706.37, -1001.38, 4, 5.04, 1, 0, -14706.37, -1001.38, -14681.94, -1029.66, 5.04, 5.82, 1, 0, -14681.94, -1029.66, -14493.98, -1287.13, 5.82, 12.92, 1, 0, -14493.98, -1287.13, -14473.4, -1313.04, 12.93, 13.69, 1, 0, -14473.4, -1313.04, -14454.76, -1332.89, 13.72, 14.35, 1, 0, -14454.76, -1332.89, -14450.76, -1337.14, 14.35, 14.48, 1, 0, -14450.76, -1337.14, -14426.69, -1360.71, 14.49, 15.25, 1, 0, -14426.69, -1360.71, -14412.53, -1374.57, 15.25, 15.7, 2, 7.63, -14412.53, -1374.57, -14403.47, -1383.17, 15.7, 15.75, 2, 7.51, -14403.47, -1383.17, -14395.23, -1369.54, 15.86, 15.93, 2, 7.04, -14395.23, -1369.54, -14359.11, -1309.76, 15.93, 17.74, 2, 4, -14318.85, -1243.16, -14279.11, -1177.41, 19.76, 21.75, 3, 0, -14279.11, -1177.41, -14244.02, -1119.35, 21.75, 23.51, 1, 0, -14244.02, -1119.35, -14233.72, -1099.96, 23.52, 23.99, 1, 0, -14233.72, -1099.96, -14230.6, -1092.96, 24, 24, 1, 0, -14230.6, -1092.96, -14247.79, -1084.81, 0, 0, 1, 0, -14247.79, -1084.81, -14251.25, -1082.84, 0, 0, 1, 0 },
		B29 = { -14198.27, -1019.75, -14196.2, -1015.04, 24, 24, 1, 0, -14196.2, -1015.04, -14191.82, -1005.06, 24, 23.9, 1, 0, -14191.82, -1005.06, -14187.45, -995.08, 23.9, 23.51, 1, 0, -14187.45, -995.08, -14183.07, -985.1, 23.51, 22.82, 1, 0, -14183.07, -985.1, -14084.77, -761.06, 22.82, 4.02, 1, 0, -14084.77, -761.06, -14074.34, -737.29, 4.02, 2.02, 3, 0 },
	}
	-- 9. THE RETAINING WALLS: a x, a z, b x, b z, the normal into the lot (x, z), thickness, its foot, its top at a and at b, its
	-- run (one Model per run), centred (1: across a terrace step, centred on the step's line; 0: on the lot's side of its edge),
	-- its block
	ZC.walls = {
		{ -14740.51, -967.69, -14706.37, -1001.38, 0.704, 0.71, 6, -0.4, 5.8, 6.84, 1, 0, "B28" },
		{ -14706.37, -1001.38, -14681.94, -1029.66, 0.757, 0.653, 6, -0.4, 6.84, 7.62, 1, 0, "B28" },
		{ -14681.94, -1029.66, -14493.98, -1287.13, 0.789, 0.614, 6, -0.4, 7.62, 14.72, 1, 0, "B28" },
		{ -14493.98, -1287.13, -14473.4, -1313.04, 0.776, 0.63, 6, -0.4, 14.73, 15.49, 1, 0, "B28" },
		{ -14473.4, -1313.04, -14454.76, -1332.89, 0.736, 0.677, 6, -0.4, 15.52, 16.15, 1, 0, "B28" },
		{ -14454.76, -1332.89, -14450.76, -1337.14, 0.736, 0.677, 6, 12.95, 19.55, 19.55, 1, 0, "B28" },
		{ -14450.76, -1337.14, -14426.69, -1360.71, 0.704, 0.71, 6, 13.09, 19.55, 19.55, 1, 0, "B28" },
		{ -14279.11, -1177.41, -14244.02, -1119.35, -0.863, 0.505, 6, 17.35, 23.55, 25.31, 2, 0, "B28" },
		{ -14244.02, -1119.35, -14233.72, -1099.96, -0.885, 0.466, 6, 17.35, 25.32, 25.79, 2, 0, "B28" },
		{ -14233.72, -1099.96, -14230.6, -1092.96, -0.996, -0.087, 6, 17.35, 25.8, 25.8, 2, 0, "B28" },
		{ -14230.6, -1092.96, -14247.79, -1084.81, -0.754, -0.656, 6, -1.4, 19.55, 19.55, 2, 0, "B28" },
		{ -14247.79, -1084.81, -14251.25, -1082.84, -0.492, -0.87, 6, -1.4, 19.55, 19.55, 2, 0, "B28" },
		{ -14251.26, -1082.84, -14455.09, -1332.54, -0.775, 0.632, 6, -0.4, 19.55, 19.55, 3, 1, "B28" },
		{ -14198.27, -1019.75, -14196.2, -1015.04, -0.58, 0.815, 6, -0.4, 25.8, 25.8, 4, 0, "B29" },
		{ -14196.2, -1015.04, -14191.82, -1005.06, -0.916, 0.402, 6, -0.4, 25.8, 25.7, 4, 0, "B29" },
		{ -14191.82, -1005.06, -14187.45, -995.08, -0.916, 0.402, 6, -0.4, 25.7, 25.31, 4, 0, "B29" },
		{ -14187.45, -995.08, -14183.07, -985.1, -0.916, 0.402, 6, -0.4, 25.31, 24.62, 4, 0, "B29" },
		{ -14183.07, -985.1, -14084.77, -761.06, -0.916, 0.402, 6, -0.4, 24.62, 5.82, 4, 0, "B29" },
		{ -13727.33, -975.96, -13721.02, -963.53, -0.892, 0.453, 6, -6.23, -0.2, -0.2, 5, 0, "B26" },
		{ -13721.02, -963.53, -13715.7, -953.05, -0.892, 0.453, 6, -6.4, -0.2, -0.2, 5, 0, "B26" },
		{ -13715.7, -953.05, -13706.94, -935.79, -0.98, 0.198, 6, -6.4, -0.2, -0.2, 5, 0, "B26" },
		{ -13706.94, -935.79, -13718.54, -916.57, -0.963, -0.269, 6, -6.4, -0.2, -0.2, 5, 0, "B26" },
		{ -13718.54, -916.57, -13738.56, -883.42, -0.85, -0.526, 6, -6.4, -0.2, -0.2, 5, 0, "B26" },
		{ -13738.56, -883.42, -13741.8, -878.55, -0.827, -0.562, 6, -5.97, -0.2, -0.2, 5, 0, "B26" },
		{ -14019.39, -761.4, -14128.13, -1009.21, 0.916, -0.402, 6, -2.4, 3.82, 24.62, 6, 0, "B26" },
		{ -14128.13, -1009.21, -14132.5, -1019.19, 0.916, -0.402, 6, -2.4, 24.62, 25.31, 6, 0, "B26" },
		{ -14132.5, -1019.19, -14136.88, -1029.17, 0.916, -0.402, 6, -2.4, 25.31, 25.7, 6, 0, "B26" },
		{ -14136.88, -1029.17, -14141.26, -1039.14, 0.916, -0.402, 6, -2.4, 25.7, 25.8, 6, 0, "B26" },
		{ -14141.26, -1039.14, -14143.52, -1044.31, 0.993, 0.119, 6, -2.4, 25.8, 25.8, 6, 0, "B26" },
		{ -14170.36, -1119.82, -14175.85, -1117.5, -0.003, -1, 6, -1.4, 20.05, 20.05, 7, 0, "B25" },
		{ -14175.85, -1117.5, -14179.75, -1126.27, 0.579, -0.815, 6, 17.85, 25.8, 25.8, 7, 0, "B25" },
		{ -14179.75, -1126.27, -14191.82, -1148.97, 0.885, -0.466, 6, 17.85, 25.8, 25.32, 7, 0, "B25" },
		{ -14191.82, -1148.97, -14217.16, -1190.91, 0.863, -0.505, 6, 17.85, 25.32, 24.06, 7, 0, "B25" },
		{ -14296.86, -1454.97, -14294.2, -1456.27, 0.439, 0.898, 6, -0.4, 18, 18, 8, 0, "B25" },
		{ -14294.2, -1456.27, -14267.4, -1467.47, 0.393, 0.919, 6, -0.4, 18, 17.98, 8, 0, "B25" },
		{ -14267.4, -1467.47, -14260.37, -1470.22, 0.348, 0.938, 6, -0.4, 17.97, 17.78, 8, 0, "B25" },
		{ -14260.37, -1470.22, -14227.72, -1479.6, 0.269, 0.963, 6, -0.4, 17.74, 15.87, 8, 0, "B25" },
		{ -14227.72, -1479.6, -14194.16, -1484.94, 0.164, 0.986, 6, -0.4, 15.79, 13.83, 8, 0, "B25" },
		{ -14194.16, -1484.94, -14178.36, -1485.97, 0.066, 0.998, 6, -0.4, 13.77, 12.82, 8, 0, "B25" },
		{ -14178.36, -1485.97, -14143.44, -1485.05, -0.018, 1, 6, -0.4, 12.75, 10.78, 8, 0, "B25" },
		{ -14143.44, -1485.05, -14053.13, -1477.43, -0.051, 0.999, 6, -0.4, 10.74, 5.8, 8, 0, "B25" },
		{ -14170.36, -1119.82, -14296.43, -1455.18, -0.936, 0.352, 6, -0.4, 20.05, 20.05, 9, 1, "B25" },
		{ -13660.1, -1013.32, -13670.37, -996.31, -0.461, -0.888, 6, -6.19, -0.2, -0.2, 10, 0, "B11" },
		{ -13670.37, -996.31, -13673.97, -1003.39, 0.747, -0.664, 6, -6.08, -0.2, -0.2, 10, 0, "B11" },
		{ -14091.66, -2127.77, -14134.45, -2128.43, -0.001, -1, 6, -0.4, 5.81, 7.23, 11, 0, "B22" },
		{ -14134.45, -2128.43, -14174.09, -2127.01, -0.051, -0.999, 6, -0.4, 7.23, 8.49, 11, 0, "B22" },
		{ -14174.09, -2127.01, -14214.24, -2121.04, -0.147, -0.989, 6, -0.4, 8.49, 9.74, 11, 0, "B22" },
		{ -14214.24, -2121.04, -14253.27, -2110.65, -0.254, -0.967, 6, -0.4, 9.74, 10.99, 11, 0, "B22" },
		{ -14253.27, -2110.65, -14278.67, -2101.16, -0.343, -0.939, 6, -0.4, 10.99, 11.75, 11, 0, "B22" },
		{ -14278.67, -2101.16, -14293.71, -2094.37, 0.006, -1, 6, -0.4, 11.75, 11.78, 11, 0, "B22" },
		{ -14293.71, -2094.37, -14298.63, -2102.47, 0.571, -0.821, 6, -0.4, 11.8, 11.8, 11, 0, "B22" },
		{ -14298.63, -2102.47, -14304.8, -2112.6, 0.854, -0.52, 6, -0.4, 11.8, 11.62, 11, 0, "B22" },
		{ -14304.8, -2112.6, -14309.68, -2120.62, 0.854, -0.52, 6, -0.4, 11.62, 11.24, 11, 0, "B22" },
		{ -14309.68, -2120.62, -14347.19, -2182.27, 0.854, -0.52, 6, -0.4, 11.24, 5.82, 11, 0, "B22" },
		{ -14099.03, -2067.88, -14062.23, -2067.31, 0.001, 1, 6, 1.61, 8.55, 8.55, 12, 0, "B14" },
		{ -14040.35, -1828.34, -14061.92, -1826.81, -0.062, -0.998, 6, -0.4, 5.77, 7.31, 13, 0, "B14" },
		{ -14062.29, -2067.31, -14062.29, -1826.78, 1, 0, 6, -0.4, 8.55, 8.55, 14, 1, "B14" },
		{ -14347.6, -2067.51, -14358.06, -2061.85, -0.838, -0.545, 6, 8.63, 14.8, 14.8, 15, 0, "B10" },
		{ -14358.06, -2061.85, -14368.07, -2055.78, -0.523, -0.852, 6, 8.66, 14.8, 14.8, 15, 0, "B10" },
		{ -14368.07, -2055.78, -14370.49, -2054.06, -0.578, -0.816, 6, 8.95, 14.8, 14.8, 15, 0, "B10" },
		{ -14546.36, -2022.41, -14581.92, -2086.92, 0.876, -0.483, 6, 4.6, 15.51, 12.86, 16, 0, "B10" },
		{ -14581.92, -2086.92, -14590.85, -2103.13, 0.999, 0.046, 6, 4.6, 12.86, 12.82, 16, 0, "B10" },
		{ -14590.85, -2103.13, -14580.52, -2115.29, 0.858, 0.514, 6, 4.6, 12.8, 12.8, 16, 0, "B10" },
		{ -14580.52, -2115.29, -14571.87, -2125.36, 0.753, 0.658, 6, 4.6, 12.8, 12.56, 16, 0, "B10" },
		{ -14571.87, -2125.36, -14560.1, -2138.08, 0.728, 0.686, 6, 4.6, 12.55, 11.66, 16, 0, "B10" },
		{ -14560.1, -2138.08, -14549.28, -2148.16, 0.682, 0.732, 6, 4.6, 11.62, 10.8, 16, 0, "B10" },
		{ -14381.49, -2123.21, -14360.93, -2089.43, -0.854, 0.52, 6, 5.07, 14.8, 14.8, 15, 0, "B10" },
		{ -14360.93, -2089.43, -14356.06, -2081.42, -0.854, 0.52, 6, 8.04, 14.8, 14.8, 15, 0, "B10" },
		{ -14356.06, -2081.42, -14349.89, -2071.28, -0.854, 0.52, 6, 8.42, 14.8, 14.8, 15, 0, "B10" },
		{ -14349.89, -2071.28, -14347.6, -2067.51, -0.998, 0.057, 6, 8.6, 14.8, 14.8, 15, 0, "B10" },
		{ -14381.49, -2123.21, -14546.56, -2022.77, 0.52, 0.854, 6, 4.6, 14.8, 14.8, 17, 1, "B10" },
		{ -14426.33, -1928.91, -14412.81, -1941.7, 0.824, 0.566, 6, 10.1, 18.79, 18.76, 18, 0, "B08" },
		{ -14412.81, -1941.7, -14406.26, -1947.89, 0.687, 0.726, 6, 10.1, 18.76, 18.54, 18, 0, "B08" },
		{ -14406.26, -1947.89, -14399.88, -1953.93, 0.684, 0.729, 6, 10.1, 18.54, 18.11, 18, 0, "B08" },
		{ -14399.88, -1953.93, -14380.89, -1971.31, 0.668, 0.744, 6, 10.1, 18.1, 16.29, 18, 0, "B08" },
		{ -14299.48, -1771.12, -14306.67, -1767.64, -0.427, -0.904, 6, 10.1, 16.32, 16.81, 18, 0, "B08" },
		{ -14306.67, -1767.64, -14321.74, -1759.9, -0.461, -0.887, 6, 10.1, 16.81, 17.28, 18, 0, "B08" },
		{ -14321.74, -1759.9, -14330.47, -1754.95, -0.178, -0.984, 6, 10.1, 17.28, 17.29, 18, 0, "B08" },
		{ -14330.47, -1754.95, -14334.84, -1762.89, 0.407, -0.913, 6, 10.1, 17.3, 17.3, 18, 0, "B08" },
		{ -14334.84, -1762.89, -14377.32, -1839.98, 0.876, -0.483, 6, 10.1, 17.3, 18.04, 18, 0, "B08" },
		{ -14377.32, -1839.98, -14419.76, -1916.99, 0.876, -0.483, 6, 10.1, 18.04, 18.79, 18, 0, "B08" },
		{ -14419.76, -1916.99, -14426.33, -1928.91, 0.998, 0.069, 6, 10.1, 18.79, 18.79, 18, 0, "B08" },
		{ -14665.26, -1883.48, -14665.82, -1884.28, 0.82, -0.572, 6, 11.35, 17.61, 17.54, 19, 0, "B04" },
		{ -14665.15, -1883.33, -14556.95, -1958.75, -0.572, -0.82, 6, 11.35, 19.8, 19.8, 20, 1, "B04" },
		{ -14648.91, -1755.12, -14662.19, -1738.14, -0.952, -0.305, 6, 15.1, 23.78, 23.73, 21, 0, "B13" },
		{ -14662.19, -1738.14, -14671.69, -1725.99, -0.788, -0.616, 6, 15.1, 23.73, 23.13, 21, 0, "B13" },
		{ -14671.69, -1725.99, -14689.55, -1703.15, -0.782, -0.623, 6, 15.1, 23.13, 21.31, 21, 0, "B13" },
		{ -14748.85, -1632.17, -14757.88, -1622.97, -0.72, -0.694, 6, -0.4, 15.34, 14.51, 22, 0, "B13" },
		{ -14757.88, -1622.97, -14814.16, -1569.74, -0.682, -0.731, 6, -0.4, 14.48, 9.59, 22, 0, "B13" },
		{ -14814.16, -1569.74, -14827.32, -1558.77, -0.628, -0.778, 6, -0.4, 9.54, 8.37, 22, 0, "B13" },
		{ -14827.32, -1558.77, -14840.96, -1550.07, -0.538, -0.843, 6, -0.4, 8.26, 7.12, 22, 0, "B13" },
		{ -14840.96, -1550.07, -14855.58, -1543.15, -0.428, -0.904, 6, -0.4, 7.02, 5.88, 22, 0, "B13" },
		{ -14849.16, -1776.69, -14843.4, -1778.22, 0.248, 0.969, 6, 2.3, 17.3, 17.3, 23, 0, "B13" },
		{ -14843.4, -1778.22, -14821.26, -1788.39, 0.417, 0.909, 6, 2.63, 17.3, 17.3, 23, 0, "B13" },
		{ -14821.26, -1788.39, -14801.18, -1802.2, 0.567, 0.824, 6, 4.13, 17.3, 17.3, 23, 0, "B13" },
		{ -14801.18, -1802.2, -14784.6, -1818.42, 0.685, 0.728, 6, 5.63, 17.3, 17.3, 23, 0, "B13" },
		{ -14784.6, -1818.42, -14753.47, -1855.19, 0.757, 0.654, 6, 7.13, 17.3, 17.3, 23, 0, "B13" },
		{ -14753.47, -1855.19, -14744.41, -1867.11, 0.794, 0.608, 6, 10.73, 17.3, 17.3, 23, 0, "B13" },
		{ -14684.13, -1805.64, -14667.24, -1781.41, -0.82, 0.572, 6, 15.1, 21.33, 23.39, 21, 0, "B13" },
		{ -14667.24, -1781.41, -14656.83, -1766.47, -0.82, 0.572, 6, 15.1, 23.39, 23.8, 21, 0, "B13" },
		{ -14656.83, -1766.47, -14648.91, -1755.12, -0.968, 0.252, 6, 15.1, 23.8, 23.8, 21, 0, "B13" },
		{ -14748.64, -1632.39, -14849.23, -1776.68, -0.82, 0.572, 6, -0.4, 17.3, 17.3, 24, 1, "B13" },
		{ -14848.41, -1482.37, -14833.36, -1487.29, 0.31, 0.951, 6, 1.78, 9.3, 9.3, 25, 0, "B18" },
		{ -14833.36, -1487.29, -14817.24, -1494.91, 0.428, 0.904, 6, 2.62, 9.3, 9.3, 25, 0, "B18" },
		{ -14749.04, -1548.74, -14747.6, -1550.11, 0.682, 0.731, 6, 8.49, 14.3, 14.3, 26, 0, "B18" },
		{ -14672.55, -1627.59, -14671.29, -1629.08, 0.758, 0.652, 6, 12.1, 18.31, 18.42, 27, 0, "B18" },
		{ -14671.29, -1629.08, -14669.47, -1631.41, 0.782, 0.623, 6, 12.1, 18.42, 18.59, 27, 0, "B18" },
		{ -14663.49, -1427.11, -14667.39, -1422.56, -0.745, -0.667, 6, 7.1, 13.52, 13.32, 28, 0, "B18" },
		{ -14745.49, -1334.57, -14752.57, -1327.6, -0.709, -0.705, 6, -0.4, 9.3, 8.96, 29, 0, "B18" },
		{ -14752.57, -1327.6, -14812.84, -1273.05, -0.669, -0.743, 6, -0.4, 8.94, 6.19, 29, 0, "B18" },
		{ -14812.84, -1273.05, -14820.49, -1266.82, -0.621, -0.784, 6, -0.4, 6.17, 5.8, 29, 0, "B18" },
		{ -14588.48, -1514.56, -14669.72, -1631.09, -0.82, 0.572, 6, 12.1, 19.8, 19.8, 30, 1, "B18" },
		{ -14663.79, -1426.76, -14748.92, -1548.86, -0.82, 0.572, 6, 7.1, 14.3, 14.3, 31, 1, "B18" },
		{ -14745.68, -1334.39, -14848.77, -1482.26, -0.82, 0.572, 6, -0.4, 9.3, 9.3, 32, 1, "B18" },
		{ -14017.39, -1769.4, -14000.53, -1770, 0.036, 0.999, 6, -0.14, 6.8, 6.8, 33, 0, "B03" },
		{ -14000.53, -1770, -13990.5, -1770, 0.009, 1, 6, -0.84, 6.8, 6.8, 33, 0, "B03" },
		{ -13990.5, -1770, -13979.94, -1770, 0, 1, 6, -1.26, 6.8, 6.8, 33, 0, "B03" },
		{ -13979.94, -1770, -13946, -1770, -0.504, 0.864, 6, -1.36, 6.8, 6.8, 33, 0, "B03" },
		{ -13946, -1770, -13946, -1570.97, -0.903, -0.429, 6, -1.4, 6.8, 6.8, 33, 0, "B03" },
		{ -13946, -1570.97, -13947.5, -1572.08, 0.248, -0.969, 6, -1.25, 6.8, 6.8, 33, 0, "B03" },
		{ -13947.5, -1572.08, -13974.44, -1592.68, 0.627, -0.779, 6, -1.22, 6.8, 6.8, 33, 0, "B03" },
		{ -13974.44, -1592.68, -13996.28, -1613.71, 0.69, -0.723, 6, -0.13, 6.8, 6.8, 33, 0, "B03" },
		{ -13996.28, -1613.71, -14000.81, -1618.99, 0.759, -0.651, 6, 0.87, 6.8, 6.8, 33, 0, "B03" },
		{ -14208.93, -1744.9, -14197, -1748.86, 0.317, 0.948, 6, 7.47, 14.05, 14.05, 34, 0, "B12" },
		{ -14197, -1748.86, -14182.44, -1752.79, 0.261, 0.965, 6, 6.72, 14.05, 14.05, 34, 0, "B12" },
		{ -14182.44, -1752.79, -14159.1, -1757.74, 0.109, 0.994, 6, 6.61, 14.05, 14.05, 34, 0, "B12" },
		{ -14159.1, -1757.74, -14150.79, -1744.07, -0.643, 0.766, 6, 6.6, 14.05, 14.05, 34, 0, "B12" },
		{ -14150.79, -1744.07, -14144.56, -1733.84, -0.854, 0.52, 6, 6.42, 14.05, 14.05, 34, 0, "B12" },
		{ -14144.56, -1733.84, -14070.65, -1612.69, -0.845, 0.535, 6, 2.21, 14.05, 14.05, 34, 0, "B12" },
		{ -14070.65, -1612.69, -14061.11, -1599.23, -0.813, 0.583, 6, 1.75, 14.05, 14.05, 34, 0, "B12" },
		{ -13999.04, -1535.96, -13996.74, -1534.2, -0.956, 0.293, 6, -0.74, 5.05, 5.05, 35, 0, "B12" },
		{ -14108.48, -1542.32, -14140.12, -1544.99, 0.051, -0.999, 6, 2.85, 9.04, 10.76, 36, 0, "B12" },
		{ -14140.12, -1544.99, -14158.85, -1545.48, 0.018, -1, 6, 2.85, 10.76, 11.72, 36, 0, "B12" },
		{ -14158.61, -1545.47, -14061.1, -1599.21, -0.483, -0.876, 6, 2.85, 14.05, 14.05, 37, 1, "B12" },
		{ -14841.19, -1188.19, -14836.67, -1189.93, 0.36, 0.933, 6, 0.71, 6.55, 6.55, 38, 0, "B21" },
		{ -14647.7, -1178.32, -14651.82, -1172.68, -0.789, -0.614, 6, 4.35, 10.71, 10.56, 39, 0, "B21" },
		{ -14736.03, -1058.82, -14750.21, -1042.42, -0.757, -0.653, 6, -0.4, 7.36, 6.85, 40, 0, "B21" },
		{ -14750.21, -1042.42, -14782.77, -1010.29, -0.704, -0.71, 6, -0.4, 6.83, 5.79, 40, 0, "B21" },
		{ -14840.99, -1188.27, -14735.83, -1059.06, 0.776, -0.631, 6, -0.4, 6.55, 6.55, 41, 1, "B21" },
		{ -14723.94, -1272.58, -14647.48, -1178.62, 0.776, -0.631, 6, 4.35, 10.8, 10.8, 42, 1, "B21" },
		{ -14604.11, -1404.17, -14540.11, -1325.52, 0.776, -0.631, 6, 8.6, 16.05, 16.05, 43, 1, "B21" },
		{ -14495.75, -2248.59, -14505.77, -2245.12, -0.332, -0.943, 6, -0.4, 5.8, 6.25, 44, 0, "B24" },
		{ -14505.77, -2245.12, -14534.79, -2230.84, -0.43, -0.903, 6, -0.4, 6.25, 7.76, 44, 0, "B24" },
		{ -14534.79, -2230.84, -14553.06, -2220.19, -0.504, -0.864, 6, -0.4, 7.76, 8.73, 44, 0, "B24" },
		{ -14553.06, -2220.19, -14570.56, -2208.18, -0.566, -0.824, 6, -0.4, 8.73, 9.7, 44, 0, "B24" },
		{ -14570.56, -2208.18, -14587.1, -2194.92, -0.625, -0.78, 6, -0.4, 9.7, 10.67, 44, 0, "B24" },
		{ -14587.1, -2194.92, -14602.62, -2180.46, -0.682, -0.732, 6, -0.4, 10.67, 11.64, 44, 0, "B24" },
		{ -14602.62, -2180.46, -14616.65, -2165.3, -0.728, -0.686, 6, -0.4, 11.64, 12.56, 44, 0, "B24" },
		{ -14616.65, -2165.3, -14626.14, -2154.26, -0.753, -0.658, 6, -0.4, 12.56, 12.8, 44, 0, "B24" },
		{ -14626.14, -2154.26, -14643.55, -2133.77, -0.769, -0.639, 6, -0.4, 12.8, 12.8, 44, 0, "B24" },
		{ -14643.55, -2133.77, -14664.63, -2106.22, -0.797, -0.604, 6, -0.4, 12.8, 12.86, 44, 0, "B24" },
		{ -14664.63, -2106.22, -14679.92, -2083.16, -0.829, -0.56, 6, -0.4, 12.86, 13.31, 44, 0, "B24" },
		{ -14679.92, -2083.16, -14738.32, -1988.26, -0.816, -0.579, 6, -0.4, 13.31, 15.22, 44, 0, "B24" },
		{ -14738.32, -1988.26, -14742.92, -1994.87, 0.544, -0.839, 6, -0.4, 15.08, 14.9, 44, 0, "B24" },
		{ -14742.92, -1994.87, -14798.75, -2074.96, 0.806, -0.591, 6, -0.4, 14.9, 8.42, 44, 0, "B24" },
		{ -14798.75, -2074.96, -14813.02, -2091.73, 0.746, -0.666, 6, -0.4, 8.42, 7.21, 44, 0, "B24" },
		{ -14813.02, -2091.73, -14831.37, -2106.36, 0.623, -0.782, 6, -0.4, 7.21, 6, 44, 0, "B24" },
		{ -14831.37, -2106.36, -14835.7, -2108.62, 0.462, -0.887, 6, -0.4, 6, 5.79, 44, 0, "B24" },
		{ -14772.71, -1932.68, -14782.31, -1917.38, -0.968, -0.25, 6, 2.1, 15.3, 15.3, 45, 0, "B09" },
		{ -14782.31, -1917.38, -14791.06, -1904.88, -0.821, -0.571, 6, 2.1, 15.29, 14.96, 45, 0, "B09" },
		{ -14791.06, -1904.88, -14800.29, -1892.75, -0.794, -0.608, 6, 2.1, 14.94, 13.95, 45, 0, "B09" },
		{ -14800.29, -1892.75, -14828.58, -1859.34, -0.757, -0.654, 6, 2.1, 13.9, 10.38, 45, 0, "B09" },
		{ -14828.58, -1859.34, -14839.44, -1848.7, -0.685, -0.728, 6, 2.1, 10.28, 8.92, 45, 0, "B09" },
		{ -14839.44, -1848.7, -14843.3, -1846.05, -0.567, -0.824, 6, 2.1, 8.73, 8.3, 45, 0, "B09" },
		{ -14846.94, -2039.01, -14846.33, -2038.28, -0.746, 0.666, 6, 2.1, 8.3, 8.38, 45, 0, "B09" },
		{ -14846.33, -2038.28, -14792.14, -1960.55, -0.806, 0.591, 6, 2.1, 8.46, 14.9, 45, 0, "B09" },
		{ -14792.14, -1960.55, -14781.95, -1945.93, -0.82, 0.572, 6, 2.1, 14.9, 15.3, 45, 0, "B09" },
		{ -14781.95, -1945.93, -14772.71, -1932.68, -0.958, 0.285, 6, 2.1, 15.3, 15.3, 45, 0, "B09" },
		{ -13788.17, -729.42, -13778.15, -738.55, 0.829, 0.559, 6, -13.4, -1.2, -1.2, 46, 0, "B07" },
		{ -13778.15, -738.55, -13763.47, -754.33, 0.724, 0.69, 6, -13.4, -1.2, -1.4, 46, 0, "B07" },
		{ -13763.47, -754.33, -13732.6, -789.87, 0.756, 0.654, 6, -13.4, -1.4, -1.93, 46, 0, "B07" },
		{ -13732.6, -789.87, -13708.92, -819.62, 0.789, 0.614, 6, -13.4, -1.93, -2.35, 46, 0, "B07" },
		{ -13708.92, -819.62, -13687.88, -851.3, 0.827, 0.562, 6, -13.4, -2.35, -2.77, 46, 0, "B07" },
		{ -13687.88, -851.3, -13674.68, -873.14, 0.458, 0.889, 6, -13.4, -2.77, -3.04, 46, 0, "B07" },
		{ -13674.68, -873.14, -13636.4, -799.13, -0.355, 0.935, 6, -13.4, -3.25, -3.45, 46, 0, "B07" },
		{ -13636.4, -799.13, -13584, -700.18, -0.996, 0.091, 6, -13.4, -3.45, -3.68, 46, 0, "B07" },
		{ -13584, -700.18, -13601.97, -685.94, -0.874, -0.485, 6, -13.4, -3.68, -3.64, 46, 0, "B07" },
		{ -13601.97, -685.94, -13646.03, -651.02, -0.621, -0.784, 6, -13.4, -3.64, -2.66, 46, 0, "B07" },
		{ -13664.84, -636.11, -13708.89, -601.19, -0.621, -0.784, 6, -13.4, -2.24, -1.26, 46, 0, "B07" },
		{ -13708.89, -601.19, -13714.89, -596.44, -0.268, -0.964, 6, -13.4, -1.26, -1.23, 46, 0, "B07" },
		{ -13714.89, -596.44, -13749.67, -659.55, 0.358, -0.934, 6, -13.4, -1.2, -1.2, 46, 0, "B07" },
		{ -13749.67, -659.55, -13788.17, -729.42, 0.997, 0.074, 6, -13.4, -1.2, -1.2, 46, 0, "B07" },
	}
	-- the bridge's two abutments (behind Broadway's walks under it: a x, a z, b x, b z, the normal away from Broadway, thickness,
	-- foot, top = the bridge deck's underside) and its walks' parapets (a x, a z, b x, b z, the top, the height, the width)
	ZC.abutments = {
		{ -14198.27, -1019.75, -14143.52, -1044.31, 0.401, 0.916, 6, -1.4, 22.4 },
		{ -14230.6, -1092.96, -14175.85, -1117.5, -0.401, -0.916, 6, -1.4, 22.4 },
	}
	ZC.parapets = {
		{ -14198.27, -1019.75, -14230.6, -1092.96, 28, 3.5, 1.2 },
		{ -14143.52, -1044.31, -14175.85, -1117.5, 28, 3.5, 1.2 },
	}
	-- THE MARKET's ramp: from the sidewalk's lot edge (start x, z) along dir (x, z) into the court, 20 wide, a wall of `side`
	-- each side; its profile (studs along, the ramp's top)
	ZC.ramp = { block = "B07", x = -13655.43, z = -643.57, dx = -0.621, dz = -0.784, w = 20, side = 2, len = 125, grade = 0.089, profile = { 0, -3.45, 7.81, -3.53, 15.62, -3.76, 23.44, -4.14, 31.25, -4.67, 39.06, -5.34, 46.88, -6.04, 54.69, -6.73, 62.5, -7.43, 70.31, -8.12, 78.12, -8.81, 85.94, -9.51, 93.75, -10.18, 101.56, -10.71, 109.38, -11.09, 117.19, -11.32, 125, -11.4 } }
	-- 10. THE PAVINGS (parts): the car parks' and the market's asphalt, the Quarterdeck's granite: block, kind, top, triangles
	ZC.pavings = {
		{ block = "B26", kind = "carpark", top = -0.4, tris = { -14140.34, -1039.54, -14142.2, -1043.78, -14056.59, -1079.97, -14140.34, -1039.54, -14056.59, -1079.97, -13950.34, -1124.76, -14140.34, -1039.54, -13950.34, -1124.76, -13901.15, -1143.25, -14140.34, -1039.54, -13901.15, -1143.25, -13851.32, -1157.64, -14140.34, -1039.54, -13851.32, -1157.64, -13823.69, -1163.48, -14140.34, -1039.54, -13823.69, -1163.48, -13812.29, -1141.02, -14140.34, -1039.54, -13812.29, -1141.02, -13769.72, -1057.2, -14140.34, -1039.54, -13769.72, -1057.2, -13721.91, -963.07, -14140.34, -1039.54, -13721.91, -963.07, -13716.59, -952.59, -14140.34, -1039.54, -13716.59, -952.59, -13708.08, -935.83, -14140.34, -1039.54, -13708.08, -935.83, -13719.4, -917.09, -14140.34, -1039.54, -13719.4, -917.09, -13739.41, -883.96, -14140.34, -1039.54, -13739.41, -883.96, -13758.27, -855.56, -14140.34, -1039.54, -13758.27, -855.56, -13779.51, -828.89, -14140.34, -1039.54, -13779.51, -828.89, -13808.85, -795.11, -14140.34, -1039.54, -13808.85, -795.11, -13821.09, -781.95, -14140.34, -1039.54, -13821.09, -781.95, -13838.09, -766.48, -14140.34, -1039.54, -13838.09, -766.48, -13862.62, -747.95, -14140.34, -1039.54, -13862.62, -747.95, -13877.16, -739.02, -14140.34, -1039.54, -13877.16, -739.02, -13904.7, -725.03, -14140.34, -1039.54, -13904.7, -725.03, -13920.45, -718.29, -14140.34, -1039.54, -13920.45, -718.29, -13936.37, -713.14, -14140.34, -1039.54, -13936.37, -713.14, -13952.7, -709.45, -14140.34, -1039.54, -13952.7, -709.45, -13969.29, -707.27, -14140.34, -1039.54, -13969.29, -707.27, -13985.78, -706.61, -13985.78, -706.61, -13994.52, -707.2, -14005.4, -732, -14140.34, -1039.54, -13985.78, -706.61, -14005.4, -732, -14140.34, -1039.54, -14005.4, -732, -14009.74, -741.87, -14009.74, -741.87, -14014.07, -751.74, -14127.21, -1009.61, -14009.74, -741.87, -14127.21, -1009.61, -14131.59, -1019.59, -14009.74, -741.87, -14131.59, -1019.59, -14135.97, -1029.57, -14009.74, -741.87, -14135.97, -1029.57, -14140.34, -1039.54 } },
		{ block = "B16", kind = "carpark", top = 0.6, tris = { -13622.33, -1286.34, -13728.73, -1265.58, -13799.15, -1252.08, -13622.33, -1286.34, -13799.15, -1252.08, -13855.62, -1363.26, -13622.33, -1286.34, -13855.62, -1363.26, -13862.69, -1378.97, -13622.33, -1286.34, -13862.69, -1378.97, -13868.02, -1394.61, -13622.33, -1286.34, -13868.02, -1394.61, -13871.87, -1410.67, -13622.33, -1286.34, -13871.87, -1410.67, -13874.19, -1427, -13622.33, -1286.34, -13874.19, -1427, -13875, -1444.23, -13622.33, -1286.34, -13875, -1444.23, -13875, -1473, -13622.33, -1286.34, -13875, -1473, -13400, -1473, -13622.33, -1286.34, -13400, -1473, -13400, -1385.53, -13622.33, -1286.34, -13400, -1385.53, -13501.37, -1330.03, -13622.33, -1286.34, -13501.37, -1330.03, -13535.12, -1314.38, -13622.33, -1286.34, -13535.12, -1314.38, -13551.53, -1307.8, -13551.53, -1307.8, -13586.71, -1295.79, -13622.33, -1286.34 } },
		{ block = "B14", kind = "carpark", top = 8.35, tris = { -14260.54, -2041.77, -14260.84, -2042.28, -14255.42, -2044.73, -14260.54, -2041.77, -14255.42, -2044.73, -14234.7, -2052.47, -14260.54, -2041.77, -14234.7, -2052.47, -14201.87, -2061.2, -14260.54, -2041.77, -14201.87, -2061.2, -14168.5, -2066.17, -14260.54, -2041.77, -14168.5, -2066.17, -14133.82, -2067.41, -14260.54, -2041.77, -14133.82, -2067.41, -14063.29, -2066.33, -14260.54, -2041.77, -14063.29, -2066.33, -14063.29, -1827.71, -14260.54, -2041.77, -14063.29, -1827.71, -14088.47, -1825.92, -14260.54, -2041.77, -14088.47, -1825.92, -14103.19, -1824.87, -14103.19, -1824.87, -14127.34, -1822.88, -14137.87, -1840.19, -14103.19, -1824.87, -14137.87, -1840.19, -14198.23, -1939.39, -14103.19, -1824.87, -14198.23, -1939.39, -14260.54, -2041.77 } },
		{ block = "B14", kind = "carpark", top = 1.6, tris = { -14061.29, -1827.85, -14061.29, -2066.3, -13976.71, -2065, -14061.29, -1827.85, -13976.71, -2065, -13947, -2065, -13947, -2065, -13947, -1831, -13979.94, -1831, -13947, -2065, -13979.94, -1831, -13990.5, -1831, -13947, -2065, -13990.5, -1831, -14001.61, -1831, -13947, -2065, -14001.61, -1831, -14032.55, -1829.9, -13947, -2065, -14032.55, -1829.9, -14061.29, -1827.85 } },
		{ block = "B10", kind = "carpark", top = 6.6, tris = { -14382.87, -2123.55, -14546.19, -2024.17, -14581.04, -2087.4, -14382.87, -2123.55, -14581.04, -2087.4, -14589.64, -2103.01, -14382.87, -2123.55, -14589.64, -2103.01, -14579.76, -2114.64, -14382.87, -2123.55, -14579.76, -2114.64, -14571.12, -2124.69, -14382.87, -2123.55, -14571.12, -2124.69, -14559.39, -2137.37, -14382.87, -2123.55, -14559.39, -2137.37, -14547.18, -2148.74, -14382.87, -2123.55, -14547.18, -2148.74, -14534.17, -2159.17, -14382.87, -2123.55, -14534.17, -2159.17, -14520.4, -2168.62, -14382.87, -2123.55, -14520.4, -2168.62, -14505.93, -2177.06, -14382.87, -2123.55, -14505.93, -2177.06, -14482.22, -2188.72, -14382.87, -2123.55, -14482.22, -2188.72, -14467.83, -2193.71, -14382.87, -2123.55, -14467.83, -2193.71, -14452.72, -2197.24, -14382.87, -2123.55, -14452.72, -2197.24, -14437.58, -2199.15, -14437.58, -2199.15, -14428.89, -2199.18, -14417.59, -2180.6, -14437.58, -2199.15, -14417.59, -2180.6, -14408.96, -2166.42, -14437.58, -2199.15, -14408.96, -2166.42, -14400.33, -2152.25, -14437.58, -2199.15, -14400.33, -2152.25, -14382.87, -2123.55 } },
		{ block = "B10", kind = "carpark", top = 14.6, tris = { -14350.75, -2070.76, -14349, -2067.89, -14358.56, -2062.72, -14350.75, -2070.76, -14358.56, -2062.72, -14368.61, -2056.62, -14350.75, -2070.76, -14368.61, -2056.62, -14402.64, -2032.51, -14499.71, -1943.04, -14500.81, -1941.82, -14502.43, -1944.75, -14477.72, -1964.26, -14499.71, -1943.04, -14502.43, -1944.75, -14454.73, -1986.01, -14477.72, -1964.26, -14502.43, -1944.75, -14448.17, -1992.21, -14454.73, -1986.01, -14502.43, -1944.75, -14441.43, -1998.59, -14448.17, -1992.21, -14502.43, -1944.75, -14419.4, -2018.75, -14441.43, -1998.59, -14502.43, -1944.75, -14419.4, -2018.75, -14502.43, -1944.75, -14541.64, -2015.92, -14402.64, -2032.51, -14419.4, -2018.75, -14541.64, -2015.92, -14350.75, -2070.76, -14402.64, -2032.51, -14541.64, -2015.92, -14350.75, -2070.76, -14541.64, -2015.92, -14545.22, -2022.42, -14350.75, -2070.76, -14545.22, -2022.42, -14381.83, -2121.84, -14350.75, -2070.76, -14381.83, -2121.84, -14361.79, -2088.91, -14361.79, -2088.91, -14356.91, -2080.9, -14350.75, -2070.76 } },
		{ block = "B13", kind = "carpark", top = 17.1, tris = { -14657.65, -1765.9, -14650.16, -1755.16, -14662.98, -1738.76, -14657.65, -1765.9, -14662.98, -1738.76, -14672.48, -1726.6, -14657.65, -1765.9, -14672.48, -1726.6, -14718.64, -1667.55, -14657.65, -1765.9, -14718.64, -1667.55, -14737.79, -1644.87, -14657.65, -1765.9, -14737.79, -1644.87, -14748.51, -1633.95, -14657.65, -1765.9, -14748.51, -1633.95, -14847.59, -1776.08, -14657.65, -1765.9, -14847.59, -1776.08, -14843.06, -1777.27, -14657.65, -1765.9, -14843.06, -1777.27, -14820.76, -1787.51, -14657.65, -1765.9, -14820.76, -1787.51, -14800.54, -1801.42, -14657.65, -1765.9, -14800.54, -1801.42, -14783.87, -1817.74, -14657.65, -1765.9, -14783.87, -1817.74, -14752.69, -1854.56, -14657.65, -1765.9, -14752.69, -1854.56, -14741.79, -1868.91, -14741.79, -1868.91, -14735.61, -1877.73, -14735.45, -1877.5, -14741.79, -1868.91, -14735.45, -1877.5, -14729.32, -1868.7, -14741.79, -1868.91, -14729.32, -1868.7, -14700.72, -1827.68, -14741.79, -1868.91, -14700.72, -1827.68, -14668.06, -1780.83, -14741.79, -1868.91, -14668.06, -1780.83, -14657.65, -1765.9 } },
		{ block = "B13", kind = "carpark", top = 1.6, tris = { -14849.65, -1775.53, -14749.94, -1632.5, -14758.58, -1623.68, -14849.65, -1775.53, -14758.58, -1623.68, -14814.82, -1570.49, -14849.65, -1775.53, -14814.82, -1570.49, -14827.91, -1559.58, -14849.65, -1775.53, -14827.91, -1559.58, -14841.44, -1550.94, -14849.65, -1775.53, -14841.44, -1550.94, -14855.95, -1544.08, -14849.65, -1775.53, -14855.95, -1544.08, -14871.21, -1539.1, -14849.65, -1775.53, -14871.21, -1539.1, -14886.98, -1536.07, -14849.65, -1775.53, -14886.98, -1536.07, -14903.98, -1535, -14849.65, -1775.53, -14903.98, -1535, -14911.5, -1535, -14849.65, -1775.53, -14911.5, -1535, -14949, -1535, -14949, -1535, -14949, -1769, -14920.84, -1769, -14949, -1535, -14920.84, -1769, -14910.98, -1769, -14949, -1535, -14910.98, -1769, -14900.24, -1769, -14949, -1535, -14900.24, -1769, -14867.25, -1770.88, -14949, -1535, -14867.25, -1770.88, -14849.65, -1775.53 } },
		{ block = "B03", kind = "square", top = 6.6, tris = { -14020.49, -1645.69, -14092.95, -1764.44, -14084.14, -1765.07, -14020.49, -1645.69, -14084.14, -1765.07, -14029.3, -1768.98, -14020.49, -1645.69, -14029.3, -1768.98, -14000.53, -1770, -14020.49, -1645.69, -14000.53, -1770, -13990.5, -1770, -14020.49, -1645.69, -13990.5, -1770, -13979.94, -1770, -14020.49, -1645.69, -13979.94, -1770, -13946, -1770, -14020.49, -1645.69, -13946, -1770, -13946, -1570.97, -14020.49, -1645.69, -13946, -1570.97, -13947.5, -1572.08, -14020.49, -1645.69, -13947.5, -1572.08, -13974.44, -1592.68, -14020.49, -1645.69, -13974.44, -1592.68, -13996.28, -1613.71, -13996.28, -1613.71, -14005.33, -1624.28, -14020.49, -1645.69 } },
		{ block = "B12", kind = "carpark", top = 4.85, tris = { -14154.9, -1546.38, -14061.4, -1597.9, -14053.49, -1586.74, -14154.9, -1546.38, -14053.49, -1586.74, -14040.71, -1571.81, -14154.9, -1546.38, -14040.71, -1571.81, -14014.25, -1546.33, -14014.25, -1546.33, -13999.74, -1535.23, -14014.51, -1535.39, -14014.25, -1546.33, -14014.51, -1535.39, -14140.07, -1545.99, -14014.25, -1546.33, -14140.07, -1545.99, -14154.9, -1546.38 } },
		{ block = "B12", kind = "carpark", top = 13.85, tris = { -14345.87, -1672.75, -14316.97, -1692.47, -14292.74, -1706.22, -14345.87, -1672.75, -14292.74, -1706.22, -14279.44, -1713.05, -14345.87, -1672.75, -14279.44, -1713.05, -14238.66, -1732.8, -14345.87, -1672.75, -14238.66, -1732.8, -14223.26, -1739.09, -14345.87, -1672.75, -14223.26, -1739.09, -14196.71, -1747.9, -14345.87, -1672.75, -14196.71, -1747.9, -14182.21, -1751.81, -14345.87, -1672.75, -14182.21, -1751.81, -14159.59, -1756.61, -14345.87, -1672.75, -14159.59, -1756.61, -14151.64, -1743.55, -14345.87, -1672.75, -14151.64, -1743.55, -14145.41, -1733.32, -14345.87, -1672.75, -14145.41, -1733.32, -14071.48, -1612.14, -14345.87, -1672.75, -14071.48, -1612.14, -14062.56, -1599.55, -14345.87, -1672.75, -14062.56, -1599.55, -14158.85, -1546.48, -14345.87, -1672.75, -14158.85, -1546.48, -14179.56, -1547.03, -14345.87, -1672.75, -14179.56, -1547.03, -14200.97, -1545.62, -14345.87, -1672.75, -14200.97, -1545.62, -14240.98, -1539.26, -14345.87, -1672.75, -14240.98, -1539.26, -14279.92, -1528.07, -14345.87, -1672.75, -14279.92, -1528.07, -14290.26, -1524.03, -14345.87, -1672.75, -14290.26, -1524.03, -14302.1, -1519.08, -14345.87, -1672.75, -14302.1, -1519.08, -14337.56, -1583.42, -14345.87, -1672.75, -14337.56, -1583.42, -14373.92, -1649.4, -14373.92, -1649.4, -14365.86, -1656.55, -14345.87, -1672.75 } },
		{ block = "B07", kind = "market", top = -11.4, tris = { -13748.8, -660.04, -13786.92, -729.22, -13777.45, -737.83, -13748.8, -660.04, -13777.45, -737.83, -13762.73, -753.67, -13748.8, -660.04, -13762.73, -753.67, -13731.83, -789.23, -13748.8, -660.04, -13731.83, -789.23, -13708.11, -819.04, -13748.8, -660.04, -13708.11, -819.04, -13687.03, -850.76, -13748.8, -660.04, -13687.03, -850.76, -13674.74, -871.1, -13748.8, -660.04, -13674.74, -871.1, -13637.29, -798.67, -13748.8, -660.04, -13637.29, -798.67, -13585.27, -700.45, -13748.8, -660.04, -13585.27, -700.45, -13602.59, -686.72, -13748.8, -660.04, -13602.59, -686.72, -13709.52, -601.98, -13709.52, -601.98, -13714.58, -597.96, -13748.8, -660.04 } },
		{ block = "B17", kind = "carpark", top = -0.4, tris = { -13275.74, -816.85, -13278.22, -821.36, -13236.74, -836.95, -13275.74, -816.85, -13236.74, -836.95, -13200.23, -850.17, -13275.74, -816.85, -13200.23, -850.17, -13168.47, -860.18, -13275.74, -816.85, -13168.47, -860.18, -13136.62, -867.35, -13275.74, -816.85, -13136.62, -867.35, -13104.26, -871.83, -13275.74, -816.85, -13104.26, -871.83, -12940.1, -880.85, -13275.74, -816.85, -12940.1, -880.85, -12896.78, -881, -13275.74, -816.85, -12896.78, -881, -12862, -881, -13275.74, -816.85, -12862, -881, -12862, -647, -13275.74, -816.85, -12862, -647, -12920.81, -647, -13275.74, -816.85, -12920.81, -647, -12951.19, -645.37, -13275.74, -816.85, -12951.19, -645.37, -13135.03, -615.83, -13275.74, -816.85, -13135.03, -615.83, -13154.39, -611.99, -13154.39, -611.99, -13161.71, -609.93, -13165.14, -616.15, -13154.39, -611.99, -13165.14, -616.15, -13221.76, -718.91, -13154.39, -611.99, -13221.76, -718.91, -13275.74, -816.85 } },
	}
	-- the bays: painted lines on the pavings (a x, a z, b x, b z, the paving's top)
	ZC.bays = {
		-14003.21, -771.79, -13983.06, -780.63, -0.4, -14007.23, -780.95, -13987.08, -789.79, -0.4, -14011.24, -790.11, -13991.1, -798.95, -0.4, -14015.26, -799.27, -13995.12, -808.11, -0.4,
		-14019.28, -808.42, -13999.13, -817.26, -0.4, -14023.3, -817.58, -14003.15, -826.42, -0.4, -14027.31, -826.74, -14007.17, -835.58, -0.4, -14031.33, -835.9, -14011.19, -844.73, -0.4,
		-14035.35, -845.05, -14015.2, -853.89, -0.4, -14039.37, -854.21, -14019.22, -863.05, -0.4, -14043.39, -863.37, -14023.24, -872.21, -0.4, -14047.4, -872.52, -14027.26, -881.36, -0.4,
		-14051.42, -881.68, -14031.28, -890.52, -0.4, -14055.44, -890.84, -14035.29, -899.68, -0.4, -14059.46, -900, -14039.31, -908.84, -0.4, -14063.48, -909.15, -14043.33, -917.99, -0.4,
		-14067.49, -918.31, -14047.35, -927.15, -0.4, -14071.51, -927.47, -14051.37, -936.31, -0.4, -14075.53, -936.63, -14055.38, -945.47, -0.4, -14079.55, -945.78, -14059.4, -954.62, -0.4,
		-14083.57, -954.94, -14063.42, -963.78, -0.4, -14087.58, -964.1, -14067.44, -972.94, -0.4, -14091.6, -973.26, -14071.45, -982.09, -0.4, -14095.62, -982.41, -14075.47, -991.25, -0.4,
		-14099.64, -991.57, -14079.49, -1000.41, -0.4, -14103.65, -1000.73, -14083.51, -1009.57, -0.4, -14107.67, -1009.88, -14087.53, -1018.72, -0.4, -14111.69, -1019.04, -14091.54, -1027.88, -0.4,
		-14115.71, -1028.2, -14095.56, -1037.04, -0.4, -14119.73, -1037.36, -14099.58, -1046.2, -0.4, -13956.51, -792.29, -13936.36, -801.12, -0.4, -13960.52, -801.44, -13940.38, -810.28, -0.4,
		-13964.54, -810.6, -13944.39, -819.44, -0.4, -13968.56, -819.76, -13948.41, -828.6, -0.4, -13972.58, -828.91, -13952.43, -837.75, -0.4, -13976.59, -838.07, -13956.45, -846.91, -0.4,
		-13980.61, -847.23, -13960.47, -856.07, -0.4, -13984.63, -856.39, -13964.48, -865.23, -0.4, -13988.65, -865.54, -13968.5, -874.38, -0.4, -13992.67, -874.7, -13972.52, -883.54, -0.4,
		-13996.68, -883.86, -13976.54, -892.7, -0.4, -14000.7, -893.02, -13980.56, -901.86, -0.4, -14004.72, -902.17, -13984.57, -911.01, -0.4, -14008.74, -911.33, -13988.59, -920.17, -0.4,
		-14012.76, -920.49, -13992.61, -929.33, -0.4, -14016.77, -929.65, -13996.63, -938.48, -0.4, -14020.79, -938.8, -14000.65, -947.64, -0.4, -14024.81, -947.96, -14004.66, -956.8, -0.4,
		-14028.83, -957.12, -14008.68, -965.96, -0.4, -14032.84, -966.27, -14012.7, -975.11, -0.4, -14036.86, -975.43, -14016.72, -984.27, -0.4, -14040.88, -984.59, -14020.73, -993.43, -0.4,
		-14044.9, -993.75, -14024.75, -1002.59, -0.4, -14048.92, -1002.9, -14028.77, -1011.74, -0.4, -14052.93, -1012.06, -14032.79, -1020.9, -0.4, -14056.95, -1021.22, -14036.81, -1030.06, -0.4,
		-14060.97, -1030.38, -14040.82, -1039.22, -0.4, -14064.99, -1039.53, -14044.84, -1048.37, -0.4, -14069.01, -1048.69, -14048.86, -1057.53, -0.4, -14073.02, -1057.85, -14052.88, -1066.69, -0.4,
		-13909.8, -812.78, -13889.66, -821.62, -0.4, -13913.82, -821.93, -13893.67, -830.77, -0.4, -13917.84, -831.09, -13897.69, -839.93, -0.4, -13921.86, -840.25, -13901.71, -849.09, -0.4,
		-13925.87, -849.41, -13905.73, -858.25, -0.4, -13929.89, -858.56, -13909.75, -867.4, -0.4, -13933.91, -867.72, -13913.76, -876.56, -0.4, -13937.93, -876.88, -13917.78, -885.72, -0.4,
		-13941.95, -886.04, -13921.8, -894.87, -0.4, -13945.96, -895.19, -13925.82, -904.03, -0.4, -13949.98, -904.35, -13929.84, -913.19, -0.4, -13954, -913.51, -13933.85, -922.35, -0.4,
		-13958.02, -922.66, -13937.87, -931.5, -0.4, -13962.04, -931.82, -13941.89, -940.66, -0.4, -13966.05, -940.98, -13945.91, -949.82, -0.4, -13970.07, -950.14, -13949.92, -958.98, -0.4,
		-13974.09, -959.29, -13953.94, -968.13, -0.4, -13978.11, -968.45, -13957.96, -977.29, -0.4, -13982.12, -977.61, -13961.98, -986.45, -0.4, -13986.14, -986.77, -13966, -995.61, -0.4,
		-13990.16, -995.92, -13970.01, -1004.76, -0.4, -13994.18, -1005.08, -13974.03, -1013.92, -0.4, -13998.2, -1014.24, -13978.05, -1023.08, -0.4, -14002.21, -1023.4, -13982.07, -1032.23, -0.4,
		-14006.23, -1032.55, -13986.09, -1041.39, -0.4, -14010.25, -1041.71, -13990.1, -1050.55, -0.4, -14014.27, -1050.87, -13994.12, -1059.71, -0.4, -14018.29, -1060.02, -13998.14, -1068.86, -0.4,
		-14022.3, -1069.18, -14002.16, -1078.02, -0.4, -14026.32, -1078.34, -14006.18, -1087.18, -0.4, -13891.23, -897.37, -13871.08, -906.21, -0.4, -13895.24, -906.53, -13875.1, -915.37, -0.4,
		-13899.26, -915.68, -13879.12, -924.52, -0.4, -13903.28, -924.84, -13883.13, -933.68, -0.4, -13907.3, -934, -13887.15, -942.84, -0.4, -13911.31, -943.16, -13891.17, -952, -0.4,
		-13915.33, -952.31, -13895.19, -961.15, -0.4, -13919.35, -961.47, -13899.2, -970.31, -0.4, -13923.37, -970.63, -13903.22, -979.47, -0.4, -13927.39, -979.79, -13907.24, -988.62, -0.4,
		-13931.4, -988.94, -13911.26, -997.78, -0.4, -13935.42, -998.1, -13915.28, -1006.94, -0.4, -13939.44, -1007.26, -13919.29, -1016.1, -0.4, -13943.46, -1016.41, -13923.31, -1025.25, -0.4,
		-13947.48, -1025.57, -13927.33, -1034.41, -0.4, -13951.49, -1034.73, -13931.35, -1043.57, -0.4, -13955.51, -1043.89, -13935.37, -1052.73, -0.4, -13959.53, -1053.04, -13939.38, -1061.88, -0.4,
		-13963.55, -1062.2, -13943.4, -1071.04, -0.4, -13967.57, -1071.36, -13947.42, -1080.2, -0.4, -13971.58, -1080.52, -13951.44, -1089.36, -0.4, -13975.6, -1089.67, -13955.45, -1098.51, -0.4,
		-13979.62, -1098.83, -13959.47, -1107.67, -0.4, -13852.56, -936.17, -13832.41, -945.01, -0.4, -13856.58, -945.33, -13836.43, -954.17, -0.4, -13860.59, -954.49, -13840.45, -963.33, -0.4,
		-13864.61, -963.65, -13844.47, -972.49, -0.4, -13868.63, -972.8, -13848.48, -981.64, -0.4, -13872.65, -981.96, -13852.5, -990.8, -0.4, -13876.67, -991.12, -13856.52, -999.96, -0.4,
		-13880.68, -1000.28, -13860.54, -1009.12, -0.4, -13884.7, -1009.43, -13864.56, -1018.27, -0.4, -13888.72, -1018.59, -13868.57, -1027.43, -0.4, -13892.74, -1027.75, -13872.59, -1036.59, -0.4,
		-13896.76, -1036.91, -13876.61, -1045.74, -0.4, -13900.77, -1046.06, -13880.63, -1054.9, -0.4, -13904.79, -1055.22, -13884.65, -1064.06, -0.4, -13908.81, -1064.38, -13888.66, -1073.22, -0.4,
		-13912.83, -1073.53, -13892.68, -1082.37, -0.4, -13916.84, -1082.69, -13896.7, -1091.53, -0.4, -13920.86, -1091.85, -13900.72, -1100.69, -0.4, -13924.88, -1101.01, -13904.73, -1109.85, -0.4,
		-13928.9, -1110.16, -13908.75, -1119, -0.4, -13932.92, -1119.32, -13912.77, -1128.16, -0.4, -13769.7, -874.25, -13749.55, -883.09, -0.4, -13773.71, -883.41, -13753.57, -892.25, -0.4,
		-13777.73, -892.56, -13757.59, -901.4, -0.4, -13781.75, -901.72, -13761.6, -910.56, -0.4, -13842.02, -1039.08, -13821.87, -1047.92, -0.4, -13846.04, -1048.24, -13825.89, -1057.08, -0.4,
		-13850.05, -1057.4, -13829.91, -1066.24, -0.4, -13854.07, -1066.55, -13833.92, -1075.39, -0.4, -13858.09, -1075.71, -13837.94, -1084.55, -0.4, -13862.11, -1084.87, -13841.96, -1093.71, -0.4,
		-13866.12, -1094.03, -13845.98, -1102.87, -0.4, -13870.14, -1103.18, -13850, -1112.02, -0.4, -13874.16, -1112.34, -13854.01, -1121.18, -0.4, -13878.18, -1121.5, -13858.03, -1130.34, -0.4,
		-13882.2, -1130.66, -13862.05, -1139.49, -0.4, -13531, -1455, -13531, -1433, 0.6, -13521, -1455, -13521, -1433, 0.6, -13511, -1455, -13511, -1433, 0.6,
		-13501, -1455, -13501, -1433, 0.6, -13491, -1455, -13491, -1433, 0.6, -13481, -1455, -13481, -1433, 0.6, -13471, -1455, -13471, -1433, 0.6,
		-13461, -1455, -13461, -1433, 0.6, -13451, -1455, -13451, -1433, 0.6, -13441, -1455, -13441, -1433, 0.6, -13431, -1455, -13431, -1433, 0.6,
		-13421, -1455, -13421, -1433, 0.6, -13411, -1455, -13411, -1433, 0.6, -13531, -1404, -13531, -1382, 0.6, -13521, -1404, -13521, -1382, 0.6,
		-13511, -1404, -13511, -1382, 0.6, -13501, -1404, -13501, -1382, 0.6, -13491, -1404, -13491, -1382, 0.6, -13481, -1404, -13481, -1382, 0.6,
		-13471, -1404, -13471, -1382, 0.6, -13461, -1404, -13461, -1382, 0.6, -13451, -1404, -13451, -1382, 0.6, -13441, -1404, -13441, -1382, 0.6,
		-13431, -1404, -13431, -1382, 0.6, -13421, -1404, -13421, -1382, 0.6, -13831, -1353, -13831, -1331, 0.6, -13821, -1353, -13821, -1331, 0.6,
		-13811, -1353, -13811, -1331, 0.6, -13801, -1353, -13801, -1331, 0.6, -13791, -1353, -13791, -1331, 0.6, -13781, -1353, -13781, -1331, 0.6,
		-13771, -1353, -13771, -1331, 0.6, -13761, -1353, -13761, -1331, 0.6, -13751, -1353, -13751, -1331, 0.6, -13741, -1353, -13741, -1331, 0.6,
		-13731, -1353, -13731, -1331, 0.6, -13721, -1353, -13721, -1331, 0.6, -13711, -1353, -13711, -1331, 0.6, -13701, -1353, -13701, -1331, 0.6,
		-13691, -1353, -13691, -1331, 0.6, -13681, -1353, -13681, -1331, 0.6, -13671, -1353, -13671, -1331, 0.6, -13661, -1353, -13661, -1331, 0.6,
		-13651, -1353, -13651, -1331, 0.6, -13641, -1353, -13641, -1331, 0.6, -13631, -1353, -13631, -1331, 0.6, -13621, -1353, -13621, -1331, 0.6,
		-13611, -1353, -13611, -1331, 0.6, -13601, -1353, -13601, -1331, 0.6, -13591, -1353, -13591, -1331, 0.6, -13581, -1353, -13581, -1331, 0.6,
		-13571, -1353, -13571, -1331, 0.6, -13561, -1353, -13561, -1331, 0.6, -13551, -1353, -13551, -1331, 0.6, -13541, -1353, -13541, -1331, 0.6,
		-13531, -1353, -13531, -1331, 0.6, -13521, -1353, -13521, -1331, 0.6, -13801, -1302, -13801, -1280, 0.6, -13791, -1302, -13791, -1280, 0.6,
		-13781, -1302, -13781, -1280, 0.6, -13771, -1302, -13771, -1280, 0.6, -13761, -1302, -13761, -1280, 0.6, -13751, -1302, -13751, -1280, 0.6,
		-13741, -1302, -13741, -1280, 0.6, -13731, -1302, -13731, -1280, 0.6, -13721, -1302, -13721, -1280, 0.6, -13711, -1302, -13711, -1280, 0.6,
		-13701, -1302, -13701, -1280, 0.6, -13691, -1302, -13691, -1280, 0.6, -13681, -1302, -13681, -1280, 0.6, -14081.29, -2052.33, -14103.29, -2052.33, 8.35,
		-14081.29, -2042.33, -14103.29, -2042.33, 8.35, -14081.29, -2032.33, -14103.29, -2032.33, 8.35, -14081.29, -2022.33, -14103.29, -2022.33, 8.35, -14081.29, -2012.33, -14103.29, -2012.33, 8.35,
		-14081.29, -2002.33, -14103.29, -2002.33, 8.35, -14081.29, -1992.33, -14103.29, -1992.33, 8.35, -14081.29, -1952.33, -14103.29, -1952.33, 8.35, -14081.29, -1942.33, -14103.29, -1942.33, 8.35,
		-14081.29, -1932.33, -14103.29, -1932.33, 8.35, -14081.29, -1922.33, -14103.29, -1922.33, 8.35, -14081.29, -1912.33, -14103.29, -1912.33, 8.35, -14081.29, -1902.33, -14103.29, -1902.33, 8.35,
		-14081.29, -1892.33, -14103.29, -1892.33, 8.35, -14081.29, -1882.33, -14103.29, -1882.33, 8.35, -14081.29, -1872.33, -14103.29, -1872.33, 8.35, -14081.29, -1862.33, -14103.29, -1862.33, 8.35,
		-14081.29, -1852.33, -14103.29, -1852.33, 8.35, -14081.29, -1842.33, -14103.29, -1842.33, 8.35, -14081.29, -1832.33, -14103.29, -1832.33, 8.35, -14132.29, -1922.33, -14154.29, -1922.33, 8.35,
		-14132.29, -1912.33, -14154.29, -1912.33, 8.35, -14132.29, -1902.33, -14154.29, -1902.33, 8.35, -14132.29, -1892.33, -14154.29, -1892.33, 8.35, -14132.29, -1882.33, -14154.29, -1882.33, 8.35,
		-14183.29, -2052.33, -14205.29, -2052.33, 8.35, -14183.29, -2042.33, -14205.29, -2042.33, 8.35, -14043.29, -1841.85, -14021.29, -1841.85, 1.6, -14043.29, -1851.85, -14021.29, -1851.85, 1.6,
		-14043.29, -1861.85, -14021.29, -1861.85, 1.6, -14043.29, -1871.85, -14021.29, -1871.85, 1.6, -14043.29, -1881.85, -14021.29, -1881.85, 1.6, -13992.29, -1841.85, -13970.29, -1841.85, 1.6,
		-13992.29, -1851.85, -13970.29, -1851.85, 1.6, -13992.29, -1861.85, -13970.29, -1861.85, 1.6, -13992.29, -1871.85, -13970.29, -1871.85, 1.6, -13992.29, -1881.85, -13970.29, -1881.85, 1.6,
		-14404.18, -2131.65, -14415.62, -2150.44, 6.6, -14412.73, -2126.45, -14424.16, -2145.24, 6.6, -14421.27, -2121.25, -14432.71, -2140.04, 6.6, -14429.81, -2116.05, -14441.25, -2134.85, 6.6,
		-14438.36, -2110.85, -14449.79, -2129.65, 6.6, -14446.9, -2105.66, -14458.33, -2124.45, 6.6, -14455.44, -2100.46, -14466.88, -2119.25, 6.6, -14439.24, -2170.02, -14450.67, -2188.81, 6.6,
		-14447.78, -2164.82, -14459.22, -2183.61, 6.6, -14456.32, -2159.62, -14467.76, -2178.41, 6.6, -14464.87, -2154.42, -14476.3, -2173.22, 6.6, -14473.41, -2149.22, -14484.84, -2168.02, 6.6,
		-14481.95, -2144.03, -14493.39, -2162.82, 6.6, -14523.9, -2014.32, -14512.47, -1995.52, 14.6, -14515.36, -2019.52, -14503.93, -2000.72, 14.6, -14506.82, -2024.71, -14495.38, -2005.92, 14.6,
		-14498.28, -2029.91, -14486.84, -2011.12, 14.6, -14489.73, -2035.11, -14478.3, -2016.32, 14.6, -14481.19, -2040.31, -14469.75, -2021.51, 14.6, -14472.65, -2045.51, -14461.21, -2026.71, 14.6,
		-14464.11, -2050.7, -14452.67, -2031.91, 14.6, -14455.56, -2055.9, -14444.13, -2037.11, 14.6, -14447.02, -2061.1, -14435.58, -2042.31, 14.6, -14438.48, -2066.3, -14427.04, -2047.5, 14.6,
		-14747.47, -1663.93, -14729.42, -1676.51, 17.1, -14753.19, -1672.13, -14735.14, -1684.71, 17.1, -14758.91, -1680.34, -14740.86, -1692.92, 17.1, -14816.09, -1762.37, -14798.05, -1774.95, 17.1,
		-14821.81, -1770.57, -14803.77, -1783.16, 17.1, -14711.35, -1701.3, -14693.3, -1713.88, 17.1, -14717.07, -1709.5, -14699.02, -1722.08, 17.1, -14774.26, -1791.54, -14756.21, -1804.12, 17.1,
		-14779.98, -1799.74, -14761.93, -1812.32, 17.1, -14785.69, -1807.94, -14767.65, -1820.52, 17.1, -14732.42, -1820.7, -14714.37, -1833.28, 17.1, -14738.14, -1828.91, -14720.09, -1841.49, 17.1,
		-14743.86, -1837.11, -14725.81, -1849.69, 17.1, -14749.58, -1845.31, -14731.53, -1857.89, 17.1, -14931, -1699, -14909, -1699, 1.6, -14931, -1709, -14909, -1709, 1.6,
		-14931, -1719, -14909, -1719, 1.6, -14931, -1729, -14909, -1729, 1.6, -14931, -1739, -14909, -1739, 1.6, -14931, -1749, -14909, -1749, 1.6,
		-14931, -1759, -14909, -1759, 1.6, -14880, -1699, -14858, -1699, 1.6, -14880, -1709, -14858, -1709, 1.6, -14880, -1719, -14858, -1719, 1.6,
		-14880, -1729, -14858, -1729, 1.6, -14880, -1739, -14858, -1739, 1.6, -14880, -1749, -14858, -1749, 1.6, -14880, -1759, -14858, -1759, 1.6,
		-14829, -1589, -14807, -1589, 1.6, -14829, -1599, -14807, -1599, 1.6, -14829, -1609, -14807, -1609, 1.6, -14829, -1619, -14807, -1619, 1.6,
		-14829, -1629, -14807, -1629, 1.6, -14829, -1639, -14807, -1639, 1.6, -14829, -1649, -14807, -1649, 1.6, -14829, -1659, -14807, -1659, 1.6,
		-14829, -1669, -14807, -1669, 1.6, -14829, -1679, -14807, -1679, 1.6, -14829, -1689, -14807, -1689, 1.6, -14829, -1699, -14807, -1699, 1.6,
		-14056.84, -1557.02, -14054.99, -1578.95, 4.85, -14066.81, -1557.86, -14064.96, -1579.79, 4.85, -14076.77, -1558.71, -14074.92, -1580.63, 4.85, -14153.49, -1711.99, -14172.27, -1700.54, 13.85,
		-14148.28, -1703.46, -14167.06, -1692, 13.85, -14143.07, -1694.92, -14161.85, -1683.46, 13.85, -14137.86, -1686.38, -14156.64, -1674.93, 13.85, -14132.66, -1677.85, -14151.44, -1666.39, 13.85,
		-14127.45, -1669.31, -14146.23, -1657.85, 13.85, -14122.24, -1660.77, -14141.02, -1649.32, 13.85, -14117.03, -1652.24, -14135.81, -1640.78, 13.85, -14111.82, -1643.7, -14130.6, -1632.24, 13.85,
		-14106.61, -1635.16, -14125.4, -1623.71, 13.85, -14101.41, -1626.63, -14120.19, -1615.17, 13.85, -14096.2, -1618.09, -14114.98, -1606.63, 13.85, -14090.99, -1609.55, -14109.77, -1598.1, 13.85,
		-14085.78, -1601.02, -14104.56, -1589.56, 13.85, -14197.03, -1685.43, -14215.81, -1673.97, 13.85, -14191.82, -1676.89, -14210.6, -1665.44, 13.85, -14186.61, -1668.36, -14205.39, -1656.9, 13.85,
		-14181.4, -1659.82, -14200.18, -1648.36, 13.85, -14176.19, -1651.28, -14194.97, -1639.83, 13.85, -14170.98, -1642.75, -14189.76, -1631.29, 13.85, -14165.78, -1634.21, -14184.56, -1622.75, 13.85,
		-14160.57, -1625.67, -14179.35, -1614.22, 13.85, -14155.36, -1617.14, -14174.14, -1605.68, 13.85, -14150.15, -1608.6, -14168.93, -1597.14, 13.85, -14144.94, -1600.06, -14163.72, -1588.61, 13.85,
		-14139.73, -1591.53, -14158.52, -1580.07, 13.85, -14134.53, -1582.99, -14153.31, -1571.53, 13.85, -14129.32, -1574.45, -14148.1, -1563, 13.85, -14235.35, -1650.33, -14254.13, -1638.87, 13.85,
		-14230.15, -1641.8, -14248.93, -1630.34, 13.85, -14224.94, -1633.26, -14243.72, -1621.8, 13.85, -14219.73, -1624.72, -14238.51, -1613.26, 13.85, -14214.52, -1616.19, -14233.3, -1604.73, 13.85,
		-14209.31, -1607.65, -14228.09, -1596.19, 13.85, -14204.1, -1599.11, -14222.89, -1587.65, 13.85, -14198.9, -1590.58, -14217.68, -1579.12, 13.85, -14193.69, -1582.04, -14212.47, -1570.58, 13.85,
		-14188.48, -1573.5, -14207.26, -1562.04, 13.85, -14183.27, -1564.97, -14202.05, -1553.51, 13.85, -14284.1, -1632.31, -14302.88, -1620.85, 13.85, -14278.89, -1623.77, -14297.67, -1612.31, 13.85,
		-14273.68, -1615.23, -14292.46, -1603.78, 13.85, -14268.47, -1606.7, -14287.26, -1595.24, 13.85, -14263.27, -1598.16, -14282.05, -1586.7, 13.85, -14258.06, -1589.62, -14276.84, -1578.17, 13.85,
		-14252.85, -1581.09, -14271.63, -1569.63, 13.85, -14247.64, -1572.55, -14266.42, -1561.09, 13.85, -14242.43, -1564.01, -14261.21, -1552.56, 13.85, -14237.23, -1555.48, -14256.01, -1544.02, 13.85,
		-13679.6, -648.65, -13693.27, -665.9, -11.4, -13711.28, -688.62, -13724.94, -705.86, -11.4, -13719.12, -682.41, -13732.78, -699.65, -11.4, -13726.95, -676.2, -13740.62, -693.44, -11.4,
		-13734.79, -669.99, -13748.46, -687.23, -11.4, -13688.1, -772.07, -13701.76, -789.31, -11.4, -13695.94, -765.86, -13709.6, -783.1, -11.4, -13703.77, -759.65, -13717.44, -776.89, -11.4,
		-13711.61, -753.44, -13725.27, -770.68, -11.4, -13742.96, -728.59, -13756.62, -745.83, -11.4, -13750.79, -722.38, -13764.46, -739.62, -11.4, -13758.63, -716.17, -13772.3, -733.41, -11.4,
		-12880, -777, -12902, -777, -0.4, -12880, -767, -12902, -767, -0.4, -12880, -757, -12902, -757, -0.4, -12880, -747, -12902, -747, -0.4,
		-12880, -737, -12902, -737, -0.4, -12880, -727, -12902, -727, -0.4, -12880, -717, -12902, -717, -0.4, -12880, -707, -12902, -707, -0.4,
		-12880, -697, -12902, -697, -0.4, -12880, -687, -12902, -687, -0.4, -12880, -677, -12902, -677, -0.4, -12880, -667, -12902, -667, -0.4,
		-12880, -657, -12902, -657, -0.4, -12931, -777, -12953, -777, -0.4, -12931, -767, -12953, -767, -0.4, -12931, -757, -12953, -757, -0.4,
		-12931, -747, -12953, -747, -0.4, -12931, -737, -12953, -737, -0.4, -12931, -727, -12953, -727, -0.4, -12931, -717, -12953, -717, -0.4,
		-12931, -707, -12953, -707, -0.4, -12931, -697, -12953, -697, -0.4, -12931, -687, -12953, -687, -0.4, -12931, -677, -12953, -677, -0.4,
		-12931, -667, -12953, -667, -0.4, -12931, -657, -12953, -657, -0.4, -12982, -777, -13004, -777, -0.4, -12982, -767, -13004, -767, -0.4,
		-12982, -757, -13004, -757, -0.4, -12982, -747, -13004, -747, -0.4, -12982, -737, -13004, -737, -0.4, -12982, -727, -13004, -727, -0.4,
		-12982, -717, -13004, -717, -0.4, -12982, -707, -13004, -707, -0.4, -12982, -697, -13004, -697, -0.4, -12982, -687, -13004, -687, -0.4,
		-12982, -677, -13004, -677, -0.4, -12982, -667, -13004, -667, -0.4, -12982, -657, -13004, -657, -0.4, -12982, -647, -13004, -647, -0.4,
		-13033, -767, -13055, -767, -0.4, -13033, -757, -13055, -757, -0.4, -13033, -747, -13055, -747, -0.4, -13033, -737, -13055, -737, -0.4,
		-13033, -727, -13055, -727, -0.4, -13033, -717, -13055, -717, -0.4, -13033, -707, -13055, -707, -0.4, -13033, -697, -13055, -697, -0.4,
		-13033, -687, -13055, -687, -0.4, -13033, -677, -13055, -677, -0.4, -13033, -667, -13055, -667, -0.4, -13033, -657, -13055, -657, -0.4,
		-13033, -647, -13055, -647, -0.4, -13084, -857, -13106, -857, -0.4, -13084, -847, -13106, -847, -0.4, -13084, -837, -13106, -837, -0.4,
		-13084, -827, -13106, -827, -0.4, -13084, -817, -13106, -817, -0.4, -13084, -807, -13106, -807, -0.4, -13084, -797, -13106, -797, -0.4,
		-13084, -787, -13106, -787, -0.4, -13084, -777, -13106, -777, -0.4, -13084, -767, -13106, -767, -0.4, -13084, -757, -13106, -757, -0.4,
		-13084, -747, -13106, -747, -0.4, -13084, -737, -13106, -737, -0.4, -13084, -727, -13106, -727, -0.4, -13084, -717, -13106, -717, -0.4,
		-13084, -707, -13106, -707, -0.4, -13084, -697, -13106, -697, -0.4, -13084, -687, -13106, -687, -0.4, -13084, -677, -13106, -677, -0.4,
		-13084, -667, -13106, -667, -0.4, -13084, -657, -13106, -657, -0.4, -13084, -647, -13106, -647, -0.4, -13084, -637, -13106, -637, -0.4,
		-13135, -857, -13157, -857, -0.4, -13135, -847, -13157, -847, -0.4, -13135, -837, -13157, -837, -0.4, -13135, -827, -13157, -827, -0.4,
		-13135, -817, -13157, -817, -0.4, -13135, -807, -13157, -807, -0.4, -13135, -797, -13157, -797, -0.4, -13135, -787, -13157, -787, -0.4,
		-13135, -777, -13157, -777, -0.4, -13135, -767, -13157, -767, -0.4, -13135, -757, -13157, -757, -0.4, -13135, -747, -13157, -747, -0.4,
		-13135, -737, -13157, -737, -0.4, -13135, -727, -13157, -727, -0.4, -13135, -717, -13157, -717, -0.4, -13135, -707, -13157, -707, -0.4,
		-13135, -697, -13157, -697, -0.4, -13135, -687, -13157, -687, -0.4, -13135, -677, -13157, -677, -0.4, -13135, -667, -13157, -667, -0.4,
		-13135, -657, -13157, -657, -0.4, -13135, -647, -13157, -647, -0.4, -13135, -637, -13157, -637, -0.4, -13135, -627, -13157, -627, -0.4,
		-13186, -837, -13208, -837, -0.4, -13186, -827, -13208, -827, -0.4, -13186, -817, -13208, -817, -0.4, -13186, -807, -13208, -807, -0.4,
		-13186, -797, -13208, -797, -0.4, -13186, -787, -13208, -787, -0.4, -13186, -777, -13208, -777, -0.4, -13186, -767, -13208, -767, -0.4,
		-13186, -757, -13208, -757, -0.4, -13186, -747, -13208, -747, -0.4, -13186, -737, -13208, -737, -0.4, -13186, -727, -13208, -727, -0.4,
		-13186, -717, -13208, -717, -0.4, -13186, -707, -13208, -707, -0.4, -13237, -817, -13259, -817, -0.4, -13237, -807, -13259, -807, -0.4,
		-13237, -797, -13259, -797, -0.4,
	}
	-- 11. THE BUILDINGS at the game's scale (contract F4's rule: Pack x0.62+; the city kit's at x1, look "harbor", its doors 7.5):
	-- id, kind (Pack | Kit), the Pack's model or the kit's spec (w, d, storeys, seed, maxParts), scale, centre x z (the Pack's
	-- pivot; the kit's walls' centre), front x z (toward its street), its footprint w d (the kit's whole extent), its base (the
	-- lot's ground: level - 0.2), block, fronts (1: at its street's level; 0: on its terrace behind a wall or a bank), parts
	ZC.buildings = {
		{ id = "Z1c_B04_01", kind = "Kit", kw = 30, kd = 37.5, storeys = 5, seed = 73701, maxParts = 75, scale = 1, x = -14619.67, z = -2011.24, fx = 0.876, fz = -0.483, w = 34.28, d = 46.98, base = 12.55, block = "B04", fronts = 1, opt = 1, parts = 60 },
		{ id = "Z1c_B05_01", kind = "Pack", model = "building_07", scale = 0.62, x = -13896.34, z = -612.17, fx = -0.919, fz = 0.394, w = 73.78, d = 100.44, base = -1.2, block = "B05", fronts = 1, opt = 0, parts = 28 },
		{ id = "Z1c_B05_02", kind = "Kit", kw = 30, kd = 45, storeys = 3, seed = 75402, maxParts = 75, scale = 1, x = -13872.44, z = -516.11, fx = -0.919, fz = 0.394, w = 34.28, d = 54.48, base = -1.2, block = "B05", fronts = 1, opt = 0, parts = 75 },
		{ id = "Z1c_B06_01", kind = "Pack", model = "building_07", scale = 0.66, x = -14504.99, z = -1750.57, fx = -0.82, fz = 0.572, w = 78.54, d = 106.92, base = 18.8, block = "B06", fronts = 0, opt = 0, parts = 28 },
		{ id = "Z1c_B06_02", kind = "Kit", kw = 30, kd = 37.5, storeys = 3, seed = 77102, maxParts = 75, scale = 1, x = -14465.1, z = -1835.61, fx = -0.788, fz = -0.616, w = 34.28, d = 46.98, base = 18.8, block = "B06", fronts = 0, opt = 1, parts = 71 },
		{ id = "Z1c_B07_01", kind = "Kit", kw = 30, kd = 30, storeys = 5, seed = 78801, maxParts = 75, scale = 1, x = -13707.28, z = -643.1, fx = 0.621, fz = 0.784, w = 34.28, d = 34.28, base = -12.2, block = "B07", fronts = 0, opt = 1, parts = 75 },
		{ id = "Z1c_B07_02", kind = "Kit", kw = 37.5, kd = 52.5, storeys = 4, seed = 79408, maxParts = 75, scale = 1, x = -13645.01, z = -700.17, fx = 0.621, fz = 0.784, w = 41.78, d = 56.78, base = -12.2, block = "B07", fronts = 0, opt = 0, parts = 46 },
		{ id = "Z1c_B09_01", kind = "Kit", kw = 30, kd = 45, storeys = 3, seed = 80501, maxParts = 75, scale = 1, x = -14907.4, z = -2035.14, fx = -1, fz = 0, w = 34.28, d = 54.48, base = 3.3, block = "B09", fronts = 0, opt = 1, parts = 66 },
		{ id = "Z1c_B09_02", kind = "Pack", model = "building_09", scale = 0.62, x = -14895.23, z = -1929.22, fx = -1, fz = 0, w = 162.44, d = 88.04, base = 3.3, block = "B09", fronts = 0, opt = 1, parts = 33 },
		{ id = "Z1c_B10_01", kind = "Pack", model = "building_07", scale = 0.62, x = -14518.44, z = -2091.33, fx = -0.876, fz = 0.483, w = 73.78, d = 100.44, base = 5.8, block = "B10", fronts = 0, opt = 1, parts = 28 },
		{ id = "Z1c_B10_02", kind = "Kit", kw = 45, kd = 52.5, storeys = 3, seed = 82202, maxParts = 75, scale = 1, x = -14398.97, z = -2079.05, fx = 0.854, fz = -0.52, w = 49.28, d = 56.78, base = 13.8, block = "B10", fronts = 0, opt = 1, parts = 73 },
		{ id = "Z1c_B11_01", kind = "Kit", kw = 45, kd = 52.5, storeys = 3, seed = 84002, maxParts = 75, scale = 1, x = -13709.83, z = -1144.42, fx = -0.892, fz = 0.453, w = 49.28, d = 56.78, base = -1.2, block = "B11", fronts = 1, opt = 0, parts = 67 },
		{ id = "Z1c_B11_02", kind = "Kit", kw = 30, kd = 45, storeys = 3, seed = 83902, maxParts = 75, scale = 1, x = -13639.2, z = -1121.57, fx = 0.827, fz = 0.562, w = 34.28, d = 54.48, base = -1.2, block = "B11", fronts = 0, opt = 1, parts = 65 },
		{ id = "Z1c_B12_01", kind = "Kit", kw = 30, kd = 52.5, storeys = 4, seed = 85601, maxParts = 75, scale = 1, x = -14275.63, z = -1673.19, fx = -0.502, fz = -0.865, w = 34.28, d = 56.78, base = 13.05, block = "B12", fronts = 0, opt = 1, parts = 75 },
		{ id = "Z1c_B13_01", kind = "Pack", model = "building_12", scale = 0.62, x = -14907.86, z = -1619.03, fx = -1, fz = 0, w = 150.05, d = 81.27, base = 0.8, block = "B13", fronts = 1, opt = 0, parts = 38 },
		{ id = "Z1c_B13_02", kind = "Pack", model = "building_07", scale = 0.66, x = -14727.43, z = -1761.15, fx = 0.82, fz = -0.572, w = 78.54, d = 106.92, base = 16.3, block = "B13", fronts = 0, opt = 0, parts = 28 },
		{ id = "Z1c_B14_01", kind = "Pack", model = "building_01", scale = 0.7, x = -14166.1, z = -1985.37, fx = -0.854, fz = 0.52, w = 100.71, d = 100.71, base = 7.55, block = "B14", fronts = 0, opt = 0, parts = 40 },
		{ id = "Z1c_B14_02", kind = "Pack", model = "building_04", scale = 0.8, x = -14001.07, z = -1979.09, fx = 1, fz = 0, w = 169.81, d = 107.13, base = 0.8, block = "B14", fronts = 1, opt = 0, parts = 35 },
		{ id = "Z1c_B15_01", kind = "Pack", model = "building_04", scale = 0.62, x = -13483.84, z = -831.76, fx = 0.526, fz = 0.85, w = 131.61, d = 83.03, base = -3.2, block = "B15", fronts = 0, opt = 0, parts = 35 },
		{ id = "Z1c_B15_02", kind = "Pack", model = "building_07", scale = 0.66, x = -13376.38, z = -929, fx = 0.891, fz = -0.453, w = 78.54, d = 106.92, base = -3.2, block = "B15", fronts = 1, opt = 0, parts = 28 },
		{ id = "Z1c_B16_01", kind = "Pack", model = "building_12", scale = 0.62, x = -13790.97, z = -1431.86, fx = 0, fz = -1, w = 150.05, d = 81.27, base = -0.2, block = "B16", fronts = 1, opt = 0, parts = 38 },
		{ id = "Z1c_B16_02", kind = "Pack", model = "building_04", scale = 0.8, x = -13625.92, z = -1418.93, fx = 0, fz = -1, w = 169.81, d = 107.13, base = -0.2, block = "B16", fronts = 1, opt = 0, parts = 35 },
		{ id = "Z1c_B17_01", kind = "Pack", model = "building_01", scale = 0.66, x = -13013.99, z = -827.61, fx = -0.063, fz = -0.998, w = 94.96, d = 94.96, base = -1.2, block = "B17", fronts = 1, opt = 0, parts = 40 },
		{ id = "Z1c_B17_02", kind = "Pack", model = "building_02", scale = 0.66, x = -12908.56, z = -833.94, fx = 1, fz = 0, w = 92.13, d = 92.13, base = -1.2, block = "B17", fronts = 1, opt = 0, parts = 11 },
		{ id = "Z1c_B18_01", kind = "Pack", model = "building_03", scale = 0.62, x = -14914.71, z = -1329.01, fx = -1, fz = 0, w = 114.03, d = 67.58, base = 0.8, block = "B18", fronts = 1, opt = 0, parts = 22 },
		{ id = "Z1c_B18_02", kind = "Pack", model = "building_07", scale = 0.66, x = -14895.04, z = -1431.27, fx = -1, fz = 0, w = 78.54, d = 106.92, base = 0.8, block = "B18", fronts = 1, opt = 1, parts = 28 },
		{ id = "Z1c_B18_03", kind = "Kit", kw = 30, kd = 45, storeys = 3, seed = 95803, maxParts = 75, scale = 1, x = -14801.02, z = -1337.48, fx = 0.709, fz = 0.705, w = 34.28, d = 49.28, base = 0.8, block = "B18", fronts = 0, opt = 0, parts = 73 },
		{ id = "Z1c_B18_04", kind = "Kit", kw = 37.5, kd = 52.5, storeys = 4, seed = 95804, maxParts = 75, scale = 1, x = -14708.59, z = -1432.71, fx = 0.745, fz = 0.667, w = 41.78, d = 56.78, base = 8.3, block = "B18", fronts = 0, opt = 1, parts = 44 },
		{ id = "Z1c_B18_05", kind = "Kit", kw = 37.5, kd = 52.5, storeys = 5, seed = 95805, maxParts = 75, scale = 1, x = -14649.49, z = -1492.4, fx = 0.745, fz = 0.667, w = 41.78, d = 56.78, base = 13.3, block = "B18", fronts = 1, opt = 0, parts = 74 },
		{ id = "Z1c_B18_06", kind = "Kit", kw = 60, kd = 52.5, storeys = 4, seed = 95806, maxParts = 75, scale = 1, x = -14585.86, z = -1599.82, fx = 0.82, fz = -0.572, w = 64.28, d = 56.78, base = 18.8, block = "B18", fronts = 1, opt = 0, parts = 72 },
		{ id = "Z1c_B19_01", kind = "Kit", kw = 75, kd = 45, storeys = 3, seed = 97501, maxParts = 75, scale = 1, x = -13256.64, z = -383.35, fx = 0, fz = 1, w = 79.28, d = 49.28, base = -0.7, block = "B19", fronts = 1, opt = 1, parts = 71 },
		{ id = "Z1c_B19_02", kind = "Kit", kw = 75, kd = 52.5, storeys = 5, seed = 97502, maxParts = 75, scale = 1, x = -13237.84, z = -465.83, fx = -0.494, fz = -0.869, w = 79.28, d = 56.78, base = -0.7, block = "B19", fronts = 1, opt = 0, parts = 74 },
		{ id = "Z1c_B19_03", kind = "Pack", model = "building_09", scale = 0.62, x = -13123.92, z = -395.52, fx = 0, fz = 1, w = 162.44, d = 88.04, base = -0.7, block = "B19", fronts = 1, opt = 1, parts = 33 },
		{ id = "Z1c_B19_04", kind = "Kit", kw = 30, kd = 52.5, storeys = 3, seed = 97504, maxParts = 75, scale = 1, x = -13111.72, z = -519.73, fx = -0.205, fz = -0.979, w = 34.28, d = 56.78, base = -0.7, block = "B19", fronts = 1, opt = 1, parts = 64 },
		{ id = "Z1c_B19_05", kind = "Pack", model = "building_12", scale = 0.7, x = -12947.71, z = -397.38, fx = 0, fz = 1, w = 169.41, d = 91.76, base = -0.7, block = "B19", fronts = 1, opt = 1, parts = 38 },
		{ id = "Z1c_B19_06", kind = "Pack", model = "building_03", scale = 0.66, x = -12898.47, z = -523.31, fx = 1, fz = 0, w = 121.38, d = 71.94, base = -0.7, block = "B19", fronts = 1, opt = 1, parts = 22 },
		{ id = "Z1c_B20_01", kind = "Pack", model = "building_03", scale = 0.66, x = -14861.94, z = -387.47, fx = 0, fz = 1, w = 121.38, d = 71.94, base = -0.2, block = "B20", fronts = 1, opt = 1, parts = 22 },
		{ id = "Z1c_B20_02", kind = "Pack", model = "building_12", scale = 0.7, x = -14703.71, z = -397.38, fx = 0, fz = 1, w = 169.41, d = 91.76, base = -0.2, block = "B20", fronts = 1, opt = 1, parts = 38 },
		{ id = "Z1c_B20_03", kind = "Pack", model = "building_03", scale = 0.62, x = -14556.01, z = -385.29, fx = 0, fz = 1, w = 114.03, d = 67.58, base = -0.2, block = "B20", fronts = 1, opt = 0, parts = 22 },
		{ id = "Z1c_B21_01", kind = "Kit", kw = 45, kd = 37.5, storeys = 4, seed = 100901, maxParts = 75, scale = 1, x = -14925.61, z = -1135.6, fx = -1, fz = 0, w = 54.23, d = 41.78, base = 0.8, block = "B21", fronts = 1, opt = 1, parts = 71 },
		{ id = "Z1c_B21_02", kind = "Pack", model = "building_03", scale = 0.62, x = -14914.71, z = -1041.01, fx = -1, fz = 0, w = 114.03, d = 67.58, base = 0.8, block = "B21", fronts = 1, opt = 0, parts = 22 },
		{ id = "Z1c_B21_03", kind = "Kit", kw = 75, kd = 52.5, storeys = 4, seed = 100903, maxParts = 75, scale = 1, x = -14811.95, z = -1042.69, fx = 0.704, fz = 0.71, w = 79.28, d = 61.98, base = 0.8, block = "B21", fronts = 0, opt = 0, parts = 72 },
		{ id = "Z1c_B21_04", kind = "Kit", kw = 37.5, kd = 37.5, storeys = 3, seed = 101005, maxParts = 75, scale = 1, x = -14632.04, z = -1334.17, fx = -0.745, fz = -0.667, w = 41.78, d = 41.78, base = 9.8, block = "B21", fronts = 1, opt = 0, parts = 70 },
		{ id = "Z1c_B21_05", kind = "Kit", kw = 30, kd = 30, storeys = 5, seed = 100905, maxParts = 75, scale = 1, x = -14530.87, z = -1449.87, fx = -0.745, fz = -0.667, w = 34.28, d = 39.48, base = 15.05, block = "B21", fronts = 1, opt = 0, parts = 72 },
		{ id = "Z1c_B22_01", kind = "Pack", model = "building_04", scale = 0.8, x = -14001.07, z = -2275.09, fx = 1, fz = 0, w = 169.81, d = 107.13, base = 0.8, block = "B22", fronts = 1, opt = 1, parts = 35 },
		{ id = "Z1c_B22_02", kind = "Kit", kw = 45, kd = 45, storeys = 3, seed = 102703, maxParts = 75, scale = 1, x = -13974.14, z = -2157.36, fx = 1, fz = 0, w = 49.28, d = 49.28, base = 0.8, block = "B22", fronts = 1, opt = 1, parts = 59 },
		{ id = "Z1c_B23_01", kind = "Kit", kw = 37.5, kd = 52.5, storeys = 5, seed = 104301, maxParts = 75, scale = 1, x = -13279.76, z = -1061.82, fx = -0.891, fz = 0.453, w = 41.78, d = 56.78, base = -1.2, block = "B23", fronts = 1, opt = 0, parts = 75 },
		{ id = "Z1c_B23_02", kind = "Pack", model = "building_03", scale = 0.66, x = -13244.31, z = -1140.53, fx = 0, fz = -1, w = 121.38, d = 71.94, base = -1.2, block = "B23", fronts = 1, opt = 0, parts = 22 },
		{ id = "Z1c_B23_03", kind = "Kit", kw = 30, kd = 30, storeys = 5, seed = 104303, maxParts = 75, scale = 1, x = -13213.93, z = -943.73, fx = 0.291, fz = 0.957, w = 34.28, d = 34.28, base = -1.2, block = "B23", fronts = 0, opt = 1, parts = 66 },
		{ id = "Z1c_B23_04", kind = "Pack", model = "building_01", scale = 0.75, x = -13124.04, z = -1122.55, fx = 0, fz = -1, w = 107.91, d = 107.91, base = -1.2, block = "B23", fronts = 1, opt = 0, parts = 40 },
		{ id = "Z1c_B23_05", kind = "Pack", model = "building_12", scale = 0.7, x = -12980.29, z = -1130.62, fx = 0, fz = -1, w = 169.41, d = 91.76, base = -1.2, block = "B23", fronts = 1, opt = 1, parts = 38 },
		{ id = "Z1c_B23_06", kind = "Pack", model = "building_04", scale = 0.62, x = -12904.01, z = -1014.2, fx = 1, fz = 0, w = 131.61, d = 83.03, base = -1.2, block = "B23", fronts = 1, opt = 1, parts = 35 },
		{ id = "Z1c_B24_01", kind = "Pack", model = "building_04", scale = 0.62, x = -14906.99, z = -2193.8, fx = -1, fz = 0, w = 131.61, d = 83.03, base = 0.8, block = "B24", fronts = 1, opt = 1, parts = 35 },
		{ id = "Z1c_B24_02", kind = "Pack", model = "building_12", scale = 0.7, x = -14863.12, z = -2314.62, fx = -0.004, fz = -1, w = 169.41, d = 91.76, base = 0.8, block = "B24", fronts = 1, opt = 1, parts = 38 },
		{ id = "Z1c_B24_03", kind = "Pack", model = "building_04", scale = 0.8, x = -14681.68, z = -2306.93, fx = -0.004, fz = -1, w = 169.81, d = 107.13, base = 0.8, block = "B24", fronts = 1, opt = 1, parts = 35 },
		{ id = "Z1c_B24_04", kind = "Pack", model = "building_03", scale = 0.62, x = -14532.97, z = -2326.71, fx = -0.004, fz = -1, w = 114.03, d = 67.58, base = 0.8, block = "B24", fronts = 1, opt = 1, parts = 22 },
		{ id = "Z1c_B25_01", kind = "Kit", kw = 45, kd = 30, storeys = 5, seed = 108004, maxParts = 75, scale = 1, x = -14286.75, z = -1362.94, fx = -0.863, fz = 0.505, w = 49.28, d = 34.28, base = 19.05, block = "B25", fronts = 0, opt = 0, parts = 63 },
		{ id = "Z1c_B25_02", kind = "Pack", model = "building_01", scale = 0.66, x = -14066.15, z = -1422.96, fx = 0.018, fz = -1, w = 94.96, d = 94.96, base = 0.8, block = "B25", fronts = 0, opt = 0, parts = 40 },
		{ id = "Z1c_B26_01", kind = "Pack", model = "building_07", scale = 0.66, x = -13833.41, z = -861.85, fx = 0.789, fz = 0.614, w = 78.54, d = 106.92, base = -1.2, block = "B26", fronts = 0, opt = 0, parts = 28 },
		{ id = "Z1c_B26_02", kind = "Pack", model = "building_04", scale = 0.66, x = -13788.56, z = -982.36, fx = 0.892, fz = -0.453, w = 140.1, d = 88.38, base = -1.2, block = "B26", fronts = 0, opt = 0, parts = 35 },
		{ id = "Z1c_B27_01", kind = "Kit", kw = 60, kd = 52.5, storeys = 4, seed = 111101, maxParts = 75, scale = 1, x = -13708.6, z = -477.53, fx = -0.614, fz = -0.789, w = 64.28, d = 61.98, base = -2.2, block = "B27", fronts = 1, opt = 0, parts = 70 },
		{ id = "Z1c_B27_02", kind = "Pack", model = "building_12", scale = 0.7, x = -13594.29, z = -543.1, fx = -0.621, fz = -0.784, w = 169.41, d = 91.76, base = -2.2, block = "B27", fronts = 0, opt = 0, parts = 38 },
		{ id = "Z1c_B27_03", kind = "Pack", model = "building_07", scale = 0.66, x = -13483, z = -621.48, fx = -0.621, fz = -0.784, w = 78.54, d = 106.92, base = -2.2, block = "B27", fronts = 0, opt = 0, parts = 28 },
		{ id = "Z1c_B27_04", kind = "Kit", kw = 75, kd = 37.5, storeys = 3, seed = 111104, maxParts = 75, scale = 1, x = -13416.53, z = -700.94, fx = -0.568, fz = -0.823, w = 79.28, d = 46.98, base = -2.2, block = "B27", fronts = 0, opt = 0, parts = 74 },
		{ id = "Z1c_B27_05", kind = "Kit", kw = 75, kd = 37.5, storeys = 3, seed = 111105, maxParts = 75, scale = 1, x = -13342.01, z = -747.75, fx = -0.568, fz = -0.823, w = 79.28, d = 46.98, base = -2.2, block = "B27", fronts = 0, opt = 1, parts = 73 },
		{ id = "Z1c_B27_06", kind = "Pack", model = "building_04", scale = 0.7, x = -13286.82, z = -651.79, fx = 0.876, fz = -0.483, w = 148.59, d = 93.74, base = -2.2, block = "B27", fronts = 1, opt = 0, parts = 35 },
		{ id = "Z1c_B28_01", kind = "Pack", model = "building_04", scale = 0.66, x = -14793.95, z = -703.57, fx = 0.716, fz = 0.698, w = 140.1, d = 88.38, base = 0.8, block = "B28", fronts = 1, opt = 0, parts = 35 },
		{ id = "Z1c_B28_02", kind = "Pack", model = "building_03", scale = 0.62, x = -14723.01, z = -928.26, fx = -0.64, fz = -0.768, w = 114.03, d = 67.58, base = 0.8, block = "B28", fronts = 0, opt = 0, parts = 22 },
		{ id = "Z1c_B28_03", kind = "Kit", kw = 37.5, kd = 52.5, storeys = 4, seed = 113106, maxParts = 75, scale = 1, x = -14715.53, z = -764.87, fx = 0.718, fz = 0.696, w = 41.78, d = 56.78, base = 0.8, block = "B28", fronts = 1, opt = 0, parts = 72 },
		{ id = "Z1c_B28_04", kind = "Kit", kw = 52.5, kd = 52.5, storeys = 4, seed = 112804, maxParts = 75, scale = 1, x = -14673.42, z = -817.21, fx = 0.718, fz = 0.696, w = 56.78, d = 61.98, base = 0.8, block = "B28", fronts = 1, opt = 0, parts = 75 },
		{ id = "Z1c_B28_05", kind = "Pack", model = "building_07", scale = 0.62, x = -14537.47, z = -1128.63, fx = -0.789, fz = -0.614, w = 73.78, d = 100.44, base = 0.8, block = "B28", fronts = 0, opt = 0, parts = 28 },
		{ id = "Z1c_B28_06", kind = "Pack", model = "building_02", scale = 0.7, x = -14481.64, z = -1206.8, fx = -0.789, fz = -0.614, w = 97.71, d = 97.71, base = 0.8, block = "B28", fronts = 0, opt = 0, parts = 11 },
		{ id = "Z1c_B29_01", kind = "Pack", model = "building_01", scale = 0.7, x = -14467.11, z = -773.21, fx = -0.644, fz = -0.765, w = 100.71, d = 100.71, base = 0.8, block = "B29", fronts = 1, opt = 0, parts = 40 },
		{ id = "Z1c_B29_02", kind = "Pack", model = "building_02", scale = 0.62, x = -14388.41, z = -838.32, fx = -0.644, fz = -0.765, w = 86.54, d = 86.54, base = 0.8, block = "B29", fronts = 1, opt = 0, parts = 11 },
		{ id = "Z1c_B29_03", kind = "Kit", kw = 52.5, kd = 52.5, storeys = 4, seed = 114503, maxParts = 75, scale = 1, x = -14323.8, z = -894.05, fx = -0.644, fz = -0.765, w = 56.78, d = 61.98, base = 0.8, block = "B29", fronts = 1, opt = 0, parts = 75 },
		{ id = "Z1c_B29_04", kind = "Kit", kw = 30, kd = 37.5, storeys = 5, seed = 114504, maxParts = 75, scale = 1, x = -14278.61, z = -935.65, fx = -0.644, fz = -0.765, w = 34.28, d = 46.98, base = 0.8, block = "B29", fronts = 1, opt = 0, parts = 75 },
		{ id = "Z1c_B29_05", kind = "Pack", model = "building_01", scale = 0.66, x = -14098.86, z = -672.5, fx = 0.916, fz = -0.402, w = 94.96, d = 94.96, base = 0.8, block = "B29", fronts = 1, opt = 0, parts = 40 },
	}
	-- trees (x, z, its lot's ground, the Fall tree), benches (x, z, the way the sitter faces x z, its ground)
	ZC.trees = {
		-14838.31, -484.33, -0.2, "Tree3", -14706.37, -545.32, -0.2, "Tree3", -14722.84, -485.05, -0.2, "Tree3", -14909.72, -798.38, 0.8, "Tree3",
		-14925.32, -727.67, 0.8, "Tree3", -14802.15, -895.45, 0.8, "Tree3", -14433.96, -692.67, 0.8, "Tree3", -14434.21, -606.33, 0.8, "Tree3",
		-14352.44, -682.37, 0.8, "Tree3", -14267.51, -1413.38, 0.8, "Tree1", -14262.34, -1303.81, 19.05, "Tree1", -14201.19, -1403.78, 0.8, "Tree1",
		-14202.64, -1346.35, 0.8, "Tree1", -14233.13, -1276.2, 19.05, "Tree1", -14200.45, -1222.78, 0.8, "Tree1", -14168.64, -1449.52, 0.8, "Tree1",
		-14175.36, -1415.23, 0.8, "Tree1", -14164.81, -1341.91, 0.8, "Tree1", -14155.25, -1286.89, 0.8, "Tree1", -14145.46, -1239.84, 0.8, "Tree1",
		-14150.36, -1166.54, 0.8, "Tree1", -14098.18, -1350.51, 0.8, "Tree1", -14110.05, -1292.01, 0.8, "Tree1", -14091.59, -1217.46, 0.8, "Tree1",
		-14109.34, -1165.38, 0.8, "Tree1", -14064.87, -1331.12, 0.8, "Tree1", -14058.36, -1300.91, 0.8, "Tree1", -14035.07, -1231.29, 0.8, "Tree1",
		-13977.54, -1404.59, 0.8, "Tree1", -14006.39, -1360.75, 0.8, "Tree1", -13990.35, -1296.52, 0.8, "Tree1", -13978.47, -1232.55, 0.8, "Tree1",
		-13948.12, -1286.38, 0.8, "Tree1", -13624.09, -1180.53, -1.2, "Tree3", -14272.48, -2244.22, 0.8, "Tree3", -14270.21, -2155.39, 0.8, "Tree3",
		-14197.44, -2213.32, 0.8, "Tree3", -14392.73, -1940.75, 11.3, "Tree1", -14388.31, -1888.43, 11.3, "Tree1", -14348.46, -1935.73, 11.3, "Tree1",
		-14335.52, -1892.9, 11.3, "Tree1", -14333.98, -1835.82, 11.3, "Tree1", -14282.13, -1921.11, 11.3, "Tree1", -14275.31, -1880.41, 11.3, "Tree1",
		-14297.93, -1811.5, 11.3, "Tree1", -14233.58, -1820.98, 11.3, "Tree1", -14427.93, -1761.62, 18.8, "Tree3", -14614.52, -1913.92, 18.8, "Tree1",
		-14607.18, -1862.74, 18.8, "Tree1", -14569.56, -1944.78, 18.8, "Tree1", -14827.01, -1284.93, 0.8, "Tree3", -14707.71, -1543.15, 13.3, "Tree3",
		-14893.82, -1150.43, 0.8, "Tree3", -14788.79, -1128.61, 5.55, "Tree3", -13880.72, -561.44, -1.2, "Tree1", -13839.26, -659.75, -1.2, "Tree1",
		-13819.98, -570.98, -1.2, "Tree1", -13785.17, -613.24, -1.2, "Tree1", -13542.54, -1042.4, -3.2, "Tree1", -13561.51, -981.5, -3.2, "Tree1",
		-13551.91, -936.06, -3.2, "Tree1", -13544.44, -882.69, -3.2, "Tree1", -13501.48, -1104.4, -3.2, "Tree1", -13514.15, -1045.01, -3.2, "Tree1",
		-13506.29, -988.6, -3.2, "Tree1", -13497.59, -917.97, -3.2, "Tree1", -13427.15, -1165.28, -3.2, "Tree1", -13434.74, -1096.22, -3.2, "Tree1",
		-13454.04, -1050.47, -3.2, "Tree1", -13433.95, -972.52, -3.2, "Tree1", -13343.2, -871.63, -3.2, "Tree1", -13722.23, -398.66, -2.2, "Tree3",
		-13669.6, -413.78, -2.2, "Tree3", -13183.56, -1039.72, -1.2, "Tree3", -13222.9, -973.85, -1.2, "Tree3", -13125.97, -469.93, -0.7, "Tree3",
		-13010.99, -536.65, -0.7, "Tree3",
	}
	ZC.benches = {
		{ -14079.33, -1364.36, -0.955, -0.296, 0.8 },
		{ -14081.73, -1359.15, -0.846, -0.533, 0.8 },
		{ -14292.27, -1873.47, -0.955, -0.296, 11.3 },
		{ -14294.67, -1868.25, -0.846, -0.533, 11.3 },
		{ -14593.1, -1913.41, -0.955, -0.296, 18.8 },
		{ -14595.5, -1908.19, -0.846, -0.533, 18.8 },
		{ -13993, -1691.27, -0.955, -0.296, 5.8 },
		{ -13995.4, -1686.06, -0.846, -0.533, 5.8 },
		{ -13999.06, -1681.64, -0.68, -0.734, 5.8 },
		{ -14003.75, -1678.32, -0.467, -0.884, 5.8 },
		{ -14009.14, -1676.32, -0.222, -0.975, 5.8 },
		{ -14014.85, -1675.79, 0.038, -0.999, 5.8 },
		{ -13855.12, -580.96, -0.846, -0.533, -1.2 },
		{ -13858.78, -576.54, -0.68, -0.734, -1.2 },
		{ -13432.46, -995, -0.955, -0.296, -3.2 },
		{ -13434.86, -989.78, -0.846, -0.533, -3.2 },
	}
	-- THE QUARTERDECK's capstan (the square's middle; its plaza's top)
	ZC.capstan = { x = -14014.01, z = -1697.78, top = 6.6 }
	-- BOWLINE's look (its own quarter: brick and plaster on the bluff over the harbour; the walls' stone)
	ZC.look = { walls = { { 178, 92, 64 }, { 196, 128, 88 }, { 160, 74, 58 }, { 214, 176, 128 }, { 140, 96, 76 }, { 226, 204, 168 } },
		trim = { 70, 46, 38 }, awning = { { 40, 108, 96 }, { 150, 52, 44 }, { 214, 160, 52 } }, wall = { 168, 146, 120 }, abutment = { 112, 106, 100 } }
	-- 12. THE GROUND (the relief rule's point 3: the layout's own; tools/z1c_ground.py's rules, in order): (1) the near half
	-- of an abutment: Broadway's sidewalk's ground; (2) on a new deck its bed (its node line - 1.4), on a sidewalk piece its top
	-- - 1.0 (a bridge's walk is no ground), the lowest where several, a thickened sidewalk's inner 3 studs its lot's ground;
	-- (3) in a lot its terrace's level - 0.2, within 3 of a walled edge the street's side, eased across a bank, on the market's
	-- ramp the ramp's top - 1.0; (4) within 40 of a new street (off any standing deck) its ground; else nil (W.height's own)
	local CELL = 64
	local GRID = {}
	local function addItem(item: any, xs: { number }, zs: { number }, pad: number)
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for i = 1, #xs do
			x0, x1, z0, z1 = math.min(x0, xs[i]), math.max(x1, xs[i]), math.min(z0, zs[i]), math.max(z1, zs[i])
		end
		for gx = math.floor((x0 - pad) / CELL), math.floor((x1 + pad) / CELL) do
			for gz = math.floor((z0 - pad) / CELL), math.floor((z1 + pad) / CELL) do
				local key = gx * 4096 + gz
				GRID[key] = GRID[key] or {}
				table.insert(GRID[key], item)
			end
		end
	end
	local function inPolyXZ(px: { number }, pz: { number }, x: number, z: number): boolean
		local ins, n = false, #px
		for i = 1, n do
			local j = i % n + 1
			if (pz[i] > z) ~= (pz[j] > z) and x < px[i] + (px[j] - px[i]) * (z - pz[i]) / (pz[j] - pz[i]) then ins = not ins end
		end
		return ins
	end
	-- a convex quad holds (x, z), on its edges too (its corners in either turn)
	local function inQuad(px: { number }, pz: { number }, x: number, z: number): boolean
		local area = 0
		for k = 1, 4 do
			local j = k % 4 + 1
			area += px[k] * pz[j] - px[j] * pz[k]
		end
		local o = if area >= 0 then 1 else -1
		for k = 1, 4 do
			local j = k % 4 + 1
			local ex, ez = px[j] - px[k], pz[j] - pz[k]
			local l = math.sqrt(ex * ex + ez * ez)
			if l > 1e-6 and o * (ex * (z - pz[k]) - ez * (x - px[k])) / l < 0 then return false end
		end
		return true
	end
	local function segDist(ax: number, az: number, bx: number, bz: number, x: number, z: number): (number, number)
		local dx, dz = bx - ax, bz - az
		local L2 = dx * dx + dz * dz
		local u = if L2 > 1e-12 then math.clamp(((x - ax) * dx + (z - az) * dz) / L2, 0, 1) else 0
		local qx, qz = ax + dx * u, az + dz * u
		return math.sqrt((x - qx) ^ 2 + (z - qz) ^ 2), u
	end
	-- a sidewalk piece's top at (x, z) EXACTLY as 72_district_NH.lua's walkPiece3 lays it (tools/z1c_ground.py's walk_top):
	-- parallel sides (and, climbing, its inner side's ends within 0.5 of its kerb's): one box climbing along the kerb (level
	-- across), a wedge at each end level at its end's height; else two triangles (k0 k1 l1) and (k0 l1 l0) through the
	-- corners' heights
	local function triH(ax: number, az: number, bx: number, bz: number, cx: number, cz: number, ha: number, hb: number, hc: number, x: number, z: number): (number?, number)
		local det = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
		if math.abs(det) < 1e-9 then return nil, -math.huge end
		local wa = ((bz - cz) * (x - cx) + (cx - bx) * (z - cz)) / det
		local wb = ((cz - az) * (x - cx) + (ax - cx) * (z - cz)) / det
		return wa * ha + wb * hb + (1 - wa - wb) * hc, math.min(wa, wb, 1 - wa - wb)
	end
	local function walkTop(px: { number }, pz: { number }, h0: number, h1: number, x: number, z: number): number
		local k0x, k0z, k1x, k1z, l1x, l1z, l0x, l0z = px[1], pz[1], px[2], pz[2], px[3], pz[3], px[4], pz[4]
		local function two(): number
			local ha, ma = triH(k0x, k0z, k1x, k1z, l1x, l1z, h0, h1, h1, x, z)
			local hb, mb = triH(k0x, k0z, l1x, l1z, l0x, l0z, h0, h1, h0, x, z)
			if ha and (not hb or ma > mb) then return ha end
			if hb then return hb end
			return (h0 + h1) / 2
		end
		local dx, dz = k1x - k0x, k1z - k0z
		local Lk = math.sqrt(dx * dx + dz * dz)
		if Lk < 0.1 then
			local h = triH(k0x, k0z, l1x, l1z, l0x, l0z, h0, h1, h0, x, z)
			return h or (h0 + h1) / 2
		end
		local tx, tz = dx / Lk, dz / Lk
		local nx, nz = -tz, tx
		if (l0x - k0x) * nx + (l0z - k0z) * nz < 0 then nx, nz = -nx, -nz end
		local w0 = (l0x - k0x) * nx + (l0z - k0z) * nz
		local w1 = (l1x - k0x) * nx + (l1z - k0z) * nz
		if math.abs(w0 - w1) > 0.05 or w0 < 0.5 then return two() end
		local u0 = (l0x - k0x) * tx + (l0z - k0z) * tz
		local u1 = (l1x - k0x) * tx + (l1z - k0z) * tz
		-- (a climbing piece whose inner side's ends are 0.5+ along from its kerb's: two triangles)
		if math.abs(h1 - h0) >= 0.01 and (math.abs(u0) > 0.5 or math.abs(u1 - Lk) > 0.5) then return two() end
		local a, b = math.max(0, u0), math.min(Lk, u1)
		if b - a <= 0.05 then return two() end
		local u = (x - k0x) * tx + (z - k0z) * tz
		if u < a then return h0 end
		if u > b then return h1 end
		return h0 + (h1 - h0) * u / Lk
	end
	-- the most a lot's ground may stand within 2.9 of a sidewalk's lot edge: 0.15 under that sidewalk's top at the edge's
	-- point (uu along l0 -> l1) and 2.5 in from it toward the kerb
	local function walkCap(px: { number }, pz: { number }, h0: number, h1: number, uu: number): number
		local ex, ez = px[4] + (px[3] - px[4]) * uu, pz[4] + (pz[3] - pz[4]) * uu
		local kx, kz = px[1] + (px[2] - px[1]) * uu, pz[1] + (pz[2] - pz[1]) * uu
		local dx, dz = kx - ex, kz - ez
		local L = math.sqrt(dx * dx + dz * dz)
		local f = if L > 1e-6 then math.min(1, 2.5 / L) else 0
		return math.min(walkTop(px, pz, h0, h1, ex, ez), walkTop(px, pz, h0, h1, ex + dx * f, ez + dz * f)) - 0.15
	end
	-- the decks: each chain's sections as 40_roads lays them (trims, the give-way start, the mitre), a chord's quad at the
	-- wider of its two widths
	for _, ch in W.Chains do
		if not table.find(ZC.chains, ch.name) then continue end
		local n = #ch.pts
		local P = {}
		for i, p in ch.pts do P[i] = { p.X, p.Y, p.Z } end
		if ch.trim0 then
			local dx, dz = P[2][1] - P[1][1], P[2][3] - P[1][3]
			local l = math.sqrt(dx * dx + dz * dz)
			P[1] = { P[1][1] + dx / l * ch.trim0, P[1][2], P[1][3] + dz / l * ch.trim0 }
		end
		if ch.trim1 then
			local dx, dz = P[n - 1][1] - P[n][1], P[n - 1][3] - P[n][3]
			local l = math.sqrt(dx * dx + dz * dz)
			P[n] = { P[n][1] + dx / l * ch.trim1, P[n][2], P[n][3] + dz / l * ch.trim1 }
		end
		local S = {}
		for i = 1, n do
			local tx, tz = 0, 0
			local inx, inz, outx, outz = nil, nil, nil, nil
			if i > 1 then
				local dx, dz = P[i][1] - P[i - 1][1], P[i][3] - P[i - 1][3]
				local l = math.sqrt(dx * dx + dz * dz)
				inx, inz = dx / l, dz / l
			end
			if i < n then
				local dx, dz = P[i + 1][1] - P[i][1], P[i + 1][3] - P[i][3]
				local l = math.sqrt(dx * dx + dz * dz)
				outx, outz = dx / l, dz / l
			end
			if inx and outx then tx, tz = inx + outx, inz + outz elseif inx then tx, tz = inx, inz else tx, tz = outx, outz end
			if math.sqrt(tx * tx + tz * tz) < 1e-4 then tx, tz = outx or inx, outz or inz end
			local l = math.sqrt(tx * tx + tz * tz)
			tx, tz = tx / l, tz / l
			local rx, rz = -tz, tx
			local m = 1
			if inx and outx then m = 1 / math.max(0.5, rx * -inz + rz * inx) end
			S[i] = { P[i][1], P[i][3], rx, rz, m }
		end
		for i = 1, n - 1 do
			local w1 = if ch.widths then ch.widths[i] else ch.width
			local w2 = if ch.widths then ch.widths[i + 1] else ch.width
			local hw = math.max(w1, w2) / 2
			local a, b = S[i], S[i + 1]
			local px = { a[1] - a[3] * hw * a[5], a[1] + a[3] * hw * a[5], b[1] + b[3] * hw * b[5], b[1] - b[3] * hw * b[5] }
			local pz = { a[2] - a[4] * hw * a[5], a[2] + a[4] * hw * a[5], b[2] + b[4] * hw * b[5], b[2] - b[4] * hw * b[5] }
			addItem({ t = 1, px = px, pz = pz, ax = a[1], az = a[2], bx = b[1], bz = b[2], y0 = ch.pts[i].Y, y1 = ch.pts[i + 1].Y, chain = ch.name }, px, pz, 0)
		end
		for i = 1, n - 1 do
			local a, b = ch.pts[i], ch.pts[i + 1]
			addItem({ t = 4, ax = a.X, az = a.Z, bx = b.X, bz = b.Z, ya = a.Y, yb = b.Y, half = ch.width / 2 }, { a.X, b.X }, { a.Z, b.Z }, 40)
		end
	end
	ZC.blockById = {}
	for _, b in ZC.blocks do
		ZC.blockById[b.id] = b
		local px, pz = {}, {}
		for i = 1, #b.lot, 2 do
			table.insert(px, b.lot[i])
			table.insert(pz, b.lot[i + 1])
		end
		b.px, b.pz = px, pz
		addItem({ t = 3, b = b }, px, pz, 0)
	end
	for _, wk in ZC.walks do
		if wk[13] ~= "b" then
			local px, pz = { wk[1], wk[3], wk[5], wk[7] }, { wk[2], wk[4], wk[6], wk[8] }
			addItem({ t = 2, px = px, pz = pz, h0 = wk[9], h1 = wk[10], deep = wk[13] == "d", block = wk[12] }, px, pz, 0)
		end
	end
	for _, ab in ZC.abutments do
		local half = ab[7] / 2
		local px = { ab[1], ab[3], ab[3] + ab[5] * half, ab[1] + ab[5] * half }
		local pz = { ab[2], ab[4], ab[4] + ab[6] * half, ab[2] + ab[6] * half }
		addItem({ t = 0, px = px, pz = pz, y = ab[8] + 1.2 }, px, pz, 0)
	end
	-- a lot's ground at (x, z)
	local function lotGround(b: any, x: number, z: number): (number, string)
		local u = x * b.axis[1] + z * b.axis[2]
		local T = b.terraces
		local L = T[#T]
		for i = 1, #T, 3 do
			if u >= T[i] and u < T[i + 1] then
				L = T[i + 2]
				break
			end
		end
		local h = L - 0.2
		local C_ = b.cuts
		for i = 1, #C_, 5 do
			if C_[i + 3] == 2 then
				local d = u - C_[i]
				local wb = C_[i + 4]
				if math.abs(d) < wb / 2 then h = (C_[i + 1] + (C_[i + 2] - C_[i + 1]) * ((d + wb / 2) / wb)) - 0.2 end
			end
		end
		local R = ZC.ramp
		if b.id == R.block then
			local vx, vz = x - R.x, z - R.z
			local v = vx * R.dx + vz * R.dz
			local across = math.abs(R.dx * vz - R.dz * vx)
			if v >= -0.5 and v <= R.len and across <= R.w / 2 + R.side then
				local pr = R.profile
				for i = 1, #pr - 2, 2 do
					if v <= pr[i + 2] or i + 2 >= #pr - 1 then
						local s = if pr[i + 2] > pr[i] then math.clamp((v - pr[i]) / (pr[i + 2] - pr[i]), 0, 1) else 0
						return pr[i + 1] + (pr[i + 3] - pr[i + 1]) * s - 1.0, "Pavement"
					end
				end
			end
		end
		local best, bh = math.huge, nil
		local E = ZC.edges[b.id] or {}
		for i = 1, #E, 8 do
			local kind = E[i + 6]
			if kind == 1 or kind == 2 then
				local d, s = segDist(E[i], E[i + 1], E[i + 2], E[i + 3], x, z)
				local yst = E[i + 4] + (E[i + 5] - E[i + 4]) * s - 0.2
				if kind == 1 and d < 3 and d < best then
					best, bh = d, yst
				elseif kind == 2 and d < E[i + 7] and d < best then
					best, bh = d, yst + (h - yst) * (d / E[i + 7])
				end
			end
		end
		if bh then return bh, b.ground end
		return h, b.ground
	end
	ZC.lotGround = lotGround
	function ZC.groundAt(x: number, z: number): (number?, string?)
		local items = GRID[math.floor(x / CELL) * 4096 + math.floor(z / CELL)]
		if not items then return nil end
		for _, it in items do
			if it.t == 0 and inQuad(it.px, it.pz, x, z) then return it.y, "Pavement" end
		end
		local low, mat = nil, nil
		-- (under the bridge, between its abutments' faces, the ground is Broadway's: the bridge's deck is no ground there)
		local ub = inQuad(ZC.underBridge.px, ZC.underBridge.pz, x, z)
		for _, it in items do
			if it.t == 1 and ub and it.chain == ZC.bridge.over then continue end
			if it.t == 1 and inQuad(it.px, it.pz, x, z) then
				local dx, dz = it.bx - it.ax, it.bz - it.az
				local L2 = dx * dx + dz * dz
				local s = if L2 > 1e-9 then math.clamp(((x - it.ax) * dx + (z - it.az) * dz) / L2, 0, 1) else 0
				local h = it.y0 + (it.y1 - it.y0) * s - 1.4
				if not low or h < low then low, mat = h, "Ground" end
			elseif it.t == 2 and inPolyXZ(it.px, it.pz, x, z) then
				local h = walkTop(it.px, it.pz, it.h0, it.h1, x, z) - 1.0
				if it.deep and (segDist(it.px[4], it.pz[4], it.px[3], it.pz[3], x, z)) < 3 then
					local b = ZC.blockById[it.block]
					if b then h = math.min(h, (lotGround(b, x, z))) end
				end
				if not low or h < low then low, mat = h, "Pavement" end
			end
		end
		if low then return low, mat end
		if ub then return -0.2, "Pavement" end
		for _, it in items do
			if it.t == 3 and inPolyXZ(it.b.px, it.b.pz, x, z) then
				local h, m = lotGround(it.b, x, z)
				-- (a voxel is 4 studs: a column within 2.9 of a sidewalk's lot edge reaches under the sidewalk; its ground stays
				-- 0.15 under that sidewalk's top there, so a lot level with its sidewalk never meets the sidewalk's face)
				for _, w in items do
					if w.t == 2 then
						local d, uu = segDist(w.px[4], w.pz[4], w.px[3], w.pz[3], x, z)
						if d < 2.9 then h = math.min(h, walkCap(w.px, w.pz, w.h0, w.h1, uu)) end
					end
				end
				return h, m
			end
		end
		if W.roadGap(x, z) < -5 then return nil end -- (a standing street's deck: W.height's own rule)
		local best, by, half = math.huge, 0, 0
		for _, it in items do
			if it.t == 4 then
				local d, s = segDist(it.ax, it.az, it.bx, it.bz, x, z)
				if d < best then best, by, half = d, it.ya + (it.yb - it.ya) * s, it.half end
			end
		end
		if best <= 40 then return (if best <= half then by - 1.4 else by - 0.2), "Pavement" end
		return nil
	end
	ZC.spots = { { "Bowline's bluff (Z1c)", V3(-14612, 22, -1754) }, { "the Chandler bridge (Z1c)", V3(-14187.23, 0, -1069.26) }, { "Bowline's five-way (Z1c)", V3(-13906, 0, -1504) } }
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
	-- (contract Z1c: BOWLINE's ground is its own inside its seams: its lots at their levels, its sidewalks and decks with
	-- their streets, its walls' and banks' steps; W.Z1c.groundAt, tools/z1c_ground.py's rules)
	if W.Z1c and W.Z1c.inDistrict(x, z) then
		local zh, zm = W.Z1c.groundAt(x, z)
		if zh then return zh, zm end
	end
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
-- (contract Z1c) Bowline's places and its streets' names, after Z1's
for _, s in W.Z1c.spots do table.insert(W.Spots, s) end
for _, r in W.Z1c.names do table.insert(W.Map.roads, r) end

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
	for _, o in (if W.Z1c then W.Z1c.overpasses else {}) do overs[o.over .. "|" .. o.under] = true end -- (contract Z1c: the Chandler bridge)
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
