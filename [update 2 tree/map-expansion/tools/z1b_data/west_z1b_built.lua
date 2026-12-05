-- layouts/west_z1b.lua (contract Z1b, 2026-11-23): a COPY of layouts/west.lua as built (SHA-256 3B098A37FEFCC0E074E665725185F731F9E8F6D8364EDE894CE1F61DEB68B7F9) with Neon
-- Harbor's south-west re-laid (the block CONTRACT Z1b, written by tools/z1b_layout.py). To build it, copy it over
-- layouts/west.lua (the built one kept as pre/Z1b/layouts/west.lua): reports/Z1b.md, "Run order".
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
-- CONTRACT Z1b (2026-11-23, contracts/Z1b_neon_harbor_turned_district.md): ONE DISTRICT RE-LAID, "BOWLINE" (Neon
-- Harbor's south-west: 21 of the grid's blocks inside its SEAMS, the standing streets that stay: avenue 1 from street 4
-- to 11, street 11 to avenue 5, avenue 5 up to street 8, street 8 to avenue 4, avenue 4 up to street 7, street 7 to
-- avenue 3, avenue 3 up to street 4, street 4 back to avenue 1). Its 20 grid streets, Broadway's six stretches there,
-- avenues 2, 3 and 4 south of the seam and contract Z1's V lane go; in their place a second grid turned to Broadway's
-- own line (28.86 degrees): Broadway re-laid as the district's spine (52, a painted median; five stretches WDiagT1 .. 5,
-- bowing 160 to the north-west; its ends at its old nodes MXWX_A1 and A4, under the avenues as before), six long
-- streets parallel to it, each bowed 105 .. 235, cross streets square to them, lanes (24) between the small blocks; a
-- FIVE-WAY at avenue 3 / street 7. Every standing street that met the district goes on into it: it leaves the seam on
-- its own old line for a leg (the seam junction as it was built: the same square trim, its stop line) and then bends.
-- The plan: reports/Z1b_plan.png, Z1b_plan_big.png; the numbers and checks: reports/Z1b.md; the data is made by
-- tools/z1b_gen.py and z1b_blocks.py and written here by tools/z1b_layout.py (never by hand). 72_district_NH.lua builds
-- everything of it that is not a road from W.Z1b.
-- How the chains are made: root MXWest (laid by 40_roads.lua per chain); node names MXWT_ (junctions MXWT_J.., the
-- end-to-end joins MXWT_M..); a road that gives way STARTS at the junction under the other's deck (lowStart, its tuck
-- and junction box by the layout's own joint rule, tools/z1b_geom.py: Z1's); a piece that gives way at both ends is two
-- chains meeting end to end on one straight; lamps every 240 on Broadway, 300 on the others (the budget: reports/Z1b.md).
-- AI TRAFFIC: Broadway, Mill Street, Quay Street and Chandler Avenue's south end can carry it: W.Z1b.Traffic (false
-- until the planner gate is run: reports/Z1b.md 'AI traffic').
----------------------------------------------------------------------------------------
do
	local Z1 = W.Z1
	local ZB = { Traffic = false } -- THE SWITCH: true = the district's main streets carry AI traffic
	W.Z1b = ZB
	ZB.seam = { -14980, -2392, -13906, -2392, -13906, -1504, -13369, -1504, -13369, -1208, -12831, -1208, -12831, -320, -14980, -320 }
	ZB.prefix = "MXWT_"
	ZB.turn = 28.86
	-- a point inside the seams' middle lines
	local function inDistrict(x: number, z: number): boolean
		local s, ins = ZB.seam, false
		local n = #s // 2
		for i = 1, n do
			local j = i % n + 1
			local ax, az, bx, bz = s[2 * i - 1], s[2 * i], s[2 * j - 1], s[2 * j]
			if (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end
		end
		return ins
	end
	ZB.inDistrict = inDistrict
	-- 1. THE CHAINS THAT GO (the standing ones and Z1's V lane): out of W.Chains; Z1's own lists lose the V lane and
	-- whatever of Z1 stood inside (W.Z1.standing: the standing chains before Z1's, less those gone)
	ZB.gone = { "WSt5_1", "WSt5_2", "WSt6_1", "WSt6_2", "WSt7_1", "WSt7_2", "WSt8_1", "WSt8_2", "WSt8_3W", "WSt8_3E", "WSt9_1", "WSt9_2W", "WSt9_2E", "WSt9_3", "WSt9_4", "WSt10_1W", "WSt10_1E", "WSt10_2", "WSt10_3", "WSt10_4", "WDiag1E", "WDiag2W", "WDiag2E", "WDiag3W", "WDiag3E", "WDiag4W", "ZLaneVA", "ZLaneVB" }
	local GONE = {}
	for _, n in ZB.gone do GONE[n] = true end
	local kept, fewer = {}, 0
	for i, ch in W.Chains do
		if GONE[ch.name] then
			if i <= Z1.standing then fewer += 1 end
		else
			table.insert(kept, ch)
		end
	end
	assert(#W.Chains - #kept == #ZB.gone, "Z1b: a chain to go is not in the layout")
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
	ZB.cut = { WAv2 = "MXW_m14443_m2392", WAv3 = "MXW_m13906_m1504", WAv4 = "MXW_m13369_m1208" }
	for name, node in ZB.cut do
		local ch
		for _, c in W.Chains do
			if c.name == name then ch = c end
		end
		local k = assert(table.find(ch.nodes, node), "Z1b: no node " .. node .. " on " .. name)
		ch.pts = table.move(ch.pts, 1, k, 1, {})
		ch.nodes = table.move(ch.nodes, 1, k, 1, {})
		ch.trim1 = -18
		ch.junctions = drop(ch.junctions, function(j) return j.i >= k end)
		table.insert(ch.junctions, { i = k, half = 36 })
	end
	-- 3. LIGHTS: the junctions that no longer stand leave W.Signals; the seam's lit junctions keep theirs (45_signals
	-- for the west, run again after "net", sets their poles to the new legs); the district's own: stop signs by rule
	ZB.signalsGone = { "MXW_m14443_m1800", "MXW_m13906_m1208", "MXW_m13906_m912", "MXW_m13906_m616" }
	W.Signals = drop(W.Signals, function(n) return table.find(ZB.signalsGone, n) ~= nil end)
	-- 4. THE NEW CHAINS: n name, w width, l lanes, sp speed, tr may carry traffic (ZB.Traffic), p points (x, z), nd nodes,
	-- t0 / t1 trims, low lowStart, j junction marks (point index, half), s0 / s1 stop lines, wd widths (Chandler Avenue's
	-- last leg widens to link S3's 52), lab the map's name
	local CH = {
		{ n = "WDiagT1", w = 52, l = 4, sp = 55, tr = true, lab = "Broadway", t0 = 4.75, low = true, j = { 1, 28.5, 9, 27.39 }, nd = { "MXWX_A1", "MXWT_BW_01", "MXWT_BW_02", "MXWT_BW_03", "MXWT_BW_04", "MXWT_BW_05", "MXWT_BW_06", "MXWT_BW_07", "MXWT_J16", "MXWT_BW_09", "MXWT_BW_10", "MXWT_BW_11", "MXWT_BW_12", "MXWT_BW_13", "MXWT_BW_14", "MXWT_BW_15", "MXWT_BM1" }, p = { -14980, -468, -14947.89, -485.7, -14915.77, -503.39, -14883.66, -521.09, -14866.46, -530.96, -14849.61, -541.43, -14833.14, -552.48, -14817.07, -564.1, -14808.77, -570.55, -14801.41, -576.27, -14786.18, -588.99, -14771.41, -602.22, -14757.11, -615.96, -14743.29, -630.2, -14716.43, -658.86, -14689.56, -687.53, -14681.75, -695.86 } },
		{ n = "WDiagT2", w = 52, l = 4, sp = 55, tr = true, lab = "Broadway", j = { 5, 28.5 }, nd = { "MXWT_BM1", "MXWT_BW_17", "MXWT_BW2_h01", "MXWT_BW_18", "MXWT_J15", "MXWT_BW_20", "MXWT_BW_21", "MXWT_BW_22", "MXWT_BW_23", "MXWT_BW_24", "MXWT_BW_25", "MXWT_BW_26", "MXWT_BW_27", "MXWT_BW_28", "MXWT_BW_29", "MXWT_BW2_h13", "MXWT_BW_30", "MXWT_BM2" }, p = { -14681.75, -695.86, -14662.7, -716.19, -14649.27, -730.52, -14635.84, -744.86, -14615.03, -767.06, -14608.97, -773.52, -14596.27, -786.73, -14583.22, -799.6, -14569.84, -812.12, -14556.14, -824.29, -14542.12, -836.09, -14527.8, -847.53, -14513.19, -858.58, -14498.29, -869.25, -14466.53, -891.38, -14450.64, -902.44, -14434.76, -913.5, -14403, -935.63 } },
		{ n = "WDiagT3", w = 52, l = 4, sp = 55, tr = true, lab = "Broadway", j = { 14, 18.04 }, nd = { "MXWT_BM2", "MXWT_BW3_h00", "MXWT_BW_32", "MXWT_BW3_h01", "MXWT_BW_33", "MXWT_BW_34", "MXWT_BW_35", "MXWT_BW_36", "MXWT_BW_37", "MXWT_BW_38", "MXWT_BW_39", "MXWT_BW_40", "MXWT_BW_41", "MXWT_J01", "MXWT_BW_43", "MXWT_BW_44", "MXWT_BW3_h13", "MXWT_BW_45", "MXWT_BM3" }, p = { -14403, -935.63, -14387.11, -946.69, -14371.23, -957.75, -14355.35, -968.81, -14339.47, -979.87, -14307.7, -1002, -14292.53, -1012.27, -14277.09, -1022.15, -14261.4, -1031.62, -14245.47, -1040.67, -14229.31, -1049.3, -14212.92, -1057.51, -14196.33, -1065.29, -14187.23, -1069.26, -14179.54, -1072.63, -14143.87, -1087.66, -14126.03, -1095.18, -14108.2, -1102.7, -14072.53, -1117.74 } },
		{ n = "WDiagT4", w = 52, l = 4, sp = 55, tr = true, lab = "Broadway", j = { 15, 26.22 }, nd = { "MXWT_BM3", "MXWT_BW4_h00", "MXWT_BW_47", "MXWT_BW4_h01", "MXWT_BW_48", "MXWT_BW_49", "MXWT_BW_50", "MXWT_BW_51", "MXWT_BW_52", "MXWT_BW_53", "MXWT_BW_54", "MXWT_BW_55", "MXWT_BW_56", "MXWT_BW_57", "MXWT_J02", "MXWT_BW_59", "MXWT_BW_60", "MXWT_BM4" }, p = { -14072.53, -1117.74, -14054.69, -1125.25, -14036.86, -1132.77, -14019.02, -1140.29, -14001.19, -1147.81, -13965.52, -1162.85, -13948.54, -1169.74, -13931.38, -1176.19, -13914.07, -1182.19, -13896.6, -1187.73, -13879, -1192.82, -13861.26, -1197.44, -13843.41, -1201.6, -13825.46, -1205.28, -13811.51, -1207.96, -13786.88, -1212.68, -13748.3, -1220.08, -13720.94, -1225.33 } },
		{ n = "WDiagT5", w = 52, l = 4, sp = 55, tr = true, lab = "Broadway", t0 = 4.75, low = true, j = { 1, 28.5 }, nd = { "MXWX_A4", "MXWT_BW_75", "MXWT_BW_74", "MXWT_BW_73", "MXWT_BW_72", "MXWT_BW_71", "MXWT_BW_70", "MXWT_BW_69", "MXWT_BW_68", "MXWT_BW_67", "MXWT_BW_66", "MXWT_BW_65", "MXWT_BW_64", "MXWT_BW_63", "MXWT_BW5_h13", "MXWT_BW_62", "MXWT_BM4" }, p = { -13369, -1355.76, -13401.11, -1338.07, -13433.23, -1320.37, -13465.34, -1302.67, -13482.88, -1293.41, -13500.72, -1284.76, -13518.86, -1276.73, -13537.27, -1269.35, -13555.93, -1262.61, -13574.81, -1256.53, -13593.89, -1251.11, -13613.14, -1246.36, -13632.55, -1242.28, -13671.14, -1234.88, -13690.43, -1231.18, -13709.72, -1227.48, -13720.94, -1225.33 } },
		{ n = "TL5", w = 36, l = 2, sp = 45, lab = "Linden Row", t0 = 26, t1 = 18, s0 = true, s1 = true, j = { 19, 19.79, 28, 17.07, 32, 19.75, 38, 24.37 }, nd = { "MXW_m13906_m2096", "MXWT_L5_01", "MXWT_L5_02", "MXWT_L5_03", "MXWT_L5_04", "MXWT_L5_05", "MXWT_L5_06", "MXWT_L5_07", "MXWT_L5_08", "MXWT_L5_09", "MXWT_L5_10", "MXWT_L5_11", "MXWT_L5_12", "MXWT_L5_13", "MXWT_L5_14", "MXWT_L5_15", "MXWT_L5_16", "MXWT_L5_17", "MXWT_J04", "MXWT_L5_19", "MXWT_L5_20", "MXWT_L5_21", "MXWT_L5_22", "MXWT_L5_23", "MXWT_L5_24", "MXWT_L5_25", "MXWT_L5_26", "MXWT_J20", "MXWT_L5_28", "MXWT_L5_29", "MXWT_L5_30", "MXWT_J17", "MXWT_L5_32", "MXWT_L5_33", "MXWT_L5_34", "MXWT_L5_35", "MXWT_L5_36", "MXWT_J03", "MXWT_L5_38", "MXWT_L5_39", "MXWT_L5_40", "MXWT_L5_41", "MXWT_L5_42", "MXWT_L5_43", "MXWT_L5_44", "MXWT_L5_45", "MXWT_L5_46", "MXWT_L5_47", "MXWT_L5_48", "MXWT_L5_49", "MXWT_L5_50", "MXWT_L5_51", "MXWT_L5_52", "MXWT_L5_53", "MXWT_L5_54", "MXW_m14980_m1504" }, p = { -13906, -2096, -13941.23, -2096, -13976.47, -2096, -14011.7, -2096, -14016, -2096.02, -14020.3, -2096.09, -14058.24, -2096.86, -14096.19, -2097.64, -14134.14, -2098.42, -14152.76, -2098.28, -14171.34, -2097.09, -14189.83, -2094.87, -14208.16, -2091.61, -14226.29, -2087.33, -14244.14, -2082.04, -14261.67, -2075.76, -14278.82, -2068.5, -14299.58, -2059.02, -14305.55, -2056.12, -14317.36, -2050.4, -14334.7, -2040.94, -14351.59, -2030.69, -14367.97, -2019.65, -14383.82, -2007.85, -14399.09, -1995.32, -14413.76, -1982.09, -14439.98, -1957.29, -14456.3, -1941.85, -14466.21, -1932.48, -14477.42, -1921.47, -14488.21, -1910.05, -14499.88, -1896.62, -14508.48, -1886.04, -14531.74, -1856.28, -14555, -1826.53, -14578.27, -1796.77, -14601.53, -1767.02, -14611.63, -1754.1, -14624.79, -1737.27, -14648.06, -1707.51, -14671.32, -1677.76, -14694.58, -1648, -14704.49, -1635.8, -14714.85, -1623.99, -14725.64, -1612.57, -14736.86, -1601.56, -14765.54, -1574.42, -14794.23, -1547.29, -14809.58, -1534.51, -14826.41, -1523.76, -14844.47, -1515.22, -14863.45, -1509.02, -14883.07, -1505.26, -14903, -1504, -14941.5, -1504, -14980, -1504 } },
		{ n = "TL6", w = 36, l = 2, sp = 45, tr = true, lab = "Mill Street", t0 = 26, t1 = 18, s0 = true, s1 = true, j = { 10, 27.96, 20, 12.89, 25, 16.58, 30, 22.77 }, nd = { "MXW_m13906_m1800", "MXWT_L6_01", "MXWT_L6_02", "MXWT_L6_03", "MXWT_L6_04", "MXWT_L6_05", "MXWT_L6_06", "MXWT_L6_07", "MXWT_L6_08", "MXWT_J06", "MXWT_L6_10", "MXWT_L6_11", "MXWT_L6_12", "MXWT_L6_13", "MXWT_L6_14", "MXWT_L6_15", "MXWT_L6_16", "MXWT_L6_17", "MXWT_L6_18", "MXWT_J19", "MXWT_L6_20", "MXWT_L6_21", "MXWT_L6_22", "MXWT_L6_23", "MXWT_J22", "MXWT_L6_25", "MXWT_L6_26", "MXWT_L6_27", "MXWT_L6_28", "MXWT_J05", "MXWT_L6_30", "MXWT_L6_31", "MXWT_L6_32", "MXWT_L6_33", "MXWT_L6_34", "MXWT_L6_35", "MXWT_L6_36", "MXWT_L6_37", "MXWT_L6_38", "MXWT_L6_39", "MXWT_L6_40", "MXWT_L6_41", "MXWT_L6_42", "MXWT_L6_43", "MXWT_L6_44", "MXWT_L6_45", "MXWT_L6_46", "MXWT_L6_47", "MXWT_L6_48", "MXWT_L6_49", "MXWT_L6_50", "MXWT_L6_51", "MXW_m14980_m1208" }, p = { -13906, -1800, -13937.69, -1800, -13969.38, -1800, -14001.06, -1800, -14015.99, -1799.73, -14030.9, -1798.94, -14062.28, -1796.7, -14093.65, -1794.47, -14125.03, -1792.24, -14143.87, -1790.42, -14162.08, -1787.77, -14180.4, -1784.2, -14198.52, -1779.73, -14216.41, -1774.39, -14234.01, -1768.18, -14251.29, -1761.13, -14268.2, -1753.24, -14298.96, -1737.97, -14315.99, -1729.03, -14333.38, -1718.8, -14348.74, -1708.84, -14364.39, -1697.64, -14379.51, -1685.74, -14394.07, -1673.16, -14405.36, -1662.94, -14426.55, -1643.76, -14459.02, -1614.37, -14472, -1602.11, -14484.44, -1589.31, -14491.35, -1581.58, -14496.33, -1576, -14521.12, -1547.01, -14545.92, -1518.03, -14570.71, -1489.05, -14595.5, -1460.07, -14620.29, -1431.09, -14645.08, -1402.11, -14669.87, -1373.13, -14694.66, -1344.15, -14706.55, -1330.83, -14719, -1318.04, -14731.97, -1305.78, -14762.63, -1278.03, -14793.29, -1250.28, -14806.61, -1239.44, -14820.99, -1230.06, -14836.28, -1222.23, -14852.31, -1216.06, -14868.89, -1211.6, -14885.85, -1208.9, -14903, -1208, -14941.5, -1208, -14980, -1208 } },
		{ n = "TL7", w = 36, l = 2, sp = 45, lab = "Cooper Street", t0 = 26, t1 = 18, s0 = true, s1 = true, j = { 19, 13.44, 25, 20.2 }, nd = { "MXW_m13906_m1504", "MXWT_L7_01", "MXWT_L7_02", "MXWT_L7_03", "MXWT_L7_04", "MXWT_L7_05", "MXWT_L7_06", "MXWT_L7_07", "MXWT_L7_08", "MXWT_L7_09", "MXWT_L7_10", "MXWT_L7_11", "MXWT_L7_12", "MXWT_L7_13", "MXWT_L7_14", "MXWT_L7_15", "MXWT_L7_16", "MXWT_L7_17", "MXWT_J21", "MXWT_L7_19", "MXWT_L7_20", "MXWT_L7_21", "MXWT_L7_22", "MXWT_L7_23", "MXWT_J07", "MXWT_L7_25", "MXWT_L7_26", "MXWT_L7_27", "MXWT_L7_28", "MXWT_L7_29", "MXWT_L7_30", "MXWT_L7_31", "MXWT_L7_32", "MXWT_L7_33", "MXWT_L7_34", "MXWT_L7_35", "MXWT_L7_36", "MXWT_L7_37", "MXWT_L7_38", "MXWT_L7_39", "MXWT_L7_40", "MXWT_L7_41", "MXWT_L7_42", "MXWT_L7_43", "MXWT_L7_44", "MXWT_L7_45", "MXWT_L7_46", "MXWT_L7_47", "MXWT_L7_48", "MXWT_L7_49", "MXWT_L7_50", "MXWT_L7_51", "MXWT_L7_52", "MXWT_L7_53", "MXWT_L7_54", "MXW_m14980_m912" }, p = { -13906, -1504, -13936.54, -1504, -13967.09, -1504, -13997.63, -1504, -14015.98, -1504.4, -14034.3, -1505.6, -14070.13, -1508.74, -14105.95, -1511.88, -14141.78, -1515.02, -14160.35, -1516.08, -14178.95, -1516, -14197.51, -1514.78, -14215.97, -1512.42, -14234.24, -1508.94, -14252.27, -1504.35, -14269.98, -1498.67, -14287.31, -1491.91, -14302.84, -1485.3, -14306.54, -1483.62, -14319.93, -1477.55, -14336.64, -1469.02, -14352.93, -1459.71, -14368.78, -1449.66, -14384.14, -1438.88, -14396.37, -1429.41, -14398.98, -1427.4, -14413.27, -1415.23, -14426.97, -1402.42, -14449.59, -1380.28, -14472.2, -1358.14, -14484.43, -1345.65, -14496.12, -1332.67, -14507.27, -1319.22, -14517.85, -1305.31, -14539.98, -1274.93, -14562.1, -1244.54, -14584.23, -1214.16, -14606.36, -1183.78, -14628.48, -1153.4, -14650.61, -1123.01, -14672.74, -1092.63, -14694.86, -1062.25, -14705.44, -1048.34, -14716.59, -1034.88, -14728.29, -1021.9, -14740.52, -1009.42, -14767.75, -982.75, -14794.99, -956.08, -14810.09, -943.09, -14826.75, -932.15, -14844.67, -923.44, -14863.57, -917.12, -14883.12, -913.29, -14903, -912, -14941.5, -912, -14980, -912 } },
		{ n = "TL4", w = 36, l = 2, sp = 45, lab = "Rigging Row", t0 = 8.75, t1 = 18, low = true, s1 = true, j = { 1, 20.75, 15, 20.04, 25, 27.46 }, nd = { "MXWT_J10", "MXWT_L4_01", "MXWT_L4_02", "MXWT_L4_03", "MXWT_L4_04", "MXWT_L4_05", "MXWT_L4_06", "MXWT_L4_07", "MXWT_L4_08", "MXWT_L4_09", "MXWT_L4_10", "MXWT_L4_11", "MXWT_L4_12", "MXWT_L4_13", "MXWT_J18", "MXWT_L4_15", "MXWT_L4_16", "MXWT_L4_17", "MXWT_L4_18", "MXWT_L4_19", "MXWT_L4_20", "MXWT_L4_21", "MXWT_L4_22", "MXWT_L4_23", "MXWT_J08", "MXWT_L4_25", "MXWT_L4_26", "MXWT_L4_27", "MXWT_L4_28", "MXWT_L4_29", "MXWT_L4_30", "MXWT_L4_31", "MXWT_L4_32", "MXWT_L4_33", "MXWT_L4_34", "MXWT_L4_35", "MXWT_L4_36", "MXWT_L4_37", "MXW_m14980_m1800" }, p = { -14411.5, -2230.24, -14427.75, -2230.39, -14439.57, -2230.14, -14458.19, -2227.8, -14476.46, -2223.53, -14494.19, -2217.38, -14511.18, -2209.42, -14520.6, -2204.39, -14537, -2194.83, -14552.66, -2184.08, -14567.47, -2172.21, -14581.36, -2159.27, -14594.26, -2145.33, -14615.51, -2120.6, -14620.19, -2114.93, -14626.08, -2107.79, -14636.14, -2094.58, -14645.66, -2080.97, -14654.64, -2067, -14670.26, -2041.63, -14685.87, -2016.26, -14701.48, -1990.88, -14717.09, -1965.51, -14732.71, -1940.13, -14736.75, -1933.56, -14748.32, -1914.76, -14757.3, -1900.79, -14766.83, -1887.19, -14776.88, -1873.97, -14787.45, -1861.16, -14806.59, -1838.88, -14820.31, -1825.45, -14836.13, -1814.57, -14853.57, -1806.56, -14872.14, -1801.65, -14891.26, -1800, -14920.84, -1800, -14950.42, -1800, -14980, -1800 } },
		{ n = "TL8", w = 36, l = 2, sp = 45, lab = "Wharf Street", t0 = 9.5, t1 = 18, low = true, s1 = true, j = { 1, 19, 13, 15.53, 24, 32.43 }, nd = { "MXWT_J11", "MXWT_L8_39", "MXWT_L8_38", "MXWT_L8_37", "MXWT_L8_36", "MXWT_L8_35", "MXWT_L8_34", "MXWT_L8_33", "MXWT_L8_32", "MXWT_L8_31", "MXWT_L8_30", "MXWT_L8_29", "MXWT_J24", "MXWT_L8_27", "MXWT_L8_26", "MXWT_L8_25", "MXWT_L8_24", "MXWT_L8_23", "MXWT_L8_22", "MXWT_L8_21", "MXWT_L8_20", "MXWT_L8_19", "MXWT_L8_18", "MXWT_J09", "MXWT_L8_16", "MXWT_L8_15", "MXWT_L8_14", "MXWT_L8_13", "MXWT_L8_12", "MXWT_L8_11", "MXWT_L8_10", "MXWT_L8_09", "MXWT_L8_08", "MXWT_L8_07", "MXWT_L8_06", "MXWT_L8_05", "MXWT_L8_04", "MXWT_L8_03", "MXWT_L8_02", "MXWT_L8_01", "MXW_m13369_m1208" }, p = { -14015.36, -677.52, -13998.16, -676.19, -13986.2, -675.57, -13966.65, -676.35, -13947.25, -678.9, -13928.17, -683.21, -13909.56, -689.23, -13891.57, -696.93, -13879.52, -702.74, -13862, -711.95, -13845.13, -722.31, -13829.01, -733.8, -13818.27, -742.6, -13813.7, -746.34, -13799.27, -759.89, -13785.79, -774.39, -13770.73, -791.72, -13755.67, -809.06, -13744.13, -822.93, -13733.19, -837.3, -13722.88, -852.12, -13713.22, -867.36, -13692.86, -901.06, -13672.65, -934.53, -13652.15, -968.46, -13631.79, -1002.16, -13611.43, -1035.86, -13591.08, -1069.56, -13581.41, -1084.81, -13571.1, -1099.63, -13560.16, -1113.99, -13548.62, -1127.87, -13530.04, -1149.25, -13511.47, -1170.63, -13498.14, -1183.55, -13482.82, -1194.01, -13465.93, -1201.7, -13447.99, -1206.41, -13429.5, -1208, -13399.25, -1208, -13369, -1208 } },
		{ n = "TL9", w = 36, l = 2, sp = 45, tr = true, lab = "Quay Street", t0 = 10, t1 = 18, low = true, s1 = true, j = { 1, 14.25, 9, 15.19, 15, 21.64, 27, 13.7, 31, 20.61 }, nd = { "MXWT_J12", "MXWT_L9_46", "MXWT_L9_45", "MXWT_L9_44", "MXWT_L9_43", "MXWT_L9_42", "MXWT_L9_41", "MXWT_L9_40", "MXWT_J23", "MXWT_L9_38", "MXWT_L9_37", "MXWT_L9_36", "MXWT_L9_35", "MXWT_L9_34", "MXWT_J13", "MXWT_L9_32", "MXWT_L9_31", "MXWT_L9_30", "MXWT_L9_29", "MXWT_L9_28", "MXWT_L9_27", "MXWT_L9_26", "MXWT_L9_25", "MXWT_L9_24", "MXWT_L9_23", "MXWT_L9_22", "MXWT_J26", "MXWT_L9_20", "MXWT_L9_19", "MXWT_L9_18", "MXWT_J14", "MXWT_L9_16", "MXWT_L9_15", "MXWT_L9_14", "MXWT_L9_13", "MXWT_L9_12", "MXWT_L9_11", "MXWT_L9_10", "MXWT_L9_09", "MXWT_L9_08", "MXWT_L9_07", "MXWT_L9_06", "MXWT_L9_05", "MXWT_L9_04", "MXWT_L9_03", "MXWT_L9_02", "MXWT_L9_01", "MXW_m12831_m912" }, p = { -13908.86, -422.69, -13885.55, -437.41, -13850.07, -459.81, -13814.59, -482.21, -13802.06, -490.44, -13789.83, -499.1, -13777.92, -508.2, -13744.58, -534.63, -13716.1, -557.2, -13711.24, -561.05, -13677.9, -587.48, -13644.56, -613.91, -13611.21, -640.33, -13577.87, -666.76, -13545.81, -692.17, -13544.53, -693.19, -13511.19, -719.61, -13499.28, -728.71, -13487.05, -737.38, -13474.52, -745.6, -13440.03, -767.38, -13405.54, -789.15, -13371.05, -810.93, -13355.53, -820.27, -13339.61, -828.93, -13323.34, -836.9, -13313.2, -841.33, -13306.73, -844.16, -13289.83, -850.69, -13250, -865.12, -13247.47, -866.03, -13210.17, -879.54, -13193.47, -885.19, -13176.55, -890.14, -13159.44, -894.37, -13142.16, -897.88, -13124.75, -900.67, -13107.24, -902.71, -13089.66, -904.03, -13055.31, -905.87, -13020.95, -907.71, -12986.59, -909.56, -12952.24, -911.4, -12941, -911.85, -12929.75, -912, -12896.83, -912, -12863.92, -912, -12831, -912 } },
		{ n = "TL10", w = 36, l = 2, sp = 45, lab = "Net Street", t0 = 18, t1 = -18, s0 = true, j = { 13, 15.98, 28, 36 }, nd = { "MXW_m12831_m616", "MXWT_L10_01", "MXWT_L10_02", "MXWT_L10_03", "MXWT_L10_04", "MXWT_L10_05", "MXWT_L10_06", "MXWT_L10_07", "MXWT_L10_08", "MXWT_L10_09", "MXWT_L10_10", "MXWT_L10_11", "MXWT_J25", "MXWT_L10_13", "MXWT_L10_14", "MXWT_L10_15", "MXWT_L10_16", "MXWT_L10_17", "MXWT_L10_18", "MXWT_L10_19", "MXWT_L10_20", "MXWT_L10_21", "MXWT_L10_22", "MXWT_L10_23", "MXWT_L10_24", "MXWT_L10_25", "MXWT_L10_26", "MXW_m13369_m320" }, p = { -12831, -616, -12860.66, -616, -12890.32, -616, -12919.98, -616, -12933.96, -615.62, -12947.89, -614.5, -12961.74, -612.62, -13003.7, -605.8, -13045.65, -598.97, -13087.6, -592.14, -13129.56, -585.31, -13147.17, -581.82, -13167.11, -576.21, -13181.45, -571.24, -13197.96, -564.2, -13213.95, -556.04, -13245.96, -538.27, -13277.97, -520.51, -13309.98, -502.75, -13324.52, -493.17, -13337.44, -481.5, -13348.45, -468, -13357.28, -453, -13363.74, -436.83, -13367.68, -419.86, -13369, -402.5, -13369, -361.25, -13369, -320 } },
		{ n = "TC1a", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 10.5, t1 = 18, low = true, s1 = true, j = { 1, 15.25 }, nd = { "MXWT_J08", "MXWT_C1_10", "MXWT_C1_09", "MXWT_C1_08", "MXWT_C1_07", "MXWT_C1_06", "MXWT_C1_05", "MXWT_C1_04", "MXWT_C1_03", "MXWT_C1_02", "MXWT_C1_01", "MXW_m14980_m2096" }, p = { -14736.75, -1933.56, -14747.67, -1949.22, -14772.63, -1985.02, -14797.58, -2020.82, -14822.54, -2056.62, -14833.99, -2070.08, -14847.81, -2081.1, -14863.48, -2089.27, -14880.42, -2094.3, -14898.01, -2096, -14939.01, -2096, -14980, -2096 } },
		{ n = "TC1b1", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 10.5, low = true, j = { 1, 15.25 }, nd = { "MXWT_J08", "MXWT_C1_12", "MXWT_C1_13", "MXWT_M01" }, p = { -14736.75, -1933.56, -14722.71, -1913.43, -14697.75, -1877.63, -14675.29, -1845.41 } },
		{ n = "TC1b2", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 12, low = true, j = { 1, 10.75 }, nd = { "MXWT_J03", "MXWT_C1_16", "MXWT_C1_15", "MXWT_C1_14", "MXWT_M01" }, p = { -14611.63, -1754.1, -14622.88, -1770.24, -14647.84, -1806.03, -14672.8, -1841.83, -14675.29, -1845.41 } },
		{ n = "TC1c1", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 12, low = true, j = { 1, 10.75 }, nd = { "MXWT_J03", "MXWT_C1_18", "MXWT_C1_19", "MXWT_M02" }, p = { -14611.63, -1754.1, -14597.92, -1734.44, -14572.97, -1698.64, -14551.49, -1667.84 } },
		{ n = "TC1c2", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 12.75, low = true, j = { 1, 8 }, nd = { "MXWT_J05", "MXWT_C1_22", "MXWT_C1_21", "MXWT_C1_20", "MXWT_M02" }, p = { -14491.35, -1581.58, -14503.22, -1598.6, -14523.05, -1627.05, -14548.01, -1662.84, -14551.49, -1667.84 } },
		{ n = "TC1d1", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 13, low = true, j = { 1, 8.5 }, nd = { "MXWT_J05", "MXWT_C1_24", "MXWT_C1_25", "MXWT_C1_26", "MXWT_M03" }, p = { -14491.35, -1581.58, -14473.14, -1555.45, -14468.77, -1548.96, -14464.61, -1542.33, -14444.43, -1508.94 } },
		{ n = "TC1d2", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 14.25, low = true, j = { 1, 4.25 }, nd = { "MXWT_J07", "MXWT_C1_29", "MXWT_C1_28", "MXWT_C1_27", "MXWT_M03" }, p = { -14396.37, -1429.41, -14407.87, -1448.46, -14419.76, -1468.12, -14442.18, -1505.23, -14444.43, -1508.94 } },
		{ n = "TC1e1", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 14.75, low = true, j = { 1, 4.75 }, nd = { "MXWT_J07", "MXWT_C1_31", "MXWT_C1_32", "MXWT_C1_33", "MXWT_C1_34", "MXWT_M04" }, p = { -14396.37, -1429.41, -14374.91, -1393.91, -14352.48, -1356.8, -14330.05, -1319.69, -14307.63, -1282.59, -14288.56, -1251.05 } },
		{ n = "TC1e2", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 24.5, low = true, j = { 1, 0 }, nd = { "MXWT_J01", "MXWT_C1_40", "MXWT_C1_39", "MXWT_C1_38", "MXWT_C1_37", "MXWT_C1_36", "MXWT_C1_35", "MXWT_M04" }, p = { -14187.23, -1069.26, -14203.54, -1106.44, -14210.28, -1120.54, -14217.92, -1134.16, -14240.35, -1171.27, -14262.77, -1208.37, -14285.2, -1245.48, -14288.56, -1251.05 } },
		{ n = "TC1f", w = 36, l = 2, sp = 45, tr = true, lab = "Chandler Avenue", t0 = 24.75, low = true, j = { 1, -0.25, 12, 30.71, 24, 27.62, 28, 18 }, wd = { 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 36, 44, 52 }, nd = { "MXWT_J01", "MXWT_C1_42", "MXWT_C1_43", "MXWT_C1_44", "MXWT_C1_45", "MXWT_C1_46", "MXWT_C1_47", "MXWT_C1_48", "MXWT_C1_49", "MXWT_C1_50", "MXWT_C1_51", "MXWT_J11", "MXWT_C1_53", "MXWT_C1_54", "MXWT_C1_55", "MXWT_C1_56", "MXWT_C1_57", "MXWT_C1_58", "MXWT_C1_59", "MXWT_C1_60", "MXWT_C1_61", "MXWT_C1_62", "MXWT_C1_63", "MXWT_J12", "MXWT_C1_65", "MXWT_C1_66", "MXWT_C1_67", "MXW_m13906_m320" }, p = { -14187.23, -1069.26, -14174.07, -1039.27, -14168.73, -1027.09, -14151.32, -987.41, -14133.91, -947.74, -14116.5, -908.06, -14099.1, -868.38, -14081.69, -828.71, -14064.28, -789.03, -14046.87, -749.35, -14029.46, -709.68, -14015.36, -677.52, -14012.06, -670, -13994.65, -630.32, -13977.24, -590.65, -13975.83, -587.48, -13974.37, -584.34, -13959.28, -552.48, -13944.19, -520.63, -13929.1, -488.77, -13922.12, -472.51, -13916.36, -455.79, -13911.85, -438.69, -13908.86, -422.69, -13906.65, -403.71, -13906, -386.04, -13906, -353.02, -13906, -320 } },
		{ n = "TC2Na", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 14.75, t1 = 18, low = true, s1 = true, j = { 1, 3.25, 7, 33.24 }, nd = { "MXWT_J04", "MXWT_C2N_13", "MXWT_C2N_12", "MXWT_C2N_11", "MXWT_C2N_10", "MXWT_C2N_09", "MXWT_J10", "MXWT_C2N_07", "MXWT_C2N_06", "MXWT_C2N_05", "MXWT_C2N_04", "MXWT_C2N_03", "MXWT_C2N_02", "MXWT_C2N_01", "MXW_m14443_m2392" }, p = { -14305.55, -2056.12, -14317.38, -2075.56, -14330.43, -2097.01, -14352.14, -2132.69, -14373.85, -2168.36, -14395.56, -2204.04, -14411.5, -2230.24, -14417.27, -2239.71, -14426.38, -2256.72, -14433.59, -2274.62, -14438.8, -2293.2, -14441.95, -2312.23, -14443, -2331.5, -14443, -2361.75, -14443, -2392 } },
		{ n = "TC2Nb1", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 15.25, low = true, j = { 1, 3.25 }, nd = { "MXWT_J04", "MXWT_C2N_15", "MXWT_C2N_16", "MXWT_C2N_17", "MXWT_M05" }, p = { -14305.55, -2056.12, -14287.02, -2025.66, -14265.31, -1989.99, -14243.6, -1954.31, -14224.71, -1923.27 } },
		{ n = "TC2Nb2", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 10, low = true, j = { 1, 15.25 }, nd = { "MXWT_J06", "MXWT_C2N_21", "MXWT_C2N_20", "MXWT_C2N_19", "MXWT_C2N_18", "MXWT_M05" }, p = { -14143.87, -1790.42, -14156.77, -1811.61, -14178.47, -1847.29, -14200.18, -1882.96, -14221.89, -1918.64, -14224.71, -1923.27 } },
		{ n = "TC2Nc1", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 10.5, low = true, j = { 1, 16.75 }, nd = { "MXWT_J06", "MXWT_C2N_23", "MXWT_C2N_24", "MXWT_C2N_25", "MXWT_C2N_26", "MXWT_C2N_27", "MXWT_M06" }, p = { -14143.87, -1790.42, -14135.06, -1775.94, -14113.35, -1740.26, -14091.64, -1704.59, -14069.93, -1668.91, -14048.22, -1633.24, -14045.57, -1629.19 } },
		{ n = "TC2Nc2", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 31, low = true, j = { 1, 21.75 }, nd = { "MXW_m13906_m1504", "MXWT_C2N_35", "MXWT_C2N_34", "MXWT_C2N_33", "MXWT_C2N_32", "MXWT_C2N_31", "MXWT_C2N_30", "MXWT_C2N_29", "MXWT_C2N_28", "MXWT_M06" }, p = { -13906, -1504, -13937.34, -1527.22, -13955.93, -1540.99, -13980.89, -1559.48, -13994.02, -1569.88, -14006.45, -1581.1, -14018.13, -1593.1, -14029.02, -1605.82, -14039.06, -1619.22, -14045.57, -1629.19 } },
		{ n = "TC2Sa", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 20.5, t1 = 18, low = true, s1 = true, j = { 1, 10 }, nd = { "MXWT_J02", "MXWT_C2S_10", "MXWT_C2S_09", "MXWT_C2S_08", "MXWT_C2S_07", "MXWT_C2S_06", "MXWT_C2S_05", "MXWT_C2S_04", "MXWT_C2S_03", "MXWT_C2S_02", "MXWT_C2S_01", "MXW_m13906_m1504" }, p = { -13811.51, -1207.96, -13826.79, -1238.04, -13845.72, -1275.31, -13864.65, -1312.59, -13883.59, -1349.87, -13891.56, -1367.58, -13897.83, -1385.97, -13902.36, -1404.86, -13905.09, -1424.09, -13906, -1443.5, -13906, -1473.75, -13906, -1504 } },
		{ n = "TC2Sb1", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 20.5, low = true, j = { 1, 10 }, nd = { "MXWT_J02", "MXWT_C2S_12", "MXWT_C2S_13", "MXWT_C2S_14", "MXWT_C2S_15", "MXWT_M07" }, p = { -13811.51, -1207.96, -13798.61, -1182.55, -13788.93, -1163.49, -13770, -1126.21, -13751.07, -1088.94, -13742.08, -1071.24 } },
		{ n = "TC2Sb2", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 8.5, low = true, j = { 1, 22.25 }, nd = { "MXWT_J09", "MXWT_C2S_19", "MXWT_C2S_18", "MXWT_C2S_17", "MXWT_C2S_16", "MXWT_M07" }, p = { -13672.65, -934.53, -13680.12, -949.24, -13694.27, -977.11, -13713.2, -1014.38, -13732.13, -1051.66, -13742.08, -1071.24 } },
		{ n = "TC2Sc1", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 8.5, low = true, j = { 1, 22.25 }, nd = { "MXWT_J09", "MXWT_C2S_21", "MXWT_C2S_22", "MXWT_C2S_23", "MXWT_M08" }, p = { -13672.65, -934.53, -13656.41, -902.56, -13637.48, -865.28, -13617.42, -827.4, -13609.82, -813.04 } },
		{ n = "TC2Sc2", w = 36, l = 2, sp = 45, lab = "Grove Avenue", t0 = 13.75, low = true, j = { 1, 6.25 }, nd = { "MXWT_J13", "MXWT_C2S_26", "MXWT_C2S_25", "MXWT_C2S_24", "MXWT_M08" }, p = { -13545.81, -692.17, -13557.24, -713.76, -13577.3, -751.64, -13597.36, -789.52, -13609.82, -813.04 } },
		{ n = "TC4", w = 36, l = 2, sp = 45, lab = "Pier Lane", t0 = 14.25, t1 = 18, low = true, s1 = true, j = { 1, 4.75 }, nd = { "MXWT_J14", "MXWT_C4_11", "MXWT_C4_10", "MXWT_C4_09", "MXWT_C4_08", "MXWT_C4_07", "MXWT_C4_06", "MXWT_C4_05", "MXWT_C4_04", "MXWT_C4_03", "MXWT_C4_02", "MXWT_C4_01", "MXW_m13369_m1208" }, p = { -13247.47, -866.03, -13267.17, -903.62, -13286.88, -941.25, -13306.6, -978.89, -13326.31, -1016.52, -13346.03, -1054.15, -13354.2, -1071.76, -13360.63, -1090.07, -13365.26, -1108.91, -13368.06, -1128.12, -13369, -1147.5, -13369, -1177.75, -13369, -1208 } },
		{ n = "TC0", w = 36, l = 2, sp = 45, lab = "Tackle Street", t0 = 19.75, t1 = -18, low = true, j = { 1, 12.75, 16, 36 }, nd = { "MXWT_J15", "MXWT_C0_14", "MXWT_C0_13", "MXWT_C0_12", "MXWT_C0_11", "MXWT_C0_10", "MXWT_C0_09", "MXWT_C0_08", "MXWT_C0_07", "MXWT_C0_06", "MXWT_C0_05", "MXWT_C0_04", "MXWT_C0_03", "MXWT_C0_02", "MXWT_C0_01", "MXW_m14443_m320" }, p = { -14615.03, -767.06, -14600.17, -737.95, -14580.93, -700.25, -14561.69, -662.56, -14542.46, -624.86, -14523.22, -587.17, -14503.98, -549.48, -14484.74, -511.78, -14465.5, -474.09, -14457.5, -456.39, -14451.2, -438.02, -14446.66, -419.13, -14443.92, -399.9, -14443, -380.5, -14443, -350.25, -14443, -320 } },
		{ n = "TAsh", w = 24, l = 2, sp = 30, lab = "Ash Lane", t0 = 21.75, t1 = 18, low = true, s1 = true, j = { 1, 13.25 }, nd = { "MXWT_J16", "MXWT_Ash_06", "MXWT_Ash_05", "MXWT_Ash_04", "MXWT_Ash_03", "MXWT_Ash_02", "MXWT_Ash_01", "MXW_m14980_m616" }, p = { -14808.77, -570.55, -14847.93, -588.13, -14886.55, -605.47, -14902.39, -611.28, -14918.88, -614.81, -14935.71, -616, -14957.85, -616, -14980, -616 } },
		{ n = "TRopeA1", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 13.25, low = true, j = { 1, 8.75 }, nd = { "MXWT_J17", "MXWT_RopeA_01", "MXWT_RopeA_02", "MXWT_RopeA_03", "MXWT_M09" }, p = { -14499.88, -1896.62, -14511.59, -1917.86, -14532.7, -1956.18, -14553.82, -1994.5, -14560.03, -2005.78 } },
		{ n = "TRopeA2", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 13.25, low = true, j = { 1, 9.75 }, nd = { "MXWT_J18", "MXWT_RopeA_06", "MXWT_RopeA_05", "MXWT_RopeA_04", "MXWT_M09" }, p = { -14620.19, -2114.93, -14609.93, -2096.32, -14596.05, -2071.13, -14574.93, -2032.81, -14560.03, -2005.78 } },
		{ n = "TRopeB1", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 15.75, low = true, j = { 1, 1 }, nd = { "MXWT_J19", "MXWT_RopeB_01", "MXWT_RopeB_02", "MXWT_RopeB_03", "MXWT_M10" }, p = { -14333.38, -1718.8, -14352.36, -1753.24, -14372.11, -1789.07, -14391.85, -1824.9, -14394.84, -1830.33 } },
		{ n = "TRopeB2", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 14.25, low = true, j = { 1, 6 }, nd = { "MXWT_J20", "MXWT_RopeB_06", "MXWT_RopeB_05", "MXWT_RopeB_04", "MXWT_M10" }, p = { -14456.3, -1941.85, -14445.56, -1922.37, -14431.34, -1896.56, -14411.6, -1860.73, -14394.84, -1830.33 } },
		{ n = "TRopeC1", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 15.5, low = true, j = { 1, 2 }, nd = { "MXWT_J21", "MXWT_RopeC_01", "MXWT_RopeC_02", "MXWT_RopeC_03", "MXWT_M11" }, p = { -14306.54, -1483.62, -14317.89, -1504.2, -14330.27, -1526.68, -14350.02, -1562.51, -14355.95, -1573.28 } },
		{ n = "TRopeC2", w = 24, l = 2, sp = 30, lab = "Rope Lane", t0 = 14.25, low = true, j = { 1, 5.5 }, nd = { "MXWT_J22", "MXWT_RopeC_05", "MXWT_RopeC_04", "MXWT_M11" }, p = { -14405.36, -1662.94, -14389.51, -1634.17, -14369.76, -1598.34, -14355.95, -1573.28 } },
		{ n = "TTar1", w = 24, l = 2, sp = 30, lab = "Tar Lane", t0 = 15, low = true, j = { 1, 3.75 }, nd = { "MXWT_J23", "MXWT_Tar_01", "MXWT_Tar_02", "MXWT_M12" }, p = { -13716.1, -557.2, -13735.44, -592.28, -13756.06, -629.71, -13767.19, -649.9 } },
		{ n = "TTar2", w = 24, l = 2, sp = 30, lab = "Tar Lane", t0 = 14.5, low = true, j = { 1, 4.25 }, nd = { "MXWT_J24", "MXWT_Tar_04", "MXWT_Tar_03", "MXWT_M12" }, p = { -13818.27, -742.6, -13797.3, -704.55, -13776.68, -667.13, -13767.19, -649.9 } },
		{ n = "TNet1", w = 24, l = 2, sp = 30, lab = "Net Lane", t0 = 14.25, low = true, j = { 1, 4.5 }, nd = { "MXWT_J25", "MXWT_Net_01", "MXWT_Net_02", "MXWT_Net_03", "MXWT_M13" }, p = { -13167.11, -576.21, -13183.53, -606.02, -13203.95, -643.08, -13224.37, -680.13, -13240.15, -708.77 } },
		{ n = "TNet2", w = 24, l = 2, sp = 30, lab = "Net Lane", t0 = 15.5, low = true, j = { 1, 2.25 }, nd = { "MXWT_J26", "MXWT_Net_07", "MXWT_Net_06", "MXWT_Net_05", "MXWT_Net_04", "MXWT_M13" }, p = { -13313.2, -841.33, -13301.86, -820.75, -13285.63, -791.29, -13265.21, -754.24, -13244.79, -717.18, -13240.15, -708.77 } },
	}
	ZB.chains, ZB.names = {}, {}
	for _, c in CH do
		local pts = {}
		for i = 1, #c.p, 2 do table.insert(pts, V3(c.p[i], 0, c.p[i + 1])) end
		assert(#pts == #c.nd, "Z1b: " .. c.n .. ": points and nodes differ")
		local js = {}
		for i = 1, #c.j, 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end
		local ch = { name = c.n, kind = "road", width = c.w, lanes = c.l, speed = c.sp, root = "MXWest", district = "NeonHarbor",
			traffic = if c.tr then ZB.Traffic else false, lampStep = if c.w >= 52 then 240 else 300, pts = pts, nodes = c.nd,
			trim0 = c.t0, trim1 = c.t1, lowStart = c.low, stop0 = c.s0, stop1 = c.s1, junctions = js, widths = c.wd }
		table.insert(W.Chains, ch)
		table.insert(ZB.chains, c.n)
		table.insert(ZB.names, { c.n, c.lab })
	end
	-- the district's junctions (where its roads meet one another): name, x, z, kind (cross | tee), the road that runs on
	ZB.junctions = {
		{ "MXWT_J01", -14187.23, -1069.26, "cross", "Broadway" },
		{ "MXWT_J02", -13811.51, -1207.96, "cross", "Broadway" },
		{ "MXWT_J03", -14611.63, -1754.1, "cross", "TL5" },
		{ "MXWT_J04", -14305.55, -2056.12, "cross", "TL5" },
		{ "MXWT_J05", -14491.35, -1581.58, "cross", "TL6" },
		{ "MXWT_J06", -14143.87, -1790.42, "cross", "TL6" },
		{ "MXWT_J07", -14396.37, -1429.41, "cross", "TL7" },
		{ "MXWT_J08", -14736.75, -1933.56, "cross", "TL4" },
		{ "MXWT_J09", -13672.65, -934.53, "cross", "TL8" },
		{ "MXWT_J10", -14411.5, -2230.24, "tee", "TC2N" },
		{ "MXWT_J11", -14015.36, -677.52, "tee", "TC1" },
		{ "MXWT_J12", -13908.86, -422.69, "tee", "TC1" },
		{ "MXWT_J13", -13545.81, -692.17, "tee", "TL9" },
		{ "MXWT_J14", -13247.47, -866.03, "tee", "TL9" },
		{ "MXWT_J15", -14615.03, -767.06, "tee", "Broadway" },
		{ "MXWT_J16", -14808.77, -570.55, "tee", "Broadway" },
		{ "MXWT_J17", -14499.88, -1896.62, "tee", "TL5" },
		{ "MXWT_J18", -14620.19, -2114.93, "tee", "TL4" },
		{ "MXWT_J19", -14333.38, -1718.8, "tee", "TL6" },
		{ "MXWT_J20", -14456.3, -1941.85, "tee", "TL5" },
		{ "MXWT_J21", -14306.54, -1483.62, "tee", "TL7" },
		{ "MXWT_J22", -14405.36, -1662.94, "tee", "TL6" },
		{ "MXWT_J23", -13716.1, -557.2, "tee", "TL9" },
		{ "MXWT_J24", -13818.27, -742.6, "tee", "TL8" },
		{ "MXWT_J25", -13167.11, -576.21, "tee", "TL10" },
		{ "MXWT_J26", -13313.2, -841.33, "tee", "TL9" },
	}
	ZB.fiveWay = "MXW_m13906_m1504"
	-- BROADWAY's gates (the quest finds them itself: the middle of each WDiag* chain's longest box deck; listed for the
	-- report and 72's check): chain, x, z
	ZB.gates = {
		{ "WDiagT1", -14703, -673.19 },
		{ "WDiagT2", -14418.88, -924.56 },
		{ "WDiagT3", -14090.36, -1110.22 },
		{ "WDiagT4", -13767.59, -1216.38 },
		{ "WDiagT5", -13417.17, -1329.22 },
	}
	-- 5. THE BLOCKS (72_district_NH.lua): id, kind (court | yard | carpark | garden | square | pocket), the kerb (the decks'
	-- edges) and the lot (inside the sidewalk ring)
	ZB.blocks = {
		{ id = "B01", kind = "pocket", kerb = { -14846.99, -574.55, -14848, -573.82, -14863.72, -563.28, -14879.8, -553.29, -14896.41, -543.75, -14962, -507.61, -14962, -604, -14936.13, -604, -14920.57, -602.9, -14905.73, -599.72, -14891.08, -594.35 }, lot = { -14869.83, -576.04, -14871.32, -575.04, -14886.98, -565.31, -14903.27, -555.95, -14950, -530.2, -14950, -596, -14936.41, -596, -14921.69, -594.96, -14907.95, -592.02, -14894.1, -586.94 } },
		{ id = "B02", kind = "pocket", kerb = { -14468.34, -1580.05, -14459.36, -1589.29, -14446.8, -1601.15, -14405.58, -1638.46, -14326.22, -1494.46, -14327.74, -1493.77, -14345.2, -1484.85, -14362.22, -1475.13, -14378.77, -1464.63, -14391.3, -1455.84, -14449.28, -1551.77, -14453.67, -1558.77, -14458.29, -1565.62 }, lot = { -14452.83, -1578.79, -14450.94, -1580.74, -14438.65, -1592.34, -14405.72, -1622.15, -14339.18, -1501.4, -14350.91, -1495.41, -14368.41, -1485.42, -14385.44, -1474.61, -14387.68, -1473.04, -14439.06, -1558.06, -14443.61, -1565.31, -14448.39, -1572.41 } },
		{ id = "B03", kind = "square", kerb = { -14113.42, -1775.02, -14029.78, -1780.97, -14015.35, -1781.74, -14000.9, -1782, -13932, -1782, -13932, -1545.66, -13969.94, -1573.77, -13982.39, -1583.63, -13993.96, -1594.07, -14004.83, -1605.24, -14014.96, -1617.08, -14024.31, -1629.55, -14033, -1642.84 }, lot = { -14092.94, -1764.44, -14029.03, -1769, -14014.92, -1769.75, -14000.8, -1770, -13946, -1770, -13946, -1570.97, -13962.64, -1583.3, -13974.63, -1592.8, -13985.63, -1602.72, -13995.96, -1613.33, -14005.59, -1624.59, -14014.48, -1636.44, -14022.85, -1649.25 } },
		{ id = "B04", kind = "garden", kerb = { -14517.42, -1903.58, -14522.56, -1897.26, -14610.8, -1784.38, -14715.24, -1934.18, -14639.41, -2057.42, -14630.71, -2070.94, -14621.6, -2083.96, -14618.82, -2087.6 }, lot = { -14529.11, -1908.22, -14531.94, -1904.74, -14610.25, -1804.57, -14700.89, -1934.59, -14629.25, -2051.03, -14620.75, -2064.25, -14617.58, -2068.77 } },
		{ id = "B05", kind = "garden", kerb = { -13986.96, -657.59, -13986.3, -657.56, -13965.12, -658.39, -13944.09, -661.16, -13923.41, -665.83, -13903.23, -672.36, -13884.11, -680.54, -13871.42, -686.67, -13853.09, -696.3, -13835.19, -707.3, -13818.91, -718.89, -13734.45, -565.63, -13788.98, -522.41, -13800.51, -513.6, -13812.21, -505.31, -13824.33, -497.35, -13896.66, -451.68, -13899.13, -461.02, -13905.32, -479, -13912.69, -496.17, -13958.07, -591.99, -13959.45, -594.95, -13960.79, -597.94 }, lot = { -13968.87, -646.24, -13964.09, -646.43, -13941.98, -649.33, -13920.23, -654.24, -13899.01, -661.11, -13879.14, -669.61, -13866.02, -675.95, -13847.15, -685.86, -13828.56, -697.29, -13819.64, -703.64, -13746.68, -571.25, -13796.35, -531.88, -13807.62, -523.27, -13818.97, -515.22, -13830.83, -507.43, -13889.63, -470.31, -13894.12, -483.33, -13901.75, -501.11, -13947.21, -597.08, -13948.53, -599.93, -13949.81, -602.8 } },
		{ id = "B06", kind = "yard", kerb = { -14486.1, -1885.04, -14474.87, -1897.96, -14464.57, -1908.87, -14456.3, -1916.99, -14352.19, -1728.06, -14358.88, -1723.72, -14375.2, -1712.04, -14390.97, -1699.63, -14405.99, -1686.64, -14471.24, -1627.58, -14484.64, -1614.93, -14489.31, -1610.12, -14589.26, -1753.49, -14494.4, -1874.82 }, lot = { -14476.91, -1877.32, -14465.98, -1889.9, -14456.21, -1900.24, -14364.72, -1734.23, -14365.64, -1733.64, -14382.41, -1721.64, -14398.61, -1708.89, -14413.95, -1695.63, -14479.39, -1636.39, -14487.59, -1628.64, -14574.35, -1753.08, -14485.02, -1867.34 } },
		{ id = "B07", kind = "yard", kerb = { -13800.08, -734.45, -13786.51, -747.19, -13772.41, -762.35, -13741.96, -797.4, -13730.04, -811.72, -13718.64, -826.7, -13707.88, -842.15, -13697.91, -857.89, -13674.01, -897.46, -13653.46, -856.99, -13568.72, -696.98, -13715.38, -580.74 }, lot = { -13788.08, -729.25, -13778, -738.72, -13763.48, -754.33, -13732.81, -789.62, -13720.65, -804.25, -13708.93, -819.63, -13697.89, -835.51, -13687.7, -851.58, -13674.92, -872.75, -13664.11, -851.47, -13584, -700.18, -13714.89, -596.44 } },
		{ id = "B08", kind = "garden", kerb = { -14438.32, -1934.09, -14401.54, -1968.87, -14387.35, -1981.68, -14372.73, -1993.67, -14357.56, -2004.96, -14341.88, -2015.52, -14325.72, -2025.34, -14312.33, -2032.64, -14173.17, -1803.95, -14184.28, -1801.78, -14203.26, -1797.11, -14221.98, -1791.51, -14240.41, -1785.01, -14258.5, -1777.63, -14276.01, -1769.46, -14307.15, -1754.01, -14324.74, -1744.76, -14331.73, -1740.66 }, lot = { -14426.33, -1928.91, -14393.4, -1960.05, -14379.52, -1972.58, -14365.34, -1984.21, -14350.62, -1995.16, -14335.41, -2005.41, -14319.73, -2014.94, -14316.63, -2016.63, -14192.23, -1812.18, -14206.41, -1808.69, -14225.69, -1802.93, -14244.67, -1796.23, -14263.31, -1788.63, -14281.22, -1780.27, -14312.6, -1764.69, -14330.58, -1755.25, -14334.85, -1762.9 } },
		{ id = "B09", kind = "garden", kerb = { -14758.26, -1932.95, -14763.56, -1924.34, -14772.25, -1910.82, -14781.37, -1897.8, -14790.99, -1885.15, -14801.22, -1872.76, -14819.74, -1851.2, -14831.79, -1839.4, -14845.05, -1830.28, -14859.67, -1823.56, -14875.23, -1819.45, -14892.04, -1818, -14962, -1818, -14962, -2078, -14898.88, -2078, -14883.88, -2076.55, -14870.27, -2072.51, -14857.68, -2065.94, -14846.58, -2057.09, -14836.81, -2045.61 }, lot = { -14772.61, -1932.54, -14773.72, -1930.73, -14782.21, -1917.51, -14791.06, -1904.88, -14800.4, -1892.61, -14810.4, -1880.49, -14828.51, -1859.41, -14839.45, -1848.7, -14851, -1840.75, -14863.74, -1834.9, -14877.3, -1831.32, -14892.56, -1830, -14950, -1830, -14950, -2066, -14899.45, -2066, -14886.18, -2064.72, -14874.79, -2061.34, -14864.26, -2055.84, -14854.97, -2048.43, -14846.33, -2038.27 } },
		{ id = "B10", kind = "carpark", kerb = { -14331.07, -2063.42, -14343.69, -2056.55, -14361.3, -2045.85, -14378.38, -2034.34, -14394.91, -2022.04, -14410.83, -2008.97, -14425.97, -1995.31, -14478.7, -1945.45, -14490.27, -1934.08, -14500.73, -1923.02, -14602.63, -2107.93, -14601.74, -2109.01, -14580.83, -2133.35, -14568.61, -2146.55, -14555.69, -2158.58, -14541.92, -2169.62, -14527.36, -2179.61, -14511.82, -2188.67, -14503.12, -2193.32, -14487.4, -2200.68, -14471.45, -2206.22, -14455.01, -2210.06, -14438.26, -2212.17, -14427.64, -2212.39, -14421.68, -2212.33 }, lot = { -14347.86, -2067.94, -14349.68, -2066.95, -14367.77, -2055.96, -14385.32, -2044.13, -14402.3, -2031.49, -14418.66, -2018.07, -14434.12, -2004.13, -14487.02, -1954.09, -14498.84, -1942.49, -14501.04, -1940.16, -14590.89, -2103.22, -14571.87, -2125.36, -14560.1, -2138.07, -14547.84, -2149.5, -14534.76, -2159.98, -14520.94, -2169.47, -14505.97, -2178.19, -14497.74, -2182.59, -14482.88, -2189.55, -14468.11, -2194.68, -14452.89, -2198.23, -14437.39, -2200.18, -14428.44, -2200.37 } },
		{ id = "B11", kind = "yard", kerb = { -13780.87, -1187.36, -13627.43, -1216.79, -13607.36, -1221.01, -13587.22, -1225.98, -13567.26, -1231.64, -13547.52, -1238, -13528.01, -1245.05, -13508.76, -1252.77, -13489.79, -1261.16, -13471.13, -1270.21, -13452.99, -1279.79, -13387, -1316.16, -13387, -1226, -13430.27, -1226, -13451.06, -1224.22, -13472, -1218.72, -13491.69, -1209.75, -13509.56, -1197.55, -13524.55, -1183.02, -13562.33, -1139.53, -13574.25, -1125.21, -13585.66, -1110.23, -13596.41, -1094.78, -13606.38, -1079.04, -13671.28, -971.59 }, lot = { -13762, -1176.73, -13624.68, -1203.07, -13604.24, -1207.36, -13583.63, -1212.44, -13563.2, -1218.24, -13543, -1224.75, -13523.03, -1231.96, -13503.32, -1239.87, -13483.91, -1248.46, -13464.8, -1257.72, -13446.34, -1267.47, -13399, -1293.56, -13399, -1238, -13430.78, -1238, -13453.11, -1236.09, -13476.04, -1230.07, -13497.6, -1220.24, -13517.18, -1206.88, -13533.27, -1191.28, -13571.48, -1147.31, -13583.64, -1132.68, -13595.36, -1117.29, -13606.41, -1101.42, -13616.59, -1085.35, -13670.38, -996.31 } },
		{ id = "B12", kind = "carpark", kerb = { -14323.92, -1703.48, -14307.24, -1713.29, -14290.77, -1721.94, -14260.4, -1737.02, -14244.08, -1744.63, -14227.61, -1751.35, -14210.84, -1757.27, -14193.79, -1762.36, -14176.52, -1766.62, -14159.06, -1770.02, -14153.06, -1770.9, -14063.45, -1623.63, -14053.81, -1608.89, -14043.07, -1594.56, -14031.43, -1580.96, -14018.94, -1568.13, -14005.65, -1556.13, -13991.84, -1545.19, -13960.53, -1522, -13997.43, -1522, -14015.2, -1522.39, -14032.92, -1523.55, -14140.48, -1532.98, -14159.88, -1534.08, -14179.58, -1533.99, -14199.25, -1532.7, -14218.79, -1530.21, -14238.15, -1526.52, -14257.24, -1521.66, -14276, -1515.64, -14294.11, -1508.58, -14304.22, -1504.27, -14387.29, -1655.01, -14382.14, -1659.67, -14368.05, -1671.85, -14353.58, -1683.24, -14338.6, -1693.96 }, lot = { -14317.61, -1693.27, -14301.41, -1702.8, -14285.31, -1711.26, -14255.19, -1726.21, -14239.27, -1733.63, -14223.34, -1740.13, -14207.12, -1745.85, -14190.64, -1750.78, -14173.93, -1754.89, -14159.13, -1757.79, -14073.6, -1617.23, -14063.65, -1602, -14052.44, -1587.05, -14040.3, -1572.86, -14027.27, -1559.48, -14013.4, -1546.96, -13999.14, -1535.66, -13996.89, -1534, -13997.3, -1534, -14014.67, -1534.38, -14032.01, -1535.52, -14139.62, -1544.95, -14159.57, -1546.08, -14180, -1545.99, -14200.4, -1544.65, -14220.67, -1542.06, -14240.75, -1538.24, -14260.56, -1533.2, -14280.02, -1526.95, -14298.64, -1519.69, -14302.65, -1517.99, -14375.25, -1649.73, -14374.19, -1650.69, -14360.41, -1662.59, -14346.38, -1673.65, -14331.84, -1684.04 } },
		{ id = "B13", kind = "carpark", kerb = { -14634, -1754.71, -14708.66, -1659.22, -14718.25, -1647.42, -14728.16, -1636.11, -14738.49, -1625.17, -14749.35, -1614.52, -14806.19, -1560.76, -14820.22, -1549.07, -14835.14, -1539.55, -14851.14, -1531.98, -14867.96, -1526.48, -14885.34, -1523.15, -14903.57, -1522, -14962, -1522, -14962, -1782, -14890.49, -1782, -14869.04, -1783.85, -14847.47, -1789.55, -14827.2, -1798.86, -14808.83, -1811.5, -14793.45, -1826.57, -14773.69, -1849.57, -14762.77, -1862.79, -14752.29, -1876.57, -14742.35, -1890.76, -14735.87, -1900.83 }, lot = { -14648.91, -1755.12, -14718.04, -1666.7, -14727.42, -1655.16, -14737.04, -1644.18, -14747.06, -1633.58, -14757.67, -1623.16, -14814.16, -1569.74, -14827.32, -1558.78, -14840.96, -1550.07, -14855.58, -1543.15, -14870.96, -1538.13, -14886.85, -1535.08, -14903.95, -1534, -14950, -1534, -14950, -1770, -14889.97, -1770, -14866.98, -1771.98, -14843.41, -1778.21, -14821.25, -1788.39, -14801.17, -1802.21, -14784.68, -1818.35, -14764.51, -1841.84, -14753.37, -1855.33, -14742.59, -1869.49, -14735.61, -1879.47 } },
		{ id = "B14", kind = "carpark", kerb = { -14279.72, -2048.3, -14271.57, -2052.02, -14255.12, -2058.98, -14238.54, -2064.92, -14221.66, -2069.93, -14204.52, -2073.98, -14187.18, -2077.06, -14169.69, -2079.16, -14152.12, -2080.28, -14134.25, -2080.42, -14020.62, -2078.09, -14016.18, -2078.02, -14011.75, -2078, -13932, -2078, -13932, -1818, -14001.22, -1818, -14016.63, -1817.73, -14032.02, -1816.9, -14126.54, -1810.17, -14134.36, -1809.42 }, lot = { -14262.38, -2042.88, -14250.75, -2047.8, -14234.81, -2053.51, -14218.57, -2058.33, -14202.09, -2062.22, -14185.41, -2065.18, -14168.59, -2067.21, -14151.69, -2068.28, -14134.33, -2068.42, -14020.83, -2066.09, -14016.31, -2066.02, -14011.78, -2066, -13946, -2066, -13946, -1830, -14001.33, -1830, -14017.06, -1829.72, -14032.76, -1828.88, -14127.54, -1822.13, -14128.02, -1822.09 } },
		{ id = "B15", kind = "garden", kerb = { -13652.07, -933.77, -13575.77, -1060.09, -13566.41, -1074.85, -13556.55, -1089.03, -13546.08, -1102.78, -13534.9, -1116.21, -13498.38, -1158.25, -13486.72, -1169.55, -13473.95, -1178.27, -13459.87, -1184.69, -13444.91, -1188.61, -13428.73, -1190, -13387, -1190, -13387, -1147.07, -13386, -1126.38, -13382.95, -1105.46, -13377.9, -1084.92, -13370.89, -1064.97, -13362.17, -1046.18, -13272.98, -875.94, -13296.14, -867.55, -13313.59, -860.81, -13330.9, -853.24, -13347.87, -844.93, -13364.47, -835.89, -13380.5, -826.25, -13484.27, -760.74, -13497.2, -752.25, -13509.95, -743.21, -13522.24, -733.82, -13540.03, -719.72, -13621.5, -873.57 }, lot = { -13638.36, -933.27, -13565.56, -1053.78, -13556.42, -1068.21, -13546.84, -1081.97, -13536.69, -1095.3, -13525.76, -1108.44, -13489.66, -1149.99, -13479.11, -1160.22, -13468.03, -1167.78, -13455.83, -1173.34, -13442.86, -1176.74, -13428.22, -1178, -13399.25, -1178, -13399, -1177.75, -13399, -1146.78, -13397.96, -1125.22, -13394.74, -1103.15, -13389.41, -1081.49, -13382.02, -1060.45, -13372.94, -1040.87, -13289.99, -882.54, -13300.35, -878.79, -13318.16, -871.91, -13335.95, -864.13, -13353.38, -855.59, -13370.44, -846.31, -13386.8, -836.47, -13490.77, -770.83, -13503.97, -762.16, -13517.07, -752.87, -13529.61, -743.29, -13536.18, -738.09, -13610.85, -879.09 } },
		{ id = "B16", kind = "carpark", kerb = { -13805.37, -1235.61, -13867.35, -1357.64, -13874.8, -1374.2, -13880.53, -1390.98, -13884.66, -1408.23, -13887.15, -1425.79, -13888, -1443.92, -13888, -1486, -13387, -1486, -13387, -1375.53, -13477.69, -1325.55, -13494.62, -1316.6, -13511.66, -1308.35, -13528.97, -1300.7, -13546.53, -1293.65, -13564.33, -1287.22, -13582.35, -1281.42, -13600.55, -1276.24, -13618.93, -1271.71, -13637.67, -1267.78 }, lot = { -13799.7, -1250.95, -13856.52, -1362.82, -13863.62, -1378.61, -13868.99, -1394.32, -13872.85, -1410.47, -13875.19, -1426.91, -13876, -1444.21, -13876, -1473.75, -13399, -1474, -13399, -1384.9, -13484.34, -1337.88, -13500.95, -1329.1, -13517.54, -1321.06, -13534.4, -1313.6, -13551.52, -1306.73, -13568.86, -1300.47, -13586.41, -1294.82, -13604.14, -1289.78, -13622.04, -1285.36, -13640.43, -1281.5 } },
		{ id = "B17", kind = "carpark", kerb = { -13293.29, -830.06, -13283.52, -833.83, -13204.22, -862.55, -13188.06, -868.02, -13171.86, -872.76, -13155.48, -876.81, -13138.95, -880.17, -13122.29, -882.83, -13105.53, -884.79, -13088.51, -886.06, -12951.39, -893.42, -12940.51, -893.85, -12929.63, -894, -12849, -894, -12849, -634, -12920.22, -634, -12934.92, -633.6, -12949.82, -632.4, -12964.4, -630.43, -13132.76, -603.03, -13151.36, -599.34, -13164.17, -595.74 }, lot = { -13279.91, -822.36, -13279.31, -822.6, -13200.25, -851.22, -13184.45, -856.57, -13168.74, -861.17, -13152.85, -865.1, -13136.8, -868.36, -13120.64, -870.94, -13104.38, -872.85, -13087.74, -874.09, -12950.83, -881.43, -12940.19, -881.86, -12929.55, -882, -12861, -882, -12861, -646, -12920.39, -646, -12935.57, -645.59, -12951.11, -644.34, -12966.17, -642.3, -13134.89, -614.84, -13154.16, -611.02, -13162.2, -608.76 } },
		{ id = "B18", kind = "court", kerb = { -14962, -1486, -14902.43, -1486, -14880.8, -1487.37, -14858.95, -1491.56, -14837.8, -1498.46, -14817.69, -1507.98, -14798.93, -1519.95, -14782.27, -1533.82, -14724.37, -1588.59, -14712.79, -1599.96, -14701.54, -1611.87, -14690.73, -1624.19, -14680.51, -1636.78, -14612.46, -1723.82, -14514.17, -1582.83, -14708.22, -1355.99, -14719.72, -1343.11, -14731.63, -1330.86, -14744.19, -1319, -14805.02, -1263.94, -14817.24, -1254, -14830.04, -1245.65, -14843.64, -1238.69, -14857.9, -1233.19, -14872.65, -1229.23, -14887.74, -1226.83, -14903.47, -1226, -14962, -1226 }, lot = { -14950, -1474, -14902.05, -1474, -14879.28, -1475.44, -14855.94, -1479.91, -14833.35, -1487.29, -14811.87, -1497.45, -14791.84, -1510.24, -14774.3, -1524.84, -14716.04, -1579.95, -14704.22, -1591.55, -14692.66, -1603.79, -14681.56, -1616.45, -14671.12, -1629.3, -14613.01, -1703.63, -14529.32, -1583.58, -14717.25, -1363.89, -14728.5, -1351.29, -14740.06, -1339.41, -14752.34, -1327.81, -14812.84, -1273.05, -14824.32, -1263.7, -14836.06, -1256.04, -14848.54, -1249.66, -14861.62, -1244.62, -14875.16, -1240.98, -14889, -1238.78, -14903.79, -1238, -14950, -1238 } },
		{ id = "B19", kind = "court", kerb = { -13161.72, -559.03, -13142.97, -564.3, -13126.36, -567.6, -12959.09, -594.82, -12945.96, -596.6, -12932.99, -597.64, -12919.74, -598, -12849, -598, -12849, -338, -13351, -338, -13351, -401.82, -13349.83, -417.13, -13346.52, -431.42, -13341.07, -445.05, -13333.63, -457.69, -13324.36, -469.06, -13313.47, -478.89, -13300.65, -487.34, -13205.49, -540.15, -13190.33, -547.88, -13174.96, -554.44 }, lot = { -13158.12, -547.58, -13140.18, -552.62, -13124.23, -555.79, -12957.32, -582.95, -12944.67, -584.66, -12932.34, -585.66, -12919.58, -586, -12861, -586, -12861, -350, -13339, -350, -13339, -401.36, -13337.94, -415.31, -13335.03, -427.82, -13330.27, -439.75, -13323.75, -450.81, -13315.64, -460.77, -13306.1, -469.38, -13294.42, -477.07, -13199.84, -529.55, -13185.24, -537.01, -13170.64, -543.24 } },
		{ id = "B20", kind = "court", kerb = { -14962, -448.23, -14870.91, -498.43, -14853.12, -508.64, -14835.5, -519.59, -14818.28, -531.14, -14801.47, -543.29, -14785.09, -556.02, -14769.17, -569.32, -14753.72, -583.16, -14738.76, -597.53, -14724.48, -612.25, -14615.55, -728.48, -14481.73, -466.29, -14474.25, -449.75, -14468.5, -432.98, -14464.36, -415.75, -14461.86, -398.2, -14461, -380.08, -14461, -338, -14962, -338 }, lot = { -14950, -438.86, -14864.05, -486.23, -14845.94, -496.62, -14827.91, -507.83, -14810.28, -519.66, -14793.07, -532.09, -14776.31, -545.12, -14760.01, -558.73, -14744.2, -572.89, -14728.89, -587.6, -14714.34, -602.59, -14617.51, -705.92, -14492.55, -461.08, -14485.42, -445.32, -14480.04, -429.63, -14476.16, -413.5, -14473.82, -397.07, -14473, -379.79, -14473, -350.25, -14950, -350 } },
		{ id = "B21", kind = "court", kerb = { -14962, -1190, -14902.53, -1190, -14883.96, -1190.98, -14865.13, -1193.97, -14846.72, -1198.92, -14828.93, -1205.78, -14811.95, -1214.46, -14795.98, -1224.88, -14781.56, -1236.61, -14719.75, -1292.56, -14706.36, -1305.21, -14693.38, -1318.56, -14681.11, -1332.3, -14492.9, -1552.32, -14487.99, -1545.28, -14483.86, -1539.15, -14479.94, -1532.9, -14419.77, -1433.34, -14425.25, -1428.67, -14439.42, -1415.43, -14484.93, -1370.87, -14497.55, -1357.98, -14509.75, -1344.44, -14521.37, -1330.41, -14532.29, -1316.06, -14709.3, -1073, -14719.54, -1059.54, -14730.21, -1046.66, -14741.41, -1034.23, -14753.24, -1022.15, -14807.17, -969.35, -14820.95, -957.49, -14835.66, -947.83, -14851.49, -940.14, -14868.17, -934.56, -14885.44, -931.17, -14903.58, -930, -14962, -930 }, lot = { -14950, -1178, -14902.21, -1178, -14882.7, -1179.03, -14862.62, -1182.22, -14842.99, -1187.5, -14824.02, -1194.81, -14805.93, -1204.07, -14788.9, -1215.17, -14773.74, -1227.51, -14711.6, -1283.75, -14697.93, -1296.66, -14684.6, -1310.38, -14672.07, -1324.41, -14493.94, -1532.64, -14490.16, -1526.61, -14435.25, -1435.75, -14447.71, -1424.1, -14493.41, -1379.35, -14506.29, -1366.2, -14518.83, -1352.29, -14530.77, -1337.87, -14541.92, -1323.22, -14718.93, -1080.16, -14728.94, -1067, -14739.29, -1054.5, -14750.16, -1042.45, -14761.73, -1030.64, -14815.29, -978.19, -14828.19, -967.09, -14841.6, -958.29, -14856.03, -951.28, -14871.24, -946.19, -14886.99, -943.1, -14903.97, -942, -14950, -942 } },
		{ id = "B22", kind = "court", kerb = { -13932, -2114, -14011.66, -2114, -14015.82, -2114.02, -14019.97, -2114.09, -14134.02, -2116.42, -14153.4, -2116.27, -14172.99, -2115.02, -14192.48, -2112.68, -14211.81, -2109.24, -14230.92, -2104.73, -14249.74, -2099.15, -14268.22, -2092.53, -14286.06, -2084.98, -14298.57, -2079.27, -14401.64, -2248.65, -14410.05, -2264.35, -14416.52, -2280.43, -14421.2, -2297.11, -14424.03, -2314.2, -14425, -2331.99, -14425, -2374, -13932, -2374 }, lot = { -13946, -2126, -14011.63, -2126, -14015.69, -2126.02, -14019.76, -2126.08, -14133.94, -2128.42, -14153.83, -2128.27, -14174.09, -2126.98, -14194.25, -2124.55, -14214.24, -2121, -14234, -2116.33, -14253.47, -2110.56, -14272.58, -2103.71, -14290.89, -2095.97, -14293.86, -2094.61, -14391.21, -2254.61, -14399.17, -2269.44, -14405.14, -2284.3, -14409.47, -2299.72, -14412.08, -2315.51, -14413, -2332.32, -14413, -2361.75, -13946, -2362 } },
		{ id = "B23", kind = "court", kerb = { -12849, -930, -12929.87, -930, -12941.48, -929.84, -12953.08, -929.38, -13090.82, -921.99, -13108.96, -920.64, -13127.22, -918.5, -13145.38, -915.6, -13163.39, -911.94, -13181.24, -907.52, -13198.89, -902.36, -13216.12, -896.53, -13238.82, -888.31, -13329.88, -1062.12, -13337.5, -1078.54, -13343.36, -1095.21, -13347.58, -1112.37, -13350.13, -1129.85, -13351, -1147.93, -13351, -1190, -12849, -1190 }, lot = { -12861, -942, -12929.95, -942, -12941.8, -941.84, -12953.64, -941.37, -13091.58, -933.97, -13110.11, -932.58, -13128.87, -930.39, -13147.52, -927.41, -13166.03, -923.65, -13184.37, -919.11, -13202.5, -913.81, -13220.09, -907.85, -13233.06, -903.16, -13319.12, -1067.43, -13326.37, -1083.07, -13331.84, -1098.64, -13335.79, -1114.67, -13338.17, -1131.01, -13339, -1148.22, -13339, -1177.75, -12861, -1178 } },
		{ id = "B24", kind = "court", kerb = { -14442.11, -2247.96, -14461.37, -2245.54, -14481.47, -2240.85, -14500.98, -2234.08, -14519.25, -2225.52, -14529.37, -2220.11, -14546.64, -2210.05, -14563.39, -2198.54, -14579.25, -2185.83, -14594.12, -2171.98, -14607.7, -2157.32, -14629.28, -2132.2, -14640.19, -2118.98, -14650.68, -2105.19, -14660.61, -2091.01, -14669.88, -2076.59, -14737.69, -1966.38, -14808.27, -2067.62, -14821.41, -2083.06, -14837.94, -2096.25, -14856.69, -2106.03, -14876.96, -2112.05, -14897.14, -2114, -14962, -2114, -14962, -2374, -14461, -2374, -14461, -2331.01, -14459.87, -2310.27, -14456.39, -2289.29, -14450.65, -2268.81, -14442.71, -2249.09 }, lot = { -14459.2, -2257.91, -14463.49, -2257.37, -14484.82, -2252.39, -14505.51, -2245.21, -14524.62, -2236.25, -14535.22, -2230.59, -14553.07, -2220.19, -14570.55, -2208.19, -14587.1, -2194.92, -14602.62, -2180.46, -14616.65, -2165.3, -14638.46, -2139.93, -14649.59, -2126.43, -14660.37, -2112.27, -14670.58, -2097.7, -14680.04, -2082.98, -14738.32, -1988.26, -14798.76, -2074.96, -14813.02, -2091.72, -14831.36, -2106.35, -14852.16, -2117.21, -14874.66, -2123.89, -14896.57, -2126, -14950, -2126, -14950, -2362, -14473, -2362, -14473, -2330.68, -14471.81, -2308.96, -14468.13, -2286.68, -14462.03, -2264.94 } },
		{ id = "B25", kind = "garden", kerb = { -14181.13, -1100.17, -14187.18, -1113.94, -14194.29, -1128.83, -14202.36, -1143.22, -14372.64, -1424.96, -14358.78, -1434.68, -14343.64, -1444.29, -14328.08, -1453.18, -14312.11, -1461.33, -14295.6, -1468.82, -14280.51, -1475.24, -14263.95, -1481.7, -14247.29, -1487.05, -14230.33, -1491.36, -14213.14, -1494.64, -14195.78, -1496.85, -14178.32, -1498, -14160.82, -1498.08, -14143.08, -1497.07, -14035.67, -1487.66, -14016.77, -1486.41, -13997.83, -1486, -13924, -1486, -13924, -1443.08, -13923.03, -1422.4, -13920.06, -1401.49, -13915.14, -1380.95, -13908.32, -1360.97, -13899.83, -1342.09, -13842.09, -1228.41, -13848.98, -1227, -13867.49, -1222.69, -13885.88, -1217.89, -13904.14, -1212.62, -13922.26, -1206.87, -13940.22, -1200.65, -13958.01, -1193.96, -13975.46, -1186.87 }, lot = { -14175.7, -1117.65, -14176.26, -1118.95, -14183.63, -1134.36, -14191.99, -1149.26, -14356.57, -1421.57, -14352.11, -1424.7, -14337.45, -1434.01, -14322.37, -1442.62, -14306.9, -1450.52, -14290.77, -1457.83, -14275.98, -1464.13, -14259.94, -1470.38, -14243.97, -1475.51, -14227.73, -1479.64, -14211.26, -1482.78, -14194.63, -1484.9, -14177.9, -1486, -14161.14, -1486.08, -14143.94, -1485.1, -14036.59, -1475.69, -14017.29, -1474.42, -13997.96, -1474, -13936, -1474, -13936, -1442.79, -13934.99, -1421.28, -13931.86, -1399.25, -13926.68, -1377.61, -13919.49, -1356.55, -13910.65, -1336.91, -13860.74, -1238.63, -13870.84, -1236.28, -13889.59, -1231.39, -13908.2, -1226.02, -13926.67, -1220.16, -13944.97, -1213.82, -13963.11, -1207, -13980.81, -1199.81 } },
		{ id = "B26", kind = "carpark", kerb = { -14160.24, -1052.55, -13955.57, -1138.82, -13939.07, -1145.53, -13922.55, -1151.74, -13905.88, -1157.51, -13889.06, -1162.85, -13872.11, -1167.74, -13855.03, -1172.19, -13837.85, -1176.2, -13820.4, -1179.78, -13817.66, -1180.31, -13693.22, -935.28, -13728.52, -876.84, -13737.88, -862.08, -13747.74, -847.89, -13758.21, -834.15, -13769.39, -820.72, -13799.18, -786.42, -13812.04, -772.6, -13825.58, -759.88, -13839.95, -748.11, -13855.08, -737.33, -13870.91, -727.6, -13887.62, -718.82, -13899.03, -713.31, -13915.88, -706.1, -13932.93, -700.58, -13950.41, -696.64, -13968.18, -694.3, -13986.09, -693.59, -13997, -694.16, -14003.21, -694.63 }, lot = { -14143.55, -1044.39, -13950.22, -1125.89, -13933.97, -1132.49, -13917.8, -1138.57, -13901.47, -1144.22, -13885, -1149.45, -13868.4, -1154.24, -13851.68, -1158.6, -13834.85, -1162.52, -13823.29, -1164.89, -13706.93, -935.79, -13738.73, -883.15, -13747.87, -868.72, -13757.45, -854.96, -13767.6, -841.62, -13778.53, -828.49, -13808.11, -794.44, -13820.55, -781.06, -13833.5, -768.9, -13847.24, -757.64, -13861.71, -747.34, -13876.84, -738.04, -13893.02, -729.54, -13904, -724.24, -13920.1, -717.35, -13936.11, -712.17, -13952.52, -708.46, -13969.2, -706.27, -13986.02, -705.6, -13995.12, -706.07 } },
		{ id = "B27", kind = "court", kerb = { -13889.67, -413.52, -13804.84, -467.08, -13791.91, -475.57, -13779.16, -484.6, -13766.87, -494, -13500.13, -705.41, -13488.61, -714.21, -13476.91, -722.51, -13464.78, -730.47, -13361.61, -795.6, -13346.58, -804.65, -13331.35, -812.94, -13315.77, -820.56, -13312.37, -814.96, -13187.42, -588.22, -13187.94, -588.04, -13205.59, -580.51, -13222.41, -571.93, -13319.31, -518.16, -13335.57, -507.45, -13350.52, -493.94, -13363.26, -478.32, -13373.49, -460.95, -13380.96, -442.23, -13385.52, -422.6, -13387, -403.18, -13387, -338, -13882.18, -338, -13887.98, -385.89, -13888.69, -405.09 }, lot = { -13876.88, -407.41, -13798.35, -456.99, -13785.15, -465.65, -13772.05, -474.94, -13759.5, -484.52, -13492.76, -695.93, -13481.49, -704.55, -13470.14, -712.59, -13458.28, -720.38, -13355.31, -785.39, -13340.62, -794.23, -13325.84, -802.27, -13316.92, -806.64, -13200.66, -595.66, -13210.68, -591.39, -13228.05, -582.52, -13325.53, -528.43, -13342.93, -516.96, -13359.25, -502.23, -13373.14, -485.19, -13384.29, -466.25, -13392.45, -445.83, -13397.42, -424.42, -13399, -403.64, -13399, -350, -13871.63, -350, -13875.97, -385.79, -13876.72, -406.01 } },
		{ id = "B28", kind = "court", kerb = { -14762.11, -648.14, -14775.45, -634.4, -14789.09, -621.28, -14803.19, -608.65, -14817.72, -596.52, -14824.9, -590.94, -14882.02, -616.59, -14899.04, -622.84, -14917.19, -626.73, -14935.28, -628, -14962, -628, -14962, -894, -14902.42, -894, -14880.79, -895.4, -14858.96, -899.68, -14837.85, -906.74, -14817.84, -916.46, -14799.24, -928.68, -14782.81, -942.81, -14727.79, -996.69, -14715.17, -1009.58, -14702.97, -1023.11, -14691.34, -1037.15, -14680.42, -1051.5, -14503.41, -1294.56, -14493.17, -1308.02, -14482.5, -1320.9, -14471.31, -1333.32, -14459.47, -1345.41, -14414.53, -1389.41, -14401.28, -1401.8, -14400.9, -1402.12, -14233.48, -1125.1, -14226.27, -1112.24, -14219.91, -1098.94, -14214.09, -1085.68, -14224.26, -1080.91, -14241.26, -1072.4, -14258.02, -1063.44, -14274.54, -1054.05, -14290.82, -1044.23, -14306.83, -1033.99, -14322.42, -1023.43, -14513.29, -890.49, -14528.6, -879.52, -14543.76, -868.06, -14558.61, -856.2, -14573.15, -843.95, -14587.36, -831.33, -14601.24, -818.34, -14614.77, -805, -14627.83, -791.42 }, lot = { -14772.24, -657.8, -14785.32, -644.32, -14798.62, -631.55, -14812.35, -619.24, -14826.5, -607.43, -14832.21, -602.99, -14879, -624, -14896.82, -630.54, -14916.07, -634.67, -14935, -636, -14950, -636, -14950, -882, -14902.03, -882, -14879.25, -883.47, -14855.89, -888.06, -14833.31, -895.61, -14811.9, -906.01, -14792, -919.08, -14774.69, -933.97, -14719.3, -988.2, -14706.42, -1001.36, -14693.89, -1015.26, -14681.94, -1029.68, -14670.8, -1044.33, -14493.78, -1287.4, -14483.77, -1300.56, -14473.42, -1313.05, -14462.56, -1325.11, -14450.99, -1336.92, -14406.23, -1380.74, -14403.53, -1383.27, -14243.85, -1119.06, -14236.92, -1106.72, -14230.82, -1093.94, -14230.58, -1093.4, -14247.69, -1084.83, -14264.78, -1075.71, -14281.62, -1066.14, -14298.21, -1056.13, -14314.53, -1045.69, -14330.35, -1034.97, -14521.37, -901.93, -14536.9, -890.8, -14552.35, -879.11, -14567.49, -867.02, -14582.31, -854.54, -14596.79, -841.68, -14610.94, -828.44, -14624.73, -814.84, -14637.98, -801.06 } },
		{ id = "B29", kind = "court", kerb = { -14589.38, -756.39, -14577.77, -768.45, -14565.2, -780.85, -14552.32, -792.9, -14539.13, -804.62, -14525.63, -815.99, -14511.85, -827, -14497.77, -837.64, -14483.29, -848.02, -14292.98, -980.57, -14278.23, -990.56, -14263.37, -1000.06, -14248.26, -1009.18, -14232.92, -1017.9, -14217.36, -1026.21, -14201.58, -1034.11, -14193.19, -1038.05, -13993.7, -583.36, -13992.2, -580.01, -13990.66, -576.69, -13945.51, -481.36, -13938.92, -466.02, -13933.59, -450.55, -13929.42, -434.73, -13926.67, -420, -13924.61, -402.34, -13924.01, -385.96, -13929.82, -338, -14425, -338, -14425, -380.92, -14425.98, -401.6, -14428.96, -422.51, -14433.9, -443.05, -14440.75, -463.03, -14449.28, -481.89 }, lot = { -14573.84, -752.34, -14567.8, -758.62, -14555.5, -770.75, -14542.89, -782.56, -14529.97, -794.03, -14516.76, -805.16, -14503.25, -815.94, -14489.47, -826.37, -14475.21, -836.58, -14285.06, -969.03, -14270.53, -978.86, -14255.98, -988.17, -14241.19, -997.1, -14226.16, -1005.63, -14210.92, -1013.78, -14198.4, -1020.05, -14004.67, -578.5, -14003.12, -575.03, -14001.52, -571.6, -13956.45, -476.43, -13950.13, -461.7, -13945.08, -447.06, -13941.14, -432.1, -13938.54, -418.2, -13936.59, -401.42, -13936.02, -385.91, -13940.37, -350, -14413, -350, -14413, -381.21, -14414.02, -402.73, -14417.16, -424.77, -14422.36, -446.41, -14429.58, -467.46, -14438.46, -487.1 } },
	}
	-- the sidewalk ring's pieces (each four corners; 0.8 top, 2 deep, as the city's), the pavings' triangles (their edges 4
	-- under the sidewalks), the gardens' grass (terrain: W.height), the car parks' bays (painted lines)
	ZB.walks = {
		{ -14879.83, -553.28, -14962, -507.71, -14950, -530.38, -14887.03, -565.29 },
		{ -14962, -507.71, -14962, -604, -14950, -596, -14950, -530.38 },
		{ -14962, -604, -14936.13, -604, -14936.41, -596, -14950, -596 },
		{ -14936.13, -604, -14920.57, -602.9, -14921.69, -594.96, -14936.41, -596 },
		{ -14920.57, -602.9, -14905.73, -599.72, -14907.95, -592.02, -14921.69, -594.96 },
		{ -14905.73, -599.72, -14891.08, -594.35, -14894.1, -586.94, -14907.95, -592.02 },
		{ -14891.08, -594.35, -14847.02, -574.56, -14869.02, -575.68, -14894.1, -586.94 },
		{ -14468.25, -1579.84, -14459.36, -1589.27, -14450.94, -1580.71, -14452.86, -1578.68 },
		{ -14459.36, -1589.27, -14405.54, -1638.4, -14405.66, -1622.04, -14450.94, -1580.71 },
		{ -14405.54, -1638.4, -14366.46, -1567.49, -14373.47, -1563.63, -14405.66, -1622.04 },
		{ -14366.98, -1567.2, -14326.58, -1494.44, -14339.06, -1501.19, -14373.47, -1563.63 },
		{ -14326.58, -1494.44, -14345.32, -1485.47, -14350.64, -1495.57, -14339.06, -1501.19 },
		{ -14345.04, -1484.95, -14362.22, -1475.13, -14368.41, -1485.42, -14350.64, -1495.57 },
		{ -14362.22, -1475.13, -14378.93, -1464.53, -14385.71, -1474.45, -14368.41, -1485.42 },
		{ -14379.25, -1464.99, -14391.03, -1456.12, -14387.66, -1473.01, -14385.71, -1474.45 },
		{ -14391.03, -1456.12, -14428.56, -1518.56, -14418.77, -1524.49, -14387.66, -1473.01 },
		{ -14429.04, -1518.27, -14453.66, -1558.77, -14443.6, -1565.31, -14418.77, -1524.49 },
		{ -14453.66, -1558.77, -14468.25, -1579.84, -14452.86, -1578.68, -14443.6, -1565.31 },
		{ -14113.15, -1774.61, -14015.31, -1781.74, -14014.86, -1769.74, -14092.67, -1764.07 },
		{ -14015.31, -1781.74, -13932, -1781.94, -13946, -1769.9, -14014.86, -1769.74 },
		{ -13932, -1781.94, -13932, -1545.94, -13946, -1571.41, -13946, -1769.9 },
		{ -13932, -1545.94, -13982.34, -1583.62, -13974.55, -1592.78, -13946, -1571.41 },
		{ -13982.34, -1583.62, -14005.02, -1605.46, -13996.28, -1613.7, -13974.55, -1592.78 },
		{ -14005.02, -1605.46, -14014.81, -1616.9, -14005.33, -1624.28, -13996.28, -1613.7 },
		{ -14014.81, -1616.9, -14030.53, -1639.09, -14020.5, -1645.69, -14005.33, -1624.28 },
		{ -14030.53, -1639.09, -14113.15, -1774.61, -14092.67, -1764.07, -14020.5, -1645.69 },
		{ -14517.37, -1903.49, -14610.78, -1784.36, -14610.22, -1804.53, -14529.03, -1908.07 },
		{ -14610.78, -1784.36, -14660.53, -1855.7, -14650.68, -1862.57, -14610.22, -1804.53 },
		{ -14660.53, -1855.7, -14715.24, -1934.18, -14700.89, -1934.59, -14650.68, -1862.57 },
		{ -14715.24, -1934.18, -14639.5, -2057.27, -14629.4, -2050.78, -14700.89, -1934.59 },
		{ -14618.79, -2087.53, -14570.54, -1999.99, -14577.55, -1996.13, -14617.86, -2069.27 },
		{ -14570.54, -1999.99, -14517.37, -1903.49, -14529.03, -1908.07, -14577.55, -1996.13 },
		{ -13965.12, -658.39, -13944.09, -661.16, -13941.98, -649.33, -13964.09, -646.43 },
		{ -13944.09, -661.16, -13923.41, -665.83, -13920.23, -654.24, -13941.98, -649.33 },
		{ -13923.41, -665.83, -13903.23, -672.36, -13899.01, -661.11, -13920.23, -654.24 },
		{ -13903.23, -672.36, -13883.95, -680.61, -13878.86, -669.73, -13899.01, -661.11 },
		{ -13883.95, -680.61, -13853.19, -696.23, -13847.32, -685.75, -13878.86, -669.73 },
		{ -13853.19, -696.23, -13834.97, -707.43, -13828.2, -697.51, -13847.32, -685.75 },
		{ -13834.53, -706.78, -13819.2, -718.58, -13819.77, -703.88, -13828.2, -697.51 },
		{ -13819.2, -718.58, -13778.38, -643.73, -13784.7, -640.25, -13819.77, -703.88 },
		{ -13777.7, -644.11, -13734.45, -565.63, -13746.68, -571.25, -13784.7, -640.25 },
		{ -13734.45, -565.63, -13788.85, -522.51, -13796.14, -532.05, -13746.68, -571.25 },
		{ -13788.85, -522.51, -13812.23, -505.3, -13819.01, -515.21, -13796.14, -532.05 },
		{ -13812.23, -505.3, -13896.04, -452.14, -13887.5, -471.77, -13819.01, -515.21 },
		{ -13899.13, -461.02, -13905.41, -479.27, -13894.27, -483.78, -13887.64, -464.51 },
		{ -13905.41, -479.27, -13959.43, -594.91, -13948.5, -599.86, -13894.27, -483.78 },
		{ -13959.43, -594.91, -13986.94, -657.58, -13968, -644.29, -13948.5, -599.86 },
		{ -14486.1, -1885.02, -14464.48, -1908.95, -14455.85, -1900.6, -14476.92, -1877.28 },
		{ -14456.25, -1916.89, -14405.35, -1824.54, -14412.36, -1820.67, -14456.21, -1900.25 },
		{ -14405.35, -1824.54, -14352.07, -1727.84, -14364.52, -1733.87, -14412.36, -1820.67 },
		{ -14352.07, -1727.84, -14375.04, -1712.17, -14382.15, -1721.85, -14364.52, -1733.87 },
		{ -14375.04, -1712.17, -14391.04, -1699.57, -14398.73, -1708.79, -14382.15, -1721.85 },
		{ -14391.04, -1699.57, -14417.38, -1676.34, -14425.4, -1685.27, -14398.73, -1708.79 },
		{ -14417.38, -1676.34, -14484.63, -1614.95, -14493.06, -1623.51, -14425.4, -1685.27 },
		{ -14489.26, -1610.04, -14536.73, -1678.13, -14526.88, -1685, -14487.86, -1629.02 },
		{ -14536.73, -1678.13, -14589.25, -1753.47, -14574.33, -1753.05, -14526.88, -1685 },
		{ -14589.25, -1753.47, -14486.1, -1885.02, -14476.92, -1877.28, -14574.33, -1753.05 },
		{ -13800.21, -734.7, -13786.6, -747.09, -13778.16, -738.55, -13788.18, -729.43 },
		{ -13786.6, -747.09, -13772.41, -762.35, -13763.48, -754.33, -13778.16, -738.55 },
		{ -13772.41, -762.35, -13741.83, -797.54, -13732.6, -789.87, -13763.48, -754.33 },
		{ -13741.83, -797.54, -13718.63, -826.69, -13708.92, -819.62, -13732.6, -789.87 },
		{ -13718.63, -826.69, -13698.01, -857.73, -13687.87, -851.3, -13708.92, -819.62 },
		{ -13698.01, -857.73, -13673.86, -897.7, -13674.67, -873.14, -13687.87, -851.3 },
		{ -13673.86, -897.7, -13625.76, -804.7, -13636.4, -799.13, -13674.67, -873.14 },
		{ -13625.76, -804.7, -13568.72, -696.98, -13584, -700.18, -13636.4, -799.13 },
		{ -13568.72, -696.98, -13715.38, -580.74, -13714.89, -596.44, -13584, -700.18 },
		{ -13715.38, -580.74, -13756.68, -655.69, -13749.67, -659.55, -13714.89, -596.44 },
		{ -13756.68, -655.69, -13800.21, -734.7, -13788.18, -729.43, -13749.67, -659.55 },
		{ -14438.32, -1934.09, -14401.7, -1968.72, -14393.66, -1959.81, -14426.33, -1928.91 },
		{ -14401.7, -1968.72, -14372.72, -1993.66, -14365.32, -1984.19, -14393.66, -1959.81 },
		{ -14372.72, -1993.66, -14341.7, -2015.63, -14335.11, -2005.6, -14365.32, -1984.19 },
		{ -14341.7, -2015.63, -14325.87, -2025.25, -14319.97, -2014.79, -14335.11, -2005.6 },
		{ -14325.87, -2025.25, -14312.18, -2032.38, -14316.59, -2016.55, -14319.97, -2014.79 },
		{ -14312.18, -2032.38, -14240.09, -1913.91, -14250.34, -1907.68, -14316.59, -2016.55 },
		{ -14240.09, -1913.91, -14173.03, -1803.71, -14192.47, -1812.57, -14250.34, -1907.68 },
		{ -14184.07, -1801.83, -14203.47, -1797.05, -14206.76, -1808.6, -14186.52, -1813.59 },
		{ -14203.47, -1797.05, -14240.21, -1785.1, -14244.34, -1796.37, -14206.76, -1808.6 },
		{ -14240.21, -1785.1, -14258.63, -1777.57, -14263.53, -1788.54, -14244.34, -1796.37 },
		{ -14258.63, -1777.57, -14307.28, -1753.95, -14312.82, -1764.59, -14263.53, -1788.54 },
		{ -14307.28, -1753.95, -14331.59, -1740.4, -14330.39, -1754.81, -14312.82, -1764.59 },
		{ -14331.59, -1740.4, -14384.33, -1836.12, -14377.33, -1839.98, -14330.39, -1754.81 },
		{ -14384.33, -1836.12, -14438.32, -1934.09, -14426.33, -1928.91, -14377.33, -1839.98 },
		{ -14758.44, -1933.2, -14781.46, -1897.7, -14791.22, -1904.7, -14772.9, -1932.96 },
		{ -14781.46, -1897.7, -14801.34, -1872.62, -14810.6, -1880.26, -14791.22, -1904.7 },
		{ -14801.34, -1872.62, -14819.74, -1851.2, -14828.51, -1859.41, -14810.6, -1880.26 },
		{ -14819.74, -1851.2, -14831.79, -1839.4, -14839.45, -1848.7, -14828.51, -1859.41 },
		{ -14831.79, -1839.4, -14845.05, -1830.28, -14851, -1840.75, -14839.45, -1848.7 },
		{ -14845.05, -1830.28, -14859.67, -1823.56, -14863.74, -1834.9, -14851, -1840.75 },
		{ -14859.67, -1823.56, -14875.23, -1819.45, -14877.3, -1831.32, -14863.74, -1834.9 },
		{ -14875.23, -1819.45, -14892.04, -1818, -14892.56, -1830, -14877.3, -1831.32 },
		{ -14892.04, -1818, -14962, -1818, -14950, -1830, -14892.56, -1830 },
		{ -14962, -1818, -14962, -2078, -14950, -2066, -14950, -1830 },
		{ -14962, -2078, -14898.88, -2078, -14899.45, -2066, -14950, -2066 },
		{ -14898.88, -2078, -14883.88, -2076.55, -14886.18, -2064.72, -14899.45, -2066 },
		{ -14883.88, -2076.55, -14870.27, -2072.51, -14874.79, -2061.34, -14886.18, -2064.72 },
		{ -14870.27, -2072.51, -14857.68, -2065.94, -14864.26, -2055.84, -14874.79, -2061.34 },
		{ -14857.68, -2065.94, -14846.58, -2057.09, -14854.97, -2048.43, -14864.26, -2055.84 },
		{ -14846.58, -2057.09, -14836.81, -2045.61, -14846.33, -2038.27, -14854.97, -2048.43 },
		{ -14836.81, -2045.61, -14758.44, -1933.2, -14772.9, -1932.96, -14846.33, -2038.27 },
		{ -14330.93, -2063.2, -14343.54, -2056.64, -14349.44, -2067.1, -14347.85, -2067.92 },
		{ -14343.54, -2056.64, -14361.48, -2045.74, -14368.07, -2055.78, -14349.44, -2067.1 },
		{ -14361.48, -2045.74, -14394.91, -2022.05, -14402.31, -2031.51, -14368.07, -2055.78 },
		{ -14394.91, -2022.05, -14425.82, -1995.46, -14433.86, -2004.37, -14402.31, -2031.51 },
		{ -14425.82, -1995.46, -14468.73, -1954.87, -14477.02, -1963.55, -14433.86, -2004.37 },
		{ -14468.73, -1954.87, -14490.36, -1934, -14498.99, -1942.35, -14477.02, -1963.55 },
		{ -14490.78, -1934.4, -14500.57, -1923.29, -14501.01, -1940.11, -14498.99, -1942.35 },
		{ -14500.57, -1923.29, -14549.02, -2011.85, -14542.52, -2015.43, -14501.01, -1940.11 },
		{ -14549.52, -2011.57, -14602.58, -2107.84, -14590.84, -2103.12, -14542.52, -2015.43 },
		{ -14602.58, -2107.84, -14580.8, -2133.37, -14571.83, -2125.4, -14590.84, -2103.12 },
		{ -14580.8, -2133.37, -14568.61, -2146.55, -14560.1, -2138.07, -14571.83, -2125.4 },
		{ -14568.61, -2146.55, -14555.69, -2158.58, -14547.84, -2149.5, -14560.1, -2138.07 },
		{ -14555.69, -2158.58, -14541.92, -2169.62, -14534.76, -2159.98, -14547.84, -2149.5 },
		{ -14541.92, -2169.62, -14527.36, -2179.61, -14520.94, -2169.47, -14534.76, -2159.98 },
		{ -14527.36, -2179.61, -14512.08, -2188.52, -14506.41, -2177.94, -14520.94, -2169.47 },
		{ -14512.08, -2188.52, -14487.24, -2200.74, -14482.61, -2189.65, -14506.41, -2177.94 },
		{ -14487.24, -2200.74, -14471.45, -2206.22, -14468.11, -2194.68, -14482.61, -2189.65 },
		{ -14471.45, -2206.22, -14455.01, -2210.06, -14452.89, -2198.23, -14468.11, -2194.68 },
		{ -14455.01, -2210.06, -14438.42, -2212.15, -14437.64, -2200.15, -14452.89, -2198.23 },
		{ -14438.42, -2212.15, -14421.6, -2212.2, -14428.33, -2200.18, -14437.64, -2200.15 },
		{ -14421.6, -2212.2, -14330.93, -2063.2, -14347.85, -2067.92, -14428.33, -2200.18 },
		{ -13780.87, -1187.36, -13716, -1199.8, -13713.35, -1186.06, -13762, -1176.73 },
		{ -13716, -1199.8, -13607.31, -1221.01, -13604.17, -1207.35, -13713.35, -1186.06 },
		{ -13607.31, -1221.01, -13567.26, -1231.63, -13563.2, -1218.23, -13604.17, -1207.35 },
		{ -13567.26, -1231.63, -13528.22, -1244.96, -13523.35, -1231.83, -13563.2, -1218.23 },
		{ -13528.22, -1244.96, -13508.55, -1252.86, -13503, -1240, -13523.35, -1231.83 },
		{ -13508.55, -1252.86, -13471.15, -1270.18, -13464.84, -1257.68, -13503, -1240 },
		{ -13471.15, -1270.18, -13387, -1316.26, -13399, -1293.73, -13464.84, -1257.68 },
		{ -13387, -1316.26, -13387, -1226, -13399, -1238, -13399, -1293.73 },
		{ -13387, -1226, -13430.27, -1226, -13430.78, -1238, -13399, -1238 },
		{ -13430.27, -1226, -13451.06, -1224.22, -13453.11, -1236.09, -13430.78, -1238 },
		{ -13451.06, -1224.22, -13472, -1218.72, -13476.04, -1230.07, -13453.11, -1236.09 },
		{ -13472, -1218.72, -13491.69, -1209.75, -13497.6, -1220.24, -13476.04, -1230.07 },
		{ -13491.69, -1209.75, -13509.56, -1197.55, -13517.18, -1206.88, -13497.6, -1220.24 },
		{ -13509.56, -1197.55, -13524.55, -1183.02, -13533.27, -1191.28, -13517.18, -1206.88 },
		{ -13524.55, -1183.02, -13562.46, -1139.39, -13571.69, -1147.06, -13533.27, -1191.28 },
		{ -13562.46, -1139.39, -13585.67, -1110.24, -13595.38, -1117.31, -13571.69, -1147.06 },
		{ -13585.67, -1110.24, -13606.28, -1079.2, -13616.42, -1085.63, -13595.38, -1117.31 },
		{ -13606.28, -1079.2, -13671.28, -971.59, -13670.38, -996.31, -13616.42, -1085.63 },
		{ -13671.28, -971.59, -13726.03, -1079.39, -13715.33, -1084.83, -13670.38, -996.31 },
		{ -13726.03, -1079.39, -13780.87, -1187.36, -13762, -1176.73, -13715.33, -1084.83 },
		{ -14323.91, -1703.47, -14290.64, -1722, -14285.09, -1711.36, -14317.6, -1693.25 },
		{ -14290.64, -1722, -14243.95, -1744.68, -14239.05, -1733.72, -14285.09, -1711.36 },
		{ -14243.95, -1744.68, -14227.81, -1751.27, -14223.68, -1740, -14239.05, -1733.72 },
		{ -14227.81, -1751.27, -14193.58, -1762.41, -14190.28, -1750.87, -14223.68, -1740 },
		{ -14193.58, -1762.41, -14176.73, -1766.56, -14174.29, -1754.81, -14190.28, -1750.87 },
		{ -14176.73, -1766.56, -14152.88, -1770.62, -14158.89, -1757.43, -14174.29, -1754.81 },
		{ -14152.88, -1770.62, -14060.62, -1619.28, -14070.65, -1612.68, -14158.89, -1757.43 },
		{ -14060.62, -1619.28, -14043.23, -1594.74, -14052.7, -1587.36, -14070.65, -1612.68 },
		{ -14043.23, -1594.74, -14031.24, -1580.73, -14039.98, -1572.49, -14052.7, -1587.36 },
		{ -14031.24, -1580.73, -14005.7, -1556.14, -14013.48, -1546.98, -14039.98, -1572.49 },
		{ -14005.7, -1556.14, -13960.35, -1522.2, -13996.59, -1534.33, -14013.48, -1546.98 },
		{ -13960.35, -1522.2, -14015.19, -1522.4, -14014.66, -1534.4, -13996.59, -1534.33 },
		{ -14015.19, -1522.4, -14140.79, -1533, -14140.12, -1544.99, -14014.66, -1534.4 },
		{ -14140.79, -1533, -14179.31, -1534.01, -14179.55, -1546.02, -14140.12, -1544.99 },
		{ -14179.31, -1534.01, -14199.52, -1532.68, -14200.86, -1544.62, -14179.55, -1546.02 },
		{ -14199.52, -1532.68, -14238.15, -1526.55, -14240.76, -1538.28, -14200.86, -1544.62 },
		{ -14238.15, -1526.55, -14275.91, -1515.69, -14279.86, -1527.04, -14240.76, -1538.28 },
		{ -14275.91, -1515.69, -14304.12, -1504.08, -14302.5, -1517.72, -14279.86, -1527.04 },
		{ -14304.12, -1504.08, -14345.44, -1579.07, -14338.44, -1582.93, -14302.5, -1517.72 },
		{ -14345.44, -1579.07, -14387.24, -1654.92, -14375.16, -1649.57, -14338.44, -1582.93 },
		{ -14387.24, -1654.92, -14367.98, -1671.91, -14360.29, -1662.69, -14375.16, -1649.57 },
		{ -14367.98, -1671.91, -14353.74, -1683.12, -14346.64, -1673.44, -14360.29, -1662.69 },
		{ -14353.74, -1683.12, -14323.91, -1703.47, -14317.6, -1693.25, -14346.64, -1673.44 },
		{ -14634, -1754.71, -14708.56, -1659.35, -14717.87, -1666.92, -14648.91, -1755.12 },
		{ -14708.56, -1659.35, -14728.17, -1636.11, -14737.05, -1644.19, -14717.87, -1666.92 },
		{ -14728.17, -1636.11, -14749.47, -1614.4, -14757.88, -1622.96, -14737.05, -1644.19 },
		{ -14749.47, -1614.4, -14806.19, -1560.76, -14814.16, -1569.74, -14757.88, -1622.96 },
		{ -14806.19, -1560.76, -14820.22, -1549.07, -14827.32, -1558.78, -14814.16, -1569.74 },
		{ -14820.22, -1549.07, -14835.14, -1539.55, -14840.96, -1550.07, -14827.32, -1558.78 },
		{ -14835.14, -1539.55, -14851.14, -1531.98, -14855.58, -1543.15, -14840.96, -1550.07 },
		{ -14851.14, -1531.98, -14867.96, -1526.48, -14870.96, -1538.13, -14855.58, -1543.15 },
		{ -14867.96, -1526.48, -14885.34, -1523.15, -14886.85, -1535.08, -14870.96, -1538.13 },
		{ -14885.34, -1523.15, -14903.57, -1522, -14903.95, -1534, -14886.85, -1535.08 },
		{ -14903.57, -1522, -14962, -1522, -14950, -1534, -14903.95, -1534 },
		{ -14962, -1522, -14962, -1782, -14950, -1770, -14950, -1534 },
		{ -14962, -1782, -14890.49, -1782, -14889.97, -1770, -14950, -1770 },
		{ -14890.49, -1782, -14869.04, -1783.85, -14866.98, -1771.98, -14889.97, -1770 },
		{ -14869.04, -1783.85, -14847.47, -1789.55, -14843.41, -1778.21, -14866.98, -1771.98 },
		{ -14847.47, -1789.55, -14827.2, -1798.86, -14821.25, -1788.39, -14843.41, -1778.21 },
		{ -14827.2, -1798.86, -14808.83, -1811.5, -14801.17, -1802.21, -14821.25, -1788.39 },
		{ -14808.83, -1811.5, -14793.45, -1826.57, -14784.68, -1818.35, -14801.17, -1802.21 },
		{ -14793.45, -1826.57, -14773.57, -1849.7, -14764.31, -1842.06, -14784.68, -1818.35 },
		{ -14773.57, -1849.7, -14752.19, -1876.67, -14742.43, -1869.67, -14764.31, -1842.06 },
		{ -14751.55, -1876.21, -14736.2, -1900.52, -14735.85, -1879.82, -14742.43, -1869.67 },
		{ -14736.2, -1900.52, -14690.71, -1834.66, -14699.9, -1828.25, -14735.85, -1879.82 },
		{ -14690.06, -1835.12, -14634, -1754.71, -14648.91, -1755.12, -14699.9, -1828.25 },
		{ -14279.56, -2048.03, -14254.95, -2059.04, -14250.47, -2047.9, -14262.23, -2042.64 },
		{ -14254.95, -2059.04, -14238.78, -2064.84, -14235.21, -2053.37, -14250.47, -2047.9 },
		{ -14238.78, -2064.84, -14204.51, -2073.95, -14202.08, -2062.18, -14235.21, -2053.37 },
		{ -14204.51, -2073.95, -14169.69, -2079.14, -14168.59, -2067.17, -14202.08, -2062.18 },
		{ -14169.69, -2079.14, -14134, -2080.41, -14133.91, -2068.41, -14168.59, -2067.17 },
		{ -14134, -2080.41, -14016.18, -2078.02, -14016.31, -2066.02, -14133.91, -2068.41 },
		{ -14016.18, -2078.02, -13932, -2078.01, -13946, -2066.01, -14016.31, -2066.02 },
		{ -13932, -2078.01, -13932, -1817.94, -13946, -1829.9, -13946, -2066.01 },
		{ -13932, -1817.94, -14016.67, -1817.73, -14017.12, -1829.73, -13946, -1829.9 },
		{ -14016.67, -1817.73, -14134.21, -1809.17, -14127.77, -1821.67, -14017.12, -1829.73 },
		{ -14134.21, -1809.17, -14209.33, -1932.63, -14199.08, -1938.87, -14127.77, -1821.67 },
		{ -14209.33, -1932.63, -14279.56, -2048.03, -14262.23, -2042.64, -14199.08, -1938.87 },
		{ -13652.03, -933.84, -13575.87, -1059.93, -13565.73, -1053.5, -13638.28, -933.39 },
		{ -13575.87, -1059.93, -13556.54, -1089.03, -13546.83, -1081.96, -13565.73, -1053.5 },
		{ -13556.54, -1089.03, -13534.78, -1116.36, -13525.55, -1108.68, -13546.83, -1081.96 },
		{ -13534.78, -1116.36, -13498.38, -1158.25, -13489.66, -1149.99, -13525.55, -1108.68 },
		{ -13498.38, -1158.25, -13486.72, -1169.55, -13479.11, -1160.22, -13489.66, -1149.99 },
		{ -13486.72, -1169.55, -13473.95, -1178.27, -13468.03, -1167.78, -13479.11, -1160.22 },
		{ -13473.95, -1178.27, -13459.87, -1184.69, -13455.83, -1173.34, -13468.03, -1167.78 },
		{ -13459.87, -1184.69, -13444.91, -1188.61, -13442.86, -1176.74, -13455.83, -1173.34 },
		{ -13444.91, -1188.61, -13428.73, -1190, -13428.22, -1178, -13442.86, -1176.74 },
		{ -13428.73, -1190, -13387, -1190, -13399, -1178, -13428.22, -1178 },
		{ -13387, -1190, -13387, -1147.07, -13399, -1146.78, -13399, -1178 },
		{ -13387, -1147.07, -13386, -1126.38, -13397.96, -1125.22, -13399, -1146.78 },
		{ -13386, -1126.38, -13382.95, -1105.46, -13394.74, -1103.15, -13397.96, -1125.22 },
		{ -13382.95, -1105.46, -13377.9, -1084.92, -13389.41, -1081.49, -13394.74, -1103.15 },
		{ -13377.9, -1084.92, -13370.89, -1064.97, -13382.02, -1060.45, -13389.41, -1081.49 },
		{ -13370.89, -1064.97, -13362.17, -1046.18, -13372.94, -1040.87, -13382.02, -1060.45 },
		{ -13362.17, -1046.18, -13272.87, -875.72, -13289.8, -882.17, -13372.94, -1040.87 },
		{ -13272.87, -875.72, -13320.2, -857.93, -13324.87, -868.99, -13289.8, -882.17 },
		{ -13320.2, -857.93, -13347.74, -845, -13353.17, -855.71, -13324.87, -868.99 },
		{ -13347.74, -845, -13364.62, -835.81, -13370.68, -846.18, -13353.17, -855.71 },
		{ -13364.62, -835.81, -13484.39, -760.67, -13490.96, -770.71, -13370.68, -846.18 },
		{ -13484.39, -760.67, -13509.92, -743.24, -13517.02, -752.92, -13490.96, -770.71 },
		{ -13509.92, -743.24, -13539.98, -719.63, -13536.1, -737.94, -13517.02, -752.92 },
		{ -13539.98, -719.63, -13593.87, -821.39, -13583.24, -826.95, -13536.1, -737.94 },
		{ -13593.87, -821.39, -13652.03, -933.84, -13638.28, -933.39, -13583.24, -826.95 },
		{ -13725.88, -1250.86, -13805.37, -1235.61, -13799.7, -1250.95, -13728.54, -1264.6 },
		{ -13805.37, -1235.61, -13867.35, -1357.64, -13856.52, -1362.82, -13799.7, -1250.95 },
		{ -13867.35, -1357.64, -13874.8, -1374.2, -13863.62, -1378.61, -13856.52, -1362.82 },
		{ -13874.8, -1374.2, -13880.53, -1390.98, -13868.99, -1394.32, -13863.62, -1378.61 },
		{ -13880.53, -1390.98, -13884.66, -1408.23, -13872.85, -1410.47, -13868.99, -1394.32 },
		{ -13884.66, -1408.23, -13887.15, -1425.79, -13875.19, -1426.91, -13872.85, -1410.47 },
		{ -13887.15, -1425.79, -13888, -1443.92, -13876, -1444.21, -13875.19, -1426.91 },
		{ -13888, -1443.92, -13888, -1486, -13876, -1474, -13876, -1444.21 },
		{ -13888, -1486, -13387, -1486, -13399, -1474, -13876, -1474 },
		{ -13387, -1486, -13387, -1375.55, -13399, -1384.94, -13399, -1474 },
		{ -13387, -1375.55, -13494.8, -1316.52, -13501.22, -1328.97, -13399, -1384.94 },
		{ -13494.8, -1316.52, -13511.45, -1308.45, -13517.23, -1321.21, -13501.22, -1328.97 },
		{ -13511.45, -1308.45, -13546.54, -1293.66, -13551.52, -1306.75, -13517.23, -1321.21 },
		{ -13546.54, -1293.66, -13582.35, -1281.43, -13586.41, -1294.83, -13551.52, -1306.75 },
		{ -13582.35, -1281.43, -13618.97, -1271.71, -13622.11, -1285.36, -13586.41, -1294.83 },
		{ -13618.97, -1271.71, -13725.88, -1250.86, -13728.54, -1264.6, -13622.11, -1285.36 },
		{ -13293.07, -829.67, -13241.24, -849.14, -13237.09, -837.89, -13279.65, -821.89 },
		{ -13241.24, -849.14, -13204.4, -862.49, -13200.55, -851.12, -13237.09, -837.89 },
		{ -13204.4, -862.49, -13171.86, -872.74, -13168.73, -861.15, -13200.55, -851.12 },
		{ -13171.86, -872.74, -13138.95, -880.16, -13136.8, -868.34, -13168.73, -861.15 },
		{ -13138.95, -880.16, -13105.51, -884.78, -13104.36, -872.83, -13136.8, -868.34 },
		{ -13105.51, -884.78, -12940.49, -893.85, -12940.15, -881.85, -13104.36, -872.83 },
		{ -12940.49, -893.85, -12849, -893.98, -12861, -881.96, -12940.15, -881.85 },
		{ -12849, -893.98, -12849, -634, -12861, -646, -12861, -881.96 },
		{ -12849, -634, -12920.47, -634, -12920.79, -646, -12861, -646 },
		{ -12920.47, -634, -12949.81, -632.42, -12951.09, -644.37, -12920.79, -646 },
		{ -12949.81, -632.42, -13132.74, -603.03, -13134.86, -614.85, -12951.09, -644.37 },
		{ -13132.74, -603.03, -13151.36, -599.34, -13154.16, -611.02, -13134.86, -614.85 },
		{ -13151.36, -599.34, -13164.17, -595.74, -13162.2, -608.76, -13154.16, -611.02 },
		{ -13164.17, -595.74, -13229.64, -714.56, -13222.64, -718.42, -13162.2, -608.76 },
		{ -13229.64, -714.56, -13293.07, -829.67, -13279.65, -821.89, -13222.64, -718.42 },
		{ -14962, -1486, -14902.43, -1486, -14902.05, -1474, -14950, -1474 },
		{ -14902.43, -1486, -14880.8, -1487.37, -14879.28, -1475.44, -14902.05, -1474 },
		{ -14880.8, -1487.37, -14858.95, -1491.56, -14855.94, -1479.91, -14879.28, -1475.44 },
		{ -14858.95, -1491.56, -14837.8, -1498.46, -14833.35, -1487.29, -14855.94, -1479.91 },
		{ -14837.8, -1498.46, -14817.69, -1507.98, -14811.87, -1497.45, -14833.35, -1487.29 },
		{ -14817.69, -1507.98, -14798.93, -1519.95, -14791.84, -1510.24, -14811.87, -1497.45 },
		{ -14798.93, -1519.95, -14782.27, -1533.82, -14774.3, -1524.84, -14791.84, -1510.24 },
		{ -14782.27, -1533.82, -14724.24, -1588.71, -14715.83, -1580.15, -14774.3, -1524.84 },
		{ -14724.24, -1588.71, -14701.53, -1611.86, -14692.65, -1603.78, -14715.83, -1580.15 },
		{ -14701.53, -1611.86, -14680.61, -1636.65, -14671.29, -1629.08, -14692.65, -1603.78 },
		{ -14680.61, -1636.65, -14612.46, -1723.82, -14613.01, -1703.63, -14671.29, -1629.08 },
		{ -14612.46, -1723.82, -14566.26, -1657.54, -14576.1, -1650.68, -14613.01, -1703.63 },
		{ -14566.26, -1657.54, -14514.09, -1582.72, -14529.25, -1583.48, -14576.1, -1650.68 },
		{ -14514.09, -1582.72, -14719.72, -1343.13, -14728.5, -1351.32, -14529.25, -1583.48 },
		{ -14719.72, -1343.13, -14744.34, -1318.87, -14752.58, -1327.59, -14728.5, -1351.32 },
		{ -14744.34, -1318.87, -14805.02, -1263.94, -14812.84, -1273.05, -14752.58, -1327.59 },
		{ -14805.02, -1263.94, -14817.24, -1254, -14824.32, -1263.7, -14812.84, -1273.05 },
		{ -14817.24, -1254, -14830.04, -1245.65, -14836.06, -1256.04, -14824.32, -1263.7 },
		{ -14830.04, -1245.65, -14843.64, -1238.69, -14848.54, -1249.66, -14836.06, -1256.04 },
		{ -14843.64, -1238.69, -14857.9, -1233.19, -14861.62, -1244.62, -14848.54, -1249.66 },
		{ -14857.9, -1233.19, -14872.65, -1229.23, -14875.16, -1240.98, -14861.62, -1244.62 },
		{ -14872.65, -1229.23, -14887.74, -1226.83, -14889, -1238.78, -14875.16, -1240.98 },
		{ -14887.74, -1226.83, -14903.47, -1226, -14903.79, -1238, -14889, -1238.78 },
		{ -14903.47, -1226, -14962, -1226, -14950, -1238, -14903.79, -1238 },
		{ -14962, -1226, -14962, -1486, -14950, -1474, -14950, -1238 },
		{ -13161.39, -559.12, -13142.97, -564.3, -13140.18, -552.62, -13157.58, -547.73 },
		{ -13142.97, -564.3, -13126.38, -567.59, -13124.26, -555.78, -13140.18, -552.62 },
		{ -13126.38, -567.59, -12945.97, -596.57, -12944.7, -584.63, -13124.26, -555.78 },
		{ -12945.97, -596.57, -12919.5, -598, -12919.18, -586, -12944.7, -584.63 },
		{ -12919.5, -598, -12849, -598, -12861, -586, -12919.18, -586 },
		{ -12849, -598, -12849, -338, -12861, -350, -12861, -586 },
		{ -12849, -338, -13351, -338, -13339, -350, -12861, -350 },
		{ -13351, -338, -13351, -401.82, -13339, -401.36, -13339, -350 },
		{ -13351, -401.82, -13349.83, -417.13, -13337.94, -415.31, -13339, -401.36 },
		{ -13349.83, -417.13, -13346.52, -431.42, -13335.03, -427.82, -13337.94, -415.31 },
		{ -13346.52, -431.42, -13341.07, -445.05, -13330.27, -439.75, -13335.03, -427.82 },
		{ -13341.07, -445.05, -13333.63, -457.69, -13323.75, -450.81, -13330.27, -439.75 },
		{ -13333.63, -457.69, -13324.36, -469.06, -13315.64, -460.77, -13323.75, -450.81 },
		{ -13324.36, -469.06, -13313.47, -478.89, -13306.1, -469.38, -13315.64, -460.77 },
		{ -13313.47, -478.89, -13300.65, -487.34, -13294.42, -477.07, -13306.1, -469.38 },
		{ -13300.65, -487.34, -13205.49, -540.15, -13199.84, -529.55, -13294.42, -477.07 },
		{ -13205.49, -540.15, -13190.58, -547.75, -13185.66, -536.79, -13199.84, -529.55 },
		{ -13190.58, -547.75, -13161.39, -559.12, -13157.58, -547.73, -13185.66, -536.79 },
		{ -14962, -448.25, -14853.09, -508.65, -14845.88, -496.63, -14950, -438.9 },
		{ -14853.09, -508.65, -14818.33, -531.1, -14810.36, -519.58, -14845.88, -496.63 },
		{ -14818.33, -531.1, -14792.81, -550.02, -14784.21, -538.97, -14810.36, -519.58 },
		{ -14792.81, -550.02, -14769.1, -569.36, -14759.9, -558.8, -14784.21, -538.97 },
		{ -14769.1, -569.36, -14738.79, -597.49, -14728.92, -587.55, -14759.9, -558.8 },
		{ -14738.79, -597.49, -14662.81, -678.06, -14652.61, -668.47, -14728.92, -587.55 },
		{ -14662.81, -678.06, -14615.55, -728.48, -14617.51, -705.92, -14652.61, -668.47 },
		{ -14615.55, -728.48, -14481.73, -466.29, -14492.55, -461.08, -14617.51, -705.92 },
		{ -14481.73, -466.29, -14474.25, -449.75, -14485.42, -445.32, -14492.55, -461.08 },
		{ -14474.25, -449.75, -14468.5, -432.98, -14480.04, -429.63, -14485.42, -445.32 },
		{ -14468.5, -432.98, -14464.36, -415.75, -14476.16, -413.5, -14480.04, -429.63 },
		{ -14464.36, -415.75, -14461.86, -398.2, -14473.82, -397.07, -14476.16, -413.5 },
		{ -14461.86, -398.2, -14461, -380.08, -14473, -379.79, -14473.82, -397.07 },
		{ -14461, -380.08, -14461, -338, -14473, -350, -14473, -379.79 },
		{ -14461, -338, -14962, -338, -14950, -350, -14473, -350 },
		{ -14962, -338, -14962, -448.25, -14950, -438.9, -14950, -350 },
		{ -14962, -1190, -14902.53, -1190, -14902.21, -1178, -14950, -1178 },
		{ -14902.53, -1190, -14883.96, -1190.98, -14882.7, -1179.03, -14902.21, -1178 },
		{ -14883.96, -1190.98, -14865.13, -1193.97, -14862.62, -1182.22, -14882.7, -1179.03 },
		{ -14865.13, -1193.97, -14846.72, -1198.92, -14842.99, -1187.5, -14862.62, -1182.22 },
		{ -14846.72, -1198.92, -14828.93, -1205.78, -14824.02, -1194.81, -14842.99, -1187.5 },
		{ -14828.93, -1205.78, -14811.95, -1214.46, -14805.93, -1204.07, -14824.02, -1194.81 },
		{ -14811.95, -1214.46, -14795.98, -1224.88, -14788.9, -1215.17, -14805.93, -1204.07 },
		{ -14795.98, -1224.88, -14781.56, -1236.61, -14773.74, -1227.51, -14788.9, -1215.17 },
		{ -14781.56, -1236.61, -14719.61, -1292.69, -14711.37, -1283.96, -14773.74, -1227.51 },
		{ -14719.61, -1292.69, -14693.38, -1318.54, -14684.6, -1310.35, -14711.37, -1283.96 },
		{ -14693.38, -1318.54, -14492.88, -1552.16, -14493.89, -1532.55, -14684.6, -1310.35 },
		{ -14483.87, -1539.15, -14459.82, -1499.6, -14470.08, -1493.38, -14493.94, -1532.61 },
		{ -14460.39, -1499.26, -14420.21, -1433.07, -14435, -1435.34, -14470.08, -1493.38 },
		{ -14420.21, -1433.07, -14439.69, -1416.1, -14447.4, -1424.4, -14435, -1435.34 },
		{ -14439.23, -1415.61, -14485.06, -1370.73, -14493.63, -1379.13, -14447.4, -1424.4 },
		{ -14485.06, -1370.73, -14509.76, -1344.45, -14518.84, -1352.3, -14493.63, -1379.13 },
		{ -14509.76, -1344.45, -14532.17, -1316.22, -14541.72, -1323.49, -14518.84, -1352.3 },
		{ -14532.17, -1316.22, -14719.54, -1059.55, -14728.95, -1067.02, -14541.72, -1323.49 },
		{ -14719.54, -1059.55, -14741.44, -1034.21, -14750.21, -1042.42, -14728.95, -1067.02 },
		{ -14741.44, -1034.21, -14807.19, -969.32, -14815.33, -978.15, -14750.21, -1042.42 },
		{ -14807.19, -969.32, -14820.95, -957.49, -14828.19, -967.09, -14815.33, -978.15 },
		{ -14820.95, -957.49, -14835.66, -947.83, -14841.6, -958.29, -14828.19, -967.09 },
		{ -14835.66, -947.83, -14851.49, -940.14, -14856.03, -951.28, -14841.6, -958.29 },
		{ -14851.49, -940.14, -14868.17, -934.56, -14871.24, -946.19, -14856.03, -951.28 },
		{ -14868.17, -934.56, -14885.44, -931.17, -14886.99, -943.1, -14871.24, -946.19 },
		{ -14885.44, -931.17, -14903.58, -930, -14903.97, -942, -14886.99, -943.1 },
		{ -14903.58, -930, -14962, -930, -14950, -942, -14903.97, -942 },
		{ -14962, -930, -14962, -1190, -14950, -1178, -14950, -942 },
		{ -13932, -2114.01, -14015.82, -2114.02, -14015.69, -2126.02, -13946, -2126.01 },
		{ -14015.82, -2114.02, -14134.28, -2116.42, -14134.37, -2128.43, -14015.69, -2126.02 },
		{ -14134.28, -2116.42, -14172.99, -2115.04, -14174.09, -2127.01, -14134.37, -2128.43 },
		{ -14172.99, -2115.04, -14211.81, -2109.26, -14214.25, -2121.03, -14174.09, -2127.01 },
		{ -14211.81, -2109.26, -14249.5, -2099.24, -14253.07, -2110.71, -14214.25, -2121.03 },
		{ -14249.5, -2099.24, -14268.39, -2092.47, -14272.87, -2103.61, -14253.07, -2110.71 },
		{ -14268.39, -2092.47, -14298.42, -2079.03, -14293.67, -2094.31, -14272.87, -2103.61 },
		{ -14298.42, -2079.03, -14395.96, -2239.33, -14385.6, -2245.39, -14293.67, -2094.31 },
		{ -14395.96, -2239.33, -14410.12, -2264.52, -14399.28, -2269.72, -14385.6, -2245.39 },
		{ -14410.12, -2264.52, -14416.52, -2280.43, -14405.14, -2284.3, -14399.28, -2269.72 },
		{ -14416.52, -2280.43, -14421.2, -2297.11, -14409.47, -2299.72, -14405.14, -2284.3 },
		{ -14421.2, -2297.11, -14424.03, -2314.2, -14412.08, -2315.51, -14409.47, -2299.72 },
		{ -14424.03, -2314.2, -14425, -2331.99, -14413, -2332.32, -14412.08, -2315.51 },
		{ -14425, -2331.99, -14425, -2374, -14413, -2362, -14413, -2332.32 },
		{ -14425, -2374, -13932, -2374, -13946, -2362, -14413, -2362 },
		{ -13932, -2374, -13932, -2114.01, -13946, -2126.01, -13946, -2362 },
		{ -12849, -929.98, -12941.5, -929.85, -12941.84, -941.85, -12861, -941.96 },
		{ -12941.5, -929.85, -13108.97, -920.65, -13110.13, -932.6, -12941.84, -941.85 },
		{ -13108.97, -920.65, -13145.38, -915.61, -13147.52, -927.43, -13110.13, -932.6 },
		{ -13145.38, -915.61, -13181.24, -907.53, -13184.37, -919.13, -13147.52, -927.43 },
		{ -13181.24, -907.53, -13215.94, -896.59, -13219.79, -907.96, -13184.37, -919.13 },
		{ -13215.94, -896.59, -13238.82, -888.31, -13233.06, -903.16, -13219.79, -907.96 },
		{ -13238.82, -888.31, -13329.88, -1062.12, -13319.12, -1067.43, -13233.06, -903.16 },
		{ -13329.88, -1062.12, -13337.5, -1078.54, -13326.37, -1083.07, -13319.12, -1067.43 },
		{ -13337.5, -1078.54, -13343.36, -1095.21, -13331.84, -1098.64, -13326.37, -1083.07 },
		{ -13343.36, -1095.21, -13347.58, -1112.37, -13335.79, -1114.67, -13331.84, -1098.64 },
		{ -13347.58, -1112.37, -13350.13, -1129.85, -13338.17, -1131.01, -13335.79, -1114.67 },
		{ -13350.13, -1129.85, -13351, -1147.93, -13339, -1148.22, -13338.17, -1131.01 },
		{ -13351, -1147.93, -13351, -1190, -13339, -1178, -13339, -1148.22 },
		{ -13351, -1190, -12849, -1190, -12861, -1178, -13339, -1178 },
		{ -12849, -1190, -12849, -929.98, -12861, -941.96, -12861, -1178 },
		{ -14461.37, -2245.54, -14481.47, -2240.85, -14484.82, -2252.39, -14463.49, -2257.37 },
		{ -14481.47, -2240.85, -14501.14, -2234.02, -14505.77, -2245.12, -14484.82, -2252.39 },
		{ -14501.14, -2234.02, -14529.11, -2220.26, -14534.79, -2230.84, -14505.77, -2245.12 },
		{ -14529.11, -2220.26, -14546.64, -2210.05, -14553.07, -2220.19, -14534.79, -2230.84 },
		{ -14546.64, -2210.05, -14563.39, -2198.54, -14570.55, -2208.19, -14553.07, -2220.19 },
		{ -14563.39, -2198.54, -14579.25, -2185.83, -14587.1, -2194.92, -14570.55, -2208.19 },
		{ -14579.25, -2185.83, -14594.12, -2171.98, -14602.62, -2180.46, -14587.1, -2194.92 },
		{ -14594.12, -2171.98, -14607.72, -2157.29, -14616.69, -2165.26, -14602.62, -2180.46 },
		{ -14607.72, -2157.29, -14634.12, -2126.33, -14643.42, -2133.93, -14616.69, -2165.26 },
		{ -14634.12, -2126.33, -14650.71, -2105.16, -14660.43, -2112.21, -14643.42, -2133.93 },
		{ -14650.71, -2105.16, -14669.79, -2076.74, -14679.88, -2083.23, -14660.43, -2112.21 },
		{ -14669.79, -2076.74, -14737.69, -1966.38, -14738.32, -1988.26, -14679.88, -2083.23 },
		{ -14737.69, -1966.38, -14808.27, -2067.62, -14798.76, -2074.96, -14738.32, -1988.26 },
		{ -14808.27, -2067.62, -14821.41, -2083.06, -14813.02, -2091.72, -14798.76, -2074.96 },
		{ -14821.41, -2083.06, -14837.94, -2096.25, -14831.36, -2106.35, -14813.02, -2091.72 },
		{ -14837.94, -2096.25, -14856.69, -2106.03, -14852.16, -2117.21, -14831.36, -2106.35 },
		{ -14856.69, -2106.03, -14876.96, -2112.05, -14874.66, -2123.89, -14852.16, -2117.21 },
		{ -14876.96, -2112.05, -14897.14, -2114, -14896.57, -2126, -14874.66, -2123.89 },
		{ -14897.14, -2114, -14962, -2114, -14950, -2126, -14896.57, -2126 },
		{ -14962, -2114, -14962, -2374, -14950, -2362, -14950, -2126 },
		{ -14962, -2374, -14461, -2374, -14473, -2362, -14950, -2362 },
		{ -14461, -2374, -14461, -2331.01, -14473, -2330.68, -14473, -2362 },
		{ -14461, -2331.01, -14459.87, -2310.27, -14471.81, -2308.96, -14473, -2330.68 },
		{ -14459.87, -2310.27, -14456.39, -2289.29, -14468.13, -2286.68, -14471.81, -2308.96 },
		{ -14456.39, -2289.29, -14450.65, -2268.81, -14462.03, -2264.94, -14468.13, -2286.68 },
		{ -14082.64, -1141.69, -14181.31, -1099.99, -14175.99, -1117.44, -14088.08, -1154.59 },
		{ -14181.31, -1099.99, -14194.3, -1128.89, -14183.64, -1134.45, -14175.99, -1117.44 },
		{ -14194.3, -1128.89, -14273.14, -1260.33, -14262.86, -1266.52, -14183.64, -1134.45 },
		{ -14273.14, -1260.33, -14372.45, -1424.64, -14356.5, -1421.45, -14262.86, -1266.52 },
		{ -14372.45, -1424.64, -14358.62, -1434.78, -14351.85, -1424.87, -14356.5, -1421.45 },
		{ -14358.62, -1434.78, -14343.64, -1444.29, -14337.45, -1434.01, -14351.85, -1424.87 },
		{ -14343.64, -1444.29, -14328.24, -1453.08, -14322.63, -1442.46, -14337.45, -1434.01 },
		{ -14328.24, -1453.08, -14299.18, -1467.18, -14294.27, -1456.23, -14322.63, -1442.46 },
		{ -14299.18, -1467.18, -14264.05, -1481.64, -14260.1, -1470.29, -14294.27, -1456.23 },
		{ -14264.05, -1481.64, -14230.06, -1491.42, -14227.28, -1479.73, -14260.1, -1470.29 },
		{ -14230.06, -1491.42, -14213.41, -1494.59, -14211.71, -1482.69, -14227.28, -1479.73 },
		{ -14213.41, -1494.59, -14178.32, -1497.97, -14177.9, -1485.96, -14211.71, -1482.69 },
		{ -14178.32, -1497.97, -14142.77, -1497.04, -14143.44, -1485.06, -14177.9, -1485.96 },
		{ -14142.77, -1497.04, -14016.77, -1486.4, -14017.3, -1474.41, -14143.44, -1485.06 },
		{ -14016.77, -1486.4, -13924, -1486.07, -13936, -1474.11, -14017.3, -1474.41 },
		{ -13924, -1486.07, -13924, -1443.08, -13936, -1442.79, -13936, -1474.11 },
		{ -13924, -1443.08, -13923.03, -1422.4, -13934.99, -1421.28, -13936, -1442.79 },
		{ -13923.03, -1422.4, -13920.06, -1401.49, -13931.86, -1399.25, -13934.99, -1421.28 },
		{ -13920.06, -1401.49, -13915.14, -1380.95, -13926.68, -1377.61, -13931.86, -1399.25 },
		{ -13915.14, -1380.95, -13908.32, -1360.97, -13919.49, -1356.55, -13926.68, -1377.61 },
		{ -13908.32, -1360.97, -13899.83, -1342.09, -13910.65, -1336.91, -13919.49, -1356.55 },
		{ -13900.35, -1341.84, -13842.44, -1228.38, -13860.65, -1238.45, -13910.65, -1336.91 },
		{ -13842.44, -1228.38, -13867.71, -1223.25, -13870.96, -1236.27, -13860.65, -1238.45 },
		{ -13867.57, -1222.68, -13922.26, -1206.89, -13926.68, -1220.18, -13870.96, -1236.27 },
		{ -13922.26, -1206.89, -13975.14, -1187, -13980.33, -1200.01, -13926.68, -1220.18 },
		{ -13975.14, -1187, -14082.64, -1141.69, -14088.08, -1154.59, -13980.33, -1200.01 },
		{ -14160.2, -1052.46, -14062.42, -1093.78, -14056.97, -1080.88, -14143.52, -1044.31 },
		{ -14062.42, -1093.78, -13955.89, -1138.69, -13950.7, -1125.68, -14056.97, -1080.88 },
		{ -13955.89, -1138.69, -13905.87, -1157.5, -13901.46, -1144.2, -13950.7, -1125.68 },
		{ -13905.87, -1157.5, -13854.96, -1172.2, -13851.56, -1158.61, -13901.46, -1144.2 },
		{ -13854.96, -1172.2, -13817.56, -1180.11, -13823.15, -1164.61, -13851.56, -1158.61 },
		{ -13817.56, -1180.11, -13758.13, -1063.09, -13768.83, -1057.66, -13823.15, -1164.61 },
		{ -13758.13, -1063.09, -13693.22, -935.28, -13706.93, -935.79, -13768.83, -1057.66 },
		{ -13693.22, -935.28, -13728.42, -877, -13738.56, -883.43, -13706.93, -935.79 },
		{ -13728.42, -877, -13747.75, -847.9, -13757.46, -854.97, -13738.56, -883.43 },
		{ -13747.75, -847.9, -13769.51, -820.57, -13778.74, -828.24, -13757.46, -854.97 },
		{ -13769.51, -820.57, -13799.18, -786.42, -13808.11, -794.44, -13778.74, -828.24 },
		{ -13799.18, -786.42, -13811.95, -772.7, -13820.39, -781.24, -13808.11, -794.44 },
		{ -13811.95, -772.7, -13829.78, -756.47, -13837.45, -765.71, -13820.39, -781.24 },
		{ -13829.78, -756.47, -13855.29, -737.2, -13862.07, -747.12, -13837.45, -765.71 },
		{ -13855.29, -737.2, -13870.8, -727.67, -13876.67, -738.14, -13862.07, -747.12 },
		{ -13870.8, -727.67, -13899.19, -713.24, -13904.28, -724.12, -13876.67, -738.14 },
		{ -13899.19, -713.24, -13915.88, -706.1, -13920.1, -717.35, -13904.28, -724.12 },
		{ -13915.88, -706.1, -13932.93, -700.58, -13936.11, -712.17, -13920.1, -717.35 },
		{ -13932.93, -700.58, -13950.41, -696.64, -13952.52, -708.46, -13936.11, -712.17 },
		{ -13950.41, -696.64, -13968.18, -694.3, -13969.2, -706.27, -13952.52, -708.46 },
		{ -13968.18, -694.3, -13985.95, -693.6, -13985.79, -705.61, -13969.2, -706.27 },
		{ -13985.95, -693.6, -14003.26, -694.75, -13995.2, -706.24, -13985.79, -705.61 },
		{ -14003.26, -694.75, -14160.2, -1052.46, -14143.52, -1044.31, -13995.2, -706.24 },
		{ -13889.68, -413.55, -13791.89, -475.57, -13785.11, -465.66, -13876.88, -407.45 },
		{ -13791.89, -475.57, -13767, -493.9, -13759.71, -484.36, -13785.11, -465.66 },
		{ -13767, -493.9, -13704.92, -543.09, -13697.47, -533.69, -13759.71, -484.36 },
		{ -13704.92, -543.09, -13534.66, -678.04, -13527.23, -668.62, -13697.47, -533.69 },
		{ -13534.66, -678.04, -13488.64, -714.18, -13481.54, -704.5, -13527.23, -668.62 },
		{ -13488.64, -714.18, -13464.66, -730.54, -13458.09, -720.5, -13481.54, -704.5 },
		{ -13464.66, -730.54, -13346.43, -804.73, -13340.37, -794.36, -13458.09, -720.5 },
		{ -13346.43, -804.73, -13331.48, -812.87, -13326.05, -802.15, -13340.37, -794.36 },
		{ -13331.48, -812.87, -13315.38, -820.42, -13316.84, -806.48, -13326.05, -802.15 },
		{ -13315.38, -820.42, -13250.66, -702.98, -13257.67, -699.12, -13316.84, -806.48 },
		{ -13251.37, -702.59, -13187.85, -588.13, -13200.51, -595.4, -13257.67, -699.12 },
		{ -13187.85, -588.13, -13205.67, -581.38, -13210.26, -591.61, -13200.51, -595.4 },
		{ -13205.34, -580.64, -13222.41, -571.93, -13228.05, -582.52, -13210.26, -591.61 },
		{ -13222.41, -571.93, -13319.31, -518.16, -13325.53, -528.43, -13228.05, -582.52 },
		{ -13319.31, -518.16, -13335.57, -507.45, -13342.93, -516.96, -13325.53, -528.43 },
		{ -13335.57, -507.45, -13350.52, -493.94, -13359.25, -502.23, -13342.93, -516.96 },
		{ -13350.52, -493.94, -13363.26, -478.32, -13373.14, -485.19, -13359.25, -502.23 },
		{ -13363.26, -478.32, -13373.49, -460.95, -13384.29, -466.25, -13373.14, -485.19 },
		{ -13373.49, -460.95, -13380.96, -442.23, -13392.45, -445.83, -13384.29, -466.25 },
		{ -13380.96, -442.23, -13385.52, -422.6, -13397.42, -424.42, -13392.45, -445.83 },
		{ -13385.52, -422.6, -13387, -403.18, -13399, -403.64, -13397.42, -424.42 },
		{ -13387, -403.18, -13387, -338, -13399, -350, -13399, -403.64 },
		{ -13387, -338, -13882.18, -338, -13871.63, -350, -13399, -350 },
		{ -13882.18, -338, -13887.98, -385.89, -13875.97, -385.79, -13871.63, -350 },
		{ -13887.98, -385.89, -13888.69, -405.09, -13876.72, -406.01, -13875.97, -385.79 },
		{ -13888.69, -405.09, -13889.68, -413.55, -13876.88, -407.45, -13876.72, -406.01 },
		{ -14700.69, -713.67, -14775.43, -634.43, -14785.29, -644.38, -14710.89, -723.26 },
		{ -14775.43, -634.43, -14803.26, -608.61, -14812.46, -619.17, -14785.29, -644.38 },
		{ -14803.26, -608.61, -14824.9, -590.94, -14832.26, -603.01, -14812.46, -619.17 },
		{ -14824.9, -590.94, -14882.02, -616.59, -14879, -624, -14832.26, -603.01 },
		{ -14882.02, -616.59, -14899.04, -622.84, -14896.82, -630.54, -14879, -624 },
		{ -14899.04, -622.84, -14917.19, -626.73, -14916.07, -634.67, -14896.82, -630.54 },
		{ -14917.19, -626.73, -14935.28, -628, -14935, -636, -14916.07, -634.67 },
		{ -14935.28, -628, -14962, -628, -14950, -636, -14935, -636 },
		{ -14962, -628, -14962, -894, -14950, -882, -14950, -636 },
		{ -14962, -894, -14902.42, -894, -14902.03, -882, -14950, -882 },
		{ -14902.42, -894, -14880.79, -895.4, -14879.25, -883.47, -14902.03, -882 },
		{ -14880.79, -895.4, -14858.96, -899.68, -14855.89, -888.06, -14879.25, -883.47 },
		{ -14858.96, -899.68, -14837.85, -906.74, -14833.31, -895.61, -14855.89, -888.06 },
		{ -14837.85, -906.74, -14817.84, -916.46, -14811.9, -906.01, -14833.31, -895.61 },
		{ -14817.84, -916.46, -14799.24, -928.68, -14792, -919.08, -14811.9, -906.01 },
		{ -14799.24, -928.68, -14782.78, -942.83, -14774.65, -934, -14792, -919.08 },
		{ -14782.78, -942.83, -14715.14, -1009.59, -14706.37, -1001.39, -14774.65, -934 },
		{ -14715.14, -1009.59, -14691.34, -1037.13, -14681.94, -1029.66, -14706.37, -1001.39 },
		{ -14691.34, -1037.13, -14503.53, -1294.4, -14493.98, -1287.13, -14681.94, -1029.66 },
		{ -14503.53, -1294.4, -14482.49, -1320.89, -14473.41, -1313.04, -14493.98, -1287.13 },
		{ -14482.49, -1320.89, -14459.34, -1345.54, -14450.76, -1337.14, -14473.41, -1313.04 },
		{ -14459.34, -1345.54, -14414.72, -1389.23, -14406.54, -1380.44, -14450.76, -1337.14 },
		{ -14414.72, -1389.23, -14400.62, -1401.66, -14403.46, -1383.16, -14406.54, -1380.44 },
		{ -14400.62, -1401.66, -14303.98, -1241.76, -14314.26, -1235.57, -14403.46, -1383.16 },
		{ -14303.98, -1241.76, -14226.26, -1112.19, -14236.92, -1106.62, -14314.26, -1235.57 },
		{ -14226.79, -1111.91, -14214.7, -1085.51, -14230.74, -1092.89, -14236.92, -1106.62 },
		{ -14214.7, -1085.51, -14241.59, -1072.91, -14247.78, -1084.81, -14230.74, -1092.89 },
		{ -14241.32, -1072.38, -14290.68, -1044.33, -14297.99, -1056.28, -14247.78, -1084.81 },
		{ -14290.68, -1044.33, -14322.28, -1023.53, -14330.14, -1035.12, -14297.99, -1056.28 },
		{ -14322.28, -1023.53, -14417.86, -956.96, -14425.86, -968.45, -14330.14, -1035.12 },
		{ -14417.86, -956.96, -14513.43, -890.39, -14521.58, -901.78, -14425.86, -968.45 },
		{ -14513.43, -890.39, -14543.9, -867.96, -14552.57, -878.96, -14521.58, -901.78 },
		{ -14543.9, -867.96, -14587.24, -831.46, -14596.61, -841.87, -14552.57, -878.96 },
		{ -14587.24, -831.46, -14614.69, -805.08, -14624.61, -814.97, -14596.61, -841.87 },
		{ -14614.69, -805.08, -14633.92, -784.92, -14644.09, -794.54, -14624.61, -814.97 },
		{ -14633.92, -784.92, -14700.69, -713.67, -14710.89, -723.26, -14644.09, -794.54 },
		{ -14589.34, -756.32, -14577.84, -768.37, -14567.92, -758.49, -14573.82, -752.31 },
		{ -14577.84, -768.37, -14552.44, -792.78, -14543.07, -782.37, -14567.92, -758.49 },
		{ -14552.44, -792.78, -14511.71, -827.09, -14503.04, -816.09, -14543.07, -782.37 },
		{ -14511.71, -827.09, -14483.15, -848.11, -14475, -836.73, -14503.04, -816.09 },
		{ -14483.15, -848.11, -14388.14, -914.29, -14380.14, -902.8, -14475, -836.73 },
		{ -14388.14, -914.29, -14293.12, -980.47, -14285.27, -968.88, -14380.14, -902.8 },
		{ -14293.12, -980.47, -14263.51, -999.96, -14256.19, -988.02, -14285.27, -968.88 },
		{ -14263.51, -999.96, -14217.3, -1026.22, -14210.83, -1013.8, -14256.19, -988.02 },
		{ -14217.3, -1026.22, -14193.05, -1037.73, -14198.27, -1019.76, -14210.83, -1013.8 },
		{ -14193.05, -1037.73, -14031.84, -670.29, -14042.83, -665.46, -14198.27, -1019.76 },
		{ -14031.84, -670.29, -13992.22, -580.06, -14003.16, -575.1, -14042.83, -665.46 },
		{ -13992.22, -580.06, -13938.83, -465.76, -13949.97, -461.25, -14003.16, -575.1 },
		{ -13938.83, -465.76, -13933.59, -450.55, -13945.08, -447.06, -13949.97, -461.25 },
		{ -13933.59, -450.55, -13929.42, -434.73, -13941.14, -432.1, -13945.08, -447.06 },
		{ -13929.42, -434.73, -13926.67, -420, -13938.54, -418.2, -13941.14, -432.1 },
		{ -13926.67, -420, -13924.61, -402.34, -13936.59, -401.42, -13938.54, -418.2 },
		{ -13924.61, -402.34, -13924.01, -385.96, -13936.02, -385.91, -13936.59, -401.42 },
		{ -13924.01, -385.96, -13929.82, -338, -13940.37, -350, -13936.02, -385.91 },
		{ -13929.82, -338, -14425, -338, -14413, -350, -13940.37, -350 },
		{ -14425, -338, -14425, -380.92, -14413, -381.21, -14413, -350 },
		{ -14425, -380.92, -14425.98, -401.6, -14414.02, -402.73, -14413, -381.21 },
		{ -14425.98, -401.6, -14428.96, -422.51, -14417.16, -424.77, -14414.02, -402.73 },
		{ -14428.96, -422.51, -14433.9, -443.05, -14422.36, -446.41, -14417.16, -424.77 },
		{ -14433.9, -443.05, -14440.75, -463.03, -14429.58, -467.46, -14422.36, -446.41 },
		{ -14440.75, -463.03, -14449.28, -481.89, -14438.46, -487.1, -14429.58, -467.46 },
		{ -14449.28, -481.89, -14589.34, -756.32, -14573.82, -752.31, -14438.46, -487.1 },
	}
	ZB.pavings = {
		{ block = "B03", kind = "square", tris = { { -14008.49, -1621.82, -14099.5, -1767.58, -14015.01, -1773.74 }, { -14008.49, -1621.82, -14015.01, -1773.74, -13942, -1773.91 }, { -14008.49, -1621.82, -13942, -1773.91, -13942, -1563.42 }, { -13942, -1563.42, -13977.15, -1589.73, -14008.49, -1621.82 } } },
		{ block = "B06", kind = "yard", tris = { { -14579.3, -1753.19, -14479.98, -1879.86, -14455.23, -1906.76 }, { -14579.3, -1753.19, -14455.23, -1906.76, -14359.27, -1732.62 }, { -14579.3, -1753.19, -14359.27, -1732.62, -14396.17, -1705.72 }, { -14396.17, -1705.72, -14490.25, -1620.65, -14488.32, -1622.7 }, { -14396.17, -1705.72, -14488.32, -1622.7, -14579.3, -1753.19 } } },
		{ block = "B07", kind = "yard", tris = { { -13716.11, -590.37, -13793.2, -730.26, -13766.46, -757 }, { -13716.11, -590.37, -13766.46, -757, -13712.15, -821.98 }, { -13716.11, -590.37, -13712.15, -821.98, -13674.4, -881.33 }, { -13674.4, -881.33, -13578.91, -699.12, -13716.11, -590.37 } } },
		{ block = "B10", kind = "carpark", tris = { { -14426.09, -2204.19, -14342.21, -2066.35, -14399.85, -2028.36 }, { -14426.09, -2204.19, -14399.85, -2028.36, -14501.81, -1933.27 }, { -14426.09, -2204.19, -14501.81, -1933.27, -14595.67, -2103.61 }, { -14426.09, -2204.19, -14595.67, -2103.61, -14562.94, -2140.9 }, { -14426.09, -2204.19, -14562.94, -2140.9, -14523.08, -2172.85 }, { -14523.08, -2172.85, -14469.23, -2198.52, -14426.09, -2204.19 } } },
		{ block = "B11", kind = "yard", tris = { { -13670.68, -988.07, -13767.98, -1179.65, -13605.07, -1211.26 }, { -13670.68, -988.07, -13605.07, -1211.26, -13564.36, -1222.06 }, { -13504.59, -1243.67, -13395, -1300.48, -13395, -1234 }, { -13504.59, -1243.67, -13395, -1234, -13452.43, -1232.13 }, { -13564.36, -1222.06, -13504.59, -1243.67, -13452.43, -1232.13 }, { -13564.36, -1222.06, -13452.43, -1232.13, -13495.63, -1216.74 }, { -13564.36, -1222.06, -13495.63, -1216.74, -13514.64, -1203.77 }, { -13564.36, -1222.06, -13514.64, -1203.77, -13592.14, -1114.95 }, { -13564.36, -1222.06, -13592.14, -1114.95, -13670.68, -988.07 } } },
		{ block = "B12", kind = "carpark", tris = { { -14380.21, -1650.45, -14319.7, -1696.66, -14225.06, -1743.75 }, { -14380.21, -1650.45, -14225.06, -1743.75, -14156.89, -1761.83 }, { -14380.21, -1650.45, -14156.89, -1761.83, -14049.54, -1589.82 }, { -14380.21, -1650.45, -14049.54, -1589.82, -14010.89, -1550.03 }, { -14380.21, -1650.45, -14010.89, -1550.03, -13984.51, -1530.29 }, { -14380.21, -1650.45, -13984.51, -1530.29, -14179.47, -1542.02 }, { -14380.21, -1650.45, -14179.47, -1542.02, -14239.89, -1534.37 }, { -14239.89, -1534.37, -14304.28, -1512.67, -14380.21, -1650.45 } } },
		{ block = "B13", kind = "carpark", tris = { { -14735.97, -1886.98, -14643.94, -1754.98, -14734.09, -1641.5 }, { -14735.97, -1886.98, -14734.09, -1641.5, -14824.95, -1555.54 }, { -14735.97, -1886.98, -14824.95, -1555.54, -14839.02, -1546.56 }, { -14735.97, -1886.98, -14839.02, -1546.56, -14869.96, -1534.25 }, { -14735.97, -1886.98, -14869.96, -1534.25, -14903.82, -1530 }, { -14735.97, -1886.98, -14903.82, -1530, -14954, -1530 }, { -14954, -1530, -14954, -1774, -14867.66, -1775.94 }, { -14954, -1530, -14867.66, -1775.94, -14844.76, -1781.99 }, { -14954, -1530, -14844.76, -1781.99, -14823.24, -1791.88 }, { -14954, -1530, -14823.24, -1791.88, -14787.6, -1821.09 }, { -14954, -1530, -14787.6, -1821.09, -14735.97, -1886.98 } } },
		{ block = "B14", kind = "carpark", tris = { { -14129.91, -1817.5, -14268.01, -2044.44, -14236.4, -2057.19 }, { -14129.91, -1817.5, -14236.4, -2057.19, -14168.96, -2071.16 }, { -14129.91, -1817.5, -14168.96, -2071.16, -13942, -2070.01 }, { -13942, -2070.01, -13942, -1825.91, -14016.97, -1825.73 }, { -13942, -2070.01, -14016.97, -1825.73, -14129.91, -1817.5 } } },
		{ block = "B16", kind = "carpark", tris = { { -13621.21, -1281.46, -13727.78, -1260.68, -13801.91, -1246.46 }, { -13621.21, -1281.46, -13801.91, -1246.46, -13860.13, -1361.09 }, { -13621.21, -1281.46, -13860.13, -1361.09, -13872.83, -1393.21 }, { -13621.21, -1281.46, -13872.83, -1393.21, -13879.17, -1426.54 }, { -13621.21, -1281.46, -13879.17, -1426.54, -13880, -1478 }, { -13621.21, -1281.46, -13880, -1478, -13395, -1478 }, { -13621.21, -1281.46, -13395, -1478, -13395, -1382.57 }, { -13621.21, -1281.46, -13395, -1382.57, -13499.38, -1325.41 }, { -13499.38, -1325.41, -13550.1, -1303.01, -13621.21, -1281.46 } } },
		{ block = "B17", kind = "carpark", tris = { { -13164.18, -604.05, -13285.39, -824.01, -13201.83, -854.91 }, { -13164.18, -604.05, -13201.83, -854.91, -13137.52, -872.28 }, { -13164.18, -604.05, -13137.52, -872.28, -13104.74, -876.81 }, { -13164.18, -604.05, -13104.74, -876.81, -12940.26, -885.85 }, { -13164.18, -604.05, -12940.26, -885.85, -12857, -885.96 }, { -12857, -885.96, -12857, -642, -12950.66, -640.39 }, { -12857, -885.96, -12950.66, -640.39, -13164.18, -604.05 } } },
		{ block = "B18", kind = "court", tris = { { -14954, -1234, -14954, -1478, -14902.18, -1478 }, { -14954, -1234, -14902.18, -1478, -14856.94, -1483.79 }, { -14954, -1234, -14856.94, -1483.79, -14813.81, -1500.96 }, { -14954, -1234, -14813.81, -1500.96, -14794.2, -1513.48 }, { -14954, -1234, -14794.2, -1513.48, -14695.61, -1606.47 }, { -14954, -1234, -14695.61, -1606.47, -14612.83, -1710.36 }, { -14954, -1234, -14612.83, -1710.36, -14524.2, -1583.23 }, { -14954, -1234, -14524.2, -1583.23, -14725.58, -1348.59 }, { -14954, -1234, -14725.58, -1348.59, -14821.96, -1260.47 }, { -14954, -1234, -14821.96, -1260.47, -14846.91, -1246 }, { -14846.91, -1246, -14874.32, -1237.06, -14954, -1234 } } },
		{ block = "B19", kind = "court", tris = { { -13201.72, -533.08, -13158.85, -551.53, -13124.97, -559.72 }, { -13201.72, -533.08, -13124.97, -559.72, -12945.12, -588.61 }, { -13201.72, -533.08, -12945.12, -588.61, -12857, -590 }, { -13201.72, -533.08, -12857, -590, -12857, -346 }, { -13201.72, -533.08, -12857, -346, -13343, -346 }, { -13201.72, -533.08, -13343, -346, -13341.9, -415.91 }, { -13201.72, -533.08, -13341.9, -415.91, -13333.87, -441.51 }, { -13201.72, -533.08, -13333.87, -441.51, -13318.54, -463.53 }, { -13318.54, -463.53, -13296.5, -480.5, -13201.72, -533.08 } } },
		{ block = "B20", kind = "court", tris = { { -14954, -346, -14954, -441.25, -14847.94, -500.07 }, { -14954, -346, -14847.94, -500.07, -14786.66, -542.12 }, { -14954, -346, -14786.66, -542.12, -14731.74, -590.39 }, { -14954, -346, -14731.74, -590.39, -14616.53, -712.81 }, { -14954, -346, -14616.53, -712.81, -14481.69, -446.8 }, { -14954, -346, -14481.69, -446.8, -14469.83, -397.45 }, { -14469.83, -397.45, -14469, -346, -14954, -346 } } },
		{ block = "B21", kind = "court", tris = { { -14954, -938, -14954, -1182, -14902.32, -1182 }, { -14954, -938, -14902.32, -1182, -14863.46, -1186.13 }, { -14954, -938, -14863.46, -1186.13, -14825.66, -1198.46 }, { -14954, -938, -14825.66, -1198.46, -14791.26, -1218.41 }, { -14954, -938, -14791.26, -1218.41, -14687.53, -1313.08 }, { -14954, -938, -14687.53, -1313.08, -14493.55, -1539.09 }, { -14954, -938, -14493.55, -1539.09, -14429.85, -1434.55 }, { -14954, -938, -14429.85, -1434.55, -14515.81, -1349.69 }, { -14954, -938, -14515.81, -1349.69, -14725.81, -1064.53 }, { -14954, -938, -14725.81, -1064.53, -14747.29, -1039.68 }, { -14954, -938, -14747.29, -1039.68, -14825.77, -963.89 }, { -14954, -938, -14825.77, -963.89, -14854.51, -947.57 }, { -14854.51, -947.57, -14886.47, -939.12, -14954, -938 } } },
		{ block = "B22", kind = "court", tris = { { -13942, -2366, -13942, -2122.01, -14173.73, -2123.02 }, { -13942, -2366, -14173.73, -2123.02, -14213.44, -2117.11 }, { -13942, -2366, -14213.44, -2117.11, -14251.88, -2106.88 }, { -13942, -2366, -14251.88, -2106.88, -14295.25, -2089.21 }, { -13942, -2366, -14295.25, -2089.21, -14402.89, -2267.99 }, { -13942, -2366, -14402.89, -2267.99, -14416.06, -2315.08 }, { -14416.06, -2315.08, -14417, -2366, -13942, -2366 } } },
		{ block = "B23", kind = "court", tris = { { -12857, -1182, -12857, -937.96, -12941.73, -937.85 }, { -12857, -1182, -12941.73, -937.85, -13109.74, -928.62 }, { -12857, -1182, -13109.74, -928.62, -13183.33, -915.26 }, { -12857, -1182, -13183.33, -915.26, -13234.98, -898.21 }, { -12857, -1182, -13234.98, -898.21, -13330.08, -1081.56 }, { -12857, -1182, -13330.08, -1081.56, -13342.15, -1130.62 }, { -13342.15, -1130.62, -13343, -1182, -12857, -1182 } } },
		{ block = "B26", kind = "carpark", tris = { { -13997.88, -702.41, -14148.81, -1046.42, -13902.72, -1148 }, { -13997.88, -702.41, -13902.72, -1148, -13820.97, -1169.16 }, { -13997.88, -702.41, -13820.97, -1169.16, -13702.36, -935.62 }, { -13997.88, -702.41, -13702.36, -935.62, -13754.23, -852.62 }, { -13997.88, -702.41, -13754.23, -852.62, -13805.13, -791.77 }, { -13997.88, -702.41, -13805.13, -791.77, -13834.89, -762.63 }, { -13997.88, -702.41, -13834.89, -762.63, -13874.71, -734.65 }, { -13997.88, -702.41, -13874.71, -734.65, -13918.69, -713.6 }, { -13918.69, -713.6, -13951.82, -704.52, -13997.88, -702.41 } } },
		{ block = "B27", kind = "court", tris = { { -13875.15, -346, -13881.15, -409.48, -13762.14, -487.54 }, { -13875.15, -346, -13762.14, -487.54, -13483.91, -707.72 }, { -13875.15, -346, -13483.91, -707.72, -13342.39, -797.82 }, { -13875.15, -346, -13342.39, -797.82, -13315.14, -811.7 }, { -13875.15, -346, -13315.14, -811.7, -13194.81, -593.33 }, { -13875.15, -346, -13194.81, -593.33, -13226.17, -578.99 }, { -13875.15, -346, -13226.17, -578.99, -13323.46, -525.01 }, { -13875.15, -346, -13323.46, -525.01, -13356.34, -499.46 }, { -13875.15, -346, -13356.34, -499.46, -13369.85, -482.9 }, { -13875.15, -346, -13369.85, -482.9, -13388.62, -444.63 }, { -13875.15, -346, -13388.62, -444.63, -13393.45, -423.81 }, { -13393.45, -423.81, -13395, -346, -13875.15, -346 } } },
		{ block = "B28", kind = "court", tris = { { -14621.78, -812.14, -14707.98, -720.52, -14782.47, -641.54 }, { -14621.78, -812.14, -14782.47, -641.54, -14831.64, -598.35 }, { -14621.78, -812.14, -14831.64, -598.35, -14897.93, -626.69 }, { -14621.78, -812.14, -14897.93, -626.69, -14916.63, -630.7 }, { -14621.78, -812.14, -14916.63, -630.7, -14954, -632 }, { -14621.78, -812.14, -14954, -632, -14954, -886 }, { -14621.78, -812.14, -14954, -886, -14902.16, -886 }, { -14621.78, -812.14, -14902.16, -886, -14856.91, -891.93 }, { -14621.78, -812.14, -14856.91, -891.93, -14813.88, -909.49 }, { -14621.78, -812.14, -14813.88, -909.49, -14777.36, -936.95 }, { -14621.78, -812.14, -14777.36, -936.95, -14709.29, -1004.12 }, { -14621.78, -812.14, -14709.29, -1004.12, -14685.07, -1032.15 }, { -14621.78, -812.14, -14685.07, -1032.15, -14497.16, -1289.55 }, { -14621.78, -812.14, -14497.16, -1289.55, -14453.62, -1339.94 }, { -14621.78, -812.14, -14453.62, -1339.94, -14402.52, -1389.33 }, { -14402.52, -1389.33, -14233.36, -1108.48, -14225.49, -1090.96 }, { -14402.52, -1389.33, -14225.49, -1090.96, -14295.9, -1052.87 }, { -14402.52, -1389.33, -14295.9, -1052.87, -14327.89, -1031.81 }, { -14402.52, -1389.33, -14327.89, -1031.81, -14550.09, -875.82 }, { -14402.52, -1389.33, -14550.09, -875.82, -14621.78, -812.14 } } },
		{ block = "B29", kind = "court", tris = { { -14433.3, -465.99, -14578.67, -753.02, -14545.75, -785.34 }, { -14433.3, -465.99, -14545.75, -785.34, -14477.33, -839.98 }, { -14433.3, -465.99, -14477.33, -839.98, -14287.52, -972.19 }, { -14433.3, -465.99, -14287.52, -972.19, -14196.26, -1025.14 }, { -14433.3, -465.99, -14196.26, -1025.14, -13999.51, -576.75 }, { -14433.3, -465.99, -13999.51, -576.75, -13946.26, -462.75 }, { -14433.3, -465.99, -13946.26, -462.75, -13937.23, -432.98 }, { -14433.3, -465.99, -13937.23, -432.98, -13932.6, -401.73 }, { -14433.3, -465.99, -13932.6, -401.73, -13936.85, -346 }, { -13936.85, -346, -14417, -346, -14418, -402.36 }, { -13936.85, -346, -14418, -402.36, -14426.21, -445.29 }, { -13936.85, -346, -14426.21, -445.29, -14433.3, -465.99 } } },
	}
	ZB.grass = {
		{ -14869.83, -576.04, -14950, -530.2, -14950, -596, -14921.69, -594.96, -14907.95, -592.02 },
		{ -14452.83, -1578.79, -14405.72, -1622.15, -14339.18, -1501.4, -14387.68, -1473.04 },
		{ -14529.11, -1908.22, -14610.25, -1804.57, -14700.89, -1934.59, -14617.58, -2068.77 },
		{ -13968.87, -646.24, -13941.98, -649.33, -13920.23, -654.24, -13899.01, -661.11, -13847.15, -685.86, -13819.64, -703.64, -13746.68, -571.25, -13818.97, -515.22, -13889.63, -470.31, -13901.75, -501.11 },
		{ -14426.33, -1928.91, -14365.34, -1984.21, -14335.41, -2005.41, -14316.63, -2016.63, -14192.23, -1812.18, -14225.69, -1802.93, -14263.31, -1788.63, -14330.58, -1755.25 },
		{ -14772.61, -1932.54, -14791.06, -1904.88, -14810.4, -1880.49, -14839.45, -1848.7, -14851, -1840.75, -14863.74, -1834.9, -14877.3, -1831.32, -14892.56, -1830, -14950, -1830, -14950, -2066, -14899.45, -2066, -14886.18, -2064.72, -14874.79, -2061.34, -14864.26, -2055.84, -14854.97, -2048.43, -14846.33, -2038.27 },
		{ -13638.36, -933.27, -13556.42, -1068.21, -13536.69, -1095.3, -13489.66, -1149.99, -13479.11, -1160.22, -13468.03, -1167.78, -13455.83, -1173.34, -13442.86, -1176.74, -13428.22, -1178, -13399.25, -1178, -13397.96, -1125.22, -13394.74, -1103.15, -13389.41, -1081.49, -13382.02, -1060.45, -13289.99, -882.54, -13335.95, -864.13, -13370.44, -846.31, -13490.77, -770.83, -13536.18, -738.09 },
		{ -14175.7, -1117.65, -14191.99, -1149.26, -14356.57, -1421.57, -14322.37, -1442.62, -14275.98, -1464.13, -14243.97, -1475.51, -14227.73, -1479.64, -14194.63, -1484.9, -14161.14, -1486.08, -14143.94, -1485.1, -14017.29, -1474.42, -13936, -1474, -13934.99, -1421.28, -13931.86, -1399.25, -13926.68, -1377.61, -13919.49, -1356.55, -13910.65, -1336.91, -13860.74, -1238.63, -13908.2, -1226.02, -13963.11, -1207 },
	}
	ZB.bays = {
		{ -14521.76, -2006.76, -14502.49, -2017.38 },
		{ -14570.02, -2094.35, -14550.75, -2104.97 },
		{ -14574.85, -2103.11, -14555.58, -2113.72 },
		{ -14579.67, -2111.86, -14560.4, -2122.48 },
		{ -14477.09, -2031.38, -14457.82, -2042 },
		{ -14525.35, -2118.96, -14506.08, -2129.58 },
		{ -14530.18, -2127.72, -14510.91, -2138.34 },
		{ -14535.01, -2136.48, -14515.74, -2147.1 },
		{ -14539.83, -2145.24, -14520.56, -2155.85 },
		{ -14495.16, -2169.85, -14475.9, -2180.47 },
		{ -14085.33, -1613.17, -14104, -1601.52 },
		{ -14080.04, -1604.68, -14098.7, -1593.04 },
		{ -14251.28, -1686.42, -14269.94, -1674.77 },
		{ -14245.98, -1677.94, -14264.65, -1666.29 },
		{ -14240.69, -1669.45, -14259.35, -1657.8 },
		{ -14235.4, -1660.97, -14254.06, -1649.32 },
		{ -14230.1, -1652.48, -14248.77, -1640.84 },
		{ -14224.81, -1644, -14243.47, -1632.35 },
		{ -14219.51, -1635.52, -14238.18, -1623.87 },
		{ -14214.22, -1627.03, -14232.88, -1615.39 },
		{ -14208.92, -1618.55, -14227.59, -1606.9 },
		{ -14203.63, -1610.07, -14222.29, -1598.42 },
		{ -14198.34, -1601.58, -14217, -1589.94 },
		{ -14193.04, -1593.1, -14211.7, -1581.45 },
		{ -14187.75, -1584.62, -14206.41, -1572.97 },
		{ -14182.45, -1576.13, -14201.12, -1564.49 },
		{ -14177.16, -1567.65, -14195.82, -1556 },
		{ -14171.86, -1559.17, -14190.53, -1547.52 },
		{ -14936, -1644, -14914, -1644 },
		{ -14936, -1654, -14914, -1654 },
		{ -14885, -1544, -14863, -1544 },
		{ -14885, -1554, -14863, -1554 },
		{ -14885, -1564, -14863, -1564 },
		{ -14885, -1574, -14863, -1574 },
		{ -14885, -1644, -14863, -1644 },
		{ -14885, -1654, -14863, -1654 },
		{ -14885, -1664, -14863, -1664 },
		{ -14885, -1674, -14863, -1674 },
		{ -14885, -1684, -14863, -1684 },
		{ -14885, -1694, -14863, -1694 },
		{ -14885, -1704, -14863, -1704 },
		{ -14885, -1714, -14863, -1714 },
		{ -14885, -1724, -14863, -1724 },
		{ -14885, -1734, -14863, -1734 },
		{ -14885, -1744, -14863, -1744 },
		{ -14885, -1754, -14863, -1754 },
		{ -14885, -1764, -14863, -1764 },
		{ -14834, -1684, -14812, -1684 },
		{ -14834, -1694, -14812, -1694 },
		{ -14834, -1704, -14812, -1704 },
		{ -14834, -1714, -14812, -1714 },
		{ -14834, -1724, -14812, -1724 },
		{ -14834, -1734, -14812, -1734 },
		{ -14834, -1744, -14812, -1744 },
		{ -14834, -1754, -14812, -1754 },
		{ -14834, -1764, -14812, -1764 },
		{ -14834, -1774, -14812, -1774 },
		{ -14783, -1654, -14761, -1654 },
		{ -14783, -1664, -14761, -1664 },
		{ -14783, -1674, -14761, -1674 },
		{ -14783, -1684, -14761, -1684 },
		{ -14783, -1694, -14761, -1694 },
		{ -14783, -1704, -14761, -1704 },
		{ -14783, -1714, -14761, -1714 },
		{ -14783, -1724, -14761, -1724 },
		{ -14783, -1734, -14761, -1734 },
		{ -14783, -1744, -14761, -1744 },
		{ -14783, -1754, -14761, -1754 },
		{ -14783, -1764, -14761, -1764 },
		{ -14783, -1774, -14761, -1774 },
		{ -14783, -1784, -14761, -1784 },
		{ -14783, -1794, -14761, -1794 },
		{ -14732, -1684, -14710, -1684 },
		{ -14732, -1694, -14710, -1694 },
		{ -14732, -1704, -14710, -1704 },
		{ -14153.01, -1890.08, -14134.21, -1901.51 },
		{ -14241.38, -2035.3, -14222.58, -2046.74 },
		{ -14109.44, -1916.59, -14090.64, -1928.02 },
		{ -14055.47, -1926.01, -14036.68, -1937.45 },
		{ -14060.67, -1934.56, -14041.88, -1945.99 },
		{ -14065.87, -1943.1, -14047.08, -1954.54 },
		{ -14071.07, -1951.64, -14052.27, -1963.08 },
		{ -14076.27, -1960.19, -14057.47, -1971.62 },
		{ -14081.46, -1968.73, -14062.67, -1980.16 },
		{ -14086.66, -1977.27, -14067.87, -1988.71 },
		{ -14091.86, -1985.81, -14073.07, -1997.25 },
		{ -14032.7, -1986.7, -14013.9, -1998.13 },
		{ -14037.9, -1995.24, -14019.1, -2006.68 },
		{ -13556, -1460, -13556, -1438 },
		{ -13546, -1460, -13546, -1438 },
		{ -13536, -1460, -13536, -1438 },
		{ -13526, -1460, -13526, -1438 },
		{ -13516, -1460, -13516, -1438 },
		{ -13556, -1409, -13556, -1387 },
		{ -13546, -1409, -13546, -1387 },
		{ -13536, -1409, -13536, -1387 },
		{ -13526, -1409, -13526, -1387 },
		{ -13516, -1409, -13516, -1387 },
		{ -13506, -1409, -13506, -1387 },
		{ -13496, -1409, -13496, -1387 },
		{ -13486, -1409, -13486, -1387 },
		{ -13416, -1409, -13416, -1387 },
		{ -13406, -1409, -13406, -1387 },
		{ -13776, -1358, -13776, -1336 },
		{ -13766, -1358, -13766, -1336 },
		{ -13756, -1358, -13756, -1336 },
		{ -13646, -1358, -13646, -1336 },
		{ -13636, -1358, -13636, -1336 },
		{ -13626, -1358, -13626, -1336 },
		{ -13616, -1358, -13616, -1336 },
		{ -13606, -1358, -13606, -1336 },
		{ -13596, -1358, -13596, -1336 },
		{ -13586, -1358, -13586, -1336 },
		{ -13576, -1358, -13576, -1336 },
		{ -13566, -1358, -13566, -1336 },
		{ -13556, -1358, -13556, -1336 },
		{ -13546, -1358, -13546, -1336 },
		{ -13536, -1358, -13536, -1336 },
		{ -13526, -1358, -13526, -1336 },
		{ -13516, -1358, -13516, -1336 },
		{ -13506, -1358, -13506, -1336 },
		{ -13746, -1307, -13746, -1285 },
		{ -13636, -1307, -13636, -1285 },
		{ -13155.17, -625, -13135.9, -635.61 },
		{ -13159.99, -633.75, -13140.73, -644.37 },
		{ -13164.82, -642.51, -13145.55, -653.13 },
		{ -13169.65, -651.27, -13150.38, -661.89 },
		{ -13174.47, -660.03, -13155.21, -670.65 },
		{ -13208.26, -721.34, -13188.99, -731.95 },
		{ -13213.08, -730.09, -13193.82, -740.71 },
		{ -13217.91, -738.85, -13198.64, -749.47 },
		{ -13222.74, -747.61, -13203.47, -758.23 },
		{ -13227.56, -756.37, -13208.29, -766.99 },
		{ -13163.59, -745.95, -13144.32, -756.57 },
		{ -13168.42, -754.71, -13149.15, -765.33 },
		{ -13173.24, -763.47, -13153.98, -774.08 },
		{ -13178.07, -772.23, -13158.8, -782.84 },
		{ -13089.97, -718.02, -13070.7, -728.63 },
		{ -13094.79, -726.77, -13075.52, -737.39 },
		{ -13099.62, -735.53, -13080.35, -746.15 },
		{ -13104.44, -744.29, -13085.18, -754.91 },
		{ -13109.27, -753.05, -13090, -763.67 },
		{ -13114.1, -761.81, -13094.83, -772.42 },
		{ -13118.92, -770.56, -13099.66, -781.18 },
		{ -13123.75, -779.32, -13104.48, -789.94 },
		{ -13128.58, -788.08, -13109.31, -798.7 },
		{ -13133.4, -796.84, -13114.13, -807.46 },
		{ -13138.23, -805.6, -13118.96, -816.22 },
		{ -13143.06, -814.36, -13123.79, -824.97 },
		{ -13147.88, -823.11, -13128.61, -833.73 },
		{ -13152.71, -831.87, -13133.44, -842.49 },
		{ -13157.53, -840.63, -13138.27, -851.25 },
		{ -13162.36, -849.39, -13143.09, -860.01 },
		{ -13035.65, -725.11, -13016.38, -735.73 },
		{ -13040.47, -733.87, -13021.2, -744.49 },
		{ -13045.3, -742.63, -13026.03, -753.25 },
		{ -13050.13, -751.39, -13030.86, -762.01 },
		{ -13054.95, -760.15, -13035.68, -770.76 },
		{ -13059.78, -768.9, -13040.51, -779.52 },
		{ -13064.6, -777.66, -13045.34, -788.28 },
		{ -13108.04, -856.49, -13088.77, -867.1 },
		{ -12976.5, -723.45, -12957.23, -734.07 },
		{ -12981.33, -732.21, -12962.06, -742.83 },
		{ -12986.15, -740.97, -12966.88, -751.59 },
		{ -12990.98, -749.73, -12971.71, -760.35 },
		{ -12995.81, -758.49, -12976.54, -769.1 },
		{ -13000.63, -767.24, -12981.36, -777.86 },
		{ -13005.46, -776, -12986.19, -786.62 },
		{ -13010.28, -784.76, -12991.02, -795.38 },
		{ -12936.66, -756.83, -12917.39, -767.44 },
		{ -12941.49, -765.58, -12922.22, -776.2 },
		{ -12951.14, -783.1, -12931.87, -793.72 },
		{ -12955.96, -791.86, -12936.7, -802.48 },
		{ -14095.5, -969.71, -14075.36, -978.55 },
		{ -14048.8, -990.2, -14028.65, -999.04 },
		{ -13893.62, -763.44, -13873.47, -772.28 },
		{ -13897.64, -772.6, -13877.49, -781.44 },
		{ -13901.66, -781.76, -13881.51, -790.6 },
		{ -13905.67, -790.92, -13885.53, -799.76 },
		{ -13909.69, -800.07, -13889.54, -808.91 },
		{ -13913.71, -809.23, -13893.56, -818.07 },
		{ -13917.73, -818.39, -13897.58, -827.23 },
		{ -13921.74, -827.55, -13901.6, -836.38 },
		{ -13925.76, -836.7, -13905.62, -845.54 },
		{ -13929.78, -845.86, -13909.63, -854.7 },
		{ -13933.8, -855.02, -13913.65, -863.86 },
		{ -13937.81, -864.18, -13917.67, -873.01 },
		{ -13941.83, -873.33, -13921.69, -882.17 },
		{ -13945.85, -882.49, -13925.7, -891.33 },
		{ -13949.87, -891.65, -13929.72, -900.49 },
		{ -13953.89, -900.81, -13933.74, -909.64 },
		{ -13957.9, -909.96, -13937.76, -918.8 },
		{ -13961.92, -919.12, -13941.77, -927.96 },
		{ -13965.94, -928.28, -13945.79, -937.12 },
		{ -13969.96, -937.43, -13949.81, -946.27 },
		{ -13973.97, -946.59, -13953.83, -955.43 },
		{ -13977.99, -955.75, -13957.85, -964.59 },
		{ -13982.01, -964.91, -13961.86, -973.75 },
		{ -13986.03, -974.06, -13965.88, -982.9 },
		{ -13990.04, -983.22, -13969.9, -992.06 },
		{ -13994.06, -992.38, -13973.92, -1001.22 },
		{ -13998.08, -1001.54, -13977.93, -1010.38 },
		{ -14002.1, -1010.69, -13981.95, -1019.53 },
		{ -13846.92, -783.93, -13826.77, -792.77 },
		{ -13850.94, -793.09, -13830.79, -801.93 },
		{ -13854.95, -802.25, -13834.81, -811.09 },
		{ -13871.02, -838.88, -13850.88, -847.72 },
		{ -13875.04, -848.04, -13854.89, -856.88 },
		{ -13879.06, -857.19, -13858.91, -866.03 },
		{ -13883.08, -866.35, -13862.93, -875.19 },
		{ -13887.09, -875.51, -13866.95, -884.35 },
		{ -13891.11, -884.67, -13870.97, -893.5 },
		{ -13895.13, -893.82, -13874.98, -902.66 },
		{ -13899.15, -902.98, -13879, -911.82 },
		{ -13903.17, -912.14, -13883.02, -920.98 },
		{ -13907.18, -921.3, -13887.04, -930.13 },
		{ -13911.2, -930.45, -13891.05, -939.29 },
		{ -13915.22, -939.61, -13895.07, -948.45 },
		{ -13919.24, -948.77, -13899.09, -957.61 },
		{ -13923.25, -957.93, -13903.11, -966.76 },
		{ -13927.27, -967.08, -13907.12, -975.92 },
		{ -13931.29, -976.24, -13911.14, -985.08 },
		{ -13935.31, -985.4, -13915.16, -994.24 },
		{ -13939.32, -994.55, -13919.18, -1003.39 },
		{ -13943.34, -1003.71, -13923.2, -1012.55 },
		{ -13947.36, -1012.87, -13927.21, -1021.71 },
		{ -13951.38, -1022.03, -13931.23, -1030.87 },
		{ -13955.39, -1031.18, -13935.25, -1040.02 },
		{ -13959.41, -1040.34, -13939.27, -1049.18 },
		{ -13963.43, -1049.5, -13943.28, -1058.34 },
		{ -13828.34, -868.53, -13808.19, -877.37 },
		{ -13832.36, -877.68, -13812.21, -886.52 },
		{ -13836.37, -886.84, -13816.23, -895.68 },
		{ -13840.39, -896, -13820.25, -904.84 },
		{ -13844.41, -905.16, -13824.26, -913.99 },
		{ -13848.43, -914.31, -13828.28, -923.15 },
		{ -13852.44, -923.47, -13832.3, -932.31 },
		{ -13856.46, -932.63, -13836.32, -941.47 },
		{ -13860.48, -941.79, -13840.33, -950.62 },
		{ -13864.5, -950.94, -13844.35, -959.78 },
		{ -13868.52, -960.1, -13848.37, -968.94 },
		{ -13872.53, -969.26, -13852.39, -978.1 },
		{ -13876.55, -978.42, -13856.4, -987.25 },
		{ -13880.57, -987.57, -13860.42, -996.41 },
		{ -13884.59, -996.73, -13864.44, -1005.57 },
		{ -13888.6, -1005.89, -13868.46, -1014.73 },
		{ -13892.62, -1015.04, -13872.48, -1023.88 },
		{ -13896.64, -1024.2, -13876.49, -1033.04 },
		{ -13900.66, -1033.36, -13880.51, -1042.2 },
		{ -13904.67, -1042.52, -13884.53, -1051.36 },
		{ -13908.69, -1051.67, -13888.55, -1060.51 },
		{ -13912.71, -1060.83, -13892.56, -1069.67 },
		{ -13916.73, -1069.99, -13896.58, -1078.83 },
		{ -13920.75, -1079.15, -13900.6, -1087.99 },
		{ -13924.76, -1088.3, -13904.62, -1097.14 },
		{ -13928.78, -1097.46, -13908.63, -1106.3 },
		{ -13932.8, -1106.62, -13912.65, -1115.46 },
		{ -13936.82, -1115.78, -13916.67, -1124.62 },
		{ -13940.83, -1124.93, -13920.69, -1133.77 },
		{ -13769.58, -861.54, -13749.44, -870.38 },
		{ -13773.6, -870.7, -13753.45, -879.54 },
		{ -13777.62, -879.86, -13757.47, -888.7 },
		{ -13781.64, -889.02, -13761.49, -897.86 },
		{ -13785.65, -898.17, -13765.51, -907.01 },
		{ -13890.11, -1136.27, -13869.97, -1145.11 },
	}
	-- 6. THE BUILDINGS (57_fill's catalogue: the pack at 0.3 .. 0.8, the kit's at 0.8 .. 1.15 only on Broadway's corners):
	-- id, model, scale, centre x z, front x z (toward its street), width, depth, height, block, corner
	ZB.buildings = {
		{ "NHT_001", "building_03", 0.43, -14621.66, -1863.75, -0.82, 0.57, 79.25, 46.97, 34.05, "B04", true },
		{ "NHT_002", "building_07", 0.5, -14648.99, -1933.09, -0.82, 0.57, 59.82, 81.44, 90, "B04", true },
		{ "NHT_003", "building_02", 0.54, -13799.38, -586.5, 0.88, -0.48, 75.58, 75.58, 42.78, "B05", true },
		{ "NHT_004", "building_07", 0.4, -13831.7, -655.97, 0.88, -0.48, 47.86, 65.15, 72, "B05", false },
		{ "NHT_005", "building_01", 0.53, -14520.16, -1743.41, -0.82, 0.57, 75.85, 75.85, 61.68, "B06", true },
		{ "NHT_006", "building_12", 0.31, -14445.19, -1835.96, 0.88, -0.48, 75.24, 40.75, 32.49, "B06", false },
		{ "NHT_007", "building_09", 0.31, -14405.41, -1760.43, 0.88, -0.48, 81.16, 43.99, 32.37, "B06", false },
		{ "NHT_008", "building_04", 0.4, -14465.18, -1686.46, 0.67, 0.74, 84.27, 53.17, 53.79, "B06", false },
		{ "NHT_009", "building_02", 0.53, -13635.55, -716.04, 0.88, -0.47, 74.28, 74.28, 42.04, "B07", true },
		{ "NHT_010", "building_01", 0.37, -13703.32, -641.04, 0.62, 0.78, 53.54, 53.54, 43.54, "B07", true },
		{ "NHT_011", "building_02", 0.31, -13731.25, -757.3, -0.75, -0.66, 42.76, 42.76, 24.2, "B07", false },
		{ "NHT_012", "building_04", 0.32, -13662.38, -800.83, 0.88, -0.47, 67.11, 42.34, 42.84, "B07", false },
		{ "NHT_013", "building_03", 0.31, -13757.37, -710.98, -0.88, 0.48, 57.64, 34.16, 24.77, "B07", false },
		{ "NHT_014", "building_09", 0.36, -14379.61, -1899.41, -0.88, 0.48, 94.77, 51.37, 37.8, "B08", true },
		{ "NHT_015", "building_12", 0.62, -14306.97, -1920.67, 0.85, -0.52, 150, 81.24, 64.77, "B08", false },
		{ "NHT_016", "building_09", 0.42, -14919.19, -1886, -1, -0, 110, 59.62, 43.87, "B09", true },
		{ "NHT_017", "building_12", 0.43, -14827.87, -1960.38, 0.82, -0.57, 104.9, 56.82, 45.29, "B09", false },
		{ "NHT_018", "building_04", 0.32, -14476.17, -1995.61, 0.69, 0.73, 68.82, 43.42, 43.93, "B10", false },
		{ "NHT_019", "building_01", 0.61, -14517.51, -2063.84, -0.88, 0.48, 88.54, 88.54, 72, "B10", false },
		{ "NHT_020", "building_09", 0.57, -14424, -2112.94, 0.85, -0.52, 150, 81.3, 59.83, "B10", false },
		{ "NHT_021", "building_03", 0.39, -13709.24, -1164.4, -0.19, -0.98, 71, 42.08, 30.51, "B11", false },
		{ "NHT_022", "building_02", 0.32, -13643.9, -1175.97, -0.19, -0.98, 43.97, 43.97, 24.89, "B11", false },
		{ "NHT_023", "building_01", 0.41, -13658.58, -1074.26, 0.86, 0.52, 58.42, 58.42, 47.51, "B11", false },
		{ "NHT_024", "building_12", 0.62, -14154.66, -1670.37, 0.85, -0.52, 150, 81.24, 64.77, "B12", false },
		{ "NHT_025", "building_04", 0.35, -14098.63, -1565.8, -0.09, 1, 74.02, 46.7, 47.25, "B12", false },
		{ "NHT_026", "building_03", 0.8, -14300.07, -1605.28, -0.88, 0.48, 146.42, 86.78, 62.92, "B12", false },
		{ "NHT_027", "building_01", 0.53, -14703.07, -1764.78, 0.82, -0.57, 75.79, 75.79, 61.63, "B13", true },
		{ "NHT_028", "building_08", 0.32, -14922.85, -1556.79, -1, -0, 43.59, 52.3, 90, "B13", true },
		{ "NHT_029", "building_12", 0.46, -14919.21, -1714, -1, -0, 110, 59.58, 47.5, "B13", true },
		{ "NHT_030", "building_02", 0.53, -14811.94, -1623.96, 0.69, 0.73, 73.74, 73.74, 41.74, "B13", false },
		{ "NHT_031", "building_07", 0.4, -14916.42, -1609.93, -1, -0, 47.86, 65.15, 72, "B13", false },
		{ "NHT_032", "building_07", 0.4, -14736.88, -1822.59, 0.82, -0.57, 47.86, 65.15, 72, "B13", false },
		{ "NHT_033", "building_09", 0.42, -13976.81, -2010, 1, -0, 110, 59.62, 43.87, "B14", true },
		{ "NHT_034", "building_04", 0.52, -13981.7, -1886, 1, -0, 110, 69.4, 70.22, "B14", true },
		{ "NHT_035", "building_12", 0.45, -14078.21, -2036.6, 0.02, -1, 109.52, 59.32, 47.29, "B14", false },
		{ "NHT_036", "building_01", 0.61, -14082.13, -1870.75, 0.07, 1, 88.54, 88.54, 72, "B14", false },
		{ "NHT_037", "building_03", 0.8, -14170.79, -1978.16, -0.85, 0.52, 147.13, 87.2, 63.22, "B14", false },
		{ "NHT_038", "building_09", 0.52, -13569.38, -973.84, -0.86, -0.52, 136.79, 74.14, 54.56, "B15", false },
		{ "NHT_039", "building_09", 0.57, -13374.1, -953.34, 0.89, -0.46, 150, 81.3, 59.83, "B15", false },
		{ "NHT_040", "building_08", 0.4, -13778.4, -1289.19, 0.19, 0.98, 54.24, 65.09, 112, "B16", true },
		{ "NHT_041", "building_12", 0.46, -13454.98, -1443.18, -0, -1, 110, 59.58, 47.5, "B16", true },
		{ "NHT_042", "building_01", 0.36, -13820.12, -1350.2, -0.89, 0.45, 51.47, 51.47, 41.86, "B16", false },
		{ "NHT_043", "building_09", 0.57, -13788.98, -1432.15, -0, -1, 150, 81.3, 59.83, "B16", false },
		{ "NHT_044", "building_03", 0.8, -13635.49, -1429.28, -0, -1, 147.13, 87.2, 63.22, "B16", false },
		{ "NHT_045", "building_12", 0.3, -13460.51, -1374.86, 0.48, 0.88, 73.44, 39.78, 31.71, "B16", false },
		{ "NHT_046", "building_02", 0.65, -13695.25, -1317.83, 0.19, 0.98, 90, 90, 50.94, "B16", false },
		{ "NHT_047", "building_08", 0.32, -12888.15, -859.21, 1, -0, 43.59, 52.3, 90, "B17", true },
		{ "NHT_048", "building_04", 0.52, -12896.7, -702, 1, -0, 110, 69.4, 70.22, "B17", true },
		{ "NHT_049", "building_02", 0.5, -13222.81, -804.72, -0.34, -0.94, 70.09, 70.09, 39.67, "B17", false },
		{ "NHT_050", "building_03", 0.72, -13017.12, -837.37, -0.05, -1, 133.11, 78.89, 57.2, "B17", false },
		{ "NHT_051", "building_07", 0.4, -12894.58, -806.07, 1, -0, 47.86, 65.15, 72, "B17", false },
		{ "NHT_052", "building_12", 0.62, -13048.85, -671.01, 0.16, 0.99, 150, 81.24, 64.77, "B17", false },
		{ "NHT_053", "building_07", 0.4, -13174.27, -700.22, -0.88, 0.48, 47.86, 65.15, 72, "B17", false },
		{ "NHT_054", "building_01", 0.77, -14894, -1418, -1, -0, 110, 110, 89.45, "B18", true },
		{ "NHT_055", "building_08", 0.32, -14564.77, -1583.91, 0.76, 0.65, 43.59, 52.3, 90, "B18", true },
		{ "NHT_056", "building_08", 0.32, -14922.85, -1260.79, -1, -0, 43.59, 52.3, 90, "B18", true },
		{ "NHT_057", "building_04", 0.36, -14727.97, -1534.21, -0.69, -0.73, 76.2, 48.07, 48.64, "B18", false },
		{ "NHT_058", "building_01", 0.4, -14628.46, -1635.24, -0.79, -0.62, 57.9, 57.9, 47.08, "B18", false },
		{ "NHT_059", "building_03", 0.53, -14617.2, -1526.57, 0.76, 0.65, 96.89, 57.43, 41.64, "B18", false },
		{ "NHT_060", "building_09", 0.43, -14691.96, -1441.57, 0.76, 0.65, 111.73, 60.56, 44.56, "B18", false },
		{ "NHT_061", "building_02", 0.56, -14809.3, -1329.93, 0.67, 0.74, 77.6, 77.6, 43.92, "B18", false },
		{ "NHT_062", "building_07", 0.4, -14916.42, -1313.93, -1, -0, 47.86, 65.15, 72, "B18", false },
		{ "NHT_063", "building_08", 0.32, -12888.15, -563.21, 1, -0, 43.59, 52.3, 90, "B19", true },
		{ "NHT_064", "building_04", 0.52, -12917, -385.7, 0, 1, 110, 69.4, 70.22, "B19", true },
		{ "NHT_065", "building_09", 0.34, -13293.73, -374.99, 0, 1, 88.54, 47.99, 35.32, "B19", true },
		{ "NHT_066", "building_03", 0.8, -13042.48, -523.9, -0.16, -0.99, 147.13, 87.2, 63.22, "B19", false },
		{ "NHT_067", "building_01", 0.61, -12906.27, -489.73, 1, -0, 88.54, 88.54, 72, "B19", false },
		{ "NHT_068", "building_03", 0.8, -13056.56, -394.6, 0, 1, 147.13, 87.2, 63.22, "B19", false },
		{ "NHT_069", "building_02", 0.59, -13184.46, -392.39, 0, 1, 82.78, 82.78, 46.85, "B19", false },
		{ "NHT_070", "building_04", 0.48, -13231.57, -473.76, -0.49, -0.87, 102.7, 64.79, 65.56, "B19", false },
		{ "NHT_071", "building_08", 0.31, -14917.97, -426.49, -0.48, -0.88, 42.16, 50.6, 87.06, "B20", true },
		{ "NHT_072", "building_02", 0.32, -14873.99, -454.4, -0.48, -0.88, 44.14, 44.14, 24.98, "B20", false },
		{ "NHT_073", "building_04", 0.53, -14647.72, -620.18, -0.73, -0.68, 112.79, 71.16, 72, "B20", false },
		{ "NHT_074", "building_07", 0.4, -14589.26, -576.71, 0.89, -0.45, 47.86, 65.15, 72, "B20", false },
		{ "NHT_075", "building_12", 0.48, -14548.29, -499.51, 0.89, -0.45, 115.15, 62.37, 49.72, "B20", false },
		{ "NHT_076", "building_12", 0.34, -14515.66, -373.24, 0, 1, 81.3, 44.03, 35.1, "B20", false },
		{ "NHT_077", "building_09", 0.57, -14634.9, -391.81, 0, 1, 150, 81.3, 59.83, "B20", false },
		{ "NHT_078", "building_01", 0.61, -14767.58, -395.36, 0, 1, 88.54, 88.54, 72, "B20", false },
		{ "NHT_079", "building_07", 0.39, -14845.04, -382.94, 0, 1, 46.84, 63.76, 70.46, "B20", false },
		{ "NHT_080", "building_03", 0.37, -14914.23, -371.04, 0, 1, 67.56, 40.04, 29.03, "B20", false },
		{ "NHT_081", "building_02", 0.79, -14894, -1122, -1, -0, 110, 110, 62.26, "B21", true },
		{ "NHT_082", "building_08", 0.32, -14923.34, -964.39, -1, -0, 42.77, 51.33, 88.32, "B21", true },
		{ "NHT_083", "building_09", 0.3, -14727.49, -1238.85, -0.67, -0.74, 79.81, 43.26, 31.83, "B21", false },
		{ "NHT_084", "building_12", 0.34, -14627.04, -1341.78, -0.76, -0.65, 80.96, 43.85, 34.96, "B21", false },
		{ "NHT_085", "building_04", 0.31, -14573.36, -1406.6, -0.76, -0.65, 65.25, 41.16, 41.65, "B21", false },
		{ "NHT_086", "building_04", 0.32, -14523.49, -1463.66, -0.76, -0.65, 67.78, 42.76, 43.27, "B21", false },
		{ "NHT_087", "building_02", 0.3, -14466.08, -1444.08, 0.86, -0.52, 42.16, 42.16, 23.86, "B21", false },
		{ "NHT_088", "building_03", 0.39, -14582.04, -1305.78, 0.81, 0.59, 71.44, 42.34, 30.7, "B21", false },
		{ "NHT_089", "building_09", 0.32, -14636.4, -1233.78, 0.81, 0.59, 83.86, 45.45, 33.45, "B21", false },
		{ "NHT_090", "building_12", 0.41, -14700.17, -1152.9, 0.81, 0.59, 98.45, 53.32, 42.51, "B21", false },
		{ "NHT_091", "building_01", 0.49, -14814.03, -1030.48, 0.7, 0.71, 70.96, 70.96, 57.71, "B21", false },
		{ "NHT_092", "building_01", 0.48, -14914.21, -1028.79, -1, -0, 69.58, 69.58, 56.59, "B21", false },
		{ "NHT_093", "building_08", 0.32, -13973.15, -2148.79, 1, -0, 43.59, 52.3, 90, "B22", true },
		{ "NHT_094", "building_02", 0.76, -14000.07, -2307.87, -0, -1, 106.2, 106.2, 60.1, "B22", true },
		{ "NHT_095", "building_04", 0.52, -14076.12, -2163.01, -0.02, 1, 110.21, 69.53, 70.35, "B22", false },
		{ "NHT_096", "building_09", 0.57, -14298.3, -2182.04, -0.85, 0.52, 150, 81.3, 59.83, "B22", false },
		{ "NHT_097", "building_12", 0.31, -14373.06, -2340.23, -0, -1, 75.85, 41.08, 32.75, "B22", false },
		{ "NHT_098", "building_03", 0.8, -14258.23, -2317.23, -0, -1, 147.13, 87.2, 63.22, "B22", false },
		{ "NHT_099", "building_01", 0.61, -14128.79, -2316.63, -0, -1, 88.54, 88.54, 72, "B22", false },
		{ "NHT_100", "building_07", 0.4, -13979.58, -2226.07, 1, -0, 47.86, 65.15, 72, "B22", false },
		{ "NHT_101", "building_08", 0.32, -12888.15, -964.79, 1, -0, 43.59, 52.3, 90, "B23", true },
		{ "NHT_102", "building_04", 0.52, -12916.98, -1142.27, -0, -1, 110, 69.4, 70.22, "B23", true },
		{ "NHT_103", "building_09", 0.51, -13024.61, -974.96, 0.05, 1, 134.14, 72.7, 53.5, "B23", false },
		{ "NHT_104", "building_03", 0.8, -13228.62, -990.79, -0.89, 0.46, 147.13, 87.2, 63.22, "B23", false },
		{ "NHT_105", "building_12", 0.33, -13296.77, -1154.99, -0, -1, 80.44, 43.57, 34.73, "B23", false },
		{ "NHT_106", "building_03", 0.8, -13169.77, -1133.24, -0, -1, 147.13, 87.2, 63.22, "B23", false },
		{ "NHT_107", "building_01", 0.61, -13045.95, -1132.63, -0, -1, 88.54, 88.54, 72, "B23", false },
		{ "NHT_108", "building_02", 0.65, -12907, -1051, 1, -0, 90, 90, 50.94, "B23", false },
		{ "NHT_109", "building_08", 0.32, -14922.85, -2148.79, -1, -0, 43.59, 52.3, 90, "B24", true },
		{ "NHT_110", "building_02", 0.76, -14895.9, -2307.9, 0, -1, 106.2, 106.2, 60.11, "B24", true },
		{ "NHT_111", "building_07", 0.4, -14722.22, -2078.49, 0.85, 0.52, 47.86, 65.15, 72, "B24", false },
		{ "NHT_112", "building_07", 0.4, -14916.42, -2201.93, -1, -0, 47.86, 65.15, 72, "B24", false },
		{ "NHT_113", "building_12", 0.62, -14763, -2320.38, 0, -1, 150, 81.24, 64.77, "B24", false },
		{ "NHT_114", "building_09", 0.57, -14599.46, -2320.35, 0, -1, 150, 81.3, 59.83, "B24", false },
		{ "NHT_115", "building_03", 0.8, -14192.91, -1237, -0.86, 0.52, 147.13, 87.2, 63.22, "B25", false },
		{ "NHT_116", "building_09", 0.57, -14274.58, -1366.43, -0.86, 0.52, 150, 81.3, 59.83, "B25", false },
		{ "NHT_117", "building_12", 0.62, -14056.43, -1035.94, -0.39, -0.92, 150, 81.24, 64.77, "B26", false },
		{ "NHT_118", "building_02", 0.37, -13965.46, -1090.3, -0.39, -0.92, 51.74, 51.74, 29.28, "B26", false },
		{ "NHT_119", "building_12", 0.62, -13825.53, -1077.39, 0.89, -0.45, 150, 81.24, 64.77, "B26", false },
		{ "NHT_120", "building_02", 0.65, -13771.88, -962.09, 0.89, -0.45, 90, 90, 50.94, "B26", false },
		{ "NHT_121", "building_07", 0.34, -13815.19, -830.47, 0.75, 0.66, 41.1, 55.95, 61.83, "B26", false },
		{ "NHT_122", "building_09", 0.57, -13987.92, -793.32, -0.92, 0.4, 150, 81.3, 59.83, "B26", false },
		{ "NHT_123", "building_04", 0.53, -14048.61, -919.03, -0.92, 0.4, 112.79, 71.16, 72, "B26", false },
		{ "NHT_124", "building_08", 0.32, -13421.79, -377.15, 0, 1, 43.59, 52.3, 90, "B27", true },
		{ "NHT_125", "building_03", 0.3, -13842.49, -408.53, -0.53, -0.85, 55.36, 32.81, 23.79, "B27", false },
		{ "NHT_126", "building_12", 0.59, -13677.13, -499.06, -0.62, -0.78, 143.17, 77.54, 61.82, "B27", false },
		{ "NHT_127", "building_01", 0.61, -13573.18, -574.44, -0.62, -0.78, 88.54, 88.54, 72, "B27", false },
		{ "NHT_128", "building_01", 0.59, -13500.63, -634.1, -0.62, -0.78, 85.15, 85.15, 69.24, "B27", false },
		{ "NHT_129", "building_09", 0.45, -13389.22, -725.05, -0.53, -0.85, 117.78, 63.83, 46.98, "B27", false },
		{ "NHT_130", "building_09", 0.57, -13282.45, -657.79, 0.88, -0.48, 150, 81.3, 59.83, "B27", false },
		{ "NHT_131", "building_07", 0.4, -13319.19, -570.05, 0.49, 0.87, 47.48, 64.64, 71.43, "B27", false },
		{ "NHT_132", "building_12", 0.62, -13526, -391.62, 0, 1, 150, 81.24, 64.77, "B27", false },
		{ "NHT_133", "building_07", 0.4, -13635.07, -383.58, 0, 1, 47.86, 65.15, 72, "B27", false },
		{ "NHT_134", "building_07", 0.4, -13693.53, -383.58, 0, 1, 47.86, 65.15, 72, "B27", false },
		{ "NHT_135", "building_02", 0.44, -13758.77, -381.92, 0, 1, 61.83, 61.83, 35, "B27", false },
		{ "NHT_136", "building_08", 0.4, -14916.46, -853.88, -1, -0, 54.24, 65.09, 112, "B28", true },
		{ "NHT_137", "building_02", 0.34, -14845.51, -635.98, -0.41, 0.91, 47.29, 47.29, 26.76, "B28", false },
		{ "NHT_138", "building_04", 0.53, -14913.42, -694.4, -1, -0, 112.79, 71.16, 72, "B28", false },
		{ "NHT_139", "building_07", 0.4, -14916.42, -778.62, -1, -0, 47.86, 65.15, 72, "B28", false },
		{ "NHT_140", "building_01", 0.51, -14720.58, -934.11, -0.7, -0.71, 73.52, 73.52, 59.79, "B28", false },
		{ "NHT_141", "building_03", 0.8, -14590.26, -1079.16, -0.81, -0.59, 147.13, 87.2, 63.22, "B28", false },
		{ "NHT_142", "building_04", 0.53, -14513.98, -1197.53, -0.81, -0.59, 112.79, 71.16, 72, "B28", false },
		{ "NHT_143", "building_07", 0.4, -14408.97, -1331.07, -0.7, -0.71, 47.86, 65.15, 72, "B28", false },
		{ "NHT_144", "building_03", 0.8, -14361.23, -1227.06, 0.86, -0.52, 147.13, 87.2, 63.22, "B28", false },
		{ "NHT_145", "building_02", 0.48, -14291.96, -1131.65, 0.86, -0.52, 67.32, 67.32, 38.1, "B28", false },
		{ "NHT_146", "building_12", 0.62, -14417.32, -1025.12, 0.57, 0.82, 150, 81.24, 64.77, "B28", false },
		{ "NHT_147", "building_02", 0.52, -14511.24, -954.52, 0.57, 0.82, 72.74, 72.74, 41.17, "B28", false },
		{ "NHT_148", "building_09", 0.57, -14720.51, -773.53, 0.73, 0.68, 149.05, 80.78, 59.45, "B28", false },
		{ "NHT_149", "building_09", 0.57, -14388.23, -846.41, -0.57, -0.82, 150, 81.3, 59.83, "B29", false },
		{ "NHT_150", "building_01", 0.45, -14294.15, -922.19, -0.57, -0.82, 64.47, 64.47, 52.43, "B29", false },
		{ "NHT_151", "building_12", 0.56, -14200.91, -931.41, 0.92, -0.4, 136.32, 73.83, 58.86, "B29", false },
		{ "NHT_152", "building_03", 0.8, -14146.66, -791.11, 0.92, -0.4, 147.13, 87.2, 63.22, "B29", false },
		{ "NHT_153", "building_12", 0.62, -14082.78, -652.93, 0.92, -0.4, 150, 81.24, 64.77, "B29", false },
		{ "NHT_154", "building_04", 0.48, -14008.77, -509.91, 0.9, -0.43, 101.3, 63.91, 64.67, "B29", false },
		{ "NHT_155", "building_04", 0.4, -13984.93, -377.85, 0, 1, 85.12, 53.7, 54.34, "B29", false },
		{ "NHT_156", "building_09", 0.57, -14115.48, -391.65, 0, 1, 150, 81.3, 59.83, "B29", false },
		{ "NHT_157", "building_03", 0.8, -14276.14, -394.6, 0, 1, 147.13, 87.2, 63.22, "B29", false },
		{ "NHT_158", "building_01", 0.38, -14383.57, -378.43, 0, 1, 54.85, 54.85, 44.61, "B29", false },
		{ "NHT_159", "building_03", 0.8, -14433.09, -574.68, -0.89, 0.45, 147.13, 87.2, 63.22, "B29", false },
		{ "NHT_160", "building_09", 0.52, -14508.22, -707.15, -0.89, 0.45, 136.17, 73.8, 54.31, "B29", false },
	}
	ZB.trees = {
		{ -14937.44, -564.32, "Tree1" },
		{ -14372.85, -1503.44, "Tree1" },
		{ -14057.31, -1753.88, "Tree3" },
		{ -14030.34, -1750.52, "Tree3" },
		{ -14021.43, -1693.95, "Tree3" },
		{ -13967.93, -1749.83, "Tree3" },
		{ -13973.76, -1686.28, "Tree3" },
		{ -13957.33, -1625.89, "Tree3" },
		{ -14625.44, -2009.2, "Tree1" },
		{ -14573.1, -1962, "Tree1" },
		{ -14586.47, -1899.81, "Tree1" },
		{ -13888.2, -635.53, "Tree1" },
		{ -13889.75, -595.97, "Tree1" },
		{ -13883.33, -528.58, "Tree1" },
		{ -13849.42, -573.09, "Tree1" },
		{ -13850.46, -537.51, "Tree1" },
		{ -14341.91, -1842.33, "Tree1" },
		{ -14318.99, -1843.77, "Tree1" },
		{ -14297.84, -1790.67, "Tree1" },
		{ -14921.09, -2054.9, "Tree1" },
		{ -14930.19, -1987.56, "Tree1" },
		{ -14890.16, -2006.9, "Tree1" },
		{ -14871.17, -1944.58, "Tree1" },
		{ -14873.29, -1908, "Tree1" },
		{ -13700.65, -1100.29, "Tree3" },
		{ -13575.39, -873.95, "Tree1" },
		{ -13557.93, -809.62, "Tree1" },
		{ -13509.89, -1092.17, "Tree1" },
		{ -13510.18, -1054.04, "Tree1" },
		{ -13507.43, -948.64, "Tree1" },
		{ -13504.02, -909.35, "Tree1" },
		{ -13511.66, -868.56, "Tree1" },
		{ -13531.2, -827.43, "Tree1" },
		{ -13528.17, -768.13, "Tree1" },
		{ -13465.76, -1103.29, "Tree1" },
		{ -13456.86, -1072.01, "Tree1" },
		{ -13463.2, -1022.64, "Tree1" },
		{ -13478.99, -973.04, "Tree1" },
		{ -13479.67, -912.4, "Tree1" },
		{ -13477.74, -854.83, "Tree1" },
		{ -13464.53, -819.4, "Tree1" },
		{ -13424.2, -1142.26, "Tree1" },
		{ -13435.66, -1102.11, "Tree1" },
		{ -13421.47, -1045.84, "Tree1" },
		{ -13435.19, -1016.7, "Tree1" },
		{ -13435.97, -927.31, "Tree1" },
		{ -13435.77, -873.31, "Tree1" },
		{ -14829.94, -1410.44, "Tree3" },
		{ -14666.85, -1552.68, "Tree3" },
		{ -13301.62, -444.37, "Tree3" },
		{ -13131.49, -476.73, "Tree3" },
		{ -13036.76, -451.55, "Tree3" },
		{ -14757.99, -482.6, "Tree3" },
		{ -14650.8, -473.03, "Tree3" },
		{ -14506.04, -416.33, "Tree3" },
		{ -14847.57, -974.36, "Tree3" },
		{ -14660.22, -1305.65, "Tree3" },
		{ -14365.27, -2258.04, "Tree3" },
		{ -14182.63, -2256.38, "Tree3" },
		{ -14192.6, -2167.94, "Tree3" },
		{ -14110.19, -2219.07, "Tree3" },
		{ -13292.71, -1050.25, "Tree3" },
		{ -13137.59, -1031.97, "Tree3" },
		{ -13129.28, -955.46, "Tree3" },
		{ -13044.82, -1037.41, "Tree3" },
		{ -14818.14, -2219.59, "Tree3" },
		{ -14823.96, -2150.94, "Tree3" },
		{ -14729.15, -2239.4, "Tree3" },
		{ -14730.76, -2175.74, "Tree3" },
		{ -14665.41, -2242.13, "Tree3" },
		{ -14513.04, -2343.99, "Tree3" },
		{ -14245.39, -1462.57, "Tree1" },
		{ -14236.1, -1407.84, "Tree1" },
		{ -14191.5, -1466.1, "Tree1" },
		{ -14176.57, -1423.64, "Tree1" },
		{ -14183.57, -1365.23, "Tree1" },
		{ -14135.24, -1463.5, "Tree1" },
		{ -14140.97, -1427.42, "Tree1" },
		{ -14130.18, -1369.41, "Tree1" },
		{ -14151.33, -1312.35, "Tree1" },
		{ -14141.73, -1274, "Tree1" },
		{ -14101.76, -1461.9, "Tree1" },
		{ -14101.85, -1422.26, "Tree1" },
		{ -14082.86, -1364.09, "Tree1" },
		{ -14089.89, -1314.73, "Tree1" },
		{ -14098.45, -1260.51, "Tree1" },
		{ -14101.03, -1232.42, "Tree1" },
		{ -14091.4, -1175.44, "Tree1" },
		{ -14053.57, -1453.55, "Tree1" },
		{ -14050.51, -1405.88, "Tree1" },
		{ -14041.3, -1373, "Tree1" },
		{ -14049.34, -1324.09, "Tree1" },
		{ -14036.04, -1269.42, "Tree1" },
		{ -14038.26, -1231.65, "Tree1" },
		{ -14002.28, -1456.43, "Tree1" },
		{ -14009.8, -1419.91, "Tree1" },
		{ -14003.98, -1358.32, "Tree1" },
		{ -13992.65, -1314.15, "Tree1" },
		{ -14007.6, -1263.47, "Tree1" },
		{ -13985.47, -1223.53, "Tree1" },
		{ -13945.01, -1412.11, "Tree1" },
		{ -13955.87, -1352.59, "Tree1" },
		{ -13945.38, -1317.66, "Tree1" },
		{ -13962.19, -1264.85, "Tree1" },
		{ -13951.03, -1224.29, "Tree1" },
		{ -13903.37, -1281.49, "Tree1" },
		{ -13653.93, -440.56, "Tree3" },
		{ -13475.22, -686.28, "Tree3" },
		{ -13492.8, -496.56, "Tree3" },
		{ -13406.07, -577.85, "Tree3" },
		{ -13402.24, -531.91, "Tree3" },
		{ -13408.36, -442.33, "Tree3" },
		{ -14824.13, -826.83, "Tree3" },
		{ -14824.79, -689.96, "Tree3" },
		{ -14716.13, -860.23, "Tree3" },
		{ -14677.48, -1009.35, "Tree3" },
		{ -14632.43, -925.49, "Tree3" },
		{ -14677.3, -861.18, "Tree3" },
		{ -14563.15, -896.32, "Tree3" },
		{ -14474.61, -1258.44, "Tree3" },
		{ -14477.81, -1150.08, "Tree3" },
		{ -14505.78, -1080.54, "Tree3" },
		{ -14407.27, -1172.08, "Tree3" },
		{ -14419.04, -1095.2, "Tree3" },
		{ -14332.81, -1097.47, "Tree3" },
		{ -14470.26, -796.35, "Tree3" },
		{ -14425.69, -713.51, "Tree3" },
		{ -14347.77, -786.3, "Tree3" },
		{ -14356.57, -724.51, "Tree3" },
		{ -14348.28, -655.86, "Tree3" },
		{ -14349.32, -563.56, "Tree3" },
		{ -14342.57, -469.44, "Tree3" },
		{ -14257.95, -820.59, "Tree3" },
		{ -14284.18, -725.55, "Tree3" },
		{ -14281.45, -665.75, "Tree3" },
		{ -14301.5, -533.55, "Tree3" },
		{ -14300.15, -472.1, "Tree3" },
		{ -14171.14, -663.18, "Tree3" },
		{ -14193.97, -541.79, "Tree3" },
		{ -14209.73, -450.4, "Tree3" },
		{ -14102.57, -538.95, "Tree3" },
		{ -14092.21, -466.32, "Tree3" },
	}
	-- BOWLINE's look (its own quarter: low brick and plaster under the city's towers, warm against Neon Harbor's glass)
	ZB.look = { walls = { { 178, 92, 64 }, { 196, 128, 88 }, { 160, 74, 58 }, { 214, 176, 128 }, { 140, 96, 76 }, { 226, 204, 168 } },
		trim = { 70, 46, 38 }, awning = { { 40, 108, 96 }, { 150, 52, 44 }, { 214, 160, 52 } } }
	-- the gardens' grass in W.height (inside a garden or pocket park's lot, under no deck)
	local G = {}
	for _, g in ZB.grass do
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for i = 1, #g, 2 do x0, x1, z0, z1 = math.min(x0, g[i]), math.max(x1, g[i]), math.min(z0, g[i + 1]), math.max(z1, g[i + 1]) end
		table.insert(G, { g = g, x0 = x0, x1 = x1, z0 = z0, z1 = z1 })
	end
	function ZB.grassAt(x: number, z: number): boolean
		for _, e in G do
			if x >= e.x0 and x <= e.x1 and z >= e.z0 and z <= e.z1 then
				local g, ins = e.g, false
				local n = #g // 2
				for i = 1, n do
					local j = i % n + 1
					local ax, az, bx, bz = g[2 * i - 1], g[2 * i], g[2 * j - 1], g[2 * j]
					if (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end
				end
				if ins then return true end
			end
		end
		return false
	end
	ZB.spots = { { "Bowline's middle (Z1b)", P(-14250, -1250) }, { "Bowline's five-way (Z1b)", P(-13906, -1504) } }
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
	if W.Z1b.grassAt(x, z) then return W.SURF, "Grass" end -- (contract Z1b: Bowline's gardens)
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
-- (contract Z1b) Bowline's places and its streets' names, after Z1's
for _, s in W.Z1b.spots do table.insert(W.Spots, s) end
for _, r in W.Z1b.names do table.insert(W.Map.roads, r) end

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
