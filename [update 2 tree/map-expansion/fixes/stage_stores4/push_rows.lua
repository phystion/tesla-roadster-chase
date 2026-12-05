-- push_rows.lua (STORES 4 2026-11-24, contract S3: reports/S3.md): the argument table for build/tools/push_files.lua.
-- The shop guard CHARGES in a straight line (a miss sends him back to his round) and his light comes out of his torch.
-- Three scripts, Shared first; nothing else changes (no store is rebuilt, no map tool to run).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_stores4\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_stores4/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Then the preview tool (tools\s2_light_preview.lua, with and without wedge = true) shows the lifted apex.
-- UNDO: the same rows with file = the pre copy (or push fixes\stage_stores4\pre\src\ back).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_stores4/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_stores4/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "STORES 4: the shop guard charges in a straight line; his light comes out of his torch (contract S3)",
	rows = {
		row("ReplicatedStorage.Shared.StoreGuard", "Shared/StoreGuard.lua"),
		row("ServerScriptService.Services.StoreGuardService", "Server/Services/StoreGuardService.lua"),
		row("StarterPlayer.StarterPlayerScripts.Controllers.StoreGuardController", "Client/Controllers/StoreGuardController.lua"),
	},
	dry = false,
}
