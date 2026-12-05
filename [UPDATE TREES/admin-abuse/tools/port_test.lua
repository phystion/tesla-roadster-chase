-- Ports Admin Abuse (and the intro's R15 people, the run, its results, the blue paint) plus the copy's Blender wheels (NOT its car body) into the
-- [TEST] Tesla Roadster Game place (user, 11-06: "port these changes minus the car model changes to [Test] Tesla roadster game", then "add the wheels
-- though not the car body though", "make sure only I can access the admin panel"). Run in THAT Studio with execute_luau:
--   local HS = game:GetService("HttpService")
--   return HS:JSONEncode(loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/port_test.lua", true))()({ mode = "dry" }))
-- mode "dry": what it would write, every hook fits, everything compiles; "push": writes (compare-and-swap: each game script it touches must be exactly
-- Roadster Escape\src's, each new script must not be there yet), waypoints, reads back. Refuses any place but [TEST] (PlaceId 128232781147140).
-- What goes in: the 23 new scripts in tools\push.lua's FILES; every hook in tools\hooks.lua; the wheels: port_test\Visuals.lua,
-- CarVisualController.lua, CosmeticFxController.lua (src's with only the copy's wheel blocks, built by the scratchpad's merge_wheels.py) and
-- port_test\Config.lua (src's with the copy's Gloss Black row, the wheel's).
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local MAIN = "http://127.0.0.1:58761/"
local AA = MAIN .. "%5BUPDATE%20TREES/admin-abuse/"
local PLACE = 128232781147140

local WHEELS = {
	["ReplicatedStorage.Shared.Visuals"] = "port_test/Visuals.lua",
	["StarterPlayer.StarterPlayerScripts.Controllers.CarVisualController"] = "port_test/CarVisualController.lua",
	["StarterPlayer.StarterPlayerScripts.Controllers.CosmeticFxController"] = "port_test/CosmeticFxController.lua",
	["ReplicatedStorage.Shared.Config"] = "port_test/Config.lua",
}

local function get(url: string): string
	return (string.gsub(HS:GetAsync(url, true), "\r", ""))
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

local function find(parts: { string }): (Instance?, Instance?)
	local cur = game:GetService(parts[1])
	for i = 2, #parts - 1 do
		cur = cur and cur:FindFirstChild(parts[i])
	end
	return cur and cur:FindFirstChild(parts[#parts]), cur
end

return function(opts)
	opts = opts or {}
	local mode = opts.mode or "dry"
	local out = { mode = mode, rows = {}, problems = {} }
	if game.PlaceId ~= PLACE then
		out.problems = { "not [TEST] Tesla Roadster Game (PlaceId " .. tostring(game.PlaceId) .. "): nothing done" }
		return out
	end
	local manifest = HS:JSONDecode(get(MAIN .. "build/manifest.json"))
	local fileOf = {}
	for _, e in manifest do
		fileOf[e.path] = e.file
	end
	local hooksSrc = get(AA .. "tools/hooks.lua")
	local cut = string.find(hooksSrc, "\n-- only: optional", 1, true)
	local HOOKS = loadstring(string.sub(hooksSrc, 1, cut) .. "\nreturn HOOKS\n", "=hooks")()
	local plan = {}
	-- the game's own scripts: hooked (and the wheels' four)
	local touched = {}
	for _, h in HOOKS do
		touched[table.concat(h.path, ".")] = true
	end
	for path in WHEELS do
		touched[path] = true
	end
	for path in touched do
		local inst = find(string.split(path, "."))
		local file = fileOf[path]
		if not inst or not file then
			table.insert(out.problems, path .. ": " .. (if inst then "not in the manifest" else "not in this place"))
			continue
		end
		local now = (string.gsub(SES:GetEditorSource(inst), "\r", ""))
		local base = get(MAIN .. file)
		if now ~= base then
			table.insert(out.problems, path .. ": this place's copy isn't src's (" .. #now .. " vs " .. #base .. ")")
		end
		local text = if WHEELS[path] then get(AA .. WHEELS[path]) else base
		local applied = 0
		for _, h in HOOKS do
			if table.concat(h.path, ".") == path then
				if string.find(text, h.mark, 1, true) then
					table.insert(out.problems, path .. ": already has " .. h.mark)
				elseif count(text, h.find) ~= 1 then
					table.insert(out.problems, path .. ": a hook's place is there " .. count(text, h.find) .. " times: " .. h.mark)
				else
					local a, b = string.find(text, h.find, 1, true)
					text = string.sub(text, 1, (a :: number) - 1) .. h.put .. string.sub(text, (b :: number) + 1)
					applied += 1
				end
			end
		end
		local fn, err = loadstring(text)
		if not fn then
			table.insert(out.problems, path .. ": doesn't compile: " .. tostring(err))
		end
		table.insert(plan, { inst = inst, path = path, now = now, text = text })
		table.insert(out.rows, string.format("%s: %d -> %d chars, %d hooks%s", path, #now, #text, applied, if WHEELS[path] then ", the wheel blocks" else ""))
	end
	-- the new scripts
	local pushSrc = get(AA .. "tools/push.lua")
	for path in string.gmatch(pushSrc, '\n\t"([%w/]+)",') do
		local parts = string.split(path, "/")
		local inst = find(parts)
		if inst then
			table.insert(out.problems, path .. ": already in this place")
			continue
		end
		local text = get(AA .. "src/" .. path .. ".luau")
		local fn, err = loadstring(text)
		if not fn then
			table.insert(out.problems, path .. ": doesn't compile: " .. tostring(err))
		end
		table.insert(plan, { parts = parts, path = path, text = text, new = true })
		table.insert(out.rows, string.format("%s: new, %d chars", path, #text))
	end
	-- who gets the panel (the server re-checks on every command): Config.Admins, no group rank
	local cfg = get(AA .. "src/ReplicatedStorage/Shared/AdminAbuse/Config.luau")
	local admins = string.match(cfg, "Config%.Admins = (%b{})")
	out.admins = admins
	out.adminGroup = string.match(cfg, "Config%.AdminGroup = ([^\n]*)")
	if mode ~= "push" then
		return out
	end
	if #out.problems > 0 then
		out.refused = "problems above: nothing written"
		return out
	end
	CHS:SetWaypoint("Before Admin Abuse + wheels port (11-06)")
	local wrote = 0
	for _, p in plan do
		local inst = p.inst
		if p.new then
			local parent = game:GetService(p.parts[1])
			for i = 2, #p.parts - 1 do
				local n = parent:FindFirstChild(p.parts[i])
				if not n then
					n = Instance.new("Folder")
					n.Name = p.parts[i]
					n.Parent = parent
				end
				parent = n
			end
			local m = Instance.new("ModuleScript")
			m.Name = p.parts[#p.parts]
			m.Parent = parent
			inst = m
			p.inst = m
		end
		SES:UpdateSourceAsync(inst, function(was)
			was = string.gsub(was, "\r", "")
			if p.now ~= nil and was ~= p.now then
				table.insert(out.problems, p.path .. ": changed under me, left")
				return was
			end
			wrote += 1
			return p.text
		end)
	end
	CHS:SetWaypoint("Admin Abuse + wheels port (11-06)")
	local same = 0
	for _, p in plan do
		if p.inst and (string.gsub(SES:GetEditorSource(p.inst), "\r", "")) == p.text then
			same += 1
		end
	end
	out.wrote, out.readBack = wrote, same .. " / " .. #plan
	return out
end
