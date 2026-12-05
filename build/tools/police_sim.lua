-- build/tools/police_sim.lua: the REAL ChaseService, PoliceService, ArrestService and ChaseConfig, read from disk, on a fake world, fake players and a
-- fake clock, in edit mode (no play test, changes nothing in the place). Fakes: cars and officers move in straight lines, the ground is flat (plus
-- roofs), PoliceRoof / PoliceOffroad / CarPhysics / Traffic are stubs. So it checks the rules (who gets cops, who waits, how the officer runs, where he
-- gets out), never how anything looks or drives. Run it in a Studio nobody is playing in: it blocks that Studio while it runs.
-- Usage (execute_luau): scenario = cap | many | lose | solo | outrun | runpay | nopolice | quitpile | audit | parked | air | airchase | press | airhit | foot | roll | double | hover | carrules | tutorialchase | firstchase | longrun / stocksteps / minutes (only by name, see them); pre = run the old code from a backup folder instead; patch = function(ChaseConfig) to try other numbers
-- return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/build/tools/police_sim.lua?x=" .. os.clock(), true))()({ only = "cap" })
return function(opts: any)
	opts = opts or {}
	local HS = game:GetService("HttpService")
	local BASE = "http://127.0.0.1:58761/"
	local function fetch(path)
		return (string.gsub(HS:GetAsync(BASE .. path .. "?x=" .. os.clock(), true), "\r", ""))
	end
	local PATHS = {
		ChaseConfig = "src/Shared/ChaseConfig.lua",
		HeliConfig = "src/Shared/HeliConfig.lua",
		PoliceFlightConfig = "src/Shared/PoliceFlightConfig.lua",
		Config = "src/Shared/Config.lua",
		PoliceService = "src/Server/Services/PoliceService.lua",
		ChaseService = "src/Server/Services/ChaseService.lua",
		ArrestService = "src/Server/Services/ArrestService.lua",
	}
	local SRC = {}
	for name, path in PATHS do
		-- (a backup folder holds only the files that change: the rest as they are now)
		local ok, text = false, nil
		if opts.pre and name ~= "Config" and name ~= "HeliConfig" and name ~= "PoliceFlightConfig" then
			ok, text = pcall(fetch, opts.pre .. "/" .. name .. ".lua")
		end
		SRC[name] = if ok then text else fetch(path)
	end
	local UP = Vector3.yAxis

	local function newWorld(o: any)
		o = o or {}
		local w: any = { t = 1000, dt = 0.05, players = {}, events = {}, warns = {}, errors = {}, models = {}, officers = {}, made = 0, roofs = o.roofs or {}, speeds = {}, maxAir = 0, startAir = nil }
		local queue = {}
		local fakeOs = { clock = function() return w.t end, time = function() return w.t end }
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
			table.insert(queue, { at = w.t + (s or 0), f = f, args = { ... } })
		end
		function fakeTask.defer(f, ...)
			fakeTask.delay(0, f, ...)
		end
		function fakeTask.wait(s)
			table.insert(queue, { at = w.t + (s or 0), co = coroutine.running() })
			return coroutine.yield()
		end
		local function signal()
			local s: any = { conns = {}, waiters = {} }
			function s:Connect(fn)
				local c = { fn = fn }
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
				local ws = s.waiters
				s.waiters = {}
				for _, co in ws do
					local ok, e = coroutine.resume(co, ...)
					if not ok then
						report(co, e)
					end
				end
				for _, c in table.clone(s.conns) do
					fakeTask.spawn(c.fn, ...)
				end
			end
			function s:Wait()
				table.insert(s.waiters, coroutine.running())
				return coroutine.yield()
			end
			return s
		end
		local RunService = { Heartbeat = signal(), PreSimulation = signal(), IsStudio = function() return true end, IsServer = function() return true end, IsClient = function() return false end }

		-- the ground: flat at 0, roofs from { x0, x1, z0, z1, y }
		local function groundY(x: number, z: number, y: number): number?
			local best: number? = nil
			for _, r in w.roofs do
				if x >= r.x0 and x <= r.x1 and z >= r.z0 and z <= r.z1 and r.y <= y then
					best = math.max(best or -math.huge, r.y)
				end
			end
			return best or (if y >= 0 then 0 else nil)
		end
		w.groundY = groundY

		local TERRAIN: any = {}
		local PART: any = {
			IsA = function(_, c) return c == "BasePart" or c == "Part" or c == "Instance" end,
			SetNetworkOwner = function() end,
			GetDescendants = function() return {} end,
			FindFirstChild = function() return nil end,
		}
		local function fakePart(name: string, cf: CFrame): any
			local data: any = { Name = name, AssemblyLinearVelocity = Vector3.zero, AssemblyAngularVelocity = Vector3.zero, Anchored = false, Size = Vector3.new(7, 1.6, 14.6), AssemblyMass = 16, Parent = true }
			local cfv = cf
			return setmetatable({}, {
				__index = function(_, k)
					if k == "CFrame" then
						return cfv
					elseif k == "Position" then
						return cfv.Position
					end
					local m = PART[k]
					if m ~= nil then
						return m
					end
					return data[k]
				end,
				__newindex = function(_, k, v)
					if k == "CFrame" then
						cfv = v
					elseif k == "Position" then
						cfv = CFrame.new(v) * cfv.Rotation
					else
						data[k] = v
					end
				end,
			})
		end
		local function folder(name: string, parent: any?): any
			local f: any = { Name = name, Parent = parent, children = {} }
			function f:FindFirstChild(n)
				return f.children[n]
			end
			function f:WaitForChild(n)
				return f.children[n]
			end
			function f:GetChildren()
				local out = {}
				for _, m in w.models do
					if m.Parent == f then
						table.insert(out, m)
					end
				end
				return out
			end
			f.IsA = function(_, c) return c == "Folder" end
			return f
		end
		local carsFolder = folder("Cars")
		local fx = folder("ChaseFx")
		fx.children.Officers = folder("Officers", fx)
		local fakeWorkspace: any = {
			Terrain = TERRAIN,
			FallenPartsDestroyHeight = -500,
			Gravity = 196.2,
		}
		TERRAIN.Parent = fakeWorkspace
		function fakeWorkspace:FindFirstChild(n)
			return if n == "Cars" then carsFolder elseif n == "ChaseFx" then fx else nil
		end
		function fakeWorkspace:WaitForChild(n)
			return self:FindFirstChild(n)
		end
		function fakeWorkspace:GetServerTimeNow()
			return w.t
		end
		function fakeWorkspace:GetPartBoundsInBox()
			return {}
		end
		function fakeWorkspace:GetPartBoundsInRadius()
			return {}
		end
		function fakeWorkspace:Raycast(origin: Vector3, dir: Vector3)
			if math.abs(dir.X) + math.abs(dir.Z) > 1e-3 or dir.Y >= 0 then
				return nil -- nothing stands in the way sideways
			end
			local g = groundY(origin.X, origin.Z, origin.Y)
			if g and g >= origin.Y + dir.Y then
				return { Position = Vector3.new(origin.X, g, origin.Z), Instance = TERRAIN, Material = Enum.Material.Grass, Normal = UP, Distance = origin.Y - g }
			end
			return nil
		end

		-- Shared
		local Shared = folder("Shared")
		local Rep = folder("ReplicatedStorage")
		Rep.children.Shared = Shared
		local function stub(parent: any, name: string, mod: any)
			parent.children[name] = { Name = name, Parent = parent, mod = mod }
		end
		local spawnParts = {}
		for x = -4000, 4000, 300 do
			for z = -4000, 4000, 300 do
				local p = fakePart("PoliceSpawn", CFrame.new(x, 0, z))
				table.insert(spawnParts, p)
			end
		end
		local CollectionService = {
			GetTagged = function(_, tag) return if tag == "PoliceSpawn" then spawnParts else {} end,
			HasTag = function() return false end,
			AddTag = function() end,
		}
		local CP: any = { config = { RideHeight = 2.2 } }
		function CP.flat(v: Vector3): Vector3
			local f = Vector3.new(v.X, 0, v.Z)
			return if f.Magnitude > 1e-4 then f.Unit else Vector3.new(0, 0, -1)
		end
		function CP.makeChassis(name: string): any
			local attrs = {}
			local ch = fakePart("Chassis", CFrame.new())
			local m: any = { Name = name, PrimaryPart = ch, IsA = function(_, c) return c == "Model" or c == "Instance" end }
			function m:GetAttribute(k) return attrs[k] end
			function m:SetAttribute(k, v) attrs[k] = v end
			function m:AddPersistentPlayer() end
			function m:RemovePersistentPlayer() end
			function m:PivotTo(cf) ch.CFrame = cf end
			function m:Destroy()
				m.Parent = nil
				ch.Parent = nil
			end
			function m:GetDescendants() return {} end
			function m:FindFirstChild() return nil end
			ch.Parent = m
			table.insert(w.models, m)
			return m
		end
		function CP.new(model: any): any
			return { model = model, chassis = model.PrimaryPart, speed = 0, lastSpeed = 0, steer = 0, grounded = true, near = true }
		end
		function CP.offWire(car: any) return car end
		function CP.refreshFilter() end
		function CP.isWrecked() return false end
		function CP.wreck() end
		function CP.crash() end
		function CP.steerToward(sim: any, point: Vector3, desired: number)
			sim.goal, sim.want = point, desired
			return (if sim.speed < desired - 2 then 1 elseif sim.speed > desired + 6 then -0.7 else 0), 0
		end
		function CP.autopilot(sim: any)
			local target = sim.model:GetAttribute("AutopilotTarget")
			if typeof(target) ~= "Vector3" then
				return (if sim.speed > 2 then -1 else 0), 0
			end
			return CP.steerToward(sim, target, sim.model:GetAttribute("AutopilotSpeed") or 60)
		end
		function CP.step(sim: any, dt: number, throttle: number, _steer: number)
			local ch = sim.chassis
			if ch.Anchored or not ch.Parent then
				return
			end
			local top = sim.model:GetAttribute("TopSpeed") or 100
			local accel = sim.model:GetAttribute("Accel") or 30
			if throttle < -0.05 then
				sim.speed = math.max(0, sim.speed - 110 * dt * -throttle)
			elseif throttle > 0.05 then
				sim.speed = math.min(top, sim.speed + accel * dt)
			end
			local pos = ch.Position
			local dir = CP.flat(ch.CFrame.LookVector)
			if sim.goal then
				local to = sim.goal - pos
				local f = Vector3.new(to.X, 0, to.Z)
				if f.Magnitude > 1 then
					dir = f.Unit
				end
			end
			local g = groundY(pos.X, pos.Z, pos.Y) or 0
			local y = math.max(g + 2.2, pos.Y - 80 * dt)
			local p = Vector3.new(pos.X + dir.X * sim.speed * dt, y, pos.Z + dir.Z * sim.speed * dt)
			ch.CFrame = CFrame.lookAt(p, p + dir)
			ch.AssemblyLinearVelocity = dir * sim.speed
		end
		function CP.fly(sim: any, dt: number, point: Vector3, speed: number)
			local ch = sim.chassis
			if ch.Anchored or not ch.Parent then
				return
			end
			-- (CarPhysics.fly's own numbers: up and down at most 45 studs/s, 1.4 x the flat distance left, 90 studs/s^2, the heading turning at 2.5 /s)
			local pos = ch.Position
			local to = point - pos
			local vy = math.clamp(to.Y * 1.6, -45, 45)
			local horiz = Vector3.new(to.X, 0, to.Z)
			local h = sim.heading or CP.flat(ch.CFrame.LookVector)
			if horiz.Magnitude > 2 then
				h = CP.flat(h:Lerp(horiz.Unit, math.clamp(dt * 2.5, 0, 1)))
			end
			sim.heading = h
			local desired = math.clamp(horiz.Magnitude * 1.4, 0, speed)
			local have = Vector3.new(ch.AssemblyLinearVelocity.X, 0, ch.AssemblyLinearVelocity.Z):Dot(h)
			local s = have + math.clamp(desired - have, -90 * dt, 90 * dt)
			local p = Vector3.new(pos.X + h.X * s * dt, pos.Y + vy * dt, pos.Z + h.Z * s * dt)
			ch.CFrame = CFrame.lookAt(p, p + h)
			ch.AssemblyLinearVelocity = h * s + Vector3.new(0, vy, 0)
			sim.speed = s
		end
		stub(Shared, "CarPhysics", CP)
		stub(Shared, "Traffic", { overlap = function() return false end })
		stub(Shared, "DriveConfig", { RideHeight = 2.2 })
		stub(Shared, "Net", {
			on = function() end,
			fire = function(p, kind, evt)
				if kind == "Event" and type(evt) == "table" then
					table.insert(w.events, { t = w.t, p = p, e = evt })
				end
			end,
			fireAll = function() end,
		})
		stub(Shared, "SafeZone", { at = function() return nil end, stopsPolice = function() return nil end, edgePoint = function() return nil end, Config = { ChaseInZone = "End" } })

		-- Server tree
		local Root = folder("ServerScriptService")
		local Services = folder("Services", Root)
		local Lib = folder("Lib", Root)
		Root.children.Lib = Lib
		Root.children.Services = Services
		stub(Lib, "PoliceRoof", {
			init = function() end,
			update = function() end,
			think = function(cop) return cop.simHover == true end,
			holdInAir = function(cop) return cop.simHover == true end,
			-- (2026-11-14: the calls PoliceService makes since 2026-11-07/09, neutral on this flat ground)
			recycleDistance = function(_, _, dist) return dist end,
			isDown = function(pos) return pos.Y < 9 end,
			carBelow = function() return false end,
			besideThem = function(_, tpos) return tpos, true end,
			settle = function() return false end,
		})
		stub(Lib, "PoliceOffroad", {
			init = function() end,
			update = function() end,
			crossing = function() return false end,
			targetOff = function() return false end,
			clearProps = function() end,
			isProp = function() return false end,
			drive = function() end,
			way = function(_, a, s) return a, s end,
		})

		-- Players, their cars and bodies
		local Players: any = { PlayerAdded = signal(), PlayerRemoving = signal() }
		function w.leave(p: any)
			p.Parent = nil
			local i = table.find(w.players, p)
			if i then
				table.remove(w.players, i)
			end
			Players.PlayerRemoving:Fire(p)
		end
		function Players:GetPlayers()
			return table.clone(w.players)
		end
		function Players:CreateHumanoidModelFromDescription()
			w.made += 1
			if w.officerDelay then
				fakeTask.wait(w.officerDelay)
			end
			local attrs = {}
			local root = fakePart("HumanoidRootPart", CFrame.new())
			local hum: any = { Health = 100, WalkSpeed = 16, AutoRotate = true }
			function hum:MoveTo(p) hum.goal = p end
			local m: any = { Name = "Officer", _root = root, _hum = hum, born = w.t }
			function m:FindFirstChildOfClass(c) return if c == "Humanoid" then hum else nil end
			function m:FindFirstChild(n) return if n == "HumanoidRootPart" then root else nil end
			function m:GetDescendants() return {} end
			function m:PivotTo(cf)
				root.CFrame = cf
				root.AssemblyLinearVelocity = Vector3.zero
				if m.pivoted == nil and w.startAir == nil then
					m.pivoted = true
				end
			end
			function m:SetAttribute(k, v) attrs[k] = v end
			function m:GetAttribute(k) return attrs[k] end
			function m:Destroy()
				m.Parent = nil
				m.destroyed = true
				root.Parent = nil
			end
			root.Parent = m
			table.insert(w.officers, m)
			return m
		end
		function w.addPlayer(name: string, id: number, at: Vector3, profile: any?): any
			local attrs = {}
			local p: any = { Name = name, UserId = id, Parent = Players, CharacterAdded = signal() }
			function p:GetAttribute(k) return attrs[k] end
			function p:SetAttribute(k, v) attrs[k] = v end
			local ch = fakePart("Chassis", CFrame.lookAt(at, at + Vector3.new(0, 0, -1)))
			local carAttrs = { TopSpeed = 120, Owner = id }
			local car: any = { Name = "Roadster_" .. id, PrimaryPart = ch, Parent = carsFolder, IsA = function(_, c) return c == "Model" end }
			function car:GetAttribute(k) return carAttrs[k] end
			function car:SetAttribute(k, v) carAttrs[k] = v end
			function car:GetDescendants() return {} end
			ch.Parent = car
			table.insert(w.models, car)
			p.car = car
			p.riding = true
			local root = fakePart("HumanoidRootPart", CFrame.new(at + Vector3.new(-6, 1, 0)))
			local hum: any = { Health = 100, WalkSpeed = 16 }
			p.root = root
			local char: any = { Name = name }
			function char:FindFirstChildOfClass(c) return if c == "Humanoid" then hum else nil end
			function char:FindFirstChild(n) return if n == "HumanoidRootPart" then root else nil end
			p.Character = char
			p.profile = profile or { levels = {}, equipped = {}, owned = {}, settings = { police = "None" }, chases = 3 }
			table.insert(w.players, p)
			return p
		end
		local CharacterService: any = {}
		function CharacterService:bodyOf(p) return if p.riding then p.car.PrimaryPart else p.root end
		function CharacterService:rideOf(p)
			if p.riding then
				return p.car, "DriverSeat"
			end
			return nil, nil
		end
		function CharacterService:isDriving(p) return p.riding == true end
		function CharacterService:root(p) return p.root end
		function CharacterService:doorPoint(car)
			local cf = car.PrimaryPart.CFrame
			local q = cf:PointToWorldSpace(Vector3.new(-6, 0, 0.5))
			local g = groundY(q.X, q.Z, q.Y + 6)
			local at = if g and g >= q.Y - 34 then Vector3.new(q.X, g + 3.2, q.Z) else car.PrimaryPart.Position + Vector3.new(0, 4, 0)
			return CFrame.lookAt(at, at + CP.flat(cf.LookVector))
		end
		function CharacterService:openDriverDoor() end
		function CharacterService:unseat(p) p.riding = false end
		function CharacterService:seat(p) p.riding = true end
		stub(Services, "CharacterService", CharacterService)
		stub(Services, "VehicleService", { getCar = function(_, p) return p.car end, setSpiked = function() end })
		stub(Services, "DataService", {
			get = function(_, p) return p.profile end,
			addCash = function(_, p, n) p.cash = (p.cash or 0) + n end,
			fine = function(_, p, n) p.cash = (p.cash or 0) - n return n end,
			push = function() end,
			recordChase = function(_, p, earned, _seconds, notCaught)
				p.best = math.max(p.best or 0, earned)
				if not notCaught then
					p.profile.chases = (p.profile.chases or 0) + 1
				end
			end,
			OnProfileReady = function() end,
			beforeRelease = function() end,
		})
		stub(Services, "ProgressionService", {
			record = function(_, p, metric, n)
				p.quests = p.quests or {}
				p.quests[metric] = (p.quests[metric] or 0) + n
			end,
		})

		local services = {
			Players = Players,
			RunService = RunService,
			ReplicatedStorage = Rep,
			CollectionService = CollectionService,
			PhysicsService = { RegisterCollisionGroup = function() end },
			StarterPlayer = { CharacterWalkSpeed = 16, CharacterJumpPower = 50, CharacterJumpHeight = 7.2 },
		}
		local fakeGame = { GetService = function(_, n) return assert(services[n], n) end }
		local params = { new = function() return {} end }
		local function fakeRequire(h: any)
			if h.mod == nil then
				local fn = assert(loadstring(SRC[h.Name], "=" .. h.Name))
				setfenv(fn, h.env)
				h.mod = fn()
			end
			return h.mod
		end
		local function module(parent: any, name: string)
			local h: any = { Name = name, Parent = parent }
			h.env = setmetatable({
				game = fakeGame,
				workspace = fakeWorkspace,
				script = h,
				require = fakeRequire,
				os = fakeOs,
				task = fakeTask,
				RaycastParams = params,
				OverlapParams = params,
				warn = function(...)
					local parts = table.pack(...)
					for i = 1, parts.n do
						parts[i] = tostring(parts[i])
					end
					table.insert(w.warns, table.concat(parts, " "))
				end,
			}, { __index = getfenv() })
			parent.children[name] = h
			return h
		end
		module(Shared, "Config")
		module(Shared, "HeliConfig")
		module(Shared, "PoliceFlightConfig")
		-- (2026-11-14, the helicopters: opts.heli "none" = none over anyone, the cops' teleports thinned; "follow" = one over everyone)
		if opts.heli then
			stub(Services, "HeliService", { thins = function() return opts.heli ~= "follow" end, following = function() return opts.heli == "follow" end })
		end
		local CCh = module(Shared, "ChaseConfig")
		local PSh = module(Services, "PoliceService")
		local CSh = module(Services, "ChaseService")
		local ASh = module(Services, "ArrestService")
		w.CC = fakeRequire(CCh)
		if opts.patch then
			opts.patch(w.CC) -- (longrun: try other numbers without touching the files)
		end
		w.CC.Difficulty.Extreme.Unlock = nil
		w.CC.Difficulty.Insane.Unlock = nil
		function w.boot()
			w.PS, w.CS, w.AS = fakeRequire(PSh), fakeRequire(CSh), fakeRequire(ASh)
			for _, s in { w.PS, w.CS, w.AS } do
				s:Init()
			end
			for _, s in { w.PS, w.CS, w.AS } do
				s:Start()
			end
		end
		-- one step of the world
		function w.step()
			local dt = w.dt
			w.t += dt
			local due = {}
			for i = #queue, 1, -1 do
				if queue[i].at <= w.t then
					table.insert(due, table.remove(queue, i))
				end
			end
			for i = #due, 1, -1 do
				local q = due[i]
				if q.co then
					local ok, e = coroutine.resume(q.co)
					if not ok then
						report(q.co, e)
					end
				else
					fakeTask.spawn(q.f, table.unpack(q.args))
				end
			end
			RunService.PreSimulation:Fire(dt)
			-- players
			for _, p in w.players do
				if p.motion then
					p.motion(p, dt)
				end
			end
			-- officers: straight at their goal at WalkSpeed, gravity
			for _, m in w.officers do
				if m.Parent and not m.destroyed then
					local root, hum = m._root, m._hum
					local pos = root.Position
					local g = groundY(pos.X, pos.Z, pos.Y - 2.9) or -1000
					local air = pos.Y - 3 - g
					if m.firstAir == nil then
						m.firstAir = air
						w.startAir = math.max(w.startAir or 0, air)
					end
					w.maxAir = math.max(w.maxAir, air)
					local key = math.floor(hum.WalkSpeed * 10 + 0.5) / 10
					w.speeds[key] = (w.speeds[key] or 0) + dt
					local v = Vector3.zero
					if hum.goal then
						local to = Vector3.new(hum.goal.X - pos.X, 0, hum.goal.Z - pos.Z)
						if to.Magnitude > 0.5 then
							v = to.Unit * math.min(hum.WalkSpeed, to.Magnitude / dt)
						end
					end
					local y = if air > 0.1 then math.max(g + 3, pos.Y - 60 * dt) else g + 3
					root.CFrame = CFrame.new(pos.X + v.X * dt, y, pos.Z + v.Z * dt) * root.CFrame.Rotation
					root.AssemblyLinearVelocity = v
				end
			end
			RunService.Heartbeat:Fire(dt)
		end
		function w.run(seconds: number, each: any?)
			local n = math.floor(seconds / w.dt + 0.5)
			for i = 1, n do
				w.step()
				if each then
					each(i * w.dt)
				end
			end
		end
		-- this player's cops: how many, waiting, moving, nearest
		function w.cops(p: any)
			local n, hold, moving, near, flying = 0, 0, 0, math.huge, 0
			local body = CharacterService:bodyOf(p)
			for _, c in w.PS:cops() do
				if c.target == p and c.chassis.Parent then
					n += 1
					if c.holding then
						hold += 1
					end
					if c.flying then
						flying += 1
					end
					if c.chassis.AssemblyLinearVelocity.Magnitude > 8 then
						moving += 1
					end
					near = math.min(near, (c.chassis.Position - body.Position).Magnitude)
				end
			end
			return n, hold, moving, near, flying
		end
		function w.bustedAt(p: any): number?
			for _, ev in w.events do
				if ev.p == p and ev.e.type == "Busted" then
					return ev.t
				end
			end
			return nil
		end
		return w
	end

	-- motions
	local function circle(center: Vector3, radius: number, speed: number)
		local a = 0
		return function(p: any, dt: number)
			local ch = p.car.PrimaryPart
			if ch.Anchored or not p.riding then
				return
			end
			a += speed / radius * dt
			local pos = center + Vector3.new(math.cos(a) * radius, 2.2, math.sin(a) * radius)
			local dir = Vector3.new(-math.sin(a), 0, math.cos(a))
			ch.CFrame = CFrame.lookAt(pos, pos + dir)
			ch.AssemblyLinearVelocity = dir * speed
		end
	end
	local function line(dir: Vector3, speed: number)
		return function(p: any, dt: number)
			local part = if p.riding then p.car.PrimaryPart else p.root
			if part.Anchored then
				return
			end
			local pos = part.Position + dir * speed * dt
			part.CFrame = CFrame.lookAt(pos, pos + dir)
			part.AssemblyLinearVelocity = dir * speed
		end
	end

	local rows: { string } = {}
	local fails = 0
	local function say(s: string)
		table.insert(rows, s)
	end
	local function check(name: string, ok: boolean, detail: any?)
		if not ok then
			fails += 1
		end
		say((if ok then "ok   " else "FAIL ") .. name .. (if detail ~= nil then " | " .. tostring(detail) else ""))
	end
	local function speedsText(w: any): string
		local out = {}
		for k, v in w.speeds do
			table.insert(out, { k, v })
		end
		table.sort(out, function(a, b) return a[1] < b[1] end)
		local s = {}
		for _, e in out do
			table.insert(s, string.format("%.1f (%.1fs)", e[1], e[2]))
		end
		local list = table.concat(s, ", ")
		return #out .. " speed(s): " .. string.sub(list, 1, 160)
	end
	local function close(w: any)
		for _, e in w.errors do
			say("ERROR " .. string.sub(e, 1, 300))
			fails += 1
		end
		for _, e in w.warns do
			say("WARN " .. string.sub(e, 1, 300))
			fails += 1
		end
	end

	local S: any = {}

	-- Several players chased at once: nobody left with no cops
	function S.cap()
		local w = newWorld()
		local A = w.addPlayer("A_insane", 1, Vector3.new(-2500, 2.2, 0))
		local B = w.addPlayer("B_hard", 2, Vector3.new(0, 2.2, 0))
		local C = w.addPlayer("C_normal", 3, Vector3.new(2500, 2.2, 0))
		A.motion = circle(Vector3.new(-2500, 0, 0), 600, 90) -- (faster than INSANE's BoxSpeed 70: at 70 its pack boxes them in and, since 2026-11-05, that is an arrest)
		B.motion = circle(Vector3.new(0, 0, 0), 600, 70)
		C.motion = circle(Vector3.new(2500, 0, 0), 600, 70)
		w.boot()
		w.CS:setMode(A, "Insane")
		local zero = { [A] = 0, [B] = 0, [C] = 0 }
		local tot = { [A] = 0, [B] = 0, [C] = 0 }
		local n = 0
		local function line2(t)
			local a, b, c = w.cops(A), w.cops(B), w.cops(C)
			say(string.format("%4.0f s  INSANE level %d: %2d cops | HARD level %d: %2d cops | NORMAL level %d: %2d cops | server %d", t, A:GetAttribute("Heat") or 0, a, B:GetAttribute("Heat") or 0, b, C:GetAttribute("Heat") or 0, c, #w.PS:cops()))
		end
		local t = 0
		local function go(secs)
			for _ = 1, secs do
				w.run(1)
				t += 1
				if t % 20 == 0 then
					line2(t)
				end
				if t > 90 then
					n += 1
					for _, p in { A, B, C } do
						local k = w.cops(p)
						tot[p] += k
						if k == 0 then
							zero[p] += 1
						end
					end
				end
			end
		end
		go(20)
		w.CS:setMode(B, "Hard")
		go(20)
		w.CS:setMode(C, "Normal")
		go(120)
		say(string.format("last %d s, cops on average: INSANE %.1f, HARD %.1f, NORMAL %.1f; seconds with none: %d, %d, %d", n, tot[A] / n, tot[B] / n, tot[C] / n, zero[A], zero[B], zero[C]))
		check("the last one in has cops", zero[C] == 0, zero[C] .. " s with none")
		check("nobody has none", zero[A] + zero[B] + zero[C] == 0)
		-- (what it wants at the level it has reached: the levels spread out over 14 minutes since 2026-11-06, so not level 5 by now)
		local wantC = w.CC.Difficulty.Normal.Units[math.clamp(C:GetAttribute("Heat") or 1, 1, 5)]
		check("NORMAL gets what it wants (" .. tostring(wantC) .. ")", tot[C] / n >= wantC - 0.5, tot[C] / n)
		check("the server stays under its cap", #w.PS:cops() <= w.CC.Chase.GlobalPoliceCap, #w.PS:cops())
		close(w)
	end

	-- Six players on HARD: it goes round evenly
	function S.many()
		local w = newWorld()
		local list = {}
		for i = 1, 6 do
			local c = Vector3.new(-6000 + i * 1800, 0, 0)
			local p = w.addPlayer("P" .. i, i, c + Vector3.new(0, 2.2, 0))
			p.motion = circle(c, 500, 70)
			table.insert(list, p)
		end
		w.boot()
		for i, p in list do
			w.CS:setMode(p, "Hard")
			w.run(6)
			if i == 6 then
				break
			end
		end
		w.run(150)
		local min, max, txt = math.huge, 0, {}
		for _, p in list do
			local k = w.cops(p)
			min, max = math.min(min, k), math.max(max, k)
			table.insert(txt, k)
		end
		say("cops per player after 3 minutes: " .. table.concat(txt, ", ") .. " | server " .. #w.PS:cops())
		check("everyone has at least 3", min >= 3, min)
		check("nobody has 2+ more than another", max - min <= 1, max - min)
		close(w)
	end

	-- One player: as before, the whole pack
	function S.solo()
		local w = newWorld()
		local p = w.addPlayer("A", 1, Vector3.new(0, 2.2, 0))
		p.motion = circle(Vector3.zero, 900, 90) -- (over INSANE's BoxSpeed 70: boxed in is an arrest since 2026-11-05)
		w.boot()
		w.CS:setMode(p, "Insane")
		w.run(170)
		local n = w.cops(p)
		say("INSANE alone at level " .. tostring(p:GetAttribute("Heat")) .. ": " .. n .. " cops, server " .. #w.PS:cops())
		-- (the pack for the level it has reached: INSANE's level 5 comes at 7 minutes since 2026-11-06)
		local want = w.CC.Difficulty.Insane.Units[math.clamp(p:GetAttribute("Heat") or 1, 1, 5)]
		check("alone: the whole pack (" .. tostring(want) .. ")", n >= want, n)
		close(w)
	end

	-- A parked car on each difficulty: caught, one officer, one set speed, on the ground
	function S.parked()
		for _, name in { "First", "Normal", "Hard", "HardUpgraded", "Extreme", "Insane" } do
			local w = newWorld()
			local prof: any = { levels = {}, equipped = {}, owned = {}, settings = { police = "None" }, chases = 3 }
			if name == "First" then
				prof.chases = 0
			elseif name == "HardUpgraded" then
				prof.levels = { Speed = 5, Handling = 5 }
			end
			local p = w.addPlayer("A", 1, Vector3.new(0, 2.2, 0), prof)
			w.boot()
			local mode = if name == "First" then "Normal" elseif name == "HardUpgraded" then "Hard" else name
			w.CS:setMode(p, mode)
			local arrestAt, cuffAt, bar = nil, nil, {}
			local start = w.t
			-- (a first ever chase catches nobody in its first minute since 2026-11-06, ChaseConfig.FirstChase: it gets 100 s)
			w.run(if name == "First" then 100 else 60, function()
				if not arrestAt and p:GetAttribute("Arrest") ~= nil then
					arrestAt = w.t
				end
				local a = p:GetAttribute("Arrest")
				if a and bar[#bar] ~= a then
					table.insert(bar, a)
				end
				if not cuffAt and p:GetAttribute("Cuffed") ~= nil then
					cuffAt = w.t
				end
			end)
			local busted = w.bustedAt(p)
			local alive = 0
			for _, m in w.officers do
				if not m.destroyed then
					alive += 1
				end
			end
			say(string.format("%-12s officer out %.1f s, cuffs +%.1f s, caught +%.1f s | %s | officers made %d, left %d | bar %s", name, (arrestAt or start) - start, (cuffAt or start) - (arrestAt or start), (busted or start) - (arrestAt or start), speedsText(w), w.made, alive, table.concat(bar, " ")))
			check(name .. ": caught", busted ~= nil)
			local count = 0
			for _ in w.speeds do
				count += 1
			end
			check(name .. ": one set run speed", count == 1, count)
			check(name .. ": on the ground", w.maxAir < 1, w.maxAir)
			check(name .. ": one officer, none left", w.made == 1 and alive == 0, w.made .. " / " .. alive)
			check(name .. ": back in the car, chase over", p.riding and p:GetAttribute("Cuffed") == nil and (p:GetAttribute("Heat") or 0) == 0 and not p.car.PrimaryPart.Anchored)
			close(w)
		end
	end

	-- How long a parked car has from the first cop of theirs within CopRadius until there's no getting away (its car anchored: the old officer
	-- at the door, since 2026-11-05 the full bar) and until caught. By name only; opts.runs = how many of each (default 3)
	function S.committime()
		for _, name in { "Normal", "Hard", "HardHalf", "HardUpgraded", "Extreme", "Insane" } do
			local commits, caughts, holds, fills = {}, {}, {}, {}
			for _ = 1, (opts.runs or 3) do
				local w = newWorld()
				local prof: any = { levels = {}, equipped = {}, owned = {}, settings = { police = "None" }, chases = 3 }
				if name == "HardUpgraded" then
					prof.levels = { Speed = 5, Handling = 5 }
				elseif name == "HardHalf" then
					prof.levels = { Speed = 2, Handling = 2 }
				end
				local p = w.addPlayer("A", 1, Vector3.new(0, 2.2, 0), prof)
				w.boot()
				local mode = if string.sub(name, 1, 4) == "Hard" then "Hard" else name
				w.CS:setMode(p, mode)
				local d = w.CS:difficultyOf(p) or w.CC.Difficulty[mode]
				local t0, tA, hs, tF = nil, nil, nil, nil
				w.run(90, function()
					if hs == nil and (p:GetAttribute("Heat") or 0) > 0 then
						hs = w.t
					end
					if t0 == nil and hs then
						local _, _, _, near = w.cops(p)
						local grace = d.StartGrace or w.CC.Chase.StartGrace
						if near <= d.PullOver.CopRadius and w.t - hs >= grace then
							t0 = w.t
						end
					end
					if tA == nil and p.car.PrimaryPart.Anchored then
						tA = w.t
					end
					local ar = p:GetAttribute("Arrest")
					if tF == nil and ar and ar >= 0.8 then
						tF = w.t -- (the bar near full: the end of its fill, before the wait at the door)
					end
				end)
				local busted = w.bustedAt(p)
				if t0 and tA then
					table.insert(commits, string.format("%.1f", tA - t0))
				end
				if t0 and tF then
					table.insert(fills, string.format("%.1f", tF - t0))
				end
				if t0 and busted then
					table.insert(caughts, string.format("%.1f", busted - t0))
				end
				table.insert(holds, string.format("%.2f", d.PullOver.Hold))
				close(w)
			end
			say(string.format("%-12s Hold %s: bar near full %s s after the first cop is near, no getting away %s s, caught %s s", name, table.concat(holds, "/"), table.concat(fills, ", "), table.concat(commits, ", "), table.concat(caughts, ", ")))
		end
	end

	-- Hanging in the air (the car on FLY) with flying cops at its level on 4 and 5 stars: the bar doesn't fill in the air (Chase.CatchBelow,
	-- 2026-11-05 evening: a full bar is the arrest, and before that day nobody was caught in the air), and no officer comes up there
	function S.air()
		for _, name in { "Extreme", "Insane" } do
			local w = newWorld()
			local p = w.addPlayer("A", 1, Vector3.new(0, 60, 0))
			p.car:SetAttribute("Flying", true)
			w.boot()
			w.CS:setMode(p, name)
			local maxPull = 0
			w.run(25, function()
				local pull = p:GetAttribute("PullOver")
				if pull then
					maxPull = math.max(maxPull, pull)
				end
			end)
			local busted = w.bustedAt(p)
			say(string.format("%s, up at y 60 for 25 s: bar highest %.2f, officers made %d, caught: %s", name, maxPull, w.made, tostring(busted ~= nil)))
			-- (11/4 cops, back 2026-11-06: AirFill fills the bar up there, the officer only ever comes on the ground)
			check(name .. ": no officer in the air, not caught up there", busted == nil and w.made == 0, maxPull)
			close(w)
		end
	end

	-- Flying fast (FLY on, 150 studs/s): 4 and 5 stars' cops fly after it and get to it, but nothing fills the bar in the air (Chase.CatchBelow,
	-- 2026-11-05 evening), so nobody is caught up there on any difficulty
	function S.airchase()
		for _, name in { "Extreme", "Insane", "Hard", "Normal" } do
			local w = newWorld()
			local p = w.addPlayer("A", 1, Vector3.new(-2500, 45, 0))
			p.car:SetAttribute("Flying", true)
			p.motion = line(Vector3.new(1, 0, 0), 150)
			w.boot()
			w.CS:setMode(p, name)
			local maxPull, minNear = 0, math.huge
			for _ = 1, 40 do
				w.run(1, function()
					local pull = p:GetAttribute("PullOver")
					if pull then
						maxPull = math.max(maxPull, pull)
					end
				end)
				local _, _, _, near = w.cops(p)
				minNear = math.min(minNear, near)
			end
			local k, _, _, near, fl = w.cops(p)
			say(string.format("%-8s 40 s at 150 studs/s in the air: %d cops, %d flying, nearest now %.0f, closest %.0f, bar highest %.2f, officers %d, caught %s", name, k, fl, near, minNear, maxPull, w.made, tostring(w.bustedAt(p) ~= nil)))
			check(name .. ": no officer in the air, nobody caught", w.made == 0 and w.bustedAt(p) == nil, maxPull)
			if name == "Hard" or name == "Normal" then
				check(name .. ": no bar in the air", maxPull == 0, maxPull)
			end
			if name == "Extreme" or name == "Insane" then
				check(name .. ": its flying cops still get to the car", minNear <= 40, math.floor(minNear))
			end
			close(w)
		end
	end

	-- On the ground at 50 studs/s with the pack on them: the bar fills only under Chase.CatchBelow (14), so a box-in at 50 catches nobody on any
	-- difficulty (2026-11-05 evening; before 11-05 the officer could never open the door of a car doing 50)
	function S.press()
		for _, name in { "Extreme", "Insane", "Hard" } do
			local w = newWorld()
			local p = w.addPlayer("A", 1, Vector3.new(-2500, 2.2, 0))
			p.motion = line(Vector3.new(1, 0, 0), 50)
			w.boot()
			w.CS:setMode(p, name)
			local maxPull = 0
			w.run(60, function()
				local pull = p:GetAttribute("PullOver")
				if pull then
					maxPull = math.max(maxPull, pull)
				end
			end)
			say(string.format("%-8s 60 s at 50 studs/s on the ground: bar highest %.2f, officers %d, caught %s", name, maxPull, w.made, tostring(w.bustedAt(p) ~= nil)))
			check(name .. ": not caught at 50 (the officer only comes to a slow car)", w.bustedAt(p) == nil, maxPull)
			close(w)
		end
	end

	-- The real airHit (PoliceController) and the real "airhit" branch of Arcade.crash on fakes: what a flying cop does to a car in the air
	function S.airhit()
		local cfg = assert(loadstring(fetch("src/Shared/DriveConfig.lua"), "=DriveConfig"))()
		local cc = newWorld().CC
		local arcadeSrc = fetch("src/Shared/AChassis/Arcade.lua")
		local s0 = assert(string.find(arcadeSrc, "function Arcade.crash", 1, true))
		local s1 = assert(string.find(arcadeSrc, "-- A cop chasing me blocks my car (PoliceController blockHold", s0, true))
		local clockNow = 100
		local fakeOs = { clock = function() return clockNow end }
		local crashEnv: any = setmetatable({
			Arcade = {},
			C = cfg.AChassis,
			cfgAll = cfg,
			Y = Vector3.yAxis,
			os = fakeOs,
			flat = function(v) return Vector3.new(v.X, 0, v.Z).Unit end,
			addVelocity = function(a, dv) a.chassis.AssemblyLinearVelocity += dv end,
			addSpin = function(a) a.spun = true end,
		}, { __index = getfenv() })
		local crashFn = assert(loadstring(string.sub(arcadeSrc, s0, s1 - 1) .. "\nreturn Arcade.crash", "=Arcade.crash"))
		setfenv(crashFn, crashEnv)
		local realCrash = crashFn()

		local function part(cf, v)
			return { CFrame = cf, Position = cf.Position, AssemblyLinearVelocity = v }
		end
		local attrs: any = { ChaseDifficulty = "Extreme" }
		local me = { UserId = 7, GetAttribute = function(_, k) return attrs[k] end }
		local a: any = { airborne = true, flying = true }
		local crashes = 0
		local dcMod = {
			sim = function() return { arcade = a } end,
			crash = function(change, sev, theirs, mode)
				crashes += 1
				realCrash(a, change, sev, theirs, mode)
			end,
		}
		local function overlap(cfA, halfA, cfB, halfB)
			local function fl(v) return Vector3.new(v.X, 0, v.Z).Unit end
			local axes = { fl(cfA.RightVector), fl(cfA.LookVector), fl(cfB.RightVector), fl(cfB.LookVector) }
			local d = cfB.Position - cfA.Position
			if math.abs(d.Y) > 8 then
				return false
			end
			d = Vector3.new(d.X, 0, d.Z)
			for _, ax in axes do
				local ra = math.abs(axes[1]:Dot(ax)) * halfA.X + math.abs(axes[2]:Dot(ax)) * halfA.Y
				local rb = math.abs(axes[3]:Dot(ax)) * halfB.X + math.abs(axes[4]:Dot(ax)) * halfB.Y
				if math.abs(d:Dot(ax)) > ra + rb then
					return false
				end
			end
			return true
		end
		local any = setmetatable({}, { __index = function() return function() end end })
		local sent = {} -- (Net.send's remote names: the air pass's report)
		local netRec = setmetatable({ send = function(name) table.insert(sent, name) end }, { __index = function() return function() end end })
		local kids: any = {
			Visuals = any, PoliceCar = any, Net = netRec, CopView = any,
			ViewCull = { MARGIN = 0 },
			Traffic = { overlap = overlap },
			ChaseConfig = cc,
			DriveConfig = cfg,
		}
		local Shared = { WaitForChild = function(_, n) return { mod = kids[n] } end }
		local services: any = {
			RunService = any, Players = { LocalPlayer = me, GetPlayers = function() return {} end }, Debris = any,
			ReplicatedStorage = { WaitForChild = function() return Shared end },
			UserInputService = { TouchEnabled = false, KeyboardEnabled = true },
		}
		local env: any = setmetatable({
			game = { GetService = function(_, n) return services[n] end },
			script = { Parent = { FindFirstChild = function(_, n) return if n == "DriveController" then { mod = dcMod } else nil end } },
			require = function(h) return h.mod end,
			os = fakeOs,
		}, { __index = getfenv() })
		local pcFn = assert(loadstring(fetch("src/Client/Controllers/PoliceController.lua"), "=PoliceController"))
		setfenv(pcFn, env)
		local PC = pcFn()
		local T = PC.debugAirHit
		local copAttrs: any = { Flying = true, TargetId = 7 }
		local cop = { GetAttribute = function(_, k) return copAttrs[k] end }
		local AH = cc.Police.AirHit

		-- which cases count
		check("a flying cop of mine, my car in the air, EXTREME", T.applies(cop) ~= nil)
		attrs.ChaseDifficulty = "Insane"
		check("the same on INSANE", T.applies(cop) ~= nil)
		for _, d in { "Hard", "Normal" } do
			attrs.ChaseDifficulty = d
			check(d .. ": no", T.applies(cop) == nil)
		end
		attrs.ChaseDifficulty = "Extreme"
		a.airborne = false
		check("wheels down: no", T.applies(cop) == nil)
		a.airborne = true
		copAttrs.Flying = false
		check("a cop on the ground: no", T.applies(cop) == nil)
		copAttrs.Flying = true
		copAttrs.TargetId = 8
		check("someone else's cop: no", T.applies(cop) == nil)
		copAttrs.TargetId = 7

		-- too far above: nothing
		local at = CFrame.lookAt(Vector3.new(0, 50, 0), Vector3.new(0, 50, -1))
		local mine = part(at, Vector3.new(0, 10, -150))
		a.chassis, a.heading = mine, Vector3.new(0, 0, -1)
		T.hit(part(at + Vector3.new(0, AH.Reach + 2, 0), Vector3.new(0, 0, -170)), mine, clockNow)
		check("a cop higher than Reach: nothing", crashes == 0, crashes)
		-- beside the car: nothing
		T.hit(part(at + Vector3.new(20, 0, 0), Vector3.new(0, 0, -170)), mine, clockNow)
		check("a cop 20 studs beside: nothing", crashes == 0, crashes)
		-- touching
		T.hit(part(at + Vector3.new(0, 1, 9), Vector3.new(0, 0, -180)), mine, clockNow)
		local v = mine.AssemblyLinearVelocity
		say(string.format("hit from behind at 150 studs/s, climbing 10: now %.0f studs/s forward, %.0f sideways, %.0f up; FLY %s, endFly %s, spun %s", -v.Z, v.X, v.Y, tostring(a.flying), tostring(a.endFly), tostring(a.spun == true)))
		check("knocked down", crashes == 1 and math.abs(v.Y + AH.Down) < 0.01, v.Y)
		check("FLY out", a.flying == false and a.endFly == true)
		check("loses speed, keeps most", math.abs(-v.Z - (150 * AH.Keep + AH.Side)) < 0.5, -v.Z)
		check("no wreck, no spin", a.spun ~= true and (a.wreckUntil or 0) == 0)
		check("not counted as an impact", a.lastVel == v)
		-- not again at once
		T.hit(part(at + Vector3.new(0, 1, 9), Vector3.new(0, 0, -180)), mine, clockNow + 0.5)
		check("no second hit inside Every", crashes == 1, crashes)
		T.hit(part(at + Vector3.new(0, 1, 9), Vector3.new(0, 0, -180)), mine, clockNow + AH.Every + 0.1)
		check("again after Every", crashes == 2, crashes)

		-- my car goes through cops (Police.PassThrough, 2026-11-05 night, user: "make it so you can hit cops and go though them"): a cop chasing
		-- me straight ahead doesn't block, and a ram keeps Crash.RamCopKeep of my speed
		-- (2026-11-06: the 11/4 blocking again, but from Police.BlockBelow of my own speed I crash through a cop ahead: "make it so you can crash into
		-- cop cars at fast speeds and go past them")
		local blockAhead = PC.debugBlock
		local ahead = CFrame.lookAt(Vector3.new(0, 2.2, 0), Vector3.new(0, 2.2, -1))
		local copAhead = part(ahead + Vector3.new(0, 0, -12), Vector3.new(0, 0, -20))
		attrs.ChaseDifficulty = "Hard"
		local slowBlocks = blockAhead and blockAhead(cop, copAhead, part(ahead, Vector3.new(0, 0, -50)), Vector3.new(0, 0, -1))
		local fastBlocks = blockAhead and blockAhead(cop, copAhead, part(ahead, Vector3.new(0, 0, -100)), Vector3.new(0, 0, -1))
		check("HARD: a cop chasing me dead ahead blocks me at 50", slowBlocks == true, slowBlocks)
		check("HARD: not at 100 (BlockBelow " .. tostring(cc.Police.BlockBelow) .. "): I crash through", fastBlocks == false, fastBlocks)
		-- (EXTREME / INSANE: no going through one in front at any speed, Difficulty.NoRamThrough, 2026-11-06)
		for _, d in { "Extreme", "Insane" } do
			attrs.ChaseDifficulty = d
			local b = blockAhead and blockAhead(cop, copAhead, part(ahead, Vector3.new(0, 0, -150)), Vector3.new(0, 0, -1))
			check(d .. ": a cop dead ahead blocks me even at 150", b == true, b)
		end
		attrs.ChaseDifficulty = "Extreme"
		-- NoPass (HARD's oncoming cops a car with a track under 3 can't crash through, 2026-11-06): blocks at 100 too, unless BOOST is on
		attrs.ChaseDifficulty = "Hard"
		copAttrs.NoPass = true
		local npFast = blockAhead and blockAhead(cop, copAhead, part(ahead, Vector3.new(0, 0, -100)), Vector3.new(0, 0, -1))
		a.boosting = true
		local npBoost = blockAhead and blockAhead(cop, copAhead, part(ahead, Vector3.new(0, 0, -100)), Vector3.new(0, 0, -1))
		a.boosting = nil
		copAttrs.NoPass = nil
		check("HARD: a NoPass cop dead ahead blocks me at 100", npFast == true, npFast)
		check("HARD: with BOOST on I crash through it as any other", npBoost == false, npBoost)

		-- EXTREME's air pass (2026-11-06): with AirPass and this cop's roll under it, no knock down: my car goes through and the server is told
		attrs.ChaseDifficulty = "Extreme"
		a.airborne, a.flying, a.endFly = true, true, nil
		local function idWith(pass: boolean): number?
			local E = cc.Police.AirHit.Every
			local t = workspace:GetServerTimeNow()
			for id = 1, 400 do
				-- (this slot and the next, in case the clock moves on before the hit)
				local r1, r2 = cc.passRoll(id, t), cc.passRoll(id, t + E)
				if (pass and r1 < 0.5 and r2 < 0.5) or (not pass and r1 >= 0.5 and r2 >= 0.5) then
					return id
				end
			end
			return nil
		end
		local myCar = { GetDescendants = function() return {} end }
		local function copNamed(id: number): any
			return { Name = "Police_" .. id, GetAttribute = function(_, k) return copAttrs[k] end }
		end
		attrs.AirPass = 0.5
		local before = crashes
		table.clear(sent)
		local idPass = idWith(true)
		mine = part(at, Vector3.new(0, 10, -150))
		a.chassis = mine
		if idPass then
			T.hit(part(at + Vector3.new(0, 1, 9), Vector3.new(0, 0, -180)), mine, clockNow + 10, copNamed(idPass), myCar)
		end
		check("AirPass 0.5, a cop whose roll passes: no knock down, the server told (AirPassCop)", idPass ~= nil and crashes == before and sent[1] == "AirPassCop", tostring(idPass) .. " " .. tostring(sent[1]))
		local idFail = idWith(false)
		table.clear(sent)
		if idFail then
			T.hit(part(at + Vector3.new(0, 1, 9), Vector3.new(0, 0, -180)), mine, clockNow + 20, copNamed(idFail), myCar)
		end
		check("AirPass 0.5, a cop whose roll doesn't: knocked down as before", idFail ~= nil and crashes == before + 1 and #sent == 0, tostring(idFail))
		attrs.AirPass = nil
		mine = part(at, Vector3.new(0, 10, -150))
		a.chassis, a.flying = mine, true
		if idPass then
			T.hit(part(at + Vector3.new(0, 1, 9), Vector3.new(0, 0, -180)), mine, clockNow + 30, copNamed(idPass), myCar)
		end
		check("no AirPass (stock car, or any mode but EXTREME): knocked down whatever the roll", crashes == before + 2, crashes - before)

		local rammer: any = { chassis = part(ahead, Vector3.new(0, 0, -100)), heading = Vector3.new(0, 0, -1) }
		realCrash(rammer, Vector3.new(0, 0, 1) * (60 * 0.6 + 8), 60, 40, "ramcop")
		local fwd = -rammer.chassis.AssemblyLinearVelocity.Z
		local K = cfg.AChassis.Crash
		local expect = 100 * K.RamCopKeep - math.min(60 * 0.6 + 8, K.RamCopPush or 10) -- (kept speed, less the shove back off the cop)
		say(string.format("ramming a cop dead ahead at 100: %.0f studs/s forward after (RamCopKeep %.2f, shove back %d)", fwd, K.RamCopKeep, K.RamCopPush or 10))
		check("a ram keeps RamCopKeep of the speed", math.abs(fwd - expect) < 0.5, fwd)
	end

	-- Running on foot on NORMAL (his officer is slower): do the cops keep after them?
	function S.foot()
		local w = newWorld()
		local p = w.addPlayer("A", 1, Vector3.new(0, 2.2, 0))
		p.riding = false
		p.root.CFrame = CFrame.new(0, 3, 0)
		p.motion = line(Vector3.new(1, 0, 0), 16)
		w.boot()
		w.CS:setMode(p, "Normal")
		local allHeld, longest, cur, seconds, maxNear, sumNear = 0, 0, 0, 0, 0, 0
		for i = 1, 150 do
			w.run(1)
			local n, hold, moving, near = w.cops(p)
			seconds += 1
			if opts.trace and i <= 40 then
				local o = w.officers[#w.officers]
				say(string.format("%3d s: %d cops %d wait near %.0f bar %s heat %s | me x %.0f | officer %s", i, n, hold, near, tostring(p:GetAttribute("Arrest")), tostring(p:GetAttribute("Heat")), p.root.Position.X, if o and not o.destroyed then string.format("x %.0f speed %.0f pose %s", o._root.Position.X, o._hum.WalkSpeed, tostring(o:GetAttribute("Pose"))) else "-"))
			end
			if n > 0 and hold == n then
				allHeld += 1
				cur += 1
				longest = math.max(longest, cur)
			else
				cur = 0
			end
			if near < math.huge then
				maxNear = math.max(maxNear, near)
				sumNear += near
			end
			if i % 25 == 0 then
				say(string.format("%3d s: %d cops, %d waiting, %d moving, nearest %.0f, arrest bar %s, officers made %d", i, n, hold, moving, near, tostring(p:GetAttribute("Arrest")), w.made))
			end
		end
		say(string.format("150 s on foot: every cop waiting for %d s, longest stretch %d s; nearest cop %.0f on average, %.0f at most; officers made %d; caught: %s", allHeld, longest, sumNear / seconds, maxNear, w.made, tostring(w.bustedAt(p) ~= nil)))
		-- (NORMAL's first 1:30 is one cop since 2026-11-06, EarlyUnits: it waits while its officer runs, at most OfficerMaxRun + DoorWait)
		local K = w.CC.Chase
		check("no long stretch with every cop standing far behind", longest <= K.OfficerMaxRun + w.CC.Difficulty.Normal.PullOver.DoorWait + 3 or maxNear <= 60, longest .. " s, nearest up to " .. math.floor(maxNear))
		-- (2026-11-05 evening: on foot the bar fills only slower than PullOver.OfficerSpeed, so a walker gets away from NORMAL's 15, as from his officer)
		say("a walker (16) on NORMAL caught: " .. tostring(w.bustedAt(p) ~= nil) .. " (his officer runs 15; told, not checked)")
		p.motion = nil
		local waited = 0
		while waited < 40 and not w.bustedAt(p) do
			w.run(0.5)
			waited += 0.5
		end
		say(string.format("then standing still on foot: caught %s", if w.bustedAt(p) then string.format("after %.1f s", waited) else "NOT in 40 s"))
		check("standing still on foot: caught", w.bustedAt(p) ~= nil)
		close(w)
	end

	-- Five chases on a full server, cops going now and then (flipped, stuck, too far...): does anyone end up with none?
	function S.lose()
		local w = newWorld()
		local list = {}
		for i = 1, 5 do
			local c = Vector3.new(-6000 + i * 2000, 0, 0)
			local p = w.addPlayer("P" .. i, i, c + Vector3.new(0, 2.2, 0))
			p.motion = circle(c, 500, 70)
			table.insert(list, p)
		end
		w.boot()
		for _, p in list do
			w.CS:setMode(p, "Hard")
			w.run(2)
		end
		w.run(60)
		local r = Random.new(7)
		local zero, tot, n = {}, {}, 0
		for i, p in list do
			zero[i], tot[i] = 0, 0
		end
		for s = 1, 120 do
			w.run(1)
			if s % 2 == 0 then
				local all = w.PS:cops()
				local c = all[r:NextInteger(1, #all)]
				if c and c.target then
					c.model.Parent = nil -- (gone: the next management tick drops it)
				end
			end
			if s > 30 then
				n += 1
				for i, p in list do
					local k = w.cops(p)
					tot[i] += k
					if k == 0 then
						zero[i] += 1
					end
				end
			end
		end
		local a, z = {}, {}
		local worst = 0
		for i in list do
			table.insert(a, string.format("%.1f", tot[i] / n))
			table.insert(z, zero[i])
			worst = math.max(worst, zero[i])
		end
		say("average cops per player in the last 90 s: " .. table.concat(a, ", ") .. " | seconds with none: " .. table.concat(z, ", "))
		check("nobody is left with no cops", worst <= 5, worst .. " s")
		close(w)
	end

	-- Outrunning them on a long run, faster than any of them: do they keep coming (Recycle), or does the chase go quiet?
	function S.outrun()
		for _, name in { "First", "Normal", "Hard", "Extreme", "Insane" } do
			local w = newWorld()
			local prof: any = { levels = {}, equipped = {}, owned = {}, settings = { police = "None" }, chases = if name == "First" then 0 else 3 }
			local p = w.addPlayer("A", 1, Vector3.new(-3000, 2.2, 0), prof)
			p.motion = circle(Vector3.zero, 3000, 190)
			w.boot()
			w.CS:setMode(p, if name == "First" then "Normal" else name)
			local far, longest, cur, none, sum, n = 0, 0, 0, 0, 0, 0
			w.run(20)
			for _ = 1, 100 do
				w.run(1)
				local k, _, _, near = w.cops(p)
				n += 1
				if k == 0 then
					none += 1
				end
				if near > 600 then
					far += 1
					cur += 1
					longest = math.max(longest, cur)
				else
					cur = 0
				end
				if near < math.huge then
					sum += near
				end
			end
			say(string.format("%-8s at 190 studs/s for 100 s: nearest cop %.0f on average; over 600 away for %d s, longest %d s; no cops %d s; teleports %s", name, sum / n, far, longest, none, tostring(w.PS.debugWarps.catchup or 0)))
			check(name .. ": they keep coming", none == 0 and longest <= 12, longest)
			close(w)
		end
	end

	-- Rolling along on HARD with the pack round it: at 25 (over Chase.CatchBelow) no bar and not caught, as when the officer could only jog beside
	-- it; at 10 (under it) the bar fills and they're caught where they are (2026-11-05 evening)
	function S.roll()
		for _, v in { 25, 10 } do
			local w = newWorld()
			local p = w.addPlayer("A", 1, Vector3.new(0, 2.2, 0))
			p.motion = line(Vector3.new(1, 0, 0), v)
			w.boot()
			w.CS:setMode(p, "Hard")
			local stopped, arrestAt, maxPull = nil, nil, 0
			w.run(60, function()
				local pull = p:GetAttribute("PullOver")
				if pull then
					maxPull = math.max(maxPull, pull)
				end
				if arrestAt == nil and p:GetAttribute("Arrest") ~= nil then
					arrestAt = w.t
					stopped = p.car.PrimaryPart.Anchored
				end
			end)
			local busted = w.bustedAt(p)
			say(string.format("rolling at %d on HARD: bar highest %.2f, arrested %s, the car stopped then %s, caught %s", v, maxPull, tostring(arrestAt ~= nil), tostring(stopped), if busted and arrestAt then string.format("%.1f s after the bar filled", busted - arrestAt) else "no"))
			if v > 14 then
				check("rolling at " .. v .. ": not caught (the officer can't open the door over Chase.DoorSlow)", busted == nil, maxPull)
			else
				check("crawling at " .. v .. ": caught", busted ~= nil)
			end
			close(w)
		end
	end

	-- The officer's body takes time to load (a live server): one officer, none left over
	function S.double()
		local w = newWorld()
		w.officerDelay = 0.6
		local p = w.addPlayer("A", 1, Vector3.new(0, 2.2, 0))
		w.boot()
		w.CS:setMode(p, "Hard")
		w.run(60)
		local alive = 0
		for _, m in w.officers do
			if not m.destroyed then
				alive += 1
			end
		end
		say(string.format("0.6 s to load an officer: made %d, still standing after the arrest %d, caught: %s", w.made, alive, tostring(w.bustedAt(p) ~= nil)))
		check("one officer", w.made == 1, w.made)
		check("none left standing", alive == 0, alive)
		close(w)
	end

	-- Parked on a small roof with a cop hovering beside it: he gets out onto the roof, not into the air
	function S.hover()
		local w = newWorld({ roofs = { { x0 = -10, x1 = 10, z0 = -10, z1 = 10, y = 100 } } })
		local p = w.addPlayer("A", 1, Vector3.new(0, 102.2, 0))
		w.boot()
		w.CS:setMode(p, "Hard")
		w.run(3)
		local cop = w.PS:cops()[1]
		if not cop then
			say("no cop")
			fails += 1
			close(w)
			return
		end
		for _, c in w.PS:cops() do
			if c ~= cop then
				c.simHover = true
				c.flying = true
				c.flyAim = c.chassis.Position
			end
		end
		cop.simHover = true
		cop.flying = true
		local at = Vector3.new(21, 105.2, 0)
		cop.chassis.CFrame = CFrame.lookAt(at, at + Vector3.new(0, 0, -1))
		cop.flyAim = at
		w.run(30)
		say(string.format("hover beside a roof: officers made %d, he started %.1f studs up, highest %.1f, caught: %s", w.made, w.startAir or -1, w.maxAir, tostring(w.bustedAt(p) ~= nil)))
		check("he gets out onto the roof", w.made >= 1 and (w.startAir or 99) < 1, w.startAir)
		check("caught on the roof", w.bustedAt(p) ~= nil)
		close(w)
	end

	-- Running away pays, for as long as they run, on every difficulty, and stopping still gets them caught and paid (2026-11-05: on NORMAL about 3 % of a long run paid)
	function S.runpay()
		for _, name in { "Normal", "Hard", "Extreme", "Insane" } do
			for _, speed in { 136, 180 } do
				local w = newWorld()
				local p = w.addPlayer("A", 1, Vector3.new(-3000, 2.2, 0))
				p.car:SetAttribute("TopSpeed", speed)
				p.motion = circle(Vector3.zero, 3000, speed)
				w.boot()
				w.CS:setMode(p, name)
				local d = w.CC.Difficulty[name]
				local paid, n, none, full = 0, 0, 0, 0
				local nears = {}
				for s = 1, 240 do
					w.run(1)
					local k, _, _, near = w.cops(p)
					n += 1
					full += w.CC.earnRate(d, s)
					if k == 0 then
						none += 1
					end
					if near <= d.Earn.Range then
						paid += 1
					end
					table.insert(nears, near)
				end
				table.sort(nears)
				local pot = p:GetAttribute("ChaseEarned") or 0
				check(string.format("%s at %d: paid %d of %d s, pot $%d against $%d, nearest median %.0f", name, speed, paid, n, pot, full, nears[#nears // 2]), paid >= n * 0.97 and pot >= full * 0.97 and none == 0)
				if name == "Normal" then
					-- (NORMAL's left-behind cops land 230-330 behind again since 2026-11-05 evening, user: "they shouldnt have changed their speed to
					-- catch people"; the closer 150-230 of that day kept the nearest on a phone's minimap, 380. Now: still paid, still coming)
					check("NORMAL's nearest cop stays within its pay range", nears[math.ceil(#nears * 0.9)] <= d.Earn.Range, nears[math.ceil(#nears * 0.9)])
				end
				p.motion = nil
				p.car.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
				local waited = 0
				while waited < 40 and not w.bustedAt(p) do
					w.run(0.5)
					waited += 0.5
				end
				local got = nil
				for _, ev in w.events do
					if ev.p == p and ev.e.type == "Busted" then
						got = ev.e
					end
				end
				check(name .. ": stopped, they come and the pot is paid", got ~= nil and got.earned >= pot, if got then string.format("%.1f s, earned $%d, fine $%d", waited, got.earned, got.fined) else "not caught")
				close(w)
			end
		end
	end

	-- The 2026-11-05 audit's long-chase faults: cops left held after a player leaves mid-arrest, a stuck cop never replaced, a stopped car rammed at the
	-- time ramp's speeds
	-- The report (2026-11-05, a player, via the user): "when I start a chase mode no cops appear or engage in the chase, they're just static on the
	-- road, it's been happening since yesterday". On one server players quit the game during their arrest, one after another (INSANE, parked: the
	-- bar fills, the arrest starts, they leave 1.5 s into it), then someone new starts a chase near the last arrest and drives round. Until the
	-- 2026-11-05 audit the cops held round a player who left stayed held for good: stopped on the road, never moved, recycled or removed, each one a
	-- slot of the server's GlobalPoliceCap. opts.quits (default 4), opts.mode for the newcomer (default "Normal").
	function S.quitpile()
		local w = newWorld()
		w.boot()
		local quits = opts.quits or 4
		local heldAtQuit = {}
		for k = 1, quits do
			local p = w.addPlayer("Q" .. k, 100 + k, Vector3.new(-2700 + k * 900, 2.2, 1500))
			w.CS:setMode(p, "Insane")
			local waited, arrestAt = 0, nil
			while waited < 120 do
				w.run(0.1)
				waited += 0.1
				if arrestAt == nil and w.AS:isArresting(p) then
					arrestAt = waited
				end
				if arrestAt and waited - arrestAt >= 1.5 then
					break
				end
			end
			local held = 0
			for _, c in w.PS:cops() do
				if c.target == p and c.holding then
					held += 1
				end
			end
			table.insert(heldAtQuit, if arrestAt then tostring(held) else "no arrest")
			w.leave(p)
			w.run(4)
		end
		w.run(20)
		local function frozen(): number
			local n = 0
			for _, c in w.PS:cops() do
				if c.chassis.Parent and c.holding and not (c.target and w.AS:isArresting(c.target)) then
					n += 1
				end
			end
			return n
		end
		local frozenBefore, allBefore = frozen(), #w.PS:cops()
		-- the newcomer: near the last arrest, driving round it at 60
		local last = Vector3.new(-2700 + quits * 900, 0, 1500)
		local b = w.addPlayer("B", 200, last + Vector3.new(260, 2.2, 0))
		b.motion = circle(last, 260, 60)
		local mode = opts.mode or "Normal"
		w.CS:setMode(b, mode)
		local units = w.CC.Difficulty[mode].Units[1]
		local firstAt, zeroAfter10, maxN, sumN, sumMoving, nearSum, nearN = nil, 0, 0, 0, 0, 0, 0
		for sec = 1, 60 do
			w.run(1)
			local n, _, moving, near = w.cops(b)
			if n > 0 and firstAt == nil then
				firstAt = sec
			end
			if sec > 10 and n == 0 then
				zeroAfter10 += 1
			end
			maxN = math.max(maxN, n)
			sumN += n
			sumMoving += moving
			if n > 0 then
				nearSum += near
				nearN += 1
			end
		end
		local frozenAfter, allAfter = frozen(), #w.PS:cops()
		say(string.format("%d quits mid-arrest (cops held at each quit: %s): 20 s later %d of the server's %d cops still held with no arrest going on (cap %d)",
			quits, table.concat(heldAtQuit, ", "), frozenBefore, allBefore, w.CC.Chase.GlobalPoliceCap))
		say(string.format("then B starts %s (wants %d): first cop of theirs after %s s, at most %d, %.1f on average, %.1f of them moving, nearest %.0f on average, %d s with none after the first 10; still held at the end %d of %d",
			string.upper(mode), units, if firstAt then tostring(firstAt) else "never", maxN, sumN / 60, sumMoving / 60, if nearN > 0 then nearSum / nearN else -1, zeroAfter10, frozenAfter, allAfter))
		check("nobody left held after the quits", frozenBefore == 0, frozenBefore)
		check("B gets cops within 10 s and keeps them", firstAt ~= nil and firstAt <= 10 and zeroAfter10 == 0, firstAt)
		check("B gets a full pack", maxN >= units, maxN)
		close(w)
	end

	-- NORMAL, a car driving away with corners (2026-11-06, user: "so far 1 minute in and i dont see a police car - only when i stood still i saw
	-- one"): seconds with a cop of theirs in front of the car within 350 studs (where the chase camera looks), by name only; opts.mode, opts.seconds
	function S.seenahead()
		local w = newWorld()
		local p = w.addPlayer("A", 1, Vector3.new(-3000, 2.2, 0))
		local radius, angle, clock = 3000, 0, 0
		p.motion = function(pl: any, dt: number)
			local ch = pl.car.PrimaryPart
			if ch.Anchored or not pl.riding then
				return
			end
			clock += dt
			local v = if clock % 12 < 2.5 then 55 else 120
			angle += v / radius * dt
			local pos = Vector3.new(math.cos(angle) * radius, 2.2, math.sin(angle) * radius)
			local dir = Vector3.new(-math.sin(angle), 0, math.cos(angle))
			ch.CFrame = CFrame.lookAt(pos, pos + dir)
			ch.AssemblyLinearVelocity = dir * v
		end
		w.boot()
		w.CS:setMode(p, opts.mode or "Normal")
		local seconds = opts.seconds or 120
		local front, firstFront, total, tail, onMap = 0, nil, 0, 0, 0
		for sec = 1, seconds do
			w.run(1)
			local ch = p.car.PrimaryPart
			local look = ch.CFrame.LookVector
			local any, near = false, math.huge
			for _, c in w.PS:cops() do
				if c.target == p and c.chassis.Parent then
					total += 1
					local to = c.chassis.Position - ch.Position
					local flatTo = Vector3.new(to.X, 0, to.Z)
					near = math.min(near, flatTo.Magnitude)
					if flatTo.Magnitude <= 350 and flatTo.Magnitude > 1 and flatTo.Unit:Dot(Vector3.new(look.X, 0, look.Z).Unit) > 0.5 then
						any = true
					end
				end
			end
			if any then
				front += 1
				firstFront = firstFront or sec
			end
			if near <= 200 then
				tail += 1
			end
			if near <= 380 then
				onMap += 1
			end
		end
		say(string.format("%s, a car at 120 with corners for %d s: a cop within 200 for %d s, on a phone's minimap (380) for %d s, in front within 350 for %d s (first at %s s); teleports %d", string.upper(opts.mode or "Normal"), seconds, tail, onMap, front, tostring(firstFront), w.PS.debugWarps.catchup or 0))
		close(w)
	end

	-- The wait at the door (PullOver.DoorWait, 2026-11-06, user: "it should almost fill the bar but not. fully do it have a delay before it fully
	-- fills up thats bigger in easier modes and shorter like it is now in hardest mode"): parked, from the bar near full (Arrest past 0.8: he is
	-- at the door) to the car stopped for the pull-out; then the same again, driving off at 40 as soon as he is at the door: not caught
	function S.doorwait()
		for _, name in { "Normal", "Hard", "Extreme", "Insane" } do
			local waits, want = {}, 0
			for _ = 1, 2 do
				local w = newWorld()
				want = w.CC.Difficulty[name].PullOver.DoorWait or 0
				local p = w.addPlayer("A", 1, Vector3.new(0, 2.2, 0))
				w.boot()
				w.CS:setMode(p, name)
				local nearAt, anchorAt = nil, nil
				w.run(60, function()
					local ar = p:GetAttribute("Arrest")
					if nearAt == nil and ar and ar >= 0.8 then
						nearAt = w.t
					end
					if anchorAt == nil and p.car.PrimaryPart.Anchored then
						anchorAt = w.t
					end
				end)
				table.insert(waits, if nearAt and anchorAt then string.format("%.1f", anchorAt - nearAt) else "-")
				close(w)
			end
			say(string.format("%-8s DoorWait %.2f: bar near full -> pull-out %s s", name, want, table.concat(waits, ", ")))
			-- escape: drive off at 40 the moment he is at the door
			local w = newWorld()
			local p = w.addPlayer("A", 1, Vector3.new(0, 2.2, 0))
			w.boot()
			w.CS:setMode(p, name)
			local gone = false
			w.run(60, function()
				local ar = p:GetAttribute("Arrest")
				if not gone and ar and ar >= 0.8 and not p.car.PrimaryPart.Anchored then
					gone = true
					p.motion = line(Vector3.new(1, 0, 0), 40)
				end
			end)
			local busted = w.bustedAt(p)
			if want >= 0.5 then
				check(name .. ": drove off during the wait, got away", gone and busted == nil, gone)
			else
				say(name .. ": drove off at the door: " .. (if busted then "caught (no wait on this mode)" else "got away"))
			end
			close(w)
		end
	end

	-- The escalation through a chase (2026-11-06, user: "at 30s a little harder, 30s afer that a little harder -> 1 min after a little harder then
	-- 1 min every min gets harder by more police, better targeting/coming in other direction at car, and also faster timing"): a car circling for
	-- 7 minutes; at each mark the level, the overtime extras, the cops after them and the caught bar's three times (PullTimes). By name only
	function S.escalation()
		for _, name in { opts.mode or "Normal", "Hard" } do
			local w = newWorld()
			local p = w.addPlayer("A", 1, Vector3.new(1500, 2.2, 0))
			p.car:SetAttribute("TopSpeed", 180)
			p.motion = circle(Vector3.zero, 1500, 150)
			w.boot()
			w.CS:setMode(p, name)
			local rows, t = {}, 0
			for _, mark in { 20, 40, 90, 150, 210, 270, 330, 390, 420 } do
				w.run(mark - t)
				t = mark
				local xu, xo = w.CS:overtime(p)
				local k = w.cops(p)
				local pt = p:GetAttribute("PullTimes")
				table.insert(rows, string.format("%d:%02d L%s +%d/%d cops %d (server %d) bar %s", mark // 60, mark % 60, tostring(p:GetAttribute("Heat")), xu, xo, k, #w.PS:cops(),
					if typeof(pt) == "Vector3" then string.format("%.2f/%.2f/%.2f", pt.X, pt.Y, pt.Z) else "-"))
			end
			say(string.upper(name) .. ": " .. table.concat(rows, " | "))
			close(w)
		end
	end

	function S.audit()
		-- 1. a player leaves mid-arrest: no cop of theirs stays held (each held one was a slot of the server's cap gone for good)
		do
			local w = newWorld()
			local p = w.addPlayer("A", 1, Vector3.new(0, 2.2, 0))
			w.boot()
			w.CS:setMode(p, "Insane")
			local waited, held = 0, 0
			while waited < 90 and held < 2 do
				w.run(0.1)
				waited += 0.1
				held = 0
				if w.AS:isArresting(p) then
					for _, c in w.PS:cops() do
						if c.target == p and c.holding then
							held += 1
						end
					end
				end
			end
			w.leave(p)
			w.run(25)
			local still = 0
			for _, c in w.PS:cops() do
				if c.holding then
					still += 1
				end
			end
			check(string.format("left mid-arrest: %d held before, %d held 25 s later", held, still), held >= 1 and still == 0)
			close(w)
		end
		-- 2. a cop that can't move, 250 studs from a player circling it: replaced, not left in the pack for good
		do
			local w = newWorld()
			local p = w.addPlayer("A", 1, Vector3.new(250, 2.2, 0))
			p.motion = circle(Vector3.zero, 250, 70)
			w.boot()
			w.CS:setMode(p, "Hard")
			w.run(30)
			local frozen = nil
			for _, c in w.PS:cops() do
				if c.target == p then
					frozen = c
					break
				end
			end
			local gone = false
			if frozen then
				frozen.chassis.CFrame = CFrame.new(0, 2.2, 0)
				frozen.chassis.Anchored = true
				for _ = 1, 40 do
					w.run(1)
					if not frozen.model.Parent or table.find(w.PS:cops(), frozen) == nil then
						gone = true
						break
					end
				end
			end
			check("a cop stuck 250 studs from a moving player is replaced within 40 s", frozen ~= nil and gone)
			close(w)
		end
		-- 3. an hour in, the car stops: how fast are the cops going when they get to it?
		for _, dname in { "Insane", "Hard", "Normal" } do
			local w = newWorld()
			local p = w.addPlayer("A", 1, Vector3.new(-3000, 2.2, 0))
			p.car:SetAttribute("TopSpeed", 180)
			p.motion = circle(Vector3.zero, 3000, 180)
			w.boot()
			w.CS:setMode(p, dname)
			w.run(10)
			w.CS:addProgress(p, 3600)
			w.run(30)
			-- it brakes as a car does (80 studs/s^2, about 2 s from 180), then sits
			local v, a = 180, 0
			p.motion = function(pl: any, dt: number)
				local ch = pl.car.PrimaryPart
				if ch.Anchored or not pl.riding then
					return
				end
				v = math.max(0, v - 80 * dt)
				a += v / 3000 * dt
				local pos = Vector3.new(math.cos(a) * 3000, 2.2, math.sin(a) * 3000)
				local dir = Vector3.new(-math.sin(a), 0, math.cos(a))
				local p0 = ch.Position
				local here = Vector3.new(p0.X, 2.2, p0.Z) + dir * v * dt
				ch.CFrame = CFrame.lookAt(here, here + dir)
				ch.AssemblyLinearVelocity = dir * v
				_ = pos
			end
			local hit, near = 0, 0
			local waited = 0
			local farAtStop: any = nil
			while waited < 30 and not w.bustedAt(p) do
				w.run(0.05)
				waited += 0.05
				local body = p.car.PrimaryPart
				if not farAtStop and v <= 0 then
					-- the car has stopped: the cops further out than 400 now are the ones coming to it from afar (those already close
					-- behind it at speed can only brake from where they are)
					farAtStop = {}
					for _, c in w.PS:cops() do
						if c.target == p and (c.chassis.Position - body.Position).Magnitude > 400 then
							farAtStop[c] = true
						end
					end
				end
				for _, c in w.PS:cops() do
					if farAtStop and not farAtStop[c] and c.target == p and (c.chassis.Position - body.Position).Magnitude < 16 then
						near = math.max(near, c.chassis.AssemblyLinearVelocity.Magnitude)
					end
					if farAtStop and farAtStop[c] and c.target == p and (c.chassis.Position - body.Position).Magnitude < 16 then
						local sp = c.chassis.AssemblyLinearVelocity.Magnitude
						if sp > hit then
							hit = sp
							w.hitNote = string.format("mode %s route %s aimSpeed %s touch %s calm? aim %.0f from car, oncoming %s fly %s hold %s spun %s", tostring(c.mode), tostring(c.useRoute), tostring(c.aimSpeed and math.floor(c.aimSpeed)), tostring(c.touchCar ~= nil), if c.aim then (c.aim - body.Position).Magnitude else -1, tostring(c.oncoming), tostring(c.flying), tostring(c.holding), tostring(c.model:GetAttribute("SpinUntil")))
						end
					end
				end
			end
			local far = 0
			for _ in farAtStop or {} do
				far += 1
			end
			check(string.format("%s an hour in, stopped car: the %d cops coming from afar get to it at %.0f studs/s at most (the ones already close behind it: %.0f), caught %s", string.upper(dname), far, hit, near, if w.bustedAt(p) then string.format("after %.1f s", waited) else "NOT"), w.bustedAt(p) ~= nil and waited <= 15, w.hitNote)
			close(w)
		end
	end

	-- Picking NO POLICE in a chase: no fine, and the pot is not paid (user, 2026-11-05: "its ok if a player choses no police they get no fine even during a chase")
	function S.nopolice()
		for _, name in { "Normal", "Hard", "Extreme", "Insane" } do
			local w = newWorld()
			local p = w.addPlayer("A", 1, Vector3.new(-3000, 2.2, 0))
			p.cash = 10000
			p.motion = circle(Vector3.zero, 3000, 136)
			w.boot()
			w.CS:setMode(p, name)
			w.run(60)
			local chases = p.profile.chases
			w.CS:setMode(p, "None")
			check(name .. ": no fine, cash unchanged", p.cash == 10000, p.cash)
			w.run(3)
			local k = w.cops(p)
			check(name .. ": chase over, cops gone, no catch", p:GetAttribute("Heat") == 0 and p:GetAttribute("ChaseEarned") == 0 and p:GetAttribute("PoliceMode") == "None" and k == 0 and w.made == 0 and w.bustedAt(p) == nil and p.profile.chases == chases, k)
			close(w)
		end
	end

	-- A long run from the cops (2026-11-05, user: "if you run from the cops for too long they stop chasing you and you dont get rewards"): how far
	-- the nearest cop is, how much of the time the pot pays, and the pot against one paid every second. Not in the default list (long): only = "longrun",
	-- runs = { { d = "Normal", speed = 120, seconds = 600, corners = true }, ... }. corners: slows to 55 for 2.5 s every 12 s, as a turn or traffic would.
	-- The fake cops drive dead straight at top speed with nothing in the way, so a real chase has them further behind than this.
	function S.longrun()
		local CARS: any = {
			[120] = { levels = {}, equipped = {} },
			[136] = { levels = { Speed = 2, Handling = 2 }, equipped = {} },
			[156] = { levels = { Speed = 3, Handling = 3 }, equipped = { Engine = "Race" } },
			[172] = { levels = { Speed = 4, Handling = 4 }, equipped = { Engine = "Hyper" } },
			[180] = { levels = { Speed = 5, Handling = 5 }, equipped = { Engine = "Hyper" } },
		}
		for _, r in opts.runs or {} do
			local w = newWorld()
			local car = CARS[r.speed] or CARS[120]
			local prof: any = { levels = car.levels, equipped = car.equipped, owned = {}, settings = { police = "None" }, chases = if r.d == "First" then 0 else 3 }
			local p = w.addPlayer("A", 1, Vector3.new(-3000, 2.2, 0), prof)
			p.car:SetAttribute("TopSpeed", r.speed)
			local radius, angle, clock = 3000, 0, 0
			p.motion = function(pl: any, dt: number)
				local ch = pl.car.PrimaryPart
				if ch.Anchored or not pl.riding then
					return
				end
				clock += dt
				local v = if r.corners and clock % 12 < 2.5 then 55 else r.speed
				angle += v / radius * dt
				local pos = Vector3.new(math.cos(angle) * radius, 2.2, math.sin(angle) * radius)
				local dir = Vector3.new(-math.sin(angle), 0, math.cos(angle))
				ch.CFrame = CFrame.lookAt(pos, pos + dir)
				ch.AssemblyLinearVelocity = dir * v
			end
			w.boot()
			local name = if r.d == "First" then "Normal" else r.d
			w.CS:setMode(p, name)
			local d = w.CS:difficultyOf(p) or w.CC.Difficulty[name]
			local seconds = r.seconds or 600
			local paid, none, n, full, close40 = 0, 0, 0, 0, 0
			local nears, marks, copsSum = {}, {}, 0
			local caughtAt = nil
			for s = 1, seconds do
				w.run(1)
				if w.bustedAt(p) then
					caughtAt = s
					break
				end
				local k, _, _, near = w.cops(p)
				n += 1
				copsSum += k
				if k == 0 then
					none += 1
				end
				if near <= d.Earn.Range then
					paid += 1
				end
				if near <= 40 then
					close40 += 1
				end
				table.insert(nears, near)
				full += w.CC.earnRate(d, s)
				if s == 60 or s == 180 or s == 300 or s == 600 or s == seconds then
					marks[s] = string.format("%ds $%d of $%d", s, p:GetAttribute("ChaseEarned") or 0, full)
				end
			end
			table.sort(nears)
			local function pick(q: number): number
				return if #nears > 0 then nears[math.clamp(math.ceil(#nears * q), 1, #nears)] else 0
			end
			local list = {}
			for _, s in { 60, 180, 300, 600, seconds } do
				if marks[s] then
					table.insert(list, marks[s])
					marks[s] = nil
				end
			end
			-- stop = true: then the car stops dead: do they come, and is the pot paid?
			local stopText = ""
			if r.stop and not caughtAt then
				local pot = p:GetAttribute("ChaseEarned") or 0
				p.motion = nil
				local ch = p.car.PrimaryPart
				ch.AssemblyLinearVelocity = Vector3.zero
				local waited = 0
				while waited < 60 and not w.bustedAt(p) do
					w.run(0.5)
					waited += 0.5
				end
				local got = nil
				for _, ev in w.events do
					if ev.p == p and ev.e.type == "Busted" then
						got = ev.e
					end
				end
				stopText = if got then string.format(" | stopped with $%d in the pot: caught %.1f s later, earned $%d, fine $%d", pot, waited, got.earned, got.fined) else string.format(" | stopped with $%d in the pot: NOT caught in 60 s", pot)
			end
			say(string.format("%-7s car %d%s: paid %d%% of %d s, nearest cop median %.0f, 90%% %.0f, worst %.0f, within 40 for %d%%, range %d, %.1f cops, none %d s, teleports %d%s | %s%s",
				r.d, r.speed, if r.corners then " with corners" else "", math.floor(paid / math.max(1, n) * 100 + 0.5), n, pick(0.5), pick(0.9), pick(1), math.floor(close40 / math.max(1, n) * 100 + 0.5), d.Earn.Range, copsSum / math.max(1, n), none,
				w.PS.debugWarps.catchup or 0, if caughtAt then ", CAUGHT at " .. caughtAt .. " s" else "", table.concat(list, ", "), stopText))
			close(w)
		end
	end

	-- The car rules of 2026-11-06 (user: "the current layout being for maxed cars -> obviously incrementally adjust based on the 3 upgrade metrics",
	-- "dont make it easier 1st time chase", HARD's 25 % oncoming cops a weak car can't crash through, EXTREME's 5-50 % air pass): ChaseService:stock and
	-- pullTimes at chase times reached with addProgress, NoPass marking, cops flying after a stock car on HARD from 3:00, the first chase, the AirPass
	-- attribute, its roll, and the server's air pass check
	function S.carrules()
		local CARS: any = {
			stock = {},
			mid = { Boost = 3, Speed = 3, Handling = 3 }, -- weakness 0.4: the steps at 2.5 x their time, no NoPass
			low2 = { Boost = 2, Speed = 5, Handling = 5 }, -- weakness 0.2, one track under 3: NoPass
			maxed = { Boost = 5, Speed = 5, Handling = 5 },
		}
		local function start(mode: string, levels: any, chases: number?): (any, any, any)
			local w = newWorld()
			local prof: any = { levels = levels, equipped = {}, owned = {}, settings = { police = "None" }, chases = chases or 3 }
			local p = w.addPlayer("A", 1, Vector3.new(1500, 2.2, 0), prof)
			p.car:SetAttribute("TopSpeed", 180)
			p.motion = circle(Vector3.zero, 1500, 150)
			w.boot()
			w.CS:setMode(p, mode)
			w.run(0.3)
			local clock = { t = 0.2 } -- (the chase starts on the first tick)
			return w, p, clock
		end
		local function clockTo(w: any, p: any, clock: any, at: number)
			if at > clock.t then
				w.CS:addProgress(p, at - clock.t)
				clock.t = at
			end
			w.run(0.2)
			clock.t += 0.2
		end
		local function same(a: number, b: number): boolean
			return math.abs(a - b) < 1e-6
		end
		local function steps(S0: any): string
			return string.format("+%d cops +%d oncoming every x%.2f aim +%.1f%s bar x%.2f/%.2f/%.2f nopass %.2f", S0.Units, S0.Oncoming, S0.OncomingEvery, S0.Sharpen, if S0.Fly then " FLY" else "", S0.Hold, S0.RunTime, S0.DoorWait, S0.NoPass)
		end
		local function neutral(S0: any): boolean
			return S0.Units == 0 and S0.Oncoming == 0 and same(S0.OncomingEvery, 1) and S0.Sharpen == 0 and not S0.Fly and same(S0.Hold, 1) and same(S0.RunTime, 1) and same(S0.DoorWait, 1)
		end
		-- the steps of difficulty d that a car this weak has at `at` s, from the config itself (so this checks the plumbing: profile -> weakness -> clock)
		local function expect(d: any, weak: number, at: number): any
			local e = { Units = 0, Oncoming = 0, OncomingEvery = 1, Sharpen = 0, Fly = false, Hold = 1, RunTime = 1, DoorWait = 1 }
			for _, s in d.StockSteps or {} do
				if weak > 0 and at >= s.At / weak then
					e.Units += s.Units or 0
					e.Oncoming += s.Oncoming or 0
					e.OncomingEvery *= s.OncomingEvery or 1
					e.Sharpen += s.Sharpen or 0
					e.Fly = e.Fly or s.Fly == true
					e.Hold *= s.Hold or 1
					e.RunTime *= s.RunTime or 1
					e.DoorWait *= s.DoorWait or 1
				end
			end
			return e
		end
		local function matches(S0: any, e: any): boolean
			return S0.Units == e.Units and S0.Oncoming == e.Oncoming and same(S0.OncomingEvery, e.OncomingEvery) and same(S0.Sharpen, e.Sharpen) and S0.Fly == e.Fly
				and same(S0.Hold, e.Hold) and same(S0.RunTime, e.RunTime) and same(S0.DoorWait, e.DoorWait)
		end
		local WEAK = { stock = 1, mid = 0.4, low2 = 0.2, maxed = 0 }
		local bars: any = {}
		local parts: any = {}
		for _, case in {
			{ "Normal", "stock", { 170, 190, 250, 610 } },
			{ "Normal", "mid", { 250, 440, 460, 610 } },
			{ "Normal", "maxed", { 250, 610, 900 } },
			{ "Hard", "stock", { 50, 70, 170, 190, 250, 610 } },
			{ "Hard", "mid", { 70, 140, 160, 440, 460 } },
			{ "Hard", "low2", { 50, 70, 290, 310 } },
			{ "Hard", "maxed", { 70, 190, 610, 900 } },
			{ "Extreme", "stock", { 190, 610 } },
			{ "Extreme", "maxed", { 190, 610 } },
			{ "Insane", "stock", { 190, 610 } },
			{ "Insane", "maxed", { 190, 610 } },
		} do
			local mode, car, marks = case[1], case[2], case[3]
			local w, p, clock = start(mode, CARS[car])
			local d = w.CS:difficultyOf(p)
			local rows = {}
			local ok, okNoPass, okTimes = true, true, true
			for _, at in marks do
				clockTo(w, p, clock, at)
				local S0 = w.CS:stock(p)
				local e = expect(d, WEAK[car], at)
				ok = ok and matches(S0, e)
				-- NoPass: HARD from 1:00 with a track under 3, nowhere else
				local wantNoPass = if mode == "Hard" and (car == "stock" or car == "low2") and at >= 60 then d.NoPass.Share else 0
				okNoPass = okNoPass and same(S0.NoPass, wantNoPass)
				-- the bar's times: the difficulty's, ramped, x the steps
				local h, r, dw = w.CS:pullTimes(p)
				local ramp = w.CC.ramp(d, at)
				local P = d.PullOver
				okTimes = okTimes and math.abs(h - P.Hold * (1 - 0.5 * ramp) * e.Hold) < 0.02 and math.abs(r - (P.RunTime or 0.5) / (1 + ramp) * e.RunTime) < 0.02
					and math.abs(dw - (P.DoorWait or 0) * (1 - ramp) * e.DoorWait) < 0.02
				bars[mode .. car .. at] = h + r + dw
				parts[mode .. car .. at] = { h, r, dw }
				table.insert(rows, string.format("%d:%02d %s bar %.2f+%.2f+%.2f=%.2f", at // 60, at % 60, steps(S0), h, r, dw, h + r + dw))
			end
			say(string.upper(mode) .. " " .. car .. ": " .. table.concat(rows, " | "))
			check(mode .. " " .. car .. ": the steps at each time as the config says for weakness " .. WEAK[car], ok)
			check(mode .. " " .. car .. ": NoPass only on HARD from 1:00 with a track under 3", okNoPass)
			check(mode .. " " .. car .. ": the bar's three times = the difficulty's, ramped, x the steps", okTimes)
			close(w)
		end
		for _, at in { 190, 250, 610 } do
			check(string.format("at %d:%02d a stock car's whole bar is quicker on HARD (%.2f s) than on NORMAL (%.2f s)", at // 60, at % 60, bars["Hardstock" .. at], bars["Normalstock" .. at]), bars["Hardstock" .. at] < bars["Normalstock" .. at])
			local hp, np = parts["Hardstock" .. at], parts["Normalstock" .. at]
			check(string.format("at %d:%02d each part too: hold %.2f < %.2f, run %.2f < %.2f, wait %.2f < %.2f", at // 60, at % 60, hp[1], np[1], hp[2], np[2], hp[3], np[3]), hp[1] < np[1] and hp[2] < np[2] and hp[3] < np[3])
		end
		check(string.format("HARD stock at 3:10 quicker than before the step (%.2f -> %.2f s at 2:50)", bars["Hardstock170"], bars["Hardstock190"]), bars["Hardstock190"] < bars["Hardstock170"])

		-- NoPass marking on the oncoming cops (HARD, from 1:00, a track under 3): none before 1:00, some after, none for a maxed car, and each one an
		-- oncoming cop (cleared once past)
		for _, car in { "stock", "maxed" } do
			local w, p, clock = start("Hard", CARS[car])
			local onc, np, early, stray = {}, {}, 0, 0
			local function scan()
				for _, m in w.models do
					if m.GetAttribute and m.Parent and m:GetAttribute("Police") then
						if m:GetAttribute("Oncoming") then
							onc[m] = true
						end
						if m:GetAttribute("NoPass") then
							np[m] = true
							if clock.t < 60 then
								early += 1
							end
							if not m:GetAttribute("Oncoming") then
								stray += 1
							end
						end
					end
				end
			end
			for _ = 1, 1320 do
				w.run(0.25)
				clock.t += 0.25
				scan()
				if clock.t > 30 and clock.t < 31 then
					clockTo(w, p, clock, 52) -- (to just before 1:00 quickly)
				end
			end
			local nOnc, nNp = 0, 0
			for _ in onc do
				nOnc += 1
			end
			for _ in np do
				nNp += 1
			end
			say(string.format("HARD %s, %.0f s: %d oncoming cops, %d of them NoPass, %d before 1:00, %d NoPass not oncoming", car, clock.t, nOnc, nNp, early, stray))
			if car == "stock" then
				check("HARD stock: some oncoming cops are NoPass, none before 1:00, none left marked once past", nNp > 0 and early == 0 and stray == 0, nNp .. " of " .. nOnc)
			else
				check("HARD maxed: no NoPass cops", nNp == 0 and nOnc > 0, nOnc)
			end
			close(w)
		end

		-- flying after a flying car: HARD stock from 3:00 (not at 2:30), never a maxed car on HARD
		for _, case in { { "stock", 150, false }, { "stock", 190, true }, { "maxed", 190, false } } do
			local car, at, want = case[1], case[2], case[3]
			local w, p, clock = start("Hard", CARS[car])
			clockTo(w, p, clock, at - 8)
			w.run(8) -- (the pack gathers)
			local ang = 0
			p.car:SetAttribute("Flying", true)
			p.motion = function(pl: any, dt: number)
				local ch = pl.car.PrimaryPart
				ang += 120 / 1500 * dt
				local pos = Vector3.new(math.cos(ang) * 1500, 80, math.sin(ang) * 1500)
				local dir = Vector3.new(-math.sin(ang), 0, math.cos(ang))
				ch.CFrame = CFrame.lookAt(pos, pos + dir)
				ch.AssemblyLinearVelocity = dir * 120
			end
			local most = 0
			for _ = 1, 40 do
				w.run(0.25)
				local _, _, _, _, flying = w.cops(p)
				most = math.max(most, flying)
			end
			check(string.format("HARD %s at %d:%02d, their car flying: %d cops fly after it (%s)", car, at // 60, at % 60, most, if want then "they should" else "none should"), (most > 0) == want, most)
			close(w)
		end

		-- the first chase is an ordinary NORMAL chase
		do
			local w, p = start("Normal", {}, 0)
			local d = w.CS:difficultyOf(p)
			check("first NORMAL chase (never caught): NORMAL's own table, no First, not turning HARD", d ~= nil and d.First == nil and not w.CS:isFirstChase(p) and d.Levels[2] == w.CC.Difficulty.Normal.Levels[2]
				and d.PullOver.Hold == w.CC.Difficulty.Normal.PullOver.Hold and d.Recycle == w.CC.Difficulty.Normal.Recycle, d and d.Levels[2])
			close(w)
		end

		-- EXTREME's AirPass chance by the upgrades (nobody else has one)
		for _, case in {
			{ "Extreme", {}, nil }, { "Extreme", { Boost = 2, Speed = 2, Handling = 2 }, nil }, { "Extreme", { Boost = 3, Speed = 3, Handling = 3 }, 0.05 },
			{ "Extreme", { Boost = 4, Speed = 4, Handling = 4 }, 0.275 }, { "Extreme", { Boost = 5, Speed = 5, Handling = 5 }, 0.5 }, { "Extreme", { Boost = 5, Speed = 5, Handling = 2 }, nil },
			{ "Extreme", { Boost = 5, Speed = 4, Handling = 3 }, 0.275 },
			{ "Insane", { Boost = 5, Speed = 5, Handling = 5 }, nil }, { "Hard", { Boost = 5, Speed = 5, Handling = 5 }, nil }, { "Normal", { Boost = 5, Speed = 5, Handling = 5 }, nil },
		} do
			local w, p = start(case[1], case[2])
			local got = p:GetAttribute("AirPass")
			check(string.format("%s %d/%d/%d: AirPass %s", case[1], case[2].Boost or 0, case[2].Speed or 0, case[2].Handling or 0, tostring(got)), (got == nil and case[3] == nil) or (got ~= nil and case[3] ~= nil and math.abs(got - case[3]) < 0.001), case[3])
			close(w)
		end

		-- the roll: even, the same within a slot, back = the slot before
		do
			local CC = newWorld().CC
			local n, low, half = 0, 0, 0
			for id = 1, 200 do
				for slot = 0, 99 do
					local r = CC.passRoll(id, slot * CC.Police.AirHit.Every + 0.3)
					n += 1
					low += if r < 0.05 then 1 else 0
					half += if r < 0.5 then 1 else 0
				end
			end
			check(string.format("passRoll: %.1f %% under 0.05, %.1f %% under 0.5 of %d", low / n * 100, half / n * 100, n), math.abs(low / n - 0.05) < 0.01 and math.abs(half / n - 0.5) < 0.02)
			local E = CC.Police.AirHit.Every
			check("passRoll: one roll per slot, back = the slot before", CC.passRoll(7, 100 * E + 0.1) == CC.passRoll(7, 100 * E + E - 0.1) and CC.passRoll(7, 101 * E + 0.2, 1) == CC.passRoll(7, 100 * E + 0.2)
				and CC.passRoll(7, 100 * E + 0.1) ~= CC.passRoll(8, 100 * E + 0.1))
		end

		-- the server's air pass check (PoliceService airPassCop): EXTREME maxed (50 %), their flying cop 6 studs over the car
		do
			local w, p = start("Extreme", CARS.maxed)
			w.run(15)
			local cop = nil
			for _, c in w.PS:cops() do
				if c.target == p then
					cop = c
					break
				end
			end
			local passed, refused, chance = nil, nil, p:GetAttribute("AirPass")
			if cop and chance then
				local E = w.CC.Police.AirHit.Every
				for _ = 1, 60 do
					w.run(E)
					local ch = p.car.PrimaryPart
					cop.flying = true
					cop.model:SetAttribute("Flying", true)
					cop.chassis.CFrame = ch.CFrame + Vector3.new(0, 6, 0)
					cop.knockAt = -math.huge
					local pass = w.CC.passRoll(cop.id, w.t) < chance or w.CC.passRoll(cop.id, w.t, 1) < chance
					w.PS.debugAirPass(p, cop.model)
					local knocked = cop.knockAt == w.t
					if pass and passed == nil then
						passed = knocked
					elseif not pass and refused == nil then
						refused = not knocked
					end
					if passed ~= nil and refused ~= nil then
						break
					end
				end
			end
			check("server air pass: flung when the roll is under their chance, not when it isn't", passed == true and refused == true, tostring(passed) .. " / " .. tostring(refused))
			close(w)
		end
	end

	-- The tutorial's chase (2026-11-06, user: "make it so initial chase on tutorial gets harder fast at 2m+ so more police and then by 3m it should be an
	-- instant capture", "for tutorial chase only"): a profile on the tutorial's POLICE step against ones past it or done, a stock car circling at 150
	-- (NORMAL can't stop it): the steps at 1:50 / 2:10 / 2:40, caught soon after 3:00 at speed (the car held from the capture to the pull), on foot too
	function S.tutorialchase()
		local function start(mode: string, tutorial: any): (any, any, any)
			local w = newWorld()
			local prof: any = { levels = {}, equipped = {}, owned = {}, settings = { police = "None" }, chases = 0, tutorial = tutorial }
			local p = w.addPlayer("A", 1, Vector3.new(1500, 2.2, 0), prof)
			p.car:SetAttribute("TopSpeed", 180)
			p.motion = circle(Vector3.zero, 1500, 150)
			w.boot()
			w.CS:setMode(p, mode)
			w.run(0.3)
			return w, p, { t = 0.2 }
		end
		local function clockTo(w: any, p: any, clock: any, at: number)
			if at > clock.t then
				w.CS:addProgress(p, at - clock.t)
				clock.t = at
			end
			w.run(0.2)
			clock.t += 0.2
		end
		local TUT = { step = "police", done = false, f = 10 }
		-- the steps: { mode, tutorial, { [mark] = { units, oncoming } } } (HARD's stock car has one more oncoming from 1:00 of its own)
		for _, case in {
			{ "Normal", TUT, { [110] = { 0, 0 }, [130] = { 2, 1 }, [160] = { 4, 2 } } },
			{ "Hard", TUT, { [110] = { 0, 1 }, [130] = { 2, 2 }, [160] = { 4, 3 } } },
			{ "Normal", { step = "claim", done = false, f = 13 }, { [110] = { 0, 0 }, [130] = { 0, 0 }, [160] = { 0, 0 } } },
			{ "Normal", { step = "police", done = true, f = 10 }, { [110] = { 0, 0 }, [130] = { 0, 0 }, [160] = { 0, 0 } } },
		} do
			local w, p, clock = start(case[1], case[2])
			local rows, ok = {}, true
			for _, at in { 110, 130, 160 } do
				clockTo(w, p, clock, at)
				local S0 = w.CS:stock(p)
				local want = case[3][at]
				ok = ok and S0.Units == want[1] and S0.Oncoming == want[2]
				table.insert(rows, string.format("%d:%02d +%d cops +%d oncoming bar x%.2f/%.2f/%.2f", at // 60, at % 60, S0.Units, S0.Oncoming, S0.Hold, S0.RunTime, S0.DoorWait))
			end
			check(string.format("%s, tutorial on %s%s: %s", case[1], tostring(case[2].step), if case[2].done then " (done)" else "", table.concat(rows, " | ")), ok)
			close(w)
		end
		-- the capture: a car at 150, from 3:00
		do
			local w, p, clock = start("Normal", TUT)
			clockTo(w, p, clock, 170)
			local caughtAt, heldAt, letGoAt, heldClock = nil, nil, nil, nil
			for _ = 1, 600 do
				local ch = p.car.PrimaryPart
				local was = ch.Anchored
				w.run(0.05)
				clock.t += 0.05
				if not was and ch.Anchored and not heldAt then
					heldAt = clock.t
					heldClock = p:GetAttribute("ChaseTime") -- (the chase clock itself: rams move it on, 4 s each, so it can run ahead of this count)
				end
				if heldAt and not ch.Anchored and not letGoAt then
					letGoAt = clock.t
				end
				if w.bustedAt(p) then
					caughtAt = clock.t
					break
				end
			end
			check(string.format("tutorial NORMAL at 150: car held at chase clock %s (%s s here), let go at %s, caught at %s", tostring(heldClock), if heldAt then string.format("%.1f", heldAt) else "-", if letGoAt then string.format("%.1f", letGoAt) else "-", if caughtAt then string.format("%.1f", caughtAt) else "-"),
				heldAt ~= nil and (heldClock or 0) >= 179 and caughtAt ~= nil and caughtAt - heldAt <= 10 and letGoAt ~= nil and letGoAt <= caughtAt)
			close(w)
		end
		-- the same car past the tutorial: not caught by 4:00
		do
			local w, p, clock = start("Normal", { step = "police", done = true, f = 10 })
			clockTo(w, p, clock, 170)
			w.run(70)
			check("NORMAL with the tutorial done, at 150: not caught by 4:00, the car never held", w.bustedAt(p) == nil and not p.car.PrimaryPart.Anchored)
			close(w)
		end
		-- on foot from 3:00: they stand still for him (walking off at 16, his 15 would never catch them)
		do
			local w, p, clock = start("Normal", TUT)
			clockTo(w, p, clock, 178)
			p.riding = false
			p.root.CFrame = CFrame.new(p.car.PrimaryPart.Position + Vector3.new(-8, 1, 0))
			local dir = Vector3.new(1, 0, 0)
			p.motion = function(pl: any, dt: number)
				local hum = pl.Character:FindFirstChildOfClass("Humanoid")
				local sp = math.min(16, hum.WalkSpeed)
				local pos = pl.root.Position + dir * sp * dt
				pl.root.CFrame = CFrame.lookAt(pos, pos + dir)
				pl.root.AssemblyLinearVelocity = dir * sp
			end
			w.run(30)
			local busted = w.bustedAt(p)
			check("tutorial NORMAL on foot from 3:00, walking off: caught" .. (if busted then string.format(" %.1f s after 2:58", busted - (w.t - 30)) else ""), busted ~= nil)
			close(w)
		end
	end

	-- NORMAL's first 1:30 and a first ever chase's first minute (2026-11-06, user: "for normal make it so first minute thirty thers 1 cop", "for first ever
	-- chase the first minute the cop car will not hit you it will chase you and get close but also cant capture you either but it if close enough the red
	-- bar will fill slowly")
	function S.firstchase()
		local FC = newWorld().CC.FirstChase
		local function start(mode: string, chases: number, at: Vector3, motion: any?): (any, any)
			local w = newWorld()
			local prof: any = { levels = {}, equipped = {}, owned = {}, settings = { police = "None" }, chases = chases }
			local p = w.addPlayer("A", 1, at, prof)
			p.car:SetAttribute("TopSpeed", 180)
			p.motion = motion
			w.boot()
			w.CS:setMode(p, mode)
			return w, p
		end
		-- parked: the first ever chase's cop comes close, never onto the car, the bar fills slowly to BarCap at most, nobody caught until 1:00; then caught.
		-- Not a first chase: caught inside the first minute, as before
		for _, case in { { 0, "first ever" }, { 3, "not the first" } } do
			local w, p = start("Normal", case[1], Vector3.new(0, 2.2, 0), nil)
			local nearest, maxBar, most, caughtAt = math.huge, 0, 0, nil
			local seconds = 0
			while seconds < 100 and not caughtAt do
				w.run(0.25)
				seconds += 0.25
				local k, _, _, near = w.cops(p)
				most = math.max(most, k)
				if seconds > 6 and seconds < 60 then
					nearest = math.min(nearest, near)
					maxBar = math.max(maxBar, p:GetAttribute("PullOver") or 0)
				end
				caughtAt = if w.bustedAt(p) then seconds else nil
			end
			say(string.format("NORMAL %s, parked: nearest cop %.1f studs in 0:06-1:00, bar at most %.2f, cops at most %d, caught at %s", case[2], nearest, maxBar, most, if caughtAt then string.format("%.1f s", caughtAt) else "-"))
			if case[1] == 0 then
				check("first ever chase, parked: the cop gets close (" .. string.format("%.0f", nearest) .. "), never onto the car (>= 15)", nearest >= 15 and nearest <= 40)
				check("first ever chase, parked: the bar fills slowly, never full in the first minute", maxBar > 0.3 and maxBar <= FC.BarCap + 0.051, maxBar)
				check("first ever chase, parked: not caught in the first minute, caught after it", caughtAt ~= nil and caughtAt > FC.Gentle and caughtAt < FC.Gentle + 30, caughtAt)
			else
				check("not the first chase, parked: caught inside the first minute", caughtAt ~= nil and caughtAt < 60, caughtAt)
			end
			check("NORMAL " .. case[2] .. ": one cop at most while parked", most <= 1, most)
			close(w)
		end
		-- driving at 60 (the cop catches up): close behind, never onto the car, the bar slow; one cop until 1:30, more after
		do
			local w, p = start("Normal", 0, Vector3.new(400, 2.2, 0), circle(Vector3.zero, 400, 60))
			local nearest, maxBar, early, late = math.huge, 0, 0, 0
			local seconds, clockAt60 = 0, nil
			while seconds < 120 do
				w.run(0.25)
				seconds += 0.25
				local k, _, _, near = w.cops(p)
				local clock = p:GetAttribute("ChaseTime") or 0 -- (the chase clock = the HUD's timer: rams move it on, 4 s each)
				if seconds > 6 and seconds < 60 then
					nearest = math.min(nearest, near)
					maxBar = math.max(maxBar, p:GetAttribute("PullOver") or 0)
				end
				if seconds >= 60 and not clockAt60 then
					clockAt60 = clock
				end
				if clock < 89 then
					early = math.max(early, k)
				elseif clock > 105 then
					late = math.max(late, k)
				end
			end
			say(string.format("NORMAL first ever, a car at 60: nearest cop %.1f in 0:06-1:00, bar at most %.2f; cops at most %d before 1:30 on the chase clock, %d at 1:45+; caught %s; chase clock at 60 s %s, at 120 s %s", nearest, maxBar, early, late, tostring(w.bustedAt(p) ~= nil), tostring(clockAt60), tostring(p:GetAttribute("ChaseTime"))))
			check("first ever chase at 60: the cop close behind, never onto the car", nearest >= 15 and nearest <= 45, nearest)
			check("NORMAL: one cop before 1:30, more after", early <= 1 and late >= 2, early .. " / " .. late)
			close(w)
		end
		-- HARD first ever chase at 150: no oncoming cop in the first minute, some after
		do
			local w, p = start("Hard", 0, Vector3.new(1500, 2.2, 0), circle(Vector3.zero, 1500, 150))
			local seen: any = {}
			local before, after = 0, 0
			local seconds = 0
			while seconds < 150 do
				w.run(0.25)
				seconds += 0.25
				for _, c in w.PS:cops() do
					if c.target == p and c.oncoming and not seen[c] then
						seen[c] = true
						if seconds < 60 then
							before += 1
						else
							after += 1
						end
					end
				end
			end
			check(string.format("HARD first ever at 150: oncoming cops %d in the first minute, %d after", before, after), before == 0 and after > 0)
			close(w)
		end
	end

	-- Minute by minute (by name only; opts.mode): what a chase asks for at each minute, a stock car against a maxed one (2026-11-06, user: "these are
	-- frameworks the 3-4 minutes you still need to adjust every minute after ward too like before did just with the floor being changed"): the level,
	-- the cops wanted (Units + overtime + stock), the oncoming ones wanted and how often, the caught bar's three times, flying after them
	function S.minutes()
		for _, mode in { opts.mode or "Normal", "Hard" } do
			for _, car in { { "stock", {} }, { "maxed", { Boost = 5, Speed = 5, Handling = 5 } } } do
				local w = newWorld()
				local prof: any = { levels = car[2], equipped = {}, owned = {}, settings = { police = "None" }, chases = 3 }
				local p = w.addPlayer("A", 1, Vector3.new(1500, 2.2, 0), prof)
				p.motion = circle(Vector3.zero, 1500, 150)
				w.boot()
				w.CS:setMode(p, mode)
				w.run(0.3)
				local clock, rows = 0.2, {}
				local d = w.CS:difficultyOf(p)
				for minute = 1, 12 do
					local at = minute * 60 + 1
					w.CS:addProgress(p, at - clock)
					clock = at
					w.run(0.2)
					clock += 0.2
					local heat = p:GetAttribute("Heat") or 1
					local xu, xo = w.CS:overtime(p)
					local S0 = w.CS:stock(p)
					local O = d.Oncoming
					local h, r, dw = w.CS:pullTimes(p)
					table.insert(rows, string.format("%d:00 L%d %d cops + %d oncoming (every %.1fs) bar %.2f+%.2f+%.2f=%.2f%s", minute, heat, math.min(d.Units[heat] + xu + S0.Units, S0.UnitsCap),
						if O and not S0.Gentle then (O.Count[heat] or 0) + xo + S0.Oncoming else 0, if O then O.Every * S0.OncomingEvery else 0, h, r, dw, h + r + dw, if d.Fly or S0.Fly then " fly" else ""))
				end
				say(string.upper(mode) .. " " .. car[1] .. ": " .. table.concat(rows, " | "))
				close(w)
			end
		end
	end

	-- The stock-car steps in a whole chase (by name only, long): stock, every track at 3 and maxed cars circling at 150 on NORMAL and HARD for 10:20; at
	-- each mark the level, the overtime and stock extras, the cops after them (on the server) and the caught bar's times
	function S.stocksteps()
		for _, mode in { "Normal", "Hard" } do
			for _, car in { { "stock", {} }, { "3/3/3", { Boost = 3, Speed = 3, Handling = 3 } }, { "maxed", { Boost = 5, Speed = 5, Handling = 5 } } } do
				local w = newWorld()
				local prof: any = { levels = car[2], equipped = {}, owned = {}, settings = { police = "None" }, chases = 3 }
				local p = w.addPlayer("A", 1, Vector3.new(1500, 2.2, 0), prof)
				p.car:SetAttribute("TopSpeed", 180)
				p.motion = circle(Vector3.zero, 1500, 150)
				w.boot()
				w.CS:setMode(p, mode)
				local rows, t = {}, 0
				for _, mark in { 50, 70, 170, 190, 230, 250, 330, 440, 460, 590, 620 } do
					w.run(mark - t)
					t = mark
					local xu, xo = w.CS:overtime(p)
					local S0 = w.CS:stock(p)
					local k = w.cops(p)
					local onc = 0
					for _, c in w.PS:cops() do
						if c.target == p and c.oncoming then
							onc += 1
						end
					end
					local h, r, dw = w.CS:pullTimes(p)
					table.insert(rows, string.format("%d:%02d L%s ot+%d/%d st+%d/%d %d cops (%d oncoming) bar %.2f", mark // 60, mark % 60, tostring(p:GetAttribute("Heat")), xu, xo, S0.Units, S0.Oncoming, k, onc, h + r + dw))
				end
				say(string.upper(mode) .. " " .. car[1] .. ": " .. table.concat(rows, " | "))
				close(w)
			end
		end
	end

	local names = if opts.only then { opts.only } else { "cap", "many", "lose", "solo", "outrun", "runpay", "nopolice", "quitpile", "doorwait", "audit", "parked", "air", "airchase", "press", "airhit", "foot", "roll", "double", "hover", "carrules", "tutorialchase", "firstchase" }
	for _, n in names do
		say("== " .. n)
		local ok, e = pcall(S[n])
		if not ok then
			fails += 1
			say("CRASH " .. tostring(e))
		end
	end
	return { fails = fails, rows = rows }
end
