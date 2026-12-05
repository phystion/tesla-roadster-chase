-- push_rows.lua (SKYDIVE chase-hole 2026-11-22, contract W: reports/W.md): the argument table for build/tools/push_files.lua.
-- ONE push of both scripts (ChaseService refuses a chase mid-dive; SkydiveService's safety net ends one by ChaseService's own path).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in stage_skydive_chase\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/stage_skydive_chase/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
local ST = "%5Bupdate 2 tree/map-expansion/stage_skydive_chase/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/stage_skydive_chase/pre/src/"

return {
	name = "SKYDIVE chase-hole: no chase mid-dive + the put-back's safety net (contract W)",
	rows = {
		-- changed (pre = today's src\)
		{ path = "ServerScriptService.Services.ChaseService", file = ST .. "Server/Services/ChaseService.lua", pre = PRE .. "Server/Services/ChaseService.lua" },
		{ path = "ServerScriptService.Services.SkydiveService", file = ST .. "Server/Services/SkydiveService.lua", pre = PRE .. "Server/Services/SkydiveService.lua" },
	},
	dry = false,
}
