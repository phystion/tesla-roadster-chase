-- push_rows.lua (G6 2026-11-28, the glider shop: brighter gliders, the player's copy holding the glider instead of the car, the
-- Admin Glider as a honeycomb; report [update 2 tree\map-expansion\reports\G6.md): the argument table for build/tools/push_files.lua.
--   file = the STAGED file (path from the project root; "[" written %5B, as common.lua does: push_files only encodes spaces)
--   pre  = today's src\ copy in fixes\stage_glidershop\pre\src\ (Studio must equal it, or already equal the staged file); none = new
-- In Studio (edit mode, under build\PORT_LOCK.txt):
--   local HS = game:GetService("HttpService")
--   local BASE = "http://127.0.0.1:58761/"
--   local run = loadstring(HS:GetAsync(BASE .. "build/tools/push_files.lua", true))()
--   local args = loadstring(HS:GetAsync(BASE .. "%5Bupdate%202%20tree/map-expansion/fixes/stage_glidershop/push_rows.lua", true))()
--   args.dry = true   -- first; then the same with args.dry = false
--   return run(args)
-- Before the push: every src\ file named under `pre` must still equal pre\src\ (checks\g6_check.luau section A checks it at its
-- run). ONE NEW module: ReplicatedStorage.Shared.GliderHold (required by Showroom / ItemVisual / ItemPreview by name, found with
-- FindFirstChild: before it is there they show the glider alone). No server file, no map, no builder, no upload.
-- After the push: copy the seven staged files into src\ and pack.py.
-- UNDO: push pre\src\ back (6 rows) and delete ReplicatedStorage.Shared.GliderHold.
local ST = "%5Bupdate 2 tree/map-expansion/fixes/stage_glidershop/src/"
local PRE = "%5Bupdate 2 tree/map-expansion/fixes/stage_glidershop/pre/src/"
local function changed(path: string, rel: string)
	return { path = path, file = ST .. rel, pre = PRE .. rel }
end
local function new(path: string, rel: string)
	return { path = path, file = ST .. rel, class = "ModuleScript" }
end
local RS, UI = "ReplicatedStorage.Shared.", "StarterPlayer.StarterPlayerScripts.UI."

return {
	name = "G6 GLIDER SHOP: brighter gliders (rows + SmoothPlastic + the shop's light), the player holding the glider instead of the car, the Admin Glider honeycomb",
	rows = {
		changed(RS .. "Config", "Shared/Config.lua"),
		changed(RS .. "Gliders", "Shared/Gliders.lua"),
		changed(RS .. "DriverPose", "Shared/DriverPose.lua"),
		new(RS .. "GliderHold", "Shared/GliderHold.lua"),
		changed(RS .. "Showroom", "Shared/Showroom.lua"),
		changed(UI .. "ItemVisual", "Client/UI/ItemVisual.lua"),
		changed(UI .. "ItemPreview", "Client/UI/ItemPreview.lua"),
	},
}
