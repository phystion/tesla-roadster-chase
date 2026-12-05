-- [UPDATE TREES\races\tools\server_race_sim.lua (server agent, 2026-11-06): the REAL RaceService, Lib/Race* and
-- Shared/Race/RaceConfig (read from races\src over HTTP) plus the REAL ChaseService (races\src) with the place's own Config /
-- ChaseConfig, on a fake world, fake players and a fake clock, in edit mode. Changes nothing in the place: every instance is
-- a Lua table, nothing is parented into the DataModel. Fakes: VehicleService (cars are a chassis that moves in straight lines
-- through the gates, teleports are instant + a 0.2 s wait, hold / release), CharacterService, ArrestService, DataService, Net,
-- PhysicsService. Tracks: 4 small fake ones (2 ground circuits, 2 sky sprints, stub TrackKit), or with kit = "real" the
-- place's RaceTracks (all 15) and TrackKit (resolve, crossedGate, inCatch; build runs for real into a Model outside the
-- DataModel, which is destroyed at once), both required from a CLONE of Shared (Parent nil: an edit-mode require of the
-- place's own modules can be a stale copy from before the last push). So it checks the rules (who is taken, the timing,
-- checkpoints, positions, respawns, pay, going home, police) and the track data, never how anything looks or drives.
-- Usage (execute_luau on races.rbxl only), a few scenarios per call (each call < ~20 s):
--   return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/server_race_sim.lua?x=" .. os.clock(), true))()({ kit = "real", only = { "schedule", "order" } })
-- Scenarios: notracks schedule nojoin rotation eligible overflow invites lobby order positions respawn finish rewards decay home
--   police leave twice ghost tracks. opts.names = { city = id, sky = id, city2 = id, sky2 = id } picks the tracks the
--   scenarios race on (real defaults CityDowntown / SkyHalo / CityPark / SkyForge); opts.tracks = { ids } limits "tracks".
return function(opts: any)
	opts = opts or {}
	local HS = game:GetService("HttpService")
	local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"
	local function fetch(path: string): string
		return (string.gsub(HS:GetAsync(BASE .. path .. "?x=" .. os.clock(), true), "\r", ""))
	end
	local SRC = {
		RaceConfig = fetch("src/ReplicatedStorage/Shared/Race/RaceConfig.lua"),
		RaceService = fetch("src/ServerScriptService/Services/RaceService.lua"),
		ChaseService = fetch("src/ServerScriptService/Services/ChaseService.lua"),
		RaceFlow = fetch("src/ServerScriptService/Lib/RaceFlow.lua"),
		RaceReferee = fetch("src/ServerScriptService/Lib/RaceReferee.lua"),
		RaceRig = fetch("src/ServerScriptService/Lib/RaceRig.lua"),
		RaceSchedule = fetch("src/ServerScriptService/Lib/RaceSchedule.lua"),
		RaceLobby = fetch("src/ServerScriptService/Lib/RaceLobby.lua"),
		RaceBoard = fetch("src/ServerScriptService/Lib/RaceBoard.lua"),
		RoutePaths = fetch("src/ReplicatedStorage/Shared/Race/RoutePaths.lua"), -- RaceReferee's ground route lines (main's off-route rule)
	}
	local REAL_SHARED = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
	local UP = Vector3.yAxis
	local RIDE = 1.85 + 0.4

	-- the fake tracks -----------------------------------------------------------------------------------------------
	local function cpAt(pos: Vector3, dir: Vector3, size: Vector3?): any
		local cf = CFrame.lookAt(pos, pos + dir)
		return { cf = cf, size = size or Vector3.new(46, 26, 10), respawn = cf * CFrame.new(0, 0, -14), style = "Gate" }
	end
	local function circuit(id: string, order: number, o: Vector3): any
		local grid = {}
		for i = 1, 8 do
			local x = if i % 2 == 1 then -6 else 6
			local p = o + Vector3.new(x, 0, -60 - 14 * math.floor((i - 1) / 2))
			grid[i] = CFrame.lookAt(p, p + Vector3.new(0, 0, 1))
		end
		local cps = {
			cpAt(o + Vector3.new(150, 0, 0), Vector3.new(1, 0, 0)),
			cpAt(o + Vector3.new(300, 0, -150), Vector3.new(0, 0, -1)),
			cpAt(o + Vector3.new(150, 0, -300), Vector3.new(-1, 0, 0)),
			cpAt(o + Vector3.new(0, 0, -40), Vector3.new(0, 0, 1)),
		}
		return {
			id = id, name = id, kind = "Ground", order = order, laps = 2, allowFly = false,
			res = { id = id, kind = "Ground", laps = 2, allowFly = false, grid = grid, cps = cps, catch = {}, length = 1200,
				bounds = { min = o + Vector3.new(-40, -20, -360), max = o + Vector3.new(340, 60, 40) }, focus = o },
			path = { o + Vector3.new(0, 0, 0), o + Vector3.new(300, 0, 0), o + Vector3.new(300, 0, -300), o + Vector3.new(0, 0, -300) },
		}
	end
	local function sprint(id: string, order: number, o: Vector3): any
		local grid = {}
		for i = 1, 8 do
			local p = o + Vector3.new(-30 - 14 * math.floor((i - 1) / 2), 0, if i % 2 == 1 then -6 else 6)
			grid[i] = CFrame.lookAt(p, p + Vector3.new(1, 0, 0))
		end
		local cps = {
			cpAt(o + Vector3.new(200, 0, 0), Vector3.new(1, 0, 0)),
			cpAt(o + Vector3.new(400, 0, 0), Vector3.new(1, 0, 0)),
			cpAt(o + Vector3.new(600, 0, 0), Vector3.new(1, 0, 0)),
		}
		return {
			id = id, name = id, kind = "Sky", order = order, laps = 1, allowFly = true,
			res = { id = id, kind = "Sky", laps = 1, allowFly = true, grid = grid, cps = cps, length = 600, killY = o.Y - 150,
				catch = { { cf = CFrame.new(o + Vector3.new(300, -100, 0)), size = Vector3.new(800, 4, 200) } },
				bounds = { min = o + Vector3.new(-100, -110, -100), max = o + Vector3.new(700, 30, 100) }, focus = o },
			path = { o + Vector3.new(700, 0, 0) },
		}
	end
	local TRACKS = {
		sprint("SkyTest", 1, Vector3.new(0, 1000, 0)),
		circuit("CityTest", 2, Vector3.new(0, 0, 0)),
		sprint("SkyTwo", 3, Vector3.new(2000, 1000, 0)),
		circuit("CityTwo", 4, Vector3.new(2000, 0, 0)),
	}
	local BYID = {}
	for _, t in TRACKS do
		BYID[t.id] = t
	end
	local KIT: any = nil
	local RES: { [string]: any } = {}
	local NAME = { city = "CityTest", sky = "SkyTest", city2 = "CityTwo", sky2 = "SkyTwo" }
	if opts.kit == "real" then
		local clone = REAL_SHARED:Clone()
		local RT = require(clone:WaitForChild("Race"):WaitForChild("RaceTracks"))
		KIT = require(clone.Race:WaitForChild("TrackKit"))
		TRACKS = RT.all()
		BYID = {}
		for _, t in TRACKS do
			BYID[t.id] = t
			RES[t.id] = KIT.resolve(t)
		end
		NAME = { city = "CityDowntown", sky = "SkyHalo", city2 = "CityPark", sky2 = "SkyForge" }
	else
		for _, t in TRACKS do
			RES[t.id] = t.res
		end
	end
	for k, v in opts.names or {} do
		NAME[k] = v
	end

	local results = {}
	local passN, failN = 0, 0
	local function check(scen: string, name: string, ok: boolean, detail: any?)
		if ok then
			passN += 1
		else
			failN += 1
		end
		table.insert(results, (if ok then "PASS " else "FAIL ") .. scen .. ": " .. name .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
	end
	local function info(scen: string, text: string)
		table.insert(results, "INFO " .. scen .. ": " .. text)
	end

	-- the world -----------------------------------------------------------------------------------------------------
	local function newWorld(wo: any): any
		wo = wo or {}
		local w: any = { t = 1e6 + 450, msgs = {}, warns = {}, errors = {}, handlers = {}, cash = {}, teleports = {}, spawns = {}, builds = 0, destroys = 0, players = {} }
		local queue = {}
		local fakeOs = { clock = function() return w.t end, time = function() return math.floor(w.t) end }
		local fakeTask: any = {}
		local function report(co, e)
			table.insert(w.errors, tostring(e) .. " | " .. debug.traceback(co))
		end
		function fakeTask.spawn(f, ...)
			local co = coroutine.create(f)
			local ok, e = coroutine.resume(co, ...)
			if not ok then
				report(co, e)
			end
			return co
		end
		function fakeTask.delay(s, f, ...)
			table.insert(queue, { at = w.t + (s or 0), f = f, args = table.pack(...) })
		end
		function fakeTask.defer(f, ...)
			fakeTask.delay(0, f, ...)
		end
		function fakeTask.wait(s)
			table.insert(queue, { at = w.t + (s or 0), co = coroutine.running() })
			return coroutine.yield()
		end
		local function signal(): any
			local s: any = { conns = {} }
			function s:Connect(fn)
				local c = { fn = fn, Connected = true }
				table.insert(s.conns, c)
				function c:Disconnect()
					local i = table.find(s.conns, c)
					if i then
						table.remove(s.conns, i)
					end
				end
				return c
			end
			function s:Fire(...)
				for _, c in table.clone(s.conns) do
					fakeTask.spawn(c.fn, ...)
				end
			end
			return s
		end

		-- generic fake instances
		local function newInst(class: string, name: string?, props: any?): any
			local data: any = { ClassName = class, Name = name or class, __fake = true, _children = {} }
			local attrs = {}
			local o: any = {}
			local methods: any = {}
			function methods:GetAttribute(k) return attrs[k] end
			function methods:SetAttribute(k, v) attrs[k] = v end
			function methods:GetAttributes() return attrs end
			function methods:FindFirstChild(n)
				for _, c in data._children do
					if c.Name == n then
						return c
					end
				end
				return nil
			end
			methods.WaitForChild = methods.FindFirstChild
			function methods:FindFirstChildOfClass(c)
				for _, x in data._children do
					if x.ClassName == c then
						return x
					end
				end
				return nil
			end
			function methods:GetChildren() return table.clone(data._children) end
			function methods:GetDescendants()
				local out = {}
				local function rec(x)
					for _, c in x:GetChildren() do
						table.insert(out, c)
						rec(c)
					end
				end
				rec(o)
				return out
			end
			function methods:IsA(c) return c == class or c == "Instance" or (c == "BasePart" and (class == "Part" or class == "Seat")) end
			function methods:Destroy()
				if data.isTrack and not data.destroyed then
					w.destroys += 1
				end
				data.destroyed = true
				o.Parent = nil
				for _, c in table.clone(data._children) do
					c:Destroy()
				end
			end
			function methods:IsDescendantOf(x)
				local p = data.Parent
				while p do
					if p == x then
						return true
					end
					p = p.Parent
				end
				return false
			end
			setmetatable(o, {
				__index = function(_, k)
					local m = methods[k]
					if m ~= nil then
						return m
					end
					return data[k]
				end,
				__newindex = function(_, k, v)
					if k == "Parent" then
						local old = data.Parent
						if old then
							local list = old._children
							local i = table.find(list, o)
							if i then
								table.remove(list, i)
							end
						end
						data.Parent = v
						if v then
							table.insert(v._children, o)
						end
					elseif k == "CFrame" then
						data.CFrame = v
						data.Position = v.Position
					elseif k == "Position" then
						data.Position = v
						data.CFrame = CFrame.new(v) * (data.CFrame or CFrame.new()).Rotation
					else
						data[k] = v
					end
				end,
			})
			for k, v in props or {} do
				o[k] = v
			end
			return o
		end
		w.newInst = newInst
		local function fakeTypeof(v: any): string
			if type(v) == "table" and v.__fake == true then
				return "Instance"
			end
			return typeof(v)
		end

		-- services
		local Heartbeat = signal()
		local RunService = { Heartbeat = Heartbeat, IsStudio = function() return true end, IsServer = function() return true end, IsClient = function() return false end }
		local Players = newInst("Players", "Players")
		Players.PlayerAdded = signal()
		Players.PlayerRemoving = signal()
		Players.GetPlayers = function()
			local out = {}
			for _, p in w.players do
				if p.Parent then
					table.insert(out, p)
				end
			end
			return out
		end
		Players.GetPlayerByUserId = function(_, id)
			for _, p in w.players do
				if p.UserId == id and p.Parent then
					return p
				end
			end
			return nil
		end
		local groups = { "Default", "PlayerCars", "Police", "CarWheels", "RideAssist", "Characters", "Riders", "RampFace" }
		local coll: { [string]: boolean } = {}
		local function key(a, b)
			return if a < b then a .. "|" .. b else b .. "|" .. a
		end
		for _, pair in { { "PlayerCars", "PlayerCars" }, { "PlayerCars", "Characters" }, { "PlayerCars", "Riders" }, { "PlayerCars", "CarWheels" }, { "PlayerCars", "RideAssist" }, { "PlayerCars", "RampFace" } } do
			coll[key(pair[1], pair[2])] = false
		end
		local PhysicsService = {
			IsCollisionGroupRegistered = function(_, n) return table.find(groups, n) ~= nil end,
			RegisterCollisionGroup = function(_, n)
				if not table.find(groups, n) then
					table.insert(groups, n)
				end
			end,
			GetRegisteredCollisionGroups = function()
				local out = {}
				for _, g in groups do
					table.insert(out, { name = g })
				end
				return out
			end,
			CollisionGroupSetCollidable = function(_, a, b, v) coll[key(a, b)] = v end,
			CollisionGroupsAreCollidable = function(_, a, b)
				local v = coll[key(a, b)]
				return v ~= false
			end,
		}
		w.collidable = PhysicsService.CollisionGroupsAreCollidable
		local Workspace = newInst("Workspace", "Workspace")
		Workspace.GetServerTimeNow = function() return w.t end
		Workspace.FallenPartsDestroyHeight = -500
		local Rep = newInst("ReplicatedStorage", "ReplicatedStorage")
		local SSS = newInst("ServerScriptService", "ServerScriptService")
		local ServerStorage = newInst("ServerStorage", "ServerStorage")
		local services: any = { Players = Players, RunService = RunService, PhysicsService = PhysicsService, Workspace = Workspace, ReplicatedStorage = Rep, ServerScriptService = SSS, ServerStorage = ServerStorage, HttpService = HS }
		local fakeGame: any = { PlaceId = 0 } -- a local file: RaceBoard runs its memory board
		function fakeGame:GetService(n)
			return services[n] or error("sim: no fake service " .. tostring(n))
		end
		w.Rep, w.Workspace, w.Players = Rep, Workspace, Players

		-- module tree
		local function modObj(parent: any, name: string, how: any): any
			local m = newInst("ModuleScript", name, how)
			m.Parent = parent
			return m
		end
		local Shared = newInst("Folder", "Shared")
		Shared.Parent = Rep
		local RaceF = newInst("Folder", "Race")
		RaceF.Parent = Shared
		local Lib = newInst("Folder", "Lib")
		Lib.Parent = SSS
		local Services = newInst("Folder", "Services")
		Services.Parent = SSS

		local fakeInstance = {
			new = function(class: string)
				return newInst(class, class)
			end,
		}
		local fakeRequire
		local function load(obj: any): any
			if obj.cache ~= nil then
				return obj.cache
			end
			if obj.mod ~= nil then
				obj.cache = obj.mod
			elseif obj.real ~= nil then
				obj.cache = require(obj.real)
			else
				local fn, err = loadstring(obj.src, "=" .. obj.Name)
				assert(fn, err)
				local env = setmetatable({
					game = fakeGame, workspace = Workspace, script = obj, require = fakeRequire, task = fakeTask, os = fakeOs,
					Instance = fakeInstance, typeof = fakeTypeof,
					warn = function(...)
						local parts = {}
						for i = 1, select("#", ...) do
							table.insert(parts, tostring((select(i, ...))))
						end
						table.insert(w.warns, table.concat(parts, " "))
					end,
					print = function() end,
				}, { __index = getfenv(0) })
				setfenv(fn, env)
				obj.cache = fn()
			end
			return obj.cache
		end
		fakeRequire = function(obj: any)
			if type(obj) == "table" and obj.__fake then
				return load(obj)
			end
			return require(obj)
		end

		-- Net
		local Net = {
			on = function(name, fn) w.handlers[name] = fn end,
			handle = function(name, fn) w.functions = w.functions or {}; w.functions[name] = fn end,
			fire = function(p, name, kind, data)
				table.insert(w.msgs, { t = w.t, p = p, name = name, kind = kind, data = data })
			end,
			fireAll = function() end,
			fireList = function() end,
		}
		modObj(Shared, "Net", { mod = Net })
		modObj(Shared, "Config", { real = REAL_SHARED:WaitForChild("Config") })
		modObj(Shared, "ChaseConfig", { real = REAL_SHARED:WaitForChild("ChaseConfig") })
		modObj(Shared, "SafeZone", { mod = { at = function() return nil end, stopsPolice = function() return nil end, Config = { ChaseInZone = "End" } } })
		modObj(RaceF, "RaceConfig", { src = SRC.RaceConfig })
		-- the ground route lines only in worlds that ask for the off-route rule (the scenarios drive straight lines gate to gate)
		modObj(RaceF, "RoutePaths", if wo.route then { src = SRC.RoutePaths } else { mod = {} })
		local tracks = if wo.noTracks then {} else TRACKS
		modObj(RaceF, "RaceTracks", { mod = {
			all = function() return tracks end,
			get = function(id) return BYID[id] end,
		} })
		modObj(RaceF, "TrackKit", { mod = {
			resolve = function(t) return RES[t.id] end,
			crossedGate = KIT and KIT.crossedGate,
			inCatch = KIT and KIT.inCatch,
			inGate = KIT and KIT.inGate,
			-- the spine (sky off-route / finished-fall rule) only in worlds that ask for it: the other scenarios drive
			-- straight lines between gates, which leave a curving sky road's corridor
			internal = if wo.route and KIT then KIT.internal else nil,
			build = function(t, parent)
				w.builds += 1
				if KIT then
					local ok, real = pcall(KIT.build, t, nil)
					if ok and typeof(real) == "Instance" then
						w.buildParts = real:GetAttribute("Parts") or #real:GetDescendants()
						real:Destroy()
					else
						table.insert(w.errors, "TrackKit.build " .. tostring(t.id) .. ": " .. tostring(real))
					end
				end
				local m = newInst("Model", t.id, { isTrack = true })
				m.Parent = parent
				return m
			end,
		} })
		for _, n in { "RaceBoard", "RaceFlow", "RaceReferee", "RaceRig", "RaceSchedule", "RaceLobby" } do
			modObj(Lib, n, { src = SRC[n] })
		end

		-- fake services
		local function car(p: any, at: CFrame): any
			local m = newInst("Model", "Roadster_" .. p.UserId)
			local ch = newInst("Part", "Chassis")
			ch.CFrame = at + UP * RIDE
			ch.CollisionGroup = "PlayerCars"
			ch.Parent = m
			for i = 1, 3 do
				local b = newInst("Part", "Body" .. i)
				b.CollisionGroup = "PlayerCars"
				b.Parent = m
			end
			for i = 1, 4 do
				local wh = newInst("Part", "Wheel" .. i)
				wh.CollisionGroup = "CarWheels"
				wh.Parent = m
			end
			m.PrimaryPart = ch
			m:SetAttribute("RideHeight", 1.85)
			m:SetAttribute("Owner", p.UserId)
			m.Parent = Workspace
			return m
		end
		w.makeCar = car
		local VS: any = { ToRoad = {} }
		function VS:getCar(p)
			local c = p.car
			return if c and c.Parent then c else nil
		end
		function VS:spawn(p, ground, _ac, exact)
			if p.car then
				p.car:Destroy()
			end
			p.car = car(p, ground or CFrame.new(0, 0, 0))
			table.insert(w.spawns, { p = p, cf = ground, exact = exact, t = w.t })
			return p.car
		end
		function VS:teleport(p, ground, allowCovered, o)
			local c = p.car
			if not c or c.moving then
				return false
			end
			c.moving = true
			table.insert(w.teleports, { p = p, cf = ground, opts = o, allowCovered = allowCovered, t = w.t })
			c.PrimaryPart.CFrame = ground + UP * RIDE
			fakeTask.wait(0.2)
			if o and o.hold then
				c.held = true
				return true
			end
			c.moving = false
			return true
		end
		function VS:release(p)
			local c = p.car
			if not c or not c.held then
				return false
			end
			c.held = false
			c.moving = false
			return true
		end
		function VS:lotPoint() return CFrame.new(-500, 0, -500) end
		VS.covered = function() return false end
		function VS:isAway(p) return p.away == true end
		function VS:stopAbilities(p) p.stopped = (p.stopped or 0) + 1 end
		modObj(Services, "VehicleService", { mod = VS })

		local CS: any = {}
		function CS:root(p) return if p.alive then p.rootPart else nil end
		function CS:rideOf(p)
			if p.seatedIn and p.seatedIn.Parent then
				return p.seatedIn, "DriverSeat"
			end
			return nil, nil
		end
		function CS:isDriving(p) return p.seatedIn ~= nil and p.seatedIn == p.car and p.car.Parent ~= nil end
		function CS:seat(p, c)
			if not p.alive then
				return false
			end
			p.seatedIn = c
			return true
		end
		function CS:unseat(p) p.seatedIn = nil end
		function CS:bodyOf(p)
			if p.seatedIn and p.seatedIn.PrimaryPart then
				return p.seatedIn.PrimaryPart
			end
			return if p.alive then p.rootPart else nil
		end
		modObj(Services, "CharacterService", { mod = CS })
		local AS: any = {}
		function AS:isArresting(p) return p.arresting == true end
		modObj(Services, "ArrestService", { mod = AS })
		local DS: any = { sanitizers = {} }
		function DS:get(p) return p.profile end
		function DS:addCash(p, amount, reason)
			p.profile.cash += amount
			table.insert(w.cash, { p = p, amount = amount, reason = reason, t = w.t })
		end
		function DS:push() end
		function DS:addSanitizer(fn, owner) table.insert(DS.sanitizers, { fn = fn, owner = owner }) end
		modObj(Services, "DataService", { mod = DS })
		w.DS = DS
		local chaseObj = modObj(Services, "ChaseService", { src = SRC.ChaseService })
		local raceObj = modObj(Services, "RaceService", { src = SRC.RaceService })

		-- players
		local nextId = 100
		function w.addPlayer(name: string, o: any?): any
			o = o or {}
			nextId += 1
			local p = newInst("Player", name)
			p.UserId = nextId
			p.DisplayName = name
			p.RequestStreamAroundAsync = function(self, pos)
				w.streamed = (w.streamed or 0) + 1
			end
			p.alive = true
			p.rootPart = newInst("Part", "HumanoidRootPart")
			p.profile = { cash = 0, tutorialDone = o.tutorial ~= true, settings = { races = o.races ~= false, raceInvites = o.invites ~= false, police = "None" }, levels = {}, equipped = {}, owned = {}, chases = 3 }
			if o.tutorial then
				p:SetAttribute("TutorialActive", true)
			end
			p.Parent = Players
			table.insert(w.players, p)
			local home = CFrame.lookAt(Vector3.new(1000 + 30 * #w.players, 0, 1000), Vector3.new(1000 + 30 * #w.players, 0, 900))
			p.homeCF = home
			if o.noCar ~= true then
				p.car = car(p, home)
				p.seatedIn = p.car
			end
			Players.PlayerAdded:Fire(p)
			w.Chase:setMode(p, "None", true) -- (the game: DataService OnProfileReady does this)
			return p
		end
		function w.leave(p: any)
			Players.PlayerRemoving:Fire(p)
			p.Parent = nil
			if p.car then
				p.car:Destroy()
			end
		end
		function w.send(p: any, name: string, ...)
			local h = w.handlers[name]
			assert(h, "no handler " .. name)
			local ok, e = pcall(h, p, ...)
			if not ok then
				table.insert(w.errors, name .. ": " .. tostring(e))
			end
		end

		-- driving: p.drive = { path = { Vector3 }, i, speed, loop } moves the car's chassis (seated, not held / moving)
		local function drive(dt: number)
			for _, p in w.players do
				local d = p.drive
				local c = p.car
				if d and c and c.Parent and not c.held and not c.moving and p.seatedIn == c then
					local ch = c.PrimaryPart
					local left = d.speed * dt
					for _ = 1, 4 do
						local target = d.path[d.i]
						if not target then
							break
						end
						local goal = target + UP * RIDE
						local to = goal - ch.Position
						if to.Magnitude <= left then
							ch.CFrame = CFrame.new(goal) * ch.CFrame.Rotation
							left -= to.Magnitude
							d.i += 1
							if d.i > #d.path and d.loop then
								d.i = 1
							end
						else
							local pos = ch.Position + to.Unit * left
							ch.CFrame = CFrame.lookAt(pos, pos + to.Unit)
							break
						end
					end
				end
			end
		end

		function w.step(dt: number?)
			local s = dt or (1 / 30)
			w.t += s
			table.sort(queue, function(a, b) return a.at < b.at end)
			while queue[1] and queue[1].at <= w.t do
				local q = table.remove(queue, 1)
				if q.co then
					local ok, e = coroutine.resume(q.co)
					if not ok then
						report(q.co, e)
					end
				else
					fakeTask.spawn(q.f, table.unpack(q.args, 1, q.args.n))
				end
			end
			drive(s)
			Heartbeat:Fire(s)
		end
		function w.run(seconds: number, dt: number?)
			local s = dt or (1 / 30)
			for _ = 1, math.ceil(seconds / s) do
				w.step(s)
			end
		end
		function w.jumpTo(t: number)
			w.t = t - 0.05
			w.step(0.05)
		end
		function w.find(p: any?, kind: string, since: number?): { any }
			local out = {}
			for _, m in w.msgs do
				if m.name == "Race" and m.kind == kind and (p == nil or m.p == p) and (since == nil or m.t >= since) then
					table.insert(out, m)
				end
			end
			return out
		end

		-- boot: Init all, then Start (as Bootstrap)
		w.Chase = load(chaseObj)
		w.Race = load(raceObj)
		w.Config = load(RaceF:FindFirstChild("RaceConfig"))
		w.Chase:Init()
		w.Race:Init()
		w.Chase:Start()
		w.Race:Start()
		w.RaceState = Rep:FindFirstChild("RaceState")
		return w
	end

	-- helpers ------------------------------------------------------------------------------------------------------
	local NT = #TRACKS
	local function raceIdOf(p: any): string?
		return p:GetAttribute("RaceId")
	end
	local function toSlot(w: any): (number, number)
		local k, T = w.Config.nextSlot(w.t)
		return k, T
	end
	-- a point on cp's line through its centre: d > 0 behind the gate, d < 0 past it (forward = local -Z)
	local function off(cp: any, d: number): Vector3
		return (cp.cf * CFrame.new(0, 0, d)).Position
	end
	-- straight lines through every gate (15 behind, 15 past), laps times, then on to the first gate again
	local function racePath(res: any, laps: number?): { Vector3 }
		local path = {}
		for _ = 1, laps or res.laps do
			for _, cp in res.cps do
				table.insert(path, off(cp, 15))
				table.insert(path, off(cp, -15))
			end
		end
		table.insert(path, off(res.cps[1], 15))
		table.insert(path, off(res.cps[1], -15))
		return path
	end
	local function driveRace(p: any, res: any, speed: number)
		p.drive = { path = racePath(res), i = 1, speed = speed }
	end
	local function runUntil(w: any, cond: () -> boolean, maxS: number, dt: number?): boolean
		local s = dt or (1 / 30)
		local t0 = w.t
		while w.t - t0 < maxS do
			if cond() then
				return true
			end
			w.step(s)
		end
		return cond()
	end
	-- move a car somewhere far first (the referee skips a 260+ stud jump), then to pos: no gate is crossed on the way
	local function jump(w: any, p: any, pos: Vector3)
		local ch = p.car.PrimaryPart
		ch.CFrame = CFrame.new(ch.Position + Vector3.new(0, 5000, 0))
		w.run(0.15)
		ch.CFrame = CFrame.new(pos + UP * RIDE)
		w.run(0.15)
	end
	local function raceCash(w: any, p: any?): { any }
		local out = {}
		for _, c in w.cash do
			if c.reason == "Race" and (p == nil or c.p == p) then
				table.insert(out, c)
			end
		end
		return out
	end
	local function errs(w: any, scen: string)
		check(scen, "no Luau errors", #w.errors == 0, w.errors[1])
	end
	local function finished(w: any, p: any): boolean
		return #w.find(p, "finish") > 0
	end

	local SCEN: { [string]: () -> () } = {}

	SCEN.notracks = function()
		local w = newWorld({ noTracks = true })
		local a = w.addPlayer("A")
		w.run(2)
		check("notracks", "NextAt nil with 0 tracks", w.RaceState:GetAttribute("NextAt") == nil)
		w.send(a, "RaceJoin", true)
		local no = w.find(a, "joinNo")
		check("notracks", "join refused: joinNo why tracks, no RaceJoined", #no == 1 and no[1].data.why == "tracks" and a:GetAttribute("RaceJoined") == nil)
		local _, T = toSlot(w)
		w.jumpTo(T - 2)
		w.run(4)
		check("notracks", "no race, no soon", #w.find(a, "soon") == 0 and #w.find(a, "count") == 0 and a:GetAttribute("RaceState") == nil)
		errs(w, "notracks")
	end

	SCEN.schedule = function()
		local w = newWorld()
		local a = w.addPlayer("A")
		local b = w.addPlayer("NotJoined")
		w.run(0.5)
		local k, T = toSlot(w)
		check("schedule", "NextAt = next multiple of 900 (Offset 0)", w.RaceState:GetAttribute("NextAt") == T and T % 900 == 0, T)
		local idx = (k % NT) + 1
		local tr = TRACKS[idx]
		check("schedule", "NextTrack = rotation (k mod " .. NT .. ") + 1 by order", w.RaceState:GetAttribute("NextTrack") == tr.id, w.RaceState:GetAttribute("NextTrack"))
		w.jumpTo(T - 200)
		w.send(a, "RaceJoin", true)
		check("schedule", "RaceJoin(true) 200 s early: RaceJoined = NextAt", a:GetAttribute("RaceJoined") == T and b:GetAttribute("RaceJoined") == nil, a:GetAttribute("RaceJoined"))
		w.send(a, "RaceJoin", true)
		check("schedule", "joining twice: one entry, same RaceJoined", a:GetAttribute("RaceJoined") == T and #w.find(a, "joinNo") == 0)
		w.jumpTo(T - 31)
		check("schedule", "no soon before T - 30", #w.find(a, "soon") == 0)
		w.jumpTo(T - 30)
		w.run(0.3)
		local soon = w.find(a, "soon")
		check("schedule", "soon at T - 30 with at = T, the track, joined = true", #soon == 1 and soon[1].data.at == T and soon[1].data.track == tr.id and soon[1].data.joined == true, #soon)
		local soonB = w.find(b, "soon")
		check("schedule", "a free player who didn't join gets soon too, joined = false", #soonB == 1 and soonB[1].data.joined == false)
		w.jumpTo(T - 3.2)
		check("schedule", "no count before T - 3", #w.find(a, "count") == 0)
		w.run(0.5)
		local cnt = w.find(a, "count")
		check("schedule", "count at T - 3, at = T", #cnt == 1 and cnt[1].data.at == T and math.abs(cnt[1].t - (T - 3)) < 0.3, cnt[1] and (cnt[1].t - T))
		check("schedule", "RaceJoined cleared at count-in", a:GetAttribute("RaceJoined") == nil)
		check("schedule", "the player who didn't join: not taken, soonGone", b:GetAttribute("RaceState") == nil and #w.find(b, "count") == 0 and #w.find(b, "soonGone") == 1)
		check("schedule", "RaceState Count, RaceStartAt = T + 2.5", a:GetAttribute("RaceState") == "Count" and a:GetAttribute("RaceStartAt") == T + 2.5)
		check("schedule", "track built at count", w.builds == 1 and w.Workspace:FindFirstChild("Races"):FindFirstChild(tr.id) ~= nil, w.builds .. " parts " .. tostring(w.buildParts))
		check("schedule", "streaming requested", (w.streamed or 0) >= 1)
		-- joining after the count-in has begun = the slot after
		w.send(b, "RaceJoin", true)
		check("schedule", "join after count-in: RaceJoined = the slot after (T + 900)", b:GetAttribute("RaceJoined") == T + 900, b:GetAttribute("RaceJoined"))
		w.send(b, "RaceJoin", false)
		check("schedule", "RaceJoin(false): RaceJoined nil", b:GetAttribute("RaceJoined") == nil)
		w.run(2.8)
		local grid = w.find(a, "grid")
		check("schedule", "grid at T, goAt = T + 2.5", #grid == 1 and math.abs(grid[1].t - T) < 0.1 and math.abs(grid[1].data.goAt - (grid[1].t + 2.5)) < 1e-6, grid[1] and grid[1].t - T)
		w.run(0.3)
		check("schedule", "on the grid slot, held, exact", a.car.held == true and w.teleports[#w.teleports].opts.exact == true and (a.car.PrimaryPart.Position - (RES[tr.id].grid[1].Position + UP * RIDE)).Magnitude < 0.01)
		check("schedule", "RaceState Grid", a:GetAttribute("RaceState") == "Grid")
		w.run(2.2)
		local go = w.find(a, "go")
		check("schedule", "go at goAt, released", #go == 1 and math.abs(go[1].data.at - (T + 2.5)) < 0.05 and a.car.held == false and a:GetAttribute("RaceState") == "Racing", go[1] and go[1].data.at - T)
		w.run(1)
		check("schedule", "NextAt moved to the next slot after T", w.RaceState:GetAttribute("NextAt") == T + 900)
		errs(w, "schedule")
	end

	SCEN.nojoin = function()
		local w = newWorld()
		local a = w.addPlayer("A")
		local b = w.addPlayer("B")
		local _, T = toSlot(w)
		w.jumpTo(T - 29)
		w.run(0.3)
		check("nojoin", "both get the heads-up, joined = false", #w.find(a, "soon") == 1 and #w.find(b, "soon") == 1 and w.find(a, "soon")[1].data.joined == false)
		w.jumpTo(T - 2.9)
		w.run(0.3)
		check("nojoin", "nobody joined: no race, no count, no build", #w.find(a, "count") == 0 and #w.find(b, "count") == 0 and a:GetAttribute("RaceState") == nil and w.builds == 0)
		check("nojoin", "the heads-up goes: soonGone to both", #w.find(a, "soonGone") == 1 and #w.find(b, "soonGone") == 1)
		w.run(3.5)
		check("nojoin", "NextAt moves on", w.RaceState:GetAttribute("NextAt") == T + 900, w.RaceState:GetAttribute("NextAt"))
		-- the next slot: one joins, races alone
		w.send(a, "RaceJoin", true)
		check("nojoin", "joined the next slot", a:GetAttribute("RaceJoined") == T + 900)
		w.jumpTo(T + 900 - 2.9)
		w.run(0.3)
		check("nojoin", "next slot: the joined player races, the other doesn't", a:GetAttribute("RaceState") == "Count" and b:GetAttribute("RaceState") == nil)
		errs(w, "nojoin")
	end

	SCEN.rotation = function()
		local w = newWorld()
		local seen, want = {}, {}
		local k0 = toSlot(w)
		for j = 0, NT do
			local T = w.Config.slotAt(k0 + j)
			w.jumpTo(T - 10)
			table.insert(seen, w.RaceState:GetAttribute("NextTrack"))
			table.insert(want, TRACKS[((k0 + j) % NT) + 1].id)
		end
		check("rotation", (NT + 1) .. " slots follow the order rotation (every track once, then the first again)", table.concat(seen, ",") == table.concat(want, ","), table.concat(seen, ","))
		local h = w.addPlayer("Host")
		local k, T = toSlot(w)
		k, T = k + 1, T + 900
		local idx = (k % NT) + 1
		w.jumpTo(T - 25)
		w.send(h, "RaceCreate", TRACKS[idx].id)
		w.send(h, "RaceStart")
		w.run(0.5)
		check("rotation", "custom race running on the slot's track", h:GetAttribute("RaceTrack") == TRACKS[idx].id)
		check("rotation", "NextTrack skips the running track", w.RaceState:GetAttribute("NextTrack") == TRACKS[(idx % NT) + 1].id, w.RaceState:GetAttribute("NextTrack"))
		errs(w, "rotation")
	end

	SCEN.eligible = function()
		local w = newWorld()
		local free = w.addPlayer("Free")
		local offP = w.addPlayer("SettingOff", { races = false }) -- NEXT RACE NOTIFICATION off: no heads-up, may still join
		local notJ = w.addPlayer("NotJoined")
		local skip = w.addPlayer("Skipper") -- old client: RaceSkip = leave
		local quit = w.addPlayer("Leaver") -- RaceJoin(false)
		local tut = w.addPlayer("Tutorial", { tutorial = true })
		local chased = w.addPlayer("Chased")
		local arrested = w.addPlayer("Arrested")
		local lob = w.addPlayer("InLobby")
		local away = w.addPlayer("Garage")
		local late = w.addPlayer("LateBusy")
		local gone = w.addPlayer("LeftGame")
		w.Chase:setMode(chased, "Normal")
		w.run(3)
		check("eligible", "the chased player is in a chase (real ChaseService)", w.Chase:heatOf(chased) > 0, w.Chase:heatOf(chased))
		local _, T = toSlot(w)
		w.jumpTo(T - 60)
		for _, p in { free, offP, skip, quit, tut, chased, arrested, lob, away, late, gone } do
			w.send(p, "RaceJoin", true)
		end
		local function no(p: any): string?
			local m = w.find(p, "joinNo")
			return m[1] and m[1].data.why
		end
		check("eligible", "joining refused while busy: tutorial / chase", no(tut) == "tutorial" and no(chased) == "chase" and tut:GetAttribute("RaceJoined") == nil and chased:GetAttribute("RaceJoined") == nil, tostring(no(tut)) .. " " .. tostring(no(chased)))
		check("eligible", "NEXT RACE NOTIFICATION off may still join", offP:GetAttribute("RaceJoined") == T and no(offP) == nil)
		check("eligible", "free players joined", free:GetAttribute("RaceJoined") == T and arrested:GetAttribute("RaceJoined") == T and away:GetAttribute("RaceJoined") == T)
		-- become busy after joining: arrest, car away, a lobby, leaving the game: RaceJoined cleared within a tick
		arrested.arresting = true
		away.away = true
		w.send(lob, "RaceCreate", NAME.city2)
		w.leave(gone)
		w.run(0.5)
		check("eligible", "busy after joining (arrest / car away / lobby): RaceJoined cleared", arrested:GetAttribute("RaceJoined") == nil and away:GetAttribute("RaceJoined") == nil and lob:GetAttribute("RaceJoined") == nil)
		w.jumpTo(T - 29)
		w.run(0.3)
		w.send(skip, "RaceSkip")
		w.send(quit, "RaceJoin", false)
		check("eligible", "RaceSkip and RaceJoin(false) = leave: RaceJoined nil", skip:GetAttribute("RaceJoined") == nil and quit:GetAttribute("RaceJoined") == nil)
		local s = w.find(free, "soon")
		check("eligible", "joined player's heads-up says joined = true", #s == 1 and s[1].data.joined == true)
		check("eligible", "setting off: no heads-up even though joined", #w.find(offP, "soon") == 0)
		check("eligible", "not joined: heads-up with joined = false", #w.find(notJ, "soon") == 1 and w.find(notJ, "soon")[1].data.joined == false)
		check("eligible", "tutorial / busy: no heads-up", #w.find(tut, "soon") == 0 and #w.find(arrested, "soon") == 0)
		-- busy just before the count-in: dropped, soonGone
		w.jumpTo(T - 3.05)
		check("eligible", "LateBusy still joined at T - 3.05", late:GetAttribute("RaceJoined") == T)
		late.arresting = true
		w.run(0.35)
		local taken = {}
		for _, p in { free, offP, notJ, skip, quit, tut, chased, arrested, lob, away, late } do
			if p:GetAttribute("RaceState") == "Count" then
				table.insert(taken, p.Name)
			end
		end
		table.sort(taken)
		check("eligible", "only the joined, still-free players are taken", table.concat(taken, ",") == "Free,SettingOff", table.concat(taken, ","))
		check("eligible", "joined but busy at count-in: soonGone, RaceJoined nil", #w.find(late, "soonGone") >= 1 and late:GetAttribute("RaceJoined") == nil)
		check("eligible", "the ones who left the list: heads-up gone", #w.find(skip, "soonGone") == 1 and #w.find(quit, "soonGone") == 1 and #w.find(notJ, "soonGone") == 1)
		local cleared = true
		for _, p in { free, offP, notJ, skip, quit, tut, chased, arrested, lob, away, late } do
			if p:GetAttribute("RaceJoined") ~= nil then
				cleared = false
			end
		end
		check("eligible", "every RaceJoined cleared at count-in", cleared)
		check("eligible", "lobby player still in the lobby", lob:GetAttribute("RaceState") == "Lobby")
		check("eligible", "count = 2", free:GetAttribute("RaceCount") == 2)
		errs(w, "eligible")
	end

	SCEN.overflow = function()
		for _, n in { 11, 9 } do
			local w = newWorld()
			local ps = {}
			for i = 1, n + 1 do
				table.insert(ps, w.addPlayer("P" .. i))
			end
			local k, T = toSlot(w)
			w.jumpTo(T - 100)
			-- join in reverse order of creation; the last player made never joins
			local joined = {}
			for i = n, 1, -1 do
				w.send(ps[i], "RaceJoin", true)
				table.insert(joined, ps[i])
			end
			w.send(ps[n], "RaceJoin", true) -- joining again keeps the first place
			w.jumpTo(T - 2.9)
			w.run(0.3)
			local byRace, none = {}, 0
			for _, p in joined do
				local id = raceIdOf(p)
				if id then
					byRace[id] = (byRace[id] or 0) + 1
				else
					none += 1
				end
			end
			local sizes = {}
			for _, c in byRace do
				table.insert(sizes, c)
			end
			table.sort(sizes, function(a, b) return a > b end)
			local first = raceIdOf(joined[1])
			local inFirst = true
			for j = 1, 8 do
				if raceIdOf(joined[j]) ~= first then
					inFirst = false
				end
			end
			check("overflow", n .. " joined: the first 8 by join order race together", first ~= nil and inFirst)
			check("overflow", n .. " joined: the player who never joined isn't taken", raceIdOf(ps[n + 1]) == nil and #w.find(ps[n + 1], "soonGone") == 1)
			if n == 11 then
				check("overflow", "11 joined -> races of 8 and 3", table.concat(sizes, ",") == "8,3", table.concat(sizes, ","))
				check("overflow", "the second race = joins 9..11", raceIdOf(joined[9]) ~= nil and raceIdOf(joined[9]) ~= first and raceIdOf(joined[9]) == raceIdOf(joined[11]))
				local tr = {}
				for _, p in joined do
					tr[p:GetAttribute("RaceTrack") or "-"] = true
				end
				local idx = (k % NT) + 1
				check("overflow", "the second race is on the next track", tr[TRACKS[idx].id] == true and tr[TRACKS[(idx % NT) + 1].id] == true)
			else
				check("overflow", "9 joined -> 8 race, 1 left out (needs 2+)", table.concat(sizes, ",") == "8" and none == 1, table.concat(sizes, ",") .. " none " .. none)
				check("overflow", "the one left out is the last to join, gets soonGone, RaceJoined nil", raceIdOf(joined[9]) == nil and #w.find(joined[9], "soonGone") == 1 and joined[9]:GetAttribute("RaceJoined") == nil)
			end
			errs(w, "overflow")
		end
	end

	SCEN.invites = function()
		local w = newWorld()
		local h = w.addPlayer("Host")
		local b = w.addPlayer("Friend")
		local offP = w.addPlayer("Off", { invites = false }) -- RACE INVITES off
		local schedOff = w.addPlayer("SchedOff", { races = false }) -- only NEXT RACE NOTIFICATION off: still invitable
		local busy = w.addPlayer("Busy")
		local tut = w.addPlayer("Tut", { tutorial = true })
		local c = w.addPlayer("Random")
		w.run(0.3)
		w.send(busy, "RaceCreate", NAME.sky2)
		w.send(busy, "RaceStart")
		w.run(0.3)
		w.send(h, "RaceCreate", NAME.city)
		check("invites", "lobby made", h:GetAttribute("RaceState") == "Lobby" and #w.find(h, "lobby") >= 1)
		w.send(h, "RaceInvite", b.UserId)
		check("invites", "invite reaches the friend", #w.find(b, "invite") == 1 and b:GetAttribute("RaceInvites") == 1)
		local inv = w.find(b, "invite")[1]
		check("invites", "invite data", inv and inv.data.from == h.UserId and inv.data.track == NAME.city and math.abs(inv.data.expires - (w.t + 20)) < 0.01)
		w.send(h, "RaceInvite", offP.UserId)
		check("invites", "RACE INVITES off: no invite", #w.find(offP, "invite") == 0)
		w.run(0.3)
		check("invites", "RACE INVITES off: RaceInvites = false", offP:GetAttribute("RaceInvites") == false, offP:GetAttribute("RaceInvites"))
		w.send(h, "RaceInvite", schedOff.UserId)
		check("invites", "NEXT RACE NOTIFICATION off but invites on: invited", #w.find(schedOff, "invite") == 1)
		w.send(h, "RaceInvite", busy.UserId)
		check("invites", "racing: no invite", #w.find(busy, "invite") == 0)
		w.send(h, "RaceInvite", tut.UserId)
		check("invites", "tutorial: no invite", #w.find(tut, "invite") == 0)
		w.run(21)
		check("invites", "expired after 20 s: inviteGone, RaceInvites nil", #w.find(b, "inviteGone") == 1 and b:GetAttribute("RaceInvites") == nil)
		w.send(b, "RaceReply", inv.data.id, true)
		check("invites", "accepting an expired invite does nothing", b:GetAttribute("RaceState") == nil)
		w.send(h, "RaceInvite", 0)
		check("invites", "INVITE ALL: free players only", #w.find(b, "invite") == 2 and #w.find(c, "invite") == 1 and #w.find(offP, "invite") == 0 and #w.find(busy, "invite") == 0 and #w.find(tut, "invite") == 0)
		-- Random switches RACE INVITES off with an invite waiting: withdrawn, RaceInvites false, off the lobby's list
		local nGone = #w.find(c, "inviteGone")
		c.profile.settings.raceInvites = false
		w.run(0.4)
		local lastL = w.find(h, "lobby")
		local onList = false
		for _, uid in (lastL[#lastL] and lastL[#lastL].data and lastL[#lastL].data.invited) or {} do
			if uid == c.UserId then
				onList = true
			end
		end
		check("invites", "setting turned off: invite withdrawn, RaceInvites false", #w.find(c, "inviteGone") == nGone + 1 and c:GetAttribute("RaceInvites") == false and not onList)
		c.profile.settings.raceInvites = true
		w.run(0.4)
		check("invites", "setting back on: RaceInvites nil", c:GetAttribute("RaceInvites") == nil, c:GetAttribute("RaceInvites"))
		w.send(h, "RaceInvite", c.UserId) -- invited again
		local invs = w.find(c, "invite")
		local inv2 = invs[#invs]
		w.send(c, "RaceReply", inv2.data.id, true)
		local lob = w.find(h, "lobby")
		local last = lob[#lob].data
		check("invites", "accept -> member, lobby sent", c:GetAttribute("RaceState") == "Lobby" and last and #last.members == 2 and last.host == h.UserId)
		w.send(b, "RaceReply", inv2.data.id, false)
		check("invites", "decline -> not a member", b:GetAttribute("RaceState") == nil and b:GetAttribute("RaceInvites") == nil)
		w.send(h, "RaceStart")
		w.run(0.3)
		check("invites", "START: both counting on the lobby's track", h:GetAttribute("RaceState") == "Count" and c:GetAttribute("RaceState") == "Count" and c:GetAttribute("RaceTrack") == NAME.city)
		check("invites", "count at = now + 3", w.find(c, "count")[1] and math.abs(w.find(c, "count")[1].data.at - (w.find(c, "count")[1].t + 3)) < 0.05)
		local x = w.addPlayer("Late")
		w.send(x, "RaceCreate", NAME.city)
		check("invites", "a running track can't be picked", x:GetAttribute("RaceState") == nil)
		errs(w, "invites")
	end

	SCEN.lobby = function()
		local w = newWorld()
		local h = w.addPlayer("Host")
		local b = w.addPlayer("B")
		local c = w.addPlayer("C")
		w.send(h, "RaceCreate", NAME.city)
		w.send(h, "RaceInvite", b.UserId)
		w.send(h, "RaceInvite", c.UserId)
		w.send(b, "RaceReply", w.find(b, "invite")[1].data.id, true)
		w.send(c, "RaceReply", w.find(c, "invite")[1].data.id, true)
		w.send(h, "RaceCreate", NAME.sky)
		local l = w.find(b, "lobby")
		check("lobby", "host re-picks the track: members see it", l[#l].data.track == NAME.sky and b:GetAttribute("RaceTrack") == NAME.sky)
		w.send(h, "RaceLeave")
		l = w.find(b, "lobby")
		check("lobby", "host leaves -> next member hosts", l[#l].data.host == b.UserId and #l[#l].data.members == 2 and h:GetAttribute("RaceState") == nil)
		w.send(c, "RaceStart")
		w.run(0.2)
		check("lobby", "a member who is not the host can not START", c:GetAttribute("RaceState") == "Lobby")
		w.leave(b)
		w.run(0.3)
		l = w.find(c, "lobby")
		check("lobby", "host disconnects -> the last member hosts", l[#l].data and l[#l].data.host == c.UserId)
		w.send(c, "RaceLeave")
		check("lobby", "last member leaves -> closed", c:GetAttribute("RaceState") == nil and w.find(c, "lobby")[#w.find(c, "lobby")].data == nil)
		local d = w.addPlayer("D")
		w.send(d, "RaceCreate", NAME.city2)
		w.run(179, 0.25)
		check("lobby", "not closed before Idle", d:GetAttribute("RaceState") == "Lobby")
		w.run(2)
		check("lobby", "closed after Idle 180 s", d:GetAttribute("RaceState") == nil)
		errs(w, "lobby")
	end

	-- a custom race with these players (all start racing); returns the race
	local function startCustom(w: any, ps: { any }, trackId: string): any
		local h = ps[1]
		w.send(h, "RaceCreate", trackId)
		for i = 2, #ps do
			w.send(h, "RaceInvite", ps[i].UserId)
			local inv = w.find(ps[i], "invite")
			if inv[#inv] then
				w.send(ps[i], "RaceReply", inv[#inv].data.id, true)
			end
		end
		w.send(h, "RaceStart")
		w.run(3.2)
		w.run(2.6)
		return w.Race:raceOf(h)
	end

	SCEN.order = function()
		local w = newWorld()
		local a = w.addPlayer("A")
		local b = w.addPlayer("B")
		local id = NAME.city
		local race = startCustom(w, { a, b }, id)
		check("order", "racing on " .. id, race and race.state == "Racing", race and race.state)
		local res = RES[id]
		local n = #res.cps
		driveRace(a, res, 150)
		b.drive = { path = { off(res.cps[1], 15), off(res.cps[1], -15) }, i = 1, speed = 150 }
		runUntil(w, function() return #w.find(a, "cp") >= 3 and b.drive.i > #b.drive.path end, 90)
		local acps = w.find(a, "cp")
		check("order", "A passed cp 1, 2, 3 in order", #acps >= 3 and acps[1].data.index == 1 and acps[2].data.index == 2 and acps[3].data.index == 3, #acps)
		check("order", "B passed cp 1: next 2", b:GetAttribute("RaceNext") == 2, b:GetAttribute("RaceNext"))
		-- B skips cp 2: straight through cp 3 = a missed checkpoint: faded back to cp 1's respawn, nothing counted
		local nFade = #w.find(b, "fade")
		jump(w, b, off(res.cps[3], 15))
		b.drive = { path = { off(res.cps[3], -15) }, i = 1, speed = 100 }
		w.run(1)
		local fades = w.find(b, "fade")
		local want1 = res.cps[1].respawn.Position + UP * RIDE
		check("order", "B through cp 3 without cp 2: not counted, next stays 2", b:GetAttribute("RaceNext") == 2 and #w.find(b, "cp") == 1, b:GetAttribute("RaceNext"))
		check("order", "missed cp 2: fade reason skip, back at cp 1's respawn", #fades == nFade + 1 and fades[#fades].data.reason == "skip" and (b.car.PrimaryPart.Position - want1).Magnitude < 0.01,
			#fades - nFade)
		-- a second miss right away is not held back by the automatic respawn gap
		b.drive = nil
		jump(w, b, off(res.cps[3], 15))
		b.drive = { path = { off(res.cps[3], -15) }, i = 1, speed = 100 }
		w.run(1)
		check("order", "a second miss within AutoGap: sent back again", #w.find(b, "fade") == nFade + 2 and (b.car.PrimaryPart.Position - want1).Magnitude < 0.01)
		b.drive = nil
		-- driving into the next gate's box and stopping there counts it once
		jump(w, b, off(res.cps[2], 15))
		b.drive = { path = { res.cps[2].cf.Position }, i = 1, speed = 60 }
		w.run(2)
		check("order", "B stopped inside gate 2's box: counted once", #w.find(b, "cp") == 2 and b:GetAttribute("RaceNext") == 3, #w.find(b, "cp"))
		-- backwards through gate 3 (B's next): not counted; then forwards: counted
		jump(w, b, off(res.cps[3], -30))
		b.drive = { path = { off(res.cps[3], 30) }, i = 1, speed = 60 }
		w.run(1.5)
		check("order", "backwards through the next gate: not counted", b:GetAttribute("RaceNext") == 3)
		b.drive = { path = { off(res.cps[3], -30) }, i = 1, speed = 60 }
		w.run(1.5)
		check("order", "forwards through it: counted", b:GetAttribute("RaceNext") == 4 or (n == 3 and b:GetAttribute("RaceLap") == 2))
		runUntil(w, function() return finished(w, a) end, 400, 1 / 15)
		local seq, want = {}, {}
		for _, m in w.find(a, "cp") do
			table.insert(seq, m.data.lap .. "." .. m.data.index)
		end
		for lap = 1, res.laps do
			for i = 1, n do
				table.insert(want, lap .. "." .. i)
			end
		end
		check("order", "A: " .. res.laps .. " laps x " .. n .. " checkpoints in order, then finish", table.concat(seq, ",") == table.concat(want, ",") and finished(w, a), #seq .. " of " .. #want)
		errs(w, "order")
	end

	SCEN.positions = function()
		local w = newWorld()
		local ps = { w.addPlayer("Slow"), w.addPlayer("Mid"), w.addPlayer("Fast") }
		local id = NAME.city
		local race = startCustom(w, ps, id)
		local res = RES[id]
		for i, p in ps do
			driveRace(p, res, 120 + 40 * i)
		end
		runUntil(w, function() return #w.find(ps[3], "cp") >= 4 end, 90)
		check("positions", "mid-race RacePos: Fast 1, Mid 2, Slow 3", ps[3]:GetAttribute("RacePos") == 1 and ps[2]:GetAttribute("RacePos") == 2 and ps[1]:GetAttribute("RacePos") == 3,
			tostring(ps[3]:GetAttribute("RacePos")) .. tostring(ps[2]:GetAttribute("RacePos")) .. tostring(ps[1]:GetAttribute("RacePos")))
		runUntil(w, function() return #w.find(ps[1], "results") > 0 end, 400, 1 / 15)
		local f = {}
		for _, p in ps do
			local m = w.find(p, "finish")[1]
			f[p.Name] = m and m.data.pos
		end
		check("positions", "finish order Fast 1, Mid 2, Slow 3", f.Fast == 1 and f.Mid == 2 and f.Slow == 3, tostring(f.Fast) .. tostring(f.Mid) .. tostring(f.Slow))
		local res2 = w.find(ps[1], "results")[1]
		check("positions", "results rows in order with times", res2 and res2.data.rows[1].name == "Fast" and res2.data.rows[3].name == "Slow" and res2.data.rows[1].time < res2.data.rows[2].time)
		errs(w, "positions")
	end

	SCEN.respawn = function()
		-- (main, 2026-11-06: the catch pads under the sky roads are gone (tracks2; user: "Remove them"), so a fall is caught by
		-- the off-route rule (8+ studs under the road: "fall", at once) and, far below, by killY. The world wires the routes.)
		local w = newWorld({ route = true })
		local a = w.addPlayer("A")
		local b = w.addPlayer("B")
		local id = NAME.sky
		local race = startCustom(w, { a, b }, id)
		local res = RES[id]
		check("respawn", id .. " has no catch boxes and a killY", #res.catch == 0 and type(res.killY) == "number", #res.catch)
		a.drive = { path = { off(res.cps[1], 15), off(res.cps[1], -15) }, i = 1, speed = 150 }
		runUntil(w, function() return a.drive.i > #a.drive.path end, 60)
		check("respawn", "sky track: RaceNoFly not set", a.car:GetAttribute("RaceNoFly") == nil)
		check("respawn", "passed cp 1", a:GetAttribute("RaceNext") == 2)
		a.drive = nil
		-- 24 studs straight under the road at cp 1 (fell off it)
		local cpos = res.cps[1].cf.Position
		a.car.PrimaryPart.CFrame = res.cps[1].cf * CFrame.new(0, -24, 0)
		w.run(1)
		local r1 = w.find(a, "respawn")
		local want = res.cps[1].respawn.Position + UP * RIDE
		check("respawn", "fell under the sky road -> back at cp 1's respawn", #r1 == 1 and r1[1].data.reason == "fall" and (a.car.PrimaryPart.Position - want).Magnitude < 0.01,
			#r1 .. " " .. tostring(r1[1] and r1[1].data.reason))
		w.run(1.5)
		jump(w, a, Vector3.new(cpos.X, res.killY - 20, cpos.Z) - UP * RIDE)
		w.run(0.5)
		local r2 = w.find(a, "respawn")
		check("respawn", "below killY -> back", #r2 >= 2 and r2[#r2].data.reason == "fall", r2[#r2] and r2[#r2].data.reason)
		local nR = #r2
		w.run(3)
		local okR = w.Race:onCarEvent(a, "reset")
		w.run(0.5)
		check("respawn", "RESET CAR -> handled, back to the checkpoint", okR == true and #w.find(a, "respawn") == nR + 1)
		local okR2 = w.Race:onCarEvent(a, "road")
		w.run(0.5)
		check("respawn", "TELEPORT TO ROAD within the cooldown: handled, no second respawn", okR2 == true and #w.find(a, "respawn") == nR + 1)
		w.run(3)
		w.send(a, "RaceRespawn")
		w.run(0.5)
		check("respawn", "RaceRespawn -> back", #w.find(a, "respawn") == nR + 2)
		w.send(a, "RaceRespawn")
		w.run(0.5)
		check("respawn", "RaceRespawn again at once: cooldown", #w.find(a, "respawn") == nR + 2)
		local okB = w.Race:onCarEvent(a, "bounds")
		w.run(0.5)
		check("respawn", "VehicleService 'bounds' on the track: left alone", okB == true and #w.find(a, "respawn") == nR + 2)
		w.run(3)
		local nSp = #w.spawns
		a.car.PrimaryPart.Parent = nil
		w.Race:onCarEvent(a, "destroyed")
		w.run(0.5)
		check("respawn", "destroyed car -> a fresh one, exact, at the checkpoint, ghosted", #w.spawns == nSp + 1 and w.spawns[#w.spawns].exact == true and a.car:GetAttribute("RaceGhost") == true)
		a.alive = false
		a.seatedIn = nil
		w.run(1)
		a.alive = true
		a.Character = w.newInst("Model", "A")
		w.newInst("Part", "HumanoidRootPart").Parent = a.Character
		local handled = w.Race:onCharacter(a)
		w.run(0.5)
		local rs = w.find(a, "respawn")
		check("respawn", "death -> handled, reseated at the checkpoint", handled == true and a.seatedIn == a.car and rs[#rs].data.reason == "death")
		local c = w.addPlayer("Idle")
		check("respawn", "not racing: onCarEvent false", w.Race:onCarEvent(c, "reset") == false)
		errs(w, "respawn")
	end

	SCEN.finish = function()
		local w = newWorld()
		local a = w.addPlayer("Fast")
		local b = w.addPlayer("Stuck")
		local id = NAME.sky
		startCustom(w, { a, b }, id)
		driveRace(a, RES[id], 200)
		runUntil(w, function() return finished(w, a) end, 300, 1 / 15)
		local f = w.find(a, "finish")
		check("finish", "Fast finished 1st", #f == 1 and f[1].data.pos == 1)
		local t0 = f[1] and f[1].t or w.t
		check("finish", "Fast RaceState Finished", a:GetAttribute("RaceState") == "Finished")
		w.run(t0 + 29 - w.t)
		check("finish", "Stuck still racing inside the window", b:GetAttribute("RaceState") == "Racing")
		w.run(3)
		local res = w.find(b, "results")
		check("finish", "after FinishWindow 30 s: results, Stuck DNF", #res == 1 and res[1].data.rows[2].dnf == true and res[1].data.rows[2].cash == 0 and math.abs(res[1].t - (t0 + 30)) < 0.2)
		w.run(6.5)
		check("finish", "ReturnDelay later: end, attributes cleared, track destroyed", #w.find(a, "end") == 1 and #w.find(b, "end") == 1 and a:GetAttribute("RaceState") == nil and w.destroys == 1 and w.Race:raceOf(a) == nil)
		local w2 = newWorld()
		local c = w2.addPlayer("C")
		local d = w2.addPlayer("D")
		local race2 = startCustom(w2, { c, d }, NAME.city)
		local mt = race2.maxTime
		w2.run(mt - 1, 0.25)
		check("finish", "inside MaxTime: still racing", c:GetAttribute("RaceState") == "Racing", mt)
		w2.run(2, 0.25)
		local r2 = w2.find(c, "results")
		check("finish", "MaxTime: results, all DNF", #r2 == 1 and r2[1].data.rows[1].dnf and r2[1].data.rows[2].dnf)
		errs(w, "finish")
		errs(w2, "finish")
	end

	SCEN.rewards = function()
		local w = newWorld()
		local RC = w.Config
		local a = w.addPlayer("Solo")
		w.send(a, "RaceJoin", true)
		local _, T = toSlot(w)
		w.jumpTo(T - 2.9)
		w.run(5.7)
		local race = w.Race:raceOf(a)
		check("rewards", "scheduled race with 1 racer", race and race.kind == "Scheduled" and race.count == 1)
		local res = race.res
		driveRace(a, res, 200)
		runUntil(w, function() return finished(w, a) end, 400, 1 / 15)
		local f = w.find(a, "finish")[1]
		local length = RC.raceLength(res.length, res.laps)
		local want = RC.reward("Scheduled", 1, 1, length, 1)
		check("rewards", "scheduled solo on " .. race.trackId .. " pays 1st x SoloShare", f and f.data.cash == want and want > 0 and #raceCash(w, a) == 1 and raceCash(w, a)[1].amount == want, (f and f.data.cash) .. " want " .. want)
		check("rewards", "scheduled pay = PerMinute x minutes x share", want == math.floor(RC.Pay.PerMinute * RC.payMinutes(length) * RC.Pay.SoloShare / 10 + 0.5) * 10)
		local id = NAME.sky
		local L = RC.raceLength(RES[id].length, RES[id].laps)
		local w2 = newWorld()
		local s = w2.addPlayer("Alone")
		startCustom(w2, { s }, id)
		driveRace(s, RES[id], 200)
		runUntil(w2, function() return finished(w2, s) end, 300, 1 / 15)
		local f2 = w2.find(s, "finish")[1]
		check("rewards", "custom race alone pays 0", f2 and f2.data.cash == 0 and #raceCash(w2) == 0)
		local w3 = newWorld()
		local x = w3.addPlayer("X")
		local y = w3.addPlayer("Y")
		x:SetAttribute("CashMulti", 2)
		startCustom(w3, { x, y }, id)
		driveRace(x, RES[id], 220)
		driveRace(y, RES[id], 190)
		runUntil(w3, function() return finished(w3, x) and finished(w3, y) end, 300, 1 / 15)
		local fx, fy = w3.find(x, "finish")[1], w3.find(y, "finish")[1]
		check("rewards", "custom 1st = CustomShare x 1st, x2 pass", fx and fx.data.cash == RC.reward("Custom", 1, 2, L, 1) * 2, fx and fx.data.cash)
		check("rewards", "custom 2nd = CustomShare x 2nd share", fy and fy.data.cash == RC.reward("Custom", 2, 2, L, 1), fy and fy.data.cash)
		check("rewards", "repeat count saved in the profile", type(x.profile.raceFarm) == "table" and x.profile.raceFarm.n == 1)
		local san = w3.DS.sanitizers[1]
		local p1, p2 = {}, {}
		san.fn(p1, { raceFarm = { n = 3, t = 5 } })
		san.fn(p2, { raceFarm = { n = "x" } })
		check("rewards", "sanitizer (owner RaceService)", san.owner == "RaceService" and p1.raceFarm and p1.raceFarm.n == 3 and p2.raceFarm == nil)
		local w4 = newWorld()
		local q = w4.addPlayer("Q")
		local z = w4.addPlayer("Z")
		startCustom(w4, { q, z }, id)
		local qpath = racePath(RES[id])
		local qlen = 0
		for i = 2, #qpath do
			qlen += (qpath[i] - qpath[i - 1]).Magnitude
		end
		driveRace(q, RES[id], qlen / (RC.minTime(L) * 0.75)) -- (finishes in ~3/4 of the believable minimum)
		runUntil(w4, function() return finished(w4, q) end, 60)
		local fq = w4.find(q, "finish")[1]
		check("rewards", "a finish faster than MinTimeSpeed pays nothing", fq and fq.data.cash == 0, fq and fq.data.time)
		errs(w, "rewards")
		errs(w2, "rewards")
		errs(w3, "rewards")
		errs(w4, "rewards")
	end

	SCEN.decay = function()
		local w = newWorld()
		local RC = w.Config
		local x = w.addPlayer("X")
		local y = w.addPlayer("Y")
		local id = NAME.sky
		local paid = {}
		for _ = 1, 4 do
			local r = startCustom(w, { x, y }, id)
			driveRace(x, r.res, 220)
			driveRace(y, r.res, 190)
			runUntil(w, function() return w.Race:raceOf(x) == nil end, 300, 1 / 15)
			local f = w.find(x, "finish")
			table.insert(paid, f[#f].data.cash)
			w.run(1)
		end
		local L = RC.raceLength(RES[id].length, RES[id].laps)
		local base = RC.reward("Custom", 1, 2, L, 1)
		check("decay", "back to back custom wins pay less each time", paid[1] == base and paid[2] < paid[1] and paid[3] < paid[2] and paid[4] < paid[3], table.concat(paid, ","))
		check("decay", "4th pays about Decay^3 of the 1st", paid[4] <= math.ceil(base * RC.Pay.Decay ^ 2.8 / 10) * 10 and paid[4] >= math.floor(base * RC.Pay.Decay ^ 3 / 10) * 10 - 10, paid[4] .. " of " .. base)
		local n = RC.decayCount(x.profile.raceFarm.n, x.profile.raceFarm.t, x.profile.raceFarm.t + RC.Pay.DecayHalfLife)
		check("decay", "the count halves every DecayHalfLife", math.abs(n - x.profile.raceFarm.n / 2) < 1e-6)
		check("decay", "floor", RC.decayMult(100) == RC.Pay.DecayFloor)
		errs(w, "decay")
	end

	SCEN.home = function()
		local w = newWorld()
		local a = w.addPlayer("A")
		local b = w.addPlayer("B")
		local homeA = a.car.PrimaryPart.Position
		local passenger = w.addPlayer("Rider")
		passenger.seatedIn = a.car
		startCustom(w, { a, b }, NAME.city)
		check("home", "a passenger in a racer's car is put out", passenger.seatedIn == nil)
		check("home", "ghosted on the grid: body parts RaceCars, wheels CarWheels", a.car:GetAttribute("RaceGhost") == true and a.car.PrimaryPart.CollisionGroup == "RaceCars" and a.car:FindFirstChild("Wheel1").CollisionGroup == "CarWheels")
		check("home", "ground track: FLY allowed (no RaceNoFly, abilities not stopped)", a.car:GetAttribute("RaceNoFly") == nil and (a.stopped or 0) == 0)
		w.send(a, "RaceLeave")
		w.run(0.5)
		local tp = w.teleports[#w.teleports]
		check("home", "RaceLeave: back to the saved car spot (normal spawn guard)", tp.p == a and (tp.cf.Position - (homeA - Vector3.new(0, RIDE, 0))).Magnitude < 0.01 and (tp.opts == nil or tp.opts.exact ~= true), tp.cf.Position)
		check("home", "ghost off, RaceNoFly off, attributes cleared, end", a.car:GetAttribute("RaceGhost") == nil and a.car.PrimaryPart.CollisionGroup == "PlayerCars" and a.car:GetAttribute("RaceNoFly") == nil and a:GetAttribute("RaceState") == nil and a:GetAttribute("RaceId") == nil and #w.find(a, "end") == 1)
		check("home", "seated after going home", a.seatedIn == a.car)
		check("home", "the race goes on for B", b:GetAttribute("RaceState") == "Racing")
		local w2 = newWorld()
		local c = w2.addPlayer("OnFoot")
		c.seatedIn = nil
		local d = w2.addPlayer("NoCar", { noCar = true })
		local r2 = startCustom(w2, { c, d }, NAME.sky)
		check("home", "on foot at the count: in the car on the grid", c.seatedIn == c.car and c:GetAttribute("RaceState") == "Racing")
		check("home", "no car at the count: a car spawned on the grid slot", d.car ~= nil and d.seatedIn == d.car and (d.car.PrimaryPart.Position - (r2.res.grid[r2.racers[d].slot].Position + UP * RIDE)).Magnitude < 0.01)
		check("home", "sky track: no RaceNoFly", c.car:GetAttribute("RaceNoFly") == nil)
		w2.send(d, "RaceLeave")
		w2.run(0.5)
		local tp2 = w2.teleports[#w2.teleports]
		check("home", "no saved spot: home = the lot point", tp2.p == d and (tp2.cf.Position - Vector3.new(-500, 0, -500)).Magnitude < 0.01)
		errs(w, "home")
		errs(w2, "home")
	end

	SCEN.police = function()
		local w = newWorld()
		local a = w.addPlayer("Normal")
		local b = w.addPlayer("Friend")
		w.Chase:setMode(a, "Normal")
		local race = startCustom(w, { a, b }, NAME.city)
		check("police", "racing with NORMAL picked: PoliceMode reads None", a:GetAttribute("PoliceMode") == "None" and race ~= nil)
		w.run(20)
		check("police", "no chase starts during the race", w.Chase:heatOf(a) == 0)
		w.Chase:setMode(a, "Hard")
		w.run(1)
		check("police", "a POLICE pick during the race: still no chase, saved", w.Chase:heatOf(a) == 0 and a.profile.settings.police == "Hard")
		w.send(a, "RaceLeave")
		w.run(0.5)
		check("police", "after the race: the mode comes back (the pick)", a:GetAttribute("PoliceMode") == "Hard")
		w.run(7)
		check("police", "no chase inside PoliceGrace", w.Chase:heatOf(a) == 0)
		w.run(2)
		check("police", "chase starts after PoliceGrace", w.Chase:heatOf(a) > 0)
		local c = w.addPlayer("Chased")
		local d = w.addPlayer("Host2")
		w.Chase:setMode(c, "Normal")
		w.run(3)
		w.send(d, "RaceCreate", NAME.city2)
		w.send(d, "RaceInvite", c.UserId)
		check("police", "a chased player gets no invite", #w.find(c, "invite") == 0)
		local e = w.addPlayer("E")
		w.send(d, "RaceInvite", e.UserId)
		w.send(e, "RaceReply", w.find(e, "invite")[1].data.id, true)
		e.arresting = true
		w.send(d, "RaceStart")
		w.run(0.3)
		check("police", "a member under arrest is left out at START", e:GetAttribute("RaceState") == nil and d:GetAttribute("RaceState") == "Count")
		errs(w, "police")
	end

	SCEN.leave = function()
		local w = newWorld()
		local a = w.addPlayer("A")
		local b = w.addPlayer("B")
		local c = w.addPlayer("Inv")
		local race = startCustom(w, { a, b }, NAME.city)
		w.leave(b)
		w.run(0.5)
		check("leave", "disconnect mid-race: out of the race, race goes on", w.Race:raceOf(b) == nil and race.racers[b].left == true and a:GetAttribute("RaceState") == "Racing")
		w.leave(a)
		w.run(0.5)
		check("leave", "everyone gone: race cleaned up, track destroyed", w.Race:raceOf(a) == nil and race.state == "Done" and w.destroys == 1)
		local h = w.addPlayer("H")
		w.send(h, "RaceCreate", NAME.city)
		check("leave", "the track is free again", h:GetAttribute("RaceState") == "Lobby")
		w.send(h, "RaceInvite", c.UserId)
		w.leave(h)
		w.run(0.3)
		check("leave", "host disconnects: lobby closed, its invite withdrawn", c:GetAttribute("RaceInvites") == nil and #w.find(c, "inviteGone") == 1)
		local d = w.addPlayer("D")
		w.send(d, "RaceCreate", NAME.city2)
		w.send(d, "RaceStart")
		w.run(1)
		local nT = #w.teleports
		w.send(d, "RaceLeave")
		w.run(4)
		check("leave", "RaceLeave in the count: end, no teleport, race gone", #w.find(d, "end") == 1 and #w.teleports == nT and d:GetAttribute("RaceState") == nil and w.Race:raceOf(d) == nil)
		errs(w, "leave")
	end

	SCEN.twice = function()
		local w = newWorld()
		local a = w.addPlayer("A")
		local b = w.addPlayer("B")
		local c = w.addPlayer("C")
		local d = w.addPlayer("D")
		local r1 = startCustom(w, { a, b }, NAME.city)
		local r2 = startCustom(w, { c, d }, NAME.sky)
		check("twice", "two races at once on two tracks", r1 and r2 and r1 ~= r2 and r1.state == "Racing" and r2.state == "Racing" and w.builds == 2)
		local e = w.addPlayer("E")
		w.send(e, "RaceCreate", NAME.sky)
		check("twice", "a third on a running track: refused", e:GetAttribute("RaceState") == nil)
		driveRace(c, r2.res, 240)
		driveRace(d, r2.res, 220)
		runUntil(w, function() return r2.state == "Done" end, 300, 1 / 15)
		check("twice", "the sky race ended on its own; the city race goes on", r2.state == "Done" and r1.state == "Racing" and w.destroys == 1, r1.state)
		errs(w, "twice")
	end

	SCEN.ghost = function()
		local w = newWorld()
		local a = w.addPlayer("A")
		local b = w.addPlayer("B")
		startCustom(w, { a, b }, NAME.city)
		local G = "RaceCars"
		local ok = w.collidable(nil, G, "Default") and not w.collidable(nil, G, "PlayerCars") and not w.collidable(nil, G, "Police") and not w.collidable(nil, G, G)
			and not w.collidable(nil, G, "Characters") and not w.collidable(nil, G, "Riders") and not w.collidable(nil, G, "CarWheels") and not w.collidable(nil, G, "RideAssist")
			and not w.collidable(nil, G, "RampFace")
		check("ghost", "RaceCars: the world yes; cars, police, people, wheels, RideAssist, RampFace no", ok)
		errs(w, "ghost")
	end

	-- every track (real kit): data checks + a whole 2-player race through the real service (opts.tracks = { ids } for a few)
	SCEN.tracks = function()
		for _, t in TRACKS do
			if opts.tracks and not table.find(opts.tracks, t.id) then
				continue
			end
			local res = RES[t.id]
			local s = "tracks " .. t.id
			local n = #res.cps
			check(s, "resolved: 8 grid slots, 2+ checkpoints, length", #res.grid >= 8 and n >= 2 and (res.length or 0) > 0, #res.grid .. " / " .. n .. " / " .. tostring(res.length))
			local line = res.cps[n]
			local behindLine = true
			for i = 1, 8 do
				local lp = line.cf:PointToObjectSpace(res.grid[i].Position)
				if res.laps > 1 and not (lp.Z > 0) then
					behindLine = false
				end
			end
			check(s, "circuit: every grid slot behind the start / finish line", res.laps <= 1 or behindLine)
			local back = {}
			for i = 2, n do
				local d = res.cps[i].cf.Position - res.cps[i - 1].cf.Position
				if d:Dot(res.cps[i].cf.LookVector) <= 0 then
					table.insert(back, i)
				end
			end
			info(s, "gates whose LookVector points back toward the gate before (fine on loops / hairpins; else a reversed gate): " .. (if #back == 0 then "none" else table.concat(back, ",")))
			local bad = {}
			for i, cp in res.cps do
				local p = cp.respawn.Position + UP * RIDE
				if (res.killY and p.Y < res.killY) or (KIT and KIT.inCatch(res, p)) then
					table.insert(bad, i)
				end
			end
			check(s, "respawn points above killY and out of the catch boxes", #bad == 0, table.concat(bad, ","))
			local tilted = {}
			for i, cp in res.cps do
				if cp.respawn.UpVector.Y < 0.7 then
					table.insert(tilted, i)
				end
			end
			check(s, "respawn points upright (else the referee falls back to the one before)", #tilted == 0, table.concat(tilted, ","))
			if res.kind == "Sky" then
				check(s, "sky: no catch boxes (removed, user) and a killY", #res.catch == 0 and type(res.killY) == "number", #res.catch)
			end
			-- the sim's straight-line path through the gates: does it dip into a catch box? (then the race below respawns)
			local hits = 0
			if KIT and #res.catch > 0 then
				local path = racePath(res, 1)
				for i = 2, #path do
					for k = 0, 20 do
						local p = path[i - 1]:Lerp(path[i], k / 20) + UP * RIDE
						if KIT.inCatch(res, p) then
							hits += 1
							break
						end
					end
				end
			end
			local w = newWorld()
			local a = w.addPlayer("A")
			local b = w.addPlayer("B")
			local race = startCustom(w, { a, b }, t.id)
			if not race or race.state ~= "Racing" then
				check(s, "race starts", false, race and race.state)
				errs(w, s)
				continue
			end
			check(s, "built with the real TrackKit", (w.buildParts or 0) > 0, w.buildParts)
			driveRace(a, res, 200)
			driveRace(b, res, 170)
			runUntil(w, function() return #w.find(a, "results") > 0 end, 400, 1 / 15)
			local seq = {}
			for _, m in w.find(a, "cp") do
				table.insert(seq, m.data.lap .. "." .. m.data.index)
			end
			local fa, fb = w.find(a, "finish")[1], w.find(b, "finish")[1]
			check(s, "2 racers finish 1st / 2nd, " .. (res.laps * n) .. " checkpoints each", fa and fb and fa.data.pos == 1 and fb.data.pos == 2 and #seq == res.laps * n and #w.find(b, "cp") == res.laps * n,
				#seq .. " / " .. #w.find(b, "cp") .. " cps, respawns " .. #w.find(a, "respawn") .. ", path catch hits " .. hits)
			check(s, "paid", fa and fa.data.cash > 0 and fb and fb.data.cash > 0, fa and (fa.data.cash .. " / " .. fb.data.cash .. " in " .. math.floor(fa.data.time) .. " s"))
			w.run(7)
			check(s, "home, track destroyed", a:GetAttribute("RaceState") == nil and w.destroys == 1)
			errs(w, s)
		end
	end

	-- finish time cut where the car crosses the finish plane, not at the 15 Hz sample
	SCEN.finishtime = function()
		local errsMax, oldMax, n = 0, 0, 0
		local diag = {}
		for _, speed in { 150, 173, 211 } do
			local w = newWorld()
			local a = w.addPlayer("A")
			local b = w.addPlayer("B")
			local id = NAME.city
			local race = startCustom(w, { a, b }, id)
			local res = RES[id]
			local fin = res.cps[#res.cps]
			driveRace(a, res, speed)
			local crossT: number? = nil
			local prevZ, prevT = nil, nil
			local lastLap = false
			runUntil(w, function()
				if a:GetAttribute("RaceLap") == res.laps then
					lastLap = true
				end
				local z = fin.cf:PointToObjectSpace(a.car.PrimaryPart.Position).Z
				if lastLap and crossT == nil and prevZ and prevZ > 0 and z <= 0 and a:GetAttribute("RaceNext") == #res.cps then
					crossT = prevT + (w.t - prevT) * prevZ / (prevZ - z)
				end
				prevZ, prevT = z, w.t
				return finished(w, a)
			end, 400, 1 / 240)
			local f = w.find(a, "finish")[1]
			if f and crossT then
				local err = math.abs((race.startAt + f.data.time) - crossT)
				errsMax = math.max(errsMax, err)
				oldMax = math.max(oldMax, math.abs(f.t - crossT)) -- the old rule: the time of the sample after the line
				n += 1
			else
				-- (why a run didn't count: no finish, or the plane crossing wasn't seen)
				local why = {}
				for _, rs in w.find(a, "respawn") do
					table.insert(why, tostring(rs.data.reason))
				end
				table.insert(diag, ("%d: finish %s, cross %s, next %s/%d, respawns [%s]"):format(speed, tostring(f ~= nil), tostring(crossT ~= nil),
					tostring(a:GetAttribute("RaceNext")), #res.cps, table.concat(why, ",")))
			end
			errs(w, "finishtime")
		end
		check("finishtime", "finish time within 2 ms of the plane crossing (3 speeds)", n == 3 and errsMax < 0.002, ("%d runs, worst %.4f s; at the sample (old rule) %.3f s %s"):format(n, errsMax, oldMax, table.concat(diag, "; ")))
	end

	-- best times per map (Lib/RaceBoard, memory board: the sim is a local file, PlaceId 0)
	SCEN.board = function()
		local w = newWorld()
		local a = w.addPlayer("A")
		local b = w.addPlayer("B")
		local id = NAME.city
		startCustom(w, { a, b }, id)
		local res = RES[id]
		driveRace(a, res, 200)
		driveRace(b, res, 150)
		runUntil(w, function() return #w.find(a, "results") > 0 end, 400, 1 / 15)
		local fa, fb = w.find(a, "finish")[1], w.find(b, "finish")[1]
		check("board", "1st finish: ms = time in ms, best, no prev", fa and fa.data.ms == math.floor(fa.data.time * 1000 + 0.5) and fa.data.best == true and fa.data.prev == nil, fa and fa.data.ms)
		check("board", "1st finish: rank 1, record", fa and fa.data.rank == 1 and fa.data.record == true, fa and fa.data.rank)
		check("board", "2nd finish: best (own first), rank 2, no record", fb and fb.data.best == true and fb.data.rank == 2 and fb.data.record == false, fb and fb.data.rank)
		check("board", "profile.raceBest", a.profile.raceBest and a.profile.raceBest[id] == fa.data.ms)
		local rows = w.find(a, "results")[1].data.rows
		check("board", "results rows carry best", rows[1].best == true and rows[2].best == true)
		w.run(7)
		local q = w.functions.RaceBoard(a, id)
		check("board", "RaceBoard(track): 2 rows, A first, me", q.ok == true and #q.rows == 2 and q.rows[1].userId == a.UserId and q.rows[1].name == "A" and q.me.ms == fa.data.ms and q.me.rank == 1, q.rows and #q.rows)
		check("board", "RaceBoard(unknown)", w.functions.RaceBoard(a, "Nope").ok == false and w.functions.RaceBoard(a, "Nope").why == "track")
		local s1 = w.functions.RaceBoard(a, "*")
		w.run(1)
		local s2 = w.functions.RaceBoard(a, "*")
		check("board", "RaceBoard(*): the map's record", s2.ok == true and s2.tracks[id] and s2.tracks[id].userId == a.UserId and s2.tracks[id].ms == fa.data.ms, s2.tracks[id] and s2.tracks[id].ms)
		check("board", "RaceBoard(*): every map read, not pending", s2.pending == false and s1.ok == true, tostring(s1.pending) .. "/" .. tostring(s2.pending))
		-- a slower second race: no new best, prev = the old one
		startCustom(w, { a, b }, id)
		driveRace(a, res, 120)
		driveRace(b, res, 100)
		runUntil(w, function() return #w.find(a, "results") > 1 end, 600, 1 / 15)
		local fa2 = w.find(a, "finish")[2]
		check("board", "slower race: no best, prev, still rank 1", fa2 and fa2.data.best == false and fa2.data.prev == fa.data.ms and fa2.data.rank == 1 and fa2.data.record == false)
		w.run(7)
		-- a solo Studio debug race counts too
		local c = w.addPlayer("C")
		w.Race.debugStart(id, { c })
		w.run(3.2)
		w.run(2.6)
		driveRace(c, res, 200)
		runUntil(w, function() return finished(w, c) end, 300, 1 / 15)
		local fc = w.find(c, "finish")[1]
		check("board", "solo debug race counts (best, on the board)", fc and fc.data.best == true and fc.data.ms ~= nil and fc.data.rank ~= nil, fc and fc.data.rank)
		errs(w, "board")
	end

	-- a finished racer who drops off a sky road fades back (the catch pads are gone), in the window and in the results
	SCEN.finishedfall = function()
		local w = newWorld({ route = true })
		local a = w.addPlayer("A")
		local b = w.addPlayer("B")
		local id = NAME.sky
		local race = startCustom(w, { a, b }, id)
		local res = RES[id]
		local I = KIT and KIT.internal(race.track)
		if not (I and I.sp) then
			check("finishedfall", "sky spine available (kit = real)", false)
			return
		end
		local st = I.sp.stations
		-- A teleported gate to gate (on the road, never off it), B stays on the grid
		for lap = 1, res.laps do
			for _, cp in res.cps do
				local ch = a.car.PrimaryPart
				ch.CFrame = cp.cf * CFrame.new(0, RIDE, 6)
				w.run(1 / 15 + 0.01, 1 / 60)
				ch.CFrame = cp.cf * CFrame.new(0, RIDE, -6)
				w.run(1 / 15 + 0.01, 1 / 60)
			end
		end
		check("finishedfall", "A finished", finished(w, a))
		local fin = res.cps[#res.cps]
		local wantPos = (fin.respawn or (fin.cf * CFrame.new(0, 0, -14))).Position + UP * RIDE
		-- under the road at a plain road station (killY far below)
		local function dropAt(): Vector3
			for i = 5, #st, 7 do
				if st[i].q == "road" and st[i + 1] and st[i + 1].q == "road" then
					return st[i].p - st[i].u * 24
				end
			end
			return st[2].p - st[2].u * 24
		end
		local nF = #w.find(a, "fade")
		a.car.PrimaryPart.CFrame = CFrame.new(dropAt())
		w.run(1)
		local f1 = w.find(a, "fade")
		check("finishedfall", "finish window: fell off the sky road -> fade, back at the finish respawn", #f1 == nF + 1 and (f1[#f1].data.reason == "fall" or f1[#f1].data.reason == "catch") and (a.car.PrimaryPart.Position - wantPos).Magnitude < 0.01,
			(#f1 - nF) .. " " .. tostring(f1[#f1] and f1[#f1].data.reason))
		-- wide (beside the road, same height): nothing for a finished racer
		local s0 = st[math.floor(#st / 2)]
		a.car.PrimaryPart.CFrame = CFrame.new(s0.p + s0.r * (s0.w / 2 + 120) + s0.u * RIDE)
		w.run(1.5)
		check("finishedfall", "finished racer wide of the road: left alone", #w.find(a, "fade") == nF + 1)
		-- the results (after the window): B DNF, A falls again -> still faded back
		w.run(31)
		check("finishedfall", "results reached", race.state == "Results", race.state)
		a.car.PrimaryPart.CFrame = CFrame.new(dropAt())
		w.run(1)
		local f2 = w.find(a, "fade")
		check("finishedfall", "results: fall -> fade, back at the finish respawn", #f2 == nF + 2 and (a.car.PrimaryPart.Position - wantPos).Magnitude < 0.01, #f2 - nF)
		-- in the last second before going home: no new placement (it could land after the trip home)
		w.run(race.returnAt - w.t - 0.6, 1 / 30)
		a.car.PrimaryPart.CFrame = CFrame.new(dropAt())
		w.run(0.4)
		check("finishedfall", "last second of the results: no new respawn", #w.find(a, "fade") == nF + 2)
		w.run(2)
		check("finishedfall", "home after the results", a:GetAttribute("RaceState") == nil)
		errs(w, "finishedfall")
	end

	-- (main, 2026-11-06; user: "if lets say you miss a checkpoint instantly teleport back too") going through the due gate's
	-- plane beside / over its box = back to the last checkpoint at once (reason "skip": MISSED CHECKPOINT), not at the next gate
	SCEN.miss = function()
		local w = newWorld()
		local a = w.addPlayer("A")
		local b = w.addPlayer("B")
		local id = NAME.sky
		startCustom(w, { a, b }, id)
		local res = RES[id]
		local M = w.Config.Referee.Miss
		check("miss", "Referee.Miss in RaceConfig", type(M) == "table" and M.Side > 0, M)
		a.drive = { path = { off(res.cps[1], 15), off(res.cps[1], -15) }, i = 1, speed = 150 }
		runUntil(w, function() return a.drive.i > #a.drive.path end, 30)
		w.run(0.3)
		check("miss", "passed cp 1", a:GetAttribute("RaceNext") == 2)
		local cp2 = res.cps[2]
		local hx = cp2.size.X / 2
		local back = res.cps[1].respawn.Position + UP * RIDE
		local function pastBeside(lx: number, ly: number): (number, number?)
			local nF = #w.find(a, "fade")
			jump(w, a, (cp2.cf * CFrame.new(lx, ly, 30)).Position)
			local t0 = w.t
			a.drive = { path = { (cp2.cf * CFrame.new(lx, ly, 15)).Position, (cp2.cf * CFrame.new(lx, ly, -60)).Position }, i = 1, speed = 150 }
			local crossAt = nil
			runUntil(w, function()
				if not crossAt and cp2.cf:PointToObjectSpace(a.car.PrimaryPart.Position).Z <= 0 then
					crossAt = w.t
				end
				return #w.find(a, "fade") > nF
			end, 3)
			a.drive = nil
			local f = w.find(a, "fade")
			local fade = if #f > nF then f[#f] else nil
			w.run(0.6)
			return (if fade then fade.t - (crossAt or t0) else -1), (if fade then fade.data.reason else nil)
		end
		local dtB, whyB = pastBeside(hx + 4, 0)
		check("miss", "beside cp 2: back at once (fade within 0.2 s of the plane, MISSED CHECKPOINT)", whyB == "skip" and dtB >= 0 and dtB <= 0.2, string.format("%s %.3f", tostring(whyB), dtB))
		check("miss", "beside cp 2: put at cp 1's respawn, cp 2 still due", (a.car.PrimaryPart.Position - back).Magnitude < 0.01 and a:GetAttribute("RaceNext") == 2)
		local dtO, whyO = pastBeside(0, cp2.size.Y + 8)
		check("miss", "over cp 2: back at once", whyO == "skip" and dtO >= 0 and dtO <= 0.2, string.format("%s %.3f", tostring(whyO), dtO))
		local dtL, whyL = pastBeside(-(hx + 4), 0)
		check("miss", "beside cp 2 (other side): back at once", whyL == "skip" and dtL >= 0 and dtL <= 0.2, string.format("%s %.3f", tostring(whyL), dtL))
		local dtF, whyF = pastBeside(hx + M.Side + 8, 0)
		check("miss", "far beside cp 2 (past Miss.Side): not this gate's business", whyF == nil, whyF)
		jump(w, a, off(cp2, 30))
		a.drive = { path = { off(cp2, 15), off(cp2, -15) }, i = 1, speed = 150 }
		local nF = #w.find(a, "fade")
		runUntil(w, function() return a.drive.i > #a.drive.path end, 30)
		w.run(0.3)
		check("miss", "through cp 2: counted, no fade", a:GetAttribute("RaceNext") == 3 and #w.find(a, "fade") == nF)
		errs(w, "miss")
	end

	-- (main, 2026-11-06; user: "i just got stuck in the map on one of the courses fix that") a car that gets nowhere for
	-- RaceConfig.Stuck.Time goes back to the last checkpoint; never one waiting on the grid or just put back
	SCEN.stuck = function()
		local w = newWorld()
		local a = w.addPlayer("A")
		local b = w.addPlayer("B")
		local id = NAME.sky
		startCustom(w, { a, b }, id)
		local res = RES[id]
		local S = w.Config.Stuck
		check("stuck", "RaceConfig.Stuck", type(S) == "table" and S.Time > 0, S)
		a.drive = { path = { off(res.cps[1], 15), off(res.cps[1], -60) }, i = 1, speed = 150 }
		runUntil(w, function() return a.drive.i > #a.drive.path end, 30)
		local stopAt = w.t
		a.drive = nil
		check("stuck", "passed cp 1, parked 60 past it", a:GetAttribute("RaceNext") == 2)
		runUntil(w, function() return #w.find(a, "fade") > 0 end, S.Time + 2)
		local f = w.find(a, "fade")
		local dt = if f[1] then f[1].t - stopAt else -1
		check("stuck", "parked: back after Stuck.Time (reason stuck)", f[1] ~= nil and f[1].data.reason == "stuck" and dt >= S.Time - 0.25 and dt <= S.Time + 0.3, string.format("%s %.2f", tostring(f[1] and f[1].data.reason), dt))
		w.run(1)
		local want = res.cps[1].respawn.Position + UP * RIDE
		check("stuck", "put at cp 1's respawn", (a.car.PrimaryPart.Position - want).Magnitude < 0.01)
		w.run(S.Time * 2 + 1)
		check("stuck", "sitting at the respawn: not sent there again", #w.find(a, "fade") == 1, #w.find(a, "fade"))
		check("stuck", "B never moved off the grid: never sent back", #w.find(b, "fade") == 0, #w.find(b, "fade"))
		-- rocking 6 studs back and forth for longer than Stuck.Time, 60 past cp 1 again
		jump(w, a, off(res.cps[1], -60))
		local p0 = off(res.cps[1], -60)
		local p1 = p0 + res.cps[1].cf.RightVector * 6
		local nF = #w.find(a, "fade")
		a.drive = { path = { p1, p0 }, i = 1, speed = 20, loop = true }
		runUntil(w, function() return #w.find(a, "fade") > nF end, S.Time + 2)
		a.drive = nil
		local f2 = w.find(a, "fade")
		check("stuck", "rocking on the spot: back too", #f2 == nF + 1 and f2[#f2].data.reason == "stuck", #f2 - nF)
		-- driving on normally is never stuck
		w.run(1)
		local nF2 = #w.find(a, "fade")
		driveRace(a, res, 40)
		w.run(S.Time * 3)
		check("stuck", "driving (40 studs/s): never stuck", #w.find(a, "fade") == nF2, #w.find(a, "fade") - nF2)
		errs(w, "stuck")
	end

	local order = { "notracks", "schedule", "nojoin", "rotation", "eligible", "overflow", "invites", "lobby", "order", "positions", "respawn", "finish", "rewards", "decay", "home", "police", "leave", "twice", "ghost", "tracks", "finishtime", "board", "finishedfall", "miss", "stuck" }
	local want = opts.only or "all"
	for _, name in order do
		if want == "all" or want == name or (type(want) == "table" and table.find(want, name)) then
			local ok, e = pcall(SCEN[name])
			if not ok then
				check(name, "scenario ran", false, e)
			end
		end
	end
	if opts.kit == "real" then
		table.insert(results, 1, "kit = real: " .. NT .. " tracks; city = " .. NAME.city .. ", sky = " .. NAME.sky .. ", city2 = " .. NAME.city2 .. ", sky2 = " .. NAME.sky2)
	end
	return ("%d pass, %d fail\n%s"):format(passN, failN, table.concat(results, "\n"))
end
