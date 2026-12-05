-- map-expansion/75_map.lua: THE MAP (the HUD minimap and the world map) reaches stage 1 (contracts/C_map_data.md), the
-- way city2/75_map.lua brought it to City 2. UI/MapData is the ground both maps draw (UI/MapLayers; the roads come from
-- Shared/RoadNetwork at run time and draw by themselves once the bounds hold them). Into MapData, each piece between
-- --[[MXB]] .. --[[MXE]] inside its own array:
--   bounds     W.Bounds; the line says what they were ("undo" puts the old line back word for word)
--   water      the sea of the new bounds south of W.OldBounds (nothing north of it): in bands BAND deep, per band one rect
--              west of the island and one east of it, found from W.sdf (water where it is over SHORE; the island is
--              convex, so a band's land is one stretch); each run of bands with no land one rect. A band's rect stops
--              where the band's land starts, so beside a slanted shore it leaves water undrawn up to BAND off the shore
--              (by the island's flat north and south shores, wedges about 2,300 long): a ring of rects round the island,
--              from the shore out to SHORE + BAND, draws that water
--   sand       the beach (BEACH < W.sdf <= SHORE: 34 wide everywhere) as the same ring nearer in: along the island's
--              outline (W.Island), a rect by each side and, round each rounded corner, one per ARC
--   urban      City C's paved box (W.CityC.paved)
--   buildings  every Model under Map.MXBuildings with attribute C2Rect (City 2's footprint "cx,cz,ux,uz,hw,hd")
--   districts  CoralKey = the middle of the ring road's box: the name CORAL KEY on both maps
-- One marked line each into UI/MinimapPOI (CORAL KEY in DISTRICTS, after HALO CITY's row, else UPTOWN's) and into
-- UI/MapRoadNames' NAMES (the new highways: MapRoadNames.nameOf reads NAMES[edge.road], and RoadNetwork's chain() gives
-- each edge its chain's name as `road`, so each of the bridges' three chains has a row, and the ring road CRing). Names
-- only: no badge, icon or marker (the user, 2026-11-21: the maps mark only people, the bank, the garage and Home).
-- The same goes into the copies in ServerStorage.MT2Assets.MapOriginals where they exist (mt2/mapdata.lua makes the three
-- scripts again from them). Every new text is compiled and its data checked before anything is written.
--   mode "dry" (the counts and the lines it would write; nothing written) | "apply" (again = the same text) | "undo"
local C, mode = ...
assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
local W = C.world()
local SES = game:GetService("ScriptEditorService")
local UI = game:GetService("StarterPlayer").StarterPlayerScripts.UI
local B, OB = W.Bounds, W.OldBounds
local SHORE, BEACH = 20, -14 -- W.sdf at the waterline and at the beach's inland edge
local BAND = 96
local STEP = 8 -- the lines sampled across a band (between two of them a corner's round bulges under 0.02 studs)
local ARC = math.rad(10) -- round a corner, one rect per 10 degrees (its inner side a chord: under 2 studs inside the ring)
local GOLD = (math.sqrt(5) - 1) / 2

-- a number as MapData writes them (0.1 stud); turns to 0.01 degree (at 0.1 a side's rect, 4,600 long, ends 2 studs off)
local function num(v: number, places: number?): string
	local s = string.format("%." .. (places or 1) .. "f", v)
	s = string.gsub(s, "0+$", "")
	return (string.gsub(s, "%.$", ""))
end
local function rect(cx: number, cz: number, w: number, h: number, rot: number?): string
	return ("{%s,%s,%s,%s,%s}"):format(num(cx), num(cz), num(w), num(h), num(rot or 0, 2))
end

----------------------------------------------------------------------------------------
-- THE SEA IN BANDS. span(z): the island's stretch along the line at z (where W.sdf <= SHORE), nil off it. W.sdf is convex
-- along a line (the island is convex): its least value by a golden-section search, each end of the stretch by halving.
----------------------------------------------------------------------------------------
local function span(z: number): (number?, number?)
	local lo, hi = B.x0, B.x1
	while hi - lo > 0.01 do
		local a, b = hi - GOLD * (hi - lo), lo + GOLD * (hi - lo)
		if W.sdf(a, z) < W.sdf(b, z) then hi = b else lo = a end
	end
	local mid = (lo + hi) / 2
	if W.sdf(mid, z) > SHORE then
		return nil, nil
	end
	local function edge(out: number): number
		local inn = mid
		while math.abs(out - inn) > 0.01 do
			local m = (out + inn) / 2
			if W.sdf(m, z) <= SHORE then inn = m else out = m end
		end
		return inn
	end
	return edge(B.x0), edge(B.x1)
end
local water, landBands, runs = {}, 0, 0
do
	local run: number? = nil -- where the run of bands with no land began
	local function open(z0: number, z1: number)
		table.insert(water, rect((B.x0 + B.x1) / 2, (z0 + z1) / 2, B.x1 - B.x0, z1 - z0))
		runs += 1
	end
	local z0 = OB.z1
	while z0 < B.z1 do
		local z1 = math.min(z0 + BAND, B.z1)
		local n = math.ceil((z1 - z0) / STEP)
		local L, R = math.huge, -math.huge
		for j = 0, n do
			local l, r = span(z0 + (z1 - z0) * j / n)
			if l and r then L, R = math.min(L, l), math.max(R, r) end
		end
		if L > R then
			run = run or z0
		else
			if run then
				open(run, z0)
				run = nil
			end
			landBands += 1
			table.insert(water, rect((B.x0 + L) / 2, (z0 + z1) / 2, L - B.x0, z1 - z0))
			table.insert(water, rect((R + B.x1) / 2, (z0 + z1) / 2, B.x1 - R, z1 - z0))
		end
		z0 = z1
	end
	if run then open(run, B.z1) end
end

----------------------------------------------------------------------------------------
-- THE SHORE RING. The island's outline: W.Island's corners, the land left of each side, each corner rounded by the circle
-- `round` in from both its sides (as layout.lua rounds it). ring(o0, o1): the band o0 .. o1 studs off the shore (W.sdf)
-- as one rect along each side and, round each corner, one per ARC holding its slice of the round.
----------------------------------------------------------------------------------------
local corners, ROUND = W.Island.corners, W.Island.round
local sides, centres = {}, {}
for i, a in corners do
	local b = corners[i % #corners + 1]
	local d = Vector2.new(b[1] - a[1], b[2] - a[2]).Unit
	sides[i] = { dir = d, out = Vector2.new(d.Y, -d.X) }
end
for i, a in corners do
	local o0, o1 = sides[(i - 2) % #corners + 1].out, sides[i].out
	centres[i] = Vector2.new(a[1], a[2]) - (o0 + o1) * (ROUND / (1 + o0:Dot(o1)))
end
local function ring(o0: number, o1: number): { string }
	local out = {}
	local r0, r1 = ROUND + o0, ROUND + o1
	for i, c in centres do
		local s, before = sides[i], sides[(i - 2) % #corners + 1].out
		local a = math.atan2(before.Y, before.X)
		local turn = (math.atan2(s.out.Y, s.out.X) - a) % (2 * math.pi)
		local k = math.ceil(turn / ARC)
		local h = turn / k / 2
		local inner = r0 * math.cos(h)
		for j = 1, k do
			local m = a + turn * (j - 0.5) / k
			local at = c + Vector2.new(math.cos(m), math.sin(m)) * ((inner + r1) / 2)
			table.insert(out, rect(at.X, at.Y, 2 * r1 * math.sin(h), r1 - inner, math.deg(m) + 90))
		end
		local nxt = centres[i % #centres + 1]
		local at = (c + nxt) / 2 + s.out * ((r0 + r1) / 2)
		table.insert(out, rect(at.X, at.Y, (nxt - c).Magnitude, o1 - o0, math.deg(math.atan2(s.dir.Y, s.dir.X))))
	end
	return out
end
local bandRects = #water
for _, r in ring(SHORE, SHORE + BAND + 1) do -- (+1: the rects are written to 0.1 stud)
	table.insert(water, r)
end
local sand = ring(BEACH, SHORE)

----------------------------------------------------------------------------------------
-- THE CITY AND ITS NAME
----------------------------------------------------------------------------------------
local P = W.CityC.paved
local urban = { rect((P.x0 + P.x1) / 2, (P.z0 + P.z1) / 2, P.x1 - P.x0, P.z1 - P.z0) }
local buildings = {}
local built = C.map:FindFirstChild("MXBuildings")
for _, m in (if built then built:GetDescendants() else {}) do
	local t = string.split(m:GetAttribute("C2Rect") or "", ",")
	if m:IsA("Model") and #t == 6 then
		local ux, uz = tonumber(t[3]), tonumber(t[4])
		table.insert(buildings, rect(tonumber(t[1]), tonumber(t[2]), tonumber(t[5]) * 2, tonumber(t[6]) * 2, math.deg(math.atan2(uz, ux))))
	end
end
local RING = W.CityC.ring
local KEY_X, KEY_Z = (RING.x0 + RING.x1) / 2, (RING.z0 + RING.z1) / 2
local DISTRICT = ("--[[MXB]]CoralKey={%s,%s},--[[MXE]]"):format(num(KEY_X), num(KEY_Z))
local add = { water = water, sand = sand, urban = urban, buildings = buildings }

----------------------------------------------------------------------------------------
-- THE TEXTS. The anchors are the lines as they stand in the place today (src = Studio).
----------------------------------------------------------------------------------------
local OLD_BOUNDS = "bounds = { -2300, -1550, 11150, 2950 }, --[[C2 bounds: max x was 3600]]"
local NEW_BOUNDS = ("bounds = { %d, %d, %d, %d }, --[[MX bounds: max x was %d, max z %d]]"):format(B.x0, B.z0, B.x1, B.z1, OB.x1, OB.z1)
local MARKED = "%-%-%[%[MXB%]%].-%-%-%[%[MXE%]%]"
local HALO_ROW = '\t{ id = "HaloCity", label = "HALO CITY" }, -- CITY2 ([update 2 tree/city2/75_map.lua; anchor in MapData.districts)\n'
local UPTOWN_ROW = '\t{ id = "Uptown", label = "UPTOWN" },\n'
local POI_ROW = '\t{ id = "CoralKey", label = "CORAL KEY" }, -- MX SOUTH ([update 2 tree/map-expansion/75_map.lua; anchor in MapData.districts)\n'
local NAMES_END = "\n}\nMapRoadNames.NAMES = NAMES\n"
local ROAD_ROW = '\tCoastBridge = "Coast Bridge", CoastBridgeStub0 = "Coast Bridge", CoastBridgeStub1 = "Coast Bridge", '
	.. 'HaloBridge = "Halo Bridge", HaloBridgeStub0 = "Halo Bridge", HaloBridgeStub1 = "Halo Bridge", CRing = "Coral Loop", '
	.. '-- MX SOUTH ([update 2 tree/map-expansion/75_map.lua)\n'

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

local function dataUndo(src: string): string
	src = string.gsub(src, MARKED, "")
	local a, b = string.find(src, NEW_BOUNDS, 1, true)
	return if a then string.sub(src, 1, a - 1) .. OLD_BOUNDS .. string.sub(src, b + 1) else src
end
local function dataApply(src: string): string
	src = dataUndo(src)
	local a, b = string.find(src, OLD_BOUNDS, 1, true)
	assert(a, "MapData: the bounds line was not found")
	src = string.sub(src, 1, a - 1) .. NEW_BOUNDS .. string.sub(src, b + 1)
	for key, list in add do
		local _, e = string.find(src, "\n\t" .. key .. " = {", 1, true)
		assert(e, "MapData: no array " .. key)
		if #list > 0 then
			src = string.sub(src, 1, e) .. "--[[MXB]]" .. table.concat(list, ",") .. ",--[[MXE]]" .. string.sub(src, e + 1)
		end
	end
	local _, e = string.find(src, "\n\tdistricts = {", 1, true)
	assert(e, "MapData: no districts")
	return string.sub(src, 1, e) .. DISTRICT .. string.sub(src, e + 1)
end
-- the new MapData's data against the same without this builder's pieces: exactly its rows, its anchor and bounds
local function dataCheck(res: string, src: string): string
	local data, base = compile(res, "MapData")(), compile(dataUndo(src), "MapData")()
	local on = mode ~= "undo"
	for key, list in add do
		assert(#data[key] == #base[key] + (if on then #list else 0), "MapData: " .. key .. " is not its old rows + this builder's")
	end
	local k, b = data.districts.CoralKey, data.bounds
	assert(if on then k ~= nil and k[1] == KEY_X and k[2] == KEY_Z else k == nil, "MapData: the CoralKey anchor")
	assert(b[3] == (if on then B.x1 else OB.x1) and b[4] == (if on then B.z1 else OB.z1), "MapData: the bounds")
	return ("water %d, sand %d, urban %d, buildings %d, shore points %d, bounds { %s }"):format(#data.water, #data.sand, #data.urban,
		#data.buildings, #data.shore // 2, table.concat(b, ", "))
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
local out = { ("adds: water %d (%d in bands: %d bands with land, %d runs without; %d round the shore), sand %d, urban %d, buildings %d, "
	.. "CoralKey (%s, %s); bounds x %d .. %d, z %d .. %d"):format(#water, bandRects, landBands, runs, #water - bandRects, #sand, #urban,
	#buildings, num(KEY_X), num(KEY_Z), B.x0, B.x1, B.z0, B.z1) }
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
		table.insert(out, ("%s: %d -> %d bytes; %s"):format(t[1], #t[2], #res, job.check(res, t[2])))
		table.insert(writes, { t[3], res })
	end
end
if mode == "dry" then
	table.insert(out, 1, "DRY RUN (nothing written)")
	for _, line in { NEW_BOUNDS, DISTRICT, POI_ROW, ROAD_ROW } do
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
