-- Round 15 (2026-11-07) into TESLA ROADSTER CHASE's Studio (the main place): the 11 scripts tools\port_round15.py staged in port_live\round15\
-- (pre\ = what each holds now, new\ = what goes in, index.json). Run in THAT Studio's edit view with execute_luau:
--   local HS = game:GetService("HttpService")
--   return HS:JSONEncode(loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/port_round15.lua", true))()({ mode = "dry" }))
-- mode "dry": compare-and-swap checks only (Studio's text of each = pre\, every new text compiles, the live Config: Cedar_RB alone, no money tools);
-- mode "push": the same, then writes them in one undo step ("Before Admin Abuse round 15" / "Admin Abuse round 15") and reads them back; mode "undo": pre\
-- back (Studio's text must be new\). Refuses any place but the live game's, and play mode.
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local STAGE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/port_live/round15/"
local LIVE_PLACE, LIVE_GAME = 122379697375766, 10772217708
local CEDAR = 79943553

local function get(url: string): string
	return (string.gsub(HS:GetAsync(url, true), "\r", ""))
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
	return (string.gsub(SES:GetEditorSource(inst :: any), "\r", ""))
end

local function liveConfigProblems(text: string, problems: { string })
	local fn, err = loadstring(text, "=Config")
	if not fn then
		table.insert(problems, "Config: doesn't compile: " .. tostring(err))
		return
	end
	local okRun, C = pcall(fn :: any)
	if not okRun or type(C) ~= "table" then
		table.insert(problems, "Config: doesn't run: " .. tostring(C))
		return
	end
	local admins = {}
	for id, on in C.Admins do
		if on then
			table.insert(admins, id)
		end
	end
	for _, c in {
		{ C.OpenToAll == nil, "OpenToAll is nil" },
		{ C.TestTools == nil, "TestTools is nil" },
		{ C.AdminGroup == nil, "no admin group" },
		{ #admins == 1 and admins[1] == CEDAR, "the admin list is Cedar_RB alone" },
		{ C.openToAll(LIVE_PLACE, LIVE_GAME) == false and C.openToAll(game.PlaceId, game.GameId) == false, "openToAll false here" },
		{ C.testTools(LIVE_PLACE, LIVE_GAME) == false and C.testTools(game.PlaceId, game.GameId) == false, "testTools false here" },
		{ C.openToAll(128232781147140, 10772883442) == false and C.testTools(128232781147140, 10772883442) == false, "off even for [TEST]'s ids" },
		{ type(C.cineSeconds) == "function" and C.Cine.Rate == 1.12, "the film's rate 1.12" },
	} do
		if not c[1] then
			table.insert(problems, "Config: NOT " .. c[2])
		end
	end
end

return function(opts)
	opts = opts or {}
	local mode = opts.mode or "dry"
	-- (opts.stage: another staged round's folder under port_live\, e.g. "round15b": IntroCast's hair, after the asset audit)
	if type(opts.stage) == "string" and string.match(opts.stage, "^[%w_]+$") then
		STAGE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/port_live/" .. opts.stage .. "/"
	end
	local out = { mode = mode, rows = {}, problems = {} }
	if game.PlaceId ~= LIVE_PLACE or game.GameId ~= LIVE_GAME then
		out.problems = { "not the live game's place (" .. game.PlaceId .. " / " .. game.GameId .. "): refused" }
		return out
	end
	if RunService:IsRunning() then
		out.problems = { "this is a running test, not the edit view: refused" }
		return out
	end
	local index = HS:JSONDecode(HS:GetAsync(STAGE .. "index.json", true))
	local from, to = "pre/", "new/"
	if mode == "undo" then
		from, to = "new/", "pre/"
	end
	local plan = {}
	for _, row in index do
		local inst = findPath(row.path)
		local want = get(STAGE .. from .. row.file)
		local put = get(STAGE .. to .. row.file)
		if not inst or not inst:IsA("LuaSourceContainer") then
			table.insert(out.problems, row.path .. ": not in this place")
			continue
		end
		local have = source(inst)
		if have ~= want then
			table.insert(out.problems, row.path .. ": Studio's text isn't " .. from .. " (" .. #have .. " vs " .. #want .. " chars): someone changed it")
			continue
		end
		local fn, err = loadstring(put, "=" .. row.path)
		if not fn then
			table.insert(out.problems, row.path .. ": the new text doesn't compile: " .. tostring(err))
			continue
		end
		if row.path == "ReplicatedStorage.Shared.AdminAbuse.Config" and mode ~= "undo" then
			liveConfigProblems(put, out.problems)
		end
		table.insert(plan, { inst = inst, path = row.path, put = put })
		table.insert(out.rows, row.path .. ": " .. #want .. " -> " .. #put)
	end
	if #out.problems > 0 or mode == "dry" or #plan ~= #index then
		out.ready = #out.problems == 0 and #plan == #index
		return out
	end
	local name = if opts.stage == "round15b" then "Admin Abuse round 15b (intro hair)" else "Admin Abuse round 15"
	local label = if mode == "undo" then name .. " taken back" else name
	CHS:SetWaypoint("Before " .. label)
	for _, p in plan do
		SES:UpdateSourceAsync(p.inst :: any, function()
			return p.put
		end)
	end
	CHS:SetWaypoint(label)
	local same = 0
	for _, p in plan do
		if source(p.inst) == p.put then
			same += 1
		else
			table.insert(out.problems, p.path .. ": read back differs")
		end
	end
	out.readBack = same .. " / " .. #plan
	return out
end
