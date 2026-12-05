-- push_rows.lua (PEDS EVERYWHERE 2026-11-24, contract P1b ROUND 6: reports/P1.md "ROUND 6"): the argument table for
-- build/tools/push_files.lua. ONE push of ONE script, nothing in the map: HALO CITY's people (its Double Helix
-- district's sidewalks) added as group 9; the other eight cities' text is round 5's byte for byte (the file's diff is the
-- new group only). Shared/PedWalks is GENERATED (tools/p1_round6.sh); Shared/Peds, PedConfig, WantedService and
-- PedController are unchanged (src equals the stage).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = src\ as it is now (= round 5's PedWalks; fixes/stage_peds/pre/src, taken right before round 6 finished)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_peds/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- After it: build\tools\pack.py, copy the staged PedWalks over src\. The acceptance survey (tools/p1_route_survey.lua with
-- _G.P1S_WALKS = the staged file) is best run BEFORE the push, as for round 5.
-- Undo: the same push with `file` and `pre` swapped (round 5's PedWalks back). Round 5's stage: fixes/stage_peds/round5/.
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_peds/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_peds/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "P1 round 6: Halo City's walking people (PEDS EVERYWHERE 2026-11-24)",
	rows = {
		row("ReplicatedStorage.Shared.PedWalks", "Shared/PedWalks.lua"),
	},
	dry = false,
}
