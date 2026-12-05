-- push_content.lua: content\ (on disk) -> the CONTENT PLACE's Studio (Content_place.rbxl) via the
-- robloxstudio MCP's execute_luau, with that Studio's instance_id. NEVER run it in the main game's
-- Studio. Needs the project served on 58761 (python -I -m http.server 58761 --bind 127.0.0.1
-- --directory "<project>"). Edit mode only. Own undo step (waypoints before / after).
-- Returns what it wrote; it closes only the script tabs of the scripts it wrote.
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
assert(not RunService:IsRunning(), "edit mode only")
local BASE = "http://127.0.0.1:58761/content/"
local ITEMS = {
	{ "ReplicatedStorage.ContentBot", "Folder" },
	{ "ReplicatedStorage.ContentBot.Remote", "RemoteEvent" },
	{ "ReplicatedStorage.ContentBot.ContentConfig", "ModuleScript", "Shared/ContentConfig.lua" },
	{ "ServerScriptService.ContentBotServer", "Script", "Server/ContentBotServer.server.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot", "LocalScript", "Client/ContentBot.client.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot.Core", "ModuleScript", "Client/Core.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot.Road", "ModuleScript", "Client/Road.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot.Planner", "ModuleScript", "Client/Planner.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot.Pilot", "ModuleScript", "Client/Pilot.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot.LeadRig", "ModuleScript", "Client/LeadRig.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot.Lanes", "ModuleScript", "Client/Lanes.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot.WeavePlan", "ModuleScript", "Client/WeavePlan.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot.LeadDrive", "ModuleScript", "Client/LeadDrive.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot.AutoWeave", "ModuleScript", "Client/AutoWeave.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot.Panel", "ModuleScript", "Client/Panel.lua" },
	{ "StarterPlayer.StarterPlayerScripts.ContentBot.Takes", "ModuleScript", "Client/Takes.lua" },
}
local ONLY = __ONLY__ -- nil = everything, else a set of paths
CHS:SetWaypoint("Before content push")
local out, wrote = {}, {}
for _, it in ITEMS do
	local path, class, file = it[1], it[2], it[3]
	if ONLY and not ONLY[path] then
		continue
	end
	local parts = string.split(path, ".")
	local cur = game:GetService(parts[1])
	for i = 2, #parts - 1 do
		cur = cur:FindFirstChild(parts[i]) or error("missing parent " .. parts[i] .. " for " .. path)
	end
	local name = parts[#parts]
	local inst = cur:FindFirstChild(name)
	if inst and inst.ClassName ~= class then
		table.insert(out, "SKIP (class clash) " .. path)
		continue
	end
	if not inst then
		inst = Instance.new(class)
		inst.Name = name
		inst.Parent = cur
		table.insert(out, "made " .. path)
	end
	if file then
		local src = string.gsub(HS:GetAsync(BASE .. file .. "?t=" .. os.clock(), true), "\r", "")
		local fn, err = loadstring(src, "=" .. path)
		if not fn then
			table.insert(out, "COMPILE ERROR " .. path .. ": " .. tostring(err))
			continue
		end
		SES:UpdateSourceAsync(inst, function()
			return src
		end)
		wrote[inst] = true
		table.insert(out, ("wrote %s (%d)"):format(path, #src))
	end
end
CHS:SetWaypoint("Content push")
for _, d in SES:GetScriptDocuments() do
	local ok, s = pcall(function()
		return d:GetScript()
	end)
	if ok and s and wrote[s] then
		pcall(function()
			d:CloseAsync()
		end)
	end
end
return table.concat(out, "\n")
