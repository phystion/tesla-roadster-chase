-- push_rows.lua (STORES 3 2026-11-24 ROUND 2, contract S2 CHANGES 2: reports/S2.md "ROUND 2"): the argument table for
-- build/tools/push_files.lua. The guard's light FALLBACK becomes the same polygon as the mesh, drawn as a fan of pooled
-- WedgeParts. Two scripts; nothing else changes (round 1's five scripts are in src already: their stage is kept in
-- fixes\stage_stores3\round1\ as a record).
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_stores3\pre\src\ (Studio must equal it, or already equal the staged file)
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_stores3/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Then the preview tool with wedge = true shows the new fallback (tools\s2_light_preview.lua).
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_stores3/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_stores3/pre/src/"

local function row(path: string, rel: string): any
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end

return {
	name = "STORES 3 ROUND 2: the guard light's fallback is the same polygon as a fan of WedgeParts (contract S2, CHANGES 2)",
	rows = {
		row("ReplicatedStorage.Shared.StoreGuard", "Shared/StoreGuard.lua"),
		row("StarterPlayer.StarterPlayerScripts.Controllers.StoreGuardController", "Client/Controllers/StoreGuardController.lua"),
	},
	dry = false,
}
