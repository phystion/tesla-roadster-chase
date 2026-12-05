-- push_rows.lua (MAP NAMES 2026-11-24, contract M4: reports/M4.md): the argument table for build/tools/push_files.lua.
-- NOT TO BE RUN BEFORE THE USER HAS SAID YES TO reports/M4_names.png (the contract's CHANGES: phase 2 is files only).
-- ONE push of the four changed map scripts (no new script, no folder), all together:
--   UI/MapRoadNames  NEW_NAMES (every street of the new land and Halo City), short street words, the new names placed
--                    after today's and capped per map window (M4.caps), today's lines exactly as before
--   UI/MinimapPOI    55 ranked words in DISTRICTS, RANKS, the things to do's names from Shared/Activities, anchorOf /
--                    rankOf, the minimap's rank rule
--   UI/MapData       55 anchors in districts (--[[M4<REGION>B]] .. --[[M4<REGION>E]])
--   UI/WorldMap      placeNames by rank and zoom; the road renderer told its window (view) and room for 1,200 labels
-- WorldMap calls MinimapPOI.rankOf / anchorOf; MapRoadNames' and MinimapPOI's names need MapData's anchors: all four go
-- in one push.
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_mapnames\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_mapnames/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- AFTER the push, the stored copies ServerStorage.MT2Assets.MapOriginals.{MapRoadNames, MinimapPOI, MapData} (StringValues:
-- .Value): apply fixes\stage_mapnames\edits.json to each (its pairs in order, each old text exactly once, between two
-- waypoints; MinimapPOI expected 35,439 -> 44,000 chars; round 3, on the src of 2026-11-24 ~09:3xZ), then C.run("75b_map_names.lua", "dry"): it must report
-- 0 texts to write (the scripts and the copies already hold the table). Then copy the four staged files over
-- src\Client\UI\ and run build\tools\pack.py as after any push.
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_mapnames/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_mapnames/pre/src/"

return {
	name = "MAP NAMES: every city and place named on the map (contract M4)",
	rows = {
		{ path = "StarterPlayer.StarterPlayerScripts.UI.MapData", file = ST .. "Client/UI/MapData.lua", pre = PRE .. "Client/UI/MapData.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.MapRoadNames", file = ST .. "Client/UI/MapRoadNames.lua", pre = PRE .. "Client/UI/MapRoadNames.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.MinimapPOI", file = ST .. "Client/UI/MinimapPOI.lua", pre = PRE .. "Client/UI/MinimapPOI.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.WorldMap", file = ST .. "Client/UI/WorldMap.lua", pre = PRE .. "Client/UI/WorldMap.lua" },
	},
	dry = true,
}
