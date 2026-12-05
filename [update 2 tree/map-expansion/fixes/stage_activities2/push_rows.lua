-- push_rows.lua (ACTIVITIES 2 2026-11-23, contract G2b: reports/G2b.md): the argument table for build/tools/push_files.lua.
-- ONE push of the eight scripts contract G2b changes (none new): nothing starts by itself (the START pads: arming), the
-- updraft's column is a throw, the activities' rings are boost rings.
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_activities2\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_activities2/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: the eight files in src\ must still equal pre\src\ (another job may have changed one since: the
-- skydive rework stages its own scripts and may touch the radio, not these; if one did change, merge the lines marked
-- "ACTIVITIES 2 2026-11-23" / "(G2b" onto the new text first).
-- THEN the map, in the same lock take: C.run("77_activities.lua", "patch") (the START pads, the lay-by, the column's
-- attributes, the rings' zones), then tools/g2_turbines.lua. In between the two the game is whole but half new:
--   scripts without the patch: nothing starts by itself any more (the forced race is gone at once); a car can already be
--     armed where each pad WILL stand (the places are in Shared/Activities; nothing is painted there yet); the column and
--     the rings are as before (no zone carries the new attributes; the rings are still StuntRings and still pay);
--   the patch without the scripts: wrong, do not leave it so: the old RaceFeatureController reads the column's Lift 250
--     under its old rise cap and pushes every ring along the car's travel (the top ring: straight up).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_activities2/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_activities2/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "ACTIVITIES 2: nothing starts by itself, the updraft throws, the rings boost (contract G2b)",
	rows = {
		row("ReplicatedStorage.Shared.Activities", "Shared/Activities.lua"),
		row("ReplicatedStorage.Shared.ActivityRules", "Shared/ActivityRules.lua"),
		row("ServerScriptService.Lib.Activity.Updraft", "Server/Lib/Activity/Updraft.lua"),
		row("ServerScriptService.Services.ActivityService", "Server/Services/ActivityService.lua"),
		row("StarterPlayer.StarterPlayerScripts.Controllers.ActivityController", "Client/Controllers/ActivityController.lua"),
		row("StarterPlayer.StarterPlayerScripts.Controllers.RaceFeatureController", "Client/Controllers/RaceFeatureController.lua"),
		row("StarterPlayer.StarterPlayerScripts.Controllers.SpinController", "Client/Controllers/SpinController.lua"),
		row("StarterPlayer.StarterPlayerScripts.UI.ActivityHud", "Client/UI/ActivityHud.lua"),
	},
	dry = false,
}
