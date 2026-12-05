-- push_rows.lua (STORES 2 2026-11-23, contract S1: reports/S1.md): the argument table for build/tools/push_files.lua.
-- ONE push of every script of the stores as real shops: 5 new, 7 changed.
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_stores2\pre\src\ (Studio must equal it, or already equal the staged file);
--          nil = a new script (it must not exist yet; its parent must: every parent here is a folder the game has)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_stores2/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: the seven changed files in src\ must still equal pre\src\ (python -I -B tools\s1_data\s1_patch_src.py
-- check says so for each; another job may have changed one since 2026-11-23: then run s1_patch_src.py with no argument:
-- it re-bases the same marked hunks, "STORES 2 2026-11-23", onto the new src text and copies pre again, or stops and
-- names the hunk that no longer fits).
-- THE SCRIPTS AND THE NINE BUILDINGS GO TOGETHER (reports/S1.md "Run order"): with the scripts in and a laser store
-- still standing, that store has no lasers and no item, and its shelves' things are drawn where the new room will be
-- (through the old walls); with a new building and the old scripts, the old lasers are drawn in the new room. Neither
-- is a state to publish. Nothing here is saved to a profile; no remote can pay (StoreTake only asks to take).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_stores2/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_stores2/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end
local function new(path: string, rel: string): any
	return { path = path, file = ST .. rel }
end

return {
	name = "STORES 2: the stores are real shops: things on shelves, a guard with a torch, pay by the count (contract S1)",
	rows = {
		-- new (shared: required by the changed ones below, so they go first)
		new("ReplicatedStorage.Shared.StoreShops", "Shared/StoreShops.lua"),
		new("ReplicatedStorage.Shared.StoreGuard", "Shared/StoreGuard.lua"),
		-- new (server, client)
		new("ServerScriptService.Services.StoreGuardService", "Server/Services/StoreGuardService.lua"),
		new("StarterPlayer.StarterPlayerScripts.Controllers.StoreShelfController", "Client/Controllers/StoreShelfController.lua"),
		new("StarterPlayer.StarterPlayerScripts.Controllers.StoreGuardController", "Client/Controllers/StoreGuardController.lua"),
		-- changed (pre = today's src\)
		row("ReplicatedStorage.Shared.NetDefs", "Shared/NetDefs.lua"),
		row("ReplicatedStorage.Shared.BankHeist", "Shared/BankHeist.lua"),
		row("ServerScriptService.Services.BankHeistService", "Server/Services/BankHeistService.lua"),
		row("ServerScriptService.Services.MissionService", "Server/Services/MissionService.lua"),
		row("StarterPlayer.StarterPlayerScripts.Controllers.BankHeistController", "Client/Controllers/BankHeistController.lua"),
		row("StarterPlayer.StarterPlayerScripts.Controllers.OnFootController", "Client/Controllers/OnFootController.lua"),
		row("StarterPlayer.StarterPlayerScripts.UI.MissionChaseBar", "Client/UI/MissionChaseBar.lua"),
	},
	dry = false,
}
