-- Brings this copy's game scripts up to the main game's (Roadster Escape\src, = the main Studio) with Admin Abuse's hooks (tools\hooks.lua) put back on
-- (2026-11-06, user: "Make police system like tesla roadster chase current system so we make it like how it is in actual game"). The copy's own car
-- look stays: Visuals, RoadsterGeometry, CarVisualController, CosmeticFxController aren't in the list, and Config keeps this copy's Gloss Black row
-- (the 11-03 wheel's). Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/main_sync.lua", true))()({ mode = "dry" })
-- mode "dry": what it would write (hooks fit, compiles); "backup": POSTs this Studio's current sources to the save server (scratchpad save_server.py,
-- port 58762) as removed\<folder>\<name>.luau; "push": compare-and-swap against that backup (Studio must still hold exactly it), writes, reads back.
-- opts.folder (default "pre_police_sync").
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local ROOT = "http://127.0.0.1:58761/"
local SAVE = "http://127.0.0.1:58762/save/"

local LIST = {
	"ReplicatedStorage.Shared.CarPhysics", "ReplicatedStorage.Shared.ChaseConfig", "ReplicatedStorage.Shared.Config", "ReplicatedStorage.Shared.DriveConfig",
	"ReplicatedStorage.Shared.NetDefs", "ReplicatedStorage.Shared.ProgressConfig", "ReplicatedStorage.Shared.AChassis.Arcade",
	"ReplicatedStorage.Shared.AChassis.Drive", "ReplicatedStorage.Shared.AChassis.WallRide", "ServerScriptService.Services.ArrestService",
	"ServerScriptService.Services.CharacterService", "ServerScriptService.Services.ChaseService", "ServerScriptService.Services.DataService",
	"ServerScriptService.Services.PoliceService", "ServerScriptService.Services.VehicleService", "ServerScriptService.Lib.PoliceRoof",
	"StarterPlayer.StarterPlayerScripts.Controllers.ArrestPoseController", "StarterPlayer.StarterPlayerScripts.Controllers.DriveController",
	"StarterPlayer.StarterPlayerScripts.Controllers.EventPromptController", "StarterPlayer.StarterPlayerScripts.Controllers.PoliceController",
	"StarterPlayer.StarterPlayerScripts.Controllers.SettingsController", "StarterPlayer.StarterPlayerScripts.UI.Hud",
	"StarterPlayer.StarterPlayerScripts.UI.QuestsPanel", "StarterPlayer.StarterPlayerScripts.UI.RoadButton", "StarterPlayer.StarterPlayerScripts.UI.SettingsPanel",
	"StarterPlayer.StarterPlayerScripts.UI.UIController",
}

local function get(rel: string): string
	return (string.gsub(HS:GetAsync(ROOT .. rel, true), "\r", ""))
end

local function hooksTable(): { any }
	local src = get("%5BUPDATE%20TREES/admin-abuse/tools/hooks.lua")
	local a = string.find(src, "\n-- only: optional", 1, true) or string.find(src, "\nreturn function(only)", 1, true)
	return loadstring(string.sub(src, 1, a) .. "\nreturn HOOKS\n", "=hooks")()
end

local function find(path: string): Instance?
	local parts = string.split(path, ".")
	local cur = game:GetService(parts[1])
	for i = 2, #parts do
		cur = cur and cur:FindFirstChild(parts[i])
	end
	return cur
end

-- Config: keep this copy's Gloss Black row and the two lines saying why
local GLOSS_MAIN = '\t\t{ id = "Black", name = "Gloss Black", color = { 24, 25, 28 }, rarity = "Common", cost = 1800, crate = true, material = "SmoothPlastic", reflectance = 0.1 },\n'
local function keepGloss(now: string, text: string): (string, string?)
	local a = string.find(now, "\t\t-- (2026-11-03, the Blender wheel:", 1, true)
	local rowA, rowB = string.find(now, '\t\t{ id = "Black", name = "Gloss Black",[^\n]*\n')
	if not a or not rowA or rowA < a then
		return text, "this copy's Gloss Black block not found"
	end
	local block = string.sub(now, a, rowB)
	local i, j = string.find(text, GLOSS_MAIN, 1, true)
	if not i then
		return text, "main's Gloss Black row not found"
	end
	return string.sub(text, 1, i - 1) .. block .. string.sub(text, j + 1), nil
end

return function(opts)
	opts = opts or {}
	local mode = opts.mode or "dry"
	local folder = opts.folder or "pre_police_sync"
	local manifest = HS:JSONDecode(get("build/manifest.json"))
	local fileOf = {}
	for _, e in manifest do
		fileOf[e.path] = e.file
	end
	local hooks = hooksTable()
	local plan, out = {}, { mode = mode, rows = {}, problems = {} }
	for _, path in LIST do
		local inst = find(path)
		local file = fileOf[path]
		if not inst or not file then
			table.insert(out.problems, path .. ": " .. (if inst then "not in the manifest" else "not in this Studio"))
			continue
		end
		local now = (string.gsub(SES:GetEditorSource(inst), "\r", ""))
		local text = get(file)
		local key = table.concat(string.split(path, "."), "/")
		local hooked = 0
		for _, h in hooks do
			if table.concat(h.path, "/") == key then
				if not string.find(text, h.mark, 1, true) then
					local a, b = string.find(text, h.find, 1, true)
					if a then
						text = string.sub(text, 1, a - 1) .. h.put .. string.sub(text, b + 1)
						hooked += 1
					else
						table.insert(out.problems, path .. ": hook doesn't fit: " .. string.sub(h.find, 1, 50))
					end
				end
			end
		end
		if path == "ReplicatedStorage.Shared.Config" then
			local note
			text, note = keepGloss(now, text)
			if note then
				table.insert(out.problems, path .. ": " .. note)
			end
		end
		local fn, err = loadstring(text)
		if not fn then
			table.insert(out.problems, path .. ": doesn't compile: " .. tostring(err))
		end
		table.insert(plan, { path = path, inst = inst, now = now, text = text, name = inst.Name })
		table.insert(out.rows, string.format("%s: %d -> %d chars, %d hooks%s", path, #now, #text, hooked, if now == text then " (already)" else ""))
	end
	if mode == "dry" then
		return out
	end
	if #out.problems > 0 then
		out.refused = "problems above: nothing done"
		return out
	end
	if mode == "backup" then
		for _, p in plan do
			HS:PostAsync(SAVE .. folder .. "/" .. p.name, p.now, Enum.HttpContentType.TextPlain)
		end
		out.saved = #plan
		return out
	end
	if mode == "push" then
		-- compare-and-swap: Studio must hold exactly what was backed up
		for _, p in plan do
			local saved = get("%5BUPDATE%20TREES/admin-abuse/removed/" .. folder .. "/" .. p.name .. ".luau")
			if saved ~= p.now then
				out.refused = p.path .. ": Studio no longer equals the backup"
				return out
			end
		end
		CHS:SetWaypoint("Before police system synced to main (11-06)")
		local wrote = 0
		for _, p in plan do
			if p.now ~= p.text then
				SES:UpdateSourceAsync(p.inst, function(old)
					if (string.gsub(old, "\r", "")) ~= p.now then
						table.insert(out.problems, p.path .. ": changed under me, left")
						return old
					end
					wrote += 1
					return p.text
				end)
			end
		end
		CHS:SetWaypoint("Police system synced to main (11-06)")
		local same = 0
		for _, p in plan do
			if (string.gsub(SES:GetEditorSource(p.inst), "\r", "")) == p.text then
				same += 1
			end
		end
		out.wrote, out.readBack = wrote, same .. " / " .. #plan
		return out
	end
	return out
end
