-- push_rows.lua (contract F3, wider lanes, 2026-11-23: reports/F3.md): the argument table for build/tools/push_files.lua.
-- ONE push of the three scripts: RoadNetwork's one lane table (RoadNetwork.Lanes; highway 4 x 15, centre strip 2, the
-- ramps pinned at 27.5) and every reader of it (Traffic's lanes and bands, the cockpit screen's lane lines). Then, in its
-- own lock take, 75_lane_paint.lua "dry" -> "apply" -> "check" (the paint must follow the data: until it runs the old
-- dashes at 11 / 22 show over cars driving 8.5 / 23.5).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = src\ as it stood when the stage was made (fixes/stage_lanes/pre/src: Studio must equal it). If another session
--          has pushed RoadNetwork / Traffic since, re-make the stage first: python -I tools/f3_patch.py (it re-applies the
--          same anchored edits to src\ as it stands and refreshes pre\), then this push.
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_lanes/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Undo: the same push with file and pre swapped (pre/src back), after 75_lane_paint.lua "undo".
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_lanes/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_lanes/pre/src/"

return {
	name = "F3 wider lanes: RoadNetwork.Lanes (highway 4 x 15 + centre 2) and its readers (contract F3)",
	rows = {
		{ path = "ReplicatedStorage.Shared.RoadNetwork", file = ST .. "Shared/RoadNetwork.lua", pre = PRE .. "Shared/RoadNetwork.lua" },
		{ path = "ReplicatedStorage.Shared.Traffic", file = ST .. "Shared/Traffic.lua", pre = PRE .. "Shared/Traffic.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.CockpitScreenController", file = ST .. "Client/Controllers/CockpitScreenController.lua", pre = PRE .. "Client/Controllers/CockpitScreenController.lua" },
	},
	dry = false,
}
