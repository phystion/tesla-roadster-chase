-- push_rows.lua (J3 2026-11-28: the jump pads out + CAR GOLF as loose balls; report reports/J3.md): the argument table for
-- build/tools/push_files.lua. BOTH JOBS IN ONE PUSH (the two share Shared/Activities, ActivityService, ActivityController).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_jumppads\pre\src\ (Studio must equal it, or already equal the staged file)
-- No new script, no script deleted: Lib/Activity/Golf (the old judge) is REWRITTEN as the server's balls and
-- Shared/ActivityKinds/Golf (the old client ball maths) as the ball builder + the goal's effect.
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_jumppads/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- AFTER the push (the world): tools/j3_remove_jump_pads.lua with _G.J3_MODE = "dry", then "apply", then "check".
-- The maps need no tool: the badges and the names of the things to do are made from Shared/Activities at require time
-- (MinimapPOI "FROM DATA"); the stored copies MT2Assets.MapOriginals hold no pad name (the check reads them).
-- UNDO: _G.J3_MODE = "undo" (the world back), then push pre\src\ back (the same rows with file and pre swapped), and put
-- pre\J3\77_activities.lua + pre\J3\tools\ back on disk.
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_jumppads/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_jumppads/pre/src/"
local function changed(path: string, rel: string)
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end
local RS, SSS, CTRL, UI = "ReplicatedStorage.Shared.", "ServerScriptService.", "StarterPlayer.StarterPlayerScripts.Controllers.", "StarterPlayer.StarterPlayerScripts.UI."

return {
	name = "J3: the ten jump pads out of the rows and the maps; CAR GOLF is loose balls with a goal (no run, no pad, no pay)",
	rows = {
		changed(RS .. "Activities", "Shared/Activities.lua"),
		changed(RS .. "ActivityRules", "Shared/ActivityRules.lua"),
		changed(RS .. "ActivityKinds.Golf", "Shared/ActivityKinds/Golf.lua"),
		changed(SSS .. "Services.ActivityService", "Server/Services/ActivityService.lua"),
		changed(SSS .. "Lib.Activity.Golf", "Server/Lib/Activity/Golf.lua"),
		changed(CTRL .. "ActivityController", "Client/Controllers/ActivityController.lua"),
		changed(UI .. "ActivityHud", "Client/UI/ActivityHud.lua"),
		changed(UI .. "MapIcons", "Client/UI/MapIcons.lua"),
	},
	dry = false,
}
