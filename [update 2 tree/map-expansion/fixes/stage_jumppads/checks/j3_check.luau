--!nocheck
-- fixes/stage_jumppads/checks/j3_check.luau (J3 2026-11-28; Lune 0.10.5): THE SERVER AND THE CLIENT'S ACTIVITY CODE ON
-- FAKES, BEFORE AND AFTER. Two worlds, each loading its own copy of every module:
--   BEFORE = today's src (Services/ActivityService, Lib/Activity/* with the old Golf judge, Shared/Activities with 25 rows)
--   AFTER  = the stage fixes/stage_jumppads/src (Activities with 15 rows, ActivityRules, ActivityService, the new
--            Lib/Activity/Golf = the server's balls, Shared/ActivityKinds/Golf) + today's src for the rest
-- with the same fakes (tools/g2_check.luau's and fixes/stage_bowlpins/check/b3_check.luau's: Net, DataService, CashBoost,
-- Notices, the clock, the ground under the car, parts that record SetNetworkOwner and refuse it on an anchored part).
--   A  SAME CALLS, SAME RESULTS: every place that stays (7 trials, ZERO-G, LABS_CANNON, the five updrafts, ICE LANES) is
--      driven the same way in both worlds (g2_check's drives: armed, unarmed, the refusals, the arming's clock, the boards,
--      a client's report): every event sent, every attribute written, every notice, every cash payment, every refill and
--      every warning must be the same, scenario by scenario. And the rules (Rules.pay / payBase / darts / inBox ...) give
--      the same answers on every remaining row.
--   B  THE TEN AND GOLF'S RUN ARE GONE (AFTER): no row, a stop on any of their START pads (and on golf's old one) arms
--      nothing, a drive over their plates starts nothing, their boards answer { ok = false }, a client's golf report does
--      nothing; no error, no warning, no notice, no word to the player. (BEFORE, the same stop on a pad arms: the test bites.)
--   C  THE GOLF BALLS (AFTER, the real Lib/Activity/Golf on fake parts): made on their tees, loose after Loose s, nothing
--      read and no engine call with nobody in range; ownership to the nearest player, a swap, back to auto; a ball pushed
--      into a cup = exactly one goal event (to the players near the cup only), back on its tee loose within the reset time;
--      a ball on the green over the cup is no goal; off the course / fallen / destroyed / abandoned: back with no goal; no
--      pay, no profile write, no remote a client can use.
--   D  THE CLIENT: the staged Controllers/ActivityController on a fake client (a stand-in HUD): a "goal" plays the effect
--      once at the cup (five confetti bursts, the sound, an explosion that pushes nothing, nothing left on, no light, no
--      Neon), ignores a bad one; a trial's start still shows the panel. Shared/ActivityKinds/Golf's effect alone.
--   lune run j3_check.luau      (exit code 1 on any failure)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local task = require("@lune/task")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local SRC = ROOT .. "src/"
local ST = WORK .. "fixes/stage_jumppads/src/"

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
local CFrame = setmetatable({ lookAt = lookAt, identity = CF.new() }, { __index = CF })
local Y = V3.new(0, 1, 0)

local TEN = { "PAD_ROADJUMP", "PAD_MESA", "PAD_FARMDARTS", "PAD_SEADARTS", "PAD_RINGTOSS", "PAD_SALTHOP", "PAD_FROSTDARTS", "PAD_RIDGEHOP", "PAD_DUNEHOP", "PAD_LAGOON" }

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

-- a value as text, the same text for the same value (keys sorted, numbers to 6 places)
local function ser(v: any, depth: number?): string
	local d = depth or 0
	local t = typeof(v)
	if t == "Vector3" then
		return ("V(%.4f,%.4f,%.4f)"):format(v.X, v.Y, v.Z)
	elseif t == "number" then
		if v ~= v then
			return "nan"
		end
		return ("%.6f"):format(v)
	elseif t == "string" then
		return ("%q"):format(v)
	elseif t == "table" then
		if d > 6 then
			return "{...}"
		end
		if rawget(v, "UserId") then
			return "P" .. tostring(v.UserId)
		end
		local keys = {}
		for k in v do
			table.insert(keys, k)
		end
		table.sort(keys, function(a, b)
			return tostring(a) < tostring(b)
		end)
		local out = {}
		for _, k in keys do
			table.insert(out, tostring(k) .. "=" .. ser(v[k], d + 1))
		end
		return "{" .. table.concat(out, ",") .. "}"
	end
	return tostring(v)
end

---------------------------------------------------------------------------------------------------------------------
-- one world: its clock, its parts, its fakes, its modules
---------------------------------------------------------------------------------------------------------------------
local function newWorld(which: string)
	local W: any = { which = which, clock = 1000, pending = {}, tickers = {}, log = {}, calls = {}, anchoredCalls = 0, posReads = 0, made = {},
		cash = {}, notices = {}, events = {}, refills = {}, warns = {}, lists = {}, dsCalls = 0, fxLog = {} }
	local function rec(s: string)
		table.insert(W.log, ("%.4f %s"):format(W.clock, s))
	end
	W.rec = rec

	-- the clock: samples, the loops' ticks and their delays in time order
	function W.advance(dt: number)
		local target = W.clock + dt
		while true do
			local best, kind, idx = math.huge, nil, nil
			for i, d in W.pending do
				if d.at < best then
					best, kind, idx = d.at, "delay", i
				end
			end
			for i, tk in W.tickers do
				if tk.next < best then
					best, kind, idx = tk.next, "tick", i
				end
			end
			if best > target + 1e-9 then
				break
			end
			W.clock = best
			if kind == "delay" then
				local d = table.remove(W.pending, idx)
				d.fn()
			else
				local tk = W.tickers[idx]
				tk.next += tk.every
				tk.fn()
			end
		end
		W.clock = target
	end

	-- fake instances
	local kids = setmetatable({}, { __mode = "k" })
	local Players: any
	local function newInst(class: string)
		local props: any = { ClassName = class, Name = class, Parent = nil }
		if class == "Part" then
			props.Anchored = false
			props.CFrame = CF.new()
			props.AssemblyLinearVelocity = V3.new(0, 0, 0)
			props.AssemblyAngularVelocity = V3.new(0, 0, 0)
			props.Transparency = 0
		end
		W.made[class] = (W.made[class] or 0) + 1
		local o = {}
		kids[o] = {}
		local attrs = {}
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
			return c == class or c == "Instance" or (c == "BasePart" and (class == "Part" or class == "WedgePart"))
				or (c == "Light" and (class == "PointLight" or class == "SpotLight" or class == "SurfaceLight"))
		end
		function methods:GetAttribute(k)
			return attrs[k]
		end
		function methods:SetAttribute(k, v)
			attrs[k] = v
		end
		function methods:SetNetworkOwner(who)
			if props.Anchored then
				W.anchoredCalls += 1
				error("Network Ownership API cannot be called on Anchored parts")
			end
			table.insert(W.calls, { part = o, who = who, t = W.clock })
		end
		function methods:SetNetworkOwnershipAuto()
			if props.Anchored then
				W.anchoredCalls += 1
				error("Network Ownership API cannot be called on Anchored parts")
			end
			table.insert(W.calls, { part = o, who = "auto", t = W.clock })
		end
		function methods:Emit(n)
			table.insert(W.fxLog, { what = "emit", n = n, name = props.Name })
		end
		function methods:Play()
			table.insert(W.fxLog, { what = "play", id = props.SoundId })
		end
		return setmetatable(o, {
			__index = function(_, k)
				if k == "Position" then
					W.posReads += 1
					return props.CFrame and props.CFrame.Position
				elseif k == "CFrame" then
					W.posReads += 1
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
					if old ~= nil and old ~= v and kids[old] then
						local list = kids[old]
						for i, c in list do
							if c == o then
								table.remove(list, i)
								break
							end
						end
					end
					props.Parent = v
					if v ~= nil and old ~= v and kids[v] then
						table.insert(kids[v], o)
					end
				else
					props[k] = v
				end
			end,
		})
	end
	W.newInst = newInst
	local world = newInst("Folder")
	world.Name = "Workspace"
	W.world = world

	-- players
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
	W.signal = signal
	function W.newPlayer(id: number)
		local attrs = {}
		local p = { UserId = id, Name = "P" .. id, DisplayName = "Player" .. id, Parent = true, Character = nil }
		function p:GetAttribute(k)
			return attrs[k]
		end
		function p:SetAttribute(k, v)
			if attrs[k] ~= v then
				rec(("attr P%d %s=%s"):format(id, k, ser(v)))
			end
			attrs[k] = v
		end
		function p:GetAttributeChangedSignal()
			return signal()
		end
		return p
	end
	Players = { list = {}, PlayerRemoving = signal(), PlayerAdded = signal() }
	function Players:GetPlayers()
		return self.list
	end
	W.Players = Players
	W.profiles, W.sanitizers = {}, {}
	local DataService = {}
	function DataService:get(p)
		W.dsCalls += 1
		return W.profiles[p]
	end
	function DataService:addCash(p, n, why)
		W.dsCalls += 1
		rec(("cash P%d %d %s"):format(p.UserId, n, tostring(why)))
		table.insert(W.cash, { p = p, n = n })
		W.profiles[p].cash = (W.profiles[p].cash or 0) + n
	end
	function DataService:addSanitizer(fn, owner)
		table.insert(W.sanitizers, { fn = fn, owner = owner })
	end
	local CharacterService = { isDriving = function()
		return true
	end }
	W.racing = false
	local RaceService = { isRacing = function()
		return W.racing
	end }
	local CashBoost = { multi = function()
		return 1
	end }
	W.handlers = {}
	local Net = {
		fire = function(p, name, kind, data)
			rec(("fire P%d %s %s %s"):format(p.UserId, name, tostring(kind), ser(data)))
			table.insert(W.events, { p = p, name = name, kind = kind, data = data })
		end,
		fireAll = function(name, ...)
			rec("fireAll " .. name .. " " .. ser({ ... }))
		end,
		fireList = function(list, name, kind, data)
			local ids = {}
			for _, p in list do
				table.insert(ids, p.UserId)
			end
			table.sort(ids)
			rec(("fireList [%s] %s %s %s"):format(table.concat(ids, ","), name, tostring(kind), ser(data)))
			table.insert(W.lists, { ids = ids, name = name, kind = kind, data = data })
		end,
		on = function(name, fn)
			W.handlers[name] = fn
		end,
		handle = function(name, fn)
			W.handlers[name] = fn
		end,
	}
	local Notices = { tell = function(p, key)
		rec(("notice P%d %s"):format(p.UserId, tostring(key)))
		table.insert(W.notices, key)
	end }
	local VehicleService = { refillJets = function(_, p)
		rec(("refill P%d"):format(p.UserId))
		table.insert(W.refills, p)
	end }

	local FILES = {
		["ReplicatedStorage.Shared.Race.RaceConfig"] = SRC .. "Shared/Race/RaceConfig.lua",
		["ReplicatedStorage.Shared.Race.RoutePaths"] = SRC .. "Shared/Race/RoutePaths.lua",
		["ServerScriptService.Lib.RaceReferee"] = SRC .. "Server/Lib/RaceReferee.lua",
		["ServerScriptService.Lib.RaceBoard"] = SRC .. "Server/Lib/RaceBoard.lua",
		["ServerScriptService.Lib.Activity.Trial"] = SRC .. "Server/Lib/Activity/Trial.lua",
		["ServerScriptService.Lib.Activity.Pad"] = SRC .. "Server/Lib/Activity/Pad.lua",
		["ServerScriptService.Lib.Activity.Updraft"] = SRC .. "Server/Lib/Activity/Updraft.lua",
		["ServerScriptService.Lib.Activity.Orbs"] = SRC .. "Server/Lib/Activity/Orbs.lua",
		["ServerScriptService.Lib.Activity.Bowl"] = SRC .. "Server/Lib/Activity/Bowl.lua",
		["ServerScriptService.Lib.Activity.BowlPins"] = SRC .. "Server/Lib/Activity/BowlPins.lua",
		["ServerScriptService.Lib.Activity.Golf"] = SRC .. "Server/Lib/Activity/Golf.lua",
		["ServerScriptService.Services.ActivityService"] = SRC .. "Server/Services/ActivityService.lua",
	}
	local SHARED_STAGED = {}
	if which == "AFTER" then
		FILES["ServerScriptService.Lib.Activity.Golf"] = ST .. "Server/Lib/Activity/Golf.lua"
		FILES["ServerScriptService.Services.ActivityService"] = ST .. "Server/Services/ActivityService.lua"
		SHARED_STAGED = { Activities = true, ActivityRules = true, ["ActivityKinds/Golf"] = true }
	end
	W.FILES = FILES
	local FAKES = {
		["ServerScriptService.Services.VehicleService"] = VehicleService,
		["ReplicatedStorage.Shared.Net"] = Net,
		["ReplicatedStorage.Shared.CashBoost"] = CashBoost,
		["ServerScriptService.Lib.Notices"] = Notices,
		["ServerScriptService.Services.DataService"] = DataService,
		["ServerScriptService.Services.CharacterService"] = CharacterService,
		["ServerScriptService.Services.RaceService"] = RaceService,
	}
	W.FAKES = FAKES
	local function srcOf(path: string): (string?, boolean)
		local rest = string.match(path, "^ReplicatedStorage%.Shared%.(.+)$")
		if not rest then
			return nil, false
		end
		local rel = string.gsub(rest, "%.", "/")
		local base = if SHARED_STAGED[rel] then ST .. "Shared/" else SRC .. "Shared/"
		local p = base .. rel
		if fs.isFile(p .. ".lua") then
			return p .. ".lua", false
		end
		return nil, fs.isDir(SRC .. "Shared/" .. rel)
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
	W.node = node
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
	W.ground = function(_pos)
		return -1000
	end
	local fakeWorkspace = {
		Gravity = 196.2,
		GetServerTimeNow = function()
			return W.clock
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
			ColorSequence = { new = function(...)
				return { ... }
			end },
			NumberSequence = { new = function(...)
				return { ... }
			end },
			NumberSequenceKeypoint = { new = function(...)
				return { ... }
			end },
			NumberRange = { new = function(...)
				return { ... }
			end },
			task = task,
			warn = function(...)
				local s = table.concat({ ... }, " ")
				rec("warn " .. s)
				table.insert(W.warns, s)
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
		local v = luau.load(src, { debugName = which .. ":" .. path, environment = envFor(n) })()
		loaded[path] = v
		return v
	end
	W.req = req

	-- the modules
	W.Activities = req(node("ReplicatedStorage.Shared.Activities"))
	W.Rules = req(node("ReplicatedStorage.Shared.ActivityRules"))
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
			return W.clock
		end,
		spawn = function(f, ...)
			f(...)
		end,
		wait = function() end,
		budget = function()
			return true
		end,
	})
	W.AS = req(node("ServerScriptService.Services.ActivityService"))
	W.bodies = {}
	local loopDeps = {
		players = function()
			return Players.list
		end,
		bodyOf = function(p)
			return W.bodies[p]
		end,
		now = function()
			return W.clock
		end,
		delay = function(t, fn)
			table.insert(W.pending, { at = W.clock + t, fn = fn })
		end,
		spawn = function() end, -- (the loops' bodies are driven here: _tick)
		wait = function() end,
		world = world,
	}
	W.BowlPins = req(node("ServerScriptService.Lib.Activity.BowlPins"))
	W.BowlPins._setDeps(loopDeps)
	if which == "AFTER" then
		W.Golf = req(node("ServerScriptService.Lib.Activity.Golf"))
		local gd = table.clone(loopDeps)
		gd.fireList = function(list, ...)
			Net.fireList(list, "Activity", ...)
		end
		W.Golf._setDeps(gd)
	end
	W.AS:Init()
	W.AS:Start()
	table.insert(W.tickers, { every = 0.25, next = W.clock + 0.25, fn = W.BowlPins._tick })
	if W.Golf then
		table.insert(W.tickers, { every = W.Activities.Kinds.golf.Tick, next = W.clock + W.Activities.Kinds.golf.Tick, fn = W.Golf._tick })
	end
	W.ctx = W.AS._ctx
	W.ctx.below = function(pos)
		return pos.Y - W.ground(pos)
	end
	return W
end

---------------------------------------------------------------------------------------------------------------------
-- the drives (tools/g2_check.luau's), on one world
---------------------------------------------------------------------------------------------------------------------
local function drives(W: any)
	local Rules, Activities, AS = W.Rules, W.Activities, W.AS
	local D = {}
	local function v3(t)
		return Rules.v3(t)
	end
	local function flat(v)
		return V3.new(v.X, 0, v.Z)
	end
	D.v3, D.flat = v3, flat
	function D.newRun(id: number)
		local p = W.newPlayer(id)
		W.Players.list = { p }
		W.profiles[p] = { cash = 0, raceBest = {} }
		for _, s in W.sanitizers do
			s.fn(W.profiles[p], {})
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
	function D.step(p, pos, look, up, dt)
		W.advance(dt or (1 / 15))
		W.bodies[p] = { Position = pos }
		AS.step(p, carAt(pos, look, up), W.clock)
	end
	local step = D.step
	function D.arm(p, row)
		local c = Rules.v3(row.pad.p) + Y * 1.8
		for _ = 1, 18 do
			step(p, c, V3.new(0, 0, -1))
		end
		return p:GetAttribute("ActivityArmed") == row.id
	end
	function D.stopAt(p, at)
		for _ = 1, 18 do
			step(p, at + Y * 1.8, V3.new(0, 0, -1))
		end
	end
	function D.eventsOf(p, kind)
		local out = {}
		for _, e in W.events do
			if e.p == p and e.kind == kind then
				table.insert(out, e.data)
			end
		end
		return out
	end
	function D.lastFinish(p)
		local f = D.eventsOf(p, "finish")
		return f[#f]
	end
	function D.drive(p, path, speed, upAt)
		local seg, along, pos, dt, guard = 1, 0, path[1], 1 / 15, 0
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
	function D.trialPath(row)
		local route = {}
		for _, q in row.route do
			table.insert(route, v3(q) + Y * 1.85)
		end
		local g = if row.closed == false then row.startGate else row.cps[#row.cps]
		local gp = v3(g.box.p) + Y * 1.85
		local gl = flat(v3(g.box.l)).Unit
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
	function D.rollUp(row)
		if not row.roll then
			return nil
		end
		local a, b = v3(row.cps[row.roll.from].box.p), v3(row.cps[row.roll.to].box.p)
		local d = (b - a)
		return function(pos)
			local t = (pos - a):Dot(d) / d:Dot(d)
			return if t > 0.35 and t < 0.65 then V3.new(0, -1, 0) else Y
		end
	end
	-- one jump from vIn studs/s through the client's LAUNCH push (g2_check's jump)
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
	function D.jump(p, row, vIn, push)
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
		W.ground = function(q)
			if landed or inLandXZ(row, q) then
				return if inLandXZ(row, q) then landTop else -1000
			end
			if not launched then
				return base.Y
			end
			return -1000
		end
		for _ = 1, 240 * 14 do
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
					tl = T + 1
				end
			elseif flying then
				vel -= Y * (G * dt)
			end
			pos += vel * dt
			local gy = W.ground(pos)
			if landed then
				if gy > -500 then
					pos = V3.new(pos.X, gy + 1.85, pos.Z)
					local sp = V3.new(vel.X, 0, vel.Z).Magnitude
					local dec = 65 * dt
					vel = if sp > dec then V3.new(vel.X, 0, vel.Z) * ((sp - dec) / sp) else V3.new(0, 0, 0)
				else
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
				local f = D.lastFinish(p)
				if f and #D.eventsOf(p, "start") > 0 then
					return f
				end
			end
		end
		for _ = 1, 15 * 6 do
			step(p, pos, look, nil, 1 / 15)
			local f = D.lastFinish(p)
			if f then
				return f
			end
		end
		return D.lastFinish(p)
	end
	function D.updraft(p, row, armed)
		local fan = v3(row.fan.c)
		local landTop = row.land.box.p[2] - row.land.size[2] / 2 + 1
		local landC = v3(row.land.box.p)
		W.ground = function(q)
			if flat(q - fan).Magnitude <= row.fan.r then
				return fan.Y
			end
			if Rules.inBox(row.land.box, { row.land.size[1], 1000, row.land.size[3] }, q) then
				return landTop
			end
			return -1000
		end
		local start = fan + Y * 1.85
		if armed then
			D.arm(p, row)
		end
		step(p, start, V3.new(0, 0, -1))
		step(p, start, V3.new(0, 0, -1))
		local path = { start, V3.new(fan.X, row.top + 8, fan.Z) }
		for k = 2, #row.rings do
			table.insert(path, v3(row.rings[k].c))
		end
		table.insert(path, V3.new(landC.X, landTop + 1.85, landC.Z))
		D.drive(p, path, 40)
		for _ = 1, 30 do
			step(p, V3.new(landC.X, landTop + 1.85, landC.Z), V3.new(0, 0, -1))
			if D.lastFinish(p) then
				break
			end
		end
		return D.lastFinish(p)
	end
	function D.zerog(p, row, armed)
		W.ground = function()
			return 0
		end
		local gp, gl = v3(row.gate.box.p) + Y * 1.85, flat(v3(row.gate.box.l)).Unit
		local path = { gp - gl * 30, gp + gl * 10 }
		for _, o in row.orbs do
			table.insert(path, v3(o))
		end
		if armed then
			D.arm(p, row)
		end
		D.drive(p, path, 30)
		return D.lastFinish(p)
	end
	function D.bowl(p, row, armed)
		W.ground = function()
			return 0
		end
		if armed then
			D.arm(p, row)
		end
		for roll = 1, 3 do
			local k = if roll == 3 then 2 else 1
			local Ln = row.lanes[k]
			local sp = v3(Ln.start.box.p) - Y * 2
			local sl = flat(v3(Ln.start.box.l)).Unit
			D.drive(p, { sp - sl * 20, sp + sl * 5, v3(Ln.deck.box.p) }, 70)
			for _ = 1, 15 * 4 do
				step(p, v3(Ln.deck.box.p), sl)
			end
			-- back behind the line (a backward crossing counts for nothing)
			D.drive(p, { v3(Ln.deck.box.p), sp + sl * 5, sp - sl * 30 }, 70)
		end
		for _ = 1, 15 * 3 do
			step(p, v3(row.lanes[1].start.box.p) - Y * 2 - flat(v3(row.lanes[1].start.box.l)).Unit * 30, V3.new(0, 0, -1))
		end
		return D.lastFinish(p)
	end
	return D
end

---------------------------------------------------------------------------------------------------------------------
-- A. the scenarios: the same in both worlds
---------------------------------------------------------------------------------------------------------------------
local KEEP_IDS = {} -- the places that stay, not golf (filled from the AFTER world's rows)
local function scenarios(W: any): { { name: string, log: string, result: string } }
	local D = drives(W)
	local A = W.Activities
	local out = {}
	local pid = 1000
	local function run(name: string, fn: () -> any)
		local start = #W.log + 1
		pid += 1
		local ok, res = pcall(fn, pid)
		local lines = {}
		for i = start, #W.log do
			table.insert(lines, W.log[i])
		end
		table.insert(out, { name = name, log = table.concat(lines, "\n"), result = if ok then ser(res) else "ERROR " .. tostring(res) })
	end
	for _, id in KEEP_IDS do
		local row = A.byId[id]
		if row.kind == "trial" then
			run(id .. " armed", function(n)
				local p = D.newRun(n)
				D.arm(p, row)
				D.drive(p, D.trialPath(row), 60, D.rollUp(row))
				return D.lastFinish(p)
			end)
			if row.roll then
				run(id .. " without the roll", function(n)
					local p = D.newRun(n)
					D.arm(p, row)
					D.drive(p, D.trialPath(row), 60, nil)
					return D.lastFinish(p)
				end)
			end
			run(id .. " unarmed", function(n)
				local p = D.newRun(n)
				D.drive(p, D.trialPath(row), 60, D.rollUp(row))
				return #W.events
			end)
		elseif row.kind == "pad" then
			for _, vIn in { 27, 35, 60, 100 } do
				run(("%s armed from %d"):format(id, vIn), function(n)
					local p = D.newRun(n)
					D.arm(p, row)
					return D.jump(p, row, vIn, true)
				end)
			end
			run(id .. " unarmed from 60", function(n)
				local p = D.newRun(n)
				D.jump(p, row, 60, true)
				return #W.events
			end)
			run(id .. " a car on the target too soon", function(n)
				local p = D.newRun(n)
				D.arm(p, row)
				local cf = W.Rules.cf(row.launch.box)
				local look = D.flat(cf.LookVector).Unit
				local base = D.v3(row.start.p) + Y * 1.85
				W.ground = function()
					return -1000
				end
				D.step(p, base - look * 3, look)
				D.step(p, base + look * 3, look)
				D.step(p, base + look * 8 + Y * 10, look)
				W.ground = function()
					return row.target.c[2]
				end
				D.step(p, D.v3(row.target.c) + Y * 1.85, look, nil, 0.2)
				return D.lastFinish(p)
			end)
		elseif row.kind == "updraft" then
			run(id .. " armed", function(n)
				return D.updraft(D.newRun(n), row, true)
			end)
			run(id .. " unarmed", function(n)
				D.updraft(D.newRun(n), row, false)
				return #W.events
			end)
			run(id .. " across the fan", function(n)
				local p = D.newRun(n)
				D.arm(p, row)
				local fan = D.v3(row.fan.c)
				W.ground = function()
					return fan.Y
				end
				local start = fan + Y * 1.85
				D.drive(p, { start - V3.new(60, 0, 0), start, start + V3.new(200, 0, 0) }, 40)
				for _ = 1, 60 do
					D.step(p, start + V3.new(200, 0, 0), V3.new(1, 0, 0))
				end
				return D.lastFinish(p)
			end)
		elseif row.kind == "orbs" then
			run(id .. " armed", function(n)
				return D.zerog(D.newRun(n), row, true)
			end)
			run(id .. " unarmed", function(n)
				D.zerog(D.newRun(n), row, false)
				return #W.events
			end)
			run(id .. " leaves the dome", function(n)
				local p = D.newRun(n)
				local gp, gl = D.v3(row.gate.box.p) + Y * 1.85, D.flat(D.v3(row.gate.box.l)).Unit
				D.arm(p, row)
				D.drive(p, { gp - gl * 30, gp + gl * 10, D.v3(row.orbs[1]), D.v3(row.orbs[1]) - gl * 300 }, 40)
				for _ = 1, 30 do
					D.step(p, gp - gl * 300, gl)
				end
				return D.lastFinish(p)
			end)
		elseif row.kind == "bowl" then
			run(id .. " armed: three rolls", function(n)
				return D.bowl(D.newRun(n), row, true)
			end)
			run(id .. " unarmed", function(n)
				D.bowl(D.newRun(n), row, false)
				return #W.events
			end)
		end
	end
	-- the trial refusals and the arming rules (the first circuit)
	local circ
	for _, id in KEEP_IDS do
		local r = A.byId[id]
		if r.kind == "trial" and r.closed ~= false then
			circ = r
			break
		end
	end
	local path = D.trialPath(circ)
	run("refusal: off the route", function(n)
		local p = D.newRun(n)
		D.arm(p, circ)
		D.drive(p, { path[1], path[2], path[3] }, 60)
		for _ = 1, 20 do
			D.step(p, path[3] + V3.new(500, 0, 0), V3.new(1, 0, 0))
		end
		return D.lastFinish(p)
	end)
	run("refusal: the clock", function(n)
		local p = D.newRun(n)
		D.arm(p, circ)
		D.drive(p, { path[1], path[2], path[3] }, 60)
		for _ = 1, (circ.maxTime + 2) * 15 do
			D.step(p, path[3], V3.new(0, 0, -1))
		end
		return D.lastFinish(p)
	end)
	run("refusal: a skipped gate", function(n)
		local p = D.newRun(n)
		D.arm(p, circ)
		D.drive(p, { path[1], path[2], path[3] }, 60)
		local g2 = circ.cps[2]
		local gp, gl = D.v3(g2.box.p) + Y * 1.85, D.flat(D.v3(g2.box.l)).Unit
		D.drive(p, { path[3], gp - gl * 20, gp + gl * 20 }, 60)
		return D.lastFinish(p)
	end)
	run("refusal: a chase refuses arming (the notice)", function(n)
		local p = D.newRun(n)
		p:SetAttribute("Heat", 2)
		D.arm(p, circ)
		D.drive(p, { path[1], path[2], path[3] }, 60)
		return #W.events
	end)
	run("refusal: a race refuses arming", function(n)
		local p = D.newRun(n)
		W.racing = true
		D.arm(p, circ)
		W.racing = false
		return p:GetAttribute("ActivityArmed")
	end)
	run("arming: lapses 20 s after leaving the pad", function(n)
		local p = D.newRun(n)
		D.arm(p, circ)
		local off = D.v3(circ.pad.p) + V3.new(0, 1.8, 40)
		for _ = 1, 15 * 22 do
			D.step(p, off, V3.new(0, 0, -1))
		end
		return p:GetAttribute("ActivityArmed")
	end)
	run("arming: a second stop on the pad drops it", function(n)
		local p = D.newRun(n)
		D.arm(p, circ)
		local off = D.v3(circ.pad.p) + V3.new(0, 1.8, 40)
		for _ = 1, 10 do
			D.step(p, off, V3.new(0, 0, -1))
		end
		D.arm(p, circ)
		return p:GetAttribute("ActivityArmed")
	end)
	run("a client's report during a run (golf's words): nothing", function(n)
		local p = D.newRun(n)
		D.arm(p, circ)
		D.drive(p, { path[1], path[2], path[3] }, 60)
		local h = W.handlers.ActivityReport
		for _, what in { "stroke", "out", "holed", "pins" } do
			h(p, what, { hole = 1, at = path[3], t = W.clock, roll = 1, down = 10 })
			D.step(p, path[3], V3.new(0, 0, -1))
		end
		return #W.events
	end)
	run("boards: every remaining place", function(n)
		local p = D.newRun(n)
		local res = {}
		for _, id in KEEP_IDS do
			res[id] = W.handlers.ActivityBoard(p, id)
		end
		return res
	end)
	run("sanitize: stored rubbish comes back bounded", function()
		return W.AS.sanitize({ best = { PAD_MESA = 3, GOLF_UPLAND = 4, TT_MUDLARK = 50.5, [5] = 1 }, runs = { PAD_MESA = 2.7 }, first = { PAD_MESA = true, x = 1 },
			farm = { TT_MUDLARK = { n = 3, t = 5 } }, hour = { t = 10, paid = 9e9 } })
	end)
	-- the rules on every remaining row (pay, shares, the darts, a box)
	run("rules: pay and shares on every remaining row", function()
		local res = {}
		local R = W.Rules
		for _, id in KEEP_IDS do
			local row = A.byId[id]
			for _, result in { { ok = true, time = 30, got = 8, pins = 17, points = 75, rings = 3, landed = true }, { ok = true, time = 300, got = 2, pins = 0, points = 10, landed = false }, { ok = false } } do
				local rec = W.AS.sanitize(nil)
				local cash, _, first = R.pay(row, result, rec, 5000)
				local key, share = R.payBase(row, result)
				table.insert(res, { id = id, cash = cash, first = first, key = key, share = share })
			end
		end
		return res
	end)
	return out
end

---------------------------------------------------------------------------------------------------------------------
-- run both worlds
---------------------------------------------------------------------------------------------------------------------
local BEFORE = newWorld("BEFORE")
local AFTER = newWorld("AFTER")
for _, row in AFTER.Activities.Places do
	if row.kind ~= "golf" then
		table.insert(KEEP_IDS, row.id)
	end
end
check("AFTER: 15 rows", #AFTER.Activities.Places == 15, tostring(#AFTER.Activities.Places))
check("AFTER: 14 places that are not golf, all in BEFORE", #KEEP_IDS == 14 and (function()
	for _, id in KEEP_IDS do
		if not BEFORE.Activities.byId[id] then
			return false
		end
	end
	return true
end)())
check("BEFORE: 25 rows", #BEFORE.Activities.Places == 25)
for _, id in TEN do
	check(id .. ": no row AFTER (byId)", AFTER.Activities.byId[id] == nil and BEFORE.Activities.byId[id] ~= nil)
end
check("AFTER: golf's row has no START pad", AFTER.Activities.byId.GOLF_UPLAND and AFTER.Activities.byId.GOLF_UPLAND.pad == nil)
check("AFTER: no golf pay, golf numbers are the balls'", AFTER.Activities.Pay.Run.golf == nil and AFTER.Activities.Kinds.golf.Tick ~= nil and AFTER.Activities.Kinds.golf.MaxStrokes == nil)
do
	-- every Kinds table but golf, every Pay number but golf's, Arm: the same
	local same = ser(AFTER.Activities.Arm) == ser(BEFORE.Activities.Arm)
	for _, k in { "trial", "bowl", "pad", "updraft", "orbs" } do
		same = same and ser(AFTER.Activities.Kinds[k]) == ser(BEFORE.Activities.Kinds[k])
	end
	local pa, pb = table.clone(AFTER.Activities.Pay), table.clone(BEFORE.Activities.Pay)
	pa.Run, pb.Run = table.clone(pa.Run), table.clone(pb.Run)
	pb.Run.golf = nil
	check("Arm, Kinds (but golf) and Pay (but golf's Run) unchanged", same and ser(pa) == ser(pb))
end

local SB, SA = scenarios(BEFORE), scenarios(AFTER)
check("the same scenarios in both worlds", #SB == #SA and #SA > 40, ("%d / %d"):format(#SB, #SA))
local identical, finished, paid = 0, 0, 0
for i, a in SA do
	local b = SB[i]
	local same = b ~= nil and a.name == b.name and a.log == b.log and a.result == b.result
	if same then
		identical += 1
	end
	check("A " .. a.name .. ": the same calls and results before and after", same, if b and a.result ~= b.result then ("after %s | before %s"):format(string.sub(a.result, 1, 160), string.sub(b.result, 1, 160)) elseif b then (function()
		-- the first differing line
		local la, lb = string.split(a.log, "\n"), string.split(b.log, "\n")
		for k = 1, math.max(#la, #lb) do
			if la[k] ~= lb[k] then
				return ("line %d: after %s | before %s"):format(k, tostring(la[k]), tostring(lb[k]))
			end
		end
		return "?"
	end)() else "missing")
	check("A " .. a.name .. ": no error", string.sub(a.result, 1, 5) ~= "ERROR", a.result)
	if string.find(a.result, "ok=true", 1, true) then
		finished += 1
	end
	if string.find(a.log, " cash P", 1, true) then
		paid += 1
	end
end
note(("A: %d scenarios, %d identical before / after (events, attributes, notices, cash, refills, warnings, the result); %d ended in a finished run, %d paid"):format(#SA, identical, finished, paid))
-- the drives must mean something: every armed run of a trial / the cannon from 60 / an updraft / ZERO-G / the bowl finished ok
for _, s in SA do
	if string.find(s.name, " armed$") or (string.find(s.name, "armed from 60") and not string.find(s.name, "unarmed")) or string.find(s.name, "armed: three rolls") then
		check("A " .. s.name .. ": the run finished (the drive is a real one)", string.find(s.result, "ok=true", 1, true) ~= nil, string.sub(s.result, 1, 200))
	end
	if string.find(s.name, " unarmed") then
		check("A " .. s.name .. ": nothing started", not string.find(s.log, "start", 1, true), string.sub(s.log, 1, 200))
	end
end
check("A: no warning from any module in either world's scenarios", #BEFORE.warns == 0 and #AFTER.warns == 0, table.concat(AFTER.warns, " | ") .. " || " .. table.concat(BEFORE.warns, " | "))

---------------------------------------------------------------------------------------------------------------------
-- B. the ten and golf's run are gone (AFTER); the same stops BEFORE arm (the test bites)
---------------------------------------------------------------------------------------------------------------------
do
	local DA, DB = drives(AFTER), drives(BEFORE)
	local stops = {}
	for _, id in TEN do
		table.insert(stops, { id = id, at = BEFORE.Rules.v3(BEFORE.Activities.byId[id].pad.p) })
	end
	table.insert(stops, { id = "GOLF_UPLAND", at = BEFORE.Rules.v3(BEFORE.Activities.byId.GOLF_UPLAND.pad.p) })
	local armedBefore = 0
	for i, s in stops do
		local pa = DA.newRun(7000 + i)
		local logStart = #AFTER.log + 1
		local ev0, no0, w0 = #AFTER.events, #AFTER.notices, #AFTER.warns
		DA.stopAt(pa, s.at)
		local attrs = 0
		for k = logStart, #AFTER.log do
			if string.find(AFTER.log[k], "attr P", 1, true) then
				attrs += 1
			end
		end
		check(("B %s: a stop on its old START pad arms nothing, sends nothing, sets nothing, tells nothing"):format(s.id),
			pa:GetAttribute("ActivityArmed") == nil and pa:GetAttribute("ActivityArm") == nil and #AFTER.events == ev0 and #AFTER.notices == no0 and #AFTER.warns == w0 and attrs == 0)
		local pb = DB.newRun(7000 + i)
		DB.stopAt(pb, s.at)
		if pb:GetAttribute("ActivityArmed") == s.id then
			armedBefore += 1
		end
	end
	check("B BEFORE: the same stops armed all eleven (the test bites)", armedBefore == #stops, tostring(armedBefore))
	-- over the plates at 60, unarmed and "armed" (no row: nothing can arm): nothing
	local ev0, w0 = #AFTER.events, #AFTER.warns
	for i, id in TEN do
		local row = BEFORE.Activities.byId[id]
		local p = DA.newRun(7100 + i)
		DA.jump(p, row, 60, true)
	end
	check("B: driving over the ten plates starts nothing, no event, no warning", #AFTER.events == ev0 and #AFTER.warns == w0)
	-- their boards, a golf board, a golf report
	local p = DA.newRun(7200)
	local allOff = true
	for _, id in TEN do
		local r = AFTER.handlers.ActivityBoard(p, id)
		allOff = allOff and type(r) == "table" and r.ok == false
	end
	check("B: a removed place's board answers { ok = false }", allOff)
	local ev1 = #AFTER.events
	for _, what in { "stroke", "out", "holed" } do
		AFTER.handlers.ActivityReport(p, what, { hole = 1, at = V3.new(0, 0, 0), t = AFTER.clock })
	end
	check("B: a client's golf report outside a run does nothing", #AFTER.events == ev1 and #AFTER.warns == w0)
	-- the judges: no "golf" judge; golf is never started (its tee crossed slowly by an "armed" car: there is no arming)
	local golf = AFTER.Activities.byId.GOLF_UPLAND
	local tee = AFTER.Rules.v3(golf.holes[1].tee) + V3.new(0, -2, 6)
	for _ = 1, 30 do
		DA.step(p, tee, V3.new(0, 0, -1))
	end
	check("B: a car stopped on golf's first tee starts nothing", #AFTER.events == ev1 and p:GetAttribute("Activity") == nil)
end

---------------------------------------------------------------------------------------------------------------------
-- C. the golf balls (AFTER)
---------------------------------------------------------------------------------------------------------------------
do
	local W = AFTER
	local G = W.Golf
	local K = W.Activities.Kinds.golf
	local row = W.Activities.byId.GOLF_UPLAND
	local Rules = W.Rules
	local balls = G._balls()
	local top = W.world:FindFirstChild("ActivityBalls")
	local folder = top and top:FindFirstChild("GOLF_UPLAND")
	check("C: one folder workspace.ActivityBalls.GOLF_UPLAND, one ball a hole (3)", folder ~= nil and #folder:GetChildren() == #row.holes and #balls == #row.holes)
	local propsOk = true
	for _, b in balls do
		local body = b.it.body
		propsOk = propsOk and body.Name == "Ball" and body.Shape == "PartType.Ball" and body.CanCollide == true and body.CanTouch == false and body.CanQuery == false
			and b.it.band.CanCollide == false and b.it.band.Massless == true and b.it.model.PrimaryPart == body and b.it.model.ModelStreamingMode == "ModelStreamingMode.Atomic"
		local brake = body:FindFirstChild("Brake")
		propsOk = propsOk and brake ~= nil and (function()
			for _, c in body:GetChildren() do
				if c.ClassName == "AngularVelocity" then
					return c.MaxTorque == K.Ball.Brake and c.Attachment0 ~= nil
				end
			end
			return false
		end)()
	end
	check("C: each ball a Model (PrimaryPart the ball, Atomic): ball collides, no touch / query; band massless, no collision; a brake", propsOk)
	-- by now (the scenarios ran long) every ball is loose on its tee, owned by auto
	local function atSpot(b)
		return (b.it.body.CFrame.Position - b.spot).Magnitude < 1e-3
	end
	-- (section B left a player stopped on hole 1's tee: those balls are his; he leaves the server now)
	W.Players.list = {}
	W.advance(1)
	local allLoose = true
	for _, b in balls do
		allLoose = allLoose and not b.it.body.Anchored and not b.anchored and atSpot(b) and b.owner == "auto"
	end
	check("C: the balls loose on their tees; the last player gone: every one back to auto", allLoose)
	local calls0, reads0 = #W.calls, W.posReads
	W.advance(30)
	check("C: nobody in range for 30 s: no engine call, no ball read", #W.calls == calls0 and W.posReads == reads0, ("%d calls, %d reads"):format(#W.calls - calls0, W.posReads - reads0))
	-- players near the course
	local P1, P2 = W.newPlayer(9001), W.newPlayer(9002)
	W.Players.list = { P1, P2 }
	local b1 = balls[1]
	W.bodies[P1] = { Position = b1.spot + V3.new(60, 0, 0) }
	W.bodies[P2] = { Position = b1.spot + V3.new(1000, 0, 0) }
	W.advance(0.3)
	local function lastOwner(b)
		for i = #W.calls, 1, -1 do
			if W.calls[i].part == b.it.body then
				return W.calls[i].who
			end
		end
		return nil
	end
	check("C: ownership to the nearest player within Own of a ball", lastOwner(b1) == P1, tostring(lastOwner(b1)))
	local n1 = #W.calls
	W.advance(2)
	check("C: kept while nothing changes (no repeated engine calls)", #W.calls == n1)
	W.bodies[P2] = { Position = b1.spot + V3.new(10, 0, 0) }
	W.advance(0.2)
	check("C: a nearer player by more than Swap takes it", lastOwner(b1) == P2)
	W.bodies[P2] = { Position = b1.spot + V3.new(50, 0, 0) }
	W.advance(0.2)
	check("C: a few studs farther away keeps it (no flapping)", lastOwner(b1) == P2)
	W.bodies[P1] = { Position = b1.spot + V3.new(3000, 0, 0) }
	W.bodies[P2] = { Position = b1.spot + V3.new(3000, 0, 0) }
	W.advance(0.3)
	local backAuto = true
	for _, b in balls do
		if b.owner ~= nil and b.owner ~= "auto" then
			backAuto = false
		end
	end
	check("C: everyone gone beyond Look: every ball back to auto", backAuto and lastOwner(b1) == "auto")
	check("C: never an engine call on an anchored ball", W.anchoredCalls == 0, tostring(W.anchoredCalls))
	-- a goal: the ball pushed down into hole 2's cup, with P1 at the green (near), P2 far
	local function cupOf(j)
		return Rules.v3(row.holes[j].cup.c)
	end
	local R = (row.ball or 8) / 2
	W.bodies[P1] = { Position = cupOf(2) + V3.new(30, 0, 0) }
	W.bodies[P2] = { Position = cupOf(2) + V3.new(K.Fx.Range + 200, 0, 0) }
	W.advance(0.3)
	local lists0, cash0, ds0 = #W.lists, #W.cash, W.dsCalls
	local goals0 = G.goals
	b1.it.body.CFrame = CF.new(cupOf(2) + V3.new(1, R + 0.02, -2)) -- (resting on the cup's floor)
	W.advance(K.Tick * 1.5)
	check("C: a ball down in a cup: one goal, at once", G.goals == goals0 + 1 and #W.lists == lists0 + 1, ("%d goals"):format(G.goals - goals0))
	local ev = W.lists[#W.lists]
	check("C: the goal's word: Activity \"goal\" { id, hole, at = the cup } to the near player only", ev and ev.name == "Activity" and ev.kind == "goal"
		and ev.data.id == "GOLF_UPLAND" and ev.data.hole == 2 and typeof(ev.data.at) == "Vector3" and (ev.data.at - cupOf(2)).Magnitude < 1e-3
		and #ev.ids == 1 and ev.ids[1] == 9001, ev and ser(ev) or "none")
	check("C: the scored ball held anchored, hidden and not solid in the cup", b1.it.body.Anchored == true and b1.it.body.Transparency == 1 and b1.it.band.Transparency == 1 and b1.it.body.CanCollide == false)
	W.advance(K.Hold - K.Tick * 2)
	check("C: no second goal while it is held", G.goals == goals0 + 1 and #W.lists == lists0 + 1)
	W.advance(K.Tick * 2 + 0.01)
	check("C: after Hold: on its tee, seen, solid, anchored", atSpot(b1) and b1.it.body.Transparency == 0 and b1.it.body.CanCollide == true and b1.it.body.Anchored == true)
	W.advance(K.Loose + K.Tick * 2)
	check(("C: loose on its tee within the reset time (Hold %.1f + Loose %.1f + a tick)"):format(K.Hold, K.Loose), not b1.it.body.Anchored and atSpot(b1))
	W.advance(3)
	check("C: exactly one goal event in all", G.goals == goals0 + 1 and #W.lists == lists0 + 1)
	check("C: no pay, no profile read or write, for the goal", #W.cash == cash0 and W.dsCalls == ds0)
	-- a ball on the green over the cup (rolling across it on the green's level): no goal
	local b2 = balls[2]
	W.bodies[P1] = { Position = b2.spot + V3.new(20, 0, 0) }
	W.advance(0.3)
	local h3 = row.holes[3]
	b2.it.body.CFrame = CF.new(Rules.v3(h3.cup.c) * V3.new(1, 0, 1) + V3.new(0, h3.cup.top + R, 0))
	W.advance(K.Tick * 3)
	check("C: a ball over the cup on the green's level is no goal", G.goals == goals0 + 1)
	-- off the course
	local backs = table.clone(G.backs)
	b2.it.body.CFrame = CF.new(b2.spot + V3.new(0, 0, -600))
	W.advance(K.Tick * 1.5)
	check("C: off the course: back on its tee at once, no goal", atSpot(b2) and b2.it.body.Anchored and G.backs.off == backs.off + 1 and G.goals == goals0 + 1)
	W.advance(K.Loose + K.Tick * 2)
	-- fallen
	b2.it.body.CFrame = CF.new(b2.spot + V3.new(0, -(K.Fall + 5), 0))
	W.advance(K.Tick * 1.5)
	check("C: fallen under its tee: back, no goal", atSpot(b2) and G.backs.fall == backs.fall + 1 and G.goals == goals0 + 1)
	W.advance(K.Loose + K.Tick * 2)
	-- destroyed (under the map: the engine destroyed it)
	local old = b2.it.model
	b2.it.body.Parent = nil
	b2.it.band.Parent = nil
	W.advance(K.Tick * 1.5)
	check("C: destroyed: made again on its tee, no goal", b2.it.model ~= old and b2.it.model.Parent == folder and atSpot(b2) and G.backs.gone == backs.gone + 1 and G.goals == goals0 + 1)
	W.advance(K.Loose + K.Tick * 2)
	-- abandoned: knocked 40 studs along its fairway, the player 120 away (in range of the course, not of the ball)
	local away = b2.spot + V3.new(0, 0, 0) + (Rules.v3(row.holes[2].cup.c) - b2.spot) * V3.new(1, 0, 1) * 0.3
	b2.it.body.CFrame = CF.new(away)
	W.bodies[P1] = { Position = away + V3.new(120, 0, 0) }
	W.advance(K.Abandon - 1)
	check("C: away from its tee with nobody near: still there before Abandon s", (b2.it.body.CFrame.Position - away).Magnitude < 1e-3)
	W.advance(2)
	check("C: ... back on its tee after Abandon s, no goal", atSpot(b2) and G.backs.abandoned == backs.abandoned + 1 and G.goals == goals0 + 1)
	W.advance(K.Loose + K.Tick * 2)
	-- in play: a player near the ball, it stays where it is
	b2.it.body.CFrame = CF.new(away)
	W.bodies[P1] = { Position = away + V3.new(20, 0, 0) }
	W.advance(K.Abandon + 5)
	check("C: a ball away from its tee with a player near it stays in play", (b2.it.body.CFrame.Position - away).Magnitude < 1e-3)
	-- the player sits on the tee while a ball is put back: it waits anchored, loose once the tee is clear
	local b3 = balls[3]
	W.bodies[P1] = { Position = b3.spot + V3.new(3, 0, 0) }
	b3.it.body.CFrame = CF.new(b3.spot + V3.new(0, 0, -600))
	W.advance(1)
	check("C: a car on the tee: the ball put back waits anchored", atSpot(b3) and b3.it.body.Anchored)
	W.bodies[P1] = { Position = b3.spot + V3.new(40, 0, 0) }
	W.advance(0.3)
	check("C: ... loose once the tee is clear", not b3.it.body.Anchored)
	check("C: never an engine call on an anchored ball (all of C)", W.anchoredCalls == 0, tostring(W.anchoredCalls))
	check("C: no pay at all from golf, no golf event to any one player", (function()
		for _, e in W.events do
			if e.data and e.data.id == "GOLF_UPLAND" then
				return false
			end
		end
		return #W.cash == cash0
	end)())
	check("C: no warning from the balls", #W.warns == 0, table.concat(W.warns, " | "))
	note(("C: goals %d; backs: goal %d, off %d, fall %d, gone %d, abandoned %d"):format(G.goals, G.backs.goal, G.backs.off, G.backs.fall, G.backs.gone, G.backs.abandoned))
	-- the remote a client could use: ActivityReport goes to a run's judge only; no judge takes a report; golf is no run
	local h = W.handlers.ActivityReport
	local before = #W.lists + #W.events + #W.cash
	h(P1, "goal", { id = "GOLF_UPLAND", hole = 1 })
	h(P1, "holed", { hole = 1, at = cupOf(1), t = W.clock })
	check("C: no remote makes a goal or pays (ActivityReport with goal / holed: nothing)", #W.lists + #W.events + #W.cash == before)
end

---------------------------------------------------------------------------------------------------------------------
-- D. the client: the staged ActivityController on a fake client, and the effect alone
---------------------------------------------------------------------------------------------------------------------
do
	local W = newWorld("AFTER") -- (a fresh copy of the shared modules for the client)
	local made = {}
	local function cInst(class)
		local o = W.newInst(class)
		table.insert(made, o)
		return o
	end
	local camera = { CFrame = CF.new(0, 0, 0) }
	local fakeWS
	local explosions = {}
	local hud = { shown = 0, hidden = 0, pulses = 0, results = 0 }
	local ActivityHud = {
		show = function()
			hud.shown += 1
		end,
		hide = function()
			hud.hidden += 1
		end,
		pulse = function()
			hud.pulses += 1
		end,
		result = function()
			hud.results += 1
		end,
	}
	local lp = W.newPlayer(1)
	local listeners = {}
	local NetC = {
		listen = function(name, fn)
			listeners[name] = fn
			return { Disconnect = function() end }
		end,
		invoke = function()
			return { ok = false }
		end,
		send = function() end,
	}
	local SharedPath = ST .. "Shared/"
	local files = {
		Activities = SharedPath .. "Activities.lua",
		ActivityRules = SharedPath .. "ActivityRules.lua",
		["ActivityKinds/Golf"] = SharedPath .. "ActivityKinds/Golf.lua",
		["ActivityKinds/Holo"] = SRC .. "Shared/ActivityKinds/Holo.lua",
		["Race/RaceUIConfig"] = SRC .. "Shared/Race/RaceUIConfig.lua",
	}
	local cache = {}
	local cnode
	local function cEnv(n)
		return setmetatable({
			script = n,
			game = {
				GetService = function(_, name)
					if name == "Players" then
						return { LocalPlayer = lp, GetPlayers = function()
							return { lp }
						end }
					elseif name == "ReplicatedStorage" then
						return cnode("RS")
					elseif name == "RunService" then
						return { Heartbeat = W.signal(), RenderStepped = W.signal() }
					elseif name == "CollectionService" then
						return { GetTagged = function()
							return {}
						end, GetInstanceAddedSignal = function()
							return W.signal()
						end, GetInstanceRemovedSignal = function()
							return W.signal()
						end }
					end
					return setmetatable({}, { __index = function()
						return function() end
					end })
				end,
			},
			workspace = fakeWS,
			Enum = setmetatable({}, { __index = function(_, k)
				return setmetatable({}, { __index = function(_, k2)
					return k .. "." .. k2
				end })
			end }),
			Vector3 = Vector3,
			CFrame = CFrame,
			Color3 = roblox.Color3,
			Vector2 = roblox.Vector2,
			UDim2 = roblox.UDim2,
			UDim = roblox.UDim,
			Instance = { new = function(class)
				local o = cInst(class)
				if class == "Explosion" then
					table.insert(explosions, o)
				end
				return o
			end },
			PhysicalProperties = { new = function(...)
				return { ... }
			end },
			ColorSequence = { new = function(...)
				return { ... }
			end },
			NumberSequence = { new = function(...)
				return { ... }
			end },
			NumberSequenceKeypoint = { new = function(...)
				return { ... }
			end },
			NumberRange = { new = function(...)
				return { ... }
			end },
			RaycastParams = { new = function()
				return {}
			end },
			task = task,
			warn = function(...)
				table.insert(W.warns, table.concat({ ... }, " "))
			end,
			require = function(m)
				return cnode.req(m)
			end,
		}, { __index = _G })
	end
	fakeWS = setmetatable({ CurrentCamera = camera }, { __index = function(_, k)
		if k == "FindFirstChild" then
			return function()
				return nil
			end
		elseif k == "GetServerTimeNow" then
			return function()
				return W.clock
			end
		end
		return nil
	end })
	local nodes = {}
	cnode = setmetatable({}, { __call = function(_, path)
		if nodes[path] then
			return nodes[path]
		end
		local n = { path = path, Name = string.match(path, "([^/]+)$") }
		function n:WaitForChild(name)
			return cnode(path .. "/" .. name)
		end
		function n:FindFirstChild(name)
			return cnode(path .. "/" .. name)
		end
		n.Parent = nil
		nodes[path] = n
		return n
	end })
	cnode.req = function(n)
		local path = n.path
		if cache[path] then
			return cache[path]
		end
		local v
		if path == "RS/Shared/Net" then
			v = NetC
		elseif path == "CTRL/UI/ActivityHud" then
			v = ActivityHud
		else
			local rel = string.match(path, "^RS/Shared/(.+)$")
			local file = (rel and files[rel]) or (path == "CTRL/Controllers/ActivityController" and ST .. "Client/Controllers/ActivityController.lua") or nil
			assert(file, "client: no module " .. path)
			local src = string.gsub(fs.readFile(file), "\r", "")
			v = luau.load(src, { debugName = "client:" .. path, environment = cEnv(n) })()
		end
		cache[path] = v
		return v
	end
	-- the tree: RS/Shared/..., CTRL/Controllers/ActivityController (script.Parent.Parent = CTRL; CTRL/UI)
	local ctl = cnode("CTRL/Controllers/ActivityController")
	ctl.Parent = cnode("CTRL/Controllers")
	cnode("CTRL/Controllers").Parent = cnode("CTRL")
	for rel in files do
		local n = cnode("RS/Shared/" .. rel)
		local parentPath = string.match("RS/Shared/" .. rel, "^(.*)/[^/]+$")
		n.Parent = cnode(parentPath)
	end
	cnode("RS/Shared/ActivityKinds").Parent = cnode("RS/Shared")
	local ok, AC = pcall(cnode.req, ctl)
	check("D: the staged ActivityController loads on a fake client", ok, tostring(AC))
	if ok then
		AC:Init()
		local okS, errS = pcall(function()
			AC:Start()
		end)
		check("D: Start runs", okS, tostring(errS))
		local A = cnode.req(cnode("RS/Shared/Activities"))
		local golf = A.byId.GOLF_UPLAND
		local cup = A.byId.GOLF_UPLAND and V3.new(golf.holes[1].cup.c[1], golf.holes[1].cup.c[2], golf.holes[1].cup.c[3])
		local fire = listeners.Activity
		check("D: it listens to the server's Activity event", type(fire) == "function")
		camera.CFrame = CF.new(cup + V3.new(0, 40, 80))
		local fx0 = #W.fxLog
		fire("goal", { id = "GOLF_UPLAND", hole = 1, at = cup })
		local emits, plays = 0, 0
		for i = fx0 + 1, #W.fxLog do
			local e = W.fxLog[i]
			if e.what == "emit" then
				emits += 1
				check("D: a burst of Fx.Burst", e.n == A.Kinds.golf.Fx.Burst)
			elseif e.what == "play" then
				plays += 1
				check("D: the soccer goal's sound id", e.id == "rbxassetid://125811601210646")
			end
		end
		check("D: a goal near the camera: five confetti bursts and the sound, once", emits == 5 and plays == 1, ("%d bursts, %d sounds"):format(emits, plays))
		check("D: one explosion that pushes nothing and breaks nothing", #explosions == 1 and explosions[1].BlastPressure == 0 and explosions[1].DestroyJointRadiusPercent == 0
			and explosions[1].ExplosionType == "ExplosionType.NoCraters")
		local leftOn, lights, neon, fxParts = 0, 0, 0, 0
		for _, o in made do
			if o.ClassName == "ParticleEmitter" and o.Enabled ~= false then
				leftOn += 1
			end
			if string.find(o.ClassName, "Light") then
				lights += 1
			end
			if o.Material == "Material.Neon" then
				neon += 1
			end
			if o.Name == "GolfGoalFx" then
				fxParts += 1
			end
		end
		check("D: no emitter left on, no light, no Neon", leftOn == 0 and lights == 0 and neon == 0, ("%d on, %d lights, %d neon"):format(leftOn, lights, neon))
		fire("goal", { id = "GOLF_UPLAND", hole = 2, at = cup })
		check("D: a second goal reuses the one effect part (pooled)", fxParts == 1 and (function()
			local n = 0
			for _, o in made do
				if o.Name == "GolfGoalFx" then
					n += 1
				end
			end
			return n == 1
		end)())
		local fx1, ex1 = #W.fxLog, #explosions
		fire("goal", { id = "GOLF_UPLAND", hole = 1, at = "nowhere" })
		fire("goal", { id = "TT_MUDLARK", hole = 1, at = cup })
		fire("goal", { id = "PAD_MESA", hole = 1, at = cup })
		camera.CFrame = CF.new(cup + V3.new(5000, 0, 0))
		fire("goal", { id = "GOLF_UPLAND", hole = 1, at = cup })
		check("D: a bad goal (no Vector3, not golf, a removed id) or one far from the camera plays nothing", #W.fxLog == fx1 and #explosions == ex1)
		local shown0 = hud.shown
		fire("start", { id = "TT_MUDLARK", t0 = W.clock, kind = "trial" })
		check("D: a trial's start still shows the panel", hud.shown == shown0 + 1 and AC.debugRun() ~= nil and AC.debugRun().id == "TT_MUDLARK")
		fire("finish", { id = "TT_MUDLARK", ok = true, time = 30, cash = 250 })
		check("D: its finish shows the card", hud.results == 1)
		check("D: no warning on the client", #W.warns == 0, table.concat(W.warns, " | "))
	end
end

---------------------------------------------------------------------------------------------------------------------
print(("j3_check: %d passed, %d failed"):format(pass, fail))
for _, n in notes do
	print("  " .. n)
end
for i, f in fails do
	if i > 60 then
		print(("  ... %d more"):format(#fails - 60))
		break
	end
	print("FAIL " .. f)
end
process.exit(if fail > 0 then 1 else 0)
