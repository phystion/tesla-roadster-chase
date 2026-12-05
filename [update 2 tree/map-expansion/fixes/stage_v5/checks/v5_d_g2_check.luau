--!nocheck
-- fixes/stage_v5/checks/v5_d_g2_check.luau (V5 2026-11-28, job D): tools/g2_check.luau with ONE change: RFC_NEW = the V5 stage's
-- RaceFeatureController, RFC_OLD = today's (stage_v5/pre = src). Its section 14 then replays every old zone through both:
-- the same force frame for frame = the KICK / SOFT LANDING hunks change nothing for a zone without their attributes.
-- tools/g2_check.luau (contract G2, 2026-11-23; Lune 0.10.5): THE ACTIVITIES' RULES ON A FAKE WORLD. Runs the staged
-- modules as they are (fixes/stage_activities/src: Shared/Activities, Shared/ActivityRules, Shared/ActivityKinds/Golf +
-- Bowl + Holo, Lib/Activity/*, Services/ActivityService) with the game's own RaceReferee / RaceConfig / RoutePaths (src),
-- on fakes for everything else (Net, DataService, CashBoost, Notices, the clock, the ground under the car). Every place
-- of the design (its row in Shared/Activities) is driven the way a car would: the time trials along their routes, the
-- pads through the client's LAUNCH push (the same rule as RaceFeatureController's), the updrafts up the column and along
-- the rings, ZERO-G through its orbs, a golf round and a bowling game by their reports. Then the refusals (a skipped
-- gate, off the route, a car put on a target, a stroke from afar, a ball holed too fast, pins counted too early ...), the
-- golf ball's maths on a fake green, the pins' "down" rule, the holo road's windows, the pay and its farming model, the
-- saved field's sanitizer, and every Lua file of contract G2 compiled.
-- ACTIVITIES 2 2026-11-23 (contract G2b: fixes/stage_activities2/src, the eight scripts it changes; the rest as pushed,
-- from src): NOTHING STARTS BY ITSELF. Every run in sections 2 .. 9 is ARMED first (the car stopped on the place's START
-- pad); section 12 drives every place UNARMED (nothing starts, no event, no attribute, no notice: all 25 rows, the sky
-- climb from the road's foot to the top); 13 the arming rules (times out, the pad drops it, refused in a chase / quest /
-- tutorial, the chained lap's quiet end, the boost rings' refill); 14 THE REAL RaceFeatureController (today's and the
-- staged one, each loaded here on a fake car): every updraft flown through the staged module's own force (time to the
-- top ring, the speed there, the rings, the touchdown, the server judge's result), the same places as contract G2 built
-- them through today's module (the "before"), and the old zones replayed through the staged module: the same force,
-- frame for frame.
--   lune run tools/g2_check.luau      (prints the counts; exit code 1 on any failure)
-- NOT Roblox: Lune's CFrame.lookAt is replaced by Roblox's rule (as tools/z2_harness.luau does); no physics, no parts.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local task = require("@lune/task")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local SRC = ROOT .. "src/"
local ST = WORK .. "fixes/stage_activities2/src/" -- (G2b) the eight changed scripts; contract G2's others are in src (pushed)
local PRE = WORK .. "fixes/stage_activities2/pre/src/"

local V3 = roblox.Vector3
local Vector3 = setmetatable({ xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1), zero = V3.new(0, 0, 0), one = V3.new(1, 1, 1) }, { __index = V3 })
local CF = roblox.CFrame
local function lookAt(at, target, up)
	local look = (target - at).Unit
	local right = look:Cross(up or V3.new(0, 1, 0))
	if right.Magnitude < 1e-6 then
		right = look:Cross(V3.new(0, 0, 1))
	end
	right = right.Unit
	return CF.fromMatrix(at, right, right:Cross(look), -look)
end
local CFrame = setmetatable({
	lookAt = lookAt,
	identity = CF.new(),
	fromAxisAngle = function(axis, ang)
		local ok, r = pcall(function()
			return CF.fromAxisAngle(axis, ang)
		end)
		return if ok then r else CF.new()
	end,
}, { __index = CF })
local Y = V3.new(0, 1, 0)

---------------------------------------------------------------------------------------------------------------------
-- results
---------------------------------------------------------------------------------------------------------------------
local pass, fail = 0, 0
local fails = {}
local function check(name: string, ok: boolean, detail: string?)
	if ok then
		pass += 1
	else
		fail += 1
		table.insert(fails, name .. (if detail then ": " .. detail else ""))
	end
end
local notes = {}
local function note(s: string)
	table.insert(notes, s)
end

---------------------------------------------------------------------------------------------------------------------
-- fakes
---------------------------------------------------------------------------------------------------------------------
local function signal()
	return { Connect = function()
		return { Disconnect = function() end }
	end }
end
local clock = 1000
local events = {} -- { player, kind, data }
local notices = {}
local warns = {}

local function newPlayer(id: number)
	local attrs = {}
	local p = { UserId = id, Name = "P" .. id, DisplayName = "Player" .. id, Parent = true, Character = nil }
	function p:GetAttribute(k)
		return attrs[k]
	end
	function p:SetAttribute(k, v)
		attrs[k] = v
	end
	return p
end
local Players = { list = {}, PlayerRemoving = signal(), PlayerAdded = signal() }
function Players:GetPlayers()
	return self.list
end

local profiles = {}
local cashLog = {}
local sanitizers = {}
local DataService = {}
function DataService:get(p)
	return profiles[p]
end
function DataService:addCash(p, n, why)
	table.insert(cashLog, { p = p, n = n, why = why })
	profiles[p].cash = (profiles[p].cash or 0) + n
end
function DataService:addSanitizer(fn, owner)
	table.insert(sanitizers, { fn = fn, owner = owner })
end
function DataService:isPersistent()
	return true
end
local CharacterService = { isDriving = function()
	return true
end }
local RaceService = { isRacing = function()
	return false
end }
local multi = 1
local CashBoost = { multi = function()
	return multi
end }
local handlers = {}
local Net = {
	fire = function(p, name, kind, data)
		table.insert(events, { p = p, name = name, kind = kind, data = data })
	end,
	on = function(name, fn)
		handlers[name] = fn
	end,
	handle = function(name, fn)
		handlers[name] = fn
	end,
}
local Notices = { tell = function(p, key)
	table.insert(notices, key)
end }

local FILES = {
	["ReplicatedStorage.Shared.Activities"] = ST .. "Shared/Activities.lua",
	["ReplicatedStorage.Shared.ActivityRules"] = ST .. "Shared/ActivityRules.lua",
	["ReplicatedStorage.Shared.ActivityKinds.Golf"] = SRC .. "Shared/ActivityKinds/Golf.lua",
	["ReplicatedStorage.Shared.ActivityKinds.Bowl"] = SRC .. "Shared/ActivityKinds/Bowl.lua",
	["ReplicatedStorage.Shared.ActivityKinds.Holo"] = SRC .. "Shared/ActivityKinds/Holo.lua",
	["ReplicatedStorage.Shared.Race.RaceConfig"] = SRC .. "Shared/Race/RaceConfig.lua",
	["ReplicatedStorage.Shared.Race.RoutePaths"] = SRC .. "Shared/Race/RoutePaths.lua",
	["ServerScriptService.Lib.RaceReferee"] = SRC .. "Server/Lib/RaceReferee.lua",
	["ServerScriptService.Lib.RaceBoard"] = SRC .. "Server/Lib/RaceBoard.lua",
	["ServerScriptService.Lib.Activity.Trial"] = SRC .. "Server/Lib/Activity/Trial.lua",
	["ServerScriptService.Lib.Activity.Pad"] = SRC .. "Server/Lib/Activity/Pad.lua",
	["ServerScriptService.Lib.Activity.Updraft"] = ST .. "Server/Lib/Activity/Updraft.lua",
	["ServerScriptService.Lib.Activity.Orbs"] = SRC .. "Server/Lib/Activity/Orbs.lua",
	["ServerScriptService.Lib.Activity.Golf"] = SRC .. "Server/Lib/Activity/Golf.lua",
	["ServerScriptService.Lib.Activity.Bowl"] = SRC .. "Server/Lib/Activity/Bowl.lua",
	["ServerScriptService.Services.ActivityService"] = ST .. "Server/Services/ActivityService.lua",
}
local refills = {} -- (G2b) VehicleService:refillJets calls: { player }
local VehicleService = { refillJets = function(_, p)
	table.insert(refills, p)
end }
local FAKES = {
	["ServerScriptService.Services.VehicleService"] = VehicleService,
	["ReplicatedStorage.Shared.Net"] = Net,
	["ReplicatedStorage.Shared.CashBoost"] = CashBoost,
	["ServerScriptService.Lib.Notices"] = Notices,
	["ServerScriptService.Services.DataService"] = DataService,
	["ServerScriptService.Services.CharacterService"] = CharacterService,
	["ServerScriptService.Services.RaceService"] = RaceService,
}
local function srcOf(path: string): (string?, boolean)
	local rest = string.match(path, "^ReplicatedStorage%.Shared%.(.+)$")
	if not rest then
		return nil, false
	end
	local p = SRC .. "Shared/" .. string.gsub(rest, "%.", "/")
	if fs.isFile(p .. ".lua") then
		return p .. ".lua", false
	end
	return nil, fs.isDir(p)
end
local function exists(path: string): boolean
	if FILES[path] or FAKES[path] then
		return true
	end
	local f, dir = srcOf(path)
	if f or dir then
		return true
	end
	for _, t in { FILES, FAKES } do
		for k in t do
			if string.sub(k, 1, #path + 1) == path .. "." then
				return true
			end
		end
	end
	return false
end
local nodes = {}
local node
node = function(path: string)
	local n = nodes[path]
	if n then
		return n
	end
	n = setmetatable({ path = path, Name = string.match(path, "([^%.]+)$") }, {
		__index = function(self, k)
			if k == "Parent" then
				local pp = string.match(path, "^(.*)%.[^%.]+$")
				return if pp then node(pp) else nil
			end
			return nil
		end,
	})
	function n:WaitForChild(name)
		local c = path .. "." .. name
		assert(exists(c), "no " .. c)
		return node(c)
	end
	function n:FindFirstChild(name)
		local c = path .. "." .. name
		return if exists(c) then node(c) else nil
	end
	function n:IsA()
		return false
	end
	nodes[path] = n
	return n
end

local HttpService = {
	JSONDecode = function(_, s)
		return require("@lune/serde").decode("json", s)
	end,
	JSONEncode = function(_, v)
		return require("@lune/serde").encode("json", v)
	end,
}
local RunService = { Heartbeat = signal(), IsStudio = function()
	return true
end, IsServer = function()
	return true
end }
local CollectionService = { GetTagged = function()
	return {}
end, GetInstanceAddedSignal = function()
	return signal()
end, GetInstanceRemovedSignal = function()
	return signal()
end }
local fakeGame = { PlaceId = 0 }
function fakeGame:GetService(name)
	if name == "Players" then
		return Players
	elseif name == "RunService" then
		return RunService
	elseif name == "HttpService" then
		return HttpService
	elseif name == "CollectionService" then
		return CollectionService
	elseif name == "ReplicatedStorage" or name == "ServerScriptService" then
		return node(name)
	end
	return setmetatable({}, { __index = function()
		return function() end
	end })
end
local fakeWorkspace = {
	Gravity = 196.2,
	GetServerTimeNow = function()
		return clock
	end,
	Raycast = function()
		return nil
	end,
	FindFirstChild = function()
		return nil
	end,
}
local Enum = setmetatable({}, { __index = function(_, k)
	return setmetatable({}, { __index = function(_, k2)
		return k .. "." .. k2
	end })
end })

local loaded = {}
local req
local function envFor(n)
	return setmetatable({
		script = n,
		game = fakeGame,
		workspace = fakeWorkspace,
		Enum = Enum,
		RaycastParams = { new = function()
			return {}
		end },
		Vector3 = Vector3,
		CFrame = CFrame,
		Color3 = roblox.Color3,
		Vector2 = roblox.Vector2, -- (G2b: the real DriveConfig, for section 14)
		task = task,
		warn = function(...)
			table.insert(warns, table.concat({ ... }, " "))
		end,
		require = function(m)
			return req(m)
		end,
	}, { __index = _G })
end
req = function(n)
	local path = n.path
	if FAKES[path] then
		return FAKES[path]
	end
	if loaded[path] ~= nil then
		return loaded[path]
	end
	local file = FILES[path] or srcOf(path)
	assert(file, "no module " .. path)
	local src = string.gsub(fs.readFile(file), "\r", "")
	local fn = luau.load(src, { debugName = path, environment = envFor(n) })
	local v = fn()
	loaded[path] = v
	return v
end

local Activities = req(node("ReplicatedStorage.Shared.Activities"))
local Rules = req(node("ReplicatedStorage.Shared.ActivityRules"))
local GolfBall = req(node("ReplicatedStorage.Shared.ActivityKinds.Golf"))
local BowlPins = req(node("ReplicatedStorage.Shared.ActivityKinds.Bowl"))
local Holo = req(node("ReplicatedStorage.Shared.ActivityKinds.Holo"))
local Board = req(node("ServerScriptService.Lib.RaceBoard"))
Board.init({})
Board.setDeps({
	players = function()
		return Players.list
	end,
	userInfos = function()
		return {}
	end,
	clock = function()
		return clock
	end,
	spawn = function(f, ...)
		f(...)
	end,
	wait = function() end,
	budget = function()
		return true
	end,
})
local AS = req(node("ServerScriptService.Services.ActivityService"))
AS:Init()
local ctx = AS._ctx
local K = Activities.Kinds

-- the ground under the car (the judges' ctx.below): set per test
local groundFn = function(_pos)
	return -1000
end
ctx.below = function(pos)
	return pos.Y - groundFn(pos)
end

local function newRun(id: number)
	local p = newPlayer(id)
	Players.list = { p }
	profiles[p] = { cash = 0, raceBest = {} }
	for _, s in sanitizers do
		s.fn(profiles[p], {})
	end
	return p
end

local function carAt(pos, look, up)
	local l = V3.new(look.X, 0, look.Z)
	if l.Magnitude < 1e-3 then
		l = V3.new(0, 0, -1)
	end
	l = l.Unit
	local u = up or Y
	local right = l:Cross(u)
	if right.Magnitude < 1e-3 then
		right = l:Cross(Y)
	end
	right = right.Unit
	local cf = CF.fromMatrix(pos, right, right:Cross(l) * (if u.Y < 0 then -1 else 1), -l)
	if u.Y < 0 then
		cf = CF.fromMatrix(pos, -right, -Y, -l)
	end
	return { PrimaryPart = { Position = pos, CFrame = cf } }
end

local function step(p, pos, look, up, dt)
	clock += dt or (1 / 15)
	AS.step(p, carAt(pos, look, up), clock)
end

-- (G2b) ARMED: the car stopped on the row's START pad until the pad acts (Arm.Dwell s at 15 Hz + a sample)
local function arm(p, row)
	local c = Rules.v3(row.pad.p) + Y * 1.8
	for _ = 1, 18 do
		step(p, c, V3.new(0, 0, -1))
	end
	return p:GetAttribute("ActivityArmed") == row.id
end

local function eventsOf(p, kind)
	local out = {}
	for _, e in events do
		if e.p == p and e.kind == kind then
			table.insert(out, e.data)
		end
	end
	return out
end
local function lastFinish(p)
	local f = eventsOf(p, "finish")
	return f[#f]
end

-- drive a polyline at `speed`, the server sampling at 15 Hz; upAt(pos) for the roof axis (the mag roll)
local function drive(p, path, speed, upAt)
	local seg = 1
	local along = 0
	local pos = path[1]
	local dt = 1 / 15
	local guard = 0
	while seg < #path and guard < 20000 do
		guard += 1
		local left = speed * dt
		while left > 0 and seg < #path do
			local a, b = path[seg], path[seg + 1]
			local L = (b - a).Magnitude
			if along + left < L then
				along += left
				left = 0
			else
				left -= (L - along)
				seg += 1
				along = 0
			end
		end
		local a = path[math.min(seg, #path)]
		local b = path[math.min(seg + 1, #path)]
		local dir = if (b - a).Magnitude > 1e-6 then (b - a).Unit else V3.new(0, 0, -1)
		pos = a + dir * along
		step(p, pos, dir, if upAt then upAt(pos) else nil, dt)
	end
	return pos
end

local function v3(t)
	return Rules.v3(t)
end
local function flat(v)
	return V3.new(v.X, 0, v.Z)
end

---------------------------------------------------------------------------------------------------------------------
-- 1. the rules as maths
---------------------------------------------------------------------------------------------------------------------
do
	local box = { p = { 0, 0, 0 }, l = { 0, 0, -1 }, u = { 0, 1, 0 } }
	local size = { 20, 30, 6 }
	check("gate: forward through the middle", Rules.crossed(box, size, V3.new(0, 2, 5), V3.new(0, 2, -5)))
	check("gate: backward does not count", not Rules.crossed(box, size, V3.new(0, 2, -5), V3.new(0, 2, 5)))
	check("gate: beside the box", not Rules.crossed(box, size, V3.new(15, 2, 5), V3.new(15, 2, -5)))
	check("gate: 4 under the surface still counts", Rules.crossed(box, size, V3.new(0, -3.5, 5), V3.new(0, -3.5, -5)))
	check("gate: crossing fraction", math.abs(Rules.crossFrac(box, V3.new(0, 2, 5), V3.new(0, 2, -15)) - 0.25) < 1e-6)
	local golf = Activities.byId.GOLF_UPLAND
	local h = golf.holes[1]
	local c = v3(h.cup.c)
	check("golf: a ball resting in the cup is holed", Rules.golfInCup(golf, h, V3.new(c.X, h.cup.top - 1.5 + 4, c.Z), 0))
	check("golf: a ball on the green round the cup is not", not Rules.golfInCup(golf, h, V3.new(c.X + 9, h.cup.top + 4, c.Z), 0))
	check("golf: a ball over the cup on the green's level is not", not Rules.golfInCup(golf, h, V3.new(c.X, h.cup.top + 4, c.Z), 0))
	local sq = { { 0, 0 }, { 10, 0 }, { 10, 10 }, { 0, 10 } }
	check("poly: inside", Rules.inPoly(sq, 5, 5, 0))
	check("poly: outside", not Rules.inPoly(sq, 12, 5, 0))
	check("poly: grown", Rules.inPoly(sq, 11, 5, 3))
	local tg = { c = { 0, 0, 0 }, r = { 42, 32, 22, 12, 5 }, pts = { 10, 25, 50, 75, 100 } }
	check("darts: bull", Rules.darts(tg, V3.new(2, 0, 2)) == 100)
	check("darts: outer ring", Rules.darts(tg, V3.new(40, 0, 0)) == 10)
	check("darts: off", Rules.darts(tg, V3.new(50, 0, 0)) == 0)
	check("clock", Rules.clock(83.46) == "1:23.4", Rules.clock(83.46))
end

---------------------------------------------------------------------------------------------------------------------
-- 2. the time trials: every trial row driven along its route (and the refusals on one)
---------------------------------------------------------------------------------------------------------------------
local function trialPath(row)
	local route = {}
	for _, q in row.route do
		table.insert(route, v3(q) + Y * 1.85)
	end
	local g = if row.closed == false then row.startGate else row.cps[#row.cps]
	local gp = v3(g.box.p) + Y * 1.85
	local gl = flat(v3(g.box.l)).Unit
	-- the route point nearest the start gate, then on from there
	local bi, bd = 1, math.huge
	for i, q in route do
		local d = flat(q - gp).Magnitude
		if d < bd then
			bi, bd = i, d
		end
	end
	local path = { gp - gl * 40, gp }
	local function after(i)
		return (route[i] - gp):Dot(gl) > 1
	end
	if row.closed == false then
		for i = bi, #route do
			if after(i) or i > bi then
				table.insert(path, route[i])
			end
		end
		local n = #path
		local last = (path[n] - path[n - 1]).Unit
		table.insert(path, path[n] + last * 40)
	else
		local n = #route
		for k = 1, n do
			local i = ((bi - 1 + k) % n) + 1
			table.insert(path, route[i])
		end
		table.insert(path, gp + gl * 40)
	end
	return path
end

local trialIds = {}
for _, row in Activities.Places do
	if row.kind == "trial" then
		table.insert(trialIds, row.id)
	end
end
for i, id in trialIds do
	local row = Activities.byId[id]
	local p = newRun(100 + i)
	local path = trialPath(row)
	local upAt = nil
	if row.roll then
		local a, b = v3(row.cps[row.roll.from].box.p), v3(row.cps[row.roll.to].box.p)
		local d = (b - a)
		upAt = function(pos)
			local t = (pos - a):Dot(d) / d:Dot(d)
			return if t > 0.35 and t < 0.65 then V3.new(0, -1, 0) else Y
		end
	end
	local speed = 60
	check(id .. ": armed on its START pad", arm(p, row))
	drive(p, path, speed, upAt)
	local starts = eventsOf(p, "start")
	local cps = eventsOf(p, "cp")
	local fin = lastFinish(p)
	check(id .. ": the run starts at its start gate", #starts >= 1)
	check(id .. ": every checkpoint in order", #cps >= #row.cps - 1, ("%d of %d"):format(#cps, #row.cps))
	check(id .. ": finished", fin ~= nil and fin.ok == true, fin and tostring(fin.why) or "no finish")
	if fin and fin.ok then
		local expect = (row.length or 1000) / speed
		check(id .. ": the time fits the length", fin.time > expect * 0.6 and fin.time < expect * 1.5, ("%.1f s for %d studs"):format(fin.time, row.length or 0))
		check(id .. ": paid", (fin.cash or 0) > 0 and fin.first == true, tostring(fin.cash))
		note(("%-14s %s  %d checkpoints  %.1f s at 60 studs/s  +$%d (first clear included)"):format(id, if row.closed == false then "sprint " else "circuit", #row.cps, fin.time, fin.cash))
	end
	if row.roll then
		-- the same run without the roll: refused
		local p2 = newRun(150 + i)
		arm(p2, row)
		drive(p2, path, speed, nil)
		local f2 = lastFinish(p2)
		check(id .. ": no roll = no result", f2 ~= nil and f2.ok == false and f2.why == "roll", f2 and tostring(f2.why) or "no finish")
	end
end

-- refusals on the first circuit: off the route, a gate skipped by a shortcut, the clock
do
	local row
	for _, r in Activities.Places do
		if r.kind == "trial" and r.closed ~= false then
			row = r
			break
		end
	end
	local path = trialPath(row)
	-- off the route: after the start, 80 studs off for 1 s
	local p = newRun(201)
	arm(p, row)
	drive(p, { path[1], path[2], path[3] }, 60)
	local q = path[3] + V3.new(500, 0, 0)
	for _ = 1, 20 do
		step(p, q, V3.new(1, 0, 0))
	end
	local f = lastFinish(p)
	check("trial: off the route ends the run", f ~= nil and f.ok == false and f.why == "off", f and tostring(f.why) or "no finish")
	-- the clock
	local p2 = newRun(202)
	arm(p2, row)
	drive(p2, { path[1], path[2], path[3] }, 60)
	for _ = 1, (row.maxTime + 2) * 15 do
		step(p2, path[3], V3.new(0, 0, -1))
	end
	local f2 = lastFinish(p2)
	check("trial: over its time ends the run", f2 ~= nil and f2.ok == false and f2.why == "time", f2 and tostring(f2.why) or "no finish")
	-- a skipped gate: through the start, then straight to the second gate's box (the first never passed)
	local p3 = newRun(203)
	arm(p3, row)
	drive(p3, { path[1], path[2], path[3] }, 60)
	local g2 = row.cps[2]
	local gp, gl = v3(g2.box.p) + Y * 1.85, flat(v3(g2.box.l)).Unit
	-- (teleport-free: a straight line there at 60 studs/s, ignoring the route; it leaves the route first, so either "off" or "skip")
	drive(p3, { path[3], gp - gl * 20, gp + gl * 20 }, 60)
	local f3 = lastFinish(p3)
	check("trial: a shortcut past a gate is no result", f3 ~= nil and f3.ok == false and (f3.why == "skip" or f3.why == "off"), f3 and tostring(f3.why) or "no finish")
	-- busy: a chase refuses the start (a notice), a race too
	local p4 = newRun(204)
	p4:SetAttribute("Heat", 2)
	notices = {}
	check("trial: a chase refuses arming (the notice)", not arm(p4, row) and notices[1] == "chase" and p4:GetAttribute("ActivityArm") == nil, tostring(notices[1]))
	drive(p4, { path[1], path[2], path[3] }, 60)
	check("trial: no start in a chase", #eventsOf(p4, "start") == 0)
end

---------------------------------------------------------------------------------------------------------------------
-- 3. the jump pads: the client's LAUNCH push (RaceFeatureController's rule), the flight, the touchdown, the result
---------------------------------------------------------------------------------------------------------------------
local G = 90
local function surfaceOf(row)
	return if row.target then row.target.c[2] else row.land.box.p[2] - row.land.size[2] / 2
end
local function inLandXZ(row, pos)
	local cf = Rules.cf(row.land.box)
	local lp = cf:PointToObjectSpace(pos)
	local s = v3(row.land.size)
	return math.abs(lp.X) <= s.X / 2 and math.abs(lp.Z) <= s.Z / 2
end
-- one jump from vIn studs/s, the push on or not; returns the finish data
local function jump(p, row, vIn, push)
	local cf = Rules.cf(row.launch.box)
	local look = flat(cf.LookVector).Unit
	local base = v3(row.start.p)
	local landTop = surfaceOf(row)
	local pos = V3.new(base.X, base.Y + 1.85, base.Z) - look * 60
	local vel = look * vIn
	local dt = 1 / 240
	local launched, tl, flying, landed = false, 0, false, false
	local target = look * row.V + Y * row.U
	local T = row.T
	local untilSample = 0
	groundFn = function(q)
		if landed or inLandXZ(row, q) then
			return if inLandXZ(row, q) then landTop else -1000
		end
		if not launched then
			return base.Y
		end
		return -1000
	end
	for _ = 1, 240 * 14 do
		local prev = pos
		if not launched then
			local la, lb = cf:PointToObjectSpace(pos), cf:PointToObjectSpace(pos + vel * dt)
			if la.Z > 0 and lb.Z <= 0 and push and vel:Dot(look) >= 30 then
				launched, flying = true, true
			end
		end
		if launched and tl < T + 0.25 and flying then
			local left = math.max(T - tl, dt)
			local want = (target - vel) / left + Y * G
			if want.Magnitude > 420 then
				want = want.Unit * 420
			end
			vel += (want - Y * G) * dt
			tl += dt
			if tl >= T and (target - vel).Magnitude <= 4 then
				tl = T + 1 -- (done)
			end
		elseif flying then
			vel -= Y * (G * dt)
		end
		pos += vel * dt
		-- the ground: the plate's level before the launch; the landing (or nothing) after
		local gy = groundFn(pos)
		if landed then
			if gy > -500 then
				-- on the landing: on its surface, braking at once (tools/world_reach.lua's 65 studs/s^2)
				pos = V3.new(pos.X, gy + 1.85, pos.Z)
				local sp = V3.new(vel.X, 0, vel.Z).Magnitude
				local dec = 65 * dt
				vel = if sp > dec then V3.new(vel.X, 0, vel.Z) * ((sp - dec) / sp) else V3.new(0, 0, 0)
			else
				-- rolled off its edge
				landed, flying = false, true
			end
		elseif pos.Y - 1.85 <= gy and (vel.Y <= 0 or not launched) then
			pos = V3.new(pos.X, gy + 1.85, pos.Z)
			vel = V3.new(vel.X, 0, vel.Z)
			if flying and launched then
				landed = true
				flying = false
			end
		end
		if pos.Y < -200 then
			break
		end
		untilSample -= dt
		if untilSample <= 0 then
			untilSample = 1 / 15
			step(p, pos, if vel.Magnitude > 1 then vel else look, nil, 1 / 15)
			if process.env.G2_TRACE == row.id then
				pcall(function()
					local run = AS:runOf(p)
					print(("t %.2f pos (%.1f, %.1f, %.1f) vel (%.1f, %.1f, %.1f) below %.1f inLand %s launched %s landed %s run %s"):format(clock, pos.X, pos.Y, pos.Z,
						vel.X, vel.Y, vel.Z, ctx.below(pos), tostring(Rules.inBox(row.land.box, row.land.size, pos)), tostring(launched), tostring(landed),
						if run then ("air %s touched %s"):format(tostring(run.air), tostring(run.touched)) else "-"))
				end)
			end
			local f = lastFinish(p)
			if f and #eventsOf(p, "start") > 0 then
				return f, pos
			end
		end
		local _ = prev
	end
	for _ = 1, 15 * 6 do
		step(p, pos, look, nil, 1 / 15)
		local f = lastFinish(p)
		if f then
			return f, pos
		end
	end
	return lastFinish(p), pos
end

for i, row in Activities.Places do
	if row.kind ~= "pad" then
		continue
	end
	for _, vIn in { 35, 60, 100 } do
		local p = newRun(300 + i * 10 + vIn)
		arm(p, row)
		local f, at = jump(p, row, vIn, true)
		local starts = #eventsOf(p, "start")
		check(("%s from %d: the run starts at the plate"):format(row.id, vIn), starts == 1)
		check(("%s from %d: a result"):format(row.id, vIn), f ~= nil and f.ok == true, f and tostring(f.why) or "no finish")
		if f and f.ok and vIn == 60 then
			note(("%-14s %-6s from 60: %s  +$%d"):format(row.id, row.sub or "", if row.target then (tostring(f.points) .. " points") else "landed", f.cash or 0))
		end
		local _ = at
	end
	-- crossing too slowly for the push: "slow"
	local p = newRun(390 + i)
	arm(p, row)
	local f = jump(p, row, 27, true)
	check(row.id .. ": too slow for the push = no result", f ~= nil and f.ok == false and f.why == "slow", f and tostring(f.why) or "no finish")
end
-- a car put on a target faster than it can fly there: refused
do
	local row = Activities.byId.PAD_FARMDARTS
	local p = newRun(399)
	arm(p, row)
	local cf = Rules.cf(row.launch.box)
	local look = flat(cf.LookVector).Unit
	local base = v3(row.start.p) + Y * 1.85
	groundFn = function()
		return -1000
	end
	step(p, base - look * 3, look)
	step(p, base + look * 3, look)
	-- (in the air at once, then on the target 0.3 s later)
	step(p, base + look * 8 + Y * 10, look)
	local tgt = v3(row.target.c) + Y * 1.85
	groundFn = function()
		return row.target.c[2]
	end
	step(p, tgt, look, nil, 0.2)
	local f = lastFinish(p)
	check("pad: a car on the target too soon is refused", f ~= nil and f.ok == false and f.why == "quick", f and tostring(f.why) or "no finish")
end

---------------------------------------------------------------------------------------------------------------------
-- 4. the updrafts: up the column through the top ring, along the glide rings, down on the landing deck
---------------------------------------------------------------------------------------------------------------------
for i, row in Activities.Places do
	if row.kind ~= "updraft" then
		continue
	end
	local p = newRun(400 + i)
	local fan = v3(row.fan.c)
	local landTop = row.land.box.p[2] - row.land.size[2] / 2 + 1
	local landC = v3(row.land.box.p)
	groundFn = function(q)
		if flat(q - fan).Magnitude <= row.fan.r then
			return fan.Y
		end
		if Rules.inBox(row.land.box, { row.land.size[1], 1000, row.land.size[3] }, q) then
			return landTop
		end
		return -1000
	end
	local start = fan + Y * 1.85
	check(row.id .. ": armed on its START pad", arm(p, row))
	step(p, start, V3.new(0, 0, -1))
	step(p, start, V3.new(0, 0, -1))
	local path = { start, V3.new(fan.X, row.top + 8, fan.Z) }
	for k = 2, #row.rings do
		table.insert(path, v3(row.rings[k].c))
	end
	table.insert(path, V3.new(landC.X, landTop + 1.85, landC.Z))
	drive(p, path, 40)
	for _ = 1, 30 do
		step(p, V3.new(landC.X, landTop + 1.85, landC.Z), V3.new(0, 0, -1))
		if lastFinish(p) then
			break
		end
	end
	local f = lastFinish(p)
	check(row.id .. ": every ring and the landing", f ~= nil and f.ok == true and f.rings == #row.rings and f.landed == true,
		f and ("%s rings %s landed %s"):format(tostring(f.why), tostring(f.rings), tostring(f.landed)) or "no finish")
	if f and f.ok then
		note(("%-14s rings %d/%d landed  +$%d"):format(row.id, f.rings, #row.rings, f.cash or 0))
	end
	-- across the grille and away on the ground: ends, nothing
	-- (G2b) the pay is the landing alone: all of updraft's Run on the deck (+ the first clear)
	check(row.id .. ": a landing pays all of its Run", f ~= nil and f.cash == Activities.Pay.Run.updraft + Activities.Pay.First, f and tostring(f.cash) or "no finish")
	local p2 = newRun(450 + i)
	arm(p2, row)
	groundFn = function()
		return fan.Y
	end
	drive(p2, { start - V3.new(60, 0, 0), start, start + V3.new(200, 0, 0) }, 40)
	for _ = 1, 60 do
		step(p2, start + V3.new(200, 0, 0), V3.new(1, 0, 0))
		if lastFinish(p2) then
			break
		end
	end
	local f2 = lastFinish(p2)
	check(row.id .. ": driving across the fan pays nothing", f2 ~= nil and f2.ok == false, f2 and tostring(f2.why) or "no finish")
end

---------------------------------------------------------------------------------------------------------------------
-- 5. ZERO-G: through the gate, every orb; and one that leaves the dome
---------------------------------------------------------------------------------------------------------------------
do
	local row = Activities.byId.LABS_ZEROG
	local p = newRun(501)
	groundFn = function()
		return 0
	end
	local gp, gl = v3(row.gate.box.p) + Y * 1.85, flat(v3(row.gate.box.l)).Unit
	local path = { gp - gl * 30, gp + gl * 10 }
	for _, o in row.orbs do
		table.insert(path, v3(o))
	end
	arm(p, row)
	drive(p, path, 30)
	local f = lastFinish(p)
	check("ZERO-G: every orb", f ~= nil and f.ok == true and f.got == #row.orbs, f and tostring(f.why) or "no finish")
	if f and f.ok then
		note(("%-14s %d orbs in %.1f s  +$%d"):format(row.id, f.got, f.time, f.cash or 0))
	end
	local p2 = newRun(502)
	arm(p2, row)
	drive(p2, { gp - gl * 30, gp + gl * 10, v3(row.orbs[1]), v3(row.orbs[1]) + V3.new(0, 0, 0) - gl * 300 }, 40)
	for _ = 1, 30 do
		step(p2, gp - gl * 300, gl)
	end
	local f2 = lastFinish(p2)
	check("ZERO-G: leaving the dome ends the run with what it has", f2 ~= nil and f2.why ~= "time", f2 and tostring(f2.why) or "no finish")
end

---------------------------------------------------------------------------------------------------------------------
-- 6. CAR GOLF: a round by reports; the refusals
---------------------------------------------------------------------------------------------------------------------
do
	local row = Activities.byId.GOLF_UPLAND
	local p = newRun(601)
	groundFn = function()
		return 0
	end
	local function holeTee(h)
		return v3(row.holes[h].tee)
	end
	local t1 = holeTee(1)
	arm(p, row)
	step(p, t1 + V3.new(0, -2, 6), V3.new(0, 0, -1))
	step(p, t1 + V3.new(0, -2, 6), V3.new(0, 0, -1))
	check("golf: an armed car stopped on hole 1's tee starts the round", #eventsOf(p, "start") == 1)
	local report = handlers.ActivityReport
	for h = 1, #row.holes do
		local tee = holeTee(h)
		local cup = row.holes[h].cup
		local c = v3(cup.c)
		-- the car beside the ball at the tee (its own samples)
		for _ = 1, 4 do
			step(p, tee + V3.new(0, -2, 8), V3.new(0, 0, -1))
		end
		local nStroke = #eventsOf(p, "stroke")
		if h == 1 then
			-- a stroke reported with the car far away: refused
			report(p, "stroke", { hole = 1, at = tee + V3.new(0, 0, 200), t = clock })
			check("golf: a stroke where the car is not is refused", #eventsOf(p, "stroke") == nStroke)
			-- the wrong hole: refused
			report(p, "stroke", { hole = 2, at = tee, t = clock })
			check("golf: a stroke on another hole is refused", #eventsOf(p, "stroke") == nStroke)
		end
		report(p, "stroke", { hole = h, at = tee, t = clock })
		check(("golf: hole %d's stroke counts"):format(h), #eventsOf(p, "stroke") == nStroke + 1)
		local inCup = V3.new(c.X, cup.top - 1.5 + row.ball / 2, c.Z)
		if h == 1 then
			-- holed faster than a ball rolls there: refused
			clock += 0.05
			report(p, "holed", { hole = 1, at = inCup, t = clock })
			check("golf: a ball holed too fast is refused", #eventsOf(p, "holed") == 0)
			-- a second touch within Touch s: not a stroke
			report(p, "stroke", { hole = 1, at = tee, t = clock })
			check("golf: two touches within Touch s are one stroke", #eventsOf(p, "stroke") == nStroke + 1)
		end
		for _ = 1, 45 do
			step(p, tee + V3.new(0, -2, 8), V3.new(0, 0, -1))
		end
		report(p, "holed", { hole = h, at = inCup, t = clock })
		check(("golf: hole %d holed"):format(h), #eventsOf(p, "holed") == h)
	end
	local f = lastFinish(p)
	check("golf: the round's result", f ~= nil and f.ok == true and f.strokes == #row.holes, f and tostring(f.strokes) or "no finish")
	if f and f.ok then
		note(("%-14s %d strokes (par %d)  +$%d"):format(row.id, f.strokes, 8, f.cash or 0))
	end
	-- the hole cap: MaxStrokes strokes on hole 1 end it at MaxStrokes + 1
	local p2 = newRun(602)
	arm(p2, row)
	step(p2, t1 + V3.new(0, -2, 6), V3.new(0, 0, -1))
	step(p2, t1 + V3.new(0, -2, 6), V3.new(0, 0, -1))
	for k = 1, K.golf.MaxStrokes do
		for _ = 1, 12 do
			step(p2, t1 + V3.new(0, -2, 8), V3.new(0, 0, -1))
		end
		report(p2, "stroke", { hole = 1, at = t1, t = clock })
	end
	local holes = eventsOf(p2, "hole")
	check("golf: MaxStrokes on a hole moves to the next", #holes == 1 and holes[1].scores[1] == K.golf.MaxStrokes + 1, #holes > 0 and tostring(holes[1].scores[1]) or "none")
end

-- the ball's maths on a fake green: flat at 0, a 14-wide cup 1.5 deep at x 100
do
	local cupC, half = V3.new(100, -1.5, 0), 7
	local function surface(x, z)
		if math.abs(x - cupC.X) <= half and math.abs(z - cupC.Z) <= half then
			return -1.5
		end
		return 0
	end
	local world = {
		sphere = function(o, r, d)
			local L = d.Magnitude
			local n = math.max(1, math.ceil(L / 0.05))
			for k = 1, n do
				local q = o + d * (k / n)
				local s = math.max(surface(q.X, q.Z), surface(q.X + r * 0.7, q.Z), surface(q.X - r * 0.7, q.Z), surface(q.X, q.Z + r * 0.7), surface(q.X, q.Z - r * 0.7))
				if q.Y - r < s then
					return L * (k - 1) / n, Y
				end
			end
			return nil, nil
		end,
		ray = function(o, d)
			local s = surface(o.X, o.Z)
			if o.Y >= s and o.Y + d.Y <= s then
				return V3.new(o.X, s, o.Z), Y
			end
			return nil, nil
		end,
	}
	local hole = { cup = { c = { cupC.X, cupC.Y, cupC.Z }, half = half, top = 0 }, area = { { -50, -60 }, { 300, -60 }, { 300, 60 }, { -50, 60 } }, tee = { 0, 4.02, 0 }, par = 3 }
	local row = { ball = 8, holes = { hole } }
	local ball = GolfBall.new(V3.new(0, 4.02, 0), 4)
	local car = CF.fromMatrix(V3.new(-11, 1.85, 0), V3.new(0, 0, 1), Y, V3.new(-1, 0, 0))
	local kicked = GolfBall.touch(ball, car, V3.new(40, 0, 0), V3.new(3.7, 2.3, 7.7), 10)
	check("ball: a car closing in kicks it", kicked)
	check("ball: kicked at the car's speed x Factor + Base", math.abs(ball.vel.Magnitude - 70 * math.sqrt(1 + K.golf.Kick.Lift ^ 2)) < 0.5, tostring(ball.vel.Magnitude))
	check("ball: a second touch at once is no kick", not GolfBall.touch(ball, car, V3.new(40, 0, 0), V3.new(3.7, 2.3, 7.7), 10.1))
	local t = 0
	while not ball.rest and t < 30 do
		GolfBall.step(ball, 1 / 60, world)
		t += 1 / 60
	end
	local dist = ball.pos.X
	check("ball: it comes to rest", ball.rest, ("%.1f s"):format(t))
	check("ball: on the ground", math.abs(ball.pos.Y - 4) < 0.2 or math.abs(ball.pos.Y - 2.5) < 0.2, tostring(ball.pos.Y))
	note(("golf ball: kicked by a car at 40 studs/s it leaves at %.0f and rests %.0f studs on after %.1f s"):format(70, dist, t))
	-- rolled gently into the cup: holed after Holed.Rest s
	-- (this fake green has no tilted edge normals, so a ball can't tip over its rim: it is let go over the cup itself)
	GolfBall.place(ball, V3.new(97, 4.02, 0))
	ball.vel = V3.new(3, 0, 0)
	ball.rest = false
	local st, tt = nil, 0
	while tt < 10 and st == nil do
		GolfBall.step(ball, 1 / 60, world)
		st = GolfBall.judge(ball, row, hole, 1 / 60)
		tt += 1 / 60
	end
	check("ball: rolled into the cup it is holed", st == "holed", tostring(st) .. (" at (%.1f, %.1f)"):format(ball.pos.X, ball.pos.Y))
	-- out of the area
	GolfBall.place(ball, V3.new(280, 4.02, 0))
	ball.vel = V3.new(60, 0, 0)
	ball.rest = false
	st, tt = nil, 0
	while tt < 10 and st == nil do
		GolfBall.step(ball, 1 / 60, world)
		st = GolfBall.judge(ball, row, hole, 1 / 60)
		tt += 1 / 60
	end
	check("ball: out of the area is out", st == "out", tostring(st))
end

---------------------------------------------------------------------------------------------------------------------
-- 7. ICE LANES: three rolls by reports; the refusals; the pins' rule
---------------------------------------------------------------------------------------------------------------------
do
	local row = Activities.byId.BOWL_ICE
	local p = newRun(701)
	groundFn = function()
		return 0
	end
	local report = handlers.ActivityReport
	local function roll(lane, down, early)
		local L = row.lanes[lane]
		local sp, sl = v3(L.start.box.p) - Y * 2, flat(v3(L.start.box.l)).Unit
		local deck = v3(L.deck.box.p)
		drive(p, { sp - sl * 20, sp + sl * 5, deck }, 70)
		for _ = 1, 3 do
			step(p, deck, sl)
		end
		local decks = #eventsOf(p, "deck")
		if early then
			report(p, "pins", { roll = early, down = 10, t = clock })
		end
		for _ = 1, 50 do
			step(p, deck, sl)
		end
		report(p, "pins", { roll = #eventsOf(p, "pins") + 1, down = down, t = clock })
		return decks
	end
	arm(p, row)
	local decksSeen = roll(1, 7, 1)
	check("bowl: the car on the pin deck", decksSeen >= 1)
	check("bowl: pins reported too early are refused", #eventsOf(p, "pins") == 1 and eventsOf(p, "pins")[1].down == 7)
	report(p, "pins", { roll = 2, down = 11, t = clock })
	report(p, "pins", { roll = 2, down = 3.5, t = clock })
	check("bowl: impossible counts are refused", #eventsOf(p, "pins") == 1)
	roll(2, 10)
	roll(1, 4)
	local f = lastFinish(p)
	check("bowl: the game's result", f ~= nil and f.ok == true and f.pins == 21 and f.strikes == 1, f and ("%s pins %s"):format(tostring(f.why), tostring(f.pins)) or "no finish")
	if f and f.ok then
		note(("%-14s 7 + 10 + 4 = %d pins  +$%d"):format(row.id, f.pins, f.cash or 0))
	end
	-- the pins' rule
	local spot = V3.new(0, 0, 0)
	local h = row.pin.h
	local up = CF.new(spot + Y * (h / 2)) * CF.Angles(0, 0, math.pi / 2)
	check("pin: standing is up", not BowlPins.isDown(up, spot, h))
	check("pin: leaning 60 degrees is down", BowlPins.isDown(up * CF.Angles(0, math.rad(60), 0), spot, h))
	check("pin: slid 5 studs is down", BowlPins.isDown(up + V3.new(5, 0, 0), spot, h))
	check("pin: rocked 20 degrees is up", not BowlPins.isDown(up * CF.Angles(0, math.rad(20), 0), spot, h))
end

---------------------------------------------------------------------------------------------------------------------
-- 8. the holo road's windows
---------------------------------------------------------------------------------------------------------------------
do
	local s = {}
	for i = 0, 30 do
		table.insert(s, i * 10)
	end
	local w = Holo.windows(s, { 100 }, 110, 40)
	local n = 0
	for _ in w do
		n += 1
	end
	check("holo: the pieces from 40 behind to 110 ahead of a car", n == 16 and w[7] and w[22] and not w[6] and not w[23], tostring(n))
	local w2 = Holo.windows(s, { 0, 250 }, 110, 40)
	check("holo: two cars, two stretches", w2[1] and w2[12] and w2[22] and not w2[14])
end

---------------------------------------------------------------------------------------------------------------------
-- 9. pay: the shares, the repeat decay, the hour's cap, the first clear; the farming model
---------------------------------------------------------------------------------------------------------------------
local P = Activities.Pay
do
	local rec = AS.sanitize(nil)
	local row = Activities.byId.LABS_MAGROLL
	local good = { ok = true, time = (row.length / 95) }
	local c1, _, f1 = Rules.pay(row, good, rec, 0)
	check("pay: a sprint at par pays its Run", c1 == P.Run.sprint, tostring(c1))
	check("pay: the first clear's bonus once", f1 == P.First)
	local c2, _, f2 = Rules.pay(row, good, rec, 10)
	check("pay: again at once pays Decay of it", c2 == math.floor(P.Run.sprint * P.Decay / P.Round) * P.Round and f2 == 0, tostring(c2))
	local slow = Rules.pay(Activities.byId.TT_MUDLARK, { ok = true, time = 1e4 }, AS.sanitize(nil), 0)
	check("pay: the worst finished run still pays MinShare", slow == math.floor(P.Run.trial * P.MinShare / P.Round) * P.Round, tostring(slow))
	check("pay: a failed run pays nothing", Rules.pay(row, { ok = false }, rec, 20) == 0)
	-- the decay comes back: after 3 half lives the count is an eighth
	local rec2 = AS.sanitize(nil)
	for k = 1, 6 do
		Rules.pay(row, good, rec2, k)
	end
	local later = Rules.pay(row, good, rec2, 6 + 3 * P.HalfLife)
	check("pay: the decay wears off", later >= P.Run.sprint * 0.75, tostring(later))
end
-- the farming model: the best a player can do in an hour, before the multipliers (x CashBoost.multi on both sides)
do
	local function farm(ids, cadence)
		local rec = AS.sanitize(nil)
		local t, total, firsts = 0, 0, 0
		local k = 0
		while t < 3600 do
			k += 1
			local row = Activities.byId[ids[(k - 1) % #ids + 1]]
			local res
			if row.kind == "trial" then
				res = { ok = true, time = row.length / 95 }
			elseif row.kind == "orbs" then
				res = { ok = true, got = #row.orbs, time = 30 }
			elseif row.kind == "pad" then
				res = { ok = true, points = 100, hoop = true }
			elseif row.kind == "updraft" then
				res = { ok = true, rings = #row.rings, landed = true }
			elseif row.kind == "golf" then
				res = { ok = true, strokes = 3 }
			elseif row.kind == "bowl" then
				res = { ok = true, pins = 30 }
			end
			local c, _, f = Rules.pay(row, res, rec, t)
			total += c
			firsts += f
			t += cadence
		end
		return total, firsts
	end
	local cases = {
		{ "one sprint over and over (MAG ROLL every 15 s)", { "LABS_MAGROLL" }, 15 },
		{ "the four LABS machines in turn (one every 45 s)", { "LABS_MAGROLL", "LABS_ZEROG", "LABS_CANNON", "LABS_HOLO" }, 45 },
		{ "golf rounds back to back (one every 4 min)", { "GOLF_UPLAND" }, 240 },
		{ "one jump pad over and over (every 12 s)", { "PAD_MESA" }, 12 },
		{ "every place in turn (one every 90 s: travel)", (function()
			local t = {}
			for _, r in Activities.Places do
				table.insert(t, r.id)
			end
			return t
		end)(), 90 },
	}
	local normal = 4 * 1.5 * 3600 -- NORMAL's chase income at its start rate (Earn.PerSecond 4 x MoneyScale 1.5), $ an hour
	for _, c in cases do
		local total, firsts = farm(c[2], c[3])
		check("farming: " .. c[1] .. " stays under the hour's cap", total <= P.HourCap, tostring(total))
		note(("farming, %s: $%d an hour (+ $%d of first clears, once); NORMAL chase $%d an hour: %.0f %%"):format(c[1], total, firsts, normal, 100 * total / normal))
	end
end
-- the multipliers: x CashBoost.multi on the run's pay, the first clear flat
do
	local p = newRun(901)
	multi = 6
	local row = Activities.byId.PAD_MESA
	arm(p, row)
	local f = jump(p, row, 60, true)
	check("pay: the multipliers apply to the run, not the first clear", f ~= nil and f.cash == P.Run.pad * 6 + P.First, f and tostring(f.cash) or "no finish")
	multi = 1
end

---------------------------------------------------------------------------------------------------------------------
-- 10. the saved field: anything stored comes back bounded
---------------------------------------------------------------------------------------------------------------------
do
	local junk = { best = { ["x"] = 0 / 0, ok = 12, [string.rep("a", 50)] = 3 }, runs = { a = 5e11, b = -5, c = "x", d = 1e12 }, first = { a = true, b = 1 },
		farm = { a = { n = 1e9, t = 5 }, b = "x" }, hour = { t = 1, paid = 5e11 } }
	for i = 1, 100 do
		junk.best["id" .. i] = i
	end
	local s = AS.sanitize(junk)
	local nb = 0
	for _ in s.best do
		nb += 1
	end
	check("sanitize: NaN and long ids dropped, at most 64 ids", s.best.x == nil and s.best[string.rep("a", 50)] == nil and nb <= 64, tostring(nb))
	check("sanitize: counts clamped, past 1e12 dropped", s.runs.a == 1e7 and s.runs.b == 0 and s.runs.c == nil and s.runs.d == nil)
	check("sanitize: first marks are true only", s.first.a == true and s.first.b == nil)
	check("sanitize: repeat counts clamped", s.farm.a.n == 1000 and s.farm.b == nil)
	check("sanitize: the hour's sum clamped", s.hour.paid == 1e7)
	check("sanitize: nothing stored = an empty record", type(AS.sanitize(nil).best) == "table")
end

---------------------------------------------------------------------------------------------------------------------
-- 12. (contract G2b) UNARMED: every place driven as sections 2 .. 7 drive it, never armed: nothing starts, no event is
-- sent, no attribute is set, no notice told. All 25 rows; the sky climb from the road's foot at the Coast highway.
---------------------------------------------------------------------------------------------------------------------
local function quietFor(p, evBefore, noBefore)
	local ev = 0
	for i = evBefore + 1, #events do
		if events[i].p == p then
			ev += 1
		end
	end
	return ev == 0 and #notices == noBefore and AS:runOf(p) == nil and p:GetAttribute("Activity") == nil and p:GetAttribute("ActivityArm") == nil
		and p:GetAttribute("ActivityArmed") == nil and AS:armedFor(p) == nil, ev
end
do
	local n, rowsSeen = 0, 0
	for i, row in Activities.Places do
		rowsSeen += 1
		local p = newRun(1200 + i)
		local ev0, no0 = #events, #notices
		if row.kind == "trial" then
			local path = trialPath(row)
			if row.id == "TT_SKYCLIMB" then
				-- from the Coast highway's edge, under the arch contract G2 built, past the lay-by, through the gate, to the top
				table.insert(path, 1, V3.new(2020, 2.25, 2226))
				table.insert(path, 2, V3.new(2023.7, 2.25, 2294.6))
			end
			drive(p, path, 60, nil)
		elseif row.kind == "pad" then
			jump(p, row, 60, true)
		elseif row.kind == "updraft" then
			local fan = v3(row.fan.c)
			local landTop = row.land.box.p[2] - row.land.size[2] / 2 + 1
			local landC = v3(row.land.box.p)
			groundFn = function(q)
				return if flat(q - fan).Magnitude <= row.fan.r then fan.Y else landTop
			end
			local start = fan + Y * 1.85
			local path = { start - V3.new(60, 0, 0), start, V3.new(fan.X, row.top + 8, fan.Z) }
			for k = 2, #row.rings do
				table.insert(path, v3(row.rings[k].c))
			end
			table.insert(path, V3.new(landC.X, landTop + 1.85, landC.Z))
			drive(p, path, 40)
			for _ = 1, 20 do
				step(p, V3.new(landC.X, landTop + 1.85, landC.Z), V3.new(0, 0, -1))
			end
		elseif row.kind == "orbs" then
			local gp, gl = v3(row.gate.box.p) + Y * 1.85, flat(v3(row.gate.box.l)).Unit
			local path = { gp - gl * 30, gp + gl * 10 }
			for _, o in row.orbs do
				table.insert(path, v3(o))
			end
			drive(p, path, 30)
		elseif row.kind == "golf" then
			local tee = v3(row.holes[1].tee)
			for _ = 1, 20 do
				step(p, tee + V3.new(0, -2, 6), V3.new(0, 0, -1))
			end
			handlers.ActivityReport(p, "stroke", { hole = 1, at = tee, t = clock })
		elseif row.kind == "bowl" then
			for _, L in row.lanes do
				local sp, sl = v3(L.start.box.p) - Y * 2, flat(v3(L.start.box.l)).Unit
				drive(p, { sp - sl * 20, sp + sl * 5, v3(L.deck.box.p) }, 70)
			end
			handlers.ActivityReport(p, "pins", { roll = 1, down = 10, t = clock })
		end
		local ok, ev = quietFor(p, ev0, no0)
		check(row.id .. ": unarmed, nothing starts and nothing is sent", ok, ("%d events"):format(ev))
		if ok then
			n += 1
		end
	end
	note(("unarmed: %d of %d places driven through their gate / plate / fan / tee / line with nothing started, sent, set or told"):format(n, rowsSeen))
	check("every row has a START pad", (function()
		for _, row in Activities.Places do
			if type(row.pad) ~= "table" or #row.pad.p ~= 3 then
				return false
			end
		end
		return true
	end)())
end

---------------------------------------------------------------------------------------------------------------------
-- 13. (contract G2b) the arming rules
---------------------------------------------------------------------------------------------------------------------
do
	local A = Activities.Arm
	local row = Activities.byId.TT_MUDLARK
	local path = trialPath(row)
	local pad = v3(row.pad.p) + Y * 1.8
	local away = pad + V3.new(60, 0, 0)
	-- crossing the pad at speed is not a stop; a short stop is not enough
	local p = newRun(1301)
	drive(p, { pad - V3.new(30, 0, 0), pad + V3.new(30, 0, 0) }, 30)
	check("arm: driving across the pad arms nothing", AS:armedFor(p) == nil and p:GetAttribute("ActivityArm") == nil)
	for _ = 1, 8 do
		step(p, pad, V3.new(0, 0, -1))
	end
	check("arm: half a second on the pad is not armed yet, the ring is turning", AS:armedFor(p) == nil and p:GetAttribute("ActivityArm") == row.id
		and type(p:GetAttribute("ActivityArmT0")) == "number")
	for _ = 1, 10 do
		step(p, pad, V3.new(0, 0, -1))
	end
	check("arm: Dwell s stopped on the pad = armed for that place", AS:armedFor(p) == row.id and p:GetAttribute("ActivityArmed") == row.id
		and p:GetAttribute("ActivityArm") == nil and p:GetAttribute("ActivityArmedUntil") == 0)
	-- staying on the pad keeps it; it does not act twice in one visit
	for _ = 1, 15 * 30 do
		step(p, pad, V3.new(0, 0, -1))
	end
	check("arm: armed holds while the car stays on the pad (30 s), the pad acts once a visit", AS:armedFor(p) == row.id)
	-- leaving starts the clock; Time s later it is gone
	step(p, away, V3.new(1, 0, 0))
	local untilT = p:GetAttribute("ActivityArmedUntil")
	check("arm: leaving the pad starts Arm.Time", type(untilT) == "number" and math.abs(untilT - (clock + A.Time)) < 0.2, tostring(untilT))
	for _ = 1, 15 * (A.Time - 1) do
		step(p, away, V3.new(1, 0, 0))
	end
	check("arm: still armed a second before it lapses", AS:armedFor(p) == row.id)
	for _ = 1, 15 * 2 do
		step(p, away, V3.new(1, 0, 0))
	end
	check("arm: it times out", AS:armedFor(p) == nil and p:GetAttribute("ActivityArmed") == nil and p:GetAttribute("ActivityArmedUntil") == nil)
	local ev0 = #events
	drive(p, { path[1], path[2], path[3] }, 60)
	check("arm: after the time-out the gate does nothing", #events == ev0 and AS:runOf(p) == nil)

	-- stopping on the pad again drops the arming
	local p2 = newRun(1302)
	arm(p2, row)
	step(p2, away, V3.new(1, 0, 0))
	check("arm: back on the pad, stopped: armed no more", (function()
		for _ = 1, 18 do
			step(p2, pad, V3.new(0, 0, -1))
		end
		return AS:armedFor(p2) == nil and p2:GetAttribute("ActivityArmed") == nil
	end)())
	for _ = 1, 30 do
		step(p2, pad, V3.new(0, 0, -1))
	end
	check("arm: and it does not arm again in the same visit", AS:armedFor(p2) == nil)

	-- in a run: stopping on the pad ends it without a word
	local p3 = newRun(1303)
	arm(p3, row)
	drive(p3, { path[1], path[2], path[3] }, 60)
	check("arm: the armed car's run starts at the gate, the arming used up", AS:runOf(p3) ~= nil and AS:armedFor(p3) == nil and p3:GetAttribute("ActivityArmed") == nil)
	for _ = 1, 18 do
		step(p3, pad, V3.new(0, 0, -1))
	end
	local f3 = lastFinish(p3)
	check("arm: a racer who leaves the track for the pad is off the route first (as before)", AS:runOf(p3) == nil and f3 ~= nil and f3.ok == false and f3.why == "off",
		f3 and tostring(f3.why) or "no finish")
	local golf = Activities.byId.GOLF_UPLAND
	local p3b = newRun(1305)
	arm(p3b, golf)
	local tee = v3(golf.holes[1].tee) + V3.new(0, -2, 6)
	step(p3b, tee, V3.new(0, 0, -1))
	step(p3b, tee, V3.new(0, 0, -1))
	check("arm: the armed car's round starts on the tee", AS:runOf(p3b) ~= nil)
	local gpad = v3(golf.pad.p) + Y * 1.8
	for _ = 1, 18 do
		step(p3b, gpad, V3.new(0, 0, -1))
	end
	local f3b = lastFinish(p3b)
	check("arm: stopped on the pad in a run = the run ends without a word", AS:runOf(p3b) == nil and f3b ~= nil and f3b.ok == false and f3b.why == "quit" and f3b.quiet == true
		and AS:armedFor(p3b) == nil, f3b and tostring(f3b.why) or "no finish")

	-- armed for one place, then another's pad: the newer place
	local other = Activities.byId.PAD_MESA
	local p4 = newRun(1304)
	arm(p4, row)
	check("arm: another place's pad takes the arming over", arm(p4, other) and AS:armedFor(p4) == other.id)
	drive(p4, { path[1], path[2], path[3] }, 60)
	check("arm: armed for another place, this gate does nothing", AS:runOf(p4) == nil and #eventsOf(p4, "start") == 0)

	-- refused: a chase, a race, the tutorial, an arrest (a notice each), a story quest and a dive (silent, no ring)
	for k, c in { { "Heat", 2, "chase" }, { "TutorialActive", true, "tutorial" }, { "Cuffed", true, "arrest" }, { "MissionId", "getaway", nil }, { "Skydive", true, nil } } do
		local q = newRun(1310 + k)
		q:SetAttribute(c[1], c[2])
		notices = {}
		local got = arm(q, row)
		check(("arm: refused while %s"):format(c[1]), not got and AS:armedFor(q) == nil and q:GetAttribute("ActivityArm") == nil and notices[1] == c[3]
			and #notices == (if c[3] then 1 else 0), tostring(notices[1]))
		drive(q, { path[1], path[2], path[3] }, 60)
		check(("arm: and no run starts while %s"):format(c[1]), AS:runOf(q) == nil and #eventsOf(q, "start") == 0)
	end
	-- armed, then a chase begins: the arming is lost without a word
	local p5 = newRun(1320)
	arm(p5, row)
	step(p5, away, V3.new(1, 0, 0))
	p5:SetAttribute("Heat", 1)
	notices = {}
	step(p5, away, V3.new(1, 0, 0))
	check("arm: a chase beginning takes the arming away, silently", AS:armedFor(p5) == nil and #notices == 0)
	-- out of the car: gone
	local p6 = newRun(1321)
	arm(p6, row)
	clock += 1 / 15
	AS.step(p6, nil, clock)
	check("arm: out of the car = not armed", AS:armedFor(p6) == nil and p6:GetAttribute("ActivityArmed") == nil)

	-- THE CHAINED LAP: a finished lap chains the next; driving away before its first checkpoint ends it without a word
	local p7 = newRun(1330)
	arm(p7, row)
	drive(p7, path, 60, nil)
	local starts = eventsOf(p7, "start")
	check("chain: the next lap is under way as the lap ends", #starts == 2 and starts[2].chained == true and AS:runOf(p7) ~= nil, tostring(#starts))
	local nf = #eventsOf(p7, "finish")
	local last = path[#path]
	for _ = 1, 20 do
		step(p7, last + V3.new(900, 0, 0), V3.new(1, 0, 0))
	end
	local f7 = lastFinish(p7)
	check("chain: driving away before its first checkpoint ends it without a word", AS:runOf(p7) == nil and #eventsOf(p7, "finish") == nf + 1 and f7.ok == false and f7.quiet == true,
		tostring(f7 and f7.why))
	-- ... but a second lap taken up (its first checkpoint passed) that then leaves the track gets its OFF ROUTE as a first lap does
	local p8 = newRun(1331)
	arm(p8, row)
	drive(p8, path, 60, nil)
	local cp0 = #eventsOf(p8, "cp")
	local seg = {}
	for i = 2, #path do
		table.insert(seg, path[i])
	end
	-- (on round the track until a checkpoint of the second lap counts)
	local i2 = 1
	while #eventsOf(p8, "cp") == cp0 and i2 < #seg do
		drive(p8, { seg[i2], seg[i2 + 1] }, 60, nil)
		i2 += 1
	end
	check("chain: the second lap's first checkpoint counts", #eventsOf(p8, "cp") == cp0 + 1)
	for _ = 1, 20 do
		step(p8, seg[i2] + V3.new(900, 0, 0), V3.new(1, 0, 0))
	end
	local f8 = lastFinish(p8)
	check("chain: a lap taken up and then left says so", f8 ~= nil and f8.ok == false and f8.why == "off" and f8.quiet == nil, tostring(f8 and f8.why))
	-- a first (armed) run left: its card as before
	local p9 = newRun(1332)
	arm(p9, row)
	drive(p9, { path[1], path[2], path[3] }, 60)
	for _ = 1, 20 do
		step(p9, path[3] + V3.new(900, 0, 0), V3.new(1, 0, 0))
	end
	local f9 = lastFinish(p9)
	check("a first run left by its route: OFF ROUTE as before", f9 ~= nil and f9.why == "off" and f9.quiet == nil)

	-- THE BOOST RINGS: any driver's pass refills BOOST and FLY (once per ring every 2 s), sends nothing, pays nothing
	local up = Activities.byId.UP_WINDFALL
	local p10 = newRun(1340)
	local r2 = up.rings[2]
	local c, l = v3(r2.c), v3(r2.l)
	refills = {}
	cashLog = {}
	local ev0b = #events
	drive(p10, { c - l * 40, c + l * 40 }, 120)
	check("ring: an unarmed car through a glide ring is refilled", #refills == 1 and refills[1] == p10, tostring(#refills))
	drive(p10, { c + l * 40, c - l * 40 }, 120)
	check("ring: again within 2 s: not twice", #refills == 1)
	for _ = 1, 40 do
		step(p10, c - l * 40, l)
	end
	drive(p10, { c - l * 40, c + l * 40 }, 120)
	check("ring: again later: refilled", #refills == 2)
	check("ring: no cash and no event for it", #cashLog == 0 and #events == ev0b)
	local toss = Activities.byId.PAD_RINGTOSS
	local hc, hl = v3(toss.hoop.c), v3(toss.hoop.l)
	drive(p10, { hc - hl * 30, hc + hl * 30 }, 90)
	check("ring: RING TOSS's ring refills too", #refills == 3)

	-- THE UPDRAFT JUDGE'S REFUSALS (the honest flights are in section 14, through the real client force)
	local fan = v3(up.fan.c)
	local landTop = up.land.box.p[2] - up.land.size[2] / 2 + 1
	local landC = v3(up.land.box.p)
	local start = fan + Y * 1.85
	-- (a) on the fan, then away over the ground to the landing deck, through no column: nothing
	local q1 = newRun(1350)
	arm(q1, up)
	groundFn = function()
		return fan.Y
	end
	drive(q1, { start - V3.new(40, 0, 0), start, V3.new(landC.X, fan.Y + 1.85, landC.Z) }, 100)
	for _ = 1, 60 do
		step(q1, V3.new(landC.X, fan.Y + 1.85, landC.Z), V3.new(0, 0, -1))
		if lastFinish(q1) then
			break
		end
	end
	local g1 = lastFinish(q1)
	check("updraft: driven from the fan to the deck on the ground (no column) is no result", g1 ~= nil and g1.ok == false and (g1.cash or 0) == 0, g1 and tostring(g1.why) or "no finish")
	-- (b) through the glide rings and onto the deck without the top ring (a flying car that skips the column): nothing counts
	local q2 = newRun(1351)
	arm(q2, up)
	groundFn = function(q)
		if flat(q - fan).Magnitude <= up.fan.r then
			return fan.Y
		end
		if Rules.inBox(up.land.box, { up.land.size[1], 1000, up.land.size[3] }, q) then
			return landTop
		end
		return -1000
	end
	local path2 = { start, start + flat(v3(up.rings[2].c) - fan).Unit * 40 + Y * 30 }
	for k = 2, #up.rings do
		table.insert(path2, v3(up.rings[k].c))
	end
	table.insert(path2, V3.new(landC.X, landTop + 1.85, landC.Z))
	step(q2, start, V3.new(0, 0, -1))
	drive(q2, path2, 80)
	for _ = 1, 15 * 80 do
		step(q2, V3.new(landC.X, landTop + 1.85, landC.Z), V3.new(0, 0, -1))
		if lastFinish(q2) then
			break
		end
	end
	local g2 = lastFinish(q2)
	check("updraft: the rings and the deck without the column count nothing", #eventsOf(q2, "ring") == 0 and g2 ~= nil and g2.ok == false and (g2.cash or 0) == 0,
		g2 and tostring(g2.why) or "no finish")
	-- (c) up through the top ring sooner than any throw: refused
	local q3 = newRun(1352)
	arm(q3, up)
	step(q3, start, V3.new(0, 0, -1))
	step(q3, V3.new(fan.X, up.rings[1].c[2] + 4, fan.Z), Y, nil, 0.2)
	local g3 = lastFinish(q3)
	check("updraft: at the top ring 0.2 s after the fan is refused", g3 ~= nil and g3.ok == false and g3.why == "quick", g3 and tostring(g3.why) or "no finish")
	-- (d) the column flown, down off the deck: a result, the least pay; down through the top ring first counts no column
	local q4 = newRun(1353)
	arm(q4, up)
	groundFn = function(q)
		return if flat(q - fan).Magnitude <= up.fan.r then fan.Y else fan.Y - 1
	end
	step(q4, start, V3.new(0, 0, -1))
	local off = flat(v3(up.rings[2].c) - fan).Unit
	local right = off:Cross(Y)
	drive(q4, { start, V3.new(fan.X, up.top + 2, fan.Z), fan + right * 300 + Y * 0.85 }, 60)
	for _ = 1, 60 do
		step(q4, fan + right * 300 + Y * 0.85, V3.new(0, 0, -1))
		if lastFinish(q4) then
			break
		end
	end
	local g4 = lastFinish(q4)
	local least = math.floor(Activities.Pay.Run.updraft * Activities.Pay.MinShare / Activities.Pay.Round) * Activities.Pay.Round
	check("updraft: the column flown and down off the deck pays the least share", g4 ~= nil and g4.ok == true and g4.landed == false and g4.cash == least + Activities.Pay.First,
		g4 and ("%s cash %s"):format(tostring(g4.why), tostring(g4.cash)) or "no finish")
	note(("updraft pay (a proposal): landed on the deck $%d, the column flown but down elsewhere $%d (was by rings passed + landing, sixths of $%d)"):format(
		Activities.Pay.Run.updraft, least, Activities.Pay.Run.updraft))
	-- RING TOSS: the ring is no share of the pay
	local res = { ok = true, hoop = false }
	local _, shareNo = Rules.payBase(toss, res)
	local _, shareYes = Rules.payBase(toss, { ok = true, hoop = true })
	check("RING TOSS: with or without its ring a landing pays all of pad", shareNo == 1 and shareYes == 1)
end

---------------------------------------------------------------------------------------------------------------------
-- 14. (contract G2b) THE REAL RaceFeatureController. Today's (pre) and the staged module are each loaded here with the
-- real Race/FeatureConfig, DriveConfig and AChassis/Tune, a fake car (a point: its chassis' position and velocity, mass
-- 1,700, the car's gravity 90, TopSpeed 120), the zones as parts made from the design's own records (tools/g2_data/
-- parts.json = what the builder lays; pre/G2b/tools/g2_data/parts.json = what contract G2 built), and a clock we turn. One
-- frame: the module's own step (_test.step), its force (debug.force) on the car, gravity, the ground.
---------------------------------------------------------------------------------------------------------------------
local serde = require("@lune/serde")
local G_CAR, MASS = 90, 1700
local function loadFeature(file: string, zoneRecs: { any })
	local sim = { t = 100 }
	local tagged = { RaceHoop = {}, RaceBoost = {}, RaceFloat = {}, RaceLaunch = {} }
	local holder = { __inst = true, GetChildren = function()
		return {}
	end }
	local made = {}
	local function inst(class: string)
		local o = { ClassName = class, __inst = true }
		table.insert(made, o)
		function o:IsA(c)
			return c == class
		end
		function o:Destroy()
			self.Parent = nil
		end
		function o:FindFirstChild()
			return nil
		end
		function o:GetChildren()
			return {}
		end
		return o
	end
	for _, rec in zoneRecs do
		local x, y = v3(rec.x), v3(rec.y)
		local part = { __inst = true, Parent = holder, CFrame = CF.fromMatrix(v3(rec.p), x, y, x:Cross(y)), Size = v3(rec.s), Position = v3(rec.p), Name = rec.n,
			attrs = rec.at or {} }
		function part:GetAttribute(k)
			local val = self.attrs[k]
			return if type(val) == "table" then v3(val) else val
		end
		function part:IsA(c)
			return c == "BasePart" or c == "Part"
		end
		for _, tag in rec.tags or {} do
			if tagged[tag] then
				table.insert(tagged[tag], part)
			end
		end
	end
	local services = {
		CollectionService = { GetTagged = function(_, tag)
			return tagged[tag] or {}
		end, GetInstanceAddedSignal = function()
			return signal()
		end, GetInstanceRemovedSignal = function()
			return signal()
		end },
		Players = { LocalPlayer = { GetAttribute = function()
			return nil
		end, FindFirstChildOfClass = function()
			return nil
		end } },
		RunService = { IsRunning = function()
			return false
		end },
		SoundService = { FindFirstChild = function()
			return nil
		end },
	}
	local gameF = {}
	function gameF:GetService(name)
		if name == "ReplicatedStorage" then
			return node(name)
		end
		return services[name] or {}
	end
	local empty = { new = function()
		return {}
	end }
	local env = setmetatable({
		script = node("StarterPlayer.StarterPlayerScripts.Controllers.RaceFeatureController"),
		game = gameF,
		workspace = { Gravity = 196.2 },
		Enum = Enum,
		Vector3 = Vector3,
		CFrame = CFrame,
		Color3 = roblox.Color3,
		Vector2 = empty,
		UDim2 = empty,
		UDim = empty,
		NumberSequence = empty,
		NumberSequenceKeypoint = empty,
		ColorSequence = empty,
		Instance = { new = inst },
		Random = { new = function()
			return { NextNumber = function(_, a, b)
				return (a + b) / 2
			end }
		end },
		os = { clock = function()
			return sim.t
		end },
		typeof = function(val)
			if type(val) == "table" and val.__inst then
				return "Instance"
			end
			return typeof(val)
		end,
		task = task,
		warn = function(...)
			table.insert(warns, table.concat({ ... }, " "))
		end,
		require = function(m)
			return req(m)
		end,
	}, { __index = _G })
	local M = luau.load(string.gsub(fs.readFile(file), "\r", ""), { debugName = file, environment = env })()
	-- the car
	local ch = { __inst = true, Parent = holder, Anchored = false, Position = V3.new(0, 0, 0), AssemblyLinearVelocity = V3.new(0, 0, 0), CFrame = CF.new(),
		Size = V3.new(7.4, 1, 15.4), AssemblyMass = MASS }
	local att = inst("Attachment")
	local weight = { __inst = true }
	function weight:IsA(c)
		return c == "BasePart"
	end
	function weight:FindFirstChild(nm)
		return if nm == "ArcadeAttach" then att else nil
	end
	local model = { __inst = true, PrimaryPart = ch, attrs = { TopSpeed = 120 } }
	function model:IsA(c)
		return c == "Model"
	end
	function model:FindFirstChild(nm)
		return if nm == "#Weight" then weight else nil
	end
	function model:GetAttribute(k)
		return self.attrs[k]
	end
	-- (AChassis/Arcade's state as DriveController.sim() gives it: its mass and gravity, the air tilt's heading)
	local arcade = { mass = MASS, g = G_CAR, tilt = { yaw = 0, pitch = 0, roll = 0 } }
	M._test.setDrive({ getCar = function()
		return model
	end, sim = function()
		return { arcade = arcade }
	end })
	M._test.watch()
	local F = {}
	-- one frame at (pos, vel): the module's force on the car as an acceleration
	function F.frame(pos, vel, dt)
		sim.t += dt
		ch.Position, ch.AssemblyLinearVelocity, ch.CFrame = pos, vel, CF.new(pos)
		M._test.step(dt)
		local f = M.debug.force
		return V3.new(f.X / MASS, f.Y / MASS, f.Z / MASS)
	end
	F.M = M
	F.arcade = arcade
	F.force = function()
		for _, o in made do
			if o.ClassName == "VectorForce" then
				return o
			end
		end
		return nil
	end
	F.zones = #tagged.RaceFloat + #tagged.RaceHoop + #tagged.RaceLaunch + #tagged.RaceBoost
	return F
end

local function placesOf(path: string)
	local out = {}
	for _, pl in serde.decode("json", fs.readFile(path)).places do
		out[pl.id] = pl
	end
	return out
end
local function zonesOf(pl): { any }
	local list = {}
	for _, r in pl.parts do
		if r.tags then
			table.insert(list, r)
		end
	end
	for _, rg in pl.rings or {} do
		for _, r in rg.parts do
			if r.tags then
				table.insert(list, r)
			end
		end
	end
	return list
end
local NOW = placesOf(WORK .. "tools/g2_data/parts.json")
local BUILT = placesOf(WORK .. "pre/G2b/tools/g2_data/parts.json")
local RFC_NEW = WORK .. "fixes/stage_v5/src/Client/Controllers/RaceFeatureController.lua" -- (V5 job D: the staged file)
local RFC_OLD = WORK .. "fixes/stage_v5/pre/src/Client/Controllers/RaceFeatureController.lua" -- (V5 job D: today's = src)
check("pre = today's src: RaceFeatureController", fs.readFile(RFC_OLD) == fs.readFile(SRC .. "Client/Controllers/RaceFeatureController.lua"))

-- one updraft flown: the car drives in along the lane at vIn (from 40 before the fan's middle; 0 = it stands on the
-- grille), the module's force on it every frame; server = a player to sample into ActivityService at 15 Hz (armed first)
local function flyUpdraft(file: string, pl: any, row: any, vIn: number, opt: any?)
	local o = opt or {}
	local F = loadFeature(file, zonesOf(pl))
	local fan = v3(row.fan.c)
	local lane = flat(v3(row.start.l)).Unit
	local landTop = row.land.box.p[2] - row.land.size[2] / 2 + 1
	local function ground(q)
		if flat(q - fan).Magnitude <= row.fan.r + 12 then
			return fan.Y
		end
		if Rules.inBox(row.land.box, { row.land.size[1], 1000, row.land.size[3] }, q) then
			return landTop
		end
		return fan.Y - 1
	end
	groundFn = ground
	local pos = fan + Y * 1.85 - lane * (if vIn > 0 then 40 else 0)
	local vel = lane * vIn
	F.arcade.tilt.yaw = math.atan2(-lane.X, -lane.Z) -- (the nose along the lane, as it drove in)
	local dt = o.dt or 1 / 60
	local res = { top = nil, maxY = 0, maxDv = 0, rings = {}, land = nil, frames = 0, rec = {} }
	local p = o.player
	local tIn = nil
	local t = 0
	local sampleEvery = math.max(1, math.floor((1 / 15) / dt + 0.5))
	local boostLeft = 3
	local colBox = nil
	for _, r in pl.parts do
		if r.n == "UpdraftColumn" then
			colBox = r
		end
	end
	local colCf = CF.fromMatrix(v3(colBox.p), v3(colBox.x), v3(colBox.y), v3(colBox.x):Cross(v3(colBox.y)))
	local topRing = row.rings[1]
	while t < 40 do
		local lp = colCf:PointToObjectSpace(pos)
		if not tIn and math.abs(lp.X) <= colBox.s[1] / 2 and math.abs(lp.Y) <= colBox.s[2] / 2 and math.abs(lp.Z) <= colBox.s[3] / 2 then
			tIn = t
		end
		local acc = F.frame(pos, vel, dt)
		if o.record then
			table.insert(res.rec, { pos = pos, vel = vel, acc = acc, dt = dt })
		end
		local a = acc - Y * G_CAR
		local nose = V3.new(-math.sin(F.arcade.tilt.yaw), 0, -math.cos(F.arcade.tilt.yaw))
		if o.boost and boostLeft > 0 and pos.Y - ground(pos) > 4.85 and vel:Dot(nose) < 162 then
			a += nose * 70 -- (BOOST held: Arcade's thrust along the nose, to 1.35 x the top speed)
			boostLeft -= dt
		end
		local v2 = vel + a * dt
		res.maxDv = math.max(res.maxDv, (v2 - vel).Magnitude)
		local p2 = pos + v2 * dt
		local gy = ground(p2)
		if p2.Y - 1.85 <= gy then
			if v2.Y < -1 and flat(p2 - fan).Magnitude > row.fan.r + 12 then
				res.land = { pos = p2, along = flat(v2).Magnitude, down = -v2.Y, t = t, onDeck = Rules.inBox(row.land.box, { row.land.size[1], 1000, row.land.size[3] }, p2) }
				-- (down: on its wheels, braking)
				p2 = V3.new(p2.X, gy + 1.85, p2.Z)
				v2 = flat(v2)
				local stopAt = t
				for _ = 1, 15 * 8 do
					local sp = v2.Magnitude
					v2 = if sp > 65 / 15 then v2 * ((sp - 65 / 15) / sp) else V3.new(0, 0, 0)
					p2 += v2 / 15
					if p then
						step(p, V3.new(p2.X, ground(p2) + 1.85, p2.Z), if sp > 1 then v2 else lane, nil, 1 / 15)
						if lastFinish(p) then
							break
						end
					end
					stopAt += 1 / 15
				end
				break
			end
			p2 = V3.new(p2.X, gy + 1.85, p2.Z)
			v2 = V3.new(v2.X, math.max(v2.Y, 0), v2.Z)
		end
		-- the rings: the top one going up, the glide rings along
		if not res.top and Rules.ringCross(topRing, pos, p2, 0) and p2.Y > pos.Y then
			res.top = { t = t - (tIn or 0), up = v2.Y, off = flat(p2 - v3(topRing.c)).Magnitude }
		end
		for i = 2, #row.rings do
			if not res.rings[i] then
				local ring = row.rings[i]
				local c, l = v3(ring.c), v3(ring.l)
				local da, db = (pos - c):Dot(l), (p2 - c):Dot(l)
				if (da > 0) ~= (db > 0) then
					local q = pos:Lerp(p2, da / (da - db))
					res.rings[i] = { off = (q - c).Magnitude, speed = flat(v2).Magnitude }
				end
			end
		end
		pos, vel = p2, v2
		res.maxY = math.max(res.maxY, pos.Y - fan.Y)
		t += dt
		res.frames += 1
		if p and res.frames % sampleEvery == 0 then
			step(p, pos, if flat(vel).Magnitude > 1 then vel else lane, nil, dt * sampleEvery)
		end
	end
	res.inColumn = F.M.debug.columnHits
	res.F = F
	res.nose = V3.new(-math.sin(F.arcade.tilt.yaw), 0, -math.cos(F.arcade.tilt.yaw))
	return res
end

local riseNew, riseOld = {}, {}
for i, row in Activities.Places do
	if row.kind ~= "updraft" then
		continue
	end
	local id = row.id
	-- AFTER: the staged module on the place as the patch leaves it; a stop on the grille, then driven in
	local p = newRun(1400 + i)
	check(id .. ": armed", arm(p, row))
	local r = flyUpdraft(RFC_NEW, NOW[id], row, 0, { player = p, record = true })
	local f = lastFinish(p)
	check(id .. ": thrown to the top ring in about 1.5 s (was 4.3)", r.top ~= nil and r.top.t >= 1.0 and r.top.t <= 1.7, r.top and ("%.2f s"):format(r.top.t) or "never")
	check(id .. ": through the ring slowly enough to steer out (under 45 studs/s up)", r.top ~= nil and r.top.up > 5 and r.top.up < 45, r.top and ("%.0f"):format(r.top.up) or "")
	local rest = row.column.rest - row.fan.c[2]
	check(id .. ": it tops out at the rest height (never 2 over it), over the gold ring", r.maxY <= rest + 2 and r.maxY >= row.rings[1].c[2] - row.fan.c[2] + 2,
		("%.1f up, rest %.1f"):format(r.maxY, rest))
	check(id .. ": no frame changes the car's speed by Arcade's crash threshold (22 studs/s)", r.maxDv <= 21.01, ("%.1f"):format(r.maxDv))
	-- upright: the one force acts at the car's centre of mass (it turns nothing); the nose ends along the glide
	local vf = r.F.force()
	local glideDir = flat(v3(row.rings[2].l)).Unit
	check(id .. ": the force is at the centre of mass, in the world's frame (no torque: the lift turns nothing)", vf ~= nil and vf.ApplyAtCenterOfMass == true
		and vf.RelativeTo == "ActuatorRelativeTo.World")
	check(id .. ": the car leaves the top nose first along the glide", r.nose:Dot(glideDir) > 0.99, ("%.2f"):format(r.nose:Dot(glideDir)))
	local allRings, worst = true, 0
	for k = 2, #row.rings do
		local g = r.rings[k]
		if not g or g.off > 13 then
			allRings = false
		end
		worst = math.max(worst, g and g.off or 99)
	end
	check(id .. ": every glide ring passed within 13 of its middle with no BOOST held", allRings, ("worst %.1f"):format(worst))
	check(id .. ": it comes down on the landing deck, under Arcade's wreck speed", r.land ~= nil and r.land.onDeck and r.land.down < 60, r.land and ("%.0f down"):format(r.land.down) or "never")
	check(id .. ": the judge: the column, 5 rings, landed, all of the pay", f ~= nil and f.ok == true and f.landed == true and f.rings == #row.rings
		and f.cash == Activities.Pay.Run.updraft + Activities.Pay.First, f and ("%s rings %s landed %s cash %s"):format(tostring(f.why), tostring(f.rings), tostring(f.landed), tostring(f.cash)) or "no finish")
	riseNew[id] = r.top and r.top.t or 0
	note(("%-14s AFTER  from a stop: the top ring after %.2f s at %.0f studs/s up, resting %.1f up; glide rings at most %.1f off their middle; down on the deck at %.0f along / %.0f down after %.1f s; most change of speed in a frame %.1f")
		:format(id, r.top and r.top.t or 0, r.top and r.top.up or 0, r.maxY, worst, r.land and r.land.along or 0, r.land and r.land.down or 0, r.land and r.land.t or 0, r.maxDv))
	-- driven in (20 .. 100 studs/s): the same throw, every ring, the deck, an honest car never refused
	for _, vIn in { 20, 60, 100 } do
		local q = newRun(1400 + i * 10 + vIn)
		arm(q, row)
		local r2 = flyUpdraft(RFC_NEW, NOW[id], row, vIn, { player = q })
		local f2 = lastFinish(q)
		local ringsOk = true
		for k = 2, #row.rings do
			if not r2.rings[k] or r2.rings[k].off > 14 then
				ringsOk = false
			end
		end
		check(("%s driven in at %d: the throw, every ring, the deck, paid"):format(id, vIn), r2.top ~= nil and r2.top.t <= 1.8 and ringsOk and f2 ~= nil and f2.ok == true and f2.landed == true,
			("top %s rings %s finish %s"):format(r2.top and ("%.2f"):format(r2.top.t) or "never", tostring(ringsOk), f2 and tostring(f2.why or f2.landed) or "none"))
	end
	-- 30 fps and 20 fps: the throw still gets there and still never jolts
	for _, fps in { 30, 20 } do
		local r3 = flyUpdraft(RFC_NEW, NOW[id], row, 0, { dt = 1 / fps })
		check(("%s at %d fps: the top ring in under 2 s, no frame over 21 studs/s"):format(id, fps), r3.top ~= nil and r3.top.t <= 2.0 and r3.maxDv <= 21.01 and r3.land ~= nil and r3.land.down < 60,
			("%s, %.1f"):format(r3.top and ("%.2f s"):format(r3.top.t) or "never", r3.maxDv))
	end
	-- flat out across the fan (150, 200 studs/s) and BOOST held all the way: never a wreck (down under 60 studs/s)
	for _, c in { { 150, false }, { 200, false }, { 40, true } } do
		local r4 = flyUpdraft(RFC_NEW, NOW[id], row, c[1], { boost = c[2] })
		check(("%s at %d%s: it comes down softly (under 60 studs/s)"):format(id, c[1], if c[2] then " holding BOOST" else ""), r4.land ~= nil and r4.land.down < 60 and r4.maxY < rest + 25,
			r4.land and ("%.0f down, %.0f up"):format(r4.land.down, r4.maxY) or "never down")
	end
	-- BEFORE: today's module on the place as contract G2 built it
	local rb = flyUpdraft(RFC_OLD, BUILT[id], row, 0, { record = true })
	riseOld[id] = rb.top and rb.top.t or 0
	check(id .. ": before, the same ring took over 3.5 s", rb.top ~= nil and rb.top.t > 3.5, rb.top and ("%.2f"):format(rb.top.t) or "never")
	note(("%-14s BEFORE (today's module, the zones as built): the top ring after %.2f s at %.0f studs/s up"):format(id, rb.top and rb.top.t or 0, rb.top and rb.top.up or 0))
	-- THE OLD ZONES THROUGH THE STAGED MODULE: the recorded flight replayed, the same force frame for frame
	local Fn = loadFeature(RFC_NEW, zonesOf(BUILT[id]))
	local same, n = true, 0
	for _, fr in rb.rec do
		local a = Fn.frame(fr.pos, fr.vel, fr.dt)
		n += 1
		if a.X ~= fr.acc.X or a.Y ~= fr.acc.Y or a.Z ~= fr.acc.Z then
			same = false
			break
		end
	end
	check(id .. ": as built (no new attribute), the staged module gives today's force on every frame", same and n == #rb.rec and Fn.M.debug.columnHits == 0, ("%d of %d frames"):format(n, #rb.rec))
end

-- THE RACES' ZONES: a recorded path through FLOAT zones as the tracks lay them (Lift 30 and 0: Race/Tracks), a hoop with
-- no attribute, a boost pad and contract G2's own LAUNCH, ZERO-G, cushion and holo-net zones as built: today's module flies
-- it (the record), the staged one is given the same frames: the same force, frame for frame, at 60 and at 20 fps
do
	local function zrec(name, tag, p, size, at, look)
		local l = look or V3.new(0, 0, -1)
		local right = l:Cross(Y).Unit
		local up = right:Cross(l)
		return { n = name, p = { p.X, p.Y, p.Z }, x = { right.X, right.Y, right.Z }, y = { up.X, up.Y, up.Z }, s = size, tags = { tag }, at = at }
	end
	local race = {
		zrec("BoostPad", "RaceBoost", V3.new(0, 18, -60), { 12, 1, 26 }, {}),
		zrec("HoopZone", "RaceHoop", V3.new(0, 24, -140), { 34, 34, 2 }, { Radius = 15 }),
		zrec("FloatZone", "RaceFloat", V3.new(0, 45, -330), { 60, 64, 260 }, { Lift = 30 }),
		zrec("FloatZone", "RaceFloat", V3.new(0, 45, -640), { 60, 64, 180 }, { Lift = 0 }),
		zrec("HoopZone", "RaceHoop", V3.new(0, 40, -420), { 34, 34, 2 }, { Radius = 15 }),
	}
	local total, scenes = 0, 0
	local function replay(zones, start, vel0, frames, dt, groundY)
		local Fo = loadFeature(RFC_OLD, zones)
		local Fn = loadFeature(RFC_NEW, zones)
		local pos, vel = start, vel0
		local same = true
		local n = 0
		for _ = 1, frames do
			local a = Fo.frame(pos, vel, dt)
			local b = Fn.frame(pos, vel, dt)
			n += 1
			if a.X ~= b.X or a.Y ~= b.Y or a.Z ~= b.Z or Fo.M.debug.kicks ~= Fn.M.debug.kicks or Fo.M.debug.float ~= Fn.M.debug.float then
				same = false
				break
			end
			vel += (a - Y * G_CAR) * dt
			pos += vel * dt
			if pos.Y - 1.85 < groundY then
				pos = V3.new(pos.X, groundY + 1.85, pos.Z)
				vel = V3.new(vel.X, math.max(vel.Y, 0), vel.Z)
			end
		end
		total += n
		scenes += 1
		return same and Fn.M.debug.columnHits == 0, n, Fo
	end
	for _, dt in { 1 / 60, 1 / 20 } do
		local ok, n, Fo = replay(race, V3.new(0, 19.85, 0), V3.new(0, 0, -110), math.floor(9 / dt), dt, 18)
		check(("race zones at %d fps: the staged module's force = today's on every frame"):format(math.floor(1 / dt + 0.5)), ok, ("%d frames"):format(n))
		check(("race zones at %d fps: the path took the pad, a hoop and the FLOAT air"):format(math.floor(1 / dt + 0.5)), Fo.M.debug.boostHits >= 1 and Fo.M.debug.hoopHits >= 1)
	end
	-- contract G2's other places as built: every tagged zone of each, a car through their middle
	for id, pl in BUILT do
		if pl.kind == "updraft" then
			continue
		end
		local zones = zonesOf(pl)
		if #zones == 0 then
			continue
		end
		local z = zones[1]
		local c = v3(z.p)
		local look = -v3(z.x):Cross(v3(z.y))
		local startAt = c - look * (z.s[3] / 2 + 30) - Y * (z.s[2] / 2 - 2.5)
		local ok, n = replay(zones, startAt, look * 70, 420, 1 / 60, startAt.Y - 1.85)
		check(("%s as built: the staged module's force = today's on every frame"):format(id), ok, ("%d frames"):format(n))
	end
	note(("the same force, frame for frame: %d frames in %d scenes (race FLOAT / hoop / pad zones at 60 and 20 fps, contract G2's launch, ZERO-G, cushion and holo zones as built) + the five updrafts as built")
		:format(total, scenes))
end
do
	local a, b, n = 0, 0, 0
	for id, t in riseNew do
		a += t
		b += riseOld[id]
		n += 1
	end
	note(("THE COLUMN, from a stop on the grille to the top ring, the real module's force: BEFORE %.2f s, AFTER %.2f s (the mean of %d updrafts)"):format(b / n, a / n, n))
end

---------------------------------------------------------------------------------------------------------------------
-- 11. every Lua file of contract G2 compiles
---------------------------------------------------------------------------------------------------------------------
local compiled = 0
do
	local list = {
		WORK .. "77_activities.lua",
		WORK .. "fixes/stage_activities/push_rows.lua",
		WORK .. "fixes/stage_activities2/push_rows.lua",
		WORK .. "tools/g2_dump.luau",
		WORK .. "tools/g2_check.luau",
		WORK .. "tools/g2_turbines.lua",
	}
	local function walk(dir)
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isDir(path) then
				walk(path)
			elseif string.match(name, "%.lua$") then
				table.insert(list, path)
			end
		end
	end
	walk(WORK .. "fixes/stage_activities/src")
	walk(WORK .. "fixes/stage_activities/pre/src")
	walk(WORK .. "fixes/stage_activities2/src")
	walk(WORK .. "fixes/stage_activities2/pre/src")
	-- (copies of today's src keep its line ends: push_files strips CR on both sides)
	local COPIES = { ["Shared/NetDefs.lua"] = true, ["Server/Services/DataService.lua"] = true, ["Client/Controllers/RaceFeatureController.lua"] = true }
	for _, path in list do
		local src = fs.readFile(path)
		local ok, err = pcall(luau.compile, src)
		local rel = string.sub(path, #WORK + 1)
		check("compiles: " .. rel, ok, if ok then nil else tostring(err))
		if ok then
			compiled += 1
		end
		local copy = string.find(rel, "/pre/src/", 1, true) ~= nil or COPIES[string.match(rel, "src/(.*)$") or ""] == true
		if not copy then
			check("no CR: " .. rel, not string.find(src, "\r"))
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
print(("g2_check: %d passed, %d failed; %d files compile; %d warnings from the modules"):format(pass, fail, compiled, #warns))
for _, n in notes do
	print("  " .. n)
end
for _, f in fails do
	print("FAIL " .. f)
end
for i = 1, math.min(5, #warns) do
	print("warn " .. warns[i])
end
process.exit(if fail > 0 then 1 else 0)
