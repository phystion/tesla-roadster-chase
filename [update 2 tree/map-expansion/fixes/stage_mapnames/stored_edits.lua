--!nocheck
-- stored_edits.lua (MAP NAMES 2026-11-24, contract M4): applies fixes/stage_mapnames/edits.json to the stored copies
-- ServerStorage.MT2Assets.MapOriginals.{MapRoadNames, MinimapPOI, MapData} (StringValues: .Value). Each pair in order,
-- each old text EXACTLY ONCE (else nothing at all is written and it says which); "undo" goes new -> old, last first.
-- Every result must compile. Run AFTER push_rows.lua's push, in edit mode, under build\PORT_LOCK.txt:
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/fixes/stage_mapnames/"
--   return loadstring(HS:GetAsync(BASE .. "stored_edits.lua", true))()("dry")   -- then "apply" (or "undo")
return function(mode: string): string
	assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
	local HS = game:GetService("HttpService")
	local BASE = "http://127.0.0.1:58761/%5Bupdate%202%20tree/map-expansion/fixes/stage_mapnames/"
	local edits = HS:JSONDecode(HS:GetAsync(BASE .. "edits.json", true))
	local orig = game:GetService("ServerStorage"):FindFirstChild("MT2Assets")
	orig = orig and orig:FindFirstChild("MapOriginals")
	assert(orig, "ServerStorage.MT2Assets.MapOriginals not found")
	local out, writes = {}, {}
	for _, name in { "MapRoadNames", "MinimapPOI", "MapData" } do
		local sv = orig:FindFirstChild(name)
		if not (sv and sv:IsA("StringValue")) then
			table.insert(out, name .. ": no stored copy (nothing to do)")
			continue
		end
		local text = sv.Value
		local pairsList = edits[name]
		local from, to, first, last, step = 1, 2, 1, #pairsList, 1
		if mode == "undo" then
			from, to, first, last, step = 2, 1, #pairsList, 1, -1
		end
		for i = first, last, step do
			local old, new = pairsList[i][from], pairsList[i][to]
			local a, b = string.find(text, old, 1, true)
			assert(a, ("%s pair %d: its old text is not there: nothing written"):format(name, i))
			assert(not string.find(text, old, b + 1, true), ("%s pair %d: its old text stands more than once: nothing written"):format(name, i))
			text = string.sub(text, 1, a - 1) .. new .. string.sub(text, b + 1)
		end
		assert(loadstring(text, "=" .. name), name .. ": the result does not compile: nothing written")
		table.insert(out, ("MT2Assets.MapOriginals.%s: %d -> %d chars (%d pairs)"):format(name, #sv.Value, #text, #pairsList))
		table.insert(writes, { sv, text })
	end
	if mode == "dry" then
		table.insert(out, 1, "DRY RUN (nothing written)")
		return table.concat(out, "\n")
	end
	local CHS = game:GetService("ChangeHistoryService")
	CHS:SetWaypoint("Before map names stored copies (" .. mode .. ")")
	for _, w in writes do
		w[1].Value = w[2]
	end
	CHS:SetWaypoint("Map names stored copies (" .. mode .. ")")
	return table.concat(out, "\n")
end
