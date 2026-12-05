-- push_rows.lua (POLICE SWITCH 2026-11-24, contract C1: reports/C1.md): the argument table for build/tools/push_files.lua.
-- Switching the police level mid-chase (the POLICE picker) settles the chase's pot instead of dropping it: earned - Fine paid
-- when the pot is over the fine, else nothing paid and nothing taken (as before). One script; no client file, no map tool.
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_policeswitch\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_policeswitch/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- UNDO: the same row with file = the pre copy (or push fixes\stage_policeswitch\pre\src\ back).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_policeswitch/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_policeswitch/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "POLICE SWITCH: a police level switch mid-chase settles the pot (contract C1)",
	rows = {
		row("ServerScriptService.Services.ChaseService", "Server/Services/ChaseService.lua"),
	},
	dry = false,
}
