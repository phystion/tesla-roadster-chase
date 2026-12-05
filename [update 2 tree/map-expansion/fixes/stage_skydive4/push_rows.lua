-- push_rows.lua (SKYDIVE 4 2026-11-27, contract V4: reports/V4_S.md): the argument table for build/tools/push_files.lua.
-- BUILDER S's rows only: 5 changed scripts (3 the skydive's own, changed in large parts: SkydiveConfig (the course of 45
-- rings in nine sections, the kinds, the Sky block, the apex at 10,000, the fall, OpenMaxY, MaxTime, the area, the need),
-- Skydive (the ring's new shape, ringCF, ringReach(ring), crossed with time, passedRing, the boost by kind, canOpen's
-- ceiling), SkydiveService (the ground asked once under the cloud deck, the movers judged at the sample's server time,
-- "open" refused above OpenMaxY, need in "start"); 2 with a few lines marked "SKYDIVE 4 2026-11-27": NetDefs (comments),
-- MissionService (the client's own ring guess off: radius 0)). The coordinator merges builder C's rows (its new and changed
-- client files) into this table: everything goes in ONE push (C's client reads the new SkydiveConfig / Skydive).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_skydive4\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_skydive4/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: every src\ file named under `pre` must still equal pre\src\ (tools\v4_skydive_sim.luau section G checks
-- it: on 2026-11-27 all five did). If one moved, merge its hunks (SkydiveConfig / Skydive / SkydiveService: the skydive's
-- own, take the staged file whole; NetDefs / MissionService: the lines marked "SKYDIVE 4 2026-11-27") onto today's file and
-- run tools\v4_skydive_sim.luau again.
-- NOT rows here: Shared.Missions Config / Places / Cast (JETT's lines, need 23): written in Studio by
-- fixes\stage_skydive4\build\66b_quests_skydive.lua "apply" AFTER this push (it reads the pushed SkydiveConfig). Then the
-- map: _G.MX_REGION = "sky"; C.run("fixes/stage_skydive4/build/81_skydive_launch.lua", "dry") -> "apply" (reports/V4_S.md,
-- the run order).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_skydive4/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_skydive4/pre/src/"
local function changed(path: string, rel: string)
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "SKYDIVE 4: the dive from 10,000, the sky stage over the cloud deck, the course of 45 rings in nine sections, the faster fall, need 23 (contract V4)",
	rows = {
		-- the skydive's own
		changed("ReplicatedStorage.Shared.SkydiveConfig", "Shared/SkydiveConfig.lua"),
		changed("ReplicatedStorage.Shared.Skydive", "Shared/Skydive.lua"),
		changed("ServerScriptService.Services.SkydiveService", "Server/Services/SkydiveService.lua"),
		-- a few marked lines each ("SKYDIVE 4 2026-11-27")
		changed("ReplicatedStorage.Shared.NetDefs", "Shared/NetDefs.lua"),
		changed("ServerScriptService.Services.MissionService", "Server/Services/MissionService.lua"),
		-- builder C (the sky stage, the client-drawn rings, the HUD, the film's sky)
		changed("StarterPlayer.StarterPlayerScripts.Controllers.SkydiveController", "Client/Controllers/SkydiveController.lua"),
		changed("StarterPlayer.StarterPlayerScripts.UI.SkydiveHud", "Client/UI/SkydiveHud.lua"),
		changed("ReplicatedStorage.Shared.SkydiveView", "Shared/SkydiveView.lua"),
		changed("ReplicatedStorage.Shared.SkydiveIntro", "Shared/SkydiveIntro.lua"),
		changed("StarterPlayer.StarterPlayerScripts.Controllers.SkydiveIntroController", "Client/Controllers/SkydiveIntroController.lua"),
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.SkydiveSkyController", file = ST .. "Client/Controllers/SkydiveSkyController.lua" },
		-- (builder C's rows go here: Controllers/SkydiveController, SkydiveCamController, UI/SkydiveHud, Shared/SkydiveView,
		-- Shared/SkydiveIntro, Shared/SkydiveIntroClips, Controllers/SkydiveIntroController, the NEW SkydiveSkyController)
	},
	dry = false,
}
