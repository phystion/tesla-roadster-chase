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
----------------------------------------------------------------------------------------
-- CONTRACT Z5 (2026-11-24, contracts/Z5_halo_city.md, PHASE 2): HALO CITY'S EAST SIDE RE-LAID AS "DOUBLE HELIX" (the plan
-- reports/Z5_plan.png and reports/Z5_design.md, accepted by the user: "Yes, build it"; the build: reports/Z5.md).
-- Two boulevards, CYAN WAY and MAGENTA WAY, wind round each other along an arc round the core's east side, from a fork
-- on the Outer Avenue's north stretch to one on its south stretch; four times one climbs over the other on a bridge
-- (+15 over -9: DOCK, LAB, CAPE, GARDEN BRIDGE, 22 clear, no junction); AeroEast keeps its line and level and crosses
-- both at grade in HALO GREEN (THE RING over it), its two lit crossings keep their names and list places
-- (C2G9800_576, C2G10250_576: their nodes are this block's now); two rungs at +3 and four lanes join the boulevards.
-- Halo City's own roads are text in Shared/RoadNetwork's -- CITY2 BEGIN .. END block: 72_district_H.lua "netcut" takes
-- AeroEast, Av9800N / S, St0E, St1152E and the Outer Avenue's east part out of it (each line commented, "netuncut" puts
-- them back) before this block's 60_world "net"; the Outer Avenue's two first stretches east of its standing junctions
-- are Cyan Way's first chord now (one chord to the fork, 52 wide: the AI cars' outer lane needs it; its last point at the
-- standing junction 0.05 low, so its corners under Radial's and Link's deck ends never flicker).
-- Written by tools/z5_layout.py from tools/z5_data/gen.json (tools/z5_gen.py), never by hand. 72_district_H.lua builds
-- everything of it that is not a road deck from W.Z5.
-- AI TRAFFIC: W.Z5.Traffic (true) with the set W.Z5.Set: "B" (DELIVERED) = Cyan Way and AeroEast, "A" = both
-- boulevards and AeroEast (the design's: the planner drops a tour in 11 of 30 seeds, 7 at the gate's junction), "C" =
-- AeroEast alone (today's). The rungs and lanes never carry traffic. reports/Z5.md section 6 has the odds.
----------------------------------------------------------------------------------------
do
	local ZH = { Traffic = true, Set = "C" } -- THE SWITCH: true = the boulevards of the set carry AI traffic (sets A, B, C)
	W.Z5 = ZH
	ZH.prefix = "MXDH_"
	ZH.base = -0.2
	-- 1. WHERE: the district's edge (the design's red line), the beltway's centre line (no ground written within beltKeep)
	ZH.outline = { 11628, -6170, 11761.73, -6170, 11903.6, -6170, 12045.46, -6170, 12094.85, -6167.55, 12143.75, -6160.24, 12191.7, -6148.14, 12238.21, -6131.36, 12282.84, -6110.06, 12325.14, -6084.46, 12364.71, -6054.81, 12401.16, -6021.4, 12434.13, -5984.55, 12463.3, -5944.62, 12488.38, -5902, 12548.09, -5788.02, 12607.79, -5674.03, 12667.5, -5560.04, 12727.21, -5446.06, 12786.92, -5332.07, 12846.62, -5218.08, 12864.89, -5178.7, 12879.27, -5137.74, 12889.64, -5095.59, 12895.91, -5052.64, 12898, -5009.28, 12898, -4892.96, 12898, -4776.64, 12898, -4660.32, 12898, -4544, 12898, -4413.66, 12898, -4283.31, 12898, -4152.97, 12898, -4022.63, 12898, -3892.28, 12895.34, -3843.41, 12887.38, -3795.11, 12874.23, -3747.96, 12856.03, -3702.52, 12833.01, -3659.33, 12805.43, -3618.89, 12773.62, -3581.68, 12737.96, -3548.15, 12698.86, -3518.7, 12656.8, -3493.66, 12540.17, -3432.56, 12423.53, -3371.47, 12306.89, -3310.37, 12190.25, -3249.28, 12073.62, -3188.18, 11956.98, -3127.08, 11913.22, -3106.79, 11867.72, -3090.81, 11820.88, -3079.28, 11773.15, -3072.33, 11724.98, -3070, 11628, -3070, 11628, -3666, 11463, -3952, 11718, -4099.4, 11718, -4988.6, 11463, -5136, 11628, -5422 }
	ZH.belt = { 8998, -4544, 8998, -4683.72, 8998, -4823.44, 8998, -4963.17, 8998, -5102.89, 8998, -5242.61, 9000.43, -5289.32, 9007.69, -5335.52, 9019.71, -5380.71, 9036.36, -5424.42, 9057.45, -5466.16, 9082.76, -5505.48, 9112.02, -5541.97, 9144.9, -5575.23, 9181.06, -5604.89, 9289.04, -5684.45, 9397.02, -5764.02, 9505, -5843.58, 9612.98, -5923.15, 9720.96, -6002.71, 9828.94, -6082.28, 9868.71, -6108.45, 9911.02, -6130.27, 9955.39, -6147.51, 10001.34, -6159.96, 10048.35, -6167.48, 10095.88, -6170, 10203.26, -6170, 10310.63, -6170, 10418, -6170, 10550.5, -6170, 10683, -6170, 10815.5, -6170, 10948, -6170, 11080.5, -6170, 11213, -6170, 11345.5, -6170, 11478, -6170, 11619.87, -6170, 11761.73, -6170, 11903.6, -6170, 12045.46, -6170, 12094.85, -6167.55, 12143.75, -6160.24, 12191.7, -6148.14, 12238.21, -6131.36, 12282.84, -6110.06, 12325.14, -6084.46, 12364.71, -6054.81, 12401.16, -6021.4, 12434.13, -5984.55, 12463.3, -5944.62, 12488.38, -5902, 12548.09, -5788.02, 12607.79, -5674.03, 12667.5, -5560.04, 12727.21, -5446.06, 12786.92, -5332.07, 12846.62, -5218.08, 12864.89, -5178.7, 12879.27, -5137.74, 12889.64, -5095.59, 12895.91, -5052.64, 12898, -5009.28, 12898, -4892.96, 12898, -4776.64, 12898, -4660.32, 12898, -4544, 12898, -4413.66, 12898, -4283.31, 12898, -4152.97, 12898, -4022.63, 12898, -3892.28, 12895.34, -3843.41, 12887.38, -3795.11, 12874.23, -3747.96, 12856.03, -3702.52, 12833.01, -3659.33, 12805.43, -3618.89, 12773.62, -3581.68, 12737.96, -3548.15, 12698.86, -3518.7, 12656.8, -3493.66, 12540.17, -3432.56, 12423.53, -3371.47, 12306.89, -3310.37, 12190.25, -3249.28, 12073.62, -3188.18, 11956.98, -3127.08, 11913.22, -3106.79, 11867.72, -3090.81, 11820.88, -3079.28, 11773.15, -3072.33, 11724.98, -3070, 11601.49, -3070, 11478, -3070, 11345.5, -3070, 11213, -3070, 11080.5, -3070, 10948, -3070, 10815.5, -3070, 10683, -3070, 10550.5, -3070, 10418, -3070, 10291.42, -3070, 10164.84, -3070, 10038.26, -3070, 9911.69, -3070, 9866.55, -3072.04, 9821.78, -3078.15, 9777.75, -3088.27, 9734.81, -3102.33, 9693.32, -3120.2, 9653.61, -3141.75, 9616, -3166.8, 9507.47, -3246.39, 9398.94, -3325.97, 9290.42, -3405.56, 9181.89, -3485.15, 9145.58, -3514.81, 9112.55, -3548.08, 9083.16, -3584.61, 9057.74, -3623.99, 9036.54, -3665.81, 9019.82, -3709.61, 9007.74, -3754.91, 9000.44, -3801.21, 8998, -3848.03, 8998, -3987.23, 8998, -4126.42, 8998, -4265.61, 8998, -4404.81, 8998, -4544 }
	ZH.beltKeep = 60
	local OUT, BELT = ZH.outline, ZH.belt
	local function inOutline(x: number, z: number): boolean
		local c, n = false, #OUT // 2
		for i = 1, n do
			local j = i % n + 1
			local x1, z1, x2, z2 = OUT[2 * i - 1], OUT[2 * i], OUT[2 * j - 1], OUT[2 * j]
			if (z1 > z) ~= (z2 > z) and x < x1 + (x2 - x1) * (z - z1) / (z2 - z1) then c = not c end
		end
		return c
	end
	local function beltD(x: number, z: number): number
		local best = math.huge
		for i = 1, #BELT // 2 - 1 do
			local ax, az, bx, bz = BELT[2 * i - 1], BELT[2 * i], BELT[2 * i + 1], BELT[2 * i + 2]
			local dx, dz = bx - ax, bz - az
			local l2 = dx * dx + dz * dz
			local u = if l2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / l2, 0, 1) else 0
			best = math.min(best, math.sqrt((ax + dx * u - x) ^ 2 + (az + dz * u - z) ^ 2))
		end
		return best
	end
	-- a point of the district (its own ground: its voxel column's middle inside the edge and off the beltway)
	function ZH.inDistrict(x: number, z: number): boolean
		local cx, cz = 4 * math.floor(x / 4) + 2, 4 * math.floor(z / 4) + 2
		return inOutline(cx, cz) and beltD(cx, cz) > ZH.beltKeep
	end
	ZH.inOutline = inOutline
	-- 2. THE CHAINS: n name, cls (blvd | aero | rung | lane), w width, l lanes, sp speed, tr the traffic sets it is in, lab the
	-- map's name, ls lampStep, t0 / t1 trims, low lowStart (it gives way at its start: tucked under the deck it meets,
	-- tools/z5_gen.py's tuck), s0 / s1 stop lines, j junction marks (40_roads: index, half: no paint, no lamp, a stop line
	-- each way), np / lg its own no-paint and lamp gaps (studs along: the boxes of the junctions it runs through, the lower
	-- road's stretch under a bridge), ws widths per point, one = per traffic set, how many of its first edges carry one
	-- traffic lane each way (city2's netOneLane; set A: both boulevards' strands, so two lanes in from a gate go on one
	-- to each boulevard and no car turns back at a fork; Cyan Way's halves are written from the lit crossing to the gate
	-- for that), nd nodes, p points (x, y, z: y the street's height, its deck's top 0.4 over it)
	local CH = {
		{ n = "HelixCyanN", cls = "blvd", w = 52, l = 4, sp = 70, tr = "AB", lab = "Cyan Way", ls = 200, j = { 57, 28, 1, 28 }, np = { 1643.03, 1702.49, 1251.02, 1282.18, 703.68, 746.68 }, lg = { 1628.53, 1716.99, 1236.52, 1296.68, 689.18, 761.18, 951.61, 1119.64 }, one = { A = 55 }, nd = { "C2G10250_576", "MXDH_CN054", "MXDH_CN053", "MXDH_CN052", "MXDH_CN051", "MXDH_CN050", "MXDH_CN049", "MXDH_CN048", "MXDH_CN047", "MXDH_CN046", "MXDH_CN045", "MXDH_CN044", "MXDH_CN043", "MXDH_CN042", "MXDH_CN041", "MXDH_CN040", "MXDH_CN039", "MXDH_CN038", "MXDH_CN037", "MXDH_CN036", "MXDH_CN035", "MXDH_CN034", "MXDH_CN033", "MXDH_CN032", "MXDH_CN031", "MXDH_RCN", "MXDH_CN030", "MXDH_CN029", "MXDH_CN028", "MXDH_CN027", "MXDH_CN026", "MXDH_CN025", "MXDH_CN024", "MXDH_CN023", "MXDH_CN022", "MXDH_CN021", "MXDH_CN020", "MXDH_CN019", "MXDH_CN018", "MXDH_CN017", "MXDH_CN016", "MXDH_CN015", "MXDH_CN014", "MXDH_DKL", "MXDH_CN013", "MXDH_CN012", "MXDH_CN011", "MXDH_CN010", "MXDH_CN009", "MXDH_CN008", "MXDH_CN007", "MXDH_CN006", "MXDH_CN005", "MXDH_CN004", "MXDH_CN003", "MXDH_FN", "C2G9430_m550" }, p = { 12482.62, 0, -4544, 12481.86, 0, -4574.95, 12480.34, 0, -4586.86, 12478.78, 0.12, -4596.69, 12476.94, 0.5, -4606.47, 12468.26, 2.25, -4640.48, 12456.19, 4, -4673.45, 12440.76, 5.75, -4704.98, 12422.05, 7.5, -4734.68, 12400.16, 9.25, -4762.11, 12375.28, 11, -4786.87, 12347.64, 12.75, -4808.5, 12317.58, 14.5, -4826.63, 12308.67, 14.88, -4831.1, 12299.61, 15, -4835.24, 12204.66, 15, -4866.3, 12193.84, 14.83, -4870.69, 12183.15, 14.32, -4875.4, 12150.79, 12.19, -4892.1, 12120.17, 10.06, -4911.78, 12091.62, 7.94, -4934.38, 12065.61, 5.81, -4959.85, 12042.64, 3.68, -4988.08, 12036.18, 3.18, -4997.42, 12029.74, 3, -5007.55, 12015.93, 3, -5037.44, 12002.11, 3, -5067.34, 11998.57, 2.82, -5078.8, 11995.65, 2.32, -5089.78, 11989.04, 0.19, -5125.57, 11986.5, -1.94, -5161.89, 11987.79, -4.06, -5198.27, 11992.65, -6.19, -5234.35, 12000.9, -8.32, -5269.81, 12004.25, -8.83, -5281.01, 12007.92, -9, -5292.09, 12044.76, -9, -5384.89, 12046.67, -8.91, -5393.01, 12051.36, -8.2, -5426.83, 12051.05, -7.49, -5460.97, 12045.87, -6.78, -5494.72, 12036.1, -6.06, -5527.45, 12031.64, -5.9, -5538.59, 12020.8, -5.9, -5558.84, 12009.96, -5.9, -5579.09, 12003.18, -5.75, -5588.99, 11978.98, -5.04, -5618.21, 11950.98, -4.33, -5643.8, 11919.72, -3.62, -5665.3, 11885.74, -2.91, -5682.18, 11849.7, -2.2, -5694, 11812.29, -1.49, -5700.3, 11774.37, -0.78, -5700.68, 11736.87, -0.07, -5694.96, 11729.63, 0, -5693.12, 11674, 0, -5670, 11478, -0.05, -5670 } },
		{ n = "HelixCyanS", cls = "blvd", w = 52, l = 4, sp = 70, tr = "AB", lab = "Cyan Way", ls = 200, j = { 54, 28, 1, 28 }, np = { 1636.92, 1696.36, 729.34, 772.34 }, lg = { 1622.42, 1710.86, 714.84, 786.84, 352.4, 523.72 }, one = { A = 52 }, nd = { "C2G10250_576", "MXDH_CS052", "MXDH_CS051", "MXDH_CS050", "MXDH_CS049", "MXDH_CS048", "MXDH_CS047", "MXDH_CS046", "MXDH_CS045", "MXDH_CS044", "MXDH_CS043", "MXDH_CS042", "MXDH_CS041", "MXDH_CS040", "MXDH_CS039", "MXDH_CS038", "MXDH_CS037", "MXDH_CS036", "MXDH_CS035", "MXDH_CS034", "MXDH_CS033", "MXDH_CS032", "MXDH_CS031", "MXDH_CS030", "MXDH_RCS", "MXDH_CS029", "MXDH_CS028", "MXDH_CS027", "MXDH_CS026", "MXDH_CS025", "MXDH_CS024", "MXDH_CS023", "MXDH_CS022", "MXDH_CS021", "MXDH_CS020", "MXDH_CS019", "MXDH_CS018", "MXDH_CS017", "MXDH_CS016", "MXDH_CS015", "MXDH_CS014", "MXDH_CS013", "MXDH_CS012", "MXDH_CS011", "MXDH_CS010", "MXDH_CS009", "MXDH_CS008", "MXDH_CS007", "MXDH_CS006", "MXDH_CS005", "MXDH_CS004", "MXDH_CS003", "MXDH_FS", "C2G9430_1702" }, p = { 12482.62, 0, -4544, 12483.38, 0, -4513.05, 12482.44, 0, -4501.08, 12481.25, -0.15, -4490.31, 12475.02, -1.11, -4455.07, 12465.26, -2.08, -4420.65, 12451.99, -3.05, -4387.43, 12435.28, -4.02, -4355.8, 12415.19, -4.98, -4326.19, 12391.87, -5.95, -4299.07, 12365.52, -6.92, -4274.88, 12336.43, -7.89, -4254.06, 12305, -8.85, -4236.97, 12295.11, -9, -4232.62, 12199.7, -9, -4203.02, 12188.96, -8.83, -4198.87, 12178.35, -8.34, -4194.42, 12145.1, -6.2, -4177.99, 12113.57, -4.07, -4158.49, 12084.12, -1.93, -4135.95, 12057.23, 0.2, -4110.43, 12033.41, 2.34, -4082.02, 12027, 2.82, -4073.05, 12020.41, 3, -4063.02, 12006.1, 3, -4033.37, 11991.79, 3, -4003.71, 11988.04, 3.18, -3992.31, 11985, 3.66, -3981.72, 11977.58, 5.8, -3945.39, 11974.33, 7.93, -3908.46, 11975.01, 10.07, -3871.39, 11979.36, 12.2, -3834.56, 11987.19, 14.34, -3798.32, 11990.31, 14.83, -3787.24, 11993.74, 15, -3776.25, 12028.64, 15, -3682.72, 12029.92, 14.95, -3676.59, 12031.02, 14.8, -3670.44, 12033.93, 13.59, -3631.69, 12030.1, 12.37, -3593.02, 12019.89, 11.15, -3555.53, 12003.83, 9.93, -3520.14, 11982.5, 8.72, -3487.65, 11956.53, 7.5, -3458.73, 11926.56, 6.28, -3433.98, 11893.21, 5.07, -3414.01, 11857.22, 3.85, -3399.36, 11819.36, 2.63, -3390.59, 11780.57, 1.41, -3388.17, 11741.95, 0.2, -3392.42, 11735.83, 0.05, -3393.74, 11729.75, 0, -3395.22, 11674, 0, -3418, 11478, -0.05, -3418 } },
		{ n = "HelixMagentaN", cls = "blvd", w = 52, l = 4, sp = 70, tr = "A", lab = "Magenta Way", ls = 200, t0 = 15.3, low = true, s0 = true, j = { 54, 28 }, np = { 883.58, 926.58 }, lg = { 869.08, 941.08, 1175.08, 1346.29 }, one = { A = 53 }, nd = { "MXDH_FN", "MXDH_MN002", "MXDH_MN003", "MXDH_MN004", "MXDH_MN005", "MXDH_MN006", "MXDH_MN007", "MXDH_MN008", "MXDH_MN009", "MXDH_MN010", "MXDH_MN011", "MXDH_MN012", "MXDH_MN013", "MXDH_MN014", "MXDH_MN015", "MXDH_MN016", "MXDH_MN017", "MXDH_MN018", "MXDH_MN019", "MXDH_MN020", "MXDH_MN021", "MXDH_MN022", "MXDH_MN023", "MXDH_MN024", "MXDH_MN025", "MXDH_MN026", "MXDH_MN027", "MXDH_MN028", "MXDH_MN029", "MXDH_RMN", "MXDH_MN030", "MXDH_MN031", "MXDH_MN032", "MXDH_MN033", "MXDH_MN034", "MXDH_MN035", "MXDH_MN036", "MXDH_MN037", "MXDH_MN038", "MXDH_MN039", "MXDH_MN040", "MXDH_MN041", "MXDH_MN042", "MXDH_MN043", "MXDH_MN044", "MXDH_MN045", "MXDH_MN046", "MXDH_MN047", "MXDH_MN048", "MXDH_MN049", "MXDH_MN050", "MXDH_MN051", "MXDH_MN052", "C2G9800_576" }, p = { 11674, 0, -5670, 11672.77, 0, -5640.06, 11673.72, 0, -5610.08, 11674.3, 0.06, -5603.33, 11675.01, 0.23, -5596.59, 11681.69, 1.55, -5558.17, 11692.81, 2.87, -5520.8, 11708.47, 4.2, -5485.09, 11728.72, 5.52, -5451.77, 11753.48, 6.84, -5421.65, 11782.37, 8.16, -5395.49, 11814.77, 9.48, -5373.81, 11849.89, 10.8, -5356.86, 11886.91, 12.13, -5344.62, 11925.15, 13.45, -5336.98, 11964.02, 14.77, -5333.8, 11970.79, 14.94, -5333.71, 11977.57, 15, -5333.74, 12077.15, 15, -5341.31, 12086.62, 14.89, -5340.81, 12096.07, 14.55, -5339.92, 12134.32, 12.7, -5332.62, 12171, 10.85, -5319.55, 12205.35, 9, -5301.22, 12236.77, 7.15, -5278.21, 12264.74, 5.3, -5251.11, 12288.9, 3.45, -5220.56, 12292.8, 3.18, -5214.76, 12299.18, 3, -5204.61, 12313, 3, -5174.71, 12326.81, 3, -5144.81, 12330.41, 2.82, -5133.36, 12332.3, 2.55, -5126.64, 12339.9, 0.7, -5088.44, 12342.41, -1.15, -5049.58, 12339.58, -3, -5010.74, 12331.26, -4.85, -4972.69, 12317.44, -6.7, -4936.29, 12298.22, -8.55, -4902.43, 12292.77, -8.89, -4894.66, 12287.01, -9, -4887.12, 12215.94, -9, -4816.96, 12210.98, -8.93, -4811.69, 12206.1, -8.74, -4806.36, 12181.11, -7.33, -4776.33, 12158.6, -5.91, -4744.4, 12138.77, -4.5, -4710.74, 12121.91, -3.09, -4675.5, 12108.42, -1.67, -4638.84, 12098.7, -0.26, -4601.01, 12097.35, -0.07, -4593.93, 12096.15, 0, -4586.82, 12094.47, 0, -4574.94, 12093.46, 0, -4544 } },
		{ n = "HelixMagentaS", cls = "blvd", w = 52, l = 4, sp = 70, tr = "A", lab = "Magenta Way", ls = 200, t0 = 15.45, low = true, s0 = true, j = { 54, 28 }, np = { 302.26, 334.73, 858.92, 903.12 }, lg = { 287.76, 349.23, 844.42, 917.62, 437.79, 605.24 }, one = { A = 53 }, nd = { "MXDH_FS", "MXDH_MS002", "MXDH_MS003", "MXDH_MS004", "MXDH_MS005", "MXDH_MS006", "MXDH_MS007", "MXDH_MS008", "MXDH_MS009", "MXDH_MS010", "MXDH_MS011", "MXDH_GDL", "MXDH_MS012", "MXDH_MS013", "MXDH_MS014", "MXDH_MS015", "MXDH_MS016", "MXDH_MS017", "MXDH_MS018", "MXDH_MS019", "MXDH_MS020", "MXDH_MS021", "MXDH_MS022", "MXDH_MS023", "MXDH_MS024", "MXDH_MS025", "MXDH_MS026", "MXDH_MS027", "MXDH_MS028", "MXDH_RMS", "MXDH_MS029", "MXDH_MS030", "MXDH_MS031", "MXDH_MS032", "MXDH_MS033", "MXDH_MS034", "MXDH_MS035", "MXDH_MS036", "MXDH_MS037", "MXDH_MS038", "MXDH_MS039", "MXDH_MS040", "MXDH_MS041", "MXDH_MS042", "MXDH_MS043", "MXDH_MS044", "MXDH_MS045", "MXDH_MS046", "MXDH_MS047", "MXDH_MS048", "MXDH_MS049", "MXDH_MS050", "MXDH_MS051", "C2G9800_576" }, p = { 11674, 0, -3418, 11672.85, 0, -3447.95, 11674.08, 0, -3477.91, 11675.05, -0.12, -3487.46, 11681.79, -1.03, -3525.11, 11693.09, -1.95, -3561.64, 11709.01, -2.87, -3596.41, 11729.58, -3.79, -3628.63, 11754.67, -4.71, -3657.48, 11783.83, -5.63, -3682.2, 11793.7, -5.8, -3689.02, 11813.94, -5.8, -3699.89, 11834.18, -5.8, -3710.76, 11845.29, -5.98, -3715.28, 11880.01, -6.94, -3726.08, 11915.78, -7.9, -3732.64, 11952.07, -8.86, -3735.02, 11962.64, -9, -3734.95, 12062.07, -9, -3725.72, 12071.42, -8.89, -3726.02, 12080.75, -8.56, -3726.7, 12119.8, -6.71, -3733.31, 12157.37, -4.85, -3745.87, 12192.65, -3, -3763.87, 12225, -1.15, -3786.75, 12253.9, 0.71, -3813.85, 12278.92, 2.56, -3844.56, 12282.76, 2.82, -3850.07, 12289.29, 3, -3860.13, 12303.61, 3, -3889.79, 12317.92, 3, -3919.45, 12321.73, 3.18, -3930.83, 12323.66, 3.44, -3937.26, 12332.13, 5.29, -3975.96, 12335.37, 7.15, -4015.44, 12333.15, 9, -4055, 12325.29, 10.85, -4093.82, 12311.75, 12.71, -4131.05, 12292.62, 14.56, -4165.73, 12287.35, 14.89, -4173.46, 12281.77, 15, -4180.96, 12211.72, 15, -4252.15, 12203.89, 14.83, -4260.79, 12196.26, 14.32, -4269.62, 12172.35, 12.05, -4300.38, 12150.95, 9.77, -4332.93, 12132.31, 7.5, -4367.13, 12116.73, 5.23, -4402.84, 12104.6, 2.95, -4439.85, 12096.32, 0.68, -4477.91, 12094.65, 0.17, -4489.48, 12093.36, 0, -4501.09, 12092.45, 0, -4513.06, 12093.46, 0, -4544 } },
		{ n = "HelixAeroW", cls = "aero", w = 52, l = 4, sp = 70, tr = "ABC", lab = "Aero East", ls = 170, t0 = 23.9, t1 = 18, low = true, s0 = true, s1 = true, np = { 150.3, 181.9 }, lg = { 135.8, 196.4 }, nd = { "C2G9800_576", "MXDH_LABT", "MXDH_AW01", "C2H3" }, p = { 12093.46, 0, -4544, 11903.46, 0, -4544, 11708, 0, -4544, 11568, 0, -4544 } },
		{ n = "HelixAeroC1", cls = "aero", w = 52, l = 4, sp = 70, tr = "ABC", lab = "Aero East", ls = 170, t0 = 23.9, low = true, s0 = true, nd = { "C2G9800_576", "MXDH_RINGM" }, p = { 12093.46, 0, -4544, 12288.04, 0, -4544 } },
		{ n = "HelixAeroC2", cls = "aero", w = 52, l = 4, sp = 70, tr = "ABC", lab = "Aero East", ls = 170, t0 = 24.1, low = true, s0 = true, nd = { "C2G10250_576", "MXDH_RINGM" }, p = { 12482.62, 0, -4544, 12288.04, 0, -4544 } },
		{ n = "HelixAeroE", cls = "aero", w = 52, l = 4, sp = 70, tr = "ABC", lab = "Aero East", ls = 170, t0 = 24.1, t1 = 33, low = true, s0 = true, s1 = true, np = { 110.11, 141.69 }, lg = { 95.61, 156.19 }, nd = { "C2G10250_576", "MXDH_CAPET", "MXDH_AE01", "C2JE" }, p = { 12482.62, 0, -4544, 12632.62, 0, -4544, 12748, 0, -4544, 12898, 0, -4544 } },
		{ n = "HelixRungNa", cls = "rung", w = 36, l = 2, sp = 45, tr = "", lab = "North Rung", ls = 240, t0 = 24.7, low = true, s0 = true, nd = { "MXDH_RCN", "MXDH_RNA01", "MXDH_RNA02", "MXDH_RNA03", "MXDH_RNA04", "MXDH_RNA05", "MXDH_RNM" }, p = { 12015.93, 3, -5037.44, 12040.68, 3, -5048.88, 12065.44, 3, -5060.32, 12090.19, 3, -5071.76, 12114.95, 3, -5083.2, 12139.71, 3, -5094.64, 12164.46, 3, -5106.08 } },
		{ n = "HelixRungNb", cls = "rung", w = 36, l = 2, sp = 45, tr = "", lab = "North Rung", ls = 240, t0 = 24.75, low = true, s0 = true, nd = { "MXDH_RMN", "MXDH_RNB01", "MXDH_RNB02", "MXDH_RNB03", "MXDH_RNB04", "MXDH_RNB05", "MXDH_RNM" }, p = { 12313, 3, -5174.71, 12288.24, 3, -5163.27, 12263.49, 3, -5151.83, 12238.73, 3, -5140.39, 12213.97, 3, -5128.95, 12189.22, 3, -5117.51, 12164.46, 3, -5106.08 } },
		{ n = "HelixRungSa", cls = "rung", w = 36, l = 2, sp = 45, tr = "", lab = "South Rung", ls = 240, t0 = 24.7, low = true, s0 = true, nd = { "MXDH_RCS", "MXDH_RSA01", "MXDH_RSA02", "MXDH_RSA03", "MXDH_RSA04", "MXDH_RSA05", "MXDH_RSM" }, p = { 12006.1, 3, -4033.37, 12030.89, 3, -4021.4, 12055.68, 3, -4009.44, 12080.48, 3, -3997.47, 12105.27, 3, -3985.51, 12130.06, 3, -3973.54, 12154.85, 3, -3961.58 } },
		{ n = "HelixRungSb", cls = "rung", w = 36, l = 2, sp = 45, tr = "", lab = "South Rung", ls = 240, t0 = 24.7, low = true, s0 = true, nd = { "MXDH_RMS", "MXDH_RSB01", "MXDH_RSB02", "MXDH_RSB03", "MXDH_RSB04", "MXDH_RSB05", "MXDH_RSM" }, p = { 12303.61, 3, -3889.79, 12278.82, 3, -3901.76, 12254.02, 3, -3913.72, 12229.23, 3, -3925.68, 12204.44, 3, -3937.65, 12179.65, 3, -3949.61, 12154.85, 3, -3961.58 } },
		{ n = "HelixLaneLaba", cls = "lane", w = 24, l = 2, sp = 30, tr = "", lab = "Lab Lane", ls = 300, t0 = 22.65, low = true, s0 = true, nd = { "MXDH_LABT", "MXDH_LLabA01", "MXDH_LLabA02", "MXDH_LLabA03", "MXDH_LLabA04", "MXDH_LLabA05", "MXDH_LLabA06", "MXDH_LLabA07", "MXDH_LLabA08", "MXDH_LLabA09", "MXDH_LLabM" }, p = { 11903.46, 0, -4544, 11892.44, 0.07, -4592.75, 11888.81, 0.23, -4616.2, 11886.23, 0.39, -4639.8, 11884.7, 0.54, -4663.48, 11884.22, 0.7, -4687.21, 11884.79, 0.86, -4710.93, 11886.42, 1.02, -4734.61, 11889.1, 1.18, -4758.19, 11892.82, 1.34, -4781.63, 11895.2, 1.42, -4793.25 } },
		{ n = "HelixLaneLabb", cls = "lane", w = 24, l = 2, sp = 30, tr = "", lab = "Lab Lane", ls = 300, t0 = 21.8, low = true, s0 = true, nd = { "MXDH_RCN", "MXDH_LLabB01", "MXDH_LLabB02", "MXDH_LLabB03", "MXDH_LLabB04", "MXDH_LLabB05", "MXDH_LLabB06", "MXDH_LLabB07", "MXDH_LLabB08", "MXDH_LLabB09", "MXDH_LLabB10", "MXDH_LLabM" }, p = { 12015.93, 3, -5037.44, 11984.87, 2.93, -4998.28, 11971.43, 2.77, -4978.72, 11958.88, 2.61, -4958.58, 11947.24, 2.46, -4937.9, 11936.53, 2.3, -4916.72, 11926.77, 2.14, -4895.09, 11917.97, 1.98, -4873.04, 11910.17, 1.82, -4850.63, 11903.37, 1.66, -4827.89, 11897.58, 1.5, -4804.88, 11895.2, 1.42, -4793.25 } },
		{ n = "HelixLaneCapea", cls = "lane", w = 24, l = 2, sp = 30, tr = "", lab = "Cape Lane", ls = 300, t0 = 22.7, low = true, s0 = true, nd = { "MXDH_CAPET", "MXDH_LCapeA01", "MXDH_LCapeA02", "MXDH_LCapeA03", "MXDH_LCapeA04", "MXDH_LCapeA05", "MXDH_LCapeA06", "MXDH_LCapeA07", "MXDH_LCapeA08", "MXDH_LCapeA09", "MXDH_LCapeA10", "MXDH_LCapeA11", "MXDH_LCapeA12", "MXDH_LCapeA13", "MXDH_LCapeA14", "MXDH_LCapeA15", "MXDH_LCapeM" }, p = { 12632.62, 0, -4544, 12643.47, 0.04, -4495.21, 12647.01, 0.14, -4472.09, 12649.56, 0.24, -4448.84, 12651.12, 0.33, -4425.51, 12651.69, 0.43, -4402.13, 12651.25, 0.53, -4378.74, 12649.83, 0.62, -4355.4, 12647.4, 0.72, -4332.14, 12643.99, 0.82, -4309, 12639.6, 0.92, -4286.03, 12634.23, 1.01, -4263.27, 12627.9, 1.11, -4240.75, 12620.61, 1.21, -4218.53, 12612.39, 1.31, -4196.64, 12603.23, 1.4, -4175.11, 12598.21, 1.45, -4164.56 } },
		{ n = "HelixLaneCapeb", cls = "lane", w = 24, l = 2, sp = 30, tr = "", lab = "Cape Lane", ls = 300, t0 = 24.8, low = true, s0 = true, nd = { "MXDH_RMS", "MXDH_LCapeB01", "MXDH_LCapeB02", "MXDH_LCapeB03", "MXDH_LCapeB04", "MXDH_LCapeB05", "MXDH_LCapeB06", "MXDH_LCapeB07", "MXDH_LCapeB08", "MXDH_LCapeB09", "MXDH_LCapeB10", "MXDH_LCapeB11", "MXDH_LCapeB12", "MXDH_LCapeB13", "MXDH_LCapeB14", "MXDH_LCapeB15", "MXDH_LCapeB16", "MXDH_LCapeM" }, p = { 12303.61, 3, -3889.79, 12349.25, 2.96, -3910.17, 12369.92, 2.86, -3921.12, 12390.1, 2.76, -3932.93, 12409.76, 2.67, -3945.59, 12428.87, 2.57, -3959.08, 12447.38, 2.47, -3973.37, 12465.27, 2.38, -3988.43, 12482.5, 2.28, -4004.25, 12499.04, 2.18, -4020.78, 12514.87, 2.08, -4038.01, 12529.94, 1.99, -4055.89, 12544.24, 1.89, -4074.4, 12557.73, 1.79, -4093.5, 12570.4, 1.69, -4113.15, 12582.22, 1.6, -4133.34, 12593.18, 1.5, -4154, 12598.21, 1.45, -4164.56 } },
		{ n = "HelixLaneDocka", cls = "lane", w = 24, l = 2, sp = 30, tr = "", lab = "Dock Lane", ls = 300, t0 = 21.8, low = true, s0 = true, nd = { "MXDH_RMN", "MXDH_LDockA01", "MXDH_LDockA02", "MXDH_LDockA03", "MXDH_LDockA04", "MXDH_LDockA05", "MXDH_LDockA06", "MXDH_LDockA07", "MXDH_LDockA08", "MXDH_LDockA09", "MXDH_LDockA10", "MXDH_LDockA11", "MXDH_LDockA12", "MXDH_LDockA13", "MXDH_LDockM" }, p = { 12313, 3, -5174.71, 12343.09, 2.85, -5214.53, 12354.25, 2.51, -5235.11, 12363.4, 2.16, -5256.66, 12370.45, 1.82, -5278.98, 12375.34, 1.48, -5301.87, 12378.02, 1.13, -5325.13, 12378.46, 0.79, -5348.53, 12376.67, 0.44, -5371.87, 12372.66, 0.1, -5394.93, 12366.47, -0.25, -5417.51, 12358.15, -0.59, -5439.39, 12347.77, -0.93, -5460.38, 12335.44, -1.28, -5480.27, 12328.36, -1.45, -5489.59 } },
		{ n = "HelixLaneDockb", cls = "lane", w = 24, l = 2, sp = 30, tr = "", lab = "Dock Lane", ls = 300, t0 = 23.5, low = true, s0 = true, nd = { "MXDH_DKL", "MXDH_LDockB01", "MXDH_LDockB02", "MXDH_LDockB03", "MXDH_LDockB04", "MXDH_LDockB05", "MXDH_LDockB06", "MXDH_LDockB07", "MXDH_LDockB08", "MXDH_LDockB09", "MXDH_LDockB10", "MXDH_LDockB11", "MXDH_LDockB12", "MXDH_LDockB13", "MXDH_LDockM" }, p = { 12020.8, -5.9, -5558.84, 12067.21, -5.75, -5577.2, 12090.02, -5.41, -5582.47, 12113.23, -5.06, -5585.54, 12136.62, -4.72, -5586.38, 12159.99, -4.38, -5584.97, 12183.12, -4.03, -5581.35, 12205.79, -3.69, -5575.53, 12227.81, -3.34, -5567.58, 12248.96, -3, -5557.55, 12269.07, -2.65, -5545.56, 12287.93, -2.31, -5531.7, 12305.39, -1.97, -5516.1, 12321.27, -1.62, -5498.91, 12328.36, -1.45, -5489.59 } },
		{ n = "HelixLaneGardena", cls = "lane", w = 24, l = 2, sp = 30, tr = "", lab = "Garden Lane", ls = 300, t0 = 23.3, low = true, s0 = true, nd = { "MXDH_RCS", "MXDH_LGardenA01", "MXDH_LGardenA02", "MXDH_LGardenA03", "MXDH_LGardenA04", "MXDH_LGardenA05", "MXDH_LGardenA06", "MXDH_LGardenA07", "MXDH_LGardenA08", "MXDH_LGardenA09", "MXDH_LGardenA10", "MXDH_LGardenM" }, p = { 12006.1, 3, -4033.37, 11958.59, 2.82, -4048.49, 11935.07, 2.4, -4051.27, 11911.39, 1.98, -4051.14, 11887.9, 1.56, -4048.12, 11864.97, 1.13, -4042.25, 11842.92, 0.71, -4033.61, 11822.09, 0.29, -4022.34, 11802.8, -0.13, -4008.61, 11785.33, -0.56, -3992.62, 11769.96, -0.98, -3974.61, 11763.43, -1.19, -3964.74 } },
		{ n = "HelixLaneGardenb", cls = "lane", w = 24, l = 2, sp = 30, tr = "", lab = "Garden Lane", ls = 300, t0 = 22.05, low = true, s0 = true, nd = { "MXDH_GDL", "MXDH_LGardenB01", "MXDH_LGardenB02", "MXDH_LGardenB03", "MXDH_LGardenB04", "MXDH_LGardenB05", "MXDH_LGardenB06", "MXDH_LGardenB07", "MXDH_LGardenB08", "MXDH_LGardenB09", "MXDH_LGardenB10", "MXDH_LGardenB11", "MXDH_LGardenM" }, p = { 11813.94, -5.8, -3699.89, 11777.03, -5.62, -3733.41, 11762.84, -5.2, -3752.37, 11751.07, -4.78, -3772.92, 11741.9, -4.36, -3794.75, 11735.48, -3.93, -3817.54, 11731.9, -3.51, -3840.95, 11731.2, -3.09, -3864.62, 11733.41, -2.67, -3888.19, 11738.49, -2.24, -3911.32, 11746.36, -1.82, -3933.66, 11756.9, -1.4, -3954.86, 11763.43, -1.19, -3964.74 } },
	}
	for _, n in { "C2G9430_m550", "C2G9430_1702", "C2H3", "C2JE" } do W.Existing[n] = true end -- (City 2's nodes its chains meet)
	ZH.chains, ZH.names, ZH.byName = {}, {}, {}
	for _, c in CH do
		local pts = {}
		for i = 1, #c.p, 3 do table.insert(pts, V3(c.p[i], c.p[i + 1], c.p[i + 2])) end
		assert(#pts == #c.nd, "Z5: " .. c.n .. ": points and nodes differ")
		local js = {}
		for i = 1, #(c.j or {}), 2 do table.insert(js, { i = c.j[i], half = c.j[i + 1] }) end
		local function pairsOf(t: { number }?): { { number } }?
			if not t then return nil end
			local out = {}
			for i = 1, #t, 2 do table.insert(out, { t[i], t[i + 1] }) end
			return out
		end
		local on = ZH.Traffic and c.tr ~= "" and string.find(c.tr, ZH.Set, 1, true) ~= nil
		local ch = { name = c.n, kind = "road", width = c.w, lanes = c.l, speed = c.sp, root = "MXMain", district = "HaloCity",
			traffic = if on then nil else false, lampStep = c.ls, pts = pts, nodes = c.nd, trim0 = c.t0, trim1 = c.t1, lowStart = c.low,
			stop0 = c.s0, stop1 = c.s1, junctions = if #js > 0 then js else nil, noPaint = pairsOf(c.np), lampGaps = pairsOf(c.lg),
			widths = c.ws, netOneLane = if c.one and on then c.one[ZH.Set] else nil, z5 = c.cls, walk = ({ blvd = 14, aero = 14, rung = 12, lane = 8 })[c.cls] }
		table.insert(W.Chains, ch)
		table.insert(ZH.chains, c.n)
		table.insert(ZH.names, { c.n, c.lab })
		ZH.byName[c.n] = ch
	end
	ZH.mine = {}
	for _, n in ZH.chains do ZH.mine[n] = true end
	-- 3. THE JUNCTIONS (node, x, z), THE BRIDGES (upper over lower: their crossing, the two levels, the upper deck's span
	-- half along it over the lower road's deck and sidewalks, the zone of its bridge sidewalks and parapets)
	ZH.junctions = {
		CT = { node = "MXDH_CAPET", x = 12632.62, z = -4544, what = "Cape Lane's T on AeroEast" },
		DK = { node = "MXDH_DKL", x = 12020.8, z = -5558.84, what = "Dock Lane's landing on Cyan Way" },
		FN = { node = "MXDH_FN", x = 11674, z = -5670, what = "the north fork" },
		FS = { node = "MXDH_FS", x = 11674, z = -3418, what = "the south fork" },
		GD = { node = "MXDH_GDL", x = 11813.94, z = -3699.89, what = "Garden Lane's landing on Magenta Way" },
		LT = { node = "MXDH_LABT", x = 11903.46, z = -4544, what = "Lab Lane's T on AeroEast" },
		RCN = { node = "MXDH_RCN", x = 12015.93, z = -5037.44, what = "the North Rung and Lab Lane on Cyan Way" },
		RCS = { node = "MXDH_RCS", x = 12006.1, z = -4033.37, what = "the South Rung and Garden Lane on Cyan Way" },
		RMN = { node = "MXDH_RMN", x = 12313, z = -5174.71, what = "the North Rung and Dock Lane on Magenta Way" },
		RMS = { node = "MXDH_RMS", x = 12303.61, z = -3889.79, what = "the South Rung and Cape Lane on Magenta Way" },
		XC = { node = "C2G10250_576", x = 12482.62, z = -4544, what = "Cyan Way x AeroEast (lit; its name and list place kept)" },
		XM = { node = "C2G9800_576", x = 12093.46, z = -4544, what = "Magenta Way x AeroEast (lit; its name and list place kept)" },
	}
	ZH.bridges = {
		{ id = "DOCK", name = "DOCK BRIDGE", upper = "HelixMagentaN", lower = "HelixCyanN", x = 12025.91, z = -5337.42, aUp = 549.15, aLo = 1035.63, yUp = 15, yLo = -9, angle = 64, span = 44.5, zone = 76.01, clear = 22 },
		{ id = "LAB", name = "LAB BRIDGE", upper = "HelixCyanN", lower = "HelixMagentaN", x = 12250.67, z = -4851.25, aUp = 415.1, aLo = 1260.69, yUp = 15, yLo = -9, angle = 62.74, span = 45, zone = 77.6, clear = 22 },
		{ id = "CAPE", name = "CAPE BRIDGE", upper = "HelixMagentaS", lower = "HelixCyanS", x = 12245.95, z = -4217.37, aUp = 1240.13, aLo = 438.06, yUp = 15, yLo = -9, angle = 62.7, span = 45.01, zone = 77.66, clear = 22 },
		{ id = "GARDEN", name = "GARDEN BRIDGE", upper = "HelixCyanS", lower = "HelixMagentaS", x = 12010.82, z = -3730.48, aUp = 1064.06, aLo = 521.51, yUp = 15, yLo = -9, angle = 64.23, span = 44.42, zone = 75.72, clear = 22 },
	}
	-- 4. THE SIDEWALKS (tools/z5_gen.py: every chord's two strips, 14 / 12 / 8 wide, the gate's none as today; off every
	-- other road's deck at about their height, a give-way road's starting beyond the road it meets): q = whole pieces
	-- { kerb0 x, z, kerb1 x, z, outer1 x, z, outer0 x, z, top0, top1, thick } (72's walkPiece3), p = cut pieces
	-- { thick, x, z, top, x, z, top, ... } (convex: laid as triangles). Tops 0.8 over the street's node, 1.2 thick (2.4 on
	-- a bridge's span)
	ZH.walkQ = {
		{ 11668.812, -5696, 11721.396, -5717.854, 11716.962, -5731.172, 11666.019, -5710, 0.8, 0.8, 1.2 },
		{ 11737.864, -5668.386, 11742.045, -5669.449, 11744.831, -5655.712, 11742.298, -5655.068, 0.782, 0.742, 1.2 },
		{ 11721.396, -5717.854, 11731.695, -5720.471, 11728.909, -5734.208, 11716.962, -5731.172, 0.8, 0.73, 1.2 },
		{ 11742.045, -5669.449, 11776.212, -5674.66, 11777.204, -5660.65, 11744.831, -5655.712, 0.706, 0.059, 1.2 },
		{ 11731.695, -5720.471, 11772.528, -5726.7, 11771.536, -5740.71, 11728.909, -5734.208, 0.73, 0.02, 1.2 },
		{ 11776.212, -5674.66, 11809.987, -5674.322, 11808.747, -5660.334, 11777.204, -5660.65, -0.019, -0.652, 1.2 },
		{ 11772.528, -5726.7, 11814.593, -5726.278, 11815.833, -5740.266, 11771.536, -5740.71, 0.02, -0.69, 1.2 },
		{ 11809.987, -5674.322, 11843.455, -5668.686, 11840.092, -5655.055, 11808.747, -5660.334, -0.728, -1.363, 1.2 },
		{ 11814.593, -5726.278, 11855.945, -5719.314, 11859.308, -5732.945, 11815.833, -5740.266, -0.69, -1.4, 1.2 },
		{ 11843.455, -5668.686, 11875.854, -5658.06, 11870.531, -5645.072, 11840.092, -5655.055, -1.437, -2.075, 1.2 },
		{ 11855.945, -5719.314, 11895.626, -5706.3, 11900.949, -5719.288, 11859.308, -5732.945, -1.4, -2.11, 1.2 },
		{ 11875.854, -5658.06, 11906.504, -5642.834, 11899.387, -5630.737, 11870.531, -5645.072, -2.145, -2.786, 1.2 },
		{ 11895.626, -5706.3, 11932.936, -5687.766, 11940.053, -5699.863, 11900.949, -5719.288, -2.11, -2.82, 1.2 },
		{ 11906.504, -5642.834, 11934.766, -5623.396, 11926.035, -5612.409, 11899.387, -5630.737, -2.854, -3.496, 1.2 },
		{ 11932.936, -5687.766, 11967.194, -5664.204, 11975.925, -5675.191, 11940.053, -5699.863, -2.82, -3.53, 1.2 },
		{ 11934.766, -5623.396, 11960.107, -5600.236, 11949.945, -5590.557, 11926.035, -5612.409, -3.564, -4.206, 1.2 },
		{ 11967.194, -5664.204, 11997.853, -5636.184, 12008.015, -5645.863, 11975.925, -5675.191, -3.53, -4.24, 1.2 },
		{ 11960.107, -5600.236, 11982.399, -5573.32, 11971.209, -5564.882, 11949.945, -5590.557, -4.274, -4.928, 1.2 },
		{ 11997.853, -5636.184, 12023.961, -5604.66, 12035.151, -5613.098, 12008.015, -5645.863, -4.24, -4.95, 1.2 },
		{ 11982.399, -5573.32, 11987.707, -5565.569, 11975.725, -5558.289, 11971.209, -5564.882, -4.965, -5.082, 1.2 },
		{ 12023.961, -5604.66, 12032.213, -5592.611, 12044.195, -5599.891, 12035.151, -5613.098, -4.95, -5.1, 1.2 },
		{ 11987.707, -5565.569, 11997.878, -5546.569, 11985.535, -5539.962, 11975.725, -5558.289, -5.1, -5.1, 1.2 },
		{ 11997.878, -5546.569, 12008.038, -5527.589, 11995.329, -5521.666, 11985.535, -5539.962, -5.1, -5.1, 1.2 },
		{ 12008.038, -5527.589, 12011.524, -5518.882, 11998.291, -5514.269, 11995.329, -5521.666, -5.119, -5.244, 1.2 },
		{ 12055.242, -5549.591, 12060.676, -5536.018, 12073.909, -5540.631, 12067.951, -5555.514, -5.1, -5.26, 1.2 },
		{ 12011.524, -5518.882, 12020.443, -5489.002, 12006.752, -5485.924, 11998.291, -5514.269, -5.285, -5.942, 1.2 },
		{ 12060.676, -5536.018, 12071.297, -5500.438, 12084.988, -5503.516, 12073.909, -5540.631, -5.26, -5.98, 1.2 },
		{ 12020.443, -5489.002, 12025.068, -5458.869, 12011.078, -5457.738, 12006.752, -5485.924, -6.017, -6.651, 1.2 },
		{ 12071.297, -5500.438, 12077.032, -5463.071, 12091.022, -5464.202, 12084.988, -5503.516, -5.98, -6.69, 1.2 },
		{ 12025.068, -5458.869, 12025.344, -5428.507, 12011.335, -5429.41, 12011.078, -5457.738, -6.729, -7.36, 1.2 },
		{ 12077.032, -5463.071, 12077.376, -5425.153, 12091.385, -5424.25, 12091.022, -5464.202, -6.69, -7.4, 1.2 },
		{ 12025.344, -5428.507, 12021.083, -5397.783, 12007.305, -5400.353, 12011.335, -5429.41, -7.44, -8.085, 1.2 },
		{ 12077.376, -5425.153, 12072.257, -5388.237, 12086.035, -5385.667, 12091.385, -5424.25, -7.4, -8.11, 1.2 },
		{ 12021.083, -5397.783, 12019.889, -5392.705, 12006.497, -5396.914, 12007.305, -5400.353, -8.123, -8.179, 1.2 },
		{ 12072.257, -5388.237, 12069.631, -5377.075, 12083.023, -5372.866, 12086.035, -5385.667, -8.11, -8.2, 1.2 },
		{ 12019.889, -5392.705, 11983.476, -5300.982, 11970.314, -5305.77, 12006.497, -5396.914, -8.2, -8.2, 1.2 },
		{ 12069.631, -5377.075, 12032.364, -5283.198, 12045.526, -5278.41, 12083.023, -5372.866, -8.2, -8.2, 1.2 },
		{ 11983.476, -5300.982, 11979.449, -5288.825, 11966.095, -5293.032, 11970.314, -5305.77, -8.2, -8.03, 1.2 },
		{ 12032.364, -5283.198, 12029.051, -5273.195, 12042.405, -5268.988, 12045.526, -5278.41, -8.189, -8.036, 1.2 },
		{ 11979.449, -5288.825, 11975.759, -5276.488, 11962.222, -5280.083, 11966.095, -5293.032, -8.03, -7.52, 1.2 },
		{ 12029.051, -5273.195, 12026.041, -5263.132, 12039.578, -5259.537, 12042.405, -5268.988, -8.013, -7.555, 1.2 },
		{ 11975.759, -5276.488, 11967.047, -5239.042, 11953.261, -5241.568, 11962.222, -5280.083, -7.52, -5.39, 1.2 },
		{ 12026.041, -5263.132, 12018.253, -5229.658, 12032.039, -5227.132, 12039.578, -5259.537, -7.473, -5.462, 1.2 },
		{ 11967.047, -5239.042, 11961.852, -5200.471, 11947.885, -5201.657, 11953.261, -5241.568, -5.39, -3.26, 1.2 },
		{ 12018.253, -5229.658, 12013.728, -5196.069, 12027.695, -5194.883, 12032.039, -5227.132, -5.318, -3.335, 1.2 },
		{ 11961.852, -5200.471, 11960.468, -5161.443, 11946.45, -5161.202, 11947.885, -5201.657, -3.26, -1.14, 1.2 },
		{ 12013.728, -5196.069, 12012.532, -5162.337, 12026.55, -5162.578, 12027.695, -5194.883, -3.185, -1.22, 1.2 },
		{ 11960.468, -5161.443, 11963.206, -5122.292, 11949.295, -5120.526, 11946.45, -5161.202, -1.14, 0.99, 1.2 },
		{ 12012.532, -5162.337, 12014.874, -5128.848, 12028.785, -5130.614, 12026.55, -5162.578, -1.06, 0.904, 1.2 },
		{ 11963.206, -5122.292, 11970.265, -5084.069, 11956.596, -5080.994, 11949.295, -5120.526, 0.99, 3.12, 1.2 },
		{ 12014.874, -5128.848, 12021.035, -5095.491, 12034.704, -5098.566, 12028.785, -5130.614, 1.076, 3.061, 1.2 },
		{ 11970.265, -5084.069, 11973.576, -5071.619, 11960.118, -5067.753, 11956.596, -5080.994, 3.12, 3.62, 1.2 },
		{ 12021.035, -5095.491, 12023.564, -5085.981, 12037.022, -5089.847, 12034.704, -5098.566, 3.164, 3.597, 1.2 },
		{ 11973.576, -5071.619, 11977.781, -5058.007, 11964.68, -5052.982, 11960.118, -5067.753, 3.62, 3.8, 1.2 },
		{ 12023.564, -5085.981, 12026.439, -5076.673, 12039.54, -5081.698, 12037.022, -5089.847, 3.628, 3.774, 1.2 },
		{ 12006.866, -4995.068, 12014.509, -4983.045, 12002.84, -4975.305, 11994.55, -4988.346, 3.8, 3.98, 1.2 },
		{ 12052.614, -5020.032, 12057.851, -5011.795, 12069.52, -5019.535, 12064.93, -5026.754, 3.826, 3.972, 1.2 },
		{ 12014.509, -4983.045, 12021.833, -4972.456, 12010.629, -4964.044, 12002.84, -4975.305, 3.98, 4.48, 1.2 },
		{ 12057.851, -5011.795, 12063.447, -5003.704, 12074.651, -5012.116, 12069.52, -5019.535, 4.002, 4.435, 1.2 },
		{ 12021.833, -4972.456, 12046.37, -4942.301, 12036.009, -4932.852, 12010.629, -4964.044, 4.48, 6.61, 1.2 },
		{ 12063.447, -5003.704, 12084.85, -4977.399, 12095.211, -4986.848, 12074.651, -5012.116, 4.539, 6.524, 1.2 },
		{ 12046.37, -4942.301, 12074.408, -4914.845, 12065.14, -4904.326, 12036.009, -4932.852, 6.61, 8.74, 1.2 },
		{ 12084.85, -4977.399, 12108.832, -4953.915, 12118.1, -4964.434, 12095.211, -4986.848, 6.696, 8.66, 1.2 },
		{ 12074.408, -4914.845, 12105.036, -4890.6, 12096.887, -4879.195, 12065.14, -4904.326, 8.74, 10.86, 1.2 },
		{ 12108.832, -4953.915, 12135.304, -4932.96, 12143.453, -4944.365, 12118.1, -4964.434, 8.82, 10.785, 1.2 },
		{ 12105.036, -4890.6, 12137.77, -4869.561, 12130.76, -4857.425, 12096.887, -4879.195, 10.86, 12.99, 1.2 },
		{ 12135.304, -4932.96, 12163.81, -4914.639, 12170.82, -4926.775, 12143.453, -4944.365, 10.935, 12.918, 1.2 },
		{ 12137.77, -4869.561, 12171.936, -4851.929, 12165.898, -4839.291, 12130.76, -4857.425, 12.99, 15.12, 1.2 },
		{ 12163.81, -4914.639, 12194.364, -4898.871, 12200.402, -4911.509, 12170.82, -4926.775, 13.062, 15.073, 1.2 },
		{ 12171.936, -4851.929, 12183.709, -4846.742, 12178.253, -4833.847, 12165.898, -4839.291, 15.12, 15.63, 2.4 },
		{ 12194.364, -4898.871, 12203.971, -4894.638, 12209.427, -4907.533, 12200.402, -4911.509, 15.155, 15.613, 2.4 },
		{ 12183.709, -4846.742, 12195.72, -4841.869, 12190.906, -4828.713, 12178.253, -4833.847, 15.63, 15.8, 2.4 },
		{ 12203.971, -4894.638, 12213.6, -4890.731, 12218.414, -4903.887, 12209.427, -4907.533, 15.636, 15.787, 2.4 },
		{ 12195.72, -4841.869, 12290.135, -4810.984, 12285.033, -4797.923, 12190.906, -4828.713, 15.8, 15.8, 2.4 },
		{ 12213.6, -4890.731, 12309.085, -4859.496, 12314.187, -4872.557, 12218.414, -4903.887, 15.8, 15.8, 2.4 },
		{ 12290.135, -4810.984, 12297.434, -4807.649, 12291.384, -4795.021, 12285.033, -4797.923, 15.782, 15.686, 2.4 },
		{ 12309.085, -4859.496, 12319.906, -4854.551, 12325.956, -4867.179, 12314.187, -4872.557, 15.8, 15.68, 2.4 },
		{ 12297.434, -4807.649, 12305.018, -4803.844, 12298.253, -4791.574, 12291.384, -4795.021, 15.662, 15.339, 2.4 },
		{ 12319.906, -4854.551, 12330.142, -4849.416, 12336.907, -4861.686, 12325.956, -4867.179, 15.68, 15.3, 2.4 },
		{ 12305.018, -4803.844, 12332.86, -4787.051, 12324.901, -4775.502, 12298.253, -4791.574, 15.25, 13.629, 1.2 },
		{ 12330.142, -4849.416, 12362.42, -4829.949, 12370.379, -4841.498, 12336.907, -4861.686, 15.3, 13.55, 1.2 },
		{ 12332.86, -4787.051, 12358.037, -4767.349, 12348.753, -4756.837, 12324.901, -4775.502, 13.471, 11.877, 1.2 },
		{ 12362.42, -4829.949, 12392.523, -4806.391, 12401.807, -4816.903, 12370.379, -4841.498, 13.55, 11.8, 1.2 },
		{ 12358.037, -4767.349, 12380.766, -4744.73, 12370.322, -4735.371, 12348.753, -4756.837, 11.723, 10.124, 1.2 },
		{ 12392.523, -4806.391, 12419.554, -4779.49, 12429.998, -4788.849, 12401.807, -4816.903, 11.8, 10.05, 1.2 },
		{ 12380.766, -4744.73, 12400.824, -4719.595, 12389.394, -4711.473, 12370.322, -4735.371, 9.976, 8.372, 1.2 },
		{ 12419.554, -4779.49, 12443.276, -4749.765, 12454.706, -4757.887, 12429.998, -4788.849, 10.05, 8.3, 1.2 },
		{ 12400.824, -4719.595, 12418.019, -4692.3, 12405.774, -4685.473, 12389.394, -4711.473, 8.228, 6.619, 1.2 },
		{ 12443.276, -4749.765, 12463.501, -4717.66, 12475.746, -4724.487, 12454.706, -4757.887, 8.3, 6.55, 1.2 },
		{ 12418.019, -4692.3, 12432.241, -4663.239, 12419.345, -4657.741, 12405.774, -4685.473, 6.481, 4.868, 1.2 },
		{ 12463.501, -4717.66, 12480.139, -4683.661, 12493.035, -4689.159, 12475.746, -4724.487, 6.55, 4.8, 1.2 },
		{ 12432.241, -4663.239, 12443.393, -4632.776, 12430.003, -4628.628, 12419.345, -4657.741, 4.732, 3.116, 1.2 },
		{ 12480.139, -4683.661, 12493.127, -4648.184, 12506.517, -4652.332, 12493.035, -4689.159, 4.8, 3.05, 1.2 },
		{ 12443.393, -4632.776, 12451.542, -4600.846, 12437.866, -4597.817, 12430.003, -4628.628, 2.984, 1.341, 1.2 },
		{ 12493.127, -4648.184, 12502.338, -4612.094, 12516.014, -4615.123, 12506.517, -4652.332, 3.05, 1.3, 1.2 },
		{ 12451.542, -4600.846, 12453.16, -4592.248, 12439.364, -4589.856, 12437.866, -4597.817, 1.268, 0.934, 1.2 },
		{ 12502.338, -4612.094, 12504.4, -4601.132, 12518.196, -4603.524, 12516.014, -4615.123, 1.3, 0.92, 1.2 },
		{ 12453.16, -4592.248, 12454.599, -4583.176, 12440.739, -4581.192, 12439.364, -4589.856, 0.916, 0.805, 1.2 },
		{ 12504.4, -4601.132, 12506.081, -4590.544, 12519.941, -4592.528, 12518.196, -4603.524, 0.92, 0.8, 1.2 },
		{ 12454.599, -4583.176, 12455.901, -4572.98, 12441.922, -4571.919, 12440.739, -4581.192, 0.8, 0.8, 1.2 },
		{ 12506.081, -4590.544, 12507.819, -4576.92, 12521.798, -4577.981, 12519.941, -4592.528, 0.8, 0.8, 1.2 },
		{ 11668.893, -3392, 11721.713, -3370.417, 11717.386, -3357.062, 11666.143, -3378, 0.8, 0.8, 1.2 },
		{ 11721.713, -3370.417, 11730.013, -3368.397, 11726.881, -3354.75, 11717.386, -3357.062, 0.8, 0.85, 1.2 },
		{ 11737.787, -3420.023, 11741.647, -3419.083, 11744.779, -3432.73, 11742.114, -3433.378, 0.816, 0.847, 1.2 },
		{ 11730.013, -3368.397, 11737.776, -3366.722, 11735.529, -3352.885, 11726.881, -3354.75, 0.85, 1, 1.2 },
		{ 11741.647, -3419.083, 11746.124, -3418.118, 11748.371, -3431.955, 11744.779, -3432.73, 0.858, 0.968, 1.2 },
		{ 11737.776, -3366.722, 11779.953, -3362.081, 11779.621, -3348.033, 11735.529, -3352.885, 1, 2.21, 1.2 },
		{ 11746.124, -3418.118, 11781.187, -3414.259, 11781.519, -3428.307, 11748.371, -3431.955, 1.042, 2.14, 1.2 },
		{ 11779.953, -3362.081, 11823.129, -3364.775, 11825.158, -3350.874, 11779.621, -3348.033, 2.21, 3.43, 1.2 },
		{ 11781.187, -3414.259, 11815.591, -3416.405, 11813.562, -3430.306, 11781.519, -3428.307, 2.28, 3.362, 1.2 },
		{ 11823.129, -3364.775, 11865.105, -3374.498, 11869.35, -3361.111, 11825.158, -3350.874, 3.43, 4.65, 1.2 },
		{ 11815.591, -3416.405, 11849.335, -3424.222, 11845.09, -3437.609, 11813.562, -3430.306, 3.498, 4.585, 1.2 },
		{ 11865.105, -3374.498, 11904.858, -3390.68, 11911.13, -3378.117, 11869.35, -3361.111, 4.65, 5.87, 1.2 },
		{ 11849.335, -3424.222, 11881.562, -3437.34, 11875.29, -3449.903, 11845.09, -3437.609, 4.715, 5.807, 1.2 },
		{ 11904.858, -3390.68, 11941.602, -3412.682, 11949.701, -3401.214, 11911.13, -3378.117, 5.87, 7.08, 1.2 },
		{ 11881.562, -3437.34, 11911.518, -3455.278, 11903.419, -3466.746, 11875.29, -3449.903, 5.932, 7.019, 1.2 },
		{ 11941.602, -3412.682, 11974.58, -3439.916, 11984.299, -3429.786, 11949.701, -3401.214, 7.08, 8.3, 1.2 },
		{ 11911.518, -3455.278, 11938.48, -3477.544, 11928.761, -3487.674, 11903.419, -3466.746, 7.142, 8.239, 1.2 },
		{ 11974.58, -3439.916, 12003.157, -3471.739, 12014.28, -3463.172, 11984.299, -3429.786, 8.3, 9.52, 1.2 },
		{ 11938.48, -3477.544, 11961.843, -3503.561, 11950.72, -3512.128, 11928.761, -3487.674, 8.361, 9.458, 1.2 },
		{ 12003.157, -3471.739, 12026.672, -3507.558, 12038.972, -3500.783, 12014.28, -3463.172, 9.52, 10.73, 1.2 },
		{ 11961.843, -3503.561, 11980.988, -3532.722, 11968.688, -3539.497, 11950.72, -3512.128, 9.581, 10.667, 1.2 },
		{ 12026.672, -3507.558, 12044.428, -3546.685, 12057.641, -3541.923, 12038.972, -3500.783, 10.73, 11.95, 1.2 },
		{ 11980.988, -3532.722, 11995.352, -3564.375, 11982.139, -3569.137, 11968.688, -3539.497, 10.793, 11.885, 1.2 },
		{ 12044.428, -3546.685, 12055.759, -3588.29, 12069.575, -3585.743, 12057.641, -3541.923, 11.95, 13.17, 1.2 },
		{ 11995.352, -3564.375, 12004.441, -3597.75, 11990.625, -3600.297, 11982.139, -3569.137, 12.015, 13.102, 1.2 },
		{ 12055.759, -3588.29, 12060.026, -3631.38, 12074.078, -3631.213, 12069.575, -3585.743, 13.17, 14.39, 1.2 },
		{ 12004.441, -3597.75, 12007.834, -3632, 11993.782, -3632.167, 11990.625, -3600.297, 13.238, 14.319, 1.2 },
		{ 12060.026, -3631.38, 12056.848, -3673.711, 12070.755, -3675.472, 12074.078, -3631.213, 14.39, 15.6, 1.2 },
		{ 12007.834, -3632, 12005.192, -3667.169, 11991.285, -3665.408, 11993.782, -3632.167, 14.46, 15.559, 1.2 },
		{ 12056.848, -3673.711, 12055.448, -3681.537, 12069.193, -3684.201, 12070.755, -3675.472, 15.6, 15.75, 2.4 },
		{ 12005.192, -3667.169, 12004.392, -3671.643, 11990.647, -3668.979, 11991.285, -3665.408, 15.632, 15.741, 2.4 },
		{ 12055.448, -3681.537, 12053.688, -3689.963, 12067.176, -3693.864, 12069.193, -3684.201, 15.75, 15.8, 2.4 },
		{ 12004.392, -3671.643, 12003.592, -3675.477, 11990.104, -3671.576, 11990.647, -3668.979, 15.753, 15.784, 2.4 },
		{ 12053.688, -3689.963, 12018.348, -3784.674, 12031.598, -3789.21, 12067.176, -3693.864, 15.8, 15.8, 2.4 },
		{ 12003.592, -3675.477, 11969.132, -3767.826, 11955.882, -3763.29, 11990.104, -3671.576, 15.8, 15.8, 2.4 },
		{ 12018.348, -3784.674, 12015.238, -3794.638, 12028.661, -3798.622, 12031.598, -3789.21, 15.79, 15.635, 2.4 },
		{ 11969.132, -3767.826, 11965.382, -3779.842, 11951.959, -3775.858, 11955.882, -3763.29, 15.8, 15.63, 2.4 },
		{ 12015.238, -3794.638, 12012.434, -3804.595, 12026.027, -3807.974, 12028.661, -3798.622, 15.614, 15.174, 2.4 },
		{ 11965.382, -3779.842, 11961.946, -3792.045, 11948.353, -3788.666, 11951.959, -3775.858, 15.63, 15.14, 2.4 },
		{ 12012.434, -3804.595, 12005.035, -3838.84, 12018.86, -3841.145, 12026.027, -3807.974, 15.094, 13.072, 1.2 },
		{ 11961.946, -3792.045, 11953.685, -3830.28, 11939.86, -3827.975, 11948.353, -3788.666, 15.14, 13, 1.2 },
		{ 12005.035, -3838.84, 12000.982, -3873.158, 12014.967, -3874.109, 12018.86, -3841.145, 12.929, 10.944, 1.2 },
		{ 11953.685, -3830.28, 11949.038, -3869.622, 11935.053, -3868.671, 11939.86, -3827.975, 13, 10.87, 1.2 },
		{ 12000.982, -3873.158, 12000.351, -3907.556, 12014.362, -3907.07, 12014.967, -3874.109, 10.795, 8.81, 1.2 },
		{ 11949.038, -3869.622, 11948.309, -3909.364, 11934.298, -3909.85, 11935.053, -3868.671, 10.87, 8.73, 1.2 },
		{ 12000.351, -3907.556, 12003.35, -3941.637, 12017.226, -3939.616, 12014.362, -3907.07, 8.651, 6.685, 1.2 },
		{ 11948.309, -3909.364, 11951.81, -3949.143, 11937.934, -3951.164, 11934.298, -3909.85, 8.73, 6.6, 1.2 },
		{ 12003.35, -3941.637, 12010.271, -3975.522, 12023.878, -3972.185, 12017.226, -3939.616, 6.515, 4.519, 1.2 },
		{ 11951.81, -3949.143, 11959.729, -3987.918, 11946.122, -3991.255, 11937.934, -3951.164, 6.6, 4.46, 1.2 },
		{ 12010.271, -3975.522, 12012.893, -3984.658, 12026.276, -3980.538, 12023.878, -3972.185, 4.416, 4.002, 1.2 },
		{ 11959.729, -3987.918, 11963.187, -3999.962, 11949.804, -4004.082, 11946.122, -3991.255, 4.46, 3.98, 1.2 },
		{ 12012.893, -3984.658, 12015.952, -3993.957, 12028.963, -3988.705, 12026.276, -3980.538, 3.973, 3.826, 1.2 },
		{ 11963.187, -3999.962, 11967.628, -4013.463, 11954.617, -4018.715, 11949.804, -4004.082, 3.98, 3.8, 1.2 },
		{ 12043.081, -4050.175, 12048.45, -4058.348, 12060, -4050.431, 12055.288, -4043.259, 3.774, 3.628, 1.2 },
		{ 11997.739, -4075.865, 12005.55, -4087.752, 11994, -4095.669, 11985.532, -4082.781, 3.8, 3.62, 1.2 },
		{ 12048.45, -4058.348, 12053.979, -4066.086, 12065.055, -4057.505, 12060, -4050.431, 3.598, 3.184, 1.2 },
		{ 12005.55, -4087.752, 12012.841, -4097.954, 12001.765, -4106.535, 11994, -4095.669, 3.62, 3.14, 1.2 },
		{ 12053.979, -4066.086, 12076.202, -4092.59, 12086.418, -4082.985, 12065.055, -4057.505, 3.082, 1.085, 1.2 },
		{ 12012.841, -4097.954, 12038.258, -4128.27, 12028.042, -4137.875, 12001.765, -4106.535, 3.14, 1, 1.2 },
		{ 12076.202, -4092.59, 12101.018, -4116.142, 12110.116, -4105.476, 12086.418, -4082.985, 0.915, -1.051, 1.2 },
		{ 12038.258, -4128.27, 12067.222, -4155.758, 12058.124, -4166.424, 12028.042, -4137.875, 1, -1.13, 1.2 },
		{ 12101.018, -4116.142, 12128.345, -4137.057, 12136.302, -4125.517, 12110.116, -4105.476, -1.21, -3.195, 1.2 },
		{ 12067.222, -4155.758, 12098.795, -4179.923, 12090.838, -4191.463, 12058.124, -4166.424, -1.13, -3.27, 1.2 },
		{ 12128.345, -4137.057, 12157.725, -4155.228, 12164.524, -4142.971, 12136.302, -4125.517, -3.344, -5.329, 1.2 },
		{ 12098.795, -4179.923, 12132.475, -4200.752, 12125.676, -4213.009, 12090.838, -4191.463, -3.27, -5.4, 1.2 },
		{ 12157.725, -4155.228, 12189.147, -4170.754, 12194.961, -4158.011, 12164.524, -4142.971, -5.471, -7.494, 1.2 },
		{ 12132.475, -4200.752, 12167.553, -4218.086, 12161.739, -4230.829, 12125.676, -4213.009, -5.4, -7.54, 1.2 },
		{ 12189.147, -4170.754, 12198.676, -4174.751, 12203.907, -4161.763, 12194.961, -4158.011, -7.574, -8.014, 1.2 },
		{ 12167.553, -4218.086, 12179.244, -4222.989, 12174.013, -4235.977, 12161.739, -4230.829, -7.54, -8.03, 1.2 },
		{ 12198.676, -4174.751, 12208.247, -4178.449, 12212.85, -4165.219, 12203.907, -4161.763, -8.035, -8.187, 1.2 },
		{ 12179.244, -4222.989, 12191.153, -4227.591, 12186.55, -4240.821, 12174.013, -4235.977, -8.03, -8.2, 1.2 },
		{ 12208.247, -4178.449, 12304.225, -4208.225, 12309.134, -4195.09, 12212.85, -4165.219, -8.2, -8.2, 1.2 },
		{ 12191.153, -4227.591, 12285.995, -4257.015, 12281.086, -4270.15, 12186.55, -4240.821, -8.2, -8.2, 1.2 },
		{ 12304.225, -4208.225, 12316.464, -4213.609, 12322.637, -4201.029, 12309.134, -4195.09, -8.2, -8.05, 1.2 },
		{ 12285.995, -4257.015, 12293.536, -4260.331, 12287.363, -4272.911, 12281.086, -4270.15, -8.179, -8.065, 1.2 },
		{ 12316.464, -4213.609, 12350.258, -4231.984, 12357.705, -4220.097, 12322.637, -4201.029, -8.05, -7.09, 1.2 },
		{ 12293.536, -4260.331, 12322.602, -4276.136, 12315.155, -4288.023, 12287.363, -4272.911, -8.021, -7.133, 1.2 },
		{ 12350.258, -4231.984, 12381.938, -4254.658, 12390.779, -4243.769, 12357.705, -4220.097, -7.09, -6.12, 1.2 },
		{ 12322.602, -4276.136, 12349.102, -4295.102, 12340.261, -4305.991, 12315.155, -4288.023, -7.047, -6.163, 1.2 },
		{ 12381.938, -4254.658, 12410.583, -4280.955, 12420.66, -4271.2, 12390.779, -4243.769, -6.12, -5.15, 1.2 },
		{ 12349.102, -4295.102, 12373.157, -4317.185, 12363.08, -4326.94, 12340.261, -4305.991, -6.077, -5.192, 1.2 },
		{ 12410.583, -4280.955, 12435.872, -4310.364, 12447.008, -4301.842, 12420.66, -4271.2, -5.15, -4.18, 1.2 },
		{ 12373.157, -4317.185, 12394.508, -4342.016, 12383.372, -4350.538, 12363.08, -4326.94, -5.108, -4.22, 1.2 },
		{ 12435.872, -4310.364, 12457.6, -4342.388, 12469.618, -4335.166, 12447.008, -4301.842, -4.18, -3.22, 1.2 },
		{ 12394.508, -4342.016, 12412.96, -4369.212, 12400.942, -4376.434, 12383.372, -4350.538, -4.14, -3.258, 1.2 },
		{ 12457.6, -4342.388, 12475.623, -4376.504, 12488.349, -4370.621, 12469.618, -4335.166, -3.22, -2.25, 1.2 },
		{ 12412.96, -4369.212, 12428.357, -4398.356, 12415.631, -4404.239, 12400.942, -4376.434, -3.181, -2.287, 1.2 },
		{ 12475.623, -4376.504, 12489.906, -4412.259, 12503.176, -4407.74, 12488.349, -4370.621, -2.25, -1.28, 1.2 },
		{ 12428.357, -4398.356, 12440.614, -4429.041, 12427.344, -4433.56, 12415.631, -4404.239, -2.213, -1.317, 1.2 },
		{ 12489.906, -4412.259, 12500.393, -4449.246, 12514.056, -4446.109, 12503.176, -4407.74, -1.28, -0.31, 1.2 },
		{ 12440.614, -4429.041, 12449.647, -4460.894, 12435.984, -4464.031, 12427.344, -4433.56, -1.243, -0.346, 1.2 },
		{ 12500.393, -4449.246, 12507, -4486.615, 12520.865, -4484.626, 12514.056, -4446.109, -0.31, 0.65, 1.2 },
		{ 12449.647, -4460.894, 12455.5, -4494.005, 12441.635, -4495.994, 12435.984, -4464.031, -0.275, 0.627, 1.2 },
		{ 12507, -4486.615, 12508.328, -4498.634, 12522.268, -4497.317, 12520.865, -4484.626, 0.65, 0.8, 1.2 },
		{ 12455.5, -4494.005, 12456.552, -4503.526, 12442.612, -4504.843, 12441.635, -4495.994, 0.662, 0.794, 1.2 },
		{ 12508.328, -4498.634, 12509.405, -4512.35, 12523.419, -4511.972, 12522.268, -4497.317, 0.8, 0.8, 1.2 },
		{ 12456.552, -4503.526, 12457.355, -4513.75, 12443.341, -4514.128, 12442.612, -4504.843, 0.8, 0.8, 1.2 },
		{ 11646.753, -5640.182, 11647.755, -5608.554, 11633.774, -5607.733, 11632.744, -5640.248, 0.8, 0.8, 1.2 },
		{ 11647.755, -5608.554, 11648.417, -5600.855, 11634.48, -5599.522, 11633.774, -5607.733, 0.8, 0.86, 1.2 },
		{ 11699.685, -5611.606, 11700.183, -5605.805, 11714.12, -5607.138, 11713.666, -5612.427, 0.806, 0.858, 1.2 },
		{ 11648.417, -5600.855, 11649.245, -5592.997, 11635.371, -5591.063, 11634.48, -5599.522, 0.86, 1.03, 1.2 },
		{ 11700.183, -5605.805, 11700.775, -5600.183, 11714.649, -5602.117, 11714.12, -5607.138, 0.866, 1.008, 1.2 },
		{ 11649.245, -5592.997, 11656.335, -5552.215, 11642.683, -5549.009, 11635.371, -5591.063, 1.03, 2.35, 1.2 },
		{ 11700.775, -5600.183, 11707.045, -5564.125, 11720.697, -5567.331, 11714.649, -5602.117, 1.06, 2.298, 1.2 },
		{ 11656.335, -5552.215, 11668.35, -5511.837, 11655.18, -5507.011, 11642.683, -5549.009, 2.35, 3.67, 1.2 },
		{ 11707.045, -5564.125, 11717.27, -5529.763, 11730.44, -5534.589, 11720.697, -5567.331, 2.402, 3.615, 1.2 },
		{ 11668.35, -5511.837, 11685.353, -5473.064, 11672.906, -5466.589, 11655.18, -5507.011, 3.67, 5, 1.2 },
		{ 11717.27, -5529.763, 11731.587, -5497.116, 11744.034, -5503.591, 11730.44, -5534.589, 3.725, 4.941, 1.2 },
		{ 11685.353, -5473.064, 11707.461, -5436.687, 11696.014, -5428.566, 11672.906, -5466.589, 5, 6.32, 1.2 },
		{ 11731.587, -5497.116, 11749.979, -5466.853, 11761.426, -5474.974, 11744.034, -5503.591, 5.059, 6.257, 1.2 },
		{ 11707.461, -5436.687, 11734.61, -5403.661, 11724.449, -5393.975, 11696.014, -5428.566, 6.32, 7.64, 1.2 },
		{ 11749.979, -5466.853, 11772.35, -5439.639, 11782.511, -5449.325, 11761.426, -5474.974, 6.383, 7.575, 1.2 },
		{ 11734.61, -5403.661, 11766.329, -5374.94, 11757.692, -5363.874, 11724.449, -5393.975, 7.64, 8.96, 1.2 },
		{ 11772.35, -5439.639, 11798.411, -5416.04, 11807.048, -5427.106, 11782.511, -5449.325, 7.705, 8.896, 1.2 },
		{ 11766.329, -5374.94, 11801.827, -5351.187, 11794.857, -5339.006, 11757.692, -5363.874, 8.96, 10.28, 1.2 },
		{ 11798.411, -5416.04, 11827.713, -5396.433, 11834.683, -5408.614, 11807.048, -5427.106, 9.024, 10.218, 1.2 },
		{ 11801.827, -5351.187, 11840.117, -5332.707, 11834.855, -5319.701, 11794.857, -5339.006, 10.28, 11.6, 1.2 },
		{ 11827.713, -5396.433, 11859.663, -5381.013, 11864.925, -5394.019, 11834.683, -5408.614, 10.342, 11.543, 1.2 },
		{ 11840.117, -5332.707, 11880.257, -5319.435, 11876.675, -5305.874, 11834.855, -5319.701, 11.6, 12.93, 1.2 },
		{ 11859.663, -5381.013, 11893.563, -5369.805, 11897.145, -5383.366, 11864.925, -5394.019, 11.658, 12.876, 1.2 },
		{ 11880.257, -5319.435, 11921.531, -5311.189, 11919.582, -5297.302, 11876.675, -5305.874, 12.93, 14.25, 1.2 },
		{ 11893.563, -5369.805, 11928.769, -5362.771, 11930.718, -5376.658, 11897.145, -5383.366, 12.984, 14.199, 1.2 },
		{ 11921.531, -5311.189, 11962.786, -5307.814, 11962.121, -5293.822, 11919.582, -5297.302, 14.25, 15.57, 1.2 },
		{ 11928.769, -5362.771, 11965.254, -5359.786, 11965.919, -5373.778, 11930.718, -5376.658, 14.301, 15.54, 1.2 },
		{ 11962.786, -5307.814, 11970.675, -5307.709, 11970.613, -5293.709, 11962.121, -5293.822, 15.57, 15.74, 2.4 },
		{ 11965.254, -5359.786, 11970.905, -5359.711, 11970.967, -5373.711, 11965.919, -5373.778, 15.592, 15.734, 2.4 },
		{ 11970.675, -5307.709, 11978.614, -5307.744, 11979.177, -5293.747, 11970.613, -5293.709, 15.74, 15.8, 2.4 },
		{ 11970.905, -5359.711, 11976.526, -5359.736, 11975.963, -5373.733, 11970.967, -5373.711, 15.742, 15.792, 2.4 },
		{ 11978.614, -5307.744, 12077.451, -5315.258, 12077.613, -5301.23, 11979.177, -5293.747, 15.8, 15.8, 2.4 },
		{ 11976.526, -5359.736, 12076.849, -5367.362, 12076.687, -5381.39, 11975.963, -5373.733, 15.8, 15.8, 2.4 },
		{ 12077.451, -5315.258, 12084.715, -5314.874, 12083.689, -5300.909, 12077.613, -5301.23, 15.781, 15.696, 2.4 },
		{ 12076.849, -5367.362, 12088.525, -5366.746, 12089.551, -5380.711, 12076.687, -5381.39, 15.8, 15.69, 2.4 },
		{ 12084.715, -5314.874, 12092.406, -5314.15, 12090.433, -5300.274, 12083.689, -5300.909, 15.671, 15.394, 2.4 },
		{ 12088.525, -5366.746, 12099.734, -5365.69, 12101.707, -5379.566, 12089.551, -5380.711, 15.69, 15.35, 2.4 },
		{ 12092.406, -5314.15, 12127.479, -5307.456, 12123.796, -5293.907, 12090.433, -5300.274, 15.291, 13.595, 1.2 },
		{ 12099.734, -5365.69, 12141.161, -5357.784, 12144.844, -5371.333, 12101.707, -5379.566, 15.35, 13.5, 1.2 },
		{ 12127.479, -5307.456, 12160.459, -5295.705, 12154.783, -5282.865, 12123.796, -5293.907, 13.405, 11.742, 1.2 },
		{ 12141.161, -5357.784, 12181.541, -5343.395, 12187.217, -5356.235, 12144.844, -5371.333, 13.5, 11.65, 1.2 },
		{ 12160.459, -5295.705, 12191.479, -5279.152, 12184.01, -5267.269, 12154.783, -5282.865, 11.558, 9.888, 1.2 },
		{ 12181.541, -5343.395, 12219.221, -5323.288, 12226.69, -5335.171, 12187.217, -5356.235, 11.65, 9.8, 1.2 },
		{ 12191.479, -5279.152, 12219.964, -5258.291, 12210.914, -5247.566, 12184.01, -5267.269, 9.712, 8.035, 1.2 },
		{ 12219.221, -5323.288, 12253.576, -5298.129, 12262.626, -5308.854, 12226.69, -5335.171, 9.8, 7.95, 1.2 },
		{ 12219.964, -5258.291, 12245.413, -5233.634, 12235.006, -5224.223, 12210.914, -5247.566, 7.865, 6.182, 1.2 },
		{ 12253.576, -5298.129, 12284.067, -5268.586, 12294.474, -5277.997, 12262.626, -5308.854, 7.95, 6.1, 1.2 },
		{ 12245.413, -5233.634, 12267.884, -5205.219, 12256.568, -5196.959, 12235.006, -5224.223, 6.018, 4.298, 1.2 },
		{ 12284.067, -5268.586, 12309.916, -5235.901, 12321.232, -5244.161, 12294.474, -5277.997, 6.1, 4.25, 1.2 },
		{ 12267.884, -5205.219, 12271.001, -5200.584, 12259.262, -5192.951, 12256.568, -5196.959, 4.211, 3.995, 1.2 },
		{ 12309.916, -5235.901, 12314.599, -5228.936, 12326.338, -5236.569, 12321.232, -5244.161, 4.25, 3.98, 1.2 },
		{ 12271.001, -5200.584, 12276.279, -5192.187, 12263.948, -5185.497, 12259.262, -5192.951, 3.974, 3.825, 1.2 },
		{ 12314.599, -5228.936, 12322.081, -5217.033, 12334.412, -5223.723, 12326.338, -5236.569, 3.98, 3.8, 1.2 },
		{ 12336.602, -5185.615, 12351.113, -5154.199, 12364.199, -5159.254, 12349.311, -5191.487, 3.8, 3.8, 1.2 },
		{ 12302.507, -5135.421, 12305.488, -5125.939, 12292.069, -5121.944, 12289.421, -5130.366, 3.775, 3.626, 1.2 },
		{ 12351.113, -5154.199, 12355.332, -5140.781, 12368.751, -5144.776, 12364.199, -5159.254, 3.8, 3.62, 1.2 },
		{ 12305.488, -5125.939, 12306.997, -5120.574, 12293.373, -5117.308, 12292.069, -5121.944, 3.605, 3.389, 1.2 },
		{ 12355.332, -5140.781, 12357.603, -5132.706, 12371.227, -5135.972, 12368.751, -5144.776, 3.62, 3.35, 1.2 },
		{ 12306.997, -5120.574, 12314.065, -5085.051, 12300.153, -5083.226, 12293.373, -5117.308, 3.302, 1.582, 1.2 },
		{ 12357.603, -5132.706, 12365.735, -5091.829, 12379.647, -5093.654, 12371.227, -5135.972, 3.35, 1.5, 1.2 },
		{ 12314.065, -5085.051, 12316.349, -5049.687, 12302.316, -5049.745, 12300.153, -5083.226, 1.418, -0.265, 1.2 },
		{ 12365.735, -5091.829, 12368.471, -5049.473, 12382.504, -5049.415, 12379.647, -5093.654, 1.5, -0.35, 1.2 },
		{ 12316.349, -5049.687, 12313.784, -5014.481, 12299.893, -5016.495, 12302.316, -5049.745, -0.435, -2.112, 1.2 },
		{ 12368.471, -5049.473, 12365.376, -5006.999, 12379.267, -5004.985, 12382.504, -5049.415, -0.35, -2.2, 1.2 },
		{ 12313.784, -5014.481, 12306.271, -4980.122, 12292.815, -4984.123, 12299.893, -5016.495, -2.288, -3.959, 1.2 },
		{ 12365.376, -5006.999, 12356.249, -4965.258, 12369.705, -4961.257, 12379.267, -5004.985, -2.2, -4.05, 1.2 },
		{ 12306.271, -4980.122, 12293.842, -4947.387, 12281.136, -4953.362, 12292.815, -4984.123, -4.141, -5.805, 1.2 },
		{ 12356.249, -4965.258, 12341.038, -4925.193, 12353.744, -4919.218, 12369.705, -4961.257, -4.05, -5.9, 1.2 },
		{ 12293.842, -4947.387, 12276.221, -4916.344, 12264.376, -4923.836, 12281.136, -4953.362, -5.995, -7.691, 1.2 },
		{ 12341.038, -4925.193, 12320.219, -4888.516, 12332.064, -4881.024, 12353.744, -4919.218, -5.9, -7.75, 1.2 },
		{ 12276.221, -4916.344, 12271.788, -4910.023, 12260.49, -4918.296, 12264.376, -4923.836, -7.794, -8.071, 1.2 },
		{ 12320.219, -4888.516, 12313.752, -4879.297, 12325.05, -4871.024, 12332.064, -4881.024, -7.75, -8.09, 1.2 },
		{ 12271.788, -4910.023, 12267.452, -4904.347, 12256.92, -4913.623, 12260.49, -4918.296, -8.096, -8.179, 1.2 },
		{ 12313.752, -4879.297, 12306.568, -4869.893, 12317.1, -4860.617, 12325.05, -4871.024, -8.09, -8.2, 1.2 },
		{ 12267.452, -4904.347, 12197.334, -4835.127, 12187.316, -4844.91, 12256.92, -4913.623, -8.2, -8.2, 1.2 },
		{ 12306.568, -4869.893, 12234.546, -4798.793, 12244.564, -4789.01, 12317.1, -4860.617, -8.2, -8.2, 1.2 },
		{ 12197.334, -4835.127, 12191.924, -4829.379, 12181.663, -4838.904, 12187.316, -4844.91, -8.2, -8.13, 1.2 },
		{ 12234.546, -4798.793, 12230.036, -4794.001, 12240.297, -4784.476, 12244.564, -4789.01, -8.195, -8.132, 1.2 },
		{ 12191.924, -4829.379, 12186.508, -4823.464, 12175.959, -4832.674, 12181.663, -4838.904, -8.13, -7.94, 1.2 },
		{ 12230.036, -4794.001, 12225.692, -4789.256, 12236.241, -4780.046, 12240.297, -4784.476, -8.125, -7.956, 1.2 },
		{ 12186.508, -4823.464, 12160.459, -4792.161, 12149.34, -4800.686, 12175.959, -4832.674, -7.94, -6.53, 1.2 },
		{ 12225.692, -4789.256, 12201.761, -4760.499, 12212.88, -4751.974, 12236.241, -4780.046, -7.918, -6.568, 1.2 },
		{ 12160.459, -4792.161, 12136.738, -4758.513, 12124.966, -4766.112, 12149.34, -4800.686, -6.53, -5.11, 1.2 },
		{ 12201.761, -4760.499, 12180.462, -4730.287, 12192.234, -4722.688, 12212.88, -4751.974, -6.492, -5.149, 1.2 },
		{ 12136.738, -4758.513, 12115.8, -4722.972, 12103.431, -4729.558, 12124.966, -4766.112, -5.11, -3.7, 1.2 },
		{ 12180.462, -4730.287, 12161.74, -4698.508, 12174.109, -4691.922, 12192.234, -4722.688, -5.072, -3.74, 1.2 },
		{ 12115.8, -4722.972, 12097.93, -4685.622, 12085.018, -4691.073, 12103.431, -4729.558, -3.7, -2.29, 1.2 },
		{ 12161.74, -4698.508, 12145.89, -4665.378, 12158.802, -4659.927, 12174.109, -4691.922, -3.66, -2.334, 1.2 },
		{ 12097.93, -4685.622, 12083.565, -4646.584, 12070.182, -4650.754, 12085.018, -4691.073, -2.29, -0.87, 1.2 },
		{ 12145.89, -4665.378, 12133.275, -4631.096, 12146.658, -4626.926, 12158.802, -4659.927, -2.246, -0.918, 1.2 },
		{ 12083.565, -4646.584, 12073.314, -4606.686, 12059.644, -4609.742, 12070.182, -4650.754, -0.87, 0.54, 1.2 },
		{ 12133.275, -4631.096, 12124.086, -4595.334, 12137.756, -4592.278, 12146.658, -4626.926, -0.823, 0.51, 1.2 },
		{ 12073.314, -4606.686, 12071.758, -4598.529, 12057.978, -4601.005, 12059.644, -4609.742, 0.54, 0.73, 1.2 },
		{ 12124.086, -4595.334, 12122.942, -4589.331, 12136.722, -4586.855, 12137.756, -4592.278, 0.562, 0.723, 1.2 },
		{ 12071.758, -4598.529, 12070.455, -4590.804, 12056.619, -4592.95, 12057.978, -4601.005, 0.73, 0.8, 1.2 },
		{ 12122.942, -4589.331, 12121.845, -4582.836, 12135.681, -4580.69, 12136.722, -4586.855, 0.733, 0.797, 1.2 },
		{ 12070.455, -4590.804, 12068.53, -4577.191, 12054.562, -4578.403, 12056.619, -4592.95, 0.8, 0.8, 1.2 },
		{ 12121.845, -4582.836, 12120.41, -4572.689, 12134.378, -4571.477, 12135.681, -4580.69, 0.8, 0.8, 1.2 },
		{ 11646.83, -3447.985, 11648.134, -3479.759, 11634.163, -3480.754, 11632.818, -3448.003, 0.8, 0.8, 1.2 },
		{ 11700.026, -3476.061, 11700.817, -3483.85, 11714.692, -3481.907, 11713.997, -3475.066, 0.79, 0.692, 1.2 },
		{ 11648.134, -3479.759, 11649.283, -3491.07, 11635.408, -3493.013, 11634.163, -3480.754, 0.8, 0.68, 1.2 },
		{ 11700.817, -3483.85, 11707.101, -3518.954, 11720.731, -3515.64, 11714.692, -3481.907, 0.657, -0.192, 1.2 },
		{ 11649.283, -3491.07, 11656.479, -3531.266, 11642.849, -3534.58, 11635.408, -3493.013, 0.68, -0.23, 1.2 },
		{ 11707.101, -3518.954, 11717.431, -3552.347, 11730.538, -3547.344, 11720.731, -3515.64, -0.268, -1.109, 1.2 },
		{ 11656.479, -3531.266, 11668.749, -3570.933, 11655.642, -3575.936, 11642.849, -3534.58, -0.23, -1.15, 1.2 },
		{ 11717.431, -3552.347, 11731.897, -3583.943, 11744.221, -3577.229, 11730.538, -3547.344, -1.191, -2.027, 1.2 },
		{ 11668.749, -3570.933, 11686.123, -3608.877, 11673.799, -3615.591, 11655.642, -3575.936, -1.15, -2.07, 1.2 },
		{ 11731.897, -3583.943, 11750.46, -3613.019, 11761.703, -3604.613, 11744.221, -3577.229, -2.114, -2.944, 1.2 },
		{ 11686.123, -3608.877, 11708.7, -3644.241, 11697.457, -3652.647, 11673.799, -3615.591, -2.07, -2.99, 1.2 },
		{ 11750.46, -3613.019, 11772.991, -3638.926, 11782.856, -3628.936, 11761.703, -3604.613, -3.036, -3.862, 1.2 },
		{ 11708.7, -3644.241, 11736.349, -3676.034, 11726.484, -3686.024, 11697.457, -3652.647, -2.99, -3.91, 1.2 },
		{ 11772.991, -3638.926, 11799.665, -3661.538, 11808.191, -3650.413, 11782.856, -3628.936, -3.958, -4.799, 1.2 },
		{ 11736.349, -3676.034, 11767.995, -3702.862, 11759.469, -3713.987, 11726.484, -3686.024, -3.91, -4.83, 1.2 },
		{ 11799.665, -3661.538, 11807.283, -3666.803, 11814.597, -3654.84, 11808.191, -3650.413, -4.848, -4.979, 1.2 },
		{ 11807.283, -3666.803, 11826.242, -3676.984, 11832.866, -3664.65, 11814.597, -3654.84, -5, -5, 1.2 },
		{ 11826.242, -3676.984, 11845.261, -3687.199, 11851.228, -3674.512, 11832.866, -3664.65, -5, -5, 1.2 },
		{ 11845.261, -3687.199, 11854.066, -3690.781, 11858.792, -3677.589, 11851.228, -3674.512, -5.021, -5.163, 1.2 },
		{ 11823.099, -3734.321, 11836.514, -3739.779, 11831.788, -3752.971, 11817.132, -3747.008, -5, -5.18, 1.2 },
		{ 11854.066, -3690.781, 11886.239, -3700.789, 11889.593, -3687.17, 11858.792, -3677.589, -5.209, -6.099, 1.2 },
		{ 11836.514, -3739.779, 11873.781, -3751.371, 11870.427, -3764.99, 11831.788, -3752.971, -5.18, -6.14, 1.2 },
		{ 11886.239, -3700.789, 11918.987, -3706.794, 11920.713, -3692.878, 11889.593, -3687.17, -6.181, -7.06, 1.2 },
		{ 11873.781, -3751.371, 11912.573, -3758.486, 11910.847, -3772.402, 11870.427, -3764.99, -6.14, -7.1, 1.2 },
		{ 11918.987, -3706.794, 11952.836, -3709.014, 11953.248, -3695.011, 11920.713, -3692.878, -7.14, -8.035, 1.2 },
		{ 11912.573, -3758.486, 11951.304, -3761.026, 11950.892, -3775.029, 11910.847, -3772.402, -7.1, -8.06, 1.2 },
		{ 11952.836, -3709.014, 11961.35, -3708.958, 11960.655, -3694.962, 11953.248, -3695.011, -8.072, -8.185, 1.2 },
		{ 11951.304, -3761.026, 11963.93, -3760.942, 11964.625, -3774.938, 11950.892, -3775.029, -8.06, -8.2, 1.2 },
		{ 11961.35, -3708.958, 12061.282, -3699.681, 12060.858, -3685.661, 11960.655, -3694.962, -8.2, -8.2, 1.2 },
		{ 11963.93, -3760.942, 12062.858, -3751.759, 12063.282, -3765.779, 11964.625, -3774.938, -8.2, -8.2, 1.2 },
		{ 12061.282, -3699.681, 12072.782, -3700.05, 12073.516, -3686.067, 12060.858, -3685.661, -8.2, -8.09, 1.2 },
		{ 12062.858, -3751.759, 12070.058, -3751.99, 12069.324, -3765.973, 12063.282, -3765.779, -8.181, -8.096, 1.2 },
		{ 12072.782, -3700.05, 12083.872, -3700.859, 12085.553, -3686.944, 12073.516, -3686.067, -8.09, -7.76, 1.2 },
		{ 12070.058, -3751.99, 12077.628, -3752.541, 12075.947, -3766.456, 12069.324, -3765.973, -8.071, -7.804, 1.2 },
		{ 12083.872, -3700.859, 12126.129, -3708.012, 12129.537, -3694.389, 12085.553, -3686.944, -7.76, -5.91, 1.2 },
		{ 12077.628, -3752.541, 12113.471, -3758.608, 12110.063, -3772.231, 12075.947, -3766.456, -7.702, -6.004, 1.2 },
		{ 12126.129, -3708.012, 12167.456, -3721.827, 12172.887, -3708.881, 12129.537, -3694.389, -5.91, -4.05, 1.2 },
		{ 12113.471, -3758.608, 12147.284, -3769.913, 12141.853, -3782.859, 12110.063, -3772.231, -5.815, -4.141, 1.2 },
		{ 12167.456, -3721.827, 12206.134, -3741.561, 12213.395, -3729.549, 12172.887, -3708.881, -4.05, -2.2, 1.2 },
		{ 12147.284, -3769.913, 12179.166, -3786.179, 12171.905, -3798.191, 12141.853, -3782.859, -3.959, -2.287, 1.2 },
		{ 12206.134, -3741.561, 12241.477, -3766.558, 12250.349, -3755.685, 12213.395, -3729.549, -2.2, -0.35, 1.2 },
		{ 12179.166, -3786.179, 12208.523, -3806.942, 12199.651, -3817.815, 12171.905, -3798.191, -2.113, -0.434, 1.2 },
		{ 12241.477, -3766.558, 12272.956, -3796.076, 12283.217, -3786.506, 12250.349, -3755.685, -0.35, 1.51, 1.2 },
		{ 12208.523, -3806.942, 12234.844, -3831.624, 12224.583, -3841.194, 12199.651, -3817.815, -0.266, 1.428, 1.2 },
		{ 12272.956, -3796.076, 12299.693, -3828.894, 12310.879, -3820.458, 12283.217, -3786.506, 1.51, 3.36, 1.2 },
		{ 12234.844, -3831.624, 12258.147, -3860.226, 12246.961, -3868.662, 12224.583, -3841.194, 1.591, 3.314, 1.2 },
		{ 12299.693, -3828.894, 12304.336, -3835.555, 12315.953, -3827.739, 12310.879, -3820.458, 3.36, 3.62, 1.2 },
		{ 12258.147, -3860.226, 12261.184, -3864.585, 12249.567, -3872.401, 12246.961, -3868.662, 3.398, 3.603, 1.2 },
		{ 12304.336, -3835.555, 12311.991, -3847.349, 12324.215, -3840.467, 12315.953, -3827.739, 3.62, 3.8, 1.2 },
		{ 12261.184, -3864.585, 12266.589, -3872.911, 12254.365, -3879.793, 12249.567, -3872.401, 3.626, 3.775, 1.2 },
		{ 12311.991, -3847.349, 12327.025, -3878.489, 12339.634, -3872.404, 12324.215, -3840.467, 3.8, 3.8, 1.2 },
		{ 12293.788, -3929.265, 12296.945, -3938.696, 12283.6, -3942.932, 12280.793, -3934.551, 3.825, 3.974, 1.2 },
		{ 12296.945, -3938.696, 12298.473, -3943.786, 12284.911, -3947.3, 12283.6, -3942.932, 3.996, 4.202, 1.2 },
		{ 12298.473, -3943.786, 12306.359, -3979.82, 12292.483, -3981.898, 12284.911, -3947.3, 4.286, 6.009, 1.2 },
		{ 12357.901, -3972.1, 12361.43, -4015.103, 12375.462, -4014.922, 12371.777, -3970.022, 6.09, 7.95, 1.2 },
		{ 12306.359, -3979.82, 12309.31, -4015.777, 12295.278, -4015.958, 12292.483, -3981.898, 6.172, 7.866, 1.2 },
		{ 12361.43, -4015.103, 12359.004, -4058.325, 12372.926, -4060.116, 12375.462, -4014.922, 7.95, 9.8, 1.2 },
		{ 12309.31, -4015.777, 12307.296, -4051.675, 12293.374, -4049.884, 12295.278, -4015.958, 8.034, 9.713, 1.2 },
		{ 12359.004, -4058.325, 12350.388, -4100.882, 12363.902, -4104.685, 12372.926, -4060.116, 9.8, 11.65, 1.2 },
		{ 12307.296, -4051.675, 12300.192, -4086.758, 12286.678, -4082.955, 12293.374, -4049.884, 9.887, 11.559, 1.2 },
		{ 12350.388, -4100.882, 12335.493, -4141.837, 12348.278, -4147.646, 12363.902, -4104.685, 11.65, 13.51, 1.2 },
		{ 12300.192, -4086.758, 12288.007, -4120.263, 12275.222, -4114.454, 12286.678, -4082.955, 11.741, 13.415, 1.2 },
		{ 12335.493, -4141.837, 12314.794, -4179.362, 12326.733, -4186.703, 12348.278, -4147.646, 13.51, 15.36, 1.2 },
		{ 12288.007, -4120.263, 12270.446, -4152.098, 12258.507, -4144.757, 12275.222, -4114.454, 13.604, 15.303, 1.2 },
		{ 12314.794, -4179.362, 12308.53, -4188.549, 12319.935, -4196.674, 12326.733, -4186.703, 15.36, 15.69, 2.4 },
		{ 12270.446, -4152.098, 12266.17, -4158.371, 12254.765, -4150.246, 12258.507, -4144.757, 15.403, 15.671, 2.4 },
		{ 12308.53, -4188.549, 12301.56, -4197.918, 12312.216, -4207.049, 12319.935, -4196.674, 15.69, 15.8, 2.4 },
		{ 12266.17, -4158.371, 12261.98, -4164.002, 12251.324, -4154.871, 12254.765, -4150.246, 15.696, 15.779, 2.4 },
		{ 12301.56, -4197.918, 12230.627, -4270.005, 12240.808, -4279.62, 12312.216, -4207.049, 15.8, 15.8, 2.4 },
		{ 12261.98, -4164.002, 12192.813, -4234.295, 12182.632, -4224.68, 12251.324, -4154.871, 15.8, 15.8, 2.4 },
		{ 12230.627, -4270.005, 12223.362, -4278.022, 12233.847, -4287.301, 12240.808, -4279.62, 15.792, 15.634, 2.4 },
		{ 12192.813, -4234.295, 12184.418, -4243.558, 12173.933, -4234.279, 12182.632, -4224.68, 15.8, 15.63, 2.4 },
		{ 12223.362, -4278.022, 12216.374, -4286.109, 12227.204, -4294.988, 12233.847, -4287.301, 15.617, 15.149, 2.4 },
		{ 12184.418, -4243.558, 12176.146, -4253.131, 12165.316, -4244.252, 12173.933, -4234.279, 15.63, 15.12, 2.4 },
		{ 12216.374, -4286.109, 12193.51, -4315.524, 12204.903, -4323.678, 12227.204, -4294.988, 15.081, 12.91, 1.2 },
		{ 12176.146, -4253.131, 12151.19, -4285.236, 12139.797, -4277.082, 12165.316, -4244.252, 15.12, 12.85, 1.2 },
		{ 12193.51, -4315.524, 12173.265, -4346.316, 12185.281, -4353.524, 12204.903, -4323.678, 12.79, 10.633, 1.2 },
		{ 12151.19, -4285.236, 12128.635, -4319.544, 12116.619, -4312.336, 12139.797, -4277.082, 12.85, 10.57, 1.2 },
		{ 12173.265, -4346.316, 12155.685, -4378.572, 12168.271, -4384.733, 12185.281, -4353.524, 10.507, 8.366, 1.2 },
		{ 12128.635, -4319.544, 12108.935, -4355.688, 12096.349, -4349.527, 12116.619, -4312.336, 10.57, 8.3, 1.2 },
		{ 12155.685, -4378.572, 12141.053, -4412.108, 12154.15, -4417.099, 12168.271, -4384.733, 8.234, 6.102, 1.2 },
		{ 12108.935, -4355.688, 12092.407, -4393.572, 12079.31, -4388.581, 12096.349, -4349.527, 8.3, 6.03, 1.2 },
		{ 12141.053, -4412.108, 12129.722, -4446.68, 12143.25, -4450.358, 12154.15, -4417.099, 5.958, 3.828, 1.2 },
		{ 12092.407, -4393.572, 12079.478, -4433.02, 12065.95, -4429.342, 12079.31, -4388.581, 6.03, 3.75, 1.2 },
		{ 12129.722, -4446.68, 12121.922, -4482.536, 12135.707, -4485.028, 12143.25, -4450.358, 3.672, 1.534, 1.2 },
		{ 12079.478, -4433.02, 12070.718, -4473.284, 12056.933, -4470.792, 12065.95, -4429.342, 3.75, 1.48, 1.2 },
		{ 12121.922, -4482.536, 12120.444, -4492.774, 12134.333, -4494.547, 12135.707, -4485.028, 1.44, 0.989, 1.2 },
		{ 12070.718, -4473.284, 12068.856, -4486.186, 12054.967, -4484.413, 12056.933, -4470.792, 1.48, 0.97, 1.2 },
		{ 12120.444, -4492.774, 12119.251, -4503.512, 12133.192, -4504.816, 12134.333, -4494.547, 0.964, 0.807, 1.2 },
		{ 12068.856, -4486.186, 12067.469, -4498.668, 12053.528, -4497.364, 12054.967, -4484.413, 0.97, 0.8, 1.2 },
		{ 12119.251, -4503.512, 12118.482, -4513.623, 12132.5, -4513.926, 12133.192, -4504.816, 0.8, 0.8, 1.2 },
		{ 12067.469, -4498.668, 12066.418, -4512.497, 12052.4, -4512.194, 12053.528, -4497.364, 0.8, 0.8, 1.2 },
		{ 11903.46, -4518, 11708, -4518, 11708, -4504, 11903.46, -4504, 0.8, 0.8, 1.2 },
		{ 12632.62, -4570, 12748, -4570, 12748, -4584, 12632.62, -4584, 0.8, 0.8, 1.2 },
		{ 12072.991, -5043.98, 12097.741, -5055.42, 12102.775, -5044.527, 12078.025, -5033.087, 3.8, 3.8, 1.2 },
		{ 12057.889, -5076.66, 12082.639, -5088.1, 12077.605, -5098.993, 12052.855, -5087.553, 3.8, 3.8, 1.2 },
		{ 12097.741, -5055.42, 12122.5, -5066.86, 12127.533, -5055.966, 12102.775, -5044.527, 3.8, 3.8, 1.2 },
		{ 12082.639, -5088.1, 12107.4, -5099.54, 12102.367, -5110.434, 12077.605, -5098.993, 3.8, 3.8, 1.2 },
		{ 12122.5, -5066.86, 12147.261, -5078.3, 12152.295, -5067.407, 12127.533, -5055.966, 3.8, 3.8, 1.2 },
		{ 12107.4, -5099.54, 12132.159, -5110.98, 12127.125, -5121.873, 12102.367, -5110.434, 3.8, 3.8, 1.2 },
		{ 12147.261, -5078.3, 12172.012, -5089.741, 12177.047, -5078.848, 12152.295, -5067.407, 3.8, 3.8, 1.2 },
		{ 12132.159, -5110.98, 12156.908, -5122.419, 12151.873, -5133.312, 12127.125, -5121.873, 3.8, 3.8, 1.2 },
		{ 12255.939, -5168.17, 12231.18, -5156.73, 12226.147, -5167.624, 12250.905, -5179.063, 3.8, 3.8, 1.2 },
		{ 12271.041, -5135.49, 12246.28, -5124.05, 12251.313, -5113.156, 12276.075, -5124.597, 3.8, 3.8, 1.2 },
		{ 12231.18, -5156.73, 12206.419, -5145.29, 12201.385, -5156.183, 12226.147, -5167.624, 3.8, 3.8, 1.2 },
		{ 12246.28, -5124.05, 12221.521, -5112.61, 12226.555, -5101.717, 12251.313, -5113.156, 3.8, 3.8, 1.2 },
		{ 12206.419, -5145.29, 12181.672, -5133.851, 12176.64, -5144.745, 12201.385, -5156.183, 3.8, 3.8, 1.2 },
		{ 12221.521, -5112.61, 12196.768, -5101.169, 12201.8, -5090.275, 12226.555, -5101.717, 3.8, 3.8, 1.2 },
		{ 12181.672, -5133.851, 12156.916, -5122.423, 12151.886, -5133.318, 12176.64, -5144.745, 3.8, 3.8, 1.2 },
		{ 12196.768, -5101.169, 12172.004, -5089.737, 12177.034, -5078.842, 12201.8, -5090.275, 3.8, 3.8, 1.2 },
		{ 12047.857, -3993.229, 12072.657, -3981.259, 12067.442, -3970.451, 12042.642, -3982.421, 3.8, 3.8, 1.2 },
		{ 12063.503, -4025.651, 12088.303, -4013.681, 12093.518, -4024.489, 12068.718, -4036.459, 3.8, 3.8, 1.2 },
		{ 12072.657, -3981.259, 12097.446, -3969.299, 12092.23, -3958.492, 12067.442, -3970.451, 3.8, 3.8, 1.2 },
		{ 12088.303, -4013.681, 12113.094, -4001.721, 12118.31, -4012.528, 12093.518, -4024.489, 3.8, 3.8, 1.2 },
		{ 12097.446, -3969.299, 12122.236, -3957.329, 12117.02, -3946.522, 12092.23, -3958.492, 3.8, 3.8, 1.2 },
		{ 12113.094, -4001.721, 12137.884, -3989.751, 12143.1, -4000.558, 12118.31, -4012.528, 3.8, 3.8, 1.2 },
		{ 12122.236, -3957.329, 12147.029, -3945.368, 12141.814, -3934.56, 12117.02, -3946.522, 3.8, 3.8, 1.2 },
		{ 12137.884, -3989.751, 12162.671, -3977.792, 12167.886, -3988.6, 12143.1, -4000.558, 3.8, 3.8, 1.2 },
		{ 12261.84, -3929.932, 12237.054, -3941.891, 12242.27, -3952.698, 12267.054, -3940.741, 3.8, 3.8, 1.2 },
		{ 12246.2, -3897.508, 12221.406, -3909.469, 12216.19, -3898.662, 12240.986, -3886.699, 3.8, 3.8, 1.2 },
		{ 12237.054, -3941.891, 12212.264, -3953.861, 12217.48, -3964.668, 12242.27, -3952.698, 3.8, 3.8, 1.2 },
		{ 12221.406, -3909.469, 12196.616, -3921.439, 12191.4, -3910.632, 12216.19, -3898.662, 3.8, 3.8, 1.2 },
		{ 12212.264, -3953.861, 12187.473, -3965.821, 12192.688, -3976.629, 12217.48, -3964.668, 3.8, 3.8, 1.2 },
		{ 12196.616, -3921.439, 12171.827, -3933.399, 12166.612, -3922.591, 12191.4, -3910.632, 3.8, 3.8, 1.2 },
		{ 12187.473, -3965.821, 12162.674, -3977.791, 12167.89, -3988.598, 12192.688, -3976.629, 3.8, 3.8, 1.2 },
		{ 12171.827, -3933.399, 12147.026, -3945.369, 12141.81, -3934.562, 12166.612, -3922.591, 3.8, 3.8, 1.2 },
		{ 11904.236, -4594.993, 11900.71, -4617.771, 11908.643, -4618.818, 11912.099, -4596.489, 0.873, 1.028, 1.2 },
		{ 11880.644, -4590.507, 11876.91, -4614.629, 11868.977, -4613.582, 11872.781, -4589.011, 0.87, 1.03, 1.2 },
		{ 11900.71, -4617.771, 11898.188, -4640.839, 11906.16, -4641.532, 11908.643, -4618.818, 1.032, 1.188, 1.2 },
		{ 11876.91, -4614.629, 11874.272, -4638.761, 11866.3, -4638.068, 11868.977, -4613.582, 1.03, 1.19, 1.2 },
		{ 11898.188, -4640.839, 11896.692, -4663.988, 11904.687, -4664.327, 11906.16, -4641.532, 1.192, 1.338, 1.2 },
		{ 11874.272, -4638.761, 11872.708, -4662.972, 11864.713, -4662.633, 11866.3, -4638.068, 1.19, 1.34, 1.2 },
		{ 11896.692, -4663.988, 11896.223, -4687.187, 11904.225, -4687.172, 11904.687, -4664.327, 1.342, 1.498, 1.2 },
		{ 11872.708, -4662.972, 11872.217, -4687.233, 11864.215, -4687.248, 11864.713, -4662.633, 1.34, 1.5, 1.2 },
		{ 11896.223, -4687.187, 11896.78, -4710.374, 11904.773, -4710.003, 11904.225, -4687.172, 1.502, 1.658, 1.2 },
		{ 11872.217, -4687.233, 11872.8, -4711.486, 11864.807, -4711.857, 11864.215, -4687.248, 1.5, 1.66, 1.2 },
		{ 11896.78, -4710.374, 11898.373, -4733.52, 11906.342, -4732.793, 11904.773, -4710.003, 1.662, 1.818, 1.2 },
		{ 11872.8, -4711.486, 11874.467, -4735.7, 11866.498, -4736.427, 11864.807, -4711.857, 1.66, 1.82, 1.2 },
		{ 11898.373, -4733.52, 11900.993, -4756.571, 11908.922, -4755.492, 11906.342, -4732.793, 1.822, 1.978, 1.2 },
		{ 11874.467, -4735.7, 11877.207, -4759.809, 11869.278, -4760.888, 11866.498, -4736.427, 1.82, 1.98, 1.2 },
		{ 11900.993, -4756.571, 11904.63, -4779.485, 11912.503, -4778.054, 11908.922, -4755.492, 1.982, 2.138, 1.2 },
		{ 11877.207, -4759.809, 11881.01, -4783.775, 11873.137, -4785.206, 11869.278, -4760.888, 1.98, 2.14, 1.2 },
		{ 11904.63, -4779.485, 11906.956, -4790.842, 11914.793, -4789.237, 11912.503, -4778.054, 2.142, 2.22, 1.2 },
		{ 11881.01, -4783.775, 11883.444, -4795.658, 11875.607, -4797.263, 11873.137, -4785.206, 2.14, 2.22, 1.2 },
		{ 11975.213, -5005.415, 11961.388, -4985.294, 11954.693, -4989.677, 11968.774, -5010.171, 3.73, 3.57, 1.2 },
		{ 11961.388, -4985.294, 11948.554, -4964.699, 11941.67, -4968.779, 11954.693, -4989.677, 3.57, 3.41, 1.2 },
		{ 11981.472, -4972.146, 11969.206, -4952.461, 11976.09, -4948.381, 11988.167, -4967.763, 3.568, 3.412, 1.2 },
		{ 11948.554, -4964.699, 11936.652, -4943.553, 11929.593, -4947.322, 11941.67, -4968.779, 3.41, 3.26, 1.2 },
		{ 11969.206, -4952.461, 11957.828, -4932.247, 11964.887, -4928.478, 11976.09, -4948.381, 3.408, 3.262, 1.2 },
		{ 11936.652, -4943.553, 11925.701, -4921.898, 11918.482, -4925.35, 11929.593, -4947.322, 3.26, 3.1, 1.2 },
		{ 11957.828, -4932.247, 11947.359, -4911.542, 11954.578, -4908.09, 11964.887, -4928.478, 3.258, 3.102, 1.2 },
		{ 11925.701, -4921.898, 11915.723, -4899.784, 11908.358, -4902.913, 11918.482, -4925.35, 3.1, 2.94, 1.2 },
		{ 11947.359, -4911.542, 11937.817, -4890.396, 11945.182, -4887.267, 11954.578, -4908.09, 3.098, 2.942, 1.2 },
		{ 11915.723, -4899.784, 11906.725, -4877.238, 11899.229, -4880.037, 11908.358, -4902.913, 2.94, 2.78, 1.2 },
		{ 11937.817, -4890.396, 11929.215, -4868.842, 11936.711, -4866.043, 11945.182, -4887.267, 2.938, 2.782, 1.2 },
		{ 11906.725, -4877.238, 11898.749, -4854.323, 11891.136, -4856.785, 11899.229, -4880.037, 2.78, 2.62, 1.2 },
		{ 11929.215, -4868.842, 11921.591, -4846.937, 11929.204, -4844.475, 11936.711, -4866.043, 2.778, 2.622, 1.2 },
		{ 11898.749, -4854.323, 11891.797, -4831.075, 11884.082, -4833.198, 11891.136, -4856.785, 2.62, 2.46, 1.2 },
		{ 11921.591, -4846.937, 11914.943, -4824.705, 11922.658, -4822.582, 11929.204, -4844.475, 2.618, 2.462, 1.2 },
		{ 11891.797, -4831.075, 11885.877, -4807.548, 11878.076, -4809.327, 11884.082, -4833.198, 2.46, 2.3, 1.2 },
		{ 11914.943, -4824.705, 11909.283, -4802.212, 11917.084, -4800.433, 11922.658, -4822.582, 2.458, 2.302, 1.2 },
		{ 11885.877, -4807.548, 11883.444, -4795.656, 11875.606, -4797.26, 11878.076, -4809.327, 2.3, 2.22, 1.2 },
		{ 11909.283, -4802.212, 11906.956, -4790.844, 11914.794, -4789.24, 11917.084, -4800.433, 2.298, 2.22, 1.2 },
		{ 12631.669, -4492.997, 12635.109, -4470.527, 12627.176, -4469.485, 12623.802, -4491.522, 0.842, 0.939, 1.2 },
		{ 12655.271, -4497.423, 12658.911, -4473.653, 12666.844, -4474.695, 12663.138, -4498.898, 0.84, 0.94, 1.2 },
		{ 12635.109, -4470.527, 12637.604, -4447.785, 12629.633, -4447.082, 12627.176, -4469.485, 0.941, 1.039, 1.2 },
		{ 12658.911, -4473.653, 12661.516, -4449.895, 12669.487, -4450.598, 12666.844, -4474.695, 0.94, 1.04, 1.2 },
		{ 12637.604, -4447.785, 12639.13, -4424.963, 12631.136, -4424.599, 12629.633, -4447.082, 1.041, 1.129, 1.2 },
		{ 12661.516, -4449.895, 12663.11, -4426.057, 12671.104, -4426.421, 12669.487, -4450.598, 1.04, 1.13, 1.2 },
		{ 12639.13, -4424.963, 12639.687, -4402.097, 12631.685, -4402.074, 12631.136, -4424.599, 1.131, 1.229, 1.2 },
		{ 12663.11, -4426.057, 12663.693, -4402.163, 12671.695, -4402.186, 12671.104, -4426.421, 1.13, 1.23, 1.2 },
		{ 12639.687, -4402.097, 12639.257, -4379.217, 12631.261, -4379.536, 12631.685, -4402.074, 1.231, 1.329, 1.2 },
		{ 12663.693, -4402.163, 12663.243, -4378.263, 12671.239, -4377.944, 12671.695, -4402.186, 1.23, 1.33, 1.2 },
		{ 12639.257, -4379.217, 12637.868, -4356.388, 12629.893, -4357.047, 12631.261, -4379.536, 1.331, 1.419, 1.2 },
		{ 12663.243, -4378.263, 12661.792, -4354.412, 12669.767, -4353.753, 12671.239, -4377.944, 1.33, 1.42, 1.2 },
		{ 12637.868, -4356.388, 12635.491, -4333.639, 12627.552, -4334.638, 12629.893, -4357.047, 1.421, 1.519, 1.2 },
		{ 12661.792, -4354.412, 12659.309, -4330.641, 12667.248, -4329.642, 12669.767, -4353.753, 1.42, 1.52, 1.2 },
		{ 12635.491, -4333.639, 12632.155, -4311.002, 12624.266, -4312.337, 12627.552, -4334.638, 1.521, 1.619, 1.2 },
		{ 12659.309, -4330.641, 12655.825, -4306.998, 12663.714, -4305.663, 12667.248, -4329.642, 1.52, 1.62, 1.2 },
		{ 12632.155, -4311.002, 12627.862, -4288.535, 12620.036, -4290.205, 12624.266, -4312.337, 1.621, 1.719, 1.2 },
		{ 12655.825, -4306.998, 12651.338, -4283.525, 12659.164, -4281.855, 12663.714, -4305.663, 1.62, 1.72, 1.2 },
		{ 12627.862, -4288.535, 12622.609, -4266.273, 12614.862, -4268.275, 12620.036, -4290.205, 1.721, 1.809, 1.2 },
		{ 12651.338, -4283.525, 12645.851, -4260.267, 12653.598, -4258.265, 12659.164, -4281.855, 1.72, 1.81, 1.2 },
		{ 12622.609, -4266.273, 12616.418, -4244.246, 12608.763, -4246.576, 12614.862, -4268.275, 1.811, 1.909, 1.2 },
		{ 12645.851, -4260.267, 12639.382, -4237.254, 12647.037, -4234.924, 12653.598, -4258.265, 1.81, 1.91, 1.2 },
		{ 12616.418, -4244.246, 12609.287, -4222.511, 12601.738, -4225.166, 12608.763, -4246.576, 1.911, 2.009, 1.2 },
		{ 12639.382, -4237.254, 12631.933, -4214.549, 12639.482, -4211.894, 12647.037, -4234.924, 1.91, 2.01, 1.2 },
		{ 12609.287, -4222.511, 12601.247, -4201.1, 12593.818, -4204.074, 12601.738, -4225.166, 2.011, 2.109, 1.2 },
		{ 12631.933, -4214.549, 12623.533, -4192.18, 12630.962, -4189.206, 12639.482, -4211.894, 2.01, 2.11, 1.2 },
		{ 12601.247, -4201.1, 12592.286, -4180.039, 12584.99, -4183.325, 12593.818, -4204.074, 2.111, 2.199, 1.2 },
		{ 12623.533, -4192.18, 12614.174, -4170.181, 12621.47, -4166.895, 12630.962, -4189.206, 2.11, 2.2, 1.2 },
		{ 12592.286, -4180.039, 12587.374, -4169.716, 12580.15, -4173.153, 12584.99, -4183.325, 2.201, 2.25, 1.2 },
		{ 12614.174, -4170.181, 12609.046, -4159.404, 12616.27, -4155.967, 12621.47, -4166.895, 2.2, 2.25, 1.2 },
		{ 12354.511, -3899.377, 12375.762, -3910.635, 12379.657, -3903.645, 12358.018, -3892.182, 3.76, 3.66, 1.2 },
		{ 12375.762, -3910.635, 12396.382, -3922.702, 12400.57, -3915.884, 12379.657, -3903.645, 3.66, 3.56, 1.2 },
		{ 12396.382, -3922.702, 12416.472, -3935.639, 12420.946, -3929.005, 12400.57, -3915.884, 3.56, 3.47, 1.2 },
		{ 12383.818, -3943.158, 12403.048, -3955.541, 12398.574, -3962.175, 12379.63, -3949.976, 3.559, 3.471, 1.2 },
		{ 12416.472, -3935.639, 12436, -3949.425, 12440.753, -3942.988, 12420.946, -3929.005, 3.47, 3.37, 1.2 },
		{ 12403.048, -3955.541, 12421.74, -3968.735, 12416.987, -3975.172, 12398.574, -3962.175, 3.469, 3.371, 1.2 },
		{ 12436, -3949.425, 12454.914, -3964.026, 12459.937, -3957.797, 12440.753, -3942.988, 3.37, 3.27, 1.2 },
		{ 12421.74, -3968.735, 12439.846, -3982.714, 12434.823, -3988.943, 12416.987, -3975.172, 3.369, 3.271, 1.2 },
		{ 12454.914, -3964.026, 12473.196, -3979.416, 12478.479, -3973.407, 12459.937, -3957.797, 3.27, 3.18, 1.2 },
		{ 12439.846, -3982.714, 12457.344, -3997.444, 12452.061, -4003.453, 12434.823, -3988.943, 3.269, 3.181, 1.2 },
		{ 12473.196, -3979.416, 12490.803, -3995.583, 12496.338, -3989.804, 12478.479, -3973.407, 3.18, 3.08, 1.2 },
		{ 12457.344, -3997.444, 12474.197, -4012.917, 12468.662, -4018.696, 12452.061, -4003.453, 3.179, 3.081, 1.2 },
		{ 12490.803, -3995.583, 12507.704, -4012.473, 12513.479, -4006.935, 12496.338, -3989.804, 3.08, 2.98, 1.2 },
		{ 12474.197, -4012.917, 12490.376, -4029.087, 12484.601, -4034.625, 12468.662, -4018.696, 3.079, 2.981, 1.2 },
		{ 12507.704, -4012.473, 12523.88, -4030.08, 12529.887, -4024.794, 12513.479, -4006.935, 2.98, 2.88, 1.2 },
		{ 12490.376, -4029.087, 12505.86, -4045.94, 12499.853, -4051.226, 12484.601, -4034.625, 2.979, 2.881, 1.2 },
		{ 12523.88, -4030.08, 12539.28, -4048.352, 12545.507, -4043.326, 12529.887, -4024.794, 2.88, 2.79, 1.2 },
		{ 12505.86, -4045.94, 12520.6, -4063.428, 12514.373, -4068.454, 12499.853, -4051.226, 2.879, 2.791, 1.2 },
		{ 12539.28, -4048.352, 12553.893, -4067.267, 12560.329, -4062.512, 12545.507, -4043.326, 2.79, 2.69, 1.2 },
		{ 12520.6, -4063.428, 12534.587, -4081.533, 12528.151, -4086.288, 12514.373, -4068.454, 2.789, 2.691, 1.2 },
		{ 12553.893, -4067.267, 12567.678, -4086.784, 12574.31, -4082.307, 12560.329, -4062.512, 2.69, 2.59, 1.2 },
		{ 12534.587, -4081.533, 12547.782, -4100.216, 12541.15, -4104.693, 12528.151, -4086.288, 2.689, 2.591, 1.2 },
		{ 12567.678, -4086.784, 12580.625, -4106.864, 12587.442, -4102.674, 12574.31, -4082.307, 2.59, 2.49, 1.2 },
		{ 12547.782, -4100.216, 12560.175, -4119.436, 12553.358, -4123.626, 12541.15, -4104.693, 2.589, 2.491, 1.2 },
		{ 12580.625, -4106.864, 12592.703, -4127.494, 12599.691, -4123.597, 12587.442, -4102.674, 2.49, 2.4, 1.2 },
		{ 12560.175, -4119.436, 12571.737, -4139.186, 12564.749, -4143.083, 12553.358, -4123.626, 2.489, 2.401, 1.2 },
		{ 12592.703, -4127.494, 12603.902, -4148.605, 12611.05, -4145.009, 12599.691, -4123.597, 2.4, 2.3, 1.2 },
		{ 12571.737, -4139.186, 12582.458, -4159.395, 12575.31, -4162.991, 12564.749, -4143.083, 2.399, 2.301, 1.2 },
		{ 12603.902, -4148.605, 12609.044, -4159.4, 12616.266, -4155.959, 12611.05, -4145.009, 2.3, 2.25, 1.2 },
		{ 12582.458, -4159.395, 12587.376, -4169.72, 12580.154, -4173.161, 12575.31, -4162.991, 2.299, 2.25, 1.2 },
		{ 12353.208, -5208.016, 12365.072, -5229.893, 12372.286, -5226.415, 12359.954, -5203.673, 3.65, 3.31, 1.2 },
		{ 12365.072, -5229.893, 12374.67, -5252.498, 12382.183, -5249.724, 12372.286, -5226.415, 3.31, 2.96, 1.2 },
		{ 12343.428, -5240.327, 12352.13, -5260.822, 12344.617, -5263.596, 12336.214, -5243.805, 3.301, 2.969, 1.2 },
		{ 12374.67, -5252.498, 12382.065, -5275.912, 12389.809, -5273.867, 12382.183, -5249.724, 2.96, 2.62, 1.2 },
		{ 12352.13, -5260.822, 12358.835, -5282.048, 12351.091, -5284.093, 12344.617, -5263.596, 2.952, 2.628, 1.2 },
		{ 12382.065, -5275.912, 12387.195, -5299.925, 12395.099, -5298.629, 12389.809, -5273.867, 2.62, 2.28, 1.2 },
		{ 12358.835, -5282.048, 12363.485, -5303.815, 12355.581, -5305.111, 12351.091, -5284.093, 2.612, 2.288, 1.2 },
		{ 12387.195, -5299.925, 12390.007, -5324.329, 12397.998, -5323.794, 12395.099, -5298.629, 2.28, 1.93, 1.2 },
		{ 12363.485, -5303.815, 12366.033, -5325.931, 12358.042, -5326.466, 12355.581, -5305.111, 2.271, 1.939, 1.2 },
		{ 12390.007, -5324.329, 12390.469, -5348.877, 12398.474, -5349.108, 12397.998, -5323.794, 1.93, 1.59, 1.2 },
		{ 12366.033, -5325.931, 12366.451, -5348.183, 12358.446, -5347.952, 12358.042, -5326.466, 1.922, 1.598, 1.2 },
		{ 12390.469, -5348.877, 12388.591, -5373.36, 12396.538, -5374.354, 12398.474, -5349.108, 1.59, 1.24, 1.2 },
		{ 12366.451, -5348.183, 12364.749, -5370.38, 12356.802, -5369.386, 12358.446, -5347.952, 1.581, 1.249, 1.2 },
		{ 12388.591, -5373.36, 12384.384, -5397.55, 12392.201, -5399.297, 12396.538, -5374.354, 1.24, 0.9, 1.2 },
		{ 12364.749, -5370.38, 12360.936, -5392.31, 12353.119, -5390.563, 12356.802, -5369.386, 1.232, 0.908, 1.2 },
		{ 12384.384, -5397.55, 12377.891, -5421.237, 12385.505, -5423.722, 12392.201, -5399.297, 0.9, 0.55, 1.2 },
		{ 12360.936, -5392.31, 12355.049, -5413.783, 12347.435, -5411.298, 12353.119, -5390.563, 0.891, 0.559, 1.2 },
		{ 12377.891, -5421.237, 12369.162, -5444.193, 12376.503, -5447.395, 12385.505, -5423.722, 0.55, 0.21, 1.2 },
		{ 12355.049, -5413.783, 12347.138, -5434.587, 12339.797, -5431.385, 12347.435, -5411.298, 0.542, 0.218, 1.2 },
		{ 12369.162, -5444.193, 12358.272, -5466.214, 12365.273, -5470.104, 12376.503, -5447.395, 0.21, -0.13, 1.2 },
		{ 12347.138, -5434.587, 12337.268, -5454.546, 12330.267, -5450.656, 12339.797, -5431.385, 0.202, -0.122, 1.2 },
		{ 12358.272, -5466.214, 12345.34, -5487.076, 12351.939, -5491.613, 12365.273, -5470.104, -0.13, -0.48, 1.2 },
		{ 12337.268, -5454.546, 12325.54, -5473.464, 12318.941, -5468.927, 12330.267, -5450.656, -0.139, -0.471, 1.2 },
		{ 12345.34, -5487.076, 12337.916, -5496.849, 12344.286, -5501.688, 12351.939, -5491.613, -0.48, -0.65, 1.2 },
		{ 12325.54, -5473.464, 12318.804, -5482.331, 12312.434, -5477.492, 12318.941, -5468.927, -0.488, -0.65, 1.2 },
		{ 12070.788, -5565.711, 12092.162, -5570.649, 12093.591, -5562.768, 12073.173, -5558.051, -4.937, -4.618, 1.2 },
		{ 12063.632, -5588.689, 12087.878, -5594.291, 12086.449, -5602.172, 12061.247, -5596.349, -4.95, -4.61, 1.2 },
		{ 12092.162, -5570.649, 12114.234, -5573.568, 12114.904, -5565.587, 12093.591, -5562.768, -4.601, -4.269, 1.2 },
		{ 12087.878, -5594.291, 12112.226, -5597.512, 12111.556, -5605.493, 12086.449, -5602.172, -4.61, -4.26, 1.2 },
		{ 12114.234, -5573.568, 12136.474, -5574.367, 12136.376, -5566.358, 12114.904, -5565.587, -4.252, -3.928, 1.2 },
		{ 12112.226, -5597.512, 12136.766, -5598.393, 12136.864, -5606.402, 12111.556, -5605.493, -4.26, -3.92, 1.2 },
		{ 12136.474, -5574.367, 12158.698, -5573.026, 12157.837, -5565.064, 12136.376, -5566.358, -3.912, -3.588, 1.2 },
		{ 12136.766, -5598.393, 12161.282, -5596.914, 12162.143, -5604.876, 12136.864, -5606.402, -3.92, -3.58, 1.2 },
		{ 12158.698, -5573.026, 12180.695, -5569.584, 12179.078, -5561.739, 12157.837, -5565.064, -3.571, -3.239, 1.2 },
		{ 12161.282, -5596.914, 12185.545, -5593.116, 12187.162, -5600.961, 12162.143, -5604.876, -3.58, -3.23, 1.2 },
		{ 12180.695, -5569.584, 12202.253, -5564.049, 12199.894, -5556.395, 12179.078, -5561.739, -3.222, -2.898, 1.2 },
		{ 12185.545, -5593.116, 12209.327, -5587.011, 12211.686, -5594.665, 12187.162, -5600.961, -3.23, -2.89, 1.2 },
		{ 12202.253, -5564.049, 12223.191, -5556.49, 12220.111, -5549.096, 12199.894, -5556.395, -2.881, -2.549, 1.2 },
		{ 12209.327, -5587.011, 12232.429, -5578.67, 12235.509, -5586.064, 12211.686, -5594.665, -2.89, -2.54, 1.2 },
		{ 12223.191, -5556.49, 12243.304, -5546.951, 12239.533, -5539.886, 12220.111, -5549.096, -2.532, -2.208, 1.2 },
		{ 12232.429, -5578.67, 12254.616, -5568.149, 12258.387, -5575.214, 12235.509, -5586.064, -2.54, -2.2, 1.2 },
		{ 12243.304, -5546.951, 12262.429, -5535.549, 12258.002, -5528.874, 12239.533, -5539.886, -2.191, -1.859, 1.2 },
		{ 12254.616, -5568.149, 12275.711, -5555.571, 12280.138, -5562.246, 12258.387, -5575.214, -2.2, -1.85, 1.2 },
		{ 12262.429, -5535.549, 12280.362, -5522.37, 12275.317, -5516.149, 12258.002, -5528.874, -1.842, -1.518, 1.2 },
		{ 12275.711, -5555.571, 12295.498, -5541.03, 12300.543, -5547.251, 12280.138, -5562.246, -1.85, -1.51, 1.2 },
		{ 12280.362, -5522.37, 12296.966, -5507.535, 12291.35, -5501.825, 12275.317, -5516.149, -1.502, -1.178, 1.2 },
		{ 12295.498, -5541.03, 12313.814, -5524.665, 12319.43, -5530.375, 12300.543, -5547.251, -1.51, -1.17, 1.2 },
		{ 12296.966, -5507.535, 12312.067, -5491.188, 12305.931, -5486.041, 12291.35, -5501.825, -1.161, -0.829, 1.2 },
		{ 12313.814, -5524.665, 12330.473, -5506.632, 12336.609, -5511.779, 12319.43, -5530.375, -1.17, -0.82, 1.2 },
		{ 12312.067, -5491.188, 12318.809, -5482.325, 12312.442, -5477.481, 12305.931, -5486.041, -0.812, -0.65, 1.2 },
		{ 12330.473, -5506.632, 12337.911, -5496.855, 12344.278, -5501.699, 12336.609, -5511.779, -0.82, -0.65, 1.2 },
		{ 11961.137, -4060.272, 11935.744, -4063.274, 11936.193, -4071.276, 11962.835, -4068.127, 3.62, 3.2, 1.2 },
		{ 11956.043, -4036.708, 11934.396, -4039.266, 11933.947, -4031.264, 11954.345, -4028.853, 3.6, 3.213, 1.2 },
		{ 11935.744, -4063.274, 11910.589, -4063.136, 11910.055, -4071.133, 11936.193, -4071.276, 3.2, 2.78, 1.2 },
		{ 11934.396, -4039.266, 11912.191, -4039.144, 11912.725, -4031.147, 11933.947, -4031.264, 3.187, 2.793, 1.2 },
		{ 11910.589, -4063.136, 11885.638, -4059.928, 11884.131, -4067.8, 11910.055, -4071.133, 2.78, 2.36, 1.2 },
		{ 11912.191, -4039.144, 11890.162, -4036.312, 11891.669, -4028.44, 11912.725, -4031.147, 2.767, 2.373, 1.2 },
		{ 11885.638, -4059.928, 11861.279, -4053.692, 11858.819, -4061.32, 11884.131, -4067.8, 2.36, 1.93, 1.2 },
		{ 11890.162, -4036.312, 11868.661, -4030.808, 11871.121, -4023.18, 11891.669, -4028.44, 2.347, 1.943, 1.2 },
		{ 11861.279, -4053.692, 11837.857, -4044.514, 11834.481, -4051.784, 11858.819, -4061.32, 1.93, 1.51, 1.2 },
		{ 11868.661, -4030.808, 11847.983, -4022.706, 11851.359, -4015.436, 11871.121, -4023.18, 1.917, 1.523, 1.2 },
		{ 11837.857, -4044.514, 11815.732, -4032.544, 11811.493, -4039.346, 11834.481, -4051.784, 1.51, 1.09, 1.2 },
		{ 11847.983, -4022.706, 11828.448, -4012.136, 11832.687, -4005.334, 11851.359, -4015.436, 1.497, 1.103, 1.2 },
		{ 11815.732, -4032.544, 11795.241, -4017.959, 11790.202, -4024.192, 11811.493, -4039.346, 1.09, 0.67, 1.2 },
		{ 11828.448, -4012.136, 11810.359, -3999.261, 11815.398, -3993.028, 11832.687, -4005.334, 1.077, 0.683, 1.2 },
		{ 11795.241, -4017.959, 11776.682, -4000.973, 11770.917, -4006.541, 11790.202, -4024.192, 0.67, 0.24, 1.2 },
		{ 11810.359, -3999.261, 11793.978, -3984.267, 11799.743, -3978.699, 11815.398, -3993.028, 0.657, 0.253, 1.2 },
		{ 11776.682, -4000.973, 11760.356, -3981.842, 11753.954, -3986.664, 11770.917, -4006.541, 0.24, -0.18, 1.2 },
		{ 11793.978, -3984.267, 11779.564, -3967.378, 11785.966, -3962.556, 11799.743, -3978.699, 0.227, -0.167, 1.2 },
		{ 11760.356, -3981.842, 11753.422, -3971.361, 11746.75, -3975.775, 11753.954, -3986.664, -0.18, -0.39, 1.2 },
		{ 11779.564, -3967.378, 11773.438, -3958.119, 11780.11, -3953.705, 11785.966, -3962.556, -0.193, -0.39, 1.2 },
		{ 11785.949, -3741.521, 11772.888, -3758.972, 11779.586, -3763.373, 11791.894, -3746.928, -4.8, -4.413, 1.2 },
		{ 11768.111, -3725.299, 11752.792, -3745.768, 11746.094, -3741.367, 11762.166, -3719.892, -4.82, -4.4, 1.2 },
		{ 11772.888, -3758.972, 11761.849, -3778.246, 11769.034, -3781.796, 11779.586, -3763.373, -4.387, -3.993, 1.2 },
		{ 11752.792, -3745.768, 11740.291, -3767.594, 11733.106, -3764.044, 11746.094, -3741.367, -4.4, -3.98, 1.2 },
		{ 11761.849, -3778.246, 11753.25, -3798.716, 11760.817, -3801.359, 11769.034, -3781.796, -3.967, -3.573, 1.2 },
		{ 11740.291, -3767.594, 11730.55, -3790.784, 11722.983, -3788.141, 11733.106, -3764.044, -3.98, -3.56, 1.2 },
		{ 11753.25, -3798.716, 11747.231, -3820.083, 11755.064, -3821.779, 11760.817, -3801.359, -3.547, -3.143, 1.2 },
		{ 11730.55, -3790.784, 11723.729, -3814.997, 11715.896, -3813.301, 11722.983, -3788.141, -3.56, -3.13, 1.2 },
		{ 11747.231, -3820.083, 11743.873, -3842.038, 11751.855, -3842.764, 11755.064, -3821.779, -3.117, -2.723, 1.2 },
		{ 11723.729, -3814.997, 11719.927, -3839.862, 11711.945, -3839.136, 11715.896, -3813.301, -3.13, -2.71, 1.2 },
		{ 11743.873, -3842.038, 11743.217, -3864.236, 11751.228, -3863.98, 11751.855, -3842.764, -2.697, -2.303, 1.2 },
		{ 11719.927, -3839.862, 11719.183, -3865.004, 11711.172, -3865.26, 11711.945, -3839.136, -2.71, -2.29, 1.2 },
		{ 11743.217, -3864.236, 11745.289, -3886.336, 11753.208, -3885.1, 11751.228, -3863.98, -2.277, -1.883, 1.2 },
		{ 11719.183, -3865.004, 11721.531, -3890.044, 11713.612, -3891.28, 11711.172, -3865.26, -2.29, -1.87, 1.2 },
		{ 11745.289, -3886.336, 11750.053, -3908.027, 11757.761, -3905.832, 11753.208, -3885.1, -1.857, -1.453, 1.2 },
		{ 11721.531, -3890.044, 11726.927, -3914.613, 11719.219, -3916.808, 11713.612, -3891.28, -1.87, -1.44, 1.2 },
		{ 11750.053, -3908.027, 11757.433, -3928.978, 11764.816, -3925.856, 11757.761, -3905.832, -1.427, -1.033, 1.2 },
		{ 11726.927, -3914.613, 11735.287, -3938.342, 11727.904, -3941.464, 11719.219, -3916.808, -1.44, -1.02, 1.2 },
		{ 11757.433, -3928.978, 11767.317, -3948.858, 11774.262, -3944.857, 11764.816, -3925.856, -1.007, -0.613, 1.2 },
		{ 11735.287, -3938.342, 11746.483, -3960.862, 11739.538, -3964.863, 11727.904, -3941.464, -1.02, -0.6, 1.2 },
		{ 11767.317, -3948.858, 11773.441, -3958.123, 11780.115, -3953.712, 11774.262, -3944.857, -0.587, -0.39, 1.2 },
		{ 11746.483, -3960.862, 11753.419, -3971.357, 11746.745, -3975.768, 11739.538, -3964.863, -0.6, -0.39, 1.2 },
	}
	ZH.walkP = {
		{ 1.2, 11705.814, -5639.905, 0.8, 11698.879, -5637.023, 0.8, 11698.787, -5639.938, 0.8 },
		{ 1.2, 11702.123, -5653.532, 0.8, 11737.864, -5668.386, 0.8, 11742.298, -5655.068, 0.8, 11735.32, -5652.168, 0.8 },
		{ 1.2, 11699.297, -5652.358, 0.8, 11702.123, -5653.532, 0.8, 11735.32, -5652.168, 0.8, 11705.814, -5639.905, 0.8, 11698.787, -5639.938, 0.8 },
		{ 1.2, 12034.126, -5589.038, -5.1, 12032.213, -5592.611, -5.1, 12032.615, -5592.855, -5.1 },
		{ 1.2, 12044.195, -5599.891, -5.1, 12052.541, -5584.302, -5.1, 12039.436, -5579.117, -5.1, 12034.126, -5589.038, -5.1, 12032.615, -5592.855, -5.1 },
		{ 1.2, 12063.942, -5563.002, -5.1, 12067.951, -5555.514, -5.1, 12055.242, -5549.591, -5.1, 12050.838, -5557.818, -5.1 },
		{ 1.2, 11977.781, -5058.007, 3.8, 11992.194, -5026.824, 3.8, 11991.751, -5026.267, 3.8, 11979.62, -5020.66, 3.8, 11964.68, -5052.982, 3.8 },
		{ 1.2, 12039.54, -5081.698, 3.8, 12044.688, -5070.56, 3.8, 12033.129, -5065.22, 3.8, 12027.626, -5077.128, 3.8 },
		{ 1.2, 12031.979, -5064.688, 3.8, 12026.439, -5076.673, 3.8, 12027.626, -5077.128, 3.8, 12033.129, -5065.22, 3.8 },
		{ 1.2, 11996.716, -4989.528, 3.8, 11994.55, -4988.346, 3.8, 11993.767, -4990.039, 3.8, 11994.527, -4991.145, 3.8 },
		{ 1.2, 11982.448, -5014.538, 3.8, 11979.62, -5020.66, 3.8, 11991.751, -5026.267, 3.8 },
		{ 1.2, 12003.47, -5002.419, 3.8, 12006.866, -4995.068, 3.8, 11996.716, -4989.528, 3.8, 11994.527, -4991.145, 3.8 },
		{ 1.2, 12059.789, -5037.881, 3.8, 12064.93, -5026.754, 3.8, 12053.73, -5020.642, 3.8, 12048.231, -5032.54, 3.8 },
		{ 1.2, 12053.73, -5020.642, 3.8, 12052.614, -5020.032, 3.8, 12047.08, -5032.009, 3.8, 12048.231, -5032.54, 3.8 },
		{ 1.2, 12455.901, -4572.98, 0.8, 12455.974, -4570, 0.8, 12441.969, -4570, 0.8, 12441.922, -4571.919, 0.8 },
		{ 1.2, 12521.798, -4577.981, 0.8, 12521.994, -4570, 0.8, 12507.989, -4570, 0.8, 12507.819, -4576.92, 0.8 },
		{ 1.2, 11698.997, -3450.996, 0.8, 11706.562, -3447.905, 0.8, 11698.87, -3447.915, 0.8 },
		{ 1.2, 11706.562, -3447.905, 0.8, 11742.114, -3433.378, 0.8, 11737.787, -3420.023, 0.8, 11699.338, -3435.733, 0.8, 11698.87, -3447.915, 0.8 },
		{ 1.2, 12034.301, -3999.769, 3.8, 12028.963, -3988.705, 3.8, 12017.368, -3993.385, 3.8, 12023.066, -4005.189, 3.8 },
		{ 1.2, 12015.952, -3993.957, 3.8, 12021.692, -4005.853, 3.8, 12023.066, -4005.189, 3.8, 12017.368, -3993.385, 3.8 },
		{ 1.2, 11954.617, -4018.715, 3.8, 11962.332, -4034.706, 3.8, 11975.808, -4030.417, 3.8, 11967.628, -4013.463, 3.8 },
		{ 1.2, 12044.414, -4049.42, 3.8, 12055.288, -4043.259, 3.8, 12049.946, -4032.192, 3.8, 12038.714, -4037.611, 3.8 },
		{ 1.2, 12037.337, -4038.275, 3.8, 12043.081, -4050.175, 3.8, 12044.414, -4049.42, 3.8, 12038.714, -4037.611, 3.8 },
		{ 1.2, 11972.867, -4056.539, 3.8, 11985.532, -4082.781, 3.8, 11997.739, -4075.865, 3.8, 11986.343, -4052.251, 3.8 },
		{ 1.2, 12509.405, -4512.35, 0.8, 12509.266, -4518, 0.8, 12523.271, -4518, 0.8, 12523.419, -4511.972, 0.8 },
		{ 1.2, 12443.341, -4514.128, 0.8, 12443.246, -4518, 0.8, 12457.251, -4518, 0.8, 12457.355, -4513.75, 0.8 },
		{ 1.2, 11646.91, -5644, 0.8, 11646.753, -5640.182, 0.8, 11632.744, -5640.248, 0.8, 11632.898, -5644, 0.8 },
		{ 1.2, 11712.919, -5642.858, 0.8, 11712.796, -5639.872, 0.8, 11705.814, -5639.905, 0.8 },
		{ 1.2, 11712.796, -5639.872, 0.8, 11713.666, -5612.427, 0.8, 11699.685, -5611.606, 0.8, 11698.879, -5637.023, 0.8, 11705.814, -5639.905, 0.8 },
		{ 1.2, 12269.137, -5174.27, 3.8, 12263.948, -5185.497, 3.8, 12275.158, -5191.578, 3.8, 12280.689, -5179.61, 3.8 },
		{ 1.2, 12276.279, -5192.187, 3.8, 12281.845, -5180.144, 3.8, 12280.689, -5179.61, 3.8, 12275.158, -5191.578, 3.8 },
		{ 1.2, 12334.412, -5223.723, 3.8, 12334.418, -5223.711, 3.8, 12332.972, -5221.044, 3.8, 12331.372, -5222.074, 3.8 },
		{ 1.2, 12346.05, -5198.543, 3.8, 12349.311, -5191.487, 3.8, 12336.602, -5185.615, 3.8, 12336.481, -5185.879, 3.8 },
		{ 1.2, 12325.064, -5210.579, 3.8, 12322.081, -5217.033, 3.8, 12331.372, -5222.074, 3.8, 12332.972, -5221.044, 3.8 },
		{ 1.2, 12301.321, -5134.963, 3.8, 12289.421, -5130.366, 3.8, 12284.237, -5141.59, 3.8, 12295.791, -5146.93, 3.8 },
		{ 1.2, 12296.945, -5147.464, 3.8, 12302.507, -5135.421, 3.8, 12301.321, -5134.963, 3.8, 12295.791, -5146.93, 3.8 },
		{ 1.2, 12068.53, -4577.191, 0.8, 12068.295, -4570, 0.8, 12054.287, -4570, 0.8, 12054.562, -4578.403, 0.8 },
		{ 1.2, 12134.378, -4571.477, 0.8, 12134.33, -4570, 0.8, 12120.323, -4570, 0.8, 12120.41, -4572.689, 0.8 },
		{ 1.2, 11706.562, -3447.905, 0.8, 11712.882, -3447.897, 0.8, 11712.982, -3445.282, 0.8 },
		{ 1.2, 11632.972, -3444, 0.8, 11632.818, -3448.003, 0.8, 11646.83, -3447.985, 0.8, 11646.983, -3444, 0.8 },
		{ 1.2, 11698.997, -3450.996, 0.8, 11700.026, -3476.061, 0.8, 11713.997, -3475.066, 0.8, 11712.882, -3447.897, 0.8, 11706.562, -3447.905, 0.8 },
		{ 1.2, 11759.469, -3713.987, -4.83, 11771.451, -3722.267, -5, 11775.773, -3718.341, -5, 11780.117, -3711.237, -5, 11767.995, -3702.862, -4.83 },
		{ 1.2, 11793.74, -3734.445, -5, 11795.014, -3735.13, -5, 11796.946, -3731.533, -5 },
		{ 1.2, 11782.303, -3712.411, -5, 11780.117, -3711.237, -5, 11775.773, -3718.341, -5 },
		{ 1.2, 11795.014, -3735.13, -5, 11817.132, -3747.008, -5, 11823.099, -3734.321, -5, 11804.736, -3724.459, -5, 11796.946, -3731.533, -5 },
		{ 1.2, 12254.365, -3879.793, 3.8, 12259.761, -3890.968, 3.8, 12270.997, -3885.549, 3.8, 12265.26, -3873.659, 3.8 },
		{ 1.2, 12272.37, -3884.886, 3.8, 12266.589, -3872.911, 3.8, 12265.26, -3873.659, 3.8, 12270.997, -3885.549, 3.8 },
		{ 1.2, 12327.025, -3878.489, 3.8, 12332.323, -3889.47, 3.8, 12352.136, -3898.317, 3.8, 12339.634, -3872.404, 3.8 },
		{ 1.2, 12275.408, -3923.389, 3.8, 12280.793, -3934.551, 3.8, 12292.371, -3929.842, 3.8, 12286.643, -3917.971, 3.8 },
		{ 1.2, 12292.371, -3929.842, 3.8, 12293.788, -3929.265, 3.8, 12288.018, -3917.307, 3.8, 12286.643, -3917.971, 3.8 },
		{ 1.2, 12346.515, -3922.964, 3.98, 12348.847, -3930.734, 4.24, 12357.971, -3928.37, 4.24, 12347.297, -3922.715, 3.98 },
		{ 1.2, 12353.28, -3950.986, 5.162, 12357.901, -3972.1, 6.09, 12371.777, -3970.022, 6.09, 12363.569, -3932.519, 4.422 },
		{ 1.2, 12348.847, -3930.734, 4.24, 12353.28, -3950.986, 5.162, 12363.569, -3932.519, 4.422, 12363.276, -3931.18, 4.358, 12357.971, -3928.37, 4.24 },
		{ 1.2, 12118.482, -4513.623, 0.8, 12118.625, -4518, 0.8, 12132.633, -4518, 0.8, 12132.5, -4513.926, 0.8 },
		{ 1.2, 12052.4, -4512.194, 0.8, 12052.59, -4518, 0.8, 12066.597, -4518, 0.8, 12066.418, -4512.497, 0.8 },
		{ 1.2, 12054.287, -4570, 0.8, 11909.885, -4570, 0.8, 11906.721, -4584, 0.8, 11990.061, -4584, 0.8, 12054.562, -4578.403, 0.8 },
		{ 1.2, 11990.061, -4584, 0.8, 12055.353, -4584, 0.8, 12054.562, -4578.403, 0.8 },
		{ 1.2, 11903.46, -4508.973, 0.8, 11903.46, -4518, 0.8, 12052.59, -4518, 0.8, 12052.4, -4512.194, 0.8, 12014.739, -4511.379, 0.8 },
		{ 1.2, 12053.023, -4504, 0.8, 11903.46, -4504, 0.8, 11903.46, -4508.973, 0.8, 12052.4, -4512.194, 0.8 },
		{ 1.2, 11772.824, -4570, 0.8, 11708, -4570, 0.8, 11708, -4584, 0.8, 11846.434, -4584, 0.8 },
		{ 1.2, 11885.28, -4570, 0.8, 11772.824, -4570, 0.8, 11846.434, -4584, 0.8, 11882.115, -4584, 0.8 },
		{ 1.2, 11708, -4570, 0.8, 11594, -4570, 0.8, 11594, -4584, 0.8, 11708, -4584, 0.8 },
		{ 1.2, 11708, -4518, 0.8, 11594, -4518, 0.8, 11594, -4504, 0.8, 11708, -4504, 0.8 },
		{ 1.2, 12132.633, -4518, 0.8, 12288.04, -4518, 0.8, 12288.04, -4517.29, 0.8, 12132.5, -4513.926, 0.8 },
		{ 1.2, 12132.5, -4513.926, 0.8, 12260.085, -4516.685, 0.8, 12133.192, -4504.816, 0.8 },
		{ 1.2, 12288.04, -4517.29, 0.8, 12288.04, -4504, 0.8, 12133.283, -4504, 0.8, 12133.192, -4504.816, 0.8, 12260.085, -4516.685, 0.8 },
		{ 1.2, 12151.399, -4570, 0.8, 12134.33, -4570, 0.8, 12134.378, -4571.477, 0.8, 12145.829, -4570.483, 0.8 },
		{ 1.2, 12204.619, -4570, 0.8, 12151.399, -4570, 0.8, 12134.378, -4571.477, 0.8, 12135.681, -4580.69, 0.8 },
		{ 1.2, 12152.607, -4584, 0.8, 12288.04, -4584, 0.8, 12288.04, -4570, 0.8, 12230.512, -4570, 0.8 },
		{ 1.2, 12136.24, -4584, 0.8, 12152.607, -4584, 0.8, 12230.512, -4570, 0.8, 12204.619, -4570, 0.8, 12135.681, -4580.69, 0.8 },
		{ 1.2, 12441.969, -4570, 0.8, 12416.634, -4570, 0.8, 12441.922, -4571.919, 0.8 },
		{ 1.2, 12416.634, -4570, 0.8, 12362.543, -4570, 0.8, 12440.739, -4581.192, 0.8, 12441.922, -4571.919, 0.8 },
		{ 1.2, 12362.543, -4570, 0.8, 12288.04, -4570, 0.8, 12288.04, -4584, 0.8, 12440.293, -4584, 0.8, 12440.739, -4581.192, 0.8 },
		{ 1.2, 12299.471, -4518, 0.8, 12443.246, -4518, 0.8, 12443.341, -4514.128, 0.8, 12302.413, -4517.921, 0.8 },
		{ 1.2, 12385.84, -4504, 0.8, 12288.04, -4504, 0.8, 12288.04, -4518, 0.8, 12288.269, -4518, 0.8 },
		{ 1.2, 12442.519, -4504, 0.8, 12385.84, -4504, 0.8, 12288.269, -4518, 0.8, 12299.471, -4518, 0.8, 12304.92, -4517.853, 0.8, 12442.612, -4504.843, 0.8 },
		{ 1.2, 12442.612, -4504.843, 0.8, 12304.92, -4517.853, 0.8, 12443.341, -4514.128, 0.8 },
		{ 1.2, 12523.271, -4518, 0.8, 12626.109, -4518, 0.8, 12628.076, -4509.155, 0.8, 12523.419, -4511.972, 0.8 },
		{ 1.2, 12629.222, -4504, 0.8, 12522.792, -4504, 0.8, 12523.419, -4511.972, 0.8, 12628.076, -4509.155, 0.8 },
		{ 1.2, 12601.112, -4584, 0.8, 12632.62, -4584, 0.8, 12632.62, -4570, 0.8, 12521.994, -4570, 0.8, 12521.798, -4577.981, 0.8 },
		{ 1.2, 12521.029, -4584, 0.8, 12601.112, -4584, 0.8, 12521.798, -4577.981, 0.8 },
		{ 1.2, 12748, -4514.813, 0.8, 12748, -4504, 0.8, 12690.342, -4504, 0.8 },
		{ 1.2, 12650.695, -4518, 0.8, 12748, -4518, 0.8, 12748, -4514.813, 0.8, 12690.342, -4504, 0.8, 12653.808, -4504, 0.8 },
		{ 1.2, 12748, -4518, 0.8, 12857, -4518, 0.8, 12857, -4504, 0.8, 12748, -4504, 0.8 },
		{ 1.2, 12748, -4570, 0.8, 12857, -4570, 0.8, 12857, -4584, 0.8, 12748, -4584, 0.8 },
		{ 1.2, 12077.725, -5033.736, 3.8, 12078.025, -5033.087, 3.8, 12068.316, -5028.601, 3.8 },
		{ 1.2, 12059.789, -5037.881, 3.8, 12072.991, -5043.98, 3.8, 12077.725, -5033.736, 3.8, 12068.316, -5028.601, 3.8, 12064.822, -5026.987, 3.8 },
		{ 1.2, 12043.328, -5083.151, 3.8, 12052.855, -5087.553, 3.8, 12053.148, -5086.918, 3.8 },
		{ 1.2, 12039.653, -5081.453, 3.8, 12043.328, -5083.151, 3.8, 12053.148, -5086.918, 3.8, 12057.889, -5076.66, 3.8, 12044.688, -5070.56, 3.8 },
		{ 1.2, 12269.137, -5174.27, 3.8, 12255.939, -5168.17, 3.8, 12250.905, -5179.063, 3.8, 12264.103, -5185.163, 3.8 },
		{ 1.2, 12284.15, -5128.33, 3.8, 12276.075, -5124.597, 3.8, 12275.835, -5125.117, 3.8 },
		{ 1.2, 12289.269, -5130.696, 3.8, 12284.15, -5128.33, 3.8, 12275.835, -5125.117, 3.8, 12271.041, -5135.49, 3.8, 12284.237, -5141.59, 3.8 },
		{ 1.2, 12034.301, -3999.769, 3.8, 12047.857, -3993.229, 3.8, 12042.642, -3982.421, 3.8, 12029.086, -3988.961, 3.8 },
		{ 1.2, 12059.104, -4041.097, 3.8, 12068.718, -4036.459, 3.8, 12068.412, -4035.824, 3.8 },
		{ 1.2, 12055.162, -4042.999, 3.8, 12059.104, -4041.097, 3.8, 12068.412, -4035.824, 3.8, 12063.503, -4025.651, 3.8, 12049.946, -4032.192, 3.8 },
		{ 1.2, 12266.811, -3940.238, 3.8, 12267.054, -3940.741, 3.8, 12275.022, -3936.898, 3.8 },
		{ 1.2, 12275.408, -3923.389, 3.8, 12261.84, -3929.932, 3.8, 12266.811, -3940.238, 3.8, 12275.022, -3936.898, 3.8, 12280.623, -3934.197, 3.8 },
		{ 1.2, 12248.738, -3882.961, 3.8, 12240.986, -3886.699, 3.8, 12241.224, -3887.191, 3.8 },
		{ 1.2, 12254.543, -3880.161, 3.8, 12248.738, -3882.961, 3.8, 12241.224, -3887.191, 3.8, 12246.2, -3897.508, 3.8, 12259.761, -3890.968, 3.8 },
		{ 1.2, 11906.721, -4584, 0.854, 11904.236, -4594.993, 0.869, 11912.099, -4596.489, 0.869, 11914.923, -4584, 0.851 },
		{ 1.2, 11873.913, -4584, 0.864, 11872.781, -4589.011, 0.87, 11880.644, -4590.507, 0.87, 11882.115, -4584, 0.861 },
		{ 1.2, 11982.448, -5014.538, 3.746, 11975.213, -5005.415, 3.73, 11968.774, -5010.171, 3.73, 11975.632, -5018.818, 3.744, 11979.62, -5020.66, 3.75 },
		{ 1.2, 11979.62, -5020.66, 3.75, 11975.632, -5018.818, 3.744, 11978.69, -5022.672, 3.751 },
		{ 1.2, 11998.279, -4982.479, 3.693, 11988.167, -4967.763, 3.573, 11981.472, -4972.146, 3.572, 11991.437, -4986.647, 3.69, 11994.55, -4988.346, 3.712 },
		{ 1.2, 11991.437, -4986.647, 3.69, 11993.767, -4990.039, 3.718, 11994.55, -4988.346, 3.712 },
		{ 1.2, 12629.222, -4504, 0.831, 12631.669, -4492.997, 0.84, 12623.802, -4491.522, 0.839, 12621.027, -4504, 0.829 },
		{ 1.2, 12662.004, -4504, 0.836, 12663.138, -4498.898, 0.84, 12655.271, -4497.423, 0.84, 12653.808, -4504, 0.835 },
		{ 1.2, 12352.136, -3898.317, 3.762, 12354.511, -3899.377, 3.76, 12358.018, -3892.182, 3.76, 12346.748, -3887.149, 3.769 },
		{ 1.2, 12365.592, -3941.76, 3.631, 12379.63, -3949.976, 3.562, 12383.818, -3943.158, 3.561, 12364.078, -3931.605, 3.659, 12363.569, -3932.519, 3.659 },
		{ 1.2, 12349.311, -5191.487, 3.694, 12351.515, -5192.506, 3.688, 12349.856, -5190.309, 3.696 },
		{ 1.2, 12346.05, -5198.543, 3.683, 12353.208, -5208.016, 3.65, 12359.954, -5203.673, 3.65, 12351.515, -5192.506, 3.688, 12349.311, -5191.487, 3.694 },
		{ 1.2, 12335.532, -5242.547, 3.345, 12336.214, -5243.805, 3.324, 12336.933, -5243.458, 3.323 },
		{ 1.2, 12329.533, -5231.485, 3.527, 12335.532, -5242.547, 3.345, 12336.933, -5243.458, 3.323, 12343.428, -5240.327, 3.318, 12334.43, -5223.733, 3.592, 12334.412, -5223.723, 3.593 },
		{ 1.2, 12063.942, -5563.002, -4.975, 12070.788, -5565.711, -4.953, 12073.173, -5558.051, -4.955, 12067.743, -5555.903, -4.972 },
		{ 1.2, 12048.74, -5591.401, -4.986, 12061.247, -5596.349, -4.95, 12063.632, -5588.689, -4.95, 12052.541, -5584.302, -4.983 },
		{ 1.2, 11972.867, -4056.539, 3.66, 11961.137, -4060.272, 3.62, 11962.835, -4068.127, 3.62, 11976.38, -4063.817, 3.664 },
		{ 1.2, 11958.821, -4027.428, 3.644, 11954.345, -4028.853, 3.627, 11956.043, -4036.708, 3.624, 11962.332, -4034.706, 3.648 },
		{ 1.2, 11793.74, -3734.445, -4.862, 11785.949, -3741.521, -4.824, 11789.733, -3744.963, -4.826, 11795.014, -3735.13, -4.864 },
		{ 1.2, 11795.014, -3735.13, -4.864, 11789.733, -3744.963, -4.826, 11791.894, -3746.928, -4.827, 11801.217, -3738.461, -4.872 },
		{ 1.2, 11764.693, -3717.597, -4.825, 11762.166, -3719.892, -4.82, 11768.111, -3725.299, -4.82, 11771.451, -3722.267, -4.832 },
	}
	-- 5. THE RETAINING WALLS (where the ground beside a sidewalk stands more than 1 over it: the bridges' abutments and
	-- wing walls, the lower road in its cutting): { front a x, z, front b x, z, out x, z, thick, bottom, top at a, top at b,
	-- run }: 8 thick on the higher side, the ground's 4-stud step inside it, its foot 1.2 under the lower ground, its top 1
	-- over the ground it holds (a parapet), under a bridge's deck or sidewalk up to their underside
	ZH.walls = {
		{ 12008.38, -5408.101, 12006.497, -5396.914, -0.983, -0.183, 8, -10.38, 2.2, 6.19, 0 },
		{ 12006.497, -5396.914, 12002.155, -5385.976, -0.929, -0.369, 8, -10.4, 6.19, 12.02, 0 },
		{ 12002.155, -5385.976, 11997.813, -5375.039, -0.929, -0.369, 8, -10.4, 12.02, 15.8, 0 },
		{ 11997.813, -5375.039, 11993.471, -5364.102, -0.929, -0.369, 8, -10.4, 13.38, 13.38, 0 },
		{ 11993.471, -5364.102, 11989.129, -5353.164, -0.929, -0.369, 8, -10.4, 13.38, 13.38, 0 },
		{ 11989.129, -5353.164, 11984.787, -5342.227, -0.929, -0.369, 8, -10.4, 13.38, 13.38, 0 },
		{ 11984.787, -5342.227, 11980.445, -5331.29, -0.929, -0.369, 8, -10.4, 13.38, 13.38, 0 },
		{ 11980.445, -5331.29, 11976.103, -5320.353, -0.929, -0.369, 8, -10.4, 13.35, 13.35, 0 },
		{ 11976.103, -5320.353, 11971.761, -5309.415, -0.929, -0.369, 8, -10.4, 13.31, 13.31, 0 },
		{ 11971.761, -5309.415, 11967.903, -5298.491, -0.94, -0.342, 8, -10.4, 13.21, 13.21, 0 },
		{ 11967.903, -5298.491, 11964.435, -5287.483, -0.954, -0.301, 8, -10.29, 13.15, 13.15, 0 },
		{ 11964.435, -5287.483, 11961.326, -5276.232, -0.966, -0.257, 8, -9.97, 14.96, 9.01, 0 },
		{ 11961.326, -5276.232, 11958.638, -5264.677, -0.974, -0.227, 8, -9.45, 8.72, 2.8, 0 },
		{ 11958.638, -5264.677, 11957.741, -5260.826, -0.974, -0.227, 8, -8.81, 2.8, 2.45, 0 },
		{ 12089.78, -5412.676, 12088.175, -5401.101, 0.991, 0.137, 8, -10.01, 2.4, 6.37, 1 },
		{ 12088.175, -5401.101, 12086.57, -5389.526, 0.991, 0.137, 8, -10.22, 8.36, 12.54, 1 },
		{ 12086.57, -5389.526, 12084.314, -5378.353, 0.983, 0.183, 8, -10.35, 14.3, 15.35, 1 },
		{ 12084.314, -5378.353, 12080.818, -5367.31, 0.954, 0.3, 8, -10.4, 13.29, 13.29, 1 },
		{ 12080.818, -5367.31, 12076.406, -5356.198, 0.929, 0.369, 8, -10.4, 13.33, 13.33, 1 },
		{ 12076.406, -5356.198, 12071.995, -5345.085, 0.929, 0.369, 8, -10.4, 13.38, 13.38, 1 },
		{ 12071.995, -5345.085, 12067.583, -5333.973, 0.929, 0.369, 8, -10.4, 13.38, 13.38, 1 },
		{ 12067.583, -5333.973, 12063.172, -5322.86, 0.929, 0.369, 8, -10.4, 13.38, 13.38, 1 },
		{ 12063.172, -5322.86, 12058.76, -5311.748, 0.929, 0.369, 8, -10.4, 13.38, 13.38, 1 },
		{ 12058.76, -5311.748, 12054.349, -5300.635, 0.929, 0.369, 8, -10.4, 13.38, 13.38, 1 },
		{ 12054.349, -5300.635, 12049.938, -5289.523, 0.929, 0.369, 8, -10.4, 15.8, 12.6, 1 },
		{ 12049.938, -5289.523, 12045.526, -5278.41, 0.929, 0.369, 8, -10.4, 10.6, 6.77, 1 },
		{ 12045.526, -5278.41, 12042.405, -5268.988, 0.949, 0.314, 8, -10.38, 6.77, 2.93, 1 },
		{ 12027.493, -5189.182, 12027.156, -5179.681, 0.999, 0.035, 8, -5.02, 1.92, 2.17, 2 },
		{ 12202.118, -4161.013, 12212.85, -4165.219, 0.374, 0.928, 8, -10.38, 2.24, 6.5, 3 },
		{ 12212.85, -4165.219, 12224.177, -4168.733, 0.296, 0.955, 8, -10.4, 6.5, 12.18, 3 },
		{ 12224.177, -4168.733, 12235.505, -4172.247, 0.296, 0.955, 8, -10.4, 12.18, 15.8, 3 },
		{ 12235.505, -4172.247, 12246.832, -4175.762, 0.296, 0.955, 8, -10.4, 13.38, 13.38, 3 },
		{ 12246.832, -4175.762, 12258.16, -4179.276, 0.296, 0.955, 8, -10.4, 13.38, 13.38, 3 },
		{ 12258.16, -4179.276, 12269.487, -4182.79, 0.296, 0.955, 8, -10.4, 13.38, 13.38, 3 },
		{ 12269.487, -4182.79, 12280.815, -4186.304, 0.296, 0.955, 8, -10.4, 13.38, 13.38, 3 },
		{ 12280.815, -4186.304, 12292.142, -4189.819, 0.296, 0.955, 8, -10.4, 13.37, 13.37, 3 },
		{ 12292.142, -4189.819, 12303.47, -4193.333, 0.296, 0.955, 8, -10.4, 13.32, 13.32, 3 },
		{ 12303.47, -4193.333, 12314.197, -4197.317, 0.35, 0.937, 8, -10.4, 13.28, 13.28, 3 },
		{ 12314.197, -4197.317, 12324.39, -4201.983, 0.441, 0.898, 8, -10.33, 15.36, 14.3, 3 },
		{ 12324.39, -4201.983, 12334.911, -4207.703, 0.478, 0.879, 8, -10.18, 14.3, 9.06, 3 },
		{ 12334.911, -4207.703, 12345.431, -4213.423, 0.478, 0.879, 8, -9.89, 8.12, 3.65, 3 },
		{ 12345.431, -4213.423, 12347.184, -4214.377, 0.478, 0.879, 8, -9.6, 2.64, 2.64, 3 },
		{ 12142.849, -4221.495, 12153.152, -4226.586, -0.443, -0.897, 8, -9.18, 1.81, 6.17, 4 },
		{ 12153.152, -4226.586, 12163.492, -4231.564, -0.415, -0.91, 8, -9.77, 7.43, 13.39, 4 },
		{ 12163.492, -4231.564, 12174.013, -4235.977, -0.387, -0.922, 8, -10.19, 14.62, 15.12, 4 },
		{ 12174.013, -4235.977, 12184.759, -4240.129, -0.36, -0.933, 8, -10.36, 13.1, 13.1, 4 },
		{ 12184.759, -4240.129, 12196.004, -4243.754, -0.329, -0.944, 8, -10.4, 13.23, 13.23, 4 },
		{ 12196.004, -4243.754, 12207.348, -4247.273, -0.296, -0.955, 8, -10.4, 13.3, 13.3, 4 },
		{ 12207.348, -4247.273, 12218.692, -4250.793, -0.296, -0.955, 8, -10.4, 13.37, 13.37, 4 },
		{ 12218.692, -4250.793, 12230.037, -4254.312, -0.296, -0.955, 8, -10.4, 13.38, 13.38, 4 },
		{ 12230.037, -4254.312, 12241.381, -4257.832, -0.296, -0.955, 8, -10.4, 13.38, 13.38, 4 },
		{ 12241.381, -4257.832, 12252.725, -4261.351, -0.296, -0.955, 8, -10.4, 13.38, 13.38, 4 },
		{ 12252.725, -4261.351, 12264.07, -4264.871, -0.296, -0.955, 8, -10.4, 15.8, 13.12, 4 },
		{ 12264.07, -4264.871, 12275.414, -4268.39, -0.296, -0.955, 8, -10.4, 13.12, 7.46, 4 },
		{ 12275.414, -4268.39, 12285.794, -4272.221, -0.35, -0.937, 8, -10.4, 7.44, 4.59, 4 },
		{ 12262.433, -4921.066, 12255.5, -4912.221, -0.764, -0.646, 8, -10.4, 2.54, 5.68, 5 },
		{ 12255.5, -4912.221, 12246.977, -4903.807, -0.703, -0.712, 8, -10.4, 7.58, 10.73, 5 },
		{ 12246.977, -4903.807, 12238.454, -4895.393, -0.703, -0.712, 8, -10.4, 12.63, 15.77, 5 },
		{ 12238.454, -4895.393, 12229.931, -4886.979, -0.703, -0.712, 8, -10.4, 13.38, 13.38, 5 },
		{ 12229.931, -4886.979, 12221.408, -4878.565, -0.703, -0.712, 8, -10.4, 13.38, 13.38, 5 },
		{ 12221.408, -4878.565, 12212.885, -4870.151, -0.703, -0.712, 8, -10.4, 13.38, 13.38, 5 },
		{ 12212.885, -4870.151, 12204.362, -4861.737, -0.703, -0.712, 8, -10.4, 13.38, 13.38, 5 },
		{ 12204.362, -4861.737, 12195.839, -4853.324, -0.703, -0.712, 8, -10.4, 13.31, 13.31, 5 },
		{ 12195.839, -4853.324, 12187.316, -4844.91, -0.703, -0.712, 8, -10.4, 13.24, 13.24, 5 },
		{ 12187.316, -4844.91, 12180.523, -4837.658, -0.733, -0.68, 8, -10.39, 13.17, 13.17, 5 },
		{ 12180.523, -4837.658, 12173.424, -4829.627, -0.753, -0.658, 8, -10.27, 13.02, 13.02, 5 },
		{ 12173.424, -4829.627, 12165.818, -4820.488, -0.769, -0.64, 8, -9.97, 15.25, 9.78, 5 },
		{ 12165.818, -4820.488, 12158.213, -4811.348, -0.769, -0.64, 8, -9.57, 8.9, 3.48, 5 },
		{ 12158.213, -4811.348, 12156.945, -4809.825, -0.769, -0.64, 8, -9.17, 3.48, 3.48, 5 },
		{ 12339.948, -4894.912, 12334.035, -4884.496, 0.87, 0.494, 8, -9.74, 2.31, 7.81, 6 },
		{ 12334.035, -4884.496, 12328.056, -4875.31, 0.845, 0.535, 8, -10.12, 8.41, 12.88, 6 },
		{ 12328.056, -4875.31, 12321.643, -4866.564, 0.807, 0.591, 8, -10.33, 13.97, 15.3, 6 },
		{ 12321.643, -4866.564, 12314.255, -4857.809, 0.75, 0.661, 8, -10.4, 13.27, 13.27, 6 },
		{ 12314.255, -4857.809, 12305.722, -4849.385, 0.703, 0.712, 8, -10.4, 13.31, 13.31, 6 },
		{ 12305.722, -4849.385, 12297.188, -4840.96, 0.703, 0.712, 8, -10.4, 13.36, 13.36, 6 },
		{ 12297.188, -4840.96, 12288.655, -4832.536, 0.703, 0.712, 8, -10.4, 13.38, 13.38, 6 },
		{ 12288.655, -4832.536, 12280.121, -4824.112, 0.703, 0.712, 8, -10.4, 13.38, 13.38, 6 },
		{ 12280.121, -4824.112, 12271.587, -4815.687, 0.703, 0.712, 8, -10.4, 13.38, 13.38, 6 },
		{ 12271.587, -4815.687, 12263.054, -4807.263, 0.703, 0.712, 8, -10.4, 13.38, 13.38, 6 },
		{ 12263.054, -4807.263, 12254.52, -4798.839, 0.703, 0.712, 8, -10.4, 15.8, 13.13, 6 },
		{ 12254.52, -4798.839, 12245.987, -4790.414, 0.703, 0.712, 8, -10.4, 11.23, 8.09, 6 },
		{ 12245.987, -4790.414, 12240.297, -4784.476, 0.715, 0.699, 8, -10.4, 6.19, 3.67, 6 },
		{ 11951.334, -3694.886, 11962.62, -3694.78, -0.014, 1, 8, -10.4, 3.61, 7.36, 7 },
		{ 11962.62, -3694.78, 11974.409, -3693.686, -0.092, 0.996, 8, -10.4, 7.36, 12.98, 7 },
		{ 11974.409, -3693.686, 11986.197, -3692.591, -0.092, 0.996, 8, -10.4, 12.98, 15.8, 7 },
		{ 11986.197, -3692.591, 11997.986, -3691.497, -0.092, 0.996, 8, -10.4, 13.38, 13.38, 7 },
		{ 11997.986, -3691.497, 12009.774, -3690.403, -0.092, 0.996, 8, -10.4, 13.38, 13.38, 7 },
		{ 12009.774, -3690.403, 12021.563, -3689.308, -0.092, 0.996, 8, -10.4, 13.38, 13.38, 7 },
		{ 12021.563, -3689.308, 12033.351, -3688.214, -0.092, 0.996, 8, -10.4, 13.38, 13.38, 7 },
		{ 12033.351, -3688.214, 12045.14, -3687.12, -0.092, 0.996, 8, -10.4, 13.37, 13.37, 7 },
		{ 12045.14, -3687.12, 12056.929, -3686.025, -0.092, 0.996, 8, -10.4, 13.34, 13.34, 7 },
		{ 12056.929, -3686.025, 12068.091, -3685.893, -0.03, 1, 8, -10.4, 13.32, 13.32, 7 },
		{ 12068.091, -3685.893, 12078.675, -3686.443, 0.052, 0.999, 8, -10.33, 15.6, 13.31, 7 },
		{ 12078.675, -3686.443, 12089.377, -3687.591, 0.12, 0.993, 8, -10.12, 13.06, 7.37, 7 },
		{ 12089.377, -3687.591, 12098.939, -3689.21, 0.167, 0.986, 8, -9.76, 7.09, 3.4, 7 },
		{ 11920.381, -3773.028, 11931.823, -3773.778, -0.065, -0.998, 8, -9.78, 3.04, 6.91, 8 },
		{ 11931.823, -3773.778, 11943.264, -3774.528, -0.065, -0.998, 8, -10.05, 8.88, 13.22, 8 },
		{ 11943.264, -3774.528, 11954.816, -3775.003, -0.029, -1, 8, -10.29, 14.5, 15.14, 8 },
		{ 11954.816, -3775.003, 11966.598, -3774.755, 0.05, -0.999, 8, -10.4, 13.21, 13.21, 8 },
		{ 11966.598, -3774.755, 11978.437, -3773.656, 0.092, -0.996, 8, -10.4, 13.26, 13.26, 8 },
		{ 11978.437, -3773.656, 11990.276, -3772.557, 0.092, -0.996, 8, -10.4, 13.33, 13.33, 8 },
		{ 11990.276, -3772.557, 12002.114, -3771.458, 0.092, -0.996, 8, -10.4, 13.38, 13.38, 8 },
		{ 12002.114, -3771.458, 12013.953, -3770.359, 0.092, -0.996, 8, -10.4, 13.38, 13.38, 8 },
		{ 12013.953, -3770.359, 12025.792, -3769.26, 0.092, -0.996, 8, -10.4, 13.38, 13.38, 8 },
		{ 12025.792, -3769.26, 12037.631, -3768.161, 0.092, -0.996, 8, -10.4, 13.38, 13.38, 8 },
		{ 12037.631, -3768.161, 12049.47, -3767.062, 0.092, -0.996, 8, -10.4, 15.8, 11.34, 8 },
		{ 12049.47, -3767.062, 12061.309, -3765.963, 0.092, -0.996, 8, -10.4, 11.34, 6.42, 8 },
		{ 12061.309, -3765.963, 12070.98, -3766.094, 0.01, -1, 8, -10.4, 6.42, 2.67, 8 },
		{ 12070.98, -3766.094, 12072.636, -3766.215, -0.073, -0.997, 8, -10.17, 2.67, 2.67, 8 },
		{ 12365.045, -3941.44, 12374.769, -3947.131, -0.505, -0.863, 8, 1.39, 5.06, 5.47, 9 },
		{ 12374.769, -3947.131, 12381.209, -3950.993, -0.523, -0.852, 8, 1.36, 5.65, 4.82, 9 },
	}
	-- the parapets on the upper road's sidewalks along each bridge: { a x, z, b x, z, the walk's top at a, at b }
	ZH.parapets = {
		{ 11946.922, -5295.667, 11962.15, -5294.421, 15.1, 15.57 },
		{ 11953.253, -5374.212, 11965.89, -5373.179, 15.1, 15.57 },
		{ 11962.15, -5294.421, 11970.615, -5294.309, 15.57, 15.74 },
		{ 11965.89, -5373.179, 11970.965, -5373.111, 15.57, 15.74 },
		{ 11970.615, -5294.309, 11979.152, -5294.347, 15.74, 15.8 },
		{ 11970.965, -5373.111, 11975.988, -5373.133, 15.74, 15.8 },
		{ 11979.152, -5294.347, 12077.606, -5301.831, 15.8, 15.8 },
		{ 11975.988, -5373.133, 12076.694, -5380.789, 15.8, 15.8 },
		{ 12077.606, -5301.831, 12083.733, -5301.508, 15.8, 15.69 },
		{ 12076.694, -5380.789, 12089.507, -5380.112, 15.8, 15.69 },
		{ 12083.733, -5301.508, 12090.517, -5300.869, 15.69, 15.35 },
		{ 12089.507, -5380.112, 12101.623, -5378.971, 15.69, 15.35 },
		{ 12090.517, -5300.869, 12095.371, -5299.942, 15.35, 15.08 },
		{ 12101.623, -5378.971, 12107.874, -5377.778, 15.35, 15.08 },
		{ 12160.537, -4842.733, 12166.157, -4839.832, 14.78, 15.12 },
		{ 12195.4, -4913.415, 12200.143, -4910.968, 14.78, 15.12 },
		{ 12166.157, -4839.832, 12178.487, -4834.4, 15.12, 15.63 },
		{ 12200.143, -4910.968, 12209.193, -4906.98, 15.12, 15.63 },
		{ 12178.487, -4834.4, 12191.112, -4829.277, 15.63, 15.8 },
		{ 12209.193, -4906.98, 12218.208, -4903.323, 15.63, 15.8 },
		{ 12191.112, -4829.277, 12285.252, -4798.482, 15.8, 15.8 },
		{ 12218.208, -4903.323, 12313.968, -4871.998, 15.8, 15.8 },
		{ 12285.252, -4798.482, 12291.643, -4795.562, 15.8, 15.68 },
		{ 12313.968, -4871.998, 12325.697, -4866.638, 15.8, 15.68 },
		{ 12291.643, -4795.562, 12298.543, -4792.1, 15.68, 15.3 },
		{ 12325.697, -4866.638, 12336.617, -4861.16, 15.68, 15.3 },
		{ 12298.543, -4792.1, 12303.246, -4789.264, 15.3, 14.99 },
		{ 12336.617, -4861.16, 12342.504, -4857.609, 15.3, 14.99 },
		{ 12330.501, -4178.63, 12326.221, -4186.388, 14.99, 15.36 },
		{ 12262.352, -4139.029, 12259.019, -4145.072, 14.99, 15.36 },
		{ 12326.221, -4186.388, 12319.446, -4196.326, 15.36, 15.69 },
		{ 12259.019, -4145.072, 12255.254, -4150.594, 15.36, 15.69 },
		{ 12319.446, -4196.326, 12311.759, -4206.658, 15.69, 15.8 },
		{ 12255.254, -4150.594, 12251.781, -4155.262, 15.69, 15.8 },
		{ 12311.759, -4206.658, 12240.372, -4279.207, 15.8, 15.8 },
		{ 12251.781, -4155.262, 12183.068, -4225.093, 15.8, 15.8 },
		{ 12240.372, -4279.207, 12233.398, -4286.903, 15.8, 15.63 },
		{ 12183.068, -4225.093, 12174.382, -4234.677, 15.8, 15.63 },
		{ 12233.398, -4286.903, 12226.74, -4294.607, 15.63, 15.12 },
		{ 12174.382, -4234.677, 12165.78, -4244.633, 15.63, 15.12 },
		{ 12226.74, -4294.607, 12223.569, -4298.686, 15.12, 14.8 },
		{ 12165.78, -4244.633, 12162.159, -4249.291, 15.12, 14.8 },
		{ 12071.204, -3661.482, 12070.159, -3675.397, 15.22, 15.6 },
		{ 11992.67, -3654.987, 11991.881, -3665.483, 15.22, 15.6 },
		{ 12070.159, -3675.397, 12068.604, -3684.087, 15.6, 15.75 },
		{ 11991.881, -3665.483, 11991.236, -3669.093, 15.6, 15.75 },
		{ 12068.604, -3684.087, 12066.598, -3693.696, 15.75, 15.8 },
		{ 11991.236, -3669.093, 11990.682, -3671.744, 15.75, 15.8 },
		{ 12066.598, -3693.696, 12031.03, -3789.016, 15.8, 15.8 },
		{ 11990.682, -3671.744, 11956.45, -3763.484, 15.8, 15.8 },
		{ 12031.03, -3789.016, 12028.085, -3798.451, 15.8, 15.63 },
		{ 11956.45, -3763.484, 11952.535, -3776.029, 15.8, 15.63 },
		{ 12028.085, -3798.451, 12025.445, -3807.829, 15.63, 15.14 },
		{ 11952.535, -3776.029, 11948.935, -3788.811, 15.63, 15.14 },
		{ 12025.445, -3807.829, 12024.7, -3811.274, 15.14, 14.92 },
		{ 11948.935, -3788.811, 11948.056, -3792.882, 15.14, 14.92 },
	}
	-- 6. THE PAVINGS (the six courts at their pads, the three lots: finished small squares, no sign) { kind, name, 4 corners
	-- x, z, top }; THE LOTS kept for a later job (a bank, two shops: the design's proposal): their door on AeroEast's walk
	ZH.pavings = {
		{ kind = "court", name = "Lab Court", q = { 12003.42, -4760.77, 11989.2, -4821.11, 12043.71, -4833.95, 12057.92, -4773.61 }, top = 2.26 },
		{ kind = "court", name = "Cape Court", q = { 12515.04, -4182.06, 12499.93, -4121.93, 12445.62, -4135.58, 12460.73, -4195.71 }, top = 2.45 },
		{ kind = "court", name = "Dock Court", q = { 12246.97, -5501.49, 12283.71, -5451.55, 12238.61, -5418.36, 12201.86, -5468.3 }, top = -1.09 },
		{ kind = "court", name = "Garden Court", q = { 11786.98, -3863.21, 11824.65, -3912.46, 11869.13, -3878.43, 11831.46, -3829.19 }, top = -1.27 },
		{ kind = "court", name = "North Rung Court", q = { 12162.89, -5175.77, 12106.6, -5149.76, 12083.11, -5200.6, 12139.4, -5226.61 }, top = 3.8 },
		{ kind = "court", name = "South Rung Court", q = { 12096.27, -3918.87, 12152.11, -3891.92, 12127.77, -3841.49, 12071.93, -3868.43 }, top = 3.8 },
		{ kind = "lot", name = "bank", q = { 12167, -4664, 12217, -4664, 12217, -4584, 12167, -4584 }, top = 0.8 },
		{ kind = "lot", name = "shop1", q = { 12359, -4504, 12409, -4504, 12409, -4454, 12359, -4454 }, top = 0.8 },
		{ kind = "lot", name = "shop2", q = { 11775, -4504, 11825, -4504, 11825, -4454, 11775, -4454 }, top = 0.8 },
	}
	ZH.lots = {
		{ id = "bank", name = "HALO CITY BANK", door = { 12192, -4584 }, front = { 0, 1 }, w = 50, d = 80, q = { 12167, -4664, 12217, -4664, 12217, -4584, 12167, -4584 } },
		{ id = "shop1", name = "ROBOT WORKS", door = { 12384, -4504 }, front = { 0, -1 }, w = 50, d = 50, q = { 12359, -4504, 12409, -4504, 12409, -4454, 12359, -4454 } },
		{ id = "shop2", name = "BALLOON OUTFITTER", door = { 11800, -4504 }, front = { 0, -1 }, w = 50, d = 50, q = { 11775, -4504, 11825, -4504, 11825, -4454, 11775, -4454 } },
	}
	-- 7. THE BUILDINGS (74: the design's 37 of the catalogue's Pack at x0.62 .. 0.70 and 37 of the city kit, look "halo",
	-- x1, doors 7.5; six groups of three round a paved court): id, kind, x, z (its footprint's middle), fx / fz its front,
	-- w along its front, d deep, pad (its base: its street's sidewalk ground where its street is level along its front,
	-- else the plain's beyond the street's bank); Pack: model, scale, door; Kit: storeys, seed, maxParts (1.6 x the kit's
	-- own cap: its side and back walls dressed where a curved street shows them)
	ZH.buildings = {
		{ id = "H01", kind = "Kit", x = 12072.96, z = -4809, fx = -0.973, fz = 0.229, w = 60, d = 37.5, pad = 1.26, street = "Lab Court", group = "Lab Court", storeys = 5, seed = 13020, maxParts = 230 },
		{ id = "H02", kind = "Kit", x = 12011.24, z = -4849.68, fx = 0.229, fz = 0.973, w = 52.5, d = 37.5, pad = 1.26, street = "Lab Court", group = "Lab Court", storeys = 4, seed = 20939, maxParts = 187 },
		{ id = "H03", kind = "Kit", x = 12035.89, z = -4745.04, fx = -0.229, fz = -0.973, w = 52.5, d = 37.5, pad = 1.26, street = "Lab Court", group = "Lab Court", storeys = 3, seed = 28858, maxParts = 158 },
		{ id = "H04", kind = "Kit", x = 12431.11, z = -4171.19, fx = 0.97, fz = 0.244, w = 60, d = 37.5, pad = 1.45, street = "Cape Court", group = "Cape Court", storeys = 5, seed = 36777, maxParts = 230 },
		{ id = "H05", kind = "Kit", x = 12467.23, z = -4106.69, fx = 0.244, fz = -0.97, w = 52.5, d = 37.5, pad = 1.45, street = "Cape Court", group = "Cape Court", storeys = 4, seed = 44696, maxParts = 187 },
		{ id = "H06", kind = "Kit", x = 12493.43, z = -4210.94, fx = -0.244, fz = 0.97, w = 52.5, d = 37.5, pad = 1.45, street = "Cape Court", group = "Cape Court", storeys = 3, seed = 52615, maxParts = 158 },
		{ id = "H07", kind = "Kit", x = 12201.91, z = -5429.85, fx = 0.805, fz = -0.593, w = 60, d = 37.5, pad = -2.09, street = "Dock Court", group = "Dock Court", storeys = 5, seed = 60534, maxParts = 230 },
		{ id = "H08", kind = "Kit", x = 12274.64, z = -5416.63, fx = -0.593, fz = -0.805, w = 52.5, d = 37.5, pad = -2.09, street = "Dock Court", group = "Dock Court", storeys = 4, seed = 68453, maxParts = 187 },
		{ id = "H09", kind = "Kit", x = 12210.93, z = -5503.22, fx = 0.593, fz = 0.805, w = 52.5, d = 37.5, pad = -2.09, street = "Dock Court", group = "Dock Court", storeys = 3, seed = 76372, maxParts = 158 },
		{ id = "H10", kind = "Kit", x = 11868.36, z = -3839.99, fx = -0.794, fz = -0.608, w = 60, d = 37.5, pad = -2.27, street = "Garden Court", group = "Garden Court", storeys = 5, seed = 84291, maxParts = 230 },
		{ id = "H11", kind = "Kit", x = 11860.71, z = -3913.52, fx = -0.608, fz = 0.794, w = 52.5, d = 37.5, pad = -2.27, street = "Garden Court", group = "Garden Court", storeys = 4, seed = 92210, maxParts = 187 },
		{ id = "H12", kind = "Kit", x = 11795.4, z = -3828.13, fx = 0.608, fz = -0.794, w = 52.5, d = 37.5, pad = -2.27, street = "Garden Court", group = "Garden Court", storeys = 3, seed = 100129, maxParts = 158 },
		{ id = "H13", kind = "Kit", x = 12101.71, z = -5234.25, fx = 0.419, fz = 0.908, w = 60, d = 37.5, pad = 2.8, street = "North Rung Court", group = "North Rung Court", storeys = 5, seed = 108048, maxParts = 230 },
		{ id = "H14", kind = "Kit", x = 12074.21, z = -5165.64, fx = 0.908, fz = -0.419, w = 52.5, d = 37.5, pad = 2.8, street = "North Rung Court", group = "North Rung Court", storeys = 4, seed = 115967, maxParts = 187 },
		{ id = "H15", kind = "Kit", x = 12171.79, z = -5210.73, fx = -0.908, fz = 0.419, w = 52.5, d = 37.5, pad = 2.8, street = "North Rung Court", group = "North Rung Court", storeys = 3, seed = 123886, maxParts = 158 },
		{ id = "H16", kind = "Kit", x = 12089.96, z = -3834.47, fx = 0.435, fz = -0.901, w = 60, d = 37.5, pad = 2.8, street = "South Rung Court", group = "South Rung Court", storeys = 5, seed = 131805, maxParts = 230 },
		{ id = "H17", kind = "Kit", x = 12160.43, z = -3856.82, fx = -0.901, fz = -0.435, w = 52.5, d = 37.5, pad = 2.8, street = "South Rung Court", group = "South Rung Court", storeys = 4, seed = 139724, maxParts = 187 },
		{ id = "H18", kind = "Kit", x = 12063.61, z = -3903.54, fx = 0.901, fz = 0.435, w = 52.5, d = 37.5, pad = 2.8, street = "South Rung Court", group = "South Rung Court", storeys = 3, seed = 147643, maxParts = 158 },
		{ id = "H19", kind = "Pack", x = 11995.01, z = -4657.46, fx = 0, fz = 1, w = 89.1, d = 106.92, pad = -0.2, street = "Aero East", model = "building_08", scale = 0.66, door = 7.06, parts = 32 },
		{ id = "H20", kind = "Pack", x = 11804.81, z = -4660.7, fx = 0, fz = 1, w = 83.3, d = 113.4, pad = -0.2, street = "Aero East", model = "building_07", scale = 0.7, door = 7.49, parts = 28 },
		{ id = "H21", kind = "Pack", x = 11969.5, z = -4439.81, fx = 0, fz = -1, w = 140.12, d = 88.37, pad = -0.2, street = "Aero East", model = "building_05", scale = 0.66, door = 6.6, parts = 35 },
		{ id = "H22", kind = "Pack", x = 11834.89, z = -4390.54, fx = 0, fz = -1, w = 89.1, d = 106.92, pad = -0.2, street = "Aero East", model = "building_08", scale = 0.66, door = 7.06, parts = 32 },
		{ id = "H23", kind = "Pack", x = 12578.37, z = -4407.3, fx = 0, fz = -1, w = 83.3, d = 113.4, pad = -0.2, street = "Aero East", model = "building_07", scale = 0.7, door = 7.49, parts = 28 },
		{ id = "H24", kind = "Pack", x = 12738.39, z = -4433.64, fx = 0, fz = -1, w = 100.73, d = 100.73, pad = -0.2, street = "Aero East", model = "building_01", scale = 0.7, door = 7, parts = 40 },
		{ id = "H25", kind = "Pack", x = 12578.37, z = -4660.7, fx = 0, fz = 1, w = 83.3, d = 113.4, pad = -0.2, street = "Aero East", model = "building_07", scale = 0.7, door = 7.49, parts = 28 },
		{ id = "H26", kind = "Pack", x = 12712.65, z = -4654.22, fx = 0, fz = 1, w = 145.27, d = 100.44, pad = -0.2, street = "Aero East", model = "building_06", scale = 0.62, door = 6.63, parts = 44 },
		{ id = "H27", kind = "Pack", x = 11786.92, z = -5553.73, fx = -0.384, fz = -0.923, w = 83.3, d = 113.4, pad = -0.2, street = "Cyan Way", model = "building_07", scale = 0.7, door = 7.49, parts = 28 },
		{ id = "H28", kind = "Pack", x = 11901.75, z = -5553.36, fx = 0.675, fz = -0.738, w = 121.37, d = 71.94, pad = -0.2, street = "Cyan Way", model = "building_03", scale = 0.66, door = 6.6, parts = 22 },
		{ id = "H29", kind = "Pack", x = 11846.46, z = -5230.46, fx = 0.991, fz = 0.134, w = 100.73, d = 100.73, pad = -0.2, street = "Cyan Way", model = "building_01", scale = 0.7, door = 7, parts = 40 },
		{ id = "H30", kind = "Pack", x = 11898.99, z = -5063.88, fx = 0.966, fz = -0.257, w = 92.14, d = 92.14, pad = -0.2, street = "Cyan Way", model = "building_02", scale = 0.66, parts = 11 },
		{ id = "H31", kind = "Pack", x = 11723.89, z = -5788.72, fx = 0.151, fz = 0.989, w = 150.04, d = 81.28, pad = -0.2, street = "Cyan Way", model = "building_12", scale = 0.62, parts = 38 },
		{ id = "H32", kind = "Pack", x = 11912.88, z = -5789.78, fx = -0.312, fz = 0.95, w = 83.3, d = 113.4, pad = -0.2, street = "Cyan Way", model = "building_07", scale = 0.7, door = 7.49, parts = 28 },
		{ id = "H33", kind = "Pack", x = 12044.57, z = -5703.85, fx = -0.675, fz = 0.738, w = 89.1, d = 106.92, pad = -0.2, street = "Cyan Way", model = "building_08", scale = 0.66, door = 7.06, parts = 32 },
		{ id = "H34", kind = "Pack", x = 12191.45, z = -4996.69, fx = -0.541, fz = 0.841, w = 121.37, d = 71.94, pad = -0.2, street = "Cyan Way", model = "building_03", scale = 0.66, door = 6.6, parts = 22 },
		{ id = "H35", kind = "Pack", x = 12430.58, z = -4901.51, fx = -0.616, fz = 0.788, w = 100.73, d = 100.73, pad = -0.2, street = "Cyan Way", model = "building_01", scale = 0.7, door = 7, parts = 40 },
		{ id = "H36", kind = "Pack", x = 12528.58, z = -4772.08, fx = -0.846, fz = 0.533, w = 92.14, d = 92.14, pad = -0.2, street = "Cyan Way", model = "building_02", scale = 0.66, parts = 11 },
		{ id = "H37", kind = "Pack", x = 11718.36, z = -3300.69, fx = 0.211, fz = -0.978, w = 150.04, d = 81.28, pad = -0.2, street = "Cyan Way", model = "building_12", scale = 0.62, parts = 38 },
		{ id = "H38", kind = "Pack", x = 11919.67, z = -3305.26, fx = -0.377, fz = -0.926, w = 83.3, d = 113.4, pad = -0.2, street = "Cyan Way", model = "building_07", scale = 0.7, door = 7.49, parts = 28 },
		{ id = "H39", kind = "Pack", x = 12075.47, z = -3432.13, fx = -0.836, fz = -0.549, w = 140.12, d = 88.37, pad = -0.2, street = "Cyan Way", model = "building_04", scale = 0.66, door = 6.6, parts = 35 },
		{ id = "H40", kind = "Pack", x = 12159.76, z = -3608.95, fx = -0.995, fz = -0.099, w = 89.1, d = 106.92, pad = -0.2, street = "Cyan Way", model = "building_08", scale = 0.66, door = 7.06, parts = 32 },
		{ id = "H41", kind = "Pack", x = 12169.78, z = -4075.62, fx = -0.608, fz = -0.794, w = 121.37, d = 71.94, pad = -0.2, street = "Cyan Way", model = "building_03", scale = 0.66, door = 6.6, parts = 22 },
		{ id = "H42", kind = "Pack", x = 12519.72, z = -4294.36, fx = -0.828, fz = -0.561, w = 100.73, d = 100.73, pad = -0.2, street = "Cyan Way", model = "building_01", scale = 0.7, door = 7, parts = 40 },
		{ id = "H43", kind = "Pack", x = 11781.15, z = -3498.84, fx = -0.109, fz = 0.994, w = 92.14, d = 92.14, pad = -0.2, street = "Cyan Way", model = "building_02", scale = 0.66, parts = 11 },
		{ id = "H44", kind = "Pack", x = 11877.9, z = -3566.79, fx = 0.744, fz = 0.668, w = 83.3, d = 113.4, pad = -0.2, street = "Cyan Way", model = "building_07", scale = 0.7, door = 7.49, parts = 28 },
		{ id = "H45", kind = "Pack", x = 11937.59, z = -4167.25, fx = 0.766, fz = 0.642, w = 140.12, d = 88.37, pad = -0.2, street = "Cyan Way", model = "building_04", scale = 0.66, door = 6.6, parts = 35 },
		{ id = "H46", kind = "Pack", x = 12287.81, z = -4354.62, fx = 0.582, fz = 0.813, w = 92.14, d = 92.14, pad = -0.2, street = "Cyan Way", model = "building_02", scale = 0.66, parts = 11 },
		{ id = "H47", kind = "Pack", x = 11687.58, z = -5340.16, fx = 0.671, fz = -0.741, w = 150.04, d = 81.28, pad = -0.2, street = "Magenta Way", model = "building_12", scale = 0.62, parts = 38 },
		{ id = "H48", kind = "Pack", x = 12456.75, z = -5180.42, fx = -0.954, fz = 0.3, w = 150.04, d = 81.28, pad = -0.2, street = "Magenta Way", model = "building_12", scale = 0.62, parts = 38 },
		{ id = "H49", kind = "Pack", x = 12265.96, z = -3705.52, fx = -0.577, fz = -0.816, w = 121.37, d = 71.94, pad = -0.2, street = "Magenta Way", model = "building_03", scale = 0.66, door = 6.6, parts = 22 },
		{ id = "H50", kind = "Pack", x = 12412.44, z = -3829.16, fx = -0.901, fz = -0.435, w = 100.73, d = 100.73, pad = -0.2, street = "Magenta Way", model = "building_01", scale = 0.7, door = 7, parts = 40 },
		{ id = "H51", kind = "Pack", x = 11677.04, z = -3720.71, fx = 0.755, fz = 0.656, w = 92.14, d = 92.14, pad = -0.2, street = "Magenta Way", model = "building_02", scale = 0.66, parts = 11 },
		{ id = "H52", kind = "Pack", x = 12055.73, z = -4288.99, fx = 0.878, fz = -0.479, w = 150.04, d = 81.28, pad = -0.2, street = "Magenta Way", model = "building_12", scale = 0.62, parts = 38 },
		{ id = "H53", kind = "Kit", x = 12260.71, z = -5075.09, fx = -0.419, fz = -0.908, w = 45, d = 45, pad = -0.2, street = "North Rung", storeys = 5, seed = 424808, maxParts = 216 },
		{ id = "H54", kind = "Kit", x = 12251.43, z = -3986.86, fx = -0.435, fz = 0.901, w = 45, d = 37.5, pad = -0.2, street = "South Rung", storeys = 4, seed = 432727, maxParts = 174 },
		{ id = "H55", kind = "Kit", x = 11933.66, z = -4736.31, fx = -0.994, fz = -0.113, w = 37.5, d = 37.5, pad = 0.87, street = "Lab Lane", storeys = 3, seed = 440646, maxParts = 139 },
		{ id = "H56", kind = "Kit", x = 11840.76, z = -4746.87, fx = 0.994, fz = 0.113, w = 37.5, d = 37.5, pad = 0.87, street = "Lab Lane", storeys = 3, seed = 448565, maxParts = 139 },
		{ id = "H57", kind = "Kit", x = 11922.85, z = -4989.16, fx = 0.849, fz = 0.529, w = 37.5, d = 37.5, pad = 2.46, street = "Lab Lane", storeys = 3, seed = 456484, maxParts = 139 },
		{ id = "H58", kind = "Kit", x = 11891.91, z = -4931.49, fx = 0.911, fz = 0.411, w = 45, d = 37.5, pad = 2.07, street = "Lab Lane", storeys = 4, seed = 464403, maxParts = 174 },
		{ id = "H59", kind = "Kit", x = 11869.57, z = -4876.21, fx = 0.944, fz = 0.329, w = 30, d = 37.5, pad = 1.69, street = "Lab Lane", storeys = 3, seed = 472322, maxParts = 128 },
		{ id = "H60", kind = "Kit", x = 11991.23, z = -4920.74, fx = -0.871, fz = -0.49, w = 37.5, d = 37.5, pad = 2.3, street = "Lab Lane", storeys = 3, seed = 480241, maxParts = 139 },
		{ id = "H61", kind = "Kit", x = 11953.33, z = -4831.78, fx = -0.958, fz = -0.286, w = 45, d = 37.5, pad = 1.58, street = "Lab Lane", storeys = 4, seed = 488160, maxParts = 174 },
		{ id = "H62", kind = "Kit", x = 12576.56, z = -4234.2, fx = 0.936, fz = 0.352, w = 37.5, d = 37.5, pad = 1.01, street = "Cape Lane", storeys = 3, seed = 496079, maxParts = 139 },
		{ id = "H63", kind = "Pack", x = 12749.72, z = -4313.33, fx = -0.989, fz = -0.146, w = 121.37, d = 71.94, pad = -0.2, street = "Cape Lane", model = "building_03", scale = 0.66, door = 6.6, parts = 22 },
		{ id = "H64", kind = "Kit", x = 12669.96, z = -4218.98, fx = -0.95, fz = -0.312, w = 37.5, d = 37.5, pad = 0.94, street = "Cape Lane", storeys = 3, seed = 511917, maxParts = 139 },
		{ id = "H65", kind = "Kit", x = 12444.41, z = -3912.82, fx = -0.577, fz = -0.817, w = 37.5, d = 37.5, pad = 2.43, street = "Cape Lane", storeys = 3, seed = 519836, maxParts = 139 },
		{ id = "H66", kind = "Kit", x = 12494.23, z = -3951.7, fx = -0.644, fz = -0.765, w = 45, d = 37.5, pad = 2.19, street = "Cape Lane", storeys = 4, seed = 527755, maxParts = 174 },
		{ id = "H67", kind = "Kit", x = 12538.35, z = -3994.47, fx = -0.736, fz = -0.677, w = 30, d = 37.5, pad = 1.95, street = "Cape Lane", storeys = 3, seed = 535674, maxParts = 128 },
		{ id = "H68", kind = "Kit", x = 12417.73, z = -4009.54, fx = 0.611, fz = 0.792, w = 37.5, d = 37.5, pad = 2.28, street = "Cape Lane", storeys = 3, seed = 543593, maxParts = 139 },
		{ id = "H69", kind = "Kit", x = 12457.31, z = -4045.17, fx = 0.707, fz = 0.707, w = 45, d = 37.5, pad = 2.03, street = "Cape Lane", storeys = 4, seed = 551512, maxParts = 174 },
		{ id = "H70", kind = "Kit", x = 12535.25, z = -4145.65, fx = 0.863, fz = 0.505, w = 30, d = 37.5, pad = 1.45, street = "Cape Lane", storeys = 3, seed = 559431, maxParts = 128 },
		{ id = "H71", kind = "Pack", x = 12442.23, z = -5337.45, fx = -1, fz = -0.019, w = 121.37, d = 71.94, pad = 0.73, street = "Dock Lane", model = "building_03", scale = 0.66, door = 6.6, parts = 22 },
		{ id = "H72", kind = "Kit", x = 12404.01, z = -5450.33, fx = -0.935, fz = 0.355, w = 37.5, d = 37.5, pad = -0.7, street = "Dock Lane", storeys = 3, seed = 575269, maxParts = 139 },
		{ id = "H73", kind = "Kit", x = 12318.8, z = -5308.84, fx = 0.978, fz = 0.209, w = 37.5, d = 37.5, pad = -0.2, street = "Dock Lane", storeys = 3, seed = 583188, maxParts = 139 },
		{ id = "H74", kind = "Pack", x = 12172.49, z = -5647.76, fx = -0.155, fz = 0.988, w = 121.37, d = 71.94, pad = -0.2, street = "Dock Lane", model = "building_03", scale = 0.66, door = 6.6, parts = 22 },
	}
	-- 8. THE PROPS: trees { x, z, ground, model } (MapProps.Fall), benches { x, z, ground, facing x, z }; HALO GREEN's
	-- plaza and fountain, its two paths, THE RING (an upright ring astride AeroEast: centre x, z, the height of its middle,
	-- outer and inner radius, depth along the road, degrees a segment)
	ZH.trees = {
		{ 11824.49, -4241.04, -0.2, "Tree3" },
		{ 12829.36, -3889.11, -0.2, "Tree1" },
		{ 11652.85, -5275.23, -0.2, "Tree1" },
		{ 11713.74, -5232.87, -0.2, "Tree1" },
		{ 12076.76, -5868.64, -0.2, "Tree3" },
		{ 12538.12, -5531.49, -0.2, "Tree3" },
		{ 12230.2, -3351.58, -0.2, "Tree1" },
		{ 11819.92, -4098.03, -0.2, "Tree1" },
		{ 12370.62, -4690.95, -0.2, "Tree1" },
		{ 12435.66, -3655.6, -0.2, "Tree3" },
		{ 12327.78, -3544.81, -0.2, "Tree1" },
		{ 11646.36, -5918.13, -0.2, "Tree1" },
		{ 11866.17, -5811.19, -0.2, "Tree1" },
		{ 12049.42, -6072.96, -0.2, "Tree3" },
		{ 12076.68, -6058.5, -0.2, "Tree1" },
		{ 12706.25, -4217.48, -0.2, "Tree1" },
		{ 11739.52, -4835.88, -0.2, "Tree3" },
		{ 12381.98, -5526.52, -0.2, "Tree3" },
		{ 11956.71, -4782.75, -0.2, "Tree3" },
		{ 12802.71, -4305.16, -0.2, "Tree3" },
		{ 12132.54, -3353.03, -0.2, "Tree1" },
		{ 12047.35, -5926.36, -0.2, "Tree1" },
		{ 11810.68, -3609.89, -0.2, "Tree3" },
		{ 12236.22, -5787.56, -0.2, "Tree1" },
		{ 12380.31, -5592.39, -0.2, "Tree3" },
		{ 11959.26, -3213.41, -0.2, "Tree1" },
		{ 11643.93, -4047.49, -0.2, "Tree1" },
		{ 11704.55, -4054.76, -0.2, "Tree3" },
		{ 11758.05, -4135.84, -0.2, "Tree3" },
		{ 12717.03, -4835.37, -0.2, "Tree3" },
		{ 12427.28, -5674.74, -0.2, "Tree1" },
		{ 12482.93, -4864.07, -0.2, "Tree1" },
		{ 12710.64, -3738.31, -0.2, "Tree1" },
		{ 11676.57, -3155.86, -0.2, "Tree3" },
		{ 12711.02, -4050.35, -0.2, "Tree1" },
		{ 12427.98, -4474.52, -0.2, "Tree1" },
		{ 11762.27, -5005.96, -0.2, "Tree1" },
		{ 12098.83, -5532.41, -0.2, "Tree1" },
		{ 11896.94, -3650.54, -0.2, "Tree1" },
		{ 11811.17, -5471.99, -0.2, "Tree1" },
		{ 11908.38, -3805.98, -0.2, "Tree1" },
		{ 12691.91, -5116.88, -0.2, "Tree3" },
		{ 12206.51, -5903.48, -0.2, "Tree3" },
		{ 12403.34, -5055.68, -0.2, "Tree1" },
		{ 11620.56, -3803.58, -0.2, "Tree1" },
		{ 12301.57, -5897.85, -0.2, "Tree3" },
		{ 12770.33, -4045.03, -0.2, "Tree1" },
		{ 12411.54, -5732.71, -0.2, "Tree1" },
		{ 12497.84, -4837.26, -0.2, "Tree3" },
		{ 12777.95, -3875.77, -0.2, "Tree1" },
		{ 11929.21, -6005.8, -0.2, "Tree1" },
		{ 12683.78, -4337.57, -0.2, "Tree3" },
		{ 12355.96, -4662.18, -0.2, "Tree1" },
		{ 11790.34, -5029.67, -0.2, "Tree1" },
		{ 12575.26, -5567.78, -0.2, "Tree3" },
		{ 12596.75, -4938.71, -0.2, "Tree3" },
		{ 11881.94, -5481.84, -0.2, "Tree1" },
		{ 12573.2, -4056.3, -0.2, "Tree3" },
		{ 12343.92, -3412.88, -0.2, "Tree3" },
		{ 12632.32, -5372.12, -0.2, "Tree3" },
		{ 12522.42, -4414.77, -0.2, "Tree1" },
		{ 12800.6, -4081.93, -0.2, "Tree3" },
		{ 11735.73, -3146.75, -0.2, "Tree1" },
		{ 12413.46, -5083.72, -0.2, "Tree3" },
		{ 12097.39, -3512.12, -0.2, "Tree1" },
		{ 12553.08, -5091.62, -0.2, "Tree3" },
		{ 12317.68, -4662.99, -0.2, "Tree1" },
		{ 12654.89, -3958.1, -0.2, "Tree3" },
		{ 11881.47, -6033.98, -0.2, "Tree1" },
		{ 12497.67, -3496.7, -0.2, "Tree1" },
		{ 12293.29, -5596.73, -0.2, "Tree1" },
		{ 12800.33, -4334.46, -0.2, "Tree3" },
		{ 12708.77, -3653.88, -0.2, "Tree3" },
		{ 12654.57, -5108.73, -0.2, "Tree1" },
		{ 11811.56, -4053.79, -0.2, "Tree3" },
		{ 12594.75, -3937.1, -0.2, "Tree1" },
		{ 12235.74, -4630.41, -0.2, "Tree1" },
		{ 12682.93, -4784.1, -0.2, "Tree1" },
		{ 12182.15, -5946.85, -0.2, "Tree3" },
		{ 11588.9, -5309.46, -0.2, "Tree1" },
		{ 12743.11, -3973.76, -0.2, "Tree1" },
		{ 11622.6, -3944.65, -0.2, "Tree1" },
		{ 12576.88, -5260.49, -0.2, "Tree3" },
		{ 11681.94, -5029.28, -0.2, "Tree1" },
		{ 12122.85, -6099.61, -0.2, "Tree3" },
		{ 12405.8, -3466.02, -0.2, "Tree3" },
		{ 12129.22, -5483.91, -0.2, "Tree3" },
		{ 12288.44, -5673.98, -0.2, "Tree1" },
		{ 12216.98, -4463.59, -0.2, "Tree1" },
		{ 12454.87, -5426.71, -0.2, "Tree3" },
		{ 12177, -4644, 0.8, "Tree3" },
		{ 12207, -4644, 0.8, "Tree3" },
		{ 12369, -4491.5, 0.8, "Tree3" },
		{ 12399, -4491.5, 0.8, "Tree3" },
		{ 11785, -4491.5, 0.8, "Tree3" },
		{ 11815, -4491.5, 0.8, "Tree3" },
	}
	ZH.benches = {
		{ 12366.36, -4617.58, 0.8, -0.924, -0.383 },
		{ 12354.46, -4605.67, 0.8, -0.383, -0.924 },
		{ 12337.62, -4605.67, 0.8, 0.383, -0.924 },
		{ 12325.71, -4617.58, 0.8, 0.924, -0.383 },
		{ 12325.71, -4634.42, 0.8, 0.924, 0.383 },
		{ 12337.62, -4646.33, 0.8, 0.383, 0.924 },
		{ 12354.46, -4646.33, 0.8, -0.383, 0.924 },
		{ 12366.36, -4634.42, 0.8, -0.924, 0.383 },
		{ 12183, -4612, 0.8, 0, -1 },
		{ 12201, -4612, 0.8, 0, -1 },
		{ 12375, -4471.5, 0.8, 0, -1 },
		{ 12393, -4471.5, 0.8, 0, -1 },
		{ 11791, -4471.5, 0.8, 0, -1 },
		{ 11809, -4471.5, 0.8, 0, -1 },
		{ 12031.35, -4799.19, 2.26, -0.973, 0.229 },
		{ 12472.57, -4160.77, 2.45, 0.97, 0.244 },
		{ 12236.34, -5455.18, -1.09, 0.805, -0.593 },
		{ 11834.41, -3865.96, -1.27, -0.794, -0.608 },
		{ 12119.64, -5195.45, 3.8, 0.419, 0.908 },
		{ 12108.54, -3872.97, 3.8, 0.435, -0.901 },
	}
	ZH.plaza = { x = 12346.04, z = -4626, r = 26, top = 0.8 }
	ZH.fountain = { x = 12346.04, z = -4626, r = 10 }
	ZH.paths = {
		{ 12346.04, -4602, 12346.04, -4583.5, 8 },
		{ 12370.04, -4626, 12440.12, -4626, 8 },
	}
	ZH.ring = { x = 12288.04, z = -4544, hc = 22, rOut = 55, rIn = 49, depth = 8, step = 10 }
	ZH.green = { x0 = 12133.46, x1 = 12442.62, zn = -4669, zs = -4419 }
	-- 9. WHAT GOES (72_district_H.lua "clear" moves it to ServerStorage.MXRemoved.DistrictH; "netcut" comments the chains
	-- out of RoadNetwork's CITY2 block): City 2's road folders that go whole, the two it cuts (their pieces east of cutX),
	-- the old junctions (stop signs within 40 go; AeroEast's at C2JE stays), the lights' poles of the two old crossings,
	-- the 46 standing buildings (44 inside the edge, 2 of the 3 that straddle its west side: Cyan Way's gate meets their lots)
	ZH.goneChains = { "AeroEast", "Av9800N", "Av9800S", "St0E", "St1152E" }
	ZH.cutChains = { OuterN = "C2G9430_m550", OuterS = "C2G9430_1702" }
	ZH.cutX = 11478
	ZH.oldJunctions = { C2G10250_0 = { 12298, -5120 }, C2G10250_1152 = { 12298, -3968 }, C2G10250_576 = { 12298, -4544 }, C2G9800_0 = { 11848, -5120 }, C2G9800_1152 = { 11848, -3968 }, C2G9800_1702 = { 11848, -3418 }, C2G9800_576 = { 11848, -4544 }, C2G9800_m550 = { 11848, -5670 } }
	ZH.goneSignals = { "C2G9800_576", "C2G10250_576" }
	ZH.keepStop = { 12861, -4515 }
	ZH.goesBuildings = { "Outer_AeroEast_b8", "Outer_Av9800N_b4", "Outer_AeroEast_a8", "Outer_AeroEast_a7", "Outer_AeroEast_a5", "Outer_OuterS_b6", "Outer_OuterS_b5", "Outer_OuterS_b8", "Outer_OuterS_b11", "Outer_OuterS_b7", "Outer_OuterN_a37", "Outer_OuterN_a36", "Outer_OuterS_a14", "Outer_OuterS_a20", "Outer_OuterS_a23", "Outer_OuterS_b12", "Outer_Av9800N_b1", "Outer_Av9800N_a7", "Outer_Av9800N_a9", "Outer_Av9800N_a2", "Outer_Av9800N_b2", "Outer_Av9800N_b3", "Outer_Av9800N_a4", "Outer_AeroEast_b9", "Outer_AeroEast_b15", "Outer_AeroEast_b14", "Outer_OuterS_a8", "Outer_OuterS_a13", "Outer_OuterN_b25", "Outer_OuterN_b23", "Outer_OuterN_b24", "Outer_OuterN_b21", "Outer_OuterN_b22", "Outer_OuterN_a28", "Outer_OuterN_a24", "Outer_OuterN_b20", "Outer_OuterN_b19", "Outer_St1152E_b1", "Outer_Av9800N_b5", "Outer_Av9800S_b5", "Outer_Av9800S_b2", "Outer_Av9800S_b4", "Outer_Av9800S_b1", "Outer_Av9800S_a2", "Outer_Av9800S_a3", "Outer_Av9800S_a1" }
	ZH.straddlers = {
		{ "Outer_Radial2_a2", 11486.5, -5276.2, "nothing of the district needs its lot: it stays" },
		{ "Outer_OuterN_a24", 11609.2, -5556.6, "its lot meets HelixCyanN" },
		{ "Outer_OuterN_b19", 11620.1, -5808, "its lot meets HelixCyanN" },
	}
	-- UI/MapData's City 2 footprints of the buildings that go (exact items of the buildings line's --[[C2B]] piece)
	ZH.mapCut = { "{12092.8,-4385.4,216.8,233.2,0}", "{12458.5,-4428.1,108.6,147.8,0}", "{12643.7,-4429.2,121.4,145.6,0}", "{11936.7,-4652.8,98,133.6,0}", "{12080.2,-4651.1,95.6,130.2,0}", "{12423.4,-4643.7,183,115.4,0}", "{12681.5,-4647.5,195,123,0}", "{11609.2,-5556.6,166.4,154.8,0}", "{12066.5,-5530.1,193.2,207.8,0}", "{12207.9,-4969,199.6,108.2,90}", "{12212.3,-4700.5,183.4,99.4,90}", "{11620.1,-5808,189.6,204,0}", "{11854.6,-5789.8,155.8,167.6,0}", "{12072.8,-5788.2,176.6,164.4,0}", "{12380.1,-5688.9,170.2,183,56.2}", "{12428.5,-5364.6,203,189,90}", "{12380.7,-5043,93.4,93.4,90}", "{12384.9,-4909.3,101.8,101.8,90}", "{12206.8,-4185.5,110.4,110.4,90}", "{12207.2,-3855.2,109.6,109.6,90}", "{12220.1,-3655.4,154.8,83.8,90}", "{12097,-3496,155.2,84,180}", "{11697.5,-3495.9,132.6,83.8,180}", "{12387.5,-4179,107,107,90}", "{12367.3,-3990.8,112.6,66.6,90}", "{12377.2,-3808.2,159.4,86.4,90}", "{12374.6,-3611.2,149.8,81.2,90}", "{11906.9,-3346.3,120.4,71.4,180}", "{11670.6,-3327.5,201.2,109,180}", "{11923,-4824.4,131.6,78,-90}", "{11923.5,-5008.3,79,79,-90}", "{11922,-5226.5,140.4,76,-90}", "{11915.2,-5438.4,105.2,62.4,-90}", "{11731.6,-4691.9,172.8,160.8,-90}", "{11768.6,-4915,160.2,86.8,-90}", "{11773.8,-5102.6,128.8,76.4,-90}", "{11732.1,-5313.8,171.8,159.8,-90}", "{11769.1,-5483.5,85.8,85.8,-90}", "{11762,-4269.8,158.6,100,90}", "{11770.2,-4038.3,154.4,83.6,90}", "{11774.7,-3832.3,125.8,74.6,90}", "{11924.6,-4405.4,137,81.2,90}", "{11924.2,-4226.9,148.4,80.4,90}", "{11921.5,-3860.4,138.6,75,90}", "{11926,-3694.1,84,84,90}", "{12130.1,-4046.2,142.6,84.4,0}" }
	ZH.mapPieceCount = 175
	-- 10. THE BUDGET'S CIRCLES (within 1,024 of each: at most 12,500 parts and 165 lights)
	ZH.circles = {
		{ "THE RING", 12288.04, -4544 },
		{ "DOCK BRIDGE", 12025.91, -5337.42 },
		{ "LAB BRIDGE", 12250.67, -4851.25 },
		{ "CAPE BRIDGE", 12245.95, -4217.37 },
		{ "GARDEN BRIDGE", 12010.82, -3730.48 },
		{ "the north fork", 11674, -5670 },
		{ "the south fork", 11674, -3418 },
	}
	-- 11. THE GROUND (W.height asks this first): the district's own, on its voxel columns (4 studs: x = x0 + 4 i + 2, z =
	-- z0 + 4 k + 2), from tools/z5_gen.py: under every new deck its bed (the node - 1.4), under every sidewalk and 3 beyond
	-- it 1.0 under its top, under every building and court its pad; the banks 1 up for 2 across from them (cuttings first,
	-- then fills over them: where a bank meets a cutting the cutting's wall holds it, its 4-stud step inside the wall);
	-- elsewhere the plain's -0.2. Packed as Sea Fan's (layouts/south.lua, Z3.grid): per column of x its first z column
	-- (k0) and count (n); heights in tenths: a mark of 82 and two digits = the value + 1000, a mark of 81 and a digit = that
	-- many + 2 of no change, any other = the change + 40; materials as runs (G Grass, D Ground: a letter and the run - 1)
	ZH.grid = { x0 = 11452, z0 = -6180, nx = 364, nz = 780 }
	ZH.grid.k0 = { 0, 0, 0, 260, 258, 256, 254, 253, 251, 249, 248, 246, 244, 242, 241, 239, 237, 235, 234, 232, 230, 228, 227, 225, 223, 222, 220, 218, 216, 215, 213, 211, 209, 208, 206, 204, 202, 201, 199, 197, 196, 194, 192, 190, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 18, 19, 19, 19, 19, 19, 19, 19, 20, 20, 20, 20, 21, 21, 21, 21, 22, 22, 22, 22, 23, 23, 23, 24, 24, 24, 25, 25, 26, 26, 26, 27, 27, 28, 28, 29, 29, 30, 30, 31, 31, 32, 32, 33, 34, 34, 35, 35, 36, 37, 38, 38, 39, 40, 41, 41, 42, 43, 44, 45, 46, 46, 47, 48, 49, 50, 51, 52, 53, 55, 56, 57, 58, 59, 61, 62, 63, 65, 66, 67, 69, 71, 73, 74, 76, 78, 80, 82, 84, 85, 87, 89, 91, 93, 95, 97, 99, 101, 103, 105, 106, 108, 110, 112, 114, 116, 118, 120, 122, 124, 126, 127, 129, 131, 133, 135, 137, 139, 141, 143, 145, 147, 148, 150, 152, 154, 156, 158, 160, 162, 164, 166, 168, 169, 171, 173, 175, 177, 179, 181, 183, 185, 187, 189, 190, 192, 194, 196, 198, 200, 202, 204, 206, 208, 210, 211, 213, 215, 217, 219, 221, 223, 225, 227, 229, 231, 232, 234, 236, 238, 240, 242, 244, 246, 248, 250, 252, 254, 257, 259, 262, 265, 269, 273, 280, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
	ZH.grid.n = { 0, 0, 0, 298, 302, 306, 310, 312, 316, 320, 322, 326, 330, 334, 336, 340, 344, 348, 350, 354, 358, 362, 364, 368, 372, 374, 378, 382, 386, 388, 392, 396, 400, 402, 406, 410, 414, 416, 420, 424, 426, 430, 434, 438, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 744, 743, 743, 743, 743, 743, 743, 743, 742, 742, 742, 742, 741, 741, 741, 741, 740, 740, 740, 740, 739, 739, 739, 738, 738, 737, 737, 737, 736, 736, 736, 735, 735, 734, 734, 733, 733, 732, 732, 731, 731, 730, 730, 729, 729, 728, 728, 727, 727, 726, 726, 725, 724, 724, 723, 723, 722, 722, 721, 721, 720, 720, 719, 719, 718, 718, 717, 717, 716, 716, 715, 715, 714, 713, 713, 712, 712, 711, 711, 710, 710, 708, 708, 707, 707, 706, 706, 705, 704, 703, 703, 702, 701, 700, 699, 699, 697, 697, 696, 696, 694, 694, 693, 692, 691, 691, 689, 689, 687, 687, 686, 685, 684, 683, 682, 680, 680, 678, 678, 676, 676, 674, 674, 672, 671, 670, 669, 668, 667, 665, 664, 663, 662, 660, 659, 658, 656, 655, 653, 652, 650, 650, 648, 647, 645, 644, 642, 641, 639, 637, 635, 634, 632, 631, 628, 627, 625, 622, 621, 619, 617, 614, 612, 610, 608, 605, 603, 600, 598, 596, 594, 591, 589, 586, 584, 581, 579, 576, 573, 571, 569, 567, 564, 562, 559, 557, 554, 552, 549, 547, 544, 543, 540, 538, 535, 533, 530, 528, 525, 522, 520, 517, 516, 513, 511, 508, 506, 503, 501, 498, 496, 493, 491, 489, 487, 484, 481, 479, 476, 474, 471, 468, 466, 463, 461, 458, 456, 453, 450, 447, 445, 442, 439, 436, 433, 431, 428, 425, 422, 419, 416, 413, 410, 406, 403, 400, 398, 394, 391, 387, 384, 380, 376, 372, 369, 365, 361, 356, 351, 346, 341, 334, 326, 318, 305, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
	ZH.grid.h = "u,qt~t~t~t2u,qt~t~t~t6u,qt~t~t~t:u,qt~t~t~t>u,qt~t~t~t@u,qt~t~t~tDu,qt~t~t~tHu,qt~t~t~tJu,qt~t~t~tNu,qt~t~t~tRu,qt~t~t~tVu,qt~t~t~tXu,qt~t~t~t]u,qt~t~t~tau,qt~t~t~teu,qt~t~t~tgu,qt~t~t~tku,qt~t~t~tou,qt~t~t~tsu,qt~t~t~tuu,qt~t~t~tyu,qt~t~t~t}u,qt~t~t~t~Ju,qt~t~t~t~t%u,qt~t~t~t~t)u,qt~t~t~t~t-u,qt~t~t~t~t/u,qt~t~t~t~t3u,qt~t~t~t~t7u,qt~t~t~t~t;u,qt~t~t~t~t=u,qt~t~t~t~tAu,qt~t~t~t~tEu,qt~t~t~t~tIu,qt~t~t~t~tKu,qt~t~t~t~tOu,qt~t~t~t~tSu,qt~t~t~t~tUu,qt~t~t~t~tYu,qt~t~t~t~t^u,qt~t~t~t~tbu,qt~t)>t,Vt~t~t~t~t~tu>t,Vtau,qt~t)>t,Vt,KKMHHIt~t~t~t~t~tSGKKt$Kt'>t,Vtau,qt~t)>t,Vt-KJKPKKLKHGFFt~t~t~t~t~tDHGHIKKKKKKKt'Kt$>t,Vtau,qt~t)>t,Vt/KKJSKKLKt!HFEFIt~t~t~t~t~t;IEEKt'PKKKt(Kt#>t,Vtau,qt~t)>t,Vt0KKJTKLKt#NKJEFEGFt~t~t~t~t~t3IEEGKJKKKt(RJKt(Kt!>t,Vtau,qt~t)>t7KKJTt!KJKJVKKt%QKKLFDCCGt~t~t~t~t~t-FDEHJKKKKKKKt)FKt!Kt5Vtau,qt~t)>t9KKJOLKKMVKKt&SKKKKJCCCDHt~t~t~t~t~t(CBEt(RKKt$AKKKKKKt$Kt3Vtau,qt~t)>t:KKJQKLKKLJVt%SKLKt#MEDCCCt~t~t~t~t~t#FCBHKt+GKt#MKKKKKKt%Kt2Vtau,qt~t)>t:KJKQKLKKLt#NKQt!UKKt$OKHCCDCDt~t~t~t~t|CBCIJKKKt'DKKKKt%OKKKKt&Kt1Vtau,qt~t)>t;KKJSKKKLt$PKKLWKKt%QKKJDBAADt~t~t~t~twGBBCJKKKKKKt#@KKKKKKKKt&PKKKt&Kt1Vtau,qt~t)>t;KJKSKKKJLt#PLKKKLJVt%SKKKKA@AAEt~t~t~t~tsI@@Bt(RK>t%PKKJKKt&QJKKt&Kt0Vtau,qt~t(>t<KJKSKKKJLt$RKKLKt!MSt#SKLKt!IAA@AFt~t~t~t~tpB@@It(EKKt'PKKKKt&PKKKt&Kt1Vt`u,qt~t(>t<KJKSLJKJLt$RLKKKt#OKKOJUKKt#NDAAAAFt~t~t~t~tlDA@DKKt&CKKJKKt'QKKKt&PKKKt&Kt1Vt`u,qt~t(>t<KKJTKJKLt%SKKKKt$QKKKXKt%OLAA@AAGt~t~t~t~thG@@@KKKJKt#AKJKKKKKt'QKKJKt%PKKKt%Kt2Vt`u,qt~t'>t<KJKJTKJKLt%SKLJKt$QKLKKKVt%QLGAAA?@t~t~t~t~teIA@@FKJKKKKJ>t%PKKJKt'QKKKt%PKKKt%Kt3Vt_u,qt~t'>t<KKJSKKKJLt%SLKJKt$RKKKKKJLTt#RKKLD@>>>Ht~t~t~t~tbD>@BHt&FKt'PKKKt'QKKKt%PKKKt$Kt4Vt_u,qt~t&>t<KKJRKKKKLt%SKKKJKt$RKLKJKt!NRt#TKKKI>>?>Ct~t~t~t~t`@>>Ft'EKJKt'QKJKt&QKKKt$OKJKKKt#Kt5Vt^u,qt~t%I?t:KJKJPLKLKJLt%SKLJKt%SKKKKt$PKOJUKKt#B>>?>t~t~t~t~t^=>=t'CKJKKKt(QKKt&QJKKKt#NKKKKKJKt7Vt^u,qt~t#It!?t-Vt.DKLKKLKKKt$RKLKJKt%SLKJKt$QKKKWKKt#MC?>>?Et~t~t~t~t/IKtI:=?KKt%AKKKKJKKt'QKKt&PKKKKt!MKKKPRKt'Kt#>t-Vt^u,qt~t!It!?t-Vt2KKIKLt#PKKLKKKt%SKKKJKt$QLKKKWt%OF>?>>At~t~t~t~JHGHGHGHGt'MLLMLLNLt@6>AKJKKt!>t%PKKKt'PKKKt$OKKKKKKUt%RKt&Kt%>t-Vt]u,qt~JIt#?t-Vt0KJKJULKJBKKKLKKKKt%SKLt!Kt$RKKLKt!Vt$QI>>??=Ht~t~t~tyIEEEEGGIIIIt!IIJHt!IKLMLLNOOONMt:?>>CJKKKJK>t'PKKKt&PKKKt$OKKORKKt%QKKt$Kt'>t-Vt]u,qt~It#?JIt%Kt%Vt/KJKJSKKLKt%GKLKt%RLKKJKt%SKKKKt!MSt#RKK?>>==Ft~t~t~tuFDEEFIHt#IGt$IGt$IIJHt!INNOOOOQOt6<>=EGt$FJKt(QKJKt%PJKKKJMKRt#RKKt$PKKJKt!Kt)>t-Vt[u,qt~It#?It(Kt#UKt,LLLKKLKKLKKt&UK?t!OLKKKLt!Kt%TKKJKt#OQt!SKKKA><;=Ft~t~t.>t-Vt~tSICCCJIJIGt$Ft%Ft%IGt$IJIIJOPQQQQMt29=>Et%DKKKt)QKKt%OKKKKVt%QKKKt#OJKKLKt,>t-Vt[u,qt}It$>t*Kt!UKt0KOOLKKKt$SKKLt!CKKKLKKJKt%SKKKJKt#OLOt!UKKJB<<<<Ft~t~t->t-Vt~tQECCIHt!IJFt#>JIIJHt!IIJHt!IITt#IFt%KQQQQQRt/9;=Ht%CKJKKKt(PKKKt$OKPJRKt%QKJKKLOMt1>t-Vt[u,qt}It#>t+KJUt!Kt3LQQNKKLKKLKt%GKKKKt&TKKt!Kt$QKNJVKt#B<<=<Et~t~t,>t-Vt~tOEAFIJGt$=IIJHt!IIHt#IIHt#IIIIt!IRt%IJIPQQSSRt,:;<Ht%BJKKKJKKt'PKKJKt!NRt#RKt$OKLQOt6>t-VtZu,qt}It#>t,KUt!Kt6NQQPKLKKt(Kt%RKKLt!Kt%RKKKWKt$C<<<<Et~t~t+>t-Vt~tMG@FIt!IGJ?IJIIJGt#IIHt#IIHt!IJIHt!IJIIJHVJFt$NSTSSQt);;<FKt$@Ht#PKJKKt&OKKKKJVt$QJKKJMMQQt9>t-VtZu,qt|It$>t,Vt#Kt9PQRSIt%TKKK>t!QKKKKKJKt%RKKKKKVt$O><<=<Dt~t~t*>t-Vt~tKHAFIHt#=IJHt!IIJGt#IJGt#IIHt!IJIHt!IIJGt$Rt%IPSTSSPt&<;<DKJKt!>t'QJKKt%OKKJOSt%PKKNSPLt<>t,Vt#KItUu,qt|Ht#DDKt+Vt#Kt;MSTSNKKKLKKt!CKKKLKKt!Kt%SKKKJKJVt$P><<<<Dt~t~t)>t-Vt~tJBDJIGt!>JIJIHt!IJIGt#IJGt#IIHt!IJIHt!IIGt$IJIIUt!IIJRSSct%=;<BJKKJK>t)QKJKt$NKKPRJKt#OKP[t@>t+KUt#LHtUu,qt|Gt!EDt(Kt$Vt#Kt=NSSTPKKKKt$FKKKKKt'TKKJKt!MSt#QK<<<=<Ct~t~t(>t-Vt~tHI>It!IG@IIt!IIHt#IIIHt!IJIIIJIIIIJIIJHJIJIGt$IIHt#Rt$KUUht#>;<?KKDt!FKt)PKKJKt#NRt!QKKt!NQSStA>t+KUt#LHtUu,qt|FKEJCt%Kt&PPKt!Kt?OSSSSKt'IKKt'TKKt!Kt#OQt!RKJ<<<<:Et~t~t'>t-Vt~tGDDHt#>IIJHt!IIJHt!IIJIIUFt%Ft$IGJ?IIJIGt#IJGt$IITt$QUm?J;<=Gt$EJKKt)PKKJKJVt$QJKLTSStC@Ht)KJMRt!LHtUu,qt|FFt!Bt#Ft#Ot$QJPt!LtAOTVURFt%V?t'SKLt!Kt$PKOJSKKI<;:::It~t~t&>t-Vt~tF@HJHJ?IJIJIHt!IJIIIJUFt$IJGt#IGt#IGt#IFAIHt!IIHt#IJIIUt!IJMUUM<;Ht$CKKJKJKt'PJKKKVt$OKKRVTKtE?It'KJKMQt!PDtUu,qt{ICt#AJGt'NKJQJOJKLtCTVUVNKKKKKKJBFt!RKKKKt!Kt$QKNJTKKKF;9::=t~t~t&>t-Vt~tE@JHJH@Ht#IIHt#IITt!IJFt$IIIIJIIIIIJIHt!IFt$=JIHt!IJIHt#UJIJIUP;GJHt!DKJKJKKJKt&OKJKWKt$OMVUQtBNFt#@IJIt$KJKJOOJLOCtUu,qt{FFt#AGt)NJRt!NNtEOVUVTLKKKt#DKKKKKKt!Kt%RKKLUKKKJA:;::@t~t~t%>t-Vt~tCHBJHJ@HJHt#IJIIIVIGt#IJIIMMLKKKLIIHIIGFGFFFJIGt#FJ@Ht!IJGt$ISt$OEHt#CJKFOKJKKJKt%NKKPQKKt!MTVULtCOEt#DFIt&KJPJNJLPDHtTu,qt{CIt#>t+MSt!NNtGVVUVPLt%FKKKKt!Kt&SKKKVKKt#>::::Dt~t~t$>t-Vt~tBGEHJH@JHt!Ht#IITt!IJIIJNNMNMMt*IB>t#DDCGIJIGt#=JIHt#IJIIUt!Ht%@t&PKJKKt$NRt!QJKKPVUStENHHt!EKDt'Qt!MLRJEEtTu,qt{Bt$>t+MSt!MOtJiXWHt%HKKJKt'SKKKJKWt%::::;Gt~t~t#>t-Vt~tAFGJGJ?IJHt!Ht#UGt$IMPPNt.I>Bt$WDDCCBGGt#F@JHt!IJIHt!VIIt$@t(PKJKKt!LTt#PKJUWVNtFMODHJGt!Ct$Rt$NJSJGBtTu,qt{Bt#>t,LTt#RtKhXXMEt%Kt)TKKt!LJVt#NB:;::;t~t~t#>t-Vt~t@EIJIG@Ht!Ht$IUJIIJIQQMt0E>Ft%NZJCBBABDIIGt!?IIJIHt$Tt$@Ht$Lt$PKJKJKVt$OKWWXKtGLQKBHHt$Kt&KLTt#>tTu,qt{Bt#>t,Vt$RtJKXXWXPKKKKKAHt'TKKt!Lt!LTt#P=::::?t~t~t!>t-Vt~t?HFt#=JIHt!Ht!Tt#IJQRt2B=t(RWt!DBAB@BIHt#=IJHt%Tt!?It'Lt!OKKJKVKt#NKXXXtIKTt!AGt!Kt'KJVt#K<tTu,qt{Bt#>t)It!Vt$StLXXXWSKKKKJBFt$SKKKt!Lt$Vt#QH:::;:Bt~t~J>t-Vt~t?Dt!>t!IJGt$Rt$RPt3>At*UTt#EA@?@DIJIG@IIt$IJUJ>t)Lt!OKJPRJKt!PXXWtKVt#>KJIt$Lt$Vt$<tTu,qt{At!DDt,PJPt!StMWXXWVKKt#DKJKKKKKt#Lt$OQt!RKB:;::9Gt~t~>t-Vt~t>GGt!>t#IJIJRt$MSt3F>Et,YPt$C?@??GJGJ?It#It#It+LJNKQJQKJKQWXWtKLUt!K>t,Vt$<tSu,qt{@JEJCt,QJOt!TtNVXXYYHt$FJKKKKt#Lt%PKOJSKK=::98=t~t~>t-Vt~t=HJFJ@Ht$IJSJHJKRMt4=Bt-MZLt$I@?>=CHt#>JIt#It,LJNJRJPKJQZXVtLOSt#@Ht+Vt$<tSu,qt{?JFJBt#Ft%Nt!Rt!NJUtOVYZYXFt$GKKKt!Lt&QJKNJTKKH99988Et~t}>t-Vt~t<IJIFAJGt%Rt#MQt5>At/QXt&D>=>>It#=t$It,LJMQLJOKOZYXtMQQt#BFt+Vt#L:tSu,qt{?Ft!BJFt)MSt#MVtPYYZZVKCt#IKJLt(RJKKWJKKJ@8998;t~t}>t-Vt~t<It!=JIJGt#VIJINNt4F>Et1TUt&G>=>=GJI>t#It-LLRJLJOLZZZKtMTSEt!CEt+Vt#M9tSu,qt{>Gt!AGt*MSt#MVtPLZZYZUKKKJK?Kt(RKKJKKWt$89989Bt~t|>t-Vt~t;It!>JIJIJIJTt!IPKt4C=It3XQt'>=<;GIJ?t!It-LTt!LJNYZZOtNVRDt!DJDt)OQt#N8tSu,qt{;t#@Ht+Vt#LWtQOZZZYTKKKJK>t'RKKKJKKVt$B98998t~t|>t-Vt~t:KHJ?It!IJIJSt#Pt5?@t5LZMt'?;::t#?It.Vt#LMWYZStOYQJBJEt!Ct'PJPt!PH8tSu,qt{;t#?It+Vt$YtRSZYZZRKKt!BFt%SKJKKJKt!Vt#L98998@t~t{>t-Vt~t9LJGJ@Ht#IJRt!LNt4G>Dt7SVt':98Ct!HJ@t.Vt#LVZZVtP[PJAJGIt$BJRt$Nt!QG8tSu,qtzI<t#>t,VJIt!YKtRVZZZ]Nt$CKKKJKKKJKJKt#Vt#O@89899Gt~tz>t-Vt~t8MJIGAIHt$UJIJMt4D=Ht7UTt'B98;JHt!@t.Vt$TZZZtQ_Nt!@Ht$It'MJSJE8tRu,qtzI<t#>t(It$Vt!IVOtSZ[[][Gt$EKKKJKKt!Kt$NRt!PI89899=t~tQKKHtE>t-Vt~t8Mt!>IJIJHJKUIJLt4@?t7LVQt(:88DHt#@t-Vt$N[[ZNtPP^t$>t'It$LTt!D8tRu,qt{;t$>JIt'It!QJOJRStSP[[][VEt#FKKKJKt!Kt%OQt!QK?98999Dt~tGKLLLMKt$GBtE>t-Vt~t7NIt!>JIJIt!Tt!Kt3H>Ct7PVMt(D88:Ht#@t.Vt$X]ZTtQV[Gt#>t*IJVt#C8tRu,qt{;It!DDt#It'IRt!NOWtTW[][[QJCt!HKKt!Kt'PKOJRKH98998;t~tFUt*I@tE>t-Vt~t7OHJ>t#It!St!Kt2E?HGt7TUt*<87At$@Ht%Lt&Vt$P][[tR]VFt#>t,Vt#B8tRu,qt{<HJIECt$Et$Nt!Rt!ML[tTM[][[]JKKKJ?Kt)QJKNJTJK?98887Et~tEUt+?tE>t-Vt~t6PJG@IIt$UJIJIt1B>It7KWQt*G787It#@Ht(Lt$Vt$Z[]QtQN^REt!BFt,Vt#@:tQu,qt{>EJEJCIJFt(MSt#L^KtTT][[]VJKKK>t*RKJKLUJKH87877>t~tEUt+?tE>t-Vt~t5KOJG@JHt$VIJHt1>At8OVNt+@77>t$>t)Lt#TLt#R[]YtRT^NCt!CEt+Vt$<>tQu,qt{AAFt!BJFt*Vt$[OtU][[][PKKt!>t(SJKJKWJKt!<87787It~tDUt+?tE>t-Vt~t5Qt!=t!IJHKUt!Gt0F>Et9PYt,977Et#>t+Lt!TJLt![][PtRZ]JBt!EIDt*Vt#L7AtQu,qt{D>Ft!AJGt*KUt#VTtUR[[^^Yt$BKEt$SJKJKKJKVt#D77878At~tDUt+?tE>t-Vt~t5Qt!>JIt!IJTt!Gt/C=It;TUt*E778t!KJ>t+LJTt!LJS[]XtRL^Xt!AJFJICt(OQt#I7DtQu,qt{F;Gt#>t,VJIJP[tVZ^]^^Nt$DKJKKJKJKKt!KJVt#K87877:t~t*PQP9Ht5SLt*AHtD>t-Vt~t4RIJ?It#IJSJLEt/?@t>XQt)>77>t!CJFKt+LTt!LK[]]NtRT]SIJ@Gt#IBt&PJPt!OA6HtPu,qt{I7Ht#>t*IJPPJIJ^OtUS]^^][Et#FJKJKJKKt#Kt!Vt#M=87877Et~t&OQPKt!?Bt5QNt*CFtD>t-Vt~t4SHJ?It%Ut!Dt-G>Dt?KZNt(777DJDJEJKt#Kt'Vt#LT][WtRK]]KJIJ>It#It!It#IOt#P=7tQu,qt|8Ft#>t'It$PJOJIWVtUK^]^^]QDt#GKKJKt$Kt#MSt#H78787=t~t#NQQKt%F;t5NQt*EDtD>t-Vt~t3PNGJ@Ht$Vt!DIt-7HtAOZt'C777JEt!DJKt#Kt!Kt$Vt#N][]MtRS]XGt#>JIt!It#It!INt!QJ9:tQu,qt|:Dt#>t$It$It#Qt!NP^tVV^^]^ZJKAJIJKt$Kt%NRt!PI878787Ht~JZMt)9Ht4LSt*GBtD>t-Vt~t3UJI>JIHt!KUt!Ct.@?tBSVt&<77<Gt#CJKt#Kt!Kt!KVt$W]]UtS]]Lt#AGt%It#It!LJSJG6>tQu,qt|=At#>JIt$It#It!Rt#M^QtUO^]^]^PKKJK>Kt*PPt!QK<87878@tzKSEEJURt)@At5Ut+?tD>t-Vt~t2MRt!>It#ITt!HEt/<CtBWRt$H777@t#BJFt&PKt!KNRKJK^]^MtRS][Dt#BFt*IJVIt!C6AtPu,qt|A=t!IDDt!It!Et$MJSt#LWXtVZ^]^]ZJKJK>t+QJOJSJC787888txMRSMA<JOXt)F;t5Ut(HHJKKJIt!It#It!It!IHHt2>t-Vt~t2RMt!>t#IJSJLAt0H;FtAKYOt#@877Gt#AGt(Pt!KOQKJQ_^YtS[]TCt#CEt,VJIJ>7DtPu,qt|G7It!DCt#Et(LTt#R]MtUS]^]_^NKt!AGt)RJKMJTt!787871tvORRLt!I8FJ[Lt):Gt2KMPJLIt!It$It#IJIt$IIt%It$It!IJHt)>t-Vt~t2WHJ>t&Ut!@t1E:tBPYt#:77;t$>t*OJQt!QJW^_TtRR]]MIBJEIDt+Vt$:7GtPu,qt}9CJEJCIJFt*Vt#I]VtUK_^^_^Tt$CEt'St!KLUJKJ=7777+ttQRRt&?>JTSt)A@t,KNMNKt!It#IIt%It$IIt%Ht%It%IIt&It!It#>t-Vt~t2WHJ@Ht$Vt!BGt2A>t@RWt$667@t#>t+NJRt!PJ^^_OtQLZ[WJIAJFICt+Vt#I78tPu,qt}?=JEt!BIGt*VJIt!R]NtUZ^^_^^Ft#DJDt$SJKJKJKVJKJC677679tqSRPt(G8HNYt)G:t(ONNKJIt$It$IIt$I?It#It!It#It!It$IVt!Ht%It$It#>t-Vt~t1PRGJ@Ht#LTt!?t4=Bt>VSt$E676DJKJ>t,MSt!OP^^_tRW[ZMJI@Gt!IBt)Vt$B8>tPu,qt}D7JFt!AGt+IVJIt![XtUU^^_^_PDt!EKJKt!KJKJKt!KVt#H676774tnLRSNt+=@JZMt);Ft!KONOKIJIJIt$It#>JIt!It$It#It!It#IJIt%It#It!It!Ut$It#>t-Vt~t1VMIGAt#IJTJL=t4I;Et)KVH?t.NVOt%@767GJKJ>t!Kt)Vt#NU_^YtQRZ[TJIJI>IJIJAt'NRt$<7EtOu,qt~7CGt!@Ht)It!Pt!NJS[PtTP^^_^_VJCt!GJKJKJKt$KJVt$97767/tn]Ot-F7JSTt)BCPOLIt!IJIt!It!>t$It!It!It$It#IJIt$IIt%It$IIt%It$Ut!>t-Vt~t1ZIJ>t!It!SJMEAt5F:It'OVNJ<Ct,RVKt&<677t!CJFt!Kt%Kt#Vt#M[_^TtPMZ[ZIt#I>IJIJIJAt#QIJPt#I78tPu,qt~<=Ht#>t'It!It!Qt!MJ]YtTK^^_^_]KJAJHKJKt&Kt!Vt$?6776*tnTWt.<AMZt)IIt#IJIJIJ?JIJIt%It!IJIt%It#IJIt$IIt%It$IIt%It&It.Vt~t0KYt!>JIt#RMJAEt6B=t&SVt#H:Gt*UTt(776;JDt!Et#Kt$Kt#VKt!P^_^OtPX[ZSEt#>JIt!IJIJIJIJIOt#O=7?tPu,qt~B7Ht#>t%It!It!IJRt#LS]QtTY^_^_^PJKJ?t'Kt$MSt#D7676%tiST=DJL]Mt-D9JYNt%It#It$H?JIt!It!It$It$IIt%It#It!It#IIt%It#IJIt%It&It.Vt~t0OUt!>t%Ut!<It7>At$VSt%D;t(MVPt(F676?Et!Dt$DJQt!Kt#VKt!U__^tPSZ[ZIDt!AGt!It#IJIJIJINt!QH72tPu,qt~G7Ct#>t!It#It!EJNIJSt#K]ZKtST_^^_^VKt!K>t+NRt!OD7677u,qtgOUTK@9t!VUt.:CSTt$It$IJ>t!It!It!It!It%It#IJIt$It#It!It#IJIt%It!IJIt%It%It/Vt~t0RRt!>t%Vt!:t9:EJNVOt'@?t&QVLt)A767BFt!CJEt&PKt!OJQKJX__[tOOY[ZPICt!BFt$It$IJILt!RJ@79tPu,qt~J9>t$=t!It!Et&LTt#IRZWtSO_^___ZKt#>t+PPt!QG7767u,qteKUTOt#9@JN]Kt-B?QQLJIIt$>JIt#It!It!It!It%It#It#IJUt$IIt$Ht%It#>JIt!It$It%It/Vt~t0UQHJ@Ht#KUt!:t9G:PVKt)=Bt$TUt+=676Ct#BFt)PJPt!QJ]__XtNNYYXVJIBJDIEt&It$IKTJIJ97?tPu,qt~J@7t!IJ>It!IFt(KUJIJIXZRtRL_^____t$BFt)QJOt!RJ87767(tcQUSt%D9FJXSt-IIIt$HJ?It#It#It!It!It#It$IVt!Ht%It$IJIt$Ht%It$Ht%I>t&It/Vt~t0XOG@t&TJH<t:GMt+I:FJLVQt,8676Ht#>t*OJQt!PL_^_VtMNXYXYIJIAJEJCt+IVIt!D72tPu,qt~JG8At!DJCIJFt*Ut!IJLZZNtR^___^_Mt#CEt(Rt!NJSJK;7767#tbXTMt'>;JO]t+GKt!It#>It!It$It#It!It!It!Ut#It$IIt%It#It!It#IJIt$It#IIt$It%>JIt/Vt~t0]KJ>t%SJLD>tHE:PVMt,G6787t$>t+NRt!OO___StLMXYXYLIJI@GIJICt*Vt!IJ=69tPu,qt~t!=9IJEJBJIGt)IJPJOIJQZZtRZ_____TEt!Et!Ct%St!KJLUt!@776776Dt__Qt)H9BJYRt(IIt#It!>t!IJIt%It#It#IUJIt&It#It!IHLKt!?t2KLt!It#It$It#>t-Vt~t0_t!>t#IJVt!A@tIDPt.D6@E$t#>t,MSt!NS__^QtKLXYYXQFt!I>IIJIICt(KUt#H7,tPu,qt~t!F7BIFt!AGt(It!IJQt#MVZVtQX_^___YCt#FJKt#Kt!Kt#Wt#D776676@t_ft+B9HQZt'IIt$>t!It#IIt%It#IUt!It#It%HGMt*BGt:Kt#It#>t-Vt~t/K^t!>t%Vt!?At@KLMMKKHIt%LJIHGGIt%BEFFu+~t#>t,LTt#Y___NtJKXYYXTDt$>IIJIIJBt&MSt$?84tPu,qt~t#<8JFt!@Ht'IJIt!IRt$MZZRtPU_____]JBt!GKt!Kt#Kt#KVt#H666676=t^ft-;>J[Pt'Ht!>t$It#IJIt%Ut!IJIt$IJFFFHt!POt*DEtB>t-Vt~t/L^IJ?It$Vt!@@t8ONLLJLLLLLMMKKHt!It#LJIHGGIHHHHJHGFFu+}t#>t'Kt$Vt$]___KtINWVYXVJCt#>t!IJIJIIJBt!OIRt$G9+tPu,qt~t#D8AGt#>t&IJIJIt!ISt$QXXRtOS^_____Mt!@It!Kt'KJVt$676666;t^_Qt,F9DSXHMIt$H?It%It#It#IVJIt$It!GEEGt'MRt*FCtB>t-Vt~t/M^HJ@JHt!LTJL??t3LNNONONMLJLLLLLLNKKHt$IJLJIHGHHHHHHJHGEGu+yMJBFt(Kt#MSt#____tIQWVWVYIICt!BFt$IJIIJIIJIIQt#L<85tPu,qt~t$:8Ht#>t$IJIt!Et#MITt!IJRXYQtNP___^__QJKJ>t(Kt#Vt$9676668t^T[t-?BSQt!It!>t!IIt&It#IUt%It!HMJ?Ct*KTt*HAtB>t-Vt~t/N]JH@t%TJL??t.LPNLNNNNNNOOMLJLLLLLLMLKHt&KJIHGHHHHHHJHFFFu+yLCJEt)Kt!NJRJK____tHUVWVVWJIIBJDIEt&IIJIIJIOt#NC88>tOu,qt~t$B8@t$>t!IJIJEt'VJIJIJSYXQtMN^___`_SKt!>t,Vt#M9676666It^ZUt-Ht!IIJ?It#IIt&IJVJHt&IKt$E=t+Ut+?tB>t-Vt~t/N^t!>t%SMJ?>t+KPQQPNMNNNNNNOOMLJLLLLLLMLKHt&KJIHGHHHHHHJGGEGu+yEJIEt!Dt&Qt!OJQJL____tFLVVWVWVIIIIAFIIDt'IJIJIINt!PI985tPu,qt~t%89It#>It!IJEt)UJIJIJUXXQtLM______Ut#AGt+Vt#O:676666Ft^O[Ot*GKt#I>t!It$IIt%Ut#It#It)8t+Ut+?tB>t-Vt~t/O^t!>t%Vt!?=t(KPPQPPRPOMNNLMLLMLLKt$ULLLMLt!OLKt!KJIGHHHHHHHJGFFGu+tJIJDJEt(PJOKJP[Q__^tEPUWVWVVFt!II@GIICt)IJILJRIJ?89>tOu,qt~t%@8Bt#I>IJIFt)IJPt#MJVXXQtKM______Ut#BFt*OKPt!P<676666Ct$IHIKt#It!HIKMLKtJVYt(HKJIt#>It!It$IJIJVJIt%Ht,=Et*Ut+?tB>t-Vt~t/O^t!>t%Vt!B:t%MPOPPQPPPLLMt&WLMLKt&YLMLt%VLLMLJLHHHHHHJGFFu+vHIt!CFt!It#Kt#OPJKOpCY_^tCMTTTVWVUIEt#I>IIIICt*UIJIIG886tPu,qt~t%I89JIt!DCIJFt(IJIJQt$LWXWRtJL`_____ZEt#DDt)QJOt!Q>6766668HHGHFHIKt#It!HIKMLLKLLKKKMNNtAK[St&It#IJ>t!It!It$IJUt%IHBRt-C?t*Ut+?tB>t-Vt~t/M_KJ?It$Vt!E7t#QQRPOPLMLLLMLLKt'[MKt']LLt&XMLLt$SMJHIHEFu+vHIt!?JIt'KJMRt!Ku,TCF_^tAKTTTTTTWSICt$>JIIIIBt*VIJIJ<88?tOu,qt~t&A9?JIEJBJIGt'IJIJIJRt$KWVVVtIL______]Dt#EJCt'Rt!NJSJ?67666667DGHFHIKt!It!LKt#RMLLMLLt#QMLLMLKIt;R[Lt#HLIt#>It$It!It#Tt&DBCJZLt,H:t*TKt*@ItA>t-Vt~t/K_MJ@JHJLt!TLF7LQQQPt$Ot$YMLKt(_Kt(_Lt'[LLt%VLMLLJGu+tIt#?It)KJUt!Ku,hCCN^t@RTTTTTTTQIIBt#>t#IIIJAt(Vt#ID798HtOu,qt~t';9DJEt!AJGt&IJIJIJIJSt#IIVVVVNtGL_______JBt!FJKJAt#St!KJLJTJA676667667=HGHt!RMLLMLKt&YMLLt%VLMLLt#QLKHJIHEHt1XWt$It!>t#It#It#IVt!It!HBBFt#TRt-;Gt)QNt*?tB>t-Vt~t0_PHJ@Kt$SMHBQPt%Lt$Ot#^Lt)St!PLMKt#TJMSt%^Lt&YLLLt!u+tIt#?It*KUt#u,zCCCVt=LQQTTTTTSTLIIIAJDIEt$IIIJIBt$MSt%998?tOu,qt~t'F99IFt#@Ht%IJIJIFt!LJTJIJIISVWVQtFL_______KJAJHt'Kt$KUt!C766766u,&u,]u,,LMKt&YLMKt']LLt'[LLt%VLMLLIGGEEEIt,PXRJIJIJ?It#It$IJUt%FBAHt%OWt-AAt)OPt*?tB>t-Vt~t0]SJGAt#KJVt!Lt)Lt#Ot#St#RLLt$St#UKt#Tt#RLLt#SVt&]LKt!u+tIt#>t+KUt#u-0CCCCt;PRQQQRTTTTRFJIJI@FIIDt%IIJIIIIJIQt%?9:8ItOu,qt~t(@9>Ft#?It$IJIIFt&VIJIIJIQVVVUtEK___`___Mt!?It$Kt'VKt!E66u+wPGMPMLMLLt(^Lt(_Lt(^Lt&YLLLt#OGEECBt)UUPt#I>JIt%It#UJIt#EBAIt(]t-F<t)MRJHHHGHtG>t-Vt~t0ZVt!>t%Vt!Lt+Lt#Ot!St$Vt$St$Vt$Tt#UKt#St!QLMt#_Kt!u+st$>t,Vt#u-CCCCCCCEt5NQQQQQRQQTSTMDt#II=JIICt&IJIIIIJOt%C9::CtOu,qt~t)99CHt#>t!IJIJIFt'IJOt$MNVVVUNtCL_____^_Ot#>t*LJVt#u+tKt#Ot$ZMLt)`>MMLLLt#Tt!PLLLt!_Kt'[MKt$OJLGABAIt$PUUKIt!>JIJIt&IVt!It!KE9Gt*VPt-9ItW>t-Vt~t0YWt!>t%Vt!Lt&BLKt$QJOt#St$Vt$St$Vt#Tt$Vt#St#SMt#SVt!u+st$>t,Vt#u-VCCCCCCCEGGHGIt*NNNNNNPQQQQQQQSRIICt$=IIIJBt(IIIIJNt$G::9?tPu,qt~t)D99Gt$>IJIJIFt'IJIJPt%MVUUSVtBL_______Ot!K>JHt&Lt#Vu+st$Lt%Ot#_KJCLLMt$St#TLt$Tt#TLt#St!PPt$_Kt%OJLJHBABGJSWQt!IJ>t!It!It$Ut$IKt#>=t*QUt-?CtW>t-Vt~t0T]t!>t$KJUKJKt!>JLt$Ot#QJOt!St$Vt$St$Vt#Tt$Vt$St#Vt$SJOu+st$>t,Vt#u-iCCCCCCEEGGHGGGHIKJKKJKMNNNNNNORQQQQQQIIIBt$>JIIIIBt)IIIMt#OG9:::tPu,qt~t*>9<t$I>IJIFt'IJIJIJPt%KSTTS_tAM_______Ot#>t*u+st*Lt#Ot#St$UKt$St#Vt$Tt$Vt#St#SLKt!SVt&OJLt!IBBIWNt#I>t$It!It!Vt!IJIKt$G9Et)K[t+GDCHtW>t-Vt~t0N_Nt!?IJKt!UKJ?t'Lt#Ot!QJOt!St$Vt#St$Vt$Tt$Vt#St#Vt$St!u+st$>t,Vt#u-|CCCCCCEFGGGHGGGJKJKKJKMNNNNNNNQQQRQFJIIIAt!CEt#IIIIBt)IUJIIII::9:FtPu,qt~t*I99Bt!IJDCIJFt'IIJIJIJQt&MSTSgASt>M_______Ot#?It'u+st.Lt!Ot#St$Vt$St$Vt$Tt#Vt$St#Vt$SJNRt$OJLt$HKt#>t!It$It!Ut$HKt'@;t'KIJXNt'EDDItZ>t-Vt~t/MSSRIJ?t%V?t*Lt!Ot!QJOt!St$Vt#St$Vt$Tt$Vt#St$Vt#St!u+st$>t,Vt$u.+CCCCCFFGGGHGGGJKJKKJKLNNONNNNPQPIDt#II@FIIDt$IIIIBt(VIIJII<:::AtPu,qt~t+B::GIJIEBJIGt&IJIIJEt!LSt'NSTSTSRt<O______^Nt#?It$u+st,CKKt$QJOt#St$Vt$St#Vt$Tt$Vt#St#Vt$St!OJLJOOt!Lt$It!>t$It#IUt%It*8Ct&UNIESt#IDDEt_>t-Vt~t-NSRSJIJI?t&Kt+Lt!Ot!QOt!St$Vt#St$Vt$Tt$Vt#St$Vt#St#u+st#>t,Vt$u.>CCCCDEFHGGGHGGJKJKKKJLNNNNNNNMIIBt$I?GIIIDt%IIIIBt&Vt!IJI?9::=tQu,qt~t,>;:IIJEJAJGt%IJIIEt'Ut'OTSTSSQt:P_______MIt!@IIu+st,>KKt$Ot#QJOt!St$Vt$St$Vt#Tt$Vt#St$Vt#St#OJLt!TJLt$IJ>t&It!VIt#Ht,B9t&Yt#MGJEFEIt`>t-Vt~t,TUSt$It!>t%Kt+Lt!Ot!QJOJSt$Vt#St$Vt#Tt$Vt$St$Vt#St#u+st#>t,Vt$u.NECCCEEGGHGGHGGJKJKKKJLNNNNKGIIHIBt$>IIIIICt&IIIIICt!MSt%B9:9:ItPu,qt~t-<:;JIFt!@Ht$IJIJDt$It$Vt(PTSTQPOOKt6R_______LHt!@u+st+>t&Lt#Ot#QOt#St$Vt#St$Vt#Tt$Vt#St$Vt#St$OJLt#TLt#>It'IVt!IJH@SKt,:At$KXt*F@It]>t-Vt~t*NUVKt&KJ>t%Kt+Lt!Ot!QJOJSt$Vt#St$Vt#Tt$Vt$St$Vt#St#u+st#>t,Vt$u.Nt#CFEGGHGGGHGJKJKKKJKMIIIEJIII@t#BFt!IIIIBt'IIIIIIIQt%E;:9:DtPu,qt~t.9;<JFt#?It!IJIJDt#It(Vt(RRQOOOOOOOKt/GGF^_______KIu+st,>t*Lt!Ot!QJOt!St$Vt#St$Vt#Tt$Vt#St$Vt#St$OJLt%VJ>t!It&Ut$A@AXUt,D9Ht#OTt,EFEItY>t-Vt~t)RVRt(@JIt$Kt-LJOt!QJOJSt#Vt$St#Vt$Tt#Vt$St$Vt$St#u+st#>t,Vt$u.NHt$HIIIHIGGHt!HIIFIIIHCt$IH@JEIDt#IIIIBt(IIIIIOt%E<<:;?tQu,qt~t/7;=Gt$>t!IIJIEt!It+Vt#Ht#KOOOOOOOOLLMLLLLIJIIJIGGFGF[_______^u+st+>t-Lt#Ot!QOt!St$Vt#St$Vt#Tt$Vt#St$Vt#St$Ot!Lt*It#VJIt!G??GJN]Mt,=>t#TOt0FFEHtU>t-Vt~t(TXIt'Et$It#Kt-LJOt!QJOJSt#Vt$St!UKt#Tt$Vt$St$Vt#St$u+st#>t-Vt#u.Lt$IIIIICt!IIIIHDt!IIIIBt$I>HIIHDt$IIIAt(IIJIMt%E<;=;=tQu,qt~t05:?Ht$>IIJIEt!It-Tt(IIMOOOOLMLLLLLIJIIJIHFFGY_^____u+st,>t0Lt!Ot!QOt!St$Vt#St#Vt$Tt#Vt$St$Vt#St$Ot!Lt*It!Vt$D?AGt#VWt,F9Ft!XKt4HEEGtQ>t-Vt~t'WTt'Et7Lt!OJQJOt!St!TLt#St!SLKt#Tt!SLKt#St$Vt$St$u+st$>t,Vt#u.Lt$IIIAt%HIIBt$IHAt#AIHIHIIICt%IIIAt(IILt#PI@<<;<=tRu,qt~t12;?t$I>IIJEt!It/Tt&IIIJIKNLMLLLLLIJIIJIHFGV_____u+st+>t3Lt!Ot!QOt!St#Vt$St#Vt$Tt#Vt$St#Vt$St$Ot!Lt+IVt#KJLHA?@t!L]Ot+A=Gt!Yt9IEPFFEHtJ>t-Vt~t&XSt&DIt#Lt4LJOJOLJOJRKOMNt$`t'_LJELLKt#St#Vt$St%u+st$>t,Vt#u.BJTt!II@t&HIAt%I?JEIIEt!IIIIAt&IIIIBt'VIIIIIJ?;<<;=tRu,qt~t20;At!IJCCJIFt!It1Tt#IDt&IIIJLMKIJIIJIHGT__u+vGt,>t5Lt!Ot!QOt!St#Vt$St!Vt$Tt#Vt$St$Vt#St%Ot!Lt-UJKt#LNA>?FJTYt)D@At#NUt@GFEGtF>t-Vt~t%VQLLt$Ct'Lt2LJOOLt!OJ_Kt&^Lt&]MKt'`BLLLLt$St$Ou+st$>t,Vt#u.Bt!HJIIIMt%I?t#BIGIIIIHIEt!IIIIAt'IIIIBt%Vt!IIII><;<<<tSu,qt~t3-<CIJIDJICFt!It3TCt(IIIFt#IIIIGJIJIIFIt*>t8Lt!Ot!QOt!St!UKt#St!SMt$TJQMLt$St!UKt$St$Ot!Lt/Vt%LOE??@J]Qt&F@@It$SPtDHFAtC>t-Vt~t$UOLLKLt!>t$Ot$Lt0LMQt!LJOJ[LLt%ZMLt%ZLMKt%[LLt(St$OJu+st$>t,Vt#u.BHt#IIIHIIIFJIHIIIHFt!HIIICt#IJIIHBt'IIIIIIHRt%II<<;<<<tSu,qt~t4-=AIJDt!IBGJIt/Ht%IPt%IDt&IIEt$IIEIt)>t:Lt!OJQJOt!SJRLLt#`t'`Kt'SJQLMt$St$Ot#Lt0KUt#LJOK??@L[t$H@@Gt&WLtF;tC>t-Vt~t#TMLKLLL?t(Ot!Lt.KUt$LJOt!ZMLt#VLLLMt#UMLLMKt$YLLLt'_KBKt$u+st$>t,Vt$u.@t#IIIHIDt#IIHIIDt#IHIICt$IIIIAt'IIIIIIPt&I<;<;<<tTu,qt~t4<==>IJEJIJ?JIt-Ht'IIIIJSJCt'IDt%IDIt'>t=LJOJQt!OJRWt&^Lt&^LKt&^Lt(St#Ot#Lt2LLRJLJOJQ?@?MTt!@ADt(YtG;tC>t-Vt~t!RDt(St'Ot!Lt+Vt'LJOUMLLMJQLLMLLLMLMMLMNNLMLLMLLLLt%ZMLt%EJu+st$>t,Vt$u.@t#IIHICt$IIHICt$IIIHCt$IJIIHBt'IIIMt'F>=;<;<tTu,qt~t5><==HFJIt!?It-Ht&IJIIFt#IIQt$Ct'CJIt#@IIt>LJOJOLt!OJ_Kt%[LLt%ZLMKt%[MKt'`ALt$Lt4LJOOJLJOSLB?AME@Bt)MVtFH=tC>t-Vt~JLt,St%Ot!Lt*Vt'LJOSLLKIKJKJKJKLLMLMMMMMONONOONPPt#TLMLLLt'Eu+st#>t,Vt$u.@t#IIHBt%IIIHCt$IIIIBt$IJIIIAt(IKt&L@>>><<;tUu,qt~t6?==<FGIt$>t+Ht'IIEt%IIIJIGt!IIIIIJHIIIJIGIt@LMQt!LJOJ[LLt$XLMLt#UMLLMKt#WLLMKt%[MKt#Et8LJOOLJOJWLE@>>=t*QRtFCBtC>t-Vt~Lt.St%OJLt*Vt&LOLHIHHIIJKJKKJKLLMMLMMMNNONONOOPPPQPQPLLMKt&OJu+st#>t,Vt$u.@t#IHIBt%IIIAt&HIIBt%IJIHIICt%VIIIIIIIE>>>>>><ItTu,qt~t7A=<=AJIt$>t*Ht'IDt&IIIFt$IIIIGt!IIJIFIt?KUt$LJOJXLMLt#UMLLMNKJPMMMMLMLMLLMLKt#WMLLKt&Et5LJOJQJOJXLLH><==It(VMtF>GtC>t-Vt}KKt$ELKLt'St$OJLt+Vt#KEGHHHIHHIIJKJKJKLKLMMLMMNMNOONONPOQPQPQPQQQQIJOt%u+st#>t,Vt$u.@t#IHIBt%IIIAt&IIHBt%IJIIIIIHIISt#IIIII?>>>>>>?tVu,qt~t8C<==?It&>t(Ht&IJDt&IIEt%IIEt$IJIEJIt=Vt'LJOUMLLLOMOOOOOORUKEMMMKt)POLMLLMt&OJ@t4LJOJQJOt!]KLH<>==Ft'YtG;tD>t-Vt|HKLKt!>t%Vt%St$OJLt+Vt#D9GGIt.OSRRt!@IONOONOPOQPQPPQRQPRQPQNt$u+st#>t,Vt$u.@t#IHIBt%IIIAt&IIIHCt%IJHIIIIPt&IID>>>>>>>CtVu,qt~t9D=<=>It'>t&Ht&IDt&IJDt&IIEt$IJIEJIt;Vt(LOJRMNQPQPPPOOOOONVMAEt/NQQPIt!Ot#@t4Lt!OJQJOt!^Lt#=>==Ct&MONMtCI<tD>t-Vt{DLLKLK>t(Vt$St#OJLJT@t)Vt#;;t.PRSQt$I8CONOOOPOQPPQPQRQPRQPQQQQLJu+st#>t-Vt#u.@t#HIIBt%IIIIBt%IIIIBt&IIIIMt(I?>>>>>>;tXu,qt~t:F<>>>Et&?It%Ht&IDt&IJDt%IJDt&IDJIt9Vt*LOe=QQQPQQPPPOOKt!M]SCBBCt0PQQSKt#>t4Lt!OJQJOt!_Kt#M=>==@t)LONNt?DAtD>t-VtyIBLK=t#St)Vt#St#OLOJO@t)Vt#D8Dt+PSSPt'?8It!MPOPPQPQPRQPRQQPQQQQQQu+st$>t,Vt#u.@t#HIIBt&HIIBt&IHIIIDt%It*E?>>>>>>?tXu,qt~t;H>>?>@t%?t!It#Ht&IDt&IDt&IJDt&IDJIt7Vt+u,r667PRQQPQQQMt&V]t#EABBt/K^Tt#>t4Lt#OJQJOt!`t%P=>=?>Gt+KNRLt;@EtD>t-VtxGACt)St&Vt$SJOQt#O@t)Vt$:<t)QSRPt)H8@t%KPQPQPRQPRQQPQQQQQQu+st$>t,Vt#u.@t#HIIBt&HIIICt%IIHIIIIHIUJIIIIAt#MC@A@?>>>7tZu,qt~t=A>>@@Dt!?t%It!Ht$IIEt&IDt&IJDt&IDJIt4Vt+u-P66666JQRQQPOt(L]Tt%FBABIt,T]Lt#>t)VJ>t'Lt#Ot!QJOt!SVt$UH=?>=<Ft,Yt<;tE>t-VtwC>t-St%Vt#SMSt#OJL>t)Vt#C8Et&RRSOt,?8It%NRSS?NPQRPQPQQQQQQu+st$>t,Vt#u.@t!IIIIHDt%IHIIIDt$IIIIHPt&HIIIIIA@A@AA@>>;tZu,qt~t>E?97DJI?t%SJ@Ht$IIEt&IDt&IJDt&IIEJIt1Vt+u-w666666CRPRQt+T]Lt'HABAHt*]Vt#>t)Vt$>t#Lt$Ot#QOt!St!Vt#VLH?==;<Ft*LWt<;tE>t-Vt'LJNKGHHthC>t%HKKt'St$Vt#`t%OLJ>t)Vt$:<t$KZSNt.G8At#NSSRt!G8KRQQPQQQQQQQu+st$>t,Vt#u.@t!IIIIHIEt$IHIIIHFt$HLt)IIIGA@AA@A@AA4t]u,qt~t>H778t!>t&St#?It!IIIFt%IDt&IJDt&IIEJIt.Vt+u.N<6766666;QRMJVGBIt(^Ut*IBABFt'R^Mt#>t)Vt%@t&Ot#QJOt!St!RNt#ZKI=<;;<Gt)QRt;E@t9HIt&Lt!K>t-Vt)LJOJPMJHHIIFEIt^E<t%EKLKKt'St#Vt#^Lt#OLt#>t)Vt#B8Ft#L]Tt0>8JOSRRt%>8JPQPQQQQQQQu+st$>t,Vt$u.LJI?JFHIIIGt!IIHIOt&IHAt(IG@@AA@A@AAA<t]u,qt~t>C76>t!>t%UHt%CDJIIFt%IIEt%IJDt&IIEt!It+Vt+u.MKJ;6666666Ot#Q]MABAHt%S]Mt-BBAEt%[Wt#>t)Vt(EEOt%QJOt#St!SLKt![LLF;;<<<Gt(UNt0EOt)ADt4GFHKKLKKt'LJ?t-Vt*Lt!OJUMLLMHEEFFFFtXE<HKKt!AGt%Vt%St#UKt!]LKt#Qt#>t)Vt$9=t$V]t0G8OSQt'G8At#QQQQQQQQu+st#>t,Vt$u.LJII@t(II@t(IIIHIDt#IDCB@A@AA@A@<t_u,qt~t>@66Bt!>t%UHt&Ct!BIGt#IJIEt%IJIEt%IJIEt!It'Vt+u.BRJMKJ9667666<t$ZXt!IBABFt#[Wt0=9t$Q]Ot#>t)Vt)Et%QJOt#St$Vt#^Lt!E;<<<<Gt'Yt1>GJNOOKt$<It/IEDGHt!QLKKLKt)At-Vt+Lt!OJXLMLLt!LFFFFFHFDtRF;EKKLK>t)Vt$St!SMt!ZLLKDA]Nt#>t)Vt#B8Ft#M]St0DPt*>8t%LQQQQQu+st#>t,Vt$u.LJIIIAt'IIIAt'IIIIHIECDCDDBA@A@A@ADt_u,qt~t><66FJ?It%VIJHt$Ct&>JIIJIFt$IJIIFt%IIIIGt!It!Vt,u.AJKRt!MK8666666>t#P]Pt%BBAEQ^Nt/H8@t$YYt#>t)Vt,Lt$Ot#St$Vt$`t$E;<<<<Gt%KXt1;t&MONM;t-GDDGKt(UKLt%At8LJTt#LJOt![LMKt#RLJFFHEDCDDtNF<@LKLKK@t)Vt$SJPPt#YLK?AJ[Wt#>t)Vt$8>t$V]t<F8Bt%FLQQQu+st#>t,Vt#Ku.LJIIHICt&IIIHIDt&HGCDCDCDCDDCAA@A@Ct`u,qt~t>868HJ@Ht$Vt!PEFt!IJDt'Ct!BIIHt!IJIIIGt$IIIIJRt.u.>t!MJKRt!MK6666766?t#XZt(CBKXt0@8Ht#P]Pt#>t)Vt#AKVHt)Ot#St%Vt$`t$Q>;<<<=Ft$PSt0H=t4IEDEDKLKKKt)W?t#LJKt8Lt!OJPKJOt!_LKt%WLLLEDCDDDEDHtIG;=L>t(Tt&Vt#SMSt#VKGAGt!S]Mt#>t)Vt#A8Gt#M^Rt<=9t%F9QQQu+st#?It*KUt#u.FMLJIHIIIEt$IIIIHIIHFGGFECCDCDCDDCDCBA@Btbu,qt~t=G76=JG@JHt!LTt!USBBDHIJEt&Ct(Ct(Ct!It/u.>t&MSt#M6666666At!N^Qt*EOt08>t$XZt$>t(Vt$9DWXMEt$Ot%St&Vt#SJVt$S<;<><;Ft#TOt0DAt2BCEEIKKLKLKKt&GKLJLt%LJKt7Lt!OJQt!OJ_Mt&WMLLLJHDEDDDDFDEtEF<<At+Tt%Vt$_Kt#TECt%]Vt#>t)Vt$8>t$W[t<F8Bt$F6AQQu+tIt!?It*KUt#u.3LLKt#Kt#Kt!IFGGGFGGGFHFECCDCDCDDCDDBBItbu,qt~t=C76AJGAt#IJTJLY^DCDCDCGFt%IDt'IDt(IDJIt+u.>t)MSt#M6666666At!W[t<A8Gt#N]Rt#>t)Vt#C7FPXYRDt'St'Vt$SJOQt#VG<=<<;:Ht!Yt1?Ft/FCCBEt'UKLt!AKLKLKKKJLt%LJKt7LJOt!QJOt!UJMSt$ZMLKt#PDDDDFDCBAtBG;;Bt.Tt#UKt#^KKJQBIt&S]Mt#>t)Vt#A8Gt#N]Rt<<:t$F66I%CIt!BGIt(KMRt!Ku-|LLKt#Kt#Kt!IGFGGGFGGGGFFCCDCDDCDCDFteu,qt~t=@66Ft!>It$SMJ^^RCDCDCDCDCt#IIEt&IJDt'IIEt#It%u.JAGt+Vt#L8666666@JM]St<9=t$W[t$>t)Vt#:<t!PYXULLLLLK?t'Vt%St!RNt!XKE<<;::<t!Yt1;t.BCCBGLt*KKt%RLKKJLt%LJKt7Lt!OJQJOt!Ut#RLLt!^Mt%ULDEEDBBBBCFt?;:@t$GKLt)Tt!SLKt![LKODt)^Ut#>t)Vt#I8?t$W[t<E8Ct#D6699AJIJBGt!It$Kt!MRt!Ku-hMLt$Kt#Kt!IGFGGGGFGGGGEDCDCDDCFtgu,qt~t=>66HJ>t%Ut!N_^VJGCDCCDCDDFFFGIIGt$IJIIFt%IIHt!Ht!u.ASt#AGt+VJIt!;666666@JU^t<C8Et#M]St#>t)Vt#D8Dt#PYXYLKLLKJDDt#Vt&St#TLt!ZKLA;:9;:@JMONMt-I<t+FBCCBHKLKKt&GKKKLt&SLKt!Lt%LJKt6Lt!Ot!QOt!Ut#SLKt!_Lt&XLLHDBACBCBCBt<@:;t%ECt$Vt%Tt!RKMt!YLMIt*T]Lt#>t)Vt#@8Ht#O]Qt<<:t#C666?BGIICJGt(MMOJKMu-SMLt$Kt#Kt!IGGFGGGGFGGGFDDCDEtju,qt~t=<67IJ?It$Vt!R_^Qt$FCDCDDGFFFFFFGFFIIJIIIIIIt!u,X_____^__Ut#?It#Ct'OVIt!>666666?L]Tt<:<t$U]Kt#>t)Vt#<:t%QXYYNLKt#GLKt'St$Vt#]KKL;9;:;:Ct$LNONt)E@t)BBBDBIKLKKKLt#BKLKLKKJLt&TLt!Lt%LJKt6Lt!Ot!QOt!Ut$Vt#SKLTt$YLLLLFCBCBCBCD=t9C::GKt#>t(Vt$TJPPt!VLKNt+K]Ut#>t)Vt#I8?t$XZt<D8Dt!A666C@GJIJBJGt&MJRJKJMu-?MLt$Kt#Kt!IHFGFGGGGFGGFEEtlu,qt~t=:6:HJ?It$Vt!V__Lt'EDEFFFGFFFFFGIIIIIIIIII]__^__^_^_Yt$>JCt+YIJA666666>T]Lt;D8Dt#K^Tt#>t)Vt#E8Ct&QZYYOt-St%Vt#^LKJG:;:;::Ft'KNOOt%@Et'CAA@CGt&VKK>t$RKKLt!Lt%TKKt!Lt$LJKt6Lt!Ot!QOt!Ut$Vt$Tt!QOt#]LLKt#BCBCCDBB:t6F;:@KKLJ>t*Vt#TJVt#UKQt-T]Lt#>t)Vt#?8It#O]Qt<;;t!@666F>JGt!At)QLt!MLu-+MLt$Kt#Kt!IHFGGFGGGGItpu,qt~t<86<HJ@t!HLJTJKX_^t,FFFFGFFFGIIIIIIIIIIKW__^__^__]t!IJ>Dt-VJE666666<]Vt<<:t$T]Lt#>t)Vt#=9t(SZZZKt+St%Vt$`Kt#D:;:;:;Ht+NONL;t&CAAAAHt(IKLt&SKKKt!Lt%UKt!Lt$LJKt6Lt!Ot!QOt!Ut%Vt#Tt#TLt!^LLt$RFBCCCBA@A<t4:::KKKLK?t*Vt$`Kt#STt.L]Tt#>t)Vt#H8@t$PYSt;D8DJ>666JI=JGt#At&RKt!MJu,rLMLt%Kt!Kt!IHGFtvu,qt~t<66?JG@t%TJL[^Zt1FFGGIIIIIIIIIIKLR_^___^_^t#I:t/TI666666C]Mt;E8Ct$]Vt#>t)Vt#G8At)WZZYR@t'St'Vt$TVt#P;;:;:<;It3BBAAAFKKt&FKLKJLt&SLKt!Lt%UKt!Lt$LJKt5Lt!Ot#QOt!Ut%Vt#Tt#UKt#aKt%VLCDCAA@AA3t2=:;DK=t(St&Vt#^LKJPWt0U]Kt#>t)Vt#?8It$W[t<:<J=669It!;JGt$At!St$MJSu,^MLLVt~t&u,qt~t<46At!>t%VJI__Vt;IIIIKLKM_^_^_^^Mt!;t&>t#Tt!Lt#R866666JWt;DA;t$S]Mt#>t)Vt#>8t+ZZZZQLKLKL>t(Vt$TJVt$N:;:<;;<t1BAABABLKKKKt#CKKLKKKJLt&TLt!Lt%TLt!Lt$LKt6Lt!Ot!QJOt!Ut$Vt$Tt$Vt#UJVt$WLLMBA@AAAA@4t/?;;>At,St$Vt#]KKLXOt0L]Tt#>t)Vt#G8At$N]Rt;C7F;66=It!9t#Gt(Mt!UJoMT^Qt~t%u,qt~t<36Bt!>t%VJL__StC]^_^^]^SI=t#IJ?t'RNt#P<66666POt;<:t%[Wt#>t)Vt#H8@t+NZZZZPLKLt!>t&Vt%TJOQt#U@;;;;::@t.D?AAABILKKKLKJ>t#QKKLKt!Lt%TKKt!Lt$TKKJLt#LJKt5Lt!Ot!QJOt!Ut%Vt$Tt$Vt#Ut!Vt$ZLLLHAAAAA@AB3t,B:;;Bt.St#TLt!ZKLVTt2V]t$>t)Vt#>8t%W[t:AA>J876@t!I>JDt$Gt!Mt$Wt!X]_^Lt~t%u,qt~t<36Bt!>t$KUJN__QtCV^^^^^_VI?JHt!@t)PPt#D66666St;E8Ct$Q]Ot#>t)Vt#@8Ht,RZZZ[NLt#FLKKt(Tt#Vt#WK;<:::98Gt+G@@?@ADt&V?Kt&SKKKt!Lt%UKt!Lt#RLKKJLt!LKt5Lt!Ot#Qt!Ot!Ut%Vt#Tt%Vt#Ut#SMt![LLLt!GAAA@ACAA2t)I8:9@t$HKKt)St!RNt!XKS[t3M]St#>t)Vt#G8At$O]Qt6IBAAGJG767Dt#>t!Ct*ZIt!Z_^Zt~t%u,qt~t<26Ct!@Ht#LTJP__OtCP^^^_^^ZIAt!FBt+Vt!IG66667Pt;=9t%ZXt#>t)Vt$7?t.V[ZZ]t/Tt$TLt!YKG::9989=t*A?@@?Bt(IKJLt&SLKt!Lt%TLt!Lt#RKLKKKJLTt!At-Vt'FIJOLt!Ot!Ut%Vt$Tt%Vt#Ut#TLt#_LKt#PAA@BBA@@>7t'?98:t$DLBt$Vt&SJVt#VO[Qt4V]t$>t)Vt#=9t%XZt4IAABGt#C67=Bt#>t$Ct%PJVIt#^_^Ut~t%u,qt~t<26EH@t&TLO__NtD^^_^^_^Bt#DDt+UJIJI77667FQt9G8At$P]Pt#>t)Vt#A8Gt.KZ[[[[Dt,Tt$UKt#[KK@9899:9Bt'D@?@@?HKt&FKKLt!Lt&TKKt!Lt$TKKJLt!PKLKLWKt%At-Vt*Lt!Ot!TKt$Vt$Tt%Vt$Ut$Vt#`Lt%UE@BBA????@;t$E999Dt$>t(Vt$SVt$T[Xt5N]Rt#>t)Vt#F8Bt$O]Qt1HABAHt%>76CAt!ECt,Vt#M^_^Pt~t$u,qt~t<u,DFJ>t%SJMO__MtDW_^^_^^Ht#>t&Ct%[IIJI>67676KSRt7>8t%XZt$>t(Vt$9=t0P[[[]WL?t(Tt&Vt$^KKH999:999Ht$H?@@?@AKKKKt#CKKKLKKt!Lt%SLKt!Lt#RKLKJLJNRt$WKt%At-Vt(Lt#Ot!_L?JQMLt%Tt%Vt$Ut$Vt#TKVt$VLJCA@?>@@?@??t!:99<KKt!>t*Vt$`t#QW[Nt6W[t$>t)Vt#=9t%YYt0?AAIt':67I?t!GIBt+Vt#Q_^_Kt~t$u,qt~t<u,DGJ=t%Vt!Q__KtDR^^_^^_Mt#>t$Ct*WIE676769NRRSKt3H8@t$N^Qt#>t)Vt#C7Ft1W[[[[UKLK9t!Tt)Vt#_Kt#B9:999:<t#@@@@?@FKKKLKt!>t#RKKKKt!Lt%TKKJLt#QLKKLWt&UKLt$L?t-Vt&Lt#Ot#]LMt#HLt$Tt%Vt$Ut%Vt#Ut!Vt$YLLF@>@?@?@@?AA??>*KKKK>t*Vt$^KKJV]Ut7N]Rt#>t)Vt#E8Ct$P]Pt/A8Gt'I66=JI>JHJ@t*Vt$W^^Zt~t$u,qt~t<u,DGJ>t%Vt!P__KtDL_^^^_^St#>t!Ct-UI876767GJLSRRMt1@8Ht$W[t$>t(Vt$:<t2L[[[][QKLKL>t)Vt$SVt#M9:99:9:AG>>@@@?KKKKLKK?t'SLKt!Lt%SLKJLt!OLKNJVLt%SLKKKJLKJ>t-Vt%NLKt#VLLMLLt(Tt%Vt%Ut%Vt#Ut!QLMt![KLLI?@?@@?@@A@?>u,*KKK:t&St&Vt#[KKP][Lt8XZt$>t)Vt#<:t%YYt08>t'D67CJI<t#I?t(OQt#K^]^Tt~t$u,qt~t<u,FEJ>t%Vt!P__KtEZ^_^^^Yt$>Ct*IKt#R?67767Bt#KRSVt/I8?t$M]St#>t)Vt#D8Dt3S[[[]]LLKt!DDt&Vt$SJVt#QA99:9::::9;??Bt(KKt'TKKt!Lt$SKKKLJNRt$VKKt#QLKLNKt$>t-Vt(NQPLMLLLLt&]MK>t!UKt%Ut%Vt$Ut#TLt!]LLKt!D@?@?@A@@>>u,(K>t*St$TKKJYKKZ^Tt;it#>t)Vt#E8Ct$Q]Ot/@8Ht&?77IIJ:t%>t&RIOt#U[]]Mt~t#u,qt~t;!Ct!?It!KJUJO__LtET_^_^_^t!IJ8t&>t#TJIMt#L67676>t$M^Rt/A8Gt$U^t$>t)Vt#<:t5Y]][]XKt#FKK@JVt'SJNRt#S9:9:::999986t&GKKKJLt'TLt!Lt$RLKKKWt%TKLKt!PNPKt'>t-Vt+OPQRMKt$YLLLKt!HLt%Ut&Vt#Ut$UKt!^LLt#PE@?@@@@?>u,!Et%EOt&St#RNt!WKT]]Lt:XZt$>t)Vt#<:t%ZXt/I8?t&88>JIJI9t(IIJIMt#PW]]Vt~t$u,qt~t;#DHJ@t%TLM__LtEP^_^^^^OIJI:t$>t'QOt#N976769t$V]t09=t$L]Tt#>t)Vt#E8Ct5P][]]]Pt$IKt)St!PPt#VB9:::9989u,&Kt&EKKKLt!Lt&TKKJLt#PLKKLWKt$RKLKNRPKt*>t-Vt.QSRSPLLLMLLt)Ut&Vt$Ut$Vt$aKt$SI?@@A?>>u+zt!Et(Ot#St!Vt#UM]^Ut;P]Pt#>t)Vt#D8Dt$Q]Ot/@8Ht$C89Dt#>IDt*IKt!SI^]^Mt~t#u,qt~t;%BJH@t%VJL__MtEK^^^]^]UJI;t$>t)Vt#IC77777Et!L]Tt/B8Ft$T]Lt#>t)Vt#=9t7X]]]]]Gt-St#SKLt!XK::99988u,$KKKt#BKKKKLKKt!Lt%SKKKJLt!PPt!UKKKt!PLKRSOt->t-Vt0PRSRSPLMKt(TKt%Vt$Ut%Vt#Tt!Wt$VL@A@>>u+yKEt$Ct$Qt!Ot!SJVt#SX]]Mt<YYt$>t(Vt$;;t$S^Lt/I8?t$<7BCt#>t!Ct,UIQ]]Xt~t#u,qt~t<u,Dt!>t%Vt!__NtFW^]]]]]JI=JIJ?t+VIIJI88787=t!T^Kt/:<t%]Vt#>t)Vt#G/t8O]]]]]ZK?t)St%UKt#ZKD99888u+{OKKKKJ>t%SKKKt!Lt$RKLKJLJVt$TLKKJNQRRNt/>t-Vt2NSRTSSMt%[LLLBFJTLt&Ut%Vt#Tt!PQt#XLLD?>>u+yFt#Ct'Qt!Ot!_Kt#W]]Wt=P]Pt#>t)Vt#D8Dt#K]Ut0?8It!G89IAt!DDt$Ct)WJIW]]Pt~t#u,qt~t;u,Dt!>t%VJK[_Pt9DHRt*O]]]]]]QI?JGJAt*IVIIIIB78787HK]Ut/D;At$S]Mt#>t)Vt#>8t9X]]]]^SKLK9t$St'Vt#[KKK:88u+{JMKKKK?Kt'SKLt#Lt#QLKKKXt%RLKKOTRRLt1>t-Vt4MTSTTTSLLMLLLKt!GLKt%Ut&Vt#Tt#SNt!YLLLF>u+yFJHJEt)Qt!OJ]KKKN[]^Nt>YYt#>t)Vt$:<t$T]Lt/H8@t!@7CI?t!ECt'Ct#OUJIJI^]Zt~t#u,qt~t;u,Dt!>t$KUJLW_St8I:HQVt*X]]]]^W@t#ECt%Dt(VII:8787@S]Mt/G8At$[Wt#>t)Vt#H8@t9O]]^]]]MLKKK>t)Vt$^KKJB8u+wJIt$IKKKt'SLKt!Lt#QKKKXKKt$RKPTTSKt3>t-Vt6NUTTTTTNLLLt*Ut&Vt$Tt#TLKt!^KLJIu+uJHt!EEt%Ot#QJOt![KKV^]Yt?Q]Ot#>t)Vt#C8Et#L]Tt0?7t!8:II>JHIAt,UJIIQ]]Rt~t#u,qt~t;u,EIJ?It!LJTJLU_Ut+IKt+=Dt!MUOt(O]]^]]]Dt#CEt$Dt+SC78788[Wt0>8t$Q]Ot#>t)Vt#@7It:X^]^]]WLKt!CEt'Vt%`t#Lu+wIHt$IKKKJLt'TKKJLt#PKOJUKKKt!PPTTTMt5>t-Vt8QTUTTUUNKt(SLt&Vt$Tt$VKt#_Lt!u+uHt#DFt(Ot!QJOJYKM^^^Qt@ZXt#>t)Vt$:<t$U]Kt.EA:JD7CII<t!II@t*Vt#IW]]t~t#u,qt~t;u,FHJ@t$KSMJQ_Xt*>DVPt)A@t%TSt(Y]]]^]Lt#AGt!Dt)IKt#P;8779]Nt/H8@t$ZXt#>t)Vt#I8?t;P^]^]]^Ot$FBt%Vt%SVt#u+tJIt$HKKKJLt!Lt%SKKKJLJNRt#TLKKMQTTTOt7>t-Vt:TTUUTVUPDt$]LL?t%Vt%Tt$Wt$`Kt!u+st$@t!HJLt%OJQJOJWKV^]^Kt@Q]Ot#>t)Vt#B8Ft#L]Tt,DBACt!;;IJII;t#I?t)Vt$^^Tt~t#u,qt~t:#GHAt%Vt!O_Zt)B?t!STt'E<t'PVKt&P]^]]]YFt#>JDt(IIIMt$I7879Xt0@8Ht#P]Pt#>t)Vt#A8Gt<[]^]^^[Et#HKKt)St!VJu+tIt%FKKKLt!Lt!Lt$RKLKJLVt$RLKKRUTTRt9>t-Vt;MUUUUVVUNLLLLMKJDLLLt&Tt%Wt$TVt!u+st#@JHt&Lt!OJOLJOUL^^^WtB[Wt#>t)Vt$9=t$V]t*DAADt#B:Dt!IJ9t%>t&OQt$S]]Mt~t!u,qt~t;u,Gt!>JKt#Vt!^_Kt'G:t$OUMt%9Ht(LVOt&Z]]^]]Kt#>JDt%>t%PPt#I?888IQt.I8?t$XZt#>t)Vt$9=t=S^]^^^^RBt-St#Vu+st%CHt$SKt!LJLt$QLKKKWKt$RKOUUVUt;>t-Vt=RUVVUVUVLMLLt$IKt%Tt&Wt#Tt!Vu+st$>t)Lt!OOLJOSU^^dtCR]Nt#>t)Vt#B8Ft#M]St'CABDt%8ECt#>IEt%>t$QIPt#L[[Vt~t#u,qt~t;!t!>t%VJKX^Pt';Ft&VQt#>Ct+STt%Q^]]]]Tt#I9t$>t(Vt!IIH9989GRRt,A8Gt#N^Qt#>t)Vt#B8Ft=L^]^^^^[K?t+St$u+st%AHt#Lt#Tt!LJLt#PLKMJVLt#PKVUVUPt<>t-Vt>MUVVUVVVTLKt*Tt&Wt$Tt#u+st$>t*LJOOLJOR^^ptE[Wt#>t)Vt$8>t$V]t%BBAEt&@@@t#CEt!Dt&IJIIMt$XZZLt~t!u,qt~t:!t!>t$KUJLS^Tt&?Bt(RUJB?t-OVLt$[]^^][JIIJ:t#>t*UIIIID9989DRSRKt)9=t$W[t$>t(Vt$:<t?W^^^^^]SKK;t'St%u+st%?JIKt$Lt!TJLJLt#PKOJTLKKJNRVUVUKt=>t-Vt@TUVUWVVWNt(Tt(Wt$Tt!u+st$>t+LJTt!LOX_^itES]Mt#>t)Vt#A8Gt#N]Rt!BAAFt'G<H?t#DDt#Dt'IJKt#Q[[Qt~t#u,qt~t:!t!?It!KKTJLN_Xt%C>t*NU;t/KVPt#S^]]][RII;t!II@t)Dt!XHII@9989GMRRSLt&B8Ft#M]St#>t)Vt#D8Dt?P^^^^^]]KLKK?t*u+st%>t&Kt!LJSKJLJLt!OQt!TKKKQVUUVQt?>t-VtAOUWVVWWVWMLLLLLL?t'Wt$Tt#u+st$>t,LTt!Lu,F<Vu,qtG]Vt#>t)Vt$8>t$W[ABAFt)=GI=t!GIBt$Dt*TIS[Wt~t#u,qt~t:'Et!@t%VKJ]^t$G:t?RUt!L][][[ZII=JHJ@t'Dt(SI;998=t!KSRRNt$:<t$U^t$>t)Vt#;;tA]^^^_^^RKKt!>t(u+st%>t(Kt!LJSKLJLJVt$SKKVWVUVLt@>t-VtCWVVWWWWWRLLLLLKJDCJWt'Tt#u+st$>t,Vt#Lu,T<OptGS]Mt#>t)Vt#@8Ht#MQCGt*EBIH<JIIIAt&Dt&WIIK[[Lt~t#u,qt~t9,BHJ@t!Kt!Vt!V^Pt#<Et@NWLJT[[[ZZSI?t!FBt%Dt,M9998Dt$RSROJD8Dt#L]Tt#>t)Vt#E8CtAV^^^^^]]t$BFt&u+st%>t*KJLJRLJLKWt$QKOWVWWStB>t-VtDSWWWWWVWWNLKLt#GLKt&Tt$u+st#>t-Vt#Lu,c<G^VtFK]Ut#>t)Vt#I8?t1?IIII;t!I?t*IUJIIIT[Rt~t#u,qt~t92<JK>t%Vt!P^Vt!@AtAMZt#Z[ZZ[[K@t!DDt$Dt&IIIMt$F999:It%QRSA;t$T]Lt#>t)Vt#=9tCd^]^^^^Ot$CEt$u+st%>t,KLJQLKKWKKt#PTVWWWPtC>t-VtEPWWWWWWXWRLt,Tt$u+st$>t-Vt#u-!<<>_PtGT]Lt#>t)Vt#@8Ht/EDt!IH:t#>t+VIIt![Yt~t$u,qt~t9%t!>t%KUJL[]JD=tBYNt#OZ[Z[[TBt#>t#Dt&IIIHIPt!IIA:::=t'OGHt$^Ut#>t)Vt#G7BtDp^^^^^ZEt#Ct$u+st%>t-KJLQKLLUKKKJPWVWWVNtD>t-VtFNWWWWWXWXXGt)Tt&u+st$>t,Vt$u-1<<<WtHK]Ut#>t)Vt#I8?t.GBt$=Dt$>t)Vt#IT[Nt~t#u,qt~t9*Et!>t#LJTLKT^M:ItATSt%TZ[[[ZGt#@HJDt%>t&VJIIIH@;::@t,S]Mt#>t)Vt#>8tEj^^^]^^NEt!EHt!u+st%>t.KJLPNJLTKKKSWWWVWKtE>t-VtGKWWXXWWYXXOBt%SKt'u+st#>t-Vt$u-?<<<ItIU]Kt#>t)Vt#?8It-I@t#=t!Dt$>t'Vt$L]Tt~t$u,qt~t91>t!?Kt#KSMJM^HEtAPWt'Y[[[ZRt$>JDt$>t(UIIHII?;::Ct+[Wt#>t)Vt#H8@tFu-?^^]^^UJEt!EJu+st%>t/KLNOKJLSKKVXXWVUtG>t-VtIWXWWXXXXYRLLLLLK>t&u+st$>t-Vt#u-[<<<<<ItHL]Tt#>t)Vt#H8@t+MHI?t!DCt!Dt&I?JRIIPt$W[t~t$u,qt~t888IJ@t!Kt#VKJWKtALZKt'N[[[Z[Lt#I9t$>t(IIEJWIHI?:;:Ft)Q^Nt#>t)Vt#@7ItGu-K^]^^^It!EEu+st%>t0KLSJKLQKLXXXXWRtH>t-VtJVWXXXXXXXWLKLLt!CJEJOJu+st$>t,Vt$u-j<<<<<<ItHU]Kt#>t)Vt#?8It)OIIH>JGHBt#Dt'IIIMt$SZOt~t$u,qt~t8@7DHJAt#KJVt!O^AIt?XOt)T[Z[[Wt!II:t!II@t'Ct(P?:;:It(ZXt#>t)Vt#I8?tGh^^^^^^QHt!u+st%>t1LTt!KLPOXWXXXQtI>t-VtKTXXXYXXXXYMLt$Ct$u+st#>t-Vt$u-y<<<<<<<HtGL]Tt#>t)Vt#G8At'OLJHII<III@t$Dt'IKt$RYQt~t$u,qt~t7G8=t!>Kt$KUJKYY>Et=STt+ZZ[][PIIH<JII@t&Ct%IKt%B:;<t'P]Pt#>t)Vt#A8GtFN^^^^^^^Wt!u+st%>t1KUt#KPUTXXXXPtJ>t-VtLTXXXXXYYXXOt%Et!u+st$>t-Vt#u.8<<<<<<<<>FtGV]t$>t)Vt#>8t&TMDt!HI;JII?t&Dt)RIXSt~t%u,qt~t8<7t#>t$KUJLP]Q@At;OXt,O[[[ZYJII=JGIBt%Ct%IIIMt$HA<<<t&XZt#>t)Vt$9=tH[^^^^^^^Ju+st%>t1Vt%Ms<XWXXPtK>t-VtMTXXXYYXXXYNt%EJu+st$>t,Vt$u.F<<<<<<<>>=CtFM]St#>t)Vt#G8At#NVJAt$<Ft!I>t(Dt%VIISUt~t%u,qt~t7C8Bt!?It!Lt!VKJYYJE>Ht8KYMt-VZZYYVHI?t!ECt$Ct%IIIHIPt!IHIC<<<t$O]Qt#>t)Vt#B8FtHT^^^^_^^u+st%>t1Vt%Lu,Z7DXXXOtL>t-VtNSYYYXWYYXXSJEt#Eu+st#>t-Vt$u.NC;<<<==>=>>?tFV]t$>t)Vt#=9t!TTHI@t#>JDt#I>t*UIIIHOWt~t%u,qt~t8:9t!?JKt#KVt!O[RJI>Dt9VQt-ZYXYYRI@t!CEt#Ct%>t%MSIHIHIG<<<It!W[t$>t(Vt$:<tIN^^^^^^u+st%>t1Vt%Ku,t77MWXOtM>t-VtOTYYWYYXXXWVHt#u+st$>t-Vt#u.Nt!C<<<=>=>>>?>FtDN]Rt#>t)Vt#F8ISPII=t#CEJDt$=t)WIIIIIZt~t&u,qt~t7C8CIJ@t!Kt#VJKV[t#A@t9RUt,MXXYYYNBt#>t#Ct$>t'IUH;JUHI==<HM]St#>t)Vt#D8DtIH^^^^^u+st%>t1Vt&u-1777SYNtN>t-VtPUXXYYWXXXXVt!Hu+st$>t,Vt$u.Mt!KC<=>>=>>?>??@tDW[t$>t)Vt#=QKIHI<t!FBt#Dt$=t'Wt#IITMt~t%u,qt~t8:;t!>Kt%VJLK[Tt#ECEHt7MVNt+MYYYYYDt$>JCt$>t'Ct$HJLJOA<<T]t$>t)Vt#;;tHI>O^^^^u+st%>t1Vt&u-J777:YNtO>t-VtQUYXXXXXXXXVt!u+st$>t,Vt$u.Jt!MJE>>=>>>???>??FtBN]Rt#>t)Vt#IGJIHI;JIHAt$Dt%H?t!PQt%POt~t&u,qt~t7C8DKJ>t$LJTLKR[Lt$I>Dt8URt+OYYYYUFt$=Dt#>t'Ct!Ht(I=LTt#>t)Vt#E8CtGE>>Y^^^u+st%>t2Vt%u-d7777BOtP>t-VtRVXXXXXXXXXVJu+st#>t-Vt$u.Jt%L=>>>??>???>?AtBXZt$>t)VJHHt#IH:t!H@t$Dt&HIINt%MRt~t&u,qt~t8:<t!?It#LJTMJKWWt&A@t8QUKt*PYYYYPt#IH:t!I?t%Ct!Ht$IIt%KGLt#>t)Vt#=9tGA>>C^^u+st&>t2Vt%u-}77777AtQ>t-VtSUXXXXXXXXXu+st$>t-Vt#u.BJRt$IIE>??>??>??@ABAIt?O]Qt#>t)VJFt%<Et#>t%Dt&IKt%MRt~t'u,qt~t7D8Dt!?Kt!Kt!VKJLZRt&F>Gt7LWNt*RYYYYNJIH:t!II@t$Ct!Ht#HJIILt)>t)Vt#F8BtEG?>?>M^^u+st%>t2Vt%u.:777777:tQ>t-VtTUXXXXXXXXu+st$>t,Vt$u.AJKRt#HIHIC>??>???ABAABAHt>XZt$>t)THt$>IDt#>t'Dt*POt~t'u,qt~t8=:It!@JKt!KJVJKPZMt'>Ct7ZMt+TYYYZJHI;JIIHBt$CJHt#At%Qt(>t)Vt#>8tEB?>?>?W(GIt$>t2Vt%u.N<7777777GtP>t-VtUUXXXXXXXu+st#>t-Vt$u.At#SJIIHHIHHB>??>AABABAABBFt<P]Pt#>t)THt!AGt!Ct$>t(Dt&RJMt~t(u,qt~t7H9AHJAt!Kt#KULJTXt(B?t5VQt-VYYYWHIH>JFICt#CJHt!At!Gt%Tt&>t)Vt#H8@tCH??>?>?CAGIt$>t2Vt%u.NJB7777777AtP>t-VtWdXXXXu+st$>t-Vt#u.>t&TIH<t$N@>@ABAABABACDEDDt:YYt$>t(RJBJHHt#Ct#>t)IUIHIIIKt~t(u,qt~t7B9Ht!>Kt#KJULJKWTt(G>Ft2RUt/XXXVWHI?t!DDt#CJHt!AJGt$Ht!KUt$>t)Vt#?8ItAGBA@??>AHI@GIt#?It1Vt%u.MJKH7777777;tP>t-VtXcXXXu+st$>t,Vt$u.>t%IDt(IHCABABAABBCEDDDDEDHt6P]Pt#>t+HHt$Ct$>t(VIIIHIIt~t)u,qt~t8<=JKJ>t#Lt!Wt!KXRt)?Bt0NYt1XVVWWI@t#AGJCJHt!AJGt#Ht'VJ>t)Vt#I8?t@GAABAA@>HIH>GJIJBGIt1Vt%u.IJNJK;7777887FtO>t-VtXTXXXu+st#>t-Vt$u.>t%Ct)HHHIHABAABBEDDDDEDEFGGGGHGIt)LLMLMLMNSt#>t+HHt%Ct%>t$Vt#IIIFt~t)u,qt~t7F9Et!?t!Kt!KJVt!LZOt)C>t/YNt2TWWWVBt$>JCJHt!AGt#Ht4Vt#A8Gt>GAAAAABDEIHI;JGJGDGJIt0Vt%u.BJQJNJC7787878>tO>t-VtXFXXu+st$>t-Vt#u.>t$Ct$IIHNt!IHIHHHIHFBADDDDDEDDEGGGGGGGHt!I9J[t!LMLMLLMHHt%>t*HHt%Ct%IIHIOt%IDt~t*u,qt~t8A:It!?Kt!Kt!KUJLMYMt)=Dt-URt4RWWWVDt$=DJHJAJGt!Ht4Vt$;CCIt:HDDCAAABIHBt!HI:JGIICGJIt/Vt%u.AKJQt#N78788777tO>t-VtW3OXXu+st$>t,Vt$u.>t$Ct$HIAJNRHI:t&IHHGDDEDDDFGGGGGGGHt#It$LMLHBHJHt&>t*HJHt%Ct%IILt&Ct~t*u,qt~t8>=It!@Kt$KKTMJNXLt)A@t+QVt6PWWWUGt#H9JHJAJGt!Ht4TJGt#LCCDDIt4GDDDDDCBGHHH@t#II9JGIBJGJIt.Vt%u.At#Rt$C8777888AtN>t-VtV=8HXXu+st#>t-Vt$u.>t#Ct$I?t%Ct(HIHHHHHIFEFGGGGGGGHt#IJIEIHHH@HJHt'>t*HJHt'Ct*LAt~t+u,qt~t8:Bt!?t%LJTMt!MXMt)E>Ht(MZt:hWUt!HI:JHJAJGJHt4Qt'HHHIGDDGt-GFGDDDDEHCJIHIH=t%=DJGJAJGJIt-Vt%u.=t#NJRt#K7788787:tN>t-VtV48CXu+uHt#>t-Vt#u.>t#Ct$>t&Ct#IKt$HHH>t$IHHHHHCJIHHHIHAt!IHHH>HJHt&>t-HJHt'IDt&PFAt~t+u,qt~t7G:Ft!>t#LJKJVt!LKXMt)I>Dt'XOt:XWXVIHI;JHIHDGJHt5Qt&HHHH@t#HHHIIIJIGFGGFHHHEHHIH@t#HH;t#DIEIDJGJAJGJIt,Vt%u.=t&Vt#I@8878878DtM>t-VtU=88>3FHt!@Ht,Vt$u.>t#Ct$>t%Ct$HHIHQII:t&IHHH?t#IHIH=t$IHI;Ht!Ht!AIHt/HJHt(UHIHIHIBBt~t,u,qt~t8C:t#?Kt!Kt#Vt!MJXMt*A@t%TSt<WWVUJIH>HJHCGJHt7Qt#IHI<t%HHHHIAt!HHIHH@t#HHH>t$IH:JIHHCt!CJGJAJGt!It*Vt%u.=t(VIIII9887888;tM>t-VtTG8888BEHt!@JHt+Vt$u.>t#Ct#>t&Ct#II@t#IEt'HI;t%IIH;t&H9JHJHHDHJHt1Ht!Ht%VJHIHIH@Bt~t,u,qt~t8@=t#@JKt$LJTMKJTPt*F>Gt!PWt>TVTTNI?HJHJCGJHt4Ht$SI9t'HHH>t$HIHH>t$HH<t%I=EJIHAt#CJGJAt!Gt!It(Vt%u.=t%Et%XIHC8888887EtL>t-VtT>888:JDHJCGJHt+Vt#u.AGt#Ct#>t%Ct$>t%Dt!IHIHPJH:t'H9t'<EHt!HBHJHt4Ht$Tt#IIIH=Bt~t-u,qt~t8@>It!At%LKJWt!KPSt+>CLZKt?OTUUQ@HJHt!@JHt3HJHt#IDt!IKt$HH<t%IHH<t%I9t#EHEJCt#H@t#CJGt!AJGt#It%Vt&u.=t$Et)TI<887888<tL>t-VtSG9887DIDJHDFt!Ht)Vt$u.J@HJCt$>t$Ct$>t%Dt#IHAt#Dt!IHHHHGHEJIHHIDJCJHt!@Ht!Ht8Rt%IH;Bt~t-u,qt~t8?@Kt!>t#LKJKJVt!LLVt+BMOtBSUUTCHJHt#@Ht1HJHt$Ct#IHHHEKS:t&IH:t&=EJIHIBt!Ct#>t$Ct!GJAt#Gt&Ut&u.=t#Et-N7888888EtK>t-VtS<999;JICJDIJEJHt(KUt$u.Jt!>HEt!I?t$Ct$>t%Dt#H@t$Dt!IHAt#Ct!II@t#CJHJHBHt!Ht6Rt'E=Bt~t.u,qt~t9>Bt#?KJKJKt!KUJLJKROtOMUUUHHHt$>t%It#Kt&HJHt%Ct#H@t$Dt!HHHCt!Dt!HHHDJIEt!H@t#Ct#>t%Ct!GJAt$Gt!MRt&u.AFt!Et(HIMt$D888889;tK>t-VtRB9999GJIJBEIJDt#Ht%LTt$u.Jt#IH:JII@t$Ct#>t%Dt$>t$Dt#H@t$Ct#H@t#CJHJ@JHt!Ht4Rt'L@=Et~t.u,qt~t9=Ct#@KJKt#KKTLJKJMTtPRUULJHt#HJ@JIt&Kt%HHt%Ct$>t$Dt#HHAt#Dt!HIAt!Dt#H@t#Ct$>t$Ct!Gt#At$Rt'u.IJ>JEt'>JSIIOt#I;898999BtJ>t-VtQH999:@t$=JIJIDt)Tt#Ku.Jt#HH;JHIAt$Ct#>t%Dt#>t%Dt#H@t$Ct#>t$CJHJ@JHt!Ht2Tt(G>?Ht~t.u,qt~t9?At#AKt$Lt!KUKJLKOOtOLUVQHJHt$?t'Kt$HJHt%Ct#>t%Dt#H?t#Dt#I?t#Dt#>t$Ct$>t%Ct#Gt!IIKt'Ku.It!>JEt$>t&OQt!IHG8999999HtI>t-VtQ=9:9?Et#@HJIJIJCt'Tt#Lu.?TKJIHH<t!FHDt#Ct#>t%Dt#>t%Dt#>t$Ct$>t$CJHJ@JHt!Ht0Vt)@>Bt~t0u,qt~t9AAKt!?t#Lt#KJVt!MKJPMtORTRKJKt!?t(Kt$HJHt$Ct$>t$Dt#I>t$Dt#>t$Dt#>t%Ct#>t&Ct#Gt*u.FMt$9t$>t)VHIIIB999999=tI>t-VtPC:99:JDt#>t$IJIJCt#NIQt!LJu..SUQIHIH>t#BFt!Ct#>t%Dt#>t$Dt$>t$Ct$>t$CJHJ@JHt!Ht.Vt)BA@Gt~t0u,qt~t9C@JKt!?JKt!Kt!LJTMKt!LOLtKSRRt%AKt(Kt%HJHt$Ct$>t$Dt#=t%Dt#>t$Dt#>t%Ct$>t&Ct$Gt%LJu.+[Wt#I:t#>t'Dt%VII>999:99CtH>t-VtOH;999FIDt!BFt&IIJIJIJOJLt!u-oTTUSRMIH?t%>JCt#>t%Dt#>t$Dt$>t$Ct$>t$CJHt!@JHt!Ht+Vt)BAAFt~t2u,qt~t9E?t$@t!Kt#LKJKVt!LKJNLtFLRROKKt#@JKJKt&V?t%HJHt$Ct#>t%Dt#=t%Dt#>t$Dt$>t$Ct$I?t&IDt'Mu-Z[[[[QII;t!II@t%Dt*Q;9999::HtG>t-VtO<:;9BIICJCJEt'IJIJIJPt#Mu-^TTTSRQRLHBt%I8t!IHAt$Dt#>t$Dt$>t$Ct$>t%CHt!@JHt#Ht*Vt'AABFt~t3u,qt~t:G>It#At$LKJKt!KULKt!LJNtBQQPLt#LKJ?KJKJKt%Vt#I@t#HHt$Ct#>t%Dt#=t%Dt#>t$Dt$>t%Ct$HHBt#VJHIHHIHHu--][Z][[ZII<JIIHBt#Dt-M999:9:=tG>t-VtN>;:;?JIIBEIJDt)IJIOt!OHu-BTTTSSQRRRRJDt$HI:JHHICt#Dt#>t%Dt#>t%Ct#>t%CJHt!@JHt$Ht(Vt$IABAGt~t5u,qt~t;@Ft#?t!LJKJKt!KKJWt#LKJKLt;KOQPKKJKt#@Kt#LJKJKt!UJKt!KJHGCJHJHt#Ct#I?t$Dt#=t%Dt#>t%Dt#>t&Ct#IHHOt$IHIHIu,^[[[[[][ZZRI>t!FBt#Dt'IIIMt$G9:9;:;?tF>t-VtMA;:;?Gt!IAFIJCt+INQJIGu-1SUTRRQRRRRRRGt!IIH;t$BFt!Dt!IHAt$Dt#>t%Ct#I?t$CJHt#@t!Ht#GKt%Vt#HBAAHt~t6u,qt~t;EAt$AJKJKt#LJKJKUt!MKt!Lt6LONOKKt$MJK?JKJKt#LKJKJUt!KJKt!HJGJCHJHt!Ct#I?t$Dt#=t%Dt#>t%Dt#I?t&Ct+HIP[]Z[][[[ZZYZL@t#>t#Dt&>t!QIPt!IHD;::;:;BtE>t-VtLD:;:?Et$=JIJICt*VJIJIu,rTTTTRQRRRRRRRRQJIHHH>t&>Dt!IHAt$Dt!II@t$Ct#I?t%CJHt!IHHHNt!>t!Kt#Vt!?ABHt~t8u,qt~t;I?It$AJKt!KKJKt!LJKVKt!LJKt!LKJKIIIIJKKKKLMMJKKt#LKt$AJKt!LJKt#LJKJVt!KHMt$HGt$AHJIDt!I?t$Dt#I>t$Dt$>t%Dt#HHBt$IDt*IRRRRW][[ZZZYZZVBt#AGJDt%>t&VJIHIIC;::;:;EtD>t-VtKG:;:=IEt#>t!IIJICt(Vt$u,VTTTTSRPRRRRRSRRSQPIIHH@t&H:JHIHCt#Dt!IIHBt$Ct!IHAt$IDJHt#HIt!>t$KJVt!E7Dt~t9u,qt~t<DDIJMJ?t!KKJKt#LJKKJKUJMt$Mt#LKJKJKKKt$MJKt#MJ?JKKJKt#LJKt!LJTMt#D>QROt!HJGt&>Dt!HHBt$Dt!I>t%Dt#H@t$Dt#HHIHHSJIHI;t'QSSRRS[JKZZZYZZZZt%>Dt$>t(Dt$UIC;:;::;HtC>t-VtJG<;;<IIDt!AGt#IJIICt&LTt$oSUTWNRQRRRRRRRSRQOOOOHIBt$II:t&>JIEJIHIHDt#Ct!IHHIHFJVH9t!Ht!Gt!>t&Wt!<:t~t:u,qt~t=BHJKt!?JKJKt#LKJKJKKJKJVt!Mt$MJKt#Mt%MKJ?KJKt!LJKJKt!LJKt!Vt!Mt!@>DJQSRPJHJGt%IH;t!FHDt#Dt!HI@t$Dt#HHBt$Dt*HHIHHHHMOOQRSRZt$OYZZZZZZZFt#>Dt$>t&Dt(QC;:;;;;ItB>t-VtIF<<=;IJICJCIFt%IIJICt!NJRt$RY[[[Ot!KRRRRRRRSRPONOOOONEt#IHH=t'IH;t(H9t)HIH<t!DKJ>t&Vt!G8Bt~t9u,qt~t=IAKt$@Kt#LJKJKt!LJKt!LJKJKKJTNt%M?KJKJKJKKJKt#LKJKt!KKKVt#LJEA?Ht$PRSQJHGt$IH;t(<FJHHIHDt#Dt!HHHHRt!I9t)IHHIJOOPNOPRSPt&RZZZZZZZRt#I9t#>t%Dt,H:;;<<<HtA>t-VtHF<<<?Gt!IBDJIEt&IJIIJIIQt$MYZZ[Vt&PRRRSSQPNOOOOOOOOMJIHHH?t&IHH=t'HH;t(IHHHH:t#?t&Vt!=:t~t:u,qt~t>GDt!LJKJ>KKKJKt!KKJKt!LJKt#LKKt!KKKt#LKJKt!LJKt#LKJKJKJULKt!KFAAFt(ORPPMGt#IHH=t'H:t(IH:t(IHH=t(HNPOOPOONPNt)VZZZZZZZNJIH;t!H@t$Dt&IILt$IF;<<<<<Ht@>t-VtGE<<<BEt$=IIJDt'IJIIJOt$MVZYZZKt(NRSRQOONOOOPOOOPNMKLIHHCt$IHHH?t&HHIH>t&IHHIH9t!>t!Kt#Vt!E9Ct~t9u,qt~t>HEJKt$@KJKt!KKKt#LJKt#LKKt#LKt$MJKt#LKt#LJKKVt#LKJGAAFt-OPOOMKHHHI?t&HH<t'IHH<t'IIHHHHHDJKNOPPOOPOOt.ZZZZZ[ZXIII<JHIAt#Dt&IIHIOt!IIHI<<<<<<Gt?>t-VtFD<=<CDt$?IIIIDt)IIJNt#OQZZYZNt+MQQONOOOOOOOPOOLKLLMLLLGt!HIHHHAt%HIHHHHHDt$DCDDt#>t#Kt!Vt!<;t~t:u,qt~t=EJKHt%MJ?JKKJKt#LKt$LKKt#LKt$MJKt!KKKt#LTJMKt!KKFCAFt2KNNLKMLHICt$HHHH@t%IHHH>t'HHHHLLMLLMOQOOLt1NZZZ[ZZYSHI>t!ECt!Dt%>t&VJHHIHI?<<<<<Gt>>t-VtEB><<FICt#AGt!IIJCt)IMJQJIMZZYZQt/MMOOOPOOOPONLKLLMLLLLMLKHIJIIIJHIJIGFFGFGFGFHFEDIQt!>t&Wt!D8Et~t9u,qt~t;Et%Kt!KJKt#@JKt!LJKt$MJKt#LKt$LKKt!KKJKVt#MJKJKCCBIt<KLLLJIIHHHHBt$IHHHIHHHEt!LLMLLMLMLKNNt6R[ZZZYYWPI?t!DDt!Dt$>t&Et'PB<<=<>Dt=>t-VtD>>>>GIJBt!BFt$IICt)VJIIJIYYZZTt4LOOOPPNNLKLMLLLLLMLKHIIJIIIJIJIGEGFGFGFGGGEPVKJ>t&Vt!K:=t~t:u,qt~t:Et(LJKt$Mt#@JKt#LKJKt!KKKt#LJKKJVt#Mt#LJKHCCEtLEHHKJIJIJIJIIKMMMLKt>WZZYXXXYLAt#>JDt$>t%Et+I<===>At<>t-VtBF>>>CGJIIBJDIEt%IICt'Vt#IIUYZZWt9NOOMLKLMLLLLLMLKIHIJIIIJIJIGFFFGFGFGt!S[Kt!?t&Vt!B6t~t:u,qt~t8HGt*LKKKJKt%Mt%AKJKJKKJVt$Nt$LKt!KGDEEt~t#KZYXXXXYXCt$>Dt#>t%Et%IILt$HHA>=>>=t;>t-VtAC=>>HFt#@JEJIDt&IIJCt#MSt%PYZYZKt?LMLLLLLNKKIHIJIIIJPOJC>EIt&M[Qt!>t!Kt#Vt!I9@t~t:u,qt~t6Et+KNt#Kt#LJKt%MKt$Mt%MJKt!KKIGEDHt~t'MYWXYXYXVEt$8t#>t$Et&HHIOt!IHHIG=>>=>Ft9>t-Vt@?>>BIDt$@GIIIDt'IJIIIJIRt$LZZYZNtIKIt%KZRt#G=At&WXt#>t#Kt!Vt!?9t~t:u,qt~t5Et+Ot(KLKt#LKJKt#LKt$LKJKFGFFt~t-MXXYXYXYPt#I9t!I?t#Et&>t$VIIH=JRHC=>>>Bt8>t-Vt>C@??GIIDt#@HJIIICt(IJIIIQt$LXYYZQtQWVt&>>It#RZMt!>t&Wt!F9Ct~t:u,qt~t3Et,Ot$LJKt!KJKt!Kt!KJKt!Kt.At~t+MYXYXYXYOJIH;JII@t#Et$>t&Et(L>>??@Ft6>t-Vt<F@@?EJIIBt#AGt!IJIBt)IJIOt$MXWXYTt1OOOKCAt:TYt(B=FJMZQKJ>t&VJKJ<<t~t:u,qt~t1Et+MLt$St@At~t,NXYXYXZXMHI<t!FBt!Et$>t%Et*IHH??@?@t5>t-Vt;@?@EFt!IJAJDIEt$IJIBt)INt#OIWXXXTt.OOOKt$H<t9PZMt)E>BXVt#?t&Vt!C9Gt~t9u,qt~t0Et+Ot%St@At~t-NYXYYYXWKH>t#>t!Et$>t$Et$IIHNt#HHHHI??@?Dt3>t-Vt9C@?EIDt$IAEIJDt%IIJBt(VJIIIJUXXXTt+OOOKt):t8LZQt+I>Xt#>JKt$Vt!I9At~t:u,qt~t.Et,Ot%St@At~t.OYYYXWVVL?t$>JEt#>t$Et%HIHHQJIHH=t#N@?A@Ft1>t-Vt7ABBDIIIDt$>IIIIDt&IIICt&Vt#IITXXXTt(OOOKt-?Et7YTt.Kt!>t#Kt!Vt#IC?Bt~t8u,qt~t,FIt*Ot&St@At~t/QXXWWVVWLBt$>Et#>t$Et$I?t%Dt'IHDAABEt/>t-Vt4IABBIGJIIBt#AGJIJIICt'IIIJIIIISt%SXXXSt(XLt0D@t6UXt.Kt!>t%KJVt!It!H?>It~t6u,qt~t-Et(Ot&St@At~t0QWWUWWWVGt%9t!I?t#Et$>t%Dt)IHHHHBAAEt->t-Vt2GBAFIEt#IIBJCIFt#IIICt(IIIIJPt&SXXXSt)SQt0H<t5RXMt/KJ>t&VKJIt%A?Dt~t4u,qt~t-HGt$LMt&St@At~t1OVVWVWWWIt#I:JIHAt#Et#>t%Dt$HIMt#HHH>t#KBBCt+>t-Vt/HCDDJIIIDt$IAEIIEt$IIICt(IIIOt&TWXXSt*OUt1:t4RXJGPt/?t&Vt!KIt&F??t~t3u,qt~t/Et!Ot'St@At~t2KVWWWVWWLJIH<JHHBt!Et$>t$Dt$IIHHHRI9t'HHHECFt(>t-Vt,HDCIIFt!IICt$?HIIIIEt$IJIBt(IJMt%MTVWWSt,Zt1?Et(MHIt'RXt#GPt)IKt!>t!Kt$Vt,??Ft~t0u,qt~t8St@At~t4UVWWWWWMIH=t#CEJEt#>t$Dt%>t$Dt)HHHHHCMEGt%>t-Vt)EFHIIICt$IBt#AGt!IIIIDt%IIICt(Lt#PIJVVVVQt-XLt0D@t$MNONJCAt&RXt%GOKt*>t$Kt!Vt!HLt*D?At~t/u,qt~t6St@At~t5RWVXWVVNI>t$>JEt#>t$Dt$>t$Dt$HLt#IH<t!Ft#It%>t-Vt$IGIIIFt!IIICt%AEIIIFt!IIIIDt&IIICt&VJIIJIKWVVVMt.SQt0I;LOONt%H<t%RXt'GKOt%IKt!>t%KVt0I;@t~t-u,qt~t4St@At~t6OWXVVUTSHAt$>Et!I?t#Dt$>t$Dt$IHIHHR9t!Ft!It(>t-VJHt#IICt$IIBt%>IIIIEt$IIICt'IIIIIIISt$IINVWVUt0NVt<:t$RXt)GHRt#It!K>t&VJKt/E:Et~t-u,qt~t2St@At~t7NVVUTUUUCt%9t!H@t#Dt$>t$Dt$I?t#Et!Ft!It)>t-Tt%IBt&@t!CIFt#IIIDt$IIICt'IIIJIIQt&PVV_t3Zt<>Ft!RXt+GDVJIt#>Kt&Vt#Kt-:@t~t-u,qt~t0St@At~t9VTTUUUUIt#I:JIHIBt!Dt#>t$Dt$>t$Et!Ft!IHLt(>t-Tt%At&>IIIIIEt#IIIDt%IIICt'IIIOt'SWVZt4XLt;CAJRXt-G@WLt!>t!Kt$Vt!ILt-><t~t.u,qt~t/St@At~t:NUUUUUUOt!HH=t!ECt!Dt#>t$Dt#>t$Et!Ft!Bt#Ft#Ut#>t-Tt%AJDIIFt!IIIIDt$IIIDt%IIIJCt'IMt&NTUdt6SQt;H<RXt/IMt!>t%KJVt#=OSt+C:Gt~t-u,qt~t-St@At~t<SUUUUUUIHH>t#BFJDt#>t#Dt$>t$EJFt!Bt!Ft!It8IIIIIIEt#IIIIDt%IICt&IIIIDt%VIIBJPIIQTT^t6LOSt<BXt0KKJ>t'Wt#@;JVUMt(H:Bt~t.u,qt~t+RKt?At~t=MUUUVUSMH?t%>Dt#>t#Dt$>t#Et!FJBt!Ft!It7It#IHIIEt$IIBt&IICt&IJIIIIIISt#IIIIKTUat4LOONt?BXt/Kt#?t'VKJIJA=HQVQt'<>t~t.u,qt~t)RKt?At~t?RVUTSRSIBt%8t!IHAt!Dt#>t$Et!FBt!Ft!It7It$IIICt%IIBt'IICt&IIIIIQt&IIPTUYt1LONOtCCIXt-Kt#>Kt&Vt!IKt!C=FLVUKt$A:It~t.u,qt~t'QLt?At~t@NTSSRSSPDt#I9t!HHBt!Dt#>t$EJFJBt!FJIt8It$IIICt%IIBt'IICt'IIIOt(UTTSt1RRtFH<RXt+Kt#>t#Kt#Vt!IKt$F=CJSVOt!F:Dt~t.u,qt~t%QLt?At~tBORSSSSSt#HH<t#CEJDt#I?t#EJFJBJFt!It7It%IIICt&IHCt&IIIIEt%IMt(QTUVt3MWtG:JRXt*Kt!>t%KJVt*H=AJNVTJ;?t~t/u,qt~t#QLt?At~tDNSSSSSSIHH=t%>Dt#I?t#EJFJBJFt!It7It%IIICt&IIBt'IIIIIIITt!IIICJNIORSSPt5ZtG>FJRXt+?t'VKt,>>t!UN;t~t/u,qt~JPMt4IJIt!It!IJIFt~tFNSSSTROIH?t&8t!H@t#EJFJBJFt!It7It%IIICt&IIICt&IIIIIRt$IIIIINSRSOt7WMtFCAt!RXt)>Kt&VJKt-@=It~t2u,qt~t~tjNTSRPQPHBt$I9t!GIBt!EJFJBt!FJIt7It&IIBt&IIIIDt&INt(IIMRSRNt9RRtFH<t#RXt'>t!Kt$Vt#Kt-B=Gt~t0u,qt~t~tjOQPQQQPEt#HH<t$>JEJFt!BJFJIt7It&IIICt&IIIIHFt#VAt)LSRRMt;MWtG:t$RXJIKt!>t$Kt!Vt$Kt-H:Dt~t/u,qt~t~tkPQQQQQIIIH<t'9JFJBt!FJIt7It%IIIIDt%IIIIIQt$IIIDt#KNQRSKt>ZtDGEEGt$OXLt#?t&KVt#HMt.;At~t0u,qt~t~tlKQQQRQJHH?t%I:JFJIHEFt!It6It%IIIIIEt$IINt(IIIIJPQPPtAWMt?GEEGt'QWKt#>Kt&VJKJFOt.>>t~t0u,qt~t~tmNQQNNOJAt$IH<JFJIt!CFJIt7It#IIIIIIISt#@t)IINQPPtDRRt9EMIEEGt*SVt$>t!Kt$Vt!KEHRt-@<t~t1u,qt~t~tnLOOOONFt!IH<t!FJIt&>t6It#HNt(IIBt&LPQPtGMWt5GDEHt/USJKJ>t%Kt!Vt#F<GWTt+C:It~t0u,qt~t~tpLOOPNHHHHAFt!It*>t-Tt(At(IIIIIIMNNPtKZt1FEMPJI;t.KVQt#?t'KVt#GJ;FJUWt)E;Ft~t1u,qt~t~trNMLMLHCJFJIt)>t-Tt(IICt&IIKNNNtOWMt,FEEHQSt$BBt,NVNt#>JKt&VKt!HLJF;GJSWLt&H:Dt~t1u,qt~t~tvKMKFJIt(>t-VHt'IIIIIIGKNNLtTZt*G=t!NTLt&:t+QVKt#>t#Kt$Vt!KIKt#D<HJQVOt%;At~t2u,qt~t~t{KIt%>t-Vt!Ht%IILLt[Zt&GFEFt!KUNt(E?t)URt#K>t$Kt#Vt#Kt&C<IJNWQt#=?t~t2u,qt~t~t~t!>t-VtiZJHEEFt&WMt*=Gt&MUOt#?t'KJVt#Kt(B<t!LWSJ@<t~t3u,qt~t~t~>t-VtuLXt*G=t%QVt$>JKt'VKt!Kt*A=t#VN;It~t2u,qt~t~t|>t-VtvTPt*@Dt#VPJKt!>t#Kt$Vt!KJKt,@>t~t8u,qt~t~tz>t-VtwZt+:JOULt#?t&Kt!Vt$>RPt,>@t~t6u,qt~t~ty>t-VtwQSt*CLQt$>Kt&KJVt#I=DMYNt,:Dt~t5u,qt~t~tw>t-VtiNFt-XLt)KJKt#>t!Kt&VKt!F=Gt!NYMt*??t~t5u,qt~t~tu>t-VtfLQMJAGt,NVt(Kt$?t%Kt#Vt!KJC>It$OYLt(>@t~t6u,qt~t~ts>t-VtdQOt$H@t-UOt%Kt%?t&Kt!Vt$@At'PYKt&<Bt~t6u,qt~t~tq>t-VtbUKt'>t-KYt#IKKt#>t!Kt&KVt#H>Et)RXt$I<Ct~t7u,qt~t~to>t-Vt`Vt*DDt-RRt&?t%Kt$VJKt!E=It+SWt!H<Dt~t7u,qt~t~tm>t-Vt_Vt,>t,KSPt%?t&Kt#Vt!KJ@At.TVF=Et~t8u,qt~t~tk>t-Vt_QOt+?It*SPJKt#>t!Kt&KVt$H>Ft0TDFt~t8u,qt~t~ti>t-Vt`Vt+FBt(SPt%?t$Kt&VKt#B@t~tLu,qt~t~tg>t-Vt`Vt,>t&SOt%?Kt&Kt#Vt!KJI>Et~tMu,qt~t~te>t-Vt`OQt+AGt!LRNt%?t!Kt&Kt!Vt$C@t~tNu,qt~t~td>t-VtaVt+H@NRLt%?t%Kt&VKt#H?Ft~tOu,qt~t~tb>t-VtaTLt+Kt!Kt#>JKt%Kt$Vt!Kt!BAt~tPu,qt~t~t`>t-VtaMSt(ILt&?t#Kt&Kt!Vt#KE@Ht~tQu,qt~t~t^>t-VtbVt%IKJKt%?t&Kt%KUKt#H@Ft~tRu,qt~t~t[>t-VtbQOt*?t#Kt%Kt$UKJKt!ACt~tTu,qt~t~tY>t-VtaLPMt#Kt$?t%Kt&KJUJKt!KCAt~tUu,qt~t~tW>t-Vt^OOKt'K>t!Kt&Kt%Vt#KJDAt~tWu,qt~t~tU>t-VtYONKt%Kt#?t&Kt%Kt#Vt$KEAIt~tWu,qt~t~tS>t-VtTMNLt#Kt'?t#Kt%Kt%KUKt%EBIt~tYu,qt~t~tQ>t-Vt&KItFKNMt#Kt'KJ>JKt%Kt%Kt$Vt!Kt#DBt~t[u,qt~t~tO>t-Vt(Kt#Kt!IIt5KMLKt%Kt&Kt#?t%Kt&Kt$KJUKt#Kt!BDt~t^u,qt~t~tN>t1Vt%Kt$Kt$Kt$Kt$Kt&Kt%Kt&Kt#?t$Kt&Kt%Kt$Vt!Kt#HBGt~t_u,qt~t~tL>t4Kt!Vt%Kt$Kt$Kt%Kt%Kt%Kt#?t$Kt&Kt%Kt%KJVt$Kt!EBt~tbu,qt~t~tJ>t5Kt$Kt$KUt!Kt$Kt%Kt%?t!Kt%Kt%Kt%Kt%Kt$Vt!Kt#KGCGt~tcu,qt~t~tH>t5Kt%Kt$Kt%Kt$Kt%Kt%Kt&Kt%Kt$Kt%KUJKt#Kt#I@It~tdu,qt~t~tF>t5Kt%Kt%Kt$Kt%Kt%Kt%Kt%Kt%Kt$Kt#Vt#Kt)FCt~tdu,qt~t~tD>t5Kt%Kt%Kt%Kt$Kt%Kt%Kt%Kt$Kt%Vt!Kt#Kt+?t~tcu,qt~t~tB>t-Vt!>t#Kt%Kt&Kt%Kt$Kt%Kt%Kt$Kt%KUJKt$Kt$GNt*@It~tbu,qt~t~t@>t-Vt(?t!Kt&Kt%Kt%Kt%Kt$Kt%KUJKt$Kt$KJHEGJUt+FCt~tau,qt~t~t>>t-Vt(Kt%Kt!?t%Kt%Kt%Kt#Vt$Kt$Kt$Kt#GFHt%SLt+?t~t`u,qt~t~t<>t-Vt%Kt'Kt&Kt%Kt%Kt%Kt$Kt$Kt$GFIt*MRt+?t~t`u,qt~t~t:>t-Vt)KKt'Kt&Kt%Kt%Kt$Kt#IGHIt1Ut+FCt~t^u,qt~t~t9>t-Vt3KLt!Kt%Kt%IIIIIt;SLt+?t~t]u,qt~t~t7>t-VtdMRt+?t~t[u,qt~t~t5>t-VteUt+EDt~tZu,qt~t~t3>t-VteTKt)IDFt~tYu,qt~t~t1>t-VteNQt&ICGt~t[u,qt~t~t/>t-VtfUt#HDGt~t^u,qt~t~t->t-VtfTIDGt~tau,qt~t~t+>t-Vt~t~tKu,qt~t~t)>t-Vt~t~tJu,qt~t~t'>t-Vt~t~tIu,qt~t~t%>t-Vt~t~tHu,qt~t~t$>t-Vt~t~tGu,qt~t~t!>t-Vt~t~tFu,qt~t~>t-Vt~t~tEu,qt~t|>t-Vt~t~tDu,qt~tz>t-Vt~t~tCu,qt~tx>t-Vt~t~tBu,qt~tv>t-Vt~t~tAu,qt~tt>t-Vt~t~t@u,qt~tr>t-Vt~t~t>u,qt~tp>t-Vt~t~t=u,qt~tn>t-Vt~t~t<u,qt~tm>t-Vt~t~t;u,qt~tk>t-Vt~t~t9u,qt~ti>t-Vt~t~t8u,qt~tg>t-Vt~t~t6u,qt~te>t-Vt~t~t5u,qt~tc>t-Vt~t~t3u,qt~ta>t-Vt~t~t1u,qt~t_>t-Vt~t~t/u,qt~t]>t-Vt~t~t.u,qt~tZ>t-Vt~t~t,u,qt~tX>t-Vt~t~t*u,qt~tV>t-Vt~t~t'u,qt~tS>t-Vt~t~t%u,qt~tQ>t-Vt~t~t!u,qt~tN>t-Vt~t~u,qt~tK>t-Vt~tzu,qt~tG>t-Vt~tvu,qt~tC>t-Vt~tru,qt~t<>t-Vt~tl"
	ZH.grid.m = "G~G~G~G7G~G~G~G;G~G~G~G?G~G~G~GCG~G~G~GEG~G~G~GIG~G~G~GMG~G~G~GOG~G~G~GSG~G~G~GWG~G~G~G[G~G~G~G^G~G~G~GbG~G~G~GfG~G~G~GjG~G~G~GlG~G~G~GpG~G~G~GtG~G~G~GxG~G~G~GzG~G~G~G~G~G~G~G~G%G~G~G~G~G'G~G~G~G~G+G~G~G~G~G/G~G~G~G~G3G~G~G~G~G5G~G~G~G~G9G~G~G~G~G=G~G~G~G~GAG~G~G~G~GCG~G~G~G~GGG~G~G~G~GKG~G~G~G~GOG~G~G~G~GQG~G~G~G~GUG~G~G~G~GYG~G~G~G~G[G~G~G~G~G`G~G~G~G~GdG~G~G~G~GhG~G+D2G~G~G~G~G~GwD1GbG~G+D?G~G~G~G~G~G]D>GbG~G+DDG~G~G~G~G~GRDCGbG~G+DIG~G~G~G~G~GHDHGbG~G*DMG~G~G~G~G~GADMGaG~G*DQG~G~G~G~G~G9DQGaG~G)DTG~G~G~G~G~G5DTG`G~G)DWG~G~G~G~G~G/DWG`G~G(DZG~G~G~G~G~G+DZG_G~G(D]G~G~G~G~G~G&D^G_G~G'DaG~G~G~G~G~DaG^G~G'DbG~G~G~G~G|DbG^G~G&DeG~G~G~G~GxDeG]G~G&DgG~G~G~G~GtDgG]G~G&DhG~G~G~G~GqDiG]G~G%DkG~G~G~G~GnDkG[G~G%DlG~G~G~G~GlDlG[G~G$DoG~G~G~G~GhDoGZG~G$DpG~G~G~G~GfDpGZG~G$DqG~G~G~G~G0D0GEDqGZG~G#DsG~G~G~G~G)D;G>DtGYG~G#DuG~G~G~G~G#DCG9DuGYG~G!D9G+DTG~G~G3D7G~GTDGG6DUG*D9GXG~G!D8G2DOG~G~G2D7G~GQDMG2DQG0D8GXG~G!D8G6DLG~G~G1D7G~GODQG/DNG4D8GXG~G!D7G:DJG~G~G0D7G~GMDUG,DLG8D7GXG~D8G>DGG~G~G/D7G~GKDYG)DJG;D7GXG~D7GADFG~G~G.D7G~GJD[G'DIG=D8GWG~D7GCDDG~G~G.D7G~GHD_G%DHG@D7GWG~D7GEDCG~G~G-D7G~GGDaG!DHGBD7GWG~D7GGDBG~G~G,D7G~GED~D-GCD7GWG~D6GJDAG~G~G+D7G~GDD~D,GED7GWG~D6GKDAG~G~G*D7G~GCD~D,GGD6GWG}D7GMD@G~G~G)D7G~GBD:G1D_GID6GWG}D7GND?G~G~G)D7G~GAD8G2D'G!DXGJD6GWG}D7GPD>G~G~G(D7G~G@D5G5D)G$DTGKD6GWG}D7GQD>G~G~G'D7G~G?D4G6D+G%DQGLD7GVG}D7GRD=G~G~G'D7G~G>D3G6D-G'DNGMD7GVG}D7GSD=G~G~G&D7G~G=D2G7D/G(DKGND7GUG}D7GTD=G~G~G%D7G~G<D2G7D1G(DIGOD7GUG}D7GUD<G~G~G%D7G~G;D1G8D3G)DFGPD7GUG}D7GVD<G~G~G$D7G~G:D1G8D5G)DDGQD7GUG}D7GWD;G~G~G$D7G~G:D0G8D6G*DBGRD6GVG}D7GXD;G~G~G#D7G~G9D0G7D9G*D@GSD6GVG}D7GYD:G~G~G#D7G~G8D0G7D;G)D@GSD6GVG}D7GZD:G~G~G!D7G~G8D/G7D;G*D?GTD6GUG}D7GZD:G~G~G!D7G~G7D/G6D;G+D?GUD6GUG}D7G[D:G~G~D7G~G6D/G6D;G,D>GUD7GUG}D8G[D9G~G~D7G~G6D.G5D<G,D?GUD7GUG}D8G[D:G~G}D7G~G5D/G4D;G.D>GVD7GTG}D8G]D9G~G}D7G~G5D.G3D<G.D?GVD7GTG~D7G^D9G~G|D7G~G4D.G3D=G.D>GVD8GTG~D8G]D9G~G|D7G~G4D.G2D?G-D>GVD7GUG~D8G^D8G~G|D7G~G4D-G1DAG,D>GWD7GTG~D8G^D9G~G{D7G~G3D.G0DCG+D>GWD7GTG~D9G^D8G~G{D7G~G3D-G0DEG*D=GWD8GTG~D9G^D8G~G{D7G~G2D.G1DEG(D>GWD7GUG~D9G_D8G~GzD7G~G2D-G2DEG(D=GWD8GTG~G!D9G^D8G~GYD/G3D7G~G2D-G3DEG'D=GWD8GTG~G!D9G_D7G~GNDFG'D7G~G1D.G4DEG%D>GWD8GTG~G!D:G^D8G~GGDiG~G1D-G6DCG&D=GWD8GTG~G!D:G^D8G~GBDnG~G1D-G6DAG(D=GWD8GTG~G#D:G^D7G~G>DrG~G1D-G7D-G!D2G)D=GVD9GSG~G#D:G^D8G~G9DvG~G0D-G9D+G$D0G)D=GWD8GTG~G#D;G]D8G~G5DzG~G0D-G:D)G&D-G+D=GVD9GTG~G$D:G^D7G~G2D}G~G0D-G:D'G)D+G,D=GUD9GTG~G$D;G]D7G~G/D~D#G~G0D-G;D%G+D)G-D=GUD9GTG~G$D<G[D7G~G-D~D%G~G0D,G=D#G,D(G-D>GTD:GTG~G$D<G]D7G~G)D~D(G~G0D,GKD%G/D>GTD9GTG~G%D<G[D7G~G'D~D*G~G0D,GLD#G0D=GTD:GTG~G%D=GZD7G~G%DLG;DCG~G/D-G^D=GSD:GTG~G&D=GYD7G~G!DHGJD;G~G/D-G^D=GRD;GTG~G&D=GYD7G}DEGSD7G~G/D-GaD:GQD;GTG~G'D=GYD6G{DBGXD7G~G/D-GaD:GQD;GTG~G'D>GXD7GxD@G]D7G~G/D-GaD:GPD;GTG~G(D>GWD7GvD?G`D7G~G/D-GaD:GOD<GTG~G(D?GVD7GuD=GcD7G~G/D-G7D7G4D:GND<GTG~G)D?GUD7GsD<GfD7G~G/D-G0DEG,D;GLD=GUG~G)D@GTD7G)D;GND;GiD7G~G0D,G+DOG'D;GKD>GTG~G*DAGRD7G)DCGED:GkD7G~G0D,G(DWG!D7G!D$GJD>GUG~G*DBGQD7G)DIG=D9GnD7G~G0D,G$DsG$D!GID?GTG~G+DBGQD6G(DOG7D8GpD7G~G0D~D$GKD@GUG~G+DDGOD6G$DWG1D8GrD7G~G0D~D$GJD@GUG~G,DDGNDsG-D7GtD7G~G0D~D$GHDAGVG~G-DEGLDuG)D7GvD7G~G0D~D$GGDAGVG~G-DFGKDwG&D6GxD7G~G1D~D#GEDBGWG~G.DFGJDzG!D5GzD7G~G1D~D$GADEGVG~G/DHGGD~D1G{D7G~G/D~D&G?DFGWG~G/DJGED~D/G}D7G~G-D~D)G;DHGWG~G0DLGBD~D-G~G!D7G~G,D~D-G4DKGWG~G1DOG>D~D,G~G#D7G~G*D~D6G&DQGXG~G2DTG*D&G)D~D+G~G%D7G~G)D~DlGXG~G3DbG'D~D,G~G&D7G~G'D~DmGYG~G4DaG%D~D/G~G%D7G~G&D~DmGYG~G5D~DtG~G#D7G~G%D~DmGZG~G6D~DtG~G!D7G~G$D~DmGZG~G7D~DtG~D7G~G#D~DlG]G~G7D~DuG}D7G~DWG+D~D,G]G~G8D~DvG{D7G}DPG<D~D!G^G~G9D~DvGzD7G|DLGEDyG_G~G;D~DuGyD7G{DIGNDsG`G~G<D~D4G#D!G/DPGxD7GzDJGQDnGaG~G=D~D1G:DKGwD7GyDLGSDjGbG~G>D~D,GADIGvD7GxDMGUDfGcG~G?DzG!D*GDDKGuD7GwDOGTDdGeG~GADuG%D(GFDLGtD7GvDPGTDbGfG~GBDrG'D%GHDNGqD@GnDRGSD_GiG~GBDpG)D#GJDOGkDJGhDSGSD]GjG~GBDpGSDQGfDSGbDAG!D4GSDXGmG~GADqGSDRG`D[G^DAG$D3GSDUGoG~GADqGRD3G!DAG[DbGYD@G&D4GRDQGrG~GADqGRD3G#DAGVDiGUD@G(D3GND#G#D6G$D3GxG~GADpGRD4G%D?GSDoGQD@G)D3GND:G~G/G~GADqGQD3G'D?GODtGND@G+D3GMD:G~G/G~G@D2G!D`GPD4G(D?GLDyGJD@G,D3GMD:G~G.G~G@D2G%DEG!D7GPD3G*D?GHD~GGD?G/D3GLD:G~G.G~G@D1G(D<G)D7GPD3G,D>GED~D%GED>G0D3GLD:G~G-G~G@D1G+D9G)D7GOD3G.D=GCD~D)GBD?G1D3GJD;G~G-G~G?D1G0D5G(D7GOD3G/D=G@D~D-G?D?G2D3GJD:G~G-G~G?D1G5D0G)D6GND3G1D=G=D~D1G<D?G4D3GID>G~G)G~G?D1GLD7GMD3G2D<G;D~D4G:D?G5D3GID=G~G)G~G?D0GMD7GLD3G4D<G8D~D8G8D?G6D3GHD=G~G)G~G?D0GMD7GLD3G5D;G6D~D<G5D?G7D3GHD=G~G(G~G?D0GMD7GKD3G7D;G4D~D>G3D?G8D4GGD=G~G(G~G?D0GND7GJD3G7D<G1D~DBG1D?G9D3GFD=G~G(G~G?D/GND7GID4G8D;G/D~DEG/D?G:D4GED=G~G(G~G?D/GND7GID3G:D;G-D~DHG-D?G;D3GED=G~G'G~G?D/GND8GGD4G;D:G+DpG#DWG.D<G<D4GDD<G~G(G~G?D/GND8GGD3G=D:G)DXG#D7G(DTG,D<G=D3GCD=G~G'G~G>D/GND8GGD3G=D:G*DSG'D7G-DPG*D<G>D4GBD=G~G'G~G>D/GOD8GED3G?D:G*DOG*D7G0DNG)D<G?D3GBD<G~G'G~G>D/GOD8GED3G@D9G)DNG,D7G3DMG&D<G@D4G@D=G~G&G~G?D.GPD8GCD3GAD:G'DMG.D7G6DKG%D<GAD3G@D<G~G'G~G>D.GPD8GCD3GBD:G$DMG0D7G8DJG#D<GBD4G>D=G~G&G~G>D.G<D$G2D9GAD3GDD9G#DLG2D7G;DHG!D<GCD3G>D<G~G'G~G>D/G:D&G2D8GAD3GDD9G!DKG4D7G=DbGDD4G=D<G~G&G~G>D/G,D#G-D'G1D9G?D3GFDbG6D7G?D`GED3G<D=G~G&G~G=D/G,D%G*D*G/D9G?D3GFD`G8D7GAD^GED4G;D<G~G&G~G>D.G+D'G(D,G/D9G=D4GGD^G9D7GCDZGGD3G:D=G~G&G~G>D.G*D)G&D.G.D9G=D3GHD[G;D7GDDXGHD4G8D=G~G&G~G=D.G)D,G$D0G,D:G;D4GIDYG<D7GFDVGID3G8D<G~G'G~G=D/G(D-G!D2G,D:G:D3GJDWG>D7GHDSGJD3G7D=G~G&G~G=D/G'DBG+D:G9D3GKDUG?D7GIDRGKD3G6D<G~G'G~G<D/G&DDG*D:G8D3GLDSGAD7GKDQGJD3G5D<G~G'G~G<D0G$DEG+D:G7D3GMDQGBD7GLDKG#D#GLD3G3D=G~G'G~G<D/G$DDG,D;G5D3GNDPGCD7GMDJG$D!GLD3G2D=G~G'G~G<D/G#DDG.D;G4D3GODNGDD7GODHGQD3G0D>G~G'G~G<DTG.D<G2D3GPDMGED7GPDFGRD3G/D>G~G'G~G;DSG0D<G1D3GQDJGGD7GQDEGSD3G-D>G~G(G~G;D0G!DBG1D=G/D3GRDIGHD7GSDCGSD3G,D>G~G(G~G;D0G!D@G3D=G.D3GRDHGID7GTDAGUD3G*D>G~G)G~G;D0G$D>G4D=G,D4GSDFGJD7GUD@GUD3G)D?G~G(G~G;D0G$D<G5D>G+D3GTDEGKD7GVD@GTD4G&D@G~G(G~G;D0G%D<G5D>G)D4GSD@G!D%GLD7GWD@GTD3G%D@G~G)G~G;D0G&D<G4D?G'D3GSD@G$D#GMD7GXD@GSD4G#D@G~G)G~G;D0G'D<G4D?G&D3GLD!G&D@G%D!GND7GYD@GSDSG~G*G~G;D0G(D;G3D@G$D3GLD$G$D@GTD7GZD@GRDRG~G*G~G;D1G)D;G2DAG!D3GKD%G!DAGUD7G[DAGQDPG~G+G~G;D0G*D;G2DRGJD'G!D@GVD7G[DCGODOG~G+G~G;D1G*D:G3DQGIDHGVD7G[DEGNDMG~G,G~G;D1G+D7G5DOGHDJGVD7GZDHGLDMG~G+G~G;D1G+D6G5DOGFDLGVD7GZDJGKDKG~G,G~G;D1G,D4G7DMGEDOGUD7GZDLGIDJG~G,G~G;D1G-D1G9DLGCDQGUD7GYDPGDDKG~G-G~G<D1G,D0G;DKGADSGUD7GUD#G#DTG;DOG~G-G~G;D2G-D.G<DKG=DWGTD7GTD%G!DYG1DRG~G/G~G;D2G-D,G>DOG4D[GTD7GTD~DBG~G/G~G;D2G-D*G@DUG(DbGSD7GSD~DBG~G0G~G<D2G.D'GCD~D?GRD7GSD~DAG~G0G~G<D2G.D&GDD~D>GRD7GRD~DAG~G1G~G;D3G.D$GFD~D>GQD7GRD~D?G~G2G~G;D4GUD~D=GQD7GQD~D?G~G3G~G<D4GVD~D<GPD7GQD~D>G~G3G~G<D5GUD~D<GOD7GPD~D=G~G4G~G<D5GUD~D;GOD7GOD>G#D{G~G5G~G=D5GTD~G!D:GND7GOD>G$DxG~G6G~G=D6GPD~D!G#D;GMD7GND>G'DtG~G8G~G=D7GLD~D!G&D;GLD7GMD?G)DoG~G:G~G>D9GGD~D!G(D;GLD7GLD?G,DkG~G<G~G?D:GAD~D$G*D;GKD7GLD?G.DgG~G=G~G?D<G:D~D)G*D;GJD7GKD?G0DeG~G>G~G?DAG.D@G!DlG*D<GID7GJDAG2DaG~G>G~G@DkG%DiG,D<GHD7GIDDG3D^G~G>G~GADhG(DeG.D=GGD7GHDDG6DZG~G>G~GADeG,DaG1D=GFD7GGDEG9DWG~G>G~GBDaG1DZG5D=GED7GFDEG?DQG~G>G~GBD]G7DSG8D?GCD7GEDEGED:G%D/G~G>G~GCDXG>DJG=D?GBD7GDDEGQD%G/D.G~G>G~GEDSGED@GCD?GAD7GBDGGcD/G~G>G~GFDNGYD'GLD?G@D7GADGGdD.G~G>G~GHDHG~G2D@G>D7G@DGGdD.G~G?G~GJD@G~G6DAG=D7G>DHGdD/G~G>G~GND7G~G;DBG;D7G=DHGeD.G~G?G~G~G~G!DCG9D7G;DJGdD/G~G>G~G~G~DCG8D7G9DKGdD/G~G>G~G~G~DDG6D7G8DJGfD.G~G?G~G~G~DFG3D7G6DKGfD/G~G>G~G~G}DGG1D7G4DLGfD/G~G?G~G~G|DIG.D7G1DNGfD/G~G?G~G~G{DJG,D7G/DOGgD/G~G?G~G~G{DMG(D7G,DQGgD/G~G?G~G~GzDPG$D7G(DTGgD/G~G@G~G~GyDiG#DXGgD0G~G?G~G~GxD~DCGgD0G~G@G~G~GxD~D?GhD0G~G@G~G~GwD~D=GiD/G~GAG~G~GwD~D:GjD0G~G@G~G~GvD~D8GjD0G~GAG~G~GvD~D4GkD0G~GAG~G~GvD~D1GkD0G~GBG~G~GuD~D.GlD0G~GBG~G~GuD~D+GlD1G~GBG~G~GtD~D(GmD1G~GBG~G~GtD~D$GnD1G~GCG~G~GtD}GoD1G~GCG~G~GtDyGpD1G~GCG~G~GtDtGrD1G~GDG~G~GvDoGsD1G~GDG~G~GwDiGtD2G~GEG~G~GwDdGvD2G~GEG~G~GxD]GyD2G~GFG~G~GzDTG|D2G~GFG~G~G|DKG~G!D3G~GGG~G~G~G!DAG~G&D3G~GGG~G~G~G#D7G~G,D3G~GHG~G~G~D7G~G*D4G~GHG~G~G|D7G~G)D4G~GIG~G~GzD7G~G(D4G~GIG~G~GyD7G~G&D4G~GKG~G~GwD7G~G%D4G~GKG~G~GuD7G~G#D5G~GLG~G~GsD7G~D6G~GLG~G~GqD7G}D5G~GNG~G~GoD7G{D6G~GNG~G~GmD7GyD7G~GOG~G~GkD7GwD7G~GPG~G~GiD7GuD8G~GPG~G~GgD7GsD8G~GRG~G~GeD7GqD9G~GRG~G~GdD7GoD9G~GTG~G~GbD7GlD;G~GTG~G~G`D7GjD;G~GVG~G~G^D7GgD<G~GWG~G~G[D7GdD>G~GXG~G~GYD7GaD?G~GYG~G~GWD7G]DAG~G[G~G~GUD7GYDBG~G]G~G~GSD7GTDEG~G_G~G~GQD;GKDHG~G`G~G~GODCG;DNG~GbG~G~GND~D+G~GdG~G~GLD~D)G~GfG~G~GJD~D&G~GhG~G~GHD~D#G~GjG~G~GFD}G~GmG~G~GDDzG~GoG~G~GBDwG~GrG~G~G@DsG~GuG~G~G>DoG~GxG~G~G<DjG~G}G~G~G:D7G(DEG~G~G&G~G~G9D7G3D/G~G~G0G~G~G7D7G~G~GOG~G~G5D7G~G~GOG~G~G3D7G~G~GNG~G~G1D7G~G~GMG~G~G/D7G~G~GLG~G~G-D7G~G~GLG~G~G+D7G~G~GKG~G~G)D7G~G~GJG~G~G'D7G~G~GIG~G~G%D7G~G~GHG~G~G$D7G~G~GGG~G~G!D7G~G~GFG~G}D7G~G~GEG~G{D7G~G~GDG~GyD7G~G~GCG~GwD7G~G~GBG~GuD7G~G~GAG~GsD7G~G~G@G~GqD7G~G~G>G~GoD7G~G~G=G~GmD7G~G~G<G~GlD7G~G~G;G~GjD7G~G~G9G~GhD7G~G~G8G~GfD7G~G~G6G~GdD7G~G~G5G~GbD7G~G~G3G~G`D7G~G~G1G~G^D7G~G~G/G~G[D7G~G~G.G~GYD7G~G~G,G~GWD7G~G~G*G~GUD7G~G~G'G~GRD7G~G~G%G~GPD7G~G~G!G~GMD7G~G}G~GJD7G~GyG~GFD7G~GuG~GBD7G~GqG~G;D7G~Gk"
	do
		local A = {}
		local alpha = "!#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[]^_`abcdefghijklmnopqrstuvwxyz{|}~"
		for i = 1, #alpha do A[string.byte(alpha, i)] = i - 1 end
		local g = ZH.grid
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
			assert(#col == n and #mc == n, "Z5: the ground's column " .. i .. " does not unpack")
			H[i], M[i] = col, mc
		end
		assert(hp == #hs + 1 and mp == #ms + 1, "Z5: the ground does not unpack to its end")
		g.H, g.M = H, M
	end
	local MATNAME = { G = "Grass", D = "Ground" }
	-- the district's ground at (x, z): its voxel column's value; nil outside the district
	function ZH.groundAt(x: number, z: number): (number?, string?)
		if not ZH.inDistrict(x, z) then return nil, nil end
		local g = ZH.grid
		local i = math.floor((x - g.x0) / 4) + 1
		if i < 1 or i > g.nx then return nil, nil end
		local k = math.floor((z - g.z0) / 4) + 1 - g.k0[i]
		if k < 1 or k > g.n[i] then return nil, nil end
		return g.H[i][k] / 10, MATNAME[g.M[i][k]] or "Grass"
	end
	local height0 = W.height
	function W.height(x: number, z: number): (number, string)
		local h, m = ZH.groundAt(x, z)
		if h then return h, m :: string end
		return height0(x, z)
	end
	-- 12. THIS BLOCK'S OWN CHECK (it stands after the layout's: the same rule for its chains against every chain of the
	-- mainland): no two decks overlap but round a node both use, or where they pass over and under each other 18+ apart
	do
		local segs = {}
		for _, ch in W.Chains do
			for i = 2, #ch.pts do
				local a, b = ch.pts[i - 1], ch.pts[i]
				if i == 2 and ch.trim0 then a += (b - a).Unit * ch.trim0 end
				if i == #ch.pts and ch.trim1 then b += (a - b).Unit * ch.trim1 end
				table.insert(segs, { a = a, b = b, half = ch.width / 2, ch = ch })
			end
		end
		local function sd(ax: number, az: number, bx: number, bz: number, x: number, z: number): (number, number)
			local dx, dz = bx - ax, bz - az
			local l2 = dx * dx + dz * dz
			local u = if l2 > 0 then math.clamp(((x - ax) * dx + (z - az) * dz) / l2, 0, 1) else 0
			return math.sqrt((ax + dx * u - x) ^ 2 + (az + dz * u - z) ^ 2), u
		end
		local where = {}
		for _, ch in W.Chains do
			for i, n in ch.nodes do where[n] = ch.pts[i] end
		end
		local checked, overs = 0, 0
		for _, p in segs do
			if not ZH.mine[p.ch.name] then continue end
			for _, q in segs do
				if q == p or (ZH.mine[q.ch.name] and q.ch.name < p.ch.name) then continue end
				if q.ch == p.ch then continue end
				local reach = p.half + q.half
				if math.max(math.abs(p.a.X - q.a.X), math.abs(p.a.Z - q.a.Z)) > 200 + reach then continue end
				checked += 1
				local len = math.sqrt((p.b.X - p.a.X) ^ 2 + (p.b.Z - p.a.Z) ^ 2)
				local n = math.max(2, math.ceil(len / 2))
				for k = 0, n do
					local pp = p.a:Lerp(p.b, k / n)
					local d, u = sd(q.a.X, q.a.Z, q.b.X, q.b.Z, pp.X, pp.Z)
					if d < reach - 0.01 then
						local pq = q.a:Lerp(q.b, u)
						if math.abs(pp.Y - pq.Y) >= 18 then
							overs += 1
						else
							local shared = false
							for _, nn in p.ch.nodes do
								if table.find(q.ch.nodes, nn) and (V3(where[nn].X, 0, where[nn].Z) - V3(pp.X, 0, pp.Z)).Magnitude <= reach + 60 then shared = true end
							end
							assert(shared, ("Z5: decks overlap: %s and %s near (%.0f, %.0f)"):format(p.ch.name, q.ch.name, pp.X, pp.Z))
						end
					end
				end
			end
		end
		ZH.ownCheck = { pairs = checked, overPoints = overs }
	end
	-- 13. THE MAPS' NAMES (W.Map.roads: 75_map.lua writes them into UI/MapRoadNames' NAMES; tools/z5_data/names.json gives the
	-- same to contract M4) and the count's spots (90_check)
	for _, r in ZH.names do table.insert(W.Map.roads, r) end
	for _, c in ZH.circles do table.insert(W.Spots, { "Z5 " .. c[1], V3(c[2], 0, c[3]) }) end
end
return W
