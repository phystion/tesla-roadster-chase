-- cops_sim.lua (COPS RP, local copy only): the REAL ChaseService, ChaseConfig, CopsConfig and CopsService (from `[UPDATE TREES\cops-rp\src\`)
-- and the real Config (main src) on a fake world, fake players and a fake clock, in edit mode: nothing in the place is touched. Fakes: players
-- move in straight lines on flat ground; the other services are stubs (DataService, CharacterService, VehicleService, Net, PoliceService,
-- ArrestService...). So it checks the rules (roles, modes, the call and pings, the arrest bar, the arrest, bounty, the upgrade, PLAYER CHASE's
-- AI police and phases, the police outfit, the Studio practice thief), never how anything looks. Patterned on build/tools/police_sim.lua.
-- The AI police are a stub: w.aiNear = the distance of the nearest AI cop of the thief's (PoliceService:observe), w.released = who they left.
-- return loadstring(game:GetService("HttpService"):GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/cops-rp/tools/cops_sim.lua?x=" .. os.clock(), true))()({ only = "all" })
return function(opts: any)
	opts = opts or {}
	local HS = game:GetService("HttpService")
	local BASE = "http://127.0.0.1:58761/"
	local function fetch(path)
		return (string.gsub(HS:GetAsync(BASE .. path .. "?x=" .. os.clock(), true), "\r", ""))
	end
	local COPS = "%5BUPDATE%20TREES/cops-rp/src/"
	local SRC = {
		Config = fetch("src/Shared/Config.lua"),
		ChaseConfig = fetch(COPS .. "ReplicatedStorage/Shared/ChaseConfig.lua"),
		CopsConfig = fetch(COPS .. "ReplicatedStorage/Shared/CopsConfig.lua"),
		ChaseService = fetch(COPS .. "ServerScriptService/Services/ChaseService.lua"),
		CopsService = fetch(COPS .. "ServerScriptService/Services/CopsService.lua"),
	}
	local out, fails = {}, 0
	local function say(s)
		table.insert(out, s)
	end
	local function check(name, ok, extra)
		if not ok then
			fails += 1
		end
		say((if ok then "ok   " else "FAIL ") .. name .. (if extra ~= nil then "  (" .. tostring(extra) .. ")" else ""))
	end

	local function newWorld()
		local w: any = { t = 1000, dt = 0.05, players = {}, events = {}, cops = {}, warns = {}, errors = {}, notify = {}, profileHooks = {},
			aiNear = math.huge, released = {} }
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
		local RunService = { Heartbeat = signal(), PreSimulation = signal(), IsStudio = function() return true end, IsServer = function() return true end }
		local function fakePart(name: string, cf: CFrame): any
			local data: any = { Name = name, AssemblyLinearVelocity = Vector3.zero, AssemblyAngularVelocity = Vector3.zero, Anchored = false, Parent = true }
			local cfv = cf
			return setmetatable({}, {
				__index = function(_, k)
					if k == "CFrame" then
						return cfv
					elseif k == "Position" then
						return cfv.Position
					elseif k == "IsA" then
						return function(_, c) return c == "BasePart" end
					end
					return data[k]
				end,
				__newindex = function(_, k, v)
					if k == "CFrame" then
						cfv = v
					else
						data[k] = v
					end
				end,
			})
		end
		local function folder(name: string): any
			local f: any = { Name = name, children = {} }
			function f:FindFirstChild(n) return f.children[n] end
			function f:WaitForChild(n) return f.children[n] end
			function f:GetChildren() return {} end
			return f
		end
		local wsAttrs = {}
		local fakeWorkspace: any = {}
		function fakeWorkspace:FindFirstChild() return nil end
		function fakeWorkspace:GetServerTimeNow() return w.t end
		function fakeWorkspace:SetAttribute(k, v) wsAttrs[k] = v end
		function fakeWorkspace:GetAttribute(k) return wsAttrs[k] end
		function fakeWorkspace:Raycast(origin: Vector3, dir: Vector3)
			if dir.Y < 0 and origin.Y >= 0 then
				return { Position = Vector3.new(origin.X, 0, origin.Z), Distance = origin.Y }
			end
			return nil
		end
		w.ws = wsAttrs

		local Shared = folder("Shared")
		local Rep = folder("ReplicatedStorage")
		Rep.children.Shared = Shared
		local function stub(parent: any, name: string, mod: any)
			parent.children[name] = { Name = name, Parent = parent, mod = mod }
		end
		local handlers = {}
		w.handlers = handlers
		stub(Shared, "Net", {
			on = function(name, fn) handlers[name] = fn end,
			handle = function(name, fn) handlers[name] = fn end,
			fire = function(p, kind, evt)
				if kind == "Event" then
					table.insert(w.events, { t = w.t, p = p, e = evt })
				elseif kind == "Cops" then
					table.insert(w.cops, { t = w.t, p = p, e = evt })
				elseif kind == "Notify" then
					table.insert(w.notify, { t = w.t, p = p, e = evt })
				end
			end,
			fireList = function(list, kind, evt)
				for _, p in list do
					if kind == "Cops" then
						table.insert(w.cops, { t = w.t, p = p, e = evt })
					end
				end
			end,
			fireAll = function() end,
		})
		stub(Shared, "SafeZone", { at = function() return nil end, stopsPolice = function() return nil end, Config = { ChaseInZone = "End" } })
		stub(Shared, "DriveConfig", { RideHeight = 2.2 })

		local Root = folder("ServerScriptService")
		local Services = folder("Services")
		Root.children.Services = Services

		local Players: any = { PlayerAdded = signal(), PlayerRemoving = signal() }
		function Players:GetPlayers() return table.clone(w.players) end
		function w.leave(p: any)
			p.Parent = nil
			local i = table.find(w.players, p)
			if i then
				table.remove(w.players, i)
			end
			Players.PlayerRemoving:Fire(p)
		end
		function w.addPlayer(name: string, id: number, at: Vector3, cash: number?, cop: boolean?): any
			local attrs = {}
			local p: any = { Name = name, DisplayName = name, UserId = id, Parent = Players }
			function p:GetAttribute(k) return attrs[k] end
			function p:SetAttribute(k, v) attrs[k] = v end
			p.attrs = attrs
			local ch = fakePart("Chassis", CFrame.lookAt(at, at + Vector3.new(0, 0, -1)))
			local carAttrs = { TopSpeed = 120, Owner = id }
			local car: any = { Name = "Roadster_" .. id, PrimaryPart = ch, Parent = true }
			function car:GetAttribute(k) return carAttrs[k] end
			function car:SetAttribute(k, v) carAttrs[k] = v end
			ch.Parent = car
			p.car = car
			p.riding = true
			local root = fakePart("HumanoidRootPart", CFrame.new(at + Vector3.new(-6, 1, 0)))
			-- the humanoid: seated while riding; its look = a real (unparented) HumanoidDescription, ApplyDescription swaps it
			local look = Instance.new("HumanoidDescription")
			look.Shirt, look.Pants, look.HatAccessory, look.TorsoColor = 111, 222, "333", Color3.fromRGB(200, 150, 120)
			p.applied = {}
			local humData: any = { Health = 100, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2 }
			local hum: any = setmetatable({}, {
				__index = function(_, k)
					if k == "SeatPart" then
						return if p.riding or p.rideIn then (p.rideIn or p.car).PrimaryPart else nil
					elseif k == "GetAppliedDescription" then
						return function() return look:Clone() end
					elseif k == "ApplyDescription" then
						return function(_, d)
							look = d:Clone()
							table.insert(p.applied, look)
						end
					end
					return humData[k]
				end,
				__newindex = function(_, k, v) humData[k] = v end,
			})
			p.root, p.hum = root, hum
			p.look = function() return look end
			local charAttrs = {}
			local char: any = { Name = name, Parent = true }
			function char:FindFirstChildOfClass(c) return if c == "Humanoid" then hum else nil end
			function char:FindFirstChild(n) return if n == "HumanoidRootPart" then root else nil end
			function char:GetAttribute(k) return charAttrs[k] end
			function char:SetAttribute(k, v) charAttrs[k] = v end
			function char:GetChildren() return {} end
			p.Character = char
			p.profile = { levels = {}, equipped = {}, owned = {}, settings = { police = "None" }, chases = 3, cash = cash or 0 }
			if cop then
				p.profile.cop = { arrest = 0, owned = true } -- (the cop role already bought: CopsConfig.Unlock)
			end
			table.insert(w.players, p)
			Players.PlayerAdded:Fire(p)
			return p
		end
		-- a player's car (or them) at pos, moving at vel (studs/s) each step
		function w.place(p: any, pos: Vector3, vel: Vector3?)
			p.car.PrimaryPart.CFrame = CFrame.new(pos)
			p.root.CFrame = CFrame.new(pos + Vector3.new(-6, 1, 0))
			p.vel = vel or Vector3.zero
		end
		local CharacterService: any = {}
		function CharacterService:bodyOf(p)
			if p.rideIn then
				return p.rideIn.PrimaryPart
			end
			return if p.riding then p.car.PrimaryPart else p.root
		end
		function CharacterService:rideOf(p)
			if p.rideIn then
				return p.rideIn, "PassengerSeat"
			end
			if p.riding then
				return p.car, "DriverSeat"
			end
			return nil, nil
		end
		function CharacterService:isDriving(p) return p.riding == true end
		function CharacterService:root(p) return p.root end
		function CharacterService:unseat(p)
			p.riding = false
			p.root.CFrame = p.car.PrimaryPart.CFrame * CFrame.new(-6, 1, 0.5)
		end
		function CharacterService:seat(p, car, seatName)
			if seatName == "DriverSeat" and car == p.car then
				p.riding = true
				return true
			end
			return false
		end
		stub(Services, "CharacterService", CharacterService)
		stub(Services, "VehicleService", { getCar = function(_, p) return p.car end })
		local sanitizers = {}
		local DataService = {
			get = function(_, p) return p.profile end,
			addCash = function(_, p, n) p.profile.cash += math.floor(n) end,
			spendCash = function(_, p, n)
				if p.profile.cash < n then
					return false
				end
				p.profile.cash -= n
				return true
			end,
			fine = function(_, p, n)
				local taken = math.min(p.profile.cash, n)
				p.profile.cash -= taken
				return taken
			end,
			push = function() end,
			recordChase = function(_, p) p.profile.chases += 1 end,
			OnProfileReady = function(_, fn) table.insert(w.profileHooks, fn) end,
			beforeRelease = function() end,
			addSanitizer = function(_, fn) table.insert(sanitizers, fn) end,
		}
		w.sanitizers = sanitizers
		stub(Services, "DataService", DataService)
		stub(Services, "GarageService", {
			spend = function(player, profile, price)
				return DataService:spendCash(player, price)
			end,
		})
		stub(Services, "ProgressionService", { record = function(_, p, metric, n) p.quests = p.quests or {}; p.quests[metric] = (p.quests[metric] or 0) + n end })
		stub(Services, "PoliceService", {
			release = function(_, p) table.insert(w.released, { t = w.t, p = p }) end,
			observe = function() return w.aiNear < 600, w.aiNear, w.aiNear end,
			isStuntAt = function() return false end,
		})
		stub(Services, "ArrestService", { isArresting = function() return false end, airGap = function() return 0 end, begin = function() end })

		local teams = Instance.new("Folder") -- (unparented: the Team instances live under it, nowhere in the place)
		local services = {
			Players = Players, RunService = RunService, ReplicatedStorage = Rep, Teams = teams,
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
				game = fakeGame, workspace = fakeWorkspace, script = h, require = fakeRequire, os = fakeOs, task = fakeTask,
				RaycastParams = params,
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
		module(Shared, "CopsConfig")
		local CCh = module(Shared, "ChaseConfig")
		local CSh = module(Services, "ChaseService")
		local KSh = module(Services, "CopsService")
		w.CC = fakeRequire(CCh)
		-- (no driving pay in the sim: the pot is the chase's own, and the cops' cash only the bounty, so the checks can be exact)
		w.CC.DriveIncome.MaxPerSecond, w.CC.DriveIncome.TopPerSecond = 0, 0
		w.K = fakeRequire(Shared.children.CopsConfig)
		w.CS = fakeRequire(CSh)
		w.KS = fakeRequire(KSh)
		w.CS:Init()
		w.KS:Init()
		w.CS:Start()
		w.KS:Start()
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
			for _, p in w.players do
				if p.vel and p.vel.Magnitude > 0 and not p.car.PrimaryPart.Anchored then
					local ch = p.car.PrimaryPart
					if p.riding then
						ch.CFrame = ch.CFrame + p.vel * dt
						p.root.CFrame = ch.CFrame * CFrame.new(-1.3, 1, 0)
					end
				end
				if p.follow then
					p.follow(p)
				end
			end
			RunService.Heartbeat:Fire(dt)
		end
		function w.run(seconds: number, each: any?)
			for i = 1, math.floor(seconds / w.dt + 0.5) do
				w.step()
				if each and each(i * w.dt) then
					return i * w.dt
				end
			end
			return nil
		end
		function w.profileReady(p: any)
			for _, fn in w.profileHooks do
				fn(p, p.profile)
			end
		end
		function w.copMsgs(p: any, kind: string): { any }
			local o = {}
			for _, m in w.cops do
				if m.p == p and m.e.type == kind then
					table.insert(o, m)
				end
			end
			return o
		end
		function w.event(p: any, kind: string): any
			for _, m in w.events do
				if m.p == p and m.e.type == kind then
					return m
				end
			end
			return nil
		end
		return w
	end

	local only = opts.only or "all"
	local worlds = {}
	local made = newWorld
	newWorld = function()
		local w = made()
		table.insert(worlds, w)
		return w
	end
	local function want(name)
		return only == "all" or only == name
	end

	-- 1. roles, modes, the call, pings, the arrest, the bounty, the release
	if want("arrest") then
		local w = newWorld()
		local A = w.addPlayer("Thief", 1, Vector3.new(0, 2.2, 0), 5000)
		local B = w.addPlayer("Cop", 2, Vector3.new(2500, 2.2, 0), 0, true)
		w.run(1)
		check("no cop online: PLAYER CHASE allowed (its AI police come)", w.KS:allowMode(A, "Player") == true)
		w.handlers.PickRole(B, "Cop")
		w.handlers.PickRole(A, "Thief")
		w.run(0.3)
		check("roles set (attribute + team)", B:GetAttribute("Role") == "Cop" and A:GetAttribute("Role") == "Thief" and B.Team ~= nil and B.Team.Name == "Police", B.Team and B.Team.Name)
		check("CopsOnline 1", w.ws.CopsOnline == 1, w.ws.CopsOnline)
		check("the cop's car gets CopCar", B.car:GetAttribute("CopCar") == true and A.car:GetAttribute("CopCar") == nil)
		w.CS:setMode(B, "Normal")
		check("a cop can't pick an AI police mode", B:GetAttribute("PoliceMode") == "None", B:GetAttribute("PoliceMode"))
		w.CS:setMode(A, "Player")
		local startedAt = w.run(5, function()
			return (A:GetAttribute("Heat") or 0) > 0
		end)
		check("PLAYER CHASE starts", startedAt ~= nil and A:GetAttribute("ChaseDifficulty") == "Player", startedAt)
		local chased = w.CS:chased()
		check("the AI police chase it while no player cop is near (chased())", chased[A] ~= nil)
		w.run(0.3)
		local calls = w.copMsgs(B, "call")
		check("the cop got the call", #calls == 1)
		local c1 = calls[1] and calls[1].e
		local off = c1 and (Vector3.new(c1.centre.X, 0, c1.centre.Z) - Vector3.new(0, 0, 0)).Magnitude
		check("the thief is inside the circle", off ~= nil and off <= w.K.PlayerChase.Ping.Radius * w.K.PlayerChase.Ping.Offset + 1, off)
		-- the thief drives off at 60, the cop far away: pings follow, the pot grows only near a cop
		w.place(A, A.car.PrimaryPart.Position, Vector3.new(60, 0, 0))
		local pot0 = A:GetAttribute("ChaseEarned") or 0
		w.run(30)
		local pings = #w.copMsgs(B, "ping")
		check("pings while running (every 8 s, or on leaving the circle)", pings >= 4 and pings <= 16, pings)
		say(string.format("     30 s at 60 studs/s from a cop 2,500 studs off: %d pings, pot %d -> %d (it grows only once a cop is within Earn.Range)", pings, pot0, A:GetAttribute("ChaseEarned") or 0))
		-- a cop alongside at 10 studs: the bar fills in about FillTime
		local fullAt = nil
		B.follow = function(cop)
			cop.car.PrimaryPart.CFrame = A.car.PrimaryPart.CFrame * CFrame.new(10, 0, 0)
		end
		local t0 = w.t
		local copSaw = false
		local cashB0 = B.profile.cash -- (before the bar fills: the bounty is paid the moment it does)
		w.run(8, function()
			copSaw = copSaw or (B:GetAttribute("CopBar") or 0) > 0 and B:GetAttribute("CopTarget") == A.UserId
			if (A:GetAttribute("CopBar") or 0) >= 1 and not fullAt then
				fullAt = w.t - t0
				return true
			end
			return false
		end)
		check("bar full with one cop at 10 studs in ~3.5 s", fullAt ~= nil and math.abs(fullAt - 3.5) < 0.4, fullAt)
		check("the cop sees the bar too (CopBar / CopTarget on the cop)", copSaw)
		local cashA0 = A.profile.cash
		local pot = A:GetAttribute("ChaseEarned") or 0
		w.run(0.6)
		check("arrested: the car stopped and anchored", A.car.PrimaryPart.Anchored == true)
		check("pulled out and cuffed", A.riding == false and A:GetAttribute("Cuffed") == -1)
		local arr = w.copMsgs(B, "arrest")
		local bounty = math.floor(w.K.PlayerChase.Bounty.Base + w.K.PlayerChase.Bounty.PotShare * pot)
		check("the cop got the bounty", #arr == 1 and B.profile.cash - cashB0 == bounty, (B.profile.cash - cashB0) .. " of " .. bounty)
		w.run(2.2)
		local busted = w.event(A, "Busted")
		check("BUSTED: the pot, no fine", busted ~= nil and busted.e.fined == 0, busted and (busted.e.earned .. " - " .. busted.e.fined))
		check("chase over, back to NO POLICE", (A:GetAttribute("Heat") or 0) == 0 and A:GetAttribute("PoliceMode") == "None")
		check("the cops heard it ended (arrested)", #w.copMsgs(B, "end") >= 1 and w.copMsgs(B, "end")[1].e.reason == "arrested")
		w.run(3.6)
		check("released: uncuffed, back in the car, car free", A:GetAttribute("Cuffed") == nil and A.riding == true and A.car.PrimaryPart.Anchored == false and A:GetAttribute("CopBar") == nil)
		say(string.format("     thief cash %d -> %d (pot %d, fine %d); cop +%d", cashA0, A.profile.cash, busted and busted.e.earned or -1, busted and busted.e.fined or -1, B.profile.cash - cashB0))
	end

	-- 2. the bar drains, distance matters, two cops add up and share, a cop in the thief's car doesn't count, Arrest Speed
	if want("bar") then
		local w = newWorld()
		local A = w.addPlayer("Thief", 1, Vector3.new(0, 2.2, 0), 1000)
		local B = w.addPlayer("CopB", 2, Vector3.new(3000, 2.2, 0), 0, true)
		local C = w.addPlayer("CopC", 3, Vector3.new(-2000, 2.2, 0), 0, true)
		w.handlers.PickRole(B, "Cop")
		w.handlers.PickRole(C, "Cop")
		w.handlers.PickRole(A, "Thief")
		w.CS:setMode(A, "Player")
		w.run(3)
		check("(bar setup) chase on, bar empty", (A:GetAttribute("Heat") or 0) > 0 and A:GetAttribute("CopBar") == nil)
		-- B at 30 studs: closeness 0.62 -> ~5.7 s
		B.car.PrimaryPart.CFrame = CFrame.new(Vector3.new(30, 2.2, 0))
		local t0, full = w.t, nil
		w.run(9, function()
			if (A:GetAttribute("CopBar") or 0) >= 0.5 and not full then
				full = (w.t - t0) * 2
				return true
			end
			return false
		end)
		local expect = w.K.fillSeconds(0, 30)
		check("at 30 studs it fills slower", full ~= nil and math.abs(full - expect) < 0.6, string.format("%.2f vs %.2f", full or -1, expect))
		w.CS:setMode(A, "None")
		w.run(0.3)
		check("NO POLICE can't end it while the bar is on them", (A:GetAttribute("Heat") or 0) > 0 and A:GetAttribute("ChaseDifficulty") == "Player")
		-- B goes away: it drains
		B.car.PrimaryPart.CFrame = CFrame.new(Vector3.new(3000, 2.2, 0))
		local b0 = A:GetAttribute("CopBar") or 0
		w.run(1)
		local b1 = A:GetAttribute("CopBar") or 0
		check("no cop in range: it drains", b1 < b0, string.format("%.2f -> %.2f", b0, b1))
		w.run(5)
		check("drained to empty (attribute cleared)", A:GetAttribute("CopBar") == nil)
		-- a cop riding in the thief's car doesn't count
		B.rideIn = A.car
		w.run(2)
		check("a cop in the thief's own car doesn't fill it", A:GetAttribute("CopBar") == nil)
		B.rideIn = nil
		-- two cops at 10 studs, B with Arrest Speed 5: (1 x 2.0 + 1 x 1.0) / 3.5 a second
		B.profile.cop.arrest = 5
		B.follow = function(cop) cop.car.PrimaryPart.CFrame = A.car.PrimaryPart.CFrame * CFrame.new(10, 0, 0) end
		C.follow = function(cop) cop.car.PrimaryPart.CFrame = A.car.PrimaryPart.CFrame * CFrame.new(-10, 0, 0) end
		local pot = A:GetAttribute("ChaseEarned") or 0
		t0, full = w.t, nil
		w.run(4, function()
			if (A:GetAttribute("CopBar") or 0) >= 1 and not full then
				full = w.t - t0
				return true
			end
			return false
		end)
		local both = w.K.PlayerChase.Arrest.FillTime / (w.K.arrestMult(5) + w.K.arrestMult(0))
		check("two cops (one at Arrest Speed 5) add up", full ~= nil and math.abs(full - both) < 0.3, string.format("%.2f vs %.2f", full or -1, both))
		w.run(0.7)
		local total = math.floor(w.K.PlayerChase.Bounty.Base + w.K.PlayerChase.Bounty.PotShare * pot)
		check("they share the bounty", math.abs(B.profile.cash - total / 2) <= 1 and math.abs(C.profile.cash - total / 2) <= 1, B.profile.cash .. " / " .. C.profile.cash .. " of " .. total)
		B.follow, C.follow = nil, nil
		w.run(6)
	end

	-- 3. PLAYER CHASE's AI police (2026-11-06: "it also has normal mode police coming after you, if a person comes then the police leave. If
	-- the person leaves the police come after 30s. After 3min it goes to hard police, after 7 it does to 4 star and after 10 it goes to 5",
	-- "no fine, and you make like half as much as normal mode")
	if want("ai") then
		local w = newWorld()
		local PCf = w.K.PlayerChase
		local A = w.addPlayer("Thief", 1, Vector3.new(0, 2.2, 0), 1000)
		local B = w.addPlayer("Cop", 2, Vector3.new(3000, 2.2, 0), 0, true)
		w.handlers.PickRole(B, "Cop")
		w.handlers.PickRole(A, "Thief")
		w.CS:setMode(A, "Player")
		w.run(3)
		local d = w.CS:difficultyOf(A)
		check("starts on NORMAL's AI police, the AI on", (A:GetAttribute("Heat") or 0) > 0 and d and d.AIMode == "Normal" and w.CS:chased()[A] ~= nil, d and d.AIMode)
		check("its stars: NORMAL's 2 (ChaseStars)", A:GetAttribute("ChaseStars") == 2, A:GetAttribute("ChaseStars"))
		check("no fine (ChaseFine 0)", A:GetAttribute("ChaseFine") == 0, A:GetAttribute("ChaseFine"))
		-- the pay: an AI cop 100 studs off, driving at 60: half NORMAL's pot rate
		w.aiNear = 100
		w.place(A, A.car.PrimaryPart.Position, Vector3.new(60, 0, 0))
		w.run(1)
		local pot0, t0 = A:GetAttribute("ChaseEarned") or 0, w.t
		w.run(20)
		local rate = ((A:GetAttribute("ChaseEarned") or 0) - pot0) / (w.t - t0)
		local normal = w.CC.Difficulty.Normal.Earn.PerSecond
		check("pays half NORMAL's rate", math.abs(rate - normal * PCf.PayShare) < 0.4, string.format("%.2f/s vs NORMAL %.2f/s", rate, normal))
		-- a cop comes within Takeover: the AI police leave
		B.follow = function(cop) cop.car.PrimaryPart.CFrame = A.car.PrimaryPart.CFrame * CFrame.new(PCf.Takeover - 30, 0, 0) end
		local took = w.run(2, function() return w.event(A, "CopTakeover") ~= nil end)
		check("a cop within Takeover: the AI police leave", took ~= nil and w.CS:chased()[A] == nil and #w.released >= 1, took)
		w.run(0.5)
		check("their stars go (ChaseStars 0)", A:GetAttribute("ChaseStars") == 0, A:GetAttribute("ChaseStars"))
		-- between Takeover and Release: they stay away
		B.follow = function(cop) cop.car.PrimaryPart.CFrame = A.car.PrimaryPart.CFrame * CFrame.new((PCf.Takeover + PCf.Release) / 2, 0, 0) end
		w.run(PCf.Return + 10)
		check("a cop between Takeover and Release: still away", w.CS:chased()[A] == nil)
		-- the cop goes past Release: back after Return s
		B.follow = function(cop) cop.car.PrimaryPart.CFrame = A.car.PrimaryPart.CFrame * CFrame.new(PCf.Release + 200, 0, 0) end
		local tGo = w.t
		local back = w.run(PCf.Return + 5, function() return w.CS:chased()[A] ~= nil end)
		check("the cop gone: they come back after Return s", back ~= nil and math.abs((w.t - tGo) - PCf.Return) < 0.5, back)
		local ev = nil
		for _, m in w.events do
			if m.p == A and m.e.type == "CopTakeover" and m.e.on == false then
				ev = m
			end
		end
		check("... with the banner's event (CopTakeover off, NORMAL)", ev ~= nil and ev.e.difficulty == "Normal")
		-- the phases: HARD at 3:00, EXTREME at 7:00, INSANE at 10:00 (the chase clock moved on with addProgress)
		local function phaseAt(seconds)
			local now = w.t
			local start = A:GetAttribute("ChaseTime") or 0
			w.CS:addProgress(A, seconds - start - 0.5)
			w.run(1.5)
			local dd = w.CS:difficultyOf(A)
			return dd and dd.AIMode, A:GetAttribute("ChaseStars"), A:GetAttribute("Heat"), now
		end
		local m1, s1, h1 = phaseAt(180)
		check("3:00: HARD police, 3 stars, from level 1", m1 == "Hard" and s1 == 3 and h1 == 1, tostring(m1) .. " " .. tostring(s1) .. " " .. tostring(h1))
		local m2, s2 = phaseAt(420)
		check("7:00: EXTREME, 4 stars", m2 == "Extreme" and s2 == 4, tostring(m2) .. " " .. tostring(s2))
		local m3, s3 = phaseAt(600)
		check("10:00: INSANE, 5 stars", m3 == "Insane" and s3 == 5, tostring(m3) .. " " .. tostring(s3))
		local phases = 0
		for _, m in w.events do
			if m.p == A and m.e.type == "PlayerPhase" then
				phases += 1
			end
		end
		check("a PlayerPhase event for each", phases == 3, phases)
		local dd = w.CS:difficultyOf(A)
		check("INSANE's police, PLAYER CHASE's pay and fine", dd and dd.PlayerChase == true and dd.Fine == 0 and dd.Earn.PerSecond == normal * PCf.PayShare)
		-- caught by the AI police: the pot paid, no fine
		local cash0 = A.profile.cash
		local pot = math.floor(A:GetAttribute("ChaseEarned") or 0)
		local res = w.CS:caught(A)
		check("caught: the pot paid, no fine", res ~= nil and res.fined == 0 and A.profile.cash - cash0 == res.earned and res.earned >= pot - 1, res and (res.earned .. " - " .. res.fined))
		w.run(0.5)
		check("the cops heard it ended", #w.copMsgs(B, "end") >= 1)
		-- no cop online at all: still pickable, the AI police come
		B.follow = nil
		w.handlers.PickRole(B, "Thief")
		w.run(0.3)
		w.CS:setMode(A, "Player")
		local st2 = w.run(20, function() return (A:GetAttribute("Heat") or 0) > 0 end)
		check("no cop online: PLAYER CHASE starts, the AI police on", st2 ~= nil and w.CS:chased()[A] ~= nil and w.ws.CopsOnline == 0, st2)
		w.run(30)
		check("... and it doesn't end by itself", (A:GetAttribute("Heat") or 0) > 0)
	end

	-- 6. the police outfit: on a cop out of a seat, back off as a thief; nothing while seated
	if want("outfit") then
		local w = newWorld()
		local A = w.addPlayer("Cop", 1, Vector3.new(0, 2.2, 0), 0, true)
		local own = A.look()
		w.handlers.PickRole(A, "Cop")
		w.run(2)
		check("seated: no outfit yet", #A.applied == 0 and A.Character:GetAttribute("CopOutfit") == nil, #A.applied)
		A.riding = false
		w.run(1)
		local u = A.look()
		check("out of the car: the uniform", A.Character:GetAttribute("CopOutfit") == true and u.Shirt == 0 and u.Pants == 0 and u.HatAccessory == "22588878", u.HatAccessory)
		check("navy torso and arms, dark legs", u.TorsoColor == Color3.fromRGB(26, 44, 96) and u.LeftArmColor == u.TorsoColor and u.LeftLegColor == Color3.fromRGB(24, 26, 32))
		w.run(2)
		check("dressed once", #A.applied == 1, #A.applied)
		w.handlers.PickRole(A, "Thief")
		w.run(1)
		local back = A.look()
		check("a thief again: their own look back", A.Character:GetAttribute("CopOutfit") == nil and back.Shirt == own.Shirt and back.HatAccessory == own.HatAccessory, back.HatAccessory)
	end

	-- 7. Studio's practice thief (Workspace attribute TestThiefBot): the second player is a bot thief in PLAYER CHASE, again after a catch
	if want("bot") then
		local w = newWorld()
		w.ws.TestThiefBot = true
		local H = w.addPlayer("Human", 1, Vector3.new(0, 2.2, 0), 0)
		local Bt = w.addPlayer("Bot", 2, Vector3.new(800, 2.2, 0), 0)
		Bt.profile.tutorial = { step = "car", done = false, f = 0 }
		w.profileReady(H)
		w.profileReady(Bt)
		check("the second player is the bot, the first isn't", Bt:GetAttribute("ThiefBot") == true and H:GetAttribute("ThiefBot") == nil)
		check("the bot's tutorial done, the human owns COP", Bt.profile.tutorial.done == true and w.K.ownsCop(H.profile))
		w.handlers.PickRole(H, "Cop")
		w.run(2)
		check("the bot is a thief", Bt:GetAttribute("Role") == "Thief" and H:GetAttribute("Role") == "Cop")
		local on = w.run(20, function() return (Bt:GetAttribute("Heat") or 0) > 0 end)
		check("the bot's PLAYER CHASE starts", on ~= nil and Bt:GetAttribute("ChaseDifficulty") == "Player", on)
		w.run(0.5)
		check("the cop got the call", #w.copMsgs(H, "call") >= 1)
		Bt.riding = false
		w.run(2)
		check("out of the car: seated again", Bt.riding == true)
		w.CS:caught(Bt)
		local again = w.run(20, function() return (Bt:GetAttribute("Heat") or 0) > 0 end)
		check("after a catch: PLAYER CHASE again", again ~= nil, again)
		w.ws.TestThiefBot = nil
	end

	-- 4. the cop shop's ARREST SPEED, role switching rules, a thief leaving mid-chase
	if want("shop") then
		local w = newWorld()
		local A = w.addPlayer("Thief", 1, Vector3.new(0, 2.2, 0), 900)
		local B = w.addPlayer("Cop", 2, Vector3.new(500, 2.2, 0), 3600, true)
		w.handlers.PickRole(B, "Cop")
		w.handlers.PickRole(A, "Thief")
		w.handlers.CopUpgrade(A, "Arrest")
		check("a thief can't buy ARREST SPEED", A.profile.cop == nil and A.profile.cash == 900)
		w.handlers.CopUpgrade(B, "Arrest")
		check("a cop buys level 1 for 500", B.profile.cop and B.profile.cop.arrest == 1 and B.profile.cash == 3100, B.profile.cash)
		w.handlers.CopUpgrade(B, "Arrest")
		check("level 2 for 3,000", B.profile.cop.arrest == 2 and B.profile.cash == 100, B.profile.cash)
		w.handlers.CopUpgrade(B, "Arrest")
		check("level 3 refused: not enough cash", B.profile.cop.arrest == 2 and B.profile.cash == 100)
		-- the sanitizer keeps the level, clamps junk
		local prof = {}
		for _, fn in w.sanitizers do
			fn(prof, { cop = { arrest = 99 } })
		end
		check("sanitizer clamps the saved level", prof.cop and prof.cop.arrest == #w.K.Upgrade.Arrest.Prices)
		local prof2 = {}
		for _, fn in w.sanitizers do
			fn(prof2, {})
		end
		check("sanitizer default 0", prof2.cop and prof2.cop.arrest == 0)
		-- switching role mid-chase is refused (A owns the cop role here, so the chase is the reason)
		A.profile.cop = { arrest = 0, owned = true }
		w.CS:setMode(A, "Player")
		w.run(3)
		w.handlers.PickRole(A, "Cop")
		local r = w.copMsgs(A, "role")
		check("no switching to cop mid-chase", A:GetAttribute("Role") == "Thief" and r[#r] and r[#r].e.ok == false and r[#r].e.why == "chase")
		-- the thief leaves: the cops hear it
		w.leave(A)
		w.run(0.5)
		local ends = w.copMsgs(B, "end")
		check("thief left: the cops' marker goes", #ends == 1 and ends[1].e.reason == "left")
		check("PlayerChases back to 0", w.ws.PlayerChases == 0, w.ws.PlayerChases)
	end

	-- 5. becoming a cop costs CopsConfig.Unlock.Price once (user: "being a police officer you have to purchase for $")
	if want("unlock") then
		local w = newWorld()
		local price = w.K.Unlock.Price
		local A = w.addPlayer("Newbie", 1, Vector3.new(0, 2.2, 0), 10000)
		local T = w.addPlayer("Thief2", 3, Vector3.new(900, 2.2, 0), 0)
		local O = w.addPlayer("OldCop", 2, Vector3.new(400, 2.2, 0), 0, true)
		w.handlers.PickRole(A, "Cop")
		local r = w.copMsgs(A, "role")
		check("COP not bought: PickRole refused (locked)", A:GetAttribute("Role") == nil and r[#r] and r[#r].e.ok == false and r[#r].e.why == "locked", r[#r] and r[#r].e.why)
		w.handlers.CopUpgrade(A, "Role")
		r = w.copMsgs(A, "role")
		check("short of cash: refused, nothing taken", A.profile.cash == 10000 and not w.K.ownsCop(A.profile) and r[#r] and r[#r].e.why == "cash", A.profile.cash)
		A.profile.cash = price + 5000
		w.handlers.CopUpgrade(A, "Role")
		r = w.copMsgs(A, "role")
		check("bought: the price taken, owned, a cop at once", A.profile.cash == 5000 and w.K.ownsCop(A.profile) and A:GetAttribute("Role") == "Cop" and r[#r] and r[#r].e.ok == true and r[#r].e.role == "Cop", A.profile.cash)
		w.run(0.3)
		check("their car is the police car (CopCar)", A.car:GetAttribute("CopCar") == true)
		w.handlers.CopUpgrade(A, "Role")
		check("bought again: nothing taken", A.profile.cash == 5000 and A:GetAttribute("Role") == "Cop", A.profile.cash)
		w.handlers.PickRole(A, "Thief")
		w.handlers.PickRole(A, "Cop")
		check("once bought, COP is free to pick", A:GetAttribute("Role") == "Cop" and A.profile.cash == 5000)
		w.handlers.PickRole(O, "Cop")
		check("an owner from before picks COP for free", O:GetAttribute("Role") == "Cop" and O.profile.cash == 0)
		-- mid-chase: refused before any cash goes
		T.profile.cash = price * 2
		w.handlers.PickRole(T, "Thief")
		w.CS:setMode(T, "Player")
		w.run(3)
		w.handlers.CopUpgrade(T, "Role")
		r = w.copMsgs(T, "role")
		check("mid-chase: refused, nothing taken", T.profile.cash == price * 2 and not w.K.ownsCop(T.profile) and r[#r] and r[#r].e.why == "chase", T.profile.cash)
		-- the sanitizer keeps it, clamps junk
		local prof = {}
		for _, fn in w.sanitizers do
			fn(prof, { cop = { owned = true, arrest = 2 } })
		end
		check("sanitizer keeps owned + the level", prof.cop and prof.cop.owned == true and prof.cop.arrest == 2)
		local prof2 = {}
		for _, fn in w.sanitizers do
			fn(prof2, { cop = { owned = "yes" } })
		end
		check("sanitizer: junk owned = false", prof2.cop and prof2.cop.owned == false)
	end

	-- every world's script errors / warnings
	local nErr, nWarn = 0, 0
	for _, w in worlds do
		for i, e in w.errors do
			nErr += 1
			if nErr <= 4 then
				say("ERROR " .. string.sub(e, 1, 600))
			end
		end
		for _, m in w.warns do
			nWarn += 1
			if nWarn <= 6 then
				say("warn  " .. string.sub(m, 1, 300))
			end
		end
	end
	check("no script errors in the services", nErr == 0, nErr)
	say("")
	say("fails: " .. fails .. "  (warnings: " .. nWarn .. ")")
	return table.concat(out, "\n")
end
