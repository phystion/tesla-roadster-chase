-- push_rows.lua (MAP BADGES 2026-11-23, contract M2: reports/M2.md): the argument table for build/tools/push_files.lua.
-- ONE push of the three changed map scripts (no new script, no folder):
--   UI/MapIcons    + eight code-drawn icons: store, act_trial, act_golf, act_bowl, act_pad, act_updraft, act_orbs, act_labs
--   UI/MinimapPOI  the stores and the things to do are badges with those icons (rows made from Shared/BankHeist.Places
--                  and Shared/Activities.Places); the plain points are gone (point, pointSize, POINT)
--   UI/WorldMap    upsertPlace draws such a row as a badge; placeNames: a name with one on its letters changes row
-- All three go together (MinimapPOI names icons only the new MapIcons has; WorldMap calls MinimapPOI.sizeOf and no
-- longer finds MinimapPOI.point).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_mapbadges2\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_mapbadges2/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: src\Client\UI\MapIcons.lua, MinimapPOI.lua and WorldMap.lua must still equal pre\src\ (run
-- tools\m2_edits_proof.py: its part 5). If another job changed one since: every change is old -> new text pairs in
-- tools\m2_patch.py (ICONS, POI = edits.json, WORLD): apply them to the new text.
-- AFTER the push, the stored copy ServerStorage.MT2Assets.MapOriginals.MinimapPOI (a StringValue: .Value; 75_map.lua and
-- mt2\mapdata.lua make UI.MinimapPOI again from it): apply fixes\stage_mapbadges2\edits.json to its Value (7 [old, new]
-- pairs in order, each old text exactly once; the way fixes\stage_mapbadges\edits.json was applied), between two
-- waypoints. Expected: 33,852 -> 34,355 chars (tools\m2_stored_copy_after.lua, but for the order of its DISTRICTS rows).
-- UI/MapIcons and UI/WorldMap have no stored copy.
-- Then copy the three staged files over src\Client\UI\ and run build\tools\pack.py as after any push.
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_mapbadges2/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_mapbadges2/pre/src/"

return {
	name = "MAP BADGES: the stores and the things to do as icon badges on both maps (contract M2)",
	rows = {
		{ path = "StarterPlayer.StarterPlayerScripts.UI.MapIcons", file = ST .. "Client/UI/MapIcons.lua", pre = PRE .. "Client/UI/MapIcons.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.MinimapPOI", file = ST .. "Client/UI/MinimapPOI.lua", pre = PRE .. "Client/UI/MinimapPOI.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.WorldMap", file = ST .. "Client/UI/WorldMap.lua", pre = PRE .. "Client/UI/WorldMap.lua" },
	},
	dry = false,
}
