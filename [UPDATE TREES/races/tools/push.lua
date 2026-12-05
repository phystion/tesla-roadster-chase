-- RACES push: puts files from `[UPDATE TREES\races\src\` into the LOCAL COPY "races.rbxl" (Studio, edit mode) ONLY.
-- NEVER run this in the main Studio ("Tesla Roadster Chase", placeId 122379697375766): the user, 2026-11-06:
-- "do NOT port to live game ever yet". The tool refuses any place whose PlaceId is not 0 or whose name is not races.rbxl.
--
-- Run with execute_luau on the races Studio (robloxstudio MCP instance whose placeName is "races.rbxl"):
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/push.lua", true))()({
--       owner = "hud", paths = { "StarterPlayer/StarterPlayerScripts/UI/Hud" } })
-- opts.dry = true: check and compile only, write nothing. opts.verify = true: report every path under src (no writes).
--
-- A path is the DataModel path with "/" (the file is src/<path>.lua). Compare-and-swap: a script is written only if
-- Studio holds exactly pre/<path>.lua (the copy as it was on 2026-11-06), or pushed/<path>.lua (the last version
-- anyone pushed), or the new source already; a new script only if it does not exist yet (or holds pushed/). So a hand
-- edit the user made in Studio is never overwritten: the push stops and says which script differs.
-- After a push that reports "ok", COPY each pushed file to pushed/<path>.lua (Bash cp) so the next push accepts it.
-- New scripts are ModuleScripts unless CLASS below says otherwise. Missing parent folders are made as Folders.
-- Undo waypoints before and after (the user's Ctrl+Z must never eat a pushed script).
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"

local CLASS: { [string]: string } = {
	-- ["ServerScriptService/Something"] = "Script",
}

local function get(url: string): string?
	local ok, body = pcall(function()
		return HS:GetAsync(url, true)
	end)
	if not ok then
		return nil
	end
	return (string.gsub(body, "\r", ""))
end

local function enc(path: string): string
	return (string.gsub(path, " ", "%%20"))
end

local function at(path: string): Instance?
	local parts = string.split(path, "/")
	local ok, cur = pcall(function()
		return game:GetService(parts[1])
	end)
	if not ok then
		return nil
	end
	for i = 2, #parts do
		cur = cur and cur:FindFirstChild(parts[i])
	end
	return cur
end

local function ensureParent(path: string): Instance
	local parts = string.split(path, "/")
	local cur: Instance = game:GetService(parts[1])
	for i = 2, #parts - 1 do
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

local function sourceOf(s: Instance?): string?
	if s and s:IsA("LuaSourceContainer") then
		return (string.gsub((s :: any).Source, "\r", ""))
	end
	return nil
end

return function(opts: any?)
	opts = opts or {}
	-- the local copy only
	if game.PlaceId ~= 0 or not string.find(string.lower(game.Name), "races", 1, true) then
		return "REFUSED: this Studio is '" .. game.Name .. "' (PlaceId " .. game.PlaceId .. "), not the races.rbxl local copy"
	end
	local owner = tostring(opts.owner or "?")
	local paths = opts.paths or {}
	if #paths == 0 then
		return "nothing to push (opts.paths)"
	end
	local plan, out = {}, {}
	for _, path in paths do
		local new = get(BASE .. "src/" .. enc(path) .. ".lua")
		if not new then
			return "STOPPED, nothing written: no file src/" .. path .. ".lua"
		end
		local fn, err = loadstring(new, "=" .. path)
		if not fn then
			return "STOPPED, nothing written: " .. path .. " does not compile: " .. tostring(err)
		end
		local s = at(path)
		local cur = sourceOf(s)
		local pre = get(BASE .. "pre/" .. enc(path) .. ".lua")
		local pushed = get(BASE .. "pushed/" .. enc(path) .. ".lua")
		local okExpect
		if s == nil then
			okExpect = pre == nil -- a new script; an original that went missing is a stop
		else
			okExpect = cur ~= nil and (cur == new or cur == pre or cur == pushed)
		end
		if not okExpect then
			return "STOPPED, nothing written: " .. path .. (if s == nil then " is missing from Studio (it is an original)" else " holds something else than pre/, pushed/ or the new file (a hand edit?)")
		end
		table.insert(plan, { path = path, s = s, src = new, same = cur == new })
	end
	if opts.dry then
		for _, p in plan do
			table.insert(out, p.path .. (if p.same then " already new" elseif p.s then " would change" else " would be created"))
		end
		return "DRY (" .. owner .. ")\n" .. table.concat(out, "\n")
	end
	CHS:SetWaypoint("Before races push (" .. owner .. ")")
	for _, p in plan do
		if not p.same then
			local s = p.s
			if not s then
				local parent = ensureParent(p.path)
				local parts = string.split(p.path, "/")
				local m = Instance.new(CLASS[p.path] or "ModuleScript")
				m.Name = parts[#parts]
				m.Parent = parent
				s = m
			end
			SES:UpdateSourceAsync(s :: any, function()
				return p.src
			end)
		end
	end
	CHS:SetWaypoint("Races push (" .. owner .. ")")
	for _, p in plan do
		local back = sourceOf(at(p.path))
		table.insert(out, p.path .. " " .. #p.src .. (if back == p.src then " ok" else " READBACK DIFFERS"))
	end
	return table.concat(out, "\n") .. "\nNow copy each ok file to pushed/<path>.lua, then close the review tabs (a separate call)."
end
