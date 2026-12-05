-- heist push: copies files from [UPDATE TREES]/heist/src into THIS Studio (edit mode), compile-checks each, reports.
-- Only runs in the heist copy (game.Name "heist.rbxl", PlaceId 0). Run through execute_luau on the heist instance:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/push.lua", true))()(
--       { "StarterPlayer/StarterPlayerScripts/UI/MapIcons", "ReplicatedStorage/Shared/Missions/Config" }, "MAP")
-- A path is the DataModel path under heist/src WITHOUT the extension; the file is "<path>.luau".
-- New scripts are ModuleScripts (every new heist script is one: the two Bootstraps load them). An existing script
-- keeps its class and only its source changes. Missing folders are made as Folders.
-- Undo: one waypoint before ("Before heist push <who>") and one after ("heist push <who>"), so the user's own
-- Ctrl+Z never takes our scripts with it.
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/src/"

local function urlPath(path: string): string
	-- spaces and brackets in folder names (none today, but keep it safe)
	return (string.gsub(path, "[ %[%]]", function(c)
		return string.format("%%%02X", string.byte(c))
	end))
end

local function ensure(parts: { string }, upto: number): Instance
	local cur: Instance = game:GetService(parts[1])
	for i = 2, upto do
		local n = cur:FindFirstChild(parts[i])
		if not n then
			n = Instance.new("Folder")
			n.Name = parts[i]
			n.Parent = cur
		end
		cur = n
	end
	return cur
end

return function(files: { string }, who: string?): string
	assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "heist push refused: this Studio is '" .. game.Name .. "', not heist.rbxl")
	who = who or "?"
	CHS:SetWaypoint("Before heist push " .. who)
	local out = {}
	for _, path in files do
		local parts = string.split(path, "/")
		local name = parts[#parts]
		local okGet, raw = pcall(function()
			return HS:GetAsync(BASE .. urlPath(path) .. ".luau", true)
		end)
		if not okGet then
			table.insert(out, path .. "  FETCH FAILED " .. tostring(raw))
			continue
		end
		local src = string.gsub(raw, "\r", "")
		local fn, err = loadstring(src, "=" .. name)
		if not fn then
			-- never push a file that doesn't compile
			table.insert(out, path .. "  NOT PUSHED, compile error: " .. tostring(err))
			continue
		end
		local parent = ensure(parts, #parts - 1)
		local s = parent:FindFirstChild(name)
		local made = false
		if not s then
			s = Instance.new("ModuleScript")
			s.Name = name
			s.Parent = parent
			made = true
		end
		SES:UpdateSourceAsync(s :: any, function()
			return src
		end)
		local back = SES:GetEditorSource(s :: any)
		table.insert(out, string.format("%s  %d bytes %s%s", path, #src, if made then "NEW " else "", if back == src then "ok" else "READBACK MISMATCH"))
	end
	CHS:SetWaypoint("heist push " .. who)
	-- (no tab closing: the user may have their own scripts open in this Studio)
	return table.concat(out, "\n")
end
