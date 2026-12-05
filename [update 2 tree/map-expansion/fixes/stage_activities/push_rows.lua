-- push_rows.lua (ACTIVITIES 2026-11-23, contract G2: reports/G2.md): the argument table for build/tools/push_files.lua.
-- ONE push of every script of the things to do with the car: 14 new, 3 changed (NetDefs: two remotes and a function;
-- DataService: the field `activities`; RaceFeatureController: the LAUNCH push).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_activities\pre\src\ (Studio must equal it, or already equal the staged file);
--          nil = a new script (it must not exist yet; its parent must)
-- In Studio (edit mode, under build\PORT_LOCK.txt), first the two folders the new modules live in (push_files makes
-- scripts, not folders):
--   for _, p in { { game.ServerScriptService.Lib, "Activity" }, { game.ReplicatedStorage.Shared, "ActivityKinds" } } do
--     if not p[1]:FindFirstChild(p[2]) then local f = Instance.new("Folder"); f.Name = p[2]; f.Parent = p[1] end
--   end
-- then:
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_activities/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: src\Shared\NetDefs.lua, src\Server\Services\DataService.lua and
-- src\Client\Controllers\RaceFeatureController.lua must still equal pre\src\ (another job may have changed them since
-- 2026-11-23: then merge the marked lines, "ACTIVITIES 2026-11-23" / "(G2)", onto the new text first).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_activities/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_activities/pre/src/"

return {
	name = "ACTIVITIES: the things to do with the car (contract G2)",
	rows = {
		-- new (shared)
		{ path = "ReplicatedStorage.Shared.Activities", file = ST .. "Shared/Activities.lua" },
		{ path = "ReplicatedStorage.Shared.ActivityRules", file = ST .. "Shared/ActivityRules.lua" },
		{ path = "ReplicatedStorage.Shared.ActivityKinds.Golf", file = ST .. "Shared/ActivityKinds/Golf.lua" },
		{ path = "ReplicatedStorage.Shared.ActivityKinds.Bowl", file = ST .. "Shared/ActivityKinds/Bowl.lua" },
		{ path = "ReplicatedStorage.Shared.ActivityKinds.Holo", file = ST .. "Shared/ActivityKinds/Holo.lua" },
		-- new (server)
		{ path = "ServerScriptService.Lib.Activity.Trial", file = ST .. "Server/Lib/Activity/Trial.lua" },
		{ path = "ServerScriptService.Lib.Activity.Pad", file = ST .. "Server/Lib/Activity/Pad.lua" },
		{ path = "ServerScriptService.Lib.Activity.Updraft", file = ST .. "Server/Lib/Activity/Updraft.lua" },
		{ path = "ServerScriptService.Lib.Activity.Orbs", file = ST .. "Server/Lib/Activity/Orbs.lua" },
		{ path = "ServerScriptService.Lib.Activity.Golf", file = ST .. "Server/Lib/Activity/Golf.lua" },
		{ path = "ServerScriptService.Lib.Activity.Bowl", file = ST .. "Server/Lib/Activity/Bowl.lua" },
		{ path = "ServerScriptService.Services.ActivityService", file = ST .. "Server/Services/ActivityService.lua" },
		-- new (client)
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.ActivityController", file = ST .. "Client/Controllers/ActivityController.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.ActivityHud", file = ST .. "Client/UI/ActivityHud.lua" },
		-- changed (pre = today's src\)
		{ path = "ReplicatedStorage.Shared.NetDefs", file = ST .. "Shared/NetDefs.lua", pre = PRE .. "Shared/NetDefs.lua" },
		{ path = "ServerScriptService.Services.DataService", file = ST .. "Server/Services/DataService.lua", pre = PRE .. "Server/Services/DataService.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.RaceFeatureController", file = ST .. "Client/Controllers/RaceFeatureController.lua",
			pre = PRE .. "Client/Controllers/RaceFeatureController.lua" },
	},
	dry = false,
}
