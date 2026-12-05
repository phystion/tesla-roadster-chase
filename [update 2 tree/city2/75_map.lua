-- city2/75_map.lua: THE MAP (minimap + world map) reaches City 2. UI/MapData is the ground picture both maps draw
-- (UI/MapLayers; the roads come from Shared/RoadNetwork at run time, so every new road draws by itself once the
-- bounds hold it). This adds, between the markers --[[C2B]] .. --[[C2E]] inside MapData's own arrays:
--   bounds     max x 3600 -> W.Bounds.x1
--   water      the sea south of the new land; sand: its beach; shore: the shore's line carried east
--   urban      the core's paved hilltop (two squares, one turned 45 degrees), the charge plaza, the balloon field
--   buildings  every City 2 building's footprint (attribute C2Rect) and the Spire's drum
--   forest     a canopy for every 128-stud cell with 3+ of the woods' trees
--   districts  HaloCity = the core's middle: the name HALO CITY on both maps (the user, 2026-11-14, asked what the new
--              city should be called on the map: "Halo City"), with its row in UI/MinimapPOI's DISTRICTS (after
--              UPTOWN's). No road names yet.
-- The same change is made to the copy of MapData kept in ServerStorage.MT2Assets.MapOriginals (the mid-map session's
-- mt2/mapdata.lua makes MapData again from that copy), when it exists; the same for MinimapPOI.
--   mode "dry" | "apply" | "undo"
local C, mode = ...
local W = C.world()
local SES = game:GetService("ScriptEditorService")
local UI = game:GetService("StarterPlayer").StarterPlayerScripts.UI
local module = UI.MapData
local B = W.Bounds
local OLD_BOUNDS = "bounds = { -2300, -1550, 3600, 2950 },"
local NEW_BOUNDS = ("bounds = { -2300, -1550, %d, 2950 }, --[[C2 bounds: max x was 3600]]"):format(B.x1)
local function num(v: number): string
	local s = string.format("%.1f", v)
	return (string.gsub(s, "%.0$", ""))
end
local function rect(cx, cz, w, h, rot): string
	return ("{%s,%s,%s,%s,%s}"):format(num(cx), num(cz), num(w), num(h), num(rot or 0))
end
local add = { water = {}, sand = {}, urban = {}, buildings = {}, forest = {} }
local x0 = 3600
table.insert(add.water, rect((x0 + B.x1) / 2, (W.Shore + 36 + B.z1) / 2, B.x1 - x0, B.z1 - W.Shore - 36))
table.insert(add.sand, rect((x0 + B.x1) / 2, W.Shore + 11, B.x1 - x0, 50))
table.insert(add.urban, rect(W.City.x, W.City.z, 690, 690, 0))
table.insert(add.urban, rect(W.City.x, W.City.z, 690, 690, 45))
for _, R in { W.Charge, W.Field } do
	table.insert(add.urban, rect((R.x0 + R.x1) / 2, (R.z0 + R.z1) / 2, R.x1 - R.x0, R.z1 - R.z0))
end
local builds = C.map:FindFirstChild("City2Buildings")
for _, f in (builds and builds:GetChildren() or {}) do
	for _, m in f:GetChildren() do
		local t = string.split(m:GetAttribute("C2Rect") or "", ",")
		if #t == 6 then
			local ux, uz = tonumber(t[3]), tonumber(t[4])
			table.insert(add.buildings, rect(tonumber(t[1]), tonumber(t[2]), tonumber(t[5]) * 2, tonumber(t[6]) * 2, math.deg(math.atan2(uz, ux))))
		end
	end
end
table.insert(add.buildings, rect(W.City.x, W.City.z, 88, 88, 0))
local woods = C.landRoot():FindFirstChild("Woods")
local cells = {}
for _, m in (woods and woods:GetChildren() or {}) do
	local p = m:GetPivot().Position
	local key = math.floor(p.X / 128) * 4096 + math.floor(p.Z / 128)
	cells[key] = cells[key] or { n = 0, x = math.floor(p.X / 128), z = math.floor(p.Z / 128) }
	cells[key].n += 1
end
local keys = {}
for k, c in cells do
	if c.n >= 3 then table.insert(keys, k) end
end
table.sort(keys)
for _, k in keys do
	local c = cells[k]
	table.insert(add.forest, rect(c.x * 128 + 64, c.z * 128 + 64, 113, 113, 0))
end
local DISTRICT = ("--[[C2B]]HaloCity={%d,%d},--[[C2E]]"):format(W.City.x, W.City.z)
local POI_ANCHOR = '\t{ id = "Uptown", label = "UPTOWN" },\n'
local POI_ROW = '\t{ id = "HaloCity", label = "HALO CITY" }, -- CITY2 ([update 2 tree/city2/75_map.lua; anchor in MapData.districts)\n'
local function poiStrip(src: string): string
	local a, b = string.find(src, POI_ROW, 1, true)
	return if a then string.sub(src, 1, a - 1) .. string.sub(src, b + 1) else src
end
local function poiTransform(src: string): string
	src = poiStrip(src)
	local a, b = string.find(src, POI_ANCHOR, 1, true)
	assert(a, "MinimapPOI: the UPTOWN row was not found")
	return string.sub(src, 1, b) .. POI_ROW .. string.sub(src, b + 1)
end
local SHORE = ("--[[C2B]],%d,%d,%d,%d--[[C2E]]"):format(4000, W.Shore + 36, B.x1, W.Shore + 36)

local function strip(src: string): string
	src = string.gsub(src, "%-%-%[%[C2B%]%].-%-%-%[%[C2E%]%]", "")
	local a, b = string.find(src, NEW_BOUNDS, 1, true)
	if a then src = string.sub(src, 1, a - 1) .. OLD_BOUNDS .. string.sub(src, b + 1) end
	return src
end
local function transform(src: string): string
	src = strip(src)
	local a, b = string.find(src, OLD_BOUNDS, 1, true)
	assert(a, "MapData: the bounds line was not found")
	src = string.sub(src, 1, a - 1) .. NEW_BOUNDS .. string.sub(src, b + 1)
	for _, key in { "water", "sand", "urban", "buildings", "forest" } do
		local _, e = string.find(src, "\n\t" .. key .. " = {", 1, true)
		assert(e, "MapData: no array " .. key)
		if #add[key] > 0 then
			src = string.sub(src, 1, e) .. "--[[C2B]]" .. table.concat(add[key], ",") .. ",--[[C2E]]" .. string.sub(src, e + 1)
		end
	end
	local _, de = string.find(src, "\n\tdistricts = {", 1, true)
	assert(de, "MapData: no districts")
	src = string.sub(src, 1, de) .. DISTRICT .. string.sub(src, de + 1)
	local s0 = string.find(src, "\n\tshore = {", 1, true)
	assert(s0, "MapData: no shore line")
	local e = string.find(src, "},\n", s0, true)
	assert(e, "MapData: the shore line's end was not found")
	src = string.sub(src, 1, e - 1) .. SHORE .. string.sub(src, e)
	return src
end
local targets = { { "UI.MapData", function() return module.Source end, function(s) SES:UpdateSourceAsync(module, function() return s end) end } }
local mt2 = game:GetService("ServerStorage"):FindFirstChild("MT2Assets")
local orig = mt2 and mt2:FindFirstChild("MapOriginals")
local ov = orig and orig:FindFirstChild("MapData")
if ov and ov:IsA("StringValue") then
	table.insert(targets, { "MT2Assets.MapOriginals.MapData", function() return ov.Value end, function(s) ov.Value = s end })
end
local poiModule = UI.MinimapPOI
local poiTargets = { { "UI.MinimapPOI", function() return poiModule.Source end, function(s) SES:UpdateSourceAsync(poiModule, function() return s end) end } }
local op = orig and orig:FindFirstChild("MinimapPOI")
if op and op:IsA("StringValue") then
	table.insert(poiTargets, { "MT2Assets.MapOriginals.MinimapPOI", function() return op.Value end, function(s) op.Value = s end })
end
local out = { ("adds: water %d, sand %d, urban %d, buildings %d, forest %d; bounds max x -> %d"):format(#add.water, #add.sand, #add.urban, #add.buildings, #add.forest, B.x1) }
-- MAP NAMES 2026-11-24 (contract M4): Halo City's street names, words and anchors from THE ONE TABLE
-- [update 2 tree/map-expansion/map_names.lua, written by map_names_text.lua (region "halo") into their own marked
-- places of MapData, MinimapPOI and MapRoadNames (and the stored copies) on every run; "undo" takes them out.
local function mx(path: string): any
	local fn, err = loadstring(C.fetch(C.ROOT .. "%5Bupdate%202%20tree/map-expansion/" .. path), "=" .. path)
	assert(fn, err)
	return fn()
end
local NAMES_DATA, NAMES_TEXT = mx("map_names.lua"), mx("map_names_text.lua")
local function named(script: string, res: string): string
	local r, note = NAMES_TEXT.emit(script, res, NAMES_DATA, { "halo" }, mode)
	table.insert(out, script .. " names: " .. note)
	return r
end
local new = {}
for i, t in targets do
	local src = t[2]()
	local res = named("MapData", if mode == "undo" then strip(src) else transform(src))
	local fn, err = loadstring(res, "=MapData")
	assert(fn, t[1] .. " does not compile: " .. tostring(err))
	local data = fn()
	assert(type(data) == "table" and #data.bounds == 4 and #data.shore % 2 == 0, t[1] .. ": bad data")
	assert(mode == "undo" or (data.districts.HaloCity and data.districts.HaloCity[1] == W.City.x), t[1] .. ": no HaloCity anchor")
	new[i] = res
	table.insert(out, ("%s: %d -> %d bytes; water %d, sand %d, urban %d, buildings %d, forest %d, shore points %d, bounds max x %d"):format(
		t[1], #src, #res, #data.water, #data.sand, #data.urban, #data.buildings, #data.forest, #data.shore / 2, data.bounds[3]))
end
local newPoi = {}
for i, t in poiTargets do
	local src = t[2]()
	local res = named("MinimapPOI", if mode == "undo" then poiStrip(src) else poiTransform(src))
	assert(loadstring(res, "=MinimapPOI"), t[1] .. " does not compile")
	newPoi[i] = res
	table.insert(out, ("%s: %d -> %d bytes; HALO CITY rows %d"):format(t[1], #src, #res, select(2, string.gsub(res, "HALO CITY", ""))))
end
-- (MAP NAMES 2026-11-24) MapRoadNames: Halo City's street names (this builder wrote none before)
local mrnModule = UI.MapRoadNames
local mrnTargets = { { "UI.MapRoadNames", function() return mrnModule.Source end, function(s) SES:UpdateSourceAsync(mrnModule, function() return s end) end } }
local om = orig and orig:FindFirstChild("MapRoadNames")
if om and om:IsA("StringValue") then
	table.insert(mrnTargets, { "MT2Assets.MapOriginals.MapRoadNames", function() return om.Value end, function(s) om.Value = s end })
end
local newMrn = {}
for i, t in mrnTargets do
	local res = named("MapRoadNames", t[2]())
	assert(loadstring(res, "=MapRoadNames"), t[1] .. " does not compile")
	newMrn[i] = res
end
if mode == "dry" then return table.concat(out, "\n") end
assert(mode == "apply" or mode == "undo", "mode?")
C.waypoint("Before City 2 map data (" .. mode .. ")")
for i, t in targets do t[3](new[i]) end
for i, t in poiTargets do t[3](newPoi[i]) end
for i, t in mrnTargets do t[3](newMrn[i]) end -- (MAP NAMES 2026-11-24)
C.waypoint("City 2 map data (" .. mode .. ")")
return table.concat(out, "\n")
