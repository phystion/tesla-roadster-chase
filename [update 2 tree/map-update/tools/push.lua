-- map-update/tools/push.lua: puts the copy's changed / new scripts (map-update/src/<DataModel path>.lua) into THIS
-- Studio, edit mode. Refuses any place but "map update.rbxl" (tools/guard.lua).
--   local H = game:GetService("HttpService")
--   local G = loadstring(H:GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-update/tools/guard.lua", true))()
--   return G.load("tools/push.lua", G, "dry")       -- or "push", "undo"
-- LIST below: each script, and where main's text of it is (the copy's scripts were main's when the copy was made).
--   dry   compares: Studio vs main's file vs the copy's file; changes nothing
--   push  an edited script must equal main's file, the copy's file, or what this tool pushed last (attribute MUPush =
--         length:checksum of that text) before it is replaced (else it is left and reported: somebody changed it in
--         Studio); a new script is made as a ModuleScript; every text is compile-checked first and read back after.
--         One waypoint before, one after.
--   undo  edited scripts get main's text back; new scripts are removed.
local G, MODE = ...
MODE = MODE or "dry"
G.check("push")
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")

local LIST = {
	{ path = "ReplicatedStorage/Shared/RoadNetwork", main = "src/Shared/RoadNetwork.lua" },
	{ path = "ReplicatedStorage/Shared/DayNightConfig", main = "src/Shared/DayNightConfig.lua" },
	{ path = "StarterPlayer/StarterPlayerScripts/Controllers/DayNightController", main = "src/Client/Controllers/DayNightController.lua" },
	{ path = "ReplicatedStorage/Shared/RailLine", new = true },
}

local function find(path: string): (Instance?, Instance?, string)
	local parts = string.split(path, "/")
	local cur: Instance? = game:GetService(parts[1])
	for i = 2, #parts - 1 do
		cur = cur and cur:FindFirstChild(parts[i])
	end
	return cur and cur:FindFirstChild(parts[#parts]), cur, parts[#parts]
end
local function clean(s: string): string
	return (string.gsub(s, "\r", ""))
end
local function stamp(s: string): string
	local sum = 0
	for i = 1, #s do
		sum = (sum * 31 + string.byte(s, i)) % 4294967296
	end
	return string.format("%d:%d", #s, sum)
end

local out = {}
if MODE ~= "dry" then
	G.waypoint("Before map update scripts (" .. MODE .. ")")
end
for _, item in LIST do
	local inst, parent, name = find(item.path)
	local mine = G.fetch("src/" .. item.path .. ".lua")
	local mainText = if item.main then clean(HS:GetAsync(G.ROOT .. item.main, true)) else nil
	local studio = if inst then clean((inst :: any).Source) else nil
	local state = if studio == nil then "missing" elseif studio == mine then "= copy's file" elseif studio == mainText then "= main's file"
		elseif inst and inst:GetAttribute("MUPush") == stamp(studio) then "= an earlier push" else "DIFFERENT from both"
	local fn, err = loadstring(mine, "=" .. name)
	if not fn then
		table.insert(out, string.format("%s  NOT PUSHED, the copy's file does not compile: %s", item.path, tostring(err)))
		continue
	end
	if MODE == "dry" then
		table.insert(out, string.format("%s  Studio %s (%s bytes); copy's file %d bytes%s", item.path, state, if studio then tostring(#studio) else "-", #mine,
			if mainText then string.format(", main's %d", #mainText) else " (new)"))
	elseif MODE == "push" then
		if state == "DIFFERENT from both" then
			table.insert(out, item.path .. "  LEFT: Studio's text is neither main's nor the copy's file")
		elseif state == "= copy's file" then
			table.insert(out, item.path .. "  already pushed")
		else
			local s = inst
			local made = false
			if not s then
				assert(item.new and parent, "push: no script and not marked new: " .. item.path)
				s = Instance.new("ModuleScript")
				s.Name = name
				s.Parent = parent
				made = true
			end
			SES:UpdateSourceAsync(s :: any, function()
				return mine
			end)
			s:SetAttribute("MUPush", stamp(mine))
			local back = clean(SES:GetEditorSource(s :: any))
			table.insert(out, string.format("%s  %d bytes %s%s", item.path, #mine, if made then "NEW " else "", if back == mine then "ok" else "READBACK MISMATCH"))
		end
	elseif MODE == "undo" then
		if item.new then
			if inst then
				inst:Destroy()
			end
			table.insert(out, item.path .. "  removed")
		elseif inst and mainText then
			SES:UpdateSourceAsync(inst :: any, function()
				return mainText
			end)
			inst:SetAttribute("MUPush", nil)
			table.insert(out, string.format("%s  back to main's text (%d bytes)", item.path, #mainText))
		end
	end
end
if MODE ~= "dry" then
	G.waypoint("Map update scripts (" .. MODE .. ")")
end
return table.concat(out, "\n")
