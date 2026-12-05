-- map-expansion/75_map.lua: THE MAP (the HUD minimap and the world map) reaches the region (contracts/C_map_data.md,
-- H_maps_kit_main.md), the way city2/75_map.lua brought it to City 2. UI/MapData is the ground both maps draw
-- (UI/MapLayers: the land is the canvas's own fill; the roads come from Shared/RoadNetwork at run time and draw by
-- themselves once the bounds hold them). What a region draws is its layout's W.Map. Into MapData, each piece between the
-- region's markers (W.Map.marks: south --[[MXB]] .. --[[MXE]], the mainland --[[MXMB]] .. --[[MXME]]) inside its own
-- array, so each region's "undo" takes out only its own and the two run in either order:
--   bounds     south: its W.Bounds in place of City 2's line (the line says what was there; "undo" puts that line back
--              word for word). The mainland (overBounds: its box holds every other): its numbers over whichever line
--              stands, the line ended by a note of the numbers under them, which its "undo" puts back; south's "apply" /
--              "undo" lift that note first and lay it again after
--   water      the sea of each box of W.Map.over, in bands BAND deep: per band the box's width less the land any of its
--              lines (STEP apart) has (W.sdf <= SHORE: convex, one stretch a line, by a golden-section search and halving;
--              else marched along by W.sdf's own value, a distance, each crossing halved), each run of bands with no land
--              one rect. Beside a slanted shore a band leaves water undrawn up to BAND off the shore, so a ring of rects
--              along the shore (W.Map.shore's outline, its corners rounded as the layout rounds them) from SHORE out to
--              SHORE + BAND draws that; a piece of it reaching out of the boxes is cut to them (axis-aligned) or refused
--   sand       the beach (BEACH < W.sdf <= SHORE: 34 wide) as the same ring nearer in; the desert (W.Map.desert) as
--              bands within it and strips BAND + 1 deep along its sides, less its holes (pads that are grass)
--   urban      every grid's paved box (W.Grids)
--   buildings  every Model under Map.<W.Map.buildings> with attribute C2Rect (City 2's footprint "cx,cz,ux,uz,hw,hd")
--   districts  W.Map.name's anchor: the name on both maps
-- One marked line each into UI/MinimapPOI (the name in DISTRICTS, after HALO CITY's row, else UPTOWN's) and into
-- UI/MapRoadNames' NAMES (W.Map.roads: MapRoadNames.nameOf reads NAMES[edge.road], and RoadNetwork's chain() gives each
-- edge its chain's name as `road`, so each chain has a row). Names only: no badge, icon or marker (the user, 2026-11-21:
-- the maps mark only people, the bank, the garage and Home). The same goes into the copies in
-- ServerStorage.MT2Assets.MapOriginals where they exist (mt2/mapdata.lua makes the three scripts again from them).
-- Every new text is compiled and its data checked before anything is written.
--   mode "dry" (the counts and the lines it would write; nothing written) | "apply" (again = the same text) | "undo"
local C, mode = ...
assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
local W = C.world()
local M = W.Map
-- MAP NAMES 2026-11-24 (contract M4): the region's street names, its words and their anchors come from THE ONE TABLE
-- map_names.lua, written by map_names_text.lua into their own marked places of the three scripts (and the stored
-- copies) on every run of this builder: "apply" writes this region's part again from the table, "undo" takes it out.
-- A script from before M4's code (no markers) is left as it is there (MapData's anchors are written all the same).
local NAMES_DATA = C.load("map_names.lua")
local NAMES_TEXT = C.load("map_names_text.lua")
local SES = game:GetService("ScriptEditorService")
local UI = game:GetService("StarterPlayer").StarterPlayerScripts.UI
local B, OB = W.Bounds, W.OldBounds
local SHORE, BEACH = 20, -14 -- W.sdf at the waterline and at the beach's inland edge
local BAND = 96
local STEP = 8 -- the lines sampled across a band (between two of them a corner's round bulges under 0.02 studs)
local ARC = math.rad(10) -- round a corner, one rect per 10 degrees (its inner side a chord: under 2 studs inside the ring)
local GOLD = (math.sqrt(5) - 1) / 2
local MB, ME = "--[[" .. M.marks .. "B]]", "--[[" .. M.marks .. "E]]"

-- a number as MapData writes them (0.1 stud); turns to 0.01 degree (at 0.1 a side's rect, 4,600 long, ends 2 studs off)
local function num(v: number, places: number?): string
	local s = string.format("%." .. (places or 1) .. "f", v)
	s = string.gsub(s, "0+$", "")
	return (string.gsub(s, "%.$", ""))
end
-- a piece { cx, cz, w, h, rot } as MapData's rect
local function rect(p: { number }): string
	return ("{%s,%s,%s,%s,%s}"):format(num(p[1]), num(p[2]), num(p[3]), num(p[4]), num(p[5], 2))
end

----------------------------------------------------------------------------------------
-- LAND ON A LINE: the stretches (x0 .. x1) of the line z where W.sdf <= SHORE.
--   span (a convex shore): W.sdf is convex along a line: its least value by a golden-section search, each end of the
--     one stretch by halving
--   march (any shore): W.sdf is a distance, so it cannot reach SHORE nearer than its own value off it: steps of that
--     (at least 1: no land or water of the layout is thinner), each crossing halved to 0.01
----------------------------------------------------------------------------------------
local function span(z: number, x0: number, x1: number): { { number } }
	local lo, hi = x0, x1
	while hi - lo > 0.01 do
		local a, b = hi - GOLD * (hi - lo), lo + GOLD * (hi - lo)
		if W.sdf(a, z) < W.sdf(b, z) then hi = b else lo = a end
	end
	local mid = (lo + hi) / 2
	if W.sdf(mid, z) > SHORE then
		return {}
	end
	local function edge(out: number): number
		local inn = mid
		while math.abs(out - inn) > 0.01 do
			local m = (out + inn) / 2
			if W.sdf(m, z) <= SHORE then inn = m else out = m end
		end
		return inn
	end
	return { { edge(x0), edge(x1) } }
end
local function march(z: number, x0: number, x1: number): { { number } }
	local out, start = {}, nil
	local x, v = x0, W.sdf(x0, z) - SHORE
	if v <= 0 then start = x0 end
	while x < x1 do
		local nx = math.min(x1, x + math.max(math.abs(v), 1))
		local nv = W.sdf(nx, z) - SHORE
		if (nv <= 0) ~= (v <= 0) then
			local a, b = x, nx -- (a on the side of v)
			while b - a > 0.01 do
				local m = (a + b) / 2
				if (W.sdf(m, z) - SHORE <= 0) == (v <= 0) then a = m else b = m end
			end
			if v <= 0 then
				table.insert(out, { start, a })
				start = nil
			else
				start = b
			end
		end
		x, v = nx, nv
	end
	if start then table.insert(out, { start, x1 }) end
	return out
end
local stretches = if M.convex then span else march

----------------------------------------------------------------------------------------
-- THE SEA IN BANDS, box by box of W.Map.over
----------------------------------------------------------------------------------------
local water, landBands, runs = {}, 0, 0
for _, box in M.over do
	local run: number? = nil -- where the run of bands with no land began
	local function open(z0: number, z1: number)
		table.insert(water, { (box.x0 + box.x1) / 2, (z0 + z1) / 2, box.x1 - box.x0, z1 - z0, 0 })
		runs += 1
	end
	local z0 = box.z0
	while z0 < box.z1 do
		local z1 = math.min(z0 + BAND, box.z1)
		local n = math.ceil((z1 - z0) / STEP)
		local land = {}
		for j = 0, n do
			for _, st in stretches(z0 + (z1 - z0) * j / n, box.x0, box.x1) do table.insert(land, st) end
		end
		if #land == 0 then
			run = run or z0
		else
			if run then
				open(run, z0)
				run = nil
			end
			landBands += 1
			-- the box's width less the land's stretches
			table.sort(land, function(p, q) return p[1] < q[1] end)
			local from = box.x0
			for _, st in land do
				if st[1] > from then table.insert(water, { (from + st[1]) / 2, (z0 + z1) / 2, st[1] - from, z1 - z0, 0 }) end
				from = math.max(from, st[2])
			end
			if box.x1 > from then table.insert(water, { (from + box.x1) / 2, (z0 + z1) / 2, box.x1 - from, z1 - z0, 0 }) end
		end
		z0 = z1
	end
	if run then open(run, box.z1) end
end

----------------------------------------------------------------------------------------
-- THE SHORE RING. The outline: W.Map.shore's corners, the land left of each side, each outward corner rounded by the
-- circle `round` in from both its sides (as the layout rounds it; its centre the corner of the polygon moved in); an
-- inward corner (the shore turning away from the sea: the mainland's two at the north cape) stays sharp. ring(o0, o1):
-- the band o0 .. o1 studs off the shore (W.sdf) as one rect along each side and, round each outward corner, one per ARC
-- holding its slice of the round. At an inward corner a side's rect stops where its inner edge (o0 off the shore) meets
-- the other side's, so neither reaches nearer the shore than o0.
----------------------------------------------------------------------------------------
local corners, ROUND = M.shore.corners, M.shore.round
local sides, centres, turns = {}, {}, {}
for i, a in corners do
	local b = corners[i % #corners + 1]
	local d = Vector2.new(b[1] - a[1], b[2] - a[2]).Unit
	sides[i] = { dir = d, out = Vector2.new(d.Y, -d.X) }
end
for i, a in corners do
	local o0, o1 = sides[(i - 2) % #corners + 1].out, sides[i].out
	centres[i] = Vector2.new(a[1], a[2]) - (o0 + o1) * (ROUND / (1 + o0:Dot(o1)))
	turns[i] = (math.atan2(o1.Y, o1.X) - math.atan2(o0.Y, o0.X)) % (2 * math.pi) -- (over pi: an inward corner)
end
-- a side's end at the inward corner i, on the line through the centres: `sign` 1 = the side leaving the corner
local function inwardEnd(i: number, s: any, o0: number, sign: number): Vector2
	local v = Vector2.new(corners[i][1], corners[i][2])
	return v + s.dir * (sign * o0 * math.tan((2 * math.pi - turns[i]) / 2)) - s.out * ROUND
end
local function ring(o0: number, o1: number): { { number } }
	local out = {}
	local r0, r1 = ROUND + o0, ROUND + o1
	for i, c in centres do
		local s, before = sides[i], sides[(i - 2) % #corners + 1].out
		local turn = turns[i]
		if turn < math.pi then
			local a = math.atan2(before.Y, before.X)
			local k = math.ceil(turn / ARC)
			local h = turn / k / 2
			local inner = r0 * math.cos(h)
			for j = 1, k do
				local m = a + turn * (j - 0.5) / k
				local at = c + Vector2.new(math.cos(m), math.sin(m)) * ((inner + r1) / 2)
				table.insert(out, { at.X, at.Y, 2 * r1 * math.sin(h), r1 - inner, math.deg(m) + 90 })
			end
		end
		local nxt = i % #centres + 1
		local p = if turn < math.pi then c else inwardEnd(i, s, o0, 1)
		local q = if turns[nxt] < math.pi then centres[nxt] else inwardEnd(nxt, s, o0, -1)
		local at = (p + q) / 2 + s.out * ((r0 + r1) / 2)
		table.insert(out, { at.X, at.Y, (q - p).Magnitude, o1 - o0, math.deg(math.atan2(s.dir.Y, s.dir.X)) })
	end
	return out
end
-- pieces kept to the boxes of W.Map.over: a piece whose box lies in them as it is; an axis-aligned one cut to them; a
-- slanted one reaching out of them refused (the mainland's only piece out of them is its south side, straight along
-- z 2,290, which runs on through the old map's box)
local function within(list: { { number } }): { { number } }
	local out = {}
	for _, p in list do
		local c, sn = math.abs(math.cos(math.rad(p[5]))), math.abs(math.sin(math.rad(p[5])))
		local hx, hz = (p[3] * c + p[4] * sn) / 2, (p[3] * sn + p[4] * c) / 2
		local x0, x1, z0, z1 = p[1] - hx, p[1] + hx, p[2] - hz, p[2] + hz
		local cover, cut = 0, {}
		for _, b in M.over do
			local ax0, ax1, az0, az1 = math.max(x0, b.x0), math.min(x1, b.x1), math.max(z0, b.z0), math.min(z1, b.z1)
			if ax1 > ax0 and az1 > az0 then
				cover += (ax1 - ax0) * (az1 - az0)
				table.insert(cut, { (ax0 + ax1) / 2, (az0 + az1) / 2, ax1 - ax0, az1 - az0, 0 })
			end
		end
		if cover >= (x1 - x0) * (z1 - z0) * (1 - 1e-9) then
			table.insert(out, p)
		else
			assert(math.min(c, sn) < 1e-6, ("a slanted piece of the map at (%.0f, %.0f) reaches out of the region's boxes"):format(p[1], p[2]))
			for _, q in cut do table.insert(out, q) end
		end
	end
	return out
end
local bandRects = #water
for _, p in within(ring(SHORE, SHORE + BAND + 1)) do -- (+1: the rects are written to 0.1 stud)
	table.insert(water, p)
end
local sand = within(ring(BEACH, SHORE))

----------------------------------------------------------------------------------------
-- THE DESERT (W.Map.desert: a convex polygon, every inner corner 90 degrees or more, so a strip along a side stays in
-- it): per band of BAND the stretch all its lines (STEP apart) lie in, less the holes across the band; along each side a
-- strip BAND + 1 deep (the bands' steps beside a slanted side are under that), less the stretch of it whose
-- cross-sections meet a hole (beside a hole, up to the strip's depth x the side's slant stays bare)
----------------------------------------------------------------------------------------
local desertRects = 0
if M.desert then
	local poly, holes = M.desert.poly, M.desert.holes
	local area = 0
	for i, a in poly do
		local b = poly[i % #poly + 1]
		area += a[1] * b[2] - b[1] * a[2]
	end
	for i, a in poly do
		local p, q = poly[(i - 2) % #poly + 1], poly[i % #poly + 1]
		local d0, d1 = Vector2.new(a[1] - p[1], a[2] - p[2]), Vector2.new(q[1] - a[1], q[2] - a[2])
		assert((d0.X * d1.Y - d0.Y * d1.X) * area > 0 and d0:Dot(d1) >= 0, "the desert is not convex with corners of 90 degrees or more")
	end
	-- the polygon's stretch on the line z
	local function across(z: number): (number?, number?)
		local lo, hi = math.huge, -math.huge
		for i, a in poly do
			local b = poly[i % #poly + 1]
			if (a[2] - z) * (b[2] - z) <= 0 then
				if a[2] == b[2] then
					lo, hi = math.min(lo, a[1], b[1]), math.max(hi, a[1], b[1])
				else
					local x = a[1] + (z - a[2]) * (b[1] - a[1]) / (b[2] - a[2])
					lo, hi = math.min(lo, x), math.max(hi, x)
				end
			end
		end
		if lo > hi then
			return nil, nil
		end
		return lo, hi
	end
	-- lo .. hi less the cuts { from, to }, as stretches longer than 0.1
	local function less(lo: number, hi: number, cuts: { { number } }): { { number } }
		table.sort(cuts, function(u, v) return u[1] < v[1] end)
		local list, from = {}, lo
		for _, c in cuts do
			local to = math.min(c[1], hi)
			if to - from > 0.1 then table.insert(list, { from, to }) end
			from = math.max(from, c[2])
		end
		if hi - from > 0.1 then table.insert(list, { from, hi }) end
		return list
	end
	local pieces = {}
	local zMin, zMax = math.huge, -math.huge
	for _, v in poly do zMin, zMax = math.min(zMin, v[2]), math.max(zMax, v[2]) end
	local z0 = zMin
	while z0 < zMax do
		local z1 = math.min(z0 + BAND, zMax)
		local n = math.ceil((z1 - z0) / STEP)
		local lo, hi = -math.huge, math.huge
		for j = 0, n do
			local l, r = across(z0 + (z1 - z0) * j / n)
			if not l then
				lo, hi = math.huge, -math.huge
				break
			end
			lo, hi = math.max(lo, l), math.min(hi, r)
		end
		local cuts = {}
		for _, h in holes do
			if h.z1 > z0 and h.z0 < z1 then table.insert(cuts, { h.x0, h.x1 }) end
		end
		for _, st in less(lo, hi, cuts) do
			table.insert(pieces, { (st[1] + st[2]) / 2, (z0 + z1) / 2, st[2] - st[1], z1 - z0, 0 })
		end
		z0 = z1
	end
	local deep = BAND + 1
	-- the stretch along a side (from A, along d) whose strip's cross-sections meet the hole h: h's box clipped to the
	-- strip (0 .. deep in along inn), seen along the side; nil when they do not meet
	local function meeting(h: any, A: Vector2, d: Vector2, inn: Vector2): { number }?
		local shape = {}
		for _, k in { { h.x0, h.z0 }, { h.x1, h.z0 }, { h.x1, h.z1 }, { h.x0, h.z1 } } do
			local v = Vector2.new(k[1], k[2]) - A
			table.insert(shape, { v:Dot(d), v:Dot(inn) })
		end
		for _, keep in { 1, -1 } do -- (in: s >= 0, then s <= deep)
			local held = {}
			for i, p in shape do
				local q = shape[i % #shape + 1]
				local fp = if keep > 0 then p[2] else deep - p[2]
				local fq = if keep > 0 then q[2] else deep - q[2]
				if fp >= 0 then table.insert(held, p) end
				if (fp >= 0) ~= (fq >= 0) then
					local k = fp / (fp - fq)
					table.insert(held, { p[1] + (q[1] - p[1]) * k, p[2] + (q[2] - p[2]) * k })
				end
			end
			shape = held
		end
		if #shape == 0 then
			return nil
		end
		local t0, t1 = math.huge, -math.huge
		for _, p in shape do t0, t1 = math.min(t0, p[1]), math.max(t1, p[1]) end
		return { t0, t1 }
	end
	for i, a in poly do
		local b = poly[i % #poly + 1]
		local A, E = Vector2.new(a[1], a[2]), Vector2.new(b[1], b[2])
		local d, len = (E - A).Unit, (E - A).Magnitude
		local inn = if area > 0 then Vector2.new(-d.Y, d.X) else Vector2.new(d.Y, -d.X)
		local cuts = {}
		for _, h in holes do
			local c = meeting(h, A, d, inn)
			if c then table.insert(cuts, c) end
		end
		for _, st in less(0, len, cuts) do
			local at = A + d * ((st[1] + st[2]) / 2) + inn * (deep / 2)
			table.insert(pieces, { at.X, at.Y, st[2] - st[1], deep, math.deg(math.atan2(d.Y, d.X)) })
		end
	end
	for _, p in within(pieces) do
		table.insert(sand, p)
		desertRects += 1
	end
end

----------------------------------------------------------------------------------------
-- THE PAVING, THE FOOTPRINTS AND THE NAME
----------------------------------------------------------------------------------------
local urban = {}
for _, g in W.Grids do
	local P = g.paved
	if P then table.insert(urban, { (P.x0 + P.x1) / 2, (P.z0 + P.z1) / 2, P.x1 - P.x0, P.z1 - P.z0, 0 }) end
end
local buildings = {}
local built = M.buildings and C.map:FindFirstChild(M.buildings)
for _, m in (if built then built:GetDescendants() else {}) do
	local t = string.split(m:GetAttribute("C2Rect") or "", ",")
	if m:IsA("Model") and #t == 6 then
		local ux, uz = tonumber(t[3]), tonumber(t[4])
		table.insert(buildings, { tonumber(t[1]), tonumber(t[2]), tonumber(t[5]) * 2, tonumber(t[6]) * 2, math.deg(math.atan2(uz, ux)) })
	end
end
local function texts(list: { { number } }): { string }
	local out = {}
	for _, p in list do table.insert(out, rect(p)) end
	return out
end
local DISTRICT = ("%s%s={%s,%s},%s"):format(MB, M.name.id, num(M.name.x), num(M.name.z), ME)
local add = { water = texts(water), sand = texts(sand), urban = texts(urban), buildings = texts(buildings) }

----------------------------------------------------------------------------------------
-- THE TEXTS. The anchors are the lines as they stand in the place today (src = Studio).
----------------------------------------------------------------------------------------
local BASE_LINE = "bounds = { -2300, -1550, 11150, 2950 }, --[[C2 bounds: max x was 3600]]"
local OWN_LINE = if M.overBounds then nil
	else ("bounds = { %d, %d, %d, %d }, --[[MX bounds: max x was %d, max z %d]]"):format(B.x0, B.z0, B.x1, B.z1, OB.x1, OB.z1)
local LINE = "\n\tbounds = { (%-?%d+), (%-?%d+), (%-?%d+), (%-?%d+) }, ([^\n]*)"
local NOTE = "%-%-%[%[MXM bounds: under them (%-?%d+), (%-?%d+), (%-?%d+), (%-?%d+)%]%]"
local MARKED = "%-%-%[%[" .. M.marks .. "B%]%].-%-%-%[%[" .. M.marks .. "E%]%]"
local HALO_ROW = '\t{ id = "HaloCity", label = "HALO CITY" }, -- CITY2 ([update 2 tree/city2/75_map.lua; anchor in MapData.districts)\n'
local UPTOWN_ROW = '\t{ id = "Uptown", label = "UPTOWN" },\n'
local POI_ROW = ('\t{ id = "%s", label = "%s" }, -- %s ([update 2 tree/map-expansion/75_map.lua; anchor in MapData.districts)\n'):format(M.name.id,
	M.name.label, M.row)
local NAMES_END = "\n}\nMapRoadNames.NAMES = NAMES\n"
local ROAD_ROW
do
	local parts = {}
	for _, r in M.roads do table.insert(parts, ('%s = "%s", '):format(r[1], r[2])) end
	ROAD_ROW = "\t" .. table.concat(parts) .. "-- " .. M.row .. " ([update 2 tree/map-expansion/75_map.lua)\n"
end

local function compile(src: string, name: string): () -> any
	local fn, err = loadstring(src, "=" .. name)
	assert(fn, name .. " does not compile: " .. tostring(err))
	return fn
end
-- src without `line` where it stands
local function drop(src: string, line: string): string
	local a, b = string.find(src, line, 1, true)
	return if a then string.sub(src, 1, a - 1) .. string.sub(src, b + 1) else src
end
-- src with `old` replaced by `new` where it stands
local function swap(src: string, old: string, new: string): string
	local a, b = string.find(src, old, 1, true)
	return if a then string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1) else src
end
-- how many times `line` stands in src
local function times(src: string, line: string): number
	local n, at = 0, 1
	while true do
		local _, e = string.find(src, line, at, true)
		if not e then
			return n
		end
		n, at = n + 1, e + 1
	end
end

-- the mainland's note lifted off the bounds line: the text with the numbers under it back on the line, and the numbers
-- the line had (nil: no note)
local function lift(src: string): (string, { number }?)
	local a, b, x0, z0, x1, z1, rest = string.find(src, LINE)
	assert(a, "MapData: no bounds line")
	local s, _, u0, v0, u1, v1 = string.find(rest, NOTE .. "$")
	if not s then
		return src, nil
	end
	local line = ("\n\tbounds = { %s, %s, %s, %s }, %s"):format(u0, v0, u1, v1, string.sub(rest, 1, s - 1))
	return string.sub(src, 1, a - 1) .. line .. string.sub(src, b + 1), { tonumber(x0), tonumber(z0), tonumber(x1), tonumber(z1) }
end
-- the mainland's numbers laid over the bounds line (the box of both), with the note of those under them
local function lay(src: string, box: { number }): string
	local a, b, x0, z0, x1, z1, rest = string.find(src, LINE)
	assert(a, "MapData: no bounds line")
	local line = ("\n\tbounds = { %d, %d, %d, %d }, %s--[[MXM bounds: under them %s, %s, %s, %s]]"):format(math.min(tonumber(x0), box[1]),
		math.min(tonumber(z0), box[2]), math.max(tonumber(x1), box[3]), math.max(tonumber(z1), box[4]), rest, x0, z0, x1, z1)
	return string.sub(src, 1, a - 1) .. line .. string.sub(src, b + 1)
end
-- MapData without this region's pieces (south: City 2's bounds line back), the mainland's note as it was
local function dataUndo(src: string): string
	local s, over = lift(src)
	s = string.gsub(s, MARKED, "")
	if OWN_LINE then
		s = swap(s, OWN_LINE, BASE_LINE)
		return if over then lay(s, over) else s
	end
	return s
end
local function dataApply(src: string): string
	local s, over = lift(src)
	s = string.gsub(s, MARKED, "")
	if OWN_LINE then
		s = swap(s, OWN_LINE, BASE_LINE)
		assert(string.find(s, BASE_LINE, 1, true), "MapData: the bounds line was not found")
		s = swap(s, BASE_LINE, OWN_LINE)
	else
		over = { B.x0, B.z0, B.x1, B.z1 }
	end
	for key, list in add do
		local _, e = string.find(s, "\n\t" .. key .. " = {", 1, true)
		assert(e, "MapData: no array " .. key)
		if #list > 0 then
			s = string.sub(s, 1, e) .. MB .. table.concat(list, ",") .. "," .. ME .. string.sub(s, e + 1)
		end
	end
	local _, e = string.find(s, "\n\tdistricts = {", 1, true)
	assert(e, "MapData: no districts")
	s = string.sub(s, 1, e) .. DISTRICT .. string.sub(s, e + 1)
	return if over then lay(s, over) else s
end
-- the new MapData's data against the same without this region's pieces: exactly its rows, its anchor; the bounds hold
-- the region's box (off: south's are City 2's again unless the mainland's note stands; the mainland's note is gone)
local function dataCheck(res: string, src: string): string
	local data, base = compile(res, "MapData")(), compile(dataUndo(src), "MapData")()
	local on = mode ~= "undo"
	for key, list in add do
		assert(#data[key] == #base[key] + (if on then #list else 0), "MapData: " .. key .. " is not its old rows + this builder's")
	end
	local k, b = data.districts[M.name.id], data.bounds
	assert(if on then k ~= nil and k[1] == M.name.x and k[2] == M.name.z else k == nil, "MapData: the " .. M.name.id .. " anchor")
	local noted = string.find(res, NOTE) ~= nil
	if on then
		assert(b[1] <= B.x0 and b[2] <= B.z0 and b[3] >= B.x1 and b[4] >= B.z1, "MapData: the bounds do not hold the region's")
	elseif M.overBounds then
		assert(not noted, "MapData: the mainland's bounds note still stands")
	elseif not noted then
		assert(b[1] == OB.x0 and b[2] == OB.z0 and b[3] == OB.x1 and b[4] == OB.z1, "MapData: the bounds")
	end
	return ("water %d, sand %d, urban %d, buildings %d, shore points %d, bounds { %s }%s"):format(#data.water, #data.sand, #data.urban,
		#data.buildings, #data.shore // 2, table.concat(b, ", "), if noted then " (the mainland's note on the line)" else "")
end
local function poiApply(src: string): string
	src = drop(src, POI_ROW)
	local _, e = string.find(src, HALO_ROW, 1, true)
	if not e then
		_, e = string.find(src, UPTOWN_ROW, 1, true)
	end
	assert(e, "MinimapPOI: neither the HALO CITY row nor the UPTOWN row was found")
	return string.sub(src, 1, e) .. POI_ROW .. string.sub(src, e + 1)
end
local function roadsApply(src: string): string
	src = drop(src, ROAD_ROW)
	local a = string.find(src, NAMES_END, 1, true)
	assert(a, "MapRoadNames: the end of NAMES was not found")
	return string.sub(src, 1, a) .. ROAD_ROW .. string.sub(src, a + 1)
end
-- a script with one marked line: it compiles, and the line stands once (none after "undo")
local function rowCheck(name: string, line: string): (string) -> string
	return function(res: string): string
		compile(res, name)
		local n = times(res, line)
		assert(n == (if mode == "undo" then 0 else 1), name .. ": this builder's row stands " .. n .. " times")
		return "this builder's row " .. n
	end
end
local JOBS = {
	{ script = "MapData", apply = dataApply, undo = dataUndo, check = dataCheck },
	{ script = "MinimapPOI", apply = poiApply, undo = function(s: string): string return drop(s, POI_ROW) end, check = rowCheck("MinimapPOI", POI_ROW) },
	{ script = "MapRoadNames", apply = roadsApply, undo = function(s: string): string return drop(s, ROAD_ROW) end, check = rowCheck("MapRoadNames", ROAD_ROW) },
}

----------------------------------------------------------------------------------------
-- EVERY TARGET WORKED OUT AND CHECKED, THEN WRITTEN
----------------------------------------------------------------------------------------
local mt2 = game:GetService("ServerStorage"):FindFirstChild("MT2Assets")
local originals = mt2 and mt2:FindFirstChild("MapOriginals")
local out = { ("%s adds: water %d (%d in bands: %d bands with land, %d runs without; %d round the shore), sand %d (%d of the desert), urban %d, "
	.. "buildings %d, %s (%s, %s); bounds x %d .. %d, z %d .. %d"):format(C.label, #water, bandRects, landBands, runs, #water - bandRects,
	#sand, desertRects, #urban, #buildings, M.name.id, num(M.name.x), num(M.name.z), B.x0, B.x1, B.z0, B.z1) }
local writes = {}
for _, job in JOBS do
	local module = UI[job.script]
	local targets = { { "UI." .. job.script, SES:GetEditorSource(module), function(s: string)
		SES:UpdateSourceAsync(module, function() return s end)
	end } }
	local kept = originals and originals:FindFirstChild(job.script)
	if kept and kept:IsA("StringValue") then
		table.insert(targets, { "MT2Assets.MapOriginals." .. job.script, kept.Value, function(s: string) kept.Value = s end })
	end
	for _, t in targets do
		local res = if mode == "undo" then job.undo(t[2]) else job.apply(t[2])
		local named -- MAP NAMES 2026-11-24
		res, named = NAMES_TEXT.emit(job.script, res, NAMES_DATA, { W.region }, mode)
		table.insert(out, ("%s: %d -> %d bytes; %s; %s"):format(t[1], #t[2], #res, job.check(res, t[2]), named))
		table.insert(writes, { t[3], res })
	end
end
if mode == "dry" then
	table.insert(out, 1, "DRY RUN (nothing written)")
	local bounds = OWN_LINE
		or ("bounds { x0, z0, x1, z1 } of the line standing grown to hold { %d, %d, %d, %d }, a note of the old ones at its end"):format(B.x0, B.z0, B.x1, B.z1)
	for _, line in { bounds, DISTRICT, POI_ROW, ROAD_ROW } do
		table.insert(out, "writes: " .. string.gsub(line, "[\t\n]", ""))
	end
	return table.concat(out, "\n")
end
C.waypoint("Before " .. C.label .. " map data (" .. mode .. ")")
for _, w in writes do
	w[1](w[2])
end
C.waypoint(C.label .. " map data (" .. mode .. ")")
return table.concat(out, "\n")
