-- push_rows.lua (SKYDIVE 2026-11-22, reviewed: reports/V_review.md): the argument table for build/tools/push_files.lua.
-- ONE push of all 14 scripts (the client's NetDefs, the server's services and the shared modules depend on each other).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in stage_skydive\pre\src\ (Studio must equal it, or already equal the staged file); nil = new
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/stage_skydive/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
local ST = "%5Bupdate 2 tree/map-expansion/stage_skydive/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/stage_skydive/pre/src/"

return {
	name = "SKYDIVE: parachute + skydive (Cloud Nine, contract V)",
	rows = {
		-- new (pre = nil: made by the push)
		{ path = "ReplicatedStorage.Shared.SkydiveConfig", file = ST .. "Shared/SkydiveConfig.lua", pre = nil },
		{ path = "ReplicatedStorage.Shared.Skydive", file = ST .. "Shared/Skydive.lua", pre = nil },
		{ path = "ServerScriptService.Services.SkydiveService", file = ST .. "Server/Services/SkydiveService.lua", pre = nil },
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.SkydiveController", file = ST .. "Client/Controllers/SkydiveController.lua", pre = nil },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.SkydiveHud", file = ST .. "Client/UI/SkydiveHud.lua", pre = nil },
		-- changed (pre = today's src\)
		{ path = "ReplicatedStorage.Shared.NetDefs", file = ST .. "Shared/NetDefs.lua", pre = PRE .. "Shared/NetDefs.lua" },
		{ path = "ReplicatedStorage.Shared.NoticeConfig", file = ST .. "Shared/NoticeConfig.lua", pre = PRE .. "Shared/NoticeConfig.lua" },
		{ path = "ServerScriptService.Services.DataService", file = ST .. "Server/Services/DataService.lua", pre = PRE .. "Server/Services/DataService.lua" },
		{ path = "ServerScriptService.Services.CharacterService", file = ST .. "Server/Services/CharacterService.lua", pre = PRE .. "Server/Services/CharacterService.lua" },
		{ path = "ServerScriptService.Services.MissionService", file = ST .. "Server/Services/MissionService.lua", pre = PRE .. "Server/Services/MissionService.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.OnFootController", file = ST .. "Client/Controllers/OnFootController.lua", pre = PRE .. "Client/Controllers/OnFootController.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.TalkController", file = ST .. "Client/Controllers/TalkController.lua", pre = PRE .. "Client/Controllers/TalkController.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.TalkPanel", file = ST .. "Client/UI/TalkPanel.lua", pre = PRE .. "Client/UI/TalkPanel.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.Notice", file = ST .. "Client/UI/Notice.lua", pre = PRE .. "Client/UI/Notice.lua" },
	},
	dry = false,
}
