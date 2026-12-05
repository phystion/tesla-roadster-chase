-- push_rows.lua (ADMIN PURPLE 2026-11-28: RUN FROM THE CIA's last reward is the new moving paint Admin Purple in place of Admin Green;
-- ROUND 2, ADMIN RED 2026-11-28: the MONEY RUN's own ladder ends in Admin Purple too, its shared bar in the new trail Admin Red;
-- report reports/AP1.md): the argument table for build/tools/push_files.lua.
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_adminpurple\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_adminpurple/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- MERGE FIRST: Shared/Config.lua is changed by the glider builder too. Its row here points at THIS stage's copy (pre = src as it was at
-- 2026-11-28 12:13, 56,565 bytes). If src\Shared\Config.lua has moved on, do not push this row: put the three marked blocks (ADMIN PURPLE
-- 2026-11-28: five lines after the AdminGreen Paint row; ADMIN RED 2026-11-28: four lines after the AdminBlue Trail row and two after the
-- adminblue palette; reports/AP1.md has them verbatim) into the newer file and push that one. The same for AdminEventBar if the coordinator's
-- copy has moved since 12:43 (37,839 bytes): its one block is the `elseif m.trail then` branch (12 lines) after `elseif m.boost`.
-- Nothing else here needs the place: no new module, no new remote, no build script. All four image ids stay 0 (the plain violet, the
-- plain bucket, the can tinted violet; the shop's TRAIL card art in red for the trail prize) until the uploads; after each upload only
-- Shared/EventCosmetics.Images changes.
-- UNDO: push pre\src\ back over the eleven rows. Players granted AdminPurple / AdminRed meanwhile keep the ids (DataService keeps owned ids
-- a build doesn't know).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_adminpurple/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_adminpurple/pre/src/"
local function changed(path: string, rel: string)
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end
local RS, SSS, UI = "ReplicatedStorage.Shared.", "ServerScriptService.", "StarterPlayer.StarterPlayerScripts.UI."
local CTRL = "StarterPlayer.StarterPlayerScripts.Controllers."

return {
	name = "ADMIN PURPLE + ADMIN RED: both Admin Abuse events end in the paint Admin Purple; the MONEY RUN's shared bar in the trail Admin Red",
	rows = {
		changed(RS .. "Config", "Shared/Config.lua"), -- the Paint row AdminPurple (one hunk; merge by hand if src moved)
		changed(RS .. "EventCosmetics", "Shared/EventCosmetics.lua"), -- Images AdminPurpleTile / Bucket / PaintIcon = 0; Paints.AdminPurple
		changed(RS .. "AdminAbuse.Config", "Shared/AdminAbuse/Config.lua"), -- Run.PaintId AdminPurple, its purples, PaintPlate
		changed(UI .. "AdminRunResults", "Client/UI/AdminRunResults.lua"), -- the run's paint card from Config.Run (was green by hand)
		changed(SSS .. "Lib.AdminRun", "Server/Lib/AdminRun.lua"), -- a comment only (the grant reads R.PaintId as before)
		-- ROUND 2, ADMIN RED 2026-11-28 (a new edition: the MONEY RUN's own ladder -> Admin Purple, its shared bar -> the trail Admin Red)
		changed(RS .. "AdminAbuse.EventConfig", "Shared/AdminAbuse/EventConfig.lua"), -- PaintId / PaintColor / PaintBucketKey, the trail prize, trailLayers, isPrize
		changed(RS .. "CosmeticTiers", "Shared/CosmeticTiers.lua"), -- Sparkle.adminred (Admin Blue's tables, red colours), Span.adminred
		changed(SSS .. "Lib.AdminEvent", "Server/Lib/AdminEvent.lua"), -- the grant: owned.Trail.AdminRed
		changed(UI .. "AdminEventBar", "Client/UI/AdminEventBar.lua"), -- rewardIcon m.trail (pre = the coordinator's current file with EVENT BAR TOP / END ICON)
		changed(UI .. "CardArt", "Client/UI/CardArt.lua"), -- the card's second glint from the row's sparkle (Admin Blue's unchanged)
		changed(CTRL .. "AdminAbuseController", "Client/Controllers/AdminAbuseController.lua"), -- the toast word EXCLUSIVE TRAIL
	},
	dry = false,
}
