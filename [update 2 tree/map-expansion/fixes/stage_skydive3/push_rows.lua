-- push_rows.lua (SKYDIVE 3 2026-11-26, contract V3: reports/V3_S.md): the argument table for build/tools/push_files.lua.
-- BUILDER S's rows only: 10 changed scripts (3 written whole again or in large parts: the skydive's own SkydiveConfig,
-- Skydive, SkydiveService; 7 with a few lines marked "SKYDIVE 3 2026-11-26"). The coordinator merges builder F's and C's rows
-- (their new and changed client files) into this table: everything goes in ONE push (the client's NetDefs, the server's
-- services and the shared modules depend on each other; the new "intro" message needs F's controller on the client).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_skydive3\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_skydive3/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: every src\ file named under `pre` must still equal pre\src\ (on 2026-11-26 all ten did). If one moved,
-- merge its hunks (all marked "SKYDIVE 3 2026-11-26"; reports/V3_S.md lists them) onto today's file and run
-- tools\v3_skydive_sim.luau again.
-- NOT a row here: Shared.Missions Config / Places / Cast (JETT and LEAP OF FAITH): written in Studio by
-- build\66b_quests_skydive.lua "apply" AFTER this push (it reads the pushed SkydiveConfig). Then the map:
-- _G.MX_REGION = "sky"; C.run("fixes/stage_skydive3/build/81_skydive_launch.lua", "dry") -> "apply" (reports/V3_S.md, the run
-- order).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_skydive3/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_skydive3/pre/src/"
local function changed(path: string, rel: string)
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "SKYDIVE 3: the film opening, the intro's server side, the dive from the apex, the islet car and SkyCar, the re-laid course, need 10 (contract V3)",
	rows = {
		-- the skydive's own (SkydiveConfig: the coordinator's SKYDIVE 3 block + Course + Boost 45; Skydive: courseDir / diveStart;
		-- SkydiveService: written whole again)
		changed("ReplicatedStorage.Shared.SkydiveConfig", "Shared/SkydiveConfig.lua"),
		changed("ReplicatedStorage.Shared.Skydive", "Shared/Skydive.lua"),
		changed("ServerScriptService.Services.SkydiveService", "Server/Services/SkydiveService.lua"),
		-- a few marked lines each ("SKYDIVE 3 2026-11-26")
		changed("ReplicatedStorage.Shared.NetDefs", "Shared/NetDefs.lua"),
		changed("ServerScriptService.Services.MissionService", "Server/Services/MissionService.lua"),
		changed("ServerScriptService.Services.CharacterService", "Server/Services/CharacterService.lua"),
		changed("ServerScriptService.Services.ChaseService", "Server/Services/ChaseService.lua"),
		changed("ServerScriptService.Services.ActivityService", "Server/Services/ActivityService.lua"),
		changed("ServerScriptService.Services.VehicleService", "Server/Services/VehicleService.lua"),
		changed("ServerScriptService.Services.RadioService", "Server/Services/RadioService.lua"),
		-- builder C (the dive on the client) + the coordinator's one line in MissionController (the count in a re-sent start)
		changed("StarterPlayer.StarterPlayerScripts.Controllers.SkydiveController", "Client/Controllers/SkydiveController.lua"),
		changed("StarterPlayer.StarterPlayerScripts.Controllers.SkydiveCamController", "Client/Controllers/SkydiveCamController.lua"),
		changed("StarterPlayer.StarterPlayerScripts.UI.SkydiveHud", "Client/UI/SkydiveHud.lua"),
		changed("ReplicatedStorage.Shared.SkydiveView", "Shared/SkydiveView.lua"),
		changed("StarterPlayer.StarterPlayerScripts.Controllers.MissionController", "Client/Controllers/MissionController.lua"),
		-- builder F (the film): new
		{ path = "ReplicatedStorage.Shared.SkydiveIntro", file = ST .. "Shared/SkydiveIntro.lua" },
		{ path = "ReplicatedStorage.Shared.SkydiveIntroClips", file = ST .. "Shared/SkydiveIntroClips.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.SkydiveIntroController", file = ST .. "Client/Controllers/SkydiveIntroController.lua" },
	},
	dry = false,
}
