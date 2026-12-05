-- ui2 agent (races local copy, 2026-11-06): pictures of the race screens. Renders each screen with tools\ui_preview.lua in the
-- races Studio's EDIT view and asks a capture server (a copy of tools\shots_server.py, run as
-- `python -I shots_server.py <outdir> <port>`) to PrintWindow the races window after each one (full window: crop afterwards).
-- Everything it draws is the preview's (CoreGui, plus workspace.RacePreview_ui for the HUD's 3D marker) and is cleared after.
-- Hold locks\screen while it runs.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/ui2_capture.lua", true))()({
--       port = 58795, items = { { "pc_menu", "panel", { phone = false, scale = 0.8 } }, ... } })
local HS = game:GetService("HttpService")

return function(cfg: any)
	local P = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/ui_preview.lua", true))()
	local out = {}
	for _, it in cfg.items do
		local ok, res = pcall(P, it[2], it[3] or {})
		task.wait(cfg.wait or 0.45)
		local g = "not grabbed"
		if ok then
			local okG, r = pcall(function()
				return HS:PostAsync("http://127.0.0.1:" .. tostring(cfg.port) .. "/grab", HS:JSONEncode({ name = it[1], full = true }),
					Enum.HttpContentType.ApplicationJson)
			end)
			g = if okG then "grabbed" else ("grab failed " .. tostring(r))
		end
		local over = if ok and type(res) == "table" and res.textOver then #res.textOver else -1
		table.insert(out, it[1] .. ": " .. (if ok then "ok" else ("ERROR " .. tostring(res))) .. ", " .. g .. ", text over " .. over)
	end
	if cfg.keep ~= true then
		P("clear")
	end
	return table.concat(out, "\n")
end
