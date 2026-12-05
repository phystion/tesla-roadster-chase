-- maps-server/tools/install.lua: the testing server's scripts (maps-server/manifest.json, built by tools/build.py from the main game's
-- src + patches) into the place THIS Studio has open, edit mode. The same DataModel paths as the main game.
--   local run = loadstring(HttpService:GetAsync(BASE .. "tools/install.lua", true))()
--   run({ mode = "dry" })       what would be made / changed (default)
--   run({ mode = "install" })   make / update every script; mark each with attribute MapsKit = its hash; two undo waypoints
--   run({ mode = "verify" })    every manifest script against the place
--   run({ mode = "remove" })    take every MapsKit-marked script out again
-- Refused anywhere but the [MAPS] Testing Server experience (GameId 10776701755) or a local file (PlaceId 0) whose name is one of
-- the four maps; refused outright in Tesla Roadster Chase. Sources are fetched one by one (HttpService allows ~500 a minute:
-- a second run a moment later may have to wait). Progress in _G.MAPS_INSTALL; it runs in its own thread: poll that.
local HttpService = game:GetService("HttpService")
local ScriptEditorService = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")

local BASE = "http://127.0.0.1:58761/%5Bupdate%202%20tree/maps-server/"
local ROOT = "http://127.0.0.1:58761/"
local TRC_PLACE = 122379697375766
local MAPS_GAME = 10776701755
local LOCAL_NAMES = { "night city", "shuto", "big usa", "ashford", "dayton" }

local function enc(path: string): string
	return (path:gsub("%%", "%%25"):gsub(" ", "%%20"):gsub("%[", "%%5B"):gsub("%]", "%%5D"))
end
local function get(url: string): string
	return (HttpService:GetAsync(url .. "?t=" .. tostring(os.clock()), true):gsub("\r", ""))
end

local function allowed(): (boolean, string)
	if game.PlaceId == TRC_PLACE then
		return false, "this is Tesla Roadster Chase: never here"
	end
	if game.GameId == MAPS_GAME then
		return true, "[MAPS] Testing Server experience"
	end
	if game.PlaceId == 0 then
		local n = string.lower(game.Name)
		for _, w in LOCAL_NAMES do
			if string.find(n, w, 1, true) then
				return true, "local map file " .. game.Name
			end
		end
	end
	return false, ("not a testing-server place (place %d, game %d, %s)"):format(game.PlaceId, game.GameId, game.Name)
end

return function(opts: any)
	opts = opts or {}
	local mode = opts.mode or "dry"
	local okPlace, why = allowed()
	if not okPlace then
		return "REFUSED: " .. why
	end
	local state: any = { mode = mode, done = false, at = 0, total = 0, out = {} }
	_G.MAPS_INSTALL = state
	task.spawn(function()
		local ok, err = xpcall(function()
			local out = state.out
			if mode == "remove" then
				CHS:SetWaypoint("Before MapsKit removed")
				local n = 0
				for _, svc in { game:GetService("ReplicatedStorage"), game:GetService("ReplicatedFirst"), game:GetService("ServerScriptService"), game:GetService("StarterPlayer") } do
					for _, d in svc:GetDescendants() do
						if d:IsA("LuaSourceContainer") and d:GetAttribute("MapsKit") ~= nil and d.Parent then
							d:Destroy()
							n += 1
						end
					end
				end
				CHS:SetWaypoint("MapsKit removed")
				table.insert(out, "removed " .. n .. " scripts")
				return
			end
			local manifest = HttpService:JSONDecode(get(BASE .. "manifest.json"))
			state.total = #manifest
			local made, changed, same, bad = 0, 0, 0, 0
			if mode == "install" then
				CHS:SetWaypoint("Before MapsKit install (" .. #manifest .. " scripts)")
			end
			local paths = {}
			for _, row in manifest do
				paths[row.path] = row.class
			end
			for i, row in manifest do
				state.at = i
				local names = string.split(row.path, ".")
				local node: Instance = game:GetService(names[1])
				local missingParent = false
				for j = 2, #names - 1 do
					local child = node:FindFirstChild(names[j])
					if not child then
						if mode ~= "install" then
							missingParent = true
							break
						end
						child = Instance.new("Folder")
						child.Name = names[j]
						child.Parent = node
					end
					node = child
				end
				local name = names[#names]
				local inst = if missingParent then nil else node:FindFirstChild(name)
				if inst and not inst:IsA("LuaSourceContainer") then
					bad += 1
					table.insert(out, "CLASH " .. row.path .. " is a " .. inst.ClassName)
					continue
				end
				local source = nil
				local function src()
					if not source then
						source = get(ROOT .. enc(row.file))
						if (i % 40) == 0 then
							task.wait(0.2)
						end
					end
					return source
				end
				if not inst then
					made += 1
					if mode == "install" then
						-- (the source is fetched first: UpdateSourceAsync's callback may not yield)
						local text = src()
						local s = Instance.new(row.class)
						s.Name = name
						s:SetAttribute("MapsKit", row.sha1)
						s.Parent = node
						ScriptEditorService:UpdateSourceAsync(s, function()
							return text
						end)
					end
				else
					local cur = (ScriptEditorService:GetEditorSource(inst):gsub("\r", ""))
					local marked = inst:GetAttribute("MapsKit")
					if marked == row.sha1 and #cur == row.len then
						same += 1
					elseif cur == src() then
						same += 1
						if mode == "install" then
							inst:SetAttribute("MapsKit", row.sha1)
						end
					else
						changed += 1
						if mode == "install" then
							local text = src()
							ScriptEditorService:UpdateSourceAsync(inst, function()
								return text
							end)
							inst:SetAttribute("MapsKit", row.sha1)
						elseif #out < 30 then
							table.insert(out, "differs " .. row.path .. " (" .. #cur .. " here, " .. row.len .. " built)")
						end
					end
				end
			end
			-- marked scripts the build no longer has
			local stale = 0
			for _, svc in { game:GetService("ReplicatedStorage"), game:GetService("ReplicatedFirst"), game:GetService("ServerScriptService"), game:GetService("StarterPlayer") } do
				for _, d in svc:GetDescendants() do
					if d:IsA("LuaSourceContainer") and d:GetAttribute("MapsKit") ~= nil then
						local p = d:GetFullName()
						if paths[p] == nil then
							stale += 1
							if mode == "install" then
								d:Destroy()
							elseif #out < 30 then
								table.insert(out, "stale " .. p)
							end
						end
					end
				end
			end
			if mode == "install" then
				CHS:SetWaypoint("MapsKit install (" .. #manifest .. " scripts)")
			end
			table.insert(out, 1, ("%s in %s (%s): %d scripts: %d %s, %d %s, %d same, %d stale %s, %d clashes"):format(mode, game.Name, why, #manifest, made,
				if mode == "install" then "made" else "to make", changed, if mode == "install" then "updated" else "to update", same, stale, if mode == "install" then "removed" else "to remove", bad))
		end, function(e)
			return tostring(e) .. "\n" .. debug.traceback()
		end)
		if not ok then
			table.insert(state.out, "ERROR " .. tostring(err))
		end
		state.done = true
	end)
	return "started " .. mode
end
