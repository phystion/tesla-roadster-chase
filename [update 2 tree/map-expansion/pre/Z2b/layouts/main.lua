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
return W
