--!nocheck
-- map-expansion/75b_map_names.lua (contract M4, MAP NAMES 2026-11-24): writes THE ONE TABLE map_names.lua into the three
-- map scripts of the place (UI.MapRoadNames, UI.MinimapPOI, UI.MapData) and into their stored copies
-- (ServerStorage.MT2Assets.MapOriginals.<same>, StringValues: .Value), through map_names_text.lua, for every region or
-- the ones given. Run it after an edit of map_names.lua (a "CHANGES 2" rename), or after a builder that writes these
-- scripts without knowing the names (any but 75_map.lua and city2/75_map.lua, which write their region's part themselves).
--   C.run("75b_map_names.lua", "dry" | "apply" | "undo", regions?)   regions: "all" (default) or "south,main,..."
-- Every new text is compiled before anything is written; nothing is written by "dry"; one waypoint before and after.
-- Needs the scripts with contract M4's code in them (its markers): before that push MapRoadNames and MinimapPOI are left
-- as they are (the notes say so) and only MapData's anchors would be written: "apply" REFUSES then (push first).
local C, mode, regionArg = ...
assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
local D = C.load("map_names.lua")
local T = C.load("map_names_text.lua")
local bad = T.validate(D)
assert(#bad == 0, "map_names.lua refused: " .. table.concat(bad, "; "))
local regions = if regionArg == nil or regionArg == "all" then "all" else string.split(regionArg, ",")
local SES = game:GetService("ScriptEditorService")
local UI = game:GetService("StarterPlayer").StarterPlayerScripts.UI
local mt2 = game:GetService("ServerStorage"):FindFirstChild("MT2Assets")
local originals = mt2 and mt2:FindFirstChild("MapOriginals")
local out, writes = {}, {}
for _, name in { "MapRoadNames", "MinimapPOI", "MapData" } do
	local module = UI:FindFirstChild(name)
	assert(module and module:IsA("ModuleScript"), "UI." .. name .. " not found")
	local targets = { { "UI." .. name, SES:GetEditorSource(module), function(s: string)
		SES:UpdateSourceAsync(module, function()
			return s
		end)
	end } }
	local kept = originals and originals:FindFirstChild(name)
	if kept and kept:IsA("StringValue") then
		table.insert(targets, { "MT2Assets.MapOriginals." .. name, kept.Value, function(s: string)
			kept.Value = s
		end })
	end
	for _, t in targets do
		local res, note = T.emit(name, t[2], D, regions, mode)
		local fn, err = loadstring(res, "=" .. name)
		assert(fn, t[1] .. " does not compile: " .. tostring(err))
		assert(mode == "undo" or name == "MapData" or not string.find(note, "no MAP NAMES markers", 1, true),
			t[1] .. ": " .. note .. " (push contract M4's scripts first: fixes/stage_mapnames/push_rows.lua)")
		table.insert(out, ("%s: %d -> %d bytes; %s"):format(t[1], #t[2], #res, note))
		if res ~= t[2] then
			table.insert(writes, { t[3], res })
		end
	end
end
if mode == "dry" then
	table.insert(out, 1, "DRY RUN (nothing written)")
	return table.concat(out, "\n")
end
C.waypoint("Before map names (" .. mode .. ")")
for _, w in writes do
	w[1](w[2])
end
C.waypoint("Map names (" .. mode .. ")")
table.insert(out, ("%d texts written"):format(#writes))
return table.concat(out, "\n")
