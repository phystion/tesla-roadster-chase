-- layouts/east_z4b.lua (contract Z4b, 2026-11-23): a COPY of layouts/east.lua as built (SHA-256
-- FFCF2E3D3F6BE2EB2667FCB7B46369E53ECC6512B794B339222810D3C883D176) with Summit City's terraced district "Highstep" (the block CONTRACT Z4b, written by
-- tools/z4b_layout.py). To build it, copy it over layouts/east.lua (the built one kept as pre/Z4b/layouts/east.lua):
-- reports/Z4b.md, "Run order".
-- map-expansion/layouts/east.lua: the EAST (contracts/J_east_frame.md; layout.lua's region "east", built after the
-- west), as data in south's and the mainland's layout shape for the same builders: the east land, all snow, with its
-- north-south ridge and the sea round it; SUMMIT CITY's ring road (its south side climbs over the ridge, its north side
-- runs through it in an open cutting), two street grids on the plain at the ridge's feet, three streets over the ridge,
-- a crest road and one switchback; the Eastway's sea bridge from the mainland's Eastway; the world's border carried
-- round it. Frames only: no buildings, props, signals, signs or sidewalks (the city kit builds those from W.Grids), no
-- tunnel tube (W.Tunnels marks the cutting for it), no falling snow.
-- ROADS WITH HEIGHTS, in City 2's manner (city2/layout.lua): a road's height is in its nodes; the ground under a deck
-- is bare and 1.2 lower, and beside it benched to the road's own height and back to the hillside (W.height below).
-- Every junction is level: each road is level for 30 studs from a junction's node.
-- Every number is world studs, +x east, +z south.
-- THE FOURTH WORLD LAYOUT (contracts/L_cities_closer.md, 2026-11-21: the user drove the built frame and found Summit
-- City "too far too"; the approved picture: tools/frame_overview_v4.py): THE CITY STANDS (-6,200, +2,200) FROM WHERE IT
-- WAS FIRST BUILT: the ring road's box x 15,000 .. 19,600, z -1,700 .. 2,100, the flank grids, the three streets over
-- the ridge, the crest road and the switchback with it (the designs are the third layout's, only moved; node names
-- made from places change), the ridge along x 17,300. ITS LAND IS DRAWN AGAIN, SMALLER: it lies between Halo City's
-- cape, the mainland's trimmed east coast and Coral Key. The mainland's Eastway ends at (11900, 576) now
-- (layouts/main.lua), so the bridge is short: about 3,140 studs. The land reaches west of x 15,616 and, south of
-- z 3,744, west of x 16,384, into tiles the mainland's and south's slabs wrote as sea: W.Reshape.
-- _G.MX_RESHAPE = "sea" (nil for every ordinary run): W.height gives the sea floor everywhere, so 20_terrain.lua
-- "reshape" run with it set writes W.Reshape's tiles back as the sea they were (the reshape's undo).
local V3 = Vector3.new
local W = {}
local SEA_ONLY = _G.MX_RESHAPE == "sea"
W.root, W.label, W.tag = "MXEast", "MX East", "east"
-- its road data block right after the west's; its junctions with lights are the city's (MXE_...); the WorldBounds line
-- it replaces is the one the west's block wrote; its slip-road rows stand between its own comment lines; it names a
-- node of the mainland's block (the Eastway's last), so the new module is run before it is written
W.net = { name = "MX EAST", after = "-- MX WEST END\n", prefix = "MXE_", wasNote = " -- MX WEST: max was x 15412, z 10712", run = true }
W.Records = { beds = "EastBeds", bounds = "EastBounds", walls = "EastWalls" }
W.TerrainRecord = "EastTerrain"
-- (60_world.lua "traffic") the planning session's, after its gate: 2,775 cars planned with the east in
W.TrafficCap = { from = "	MaxCars = 2600, -- MX WEST: was 2000; MX MAIN: was 1600; MX SOUTH: was 900; CITY2: was 700;", to = "	MaxCars = 3000, -- MX EAST: was 2600; MX WEST: was 2000; MX MAIN: was 1600; MX SOUTH: was 900; CITY2: was 700;", was = 2600, now = 3000 }
W.TOP = 0.4
W.SURF = -0.2 -- the plain's visible ground
W.SEA = -3
W.FLOOR = -22
-- (10_clear.lua walks a bed's line until it is past this shore, going south: the east's one bed is given only where it
-- lies on today's land, so no segment of it is ever past: the west's way)
W.OldShore = math.huge
local ROOT = W.root
local HALF = 33 -- a highway's half width: six lanes, no breakdown lane (the user, 2026-11-21)
local NOSE = 10 -- build/map/sliproads.lua's NOSE_PAD: a junction's opening in a highway's barrier = half the road + this
local SLIP = { exit = 110, merge = 110, reach = 80 } -- south's (the old Ring's own numbers of 2026-10-27)
-- RoadNetwork.slipSides caps an exit or a merge lane to 80 % of the highway edge it runs on, less 2: the least edge
-- beside a junction that keeps the lanes whole (140: the west's rule)
local LANE_EDGE = (math.max(SLIP.exit, SLIP.merge) + 2) / 0.8
local WIDE = { kind = "road", width = 52, lanes = 4, speed = 70 } -- south's boulevard
local NARROW = { kind = "road", width = 36, lanes = 2, speed = 55 } -- south's street
local WALK = { wide = 14, narrow = 12 }
local EDGE = NARROW.width / 2 -- (every avenue, and every street but the boulevard, is narrow)
local LAMPS = 240 -- a street's lamps (south's)
local DISTRICT = "SummitCity"
-- PEDS = false, as south's: Shared/Peds spreads PedConfig.Count people over every road with a sidewalk width in the road
-- data; the widths stand in W.Grids for the kit
local PEDS = false
local EASE = 60 -- every change of grade is a parabola this long (the bridges' profiles')
local FLAT = EASE / 2 -- a road is level this far from a junction's node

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
		assert(v % 1 == 0, "a node named by a place that is not in whole studs")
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
-- THE LAND: the approved picture's corners (counter-clockwise from its west shore's south end; convex), rounded with
-- radius 600; south's beach and sea floor outside it. Two neighbours' shores are copied here (the same rounding as
-- theirs: if either land changes, its copy must follow): the mainland's (layouts/main.lua's LAND_V4), for the bridge's
-- profile (where its deck leaves the mainland) and the sea between the two lands; Coral Key's (layouts/south.lua's
-- ISLAND after its SHIFT (-800, -1600), round 500), for the sea to it.
----------------------------------------------------------------------------------------
local LAND = { { 13900, 2400 }, { 13900, -756 }, { 15944, -2800 }, { 21000, -3600 }, { 23300, -1800 }, { 23200, 2200 }, { 20800, 4500 },
	{ 16200, 4300 } }
local ROUND = 600
W.Land = { corners = LAND, round = ROUND } -- (75_map.lua draws the beach and the shore along this outline)
local CORE = core(LAND, ROUND)
-- signed distance to the east land's shore (negative on land)
function W.sdf(x: number, z: number): number
	return polyD(CORE, x, z) - ROUND
end
local MAIN_CORE = core({ { -7600, 2290 }, { -8300, 300 }, { -7700, -2200 }, { -6500, -4200 }, { -4200, -6900 }, { -1600, -8400 }, { -900, -9500 },
	{ 1500, -9500 }, { 2200, -8400 }, { 6500, -8200 }, { 12300, -7800 }, { 14600, -5800 }, { 14600, -3300 }, { 13000, -2600 }, { 12300, -200 },
	{ 12000, 2290 } }, 600)
local function mainD(x: number, z: number): number
	return polyD(MAIN_CORE, x, z) - 600
end
local CORAL_CORE = core({ { 1000, 5300 }, { 2400, 4100 }, { 7200, 3900 }, { 12200, 4200 }, { 13800, 5700 }, { 12400, 7900 }, { 6700, 8300 }, { 2200, 7700 } }, 500)
local function coralD(x: number, z: number): number
	return polyD(CORAL_CORE, x, z) - 500
end
-- the points of a rounded land's shore: every `step` along each side and round each corner (the land is convex)
local function shorePoints(corners: { { number } }, round: number, step: number): { Vector3 }
	local c = core(corners, round)
	local out = {}
	for i, a in c do
		local b, q = c[i % #c + 1], c[(i - 2) % #c + 1]
		local A, B = P(a[1], a[2]), P(b[1], b[2])
		local u, before = (B - A).Unit, (A - P(q[1], q[2])).Unit
		-- (the land is left of each side: the sea is on its right)
		local n0, n1 = V3(before.Z, 0, -before.X), V3(u.Z, 0, -u.X)
		local turn = math.acos(math.clamp(n0:Dot(n1), -1, 1))
		local steps = math.max(1, math.ceil(turn * round / step))
		for k = 0, steps do table.insert(out, A + (n0 + (n1 - n0) * (k / steps)).Unit * round) end
		for t = 0, (B - A).Magnitude, step do table.insert(out, A + u * t + n1 * round) end
	end
	return out
end
-- THE SEA ROUND IT: 1,300 or more to the mainland's shore (its trimmed east coast and Halo City's cape), 1,500 or more
-- to Coral Key's (the contract's)
for _, q in shorePoints(LAND, ROUND, 16) do
	assert(math.abs(W.sdf(q.X, q.Z)) < 0.05, "a shore point that is not on the shore")
	assert(mainD(q.X, q.Z) >= 1300, ("less than 1,300 of sea to the mainland at (%.0f, %.0f)"):format(q.X, q.Z))
	assert(coralD(q.X, q.Z) >= 1500, ("less than 1,500 of sea to Coral Key at (%.0f, %.0f)"):format(q.X, q.Z))
end

-- THE TERRAIN WRITTEN (city2/20_terrain.lua): NEW (W.Slabs: recorded, "undo" clears it): everything east of the
-- mainland's slabs (their east edge x 15,616) to x 25,088, 876 past the border, from z -5,472 to 3,744; and, east of
-- south's sea (its second slab reaches x 16,384 south of z 3,744), from z 3,744 to 6,048. Two slabs, so no tile
-- straddles that corner. Nothing stands there once the third layout's east is undone: a tile that holds any terrain is
-- kept (expect none).
-- WRITTEN AGAIN (W.Reshape, 20_terrain.lua "reshape": no record): the mainland's and south's own tiles, plain sea
-- today, that the east land or its beach reaches: every tile of the mainland's three eastern slabs and of south's
-- second (their grids: copies of layouts/main.lua's W.Slabs 1, 4, 5 and layouts/south.lua's W.Slabs 2) with a point of
-- its 9 x 9 lattice within 190 of the shore, which is the tile writer's own test for a tile it lays voxel by voxel. So
-- no tile outside the list holds any beach (150 wide), and neither neighbour's own shore is anywhere near one
-- (asserted: 600 or more). Written to y 40 at least (the ground in them ends under 34). Its undo: "reshape" with
-- _G.MX_RESHAPE = "sea".
W.Slabs = {
	{ x0 = 15616, x1 = 25088, z0 = -5472, z1 = 3744 },
	{ x0 = 16384, x1 = 25088, z0 = 3744, z1 = 6048 },
}
W.MergeX = -math.huge -- (every tile far from the land is plain sea)
do
	local THEIRS = { { x0 = -11008, x1 = 15616, z0 = -10496, z1 = -2400 }, { x0 = 11424, x1 = 15616, z0 = -2400, z1 = 2976 },
		{ x0 = 12192, x1 = 15616, z0 = 2976, z1 = 3744 }, { x0 = 4000, x1 = 16384, z0 = 3744, z1 = 11264 } }
	local tiles = {}
	for _, S in THEIRS do
		for x = S.x0, S.x1 - 1, 256 do
			for z = S.z0, S.z1 - 1, 256 do
				local x1, z1 = math.min(x + 256, S.x1), math.min(z + 256, S.z1)
				-- (cheap first: a tile's half diagonal is 182)
				if W.sdf((x + x1) / 2, (z + z1) / 2) <= 190 + 182 then
					local nearest, others = math.huge, math.huge
					for i = 0, 8 do
						for k = 0, 8 do
							local px, pz = x + (x1 - x) * i / 8, z + (z1 - z) * k / 8
							nearest, others = math.min(nearest, W.sdf(px, pz)), math.min(others, mainD(px, pz), coralD(px, pz))
						end
					end
					if nearest <= 190 then
						assert(others >= 600, "a tile the east land reaches holds a neighbour's shore")
						table.insert(tiles, { x0 = x, x1 = x1, z0 = z, z1 = z1 })
					end
				end
			end
		end
	end
	W.Reshape = { tiles = tiles, clearTo = 40 }
end

----------------------------------------------------------------------------------------
-- THE RIDGE: north-south along x 17,300: 90 high on its level crest from z -1,900 to 2,300 (200 past the ring road's
-- north and south sides: the ring's cutting, 137 wide each side of its line at the top, lies wholly in the level
-- crest), each flank falling to the plain over 1,100 as a smoothstep (the steepest slope 1.5 x 90 / 1,100 = 12.3 %,
-- half way down), its two ends running down over 900 inside the land (rounded: an ellipse's quarter in plan): its
-- north foot at z -2,800 is 215 inside the north shore, its south foot at z 3,200 1,150 inside the south shore.
----------------------------------------------------------------------------------------
local RIDGE = { x = 17300, z0 = -1900, z1 = 2300, h = 90, flank = 1100, ends = 900 }
-- the ridge's height over the plain at (x, z), and how far out on it that is (0 on the crest line .. 1 at its foot)
local function ridge(x: number, z: number): (number, number)
	local out = math.sqrt(((x - RIDGE.x) / RIDGE.flank) ^ 2 + (math.max(RIDGE.z0 - z, 0, z - RIDGE.z1) / RIDGE.ends) ^ 2)
	return RIDGE.h * (1 - smooth(out)), out
end

----------------------------------------------------------------------------------------
-- THE ROADS
----------------------------------------------------------------------------------------
W.Chains, W.Slips, W.Signals, W.Existing, W.Grids = {}, {}, {}, {}, {}
-- A CLIMBING ROAD'S DECK PIECES ARE SHORT. The road layer caps the ground under every deck piece on the ground whose
-- top is under y 40, and for a stud beside it (build/map/lib.lua clearTerrainUnderSurfaces: 1.2 under the piece's top,
-- but nowhere higher than 1.2 under the top at the piece's MIDDLE): under the upper half of a sloped piece, and along
-- its edge there, the ground ends up lower by the grade x the distance from the piece's middle. City 2 keeps its
-- climbing pieces 24 .. 28 long (1.8 at a piece's upper end on its steepest boulevard); so do the roads here: STEP.
local STEP = { street = 26, ramp = 48, leg = 60 } -- at 12.2 % (1.6), at 6 % (1.4), at 4.2 % (1.3)
-- A ROAD'S LINE IN THE PLAN, drawn from a start point along a heading (0 = east, pi / 2 = south, pi = west: a turn to
-- the right adds to it), kept in plain numbers { x, z }: a Vector3 holds 32-bit floats, 0.002 coarse this far out.
local function newPath(x: number, z: number, heading: number): any
	return { x = x, z = z, heading = heading, pts = { { x, z } } }
end
-- straight on for `len`: a node at each of `pins` (distances along it, rising) and at its end (not there when `open`),
-- the stretches between them cut into equal steps of at most `step`
local function straight(path: any, len: number, step: number, pins: { number }?, open: boolean?)
	local dx, dz = math.cos(path.heading), math.sin(path.heading)
	local stops = { 0 }
	for _, d in pins or {} do table.insert(stops, d) end
	table.insert(stops, len)
	for k = 2, #stops do
		local n = math.ceil((stops[k] - stops[k - 1]) / step - 1e-9)
		for m = 1, n do
			local d = stops[k - 1] + (stops[k] - stops[k - 1]) * m / n
			if not (open and k == #stops and m == n) then table.insert(path.pts, { path.x + dx * d, path.z + dz * d }) end
		end
	end
	path.x, path.z = path.x + dx * len, path.z + dz * len
end
-- a bend of `radius` through `turn` radians (to the right when positive), in equal chords of at most `chord`: a node at
-- each chord's end (not at the bend's own end when `open`)
local function bend(path: any, radius: number, turn: number, chord: number, open: boolean?)
	local side = if turn > 0 then 1 else -1
	local h = path.heading
	-- its centre: `radius` to the right of the heading for a right turn (the right of heading h is (-sin h, cos h))
	local cx, cz = path.x - side * radius * math.sin(h), path.z + side * radius * math.cos(h)
	local n = math.max(2, math.ceil(radius * math.abs(turn) / chord - 1e-9))
	for k = 1, n do
		local a = h + turn * k / n
		local x, z = cx + side * radius * math.sin(a), cz - side * radius * math.cos(a)
		if k < n or not open then table.insert(path.pts, { x, z }) end
		if k == n then path.x, path.z = x, z end
	end
	path.heading = h + turn
end
-- how far along a line { { x, z } } each of its points is (flat)
local function along(pts: { { number } }): { number }
	local S = { 0 }
	for i = 2, #pts do S[i] = S[i - 1] + math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2) end
	return S
end
-- a profile's height at s (south's bridges'): the mean of its straight-line form (knots { s, y }) over the EASE studs
-- round s, so each change of grade is a parabola EASE long, the straight stretches are exact and no grade is steeper
-- than the knots'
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
-- a city street's chain: the boulevard's or the street's lanes (and its sidewalk width once PEDS is on)
local function street(wide: boolean, extra: any): any
	local walk = if not PEDS then nil elseif wide then WALK.wide else WALK.narrow
	return with(with(if wide then WIDE else NARROW, { root = ROOT, lampStep = LAMPS, district = DISTRICT, sidewalk = walk }), extra)
end

----------------------------------------------------------------------------------------
-- SUMMIT CITY's numbers. The ring road's box; the streets inset 320 in it: nine east-west at z -1,380 .. 1,780 (eight
-- gaps of 395), six avenues in two flank grids, each three avenues from its side of the ring to the ridge's foot (the
-- foot avenues x 16,200 and 18,400 stand where the ridge begins: both grids lie on the level plain). Indexes 1-based.
----------------------------------------------------------------------------------------
local RING = { x0 = 15000, z0 = -1700, x1 = 19600, z1 = 2100, r = 700 }
assert(RING.z0 >= RIDGE.z0 and RING.z1 <= RIDGE.z1, "the city does not lie beside the ridge's level crest")
local INSET = 320
local zs = {}
for k = 1, 9 do zs[k] = RING.z0 + INSET + 395 * (k - 1) end
assert(zs[9] == RING.z1 - INSET, "the streets do not fill the ring road's box")
local BOULEVARD = 5 -- the main boulevard: the middle street (z 200), WIDE from ring to ring over the ridge
local OVER = { 2, 5, 8 } -- the streets that cross the ridge from foot avenue to foot avenue: z -985, the boulevard, z 1,385
local RING_STREETS = { 3, 5, 7 } -- the streets that run on to the ring's west and east sides: the boulevard and every second from it
local FOOT = { west = RIDGE.x - RIDGE.flank, east = RIDGE.x + RIDGE.flank }
-- each flank: its tag, its nodes' names' prefix (one per kit grid: 45_signals.lua tells a grid's junctions by it), its
-- avenues west to east, `out` = the side its links leave by to the ring, `up` = the side the ridge is on
local FLANKS = {
	{ tag = "EW", prefix = "MXE_W_", xs = { RING.x0 + INSET, 15760, FOOT.west }, out = "w", up = "e" },
	{ tag = "EE", prefix = "MXE_E_", xs = { FOOT.east, 18840, RING.x1 - INSET }, out = "e", up = "w" },
}
local RIDGE_PREFIX = "MXE_R_" -- the nodes of the roads on the ridge
-- THE SWITCHBACK's numbers: the east flank's street z -195 (zs[k]) carried on west from the foot avenue up to the
-- crest road at z1, in three legs slanted `slant` from the fall line (so two hairpins of 140 degrees), every bend of
-- `radius` in chords of at most `chord` (16, where City 2's Summit Road has 22: a climbing bend's deck twists less the
-- shorter its pieces), a level `stub` at each end; it never climbs faster than `grade` (the limit is 8 %)
local SWITCH = { k = 4, z1 = -825, stub = 2 * FLAT, radius = 70, chord = 16, slant = math.rad(70), grade = 0.075 }

----------------------------------------------------------------------------------------
-- THE RING ROAD [MXER_], the game's highway, closed, clockwise (the inside on the right), from its west side's north
-- end: round each corner 6 points of its arc (chords of 157, south's), on each straight side a node at every junction
-- and at most 300 apart. A junction lies on a straight side, 50+ clear of the corners, where the ring is level, with
-- LANE_EDGE of ring on both its sides: so the north side's own two ends are no nodes (avenues 15,760 and 18,840 meet it
-- 60 from them: the ring runs from the corner's last arc point straight to the junction, 216 long, as south's ring does
-- at the start of three of its sides).
-- ITS SOUTH SIDE CLIMBS OVER THE RIDGE: up at 6 % from the side's east end, a level crest of 200 on the ridge's top
-- (y 90), down at 6 % to its west end: 1,500 + 200 + 1,500 = the side's whole 3,200 (so the easing's first and last
-- 30 studs lie on the corners' last chords, which get a node there). Nodes at each easing's ends and middle, the ramps
-- cut every 48 (STEP). The ground is benched up to it (W.height): an embankment, up to 34 high over the lower flanks.
-- ITS NORTH SIDE GOES THROUGH THE RIDGE level at y 0 in an open cutting (W.height: the ground cut to the road's level
-- across the deck + 14 each side, the walls sloping out 1 : 1), with nodes at the ridge's feet and under its crest;
-- W.Tunnels marks the stretch from foot to foot for the tunnel's contract.
----------------------------------------------------------------------------------------
local RING_GRADE, CREST = 0.06, 200
local sideX, sideZ = RING.x1 - RING.x0 - 2 * RING.r, RING.z1 - RING.z0 - 2 * RING.r -- the straight sides' lengths
local RING_KNOTS
do
	local ramp = RIDGE.h / RING_GRADE
	local crest0 = (sideX - CREST) / 2
	assert(crest0 >= ramp - 1e-6, "the ring's south side is too short to climb the ridge at its grade")
	-- (s along the south side from its east end, going west)
	RING_KNOTS = { { crest0 - ramp, 0 }, { crest0, RIDGE.h }, { crest0 + CREST, RIDGE.h }, { crest0 + CREST + ramp, 0 } }
end
local ring = newPath(RING.x0, RING.z0 + RING.r, 1.5 * math.pi)
local ringEast -- the south side's east end: its profile is counted from there
do
	-- each side's nodes, as distances from where its straight begins
	local n0, e0, w0 = RING.x0 + RING.r, RING.z0 + RING.r, RING.z1 - RING.r
	local northPins = { FLANKS[1].xs[2] - n0, FOOT.west - n0, RIDGE.x - n0, FOOT.east - n0, FLANKS[2].xs[2] - n0 }
	local eastPins, westPins, southPins = {}, {}, {}
	for _, k in RING_STREETS do
		table.insert(eastPins, zs[k] - e0)
		table.insert(westPins, 1, w0 - zs[k])
	end
	for _, pins in { { northPins, sideX }, { eastPins, sideZ }, { westPins, sideZ } } do
		for _, d in pins[1] do assert(d >= 50 and d <= pins[2] - 50, "a ring junction within 50 of a corner") end
	end
	for _, k in RING_KNOTS do
		for _, s in { k[1] - EASE / 2, k[1], k[1] + EASE / 2 } do
			if s > 0.5 and s < sideX - 0.5 then table.insert(southPins, s) end
		end
	end
	table.insert(southPins, sideX / 2)
	table.sort(southPins)
	local quarter, chord = math.pi / 2, 160 -- (7 chords of 157 round a corner)
	bend(ring, RING.r, quarter, chord, true)
	straight(ring, sideX, 300, northPins, true)
	bend(ring, RING.r, quarter, chord)
	straight(ring, sideZ, 300, eastPins)
	bend(ring, RING.r, quarter, chord)
	ringEast = #ring.pts
	straight(ring, sideX, STEP.ramp, southPins)
	local west = #ring.pts
	bend(ring, RING.r, quarter, chord)
	straight(ring, sideZ, 300, westPins)
	-- where the south side's easing reaches on to a corner's chord: a node at its end there (the west one first: it
	-- stands after the east one in the list)
	local function toward(a: { number }, b: { number }, d: number): { number }
		local len = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		assert(d < len - 0.5, "an easing longer than the corner's chord it reaches on to")
		return { a[1] + (b[1] - a[1]) * d / len, a[2] + (b[2] - a[2]) * d / len }
	end
	local lead, tail = EASE / 2 - RING_KNOTS[1][1], EASE / 2 - (sideX - RING_KNOTS[#RING_KNOTS][1])
	if tail > 0.5 then table.insert(ring.pts, west + 1, toward(ring.pts[west], ring.pts[west + 1], tail)) end
	if lead > 0.5 then
		table.insert(ring.pts, ringEast, toward(ring.pts[ringEast], ring.pts[ringEast - 1], lead))
		ringEast += 1
	end
end
local ringPts, ringNames, ringArc = {}, {}, { 0 }
do
	local n = #ring.pts
	assert(math.abs(ring.pts[n][1] - ring.pts[1][1]) < 0.01 and math.abs(ring.pts[n][2] - ring.pts[1][2]) < 0.01, "the ring does not close")
	local S = along(ring.pts)
	for i, p in ring.pts do
		ringPts[i] = V3(p[1], profileAt(RING_KNOTS, S[i] - S[ringEast]), p[2])
		ringNames[i] = ("MXER_%02d"):format(i)
	end
	ringPts[n], ringNames[n] = ringPts[1], ringNames[1]
	-- (how far along the laid deck each node is: the road layer's own measure, for the lamps' gaps)
	for i = 2, n do ringArc[i] = ringArc[i - 1] + (ringPts[i] - ringPts[i - 1]).Magnitude end
end
-- the ring's node at (x, z)
local function ringAt(x: number, z: number): number
	for i, p in ring.pts do
		if math.abs(p[1] - x) < 0.01 and math.abs(p[2] - z) < 0.01 then return i end
	end
	error(("no ring node at %.0f, %.0f"):format(x, z))
end
-- A ROAD MEETS THE RING at (x, z), on its inside (side 1) or its outside (-1), `half` its half width: the ring's
-- barrier gets the flat opening the slip roads' builder expects there (half the road + NOSE: its nose barrier fills
-- exactly that, and it trims the barrier only where an exit or a merge lane crosses), and no lamp stands within 150 of
-- it, where those lanes run. The ring is level there and both ring edges at the node take the lanes whole. Returns the
-- node's name.
local ringMouths, ringLampGaps = {}, {}
local function ringJunction(x: number, z: number, side: number, half: number): string
	local i = ringAt(x, z)
	for k = i - 1, i + 1 do assert(math.abs(ringPts[k].Y) < 1e-6, "a junction where the ring is not level: " .. ringNames[i]) end
	assert((ringPts[i] - ringPts[i - 1]).Magnitude >= LANE_EDGE - 0.01 and (ringPts[i + 1] - ringPts[i]).Magnitude >= LANE_EDGE - 0.01,
		"a ring junction with no room for its lanes: " .. ringNames[i])
	table.insert(ringMouths, { side = side, i = i, half = half + NOSE })
	table.insert(ringLampGaps, { ringArc[i] - 150, ringArc[i] + 150 })
	return ringNames[i]
end
table.insert(W.Chains, { name = "ERing", root = ROOT, kind = "highway", width = 2 * HALF, lanes = 6, speed = 95, pts = ringPts, nodes = ringNames,
	closed = true, lampStep = 220, lampGaps = ringLampGaps, mouths = ringMouths })
-- (the tunnel's contract) the ring's stretch through the ridge, from the node at its west foot to the one at its east
W.Tunnels = { { chain = "ERing", from = ringNames[ringAt(FOOT.west, RING.z0)], to = ringNames[ringAt(FOOT.east, RING.z0)] } }
-- THE LAND ROUND THE RING ROAD (the contract's): 300 or more of it outside the deck everywhere; outside its embankment
-- where it climbs (the south side: the bench reaches 120 off the deck's edge) and outside its cutting where it runs
-- through the ridge (the north side between the ridge's feet: 14 of shelf and the wall 1 : 1 up to 90)
for i, q in ringPts do
	local beside = 0
	if math.abs(q.Z - RING.z1) < 0.01 then
		beside = 120
	elseif math.abs(q.Z - RING.z0) < 0.01 and math.abs(q.X - RIDGE.x) <= RIDGE.flank then
		beside = 14 + RIDGE.h
	end
	assert(W.sdf(q.X, q.Z) <= -(HALF + beside + 300), "less than 300 of land outside the ring road at " .. ringNames[i])
end

----------------------------------------------------------------------------------------
-- THE TWO FLANK GRIDS, laid as south's grid (all on the plain, y 0):
--   the AVENUES, one chain each through every crossing. An avenue's deck reaches on over its end crossings to the edge
--   streets' far sides (the streets' blocks, trimmed at both ends, leave every crossing to the avenue): the middle
--   avenue has its stop line there (a junction box seen from the deck's end, twice the edge street's half width long),
--   the two others stand at the grid's corners (no paint and no lamp there);
--   the STREETS, one chain per block between two avenues, trimmed to the avenues' deck edges, a stop line at each end;
--   the LINKS on to the ring (the user, 2026-11-21: "Every boulevard + every 2nd street"; each meets the ring by an exit
--   and a merge lane, never square on): the middle avenue north, the boulevard and every second street from it out to
--   the ring's west or east side. None south: the ring climbs there. No sidewalk, no stop line at the ring (the link's
--   deck ends at the ring's: the lanes leave and join it `reach` studs before; no lamp along them). A west / east link
--   starts at its edge avenue's deck edge with a stop line, the north one at the avenue's deck end.
-- LIGHTS where the boulevard is involved. The kit's data per grid (the mainland's shape): its runs are the avenues
-- (they own the crossings), its crosses the streets; `links` = where its outside sidewalk is broken, per side: the
-- links to the ring and, on the ridge's side, the three streets that carry on over the ridge and the switchback.
----------------------------------------------------------------------------------------
for _, f in FLANKS do
	for i, x in f.xs do
		local pts, nodes, junctions = {}, {}, {}
		for k, z in zs do
			pts[k], nodes[k] = P(x, z), nodeName(f.prefix, x, z)
			if k > 1 and k < #zs then table.insert(junctions, { i = k, half = if k == BOULEVARD then WIDE.width / 2 else EDGE }) end
		end
		table.insert(W.Signals, nodes[BOULEVARD])
		local ch = street(false, { name = f.tag .. "Av" .. i, pts = pts, nodes = nodes, junctions = junctions, trim0 = -EDGE, trim1 = -EDGE })
		if i == 2 then
			table.insert(junctions, { i = 1, half = 2 * EDGE })
			table.insert(junctions, { i = #zs, half = 2 * EDGE })
		else
			-- (the deck's own length: its ends' boxes are counted from its start)
			local total = zs[#zs] - zs[1] + 2 * EDGE
			ch.noPaint = { { -1, 2 * EDGE + 1.5 }, { total - 2 * EDGE - 1.5, total + 1 } }
			ch.lampGaps = { { -1, 2 * EDGE + 16 }, { total - 2 * EDGE - 16, total + 1 } }
		end
		table.insert(W.Chains, ch)
	end
	for k, z in zs do
		for i = 1, 2 do
			table.insert(W.Chains, street(k == BOULEVARD, { name = ("%sSt%d_%d"):format(f.tag, k, i), pts = { P(f.xs[i], z), P(f.xs[i + 1], z) },
				nodes = { nodeName(f.prefix, f.xs[i], z), nodeName(f.prefix, f.xs[i + 1], z) }, trim0 = EDGE, trim1 = EDGE, stop0 = true, stop1 = true }))
		end
	end
	local links = { n = {}, s = {}, w = {}, e = {} }
	local function link(name: string, x: number, z: number, toX: number, toZ: number, wide: boolean, side: string)
		local road = if wide then WIDE else NARROW
		local from = nodeName(f.prefix, x, z)
		local onRing = ringJunction(toX, toZ, 1, road.width / 2)
		table.insert(W.Chains, with(road, { name = name, root = ROOT, lampStep = LAMPS, district = DISTRICT, pts = { P(x, z), P(toX, toZ) },
			nodes = { from, onRing }, trim0 = EDGE, stop0 = if side == "n" then nil else true, trim1 = HALF,
			lampGaps = { { INSET - EDGE - SLIP.reach - 20, INSET + 1 } } }))
		table.insert(W.Slips, { node = onRing, street = from, exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
		table.insert(links[side], { at = if side == "n" then x else z, width = road.width })
	end
	link(f.tag .. "LinkN", f.xs[2], zs[1], f.xs[2], RING.z0, false, "n")
	for _, k in RING_STREETS do
		link(("%sLink%d"):format(f.tag, k), if f.out == "w" then f.xs[1] else f.xs[3], zs[k], if f.out == "w" then RING.x0 else RING.x1, zs[k],
			k == BOULEVARD, f.out)
	end
	for _, k in OVER do
		table.insert(links[f.up], { at = zs[k], width = (if k == BOULEVARD then WIDE else NARROW).width })
	end
	if f.up == "w" then table.insert(links.w, { at = zs[SWITCH.k], width = NARROW.width }) end
	local runs, crosses = {}, {}
	for i, x in f.xs do runs[i] = { at = x, from = zs[1], to = zs[#zs] } end
	for k, z in zs do crosses[k] = { at = z, from = f.xs[1], to = f.xs[3], wide = k == BOULEVARD } end
	table.insert(W.Grids, { tag = f.tag, district = DISTRICT, prefix = f.prefix, axis = "z", runs = runs, crosses = crosses,
		box = { f.xs[1], zs[1], f.xs[3], zs[#zs] }, xs = f.xs, zs = zs, wideX = {}, wideZ = { [BOULEVARD] = true },
		widths = { wide = WIDE.width, narrow = NARROW.width }, sidewalk = WALK, ground = W.SURF, links = links, lights = true,
		joinClear = SLIP.reach + 20 })
end

----------------------------------------------------------------------------------------
-- THE ROADS ON THE RIDGE.
-- THE THREE STREETS OVER IT [EOver1 .. 3] run straight on from the flank grids, foot avenue to foot avenue, following
-- the ridge's own profile: a node every 26 studs (STEP), so the deck follows the curve (the steepest chord 12.3 %, no
-- joint turning the deck by more than 2.6 %); level for 30 from each foot avenue and each side of the crest line, where they
-- meet the avenues and the crest road. The middle one is the boulevard (WIDE). Each starts and ends at a foot avenue's
-- deck edge with a stop line and runs through the crest road's junction.
-- THE CREST ROAD [ECrestN / ECrestS] along the crest line at the crest's height (y 90), from the north crossing street
-- to the south one: two chains, each side of the boulevard, which runs through (lights there); a T on each outer
-- crossing street, and the switchback's T on its north half.
-- THE SWITCHBACK [ESwitchback]: SWITCH above. Its line: west from the foot avenue, a bend right, leg 1 north-west, a
-- hairpin left, leg 2 south-west, a hairpin right, leg 3 north-west, a bend left, west on to the crest road; the legs'
-- lengths follow from where it starts and ends; a node every 60 at most on the legs (STEP), every 16 round the bends.
-- ITS HEIGHTS: the hillside's own along its line (so its legs, slanted across the slope, climb at 4.2 % at most), level
-- on its two stubs, and never climbing faster than SWITCH.grade: round a hairpin, where it heads straight up the slope,
-- it falls behind the hillside and lies in a cut (2.8 deep at most, gone 110 along the next leg); every change of
-- grade eased. Across its deck the hillside is cut on the upper side and filled on the lower (about 2): the bench of
-- W.height. No AI traffic (as City 2's Summit Road: the planner has never run a hairpin): one word to change.
----------------------------------------------------------------------------------------
assert((RIDGE.flank - 2 * FLAT) % STEP.street == 0, "the crossing streets' nodes do not land on the crest's level stretch")
-- a crossing street's height at x: the ridge's own, level round its junctions
local function overY(x: number, z: number): number
	local d = math.abs(x - RIDGE.x)
	return if d <= FLAT then RIDGE.h elseif d >= RIDGE.flank - FLAT then 0 else (ridge(x, z))
end
local function crestName(z: number): string
	return nodeName(RIDGE_PREFIX, RIDGE.x, z)
end
do
	local xs = { FOOT.west }
	for x = FOOT.west + FLAT, RIDGE.x - FLAT, STEP.street do table.insert(xs, x) end
	table.insert(xs, RIDGE.x)
	for x = RIDGE.x + FLAT, FOOT.east - FLAT, STEP.street do table.insert(xs, x) end
	table.insert(xs, FOOT.east)
	local crest = table.find(xs, RIDGE.x)
	for n, k in OVER do
		local z = zs[k]
		local pts, nodes = {}, {}
		for i, x in xs do
			pts[i] = V3(x, overY(x, z), z)
			nodes[i] = nodeName(if i == 1 then FLANKS[1].prefix elseif i == #xs then FLANKS[2].prefix else RIDGE_PREFIX, x, z)
		end
		table.insert(W.Chains, street(k == BOULEVARD, { name = "EOver" .. n, pts = pts, nodes = nodes, junctions = { { i = crest, half = EDGE } },
			trim0 = EDGE, stop0 = true, trim1 = EDGE, stop1 = true }))
	end
	local x, y = RIDGE.x, RIDGE.h
	local zN, zB, zS = zs[OVER[1]], zs[BOULEVARD], zs[OVER[3]]
	table.insert(W.Chains, street(false, { name = "ECrestN", pts = { V3(x, y, zN), V3(x, y, SWITCH.z1), V3(x, y, zB) },
		nodes = { crestName(zN), crestName(SWITCH.z1), crestName(zB) }, junctions = { { i = 2, half = EDGE } },
		trim0 = EDGE, stop0 = true, trim1 = WIDE.width / 2, stop1 = true }))
	table.insert(W.Chains, street(false, { name = "ECrestS", pts = { V3(x, y, zB), V3(x, y, zS) }, nodes = { crestName(zB), crestName(zS) },
		trim0 = WIDE.width / 2, stop0 = true, trim1 = EDGE, stop1 = true }))
	table.insert(W.Signals, crestName(zB))
end
W.Profiles = { ERing = RING_KNOTS } -- (the report, and whoever checks a profile: each climbing road's knots { s along it, y })
do
	local S = SWITCH
	local sin, cos = math.sin(S.slant), math.cos(S.slant)
	-- what the three legs have to cover: west, the flank less the two stubs and the four bends (a bend through the
	-- slant moves it radius x sin west, a hairpin twice that); north, from its start's z to its end's less the two end
	-- bends (a hairpin moves it neither north nor south). Legs 1 and 3 are alike.
	local west = (RIDGE.flank - 2 * S.stub - 6 * S.radius * sin) / cos
	local north = (zs[S.k] - S.z1 - 2 * S.radius * (1 - cos)) / sin
	local leg, back = (west + north) / 4, (west - north) / 2
	assert(leg > 100 and back > 100, "the switchback's legs are too short")
	local path = newPath(FOOT.east, zs[S.k], math.pi)
	straight(path, S.stub, STEP.leg, { FLAT })
	bend(path, S.radius, S.slant, S.chord)
	straight(path, leg, STEP.leg)
	bend(path, S.radius, -2 * S.slant, S.chord)
	straight(path, back, STEP.leg)
	bend(path, S.radius, 2 * S.slant, S.chord)
	straight(path, leg, STEP.leg)
	bend(path, S.radius, -S.slant, S.chord)
	straight(path, S.stub, STEP.leg, { S.stub - FLAT })
	local n = #path.pts
	assert(math.abs(path.pts[n][1] - RIDGE.x) < 0.01 and math.abs(path.pts[n][2] - S.z1) < 0.01, "the switchback does not end on the crest road")
	path.pts[n] = { RIDGE.x, S.z1 }
	local at = along(path.pts)
	-- its profile's straight-line form, a knot at every node: the hillside's height there (the plain's on the lower
	-- stub, the crest's on the upper), but never steeper than SWITCH.grade: no higher than it can climb to from the node
	-- before, no lower than it can still climb from to the crest's height where the upper stub begins
	local top = at[n] - S.stub
	local knots = {}
	for i, p in path.pts do
		local hill = if at[i] <= S.stub + 0.01 then 0 elseif at[i] >= top - 0.01 then RIDGE.h else (ridge(p[1], p[2]))
		local y = if i == 1 then hill else math.min(hill, knots[i - 1][2] + S.grade * (at[i] - at[i - 1]))
		y = math.max(y, RIDGE.h - S.grade * math.max(top - at[i], 0))
		assert(math.abs(hill - y) <= 4, "the switchback stands further off the hillside than its bench is meant for, at node " .. i)
		knots[i] = { at[i], y }
	end
	local pts, nodes = {}, {}
	for i, p in path.pts do
		pts[i] = V3(p[1], profileAt(knots, at[i]), p[2])
		nodes[i] = ("MXES_%02d"):format(i)
	end
	nodes[1], nodes[n] = nodeName(FLANKS[2].prefix, FOOT.east, zs[S.k]), crestName(S.z1)
	table.insert(W.Chains, street(false, { name = "ESwitchback", pts = pts, nodes = nodes, traffic = false, trim0 = EDGE, stop0 = true,
		trim1 = EDGE, stop1 = true }))
	W.Profiles.ESwitchback = knots
end
-- THE KIT'S DATA for the roads on the ridge: a grid of its own with no level street in it, so 45_signals.lua builds
-- the crest crossing's lights and the stop signs at the ridge's T's (its nodes' prefix), and 50_sidewalks.lua, whose
-- sidewalks are level rectangles, lays none there. `roads` = the chains a sloped sidewalk would follow.
table.insert(W.Grids, { tag = "ER", district = DISTRICT, prefix = RIDGE_PREFIX, axis = "z", runs = {}, crosses = {},
	roads = { "EOver1", "EOver2", "EOver3", "ECrestN", "ECrestS", "ESwitchback" }, widths = { wide = WIDE.width, narrow = NARROW.width },
	sidewalk = WALK, ground = W.SURF, lights = true, joinClear = SLIP.reach + 20 })
table.sort(W.Signals) -- (south's way: a junction's place in RoadNetwork.Signals sets its lights' offset)

----------------------------------------------------------------------------------------
-- THE EASTWAY BRIDGE [MXEB_], as south's bridges: on from the mainland's Eastway, whose last node MXEW_20 (11900, 576)
-- stands short of its trimmed east shore (layouts/main.lua's "Eastway", 20 nodes in the fourth layout; chain
-- EastwayStub1 in RoadNetwork), due east to (12500, 576), east by north over the sea to (14400, 200) on the east land
-- and due east to the ring's west side at the boulevard's node (15000, 200): the boulevard runs on from the bridge over
-- the ridge. About 3,140 studs (it was 7,488). The line by g1_network.py's fillet (bends of radius 600, straights cut
-- at most 400 apart, arcs at most 80),
-- its no-traffic end pieces (150 each, gate G1's rule) cut off as chains of their own. The game's highway, raised,
-- piers every 160 standing on the sea floor, lamps on the barriers every 300.
-- PROFILE (south's rule): level with the Eastway over its first piece (the deck on the mainland, on the ground), up at
-- 4 % to the top, down at 4 % to y 0 150 before the east land's shore, then level over the plain to the ring; every
-- change of grade eased over 60. The top is 60 over the sea (y 57) where the crossing is long enough to climb to it and
-- come down, else as high as the crossing allows: the two ramps meet (here: a low sea bridge, as the west's); a dip to
-- y 40 at the middle of the crossing is made only where the level top is long enough for the whole of it (850 studs:
-- not here).
-- NODES: one at each end of every easing, the straights split to at most 150.
-- Its first piece carries straight on from the mainland's deck, which ends at that node with an end wall
-- (W.EndWalls: 10_clear.lua takes it out). On the ring it lands by an exit and a merge lane.
----------------------------------------------------------------------------------------
do
	local NAME, FROM = "EastwayBridge", "MXEW_20"
	W.Existing[FROM] = true
	local GRADE, TOP_Y, DIP_Y, STRAIGHT, CUT = 0.04, 57, 40, 150, 150
	local BRIDGE = { kind = "highway", width = 2 * HALF, lanes = 6, speed = 95, root = ROOT, raised = true, piers = true, pierStep = 160, seaPiers = true,
		deckLamps = true, lampStep = 300 }
	-- south's fillet: a polyline through `verts`, each inner corner rounded (radius up to `radius`, at most what 0.45 of
	-- the shorter leg allows), straights cut at most maxLine apart, arcs at most maxChord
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
	-- south's stub: the point `turn` along q becomes its second point (the points before it dropped, and the next one
	-- too if it lies within 60 after it)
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
	local verts = { P(11900, 576), P(12500, 576), P(14400, 200), P(RING.x0, zs[BOULEVARD]) }
	assert(zs[BOULEVARD] == 200, "the boulevard does not lie on the bridge's landing line")
	local line = reversed(stub(reversed(stub(fillet(verts, 600, 400, 80), CUT)), CUT))
	local S = { 0 }
	for i = 2, #line do S[i] = S[i - 1] + (line[i] - line[i - 1]).Magnitude end
	local total = S[#line]
	local sMain = crossing(line, S, function(p: Vector3): boolean return mainD(p.X, p.Z) <= 0 end)
	local sEast = crossing(line, S, function(p: Vector3): boolean return W.sdf(p.X, p.Z) <= 0 end)
	assert(sMain > CUT, "the bridge's first piece is not all on the mainland")
	local up = CUT
	local down1 = sEast - 150
	assert(down1 - up >= 2 * EASE, NAME .. ": no room to climb at all")
	local topY = math.min(TOP_Y, GRADE * (down1 - up) / 2)
	local top = up + topY / GRADE
	local down0 = down1 - topY / GRADE
	local half = (TOP_Y - DIP_Y) / GRADE
	local list = { { 0, 0 }, { up, 0 }, { top, topY } }
	if down0 - top >= 2 * half then
		local mid = math.max(top + half, math.min((sMain + sEast) / 2, down0 - half))
		for _, k in { { mid - half, topY }, { mid, DIP_Y }, { mid + half, topY } } do table.insert(list, k) end
	end
	for _, k in { { down0, topY }, { down1, 0 }, { total, 0 } } do table.insert(list, k) end
	local knots = {}
	for _, k in list do
		if #knots == 0 or k[1] > knots[#knots][1] + 1e-6 then table.insert(knots, k) end
	end
	W.Profiles[NAME] = knots
	local eases = {}
	for j = 2, #knots - 1 do
		table.insert(eases, knots[j][1] - EASE / 2)
		table.insert(eases, knots[j][1] + EASE / 2)
	end
	table.sort(eases)
	local pts, names, at, split = { line[1] }, { FROM }, { 0 }, {}
	local function add(s: number, p: Vector3)
		table.insert(pts, V3(p.X, profileAt(knots, s), p.Z))
		table.insert(names, ("MXEB_%02d"):format(#pts))
		table.insert(at, s)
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
	local landing = ringJunction(RING.x0, zs[BOULEVARD], -1, HALF)
	names[#names] = landing
	local function piece(name: string, i0: number, i1: number, extra: any)
		local ch = with(BRIDGE, extra)
		ch.name, ch.pts, ch.nodes = name, table.move(pts, i0, i1, 1, {}), table.move(names, i0, i1, 1, {})
		table.insert(W.Chains, ch)
	end
	-- the first piece lies on the mainland, level with the Eastway: a ground-level deck from that node at full width
	-- (the road layer caps the terrain under it), lamps beside it, no piers
	piece(NAME .. "Stub0", 1, split[1], { traffic = false, raised = false, piers = false, deckLamps = false })
	piece(NAME .. "Stub1", split[2], #pts, { traffic = false, trim1 = HALF })
	table.insert(W.Slips, { node = landing, road = NAME .. "Stub1", exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
	-- density: the share of the old Coast highway's AI traffic the trunks carry (the mainland's HW: 0.35)
	piece(NAME, split[1], split[2], { density = 0.35 })
	-- (10_clear.lua) the one bed on today's land: the bridge from the Eastway's end to the first node past the mainland's
	-- shore (per bed the tallest terrain and thing over its line); and the Eastway's end wall, which goes
	local bed = {}
	for i, p in pts do
		table.insert(bed, p)
		if at[i] > sMain then break end
	end
	W.Beds = { { name = NAME, pts = bed, half = HALF } }
	W.TallestInBeds = true
	W.EndWalls = { { "Roads", "MXMain", "EastwayStub1" } }
end

----------------------------------------------------------------------------------------
-- CONTRACT Z4b (2026-11-23, contracts/Zb_city_district.md): ONE DISTRICT RE-LAID, "HIGHSTEP", Summit City's
-- TERRACES (the ridge's west flank from the foot avenue to the crest road, between the ring road's two sides, and the
-- west flank grid's east column of eight blocks: avenue 2 to the foot, street 1 to street 9). The flank is re-made
-- as steps: the foot at 0, the LOWER TERRACE at 30, the UPPER TERRACE at 60, the crest at 90, each step a stone
-- retaining wall (72_district_E.lua lays them); the two terraces follow their shelves' contours, bowing west between
-- the streets over the ridge, and meet at each end in a climbing U-turn (the NORTH and SOUTH BENDS); two switchback
-- links climb from the foot to the lower terrace (GOAT STEPS, BELL STEPS: a hairpin each); lanes loop behind each
-- terrace between chalet rows; BELL SQUARE (furnished) sits on the lower terrace where the Bell Steps arrive. The
-- foot avenue is laid again as FOOT ROAD, bowing west; the lower town in the grid's east column has four streets that
-- go on from the grid's and bend into it. The three streets over the ridge (EOver1 .. 3) are laid again WHOLE: their
-- west half climbs in three ramps with a level crossing at each terrace, their east half keeps every node, and the
-- west half's deck is as long as before (to 1e-6), so every piece, lamp and dash east of the crest is laid where it
-- stands (tools/z4b_roadlay.luau). Streets that go: the foot avenue EWAv3 and the column's EWSt3_2, 4_2, 6_2, 7_2.
-- The data is made by tools/z4b_gen.py and z4b_blocks.py and written here by tools/z4b_layout.py (never by hand).
-- AI TRAFFIC: ZE.Traffic (true) and ZE.Streets (3: Foot Road and both terraces between the outer streets over the
-- ridge; 2: Foot Road and the lower terrace; 1: Foot Road alone). The plan and the checks: reports/Z4b.md.
----------------------------------------------------------------------------------------
do
	local ZE = { Traffic = true, Streets = 2 } -- THE SWITCH (reports/Z4b.md 'AI traffic')
	W.Z4b = ZE
	ZE.prefix = "MXE_T_"
	local function chainNamed(name: string): any
		for _, ch in W.Chains do
			if ch.name == name then return ch end
		end
		error("Z4b: no chain " .. name)
	end
	-- 1. THE CHAINS THAT GO (their road folders: 72_district_E.lua "clear" keeps them for undo)
	ZE.gone = { "EWAv3", "EWSt3_2", "EWSt4_2", "EWSt6_2", "EWSt7_2" }
	do
		local GONE, kept = {}, {}
		for _, n in ZE.gone do GONE[n] = true end
		for _, ch in W.Chains do
			if not GONE[ch.name] then table.insert(kept, ch) end
		end
		assert(#W.Chains - #kept == #ZE.gone, "Z4b: a chain to go is not in the layout")
		W.Chains = kept
	end
	-- 2. THE STREETS OVER THE RIDGE, laid again whole: the west half new (its points and nodes below), the east half
	-- the very points the east laid (from the crest node on); a junction at each terrace's crossing; the west half's
	-- bench 70 wide (the ramps' ground), the east half's 36 as before
	ZE.relaid = { "EOver1", "EOver2", "EOver3" }
	ZE.over = {
		{ name = "EOver1", crest = "MXE_R_17300_m985", levelHalf2 = 20.848011, arc = 1086.41089,
			nd = { "MXE_W_16200_m985", "MXE_R_16230_m985", "MXE_T_O1_01", "MXE_T_O1_02", "MXE_T_O1_03", "MXE_T_O1_04", "MXE_T_O1_05", "MXE_T_O1_06", "MXE_T_O1_07", "MXE_T_O1_08", "MXE_T_O1_09", "MXE_T_O1_10", "MXE_T_O1_11", "MXE_T_O1_12", "MXE_T_O1_13", "MXE_T_O1_14", "MXE_T_O1_15", "MXE_T_O1_16", "MXE_T_O1_17", "MXE_T_X11", "MXE_T_O1_18", "MXE_T_O1_19", "MXE_T_O1_20", "MXE_T_O1_21", "MXE_T_O1_22", "MXE_T_O1_23", "MXE_T_O1_24", "MXE_T_O1_25", "MXE_T_O1_26", "MXE_T_O1_27", "MXE_T_O1_28", "MXE_T_O1_29", "MXE_T_O1_30", "MXE_T_O1_31", "MXE_T_O1_32", "MXE_T_O1_33", "MXE_T_O1_34", "MXE_T_O1_35", "MXE_T_X21", "MXE_T_O1_36", "MXE_T_O1_37", "MXE_T_O1_38", "MXE_T_O1_39", "MXE_T_O1_40", "MXE_T_O1_41", "MXE_T_O1_42", "MXE_T_O1_43", "MXE_T_O1_44", "MXE_T_O1_45", "MXE_T_O1_46", "MXE_T_O1_47", "MXE_T_O1_48", "MXE_T_O1_49", "MXE_T_O1_50", "MXE_T_O1_51", "MXE_T_O1_52", "MXE_R_17270_m985", "MXE_R_17300_m985" },
			p = { 16200, 0, -985, 16230, 0, -985, 16238, 0.138889, -985, 16246, 0.555556, -985, 16254, 1.25, -985, 16278, 3.75, -985, 16302, 6.25, -985, 16326, 8.75, -985, 16350, 11.25, -985, 16374, 13.75, -985, 16398, 16.25, -985, 16422, 18.75, -985, 16446, 21.25, -985, 16470, 23.75, -985, 16494, 26.25, -985, 16518, 28.75, -985, 16526, 29.444444, -985, 16534, 29.861111, -985, 16542, 30, -985, 16560, 30, -985, 16578, 30, -985, 16586, 30.131082, -985, 16594, 30.524329, -985, 16602, 31.17974, -985, 16627.559272, 33.692515, -985, 16653.118543, 36.205289, -985, 16678.677815, 38.718064, -985, 16704.237087, 41.230838, -985, 16729.796359, 43.743613, -985, 16755.35563, 46.256387, -985, 16780.914902, 48.769162, -985, 16806.474174, 51.281936, -985, 16832.033446, 53.794711, -985, 16857.592717, 56.307485, -985, 16883.151989, 58.82026, -985, 16891.151989, 59.475671, -985, 16899.151989, 59.868918, -985, 16907.151989, 60, -985, 16928, 60, -985, 16948.848011, 60, -985, 16956.848011, 60.134611, -985, 16964.848011, 60.538445, -985, 16972.848011, 61.211501, -985, 16997.68001, 63.718501, -985, 17022.512009, 66.225501, -985, 17047.344008, 68.732501, -985, 17072.176007, 71.2395, -985, 17097.008006, 73.7465, -985, 17121.840005, 76.2535, -985, 17146.672004, 78.7605, -985, 17171.504003, 81.267499, -985, 17196.336002, 83.774499, -985, 17221.168001, 86.281499, -985, 17246, 88.788499, -985, 17254, 89.461555, -985, 17262, 89.865389, -985, 17270, 90, -985, 17300, 90, -985 },
			j = { { "MXE_T_X11", 18 }, { "MXE_T_X21", 18 } } },
		{ name = "EOver2", crest = "MXE_R_17300_200", levelHalf2 = 20.733989, arc = 1086.41089,
			nd = { "MXE_W_16200_200", "MXE_R_16230_200", "MXE_T_O2_01", "MXE_T_O2_02", "MXE_T_O2_03", "MXE_T_O2_04", "MXE_T_O2_05", "MXE_T_O2_06", "MXE_T_O2_07", "MXE_T_O2_08", "MXE_T_O2_09", "MXE_T_O2_10", "MXE_T_O2_11", "MXE_T_O2_12", "MXE_T_O2_13", "MXE_T_O2_14", "MXE_T_O2_15", "MXE_T_O2_16", "MXE_T_O2_17", "MXE_T_X12", "MXE_T_O2_18", "MXE_T_O2_19", "MXE_T_O2_20", "MXE_T_O2_21", "MXE_T_O2_22", "MXE_T_O2_23", "MXE_T_O2_24", "MXE_T_O2_25", "MXE_T_O2_26", "MXE_T_O2_27", "MXE_T_O2_28", "MXE_T_O2_29", "MXE_T_O2_30", "MXE_T_O2_31", "MXE_T_O2_32", "MXE_T_O2_33", "MXE_T_O2_34", "MXE_T_O2_35", "MXE_T_X22", "MXE_T_O2_36", "MXE_T_O2_37", "MXE_T_O2_38", "MXE_T_O2_39", "MXE_T_O2_40", "MXE_T_O2_41", "MXE_T_O2_42", "MXE_T_O2_43", "MXE_T_O2_44", "MXE_T_O2_45", "MXE_T_O2_46", "MXE_T_O2_47", "MXE_T_O2_48", "MXE_T_O2_49", "MXE_T_O2_50", "MXE_T_O2_51", "MXE_T_O2_52", "MXE_R_17270_200", "MXE_R_17300_200" },
			p = { 16200, 0, 200, 16230, 0, 200, 16238, 0.133333, 200, 16246, 0.533333, 200, 16254, 1.2, 200, 16279.090909, 3.709091, 200, 16304.181818, 6.218182, 200, 16329.272727, 8.727273, 200, 16354.363636, 11.236364, 200, 16379.454545, 13.745455, 200, 16404.545455, 16.254545, 200, 16429.636364, 18.763636, 200, 16454.727273, 21.272727, 200, 16479.818182, 23.781818, 200, 16504.909091, 26.290909, 200, 16530, 28.8, 200, 16538, 29.466667, 200, 16546, 29.866667, 200, 16554, 30, 200, 16572, 30, 200, 16590, 30, 200, 16598, 30.131033, 200, 16606, 30.524133, 200, 16614, 31.179299, 200, 16639.569637, 33.692154, 200, 16665.139275, 36.205009, 200, 16690.708912, 38.717863, 200, 16716.278549, 41.230718, 200, 16741.848187, 43.743573, 200, 16767.417824, 46.256427, 200, 16792.987462, 48.769282, 200, 16818.557099, 51.282137, 200, 16844.126736, 53.794991, 200, 16869.696374, 56.307846, 200, 16895.266011, 58.820701, 200, 16903.266011, 59.475867, 200, 16911.266011, 59.868967, 200, 16919.266011, 60, 200, 16940, 60, 200, 16960.733989, 60, 200, 16968.733989, 60.14022, 200, 16976.733989, 60.56088, 200, 16984.733989, 61.26198, 200, 17008.485445, 63.759802, 200, 17032.2369, 66.257624, 200, 17055.988356, 68.755445, 200, 17079.739811, 71.253267, 200, 17103.491267, 73.751089, 200, 17127.242722, 76.248911, 200, 17150.994178, 78.746733, 200, 17174.745633, 81.244555, 200, 17198.497089, 83.742376, 200, 17222.248544, 86.240198, 200, 17246, 88.73802, 200, 17254, 89.43912, 200, 17262, 89.85978, 200, 17270, 90, 200, 17300, 90, 200 },
			j = { { "MXE_T_X12", 18 }, { "MXE_T_X22", 18 } } },
		{ name = "EOver3", crest = "MXE_R_17300_1385", levelHalf2 = 20.983001, arc = 1086.41089,
			nd = { "MXE_W_16200_1385", "MXE_R_16230_1385", "MXE_T_O3_01", "MXE_T_O3_02", "MXE_T_O3_03", "MXE_T_O3_04", "MXE_T_O3_05", "MXE_T_O3_06", "MXE_T_O3_07", "MXE_T_O3_08", "MXE_T_O3_09", "MXE_T_O3_10", "MXE_T_O3_11", "MXE_T_O3_12", "MXE_T_O3_13", "MXE_T_O3_14", "MXE_T_O3_15", "MXE_T_O3_16", "MXE_T_O3_17", "MXE_T_X13", "MXE_T_O3_18", "MXE_T_O3_19", "MXE_T_O3_20", "MXE_T_O3_21", "MXE_T_O3_22", "MXE_T_O3_23", "MXE_T_O3_24", "MXE_T_O3_25", "MXE_T_O3_26", "MXE_T_O3_27", "MXE_T_O3_28", "MXE_T_O3_29", "MXE_T_O3_30", "MXE_T_O3_31", "MXE_T_O3_32", "MXE_T_O3_33", "MXE_T_O3_34", "MXE_T_O3_35", "MXE_T_X23", "MXE_T_O3_36", "MXE_T_O3_37", "MXE_T_O3_38", "MXE_T_O3_39", "MXE_T_O3_40", "MXE_T_O3_41", "MXE_T_O3_42", "MXE_T_O3_43", "MXE_T_O3_44", "MXE_T_O3_45", "MXE_T_O3_46", "MXE_T_O3_47", "MXE_T_O3_48", "MXE_T_O3_49", "MXE_T_O3_50", "MXE_T_O3_51", "MXE_T_O3_52", "MXE_R_17270_1385", "MXE_R_17300_1385" },
			p = { 16200, 0, 1385, 16230, 0, 1385, 16238, 0.136986, 1385, 16246, 0.547945, 1385, 16254, 1.232877, 1385, 16278.363636, 3.73599, 1385, 16302.727273, 6.239103, 1385, 16327.090909, 8.742217, 1385, 16351.454545, 11.24533, 1385, 16375.818182, 13.748443, 1385, 16400.181818, 16.251557, 1385, 16424.545455, 18.75467, 1385, 16448.909091, 21.257783, 1385, 16473.272727, 23.760897, 1385, 16497.636364, 26.26401, 1385, 16522, 28.767123, 1385, 16530, 29.452055, 1385, 16538, 29.863014, 1385, 16546, 30, 1385, 16564, 30, 1385, 16582, 30, 1385, 16590, 30.132006, 1385, 16598, 30.528023, 1385, 16606, 31.188052, 1385, 16631.365182, 33.699315, 1385, 16656.730364, 36.210579, 1385, 16682.095545, 38.721842, 1385, 16707.460727, 41.233105, 1385, 16732.825909, 43.744368, 1385, 16758.191091, 46.255632, 1385, 16783.556272, 48.766895, 1385, 16808.921454, 51.278158, 1385, 16834.286636, 53.789421, 1385, 16859.651818, 56.300685, 1385, 16885.016999, 58.811948, 1385, 16893.016999, 59.471977, 1385, 16901.016999, 59.867994, 1385, 16909.016999, 60, 1385, 16930, 60, 1385, 16950.983001, 60, 1385, 16958.983001, 60.135585, 1385, 16966.983001, 60.542342, 1385, 16974.983001, 61.220269, 1385, 16999.62091, 63.725674, 1385, 17024.258819, 66.23108, 1385, 17048.896728, 68.736486, 1385, 17073.534637, 71.241891, 1385, 17098.172546, 73.747297, 1385, 17122.810455, 76.252703, 1385, 17147.448364, 78.758109, 1385, 17172.086273, 81.263514, 1385, 17196.724182, 83.76892, 1385, 17221.362091, 86.274326, 1385, 17246, 88.779731, 1385, 17254, 89.457658, 1385, 17262, 89.864415, 1385, 17270, 90, 1385, 17300, 90, 1385 },
			j = { { "MXE_T_X13", 18 }, { "MXE_T_X23", 18 } } },
	}
	for _, ov in ZE.over do
		local ch = chainNamed(ov.name)
		local ci = assert(table.find(ch.nodes, ov.crest), "Z4b: no crest node on " .. ov.name)
		local pts, nodes = {}, {}
		for i = 1, #ov.nd do
			pts[i] = V3(ov.p[3 * i - 2], ov.p[3 * i - 1], ov.p[3 * i])
			nodes[i] = ov.nd[i]
		end
		assert(nodes[#nodes] == ov.crest and (pts[#pts] - ch.pts[ci]).Magnitude < 1e-4, "Z4b: " .. ov.name .. "'s west half does not end at its crest")
		local west = #pts
		for i = ci + 1, #ch.pts do
			table.insert(pts, ch.pts[i])
			table.insert(nodes, ch.nodes[i])
		end
		local js = {}
		for _, jj in ov.j do table.insert(js, { i = assert(table.find(nodes, jj[1])), half = jj[2] }) end
		for _, jj in ch.junctions do
			if ch.nodes[jj.i] == ov.crest then table.insert(js, { i = west, half = jj.half }) end
		end
		assert(#js == 3, "Z4b: " .. ov.name .. ": the crest's junction is not where it was")
		local blends = {}
		for i = 1, #pts - 1 do blends[i] = if i < west then 70 else 36 end
		ch.pts, ch.nodes, ch.junctions, ch.blends = pts, nodes, js, blends
	end
	-- 3. THE NEW CHAINS: n name, w width, l lanes, sp speed, tl the traffic level that switches it on (ZE.Streets),
	-- lab its name on the maps, t0 / t1 trims, low lowStart (a road that gives way starts under the other's deck),
	-- s0 / s1 stop lines, ls lamp step, bl bench width, j junctions (point index, half), np no paint, lg lamp gaps,
	-- nd nodes, p points (x, y, z)
	local CH = {
		{ n = "Z4Foot", w = 36, l = 2, sp = 55, tl = 1, lab = "Foot Road", t0 = -18, t1 = -18, ls = 240, j = { 12, 18, 28, 18, 35, 18, 45, 26, 61, 18, 69, 18, 78, 18 }, np = { { -1, 37.5 }, { 3210.119, 3248.619 } }, lg = { { -1, 52 }, { 3195.619, 3248.619 } }, nd = { "MXE_W_16200_m1380", "MXE_T_F_01", "MXE_T_F_02", "MXE_T_F_03", "MXE_T_F_04", "MXE_T_F_05", "MXE_T_F_06", "MXE_T_F_07", "MXE_T_F_08", "MXE_T_F_09", "MXE_T_F_10", "MXE_W_16200_m985", "MXE_T_F_11", "MXE_T_F_12", "MXE_T_F_13", "MXE_T_F_14", "MXE_T_F_15", "MXE_T_F_16", "MXE_T_F_17", "MXE_T_F_18", "MXE_T_F_19", "MXE_T_F_20", "MXE_T_F_21", "MXE_T_F_22", "MXE_T_F_23", "MXE_T_F_24", "MXE_T_F_25", "MXE_T_JF1", "MXE_T_F_26", "MXE_T_F_27", "MXE_T_F_28", "MXE_T_F_29", "MXE_T_F_30", "MXE_T_F_31", "MXE_T_JF2", "MXE_T_F_32", "MXE_T_F_33", "MXE_T_F_34", "MXE_T_F_35", "MXE_T_F_36", "MXE_T_F_37", "MXE_T_F_38", "MXE_T_F_39", "MXE_T_F_40", "MXE_W_16200_200", "MXE_T_F_41", "MXE_T_F_42", "MXE_T_F_43", "MXE_T_F_44", "MXE_T_F_45", "MXE_T_F_46", "MXE_T_F_47", "MXE_T_F_48", "MXE_T_F_49", "MXE_T_F_50", "MXE_T_F_51", "MXE_T_F_52", "MXE_T_F_53", "MXE_T_F_54", "MXE_T_F_55", "MXE_T_JF3", "MXE_T_F_56", "MXE_T_F_57", "MXE_T_F_58", "MXE_T_F_59", "MXE_T_F_60", "MXE_T_F_61", "MXE_T_F_62", "MXE_T_JF4", "MXE_T_F_63", "MXE_T_F_64", "MXE_T_F_65", "MXE_T_F_66", "MXE_T_F_67", "MXE_T_F_68", "MXE_T_F_69", "MXE_T_F_70", "MXE_W_16200_1385", "MXE_T_F_71", "MXE_T_F_72", "MXE_T_F_73", "MXE_T_F_74", "MXE_T_F_75", "MXE_T_F_76", "MXE_T_F_77", "MXE_T_F_78", "MXE_T_F_79", "MXE_T_F_80", "MXE_W_16200_1780" }, p = { 16200, 0, -1380, 16200, 0, -1344.091, 16196.987, 0, -1308.182, 16187.952, 0, -1272.273, 16177.42, 0, -1236.364, 16170.73, 0, -1200.455, 16171.271, 0, -1164.545, 16178.769, 0, -1128.636, 16189.424, 0, -1092.727, 16197.838, 0, -1056.818, 16200, 0, -1020.909, 16200, 0, -985, 16200, 0, -947.969, 16199.514, 0, -910.938, 16197.513, 0, -873.906, 16194.049, 0, -836.875, 16189.278, 0, -799.844, 16183.416, 0, -762.812, 16176.725, 0, -725.781, 16169.506, 0, -688.75, 16162.085, 0, -651.719, 16154.795, 0, -614.688, 16147.964, 0, -577.656, 16141.899, 0, -540.625, 16136.874, 0, -503.594, 16133.113, 0, -466.562, 16130.787, 0, -429.531, 16130, 0, -392.5, 16130.689, 0, -357.857, 16132.73, 0, -323.214, 16136.041, 0, -288.571, 16140.493, 0, -253.929, 16145.911, 0, -219.286, 16152.08, 0, -184.643, 16158.758, 0, -150, 16165.753, 0, -115, 16172.718, 0, -80, 16179.373, 0, -45, 16185.45, 0, -10, 16190.706, 0, 25, 16194.927, 0, 60, 16197.946, 0, 95, 16199.64, 0, 130, 16200, 0, 165, 16200, 0, 200, 16200, 0, 237.031, 16199.306, 0, 274.062, 16196.447, 0, 311.094, 16191.499, 0, 348.125, 16184.683, 0, 385.156, 16176.308, 0, 422.188, 16166.749, 0, 459.219, 16156.437, 0, 496.25, 16145.836, 0, 533.281, 16135.421, 0, 570.312, 16125.663, 0, 607.344, 16116.999, 0, 644.375, 16109.82, 0, 681.406, 16104.448, 0, 718.438, 16101.125, 0, 755.469, 16100, 0, 792.5, 16100.918, 0, 825.938, 16103.636, 0, 859.375, 16108.057, 0, 892.812, 16114.016, 0, 926.25, 16121.297, 0, 959.688, 16129.63, 0, 993.125, 16138.712, 0, 1026.562, 16148.207, 0, 1060, 16158.525, 0, 1096.111, 16168.479, 0, 1132.222, 16177.642, 0, 1168.333, 16185.622, 0, 1204.444, 16192.078, 0, 1240.556, 16196.734, 0, 1276.667, 16199.391, 0, 1312.778, 16200, 0, 1348.889, 16200, 0, 1385, 16200, 0, 1420.909, 16197.117, 0, 1456.818, 16185.899, 0, 1492.727, 16171.692, 0, 1528.636, 16161.694, 0, 1564.545, 16160.973, 0, 1600.455, 16169.894, 0, 1636.364, 16183.936, 0, 1672.273, 16195.983, 0, 1708.182, 16200, 0, 1744.091, 16200, 0, 1780 } },
		{ n = "Z4T1a", w = 36, l = 2, sp = 45, tl = 2, lab = "Lower Terrace", t0 = 18, t1 = 26, s0 = true, s1 = true, ls = 300, j = { 5, 12, 30, 12, 18, 14 }, nd = { "MXE_T_X11", "MXE_T_T1a_01", "MXE_T_T1a_02", "MXE_T_T1a_03", "MXE_T_JL1a1", "MXE_T_T1a_04", "MXE_T_T1a_05", "MXE_T_T1a_06", "MXE_T_T1a_07", "MXE_T_T1a_08", "MXE_T_T1a_09", "MXE_T_T1a_10", "MXE_T_T1a_11", "MXE_T_T1a_12", "MXE_T_T1a_13", "MXE_T_T1a_14", "MXE_T_T1a_15", "MXE_T_JTa", "MXE_T_T1a_16", "MXE_T_T1a_17", "MXE_T_T1a_18", "MXE_T_T1a_19", "MXE_T_T1a_20", "MXE_T_T1a_21", "MXE_T_T1a_22", "MXE_T_T1a_23", "MXE_T_T1a_24", "MXE_T_T1a_25", "MXE_T_T1a_26", "MXE_T_JL1a2", "MXE_T_T1a_27", "MXE_T_T1a_28", "MXE_T_T1a_29", "MXE_T_X12" }, p = { 16560, 30, -985, 16560, 30, -951.25, 16559.516, 30, -917.5, 16556.993, 30, -883.75, 16552.405, 30, -850, 16545.608, 30, -814.808, 16537.032, 30, -779.615, 16527.032, 30, -744.423, 16516.022, 30, -709.231, 16504.46, 30, -674.038, 16492.828, 30, -638.846, 16481.611, 30, -603.654, 16471.279, 30, -568.462, 16462.269, 30, -533.269, 16454.963, 30, -498.077, 16449.677, 30, -462.885, 16446.641, 30, -427.692, 16446, 30, -392.5, 16447.943, 30, -355.625, 16452.498, 30, -318.75, 16459.481, 30, -281.875, 16468.603, 30, -245, 16479.477, 30, -208.125, 16491.636, 30, -171.25, 16504.557, 30, -134.375, 16517.678, 30, -97.5, 16530.43, 30, -60.625, 16542.256, 30, -23.75, 16552.64, 30, 13.125, 16561.126, 30, 50, 16567.424, 30, 87.5, 16571.087, 30, 125, 16572, 30, 162.5, 16572, 30, 200 } },
		{ n = "Z4T1b", w = 36, l = 2, sp = 45, tl = 2, lab = "Lower Terrace", t0 = 26, t1 = 18, s0 = true, s1 = true, ls = 300, j = { 5, 12, 30, 12, 17, 14 }, nd = { "MXE_T_X12", "MXE_T_T1b_01", "MXE_T_T1b_02", "MXE_T_T1b_03", "MXE_T_JL1b1", "MXE_T_T1b_04", "MXE_T_T1b_05", "MXE_T_T1b_06", "MXE_T_T1b_07", "MXE_T_T1b_08", "MXE_T_T1b_09", "MXE_T_T1b_10", "MXE_T_T1b_11", "MXE_T_T1b_12", "MXE_T_T1b_13", "MXE_T_T1b_14", "MXE_T_JTb", "MXE_T_T1b_15", "MXE_T_T1b_16", "MXE_T_T1b_17", "MXE_T_T1b_18", "MXE_T_T1b_19", "MXE_T_T1b_20", "MXE_T_T1b_21", "MXE_T_T1b_22", "MXE_T_T1b_23", "MXE_T_T1b_24", "MXE_T_T1b_25", "MXE_T_T1b_26", "MXE_T_JL1b2", "MXE_T_T1b_27", "MXE_T_T1b_28", "MXE_T_T1b_29", "MXE_T_X13" }, p = { 16572, 30, 200, 16572, 30, 237.5, 16571.007, 30, 275, 16567.024, 30, 312.5, 16560.172, 30, 350, 16550.943, 30, 386.875, 16539.652, 30, 423.75, 16526.798, 30, 460.625, 16512.948, 30, 497.5, 16498.71, 30, 534.375, 16484.71, 30, 571.25, 16471.561, 30, 608.125, 16459.838, 30, 645, 16450.052, 30, 681.875, 16442.625, 30, 718.75, 16437.875, 30, 755.625, 16436, 30, 792.5, 16436.956, 30, 827.692, 16440.543, 30, 862.885, 16446.603, 30, 898.077, 16454.877, 30, 933.269, 16465.017, 30, 968.462, 16476.601, 30, 1003.654, 16489.147, 30, 1038.846, 16502.135, 30, 1074.038, 16515.029, 30, 1109.231, 16527.297, 30, 1144.423, 16538.433, 30, 1179.615, 16547.98, 30, 1214.808, 16555.546, 30, 1250, 16560.653, 30, 1283.75, 16563.461, 30, 1317.5, 16564, 30, 1351.25, 16564, 30, 1385 } },
		{ n = "Z4T2a", w = 36, l = 2, sp = 45, tl = 3, lab = "Upper Terrace", t0 = 18, t1 = 26, s0 = true, s1 = true, ls = 300, j = { 5, 12, 29, 12 }, nd = { "MXE_T_X21", "MXE_T_T2a_01", "MXE_T_T2a_02", "MXE_T_T2a_03", "MXE_T_JL2a1", "MXE_T_T2a_04", "MXE_T_T2a_05", "MXE_T_T2a_06", "MXE_T_T2a_07", "MXE_T_T2a_08", "MXE_T_T2a_09", "MXE_T_T2a_10", "MXE_T_T2a_11", "MXE_T_T2a_12", "MXE_T_T2a_13", "MXE_T_T2a_14", "MXE_T_T2a_15", "MXE_T_T2a_16", "MXE_T_T2a_17", "MXE_T_T2a_18", "MXE_T_T2a_19", "MXE_T_T2a_20", "MXE_T_T2a_21", "MXE_T_T2a_22", "MXE_T_T2a_23", "MXE_T_T2a_24", "MXE_T_T2a_25", "MXE_T_T2a_26", "MXE_T_JL2a2", "MXE_T_T2a_27", "MXE_T_T2a_28", "MXE_T_T2a_29", "MXE_T_X22" }, p = { 16928, 60, -985, 16928, 60, -951.25, 16927.749, 60, -917.5, 16926.439, 60, -883.75, 16924.057, 60, -850, 16920.262, 60, -812.5, 16915.433, 60, -775, 16909.801, 60, -737.5, 16903.635, 60, -700, 16897.233, 60, -662.5, 16890.904, 60, -625, 16884.957, 60, -587.5, 16879.685, 60, -550, 16875.35, 60, -512.5, 16872.173, 60, -475, 16870.323, 60, -437.5, 16869.906, 60, -400, 16870.966, 60, -362.5, 16873.474, 60, -325, 16877.339, 60, -287.5, 16882.404, 60, -250, 16888.456, 60, -212.5, 16895.237, 60, -175, 16902.452, 60, -137.5, 16909.787, 60, -100, 16916.918, 60, -62.5, 16923.53, 60, -25, 16929.329, 60, 12.5, 16934.056, 60, 50, 16937.498, 60, 87.5, 16939.501, 60, 125, 16940, 60, 162.5, 16940, 60, 200 } },
		{ n = "Z4T2b", w = 36, l = 2, sp = 45, tl = 3, lab = "Upper Terrace", t0 = 26, t1 = 18, s0 = true, s1 = true, ls = 300, j = { 5, 12, 29, 12 }, nd = { "MXE_T_X22", "MXE_T_T2b_01", "MXE_T_T2b_02", "MXE_T_T2b_03", "MXE_T_JL2b1", "MXE_T_T2b_04", "MXE_T_T2b_05", "MXE_T_T2b_06", "MXE_T_T2b_07", "MXE_T_T2b_08", "MXE_T_T2b_09", "MXE_T_T2b_10", "MXE_T_T2b_11", "MXE_T_T2b_12", "MXE_T_T2b_13", "MXE_T_T2b_14", "MXE_T_T2b_15", "MXE_T_T2b_16", "MXE_T_T2b_17", "MXE_T_T2b_18", "MXE_T_T2b_19", "MXE_T_T2b_20", "MXE_T_T2b_21", "MXE_T_T2b_22", "MXE_T_T2b_23", "MXE_T_T2b_24", "MXE_T_T2b_25", "MXE_T_T2b_26", "MXE_T_JL2b2", "MXE_T_T2b_27", "MXE_T_T2b_28", "MXE_T_T2b_29", "MXE_T_X23" }, p = { 16940, 60, 200, 16940, 60, 237.5, 16939.298, 60, 275, 16936.483, 60, 312.5, 16931.642, 60, 350, 16924.996, 60, 387.5, 16916.847, 60, 425, 16907.564, 60, 462.5, 16897.565, 60, 500, 16887.301, 60, 537.5, 16877.232, 60, 575, 16867.808, 60, 612.5, 16859.448, 60, 650, 16852.52, 60, 687.5, 16847.327, 60, 725, 16844.09, 60, 762.5, 16842.94, 60, 800, 16843.91, 60, 837.5, 16846.937, 60, 875, 16851.863, 60, 912.5, 16858.443, 60, 950, 16866.356, 60, 987.5, 16875.22, 60, 1025, 16884.611, 60, 1062.5, 16894.083, 60, 1100, 16903.186, 60, 1137.5, 16911.49, 60, 1175, 16918.604, 60, 1212.5, 16924.193, 60, 1250, 16927.701, 60, 1283.75, 16929.63, 60, 1317.5, 16930, 60, 1351.25, 16930, 60, 1385 } },
		{ n = "Z4BendN", w = 36, l = 2, sp = 45, lab = "North Bend", t0 = 18, t1 = 18, s0 = true, s1 = true, ls = 300, bl = 60, nd = { "MXE_T_X11", "MXE_T_BN_01", "MXE_T_BN_02", "MXE_T_BN_03", "MXE_T_BN_04", "MXE_T_BN_05", "MXE_T_BN_06", "MXE_T_BN_07", "MXE_T_BN_08", "MXE_T_BN_09", "MXE_T_BN_10", "MXE_T_BN_11", "MXE_T_BN_12", "MXE_T_BN_13", "MXE_T_BN_14", "MXE_T_BN_15", "MXE_T_BN_16", "MXE_T_BN_17", "MXE_T_BN_18", "MXE_T_BN_19", "MXE_T_BN_20", "MXE_T_BN_21", "MXE_T_BN_22", "MXE_T_BN_23", "MXE_T_BN_24", "MXE_T_BN_25", "MXE_T_BN_26", "MXE_T_BN_27", "MXE_T_BN_28", "MXE_T_BN_29", "MXE_T_BN_30", "MXE_T_BN_31", "MXE_T_BN_32", "MXE_T_BN_33", "MXE_T_BN_34", "MXE_T_BN_35", "MXE_T_BN_36", "MXE_T_BN_37", "MXE_T_BN_38", "MXE_T_BN_39", "MXE_T_BN_40", "MXE_T_BN_41", "MXE_T_X21" }, p = { 16560, 30, -985, 16560, 30, -1019.5, 16560, 30, -1054, 16560, 30, -1088.5, 16560, 30, -1123, 16560, 30, -1157.5, 16560, 30, -1192, 16560, 30, -1226.5, 16560, 30, -1261, 16560, 30, -1295.5, 16560, 30.316, -1330, 16561.537, 31.364, -1351.49, 16566.117, 32.727, -1372.542, 16573.646, 34.091, -1392.728, 16583.971, 35.455, -1411.637, 16596.882, 36.818, -1428.884, 16612.116, 38.182, -1444.118, 16629.363, 39.545, -1457.029, 16648.272, 40.909, -1467.354, 16668.458, 42.273, -1474.883, 16689.51, 43.636, -1479.463, 16711, 45, -1481, 16732.49, 46.364, -1479.463, 16753.542, 47.727, -1474.883, 16773.728, 49.091, -1467.354, 16792.637, 50.455, -1457.029, 16809.884, 51.818, -1444.118, 16825.118, 53.182, -1428.884, 16838.029, 54.545, -1411.637, 16848.354, 55.909, -1392.728, 16855.883, 57.273, -1372.542, 16860.463, 58.636, -1351.49, 16862, 59.684, -1330, 16862, 60, -1295.5, 16863.644, 60, -1261, 16870.827, 60, -1226.5, 16881.933, 60, -1192, 16895, 60, -1157.5, 16908.067, 60, -1123, 16919.173, 60, -1088.5, 16926.356, 60, -1054, 16928, 60, -1019.5, 16928, 60, -985 } },
		{ n = "Z4BendS", w = 36, l = 2, sp = 45, lab = "South Bend", t0 = 18, t1 = 18, s0 = true, s1 = true, ls = 300, bl = 60, nd = { "MXE_T_X13", "MXE_T_BS_01", "MXE_T_BS_02", "MXE_T_BS_03", "MXE_T_BS_04", "MXE_T_BS_05", "MXE_T_BS_06", "MXE_T_BS_07", "MXE_T_BS_08", "MXE_T_BS_09", "MXE_T_BS_10", "MXE_T_BS_11", "MXE_T_BS_12", "MXE_T_BS_13", "MXE_T_BS_14", "MXE_T_BS_15", "MXE_T_BS_16", "MXE_T_BS_17", "MXE_T_BS_18", "MXE_T_BS_19", "MXE_T_BS_20", "MXE_T_BS_21", "MXE_T_BS_22", "MXE_T_BS_23", "MXE_T_BS_24", "MXE_T_BS_25", "MXE_T_BS_26", "MXE_T_BS_27", "MXE_T_BS_28", "MXE_T_BS_29", "MXE_T_BS_30", "MXE_T_BS_31", "MXE_T_BS_32", "MXE_T_BS_33", "MXE_T_BS_34", "MXE_T_X23" }, p = { 16564, 30, 1385, 16564, 30, 1421.429, 16564, 30, 1457.857, 16564, 30, 1494.286, 16564, 30, 1530.714, 16564, 30, 1567.143, 16564, 30, 1603.571, 16564, 30.325, 1640, 16565.642, 31.429, 1661.909, 16570.531, 32.857, 1683.329, 16578.558, 34.286, 1703.781, 16589.543, 35.714, 1722.808, 16603.241, 37.143, 1739.985, 16619.347, 38.571, 1754.929, 16637.5, 40, 1767.306, 16657.295, 41.429, 1776.838, 16678.289, 42.857, 1783.314, 16700.015, 44.286, 1786.589, 16721.985, 45.714, 1786.589, 16743.711, 47.143, 1783.314, 16764.705, 48.571, 1776.838, 16784.5, 50, 1767.306, 16802.653, 51.429, 1754.929, 16818.759, 52.857, 1739.985, 16832.457, 54.286, 1722.808, 16843.442, 55.714, 1703.781, 16851.469, 57.143, 1683.329, 16856.358, 58.571, 1661.909, 16858, 59.675, 1640, 16858, 60, 1603.571, 16863.464, 60, 1567.143, 16882.272, 60, 1530.714, 16905.728, 60, 1494.286, 16924.536, 60, 1457.857, 16930, 60, 1421.429, 16930, 60, 1385 } },
		{ n = "Z4LinkNa", w = 28, l = 2, sp = 30, lab = "Goat Steps", t0 = 15, low = true, ls = 300, bl = 60, nd = { "MXE_T_JF1", "MXE_T_KNa_01", "MXE_T_KNa_02", "MXE_T_KNa_03", "MXE_T_KNa_04", "MXE_T_KNa_05", "MXE_T_KNa_06", "MXE_T_KNa_07", "MXE_T_KNa_08", "MXE_T_KNa_09", "MXE_T_KNa_10", "MXE_T_KNa_11", "MXE_T_KNa_12", "MXE_T_KNa_13", "MXE_T_KNa_14", "MXE_T_KNa_15", "MXE_T_KNa_16", "MXE_T_KNa_17", "MXE_T_KNa_18", "MXE_T_KNa_19", "MXE_T_KNa_20", "MXE_T_KN_M" }, p = { 16130, 0, -392.5, 16170, 0, -392.5, 16183.906, 0.146, -390.298, 16196.45, 0.583, -383.906, 16206.406, 1.308, -373.95, 16212.798, 2.136, -361.406, 16215, 2.964, -347.5, 16215, 4.875, -315, 16215, 6.786, -282.5, 16215, 8.697, -250, 16215, 10.608, -217.5, 16217.714, 11.528, -202.109, 16225.528, 12.447, -188.575, 16237.5, 13.366, -178.529, 16252.186, 14.285, -173.184, 16267.814, 15.204, -173.184, 16282.5, 16.123, -178.529, 16294.472, 17.042, -188.575, 16302.286, 17.958, -202.109, 16305, 18.655, -217.5, 16305, 19.027, -240, 16305, 19.027, -250 } },
		{ n = "Z4LinkNb", w = 28, l = 2, sp = 30, lab = "Goat Steps", t0 = 15, low = true, ls = 300, bl = 60, nd = { "MXE_T_JTa", "MXE_T_KNb_01", "MXE_T_KNb_02", "MXE_T_KNb_03", "MXE_T_KNb_04", "MXE_T_KNb_05", "MXE_T_KNb_06", "MXE_T_KNb_07", "MXE_T_KNb_08", "MXE_T_KNb_09", "MXE_T_KNb_10", "MXE_T_KNb_11", "MXE_T_KN_M" }, p = { 16446, 30, -392.5, 16414, 30, -392.5, 16382, 29.546, -392.5, 16350, 27.728, -392.5, 16336.094, 26.84, -390.298, 16323.55, 25.952, -383.906, 16313.594, 25.063, -373.95, 16307.202, 24.175, -361.406, 16305, 23.286, -347.5, 16305, 21.236, -315, 16305, 19.426, -282.5, 16305, 19.027, -260, 16305, 19.027, -250 } },
		{ n = "Z4LinkSa", w = 28, l = 2, sp = 30, lab = "Bell Steps", t0 = 15, low = true, ls = 300, bl = 60, nd = { "MXE_T_JF3", "MXE_T_KSa_01", "MXE_T_KSa_02", "MXE_T_KSa_03", "MXE_T_KSa_04", "MXE_T_KSa_05", "MXE_T_KSa_06", "MXE_T_KSa_07", "MXE_T_KSa_08", "MXE_T_KSa_09", "MXE_T_KSa_10", "MXE_T_KSa_11", "MXE_T_KSa_12", "MXE_T_KSa_13", "MXE_T_KSa_14", "MXE_T_KSa_15", "MXE_T_KSa_16", "MXE_T_KSa_17", "MXE_T_KSa_18", "MXE_T_KSa_19", "MXE_T_KSa_20", "MXE_T_KSa_21", "MXE_T_KS_M" }, p = { 16100, 0, 792.5, 16135, 0, 792.5, 16170, 0.634, 792.5, 16183.906, 1.357, 790.298, 16196.45, 2.151, 783.906, 16206.406, 2.944, 773.95, 16212.798, 3.738, 761.406, 16215, 4.531, 747.5, 16215, 6.363, 715, 16215, 8.195, 682.5, 16215, 10.026, 650, 16215, 11.858, 617.5, 16217.714, 12.739, 602.109, 16225.528, 13.62, 588.575, 16237.5, 14.501, 578.529, 16252.186, 15.381, 573.184, 16267.814, 16.262, 573.184, 16282.5, 17.143, 578.529, 16294.472, 18.024, 588.575, 16302.286, 18.902, 602.109, 16305, 19.57, 617.5, 16305, 19.927, 640, 16305, 19.927, 650 } },
		{ n = "Z4LinkSb", w = 28, l = 2, sp = 30, lab = "Bell Steps", t0 = 15, low = true, ls = 300, bl = 60, nd = { "MXE_T_JTb", "MXE_T_KSb_01", "MXE_T_KSb_02", "MXE_T_KSb_03", "MXE_T_KSb_04", "MXE_T_KSb_05", "MXE_T_KSb_06", "MXE_T_KSb_07", "MXE_T_KSb_08", "MXE_T_KSb_09", "MXE_T_KSb_10", "MXE_T_KSb_11", "MXE_T_KS_M" }, p = { 16436, 30, 792.5, 16407.333, 30, 792.5, 16378.667, 29.769, 792.5, 16350, 28.402, 792.5, 16336.094, 27.537, 790.298, 16323.55, 26.671, 783.906, 16313.594, 25.806, 773.95, 16307.202, 24.941, 761.406, 16305, 24.075, 747.5, 16305, 22.078, 715, 16305, 20.316, 682.5, 16305, 19.927, 660, 16305, 19.927, 650 } },
		{ n = "Z4Lane1an", w = 24, l = 2, sp = 30, lab = "Sledge Lane", t0 = 15, low = true, ls = 360, nd = { "MXE_T_JL1a1", "MXE_T_L1an_01", "MXE_T_L1an_02", "MXE_T_L1an_03", "MXE_T_L1an_04", "MXE_T_L1an_05", "MXE_T_L1an_06", "MXE_T_L1an_07", "MXE_T_L1an_08", "MXE_T_L1an_09", "MXE_T_L1an_10", "MXE_T_L1an_11", "MXE_T_L1an_12", "MXE_T_L1an_13", "MXE_T_L1an_14", "MXE_T_L1an_15", "MXE_T_L1an_16", "MXE_T_L1a_M" }, p = { 16552.405, 30, -850, 16583.875, 30, -844.806, 16615.346, 30, -839.612, 16626.528, 30, -835.334, 16635.129, 30, -827.005, 16639.767, 30, -815.967, 16639.694, 30, -803.995, 16635.757, 30, -785.334, 16631.819, 30, -766.673, 16626.524, 30, -747.304, 16621.228, 30, -727.936, 16615.472, 30, -709.119, 16609.716, 30, -690.302, 16603.775, 30, -672.052, 16597.835, 30, -653.802, 16586.119, 30, -618.445, 16575.063, 30, -584.235, 16571.742, 30, -573.212 } },
		{ n = "Z4Lane1as", w = 24, l = 2, sp = 30, lab = "Sledge Lane", t0 = 15, low = true, ls = 360, nd = { "MXE_T_JL1a2", "MXE_T_L1as_01", "MXE_T_L1as_02", "MXE_T_L1as_03", "MXE_T_L1as_04", "MXE_T_L1as_05", "MXE_T_L1as_06", "MXE_T_L1as_07", "MXE_T_L1as_08", "MXE_T_L1as_09", "MXE_T_L1as_10", "MXE_T_L1as_11", "MXE_T_L1as_12", "MXE_T_L1as_13", "MXE_T_L1as_14", "MXE_T_L1as_15", "MXE_T_L1as_16", "MXE_T_L1as_17", "MXE_T_L1as_18", "MXE_T_L1as_19", "MXE_T_L1as_20", "MXE_T_L1as_21", "MXE_T_L1as_22", "MXE_T_L1as_23", "MXE_T_L1as_24", "MXE_T_L1as_25", "MXE_T_L1as_26", "MXE_T_L1as_27", "MXE_T_L1as_28", "MXE_T_L1a_M" }, p = { 16561.126, 30, 50, 16592.344, 30, 43.731, 16623.562, 30, 37.462, 16634.633, 30, 32.782, 16642.976, 30, 24.131, 16647.252, 30, 12.899, 16646.774, 30, 0.889, 16642.195, 30, -17.693, 16637.617, 30, -36.276, 16631.713, 30, -55.511, 16625.81, 30, -74.745, 16619.523, 30, -93.411, 16613.236, 30, -112.078, 16606.848, 30, -130.171, 16600.459, 30, -148.265, 16588.013, 30, -183.311, 16576.385, 30, -217.218, 16565.992, 30, -249.997, 16557.167, 30, -281.681, 16550.145, 30, -312.348, 16545.064, 30, -342.146, 16541.988, 30, -371.31, 16540.932, 30, -400.154, 16541.892, 30, -429.041, 16544.854, 30, -458.327, 16549.782, 30, -488.312, 16556.586, 30, -519.214, 16565.101, 30, -551.166, 16568.421, 30, -562.189, 16571.742, 30, -573.212 } },
		{ n = "Z4Lane1bn", w = 24, l = 2, sp = 30, lab = "Lantern Lane", t0 = 15, low = true, ls = 360, nd = { "MXE_T_JL1b1", "MXE_T_L1bn_01", "MXE_T_L1bn_02", "MXE_T_L1bn_03", "MXE_T_L1bn_04", "MXE_T_L1bn_05", "MXE_T_L1bn_06", "MXE_T_L1bn_07", "MXE_T_L1bn_08", "MXE_T_L1bn_09", "MXE_T_L1bn_10", "MXE_T_L1bn_11", "MXE_T_L1bn_12", "MXE_T_L1bn_13", "MXE_T_L1bn_14", "MXE_T_L1bn_15", "MXE_T_L1b_M" }, p = { 16560.172, 30, 350, 16585.293, 30, 355.487, 16610.414, 30, 360.974, 16635.535, 30, 366.461, 16648.043, 30, 371.522, 16658.156, 30, 380.454, 16664.724, 30, 392.24, 16667, 30, 405.539, 16667, 30, 443.19, 16667, 30, 480.841, 16667, 30, 518.492, 16667, 30, 556.142, 16667, 30, 593.793, 16667, 30, 631.444, 16667, 30, 669.095, 16667, 30, 706.745, 16667, 30, 744.396 } },
		{ n = "Z4Lane1bs", w = 24, l = 2, sp = 30, lab = "Lantern Lane", t0 = 15, low = true, ls = 360, nd = { "MXE_T_JL1b2", "MXE_T_L1bs_01", "MXE_T_L1bs_02", "MXE_T_L1bs_03", "MXE_T_L1bs_04", "MXE_T_L1bs_05", "MXE_T_L1bs_06", "MXE_T_L1bs_07", "MXE_T_L1bs_08", "MXE_T_L1bs_09", "MXE_T_L1bs_10", "MXE_T_L1bs_11", "MXE_T_L1bs_12", "MXE_T_L1bs_13", "MXE_T_L1bs_14", "MXE_T_L1bs_15", "MXE_T_L1bs_16", "MXE_T_L1bs_17", "MXE_T_L1bs_18", "MXE_T_L1b_M" }, p = { 16555.546, 30, 1250, 16581.773, 30, 1245.182, 16608, 30, 1240.365, 16634.227, 30, 1235.547, 16647.185, 30, 1230.739, 16657.733, 30, 1221.807, 16664.612, 30, 1209.819, 16667, 30, 1196.205, 16667, 30, 1158.554, 16667, 30, 1120.904, 16667, 30, 1083.253, 16667, 30, 1045.602, 16667, 30, 1007.951, 16667, 30, 970.301, 16667, 30, 932.65, 16667, 30, 894.999, 16667, 30, 857.348, 16667, 30, 819.698, 16667, 30, 782.047, 16667, 30, 744.396 } },
		{ n = "Z4Lane2an", w = 24, l = 2, sp = 30, lab = "Larch Lane", t0 = 15, low = true, ls = 360, nd = { "MXE_T_JL2a1", "MXE_T_L2an_01", "MXE_T_L2an_02", "MXE_T_L2an_03", "MXE_T_L2an_04", "MXE_T_L2an_05", "MXE_T_L2an_06", "MXE_T_L2an_07", "MXE_T_L2an_08", "MXE_T_L2an_09", "MXE_T_L2an_10", "MXE_T_L2an_11", "MXE_T_L2an_12", "MXE_T_L2an_13", "MXE_T_L2an_14", "MXE_T_L2an_15", "MXE_T_L2an_16", "MXE_T_L2an_17", "MXE_T_L2an_18", "MXE_T_L2an_19", "MXE_T_L2an_20", "MXE_T_L2an_21", "MXE_T_L2an_22", "MXE_T_L2an_23", "MXE_T_L2a_M" }, p = { 16924.057, 60, -850, 16956.889, 60, -847.186, 16989.721, 60, -844.372, 17000.519, 60, -841.211, 17009.244, 60, -834.106, 17014.527, 60, -824.172, 17015.539, 60, -812.966, 17011.664, 60, -777.617, 17006.375, 60, -740.334, 17000.561, 60, -703.657, 16994.495, 60, -667.632, 16988.451, 60, -632.28, 16982.69, 60, -597.604, 16977.449, 60, -563.582, 16972.934, 60, -530.169, 16969.312, 60, -497.296, 16966.712, 60, -464.865, 16965.224, 60, -432.752, 16964.903, 60, -400.811, 16965.771, 60, -368.885, 16967.818, 60, -336.814, 16971.002, 60, -304.45, 16975.245, 60, -271.664, 16980.428, 60, -238.353, 16982.416, 60, -227.049 } },
		{ n = "Z4Lane2as", w = 24, l = 2, sp = 30, lab = "Larch Lane", t0 = 15, low = true, ls = 360, nd = { "MXE_T_JL2a2", "MXE_T_L2as_01", "MXE_T_L2as_02", "MXE_T_L2as_03", "MXE_T_L2as_04", "MXE_T_L2as_05", "MXE_T_L2as_06", "MXE_T_L2as_07", "MXE_T_L2as_08", "MXE_T_L2as_09", "MXE_T_L2as_10", "MXE_T_L2as_11", "MXE_T_L2as_12", "MXE_T_L2as_13", "MXE_T_L2a_M" }, p = { 16934.056, 60, 50, 16966.736, 60, 46.413, 16999.417, 60, 42.826, 17010.188, 60, 39.391, 17018.779, 60, 32.042, 17023.842, 60, 21.933, 17024.582, 60, 10.651, 17019.806, 60, -24.774, 17013.545, 60, -62.053, 17006.786, 60, -98.68, 16999.821, 60, -134.623, 16992.934, 60, -169.873, 16986.391, 60, -204.44, 16984.403, 60, -215.744, 16982.416, 60, -227.049 } },
		{ n = "Z4Lane2bn", w = 24, l = 2, sp = 30, lab = "Woodpile Lane", t0 = 15, low = true, ls = 360, nd = { "MXE_T_JL2b1", "MXE_T_L2bn_01", "MXE_T_L2bn_02", "MXE_T_L2bn_03", "MXE_T_L2bn_04", "MXE_T_L2bn_05", "MXE_T_L2bn_06", "MXE_T_L2bn_07", "MXE_T_L2bn_08", "MXE_T_L2bn_09", "MXE_T_L2bn_10", "MXE_T_L2bn_11", "MXE_T_L2bn_12", "MXE_T_L2bn_13", "MXE_T_L2bn_14", "MXE_T_L2bn_15", "MXE_T_L2bn_16", "MXE_T_L2bn_17", "MXE_T_L2bn_18", "MXE_T_L2bn_19", "MXE_T_L2bn_20", "MXE_T_L2bn_21", "MXE_T_L2bn_22", "MXE_T_L2bn_23", "MXE_T_L2bn_24", "MXE_T_L2bn_25", "MXE_T_L2b_M" }, p = { 16931.642, 60, 350, 16963.642, 60, 354.939, 16995.643, 60, 359.877, 17006.57, 60, 363.912, 17015.053, 60, 371.895, 17019.746, 60, 382.556, 17019.902, 60, 394.203, 17013.022, 60, 430.52, 17008.551, 60, 449.47, 17004.081, 60, 468.421, 16999.291, 60, 486.919, 16994.502, 60, 505.417, 16984.711, 60, 541.48, 16975.118, 60, 576.604, 16966.097, 60, 610.797, 16957.974, 60, 644.086, 16951.015, 60, 676.522, 16945.423, 60, 708.195, 16941.332, 60, 739.24, 16938.825, 60, 769.84, 16937.94, 60, 800.222, 16938.681, 60, 830.636, 16941.027, 60, 861.328, 16944.922, 60, 892.516, 16950.266, 60, 924.374, 16956.904, 60, 957.025, 16959.474, 60, 968.199 } },
		{ n = "Z4Lane2bs", w = 24, l = 2, sp = 30, lab = "Woodpile Lane", t0 = 15, low = true, ls = 360, nd = { "MXE_T_JL2b2", "MXE_T_L2bs_01", "MXE_T_L2bs_02", "MXE_T_L2bs_03", "MXE_T_L2bs_04", "MXE_T_L2bs_05", "MXE_T_L2bs_06", "MXE_T_L2bs_07", "MXE_T_L2bs_08", "MXE_T_L2bs_09", "MXE_T_L2bs_10", "MXE_T_L2bs_11", "MXE_T_L2bs_12", "MXE_T_L2bs_13", "MXE_T_L2bs_14", "MXE_T_L2bs_15", "MXE_T_L2b_M" }, p = { 16924.193, 60, 1250, 16956.357, 60, 1245.941, 16988.521, 60, 1241.882, 16999.524, 60, 1238.16, 17008.199, 60, 1230.435, 17013.167, 60, 1219.935, 17013.639, 60, 1208.329, 17007.766, 60, 1171.936, 17003.786, 60, 1152.899, 16999.806, 60, 1133.861, 16995.454, 60, 1115.256, 16991.103, 60, 1096.651, 16982.072, 60, 1060.352, 16973.115, 60, 1024.983, 16964.614, 60, 990.547, 16962.044, 60, 979.373, 16959.474, 60, 968.199 } },
		{ n = "Z4LegMill", w = 36, l = 2, sp = 45, lab = "Mill Row", t0 = 15, t1 = 18, low = true, s1 = true, ls = 300, nd = { "MXE_T_JF1", "MXE_T_GM_01", "MXE_T_GM_02", "MXE_T_GM_03", "MXE_T_GM_04", "MXE_T_GM_05", "MXE_T_GM_06", "MXE_T_GM_07", "MXE_T_GM_08", "MXE_T_GM_09", "MXE_T_GM_10", "MXE_T_GM_11", "MXE_W_15760_m590" }, p = { 16130, 0, -392.5, 16086, 0, -392.5, 16057.8, 0, -398.03, 16029.6, 0, -413.04, 16001.4, 0, -435.16, 15973.2, 0, -462.02, 15945, 0, -491.25, 15916.8, 0, -520.48, 15888.6, 0, -547.34, 15860.4, 0, -569.46, 15832.2, 0, -584.47, 15804, 0, -590, 15760, 0, -590 } },
		{ n = "Z4LegDairy", w = 36, l = 2, sp = 45, lab = "Dairy Row", t0 = 15, t1 = 18, low = true, s1 = true, ls = 300, nd = { "MXE_T_JF2", "MXE_T_GD_01", "MXE_T_GD_02", "MXE_T_GD_03", "MXE_T_GD_04", "MXE_T_GD_05", "MXE_T_GD_06", "MXE_T_GD_07", "MXE_T_GD_08", "MXE_T_GD_09", "MXE_T_GD_10", "MXE_T_GD_11", "MXE_T_GD_12", "MXE_W_15760_m195" }, p = { 16158.758, 0, -150, 16115.592, 0, -141.47, 16087.266, 0, -142.717, 16058.939, 0, -146.135, 16030.613, 0, -151.243, 16002.286, 0, -157.557, 15973.959, 0, -164.595, 15945.633, 0, -171.875, 15917.306, 0, -178.913, 15888.98, 0, -185.227, 15860.653, 0, -190.335, 15832.327, 0, -193.753, 15804, 0, -195, 15760, 0, -195 } },
		{ n = "Z4LegTannery", w = 36, l = 2, sp = 45, lab = "Tannery Row", t0 = 15, t1 = 18, low = true, s1 = true, ls = 300, nd = { "MXE_T_JF3", "MXE_T_GT_01", "MXE_T_GT_02", "MXE_T_GT_03", "MXE_T_GT_04", "MXE_T_GT_05", "MXE_T_GT_06", "MXE_T_GT_07", "MXE_T_GT_08", "MXE_T_GT_09", "MXE_T_GT_10", "MXE_W_15760_595" }, p = { 16100, 0, 792.5, 16056, 0, 792.5, 16028, 0, 785.727, 16000, 0, 767.575, 15972, 0, 741.296, 15944, 0, 710.141, 15916, 0, 677.359, 15888, 0, 646.204, 15860, 0, 619.925, 15832, 0, 601.773, 15804, 0, 595, 15760, 0, 595 } },
		{ n = "Z4LegBrewery", w = 36, l = 2, sp = 45, lab = "Brewery Row", t0 = 15, t1 = 18, low = true, s1 = true, ls = 300, nd = { "MXE_T_JF4", "MXE_T_GB_01", "MXE_T_GB_02", "MXE_T_GB_03", "MXE_T_GB_04", "MXE_T_GB_05", "MXE_T_GB_06", "MXE_T_GB_07", "MXE_T_GB_08", "MXE_T_GB_09", "MXE_T_GB_10", "MXE_T_GB_11", "MXE_T_GB_12", "MXE_W_15760_990" }, p = { 16148.207, 0, 1060, 16105.911, 0, 1072.127, 16078.465, 0, 1070.214, 16051.018, 0, 1064.969, 16023.572, 0, 1057.133, 15996.125, 0, 1047.446, 15968.679, 0, 1036.648, 15941.232, 0, 1025.479, 15913.786, 0, 1014.681, 15886.339, 0, 1004.994, 15858.893, 0, 997.158, 15831.446, 0, 991.913, 15804, 0, 990, 15760, 0, 990 } },
	}
	ZE.chains, ZE.names = {}, {}
	for _, c in CH do
		local pts = {}
		for i = 1, #c.p, 3 do table.insert(pts, V3(c.p[i], c.p[i + 1], c.p[i + 2])) end
		assert(#pts == #c.nd, "Z4b: " .. c.n .. ": points and nodes differ")
		local js = {}
		for i = 1, #(c.j or {}), 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end
		local ch = { name = c.n, kind = "road", width = c.w, lanes = c.l, speed = c.sp, root = ROOT, district = DISTRICT, lampStep = c.ls,
			traffic = c.tl ~= nil and ZE.Traffic and ZE.Streets >= c.tl, pts = pts, nodes = c.nd, trim0 = c.t0, trim1 = c.t1, lowStart = c.low,
			stop0 = c.s0, stop1 = c.s1, junctions = js, noPaint = c.np, lampGaps = c.lg, blend = c.bl }
		table.insert(W.Chains, ch)
		table.insert(ZE.chains, c.n)
		if c.lab then table.insert(ZE.names, { c.n, c.lab }) end
	end
	for _, ov in ZE.over do
		table.insert(ZE.names, { ov.name, ({ EOver1 = "North Stair", EOver2 = "Grand Stair", EOver3 = "South Stair" })[ov.name] })
	end
	-- 4. THE DISTRICT'S JUNCTIONS (name, x, y, z, kind, the road that runs on) and the two it lights (the Grand Stair's
	-- crossings with the terraces); the others give way by RoadNetwork's own rule (45_signals, grid ET)
	ZE.junctions = {
		{ "MXE_T_X11", 16560, 30, -985, "cross", "EOver1" },
		{ "MXE_T_X21", 16928, 60, -985, "cross", "EOver1" },
		{ "MXE_T_X12", 16572, 30, 200, "cross", "EOver2" },
		{ "MXE_T_X22", 16940, 60, 200, "cross", "EOver2" },
		{ "MXE_T_X13", 16564, 30, 1385, "cross", "EOver3" },
		{ "MXE_T_X23", 16930, 60, 1385, "cross", "EOver3" },
		{ "MXE_T_JF1", 16130, 0, -392.5, "cross", "Z4Foot" },
		{ "MXE_T_JF2", 16158.758, 0, -150, "tee", "Z4Foot" },
		{ "MXE_T_JF3", 16100, 0, 792.5, "cross", "Z4Foot" },
		{ "MXE_T_JF4", 16148.207, 0, 1060, "tee", "Z4Foot" },
		{ "MXE_T_JL1a1", 16552.405, 30, -850, "tee", "Z4T1a" },
		{ "MXE_T_JL1a2", 16561.126, 30, 50, "tee", "Z4T1a" },
		{ "MXE_T_JTa", 16446, 30, -392.5, "tee", "Z4T1a" },
		{ "MXE_T_JL1b1", 16560.172, 30, 350, "tee", "Z4T1b" },
		{ "MXE_T_JL1b2", 16555.546, 30, 1250, "tee", "Z4T1b" },
		{ "MXE_T_JTb", 16436, 30, 792.5, "tee", "Z4T1b" },
		{ "MXE_T_JL2a1", 16924.057, 60, -850, "tee", "Z4T2a" },
		{ "MXE_T_JL2a2", 16934.056, 60, 50, "tee", "Z4T2a" },
		{ "MXE_T_JL2b1", 16931.642, 60, 350, "tee", "Z4T2b" },
		{ "MXE_T_JL2b2", 16924.193, 60, 1250, "tee", "Z4T2b" },
	}
	ZE.signals = {  }
	for _, n in ZE.signals do table.insert(W.Signals, n) end
	table.insert(W.Grids, { tag = "ET", district = DISTRICT, prefix = ZE.prefix, axis = "z", runs = {}, crosses = {}, roads = ZE.chains,
		widths = { wide = WIDE.width, narrow = NARROW.width }, sidewalk = WALK, ground = W.SURF, lights = true, joinClear = SLIP.reach + 20 })
	-- 5. THE GROUND (W.height's base inside the district: the ridge's flank made steps). Each riser is a sharp step
	-- (8 wide, inside its 14-thick wall) along its line (x every 8 of z from z0), widened into a smooth slope where a
	-- road climbs through (a gap: the slope centred where the road is half way up), and the steps fade into the ridge's
	-- own slope beyond the bends; the foot and the column at 0, the crest at 90
	local G = {
		z0 = -1472, dz = 8, sharp = 8, ease = 36, thick = 14,
		levels = { 0, 30, 60, 90 },
		fade = { n0 = -1330, n1 = -1450, s0 = 1690, s1 = 1810 },
		poly = { 15760, -1380, 16200, -1380, 16200, -1612, 17300, -1612, 17300, 1924, 16200, 1924, 16200, 1780, 15760, 1780 },
		r = {
			{ 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16470, 16469.77, 16469.54, 16469.31, 16469.08, 16468.85, 16468.62, 16468.38, 16468.15, 16467.03, 16465.91, 16464.78, 16463.66, 16462.54, 16461.42, 16460.29, 16459.17, 16457.26, 16455.35, 16453.43, 16451.52, 16449.61, 16447.69, 16445.78, 16443.87, 16441.43, 16438.98, 16436.54, 16434.1, 16431.66, 16429.21, 16426.77, 16424.33, 16421.69, 16419.05, 16416.41, 16413.77, 16411.13, 16408.49, 16405.85, 16403.21, 16400.73, 16398.25, 16395.78, 16393.3, 16390.82, 16388.35, 16385.87, 16383.4, 16381.42, 16379.45, 16377.48, 16375.51, 16373.54, 16371.57, 16369.6, 16367.63, 16366.44, 16365.25, 16364.06, 16362.87, 16361.68, 16360.49, 16359.3, 16358.11, 16357.87, 16357.63, 16357.4, 16357.16, 16356.92, 16356.68, 16356.45, 16356.21, 16356.97, 16357.73, 16358.5, 16359.26, 16360.02, 16360.78, 16361.54, 16362.3, 16363.97, 16365.65, 16367.32, 16368.99, 16370.66, 16372.34, 16374.01, 16375.68, 16378.05, 16380.43, 16382.8, 16385.17, 16387.55, 16389.92, 16392.29, 16394.67, 16397.44, 16400.21, 16402.98, 16405.75, 16408.52, 16411.29, 16414.06, 16416.83, 16419.63, 16422.44, 16425.25, 16428.06, 16430.87, 16433.68, 16436.49, 16439.29, 16441.77, 16444.26, 16446.74, 16449.22, 16451.7, 16454.18, 16456.66, 16459.14, 16460.97, 16462.8, 16464.63, 16466.45, 16468.28, 16470.11, 16471.94, 16473.77, 16474.71, 16475.64, 16476.58, 16477.51, 16478.45, 16479.39, 16480.32, 16481.26, 16481.35, 16481.44, 16481.54, 16481.63, 16481.72, 16481.81, 16481.91, 16482, 16481.98, 16481.97, 16481.95, 16481.93, 16481.92, 16481.9, 16481.88, 16481.87, 16481.12, 16480.37, 16479.62, 16478.87, 16478.12, 16477.37, 16476.62, 16475.88, 16474.11, 16472.34, 16470.58, 16468.81, 16467.04, 16465.28, 16463.51, 16461.74, 16459.19, 16456.64, 16454.09, 16451.54, 16448.99, 16446.44, 16443.89, 16441.34, 16438.34, 16435.35, 16432.35, 16429.35, 16426.35, 16423.36, 16420.36, 16417.36, 16414.31, 16411.26, 16408.21, 16405.16, 16402.11, 16399.06, 16396.01, 16392.96, 16390.25, 16387.55, 16384.84, 16382.14, 16379.44, 16376.73, 16374.03, 16371.33, 16369.32, 16367.32, 16365.31, 16363.31, 16361.3, 16359.3, 16357.29, 16355.29, 16354.24, 16353.2, 16352.15, 16351.1, 16350.06, 16349.01, 16347.97, 16346.92, 16346.96, 16347, 16347.05, 16347.09, 16347.13, 16347.17, 16347.21, 16347.26, 16348.37, 16349.49, 16350.6, 16351.72, 16352.83, 16353.95, 16355.07, 16356.18, 16358.21, 16360.24, 16362.27, 16364.31, 16366.34, 16368.37, 16370.4, 16372.43, 16375.1, 16377.76, 16380.43, 16383.1, 16385.77, 16388.44, 16391.1, 16393.77, 16396.71, 16399.65, 16402.59, 16405.53, 16408.47, 16411.41, 16414.35, 16417.29, 16420.11, 16422.92, 16425.74, 16428.55, 16431.36, 16434.18, 16436.99, 16439.81, 16442.11, 16444.42, 16446.73, 16449.04, 16451.35, 16453.65, 16455.96, 16458.27, 16459.76, 16461.25, 16462.74, 16464.23, 16465.72, 16467.22, 16468.71, 16470.2, 16470.67, 16471.15, 16471.62, 16472.1, 16472.57, 16473.05, 16473.52, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474, 16474 },
			{ 16772, 16772, 16772, 16772, 16772, 16772, 16772, 16772, 16772, 16772, 16772, 16772, 16772, 16772, 16772, 16772, 16772, 16772.01, 16772.02, 16772.03, 16772.04, 16772.05, 16772.06, 16772.07, 16772.08, 16773.55, 16775.03, 16776.5, 16777.98, 16779.45, 16780.93, 16782.41, 16783.88, 16786.79, 16789.69, 16792.6, 16795.51, 16798.41, 16801.32, 16804.23, 16807.13, 16809.91, 16812.68, 16815.45, 16818.22, 16820.99, 16823.77, 16826.54, 16829.31, 16830.4, 16831.48, 16832.57, 16833.65, 16834.74, 16835.83, 16836.91, 16838, 16838, 16838, 16838, 16838, 16838, 16838, 16838, 16838, 16837.88, 16837.76, 16837.64, 16837.52, 16837.4, 16837.28, 16837.16, 16837.04, 16836.46, 16835.88, 16835.29, 16834.71, 16834.13, 16833.54, 16832.96, 16832.38, 16831.38, 16830.39, 16829.4, 16828.41, 16827.41, 16826.42, 16825.43, 16824.44, 16823.17, 16821.9, 16820.64, 16819.37, 16818.11, 16816.84, 16815.58, 16814.31, 16812.95, 16811.58, 16810.22, 16808.86, 16807.49, 16806.13, 16804.77, 16803.41, 16802.14, 16800.87, 16799.6, 16798.33, 16797.06, 16795.79, 16794.53, 16793.26, 16792.26, 16791.27, 16790.27, 16789.28, 16788.28, 16787.29, 16786.29, 16785.3, 16784.72, 16784.15, 16783.58, 16783, 16782.42, 16781.85, 16781.28, 16780.7, 16780.63, 16780.57, 16780.5, 16780.44, 16780.37, 16780.31, 16780.24, 16780.18, 16780.65, 16781.11, 16781.58, 16782.05, 16782.51, 16782.98, 16783.45, 16783.91, 16784.87, 16785.82, 16786.77, 16787.72, 16788.67, 16789.62, 16790.57, 16791.52, 16792.84, 16794.16, 16795.49, 16796.81, 16798.13, 16799.45, 16800.77, 16802.09, 16803.62, 16805.15, 16806.67, 16808.2, 16809.73, 16811.26, 16812.78, 16814.31, 16815.85, 16817.39, 16818.94, 16820.48, 16822.02, 16823.56, 16825.1, 16826.64, 16828, 16829.36, 16830.71, 16832.07, 16833.43, 16834.79, 16836.15, 16837.5, 16838.5, 16839.5, 16840.5, 16841.5, 16842.5, 16843.5, 16844.5, 16845.5, 16846.01, 16846.52, 16847.04, 16847.55, 16848.06, 16848.57, 16849.08, 16849.6, 16849.65, 16849.7, 16849.75, 16849.8, 16849.85, 16849.9, 16849.95, 16850, 16849.99, 16849.98, 16849.96, 16849.95, 16849.94, 16849.93, 16849.92, 16849.9, 16849.38, 16848.85, 16848.32, 16847.79, 16847.26, 16846.73, 16846.2, 16845.67, 16844.42, 16843.17, 16841.93, 16840.68, 16839.43, 16838.18, 16836.93, 16835.69, 16833.88, 16832.08, 16830.28, 16828.47, 16826.67, 16824.87, 16823.06, 16821.26, 16819.14, 16817.02, 16814.9, 16812.77, 16810.65, 16808.53, 16806.41, 16804.29, 16802.12, 16799.96, 16797.79, 16795.63, 16793.46, 16791.3, 16789.13, 16786.97, 16785.04, 16783.12, 16781.19, 16779.26, 16777.33, 16775.41, 16773.48, 16771.55, 16770.11, 16768.67, 16767.22, 16765.78, 16764.34, 16762.89, 16761.45, 16760.01, 16759.23, 16758.45, 16757.67, 16756.9, 16756.12, 16755.34, 16754.57, 16753.79, 16753.77, 16753.75, 16753.73, 16753.71, 16753.69, 16753.67, 16753.65, 16753.64, 16754.37, 16755.1, 16755.83, 16756.56, 16757.29, 16758.02, 16758.75, 16759.48, 16760.85, 16762.22, 16763.59, 16764.96, 16766.33, 16767.7, 16769.07, 16770.44, 16772.26, 16774.07, 16775.89, 16777.71, 16779.52, 16781.34, 16783.16, 16784.97, 16786.99, 16789, 16791.01, 16793.02, 16795.03, 16797.05, 16799.06, 16801.07, 16803, 16804.93, 16806.86, 16808.79, 16810.72, 16812.65, 16814.58, 16816.51, 16818.1, 16819.69, 16821.27, 16822.85, 16824.44, 16826.03, 16827.61, 16829.19, 16830.22, 16831.24, 16832.27, 16833.29, 16834.31, 16835.34, 16836.36, 16837.39, 16837.71, 16838.04, 16838.37, 16838.69, 16839.02, 16839.35, 16839.67, 16840, 16840, 16840, 16840, 16840, 16840, 16840, 16840, 16840, 16838.55, 16837.1, 16835.64, 16834.19, 16832.74, 16831.28, 16829.83, 16828.38, 16823.46, 16818.54, 16813.62, 16808.71, 16803.79, 16798.87, 16793.95, 16789.03, 16786.4, 16783.78, 16781.15, 16778.52, 16775.89, 16773.26, 16770.63, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768, 16768 },
			{ 17120, 17120, 17120, 17120, 17120, 17120, 17120, 17120, 17120, 17120, 17120, 17120, 17120, 17120, 17120, 17120, 17120, 17120.01, 17120.02, 17120.03, 17120.04, 17120.05, 17120.06, 17120.07, 17120.08, 17121.55, 17123.03, 17124.5, 17125.98, 17127.45, 17128.93, 17130.41, 17131.88, 17134.79, 17137.69, 17140.6, 17143.51, 17146.41, 17149.32, 17152.23, 17155.13, 17157.91, 17160.68, 17163.45, 17166.22, 17168.99, 17171.77, 17174.54, 17177.31, 17178.4, 17179.48, 17180.57, 17181.65, 17182.74, 17183.83, 17184.91, 17186, 17186, 17186, 17186, 17186, 17186, 17186, 17186, 17186, 17185.88, 17185.76, 17185.64, 17185.52, 17185.4, 17185.28, 17185.16, 17185.04, 17184.46, 17183.88, 17183.29, 17182.71, 17182.13, 17181.54, 17180.96, 17180.38, 17179.38, 17178.39, 17177.4, 17176.41, 17175.41, 17174.42, 17173.43, 17172.44, 17171.17, 17169.9, 17168.64, 17167.37, 17166.11, 17164.84, 17163.58, 17162.31, 17160.95, 17159.58, 17158.22, 17156.86, 17155.49, 17154.13, 17152.77, 17151.41, 17150.14, 17148.87, 17147.6, 17146.33, 17145.06, 17143.79, 17142.53, 17141.26, 17140.26, 17139.27, 17138.27, 17137.28, 17136.28, 17135.29, 17134.29, 17133.3, 17132.72, 17132.15, 17131.58, 17131, 17130.42, 17129.85, 17129.28, 17128.7, 17128.63, 17128.57, 17128.5, 17128.44, 17128.37, 17128.31, 17128.24, 17128.18, 17128.65, 17129.11, 17129.58, 17130.05, 17130.51, 17130.98, 17131.45, 17131.91, 17132.87, 17133.82, 17134.77, 17135.72, 17136.67, 17137.62, 17138.57, 17139.52, 17140.84, 17142.16, 17143.49, 17144.81, 17146.13, 17147.45, 17148.77, 17150.09, 17151.62, 17153.15, 17154.67, 17156.2, 17157.73, 17159.26, 17160.78, 17162.31, 17163.85, 17165.39, 17166.94, 17168.48, 17170.02, 17171.56, 17173.1, 17174.64, 17176, 17177.36, 17178.71, 17180.07, 17181.43, 17182.79, 17184.15, 17185.5, 17186.5, 17187.5, 17188.5, 17189.5, 17190.5, 17191.5, 17192.5, 17193.5, 17194.01, 17194.52, 17195.04, 17195.55, 17196.06, 17196.57, 17197.08, 17197.6, 17197.65, 17197.7, 17197.75, 17197.8, 17197.85, 17197.9, 17197.95, 17198, 17197.99, 17197.98, 17197.96, 17197.95, 17197.94, 17197.93, 17197.92, 17197.9, 17197.38, 17196.85, 17196.32, 17195.79, 17195.26, 17194.73, 17194.2, 17193.67, 17192.42, 17191.17, 17189.93, 17188.68, 17187.43, 17186.18, 17184.93, 17183.69, 17181.88, 17180.08, 17178.28, 17176.47, 17174.67, 17172.87, 17171.06, 17169.26, 17167.14, 17165.02, 17162.9, 17160.77, 17158.65, 17156.53, 17154.41, 17152.29, 17150.12, 17147.96, 17145.79, 17143.63, 17141.46, 17139.3, 17137.13, 17134.97, 17133.04, 17131.12, 17129.19, 17127.26, 17125.33, 17123.41, 17121.48, 17119.55, 17118.11, 17116.67, 17115.22, 17113.78, 17112.34, 17110.89, 17109.45, 17108.01, 17107.23, 17106.45, 17105.67, 17104.9, 17104.12, 17103.34, 17102.57, 17101.79, 17101.77, 17101.75, 17101.73, 17101.71, 17101.69, 17101.67, 17101.65, 17101.64, 17102.37, 17103.1, 17103.83, 17104.56, 17105.29, 17106.02, 17106.75, 17107.48, 17108.85, 17110.22, 17111.59, 17112.96, 17114.33, 17115.7, 17117.07, 17118.44, 17120.26, 17122.07, 17123.89, 17125.71, 17127.52, 17129.34, 17131.16, 17132.97, 17134.99, 17137, 17139.01, 17141.02, 17143.03, 17145.05, 17147.06, 17149.07, 17151, 17152.93, 17154.86, 17156.79, 17158.72, 17160.65, 17162.58, 17164.51, 17166.1, 17167.69, 17169.27, 17170.85, 17172.44, 17174.03, 17175.61, 17177.19, 17178.22, 17179.24, 17180.27, 17181.29, 17182.31, 17183.34, 17184.36, 17185.39, 17185.71, 17186.04, 17186.37, 17186.69, 17187.02, 17187.35, 17187.67, 17188, 17188, 17188, 17188, 17188, 17188, 17188, 17188, 17188, 17186.55, 17185.1, 17183.64, 17182.19, 17180.74, 17179.28, 17177.83, 17176.38, 17171.46, 17166.54, 17161.62, 17156.71, 17151.79, 17146.87, 17141.95, 17137.03, 17134.4, 17131.78, 17129.15, 17126.52, 17123.89, 17121.26, 17118.63, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116, 17116 },
		},
		gaps = {
			{ { z0 = -99999, z1 = -1330, w = 400 }, { z0 = 1690, z1 = 99999, w = 400 }, { z0 = -1097, z1 = -873, cx = 16386, w = 260 }, { z0 = 88, z1 = 312, cx = 16392, w = 260 }, { z0 = 1273, z1 = 1497, cx = 16388, w = 260 }, { z0 = -452.5, z1 = -113.184, cx = 16271.25, w = 230 }, { z0 = 513.184, z1 = 852.5, cx = 16265.625, w = 230 } },
			{ { z0 = -99999, z1 = -1330, w = 400 }, { z0 = 1690, z1 = 99999, w = 400 }, { z0 = -1097, z1 = -873, cx = 16742.576, w = 260 }, { z0 = 88, z1 = 312, cx = 16754.633, w = 260 }, { z0 = 1273, z1 = 1497, cx = 16745.508, w = 260 } },
			{ { z0 = -99999, z1 = -1330, w = 400 }, { z0 = 1690, z1 = 99999, w = 400 }, { z0 = -1097, z1 = -873, cx = 17109.424, w = 260 }, { z0 = 88, z1 = 312, cx = 17115.367, w = 260 }, { z0 = 1273, z1 = 1497, cx = 17110.492, w = 260 } },
		},
	}
	ZE.ground = G
	local function inPoly(poly: { number }, x: number, z: number): boolean
		local ins, n = false, #poly // 2
		for i = 1, n do
			local j = i % n + 1
			local ax, az, bx, bz = poly[2 * i - 1], poly[2 * i], poly[2 * j - 1], poly[2 * j]
			if (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end
		end
		return ins
	end
	-- the district's outline ("clear" and "terrain" work inside it; the ground is the ridge's at its edge)
	function ZE.inside(x: number, z: number): boolean
		return inPoly(G.poly, x, z)
	end
	-- riser r's line at z
	function ZE.riserX(r: number, z: number): number
		local list = G.r[r]
		local t = (z - G.z0) / G.dz
		local i = math.clamp(math.floor(t), 0, #list - 2)
		local u = math.clamp(t - i, 0, 1)
		return list[i + 1] + (list[i + 2] - list[i + 1]) * u
	end
	-- riser r's step at z: its centre and its width (sharp under a wall; in a gap and GAP's ease beside it, wider)
	function ZE.stepAt(r: number, z: number): (number, number, number)
		local c, wd, open = ZE.riserX(r, z), G.sharp, 0
		for _, g in G.gaps[r] do
			local d = math.max(g.z0 - z, 0, z - g.z1)
			if d < G.ease then
				local u = 1 - smooth(d / G.ease)
				if g.cx then c += (g.cx - c) * u end
				wd += (g.w - wd) * u
				open = math.max(open, u)
			end
		end
		return c, wd, open
	end
	-- how much of the steps stands at z (1 between the bends, fading to 0 beyond them: the ridge's own slope)
	function ZE.steps(z: number): number
		if z < G.fade.n0 then return 1 - smooth((G.fade.n0 - z) / (G.fade.n0 - G.fade.n1)) end
		if z > G.fade.s0 then return 1 - smooth((z - G.fade.s0) / (G.fade.s1 - G.fade.s0)) end
		return 1
	end
	-- the ground's height over the plain at (x, z) in the district (W.height adds the plain's level, the beds and benches)
	function ZE.base(x: number, z: number, rise: number): number
		local h = 0
		for r = 1, 3 do
			local c, wd = ZE.stepAt(r, z)
			h += (G.levels[r + 1] - G.levels[r]) * smooth((x - c) / wd + 0.5)
		end
		local a = ZE.steps(z)
		return h * a + rise * (1 - a)
	end
	-- 6. EVERYTHING ELSE (72_district_E.lua builds it; tools/z4b_blocks.py made it): sidewalks (top, then the piece's
	-- corners x, z ...: convex, 0.8 over their street), the terrace walls (riser, ax, az, bx, bz, top, bottom, thick),
	-- their piers (x, z, tx, tz, top, bottom, size), pavings (kind, top, box cx, cz, ux, uz, hw, hd | tris x, z x 3 ...),
	-- car park bays (x1, z1, x2, z2, y), buildings (id, kind, cx, cz, fx, fz, w, d, shelf y, height, storeys | model,
	-- scale; block), trees (kind, x, z, scale, y), props (kind, ...), the square's structures, the blocks' uses
	-- the seam's sidewalk strips that stay as they stand (x0, x1, z0, z1): a SidewalksEW piece or a PalmsEW pine whose
	-- middle is in one stays ("clear" moves the others inside the outline)
	ZE.keep = { { 15778, 15790, -1362, 1762 }, { 15790, 16170, -1362, -1350 }, { 15790, 16170, -1015, -955 }, { 15790, 16170, 160, 240 }, { 15790, 16170, 1355, 1415 }, { 15790, 16170, 1750, 1762 } }
	ZE.walks = {
		{ 0.8, 16182, -1362, 16182, -1344.845, 16170, -1345.347, 16170, -1362 },
		{ 0.8, 16182, -1344.845, 16179.173, -1311.15, 16167.297, -1313.129, 16170, -1345.347 },
		{ 0.8, 16179.173, -1311.15, 16170.581, -1277.004, 16159.001, -1280.158, 16167.297, -1313.129 },
		{ 0.8, 16170.581, -1277.004, 16159.891, -1240.556, 16148.205, -1243.351, 16159.001, -1280.158 },
		{ 0.8, 16159.891, -1240.556, 16152.705, -1201.983, 16140.689, -1203.001, 16148.205, -1243.351 },
		{ 0.8, 16152.705, -1201.983, 16153.299, -1162.552, 16141.318, -1161.223, 16140.689, -1203.001 },
		{ 0.8, 16153.299, -1162.552, 16161.301, -1124.229, 16149.655, -1121.291, 16141.318, -1161.223 },
		{ 0.8, 16161.301, -1124.229, 16172.018, -1088.11, 16160.414, -1085.031, 16149.655, -1121.291 },
		{ 0.8, 16172.018, -1088.11, 16179.963, -1054.205, 16168.046, -1052.463, 16160.414, -1085.031 },
		{ 0.8, 16179.963, -1054.205, 16182, -1020.368, 16170, -1020.007, 16168.046, -1052.463 },
		{ 0.8, 16182, -1020.368, 16182, -1003, 16170, -1003, 16170, -1020.007 },
		{ 0.8, 16182, -967, 16182, -948.087, 16170, -948.166, 16170, -967 },
		{ 0.8, 16182, -948.087, 16181.52, -911.542, 16169.524, -911.945, 16170, -948.166 },
		{ 0.8, 16181.52, -911.542, 16179.558, -875.23, 16167.588, -876.113, 16169.524, -911.945 },
		{ 0.8, 16179.558, -875.23, 16176.156, -838.864, 16164.228, -840.19, 16167.588, -876.113 },
		{ 0.8, 16176.156, -838.864, 16171.459, -802.402, 16159.58, -804.107, 16164.228, -840.19 },
		{ 0.8, 16171.459, -802.402, 16165.668, -765.82, 16153.836, -767.825, 16159.58, -804.107 },
		{ 0.8, 16165.668, -765.82, 16159.033, -729.104, 16147.239, -731.319, 16153.836, -767.825 },
		{ 0.8, 16159.033, -729.104, 16151.847, -692.24, 16140.075, -694.567, 16147.239, -731.319 },
		{ 0.8, 16151.847, -692.24, 16144.43, -655.226, 16132.66, -657.564, 16140.075, -694.567 },
		{ 0.8, 16144.43, -655.226, 16137.113, -618.059, 16125.325, -620.307, 16132.66, -657.564 },
		{ 0.8, 16137.113, -618.059, 16130.23, -580.743, 16118.407, -582.802, 16125.325, -620.307 },
		{ 0.8, 16130.23, -580.743, 16124.096, -543.29, 16112.227, -545.067, 16118.407, -582.802 },
		{ 0.8, 16124.096, -543.29, 16118.997, -505.714, 16107.079, -507.128, 16112.227, -545.067 },
		{ 0.8, 16118.997, -505.714, 16115.17, -468.036, 16103.208, -469.019, 16107.079, -507.128 },
		{ 0.8, 16115.17, -468.036, 16112.799, -430.287, 16100.807, -430.791, 16103.208, -469.019 },
		{ 0.8, 16112.799, -430.287, 16112.379, -410.5, 16100.376, -410.5, 16100.807, -430.791 },
		{ 0.8, 16112.355, -374.5, 16112.7, -357.148, 16100.707, -356.676, 16100.352, -374.5 },
		{ 0.8, 16112.7, -357.148, 16114.781, -321.828, 16102.815, -320.904, 16100.707, -356.676 },
		{ 0.8, 16114.781, -321.828, 16118.151, -286.567, 16106.224, -285.231, 16102.815, -320.904 },
		{ 0.8, 16118.151, -286.567, 16122.671, -251.391, 16110.79, -249.698, 16106.224, -285.231 },
		{ 0.8, 16122.671, -251.391, 16128.157, -216.317, 16116.32, -214.338, 16110.79, -249.698 },
		{ 0.8, 16128.157, -216.317, 16134.381, -181.362, 16122.582, -179.174, 16116.32, -214.338 },
		{ 0.8, 16134.381, -181.362, 16137.692, -164.185, 16125.92, -161.859, 16122.582, -179.174 },
		{ 0.8, 16144.627, -128.86, 16148.101, -111.48, 16136.332, -109.133, 16132.855, -126.533 },
		{ 0.8, 16148.101, -111.48, 16155.049, -76.562, 16143.27, -74.27, 16136.332, -109.133 },
		{ 0.8, 16155.049, -76.562, 16161.663, -41.779, 16149.856, -39.632, 16143.27, -74.27 },
		{ 0.8, 16161.663, -41.779, 16167.68, -7.123, 16155.834, -5.206, 16149.856, -39.632 },
		{ 0.8, 16167.68, -7.123, 16172.867, 27.415, 16160.974, 29.024, 16155.834, -5.206 },
		{ 0.8, 16172.867, 27.415, 16177.02, 61.852, 16165.082, 63.086, 16160.974, 29.024 },
		{ 0.8, 16177.02, 61.852, 16179.984, 96.209, 16168.009, 97.015, 16165.082, 63.086 },
		{ 0.8, 16179.984, 96.209, 16181.644, 130.528, 16169.647, 130.88, 16168.009, 97.015 },
		{ 0.8, 16181.644, 130.528, 16182, 165.093, 16170, 165.154, 16169.647, 130.88 },
		{ 0.8, 16182, 165.093, 16182, 174, 16170, 174, 16170, 165.154 },
		{ 0.8, 16182, 226, 16182, 236.862, 16170, 236.75, 16170, 226 },
		{ 0.8, 16182, 236.862, 16181.319, 273.2, 16169.327, 272.625, 16170, 236.75 },
		{ 0.8, 16181.319, 273.2, 16178.539, 309.208, 16166.601, 307.95, 16169.327, 272.625 },
		{ 0.8, 16178.539, 309.208, 16173.716, 345.302, 16161.861, 343.42, 16166.601, 307.95 },
		{ 0.8, 16173.716, 345.302, 16167.046, 381.54, 16155.288, 379.129, 16161.861, 343.42 },
		{ 0.8, 16167.046, 381.54, 16158.811, 417.952, 16147.147, 415.129, 16155.288, 379.129 },
		{ 0.8, 16158.811, 417.952, 16149.363, 454.555, 16137.772, 451.445, 16147.147, 415.129 },
		{ 0.8, 16149.363, 454.555, 16139.114, 491.359, 16127.565, 488.098, 16137.772, 451.445 },
		{ 0.8, 16139.114, 491.359, 16128.52, 528.367, 16116.975, 525.092, 16127.565, 488.098 },
		{ 0.8, 16128.52, 528.367, 16118.053, 565.582, 16106.474, 562.428, 16116.975, 525.092 },
		{ 0.8, 16118.053, 565.582, 16108.193, 603, 16096.547, 600.103, 16106.474, 562.428 },
		{ 0.8, 16108.193, 603, 16099.394, 640.61, 16087.657, 638.101, 16096.547, 600.103 },
		{ 0.8, 16099.394, 640.61, 16092.068, 678.399, 16080.233, 676.395, 16087.657, 638.101 },
		{ 0.8, 16092.068, 678.399, 16086.564, 716.34, 16074.641, 714.941, 16080.233, 676.395 },
		{ 0.8, 16086.564, 716.34, 16083.149, 754.39, 16071.166, 753.671, 16074.641, 714.941 },
		{ 0.8, 16083.149, 754.39, 16082.539, 774.5, 16070.533, 774.5, 16071.166, 753.671 },
		{ 0.8, 16082.487, 810.5, 16082.938, 826.915, 16070.951, 827.566, 16070.483, 810.5 },
		{ 0.8, 16082.938, 826.915, 16085.732, 861.285, 16073.796, 862.558, 16070.951, 827.566 },
		{ 0.8, 16085.732, 861.285, 16090.265, 895.572, 16078.404, 897.412, 16073.796, 862.558 },
		{ 0.8, 16090.265, 895.572, 16096.355, 929.745, 16084.581, 932.075, 16078.404, 897.412 },
		{ 0.8, 16096.355, 929.745, 16103.766, 963.78, 16092.079, 966.508, 16084.581, 932.075 },
		{ 0.8, 16103.766, 963.78, 16112.21, 997.661, 16100.596, 1000.685, 16092.079, 966.508 },
		{ 0.8, 16112.21, 997.661, 16121.368, 1031.38, 16109.806, 1034.591, 16100.596, 1000.685 },
		{ 0.8, 16121.368, 1031.38, 16125.987, 1047.646, 16114.452, 1050.953, 16109.806, 1034.591 },
		{ 0.8, 16135.85, 1082.268, 16141.195, 1100.975, 16129.641, 1104.218, 16124.314, 1085.576 },
		{ 0.8, 16141.195, 1100.975, 16151.077, 1136.828, 16139.475, 1139.898, 16129.641, 1104.218 },
		{ 0.8, 16151.077, 1136.828, 16160.126, 1172.49, 16148.449, 1175.261, 16139.475, 1139.898 },
		{ 0.8, 16160.126, 1172.49, 16167.967, 1207.971, 16156.197, 1210.323, 16148.449, 1175.261 },
		{ 0.8, 16167.967, 1207.971, 16174.282, 1243.293, 16162.418, 1245.117, 16156.197, 1210.323 },
		{ 0.8, 16174.282, 1243.293, 16178.819, 1278.48, 16166.876, 1279.688, 16162.418, 1245.117 },
		{ 0.8, 16178.819, 1278.48, 16181.402, 1313.591, 16169.409, 1314.133, 16166.876, 1279.688 },
		{ 0.8, 16181.402, 1313.591, 16182, 1349.041, 16170, 1349.142, 16169.409, 1314.133 },
		{ 0.8, 16182, 1349.041, 16182, 1367, 16170, 1367, 16170, 1349.142 },
		{ 0.8, 16182, 1403, 16182, 1420.188, 16170, 1419.707, 16170, 1403 },
		{ 0.8, 16182, 1420.188, 16179.336, 1453.372, 16167.482, 1451.074, 16170, 1419.707 },
		{ 0.8, 16179.336, 1453.372, 16168.917, 1486.724, 16157.595, 1482.722, 16167.482, 1451.074 },
		{ 0.8, 16168.917, 1486.724, 16154.606, 1522.895, 16143.215, 1519.068, 16157.595, 1482.722 },
		{ 0.8, 16154.606, 1522.895, 16143.744, 1561.909, 16131.777, 1560.151, 16143.215, 1519.068 },
		{ 0.8, 16143.744, 1561.909, 16142.928, 1602.479, 16130.899, 1603.828, 16131.777, 1560.151 },
		{ 0.8, 16142.928, 1602.479, 16152.705, 1641.834, 16141.247, 1645.481, 16130.899, 1603.828 },
		{ 0.8, 16152.705, 1641.834, 16167.011, 1678.417, 16155.728, 1682.513, 16141.247, 1645.481 },
		{ 0.8, 16167.011, 1678.417, 16178.308, 1712.089, 16166.525, 1714.694, 16155.728, 1682.513 },
		{ 0.8, 16178.308, 1712.089, 16182, 1745.095, 16170, 1745.764, 16166.525, 1714.694 },
		{ 0.8, 16182, 1745.095, 16182, 1762, 16170, 1762, 16170, 1745.764 },
		{ 0.8, 16230, -1380, 16230, -1342.835, 16218, -1343.337, 16218, -1380 },
		{ 0.8, 16230, -1342.835, 16226.678, -1303.235, 16214.802, -1305.214, 16218, -1343.337 },
		{ 0.8, 16226.678, -1303.235, 16216.903, -1264.388, 16205.323, -1267.542, 16214.802, -1305.214 },
		{ 0.8, 16216.903, -1264.388, 16206.635, -1229.377, 16194.949, -1232.172, 16205.323, -1267.542 },
		{ 0.8, 16206.635, -1229.377, 16200.772, -1197.909, 16188.756, -1198.927, 16194.949, -1232.172 },
		{ 0.8, 16200.772, -1197.909, 16201.225, -1167.867, 16189.244, -1166.538, 16188.756, -1198.927 },
		{ 0.8, 16201.225, -1167.867, 16207.882, -1135.981, 16196.237, -1133.043, 16189.244, -1166.538 },
		{ 0.8, 16207.882, -1135.981, 16218.433, -1100.423, 16206.829, -1097.344, 16196.237, -1133.043 },
		{ 0.8, 16218.433, -1100.423, 16227.63, -1061.173, 16215.713, -1059.431, 16206.829, -1097.344 },
		{ 0.8, 16227.63, -1061.173, 16230, -1021.811, 16218, -1021.45, 16215.713, -1059.431 },
		{ 0.8, 16230, -1021.811, 16230, -1003, 16218, -1003, 16218, -1021.45 },
		{ 0.8, 16230, -967, 16230, -947.772, 16218, -947.851, 16218, -967 },
		{ 0.8, 16230, -947.772, 16229.503, -909.931, 16217.507, -910.334, 16218, -947.851 },
		{ 0.8, 16229.503, -909.931, 16227.437, -871.699, 16215.467, -872.582, 16217.507, -910.334 },
		{ 0.8, 16227.437, -871.699, 16223.87, -833.56, 16211.941, -834.886, 16215.467, -872.582 },
		{ 0.8, 16223.87, -833.56, 16218.977, -795.581, 16207.098, -797.286, 16211.941, -834.886 },
		{ 0.8, 16218.977, -795.581, 16212.996, -757.799, 16201.164, -759.804, 16207.098, -797.286 },
		{ 0.8, 16212.996, -757.799, 16206.21, -720.243, 16194.416, -722.458, 16201.164, -759.804 },
		{ 0.8, 16206.21, -720.243, 16198.937, -682.933, 16187.164, -685.26, 16194.416, -722.458 },
		{ 0.8, 16198.937, -682.933, 16191.51, -645.874, 16179.74, -648.212, 16187.164, -685.26 },
		{ 0.8, 16191.51, -645.874, 16184.265, -609.069, 16172.477, -611.317, 16179.74, -648.212 },
		{ 0.8, 16184.265, -609.069, 16177.521, -572.51, 16165.698, -574.569, 16172.477, -611.317 },
		{ 0.8, 16177.521, -572.51, 16171.572, -536.183, 16159.703, -537.96, 16165.698, -574.569 },
		{ 0.8, 16171.572, -536.183, 16166.669, -500.06, 16154.751, -501.474, 16159.703, -537.96 },
		{ 0.8, 16166.669, -500.06, 16163.018, -464.105, 16151.056, -465.088, 16154.751, -501.474 },
		{ 0.8, 16163.018, -464.105, 16160.767, -428.271, 16148.775, -428.775, 16151.056, -465.088 },
		{ 0.8, 16160.767, -428.271, 16160.304, -406.5, 16148.302, -406.5, 16148.775, -428.775 },
		{ 0.8, 16160.285, -378.5, 16160.672, -359.038, 16148.679, -358.566, 16148.282, -378.5 },
		{ 0.8, 16160.672, -359.038, 16162.646, -325.524, 16150.68, -324.6, 16148.679, -358.566 },
		{ 0.8, 16162.646, -325.524, 16165.859, -291.911, 16153.932, -290.575, 16150.68, -324.6 },
		{ 0.8, 16165.859, -291.911, 16170.196, -258.16, 16158.315, -256.467, 16153.932, -290.575 },
		{ 0.8, 16170.196, -258.16, 16175.502, -224.234, 16163.666, -222.255, 16158.315, -256.467 },
		{ 0.8, 16175.502, -224.234, 16181.578, -190.112, 16169.779, -187.924, 16163.666, -222.255 },
		{ 0.8, 16181.578, -190.112, 16188.196, -155.779, 16176.421, -153.467, 16169.779, -187.924 },
		{ 0.8, 16188.196, -155.779, 16195.174, -120.867, 16183.405, -118.52, 16176.421, -153.467 },
		{ 0.8, 16195.174, -120.867, 16202.166, -85.73, 16190.387, -83.438, 16183.405, -118.52 },
		{ 0.8, 16202.166, -85.73, 16208.89, -50.368, 16197.083, -48.221, 16190.387, -83.438 },
		{ 0.8, 16208.89, -50.368, 16215.067, -14.794, 16203.22, -12.877, 16197.083, -48.221 },
		{ 0.8, 16215.067, -14.794, 16220.438, 20.976, 16208.545, 22.585, 16203.22, -12.877 },
		{ 0.8, 16220.438, 20.976, 16224.772, 56.914, 16212.834, 58.148, 16208.545, 22.585 },
		{ 0.8, 16224.772, 56.914, 16227.884, 92.985, 16215.909, 93.791, 16212.834, 58.148 },
		{ 0.8, 16227.884, 92.985, 16229.632, 129.12, 16217.635, 129.472, 16215.909, 93.791 },
		{ 0.8, 16229.632, 129.12, 16230, 164.846, 16218, 164.907, 16217.635, 129.472 },
		{ 0.8, 16230, 164.846, 16230, 174, 16218, 174, 16218, 164.907 },
		{ 0.8, 16230, 226, 16230, 237.312, 16218, 237.2, 16218, 226 },
		{ 0.8, 16230, 237.312, 16229.284, 275.499, 16217.293, 274.924, 16218, 237.2 },
		{ 0.8, 16229.284, 275.499, 16226.294, 314.238, 16214.355, 312.98, 16217.293, 274.924 },
		{ 0.8, 16226.294, 314.238, 16221.137, 352.83, 16209.282, 350.948, 16214.355, 312.98 },
		{ 0.8, 16221.137, 352.83, 16214.077, 391.183, 16202.319, 388.772, 16209.282, 350.948 },
		{ 0.8, 16214.077, 391.183, 16205.469, 429.247, 16193.804, 426.424, 16202.319, 388.772 },
		{ 0.8, 16205.469, 429.247, 16195.726, 466.993, 16184.135, 463.883, 16193.804, 426.424 },
		{ 0.8, 16195.726, 466.993, 16185.308, 504.402, 16173.759, 501.141, 16184.135, 463.883 },
		{ 0.8, 16185.308, 504.402, 16174.697, 541.47, 16163.152, 538.195, 16173.759, 501.141 },
		{ 0.8, 16174.697, 541.47, 16164.368, 578.196, 16152.789, 575.042, 16163.152, 538.195 },
		{ 0.8, 16164.368, 578.196, 16154.779, 614.585, 16143.133, 611.688, 16152.789, 575.042 },
		{ 0.8, 16154.779, 614.585, 16146.341, 650.649, 16134.604, 648.14, 16143.133, 611.688 },
		{ 0.8, 16146.341, 650.649, 16139.407, 686.417, 16127.573, 684.413, 16134.604, 648.14 },
		{ 0.8, 16139.407, 686.417, 16134.255, 721.935, 16122.332, 720.536, 16127.573, 684.413 },
		{ 0.8, 16134.255, 721.935, 16131.084, 757.267, 16119.101, 756.548, 16122.332, 720.536 },
		{ 0.8, 16131.084, 757.267, 16130.439, 778.5, 16118.434, 778.5, 16119.101, 756.548 },
		{ 0.8, 16130.396, 806.5, 16130.885, 824.31, 16118.898, 824.961, 16118.391, 806.5 },
		{ 0.8, 16130.885, 824.31, 16133.476, 856.192, 16121.54, 857.465, 16118.898, 824.961 },
		{ 0.8, 16133.476, 856.192, 16137.71, 888.212, 16125.848, 890.052, 16121.54, 857.465 },
		{ 0.8, 16137.71, 888.212, 16143.45, 920.425, 16131.676, 922.755, 16125.848, 890.052 },
		{ 0.8, 16143.45, 920.425, 16150.515, 952.868, 16138.828, 955.596, 16131.676, 922.755 },
		{ 0.8, 16150.515, 952.868, 16158.663, 985.565, 16147.05, 988.589, 16138.828, 955.596 },
		{ 0.8, 16158.663, 985.565, 16167.618, 1018.533, 16156.056, 1021.744, 16147.05, 988.589 },
		{ 0.8, 16167.618, 1018.533, 16177.059, 1051.781, 16165.518, 1055.069, 16156.056, 1021.744 },
		{ 0.8, 16177.059, 1051.781, 16187.41, 1088.004, 16175.856, 1091.247, 16165.518, 1055.069 },
		{ 0.8, 16187.41, 1088.004, 16197.482, 1124.546, 16185.88, 1127.617, 16175.856, 1091.247 },
		{ 0.8, 16197.482, 1124.546, 16206.834, 1161.405, 16195.157, 1164.176, 16185.88, 1127.617 },
		{ 0.8, 16206.834, 1161.405, 16215.047, 1198.565, 16203.277, 1200.916, 16195.157, 1164.176 },
		{ 0.8, 16215.047, 1198.565, 16221.738, 1235.995, 16209.874, 1237.82, 16203.277, 1200.916 },
		{ 0.8, 16221.738, 1235.995, 16226.593, 1273.646, 16214.65, 1274.854, 16209.874, 1237.82 },
		{ 0.8, 16226.593, 1273.646, 16229.372, 1311.423, 16217.379, 1311.965, 16214.65, 1274.854 },
		{ 0.8, 16229.372, 1311.423, 16230, 1348.636, 16218, 1348.737, 16217.379, 1311.965 },
		{ 0.8, 16230, 1348.636, 16230, 1367, 16218, 1367, 16218, 1348.737 },
		{ 0.8, 16230, 1403, 16230, 1422.111, 16218, 1421.63, 16218, 1403 },
		{ 0.8, 16230, 1422.111, 16226.753, 1462.562, 16214.898, 1460.264, 16218, 1421.63 },
		{ 0.8, 16226.753, 1462.562, 16214.204, 1502.732, 16202.882, 1498.73, 16214.898, 1460.264 },
		{ 0.8, 16214.204, 1502.732, 16200.169, 1538.204, 16188.779, 1534.377, 16202.882, 1498.73 },
		{ 0.8, 16200.169, 1538.204, 16191.612, 1568.939, 16179.645, 1567.181, 16188.779, 1534.377 },
		{ 0.8, 16191.612, 1568.939, 16191.047, 1597.082, 16179.017, 1598.431, 16179.645, 1567.181 },
		{ 0.8, 16191.047, 1597.082, 16198.54, 1627.247, 16187.082, 1630.894, 16179.017, 1598.431 },
		{ 0.8, 16198.54, 1627.247, 16212.143, 1662.033, 16200.86, 1666.129, 16187.082, 1630.894 },
		{ 0.8, 16212.143, 1662.033, 16225.442, 1701.67, 16213.659, 1704.275, 16200.86, 1666.129 },
		{ 0.8, 16225.442, 1701.67, 16230, 1742.418, 16218, 1743.087, 16213.659, 1704.275 },
		{ 0.8, 16230, 1742.418, 16230, 1780, 16218, 1780, 16218, 1743.087 },
		{ 30.8, 16542, -967, 16542, -951.379, 16530, -951.465, 16530, -967 },
		{ 30.8, 16542, -951.379, 16541.525, -918.301, 16529.532, -918.835, 16530, -951.465 },
		{ 30.8, 16541.525, -918.301, 16539.083, -885.635, 16527.143, -886.892, 16529.532, -918.835 },
		{ 30.8, 16539.083, -885.635, 16534.636, -852.921, 16522.79, -854.869, 16527.143, -886.892 },
		{ 30.8, 16534.636, -852.921, 16528.016, -818.648, 16516.289, -821.208, 16522.79, -854.869 },
		{ 30.8, 16528.016, -818.648, 16519.624, -784.207, 16508.019, -787.269, 16516.289, -821.208 },
		{ 30.8, 16519.624, -784.207, 16509.782, -749.571, 16498.282, -753.003, 16508.019, -787.269 },
		{ 30.8, 16509.782, -749.571, 16498.881, -714.727, 16487.453, -718.391, 16498.282, -753.003 },
		{ 30.8, 16498.881, -714.727, 16487.365, -679.671, 16475.968, -683.427, 16487.453, -718.391 },
		{ 30.8, 16487.365, -679.671, 16475.707, -644.404, 16464.294, -648.109, 16475.968, -683.427 },
		{ 30.8, 16475.707, -644.404, 16464.399, -608.923, 16452.923, -612.436, 16464.294, -648.109 },
		{ 30.8, 16464.399, -608.923, 16453.92, -573.231, 16442.347, -576.41, 16452.923, -612.436 },
		{ 30.8, 16453.92, -573.231, 16444.729, -537.333, 16433.036, -540.042, 16442.347, -576.41 },
		{ 30.8, 16444.729, -537.333, 16437.237, -501.246, 16425.42, -503.358, 16433.036, -540.042 },
		{ 30.8, 16437.237, -501.246, 16431.793, -464.998, 16419.87, -466.406, 16425.42, -503.358 },
		{ 30.8, 16431.793, -464.998, 16428.655, -428.631, 16416.664, -429.256, 16419.87, -466.406 },
		{ 30.8, 16428.655, -428.631, 16428.252, -406.5, 16416.25, -406.5, 16416.664, -429.256 },
		{ 30.8, 16428.713, -378.5, 16430.002, -354.046, 16418.04, -352.994, 16416.696, -378.5 },
		{ 30.8, 16430.002, -354.046, 16434.705, -315.969, 16422.842, -314.116, 16418.04, -352.994 },
		{ 30.8, 16434.705, -315.969, 16441.888, -278.036, 16430.159, -275.477, 16422.842, -314.116 },
		{ 30.8, 16441.888, -278.036, 16451.226, -240.291, 16439.641, -237.151, 16430.159, -275.477 },
		{ 30.8, 16451.226, -240.291, 16462.292, -202.76, 16450.836, -199.183, 16439.641, -237.151 },
		{ 30.8, 16462.292, -202.76, 16474.594, -165.455, 16463.233, -161.592, 16450.836, -199.183 },
		{ 30.8, 16474.594, -165.455, 16487.584, -128.382, 16476.268, -124.386, 16463.233, -161.592 },
		{ 30.8, 16487.584, -128.382, 16500.692, -91.541, 16489.369, -87.569, 16476.268, -124.386 },
		{ 30.8, 16500.692, -91.541, 16513.352, -54.934, 16501.966, -51.141, 16489.369, -87.569 },
		{ 30.8, 16513.352, -54.934, 16525.017, -18.56, 16513.525, -15.1, 16501.966, -51.141 },
		{ 30.8, 16525.017, -18.56, 16535.197, 17.586, 16523.567, 20.56, 16513.525, -15.1 },
		{ 30.8, 16535.197, 17.586, 16543.465, 53.512, 16531.69, 55.853, 16523.567, 20.56 },
		{ 30.8, 16543.465, 53.512, 16549.57, 89.868, 16537.667, 91.447, 16531.69, 55.853 },
		{ 30.8, 16549.57, 89.868, 16553.109, 126.096, 16541.123, 126.826, 16537.667, 91.447 },
		{ 30.8, 16553.109, 126.096, 16554, 162.719, 16542, 162.865, 16541.123, 126.826 },
		{ 30.8, 16554, 162.719, 16554, 174, 16542, 174, 16542, 162.865 },
		{ 30.8, 16590, -967, 16590, -951.035, 16578, -951.121, 16578, -967 },
		{ 30.8, 16590, -951.035, 16589.5, -916.165, 16577.506, -916.699, 16578, -951.121 },
		{ 30.8, 16589.5, -916.165, 16586.841, -880.608, 16574.901, -881.865, 16577.506, -916.699 },
		{ 30.8, 16586.841, -880.608, 16583.633, -857.008, 16571.788, -858.963, 16574.901, -881.865 },
		{ 30.8, 16579.738, -833.326, 16574.926, -808.408, 16563.198, -810.968, 16567.894, -835.281 },
		{ 30.8, 16574.926, -808.408, 16566.044, -771.961, 16554.439, -775.022, 16563.198, -810.968 },
		{ 30.8, 16566.044, -771.961, 16555.781, -735.843, 16544.281, -739.275, 16554.439, -775.022 },
		{ 30.8, 16555.781, -735.843, 16544.59, -700.071, 16533.162, -703.735, 16544.281, -739.275 },
		{ 30.8, 16544.59, -700.071, 16532.954, -664.649, 16521.557, -668.405, 16533.162, -703.735 },
		{ 30.8, 16532.954, -664.649, 16521.363, -629.583, 16509.949, -633.288, 16521.557, -668.405 },
		{ 30.8, 16521.363, -629.583, 16510.299, -594.872, 16498.824, -598.385, 16509.949, -633.288 },
		{ 30.8, 16510.299, -594.872, 16500.212, -560.514, 16488.639, -563.693, 16498.824, -598.385 },
		{ 30.8, 16500.212, -560.514, 16491.503, -526.496, 16479.81, -529.205, 16488.639, -563.693 },
		{ 30.8, 16491.503, -526.496, 16484.506, -492.796, 16472.689, -494.908, 16479.81, -529.205 },
		{ 30.8, 16484.506, -492.796, 16479.485, -459.364, 16467.562, -460.772, 16472.689, -494.908 },
		{ 30.8, 16479.485, -459.364, 16476.617, -426.127, 16464.627, -426.753, 16467.562, -460.772 },
		{ 30.8, 16476.617, -426.127, 16476.014, -393.017, 16464.009, -392.81, 16464.627, -426.753 },
		{ 30.8, 16476.014, -393.017, 16477.846, -358.256, 16465.885, -357.204, 16464.009, -392.81 },
		{ 30.8, 16477.846, -358.256, 16482.154, -323.384, 16470.291, -321.531, 16465.885, -357.204 },
		{ 30.8, 16482.154, -323.384, 16488.802, -288.273, 16477.073, -285.714, 16470.291, -321.531 },
		{ 30.8, 16488.802, -288.273, 16497.566, -252.849, 16485.981, -249.709, 16477.073, -285.714 },
		{ 30.8, 16497.566, -252.849, 16508.117, -217.067, 16496.661, -213.49, 16485.981, -249.709 },
		{ 30.8, 16508.117, -217.067, 16520.041, -180.908, 16508.679, -177.045, 16496.661, -213.49 },
		{ 30.8, 16520.041, -180.908, 16532.845, -144.364, 16521.53, -140.368, 16508.679, -177.045 },
		{ 30.8, 16532.845, -144.364, 16545.987, -107.431, 16534.663, -103.459, 16521.53, -140.368 },
		{ 30.8, 16545.987, -107.431, 16558.893, -70.109, 16547.508, -66.316, 16534.663, -103.459 },
		{ 30.8, 16558.893, -70.109, 16570.987, -32.4, 16559.494, -28.94, 16547.508, -66.316 },
		{ 30.8, 16570.987, -32.4, 16581.714, 5.69, 16570.085, 8.664, 16559.494, -28.94 },
		{ 30.8, 16581.714, 5.69, 16587.859, 32.392, 16576.089, 34.756, 16570.085, 8.664 },
		{ 30.8, 16592.543, 55.931, 16597.181, 83.553, 16585.278, 85.132, 16580.772, 58.294 },
		{ 30.8, 16597.181, 83.553, 16601.052, 123.174, 16589.067, 123.904, 16585.278, 85.132 },
		{ 30.8, 16601.052, 123.174, 16602, 162.135, 16590, 162.281, 16589.067, 123.904 },
		{ 30.8, 16602, 162.135, 16602, 174, 16590, 174, 16590, 162.281 },
		{ 30.8, 16554, 226, 16554, 237.262, 16542, 237.103, 16542, 226 },
		{ 30.8, 16554, 237.262, 16553.033, 273.809, 16541.05, 273.015, 16542, 237.103 },
		{ 30.8, 16553.033, 273.809, 16549.195, 309.928, 16537.31, 308.213, 16541.05, 273.015 },
		{ 30.8, 16549.195, 309.928, 16542.569, 346.193, 16530.834, 343.656, 16537.31, 308.213 },
		{ 30.8, 16542.569, 346.193, 16533.595, 382.052, 16522.03, 378.836, 16530.834, 343.656 },
		{ 30.8, 16533.595, 382.052, 16522.542, 418.151, 16511.135, 414.418, 16522.03, 378.836 },
		{ 30.8, 16522.542, 418.151, 16509.873, 454.497, 16498.589, 450.412, 16511.135, 414.418 },
		{ 30.8, 16509.873, 454.497, 16496.126, 491.094, 16484.911, 486.823, 16498.589, 450.412 },
		{ 30.8, 16496.126, 491.094, 16481.901, 527.939, 16470.694, 523.648, 16484.911, 486.823 },
		{ 30.8, 16481.901, 527.939, 16467.818, 565.032, 16456.556, 560.886, 16470.694, 523.648 },
		{ 30.8, 16467.818, 565.032, 16454.501, 602.374, 16443.128, 598.539, 16456.556, 560.886 },
		{ 30.8, 16454.501, 602.374, 16442.552, 639.962, 16431.028, 636.603, 16443.128, 598.539 },
		{ 30.8, 16442.552, 639.962, 16432.515, 677.786, 16420.823, 675.06, 16431.028, 636.603 },
		{ 30.8, 16432.515, 677.786, 16424.854, 715.819, 16413.006, 713.866, 16420.823, 675.06 },
		{ 30.8, 16424.854, 715.819, 16419.934, 754.016, 16407.973, 752.943, 16413.006, 713.866 },
		{ 30.8, 16419.934, 754.016, 16418.689, 778.5, 16406.673, 778.5, 16407.973, 752.943 },
		{ 30.8, 16418.373, 806.5, 16418.98, 828.851, 16406.996, 829.623, 16406.369, 806.5 },
		{ 30.8, 16418.98, 828.851, 16422.699, 865.328, 16410.803, 866.957, 16406.996, 829.623 },
		{ 30.8, 16422.699, 865.328, 16428.957, 901.667, 16417.192, 904.061, 16410.803, 866.957 },
		{ 30.8, 16428.957, 901.667, 16437.457, 937.823, 16425.844, 940.86, 16417.192, 904.061 },
		{ 30.8, 16437.457, 937.823, 16447.815, 973.77, 16436.346, 977.308, 16425.844, 940.86 },
		{ 30.8, 16447.815, 973.77, 16459.573, 1009.491, 16448.22, 1013.382, 16436.346, 977.308 },
		{ 30.8, 16459.573, 1009.491, 16472.225, 1044.984, 16460.944, 1049.077, 16448.22, 1013.382 },
		{ 30.8, 16472.225, 1044.984, 16485.241, 1080.25, 16473.978, 1084.392, 16460.944, 1049.077 },
		{ 30.8, 16485.241, 1080.25, 16498.079, 1115.29, 16486.779, 1119.329, 16473.978, 1084.392 },
		{ 30.8, 16498.079, 1115.29, 16510.214, 1150.102, 16498.826, 1153.888, 16486.779, 1119.329 },
		{ 30.8, 16510.214, 1150.102, 16521.159, 1184.689, 16509.643, 1188.071, 16498.826, 1153.888 },
		{ 30.8, 16521.159, 1184.689, 16530.483, 1219.059, 16518.818, 1221.893, 16509.643, 1188.071 },
		{ 30.8, 16530.483, 1219.059, 16537.832, 1253.241, 16526.023, 1255.402, 16518.818, 1221.893 },
		{ 30.8, 16537.832, 1253.241, 16542.764, 1285.845, 16530.839, 1287.241, 16526.023, 1255.402 },
		{ 30.8, 16542.764, 1285.845, 16545.473, 1318.391, 16533.481, 1318.985, 16530.839, 1287.241 },
		{ 30.8, 16545.473, 1318.391, 16546, 1351.394, 16534, 1351.49, 16533.481, 1318.985 },
		{ 30.8, 16546, 1351.394, 16546, 1367, 16534, 1367, 16534, 1351.49 },
		{ 30.8, 16602, 226, 16602, 237.897, 16590, 237.738, 16590, 226 },
		{ 30.8, 16602, 237.897, 16600.966, 276.985, 16588.983, 276.191, 16590, 237.738 },
		{ 30.8, 16600.966, 276.985, 16596.737, 316.787, 16584.851, 315.072, 16588.983, 276.191 },
		{ 30.8, 16596.737, 316.787, 16591.656, 344.594, 16579.926, 342.032, 16584.851, 315.072 },
		{ 30.8, 16586.58, 368.051, 16579.857, 394.914, 16568.291, 391.698, 16574.851, 365.489 },
		{ 30.8, 16579.857, 394.914, 16568.17, 433.082, 16556.763, 429.349, 16568.291, 391.698 },
		{ 30.8, 16568.17, 433.082, 16555.009, 470.838, 16543.725, 466.753, 16556.763, 429.349 },
		{ 30.8, 16555.009, 470.838, 16540.983, 508.177, 16529.769, 503.906, 16543.725, 466.753 },
		{ 30.8, 16540.983, 508.177, 16526.728, 545.102, 16515.521, 540.811, 16529.769, 503.906 },
		{ 30.8, 16526.728, 545.102, 16512.866, 581.614, 16501.604, 577.468, 16515.521, 540.811 },
		{ 30.8, 16512.866, 581.614, 16499.993, 617.711, 16488.62, 613.876, 16501.604, 577.468 },
		{ 30.8, 16499.993, 617.711, 16488.648, 653.397, 16477.124, 650.038, 16488.62, 613.876 },
		{ 30.8, 16488.648, 653.397, 16479.282, 688.69, 16467.591, 685.964, 16477.124, 650.038 },
		{ 30.8, 16479.282, 688.69, 16472.244, 723.634, 16460.396, 721.681, 16467.591, 685.964 },
		{ 30.8, 16472.244, 723.634, 16467.777, 758.307, 16455.816, 757.234, 16460.396, 721.681 },
		{ 30.8, 16467.777, 758.307, 16466.021, 792.855, 16454.012, 792.713, 16455.816, 757.234 },
		{ 30.8, 16466.021, 792.855, 16466.914, 825.761, 16454.93, 826.533, 16454.012, 792.713 },
		{ 30.8, 16466.914, 825.761, 16470.283, 858.813, 16458.387, 860.442, 16454.93, 826.533 },
		{ 30.8, 16470.283, 858.813, 16476.015, 892.093, 16464.25, 894.487, 16458.387, 860.442 },
		{ 30.8, 16476.015, 892.093, 16483.91, 925.678, 16472.297, 928.715, 16464.25, 894.487 },
		{ 30.8, 16483.91, 925.678, 16493.689, 959.616, 16482.221, 963.154, 16472.297, 928.715 },
		{ 30.8, 16493.689, 959.616, 16504.983, 993.926, 16493.63, 997.817, 16482.221, 963.154 },
		{ 30.8, 16504.983, 993.926, 16517.349, 1028.615, 16506.068, 1032.708, 16493.63, 997.817 },
		{ 30.8, 16517.349, 1028.615, 16530.291, 1063.684, 16519.029, 1067.826, 16506.068, 1032.708 },
		{ 30.8, 16530.291, 1063.684, 16543.28, 1099.132, 16531.979, 1103.172, 16519.029, 1067.826 },
		{ 30.8, 16543.28, 1099.132, 16555.768, 1134.958, 16544.38, 1138.744, 16531.979, 1103.172 },
		{ 30.8, 16555.768, 1134.958, 16567.224, 1171.159, 16555.708, 1174.541, 16544.38, 1138.744 },
		{ 30.8, 16567.224, 1171.159, 16577.143, 1207.723, 16565.478, 1210.557, 16555.708, 1174.541 },
		{ 30.8, 16577.143, 1207.723, 16582.543, 1232.84, 16570.735, 1235.009, 16565.478, 1210.557 },
		{ 30.8, 16586.864, 1256.448, 16590.465, 1280.259, 16578.54, 1281.655, 16575.055, 1258.617 },
		{ 30.8, 16590.465, 1280.259, 16593.441, 1316.015, 16581.449, 1316.609, 16578.54, 1281.655 },
		{ 30.8, 16593.441, 1316.015, 16594, 1351.01, 16582, 1351.106, 16581.449, 1316.609 },
		{ 30.8, 16594, 1351.01, 16594, 1367, 16582, 1367, 16582, 1351.106 },
		{ 60.8, 16910, -967, 16910, -951.317, 16898, -951.362, 16898, -967 },
		{ 60.8, 16910, -951.317, 16909.751, -917.916, 16897.752, -918.193, 16898, -951.362 },
		{ 60.8, 16909.751, -917.916, 16908.464, -884.733, 16896.48, -885.388, 16897.752, -918.193 },
		{ 60.8, 16908.464, -884.733, 16906.121, -851.54, 16894.163, -852.567, 16896.48, -885.388 },
		{ 60.8, 16906.121, -851.54, 16902.378, -814.556, 16890.455, -815.926, 16894.163, -852.567 },
		{ 60.8, 16902.378, -814.556, 16897.605, -777.486, 16885.72, -779.144, 16890.455, -815.926 },
		{ 60.8, 16897.605, -777.486, 16892.019, -740.297, 16880.165, -742.162, 16885.72, -779.144 },
		{ 60.8, 16892.019, -740.297, 16885.882, -702.975, 16874.047, -704.958, 16880.165, -742.162 },
		{ 60.8, 16885.882, -702.975, 16879.486, -665.512, 16867.655, -667.52, 16874.047, -704.958 },
		{ 60.8, 16879.486, -665.512, 16873.14, -627.907, 16861.298, -629.846, 16867.655, -667.52 },
		{ 60.8, 16873.14, -627.907, 16867.154, -590.163, 16855.286, -591.938, 16861.298, -629.846 },
		{ 60.8, 16867.154, -590.163, 16861.83, -552.287, 16849.926, -553.812, 16855.286, -591.938 },
		{ 60.8, 16861.83, -552.287, 16857.437, -514.294, 16845.495, -515.489, 16849.926, -553.812 },
		{ 60.8, 16857.437, -514.294, 16854.211, -476.204, 16842.236, -477.006, 16845.495, -515.489 },
		{ 60.8, 16854.211, -476.204, 16852.327, -438.044, 16840.33, -438.406, 16842.236, -477.006 },
		{ 60.8, 16852.327, -438.044, 16851.903, -399.845, 16839.902, -399.742, 16840.33, -438.406 },
		{ 60.8, 16851.903, -399.845, 16852.984, -361.645, 16840.995, -361.075, 16839.902, -399.742 },
		{ 60.8, 16852.984, -361.645, 16855.536, -323.476, 16843.577, -322.46, 16840.995, -361.075 },
		{ 60.8, 16855.536, -323.476, 16859.464, -285.372, 16847.546, -283.954, 16843.577, -322.46 },
		{ 60.8, 16859.464, -285.372, 16864.597, -247.361, 16852.726, -245.602, 16847.546, -283.954 },
		{ 60.8, 16864.597, -247.361, 16870.712, -209.465, 16858.883, -207.441, 16852.726, -245.602 },
		{ 60.8, 16870.712, -209.465, 16877.542, -171.698, 16865.745, -169.497, 16858.883, -207.441 },
		{ 60.8, 16877.542, -171.698, 16884.781, -134.072, 16873, -131.786, 16865.745, -169.497 },
		{ 60.8, 16884.781, -134.072, 16892.113, -96.591, 16880.33, -94.318, 16873, -131.786 },
		{ 60.8, 16892.113, -96.591, 16899.212, -59.256, 16887.409, -57.093, 16880.33, -94.318 },
		{ 60.8, 16899.212, -59.256, 16905.77, -22.062, 16893.93, -20.103, 16887.409, -57.093 },
		{ 60.8, 16905.77, -22.062, 16911.501, 15.002, 16899.616, 16.67, 16893.93, -20.103 },
		{ 60.8, 16911.501, 15.002, 16916.16, 51.949, 16904.229, 53.248, 16899.616, 16.67 },
		{ 60.8, 16916.16, 51.949, 16919.542, 88.803, 16907.571, 89.672, 16904.229, 53.248 },
		{ 60.8, 16919.542, 88.803, 16921.508, 125.6, 16909.513, 126, 16907.571, 89.672 },
		{ 60.8, 16921.508, 125.6, 16922, 162.62, 16910, 162.699, 16909.513, 126 },
		{ 60.8, 16922, 162.62, 16922, 174, 16910, 174, 16910, 162.699 },
		{ 60.8, 16958, -967, 16958, -951.138, 16946, -951.183, 16946, -967 },
		{ 60.8, 16958, -951.138, 16957.744, -916.807, 16945.745, -917.084, 16946, -951.183 },
		{ 60.8, 16957.744, -916.807, 16956.398, -882.112, 16944.415, -882.767, 16945.745, -917.084 },
		{ 60.8, 16956.398, -882.112, 16954.796, -859.409, 16942.838, -860.434, 16944.415, -882.767 },
		{ 60.8, 16952.742, -835.497, 16950.068, -809.074, 16938.146, -810.444, 16940.785, -836.522 },
		{ 60.8, 16950.068, -809.074, 16945.148, -770.856, 16933.262, -772.514, 16938.146, -810.444 },
		{ 60.8, 16945.148, -770.856, 16939.437, -732.838, 16927.583, -734.703, 16933.262, -772.514 },
		{ 60.8, 16939.437, -732.838, 16933.222, -695.042, 16921.387, -697.025, 16927.583, -734.703 },
		{ 60.8, 16933.222, -695.042, 16926.809, -657.48, 16914.979, -659.488, 16921.387, -697.025 },
		{ 60.8, 16926.809, -657.48, 16920.511, -620.154, 16908.668, -622.093, 16914.979, -659.488 },
		{ 60.8, 16920.511, -620.154, 16914.628, -583.062, 16902.76, -584.837, 16908.668, -622.093 },
		{ 60.8, 16914.628, -583.062, 16909.445, -546.188, 16897.541, -547.713, 16902.76, -584.837 },
		{ 60.8, 16909.445, -546.188, 16905.204, -509.511, 16893.262, -510.706, 16897.541, -547.713 },
		{ 60.8, 16905.204, -509.511, 16902.111, -472.994, 16890.136, -473.796, 16893.262, -510.706 },
		{ 60.8, 16902.111, -472.994, 16900.314, -436.594, 16888.317, -436.956, 16890.136, -473.796 },
		{ 60.8, 16900.314, -436.594, 16899.911, -400.258, 16887.909, -400.155, 16888.317, -436.956 },
		{ 60.8, 16899.911, -400.258, 16900.938, -363.925, 16888.95, -363.355, 16887.909, -400.155 },
		{ 60.8, 16900.938, -363.925, 16903.372, -327.54, 16891.413, -326.524, 16888.95, -363.355 },
		{ 60.8, 16903.372, -327.54, 16907.133, -291.046, 16895.216, -289.628, 16891.413, -326.524 },
		{ 60.8, 16907.133, -291.046, 16912.083, -254.398, 16900.211, -252.639, 16895.216, -289.628 },
		{ 60.8, 16912.083, -254.398, 16918.027, -217.559, 16906.198, -215.535, 16900.211, -252.639 },
		{ 60.8, 16918.027, -217.559, 16924.728, -180.503, 16912.931, -178.302, 16906.198, -215.535 },
		{ 60.8, 16924.728, -180.503, 16931.902, -143.214, 16920.122, -140.928, 16912.931, -178.302 },
		{ 60.8, 16931.902, -143.214, 16939.244, -105.682, 16927.461, -103.409, 16920.122, -140.928 },
		{ 60.8, 16939.244, -105.682, 16946.427, -67.907, 16934.624, -65.744, 16927.461, -103.409 },
		{ 60.8, 16946.427, -67.907, 16953.129, -29.897, 16941.289, -27.938, 16934.624, -65.744 },
		{ 60.8, 16953.129, -29.897, 16959.04, 8.33, 16947.155, 9.998, 16941.289, -27.938 },
		{ 60.8, 16959.04, 8.33, 16962.38, 34.819, 16950.45, 36.129, 16947.155, 9.998 },
		{ 60.8, 16964.979, 58.678, 16967.425, 85.328, 16955.454, 86.197, 16953.049, 59.987 },
		{ 60.8, 16967.425, 85.328, 16969.491, 124, 16957.496, 124.4, 16955.454, 86.197 },
		{ 60.8, 16969.491, 124, 16970, 162.301, 16958, 162.38, 16957.496, 124.4 },
		{ 60.8, 16970, 162.301, 16970, 174, 16958, 174, 16958, 162.38 },
		{ 60.8, 16922, 226, 16922, 237.332, 16910, 237.22, 16910, 226 },
		{ 60.8, 16922, 237.332, 16921.311, 274.157, 16909.32, 273.595, 16910, 237.22 },
		{ 60.8, 16921.311, 274.157, 16918.569, 310.673, 16906.627, 309.454, 16909.32, 273.595 },
		{ 60.8, 16918.569, 310.673, 16913.845, 347.276, 16901.98, 345.46, 16906.627, 309.454 },
		{ 60.8, 16913.845, 347.276, 16907.333, 384.017, 16895.557, 381.695, 16901.98, 345.46 },
		{ 60.8, 16907.333, 384.017, 16899.313, 420.925, 16887.623, 418.209, 16895.557, 381.695 },
		{ 60.8, 16899.313, 420.925, 16890.131, 458.018, 16878.508, 455.03, 16887.623, 418.209 },
		{ 60.8, 16890.131, 458.018, 16880.187, 495.305, 16868.603, 492.175, 16878.508, 455.03 },
		{ 60.8, 16880.187, 495.305, 16869.928, 532.79, 16858.346, 529.651, 16868.603, 492.175 },
		{ 60.8, 16869.928, 532.79, 16859.811, 570.472, 16848.196, 567.454, 16858.346, 529.651 },
		{ 60.8, 16859.811, 570.472, 16850.293, 608.347, 16838.615, 605.579, 16848.196, 567.454 },
		{ 60.8, 16850.293, 608.347, 16841.807, 646.405, 16830.046, 644.009, 16838.615, 605.579 },
		{ 60.8, 16841.807, 646.405, 16834.745, 684.629, 16822.896, 682.715, 16830.046, 644.009 },
		{ 60.8, 16834.745, 684.629, 16829.433, 722.99, 16817.504, 721.65, 16822.896, 682.715 },
		{ 60.8, 16829.433, 722.99, 16826.114, 761.449, 16814.129, 760.749, 16817.504, 721.65 },
		{ 60.8, 16826.114, 761.449, 16824.932, 799.957, 16812.928, 799.928, 16814.129, 760.749 },
		{ 60.8, 16824.932, 799.957, 16825.929, 838.458, 16813.941, 839.096, 16812.928, 799.928 },
		{ 60.8, 16825.929, 838.458, 16829.032, 876.898, 16817.095, 878.163, 16813.941, 839.096 },
		{ 60.8, 16829.032, 876.898, 16834.067, 915.229, 16822.203, 917.048, 16817.095, 878.163 },
		{ 60.8, 16834.067, 915.229, 16840.767, 953.414, 16828.984, 955.691, 16822.203, 917.048 },
		{ 60.8, 16840.767, 953.414, 16848.788, 991.429, 16837.077, 994.049, 16828.984, 955.691 },
		{ 60.8, 16848.788, 991.429, 16857.731, 1029.257, 16846.071, 1032.095, 16837.077, 994.049 },
		{ 60.8, 16857.731, 1029.257, 16867.155, 1066.89, 16855.517, 1069.817, 16846.071, 1032.095 },
		{ 60.8, 16867.155, 1066.89, 16876.61, 1104.327, 16864.961, 1107.212, 16855.517, 1069.817 },
		{ 60.8, 16876.61, 1104.327, 16885.651, 1141.57, 16873.961, 1144.283, 16864.961, 1107.212 },
		{ 60.8, 16885.651, 1141.57, 16893.857, 1178.624, 16882.101, 1181.04, 16873.961, 1144.283 },
		{ 60.8, 16893.857, 1178.624, 16900.853, 1215.505, 16889.019, 1217.509, 16882.101, 1181.04 },
		{ 60.8, 16900.853, 1215.505, 16906.331, 1252.258, 16894.423, 1253.764, 16889.019, 1217.509 },
		{ 60.8, 16906.331, 1252.258, 16909.754, 1285.195, 16897.79, 1286.158, 16894.423, 1253.764 },
		{ 60.8, 16909.754, 1285.195, 16911.636, 1318.113, 16899.64, 1318.521, 16897.79, 1286.158 },
		{ 60.8, 16911.636, 1318.113, 16912, 1351.348, 16900, 1351.414, 16899.64, 1318.521 },
		{ 60.8, 16912, 1351.348, 16912, 1367, 16900, 1367, 16900, 1351.414 },
		{ 60.8, 16970, 226, 16970, 237.78, 16958, 237.668, 16958, 226 },
		{ 60.8, 16970, 237.78, 16969.278, 276.405, 16957.286, 275.843, 16958, 237.668 },
		{ 60.8, 16969.278, 276.405, 16966.338, 315.546, 16954.396, 314.327, 16957.286, 275.843 },
		{ 60.8, 16966.338, 315.546, 16962.837, 342.673, 16950.974, 340.842, 16954.396, 314.327 },
		{ 60.8, 16959.204, 366.396, 16954.435, 393.305, 16942.659, 390.983, 16947.342, 364.565 },
		{ 60.8, 16954.435, 393.305, 16946.072, 431.791, 16934.382, 429.075, 16942.659, 390.983 },
		{ 60.8, 16946.072, 431.791, 16936.621, 469.97, 16924.998, 466.982, 16934.382, 429.075 },
		{ 60.8, 16936.621, 469.97, 16926.526, 507.825, 16914.941, 504.695, 16924.998, 466.982 },
		{ 60.8, 16926.526, 507.825, 16916.256, 545.349, 16904.674, 542.21, 16914.941, 504.695 },
		{ 60.8, 16916.256, 545.349, 16906.269, 582.546, 16894.654, 579.528, 16904.674, 542.21 },
		{ 60.8, 16906.269, 582.546, 16897.002, 619.421, 16885.325, 616.653, 16894.654, 579.528 },
		{ 60.8, 16897.002, 619.421, 16888.848, 655.991, 16877.088, 653.595, 16885.325, 616.653 },
		{ 60.8, 16888.848, 655.991, 16882.143, 692.285, 16870.294, 690.371, 16877.088, 653.595 },
		{ 60.8, 16882.143, 692.285, 16877.149, 728.35, 16865.22, 727.01, 16870.294, 690.371 },
		{ 60.8, 16877.149, 728.35, 16874.05, 764.251, 16862.066, 763.551, 16865.22, 727.01 },
		{ 60.8, 16874.05, 764.251, 16872.951, 800.072, 16860.947, 800.043, 16862.066, 763.551 },
		{ 60.8, 16872.951, 800.072, 16873.879, 835.904, 16861.891, 836.542, 16860.947, 800.043 },
		{ 60.8, 16873.879, 835.904, 16876.78, 871.837, 16864.843, 873.102, 16861.891, 836.542 },
		{ 60.8, 16876.78, 871.837, 16881.524, 907.952, 16869.659, 909.771, 16864.843, 873.102 },
		{ 60.8, 16881.524, 907.952, 16887.903, 944.309, 16876.119, 946.586, 16869.659, 909.771 },
		{ 60.8, 16887.903, 944.309, 16895.634, 980.951, 16883.923, 983.571, 16876.119, 946.586 },
		{ 60.8, 16895.634, 980.951, 16904.37, 1017.905, 16892.71, 1020.743, 16883.923, 983.571 },
		{ 60.8, 16904.37, 1017.905, 16913.705, 1055.183, 16902.068, 1058.11, 16892.71, 1020.743 },
		{ 60.8, 16913.705, 1055.183, 16923.203, 1092.788, 16911.554, 1095.673, 16902.068, 1058.11 },
		{ 60.8, 16923.203, 1092.788, 16932.41, 1130.717, 16920.72, 1133.43, 16911.554, 1095.673 },
		{ 60.8, 16932.41, 1130.717, 16940.879, 1168.96, 16929.124, 1171.376, 16920.72, 1133.43 },
		{ 60.8, 16940.879, 1168.96, 16948.188, 1207.491, 16936.354, 1209.495, 16929.124, 1171.376 },
		{ 60.8, 16948.188, 1207.491, 16952.195, 1234.371, 16940.287, 1235.874, 16936.354, 1209.495 },
		{ 60.8, 16955.205, 1258.182, 16957.612, 1281.342, 16945.648, 1282.305, 16943.297, 1259.684 },
		{ 60.8, 16957.612, 1281.342, 16959.621, 1316.479, 16947.625, 1316.887, 16945.648, 1282.305 },
		{ 60.8, 16959.621, 1316.479, 16960, 1351.086, 16948, 1351.152, 16947.625, 1316.887 },
		{ 60.8, 16960, 1351.086, 16960, 1367, 16948, 1367, 16948, 1351.152 },
		{ 30.8, 16578, -1003, 16578, -1019.5, 16590, -1019.5, 16590, -1003 },
		{ 30.8, 16578, -1019.5, 16578, -1054, 16590, -1054, 16590, -1019.5 },
		{ 30.8, 16578, -1054, 16578, -1088.5, 16590, -1088.5, 16590, -1054 },
		{ 30.8, 16578, -1088.5, 16578, -1123, 16590, -1123, 16590, -1088.5 },
		{ 30.8, 16578, -1123, 16578, -1157.5, 16590, -1157.5, 16590, -1123 },
		{ 30.8, 16578, -1157.5, 16578, -1192, 16590, -1192, 16590, -1157.5 },
		{ 30.8, 16578, -1192, 16578, -1226.5, 16590, -1226.5, 16590, -1192 },
		{ 30.8, 16578, -1226.5, 16578, -1261, 16590, -1261, 16590, -1226.5 },
		{ 30.8, 16578, -1261, 16578, -1295.5, 16590, -1295.5, 16590, -1261 },
		{ 30.8, 16578, -1295.5, 16578, -1330, 16590, -1330, 16590, -1295.5 },
		{ 30.8, 16530, -1003, 16530, -1019.5, 16542, -1019.5, 16542, -1003 },
		{ 30.8, 16530, -1019.5, 16530, -1054, 16542, -1054, 16542, -1019.5 },
		{ 30.8, 16530, -1054, 16530, -1088.5, 16542, -1088.5, 16542, -1054 },
		{ 30.8, 16530, -1088.5, 16530, -1123, 16542, -1123, 16542, -1088.5 },
		{ 30.8, 16530, -1123, 16530, -1157.5, 16542, -1157.5, 16542, -1123 },
		{ 30.8, 16530, -1157.5, 16530, -1192, 16542, -1192, 16542, -1157.5 },
		{ 30.8, 16530, -1192, 16530, -1226.5, 16542, -1226.5, 16542, -1192 },
		{ 30.8, 16530, -1226.5, 16530, -1261, 16542, -1261, 16542, -1226.5 },
		{ 30.8, 16530, -1261, 16530, -1295.5, 16542, -1295.5, 16542, -1261 },
		{ 30.8, 16530, -1295.5, 16530, -1330, 16542, -1330, 16542, -1295.5 },
		{ 60.8, 16844, -1330, 16844, -1295.071, 16832, -1294.785, 16832, -1330 },
		{ 60.8, 16844, -1295.071, 16845.733, -1258.723, 16833.791, -1257.205, 16832, -1294.785 },
		{ 60.8, 16845.733, -1258.723, 16853.399, -1221.895, 16841.781, -1218.824, 16833.791, -1257.205 },
		{ 60.8, 16853.399, -1221.895, 16864.939, -1186.05, 16853.61, -1182.084, 16841.781, -1218.824 },
		{ 60.8, 16864.939, -1186.05, 16878.167, -1151.125, 16866.945, -1146.874, 16853.61, -1182.084 },
		{ 60.8, 16878.167, -1151.125, 16891.072, -1117.05, 16879.742, -1113.084, 16866.945, -1146.874 },
		{ 60.8, 16891.072, -1117.05, 16901.747, -1083.895, 16890.128, -1080.824, 16879.742, -1113.084 },
		{ 60.8, 16901.747, -1083.895, 16908.444, -1051.723, 16896.502, -1050.205, 16890.128, -1080.824 },
		{ 60.8, 16908.444, -1051.723, 16910, -1019.071, 16898, -1018.785, 16896.502, -1050.205 },
		{ 60.8, 16910, -1019.071, 16910, -1003, 16898, -1003, 16898, -1018.785 },
		{ 60.8, 16892, -1330, 16892, -1296.215, 16880, -1295.929, 16880, -1330 },
		{ 60.8, 16892, -1296.215, 16893.498, -1264.795, 16881.556, -1263.277, 16880, -1295.929 },
		{ 60.8, 16893.498, -1264.795, 16899.872, -1234.176, 16888.253, -1231.105, 16881.556, -1263.277 },
		{ 60.8, 16899.872, -1234.176, 16910.258, -1201.916, 16898.928, -1197.95, 16888.253, -1231.105 },
		{ 60.8, 16910.258, -1201.916, 16923.055, -1168.126, 16911.833, -1163.875, 16898.928, -1197.95 },
		{ 60.8, 16923.055, -1168.126, 16936.39, -1132.916, 16925.061, -1128.95, 16911.833, -1163.875 },
		{ 60.8, 16936.39, -1132.916, 16948.219, -1096.176, 16936.601, -1093.105, 16925.061, -1128.95 },
		{ 60.8, 16948.219, -1096.176, 16956.209, -1057.795, 16944.267, -1056.277, 16936.601, -1093.105 },
		{ 60.8, 16956.209, -1057.795, 16958, -1020.215, 16946, -1019.929, 16944.267, -1056.277 },
		{ 60.8, 16958, -1020.215, 16958, -1003, 16946, -1003, 16946, -1019.929 },
		{ 30.8, 16546, 1403, 16546, 1421.429, 16534, 1421.429, 16534, 1403 },
		{ 30.8, 16546, 1421.429, 16546, 1457.857, 16534, 1457.857, 16534, 1421.429 },
		{ 30.8, 16546, 1457.857, 16546, 1494.286, 16534, 1494.286, 16534, 1457.857 },
		{ 30.8, 16546, 1494.286, 16546, 1530.714, 16534, 1530.714, 16534, 1494.286 },
		{ 30.8, 16546, 1530.714, 16546, 1567.143, 16534, 1567.143, 16534, 1530.714 },
		{ 30.8, 16546, 1567.143, 16546, 1603.571, 16534, 1603.571, 16534, 1567.143 },
		{ 30.8, 16546, 1603.571, 16546, 1640, 16534, 1640, 16534, 1603.571 },
		{ 30.8, 16594, 1403, 16594, 1421.429, 16582, 1421.429, 16582, 1403 },
		{ 30.8, 16594, 1421.429, 16594, 1457.857, 16582, 1457.857, 16582, 1421.429 },
		{ 30.8, 16594, 1457.857, 16594, 1494.286, 16582, 1494.286, 16582, 1457.857 },
		{ 30.8, 16594, 1494.286, 16594, 1530.714, 16582, 1530.714, 16582, 1494.286 },
		{ 30.8, 16594, 1530.714, 16594, 1567.143, 16582, 1567.143, 16582, 1530.714 },
		{ 30.8, 16594, 1567.143, 16594, 1603.571, 16582, 1603.571, 16582, 1567.143 },
		{ 30.8, 16594, 1603.571, 16594, 1640, 16582, 1640, 16582, 1603.571 },
		{ 60.8, 16876, 1640, 16876, 1604.914, 16888, 1605.809, 16888, 1640 },
		{ 60.8, 16876, 1604.914, 16880.824, 1572.756, 16892.397, 1576.498, 16888, 1605.809 },
		{ 60.8, 16880.824, 1572.756, 16897.871, 1539.736, 16908.271, 1545.75, 16892.397, 1576.498 },
		{ 60.8, 16897.871, 1539.736, 16921.328, 1503.308, 16931.728, 1509.322, 16908.271, 1545.75 },
		{ 60.8, 16921.328, 1503.308, 16941.895, 1463.47, 16953.467, 1467.212, 16931.728, 1509.322 },
		{ 60.8, 16941.895, 1463.47, 16948, 1422.772, 16960, 1423.667, 16953.467, 1467.212 },
		{ 60.8, 16948, 1422.772, 16948, 1403, 16960, 1403, 16960, 1423.667 },
		{ 60.8, 16828, 1640, 16828, 1601.333, 16840, 1602.228, 16840, 1640 },
		{ 60.8, 16828, 1601.333, 16834.533, 1557.788, 16846.105, 1561.53, 16840, 1602.228 },
		{ 60.8, 16834.533, 1557.788, 16856.272, 1515.678, 16866.672, 1521.692, 16846.105, 1561.53 },
		{ 60.8, 16856.272, 1515.678, 16879.729, 1479.25, 16890.129, 1485.264, 16866.672, 1521.692 },
		{ 60.8, 16879.729, 1479.25, 16895.603, 1448.502, 16907.176, 1452.244, 16890.129, 1485.264 },
		{ 60.8, 16895.603, 1448.502, 16900, 1419.191, 16912, 1420.086, 16907.176, 1452.244 },
		{ 60.8, 16900, 1419.191, 16900, 1403, 16912, 1403, 16912, 1420.086 },
		{ 0.8, 16099.712, -410.5, 16087.748, -410.5, 16088.914, -422.5, 16099.72, -422.5 },
		{ 0.8, 16087.748, -410.5, 16063.892, -415.178, 16067.954, -426.61, 16088.914, -422.5 },
		{ 0.8, 16063.892, -415.178, 16039.459, -428.183, 16046.032, -438.278, 16067.954, -426.61 },
		{ 0.8, 16039.459, -428.183, 16013.189, -448.79, 16021.049, -457.876, 16046.032, -438.278 },
		{ 0.8, 16013.189, -448.79, 15985.89, -474.791, 15994.35, -483.306, 16021.049, -457.876 },
		{ 0.8, 15985.89, -474.791, 15957.954, -503.748, 15966.59, -512.079, 15994.35, -483.306 },
		{ 0.8, 15957.954, -503.748, 15929.49, -533.251, 15937.95, -541.766, 15966.59, -512.079 },
		{ 0.8, 15929.49, -533.251, 15900.389, -560.97, 15908.248, -570.056, 15937.95, -541.766 },
		{ 0.8, 15900.389, -560.97, 15870.26, -584.603, 15876.833, -594.698, 15908.248, -570.056 },
		{ 0.8, 15870.26, -584.603, 15838.293, -601.618, 15842.355, -613.05, 15876.833, -594.698 },
		{ 0.8, 15838.293, -601.618, 15805.748, -608, 15806.914, -620, 15842.355, -613.05 },
		{ 0.8, 15805.748, -608, 15790, -608, 15790, -620, 15806.914, -620 },
		{ 0.8, 16099.68, -362.5, 16083.086, -362.5, 16084.252, -374.5, 16099.688, -374.5 },
		{ 0.8, 16083.086, -362.5, 16047.645, -369.45, 16051.707, -380.882, 16084.252, -374.5 },
		{ 0.8, 16047.645, -369.45, 16013.167, -387.802, 16019.74, -397.897, 16051.707, -380.882 },
		{ 0.8, 16013.167, -387.802, 15981.752, -412.444, 15989.611, -421.53, 16019.74, -397.897 },
		{ 0.8, 15981.752, -412.444, 15952.05, -440.734, 15960.51, -449.249, 15989.611, -421.53 },
		{ 0.8, 15952.05, -440.734, 15923.41, -470.421, 15932.046, -478.752, 15960.51, -449.249 },
		{ 0.8, 15923.41, -470.421, 15895.65, -499.194, 15904.11, -507.709, 15932.046, -478.752 },
		{ 0.8, 15895.65, -499.194, 15868.951, -524.624, 15876.811, -533.71, 15904.11, -507.709 },
		{ 0.8, 15868.951, -524.624, 15843.968, -544.222, 15850.541, -554.317, 15876.811, -533.71 },
		{ 0.8, 15843.968, -544.222, 15822.046, -555.89, 15826.108, -567.322, 15850.541, -554.317 },
		{ 0.8, 15822.046, -555.89, 15801.086, -560, 15802.252, -572, 15826.108, -567.322 },
		{ 0.8, 15801.086, -560, 15790, -560, 15790, -572, 15802.252, -572 },
		{ 0.8, 16125.565, -161.789, 16114.223, -159.548, 16113.311, -171.599, 16123.254, -173.564 },
		{ 0.8, 16114.223, -159.548, 16088.742, -160.669, 16089.726, -172.638, 16113.311, -171.599 },
		{ 0.8, 16088.742, -160.669, 16061.617, -163.942, 16063.402, -175.814, 16089.726, -172.638 },
		{ 0.8, 16061.617, -163.942, 16034.17, -168.892, 16036.541, -180.658, 16063.402, -175.814 },
		{ 0.8, 16034.17, -168.892, 16006.415, -175.078, 16009.167, -186.759, 16036.541, -180.658 },
		{ 0.8, 16006.415, -175.078, 15978.369, -182.046, 15981.31, -193.681, 16009.167, -186.759 },
		{ 0.8, 15978.369, -182.046, 15950.043, -189.326, 15952.984, -200.961, 15981.31, -193.681 },
		{ 0.8, 15950.043, -189.326, 15921.435, -196.434, 15924.187, -208.115, 15952.984, -200.961 },
		{ 0.8, 15921.435, -196.434, 15892.537, -202.876, 15894.908, -214.642, 15924.187, -208.115 },
		{ 0.8, 15892.537, -202.876, 15863.331, -208.142, 15865.116, -220.014, 15894.908, -214.642 },
		{ 0.8, 15863.331, -208.142, 15833.803, -211.705, 15834.787, -223.674, 15865.116, -220.014 },
		{ 0.8, 15833.803, -211.705, 15804.396, -213, 15804.66, -225, 15834.787, -223.674 },
		{ 0.8, 15804.396, -213, 15790, -213, 15790, -225, 15804.66, -225 },
		{ 0.8, 16134.812, -114.688, 16117.872, -111.341, 16116.96, -123.392, 16132.5, -126.463 },
		{ 0.8, 16117.872, -111.341, 16084.805, -112.796, 16085.789, -124.765, 16116.96, -123.392 },
		{ 0.8, 16084.805, -112.796, 16054.477, -116.456, 16056.262, -128.328, 16085.789, -124.765 },
		{ 0.8, 16054.477, -116.456, 16024.685, -121.828, 16027.057, -133.594, 16056.262, -128.328 },
		{ 0.8, 16024.685, -121.828, 15995.405, -128.355, 15998.157, -140.036, 16027.057, -133.594 },
		{ 0.8, 15995.405, -128.355, 15966.608, -135.509, 15969.549, -147.144, 15998.157, -140.036 },
		{ 0.8, 15966.608, -135.509, 15938.282, -142.789, 15941.222, -154.424, 15969.549, -147.144 },
		{ 0.8, 15938.282, -142.789, 15910.424, -149.711, 15913.177, -161.392, 15941.222, -154.424 },
		{ 0.8, 15910.424, -149.711, 15883.053, -155.812, 15885.424, -167.578, 15913.177, -161.392 },
		{ 0.8, 15883.053, -155.812, 15856.191, -160.656, 15857.976, -172.528, 15885.424, -167.578 },
		{ 0.8, 15856.191, -160.656, 15829.867, -163.832, 15830.851, -175.801, 15857.976, -172.528 },
		{ 0.8, 15829.867, -163.832, 15803.34, -165, 15803.604, -177, 15830.851, -175.801 },
		{ 0.8, 15803.34, -165, 15790, -165, 15790, -177, 15803.604, -177 },
		{ 0.8, 16069.726, 774.5, 16058.146, 774.5, 16059.577, 762.5, 16069.744, 762.5 },
		{ 0.8, 16058.146, 774.5, 16035.216, 768.953, 16040.026, 757.771, 16059.577, 762.5 },
		{ 0.8, 16035.216, 768.953, 16011.143, 753.348, 16018.572, 743.863, 16040.026, 757.771 },
		{ 0.8, 16011.143, 753.348, 15984.876, 728.695, 15993.46, 720.294, 16018.572, 743.863 },
		{ 0.8, 15984.876, 728.695, 15957.54, 698.278, 15966.566, 690.369, 15993.46, 720.294 },
		{ 0.8, 15957.54, 698.278, 15929.54, 665.496, 15938.566, 657.587, 15966.566, 690.369 },
		{ 0.8, 15929.54, 665.496, 15900.876, 633.603, 15909.46, 625.202, 15938.566, 657.587 },
		{ 0.8, 15900.876, 633.603, 15871.143, 605.698, 15878.572, 596.213, 15909.46, 625.202 },
		{ 0.8, 15871.143, 605.698, 15839.216, 584.999, 15844.026, 573.817, 15878.572, 596.213 },
		{ 0.8, 15839.216, 584.999, 15806.146, 577, 15807.577, 565, 15844.026, 573.817 },
		{ 0.8, 15806.146, 577, 15790, 577, 15790, 565, 15807.577, 565 },
		{ 0.8, 16069.656, 822.5, 16052.423, 822.5, 16053.854, 810.5, 16069.674, 810.5 },
		{ 0.8, 16052.423, 822.5, 16015.974, 813.683, 16020.784, 802.501, 16053.854, 810.5 },
		{ 0.8, 16015.974, 813.683, 15981.428, 791.287, 15988.857, 781.802, 16020.784, 802.501 },
		{ 0.8, 15981.428, 791.287, 15950.54, 762.298, 15959.124, 753.897, 15988.857, 781.802 },
		{ 0.8, 15950.54, 762.298, 15921.434, 729.913, 15930.46, 722.004, 15959.124, 753.897 },
		{ 0.8, 15921.434, 729.913, 15893.434, 697.131, 15902.46, 689.222, 15930.46, 722.004 },
		{ 0.8, 15893.434, 697.131, 15866.54, 667.206, 15875.124, 658.805, 15902.46, 689.222 },
		{ 0.8, 15866.54, 667.206, 15841.428, 643.637, 15848.857, 634.152, 15875.124, 658.805 },
		{ 0.8, 15841.428, 643.637, 15819.974, 629.729, 15824.784, 618.547, 15848.857, 634.152 },
		{ 0.8, 15819.974, 629.729, 15800.423, 625, 15801.854, 613, 15824.784, 618.547 },
		{ 0.8, 15800.423, 625, 15790, 625, 15790, 613, 15801.854, 613 },
		{ 0.8, 16114.149, 1051.04, 16103.999, 1053.95, 16102.724, 1041.832, 16110.862, 1039.499 },
		{ 0.8, 16103.999, 1053.95, 16080.788, 1052.332, 16082.337, 1040.411, 16102.724, 1041.832 },
		{ 0.8, 16080.788, 1052.332, 16055.186, 1047.44, 16057.965, 1035.754, 16082.337, 1040.411 },
		{ 0.8, 16055.186, 1047.44, 16029.044, 1039.976, 16032.691, 1028.538, 16057.965, 1035.754 },
		{ 0.8, 16029.044, 1039.976, 16002.417, 1030.579, 16006.612, 1019.334, 16032.691, 1028.538 },
		{ 0.8, 16002.417, 1030.579, 15975.366, 1019.936, 15979.825, 1008.795, 16006.612, 1019.334 },
		{ 0.8, 15975.366, 1019.936, 15947.92, 1008.767, 15952.378, 997.626, 15979.825, 1008.795 },
		{ 0.8, 15947.92, 1008.767, 15920.078, 997.814, 15924.273, 986.569, 15952.378, 997.626 },
		{ 0.8, 15920.078, 997.814, 15891.81, 987.837, 15895.458, 976.399, 15924.273, 986.569 },
		{ 0.8, 15891.81, 987.837, 15863.061, 979.629, 15865.84, 967.943, 15895.458, 976.399 },
		{ 0.8, 15863.061, 979.629, 15833.77, 974.031, 15835.319, 962.11, 15865.84, 967.943 },
		{ 0.8, 15833.77, 974.031, 15804.627, 972, 15805.044, 960, 15835.319, 962.11 },
		{ 0.8, 15804.627, 972, 15790, 972, 15790, 960, 15805.044, 960 },
		{ 0.8, 16127.299, 1097.203, 16109.098, 1102.422, 16107.823, 1090.304, 16124.012, 1085.662 },
		{ 0.8, 16109.098, 1102.422, 16074.593, 1100.017, 16076.142, 1088.096, 16107.823, 1090.304 },
		{ 0.8, 16074.593, 1100.017, 16044.07, 1094.184, 16046.849, 1082.498, 16076.142, 1088.096 },
		{ 0.8, 16044.07, 1094.184, 16014.453, 1085.728, 16018.101, 1074.29, 16046.849, 1082.498 },
		{ 0.8, 16014.453, 1085.728, 15985.638, 1075.558, 15989.833, 1064.313, 16018.101, 1074.29 },
		{ 0.8, 15985.638, 1075.558, 15957.533, 1064.501, 15961.991, 1053.36, 15989.833, 1064.313 },
		{ 0.8, 15957.533, 1064.501, 15930.087, 1053.332, 15934.545, 1042.191, 15961.991, 1053.36 },
		{ 0.8, 15930.087, 1053.332, 15903.299, 1042.793, 15907.494, 1031.548, 15934.545, 1042.191 },
		{ 0.8, 15903.299, 1042.793, 15877.22, 1033.589, 15880.868, 1022.151, 15907.494, 1031.548 },
		{ 0.8, 15877.22, 1033.589, 15851.945, 1026.373, 15854.724, 1014.687, 15880.868, 1022.151 },
		{ 0.8, 15851.945, 1026.373, 15827.574, 1021.716, 15829.123, 1009.795, 15854.724, 1014.687 },
		{ 0.8, 15827.574, 1021.716, 15802.956, 1020, 15803.373, 1008, 15829.123, 1009.795 },
		{ 0.8, 15802.956, 1020, 15790, 1020, 15790, 1008, 15803.373, 1008 },
		{ 90.8, 17282, -967, 17282, -825, 17270, -825, 17270, -967 },
		{ 90.8, 17282, -825, 17282, 174, 17270, 174, 17270, -825 },
		{ 90.8, 17282, 226, 17282, 1367, 17270, 1367, 17270, 226 },
	}
	ZE.walls = {
		{ 1, 16470, -1294, 16470, -1280, 30.8, -2.4, 16 },
		{ 1, 16470, -1280, 16470, -1216, 30.8, -2.4, 16 },
		{ 1, 16470, -1216, 16470, -1152, 30.8, -2.4, 16 },
		{ 1, 16470, -1152, 16470, -1133, 30.8, -2.4, 16 },
		{ 1, 16459.872, -837, 16459.17, -832, 30.8, -2.4, 16 },
		{ 1, 16459.17, -832, 16443.87, -768, 30.8, -2.4, 16 },
		{ 1, 16443.87, -768, 16424.327, -704, 30.8, -2.4, 16 },
		{ 1, 16424.327, -704, 16403.205, -640, 30.8, -2.4, 16 },
		{ 1, 16403.205, -640, 16383.395, -576, 30.8, -2.4, 16 },
		{ 1, 16383.395, -576, 16367.628, -512, 30.8, -2.4, 16 },
		{ 1, 16367.628, -512, 16364.132, -488.5, 30.8, -2.4, 16 },
		{ 1, 16434.665, -77.184, 16439.293, -64, 30.8, -2.4, 16 },
		{ 1, 16439.293, -64, 16459.139, 0, 30.8, -2.4, 16 },
		{ 1, 16459.139, 0, 16471.027, 52, 30.8, -2.4, 16 },
		{ 1, 16469.692, 348, 16461.743, 384, 30.8, -2.4, 16 },
		{ 1, 16461.743, 384, 16441.341, 448, 30.8, -2.4, 16 },
		{ 1, 16441.341, 448, 16430.406, 477.184, 30.8, -2.4, 16 },
		{ 1, 16355.134, 888.5, 16356.18, 896, 30.8, -2.4, 16 },
		{ 1, 16356.18, 896, 16372.43, 960, 30.8, -2.4, 16 },
		{ 1, 16372.43, 960, 16393.77, 1024, 30.8, -2.4, 16 },
		{ 1, 16393.77, 1024, 16417.292, 1088, 30.8, -2.4, 16 },
		{ 1, 16417.292, 1088, 16439.806, 1152, 30.8, -2.4, 16 },
		{ 1, 16439.806, 1152, 16458.271, 1216, 30.8, -2.4, 16 },
		{ 1, 16458.271, 1216, 16462.184, 1237, 30.8, -2.4, 16 },
		{ 1, 16474, 1533, 16474, 1536, 30.8, -2.4, 16 },
		{ 1, 16474, 1536, 16474, 1600, 30.8, -2.4, 16 },
		{ 1, 16474, 1600, 16474, 1654, 30.8, -2.4, 16 },
		{ 2, 16772.059, -1294, 16772.075, -1280, 60.8, 27.6, 16 },
		{ 2, 16772.075, -1280, 16783.882, -1216, 60.8, 27.6, 16 },
		{ 2, 16783.882, -1216, 16807.134, -1152, 60.8, 27.6, 16 },
		{ 2, 16807.134, -1152, 16813.717, -1133, 60.8, 27.6, 16 },
		{ 2, 16832.741, -837, 16832.377, -832, 60.8, 27.6, 16 },
		{ 2, 16832.377, -832, 16824.435, -768, 60.8, 27.6, 16 },
		{ 2, 16824.435, -768, 16814.309, -704, 60.8, 27.6, 16 },
		{ 2, 16814.309, -704, 16803.407, -640, 60.8, 27.6, 16 },
		{ 2, 16803.407, -640, 16793.256, -576, 60.8, 27.6, 16 },
		{ 2, 16793.256, -576, 16785.3, -512, 60.8, 27.6, 16 },
		{ 2, 16785.3, -512, 16780.7, -448, 60.8, 27.6, 16 },
		{ 2, 16780.7, -448, 16780.178, -384, 60.8, 27.6, 16 },
		{ 2, 16780.178, -384, 16783.914, -320, 60.8, 27.6, 16 },
		{ 2, 16783.914, -320, 16791.521, -256, 60.8, 27.6, 16 },
		{ 2, 16791.521, -256, 16802.091, -192, 60.8, 27.6, 16 },
		{ 2, 16802.091, -192, 16814.312, -128, 60.8, 27.6, 16 },
		{ 2, 16814.312, -128, 16826.641, -64, 60.8, 27.6, 16 },
		{ 2, 16826.641, -64, 16837.503, 0, 60.8, 27.6, 16 },
		{ 2, 16837.503, 0, 16844.001, 52, 60.8, 27.6, 16 },
		{ 2, 16841.302, 348, 16835.685, 384, 60.8, 27.6, 16 },
		{ 2, 16835.685, 384, 16821.262, 448, 60.8, 27.6, 16 },
		{ 2, 16821.262, 448, 16804.287, 512, 60.8, 27.6, 16 },
		{ 2, 16804.287, 512, 16786.97, 576, 60.8, 27.6, 16 },
		{ 2, 16786.97, 576, 16771.551, 640, 60.8, 27.6, 16 },
		{ 2, 16771.551, 640, 16760.007, 704, 60.8, 27.6, 16 },
		{ 2, 16760.007, 704, 16753.789, 768, 60.8, 27.6, 16 },
		{ 2, 16753.789, 768, 16753.636, 832, 60.8, 27.6, 16 },
		{ 2, 16753.636, 832, 16759.476, 896, 60.8, 27.6, 16 },
		{ 2, 16759.476, 896, 16770.438, 960, 60.8, 27.6, 16 },
		{ 2, 16770.438, 960, 16784.975, 1024, 60.8, 27.6, 16 },
		{ 2, 16784.975, 1024, 16801.071, 1088, 60.8, 27.6, 16 },
		{ 2, 16801.071, 1088, 16816.515, 1152, 60.8, 27.6, 16 },
		{ 2, 16816.515, 1152, 16829.195, 1216, 60.8, 27.6, 16 },
		{ 2, 16829.195, 1216, 16831.883, 1237, 60.8, 27.6, 16 },
		{ 2, 16790.878, 1533, 16789.034, 1536, 60.8, 27.6, 16 },
		{ 2, 16789.034, 1536, 16768, 1600, 60.8, 27.6, 16 },
		{ 2, 16768, 1600, 16768, 1654, 60.8, 27.6, 16 },
		{ 3, 17120.059, -1294, 17120.075, -1280, 90.8, 57.6, 16 },
		{ 3, 17120.075, -1280, 17131.882, -1216, 90.8, 57.6, 16 },
		{ 3, 17131.882, -1216, 17155.134, -1152, 90.8, 57.6, 16 },
		{ 3, 17155.134, -1152, 17161.717, -1133, 90.8, 57.6, 16 },
		{ 3, 17180.741, -837, 17180.377, -832, 90.8, 57.6, 16 },
		{ 3, 17180.377, -832, 17172.435, -768, 90.8, 57.6, 16 },
		{ 3, 17172.435, -768, 17162.309, -704, 90.8, 57.6, 16 },
		{ 3, 17162.309, -704, 17151.407, -640, 90.8, 57.6, 16 },
		{ 3, 17151.407, -640, 17141.256, -576, 90.8, 57.6, 16 },
		{ 3, 17141.256, -576, 17133.3, -512, 90.8, 57.6, 16 },
		{ 3, 17133.3, -512, 17128.7, -448, 90.8, 57.6, 16 },
		{ 3, 17128.7, -448, 17128.178, -384, 90.8, 57.6, 16 },
		{ 3, 17128.178, -384, 17131.914, -320, 90.8, 57.6, 16 },
		{ 3, 17131.914, -320, 17139.521, -256, 90.8, 57.6, 16 },
		{ 3, 17139.521, -256, 17150.091, -192, 90.8, 57.6, 16 },
		{ 3, 17150.091, -192, 17162.312, -128, 90.8, 57.6, 16 },
		{ 3, 17162.312, -128, 17174.641, -64, 90.8, 57.6, 16 },
		{ 3, 17174.641, -64, 17185.503, 0, 90.8, 57.6, 16 },
		{ 3, 17185.503, 0, 17192.001, 52, 90.8, 57.6, 16 },
		{ 3, 17189.302, 348, 17183.685, 384, 90.8, 57.6, 16 },
		{ 3, 17183.685, 384, 17169.262, 448, 90.8, 57.6, 16 },
		{ 3, 17169.262, 448, 17152.287, 512, 90.8, 57.6, 16 },
		{ 3, 17152.287, 512, 17134.97, 576, 90.8, 57.6, 16 },
		{ 3, 17134.97, 576, 17119.551, 640, 90.8, 57.6, 16 },
		{ 3, 17119.551, 640, 17108.007, 704, 90.8, 57.6, 16 },
		{ 3, 17108.007, 704, 17101.789, 768, 90.8, 57.6, 16 },
		{ 3, 17101.789, 768, 17101.636, 832, 90.8, 57.6, 16 },
		{ 3, 17101.636, 832, 17107.476, 896, 90.8, 57.6, 16 },
		{ 3, 17107.476, 896, 17118.438, 960, 90.8, 57.6, 16 },
		{ 3, 17118.438, 960, 17132.975, 1024, 90.8, 57.6, 16 },
		{ 3, 17132.975, 1024, 17149.071, 1088, 90.8, 57.6, 16 },
		{ 3, 17149.071, 1088, 17164.515, 1152, 90.8, 57.6, 16 },
		{ 3, 17164.515, 1152, 17177.195, 1216, 90.8, 57.6, 16 },
		{ 3, 17177.195, 1216, 17179.883, 1237, 90.8, 57.6, 16 },
		{ 3, 17138.878, 1533, 17137.034, 1536, 90.8, 57.6, 16 },
		{ 3, 17137.034, 1536, 17116, 1600, 90.8, 57.6, 16 },
		{ 3, 17116, 1600, 17116, 1654, 90.8, 57.6, 16 },
	}
	ZE.piers = {
		{ 16470, -1294, 0, 1, 31.6, -2.4, 19 },
		{ 16470, -1280, 0, 1, 31.6, -2.4, 19 },
		{ 16470, -1216, 0, 1, 31.6, -2.4, 19 },
		{ 16470, -1152, 0, 1, 31.6, -2.4, 19 },
		{ 16470, -1133, 0, 1, 31.6, -2.4, 19 },
		{ 16459.872, -837, -0.13901, 0.99029, 31.6, -2.4, 19 },
		{ 16459.17, -832, -0.22592, 0.97415, 31.6, -2.4, 19 },
		{ 16443.87, -768, -0.26265, 0.96489, 31.6, -2.4, 19 },
		{ 16424.327, -704, -0.30278, 0.95306, 31.6, -2.4, 19 },
		{ 16403.205, -640, -0.30459, 0.95248, 31.6, -2.4, 19 },
		{ 16383.395, -576, -0.26779, 0.96348, 31.6, -2.4, 19 },
		{ 16367.628, -512, -0.215, 0.97661, 31.6, -2.4, 19 },
		{ 16364.132, -488.5, -0.14713, 0.98912, 31.6, -2.4, 19 },
		{ 16434.665, -77.184, 0.33122, 0.94355, 31.6, -2.4, 19 },
		{ 16439.293, -64, 0.30226, 0.95323, 31.6, -2.4, 19 },
		{ 16459.139, 0, 0.26387, 0.96456, 31.6, -2.4, 19 },
		{ 16471.027, 52, 0.22286, 0.97485, 31.6, -2.4, 19 },
		{ 16469.692, 348, -0.21562, 0.97648, 31.6, -2.4, 19 },
		{ 16461.743, 384, -0.27276, 0.96208, 31.6, -2.4, 19 },
		{ 16441.341, 448, -0.31875, 0.94784, 31.6, -2.4, 19 },
		{ 16430.406, 477.184, -0.35087, 0.93643, 31.6, -2.4, 19 },
		{ 16355.134, 888.5, 0.1381, 0.99042, 31.6, -2.4, 19 },
		{ 16356.18, 896, 0.23512, 0.97197, 31.6, -2.4, 19 },
		{ 16372.43, 960, 0.28177, 0.95948, 31.6, -2.4, 19 },
		{ 16393.77, 1024, 0.33076, 0.94372, 31.6, -2.4, 19 },
		{ 16417.292, 1088, 0.33843, 0.94099, 31.6, -2.4, 19 },
		{ 16439.806, 1152, 0.3049, 0.95238, 31.6, -2.4, 19 },
		{ 16458.271, 1216, 0.25459, 0.96705, 31.6, -2.4, 19 },
		{ 16462.184, 1237, 0.18318, 0.98308, 31.6, -2.4, 19 },
		{ 16474, 1533, 0, 1, 31.6, -2.4, 19 },
		{ 16474, 1536, 0, 1, 31.6, -2.4, 19 },
		{ 16474, 1600, 0, 1, 31.6, -2.4, 19 },
		{ 16474, 1654, 0, 1, 31.6, -2.4, 19 },
		{ 16772.059, -1294, 0.00117, 1, 61.6, 27.6, 19 },
		{ 16772.075, -1280, 0.14987, 0.98871, 61.6, 27.6, 19 },
		{ 16783.882, -1216, 0.26417, 0.96448, 61.6, 27.6, 19 },
		{ 16807.134, -1152, 0.33827, 0.94105, 61.6, 27.6, 19 },
		{ 16813.717, -1133, 0.3274, 0.94488, 61.6, 27.6, 19 },
		{ 16832.741, -837, -0.0727, 0.99735, 61.6, 27.6, 19 },
		{ 16832.377, -832, -0.11952, 0.99283, 61.6, 27.6, 19 },
		{ 16824.435, -768, -0.13977, 0.99018, 61.6, 27.6, 19 },
		{ 16814.309, -704, -0.16211, 0.98677, 61.6, 27.6, 19 },
		{ 16803.407, -640, -0.1623, 0.98674, 61.6, 27.6, 19 },
		{ 16793.256, -576, -0.14007, 0.99014, 61.6, 27.6, 19 },
		{ 16785.3, -512, -0.09763, 0.99522, 61.6, 27.6, 19 },
		{ 16780.7, -448, -0.03998, 0.9992, 61.6, 27.6, 19 },
		{ 16780.178, -384, 0.0251, 0.99968, 61.6, 27.6, 19 },
		{ 16783.914, -320, 0.08827, 0.9961, 61.6, 27.6, 19 },
		{ 16791.521, -256, 0.1406, 0.99007, 61.6, 27.6, 19 },
		{ 16802.091, -192, 0.1753, 0.98452, 61.6, 27.6, 19 },
		{ 16814.312, -128, 0.18836, 0.9821, 61.6, 27.6, 19 },
		{ 16826.641, -64, 0.17828, 0.98398, 61.6, 27.6, 19 },
		{ 16837.503, 0, 0.14801, 0.98899, 61.6, 27.6, 19 },
		{ 16844.001, 52, 0.124, 0.99228, 61.6, 27.6, 19 },
		{ 16841.302, 348, -0.15417, 0.98804, 61.6, 27.6, 19 },
		{ 16835.685, 384, -0.19649, 0.9805, 61.6, 27.6, 19 },
		{ 16821.262, 448, -0.23823, 0.97121, 61.6, 27.6, 19 },
		{ 16804.287, 512, -0.25878, 0.96594, 61.6, 27.6, 19 },
		{ 16786.97, 576, -0.24778, 0.96882, 61.6, 27.6, 19 },
		{ 16771.551, 640, -0.20612, 0.97853, 61.6, 27.6, 19 },
		{ 16760.007, 704, -0.13745, 0.99051, 61.6, 27.6, 19 },
		{ 16753.789, 768, -0.04971, 0.99876, 61.6, 27.6, 19 },
		{ 16753.636, 832, 0.04439, 0.99901, 61.6, 27.6, 19 },
		{ 16759.476, 896, 0.13015, 0.99149, 61.6, 27.6, 19 },
		{ 16770.438, 960, 0.19537, 0.98073, 61.6, 27.6, 19 },
		{ 16784.975, 1024, 0.23275, 0.97254, 61.6, 27.6, 19 },
		{ 16801.071, 1088, 0.23925, 0.97096, 61.6, 27.6, 19 },
		{ 16816.515, 1152, 0.2146, 0.9767, 61.6, 27.6, 19 },
		{ 16829.195, 1216, 0.17792, 0.98405, 61.6, 27.6, 19 },
		{ 16831.883, 1237, 0.12696, 0.99191, 61.6, 27.6, 19 },
		{ 16790.878, 1533, -0.52372, 0.85189, 61.6, 27.6, 19 },
		{ 16789.034, 1536, -0.32315, 0.94635, 61.6, 27.6, 19 },
		{ 16768, 1600, -0.17549, 0.98448, 61.6, 27.6, 19 },
		{ 16768, 1654, 0, 1, 61.6, 27.6, 19 },
		{ 17120.059, -1294, 0.00117, 1, 91.6, 57.6, 19 },
		{ 17120.075, -1280, 0.14987, 0.98871, 91.6, 57.6, 19 },
		{ 17131.882, -1216, 0.26417, 0.96448, 91.6, 57.6, 19 },
		{ 17155.134, -1152, 0.33827, 0.94105, 91.6, 57.6, 19 },
		{ 17161.717, -1133, 0.3274, 0.94488, 91.6, 57.6, 19 },
		{ 17180.741, -837, -0.0727, 0.99735, 91.6, 57.6, 19 },
		{ 17180.377, -832, -0.11952, 0.99283, 91.6, 57.6, 19 },
		{ 17172.435, -768, -0.13977, 0.99018, 91.6, 57.6, 19 },
		{ 17162.309, -704, -0.16211, 0.98677, 91.6, 57.6, 19 },
		{ 17151.407, -640, -0.1623, 0.98674, 91.6, 57.6, 19 },
		{ 17141.256, -576, -0.14007, 0.99014, 91.6, 57.6, 19 },
		{ 17133.3, -512, -0.09763, 0.99522, 91.6, 57.6, 19 },
		{ 17128.7, -448, -0.03998, 0.9992, 91.6, 57.6, 19 },
		{ 17128.178, -384, 0.0251, 0.99968, 91.6, 57.6, 19 },
		{ 17131.914, -320, 0.08827, 0.9961, 91.6, 57.6, 19 },
		{ 17139.521, -256, 0.1406, 0.99007, 91.6, 57.6, 19 },
		{ 17150.091, -192, 0.1753, 0.98452, 91.6, 57.6, 19 },
		{ 17162.312, -128, 0.18836, 0.9821, 91.6, 57.6, 19 },
		{ 17174.641, -64, 0.17828, 0.98398, 91.6, 57.6, 19 },
		{ 17185.503, 0, 0.14801, 0.98899, 91.6, 57.6, 19 },
		{ 17192.001, 52, 0.124, 0.99228, 91.6, 57.6, 19 },
		{ 17189.302, 348, -0.15417, 0.98804, 91.6, 57.6, 19 },
		{ 17183.685, 384, -0.19649, 0.9805, 91.6, 57.6, 19 },
		{ 17169.262, 448, -0.23823, 0.97121, 91.6, 57.6, 19 },
		{ 17152.287, 512, -0.25878, 0.96594, 91.6, 57.6, 19 },
		{ 17134.97, 576, -0.24778, 0.96882, 91.6, 57.6, 19 },
		{ 17119.551, 640, -0.20612, 0.97853, 91.6, 57.6, 19 },
		{ 17108.007, 704, -0.13745, 0.99051, 91.6, 57.6, 19 },
		{ 17101.789, 768, -0.04971, 0.99876, 91.6, 57.6, 19 },
		{ 17101.636, 832, 0.04439, 0.99901, 91.6, 57.6, 19 },
		{ 17107.476, 896, 0.13015, 0.99149, 91.6, 57.6, 19 },
		{ 17118.438, 960, 0.19537, 0.98073, 91.6, 57.6, 19 },
		{ 17132.975, 1024, 0.23275, 0.97254, 91.6, 57.6, 19 },
		{ 17149.071, 1088, 0.23925, 0.97096, 91.6, 57.6, 19 },
		{ 17164.515, 1152, 0.2146, 0.9767, 91.6, 57.6, 19 },
		{ 17177.195, 1216, 0.17792, 0.98405, 91.6, 57.6, 19 },
		{ 17179.883, 1237, 0.12696, 0.99191, 91.6, 57.6, 19 },
		{ 17138.878, 1533, -0.52372, 0.85189, 91.6, 57.6, 19 },
		{ 17137.034, 1536, -0.32315, 0.94635, 91.6, 57.6, 19 },
		{ 17116, 1600, -0.17549, 0.98448, 91.6, 57.6, 19 },
		{ 17116, 1654, 0, 1, 91.6, 57.6, 19 },
	}
	ZE.pavings = {
		{ kind = "square", top = 30.8, tris = { 16494.401, 794.853, 16650, 690, 16650, 900, 16494.401, 794.853, 16650, 900, 16476.259, 893.134, 16494.401, 794.853, 16476.259, 893.134, 16473.486, 877.409, 16494.401, 794.853, 16473.486, 877.409, 16470.472, 859.909, 16494.401, 794.853, 16470.472, 859.909, 16468.82, 844.457, 16494.401, 794.853, 16468.82, 844.457, 16467.036, 826.957, 16494.401, 794.853, 16467.036, 826.957, 16466.532, 811.686, 16494.401, 794.853, 16466.532, 811.686, 16466.057, 794.186, 16494.401, 794.853, 16466.057, 794.186, 16466.724, 779.023, 16494.401, 794.853, 16466.724, 779.023, 16467.614, 761.523, 16494.401, 794.853, 16467.614, 761.523, 16469.32, 746.333, 16494.401, 794.853, 16469.32, 746.333, 16471.574, 728.833, 16494.401, 794.853, 16471.574, 728.833, 16474.3, 713.424, 16494.401, 794.853, 16474.3, 713.424, 16477.825, 695.924, 16494.401, 794.853, 16477.825, 695.924, 16650, 690 } },
		{ kind = "court", top = 0.6, box = { 16231.43, -692.829, -0.19134, 0.98152, 28, 26 } },
		{ kind = "yard", top = 0.6, box = { 16221.005, 1081.938, 0.26572, 0.96405, 40, 30 } },
		{ kind = "carpark", top = 0.6, box = { 16239.257, 1657.962, 0.31808, 0.94806, 48, 23 } },
		{ kind = "carpark", top = 30.6, box = { 16461.355, 1110.981, 0.34403, 0.93896, 55, 17 } },
		{ kind = "court", top = 30.6, box = { 16594.496, -470.567, -0.16216, 0.98676, 28, 26 } },
		{ kind = "court", top = 60.6, box = { 16985.394, 818.279, 0.0244, 0.9997, 28, 26 } },
		{ kind = "yard", top = 60.6, box = { 16951.062, -1176.056, 0.35418, 0.93518, 35, 25 } },
		{ kind = "court", top = 90.6, box = { 17240, 800, 0, 1, 28, 26 } },
		{ kind = "court", top = 0.6, box = { 15824, -1195, 0, 1, 35, 30 } },
		{ kind = "court", top = 0.6, box = { 15882.856, 734.017, -0.64947, -0.76039, 30, 28 } },
		{ kind = "carpark", top = 0.6, box = { 16114.629, -715.598, -0.19134, 0.98152, 50, 25 } },
		{ kind = "carpark", top = 0.6, box = { 16132.052, 1228.684, 0.17599, 0.98439, 45, 23 } },
		{ kind = "yard", top = 0.6, box = { 15980, 1718, 1, 0, 45, 28 } },
		{ kind = "carpark", top = 0.6, box = { 15966, 29, 1, 0, 65, 30 } },
	}
	ZE.bays = {
		{ 16206.61, 1620.4, 16224.62, 1614.35, 0.6 },
		{ 16210.11, 1630.82, 16228.12, 1624.78, 0.6 },
		{ 16213.61, 1641.25, 16231.62, 1635.21, 0.6 },
		{ 16217.11, 1651.68, 16235.12, 1645.64, 0.6 },
		{ 16220.61, 1662.11, 16238.62, 1656.07, 0.6 },
		{ 16224.11, 1672.54, 16242.12, 1666.49, 0.6 },
		{ 16227.61, 1682.97, 16245.62, 1676.92, 0.6 },
		{ 16231.1, 1693.4, 16249.12, 1687.35, 0.6 },
		{ 16234.6, 1703.82, 16252.62, 1697.78, 0.6 },
		{ 16455.33, 1056.74, 16437.49, 1063.28, 30.6 },
		{ 16459.11, 1067.07, 16441.27, 1073.61, 30.6 },
		{ 16462.9, 1077.4, 16445.06, 1083.94, 30.6 },
		{ 16466.68, 1087.73, 16448.84, 1094.27, 30.6 },
		{ 16470.47, 1098.06, 16452.62, 1104.59, 30.6 },
		{ 16474.25, 1108.39, 16456.41, 1114.92, 30.6 },
		{ 16478.03, 1118.71, 16460.19, 1125.25, 30.6 },
		{ 16481.82, 1129.04, 16463.98, 1135.58, 30.6 },
		{ 16485.6, 1139.37, 16467.76, 1145.91, 30.6 },
		{ 16489.39, 1149.7, 16471.55, 1156.24, 30.6 },
		{ 16144.43, -758.69, 16125.78, -762.33, 0.6 },
		{ 16142.32, -747.9, 16123.67, -751.53, 0.6 },
		{ 16140.22, -737.1, 16121.57, -740.74, 0.6 },
		{ 16138.11, -726.3, 16119.46, -729.94, 0.6 },
		{ 16136.01, -715.51, 16117.36, -719.14, 0.6 },
		{ 16133.9, -704.71, 16115.25, -708.35, 0.6 },
		{ 16131.8, -693.91, 16113.15, -697.55, 0.6 },
		{ 16129.69, -683.12, 16111.04, -686.75, 0.6 },
		{ 16127.59, -672.32, 16108.94, -675.95, 0.6 },
		{ 16143.19, 1183.01, 16124.48, 1186.36, 0.6 },
		{ 16145.12, 1193.84, 16126.42, 1197.18, 0.6 },
		{ 16147.06, 1204.67, 16128.36, 1208.01, 0.6 },
		{ 16149, 1215.5, 16130.29, 1218.84, 0.6 },
		{ 16150.93, 1226.32, 16132.23, 1229.67, 0.6 },
		{ 16152.87, 1237.15, 16134.16, 1240.5, 0.6 },
		{ 16154.8, 1247.98, 16136.1, 1251.32, 0.6 },
		{ 16156.74, 1258.81, 16138.04, 1262.15, 0.6 },
		{ 15903, 3, 15903, 22, 0.6 },
		{ 15914, 3, 15914, 22, 0.6 },
		{ 15925, 3, 15925, 22, 0.6 },
		{ 15936, 3, 15936, 22, 0.6 },
		{ 15947, 3, 15947, 22, 0.6 },
		{ 15958, 3, 15958, 22, 0.6 },
		{ 15969, 3, 15969, 22, 0.6 },
		{ 15980, 3, 15980, 22, 0.6 },
		{ 15991, 3, 15991, 22, 0.6 },
		{ 16002, 3, 16002, 22, 0.6 },
		{ 16013, 3, 16013, 22, 0.6 },
		{ 16024, 3, 16024, 22, 0.6 },
	}
	ZE.buildings = {
		{ id = "H001", kind = "hall", cx = 16523.86, cz = 660, fx = 0, fz = 1, w = 56, d = 40, y = 30, h = 46, st = 2, block = "I1b", court = "Bell Square" },
		{ id = "H002", kind = "inn", cx = 16522.11, cz = 930, fx = 0, fz = -1, w = 50, d = 40, y = 30, h = 40, st = 2, block = "I1b", court = "Bell Square" },
		{ id = "H003", kind = "chalet", cx = 16276.58, cz = -684.03, fx = -0.98152, fz = -0.19134, w = 52, d = 34, y = 0, h = 48.7, st = 2, block = "S0a", court = "S0a court" },
		{ id = "H004", kind = "chalet", cx = 16240.23, cz = -737.98, fx = -0.19134, fz = 0.98152, w = 34, d = 30, y = 0, h = 33.1, st = 1, block = "S0a", court = "S0a court" },
		{ id = "H005", kind = "chalet", cx = 16222.63, cz = -647.68, fx = 0.19134, fz = -0.98152, w = 34, d = 30, y = 0, h = 33.1, st = 1, block = "S0a", court = "S0a court" },
		{ id = "H006", kind = "barn", cx = 16271.14, cz = 1068.12, fx = -0.96405, fz = 0.26572, w = 46, d = 36, y = 0, h = 34, block = "S0d" },
		{ id = "H007", kind = "chalet", cx = 16639.89, cz = -463.11, fx = -0.98676, fz = -0.16216, w = 52, d = 34, y = 30, h = 48.7, st = 2, block = "U1a", court = "U1a court" },
		{ id = "H008", kind = "chalet", cx = 16601.96, cz = -515.96, fx = -0.16216, fz = 0.98676, w = 34, d = 30, y = 30, h = 33.1, st = 1, block = "U1a", court = "U1a court" },
		{ id = "H009", kind = "chalet", cx = 16587.04, cz = -425.18, fx = 0.16216, fz = -0.98676, w = 34, d = 30, y = 30, h = 33.1, st = 1, block = "U1a", court = "U1a court" },
		{ id = "H010", kind = "chalet", cx = 17031.38, cz = 817.16, fx = -0.9997, fz = 0.0244, w = 52, d = 34, y = 60, h = 48.7, st = 2, block = "U2b", court = "U2b court" },
		{ id = "H011", kind = "chalet", cx = 16984.27, cz = 772.29, fx = 0.0244, fz = 0.9997, w = 34, d = 30, y = 60, h = 33.1, st = 1, block = "U2b", court = "U2b court" },
		{ id = "H012", kind = "chalet", cx = 16986.52, cz = 864.27, fx = -0.0244, fz = -0.9997, w = 34, d = 30, y = 60, h = 33.1, st = 1, block = "U2b", court = "U2b court" },
		{ id = "H013", kind = "barn", cx = 16995.02, cz = -1192.7, fx = -0.93518, fz = 0.35418, w = 46, d = 36, y = 60, h = 34, block = "N2e" },
		{ id = "H014", kind = "chalet", cx = 17194, cz = 800, fx = 1, fz = 0, w = 52, d = 34, y = 90, h = 48.7, st = 2, block = "R3b", court = "R3b court" },
		{ id = "H015", kind = "chalet", cx = 17240, cz = 754, fx = 0, fz = 1, w = 34, d = 30, y = 90, h = 33.1, st = 1, block = "R3b", court = "R3b court" },
		{ id = "H016", kind = "chalet", cx = 15874, cz = -1195, fx = -1, fz = 0, w = 52, d = 34, y = 0, h = 48.7, st = 2, block = "C1", court = "C1 court" },
		{ id = "H017", kind = "chalet", cx = 15824, cz = -1248, fx = 0, fz = 1, w = 34, d = 30, y = 0, h = 33.1, st = 1, block = "C1", court = "C1 court" },
		{ id = "H018", kind = "chalet", cx = 15824, cz = -1142, fx = 0, fz = -1, w = 34, d = 30, y = 0, h = 33.1, st = 1, block = "C1", court = "C1 court" },
		{ id = "H019", kind = "chalet", cx = 15914.03, cz = 770.52, fx = -0.64947, fz = -0.76039, w = 34, d = 30, y = 0, h = 33.1, st = 1, block = "C6", court = "C6 court" },
		{ id = "H020", kind = "chalet", cx = 15851.68, cz = 697.52, fx = 0.64947, fz = 0.76039, w = 34, d = 30, y = 0, h = 33.1, st = 1, block = "C6", court = "C6 court" },
		{ id = "H021", kind = "barn", cx = 15980, cz = 1668, fx = 0, fz = 1, w = 46, d = 36, y = 0, h = 34, block = "C8" },
		{ id = "H022", kind = "chalet", cx = 16253, cz = -1359, fx = -1, fz = 0, w = 34, d = 38, y = 0, h = 43.1, st = 2, block = "S0" },
		{ id = "H023", kind = "chalet", cx = 16247.18, cz = -1308.37, fx = -0.9965, fz = -0.0836, w = 30, d = 32, y = 0, h = 41.9, st = 2, block = "S0" },
		{ id = "H024", kind = "chalet", cx = 16233.13, cz = -1255.75, fx = -0.95958, fz = -0.28145, w = 24, d = 28, y = 0, h = 30, st = 1, block = "S0" },
		{ id = "H025", kind = "chalet", cx = 16224.05, cz = -1219.1, fx = -0.98309, fz = -0.18314, w = 26, d = 30, y = 0, h = 30.6, st = 1, block = "S0" },
		{ id = "H026", kind = "chalet", cx = 16223.07, cz = -1178.41, fx = -0.99989, fz = 0.01506, w = 40, d = 36, y = 0, h = 45, st = 2, block = "S0" },
		{ id = "H027", kind = "chalet", cx = 16232.06, cz = -1131.84, fx = -0.95868, fz = 0.28447, w = 32, d = 36, y = 0, h = 32.5, st = 1, block = "S0" },
		{ id = "H028", kind = "chalet", cx = 16242.49, cz = -1089.81, fx = -0.97363, fz = 0.22814, w = 28, d = 34, y = 0, h = 31.2, st = 1, block = "S0" },
		{ id = "H029", kind = "chalet", cx = 16247.31, cz = -905.96, fx = -0.99854, fz = -0.05396, w = 24, d = 28, y = 0, h = 30, st = 1, block = "S0" },
		{ id = "H030", kind = "chalet", cx = 16248.39, cz = -848.79, fx = -0.99565, fz = -0.09313, w = 34, d = 38, y = 0, h = 43.1, st = 2, block = "S0" },
		{ id = "H031", kind = "chalet", cx = 16240.95, cz = -793.93, fx = -0.9918, fz = -0.12777, w = 32, d = 36, y = 0, h = 32.5, st = 1, block = "S0" },
		{ id = "H032", kind = "chalet", cx = 16204.8, cz = -609.84, fx = -0.98117, fz = -0.19316, w = 30, d = 32, y = 0, h = 41.9, st = 2, block = "S0" },
		{ id = "H033", kind = "chalet", cx = 16195.79, cz = -572.32, fx = -0.98341, fz = -0.1814, w = 24, d = 28, y = 0, h = 30, st = 1, block = "S0" },
		{ id = "H034", kind = "chalet", cx = 16188.45, cz = -526.68, fx = -0.99092, fz = -0.13448, w = 24, d = 28, y = 0, h = 30, st = 1, block = "S0" },
		{ id = "H035", kind = "chalet", cx = 16184.23, cz = -484.89, fx = -0.99488, fz = -0.10103, w = 26, d = 30, y = 0, h = 30.6, st = 1, block = "S0" },
		{ id = "H036", kind = "chalet", cx = 16222.18, cz = -76.81, fx = -0.9824, fz = 0.1868, w = 24, d = 28, y = 0, h = 30, st = 1, block = "S0" },
		{ id = "H037", kind = "chalet", cx = 16246.59, cz = 45.75, fx = -0.99281, fz = 0.11972, w = 34, d = 38, y = 0, h = 43.1, st = 2, block = "S0" },
		{ id = "H038", kind = "chalet", cx = 16246.21, cz = 99.21, fx = -0.99883, fz = 0.04833, w = 24, d = 28, y = 0, h = 30, st = 1, block = "S0" },
		{ id = "H039", kind = "chalet", cx = 16247.06, cz = 292.05, fx = -0.99703, fz = -0.07696, w = 26, d = 30, y = 0, h = 30.6, st = 1, block = "S0" },
		{ id = "H040", kind = "chalet", cx = 16244.26, cz = 345.93, fx = -0.99119, fz = -0.13245, w = 32, d = 36, y = 0, h = 32.5, st = 1, block = "S0" },
		{ id = "H041", kind = "chalet", cx = 16235.4, cz = 401.15, fx = -0.97537, fz = -0.22059, w = 34, d = 38, y = 0, h = 43.1, st = 2, block = "S0" },
		{ id = "H042", kind = "chalet", cx = 16221.22, cz = 452.24, fx = -0.96826, fz = -0.24993, w = 28, d = 34, y = 0, h = 31.2, st = 1, block = "S0" },
		{ id = "H043", kind = "chalet", cx = 16149.56, cz = 831.91, fx = -0.99671, fz = 0.08101, w = 24, d = 28, y = 0, h = 30, st = 1, block = "S0" },
		{ id = "H044", kind = "chalet", cx = 16160.53, cz = 885.34, fx = -0.99137, fz = 0.13108, w = 34, d = 38, y = 0, h = 43.1, st = 2, block = "S0" },
		{ id = "H045", kind = "chalet", cx = 16167.56, cz = 927.73, fx = -0.9771, fz = 0.21277, w = 32, d = 36, y = 0, h = 32.5, st = 1, block = "S0" },
		{ id = "H046", kind = "chalet", cx = 16179.85, cz = 979.6, fx = -0.97032, fz = 0.24182, w = 40, d = 36, y = 0, h = 45, st = 2, block = "S0" },
		{ id = "H047", kind = "chalet", cx = 16190.85, cz = 1034.47, fx = -0.96197, fz = 0.27316, w = 24, d = 28, y = 0, h = 30, st = 1, block = "S0" },
		{ id = "H048", kind = "chalet", cx = 16223.16, cz = 1140.36, fx = -0.96928, fz = 0.24595, w = 28, d = 34, y = 0, h = 31.2, st = 1, block = "S0" },
		{ id = "H049", kind = "chalet", cx = 16235.33, cz = 1188.41, fx = -0.97644, fz = 0.21579, w = 32, d = 36, y = 0, h = 32.5, st = 1, block = "S0" },
		{ id = "H050", kind = "chalet", cx = 16243.82, cz = 1243.05, fx = -0.99179, fz = 0.12788, w = 28, d = 34, y = 0, h = 31.2, st = 1, block = "S0" },
		{ id = "H051", kind = "chalet", cx = 16246.1, cz = 1293.51, fx = -0.99731, fz = 0.07336, w = 24, d = 28, y = 0, h = 30, st = 1, block = "S0" },
		{ id = "H052", kind = "chalet", cx = 16246.03, cz = 1474.63, fx = -0.95451, fz = -0.29818, w = 40, d = 36, y = 0, h = 45, st = 2, block = "S0" },
		{ id = "H053", kind = "chalet", cx = 16230.05, cz = 1525.2, fx = -0.92987, fz = -0.36789, w = 34, d = 38, y = 0, h = 43.1, st = 2, block = "S0" },
		{ id = "H054", kind = "chalet", cx = 16210.49, cz = 1571.99, fx = -0.96336, fz = -0.26822, w = 26, d = 30, y = 0, h = 30.6, st = 1, block = "S0" },
		{ id = "H055", kind = "chalet", cx = 16247.54, cz = 1728.34, fx = -0.9938, fz = 0.11116, w = 26, d = 30, y = 0, h = 30.6, st = 1, block = "S0" },
		{ id = "H056", kind = "chalet", cx = 16497.29, cz = -833.56, fx = 0.98186, fz = 0.18963, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "D1" },
		{ id = "H057", kind = "chalet", cx = 16483.95, cz = -790.38, fx = 0.96192, fz = 0.27333, w = 36, d = 40, y = 30, h = 43.7, st = 2, block = "D1" },
		{ id = "H058", kind = "chalet", cx = 16470.75, cz = -735.32, fx = 0.95439, fz = 0.29858, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "D1" },
		{ id = "H059", kind = "chalet", cx = 16455.15, cz = -684.16, fx = 0.94947, fz = 0.31385, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "D1" },
		{ id = "H060", kind = "chalet", cx = 16437.37, cz = -639.38, fx = 0.95277, fz = 0.30368, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "D1" },
		{ id = "H061", kind = "chalet", cx = 16422.88, cz = -591.75, fx = 0.9595, fz = 0.2817, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "D1" },
		{ id = "H062", kind = "chalet", cx = 16414.21, cz = -537.93, fx = 0.97912, fz = 0.20329, w = 24, d = 28, y = 30, h = 30, st = 1, block = "D1" },
		{ id = "H063", kind = "chalet", cx = 16405.71, cz = -493.3, fx = 0.98891, fz = 0.14852, w = 24, d = 28, y = 30, h = 30, st = 1, block = "D1" },
		{ id = "H064", kind = "chalet", cx = 16396.7, cz = -442.18, fx = 0.9963, fz = 0.08598, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "D1" },
		{ id = "H065", kind = "chalet", cx = 16397.71, cz = -346.25, fx = 0.99246, fz = -0.12259, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "D1" },
		{ id = "H066", kind = "chalet", cx = 16407.52, cz = -292.93, fx = 0.98254, fz = -0.18605, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "D1" },
		{ id = "H067", kind = "chalet", cx = 16419.43, cz = -239.72, fx = 0.97073, fz = -0.24016, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "D1" },
		{ id = "H068", kind = "chalet", cx = 16431.75, cz = -200.26, fx = 0.95917, fz = -0.28282, w = 24, d = 28, y = 30, h = 30, st = 1, block = "D1" },
		{ id = "H069", kind = "chalet", cx = 16443.68, cz = -147.85, fx = 0.94375, fz = -0.33066, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "D1" },
		{ id = "H070", kind = "chalet", cx = 16460.41, cz = -106.3, fx = 0.94213, fz = -0.33524, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "D1" },
		{ id = "H071", kind = "chalet", cx = 16473.31, cz = -66.7, fx = 0.94508, fz = -0.32683, w = 32, d = 36, y = 30, h = 32.5, st = 1, block = "D1" },
		{ id = "H072", kind = "chalet", cx = 16490.97, cz = -19.95, fx = 0.95223, fz = -0.30539, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "D1" },
		{ id = "H073", kind = "chalet", cx = 16503.92, cz = 24.36, fx = 0.97453, fz = -0.22428, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "D1" },
		{ id = "H074", kind = "chalet", cx = 16513.89, cz = 64.58, fx = 0.98619, fz = -0.1656, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "D1" },
		{ id = "H075", kind = "chalet", cx = 16606.3, cz = -899.46, fx = -0.99722, fz = -0.07456, w = 24, d = 28, y = 30, h = 30, st = 1, block = "I1" },
		{ id = "H076", kind = "chalet", cx = 16596.66, cz = -800.43, fx = -0.97157, fz = -0.23676, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "I1" },
		{ id = "H077", kind = "chalet", cx = 16577.73, cz = -747.25, fx = -0.96192, fz = -0.27333, w = 24, d = 28, y = 30, h = 30, st = 1, block = "I1" },
		{ id = "H078", kind = "chalet", cx = 16566.06, cz = -701.7, fx = -0.95439, fz = -0.29858, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "I1" },
		{ id = "H079", kind = "chalet", cx = 16550.95, cz = -652.17, fx = -0.94947, fz = -0.31385, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "I1" },
		{ id = "H080", kind = "chalet", cx = 16533.36, cz = -604.64, fx = -0.95277, fz = -0.30368, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "I1" },
		{ id = "H081", kind = "chalet", cx = 16523.85, cz = -562.92, fx = -0.9595, fz = -0.2817, w = 40, d = 36, y = 30, h = 45, st = 2, block = "I1" },
		{ id = "H082", kind = "chalet", cx = 16510.32, cz = -513.81, fx = -0.97912, fz = -0.20329, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "I1" },
		{ id = "H083", kind = "chalet", cx = 16501.54, cz = -471.55, fx = -0.98891, fz = -0.14852, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "I1" },
		{ id = "H084", kind = "chalet", cx = 16494.63, cz = -426.78, fx = -0.99983, fz = -0.0182, w = 24, d = 28, y = 30, h = 30, st = 1, block = "I1" },
		{ id = "H085", kind = "chalet", cx = 16498.22, cz = -389.79, fx = -0.99861, fz = 0.05263, w = 32, d = 36, y = 30, h = 32.5, st = 1, block = "I1" },
		{ id = "H086", kind = "chalet", cx = 16501.04, cz = -349.92, fx = -0.99246, fz = 0.12259, w = 32, d = 36, y = 30, h = 32.5, st = 1, block = "I1" },
		{ id = "H087", kind = "chalet", cx = 16509.88, cz = -295.21, fx = -0.98254, fz = 0.18605, w = 40, d = 36, y = 30, h = 45, st = 2, block = "I1" },
		{ id = "H088", kind = "chalet", cx = 16519.92, cz = -247.74, fx = -0.95917, fz = 0.28282, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "I1" },
		{ id = "H089", kind = "chalet", cx = 16537.97, cz = -203.18, fx = -0.94969, fz = 0.31318, w = 36, d = 40, y = 30, h = 43.7, st = 2, block = "I1" },
		{ id = "H090", kind = "chalet", cx = 16548.05, cz = -158.44, fx = -0.94375, fz = 0.33066, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "I1" },
		{ id = "H091", kind = "chalet", cx = 16563.24, cz = -118.59, fx = -0.94213, fz = 0.33524, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "I1" },
		{ id = "H092", kind = "chalet", cx = 16579.86, cz = -70.22, fx = -0.95223, fz = 0.30539, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "I1" },
		{ id = "H093", kind = "chalet", cx = 16592.59, cz = -22.08, fx = -0.96256, fz = 0.27108, w = 24, d = 28, y = 30, h = 30, st = 1, block = "I1" },
		{ id = "H094", kind = "chalet", cx = 16613.62, cz = 72.78, fx = -0.98619, fz = 0.1656, w = 24, d = 28, y = 30, h = 30, st = 1, block = "I1" },
		{ id = "H095", kind = "chalet", cx = 16520, cz = 300.74, fx = 0.9944, fz = 0.10566, w = 24, d = 28, y = 30, h = 30, st = 1, block = "D1" },
		{ id = "H096", kind = "chalet", cx = 16512.18, cz = 340.02, fx = 0.98372, fz = 0.17973, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "D1" },
		{ id = "H097", kind = "chalet", cx = 16500.29, cz = 378.12, fx = 0.95618, fz = 0.29278, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "D1" },
		{ id = "H098", kind = "chalet", cx = 16481.97, cz = 425.18, fx = 0.94428, fz = 0.32915, w = 36, d = 40, y = 30, h = 43.7, st = 2, block = "D1" },
		{ id = "H099", kind = "chalet", cx = 16470.51, cz = 465.43, fx = 0.93613, fz = 0.35165, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "D1" },
		{ id = "H100", kind = "chalet", cx = 16455.03, cz = 505.92, fx = 0.93289, fz = 0.36016, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "D1" },
		{ id = "H101", kind = "chalet", cx = 16439.9, cz = 545.59, fx = 0.93489, fz = 0.35494, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "D1" },
		{ id = "H102", kind = "chalet", cx = 16420.29, cz = 594.46, fx = 0.953, fz = 0.30296, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "D1" },
		{ id = "H103", kind = "chalet", cx = 16406.08, cz = 652.62, fx = 0.96655, fz = 0.25648, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "D1" },
		{ id = "H104", kind = "chalet", cx = 16397.93, cz = 697.53, fx = 0.98031, fz = 0.19746, w = 24, d = 28, y = 30, h = 30, st = 1, block = "D1" },
		{ id = "H105", kind = "chalet", cx = 16388.48, cz = 739.88, fx = 0.99181, fz = 0.12776, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "D1" },
		{ id = "H106", kind = "chalet", cx = 16388.31, cz = 843.49, fx = 0.99484, fz = -0.10142, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "D1" },
		{ id = "H107", kind = "chalet", cx = 16396.88, cz = 892.14, fx = 0.98549, fz = -0.16972, w = 24, d = 28, y = 30, h = 30, st = 1, block = "D1" },
		{ id = "H108", kind = "chalet", cx = 16402.75, cz = 943.11, fx = 0.97346, fz = -0.22886, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "D1" },
		{ id = "H109", kind = "chalet", cx = 16421.27, cz = 992.28, fx = 0.94986, fz = -0.31266, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "D1" },
		{ id = "H110", kind = "chalet", cx = 16433.13, cz = 1036.57, fx = 0.94194, fz = -0.33578, w = 40, d = 36, y = 30, h = 45, st = 2, block = "D1" },
		{ id = "H111", kind = "chalet", cx = 16485.17, cz = 1183.66, fx = 0.9534, fz = -0.30171, w = 32, d = 36, y = 30, h = 32.5, st = 1, block = "D1" },
		{ id = "H112", kind = "chalet", cx = 16498.2, cz = 1222.27, fx = 0.96512, fz = -0.26181, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "D1" },
		{ id = "H113", kind = "chalet", cx = 16509.6, cz = 1273.89, fx = 0.98875, fz = -0.14957, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "D1" },
		{ id = "H114", kind = "chalet", cx = 16619.87, cz = 307.33, fx = -0.9944, fz = -0.10566, w = 40, d = 36, y = 30, h = 45, st = 2, block = "I1" },
		{ id = "H115", kind = "chalet", cx = 16598.04, cz = 396.39, fx = -0.97008, fz = -0.24278, w = 24, d = 28, y = 30, h = 30, st = 1, block = "I1" },
		{ id = "H116", kind = "chalet", cx = 16586.32, cz = 441.77, fx = -0.94428, fz = -0.32915, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "I1" },
		{ id = "H117", kind = "chalet", cx = 16573.97, cz = 488.61, fx = -0.93613, fz = -0.35165, w = 36, d = 40, y = 30, h = 43.7, st = 2, block = "I1" },
		{ id = "H118", kind = "chalet", cx = 16555.17, cz = 532.53, fx = -0.93289, fz = -0.36016, w = 32, d = 36, y = 30, h = 32.5, st = 1, block = "I1" },
		{ id = "H119", kind = "chalet", cx = 16540.04, cz = 572.01, fx = -0.93489, fz = -0.35494, w = 32, d = 36, y = 30, h = 32.5, st = 1, block = "I1" },
		{ id = "H120", kind = "chalet", cx = 16522.71, cz = 616.53, fx = -0.9419, fz = -0.3359, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "I1" },
		{ id = "H121", kind = "chalet", cx = 16517.27, cz = 973.7, fx = -0.94986, fz = 0.31266, w = 24, d = 28, y = 30, h = 30, st = 1, block = "I1" },
		{ id = "H122", kind = "chalet", cx = 16531.01, cz = 1010.36, fx = -0.94194, fz = 0.33578, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "I1" },
		{ id = "H123", kind = "chalet", cx = 16547.52, cz = 1055.5, fx = -0.93815, fz = 0.34624, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "I1" },
		{ id = "H124", kind = "chalet", cx = 16566.85, cz = 1106, fx = -0.94427, fz = 0.32916, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "I1" },
		{ id = "H125", kind = "chalet", cx = 16585.88, cz = 1150.57, fx = -0.9534, fz = 0.30171, w = 36, d = 40, y = 30, h = 43.7, st = 2, block = "I1" },
		{ id = "H126", kind = "chalet", cx = 16610.95, cz = 1275.25, fx = -0.98875, fz = 0.14957, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "I1" },
		{ id = "H127", kind = "chalet", cx = 16878.76, cz = -892.88, fx = 0.99925, fz = 0.03874, w = 24, d = 28, y = 60, h = 30, st = 1, block = "D2" },
		{ id = "H128", kind = "chalet", cx = 16870.63, cz = -838.57, fx = 0.99492, fz = 0.10068, w = 40, d = 36, y = 60, h = 45, st = 2, block = "D2" },
		{ id = "H129", kind = "chalet", cx = 16868.66, cz = -787.59, fx = 0.99181, fz = 0.1277, w = 24, d = 28, y = 60, h = 30, st = 1, block = "D2" },
		{ id = "H130", kind = "chalet", cx = 16860.41, cz = -752.03, fx = 0.98891, fz = 0.14854, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "D2" },
		{ id = "H131", kind = "chalet", cx = 16851.09, cz = -707.16, fx = 0.98574, fz = 0.16829, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "D2" },
		{ id = "H132", kind = "chalet", cx = 16843.21, cz = -654.89, fx = 0.98606, fz = 0.1664, w = 40, d = 36, y = 60, h = 45, st = 2, block = "D2" },
		{ id = "H133", kind = "chalet", cx = 16834.39, cz = -607.05, fx = 0.98766, fz = 0.15664, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "D2" },
		{ id = "H134", kind = "chalet", cx = 16832.22, cz = -564.35, fx = 0.99026, fz = 0.1392, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "D2" },
		{ id = "H135", kind = "chalet", cx = 16820.76, cz = -507.79, fx = 0.99643, fz = 0.08439, w = 36, d = 40, y = 60, h = 43.7, st = 2, block = "D2" },
		{ id = "H136", kind = "chalet", cx = 16823.4, cz = -460.53, fx = 0.99878, fz = 0.04931, w = 24, d = 28, y = 60, h = 30, st = 1, block = "D2" },
		{ id = "H137", kind = "chalet", cx = 16822.07, cz = -415.18, fx = 0.99994, fz = 0.01109, w = 24, d = 28, y = 60, h = 30, st = 1, block = "D2" },
		{ id = "H138", kind = "chalet", cx = 16821.93, cz = -363.04, fx = 0.9996, fz = -0.02827, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "D2" },
		{ id = "H139", kind = "chalet", cx = 16821.36, cz = -313.69, fx = 0.99473, fz = -0.10253, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "D2" },
		{ id = "H140", kind = "chalet", cx = 16828.52, cz = -252.97, fx = 0.991, fz = -0.13384, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "D2" },
		{ id = "H141", kind = "chalet", cx = 16839.19, cz = -198.36, fx = 0.98404, fz = -0.17795, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "D2" },
		{ id = "H142", kind = "chalet", cx = 16848.18, cz = -144.36, fx = 0.98199, fz = -0.18893, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "D2" },
		{ id = "H143", kind = "chalet", cx = 16859.92, cz = -104.91, fx = 0.9814, fz = -0.19199, w = 24, d = 28, y = 60, h = 30, st = 1, block = "D2" },
		{ id = "H144", kind = "chalet", cx = 16866.66, cz = -53.78, fx = 0.9824, fz = -0.18681, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "D2" },
		{ id = "H145", kind = "chalet", cx = 16872.41, cz = -8.78, fx = 0.98825, fz = -0.15282, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "D2" },
		{ id = "H146", kind = "chalet", cx = 16883.93, cz = 44.12, fx = 0.99214, fz = -0.1251, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "D2" },
		{ id = "H147", kind = "chalet", cx = 16886.78, cz = 81.96, fx = 0.99582, fz = -0.09139, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "D2" },
		{ id = "H148", kind = "chalet", cx = 16975.88, cz = -894.12, fx = -0.99925, fz = -0.03874, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H149", kind = "chalet", cx = 16971.71, cz = -804.92, fx = -0.99181, fz = -0.1277, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "I2" },
		{ id = "H150", kind = "chalet", cx = 16961.94, cz = -761.5, fx = -0.98891, fz = -0.14854, w = 24, d = 28, y = 60, h = 30, st = 1, block = "I2" },
		{ id = "H151", kind = "chalet", cx = 16955.06, cz = -710.72, fx = -0.98675, fz = -0.16225, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H152", kind = "chalet", cx = 16948.99, cz = -674.47, fx = -0.98574, fz = -0.16829, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H153", kind = "chalet", cx = 16944.43, cz = -629.68, fx = -0.98606, fz = -0.1664, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "I2" },
		{ id = "H154", kind = "chalet", cx = 16936.7, cz = -574.86, fx = -0.99026, fz = -0.1392, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "I2" },
		{ id = "H155", kind = "chalet", cx = 16928.92, cz = -531.8, fx = -0.99338, fz = -0.11486, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "I2" },
		{ id = "H156", kind = "chalet", cx = 16925.84, cz = -480.63, fx = -0.99643, fz = -0.08439, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "I2" },
		{ id = "H157", kind = "chalet", cx = 16923.33, cz = -436.26, fx = -0.99878, fz = -0.04931, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "I2" },
		{ id = "H158", kind = "chalet", cx = 16922.05, cz = -395.7, fx = -0.9996, fz = 0.02827, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "I2" },
		{ id = "H159", kind = "chalet", cx = 16919.81, cz = -351.42, fx = -0.99777, fz = 0.06673, w = 24, d = 28, y = 60, h = 30, st = 1, block = "I2" },
		{ id = "H160", kind = "chalet", cx = 16924.68, cz = -306.16, fx = -0.99473, fz = 0.10253, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H161", kind = "chalet", cx = 16932.89, cz = -257.23, fx = -0.991, fz = 0.13384, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "I2" },
		{ id = "H162", kind = "chalet", cx = 16943.73, cz = -210.28, fx = -0.98404, fz = 0.17795, w = 36, d = 40, y = 60, h = 43.7, st = 2, block = "I2" },
		{ id = "H163", kind = "chalet", cx = 16954.17, cz = -154.52, fx = -0.98199, fz = 0.18893, w = 36, d = 40, y = 60, h = 43.7, st = 2, block = "I2" },
		{ id = "H164", kind = "chalet", cx = 16965.5, cz = -96.09, fx = -0.9824, fz = 0.18681, w = 36, d = 40, y = 60, h = 43.7, st = 2, block = "I2" },
		{ id = "H165", kind = "chalet", cx = 16971.59, cz = -46.16, fx = -0.98481, fz = 0.17362, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "I2" },
		{ id = "H166", kind = "chalet", cx = 16977.06, cz = 0.51, fx = -0.98825, fz = 0.15282, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H167", kind = "chalet", cx = 16987.46, cz = 85.4, fx = -0.99858, fz = 0.05336, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "I2" },
		{ id = "H168", kind = "chalet", cx = 16886.89, cz = 305.15, fx = 0.99719, fz = 0.07489, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "D2" },
		{ id = "H169", kind = "chalet", cx = 16878.5, cz = 346.13, fx = 0.98465, fz = 0.17452, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "D2" },
		{ id = "H170", kind = "chalet", cx = 16871.92, cz = 391.6, fx = 0.9772, fz = 0.21234, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "D2" },
		{ id = "H171", kind = "chalet", cx = 16861.26, cz = 433.17, fx = 0.9707, fz = 0.2403, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "D2" },
		{ id = "H172", kind = "chalet", cx = 16848.85, cz = 484.74, fx = 0.96623, fz = 0.25766, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "D2" },
		{ id = "H173", kind = "chalet", cx = 16833.55, cz = 533.3, fx = 0.9658, fz = 0.25931, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "D2" },
		{ id = "H174", kind = "chalet", cx = 16825.92, cz = 582.25, fx = 0.96984, fz = 0.24372, w = 24, d = 28, y = 60, h = 30, st = 1, block = "D2" },
		{ id = "H175", kind = "chalet", cx = 16815.83, cz = 625.04, fx = 0.97603, fz = 0.21762, w = 24, d = 28, y = 60, h = 30, st = 1, block = "D2" },
		{ id = "H176", kind = "chalet", cx = 16801.63, cz = 676.73, fx = 0.98336, fz = 0.18167, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "D2" },
		{ id = "H177", kind = "chalet", cx = 16793.73, cz = 729.64, fx = 0.9963, fz = 0.08598, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "D2" },
		{ id = "H178", kind = "chalet", cx = 16791.19, cz = 790.96, fx = 0.99953, fz = 0.03066, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "D2" },
		{ id = "H179", kind = "chalet", cx = 16793.92, cz = 838.53, fx = 0.99967, fz = -0.02588, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "D2" },
		{ id = "H180", kind = "chalet", cx = 16800.16, cz = 895.1, fx = 0.99148, fz = -0.13024, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "D2" },
		{ id = "H181", kind = "chalet", cx = 16805.39, cz = 948.5, fx = 0.98495, fz = -0.17283, w = 40, d = 36, y = 60, h = 45, st = 2, block = "D2" },
		{ id = "H182", kind = "chalet", cx = 16818.8, cz = 994.6, fx = 0.97846, fz = -0.20644, w = 24, d = 28, y = 60, h = 30, st = 1, block = "D2" },
		{ id = "H183", kind = "chalet", cx = 16830.74, cz = 1044.97, fx = 0.97005, fz = -0.24292, w = 24, d = 28, y = 60, h = 30, st = 1, block = "D2" },
		{ id = "H184", kind = "chalet", cx = 16841.54, cz = 1092.05, fx = 0.96956, fz = -0.24486, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "D2" },
		{ id = "H185", kind = "chalet", cx = 16851.83, cz = 1142.14, fx = 0.97178, fz = -0.23591, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "D2" },
		{ id = "H186", kind = "chalet", cx = 16860.04, cz = 1183.15, fx = 0.97634, fz = -0.21622, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "D2" },
		{ id = "H187", kind = "chalet", cx = 16868.48, cz = 1235.74, fx = 0.98907, fz = -0.14743, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "D2" },
		{ id = "H188", kind = "chalet", cx = 16879.71, cz = 1286.32, fx = 0.99464, fz = -0.10338, w = 24, d = 28, y = 60, h = 30, st = 1, block = "D2" },
		{ id = "H189", kind = "chalet", cx = 16985.03, cz = 319.16, fx = -0.99177, fz = -0.128, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H190", kind = "chalet", cx = 16973.41, cz = 400.18, fx = -0.9772, fz = -0.21234, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "I2" },
		{ id = "H191", kind = "chalet", cx = 16962.41, cz = 449.01, fx = -0.9707, fz = -0.2403, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "I2" },
		{ id = "H192", kind = "chalet", cx = 16952.72, cz = 494.98, fx = -0.96623, fz = -0.25766, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "I2" },
		{ id = "H193", kind = "chalet", cx = 16937.79, cz = 546.23, fx = -0.96453, fz = -0.26399, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "I2" },
		{ id = "H194", kind = "chalet", cx = 16925.32, cz = 581, fx = -0.9658, fz = -0.25931, w = 24, d = 28, y = 60, h = 30, st = 1, block = "I2" },
		{ id = "H195", kind = "chalet", cx = 16918.96, cz = 622.32, fx = -0.96984, fz = -0.24372, w = 40, d = 36, y = 60, h = 45, st = 2, block = "I2" },
		{ id = "H196", kind = "chalet", cx = 16904.97, cz = 673.3, fx = -0.98336, fz = -0.18167, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H197", kind = "chalet", cx = 16898.51, cz = 712.59, fx = -0.99055, fz = -0.13718, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H198", kind = "chalet", cx = 16894.31, cz = 750.47, fx = -0.9963, fz = -0.08598, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H199", kind = "chalet", cx = 16893.22, cz = 791.63, fx = -0.99953, fz = -0.03066, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "I2" },
		{ id = "H200", kind = "chalet", cx = 16894.8, cz = 832.57, fx = -0.99967, fz = 0.02588, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "I2" },
		{ id = "H201", kind = "chalet", cx = 16899.9, cz = 878.9, fx = -0.99148, fz = 0.13024, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "I2" },
		{ id = "H202", kind = "chalet", cx = 16901.95, cz = 920.2, fx = -0.98495, fz = 0.17283, w = 24, d = 28, y = 60, h = 30, st = 1, block = "I2" },
		{ id = "H203", kind = "chalet", cx = 16914.26, cz = 962.68, fx = -0.97846, fz = 0.20644, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "I2" },
		{ id = "H204", kind = "chalet", cx = 16920.14, cz = 1002.01, fx = -0.97318, fz = 0.23006, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H205", kind = "chalet", cx = 16933.91, cz = 1045.3, fx = -0.97005, fz = 0.24292, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "I2" },
		{ id = "H206", kind = "chalet", cx = 16947.08, cz = 1089.4, fx = -0.97178, fz = 0.23591, w = 36, d = 40, y = 60, h = 43.7, st = 2, block = "I2" },
		{ id = "H207", kind = "chalet", cx = 16953.7, cz = 1139, fx = -0.97634, fz = 0.21622, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H208", kind = "chalet", cx = 16966.38, cz = 1185.36, fx = -0.98248, fz = 0.18636, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "I2" },
		{ id = "H209", kind = "chalet", cx = 16976.75, cz = 1283.26, fx = -0.99837, fz = 0.05708, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "I2" },
		{ id = "H210", kind = "chalet", cx = 16609, cz = -1074, fx = -1, fz = 0, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "N1w" },
		{ id = "H211", kind = "chalet", cx = 16612, cz = -1127.53, fx = -1, fz = 0, w = 40, d = 36, y = 30, h = 45, st = 2, block = "N1w" },
		{ id = "H212", kind = "chalet", cx = 16613, cz = -1186.61, fx = -1, fz = 0, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "N1w" },
		{ id = "H213", kind = "chalet", cx = 16608, cz = -1235.08, fx = -1, fz = 0, w = 24, d = 28, y = 30, h = 30, st = 1, block = "N1w" },
		{ id = "H214", kind = "chalet", cx = 16610, cz = -1278.64, fx = -1, fz = 0, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "N1w" },
		{ id = "H215", kind = "chalet", cx = 16511, cz = -1074, fx = 1, fz = 0, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "N1e" },
		{ id = "H216", kind = "chalet", cx = 16509, cz = -1125.97, fx = 1, fz = 0, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "N1e" },
		{ id = "H217", kind = "chalet", cx = 16509, cz = -1172.05, fx = 1, fz = 0, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "N1e" },
		{ id = "H218", kind = "chalet", cx = 16507, cz = -1214.03, fx = 1, fz = 0, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "N1e" },
		{ id = "H219", kind = "chalet", cx = 16510, cz = -1263.9, fx = 1, fz = 0, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "N1e" },
		{ id = "H220", kind = "chalet", cx = 16811.7, cz = -1279.59, fx = 0.99887, fz = -0.04761, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "N2w" },
		{ id = "H221", kind = "chalet", cx = 16821.32, cz = -1223.87, fx = 0.97901, fz = -0.20379, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "N2w" },
		{ id = "H222", kind = "chalet", cx = 16837.37, cz = -1162.84, fx = 0.93518, fz = -0.35418, w = 40, d = 36, y = 60, h = 45, st = 2, block = "N2w" },
		{ id = "H223", kind = "chalet", cx = 16859.28, cz = -1116.29, fx = 0.93518, fz = -0.35418, w = 24, d = 28, y = 60, h = 30, st = 1, block = "N2w" },
		{ id = "H224", kind = "chalet", cx = 16870.71, cz = -1075.95, fx = 0.97901, fz = -0.20379, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "N2w" },
		{ id = "H225", kind = "chalet", cx = 16912, cz = -1305, fx = -1, fz = 0, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "N2e" },
		{ id = "H226", kind = "chalet", cx = 16912.57, cz = -1266.39, fx = -0.97901, fz = 0.20379, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "N2e" },
		{ id = "H227", kind = "chalet", cx = 16924.12, cz = -1227.39, fx = -0.95188, fz = 0.30646, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "N2e" },
		{ id = "H228", kind = "chalet", cx = 16962.05, cz = -1121.74, fx = -0.95188, fz = 0.30646, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "N2e" },
		{ id = "H229", kind = "chalet", cx = 16516, cz = 1509, fx = 1, fz = 0, w = 24, d = 28, y = 30, h = 30, st = 1, block = "S1w" },
		{ id = "H230", kind = "chalet", cx = 16513, cz = 1546.26, fx = 1, fz = 0, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "S1w" },
		{ id = "H231", kind = "chalet", cx = 16511, cz = 1602.31, fx = 1, fz = 0, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "S1w" },
		{ id = "H232", kind = "chalet", cx = 16615, cz = 1475, fx = -1, fz = 0, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "S1e" },
		{ id = "H233", kind = "chalet", cx = 16613, cz = 1516.72, fx = -1, fz = 0, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "S1e" },
		{ id = "H234", kind = "chalet", cx = 16613, cz = 1563.29, fx = -1, fz = 0, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "S1e" },
		{ id = "H235", kind = "chalet", cx = 16613, cz = 1604.3, fx = -1, fz = 0, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "S1e" },
		{ id = "H236", kind = "chalet", cx = 16908, cz = 1621, fx = -1, fz = 0, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "S2w" },
		{ id = "H237", kind = "chalet", cx = 16910.5, cz = 1583.9, fx = -0.98893, fz = -0.14836, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "S2w" },
		{ id = "H238", kind = "chalet", cx = 16937.12, cz = 1543.43, fx = -0.84077, fz = -0.5414, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "S2w" },
		{ id = "H239", kind = "chalet", cx = 16962.82, cz = 1494.88, fx = -0.88857, fz = -0.45873, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "S2w" },
		{ id = "H240", kind = "chalet", cx = 16806, cz = 1620, fx = 1, fz = 0, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "S2e" },
		{ id = "H241", kind = "chalet", cx = 16813.1, cz = 1572.57, fx = 0.98893, fz = 0.14836, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "S2e" },
		{ id = "H242", kind = "chalet", cx = 16678.77, cz = -815.44, fx = -0.99998, fz = -0.0062, w = 40, d = 36, y = 30, h = 45, st = 2, block = "U1a" },
		{ id = "H243", kind = "chalet", cx = 16667.05, cz = -759.28, fx = -0.97844, fz = -0.20655, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "U1a" },
		{ id = "H244", kind = "chalet", cx = 16653.45, cz = -713.63, fx = -0.95626, fz = -0.29251, w = 24, d = 28, y = 30, h = 30, st = 1, block = "U1a" },
		{ id = "H245", kind = "chalet", cx = 16641.7, cz = -662.57, fx = -0.95088, fz = -0.30956, w = 32, d = 36, y = 30, h = 32.5, st = 1, block = "U1a" },
		{ id = "H246", kind = "chalet", cx = 16627.25, cz = -618.59, fx = -0.94924, fz = -0.31456, w = 32, d = 36, y = 30, h = 32.5, st = 1, block = "U1a" },
		{ id = "H247", kind = "chalet", cx = 16611.92, cz = -581.22, fx = -0.95154, fz = -0.30754, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "U1a" },
		{ id = "H248", kind = "chalet", cx = 16580.69, cz = -380.04, fx = -0.99933, fz = 0.03661, w = 40, d = 36, y = 30, h = 45, st = 2, block = "U1a" },
		{ id = "H249", kind = "chalet", cx = 16587.36, cz = -326.11, fx = -0.98578, fz = 0.16806, w = 40, d = 36, y = 30, h = 45, st = 2, block = "U1a" },
		{ id = "H250", kind = "chalet", cx = 16596.46, cz = -282.25, fx = -0.96334, fz = 0.2683, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "U1a" },
		{ id = "H251", kind = "chalet", cx = 16610.78, cz = -231.14, fx = -0.95324, fz = 0.30222, w = 30, d = 32, y = 30, h = 41.9, st = 2, block = "U1a" },
		{ id = "H252", kind = "chalet", cx = 16629.98, cz = -181.67, fx = -0.94235, fz = 0.33464, w = 40, d = 36, y = 30, h = 45, st = 2, block = "U1a" },
		{ id = "H253", kind = "chalet", cx = 16648.05, cz = -127.61, fx = -0.94294, fz = 0.33295, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "U1a" },
		{ id = "H254", kind = "chalet", cx = 16665.89, cz = -77.09, fx = -0.956, fz = 0.29337, w = 32, d = 36, y = 30, h = 32.5, st = 1, block = "U1a" },
		{ id = "H255", kind = "chalet", cx = 16682.41, cz = -17.5, fx = -0.97097, fz = 0.23922, w = 40, d = 36, y = 30, h = 45, st = 2, block = "U1a" },
		{ id = "H256", kind = "chalet", cx = 16656.88, cz = 337.34, fx = -0.37509, fz = 0.92699, w = 24, d = 28, y = 30, h = 30, st = 1, block = "U1b" },
		{ id = "H257", kind = "chalet", cx = 16706, cz = 414.14, fx = -1, fz = 0, w = 40, d = 36, y = 30, h = 45, st = 2, block = "U1b" },
		{ id = "H258", kind = "chalet", cx = 16702, cz = 461.8, fx = -1, fz = 0, w = 24, d = 28, y = 30, h = 30, st = 1, block = "U1b" },
		{ id = "H259", kind = "chalet", cx = 16705, cz = 508.35, fx = -1, fz = 0, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "U1b" },
		{ id = "H260", kind = "chalet", cx = 16705, cz = 558.8, fx = -1, fz = 0, w = 28, d = 34, y = 30, h = 31.2, st = 1, block = "U1b" },
		{ id = "H261", kind = "chalet", cx = 16703, cz = 609.97, fx = -1, fz = 0, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "U1b" },
		{ id = "H262", kind = "chalet", cx = 16706, cz = 666.67, fx = -1, fz = 0, w = 40, d = 36, y = 30, h = 45, st = 2, block = "U1b" },
		{ id = "H263", kind = "chalet", cx = 16707, cz = 715.11, fx = -1, fz = 0, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "U1b" },
		{ id = "H264", kind = "chalet", cx = 16707, cz = 854.17, fx = -1, fz = 0, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "U1b" },
		{ id = "H265", kind = "chalet", cx = 16702, cz = 900.2, fx = -1, fz = 0, w = 24, d = 28, y = 30, h = 30, st = 1, block = "U1b" },
		{ id = "H266", kind = "chalet", cx = 16706, cz = 946.7, fx = -1, fz = 0, w = 32, d = 36, y = 30, h = 32.5, st = 1, block = "U1b" },
		{ id = "H267", kind = "chalet", cx = 16703, cz = 995.09, fx = -1, fz = 0, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "U1b" },
		{ id = "H268", kind = "chalet", cx = 16706, cz = 1045.22, fx = -1, fz = 0, w = 40, d = 36, y = 30, h = 45, st = 2, block = "U1b" },
		{ id = "H269", kind = "chalet", cx = 16703, cz = 1103.28, fx = -1, fz = 0, w = 26, d = 30, y = 30, h = 30.6, st = 1, block = "U1b" },
		{ id = "H270", kind = "chalet", cx = 16707, cz = 1148.47, fx = -1, fz = 0, w = 34, d = 38, y = 30, h = 43.1, st = 2, block = "U1b" },
		{ id = "H271", kind = "chalet", cx = 16706.25, cz = 1209.74, fx = -0.98495, fz = -0.17282, w = 36, d = 40, y = 30, h = 43.7, st = 2, block = "U1b" },
		{ id = "H272", kind = "chalet", cx = 17052.4, cz = -827.25, fx = -0.99595, fz = 0.08992, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "U2a" },
		{ id = "H273", kind = "chalet", cx = 17049.52, cz = -766.82, fx = -0.99009, fz = -0.14046, w = 40, d = 36, y = 60, h = 45, st = 2, block = "U2a" },
		{ id = "H274", kind = "chalet", cx = 17039.85, cz = -721.54, fx = -0.98767, fz = -0.15658, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "U2a" },
		{ id = "H275", kind = "chalet", cx = 17032.41, cz = -676.03, fx = -0.98612, fz = -0.16606, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "U2a" },
		{ id = "H276", kind = "chalet", cx = 17023.15, cz = -627.54, fx = -0.9857, fz = -0.16849, w = 24, d = 28, y = 60, h = 30, st = 1, block = "U2a" },
		{ id = "H277", kind = "chalet", cx = 17016.49, cz = -587.17, fx = -0.98835, fz = -0.15223, w = 24, d = 28, y = 60, h = 30, st = 1, block = "U2a" },
		{ id = "H278", kind = "chalet", cx = 17014.29, cz = -544.96, fx = -0.99099, fz = -0.13393, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "U2a" },
		{ id = "H279", kind = "chalet", cx = 17010.15, cz = -493.66, fx = -0.9968, fz = -0.0799, w = 36, d = 40, y = 60, h = 43.7, st = 2, block = "U2a" },
		{ id = "H280", kind = "chalet", cx = 17003.64, cz = -340.78, fx = -0.99797, fz = 0.06369, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "U2a" },
		{ id = "H281", kind = "chalet", cx = 17011.88, cz = -292.47, fx = -0.99173, fz = 0.12832, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "U2a" },
		{ id = "H282", kind = "chalet", cx = 17017.38, cz = -248.05, fx = -0.98811, fz = 0.15376, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "U2a" },
		{ id = "H283", kind = "chalet", cx = 17025.65, cz = -206.71, fx = -0.98255, fz = 0.18598, w = 32, d = 36, y = 60, h = 32.5, st = 1, block = "U2a" },
		{ id = "H284", kind = "chalet", cx = 17029.09, cz = -167.35, fx = -0.98145, fz = 0.19174, w = 24, d = 28, y = 60, h = 30, st = 1, block = "U2a" },
		{ id = "H285", kind = "chalet", cx = 17044.18, cz = -121.2, fx = -0.98174, fz = 0.19024, w = 36, d = 40, y = 60, h = 43.7, st = 2, block = "U2a" },
		{ id = "H286", kind = "chalet", cx = 17053.11, cz = -67.97, fx = -0.98618, fz = 0.16565, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "U2a" },
		{ id = "H287", kind = "chalet", cx = 17061.81, cz = -12.61, fx = -0.99104, fz = 0.13359, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "U2a" },
		{ id = "H288", kind = "chalet", cx = 17049.3, cz = 357.85, fx = -0.91524, fz = 0.40292, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "U2b" },
		{ id = "H289", kind = "chalet", cx = 17051.07, cz = 423.09, fx = -0.98252, fz = -0.18615, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "U2b" },
		{ id = "H290", kind = "chalet", cx = 17043.23, cz = 467.97, fx = -0.97328, fz = -0.22961, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "U2b" },
		{ id = "H291", kind = "chalet", cx = 17031.87, cz = 520.43, fx = -0.96506, fz = -0.26201, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "U2b" },
		{ id = "H292", kind = "chalet", cx = 17015.78, cz = 568.15, fx = -0.96466, fz = -0.26349, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "U2b" },
		{ id = "H293", kind = "chalet", cx = 17002.88, cz = 620.34, fx = -0.97149, fz = -0.23706, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "U2b" },
		{ id = "H294", kind = "chalet", cx = 16993.44, cz = 664.69, fx = -0.97775, fz = -0.20977, w = 40, d = 36, y = 60, h = 45, st = 2, block = "U2b" },
		{ id = "H295", kind = "chalet", cx = 16983.98, cz = 714.1, fx = -0.98477, fz = -0.17386, w = 40, d = 36, y = 60, h = 45, st = 2, block = "U2b" },
		{ id = "H296", kind = "chalet", cx = 16988.77, cz = 906.09, fx = -0.98622, fz = 0.16543, w = 36, d = 40, y = 60, h = 43.7, st = 2, block = "U2b" },
		{ id = "H297", kind = "chalet", cx = 16991.4, cz = 946.02, fx = -0.97995, fz = 0.19925, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "U2b" },
		{ id = "H298", kind = "chalet", cx = 17002.61, cz = 985.92, fx = -0.97085, fz = 0.23969, w = 28, d = 34, y = 60, h = 31.2, st = 1, block = "U2b" },
		{ id = "H299", kind = "chalet", cx = 17017.03, cz = 1031.37, fx = -0.9694, fz = 0.2455, w = 36, d = 40, y = 60, h = 43.7, st = 2, block = "U2b" },
		{ id = "H300", kind = "chalet", cx = 17024.83, cz = 1083.11, fx = -0.97042, fz = 0.24144, w = 26, d = 30, y = 60, h = 30.6, st = 1, block = "U2b" },
		{ id = "H301", kind = "chalet", cx = 17038.27, cz = 1122.69, fx = -0.9737, fz = 0.22784, w = 34, d = 38, y = 60, h = 43.1, st = 2, block = "U2b" },
		{ id = "H302", kind = "chalet", cx = 17044.5, cz = 1167.3, fx = -0.98723, fz = 0.15932, w = 30, d = 32, y = 60, h = 41.9, st = 2, block = "U2b" },
		{ id = "H303", kind = "chalet", cx = 17252, cz = -903, fx = 1, fz = 0, w = 24, d = 28, y = 90, h = 30, st = 1, block = "R3" },
		{ id = "H304", kind = "chalet", cx = 17248, cz = -862.16, fx = 1, fz = 0, w = 32, d = 36, y = 90, h = 32.5, st = 1, block = "R3" },
		{ id = "H305", kind = "chalet", cx = 17249, cz = -809.59, fx = 1, fz = 0, w = 28, d = 34, y = 90, h = 31.2, st = 1, block = "R3" },
		{ id = "H306", kind = "chalet", cx = 17252, cz = -758.29, fx = 1, fz = 0, w = 24, d = 28, y = 90, h = 30, st = 1, block = "R3" },
		{ id = "H307", kind = "chalet", cx = 17251, cz = -714.42, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H308", kind = "chalet", cx = 17252, cz = -671.88, fx = 1, fz = 0, w = 24, d = 28, y = 90, h = 30, st = 1, block = "R3" },
		{ id = "H309", kind = "chalet", cx = 17246, cz = -629.51, fx = 1, fz = 0, w = 36, d = 40, y = 90, h = 43.7, st = 2, block = "R3" },
		{ id = "H310", kind = "chalet", cx = 17248, cz = -568.16, fx = 1, fz = 0, w = 40, d = 36, y = 90, h = 45, st = 2, block = "R3" },
		{ id = "H311", kind = "chalet", cx = 17248, cz = -519.02, fx = 1, fz = 0, w = 32, d = 36, y = 90, h = 32.5, st = 1, block = "R3" },
		{ id = "H312", kind = "chalet", cx = 17251, cz = -471.32, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H313", kind = "chalet", cx = 17247, cz = -424.59, fx = 1, fz = 0, w = 34, d = 38, y = 90, h = 43.1, st = 2, block = "R3" },
		{ id = "H314", kind = "chalet", cx = 17251, cz = -375.03, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H315", kind = "chalet", cx = 17249, cz = -332.07, fx = 1, fz = 0, w = 28, d = 34, y = 90, h = 31.2, st = 1, block = "R3" },
		{ id = "H316", kind = "chalet", cx = 17248, cz = -286.8, fx = 1, fz = 0, w = 32, d = 36, y = 90, h = 32.5, st = 1, block = "R3" },
		{ id = "H317", kind = "chalet", cx = 17252, cz = -239.02, fx = 1, fz = 0, w = 24, d = 28, y = 90, h = 30, st = 1, block = "R3" },
		{ id = "H318", kind = "chalet", cx = 17252, cz = -201.25, fx = 1, fz = 0, w = 24, d = 28, y = 90, h = 30, st = 1, block = "R3" },
		{ id = "H319", kind = "chalet", cx = 17247, cz = -160.09, fx = 1, fz = 0, w = 34, d = 38, y = 90, h = 43.1, st = 2, block = "R3" },
		{ id = "H320", kind = "chalet", cx = 17251, cz = -108.39, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H321", kind = "chalet", cx = 17248, cz = -57.18, fx = 1, fz = 0, w = 40, d = 36, y = 90, h = 45, st = 2, block = "R3" },
		{ id = "H322", kind = "chalet", cx = 17246, cz = -7.35, fx = 1, fz = 0, w = 36, d = 40, y = 90, h = 43.7, st = 2, block = "R3" },
		{ id = "H323", kind = "chalet", cx = 17247, cz = 44.98, fx = 1, fz = 0, w = 34, d = 38, y = 90, h = 43.1, st = 2, block = "R3" },
		{ id = "H324", kind = "chalet", cx = 17250, cz = 303, fx = 1, fz = 0, w = 30, d = 32, y = 90, h = 41.9, st = 2, block = "R3" },
		{ id = "H325", kind = "chalet", cx = 17251, cz = 349.64, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H326", kind = "chalet", cx = 17252, cz = 389.38, fx = 1, fz = 0, w = 24, d = 28, y = 90, h = 30, st = 1, block = "R3" },
		{ id = "H327", kind = "chalet", cx = 17251, cz = 428.64, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H328", kind = "chalet", cx = 17251, cz = 467.93, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H329", kind = "chalet", cx = 17252, cz = 515.28, fx = 1, fz = 0, w = 24, d = 28, y = 90, h = 30, st = 1, block = "R3" },
		{ id = "H330", kind = "chalet", cx = 17248, cz = 560.82, fx = 1, fz = 0, w = 32, d = 36, y = 90, h = 32.5, st = 1, block = "R3" },
		{ id = "H331", kind = "chalet", cx = 17251, cz = 613.71, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H332", kind = "chalet", cx = 17251, cz = 653.75, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H333", kind = "chalet", cx = 17251, cz = 702.43, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H334", kind = "chalet", cx = 17248, cz = 848.19, fx = 1, fz = 0, w = 32, d = 36, y = 90, h = 32.5, st = 1, block = "R3" },
		{ id = "H335", kind = "chalet", cx = 17251, cz = 892.56, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H336", kind = "chalet", cx = 17249, cz = 940.55, fx = 1, fz = 0, w = 28, d = 34, y = 90, h = 31.2, st = 1, block = "R3" },
		{ id = "H337", kind = "chalet", cx = 17247, cz = 981.93, fx = 1, fz = 0, w = 34, d = 38, y = 90, h = 43.1, st = 2, block = "R3" },
		{ id = "H338", kind = "chalet", cx = 17248, cz = 1027.98, fx = 1, fz = 0, w = 32, d = 36, y = 90, h = 32.5, st = 1, block = "R3" },
		{ id = "H339", kind = "chalet", cx = 17248, cz = 1086.02, fx = 1, fz = 0, w = 40, d = 36, y = 90, h = 45, st = 2, block = "R3" },
		{ id = "H340", kind = "chalet", cx = 17249, cz = 1141.19, fx = 1, fz = 0, w = 28, d = 34, y = 90, h = 31.2, st = 1, block = "R3" },
		{ id = "H341", kind = "chalet", cx = 17251, cz = 1178.59, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H342", kind = "chalet", cx = 17251, cz = 1224.64, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H343", kind = "chalet", cx = 17251, cz = 1273.49, fx = 1, fz = 0, w = 26, d = 30, y = 90, h = 30.6, st = 1, block = "R3" },
		{ id = "H344", kind = "pack", cx = 15842.05, cz = -901.95, fx = -1, fz = 0, w = 96.09, d = 96.09, y = 0, h = 78.1, model = "building_01", scale = 0.668, block = "C" },
		{ id = "H345", kind = "pack", cx = 15842.14, cz = -786.81, fx = -1, fz = 0, w = 96.27, d = 96.27, y = 0, h = 78.3, model = "building_01", scale = 0.669, block = "C" },
		{ id = "H346", kind = "pack", cx = 15838.06, cz = -671.25, fx = -1, fz = 0, w = 88.12, d = 88.12, y = 0, h = 49.9, model = "building_02", scale = 0.631, block = "C" },
		{ id = "H347", kind = "pack", cx = 15829.93, cz = -383.2, fx = -1, fz = 0, w = 121.26, d = 71.87, y = 0, h = 52.1, model = "building_03", scale = 0.659, block = "C" },
		{ id = "H348", kind = "pack", cx = 15828.75, cz = -98.04, fx = -1, fz = 0, w = 117.26, d = 69.49, y = 0, h = 50.4, model = "building_03", scale = 0.638, block = "C" },
		{ id = "H349", kind = "pack", cx = 15841.07, cz = 27.56, fx = -1, fz = 0, w = 94.14, d = 94.14, y = 0, h = 53.3, model = "building_02", scale = 0.674, block = "C" },
		{ id = "H350", kind = "pack", cx = 15847.14, cz = 462.71, fx = -1, fz = 0, w = 78.06, d = 106.27, y = 0, h = 117.4, model = "building_07", scale = 0.656, block = "C" },
		{ id = "H351", kind = "pack", cx = 15839.95, cz = 835.25, fx = -1, fz = 0, w = 91.9, d = 91.9, y = 0, h = 74.7, model = "building_01", scale = 0.639, block = "C" },
		{ id = "H352", kind = "pack", cx = 15835.83, cz = 1116.09, fx = -1, fz = 0, w = 154.44, d = 83.65, y = 0, h = 66.7, model = "building_12", scale = 0.638, block = "C" },
		{ id = "H353", kind = "pack", cx = 15837.94, cz = 1261.05, fx = -1, fz = 0, w = 87.89, d = 87.89, y = 0, h = 49.7, model = "building_02", scale = 0.63, block = "C" },
		{ id = "H354", kind = "pack", cx = 15830.47, cz = 1478.34, fx = -1, fz = 0, w = 123.07, d = 72.94, y = 0, h = 52.9, model = "building_03", scale = 0.669, block = "C" },
		{ id = "H355", kind = "pack", cx = 15839.18, cz = 1641.26, fx = -1, fz = 0, w = 166.84, d = 90.36, y = 0, h = 72, model = "building_12", scale = 0.689, block = "C" },
		{ id = "H356", kind = "pack", cx = 16104.82, cz = -1285.65, fx = 0.95958, fz = 0.28145, w = 99.07, d = 99.07, y = 0, h = 80.6, model = "building_01", scale = 0.689, block = "C" },
		{ id = "H357", kind = "pack", cx = 16098.98, cz = -1123.82, fx = 0.97889, fz = -0.20437, w = 90.17, d = 90.17, y = 0, h = 73.3, model = "building_01", scale = 0.627, block = "C" },
		{ id = "H358", kind = "pack", cx = 16115.56, cz = -879.96, fx = 0.99854, fz = 0.05396, w = 96.31, d = 96.31, y = 0, h = 78.3, model = "building_01", scale = 0.669, block = "C" },
		{ id = "H359", kind = "pack", cx = 16065.87, cz = -578.63, fx = 0.98685, fz = 0.16161, w = 174.09, d = 94.35, y = 0, h = 69.4, model = "building_09", scale = 0.664, block = "C" },
		{ id = "H360", kind = "pack", cx = 16051.14, cz = -302.47, fx = 0.99547, fz = -0.09513, w = 98.38, d = 98.38, y = 0, h = 80, model = "building_01", scale = 0.684, block = "C" },
		{ id = "H361", kind = "pack", cx = 16108.69, cz = -40.93, fx = 0.9824, fz = -0.1868, w = 122.15, d = 72.4, y = 0, h = 52.5, model = "building_03", scale = 0.664, block = "C" },
		{ id = "H362", kind = "pack", cx = 16109.91, cz = 77.96, fx = 0.9963, fz = -0.08595, w = 76.76, d = 104.5, y = 0, h = 115.5, model = "building_07", scale = 0.645, block = "C" },
		{ id = "H363", kind = "pack", cx = 16115.65, cz = 298.2, fx = 0.99703, fz = 0.07696, w = 95.11, d = 95.11, y = 0, h = 77.3, model = "building_01", scale = 0.661, block = "C" },
		{ id = "H364", kind = "pack", cx = 16093.46, cz = 397.69, fx = 0.97537, fz = 0.22059, w = 76.71, d = 104.43, y = 0, h = 115.4, model = "building_07", scale = 0.645, block = "C" },
		{ id = "H365", kind = "pack", cx = 16072.33, cz = 493.64, fx = 0.96138, fz = 0.27521, w = 95.16, d = 95.16, y = 0, h = 53.9, model = "building_02", scale = 0.682, block = "C" },
		{ id = "H366", kind = "pack", cx = 16040.78, cz = 613.42, fx = 0.9737, fz = 0.22782, w = 94.54, d = 94.54, y = 0, h = 76.9, model = "building_01", scale = 0.657, block = "C" },
		{ id = "H367", kind = "pack", cx = 16025.95, cz = 874.11, fx = 0.99137, fz = -0.13108, w = 89.89, d = 89.89, y = 0, h = 73.1, model = "building_01", scale = 0.625, block = "C" },
		{ id = "H368", kind = "pack", cx = 16110.9, cz = 1494.2, fx = 0.92987, fz = 0.36789, w = 118.76, d = 70.39, y = 0, h = 51, model = "building_03", scale = 0.646, block = "C" },
		{ id = "H369", kind = "pack", cx = 16096.89, cz = 1672.84, fx = 0.93132, fz = -0.36419, w = 94.55, d = 94.55, y = 0, h = 76.9, model = "building_01", scale = 0.657, block = "C" },
		{ id = "H370", kind = "chalet", cx = 16149.22, cz = 1730.87, fx = 0.9938, fz = -0.11116, w = 26, d = 30, y = 0, h = 40.6, st = 2, block = "C" },
		{ id = "H371", kind = "pack", cx = 15932.5, cz = -1300.23, fx = 0, fz = -1, w = 168.99, d = 91.53, y = 0, h = 73, model = "building_12", scale = 0.698, block = "C" },
		{ id = "H372", kind = "pack", cx = 15880, cz = -1065.62, fx = 0, fz = 1, w = 172.01, d = 93.23, y = 0, h = 68.6, model = "building_09", scale = 0.657, block = "C" },
		{ id = "H373", kind = "chalet", cx = 16121.47, cz = -1036, fx = 0, fz = 1, w = 28, d = 34, y = 0, h = 41.2, st = 2, block = "C" },
		{ id = "H374", kind = "pack", cx = 15948.26, cz = -904.74, fx = 0, fz = -1, w = 92.52, d = 92.52, y = 0, h = 52.4, model = "building_02", scale = 0.663, block = "C" },
		{ id = "H375", kind = "pack", cx = 15949.63, cz = 1315.66, fx = 0, fz = 1, w = 119.26, d = 70.68, y = 0, h = 51.2, model = "building_03", scale = 0.648, block = "C" },
		{ id = "H376", kind = "chalet", cx = 16137.19, cz = 1332, fx = 0, fz = 1, w = 34, d = 38, y = 0, h = 43.1, st = 2, block = "C" },
		{ id = "H377", kind = "pack", cx = 15960.26, cz = 1466.84, fx = 0, fz = -1, w = 176.53, d = 95.67, y = 0, h = 70.4, model = "building_09", scale = 0.674, block = "C" },
		{ id = "H378", kind = "chalet", cx = 15814.55, cz = -539.02, fx = 0.19243, fz = -0.98131, w = 24, d = 28, y = 0, h = 40, st = 2, block = "C" },
		{ id = "H379", kind = "pack", cx = 15934.04, cz = -255.82, fx = -0.21757, fz = 0.97604, w = 89.42, d = 89.42, y = 0, h = 72.7, model = "building_01", scale = 0.622, block = "C" },
		{ id = "H380", kind = "chalet", cx = 15840.97, cz = -245.09, fx = -0.1198, fz = 0.9928, w = 32, d = 36, y = 0, h = 42.5, st = 2, block = "C" },
		{ id = "H381", kind = "pack", cx = 15994.58, cz = -75, fx = 0.21756, fz = -0.97605, w = 96.51, d = 96.51, y = 0, h = 54.6, model = "building_02", scale = 0.691, block = "C" },
		{ id = "H382", kind = "pack", cx = 15920.53, cz = 568.57, fx = -0.68434, fz = 0.72916, w = 89.74, d = 89.74, y = 0, h = 73, model = "building_01", scale = 0.624, block = "C" },
		{ id = "H383", kind = "chalet", cx = 15841.14, cz = 942.86, fx = -0.1877, fz = 0.98223, w = 30, d = 32, y = 0, h = 41.9, st = 2, block = "C" },
		{ id = "H384", kind = "pack", cx = 16019.66, cz = 1140.36, fx = 0.27454, fz = -0.96158, w = 173.83, d = 94.21, y = 0, h = 69.3, model = "building_09", scale = 0.663, block = "C" },
	}
	ZE.trees = {
		{ "Pine2", 16628, 722, 0.62, 30.8, "paving" },
		{ "Pine1", 16246.06, -668.58, 0.32, 0.6, "paving" },
		{ "Pine1", 16258.75, -44.51, 0.317, 0, "ground" },
		{ "Pine1", 16248.27, -44.01, 0.316, 0, "ground" },
		{ "Pine2", 16269.1, -25.75, 0.309, 0, "ground" },
		{ "Pine1", 16404.86, -185.39, 0.34, 30, "ground" },
		{ "Pine1", 16436.03, -94.28, 0.34, 30, "ground" },
		{ "Pine1", 16609.84, -446.76, 0.32, 30.6, "paving" },
		{ "Pine2", 16717.49, 794.94, 0.369, 30, "ground" },
		{ "Pine1", 16711.1, 792.42, 0.373, 30, "ground" },
		{ "Pine2", 16707.61, 809.77, 0.313, 30, "ground" },
		{ "Pine2", 16709.55, 801, 0.314, 30, "ground" },
		{ "Pine1", 17004.9, 838.81, 0.32, 60.6, "paving" },
		{ "Pine1", 17001.61, -418.63, 0.36, 60, "ground" },
		{ "Pine2", 17004.68, -425.34, 0.316, 60, "ground" },
		{ "Pine1", 17037.25, -372.45, 0.325, 60, "ground" },
		{ "Pine1", 17017.04, -384.23, 0.344, 60, "ground" },
		{ "Pine2", 17016.24, -436, 0.344, 60, "ground" },
		{ "Pine1", 17221, 821, 0.32, 90.6, "paving" },
		{ "Pine1", 15847, -1167, 0.32, 0.6, "paving" },
		{ "Pine1", 15851.95, 730.17, 0.32, 0.6, "paving" },
		{ "Pine2", 15918.56, -436.34, 0.319, 0, "ground" },
		{ "Pine2", 15911.94, -418.2, 0.402, 0, "ground" },
		{ "Pine1", 15914.53, -432.16, 0.416, 0, "ground" },
		{ "Pine1", 15919.63, -437.58, 0.308, 0, "ground" },
		{ "Pine2", 16327.33, 446.97, 0.343, 0, "ground" },
		{ "Pine1", 16314.37, 449.73, 0.359, 0, "ground" },
		{ "Pine1", 16309.24, 431.46, 0.404, 0, "ground" },
		{ "Pine2", 16379.45, 421.16, 0.361, 0, "ground" },
		{ "Pine1", 16740.64, -1222.33, 0.389, 30, "ground" },
		{ "Pine2", 16737.84, -1190.35, 0.309, 30, "ground" },
		{ "Pine2", 16715.79, -1250.87, 0.312, 30, "ground" },
		{ "Pine1", 16705.71, -1231.44, 0.401, 30, "ground" },
		{ "Pine2", 16722.33, -1224.75, 0.4, 30, "ground" },
		{ "Pine1", 16724.04, 1568.45, 0.351, 30, "ground" },
		{ "Pine2", 16737.47, 1607.17, 0.364, 30, "ground" },
		{ "Pine2", 16725.53, 1611.7, 0.335, 30, "ground" },
		{ "Pine2", 16719.59, 1546.69, 0.364, 30, "ground" },
		{ "Pine1", 16977.01, 1450.89, 0.378, 60, "ground" },
		{ "Pine1", 15860.23, -276, 0.4, 0, "ground" },
		{ "Pine2", 15869.63, 1736.51, 0.329, 0, "ground" },
		{ "Pine1", 15900.51, -655.14, 0.364, 0, "ground" },
		{ "Pine2", 15895.52, -75.28, 0.389, 0, "ground" },
		{ "Pine2", 15913.52, 839.08, 0.405, 0, "ground" },
		{ "Pine2", 15896.77, 1229.48, 0.32, 0, "ground" },
		{ "Pine1", 15983.67, -605.28, 0.393, 0, "ground" },
		{ "Pine2", 15968.69, 873.9, 0.409, 0, "ground" },
		{ "Pine2", 15977.93, 1527.33, 0.44, 0, "ground" },
		{ "Pine1", 16014.89, 335.09, 0.35, 0, "ground" },
		{ "Pine1", 16012.19, 1215.48, 0.46, 0, "ground" },
		{ "Pine1", 16053.03, -750.2, 0.35, 0, "ground" },
		{ "Pine2", 16034.39, 983.86, 0.452, 0, "ground" },
		{ "Pine1", 16076.44, -779.37, 0.343, 0, "ground" },
		{ "Pine2", 16141.61, 130.85, 0.333, 0, "ground" },
		{ "Pine2", 16210.92, -451.23, 0.338, 4.11, "ground" },
		{ "Pine2", 16211.79, -134.83, 0.379, 4.71, "ground" },
		{ "Pine1", 16209.45, 502.49, 0.339, 0.35, "ground" },
		{ "Pine2", 16204.8, 939.42, 0.302, 0, "ground" },
		{ "Pine1", 16209.01, 1844.53, 0.38, 0.02, "ground" },
		{ "Pine1", 16239.61, -581.17, 0.323, 0, "ground" },
		{ "Pine2", 16251.87, -301.26, 0.433, 7.5, "ground" },
		{ "Pine1", 16249.51, -142.39, 0.328, 13.6, "ground" },
		{ "Pine2", 16247.72, 499.05, 0.362, 0.61, "ground" },
		{ "Pine1", 16250.33, 700.65, 0.397, 8.6, "ground" },
		{ "Pine2", 16243.33, 805.89, 0.333, 7.75, "ground" },
		{ "Pine2", 16248.69, 927.39, 0.41, 0, "ground" },
		{ "Pine2", 16256.11, 1431.72, 0.388, 0.85, "ground" },
		{ "Pine1", 16238.84, 1770.34, 0.448, 0.16, "ground" },
		{ "Pine2", 16234.91, 1894.24, 0.381, 0.26, "ground" },
		{ "Pine1", 16271.5, -1393.25, 0.401, 0.59, "ground" },
		{ "Pine1", 16274.95, -1155.3, 0.357, 0, "ground" },
		{ "Pine1", 16271.51, -452.28, 0.405, 15.02, "ground" },
		{ "Pine1", 16282.72, 75.9, 0.446, 0, "ground" },
		{ "Pine2", 16280.22, 294.9, 0.386, 0.43, "ground" },
		{ "Pine2", 16283, 1419.34, 0.348, 3.67, "ground" },
		{ "Pine2", 16317.3, -1465.56, 0.335, 2.85, "ground" },
		{ "Pine1", 16303.96, -949.22, 0.3, 5.77, "ground" },
		{ "Pine1", 16318.85, -854.19, 0.399, 0, "ground" },
		{ "Pine1", 16317.83, -651.53, 0.316, 0, "ground" },
		{ "Pine2", 16320.46, -141.15, 0.392, 21.88, "ground" },
		{ "Pine2", 16322.62, -5.15, 0.408, 0, "ground" },
		{ "Pine2", 16303.23, 1665.45, 0.357, 0, "ground" },
		{ "Pine1", 16320.07, 1764.06, 0.44, 2.36, "ground" },
		{ "Pine1", 16306.86, 1807.98, 0.449, 2.38, "ground" },
		{ "Pine1", 16324.88, 1827.96, 0.305, 3.21, "ground" },
		{ "Pine2", 16340.2, -1598.35, 0.322, 4.01, "ground" },
		{ "Pine2", 16345.56, -1556.18, 0.347, 4.31, "ground" },
		{ "Pine1", 16347.2, -1300.6, 0.46, 0, "ground" },
		{ "Pine1", 16338.06, -1256.04, 0.427, 0, "ground" },
		{ "Pine2", 16343.63, -1147.38, 0.32, 0, "ground" },
		{ "Pine2", 16355.41, -1047.63, 0.449, 10.36, "ground" },
		{ "Pine2", 16343.37, -854.86, 0.446, 0, "ground" },
		{ "Pine2", 16341.74, -714.02, 0.389, 0, "ground" },
		{ "Pine1", 16354.62, -692.57, 0.422, 0, "ground" },
		{ "Pine2", 16340.31, -136.06, 0.346, 26.73, "ground" },
		{ "Pine1", 16352.8, 98.59, 0.437, 8.43, "ground" },
		{ "Pine1", 16337.87, 480.34, 0.327, 0, "ground" },
		{ "Pine1", 16338.87, 939.33, 0.4, 0, "ground" },
		{ "Pine2", 16351.86, 988.73, 0.367, 0, "ground" },
		{ "Pine2", 16337.96, 1165.65, 0.414, 0, "ground" },
		{ "Pine1", 16345.37, 1491.09, 0.397, 7.89, "ground" },
		{ "Pine1", 16339.73, 1705.82, 0.365, 2.25, "ground" },
		{ "Pine2", 16349.86, 1765.83, 0.393, 4.03, "ground" },
		{ "Pine1", 16359.93, 1858.74, 0.425, 5.16, "ground" },
		{ "Pine2", 16386.07, -785.91, 0.371, 0, "ground" },
		{ "Pine1", 16392.27, -749.66, 0.455, 0, "ground" },
		{ "Pine1", 16371.41, -653.05, 0.368, 0, "ground" },
		{ "Pine1", 16381.18, 246.01, 0.381, 13.72, "ground" },
		{ "Pine1", 16382.36, 292.72, 0.331, 13.34, "ground" },
		{ "Pine1", 16370.76, 502.26, 0.308, 28.88, "ground" },
		{ "Pine2", 16376.62, 1056.72, 0.324, 0, "ground" },
		{ "Pine1", 16371.17, 1164.75, 0.37, 0, "ground" },
		{ "Pine1", 16380.34, 1792.68, 0.382, 6.4, "ground" },
		{ "Pine1", 16414.53, -1419.54, 0.377, 8.93, "ground" },
		{ "Pine2", 16404.17, -1385.73, 0.453, 7.99, "ground" },
		{ "Pine2", 16423.63, -944.9, 0.438, 19.43, "ground" },
		{ "Pine2", 16411.6, 281.01, 0.413, 18.18, "ground" },
		{ "Pine2", 16404.02, 399.43, 0.315, 0, "ground" },
		{ "Pine2", 16412.67, 1182.05, 0.334, 0, "ground" },
		{ "Pine1", 16424.29, 1461.88, 0.419, 20.96, "ground" },
		{ "Pine1", 16404.36, 1767.09, 0.417, 7.96, "ground" },
		{ "Pine2", 16413.44, 1867.49, 0.433, 8.85, "ground" },
		{ "Pine2", 16452.44, -1533.77, 0.336, 12.05, "ground" },
		{ "Pine2", 16441.42, -945.1, 0.424, 21.6, "ground" },
		{ "Pine2", 16444.68, 1301.78, 0.323, 24.14, "ground" },
		{ "Pine2", 16444.33, 1755.64, 0.392, 11.49, "ground" },
		{ "Pine1", 16484.43, -1555.81, 0.33, 14.94, "ground" },
		{ "Pine1", 16478.65, -1531.57, 0.431, 14.4, "ground" },
		{ "Pine2", 16480.76, 303.43, 0.384, 27.97, "ground" },
		{ "Pine2", 16474.09, 1422.51, 0.422, 24.56, "ground" },
		{ "Pine1", 16491.55, 1687.48, 0.423, 17.01, "ground" },
		{ "Pine1", 16488.16, 1772.15, 0.397, 15.59, "ground" },
		{ "Pine2", 16484.37, 1843.44, 0.377, 14.93, "ground" },
		{ "Pine1", 16529.27, -1570.38, 0.434, 19.36, "ground" },
		{ "Pine1", 16506.24, 135.25, 0.33, 28.29, "ground" },
		{ "Pine2", 16514.39, 1845.13, 0.317, 17.85, "ground" },
		{ "Pine1", 16556.8, 973.47, 0.394, 30, "ground" },
		{ "Pine1", 16582.74, 644.35, 0.453, 30, "ground" },
		{ "Pine2", 16590.78, 959.61, 0.394, 30, "ground" },
		{ "Pine1", 16587.62, 1050.61, 0.452, 30, "ground" },
		{ "Pine1", 16621.07, -366.17, 0.364, 30, "ground" },
		{ "Pine1", 16620.61, 417.07, 0.332, 30, "ground" },
		{ "Pine1", 16626.12, 512.84, 0.433, 30, "ground" },
		{ "Pine1", 16626.37, 918.71, 0.445, 30, "ground" },
		{ "Pine2", 16620.49, 1049.76, 0.458, 30, "ground" },
		{ "Pine2", 16613.68, 1805.79, 0.408, 35.06, "ground" },
		{ "Pine1", 16654.38, -1507.25, 0.425, 40.41, "ground" },
		{ "Pine2", 16665.74, -1330.66, 0.422, 34.13, "ground" },
		{ "Pine2", 16660.72, -1303.7, 0.363, 30, "ground" },
		{ "Pine1", 16656.07, -1130.5, 0.353, 30, "ground" },
		{ "Pine2", 16658.17, -923.08, 0.37, 33.74, "ground" },
		{ "Pine1", 16665.1, -857.65, 0.3, 30, "ground" },
		{ "Pine2", 16660.08, -620.13, 0.338, 30, "ground" },
		{ "Pine1", 16642.11, -550.13, 0.456, 30, "ground" },
		{ "Pine1", 16665.21, -312.03, 0.349, 30, "ground" },
		{ "Pine2", 16654.1, -270.54, 0.45, 30, "ground" },
		{ "Pine2", 16651.08, 1426.19, 0.36, 34.66, "ground" },
		{ "Pine2", 16656.01, 1525.41, 0.371, 30, "ground" },
		{ "Pine1", 16694.56, -1607.12, 0.454, 38.22, "ground" },
		{ "Pine1", 16698.42, -1407.33, 0.419, 38.37, "ground" },
		{ "Pine2", 16693.97, -1290.26, 0.301, 30, "ground" },
		{ "Pine2", 16684.76, -1235.87, 0.327, 30, "ground" },
		{ "Pine1", 16689.1, -1091.1, 0.353, 36.27, "ground" },
		{ "Pine1", 16683.78, -1064.94, 0.327, 35.65, "ground" },
		{ "Pine2", 16689.7, -781.63, 0.321, 30, "ground" },
		{ "Pine2", 16699.34, -642.83, 0.331, 30, "ground" },
		{ "Pine2", 16679.82, -143.01, 0.395, 30, "ground" },
		{ "Pine2", 16688.14, 292.18, 0.44, 34.54, "ground" },
		{ "Pine1", 16685.06, 1293.96, 0.389, 35.3, "ground" },
		{ "Pine2", 16681.36, 1471.77, 0.329, 34.8, "ground" },
		{ "Pine1", 16684.73, 1837.65, 0.355, 39.63, "ground" },
		{ "Pine1", 16715.45, -875.94, 0.304, 40.37, "ground" },
		{ "Pine2", 16726.73, -682.95, 0.307, 30, "ground" },
		{ "Pine2", 16732.4, -647.57, 0.417, 30, "ground" },
		{ "Pine2", 16717.41, -513.15, 0.409, 30, "ground" },
		{ "Pine2", 16713.84, 1520.62, 0.313, 30, "ground" },
		{ "Pine1", 16725.91, 1656.49, 0.457, 30, "ground" },
		{ "Pine1", 16716.28, 1838.99, 0.384, 42.65, "ground" },
		{ "Pine1", 16725.17, 1857.6, 0.319, 42.1, "ground" },
		{ "Pine2", 16750.44, -643.64, 0.349, 30, "ground" },
		{ "Pine2", 16759.01, -618.72, 0.376, 30, "ground" },
		{ "Pine2", 16754.51, -518.06, 0.435, 30, "ground" },
		{ "Pine2", 16757.21, -279.65, 0.436, 30, "ground" },
		{ "Pine1", 16753.79, -110.15, 0.346, 30, "ground" },
		{ "Pine1", 16747.16, 64.53, 0.358, 30, "ground" },
		{ "Pine1", 16758.3, 415.52, 0.427, 30, "ground" },
		{ "Pine2", 16765.9, 538.94, 0.332, 30, "ground" },
		{ "Pine1", 16753.1, 610.82, 0.387, 30, "ground" },
		{ "Pine2", 16765.48, 1189.19, 0.414, 30, "ground" },
		{ "Pine2", 16755.36, 1721.24, 0.436, 45.95, "ground" },
		{ "Pine1", 16753.03, 1864.45, 0.396, 45.38, "ground" },
		{ "Pine1", 16765.87, 1902.82, 0.417, 46.95, "ground" },
		{ "Pine1", 16795.23, -1528.88, 0.443, 50.36, "ground" },
		{ "Pine2", 16793.22, -1052.89, 0.359, 52.65, "ground" },
		{ "Pine2", 16791.39, -724.86, 0.399, 30, "ground" },
		{ "Pine1", 16786.18, -683.72, 0.405, 30, "ground" },
		{ "Pine2", 16798.35, -69.03, 0.453, 30, "ground" },
		{ "Pine1", 16784.25, -12.46, 0.373, 30, "ground" },
		{ "Pine2", 16800, 143.26, 0.343, 50.66, "ground" },
		{ "Pine2", 16818.91, -1094.79, 0.413, 56.69, "ground" },
		{ "Pine2", 16827.18, -1058.29, 0.368, 57.1, "ground" },
		{ "Pine1", 16834.39, -885.21, 0.384, 58.25, "ground" },
		{ "Pine1", 16813.63, 382.47, 0.459, 30, "ground" },
		{ "Pine1", 16813.29, 1323.55, 0.459, 54.35, "ground" },
		{ "Pine1", 16857.36, -1590.04, 0.362, 58.01, "ground" },
		{ "Pine2", 16867.34, 244.01, 0.444, 56.73, "ground" },
		{ "Pine2", 16857.86, 1419.34, 0.345, 56.65, "ground" },
		{ "Pine2", 16852.42, 1449.62, 0.349, 58.53, "ground" },
		{ "Pine2", 16853.88, 1904.7, 0.389, 57.6, "ground" },
		{ "Pine1", 16883.99, 1325.33, 0.386, 60, "ground" },
		{ "Pine2", 16926.39, -1390.39, 0.31, 62.34, "ground" },
		{ "Pine1", 16921.89, -1369.99, 0.338, 60.16, "ground" },
		{ "Pine1", 16932.91, 1766.38, 0.434, 64.48, "ground" },
		{ "Pine1", 16923.63, 1895.03, 0.424, 65.6, "ground" },
		{ "Pine2", 16950.07, -1459.7, 0.37, 68.47, "ground" },
		{ "Pine2", 16948.13, -1257.73, 0.364, 60, "ground" },
		{ "Pine2", 16970, 1735.96, 0.386, 64.47, "ground" },
		{ "Pine2", 16954.85, 1810.94, 0.353, 68.98, "ground" },
		{ "Pine1", 16969.94, 1860.67, 0.317, 70.55, "ground" },
		{ "Pine2", 16986.88, -1316.95, 0.406, 60.17, "ground" },
		{ "Pine1", 17001.2, 128.24, 0.343, 61.1, "ground" },
		{ "Pine1", 17027.24, -1285.48, 0.389, 60, "ground" },
		{ "Pine1", 17029.19, -950.52, 0.436, 66.28, "ground" },
		{ "Pine2", 17035.01, -891.73, 0.453, 63.53, "ground" },
		{ "Pine2", 17025.38, 156.29, 0.334, 65.02, "ground" },
		{ "Pine1", 17034.12, 247.62, 0.34, 65.56, "ground" },
		{ "Pine2", 17053.31, -1489.41, 0.446, 78.45, "ground" },
		{ "Pine2", 17072.45, -1366.35, 0.339, 72.02, "ground" },
		{ "Pine1", 17068.07, -1289.88, 0.453, 60, "ground" },
		{ "Pine1", 17062.74, -1199.12, 0.374, 60, "ground" },
		{ "Pine1", 17058.25, -637.12, 0.338, 60, "ground" },
		{ "Pine2", 17050.41, -469.93, 0.319, 60, "ground" },
		{ "Pine2", 17071.87, -401.52, 0.44, 60, "ground" },
		{ "Pine2", 17051.69, -344.06, 0.367, 60, "ground" },
		{ "Pine1", 17063.93, -276.25, 0.388, 60, "ground" },
		{ "Pine1", 17063.58, 298.79, 0.334, 66.51, "ground" },
		{ "Pine2", 17057.04, 985.78, 0.328, 60, "ground" },
		{ "Pine1", 17060.79, 1008.59, 0.381, 60, "ground" },
		{ "Pine1", 17058.07, 1046.64, 0.438, 60, "ground" },
		{ "Pine2", 17070.27, 1077.88, 0.419, 60, "ground" },
		{ "Pine1", 17061.43, 1231.88, 0.318, 60, "ground" },
		{ "Pine1", 17050.82, 1671.85, 0.442, 62.5, "ground" },
		{ "Pine1", 17093, -1541.18, 0.321, 81.64, "ground" },
		{ "Pine2", 17107.68, -1189.75, 0.437, 60, "ground" },
		{ "Pine2", 17103.2, -1119.12, 0.312, 60.65, "ground" },
		{ "Pine2", 17085.42, -776, 0.351, 60, "ground" },
		{ "Pine2", 17103.38, -718.73, 0.313, 60, "ground" },
		{ "Pine2", 17092.2, -693.94, 0.306, 60, "ground" },
		{ "Pine1", 17095.58, -340.03, 0.401, 60, "ground" },
		{ "Pine1", 17088.04, 91.16, 0.427, 70.34, "ground" },
		{ "Pine2", 17089.69, 550.98, 0.336, 60, "ground" },
		{ "Pine1", 17089.77, 579.29, 0.343, 60, "ground" },
		{ "Pine1", 17095.8, 986.89, 0.417, 60, "ground" },
		{ "Pine2", 17105.03, 1419.29, 0.38, 74.35, "ground" },
		{ "Pine2", 17090.4, 1502.59, 0.413, 70.69, "ground" },
		{ "Pine1", 17122.07, -1351.34, 0.336, 75.94, "ground" },
		{ "Pine2", 17136.75, -887.5, 0.458, 79.66, "ground" },
		{ "Pine2", 17133.65, -841.65, 0.437, 60, "ground" },
		{ "Pine1", 17119.48, -783.08, 0.397, 60, "ground" },
		{ "Pine2", 17131.78, -64.03, 0.379, 60, "ground" },
		{ "Pine1", 17119.26, 548.58, 0.435, 60, "ground" },
		{ "Pine1", 17137.87, 723.18, 0.311, 90, "ground" },
		{ "Pine1", 17134.18, 1123.36, 0.312, 60, "ground" },
		{ "Pine2", 17140.06, 1469.75, 0.439, 80.01, "ground" },
		{ "Pine2", 17120.46, 1835.74, 0.376, 83.59, "ground" },
		{ "Pine1", 17154.29, -1453.09, 0.405, 85.68, "ground" },
		{ "Pine1", 17172.59, -1268.59, 0.415, 90, "ground" },
		{ "Pine1", 17169.58, -1081.5, 0.368, 84.66, "ground" },
		{ "Pine1", 17172.09, -577.84, 0.435, 90, "ground" },
		{ "Pine2", 17154.52, -448.92, 0.364, 90, "ground" },
		{ "Pine2", 17175.88, -277.21, 0.405, 90, "ground" },
		{ "Pine2", 17153.78, -30.49, 0.368, 60, "ground" },
		{ "Pine2", 17158.51, 341.04, 0.355, 60, "ground" },
		{ "Pine1", 17158.01, 643.2, 0.308, 90, "ground" },
		{ "Pine1", 17152.38, 1464.23, 0.444, 81.87, "ground" },
		{ "Pine2", 17165.26, 1495.89, 0.324, 83.92, "ground" },
		{ "Pine2", 17167.69, 1605.95, 0.406, 90, "ground" },
		{ "Pine2", 17155.69, 1628.04, 0.398, 90, "ground" },
		{ "Pine2", 17160.02, 1856.16, 0.348, 86, "ground" },
		{ "Pine2", 17193.85, -1353.4, 0.454, 83.4, "ground" },
		{ "Pine1", 17187.14, -1224.26, 0.399, 90, "ground" },
		{ "Pine2", 17197.98, -1183.25, 0.388, 90, "ground" },
		{ "Pine2", 17197.85, -1113.04, 0.401, 89.32, "ground" },
		{ "Pine2", 17209.09, -876.26, 0.352, 88.87, "ground" },
		{ "Pine1", 17208.01, -655.36, 0.36, 90, "ground" },
		{ "Pine2", 17192.72, -387.59, 0.336, 90, "ground" },
		{ "Pine1", 17192.19, -167.05, 0.324, 90, "ground" },
		{ "Pine2", 17206.26, -66.61, 0.403, 90, "ground" },
		{ "Pine1", 17198.68, 110, 0.374, 87.36, "ground" },
		{ "Pine2", 17203.91, 507.47, 0.442, 90, "ground" },
		{ "Pine1", 17193.83, 543.32, 0.33, 90, "ground" },
		{ "Pine2", 17207.6, 876.6, 0.456, 90, "ground" },
		{ "Pine1", 17199.98, 1018.98, 0.384, 90, "ground" },
		{ "Pine2", 17201.91, 1044.76, 0.44, 90, "ground" },
		{ "Pine2", 17196.86, 1741.64, 0.34, 85.25, "ground" },
		{ "Pine1", 17236.4, -1370.39, 0.453, 87.28, "ground" },
		{ "Pine2", 17237.14, -1121.01, 0.334, 90, "ground" },
		{ "Pine2", 17220.06, -891.82, 0.433, 89.52, "ground" },
		{ "Pine1", 17223.23, 244.03, 0.39, 86.81, "ground" },
		{ "Pine2", 17224.25, 612.56, 0.404, 90, "ground" },
		{ "Pine1", 17226.37, 905.98, 0.42, 90, "ground" },
		{ "Pine2", 17224.39, 1211.92, 0.454, 90, "ground" },
		{ "Pine2", 17226.04, 1594.3, 0.352, 90, "ground" },
		{ "Pine1", 17229.89, 1707.54, 0.337, 86.57, "ground" },
		{ "Pine1", 17235.68, 1734.44, 0.377, 87.56, "ground" },
		{ "Pine1", 17223.19, 1832.14, 0.329, 88.74, "ground" },
		{ "Pine1", 17268.84, -1353.21, 0.358, 88.76, "ground" },
		{ "Pine2", 17255.98, -1291.11, 0.328, 90, "ground" },
		{ "Pine2", 17255.57, -1148, 0.349, 90, "ground" },
		{ "Pine1", 17255.41, 678.49, 0.439, 90, "ground" },
		{ "Pine2", 17256.5, 1732.27, 0.382, 88.6, "ground" },
	}
	ZE.props = {
		{ kind = "bench", x = 16576.94, z = 804.85, fx = -0.9239, fz = -0.3827, y = 30.8, on = "paving" },
		{ kind = "bench", x = 16562.87, z = 818.92, fx = -0.3827, fz = -0.9239, y = 30.8, on = "paving" },
		{ kind = "bench", x = 16542.97, z = 818.92, fx = 0.3827, fz = -0.9239, y = 30.8, on = "paving" },
		{ kind = "bench", x = 16528.9, z = 804.85, fx = 0.9239, fz = -0.3827, y = 30.8, on = "paving" },
		{ kind = "bench", x = 16528.9, z = 784.95, fx = 0.9239, fz = 0.3827, y = 30.8, on = "paving" },
		{ kind = "bench", x = 16542.97, z = 770.88, fx = 0.3827, fz = 0.9239, y = 30.8, on = "paving" },
		{ kind = "bench", x = 16562.87, z = 770.88, fx = -0.3827, fz = 0.9239, y = 30.8, on = "paving" },
		{ kind = "bench", x = 16576.94, z = 784.95, fx = -0.9239, fz = 0.3827, y = 30.8, on = "paving" },
		{ kind = "lamp", x = 16491.83, z = 702, fx = 69.0906, fz = 92.903, y = 30.8, on = "paving" },
		{ kind = "lamp", x = 16642, z = 700, fx = -81.084, fz = 94.903, y = 30.8, on = "paving" },
		{ kind = "lamp", x = 16490.26, z = 888, fx = 70.6566, fz = -93.097, y = 30.8, on = "paving" },
		{ kind = "lamp", x = 16642, z = 890, fx = -81.084, fz = -95.097, y = 30.8, on = "paving" },
		{ kind = "stall", x = 16520.92, z = 716, fx = 0, fz = 1, y = 30.8, on = "paving" },
		{ kind = "stall", x = 16542.92, z = 716, fx = 0, fz = 1, y = 30.8, on = "paving" },
		{ kind = "stall", x = 16564.92, z = 716, fx = 0, fz = 1, y = 30.8, on = "paving" },
		{ kind = "stall", x = 16586.92, z = 716, fx = 0, fz = 1, y = 30.8, on = "paving" },
		{ kind = "planter", x = 16644, z = 760, s = 3.2, y = 30.8, turn = 0 },
		{ kind = "planter", x = 16644, z = 778, s = 3.2, y = 30.8, turn = 0 },
		{ kind = "planter", x = 16644, z = 796, s = 3.2, y = 30.8, turn = 0 },
		{ kind = "planter", x = 16644, z = 814, s = 3.2, y = 30.8, turn = 0 },
		{ kind = "planter", x = 16644, z = 832, s = 3.2, y = 30.8, turn = 0 },
		{ kind = "crate", x = 16256.44, z = -711.39, s = 4, y = 0.6, turn = 0 },
		{ kind = "fence", ax = 16232.25, az = 25.69, bx = 16216.85, bz = -62.98, h = 3.2, y = 0 },
		{ kind = "fence", ax = 16216.85, az = -62.98, bx = 16275.96, bz = -73.25, h = 3.2, y = 0 },
		{ kind = "fence", ax = 16275.96, az = -73.25, bx = 16291.36, bz = 15.42, h = 3.2, y = 0, gate = true },
		{ kind = "fence", ax = 16291.36, az = 15.42, bx = 16232.25, bz = 25.69, h = 3.2, y = 0 },
		{ kind = "bench", x = 16277.75, z = -27.89, fx = -0.9853, fz = 0.1711, y = 0, on = "ground" },
		{ kind = "woodpile", x = 16220.85, z = 1050.86, s = 4.9, y = 0.6, turn = 0.133 },
		{ kind = "crate", x = 16215.9, z = 1064.67, s = 5.03, y = 0.6, turn = 0.047 },
		{ kind = "woodpile", x = 16224.19, z = 1074.84, s = 4.77, y = 0.6, turn = 1.054 },
		{ kind = "crate", x = 16229.32, z = 1085.87, s = 3.74, y = 0.6, turn = 0.654 },
		{ kind = "woodpile", x = 16221.8, z = 1100.39, s = 4.9, y = 0.6, turn = 0.361 },
		{ kind = "crate", x = 16234.2, z = 1109.42, s = 4.62, y = 0.6, turn = 1.315 },
		{ kind = "bench", x = 16387.88, z = -246.51, fx = -0.9707, fz = 0.2402, y = 30, on = "ground" },
		{ kind = "bench", x = 16400.9, z = -198.82, fx = -0.9592, fz = 0.2828, y = 30, on = "ground" },
		{ kind = "bench", x = 16415.64, z = -152.64, fx = -0.9497, fz = 0.3132, y = 30, on = "ground" },
		{ kind = "bench", x = 16431.34, z = -107.47, fx = -0.9421, fz = 0.3352, y = 30, on = "ground" },
		{ kind = "crate", x = 16618.95, z = -489.86, s = 4, y = 30.6, turn = 0 },
		{ kind = "fence", ax = 16694, az = 830.96, bx = 16694, bz = 746.96, h = 3.2, y = 30 },
		{ kind = "fence", ax = 16694, az = 746.96, bx = 16732, bz = 746.96, h = 3.2, y = 30 },
		{ kind = "fence", ax = 16732, az = 746.96, bx = 16732, bz = 830.96, h = 3.2, y = 30, gate = true },
		{ kind = "fence", ax = 16732, az = 830.96, bx = 16694, bz = 830.96, h = 3.2, y = 30 },
		{ kind = "bench", x = 16726, z = 788.96, fx = -1, fz = 0, y = 30, on = "ground" },
		{ kind = "crate", x = 17005.83, z = 794.77, s = 4, y = 60.6, turn = 0 },
		{ kind = "fence", ax = 16993.16, az = -355.13, bx = 16990.71, bz = -445.1, h = 3.2, y = 60 },
		{ kind = "fence", ax = 16990.71, az = -445.1, bx = 17046.69, bz = -446.62, h = 3.2, y = 60 },
		{ kind = "fence", ax = 17046.69, az = -446.62, bx = 17049.14, bz = -356.66, h = 3.2, y = 60, gate = true },
		{ kind = "fence", ax = 17049.14, az = -356.66, bx = 16993.16, bz = -355.13, h = 3.2, y = 60 },
		{ kind = "bench", x = 17041.91, z = -401.48, fx = -0.9996, fz = 0.0272, y = 60, on = "ground" },
		{ kind = "woodpile", x = 16942.79, z = -1199.65, s = 4.06, y = 60.6, turn = 1.047 },
		{ kind = "crate", x = 16953.83, z = -1193.14, s = 4.13, y = 60.6, turn = 1.107 },
		{ kind = "woodpile", x = 16955.58, z = -1183.12, s = 3.64, y = 60.6, turn = 0.995 },
		{ kind = "crate", x = 16948.49, z = -1169.74, s = 4.25, y = 60.6, turn = 0.501 },
		{ kind = "woodpile", x = 16961.19, z = -1163.85, s = 3.8, y = 60.6, turn = 1.218 },
		{ kind = "crate", x = 16957.49, z = -1151.76, s = 4.75, y = 60.6, turn = 0.998 },
		{ kind = "crate", x = 17219, z = 777, s = 4, y = 90.6, turn = 0 },
		{ kind = "crate", x = 15849, z = -1225, s = 4, y = 0.6, turn = 0 },
		{ kind = "crate", x = 15881.6, z = 767.96, s = 4, y = 0.6, turn = 0 },
		{ kind = "fence", ax = 15888.44, az = -492.26, bx = 15943.99, bz = -434.69, h = 3.2, y = 0 },
		{ kind = "fence", ax = 15943.99, az = -434.69, bx = 15910.88, bz = -402.75, h = 3.2, y = 0 },
		{ kind = "fence", ax = 15910.88, az = -402.75, bx = 15855.34, bz = -460.33, h = 3.2, y = 0, gate = true },
		{ kind = "fence", ax = 15855.34, az = -460.33, bx = 15888.44, bz = -492.26, h = 3.2, y = 0 },
		{ kind = "bench", x = 15887.43, z = -435.7, fx = 0.7197, fz = -0.6943, y = 0, on = "ground" },
		{ kind = "woodpile", x = 15945, z = 1720.71, s = 4.29, y = 0.6, turn = 0.332 },
		{ kind = "crate", x = 15959, z = 1712.13, s = 4.92, y = 0.6, turn = 0.157 },
		{ kind = "woodpile", x = 15973, z = 1719.1, s = 3.72, y = 0.6, turn = 1.386 },
		{ kind = "crate", x = 15987, z = 1720.52, s = 4.35, y = 0.6, turn = 0.129 },
		{ kind = "woodpile", x = 16001, z = 1718.58, s = 4.81, y = 0.6, turn = 0.351 },
		{ kind = "crate", x = 16015, z = 1707.16, s = 3.61, y = 0.6, turn = 1.185 },
		{ kind = "stall", x = 15880, z = 258, fx = 0, fz = -1, y = 0.8, on = "ground" },
		{ kind = "stall", x = 15906, z = 258, fx = 0, fz = -1, y = 0.8, on = "ground" },
		{ kind = "stall", x = 15932, z = 258, fx = 0, fz = -1, y = 0.8, on = "ground" },
		{ kind = "stall", x = 15958, z = 258, fx = 0, fz = -1, y = 0.8, on = "ground" },
		{ kind = "fence", ax = 16391, az = 469, bx = 16295, bz = 469, h = 3.2, y = 0, gate = true },
		{ kind = "fence", ax = 16295, az = 469, bx = 16295, bz = 409, h = 3.2, y = 0 },
		{ kind = "fence", ax = 16295, az = 409, bx = 16391, bz = 409, h = 3.2, y = 0 },
		{ kind = "fence", ax = 16391, az = 409, bx = 16391, bz = 469, h = 3.2, y = 0 },
		{ kind = "bench", x = 16343, z = 463, fx = 0, fz = -1, y = 0, on = "ground" },
		{ kind = "fence", ax = 16691, az = -1165, bx = 16691, bz = -1261, h = 3.2, y = 30, gate = true },
		{ kind = "fence", ax = 16691, az = -1261, bx = 16751, bz = -1261, h = 3.2, y = 30 },
		{ kind = "fence", ax = 16751, az = -1261, bx = 16751, bz = -1165, h = 3.2, y = 30 },
		{ kind = "fence", ax = 16751, az = -1165, bx = 16691, bz = -1165, h = 3.2, y = 30 },
		{ kind = "bench", x = 16697, z = -1213, fx = 1, fz = 0, y = 30, on = "ground" },
		{ kind = "fence", ax = 16691, az = 1627, bx = 16691, bz = 1531, h = 3.2, y = 30, gate = true },
		{ kind = "fence", ax = 16691, az = 1531, bx = 16751, bz = 1531, h = 3.2, y = 30 },
		{ kind = "fence", ax = 16751, az = 1531, bx = 16751, bz = 1627, h = 3.2, y = 30 },
		{ kind = "fence", ax = 16751, az = 1627, bx = 16691, bz = 1627, h = 3.2, y = 30 },
		{ kind = "bench", x = 16697, z = 1579, fx = 1, fz = 0, y = 30, on = "ground" },
		{ kind = "fence", ax = 16231.8, az = -1375, bx = 16231.8, bz = -1343, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16220.83, az = -1098.09, bx = 16226.76, bz = -1072.77, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16222.83, az = -811.39, bx = 16219, bz = -781.63, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16173.88, az = -539.76, bx = 16170.92, bz = -517.96, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16223.63, az = 32.4, bx = 16227.46, bz = 64.17, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16226.22, az = 328.39, bx = 16222.25, bz = 358.12, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16132.52, az = 822.26, bx = 16134.3, bz = 844.19, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16212.37, az = 1178.12, bx = 16218.84, bz = 1207.42, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16232.41, az = 1450.47, bx = 16221.08, bz = 1486.74, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16229.11, az = 1718.33, bx = 16231.78, bz = 1742.18, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16485.19, az = -717.18, bx = 16492.96, bz = -741.99, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16438.71, az = -570.43, bx = 16447.73, bz = -601.13, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16414.71, az = -427.58, bx = 16416.95, bz = -453.48, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16439.01, az = -232.2, bx = 16433.24, bz = -255.5, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16482.86, az = -100.49, bx = 16474.14, bz = -124.98, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16579.85, az = -820.99, bx = 16572.27, bz = -789.9, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16536.8, az = -670.54, bx = 16528.64, bz = -645.85, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16498.5, az = -256.02, bx = 16506.42, bz = -229.16, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16541.4, az = -125.68, bx = 16550.79, bz = -99.3, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16468.26, az = 524.96, bx = 16477.62, bz = 500.71, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16420.08, az = 670.82, bx = 16427.26, bz = 643.76, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16407.84, az = 855.57, bx = 16405, bz = 827.72, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16441.36, az = 998.3, bx = 16433.86, bz = 975.5, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16585, az = 381.79, bx = 16579.65, bz = 403.13, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16541.73, az = 511.26, bx = 16530.92, bz = 539.25, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16498.44, az = 968.32, bx = 16505.32, bz = 989.21, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16545.06, az = 1098.77, bx = 16554.27, bz = 1125.21, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16894.52, az = -881.26, bx = 16895.37, bz = -903.24, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16877.47, az = -736.32, bx = 16881.33, bz = -762.03, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16852.82, az = -587.93, bx = 16857.83, bz = -619.53, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16839.04, az = -448.74, bx = 16840.12, bz = -470.72, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16844.09, az = -299.95, bx = 16840.81, bz = -331.78, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16870.85, az = -133.45, bx = 16865.18, bz = -162.91, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16895.81, az = 3.79, bx = 16890.92, bz = -27.83, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16959.16, az = -906.78, bx = 16958.23, bz = -882.8, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16940.03, az = -725.35, bx = 16936.14, bz = -701.67, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16906.34, az = -316.33, bx = 16908.8, bz = -292.46, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16929.16, az = -167.02, bx = 16935.58, bz = -133.63, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16958.23, az = -8.72, bx = 16961.9, bz = 15, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16864.05, az = 502.25, bx = 16870.75, bz = 477.13, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16829.25, az = 639.3, bx = 16834.04, bz = 617.83, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16810.92, az = 806.57, bx = 16811.84, bz = 776.59, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16828.57, az = 963.72, bx = 16822, bz = 926.29, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16861.15, az = 1099.47, bx = 16855.28, bz = 1076.2, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16891.81, az = 1248.44, bx = 16887.09, bz = 1216.79, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16958.6, az = 382.63, bx = 16952.65, bz = 410, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16922.7, az = 528.62, bx = 16915.84, bz = 553.7, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16890.24, az = 658.37, bx = 16885.88, bz = 681.98, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16884.09, az = 912.17, bx = 16887.89, bz = 933.83, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16910.67, az = 1035.66, bx = 16917.96, bz = 1064.76, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16943.74, az = 1174.39, bx = 16949.33, bz = 1203.86, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16591.8, az = -1146.53, bx = 16591.8, bz = -1108.53, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16591.8, az = -1292.64, bx = 16591.8, bz = -1264.64, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16528.2, az = -1159.05, bx = 16528.2, bz = -1185.05, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16831.5, az = -1267.52, bx = 16830.26, bz = -1293.49, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16878.33, az = -1111.74, bx = 16870.53, bz = -1132.31, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16532.2, az = 1520, bx = 16532.2, bz = 1498, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16595.8, az = 1462, bx = 16595.8, bz = 1488, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16595.8, az = 1592.3, bx = 16595.8, bz = 1616.3, h = 2.6, y = 30, picket = true },
		{ kind = "fence", ax = 16927.96, az = 1518.5, bx = 16910.63, bz = 1545.4, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 16828.33, az = 1586.99, bx = 16831.89, bz = 1563.25, h = 2.6, y = 60, picket = true },
		{ kind = "fence", ax = 17268.2, az = -847.16, bx = 17268.2, bz = -877.16, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = -702.42, bx = 17268.2, bz = -726.42, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = -549.16, bx = 17268.2, bz = -587.16, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = -408.59, bx = 17268.2, bz = -440.59, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = -271.8, bx = 17268.2, bz = -301.8, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = -144.09, bx = 17268.2, bz = -176.09, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = 9.65, bx = 17268.2, bz = -24.35, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = 361.64, bx = 17268.2, bz = 337.64, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = 479.93, bx = 17268.2, bz = 455.93, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = 625.71, bx = 17268.2, bz = 601.71, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = 863.19, bx = 17268.2, bz = 833.19, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = 997.93, bx = 17268.2, bz = 965.93, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = 1154.19, bx = 17268.2, bz = 1128.19, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 17268.2, az = 1285.49, bx = 17268.2, bz = 1261.49, h = 2.6, y = 90, picket = true },
		{ kind = "fence", ax = 16167.65, az = 1740.88, bx = 16164.98, bz = 1717.03, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16108.47, az = -1016.8, bx = 16134.47, bz = -1016.8, h = 2.6, y = 0, picket = true },
		{ kind = "fence", ax = 16121.19, az = 1353.2, bx = 16153.19, bz = 1353.2, h = 2.6, y = 0, picket = true },
	}
	ZE.structs = {
		{ kind = "fountain", x = 16552.92, z = 794.9, y = 30.8, r = 12 },
		{ kind = "belltower", x = 16636, z = 860, y = 30.8, s = 15, h = 74, fx = -1, fz = 0 },
	}
	ZE.blocks = {
		{ "I1b", "square" },
		{ "S0n", "row" },
		{ "S0a", "court" },
		{ "S0b", "garden" },
		{ "S0c", "row" },
		{ "S0d", "yard" },
		{ "S0s", "carpark" },
		{ "D1n", "row" },
		{ "D1a1", "row" },
		{ "D1a2", "lookout" },
		{ "D1b1", "row" },
		{ "D1b2", "carpark" },
		{ "D1s", "row" },
		{ "I1a", "row" },
		{ "U1a", "court" },
		{ "U1b", "garden" },
		{ "N1e", "row" },
		{ "S1e", "carpark" },
		{ "D2n", "row" },
		{ "D2a", "row" },
		{ "D2b", "lookout" },
		{ "D2s", "grove" },
		{ "I2a", "row" },
		{ "I2b", "row" },
		{ "U2a", "garden" },
		{ "U2b", "court" },
		{ "N2e", "yard" },
		{ "S2e", "row" },
		{ "R3n", "grove" },
		{ "R3a", "row" },
		{ "R3b", "court" },
		{ "R3s", "grove" },
		{ "C1", "court" },
		{ "C2", "carpark" },
		{ "C3", "garden" },
		{ "C4", "carpark" },
		{ "C5", "market" },
		{ "C6", "court" },
		{ "C7", "carpark" },
		{ "C8", "yard" },
	}
	ZE.square = { c = { 16560.92, 794.9 }, top = 30.8, poly = { 16650, 690, 16650, 900, 16476.259, 893.134, 16473.486, 877.409, 16470.472, 859.909, 16468.82, 844.457, 16467.036, 826.957, 16466.532, 811.686, 16466.057, 794.186, 16466.724, 779.023, 16467.614, 761.523, 16469.32, 746.333, 16471.574, 728.833, 16474.3, 713.424, 16477.825, 695.924 } }
	ZE.spots = { { "Highstep's middle (Z4b)", P(16560, 200) }, { "Bell Square (Z4b)", V3(16520, 30, 790) } }
end


----------------------------------------------------------------------------------------
-- WHERE A DECK IS: every chain's every deck piece (a chain's ends trimmed back, or reaching on over a crossing), with
-- its two ends' heights, in 128-stud grids: UNDER a deck, BESIDE it as far as its bench or its cutting reaches, and
-- FAR, as far as the hills feel it.
-- UNDER A DECK the ground is bare and 1.2 under the road's own level, to 5 inside the deck's edge (City 2's rule: the
-- BED); under the deck's outer 5 studs (the LIP) it stands where the road layer's cap would put it, 1.2 under the
-- deck's top = LIP under the bench beside it. (That cap reaches neither the wedge pieces round a bend nor a deck whose
-- top stands over y 40: there City 2's ground stays at the bench's level, 0.6 under the surface, and on its Summit
-- Road's hairpins it shows through. Here the layout puts it there itself.)
-- A deck's BENCH: the ground level with the road at its edge, back to the hillside over 36 studs beside a street
-- (City 2's) and over 120 beside a highway (the ring's south side stands up to 34 over the ridge's lower flanks: its
-- embankment's sides no steeper than 43 %). THE CUTTING: the ring's north side, which has no bench: the ground beside
-- it is cut to the road's level for SHELF studs from the deck's edge and rises 1 : 1 from there.
----------------------------------------------------------------------------------------
local CELL, SHELF, FEEL, LIP = 128, 14, 350, 0.6
local UNDER, BESIDE, FAR = {}, {}, {}
do
	local function put(grid: any, s: any, reach: number)
		for gx = math.floor((math.min(s.ax, s.bx) - reach) / CELL), math.floor((math.max(s.ax, s.bx) + reach) / CELL) do
			for gz = math.floor((math.min(s.az, s.bz) - reach) / CELL), math.floor((math.max(s.az, s.bz) + reach) / CELL) do
				local key = gx * 4096 + gz
				grid[key] = grid[key] or {}
				table.insert(grid[key], s)
			end
		end
	end
	for _, ch in W.Chains do
		local full = ch.width / 2
		for i = 2, #ch.pts do
			local a, b = ch.pts[i - 1], ch.pts[i]
			if i == 2 and ch.trim0 then a += (b - a).Unit * ch.trim0 end
			if i == #ch.pts and ch.trim1 then b += (a - b).Unit * ch.trim1 end
			local s = { ax = a.X, az = a.Z, ay = a.Y, bx = b.X, bz = b.Z, by = b.Y, full = full, blend = (ch.blends and ch.blends[i - 1]) or ch.blend or (if ch.kind == "highway" then 120 else 36), -- (contract Z4b: a chain's own bench)
				cut = ch.name == "ERing" and math.abs(a.Z - RING.z0) < 0.01 and math.abs(b.Z - RING.z0) < 0.01,
				end0 = i == 2 and not ch.closed, end1 = i == #ch.pts and not ch.closed }
			put(UNDER, s, full)
			put(BESIDE, s, full + (if s.cut then SHELF + RIDGE.h else s.blend))
			put(FAR, s, full + FEEL)
		end
	end
end
-- the deck over (x, z): its level there if the point lies in its bed, else its level if it lies in its lip (nil,
-- nil where no deck is). Where two deck pieces lie over a point, round a node, the one whose line is nearer counts
-- (not the lower one, as in City 2's W.roadLevel: a climbing road's bed follows the road itself). At a joint the two
-- pieces' beds meet round the node; a chain's own end is square, as its deck is: no bed beyond it.
local function deckAt(x: number, z: number): (number?, number?)
	local list = UNDER[math.floor(x / CELL) * 4096 + math.floor(z / CELL)]
	if not list then return nil, nil end
	local bed, lip, bedD, lipD = nil, nil, math.huge, math.huge
	for _, s in list do
		local dx, dz = s.bx - s.ax, s.bz - s.az
		local t = ((x - s.ax) * dx + (z - s.az) * dz) / (dx * dx + dz * dz)
		if not ((t < 0 and s.end0) or (t > 1 and s.end1)) then
			t = math.clamp(t, 0, 1)
			local dist = math.sqrt((s.ax + dx * t - x) ^ 2 + (s.az + dz * t - z) ^ 2)
			if dist < s.full - 5 then
				if dist < bedD then bed, bedD = s.ay + (s.by - s.ay) * t, dist end
			elseif dist <= s.full and dist < lipD then
				lip, lipD = s.ay + (s.by - s.ay) * t, dist
			end
		end
	end
	return bed, lip
end
-- (City 2's W.roadLevel) the level of the deck whose bed lies under (x, z), or nil
function W.roadLevel(x: number, z: number): number?
	return (deckAt(x, z))
end
-- how far (x, z) is from the edge of the nearest deck (negative on one; math.huge where none is within FEEL)
function W.roadGap(x: number, z: number): number
	local list = FAR[math.floor(x / CELL) * 4096 + math.floor(z / CELL)]
	if not list then return math.huge end
	local best = math.huge
	for _, s in list do best = math.min(best, (segD(s.ax, s.az, s.bx, s.bz, x, z)) - s.full) end
	return best
end

----------------------------------------------------------------------------------------
-- THE GROUND, all snow: the plain (level in the city: the ring road's box and 250 round it) with the ridge on it;
-- outside the city low rolling hills (the mainland's rule 5 manner, a noise of its own, at most 30 high): none within 90
-- of a deck's edge, full from 350, growing in over 350 from the city's edge, fading out toward the shore and up the
-- ridge (none on its crest). Then the cutting and the benches; under a deck its bed and its lip (above). Sand within 14
-- of the shore; off it south's beach: down to -4.6 over 36, then to the sea floor over 114.
----------------------------------------------------------------------------------------
local CITY = { x0 = RING.x0 - 250, x1 = RING.x1 + 250, z0 = RING.z0 - 250, z1 = RING.z1 + 250 }
local function hills(x: number, z: number): number
	local f = 0.5 * math.sin(x / 470 + 0.4) * math.cos(z / 520 - 0.9) + 0.32 * math.sin((x + z) / 290 - 1.2) + 0.18 * math.cos((x - 1.4 * z) / 170 + 0.7)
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
	local bed, lip = deckAt(x, z)
	if bed then return W.SURF + bed - 1.2, "Ground" end
	local cover = if d > -14 then "Sand" else "Snow"
	if lip then return W.SURF + lip - LIP, cover end
	local rise, out = ridge(x, z)
	if W.Z4b and W.Z4b.inside(x, z) then rise = W.Z4b.base(x, z, rise) end -- (contract Z4b: Highstep's steps)
	local h = W.SURF + rise
	local m = smooth(boxD(CITY, x, z) / FEEL) * smooth((-d - 120) / 400) * smooth(out)
	if m > 0 then m *= smooth((W.roadGap(x, z) - 90) / 260) end
	if m > 0 then h += hills(x, z) * m end
	local list = BESIDE[math.floor(x / CELL) * 4096 + math.floor(z / CELL)]
	if list then
		-- the benches' pull (1 at a deck's edge .. 0 where its bench ends) and the level it pulls to: the road's beside
		-- it. Each deck piece near counts by how near its line is (e ^ -4 a stud): the nearest all but alone, and where
		-- two are as near (inside a bend, between two roads) they share it, so the ground has no step there.
		local pull, sum, level = 0, 0, 0
		for _, s in list do
			local dist, t = segD(s.ax, s.az, s.bx, s.bz, x, z)
			local gap = math.max(dist - s.full, 0)
			local y = s.ay + (s.by - s.ay) * t
			if s.cut then
				h = math.min(h, W.SURF + y + math.max(gap - SHELF, 0))
			elseif gap < s.blend then
				pull = math.max(pull, 1 - smooth(gap / s.blend))
				local near = math.exp(-4 * dist)
				sum += near
				level += near * y
			end
		end
		if sum > 0 then h += (W.SURF + level / sum - h) * pull end
	end
	return h, cover
end

----------------------------------------------------------------------------------------
-- THE BORDER (70_border.lua), closed round the world: the west's line (layouts/west.lua's W.Border) with its two
-- corners off the mainland's old east shore, (15000, 2900) and (15400, -2500), replaced by the run round the east land:
-- from south's corner (15400, 6400) to six corners 900 or more off the land's and back to the mainland's corner
-- (15400, -6200), 800 off Halo City's cape. Every other piece of the west's border stands where this line wants one and
-- stays (70_border.lua keeps a piece that stands exactly so). 600 or more off every shore: the east land's, the
-- mainland's, Coral Key's (asserted; the west land's by layouts/west.lua, whose corners these are). The world's box
-- follows it. No old wall stands in the way.
----------------------------------------------------------------------------------------
W.Border = { V3(900, 0, 9900), V3(2500, 0, 10700), V3(13500, 0, 10700), V3(15400, 0, 9900), V3(15400, 0, 6400), V3(16300, 0, 5200),
	V3(21100, 0, 5400), V3(24100, 0, 2500), V3(24200, 0, -2100), V3(21300, 0, -4500), V3(16400, 0, -3900), V3(15400, 0, -6200),
	V3(12600, 0, -8700), V3(6500, 0, -8900), V3(2700, 0, -9100), V3(1800, 0, -10300), V3(-1200, 0, -10300), V3(-2000, 0, -9200),
	V3(-4900, 0, -7500), V3(-7200, 0, -4900), V3(-11400, 0, -7700), V3(-16600, 0, -7300), V3(-19200, 0, -3700), V3(-18900, 0, 900),
	V3(-15400, 0, 3900), V3(-10600, 0, 3900), V3(-9600, 0, 3300), V3(-2312, 0, 4600) }
W.BorderClosed = true
for i, a in W.Border do
	local b = W.Border[i % #W.Border + 1]
	for t = 0, (b - a).Magnitude, 16 do
		local q = a + (b - a).Unit * t
		assert(W.sdf(q.X, q.Z) >= 600 and mainD(q.X, q.Z) >= 600 and coralD(q.X, q.Z) >= 600,
			("the border within 600 of a shore at (%.0f, %.0f)"):format(q.X, q.Z))
	end
end
W.Bounds = { x0 = -19212, x1 = 24212, z0 = -10312, z1 = 10712 }
W.OldBounds = { x0 = -19212, x1 = 15412, z0 = -10312, z1 = 10712 } -- (the west's W.Bounds)
W.OldWalls = { folders = {}, boxes = {} }
-- (90_check.lua "count") where a player stands in the city: its middle on the crest, each flank's middle, the middle of
-- each of the ring's corner arcs, the bridge's landing
do
	local k = RING.r * (1 - math.sqrt(0.5))
	local z = zs[BOULEVARD]
	W.Spots = {
		{ "Summit City's middle (the crest)", V3(RIDGE.x, RIDGE.h, z) },
		{ "the west flank's middle", P(FLANKS[1].xs[2], z) }, { "the east flank's middle", P(FLANKS[2].xs[2], z) },
		{ "the ring's NW corner", P(RING.x0 + k, RING.z0 + k) }, { "the ring's NE corner", P(RING.x1 - k, RING.z0 + k) },
		{ "the ring's SE corner", P(RING.x1 - k, RING.z1 - k) }, { "the ring's SW corner", P(RING.x0 + k, RING.z1 - k) },
		{ "the bridge's landing", P(RING.x0, z) },
	}
end

----------------------------------------------------------------------------------------
-- THE MAPS (75_map.lua; 94_map_check.lua measures them), as the west's: what this region adds to UI/MapData between
-- --[[MXEAB]] .. --[[MXEAE]] (not "MXE": south's own end marker is --[[MXE]]), as one row of MinimapPOI's DISTRICTS and
-- one of MapRoadNames' NAMES (comment `row`). It draws (`over`) east of the mainland's and south's bounds (x 15,412)
-- and, inside them, where their own maps leave the sea to this one (EDGE: the same numbers as layouts/main.lua's and
-- layouts/south.lua's W.Map.over; the boxes overlap theirs a little, in sea only, so every piece of this land's shore
-- ring lies inside them): no land of the mainland or of Coral Key in these boxes (asserted on their lattice). In them:
-- the sea round the east
-- land (convex: one stretch of land a line) and the ring along its shore, the beach, SUMMIT CITY at the city's middle,
-- the bridge under the Eastway's name (the two draw as one road) and the ring road's. Its bounds are laid over whatever
-- line stands (`overBounds`: its box holds every other). The snow is not told to the maps: they draw land one way.
----------------------------------------------------------------------------------------
do
	local B, OB = W.Bounds, W.OldBounds
	local mid = W.Spots[1][2]
	local need = {}
	for _, s in W.Spots do table.insert(need, { s[1], s[2].X, s[2].Z }) end
	table.insert(need, { "the east land's far shore", 23300, -1800 })
	local over = {
		{ x0 = OB.x1, x1 = B.x1, z0 = B.z0, z1 = B.z1 },
		{ x0 = 13900, x1 = OB.x1, z0 = -2900, z1 = -2440 }, -- (the mainland's map: east of x 14,760 here)
		{ x0 = 13350, x1 = OB.x1, z0 = -2440, z1 = 2950 }, -- (the mainland's: east of x 13,350)
		{ x0 = 14000, x1 = OB.x1, z0 = 2950, z1 = 4950 }, -- (south's: north of z 3,900 east of x 14,000)
	}
	-- (the boxes inside the others' bounds, every 32 studs: 59 or more at each point = 36 or more everywhere between)
	for n = 2, #over do
		local b = over[n]
		for x = b.x0, b.x1, 32 do
			for z = b.z0, b.z1, 32 do
				assert(mainD(x, z) >= 59 and coralD(x, z) >= 59, ("a neighbour's land in this map's boxes at (%d, %d)"):format(x, z))
			end
		end
	end
	W.Map = {
		marks = "MXEA", row = "MX EAST", shore = W.Land, convex = true, overBounds = true,
		over = over,
		name = { id = "SummitCity", label = "SUMMIT CITY", x = mid.X, z = mid.Z },
		roads = { { "EastwayBridge", "Eastway" }, { "EastwayBridgeStub0", "Eastway" }, { "EastwayBridgeStub1", "Eastway" }, { "ERing", "Summit Loop" } },
		-- (94_map_check.lua) where the minimap is looked at (true: inside the mainland's canvas, a fair yardstick for the
		-- map without this region), what the canvas has to hold, the roads whose drawn widths it reads
		check = {
			at = { { "Downtown", 0, 0, true }, { "the east town's middle", 7900, 1200, true }, { "Summit City's middle", mid.X, mid.Z, false },
				{ "the bridge's middle", 13450, 388, false } },
			need = need, highway = "ERing", street = "EWSt1_1",
		},
	}
end

-- (contract Z4b) Highstep's places and its streets' names, after the east's
for _, s in W.Z4b.spots do table.insert(W.Spots, s) end
for _, r in W.Z4b.names do table.insert(W.Map.roads, r) end

----------------------------------------------------------------------------------------
-- THE LAYOUT'S OWN CHECKS (the junction rule and the bridge's grade are asserted where they are made):
--   no two decks overlap but round a node both chains use (there one is trimmed to the other's edge), nor do two
--   stretches of one road that lie 200 or more apart along it (the switchback's legs);
--   no grade over 6 % on a highway, 12.5 % on a street, 8 % on the switchback;
--   every road arrives level: a street's first and last deck piece, and the pieces each side of a junction it runs
--   through;
--   the ground under every node on the east land stands at the node's height less the game's bed (1.2 under the
--   plain's level there).
----------------------------------------------------------------------------------------
do
	local segs = {}
	for _, ch in W.Chains do
		local at = 0
		for i = 2, #ch.pts do
			local a, b = P(ch.pts[i - 1].X, ch.pts[i - 1].Z), P(ch.pts[i].X, ch.pts[i].Z)
			local run = (b - a).Magnitude
			local rise = math.abs(ch.pts[i].Y - ch.pts[i - 1].Y)
			local limit = if ch.name == "ESwitchback" then 0.08 elseif ch.kind == "highway" then 0.06 else 0.125
			assert(rise <= limit * run + 0.005, ("%s: steeper than %.1f %% at %s"):format(ch.name, limit * 100, ch.nodes[i]))
			if i == 2 and ch.trim0 then a += (b - a).Unit * ch.trim0 end
			if i == #ch.pts and ch.trim1 then b += (a - b).Unit * ch.trim1 end
			table.insert(segs, { a = a, b = b, half = ch.width / 2, ch = ch, from = at, to = at + run })
			at += run
		end
		if ch.kind == "road" then
			local n = #ch.pts
			assert(math.abs(ch.pts[2].Y - ch.pts[1].Y) < 0.001 and math.abs(ch.pts[n].Y - ch.pts[n - 1].Y) < 0.001, ch.name .. " does not arrive level")
			for _, j in ch.junctions or {} do
				if j.i > 1 and j.i < n then
					assert(math.abs(ch.pts[j.i - 1].Y - ch.pts[j.i].Y) < 0.001 and math.abs(ch.pts[j.i + 1].Y - ch.pts[j.i].Y) < 0.001,
						ch.name .. " is not level through its junction at " .. ch.nodes[j.i])
				end
			end
		end
		for i, p in ch.pts do
			-- (not with _G.MX_RESHAPE = "sea": the height is the sea floor everywhere then, on purpose)
			if not SEA_ONLY and W.sdf(p.X, p.Z) <= 0 then
				local ground = W.height(p.X, p.Z)
				assert(math.abs(ground - (p.Y + W.SURF - 1.2)) <= 0.05, ("the ground under %s (%s) stands %.2f off its bed"):format(ch.nodes[i], ch.name,
					ground - (p.Y + W.SURF - 1.2)))
			end
		end
	end
	local function cross(o: Vector3, p: Vector3, q: Vector3): number
		return (p.X - o.X) * (q.Z - o.Z) - (p.Z - o.Z) * (q.X - o.X)
	end
	-- the shortest flat distance between the segments p0-p1 and q0-q1, and a point of the first where it is
	local function between(p0: Vector3, p1: Vector3, q0: Vector3, q1: Vector3): (number, Vector3)
		local c0, c1 = cross(p0, p1, q0), cross(p0, p1, q1)
		if c0 * c1 < 0 and cross(q0, q1, p0) * cross(q0, q1, p1) < 0 then return 0, q0:Lerp(q1, c0 / (c0 - c1)) end
		local best, where = math.huge, p0
		for _, c in { { q0, p0, p1, true }, { q1, p0, p1, true }, { p0, q0, q1, false }, { p1, q0, q1, false } } do
			local dist, u = segD(c[2].X, c[2].Z, c[3].X, c[3].Z, c[1].X, c[1].Z)
			if dist < best then best, where = dist, if c[4] then c[2]:Lerp(c[3], u) else c[1] end
		end
		return best, where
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
			local reach = p.half + q.half
			-- (far apart: their boxes do not come within reach)
			if math.min(q.a.X, q.b.X) - math.max(p.a.X, p.b.X) > reach or math.min(p.a.X, p.b.X) - math.max(q.a.X, q.b.X) > reach
				or math.min(q.a.Z, q.b.Z) - math.max(p.a.Z, p.b.Z) > reach or math.min(p.a.Z, p.b.Z) - math.max(q.a.Z, q.b.Z) > reach then
				continue
			end
			local same = p.ch == q.ch
			if same and (p.ch.closed or q.from - p.to < 200) then continue end
			local dist, near = between(p.a, p.b, q.a, q.b)
			assert(dist >= reach - 0.01 or (not same and shares(p.ch, q.ch, near, reach + 60)),
				("decks overlap: %s and %s near (%.0f, %.0f)"):format(p.ch.name, q.ch.name, near.X, near.Z))
		end
	end
end
return W
