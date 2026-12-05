-- push_rows.lua (PEDS EVERYWHERE 2026-11-24, contract P1 ROUND 3: reports/P1.md "ROUND 3"): the argument table for
-- build/tools/push_files.lua. ONE push of the TWO scripts round 3 changes, nothing in the map: the city people walk
-- bands clear of the kerb trees, poles and walls (the user: "Yes, fix them"). Shared/PedWalks is GENERATED
-- (tools/p1_loop.sh fresh); Shared/Peds reads its new bl / br / xShift entries (hunks marked "PEDS EVERYWHERE
-- 2026-11-24", "ROUND 3"). PedConfig, WantedService and PedController are unchanged since phase 2.
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = src\ as phase 2 pushed it (fixes/stage_peds/pre/src, taken again at the start of round 3: Studio must equal it)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_peds/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- After it: build\tools\pack.py, copy the two staged files over src\, then the survey again (tools/p1_route_survey.lua).
-- Undo: the same push with `file` and `pre` swapped (phase 2's two files back). Before P1 altogether:
-- fixes/stage_peds/phase2_pre/src (and delete Shared.PedWalks).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_peds/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_peds/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "P1 round 3: city people walk clear of kerb trees, poles and walls (PEDS EVERYWHERE 2026-11-24)",
	rows = {
		row("ReplicatedStorage.Shared.PedWalks", "Shared/PedWalks.lua"),
		row("ReplicatedStorage.Shared.Peds", "Shared/Peds.lua"),
	},
	dry = false,
}
