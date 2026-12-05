-- Crews + reward codes -> the MAIN game's Studio (Tesla Roadster Chase, PlaceId 122379697375766), 2026-11-06.
-- Pushes what port/merge.py wrote into main's src (port/push_list.json), compare-and-swap: a changed script is written
-- only if Studio still holds exactly the file as it was before the merge (port/pre_main/...), a new script only if it
-- doesn't exist yet. Everything is checked before anything is written. Compile check, undo waypoints, read back.
-- Refuses any other Studio, and runs only while build/PORT_LOCK.txt holds this session's line.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-reward-timer/port/push_main.lua", true))()(opts)
-- opts.dry = true: compare only, write nothing.
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local ROOT = "http://127.0.0.1:58761/"
local HERE = ROOT .. "%5BUPDATE%20TREES/cops-reward-timer/port/"
local ME = "Tesla Roadster chase rewards and timer"

local function get(url: string): string?
	local ok, body = pcall(function()
		return HS:GetAsync(url, true)
	end)
	return if ok then (string.gsub(body, "\r", "")) else nil
end

local function at(path: string): Instance?
	local parts = string.split(path, "/")
	local cur: Instance? = game:GetService(parts[1])
	for i = 2, #parts do
		cur = cur and cur:FindFirstChild(parts[i])
	end
	return cur
end

local function url(rel: string): string
	return (string.gsub(rel, " ", "%%20"))
end

return function(opts: any?)
	opts = opts or {}
	if game.PlaceId ~= 122379697375766 then
		return "STOPPED: this Studio is " .. game.Name .. " (" .. game.PlaceId .. "), not the main game"
	end
	local lock = get(ROOT .. "build/PORT_LOCK.txt")
	if not lock or not string.find(lock, ME, 1, true) then
		return "STOPPED: build/PORT_LOCK.txt doesn't hold this session's line: " .. tostring(lock)
	end
	local listText = get(HERE .. "push_list.json")
	if not listText then
		return "STOPPED: no push_list.json (run merge.py main first)"
	end
	local list = HS:JSONDecode(listText)
	-- 1. every script checked first
	local plan = {}
	for _, it in list do
		local s = at(it.path)
		local src = get(ROOT .. url(it.file))
		if not src then
			return "STOPPED, nothing written: can't fetch " .. it.file
		end
		local fn, err = loadstring(src)
		if not fn then
			return "STOPPED, nothing written: " .. it.path .. " does not compile: " .. tostring(err)
		end
		local same = s ~= nil and s:IsA("LuaSourceContainer") and (string.gsub((s :: any).Source, "\r", "")) == src
		if not same then
			if it.expect == false then
				if s ~= nil then
					return "STOPPED, nothing written: " .. it.path .. " already exists"
				end
				local parts = string.split(it.path, "/")
				if not at(table.concat(parts, "/", 1, #parts - 1)) then
					return "STOPPED, nothing written: no folder for " .. it.path
				end
			else
				local want = get(HERE .. url(it.expect))
				if not (s and s:IsA("LuaSourceContainer")) then
					return "STOPPED, nothing written: " .. it.path .. " is missing"
				end
				if want == nil or (string.gsub((s :: any).Source, "\r", "")) ~= want then
					return "STOPPED, nothing written: " .. it.path .. " in Studio isn't the file it was merged from (someone changed it)"
				end
			end
		end
		table.insert(plan, { it = it, s = s, src = src, same = same })
	end
	local out = {}
	if opts.dry then
		for _, p in plan do
			table.insert(out, p.it.path .. (if p.same then " already new" elseif p.s then " would change" else " would be made"))
		end
		return "DRY\n" .. table.concat(out, "\n")
	end
	-- 2. write
	CHS:SetWaypoint("Before crews + codes port")
	for _, p in plan do
		if not p.same then
			local s = p.s
			if not s then
				local parts = string.split(p.it.path, "/")
				local m = Instance.new("ModuleScript")
				m.Name = parts[#parts]
				m.Parent = at(table.concat(parts, "/", 1, #parts - 1))
				s = m
			end
			SES:UpdateSourceAsync(s :: any, function()
				return p.src
			end)
			p.s = s
		end
	end
	CHS:SetWaypoint("Crews + codes port")
	-- 3. read back
	local bad = 0
	for _, p in plan do
		local now = at(p.it.path)
		local ok = now ~= nil and (string.gsub((now :: any).Source, "\r", "")) == p.src
		if not ok then
			bad += 1
		end
		table.insert(out, (if ok then "ok   " else "BAD  ") .. p.it.path .. (if p.same then " (already)" elseif p.it.expect == false then " (new)" else ""))
	end
	return (if bad == 0 then "PUSHED, all read back" else "PUSHED, " .. bad .. " NOT READ BACK") .. "\n" .. table.concat(out, "\n")
end
