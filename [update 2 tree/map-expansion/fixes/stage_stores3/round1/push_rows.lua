-- push_rows.lua (STORES 3 2026-11-24, contract S2: reports/S2.md): the argument table for build/tools/push_files.lua.
-- ONE push of the five scripts the user's three sentences of 2026-11-24 change (the word "Steal" on the prompt, a shorter
-- first hold and instant later takes, the guard's light as one part). No new script, no store rebuilt, no builder run.
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_stores3\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_stores3/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: the five files in src\ must still equal pre\src\ (tools\s2_compile.luau says so for each). Shared
-- first: the server and the two controllers read StoreShops.holdFor / Take.Word and StoreGuard.newPatch / FanRays.
-- Nothing here is saved to a profile; no remote is added or changed (NetDefs StoreTake stays rate 4).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_stores3/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_stores3/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "STORES 3: the prompt says Steal, a shorter first hold and instant later takes, the guard's light as one part (contract S2)",
	rows = {
		row("ReplicatedStorage.Shared.StoreShops", "Shared/StoreShops.lua"),
		row("ReplicatedStorage.Shared.StoreGuard", "Shared/StoreGuard.lua"),
		row("ServerScriptService.Services.BankHeistService", "Server/Services/BankHeistService.lua"),
		row("StarterPlayer.StarterPlayerScripts.Controllers.StoreShelfController", "Client/Controllers/StoreShelfController.lua"),
		row("StarterPlayer.StarterPlayerScripts.Controllers.StoreGuardController", "Client/Controllers/StoreGuardController.lua"),
	},
	dry = false,
}
