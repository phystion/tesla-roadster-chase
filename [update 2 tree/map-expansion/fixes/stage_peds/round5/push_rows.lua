-- push_rows.lua (PEDS EVERYWHERE 2026-11-24, contract P1b ROUND 5: reports/P1.md "ROUND 5"): the argument table for
-- build/tools/push_files.lua. ONE push of ONE script, nothing in the map: the city people's walking lines on ROUND 3's
-- plan judged again with the planning session's tables (every tree's solid from the ground beside it, every part beside
-- a sidewalk) and both Studio surveys' rows as blockers. Shared/PedWalks is GENERATED (tools/p1_round5.sh); Shared/Peds,
-- PedConfig, WantedService and PedController are unchanged since round 3 (src equals round 3's stage byte for byte).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = src\ as it is now (= round 3's PedWalks; fixes/stage_peds/pre/src, taken right before round 5 finished)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_peds/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- After it: build\tools\pack.py, copy the staged PedWalks over src\, then the survey again (tools/p1_route_survey.lua:
-- the acceptance test, 0 samples with something in the body).
-- Undo: the same push with `file` and `pre` swapped (round 3's PedWalks back). Round 4's stage: fixes/stage_peds/round4/.
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_peds/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_peds/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "P1 round 5: city people's walking lines judged by the measured trees and every part beside a sidewalk (PEDS EVERYWHERE 2026-11-24)",
	rows = {
		row("ReplicatedStorage.Shared.PedWalks", "Shared/PedWalks.lua"),
	},
	dry = false,
}
