-- push_rows.lua (SKYDIVE 2 2026-11-23, contract V2: reports/V2.md): the argument table for build/tools/push_files.lua.
-- ONE push of the whole skydive rework: 2 new scripts, 13 changed (5 written whole again: the skydive's own; 8 with a few
-- marked lines: tools/v2_patch_src.py holds every one of those edits).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_skydive2\pre\src\ (Studio must equal it, or already equal the staged file);
--          nil = a new script (it must not exist yet; its parent must)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_skydive2/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: every src\ file named under `pre` must still equal pre\src\ (tools\v2_compile.luau says so; another job
-- may have changed one since 2026-11-23: NetDefs, MissionService, VehicleService, DriveController and ChaseService are the
-- likely ones). If one moved: `python -I tools\v2_patch_src.py` makes pre and the staged copy again from today's src\ (it
-- stops if an anchor is gone), then tools\v2_compile.luau and tools\v2_skydive_sim.luau again.
-- All 15 go together: the client's NetDefs, the server's services and the shared modules depend on each other.
-- Then the map: _G.MX_REGION = "sky"; C.run("81_skydive_launch.lua", "dry") -> "apply" (reports/V2.md, the run order).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_skydive2/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_skydive2/pre/src/"
local function changed(path: string, rel: string)
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "SKYDIVE 2: the ascent in your own Roadster, real steering, the switch, the camera, the animation, ring boosts (contract V2)",
	rows = {
		-- new
		{ path = "ReplicatedStorage.Shared.SkydiveView", file = ST .. "Shared/SkydiveView.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.SkydiveCamController", file = ST .. "Client/Controllers/SkydiveCamController.lua" },
		-- the skydive's own, written whole again (pre = today's src\)
		changed("ReplicatedStorage.Shared.SkydiveConfig", "Shared/SkydiveConfig.lua"),
		changed("ReplicatedStorage.Shared.Skydive", "Shared/Skydive.lua"),
		changed("ServerScriptService.Services.SkydiveService", "Server/Services/SkydiveService.lua"),
		changed("StarterPlayer.StarterPlayerScripts.Controllers.SkydiveController", "Client/Controllers/SkydiveController.lua"),
		changed("StarterPlayer.StarterPlayerScripts.UI.SkydiveHud", "Client/UI/SkydiveHud.lua"),
		-- a few marked lines each ("SKYDIVE 2 2026-11-23")
		changed("ReplicatedStorage.Shared.NetDefs", "Shared/NetDefs.lua"),
		changed("ServerScriptService.Services.CharacterService", "Server/Services/CharacterService.lua"),
		changed("ServerScriptService.Services.ChaseService", "Server/Services/ChaseService.lua"),
		changed("ServerScriptService.Services.VehicleService", "Server/Services/VehicleService.lua"),
		changed("ServerScriptService.Services.RadioService", "Server/Services/RadioService.lua"),
		changed("ServerScriptService.Services.MissionService", "Server/Services/MissionService.lua"),
		changed("StarterPlayer.StarterPlayerScripts.Controllers.DriveController", "Client/Controllers/DriveController.lua"),
		changed("StarterPlayer.StarterPlayerScripts.Controllers.RadioController", "Client/Controllers/RadioController.lua"),
	},
	dry = false,
}
