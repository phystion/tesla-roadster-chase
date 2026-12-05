-- Ports Admin Abuse into TESLA ROADSTER CHASE, the live game's place (user, 11-06: "port all of this to tesla roadster chase -admin abuse panel all
-- of that. Just make sure - > you dont give admin panel to everyone, ONLY me Cedar_rb and also make it so admin panel cant give me money like in
-- [TEST] does"; asked, the user: no new wheels, the intro's R15 cast included). Not published: the user publishes.
-- Run in THAT Studio (edit) with execute_luau:
--   local HS = game:GetService("HttpService")
--   return HS:JSONEncode(loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/port_live.lua", true))()({ mode = "dry" }))
-- mode "dry": works out every text (the 23 new scripts from admin-abuse\src, Config with OpenToAll and TestTools nil, every hook in tools\hooks.lua
-- on the game's own scripts from Roadster Escape\src), checks that Studio holds exactly src's text for each script it hooks and none of the new
-- ones yet, that everything compiles, and that here the panel is Cedar_RB's alone and gives no money; `post` = a save server's URL: sends the texts
-- (one request a file, port_live__<file>, and port_live_index.json: { [main src file] = that name }) for tools\port_live_write.py. mode "push": the
-- same checks, then writes them (one undo step:
-- "Before Admin Abuse into Tesla Roadster Chase" / "Admin Abuse into Tesla Roadster Chase"), reads back. Refuses any place but the live game's.
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local MAIN = "http://127.0.0.1:58761/"
local AA = MAIN .. "%5BUPDATE%20TREES/admin-abuse/"
local LIVE_PLACE, LIVE_GAME = 122379697375766, 10772217708
local CEDAR = 79943553

-- the 23 new scripts: their DataModel path, their source in admin-abuse\src, their file in the main game's src (build\tools\pack.py's MAP)
local NEW = {}
for _, row in {
	{ "ReplicatedStorage.Shared.AdminAbuse.", "Shared/AdminAbuse/", { "CineAudio", "CineCast", "CineClips", "CineDirector", "CineFx", "CineRig", "CineShots", "CineStage", "Config", "RunMusic", "RunRules", "State" } },
	{ "ReplicatedStorage.Shared.", "Shared/", { "IntroCast" } },
	{ "ServerScriptService.Lib.", "Server/Lib/", { "AdminAbuseSync", "AdminFilmSet", "AdminFreeze", "AdminRun" } },
	{ "ServerScriptService.Services.", "Server/Services/", { "AdminAbuseService" } },
	{ "StarterPlayer.StarterPlayerScripts.Controllers.", "Client/Controllers/", { "AdminAbuseController" } },
	{ "StarterPlayer.StarterPlayerScripts.UI.", "Client/UI/", { "AdminAbusePanel", "AdminBanner", "AdminRunBar", "AdminRunResults" } },
} do
	for _, name in row[3] do
		local path = row[1] .. name
		table.insert(NEW, { path = path, src = string.gsub(path, "%.", "/"), file = "src/" .. row[2] .. name .. ".lua" })
	end
end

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

local function replaceOnce(text: string, find: string, put: string): (string, boolean)
	if count(text, find) ~= 1 then
		return text, false
	end
	local a, b = string.find(text, find, 1, true)
	return string.sub(text, 1, (a :: number) - 1) .. put .. string.sub(text, (b :: number) + 1), true
end

local function findPath(path: string): Instance?
	local parts = string.split(path, ".")
	local cur: Instance? = game:GetService(parts[1])
	for i = 2, #parts do
		cur = cur and cur:FindFirstChild(parts[i])
	end
	return cur
end

local function source(inst: Instance): string
	local ok, s = pcall(function()
		return SES:GetEditorSource(inst)
	end)
	return if ok and type(s) == "string" then s else (inst :: any).Source
end

local function hooksFrom(rel: string): { any }
	local src = get(AA .. rel)
	local a = string.find(src, "\n-- only: optional", 1, true)
	return loadstring(string.sub(src, 1, a) .. "\nreturn HOOKS\n", "=hooks")()
end

-- Admin Abuse's Config as the live game gets it: the panel never open to everyone, no testing tools (MY CASH); checked by running it
local function liveConfig(text: string, problems: { string }): string
	local typ = " :: { placeId: number, gameId: number }?"
	local ok1, ok2
	text, ok1 = replaceOnce(text, "Config.OpenToAll = { placeId = 128232781147140, gameId = 10772883442 }" .. typ,
		"Config.OpenToAll = nil" .. typ .. " -- THE LIVE GAME: never open to everyone (user 11-06: \"ONLY me Cedar_rb\")")
	text, ok2 = replaceOnce(text, "Config.TestTools = { placeId = 128232781147140, gameId = 10772883442 }" .. typ,
		"Config.TestTools = nil" .. typ .. " -- THE LIVE GAME: no testing tools, the panel gives no money (user 11-06)")
	if not ok1 or not ok2 then
		table.insert(problems, "Config: OpenToAll / TestTools lines not found exactly once (" .. tostring(ok1) .. ", " .. tostring(ok2) .. ")")
		return text
	end
	local fn = loadstring(text, "=Config")
	local okRun, C = pcall(fn :: any)
	if not okRun or type(C) ~= "table" then
		table.insert(problems, "Config: doesn't run: " .. tostring(C))
		return text
	end
	local admins = {}
	for id, on in C.Admins do
		if on then
			table.insert(admins, id)
		end
	end
	local checks = {
		{ C.OpenToAll == nil, "OpenToAll is nil" },
		{ C.TestTools == nil, "TestTools is nil" },
		{ C.AdminGroup == nil, "no admin group" },
		{ #admins == 1 and admins[1] == CEDAR, "the admin list is Cedar_RB alone" },
		{ C.openToAll(LIVE_PLACE, LIVE_GAME) == false and C.openToAll(game.PlaceId, game.GameId) == false, "openToAll false here" },
		{ C.testTools(LIVE_PLACE, LIVE_GAME) == false and C.testTools(game.PlaceId, game.GameId) == false, "testTools false here" },
		{ C.openToAll(128232781147140, 10772883442) == false and C.testTools(128232781147140, 10772883442) == false, "off even for [TEST]'s ids" },
	}
	for _, c in checks do
		if not c[1] then
			table.insert(problems, "Config: NOT " .. c[2])
		end
	end
	return text
end

return function(opts)
	opts = opts or {}
	local mode = opts.mode or "dry"
	local out = { mode = mode, rows = {}, problems = {} }
	if game.PlaceId ~= LIVE_PLACE or game.GameId ~= LIVE_GAME then
		out.problems = { "not the live game's place: PlaceId " .. game.PlaceId .. ", GameId " .. game.GameId }
		return out
	end
	local manifest = HS:JSONDecode(get(MAIN .. "build/manifest.json"))
	local fileOf = {}
	for _, e in manifest do
		fileOf[e.path] = e.file
	end
	local texts = {} -- main src file -> text
	local plan = {}
	-- the new scripts
	for _, n in NEW do
		local text = get(AA .. "src/" .. n.src .. ".luau")
		if n.path == "ReplicatedStorage.Shared.AdminAbuse.Config" then
			text = liveConfig(text, out.problems)
		end
		if findPath(n.path) then
			table.insert(out.problems, n.path .. ": already in this Studio")
		end
		if fileOf[n.path] then
			table.insert(out.problems, n.path .. ": already in the main src manifest")
		end
		local fn, err = loadstring(text, "=" .. n.path)
		if not fn then
			table.insert(out.problems, n.path .. ": doesn't compile: " .. tostring(err))
		end
		texts[n.file] = text
		table.insert(plan, { kind = "new", path = n.path, text = text })
	end
	-- the hooks, on the game's own scripts as src has them
	local byScript, order = {}, {}
	for _, h in hooksFrom("tools/hooks.lua") do
		local key = table.concat(h.path, ".")
		local row = byScript[key]
		if not row then
			local file = fileOf[key]
			local inst = findPath(key)
			if not file or not inst then
				table.insert(out.problems, key .. ": " .. (if file then "not in this Studio" else "not in the main src manifest"))
				continue
			end
			local disk = get(MAIN .. file)
			local now = source(inst)
			if now ~= disk then
				table.insert(out.problems, key .. ": Studio isn't src's text (" .. #now .. " vs " .. #disk .. ")")
			end
			row = { path = key, file = file, inst = inst, was = disk, text = disk, hooks = 0 }
			byScript[key] = row
			table.insert(order, key)
		end
		if string.find(row.text, h.mark, 1, true) then
			table.insert(out.problems, key .. ": already has " .. h.mark)
			continue
		end
		local text, ok = replaceOnce(row.text, h.find, h.put)
		if not ok then
			table.insert(out.problems, key .. ": the hook's place is there " .. count(row.text, h.find) .. " times: " .. h.mark)
			continue
		end
		row.text = text
		row.hooks += 1
	end
	for _, key in order do
		local row = byScript[key]
		local fn, err = loadstring(row.text, "=" .. key)
		if not fn then
			table.insert(out.problems, key .. ": doesn't compile after the hooks: " .. tostring(err))
		end
		texts[row.file] = row.text
		table.insert(plan, { kind = "hook", path = key, inst = row.inst, was = row.was, text = row.text })
		table.insert(out.rows, string.format("%s: %d hooks, %d -> %d chars", key, row.hooks, #row.was, #row.text))
	end
	table.insert(out.rows, string.format("%d new scripts, %d of the game's scripts hooked", #NEW, #order))
	if opts.post then
		-- one file a request (all of them at once is over HttpService's size limit), then the list
		local names = {}
		for file, text in texts do
			local name = "port_live__" .. string.gsub(file, "/", "__")
			HS:PostAsync(opts.post .. name, text, Enum.HttpContentType.TextPlain)
			names[file] = name
		end
		HS:PostAsync(opts.post .. "port_live_index.json", HS:JSONEncode(names), Enum.HttpContentType.ApplicationJson)
		table.insert(out.rows, "texts posted to " .. opts.post .. " (port_live_index.json)")
	end
	if mode ~= "push" then
		return out
	end
	if #out.problems > 0 then
		out.refused = "problems above: nothing written"
		return out
	end
	CHS:SetWaypoint("Before Admin Abuse into Tesla Roadster Chase")
	local wrote = 0
	for _, p in plan do
		if p.kind == "new" then
			local parts = string.split(p.path, ".")
			local cur: Instance = game:GetService(parts[1])
			for i = 2, #parts - 1 do
				local nxt = cur:FindFirstChild(parts[i])
				if not nxt then
					nxt = Instance.new("Folder")
					nxt.Name = parts[i]
					nxt.Parent = cur
				end
				cur = nxt :: Instance
			end
			local s = Instance.new("ModuleScript")
			s.Name = parts[#parts]
			s.Parent = cur
			SES:UpdateSourceAsync(s, function()
				return p.text
			end)
			wrote += 1
		else
			local changed = false
			SES:UpdateSourceAsync(p.inst, function(old)
				if old ~= p.was then
					return old -- (changed under us: left alone, reported below)
				end
				changed = true
				return p.text
			end)
			if changed then
				wrote += 1
			else
				table.insert(out.problems, p.path .. ": changed while porting, left alone")
			end
		end
	end
	CHS:SetWaypoint("Admin Abuse into Tesla Roadster Chase")
	local back = 0
	for _, p in plan do
		local inst = findPath(p.path)
		if inst and source(inst) == p.text then
			back += 1
		end
	end
	out.wrote = wrote
	out.readBack = back .. " / " .. #plan
	return out
end
