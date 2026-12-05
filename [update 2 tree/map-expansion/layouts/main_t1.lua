-- map-expansion/layouts/main.lua: the MAINLAND (contracts/E_mainland_frame.md; layout.lua's region "main"), as data in
-- south's layout shape for the same builders: the land round the old map and Halo City grown west, north and east, and
-- the sea round it; the land parts of the new highways (Eastway, Halo Bridge North, Halo Spur, Mesa Road, North Spur,
-- Westway), Jackpot City's streets and three towns' streets, every join where a road meets a highway (an exit and a
-- merge lane, the game's slip roads); the world's border. Frames only: no buildings, props, tunnels, sidewalks,
-- signals or signs (the city kit builds those from W.Grids).
-- Halo City is moved by 35_halo_move.lua by T = (+2,048, 0, -5,120) before this layout's roads go in: its nodes C2JW and
-- C2BS_33 and the Midway's new last node C2MW_61 are named here where they stand after it.
-- Every number is world studs, +x east, +z south.
-- THE FOURTH WORLD LAYOUT (contracts/L_cities_closer.md, 2026-11-21: the user drove the built frames and found Neon
-- Harbor and Summit City too far; the approved picture: tools/frame_overview_v4.py): THE MAINLAND'S EMPTY WEST AND
-- EAST ENDS ARE TRIMMED. Three west corners and the east coast south of Halo City's cape step in (LAND_V4), the
-- Westway ends at (-7950, 0) and the Eastway at (11900, 576), straight on along z 576. Nothing else of the mainland
-- moves: every other chain, node name, slip row and signal comes out as the third layout gave it. The ground that
-- stops being land is written again as sea by 20_terrain.lua "reshape" (W.Reshape, below: its tiles hold terrain
-- today).
-- TWO SWITCHES, both nil for every ordinary run (the runner clears them as it clears _G.MX_REGION):
--   _G.MX_MAIN_V3 = true    this file is the third layout again (the land and the two highways' ends as built on
--                           2026-11-21 13:54Z) with the same W.Reshape tiles: "reshape" run with it set writes the
--                           trimmed ground back as it was (the trim's undo);
--   _G.MX_RESHAPE = "halo"  W.Reshape is Halo City's old ground (the third layout's W.Reshape, run once on 2026-11-21
--                           after the city had moved): only a build from nothing needs it again.
local C = ...
local V3 = Vector3.new
local W = {}
local AS_BUILT = _G.MX_MAIN_V3 == true
W.root, W.label, W.tag = "MXMain", "MX Main", "main"
-- its road data block right after south's; its junctions with lights are Jackpot City's (MXJ_...); the WorldBounds line
-- it replaces is the one south's block wrote; its slip-road rows stand between its own comment lines; it names nodes of
-- other blocks (City 2's moved ones, south's MXHB_01), so the new module is run before it is written
W.net = { name = "MX MAIN", after = "-- MX SOUTH END\n", prefix = "MXJ_", wasNote = " -- MX SOUTH: max was x 11150, z 2950", run = true }
W.Records = { beds = "MainBeds", bounds = "MainBounds", walls = "MainWalls", cuts = "MainCuts" }
W.TerrainRecord = "MainTerrain"
-- the traffic cap it raises (60_world "traffic"): the plan with the mainland is 1,781 cars
W.TrafficCap = { from = "	MaxCars = 1600, -- MX SOUTH: was 900; CITY2: was 700;", to = "	MaxCars = 2000, -- MX MAIN: was 1600; MX SOUTH: was 900; CITY2: was 700;", was = 1600, now = 2000 }
W.TOP = 0.4
W.SURF = -0.2 -- the plain's visible ground
W.SEA = -3
W.FLOOR = -22
W.OldShore = 2290 -- the old map's south shore: the mainland's south side carries it on west and east
local ROOT = W.root
local HALF = 33 -- a highway's half width: six lanes, no breakdown lane (the user, 2026-11-21)
local NOSE = 10 -- build/map/sliproads.lua's NOSE_PAD: a junction's opening in a highway's barrier = half the road + this
local SLIP = { exit = 110, merge = 110, reach = 80 } -- south's (the old Ring's own numbers of 2026-10-27)
-- density: the share of the old Coast highway's AI traffic these trunks carry (Shared/Traffic; measured 2026-11-21 on the
-- place's own planner: at 1 the five trunks carry 712 cars, the whole plan 2,242; at 0.35 they carry 251, the plan 1,781)
local HW = { kind = "highway", width = 2 * HALF, lanes = 6, speed = 95, root = ROOT, lampStep = 300, density = 0.35 }
local WIDE = { kind = "road", width = 52, lanes = 4, speed = 70 } -- south's boulevard
local NARROW = { kind = "road", width = 36, lanes = 2, speed = 55 } -- south's street
local WALK = { wide = 14, narrow = 12 }
local EDGE = NARROW.width / 2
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
local function grow(b: any, by: number): any
	return { x0 = b.x0 - by, x1 = b.x1 + by, z0 = b.z0 - by, z1 = b.z1 + by }
end
-- a place's node name, prefix .. x .. "_" .. z, a minus written "m" (60_world keeps junction names of letters, digits
-- and _ in RoadNetwork.Signals)
local function nodeName(prefix: string, x: number, z: number): string
	local function n(v: number): string
		return if v < 0 then ("m%d"):format(-v) else ("%d"):format(v)
	end
	return prefix .. n(x) .. "_" .. n(z)
end

----------------------------------------------------------------------------------------
-- THE LAND: the contract's corners, counter-clockwise in (x, z) so the land is left of each edge; the corners rounded
-- with radius 600 as south's island (the polygon moved in by 600 and grown again: the outward corners round, the two
-- inward ones at the north cape's sides stay sharp). Its south side is the old shore line z 2,290 carried west and east.
----------------------------------------------------------------------------------------
-- THE THIRD LAYOUT'S LAND (as built) and THE FOURTH'S (the approved picture's MAIN): the west end's three corners moved
-- in by 1,400 .. 1,500; east, Halo City's cape stays (the shore x 14,600 down to z -3,300) and the coast south of it
-- steps back west to x 13,000 .. 12,000 (two inward corners there: they stay sharp, as the north cape's).
local LAND_V3 = { { -9000, 2290 }, { -9800, 300 }, { -9200, -2200 }, { -6500, -4200 }, { -4200, -6900 }, { -1600, -8400 }, { -900, -9500 },
	{ 1500, -9500 }, { 2200, -8400 }, { 6500, -8200 }, { 12300, -7800 }, { 14600, -5800 }, { 14600, -2500 }, { 14200, 2290 } }
local LAND_V4 = { { -7600, 2290 }, { -8300, 300 }, { -7700, -2200 }, { -6500, -4200 }, { -4200, -6900 }, { -1600, -8400 }, { -900, -9500 },
	{ 1500, -9500 }, { 2200, -8400 }, { 6500, -8200 }, { 12300, -7800 }, { 14600, -5800 }, { 14600, -3300 }, { 13000, -2600 }, { 12300, -200 },
	{ 12000, 2290 } }
local LAND = if AS_BUILT then LAND_V3 else LAND_V4
local ROUND = 600
W.Land = { corners = LAND, round = ROUND }
local function coreOf(land: { { number } }): { { number } }
	local core, area = {}, 0
	for i, a in land do
		local p, q = land[(i - 2) % #land + 1], land[i % #land + 1]
		local u1, u2 = V3(a[1] - p[1], 0, a[2] - p[2]).Unit, V3(q[1] - a[1], 0, q[2] - a[2]).Unit
		local n1, n2 = V3(-u1.Z, 0, u1.X), V3(-u2.Z, 0, u2.X)
		local c = V3(a[1], 0, a[2]) + (n1 + n2) * (ROUND / (1 + n1:Dot(n2)))
		core[i] = { c.X, c.Z }
		area += a[1] * q[2] - q[1] * a[2]
	end
	assert(area > 0, "the land's corners are not counter-clockwise")
	return core
end
local CORE = coreOf(LAND)
-- signed distance to the mainland's shore (negative on land)
local function shoreD(x: number, z: number): number
	return polyD(CORE, x, z) - ROUND
end
-- (the same for the builders. While 20_terrain.lua "reshape" runs (it sets W.ClearTo before the tile writer sorts its
-- tiles: 20_terrain.lua:43, city2/20_terrain.lua:38-45) no tile reads farther than 190 off the shore, so the writer
-- lays every tile of W.Reshape voxel by voxel from W.height ("shaped") and clears it to W.ClearTo: its plain "sea"
-- fill would leave the old land standing above the water. Every other reader gets the true distance.)
function W.sdf(x: number, z: number): number
	local d = shoreD(x, z)
	return if W.ClearTo then math.min(d, 190) else d
end

-- TODAY'S TERRAIN: the old map's ground (build/map/terrain.lua fills x -2,800 .. 4,000, z -2,400 .. 3,600) and City 2's
-- slab (x 4,000 .. 11,424, z -2,400 .. 3,744), the sea south of their shore. The new tiles stop at these edges, so none
-- straddles one (on 0-aligned tiles of 256 the old edges' tiles would be kept whole and leave strips 16 and 160 wide
-- with no ground); a new tile that holds terrain all the same (a backdrop mountain reaching over an edge) is merged
-- with it (W.MergeHeld).
local OLD = { { x0 = -2800, x1 = 4000, z0 = -2400, z1 = 3600 }, { x0 = 4000, x1 = 11424, z0 = -2400, z1 = 3744 } }
W.Old = OLD
local SLAB2 = OLD[2]
local function oldD(x: number, z: number): number
	return math.min(boxD(OLD[1], x, z), boxD(OLD[2], x, z))
end
-- WHAT IS WRITTEN (20_terrain.lua): x -11,008 .. 15,616, z -10,496 .. 3,744 less today's terrain and stage 1's sea, plus
-- the strip x -11,008 .. -3,072, z 3,744 .. 5,120 (sea). Tiles of 256 from each slab's west and north edge, the last ones
-- cut to its far edges.
W.Slabs = {
	{ x0 = -11008, x1 = 15616, z0 = -10496, z1 = -2400 }, -- north of everything today
	{ x0 = -11008, x1 = -2800, z0 = -2400, z1 = 3600 }, -- west of the old map
	{ x0 = -11008, x1 = -3072, z0 = 3600, z1 = 5120 }, -- west of stage 1's sea (its first slab starts at x -3,072)
	{ x0 = 11424, x1 = 15616, z0 = -2400, z1 = 2976 }, -- east of City 2's slab
	{ x0 = 12192, x1 = 15616, z0 = 2976, z1 = 3744 }, -- east of stage 1's third slab
}
W.MergeX = -math.huge -- (every tile far from the land is plain sea)
W.MergeHeld = true

----------------------------------------------------------------------------------------
-- HALO CITY: City 2's own layout (where it was built) gives its ground at the new place (rule 2), its old beltway (the
-- old ground's reshape) and the Midway, which stays where it is
----------------------------------------------------------------------------------------
local C2 = C.city2("layout.lua")
local MOVE = { x = 2048, z = -5120 } -- 35_halo_move.lua's T
local function beltNew(x: number, z: number): number
	return C2.beltD(x - MOVE.x, z - MOVE.z)
end
-- (cheap first: the moved beltway's box; farther than 800 from it no rule of Halo City's applies)
local BELT_BOX = { x0 = 6950 + MOVE.x, x1 = 10850 + MOVE.x, z0 = -1050 + MOVE.z, z1 = 2050 + MOVE.z }

----------------------------------------------------------------------------------------
-- THE ROADS
----------------------------------------------------------------------------------------
W.Chains, W.Slips, W.Signals, W.Existing, W.Grids = {}, {}, {}, {}, {}
-- the nodes of other blocks this layout's roads start or end at: the Midway's new end, Halo City's west junction and
-- its beltway's south node (where they stand after the move), south's Halo Bridge's first node, the old Ring's north
-- node where the North boulevard meets it (RoadNetwork's pin "RN_N" at x 360) and the Coast highway's node C003
-- (-1700, -110), where its north leg, coming west from the Ring, begins its bend south (RoadNetwork.CoastBounds)
for _, name in { "C2MW_61", "C2JW", "C2BS_33", "MXHB_01", "RN_N", "C003" } do W.Existing[name] = true end

-- south's fillet (g1_network.py's): a polyline through `verts`, each inner corner rounded (radius up to `radius`, at most
-- what 0.45 of the shorter leg allows), straights cut at most maxLine apart and at every pin on them, arcs at most
-- maxChord; also each arc's first and last point (indexes), for the junction rule
local function fillet(verts: { Vector3 }, radius: number, maxLine: number, maxChord: number, pins: { Vector3 }): ({ Vector3 }, { { number } })
	local out, arcs = { verts[1] }, {}
	local function line(b: Vector3)
		local a = out[#out]
		local len = (b - a).Magnitude
		if len < 0.5 then return end
		local u = (b - a).Unit
		local stops = { 0, len }
		for _, p in pins do
			local t = (p - a):Dot(u)
			if t > 1 and t < len - 1 and ((p - a) - u * t).Magnitude < 0.01 then table.insert(stops, t) end
		end
		table.sort(stops)
		for k = 2, #stops do
			local n = math.ceil((stops[k] - stops[k - 1]) / maxLine)
			for m = 1, n do
				table.insert(out, if k == #stops and m == n then b else a + u * (stops[k - 1] + (stops[k] - stops[k - 1]) * m / n))
			end
		end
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
				local first = #out
				local sign = if au.X * wu.Z - au.Z * wu.X >= 0 then 1 else -1
				local r = -V3(-au.Z, 0, au.X) * (R * sign) -- from the arc's centre to its start
				local n = math.max(2, math.ceil(R * th / maxChord))
				for k = 1, n do
					local ang = sign * th * k / n
					table.insert(out, s - r + V3(r.X * math.cos(ang) - r.Z * math.sin(ang), 0, r.X * math.sin(ang) + r.Z * math.cos(ang)))
				end
				table.insert(arcs, { first, #out })
			end
		end
	end
	return out, arcs
end

-- A HIGHWAY of this layout (66 wide, 6 lanes, 95, on the ground; lamps beside it every 300; bends of radius 600,
-- straights cut at most 300 apart): through h.verts, from h.first / to h.last (an existing node's name; else nodes of its
-- own, prefix .. nn), with a node at each of its junctions (h.junctions). Gate G1's rule: its first and last stretches
-- (h.cut0 / h.cut1: 150 unless given, 0 = none) are chains of their own with no AI traffic. h.trim0 / stop0 / trim1 /
-- stop1 / endWall for its ends; h.slip0 / slip1 = exit and merge lanes at that end (no lamp where they run); h.bend = it
-- forks off an old highway where that one bends (below). Returns join(...) for the roads that meet it and, for a fork,
-- fork = its opening in the old highway's barrier (10_clear).
local FAR = {} -- (94_map_check.lua) each highway's far end: { name, its last vert }
local function highway(h: any): any
	local n0 = #h.verts
	table.insert(FAR, { h.name, h.verts[n0] })
	local u0 = (h.verts[2] - h.verts[1]).Unit
	local u1 = (h.verts[n0] - h.verts[n0 - 1]).Unit
	local cut0, cut1 = h.cut0 or 150, h.cut1 or 150
	local stub0, stub1 = h.verts[1] + u0 * cut0, h.verts[n0] - u1 * cut1
	local pins = table.clone(h.junctions or {})
	if cut0 > 0 then table.insert(pins, stub0) end
	if cut1 > 0 then table.insert(pins, stub1) end
	local line, arcs = fillet(h.verts, 600, 300, 80, pins)
	local S = { 0 }
	for i = 2, #line do S[i] = S[i - 1] + (line[i] - line[i - 1]).Magnitude end
	local function index(p: Vector3): number
		for i, q in line do
			if math.abs(q.X - p.X) < 0.01 and math.abs(q.Z - p.Z) < 0.01 then return i end
		end
		error(h.name .. ": no node at " .. tostring(p))
	end
	for _, p in pins do index(p) end -- (every pin lies on a straight: it is a node)
	-- the junction rule (gate G1's lesson): a junction lies on a straight, 50+ clear of every bend
	for _, j in h.junctions or {} do
		local i = index(j)
		for _, a in arcs do
			assert(S[i] <= S[a[1]] - 50 or S[i] >= S[a[2]] + 50, h.name .. ": a junction within 50 of a bend at " .. tostring(j))
		end
	end
	local names = {}
	for i in line do
		names[i] = if i == 1 and h.first then h.first elseif i == #line and h.last then h.last else ("%s%02d"):format(h.prefix, i)
	end
	local pieces = {}
	local function piece(i0: number, i1: number, suffix: string, extra: any)
		local ch = with(HW, extra)
		ch.name = h.name .. suffix
		ch.pts, ch.nodes = table.move(line, i0, i1, 1, {}), table.move(names, i0, i1, 1, {})
		if h.traffic == false then ch.traffic = false end
		table.insert(W.Chains, ch)
		table.insert(pieces, { chain = ch, i0 = i0, i1 = i1 })
	end
	local i0 = if cut0 > 0 then index(stub0) else 1
	local i1 = if cut1 > 0 then index(stub1) else #line
	if i0 > 1 then piece(1, i0, "Stub0", { traffic = false }) end
	piece(i0, i1, "", {})
	if i1 < #line then piece(i1, #line, "Stub1", { traffic = false }) end
	-- its two ends
	local head, tail = pieces[1].chain, pieces[#pieces].chain
	head.trim0, head.stop0 = h.trim0, h.stop0
	tail.trim1, tail.stop1, tail.endWall = h.trim1, h.stop1, h.endWall
	local function length(ch: any): number
		local len = -(ch.trim0 or 0) - (ch.trim1 or 0)
		for i = 2, #ch.pts do len += (ch.pts[i] - ch.pts[i - 1]).Magnitude end
		return len
	end
	if h.slip0 then head.lampGaps = { { -1, SLIP.reach + 20 - (head.trim0 or 0) } } end
	if h.slip1 then
		local len = length(tail)
		tail.lampGaps = tail.lampGaps or {}
		table.insert(tail.lampGaps, { len - (SLIP.reach + 20 - (tail.trim1 or 0)), len + 1 })
	end
	local info = { name = h.name }
	-- A FORK (h.bend = the old highway's bend: its centre x / z, radius r, its deck and barrier `reach` off its line), as
	-- south's Coast Bridge forks off at C150: the deck begins AT the old highway's node at its width (both are 66, so no
	-- widths table: south's is all 66 too), 0.05 under it, and runs straight on where that one bends. The bend's outer
	-- barrier crosses this deck from its start to where it meets this road's barrier on the bend's side (worked out from
	-- the geometry: the side the bend's centre lies on); 10_clear opens it along those first `open` studs, `across` each
	-- side of the line. This road's barrier on that side begins there, and no lamp stands before it.
	if h.bend then
		local b = h.bend
		local lat = (V3(b.x, 0, b.z) - line[1]):Dot(V3(-u0.Z, 0, u0.X)) -- (the bend's centre off this line, right positive)
		local side = if lat > 0 then 1 else -1
		local open = math.sqrt((b.r + b.reach - 1) ^ 2 - (math.abs(lat) - (HALF + 1)) ^ 2) + 3
		head.lowStart = true
		head.barrierGaps = { [side] = { { -1, open } } }
		head.lampGaps = { { -1, open + 60 } }
		info.fork = { bend = { x = b.x, z = b.z, r = b.r }, open = open, across = HALF + 2 }
	end
	-- a road meeting this highway at its node (x, z), `half` its half width, running off toward `toward`: the opening in
	-- this highway's barrier on that side (the slip roads' nose fills it) and no lamp within 150 of it, where the lanes run
	function info.join(x: number, z: number, half: number, toward: Vector3): string
		local i = index(V3(x, 0, z))
		for _, pc in pieces do
			if i > pc.i0 and i < pc.i1 then
				local ch = pc.chain
				local k = i - pc.i0 + 1
				local d = (line[i + 1] - line[i - 1]).Unit
				local to = toward - line[i]
				local at = -(ch.trim0 or 0)
				for m = 2, k do at += (ch.pts[m] - ch.pts[m - 1]).Magnitude end
				ch.mouths = ch.mouths or {}
				table.insert(ch.mouths, { side = if -d.Z * to.X + d.X * to.Z > 0 then 1 else -1, i = k, half = half + NOSE })
				ch.lampGaps = ch.lampGaps or {}
				table.insert(ch.lampGaps, { at - 150, at + 150 })
				return names[i]
			end
		end
		error(h.name .. ": a junction at the end of one of its pieces: " .. x .. ", " .. z)
	end
	return info
end
-- (x, z) as a flat point
local function P(x: number, z: number): Vector3
	return V3(x, 0, z)
end

-- EASTWAY [MXEW_]: on from the Midway's new end (C2MW_61) due east along z 576 over Halo City's old ground, straight
-- on past the Halo Spur's junction to its end at x 11,900, short of the trimmed east shore (the third layout: a bend
-- at x 11,400 and on to (14150, 120)); its last 150 its no-traffic end piece. Its first deck piece continues the
-- Midway: the Midway's deck stops 33 short of its old junction (City 2's layout: trim1 33 at C2JW), so this one
-- reaches back those 33 (trim0 -33), the Midway's width, no stop line. Junctions at x 7,900 (the east town), 8,900
-- (the Halo Bridge North) and 10,948 (the Halo Spur): its nodes up to that junction keep the third layout's names.
local EW = highway({ name = "Eastway", prefix = "MXEW_", first = "C2MW_61",
	verts = if AS_BUILT then { P(6950, 576), P(11400, 576), P(13000, 300), P(14150, 120) } else { P(6950, 576), P(11900, 576) },
	junctions = { P(7900, 576), P(8900, 576), P(10948, 576) }, trim0 = -HALF, endWall = true })
-- (10_clear.lua) THE OLD ROADS' PAINT THAT IS WRONG NOW: the Midway's stop line, still painted across its inbound lanes
-- where its deck once ended at the beltway and the Eastway now carries on. City 2's road layer paints it 2.5 before the
-- deck's end (its trim1 33 before the last node), from 1.6 off the centre to 1.2 inside the lanes' edge (a highway's
-- lanes are 66 there), 1.2 wide; inbound = the right of travel.
do
	local mw
	for _, ch in C2.Chains do
		if ch.name == "Midway" then mw = ch end
	end
	local e, p = mw.pts[#mw.pts], mw.pts[#mw.pts - 1]
	local u = V3(e.X - p.X, 0, e.Z - p.Z).Unit
	local r = V3(-u.Z, 0, u.X)
	local at = V3(e.X, 0, e.Z) - u * (mw.trim1 + 2.5)
	W.PaintOut = { { what = "the Midway's old stop line", a = at + r * 1.6, b = at + r * (66 / 2 - 1.2), width = 1.2 } }
end
-- HALO BRIDGE NORTH [MXHN_]: from the Eastway south to south's Halo Bridge, whose first node MXHB_01 (8900, 2050) is its
-- own now (layouts/south.lua); no AI traffic, one chain; its deck meets the bridge's at full width
local hbn = EW.join(8900, 576, HALF, P(8900, 900))
highway({ name = "HaloBridgeNorth", prefix = "MXHN_", first = hbn, last = "MXHB_01", verts = { P(8900, 576), P(8900, 2050) },
	cut0 = 0, cut1 = 0, traffic = false, trim0 = HALF, slip0 = true })
table.insert(W.Slips, { node = hbn, road = "HaloBridgeNorth", exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
-- HALO SPUR [MXHS_]: from the Eastway due north to the moved beltway's south side at C2BS_33, where south's 10_clear
-- opened its barrier for the Halo Bridge (the opening moved with the city; this layout's 10_clear makes it when south's
-- has been run again without it)
local hs = EW.join(10948, 576, HALF, P(10948, 0))
highway({ name = "HaloSpur", prefix = "MXHS_", first = hs, last = "C2BS_33", verts = { P(10948, 576), P(10948, -3070) },
	trim0 = HALF, trim1 = HALF, slip0 = true, slip1 = true })
table.insert(W.Slips, { node = hs, road = "HaloSpurStub0", exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
table.insert(W.Slips, { node = "C2BS_33", road = "HaloSpurStub1", exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
-- MESA ROAD [MXMR_]: from the moved beltway's west junction C2JW west to Jackpot City's east back street. At C2JW it
-- arrives as the Midway did before the move (City 2's layout: its deck stops at the beltway's edge, trim 33, with a stop
-- line; the beltway's barrier is open there, 37 each side: the old Midway's opening, moved with it); at Jackpot City it
-- ends flat at the back street's crossing with the WIDE cross street, a junction with lights.
local MESA_END = nodeName("MXJ_", 1300, -5480)
highway({ name = "MesaRoad", prefix = "MXMR_", first = "C2JW", last = MESA_END, verts = { P(8998, -4544), P(7200, -4544), P(4600, -5480), P(1300, -5480) },
	trim0 = HALF, stop0 = true, trim1 = EDGE, stop1 = true })
-- NORTH SPUR [MXNS_]: from the old Ring's north side at RN_N (360, -1150: the node where the North boulevard meets it
-- from the inside) north past the north town, round to Jackpot City's west side and on to the north cape
local LINKS_Z = { -4840, -5480, -6120, -6760 }
local nsJunctions = { P(360, -2950) }
for _, z in LINKS_Z do table.insert(nsJunctions, P(-700, z)) end
local NS = highway({ name = "NorthSpur", prefix = "MXNS_", first = "RN_N", verts = { P(360, -1150), P(360, -3500), P(-700, -4300), P(-700, -7900), P(300, -8700), P(300, -9100) },
	junctions = nsJunctions, trim0 = HALF, slip0 = true, endWall = true })
table.insert(W.Slips, { node = "RN_N", road = "NorthSpurStub0", exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
-- WESTWAY [MXWW_]: forks off the old Coast highway at C003, where its north leg (coming west from the Ring along z -110)
-- begins its bend south round (-1700, 190), radius 300 (RoadNetwork.CoastBounds; its deck and barrier reach 35, as at
-- C150): straight on due west along z -110 to x -3,000, then (-4400, -700) and (-5800, 0), then due west along z 0 to
-- x -7,950, short of the trimmed west shore (the third layout: x -9,400); all on the ground. No slip road at its start
-- (lanes that run straight on need none, as south's Coast Bridge's); its no-traffic first piece is 450 long, as that
-- bridge's (it runs beside the old highway's bend), its last 150. A junction at x -6,800 (the west town): its nodes up
-- to that junction keep the third layout's names.
local WW = highway({ name = "Westway", prefix = "MXWW_", first = "C003",
	verts = { P(-1700, -110), P(-3000, -110), P(-4400, -700), P(-5800, 0), P(if AS_BUILT then -9400 else -7950, 0) },
	cut0 = 450, junctions = { P(-6800, 0) }, bend = { x = -1700, z = 190, r = 300, reach = 35 }, endWall = true })

-- A STREET GRID (Jackpot City, the towns), as south's grid: `runs` = streets laid as one chain each through their
-- crossings; `crosses` = the streets across them, one chain per block between two runs, trimmed to the runs' deck
-- edges with a stop line (a block past the outermost run ends there: a dead end). axis "z": the runs go north-south
-- (a run's `at` is its x, from / to its z), "x": east-west. A run's end on a crossing reaches over it to the cross
-- street's far side (at a corner no paint or lamp there, at a T a junction box); a run may start at a highway's node
-- (`join`: its deck from the highway's edge, the exit and merge lanes there). Node names prefix .. x_z. `lights`:
-- junctions with lights where a wide street meets; `extra` = a crossing's half width where a wider road meets it.
local function grid(g: any)
	local function at(u: number, v: number): Vector3
		return if g.axis == "z" then P(v, u) else P(u, v)
	end
	local function name(u: number, v: number): string
		local p = at(u, v)
		return nodeName(g.prefix, p.X, p.Z)
	end
	local function meets(r: any, c: any): boolean
		return c.at >= math.min(r.from, r.to) and c.at <= math.max(r.from, r.to) and r.at >= math.min(c.from, c.to) and r.at <= math.max(c.from, c.to)
	end
	local function half(line: any): number
		return (if line.wide then WIDE else NARROW).width / 2
	end
	local function street(wide: boolean, extra: any): any
		local walk = if not PEDS then nil elseif wide then WALK.wide else WALK.narrow
		return with(with(if wide then WIDE else NARROW, { root = ROOT, lampStep = LAMPS, district = g.district, sidewalk = walk }), extra)
	end
	for _, r in g.runs do
		local crossAt = {}
		local us = { r.from, r.to }
		for _, c in g.crosses do
			if meets(r, c) then
				crossAt[c.at] = c
				if c.at ~= r.from and c.at ~= r.to then table.insert(us, c.at) end
			end
		end
		table.sort(us, function(a, b) return math.abs(a - r.from) < math.abs(b - r.from) end)
		local pts, nodes, junctions = {}, {}, {}
		for k, u in us do
			pts[k], nodes[k] = at(u, r.at), name(u, r.at)
			local c = crossAt[u]
			if c and k > 1 and k < #us then
				table.insert(junctions, { i = k, half = math.max(half(c), g.extra[nodes[k]] or 0) })
				if g.lights and (r.wide or c.wide) then table.insert(W.Signals, nodes[k]) end
			end
		end
		local ch = street(r.wide, { name = g.tag .. r.name, pts = pts, nodes = nodes, junctions = junctions })
		local span = math.abs(r.to - r.from)
		if r.join then
			nodes[1] = r.join
			ch.trim0, ch.lampGaps = HALF, { { -1, SLIP.reach + 20 - HALF } }
			table.insert(W.Slips, { node = r.join, street = nodes[2], exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
		end
		-- the ends that lie on a crossing reach over it
		local ends = { { k = 1, u = r.from }, { k = #us, u = r.to } }
		local reachOver = {}
		for e, en in ends do
			local c = crossAt[en.u]
			if c and not (e == 1 and r.join) then
				reachOver[e] = c
				if e == 1 then ch.trim0 = -half(c) else ch.trim1 = -half(c) end
				if g.lights and (r.wide or c.wide) then table.insert(W.Signals, nodes[en.k]) end
			end
		end
		local total = span - (ch.trim0 or 0) - (ch.trim1 or 0)
		for e, c in reachOver do
			local h2 = 2 * half(c)
			if c.from == r.at or c.to == r.at then
				-- a corner: the cross street ends here too
				ch.noPaint = ch.noPaint or {}
				ch.lampGaps = ch.lampGaps or {}
				table.insert(ch.noPaint, if e == 1 then { -1, h2 + 1.5 } else { total - h2 - 1.5, total + 1 })
				table.insert(ch.lampGaps, if e == 1 then { -1, h2 + 16 } else { total - h2 - 16, total + 1 })
			else
				table.insert(junctions, { i = if e == 1 then 1 else #us, half = h2 })
			end
		end
		table.insert(W.Chains, ch)
	end
	for ci, c in g.crosses do
		local met = {}
		for _, r in g.runs do
			if meets(r, c) then table.insert(met, r) end
		end
		table.sort(met, function(a, b) return math.abs(a.at - c.from) < math.abs(b.at - c.from) end)
		local vs = {}
		if #met == 0 or met[1].at ~= c.from then table.insert(vs, { v = c.from }) end
		for _, r in met do table.insert(vs, { v = r.at, run = r }) end
		if vs[#vs].v ~= c.to then table.insert(vs, { v = c.to }) end
		for b = 1, #vs - 1 do
			local a, e = vs[b], vs[b + 1]
			local ch = street(c.wide, { name = ("%sSt%d_%d"):format(g.tag, ci - 1, b - 1), pts = { at(c.at, a.v), at(c.at, e.v) },
				nodes = { name(c.at, a.v), name(c.at, e.v) } })
			if a.run then ch.trim0, ch.stop0 = half(a.run), true end
			if e.run then ch.trim1, ch.stop1 = half(e.run), true end
			table.insert(W.Chains, ch)
		end
	end
	-- the kit's data (south's W.CityC shape: xs = the north-south streets, zs = the east-west ones)
	local ns, ew = if g.axis == "z" then g.runs else g.crosses, if g.axis == "z" then g.crosses else g.runs
	local xs, zs, wideX, wideZ = {}, {}, {}, {}
	for i, l in ns do
		xs[i] = l.at
		if l.wide then wideX[i] = true end
	end
	for i, l in ew do
		zs[i] = l.at
		if l.wide then wideZ[i] = true end
	end
	-- (joinClear: 50_sidewalks starts a joining run's sidewalk where its lamps start, past the exit and merge lanes)
	table.insert(W.Grids, { tag = g.tag, district = g.district, prefix = g.prefix, axis = g.axis, runs = g.runs, crosses = g.crosses, box = g.box,
		xs = xs, zs = zs, wideX = wideX, wideZ = wideZ, widths = { wide = WIDE.width, narrow = NARROW.width }, sidewalk = WALK, ground = W.SURF,
		paved = g.paved, links = g.links, lights = g.lights, joinClear = SLIP.reach + 20 })
end

-- JACKPOT CITY (district "Jackpot"): the STRIP at x 400 (WIDE), the west frontage street x -300 and the east back street
-- x 1,300, z -4,200 .. -7,400; six cross streets from x -300 to 1,300 (z -5,480 WIDE: the Mesa Road comes in on it);
-- lights where the Strip or the WIDE cross street is involved (the back street's crossing with the Mesa Road too).
local JACKPOT = { x0 = -300, x1 = 1300, z0 = -7400, z1 = -4200 }
local jRuns = {
	{ at = -300, from = -4200, to = -7400, name = "AvWest" },
	{ at = 400, from = -4200, to = -7400, wide = true, name = "Strip" },
	{ at = 1300, from = -4200, to = -7400, name = "AvEast" },
}
local jCross = {}
for _, z in { -4200, -4840, -5480, -6120, -6760, -7400 } do table.insert(jCross, { at = z, from = -300, to = 1300, wide = z == -5480 }) end
local jLinks = {}
for _, z in LINKS_Z do table.insert(jLinks, { at = z, width = (if z == -5480 then WIDE else NARROW).width }) end
-- (links: where the grid's outside sidewalk is broken: the links west, and east the Mesa Road's deck with its barriers)
grid({ tag = "J", district = "Jackpot", prefix = "MXJ_", axis = "z", runs = jRuns, crosses = jCross, lights = true, extra = { [MESA_END] = HALF },
	box = { JACKPOT.x0, JACKPOT.z0, JACKPOT.x1, JACKPOT.z1 }, paved = JACKPOT, links = { w = jLinks, e = { { at = -5480, width = 2 * HALF + 4 } } } })
-- its links on to the North Spur (x -700), each by an exit and a merge lane: from the frontage street's deck edge with a
-- stop line there, to the spur's edge (the lanes leave and join it `reach` before)
for k, z in LINKS_Z do
	local wide = z == -5480
	local road = if wide then WIDE else NARROW
	local from = nodeName("MXJ_", -300, z)
	local spur = NS.join(-700, z, road.width / 2, P(-300, z))
	table.insert(W.Chains, with(road, { name = "JLink" .. (k - 1), root = ROOT, lampStep = LAMPS, district = "Jackpot", pts = { P(-300, z), P(-700, z) },
		nodes = { from, spur }, trim0 = EDGE, stop0 = true, trim1 = HALF, lampGaps = { { 400 - EDGE - SLIP.reach - 20, 401 } } }))
	table.insert(W.Slips, { node = spur, street = from, exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
end
-- THREE TOWNS (all NARROW, no lights): a main street from its highway through the town, residential streets across it
-- every 200 with one along each long edge, in a box 1,200 x 800; each residential street 36 wide with 60 clear both
-- sides for the yards (the user: "if you make a neighborhood make it so you can crash into fences": props later)
local TOWN = {
	W = { x0 = -7400, x1 = -6200, z0 = 200, z1 = 1000 },
	E = { x0 = 7300, x1 = 8500, z0 = 800, z1 = 1600 },
	N = { x0 = 700, x1 = 1900, z0 = -3500, z1 = -2700 },
}
local function across(z0: number, z1: number, from: number, to: number): { any }
	local list = {}
	for z = z0, z1, 200 do table.insert(list, { at = z, from = from, to = to }) end
	return list
end
grid({ tag = "TW", district = "TownWest", prefix = "MXTW_", axis = "z", box = { TOWN.W.x0, TOWN.W.z0, TOWN.W.x1, TOWN.W.z1 }, extra = {},
	runs = { { at = -6800, from = 0, to = 1000, name = "Main", join = WW.join(-6800, 0, EDGE, P(-6800, 200)) } },
	crosses = across(TOWN.W.z0, TOWN.W.z1, TOWN.W.x0, TOWN.W.x1) })
grid({ tag = "TE", district = "TownEast", prefix = "MXTE_", axis = "z", box = { TOWN.E.x0, TOWN.E.z0, TOWN.E.x1, TOWN.E.z1 }, extra = {},
	runs = { { at = 7900, from = 576, to = 1600, name = "Main", join = EW.join(7900, 576, EDGE, P(7900, 800)) } },
	crosses = across(TOWN.E.z0, TOWN.E.z1, TOWN.E.x0, TOWN.E.x1) })
-- (the north town's main street runs east-west, so its residential streets run north-south, every 200 from x 700 to
-- 1,900, and the streets along its long edges east-west at z -3,500 and -2,700)
do
	local B = TOWN.N
	local ns = {}
	for x = B.x0, B.x1, 200 do table.insert(ns, { at = x, from = B.z0, to = B.z1 }) end
	grid({ tag = "TN", district = "TownNorth", prefix = "MXTN_", axis = "x", box = { B.x0, B.z0, B.x1, B.z1 }, extra = {}, crosses = ns, runs = {
		{ at = -2950, from = 360, to = B.x1, name = "Main", join = NS.join(360, -2950, EDGE, P(700, -2950)) },
		{ at = B.z0, from = B.x0, to = B.x1, name = "EdgeNorth" },
		{ at = B.z1, from = B.x0, to = B.x1, name = "EdgeSouth" },
	} })
end
----------------------------------------------------------------------------------------
-- JACKPOT CITY'S STRUCTURE (contract Z2, 2026-11-22: contracts/Z_city_structure.md; the user: "cities seem structurally
-- basic", "roads of cities can be more complex"; the references Night City and Big USA City, refs/). ROADS ADDED to the
-- grid above; nothing that stands moves: every chain before this block keeps its nodes, names, places and options, and
-- the towns, the trunks, the beds, the ground and the maps come out as before (tools/z2_dump.luau proves it chain by
-- chain). This block's roads come after every other chain of the mainland, so every older edge of the road data keeps
-- its index. Every chain here: no AI traffic, district "Jackpot", no street lamps unless it says so, nodes MXJ_... (so
-- 45_signals.lua's Jackpot pass lays their stop signs). 71_structure_J.lua builds the rest from W.Z2 (below): the
-- junction plates, the cut sidewalks' corners, the sidewalks of these streets, the places, buildings and landmarks.
--   THE SKYWAY: leaves the North Spur at MXNS_32 by an exit and a merge lane (the game's slip-road path), climbs at 10 %
--     at most over the frontage street AvWest, runs level at y 21 over the west blocks, over the Strip at z -5,800 (106
--     from the two nearest NEON MILE gates), round to x 1,060 behind the east resorts and north over two cross streets,
--     then down at 10 % at most into the north-east block: 32 wide, on piers, barriers both sides (a neon line on their
--     tops: 71), 18+ clear over every street it crosses (16 asked); over four streets (AvWest, the Strip, the cross
--     streets z -6,120 and -6,760) and a court street. Its foot runs on as a street to a court, and a leg from AvEast.
--   TWO CIRCUSES at the Strip's ends: TOWER CIRCLE (north) and WELCOME CIRCLE (south): a ring 30 wide round an island,
--     its spoke the Strip run on 52 wide from its end T (lights: every approach there is under them already).
--   OLD TOWN (the north-west block): a street at the North Spur's north-east angle (38.7 degrees off the grid: a second
--     direction) from AvWest's corner MXJ_m300_m6760, two square crossings with side streets ending in courts (one the
--     market lane, 24 wide), ending in a square on the Strip.
--   THE CRESCENT (the block south of it): from that corner (south-east, the same angle) round to AvWest's next corner.
--   COURT STREETS: from AvEast's T's MXJ_1300_m6120 and MXJ_1300_m4840 (west-north-west: each stem's stop sign stands on
--     the other side) to courts, the first under the Skyway; a drive from AvWest's corner MXJ_m300_m4840 to a forecourt.
-- A street leaving the grid at a corner leaves it skew: its deck starts where it clears the decks met there (`trim0`),
-- the gap between (its mouth) is a junction plate 0.05 under the roads' top (71), the sidewalk strips the mouth, the
-- deck and the street's own sidewalks cross are cut (the grid's `diagonal.cuts`, read by 50_sidewalks.lua; 57_fill.lua's
-- kerb plan keeps off `diagonal.legs`) and what of each cut lies beside the street is laid again at the sidewalk's height
-- (71: W.Z2.fills).
----------------------------------------------------------------------------------------
do
	local Z = { chains = {}, order = {}, raised = {}, plates = {}, cuts = {}, fills = {}, circles = {}, legs = {}, pads = {}, walks = {} }
	W.Z2 = Z
	local JG
	for _, g in W.Grids do
		if g.tag == "J" then JG = g end
	end
	assert(JG, "Z2: the Jackpot grid is not in W.Grids")
	local SEP = 0.05 -- a plate's top under the road's top (the slip roads' own step)
	local WALKZ = 10 -- the sidewalks 71 lays along these streets
	Z.SEP, Z.WALK = SEP, WALKZ
	local where = {}
	for _, ch in W.Chains do
		for i, n in ch.nodes do where[n] = ch.pts[i] end
	end
	local function flat(v: Vector3): Vector3
		return V3(v.X, 0, v.Z)
	end
	local function perp(u: Vector3): Vector3
		return V3(u.Z, 0, -u.X)
	end
	-- the convex hull of flat points, counter-clockwise in (x, z) (its inside left of each edge: (-dz, dx))
	local function hull(pts: { Vector3 }): { Vector3 }
		local p = table.clone(pts)
		table.sort(p, function(a, b) return if a.X ~= b.X then a.X < b.X else a.Z < b.Z end)
		local function cross(o, a, b) return (a.X - o.X) * (b.Z - o.Z) - (a.Z - o.Z) * (b.X - o.X) end
		local lower, upper = {}, {}
		for _, q in p do
			while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], q) <= 1e-9 do table.remove(lower) end
			table.insert(lower, q)
		end
		for i = #p, 1, -1 do
			local q = p[i]
			while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], q) <= 1e-9 do table.remove(upper) end
			table.insert(upper, q)
		end
		table.remove(lower)
		table.remove(upper)
		for _, q in upper do table.insert(lower, q) end
		return lower
	end
	-- a convex polygon cut to the side of the line through a where nrm points (Sutherland-Hodgman)
	local function clipHalf(poly: { Vector3 }, a: Vector3, nrm: Vector3): { Vector3 }
		local out = {}
		for i, p in poly do
			local q = poly[i % #poly + 1]
			local dp, dq = (p - a):Dot(nrm), (q - a):Dot(nrm)
			if dp >= 0 then table.insert(out, p) end
			if (dp >= 0) ~= (dq >= 0) then table.insert(out, p:Lerp(q, dp / (dp - dq))) end
		end
		return out
	end
	local function area(poly: { Vector3 }): number
		local s = 0
		for i, p in poly do
			local q = poly[i % #poly + 1]
			s += p.X * q.Z - q.X * p.Z
		end
		return math.abs(s) / 2
	end
	-- a convex polygon less a convex one: convex pieces (inside the obstacle's edges 1 .. k-1, outside its edge k)
	local function minus(poly: { Vector3 }, obs: { Vector3 }): { { Vector3 } }
		if #poly < 3 or area(poly) < 0.05 then return {} end
		if #obs < 3 then return { poly } end
		local out, rest = {}, poly
		for i, a in obs do
			local d = (obs[i % #obs + 1] - a).Unit
			local inward = V3(-d.Z, 0, d.X)
			local outside = clipHalf(rest, a, -inward)
			if #outside >= 3 and area(outside) > 0.05 then table.insert(out, outside) end
			rest = clipHalf(rest, a, inward)
			if #rest < 3 or area(rest) < 0.05 then break end
		end
		return out
	end
	local function bbox(q: { Vector3 }): (number, number, number, number)
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, p in q do
			x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
		end
		return x0, x1, z0, z1
	end
	local function overlapArea(p: { Vector3 }, q: { Vector3 }): number
		local part = p
		for i, a in q do
			local d = (q[i % #q + 1] - a).Unit
			part = clipHalf(part, a, V3(-d.Z, 0, d.X))
			if #part < 3 then return 0 end
		end
		return area(part)
	end
	-- (an obstacle that only touches a piece, or lies beside it, leaves the piece whole: no needless cuts into wedges)
	local function minusAll(pieces: { { Vector3 } }, obstacles: { { Vector3 } }): { { Vector3 } }
		for _, obs in obstacles do
			local ox0, ox1, oz0, oz1 = bbox(obs)
			local nxt = {}
			for _, p in pieces do
				local px0, px1, pz0, pz1 = bbox(p)
				if px1 <= ox0 + 0.01 or ox1 <= px0 + 0.01 or pz1 <= oz0 + 0.01 or oz1 <= pz0 + 0.01 or overlapArea(p, obs) < 0.05 then
					table.insert(nxt, p)
				else
					for _, q in minus(p, obs) do table.insert(nxt, q) end
				end
			end
			pieces = nxt
		end
		return pieces
	end
	Z.hull, Z.clipHalf, Z.area, Z.minus, Z.minusAll = hull, clipHalf, area, minus, minusAll
	-- a chain's deck as 40_roads.lua lays it: its trims applied (a trim longer than the first piece swallows that piece's
	-- far point), a section at each point with its mitre (lib's L.sections), one flat quad a piece
	local UPV = V3(0, 1, 0)
	local function quadsOf(ch: any): { { Vector3 } }
		local pts = table.clone(ch.pts)
		local n = #pts
		while ch.trim0 and n > 2 and (pts[2] - pts[1]).Magnitude < ch.trim0 + 0.5 do
			table.remove(pts, 2)
			n -= 1
		end
		while ch.trim1 and n > 2 and (pts[n - 1] - pts[n]).Magnitude < ch.trim1 + 0.5 do
			table.remove(pts, n - 1)
			n -= 1
		end
		if ch.trim0 then pts[1] += (pts[2] - pts[1]).Unit * ch.trim0 end
		if ch.trim1 then pts[n] += (pts[n - 1] - pts[n]).Unit * ch.trim1 end
		local function sec(prev: Vector3?, p: Vector3, nxt: Vector3?): any
			local tin = if prev then flat(p - prev).Unit else nil
			local tout = if nxt then flat(nxt - p).Unit else nil
			local t = if tin and tout then tin + tout else (tin or tout) :: Vector3
			if t.Magnitude < 1e-4 then t = (tout or tin) :: Vector3 end
			t = t.Unit
			local r = t:Cross(UPV).Unit
			local m = 1
			if tin and tout then m = 1 / math.max(0.5, r:Dot(tin:Cross(UPV).Unit)) end
			return { c = flat(p), r = r, m = m }
		end
		local secs = {}
		for i = 1, n do secs[i] = sec(pts[i - 1], pts[i], pts[i + 1]) end
		if ch.closed then
			local j = sec(pts[n - 1], pts[1], pts[2])
			secs[1] = j
			secs[n] = { c = flat(pts[n]), r = j.r, m = j.m }
		end
		local out = {}
		local h = ch.width / 2
		for i = 1, n - 1 do
			if (pts[i + 1] - pts[i]).Magnitude >= 0.05 then
				local a, b = secs[i], secs[i + 1]
				table.insert(out, hull({ a.c + a.r * (h * a.m), a.c - a.r * (h * a.m), b.c + b.r * (h * b.m), b.c - b.r * (h * b.m) }))
			end
		end
		return out
	end
	Z.quadsOf = quadsOf
	-- the decks laid so far of every chain through a node: each piece's quad { poly, ch }
	local function decksAt(node: string): { any }
		local out = {}
		for _, ch in W.Chains do
			if table.find(ch.nodes, node) then
				for _, q in quadsOf(ch) do table.insert(out, { poly = q, ch = ch.name }) end
			end
		end
		return out
	end
	local function inPoly(q: { Vector3 }, p: Vector3): boolean
		for i, a in q do
			local b = q[i % #q + 1]
			if (b.X - a.X) * (p.Z - a.Z) - (b.Z - a.Z) * (p.X - a.X) < -1e-9 then return false end
		end
		return true
	end
	-- where a street from c along u, h half wide, clears the decks `rects`: the least t past which its end (11 points
	-- across) lies outside them all, to 150 further
	local function clearT(rects: { any }, c: Vector3, u: Vector3, h: number): number
		local n = perp(u)
		local function clear(t: number): boolean
			for k = -5, 5 do
				local p = c + u * t + n * (h * k / 5)
				for _, r in rects do
					if inPoly(r.poly, p) then return false end
				end
			end
			return true
		end
		local t = 0
		while true do
			assert(t < 400, "Z2: a street never clears the decks it leaves")
			if clear(t) then
				local ok = true
				for s = t, t + 150, 0.5 do
					if not clear(s) then
						ok = false
						break
					end
				end
				if ok then return math.ceil(t * 4) / 4 + 0.25 end
			end
			t += 0.25
		end
	end
	-- a street's band from t0 to t1 along u from c, h each side
	local function bandPoly(c: Vector3, u: Vector3, h: number, t0: number, t1: number): { Vector3 }
		local n = perp(u)
		return hull({ c + u * t0 + n * h, c + u * t0 - n * h, c + u * t1 + n * h, c + u * t1 - n * h })
	end
	-- the mouth: the part of a street's band from its node to t0 that no deck there covers (convex pieces)
	local function mouth(rects: { any }, c: Vector3, u: Vector3, h: number, t0: number): { { Vector3 } }
		if t0 < 0.5 then return {} end
		local obs = {}
		for _, r in rects do table.insert(obs, r.poly) end
		return minusAll({ bandPoly(c, u, h, 0, t0) }, obs)
	end
	-- the grid's sidewalk strips as lines (50_sidewalks.lua's linesOf), for the cuts
	local lines = {}
	for k, list in { JG.runs, JG.crosses } do
		for _, l in list do
			table.insert(lines, { ew = (JG.axis == "z") == (k == 2), at = l.at, lo = math.min(l.from, l.to), hi = math.max(l.from, l.to),
				h = (if l.wide then JG.widths.wide else JG.widths.narrow) / 2, w = if l.wide then JG.sidewalk.wide else JG.sidewalk.narrow })
		end
	end
	-- a strip's rect over [lo, hi] along its line, side s
	local function stripRect(l: any, s: number, lo: number, hi: number): { Vector3 }
		local c0, c1 = l.at + s * l.h, l.at + s * (l.h + l.w)
		local a0, a1 = math.min(c0, c1), math.max(c0, c1)
		local function P2(along: number, across: number): Vector3
			return if l.ew then V3(along, 0, across) else V3(across, 0, along)
		end
		return hull({ P2(lo, a0), P2(hi, a0), P2(hi, a1), P2(lo, a1) })
	end
	Z.lines, Z.stripRect = lines, stripRect
	-- THE STREETS' MAKER: a chain of this block (in W.Chains after every older one)
	local function road(ch: any): any
		ch.kind, ch.root, ch.district, ch.traffic = "road", ROOT, "Jackpot", false
		ch.lampStep = ch.lampStep or 1e6 -- (no street lamps: the light budget; the neon is by material)
		table.insert(W.Chains, ch)
		Z.chains[ch.name] = ch
		table.insert(Z.order, ch.name)
		return ch
	end
	-- A LEG from a node that stands (a corner of the grid) or of this block: its trim0, its mouth (a junction plate)
	local function leg(node: string, u: Vector3, h: number, walk: number?, only: string?): (number, any)
		local c = flat(where[node])
		local rects = {}
		for _, r in decksAt(node) do
			if not only or r.ch == only then table.insert(rects, r) end
		end
		local t0 = clearT(rects, c, u, h)
		local plate = mouth(rects, c, u, h, t0)
		local info = { node = node, c = c, u = u, h = h, t0 = t0, plate = plate, walk = walk or 0 }
		table.insert(Z.legs, info)
		for _, p in plate do table.insert(Z.plates, { at = node, poly = p }) end
		return t0, info
	end
	-- every grid strip a leg's mouth, deck and own sidewalks cross: cut along its line; what of the cut lies beside the
	-- street (not under its mouth or deck, nor under any other deck: a cut's range can reach a crossing street near its
	-- corner) is laid again at the sidewalk's height (W.Z2.fills, worked out at the end of the block)
	local pendingFills = {}
	local function cutsFor(info: any)
		local cover = table.clone(info.plate)
		table.insert(cover, bandPoly(info.c, info.u, info.h + info.walk, info.t0, info.t0 + 200))
		local road = table.clone(info.plate)
		table.insert(road, bandPoly(info.c, info.u, info.h, info.t0 - 0.01, info.t0 + 400))
		for _, l in lines do
			for _, s in { -1, 1 } do
				local lo, hi = math.huge, -math.huge
				local full = stripRect(l, s, l.lo - 60, l.hi + 60)
				for _, poly in cover do
					local part = full
					for i, a in poly do
						local d = (poly[i % #poly + 1] - a).Unit
						part = clipHalf(part, a, V3(-d.Z, 0, d.X))
						if #part < 3 then break end
					end
					if #part >= 3 and area(part) > 0.01 then
						for _, p in part do
							local along = if l.ew then p.X else p.Z
							lo, hi = math.min(lo, along), math.max(hi, along)
						end
					end
				end
				if lo < hi then
					lo, hi = math.max(math.floor(lo * 4) / 4 - 0.25, l.lo), math.min(math.ceil(hi * 4) / 4 + 0.25, l.hi)
					table.insert(Z.cuts, { ew = l.ew, at = l.at, side = s, lo = lo, hi = hi, by = info.node })
					table.insert(pendingFills, { rect = stripRect(l, s, lo, hi), road = road, at = info.node })
				end
			end
		end
	end
	local D = 1000 / math.sqrt(1000 * 1000 + 800 * 800) -- (the North Spur's north-east leg: (1000, -800))
	local NE = V3(D, 0, -0.8 * D) -- (0.7809, 0, -0.6247)
	local NW = V3(-0.8 * D, 0, -D) -- (-0.6247, 0, -0.7809: square to NE)

	----------------------------------------------------------------------------------------
	-- THE TWO CIRCUSES: a ring of 16 straight pieces (radius 50 on its centre line, 30 wide: 35 .. 65), its first node
	-- toward the city; its spoke the Strip run on from its end T, 52 wide, from the cross street's far edge (the Strip's own
	-- deck reaches over the crossing) to where it clears the ring's deck (the mouth between: a plate); no lamps, no paint
	-- across the spoke's mouth
	----------------------------------------------------------------------------------------
	local RING = { R = 50, w = 30, n = 16 }
	local function circus(key: string, prefix: string, centre: Vector3, strip: string)
		local s = flat(where[strip])
		local toCity = (s - centre).Unit
		local th0 = math.atan2(toCity.Z, toCity.X)
		local pts, nodes = {}, {}
		for k = 0, RING.n - 1 do
			local th = th0 + 2 * math.pi * k / RING.n
			pts[k + 1] = V3(centre.X + RING.R * math.cos(th), 0, centre.Z + RING.R * math.sin(th))
			nodes[k + 1] = ("%s%02d"):format(prefix, k)
		end
		table.insert(pts, pts[1])
		table.insert(nodes, nodes[1])
		local total = 0
		for i = 2, #pts do total += (pts[i] - pts[i - 1]).Magnitude end
		local m = WIDE.width / 2 + 6
		local ring = road({ name = "J" .. key .. "Ring", width = RING.w, lanes = 2, speed = 40, pts = pts, nodes = nodes, closed = true,
			noPaint = { { -1, m }, { total - m, total + 1 } } })
		for i, n in nodes do where[n] = pts[i] end
		local t1, info = leg(nodes[1], toCity, WIDE.width / 2, 0, ring.name)
		road({ name = "J" .. key .. "Spoke", width = WIDE.width, lanes = 4, speed = 45, pts = { V3(s.X, 0, s.Z), pts[1] }, nodes = { strip, nodes[1] },
			trim0 = NARROW.width / 2, trim1 = t1, stop1 = true })
		table.insert(Z.circles, { key = key, centre = centre, R = RING.R, w = RING.w, n = RING.n, ring = ring.name, spoke = "J" .. key .. "Spoke",
			toCity = toCity, node = nodes[1], island = RING.R - RING.w / 2 - 1, start = s })
	end
	circus("Tower", "MXJ_TC", V3(400, 0, -7545), "MXJ_400_m7400")
	circus("Welcome", "MXJ_WC", V3(400, 0, -4055), "MXJ_400_m4200")
	-- (each spoke leaves the grid's outer street straight: the strip on its far side broken by the spoke's width)
	JG.links.n = { { at = 400, width = WIDE.width } }
	JG.links.s = { { at = 400, width = WIDE.width } }

	----------------------------------------------------------------------------------------
	-- THE SKYWAY. Its link on the ground from the North Spur's node MXNS_32 (-700, -5906.667: JLink1's merge lane ends 317
	-- south of it, JLink2's exit lane begins 103 north: this side's merge lane is 80, its end 23 short of that exit) east to
	-- x -510, the first 30 of the climb on it (so the ground under it is capped as under any level deck); then the deck,
	-- raised: 2.4 at x -510, 6.4 at -470, 17.4 at -360 (10 %), 20.2 at -320 (7 %), 21 at -280 (2 %): over AvWest at 20.2 ..
	-- 21; level east, an S of radius 300 to z -5,800, over the Strip there, a bend of radius 300 to x 1,060 and north over
	-- the cross streets z -6,120 and -6,760, then down the same way to 2.4 at z -7,030. Its foot on the ground: JSkyFoot
	-- north to its court at z -7,270, met at z -7,160 by JSkyLeg from AvEast's T MXJ_1300_m6760.
	----------------------------------------------------------------------------------------
	local SKY = { w = 32, y = 21 }
	local spur = "MXNS_32"
	local zs = where[spur].Z
	road({ name = "JSkyLink", width = SKY.w, lanes = 2, speed = 55, pts = { V3(-700, 0, zs), V3(-560, 0, zs), V3(-540, 0.6, zs), V3(-510, 2.4, zs) },
		nodes = { spur, "MXJ_K00", "MXJ_K01", "MXJ_K02" }, trim0 = HALF })
	table.insert(W.Slips, { node = spur, street = "MXJ_K00", exit = SLIP.exit, merge = 80, reach = SLIP.reach })
	local climb = { { -510, 2.4 }, { -470, 6.4 }, { -360, 17.4 }, { -320, 20.2 }, { -280, 21 } }
	local fall = { { -6800, 21 }, { -6840, 20.2 }, { -6880, 17.4 }, { -6990, 6.4 }, { -7030, 2.4 } }
	local pins = {}
	for _, k in climb do table.insert(pins, V3(k[1], 0, zs)) end
	for _, k in fall do table.insert(pins, V3(1060, 0, k[1])) end
	local line = fillet({ V3(-510, 0, zs), V3(-60, 0, zs), V3(240, 0, -5800), V3(1060, 0, -5800), V3(1060, 0, -7030) }, 300, 240, 30, pins)
	local function yAt(p: Vector3): number
		if math.abs(p.Z - zs) < 0.01 and p.X <= -280 + 0.01 then
			for i = 2, #climb do
				local a, b = climb[i - 1], climb[i]
				if p.X <= b[1] + 0.01 then return a[2] + (b[2] - a[2]) * (p.X - a[1]) / (b[1] - a[1]) end
			end
		end
		if math.abs(p.X - 1060) < 0.01 and p.Z <= -6800 + 0.01 then
			for i = 2, #fall do
				local a, b = fall[i - 1], fall[i]
				if p.Z >= b[1] - 0.01 then return a[2] + (b[2] - a[2]) * (p.Z - a[1]) / (b[1] - a[1]) end
			end
		end
		return SKY.y
	end
	local skyPts, skyNodes = {}, {}
	for i, p in line do
		skyPts[i] = V3(p.X, yAt(p), p.Z)
		skyNodes[i] = ("MXJ_K%02d"):format(i + 1)
	end
	-- (pierStep 71.2: the middle of the steps, 70.8 .. 71.6, at which no pier or pier cap 40_roads.lua stands meets a
	-- sidewalk or another deck: tools/z2_piers.py. No lamps: the city's densest 1,024 circle is at its light limit; the
	-- barriers' tops carry a neon line instead (71: by material, no light))
	road({ name = "JSkyway", width = SKY.w, lanes = 2, speed = 60, pts = skyPts, nodes = skyNodes, raised = true, piers = true, pierStep = 71.2,
		barriers = true })
	Z.raised.JSkyway = true
	Z.sky = { line = skyPts, zs = zs, y = SKY.y, w = SKY.w }
	local footTop = skyNodes[#skyNodes]
	-- (the leg meets the foot at KF3, 80 past the foot's last slope: its skew mouth, 62 along the foot's east edge, stays
	-- on the level; the foot runs through the T as a through road: no junction box on it, the leg's stop line its own)
	local footPts = { V3(1060, 2.4, -7030), V3(1060, 0.6, -7060), V3(1060, 0, -7080), V3(1060, 0, -7160), V3(1060, 0, -7270) }
	road({ name = "JSkyFoot", width = SKY.w, lanes = 2, speed = 40, pts = footPts, nodes = { footTop, "MXJ_KF1", "MXJ_KF2", "MXJ_KF3", "MXJ_KF4" } })
	for i, n in { footTop, "MXJ_KF1", "MXJ_KF2", "MXJ_KF3", "MXJ_KF4" } do where[n] = footPts[i] end
	table.insert(Z.pads, { name = "JSkyFoot", at = V3(1060, 0, -7270), r = 30 })
	do
		local a, b = flat(where["MXJ_1300_m6760"]), V3(1060, 0, -7160)
		local u = (b - a).Unit
		local t0, info = leg("MXJ_1300_m6760", u, 16, 0)
		local t1 = leg("MXJ_KF3", -u, 16, 0, "JSkyFoot")
		road({ name = "JSkyLeg", width = 32, lanes = 2, speed = 40, pts = { a, b }, nodes = { "MXJ_1300_m6760", "MXJ_KF3" }, trim0 = t0, trim1 = t1,
			stop0 = true, stop1 = true })
		cutsFor(info)
	end

	----------------------------------------------------------------------------------------
	-- OLD TOWN: Main (36 wide) from AvWest's corner MXJ_m300_m6760 north-east at the North Spur's angle: square crossings
	-- at 260 and 440 along (side streets 28 wide, the market lane 24, each ending in a court's turning pad), its end at 620
	-- in the square on the Strip (71 lays the square 0.05 under the road's top: Main runs into it)
	----------------------------------------------------------------------------------------
	local OT = { corner = "MXJ_m300_m6760", main = 36, side = 28, market = 24 }
	do
		local c = flat(where[OT.corner])
		local t0, info = leg(OT.corner, NE, OT.main / 2, WALKZ)
		local J1, J2, E = c + NE * 260, c + NE * 440, c + NE * 620
		road({ name = "JOldMain", width = OT.main, lanes = 2, speed = 45, pts = { c, J1, J2, E }, nodes = { OT.corner, "MXJ_OT1", "MXJ_OT2", "MXJ_OT3" },
			trim0 = t0, junctions = { { i = 2, half = OT.side / 2 }, { i = 3, half = OT.side / 2 } } })
		cutsFor(info)
		Z.oldTown = { corner = c, J1 = J1, J2 = J2, E = E, u = NE, v = NW, t0 = t0, main = OT.main, side = OT.side, market = OT.market }
		local function side(name: string, from: Vector3, fromName: string, dir: Vector3, len: number, width: number, node: string)
			road({ name = name, width = width, lanes = 2, speed = 35, pts = { from, from + dir * len }, nodes = { fromName, node }, trim0 = OT.main / 2,
				stop0 = true })
			table.insert(Z.pads, { name = name, at = from + dir * len, r = width / 2 + 12 })
		end
		side("JOldNW1", J1, "MXJ_OT1", NW, 190, OT.side, "MXJ_OC1")
		side("JOldSE1", J1, "MXJ_OT1", -NW, 110, OT.side, "MXJ_OC2")
		side("JOldMarket", J2, "MXJ_OT2", NW, 230, OT.market, "MXJ_OC3")
		side("JOldSE2", J2, "MXJ_OT2", -NW, 170, OT.side, "MXJ_OC4")
	end

	----------------------------------------------------------------------------------------
	-- THE CRESCENT: from the same corner south-east (the same angle the other way) round to AvWest's corner MXJ_m300_m6120
	-- (it bows 240 into the block), 32 wide, fillets of radius 160; lamps every 240
	----------------------------------------------------------------------------------------
	do
		local a, b = flat(where[OT.corner]), flat(where["MXJ_m300_m6120"])
		local pts = fillet({ a, V3(-150, 0, -6640), V3(-60, 0, -6440), V3(-150, 0, -6240), b }, 160, 240, 30, {})
		local nodes = {}
		for i in pts do nodes[i] = ("MXJ_CR%02d"):format(i) end
		nodes[1], nodes[#nodes] = OT.corner, "MXJ_m300_m6120"
		local t0, i0 = leg(OT.corner, (pts[2] - pts[1]).Unit, 16, WALKZ)
		local t1, i1 = leg("MXJ_m300_m6120", (pts[#pts - 1] - pts[#pts]).Unit, 16, WALKZ)
		road({ name = "JCrescent", width = 32, lanes = 2, speed = 40, pts = pts, nodes = nodes, trim0 = t0, trim1 = t1, lampStep = 480 })
		cutsFor(i0)
		cutsFor(i1)
	end

	----------------------------------------------------------------------------------------
	-- COURT STREETS: two from AvEast's T's (west-north-west, 28 wide), one from AvWest's corner MXJ_m300_m4840 (north-east,
	-- 32 wide) to a resort's forecourt; each ends in a court's turning pad
	----------------------------------------------------------------------------------------
	local function court(name: string, node: string, dir: Vector3, len: number, width: number, pad: string)
		local a = flat(where[node])
		local t0, info = leg(node, dir, width / 2, 0)
		road({ name = name, width = width, lanes = 2, speed = 35, pts = { a, a + dir * len }, nodes = { node, pad }, trim0 = t0, stop0 = true })
		table.insert(Z.pads, { name = name, at = a + dir * len, r = width / 2 + 14 })
		cutsFor(info)
	end
	local WNW = V3(-0.8, 0, -0.6)
	court("JCourtE4", "MXJ_1300_m6120", WNW, 480, 28, "MXJ_CE4")
	court("JCourtE2", "MXJ_1300_m4840", WNW, 300, 28, "MXJ_CE2")
	court("JDriveW2", "MXJ_m300_m4840", NE, 250, 32, "MXJ_DW2")

	-- THE PLACES' WAYS OVER THE KERB (71 lays each level with the road over its cut): Lucky Star Square onto the Strip
	-- (its west sidewalk), the Skyway car park's lane (the wide street's north sidewalk), the parking deck's lane (the
	-- south sidewalk of the cross street z -6,760), the service alley through the south-east block (both its ends)
	Z.placeCuts = {
		{ ew = false, at = 400, side = -1, lo = -7256, hi = -7088, by = "Lucky Star Square" },
		{ ew = true, at = -5480, side = -1, lo = 700, hi = 726, by = "the Skyway car park's lane" },
		{ ew = true, at = -6760, side = 1, lo = 625, hi = 651, by = "the parking deck's lane" },
		{ ew = true, at = -4200, side = -1, lo = 1150, hi = 1174, by = "the service alley" },
		{ ew = true, at = -4840, side = 1, lo = 1150, hi = 1174, by = "the service alley" },
	}
	for _, c in Z.placeCuts do table.insert(Z.cuts, c) end

	-- THE FILLS (every leg's cuts: the strip less the leg's mouth and deck, every plate and every deck near the city)
	do
		local obs = {}
		for _, ch in W.Chains do
			local near = false
			for _, p in ch.pts do
				if p.X > -1200 and p.X < 2300 and p.Z > -8200 and p.Z < -3400 then
					near = true
					break
				end
			end
			if near then
				for _, q in quadsOf(ch) do table.insert(obs, q) end
			end
		end
		for _, p in Z.plates do table.insert(obs, p.poly) end
		for _, f in pendingFills do
			local list = table.clone(f.road)
			for _, q in obs do table.insert(list, q) end
			for _, p in minusAll({ f.rect }, list) do
				if area(p) > 0.5 then table.insert(Z.fills, { at = f.at, poly = p }) end
			end
		end
	end

	-- the grid's kit data: the cuts for 50_sidewalks.lua; the legs for 57_fill.lua's kerb plan (no kerb tree within their
	-- half width + 6)
	local legs = {}
	for _, i in Z.legs do
		local a = i.c + i.u * i.t0
		table.insert(legs, { x0 = a.X, z0 = a.Z, x1 = a.X + i.u.X * 300, z1 = a.Z + i.u.Z * 300 })
	end
	JG.diagonal = { cuts = Z.cuts, legs = legs, width = 2 * (18 + WALKZ) }

	-- (the layout's own check, below: this block's raised chain may lie over another deck in plan where it passes 18 or
	-- more over it, its underside 16 over that deck's top; every other pair is checked as before)
	function Z.over(p: any, q: any): boolean
		local r, g = p, q
		if Z.raised[q.ch.name] then r, g = q, p end
		if not Z.raised[r.ch.name] or Z.raised[g.ch.name] then return false end
		local len = (flat(r.b) - flat(r.a)).Magnitude
		local n = math.max(2, math.ceil(len))
		for k = 0, n do
			local pr = r.a:Lerp(r.b, k / n)
			local d, u = segD(g.a.X, g.a.Z, g.b.X, g.b.Z, pr.X, pr.Z)
			if d < r.half + g.half then
				local pg = g.a:Lerp(g.b, u)
				if pr.Y - pg.Y < 18 then return false end
			end
		end
		return true
	end
end
----------------------------------------------------------------------------------------
-- CONTRACT Z2b (2026-11-23, contracts/Zb_city_district.md): ONE DISTRICT RE-LAID, "STARBURST" (Jackpot City's south
-- half: the grid's four blocks inside its SEAMS, the standing streets that stay: AvWest x -300, the wide street z -5,480,
-- AvEast x 1,300, street 0 z -4,200). Its two cross streets JSt1_0 / JSt1_1 (z -4,840), the Strip's stretch between
-- the seams and contract Z2's two court streets inside (JDriveW2, JCourtE2) go; in their place A STAR: JACKPOT CIRCUS
-- (radius 130, 40 wide, a furnished island) at the old crossing (400, -4,840); six avenues radiate from it: the Strip
-- itself north and south (52, the spine: straight on x 400 under NEON MILE's four gates there) and four streets at 56,
-- 122, 236 and 302 degrees (36: Ace, King, Queen and Jack Avenue); two ring streets cross them, the Crown Ring (radius
-- 320) and the Golden Ring (radius 500, the rim: the avenues end on it); past the rim Ace and King Avenue run on as
-- lanes (24: Diamond Lane, Heart Lane) hooking round into Spade Street, Queen and Jack Avenue as lanes to turning
-- courts (Chip Lane, Token Lane); the old cross street's line comes in from each avenue as a leg to the rim (Spade
-- Street east, Club Street west: as JSt1_1 / JSt1_0 met the avenues, square, a stop line). The Strip north of the
-- district is laid again from a joint at (400, -5,382), 1,200 studs (5 lamp steps, 40 paint periods) north of where
-- its deck began, so every lamp and dash of it outside stays where it stands.
-- The plan: reports/Z2b_plan.png, Z2b_plan_big.png; the numbers and checks: reports/Z2b.md; the data is made by
-- tools/z2b_gen.py, z2b_blocks.py and z2b_fill.py and written here by tools/z2b_layout.py (never by hand).
-- 72_district_J.lua builds everything of it that is not a road from W.Z2b.
-- How the chains are made: root MXMain (laid by 40_roads.lua per chain); node names MXJ_S.. (45_signals' Jackpot pass,
-- prefix MXJ_, stands their stop signs); a road that gives way STARTS at its junction under the other's deck (lowStart,
-- its tuck by the pilot's joint rule); a stretch that gives way at both ends is two chains meeting end to end in a
-- straight chord; every curve in chords of 44 or less.
-- AI TRAFFIC: W.Z2b.Traffic (true) with the set W.Z2b.Set: "A" (delivered) = the Strip through Jackpot Circus, and an
-- east-west way through it: Spade Street, the rim to Ace Avenue, Ace Avenue, the circus, Queen Avenue, the rim to Club
-- Street, Club Street; "B" = the Strip and the east half of that way; "C" = the Strip and the circus alone. The rim
-- never carries traffic across the Strip (reports/Z2b.md 'AI traffic': the planner dropped tours there).
----------------------------------------------------------------------------------------
do
	local Z2 = W.Z2
	local ZB = { Traffic = true, Set = "A" } -- THE SWITCH: true = the district's main streets carry AI traffic (the set: A, B or C)
	W.Z2b = ZB
	ZB.seam = { -300, -5480, 1300, -5480, 1300, -4200, -300, -4200 }
	ZB.prefix = "MXJ_S"
	ZB.centre = V3(400, 0, -4840)
	-- a point inside the seams' middle lines
	local function inDistrict(x: number, z: number): boolean
		return x > -300 and x < 1300 and z > -5480 and z < -4200
	end
	ZB.inDistrict = inDistrict
	local function drop(list: { any }, bad: (any) -> boolean): { any }
		local out = {}
		for _, v in list do
			if not bad(v) then table.insert(out, v) end
		end
		return out
	end
	-- 1. THE CHAINS THAT GO (the grid's two cross streets inside, contract Z2's two court streets); Z2's lists lose
	-- their legs, plates, fills, cuts and pads, and the service alley's cuts (its things stood inside)
	ZB.gone = { "JSt1_0", "JSt1_1", "JDriveW2", "JCourtE2" }
	local GONE = {}
	for _, n in ZB.gone do GONE[n] = true end
	local kept = {}
	for _, ch in W.Chains do
		if not GONE[ch.name] then table.insert(kept, ch) end
	end
	assert(#W.Chains - #kept == #ZB.gone, "Z2b: a chain to go is not in the layout")
	W.Chains = kept
	local LEGS = { MXJ_m300_m4840 = true, MXJ_1300_m4840 = true } -- (the two court streets' legs: no other leg of Z2's there)
	for _, n in { "JDriveW2", "JCourtE2" } do Z2.chains[n] = nil end
	Z2.order = drop(Z2.order, function(n) return GONE[n] end)
	Z2.legs = drop(Z2.legs, function(l) return LEGS[l.node] end)
	Z2.plates = drop(Z2.plates, function(p) return LEGS[p.at] end)
	Z2.fills = drop(Z2.fills, function(p) return LEGS[p.at] end)
	Z2.cuts = drop(Z2.cuts, function(c) return LEGS[c.by] or c.by == "the service alley" end)
	Z2.pads = drop(Z2.pads, function(p) return GONE[p.name] end)
	Z2.placeCuts = drop(Z2.placeCuts, function(c) return c.by == "the service alley" end)
	for _, g in W.Grids do
		if g.tag == "J" then
			local legs = {}
			for _, i in Z2.legs do
				local a = i.c + i.u * i.t0
				table.insert(legs, { x0 = a.X, z0 = a.Z, x1 = a.X + i.u.X * 300, z1 = a.Z + i.u.Z * 300 })
			end
			g.diagonal = { cuts = Z2.cuts, legs = legs, width = g.diagonal.width }
		end
	end
	-- 2. LIGHTS: the old crossing in the middle (the circus now) leaves W.Signals; the seam's lit crossings keep theirs
	ZB.signalsGone = { "MXJ_400_m4840" }
	W.Signals = drop(W.Signals, function(n) return table.find(ZB.signalsGone, n) ~= nil end)
	-- no new light (the planner runs best without one: reports/Z2b.md)
	ZB.lights = {  }
	for _, n in ZB.lights do table.insert(W.Signals, n) end
	-- 3. THE NEW CHAINS: n name, w width, l lanes, sp speed, tr the traffic sets it is in (A, B, C), lab the map's name,
	-- ls lampStep, t0 / t1 trims, low lowStart, closed, s0 / s1 stop lines, j junction marks (point, half), nd nodes,
	-- p points (x, y, z: y the street's height, its deck's top 0.4 over it; contract G1, the relief: tools/z2b_heights.py)
	local CH = {
		{ n = "JStarCircus", w = 40, l = 2, sp = 40, tr = "ABC", lab = "Jackpot Circus", ls = 300, closed = true, j = { 1, 26, 5, 18, 10, 18, 14, 26, 18, 18, 23, 18, 27, 26 }, nd = { "MXJ_SC00", "MXJ_SC01", "MXJ_SC02", "MXJ_SC03", "MXJ_SC04", "MXJ_SC05", "MXJ_SC06", "MXJ_SC07", "MXJ_SC08", "MXJ_SC09", "MXJ_SC10", "MXJ_SC11", "MXJ_SC12", "MXJ_SC13", "MXJ_SC14", "MXJ_SC15", "MXJ_SC16", "MXJ_SC17", "MXJ_SC18", "MXJ_SC19", "MXJ_SC20", "MXJ_SC21", "MXJ_SC22", "MXJ_SC23", "MXJ_SC24", "MXJ_SC25", "MXJ_SC00" }, p = { 400, 0, -4970, 431.45, 0, -4966.14, 461.03, 0, -4954.78, 486.99, 0, -4936.61, 507.77, 0, -4912.7, 521.53, 0, -4886.16, 528.86, 0, -4857.19, 529.38, 0, -4827.31, 523.06, 0, -4798.11, 510.25, 0, -4771.11, 489.49, 0, -4745.7, 463.03, 0, -4726.3, 432.55, 0, -4714.14, 400, 0, -4710, 368.55, 0, -4713.86, 338.97, 0, -4725.22, 313.01, 0, -4743.39, 292.23, 0, -4767.3, 278.47, 0, -4793.84, 271.14, 0, -4822.81, 270.62, 0, -4852.69, 276.94, 0, -4881.89, 289.75, 0, -4908.89, 310.51, 0, -4934.3, 336.97, 0, -4953.7, 367.45, 0, -4965.86, 400, 0, -4970 } },
		{ n = "JStarN", w = 52, l = 4, sp = 70, tr = "ABC", lab = "The Strip", ls = 240, t0 = 15.5, low = true, j = { 1, 3, 2, 18, 3, 18 }, nd = { "MXJ_SC00", "MXJ_SI00", "MXJ_400_m5340", "MXJ_SJN" }, p = { 400, 0, -4970, 400, 0, -5160, 400, 0, -5338.98, 400, 0, -5382 } },
		{ n = "JStarS", w = 52, l = 4, sp = 70, tr = "ABC", lab = "The Strip", ls = 240, t0 = 15.5, t1 = -18, low = true, j = { 1, 3, 2, 18, 3, 18, 4, 36 }, nd = { "MXJ_SC13", "MXJ_SI27", "MXJ_400_m4340", "MXJ_400_m4200" }, p = { 400, 0, -4710, 400, 0, -4520, 400, 0, -4341.02, 400, 0, -4200 } },
		{ n = "JStarRayNEa", w = 36, l = 2, sp = 45, tr = "AB", lab = "Ace Avenue", ls = 300, t0 = 16.75, low = true, j = { 1, 1.75, 10, 18 }, nd = { "MXJ_SC04", "MXJ_SR1a00", "MXJ_SR1a01", "MXJ_SR1a02", "MXJ_SR1a03", "MXJ_SR1a04", "MXJ_SR1a05", "MXJ_SR1a06", "MXJ_SR1a07", "MXJ_SI09", "MXJ_SR1a08", "MXJ_SR1a09", "MXJ_SR1a10", "MXJ_SR1a11", "MXJ_SR1a12", "MXJ_SRM1" }, p = { 507.77, 0, -4912.7, 539.27, 0, -4933.95, 555.03, 0.05, -4944.57, 570.78, 0.64, -4955.2, 586.53, 1.75, -4965.82, 602.29, 3.18, -4976.44, 618.04, 4.6, -4987.07, 633.79, 5.67, -4997.69, 649.55, 6.2, -5008.32, 665.3, 6.2, -5018.94, 677.73, 6.2, -5027.33, 690.17, 6.62, -5035.72, 702.61, 7.46, -5044.1, 715.04, 8.06, -5052.49, 727.47, 8.4, -5060.88, 739.91, 8.68, -5069.27 } },
		{ n = "JStarRayNEb", w = 36, l = 2, sp = 45, tr = "AB", lab = "Ace Avenue", ls = 300, t0 = 16.75, low = true, j = { 1, -0.25 }, nd = { "MXJ_SOJ056", "MXJ_SR1b00", "MXJ_SR1b01", "MXJ_SR1b02", "MXJ_SR1b03", "MXJ_SRM1" }, p = { 814.19, 9.08, -5119.38, 789.32, 9.08, -5102.6, 776.97, 9.16, -5094.27, 764.62, 9.06, -5085.94, 752.26, 8.9, -5077.6, 739.91, 8.68, -5069.27 } },
		{ n = "JStarRaySEa", w = 36, l = 2, sp = 45, lab = "King Avenue", ls = 300, t0 = 16.5, low = true, j = { 1, 2, 10, 18 }, nd = { "MXJ_SC09", "MXJ_SR2a00", "MXJ_SR2a01", "MXJ_SR2a02", "MXJ_SR2a03", "MXJ_SR2a04", "MXJ_SR2a05", "MXJ_SR2a06", "MXJ_SR2a07", "MXJ_SI18", "MXJ_SR2a08", "MXJ_SR2a09", "MXJ_SR2a10", "MXJ_SR2a11", "MXJ_SR2a12", "MXJ_SRM2" }, p = { 510.25, 0, -4771.11, 542.48, 0, -4750.97, 558.59, -0.02, -4740.9, 574.7, 0.38, -4730.83, 590.81, 1.31, -4720.77, 606.93, 2.74, -4710.7, 623.04, 4.16, -4700.63, 639.15, 5.23, -4690.56, 655.27, 5.76, -4680.49, 671.38, 5.76, -4670.42, 684.1, 5.76, -4662.47, 696.82, 6.18, -4654.52, 709.54, 6.99, -4646.57, 722.26, 7.39, -4638.63, 734.98, 7.64, -4630.68, 747.7, 7.87, -4622.73 } },
		{ n = "JStarRaySEb", w = 36, l = 2, sp = 45, lab = "King Avenue", ls = 300, t0 = 16.75, low = true, j = { 1, -0.25 }, nd = { "MXJ_SOJ122", "MXJ_SR2b00", "MXJ_SR2b01", "MXJ_SR2b02", "MXJ_SR2b03", "MXJ_SRM2" }, p = { 823.68, 8.1, -4575.26, 798.24, 8.1, -4591.16, 785.6, 8.23, -4599.05, 772.97, 8.16, -4606.94, 760.33, 8.04, -4614.84, 747.7, 7.87, -4622.73 } },
		{ n = "JStarRaySWa", w = 36, l = 2, sp = 45, tr = "A", lab = "Queen Avenue", ls = 300, t0 = 16.75, low = true, j = { 1, 1.75, 10, 18 }, nd = { "MXJ_SC17", "MXJ_SR4a00", "MXJ_SR4a01", "MXJ_SR4a02", "MXJ_SR4a03", "MXJ_SR4a04", "MXJ_SR4a05", "MXJ_SR4a06", "MXJ_SR4a07", "MXJ_SI36", "MXJ_SR4a08", "MXJ_SR4a09", "MXJ_SR4a10", "MXJ_SR4a11", "MXJ_SR4a12", "MXJ_SRM4" }, p = { 292.23, 0, -4767.3, 260.73, 0, -4746.05, 244.97, -0.08, -4735.43, 229.22, -0.41, -4724.8, 213.47, -1.24, -4714.18, 197.71, -1.53, -4703.56, 181.96, -1.3, -4692.93, 166.21, -0.53, -4682.31, 150.45, 0, -4671.68, 134.7, 0, -4661.06, 122.26, 0, -4652.67, 109.83, -0.42, -4644.28, 97.39, -1.26, -4635.9, 84.96, -2.38, -4627.51, 72.53, -3.51, -4619.12, 60.09, -4.63, -4610.73 } },
		{ n = "JStarRaySWb", w = 36, l = 2, sp = 45, tr = "A", lab = "Queen Avenue", ls = 300, t0 = 16.75, low = true, j = { 1, -0.25 }, nd = { "MXJ_SOJ236", "MXJ_SR4b00", "MXJ_SR4b01", "MXJ_SR4b02", "MXJ_SR4b03", "MXJ_SRM4" }, p = { -14.19, -6.74, -4560.62, 10.68, -6.74, -4577.4, 23.03, -6.83, -4585.73, 35.38, -6.5, -4594.06, 47.74, -5.75, -4602.4, 60.09, -4.63, -4610.73 } },
		{ n = "JStarRayNWa", w = 36, l = 2, sp = 45, lab = "Jack Avenue", ls = 300, t0 = 16.5, low = true, j = { 1, 2, 10, 18 }, nd = { "MXJ_SC22", "MXJ_SR5a00", "MXJ_SR5a01", "MXJ_SR5a02", "MXJ_SR5a03", "MXJ_SR5a04", "MXJ_SR5a05", "MXJ_SR5a06", "MXJ_SR5a07", "MXJ_SI45", "MXJ_SR5a08", "MXJ_SR5a09", "MXJ_SR5a10", "MXJ_SR5a11", "MXJ_SR5a12", "MXJ_SRM5" }, p = { 289.75, 0, -4908.89, 257.52, 0, -4929.03, 241.41, -0.1, -4939.1, 225.3, -0.34, -4949.17, 209.19, -1.09, -4959.23, 193.07, -1.44, -4969.3, 176.96, -1.25, -4979.37, 160.85, -0.53, -4989.44, 144.73, 0, -4999.51, 128.62, 0, -5009.58, 115.9, 0, -5017.53, 103.18, -0.42, -5025.48, 90.46, -1.26, -5033.43, 77.74, -2.38, -5041.37, 65.02, -3.51, -5049.32, 52.3, -4.55, -5057.27 } },
		{ n = "JStarRayNWb", w = 36, l = 2, sp = 45, lab = "Jack Avenue", ls = 300, t0 = 16.75, low = true, j = { 1, -0.25 }, nd = { "MXJ_SOJ302", "MXJ_SR5b00", "MXJ_SR5b01", "MXJ_SR5b02", "MXJ_SR5b03", "MXJ_SRM5" }, p = { -23.68, -4.74, -5104.74, 1.76, -4.74, -5088.84, 14.4, -5.16, -5080.95, 27.03, -5.37, -5073.06, 39.67, -5.17, -5065.16, 52.3, -4.55, -5057.27 } },
		{ n = "JStarIn0a", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 23.75, low = true, j = { 1, 1.75 }, nd = { "MXJ_SI00", "MXJ_SI01", "MXJ_SI02", "MXJ_SI03", "MXJ_SI04", "MXJ_SIM0" }, p = { 400, 0, -5160, 434.68, 0, -5158.12, 468.96, 0, -5152.48, 502.42, 0.13, -5143.16, 534.68, 0.55, -5130.28, 550.01, 0.82, -5122.13 } },
		{ n = "JStarIn0b", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 15.75, low = true, j = { 1, 1.75 }, nd = { "MXJ_SI09", "MXJ_SI08", "MXJ_SI07", "MXJ_SI06", "MXJ_SI05", "MXJ_SIM0" }, p = { 665.3, 6.2, -5018.94, 644.34, 6.2, -5046.64, 620.5, 5.23, -5071.9, 594.06, 3.28, -5094.44, 565.34, 1.32, -5113.98, 550.01, 0.82, -5122.13 } },
		{ n = "JStarIn1a", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 15.5, low = true, j = { 1, 2 }, nd = { "MXJ_SI09", "MXJ_SI10", "MXJ_SI11", "MXJ_SI12", "MXJ_SI13", "MXJ_SIM1" }, p = { 665.3, 6.2, -5018.94, 685.96, 6.2, -4983.62, 701.96, 7.35, -4945.94, 713, 9.5, -4906.54, 718.94, 10.51, -4866.04, 719.3, 10.46, -4845.58 } },
		{ n = "JStarIn1b", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 15.5, low = true, j = { 1, 2 }, nd = { "MXJ_SI18", "MXJ_SI17", "MXJ_SI16", "MXJ_SI15", "MXJ_SI14", "MXJ_SIM1" }, p = { 671.38, 5.76, -4670.42, 690.8, 5.76, -4706.46, 705.46, 6.91, -4744.66, 715.14, 9.2, -4784.44, 719.66, 10.42, -4825.12, 719.3, 10.46, -4845.58 } },
		{ n = "JStarIn2a", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 15.75, low = true, j = { 1, 1.75 }, nd = { "MXJ_SI18", "MXJ_SI19", "MXJ_SI20", "MXJ_SI21", "MXJ_SI22", "MXJ_SIM2" }, p = { 671.38, 5.76, -4670.42, 650.62, 5.76, -4641.04, 626.72, 4.75, -4614.16, 599.94, 2.74, -4590.14, 570.62, 1.16, -4569.28, 554.89, 0.8, -4560.56 } },
		{ n = "JStarIn2b", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 23.75, low = true, j = { 1, 1.75 }, nd = { "MXJ_SI27", "MXJ_SI26", "MXJ_SI25", "MXJ_SI24", "MXJ_SI23", "MXJ_SIM2" }, p = { 400, 0, -4520, 435.92, 0, -4522.02, 471.38, 0, -4528.06, 505.94, 0.13, -4538.04, 539.16, 0.51, -4551.84, 554.89, 0.8, -4560.56 } },
		{ n = "JStarIn3a", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 23.75, low = true, j = { 1, 1.75 }, nd = { "MXJ_SI27", "MXJ_SI28", "MXJ_SI29", "MXJ_SI30", "MXJ_SI31", "MXJ_SIM3" }, p = { 400, 0, -4520, 365.32, 0, -4521.88, 331.04, 0, -4527.52, 297.58, 0, -4536.84, 265.32, 0, -4549.72, 249.99, 0, -4557.87 } },
		{ n = "JStarIn3b", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 15.75, low = true, j = { 1, 1.75 }, nd = { "MXJ_SI36", "MXJ_SI35", "MXJ_SI34", "MXJ_SI33", "MXJ_SI32", "MXJ_SIM3" }, p = { 134.7, 0, -4661.06, 155.66, 0, -4633.36, 179.5, 0, -4608.1, 205.94, 0, -4585.56, 234.66, 0, -4566.02, 249.99, 0, -4557.87 } },
		{ n = "JStarIn4a", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 15.5, low = true, j = { 1, 2 }, nd = { "MXJ_SI36", "MXJ_SI37", "MXJ_SI38", "MXJ_SI39", "MXJ_SI40", "MXJ_SIM4" }, p = { 134.7, 0, -4661.06, 114.04, 0, -4696.38, 98.04, 0, -4734.06, 87, 0, -4773.46, 81.06, 0, -4813.96, 80.7, 0, -4834.42 } },
		{ n = "JStarIn4b", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 15.5, low = true, j = { 1, 2 }, nd = { "MXJ_SI45", "MXJ_SI44", "MXJ_SI43", "MXJ_SI42", "MXJ_SI41", "MXJ_SIM4" }, p = { 128.62, 0, -5009.58, 109.2, 0, -4973.54, 94.54, 0, -4935.34, 84.86, 0, -4895.56, 80.34, 0, -4854.88, 80.7, 0, -4834.42 } },
		{ n = "JStarIn5a", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 15.75, low = true, j = { 1, 1.75 }, nd = { "MXJ_SI45", "MXJ_SI46", "MXJ_SI47", "MXJ_SI48", "MXJ_SI49", "MXJ_SIM5" }, p = { 128.62, 0, -5009.58, 149.38, 0, -5038.96, 173.28, 0, -5065.84, 200.06, 0, -5089.86, 229.38, 0, -5110.72, 245.11, 0, -5119.44 } },
		{ n = "JStarIn5b", w = 36, l = 2, sp = 45, lab = "Crown Ring", ls = 300, t0 = 23.75, low = true, j = { 1, 1.75 }, nd = { "MXJ_SI00", "MXJ_SI53", "MXJ_SI52", "MXJ_SI51", "MXJ_SI50", "MXJ_SIM5" }, p = { 400, 0, -5160, 364.08, 0, -5157.98, 328.62, 0, -5151.94, 294.06, 0, -5141.96, 260.84, 0, -5128.16, 245.11, 0, -5119.44 } },
		{ n = "JStarOutEa", w = 36, l = 2, sp = 45, lab = "Golden Ring", ls = 300, t0 = 24.75, low = true, j = { 1, -0.25, 14, 18 }, nd = { "MXJ_400_m5340", "MXJ_SO01", "MXJ_SO02", "MXJ_SO03", "MXJ_SO04", "MXJ_SO05", "MXJ_SO06", "MXJ_SO07", "MXJ_SO08", "MXJ_SO09", "MXJ_SO10", "MXJ_SO11", "MXJ_SO12", "MXJ_SOJ056" }, p = { 400, 0, -5338.98, 432, 0, -5338.98, 471.48, 0, -5334.86, 510.5, 0.04, -5327.64, 548.82, 0.16, -5317.34, 586.22, 0.41, -5304.04, 622.42, 0.82, -5287.8, 657.24, 1.46, -5268.76, 690.44, 2.35, -5247, 721.8, 3.5, -5222.68, 751.14, 5.75, -5195.96, 778.26, 7.97, -5166.98, 803, 9.08, -5135.96, 814.19, 9.08, -5119.38 } },
		{ n = "JStarOutEmid", w = 36, l = 2, sp = 45, tr = "AB", lab = "Golden Ring", ls = 300, j = { 1, 18, 10, 18 }, nd = { "MXJ_SOJ056", "MXJ_SO14", "MXJ_SO15", "MXJ_SO16", "MXJ_SO17", "MXJ_SO18", "MXJ_SO19", "MXJ_SO20", "MXJ_SO21", "MXJ_SOJ090" }, p = { 814.19, 9.08, -5119.38, 825.38, 9.08, -5102.8, 843.48, 10.11, -5070.92, 859.22, 12.16, -5037.8, 872.48, 13.96, -5003.62, 883.2, 14.84, -4968.56, 891.32, 15.42, -4932.8, 896.8, 15.68, -4896.56, 899.6, 15.53, -4860, 899.6, 15.53, -4840 } },
		{ n = "JStarOutEb", w = 36, l = 2, sp = 45, lab = "Golden Ring", ls = 300, t0 = 24.75, low = true, j = { 1, -0.25, 15, 18, 23, 18 }, nd = { "MXJ_400_m4340", "MXJ_SO43", "MXJ_SO42", "MXJ_SO41", "MXJ_SO40", "MXJ_SO39", "MXJ_SO38", "MXJ_SO37", "MXJ_SO36", "MXJ_SO35", "MXJ_SO34", "MXJ_SO33", "MXJ_SO32", "MXJ_SO31", "MXJ_SOJ122", "MXJ_SO29", "MXJ_SO28", "MXJ_SO27", "MXJ_SO26", "MXJ_SO25", "MXJ_SO24", "MXJ_SO23", "MXJ_SOJ090" }, p = { 400, 0, -4341.02, 432, 0, -4341.02, 469.64, 0, -4344.88, 506.88, 0.02, -4351.56, 543.5, 0.1, -4361.04, 579.32, 0.27, -4373.26, 614.08, 0.55, -4388.16, 647.64, 0.98, -4405.64, 679.78, 1.59, -4425.6, 710.32, 2.39, -4447.94, 739.06, 3.39, -4472.54, 765.88, 4.92, -4499.22, 790.6, 7.04, -4527.86, 813.08, 8.1, -4558.3, 823.68, 8.1, -4575.26, 834.28, 8.1, -4592.22, 852.64, 9.22, -4627.6, 868.12, 11.45, -4664.34, 880.64, 12.98, -4702.18, 890.08, 14, -4740.9, 896.42, 14.8, -4780.26, 899.6, 15.53, -4820, 899.6, 15.53, -4840 } },
		{ n = "JStarOutWb", w = 36, l = 2, sp = 45, lab = "Golden Ring", ls = 300, t0 = 24.75, low = true, j = { 1, -0.25, 14, 18 }, nd = { "MXJ_400_m4340", "MXJ_SO45", "MXJ_SO46", "MXJ_SO47", "MXJ_SO48", "MXJ_SO49", "MXJ_SO50", "MXJ_SO51", "MXJ_SO52", "MXJ_SO53", "MXJ_SO54", "MXJ_SO55", "MXJ_SO56", "MXJ_SOJ236" }, p = { 400, 0, -4341.02, 368, 0, -4341.02, 328.52, 0, -4345.14, 289.5, -0.03, -4352.36, 251.18, -0.15, -4362.66, 213.78, -0.38, -4375.96, 177.58, -0.75, -4392.2, 142.76, -1.3, -4411.24, 109.56, -2.04, -4433, 78.2, -2.95, -4457.32, 48.86, -3.99, -4484.04, 21.74, -5.63, -4513.02, -3, -6.74, -4544.04, -14.19, -6.74, -4560.62 } },
		{ n = "JStarOutWmid", w = 36, l = 2, sp = 45, tr = "A", lab = "Golden Ring", ls = 300, j = { 1, 18, 10, 18 }, nd = { "MXJ_SOJ236", "MXJ_SO58", "MXJ_SO59", "MXJ_SO60", "MXJ_SO61", "MXJ_SO62", "MXJ_SO63", "MXJ_SO64", "MXJ_SO65", "MXJ_SOJ270" }, p = { -14.19, -6.74, -4560.62, -25.38, -6.74, -4577.2, -43.48, -7.77, -4609.08, -59.22, -8.31, -4642.2, -72.48, -8.45, -4676.38, -83.2, -8.61, -4711.44, -91.32, -7.83, -4747.2, -96.8, -6.03, -4783.44, -99.6, -5, -4820, -99.6, -5, -4840 } },
		{ n = "JStarOutWa", w = 36, l = 2, sp = 45, lab = "Golden Ring", ls = 300, t0 = 24.75, low = true, j = { 1, -0.25, 15, 18, 23, 18 }, nd = { "MXJ_400_m5340", "MXJ_SO87", "MXJ_SO86", "MXJ_SO85", "MXJ_SO84", "MXJ_SO83", "MXJ_SO82", "MXJ_SO81", "MXJ_SO80", "MXJ_SO79", "MXJ_SO78", "MXJ_SO77", "MXJ_SO76", "MXJ_SO75", "MXJ_SOJ302", "MXJ_SO73", "MXJ_SO72", "MXJ_SO71", "MXJ_SO70", "MXJ_SO69", "MXJ_SO68", "MXJ_SO67", "MXJ_SOJ270" }, p = { 400, 0, -5338.98, 368, 0, -5338.98, 330.36, 0, -5335.12, 293.12, 0, -5328.44, 256.5, -0.02, -5318.96, 220.68, -0.05, -5306.74, 185.92, -0.14, -5291.84, 152.36, -0.32, -5274.36, 120.22, -0.61, -5254.4, 89.68, -1.05, -5232.06, 60.94, -1.65, -5207.46, 34.12, -2.41, -5180.78, 9.4, -3.68, -5152.14, -13.08, -4.74, -5121.7, -23.68, -4.74, -5104.74, -34.28, -4.74, -5087.78, -52.64, -5.86, -5052.4, -68.12, -6.61, -5015.66, -80.64, -7.08, -4977.82, -90.08, -7.15, -4939.1, -96.42, -6.12, -4899.74, -99.6, -5, -4860, -99.6, -5, -4840 } },
		{ n = "JStarFeedE", w = 36, l = 2, sp = 45, tr = "AB", lab = "Spade Street", ls = 300, t0 = 16.75, t1 = 18, low = true, s1 = true, j = { 1, -0.25, 23, 12 }, nd = { "MXJ_SOJ090", "MXJ_SFE00", "MXJ_SFE01", "MXJ_SFE02", "MXJ_SFE03", "MXJ_SFE04", "MXJ_SFE05", "MXJ_SFE06", "MXJ_SFE07", "MXJ_SFE08", "MXJ_SFE09", "MXJ_SFE10", "MXJ_SFE11", "MXJ_SFE12", "MXJ_SFE13", "MXJ_SFE14", "MXJ_SFE15", "MXJ_SFE16", "MXJ_SFE17", "MXJ_SFE18", "MXJ_SFE19", "MXJ_SFE20", "MXJ_SXE", "MXJ_SFE21", "MXJ_SFE22", "MXJ_SFE23", "MXJ_SLVE", "MXJ_1300_m4840" }, p = { 899.6, 15.53, -4840, 931.6, 15.53, -4840, 942, 15.24, -4840, 952.4, 14.66, -4840, 962.8, 13.88, -4840, 973.2, 13.2, -4840, 983.6, 12.66, -4840, 994, 12.09, -4840, 1004.4, 11.47, -4840, 1014.8, 10.83, -4840, 1025.2, 10.16, -4840, 1035.6, 9.4, -4840, 1046, 8.62, -4840, 1056.4, 7.84, -4840, 1066.8, 7.06, -4840, 1077.2, 6.28, -4840, 1087.6, 5.5, -4840, 1098, 4.72, -4840, 1108.4, 3.94, -4840, 1118.8, 3.16, -4840, 1129.2, 2.58, -4840, 1139.6, 2.29, -4840, 1150, 2.29, -4840, 1173, 2.29, -4840, 1196, 1.65, -4840, 1219, 0.5, -4840, 1242, 0, -4840, 1300, 0, -4840 } },
		{ n = "JStarFeedW", w = 36, l = 2, sp = 45, tr = "A", lab = "Club Street", ls = 300, t0 = 16.75, t1 = 18, low = true, s1 = true, j = { 1, -0.25 }, nd = { "MXJ_SOJ270", "MXJ_SFW00", "MXJ_SFW01", "MXJ_SFW02", "MXJ_SFW03", "MXJ_SFW04", "MXJ_SFW05", "MXJ_SFW06", "MXJ_SFW07", "MXJ_SFW08", "MXJ_SFW09", "MXJ_SFW10", "MXJ_SLVW", "MXJ_m300_m4840" }, p = { -99.6, -5, -4840, -131.6, -5, -4840, -141.64, -4.72, -4840, -151.67, -4.16, -4840, -161.71, -3.4, -4840, -171.75, -2.65, -4840, -181.78, -1.9, -4840, -191.82, -1.31, -4840, -201.85, -0.85, -4840, -211.89, -0.49, -4840, -221.93, -0.22, -4840, -231.96, -0.05, -4840, -242, 0, -4840, -300, 0, -4840 } },
		{ n = "JStarHookNa", w = 24, l = 2, sp = 30, lab = "Diamond Lane", ls = 300, t0 = 16.75, low = true, j = { 1, -0.25 }, nd = { "MXJ_SOJ056", "MXJ_SHN01", "MXJ_SHN02", "MXJ_SHN03", "MXJ_SHN04", "MXJ_SHN05", "MXJ_SHN06", "MXJ_SHN07", "MXJ_SHN08", "MXJ_SHN09", "MXJ_SHN10", "MXJ_SHN11", "MXJ_SHN12", "MXJ_SHN13", "MXJ_SHMN" }, p = { 814.19, 9.08, -5119.38, 839.06, 9.08, -5136.16, 863.93, 8.24, -5152.93, 898.99, 7.34, -5171.41, 937.19, 6.51, -5181.94, 976.77, 5.69, -5184.01, 1015.87, 4.9, -5177.54, 1052.66, 4.14, -5162.82, 1085.44, 3.42, -5140.55, 1112.67, 2.79, -5111.75, 1133.08, 2.31, -5077.78, 1145.72, 2.05, -5040.22, 1150, 2.06, -5000.83, 1150, 2.2, -4960.62, 1150, 2.28, -4920.41 } },
		{ n = "JStarHookNb", w = 24, l = 2, sp = 30, lab = "Diamond Lane", ls = 300, t0 = 16.75, low = true, j = { 1, -0.25 }, nd = { "MXJ_SXE", "MXJ_SHBN00", "MXJ_SHBN01", "MXJ_SHMN" }, p = { 1150, 2.29, -4840, 1150, 2.29, -4872, 1150, 2.31, -4896.2, 1150, 2.28, -4920.41 } },
		{ n = "JStarHookSa", w = 24, l = 2, sp = 30, lab = "Heart Lane", ls = 300, t0 = 16.75, low = true, j = { 1, -0.25 }, nd = { "MXJ_SOJ122", "MXJ_SHS01", "MXJ_SHS02", "MXJ_SHS03", "MXJ_SHS04", "MXJ_SHS05", "MXJ_SHS06", "MXJ_SHS07", "MXJ_SHS08", "MXJ_SHS09", "MXJ_SHS10", "MXJ_SHS11", "MXJ_SHS12", "MXJ_SHS13", "MXJ_SHMS" }, p = { 823.68, 8.1, -4575.26, 849.12, 8.1, -4559.36, 874.56, 7.26, -4543.46, 908.98, 6.51, -4526.75, 946.16, 5.76, -4517.69, 984.4, 5.03, -4516.69, 1022, 4.31, -4523.79, 1057.25, 3.62, -4538.68, 1088.55, 2.99, -4560.68, 1114.5, 2.44, -4588.8, 1133.92, 2.05, -4621.77, 1145.93, 1.84, -4658.1, 1150, 1.87, -4696.14, 1150, 2.02, -4732.11, 1150, 2.14, -4768.07 } },
		{ n = "JStarHookSb", w = 24, l = 2, sp = 30, lab = "Heart Lane", ls = 300, t0 = 16.75, low = true, j = { 1, -0.25 }, nd = { "MXJ_SXE", "MXJ_SHBS00", "MXJ_SHBS01", "MXJ_SHMS" }, p = { 1150, 2.29, -4840, 1150, 2.29, -4808, 1150, 2.2, -4788.03, 1150, 2.14, -4768.07 } },
		{ n = "JStarLaneNW", w = 24, l = 2, sp = 30, lab = "Chip Lane", ls = 300, t0 = 16.75, low = true, j = { 1, -0.25 }, nd = { "MXJ_SOJ302", "MXJ_SLNW00", "MXJ_SLNW01", "MXJ_SLNW02", "MXJ_SLNW03", "MXJ_SLNW04", "MXJ_SLNW05", "MXJ_SLNW06", "MXJ_SLNW07", "MXJ_SLNW08", "MXJ_SLNW09", "MXJ_SLNW10", "MXJ_SLNW11", "MXJ_SLNW12", "MXJ_SLNW13", "MXJ_SLNW14", "MXJ_SLNW15", "MXJ_SLNW16", "MXJ_SLNW" }, p = { -23.68, -4.74, -5104.74, -50.82, -4.74, -5121.7, -59.22, -4.46, -5126.95, -67.62, -3.91, -5132.2, -76.02, -3.08, -5137.45, -84.42, -2.13, -5142.7, -92.82, -1.19, -5147.95, -101.22, -0.25, -5153.2, -109.62, 0.69, -5158.45, -118.02, 1.63, -5163.7, -126.43, 0.95, -5168.95, -134.83, 0.08, -5174.2, -143.23, -0.51, -5179.45, -151.63, -0.82, -5184.69, -160.03, -0.86, -5189.94, -168.43, -0.62, -5195.19, -176.83, -0.41, -5200.44, -185.23, -0.3, -5205.69, -193.63, -0.2, -5210.94 } },
		{ n = "JStarLaneSW", w = 24, l = 2, sp = 30, lab = "Token Lane", ls = 300, t0 = 16.75, low = true, j = { 1, -0.25 }, nd = { "MXJ_SOJ236", "MXJ_SLSW00", "MXJ_SLSW01", "MXJ_SLSW02", "MXJ_SLSW03", "MXJ_SLSW04", "MXJ_SLSW05", "MXJ_SLSW06", "MXJ_SLSW07", "MXJ_SLSW08", "MXJ_SLSW09", "MXJ_SLSW10", "MXJ_SLSW11", "MXJ_SLSW12", "MXJ_SLSW13", "MXJ_SLSW14", "MXJ_SLSW15", "MXJ_SLSW16", "MXJ_SLSW" }, p = { -14.19, -6.74, -4560.62, -40.72, -6.74, -4542.73, -48.93, -7.02, -4537.19, -57.14, -7.57, -4531.65, -65.36, -8.22, -4526.11, -73.57, -8.64, -4520.57, -81.78, -9.07, -4515.03, -89.99, -9.51, -4509.49, -98.2, -9.95, -4503.95, -106.42, -10.38, -4498.42, -114.63, -10.78, -4492.88, -122.84, -11.14, -4487.34, -131.05, -11.45, -4481.8, -139.27, -11.7, -4476.26, -147.48, -11.88, -4470.72, -155.69, -11.98, -4465.18, -163.9, -12, -4459.64, -172.11, -12, -4454.1, -180.33, -12, -4448.56 } },
	}
	-- 4. THE STRIP north of the district: laid again from the joint MXJ_SJN (its stretch inside replaced by JStarN /
	-- JStarS); its options as they stand. JStarS takes the Strip's place in the chain order (the lit crossing at
	-- MXJ_400_m4200 keeps its first neighbour north: its light phases as they are)
	local strip
	for _, ch in W.Chains do
		if ch.name == "JStrip" then strip = ch end
	end
	assert(strip and strip.nodes[3] == "MXJ_400_m5480", "Z2b: the Strip is not as it was built")
	strip.pts = { V3(400, 0, -5382), V3(400, 0, -5480), V3(400, 0, -6120), V3(400, 0, -6760), V3(400, 0, -7400) }
	strip.nodes = { "MXJ_SJN", "MXJ_400_m5480", "MXJ_400_m6120", "MXJ_400_m6760", "MXJ_400_m7400" }
	strip.trim0 = nil
	strip.junctions = { { i = 2, half = 26 }, { i = 3, half = 18 }, { i = 4, half = 18 }, { i = 5, half = 36 } }
	ZB.chains, ZB.names = {}, {}
	local STRIP_AT = table.find(W.Chains, strip)
	for _, c in CH do
		local pts = {}
		for i = 1, #c.p, 3 do table.insert(pts, V3(c.p[i], c.p[i + 1], c.p[i + 2])) end
		assert(#pts == #c.nd, "Z2b: " .. c.n .. ": points and nodes differ")
		local js = {}
		for i = 1, #c.j, 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end
		local on = ZB.Traffic and c.tr ~= nil and string.find(c.tr, ZB.Set, 1, true) ~= nil
		local ch = { name = c.n, kind = "road", width = c.w, lanes = c.l, speed = c.sp, root = "MXMain", district = "Jackpot",
			traffic = if on then nil else false, lampStep = c.ls, pts = pts, nodes = c.nd, trim0 = c.t0, trim1 = c.t1, lowStart = c.low,
			closed = c.closed, stop0 = c.s0, stop1 = c.s1, junctions = js }
		if c.n == "JStarS" then
			table.insert(W.Chains, STRIP_AT, ch)
		else
			table.insert(W.Chains, ch)
		end
		table.insert(ZB.chains, c.n)
		table.insert(ZB.names, { c.n, c.lab })
	end
	ZB.again = { "JStrip" } -- (laid again shorter: its old folder is kept for undo)
	-- the district's junctions: node, x, z, kind (circus | cross | tee), the road that runs on
	ZB.junctions = {
		{ "MXJ_SC00", 400, -4970, "circus", "Jackpot Circus" },
		{ "MXJ_SC13", 400, -4710, "circus", "Jackpot Circus" },
		{ "MXJ_SC04", 507.77, -4912.7, "circus", "Jackpot Circus" },
		{ "MXJ_SOJ056", 814.19, -5119.38, "cross", "Golden Ring" },
		{ "MXJ_SC09", 510.25, -4771.11, "circus", "Jackpot Circus" },
		{ "MXJ_SOJ122", 823.68, -4575.26, "cross", "Golden Ring" },
		{ "MXJ_SC17", 292.23, -4767.3, "circus", "Jackpot Circus" },
		{ "MXJ_SOJ236", -14.19, -4560.62, "cross", "Golden Ring" },
		{ "MXJ_SC22", 289.75, -4908.89, "circus", "Jackpot Circus" },
		{ "MXJ_SOJ302", -23.68, -5104.74, "cross", "Golden Ring" },
		{ "MXJ_SI00", 400, -5160, "cross", "The Strip" },
		{ "MXJ_SI09", 665.3, -5018.94, "cross", "Ace Avenue" },
		{ "MXJ_SI18", 671.38, -4670.42, "cross", "King Avenue" },
		{ "MXJ_SI27", 400, -4520, "cross", "The Strip" },
		{ "MXJ_SI36", 134.7, -4661.06, "cross", "Queen Avenue" },
		{ "MXJ_SI45", 128.62, -5009.58, "cross", "Jack Avenue" },
		{ "MXJ_400_m5340", 400, -5338.98, "cross", "The Strip" },
		{ "MXJ_400_m4340", 400, -4341.02, "cross", "The Strip" },
		{ "MXJ_SOJ090", 899.6, -4840, "tee", "Golden Ring" },
		{ "MXJ_SOJ270", -99.6, -4840, "tee", "Golden Ring" },
		{ "MXJ_SXE", 1150, -4840, "cross", "Spade Street" },
	}
	-- NEON MILE's four gates inside (66_quests_mx.lua: JACKPOT.strip, thirds of each block; fixed): chain, x, z
	ZB.gates = { { "JStarS", 400, -4413.33 }, { "JStarS", 400, -4626.67 }, { "JStarN", 400, -5053.33 }, { "JStarN", 400, -5266.67 } }
	-- the west lanes' turning courts: chain, x, z, radius, the pad less the lane's own deck in triangles (0.05 under the
	-- decks' top, as contract Z2's courts)
	ZB.courts = {
		{ "JStarLaneNW", -193.63, -5210.94, 22, tris = { { -174.85, -5222.3, -174.58, -5221.94, -172.38, -5216.63 }, { -174.85, -5222.3, -172.38, -5216.63, -171.69, -5211.39 }, { -174.85, -5222.3, -171.69, -5211.39, -178.86, -5215.88 }, { -202.72, -5230.79, -199.32, -5232.19, -193.63, -5232.94 }, { -202.72, -5230.79, -193.63, -5232.94, -187.94, -5232.19 }, { -202.72, -5230.79, -187.94, -5232.19, -182.63, -5229.99 }, { -202.72, -5230.79, -182.63, -5229.99, -178.07, -5226.5 }, { -202.72, -5230.79, -178.07, -5226.5, -174.85, -5222.3 }, { -202.72, -5230.79, -174.85, -5222.3, -178.86, -5215.88 }, { -202.72, -5230.78, -178.86, -5215.88, -178.87, -5215.87 }, { -202.73, -5230.78, -202.72, -5230.78, -178.87, -5215.87 }, { -202.73, -5230.78, -178.87, -5215.87, -178.87, -5215.87 }, { -202.78, -5230.76, -202.73, -5230.78, -187.27, -5221.12 }, { -202.78, -5230.76, -187.27, -5221.12, -187.29, -5221.09 }, { -202.8, -5230.75, -202.78, -5230.76, -187.29, -5221.09 }, { -202.8, -5230.75, -187.29, -5221.09, -187.29, -5221.08 }, { -205.24, -5192.36, -209.19, -5195.38, -212.68, -5199.94 }, { -205.24, -5192.36, -212.68, -5199.94, -214.88, -5205.25 }, { -205.24, -5192.36, -214.88, -5205.25, -215.63, -5210.94 }, { -205.24, -5192.36, -215.63, -5210.94, -214.88, -5216.63 }, { -205.24, -5192.36, -214.88, -5216.63, -212.68, -5221.94 }, { -205.24, -5192.36, -212.68, -5221.94, -209.19, -5226.5 }, { -205.24, -5192.36, -209.19, -5226.5, -204.63, -5229.99 }, { -205.24, -5192.36, -204.63, -5229.99, -202.8, -5230.75 }, { -205.24, -5192.36, -202.8, -5230.75, -187.29, -5221.08 }, { -195.54, -5189.19, -199.32, -5189.69, -204.63, -5191.89 }, { -195.54, -5189.19, -204.63, -5191.89, -205.24, -5192.36 }, { -195.54, -5189.19, -205.24, -5192.36, -199.99, -5200.76 }, { -195.54, -5189.19, -199.99, -5200.76, -191.59, -5195.51 }, { -184.53, -5191.1, -187.94, -5189.69, -193.63, -5188.94 }, { -184.53, -5191.1, -193.63, -5188.94, -195.54, -5189.19 }, { -184.53, -5191.1, -195.54, -5189.19, -191.59, -5195.51 } } },
		{ "JStarLaneSW", -180.33, -4448.56, 22, tris = { { -182.98, -4470.21, -180.33, -4470.56, -174.64, -4469.81 }, { -182.98, -4470.21, -174.64, -4469.81, -172.04, -4468.74 }, { -182.98, -4470.21, -172.04, -4468.74, -178.88, -4464.14 }, { -202.31, -4448.38, -202.33, -4448.56, -201.58, -4454.25 }, { -202.31, -4448.38, -201.58, -4454.25, -199.38, -4459.56 }, { -202.31, -4448.38, -199.38, -4459.56, -195.89, -4464.12 }, { -202.31, -4448.38, -195.89, -4464.12, -191.33, -4467.61 }, { -202.31, -4448.38, -191.33, -4467.61, -186.02, -4469.81 }, { -202.31, -4448.38, -186.02, -4469.81, -182.98, -4470.21 }, { -202.31, -4448.38, -182.98, -4470.21, -178.88, -4464.14 }, { -178.88, -4464.14, -172.04, -4468.74, -171.99, -4468.71 }, { -178.88, -4464.14, -171.99, -4468.71, -178.85, -4464.09 }, { -202.29, -4448.29, -202.31, -4448.38, -178.88, -4464.14 }, { -202.29, -4448.29, -178.88, -4464.14, -178.85, -4464.09 }, { -178.85, -4464.09, -171.99, -4468.71, -171.96, -4468.7 }, { -178.85, -4464.09, -171.96, -4468.7, -178.83, -4464.07 }, { -202.29, -4448.26, -202.29, -4448.29, -178.85, -4464.09 }, { -202.29, -4448.26, -178.85, -4464.09, -178.83, -4464.07 }, { -178.83, -4464.07, -171.96, -4468.7, -171.94, -4468.69 }, { -178.83, -4464.07, -171.94, -4468.69, -178.82, -4464.05 }, { -202.29, -4448.23, -202.29, -4448.25, -186.21, -4459.09 }, { -202.29, -4448.23, -186.21, -4459.09, -178.83, -4464.07 }, { -202.29, -4448.23, -178.83, -4464.07, -178.82, -4464.05 }, { -202.28, -4448.22, -202.29, -4448.23, -187.04, -4458.51 }, { -202.28, -4448.22, -187.04, -4458.51, -187.03, -4458.51 }, { -202.28, -4448.21, -202.28, -4448.22, -187.03, -4458.51 }, { -202.28, -4448.21, -187.03, -4458.51, -187.03, -4458.5 }, { -202.28, -4448.19, -202.28, -4448.21, -187.03, -4458.5 }, { -202.28, -4448.19, -187.03, -4458.5, -187.02, -4458.49 }, { -202.28, -4448.19, -202.28, -4448.19, -187.02, -4458.49 }, { -202.28, -4448.19, -187.02, -4458.49, -187.02, -4458.49 }, { -168.12, -4430.44, -169.33, -4429.51, -174.64, -4427.31 }, { -168.12, -4430.44, -174.64, -4427.31, -180.33, -4426.56 }, { -168.12, -4430.44, -180.33, -4426.56, -186.02, -4427.31 }, { -168.12, -4430.44, -186.02, -4427.31, -191.33, -4429.51 }, { -168.12, -4430.44, -191.33, -4429.51, -195.89, -4433 }, { -168.12, -4430.44, -195.89, -4433, -199.38, -4437.56 }, { -168.12, -4430.44, -199.38, -4437.56, -201.58, -4442.87 }, { -168.12, -4430.44, -201.58, -4442.87, -202.28, -4448.19 }, { -168.12, -4430.44, -202.28, -4448.19, -187.02, -4458.49 }, { -161.16, -4437.86, -161.28, -4437.56, -164.77, -4433 }, { -161.16, -4437.86, -164.77, -4433, -168.12, -4430.44 }, { -161.16, -4437.86, -168.12, -4430.44, -173.62, -4438.61 }, { -161.16, -4437.86, -173.62, -4438.61, -165.4, -4444.15 }, { -158.33, -4448.56, -159.08, -4442.87, -161.16, -4437.86 }, { -158.33, -4448.56, -161.16, -4437.86, -165.4, -4444.15 }, { -158.33, -4448.56, -165.4, -4444.15, -158.37, -4448.89 } } },
	}
	-- 5. THE BLOCKS (72_district_J.lua): id, kind (square | court | carpark | yard | garden), the kerb (the decks' edges),
	-- the lot (inside the sidewalk ring)
	ZB.blocks = {
		{ id = "island", kind = "square", level = 0, kerb = { 400.04, -4949.84, 426.57, -4946.59, 451.57, -4936.99, 473.51, -4921.63, 491.11, -4901.38, 502.71, -4879.01, 508.9, -4854.53, 509.34, -4829.28, 504, -4804.6, 493.22, -4781.88, 475.61, -4760.32, 453.26, -4743.93, 427.5, -4733.66, 399.96, -4730.16, 373.43, -4733.41, 348.43, -4743.01, 326.49, -4758.37, 308.89, -4778.62, 297.29, -4800.99, 291.1, -4825.47, 290.66, -4850.72, 296, -4875.4, 306.78, -4898.12, 324.39, -4919.68, 346.74, -4936.07, 372.5, -4946.34 }, lot = { 400.07, -4937.75, 423.65, -4934.86, 445.89, -4926.31, 465.42, -4912.65, 481.12, -4894.59, 491.42, -4874.72, 496.93, -4852.93, 497.32, -4830.46, 492.57, -4808.49, 483.01, -4788.34, 467.29, -4769.1, 447.39, -4754.51, 424.47, -4745.37, 399.93, -4742.25, 376.35, -4745.14, 354.11, -4753.69, 334.58, -4767.35, 318.88, -4785.41, 308.58, -4805.28, 303.07, -4827.07, 302.68, -4849.54, 307.43, -4871.51, 316.99, -4891.66, 332.71, -4910.9, 352.61, -4925.49, 375.53, -4934.63 } },
		{ id = "in0", kind = "court", level = 0.8, kerb = { 426, -4986.96, 426, -5140.56, 432.73, -5140.2, 465.07, -5134.88, 496.65, -5126.08, 527.1, -5113.93, 541.56, -5106.24, 556.03, -5098.55, 583.13, -5080.11, 608.08, -5058.84, 630.58, -5035, 639.48, -5023.24, 623.73, -5012.61, 607.97, -5001.99, 592.23, -4991.36, 576.47, -4980.75, 560.71, -4970.12, 544.97, -4959.49, 529.21, -4948.87, 512.58, -4937.66, 500.47, -4951.59, 470.49, -4972.57, 436.33, -4985.69 }, lot = { 440, -4997.14, 440, -5126.84, 462.48, -5123.14, 492.81, -5114.7, 522.04, -5103.02, 549.82, -5088.26, 575.84, -5070.55, 599.8, -5050.13, 621.4, -5027.24, 622.26, -5026.1, 617.02, -5022.56, 601.26, -5011.94, 585.52, -5001.31, 569.76, -4990.7, 554, -4980.07, 538.26, -4969.44, 522.5, -4958.82, 514.67, -4953.54, 508.56, -4960.57, 476.17, -4983.25 } },
		{ id = "in1", kind = "garden", level = 0.6, kerb = { 532.8, -4907.87, 549.33, -4919.03, 565.09, -4929.65, 580.85, -4940.28, 596.59, -4950.89, 612.35, -4961.52, 628.11, -4972.15, 643.85, -4982.77, 659.45, -4993.29, 669.84, -4975.53, 684.94, -4939.97, 695.36, -4902.79, 700.96, -4864.57, 701.3, -4845.26, 701.64, -4825.96, 697.38, -4787.57, 688.24, -4750.03, 674.41, -4713.98, 664.64, -4695.86, 648.69, -4705.82, 632.58, -4715.89, 616.47, -4725.96, 600.35, -4736.04, 584.24, -4746.1, 568.13, -4756.16, 552.02, -4766.23, 535.09, -4776.81, 542.12, -4791.62, 549.42, -4825.34, 548.82, -4859.85, 540.35, -4893.31 }, lot = { 548.38, -4903.9, 556.04, -4909.08, 571.8, -4919.7, 587.56, -4930.33, 603.3, -4940.94, 619.06, -4951.57, 634.82, -4962.2, 650.56, -4972.82, 655.55, -4976.18, 659.1, -4970.13, 673.59, -4935.99, 683.6, -4900.29, 688.98, -4863.59, 689.63, -4826.52, 685.54, -4789.66, 676.76, -4753.62, 663.48, -4719, 660.15, -4712.82, 655.05, -4716, 622.83, -4736.14, 606.7, -4746.21, 590.6, -4756.27, 558.38, -4776.41, 550.52, -4781.32, 553.55, -4787.73, 561.44, -4824.16, 560.79, -4861.45, 551.64, -4897.6 } },
		{ id = "in2", kind = "court", level = 0.8, kerb = { 515.87, -4746.37, 532.94, -4735.71, 549.05, -4725.64, 565.16, -4715.56, 581.27, -4705.5, 597.39, -4695.44, 613.5, -4685.37, 629.61, -4675.3, 645.69, -4665.25, 636.5, -4652.25, 613.94, -4626.88, 588.68, -4604.22, 561.01, -4584.53, 546.16, -4576.3, 531.32, -4568.07, 499.97, -4555.05, 467.36, -4545.63, 433.9, -4539.93, 426, -4539.49, 426, -4693.15, 437.6, -4694.62, 472.8, -4708.67, 503.37, -4731.08 }, lot = { 518.47, -4730.6, 526.58, -4725.53, 558.8, -4705.39, 574.92, -4695.33, 591.03, -4685.26, 623.25, -4665.12, 628.56, -4661.8, 627.09, -4659.72, 605.43, -4635.36, 581.17, -4613.6, 554.6, -4594.7, 526.09, -4578.9, 495.99, -4566.39, 464.68, -4557.35, 440, -4553.15, 440, -4682.83, 440.63, -4682.91, 478.67, -4698.09, 511.69, -4722.3 } },
		{ id = "in3", kind = "court", level = -0.4, kerb = { 374, -4693.04, 374, -4539.44, 367.27, -4539.8, 334.93, -4545.12, 303.35, -4553.92, 272.9, -4566.07, 258.44, -4573.76, 243.97, -4581.45, 216.87, -4599.89, 191.92, -4621.16, 169.42, -4645, 160.52, -4656.76, 176.27, -4667.39, 192.03, -4678.01, 207.77, -4688.64, 223.53, -4699.25, 239.29, -4709.88, 255.03, -4720.51, 270.79, -4731.13, 287.42, -4742.34, 299.53, -4728.41, 329.51, -4707.43, 363.67, -4694.31 }, lot = { 360, -4682.86, 360, -4553.16, 337.52, -4556.86, 307.19, -4565.3, 277.96, -4576.98, 250.18, -4591.74, 224.16, -4609.45, 200.2, -4629.87, 178.6, -4652.76, 177.74, -4653.9, 182.98, -4657.44, 198.74, -4668.06, 214.48, -4678.69, 230.24, -4689.3, 246, -4699.93, 261.74, -4710.56, 277.5, -4721.18, 285.33, -4726.46, 291.44, -4719.43, 323.83, -4696.75 } },
		{ id = "in4", kind = "carpark", level = -8, kerb = { 267.2, -4772.13, 250.67, -4760.97, 234.91, -4750.35, 219.15, -4739.72, 203.41, -4729.11, 187.65, -4718.48, 171.89, -4707.85, 156.15, -4697.23, 140.55, -4686.71, 130.16, -4704.47, 115.06, -4740.03, 104.64, -4777.21, 99.04, -4815.43, 98.7, -4834.74, 98.36, -4854.04, 102.62, -4892.43, 111.76, -4929.97, 125.59, -4966.02, 135.36, -4984.14, 151.31, -4974.18, 167.42, -4964.11, 183.53, -4954.04, 199.65, -4943.96, 215.76, -4933.9, 231.87, -4923.84, 247.98, -4913.77, 264.91, -4903.19, 257.88, -4888.38, 250.58, -4854.66, 251.18, -4820.15, 259.65, -4786.69 }, lot = { 251.62, -4776.1, 243.96, -4770.92, 228.2, -4760.3, 212.44, -4749.67, 196.7, -4739.06, 180.94, -4728.43, 165.18, -4717.8, 149.44, -4707.18, 144.45, -4703.82, 140.9, -4709.87, 126.41, -4744.01, 116.4, -4779.71, 111.02, -4816.41, 110.37, -4853.48, 114.46, -4890.34, 123.24, -4926.38, 136.52, -4961, 139.85, -4967.18, 144.95, -4964, 177.17, -4943.86, 193.3, -4933.79, 209.4, -4923.73, 241.62, -4903.59, 249.48, -4898.68, 246.45, -4892.27, 238.56, -4855.84, 239.21, -4818.55, 248.36, -4782.4 } },
		{ id = "in5", kind = "court", level = -0.5, kerb = { 284.13, -4933.63, 267.06, -4944.29, 250.95, -4954.36, 234.84, -4964.44, 218.73, -4974.5, 202.61, -4984.56, 186.5, -4994.63, 170.39, -5004.7, 154.31, -5014.75, 163.5, -5027.75, 186.06, -5053.12, 211.32, -5075.78, 238.99, -5095.47, 253.84, -5103.7, 268.68, -5111.93, 300.03, -5124.95, 332.64, -5134.37, 366.1, -5140.07, 374, -5140.51, 374, -4986.85, 362.4, -4985.38, 327.2, -4971.33, 296.63, -4948.92 }, lot = { 281.53, -4949.4, 273.42, -4954.47, 241.2, -4974.61, 225.08, -4984.67, 208.97, -4994.74, 176.75, -5014.88, 171.44, -5018.2, 172.91, -5020.28, 194.57, -5044.64, 218.83, -5066.4, 245.4, -5085.3, 273.91, -5101.1, 304.01, -5113.61, 335.32, -5122.65, 360, -5126.85, 360, -4997.17, 359.37, -4997.09, 321.33, -4981.91, 288.31, -4957.7 } },
		{ id = "mid0", kind = "court", level = 0.8, kerb = { 426, -5176.62, 426, -5320.98, 431.06, -5320.98, 468.9, -5317.03, 506.52, -5310.07, 543.46, -5300.14, 579.51, -5287.32, 614.41, -5271.67, 647.97, -5253.31, 679.97, -5232.34, 710.21, -5208.89, 738.49, -5183.14, 764.63, -5155.2, 788.48, -5125.3, 789.2, -5124.23, 779.25, -5117.52, 766.9, -5109.19, 754.55, -5100.86, 742.19, -5092.52, 729.85, -5084.19, 717.4, -5075.8, 704.97, -5067.41, 692.55, -5059.02, 680.11, -5050.65, 669.36, -5043.4, 658.1, -5058.28, 632.92, -5084.96, 604.99, -5108.77, 574.65, -5129.41, 558.46, -5138.02, 542.26, -5146.63, 508.19, -5160.24, 472.85, -5170.08, 436.63, -5176.04 }, lot = { 440, -5187.65, 440, -5307.98, 467.19, -5305.15, 503.87, -5298.36, 539.89, -5288.68, 575.04, -5276.18, 609.06, -5260.91, 641.8, -5243.01, 673, -5222.56, 702.48, -5199.7, 730.05, -5174.59, 755.55, -5147.35, 771.8, -5126.97, 747.84, -5110.81, 735.48, -5102.47, 723.14, -5094.14, 710.69, -5085.75, 685.84, -5068.97, 673.4, -5060.6, 672.08, -5059.7, 667.28, -5066.04, 641.2, -5093.67, 612.28, -5118.33, 580.86, -5139.7, 547.32, -5157.54, 512.03, -5171.62, 475.44, -5181.82 } },
		{ id = "mid1", kind = "carpark", level = 14.8, kerb = { 689.36, -5013.46, 700.23, -5020.79, 712.67, -5029.18, 725.11, -5037.57, 737.54, -5045.96, 749.98, -5054.35, 762.33, -5062.68, 774.69, -5071.02, 787.04, -5079.35, 799.39, -5087.68, 809.34, -5094.39, 810.07, -5093.31, 827.5, -5062.6, 842.68, -5030.67, 855.46, -4997.73, 865.79, -4963.93, 873.62, -4929.46, 878.9, -4894.52, 881.6, -4859.31, 881.6, -4840, 881.6, -4820.72, 878.53, -4782.41, 872.42, -4744.47, 863.32, -4707.15, 851.26, -4670.67, 836.33, -4635.25, 818.63, -4601.15, 817.96, -4600.06, 807.78, -4606.43, 795.13, -4614.32, 782.51, -4622.2, 769.87, -4630.1, 757.24, -4637.99, 744.52, -4645.94, 731.8, -4653.9, 719.08, -4661.84, 706.36, -4669.78, 695.23, -4676.74, 707.19, -4698.94, 722.68, -4739.29, 732.9, -4781.31, 737.68, -4824.28, 737.3, -4845.9, 736.92, -4867.51, 730.64, -4910.29, 718.98, -4951.91, 702.08, -4991.71 }, lot = { 705.4, -5009.81, 706.94, -5010.84, 719.38, -5019.23, 744.25, -5036.01, 756.69, -5044.4, 769.04, -5052.73, 781.4, -5061.07, 805.39, -5077.25, 816.85, -5057.06, 831.65, -5025.92, 844.11, -4993.8, 854.19, -4960.84, 861.82, -4927.23, 866.97, -4893.17, 869.6, -4858.85, 869.6, -4821.2, 866.61, -4783.85, 860.65, -4746.85, 851.78, -4710.46, 840.01, -4674.89, 825.46, -4640.35, 813.38, -4617.07, 801.49, -4624.5, 788.87, -4632.38, 776.23, -4640.28, 763.6, -4648.17, 738.15, -4664.07, 725.43, -4672.01, 711.13, -4680.95, 718.12, -4693.92, 734.16, -4735.7, 744.74, -4779.22, 749.69, -4823.72, 748.9, -4868.49, 742.4, -4912.79, 730.33, -4955.89, 712.82, -4997.11 } },
		{ id = "mid2", kind = "yard", level = 1, kerb = { 676.26, -4646.14, 687.28, -4639.26, 700, -4631.3, 712.72, -4623.36, 725.44, -4615.42, 738.16, -4607.46, 750.79, -4599.58, 763.43, -4591.68, 776.07, -4583.78, 788.7, -4575.89, 798.88, -4569.54, 798.19, -4568.43, 776.53, -4539.1, 752.7, -4511.5, 726.84, -4485.78, 699.14, -4462.06, 669.7, -4440.53, 638.72, -4421.29, 606.37, -4404.44, 572.86, -4390.07, 538.33, -4378.3, 503.03, -4369.16, 467.13, -4362.72, 431.08, -4359.02, 426, -4359.02, 426, -4503.43, 437.94, -4504.11, 475.4, -4510.49, 511.91, -4521.03, 547, -4535.61, 563.62, -4544.82, 580.23, -4554.03, 611.2, -4576.06, 639.5, -4601.44, 664.74, -4629.83 }, lot = { 679.52, -4629.95, 693.65, -4621.13, 706.37, -4613.19, 731.8, -4597.29, 744.43, -4589.4, 757.07, -4581.5, 769.71, -4573.6, 781.6, -4566.18, 767.14, -4546.6, 743.91, -4519.68, 718.7, -4494.6, 691.68, -4471.48, 662.99, -4450.49, 632.78, -4431.72, 601.22, -4415.29, 568.55, -4401.28, 534.89, -4389.8, 500.46, -4380.89, 465.46, -4374.61, 440, -4372, 440, -4492.28, 478.08, -4498.77, 515.89, -4509.69, 552.23, -4524.78, 586.64, -4543.86, 618.71, -4566.68, 648.01, -4592.96, 674.15, -4622.36 } },
		{ id = "mid3", kind = "court", level = -0.8, kerb = { 374, -4503.38, 374, -4359.02, 368.94, -4359.02, 331.1, -4362.97, 293.48, -4369.93, 256.54, -4379.86, 220.49, -4392.68, 185.59, -4408.33, 152.03, -4426.69, 120.03, -4447.66, 89.79, -4471.11, 61.51, -4496.86, 35.37, -4524.8, 11.52, -4554.7, 10.8, -4555.77, 20.75, -4562.48, 33.1, -4570.81, 45.45, -4579.14, 57.81, -4587.48, 70.15, -4595.81, 82.6, -4604.2, 95.03, -4612.59, 107.45, -4620.98, 119.89, -4629.36, 130.63, -4636.6, 141.9, -4621.72, 167.08, -4595.04, 195.01, -4571.23, 225.35, -4550.59, 241.54, -4541.98, 257.74, -4533.37, 291.81, -4519.76, 327.15, -4509.92, 363.37, -4503.96 }, lot = { 360, -4492.35, 360, -4372.02, 332.81, -4374.85, 296.13, -4381.64, 260.11, -4391.32, 224.96, -4403.82, 190.94, -4419.09, 158.2, -4436.99, 127, -4457.44, 97.52, -4480.3, 69.95, -4505.41, 44.45, -4532.65, 28.2, -4553.03, 52.16, -4569.19, 64.52, -4577.53, 76.86, -4585.86, 89.31, -4594.25, 114.16, -4611.03, 126.6, -4619.41, 127.92, -4620.3, 132.72, -4613.96, 158.8, -4586.33, 187.72, -4561.67, 219.14, -4540.3, 252.68, -4522.46, 287.97, -4508.38, 324.56, -4498.18 } },
		{ id = "mid4", kind = "court", level = -0.4, kerb = { 110.64, -4666.54, 99.77, -4659.2, 87.33, -4650.82, 74.89, -4642.43, 62.46, -4634.04, 50.02, -4625.65, 37.67, -4617.32, 25.31, -4608.98, 12.96, -4600.65, 0.61, -4592.32, -9.34, -4585.61, -10.07, -4586.69, -27.5, -4617.4, -42.68, -4649.33, -55.46, -4682.27, -65.79, -4716.07, -73.62, -4750.54, -78.9, -4785.48, -81.6, -4820.69, -81.6, -4840, -81.6, -4859.28, -78.53, -4897.59, -72.42, -4935.53, -63.32, -4972.85, -51.26, -5009.33, -36.33, -5044.75, -18.63, -5078.85, -17.96, -5079.94, -7.78, -5073.57, 4.87, -5065.68, 17.49, -5057.8, 30.13, -5049.9, 42.76, -5042.01, 55.48, -5034.06, 68.2, -5026.1, 80.92, -5018.16, 93.64, -5010.22, 104.77, -5003.26, 92.81, -4981.06, 77.32, -4940.71, 67.1, -4898.69, 62.32, -4855.72, 62.7, -4834.1, 63.08, -4812.49, 69.36, -4769.71, 81.02, -4728.09, 97.92, -4688.29 }, lot = { 94.6, -4670.2, 93.06, -4669.15, 80.62, -4660.77, 55.75, -4643.99, 43.31, -4635.6, 30.96, -4627.27, 18.6, -4618.93, -5.39, -4602.75, -16.85, -4622.94, -31.65, -4654.08, -44.11, -4686.2, -54.19, -4719.16, -61.82, -4752.77, -66.97, -4786.83, -69.6, -4821.15, -69.6, -4858.8, -66.61, -4896.15, -60.65, -4933.15, -51.78, -4969.54, -40.01, -5005.11, -25.46, -5039.65, -13.38, -5062.93, -1.49, -5055.5, 11.13, -5047.62, 23.77, -5039.72, 36.4, -5031.83, 61.85, -5015.93, 74.57, -5007.99, 88.87, -4999.05, 81.88, -4986.08, 65.84, -4944.3, 55.26, -4900.78, 50.31, -4856.28, 51.1, -4811.51, 57.6, -4767.21, 69.67, -4724.11, 87.18, -4682.89 } },
		{ id = "mid5", kind = "garden", level = -0.6, kerb = { 123.74, -5033.86, 112.72, -5040.74, 100, -5048.7, 87.28, -5056.64, 74.56, -5064.58, 61.84, -5072.54, 49.21, -5080.42, 36.57, -5088.32, 23.93, -5096.22, 11.3, -5104.11, 1.12, -5110.46, 1.81, -5111.57, 23.47, -5140.9, 47.3, -5168.5, 73.16, -5194.22, 100.86, -5217.94, 130.3, -5239.47, 161.28, -5258.71, 193.63, -5275.56, 227.14, -5289.93, 261.67, -5301.7, 296.97, -5310.84, 332.87, -5317.28, 368.92, -5320.98, 374, -5320.98, 374, -5176.57, 362.06, -5175.89, 324.6, -5169.51, 288.09, -5158.97, 253, -5144.39, 236.38, -5135.18, 219.77, -5125.97, 188.8, -5103.94, 160.5, -5078.56, 135.26, -5050.17 }, lot = { 120.48, -5050.05, 106.35, -5058.87, 93.63, -5066.81, 68.2, -5082.71, 55.57, -5090.6, 42.93, -5098.5, 30.29, -5106.4, 18.4, -5113.82, 32.86, -5133.4, 56.09, -5160.32, 81.3, -5185.4, 108.32, -5208.52, 137.01, -5229.51, 167.22, -5248.28, 198.78, -5264.71, 231.45, -5278.72, 265.11, -5290.2, 299.54, -5299.11, 334.54, -5305.39, 360, -5308, 360, -5187.72, 321.92, -5181.23, 284.11, -5170.31, 247.77, -5155.22, 213.36, -5136.14, 181.29, -5113.32, 151.99, -5087.04, 125.85, -5057.64 } },
		{ id = "ne", kind = "carpark", level = 0.8, kerb = { 426, -5356.98, 426, -5382, 426, -5454, 1282, -5454, 1282, -4858, 1242, -4858, 1219, -4858, 1196, -4858, 1173, -4858, 1162, -4858, 1162, -4872, 1162, -4896.2, 1162, -4920.41, 1162, -4960.62, 1162, -5001.48, 1157.51, -5042.81, 1144.04, -5082.84, 1122.28, -5119.05, 1093.26, -5149.74, 1058.33, -5173.48, 1019.12, -5189.17, 977.44, -5196.06, 935.26, -5193.86, 894.55, -5182.63, 857.76, -5163.24, 832.35, -5146.11, 822.4, -5139.39, 817.52, -5146.62, 791.89, -5178.76, 763.79, -5208.78, 733.39, -5236.47, 700.91, -5261.66, 666.51, -5284.21, 630.43, -5303.93, 592.93, -5320.76, 554.18, -5334.54, 514.48, -5345.21, 474.06, -5352.69, 432.94, -5356.98 }, lot = { 440, -5368.31, 440, -5440, 1270, -5440, 1270, -4870, 1170, -4870, 1170, -5001.91, 1165.37, -5044.54, 1151.34, -5086.22, 1128.69, -5123.91, 1098.48, -5155.87, 1062.1, -5180.58, 1021.28, -5196.92, 977.89, -5204.1, 933.97, -5201.8, 891.58, -5190.11, 853.65, -5170.12, 827.88, -5152.74, 827.2, -5153.73, 800.97, -5186.61, 772.23, -5217.33, 741.12, -5245.66, 707.88, -5271.44, 672.68, -5294.51, 635.78, -5314.69, 597.4, -5331.9, 557.75, -5346, 517.13, -5356.92, 475.77, -5364.57 } },
		{ id = "en", kind = "court", level = 2.8, kerb = { 917.6, -4858, 917.6, -4860.69, 914.7, -4898.6, 909.02, -4936.14, 900.61, -4973.19, 889.5, -5009.51, 875.76, -5044.93, 859.46, -5079.24, 840.69, -5112.29, 835.82, -5119.5, 845.77, -5126.21, 870.1, -5142.62, 903.43, -5160.19, 939.12, -5170.02, 976.1, -5171.96, 1012.62, -5165.91, 1046.99, -5152.16, 1077.62, -5131.36, 1103.06, -5104.45, 1122.12, -5072.72, 1133.93, -5037.63, 1138, -5000.18, 1138, -4960.62, 1138, -4920.41, 1138, -4896.2, 1138, -4872, 1138, -4858, 1129.2, -4858, 1118.8, -4858, 1108.4, -4858, 1098, -4858, 1087.6, -4858, 1077.2, -4858, 1066.8, -4858, 1056.4, -4858, 1046, -4858, 1035.6, -4858, 1025.2, -4858, 1014.8, -4858, 1004.4, -4858, 994, -4858, 983.6, -4858, 973.2, -4858, 962.8, -4858, 952.4, -4858, 942, -4858, 931.6, -4858 }, lot = { 928.92, -4870, 926.63, -4899.95, 920.82, -4938.37, 912.21, -4976.28, 900.85, -5013.44, 886.79, -5049.68, 870.11, -5084.78, 850.9, -5118.62, 850.25, -5119.58, 874.21, -5135.74, 906.4, -5152.71, 940.41, -5162.08, 975.65, -5163.92, 1010.46, -5158.16, 1043.22, -5145.06, 1072.4, -5125.23, 1096.65, -5099.59, 1114.82, -5069.34, 1126.07, -5035.9, 1130, -4999.75, 1130, -4870 } },
		{ id = "es", kind = "garden", level = 2.6, kerb = { 917.6, -4822, 917.6, -4819.28, 914.31, -4778.11, 907.74, -4737.33, 897.96, -4697.21, 884.98, -4658.01, 868.95, -4619.95, 849.93, -4583.29, 845.3, -4575.9, 855.48, -4569.54, 880.38, -4553.98, 913.07, -4538.11, 947.76, -4529.65, 983.43, -4528.72, 1018.51, -4535.34, 1051.4, -4549.24, 1080.6, -4569.76, 1104.81, -4596, 1122.93, -4626.75, 1134.13, -4660.65, 1138, -4696.78, 1138, -4732.11, 1138, -4768.07, 1138, -4788.03, 1138, -4808, 1138, -4822, 1129.2, -4822, 1118.8, -4822, 1108.4, -4822, 1098, -4822, 1087.6, -4822, 1077.2, -4822, 1066.8, -4822, 1056.4, -4822, 1046, -4822, 1035.6, -4822, 1025.2, -4822, 1014.8, -4822, 1004.4, -4822, 994, -4822, 983.6, -4822, 973.2, -4822, 962.8, -4822, 952.4, -4822, 942, -4822, 931.6, -4822 }, lot = { 928.9, -4810, 926.23, -4776.67, 919.51, -4734.95, 909.5, -4693.9, 896.23, -4653.79, 879.82, -4614.85, 860.36, -4577.34, 859.72, -4576.32, 884.25, -4560.99, 915.79, -4545.68, 948.82, -4537.63, 982.79, -4536.74, 1016.19, -4543.05, 1047.5, -4556.27, 1075.3, -4575.81, 1098.35, -4600.79, 1115.6, -4630.08, 1126.27, -4662.35, 1130, -4697.21, 1130, -4810 } },
		{ id = "se", kind = "carpark", level = 1, kerb = { 426, -4323.02, 426, -4218, 1282, -4218, 1282, -4822, 1242, -4822, 1219, -4822, 1196, -4822, 1173, -4822, 1162, -4822, 1162, -4808, 1162, -4788.03, 1162, -4768.07, 1162, -4732.11, 1162, -4695.5, 1157.73, -4655.55, 1144.91, -4616.79, 1124.19, -4581.6, 1096.5, -4551.6, 1063.1, -4528.12, 1025.49, -4512.24, 985.37, -4504.66, 944.56, -4505.73, 904.89, -4515.39, 868.74, -4532.94, 842.76, -4549.18, 832.58, -4555.54, 827.97, -4548.17, 804.67, -4516.62, 779.06, -4486.94, 751.28, -4459.3, 721.5, -4433.82, 689.86, -4410.67, 656.56, -4389.99, 621.79, -4371.88, 585.78, -4356.45, 548.67, -4343.78, 510.73, -4333.96, 472.15, -4327.04, 432.92, -4323.02 }, lot = { 440, -4311.68, 440, -4230, 1270, -4230, 1270, -4810, 1170, -4810, 1170, -4695.07, 1165.59, -4653.85, 1152.24, -4613.46, 1130.65, -4576.81, 1101.8, -4545.55, 1067, -4521.09, 1027.81, -4504.53, 986.01, -4496.64, 943.5, -4497.75, 902.17, -4507.82, 864.87, -4525.93, 838.52, -4542.4, 837.9, -4541.41, 814.06, -4509.12, 787.85, -4478.76, 759.42, -4450.48, 728.96, -4424.4, 696.57, -4400.71, 662.5, -4379.56, 626.94, -4361.03, 590.09, -4345.24, 552.11, -4332.28, 513.3, -4322.23, 473.82, -4315.15 } },
		{ id = "nw", kind = "court", level = -0.9, kerb = { 374, -5356.98, 374, -5382, 374, -5454, -282, -5454, -282, -4858, -242, -4858, -231.96, -4858, -221.93, -4858, -211.89, -4858, -201.85, -4858, -191.82, -4858, -181.78, -4858, -171.75, -4858, -161.71, -4858, -151.67, -4858, -141.64, -4858, -131.6, -4858, -117.6, -4858, -117.6, -4860.72, -114.31, -4901.89, -107.74, -4942.67, -97.96, -4982.79, -84.98, -5021.99, -68.95, -5060.05, -49.93, -5096.71, -45.3, -5104.1, -57.18, -5111.52, -65.58, -5116.77, -73.98, -5122.02, -82.38, -5127.27, -90.78, -5132.52, -99.18, -5137.77, -107.58, -5143.02, -115.98, -5148.27, -124.38, -5153.52, -132.79, -5158.77, -141.19, -5164.02, -149.59, -5169.27, -157.99, -5174.51, -166.39, -5179.76, -174.79, -5185.01, -183.19, -5190.26, -184.35, -5190.99, -189.72, -5189.29, -195.34, -5189.01, -200.84, -5190.16, -205.88, -5192.67, -210.12, -5196.37, -213.27, -5201.03, -215.14, -5206.34, -215.61, -5211.94, -214.63, -5217.49, -212.29, -5222.6, -208.72, -5226.95, -204.16, -5230.25, -198.92, -5232.29, -193.33, -5232.94, -187.76, -5232.14, -182.57, -5229.96, -178.11, -5226.53, -174.66, -5222.09, -172.46, -5216.91, -171.63, -5211.34, -170.47, -5210.62, -162.07, -5205.37, -153.67, -5200.12, -145.27, -5194.87, -136.87, -5189.63, -128.47, -5184.38, -120.07, -5179.13, -111.66, -5173.88, -103.26, -5168.63, -94.86, -5163.38, -86.46, -5158.13, -78.06, -5152.88, -69.66, -5147.63, -61.26, -5142.38, -52.86, -5137.13, -44.46, -5131.88, -32.58, -5124.45, -27.97, -5131.83, -4.67, -5163.38, 20.94, -5193.06, 48.72, -5220.7, 78.5, -5246.18, 110.14, -5269.33, 143.44, -5290.01, 178.21, -5308.12, 214.22, -5323.55, 251.33, -5336.22, 289.27, -5346.04, 327.85, -5352.96, 367.08, -5356.98 }, lot = { 360, -5368.32, 360, -5440, -270, -5440, -270, -4870, -128.9, -4870, -126.23, -4903.33, -119.51, -4945.05, -109.5, -4986.1, -96.23, -5026.21, -79.82, -5065.15, -60.36, -5102.66, -59.72, -5103.68, -61.42, -5104.74, -128.62, -5146.74, -137.03, -5151.99, -153.82, -5162.49, -162.22, -5167.73, -185.46, -5182.25, -188.28, -5181.35, -195.96, -5180.96, -203.49, -5182.54, -210.37, -5185.97, -216.16, -5191.03, -220.47, -5197.4, -223.03, -5204.65, -223.66, -5212.31, -222.33, -5219.89, -219.13, -5226.88, -214.25, -5232.82, -208.03, -5237.34, -200.86, -5240.12, -193.22, -5241, -185.61, -5239.92, -178.52, -5236.93, -172.42, -5232.25, -167.71, -5226.17, -164.69, -5219.1, -164.26, -5216.17, -141.04, -5201.65, -132.64, -5196.41, -115.83, -5185.91, -107.42, -5180.66, -40.22, -5138.66, -38.52, -5137.6, -37.9, -5138.59, -14.06, -5170.88, 12.15, -5201.24, 40.58, -5229.52, 71.04, -5255.6, 103.43, -5279.29, 137.5, -5300.44, 173.06, -5318.97, 209.91, -5334.76, 247.89, -5347.72, 286.7, -5357.77, 326.18, -5364.85 } },
		{ id = "sw", kind = "carpark", level = -0.8, kerb = { 374, -4323.02, 367.06, -4323.02, 325.94, -4327.31, 285.52, -4334.79, 245.82, -4345.46, 207.07, -4359.24, 169.57, -4376.07, 133.49, -4395.79, 99.09, -4418.34, 66.61, -4443.53, 36.21, -4471.22, 8.11, -4501.24, -17.52, -4533.38, -22.4, -4540.61, -34.01, -4532.78, -42.22, -4527.24, -50.43, -4521.7, -58.65, -4516.16, -66.86, -4510.62, -75.07, -4505.08, -83.28, -4499.54, -91.49, -4494, -99.71, -4488.47, -107.92, -4482.93, -116.13, -4477.39, -124.34, -4471.85, -132.56, -4466.31, -140.77, -4460.77, -148.98, -4455.23, -157.19, -4449.69, -158.33, -4448.92, -158.96, -4443.33, -160.99, -4438.08, -164.28, -4433.52, -168.62, -4429.94, -173.73, -4427.57, -179.27, -4426.59, -184.88, -4427.03, -190.19, -4428.89, -194.85, -4432.04, -198.57, -4436.26, -201.09, -4441.29, -202.26, -4446.79, -201.99, -4452.41, -200.3, -4457.78, -197.31, -4462.55, -193.21, -4466.4, -188.26, -4469.08, -182.8, -4470.42, -177.17, -4470.33, -171.75, -4468.82, -170.61, -4469.59, -162.4, -4475.13, -154.19, -4480.67, -145.98, -4486.21, -137.76, -4491.75, -129.55, -4497.29, -121.34, -4502.83, -113.13, -4508.37, -104.91, -4513.9, -96.7, -4519.44, -88.49, -4524.98, -80.28, -4530.52, -72.07, -4536.06, -63.85, -4541.6, -55.64, -4547.14, -47.43, -4552.68, -35.83, -4560.5, -40.69, -4567.71, -59.46, -4600.76, -75.76, -4635.07, -89.5, -4670.49, -100.61, -4706.81, -109.02, -4743.86, -114.7, -4781.4, -117.6, -4819.31, -117.6, -4822, -131.6, -4822, -141.64, -4822, -151.67, -4822, -161.71, -4822, -171.75, -4822, -181.78, -4822, -191.82, -4822, -201.85, -4822, -211.89, -4822, -221.93, -4822, -231.96, -4822, -242, -4822, -282, -4822, -282, -4218, 374, -4218 }, lot = { 360, -4311.69, 324.23, -4315.43, 282.87, -4323.08, 242.25, -4334, 202.6, -4348.1, 164.22, -4365.31, 127.32, -4385.49, 92.12, -4408.56, 58.88, -4434.34, 27.77, -4462.67, -0.97, -4493.39, -27.2, -4526.27, -27.87, -4527.27, -29.54, -4526.15, -45.96, -4515.07, -54.18, -4509.53, -87.02, -4487.36, -95.24, -4481.83, -119.87, -4465.22, -128.09, -4459.68, -150.8, -4444.36, -151.13, -4441.41, -153.9, -4434.24, -158.39, -4428, -164.33, -4423.11, -171.31, -4419.88, -178.88, -4418.53, -186.54, -4419.14, -193.8, -4421.68, -200.18, -4425.98, -205.26, -4431.75, -208.71, -4438.62, -210.3, -4446.15, -209.93, -4453.83, -207.63, -4461.16, -203.54, -4467.68, -197.93, -4472.94, -191.17, -4476.6, -183.7, -4478.44, -176.01, -4478.31, -173.16, -4477.52, -150.45, -4492.84, -142.23, -4498.38, -117.6, -4515.01, -109.38, -4520.54, -76.54, -4542.69, -68.32, -4548.23, -51.9, -4559.31, -50.25, -4560.42, -50.9, -4561.38, -70.11, -4595.22, -86.79, -4630.32, -100.85, -4666.56, -112.21, -4703.72, -120.82, -4741.63, -126.63, -4780.05, -128.92, -4810, -270, -4810, -270, -4230, 360, -4230 } },
	}
	-- the sidewalk pieces (each block's ring: kerb edge and inner edge, mitred; 3 points = a corner triangle): each corner
	-- x, top, z (the top 0.8 over its street's y: every piece follows its street)
	ZB.walks = {
		{ 400.04, 0.8, -4949.84, 426.57, 0.8, -4946.59, 423.65, 0.8, -4934.86, 400.07, 0.8, -4937.75 },
		{ 426.57, 0.8, -4946.59, 451.57, 0.8, -4936.99, 445.89, 0.8, -4926.31, 423.65, 0.8, -4934.86 },
		{ 451.57, 0.8, -4936.99, 473.51, 0.8, -4921.63, 465.42, 0.8, -4912.65, 445.89, 0.8, -4926.31 },
		{ 473.51, 0.8, -4921.63, 491.11, 0.8, -4901.38, 481.12, 0.8, -4894.59, 465.42, 0.8, -4912.65 },
		{ 491.11, 0.8, -4901.38, 502.71, 0.8, -4879.01, 491.42, 0.8, -4874.72, 481.12, 0.8, -4894.59 },
		{ 502.71, 0.8, -4879.01, 508.9, 0.8, -4854.53, 496.93, 0.8, -4852.93, 491.42, 0.8, -4874.72 },
		{ 508.9, 0.8, -4854.53, 509.34, 0.8, -4829.28, 497.32, 0.8, -4830.46, 496.93, 0.8, -4852.93 },
		{ 509.34, 0.8, -4829.28, 504, 0.8, -4804.6, 492.57, 0.8, -4808.49, 497.32, 0.8, -4830.46 },
		{ 504, 0.8, -4804.6, 493.22, 0.8, -4781.88, 483.01, 0.8, -4788.34, 492.57, 0.8, -4808.49 },
		{ 493.22, 0.8, -4781.88, 475.61, 0.8, -4760.32, 467.29, 0.8, -4769.1, 483.01, 0.8, -4788.34 },
		{ 475.61, 0.8, -4760.32, 453.26, 0.8, -4743.93, 447.39, 0.8, -4754.51, 467.29, 0.8, -4769.1 },
		{ 453.26, 0.8, -4743.93, 427.5, 0.8, -4733.66, 424.47, 0.8, -4745.37, 447.39, 0.8, -4754.51 },
		{ 427.5, 0.8, -4733.66, 399.96, 0.8, -4730.16, 399.93, 0.8, -4742.25, 424.47, 0.8, -4745.37 },
		{ 399.96, 0.8, -4730.16, 373.43, 0.8, -4733.41, 376.35, 0.8, -4745.14, 399.93, 0.8, -4742.25 },
		{ 373.43, 0.8, -4733.41, 348.43, 0.8, -4743.01, 354.11, 0.8, -4753.69, 376.35, 0.8, -4745.14 },
		{ 348.43, 0.8, -4743.01, 326.49, 0.8, -4758.37, 334.58, 0.8, -4767.35, 354.11, 0.8, -4753.69 },
		{ 326.49, 0.8, -4758.37, 308.89, 0.8, -4778.62, 318.88, 0.8, -4785.41, 334.58, 0.8, -4767.35 },
		{ 308.89, 0.8, -4778.62, 297.29, 0.8, -4800.99, 308.58, 0.8, -4805.28, 318.88, 0.8, -4785.41 },
		{ 297.29, 0.8, -4800.99, 291.1, 0.8, -4825.47, 303.07, 0.8, -4827.07, 308.58, 0.8, -4805.28 },
		{ 291.1, 0.8, -4825.47, 290.66, 0.8, -4850.72, 302.68, 0.8, -4849.54, 303.07, 0.8, -4827.07 },
		{ 290.66, 0.8, -4850.72, 296, 0.8, -4875.4, 307.43, 0.8, -4871.51, 302.68, 0.8, -4849.54 },
		{ 296, 0.8, -4875.4, 306.78, 0.8, -4898.12, 316.99, 0.8, -4891.66, 307.43, 0.8, -4871.51 },
		{ 306.78, 0.8, -4898.12, 324.39, 0.8, -4919.68, 332.71, 0.8, -4910.9, 316.99, 0.8, -4891.66 },
		{ 324.39, 0.8, -4919.68, 346.74, 0.8, -4936.07, 352.61, 0.8, -4925.49, 332.71, 0.8, -4910.9 },
		{ 346.74, 0.8, -4936.07, 372.5, 0.8, -4946.34, 375.53, 0.8, -4934.63, 352.61, 0.8, -4925.49 },
		{ 372.5, 0.8, -4946.34, 400.04, 0.8, -4949.84, 400.07, 0.8, -4937.75, 375.53, 0.8, -4934.63 },
		{ 426, 0.8, -4986.96, 426, 0.8, -5140.56, 440, 0.8, -5126.84, 440, 0.8, -4997.14 },
		{ 426, 0.8, -5140.56, 432.73, 0.8, -5140.2, 440, 0.8, -5126.84 },
		{ 432.73, 0.8, -5140.2, 465.07, 0.8, -5134.88, 462.48, 0.8, -5123.14, 440, 0.8, -5126.84 },
		{ 465.07, 0.8, -5134.88, 496.65, 0.93, -5126.08, 492.81, 0.93, -5114.7, 462.48, 0.8, -5123.14 },
		{ 496.65, 0.93, -5126.08, 527.1, 1.35, -5113.93, 522.04, 1.35, -5103.02, 492.81, 0.93, -5114.7 },
		{ 527.1, 1.35, -5113.93, 541.56, 1.62, -5106.24, 535.93, 1.62, -5095.64, 522.04, 1.35, -5103.02 },
		{ 541.56, 1.62, -5106.24, 556.03, 2.12, -5098.55, 549.82, 2.12, -5088.26, 535.93, 1.62, -5095.64 },
		{ 556.03, 2.12, -5098.55, 583.13, 4.08, -5080.11, 575.84, 4.08, -5070.55, 549.82, 2.12, -5088.26 },
		{ 583.13, 4.08, -5080.11, 608.08, 6.03, -5058.84, 599.8, 6.03, -5050.13, 575.84, 4.08, -5070.55 },
		{ 608.08, 6.03, -5058.84, 630.58, 7, -5035, 621.4, 7, -5027.24, 599.8, 6.03, -5050.13 },
		{ 630.58, 7, -5035, 639.48, 7, -5023.24, 622.26, 7, -5026.1, 621.4, 7, -5027.24 },
		{ 639.48, 7, -5023.24, 623.73, 6.47, -5012.61, 617.02, 6.47, -5022.56, 622.26, 7, -5026.1 },
		{ 623.73, 6.47, -5012.61, 607.97, 5.4, -5001.99, 601.26, 5.4, -5011.94, 617.02, 6.47, -5022.56 },
		{ 607.97, 5.4, -5001.99, 592.23, 3.98, -4991.36, 585.52, 3.98, -5001.31, 601.26, 5.4, -5011.94 },
		{ 592.23, 3.98, -4991.36, 576.47, 2.55, -4980.75, 569.76, 2.55, -4990.7, 585.52, 3.98, -5001.31 },
		{ 576.47, 2.55, -4980.75, 560.71, 1.44, -4970.12, 554, 1.44, -4980.07, 569.76, 2.55, -4990.7 },
		{ 560.71, 1.44, -4970.12, 544.97, 0.85, -4959.49, 538.26, 0.85, -4969.44, 554, 1.44, -4980.07 },
		{ 544.97, 0.85, -4959.49, 529.21, 0.8, -4948.87, 522.5, 0.8, -4958.82, 538.26, 0.85, -4969.44 },
		{ 529.21, 0.8, -4948.87, 512.58, 0.8, -4937.66, 514.67, 0.8, -4953.54, 522.5, 0.8, -4958.82 },
		{ 512.58, 0.8, -4937.66, 500.47, 0.8, -4951.59, 508.56, 0.8, -4960.57, 514.67, 0.8, -4953.54 },
		{ 500.47, 0.8, -4951.59, 470.49, 0.8, -4972.57, 476.17, 0.8, -4983.25, 508.56, 0.8, -4960.57 },
		{ 470.49, 0.8, -4972.57, 436.33, 0.8, -4985.69, 440, 0.8, -4997.14, 476.17, 0.8, -4983.25 },
		{ 436.33, 0.8, -4985.69, 426, 0.8, -4986.96, 440, 0.8, -4997.14 },
		{ 532.8, 0.8, -4907.87, 549.33, 0.8, -4919.03, 556.04, 0.8, -4909.08, 548.38, 0.8, -4903.9 },
		{ 549.33, 0.8, -4919.03, 565.09, 0.85, -4929.65, 571.8, 0.85, -4919.7, 556.04, 0.8, -4909.08 },
		{ 565.09, 0.85, -4929.65, 580.85, 1.44, -4940.28, 587.56, 1.44, -4930.33, 571.8, 0.85, -4919.7 },
		{ 580.85, 1.44, -4940.28, 596.59, 2.55, -4950.89, 603.3, 2.55, -4940.94, 587.56, 1.44, -4930.33 },
		{ 596.59, 2.55, -4950.89, 612.35, 3.98, -4961.52, 619.06, 3.98, -4951.57, 603.3, 2.55, -4940.94 },
		{ 612.35, 3.98, -4961.52, 628.11, 5.4, -4972.15, 634.82, 5.4, -4962.2, 619.06, 3.98, -4951.57 },
		{ 628.11, 5.4, -4972.15, 643.85, 6.47, -4982.77, 650.56, 6.47, -4972.82, 634.82, 5.4, -4962.2 },
		{ 643.85, 6.47, -4982.77, 659.45, 6.995, -4993.29, 655.55, 6.995, -4976.18, 650.56, 6.47, -4972.82 },
		{ 659.45, 6.995, -4993.29, 669.84, 7, -4975.53, 659.1, 7, -4970.13, 655.55, 6.995, -4976.18 },
		{ 669.84, 7, -4975.53, 684.94, 8.15, -4939.97, 673.59, 8.15, -4935.99, 659.1, 7, -4970.13 },
		{ 684.94, 8.15, -4939.97, 695.36, 10.3, -4902.79, 683.6, 10.3, -4900.29, 673.59, 8.15, -4935.99 },
		{ 695.36, 10.3, -4902.79, 700.96, 11.31, -4864.57, 688.98, 11.31, -4863.59, 683.6, 10.3, -4900.29 },
		{ 700.96, 11.31, -4864.57, 701.3, 11.26, -4845.26, 689.3, 11.26, -4845.05, 688.98, 11.31, -4863.59 },
		{ 701.3, 11.26, -4845.26, 701.64, 11.22, -4825.96, 689.63, 11.22, -4826.52, 689.3, 11.26, -4845.05 },
		{ 701.64, 11.22, -4825.96, 697.38, 10, -4787.57, 685.54, 10, -4789.66, 689.63, 11.22, -4826.52 },
		{ 697.38, 10, -4787.57, 688.24, 7.71, -4750.03, 676.76, 7.71, -4753.62, 685.54, 10, -4789.66 },
		{ 688.24, 7.71, -4750.03, 674.41, 6.56, -4713.98, 663.48, 6.56, -4719, 676.76, 7.71, -4753.62 },
		{ 674.41, 6.56, -4713.98, 664.64, 6.554, -4695.86, 660.15, 6.554, -4712.82, 663.48, 6.56, -4719 },
		{ 664.64, 6.554, -4695.86, 648.69, 6.03, -4705.82, 655.05, 6.03, -4716, 660.15, 6.554, -4712.82 },
		{ 648.69, 6.03, -4705.82, 632.58, 4.96, -4715.89, 638.94, 4.96, -4726.07, 655.05, 6.03, -4716 },
		{ 632.58, 4.96, -4715.89, 616.47, 3.54, -4725.96, 622.83, 3.54, -4736.14, 638.94, 4.96, -4726.07 },
		{ 616.47, 3.54, -4725.96, 600.35, 2.11, -4736.04, 606.7, 2.11, -4746.21, 622.83, 3.54, -4736.14 },
		{ 600.35, 2.11, -4736.04, 584.24, 1.18, -4746.1, 590.6, 1.18, -4756.27, 606.7, 2.11, -4746.21 },
		{ 584.24, 1.18, -4746.1, 568.13, 0.78, -4756.16, 574.49, 0.78, -4766.34, 590.6, 1.18, -4756.27 },
		{ 568.13, 0.78, -4756.16, 552.02, 0.8, -4766.23, 558.38, 0.8, -4776.41, 574.49, 0.78, -4766.34 },
		{ 552.02, 0.8, -4766.23, 535.09, 0.8, -4776.81, 550.52, 0.8, -4781.32, 558.38, 0.8, -4776.41 },
		{ 535.09, 0.8, -4776.81, 542.12, 0.8, -4791.62, 553.55, 0.8, -4787.73, 550.52, 0.8, -4781.32 },
		{ 542.12, 0.8, -4791.62, 549.42, 0.8, -4825.34, 561.44, 0.8, -4824.16, 553.55, 0.8, -4787.73 },
		{ 549.42, 0.8, -4825.34, 548.82, 0.8, -4859.85, 560.79, 0.8, -4861.45, 561.44, 0.8, -4824.16 },
		{ 548.82, 0.8, -4859.85, 540.35, 0.8, -4893.31, 551.64, 0.8, -4897.6, 560.79, 0.8, -4861.45 },
		{ 540.35, 0.8, -4893.31, 532.8, 0.8, -4907.87, 548.38, 0.8, -4903.9, 551.64, 0.8, -4897.6 },
		{ 515.87, 0.8, -4746.37, 532.94, 0.8, -4735.71, 526.58, 0.8, -4725.53, 518.47, 0.8, -4730.6 },
		{ 532.94, 0.8, -4735.71, 549.05, 0.78, -4725.64, 542.69, 0.78, -4715.46, 526.58, 0.8, -4725.53 },
		{ 549.05, 0.78, -4725.64, 565.16, 1.18, -4715.56, 558.8, 1.18, -4705.39, 542.69, 0.78, -4715.46 },
		{ 565.16, 1.18, -4715.56, 581.27, 2.11, -4705.5, 574.92, 2.11, -4695.33, 558.8, 1.18, -4705.39 },
		{ 581.27, 2.11, -4705.5, 597.39, 3.54, -4695.44, 591.03, 3.54, -4685.26, 574.92, 2.11, -4695.33 },
		{ 597.39, 3.54, -4695.44, 613.5, 4.96, -4685.37, 607.14, 4.96, -4675.19, 591.03, 3.54, -4685.26 },
		{ 613.5, 4.96, -4685.37, 629.61, 6.03, -4675.3, 623.25, 6.03, -4665.12, 607.14, 4.96, -4675.19 },
		{ 629.61, 6.03, -4675.3, 645.69, 6.559, -4665.25, 628.56, 6.559, -4661.8, 623.25, 6.03, -4665.12 },
		{ 645.69, 6.559, -4665.25, 636.5, 6.56, -4652.25, 627.09, 6.56, -4659.72, 628.56, 6.559, -4661.8 },
		{ 636.5, 6.56, -4652.25, 613.94, 5.55, -4626.88, 605.43, 5.55, -4635.36, 627.09, 6.56, -4659.72 },
		{ 613.94, 5.55, -4626.88, 588.68, 3.54, -4604.22, 581.17, 3.54, -4613.6, 605.43, 5.55, -4635.36 },
		{ 588.68, 3.54, -4604.22, 561.01, 1.96, -4584.53, 554.6, 1.96, -4594.7, 581.17, 3.54, -4613.6 },
		{ 561.01, 1.96, -4584.53, 546.16, 1.6, -4576.3, 540.34, 1.6, -4586.8, 554.6, 1.96, -4594.7 },
		{ 546.16, 1.6, -4576.3, 531.32, 1.31, -4568.07, 526.09, 1.31, -4578.9, 540.34, 1.6, -4586.8 },
		{ 531.32, 1.31, -4568.07, 499.97, 0.93, -4555.05, 495.99, 0.93, -4566.39, 526.09, 1.31, -4578.9 },
		{ 499.97, 0.93, -4555.05, 467.36, 0.8, -4545.63, 464.68, 0.8, -4557.35, 495.99, 0.93, -4566.39 },
		{ 467.36, 0.8, -4545.63, 433.9, 0.8, -4539.93, 440, 0.8, -4553.15, 464.68, 0.8, -4557.35 },
		{ 433.9, 0.8, -4539.93, 426, 0.8, -4539.49, 440, 0.8, -4553.15 },
		{ 426, 0.8, -4539.49, 426, 0.8, -4693.15, 440, 0.8, -4682.83, 440, 0.8, -4553.15 },
		{ 426, 0.8, -4693.15, 437.6, 0.8, -4694.62, 440.63, 0.8, -4682.91, 440, 0.8, -4682.83 },
		{ 437.6, 0.8, -4694.62, 472.8, 0.8, -4708.67, 478.67, 0.8, -4698.09, 440.63, 0.8, -4682.91 },
		{ 472.8, 0.8, -4708.67, 503.37, 0.8, -4731.08, 511.69, 0.8, -4722.3, 478.67, 0.8, -4698.09 },
		{ 503.37, 0.8, -4731.08, 515.87, 0.8, -4746.37, 518.47, 0.8, -4730.6, 511.69, 0.8, -4722.3 },
		{ 374, 0.8, -4693.04, 374, 0.8, -4539.44, 360, 0.8, -4553.16, 360, 0.8, -4682.86 },
		{ 374, 0.8, -4539.44, 367.27, 0.8, -4539.8, 360, 0.8, -4553.16 },
		{ 367.27, 0.8, -4539.8, 334.93, 0.8, -4545.12, 337.52, 0.8, -4556.86, 360, 0.8, -4553.16 },
		{ 334.93, 0.8, -4545.12, 303.35, 0.8, -4553.92, 307.19, 0.8, -4565.3, 337.52, 0.8, -4556.86 },
		{ 303.35, 0.8, -4553.92, 272.9, 0.8, -4566.07, 277.96, 0.8, -4576.98, 307.19, 0.8, -4565.3 },
		{ 272.9, 0.8, -4566.07, 258.44, 0.8, -4573.76, 264.07, 0.8, -4584.36, 277.96, 0.8, -4576.98 },
		{ 258.44, 0.8, -4573.76, 243.97, 0.8, -4581.45, 250.18, 0.8, -4591.74, 264.07, 0.8, -4584.36 },
		{ 243.97, 0.8, -4581.45, 216.87, 0.8, -4599.89, 224.16, 0.8, -4609.45, 250.18, 0.8, -4591.74 },
		{ 216.87, 0.8, -4599.89, 191.92, 0.8, -4621.16, 200.2, 0.8, -4629.87, 224.16, 0.8, -4609.45 },
		{ 191.92, 0.8, -4621.16, 169.42, 0.8, -4645, 178.6, 0.8, -4652.76, 200.2, 0.8, -4629.87 },
		{ 169.42, 0.8, -4645, 160.52, 0.8, -4656.76, 177.74, 0.8, -4653.9, 178.6, 0.8, -4652.76 },
		{ 160.52, 0.8, -4656.76, 176.27, 0.27, -4667.39, 182.98, 0.27, -4657.44, 177.74, 0.8, -4653.9 },
		{ 176.27, 0.27, -4667.39, 192.03, -0.5, -4678.01, 198.74, -0.5, -4668.06, 182.98, 0.27, -4657.44 },
		{ 192.03, -0.5, -4678.01, 207.77, -0.73, -4688.64, 214.48, -0.73, -4678.69, 198.74, -0.5, -4668.06 },
		{ 207.77, -0.73, -4688.64, 223.53, -0.44, -4699.25, 230.24, -0.44, -4689.3, 214.48, -0.73, -4678.69 },
		{ 223.53, -0.44, -4699.25, 239.29, 0.39, -4709.88, 246, 0.39, -4699.93, 230.24, -0.44, -4689.3 },
		{ 239.29, 0.39, -4709.88, 255.03, 0.72, -4720.51, 261.74, 0.72, -4710.56, 246, 0.39, -4699.93 },
		{ 255.03, 0.72, -4720.51, 270.79, 0.8, -4731.13, 277.5, 0.8, -4721.18, 261.74, 0.72, -4710.56 },
		{ 270.79, 0.8, -4731.13, 287.42, 0.8, -4742.34, 285.33, 0.8, -4726.46, 277.5, 0.8, -4721.18 },
		{ 287.42, 0.8, -4742.34, 299.53, 0.8, -4728.41, 291.44, 0.8, -4719.43, 285.33, 0.8, -4726.46 },
		{ 299.53, 0.8, -4728.41, 329.51, 0.8, -4707.43, 323.83, 0.8, -4696.75, 291.44, 0.8, -4719.43 },
		{ 329.51, 0.8, -4707.43, 363.67, 0.8, -4694.31, 360, 0.8, -4682.86, 323.83, 0.8, -4696.75 },
		{ 363.67, 0.8, -4694.31, 374, 0.8, -4693.04, 360, 0.8, -4682.86 },
		{ 267.2, 0.8, -4772.13, 250.67, 0.8, -4760.97, 243.96, 0.8, -4770.92, 251.62, 0.8, -4776.1 },
		{ 250.67, 0.8, -4760.97, 234.91, 0.72, -4750.35, 228.2, 0.72, -4760.3, 243.96, 0.8, -4770.92 },
		{ 234.91, 0.72, -4750.35, 219.15, 0.39, -4739.72, 212.44, 0.39, -4749.67, 228.2, 0.72, -4760.3 },
		{ 219.15, 0.39, -4739.72, 203.41, -0.44, -4729.11, 196.7, -0.44, -4739.06, 212.44, 0.39, -4749.67 },
		{ 203.41, -0.44, -4729.11, 187.65, -0.73, -4718.48, 180.94, -0.73, -4728.43, 196.7, -0.44, -4739.06 },
		{ 187.65, -0.73, -4718.48, 171.89, -0.5, -4707.85, 165.18, -0.5, -4717.8, 180.94, -0.73, -4728.43 },
		{ 171.89, -0.5, -4707.85, 156.15, 0.27, -4697.23, 149.44, 0.27, -4707.18, 165.18, -0.5, -4717.8 },
		{ 156.15, 0.27, -4697.23, 140.55, 0.8, -4686.71, 144.45, 0.8, -4703.82, 149.44, 0.27, -4707.18 },
		{ 140.55, 0.8, -4686.71, 130.16, 0.8, -4704.47, 140.9, 0.8, -4709.87, 144.45, 0.8, -4703.82 },
		{ 130.16, 0.8, -4704.47, 115.06, 0.8, -4740.03, 126.41, 0.8, -4744.01, 140.9, 0.8, -4709.87 },
		{ 115.06, 0.8, -4740.03, 104.64, 0.8, -4777.21, 116.4, 0.8, -4779.71, 126.41, 0.8, -4744.01 },
		{ 104.64, 0.8, -4777.21, 99.04, 0.8, -4815.43, 111.02, 0.8, -4816.41, 116.4, 0.8, -4779.71 },
		{ 99.04, 0.8, -4815.43, 98.7, 0.8, -4834.74, 110.7, 0.8, -4834.95, 111.02, 0.8, -4816.41 },
		{ 98.7, 0.8, -4834.74, 98.36, 0.8, -4854.04, 110.37, 0.8, -4853.48, 110.7, 0.8, -4834.95 },
		{ 98.36, 0.8, -4854.04, 102.62, 0.8, -4892.43, 114.46, 0.8, -4890.34, 110.37, 0.8, -4853.48 },
		{ 102.62, 0.8, -4892.43, 111.76, 0.8, -4929.97, 123.24, 0.8, -4926.38, 114.46, 0.8, -4890.34 },
		{ 111.76, 0.8, -4929.97, 125.59, 0.8, -4966.02, 136.52, 0.8, -4961, 123.24, 0.8, -4926.38 },
		{ 125.59, 0.8, -4966.02, 135.36, 0.794, -4984.14, 139.85, 0.794, -4967.18, 136.52, 0.8, -4961 },
		{ 135.36, 0.794, -4984.14, 151.31, 0.27, -4974.18, 144.95, 0.27, -4964, 139.85, 0.794, -4967.18 },
		{ 151.31, 0.27, -4974.18, 167.42, -0.45, -4964.11, 161.06, -0.45, -4953.93, 144.95, 0.27, -4964 },
		{ 167.42, -0.45, -4964.11, 183.53, -0.64, -4954.04, 177.17, -0.64, -4943.86, 161.06, -0.45, -4953.93 },
		{ 183.53, -0.64, -4954.04, 199.65, -0.29, -4943.96, 193.3, -0.29, -4933.79, 177.17, -0.64, -4943.86 },
		{ 199.65, -0.29, -4943.96, 215.76, 0.46, -4933.9, 209.4, 0.46, -4923.73, 193.3, -0.29, -4933.79 },
		{ 215.76, 0.46, -4933.9, 231.87, 0.7, -4923.84, 225.51, 0.7, -4913.66, 209.4, 0.46, -4923.73 },
		{ 231.87, 0.7, -4923.84, 247.98, 0.8, -4913.77, 241.62, 0.8, -4903.59, 225.51, 0.7, -4913.66 },
		{ 247.98, 0.8, -4913.77, 264.91, 0.8, -4903.19, 249.48, 0.8, -4898.68, 241.62, 0.8, -4903.59 },
		{ 264.91, 0.8, -4903.19, 257.88, 0.8, -4888.38, 246.45, 0.8, -4892.27, 249.48, 0.8, -4898.68 },
		{ 257.88, 0.8, -4888.38, 250.58, 0.8, -4854.66, 238.56, 0.8, -4855.84, 246.45, 0.8, -4892.27 },
		{ 250.58, 0.8, -4854.66, 251.18, 0.8, -4820.15, 239.21, 0.8, -4818.55, 238.56, 0.8, -4855.84 },
		{ 251.18, 0.8, -4820.15, 259.65, 0.8, -4786.69, 248.36, 0.8, -4782.4, 239.21, 0.8, -4818.55 },
		{ 259.65, 0.8, -4786.69, 267.2, 0.8, -4772.13, 251.62, 0.8, -4776.1, 248.36, 0.8, -4782.4 },
		{ 284.13, 0.8, -4933.63, 267.06, 0.8, -4944.29, 273.42, 0.8, -4954.47, 281.53, 0.8, -4949.4 },
		{ 267.06, 0.8, -4944.29, 250.95, 0.7, -4954.36, 257.31, 0.7, -4964.54, 273.42, 0.8, -4954.47 },
		{ 250.95, 0.7, -4954.36, 234.84, 0.46, -4964.44, 241.2, 0.46, -4974.61, 257.31, 0.7, -4964.54 },
		{ 234.84, 0.46, -4964.44, 218.73, -0.29, -4974.5, 225.08, -0.29, -4984.67, 241.2, 0.46, -4974.61 },
		{ 218.73, -0.29, -4974.5, 202.61, -0.64, -4984.56, 208.97, -0.64, -4994.74, 225.08, -0.29, -4984.67 },
		{ 202.61, -0.64, -4984.56, 186.5, -0.45, -4994.63, 192.86, -0.45, -5004.81, 208.97, -0.64, -4994.74 },
		{ 186.5, -0.45, -4994.63, 170.39, 0.27, -5004.7, 176.75, 0.27, -5014.88, 192.86, -0.45, -5004.81 },
		{ 170.39, 0.27, -5004.7, 154.31, 0.799, -5014.75, 171.44, 0.799, -5018.2, 176.75, 0.27, -5014.88 },
		{ 154.31, 0.799, -5014.75, 163.5, 0.8, -5027.75, 172.91, 0.8, -5020.28, 171.44, 0.799, -5018.2 },
		{ 163.5, 0.8, -5027.75, 186.06, 0.8, -5053.12, 194.57, 0.8, -5044.64, 172.91, 0.8, -5020.28 },
		{ 186.06, 0.8, -5053.12, 211.32, 0.8, -5075.78, 218.83, 0.8, -5066.4, 194.57, 0.8, -5044.64 },
		{ 211.32, 0.8, -5075.78, 238.99, 0.8, -5095.47, 245.4, 0.8, -5085.3, 218.83, 0.8, -5066.4 },
		{ 238.99, 0.8, -5095.47, 253.84, 0.8, -5103.7, 259.66, 0.8, -5093.2, 245.4, 0.8, -5085.3 },
		{ 253.84, 0.8, -5103.7, 268.68, 0.8, -5111.93, 273.91, 0.8, -5101.1, 259.66, 0.8, -5093.2 },
		{ 268.68, 0.8, -5111.93, 300.03, 0.8, -5124.95, 304.01, 0.8, -5113.61, 273.91, 0.8, -5101.1 },
		{ 300.03, 0.8, -5124.95, 332.64, 0.8, -5134.37, 335.32, 0.8, -5122.65, 304.01, 0.8, -5113.61 },
		{ 332.64, 0.8, -5134.37, 366.1, 0.8, -5140.07, 360, 0.8, -5126.85, 335.32, 0.8, -5122.65 },
		{ 366.1, 0.8, -5140.07, 374, 0.8, -5140.51, 360, 0.8, -5126.85 },
		{ 374, 0.8, -5140.51, 374, 0.8, -4986.85, 360, 0.8, -4997.17, 360, 0.8, -5126.85 },
		{ 374, 0.8, -4986.85, 362.4, 0.8, -4985.38, 359.37, 0.8, -4997.09, 360, 0.8, -4997.17 },
		{ 362.4, 0.8, -4985.38, 327.2, 0.8, -4971.33, 321.33, 0.8, -4981.91, 359.37, 0.8, -4997.09 },
		{ 327.2, 0.8, -4971.33, 296.63, 0.8, -4948.92, 288.31, 0.8, -4957.7, 321.33, 0.8, -4981.91 },
		{ 296.63, 0.8, -4948.92, 284.13, 0.8, -4933.63, 281.53, 0.8, -4949.4, 288.31, 0.8, -4957.7 },
		{ 426, 0.8, -5176.62, 426, 0.8, -5320.98, 440, 0.8, -5307.98, 440, 0.8, -5187.65 },
		{ 426, 0.8, -5320.98, 431.06, 0.8, -5320.98, 440, 0.8, -5307.98 },
		{ 431.06, 0.8, -5320.98, 468.9, 0.8, -5317.03, 467.19, 0.8, -5305.15, 440, 0.8, -5307.98 },
		{ 468.9, 0.8, -5317.03, 506.52, 0.84, -5310.07, 503.87, 0.84, -5298.36, 467.19, 0.8, -5305.15 },
		{ 506.52, 0.84, -5310.07, 543.46, 0.96, -5300.14, 539.89, 0.96, -5288.68, 503.87, 0.84, -5298.36 },
		{ 543.46, 0.96, -5300.14, 579.51, 1.21, -5287.32, 575.04, 1.21, -5276.18, 539.89, 0.96, -5288.68 },
		{ 579.51, 1.21, -5287.32, 614.41, 1.62, -5271.67, 609.06, 1.62, -5260.91, 575.04, 1.21, -5276.18 },
		{ 614.41, 1.62, -5271.67, 647.97, 2.26, -5253.31, 641.8, 2.26, -5243.01, 609.06, 1.62, -5260.91 },
		{ 647.97, 2.26, -5253.31, 679.97, 3.15, -5232.34, 673, 3.15, -5222.56, 641.8, 2.26, -5243.01 },
		{ 679.97, 3.15, -5232.34, 710.21, 4.3, -5208.89, 702.48, 4.3, -5199.7, 673, 3.15, -5222.56 },
		{ 710.21, 4.3, -5208.89, 738.49, 6.55, -5183.14, 730.05, 6.55, -5174.59, 702.48, 4.3, -5199.7 },
		{ 738.49, 6.55, -5183.14, 764.63, 8.77, -5155.2, 755.55, 8.77, -5147.35, 730.05, 6.55, -5174.59 },
		{ 764.63, 8.77, -5155.2, 788.48, 9.88, -5125.3, 771.8, 9.88, -5126.97, 755.55, 8.77, -5147.35 },
		{ 788.48, 9.88, -5125.3, 789.2, 9.88, -5124.23, 771.8, 9.88, -5126.97 },
		{ 789.2, 9.88, -5124.23, 779.25, 9.88, -5117.52, 771.8, 9.88, -5126.97 },
		{ 779.25, 9.88, -5117.52, 766.9, 9.96, -5109.19, 760.19, 9.96, -5119.14, 771.8, 9.88, -5126.97 },
		{ 766.9, 9.96, -5109.19, 754.55, 9.86, -5100.86, 747.84, 9.86, -5110.81, 760.19, 9.96, -5119.14 },
		{ 754.55, 9.86, -5100.86, 742.19, 9.7, -5092.52, 735.48, 9.7, -5102.47, 747.84, 9.86, -5110.81 },
		{ 742.19, 9.7, -5092.52, 729.85, 9.48, -5084.19, 723.14, 9.48, -5094.14, 735.48, 9.7, -5102.47 },
		{ 729.85, 9.48, -5084.19, 717.4, 9.2, -5075.8, 710.69, 9.2, -5085.75, 723.14, 9.48, -5094.14 },
		{ 717.4, 9.2, -5075.8, 704.97, 8.86, -5067.41, 698.26, 8.86, -5077.36, 710.69, 9.2, -5085.75 },
		{ 704.97, 8.86, -5067.41, 692.55, 8.26, -5059.02, 685.84, 8.26, -5068.97, 698.26, 8.86, -5077.36 },
		{ 692.55, 8.26, -5059.02, 680.11, 7.42, -5050.65, 673.4, 7.42, -5060.6, 685.84, 8.26, -5068.97 },
		{ 680.11, 7.42, -5050.65, 669.36, 7.057, -5043.4, 672.08, 7.057, -5059.7, 673.4, 7.42, -5060.6 },
		{ 669.36, 7.057, -5043.4, 658.1, 7, -5058.28, 667.28, 7, -5066.04, 672.08, 7.057, -5059.7 },
		{ 658.1, 7, -5058.28, 632.92, 6.03, -5084.96, 641.2, 6.03, -5093.67, 667.28, 7, -5066.04 },
		{ 632.92, 6.03, -5084.96, 604.99, 4.08, -5108.77, 612.28, 4.08, -5118.33, 641.2, 6.03, -5093.67 },
		{ 604.99, 4.08, -5108.77, 574.65, 2.12, -5129.41, 580.86, 2.12, -5139.7, 612.28, 4.08, -5118.33 },
		{ 574.65, 2.12, -5129.41, 558.46, 1.62, -5138.02, 564.09, 1.62, -5148.62, 580.86, 2.12, -5139.7 },
		{ 558.46, 1.62, -5138.02, 542.26, 1.35, -5146.63, 547.32, 1.35, -5157.54, 564.09, 1.62, -5148.62 },
		{ 542.26, 1.35, -5146.63, 508.19, 0.93, -5160.24, 512.03, 0.93, -5171.62, 547.32, 1.35, -5157.54 },
		{ 508.19, 0.93, -5160.24, 472.85, 0.8, -5170.08, 475.44, 0.8, -5181.82, 512.03, 0.93, -5171.62 },
		{ 472.85, 0.8, -5170.08, 436.63, 0.8, -5176.04, 440, 0.8, -5187.65, 475.44, 0.8, -5181.82 },
		{ 436.63, 0.8, -5176.04, 426, 0.8, -5176.62, 440, 0.8, -5187.65 },
		{ 689.36, 7.053, -5013.46, 700.23, 7.42, -5020.79, 706.94, 7.42, -5010.84, 705.4, 7.053, -5009.81 },
		{ 700.23, 7.42, -5020.79, 712.67, 8.26, -5029.18, 719.38, 8.26, -5019.23, 706.94, 7.42, -5010.84 },
		{ 712.67, 8.26, -5029.18, 725.11, 8.86, -5037.57, 731.82, 8.86, -5027.62, 719.38, 8.26, -5019.23 },
		{ 725.11, 8.86, -5037.57, 737.54, 9.2, -5045.96, 744.25, 9.2, -5036.01, 731.82, 8.86, -5027.62 },
		{ 737.54, 9.2, -5045.96, 749.98, 9.48, -5054.35, 756.69, 9.48, -5044.4, 744.25, 9.2, -5036.01 },
		{ 749.98, 9.48, -5054.35, 762.33, 9.7, -5062.68, 769.04, 9.7, -5052.73, 756.69, 9.48, -5044.4 },
		{ 762.33, 9.7, -5062.68, 774.69, 9.86, -5071.02, 781.4, 9.86, -5061.07, 769.04, 9.7, -5052.73 },
		{ 774.69, 9.86, -5071.02, 787.04, 9.96, -5079.35, 793.75, 9.96, -5069.4, 781.4, 9.86, -5061.07 },
		{ 787.04, 9.96, -5079.35, 799.39, 9.88, -5087.68, 805.39, 9.88, -5077.25, 793.75, 9.96, -5069.4 },
		{ 799.39, 9.88, -5087.68, 809.34, 9.88, -5094.39, 805.39, 9.88, -5077.25 },
		{ 809.34, 9.88, -5094.39, 810.07, 9.88, -5093.31, 805.39, 9.88, -5077.25 },
		{ 810.07, 9.88, -5093.31, 827.5, 10.91, -5062.6, 816.85, 10.91, -5057.06, 805.39, 9.88, -5077.25 },
		{ 827.5, 10.91, -5062.6, 842.68, 12.96, -5030.67, 831.65, 12.96, -5025.92, 816.85, 10.91, -5057.06 },
		{ 842.68, 12.96, -5030.67, 855.46, 14.76, -4997.73, 844.11, 14.76, -4993.8, 831.65, 12.96, -5025.92 },
		{ 855.46, 14.76, -4997.73, 865.79, 15.64, -4963.93, 854.19, 15.64, -4960.84, 844.11, 14.76, -4993.8 },
		{ 865.79, 15.64, -4963.93, 873.62, 16.22, -4929.46, 861.82, 16.22, -4927.23, 854.19, 15.64, -4960.84 },
		{ 873.62, 16.22, -4929.46, 878.9, 16.48, -4894.52, 866.97, 16.48, -4893.17, 861.82, 16.22, -4927.23 },
		{ 878.9, 16.48, -4894.52, 881.6, 16.33, -4859.31, 869.6, 16.33, -4858.85, 866.97, 16.48, -4893.17 },
		{ 881.6, 16.33, -4859.31, 881.6, 16.33, -4840, 869.6, 16.33, -4840, 869.6, 16.33, -4858.85 },
		{ 881.6, 16.33, -4840, 881.6, 16.33, -4820.72, 869.6, 16.33, -4821.2, 869.6, 16.33, -4840 },
		{ 881.6, 16.33, -4820.72, 878.53, 15.6, -4782.41, 866.61, 15.6, -4783.85, 869.6, 16.33, -4821.2 },
		{ 878.53, 15.6, -4782.41, 872.42, 14.8, -4744.47, 860.65, 14.8, -4746.85, 866.61, 15.6, -4783.85 },
		{ 872.42, 14.8, -4744.47, 863.32, 13.78, -4707.15, 851.78, 13.78, -4710.46, 860.65, 14.8, -4746.85 },
		{ 863.32, 13.78, -4707.15, 851.26, 12.25, -4670.67, 840.01, 12.25, -4674.89, 851.78, 13.78, -4710.46 },
		{ 851.26, 12.25, -4670.67, 836.33, 10.02, -4635.25, 825.46, 10.02, -4640.35, 840.01, 12.25, -4674.89 },
		{ 836.33, 10.02, -4635.25, 818.63, 8.9, -4601.15, 813.38, 8.9, -4617.07, 825.46, 10.02, -4640.35 },
		{ 818.63, 8.9, -4601.15, 817.96, 8.9, -4600.06, 813.38, 8.9, -4617.07 },
		{ 817.96, 8.9, -4600.06, 807.78, 8.9, -4606.43, 813.38, 8.9, -4617.07 },
		{ 807.78, 8.9, -4606.43, 795.13, 9.03, -4614.32, 801.49, 9.03, -4624.5, 813.38, 8.9, -4617.07 },
		{ 795.13, 9.03, -4614.32, 782.51, 8.96, -4622.2, 788.87, 8.96, -4632.38, 801.49, 9.03, -4624.5 },
		{ 782.51, 8.96, -4622.2, 769.87, 8.84, -4630.1, 776.23, 8.84, -4640.28, 788.87, 8.96, -4632.38 },
		{ 769.87, 8.84, -4630.1, 757.24, 8.67, -4637.99, 763.6, 8.67, -4648.17, 776.23, 8.84, -4640.28 },
		{ 757.24, 8.67, -4637.99, 744.52, 8.44, -4645.94, 750.88, 8.44, -4656.12, 763.6, 8.67, -4648.17 },
		{ 744.52, 8.44, -4645.94, 731.8, 8.19, -4653.9, 738.15, 8.19, -4664.07, 750.88, 8.44, -4656.12 },
		{ 731.8, 8.19, -4653.9, 719.08, 7.79, -4661.84, 725.43, 7.79, -4672.01, 738.15, 8.19, -4664.07 },
		{ 719.08, 7.79, -4661.84, 706.36, 6.98, -4669.78, 712.72, 6.98, -4679.96, 725.43, 7.79, -4672.01 },
		{ 706.36, 6.98, -4669.78, 695.23, 6.613, -4676.74, 711.13, 6.613, -4680.95, 712.72, 6.98, -4679.96 },
		{ 695.23, 6.613, -4676.74, 707.19, 6.56, -4698.94, 718.12, 6.56, -4693.92, 711.13, 6.613, -4680.95 },
		{ 707.19, 6.56, -4698.94, 722.68, 7.71, -4739.29, 734.16, 7.71, -4735.7, 718.12, 6.56, -4693.92 },
		{ 722.68, 7.71, -4739.29, 732.9, 10, -4781.31, 744.74, 10, -4779.22, 734.16, 7.71, -4735.7 },
		{ 732.9, 10, -4781.31, 737.68, 11.22, -4824.28, 749.69, 11.22, -4823.72, 744.74, 10, -4779.22 },
		{ 737.68, 11.22, -4824.28, 737.3, 11.26, -4845.9, 749.3, 11.26, -4846.11, 749.69, 11.22, -4823.72 },
		{ 737.3, 11.26, -4845.9, 736.92, 11.31, -4867.51, 748.9, 11.31, -4868.49, 749.3, 11.26, -4846.11 },
		{ 736.92, 11.31, -4867.51, 730.64, 10.3, -4910.29, 742.4, 10.3, -4912.79, 748.9, 11.31, -4868.49 },
		{ 730.64, 10.3, -4910.29, 718.98, 8.15, -4951.91, 730.33, 8.15, -4955.89, 742.4, 10.3, -4912.79 },
		{ 718.98, 8.15, -4951.91, 702.08, 7, -4991.71, 712.82, 7, -4997.11, 730.33, 8.15, -4955.89 },
		{ 702.08, 7, -4991.71, 689.36, 7.053, -5013.46, 705.4, 7.053, -5009.81, 712.82, 7, -4997.11 },
		{ 676.26, 6.616, -4646.14, 687.28, 6.98, -4639.26, 680.92, 6.98, -4629.08, 679.52, 6.616, -4629.95 },
		{ 687.28, 6.98, -4639.26, 700, 7.79, -4631.3, 693.65, 7.79, -4621.13, 680.92, 6.98, -4629.08 },
		{ 700, 7.79, -4631.3, 712.72, 8.19, -4623.36, 706.37, 8.19, -4613.19, 693.65, 7.79, -4621.13 },
		{ 712.72, 8.19, -4623.36, 725.44, 8.44, -4615.42, 719.08, 8.44, -4605.24, 706.37, 8.19, -4613.19 },
		{ 725.44, 8.44, -4615.42, 738.16, 8.67, -4607.46, 731.8, 8.67, -4597.29, 719.08, 8.44, -4605.24 },
		{ 738.16, 8.67, -4607.46, 750.79, 8.84, -4599.58, 744.43, 8.84, -4589.4, 731.8, 8.67, -4597.29 },
		{ 750.79, 8.84, -4599.58, 763.43, 8.96, -4591.68, 757.07, 8.96, -4581.5, 744.43, 8.84, -4589.4 },
		{ 763.43, 8.96, -4591.68, 776.07, 9.03, -4583.78, 769.71, 9.03, -4573.6, 757.07, 8.96, -4581.5 },
		{ 776.07, 9.03, -4583.78, 788.7, 8.9, -4575.89, 781.6, 8.9, -4566.18, 769.71, 9.03, -4573.6 },
		{ 788.7, 8.9, -4575.89, 798.88, 8.9, -4569.54, 781.6, 8.9, -4566.18 },
		{ 798.88, 8.9, -4569.54, 798.19, 8.9, -4568.43, 781.6, 8.9, -4566.18 },
		{ 798.19, 8.9, -4568.43, 776.53, 7.84, -4539.1, 767.14, 7.84, -4546.6, 781.6, 8.9, -4566.18 },
		{ 776.53, 7.84, -4539.1, 752.7, 5.72, -4511.5, 743.91, 5.72, -4519.68, 767.14, 7.84, -4546.6 },
		{ 752.7, 5.72, -4511.5, 726.84, 4.19, -4485.78, 718.7, 4.19, -4494.6, 743.91, 5.72, -4519.68 },
		{ 726.84, 4.19, -4485.78, 699.14, 3.19, -4462.06, 691.68, 3.19, -4471.48, 718.7, 4.19, -4494.6 },
		{ 699.14, 3.19, -4462.06, 669.7, 2.39, -4440.53, 662.99, 2.39, -4450.49, 691.68, 3.19, -4471.48 },
		{ 669.7, 2.39, -4440.53, 638.72, 1.78, -4421.29, 632.78, 1.78, -4431.72, 662.99, 2.39, -4450.49 },
		{ 638.72, 1.78, -4421.29, 606.37, 1.35, -4404.44, 601.22, 1.35, -4415.29, 632.78, 1.78, -4431.72 },
		{ 606.37, 1.35, -4404.44, 572.86, 1.07, -4390.07, 568.55, 1.07, -4401.28, 601.22, 1.35, -4415.29 },
		{ 572.86, 1.07, -4390.07, 538.33, 0.9, -4378.3, 534.89, 0.9, -4389.8, 568.55, 1.07, -4401.28 },
		{ 538.33, 0.9, -4378.3, 503.03, 0.82, -4369.16, 500.46, 0.82, -4380.89, 534.89, 0.9, -4389.8 },
		{ 503.03, 0.82, -4369.16, 467.13, 0.8, -4362.72, 465.46, 0.8, -4374.61, 500.46, 0.82, -4380.89 },
		{ 467.13, 0.8, -4362.72, 431.08, 0.8, -4359.02, 440, 0.8, -4372, 465.46, 0.8, -4374.61 },
		{ 431.08, 0.8, -4359.02, 426, 0.8, -4359.02, 440, 0.8, -4372 },
		{ 426, 0.8, -4359.02, 426, 0.8, -4503.43, 440, 0.8, -4492.28, 440, 0.8, -4372 },
		{ 426, 0.8, -4503.43, 437.94, 0.8, -4504.11, 440, 0.8, -4492.28 },
		{ 437.94, 0.8, -4504.11, 475.4, 0.8, -4510.49, 478.08, 0.8, -4498.77, 440, 0.8, -4492.28 },
		{ 475.4, 0.8, -4510.49, 511.91, 0.93, -4521.03, 515.89, 0.93, -4509.69, 478.08, 0.8, -4498.77 },
		{ 511.91, 0.93, -4521.03, 547, 1.31, -4535.61, 552.23, 1.31, -4524.78, 515.89, 0.93, -4509.69 },
		{ 547, 1.31, -4535.61, 563.62, 1.6, -4544.82, 569.44, 1.6, -4534.32, 552.23, 1.31, -4524.78 },
		{ 563.62, 1.6, -4544.82, 580.23, 1.96, -4554.03, 586.64, 1.96, -4543.86, 569.44, 1.6, -4534.32 },
		{ 580.23, 1.96, -4554.03, 611.2, 3.54, -4576.06, 618.71, 3.54, -4566.68, 586.64, 1.96, -4543.86 },
		{ 611.2, 3.54, -4576.06, 639.5, 5.55, -4601.44, 648.01, 5.55, -4592.96, 618.71, 3.54, -4566.68 },
		{ 639.5, 5.55, -4601.44, 664.74, 6.56, -4629.83, 674.15, 6.56, -4622.36, 648.01, 5.55, -4592.96 },
		{ 664.74, 6.56, -4629.83, 676.26, 6.616, -4646.14, 679.52, 6.616, -4629.95, 674.15, 6.56, -4622.36 },
		{ 374, 0.8, -4503.38, 374, 0.8, -4359.02, 360, 0.8, -4372.02, 360, 0.8, -4492.35 },
		{ 374, 0.8, -4359.02, 368.94, 0.8, -4359.02, 360, 0.8, -4372.02 },
		{ 368.94, 0.8, -4359.02, 331.1, 0.8, -4362.97, 332.81, 0.8, -4374.85, 360, 0.8, -4372.02 },
		{ 331.1, 0.8, -4362.97, 293.48, 0.77, -4369.93, 296.13, 0.77, -4381.64, 332.81, 0.8, -4374.85 },
		{ 293.48, 0.77, -4369.93, 256.54, 0.65, -4379.86, 260.11, 0.65, -4391.32, 296.13, 0.77, -4381.64 },
		{ 256.54, 0.65, -4379.86, 220.49, 0.42, -4392.68, 224.96, 0.42, -4403.82, 260.11, 0.65, -4391.32 },
		{ 220.49, 0.42, -4392.68, 185.59, 0.05, -4408.33, 190.94, 0.05, -4419.09, 224.96, 0.42, -4403.82 },
		{ 185.59, 0.05, -4408.33, 152.03, -0.5, -4426.69, 158.2, -0.5, -4436.99, 190.94, 0.05, -4419.09 },
		{ 152.03, -0.5, -4426.69, 120.03, -1.24, -4447.66, 127, -1.24, -4457.44, 158.2, -0.5, -4436.99 },
		{ 120.03, -1.24, -4447.66, 89.79, -2.15, -4471.11, 97.52, -2.15, -4480.3, 127, -1.24, -4457.44 },
		{ 89.79, -2.15, -4471.11, 61.51, -3.19, -4496.86, 69.95, -3.19, -4505.41, 97.52, -2.15, -4480.3 },
		{ 61.51, -3.19, -4496.86, 35.37, -4.83, -4524.8, 44.45, -4.83, -4532.65, 69.95, -3.19, -4505.41 },
		{ 35.37, -4.83, -4524.8, 11.52, -5.94, -4554.7, 28.2, -5.94, -4553.03, 44.45, -4.83, -4532.65 },
		{ 11.52, -5.94, -4554.7, 10.8, -5.94, -4555.77, 28.2, -5.94, -4553.03 },
		{ 10.8, -5.94, -4555.77, 20.75, -5.94, -4562.48, 28.2, -5.94, -4553.03 },
		{ 20.75, -5.94, -4562.48, 33.1, -6.03, -4570.81, 39.81, -6.03, -4560.86, 28.2, -5.94, -4553.03 },
		{ 33.1, -6.03, -4570.81, 45.45, -5.7, -4579.14, 52.16, -5.7, -4569.19, 39.81, -6.03, -4560.86 },
		{ 45.45, -5.7, -4579.14, 57.81, -4.95, -4587.48, 64.52, -4.95, -4577.53, 52.16, -5.7, -4569.19 },
		{ 57.81, -4.95, -4587.48, 70.15, -3.83, -4595.81, 76.86, -3.83, -4585.86, 64.52, -4.95, -4577.53 },
		{ 70.15, -3.83, -4595.81, 82.6, -2.71, -4604.2, 89.31, -2.71, -4594.25, 76.86, -3.83, -4585.86 },
		{ 82.6, -2.71, -4604.2, 95.03, -1.58, -4612.59, 101.74, -1.58, -4602.64, 89.31, -2.71, -4594.25 },
		{ 95.03, -1.58, -4612.59, 107.45, -0.46, -4620.98, 114.16, -0.46, -4611.03, 101.74, -1.58, -4602.64 },
		{ 107.45, -0.46, -4620.98, 119.89, 0.38, -4629.36, 126.6, 0.38, -4619.41, 114.16, -0.46, -4611.03 },
		{ 119.89, 0.38, -4629.36, 130.63, 0.743, -4636.6, 127.92, 0.743, -4620.3, 126.6, 0.38, -4619.41 },
		{ 130.63, 0.743, -4636.6, 141.9, 0.8, -4621.72, 132.72, 0.8, -4613.96, 127.92, 0.743, -4620.3 },
		{ 141.9, 0.8, -4621.72, 167.08, 0.8, -4595.04, 158.8, 0.8, -4586.33, 132.72, 0.8, -4613.96 },
		{ 167.08, 0.8, -4595.04, 195.01, 0.8, -4571.23, 187.72, 0.8, -4561.67, 158.8, 0.8, -4586.33 },
		{ 195.01, 0.8, -4571.23, 225.35, 0.8, -4550.59, 219.14, 0.8, -4540.3, 187.72, 0.8, -4561.67 },
		{ 225.35, 0.8, -4550.59, 241.54, 0.8, -4541.98, 235.91, 0.8, -4531.38, 219.14, 0.8, -4540.3 },
		{ 241.54, 0.8, -4541.98, 257.74, 0.8, -4533.37, 252.68, 0.8, -4522.46, 235.91, 0.8, -4531.38 },
		{ 257.74, 0.8, -4533.37, 291.81, 0.8, -4519.76, 287.97, 0.8, -4508.38, 252.68, 0.8, -4522.46 },
		{ 291.81, 0.8, -4519.76, 327.15, 0.8, -4509.92, 324.56, 0.8, -4498.18, 287.97, 0.8, -4508.38 },
		{ 327.15, 0.8, -4509.92, 363.37, 0.8, -4503.96, 360, 0.8, -4492.35, 324.56, 0.8, -4498.18 },
		{ 363.37, 0.8, -4503.96, 374, 0.8, -4503.38, 360, 0.8, -4492.35 },
		{ 110.64, 0.8, -4666.54, 99.77, 0.38, -4659.2, 93.06, 0.38, -4669.15, 94.6, 0.8, -4670.2 },
		{ 99.77, 0.38, -4659.2, 87.33, -0.46, -4650.82, 80.62, -0.46, -4660.77, 93.06, 0.38, -4669.15 },
		{ 87.33, -0.46, -4650.82, 74.89, -1.58, -4642.43, 68.18, -1.58, -4652.38, 80.62, -0.46, -4660.77 },
		{ 74.89, -1.58, -4642.43, 62.46, -2.71, -4634.04, 55.75, -2.71, -4643.99, 68.18, -1.58, -4652.38 },
		{ 62.46, -2.71, -4634.04, 50.02, -3.83, -4625.65, 43.31, -3.83, -4635.6, 55.75, -2.71, -4643.99 },
		{ 50.02, -3.83, -4625.65, 37.67, -4.95, -4617.32, 30.96, -4.95, -4627.27, 43.31, -3.83, -4635.6 },
		{ 37.67, -4.95, -4617.32, 25.31, -5.7, -4608.98, 18.6, -5.7, -4618.93, 30.96, -4.95, -4627.27 },
		{ 25.31, -5.7, -4608.98, 12.96, -6.03, -4600.65, 6.25, -6.03, -4610.6, 18.6, -5.7, -4618.93 },
		{ 12.96, -6.03, -4600.65, 0.61, -5.94, -4592.32, -5.39, -5.94, -4602.75, 6.25, -6.03, -4610.6 },
		{ 0.61, -5.94, -4592.32, -9.34, -5.94, -4585.61, -5.39, -5.94, -4602.75 },
		{ -9.34, -5.94, -4585.61, -10.07, -5.94, -4586.69, -5.39, -5.94, -4602.75 },
		{ -10.07, -5.94, -4586.69, -27.5, -6.97, -4617.4, -16.85, -6.97, -4622.94, -5.39, -5.94, -4602.75 },
		{ -27.5, -6.97, -4617.4, -42.68, -7.51, -4649.33, -31.65, -7.51, -4654.08, -16.85, -6.97, -4622.94 },
		{ -42.68, -7.51, -4649.33, -55.46, -7.65, -4682.27, -44.11, -7.65, -4686.2, -31.65, -7.51, -4654.08 },
		{ -55.46, -7.65, -4682.27, -65.79, -7.81, -4716.07, -54.19, -7.81, -4719.16, -44.11, -7.65, -4686.2 },
		{ -65.79, -7.81, -4716.07, -73.62, -7.03, -4750.54, -61.82, -7.03, -4752.77, -54.19, -7.81, -4719.16 },
		{ -73.62, -7.03, -4750.54, -78.9, -5.23, -4785.48, -66.97, -5.23, -4786.83, -61.82, -7.03, -4752.77 },
		{ -78.9, -5.23, -4785.48, -81.6, -4.2, -4820.69, -69.6, -4.2, -4821.15, -66.97, -5.23, -4786.83 },
		{ -81.6, -4.2, -4820.69, -81.6, -4.2, -4840, -69.6, -4.2, -4840, -69.6, -4.2, -4821.15 },
		{ -81.6, -4.2, -4840, -81.6, -4.2, -4859.28, -69.6, -4.2, -4858.8, -69.6, -4.2, -4840 },
		{ -81.6, -4.2, -4859.28, -78.53, -5.32, -4897.59, -66.61, -5.32, -4896.15, -69.6, -4.2, -4858.8 },
		{ -78.53, -5.32, -4897.59, -72.42, -6.35, -4935.53, -60.65, -6.35, -4933.15, -66.61, -5.32, -4896.15 },
		{ -72.42, -6.35, -4935.53, -63.32, -6.28, -4972.85, -51.78, -6.28, -4969.54, -60.65, -6.35, -4933.15 },
		{ -63.32, -6.28, -4972.85, -51.26, -5.81, -5009.33, -40.01, -5.81, -5005.11, -51.78, -6.28, -4969.54 },
		{ -51.26, -5.81, -5009.33, -36.33, -5.06, -5044.75, -25.46, -5.06, -5039.65, -40.01, -5.81, -5005.11 },
		{ -36.33, -5.06, -5044.75, -18.63, -3.94, -5078.85, -13.38, -3.94, -5062.93, -25.46, -5.06, -5039.65 },
		{ -18.63, -3.94, -5078.85, -17.96, -3.94, -5079.94, -13.38, -3.94, -5062.93 },
		{ -17.96, -3.94, -5079.94, -7.78, -3.94, -5073.57, -13.38, -3.94, -5062.93 },
		{ -7.78, -3.94, -5073.57, 4.87, -4.36, -5065.68, -1.49, -4.36, -5055.5, -13.38, -3.94, -5062.93 },
		{ 4.87, -4.36, -5065.68, 17.49, -4.57, -5057.8, 11.13, -4.57, -5047.62, -1.49, -4.36, -5055.5 },
		{ 17.49, -4.57, -5057.8, 30.13, -4.37, -5049.9, 23.77, -4.37, -5039.72, 11.13, -4.57, -5047.62 },
		{ 30.13, -4.37, -5049.9, 42.76, -3.75, -5042.01, 36.4, -3.75, -5031.83, 23.77, -4.37, -5039.72 },
		{ 42.76, -3.75, -5042.01, 55.48, -2.71, -5034.06, 49.12, -2.71, -5023.88, 36.4, -3.75, -5031.83 },
		{ 55.48, -2.71, -5034.06, 68.2, -1.58, -5026.1, 61.85, -1.58, -5015.93, 49.12, -2.71, -5023.88 },
		{ 68.2, -1.58, -5026.1, 80.92, -0.46, -5018.16, 74.57, -0.46, -5007.99, 61.85, -1.58, -5015.93 },
		{ 80.92, -0.46, -5018.16, 93.64, 0.38, -5010.22, 87.28, 0.38, -5000.04, 74.57, -0.46, -5007.99 },
		{ 93.64, 0.38, -5010.22, 104.77, 0.747, -5003.26, 88.87, 0.747, -4999.05, 87.28, 0.38, -5000.04 },
		{ 104.77, 0.747, -5003.26, 92.81, 0.8, -4981.06, 81.88, 0.8, -4986.08, 88.87, 0.747, -4999.05 },
		{ 92.81, 0.8, -4981.06, 77.32, 0.8, -4940.71, 65.84, 0.8, -4944.3, 81.88, 0.8, -4986.08 },
		{ 77.32, 0.8, -4940.71, 67.1, 0.8, -4898.69, 55.26, 0.8, -4900.78, 65.84, 0.8, -4944.3 },
		{ 67.1, 0.8, -4898.69, 62.32, 0.8, -4855.72, 50.31, 0.8, -4856.28, 55.26, 0.8, -4900.78 },
		{ 62.32, 0.8, -4855.72, 62.7, 0.8, -4834.1, 50.7, 0.8, -4833.89, 50.31, 0.8, -4856.28 },
		{ 62.7, 0.8, -4834.1, 63.08, 0.8, -4812.49, 51.1, 0.8, -4811.51, 50.7, 0.8, -4833.89 },
		{ 63.08, 0.8, -4812.49, 69.36, 0.8, -4769.71, 57.6, 0.8, -4767.21, 51.1, 0.8, -4811.51 },
		{ 69.36, 0.8, -4769.71, 81.02, 0.8, -4728.09, 69.67, 0.8, -4724.11, 57.6, 0.8, -4767.21 },
		{ 81.02, 0.8, -4728.09, 97.92, 0.8, -4688.29, 87.18, 0.8, -4682.89, 69.67, 0.8, -4724.11 },
		{ 97.92, 0.8, -4688.29, 110.64, 0.8, -4666.54, 94.6, 0.8, -4670.2, 87.18, 0.8, -4682.89 },
		{ 123.74, 0.744, -5033.86, 112.72, 0.38, -5040.74, 119.08, 0.38, -5050.92, 120.48, 0.744, -5050.05 },
		{ 112.72, 0.38, -5040.74, 100, -0.46, -5048.7, 106.35, -0.46, -5058.87, 119.08, 0.38, -5050.92 },
		{ 100, -0.46, -5048.7, 87.28, -1.58, -5056.64, 93.63, -1.58, -5066.81, 106.35, -0.46, -5058.87 },
		{ 87.28, -1.58, -5056.64, 74.56, -2.71, -5064.58, 80.92, -2.71, -5074.76, 93.63, -1.58, -5066.81 },
		{ 74.56, -2.71, -5064.58, 61.84, -3.75, -5072.54, 68.2, -3.75, -5082.71, 80.92, -2.71, -5074.76 },
		{ 61.84, -3.75, -5072.54, 49.21, -4.37, -5080.42, 55.57, -4.37, -5090.6, 68.2, -3.75, -5082.71 },
		{ 49.21, -4.37, -5080.42, 36.57, -4.57, -5088.32, 42.93, -4.57, -5098.5, 55.57, -4.37, -5090.6 },
		{ 36.57, -4.57, -5088.32, 23.93, -4.36, -5096.22, 30.29, -4.36, -5106.4, 42.93, -4.57, -5098.5 },
		{ 23.93, -4.36, -5096.22, 11.3, -3.94, -5104.11, 18.4, -3.94, -5113.82, 30.29, -4.36, -5106.4 },
		{ 11.3, -3.94, -5104.11, 1.12, -3.94, -5110.46, 18.4, -3.94, -5113.82 },
		{ 1.12, -3.94, -5110.46, 1.81, -3.94, -5111.57, 18.4, -3.94, -5113.82 },
		{ 1.81, -3.94, -5111.57, 23.47, -2.88, -5140.9, 32.86, -2.88, -5133.4, 18.4, -3.94, -5113.82 },
		{ 23.47, -2.88, -5140.9, 47.3, -1.61, -5168.5, 56.09, -1.61, -5160.32, 32.86, -2.88, -5133.4 },
		{ 47.3, -1.61, -5168.5, 73.16, -0.85, -5194.22, 81.3, -0.85, -5185.4, 56.09, -1.61, -5160.32 },
		{ 73.16, -0.85, -5194.22, 100.86, -0.25, -5217.94, 108.32, -0.25, -5208.52, 81.3, -0.85, -5185.4 },
		{ 100.86, -0.25, -5217.94, 130.3, 0.19, -5239.47, 137.01, 0.19, -5229.51, 108.32, -0.25, -5208.52 },
		{ 130.3, 0.19, -5239.47, 161.28, 0.48, -5258.71, 167.22, 0.48, -5248.28, 137.01, 0.19, -5229.51 },
		{ 161.28, 0.48, -5258.71, 193.63, 0.66, -5275.56, 198.78, 0.66, -5264.71, 167.22, 0.48, -5248.28 },
		{ 193.63, 0.66, -5275.56, 227.14, 0.75, -5289.93, 231.45, 0.75, -5278.72, 198.78, 0.66, -5264.71 },
		{ 227.14, 0.75, -5289.93, 261.67, 0.78, -5301.7, 265.11, 0.78, -5290.2, 231.45, 0.75, -5278.72 },
		{ 261.67, 0.78, -5301.7, 296.97, 0.8, -5310.84, 299.54, 0.8, -5299.11, 265.11, 0.78, -5290.2 },
		{ 296.97, 0.8, -5310.84, 332.87, 0.8, -5317.28, 334.54, 0.8, -5305.39, 299.54, 0.8, -5299.11 },
		{ 332.87, 0.8, -5317.28, 368.92, 0.8, -5320.98, 360, 0.8, -5308, 334.54, 0.8, -5305.39 },
		{ 368.92, 0.8, -5320.98, 374, 0.8, -5320.98, 360, 0.8, -5308 },
		{ 374, 0.8, -5320.98, 374, 0.8, -5176.57, 360, 0.8, -5187.72, 360, 0.8, -5308 },
		{ 374, 0.8, -5176.57, 362.06, 0.8, -5175.89, 360, 0.8, -5187.72 },
		{ 362.06, 0.8, -5175.89, 324.6, 0.8, -5169.51, 321.92, 0.8, -5181.23, 360, 0.8, -5187.72 },
		{ 324.6, 0.8, -5169.51, 288.09, 0.8, -5158.97, 284.11, 0.8, -5170.31, 321.92, 0.8, -5181.23 },
		{ 288.09, 0.8, -5158.97, 253, 0.8, -5144.39, 247.77, 0.8, -5155.22, 284.11, 0.8, -5170.31 },
		{ 253, 0.8, -5144.39, 236.38, 0.8, -5135.18, 230.56, 0.8, -5145.68, 247.77, 0.8, -5155.22 },
		{ 236.38, 0.8, -5135.18, 219.77, 0.8, -5125.97, 213.36, 0.8, -5136.14, 230.56, 0.8, -5145.68 },
		{ 219.77, 0.8, -5125.97, 188.8, 0.8, -5103.94, 181.29, 0.8, -5113.32, 213.36, 0.8, -5136.14 },
		{ 188.8, 0.8, -5103.94, 160.5, 0.8, -5078.56, 151.99, 0.8, -5087.04, 181.29, 0.8, -5113.32 },
		{ 160.5, 0.8, -5078.56, 135.26, 0.8, -5050.17, 125.85, 0.8, -5057.64, 151.99, 0.8, -5087.04 },
		{ 135.26, 0.8, -5050.17, 123.74, 0.744, -5033.86, 120.48, 0.744, -5050.05, 125.85, 0.8, -5057.64 },
		{ 426, 0.8, -5356.98, 426, 0.8, -5382, 440, 0.8, -5382, 440, 0.8, -5368.31 },
		{ 426, 0.8, -5382, 426, 0.8, -5454, 440, 0.8, -5440, 440, 0.8, -5382 },
		{ 426, 0.8, -5454, 1282, 0.8, -5454, 1270, 0.8, -5440, 440, 0.8, -5440 },
		{ 1282, 0.8, -5454, 1282, 0.8, -4858, 1270, 0.8, -4870, 1270, 0.8, -5440 },
		{ 1282, 0.8, -4858, 1242, 0.8, -4858, 1242, 0.8, -4870, 1270, 0.8, -4870 },
		{ 1242, 0.8, -4858, 1219, 1.3, -4858, 1219, 1.3, -4870, 1242, 0.8, -4870 },
		{ 1219, 1.3, -4858, 1196, 2.45, -4858, 1196, 2.45, -4870, 1219, 1.3, -4870 },
		{ 1196, 2.45, -4858, 1173, 3.09, -4858, 1173, 3.09, -4870, 1196, 2.45, -4870 },
		{ 1173, 3.09, -4858, 1162, 3.09, -4858, 1170, 3.09, -4870, 1173, 3.09, -4870 },
		{ 1162, 3.09, -4858, 1162, 3.09, -4872, 1170, 3.09, -4872, 1170, 3.09, -4870 },
		{ 1162, 3.09, -4872, 1162, 3.11, -4896.2, 1170, 3.11, -4896.2, 1170, 3.09, -4872 },
		{ 1162, 3.11, -4896.2, 1162, 3.08, -4920.41, 1170, 3.08, -4920.41, 1170, 3.11, -4896.2 },
		{ 1162, 3.08, -4920.41, 1162, 3, -4960.62, 1170, 3, -4960.62, 1170, 3.08, -4920.41 },
		{ 1162, 3, -4960.62, 1162, 2.86, -5001.48, 1170, 2.86, -5001.91, 1170, 3, -4960.62 },
		{ 1162, 2.86, -5001.48, 1157.51, 2.85, -5042.81, 1165.37, 2.85, -5044.54, 1170, 2.86, -5001.91 },
		{ 1157.51, 2.85, -5042.81, 1144.04, 3.11, -5082.84, 1151.34, 3.11, -5086.22, 1165.37, 2.85, -5044.54 },
		{ 1144.04, 3.11, -5082.84, 1122.28, 3.59, -5119.05, 1128.69, 3.59, -5123.91, 1151.34, 3.11, -5086.22 },
		{ 1122.28, 3.59, -5119.05, 1093.26, 4.22, -5149.74, 1098.48, 4.22, -5155.87, 1128.69, 3.59, -5123.91 },
		{ 1093.26, 4.22, -5149.74, 1058.33, 4.94, -5173.48, 1062.1, 4.94, -5180.58, 1098.48, 4.22, -5155.87 },
		{ 1058.33, 4.94, -5173.48, 1019.12, 5.7, -5189.17, 1021.28, 5.7, -5196.92, 1062.1, 4.94, -5180.58 },
		{ 1019.12, 5.7, -5189.17, 977.44, 6.49, -5196.06, 977.89, 6.49, -5204.1, 1021.28, 5.7, -5196.92 },
		{ 977.44, 6.49, -5196.06, 935.26, 7.31, -5193.86, 933.97, 7.31, -5201.8, 977.89, 6.49, -5204.1 },
		{ 935.26, 7.31, -5193.86, 894.55, 8.14, -5182.63, 891.58, 8.14, -5190.11, 933.97, 7.31, -5201.8 },
		{ 894.55, 8.14, -5182.63, 857.76, 9.04, -5163.24, 853.65, 9.04, -5170.12, 891.58, 8.14, -5190.11 },
		{ 857.76, 9.04, -5163.24, 832.35, 9.88, -5146.11, 827.88, 9.88, -5152.74, 853.65, 9.04, -5170.12 },
		{ 832.35, 9.88, -5146.11, 822.4, 9.88, -5139.39, 827.87, 9.88, -5152.74, 827.88, 9.88, -5152.74 },
		{ 822.4, 9.88, -5139.39, 817.52, 9.88, -5146.62, 827.2, 9.88, -5153.73, 827.87, 9.88, -5152.74 },
		{ 817.52, 9.88, -5146.62, 791.89, 8.77, -5178.76, 800.97, 8.77, -5186.61, 827.2, 9.88, -5153.73 },
		{ 791.89, 8.77, -5178.76, 763.79, 6.55, -5208.78, 772.23, 6.55, -5217.33, 800.97, 8.77, -5186.61 },
		{ 763.79, 6.55, -5208.78, 733.39, 4.3, -5236.47, 741.12, 4.3, -5245.66, 772.23, 6.55, -5217.33 },
		{ 733.39, 4.3, -5236.47, 700.91, 3.15, -5261.66, 707.88, 3.15, -5271.44, 741.12, 4.3, -5245.66 },
		{ 700.91, 3.15, -5261.66, 666.51, 2.26, -5284.21, 672.68, 2.26, -5294.51, 707.88, 3.15, -5271.44 },
		{ 666.51, 2.26, -5284.21, 630.43, 1.62, -5303.93, 635.78, 1.62, -5314.69, 672.68, 2.26, -5294.51 },
		{ 630.43, 1.62, -5303.93, 592.93, 1.21, -5320.76, 597.4, 1.21, -5331.9, 635.78, 1.62, -5314.69 },
		{ 592.93, 1.21, -5320.76, 554.18, 0.96, -5334.54, 557.75, 0.96, -5346, 597.4, 1.21, -5331.9 },
		{ 554.18, 0.96, -5334.54, 514.48, 0.84, -5345.21, 517.13, 0.84, -5356.92, 557.75, 0.96, -5346 },
		{ 514.48, 0.84, -5345.21, 474.06, 0.8, -5352.69, 475.77, 0.8, -5364.57, 517.13, 0.84, -5356.92 },
		{ 474.06, 0.8, -5352.69, 432.94, 0.8, -5356.98, 440, 0.8, -5368.31, 475.77, 0.8, -5364.57 },
		{ 432.94, 0.8, -5356.98, 426, 0.8, -5356.98, 440, 0.8, -5368.31 },
		{ 917.6, 16.33, -4858, 917.6, 16.33, -4860.69, 928.92, 16.33, -4870 },
		{ 917.6, 16.33, -4860.69, 914.7, 16.48, -4898.6, 926.63, 16.48, -4899.95, 928.92, 16.33, -4870 },
		{ 914.7, 16.48, -4898.6, 909.02, 16.22, -4936.14, 920.82, 16.22, -4938.37, 926.63, 16.48, -4899.95 },
		{ 909.02, 16.22, -4936.14, 900.61, 15.64, -4973.19, 912.21, 15.64, -4976.28, 920.82, 16.22, -4938.37 },
		{ 900.61, 15.64, -4973.19, 889.5, 14.76, -5009.51, 900.85, 14.76, -5013.44, 912.21, 15.64, -4976.28 },
		{ 889.5, 14.76, -5009.51, 875.76, 12.96, -5044.93, 886.79, 12.96, -5049.68, 900.85, 14.76, -5013.44 },
		{ 875.76, 12.96, -5044.93, 859.46, 10.91, -5079.24, 870.11, 10.91, -5084.78, 886.79, 12.96, -5049.68 },
		{ 859.46, 10.91, -5079.24, 840.69, 9.88, -5112.29, 850.9, 9.88, -5118.62, 870.11, 10.91, -5084.78 },
		{ 840.69, 9.88, -5112.29, 835.82, 9.88, -5119.5, 850.25, 9.88, -5119.58, 850.9, 9.88, -5118.62 },
		{ 835.82, 9.88, -5119.5, 845.77, 9.88, -5126.21, 850.25, 9.88, -5119.58 },
		{ 845.77, 9.88, -5126.21, 870.1, 9.04, -5142.62, 874.21, 9.04, -5135.74, 850.25, 9.88, -5119.58 },
		{ 870.1, 9.04, -5142.62, 903.43, 8.14, -5160.19, 906.4, 8.14, -5152.71, 874.21, 9.04, -5135.74 },
		{ 903.43, 8.14, -5160.19, 939.12, 7.31, -5170.02, 940.41, 7.31, -5162.08, 906.4, 8.14, -5152.71 },
		{ 939.12, 7.31, -5170.02, 976.1, 6.49, -5171.96, 975.65, 6.49, -5163.92, 940.41, 7.31, -5162.08 },
		{ 976.1, 6.49, -5171.96, 1012.62, 5.7, -5165.91, 1010.46, 5.7, -5158.16, 975.65, 6.49, -5163.92 },
		{ 1012.62, 5.7, -5165.91, 1046.99, 4.94, -5152.16, 1043.22, 4.94, -5145.06, 1010.46, 5.7, -5158.16 },
		{ 1046.99, 4.94, -5152.16, 1077.62, 4.22, -5131.36, 1072.4, 4.22, -5125.23, 1043.22, 4.94, -5145.06 },
		{ 1077.62, 4.22, -5131.36, 1103.06, 3.59, -5104.45, 1096.65, 3.59, -5099.59, 1072.4, 4.22, -5125.23 },
		{ 1103.06, 3.59, -5104.45, 1122.12, 3.11, -5072.72, 1114.82, 3.11, -5069.34, 1096.65, 3.59, -5099.59 },
		{ 1122.12, 3.11, -5072.72, 1133.93, 2.85, -5037.63, 1126.07, 2.85, -5035.9, 1114.82, 3.11, -5069.34 },
		{ 1133.93, 2.85, -5037.63, 1138, 2.86, -5000.18, 1130, 2.86, -4999.75, 1126.07, 2.85, -5035.9 },
		{ 1138, 2.86, -5000.18, 1138, 3, -4960.62, 1130, 3, -4960.62, 1130, 2.86, -4999.75 },
		{ 1138, 3, -4960.62, 1138, 3.08, -4920.41, 1130, 3.08, -4920.41, 1130, 3, -4960.62 },
		{ 1138, 3.08, -4920.41, 1138, 3.11, -4896.2, 1130, 3.11, -4896.2, 1130, 3.08, -4920.41 },
		{ 1138, 3.11, -4896.2, 1138, 3.09, -4872, 1130, 3.09, -4872, 1130, 3.11, -4896.2 },
		{ 1138, 3.09, -4872, 1138, 3.135, -4858, 1130, 3.135, -4870, 1130, 3.09, -4872 },
		{ 1138, 3.135, -4858, 1129.2, 3.38, -4858, 1129.2, 3.38, -4870, 1130, 3.135, -4870 },
		{ 1129.2, 3.38, -4858, 1118.8, 3.96, -4858, 1118.8, 3.96, -4870, 1129.2, 3.38, -4870 },
		{ 1118.8, 3.96, -4858, 1035.6, 10.2, -4858, 1035.6, 10.2, -4870, 1118.8, 3.96, -4870 },
		{ 1035.6, 10.2, -4858, 1025.2, 10.96, -4858, 1025.2, 10.96, -4870, 1035.6, 10.2, -4870 },
		{ 1025.2, 10.96, -4858, 1014.8, 11.63, -4858, 1014.8, 11.63, -4870, 1025.2, 10.96, -4870 },
		{ 1014.8, 11.63, -4858, 1004.4, 12.27, -4858, 1004.4, 12.27, -4870, 1014.8, 11.63, -4870 },
		{ 1004.4, 12.27, -4858, 994, 12.89, -4858, 994, 12.89, -4870, 1004.4, 12.27, -4870 },
		{ 994, 12.89, -4858, 983.6, 13.46, -4858, 983.6, 13.46, -4870, 994, 12.89, -4870 },
		{ 983.6, 13.46, -4858, 973.2, 14, -4858, 973.2, 14, -4870, 983.6, 13.46, -4870 },
		{ 973.2, 14, -4858, 962.8, 14.68, -4858, 962.8, 14.68, -4870, 973.2, 14, -4870 },
		{ 962.8, 14.68, -4858, 952.4, 15.46, -4858, 952.4, 15.46, -4870, 962.8, 14.68, -4870 },
		{ 952.4, 15.46, -4858, 942, 16.04, -4858, 942, 16.04, -4870, 952.4, 15.46, -4870 },
		{ 942, 16.04, -4858, 931.6, 16.33, -4858, 931.6, 16.33, -4870, 942, 16.04, -4870 },
		{ 931.6, 16.33, -4858, 917.6, 16.33, -4858, 928.92, 16.33, -4870, 931.6, 16.33, -4870 },
		{ 917.6, 16.33, -4822, 917.6, 16.33, -4819.28, 928.9, 16.33, -4810 },
		{ 917.6, 16.33, -4819.28, 914.31, 15.6, -4778.11, 926.23, 15.6, -4776.67, 928.9, 16.33, -4810 },
		{ 914.31, 15.6, -4778.11, 907.74, 14.8, -4737.33, 919.51, 14.8, -4734.95, 926.23, 15.6, -4776.67 },
		{ 907.74, 14.8, -4737.33, 897.96, 13.78, -4697.21, 909.5, 13.78, -4693.9, 919.51, 14.8, -4734.95 },
		{ 897.96, 13.78, -4697.21, 884.98, 12.25, -4658.01, 896.23, 12.25, -4653.79, 909.5, 13.78, -4693.9 },
		{ 884.98, 12.25, -4658.01, 868.95, 10.02, -4619.95, 879.82, 10.02, -4614.85, 896.23, 12.25, -4653.79 },
		{ 868.95, 10.02, -4619.95, 849.93, 8.9, -4583.29, 860.36, 8.9, -4577.34, 879.82, 10.02, -4614.85 },
		{ 849.93, 8.9, -4583.29, 845.3, 8.9, -4575.9, 859.72, 8.9, -4576.32, 860.36, 8.9, -4577.34 },
		{ 845.3, 8.9, -4575.9, 855.48, 8.9, -4569.54, 859.72, 8.9, -4576.32, 859.72, 8.9, -4576.32 },
		{ 855.48, 8.9, -4569.54, 880.38, 8.06, -4553.98, 884.25, 8.06, -4560.99, 859.72, 8.9, -4576.32 },
		{ 880.38, 8.06, -4553.98, 913.07, 7.31, -4538.11, 915.79, 7.31, -4545.68, 884.25, 8.06, -4560.99 },
		{ 913.07, 7.31, -4538.11, 947.76, 6.56, -4529.65, 948.82, 6.56, -4537.63, 915.79, 7.31, -4545.68 },
		{ 947.76, 6.56, -4529.65, 983.43, 5.83, -4528.72, 982.79, 5.83, -4536.74, 948.82, 6.56, -4537.63 },
		{ 983.43, 5.83, -4528.72, 1018.51, 5.11, -4535.34, 1016.19, 5.11, -4543.05, 982.79, 5.83, -4536.74 },
		{ 1018.51, 5.11, -4535.34, 1051.4, 4.42, -4549.24, 1047.5, 4.42, -4556.27, 1016.19, 5.11, -4543.05 },
		{ 1051.4, 4.42, -4549.24, 1080.6, 3.79, -4569.76, 1075.3, 3.79, -4575.81, 1047.5, 4.42, -4556.27 },
		{ 1080.6, 3.79, -4569.76, 1104.81, 3.24, -4596, 1098.35, 3.24, -4600.79, 1075.3, 3.79, -4575.81 },
		{ 1104.81, 3.24, -4596, 1122.93, 2.85, -4626.75, 1115.6, 2.85, -4630.08, 1098.35, 3.24, -4600.79 },
		{ 1122.93, 2.85, -4626.75, 1134.13, 2.64, -4660.65, 1126.27, 2.64, -4662.35, 1115.6, 2.85, -4630.08 },
		{ 1134.13, 2.64, -4660.65, 1138, 2.67, -4696.78, 1130, 2.67, -4697.21, 1126.27, 2.64, -4662.35 },
		{ 1138, 2.67, -4696.78, 1138, 2.82, -4732.11, 1130, 2.82, -4732.11, 1130, 2.67, -4697.21 },
		{ 1138, 2.82, -4732.11, 1138, 2.94, -4768.07, 1130, 2.94, -4768.07, 1130, 2.82, -4732.11 },
		{ 1138, 2.94, -4768.07, 1138, 3, -4788.03, 1130, 3, -4788.03, 1130, 2.94, -4768.07 },
		{ 1138, 3, -4788.03, 1138, 3.09, -4808, 1130, 3.09, -4808, 1130, 3, -4788.03 },
		{ 1138, 3.09, -4808, 1138, 3.135, -4822, 1130, 3.135, -4810, 1130, 3.09, -4808 },
		{ 1138, 3.135, -4822, 1129.2, 3.38, -4822, 1129.2, 3.38, -4810, 1130, 3.135, -4810 },
		{ 1129.2, 3.38, -4822, 1118.8, 3.96, -4822, 1118.8, 3.96, -4810, 1129.2, 3.38, -4810 },
		{ 1118.8, 3.96, -4822, 1035.6, 10.2, -4822, 1035.6, 10.2, -4810, 1118.8, 3.96, -4810 },
		{ 1035.6, 10.2, -4822, 1025.2, 10.96, -4822, 1025.2, 10.96, -4810, 1035.6, 10.2, -4810 },
		{ 1025.2, 10.96, -4822, 1014.8, 11.63, -4822, 1014.8, 11.63, -4810, 1025.2, 10.96, -4810 },
		{ 1014.8, 11.63, -4822, 1004.4, 12.27, -4822, 1004.4, 12.27, -4810, 1014.8, 11.63, -4810 },
		{ 1004.4, 12.27, -4822, 994, 12.89, -4822, 994, 12.89, -4810, 1004.4, 12.27, -4810 },
		{ 994, 12.89, -4822, 983.6, 13.46, -4822, 983.6, 13.46, -4810, 994, 12.89, -4810 },
		{ 983.6, 13.46, -4822, 973.2, 14, -4822, 973.2, 14, -4810, 983.6, 13.46, -4810 },
		{ 973.2, 14, -4822, 962.8, 14.68, -4822, 962.8, 14.68, -4810, 973.2, 14, -4810 },
		{ 962.8, 14.68, -4822, 952.4, 15.46, -4822, 952.4, 15.46, -4810, 962.8, 14.68, -4810 },
		{ 952.4, 15.46, -4822, 942, 16.04, -4822, 942, 16.04, -4810, 952.4, 15.46, -4810 },
		{ 942, 16.04, -4822, 931.6, 16.33, -4822, 931.6, 16.33, -4810, 942, 16.04, -4810 },
		{ 931.6, 16.33, -4822, 917.6, 16.33, -4822, 928.9, 16.33, -4810, 931.6, 16.33, -4810 },
		{ 426, 0.8, -4323.02, 426, 0.8, -4218, 440, 0.8, -4230, 440, 0.8, -4311.68 },
		{ 426, 0.8, -4218, 1282, 0.8, -4218, 1270, 0.8, -4230, 440, 0.8, -4230 },
		{ 1282, 0.8, -4218, 1282, 0.8, -4822, 1270, 0.8, -4810, 1270, 0.8, -4230 },
		{ 1282, 0.8, -4822, 1242, 0.8, -4822, 1242, 0.8, -4810, 1270, 0.8, -4810 },
		{ 1242, 0.8, -4822, 1219, 1.3, -4822, 1219, 1.3, -4810, 1242, 0.8, -4810 },
		{ 1219, 1.3, -4822, 1196, 2.45, -4822, 1196, 2.45, -4810, 1219, 1.3, -4810 },
		{ 1196, 2.45, -4822, 1173, 3.09, -4822, 1173, 3.09, -4810, 1196, 2.45, -4810 },
		{ 1173, 3.09, -4822, 1162, 3.09, -4822, 1170, 3.09, -4810, 1173, 3.09, -4810 },
		{ 1162, 3.09, -4822, 1162, 3.09, -4808, 1170, 3.09, -4808, 1170, 3.09, -4810 },
		{ 1162, 3.09, -4808, 1162, 3, -4788.03, 1170, 3, -4788.03, 1170, 3.09, -4808 },
		{ 1162, 3, -4788.03, 1162, 2.94, -4768.07, 1170, 2.94, -4768.07, 1170, 3, -4788.03 },
		{ 1162, 2.94, -4768.07, 1162, 2.82, -4732.11, 1170, 2.82, -4732.11, 1170, 2.94, -4768.07 },
		{ 1162, 2.82, -4732.11, 1162, 2.67, -4695.5, 1170, 2.67, -4695.07, 1170, 2.82, -4732.11 },
		{ 1162, 2.67, -4695.5, 1157.73, 2.64, -4655.55, 1165.59, 2.64, -4653.85, 1170, 2.67, -4695.07 },
		{ 1157.73, 2.64, -4655.55, 1144.91, 2.85, -4616.79, 1152.24, 2.85, -4613.46, 1165.59, 2.64, -4653.85 },
		{ 1144.91, 2.85, -4616.79, 1124.19, 3.24, -4581.6, 1130.65, 3.24, -4576.81, 1152.24, 2.85, -4613.46 },
		{ 1124.19, 3.24, -4581.6, 1096.5, 3.79, -4551.6, 1101.8, 3.79, -4545.55, 1130.65, 3.24, -4576.81 },
		{ 1096.5, 3.79, -4551.6, 1063.1, 4.42, -4528.12, 1067, 4.42, -4521.09, 1101.8, 3.79, -4545.55 },
		{ 1063.1, 4.42, -4528.12, 1025.49, 5.11, -4512.24, 1027.81, 5.11, -4504.53, 1067, 4.42, -4521.09 },
		{ 1025.49, 5.11, -4512.24, 985.37, 5.83, -4504.66, 986.01, 5.83, -4496.64, 1027.81, 5.11, -4504.53 },
		{ 985.37, 5.83, -4504.66, 944.56, 6.56, -4505.73, 943.5, 6.56, -4497.75, 986.01, 5.83, -4496.64 },
		{ 944.56, 6.56, -4505.73, 904.89, 7.31, -4515.39, 902.17, 7.31, -4507.82, 943.5, 6.56, -4497.75 },
		{ 904.89, 7.31, -4515.39, 868.74, 8.06, -4532.94, 864.87, 8.06, -4525.93, 902.17, 7.31, -4507.82 },
		{ 868.74, 8.06, -4532.94, 842.76, 8.9, -4549.18, 838.52, 8.9, -4542.4, 864.87, 8.06, -4525.93 },
		{ 842.76, 8.9, -4549.18, 832.58, 8.9, -4555.54, 838.52, 8.9, -4542.4, 838.52, 8.9, -4542.4 },
		{ 832.58, 8.9, -4555.54, 827.97, 8.9, -4548.17, 837.9, 8.9, -4541.41, 838.52, 8.9, -4542.4 },
		{ 827.97, 8.9, -4548.17, 804.67, 7.84, -4516.62, 814.06, 7.84, -4509.12, 837.9, 8.9, -4541.41 },
		{ 804.67, 7.84, -4516.62, 779.06, 5.72, -4486.94, 787.85, 5.72, -4478.76, 814.06, 7.84, -4509.12 },
		{ 779.06, 5.72, -4486.94, 751.28, 4.19, -4459.3, 759.42, 4.19, -4450.48, 787.85, 5.72, -4478.76 },
		{ 751.28, 4.19, -4459.3, 721.5, 3.19, -4433.82, 728.96, 3.19, -4424.4, 759.42, 4.19, -4450.48 },
		{ 721.5, 3.19, -4433.82, 689.86, 2.39, -4410.67, 696.57, 2.39, -4400.71, 728.96, 3.19, -4424.4 },
		{ 689.86, 2.39, -4410.67, 656.56, 1.78, -4389.99, 662.5, 1.78, -4379.56, 696.57, 2.39, -4400.71 },
		{ 656.56, 1.78, -4389.99, 621.79, 1.35, -4371.88, 626.94, 1.35, -4361.03, 662.5, 1.78, -4379.56 },
		{ 621.79, 1.35, -4371.88, 585.78, 1.07, -4356.45, 590.09, 1.07, -4345.24, 626.94, 1.35, -4361.03 },
		{ 585.78, 1.07, -4356.45, 548.67, 0.9, -4343.78, 552.11, 0.9, -4332.28, 590.09, 1.07, -4345.24 },
		{ 548.67, 0.9, -4343.78, 510.73, 0.82, -4333.96, 513.3, 0.82, -4322.23, 552.11, 0.9, -4332.28 },
		{ 510.73, 0.82, -4333.96, 472.15, 0.8, -4327.04, 473.82, 0.8, -4315.15, 513.3, 0.82, -4322.23 },
		{ 472.15, 0.8, -4327.04, 432.92, 0.8, -4323.02, 440, 0.8, -4311.68, 473.82, 0.8, -4315.15 },
		{ 432.92, 0.8, -4323.02, 426, 0.8, -4323.02, 440, 0.8, -4311.68 },
		{ 374, 0.8, -5356.98, 374, 0.8, -5382, 360, 0.8, -5382, 360, 0.8, -5368.32 },
		{ 374, 0.8, -5382, 374, 0.8, -5454, 360, 0.8, -5440, 360, 0.8, -5382 },
		{ 374, 0.8, -5454, -282, 0.8, -5454, -270, 0.8, -5440, 360, 0.8, -5440 },
		{ -282, 0.8, -5454, -282, 0.8, -4858, -270, 0.8, -4870, -270, 0.8, -5440 },
		{ -282, 0.8, -4858, -242, 0.8, -4858, -242, 0.8, -4870, -270, 0.8, -4870 },
		{ -242, 0.8, -4858, -231.96, 0.75, -4858, -231.96, 0.75, -4870, -242, 0.8, -4870 },
		{ -231.96, 0.75, -4858, -221.93, 0.58, -4858, -221.93, 0.58, -4870, -231.96, 0.75, -4870 },
		{ -221.93, 0.58, -4858, -211.89, 0.31, -4858, -211.89, 0.31, -4870, -221.93, 0.58, -4870 },
		{ -211.89, 0.31, -4858, -201.85, -0.05, -4858, -201.85, -0.05, -4870, -211.89, 0.31, -4870 },
		{ -201.85, -0.05, -4858, -191.82, -0.51, -4858, -191.82, -0.51, -4870, -201.85, -0.05, -4870 },
		{ -191.82, -0.51, -4858, -181.78, -1.1, -4858, -181.78, -1.1, -4870, -191.82, -0.51, -4870 },
		{ -181.78, -1.1, -4858, -161.71, -2.6, -4858, -161.71, -2.6, -4870, -181.78, -1.1, -4870 },
		{ -161.71, -2.6, -4858, -151.67, -3.36, -4858, -151.67, -3.36, -4870, -161.71, -2.6, -4870 },
		{ -151.67, -3.36, -4858, -141.64, -3.92, -4858, -141.64, -3.92, -4870, -151.67, -3.36, -4870 },
		{ -141.64, -3.92, -4858, -131.6, -4.2, -4858, -131.6, -4.2, -4870, -141.64, -3.92, -4870 },
		{ -131.6, -4.2, -4858, -117.6, -4.2, -4858, -128.9, -4.2, -4870, -131.6, -4.2, -4870 },
		{ -117.6, -4.2, -4858, -117.6, -4.2, -4860.72, -128.9, -4.2, -4870 },
		{ -117.6, -4.2, -4860.72, -114.31, -5.32, -4901.89, -126.23, -5.32, -4903.33, -128.9, -4.2, -4870 },
		{ -114.31, -5.32, -4901.89, -107.74, -6.35, -4942.67, -119.51, -6.35, -4945.05, -126.23, -5.32, -4903.33 },
		{ -107.74, -6.35, -4942.67, -97.96, -6.28, -4982.79, -109.5, -6.28, -4986.1, -119.51, -6.35, -4945.05 },
		{ -97.96, -6.28, -4982.79, -84.98, -5.81, -5021.99, -96.23, -5.81, -5026.21, -109.5, -6.28, -4986.1 },
		{ -84.98, -5.81, -5021.99, -68.95, -5.06, -5060.05, -79.82, -5.06, -5065.15, -96.23, -5.81, -5026.21 },
		{ -68.95, -5.06, -5060.05, -49.93, -3.94, -5096.71, -60.36, -3.94, -5102.66, -79.82, -5.06, -5065.15 },
		{ -49.93, -3.94, -5096.71, -45.3, -3.94, -5104.1, -59.72, -3.94, -5103.68, -60.36, -3.94, -5102.66 },
		{ -45.3, -3.94, -5104.1, -57.18, -3.94, -5111.52, -61.42, -3.94, -5104.74, -59.72, -3.94, -5103.68 },
		{ -57.18, -3.94, -5111.52, -65.58, -3.66, -5116.77, -69.82, -3.66, -5109.99, -61.42, -3.94, -5104.74 },
		{ -65.58, -3.66, -5116.77, -73.98, -3.11, -5122.02, -78.22, -3.11, -5115.24, -69.82, -3.66, -5109.99 },
		{ -73.98, -3.11, -5122.02, -82.38, -2.28, -5127.27, -86.62, -2.28, -5120.49, -78.22, -3.11, -5115.24 },
		{ -82.38, -2.28, -5127.27, -90.78, -1.33, -5132.52, -95.02, -1.33, -5125.74, -86.62, -2.28, -5120.49 },
		{ -90.78, -1.33, -5132.52, -124.38, 2.43, -5153.52, -128.62, 2.43, -5146.74, -95.02, -1.33, -5125.74 },
		{ -124.38, 2.43, -5153.52, -132.79, 1.75, -5158.77, -137.03, 1.75, -5151.99, -128.62, 2.43, -5146.74 },
		{ -132.79, 1.75, -5158.77, -141.19, 0.88, -5164.02, -145.43, 0.88, -5157.24, -137.03, 1.75, -5151.99 },
		{ -141.19, 0.88, -5164.02, -149.59, 0.29, -5169.27, -153.82, 0.29, -5162.49, -145.43, 0.88, -5157.24 },
		{ -149.59, 0.29, -5169.27, -157.99, -0.02, -5174.51, -162.22, -0.02, -5167.73, -153.82, 0.29, -5162.49 },
		{ -157.99, -0.02, -5174.51, -166.39, -0.06, -5179.76, -170.63, -0.06, -5172.98, -162.22, -0.02, -5167.73 },
		{ -166.39, -0.06, -5179.76, -174.79, 0.18, -5185.01, -179.03, 0.18, -5178.23, -170.63, -0.06, -5172.98 },
		{ -174.79, 0.18, -5185.01, -183.19, 0.39, -5190.26, -185.46, 0.39, -5182.25, -179.03, 0.18, -5178.23 },
		{ -183.19, 0.39, -5190.26, -184.35, 0.405, -5190.99, -185.46, 0.39, -5182.25 },
		{ -184.35, 0.405, -5190.99, -189.72, 0.6, -5189.29, -188.28, 0.6, -5181.35, -185.46, 0.405, -5182.25 },
		{ -189.72, 0.6, -5189.29, -195.34, 0.6, -5189.01, -195.96, 0.6, -5180.96, -188.28, 0.6, -5181.35 },
		{ -195.34, 0.6, -5189.01, -200.84, 0.6, -5190.16, -203.49, 0.6, -5182.54, -195.96, 0.6, -5180.96 },
		{ -200.84, 0.6, -5190.16, -205.88, 0.6, -5192.67, -210.37, 0.6, -5185.97, -203.49, 0.6, -5182.54 },
		{ -205.88, 0.6, -5192.67, -210.12, 0.6, -5196.37, -216.16, 0.6, -5191.03, -210.37, 0.6, -5185.97 },
		{ -210.12, 0.6, -5196.37, -213.27, 0.6, -5201.03, -220.47, 0.6, -5197.4, -216.16, 0.6, -5191.03 },
		{ -213.27, 0.6, -5201.03, -215.14, 0.6, -5206.34, -223.03, 0.6, -5204.65, -220.47, 0.6, -5197.4 },
		{ -215.14, 0.6, -5206.34, -215.61, 0.6, -5211.94, -223.66, 0.6, -5212.31, -223.03, 0.6, -5204.65 },
		{ -215.61, 0.6, -5211.94, -214.63, 0.6, -5217.49, -222.33, 0.6, -5219.89, -223.66, 0.6, -5212.31 },
		{ -214.63, 0.6, -5217.49, -212.29, 0.6, -5222.6, -219.13, 0.6, -5226.88, -222.33, 0.6, -5219.89 },
		{ -212.29, 0.6, -5222.6, -208.72, 0.6, -5226.95, -214.25, 0.6, -5232.82, -219.13, 0.6, -5226.88 },
		{ -208.72, 0.6, -5226.95, -204.16, 0.6, -5230.25, -208.03, 0.6, -5237.34, -214.25, 0.6, -5232.82 },
		{ -204.16, 0.6, -5230.25, -198.92, 0.6, -5232.29, -200.86, 0.6, -5240.12, -208.03, 0.6, -5237.34 },
		{ -198.92, 0.6, -5232.29, -193.33, 0.6, -5232.94, -193.22, 0.6, -5241, -200.86, 0.6, -5240.12 },
		{ -193.33, 0.6, -5232.94, -187.76, 0.6, -5232.14, -185.61, 0.6, -5239.92, -193.22, 0.6, -5241 },
		{ -187.76, 0.6, -5232.14, -182.57, 0.6, -5229.96, -178.52, 0.6, -5236.93, -185.61, 0.6, -5239.92 },
		{ -182.57, 0.6, -5229.96, -178.11, 0.6, -5226.53, -172.42, 0.6, -5232.25, -178.52, 0.6, -5236.93 },
		{ -178.11, 0.6, -5226.53, -174.66, 0.6, -5222.09, -167.71, 0.6, -5226.17, -172.42, 0.6, -5232.25 },
		{ -174.66, 0.6, -5222.09, -172.46, 0.6, -5216.91, -164.69, 0.6, -5219.1, -167.71, 0.6, -5226.17 },
		{ -172.46, 0.6, -5216.91, -171.63, 0.405, -5211.34, -164.26, 0.405, -5216.17, -164.69, 0.6, -5219.1 },
		{ -171.63, 0.405, -5211.34, -170.47, 0.39, -5210.62, -164.26, 0.405, -5216.17 },
		{ -170.47, 0.39, -5210.62, -162.07, 0.18, -5205.37, -157.83, 0.18, -5212.15, -164.26, 0.39, -5216.17 },
		{ -162.07, 0.18, -5205.37, -153.67, -0.06, -5200.12, -149.43, -0.06, -5206.9, -157.83, 0.18, -5212.15 },
		{ -153.67, -0.06, -5200.12, -145.27, -0.02, -5194.87, -141.04, -0.02, -5201.65, -149.43, -0.06, -5206.9 },
		{ -145.27, -0.02, -5194.87, -136.87, 0.29, -5189.63, -132.64, 0.29, -5196.41, -141.04, -0.02, -5201.65 },
		{ -136.87, 0.29, -5189.63, -128.47, 0.88, -5184.38, -124.23, 0.88, -5191.16, -132.64, 0.29, -5196.41 },
		{ -128.47, 0.88, -5184.38, -120.07, 1.75, -5179.13, -115.83, 1.75, -5185.91, -124.23, 0.88, -5191.16 },
		{ -120.07, 1.75, -5179.13, -111.66, 2.43, -5173.88, -107.42, 2.43, -5180.66, -115.83, 1.75, -5185.91 },
		{ -111.66, 2.43, -5173.88, -78.06, -1.33, -5152.88, -73.82, -1.33, -5159.66, -107.42, 2.43, -5180.66 },
		{ -78.06, -1.33, -5152.88, -69.66, -2.28, -5147.63, -65.42, -2.28, -5154.41, -73.82, -1.33, -5159.66 },
		{ -69.66, -2.28, -5147.63, -61.26, -3.11, -5142.38, -57.02, -3.11, -5149.16, -65.42, -2.28, -5154.41 },
		{ -61.26, -3.11, -5142.38, -52.86, -3.66, -5137.13, -48.62, -3.66, -5143.91, -57.02, -3.11, -5149.16 },
		{ -52.86, -3.66, -5137.13, -44.46, -3.94, -5131.88, -40.22, -3.94, -5138.66, -48.62, -3.66, -5143.91 },
		{ -44.46, -3.94, -5131.88, -32.58, -3.94, -5124.45, -38.52, -3.94, -5137.6, -40.22, -3.94, -5138.66 },
		{ -32.58, -3.94, -5124.45, -27.97, -3.94, -5131.83, -37.9, -3.94, -5138.59, -38.52, -3.94, -5137.6 },
		{ -27.97, -3.94, -5131.83, -4.67, -2.88, -5163.38, -14.06, -2.88, -5170.88, -37.9, -3.94, -5138.59 },
		{ -4.67, -2.88, -5163.38, 20.94, -1.61, -5193.06, 12.15, -1.61, -5201.24, -14.06, -2.88, -5170.88 },
		{ 20.94, -1.61, -5193.06, 48.72, -0.85, -5220.7, 40.58, -0.85, -5229.52, 12.15, -1.61, -5201.24 },
		{ 48.72, -0.85, -5220.7, 78.5, -0.25, -5246.18, 71.04, -0.25, -5255.6, 40.58, -0.85, -5229.52 },
		{ 78.5, -0.25, -5246.18, 110.14, 0.19, -5269.33, 103.43, 0.19, -5279.29, 71.04, -0.25, -5255.6 },
		{ 110.14, 0.19, -5269.33, 143.44, 0.48, -5290.01, 137.5, 0.48, -5300.44, 103.43, 0.19, -5279.29 },
		{ 143.44, 0.48, -5290.01, 178.21, 0.66, -5308.12, 173.06, 0.66, -5318.97, 137.5, 0.48, -5300.44 },
		{ 178.21, 0.66, -5308.12, 214.22, 0.75, -5323.55, 209.91, 0.75, -5334.76, 173.06, 0.66, -5318.97 },
		{ 214.22, 0.75, -5323.55, 251.33, 0.78, -5336.22, 247.89, 0.78, -5347.72, 209.91, 0.75, -5334.76 },
		{ 251.33, 0.78, -5336.22, 289.27, 0.8, -5346.04, 286.7, 0.8, -5357.77, 247.89, 0.78, -5347.72 },
		{ 289.27, 0.8, -5346.04, 327.85, 0.8, -5352.96, 326.18, 0.8, -5364.85, 286.7, 0.8, -5357.77 },
		{ 327.85, 0.8, -5352.96, 367.08, 0.8, -5356.98, 360, 0.8, -5368.32, 326.18, 0.8, -5364.85 },
		{ 367.08, 0.8, -5356.98, 374, 0.8, -5356.98, 360, 0.8, -5368.32 },
		{ 374, 0.8, -4323.02, 367.06, 0.8, -4323.02, 360, 0.8, -4311.69 },
		{ 367.06, 0.8, -4323.02, 325.94, 0.8, -4327.31, 324.23, 0.8, -4315.43, 360, 0.8, -4311.69 },
		{ 325.94, 0.8, -4327.31, 285.52, 0.77, -4334.79, 282.87, 0.77, -4323.08, 324.23, 0.8, -4315.43 },
		{ 285.52, 0.77, -4334.79, 245.82, 0.65, -4345.46, 242.25, 0.65, -4334, 282.87, 0.77, -4323.08 },
		{ 245.82, 0.65, -4345.46, 207.07, 0.42, -4359.24, 202.6, 0.42, -4348.1, 242.25, 0.65, -4334 },
		{ 207.07, 0.42, -4359.24, 169.57, 0.05, -4376.07, 164.22, 0.05, -4365.31, 202.6, 0.42, -4348.1 },
		{ 169.57, 0.05, -4376.07, 133.49, -0.5, -4395.79, 127.32, -0.5, -4385.49, 164.22, 0.05, -4365.31 },
		{ 133.49, -0.5, -4395.79, 99.09, -1.24, -4418.34, 92.12, -1.24, -4408.56, 127.32, -0.5, -4385.49 },
		{ 99.09, -1.24, -4418.34, 66.61, -2.15, -4443.53, 58.88, -2.15, -4434.34, 92.12, -1.24, -4408.56 },
		{ 66.61, -2.15, -4443.53, 36.21, -3.19, -4471.22, 27.77, -3.19, -4462.67, 58.88, -2.15, -4434.34 },
		{ 36.21, -3.19, -4471.22, 8.11, -4.83, -4501.24, -0.97, -4.83, -4493.39, 27.77, -3.19, -4462.67 },
		{ 8.11, -4.83, -4501.24, -17.52, -5.94, -4533.38, -27.2, -5.94, -4526.27, -0.97, -4.83, -4493.39 },
		{ -17.52, -5.94, -4533.38, -22.4, -5.94, -4540.61, -27.87, -5.94, -4527.27, -27.2, -5.94, -4526.27 },
		{ -22.4, -5.94, -4540.61, -34.01, -5.94, -4532.78, -29.54, -5.94, -4526.15, -27.87, -5.94, -4527.27 },
		{ -34.01, -5.94, -4532.78, -42.22, -6.22, -4527.24, -37.74, -6.22, -4520.61, -29.54, -5.94, -4526.15 },
		{ -42.22, -6.22, -4527.24, -50.43, -6.77, -4521.7, -45.96, -6.77, -4515.07, -37.74, -6.22, -4520.61 },
		{ -50.43, -6.77, -4521.7, -58.65, -7.42, -4516.16, -54.18, -7.42, -4509.53, -45.96, -6.77, -4515.07 },
		{ -58.65, -7.42, -4516.16, -66.86, -7.84, -4510.62, -62.38, -7.84, -4503.99, -54.18, -7.42, -4509.53 },
		{ -66.86, -7.84, -4510.62, -75.07, -8.27, -4505.08, -70.59, -8.27, -4498.45, -62.38, -7.84, -4503.99 },
		{ -75.07, -8.27, -4505.08, -91.49, -9.15, -4494, -87.02, -9.15, -4487.36, -70.59, -8.27, -4498.45 },
		{ -91.49, -9.15, -4494, -99.71, -9.58, -4488.47, -95.24, -9.58, -4481.83, -87.02, -9.15, -4487.36 },
		{ -99.71, -9.58, -4488.47, -107.92, -9.98, -4482.93, -103.44, -9.98, -4476.3, -95.24, -9.58, -4481.83 },
		{ -107.92, -9.98, -4482.93, -116.13, -10.34, -4477.39, -111.65, -10.34, -4470.76, -103.44, -9.98, -4476.3 },
		{ -116.13, -10.34, -4477.39, -124.34, -10.65, -4471.85, -119.87, -10.65, -4465.22, -111.65, -10.34, -4470.76 },
		{ -124.34, -10.65, -4471.85, -132.56, -10.9, -4466.31, -128.09, -10.9, -4459.68, -119.87, -10.65, -4465.22 },
		{ -132.56, -10.9, -4466.31, -140.77, -11.08, -4460.77, -136.29, -11.08, -4454.14, -128.09, -10.9, -4459.68 },
		{ -140.77, -11.08, -4460.77, -148.98, -11.18, -4455.23, -144.5, -11.18, -4448.6, -136.29, -11.08, -4454.14 },
		{ -148.98, -11.18, -4455.23, -157.19, -11.2, -4449.69, -150.8, -11.2, -4444.36, -144.5, -11.18, -4448.6 },
		{ -157.19, -11.2, -4449.69, -158.33, -11.2, -4448.92, -150.8, -11.2, -4444.36 },
		{ -158.33, -11.2, -4448.92, -158.96, -11.2, -4443.33, -151.13, -11.2, -4441.41, -150.8, -11.2, -4444.36 },
		{ -158.96, -11.2, -4443.33, -160.99, -11.2, -4438.08, -153.9, -11.2, -4434.24, -151.13, -11.2, -4441.41 },
		{ -160.99, -11.2, -4438.08, -164.28, -11.2, -4433.52, -158.39, -11.2, -4428, -153.9, -11.2, -4434.24 },
		{ -164.28, -11.2, -4433.52, -168.62, -11.2, -4429.94, -164.33, -11.2, -4423.11, -158.39, -11.2, -4428 },
		{ -168.62, -11.2, -4429.94, -173.73, -11.2, -4427.57, -171.31, -11.2, -4419.88, -164.33, -11.2, -4423.11 },
		{ -173.73, -11.2, -4427.57, -179.27, -11.2, -4426.59, -178.88, -11.2, -4418.53, -171.31, -11.2, -4419.88 },
		{ -179.27, -11.2, -4426.59, -184.88, -11.2, -4427.03, -186.54, -11.2, -4419.14, -178.88, -11.2, -4418.53 },
		{ -184.88, -11.2, -4427.03, -190.19, -11.2, -4428.89, -193.8, -11.2, -4421.68, -186.54, -11.2, -4419.14 },
		{ -190.19, -11.2, -4428.89, -194.85, -11.2, -4432.04, -200.18, -11.2, -4425.98, -193.8, -11.2, -4421.68 },
		{ -194.85, -11.2, -4432.04, -198.57, -11.2, -4436.26, -205.26, -11.2, -4431.75, -200.18, -11.2, -4425.98 },
		{ -198.57, -11.2, -4436.26, -201.09, -11.2, -4441.29, -208.71, -11.2, -4438.62, -205.26, -11.2, -4431.75 },
		{ -201.09, -11.2, -4441.29, -202.26, -11.2, -4446.79, -210.3, -11.2, -4446.15, -208.71, -11.2, -4438.62 },
		{ -202.26, -11.2, -4446.79, -201.99, -11.2, -4452.41, -209.93, -11.2, -4453.83, -210.3, -11.2, -4446.15 },
		{ -201.99, -11.2, -4452.41, -200.3, -11.2, -4457.78, -207.63, -11.2, -4461.16, -209.93, -11.2, -4453.83 },
		{ -200.3, -11.2, -4457.78, -197.31, -11.2, -4462.55, -203.54, -11.2, -4467.68, -207.63, -11.2, -4461.16 },
		{ -197.31, -11.2, -4462.55, -193.21, -11.2, -4466.4, -197.93, -11.2, -4472.94, -203.54, -11.2, -4467.68 },
		{ -193.21, -11.2, -4466.4, -188.26, -11.2, -4469.08, -191.17, -11.2, -4476.6, -197.93, -11.2, -4472.94 },
		{ -188.26, -11.2, -4469.08, -182.8, -11.2, -4470.42, -183.7, -11.2, -4478.44, -191.17, -11.2, -4476.6 },
		{ -182.8, -11.2, -4470.42, -177.17, -11.2, -4470.33, -176.01, -11.2, -4478.31, -183.7, -11.2, -4478.44 },
		{ -177.17, -11.2, -4470.33, -171.75, -11.2, -4468.82, -173.16, -11.2, -4477.52, -176.01, -11.2, -4478.31 },
		{ -171.75, -11.2, -4468.82, -170.61, -11.2, -4469.59, -173.16, -11.2, -4477.52 },
		{ -170.61, -11.2, -4469.59, -162.4, -11.18, -4475.13, -166.88, -11.18, -4481.76, -173.16, -11.2, -4477.52 },
		{ -162.4, -11.18, -4475.13, -154.19, -11.08, -4480.67, -158.67, -11.08, -4487.3, -166.88, -11.18, -4481.76 },
		{ -154.19, -11.08, -4480.67, -145.98, -10.9, -4486.21, -150.45, -10.9, -4492.84, -158.67, -11.08, -4487.3 },
		{ -145.98, -10.9, -4486.21, -137.76, -10.65, -4491.75, -142.23, -10.65, -4498.38, -150.45, -10.9, -4492.84 },
		{ -137.76, -10.65, -4491.75, -129.55, -10.34, -4497.29, -134.03, -10.34, -4503.92, -142.23, -10.65, -4498.38 },
		{ -129.55, -10.34, -4497.29, -121.34, -9.98, -4502.83, -125.82, -9.98, -4509.46, -134.03, -10.34, -4503.92 },
		{ -121.34, -9.98, -4502.83, -113.13, -9.58, -4508.37, -117.6, -9.58, -4515.01, -125.82, -9.98, -4509.46 },
		{ -113.13, -9.58, -4508.37, -104.91, -9.15, -4513.9, -109.38, -9.15, -4520.54, -117.6, -9.58, -4515.01 },
		{ -104.91, -9.15, -4513.9, -88.49, -8.27, -4524.98, -92.97, -8.27, -4531.61, -109.38, -9.15, -4520.54 },
		{ -88.49, -8.27, -4524.98, -80.28, -7.84, -4530.52, -84.76, -7.84, -4537.15, -92.97, -8.27, -4531.61 },
		{ -80.28, -7.84, -4530.52, -72.07, -7.42, -4536.06, -76.54, -7.42, -4542.69, -84.76, -7.84, -4537.15 },
		{ -72.07, -7.42, -4536.06, -63.85, -6.77, -4541.6, -68.32, -6.77, -4548.23, -76.54, -7.42, -4542.69 },
		{ -63.85, -6.77, -4541.6, -55.64, -6.22, -4547.14, -60.12, -6.22, -4553.77, -68.32, -6.77, -4548.23 },
		{ -55.64, -6.22, -4547.14, -47.43, -5.94, -4552.68, -51.9, -5.94, -4559.31, -60.12, -6.22, -4553.77 },
		{ -47.43, -5.94, -4552.68, -35.83, -5.94, -4560.5, -50.25, -5.94, -4560.42, -51.9, -5.94, -4559.31 },
		{ -35.83, -5.94, -4560.5, -40.69, -5.94, -4567.71, -50.9, -5.94, -4561.38, -50.25, -5.94, -4560.42 },
		{ -40.69, -5.94, -4567.71, -59.46, -6.97, -4600.76, -70.11, -6.97, -4595.22, -50.9, -5.94, -4561.38 },
		{ -59.46, -6.97, -4600.76, -75.76, -7.51, -4635.07, -86.79, -7.51, -4630.32, -70.11, -6.97, -4595.22 },
		{ -75.76, -7.51, -4635.07, -89.5, -7.65, -4670.49, -100.85, -7.65, -4666.56, -86.79, -7.51, -4630.32 },
		{ -89.5, -7.65, -4670.49, -100.61, -7.81, -4706.81, -112.21, -7.81, -4703.72, -100.85, -7.65, -4666.56 },
		{ -100.61, -7.81, -4706.81, -109.02, -7.03, -4743.86, -120.82, -7.03, -4741.63, -112.21, -7.81, -4703.72 },
		{ -109.02, -7.03, -4743.86, -114.7, -5.23, -4781.4, -126.63, -5.23, -4780.05, -120.82, -7.03, -4741.63 },
		{ -114.7, -5.23, -4781.4, -117.6, -4.2, -4819.31, -128.92, -4.2, -4810, -126.63, -5.23, -4780.05 },
		{ -117.6, -4.2, -4819.31, -117.6, -4.2, -4822, -128.92, -4.2, -4810 },
		{ -117.6, -4.2, -4822, -131.6, -4.2, -4822, -131.6, -4.2, -4810, -128.92, -4.2, -4810 },
		{ -131.6, -4.2, -4822, -141.64, -3.92, -4822, -141.64, -3.92, -4810, -131.6, -4.2, -4810 },
		{ -141.64, -3.92, -4822, -151.67, -3.36, -4822, -151.67, -3.36, -4810, -141.64, -3.92, -4810 },
		{ -151.67, -3.36, -4822, -161.71, -2.6, -4822, -161.71, -2.6, -4810, -151.67, -3.36, -4810 },
		{ -161.71, -2.6, -4822, -181.78, -1.1, -4822, -181.78, -1.1, -4810, -161.71, -2.6, -4810 },
		{ -181.78, -1.1, -4822, -191.82, -0.51, -4822, -191.82, -0.51, -4810, -181.78, -1.1, -4810 },
		{ -191.82, -0.51, -4822, -201.85, -0.05, -4822, -201.85, -0.05, -4810, -191.82, -0.51, -4810 },
		{ -201.85, -0.05, -4822, -211.89, 0.31, -4822, -211.89, 0.31, -4810, -201.85, -0.05, -4810 },
		{ -211.89, 0.31, -4822, -221.93, 0.58, -4822, -221.93, 0.58, -4810, -211.89, 0.31, -4810 },
		{ -221.93, 0.58, -4822, -231.96, 0.75, -4822, -231.96, 0.75, -4810, -221.93, 0.58, -4810 },
		{ -231.96, 0.75, -4822, -242, 0.8, -4822, -242, 0.8, -4810, -231.96, 0.75, -4810 },
		{ -242, 0.8, -4822, -282, 0.8, -4822, -270, 0.8, -4810, -242, 0.8, -4810 },
		{ -282, 0.8, -4822, -282, 0.8, -4218, -270, 0.8, -4230, -270, 0.8, -4810 },
		{ -282, 0.8, -4218, 374, 0.8, -4218, 360, 0.8, -4230, -270, 0.8, -4230 },
		{ 374, 0.8, -4218, 374, 0.8, -4323.02, 360, 0.8, -4311.69, 360, 0.8, -4230 },
	}
	-- THE RETAINING WALLS (contract G1): every stretch of a lot's edge more than a step (1) off its sidewalk: block,
	-- x0, z0, x1, z1 (the lot's edge: the wall's middle line, 5 thick), bottom0, bottom1, top0, top1 (1.2 under the lower
	-- ground, 1 over the higher top), run (one Model per run)
	ZB.walls = {
		{ "in0", 549.815, -5088.258, 575.837, -5070.553, -0.6, -0.6, 3.12, 5.08, 1 },
		{ "in0", 575.837, -5070.553, 599.799, -5050.126, -0.6, -0.6, 5.08, 7.03, 1 },
		{ "in0", 599.799, -5050.126, 621.402, -5027.236, -0.6, -0.6, 7.03, 8, 1 },
		{ "in0", 621.402, -5027.236, 622.261, -5026.1, -0.6, -0.6, 8, 8, 1 },
		{ "in0", 622.261, -5026.1, 617.016, -5022.563, -0.6, -0.6, 8, 7.47, 1 },
		{ "in0", 617.016, -5022.563, 601.263, -5011.94, -0.6, -0.6, 7.47, 6.4, 1 },
		{ "in0", 601.263, -5011.94, 585.516, -5001.313, -0.6, -0.6, 6.4, 4.98, 1 },
		{ "in0", 585.516, -5001.313, 569.762, -4990.696, -0.6, -0.6, 4.98, 3.55, 1 },
		{ "in1", 587.557, -4930.33, 603.298, -4940.944, -0.8, -0.8, 2.44, 3.55, 2 },
		{ "in1", 603.298, -4940.944, 619.064, -4951.567, -0.8, -0.8, 3.55, 4.98, 2 },
		{ "in1", 619.064, -4951.567, 634.817, -4962.2, -0.8, -0.8, 4.98, 6.4, 2 },
		{ "in1", 634.817, -4962.2, 650.564, -4972.817, -0.8, -0.8, 6.4, 7.47, 2 },
		{ "in1", 650.564, -4972.817, 655.554, -4976.184, -0.8, -0.8, 7.47, 7.995, 2 },
		{ "in1", 655.554, -4976.184, 659.096, -4970.129, -0.8, -0.8, 7.995, 8, 2 },
		{ "in1", 659.096, -4970.129, 673.593, -4935.989, -0.8, -0.8, 8, 9.15, 2 },
		{ "in1", 673.593, -4935.989, 683.596, -4900.291, -0.8, -0.8, 9.15, 11.3, 2 },
		{ "in1", 683.596, -4900.291, 688.978, -4863.589, -0.8, -0.8, 11.3, 12.31, 2 },
		{ "in1", 688.978, -4863.589, 689.631, -4826.518, -0.8, -0.8, 12.31, 12.26, 2 },
		{ "in1", 689.631, -4826.518, 685.536, -4789.664, -0.8, -0.8, 12.22, 11, 2 },
		{ "in1", 685.536, -4789.664, 676.764, -4753.617, -0.8, -0.8, 11, 8.71, 2 },
		{ "in1", 676.764, -4753.617, 663.479, -4719.001, -0.8, -0.8, 8.71, 7.56, 2 },
		{ "in1", 663.479, -4719.001, 660.147, -4712.816, -0.8, -0.8, 7.56, 7.554, 2 },
		{ "in1", 660.147, -4712.816, 655.048, -4716.001, -0.8, -0.8, 7.554, 7.03, 2 },
		{ "in1", 655.048, -4716.001, 638.941, -4726.069, -0.8, -0.8, 7.03, 5.96, 2 },
		{ "in1", 638.941, -4726.069, 622.828, -4736.141, -0.8, -0.8, 5.96, 4.54, 2 },
		{ "in1", 622.828, -4736.141, 606.702, -4746.215, -0.8, -0.8, 4.54, 3.11, 2 },
		{ "in2", 574.918, -4695.325, 591.032, -4685.259, -0.6, -0.6, 3.11, 4.54, 3 },
		{ "in2", 591.032, -4685.259, 607.139, -4675.191, -0.6, -0.6, 4.54, 5.96, 3 },
		{ "in2", 607.139, -4675.191, 623.252, -4665.119, -0.6, -0.6, 5.96, 7.03, 3 },
		{ "in2", 623.252, -4665.119, 628.558, -4661.804, -0.6, -0.6, 7.03, 7.559, 3 },
		{ "in2", 628.558, -4661.804, 627.087, -4659.721, -0.6, -0.6, 7.559, 7.56, 3 },
		{ "in2", 627.087, -4659.721, 605.427, -4635.361, -0.6, -0.6, 7.56, 6.55, 3 },
		{ "in2", 605.427, -4635.361, 581.169, -4613.603, -0.6, -0.6, 6.55, 4.54, 3 },
		{ "in2", 581.169, -4613.603, 554.601, -4594.701, -0.6, -0.6, 4.54, 2.96, 3 },
		{ "in3", 198.737, -4668.06, 214.484, -4678.687, -2.7, -2.93, 1.2, 1.2, 4 },
		{ "in3", 214.484, -4678.687, 230.238, -4689.304, -2.93, -2.64, 1.2, 1.2, 4 },
		{ "in4", 251.625, -4776.096, 243.959, -4770.924, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 243.959, -4770.924, 228.196, -4760.303, -9.4, -9.4, 1.8, 1.72, 5 },
		{ "in4", 228.196, -4760.303, 212.443, -4749.67, -9.4, -9.4, 1.72, 1.39, 5 },
		{ "in4", 212.443, -4749.67, 196.702, -4739.056, -9.4, -9.4, 1.39, 0.56, 5 },
		{ "in4", 196.702, -4739.056, 180.936, -4728.433, -9.4, -9.4, 0.56, 0.27, 5 },
		{ "in4", 180.936, -4728.433, 165.183, -4717.8, -9.4, -9.4, 0.27, 0.5, 5 },
		{ "in4", 165.183, -4717.8, 149.436, -4707.183, -9.4, -9.4, 0.5, 1.27, 5 },
		{ "in4", 149.436, -4707.183, 144.446, -4703.816, -9.4, -9.4, 1.27, 1.8, 5 },
		{ "in4", 144.446, -4703.816, 140.904, -4709.871, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 140.904, -4709.871, 126.407, -4744.011, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 126.407, -4744.011, 116.404, -4779.709, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 116.404, -4779.709, 111.022, -4816.411, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 111.022, -4816.411, 110.906, -4822.952, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 110.484, -4846.948, 110.369, -4853.482, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 110.369, -4853.482, 114.464, -4890.336, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 114.464, -4890.336, 123.236, -4926.383, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 123.236, -4926.383, 136.521, -4960.999, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 136.521, -4960.999, 139.853, -4967.184, -9.4, -9.4, 1.8, 1.794, 5 },
		{ "in4", 139.853, -4967.184, 144.952, -4963.999, -9.4, -9.4, 1.794, 1.27, 5 },
		{ "in4", 144.952, -4963.999, 161.059, -4953.931, -9.4, -9.4, 1.27, 0.55, 5 },
		{ "in4", 161.059, -4953.931, 193.298, -4933.785, -9.4, -9.4, 0.55, 0.71, 5 },
		{ "in4", 193.298, -4933.785, 209.404, -4923.727, -9.4, -9.4, 0.71, 1.46, 5 },
		{ "in4", 209.404, -4923.727, 249.485, -4898.675, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 249.485, -4898.675, 246.446, -4892.269, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 246.446, -4892.269, 238.56, -4855.838, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 238.56, -4855.838, 239.209, -4818.551, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 239.209, -4818.551, 248.356, -4782.4, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "in4", 248.356, -4782.4, 251.625, -4776.096, -9.4, -9.4, 1.8, 1.8, 5 },
		{ "mid0", 641.796, -5243.013, 672.998, -5222.563, -0.6, -0.6, 3.26, 4.15, 6 },
		{ "mid0", 672.998, -5222.563, 702.478, -5199.701, -0.6, -0.6, 4.15, 5.3, 6 },
		{ "mid0", 702.478, -5199.701, 730.054, -5174.586, -0.6, -0.6, 5.3, 7.55, 6 },
		{ "mid0", 730.054, -5174.586, 755.545, -5147.347, -0.6, -0.6, 7.55, 9.77, 6 },
		{ "mid0", 755.545, -5147.347, 771.799, -5126.968, -0.6, -0.6, 9.77, 10.88, 6 },
		{ "mid0", 771.799, -5126.968, 723.135, -5094.142, -0.6, -0.6, 10.96, 10.96, 7 },
		{ "mid0", 723.135, -5094.142, 710.691, -5085.749, -0.6, -0.6, 10.48, 10.2, 7 },
		{ "mid0", 710.691, -5085.749, 698.256, -5077.356, -0.6, -0.6, 10.2, 9.86, 7 },
		{ "mid0", 698.256, -5077.356, 685.838, -5068.973, -0.6, -0.6, 9.86, 9.26, 7 },
		{ "mid0", 685.838, -5068.973, 673.402, -5060.597, -0.6, -0.6, 9.26, 8.42, 7 },
		{ "mid0", 673.402, -5060.597, 672.077, -5059.702, -0.6, -0.6, 8.42, 8.057, 7 },
		{ "mid0", 672.077, -5059.702, 667.278, -5066.044, -0.6, -0.6, 8.057, 8, 7 },
		{ "mid0", 667.278, -5066.044, 641.201, -5093.674, -0.6, -0.6, 8, 7.03, 7 },
		{ "mid0", 641.201, -5093.674, 612.283, -5118.327, -0.6, -0.6, 7.03, 5.08, 7 },
		{ "mid0", 612.283, -5118.327, 580.865, -5139.702, -0.6, -0.6, 5.08, 3.12, 7 },
		{ "mid1", 705.399, -5009.805, 706.938, -5010.843, 4.853, 5.22, 16.4, 16.4, 8 },
		{ "mid1", 706.938, -5010.843, 719.382, -5019.227, 5.22, 6.06, 16.4, 16.4, 8 },
		{ "mid1", 719.382, -5019.227, 731.824, -5027.624, 6.06, 6.66, 16.4, 16.4, 8 },
		{ "mid1", 731.824, -5027.624, 756.685, -5044.399, 6.66, 7, 16.4, 16.4, 8 },
		{ "mid1", 756.685, -5044.399, 805.387, -5077.251, 7.28, 7.5, 16.4, 16.4, 8 },
		{ "mid1", 805.387, -5077.251, 816.853, -5057.057, 7.68, 8.71, 16.4, 16.4, 9 },
		{ "mid1", 816.853, -5057.057, 831.65, -5025.92, 8.71, 10.76, 16.4, 16.4, 9 },
		{ "mid1", 831.65, -5025.92, 844.113, -4993.796, 10.76, 12.56, 16.4, 16.4, 9 },
		{ "mid1", 860.651, -4746.848, 851.779, -4710.458, 12.6, 11.58, 16.4, 16.4, 10 },
		{ "mid1", 851.779, -4710.458, 840.012, -4674.893, 11.58, 10.05, 16.4, 16.4, 10 },
		{ "mid1", 840.012, -4674.893, 825.459, -4640.354, 10.05, 7.82, 16.4, 16.4, 10 },
		{ "mid1", 825.459, -4640.354, 813.379, -4617.075, 7.82, 6.7, 16.4, 16.4, 10 },
		{ "mid1", 813.379, -4617.075, 725.433, -4672.014, 5.99, 5.59, 16.4, 16.4, 11 },
		{ "mid1", 725.433, -4672.014, 712.72, -4679.96, 5.59, 4.78, 16.4, 16.4, 11 },
		{ "mid1", 712.72, -4679.96, 711.133, -4680.952, 4.78, 4.413, 16.4, 16.4, 11 },
		{ "mid1", 711.133, -4680.952, 718.121, -4693.919, 4.413, 4.36, 16.4, 16.4, 11 },
		{ "mid1", 718.121, -4693.919, 734.156, -4735.703, 4.36, 5.51, 16.4, 16.4, 11 },
		{ "mid1", 734.156, -4735.703, 744.744, -4779.216, 5.51, 7.8, 16.4, 16.4, 11 },
		{ "mid1", 744.744, -4779.216, 749.689, -4823.722, 7.8, 9.02, 16.4, 16.4, 11 },
		{ "mid1", 749.689, -4823.722, 748.902, -4868.491, 9.02, 9.06, 16.4, 16.4, 11 },
		{ "mid1", 748.902, -4868.491, 742.404, -4912.789, 9.11, 8.1, 16.4, 16.4, 11 },
		{ "mid1", 742.404, -4912.789, 730.327, -4955.891, 8.1, 5.95, 16.4, 16.4, 11 },
		{ "mid1", 730.327, -4955.891, 712.824, -4997.111, 5.95, 4.8, 16.4, 16.4, 11 },
		{ "mid1", 712.824, -4997.111, 705.399, -5009.805, 4.8, 4.853, 16.4, 16.4, 11 },
		{ "mid2", 679.521, -4629.955, 680.92, -4629.08, -0.4, -0.4, 7.616, 7.98, 12 },
		{ "mid2", 680.92, -4629.08, 693.647, -4621.126, -0.4, -0.4, 7.98, 8.79, 12 },
		{ "mid2", 693.647, -4621.126, 706.367, -4613.186, -0.4, -0.4, 8.79, 9.19, 12 },
		{ "mid2", 706.367, -4613.186, 769.71, -4573.604, -0.4, -0.4, 9.96, 10.03, 12 },
		{ "mid2", 769.71, -4573.604, 781.605, -4566.179, -0.4, -0.4, 10.03, 9.9, 12 },
		{ "mid2", 781.605, -4566.179, 767.145, -4546.599, -0.4, -0.4, 9.9, 8.84, 13 },
		{ "mid2", 767.145, -4546.599, 743.914, -4519.685, -0.4, -0.4, 8.84, 6.72, 13 },
		{ "mid2", 743.914, -4519.685, 718.699, -4494.601, -0.4, -0.4, 6.72, 5.19, 13 },
		{ "mid2", 718.699, -4494.601, 691.683, -4471.477, -0.4, -0.4, 5.19, 4.19, 13 },
		{ "mid2", 691.683, -4471.477, 662.986, -4450.485, -0.4, -0.4, 4.19, 3.39, 13 },
		{ "mid2", 586.639, -4543.859, 618.711, -4566.677, -0.4, -0.4, 2.96, 4.54, 14 },
		{ "mid2", 618.711, -4566.677, 648.013, -4592.959, -0.4, -0.4, 4.54, 6.55, 14 },
		{ "mid2", 648.013, -4592.959, 674.153, -4622.359, -0.4, -0.4, 6.55, 7.56, 14 },
		{ "mid2", 674.153, -4622.359, 679.521, -4629.955, -0.4, -0.4, 7.56, 7.616, 14 },
		{ "mid3", 158.204, -4436.987, 127.002, -4457.437, -2.7, -3.44, 0.8, 0.8, 15 },
		{ "mid3", 127.002, -4457.437, 97.522, -4480.299, -3.44, -4.35, 0.8, 0.8, 15 },
		{ "mid3", 97.522, -4480.299, 69.946, -4505.414, -4.35, -5.39, 0.8, 0.8, 15 },
		{ "mid3", 69.946, -4505.414, 44.455, -4532.653, -5.39, -7.03, 0.8, 0.8, 15 },
		{ "mid3", 44.455, -4532.653, 28.201, -4553.032, -7.03, -8.14, 0.8, 0.8, 15 },
		{ "mid3", 28.201, -4553.032, 52.158, -4569.19, -8.23, -8.23, 0.8, 0.8, 16 },
		{ "mid3", 52.158, -4569.19, 64.518, -4577.53, -7.9, -7.15, 0.8, 0.8, 16 },
		{ "mid3", 64.518, -4577.53, 76.865, -4585.858, -7.15, -6.03, 0.8, 0.8, 16 },
		{ "mid3", 76.865, -4585.858, 89.309, -4594.251, -6.03, -4.91, 0.8, 0.8, 16 },
		{ "mid3", 89.309, -4594.251, 101.744, -4602.644, -4.91, -3.78, 0.8, 0.8, 16 },
		{ "mid3", 101.744, -4602.644, 114.162, -4611.027, -3.78, -2.66, 0.8, 0.8, 16 },
		{ "mid4", 80.618, -4660.773, 68.176, -4652.376, -2.66, -3.78, 1.2, 1.2, 17 },
		{ "mid4", 68.176, -4652.376, 55.751, -4643.989, -3.78, -4.91, 1.2, 1.2, 17 },
		{ "mid4", 55.751, -4643.989, 43.315, -4635.601, -4.91, -6.03, 1.2, 1.2, 17 },
		{ "mid4", 43.315, -4635.601, 30.962, -4627.27, -6.03, -7.15, 1.2, 1.2, 17 },
		{ "mid4", 30.962, -4627.27, 18.602, -4618.93, -7.15, -7.9, 1.2, 1.2, 17 },
		{ "mid4", 18.602, -4618.93, -5.387, -4602.749, -8.23, -8.23, 1.2, 1.2, 17 },
		{ "mid4", -5.387, -4602.749, -16.853, -4622.943, -8.14, -9.17, 1.2, 1.2, 18 },
		{ "mid4", -16.853, -4622.943, -31.65, -4654.08, -9.17, -9.71, 1.2, 1.2, 18 },
		{ "mid4", -31.65, -4654.08, -44.113, -4686.204, -9.71, -9.85, 1.2, 1.2, 18 },
		{ "mid4", -44.113, -4686.204, -54.189, -4719.158, -9.85, -10.01, 1.2, 1.2, 18 },
		{ "mid4", -54.189, -4719.158, -61.821, -4752.772, -10.01, -9.23, 1.2, 1.2, 18 },
		{ "mid4", -61.821, -4752.772, -66.972, -4786.833, -9.23, -7.43, 1.2, 1.2, 18 },
		{ "mid4", -66.972, -4786.833, -69.6, -4821.147, -7.43, -6.4, 1.2, 1.2, 18 },
		{ "mid4", -69.6, -4821.147, -69.6, -4858.802, -6.4, -6.4, 1.2, 1.2, 18 },
		{ "mid4", -69.6, -4858.802, -66.611, -4896.152, -6.4, -7.52, 1.2, 1.2, 18 },
		{ "mid4", -66.611, -4896.152, -60.651, -4933.152, -7.52, -8.55, 1.2, 1.2, 18 },
		{ "mid4", -60.651, -4933.152, -51.779, -4969.542, -8.55, -8.48, 1.2, 1.2, 18 },
		{ "mid4", -51.779, -4969.542, -40.012, -5005.107, -8.48, -8.01, 1.2, 1.2, 18 },
		{ "mid4", -40.012, -5005.107, -25.459, -5039.646, -8.01, -7.26, 1.2, 1.2, 18 },
		{ "mid4", -25.459, -5039.646, -13.379, -5062.925, -7.26, -6.14, 1.2, 1.2, 18 },
		{ "mid4", -13.379, -5062.925, 23.773, -5039.718, -6.77, -6.77, 1.2, 1.2, 19 },
		{ "mid4", 23.773, -5039.718, 36.401, -5031.829, -6.57, -5.95, 1.2, 1.2, 19 },
		{ "mid4", 36.401, -5031.829, 49.12, -5023.88, -5.95, -4.91, 1.2, 1.2, 19 },
		{ "mid4", 49.12, -5023.88, 61.847, -5015.926, -4.91, -3.78, 1.2, 1.2, 19 },
		{ "mid4", 61.847, -5015.926, 74.567, -5007.986, -3.78, -2.66, 1.2, 1.2, 19 },
		{ "mid5", 106.353, -5058.874, 93.633, -5066.814, -2.66, -3.78, 1, 1, 20 },
		{ "mid5", 93.633, -5066.814, 80.92, -5074.76, -3.78, -4.91, 1, 1, 20 },
		{ "mid5", 80.92, -5074.76, 68.196, -5082.713, -4.91, -5.95, 1, 1, 20 },
		{ "mid5", 68.196, -5082.713, 55.567, -5090.602, -5.95, -6.57, 1, 1, 20 },
		{ "mid5", 55.567, -5090.602, 30.29, -5106.396, -6.77, -6.77, 1, 1, 20 },
		{ "mid5", 30.29, -5106.396, 18.395, -5113.821, -6.56, -6.14, 1, 1, 20 },
		{ "mid5", 18.395, -5113.821, 32.855, -5133.401, -6.14, -5.08, 1, 1, 21 },
		{ "mid5", 32.855, -5133.401, 56.086, -5160.315, -5.08, -3.81, 1, 1, 21 },
		{ "mid5", 56.086, -5160.315, 81.301, -5185.399, -3.81, -3.05, 1, 1, 21 },
		{ "mid5", 81.301, -5185.399, 108.317, -5208.523, -3.05, -2.45, 1, 1, 21 },
		{ "ne", 1196, -4870, 1173, -4870, -0.6, -0.6, 3.45, 4.09, 22 },
		{ "ne", 1173, -4870, 1170, -4870, -0.6, -0.6, 4.09, 4.09, 22 },
		{ "ne", 1170, -4870, 1170, -4960.62, -0.6, -0.6, 4.11, 4.11, 22 },
		{ "ne", 1170, -4960.62, 1170, -5001.913, -0.6, -0.6, 4, 3.86, 22 },
		{ "ne", 1170, -5001.913, 1165.368, -5044.54, -0.6, -0.6, 3.86, 3.85, 22 },
		{ "ne", 1165.368, -5044.54, 1151.342, -5086.218, -0.6, -0.6, 3.85, 4.11, 22 },
		{ "ne", 1151.342, -5086.218, 1128.695, -5123.912, -0.6, -0.6, 4.11, 4.59, 22 },
		{ "ne", 1128.695, -5123.912, 1098.478, -5155.871, -0.6, -0.6, 4.59, 5.22, 22 },
		{ "ne", 1098.478, -5155.871, 1062.104, -5180.583, -0.6, -0.6, 5.22, 5.94, 22 },
		{ "ne", 1062.104, -5180.583, 1021.281, -5196.917, -0.6, -0.6, 5.94, 6.7, 22 },
		{ "ne", 1021.281, -5196.917, 977.893, -5204.096, -0.6, -0.6, 6.7, 7.49, 22 },
		{ "ne", 977.893, -5204.096, 933.973, -5201.799, -0.6, -0.6, 7.49, 8.31, 22 },
		{ "ne", 933.973, -5201.799, 891.584, -5190.114, -0.6, -0.6, 8.31, 9.14, 22 },
		{ "ne", 891.584, -5190.114, 853.646, -5170.118, -0.6, -0.6, 9.14, 10.04, 22 },
		{ "ne", 853.646, -5170.118, 827.876, -5152.741, -0.6, -0.6, 10.04, 10.88, 22 },
		{ "ne", 827.87, -5152.737, 827.199, -5153.732, -0.6, -0.6, 10.88, 10.88, 22 },
		{ "ne", 827.199, -5153.732, 800.975, -5186.613, -0.6, -0.6, 10.88, 9.77, 22 },
		{ "ne", 800.975, -5186.613, 772.226, -5217.334, -0.6, -0.6, 9.77, 7.55, 22 },
		{ "ne", 772.226, -5217.334, 741.122, -5245.659, -0.6, -0.6, 7.55, 5.3, 22 },
		{ "ne", 741.122, -5245.659, 707.882, -5271.437, -0.6, -0.6, 5.3, 4.15, 22 },
		{ "ne", 707.882, -5271.437, 672.684, -5294.507, -0.6, -0.6, 4.15, 3.26, 22 },
		{ "en", 928.922, -4870, 926.628, -4899.953, 1.4, 1.4, 17.33, 17.48, 23 },
		{ "en", 926.628, -4899.953, 920.819, -4938.372, 1.4, 1.4, 17.48, 17.22, 23 },
		{ "en", 920.819, -4938.372, 912.211, -4976.278, 1.4, 1.4, 17.22, 16.64, 23 },
		{ "en", 912.211, -4976.278, 900.847, -5013.444, 1.4, 1.4, 16.64, 15.76, 23 },
		{ "en", 900.847, -5013.444, 886.79, -5049.68, 1.4, 1.4, 15.76, 13.96, 23 },
		{ "en", 886.79, -5049.68, 870.107, -5084.783, 1.4, 1.4, 13.96, 11.91, 23 },
		{ "en", 870.107, -5084.783, 850.896, -5118.621, 1.4, 1.4, 11.91, 10.88, 23 },
		{ "en", 850.896, -5118.621, 850.247, -5119.582, 1.4, 1.4, 10.88, 10.88, 23 },
		{ "en", 850.247, -5119.582, 874.214, -5135.742, 1.4, 1.4, 10.88, 10.04, 24 },
		{ "en", 874.214, -5135.742, 906.396, -5152.706, 1.4, 1.4, 10.04, 9.14, 24 },
		{ "en", 906.396, -5152.706, 940.407, -5162.081, 1.4, 1.4, 9.14, 8.31, 24 },
		{ "en", 940.407, -5162.081, 975.647, -5163.924, 1.4, 1.4, 8.31, 7.49, 24 },
		{ "en", 975.647, -5163.924, 1010.459, -5158.163, 1.4, 1.4, 7.49, 6.7, 24 },
		{ "en", 1010.459, -5158.163, 1043.216, -5145.057, 1.4, 1.4, 6.7, 5.94, 24 },
		{ "en", 1043.216, -5145.057, 1072.402, -5125.229, 1.4, 1.4, 5.94, 5.22, 24 },
		{ "en", 1118.8, -4870, 1108.4, -4870, 1.4, 1.4, 4.96, 5.74, 25 },
		{ "en", 1108.4, -4870, 1098, -4870, 1.4, 1.4, 5.74, 6.52, 25 },
		{ "en", 1098, -4870, 1087.6, -4870, 1.4, 1.4, 6.52, 7.3, 25 },
		{ "en", 1087.6, -4870, 1077.2, -4870, 1.4, 1.4, 7.3, 8.08, 25 },
		{ "en", 1077.2, -4870, 1066.8, -4870, 1.4, 1.4, 8.08, 8.86, 25 },
		{ "en", 1066.8, -4870, 1056.4, -4870, 1.4, 1.4, 8.86, 9.64, 25 },
		{ "en", 1056.4, -4870, 1046, -4870, 1.4, 1.4, 9.64, 10.42, 25 },
		{ "en", 1046, -4870, 1035.6, -4870, 1.4, 1.4, 10.42, 11.2, 25 },
		{ "en", 1035.6, -4870, 1025.2, -4870, 1.4, 1.4, 11.2, 11.96, 25 },
		{ "en", 1025.2, -4870, 1014.8, -4870, 1.4, 1.4, 11.96, 12.63, 25 },
		{ "en", 1014.8, -4870, 1004.4, -4870, 1.4, 1.4, 12.63, 13.27, 25 },
		{ "en", 1004.4, -4870, 994, -4870, 1.4, 1.4, 13.27, 13.89, 25 },
		{ "en", 994, -4870, 983.6, -4870, 1.4, 1.4, 13.89, 14.46, 25 },
		{ "en", 983.6, -4870, 973.2, -4870, 1.4, 1.4, 14.46, 15, 25 },
		{ "en", 973.2, -4870, 962.8, -4870, 1.4, 1.4, 15, 15.68, 25 },
		{ "en", 962.8, -4870, 952.4, -4870, 1.4, 1.4, 15.68, 16.46, 25 },
		{ "en", 952.4, -4870, 942, -4870, 1.4, 1.4, 16.46, 17.04, 25 },
		{ "en", 942, -4870, 928.922, -4870, 1.4, 1.4, 17.33, 17.33, 25 },
		{ "es", 928.896, -4810, 926.229, -4776.672, 1.2, 1.2, 17.33, 16.6, 26 },
		{ "es", 926.229, -4776.672, 919.509, -4734.952, 1.2, 1.2, 16.6, 15.8, 26 },
		{ "es", 919.509, -4734.952, 909.501, -4693.902, 1.2, 1.2, 15.8, 14.78, 26 },
		{ "es", 909.501, -4693.902, 896.228, -4653.787, 1.2, 1.2, 14.78, 13.25, 26 },
		{ "es", 896.228, -4653.787, 879.821, -4614.846, 1.2, 1.2, 13.25, 11.02, 26 },
		{ "es", 879.821, -4614.846, 860.356, -4577.337, 1.2, 1.2, 11.02, 9.9, 26 },
		{ "es", 860.356, -4577.337, 859.72, -4576.32, 1.2, 1.2, 9.9, 9.9, 26 },
		{ "es", 859.72, -4576.32, 884.255, -4560.986, 1.2, 1.2, 9.9, 9.06, 26 },
		{ "es", 884.255, -4560.986, 915.792, -4545.675, 1.2, 1.2, 9.06, 8.31, 26 },
		{ "es", 915.792, -4545.675, 948.819, -4537.627, 1.2, 1.2, 8.31, 7.56, 26 },
		{ "es", 948.819, -4537.627, 982.788, -4536.739, 1.2, 1.2, 7.56, 6.83, 26 },
		{ "es", 982.788, -4536.739, 1016.188, -4543.046, 1.2, 1.2, 6.83, 6.11, 26 },
		{ "es", 1016.188, -4543.046, 1047.498, -4556.272, 1.2, 1.2, 6.11, 5.42, 26 },
		{ "es", 1047.498, -4556.272, 1075.301, -4575.814, 1.2, 1.2, 5.42, 4.79, 26 },
		{ "es", 1118.8, -4810, 1108.4, -4810, 1.2, 1.2, 4.96, 5.74, 27 },
		{ "es", 1108.4, -4810, 1098, -4810, 1.2, 1.2, 5.74, 6.52, 27 },
		{ "es", 1098, -4810, 1087.6, -4810, 1.2, 1.2, 6.52, 7.3, 27 },
		{ "es", 1087.6, -4810, 1077.2, -4810, 1.2, 1.2, 7.3, 8.08, 27 },
		{ "es", 1077.2, -4810, 1066.8, -4810, 1.2, 1.2, 8.08, 8.86, 27 },
		{ "es", 1066.8, -4810, 1056.4, -4810, 1.2, 1.2, 8.86, 9.64, 27 },
		{ "es", 1056.4, -4810, 1046, -4810, 1.2, 1.2, 9.64, 10.42, 27 },
		{ "es", 1046, -4810, 1035.6, -4810, 1.2, 1.2, 10.42, 11.2, 27 },
		{ "es", 1035.6, -4810, 1025.2, -4810, 1.2, 1.2, 11.2, 11.96, 27 },
		{ "es", 1025.2, -4810, 1014.8, -4810, 1.2, 1.2, 11.96, 12.63, 27 },
		{ "es", 1014.8, -4810, 1004.4, -4810, 1.2, 1.2, 12.63, 13.27, 27 },
		{ "es", 1004.4, -4810, 994, -4810, 1.2, 1.2, 13.27, 13.89, 27 },
		{ "es", 994, -4810, 983.6, -4810, 1.2, 1.2, 13.89, 14.46, 27 },
		{ "es", 983.6, -4810, 973.2, -4810, 1.2, 1.2, 14.46, 15, 27 },
		{ "es", 973.2, -4810, 962.8, -4810, 1.2, 1.2, 15, 15.68, 27 },
		{ "es", 962.8, -4810, 952.4, -4810, 1.2, 1.2, 15.68, 16.46, 27 },
		{ "es", 952.4, -4810, 942, -4810, 1.2, 1.2, 16.46, 17.04, 27 },
		{ "es", 942, -4810, 928.896, -4810, 1.2, 1.2, 17.33, 17.33, 27 },
		{ "se", 1196, -4810, 1173, -4810, -0.4, -0.4, 3.45, 4.09, 28 },
		{ "se", 1173, -4810, 1170, -4810, -0.4, -0.4, 4.09, 4.09, 28 },
		{ "se", 1170, -4810, 1170, -4695.073, -0.4, -0.4, 4.09, 4.09, 28 },
		{ "se", 1165.589, -4653.85, 1152.238, -4613.462, -0.4, -0.4, 3.64, 3.85, 29 },
		{ "se", 1152.238, -4613.462, 1130.648, -4576.807, -0.4, -0.4, 3.85, 4.24, 29 },
		{ "se", 1130.648, -4576.807, 1101.799, -4545.546, -0.4, -0.4, 4.24, 4.79, 29 },
		{ "se", 1101.799, -4545.546, 1067.002, -4521.088, -0.4, -0.4, 4.79, 5.42, 29 },
		{ "se", 1067.002, -4521.088, 1027.812, -4504.534, -0.4, -0.4, 5.42, 6.11, 29 },
		{ "se", 1027.812, -4504.534, 986.012, -4496.641, -0.4, -0.4, 6.11, 6.83, 29 },
		{ "se", 986.012, -4496.641, 943.501, -4497.753, -0.4, -0.4, 6.83, 7.56, 29 },
		{ "se", 943.501, -4497.753, 902.168, -4507.825, -0.4, -0.4, 7.56, 8.31, 29 },
		{ "se", 902.168, -4507.825, 864.865, -4525.934, -0.4, -0.4, 8.31, 9.06, 29 },
		{ "se", 864.865, -4525.934, 838.52, -4542.4, -0.4, -0.4, 9.06, 9.9, 29 },
		{ "se", 838.52, -4542.4, 837.903, -4541.414, -0.4, -0.4, 9.9, 9.9, 29 },
		{ "se", 837.903, -4541.414, 814.055, -4509.121, -0.4, -0.4, 9.9, 8.84, 29 },
		{ "se", 814.055, -4509.121, 787.846, -4478.755, -0.4, -0.4, 8.84, 6.72, 29 },
		{ "se", 787.846, -4478.755, 759.421, -4450.479, -0.4, -0.4, 6.72, 5.19, 29 },
		{ "se", 759.421, -4450.479, 728.957, -4424.403, -0.4, -0.4, 5.19, 4.19, 29 },
		{ "se", 728.957, -4424.403, 696.574, -4400.715, -0.4, -0.4, 4.19, 3.39, 29 },
		{ "nw", -181.78, -4870, -171.75, -4870, -3.3, -4.05, 0.7, 0.7, 30 },
		{ "nw", -171.75, -4870, -161.71, -4870, -4.05, -4.8, 0.7, 0.7, 30 },
		{ "nw", -161.71, -4870, -151.67, -4870, -4.8, -5.56, 0.7, 0.7, 30 },
		{ "nw", -151.67, -4870, -141.64, -4870, -5.56, -6.12, 0.7, 0.7, 30 },
		{ "nw", -141.64, -4870, -128.896, -4870, -6.4, -6.4, 0.7, 0.7, 30 },
		{ "nw", -128.896, -4870, -126.229, -4903.328, -6.4, -7.52, 0.7, 0.7, 31 },
		{ "nw", -126.229, -4903.328, -119.509, -4945.048, -7.52, -8.55, 0.7, 0.7, 31 },
		{ "nw", -119.509, -4945.048, -109.501, -4986.098, -8.55, -8.48, 0.7, 0.7, 31 },
		{ "nw", -109.501, -4986.098, -96.228, -5026.213, -8.48, -8.01, 0.7, 0.7, 31 },
		{ "nw", -96.228, -5026.213, -79.821, -5065.154, -8.01, -7.26, 0.7, 0.7, 31 },
		{ "nw", -79.821, -5065.154, -60.356, -5102.663, -7.26, -6.14, 0.7, 0.7, 31 },
		{ "nw", -60.356, -5102.663, -59.721, -5103.678, -6.14, -6.14, 0.7, 0.7, 31 },
		{ "nw", -59.721, -5103.678, -69.82, -5109.99, -6.14, -6.14, 0.7, 0.7, 31 },
		{ "nw", -69.82, -5109.99, -78.22, -5115.24, -5.86, -5.31, 0.7, 0.7, 31 },
		{ "nw", -78.22, -5115.24, -86.62, -5120.49, -5.31, -4.48, 0.7, 0.7, 31 },
		{ "nw", -86.62, -5120.49, -95.02, -5125.74, -4.48, -3.53, 0.7, 0.7, 31 },
		{ "nw", -95.02, -5125.74, -103.42, -5130.99, -3.53, -2.59, 0.7, 0.7, 31 },
		{ "nw", -111.82, -5136.24, -120.22, -5141.49, -2.3, -2.3, 1.55, 2.49, 32 },
		{ "nw", -120.22, -5141.49, -128.615, -5146.737, -2.3, -2.3, 2.49, 3.43, 32 },
		{ "nw", -128.615, -5146.737, -137.025, -5151.987, -2.3, -2.3, 3.43, 2.75, 32 },
		{ "nw", -137.025, -5151.987, -145.43, -5157.24, -2.3, -2.3, 2.75, 1.88, 32 },
		{ "nw", -124.23, -5191.16, -115.835, -5185.913, -2.3, -2.3, 1.88, 2.75, 33 },
		{ "nw", -115.835, -5185.913, -107.425, -5180.663, -2.3, -2.3, 2.75, 3.43, 33 },
		{ "nw", -107.425, -5180.663, -99.02, -5175.41, -2.3, -2.3, 3.43, 2.49, 33 },
		{ "nw", -99.02, -5175.41, -90.62, -5170.16, -2.3, -2.3, 2.49, 1.55, 33 },
		{ "nw", -82.22, -5164.91, -73.82, -5159.66, -2.59, -3.53, 0.7, 0.7, 34 },
		{ "nw", -73.82, -5159.66, -65.42, -5154.41, -3.53, -4.48, 0.7, 0.7, 34 },
		{ "nw", -65.42, -5154.41, -57.02, -5149.16, -4.48, -5.31, 0.7, 0.7, 34 },
		{ "nw", -57.02, -5149.16, -48.62, -5143.91, -5.31, -5.86, 0.7, 0.7, 34 },
		{ "nw", -48.62, -5143.91, -38.521, -5137.598, -6.14, -6.14, 0.7, 0.7, 34 },
		{ "nw", -38.521, -5137.598, -37.903, -5138.586, -6.14, -6.14, 0.7, 0.7, 34 },
		{ "nw", -37.903, -5138.586, -14.055, -5170.879, -6.14, -5.08, 0.7, 0.7, 34 },
		{ "nw", -14.055, -5170.879, 12.154, -5201.245, -5.08, -3.81, 0.7, 0.7, 34 },
		{ "nw", 12.154, -5201.245, 40.579, -5229.521, -3.81, -3.05, 0.7, 0.7, 34 },
		{ "sw", 127.316, -4385.493, 92.118, -4408.563, -2.7, -3.44, 0.8, 0.8, 35 },
		{ "sw", 92.118, -4408.563, 58.878, -4434.341, -3.44, -4.35, 0.8, 0.8, 35 },
		{ "sw", 58.878, -4434.341, 27.774, -4462.666, -4.35, -5.39, 0.8, 0.8, 35 },
		{ "sw", 27.774, -4462.666, -0.975, -4493.387, -5.39, -7.03, 0.8, 0.8, 35 },
		{ "sw", -0.975, -4493.387, -27.199, -4526.268, -7.03, -8.14, 0.8, 0.8, 35 },
		{ "sw", -27.199, -4526.268, -27.875, -4527.27, -8.14, -8.14, 0.8, 0.8, 35 },
		{ "sw", -27.875, -4527.27, -37.743, -4520.611, -8.14, -8.42, 0.8, 0.8, 35 },
		{ "sw", -37.743, -4520.611, -45.958, -4515.068, -8.42, -8.97, 0.8, 0.8, 35 },
		{ "sw", -45.958, -4515.068, -54.178, -4509.528, -8.97, -9.62, 0.8, 0.8, 35 },
		{ "sw", -54.178, -4509.528, -87.025, -4487.364, -10.91, -11.35, 0.8, 0.8, 35 },
		{ "sw", -87.025, -4487.364, -95.245, -4481.834, -11.35, -11.78, 0.8, 0.8, 35 },
		{ "sw", -95.245, -4481.834, -119.868, -4465.218, -12.54, -12.85, 0.8, 0.8, 35 },
		{ "sw", -119.868, -4465.218, -128.088, -4459.678, -12.85, -13.1, 0.8, 0.8, 35 },
		{ "sw", -128.088, -4459.678, -150.795, -4444.355, -13.38, -13.4, 0.8, 0.8, 35 },
		{ "sw", -150.795, -4444.355, -151.126, -4441.41, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -151.126, -4441.41, -153.895, -4434.236, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -153.895, -4434.236, -158.393, -4427.999, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -158.393, -4427.999, -164.326, -4423.107, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -164.326, -4423.107, -171.306, -4419.88, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -171.306, -4419.88, -178.876, -4418.529, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -178.876, -4418.529, -186.542, -4419.142, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -186.542, -4419.142, -193.801, -4421.68, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -193.801, -4421.68, -200.178, -4425.976, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -200.178, -4425.976, -205.258, -4431.75, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -205.258, -4431.75, -208.707, -4438.623, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -208.707, -4438.623, -210.299, -4446.146, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -210.299, -4446.146, -209.931, -4453.827, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -209.931, -4453.827, -207.627, -4461.164, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -207.627, -4461.164, -203.537, -4467.676, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -203.537, -4467.676, -197.929, -4472.937, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -197.929, -4472.937, -191.17, -4476.604, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -191.17, -4476.604, -183.701, -4478.437, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -183.701, -4478.437, -176.012, -4478.315, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -176.012, -4478.315, -173.161, -4477.518, -13.4, -13.4, 0.8, 0.8, 36 },
		{ "sw", -173.161, -4477.518, -150.452, -4492.842, -13.4, -13.38, 0.8, 0.8, 37 },
		{ "sw", -150.452, -4492.842, -142.232, -4498.382, -13.1, -12.85, 0.8, 0.8, 37 },
		{ "sw", -142.232, -4498.382, -125.817, -4509.459, -12.85, -12.54, 0.8, 0.8, 37 },
		{ "sw", -125.817, -4509.459, -117.595, -4515.006, -12.18, -11.78, 0.8, 0.8, 37 },
		{ "sw", -117.595, -4515.006, -109.375, -4520.536, -11.78, -11.35, 0.8, 0.8, 37 },
		{ "sw", -109.375, -4520.536, -92.967, -4531.609, -11.35, -10.91, 0.8, 0.8, 37 },
		{ "sw", -92.967, -4531.609, -76.542, -4542.692, -10.47, -10.04, 0.8, 0.8, 37 },
		{ "sw", -76.542, -4542.692, -68.322, -4548.232, -9.62, -8.97, 0.8, 0.8, 37 },
		{ "sw", -68.322, -4548.232, -60.117, -4553.769, -8.97, -8.42, 0.8, 0.8, 37 },
		{ "sw", -60.117, -4553.769, -50.252, -4560.425, -8.42, -8.14, 0.8, 0.8, 37 },
		{ "sw", -50.252, -4560.425, -50.896, -4561.379, -8.14, -8.14, 0.8, 0.8, 37 },
		{ "sw", -50.896, -4561.379, -70.107, -4595.217, -8.14, -9.17, 0.8, 0.8, 37 },
		{ "sw", -70.107, -4595.217, -86.79, -4630.32, -9.17, -9.71, 0.8, 0.8, 37 },
		{ "sw", -86.79, -4630.32, -100.847, -4666.556, -9.71, -9.85, 0.8, 0.8, 37 },
		{ "sw", -100.847, -4666.556, -112.211, -4703.722, -9.85, -10.01, 0.8, 0.8, 37 },
		{ "sw", -112.211, -4703.722, -120.819, -4741.628, -10.01, -9.23, 0.8, 0.8, 37 },
		{ "sw", -120.819, -4741.628, -126.628, -4780.047, -9.23, -7.43, 0.8, 0.8, 37 },
		{ "sw", -126.628, -4780.047, -128.922, -4810, -7.43, -6.4, 0.8, 0.8, 37 },
		{ "sw", -128.922, -4810, -141.64, -4810, -6.4, -6.4, 0.8, 0.8, 38 },
		{ "sw", -141.64, -4810, -151.67, -4810, -6.12, -5.56, 0.8, 0.8, 38 },
		{ "sw", -151.67, -4810, -161.71, -4810, -5.56, -4.8, 0.8, 0.8, 38 },
		{ "sw", -161.71, -4810, -171.75, -4810, -4.8, -4.05, 0.8, 0.8, 38 },
		{ "sw", -171.75, -4810, -181.78, -4810, -4.05, -3.3, 0.8, 0.8, 38 },
		{ "sw", -181.78, -4810, -191.82, -4810, -3.3, -2.71, 0.8, 0.8, 38 },
	}
	-- THE MOUND: the island's plaza (radius r at y, its paving's top 0.6 over), its ring wall (r .. r + wall), the spiral
	-- ramp (rIn .. rOut) from azimuth a0 to a1 (ramp: azimuth, its top over the island's paving), the landing to a2
	ZB.mound = { c = V3(400, 0, -4840), r = 58, wall = 3, y = 6, rIn = 61, rOut = 85, side = 3, a0 = 200, a1 = 260, a2 = 275,
		ramp = { { 200, 0 }, { 205, 0.191 }, { 210, 0.573 }, { 215, 1.147 }, { 220, 1.72 }, { 225, 2.293 }, { 230, 2.867 }, { 235, 3.44 }, { 240, 4.013 }, { 245, 4.587 }, { 250, 5.16 }, { 255, 5.733 }, { 260, 6 } } }
	-- THE PIT: block, its ramp's way out (dx, dz), width, side walls, the ramp's pieces (radius from the circus' centre, top)
	ZB.pit = { block = "in4", dx = -0.99985, dz = 0.01745, w = 24, side = 2, ramp = { { 289.25, 0.8 }, { 279.25, 0.5 }, { 269.25, -0.1 }, { 259.25, -1.05 }, { 249.25, -2 }, { 239.25, -2.95 }, { 229.25, -3.9 }, { 219.25, -4.85 }, { 209.25, -5.8 }, { 199.25, -6.75 }, { 189.25, -7.35 }, { 179.25, -7.4 } } }
	-- THE KICKER: Chip Lane's crest (x, z) and the run-out's stripes past it: x0, z0, x1, z1, y (the deck's top), colour
	ZB.kicker = { lane = "JStarLaneNW", crest = { -116.96, -5163.04 }, marks = { { -127.35, -5157.73, -116.75, -5174.7, 1.704, "red" }, { -132.44, -5160.91, -121.84, -5177.87, 1.276, "white" }, { -137.53, -5164.09, -126.93, -5181.05, 0.75, "red" }, { -142.62, -5167.27, -132.02, -5184.23, 0.305, "white" }, { -147.7, -5170.45, -137.1, -5187.41, -0.052, "red" } } }
	-- the pavings: block, kind, triangles (x, z, x, z, x, z)
	ZB.pavings = {
		{ block = "island", kind = "square", tris = { { 375.53, -4934.63, 400.07, -4937.75, 423.65, -4934.86 }, { 375.53, -4934.63, 423.65, -4934.86, 445.89, -4926.31 }, { 375.53, -4934.63, 445.89, -4926.31, 465.42, -4912.65 }, { 375.53, -4934.63, 465.42, -4912.65, 481.12, -4894.59 }, { 375.53, -4934.63, 481.12, -4894.59, 491.42, -4874.72 }, { 375.53, -4934.63, 491.42, -4874.72, 496.93, -4852.93 }, { 375.53, -4934.63, 496.93, -4852.93, 497.32, -4830.46 }, { 375.53, -4934.63, 497.32, -4830.46, 492.57, -4808.49 }, { 375.53, -4934.63, 492.57, -4808.49, 483.01, -4788.34 }, { 375.53, -4934.63, 483.01, -4788.34, 467.29, -4769.1 }, { 375.53, -4934.63, 467.29, -4769.1, 447.39, -4754.51 }, { 375.53, -4934.63, 447.39, -4754.51, 424.47, -4745.37 }, { 375.53, -4934.63, 424.47, -4745.37, 399.93, -4742.25 }, { 375.53, -4934.63, 399.93, -4742.25, 376.35, -4745.14 }, { 375.53, -4934.63, 376.35, -4745.14, 354.11, -4753.69 }, { 375.53, -4934.63, 354.11, -4753.69, 334.58, -4767.35 }, { 375.53, -4934.63, 334.58, -4767.35, 318.88, -4785.41 }, { 375.53, -4934.63, 318.88, -4785.41, 308.58, -4805.28 }, { 375.53, -4934.63, 308.58, -4805.28, 303.07, -4827.07 }, { 375.53, -4934.63, 303.07, -4827.07, 302.68, -4849.54 }, { 375.53, -4934.63, 302.68, -4849.54, 307.43, -4871.51 }, { 375.53, -4934.63, 307.43, -4871.51, 316.99, -4891.66 }, { 375.53, -4934.63, 316.99, -4891.66, 332.71, -4910.9 }, { 332.71, -4910.9, 352.61, -4925.49, 375.53, -4934.63 } } },
		{ block = "in0", kind = "court", tris = { { 476.17, -4983.25, 440, -4997.14, 440, -5126.84 }, { 476.17, -4983.25, 440, -5126.84, 462.48, -5123.14 }, { 476.17, -4983.25, 462.48, -5123.14, 492.81, -5114.7 }, { 476.17, -4983.25, 492.81, -5114.7, 522.04, -5103.02 }, { 476.17, -4983.25, 522.04, -5103.02, 549.82, -5088.26 }, { 476.17, -4983.25, 549.82, -5088.26, 575.84, -5070.55 }, { 476.17, -4983.25, 575.84, -5070.55, 599.8, -5050.13 }, { 476.17, -4983.25, 599.8, -5050.13, 621.4, -5027.24 }, { 476.17, -4983.25, 621.4, -5027.24, 622.26, -5026.1 }, { 476.17, -4983.25, 622.26, -5026.1, 617.02, -5022.56 }, { 476.17, -4983.25, 617.02, -5022.56, 601.26, -5011.94 }, { 476.17, -4983.25, 601.26, -5011.94, 585.52, -5001.31 }, { 476.17, -4983.25, 585.52, -5001.31, 569.76, -4990.7 }, { 476.17, -4983.25, 569.76, -4990.7, 554, -4980.07 }, { 476.17, -4983.25, 554, -4980.07, 538.26, -4969.44 }, { 476.17, -4983.25, 538.26, -4969.44, 522.5, -4958.82 }, { 522.5, -4958.82, 514.67, -4953.54, 508.56, -4960.57 }, { 522.5, -4958.82, 508.56, -4960.57, 476.17, -4983.25 } } },
		{ block = "in2", kind = "court", tris = { { 511.69, -4722.3, 518.47, -4730.6, 526.58, -4725.53 }, { 511.69, -4722.3, 526.58, -4725.53, 558.8, -4705.39 }, { 511.69, -4722.3, 558.8, -4705.39, 574.92, -4695.33 }, { 511.69, -4722.3, 574.92, -4695.33, 591.03, -4685.26 }, { 511.69, -4722.3, 591.03, -4685.26, 623.25, -4665.12 }, { 511.69, -4722.3, 623.25, -4665.12, 628.56, -4661.8 }, { 511.69, -4722.3, 628.56, -4661.8, 627.09, -4659.72 }, { 511.69, -4722.3, 627.09, -4659.72, 605.43, -4635.36 }, { 511.69, -4722.3, 605.43, -4635.36, 581.17, -4613.6 }, { 511.69, -4722.3, 581.17, -4613.6, 554.6, -4594.7 }, { 511.69, -4722.3, 554.6, -4594.7, 526.09, -4578.9 }, { 511.69, -4722.3, 526.09, -4578.9, 495.99, -4566.39 }, { 511.69, -4722.3, 495.99, -4566.39, 464.68, -4557.35 }, { 511.69, -4722.3, 464.68, -4557.35, 440, -4553.15 }, { 440, -4553.15, 440, -4682.83, 440.63, -4682.91 }, { 440, -4553.15, 440.63, -4682.91, 478.67, -4698.09 }, { 440, -4553.15, 478.67, -4698.09, 511.69, -4722.3 } } },
		{ block = "in3", kind = "court", tris = { { 323.83, -4696.75, 360, -4682.86, 360, -4553.16 }, { 323.83, -4696.75, 360, -4553.16, 337.52, -4556.86 }, { 323.83, -4696.75, 337.52, -4556.86, 307.19, -4565.3 }, { 323.83, -4696.75, 307.19, -4565.3, 277.96, -4576.98 }, { 323.83, -4696.75, 277.96, -4576.98, 250.18, -4591.74 }, { 323.83, -4696.75, 250.18, -4591.74, 224.16, -4609.45 }, { 323.83, -4696.75, 224.16, -4609.45, 200.2, -4629.87 }, { 323.83, -4696.75, 200.2, -4629.87, 178.6, -4652.76 }, { 323.83, -4696.75, 178.6, -4652.76, 177.74, -4653.9 }, { 323.83, -4696.75, 177.74, -4653.9, 182.98, -4657.44 }, { 323.83, -4696.75, 182.98, -4657.44, 198.74, -4668.06 }, { 323.83, -4696.75, 198.74, -4668.06, 214.48, -4678.69 }, { 323.83, -4696.75, 214.48, -4678.69, 230.24, -4689.3 }, { 323.83, -4696.75, 230.24, -4689.3, 246, -4699.93 }, { 323.83, -4696.75, 246, -4699.93, 261.74, -4710.56 }, { 323.83, -4696.75, 261.74, -4710.56, 277.5, -4721.18 }, { 277.5, -4721.18, 285.33, -4726.46, 291.44, -4719.43 }, { 277.5, -4721.18, 291.44, -4719.43, 323.83, -4696.75 } } },
		{ block = "in4", kind = "carpark", tris = { { 248.36, -4782.4, 251.62, -4776.1, 243.96, -4770.92 }, { 248.36, -4782.4, 243.96, -4770.92, 228.2, -4760.3 }, { 248.36, -4782.4, 228.2, -4760.3, 212.44, -4749.67 }, { 248.36, -4782.4, 212.44, -4749.67, 196.7, -4739.06 }, { 248.36, -4782.4, 196.7, -4739.06, 180.94, -4728.43 }, { 248.36, -4782.4, 180.94, -4728.43, 165.18, -4717.8 }, { 248.36, -4782.4, 165.18, -4717.8, 149.44, -4707.18 }, { 248.36, -4782.4, 149.44, -4707.18, 144.45, -4703.82 }, { 248.36, -4782.4, 144.45, -4703.82, 140.9, -4709.87 }, { 248.36, -4782.4, 140.9, -4709.87, 126.41, -4744.01 }, { 248.36, -4782.4, 126.41, -4744.01, 116.4, -4779.71 }, { 248.36, -4782.4, 116.4, -4779.71, 111.02, -4816.41 }, { 248.36, -4782.4, 111.02, -4816.41, 110.37, -4853.48 }, { 248.36, -4782.4, 110.37, -4853.48, 114.46, -4890.34 }, { 248.36, -4782.4, 114.46, -4890.34, 123.24, -4926.38 }, { 248.36, -4782.4, 123.24, -4926.38, 136.52, -4961 }, { 248.36, -4782.4, 136.52, -4961, 139.85, -4967.18 }, { 248.36, -4782.4, 139.85, -4967.18, 144.95, -4964 }, { 248.36, -4782.4, 144.95, -4964, 177.17, -4943.86 }, { 248.36, -4782.4, 177.17, -4943.86, 193.3, -4933.79 }, { 248.36, -4782.4, 193.3, -4933.79, 209.4, -4923.73 }, { 241.62, -4903.59, 249.48, -4898.68, 246.45, -4892.27 }, { 209.4, -4923.73, 241.62, -4903.59, 246.45, -4892.27 }, { 209.4, -4923.73, 246.45, -4892.27, 238.56, -4855.84 }, { 209.4, -4923.73, 238.56, -4855.84, 239.21, -4818.55 }, { 209.4, -4923.73, 239.21, -4818.55, 248.36, -4782.4 } } },
		{ block = "in5", kind = "court", tris = { { 288.31, -4957.7, 281.53, -4949.4, 273.42, -4954.47 }, { 288.31, -4957.7, 273.42, -4954.47, 241.2, -4974.61 }, { 288.31, -4957.7, 241.2, -4974.61, 225.08, -4984.67 }, { 288.31, -4957.7, 225.08, -4984.67, 208.97, -4994.74 }, { 288.31, -4957.7, 208.97, -4994.74, 176.75, -5014.88 }, { 288.31, -4957.7, 176.75, -5014.88, 171.44, -5018.2 }, { 288.31, -4957.7, 171.44, -5018.2, 172.91, -5020.28 }, { 288.31, -4957.7, 172.91, -5020.28, 194.57, -5044.64 }, { 288.31, -4957.7, 194.57, -5044.64, 218.83, -5066.4 }, { 288.31, -4957.7, 218.83, -5066.4, 245.4, -5085.3 }, { 288.31, -4957.7, 245.4, -5085.3, 273.91, -5101.1 }, { 288.31, -4957.7, 273.91, -5101.1, 304.01, -5113.61 }, { 288.31, -4957.7, 304.01, -5113.61, 335.32, -5122.65 }, { 288.31, -4957.7, 335.32, -5122.65, 360, -5126.85 }, { 360, -5126.85, 360, -4997.17, 359.37, -4997.09 }, { 360, -5126.85, 359.37, -4997.09, 321.33, -4981.91 }, { 360, -5126.85, 321.33, -4981.91, 288.31, -4957.7 } } },
		{ block = "mid0", kind = "court", tris = { { 475.44, -5181.82, 440, -5187.65, 440, -5307.98 }, { 475.44, -5181.82, 440, -5307.98, 467.19, -5305.15 }, { 475.44, -5181.82, 467.19, -5305.15, 503.87, -5298.36 }, { 475.44, -5181.82, 503.87, -5298.36, 539.89, -5288.68 }, { 475.44, -5181.82, 539.89, -5288.68, 575.04, -5276.18 }, { 475.44, -5181.82, 575.04, -5276.18, 609.06, -5260.91 }, { 475.44, -5181.82, 609.06, -5260.91, 641.8, -5243.01 }, { 475.44, -5181.82, 641.8, -5243.01, 673, -5222.56 }, { 475.44, -5181.82, 673, -5222.56, 702.48, -5199.7 }, { 475.44, -5181.82, 702.48, -5199.7, 730.05, -5174.59 }, { 475.44, -5181.82, 730.05, -5174.59, 755.55, -5147.35 }, { 475.44, -5181.82, 755.55, -5147.35, 771.8, -5126.97 }, { 475.44, -5181.82, 771.8, -5126.97, 747.84, -5110.81 }, { 747.84, -5110.81, 735.48, -5102.47, 723.14, -5094.14 }, { 747.84, -5110.81, 723.14, -5094.14, 710.69, -5085.75 }, { 710.69, -5085.75, 685.84, -5068.97, 673.4, -5060.6 }, { 747.84, -5110.81, 710.69, -5085.75, 673.4, -5060.6 }, { 747.84, -5110.81, 673.4, -5060.6, 672.08, -5059.7 }, { 747.84, -5110.81, 672.08, -5059.7, 667.28, -5066.04 }, { 747.84, -5110.81, 667.28, -5066.04, 641.2, -5093.67 }, { 747.84, -5110.81, 641.2, -5093.67, 612.28, -5118.33 }, { 747.84, -5110.81, 612.28, -5118.33, 580.86, -5139.7 }, { 747.84, -5110.81, 580.86, -5139.7, 547.32, -5157.54 }, { 747.84, -5110.81, 547.32, -5157.54, 512.03, -5171.62 }, { 747.84, -5110.81, 512.03, -5171.62, 475.44, -5181.82 } } },
		{ block = "mid1", kind = "carpark", tris = { { 712.82, -4997.11, 705.4, -5009.81, 706.94, -5010.84 }, { 712.82, -4997.11, 706.94, -5010.84, 719.38, -5019.23 }, { 712.82, -4997.11, 719.38, -5019.23, 744.25, -5036.01 }, { 712.82, -4997.11, 744.25, -5036.01, 756.69, -5044.4 }, { 712.82, -4997.11, 756.69, -5044.4, 769.04, -5052.73 }, { 712.82, -4997.11, 769.04, -5052.73, 781.4, -5061.07 }, { 712.82, -4997.11, 781.4, -5061.07, 805.39, -5077.25 }, { 712.82, -4997.11, 805.39, -5077.25, 816.85, -5057.06 }, { 712.82, -4997.11, 816.85, -5057.06, 831.65, -5025.92 }, { 712.82, -4997.11, 831.65, -5025.92, 844.11, -4993.8 }, { 712.82, -4997.11, 844.11, -4993.8, 854.19, -4960.84 }, { 712.82, -4997.11, 854.19, -4960.84, 861.82, -4927.23 }, { 712.82, -4997.11, 861.82, -4927.23, 866.97, -4893.17 }, { 712.82, -4997.11, 866.97, -4893.17, 869.6, -4858.85 }, { 712.82, -4997.11, 869.6, -4858.85, 869.6, -4821.2 }, { 712.82, -4997.11, 869.6, -4821.2, 866.61, -4783.85 }, { 712.82, -4997.11, 866.61, -4783.85, 860.65, -4746.85 }, { 712.82, -4997.11, 860.65, -4746.85, 851.78, -4710.46 }, { 851.78, -4710.46, 840.01, -4674.89, 825.46, -4640.35 }, { 851.78, -4710.46, 825.46, -4640.35, 813.38, -4617.07 }, { 851.78, -4710.46, 813.38, -4617.07, 801.49, -4624.5 }, { 851.78, -4710.46, 801.49, -4624.5, 788.87, -4632.38 }, { 851.78, -4710.46, 788.87, -4632.38, 776.23, -4640.28 }, { 851.78, -4710.46, 776.23, -4640.28, 763.6, -4648.17 }, { 851.78, -4710.46, 763.6, -4648.17, 738.15, -4664.07 }, { 851.78, -4710.46, 738.15, -4664.07, 725.43, -4672.01 }, { 851.78, -4710.46, 725.43, -4672.01, 711.13, -4680.95 }, { 851.78, -4710.46, 711.13, -4680.95, 718.12, -4693.92 }, { 851.78, -4710.46, 718.12, -4693.92, 734.16, -4735.7 }, { 851.78, -4710.46, 734.16, -4735.7, 744.74, -4779.22 }, { 851.78, -4710.46, 744.74, -4779.22, 749.69, -4823.72 }, { 851.78, -4710.46, 749.69, -4823.72, 748.9, -4868.49 }, { 851.78, -4710.46, 748.9, -4868.49, 742.4, -4912.79 }, { 851.78, -4710.46, 742.4, -4912.79, 730.33, -4955.89 }, { 851.78, -4710.46, 730.33, -4955.89, 712.82, -4997.11 } } },
		{ block = "mid2", kind = "yard", tris = { { 674.15, -4622.36, 679.52, -4629.95, 693.65, -4621.13 }, { 674.15, -4622.36, 693.65, -4621.13, 706.37, -4613.19 }, { 674.15, -4622.36, 706.37, -4613.19, 731.8, -4597.29 }, { 674.15, -4622.36, 731.8, -4597.29, 744.43, -4589.4 }, { 674.15, -4622.36, 744.43, -4589.4, 757.07, -4581.5 }, { 674.15, -4622.36, 757.07, -4581.5, 769.71, -4573.6 }, { 674.15, -4622.36, 769.71, -4573.6, 781.6, -4566.18 }, { 674.15, -4622.36, 781.6, -4566.18, 767.14, -4546.6 }, { 674.15, -4622.36, 767.14, -4546.6, 743.91, -4519.68 }, { 674.15, -4622.36, 743.91, -4519.68, 718.7, -4494.6 }, { 674.15, -4622.36, 718.7, -4494.6, 691.68, -4471.48 }, { 674.15, -4622.36, 691.68, -4471.48, 662.99, -4450.49 }, { 674.15, -4622.36, 662.99, -4450.49, 632.78, -4431.72 }, { 674.15, -4622.36, 632.78, -4431.72, 601.22, -4415.29 }, { 674.15, -4622.36, 601.22, -4415.29, 568.55, -4401.28 }, { 674.15, -4622.36, 568.55, -4401.28, 534.89, -4389.8 }, { 674.15, -4622.36, 534.89, -4389.8, 500.46, -4380.89 }, { 674.15, -4622.36, 500.46, -4380.89, 465.46, -4374.61 }, { 465.46, -4374.61, 440, -4372, 440, -4492.28 }, { 465.46, -4374.61, 440, -4492.28, 478.08, -4498.77 }, { 465.46, -4374.61, 478.08, -4498.77, 515.89, -4509.69 }, { 465.46, -4374.61, 515.89, -4509.69, 552.23, -4524.78 }, { 465.46, -4374.61, 552.23, -4524.78, 586.64, -4543.86 }, { 465.46, -4374.61, 586.64, -4543.86, 618.71, -4566.68 }, { 465.46, -4374.61, 618.71, -4566.68, 648.01, -4592.96 }, { 465.46, -4374.61, 648.01, -4592.96, 674.15, -4622.36 } } },
		{ block = "mid3", kind = "court", tris = { { 324.56, -4498.18, 360, -4492.35, 360, -4372.02 }, { 324.56, -4498.18, 360, -4372.02, 332.81, -4374.85 }, { 324.56, -4498.18, 332.81, -4374.85, 296.13, -4381.64 }, { 324.56, -4498.18, 296.13, -4381.64, 260.11, -4391.32 }, { 324.56, -4498.18, 260.11, -4391.32, 224.96, -4403.82 }, { 324.56, -4498.18, 224.96, -4403.82, 190.94, -4419.09 }, { 324.56, -4498.18, 190.94, -4419.09, 158.2, -4436.99 }, { 324.56, -4498.18, 158.2, -4436.99, 127, -4457.44 }, { 324.56, -4498.18, 127, -4457.44, 97.52, -4480.3 }, { 324.56, -4498.18, 97.52, -4480.3, 69.95, -4505.41 }, { 324.56, -4498.18, 69.95, -4505.41, 44.45, -4532.65 }, { 324.56, -4498.18, 44.45, -4532.65, 28.2, -4553.03 }, { 324.56, -4498.18, 28.2, -4553.03, 52.16, -4569.19 }, { 52.16, -4569.19, 64.52, -4577.53, 76.86, -4585.86 }, { 52.16, -4569.19, 76.86, -4585.86, 89.31, -4594.25 }, { 89.31, -4594.25, 114.16, -4611.03, 126.6, -4619.41 }, { 52.16, -4569.19, 89.31, -4594.25, 126.6, -4619.41 }, { 126.6, -4619.41, 127.92, -4620.3, 132.72, -4613.96 }, { 52.16, -4569.19, 126.6, -4619.41, 132.72, -4613.96 }, { 52.16, -4569.19, 132.72, -4613.96, 158.8, -4586.33 }, { 52.16, -4569.19, 158.8, -4586.33, 187.72, -4561.67 }, { 52.16, -4569.19, 187.72, -4561.67, 219.14, -4540.3 }, { 52.16, -4569.19, 219.14, -4540.3, 252.68, -4522.46 }, { 52.16, -4569.19, 252.68, -4522.46, 287.97, -4508.38 }, { 52.16, -4569.19, 287.97, -4508.38, 324.56, -4498.18 } } },
		{ block = "mid4", kind = "court", tris = { { 87.18, -4682.89, 94.6, -4670.2, 93.06, -4669.15 }, { 87.18, -4682.89, 93.06, -4669.15, 80.62, -4660.77 }, { 87.18, -4682.89, 80.62, -4660.77, 55.75, -4643.99 }, { 87.18, -4682.89, 55.75, -4643.99, 43.31, -4635.6 }, { 87.18, -4682.89, 43.31, -4635.6, 30.96, -4627.27 }, { 87.18, -4682.89, 30.96, -4627.27, 18.6, -4618.93 }, { 87.18, -4682.89, 18.6, -4618.93, -5.39, -4602.75 }, { 87.18, -4682.89, -5.39, -4602.75, -16.85, -4622.94 }, { 87.18, -4682.89, -16.85, -4622.94, -31.65, -4654.08 }, { 87.18, -4682.89, -31.65, -4654.08, -44.11, -4686.2 }, { 87.18, -4682.89, -44.11, -4686.2, -54.19, -4719.16 }, { 87.18, -4682.89, -54.19, -4719.16, -61.82, -4752.77 }, { 87.18, -4682.89, -61.82, -4752.77, -66.97, -4786.83 }, { 87.18, -4682.89, -66.97, -4786.83, -69.6, -4821.15 }, { 87.18, -4682.89, -69.6, -4821.15, -69.6, -4858.8 }, { 87.18, -4682.89, -69.6, -4858.8, -66.61, -4896.15 }, { 87.18, -4682.89, -66.61, -4896.15, -60.65, -4933.15 }, { 87.18, -4682.89, -60.65, -4933.15, -51.78, -4969.54 }, { -51.78, -4969.54, -40.01, -5005.11, -25.46, -5039.65 }, { -51.78, -4969.54, -25.46, -5039.65, -13.38, -5062.93 }, { -51.78, -4969.54, -13.38, -5062.93, -1.49, -5055.5 }, { -51.78, -4969.54, -1.49, -5055.5, 11.13, -5047.62 }, { -51.78, -4969.54, 11.13, -5047.62, 23.77, -5039.72 }, { -51.78, -4969.54, 23.77, -5039.72, 36.4, -5031.83 }, { -51.78, -4969.54, 36.4, -5031.83, 61.85, -5015.93 }, { -51.78, -4969.54, 61.85, -5015.93, 74.57, -5007.99 }, { -51.78, -4969.54, 74.57, -5007.99, 88.87, -4999.05 }, { -51.78, -4969.54, 88.87, -4999.05, 81.88, -4986.08 }, { -51.78, -4969.54, 81.88, -4986.08, 65.84, -4944.3 }, { -51.78, -4969.54, 65.84, -4944.3, 55.26, -4900.78 }, { -51.78, -4969.54, 55.26, -4900.78, 50.31, -4856.28 }, { -51.78, -4969.54, 50.31, -4856.28, 51.1, -4811.51 }, { -51.78, -4969.54, 51.1, -4811.51, 57.6, -4767.21 }, { -51.78, -4969.54, 57.6, -4767.21, 69.67, -4724.11 }, { -51.78, -4969.54, 69.67, -4724.11, 87.18, -4682.89 } } },
		{ block = "ne", kind = "carpark", tris = { { 475.77, -5364.57, 440, -5368.31, 440, -5440 }, { 475.77, -5364.57, 440, -5440, 1270, -5440 }, { 1270, -5440, 1270, -4870, 1170, -4870 }, { 1270, -5440, 1170, -4870, 1170, -5001.91 }, { 1270, -5440, 1170, -5001.91, 1165.37, -5044.54 }, { 1270, -5440, 1165.37, -5044.54, 1151.34, -5086.22 }, { 1270, -5440, 1151.34, -5086.22, 1128.69, -5123.91 }, { 1270, -5440, 1128.69, -5123.91, 1098.48, -5155.87 }, { 1270, -5440, 1098.48, -5155.87, 1062.1, -5180.58 }, { 1270, -5440, 1062.1, -5180.58, 1021.28, -5196.92 }, { 1270, -5440, 1021.28, -5196.92, 977.89, -5204.1 }, { 1270, -5440, 977.89, -5204.1, 933.97, -5201.8 }, { 1270, -5440, 933.97, -5201.8, 891.58, -5190.11 }, { 1270, -5440, 891.58, -5190.11, 853.65, -5170.12 }, { 853.65, -5170.12, 827.88, -5152.74, 827.2, -5153.73 }, { 1270, -5440, 853.65, -5170.12, 827.2, -5153.73 }, { 1270, -5440, 827.2, -5153.73, 800.97, -5186.61 }, { 1270, -5440, 800.97, -5186.61, 772.23, -5217.33 }, { 1270, -5440, 772.23, -5217.33, 741.12, -5245.66 }, { 1270, -5440, 741.12, -5245.66, 707.88, -5271.44 }, { 1270, -5440, 707.88, -5271.44, 672.68, -5294.51 }, { 1270, -5440, 672.68, -5294.51, 635.78, -5314.69 }, { 1270, -5440, 635.78, -5314.69, 597.4, -5331.9 }, { 1270, -5440, 597.4, -5331.9, 557.75, -5346 }, { 1270, -5440, 557.75, -5346, 517.13, -5356.92 }, { 1270, -5440, 517.13, -5356.92, 475.77, -5364.57 } } },
		{ block = "en", kind = "court", tris = { { 1130, -4870, 928.92, -4870, 926.63, -4899.95 }, { 1130, -4870, 926.63, -4899.95, 920.82, -4938.37 }, { 1130, -4870, 920.82, -4938.37, 912.21, -4976.28 }, { 1130, -4870, 912.21, -4976.28, 900.85, -5013.44 }, { 1130, -4870, 900.85, -5013.44, 886.79, -5049.68 }, { 1130, -4870, 886.79, -5049.68, 870.11, -5084.78 }, { 1130, -4870, 870.11, -5084.78, 850.9, -5118.62 }, { 1130, -4870, 850.9, -5118.62, 850.25, -5119.58 }, { 1130, -4870, 850.25, -5119.58, 874.21, -5135.74 }, { 1130, -4870, 874.21, -5135.74, 906.4, -5152.71 }, { 1130, -4870, 906.4, -5152.71, 940.41, -5162.08 }, { 1130, -4870, 940.41, -5162.08, 975.65, -5163.92 }, { 1130, -4870, 975.65, -5163.92, 1010.46, -5158.16 }, { 1130, -4870, 1010.46, -5158.16, 1043.22, -5145.06 }, { 1130, -4870, 1043.22, -5145.06, 1072.4, -5125.23 }, { 1130, -4870, 1072.4, -5125.23, 1096.65, -5099.59 }, { 1130, -4870, 1096.65, -5099.59, 1114.82, -5069.34 }, { 1130, -4870, 1114.82, -5069.34, 1126.07, -5035.9 }, { 1126.07, -5035.9, 1130, -4999.75, 1130, -4870 } } },
		{ block = "se", kind = "carpark", tris = { { 837.9, -4541.41, 838.52, -4542.4, 864.87, -4525.93 }, { 814.06, -4509.12, 837.9, -4541.41, 864.87, -4525.93 }, { 787.85, -4478.76, 814.06, -4509.12, 864.87, -4525.93 }, { 759.42, -4450.48, 787.85, -4478.76, 864.87, -4525.93 }, { 728.96, -4424.4, 759.42, -4450.48, 864.87, -4525.93 }, { 728.96, -4424.4, 864.87, -4525.93, 902.17, -4507.82 }, { 696.57, -4400.71, 728.96, -4424.4, 902.17, -4507.82 }, { 662.5, -4379.56, 696.57, -4400.71, 902.17, -4507.82 }, { 662.5, -4379.56, 902.17, -4507.82, 943.5, -4497.75 }, { 626.94, -4361.03, 662.5, -4379.56, 943.5, -4497.75 }, { 626.94, -4361.03, 943.5, -4497.75, 986.01, -4496.64 }, { 590.09, -4345.24, 626.94, -4361.03, 986.01, -4496.64 }, { 590.09, -4345.24, 986.01, -4496.64, 1027.81, -4504.53 }, { 1170, -4695.07, 1170, -4810, 1270, -4810 }, { 1165.59, -4653.85, 1170, -4695.07, 1270, -4810 }, { 1152.24, -4613.46, 1165.59, -4653.85, 1270, -4810 }, { 1130.65, -4576.81, 1152.24, -4613.46, 1270, -4810 }, { 1130.65, -4576.81, 1270, -4810, 1270, -4230 }, { 1101.8, -4545.55, 1130.65, -4576.81, 1270, -4230 }, { 1067, -4521.09, 1101.8, -4545.55, 1270, -4230 }, { 1027.81, -4504.53, 1067, -4521.09, 1270, -4230 }, { 590.09, -4345.24, 1027.81, -4504.53, 1270, -4230 }, { 552.11, -4332.28, 590.09, -4345.24, 1270, -4230 }, { 513.3, -4322.23, 552.11, -4332.28, 1270, -4230 }, { 473.82, -4315.15, 513.3, -4322.23, 1270, -4230 }, { 440, -4311.68, 473.82, -4315.15, 1270, -4230 }, { 1270, -4230, 440, -4230, 440, -4311.68 } } },
		{ block = "nw", kind = "court", tris = { { -37.9, -5138.59, -38.52, -5137.6, -40.22, -5138.66 }, { -14.06, -5170.88, -37.9, -5138.59, -40.22, -5138.66 }, { -14.06, -5170.88, -40.22, -5138.66, -107.42, -5180.66 }, { 12.15, -5201.24, -14.06, -5170.88, -107.42, -5180.66 }, { 40.58, -5229.52, 12.15, -5201.24, -107.42, -5180.66 }, { 71.04, -5255.6, 40.58, -5229.52, -107.42, -5180.66 }, { 103.43, -5279.29, 71.04, -5255.6, -107.42, -5180.66 }, { 137.5, -5300.44, 103.43, -5279.29, -107.42, -5180.66 }, { 173.06, -5318.97, 137.5, -5300.44, -107.42, -5180.66 }, { 173.06, -5318.97, -107.42, -5180.66, -115.83, -5185.91 }, { 173.06, -5318.97, -115.83, -5185.91, -132.64, -5196.41 }, { 209.91, -5334.76, 173.06, -5318.97, -132.64, -5196.41 }, { 209.91, -5334.76, -132.64, -5196.41, -141.04, -5201.65 }, { 209.91, -5334.76, -141.04, -5201.65, -164.26, -5216.17 }, { 247.89, -5347.72, 209.91, -5334.76, -164.26, -5216.17 }, { 247.89, -5347.72, -164.26, -5216.17, -164.69, -5219.1 }, { 247.89, -5347.72, -164.69, -5219.1, -167.71, -5226.17 }, { 247.89, -5347.72, -167.71, -5226.17, -172.42, -5232.25 }, { 247.89, -5347.72, -172.42, -5232.25, -178.52, -5236.93 }, { 247.89, -5347.72, -178.52, -5236.93, -185.61, -5239.92 }, { 286.7, -5357.77, 247.89, -5347.72, -185.61, -5239.92 }, { 286.7, -5357.77, -185.61, -5239.92, -193.22, -5241 }, { 286.7, -5357.77, -193.22, -5241, -200.86, -5240.12 }, { -188.28, -5181.35, -185.46, -5182.25, -162.22, -5167.73 }, { -195.96, -5180.96, -188.28, -5181.35, -162.22, -5167.73 }, { -203.49, -5182.54, -195.96, -5180.96, -162.22, -5167.73 }, { -203.49, -5182.54, -162.22, -5167.73, -153.82, -5162.49 }, { -203.49, -5182.54, -153.82, -5162.49, -137.03, -5151.99 }, { -203.49, -5182.54, -137.03, -5151.99, -128.62, -5146.74 }, { -203.49, -5182.54, -128.62, -5146.74, -61.42, -5104.74 }, { -210.37, -5185.97, -203.49, -5182.54, -61.42, -5104.74 }, { -210.37, -5185.97, -61.42, -5104.74, -59.72, -5103.68 }, { -210.37, -5185.97, -59.72, -5103.68, -60.36, -5102.66 }, { -210.37, -5185.97, -60.36, -5102.66, -79.82, -5065.15 }, { -216.16, -5191.03, -210.37, -5185.97, -79.82, -5065.15 }, { -216.16, -5191.03, -79.82, -5065.15, -96.23, -5026.21 }, { -216.16, -5191.03, -96.23, -5026.21, -109.5, -4986.1 }, { -220.47, -5197.4, -216.16, -5191.03, -109.5, -4986.1 }, { -220.47, -5197.4, -109.5, -4986.1, -119.51, -4945.05 }, { -220.47, -5197.4, -119.51, -4945.05, -126.23, -4903.33 }, { -223.03, -5204.65, -220.47, -5197.4, -126.23, -4903.33 }, { -223.03, -5204.65, -126.23, -4903.33, -128.9, -4870 }, { -223.03, -5204.65, -128.9, -4870, -270, -4870 }, { -223.66, -5212.31, -223.03, -5204.65, -270, -4870 }, { -223.66, -5212.31, -270, -4870, -270, -5440 }, { -222.33, -5219.89, -223.66, -5212.31, -270, -5440 }, { -219.13, -5226.88, -222.33, -5219.89, -270, -5440 }, { -214.25, -5232.82, -219.13, -5226.88, -270, -5440 }, { -208.03, -5237.34, -214.25, -5232.82, -270, -5440 }, { -200.86, -5240.12, -208.03, -5237.34, -270, -5440 }, { 286.7, -5357.77, -200.86, -5240.12, -270, -5440 }, { 326.18, -5364.85, 286.7, -5357.77, -270, -5440 }, { 360, -5368.32, 326.18, -5364.85, -270, -5440 }, { -270, -5440, 360, -5440, 360, -5368.32 } } },
		{ block = "sw", kind = "carpark", tris = { { 360, -4311.69, 360, -4230, -270, -4230 }, { -270, -4230, -270, -4810, -128.92, -4810 }, { -270, -4230, -128.92, -4810, -126.63, -4780.05 }, { -50.9, -4561.38, -50.25, -4560.42, -51.9, -4559.31 }, { -70.11, -4595.22, -50.9, -4561.38, -51.9, -4559.31 }, { -70.11, -4595.22, -51.9, -4559.31, -68.32, -4548.23 }, { -86.79, -4630.32, -70.11, -4595.22, -68.32, -4548.23 }, { -100.85, -4666.56, -86.79, -4630.32, -68.32, -4548.23 }, { -112.21, -4703.72, -100.85, -4666.56, -68.32, -4548.23 }, { -112.21, -4703.72, -68.32, -4548.23, -76.54, -4542.69 }, { -120.82, -4741.63, -112.21, -4703.72, -76.54, -4542.69 }, { -120.82, -4741.63, -76.54, -4542.69, -109.38, -4520.54 }, { -126.63, -4780.05, -120.82, -4741.63, -109.38, -4520.54 }, { -126.63, -4780.05, -109.38, -4520.54, -117.6, -4515.01 }, { -126.63, -4780.05, -117.6, -4515.01, -142.23, -4498.38 }, { -126.63, -4780.05, -142.23, -4498.38, -150.45, -4492.84 }, { -126.63, -4780.05, -150.45, -4492.84, -173.16, -4477.52 }, { -126.63, -4780.05, -173.16, -4477.52, -176.01, -4478.31 }, { -126.63, -4780.05, -176.01, -4478.31, -183.7, -4478.44 }, { -126.63, -4780.05, -183.7, -4478.44, -191.17, -4476.6 }, { -126.63, -4780.05, -191.17, -4476.6, -197.93, -4472.94 }, { -126.63, -4780.05, -197.93, -4472.94, -203.54, -4467.68 }, { -126.63, -4780.05, -203.54, -4467.68, -207.63, -4461.16 }, { -126.63, -4780.05, -207.63, -4461.16, -209.93, -4453.83 }, { -270, -4230, -126.63, -4780.05, -209.93, -4453.83 }, { -270, -4230, -209.93, -4453.83, -210.3, -4446.15 }, { -270, -4230, -210.3, -4446.15, -208.71, -4438.62 }, { -270, -4230, -208.71, -4438.62, -205.26, -4431.75 }, { -270, -4230, -205.26, -4431.75, -200.18, -4425.98 }, { -270, -4230, -200.18, -4425.98, -193.8, -4421.68 }, { -270, -4230, -193.8, -4421.68, -186.54, -4419.14 }, { -270, -4230, -186.54, -4419.14, -178.88, -4418.53 }, { -270, -4230, -178.88, -4418.53, -171.31, -4419.88 }, { -270, -4230, -171.31, -4419.88, -164.33, -4423.11 }, { -270, -4230, -164.33, -4423.11, -158.39, -4428 }, { -270, -4230, -158.39, -4428, -153.9, -4434.24 }, { -151.13, -4441.41, -150.8, -4444.36, -128.09, -4459.68 }, { -153.9, -4434.24, -151.13, -4441.41, -128.09, -4459.68 }, { -270, -4230, -153.9, -4434.24, -128.09, -4459.68 }, { -270, -4230, -128.09, -4459.68, -119.87, -4465.22 }, { -270, -4230, -119.87, -4465.22, -95.24, -4481.83 }, { -270, -4230, -95.24, -4481.83, -87.02, -4487.36 }, { -270, -4230, -87.02, -4487.36, -54.18, -4509.53 }, { -270, -4230, -54.18, -4509.53, -45.96, -4515.07 }, { -270, -4230, -45.96, -4515.07, -29.54, -4526.15 }, { -270, -4230, -29.54, -4526.15, -27.87, -4527.27 }, { -270, -4230, -27.87, -4527.27, -27.2, -4526.27 }, { -270, -4230, -27.2, -4526.27, -0.97, -4493.39 }, { -270, -4230, -0.97, -4493.39, 27.77, -4462.67 }, { -270, -4230, 27.77, -4462.67, 58.88, -4434.34 }, { -270, -4230, 58.88, -4434.34, 92.12, -4408.56 }, { -270, -4230, 92.12, -4408.56, 127.32, -4385.49 }, { -270, -4230, 127.32, -4385.49, 164.22, -4365.31 }, { -270, -4230, 164.22, -4365.31, 202.6, -4348.1 }, { -270, -4230, 202.6, -4348.1, 242.25, -4334 }, { -270, -4230, 242.25, -4334, 282.87, -4323.08 }, { -270, -4230, 282.87, -4323.08, 324.23, -4315.43 }, { -270, -4230, 324.23, -4315.43, 360, -4311.69 } } },
	}
	-- the gardens' ground (grass by terrain: W.height below)
	ZB.grass = {
		{ 548.38, -4903.9, 556.04, -4909.08, 571.8, -4919.7, 587.56, -4930.33, 603.3, -4940.94, 619.06, -4951.57, 634.82, -4962.2, 650.56, -4972.82, 655.55, -4976.18, 659.1, -4970.13, 673.59, -4935.99, 683.6, -4900.29, 688.98, -4863.59, 689.63, -4826.52, 685.54, -4789.66, 676.76, -4753.62, 663.48, -4719, 660.15, -4712.82, 655.05, -4716, 622.83, -4736.14, 606.7, -4746.21, 590.6, -4756.27, 558.38, -4776.41, 550.52, -4781.32, 553.55, -4787.73, 561.44, -4824.16, 560.79, -4861.45, 551.64, -4897.6 },
		{ 120.48, -5050.05, 106.35, -5058.87, 93.63, -5066.81, 68.2, -5082.71, 55.57, -5090.6, 42.93, -5098.5, 30.29, -5106.4, 18.4, -5113.82, 32.86, -5133.4, 56.09, -5160.32, 81.3, -5185.4, 108.32, -5208.52, 137.01, -5229.51, 167.22, -5248.28, 198.78, -5264.71, 231.45, -5278.72, 265.11, -5290.2, 299.54, -5299.11, 334.54, -5305.39, 360, -5308, 360, -5187.72, 321.92, -5181.23, 284.11, -5170.31, 247.77, -5155.22, 213.36, -5136.14, 181.29, -5113.32, 151.99, -5087.04, 125.85, -5057.64 },
		{ 928.9, -4810, 926.23, -4776.67, 919.51, -4734.95, 909.5, -4693.9, 896.23, -4653.79, 879.82, -4614.85, 860.36, -4577.34, 859.72, -4576.32, 884.25, -4560.99, 915.79, -4545.68, 948.82, -4537.63, 982.79, -4536.74, 1016.19, -4543.05, 1047.5, -4556.27, 1075.3, -4575.81, 1098.35, -4600.79, 1115.6, -4630.08, 1126.27, -4662.35, 1130, -4697.21, 1130, -4810 },
	}
	-- the car parks' bays: painted lines x0, z0, x1, z1
	ZB.bays = {
		{ 117.88, -4881.38, 137.88, -4881.73 },
		{ 118.06, -4871.38, 138.05, -4871.73 },
		{ 118.23, -4861.38, 138.23, -4861.73 },
		{ 119.11, -4811.39, 139.1, -4811.74 },
		{ 119.28, -4801.39, 139.28, -4801.74 },
		{ 119.45, -4791.39, 139.45, -4791.74 },
		{ 136.83, -4941.72, 156.83, -4942.07 },
		{ 137.01, -4931.72, 157, -4932.07 },
		{ 137.18, -4921.72, 157.18, -4922.07 },
		{ 137.36, -4911.72, 157.35, -4912.07 },
		{ 137.53, -4901.73, 157.53, -4902.07 },
		{ 137.71, -4891.73, 157.7, -4892.08 },
		{ 137.88, -4881.73, 157.88, -4882.08 },
		{ 138.05, -4871.73, 158.05, -4872.08 },
		{ 138.23, -4861.73, 158.23, -4862.08 },
		{ 139.1, -4811.74, 159.1, -4812.09 },
		{ 139.28, -4801.74, 159.27, -4802.09 },
		{ 139.45, -4791.74, 159.45, -4792.09 },
		{ 139.63, -4781.74, 159.62, -4782.09 },
		{ 139.8, -4771.75, 159.8, -4772.09 },
		{ 139.98, -4761.75, 159.97, -4762.1 },
		{ 140.15, -4751.75, 160.15, -4752.1 },
		{ 140.32, -4741.75, 160.32, -4742.1 },
		{ 140.5, -4731.75, 160.5, -4732.1 },
		{ 140.67, -4721.75, 160.67, -4722.1 },
		{ 181.18, -4922.49, 201.17, -4922.84 },
		{ 181.35, -4912.49, 201.35, -4912.84 },
		{ 181.52, -4902.49, 201.52, -4902.84 },
		{ 181.7, -4892.5, 201.7, -4892.84 },
		{ 181.87, -4882.5, 201.87, -4882.85 },
		{ 182.05, -4872.5, 202.05, -4872.85 },
		{ 182.22, -4862.5, 202.22, -4862.85 },
		{ 183.1, -4812.51, 203.09, -4812.86 },
		{ 183.27, -4802.51, 203.27, -4802.86 },
		{ 183.44, -4792.51, 203.44, -4792.86 },
		{ 183.62, -4782.51, 203.62, -4782.86 },
		{ 183.79, -4772.51, 203.79, -4772.86 },
		{ 183.97, -4762.52, 203.97, -4762.86 },
		{ 184.14, -4752.52, 204.14, -4752.87 },
		{ 201.52, -4902.84, 221.52, -4903.19 },
		{ 201.7, -4892.84, 221.69, -4893.19 },
		{ 201.87, -4882.85, 221.87, -4883.2 },
		{ 202.05, -4872.85, 222.04, -4873.2 },
		{ 202.22, -4862.85, 222.22, -4863.2 },
		{ 203.09, -4812.86, 223.09, -4813.21 },
		{ 203.27, -4802.86, 223.26, -4803.21 },
		{ 203.44, -4792.86, 223.44, -4793.21 },
		{ 203.62, -4782.86, 223.61, -4783.21 },
		{ 203.79, -4772.86, 223.79, -4773.21 },
		{ 203.97, -4762.86, 223.96, -4763.21 },
		{ 774.43, -5038.7, 754.44, -5038.35 },
		{ 774.61, -5028.7, 754.61, -5028.35 },
		{ 774.78, -5018.71, 754.79, -5018.36 },
		{ 774.96, -5008.71, 754.96, -5008.36 },
		{ 775.14, -4998.71, 755.14, -4998.36 },
		{ 775.31, -4988.71, 755.31, -4988.36 },
		{ 775.49, -4978.71, 755.49, -4978.36 },
		{ 775.66, -4968.71, 755.66, -4968.36 },
		{ 775.84, -4958.72, 755.84, -4958.36 },
		{ 776.01, -4948.72, 756.01, -4948.37 },
		{ 776.19, -4938.72, 756.19, -4938.37 },
		{ 776.36, -4928.72, 756.36, -4928.37 },
		{ 776.54, -4918.72, 756.54, -4918.37 },
		{ 776.71, -4908.72, 756.72, -4908.37 },
		{ 776.89, -4898.72, 756.89, -4898.37 },
		{ 777.06, -4888.73, 757.07, -4888.38 },
		{ 777.24, -4878.73, 757.24, -4878.38 },
		{ 777.41, -4868.73, 757.42, -4868.38 },
		{ 777.59, -4858.73, 757.59, -4858.38 },
		{ 777.76, -4848.73, 757.77, -4848.38 },
		{ 777.94, -4838.73, 757.94, -4838.38 },
		{ 778.11, -4828.74, 758.12, -4828.38 },
		{ 778.29, -4818.74, 758.29, -4818.39 },
		{ 778.46, -4808.74, 758.47, -4808.39 },
		{ 778.64, -4798.74, 758.64, -4798.39 },
		{ 778.81, -4788.74, 758.82, -4788.39 },
		{ 778.99, -4778.74, 758.99, -4778.39 },
		{ 779.16, -4768.74, 759.17, -4768.39 },
		{ 779.34, -4758.75, 759.34, -4758.4 },
		{ 779.52, -4748.75, 759.52, -4748.4 },
		{ 779.69, -4738.75, 759.69, -4738.4 },
		{ 779.87, -4728.75, 759.87, -4728.4 },
		{ 780.04, -4718.75, 760.04, -4718.4 },
		{ 780.22, -4708.75, 760.22, -4708.4 },
		{ 780.39, -4698.76, 760.39, -4698.4 },
		{ 780.57, -4688.76, 760.57, -4688.41 },
		{ 780.74, -4678.76, 760.74, -4678.41 },
		{ 780.92, -4668.76, 760.92, -4668.41 },
		{ 781.09, -4658.76, 761.09, -4658.41 },
		{ 794.26, -5049.05, 774.26, -5048.7 },
		{ 794.43, -5039.05, 774.43, -5038.7 },
		{ 794.61, -5029.05, 774.61, -5028.7 },
		{ 794.78, -5019.06, 774.78, -5018.71 },
		{ 794.96, -5009.06, 774.96, -5008.71 },
		{ 795.13, -4999.06, 775.14, -4998.71 },
		{ 795.31, -4989.06, 775.31, -4988.71 },
		{ 795.48, -4979.06, 775.49, -4978.71 },
		{ 795.66, -4969.06, 775.66, -4968.71 },
		{ 795.83, -4959.07, 775.84, -4958.72 },
		{ 796.01, -4949.07, 776.01, -4948.72 },
		{ 796.18, -4939.07, 776.19, -4938.72 },
		{ 796.36, -4929.07, 776.36, -4928.72 },
		{ 796.53, -4919.07, 776.54, -4918.72 },
		{ 796.71, -4909.07, 776.71, -4908.72 },
		{ 796.88, -4899.07, 776.89, -4898.72 },
		{ 797.06, -4889.08, 777.06, -4888.73 },
		{ 797.23, -4879.08, 777.24, -4878.73 },
		{ 797.41, -4869.08, 777.41, -4868.73 },
		{ 797.58, -4859.08, 777.59, -4858.73 },
		{ 797.76, -4849.08, 777.76, -4848.73 },
		{ 797.94, -4839.08, 777.94, -4838.73 },
		{ 798.11, -4829.09, 778.11, -4828.74 },
		{ 798.29, -4819.09, 778.29, -4818.74 },
		{ 798.46, -4809.09, 778.46, -4808.74 },
		{ 798.64, -4799.09, 778.64, -4798.74 },
		{ 798.81, -4789.09, 778.81, -4788.74 },
		{ 798.99, -4779.09, 778.99, -4778.74 },
		{ 799.16, -4769.09, 779.16, -4768.74 },
		{ 799.34, -4759.1, 779.34, -4758.75 },
		{ 799.51, -4749.1, 779.52, -4748.75 },
		{ 799.69, -4739.1, 779.69, -4738.75 },
		{ 799.86, -4729.1, 779.87, -4728.75 },
		{ 800.04, -4719.1, 780.04, -4718.75 },
		{ 800.21, -4709.1, 780.22, -4708.75 },
		{ 800.39, -4699.11, 780.39, -4698.76 },
		{ 800.56, -4689.11, 780.57, -4688.76 },
		{ 800.74, -4679.11, 780.74, -4678.76 },
		{ 800.91, -4669.11, 780.92, -4668.76 },
		{ 801.09, -4659.11, 781.09, -4658.76 },
		{ 801.26, -4649.11, 781.27, -4648.76 },
		{ 839.3, -4989.83, 819.3, -4989.48 },
		{ 839.48, -4979.83, 819.48, -4979.48 },
		{ 839.65, -4969.83, 819.65, -4969.48 },
		{ 839.83, -4959.84, 819.83, -4959.49 },
		{ 840, -4949.84, 820, -4949.49 },
		{ 840.18, -4939.84, 820.18, -4939.49 },
		{ 840.35, -4929.84, 820.35, -4929.49 },
		{ 840.53, -4919.84, 820.53, -4919.49 },
		{ 840.7, -4909.84, 820.71, -4909.49 },
		{ 840.88, -4899.85, 820.88, -4899.5 },
		{ 841.05, -4889.85, 821.06, -4889.5 },
		{ 841.23, -4879.85, 821.23, -4879.5 },
		{ 841.4, -4869.85, 821.41, -4869.5 },
		{ 841.58, -4859.85, 821.58, -4859.5 },
		{ 841.75, -4849.85, 821.76, -4849.5 },
		{ 841.93, -4839.85, 821.93, -4839.5 },
		{ 842.1, -4829.86, 822.11, -4829.51 },
		{ 842.28, -4819.86, 822.28, -4819.51 },
		{ 842.45, -4809.86, 822.46, -4809.51 },
		{ 842.63, -4799.86, 822.63, -4799.51 },
		{ 842.8, -4789.86, 822.81, -4789.51 },
		{ 842.98, -4779.86, 822.98, -4779.51 },
		{ 843.15, -4769.87, 823.16, -4769.52 },
		{ 843.33, -4759.87, 823.33, -4759.52 },
		{ 843.51, -4749.87, 823.51, -4749.52 },
		{ 843.68, -4739.87, 823.68, -4739.52 },
		{ 843.86, -4729.87, 823.86, -4729.52 },
		{ 844.03, -4719.87, 824.03, -4719.52 },
		{ 844.21, -4709.87, 824.21, -4709.52 },
		{ 844.38, -4699.88, 824.38, -4699.53 },
		{ 860.7, -4910.19, 840.7, -4909.84 },
		{ 860.87, -4900.2, 840.88, -4899.85 },
		{ 861.05, -4890.2, 841.05, -4889.85 },
		{ 861.22, -4880.2, 841.23, -4879.85 },
		{ 861.4, -4870.2, 841.4, -4869.85 },
		{ 861.58, -4860.2, 841.58, -4859.85 },
		{ 861.75, -4850.2, 841.75, -4849.85 },
		{ 861.93, -4840.21, 841.93, -4839.85 },
		{ 862.1, -4830.21, 842.1, -4829.86 },
		{ 862.28, -4820.21, 842.28, -4819.86 },
		{ 862.45, -4810.21, 842.45, -4809.86 },
		{ 862.63, -4800.21, 842.63, -4799.86 },
		{ 862.8, -4790.21, 842.8, -4789.86 },
		{ 862.98, -4780.21, 842.98, -4779.86 },
		{ 488, -5432, 488, -5412 },
		{ 488, -5412, 488, -5392 },
		{ 498, -5432, 498, -5412 },
		{ 498, -5412, 498, -5392 },
		{ 508, -5432, 508, -5412 },
		{ 508, -5412, 508, -5392 },
		{ 518, -5432, 518, -5412 },
		{ 518, -5412, 518, -5392 },
		{ 528, -5432, 528, -5412 },
		{ 528, -5412, 528, -5392 },
		{ 538, -5432, 538, -5412 },
		{ 538, -5412, 538, -5392 },
		{ 548, -5432, 548, -5412 },
		{ 548, -5412, 548, -5392 },
		{ 558, -5432, 558, -5412 },
		{ 558, -5412, 558, -5392 },
		{ 698, -5304, 698, -5284 },
		{ 708, -5304, 708, -5284 },
		{ 718, -5304, 718, -5284 },
		{ 728, -5432, 728, -5412 },
		{ 728, -5412, 728, -5392 },
		{ 728, -5368, 728, -5348 },
		{ 728, -5348, 728, -5328 },
		{ 728, -5304, 728, -5284 },
		{ 728, -5284, 728, -5264 },
		{ 738, -5432, 738, -5412 },
		{ 738, -5412, 738, -5392 },
		{ 738, -5368, 738, -5348 },
		{ 738, -5348, 738, -5328 },
		{ 738, -5304, 738, -5284 },
		{ 738, -5284, 738, -5264 },
		{ 748, -5304, 748, -5284 },
		{ 748, -5284, 748, -5264 },
		{ 758, -5304, 758, -5284 },
		{ 758, -5284, 758, -5264 },
		{ 768, -5304, 768, -5284 },
		{ 768, -5284, 768, -5264 },
		{ 778, -5304, 778, -5284 },
		{ 778, -5284, 778, -5264 },
		{ 778, -5240, 778, -5220 },
		{ 788, -5304, 788, -5284 },
		{ 788, -5284, 788, -5264 },
		{ 788, -5240, 788, -5220 },
		{ 798, -5304, 798, -5284 },
		{ 798, -5284, 798, -5264 },
		{ 798, -5240, 798, -5220 },
		{ 798, -5220, 798, -5200 },
		{ 808, -5304, 808, -5284 },
		{ 808, -5284, 808, -5264 },
		{ 808, -5240, 808, -5220 },
		{ 808, -5220, 808, -5200 },
		{ 818, -5304, 818, -5284 },
		{ 818, -5284, 818, -5264 },
		{ 818, -5240, 818, -5220 },
		{ 818, -5220, 818, -5200 },
		{ 828, -5304, 828, -5284 },
		{ 828, -5284, 828, -5264 },
		{ 828, -5240, 828, -5220 },
		{ 828, -5220, 828, -5200 },
		{ 838, -5304, 838, -5284 },
		{ 838, -5284, 838, -5264 },
		{ 838, -5240, 838, -5220 },
		{ 838, -5220, 838, -5200 },
		{ 848, -5304, 848, -5284 },
		{ 848, -5284, 848, -5264 },
		{ 848, -5240, 848, -5220 },
		{ 848, -5220, 848, -5200 },
		{ 858, -5304, 858, -5284 },
		{ 858, -5284, 858, -5264 },
		{ 858, -5240, 858, -5220 },
		{ 858, -5220, 858, -5200 },
		{ 868, -5304, 868, -5284 },
		{ 868, -5284, 868, -5264 },
		{ 868, -5240, 868, -5220 },
		{ 868, -5220, 868, -5200 },
		{ 878, -5304, 878, -5284 },
		{ 878, -5284, 878, -5264 },
		{ 878, -5240, 878, -5220 },
		{ 878, -5220, 878, -5200 },
		{ 888, -5304, 888, -5284 },
		{ 888, -5284, 888, -5264 },
		{ 888, -5240, 888, -5220 },
		{ 888, -5220, 888, -5200 },
		{ 898, -5304, 898, -5284 },
		{ 898, -5284, 898, -5264 },
		{ 898, -5240, 898, -5220 },
		{ 898, -5220, 898, -5200 },
		{ 908, -5304, 908, -5284 },
		{ 908, -5284, 908, -5264 },
		{ 908, -5240, 908, -5220 },
		{ 908, -5220, 908, -5200 },
		{ 918, -5304, 918, -5284 },
		{ 918, -5284, 918, -5264 },
		{ 918, -5240, 918, -5220 },
		{ 928, -5304, 928, -5284 },
		{ 928, -5284, 928, -5264 },
		{ 928, -5240, 928, -5220 },
		{ 938, -5304, 938, -5284 },
		{ 938, -5284, 938, -5264 },
		{ 938, -5240, 938, -5220 },
		{ 948, -5304, 948, -5284 },
		{ 948, -5284, 948, -5264 },
		{ 948, -5240, 948, -5220 },
		{ 958, -5432, 958, -5412 },
		{ 958, -5412, 958, -5392 },
		{ 958, -5368, 958, -5348 },
		{ 958, -5348, 958, -5328 },
		{ 958, -5304, 958, -5284 },
		{ 958, -5284, 958, -5264 },
		{ 958, -5240, 958, -5220 },
		{ 968, -5432, 968, -5412 },
		{ 968, -5412, 968, -5392 },
		{ 968, -5368, 968, -5348 },
		{ 968, -5348, 968, -5328 },
		{ 968, -5304, 968, -5284 },
		{ 968, -5284, 968, -5264 },
		{ 968, -5240, 968, -5220 },
		{ 978, -5432, 978, -5412 },
		{ 978, -5412, 978, -5392 },
		{ 978, -5368, 978, -5348 },
		{ 978, -5348, 978, -5328 },
		{ 978, -5304, 978, -5284 },
		{ 978, -5284, 978, -5264 },
		{ 978, -5240, 978, -5220 },
		{ 988, -5432, 988, -5412 },
		{ 988, -5412, 988, -5392 },
		{ 988, -5368, 988, -5348 },
		{ 988, -5348, 988, -5328 },
		{ 988, -5304, 988, -5284 },
		{ 988, -5284, 988, -5264 },
		{ 988, -5240, 988, -5220 },
		{ 998, -5432, 998, -5412 },
		{ 998, -5412, 998, -5392 },
		{ 998, -5368, 998, -5348 },
		{ 998, -5348, 998, -5328 },
		{ 998, -5304, 998, -5284 },
		{ 998, -5284, 998, -5264 },
		{ 998, -5240, 998, -5220 },
		{ 1008, -5432, 1008, -5412 },
		{ 1008, -5412, 1008, -5392 },
		{ 1008, -5368, 1008, -5348 },
		{ 1008, -5348, 1008, -5328 },
		{ 1008, -5304, 1008, -5284 },
		{ 1008, -5284, 1008, -5264 },
		{ 1008, -5240, 1008, -5220 },
		{ 1018, -5432, 1018, -5412 },
		{ 1018, -5412, 1018, -5392 },
		{ 1018, -5368, 1018, -5348 },
		{ 1018, -5348, 1018, -5328 },
		{ 1018, -5304, 1018, -5284 },
		{ 1018, -5284, 1018, -5264 },
		{ 1018, -5240, 1018, -5220 },
		{ 1028, -5432, 1028, -5412 },
		{ 1028, -5412, 1028, -5392 },
		{ 1028, -5368, 1028, -5348 },
		{ 1028, -5348, 1028, -5328 },
		{ 1028, -5304, 1028, -5284 },
		{ 1028, -5284, 1028, -5264 },
		{ 1028, -5240, 1028, -5220 },
		{ 1028, -5220, 1028, -5200 },
		{ 1038, -5304, 1038, -5284 },
		{ 1038, -5284, 1038, -5264 },
		{ 1038, -5240, 1038, -5220 },
		{ 1038, -5220, 1038, -5200 },
		{ 1048, -5304, 1048, -5284 },
		{ 1048, -5284, 1048, -5264 },
		{ 1048, -5240, 1048, -5220 },
		{ 1048, -5220, 1048, -5200 },
		{ 1058, -5304, 1058, -5284 },
		{ 1058, -5284, 1058, -5264 },
		{ 1058, -5240, 1058, -5220 },
		{ 1058, -5220, 1058, -5200 },
		{ 1068, -5304, 1068, -5284 },
		{ 1068, -5284, 1068, -5264 },
		{ 1068, -5240, 1068, -5220 },
		{ 1068, -5220, 1068, -5200 },
		{ 1078, -5304, 1078, -5284 },
		{ 1078, -5284, 1078, -5264 },
		{ 1078, -5240, 1078, -5220 },
		{ 1078, -5220, 1078, -5200 },
		{ 1088, -5304, 1088, -5284 },
		{ 1088, -5284, 1088, -5264 },
		{ 1088, -5240, 1088, -5220 },
		{ 1088, -5220, 1088, -5200 },
		{ 1098, -5304, 1098, -5284 },
		{ 1098, -5284, 1098, -5264 },
		{ 1098, -5240, 1098, -5220 },
		{ 1098, -5220, 1098, -5200 },
		{ 1108, -5304, 1108, -5284 },
		{ 1108, -5284, 1108, -5264 },
		{ 1108, -5240, 1108, -5220 },
		{ 1108, -5220, 1108, -5200 },
		{ 1108, -5176, 1108, -5156 },
		{ 1118, -5304, 1118, -5284 },
		{ 1118, -5284, 1118, -5264 },
		{ 1118, -5240, 1118, -5220 },
		{ 1118, -5220, 1118, -5200 },
		{ 1118, -5176, 1118, -5156 },
		{ 1128, -5304, 1128, -5284 },
		{ 1128, -5284, 1128, -5264 },
		{ 1128, -5240, 1128, -5220 },
		{ 1128, -5220, 1128, -5200 },
		{ 1128, -5176, 1128, -5156 },
		{ 1138, -5304, 1138, -5284 },
		{ 1158, -5112, 1158, -5092 },
		{ 1168, -5112, 1168, -5092 },
		{ 1188, -5304, 1188, -5284 },
		{ 1198, -5304, 1198, -5284 },
		{ 1208, -5432, 1208, -5412 },
		{ 1208, -5412, 1208, -5392 },
		{ 1208, -5368, 1208, -5348 },
		{ 1208, -5348, 1208, -5328 },
		{ 1208, -5304, 1208, -5284 },
		{ 1218, -5432, 1218, -5412 },
		{ 1218, -5412, 1218, -5392 },
		{ 1218, -5368, 1218, -5348 },
		{ 1218, -5348, 1218, -5328 },
		{ 1218, -5304, 1218, -5284 },
		{ 1228, -5432, 1228, -5412 },
		{ 1228, -5412, 1228, -5392 },
		{ 1228, -5368, 1228, -5348 },
		{ 1228, -5348, 1228, -5328 },
		{ 1228, -5304, 1228, -5284 },
		{ 1238, -5432, 1238, -5412 },
		{ 1238, -5412, 1238, -5392 },
		{ 1238, -5368, 1238, -5348 },
		{ 1238, -5348, 1238, -5328 },
		{ 1238, -5304, 1238, -5284 },
		{ 1248, -5432, 1248, -5412 },
		{ 1248, -5412, 1248, -5392 },
		{ 1248, -5368, 1248, -5348 },
		{ 1248, -5348, 1248, -5328 },
		{ 1248, -5304, 1248, -5284 },
		{ 1258, -5432, 1258, -5412 },
		{ 1258, -5412, 1258, -5392 },
		{ 1258, -5368, 1258, -5348 },
		{ 1258, -5348, 1258, -5328 },
		{ 1258, -5304, 1258, -5284 },
		{ 488, -4290, 488, -4270 },
		{ 488, -4270, 488, -4250 },
		{ 498, -4290, 498, -4270 },
		{ 498, -4270, 498, -4250 },
		{ 508, -4290, 508, -4270 },
		{ 508, -4270, 508, -4250 },
		{ 518, -4290, 518, -4270 },
		{ 518, -4270, 518, -4250 },
		{ 528, -4290, 528, -4270 },
		{ 528, -4270, 528, -4250 },
		{ 538, -4290, 538, -4270 },
		{ 538, -4270, 538, -4250 },
		{ 548, -4290, 548, -4270 },
		{ 548, -4270, 548, -4250 },
		{ 558, -4290, 558, -4270 },
		{ 558, -4270, 558, -4250 },
		{ 708, -4398, 708, -4378 },
		{ 718, -4398, 718, -4378 },
		{ 728, -4418, 728, -4398 },
		{ 728, -4398, 728, -4378 },
		{ 728, -4354, 728, -4334 },
		{ 728, -4334, 728, -4314 },
		{ 728, -4290, 728, -4270 },
		{ 728, -4270, 728, -4250 },
		{ 738, -4418, 738, -4398 },
		{ 738, -4398, 738, -4378 },
		{ 738, -4354, 738, -4334 },
		{ 738, -4334, 738, -4314 },
		{ 738, -4290, 738, -4270 },
		{ 738, -4270, 738, -4250 },
		{ 748, -4418, 748, -4398 },
		{ 748, -4398, 748, -4378 },
		{ 758, -4418, 758, -4398 },
		{ 758, -4398, 758, -4378 },
		{ 768, -4418, 768, -4398 },
		{ 768, -4398, 768, -4378 },
		{ 778, -4462, 778, -4442 },
		{ 778, -4418, 778, -4398 },
		{ 778, -4398, 778, -4378 },
		{ 788, -4462, 788, -4442 },
		{ 788, -4418, 788, -4398 },
		{ 788, -4398, 788, -4378 },
		{ 798, -4482, 798, -4462 },
		{ 798, -4462, 798, -4442 },
		{ 798, -4418, 798, -4398 },
		{ 798, -4398, 798, -4378 },
		{ 808, -4482, 808, -4462 },
		{ 808, -4462, 808, -4442 },
		{ 808, -4418, 808, -4398 },
		{ 808, -4398, 808, -4378 },
		{ 818, -4482, 818, -4462 },
		{ 818, -4462, 818, -4442 },
		{ 818, -4418, 818, -4398 },
		{ 818, -4398, 818, -4378 },
		{ 828, -4482, 828, -4462 },
		{ 828, -4462, 828, -4442 },
		{ 828, -4418, 828, -4398 },
		{ 828, -4398, 828, -4378 },
		{ 838, -4526, 838, -4506 },
		{ 838, -4482, 838, -4462 },
		{ 838, -4462, 838, -4442 },
		{ 838, -4418, 838, -4398 },
		{ 838, -4398, 838, -4378 },
		{ 848, -4526, 848, -4506 },
		{ 848, -4482, 848, -4462 },
		{ 848, -4462, 848, -4442 },
		{ 848, -4418, 848, -4398 },
		{ 848, -4398, 848, -4378 },
		{ 858, -4526, 858, -4506 },
		{ 858, -4482, 858, -4462 },
		{ 858, -4462, 858, -4442 },
		{ 858, -4418, 858, -4398 },
		{ 858, -4398, 858, -4378 },
		{ 868, -4482, 868, -4462 },
		{ 868, -4462, 868, -4442 },
		{ 868, -4418, 868, -4398 },
		{ 868, -4398, 868, -4378 },
		{ 878, -4482, 878, -4462 },
		{ 878, -4462, 878, -4442 },
		{ 878, -4418, 878, -4398 },
		{ 878, -4398, 878, -4378 },
		{ 888, -4482, 888, -4462 },
		{ 888, -4462, 888, -4442 },
		{ 888, -4418, 888, -4398 },
		{ 888, -4398, 888, -4378 },
		{ 898, -4482, 898, -4462 },
		{ 898, -4462, 898, -4442 },
		{ 898, -4418, 898, -4398 },
		{ 898, -4398, 898, -4378 },
		{ 908, -4482, 908, -4462 },
		{ 908, -4462, 908, -4442 },
		{ 908, -4418, 908, -4398 },
		{ 908, -4398, 908, -4378 },
		{ 918, -4482, 918, -4462 },
		{ 918, -4462, 918, -4442 },
		{ 918, -4418, 918, -4398 },
		{ 918, -4398, 918, -4378 },
		{ 928, -4482, 928, -4462 },
		{ 928, -4462, 928, -4442 },
		{ 928, -4418, 928, -4398 },
		{ 928, -4398, 928, -4378 },
		{ 938, -4482, 938, -4462 },
		{ 938, -4462, 938, -4442 },
		{ 938, -4418, 938, -4398 },
		{ 938, -4398, 938, -4378 },
		{ 948, -4482, 948, -4462 },
		{ 948, -4462, 948, -4442 },
		{ 948, -4418, 948, -4398 },
		{ 948, -4398, 948, -4378 },
		{ 958, -4482, 958, -4462 },
		{ 958, -4462, 958, -4442 },
		{ 958, -4418, 958, -4398 },
		{ 958, -4398, 958, -4378 },
		{ 958, -4354, 958, -4334 },
		{ 958, -4334, 958, -4314 },
		{ 958, -4290, 958, -4270 },
		{ 958, -4270, 958, -4250 },
		{ 968, -4482, 968, -4462 },
		{ 968, -4462, 968, -4442 },
		{ 968, -4418, 968, -4398 },
		{ 968, -4398, 968, -4378 },
		{ 968, -4354, 968, -4334 },
		{ 968, -4334, 968, -4314 },
		{ 968, -4290, 968, -4270 },
		{ 968, -4270, 968, -4250 },
		{ 978, -4482, 978, -4462 },
		{ 978, -4462, 978, -4442 },
		{ 978, -4418, 978, -4398 },
		{ 978, -4398, 978, -4378 },
		{ 988, -4482, 988, -4462 },
		{ 988, -4462, 988, -4442 },
		{ 988, -4418, 988, -4398 },
		{ 988, -4398, 988, -4378 },
		{ 998, -4482, 998, -4462 },
		{ 998, -4462, 998, -4442 },
		{ 998, -4418, 998, -4398 },
		{ 998, -4398, 998, -4378 },
		{ 1008, -4482, 1008, -4462 },
		{ 1008, -4462, 1008, -4442 },
		{ 1008, -4418, 1008, -4398 },
		{ 1008, -4398, 1008, -4378 },
		{ 1018, -4482, 1018, -4462 },
		{ 1018, -4462, 1018, -4442 },
		{ 1018, -4418, 1018, -4398 },
		{ 1018, -4398, 1018, -4378 },
		{ 1028, -4482, 1028, -4462 },
		{ 1028, -4462, 1028, -4442 },
		{ 1028, -4418, 1028, -4398 },
		{ 1028, -4398, 1028, -4378 },
		{ 1038, -4482, 1038, -4462 },
		{ 1038, -4462, 1038, -4442 },
		{ 1038, -4418, 1038, -4398 },
		{ 1038, -4398, 1038, -4378 },
		{ 1048, -4482, 1048, -4462 },
		{ 1048, -4462, 1048, -4442 },
		{ 1048, -4418, 1048, -4398 },
		{ 1048, -4398, 1048, -4378 },
		{ 1058, -4482, 1058, -4462 },
		{ 1058, -4462, 1058, -4442 },
		{ 1058, -4418, 1058, -4398 },
		{ 1058, -4398, 1058, -4378 },
		{ 1068, -4482, 1068, -4462 },
		{ 1068, -4462, 1068, -4442 },
		{ 1068, -4418, 1068, -4398 },
		{ 1068, -4398, 1068, -4378 },
		{ 1078, -4482, 1078, -4462 },
		{ 1078, -4462, 1078, -4442 },
		{ 1078, -4418, 1078, -4398 },
		{ 1078, -4398, 1078, -4378 },
		{ 1088, -4526, 1088, -4506 },
		{ 1088, -4482, 1088, -4462 },
		{ 1088, -4462, 1088, -4442 },
		{ 1088, -4418, 1088, -4398 },
		{ 1088, -4398, 1088, -4378 },
		{ 1098, -4526, 1098, -4506 },
		{ 1098, -4482, 1098, -4462 },
		{ 1098, -4462, 1098, -4442 },
		{ 1098, -4418, 1098, -4398 },
		{ 1098, -4398, 1098, -4378 },
		{ 1108, -4546, 1108, -4526 },
		{ 1108, -4526, 1108, -4506 },
		{ 1108, -4482, 1108, -4462 },
		{ 1108, -4462, 1108, -4442 },
		{ 1108, -4418, 1108, -4398 },
		{ 1108, -4398, 1108, -4378 },
		{ 1118, -4546, 1118, -4526 },
		{ 1118, -4526, 1118, -4506 },
		{ 1118, -4482, 1118, -4462 },
		{ 1118, -4462, 1118, -4442 },
		{ 1118, -4418, 1118, -4398 },
		{ 1118, -4398, 1118, -4378 },
		{ 1128, -4546, 1128, -4526 },
		{ 1128, -4526, 1128, -4506 },
		{ 1128, -4482, 1128, -4462 },
		{ 1128, -4462, 1128, -4442 },
		{ 1128, -4418, 1128, -4398 },
		{ 1128, -4398, 1128, -4378 },
		{ 1138, -4546, 1138, -4526 },
		{ 1138, -4526, 1138, -4506 },
		{ 1138, -4482, 1138, -4462 },
		{ 1138, -4462, 1138, -4442 },
		{ 1138, -4418, 1138, -4398 },
		{ 1138, -4398, 1138, -4378 },
		{ 1148, -4590, 1148, -4570 },
		{ 1148, -4546, 1148, -4526 },
		{ 1148, -4526, 1148, -4506 },
		{ 1148, -4482, 1148, -4462 },
		{ 1148, -4462, 1148, -4442 },
		{ 1148, -4418, 1148, -4398 },
		{ 1148, -4398, 1148, -4378 },
		{ 1158, -4610, 1158, -4590 },
		{ 1158, -4590, 1158, -4570 },
		{ 1168, -4610, 1168, -4590 },
		{ 1168, -4590, 1168, -4570 },
		{ 1178, -4802, 1178, -4782 },
		{ 1178, -4782, 1178, -4762 },
		{ 1188, -4802, 1188, -4782 },
		{ 1188, -4782, 1188, -4762 },
		{ 1188, -4334, 1188, -4314 },
		{ 1188, -4290, 1188, -4270 },
		{ 1188, -4270, 1188, -4250 },
		{ 1198, -4802, 1198, -4782 },
		{ 1198, -4782, 1198, -4762 },
		{ 1198, -4334, 1198, -4314 },
		{ 1198, -4290, 1198, -4270 },
		{ 1198, -4270, 1198, -4250 },
		{ 1208, -4802, 1208, -4782 },
		{ 1208, -4782, 1208, -4762 },
		{ 1208, -4334, 1208, -4314 },
		{ 1208, -4290, 1208, -4270 },
		{ 1208, -4270, 1208, -4250 },
		{ 1218, -4334, 1218, -4314 },
		{ 1218, -4290, 1218, -4270 },
		{ 1218, -4270, 1218, -4250 },
		{ 1228, -4334, 1228, -4314 },
		{ 1228, -4290, 1228, -4270 },
		{ 1228, -4270, 1228, -4250 },
		{ 1238, -4334, 1238, -4314 },
		{ 1238, -4290, 1238, -4270 },
		{ 1238, -4270, 1238, -4250 },
		{ 1248, -4334, 1248, -4314 },
		{ 1248, -4290, 1248, -4270 },
		{ 1248, -4270, 1248, -4250 },
		{ 1258, -4334, 1258, -4314 },
		{ 1258, -4290, 1258, -4270 },
		{ 1258, -4270, 1258, -4250 },
		{ -262, -4590, -262, -4570 },
		{ -262, -4546, -262, -4526 },
		{ -262, -4526, -262, -4506 },
		{ -262, -4482, -262, -4462 },
		{ -262, -4462, -262, -4442 },
		{ -252, -4590, -252, -4570 },
		{ -252, -4546, -252, -4526 },
		{ -252, -4526, -252, -4506 },
		{ -252, -4482, -252, -4462 },
		{ -252, -4462, -252, -4442 },
		{ -242, -4590, -242, -4570 },
		{ -242, -4546, -242, -4526 },
		{ -242, -4526, -242, -4506 },
		{ -242, -4482, -242, -4462 },
		{ -242, -4462, -242, -4442 },
		{ -232, -4590, -232, -4570 },
		{ -232, -4546, -232, -4526 },
		{ -232, -4526, -232, -4506 },
		{ -232, -4482, -232, -4462 },
		{ -232, -4462, -232, -4442 },
		{ -222, -4590, -222, -4570 },
		{ -222, -4546, -222, -4526 },
		{ -222, -4526, -222, -4506 },
		{ -222, -4482, -222, -4462 },
		{ -222, -4462, -222, -4442 },
		{ -212, -4590, -212, -4570 },
		{ -212, -4546, -212, -4526 },
		{ -212, -4526, -212, -4506 },
		{ -212, -4482, -212, -4462 },
		{ -202, -4590, -202, -4570 },
		{ -202, -4546, -202, -4526 },
		{ -202, -4526, -202, -4506 },
		{ -192, -4590, -192, -4570 },
		{ -192, -4546, -192, -4526 },
		{ -192, -4526, -192, -4506 },
		{ -182, -4590, -182, -4570 },
		{ -182, -4546, -182, -4526 },
		{ -182, -4526, -182, -4506 },
		{ -172, -4590, -172, -4570 },
		{ -172, -4546, -172, -4526 },
		{ -172, -4526, -172, -4506 },
		{ -162, -4590, -162, -4570 },
		{ -162, -4546, -162, -4526 },
		{ -162, -4526, -162, -4506 },
		{ -152, -4802, -152, -4782 },
		{ -152, -4782, -152, -4762 },
		{ -152, -4738, -152, -4718 },
		{ -152, -4718, -152, -4698 },
		{ -152, -4674, -152, -4654 },
		{ -152, -4654, -152, -4634 },
		{ -152, -4610, -152, -4590 },
		{ -152, -4590, -152, -4570 },
		{ -152, -4546, -152, -4526 },
		{ -152, -4526, -152, -4506 },
		{ -142, -4802, -142, -4782 },
		{ -142, -4782, -142, -4762 },
		{ -142, -4738, -142, -4718 },
		{ -142, -4718, -142, -4698 },
		{ -142, -4674, -142, -4654 },
		{ -142, -4654, -142, -4634 },
		{ -142, -4610, -142, -4590 },
		{ -142, -4590, -142, -4570 },
		{ -142, -4546, -142, -4526 },
		{ -142, -4526, -142, -4506 },
		{ -142, -4418, -142, -4398 },
		{ -142, -4398, -142, -4378 },
		{ -132, -4802, -132, -4782 },
		{ -132, -4782, -132, -4762 },
		{ -132, -4738, -132, -4718 },
		{ -132, -4718, -132, -4698 },
		{ -132, -4674, -132, -4654 },
		{ -132, -4654, -132, -4634 },
		{ -132, -4610, -132, -4590 },
		{ -132, -4590, -132, -4570 },
		{ -132, -4546, -132, -4526 },
		{ -132, -4418, -132, -4398 },
		{ -132, -4398, -132, -4378 },
		{ -122, -4718, -122, -4698 },
		{ -122, -4674, -122, -4654 },
		{ -122, -4654, -122, -4634 },
		{ -122, -4610, -122, -4590 },
		{ -122, -4590, -122, -4570 },
		{ -122, -4546, -122, -4526 },
		{ -122, -4418, -122, -4398 },
		{ -122, -4398, -122, -4378 },
		{ -112, -4674, -112, -4654 },
		{ -112, -4654, -112, -4634 },
		{ -112, -4610, -112, -4590 },
		{ -112, -4590, -112, -4570 },
		{ -112, -4546, -112, -4526 },
		{ -112, -4462, -112, -4442 },
		{ -112, -4418, -112, -4398 },
		{ -112, -4398, -112, -4378 },
		{ -102, -4654, -102, -4634 },
		{ -102, -4610, -102, -4590 },
		{ -102, -4590, -102, -4570 },
		{ -102, -4462, -102, -4442 },
		{ -102, -4418, -102, -4398 },
		{ -102, -4398, -102, -4378 },
		{ -92, -4610, -92, -4590 },
		{ -92, -4590, -92, -4570 },
		{ -92, -4462, -92, -4442 },
		{ -92, -4418, -92, -4398 },
		{ -92, -4398, -92, -4378 },
		{ -82, -4610, -82, -4590 },
		{ -82, -4590, -82, -4570 },
		{ -82, -4482, -82, -4462 },
		{ -82, -4462, -82, -4442 },
		{ -82, -4418, -82, -4398 },
		{ -82, -4398, -82, -4378 },
		{ -72, -4590, -72, -4570 },
		{ -72, -4482, -72, -4462 },
		{ -72, -4462, -72, -4442 },
		{ -72, -4418, -72, -4398 },
		{ -72, -4398, -72, -4378 },
		{ -62, -4482, -62, -4462 },
		{ -62, -4462, -62, -4442 },
		{ -62, -4418, -62, -4398 },
		{ -62, -4398, -62, -4378 },
		{ -52, -4482, -52, -4462 },
		{ -52, -4462, -52, -4442 },
		{ -52, -4418, -52, -4398 },
		{ -52, -4398, -52, -4378 },
		{ -42, -4482, -42, -4462 },
		{ -42, -4462, -42, -4442 },
		{ -42, -4418, -42, -4398 },
		{ -42, -4398, -42, -4378 },
		{ -32, -4482, -32, -4462 },
		{ -32, -4462, -32, -4442 },
		{ -32, -4418, -32, -4398 },
		{ -32, -4398, -32, -4378 },
		{ -22, -4482, -22, -4462 },
		{ -22, -4462, -22, -4442 },
		{ -22, -4418, -22, -4398 },
		{ -22, -4398, -22, -4378 },
		{ -12, -4482, -12, -4462 },
		{ -12, -4462, -12, -4442 },
		{ -12, -4418, -12, -4398 },
		{ -12, -4398, -12, -4378 },
		{ -2, -4482, -2, -4462 },
		{ -2, -4462, -2, -4442 },
		{ -2, -4418, -2, -4398 },
		{ -2, -4398, -2, -4378 },
		{ 8, -4462, 8, -4442 },
		{ 8, -4418, 8, -4398 },
		{ 8, -4398, 8, -4378 },
		{ 18, -4462, 18, -4442 },
		{ 18, -4418, 18, -4398 },
		{ 18, -4398, 18, -4378 },
		{ 28, -4418, 28, -4398 },
		{ 28, -4398, 28, -4378 },
		{ 38, -4418, 38, -4398 },
		{ 38, -4398, 38, -4378 },
		{ 48, -4418, 48, -4398 },
		{ 48, -4398, 48, -4378 },
		{ 58, -4418, 58, -4398 },
		{ 58, -4398, 58, -4378 },
		{ 58, -4354, 58, -4334 },
		{ 58, -4334, 58, -4314 },
		{ 58, -4290, 58, -4270 },
		{ 58, -4270, 58, -4250 },
		{ 68, -4418, 68, -4398 },
		{ 68, -4398, 68, -4378 },
		{ 68, -4354, 68, -4334 },
		{ 68, -4334, 68, -4314 },
		{ 68, -4290, 68, -4270 },
		{ 68, -4270, 68, -4250 },
		{ 78, -4398, 78, -4378 },
		{ 78, -4354, 78, -4334 },
		{ 88, -4398, 88, -4378 },
		{ 88, -4354, 88, -4334 },
		{ 98, -4398, 98, -4378 },
		{ 98, -4354, 98, -4334 },
		{ 108, -4354, 108, -4334 },
		{ 118, -4354, 118, -4334 },
		{ 128, -4354, 128, -4334 },
		{ 138, -4354, 138, -4334 },
		{ 148, -4354, 148, -4334 },
		{ 158, -4354, 158, -4334 },
		{ 168, -4354, 168, -4334 },
		{ 178, -4354, 178, -4334 },
		{ 238, -4290, 238, -4270 },
		{ 238, -4270, 238, -4250 },
		{ 248, -4290, 248, -4270 },
		{ 248, -4270, 248, -4250 },
		{ 258, -4290, 258, -4270 },
		{ 258, -4270, 258, -4250 },
		{ 268, -4290, 268, -4270 },
		{ 268, -4270, 268, -4250 },
		{ 278, -4290, 278, -4270 },
		{ 278, -4270, 278, -4250 },
		{ 288, -4290, 288, -4270 },
		{ 288, -4270, 288, -4250 },
		{ 298, -4290, 298, -4270 },
		{ 298, -4270, 298, -4250 },
		{ 308, -4290, 308, -4270 },
		{ 308, -4270, 308, -4250 },
	}
	-- 6. THE BUILDINGS: id, model (57_fill.lua's catalogue, or KIT = the city kit's, 78_citykit.lua), scale, centre x, z,
	-- front x, z (toward its street or court), width, depth, height, block, group, kind (Pack | Prefab | Kit), storeys
	-- (Kit), door height, base (its foot: its block's paving), the kit's style and seed. Every catalogue design at its
	-- proper scale (Pack x0.62 .. 1, Prefab x0.9 .. 1; doors 6.2 and more); the kit's at x1 on its 7.5 grid (storeys 15)
	ZB.buildings = {
		{ "J2B_001", "building_07", 0.67, 504.35, -5036.25, -0.4695, 0.8829, 79.73, 108.54, 119.95, "in0", "", "Pack", 0, 6.7, 1.4, "", 0 },
		{ "J2B_002", "building_08", 0.67, 622.24, -4843.88, -0.9998, 0.0175, 90.45, 108.54, 186.77, "in1", "", "Pack", 0, 6.7, 1.2, "", 0 },
		{ "J2B_003", "building_08", 0.67, 507.76, -4645.6, -0.4848, -0.8746, 90.45, 108.54, 186.77, "in2", "", "Pack", 0, 6.7, 1.4, "", 0 },
		{ "J2B_004", "building_07", 0.67, 295.65, -4643.75, 0.4695, -0.8829, 79.73, 108.54, 119.95, "in3", "", "Pack", 0, 6.7, 0.2, "", 0 },
		{ "J2B_005", "building_08", 0.67, 292.24, -5034.4, 0.4848, 0.8746, 90.45, 108.54, 186.77, "in5", "", "Pack", 0, 6.7, 0.1, "", 0 },
		{ "J2B_006", "KIT", 1, 594.71, -5206.2, 0.4695, -0.8829, 45, 37.5, 48, "mid0", "G1", "Kit", 3, 7.5, 1.4, "D", 59052 },
		{ "J2B_007", "KIT", 1, 609, -5155.85, -0.8829, -0.4695, 30, 22.5, 33, "mid0", "G1", "Kit", 2, 7.5, 1.4, "C", 39784 },
		{ "J2B_008", "KIT", 1, 544.98, -5189.89, 0.8829, 0.4695, 30, 22.5, 33, "mid0", "G1", "Kit", 2, 7.5, 1.4, "A", 78912 },
		{ "J2B_009", "KIT", 1, 561.16, -4460.56, 0.8746, -0.4848, 45, 30, 48, "mid2", "G2", "Kit", 3, 7.5, 1.6, "A", 3378 },
		{ "J2B_010", "KIT", 1, 636.38, -4502.25, -0.8746, 0.4848, 45, 30, 48, "mid2", "G2", "Kit", 3, 7.5, 1.6, "B", 10321 },
		{ "J2B_011", "KIT", 1, 205.29, -4473.8, -0.4695, 0.8829, 45, 37.5, 48, "mid3", "G3", "Kit", 3, 7.5, -0.2, "D", 7422 },
		{ "J2B_012", "KIT", 1, 191, -4524.15, 0.8829, 0.4695, 30, 22.5, 33, "mid3", "G3", "Kit", 2, 7.5, -0.2, "D", 65881 },
		{ "J2B_013", "KIT", 1, 255.02, -4490.11, -0.8829, -0.4695, 30, 22.5, 33, "mid3", "G3", "Kit", 2, 7.5, -0.2, "C", 69497 },
		{ "J2B_014", "KIT", 1, -14.69, -4832.76, -0.9998, 0.0175, 45, 37.5, 48, "mid4", "G4", "Kit", 3, 7.5, 0.2, "A", 3040 },
		{ "J2B_015", "KIT", 1, 22.42, -4869.66, 0.0175, 0.9998, 30, 22.5, 33, "mid4", "G4", "Kit", 2, 7.5, 0.2, "D", 94737 },
		{ "J2B_016", "building_03", 0.68, 995.83, -4945.79, 0.0000, 1.0000, 125.06, 74.12, 53.74, "en", "G5", "Pack", 0, 6.8, 3.4, "", 0 },
		{ "J2B_017", "KIT", 1, 955.83, -5009.35, 1.0000, -0.0000, 45, 30, 48, "en", "G5", "Kit", 3, 7.5, 3.4, "C", 41014 },
		{ "J2B_018", "KIT", 1, 1035.83, -5009.35, -1.0000, 0.0000, 45, 30, 48, "en", "G5", "Kit", 3, 7.5, 3.4, "A", 83736 },
		{ "J2B_019", "KIT", 1, -165.59, -5093.67, 0.8480, 0.5299, 45, 37.5, 48, "nw", "G6", "Kit", 3, 7.5, -0.3, "A", 51003 },
		{ "J2B_020", "KIT", 1, -228.87, -5077.79, 0.5299, -0.8480, 45, 30, 48, "nw", "G6", "Kit", 3, 7.5, -0.3, "A", 51254 },
		{ "J2B_021", "KIT", 1, -176.19, -5155.72, -0.5299, 0.8480, 37.5, 30, 48, "nw", "G6", "Kit", 3, 7.5, -0.3, "A", 31692 },
		{ "J2B_022", "building_04", 0.74, 1120, -5364.55, 0.0000, -1.0000, 157.08, 99.1, 100.27, "ne", "G7", "Pack", 0, 7.4, 1.4, "", 0 },
		{ "J2B_023", "KIT", 1, 1160, -5288.5, -1.0000, -0.0000, 45, 30, 48, "ne", "G7", "Kit", 3, 7.5, 1.4, "B", 28668 },
		{ "J2B_024", "KIT", 1, 460.75, -5218.15, -1.0000, -0.0000, 45, 37.5, 33, "mid0", "", "Kit", 2, 7.5, 1.4, "D", 4496 },
		{ "J2B_025", "KIT", 1, 460.75, -5284.32, -1.0000, -0.0000, 30, 37.5, 33, "mid0", "", "Kit", 2, 7.5, 1.4, "A", 86393 },
		{ "J2B_026", "KIT", 1, 522.5, -5269.79, 0.2783, -0.9605, 45, 37.5, 33, "mid0", "", "Kit", 2, 7.5, 1.4, "A", 45390 },
		{ "J2B_027", "KIT", 1, 460.75, -4402.5, -1.0000, -0.0000, 45, 37.5, 33, "mid2", "", "Kit", 2, 7.5, 1.6, "D", 77231 },
		{ "J2B_028", "KIT", 1, 460.75, -4468.64, -1.0000, -0.0000, 30, 37.5, 33, "mid2", "", "Kit", 2, 7.5, 1.6, "B", 61730 },
		{ "J2B_029", "KIT", 1, 521.11, -4409.45, 0.2716, 0.9624, 37.5, 37.5, 33, "mid2", "", "Kit", 2, 7.5, 1.6, "A", 72079 },
		{ "J2B_030", "KIT", 1, 339.25, -4461.85, 1.0000, -0.0000, 45, 37.5, 33, "mid3", "", "Kit", 2, 7.5, -0.2, "B", 27650 },
		{ "J2B_031", "KIT", 1, 339.25, -4395.68, 1.0000, -0.0000, 30, 37.5, 33, "mid3", "", "Kit", 2, 7.5, -0.2, "B", 94806 },
		{ "J2B_032", "KIT", 1, 133.15, -4582.89, 0.7155, -0.6986, 45, 37.5, 33, "mid3", "", "Kit", 2, 7.5, -0.2, "D", 22639 },
		{ "J2B_033", "KIT", 1, 277.5, -4410.21, -0.2783, 0.9605, 45, 37.5, 33, "mid3", "", "Kit", 2, 7.5, -0.2, "A", 98380 },
		{ "J2B_034", "building_02", 0.64, 23.73, -4965.52, 0.9486, 0.3164, 89.33, 89.33, 50.56, "mid4", "", "Pack", 0, 6.4, 0.2, "", 0 },
		{ "J2B_035", "building_03", 0.78, 21.28, -4731.29, 0.9608, -0.2772, 143.45, 85.02, 61.64, "mid4", "", "Pack", 0, 7.8, 0.2, "", 0 },
		{ "J2B_036", "KIT", 1, 460.75, -5398.81, -1.0000, -0.0000, 45, 37.5, 33, "ne", "", "Kit", 2, 7.5, 1.4, "D", 1489 },
		{ "J2B_037", "building_04", 0.7, 644.29, -5391.13, 0.0000, -1.0000, 148.59, 93.74, 94.85, "ne", "", "Pack", 0, 7, 1.4, "", 0 },
		{ "J2B_038", "building_09", 0.76, 848.15, -5384.04, 0.0000, -1.0000, 199.12, 107.92, 79.42, "ne", "", "Pack", 0, 7.6, 1.4, "", 0 },
		{ "J2B_039", "building_02", 0.93, 1203.09, -5195.09, 1.0000, -0.0000, 129.81, 129.81, 73.47, "ne", "", "Pack", 0, 9.3, 1.4, "", 0 },
		{ "J2B_040", "building_01", 0.63, 1222.68, -5054.87, 1.0000, -0.0000, 90.64, 90.64, 73.71, "ne", "", "Pack", 0, 6.3, 1.4, "", 0 },
		{ "J2B_041", "building_02", 0.65, 1222.64, -4934.18, 1.0000, -0.0000, 90.73, 90.73, 51.35, "ne", "", "Pack", 0, 6.5, 1.4, "", 0 },
		{ "J2B_042", "KIT", 1, 1061.17, -5100.11, 0.6799, -0.7333, 45, 37.5, 33, "en", "", "Kit", 2, 7.5, 3.4, "D", 84974 },
		{ "J2B_043", "KIT", 1, 1097.02, -5040.3, 0.9625, -0.2712, 45, 37.5, 33, "en", "", "Kit", 2, 7.5, 3.4, "A", 43976 },
		{ "J2B_044", "KIT", 1, 1109.25, -4963.17, 1.0000, -0.0000, 45, 37.5, 33, "en", "", "Kit", 2, 7.5, 3.4, "B", 34182 },
		{ "J2B_045", "KIT", 1, 460.75, -4281.18, -1.0000, 0.0000, 45, 37.5, 33, "se", "", "Kit", 2, 7.5, 1.6, "D", 23700 },
		{ "J2B_046", "building_06", 0.64, 644.97, -4283.84, -0.0000, 1.0000, 149.94, 103.68, 137.62, "se", "", "Pack", 0, 6.4, 1.6, "", 0 },
		{ "J2B_047", "building_12", 0.82, 849.17, -4285.74, -0.0000, 1.0000, 198.45, 107.49, 85.69, "se", "", "Pack", 0, 8.2, 1.6, "", 0 },
		{ "J2B_048", "building_09", 0.76, 1077.96, -4285.96, -0.0000, 1.0000, 199.12, 107.92, 79.42, "se", "", "Pack", 0, 7.6, 1.6, "", 0 },
		{ "J2B_049", "building_12", 0.82, 1214.26, -4449.23, 1.0000, 0.0000, 198.45, 107.49, 85.69, "se", "", "Pack", 0, 8.2, 1.6, "", 0 },
		{ "J2B_050", "building_12", 0.71, 1221.47, -4664.37, 1.0000, 0.0000, 171.83, 93.07, 74.19, "se", "", "Pack", 0, 7.1, 1.6, "", 0 },
		{ "J2B_051", "KIT", 1, 1239.5, -4789.25, -0.0000, -1.0000, 45, 37.5, 33, "se", "", "Kit", 2, 7.5, 1.6, "D", 26611 },
		{ "J2B_052", "KIT", 1, 339.25, -5398.82, 1.0000, 0.0000, 45, 37.5, 33, "nw", "", "Kit", 2, 7.5, -0.3, "A", 64137 },
		{ "J2B_053", "building_03", 0.82, 61.15, -5306.28, 0.5877, 0.8091, 150.81, 89.38, 64.8, "nw", "", "Pack", 0, 8.2, -0.3, "", 0 },
		{ "J2B_054", "building_02", 0.63, 202.42, -5380.95, 0.3415, 0.9399, 87.94, 87.94, 49.77, "nw", "", "Pack", 0, 6.3, -0.3, "", 0 },
		{ "J2B_055", "building_04", 0.7, -54.29, -5391.13, -0.0000, -1.0000, 148.59, 93.74, 94.85, "nw", "", "Pack", 0, 7, -0.3, "", 0 },
		{ "J2B_056", "building_01", 0.7, -208.94, -5387.64, -0.0000, -1.0000, 100.71, 100.71, 81.9, "nw", "", "Pack", 0, 7, -0.3, "", 0 },
		{ "J2B_057", "building_01", 0.9, -203.26, -4975.26, -1.0000, 0.0000, 129.49, 129.49, 105.3, "nw", "", "Pack", 0, 9, -0.3, "", 0 },
		{ "J2B_058", "KIT", 1, -239.59, -5189.28, 0.9038, -0.4279, 45, 37.5, 33, "nw", "", "Kit", 2, 7.5, -0.3, "C", 16166 },
		{ "J2B_059", "KIT", 1, -158.07, -5247.27, -0.6539, 0.7566, 45, 37.5, 33, "nw", "", "Kit", 2, 7.5, -0.3, "A", 58364 },
		{ "J2B_060", "KIT", 1, 339.25, -4260.5, 1.0000, 0.0000, 45, 37.5, 33, "sw", "", "Kit", 2, 7.5, -0.2, "B", 6171 },
		{ "J2B_061", "building_09", 0.76, -214.04, -4700.44, -1.0000, 0.0000, 199.12, 107.92, 79.42, "sw", "", "Pack", 0, 7.6, -0.2, "", 0 },
		{ "J2B_062", "building_06", 0.69, -212.11, -4330.05, -1.0000, 0.0000, 161.65, 111.78, 148.37, "sw", "", "Pack", 0, 6.9, -0.2, "", 0 },
		{ "J2B_063", "building_12", 0.82, -50.77, -4285.74, -0.0000, 1.0000, 198.45, 107.49, 85.69, "sw", "", "Pack", 0, 8.2, -0.2, "", 0 },
		{ "J2B_064", "building_04", 0.7, 152.75, -4278.87, -0.0000, 1.0000, 148.59, 93.74, 94.85, "sw", "", "Pack", 0, 7, -0.2, "", 0 },
	}
	-- THE KIT'S BUDGET (72 "apply": Kit.estimate at run time): the offline count took 60 parts for a two-storey kit
	-- building up to 30 x 37.5, 75 a bigger one, 90 for three storeys (the coordinator's estimate); with those the densest
	-- 1,024 circle had this many parts to spare (tools/z2b_check.py 6, less the model's own error): if the kit's real
	-- estimates come to more, the frontage kit buildings go, the last laid first, until they fit
	ZB.kitSlack = 1000
	-- the L / U / pair groups round paved courts: id, kind, block, the court's middle x, z, its buildings
	ZB.groups = {
		{ "G1", "U", "mid0", 577.46, -5173.75, { "J2B_006", "J2B_007", "J2B_008" } },
		{ "G2", "pair", "mid2", 598.77, -4481.41, { "J2B_009", "J2B_010" } },
		{ "G3", "U", "mid3", 222.54, -4506.25, { "J2B_011", "J2B_012", "J2B_013" } },
		{ "G4", "L", "mid4", 22.06, -4833.4, { "J2B_014", "J2B_015" } },
		{ "G5", "U", "en", 995.83, -5007.85, { "J2B_016", "J2B_017", "J2B_018" } },
		{ "G6", "U", "nw", -205.23, -5118.45, { "J2B_019", "J2B_020", "J2B_021" } },
		{ "G7", "L", "ne", 1120, -5290, { "J2B_022", "J2B_023" } },
	}
	-- trees: x, z, kind (57_fill's Fall props); benches: x, z, facing x, z
	ZB.trees = {
		{ 566.42, -5179.62, "Palm" },
		{ 588.5, -5167.89, "Palm" },
		{ 611.02, -4488.19, "Palm" },
		{ 586.53, -4474.62, "Palm" },
		{ 233.58, -4500.38, "Palm" },
		{ 211.5, -4512.11, "Palm" },
		{ 22.28, -4820.9, "Palm" },
		{ 21.84, -4845.9, "Palm" },
		{ 1008.33, -5007.85, "Palm" },
		{ 983.33, -5007.85, "Palm" },
		{ -196.75, -5132.02, "Palm" },
		{ -213.71, -5104.88, "Palm" },
		{ 1107.5, -5290, "Palm" },
		{ 1132.5, -5290, "Palm" },
		{ 466.8, -5095.25, "Palm" },
		{ 582.79, -5038.31, "Palm" },
		{ 636.83, -4925.87, "Palm" },
		{ 627.95, -4752.79, "Palm" },
		{ 463, -4594.36, "Palm" },
		{ 582.57, -4649.01, "Palm" },
		{ 209.29, -4647.69, "Palm" },
		{ 250.45, -4987.76, "Palm" },
		{ 523.97, -5222.92, "Palm" },
		{ 575.75, -5167.7, "Palm" },
		{ 638.24, -5229.97, "Palm" },
		{ 697.57, -5166.72, "Palm" },
		{ 692.02, -5112.73, "Palm" },
		{ 528.78, -4490.79, "Palm" },
		{ 630.62, -4548.86, "Palm" },
		{ 691.18, -4604.4, "Palm" },
		{ 691.74, -4546.95, "Palm" },
		{ 692.91, -4490.98, "Palm" },
		{ 748.1, -4545.11, "Palm" },
		{ 117.34, -4530.38, "Palm" },
		{ 166.02, -4540.63, "Palm" },
		{ 219.66, -4420.23, "Palm" },
		{ 278.68, -4479.04, "Palm" },
		{ -47.1, -4928.83, "Palm" },
		{ 73.71, -5157.95, "Palm" },
		{ 70.94, -5123.98, "Palm" },
		{ 103, -5150.32, "Palm" },
		{ 107.38, -5119.96, "Tree3" },
		{ 100.7, -5089.85, "Tree1" },
		{ 135.24, -5191.46, "Tree1" },
		{ 140.87, -5150.9, "Palm" },
		{ 134.96, -5123.24, "Tree3" },
		{ 165.78, -5222.22, "Tree1" },
		{ 176.26, -5191.86, "Palm" },
		{ 166, -5157.14, "Palm" },
		{ 168.14, -5118.58, "Tree3" },
		{ 208.24, -5254.23, "Palm" },
		{ 205.64, -5217.5, "Palm" },
		{ 201.07, -5193.34, "Palm" },
		{ 205.38, -5153.53, "Tree3" },
		{ 243.56, -5261.02, "Palm" },
		{ 241.29, -5223.41, "Tree3" },
		{ 235.52, -5185.18, "Palm" },
		{ 271.27, -5256.87, "Palm" },
		{ 273.09, -5226.67, "Palm" },
		{ 269.85, -5186.15, "Tree1" },
		{ 312.72, -5286.32, "Palm" },
		{ 311.51, -5261.13, "Tree1" },
		{ 310.61, -5226.13, "Tree3" },
		{ 308.86, -5190.35, "Palm" },
		{ 338.79, -5259.16, "Palm" },
		{ 338.35, -5219.3, "Tree3" },
		{ 929.13, -5130.87, "Palm" },
		{ 931.12, -5085.81, "Palm" },
		{ 928.84, -5029.51, "Palm" },
		{ 993.58, -5136.44, "Palm" },
		{ 985.3, -5084.88, "Palm" },
		{ 986.67, -5028.96, "Palm" },
		{ 1097.21, -4907.84, "Palm" },
		{ 912.2, -4655.5, "Palm" },
		{ 906.52, -4619.04, "Palm" },
		{ 911.07, -4584.87, "Palm" },
		{ 945.08, -4796.86, "Palm" },
		{ 943.64, -4758.39, "Palm" },
		{ 942.62, -4730.08, "Palm" },
		{ 947.59, -4690.2, "Palm" },
		{ 944.56, -4659.94, "Palm" },
		{ 943.6, -4621.64, "Palm" },
		{ 943.39, -4589.19, "Palm" },
		{ 949.79, -4558.91, "Tree3" },
		{ 982.7, -4787.38, "Palm" },
		{ 976.49, -4756.05, "Palm" },
		{ 978.03, -4730.36, "Palm" },
		{ 984.6, -4689.92, "Palm" },
		{ 982.27, -4662.92, "Tree1" },
		{ 981.99, -4618.32, "Palm" },
		{ 980.31, -4592.84, "Tree3" },
		{ 973.42, -4554.62, "Palm" },
		{ 1008.41, -4789.39, "Palm" },
		{ 1013.75, -4759.34, "Palm" },
		{ 1013, -4719.92, "Palm" },
		{ 1007.91, -4687.36, "Palm" },
		{ 1007.82, -4658.38, "Tree1" },
		{ 1013.78, -4617.75, "Palm" },
		{ 1018.72, -4593.91, "Palm" },
		{ 1040.74, -4792.49, "Palm" },
		{ 1043.29, -4761.8, "Palm" },
		{ 1045.37, -4727.83, "Palm" },
		{ 1041.59, -4689.85, "Palm" },
		{ 1047.2, -4651.46, "Tree3" },
		{ 1045.65, -4620.72, "Tree3" },
		{ 1046.07, -4589.77, "Tree3" },
		{ 1083.8, -4793.06, "Tree1" },
		{ 1075.87, -4756.52, "Palm" },
		{ 1080.93, -4725.21, "Palm" },
		{ 1080.66, -4689.19, "Palm" },
		{ 1076.58, -4660.15, "Palm" },
		{ 1077.15, -4618.72, "Palm" },
		{ 1114.43, -4792.46, "Tree1" },
		{ 1114.8, -4754.51, "Palm" },
		{ 1117.8, -4721.47, "Palm" },
		{ 1108.86, -4690.46, "Tree3" },
		{ -242.83, -5304.01, "Palm" },
		{ -238.44, -5248.96, "Palm" },
		{ -238.68, -5129.23, "Palm" },
		{ -189.87, -5304.26, "Palm" },
		{ -124.51, -5299.76, "Palm" },
		{ -129.18, -5129.81, "Palm" },
		{ -126.54, -5081.55, "Palm" },
		{ -127.04, -5019.64, "Palm" },
		{ -69.67, -5298.79, "Palm" },
		{ -73.55, -5242.78, "Palm" },
		{ -68.3, -5189.37, "Palm" },
		{ -15.14, -5248.39, "Palm" },
		{ -13.63, -5190.85, "Palm" },
		{ 32.52, -5414.25, "Palm" },
		{ 90.14, -5411.43, "Palm" },
		{ 260.84, -5412.15, "Palm" },
		{ 423.42, -4927.42, "Palm" },
		{ 463.99, -4903.99, "Palm" },
		{ 487.42, -4863.42, "Palm" },
		{ 487.42, -4816.58, "Palm" },
		{ 463.99, -4776.01, "Palm" },
		{ 423.42, -4752.58, "Palm" },
		{ 312.58, -4863.42, "Palm" },
		{ 336.01, -4903.99, "Palm" },
		{ 376.58, -4927.42, "Palm" },
	}
	ZB.benches = {
		{ 222.5, -5167.23, -0.7071, -0.7071 },
		{ 180.07, -5167.23, 0.7071, -0.7071 },
		{ 180.07, -5209.66, 0.7071, 0.7071 },
		{ 222.5, -5209.66, -0.7071, 0.7071 },
		{ 1028.97, -4656.15, -0.7071, -0.7071 },
		{ 986.54, -4656.15, 0.7071, -0.7071 },
		{ 986.54, -4698.58, 0.7071, 0.7071 },
		{ 1028.97, -4698.58, -0.7071, 0.7071 },
		{ 414.83, -4885.65, -0.3090, 0.9511 },
		{ 438.83, -4868.21, -0.8090, 0.5878 },
		{ 448, -4840, -1.0000, 0.0000 },
		{ 438.83, -4811.79, -0.8090, -0.5878 },
		{ 414.83, -4794.35, -0.3090, -0.9511 },
		{ 385.17, -4794.35, 0.3090, -0.9511 },
		{ 361.17, -4811.79, 0.8090, -0.5878 },
		{ 352, -4840, 1.0000, -0.0000 },
		{ 361.17, -4868.21, 0.8090, 0.5878 },
		{ 385.17, -4885.65, 0.3090, 0.9511 },
	}
	-- 7. JACKPOT CIRCUS's island: the Lucky Star (a gilded star on a marble obelisk on a stepped plinth in a fountain
	-- basin), its lamps (x, z, the arm's way x, z)
	ZB.circus = {
		centre = V3(400, 0, -4840),
		plinth = { { 24, 2.4 }, { 18, 2.4 }, { 12.5, 2.4 } },
		basin = { rOut = 36, rIn = 33.4, h = 2.6, n = 24 },
		shaft = { { 10, 30 }, { 9, 30 }, { 8, 30 }, { 7, 22 } },
		star = { r = 14, inner = 6, gap = 4 },
		lamps = { { 420.28, -4888.97, -0.3827, 0.9239 }, { 448.97, -4860.28, -0.9239, 0.3827 }, { 448.97, -4819.72, -0.9239, -0.3827 }, { 420.28, -4791.03, -0.3827, -0.9239 }, { 379.72, -4791.03, 0.3827, -0.9239 }, { 351.03, -4819.72, 0.9239, -0.3827 }, { 351.03, -4860.28, 0.9239, 0.3827 }, { 379.72, -4888.97, 0.3827, 0.9239 } },
	}
	ZB.look = { walls = { { 236, 224, 196 }, { 226, 200, 152 }, { 212, 166, 140 }, { 196, 128, 96 }, { 222, 196, 150 }, { 232, 214, 178 } },
		trim = { 200, 162, 64 } }
	local GRASS = {}
	for _, g in ZB.grass do
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for i = 1, #g, 2 do
			x0, x1, z0, z1 = math.min(x0, g[i]), math.max(x1, g[i]), math.min(z0, g[i + 1]), math.max(z1, g[i + 1])
		end
		table.insert(GRASS, { poly = g, x0 = x0, x1 = x1, z0 = z0, z1 = z1 })
	end
	function ZB.grassAt(x: number, z: number): boolean
		for _, g in GRASS do
			if x > g.x0 and x < g.x1 and z > g.z0 and z < g.z1 then
				local s, ins = g.poly, false
				local n = #s // 2
				for i = 1, n do
					local j = i % n + 1
					local ax, az, bx, bz = s[2 * i - 1], s[2 * i], s[2 * j - 1], s[2 * j]
					if (az > z) ~= (bz > z) and x < ax + (bx - ax) * (z - az) / (bz - az) then ins = not ins end
				end
				if ins then return true end
			end
		end
		return false
	end
	-- THE GROUND (contract G1: the layout's own, W.height asks ZB.groundAt first inside the seams): in a lot its level
	-- 0.2 under (a garden's grass, a paving on the rest; THE MOUND's plaza, ramp and landing and THE PIT's ramp their own);
	-- on a sidewalk its street's y 0.2 under; on a deck 1.4 under (40_roads' cap lowers it 1.2 more); nil elsewhere
	local LOTS = {}
	for _, b in ZB.blocks do
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for i = 1, #b.lot, 2 do
			x0, x1, z0, z1 = math.min(x0, b.lot[i]), math.max(x1, b.lot[i]), math.min(z0, b.lot[i + 1]), math.max(z1, b.lot[i + 1])
		end
		table.insert(LOTS, { b = b, x0 = x0, x1 = x1, z0 = z0, z1 = z1 })
	end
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
	ZB.inPoly = inPoly
	-- the district's decks' middle lines in a 64-stud grid: { ax, az, ay, bx, bz, by, half }
	local SEG = {}
	for _, ch in W.Chains do
		if table.find(ZB.chains, ch.name) then
			for i = 2, #ch.pts do
				local a, b = ch.pts[i - 1], ch.pts[i]
				local s = { a.X, a.Z, a.Y, b.X, b.Z, b.Y, ch.width / 2 }
				for gx = math.floor((math.min(a.X, b.X) - 40) / 64), math.floor((math.max(a.X, b.X) + 40) / 64) do
					for gz = math.floor((math.min(a.Z, b.Z) - 40) / 64), math.floor((math.max(a.Z, b.Z) + 40) / 64) do
						local key = gx * 4096 + gz
						SEG[key] = SEG[key] or {}
						table.insert(SEG[key], s)
					end
				end
			end
		end
	end
	-- the street's y at (x, z) and how far off its deck's middle line (nil: no deck of the district within 40)
	function ZB.streetAt(x: number, z: number): (number?, number?, number?)
		local list = SEG[math.floor(x / 64) * 4096 + math.floor(z / 64)]
		if not list then return nil end
		local best, y, half = math.huge, 0, 0
		for _, s in list do
			local dx, dz = s[4] - s[1], s[5] - s[2]
			local L2 = dx * dx + dz * dz
			local t = if L2 < 1e-12 then 0 else math.clamp(((x - s[1]) * dx + (z - s[2]) * dz) / L2, 0, 1)
			local qx, qz = s[1] + dx * t, s[2] + dz * t
			local d = math.sqrt((x - qx) ^ 2 + (z - qz) ^ 2)
			if d < best then best, y, half = d, s[3] + (s[6] - s[3]) * t, s[7] end
		end
		if best > 40 then return nil end
		return y, best, half
	end
	local M, PIT = ZB.mound, ZB.pit
	local function moundAt(x: number, z: number): number?
		local r = math.sqrt((x - M.c.X) ^ 2 + (z - M.c.Z) ^ 2)
		if r <= M.r then return M.y - 0.2 end
		if r < M.r or r > M.rOut then return nil end
		local a = math.deg(math.atan2(x - M.c.X, -(z - M.c.Z))) % 360
		local da = (a - M.a0) % 360
		if da <= M.a1 - M.a0 and r >= M.rIn then
			local aa = M.a0 + da
			for k = 1, #M.ramp - 1 do
				local p, q = M.ramp[k], M.ramp[k + 1]
				if aa >= p[1] and aa <= q[1] then return p[2] + (q[2] - p[2]) * (aa - p[1]) / (q[1] - p[1]) - 0.2 end
			end
		elseif da > M.a1 - M.a0 and da <= M.a2 - M.a0 then -- (the landing: in over the ring wall's gap to the plaza)
			return M.y - 0.2
		end
		return nil
	end
	local function pitAt(x: number, z: number): number?
		local v = (x - ZB.centre.X) * PIT.dx + (z - ZB.centre.Z) * PIT.dz
		local u = (x - ZB.centre.X) * -PIT.dz + (z - ZB.centre.Z) * PIT.dx
		if math.abs(u) > PIT.w / 2 then return nil end
		local r0, r1 = PIT.ramp[1][1], PIT.ramp[#PIT.ramp][1]
		if v > r0 or v < r1 then return nil end
		for k = 1, #PIT.ramp - 1 do
			local p, q = PIT.ramp[k], PIT.ramp[k + 1]
			if v <= p[1] and v >= q[1] then return p[2] + (q[2] - p[2]) * (p[1] - v) / (p[1] - q[1]) - 1.0 end
		end
		return nil
	end
	function ZB.groundAt(x: number, z: number): (number?, string?)
		if not inDistrict(x, z) then return nil end
		for _, l in LOTS do
			if x > l.x0 and x < l.x1 and z > l.z0 and z < l.z1 and inPoly(l.b.lot, x, z) then
				if l.b.id == "island" then
					local h = moundAt(x, z)
					if h then return h, "Pavement" end
				elseif l.b.id == PIT.block then
					local h = pitAt(x, z)
					if h then return h, "Pavement" end
				end
				return l.b.level - 0.2, if l.b.kind == "garden" then "Grass" else "Pavement"
			end
		end
		local y, d, half = ZB.streetAt(x, z)
		if not y then return nil end
		if d <= half then return y - 1.4, "Ground" end
		return y - 0.2, "Pavement"
	end
	ZB.spots = { { "Starburst's circus (Z2b)", V3(400, 0, -4840) }, { "Starburst's rim, east (Z2b)", V3(900, 15.53, -4840) } }
end
table.sort(W.Signals) -- (south's way: a junction's place in RoadNetwork.Signals sets its lights' offset)

----------------------------------------------------------------------------------------
-- WHERE A DECK IS, in 128-stud grids: this layout's decks (their ends trimmed back, or reaching on over a crossing) as
-- far out as the hills feel them (350 off the edge), with south's Halo Bridge's first piece on the old shore (level, on
-- the ground: it keeps its bed when Halo City's old ground is reshaped); and the Midway, which stays where it is (the
-- reshape keeps City 2's own ground along it)
----------------------------------------------------------------------------------------
local FEEL = 350
local function put(grid: any, s: any, reach: number)
	for gx = math.floor((math.min(s.ax, s.bx) - s.full - reach) / 128), math.floor((math.max(s.ax, s.bx) + s.full + reach) / 128) do
		for gz = math.floor((math.min(s.az, s.bz) - s.full - reach) / 128), math.floor((math.max(s.az, s.bz) + s.full + reach) / 128) do
			local key = gx * 4096 + gz
			grid[key] = grid[key] or {}
			table.insert(grid[key], s)
		end
	end
end
-- how far (x, z) is from the edge of the nearest deck in `grid` (negative on one; math.huge where none is near)
local function gap(grid: any, x: number, z: number): number
	local list = grid[math.floor(x / 128) * 4096 + math.floor(z / 128)]
	if not list then return math.huge end
	local best = math.huge
	for _, s in list do best = math.min(best, (segD(s.ax, s.az, s.bx, s.bz, x, z)) - s.full) end
	return best
end
local NEAR, KEEP = {}, {}
for _, ch in W.Chains do
	for i = 2, #ch.pts do
		local a, b = ch.pts[i - 1], ch.pts[i]
		if i == 2 and ch.trim0 then a += (b - a).Unit * ch.trim0 end
		if i == #ch.pts and ch.trim1 then b += (a - b).Unit * ch.trim1 end
		put(NEAR, { ax = a.X, az = a.Z, bx = b.X, bz = b.Z, full = ch.width / 2 }, FEEL)
	end
end
put(NEAR, { ax = 8900, az = 2050, bx = 8900, bz = 2200, full = HALF }, FEEL) -- (south's HaloBridgeStub0, level on land)
for _, ch in C2.Chains do
	if ch.name == "Midway" then
		for i = 2, #ch.pts do
			put(KEEP, { ax = ch.pts[i - 1].X, az = ch.pts[i - 1].Z, bx = ch.pts[i].X, bz = ch.pts[i].Z, full = ch.width / 2 }, 275)
		end
	end
end
assert(next(KEEP), "city2/layout.lua has no Midway")
function W.roadGap(x: number, z: number): number
	return gap(NEAR, x, z)
end

----------------------------------------------------------------------------------------
-- THE GROUND
----------------------------------------------------------------------------------------
-- RULE 4's level pads: Jackpot City's box grown by 150 (sand; paved inside the box), each town's box grown by 80 (grass),
-- the north cape
local PADS = {
	{ box = grow(JACKPOT, 150), mat = "Sand" },
	{ box = grow(TOWN.W, 80), mat = "Grass" }, { box = grow(TOWN.E, 80), mat = "Grass" }, { box = grow(TOWN.N, 80), mat = "Grass" },
	{ box = { x0 = -900, x1 = 1500, z0 = -9500, z1 = -8600 }, mat = "Grass" },
}
-- the distance to the nearest pad (0 on one) and, on one, its ground
local function padAt(x: number, z: number): (number, string?)
	if boxD(JACKPOT, x, z) <= 0 then return 0, "Pavement" end
	local best = math.huge
	for _, p in PADS do
		local d = boxD(p.box, x, z)
		if d <= 0 then return 0, p.mat end
		best = math.min(best, d)
	end
	return best, nil
end
-- Jackpot City's desert (the contract's corners)
local DESERT = { { -2600, -3300 }, { -3300, -6300 }, { -1500, -8000 }, { 2000, -8000 }, { 3900, -6500 }, { 3600, -3500 }, { 1500, -3100 } }
-- level ground's material: paved in Jackpot City's box, sand on its pad, in the desert and by the shore, else grass
local function surface(x: number, z: number, d: number): string
	if boxD(JACKPOT, x, z) <= 0 then return "Pavement" end
	if d > -14 or polyD(DESERT, x, z) <= 0 or boxD(PADS[1].box, x, z) <= 0 then return "Sand" end
	return "Grass"
end
-- RULE 5's hills (City 2's W.hills manner, a noise of its own): long rolling ridges up to 45 high on grass; in the desert
-- dunes at most 12 high, the two blended over 200 outside its edge
local function hills(x: number, z: number, desertD: number): number
	local f = 0.5 * math.sin(x / 520 + 0.9) * math.cos(z / 470 - 1.7) + 0.32 * math.sin((x - z) / 310 + 2.1) + 0.18 * math.cos((1.3 * x + z) / 190 - 0.6)
	local grass = 45 * (math.max(0, f + 0.25) / 1.25) ^ 1.4
	local g = 0.6 * math.sin((0.8 * x + 0.6 * z) / 150 + 0.4) + 0.4 * math.sin((0.6 * x - 0.8 * z) / 90 + 1.3)
	local dunes = 12 * ((g + 1) / 2) ^ 1.2
	return grass + (dunes - grass) * smooth((200 - desertD) / 200)
end
-- RULE 6, THE SEAM WITH TODAY'S TERRAIN: along the edges where the new land meets today's (W.Seam: the old map's west
-- edge, the north edge of the old map and of City 2's slab, City 2's east edge), 20_terrain.lua reads the old ground's
-- top every 16 studs at apply time (only Studio knows it) and hands it here (W.setSeam). The new ground carries that
-- height on, falling off to 0 over 320 studs, so a backdrop mountain cut by the old edge runs out as a hill instead of
-- ending in a wall (rule 5's hills grow in over the same 320). Deck corridors win.
local SEAM_FALL = 320
W.Seam = {
	{ a = P(OLD[1].x0, OLD[1].z0), b = P(OLD[1].x0, W.OldShore), inward = V3(1, 0, 0) },
	{ a = P(OLD[1].x0, OLD[1].z0), b = P(SLAB2.x1, SLAB2.z0), inward = V3(0, 0, 1) },
	{ a = P(SLAB2.x1, SLAB2.z0), b = P(SLAB2.x1, W.OldShore), inward = V3(-1, 0, 0) },
}
local SEAM = nil -- (the edge's 16-stud pieces in a 128-stud grid, once handed over)
function W.setSeam(lines: { { any } })
	SEAM = {}
	for _, samples in lines do
		for k = 2, #samples do
			local a, b = samples[k - 1], samples[k]
			put(SEAM, { ax = a.p.X, az = a.p.Z, bx = b.p.X, bz = b.p.Z, full = 0, ha = math.max(0, a.h - W.SURF), hb = math.max(0, b.h - W.SURF) }, SEAM_FALL)
		end
	end
end
-- NO SEAM HANDED OVER ("reshape", and every reader but "apply"): the seam along City 2's east edge (W.Seam[3]) as that
-- "apply" read it on 2026-11-21: City 2's own ground 2 studs inside the edge, every 16 studs, from City 2's own layout
-- (its terrain was written from that function; up to 36 high there). So a tile east of that edge written again by
-- "reshape" meets City 2's ground as the tiles beside it do. The two other edges are the old map's (its backdrop
-- mountains: only Studio knows them): no tile of W.Reshape lies within SEAM_FALL of them (asserted below).
local function defaultSeam()
	local s = W.Seam[3]
	local along = (s.b - s.a).Unit
	local samples = {}
	for k = 0, math.floor((s.b - s.a).Magnitude / 16) do
		local p = s.a + along * (16 * k)
		local q = p + s.inward * 2
		table.insert(samples, { p = p, h = (C2.height(q.X, q.Z)) })
	end
	W.setSeam({ samples })
end
local function seamAt(x: number, z: number): number
	if not SEAM then defaultSeam() end
	local list = SEAM and SEAM[math.floor(x / 128) * 4096 + math.floor(z / 128)]
	if not list then return 0 end
	local best = 0
	for _, s in list do
		local d, u = segD(s.ax, s.az, s.bx, s.bz, x, z)
		if d < SEAM_FALL then best = math.max(best, (s.ha + (s.hb - s.ha) * u) * (1 - smooth(d / SEAM_FALL))) end
	end
	return best
end
-- the ground's height and material at (x, z), the contract's rules in their order
function W.height(x: number, z: number): (number, string)
	local d = shoreD(x, z)
	-- (contract Z2b + G1: STARBURST's ground is its own: its lots at their levels, its sidewalks and decks with their streets)
	if W.Z2b and d <= 0 then
		local zh, zm = W.Z2b.groundAt(x, z)
		if zh then return zh, zm end
	end
	-- RULE 1, the sea: south's beach (36 wide down to -4.6), then down to the floor over 114
	if d > 0 then
		if d < 36 then return W.SURF + (-4.6 - W.SURF) * (d / 36), "Sand" end
		if d < 150 then return -4.6 + (W.FLOOR + 4.6) * smooth((d - 36) / 114), "Sand" end
		return W.FLOOR, "Sand"
	end
	-- ("reshape" of Halo City's old ground only) the Midway stays where it is: City 2's own ground along it, but where
	-- City 2's old beltway lay (its west junction, now this layout's Eastway)
	local inSlab2 = x >= SLAB2.x0 and x <= SLAB2.x1 and z >= SLAB2.z0 and z <= SLAB2.z1
	local kept = if inSlab2 then gap(KEEP, x, z) else math.huge
	if kept < 75 and C2.beltD(x, z) > 45 then return C2.height(x, z) end
	-- RULE 3: under this layout's decks bare ground 1.2 under the plain's level, within 90 of a deck's edge level ground
	-- (on the moved beltway's own deck, rule 2)
	local g = gap(NEAR, x, z)
	local near = boxD(BELT_BOX, x, z) < 800
	local bD = if near then beltNew(x, z) else math.huge
	if g < 90 and bD > 45 then
		if g < -5 then return W.SURF - 1.2, "Ground" end
		return W.SURF, surface(x, z, d)
	end
	-- RULE 2: Halo City's new ground = City 2's own, moved (its terraces, the benches under its roads, its paved core),
	-- blended into the land round it from 500 to 800 off its beltway. (South of the beltway City 2's own ground ran into
	-- its old shore 240 out; that shore did not move, so there City 2's ground fades into this land's over the last 46
	-- before its beach: City 2's woods stand 60+ from that shore.)
	local zo = z - MOVE.z
	local w2 = if near then (1 - smooth((bD - 500) / 300)) * smooth((C2.Shore - 14 - zo) / 46) else 0
	if w2 >= 1 then return C2.height(x - MOVE.x, zo) end
	-- RULE 4: the level pads
	local pd, padMat = padAt(x, z)
	local mDeck = smooth((math.min(g, kept) - 90) / 260) * smooth(pd / FEEL)
	local h, mat
	if padMat then
		h, mat = W.SURF, padMat
	else
		-- RULE 5: rolling hills, 0 at 90 off any deck's edge and at a pad's, full from 350; fading out toward the shore
		-- and the moved beltway (as City 2's own hills do) and, outside today's terrain, in from its edge, where rule 6's
		-- seam carries today's ground on
		local desertD = polyD(DESERT, x, z)
		local od = oldD(x, z)
		local m = mDeck * smooth((-d - 120) / 400) * smooth((bD - 120) / 500) * (if od > 0 then smooth(od / SEAM_FALL) else 1)
		h = W.SURF + hills(x, z, desertD) * m + (if od > 0 then seamAt(x, z) * mDeck * smooth((-d - 14) / 120) else 0)
		mat = if d > -14 or desertD <= 0 then "Sand" else "Grass"
	end
	-- ("reshape" only) City 2's own ground kept from 380 off its old beltway on and along the Midway, so the reshaped
	-- tiles meet the ones left as they are; near this layout's decks flattened as its hills are
	if inSlab2 then
		local wOld = math.max(smooth((C2.beltD(x, z) - 120) / 260), 1 - smooth((kept - 75) / 200))
		if wOld > 0 then
			local h2, m2 = C2.height(x, z)
			h += (W.SURF + (h2 - W.SURF) * mDeck - h) * wOld
			if wOld >= 0.5 then mat = m2 end
		end
	end
	if w2 > 0 then
		local h2, m2 = C2.height(x - MOVE.x, zo)
		h += (h2 - h) * w2
		if w2 >= 0.5 then mat = m2 end
	end
	return math.max(h, W.SURF), mat
end

----------------------------------------------------------------------------------------
-- "reshape" (20_terrain.lua): tiles that hold terrain today, written again from this layout's height, at least to 72
-- (no record: its undo is the same run with the layout that wrote them before).
-- HALO CITY'S OLD GROUND (W.ReshapeHalo; the third layout's W.Reshape, run on 2026-11-21): City 2's own tiles (its slab
-- on 256s from (4000, -2400)) within 520 of its old beltway (City 2's W.beltD on a 9 x 9 lattice of the tile) and east
-- of x 6,400 (from their west edge): City 2 wrote its old ground to its top + 6, the hills at most 62 high.
-- THE TRIM (W.Reshape): every tile on which the third layout's ground and the fourth's can differ, on a 9 x 9 lattice
-- of the tile:
--   a point whose distance to the shore changed, where either land or its beach lies (within 150 off a shore: beyond
--   it both are sea floor) and within 520 inland of a shore (the hills' fade toward the shore ends there: deeper in
--   both lands' ground is the same); or
--   a point within a highway's reach (its half width + FEEL) of a stretch only one layout has: the Westway west of
--   x -7,950; the Eastway east of x 11,348, where the third layout's bend began;
-- each grown by 24 for the lattice's 32-stud mesh. Its tiles are this layout's own (W.Slabs: the ones "apply" wrote
-- and recorded) and, round the Eastway's old bend, City 2's that the Halo reshape wrote. The list is the same with
-- _G.MX_MAIN_V3 set: the same tiles are written whichever way the ground is turned.
-- Where a tile was land and is sea now the writer must still lay it voxel by voxel: W.sdf above.
----------------------------------------------------------------------------------------
do
	local halo = {}
	for x = SLAB2.x0, SLAB2.x1 - 1, 256 do
		for z = SLAB2.z0, SLAB2.z1 - 1, 256 do
			local x1, z1 = math.min(x + 256, SLAB2.x1), math.min(z + 256, SLAB2.z1)
			local nearest = math.huge
			for i = 0, 8 do
				for k = 0, 8 do nearest = math.min(nearest, C2.beltD(x + (x1 - x) * i / 8, z + (z1 - z) * k / 8)) end
			end
			if x >= 6400 and nearest <= 520 then table.insert(halo, { x0 = x, x1 = x1, z0 = z, z1 = z1 }) end
		end
	end
	W.ReshapeHalo = { tiles = halo, clearTo = 72 }
	local coreWas, coreNow = coreOf(LAND_V3), coreOf(LAND_V4)
	local MESH = 24
	local TAILS = { { -7950, 0, -9400, 0 }, { 11348, 576, 11400, 576 }, { 11400, 576, 13000, 300 }, { 13000, 300, 14150, 120 }, { 11348, 576, 11900, 576 } }
	local function differs(x: number, z: number): boolean
		local a, b = polyD(coreWas, x, z) - ROUND, polyD(coreNow, x, z) - ROUND
		if math.abs(a - b) > 0.01 and math.min(a, b) < 150 + MESH and math.max(a, b) > -520 - MESH then return true end
		for _, t in TAILS do
			if (segD(t[1], t[2], t[3], t[4], x, z)) < HALF + FEEL + MESH then return true end
		end
		return false
	end
	-- (the two lands are one between x -5,600 and 10,800: only tiles outside that stretch are looked at; a tile of the
	-- list on its edge would show the stretch is too narrow)
	local WEST, EAST = -5600, 10800
	local trim = {}
	local function look(x0: number, x1: number, z0: number, z1: number)
		if x0 < WEST or x1 > EAST then
			-- (cheap first, from the tile's middle: a distance changes by no more than the way gone, a tile's half
			-- diagonal is 182)
			local cx, cz, far = (x0 + x1) / 2, (z0 + z1) / 2, 182
			local a, b = polyD(coreWas, cx, cz) - ROUND, polyD(coreNow, cx, cz) - ROUND
			local near = math.min(a, b) < 150 + MESH + far and math.max(a, b) > -520 - MESH - far
			for _, t in TAILS do
				if (segD(t[1], t[2], t[3], t[4], cx, cz)) < HALF + FEEL + MESH + far then near = true end
			end
			if not near then return end
			for i = 0, 8 do
				for k = 0, 8 do
					if differs(x0 + (x1 - x0) * i / 8, z0 + (z1 - z0) * k / 8) then
						assert(not (x0 >= WEST - 256 and x0 < WEST) and not (x1 > EAST and x1 <= EAST + 256), "the trim reaches the stretch of tiles that is not looked at")
						table.insert(trim, { x0 = x0, x1 = x1, z0 = z0, z1 = z1 })
						return
					end
				end
			end
		end
	end
	for _, S in W.Slabs do
		for x = S.x0, S.x1 - 1, 256 do
			for z = S.z0, S.z1 - 1, 256 do look(x, math.min(x + 256, S.x1), z, math.min(z + 256, S.z1)) end
		end
	end
	for _, t in halo do look(t.x0, t.x1, t.z0, t.z1) end
	-- (the default seam covers City 2's east edge only: no tile of the trim near the old map's two seam lines)
	for _, t in trim do
		for n = 1, 2 do
			local s = W.Seam[n]
			local dx, dz = math.max(t.x0 - math.max(s.a.X, s.b.X), 0, math.min(s.a.X, s.b.X) - t.x1), math.max(t.z0 - math.max(s.a.Z, s.b.Z), 0, math.min(s.a.Z, s.b.Z) - t.z1)
			assert(dx * dx + dz * dz > SEAM_FALL * SEAM_FALL, "a tile of the trim lies within the old map's seam")
		end
	end
	W.ReshapeTrim = { tiles = trim, clearTo = 72 }
	W.Reshape = if _G.MX_RESHAPE == "halo" then W.ReshapeHalo else W.ReshapeTrim
end

----------------------------------------------------------------------------------------
-- 10_CLEAR's BEDS: every chain's deck. The two that leave an existing highway square on open its barrier as south's
-- Halo Bridge did at the beltway (half the road + NOSE each side of the line: the slip roads' nose fills it): the Ring's
-- outer barrier and sound wall at RN_N, the moved beltway's south barrier at C2BS_33 (its line taken from that node).
-- The Westway's first piece opens the Coast's outer barrier round its bend at C003 as south's Coast Bridge does at C150
-- (its fork: the bend, the first `open` studs, `across` each side). The old walls in a bed go too; per bed the tallest
-- terrain and thing over its line.
----------------------------------------------------------------------------------------
W.Beds = {}
local LEAVES = {
	NorthSpurStub0 = { leaves = { "Roads", "Ring" }, across = HALF + NOSE },
	HaloSpurStub1 = { leaves = { "Roads", "City2", "BeltS" }, across = HALF + NOSE },
	WestwayStub0 = with(WW.fork, { leaves = { "Roads", "Coast" } }),
}
for _, ch in W.Chains do
	local bed = with(LEAVES[ch.name] or {}, { name = ch.name, pts = ch.pts, half = ch.width / 2 })
	if ch.nodes[#ch.nodes] == "C2BS_33" then
		bed.pts = {}
		for i = #ch.pts, 1, -1 do table.insert(bed.pts, ch.pts[i]) end
	end
	table.insert(W.Beds, bed)
end
W.TallestInBeds = true
-- THE OLD WALLS the new land opens (10_clear in its beds, 70_border all of them): the parts of Map.EdgeWall (the west
-- wall x -2,190; City 2's north wall z -1,540 and east wall x 11,150), Map.EdgeWallNorth (z -1,540), Map.EdgeBlock (just
-- behind those) and Map.Bounds (x -2,312, z -1,562, x 11,162) standing on the old west, north and east lines, south to
-- the old south bound's line z 2,962
W.OldWalls = { folders = { "EdgeWall", "EdgeWallNorth", "EdgeBlock", "Bounds" }, inBeds = true, boxes = {
	{ x0 = -2342, x1 = -2160, z0 = -1592, z1 = 2992 },
	{ x0 = -2342, x1 = 11192, z0 = -1592, z1 = -1510 },
	{ x0 = 11120, x1 = 11192, z0 = -1592, z1 = 2992 },
} }

----------------------------------------------------------------------------------------
-- THE BORDER (70_border.lua), closed round the world in the sea outside every shore; its first five corners are south's
-- own (its pieces there stay where they stand). The world's box follows it.
----------------------------------------------------------------------------------------
W.Border = { V3(900, 0, 9900), V3(2500, 0, 10700), V3(13500, 0, 10700), V3(15400, 0, 9900), V3(15400, 0, 6400), V3(15000, 0, 2900),
	V3(15400, 0, -2500), V3(15400, 0, -6200), V3(12600, 0, -8700), V3(6500, 0, -8900), V3(2700, 0, -9100), V3(1800, 0, -10300),
	V3(-1200, 0, -10300), V3(-2000, 0, -9200), V3(-4900, 0, -7500), V3(-7200, 0, -4900), V3(-10000, 0, -2700), V3(-10700, 0, 300),
	V3(-9600, 0, 3300), V3(-2312, 0, 4600) }
W.BorderClosed = true
W.Bounds = { x0 = -10712, x1 = 15412, z0 = -10312, z1 = 10712 }
W.OldBounds = { x0 = -2300, x1 = 15412, z0 = -1550, z1 = 10712 } -- (south's W.Bounds)
-- (90_check.lua "count") the middles of Jackpot City and the three towns
W.Spots = {
	{ "Jackpot City's middle", V3((JACKPOT.x0 + JACKPOT.x1) / 2, 0, (JACKPOT.z0 + JACKPOT.z1) / 2) },
	{ "the west town's middle", V3((TOWN.W.x0 + TOWN.W.x1) / 2, 0, (TOWN.W.z0 + TOWN.W.z1) / 2) },
	{ "the east town's middle", V3((TOWN.E.x0 + TOWN.E.x1) / 2, 0, (TOWN.E.z0 + TOWN.E.z1) / 2) },
	{ "the north town's middle", V3((TOWN.N.x0 + TOWN.N.x1) / 2, 0, (TOWN.N.z0 + TOWN.N.z1) / 2) },
}

----------------------------------------------------------------------------------------
-- THE MAPS (75_map.lua; 94_map_check.lua measures them): what this region adds to UI/MapData between --[[MXMB]] ..
-- --[[MXME]] (`marks`), as one row of MinimapPOI's DISTRICTS and one of MapRoadNames' NAMES (comment `row`). It draws
-- only where neither the old map's own data (inside BASE, City 2's bounds) nor south's sea (below BASE) draws: `over` =
-- west of BASE, north of it, and east of it down to where south's sea begins. There: the sea round the land (in bands:
-- the land is not convex, so its stretches on each line are marched for; and a ring along the shore), the beach, the
-- desert as sand less its grass pads (on the ground rule 4's pads win: the north town's reaches into it), Jackpot
-- City's paving (W.Grids' paved), JACKPOT CITY at its middle (the user's name; the towns have none yet), the new
-- highways' and the Strip's names. Its bounds are laid over whatever line stands (`overBounds`: its box holds them all).
-- (the fourth layout) THE WEST LAND AND THE EAST LAND NOW REACH INTO THIS LAYOUT'S BOUNDS, and 75_map.lua draws a box's
-- sea wherever this layout's own land is not: so `over` leaves out where the neighbours' lands lie. West, it begins at
-- x -9,050, the middle of the sea between the two lands (layouts/west.lua's map ends there: its MAP_EDGE). East, it
-- steps back along the sea between Halo City's cape, the trimmed coast and the east land's north-west shore: east of
-- x 14,760 between z -2,900 and -2,440, east of x 13,350 from there south (layouts/east.lua's map takes those: its
-- boxes). Where the two layouts' boxes overlap both hold only sea. Until the west's and the east's own 75_map.lua
-- "apply" have run, the strips left out show as land on the maps.
----------------------------------------------------------------------------------------
do
	local BASE = { x0 = -2300, x1 = 11150, z0 = -1550, z1 = 2950 }
	local B = W.Bounds
	local SPLIT = if AS_BUILT then { west = B.x0, xa = B.x1, xb = B.x1, za = BASE.z0, zb = BASE.z0 } else { west = -9050, xa = 14760, xb = 13350, za = -2900, zb = -2440 }
	-- one row per chain; the Halo Bridge North carries south's bridge's name, so the two draw as one road
	local NAME = { Eastway = "Eastway", HaloBridgeNorth = "Halo Bridge", HaloSpur = "Halo Spur", MesaRoad = "Mesa Road", NorthSpur = "North Spur",
		Westway = "Westway" }
	local roads = {}
	for _, ch in W.Chains do
		local base = (string.gsub(ch.name, "Stub[01]$", ""))
		if ch.kind == "highway" and NAME[base] then table.insert(roads, { ch.name, NAME[base] }) end
	end
	table.insert(roads, { "JStrip", "The Strip" })
	local holes = {}
	for _, p in PADS do
		if p.mat == "Grass" then table.insert(holes, p.box) end
	end
	local key = { x = (JACKPOT.x0 + JACKPOT.x1) / 2, z = (JACKPOT.z0 + JACKPOT.z1) / 2 }
	local halo = { x = 8900 + MOVE.x, z = 576 + MOVE.z } -- (City 2's centre, moved by T)
	-- (94_map_check.lua) where the minimap is looked at (true: inside the old map's canvas, a fair yardstick for the map
	-- without this region), what the canvas has to hold, the roads whose drawn widths it reads
	local need = { { "Halo City's new centre", halo.x, halo.z } }
	for _, s in W.Spots do table.insert(need, { s[1], s[2].X, s[2].Z }) end
	for _, f in FAR do table.insert(need, { f[1] .. "'s far end", f[2].X, f[2].Z }) end
	W.Map = {
		marks = "MXM", row = "MX MAIN", shore = W.Land, overBounds = true,
		over = if AS_BUILT then {
			{ x0 = B.x0, x1 = BASE.x0, z0 = B.z0, z1 = B.z1 },
			{ x0 = BASE.x0, x1 = B.x1, z0 = B.z0, z1 = BASE.z0 },
			{ x0 = BASE.x1, x1 = B.x1, z0 = BASE.z0, z1 = BASE.z1 },
		} else {
			{ x0 = SPLIT.west, x1 = BASE.x0, z0 = B.z0, z1 = B.z1 },
			{ x0 = BASE.x0, x1 = B.x1, z0 = B.z0, z1 = SPLIT.za },
			{ x0 = BASE.x0, x1 = SPLIT.xa, z0 = SPLIT.za, z1 = SPLIT.zb },
			{ x0 = BASE.x0, x1 = SPLIT.xb, z0 = SPLIT.zb, z1 = BASE.z0 },
			{ x0 = BASE.x1, x1 = SPLIT.xb, z0 = BASE.z0, z1 = BASE.z1 },
		},
		desert = { poly = DESERT, holes = holes },
		name = { id = "JackpotCity", label = "JACKPOT CITY", x = key.x, z = key.z },
		roads = roads,
		check = {
			at = { { "Downtown", 0, 0, true }, { "Halo City", halo.x, halo.z, false }, { "Jackpot City's middle", key.x, key.z, false },
				{ "the west town's middle", W.Spots[2][2].X, W.Spots[2][2].Z, false } },
			need = need, highway = "Eastway", street = "TWSt0_0",
		},
	}
end

----------------------------------------------------------------------------------------
-- CONTRACT T1b (2026-11-23, contracts/T1b_loop_pilot.md; the plan reports/T1.md section 1, the build reports/T1.md
-- section 3, the picture reports/T1_pilot.png): THE LOOP's VAULT LINE, the pilot of Jackpot City's underground.
-- This block is written into layouts/main_t1.lua by tools/t1_make_layout.py (never by hand); 79_tunnels.lua builds
-- everything of it that is not a road deck from W.T1b. Every chain here: kind "road", NO AI traffic, district "Jackpot",
-- no street lamps (lampStep 1e6), after every other chain of the mainland (so every older edge keeps its index).
--   THE WEST GATE: a T on AvWest at z -5,720 (a new node on JAvWest's edge MXJ_m300_m5480 - MXJ_m300_m6120: 240 and 400
--     long, traffic as before), level 40, then down at 8 % (vertical curves of 3 % per 16) in an OPEN CUTTING (retaining
--     walls 5 thick, their tops 4.0 over the ground's -0.2 all along) through fill building J_030's lot (it goes to a
--     record: no other line from AvWest reaches the hall) and the Skyway Park's south lawn row, to its portal at x 123
--     (deck node -28.93: one full cell of ground over the roof from there on, the surface rule). LoopWestGate, root
--     MXMain (45_signals' Jackpot pass stands its STOP sign at the T).
--   THE WEST TUBE: on down to -36 at x 232.7, level into THE VAULT. LoopWestTube, root MXTunnels.
--   THE VAULT: a round hall under the Strip, the bank's corner and the Skyway, centre (400, -5,720): its wall's inner face
--     90 from the centre, the floor at the ring's deck (node -36), 25 clear (the ceiling at -10.6: one full cell of
--     ground under the Strip's bed); a roundabout (LoopVaultRing, 28 wide, its centre line 58 from the centre) round a
--     gold VAULT DRUM (radius 30, floor to ceiling) on an island (44); the arms meet it west and east, its south mouth a
--     closed, finished portal (a later build opens it: node MXT_V06 is there for it).
--   THE EAST TUBE: level at -36 under the Strip's east side and the Skyway car park to THE SPIRAL's foot. LoopEastTube.
--   THE SPIRAL: one turn round a core down an open round shaft at the car park's east end, centre (1,060, -5,792) (clear
--     of J_095, J_096, J_104 and the Skyway's bend), its road's centre line 72 from the centre, 7.96 % (36 in 452), 36
--     between the foot and the top over it; the foot and the top both on the line z -5,720, so the tube comes in and the
--     gate road goes out on one straight line. LoopSpiral, root MXTunnels.
--   THE EAST GATE: from the spiral's top at grade over the shaft's south-east side (a bridge with walkways and parapets)
--     east to a T on AvEast at z -5,720 (a new node on JAvEast's edge MXJ_1300_m5480 - MXJ_1300_m6120). LoopEastGate,
--     root MXMain.
-- Every number is the pilot's own (reports/T1.md section 3 lists the choices), not the user's.
----------------------------------------------------------------------------------------
do
	local T = { piece = "vault", by = "[update 2 tree/map-expansion/79_tunnels.lua" }
	W.T1b = T
	-- THE SECTION: a 32 road (2 lanes of 16), walkways 4 each side (their top 0.4 over the road's), walls 5 thick: 40
	-- inside, 50 outside; 18 clear in a tube (25 in the hall), the roof slab 3; the open cuttings' and the shaft's wall
	-- tops (and the bridge's parapets) at 4.0 (3.8 over the city's ground). MARGIN: every 4-stud terrain cell within 2.5 of
	-- an inside is cleared (the surface rule: a solid cell's face stands up to 2 into the empty cell beside it); a column is
	-- cleared when its middle is inside a wall's OUTER face (so the earth's face beside it lands inside the 5-stud wall).
	T.S = { road = 32, walk = 4, wall = 5, clear = 18, hallClear = 25, roof = 3, top = 4.0, kerb = 0.4, margin = 2.5, deckTop = W.TOP }
	T.UNDER_GAP = 25 -- (the layout's own check: a pilot's deck and another may meet in plan only this far apart in height)
	T.UNDER = { LoopWestTube = true, LoopVaultRing = true, LoopEastTube = true, LoopSpiral = true } -- (RoadNetwork's `under`)
	T.mine = {}
	T.chains = {}
	local Z = -5720 -- the line of the west gate, the hall's centre, the east tube and both T's
	local G, VC = 0.08, 128 / 3 -- 8 %; a vertical curve's length (0 -> 8 % in 3 % per 16 studs)
	-- the west line's node height at x (AvWest x -300 to the hall): level to -260, the top curve, 8 %, the bottom curve
	-- to -36 at 232.67, level on
	local XB, XC = -260 + VC, 190
	local XD = XC + VC
	local function westY(x: number): number
		if x <= -260 then return 0 end
		if x <= XB then
			local u = x + 260
			return -G * u * u / (2 * VC)
		end
		if x <= XC then return -G * VC / 2 - G * (x - XB) end
		if x <= XD then
			local v = x - XC
			return -G * VC / 2 - G * (XC - XB) - (G * v - G * v * v / (2 * VC))
		end
		return -36
	end
	T.westY = westY
	local function r2(v: number): number
		return math.floor(v * 100 + 0.5) / 100
	end
	local function road(ch: any): any
		ch.kind, ch.lanes, ch.traffic, ch.district, ch.lampStep = "road", 2, false, "Jackpot", 1e6
		table.insert(W.Chains, ch)
		T.mine[ch.name] = true
		table.insert(T.chains, ch.name)
		return ch
	end
	-- 1. THE T's: a node in each frontage street where its gate meets it (no junction entry: the street's deck stands
	-- and is not laid again; if JAvWest / JAvEast are ever laid again from this layout, give each a noPaint range over
	-- its gate's mouth on that side)
	T.tees = {}
	for _, t in { { street = "JAvWest", x = -300, after = "MXJ_m300_m5480", before = "MXJ_m300_m6120", node = "MXJ_m300_m5720" },
		{ street = "JAvEast", x = 1300, after = "MXJ_1300_m5480", before = "MXJ_1300_m6120", node = "MXJ_1300_m5720" } } do
		local ch
		for _, c in W.Chains do
			if c.name == t.street then ch = c end
		end
		assert(ch, "T1b: " .. t.street .. " is not in the layout")
		local i = table.find(ch.nodes, t.after)
		assert(i and ch.nodes[i + 1] == t.before, "T1b: " .. t.street .. "'s nodes are not as they were built")
		table.insert(ch.nodes, i + 1, t.node)
		table.insert(ch.pts, i + 1, V3(t.x, 0, Z))
		for _, j in ch.junctions or {} do
			if j.i > i then j.i += 1 end
		end
		table.insert(T.tees, { street = t.street, node = t.node, at = V3(t.x, 0, Z), half = ch.width / 2 })
	end
	-- 2. THE CHAINS
	-- the west gate, from the portal west to the T (the 8 % in 7 chords, the top curve in 3)
	local wg = { 123 }
	for k = 1, 7 do table.insert(wg, 123 + (XB - 123) * k / 7) end
	for k = 1, 3 do table.insert(wg, XB + (-260 - XB) * k / 3) end
	table.insert(wg, -270)
	table.insert(wg, -300)
	local pts, nodes = {}, {}
	for i, x in wg do
		pts[i] = V3(r2(x), r2(westY(x)), Z)
		nodes[i] = if i == 1 then "MXT_WM" elseif i == #wg then "MXJ_m300_m5720" else ("MXT_WG%02d"):format(i - 1)
	end
	road({ name = "LoopWestGate", root = "MXMain", width = 32, speed = 40, pts = pts, nodes = nodes, trim1 = 18, stop1 = true })
	-- the west tube, from the ring's west node to the portal (its bottom curve in 3 chords)
	local wt = { 342, 305, XD, XD - VC / 3, XD - 2 * VC / 3, XC, (XC + 123) / 2, 123 }
	pts, nodes = {}, {}
	for i, x in wt do
		pts[i] = V3(r2(x), r2(westY(x)), Z)
		nodes[i] = if i == 1 then "MXT_V12" elseif i == #wt then "MXT_WM" else ("MXT_WT%d"):format(i - 1)
	end
	road({ name = "LoopWestTube", root = "MXTunnels", width = 32, speed = 45, pts = pts, nodes = nodes, trim0 = 12, lowStart = true, stop0 = true })
	-- THE VAULT's ring: 24 chords, node k at 15 k degrees from east toward south
	local H = { c = V3(400, -36, Z), ringR = 58, ringW = 28, island = 44, drum = 30, wallIn = 90, n = 24 }
	T.hall = H
	pts, nodes = {}, {}
	for k = 0, H.n do
		local a = math.rad(360 * (k % H.n) / H.n)
		pts[k + 1] = V3(r2(H.c.X + H.ringR * math.cos(a)), -36, r2(H.c.Z + H.ringR * math.sin(a)))
		nodes[k + 1] = ("MXT_V%02d"):format(k % H.n)
	end
	local chord = 2 * H.ringR * math.sin(math.pi / H.n)
	local total = chord * H.n
	road({ name = "LoopVaultRing", root = "MXTunnels", width = H.ringW, speed = 30, pts = pts, nodes = nodes, closed = true,
		noPaint = { { -1, 18 }, { total / 2 - 18, total / 2 + 18 }, { total - 18, total + 1 } } })
	-- the east tube, from the ring's east node to the spiral's foot
	local SH = { c = V3(1060, 0, -5792), rc = 72, core = 52.2, wallIn = 92, wallOut = 97, foot = -36, top = 0 }
	T.shaft = SH
	local et = { 458, 495, 595, 695, 795, 895, 975, SH.c.X }
	pts, nodes = {}, {}
	for i, x in et do
		pts[i] = V3(x, -36, Z)
		nodes[i] = if i == 1 then "MXT_V00" elseif i == #et then "MXT_SF" else ("MXT_ET%d"):format(i - 1)
	end
	road({ name = "LoopEastTube", root = "MXTunnels", width = 32, speed = 45, pts = pts, nodes = nodes, trim0 = 12, lowStart = true, stop0 = true })
	-- THE SPIRAL: angles from the foot (90: due south of the centre, on the line z -5,720) DOWN by 360 to the top over it;
	-- y rises with the turn. The first and last chords are 1 degree (a section at each end square to the line z -5,720,
	-- so the tube's deck and the gate's meet it without a wedge)
	local angles = { 90, 89 }
	for a = 75, -255, -15 do table.insert(angles, a) end
	table.insert(angles, -269)
	table.insert(angles, -270)
	SH.angles = angles
	local function helixAt(a: number): Vector3
		local p = (90 - a) / 360
		local r = math.rad(a)
		return V3(SH.c.X + SH.rc * math.cos(r), SH.foot + (SH.top - SH.foot) * p, SH.c.Z + SH.rc * math.sin(r))
	end
	SH.at = helixAt
	pts, nodes = {}, {}
	for i, a in angles do
		local p = helixAt(a)
		pts[i] = V3(r2(p.X), r2(p.Y), r2(p.Z))
		nodes[i] = if i == 1 then "MXT_SF" elseif i == #angles then "MXT_ST" else ("MXT_SP%02d"):format(i - 1)
	end
	road({ name = "LoopSpiral", root = "MXTunnels", width = 32, speed = 35, pts = pts, nodes = nodes })
	-- the east gate: from the spiral's top east over the shaft's edge to the T
	road({ name = "LoopEastGate", root = "MXMain", width = 32, speed = 40, pts = { V3(SH.c.X, 0, Z), V3(1140, 0, Z), V3(1300, 0, Z) },
		nodes = { "MXT_ST", "MXT_EG1", "MXJ_1300_m5720" }, trim1 = 18, stop1 = true })
	-- 3. THE PIECE (the table of pieces is data: the later ones are rows; 79_tunnels.lua's opt.piece picks one)
	T.pieces = {
		vault = {
			label = "THE LOOP's VAULT LINE",
			chains = table.clone(T.chains),
			-- open cuttings: a chain's stretch (flat studs along it from its first point; `from` may lie before it: the
			-- line run on) with retaining walls, walkways, no roof
			cuttings = { { chain = "LoopWestGate", from = -5, to = 393 } },
			-- covered tubes: walls, walkways, the roof slab, two light bands (magenta left, gold right, looking along)
			tubes = { { chain = "LoopWestTube", from = 37, to = 219 }, { chain = "LoopEastTube", from = 37, to = 517 } },
			-- portals: a head wall over a tube's mouth (`into` studs thick, over the tube), its name in self-lit letters
			portals = { { chain = "LoopWestGate", at = 0, into = -5, name = "THE LOOP" } },
			hall = { ring = "LoopVaultRing", arms = { { chain = "LoopWestTube", angle = 180 }, { chain = "LoopEastTube", angle = 0 } },
				closed = { { angle = 90, name = "south mouth (a later build opens it)" } }, lights = { 45, 135, 225, 315 } },
			shaft = { spiral = "LoopSpiral", arm = "LoopEastTube", armFrom = 517, gate = "LoopEastGate", gateTo = 80 },
			-- the T's: the sidewalk strip of the street across the gate's deck is cut (its pieces laid again either side)
			mouths = { { chain = "LoopWestGate", tee = "MXJ_m300_m5720", street = "JAvWest" }, { chain = "LoopEastGate", tee = "MXJ_1300_m5720", street = "JAvEast" } },
			-- what "clear" takes out by name (moved to ServerStorage.MXRemoved.Tunnels, "undo" puts it back); everything
			-- else standing in a cutting, portal, the shaft or a mouth is taken only if it is one of the KINDS below
			take = { { path = "MXBuildings.FillJ.J_030", why = "the West Gate's cutting runs through its lot", box = { -275, -155, -5859, -5656 } } },
			-- the kinds "clear" may move or cut where they stand in a footprint (anything else there: "dry" says STOP)
			kinds = {
				cut = { { "MXLand.StructJ.SkywayPark", "Paving" }, { "MXLand.StructJ.CarPark", "Paving" }, { "MXLand.SidewalksJ", "Sidewalk" } },
				move = { "MXLand.PalmsJ", "MXLand.StructJ.SkywayPark", "MXLand.StructJ.CarPark", "Roads.MXMain.JAvWest.StreetLamp", "Roads.MXMain.JAvEast.StreetLamp",
					"MXLand.Roadsidemain" },
			},
			-- the four real lights (SurfaceLights in THE VAULT's ceiling over the ring, facing down)
			light = { range = 30, brightness = 2.2, angle = 120, color = { 255, 214, 150 } },
			-- the self-lit bands (the lit finish: no Neon, no Light)
			colors = { left = { 236, 64, 170 }, right = { 255, 196, 70 }, hall = { 255, 196, 70 }, sign = { 255, 226, 150 } },
			-- the street lamps whose light would reach into a tube or the hall at night: their Range cut to this
			lampRange = 30,
			-- where the pieces are counted (90_check "count", the builder's check): the hall, the shaft
			spots = { { "THE VAULT (T1b)", V3(400, 0, -5720) }, { "THE SPIRAL (T1b)", V3(1060, 0, -5792) } },
		},
	}
	-- 4. THE LAYOUT'S OWN CHECK (below) lets a pilot's deck meet another deck in plan where the two are UNDER_GAP or more
	-- apart in height at every point of the overlap (the tubes under the Strip and the Skyway, the hall's ring, the
	-- spiral under its own top and the gate's bridge)
	local over0 = W.Z2.over
	function W.Z2.over(p: any, q: any): boolean
		if over0(p, q) then return true end
		if not (T.mine[p.ch.name] or T.mine[q.ch.name]) then return false end
		local len = (V3(p.b.X, 0, p.b.Z) - V3(p.a.X, 0, p.a.Z)).Magnitude
		local n = math.max(2, math.ceil(len))
		for k = 0, n do
			local pp = p.a:Lerp(p.b, k / n)
			local d, u = segD(q.a.X, q.a.Z, q.b.X, q.b.Z, pp.X, pp.Z)
			if d < p.half + q.half then
				local pq = q.a:Lerp(q.b, u)
				if math.abs(pp.Y - pq.Y) < T.UNDER_GAP then return false end
			end
		end
		return true
	end
	-- 5. THE ROAD DATA'S UNDER BLOCK (79_tunnels.lua "apply" writes it into RoadNetwork before its lookup tables; "undo"
	-- takes it out): every edge of a chain in T.UNDER carries `under = true`
	T.BLOCK_BEGIN = "-- TUNNELS BEGIN (generated by [update 2 tree/map-expansion/79_tunnels.lua: contract T1b)\n"
	T.BLOCK_END = "-- TUNNELS END\n"
	T.BLOCK_ANCHOR = "----------------------------------------------------------------------------------------\n-- Lookup tables\n"
	function T.underBlock(): string
		local names = {}
		for n in T.UNDER do table.insert(names, n) end
		table.sort(names)
		local rows = {}
		for _, n in names do table.insert(rows, ("%s = true"):format(n)) end
		return T.BLOCK_BEGIN
			.. "-- The roads under the ground (Map.MXLand.Tunnels): an edge of a chain listed here carries `under = true`: UI/MapLayers draws it\n"
			.. "-- dashed under the other roads, PoliceService never drops a car onto it (a place without the folder: as before).\n"
			.. "RoadNetwork.Under = { " .. table.concat(rows, ", ") .. " }\n"
			.. "for _, e in Edges do\n\tif RoadNetwork.Under[e.road] then\n\t\te.under = true\n\tend\nend\n"
			.. T.BLOCK_END
	end
	-- 6. THE MAPS' NAMES AND THE COUNT'S SPOTS
	for _, r in { { "LoopWestGate", "The Loop" }, { "LoopWestTube", "The Loop" }, { "LoopVaultRing", "The Vault" }, { "LoopEastTube", "The Loop" },
		{ "LoopSpiral", "The Spiral" }, { "LoopEastGate", "The Loop" } } do
		table.insert(W.Map.roads, r)
	end
	for _, s in T.pieces.vault.spots do table.insert(W.Spots, s) end
end
----------------------------------------------------------------------------------------
-- THE LAYOUT'S OWN CHECKS (the contract's; the junction rule is asserted in highway()): no two decks of this layout
-- overlap but round a node both use; no deck comes within 40 of an existing road's line but where it meets that road
-- (a segment ending at that road's node). The existing lines are read from src/Shared/RoadNetwork.lua and City 2's
-- layout (moved by T where it moves).
----------------------------------------------------------------------------------------
do
	local segs = {}
	for _, ch in W.Chains do
		for i = 2, #ch.pts do
			local a, b = ch.pts[i - 1], ch.pts[i]
			if i == 2 and ch.trim0 then a += (b - a).Unit * ch.trim0 end
			if i == #ch.pts and ch.trim1 then b += (a - b).Unit * ch.trim1 end
			table.insert(segs, { a = a, b = b, half = ch.width / 2, ch = ch, n0 = ch.nodes[i - 1], n1 = ch.nodes[i] })
		end
	end
	local function cross(o: Vector3, p: Vector3, q: Vector3): number
		return (p.X - o.X) * (q.Z - o.Z) - (p.Z - o.Z) * (q.X - o.X)
	end
	-- the shortest flat distance between the segments p0-p1 and q0-q1, and a point of the first where it is
	local function between(p0: Vector3, p1: Vector3, q0: Vector3, q1: Vector3): (number, Vector3)
		if cross(p0, p1, q0) * cross(p0, p1, q1) < 0 and cross(q0, q1, p0) * cross(q0, q1, p1) < 0 then return 0, p0 end
		local best, at = math.huge, p0
		for _, c in { { q0, p0, p1, true }, { q1, p0, p1, true }, { p0, q0, q1, false }, { p1, q0, q1, false } } do
			local dist, u = segD(c[2].X, c[2].Z, c[3].X, c[3].Z, c[1].X, c[1].Z)
			if dist < best then best, at = dist, if c[4] then c[2]:Lerp(c[3], u) else c[1] end
		end
		return best, at
	end
	local where = {}
	for _, ch in W.Chains do
		for i, n in ch.nodes do where[n] = ch.pts[i] end
	end
	local function shares(c1: any, c2: any, at: Vector3, reach: number): boolean
		for _, n in c1.nodes do
			if table.find(c2.nodes, n) and (V3(where[n].X, 0, where[n].Z) - V3(at.X, 0, at.Z)).Magnitude <= reach then return true end
		end
		return false
	end
	for i = 1, #segs do
		local p = segs[i]
		for j = i + 1, #segs do
			local q = segs[j]
			local dist, at = between(p.a, p.b, q.a, q.b)
			assert(dist >= p.half + q.half - 0.01 or shares(p.ch, q.ch, at, p.half + q.half + 60) or (W.Z2 ~= nil and W.Z2.over(p, q)), -- (Z2: W.Z2.over)
				("decks overlap: %s and %s near (%.0f, %.0f)"):format(p.ch.name, q.ch.name, at.X, at.Z))
		end
	end
	local belt = {}
	for _, c in C2.Belt do table.insert(belt, P(c[1] + MOVE.x, c[2] + MOVE.z)) end
	table.insert(belt, belt[1])
	-- the Coast's north-west bend as RoadNetwork lays it: 8 nodes C003 .. C010 on the quarter round (-1700, 190), then the
	-- west side's first, C011 (-2000, 190)
	local coastBend = {}
	for k = 0, 7 do
		local phi = (math.pi / 2) * k / 8
		table.insert(coastBend, P(-1700 - 300 * math.sin(phi), 190 - 300 * math.cos(phi)))
	end
	table.insert(coastBend, P(-2000, 190))
	local EXISTING = {
		{ name = "the Ring's north side", pts = { P(-830, -1150), P(1130, -1150) }, at = { RN_N = true } },
		{ name = "the North boulevard", pts = { P(360, -560), P(360, -1150) }, at = { RN_N = true } },
		{ name = "the Service road", pts = { P(-520, -1290), P(-100, -1290), P(-100, -1150) }, at = {} },
		{ name = "the Coast's north leg", pts = { P(-1250, -110), P(-1700, -110) }, at = { C003 = true } },
		{ name = "the Coast's north-west bend", pts = coastBend, at = { C003 = true } },
		{ name = "the Midway's end", pts = { P(6837.76, 576), P(6950, 576) }, at = { C2MW_61 = true } },
		{ name = "Halo City's beltway (moved)", pts = belt, at = { C2BS_33 = true, C2JW = true } },
		{ name = "the Halo Bridge", pts = { P(8900, 2050), P(8900, 2700) }, at = { MXHB_01 = true } },
	}
	for _, p in segs do
		for _, e in EXISTING do
			if e.at[p.n0] or e.at[p.n1] then continue end
			for k = 2, #e.pts do
				local dist, at = between(p.a, p.b, e.pts[k - 1], e.pts[k])
				assert(dist - p.half >= 40, ("%s comes within %.0f of %s near (%.0f, %.0f)"):format(p.ch.name, dist - p.half, e.name, at.X, at.Z))
			end
		end
	end
end
-- (contract Z2b) the district's spots and road names
for _, s in W.Z2b.spots do table.insert(W.Spots, s) end
for _, r in W.Z2b.names do table.insert(W.Map.roads, r) end
return W
