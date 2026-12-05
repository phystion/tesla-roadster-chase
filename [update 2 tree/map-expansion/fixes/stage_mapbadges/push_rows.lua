-- push_rows.lua (MAP POINTS 2026-11-23, contract M1 + its change "just map points": reports/M1.md): the argument table
-- for build/tools/push_files.lua. ONE push of the two changed map scripts (no new script, no folder):
--   UI/MinimapPOI  the stores and the things to do as plain points, rows made from Shared/BankHeist.Places and
--                  Shared/Activities.Places; MinimapPOI.point draws one
--   UI/WorldMap    upsertPlace draws such a row as a point; placeNames does not count a point as a badge
-- Both go together (WorldMap calls MinimapPOI.point / pointSize). UI/MapIcons is NOT changed (no new icon).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_mapbadges\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_mapbadges/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: src\Client\UI\MinimapPOI.lua and WorldMap.lua must still equal pre\src\ (run tools\m1_edits_proof.py:
-- its part 5). If another job changed one since: MinimapPOI = apply edits.json to the new text; WorldMap = the two
-- old -> new pairs in tools\m1_patch.py (WORLD_PAIRS: upsertPlace, placeNames).
-- AFTER the push, the stored copy ServerStorage.MT2Assets.MapOriginals.MinimapPOI (a StringValue; 75_map.lua and
-- mt2\mapdata.lua make UI.MinimapPOI again from it): apply fixes\stage_mapbadges\edits.json to its Value (8 [old, new]
-- pairs in order, each old text exactly once; the way backups\2026-11-22-bank-badges\edits.json was applied), between two
-- waypoints. Expected: 25,461 -> 33,852 chars = tools\m1_stored_copy_after.lua if the copy is as CLAUDE.md records it.
-- Then copy the two staged files over src\Client\UI\ and run build\tools\pack.py as after any push.
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_mapbadges/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_mapbadges/pre/src/"

return {
	name = "MAP POINTS: the stores and the things to do on both maps (contract M1)",
	rows = {
		{ path = "StarterPlayer.StarterPlayerScripts.UI.MinimapPOI", file = ST .. "Client/UI/MinimapPOI.lua", pre = PRE .. "Client/UI/MinimapPOI.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.WorldMap", file = ST .. "Client/UI/WorldMap.lua", pre = PRE .. "Client/UI/WorldMap.lua" },
	},
	dry = false,
}
