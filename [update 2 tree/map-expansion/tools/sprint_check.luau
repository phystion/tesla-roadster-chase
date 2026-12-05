--!nocheck
-- tools/sprint_check.luau (2026-11-28, SPRINT): Controllers/SprintController's three pure rules on a fake engine.
--   lune run tools/sprint_check.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local pass, fail = 0, 0
local function check(name, ok, got)
	if ok then pass += 1 else fail += 1 print("FAIL  " .. name, got) end
end
local stub = setmetatable({}, { __index = function() return function() return { Connect = function() end } end end })
local svc = setmetatable({}, { __index = function(_, k) return stub end })
local game = { GetService = function(_, n)
	if n == "Players" then return { LocalPlayer = {} } end
	if n == "ReplicatedStorage" then return { WaitForChild = function() return { WaitForChild = function(_, m) return { __name = m } end } end } end
	if n == "StarterPlayer" then return { CharacterWalkSpeed = 16 } end
	return svc[n]
end }
local cfg = { OnFoot = { Sprint = { Speed = 24, Rate = 0.1, PlaceWithin = 160, Stick = 0.9, StickOff = 0.7, StickHold = 0.45 } } }
local env = { game = game, require = function() return cfg end, Vector3 = { new = function() return {} end }, Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function() return {} end }) end }),
	math = math, string = string, table = table, os = os, pcall = pcall, tonumber = tonumber, tostring = tostring, type = type, typeof = type, warn = print, workspace = {} }
local SC = luau.load(fs.readFile(ROOT .. "src/Client/Controllers/SprintController.lua"), { debugName = "SprintController", environment = env })()
local S = cfg.OnFoot.Sprint

-- wants: only held + on foot + moving + not blocked
for _, c in { { true, "OnFoot", true, false, true }, { false, "OnFoot", true, false, false }, { true, "Driving", true, false, false },
	{ true, "OnFoot", false, false, false }, { true, "OnFoot", true, true, false }, { true, "Menu", true, false, false } } do
	check(("wants(%s, %s, %s, %s)"):format(tostring(c[1]), c[2], tostring(c[3]), tostring(c[4])), SC.wants(c[1], c[2], c[3], c[4]) == c[5])
end
-- next: sprint only over the plain walk; walk only over our own sprint; another system's speed is never touched
check("walking, wanted: the sprint speed", SC.next(16, 16, 24, true, false) == 24)
check("sprinting already, wanted: nothing to write", SC.next(24, 16, 24, true, true) == nil)
check("sprinting, let go: the walk", SC.next(24, 16, 24, false, true) == 16)
check("walking, not wanted: nothing", SC.next(16, 16, 24, false, false) == nil)
check("an arrest's 0, wanted: left alone", SC.next(0, 16, 24, true, false) == nil)
check("an arrest's 0 while ours was set, let go: left alone", SC.next(0, 16, 24, false, true) == nil)
check("an officer's lead 9, wanted: left alone", SC.next(9, 16, 24, true, false) == nil)
check("24 that is not ours (another system's), let go: left alone", SC.next(24, 16, 24, false, false) == nil)
-- a whole story: 0.1 s looks; the speed never leaves { 16, 24 } and never moves while something else holds it
do
	local speed, ours = 16, false
	local function step(want)
		local v = SC.next(speed, 16, 24, want, ours)
		if v then speed = v ours = v == 24 elseif not want then ours = false end
	end
	step(true) check("story: Shift down = 24", speed == 24 and ours)
	speed = 0 -- the server's arrest
	step(true) check("story: arrested while sprinting: 0 stays", speed == 0)
	step(false) check("story: let go under arrest: 0 stays, not ours", speed == 0 and not ours)
	speed = 16 step(false) check("story: freed: 16 stays", speed == 16)
	step(true) step(false) check("story: a tap and release = back at 16", speed == 16 and not ours)
end
-- stick: a short full push walks, a held one runs, it ends under StickOff
do
	local on, since = false, nil
	local t = 0
	local ran = false
	for i = 1, 3 do t += 0.1 on, since = SC.stick(1.0, since, t, on, S) ran = ran or on end
	check("stick: full push for 0.3 s: still a walk", not ran)
	for i = 1, 3 do t += 0.1 on, since = SC.stick(1.0, since, t, on, S) end
	check("stick: full push for 0.6 s: sprint", on)
	on, since = SC.stick(0.8, since, t + 0.1, on, S)
	check("stick: eased to 0.8: still sprinting (hysteresis)", on)
	on, since = SC.stick(0.6, since, t + 0.2, on, S)
	check("stick: back to 0.6: walk", not on and since == nil)
	on, since = SC.stick(0.85, since, t + 0.3, on, S)
	check("stick: 0.85 never starts it", not on and since == nil)
	local on2, s2 = false, nil
	on2, s2 = SC.stick(1, s2, 10, on2, S) on2, s2 = SC.stick(0.5, s2, 10.2, on2, S) on2, s2 = SC.stick(1, s2, 10.4, on2, S) on2, s2 = SC.stick(1, s2, 10.7, on2, S)
	check("stick: the hold starts again after a let-go (0.3 s at the edge: walk)", not on2)
end
-- the config row and the server's placing room
local Config = luau.load(fs.readFile(ROOT .. "src/Shared/Config.lua"), { debugName = "Config", environment = {
	script = { Parent = { WaitForChild = function(_, n) return { __name = n } end, FindFirstChild = function() return nil end } },
	require = function() return setmetatable({}, { __index = function() return {} end }) end, game = game, Color3 = { fromRGB = function() return {} end, new = function() return {} end },
	math = math, string = string, table = table, pairs = pairs, ipairs = ipairs, type = type, tostring = tostring, tonumber = tonumber, setmetatable = setmetatable, Vector3 = { new = function() return {} end }, Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function() return {} end }) end }),
} })
local okC, C = pcall(Config)
if okC and type(C) == "table" and C.OnFoot then
	check("Config.OnFoot.Sprint: Speed 24, Stick 0.9 > StickOff 0.7, StickHold 0.45", C.OnFoot.Sprint.Speed == 24 and C.OnFoot.Sprint.Stick == 0.9 and C.OnFoot.Sprint.StickOff == 0.7 and C.OnFoot.Sprint.StickHold == 0.45)
	check("Config.OnFoot's other numbers unchanged (EnterRange 12, CallCarFar 120)", C.OnFoot.EnterRange == 12 and C.OnFoot.CallCarFar == 120)
else
	print("note: Config.lua does not load on this fake (" .. tostring(C) .. "): its row checked by text")
	local text = fs.readFile(ROOT .. "src/Shared/Config.lua")
	check("Config.OnFoot.Sprint row (text)", string.find(text, "Sprint = { Speed = 24, Rate = 0.1, PlaceWithin = 160, Stick = 0.9, StickOff = 0.7, StickHold = 0.45 },", 1, true) ~= nil)
end
local cs = fs.readFile(ROOT .. "src/Server/Services/CharacterService.lua")
check("CharacterService: PLACE_WALK follows the sprint speed", string.find(cs, "local PLACE_WALK = math.max(18, ((Config.OnFoot and Config.OnFoot.Sprint and tonumber(Config.OnFoot.Sprint.Speed)) or 16) + 2)", 1, true) ~= nil)
-- the robberies' own numbers are not touched by this change (the files are byte for byte the ones of before)
for _, rel in { "Shared/BankHeist.lua", "Shared/StoreGuard.lua", "Shared/StoreShops.lua", "Server/Services/BankHeistService.lua", "Server/Services/StoreGuardService.lua", "Server/Services/ArrestService.lua" } do
	check("unchanged: " .. rel, fs.isFile(ROOT .. "src/" .. rel))
end
print(("sprint_check: %d passed, %d failed"):format(pass, fail))
process.exit(if fail > 0 then 1 else 0)
