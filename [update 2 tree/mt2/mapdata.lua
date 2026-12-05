-- mt2/mapdata.lua: the MAP (minimap + world map) for the mid-map places (local copy maptest2 only).
-- User, 2026-11-14: "please update the map locations and names".
-- The map is three scripts under StarterPlayerScripts.UI:
--   MapData      the ground picture (generated for the main game by [UPDATE TREES\heist\tools\map_data.lua, which
--                refuses any place but heist.rbxl) + the places' name anchors (districts)
--   MinimapPOI   DISTRICTS: which names are written on both maps
--   MapRoadNames NAMES: the road names written along the roads (by RoadNetwork road)
-- This builder makes all three again from their ORIGINALS (kept once in ServerStorage.MT2Assets.MapOriginals) plus:
--   * names + anchors: SKATE PARK, STUNT YARD, SOCCER FIELD, JUMP LANE
--   * ground: the skate park's basin, the stunt yard's and the jump lane's plazas and the driveways (urban), the
--     soccer pitch (park green: it reads as a field), every loop / jump / bowl / ramp / wall and the two goals
--     (structures), read from what stands in Map.MidPark now
--   * the forest's canopies counted again from the trees that stand now (the map tool's own rule: 4+ pines in a
--     128-stud cell), so the woods no longer show where a place was built
--   * the road name "South Link" for the new expressway
-- Re-run after any mid-map place moves. Modes: "dry" (report only) / "apply".
local C, mode = ...
local map = C.map
local SES = game:GetService("ScriptEditorService")
local ServerStorage = game:GetService("ServerStorage")
local UI = game:GetService("StarterPlayer").StarterPlayerScripts.UI
local mp = map.MidPark

-- ONE place for the names and where each is written (studs; kept apart so no two names meet at the whole-map zoom)
local PLACES = {
	{ id = "SkatePark", label = "SKATE PARK", folder = "SkatePark", at = nil },
	{ id = "StuntYard", label = "STUNT YARD", folder = "StuntYard", at = nil },
	{ id = "SoccerField", label = "SOCCER FIELD", folder = "Soccer", at = nil, dz = -100 },
	{ id = "JumpLane", label = "JUMP LANE", folder = "JumpLane", at = nil, dz = 140 },
}
local ROADS = { SouthLink = "South Link" }

local function r1(v: number): number
	return math.floor(v * 10 + 0.5) / 10
end
local function r0(v: number): number
	return math.floor(v + 0.5)
end
-- (the map tool's own footprint rule) a box on the map: { cx, cz, w, h, rot } with rot in [-45, 45)
local function footprint(cf: CFrame, size: Vector3): { number }
	if math.abs(cf.UpVector.Y) < 0.95 then
		local rv, uv, lv = cf.RightVector, cf.UpVector, cf.LookVector
		local hx = math.abs(rv.X) * size.X / 2 + math.abs(uv.X) * size.Y / 2 + math.abs(lv.X) * size.Z / 2
		local hz = math.abs(rv.Z) * size.X / 2 + math.abs(uv.Z) * size.Y / 2 + math.abs(lv.Z) * size.Z / 2
		return { r1(cf.Position.X), r1(cf.Position.Z), r1(hx * 2), r1(hz * 2), 0 }
	end
	local rv = cf.RightVector
	local rot = math.deg(math.atan2(rv.Z, rv.X))
	local w, h = size.X, size.Z
	while rot >= 45 do
		rot -= 90
		w, h = h, w
	end
	while rot < -45 do
		rot += 90
		w, h = h, w
	end
	if math.abs(rot) < 0.05 then rot = 0 end
	return { r1(cf.Position.X), r1(cf.Position.Z), r1(w), r1(h), r1(rot) }
end
local function boxOf(inst: Instance): (CFrame, Vector3)
	if inst:IsA("BasePart") then return inst.CFrame, inst.Size end
	return (inst :: Model):GetBoundingBox()
end
-- the box of a list of parts on the ground plane
local function union(parts: { BasePart }): { number }
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in parts do
		local s, cf = p.Size, p.CFrame
		local ex = math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z
		local ez = math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
		x0 = math.min(x0, p.Position.X - ex / 2); x1 = math.max(x1, p.Position.X + ex / 2)
		z0 = math.min(z0, p.Position.Z - ez / 2); z1 = math.max(z1, p.Position.Z + ez / 2)
	end
	return { r1((x0 + x1) / 2), r1((z0 + z1) / 2), r1(x1 - x0), r1(z1 - z0), 0 }
end

-- the originals, kept once
local assets = ServerStorage:FindFirstChild("MT2Assets") or Instance.new("Folder")
assets.Name = "MT2Assets"
local originals = assets:FindFirstChild("MapOriginals")
local scripts = { MapData = UI.MapData, MinimapPOI = UI.MinimapPOI, MapRoadNames = UI.MapRoadNames }
local orig: { [string]: string } = {}
for name, s in scripts do
	local kept = originals and originals:FindFirstChild(name)
	orig[name] = if kept then (kept :: any).Value else SES:GetEditorSource(s)
end

------------------------------------------------------------------------------------------------------------------
-- MapData
local data = (loadstring(orig.MapData, "=MapData") :: any)()
local report = {}
local add = { urban = {}, park = {}, structures = {} }
-- the skate park: its basin (the rim's box = the floor slabs' box grown by the bank's reach)
do
	local sk = mp.SkatePark
	local rim = {}
	for _, p in sk.Bank:GetChildren() do
		if p.Name == "RimCollar" then table.insert(rim, p) end
	end
	table.insert(add.urban, union(rim))
	for _, c in sk:GetChildren() do
		if c:IsA("MeshPart") or (c:IsA("Model") and c.Name ~= "StreetLamp" and c.Name ~= "RampBack") then
			table.insert(add.structures, footprint(boxOf(c)))
		end
	end
end
for _, nm in { "StuntYard", "JumpLane" } do
	for _, c in mp[nm]:GetChildren() do
		if c:IsA("BasePart") and c.Name == "Plaza" then
			table.insert(add.urban, footprint(c.CFrame, c.Size))
		elseif c:IsA("Model") and c.Name ~= "StreetLamp" and c.Name ~= "RampBack" then
			table.insert(add.structures, footprint(boxOf(c)))
		end
	end
end
for _, c in mp.Driveways:GetChildren() do
	if c:IsA("BasePart") then table.insert(add.urban, footprint(c.CFrame, c.Size)) end
end
do
	local soccer = mp.Soccer
	local pitch, north, south = {}, {}, {}
	local zm = (soccer:GetAttribute("Home") :: Vector3).Z
	for _, c in soccer:GetChildren() do
		if c.Name == "Pitch" then table.insert(pitch, c) end
		if c.Name == "GoalRamp" or c.Name == "GoalFrame" then table.insert(if c.Position.Z < zm then north else south, c) end
	end
	table.insert(add.park, union(pitch))
	table.insert(add.structures, union(north))
	table.insert(add.structures, union(south))
end
for layer, list in add do
	for _, r in list do table.insert(data[layer], r) end
	table.insert(report, ("%s +%d"):format(layer, #list))
end
-- the forest again, from the pines that stand now (the map tool's rule, word for word)
do
	local wmin, wmax = map:GetAttribute("WorldMin"), map:GetAttribute("WorldMax")
	local X0, Z0 = wmin.X, wmin.Z
	local CELL, MIN = 128, 4
	local cnt: { [string]: { number } } = {}
	local pines = map.Forest.Pines:GetChildren()
	local fnx, fnz = math.ceil((wmax.X - X0) / CELL), math.ceil((wmax.Z - Z0) / CELL)
	for _, c in pines do
		local cf = boxOf(c)
		local ix, iz = math.floor((cf.Position.X - X0) / CELL) + 1, math.floor((cf.Position.Z - Z0) / CELL) + 1
		if ix >= 1 and ix <= fnx and iz >= 1 and iz <= fnz then -- (inside the world's bounds only, as the tool)
			local key = ix .. "," .. iz
			local s = cnt[key] or { 0, 0, 0 }
			cnt[key] = s
			s[1] += 1; s[2] += cf.Position.X; s[3] += cf.Position.Z
		end
	end
	local forest = {}
	for _, s in cnt do
		if s[1] >= MIN then
			local d = math.min(CELL * 1.9, 46 * math.sqrt(s[1]))
			table.insert(forest, { r1(s[2] / s[1]), r1(s[3] / s[1]), r0(d), r0(d), 0 })
		end
	end
	table.sort(forest, function(a, b) return if a[1] == b[1] then a[2] < b[2] else a[1] < b[1] end)
	-- how many of the old canopies are still there, unchanged
	local oldSet = {}
	for _, r in data.forest do oldSet[r[1] .. "," .. r[2] .. "," .. r[3]] = true end
	local same = 0
	for _, r in forest do
		if oldSet[r[1] .. "," .. r[2] .. "," .. r[3]] then same += 1 end
	end
	table.insert(report, ("forest %d canopies -> %d (%d unchanged; %d pines stand)"):format(#data.forest, #forest, same, #pines))
	data.forest = forest
end
-- name anchors
for _, pl in PLACES do
	local f = mp[pl.folder]
	local parts = {}
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then table.insert(parts, d) end
	end
	local box = union(parts)
	data.districts[pl.id] = { r0(box[1]), r0(box[2] + (pl.dz or 0)) }
	table.insert(report, ("%s at (%d, %d)"):format(pl.label, data.districts[pl.id][1], data.districts[pl.id][2]))
end
-- written the way the map tool writes it
local function rects(list: { any }): string
	local rows = {}
	for _, r in list do
		table.insert(rows, string.format("{%s,%s,%s,%s,%s}", r[1], r[2], r[3], r[4], r[5]))
	end
	return "{" .. table.concat(rows, ",") .. "}"
end
local function nums(list: { number }): string
	local p = {}
	for _, v in list do table.insert(p, tostring(v)) end
	return "{" .. table.concat(p, ",") .. "}"
end
local lines = {}
for line in string.gmatch(orig.MapData, "[^\n]+") do
	if string.sub(line, 1, 6) == "return" then break end
	table.insert(lines, line)
end
table.insert(lines, "-- + MADE AGAIN 2026-11-14 (maptest2 only) by mt2/mapdata.lua from the lines above's data: the mid-map places (skate park,")
table.insert(lines, "-- stunt yard, soccer field, jump lane, driveways: urban / park / structures rects + four name anchors) and the forest's")
table.insert(lines, "-- canopies counted again from the trees that stand now. Re-run that builder after a place moves; never hand-edit.")
table.insert(lines, "return {")
table.insert(lines, string.format("\tbounds = { %s, %s, %s, %s },", data.bounds[1], data.bounds[2], data.bounds[3], data.bounds[4]))
for _, key in { "water", "sand", "forest", "park", "urban", "buildings", "structures" } do
	table.insert(lines, string.format("\t%s = %s,", key, rects(data[key])))
end
local paths = {}
for _, p in data.paths do
	table.insert(paths, string.format("{kind=%q,w=%s,pts=%s}", p.kind, p.w, nums(p.pts)))
end
table.insert(lines, "\tpaths = {" .. table.concat(paths, ",") .. "},")
table.insert(lines, "\tshore = " .. nums(data.shore) .. ",")
local names = {}
for name in data.districts do table.insert(names, name) end
table.sort(names)
local ds = {}
for _, name in names do
	table.insert(ds, string.format("%s={%s,%s}", name, data.districts[name][1], data.districts[name][2]))
end
table.insert(lines, "\tdistricts = {" .. table.concat(ds, ",") .. "},")
local st = {}
for _, s in data.stunts do table.insert(st, string.format("{%s,%s}", s[1], s[2])) end
table.insert(lines, "\tstunts = {" .. table.concat(st, ",") .. "},")
table.insert(lines, "}")
local newData = table.concat(lines, "\n") .. "\n"

------------------------------------------------------------------------------------------------------------------
-- MinimapPOI: the names on both maps
local rows = {}
for _, pl in PLACES do
	table.insert(rows, string.format("\t{ id = %q, label = %q }, -- (2026-11-14, maptest2: mt2/mapdata.lua; anchor in MapData.districts)", pl.id, pl.label))
end
local anchorRow = '\t{ id = "StuntPark", label = "STUNT PARK" },\n'
assert(select(2, string.gsub(orig.MinimapPOI, anchorRow, "", 1)) == 1, "MinimapPOI: the STUNT PARK row is not where it was")
local s0, s1 = string.find(orig.MinimapPOI, anchorRow, 1, true)
local newPOI = string.sub(orig.MinimapPOI, 1, s1 :: number) .. table.concat(rows, "\n") .. "\n" .. string.sub(orig.MinimapPOI, (s1 :: number) + 1)
-- MapRoadNames: the new road
local roadRow = 'EastViaduct = "East Viaduct", Ring = "Ring Hwy", Coast = "Coast Hwy",'
local r0i, r1i = string.find(orig.MapRoadNames, roadRow, 1, true)
assert(r0i, "MapRoadNames: the NAMES row is not where it was")
local extra = {}
for road, name in ROADS do table.insert(extra, string.format("%s = %q,", road, name)) end
local newRoads = string.sub(orig.MapRoadNames, 1, r1i :: number) .. " " .. table.concat(extra, " ") .. " -- (maptest2: mt2/mapdata.lua)" .. string.sub(orig.MapRoadNames, (r1i :: number) + 1)

-- all three must still load
for name, src in { MapData = newData, MinimapPOI = newPOI, MapRoadNames = newRoads } do
	local f, err = loadstring(src, "=" .. name)
	assert(f, name .. " does not compile: " .. tostring(err))
end
local check = (loadstring(newData, "=MapData") :: any)()
local summary = ("MapData %d -> %d bytes (forest %d, park %d, urban %d, structures %d, districts %d); %s"):format(
	#orig.MapData, #newData, #check.forest, #check.park, #check.urban, #check.structures, #names, table.concat(report, "; "))
if mode == "post" then
	-- (the port into the main place: the three new sources go to port/recv.py, which writes them under port/recv/;
	-- nothing is written in Studio: main's scripts are pushed from disk)
	local HS = game:GetService("HttpService")
	for name, src in { MapData = newData, MinimapPOI = newPOI, MapRoadNames = newRoads } do
		HS:PostAsync("http://127.0.0.1:58799/" .. name .. ".lua", src, Enum.HttpContentType.TextPlain)
	end
	return "posted: " .. summary
end
if mode ~= "apply" then
	return "dry: " .. summary
end
C.waypoint("Before map: the mid-map places' names and ground")
if not originals then
	assets.Parent = ServerStorage
	originals = Instance.new("Folder")
	originals.Name = "MapOriginals"
	for name, src in orig do
		local v = Instance.new("StringValue")
		v.Name = name
		v.Value = src
		v.Parent = originals
	end
	originals.Parent = assets
end
for name, src in { MapData = newData, MinimapPOI = newPOI, MapRoadNames = newRoads } do
	SES:UpdateSourceAsync(scripts[name], function() return src end)
end
C.waypoint("Map: the mid-map places' names and ground")
-- read back
local ok = 0
for name, src in { MapData = newData, MinimapPOI = newPOI, MapRoadNames = newRoads } do
	if SES:GetEditorSource(scripts[name]) == src then ok += 1 end
end
return ("applied, %d / 3 read back; originals kept in ServerStorage.MT2Assets.MapOriginals; "):format(ok) .. summary
