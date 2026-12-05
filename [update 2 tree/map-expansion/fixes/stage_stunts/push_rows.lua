-- push_rows.lua (STUNT register 2026-11-23, contract F1: reports/F1.md): the argument table for build/tools/push_files.lua.
-- ONE push of both scripts (the server counts a stunt the cash bucket refused and sends { capped = true }; the HUD shows
-- that one as the stunt's name without cash: pushed apart, an old HUD would show "+$0").
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_stunts\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_stunts/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Then copy the two staged files over src\ (src\Server\Services\StuntService.lua, src\Client\UI\Hud.lua) and pack.py.
-- The place's part (the bays' loop axes and gates) is 74_stunt_register.lua, run apart (reports/F1.md "Apply order").
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_stunts/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_stunts/pre/src/"

return {
	name = "STUNT register: shapes (LOOP / JUMP / ROOF GAP) + capped stunts still count (contract F1)",
	rows = {
		-- changed (pre = today's src\)
		{ path = "ServerScriptService.Services.StuntService", file = ST .. "Server/Services/StuntService.lua", pre = PRE .. "Server/Services/StuntService.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.Hud", file = ST .. "Client/UI/Hud.lua", pre = PRE .. "Client/UI/Hud.lua" },
	},
	dry = false,
}
