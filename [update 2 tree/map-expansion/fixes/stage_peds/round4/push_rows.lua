-- push_rows.lua (PEDS EVERYWHERE 2026-11-24, contract P1b = P1 ROUND 4: reports/P1.md "ROUND 4"): the argument table for
-- build/tools/push_files.lua. ONE push of ONE script, nothing in the map: the city people's walking lines judged by the
-- TRUE trunk shapes (stage_readback/P1_trunks*.lua), the second survey's 51 rows closed. Shared/PedWalks is GENERATED
-- (tools/p1_round4.sh from round 3's saved data); Shared/Peds, PedConfig, WantedService and PedController are unchanged
-- since round 3 (src equals round 3's stage byte for byte).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = src\ as round 3 pushed it (fixes/stage_peds/pre/src, taken right before round 4 finished: Studio must equal it)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_peds/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- After it: build\tools\pack.py, copy the staged PedWalks over src\, then the survey again (tools/p1_route_survey.lua:
-- the acceptance test, 0 samples with something in the body).
-- Undo: the same push with `file` and `pre` swapped (round 3's PedWalks back; also kept in fixes/stage_peds/round3/src).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_peds/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_peds/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "P1 round 4: city people's walking lines by the true trunk shapes (PEDS EVERYWHERE 2026-11-24)",
	rows = {
		row("ReplicatedStorage.Shared.PedWalks", "Shared/PedWalks.lua"),
	},
	dry = false,
}
