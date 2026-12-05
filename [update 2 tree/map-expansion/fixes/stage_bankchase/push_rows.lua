-- push_rows.lua (BANK CHASE 2026-11-24, contract B2: reports/B2.md): the argument table for build/tools/push_files.lua.
-- ONE push of two changed scripts: from 3:00 of a BANK getaway (stage 5) the police are EXTREME's own for every car.
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_bankchase\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_bankchase/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: `python -I tools\b2_diff.py` (from MX) must say "src == pre: True" for both files. If BankHeist.lua has
-- moved on in src (contract S2 stages it too: fixes\stage_stores3\), re-base by hand: the only BankHeist hunk is the
-- `bank = { ... }` row of BankHeist.Rules (add `ownFrom = 5` to its Chase table) and the four comment lines above it,
-- marked "BANK CHASE 2026-11-24"; then copy src to pre again and run tools\b2_bank_chase.luau.
-- ChaseRules goes first: a BankHeist with ownFrom and the old ChaseRules is harmless (the old one ignores the field), the
-- other order is harmless too (no spec has ownFrom yet). A server that is running keeps its required copies until restart.
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_bankchase/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_bankchase/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "BANK CHASE: the last 2:00 of a bank getaway are EXTREME's own police for every car (contract B2)",
	rows = {
		row("ReplicatedStorage.Shared.Missions.ChaseRules", "Shared/Missions/ChaseRules.lua"),
		row("ReplicatedStorage.Shared.BankHeist", "Shared/BankHeist.lua"),
	},
	dry = false,
}
