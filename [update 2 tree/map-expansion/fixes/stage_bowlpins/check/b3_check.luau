--!nocheck
-- fixes/stage_bowlpins/check/b3_check.luau (contract B3, 2026-11-28; Lune): THE REAL PINS ON A FAKE WORLD. Runs the STAGED
-- Shared/ActivityKinds/Bowl, Lib/Activity/Bowl, Lib/Activity/BowlPins and Services/ActivityService as they are, with today's
-- src for everything else they require (Activities, ActivityRules, RaceReferee, RaceBoard ...) and tools/g2_check.luau's
-- stand-ins (Net, DataService, CashBoost, Notices, the clock). The parts are fakes: CFrame, Anchored, velocities, Parent,
-- SetNetworkOwner / SetNetworkOwnershipAuto that record every call and ERROR on an anchored part (as the engine does).
-- BowlPins' loop is not spawned: its body (BowlPins._tick) is called every Tick s of the fake clock, its 0.15 s delays
-- fire on that clock.
--   lune run fixes/stage_bowlpins/check/b3_check.luau      (exit code 1 on any failure)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local task = require("@lune/task")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local SRC = ROOT .. "src/"
local B3 = WORK .. "fixes/stage_bowlpins/src/"
local PRE = WORK .. "fixes/stage_bowlpins/pre/src/"

local V3 = roblox.Vector3
local Vector3 = setmetatable({ xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1), zero = V3.new(0, 0, 0), one = V3.new(1, 1, 1) }, { __index = V3 })
local CF = roblox.CFrame
-- (as tools/g2_check.luau: Lune's CFrame.lookAt replaced by Roblox's rule)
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
local fails, notes = {}, {}
local function check(name: string, ok: boolean, detail: string?)
	if ok then
		pass += 1
	else
		fail += 1
		table.insert(fails, name .. (if detail then ": " .. detail else ""))
	end
end
local function note(s: string)
	table.insert(notes, s)
end

---------------------------------------------------------------------------------------------------------------------
-- the clock: samples, BowlPins' ticks and its delays in time order
---------------------------------------------------------------------------------------------------------------------
local clock = 1000
local pending = {} -- { at, fn }
local tickFn = nil
local nextTick = math.huge
local ticks = 0
local function advance(dt: number)
	local target = clock + dt
	while true do
		local best, bi = nextTick, nil
		for i, d in pending do
			if d.at < best then
				best, bi = d.at, i
			end
		end
		if best > target + 1e-9 then
			break
		end
		clock = best
		if bi then
			local d = table.remove(pending, bi)
			d.fn()
		else
			nextTick += 0.25
			ticks += 1
			tickFn()
		end
	end
	clock = target
end

---------------------------------------------------------------------------------------------------------------------
-- fake instances
---------------------------------------------------------------------------------------------------------------------
local calls = {} -- every SetNetworkOwner / SetNetworkOwnershipAuto: { part, who ("auto" or a player), t }
local anchoredCalls = 0
local cfReads = 0
local made = { Part = 0, Model = 0, Folder = 0, Weld = 0 }
local Players -- (forward)
local deadOwnerCalls = 0

local kids = setmetatable({}, { __mode = "k" })
local function newInst(class: string)
	local props = { ClassName = class, Name = class, Parent = nil }
	if class == "Part" then
		props.Anchored = false
		props.CFrame = CF.new()
		props.AssemblyLinearVelocity = V3.new(0, 0, 0)
		props.AssemblyAngularVelocity = V3.new(0, 0, 0)
	end
	made[class] = (made[class] or 0) + 1
	local o = {}
	kids[o] = {}
	local methods = {}
	function methods:FindFirstChild(name)
		for _, c in kids[o] do
			if c.Name == name then
				return c
			end
		end
		return nil
	end
	function methods:GetChildren()
		return table.clone(kids[o])
	end
	function methods:GetDescendants()
		local out = {}
		local function walk(x)
			for _, c in kids[x] do
				table.insert(out, c)
				walk(c)
			end
		end
		walk(o)
		return out
	end
	function methods:Destroy()
		for _, c in table.clone(kids[o]) do
			c:Destroy()
		end
		o.Parent = nil
		props.Destroyed = true
	end
	function methods:ClearAllChildren()
		for _, c in table.clone(kids[o]) do
			c:Destroy()
		end
	end
	function methods:IsA(c)
		return c == class or c == "Instance" or (c == "BasePart" and class == "Part")
	end
	function methods:SetNetworkOwner(who)
		if props.Anchored then
			anchoredCalls += 1
			error("Network Ownership API cannot be called on Anchored parts")
		end
		local found = false
		for _, q in Players.list do
			if q == who then
				found = true
			end
		end
		if who ~= nil and not found then
			deadOwnerCalls += 1
		end
		table.insert(calls, { part = o, who = who, t = clock })
	end
	function methods:SetNetworkOwnershipAuto()
		if props.Anchored then
			anchoredCalls += 1
			error("Network Ownership API cannot be called on Anchored parts")
		end
		table.insert(calls, { part = o, who = "auto", t = clock })
	end
	return setmetatable(o, {
		__index = function(_, k)
			if k == "CFrame" then
				cfReads += 1
			end
			local v = props[k]
			if v ~= nil then
				return v
			end
			return methods[k]
		end,
		__newindex = function(_, k, v)
			if k == "Parent" then
				local old = props.Parent
				if old ~= nil and old ~= v then
					local list = kids[old]
					for i, c in list do
						if c == o then
							table.remove(list, i)
							break
						end
					end
				end
				props.Parent = v
				if v ~= nil and old ~= v then
					table.insert(kids[v], o)
				end
			else
				props[k] = v
			end
		end,
	})
end
local world = newInst("Folder")
world.Name = "Workspace"

---------------------------------------------------------------------------------------------------------------------
-- g2_check's stand-ins
---------------------------------------------------------------------------------------------------------------------
local function signal()
	local fns = {}
	return {
		Connect = function(_, fn)
			table.insert(fns, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in fns do
				fn(...)
			end
		end,
	}
end
local events = {}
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
Players = { list = {}, PlayerRemoving = signal(), PlayerAdded = signal() }
function Players:GetPlayers()
	return self.list
end
local profiles, cashLog, sanitizers = {}, {}, {}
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
local CharacterService = { isDriving = function()
	return true
end }
local RaceService = { isRacing = function()
	return false
end }
local CashBoost = { multi = function()
	return 1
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
local Notices = { tell = function() end }
local VehicleService = { refillJets = function() end }

local FILES = {
	["ReplicatedStorage.Shared.ActivityKinds.Bowl"] = B3 .. "Shared/ActivityKinds/Bowl.lua",
	["ReplicatedStorage.Shared.Race.RaceConfig"] = SRC .. "Shared/Race/RaceConfig.lua",
	["ReplicatedStorage.Shared.Race.RoutePaths"] = SRC .. "Shared/Race/RoutePaths.lua",
	["ServerScriptService.Lib.RaceReferee"] = SRC .. "Server/Lib/RaceReferee.lua",
	["ServerScriptService.Lib.RaceBoard"] = SRC .. "Server/Lib/RaceBoard.lua",
	["ServerScriptService.Lib.Activity.Trial"] = SRC .. "Server/Lib/Activity/Trial.lua",
	["ServerScriptService.Lib.Activity.Pad"] = SRC .. "Server/Lib/Activity/Pad.lua",
	["ServerScriptService.Lib.Activity.Updraft"] = SRC .. "Server/Lib/Activity/Updraft.lua",
	["ServerScriptService.Lib.Activity.Orbs"] = SRC .. "Server/Lib/Activity/Orbs.lua",
	["ServerScriptService.Lib.Activity.Golf"] = SRC .. "Server/Lib/Activity/Golf.lua",
	["ServerScriptService.Lib.Activity.Bowl"] = B3 .. "Server/Lib/Activity/Bowl.lua",
	["ServerScriptService.Lib.Activity.BowlPins"] = B3 .. "Server/Lib/Activity/BowlPins.lua",
	["ServerScriptService.Services.ActivityService"] = B3 .. "Server/Services/ActivityService.lua",
}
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
		__index = function(_, k)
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
local RunService = { Heartbeat = signal(), IsStudio = function()
	return true
end, IsServer = function()
	return true
end }
local fakeGame = { PlaceId = 0 }
function fakeGame:GetService(name)
	if name == "Players" then
		return Players
	elseif name == "RunService" then
		return RunService
	elseif name == "HttpService" then
		return { JSONDecode = function(_, s)
			return require("@lune/serde").decode("json", s)
		end, JSONEncode = function(_, v)
			return require("@lune/serde").encode("json", v)
		end }
	elseif name == "CollectionService" then
		return { GetTagged = function()
			return {}
		end, GetInstanceAddedSignal = signal, GetInstanceRemovedSignal = signal }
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
		Vector2 = roblox.Vector2,
		Instance = { new = newInst },
		PhysicalProperties = { new = function(...)
			return { ... }
		end },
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
	local v = luau.load(src, { debugName = path, environment = envFor(n) })()
	loaded[path] = v
	return v
end

local Activities = req(node("ReplicatedStorage.Shared.Activities"))
local Rules = req(node("ReplicatedStorage.Shared.ActivityRules"))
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
local BowlKind = req(node("ReplicatedStorage.Shared.ActivityKinds.Bowl"))
local BowlPins = req(node("ServerScriptService.Lib.Activity.BowlPins"))
local ctx = AS._ctx
local N = BowlKind.Pins
local row = Activities.byId.BOWL_ICE
check("the staged service took the staged BowlPins (not set before Start)", ctx.pins == nil and type(BowlPins.init) == "function")

-- where each player is (BowlPins' bodyOf): a fake body a player
local bodies = {}
local spawned = 0
BowlPins._setDeps({
	players = function()
		return Players.list
	end,
	bodyOf = function(p)
		return bodies[p]
	end,
	now = function()
		return clock
	end,
	delay = function(t, fn)
		table.insert(pending, { at = clock + t, fn = fn })
	end,
	spawn = function()
		spawned += 1 -- (the loop's body is driven here: BowlPins._tick)
	end,
	wait = function() end,
	world = world,
})
tickFn = BowlPins._tick
nextTick = clock + 0.25

AS:Init()
AS:Start()
check("Start: the pins made and given to the judge (ctx.pins), the loop started once", ctx.pins == BowlPins and spawned == 1, tostring(spawned))
BowlPins.init(ctx)
check("init is idempotent", spawned == 1 and made.Model == 20, ("%d loops, %d models"):format(spawned, made.Model))

-- the place: one folder, 20 models, 40 parts
local top = world:FindFirstChild("ActivityPins")
local folder = top and top:FindFirstChild("BOWL_ICE")
do
	local models, parts, lights, scripts, propsOk = 0, 0, 0, 0, true
	for _, m in (folder and folder:GetChildren()) or {} do
		if m.ClassName == "Model" then
			models += 1
			if m.PrimaryPart == nil or m.PrimaryPart.Parent ~= m or m.ModelStreamingMode ~= "ModelStreamingMode.Atomic" then
				propsOk = false
			end
		end
		for _, d in m:GetDescendants() do
			if d.ClassName == "Part" then
				parts += 1
				if d.Name == "Pin" then
					propsOk = propsOk and d.CanCollide == true and d.CanQuery == false and d.CanTouch == false and d.CastShadow == true and d.Massless ~= true
				else
					propsOk = propsOk and d.Massless == true and d.CanCollide == false and d.CanQuery == false and d.CanTouch == false and d.CastShadow == false
				end
			elseif string.find(d.ClassName, "Light") then
				lights += 1
			elseif string.find(d.ClassName, "Script") then
				scripts += 1
			end
		end
	end
	check("one folder workspace.ActivityPins.BOWL_ICE: 20 models, 40 parts, 0 lights, 0 scripts", folder ~= nil and models == 20 and parts == 40 and lights == 0 and scripts == 0, ("%d models %d parts"):format(models, parts))
	check("every pin: a Model (PrimaryPart = body, Atomic), body collides / no query / no touch / shadow, band massless / no collide / no shadow", propsOk)
end

local lanes = BowlPins._lanes()
local L1, L2 = lanes[1], lanes[2]
local function allAnchored(L, want)
	for _, pin in L.pins.list do
		if pin.body.Anchored ~= want or pin.band.Anchored ~= want then
			return false
		end
	end
	return true
end
local function allStanding(L)
	for _, pin in L.pins.list do
		if BowlKind.gone(pin) or BowlKind.isDown(pin.body.CFrame, pin.spot, L.pins.h) then
			return false
		end
		local want = BowlKind.standing(pin.spot, L.pins.h)
		if (pin.body.CFrame.Position - want.Position).Magnitude > 1e-4 then
			return false
		end
	end
	return true
end
local function lastOwner(part)
	for i = #calls, 1, -1 do
		if calls[i].part == part then
			return calls[i].who
		end
	end
	return nil
end
local function laneOwnedBy(L, who)
	for _, pin in L.pins.list do
		if lastOwner(pin.body) ~= who then
			return false
		end
	end
	return true
end

check("at start-up every pin is anchored on its spot", allAnchored(L1, true) and allAnchored(L2, true) and allStanding(L1) and allStanding(L2))
advance(0.149)
check("... still anchored at 0.149 s", allAnchored(L1, true) and allAnchored(L2, true))
advance(0.002)
check("... loose (unanchored) at 0.151 s, still standing", allAnchored(L1, false) and allAnchored(L2, false) and allStanding(L1) and allStanding(L2))
check("nobody near: every pin's owner set to auto once", #calls == 20 and laneOwnedBy(L1, "auto") and laneOwnedBy(L2, "auto"), tostring(#calls))
do
	local before = #calls
	local reads = cfReads
	advance(25) -- 100 ticks
	check("nobody near, nothing changes over 100 ticks: no engine call", #calls == before, tostring(#calls - before))
	check("(d) nobody within 400 and nothing dirty: no pin is read", cfReads == reads, tostring(cfReads - reads))
end

---------------------------------------------------------------------------------------------------------------------
-- the drive (g2_check's way: 15 Hz samples of every player in the server)
---------------------------------------------------------------------------------------------------------------------
local where = {} -- [player] = the car's middle now (nil = out of the car)
local function carAt(pos, look)
	local l = V3.new(look.X, 0, look.Z)
	if l.Magnitude < 1e-3 then
		l = V3.new(0, 0, -1)
	end
	l = l.Unit
	local right = l:Cross(Y).Unit
	return { PrimaryPart = { Position = pos, CFrame = CF.fromMatrix(pos, right, right:Cross(l), -l) } }
end
local function sample(dt)
	advance(dt or (1 / 15))
	for _, p in Players.list do
		local pos = where[p]
		if pos then
			bodies[p] = { Position = pos }
			AS.step(p, carAt(pos, V3.new(0, 0, 1)), clock)
		else
			AS.step(p, nil, clock)
		end
	end
end
local function join(id)
	local p = newPlayer(id)
	table.insert(Players.list, p)
	profiles[p] = { cash = 0, raceBest = {} }
	for _, s in sanitizers do
		s.fn(profiles[p], {})
	end
	return p
end
local function leave(p)
	for i, q in Players.list do
		if q == p then
			table.remove(Players.list, i)
		end
	end
	p.Parent = nil
	bodies[p] = nil
	where[p] = nil
	Players.PlayerRemoving:Fire(p)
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
local PAD = Rules.v3(row.pad.p) + Y * 1.8
local PARK = Rules.v3(row.pad.p) + V3.new(0, 1.8, -60) -- off the pad, 60 behind it
local function arm(p)
	where[p] = PAD
	for _ = 1, 18 do
		sample()
	end
	where[p] = PARK
	sample()
	return p:GetAttribute("ActivityArmed") == row.id
end
local function v3(t)
	return Rules.v3(t)
end
local function flat(v)
	return V3.new(v.X, 0, v.Z)
end
-- move p along a polyline at speed (every other player stays where it is)
local function drive(p, path, speed)
	local pos = path[1]
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local L = (b - a).Magnitude
		local n = math.max(1, math.ceil(L / (speed / 15)))
		for k = 1, n do
			pos = a + (b - a) * (k / n)
			where[p] = pos
			sample()
		end
	end
	return pos
end
local function laneFrame(k)
	local Ln = row.lanes[k]
	return v3(Ln.start.box.p) - Y * 2, flat(v3(Ln.start.box.l)).Unit, v3(Ln.deck.box.p)
end
local function knock(L, n, how)
	-- n pins down by pose: tilted 80 degrees (how "tilt"), slid 6 studs ("slide") or gone under the map ("gone")
	local done = 0
	for _, pin in L.pins.list do
		if done >= n then
			break
		end
		if not BowlKind.gone(pin) and not BowlKind.isDown(pin.body.CFrame, pin.spot, L.pins.h) then
			done += 1
			local cf = BowlKind.standing(pin.spot, L.pins.h)
			if how == "slide" then
				pin.body.CFrame = cf + V3.new(6, 0, 0)
			elseif how == "gone" then
				pin.body.CFrame = cf + V3.new(0, -600, 0)
				pin.body.Parent = nil -- (FallenPartsDestroyHeight -500: the engine destroys the parts)
				pin.band.Parent = nil
			else
				pin.body.CFrame = cf * CF.Angles(0, math.rad(80), 0)
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- 1. a full three-roll game scored from the pins' poses: 0, 4, 10 down; the client's "pins" report changes nothing
---------------------------------------------------------------------------------------------------------------------
local P1 = join(101)
check("P1 armed", arm(P1))
local report = handlers.ActivityReport
local function roll(p, k, onDeck)
	local sp, sl, deck = laneFrame(k)
	local decks = #eventsOf(p, "deck")
	drive(p, { sp - sl * 20, sp + sl * 5, deck }, 70)
	for _ = 1, 3 do
		sample()
	end
	local gotDeck = #eventsOf(p, "deck") > decks
	if onDeck then
		onDeck()
	end
	-- the client's report, as today's client sent it, several times: must change nothing
	for _ = 1, 3 do
		report(p, "pins", { roll = #eventsOf(p, "pins") + 1, down = 10, t = clock })
		sample()
	end
	for _ = 1, 50 do
		sample()
	end
	return gotDeck
end
local ownedDuring = {}
local d1 = roll(P1, 1, function()
	ownedDuring[1] = laneOwnedBy(L1, P1)
	report(P1, "pins", { roll = 1, down = 10, t = clock })
end)
local pins1 = eventsOf(P1, "pins")
check("roll 1 on lane 1: the deck reached", d1 and #eventsOf(P1, "start") == 1 and eventsOf(P1, "start")[1].lane == 1)
check("roll 1: every pin of the claimed lane simulated by the bowler", ownedDuring[1] == true)
check("roll 1: nothing knocked = 0, the client's 10 ignored", #pins1 == 1 and pins1[1].down == 0, pins1[1] and tostring(pins1[1].down))
local r2Stood, r2Loose = nil, nil
local d2 = roll(P1, 1, function()
	knock(L1, 3, "tilt")
	knock(L1, 1, "gone")
end)
local pins2 = eventsOf(P1, "pins")
check("roll 2 on lane 1: 3 tilted + 1 destroyed = 4", d2 and #pins2 == 2 and pins2[2].down == 4, pins2[2] and tostring(pins2[2].down))
-- roll 3 on lane 2 (before it, lane 1's pins are left down: lane 2 is the one claimed and stood)
local beforeModels = made.Model
local d3 = roll(P1, 2, function()
	knock(L2, 7, "tilt")
	knock(L2, 2, "slide")
	knock(L2, 1, "gone")
end)
local pins3 = eventsOf(P1, "pins")
local fin = eventsOf(P1, "finish")
local f = fin[#fin]
check("roll 3 on lane 2: 7 tilted + 2 slid + 1 destroyed = 10", d3 and #pins3 == 3 and pins3[3].down == 10, pins3[3] and tostring(pins3[3].down))
check("the game: 0 + 4 + 10 = 14 pins, 1 strike, 3 rolls, paid", f ~= nil and f.ok == true and f.pins == 14 and f.strikes == 1 and (f.cash or 0) > 0,
	f and ("ok %s pins %s strikes %s cash %s"):format(tostring(f.ok), tostring(f.pins), tostring(f.strikes), tostring(f.cash)) or "no finish")
if f then
	note(("BOWL_ICE from the pins' poses: 0 + 4 + 10 = %d pins, %d strike(s), +$%d"):format(f.pins, f.strikes, f.cash or 0))
end
check("no claim left after the game", L1.claim == nil and L2.claim == nil)

---------------------------------------------------------------------------------------------------------------------
-- 4. restand (free play): lane 1 holds 4 down since roll 2 (1 gone), lane 2 all 10 (1 gone)
---------------------------------------------------------------------------------------------------------------------
do
	-- P1 parks ON lane 2's deck: lane 2 must stay down however long; lane 1 (deck clear) must stand again
	local _, _, deck2 = laneFrame(2)
	where[P1] = deck2
	local t0 = clock
	-- (roll 2's pins on lane 1 already stood again by themselves during roll 3: lane 1's deck is 104 from lane 2's)
	check("lane 1 stood again by itself while P1 rolled on lane 2 (its 4 down, 1 of them destroyed)", allStanding(L1) and not BowlKind.gone(L1.pins.list[1]))
	knock(L1, 3, "tilt")
	knock(L1, 1, "gone")
	local l1Down = BowlPins.count(row, 1)
	local stoodAt = nil
	for _ = 1, 15 * 12 do
		sample()
		if not stoodAt and BowlPins.count(row, 1) == 0 then
			stoodAt = clock
		end
	end
	check("lane 1 knocked again: 4 down (1 destroyed)", l1Down == 4, tostring(l1Down))
	check("lane 1 (its deck clear) stood again by itself", stoodAt ~= nil and allStanding(L1))
	check("lane 2 stays down while a car sits on its deck (12 s)", BowlPins.count(row, 2) == 10 and L2.dirtyT ~= nil, tostring(BowlPins.count(row, 2)))
	-- P1 leaves lane 2's deck: 46 studs away (just outside Clear) -> it stands at the next tick
	where[P1] = deck2 + V3.new(46, 0, 0)
	local before = clock
	local at2 = nil
	for _ = 1, 15 do
		sample()
		if not at2 and allStanding(L2) then
			at2 = clock
		end
	end
	check("lane 2 stands within a tick of its deck going clear (dirty 12 s)", at2 ~= nil and at2 - before <= 0.25 + 1 / 15, at2 and ("%.2f s"):format(at2 - before) or "never")
	-- the destroyed pins were made again: 10 live models a lane, the gone ones' models destroyed
	local live = 0
	for _, m in folder:GetChildren() do
		if m.ClassName == "Model" then
			live += 1
		end
	end
	check("a pin under y -500 (Parent nil) is made again: 20 models in the folder, every pin present", live == 20 and not BowlKind.gone(L1.pins.list[4]) and allStanding(L1) and allStanding(L2), ("%d models, %d made in all"):format(live, made.Model))
	-- the timing from a fresh knock with the deck clear: Restand s (to the tick)
	where[P1] = PARK
	sample()
	local stands = 0
	local tk = clock
	knock(L1, 2, "tilt")
	local at = nil
	for _ = 1, 15 * 8 do
		sample()
		if not at and allStanding(L1) then
			at = clock
		end
	end
	check("restand only after Restand s dirty, deck clear (6 s .. 6 s + 2 ticks)", at ~= nil and at - tk >= N.Restand and at - tk <= N.Restand + 0.5 + 1 / 15, at and ("%.2f s"):format(at - tk) or "never")
	note(("restand: a knock with the deck clear stood again after %.2f s"):format(at and at - tk or -1))
	-- loose 0.15 s after a stand
	knock(L1, 1, "tilt")
	local looseOk = nil
	local standT = nil
	for _ = 1, 15 * 8 do
		sample()
		if not standT and allStanding(L1) then
			standT = clock
		end
		if standT and looseOk == nil and clock - standT >= N.Loose + 1 / 15 then
			looseOk = allAnchored(L1, false)
		end
	end
	check("every pin loose (unanchored) again 0.15 s after a stand", looseOk == true)
	_ = stands
end

---------------------------------------------------------------------------------------------------------------------
-- 2. a second player cannot start on a claimed lane and can on the other; a claim dies with its run within one tick
---------------------------------------------------------------------------------------------------------------------
local P2 = join(102)
do
	where[P2] = PARK + V3.new(30, 0, 0)
	check("P1 armed again", arm(P1))
	where[P2] = PAD
	for _ = 1, 18 do
		sample()
	end
	where[P2] = PARK + V3.new(30, 0, 0)
	sample()
	check("P2 armed", P2:GetAttribute("ActivityArmed") == row.id)
	-- wait out the 'again' after P1's last game (K.trial.Again)
	for _ = 1, 15 * (Activities.Kinds.trial.Again or 0) + 2 do
		sample()
	end
	local sp1, sl1 = laneFrame(1)
	local sp2, sl2 = laneFrame(2)
	local s1 = #eventsOf(P1, "start")
	drive(P1, { sp1 - sl1 * 20, sp1 + sl1 * 8 }, 40) -- P1 on lane 1, rolling, held short of the deck
	check("P1 starts on lane 1", #eventsOf(P1, "start") == s1 + 1 and L1.claim ~= nil and L1.claim.player == P1)
	local s2 = #eventsOf(P2, "start")
	drive(P2, { sp1 - sl1 * 20 + V3.new(8, 0, 0), sp1 + sl1 * 8 + V3.new(8, 0, 0) }, 40)
	check("P2 through lane 1's start line: nothing (no start, no event, lane still P1's)", #eventsOf(P2, "start") == s2 and #eventsOf(P2, "finish") == 0 and L1.claim ~= nil and L1.claim.player == P1 and P2:GetAttribute("ActivityArmed") == row.id)
	drive(P2, { sp2 - sl2 * 20, sp2 + sl2 * 8 }, 40)
	local st = eventsOf(P2, "start")
	check("P2 through lane 2's start line: a run on lane 2", #st == s2 + 1 and st[#st].lane == 2 and L2.claim ~= nil and L2.claim.player == P2)
	-- both claimed: each lane simulated by its own bowler
	for _ = 1, 4 do
		sample()
	end
	check("each claimed lane simulated by its bowler", laneOwnedBy(L1, P1) and laneOwnedBy(L2, P2))
	-- P1 out of the car mid-roll: the service drops the run; the claim dies within one tick
	where[P1] = nil
	local tDrop = clock
	sample()
	local dropped = eventsOf(P1, "finish")
	local gone = nil
	for _ = 1, 8 do
		advance(1 / 30)
		if not gone and L1.claim == nil then
			gone = clock
		end
	end
	check("P1 dropped mid-roll (out of the car)", #dropped >= 2 and dropped[#dropped].why == "car")
	check("... lane 1's claim released within one tick", gone ~= nil and gone - tDrop <= 0.25 + 1 / 15 + 1e-6, gone and ("%.3f s"):format(gone - tDrop) or "never")
	check("... P2's claim on lane 2 untouched", L2.claim ~= nil and L2.claim.player == P2)
	-- a claim by the dropped run's table is refused afterwards (it is no longer its player's run): a new run may claim
	check("claim: a lane held by a live run refuses another run", BowlPins.claim(row, 2, { player = P1, phase = "rolling" }) == false)
	-- P2 finishes its roll on lane 2's deck
	local _, _, deck2 = laneFrame(2)
	drive(P2, { sp2 + sl2 * 8, deck2 }, 70)
	for _ = 1, 60 do
		sample()
	end
	local p2pins = eventsOf(P2, "pins")
	check("P2's roll on lane 2 scored by the server (0 knocked)", #p2pins == 1 and p2pins[1].down == 0)
	-- P2 quits on the pad (the run ends quietly: the claim, if any, is gone at the next tick)
	where[P2] = PAD
	for _ = 1, 20 do
		sample()
	end
	where[P2] = PARK + V3.new(30, 0, 0)
	for _ = 1, 5 do
		sample()
	end
	check("no claim left after P2 quit", L1.claim == nil and L2.claim == nil)
end

---------------------------------------------------------------------------------------------------------------------
-- 3. ownership in free play: the nearest player, no flapping, back to auto, a leaving player; never an anchored part
---------------------------------------------------------------------------------------------------------------------
do
	where[P1], where[P2] = nil, nil
	sample()
	local c1 = L1.centre
	local function at(p, d)
		bodies[p] = { Position = c1 + V3.new(0, 0, -d) }
	end
	local function lane1Owner()
		return lastOwner(L1.pins.list[1].body)
	end
	-- (bodies driven directly: nobody is in a car now, so the service's samples see no car)
	at(P1, 100)
	at(P2, 200)
	for _ = 1, 3 do
		advance(0.25)
	end
	check("free play: the nearest player within Own simulates the lane", laneOwnedBy(L1, P1))
	at(P2, 80)
	advance(0.5)
	check("another player 20 nearer: no change (Swap 30)", laneOwnedBy(L1, P1))
	at(P2, 65)
	advance(0.5)
	check("another player 35 nearer: changes to them", laneOwnedBy(L1, P2))
	local before = #calls
	advance(25)
	check("no engine call while the owner is unchanged over 100 ticks", #calls == before, tostring(#calls - before))
	at(P1, 500)
	at(P2, 340)
	advance(0.5)
	check("the owner at 340 (past Own, inside OwnKeep) keeps it", laneOwnedBy(L1, P2))
	at(P2, 370)
	advance(0.5)
	check("the owner beyond OwnKeep 360, nobody within Own: auto", laneOwnedBy(L1, "auto"))
	at(P2, 200)
	at(P1, 250)
	advance(0.5)
	check("back within Own: the nearest again", laneOwnedBy(L1, P2))
	-- the owner leaves: the next nearest, never the one who left
	local callsBefore = #calls
	leave(P2)
	advance(0.5)
	local toLeft = 0
	for i = callsBefore + 1, #calls do
		if calls[i].who == P2 then
			toLeft += 1
		end
	end
	check("the owner left: the next nearest takes the lane, no call ever names the one who left", laneOwnedBy(L1, P1) and toLeft == 0)
	leave(P1)
	advance(0.5)
	check("everyone left: back to auto", laneOwnedBy(L1, "auto") and laneOwnedBy(L2, "auto"))
	check("no ownership call ever on an anchored part (the fake errors as the engine does)", anchoredCalls == 0, tostring(anchoredCalls))
	check("no ownership call ever named a player not in the server", deadOwnerCalls == 0, tostring(deadOwnerCalls))
	note(("ownership calls in the whole run: %d (20 pins, %d ticks)"):format(#calls, ticks))
end

---------------------------------------------------------------------------------------------------------------------
-- 5. the judge's timing rules that stay, today's file against the staged one on the same samples
---------------------------------------------------------------------------------------------------------------------
do
	local function loadJudge(path)
		local env = setmetatable({ table = table, math = math }, { __index = _G })
		return luau.load(string.gsub(fs.readFile(path), "\r", ""), { debugName = path, environment = env })()
	end
	local OLD = loadJudge(PRE .. "Server/Lib/Activity/Bowl.lua")
	local NEW = loadJudge(B3 .. "Server/Lib/Activity/Bowl.lua")
	local function play(J, script)
		local log = {}
		local c = {
			Rules = Rules,
			K = Activities.Kinds,
			event = function(_, kind, data)
				local d = {}
				for k, v in data do
					if k ~= "scores" then
						d[k] = v
					end
				end
				table.insert(log, kind .. ":" .. (d.roll or "") .. ":" .. tostring(d.down) .. ":" .. tostring(d.lane))
			end,
			pins = { claim = function()
				return true
			end, count = function()
				return 0
			end, release = function() end },
		}
		local run = nil
		for _, s in script do
			if not run then
				run = J.start(c, {}, row, s)
				if run then
					table.insert(log, "start:" .. run.lane)
				end
			else
				local res = J.sample(c, run, s)
				if res then
					table.insert(log, ("result:%s:%s:%s:%s"):format(tostring(res.ok), tostring(res.why), tostring(res.pins), tostring(res.rolls)))
					break
				end
			end
		end
		return table.concat(log, " | ")
	end
	local sp, sl, deck = laneFrame(1)
	local mid = sp + sl * 40
	local function cross(t)
		return { prev = sp - sl * 3, pos = sp + sl * 3, t = t }
	end
	local function at(pos, t)
		return { prev = pos - sl, pos = pos, t = t }
	end
	local cases = {
		{ "quick: the deck 1.0 s after the line", { cross(0), at(mid, 0.5), at(deck, 1.0) } },
		{ "MinRoll exactly: the deck 1.2 s after (not quick), then off it", { cross(0), at(deck, 1.2), at(mid, 2) }, "deck" },
		{ "15 s roll timeout = 0, then idle 90 s = over (1 roll)", (function()
			local t = { cross(0) }
			for k = 1, 16 do
				table.insert(t, at(mid, k))
			end
			for k = 1, 92 do
				table.insert(t, at(mid + Y * 40, 16 + k))
			end
			return t
		end)() },
		{ "three timeouts = over (3 rolls, 0 pins)", (function()
			local t = { cross(0) }
			local now = 0
			for _ = 1, 3 do
				for _ = 1, 16 do
					now += 1
					table.insert(t, at(mid, now))
				end
				now += 1
				table.insert(t, cross(now))
			end
			return t
		end)() },
		{ "idle 89 s: still on; at 91 s over", (function()
			local t = { cross(0) }
			for k = 1, 16 do
				table.insert(t, at(mid, k))
			end
			table.insert(t, at(mid + Y * 40, 16 + 89))
			table.insert(t, at(mid + Y * 40, 16 + 91))
			return t
		end)() },
	}
	for _, c in cases do
		local a, b = play(OLD, c[2]), play(NEW, c[2])
		check("judge timing the same as today's: " .. c[1], a == b and string.find(a, "start:1", 1, true) ~= nil and (c[3] == "deck" or string.find(a, "result:", 1, true) ~= nil), a .. "  /  " .. b)
		note("judge, " .. c[1] .. ": " .. a)
	end
	-- and the deck: today's waits for a report; the staged counts at Settle
	local deckCase = { cross(0), at(deck, 2) }
	for k = 1, 40 do
		table.insert(deckCase, at(deck, 2 + k * 0.1))
	end
	local b = play(NEW, deckCase)
	check("staged: the deck counted at Settle (3.0 s after the deck), no report", string.find(b, "pins:1:0", 1, true) ~= nil, b)
end

---------------------------------------------------------------------------------------------------------------------
-- 6. compile every staged Lua file
---------------------------------------------------------------------------------------------------------------------
local compiled = 0
do
	local list = {}
	local function walk(dir)
		for _, name in fs.readDir(dir) do
			local path = dir .. "/" .. name
			if fs.isDir(path) then
				walk(path)
			elseif string.match(name, "%.luau?$") then
				table.insert(list, path)
			end
		end
	end
	walk(WORK .. "fixes/stage_bowlpins")
	for _, path in list do
		local ok, err = pcall(luau.compile, fs.readFile(path))
		check("compiles: " .. string.sub(path, #WORK + 1), ok, if ok then nil else tostring(err))
		if ok then
			compiled += 1
		end
	end
end

print(("b3_check: %d passed, %d failed; %d files compile; %d warnings from the modules"):format(pass, fail, compiled, #warns))
for _, n in notes do
	print("  " .. n)
end
for _, x in fails do
	print("FAIL " .. x)
end
for i = 1, math.min(8, #warns) do
	print("warn " .. warns[i])
end
process.exit(if fail > 0 then 1 else 0)
