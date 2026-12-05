-- push_rows.lua (V5 2026-11-28, GLIDERS: contract contracts/V5b_gliders_build.md, design reports/V5_design.md; written by builder
-- S, reports/V5_S.md): the argument table for build/tools/push_files.lua. ALL FOUR JOBS' ROWS (S, D, F, U) in ONE push: the
-- server's words (Net "start" + glider / free, "skyGlider", the notice "needGlider") and the shared config (Config.Cosmetics.
-- Glider, SkydiveConfig's Canopy / Sfx / Bounce / Intro.Cuts, SkyConfig's goal 20) are read by every client file below.
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_v5\pre\src\ (Studio must equal it, or already equal the staged file); none = new
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_v5/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: every src\ file named under `pre` must still equal pre\src\ (checks\v5_s_sim.luau section Z checks S's;
-- the coordinator checks the rest). A row whose staged file equals its pre (a job that ended up changing nothing there) pushes
-- nothing. NEW rows (D's): Shared.Gliders, Shared.SkySfx, Controllers.BouncerController; a new client controller is started by
-- the client's Bootstrap only if the Bootstrap lists it or finds Controllers by folder: D's report says which (if it needs a
-- Bootstrap row, that file is named there and added here by the coordinator).
-- AFTER the push, in this order (region "sky": _G.MX_REGION = "sky"):
--   1. C.run("%5Bupdate 2 tree/map-expansion/fixes/stage_v5/build/66b_quests_skydive.lua", "dry"), then "apply"
--      (JETT's lines: no sale, need 20, twenty / glider / target; its checks read the PUSHED SkydiveConfig)
--   2. C.run("%5Bupdate 2 tree/map-expansion/fixes/stage_v5/build/81_skydive_launch.lua", "dry"), then "apply"
--      (SkyBuild 5: the bounce zone, the boards, the kiosk's GLIDERS; it refuses before the V5 SkydiveConfig is pushed)
--   then 81 "check" and 66b "check".
-- UNDO: push pre\src\ back (every changed row; delete the three new modules); 81 "undo" then fixes\stage_skydive4\build\
-- 81_skydive_launch.lua "apply"; fixes\stage_skydive4\build\66b_quests_skydive.lua "apply" (need 23 and the sale's lines).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_v5/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_v5/pre/src/"
local function changed(path: string, rel: string)
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end
local function new(path: string, rel: string)
	return { path = path, file = ST .. rel, class = "ModuleScript" }
end
local RS, SSS, CTRL, UI = "ReplicatedStorage.Shared.", "ServerScriptService.", "StarterPlayer.StarterPlayerScripts.Controllers.", "StarterPlayer.StarterPlayerScripts.UI."

return {
	name = "V5 GLIDERS: the glider shop and styles, the dive at any height, the free dive, the bouncer's kick, the film re-cut, the HUD, the admin panel (contract V5b)",
	rows = {
		-- S: the server, the shared rules, the data
		changed(RS .. "Config", "Shared/Config.lua"),
		changed(RS .. "SkydiveConfig", "Shared/SkydiveConfig.lua"),
		changed(RS .. "Skydive", "Shared/Skydive.lua"),
		changed(RS .. "AdminAbuse.SkyConfig", "Shared/AdminAbuse/SkyConfig.lua"),
		changed(RS .. "NetDefs", "Shared/NetDefs.lua"),
		changed(SSS .. "Services.SkydiveService", "Server/Services/SkydiveService.lua"),
		changed(SSS .. "Services.MissionService", "Server/Services/MissionService.lua"),
		changed(SSS .. "Services.AdminAbuseService", "Server/Services/AdminAbuseService.lua"),
		changed(SSS .. "Lib.AdminSky", "Server/Lib/AdminSky.lua"),
		-- D: the dive's client, the glider builder, the HUD, the bouncer, the sounds
		new(RS .. "Gliders", "Shared/Gliders.lua"),
		new(RS .. "SkySfx", "Shared/SkySfx.lua"),
		new(CTRL .. "BouncerController", "Client/Controllers/BouncerController.lua"),
		changed(CTRL .. "SkydiveController", "Client/Controllers/SkydiveController.lua"),
		changed(CTRL .. "SkydiveSkyController", "Client/Controllers/SkydiveSkyController.lua"),
		changed(CTRL .. "RaceFeatureController", "Client/Controllers/RaceFeatureController.lua"),
		changed(UI .. "SkydiveHud", "Client/UI/SkydiveHud.lua"),
		changed(RS .. "SkydiveView", "Shared/SkydiveView.lua"),
		-- F: the films
		changed(RS .. "SkydiveIntro", "Shared/SkydiveIntro.lua"),
		changed(RS .. "SkydiveIntroClips", "Shared/SkydiveIntroClips.lua"),
		changed(CTRL .. "SkydiveIntroController", "Client/Controllers/SkydiveIntroController.lua"),
		-- U: the shop tab, the panel, the event bar and results, the notices
		changed(UI .. "Garage", "Client/UI/Garage.lua"),
		changed(UI .. "CardArt", "Client/UI/CardArt.lua"),
		changed(UI .. "ItemVisual", "Client/UI/ItemVisual.lua"),
		changed(UI .. "ItemPreview", "Client/UI/ItemPreview.lua"),
		changed(RS .. "Showroom", "Shared/Showroom.lua"),
		changed(CTRL .. "MenuController", "Client/Controllers/MenuController.lua"),
		changed(UI .. "AdminAbusePanel", "Client/UI/AdminAbusePanel.lua"),
		changed(UI .. "AdminEventBar", "Client/UI/AdminEventBar.lua"),
		changed(UI .. "AdminRunResults", "Client/UI/AdminRunResults.lua"),
		changed(CTRL .. "AdminAbuseController", "Client/Controllers/AdminAbuseController.lua"),
		changed(RS .. "NoticeConfig", "Shared/NoticeConfig.lua"),
		changed(UI .. "Notice", "Client/UI/Notice.lua"),
		changed(RS .. "ProgressConfig", "Shared/ProgressConfig.lua"),
	},
	dry = false,
}
