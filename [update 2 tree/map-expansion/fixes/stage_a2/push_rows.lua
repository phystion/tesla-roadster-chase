-- push_rows.lua (RING RUN 2026-11-27, contract A2b: reports/A2b_S.md): the argument table for build/tools/push_files.lua.
-- BUILDER S's rows only: 2 NEW ModuleScripts (Lib/AdminSky: the event on a server; Shared/AdminAbuse/SkyConfig: its numbers and
-- rules) and 9 changed by hunks marked "RING RUN 2026-11-27": AdminAbuseService (the Sky / SkyStop packets, commands.sky, the
-- three-way exclusion, the state attributes, EventReady to both), SkydiveService (lend / owns, watch, the "event" / "again"
-- intros, the focus modes, the car slots), SkydiveConfig (Intro.Cuts.event, FilmFocus, EventLoad, the Car slots), Skydive
-- (carGround(which, slot), carSlots), ChaseService (no chase / pick while SkyEvent), Config (the SkyRing rims row, the skyring
-- palette), AdminAbuse/Config (the RING RUN panel row), AdminAbuse/State and NetDefs (comments only). The coordinator merges
-- builder C's rows (the film's event cut and the client UI) into this table: everything goes in ONE push (C's client reads
-- SkyConfig and the new SkydiveConfig rows; the server's "intro" sends cut "event").
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_a2\pre\src\ (Studio must equal it, or already equal the staged file); none = new
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_a2/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: every src\ file named under `pre` must still equal pre\src\ (tools\a2_sky_sim.luau section F checks it:
-- on 2026-11-27 all nine did). If one moved, merge the lines marked "RING RUN 2026-11-27" onto today's file and run
-- tools\a2_sky_sim.luau and SKYDIVE 4's tools\v4_skydive_sim.luau again.
-- Order inside the push does not matter (one waypoint; nothing runs in edit mode). NEW rows: ServerScriptService.Lib.AdminSky
-- and ReplicatedStorage.Shared.AdminAbuse.SkyConfig are made as ModuleScripts. Nothing in the map; no asset; no upload.
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_a2/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_a2/pre/src/"
local function changed(path: string, rel: string)
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end
local function new(path: string, rel: string)
	return { path = path, file = ST .. rel, class = "ModuleScript" }
end

return {
	name = "RING RUN: Admin Abuse's third event (server: AdminSky, SkyConfig, the skydive's lend / watch / event intro / car slots, the SKY RING rims) (contract A2b)",
	rows = {
		-- new
		new("ReplicatedStorage.Shared.AdminAbuse.SkyConfig", "Shared/AdminAbuse/SkyConfig.lua"),
		new("ServerScriptService.Lib.AdminSky", "Server/Lib/AdminSky.lua"),
		-- the skydive (SKYDIVE 4's files: hunks only)
		changed("ReplicatedStorage.Shared.SkydiveConfig", "Shared/SkydiveConfig.lua"),
		changed("ReplicatedStorage.Shared.Skydive", "Shared/Skydive.lua"),
		changed("ServerScriptService.Services.SkydiveService", "Server/Services/SkydiveService.lua"),
		-- Admin Abuse
		changed("ServerScriptService.Services.AdminAbuseService", "Server/Services/AdminAbuseService.lua"),
		changed("ReplicatedStorage.Shared.AdminAbuse.Config", "Shared/AdminAbuse/Config.lua"),
		changed("ReplicatedStorage.Shared.AdminAbuse.State", "Shared/AdminAbuse/State.lua"),
		-- the rest
		changed("ServerScriptService.Services.ChaseService", "Server/Services/ChaseService.lua"),
		changed("ReplicatedStorage.Shared.Config", "Shared/Config.lua"),
		changed("ReplicatedStorage.Shared.NetDefs", "Shared/NetDefs.lua"),
		-- builder C (the film and the client UI)
		changed("ReplicatedStorage.Shared.SkydiveIntro", "Shared/SkydiveIntro.lua"),
		changed("ReplicatedStorage.Shared.SkydiveIntroClips", "Shared/SkydiveIntroClips.lua"),
		changed("StarterPlayer.StarterPlayerScripts.Controllers.SkydiveIntroController", "Client/Controllers/SkydiveIntroController.lua"),
		changed("StarterPlayer.StarterPlayerScripts.Controllers.AdminAbuseController", "Client/Controllers/AdminAbuseController.lua"),
		changed("StarterPlayer.StarterPlayerScripts.UI.AdminEventBar", "Client/UI/AdminEventBar.lua"),
		changed("StarterPlayer.StarterPlayerScripts.UI.AdminRunResults", "Client/UI/AdminRunResults.lua"),
		changed("StarterPlayer.StarterPlayerScripts.UI.AdminAbusePanel", "Client/UI/AdminAbusePanel.lua"),
		changed("StarterPlayer.StarterPlayerScripts.UI.SkydiveHud", "Client/UI/SkydiveHud.lua"),
		-- (builder C's rows go here: Shared/SkydiveIntro, Shared/SkydiveIntroClips, Controllers/SkydiveIntroController,
		-- Controllers/AdminAbuseController, UI/AdminEventBar, UI/AdminRunResults, UI/AdminAbusePanel, UI/SkydiveHud)
	},
	dry = false,
}
