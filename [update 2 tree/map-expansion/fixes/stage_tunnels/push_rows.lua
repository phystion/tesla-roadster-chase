-- push_rows.lua (TUNNELS 2026-11-23, contract T1b: reports/T1.md section 3): the argument table for build/tools/push_files.lua.
-- ONE push of the three scripts the roads under the ground need; every change is marked "TUNNELS 2026-11-23", small, and
-- OFF in a place without Map.MXLand.Tunnels (79_tunnels.lua "apply" makes that folder: until then each script behaves
-- exactly as today):
--   PoliceService: spawnPointNear skips a node whose every road is `under`; oncomingPoint and makeRoadblock give up when
--     the road ahead is `under` (each would drop a car by a ray from 30 over it: onto the ground or a roof above it)
--   MapLayers: RoadNetwork's `under` edges as dashes in a layer under every other road (the minimap and the world map)
--   FreeCamController: the photo camera's floor (-20) follows the player down (their height - 20)
-- The `under` flag itself is data: 79_tunnels.lua "apply" writes RoadNetwork's TUNNELS block (W.T1b.underBlock), as
-- 60_world.lua writes its blocks; it is not in this push.
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = src\ as it stood when the stage was made (fixes/stage_tunnels/pre/src: Studio must equal it). If another session
--          has pushed one of them since, re-make that file's stage: today's src\ copied to pre\src\ and to src\, the marked
--          lines ("TUNNELS 2026-11-23") put in again by hand, tools/t1_compile.luau run.
-- WHEN: any time before the play test (each change is off until the tunnels' folder stands); the session's own order: after
-- 79_tunnels.lua "apply", in the same lock take.
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_tunnels/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Undo: the same push with file and pre swapped (pre/src back).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_tunnels/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_tunnels/pre/src/"

return {
	name = "TUNNELS: the police spawn guards, the maps' dashed underground layer, the free camera's floor (contract T1b)",
	rows = {
		{ path = "ServerScriptService.Services.PoliceService", file = ST .. "Server/Services/PoliceService.lua", pre = PRE .. "Server/Services/PoliceService.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.UI.MapLayers", file = ST .. "Client/UI/MapLayers.lua", pre = PRE .. "Client/UI/MapLayers.lua" },
		{ path = "StarterPlayer.StarterPlayerScripts.Controllers.FreeCamController", file = ST .. "Client/Controllers/FreeCamController.lua",
			pre = PRE .. "Client/Controllers/FreeCamController.lua" },
	},
	dry = false,
}
