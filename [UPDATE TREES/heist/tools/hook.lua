-- heist hooks: small exact-text edits to EXISTING game scripts, in THIS Studio (edit mode). Only runs in heist.rbxl.
-- Each agent keeps its own list in tools/hooks_<agent>.lua, returning:
--   { { path = "ReplicatedStorage.Shared.NetDefs",       -- dotted DataModel path of the script
--       find = "ClaimDaily = { rate = 1, args = {} },",  -- exact text that must occur ONCE in the script
--       mode = "after",                                 -- "after" | "before" | "replace" (find is replaced by text)
--       text = "\n\t\tMissionAccept = { ... },",         -- what goes in
--       marker = "MissionAccept" },                      -- text that only exists once the hook is in (idempotence)
--     ... }
-- Run:
--   local HS = game:GetService("HttpService")
--   local B = "http://127.0.0.1:58761/%5BUPDATE%20TREES/heist/tools/"
--   return loadstring(HS:GetAsync(B .. "hook.lua", true))()(loadstring(HS:GetAsync(B .. "hooks_mission.lua", true))(), "MISSION")
-- Reports per hook: "applied", "already in" (marker found), "NOT FOUND" / "FOUND n TIMES" (nothing written), and a
-- compile check of every script it changed (a hook that breaks the compile is put back at once).
-- Every hook is also written to tools/hooks_<agent>.lua so PORT.md can list it for the live place.
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")

local function find(path: string): Instance?
	local cur: Instance? = game
	for _, n in string.split(path, ".") do
		cur = cur and cur:FindFirstChild(n)
	end
	return cur
end

local function count(hay: string, needle: string): number
	local n, i = 0, 1
	while true do
		local a, b = string.find(hay, needle, i, true)
		if not a then
			return n
		end
		n += 1
		i = b + 1
	end
end

return function(hooks: { any }, who: string?): string
	assert(game.Name == "heist.rbxl" and game.PlaceId == 0, "heist hook refused: this Studio is '" .. game.Name .. "', not heist.rbxl")
	who = who or "?"
	CHS:SetWaypoint("Before heist hooks " .. who)
	local out = {}
	for i, h in hooks do
		local s = find(h.path)
		local tag = string.format("#%d %s", i, h.path)
		if not s or not s:IsA("LuaSourceContainer") then
			table.insert(out, tag .. "  SCRIPT MISSING")
			continue
		end
		local src = SES:GetEditorSource(s :: any)
		if h.marker and string.find(src, h.marker, 1, true) then
			table.insert(out, tag .. "  already in")
			continue
		end
		local n = count(src, h.find)
		if n ~= 1 then
			table.insert(out, tag .. (if n == 0 then "  NOT FOUND" else string.format("  FOUND %d TIMES", n)) .. ": " .. string.sub(h.find, 1, 80))
			continue
		end
		local a, b = string.find(src, h.find, 1, true)
		local new
		if h.mode == "before" then
			new = string.sub(src, 1, (a :: number) - 1) .. h.text .. string.sub(src, a :: number)
		elseif h.mode == "replace" then
			new = string.sub(src, 1, (a :: number) - 1) .. h.text .. string.sub(src, (b :: number) + 1)
		else
			new = string.sub(src, 1, b :: number) .. h.text .. string.sub(src, (b :: number) + 1)
		end
		local fn, err = loadstring(new, "=" .. s.Name)
		if not fn then
			table.insert(out, tag .. "  NOT APPLIED, would not compile: " .. tostring(err))
			continue
		end
		SES:UpdateSourceAsync(s :: any, function()
			return new
		end)
		table.insert(out, tag .. "  applied")
	end
	CHS:SetWaypoint("heist hooks " .. who)
	return table.concat(out, "\n")
end
