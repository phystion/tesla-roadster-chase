-- Cops reward timer push: puts this folder's scripts into the local copy "cops reward timer + community + crew.rbxl" (Studio, edit) with
-- compare-and-swap: each script is written only if Studio still holds exactly what it is expected to hold (`expect`), so nobody's later edit
-- is overwritten. Compile-checks each file, reads each back, sets undo waypoints around it all. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-reward-timer/tools/push.lua", true))()(opts)
-- opts.dry = true: compare only, write nothing. opts.sync = true: also bring the copy's three cop scripts that only differed from the main
-- game's src on 11-06 (ArrestService, PoliceService, PoliceController) up to it (done once, 11-06; main has changed since: don't).
-- Refuses any Studio but the local copy (place name check).
local HS = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local CHS = game:GetService("ChangeHistoryService")
local ROOT = "http://127.0.0.1:58761/"
local HERE = ROOT .. "%5BUPDATE%20TREES/cops-reward-timer/"
local PLACE = "cops reward timer + community + crew"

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

local S = HERE .. "src/"
local PRE, PRE_CREW, PUSHED1 = HERE .. "removed/pre/", HERE .. "removed/pre_crew/", HERE .. "removed/pushed1/"
local V2 = HERE .. "removed/pushed_crew_v2/"
-- each script as Studio held it before the escape times (5 / 10 / 25 / 45 min) + the chase layout on every device (11-06)
local ESC1 = HERE .. "removed/pushed_esc1/"
-- ... and before the escape clock counting up, EXTREME / INSANE 15 minutes, the chase panel without stars / timer / fine, CODES' dots (11-06)
local ESC2 = HERE .. "removed/pushed_esc2/"
-- ... and EscapeBar as first pushed with them, before its amounts' size cap took the HUD's scale (11-06)
local ESC3 = HERE .. "removed/pushed_esc3/"
-- the copy's script (DataModel path), the file in src (same path + .lua), what Studio may hold now (false = must not exist yet)
local function item(path: string, ...: any): any
	local expect = { ... }
	table.insert(expect, S .. path .. ".lua") -- (already pushed: fine, nothing changes)
	return { path = path, new = S .. path .. ".lua", expect = expect }
end
local ITEMS = {
	-- the cops reward timer (11-06, pushed then)
	item("ReplicatedStorage/Shared/ChaseConfig", PRE .. "ChaseConfig.lua", ESC1 .. "ChaseConfig.lua", ESC2 .. "ChaseConfig.lua"),
	item("ServerScriptService/Services/ChaseService", PRE .. "ChaseService.lua", ESC1 .. "ChaseService.lua", ESC2 .. "ChaseService.lua"),
	item("StarterPlayer/StarterPlayerScripts/UI/EscapeBar", false, ESC1 .. "EscapeBar.lua", ESC2 .. "EscapeBar.lua", ESC3 .. "EscapeBar.lua"),
	item("StarterPlayer/StarterPlayerScripts/UI/Hud", PRE .. "Hud.lua", PUSHED1 .. "Hud.lua", PRE_CREW .. "Hud.lua", ESC1 .. "Hud.lua", ESC2 .. "Hud.lua"),
	-- codes + crews (11-06); V2 = each script as pushed by ~08:0xZ, before round 3 (the tag in blue brackets, the names
	-- over characters and cars, the leaderboard's plates, the phone title row, the Discord line in CODES)
	item("ReplicatedStorage/Shared/CrewConfig", false, V2 .. "CrewConfig.lua"),
	item("ReplicatedStorage/Shared/CodeConfig", false),
	item("ReplicatedStorage/Shared/NetDefs", PRE_CREW .. "NetDefs.lua"),
	item("ServerScriptService/Lib/CrewStore", false),
	item("ServerScriptService/Lib/RewardCodes", false),
	item("ServerScriptService/Services/CrewService", false),
	item("ServerScriptService/Services/CodeService", false),
	item("ServerScriptService/Services/DataService", PRE_CREW .. "DataService.lua"),
	item("StarterPlayer/StarterPlayerScripts/Controllers/CarVisualController", PRE_CREW .. "CarVisualController.lua", V2 .. "CarVisualController.lua"),
	item("StarterPlayer/StarterPlayerScripts/Controllers/CrewNametagController", false),
	item("StarterPlayer/StarterPlayerScripts/UI/ShopIcons", PRE_CREW .. "ShopIcons.lua", ESC2 .. "ShopIcons.lua"),
	item("StarterPlayer/StarterPlayerScripts/UI/DailyButton", PRE_CREW .. "DailyButton.lua"),
	item("StarterPlayer/StarterPlayerScripts/UI/PanelHost", PRE_CREW .. "PanelHost.lua"),
	item("StarterPlayer/StarterPlayerScripts/UI/SettingsPanel", PRE_CREW .. "SettingsPanel.lua", V2 .. "SettingsPanel.lua"),
	item("StarterPlayer/StarterPlayerScripts/UI/TextField", false),
	-- (then the JOIN / CREATE page, the two create steps and LEADERBOARD, 11-06: user, with a picture of another game's
	-- Clubs page, "instead of top Gangs make it say Leaderboard. Join Crew and Create Crew should be same option ...")
	item("StarterPlayer/StarterPlayerScripts/UI/CrewPanel", false, HERE .. "removed/pushed_crew_v1/CrewPanel.lua", V2 .. "CrewPanel.lua"),
	-- the CREW icon (11-06): main's ProgressConfig + Icons.crew; first the glossy one (the user's pick "Glossy (crew-v2)"), then the
	-- races copy's brushed one (user: "Yes, use brushed")
	item("ReplicatedStorage/Shared/ProgressConfig", PRE_CREW .. "ProgressConfig.lua", HERE .. "removed/pushed_crew_glossy/ProgressConfig.lua"),
}
local SYNC = {
	{ path = "ServerScriptService/Services/ArrestService", new = ROOT .. "src/Server/Services/ArrestService.lua",
		expect = { PRE .. "ArrestService.lua", ROOT .. "src/Server/Services/ArrestService.lua" } },
	{ path = "ServerScriptService/Services/PoliceService", new = ROOT .. "src/Server/Services/PoliceService.lua",
		expect = { PRE .. "PoliceService.lua", ROOT .. "src/Server/Services/PoliceService.lua" } },
	{ path = "StarterPlayer/StarterPlayerScripts/Controllers/PoliceController", new = ROOT .. "src/Client/Controllers/PoliceController.lua",
		expect = { PRE .. "PoliceController.lua", ROOT .. "src/Client/Controllers/PoliceController.lua" } },
}

return function(opts: any?)
	opts = opts or {}
	local name = game.Name
	if not string.find(string.lower(name), PLACE, 1, true) then
		return "STOPPED: this Studio is " .. name .. ", not the local copy (" .. PLACE .. ")"
	end
	local list = table.clone(ITEMS)
	if opts.sync then
		for _, it in SYNC do
			table.insert(list, it)
		end
	end
	-- 1. every script checked first: nothing is written unless all of them hold what they should
	local plan, out = {}, {}
	for _, it in list do
		local s = at(it.path)
		local src = get(it.new)
		if not src then
			return "FETCH FAILED " .. it.new
		end
		local okExpect = false
		for _, e in it.expect do
			if e == false then
				okExpect = okExpect or s == nil
			elseif s and s:IsA("LuaSourceContainer") then
				local want = get(e)
				okExpect = okExpect or (want ~= nil and (string.gsub((s :: any).Source, "\r", "")) == want)
			end
		end
		if not okExpect then
			return "STOPPED, nothing written: " .. it.path .. (if s then " holds something else than expected" else " is missing")
		end
		local fn, err = loadstring(src)
		if not fn then
			return "STOPPED, nothing written: " .. it.path .. " does not compile: " .. tostring(err)
		end
		if not s then
			local parts = string.split(it.path, "/")
			if not at(table.concat(parts, "/", 1, #parts - 1)) then
				return "STOPPED, nothing written: no folder for " .. it.path
			end
		end
		table.insert(plan, { it = it, s = s, src = src })
	end
	if opts.dry then
		for _, p in plan do
			local same = p.s ~= nil and (string.gsub((p.s :: any).Source, "\r", "")) == p.src
			table.insert(out, p.it.path .. (if same then " already new" elseif p.s then " would change" else " would be made"))
		end
		return "DRY\n" .. table.concat(out, "\n")
	end
	-- 2. write
	CHS:SetWaypoint("Before cops reward timer push")
	for _, p in plan do
		local s = p.s
		if not s then
			local parts = string.split(p.it.path, "/")
			local parent = at(table.concat(parts, "/", 1, #parts - 1))
			local m = Instance.new("ModuleScript")
			m.Name = parts[#parts]
			m.Parent = parent
			s = m
		end
		SES:UpdateSourceAsync(s :: any, function()
			return p.src
		end)
	end
	CHS:SetWaypoint("Cops reward timer push")
	-- 3. read back
	for _, p in plan do
		local s = at(p.it.path)
		local same = s ~= nil and (string.gsub((s :: any).Source, "\r", "")) == p.src
		table.insert(out, p.it.path .. " " .. #p.src .. (if same then " ok" else " READBACK DIFFERS"))
	end
	return table.concat(out, "\n")
end
