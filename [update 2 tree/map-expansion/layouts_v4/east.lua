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
			local s = { ax = a.X, az = a.Z, ay = a.Y, bx = b.X, bz = b.Z, by = b.Y, full = full, blend = if ch.kind == "highway" then 120 else 36,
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
