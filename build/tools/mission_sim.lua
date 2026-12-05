-- mission_sim (MAIN's, 2026-11-06): the REAL MissionService + Missions.Rules + Missions.Config + MissionController
-- (from MAIN's src on disk, found through build/manifest.json) on a fake world: fake players, characters, cars,
-- positions, clocks, Net, DataService, ChaseService and Places. Edit mode, no play. Made from the heist copy's
-- [UPDATE TREES/heist/tools/mission_sim.lua (which keeps testing that copy) once the user worked on the missions in the
-- main place ("ok now lets work in live game not the local game"): main's ChaseConfig, Config, DriveConfig, AdminAbuse
-- Config and Hud come from disk too (never the running Studio's), and its checks follow main's rules.
-- Run it in an IDLE Studio ([TEST], a local copy...), NEVER the main place (a play test there may be running):
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/build/tools/mission_sim.lua", true))()()
-- Returns "PASS n / FAIL m" and every check's line.
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/"

return function(): string
	assert(game.PlaceId ~= 122379697375766, "mission_sim (main): run it in an idle Studio, never the main place")
	-- main's files: DataModel path (a/b/c) -> src file, from the manifest
	local FILE: { [string]: string } = {}
	for _, e in HS:JSONDecode(HS:GetAsync(BASE .. "build/manifest.json", true)) do
		FILE[(string.gsub(e.path, "%.", "/"))] = e.file
	end
	local function srcOf(path: string): string
		local f = FILE[path]
		assert(f, "mission_sim (main): not in the manifest: " .. path)
		return HS:GetAsync(BASE .. f, true)
	end
	local lines, pass, failN = {}, 0, 0
	local function check(name: string, ok: boolean, info: any?)
		if ok then
			pass += 1
		else
			failN += 1
		end
		table.insert(lines, (if ok then "ok   " else "FAIL ") .. name .. (if info ~= nil then "  (" .. tostring(info) .. ")" else ""))
	end

	-- clocks -----------------------------------------------------------------------------------------------------
	local T = { clock = 100, server = 5000, unix = 1800000000 }
	local function advance(dt: number)
		T.clock += dt
		T.server += dt
		T.unix += dt
	end
	local fakeOs = setmetatable({ clock = function() return T.clock end, time = function() return math.floor(T.unix) end }, { __index = os })

	-- signals / fake instances -----------------------------------------------------------------------------------
	local function signal()
		local s = { fns = {} }
		function s:Connect(fn)
			table.insert(self.fns, fn)
			return { Disconnect = function() end }
		end
		function s:Fire(...)
			for _, fn in self.fns do
				fn(...)
			end
		end
		return s
	end
	local function fakeInst(name: string, class: string, props: any?)
		local o = { Name = name, ClassName = class, children = {}, Changed = signal(), ChildAdded = signal(), ChildRemoved = signal() }
		function o:FindFirstChild(n)
			return self.children[n]
		end
		function o:WaitForChild(n)
			return self.children[n]
		end
		function o:IsA(c)
			return c == self.ClassName or (c == "BasePart" and (self.ClassName == "Part"))
		end
		function o:GetChildren()
			local out = {}
			for _, c in self.children do
				table.insert(out, c)
			end
			return out
		end
		function o:Clone()
			return fakeInst(self.Name, self.ClassName, { cloneOf = self })
		end
		function o:Destroy() end
		if props then
			for k, v in props do
				o[k] = v
			end
		end
		return o
	end
	local function child(parent, c)
		parent.children[c.Name] = c
		c.Parent = parent
		return c
	end

	-- the data tree ------------------------------------------------------------------------------------------------
	local RS = fakeInst("ReplicatedStorage", "ReplicatedStorage")
	local SharedF = child(RS, fakeInst("Shared", "Folder"))
	local NetTok = child(SharedF, fakeInst("Net", "ModuleScript"))
	local MissionsF = child(SharedF, fakeInst("Missions", "Folder"))
	local ConfigTok = child(MissionsF, fakeInst("Config", "ModuleScript"))
	local RulesTok = child(MissionsF, fakeInst("Rules", "ModuleScript"))
	local ChaseRulesTok = child(MissionsF, fakeInst("ChaseRules", "ModuleScript"))
	local ChaseConfigTok = child(SharedF, fakeInst("ChaseConfig", "ModuleScript"))
	local SharedConfigTok = child(SharedF, fakeInst("Config", "ModuleScript")) -- (main's Shared.Config: ChaseConfig requires it)
	local PlacesTok = child(MissionsF, fakeInst("Places", "ModuleScript"))
	local Services = fakeInst("Services", "Folder")
	local SvcTok = child(Services, fakeInst("MissionService", "ModuleScript"))
	child(Services, fakeInst("DataService", "ModuleScript"))
	child(Services, fakeInst("ChaseService", "ModuleScript"))
	child(Services, fakeInst("ShopService", "ModuleScript")) -- (crates: MissionService's "crates" reward, 2026-11-06)

	-- Places: spots on a line, courses in the open --------------------------------------------------------------
	local spotOrder = { "spot_tuning", "spot_piercafe", "spot_fishmarket", "spot_lighthouse", "spot_alley", "spot_parking", "spot_showroom", "spot_cornershop", "spot_park", "spot_yard", "spot_stuntpark", "spot_ravine", "spot_penthouse", "spot_skydeck", "spot_cloudring", "spot_boss" }
	local Spots = {}
	for i, id in spotOrder do
		Spots[id] = { cf = CFrame.new(i * 1000, 3, 0), district = "Test" }
	end
	local function line(n, from, step)
		local out = {}
		for i = 1, n do
			out[i] = from + step * (i - 1)
		end
		return out
	end
	local PLACES = {
		Spots = Spots,
		Courses = {
			course_firstflight = { kind = "tokens", start = CFrame.new(0, 10, 5000), points = line(8, Vector3.new(0, 10, 5000), Vector3.new(0, 0, 60)) },
			course_harbour = { kind = "tokens", start = CFrame.new(0, 10, 9000), points = line(10, Vector3.new(0, 10, 9000), Vector3.new(0, 0, 60)) },
			course_yard = { kind = "tokens", start = CFrame.new(0, 10, 12000), points = line(8, Vector3.new(0, 10, 12000), Vector3.new(0, 0, 60)) },
			course_skyline = {
				kind = "tokens", start = CFrame.new(3000, 100, 3000), points = line(12, Vector3.new(3000, 100, 3000), Vector3.new(0, 10, 50)),
				finish = { cf = CFrame.new(3000, 300, 3800), size = Vector3.new(60, 10, 60) },
			},
			course_cloudring = { kind = "rings", start = CFrame.new(-3000, 300, 0), points = line(10, Vector3.new(-3000, 300, 0), Vector3.new(0, 0, -150)), ringRadius = 14 },
		},
		Zones = {
			zone_overlook = { cf = CFrame.new(-5000, 120, 0), size = Vector3.new(30, 20, 30) },
			zone_penthouse = { cf = CFrame.new(-6000, 400, 0), size = Vector3.new(60, 20, 60) },
			zone_lighthouse = { cf = CFrame.new(4000, 90, 0), size = Vector3.new(30, 10, 30) },
			zone_skydeck = { cf = CFrame.new(14000, 500, 0), size = Vector3.new(80, 10, 80) },
			zone_home = { cf = CFrame.new(-7000, 2, 0), size = Vector3.new(120, 20, 150) },
		},
	}

	-- world / players ------------------------------------------------------------------------------------------------
	local Cars = fakeInst("Cars", "Folder")
	local spotsFolder = Instance.new("Folder")
	spotsFolder.Name = "MissionSpots_sim"
	local WS = {
		GetServerTimeNow = function() return T.server end,
		FindFirstChild = function(_, n)
			if n == "Cars" then
				return Cars
			elseif n == "MissionSpots" then
				return spotsFolder
			end
			return nil
		end,
	}
	local Players = { PlayerAdded = signal(), PlayerRemoving = signal(), list = {} }
	function Players:GetPlayers()
		return self.list
	end
	local PhysicsServiceFake = setmetatable({}, { __index = function() return function() return true end end })
	PhysicsServiceFake.GetRegisteredCollisionGroups = function() return { { name = "Default" }, { name = "Characters" }, { name = "PlayerCars" } } end
	local fakeGame = {
		GetService = function(_, n)
			if n == "Players" then
				return Players
			elseif n == "ReplicatedStorage" then
				return RS
			elseif n == "PhysicsService" then
				return PhysicsServiceFake
			end
			return game:GetService(n)
		end,
	}

	-- stubs -----------------------------------------------------------------------------------------------------------
	local handlers, events = {}, {}
	local NetStub = {
		handle = function(name, fn) handlers[name] = fn end,
		on = function(name, fn) handlers[name] = fn end,
		fire = function(player, name, kind, data)
			table.insert(player.events, { name = name, kind = kind, data = data })
		end,
	}
	local profiles = {}
	local sanitizers = {}
	local DataStub = {
		get = function(_, p) return profiles[p] end,
		addCash = function(_, p, amount) profiles[p].cash += amount end,
		addSanitizer = function(_, fn, owner) table.insert(sanitizers, { fn = fn, owner = owner }) end,
		onReady = function(_, p, fn) fn(profiles[p]) end,
		stats = function(_, p) return p.stats end,
	}
	-- ChaseService: the real one's rules this sim needs, with hooks_mission's ChaseService hooks in (#7 startChase's
	-- override, #8 the tick's override, #9 setMode: a chase quest's chase ignores other modes, NO POLICE ends it).
	-- chaseLog: every start / end, with how many Mission events the player had by then (the order checks).
	local chaseLog = {}
	local ChaseStub: any = {}
	ChaseStub.heatOf = function(_, p) return p.heat or 0 end
	ChaseStub.isChased = function(_, p) return (p.heat or 0) > 0 and not p.arresting end
	ChaseStub.difficultyOf = function(_, p) return if (p.heat or 0) > 0 then p.chaseD else nil end
	function ChaseStub:_end(p, why)
		p.heat = 0
		p.chaseD = nil
		table.insert(chaseLog, { p = p, what = "end", why = why, at = T.clock, ev = #p.events })
	end
	ChaseStub.startChase = function(self, p, diff)
		if (p.heat or 0) > 0 or (p.cooldownUntil or 0) > T.clock then
			return false
		end
		p.heat = 1
		p.chaseD, p.chaseName = { Fine = 400, StuntMult = 1, Own = diff }, diff
		if self.override then
			local od, oname = self.override(p)
			if od then
				p.chaseD, p.chaseName = od, oname or diff
			end
		end
		table.insert(chaseLog, { p = p, what = "start", at = T.clock, ev = #p.events })
		return true
	end
	ChaseStub.tickHook = function(self, p)
		if (p.heat or 0) > 0 and self.override then
			local od, oname = self.override(p)
			if od and od ~= p.chaseD then
				p.chaseD, p.chaseName = od, oname or p.chaseName
			end
		end
	end
	ChaseStub.setMode = function(self, p, mode, fromProfile)
		if self.override and not fromProfile then
			local od = self.override(p)
			if od then
				if mode == "None" and (p.heat or 0) > 0 then
					self:_end(p, "picker")
				end
				return
			end
		end
		if p.arresting then
			return -- (the real one: too late, the officer is there)
		end
		if (p.heat or 0) > 0 and mode == "None" then
			self:_end(p, if fromProfile then "mission" else "picker")
		end
		p.mode = mode
	end

	-- module loading -----------------------------------------------------------------------------------------------
	local loaded = {}
	local fakeTask = {
		spawn = function(fn, ...)
			pcall(fn, ...)
		end,
		defer = function(fn, ...)
			pcall(fn, ...)
		end,
		delay = function() end,
		wait = function()
			error("sim: no waiting")
		end,
	}
	local function load(path: string, scriptTok: any, extra: any?): any
		local src = srcOf(path)
		local fn = assert(loadstring(src, "=" .. path))
		local env = setmetatable({ game = fakeGame, workspace = WS, script = scriptTok, os = fakeOs, task = fakeTask }, { __index = getfenv(0) })
		for k, v in extra or {} do
			env[k] = v
		end
		env.require = function(tok)
			local m = loaded[tok]
			if m ~= nil then
				return m
			end
			if tok == PlacesTok or (type(tok) == "table" and tok.cloneOf == PlacesTok) then
				return PLACES
			end
			error("sim: unknown require " .. tostring(tok and tok.Name))
		end
		setfenv(fn, env)
		return fn()
	end
	loaded[NetTok] = NetStub
	loaded[Services.children.DataService] = DataStub
	loaded[Services.children.ChaseService] = ChaseStub
	-- ShopService: giveCrate into the fake profile's inventory, every call kept
	local crateLog = {}
	loaded[Services.children.ShopService] = {
		giveCrate = function(_, p, crateId, n)
			local pr = profiles[p]
			pr.crates = pr.crates or {}
			pr.crates[crateId] = (pr.crates[crateId] or 0) + (n or 1)
			table.insert(crateLog, { p = p, id = crateId, n = n })
		end,
	}
	DataStub.push = function() end
	loaded[ConfigTok] = load("ReplicatedStorage/Shared/Missions/Config", ConfigTok)
	loaded[RulesTok] = load("ReplicatedStorage/Shared/Missions/Rules", RulesTok)
	loaded[ChaseRulesTok] = load("ReplicatedStorage/Shared/Missions/ChaseRules", ChaseRulesTok)
	loaded[SharedConfigTok] = load("ReplicatedStorage/Shared/Config", SharedConfigTok)
	loaded[ChaseConfigTok] = load("ReplicatedStorage/Shared/ChaseConfig", ChaseConfigTok) -- (main's real one, from disk)
	local Config, Rules = loaded[ConfigTok], loaded[RulesTok]
	-- (2026-11-07: falls are friendlier, Rules.Fall Grace 1.75 / Rise 1.5 / GroundDrop 12 / Pad 5. The fall checks below were
	-- written for the instant rule, one check = one tick: they run with the old numbers. The new rule's own checks are in
	-- backups/2026-11-07-platforms/tools/quest_sim.lua)
	Rules.Fall.Grace, Rules.Fall.Rise, Rules.Fall.GroundDrop, Rules.Fall.Pad = 0, math.huge, 6, 2
	local MS = load("ServerScriptService/Services/MissionService", SvcTok)

	-- fake player helpers ---------------------------------------------------------------------------------------
	-- seed = mission ids already cleared long ago (the chain's earlier steps), so a test can start mid-story
	local function newPlayer(name: string, seed: { string }?)
		local p = { Name = name, UserId = #Players.list + 1, attrs = {}, events = {}, CharacterAdded = signal(), heat = 0 }
		function p:SetAttribute(k, v) self.attrs[k] = v end
		function p:GetAttribute(k) return self.attrs[k] end
		local root = { Position = Vector3.zero, IsA = function(_, c) return c == "BasePart" end }
		local hum = { Health = 100, SeatPart = nil, Died = signal(), IsA = function(_, c) return c == "Humanoid" end }
		local char = { Humanoid = hum, HumanoidRootPart = root }
		function char:FindFirstChildOfClass(c) return if c == "Humanoid" then hum else nil end
		function char:FindFirstChild(n) return if n == "HumanoidRootPart" then root else nil end
		function char:WaitForChild(n) return if n == "Humanoid" then hum else nil end
		p.Character = char
		local carPart = { Position = Vector3.zero, IsA = function(_, c) return c == "BasePart" end }
		local car = { Name = "Roadster_" .. p.UserId, Parent = Cars, PrimaryPart = carPart, IsA = function(_, c) return c == "Model" end }
		local seat = { Parent = car }
		p.root, p.hum, p.car, p.carPart, p.seat = root, hum, car, carPart, seat
		profiles[p] = { cash = 0 }
		if seed then
			local m = { done = {}, last = {}, best = {} }
			for _, id in seed do
				m.done[id] = 1
				m.last[id] = math.floor(T.unix) - 100000
			end
			profiles[p].missions = m
		end
		table.insert(Players.list, p)
		Players.PlayerAdded:Fire(p)
		return p
	end
	local function drive(p, on: boolean)
		p.hum.SeatPart = if on then p.seat else nil
	end
	local function at(p, pos: Vector3)
		p.root.Position = pos
		p.carPart.Position = pos
	end
	local function move(p, pos: Vector3, dt: number?)
		at(p, pos)
		advance(dt or 0.1)
		MS:tick()
		ChaseStub:tickHook(p)
	end
	local function spot(npc: string): Vector3
		return Spots[Config.People[npc].spot].cf.Position
	end
	local function lastEvent(p, kind)
		for i = #p.events, 1, -1 do
			if p.events[i].name == "Mission" and (kind == nil or p.events[i].kind == kind) then
				return p.events[i]
			end
		end
		return nil
	end
	local function count(p, kind)
		local n = 0
		for _, e in p.events do
			if e.name == "Mission" and e.kind == kind then
				n += 1
			end
		end
		return n
	end
	local function talk(p, npc)
		return handlers.MissionTalk(p, npc)
	end
	local function accept(p, id)
		handlers.MissionAccept(p, id)
	end
	-- talk to the giver (from the car, at their spot) and accept their offer
	local function take(p, id)
		local m = Config.Missions[id]
		drive(p, true)
		move(p, spot(m.giver) + Vector3.new(0, 0, 5))
		local r = talk(p, m.giver)
		accept(p, id)
		return r
	end
	-- drive straight through a list of points in steps of `speed` studs/s at 10 Hz
	local function driveThrough(p, pts: { Vector3 }, speed: number)
		local cur = p.carPart.Position
		for _, target in pts do
			local d = target - cur
			local steps = math.max(1, math.ceil(d.Magnitude / (speed * 0.1)))
			for s = 1, steps do
				move(p, cur + d * (s / steps), 0.1)
			end
			cur = target
		end
	end

	-- boot ------------------------------------------------------------------------------------------------------------
	MS:Init()
	MS:Start()
	check("boot: handlers registered", handlers.MissionTalk ~= nil and handlers.MissionAccept ~= nil and handlers.MissionQuit ~= nil)
	check("boot: sanitizer registered as MissionService", sanitizers[1] ~= nil and sanitizers[1].owner == "MissionService")
	local anchors = spotsFolder:GetChildren()
	check("boot: one anchor per person with a HeistTalk prompt", #anchors == 16 and anchors[1]:FindFirstChildOfClass("ProximityPrompt") ~= nil
		and anchors[1]:FindFirstChildOfClass("ProximityPrompt"):GetAttribute("HeistTalk") == true, #anchors)
	local a1 = anchors[1]
	check("boot: anchor collides in group HeistNpc, no touch, invisible", a1 and a1.CollisionGroup == "HeistNpc" and a1.CanCollide and not a1.CanTouch and a1.Transparency == 1)

	-- 1 talk range ---------------------------------------------------------------------------------------------------
	local A = newPlayer("A", { "highsociety" }) -- (yard, RAY, is open: needs highsociety; the dock quests are gone)
	drive(A, false)
	move(A, spot("rosa") + Vector3.new(15, 0, 0))
	check("range: on foot 15 studs -> ok", talk(A, "rosa").ok == true)
	move(A, spot("rosa") + Vector3.new(23, 0, 0))
	local r = talk(A, "rosa")
	check("range: on foot 23 studs -> far", r.ok == false and r.reason == "far", r.reason)
	drive(A, true)
	move(A, spot("rosa") + Vector3.new(40, 0, 0))
	check("range: in car 40 studs -> ok", talk(A, "rosa").ok == true)
	move(A, spot("rosa") + Vector3.new(44, 0, 0))
	r = talk(A, "rosa")
	check("range: in car 44 studs -> far", r.ok == false and r.reason == "far", r.reason)
	-- (2026-11-07) at their level only: 20 over / 8 under them in the car -> far, 10 over -> ok
	move(A, spot("rosa") + Vector3.new(10, 20, 0))
	check("level: in car 20 over -> far", talk(A, "rosa").ok == false)
	move(A, spot("rosa") + Vector3.new(10, -12, 0))
	check("level: in car 12 under -> far", talk(A, "rosa").ok == false)
	move(A, spot("rosa") + Vector3.new(10, 10, 0))
	check("level: in car 10 over -> ok", talk(A, "rosa").ok == true)
	r = talk(A, "nobody")
	check("talk: unknown id -> far, no error", r.ok == false)

	-- 2 chase / tutorial refusals -----------------------------------------------------------------------------------
	move(A, spot("rosa") + Vector3.new(5, 0, 0))
	A.heat = 2
	r = talk(A, "rosa")
	check("refuse: in a chase -> chase", r.ok == false and r.reason == "chase", r.reason)
	A.heat = 0
	A:SetAttribute("TutorialActive", true)
	r = talk(A, "rosa")
	check("refuse: tutorial -> tutorial", r.ok == false and r.reason == "tutorial", r.reason)
	A:SetAttribute("TutorialActive", nil)

	-- 3 offer / accept / replace / quit -------------------------------------------------------------------------------
	r = talk(A, "rosa")
	check("offer: rosa offers firstflight, first reward 1000", r.ok and r.offer == "firstflight" and r.reward == 1000 and r.convo == "rosa_offer", r.offer)
	accept(A, "firstflight")
	check("accept: MissionId / Kind / Goal attributes", A.attrs.MissionId == "firstflight" and A.attrs.MissionKind == "tokens" and A.attrs.MissionGoal == 8)
	check("accept: start event with 8 points", lastEvent(A, "start") and #lastEvent(A, "start").data.points == 8)
	r = talk(A, "rosa")
	check("progress: giver of the running mission -> progress lines", r.convo == "rosa_progress" and r.offer == nil)
	move(A, spot("ray") + Vector3.new(5, 0, 0), 0.1)
	r = talk(A, "ray")
	accept(A, "yard")
	check("replace: accepting another replaces it (quit event, new id)", A.attrs.MissionId == "yard" and lastEvent(A, "quit") and lastEvent(A, "quit").data.id == "firstflight")
	handlers.MissionQuit(A)
	check("quit: attributes cleared, quit event", A.attrs.MissionId == nil and lastEvent(A, "quit").data.id == "yard")
	accept(A, "yard")
	check("accept: without a fresh offer -> nothing", A.attrs.MissionId == nil)
	talk(A, "ray")
	advance(Rules.Offer.Expire + 1)
	accept(A, "yard")
	check("accept: offer expired -> nothing", A.attrs.MissionId == nil)
	talk(A, "ray")
	move(A, spot("ray") + Vector3.new(80, 0, 0))
	accept(A, "yard")
	check("accept: walked away from the giver -> nothing", A.attrs.MissionId == nil)

	-- 4 prerequisite ------------------------------------------------------------------------------------------------
	move(A, spot("nova") + Vector3.new(5, 0, 0), 0.1)
	r = talk(A, "nova")
	check("prereq: nova before meetnova -> hello, no offer", r.ok and r.offer == nil and r.convo == "nova_hello", r.convo)
	accept(A, "cloudring")
	check("prereq: cloudring accept refused", A.attrs.MissionId == nil)
	r = take(A, "meetnova")
	check("chain: VIX before the tip-off is done -> hello (hint), no offer, accept refused", r.convo == "vix_hello" and r.offer == nil and A.attrs.MissionId == nil, r.convo)
	profiles[A].missions.done.groceries = 1
	profiles[A].missions.last.groceries = math.floor(T.unix) - 100000
	r = take(A, "meetnova")
	check("chain: the tip-off done -> VIX offers THE ENGINEER", r.offer == "meetnova" and r.convo == "vix_offer", r.offer)
	check("talk mission: meetnova started, target nova", A.attrs.MissionId == "meetnova" and A.attrs.MissionTarget == "nova")
	move(A, spot("nova") + Vector3.new(0, 0, 8), 0.1)
	local cash0 = profiles[A].cash
	r = talk(A, "nova")
	check("arrive: nova_meet lines, done, +600", r.convo == "nova_meet" and r.done == true and profiles[A].cash - cash0 == 600 and A.attrs.MissionId == nil, profiles[A].cash - cash0)
	r = talk(A, "nova")
	check("prereq: after meetnova nova offers cloudring (3000)", r.offer == "cloudring" and r.reward == 3000, r.offer)

	-- 5 rings in order ---------------------------------------------------------------------------------------------
	accept(A, "cloudring")
	local pts = PLACES.Courses.course_cloudring.points
	check("rings: started, goal 10, ends set (120 s)", A.attrs.MissionGoal == 10 and A.attrs.MissionEnds and math.abs(A.attrs.MissionEnds - T.server - 120) < 0.5)
	check("jets: CLOUD RINGS on -> TutorialFly (FLY never runs out)", A.attrs.TutorialFly == true)
	-- fly through ring 2 first (from beside it, crossing its plane)
	local function crossing(i)
		local cf = Rules.ringFrame(pts, i)
		return { cf.Position - cf.LookVector * 20, cf.Position + cf.LookVector * 20 }
	end
	move(A, Vector3.new(-3100, 300, 200), 0.1)
	local c2 = crossing(2)
	move(A, c2[1], 0.1)
	move(A, c2[2], 0.1)
	check("rings: ring 2 out of order doesn't count", (A.attrs.MissionGot or 0) == 0, A.attrs.MissionGot)
	-- now in order; a pass 13 studs off-centre counts (radius 14 + 2), 18 off doesn't
	local cf1 = Rules.ringFrame(pts, 1)
	move(A, cf1.Position - cf1.LookVector * 20 + cf1.RightVector * 18, 0.1)
	move(A, cf1.Position + cf1.LookVector * 20 + cf1.RightVector * 18, 0.1)
	check("rings: 18 studs off-centre misses", (A.attrs.MissionGot or 0) == 0)
	move(A, Vector3.new(-3100, 300, 500), 0.1) -- (a jump round the ring: implausible, no path)
	move(A, cf1.Position - cf1.LookVector * 20 + cf1.RightVector * 13, 0.1)
	move(A, cf1.Position + cf1.LookVector * 20 + cf1.RightVector * 13, 0.1)
	check("rings: ring 1 (13 off-centre) counts", A.attrs.MissionGot == 1, A.attrs.MissionGot)
	cash0 = profiles[A].cash
	local rest = {}
	for i = 2, 10 do
		table.insert(rest, pts[i])
	end
	driveThrough(A, rest, 200)
	check("rings: all 10 in order -> complete +3000", lastEvent(A, "complete") and lastEvent(A, "complete").data.id == "cloudring" and profiles[A].cash - cash0 == 3000, profiles[A].cash - cash0)
	check("rings: 'ring' events = 10", count(A, "ring") == 10, count(A, "ring"))
	check("jets: CLOUD RINGS complete -> TutorialFly off", A.attrs.TutorialFly == nil)

	-- 6 tokens any order + fast car + teleport ------------------------------------------------------------------------
	local B = newPlayer("B")
	take(B, "firstflight")
	local tp = PLACES.Courses.course_firstflight.points
	check("tokens: firstflight started", B.attrs.MissionId == "firstflight")
	-- teleport straight through token 1 (1000 studs in 0.1 s): implausible, nothing counts
	move(B, tp[1] - Vector3.new(500, 0, 0), 0.1)
	move(B, tp[1] + Vector3.new(500, 0, 0), 0.1)
	check("plausibility: a 10,000 studs/s jump across a token counts nothing", (B.attrs.MissionGot or 0) == 0)
	-- 250 studs/s: samples 25 studs apart, the token between two samples (12.5 from each)
	move(B, tp[1] - Vector3.new(12.5, 0, 0), 0.1)
	move(B, tp[1] + Vector3.new(12.5, 0, 0), 0.1)
	check("swept: a token between two samples at 250 studs/s is picked up", B.attrs.MissionGot == 1, B.attrs.MissionGot)
	-- reverse order for the rest
	move(B, tp[8] + Vector3.new(0, 3, 40), 0.1) -- (a jump past the far end: implausible, no path)
	local gotBefore = count(B, "got")
	local rev = {}
	for i = 8, 2, -1 do
		table.insert(rev, tp[i] + Vector3.new(0, 3, 0))
	end
	cash0 = profiles[B].cash
	driveThrough(B, rev, 120)
	check("tokens: any order -> complete, first clear +1000", lastEvent(B, "complete") and lastEvent(B, "complete").data.first == true and profiles[B].cash - cash0 == 1000, profiles[B].cash - cash0)
	check("tokens: 'got' events = 8", count(B, "got") == 8, count(B, "got"))
	local firstRev = nil
	local seen = 0
	for _, e in B.events do
		if e.name == "Mission" and e.kind == "got" then
			seen += 1
			if seen == gotBefore + 1 then
				firstRev = e.data.index
			end
		end
	end
	check("tokens: driven backwards, the first picked up is token 8", firstRev == 8, firstRev)
	check("token pickup radius in a car = 11: a pass 12 off misses", (function()
		local p0, p1 = Vector3.new(0, 12, 0), Vector3.new(0, 12, 10)
		return not Rules.segHitsPoint(p0, p1, Vector3.new(0, 0, 5), Rules.pickupRadius(true)) and Rules.segHitsPoint(p0, p1, Vector3.new(0, 2, 5), Rules.pickupRadius(true))
	end)())

	-- 7 first reward / done lines / cooldown / repeat share -----------------------------------------------------------
	drive(B, true)
	move(B, spot("rosa") + Vector3.new(4, 0, 0), 0.1)
	r = talk(B, "rosa")
	check("done: talking to the giver after a clear -> their done lines", r.convo == "rosa_done", r.convo)
	r = talk(B, "rosa")
	check("cooldown: no offer, done lines + wait > 0", r.offer == nil and r.convo == "rosa_done" and (r.wait or 0) > 0, r.wait)
	local st = lastEvent(B, "state")
	check("state: done count 1, ready = cooldown seconds", st and st.data.done.firstflight == 1 and (st.data.ready.firstflight or 0) > 590, st and st.data.ready.firstflight)
	advance(Rules.Repeat.cooldown + 1)
	r = talk(B, "rosa")
	check("repeat: after 600 s rosa offers again at 25 % (250)", r.offer == "firstflight" and r.reward == 250 and r.repeatShare == 0.25 and r.first == false, r.reward)
	accept(B, "firstflight")
	cash0 = profiles[B].cash
	local all = {}
	for i = 1, 8 do
		table.insert(all, tp[i])
	end
	driveThrough(B, all, 150)
	check("repeat: clear pays 250", profiles[B].cash - cash0 == 250 and lastEvent(B, "complete").data.first == false, profiles[B].cash - cash0)
	move(B, spot("rosa") + Vector3.new(4, 0, 0), 0.1)
	talk(B, "rosa") -- (done lines)
	accept(B, "firstflight")
	check("cooldown: an immediate re-accept is refused", B.attrs.MissionId == nil)

	-- 8 zone reach + timer ---------------------------------------------------------------------------------------------
	local Cc = newPlayer("C", { "firstflight", "cloudring", "highsociety", "yard", "losethem" })
	take(Cc, "overlook")
	check("reach: overlook started, target zone_overlook", Cc.attrs.MissionId == "overlook" and Cc.attrs.MissionTarget == "zone_overlook")
	cash0 = profiles[Cc].cash
	local z = PLACES.Zones.zone_overlook
	move(Cc, z.cf.Position + Vector3.new(0, 40, 0), 0.1) -- (a jump from far: implausible, nothing)
	check("reach: no credit before reaching it", Cc.attrs.MissionId == "overlook")
	driveThrough(Cc, { z.cf.Position + Vector3.new(0, 30, 0), z.cf.Position + Vector3.new(0, 8, 0) }, 60)
	check("reach: touching the zone completes, +1200", lastEvent(Cc, "complete") and lastEvent(Cc, "complete").data.id == "overlook" and profiles[Cc].cash - cash0 == 1200, profiles[Cc].cash - cash0)
	take(Cc, "groceries")
	check("timer: groceries ends in 120 s", Cc.attrs.MissionEnds and math.abs(Cc.attrs.MissionEnds - T.server - 120) < 0.5)
	advance(119)
	MS:tick()
	check("timer: still running at 119 s", Cc.attrs.MissionId == "groceries")
	advance(1.5)
	MS:tick()
	check("timer: fails at 0 with reason time", Cc.attrs.MissionId == nil and lastEvent(Cc, "fail") and lastEvent(Cc, "fail").data.reason == "time")
	-- retry from the giver works right away (a fail never starts a cooldown)
	r = take(Cc, "groceries")
	check("timer: retry from the giver", Cc.attrs.MissionId == "groceries" and r.reward == 800)
	move(Cc, spot("theo") + Vector3.new(0, 0, 6), 0.1)
	r = talk(Cc, "theo")
	check("dock people: THEO (no quest since 2026-11-06) -> hello, no offer", r.convo == "theo_hello" and r.offer == nil, r.convo)
	move(Cc, spot("rosa") + Vector3.new(0, 0, 6), 0.1)
	cash0 = profiles[Cc].cash
	r = talk(Cc, "rosa")
	check("talk: TIP-OFF arrives at ROSA -> rosa_groceries, +800", r.convo == "rosa_groceries" and r.done and profiles[Cc].cash - cash0 == 800, r.convo)

	-- 9 talk target arrival ---------------------------------------------------------------------------------------------
	-- (main, 2026-11-06: ROADBLOCKS is gone with the dock quests; SPARE KEY, DEX -> KENJI, is the plain talk quest here:
	-- Cc cleared LOOKOUT in section 8)
	take(Cc, "vip")
	check("talk: SPARE KEY (after LOOKOUT) started, target kenji", Cc.attrs.MissionId == "vip" and Cc.attrs.MissionTarget == "kenji")
	drive(Cc, false)
	move(Cc, spot("kenji") + Vector3.new(30, 0, 0), 0.1)
	r = talk(Cc, "kenji")
	check("talk: target too far on foot -> far", r.ok == false and r.reason == "far")
	move(Cc, spot("kenji") + Vector3.new(6, 0, 0), 0.1)
	cash0 = profiles[Cc].cash
	r = talk(Cc, "kenji")
	check("talk: arriving -> kenji_vip, +800, his own KEY RUN offer in the same talk", r.convo == "kenji_vip" and r.done and profiles[Cc].cash - cash0 == 800
		and r.next ~= nil and r.next.offer == "keyrun", r.convo)
	-- THEO, MARV, IRIS (user: "remove the dock quests entirely we can keep the people there though"): hello, never an offer
	for _, npc in { "theo", "marv", "iris" } do
		move(Cc, spot(npc) + Vector3.new(0, 0, 6), 0.1)
		r = talk(Cc, npc)
		check("dock people: " .. npc .. " -> their hello, no offer", r.ok == true and r.convo == npc .. "_hello" and r.offer == nil and r.next == nil, r.convo)
	end

	-- 10 skyline: finish after the tokens ------------------------------------------------------------------------------
	profiles[Cc].missions.done.skyline = nil
	take(Cc, "skyline")
	local sp = PLACES.Courses.course_skyline.points
	local fin = PLACES.Courses.course_skyline.finish
	check("finish: skyline goal 13 (12 tokens + finish)", Cc.attrs.MissionGoal == 13, Cc.attrs.MissionGoal)
	driveThrough(Cc, { sp[1] + Vector3.new(0, 0, -100), fin.cf.Position }, 150)
	check("finish: the finish box before the tokens doesn't complete", Cc.attrs.MissionId == "skyline")
	cash0 = profiles[Cc].cash
	local path = {}
	for i = 1, 12 do
		table.insert(path, sp[i])
	end
	table.insert(path, fin.cf.Position)
	driveThrough(Cc, path, 150)
	check("finish: tokens then the box -> complete +2500", lastEvent(Cc, "complete") and lastEvent(Cc, "complete").data.id == "skyline" and profiles[Cc].cash - cash0 == 2500, profiles[Cc].cash - cash0)

	-- 11 death / leaving mid-mission --------------------------------------------------------------------------------------
	take(Cc, "yard")
	Cc.hum.Died:Fire()
	check("death: the active mission fails (died)", Cc.attrs.MissionId == nil and lastEvent(Cc, "fail").data.reason == "died")
	take(Cc, "yard")
	check("leave: yard running", Cc.attrs.MissionId == "yard")
	Players.PlayerRemoving:Fire(Cc)
	check("leave: state dropped", MS.debug(Cc) == nil)
	local okTick = pcall(function()
		MS:tick()
	end)
	check("leave: the judge keeps running", okTick)

	-- 12 car put away: tokens count on foot -------------------------------------------------------------------------------
	local D = newPlayer("D", { "highsociety" })
	take(D, "yard")
	local yp = PLACES.Courses.course_yard.points
	drive(D, false)
	move(D, yp[1] + Vector3.new(0, 0, -20), 0.1)
	move(D, yp[1] + Vector3.new(0, 0, -2), 0.1)
	move(D, yp[1] + Vector3.new(0, 0, 2), 0.1)
	check("on foot: a token walked through counts (radius 6)", D.attrs.MissionGot == 1, D.attrs.MissionGot)

	-- 13 sanitizer -------------------------------------------------------------------------------------------------------
	local junk = MS.sanitize({ done = { firstflight = 3.7, bad = -1, [5] = 2, harbour = 0 / 0 }, last = { firstflight = 1.8e9 }, best = { firstflight = 12.34, x = "fast" } })
	check("sanitize: clamps / drops junk, keeps good", junk.done.firstflight == 3 and junk.done.bad == nil and junk.done.harbour == nil and junk.last.firstflight == 1.8e9 and junk.best.firstflight == 12.34 and junk.best.x == nil)
	check("sanitize: nil -> empty tables", next(MS.sanitize(nil).done) == nil)

	-- 14 Places missing pieces ----------------------------------------------------------------------------------------------
	local savedYard14 = PLACES.Courses.course_yard
	PLACES.Courses.course_yard = nil
	PLACES.Spots.spot_alley = nil
	MS.reloadPlaces()
	local E = newPlayer("E", { "highsociety" })
	drive(E, true)
	move(E, Vector3.new(5000, 3, 5), 0.1)
	r = talk(E, "dex")
	check("missing spot: talk -> far, no error", r.ok == false and r.reason == "far")
	check("missing spot: its anchor removed", spotsFolder:FindFirstChild("dex") == nil)
	take(E, "yard")
	check("missing course: accept -> fail 'missing', nothing active", E.attrs.MissionId == nil and lastEvent(E, "fail") and lastEvent(E, "fail").data.reason == "missing")
	PLACES.Courses.course_yard = savedYard14
	MS.reloadPlaces()

	-- 15 the finale: MARGO -> THE BOSS -> GETAWAY, ten minutes on the run (main, 2026-11-06) ---------------------------
	-- THE BOSS shows only from his meeting on (user: "the boss should only spawn at the very end of task"); GETAWAY is a
	-- 10-minute ESCAPE ("the final challenge is kind of weak should be 10mins of escaping"), every clear gives 5 Pro
	-- crates ("give player 5 pro cases too if they reach the end"), and it can be done again 24 h later
	local F = newPlayer("F", { "vip", "testdrive" })
	drive(F, true)
	move(F, spot("boss") + Vector3.new(0, 0, 6), 0.1)
	r = talk(F, "boss")
	check("finale: THE BOSS before his meeting -> not here (far), no lines", r.ok == false and r.reason == "far" and r.convo == nil, r.reason)
	check("finale: Rules.personShown: THE BOSS not before the meeting, everyone else always", not Rules.personShown("boss", { testdrive = 1 }, nil)
		and Rules.personShown("boss", {}, "meetboss") and Rules.personShown("boss", { meetboss = 1 }, nil) and Rules.personShown("skye", {}, nil)
		and Rules.personShown("iris", {}, nil) and not Rules.personShown("boss", {}, "getaway"))
	r = take(F, "meetboss")
	check("finale: MARGO offers THE BOSS before a test-drive repeat (first clears first)", r.offer == "meetboss" and r.convo == "margo_boss_offer" and r.reward == 1500, r.offer)
	move(F, spot("boss") + Vector3.new(0, 0, 6), 0.1)
	cash0 = profiles[F].cash
	r = talk(F, "boss")
	check("finale: the meeting under way -> he's here: arriving -> boss_meet, +1500", r.convo == "boss_meet" and r.done and profiles[F].cash - cash0 == 1500, r.convo)
	r = talk(F, "boss")
	check("finale: THE BOSS offers GETAWAY, 5000, untimed", r.offer == "getaway" and r.reward == 5000 and r.time == nil, r.offer)
	local gm = Config.Missions.getaway
	check("finale: GETAWAY = an ESCAPE of 600 s, 5 Pro crates, a 24 h cooldown", gm.kind == "escape" and gm.escape == 600 and gm.crates and gm.crates.Pro == 5
		and gm.cooldown == 86400 and gm.zone == nil)
	accept(F, "getaway")
	check("finale: getaway running as an escape, untimed, no target, MissionChase on", F.attrs.MissionId == "getaway" and F.attrs.MissionKind == "escape"
		and F.attrs.MissionTarget == nil and F.attrs.MissionEnds == nil, F.attrs.MissionKind)
	cash0 = profiles[F].cash
	local crates0 = (profiles[F].crates and profiles[F].crates.Pro) or 0
	-- on the run: 60 studs/s, straight on (the chase starts Rules.Chase.StartDelay after the accept)
	local function runF(seconds: number)
		for _ = 1, math.floor(seconds * 10 + 0.5) do
			move(F, F.carPart.Position + Vector3.new(6, 0, 0), 0.1)
		end
	end
	runF(1)
	check("finale: the getaway's chase is on, stage 2 (NORMAL 5) cops, no fine, MissionNeed 600", F.heat == 1 and F.chaseD and F.chaseD.MissionChase == "getaway"
		and F.chaseD.MissionStage == 2 and F.chaseD.Fine == 0 and F.chaseName == "Normal" and F.attrs.MissionNeed == 600 and F.attrs.MissionChaseKind == "escape",
		F.chaseName)
	local stages = {}
	for _, t in { 118, 122, 250, 370, 490, 590 } do
		runF(t - (MS.debug(F).chase and MS.debug(F).chase.counted or 0))
		table.insert(stages, tostring(F.attrs.MissionStage))
	end
	check("finale: a stage up every 120 s from NORMAL 5 (2) to EXTREME 3 (6) (stages at 118 / 122 / 250 / 370 / 490 / 590 s counted)",
		table.concat(stages, ",") == "2,3,4,5,6,6", table.concat(stages, ","))
	-- stopped 150 s (the quest's clock runs on, the count doesn't): never past EXTREME 3
	for _ = 1, 1500 do
		move(F, F.carPart.Position, 0.1)
	end
	check("finale: stopped 150 s at 590 counted (the quest's clock past 740 s) -> still EXTREME 3 (6), still on the run",
		F.attrs.MissionStage == 6 and F.attrs.MissionId == "getaway", F.attrs.MissionStage)
	runF(15)
	local fin2 = lastEvent(F, "complete")
	check("finale: ten minutes counted -> GETAWAY complete, +5000, ending = boss_done, crates Pro 5 in the event", fin2 and fin2.data.id == "getaway"
		and fin2.data.ending == "boss_done" and fin2.data.crates and fin2.data.crates.Pro == 5 and profiles[F].cash - cash0 == 5000, profiles[F].cash - cash0)
	check("finale: 5 Pro crates into the inventory", ((profiles[F].crates and profiles[F].crates.Pro) or 0) - crates0 == 5,
		(profiles[F].crates and profiles[F].crates.Pro) or 0)
	local endF = nil
	for _, e in chaseLog do
		if e.p == F and e.what == "end" then
			endF = e
		end
	end
	local compIdx = 0
	for i, e in F.events do
		if e.name == "Mission" and e.kind == "complete" then
			compIdx = i
		end
	end
	check("finale: the getaway's chase ended (by us, no fine) before MISSION COMPLETE", endF ~= nil and endF.why == "mission" and endF.ev < compIdx
		and F.heat == 0 and F.attrs.MissionChase == nil, endF and endF.why)
	move(F, spot("boss") + Vector3.new(0, 0, 6), 0.1)
	r = talk(F, "boss")
	check("finale: talking to THE BOSS right after -> boss_done, no new offer (24 h)", r.convo == "boss_done" and r.next == nil and r.offer == nil, r.convo)
	advance(Rules.Done.Window + 1)
	r = talk(F, "boss")
	check("finale: later that day -> boss_done + the time left of the 24 h", r.convo == "boss_done" and r.offer == nil and (r.wait or 0) > 86000, r.wait)
	local stF = lastEvent(F, "state")
	check("finale: state ready = the 24 h cooldown (not the 10 min of the others)", stF and (stF.data.ready.getaway or 0) > 86000, stF and stF.data.ready.getaway)
	check("finale: Rules.cooldownLeft by mission: GETAWAY 24 h, CRUSHER 600 s", Rules.cooldownLeft(1000, 1000, "getaway") == 86400
		and Rules.cooldownLeft(1000, 1000, "yard") == Rules.Repeat.cooldown and Rules.cooldownLeft(1000, 1000) == Rules.Repeat.cooldown)
	advance(86400)
	r = talk(F, "boss")
	check("finale: 24 h after -> THE BOSS offers it again at 25 % (1250)", r.offer == "getaway" and r.reward == 1250 and r.first == false, r.reward)
	accept(F, "getaway")
	cash0 = profiles[F].cash
	crates0 = (profiles[F].crates and profiles[F].crates.Pro) or 0
	runF(1)
	runF(601)
	local rep = lastEvent(F, "complete")
	check("finale: a repeat clear pays 1250 and 5 more Pro crates", rep and rep.data.id == "getaway" and rep.data.first == false and profiles[F].cash - cash0 == 1250
		and ((profiles[F].crates and profiles[F].crates.Pro) or 0) - crates0 == 5, profiles[F].cash - cash0)
	-- a fresh one, caught
	local G = newPlayer("G", { "meetboss" })
	take(G, "getaway")
	move(G, spot("boss") + Vector3.new(0, 0, 6), 0.7)
	check("finale: G on the getaway, chased", G.attrs.MissionId == "getaway" and G.heat == 1)
	G.arresting = true
	G:SetAttribute("Arrest", 0.4)
	move(G, spot("boss") + Vector3.new(0, 0, 6), 0.1)
	check("finale: caught on the getaway -> MISSION FAILED (caught), the arrest goes on (no fine), no crates", G.attrs.MissionId == nil and lastEvent(G, "fail")
		and lastEvent(G, "fail").data.reason == "caught" and G.heat == 1 and G.chaseD and G.chaseD.Fine == 0 and (profiles[G].crates == nil or (profiles[G].crates.Pro or 0) == 0),
		lastEvent(G, "fail") and lastEvent(G, "fail").data.reason)
	G.arresting = nil
	G:SetAttribute("Arrest", nil)

	-- 16 the chain itself ---------------------------------------------------------------------------------------------
	local chainOk, chainWhy = #Config.Order == 14, "count"
	for i, id in Config.Order do
		local m = Config.Missions[id]
		local want = Config.Order[i - 1]
		if not m or m.after ~= want or type(m.icon) ~= "string" or string.sub(m.icon, 1, 2) ~= "m_" or m.reward > 20000 then
			chainOk, chainWhy = false, id
		end
	end
	local nMissions = 0
	for _ in Config.Missions do
		nMissions += 1
	end
	check("chain: 14 missions (ROADBLOCKS and HARBOUR HOPS gone), each after the one before, m_ icons, rewards <= 20k", chainOk and nMissions == 14
		and Config.Missions.delivery == nil and Config.Missions.harbour == nil, chainWhy)
	local givers = {}
	for _, m in Config.Missions do
		givers[m.giver] = true
		if m.target then
			givers[m.target] = true
		end
	end
	check("chain: THEO, MARV, IRIS in no quest, still people with hello lines", not givers.theo and not givers.marv and not givers.iris
		and Config.People.theo and Config.People.marv and Config.People.iris and Config.Convos.theo_hello and Config.Convos.marv_hello and Config.Convos.iris_hello)
	local total = 0
	for _, m in Config.Missions do
		total += m.reward
	end
	check("chain: first clears total 25,700", total == 25700, total)
	check("lines: THE BOSS's ending names the 24 hours", string.find(table.concat((function()
		local t = {}
		for _, l in Config.Convos.boss_done do
			table.insert(t, l.text)
		end
		return t
	end)(), " "), "24 hours", 1, true) ~= nil)
	-- nothing out of story order: with every mission before the one before done, it's locked; with that one done, it opens
	local orderOk, orderWhy = true, nil
	for i, id in Config.Order do
		local done = {}
		for j = 1, i - 2 do
			done[Config.Order[j]] = 1
		end
		local okLocked = i == 1 or not Rules.canStart(id, done, {}, T.unix)
		if i > 1 then
			done[Config.Order[i - 1]] = 1
		end
		local okOpen = Rules.canStart(id, done, {}, T.unix)
		for j = i + 1, #Config.Order do
			if Rules.canStart(Config.Order[j], done, {}, T.unix) and j > i then
				okOpen = false -- (a later one open too early)
			end
		end
		if not okLocked or not okOpen then
			orderOk, orderWhy = false, id
		end
	end
	check("chain: each step opens only once the one before is done, and no later step with it", orderOk, orderWhy)
	local convoOk, convoWhy = true, nil
	for id, m in Config.Missions do
		for _, key in m.convo do
			if not Config.Convos[key] then
				convoOk, convoWhy = false, id .. ":" .. key
			end
		end
	end
	for npc in Config.People do
		if not Config.Convos[Config.Hello[npc] or ""] then
			convoOk, convoWhy = false, "hello " .. npc
		end
	end
	local tesla = false
	for _, lines2 in Config.Convos do
		for _, l in lines2 do
			if string.find(string.lower(l.text), "tesla", 1, true) then
				tesla = true
			end
		end
	end
	check("lines: every convo key exists, a Hello per person, no 'Tesla'", convoOk and not tesla, convoWhy)

	-- 17 map markers (the REAL MissionController's personIcon on a fake client) ------------------------------------------
	local ViewCullTok = child(SharedF, fakeInst("ViewCull", "ModuleScript"))
	loaded[ViewCullTok] = { frame = function() return nil end, visible = function() return true end }
	local noFolder = { FindFirstChild = function() return nil end }
	local okMc, MC = pcall(load, "StarterPlayer/StarterPlayerScripts/Controllers/MissionController", { Parent = { Parent = noFolder }, Name = "MissionController" }, {
		game = { GetService = function(_, n)
			if n == "Players" then
				return { LocalPlayer = { GetAttribute = function() return nil end } }
			elseif n == "ReplicatedStorage" then
				return RS
			end
			return game:GetService(n)
		end },
	})
	check("markers: MissionController loads on a fake client", okMc and type(MC) == "table" and MC.personIcon ~= nil, if okMc then nil else MC)
	if okMc and type(MC) == "table" and MC.personIcon then
		MC.debugMessage("state", { done = {}, ready = {} })
		local fresh = { MC.personIcon("rosa"), MC.personIcon("sal"), MC.personIcon("boss"), MC.personIcon("iris") }
		check("markers: fresh player: ROSA offer, SAL (locked) plain talk, BOSS plain, IRIS plain", fresh[1] == "talkOffer" and fresh[2] == "talk" and fresh[3] == "talk" and fresh[4] == "talk",
			table.concat(fresh, ","))
		MC.debugMessage("state", { done = { firstflight = 1 }, ready = {} })
		check("markers: after FIRST FLIGHT: ROSA done, SAL offer", MC.personIcon("rosa") == "talkDone" and MC.personIcon("sal") == "talkOffer")
		MC.debugMessage("state", { done = { testdrive = 1 }, ready = {} })
		check("markers: MARGO after the test drive still offers (THE BOSS meeting)", MC.personIcon("margo") == "talkOffer")
		MC.debugMessage("state", { done = { meetboss = 1 }, ready = {} })
		check("markers: THE BOSS after the meeting offers GETAWAY", MC.personIcon("boss") == "talkOffer")
		-- THE BOSS shows (and has a marker, a prompt) only from his meeting on (user: "the boss should only spawn at the very
		-- end of task")
		MC.debugMessage("state", { done = {}, ready = {} })
		check("people: a fresh player -> THE BOSS not here; ROSA, SKYE, IRIS here", not MC.personShown("boss") and MC.personShown("rosa")
			and MC.personShown("skye") and MC.personShown("iris"))
		MC.debugMessage("state", { done = { testdrive = 1 }, ready = {} })
		check("people: the meeting on offer, not taken -> not here yet", not MC.personShown("boss"))
		pcall(MC.debugMessage, "start", { id = "meetboss", kind = "talk", target = "boss", goal = 1 })
		check("people: the meeting under way -> THE BOSS is here", MC.personShown("boss"))
		pcall(MC.debugMessage, "quit", { id = "meetboss" })
		check("people: the meeting quit -> gone again", not MC.personShown("boss"))
		MC.debugMessage("state", { done = { meetboss = 1 }, ready = {} })
		check("people: after the meeting -> here for good (GETAWAY and its repeats)", MC.personShown("boss"))
	end

	-- 18 auto-ping (the REAL MissionController + the REAL MapMarkers on a fake client) --------------------------------
	-- user, play test 2026-11-06: "after i finished the 1st task where do i go", then "Yes, auto-ping them"
	do
		local UIF = fakeInst("UI", "Folder")
		local MMTok = child(UIF, fakeInst("MapMarkers", "ModuleScript"))
		local okMm, MM = pcall(load, "StarterPlayer/StarterPlayerScripts/UI/MapMarkers", MMTok)
		check("auto-ping: MapMarkers loads, has the 'set by the game' flag", okMm and type(MM) == "table" and MM.waypointBy ~= nil, if okMm then nil else MM)
		if okMm and type(MM) == "table" then
			loaded[MMTok] = MM
			local root = { Position = Vector3.new(0, 3, -9999), IsA = function(_, c) return c == "BasePart" end }
			local hum = { SeatPart = nil, IsA = function(_, c) return c == "Humanoid" end }
			local char = {}
			function char:FindFirstChildOfClass(c) return if c == "Humanoid" then hum else nil end
			function char:FindFirstChild(n) return if n == "HumanoidRootPart" then root else nil end
			local lp = { Character = char, GetAttribute = function() return nil end }
			local scriptRoot = { FindFirstChild = function(_, n) return if n == "UI" then UIF else nil end }
			local okC, C2 = pcall(load, "StarterPlayer/StarterPlayerScripts/Controllers/MissionController", { Parent = { Parent = scriptRoot }, Name = "MissionController" }, {
				game = { GetService = function(_, n)
					if n == "Players" then
						return { LocalPlayer = lp }
					elseif n == "ReplicatedStorage" then
						return RS
					end
					return game:GetService(n)
				end },
			})
			check("auto-ping: MissionController loads with MapMarkers", okC and type(C2) == "table" and C2.autoPingCheck ~= nil, if okC then nil else C2)
			if okC and type(C2) == "table" and C2.autoPingCheck then
				local function spotOf(npc) return Spots[Config.People[npc].spot].cf.Position end
				local function wp()
					local p, exact = MM.waypoint()
					return p, exact, MM.waypointBy()
				end
				local function near(p, npc) return p ~= nil and (p - spotOf(npc)).Magnitude < 0.6 end
				local far = Vector3.new(0, 3, -9999)

				-- a: fresh player finishes FIRST FLIGHT far from everyone, no ping: the ping goes to SAL
				root.Position = far
				C2.debugMessage("state", { done = {}, ready = {} })
				C2.debugMessage("complete", { id = "firstflight", reward = 1000, first = true })
				local p, exact, by = wp()
				check("auto-ping: FIRST FLIGHT done, no ping: the ping goes to SAL (exact, set by the game)", near(p, "sal") and exact == true and by == "mission"
					and C2.autoPingState().npc == "sal", tostring(p) .. " " .. tostring(by))
				-- the server's state follows: still there
				C2.debugMessage("state", { done = { firstflight = 1 }, ready = {} })
				C2.autoPingCheck()
				check("auto-ping: kept after the server's state while SAL's mission is on offer", near(MM.waypoint(), "sal"))

				-- b: arriving by SAL clears it (this module; MapPing's arrival does too)
				root.Position = spotOf("sal") + Vector3.new(20, 0, 10)
				C2.autoPingCheck()
				check("auto-ping: reaching SAL clears it", MM.waypoint() == nil and C2.autoPingState().npc == nil)

				-- c: MapPing cleared it on arrival first: the controller lets go too
				root.Position = far
				C2.debugMessage("complete", { id = "firstflight", reward = 250, first = false }) -- a repeat, TIP-OFF still open: ping SAL
				check("auto-ping: a repeat with the next mission still open pings its giver", near(MM.waypoint(), "sal"))
				MM.setWaypoint(nil) -- (MapPing's arrival)
				C2.autoPingCheck()
				check("auto-ping: MapPing's arrival clear: the controller forgets it", C2.autoPingState().npc == nil and MM.waypoint() == nil)

				-- d: the player's own ping is never replaced
				local mine = Vector3.new(123, 0, 456)
				MM.setWaypoint(mine, false)
				C2.debugMessage("state", { done = { firstflight = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "groceries", reward = 800, first = true })
				p, exact, by = wp()
				check("auto-ping: the player's own ping stays (TIP-OFF done)", p ~= nil and (p - mine).Magnitude < 0.6 and by == nil and C2.autoPingState().npc == nil)
				MM.setWaypoint(nil)

				-- e: an auto-ping of ours is replaced by the next one
				C2.debugMessage("state", { done = { firstflight = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "groceries", reward = 800, first = true })
				check("auto-ping: TIP-OFF done: VIX (THE ENGINEER next since the pier quests moved)", near(MM.waypoint(), "vix"))
				C2.debugMessage("state", { done = { firstflight = 1, groceries = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "skyline", reward = 2500, first = true })
				check("auto-ping: SKYLINE done before reaching VIX: our ping moves on to SKYE (THE GALA next: the dock quests are gone)",
					near(MM.waypoint(), "skye") and MM.waypointBy() == "mission")

				-- f: the player puts their own ping down over ours: ours is forgotten, theirs stays
				MM.setWaypoint(mine, false)
				C2.autoPingCheck()
				p, exact, by = wp()
				check("auto-ping: the player's ping over ours: theirs stays, ours forgotten", p ~= nil and (p - mine).Magnitude < 0.6 and by == nil and C2.autoPingState().npc == nil)
				MM.setWaypoint(nil)

				-- g: the giver's mission done meanwhile (another way): the stale ping goes
				C2.debugMessage("state", { done = { firstflight = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "groceries", reward = 800, first = true })
				C2.debugMessage("state", { done = { firstflight = 1, groceries = 1, meetnova = 1 }, ready = {} })
				C2.autoPingCheck()
				check("auto-ping: VIX's mission no longer on offer: the ping goes", MM.waypoint() == nil and C2.autoPingState().npc == nil)

				-- h: talking to them (their mission starts) clears it
				C2.debugMessage("state", { done = {}, ready = {} })
				C2.debugMessage("complete", { id = "firstflight", reward = 1000, first = true })
				-- (the start's world visuals need a real workspace and error here, after the ping is cleared: pcall)
				pcall(C2.debugMessage, "start", { id = "groceries", kind = "talk", target = "rosa", goal = 1 })
				local qp, qx, qb = wp()
				check("auto-ping: SAL's mission starts: the next-giver ping goes, the quest's ping (ROSA) takes its place", C2.autoPingState().npc == nil
					and near(qp, "rosa") and qx == true and qb == "quest", tostring(qb))
				pcall(C2.debugMessage, "quit", { id = "groceries" })
				check("quest ping: quit -> cleared", MM.waypoint() == nil)

				-- i: a repeat when the next mission is already done: nothing
				C2.debugMessage("state", { done = { firstflight = 2, groceries = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "firstflight", reward = 250, first = false })
				check("auto-ping: a repeat with nothing new on offer: no ping", MM.waypoint() == nil)

				-- j: THE ENGINEER ends at NOVA, who gives CLOUD RINGS: already there, no ping
				root.Position = spotOf("nova") + Vector3.new(6, 0, 0)
				C2.debugMessage("state", { done = { yard = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "meetnova", reward = 600, first = true })
				check("auto-ping: next giver right here (NOVA): no ping", MM.waypoint() == nil)
				root.Position = far

				-- j2 (one conversation, 2026-11-06): an arrive's "complete" names the person talked to (`here`); when the next
				-- giver is them, no ping, wherever the body reads (their offer is in that talk)
				root.Position = far
				C2.debugMessage("state", { done = { yard = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "meetnova", reward = 600, first = true, here = "nova" })
				check("auto-ping: complete here = NOVA (the next giver): no ping", MM.waypoint() == nil and C2.autoPingState().npc == nil)
				C2.debugMessage("state", { done = { overlook = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "vip", reward = 800, first = true, here = "kenji" })
				check("auto-ping: complete here = KENJI (KEY RUN is his): no ping", MM.waypoint() == nil)
				C2.debugMessage("state", { done = { highsociety = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "yard", reward = 1500, first = true })
				check("auto-ping: CRUSHER done away from RAY (no here): the ping goes to RAY (LOSE THEM)", near(MM.waypoint(), "ray"))
				MM.setWaypoint(nil)
				C2.autoPingCheck()
				C2.debugMessage("state", { done = { testdrive = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "meetboss", reward = 1500, first = true, here = "sal" })
				check("auto-ping: here = someone else -> the next giver is still pinged (THE BOSS)", near(MM.waypoint(), "boss"))
				MM.setWaypoint(nil)
				C2.autoPingCheck()

				-- k: the chain's end: TEST DRIVE -> MARGO (THE BOSS meeting), THE BOSS meeting ends at THE BOSS, GETAWAY -> nothing
				C2.debugMessage("state", { done = { vip = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "testdrive", reward = 1800, first = true })
				check("auto-ping: TEST DRIVE done: MARGO (she sends you to THE BOSS)", near(MM.waypoint(), "margo"))
				MM.setWaypoint(nil)
				C2.autoPingCheck()
				C2.debugMessage("state", { done = { meetboss = 1 }, ready = {} })
				C2.debugMessage("complete", { id = "getaway", reward = 4000, first = true, ending = "boss_done" })
				check("auto-ping: GETAWAY (the last mission): no ping", MM.waypoint() == nil and C2.autoPingState().npc == nil)
				-- the next giver's spot missing (the 'missing spot' test above removed DEX's): no ping, no error
				MM.setWaypoint(nil)
				C2.autoPingCheck()
				C2.debugMessage("state", { done = { yard = 1 }, ready = {} })
				local okMiss = pcall(C2.debugMessage, "complete", { id = "overlook", reward = 1200, first = true })
				check("auto-ping: next giver's spot missing (DEX): no ping, no error", okMiss and MM.waypoint() == nil)
				PLACES.Spots.spot_alley = { cf = CFrame.new(5000, 3, 0), district = "Test" } -- (back, for the chain below)
				-- every story step (but the last) points at the next giver, far from them
				local chainOk, chainWhy = true, nil
				for i, id in Config.Order do
					local nextId = Config.Order[i + 1]
					MM.setWaypoint(nil)
					C2.autoPingCheck()
					local done = {}
					for j = 1, i - 1 do
						done[Config.Order[j]] = 1
					end
					C2.debugMessage("state", { done = done, ready = {} })
					C2.debugMessage("complete", { id = id, reward = 1, first = true })
					local want = nextId and Config.Missions[nextId].giver
					local got = MM.waypoint()
					if want and not near(got, want) then
						chainOk, chainWhy = false, id .. " -> " .. tostring(want)
					elseif not want and got ~= nil then
						chainOk, chainWhy = false, id .. " pinged after the end"
					end
				end
				check("auto-ping: each of the 15 story steps pings the next giver, GETAWAY none", chainOk, chainWhy)
				MM.setWaypoint(nil)

				-- quest ping (user, 2026-11-06: "for first quest add a ping to the first diamond you need to collect", "ALso
				-- ping where the player needs to go for all of these quests and then obviously remove the pin if the quest
				-- timer runs out")
				local function at0(v, w) return v ~= nil and w ~= nil and (v - w).Magnitude < 0.01 end
				local ffPts = PLACES.Courses.course_firstflight.points
				MM.setWaypoint(nil)
				C2.autoPingCheck()
				C2.debugMessage("state", { done = {}, ready = {} })
				MM.setWaypoint(mine, false) -- (a ping of the player's own is down when the quest starts)
				pcall(C2.debugMessage, "start", { id = "firstflight", kind = "tokens", points = ffPts, goal = #ffPts })
				local q1, qx1, qb1 = wp()
				check("quest ping: FIRST FLIGHT starts -> the first diamond, exact, by quest (over the player's own)", at0(q1, ffPts[1]) and qx1 == true and qb1 == "quest", tostring(qb1))
				-- (2026-11-06, the user: "make it so the ping only goes to the first one then after thats collected keep it
				-- gone": a course of several pings only its first; once any is collected, nothing more for that quest)
				check("arrow: the edge arrow gives way while the quest's ping is up (MapPing's arrow guides)", C2.arrowFor(Vector3.new(1, 2, 3)) == nil)
				pcall(C2.debugMessage, "got", { id = "firstflight", index = 1, got = 1, goal = 8 })
				check("quest ping (first only): diamond 1 taken -> the ping is gone, not on to diamond 2", MM.waypoint() == nil and C2.questPingState().key == nil)
				C2.questPingCheck()
				pcall(C2.debugMessage, "got", { id = "firstflight", index = 3, got = 2, goal = 8 })
				check("quest ping (first only): more taken -> still none", MM.waypoint() == nil)
				pcall(C2.debugMessage, "fall", { phase = "out" })
				pcall(C2.debugMessage, "fall", { phase = "in" })
				C2.questPingCheck()
				check("quest ping (first only): a fall respawn -> still none", MM.waypoint() == nil)
				MM.setWaypoint(mine, false)
				pcall(C2.debugMessage, "got", { id = "firstflight", index = 2, got = 3, goal = 8 })
				C2.questPingCheck()
				check("quest ping: the player's own ping stays through the rest of the course", at0(MM.waypoint(), mine) and MM.waypointBy() == nil)
				check("arrow: the edge arrow shows with the player's own ping", at0(C2.arrowFor(Vector3.new(1, 2, 3)), Vector3.new(1, 2, 3)))
				MM.setWaypoint(nil)
				-- any token, not only the pinged one: diamond 5 first
				pcall(C2.debugMessage, "start", { id = "firstflight", kind = "tokens", points = ffPts, goal = #ffPts })
				check("quest ping (first only): a new run -> the first diamond again", at0(MM.waypoint(), ffPts[1]))
				pcall(C2.debugMessage, "got", { id = "firstflight", index = 5, got = 1, goal = 8 })
				check("quest ping (first only): diamond 5 taken before diamond 1 -> gone", MM.waypoint() == nil)
				pcall(C2.debugMessage, "start", { id = "firstflight", kind = "tokens", points = ffPts, goal = #ffPts })
				pcall(C2.debugMessage, "fail", { id = "firstflight", reason = "time" })
				check("quest ping: TIME'S UP -> cleared", MM.waypoint() == nil and C2.questPingState().key == nil)
				-- the player's own ping is never cleared by a fail
				pcall(C2.debugMessage, "start", { id = "firstflight", kind = "tokens", points = ffPts, goal = #ffPts })
				MM.setWaypoint(mine, false)
				pcall(C2.debugMessage, "fail", { id = "firstflight", reason = "time" })
				check("quest ping: TIME'S UP with the player's own ping down -> theirs stays", at0(MM.waypoint(), mine))
				MM.setWaypoint(nil)
				-- rings
				local rp = PLACES.Courses.course_cloudring.points
				pcall(C2.debugMessage, "start", { id = "cloudring", kind = "rings", points = rp, goal = #rp, ring = 1 })
				check("quest ping: CLOUD RINGS -> ring 1", at0(MM.waypoint(), rp[1]))
				pcall(C2.debugMessage, "ring", { id = "cloudring", index = 1, got = 1, goal = 10 })
				check("quest ping (first only): ring 1 passed -> gone, not on to ring 2", MM.waypoint() == nil)
				pcall(C2.debugMessage, "ring", { id = "cloudring", index = 2, got = 2, goal = 10 })
				check("quest ping (first only): ring 2 passed -> still none", MM.waypoint() == nil)
				pcall(C2.debugMessage, "quit", { id = "cloudring" })
				check("quest ping: quit -> cleared", MM.waypoint() == nil)
				-- a course's approach (Places; SKYLINE, main v9: ON tower I, the top of its east wall; user, 2026-11-06: "make the
				-- ping for the climbing building be on that building you have to climb first then ping the first platform"): the
				-- approach first; once the run is armed (FlyFloor) or the body is up at it (Rules.Client.ApproachFlat / ApproachUp:
				-- the frame step's approachCheck, and the 0.5 s loop's), the first token; once any token is collected, nothing
				local sk = PLACES.Courses.course_skyline
				local skAt = Vector3.new(3000, 90, 2900) -- (a stand-in tower top, 100 short of the fake course's start)
				local floorY: number? = nil
				local oldGet = lp.GetAttribute
				lp.GetAttribute = function(_, n) return if n == "FlyFloor" then floorY else nil end
				local street = Vector3.new(3000, 3, 2600)
				local function skStart(withAt: boolean)
					pcall(C2.debugMessage, "start", { id = "skyline", kind = "tokens", points = sk.points, goal = #sk.points, pingAt = if withAt then skAt else nil })
				end
				root.Position = street
				skStart(true)
				check("quest ping (approach): SKYLINE starts -> on the tower (the approach), not token 1", at0(MM.waypoint(), skAt) and MM.waypointBy() == "quest")
				C2.questPingCheck()
				check("quest ping (approach): on the street, not armed -> stays on the tower", at0(MM.waypoint(), skAt))
				root.Position = skAt + Vector3.new(4, -86, 0)
				C2.approachCheck(nil)
				C2.questPingCheck()
				check("quest ping (approach): at the foot of the wall (86 under the top) -> still on the tower", at0(MM.waypoint(), skAt))
				root.Position = skAt + Vector3.new(4, -(Rules.Client.ApproachUp + 1), 0)
				check("quest ping (approach): partway up, just under the box -> no move on", C2.approachCheck(nil) == false and at0(MM.waypoint(), skAt))
				root.Position = skAt + Vector3.new(4, -20, 0)
				check("quest ping (approach): up at the top of the wall -> the first token (the first platform), at once", C2.approachCheck(nil) == true
					and at0(MM.waypoint(), sk.points[1]) and MM.waypointBy() == "quest")
				C2.questPingCheck()
				check("quest ping (approach): ... and it stays there", at0(MM.waypoint(), sk.points[1]))
				root.Position = street
				C2.questPingCheck()
				check("quest ping (approach): back down on the street -> still the first token, not the tower again", at0(MM.waypoint(), sk.points[1]))
				pcall(C2.debugMessage, "got", { id = "skyline", index = 1, got = 1, goal = #sk.points })
				check("quest ping (approach): the first token taken -> gone", MM.waypoint() == nil)
				C2.questPingCheck()
				check("quest ping (approach): more checks -> still none", MM.waypoint() == nil)
				pcall(C2.debugMessage, "quit", { id = "skyline" })
				-- the run armed first (FlyFloor: on the roof, anywhere on it)
				skStart(true)
				floorY = 144.3
				C2.questPingCheck()
				check("quest ping (approach): the run armed (FlyFloor set: the roof) -> the first token", at0(MM.waypoint(), sk.points[1]))
				floorY = nil
				C2.questPingCheck()
				check("quest ping (approach): FlyFloor gone again (out of the run's area) -> still the first token", at0(MM.waypoint(), sk.points[1]))
				pcall(C2.debugMessage, "quit", { id = "skyline" })
				-- a token collected before the tower's top (FLY): gone
				skStart(true)
				pcall(C2.debugMessage, "got", { id = "skyline", index = 2, got = 1, goal = #sk.points })
				check("quest ping (approach): a token collected before the tower's top -> gone", MM.waypoint() == nil)
				pcall(C2.debugMessage, "quit", { id = "skyline" })
				-- MapPing's arrival at the top clears the approach; the body there -> the first token
				skStart(true)
				MM.setWaypoint(nil)
				root.Position = skAt + Vector3.new(-10, 2, 6)
				C2.questPingCheck()
				check("quest ping (approach): MapPing's arrival at the top, the body there -> the first token", at0(MM.waypoint(), sk.points[1]))
				pcall(C2.debugMessage, "quit", { id = "skyline" })
				-- MapPing's own arrival box (its file) lies inside this one: wherever MapPing clears the approach, this moves on
				local mpSrc = srcOf("StarterPlayer/StarterPlayerScripts/UI/MapPing")
				local arr = tonumber(string.match(mpSrc, "local ARRIVE = (%d+)"))
				local arrUp = tonumber(string.match(mpSrc, "local ARRIVE_UP = (%d+)"))
				check("quest ping (approach): the box (" .. Rules.Client.ApproachFlat .. " / " .. Rules.Client.ApproachUp .. ") covers MapPing's arrival ("
					.. tostring(arr) .. " / " .. tostring(arrUp) .. ")", arr ~= nil and arrUp ~= nil and Rules.Client.ApproachFlat >= arr and Rules.Client.ApproachUp >= arrUp)
				-- the player's own ping on the way: theirs stays until the next objective, then the first token over it
				root.Position = street
				skStart(true)
				MM.setWaypoint(mine, false)
				C2.questPingCheck()
				check("quest ping (approach): the player's own ping on the way -> theirs stays", at0(MM.waypoint(), mine) and MM.waypointBy() == nil)
				root.Position = skAt + Vector3.new(0, -5, 0)
				C2.approachCheck(nil)
				check("quest ping (approach): ... up at the tower -> the first token over it (a new objective)", at0(MM.waypoint(), sk.points[1]) and MM.waypointBy() == "quest")
				pcall(C2.debugMessage, "quit", { id = "skyline" })
				check("quest ping (approach): quit -> cleared", MM.waypoint() == nil)
				skStart(false)
				check("quest ping (approach): no approach in Places -> the first token at once", at0(MM.waypoint(), sk.points[1]))
				pcall(C2.debugMessage, "quit", { id = "skyline" })
				root.Position = far
				lp.GetAttribute = oldGet
				-- talk, deliver to a person, caught
				pcall(C2.debugMessage, "start", { id = "highsociety", kind = "talk", target = "vale", goal = 1, chase = { kind = "deliver", from = 740 } })
				check("quest ping: THE GALA (a DELIVER) -> Ms. Vale's spot", at0(MM.waypoint(), spotOf("vale")))
				pcall(C2.debugMessage, "arrived", { id = "highsociety", target = "vale" })
				check("quest ping: 'arrived' (the chase over) keeps it on her", at0(MM.waypoint(), spotOf("vale")))
				pcall(C2.debugMessage, "fail", { id = "highsociety", reason = "caught" })
				check("quest ping: caught -> cleared", MM.waypoint() == nil)
				-- reach, deliver to a zone
				pcall(C2.debugMessage, "start", { id = "overlook", kind = "reach", target = "zone_overlook", goal = 1 })
				check("quest ping: LOOKOUT -> the zone's centre", at0(MM.waypoint(), PLACES.Zones.zone_overlook.cf.Position))
				pcall(C2.debugMessage, "quit", { id = "overlook" })
				pcall(C2.debugMessage, "start", { id = "getaway", kind = "escape", goal = 1, chase = { kind = "escape", need = 600 } })
				check("quest ping: GETAWAY (a 10-minute ESCAPE since 2026-11-06) -> no ping", MM.waypoint() == nil)
				pcall(C2.debugMessage, "quit", { id = "getaway" })
				-- escape: no place, no ping (the player's own stays)
				MM.setWaypoint(mine, false)
				pcall(C2.debugMessage, "start", { id = "losethem", kind = "escape", goal = 1, chase = { kind = "escape", need = 120 } })
				check("quest ping: LOSE THEM (an ESCAPE) puts no ping down; the player's own stays", at0(MM.waypoint(), mine) and MM.waypointBy() == nil)
				pcall(C2.debugMessage, "quit", { id = "losethem" })
				check("quest ping: ... and quitting it leaves theirs", at0(MM.waypoint(), mine))
				MM.setWaypoint(nil)
				-- complete: the quest's ping goes, then the next-giver jump
				C2.debugMessage("state", { done = {}, ready = {} })
				pcall(C2.debugMessage, "start", { id = "firstflight", kind = "tokens", points = ffPts, goal = #ffPts })
				C2.debugMessage("complete", { id = "firstflight", reward = 1000, first = true })
				local cp0, _, cb0 = wp()
				check("quest ping: MISSION COMPLETE -> the quest's ping goes, the next-giver jump to SAL", near(cp0, "sal") and cb0 == "mission", tostring(cb0))
				MM.setWaypoint(nil)
				C2.autoPingCheck()
			end
		end
	end

	-- 19 falls off a sky run + CLOUD RINGS full jets --------------------------------------------------------------------
	-- user, play test 2026-11-06: "for the platform after the scientist up is way too hard -> the rings too if you fall
	-- off it should teleport you back too"
	do
		local F = Rules.Fall
		local okReal, REAL = pcall(load, "ReplicatedStorage/Shared/Missions/Places", PlacesTok)
		check("falls: the real Places loads from disk", okReal and type(REAL) == "table", if okReal then nil else REAL)
		REAL = if okReal and type(REAL) == "table" then REAL else { Courses = {}, Spots = {}, Zones = {} }
		-- stubs: VehicleService (teleport like the real one: a blocked target falls back to a Home stall), ArrestService
		local VS = { calls = {}, refuse = 0, blocked = nil :: any, homes = 0 }
		function VS:getCar(p)
			return p.car
		end
		function VS.blockedAt(g, _car)
			return if VS.blocked then VS.blocked(g) else nil
		end
		function VS:spawnPoint()
			VS.homes += 1
			return CFrame.new(-81, 0.36, 520)
		end
		function VS:teleport(p, ground, allow)
			if VS.refuse > 0 then
				VS.refuse -= 1 -- (st.moving: the real one returns doing nothing)
				return
			end
			local target = ground
			if VS.blockedAt(ground, p.car) then
				target = self:spawnPoint()
			end
			p.car.attrs.TeleportSeq = (p.car.attrs.TeleportSeq or 0) + 1
			table.insert(VS.calls, { player = p, ground = target, allow = allow })
			at(p, target.Position + Vector3.new(0, 2.9, 0))
		end
		local AS = { isArresting = function(_, p) return p.arresting == true end }
		loaded[child(Services, fakeInst("VehicleService", "ModuleScript"))] = VS
		loaded[child(Services, fakeInst("ArrestService", "ModuleScript"))] = AS
		-- delays run when flushed; rays hit what rayFn says
		local oldDelay = fakeTask.delay
		local queue = {}
		fakeTask.delay = function(_, fn, ...)
			table.insert(queue, { fn = fn, args = table.pack(...) })
		end
		local function flush()
			local n = 0
			while #queue > 0 and n < 50 do
				n += 1
				local q = table.remove(queue, 1)
				q.fn(table.unpack(q.args, 1, q.args.n))
			end
		end
		local rayFn: any = nil
		WS.Raycast = function(_, origin, dir)
			local hy = rayFn and rayFn(origin)
			if hy and origin.Y - hy <= -dir.Y then
				return { Position = Vector3.new(origin.X, hy, origin.Z) }
			end
			return nil
		end
		local function rig(p)
			p.Parent = Players -- (in the game: a respawn after the player left does nothing)
			p.car.attrs = {}
			function p.car:GetAttribute(k)
				return self.attrs[k]
			end
			function p.Character:PivotTo(cf)
				p.root.Position = cf.Position
			end
			return p
		end
		local function seedTo(id)
			local out = {}
			for _, mid in Config.Order do
				if mid == id then
					break
				end
				table.insert(out, mid)
			end
			return out
		end
		local function falls(p)
			return count(p, "fall")
		end
		local function lastFall(p)
			return lastEvent(p, "fall")
		end
		local function pad(x, y, z, w, l, look)
			local pos = Vector3.new(x, y, z)
			return { cf = CFrame.lookAt(pos, pos + (look or Vector3.new(0, 0, -1))), size = Vector3.new(w, 0, l) }
		end
		local function on(p, pd)
			move(p, pd.cf.Position + Vector3.new(0, 2.5, 0), 0.1)
		end

		-- the ring line: the real one from disk (WORLD's), pads made up in its frame until WORLD's land ---------------
		local realRing = REAL.Courses and REAL.Courses.course_cloudring
		local ring = {
			kind = "rings", start = realRing and realRing.start or CFrame.new(1255, 150, 560),
			points = realRing and realRing.points or PLACES.Courses.course_cloudring.points,
			ringRadius = realRing and realRing.ringRadius or 14,
		}
		local rp = ring.points
		local n = #rp
		local mid = math.max(2, math.ceil(n / 2))
		local N = pad(ring.start.Position.X, ring.start.Position.Y, ring.start.Position.Z, 40, 40, ring.start.LookVector)
		local F1 = pad(rp[mid].X, rp[mid].Y - 30, rp[mid].Z, 30, 30)
		ring.pads = { N, F1 }
		local savedRing = PLACES.Courses.course_cloudring
		PLACES.Courses.course_cloudring = ring
		MS.reloadPlaces()
		local rr = Rules.ringRadius(ring)
		local function ringLine(cpTop, i)
			local lowObj = math.min(rp[i].Y, (rp[i - 1] or rp[i]).Y) - rr - F.Margin
			return math.min(cpTop, lowObj) - F.Drop, math.min(cpTop, lowObj)
		end

		local P = rig(newPlayer("Fall", seedTo("cloudring")))
		take(P, "cloudring")
		check("falls: cloudring started with 2 pads, no checkpoint yet (accepted away from the pads)", P.attrs.MissionId == "cloudring"
			and MS.debug(P).pads == 2 and MS.debug(P).cp == 0, MS.debug(P) and MS.debug(P).cp)
		check("jets: TutorialFly on from the start", P.attrs.TutorialFly == true)
		move(P, Vector3.new(rp[2].X, rp[2].Y - 200, rp[2].Z), 0.1)
		check("falls: no checkpoint yet -> nothing happens far below", falls(P) == 0)
		check("floor: FlyFloor nil before the run is armed", P.attrs.FlyFloor == nil)
		on(P, N)
		check("checkpoint: standing on N (the start pad) -> 1", MS.debug(P).cp == 1, MS.debug(P).cp)
		check("floor: on N -> FlyFloor = N's top", P.attrs.FlyFloor == N.cf.Position.Y, P.attrs.FlyFloor)
		local rings1 = {}
		for i = 1, mid - 1 do
			table.insert(rings1, rp[i])
		end
		driveThrough(P, rings1, 60)
		check("checkpoint: flying the rings to " .. (mid - 1) .. " -> still 1, no fall", MS.debug(P).cp == 1 and falls(P) == 0 and P.attrs.MissionGot == mid - 1,
			tostring(MS.debug(P).cp) .. " / " .. tostring(P.attrs.MissionGot))
		on(P, F1)
		check("checkpoint: standing on F1 -> 2", MS.debug(P).cp == 2, MS.debug(P).cp)
		check("floor: follows the checkpoint -> F1's top", P.attrs.FlyFloor == F1.cf.Position.Y, P.attrs.FlyFloor)
		on(P, N)
		check("checkpoint: back on N -> stays 2 (only forward)", MS.debug(P).cp == 2, MS.debug(P).cp)
		-- a fall: under the line by the next ring
		local line = ringLine(F1.cf.Position.Y, mid)
		local got0, ends0 = P.attrs.MissionGot, P.attrs.MissionEnds
		VS.calls = {}
		move(P, Vector3.new(rp[mid].X, line + 3, rp[mid].Z), 0.1)
		check("falls: 3 above the line -> no fall", falls(P) == 0, line)
		move(P, Vector3.new(rp[mid].X, line - 3, rp[mid].Z), 0.1)
		local fe = lastFall(P)
		check("falls: 3 under the line -> 'fall' out", falls(P) == 1 and fe and fe.data.phase == "out" and fe.data.checkpoint == 2, line)
		move(P, Vector3.new(rp[mid].X, line - 80, rp[mid].Z), 0.1)
		check("falls: during the fade nothing more (one 'fall' out)", falls(P) == 1)
		flush()
		local tc = VS.calls[1]
		check("falls: the car put on F1 (the checkpoint pad), facing on, covered allowed", #VS.calls == 1 and (tc.ground.Position - F1.cf.Position).Magnitude < 1e-3
			and tc.allow == true and tc.ground.LookVector:Dot(F1.cf.LookVector) > 0.99, tc and tostring(tc.ground.Position))
		check("falls: never sent home", VS.homes == 0)
		fe = lastFall(P)
		check("falls: then 'fall' in (placed)", fe.data.phase == "in" and fe.data.placed == true and falls(P) == 2)
		check("falls: rings got stay got, the clock unchanged", P.attrs.MissionGot == got0 and P.attrs.MissionEnds == ends0 and P.attrs.MissionId == "cloudring")
		-- cooldown
		move(P, Vector3.new(rp[mid].X, line - 30, rp[mid].Z), 0.1)
		check("falls: right after a respawn (cooldown " .. F.Cooldown .. " s) -> no new fall", falls(P) == 2)
		move(P, Vector3.new(rp[mid].X, line - 30, rp[mid].Z), F.Cooldown + 0.1)
		check("falls: after the cooldown -> falls again", falls(P) == 3)
		-- the pad's centre blocked: a spot a little in, never home
		VS.calls, VS.blocked = {}, function(g)
			return (g.Position - F1.cf.Position).Magnitude < 1
		end
		flush()
		tc = VS.calls[1]
		check("falls: centre blocked -> a spot a little in on the pad, not home", tc and VS.homes == 0 and (tc.ground.Position - F1.cf.Position).Magnitude > 1
			and Rules.onPad(F1, tc.ground.Position), tc and tostring(tc.ground.Position))
		-- the whole pad blocked: left where they are, faded back
		VS.calls, VS.blocked = {}, function()
			return true
		end
		move(P, Vector3.new(rp[mid].X, line - 30, rp[mid].Z), F.Cooldown + 0.1)
		flush()
		fe = lastFall(P)
		check("falls: every pad spot blocked -> no teleport at all, faded back (placed false), not home", #VS.calls == 0 and VS.homes == 0
			and fe.data.phase == "in" and fe.data.placed == false, #VS.calls)
		VS.blocked = nil
		-- teleport refused once (busy): tried again
		VS.calls, VS.refuse = {}, 1
		move(P, Vector3.new(rp[mid].X, line - 30, rp[mid].Z), F.Cooldown + 0.1)
		flush()
		fe = lastFall(P)
		check("falls: teleport refused once -> retried, placed", #VS.calls == 1 and fe.data.placed == true, #VS.calls)
		-- the ground rule: landing on something under the run (a roof, the terrain) above the line
		local _, low = ringLine(F1.cf.Position.Y, mid)
		VS.calls = {}
		local f0 = falls(P)
		advance(F.Cooldown + 0.1)
		rayFn = function(o)
			return o.Y - 3
		end
		move(P, Vector3.new(rp[mid].X, low - F.GroundDrop - 2, rp[mid].Z), 0.1)
		check("falls: on ground " .. (F.GroundDrop + 5) .. " under the run (above the line) -> fall", falls(P) == f0 + 1)
		flush()
		rayFn = nil
		-- cuffed / arrest / arresting: none; then it works again
		advance(F.Cooldown + 0.1)
		f0 = falls(P)
		for _, how in { "Cuffed", "Arrest", "arresting" } do
			if how == "arresting" then
				P.arresting = true
			else
				P.attrs[how] = if how == "Cuffed" then true else 0.5
			end
			move(P, Vector3.new(rp[mid].X, line - 30, rp[mid].Z), 0.1)
			P.arresting, P.attrs.Cuffed, P.attrs.Arrest = nil, nil, nil
		end
		check("falls: cuffed / Arrest set / being arrested -> no respawn", falls(P) == f0, falls(P) - f0)
		-- a passenger (sitting in another player's car): not theirs to move
		local Q = rig(newPlayer("Driver"))
		P.hum.SeatPart = Q.seat
		Q.carPart.Position = Vector3.new(rp[mid].X, line - 30, rp[mid].Z)
		advance(0.1)
		MS:tick()
		check("falls: a passenger -> no respawn (the driver's car)", falls(P) == f0)
		P.hum.SeatPart = P.seat
		-- far from the run: left be
		move(P, Vector3.new(rp[mid].X + 2000, line - 30, rp[mid].Z), 0.1)
		check("falls: 2000 studs off the run (leash " .. F.Leash .. ") -> left be", falls(P) == f0)
		check("floor: outside the run's area -> FlyFloor nil", P.attrs.FlyFloor == nil, P.attrs.FlyFloor)
		-- the dive: from F1 through every ring left (down to the lowest), no false fall
		on(P, F1)
		local rest = {}
		for i = mid, n do
			table.insert(rest, rp[i])
		end
		local fDive = falls(P)
		local lowest = math.huge
		for i = mid, n do
			lowest = math.min(lowest, rp[i].Y)
		end
		check("floor: back in the area -> FlyFloor = the checkpoint again", P.attrs.FlyFloor == F1.cf.Position.Y, P.attrs.FlyFloor)
		driveThrough(P, rest, 60)
		check("falls: the dive (rings " .. mid .. "-" .. n .. ", down to y " .. lowest .. ") -> no fall, complete", falls(P) == fDive
			and lastEvent(P, "complete") and lastEvent(P, "complete").data.id == "cloudring", falls(P) - fDive)
		check("jets: complete -> TutorialFly off", P.attrs.TutorialFly == nil)
		check("floor: complete -> FlyFloor nil", P.attrs.FlyFloor == nil)

		-- TutorialFly every way a CLOUD RINGS run ends -----------------------------------------------------------------
		local J = rig(newPlayer("Jets", seedTo("cloudring")))
		local function jetsOn()
			take(J, "cloudring")
			on(J, N)
			return J.attrs.MissionId == "cloudring" and J.attrs.TutorialFly == true and J.attrs.FlyFloor == N.cf.Position.Y
		end
		local okOn = jetsOn()
		J.attrs.TutorialFly = nil
		move(J, J.carPart.Position, 0.1)
		check("jets: cleared by something else mid-run -> back on next tick", okOn and J.attrs.TutorialFly == true)
		handlers.MissionQuit(J)
		check("jets + floor: quit -> both off", J.attrs.TutorialFly == nil and J.attrs.FlyFloor == nil)
		okOn = jetsOn()
		take(J, "firstflight")
		check("jets: replaced by another mission -> off", okOn and J.attrs.MissionId == "firstflight" and J.attrs.TutorialFly == nil and J.attrs.FlyFloor == nil, J.attrs.MissionId)
		handlers.MissionQuit(J)
		okOn = jetsOn()
		move(J, J.carPart.Position, Config.Missions.cloudring.time + 1)
		check("jets: time's up -> off", okOn and lastEvent(J, "fail").data.reason == "time" and J.attrs.TutorialFly == nil and J.attrs.FlyFloor == nil)
		okOn = jetsOn()
		J.hum.Died:Fire()
		check("jets: died -> off", okOn and lastEvent(J, "fail").data.reason == "died" and J.attrs.TutorialFly == nil and J.attrs.FlyFloor == nil)
		okOn = jetsOn()
		Players.PlayerRemoving:Fire(J)
		check("jets + floor: left the game -> both off", okOn and J.attrs.TutorialFly == nil and J.attrs.FlyFloor == nil)
		take(P, "skyline") -- (another mission: no jets)
		check("jets: other missions (SKYLINE) -> no TutorialFly", P.attrs.MissionId == "skyline" and P.attrs.TutorialFly == nil, P.attrs.MissionId)
		move(P, PLACES.Courses.course_skyline.points[1] + Vector3.new(0, 2.5, 0), 0.1)
		move(P, PLACES.Courses.course_skyline.points[1] - Vector3.new(0, 60, 0), 0.1)
		check("floor: a mission without pads (this SKYLINE) -> FlyFloor never set", P.attrs.FlyFloor == nil, P.attrs.FlyFloor)
		handlers.MissionQuit(P)

		-- the climb up to NOVA (meetnova), on foot ---------------------------------------------------------------------
		local plaza = pad(1200, 0.2, 560, 80, 80)
		local s1, s2, s3 = pad(1300, 18, 560, 20, 20), pad(1320, 36, 560, 20, 20), pad(1340, 54, 560, 20, 20)
		PLACES.Climbs = { climb_nova = { missions = { "meetnova" }, pads = { plaza, s1, s2, s3 } } }
		MS.reloadPlaces()
		local K = rig(newPlayer("Climb", seedTo("meetnova")))
		take(K, "meetnova")
		drive(K, false)
		check("climb: meetnova started with the climb's 4 pads", K.attrs.MissionId == "meetnova" and MS.debug(K).pads == 4, MS.debug(K) and MS.debug(K).pads)
		on(K, plaza)
		check("climb: on the plaza (the ground pad) -> no checkpoint", MS.debug(K).cp == 0)
		check("floor: on the climb's ground pad (not armed) -> FlyFloor nil", K.attrs.FlyFloor == nil)
		move(K, Vector3.new(1250, -40, 560), 0.1)
		check("climb: below the plaza with no checkpoint -> nothing", falls(K) == 0)
		on(K, s1)
		on(K, s2)
		check("climb: up two steps -> checkpoint 3 (step 2)", MS.debug(K).cp == 3, MS.debug(K).cp)
		check("floor: climb -> FlyFloor = step 2's top", K.attrs.FlyFloor == s2.cf.Position.Y, K.attrs.FlyFloor)
		rayFn = function(o)
			return if math.abs(o.X - s1.cf.Position.X) < 10 then s1.cf.Position.Y else nil
		end
		on(K, s1)
		check("climb: dropped back onto step 1 (18 under) -> its own pad, no fall, checkpoint stays", falls(K) == 0 and MS.debug(K).cp == 3, falls(K))
		rayFn = function(o)
			return o.Y - 3
		end
		move(K, Vector3.new(1310, s2.cf.Position.Y - 14, 590), 0.1)
		check("climb: on ground 17 under the checkpoint, off the pads -> fall", falls(K) == 1, falls(K))
		rayFn = nil
		flush()
		check("climb: on foot -> the character stands on step 2", (K.root.Position - s2.cf.Position).Y > 2 and (K.root.Position - s2.cf.Position).Y < 4
			and Vector3.new(K.root.Position.X - s2.cf.Position.X, 0, K.root.Position.Z - s2.cf.Position.Z).Magnitude < 0.01, tostring(K.root.Position))
		advance(F.Cooldown + 0.1)
		move(K, Vector3.new(1320, s2.cf.Position.Y - F.Drop - 1, 560), 0.1)
		check("climb: 21 under the checkpoint (mid-air) -> fall", falls(K) == 3, falls(K))
		flush()
		-- at a person's spot (a talk): never
		local nv = spot("nova")
		PLACES.Climbs.climb_nova.pads = { plaza, pad(nv.X, nv.Y + 40, nv.Z, 20, 20) }
		MS.reloadPlaces()
		handlers.MissionQuit(K)
		take(K, "meetnova")
		drive(K, false)
		on(K, PLACES.Climbs.climb_nova.pads[2])
		advance(F.Cooldown + 0.1)
		local fk = falls(K)
		move(K, nv + Vector3.new(0, 0, 3), 0.1)
		check("climb: at NOVA's spot (talking) -> no respawn", falls(K) == fk)
		local rr2 = talk(K, "nova")
		check("climb: talking to NOVA completes it", rr2.done == true and K.attrs.MissionId == nil)
		check("floor: climb completed -> FlyFloor nil", K.attrs.FlyFloor == nil)

		-- no pads -> no respawn ----------------------------------------------------------------------------------------
		PLACES.Climbs = nil
		ring.pads = nil
		MS.reloadPlaces()
		local Z = rig(newPlayer("NoPads", seedTo("cloudring")))
		take(Z, "cloudring")
		move(Z, Vector3.new(rp[2].X, -500, rp[2].Z), 0.1)
		advance(1)
		move(Z, Vector3.new(rp[2].X, -900, rp[2].Z), 0.1)
		check("no pads: no respawn, MS.debug pads 0, FlyFloor never set", falls(Z) == 0 and MS.debug(Z).pads == 0 and Z.attrs.FlyFloor == nil)
		handlers.MissionQuit(Z)

		-- the time: a calm run with two falls on the real ring line -----------------------------------------------------
		local L, longest = 0, 0
		local prevP = ring.start.Position
		for _, q in rp do
			local d = (q - prevP).Magnitude
			L += d
			longest = math.max(longest, d)
			prevP = q
		end
		local calm = 40 -- studs/s, threading rings calmly
		local twoFalls = 2 * (2 * longest / calm + F.FadeOut + F.Hold + F.FadeIn + 0.5)
		local need = L / calm + twoFalls
		check(string.format("time: CLOUD RINGS %d s >= a calm run %.0f s + two falls %.0f s (line %.0f studs, longest leg %.0f, at %d studs/s)",
			Config.Missions.cloudring.time, L / calm, twoFalls, L, longest, calm), Config.Missions.cloudring.time >= need, need)

		-- WORLD's real pads, when they have landed: the whole run on them never falls -------------------------------------
		local realPads = realRing and realRing.pads
		local realSky = REAL.Courses and REAL.Courses.course_skyline
		local realClimb = REAL.Climbs and REAL.Climbs.climb_nova
		check("real data: pads landed? cloudring " .. tostring(realPads ~= nil) .. ", skyline " .. tostring(realSky and realSky.pads ~= nil)
			.. ", climb_nova " .. tostring(realClimb ~= nil), true)
		if realPads or (realSky and realSky.pads) or realClimb then
			PLACES.Courses.course_cloudring = realRing
			local savedSky = PLACES.Courses.course_skyline
			if realSky then
				PLACES.Courses.course_skyline = realSky
			end
			PLACES.Climbs = REAL.Climbs
			MS.reloadPlaces()
			local function runReal(id, course)
				local R = rig(newPlayer("Real_" .. id, seedTo(id)))
				take(R, id)
				local pads = MS.places().Courses[course] and MS.places().Courses[course].pads
				if not pads then
					return
				end
				on(R, pads[1])
				local ok1 = MS.debug(R).cp == 1
				local pts = table.clone(MS.places().Courses[course].points)
				local fin = MS.places().Courses[course].finish
				if fin then
					table.insert(pts, fin.cf.Position)
				end
				driveThrough(R, pts, 60)
				check("real data: " .. id .. " on its " .. #pads .. " pads: cp 1 at the start, the whole line -> complete, no fall", ok1 and falls(R) == 0
					and lastEvent(R, "complete") and lastEvent(R, "complete").data.id == id, falls(R))
			end
			if realPads then
				runReal("cloudring", "course_cloudring")
				-- full jets: nobody lands on F1 / F2, so their `after` (rings passed before them) makes them the checkpoint
				local rpads = MS.places().Courses.course_cloudring.pads
				local iF1, iF2 = nil, nil
				for i, pd in rpads do
					if pd.after == 3 then
						iF1 = i
					elseif pd.after == 6 then
						iF2 = i
					end
				end
				check("real data: CLOUD RINGS pads carry after 3 (F1) and 6 (F2)", iF1 ~= nil and iF2 ~= nil, tostring(iF1) .. " " .. tostring(iF2))
				if iF1 and iF2 then
					local R = rig(newPlayer("Real_after", seedTo("cloudring")))
					take(R, "cloudring")
					local rpts = MS.places().Courses.course_cloudring.points
					on(R, rpads[1])
					local function through(i)
						local cf = Rules.ringFrame(rpts, i)
						driveThrough(R, { cf.Position - cf.LookVector * 15, cf.Position + cf.LookVector * 15 }, 60)
					end
					for i = 1, 3 do
						through(i)
					end
					check("after: 3 rings passed -> F1 already (its after 3 is at or under the rings passed)", MS.debug(R).cp == iF1, MS.debug(R).cp)
					through(4)
					check("after: 4 rings passed -> the checkpoint is F1", MS.debug(R).cp == iF1, MS.debug(R).cp)
					local n0 = #VS.calls
					move(R, Vector3.new(rpts[5].X, -600, rpts[5].Z), 0.1)
					flush()
					local c1 = VS.calls[#VS.calls]
					check("after: a fall after 4 rings respawns on F1", #VS.calls == n0 + 1 and c1
						and (Vector3.new(c1.ground.Position.X, 0, c1.ground.Position.Z) - Vector3.new(rpads[iF1].cf.Position.X, 0, rpads[iF1].cf.Position.Z)).Magnitude < rpads[iF1].size.X / 2 + 1,
						c1 and tostring(c1.ground.Position))
					advance(2)
					MS:tick()
					for i = 5, 7 do
						through(i)
					end
					check("after: 7 rings passed -> the checkpoint is F2", MS.debug(R).cp == iF2, MS.debug(R).cp)
					move(R, Vector3.new(rpts[8].X, -600, rpts[8].Z), 0.1)
					flush()
					local c2 = VS.calls[#VS.calls]
					check("after: a fall after 7 rings respawns on F2", #VS.calls == n0 + 2 and c2
						and (Vector3.new(c2.ground.Position.X, 0, c2.ground.Position.Z) - Vector3.new(rpads[iF2].cf.Position.X, 0, rpads[iF2].cf.Position.Z)).Magnitude < rpads[iF2].size.X / 2 + 1,
						c2 and tostring(c2.ground.Position))
					handlers.MissionQuit(R)
					-- not armed (no pad stood on): `after` alone never arms the run
					local U = rig(newPlayer("Real_unarmed", seedTo("cloudring")))
					take(U, "cloudring")
					check("after: accepted on the ground, nothing stood on -> not armed (N's after 0 doesn't count)", MS.debug(U).cp == 0)
					handlers.MissionQuit(U)
				end
			end
			if realSky and realSky.pads then
				runReal("skyline", "course_skyline")
			end
			if realClimb then
				local R = rig(newPlayer("Real_climb", seedTo("meetnova")))
				take(R, "meetnova")
				local cp = MS.places().Climbs.climb_nova.pads
				local okUp = true
				for i, pd in cp do
					on(R, pd)
					if i >= 2 and MS.debug(R).cp ~= i then
						okUp = false
					end
				end
				check("real data: climb_nova up its " .. #cp .. " pads -> the checkpoint follows, no fall", okUp and falls(R) == 0, MS.debug(R).cp)
			end
			PLACES.Courses.course_skyline = savedSky
		end

		-- any-order runs: FIRST FLIGHT, HARBOUR HOPS, CRUSHER (2026-11-06, the user: "Yes, ease them") -------------------
		-- the checkpoint = the LAST pad stood on; a `ground` pad never arms the run; the sea at the harbour is a fall at
		-- once. WORLD's pads when they have landed in Places, else stand-ins (pad tops 3 under the tokens they serve).
		do
			local function gpad(x, y, z, w, l)
				local p = pad(x, y, z, w, l)
				p.ground = true
				return p
			end
			local STAND = {
				course_firstflight = {
					gpad(-45, -0.6, 604, 40, 40), pad(-45, 7, 664, 30, 30), pad(-5, 14, 722, 30, 30), pad(-32, 21, 780, 30, 30),
					pad(8, 28, 838, 30, 30), pad(-30, 35, 894, 30, 30),
				},
				course_harbour = {
					gpad(2990, 0.7, 2420, 30, 30), pad(2945, 8, 2445, 24, 24), pad(2915, 14, 2495, 24, 24), pad(2905, 20, 2555, 24, 24),
					pad(2925, 26, 2615, 24, 24), pad(2975, 32, 2650, 24, 24), pad(3035, 28, 2630, 24, 24), pad(3060, 22, 2575, 24, 24),
					pad(3050, 16, 2515, 24, 24), pad(2990, 49.7, 2540, 20, 20),
				},
				course_yard = {
					gpad(-420, 0.36, -720, 40, 40), pad(-365, 23.2, -720, 40, 80), pad(-453, 46.5, -740, 10, 30), pad(-453, 46.5, -860, 10, 30),
					pad(-365, 23.2, -540, 40, 80), pad(-440, 22, -580, 16, 16), pad(-440, 22, -1000, 16, 16), pad(-365, 23.2, -990, 40, 80),
				},
			}
			-- the sea at the harbour, as measured in heist.rbxl's terrain at (2945, y, 2445): the 4-stud cell y -4..0 a
			-- quarter water (it lies over the surface you see, -5.4), -8 .. -20 all water, sand under it
			local SEA_TOP = -5.4
			local function inSea(p: Vector3): boolean
				return p.X > 2700 and p.X < 3300 and p.Z > 2300 and p.Z < 2800
			end
			local seaOn = false
			local oldTerrain = WS.Terrain
			local oldRay = WS.Raycast
			local voxelReads = 0
			WS.Terrain = {
				ReadVoxelChannels = function(_, region, _res, _chans)
					voxelReads += 1
					local c = region.CFrame.Position
					local occ = 0
					if seaOn and inSea(c) then
						if c.Y > 0 then
							occ = 0
						elseif c.Y > -4 then
							occ = 0.25
						elseif c.Y > -20 then
							occ = 1
						end
					end
					return { LiquidOccupancy = { { { occ } } } }
				end,
			}
			local groundY: number? = nil -- (a ray's ground under the body, nil = nothing within reach)
			WS.Raycast = function(_, origin, dir)
				local len = -dir.Y
				if seaOn and inSea(origin) and origin.Y > SEA_TOP and origin.Y - len <= SEA_TOP then
					return { Position = Vector3.new(origin.X, SEA_TOP, origin.Z), Material = Enum.Material.Water }
				end
				if groundY and origin.Y >= groundY and origin.Y - groundY <= len then
					return { Position = Vector3.new(origin.X, groundY, origin.Z), Material = Enum.Material.Grass }
				end
				return nil
			end

			-- from: run mission mid on another course's points and pads (installed as cid): the sea test, 2026-11-06
			local function runAnyOrder(mid: string, cid: string, from: string?)
				local src = from or cid
				local realC = REAL.Courses and REAL.Courses[src]
				local base = realC or PLACES.Courses[src]
				local realPads = realC and realC.pads ~= nil
				local course = table.clone(base)
				course.pads = if realPads then realC.pads else STAND[src]
				local saved = PLACES.Courses[cid]
				PLACES.Courses[cid] = course
				MS.reloadPlaces()
				local tag = Config.Missions[mid].title .. (if realPads then " (WORLD's pads)" else " (stand-in pads)")
				local pads = MS.places().Courses[cid].pads
				local P = rig(newPlayer("Any_" .. mid, seedTo(mid)))
				take(P, mid)
				local d = MS.debug(P)
				check("any order: " .. tag .. " started, " .. #pads .. " pads, the last-pad rule, no checkpoint",
					P.attrs.MissionId == mid and d and d.pads == #pads and d.padOrder == "last" and d.cp == 0, d and d.padOrder)
				local G, real = nil, {}
				for i, pd in pads do
					if pd.ground then
						G = G or i
					else
						table.insert(real, i)
					end
				end
				-- (ground) the start surface never arms the run
				if G then
					on(P, pads[G])
					check("any order: " .. tag .. " on the ground pad -> not armed, FlyFloor nil", MS.debug(P).cp == 0 and P.attrs.FlyFloor == nil,
						MS.debug(P).cp)
					move(P, pads[G].cf.Position - Vector3.new(0, 60, 0), 0.1)
					check("any order: " .. tag .. " not armed -> nothing far below", falls(P) == 0)
				end
				local iA, iB = real[#real], real[1]
				local iC = real[math.max(2, math.ceil(#real / 2))]
				if iC == iA or iC == iB then
					iC = nil
				end
				local A, B = pads[iA], pads[iB]
				on(P, A)
				check("any order: " .. tag .. " on the last pad of the list first -> it's the checkpoint, FlyFloor its top",
					MS.debug(P).cp == iA and P.attrs.FlyFloor == A.cf.Position.Y, MS.debug(P).cp)
				on(P, B)
				check("any order: " .. tag .. " then back on the first one (the other way round) -> the checkpoint moves back to it",
					MS.debug(P).cp == iB and P.attrs.FlyFloor == B.cf.Position.Y, MS.debug(P).cp)
				-- a fall over a pad never stood on (deep under it): back on B, the last one stood on
				local lowTok = math.huge
				for _, q in MS.places().Courses[cid].points do
					lowTok = math.min(lowTok, q.Y)
				end
				local over = if iC then pads[iC].cf.Position else B.cf.Position + Vector3.new(30, 0, 0)
				local y = math.min(B.cf.Position.Y, lowTok - F.Margin) - F.Drop - 5
				local ends0 = P.attrs.MissionEnds
				VS.calls = {}
				advance(F.Cooldown + 0.1)
				move(P, Vector3.new(over.X, y, over.Z), 0.1)
				local fe = lastFall(P)
				check("any order: " .. tag .. " a fall over a pad never reached -> 'fall' out to the last pad stood on",
					fe and fe.data.phase == "out" and fe.data.checkpoint == iB, fe and fe.data.checkpoint)
				flush()
				local tc = VS.calls[1]
				check("any order: " .. tag .. " the car put back on that pad, FlyFloor = its top",
					tc and (tc.ground.Position - B.cf.Position).Magnitude < 1e-3 and P.attrs.FlyFloor == B.cf.Position.Y
						and lastFall(P).data.placed == true, tc and tostring(tc.ground.Position))
				check("any order: " .. tag .. " the fall left the clock alone", P.attrs.MissionEnds == ends0 and P.attrs.MissionId == mid)
				-- the ground rule on this run: landing on the ground off the pads, under the checkpoint
				advance(F.Cooldown + 0.1)
				local f0 = falls(P)
				groundY = (if G then pads[G].cf.Position.Y else 0)
				local gx = B.cf.Position + Vector3.new(0, 0, B.size.Z / 2 + 15)
				move(P, Vector3.new(gx.X, groundY + 2.5, gx.Z), 0.1)
				check("any order: " .. tag .. " off the pad down on the ground -> fall back to the pad", falls(P) == f0 + 1, falls(P) - f0)
				flush()
				advance(F.Cooldown + 0.1)
				-- back on the ground pad after arming: it's where they are now, no falls on the ground there
				if G then
					on(P, pads[G])
					check("any order: " .. tag .. " back on the ground pad (armed) -> it's the checkpoint, FlyFloor its top",
						MS.debug(P).cp == G and P.attrs.FlyFloor == pads[G].cf.Position.Y, MS.debug(P).cp)
					f0 = falls(P)
					move(P, Vector3.new(pads[G].cf.Position.X + 40, groundY + 2.5, pads[G].cf.Position.Z), 0.1)
					move(P, Vector3.new(pads[G].cf.Position.X + 60, groundY + 2.5, pads[G].cf.Position.Z), 0.1)
					check("any order: " .. tag .. " driving on the ground by it -> no fall", falls(P) == f0, falls(P) - f0)
				end
				groundY = nil
				-- every real pad in list order, then backwards: the checkpoint always the one under the car
				local okFwd, okBack = true, true
				for _, i in real do
					on(P, pads[i])
					okFwd = okFwd and MS.debug(P) ~= nil and MS.debug(P).cp == i
				end
				for k = #real, 1, -1 do
					on(P, pads[real[k]])
					okBack = okBack and MS.debug(P) ~= nil and MS.debug(P).cp == real[k]
				end
				check("any order: " .. tag .. " every pad forward then backward -> the checkpoint is always the pad under the car",
					okFwd and okBack and P.attrs.MissionId == mid)
				return P, pads, G, real, saved
			end

			-- FIRST FLIGHT
			local P1, _, _, _, s1 = runAnyOrder("firstflight", "course_firstflight")
			handlers.MissionQuit(P1)
			PLACES.Courses.course_firstflight = s1

			-- CRUSHER: the 150 s timer runs on through falls
			local P3, pads3, _, real3, s3 = runAnyOrder("yard", "course_yard")
			local ends3 = P3.attrs.MissionEnds
			check("crusher: a timed run (" .. tostring(Config.Missions.yard.time) .. " s), MissionEnds set", type(ends3) == "number" and Config.Missions.yard.time == 150, ends3)
			local nFalls = 0
			for k = 1, 3 do
				on(P3, pads3[real3[1]])
				advance(F.Cooldown + 0.1)
				move(P3, pads3[real3[1]].cf.Position - Vector3.new(0, F.Drop + 30, 0), 0.1)
				flush()
				nFalls += 1
			end
			check("crusher: three falls -> the same MissionEnds, still running", P3.attrs.MissionEnds == ends3 and P3.attrs.MissionId == "yard"
				and MS.debug(P3).ends == ends3)
			move(P3, pads3[real3[1]].cf.Position + Vector3.new(0, 2.5, 0), math.max(0, ends3 - T.server) - 0.2)
			check("crusher: 0.2 s before the end -> still running", P3.attrs.MissionId == "yard")
			move(P3, pads3[real3[1]].cf.Position + Vector3.new(0, 2.5, 0), 0.3)
			check("crusher: time's up at the same moment -> failed 'time'", P3.attrs.MissionId == nil and lastEvent(P3, "fail")
				and lastEvent(P3, "fail").data.reason == "time")
			PLACES.Courses.course_yard = s3

			-- the sea: HARBOUR HOPS is gone (2026-11-06), its pads round the lighthouse stay in the world; the water rule is
			-- any armed run's, so FIRST FLIGHT (any order too) runs on them here
			local P2, pads2, G2, real2, s2 = runAnyOrder("firstflight", "course_firstflight", "course_harbour")
			local H = pads2[real2[1]]
			on(P2, H)
			advance(F.Cooldown + 0.1)
			seaOn = true
			local f0 = falls(P2)
			VS.calls = {}
			-- afloat: the car just off the pad, its body 3 under the old line's reach (wheels in the sea at -5.4)
			local beside = H.cf.Position + Vector3.new(H.size.X / 2 + 12, 0, 0)
			move(P2, Vector3.new(beside.X, -3, beside.Z), 0.1)
			local fe = lastFall(P2)
			check("sea: afloat at the surface (body -3) -> a fall on that same tick, to the pad", falls(P2) == f0 + 1 and fe.data.phase == "out"
				and fe.data.checkpoint == real2[1], falls(P2) - f0)
			flush()
			local tc = VS.calls[1]
			check("sea: put back on its pad, FlyFloor = its top", tc and (tc.ground.Position - H.cf.Position).Magnitude < 1e-3
				and P2.attrs.FlyFloor == H.cf.Position.Y, tc and tostring(tc.ground.Position))
			local back = 1 / Rules.Judge.Hz + F.FadeOut + 0.05
			check(string.format("sea: back on the pad %.2f s after touching the water (a judge tick + the fade), before VehicleService's sea return (1.5 s) and TELEPORT TO ROAD (2 s)", back),
				back < 1.5 and back < 2)
			-- straight after: the water cooldown
			move(P2, Vector3.new(beside.X, -3, beside.Z), 0.2)
			check("sea: in the sea again " .. 0.2 .. " s after the respawn -> nothing yet", falls(P2) == f0 + 2)
			move(P2, Vector3.new(beside.X, -3, beside.Z), F.WaterCooldown)
			check("sea: and once WaterCooldown (" .. F.WaterCooldown .. " s) is up -> a fall", falls(P2) == f0 + 3)
			flush()
			-- sinking fast: from the pad to 15 under the surface in one tick (a ray from inside water sees none: the cells do)
			advance(F.Cooldown + 0.1)
			VS.calls = {}
			on(P2, H)
			local rd0 = voxelReads
			move(P2, Vector3.new(beside.X, -15, beside.Z), 0.1)
			check("sea: sunk fast to y -15 in one tick -> a fall (the voxel cells)", falls(P2) == f0 + 5 and voxelReads > rd0)
			flush()
			advance(F.Cooldown + 0.1)
			on(P2, H)
			move(P2, Vector3.new(beside.X, -19, beside.Z), 0.1)
			check("sea: on the sea bed (y -19) -> a fall", falls(P2) == f0 + 7)
			flush()
			-- a high pad, falling into the sea: water first, the old line (20 under) never needed
			advance(F.Cooldown + 0.1)
			local Hi = pads2[real2[#real2]]
			on(P2, Hi)
			move(P2, Vector3.new(beside.X, -4.5, beside.Z), 0.1)
			check("sea: off the top pad straight into the sea -> back on the top pad", lastFall(P2).data.checkpoint == real2[#real2])
			flush()
			-- over the sea in the air (not in it): no fall while above the line
			advance(F.Cooldown + 0.1)
			on(P2, H)
			local fA = falls(P2)
			move(P2, Vector3.new(beside.X, H.cf.Position.Y + 4, beside.Z), 0.1)
			check("sea: flying over the sea (4 above the pad) -> no fall", falls(P2) == fA)
			-- not armed yet: the sea is VehicleService's (the road), not ours
			local Q = rig(newPlayer("Sea_unarmed", seedTo("firstflight")))
			take(Q, "firstflight")
			if G2 then
				on(Q, pads2[G2])
			end
			move(Q, Vector3.new(beside.X, -6, beside.Z), 0.1)
			move(Q, Vector3.new(beside.X, -6, beside.Z), 1)
			check("sea: before any real pad -> no fall (left to VehicleService)", falls(Q) == 0 and MS.debug(Q).cp == 0)
			handlers.MissionQuit(Q)
			-- held (an arrest) in the sea: no respawn
			advance(F.Cooldown + 0.1)
			on(P2, H)
			fA = falls(P2)
			P2.attrs.Cuffed = true
			move(P2, Vector3.new(beside.X, -6, beside.Z), 0.1)
			P2.attrs.Cuffed = nil
			check("sea: cuffed in the sea -> no respawn", falls(P2) == fA)
			seaOn = false
			handlers.MissionQuit(P2)
			PLACES.Courses.course_firstflight = s2

			-- the other runs keep the forward rule
			MS.reloadPlaces()
			local Rk = rig(newPlayer("Forward_check", seedTo("skyline")))
			take(Rk, "skyline")
			check("forward rule kept: SKYLINE -> padOrder forward", MS.debug(Rk).padOrder == "forward", MS.debug(Rk).padOrder)
			handlers.MissionQuit(Rk)
			local Rc = rig(newPlayer("Forward_check2", seedTo("cloudring")))
			take(Rc, "cloudring")
			check("forward rule kept: CLOUD RINGS -> padOrder forward", MS.debug(Rc).padOrder == "forward", MS.debug(Rc).padOrder)
			handlers.MissionQuit(Rc)
			WS.Terrain = oldTerrain
			WS.Raycast = oldRay
			MS.reloadPlaces()
		end

		-- falls on a talk mission's climb (2026-11-06, the user: "for the falling fading thing we did make sure quests in air
		-- that have it like that"): THE BOSS (meetboss: a ground pad at tower I's foot, pads up to the Sky Deck) and
		-- ROADBLOCKS (delivery: a quay ground pad, the jetty, IRIS's deck; the sea under the jetty). WORLD's Climbs when they
		-- have landed (REAL.Climbs, with the real spots), else stand-ins. The arrive talk completes it: the climb is over.
		do
			local savedSpots = { spot_boss = Spots.spot_boss.cf, spot_lighthouse = Spots.spot_lighthouse.cf }
			local function gp(x, y, z, w, l)
				local q = pad(x, y, z, w, l)
				q.ground = true
				return q
			end
			local realFor: { [string]: any } = {}
			for _, c in (if type(REAL.Climbs) == "table" then REAL.Climbs else {}) :: any do
				for _, mid2 in (if type(c.missions) == "table" then c.missions else {}) :: any do
					realFor[mid2] = c
				end
			end
			local climbs = {}
			if realFor.meetboss and REAL.Spots and REAL.Spots.spot_boss then
				Spots.spot_boss.cf = REAL.Spots.spot_boss.cf
				climbs.climb_boss = { missions = { "meetboss" }, pads = realFor.meetboss.pads }
			else
				Spots.spot_boss.cf = CFrame.new(16000, 300, 0)
				climbs.climb_boss = { missions = { "meetboss" }, pads = {
					gp(15800, 0.2, 0, 40, 40), pad(15850, 100, 0, 30, 30), pad(15900, 200, 0, 30, 30), pad(16000, 300, 0, 60, 60),
				} }
			end
			-- (ROADBLOCKS' climb, the jetty to IRIS, went with the dock quests, 2026-11-06: Places' climb_iris names a mission
			-- that no longer exists, so it never arms)
			check("talk climbs: WORLD's landed? meetboss " .. tostring(realFor.meetboss ~= nil) .. " (else stand-ins); climb_iris inert: "
				.. tostring(Config.Missions.delivery == nil), Config.Missions.delivery == nil)
			PLACES.Climbs = climbs
			MS.reloadPlaces()
			local jp = Vector3.new(0, -1e6, 0)
			-- the sea: under the jetty, everything 4+ under its top within 300 flat (MissionService.debugWater)
			local seaOn = false
			MS.debugWater = function(pos)
				return seaOn and pos.Y < jp.Y - 4.5 and Vector2.new(pos.X - jp.X, pos.Z - jp.Z).Magnitude < 300
			end
			local function topOf(q)
				return q.cf.Position.Y
			end
			local function runTalkClimb(mid2: string, npc: string, sea: boolean)
				local pads = MS.places().Climbs.climb_boss.pads
				local n2 = #pads
				local P = rig(newPlayer("TalkClimb_" .. mid2, seedTo(mid2)))
				take(P, mid2)
				local tag = mid2 .. " (" .. n2 .. " pads)"
				check(tag .. ": started with its climb", P.attrs.MissionId == mid2 and MS.debug(P).pads == n2, MS.debug(P) and MS.debug(P).pads)
				on(P, pads[1])
				check(tag .. ": on the ground pad -> not armed, no FlyFloor", MS.debug(P).cp == 0 and P.attrs.FlyFloor == nil, MS.debug(P).cp)
				local f0 = falls(P)
				local p2 = pads[2].cf.Position
				if sea then
					seaOn = true
					advance(F.Cooldown + 0.1)
					move(P, Vector3.new(p2.X + 15, p2.Y - 6, p2.Z), 0.1)
					check(tag .. ": in the sea before the jetty (not armed) -> no fall (VehicleService's own return)", falls(P) == f0, falls(P) - f0)
				end
				on(P, pads[2])
				check(tag .. ": on pad 2 -> armed, FlyFloor = its top", MS.debug(P).cp == 2 and P.attrs.FlyFloor == topOf(pads[2]), P.attrs.FlyFloor)
				local starts = count(P, "start")
				advance(F.Cooldown + 0.1)
				move(P, Vector3.new(p2.X + 40, topOf(pads[2]) - F.Drop - 1, p2.Z), 0.1)
				flush()
				local back = (P.carPart.Position - p2)
				check(tag .. ": " .. (F.Drop + 1) .. " under pad 2, mid-air -> a fall, back on pad 2", falls(P) == f0 + 2
					and math.abs(back.Y - 2.9) < 0.5 and Vector3.new(back.X, 0, back.Z).Magnitude < pads[2].size.Magnitude, tostring(back))
				check(tag .. ": a fall sends no new \"start\" (the quest's ping stays as it was)", count(P, "start") == starts)
				if sea then
					advance(F.Cooldown + 0.1)
					local f1 = falls(P)
					move(P, Vector3.new(p2.X + 15, p2.Y - 6, p2.Z), 0.1)
					flush()
					check(tag .. ": afloat beside the jetty -> a water fall, back on the jetty", falls(P) == f1 + 2
						and math.abs(P.carPart.Position.Y - (p2.Y + 2.9)) < 0.5, falls(P) - f1)
					advance(F.WaterCooldown + 0.05)
					local f2 = falls(P)
					move(P, Vector3.new(p2.X + 15, p2.Y - 15, p2.Z), 0.1)
					flush()
					check(tag .. ": sunk 15 under the jetty in one check -> a water fall", falls(P) == f2 + 2, falls(P) - f2)
					seaOn = false
				end
				for i = 3, n2 do
					on(P, pads[i])
				end
				check(tag .. ": up to the last pad -> checkpoint " .. n2, MS.debug(P).cp == n2, MS.debug(P).cp)
				local sp = spot(npc)
				move(P, sp + Vector3.new(0, 2.5, 5), 0.1)
				local fT = falls(P)
				local r = talk(P, npc)
				check(tag .. ": the talk at " .. npc .. " completes it, the climb is over (FlyFloor nil)", r.done == true and P.attrs.MissionId == nil
					and P.attrs.FlyFloor == nil and falls(P) == fT, r.mission)
				advance(F.Cooldown + 0.1)
				move(P, Vector3.new(sp.X + 60, sp.Y - 80, sp.Z), 0.1)
				check(tag .. ": a drop after the talk -> nothing (no mission)", falls(P) == fT)
				return P, r
			end
			local PB, rB = runTalkClimb("meetboss", "boss", false)
			-- one conversation (1): THE BOSS's GETAWAY rides on his arrive lines
			local done = lastEvent(PB, "complete")
			check("one convo: meetboss arrive -> next = THE BOSS's GETAWAY", rB.next and rB.next.offer == "getaway" and rB.next.convo == Config.Missions.getaway.convo.offer,
				rB.next and rB.next.offer)
			check("one convo: the reply keeps the clear just paid (mission meetboss, done, its reward)", rB.mission == "meetboss" and rB.done == true
				and rB.reward == Rules.payout(Config.Missions.meetboss.reward, 0), rB.reward)
			check("one convo: complete event here = boss (no auto-ping to him)", done and done.data.id == "meetboss" and done.data.here == "boss", done and done.data.here)
			move(PB, spot("boss") + Vector3.new(0, 2.5, 5), 0.1) -- (back by him: the drop check moved away)
			accept(PB, "getaway")
			check("one convo: MissionAccept takes the next offer from the same talk", PB.attrs.MissionId == "getaway", PB.attrs.MissionId)
			handlers.MissionQuit(PB)
			MS.debugWater = nil
			for id, cf in savedSpots do
				Spots[id].cf = cf
			end
			PLACES.Climbs = nil
			MS.reloadPlaces()
		end

		-- WORLD's real data (Places v7 on disk): each course end to end, a fall from every pad, every climb pad, and a look
		-- for tokens no pad leads to (info lines)
		do
			local function realPads(kind: string, id: string): { any }?
				if kind == "course" then
					local c = REAL.Courses and REAL.Courses[id]
					return c and c.pads
				end
				local c = REAL.Climbs and REAL.Climbs[id]
				return c and c.pads
			end
			local savedC = {}
			for _, cid in { "course_firstflight", "course_harbour", "course_yard", "course_skyline" } do
				savedC[cid] = PLACES.Courses[cid]
				if REAL.Courses and REAL.Courses[cid] then
					PLACES.Courses[cid] = REAL.Courses[cid]
				end
			end
			local savedSpots = { spot_boss = Spots.spot_boss.cf, spot_lighthouse = Spots.spot_lighthouse.cf }
			for id in savedSpots do
				if REAL.Spots and REAL.Spots[id] then
					Spots[id].cf = REAL.Spots[id].cf
				end
			end
			PLACES.Climbs = REAL.Climbs
			MS.reloadPlaces()
			-- a fall from every pad: stand on it (in list order: up a climb, round a course), drop 21 under it -> back on it
			-- (the fall line follows the objective too: under the lowest token not got, so the drop goes under that as well)
			local function everyPad(mid2: string, pads: { any }, anyOrder: boolean, low: number?)
				local P = rig(newPlayer("Pads_" .. mid2, seedTo(mid2)))
				take(P, mid2)
				local okAll, why = true, nil
				local from = 2
				for i = from, #pads do
					local pd = pads[i]
					on(P, pd)
					advance(F.Cooldown + 0.1)
					local f0 = falls(P)
					local top = pd.cf.Position.Y
					local c = pd.cf.Position
					move(P, Vector3.new(c.X, math.min(top, low or top) - F.Drop - 1.5, c.Z), 0.1)
					flush()
					local back = P.carPart.Position - c
					local okI = falls(P) == f0 + 2 and math.abs(back.Y - 2.9) < 0.6 and math.abs(back.X) < pd.size.X / 2 + 1 and math.abs(back.Z) < math.max(pd.size.X, pd.size.Z) / 2 + 1
					if not okI and okAll then
						okAll, why = false, ("pad %d: falls +%d, back %s"):format(i, falls(P) - f0, tostring(back))
					end
				end
				if anyOrder then
					-- back on the first (ground) pad once armed: it's the checkpoint, a fall returns there
					on(P, pads[1])
					advance(F.Cooldown + 0.1)
					local f0 = falls(P)
					local c = pads[1].cf.Position
					move(P, Vector3.new(c.X, math.min(c.Y, low or c.Y) - F.Drop - 1.5, c.Z), 0.1)
					flush()
					local back = P.carPart.Position - c
					if not (falls(P) == f0 + 2 and math.abs(back.Y - 2.9) < 0.6) and okAll then
						okAll, why = false, "ground pad once armed: " .. tostring(back)
					end
				end
				check("real v7: " .. mid2 .. " a fall from each of its " .. #pads .. " pads -> back on that pad", okAll, why)
				handlers.MissionQuit(P)
			end
			local function endToEnd(mid2: string, cid: string)
				local c = MS.places().Courses[cid]
				if not c then
					return
				end
				local P = rig(newPlayer("E2E_" .. mid2, seedTo(mid2)))
				take(P, mid2)
				local pts = table.clone(c.points)
				move(P, pts[1] - Vector3.new(0, 0, 20), 0.1)
				move(P, pts[1] - Vector3.new(0, 0, 20), 0.1)
				if c.finish then
					table.insert(pts, c.finish.cf.Position)
				end
				driveThrough(P, pts, 60)
				local ce = lastEvent(P, "complete")
				check("real v7: " .. mid2 .. " end to end (" .. #c.points .. " tokens in Places order) -> complete", ce ~= nil and ce.data.id == mid2, ce and ce.data.id)
				handlers.MissionQuit(P)
			end
			for _, row in { { "firstflight", "course_firstflight" }, { "yard", "course_yard" }, { "skyline", "course_skyline" } } do
				local pads = realPads("course", row[2])
				if pads then
					local low = math.huge
					for _, t in REAL.Courses[row[2]].points do
						low = math.min(low, t.Y - F.Margin)
					end
					everyPad(row[1], pads, Rules.Fall.AnyOrder[row[2]] == true, low)
					endToEnd(row[1], row[2])
					-- the tokens and their pads: the nearest pad top under each token (flat, up)
					local worst, worstAt = 0, nil
					local parts = {}
					local onPads = 0
					for i, t in REAL.Courses[row[2]].points do
						local best, bestUp = math.huge, 0
						for _, pd in pads do
							local d = Vector2.new(t.X - pd.cf.Position.X, t.Z - pd.cf.Position.Z).Magnitude
							if d < best then
								best, bestUp = d, t.Y - pd.cf.Position.Y
							end
						end
						if best > worst then
							worst, worstAt = best, i
						end
						local onOne = false
						for _, pd in pads do
							if Rules.onPad(pd, t) then
								onOne = true
							end
						end
						if onOne then
							onPads += 1
						end
						table.insert(parts, ("%d:%.0f/%+.0f%s"):format(i, best, bestUp, if onOne then "*" else ""))
					end
					table.insert(lines, ("info real v7 %s: %d of %d tokens over a pad's footprint (* below)"):format(row[1], onPads, #REAL.Courses[row[2]].points))
					table.insert(lines, "info real v7 " .. row[1] .. " token: nearest pad flat / up -> " .. table.concat(parts, " "))
					check(("real v7: %s every token within 120 flat of a pad (worst token %s at %.0f)"):format(row[1], tostring(worstAt), worst), worst <= 120)
				end
			end
			for cid, row in { climb_boss = { "meetboss", "boss" } } do
				local pads = realPads("climb", cid)
				check("real v7: " .. cid .. " in Places (" .. row[1] .. ")", pads ~= nil)
				if pads then
					everyPad(row[1], pads, false)
					local g = pads[1]
					check("real v7: " .. cid .. " pad 1 is a ground pad", g.ground == true)
				end
			end
			-- the SKYLINE approach on the real data: the server's "start" carries it
			do
				local Sa = rig(newPlayer("Approach_real", seedTo("skyline")))
				take(Sa, "skyline")
				local se = lastEvent(Sa, "start")
				local want = REAL.Courses.course_skyline and REAL.Courses.course_skyline.approach
				check("real v7: SKYLINE's start carries Places' approach " .. tostring(want), want ~= nil and se ~= nil and se.data.pingAt == want)
				-- (main v9) ON the tower driven up: on the course's Roof pad, at its top (v9 .. v10 tower I's east wing; since main
				-- v11, 2026-11-07, Uptown K's top cap, its flat east wall)
				local cp = realPads("course", "course_skyline")
				local roof = cp and cp[1]
				check("real v9: SKYLINE's approach is on the tower's roof (the Roof pad's footprint, at its top), not the street below",
					roof ~= nil and roof.roof == true and want ~= nil and Rules.onPad(roof, want + Vector3.new(0, 1, 0)), roof and tostring(roof.cf.Position))
				local function inBox(p: Vector3): boolean
					return want ~= nil and Vector2.new(p.X - want.X, p.Z - want.Z).Magnitude < Rules.Client.ApproachFlat and math.abs(p.Y - want.Y) < Rules.Client.ApproachUp
				end
				local bp = realPads("climb", "climb_boss")
				check("real v9: the ground at the wall's foot (climb_boss's first pad) is outside the box: the ping stays on the tower down there",
					bp ~= nil and not inBox(bp[1].cf.Position + Vector3.new(0, 3, 0)))
				local s1 = REAL.Courses.course_skyline.points[1]
				check("real v9: S1's token is outside the box (standing at the top doesn't arrive at the next ping)", s1 ~= nil and not inBox(s1))
				-- (the approach is 4 in from the wall's top edge: a car riding the wall has its centre ~6 out from the approach)
				check("real v9: a car riding the east wall 20 under the roof is in the box", want ~= nil and inBox(Vector3.new(want.X + 6, want.Y - 20, want.Z)))
				handlers.MissionQuit(Sa)
			end
			for cid, c in savedC do
				PLACES.Courses[cid] = c
			end
			for id, cf in savedSpots do
				Spots[id].cf = cf
			end
			PLACES.Climbs = nil
			MS.reloadPlaces()
		end

		-- roof pads (WORLD, 2026-11-06: CRUSHER's W1 / W2 / W3 cover a 20-40-stud strip of an 82-92-wide roof, one part):
		-- the false fall WORLD found, before (roof flag off: the old rule) and after
		do
			local yc = REAL.Courses and REAL.Courses.course_yard
			local pads = yc and yc.pads
			local w2i = nil
			if pads then
				for i, pd in pads do
					if pd.roof and i >= 5 then
						w2i = w2i or i -- (the order: Start, W3, S, Catwalk, E3, W2, W1, T3)
					end
				end
			end
			check("roof: CRUSHER's final pads have roof pads (W2 at " .. tostring(w2i) .. ")", w2i ~= nil)
			if pads and w2i then
				local w2, e3 = pads[w2i], pads[w2i - 1]
				local roofTop = w2.cf.Position.Y
				local wc = w2.cf.Position
				local roofPart = { Name = "W2Roof", IsA = function(_, c) return c == "BasePart" end }
				local oldRay = WS.Raycast
				WS.Raycast = function(_, origin, dir)
					if math.abs(origin.X - wc.X) <= 44 and math.abs(origin.Z - wc.Z) <= 44 and origin.Y >= roofTop - 0.01 and origin.Y - roofTop <= -dir.Y then
						return { Position = Vector3.new(origin.X, roofTop, origin.Z), Instance = roofPart, Material = Enum.Material.Concrete }
					end
					return nil
				end
				-- W2's token (the nearest to its pad)
				local ti, td = nil, math.huge
				for i, t in yc.points do
					local d = (t - wc).Magnitude
					if d < td then
						ti, td = i, d
					end
				end
				local savedYard = PLACES.Courses.course_yard
				local function runCase(roofOn: boolean)
					local course = table.clone(yc)
					course.pads = {}
					for i, pd in pads do
						local q = table.clone(pd)
						if not roofOn then
							q.roof = nil
						end
						course.pads[i] = q
					end
					PLACES.Courses.course_yard = course
					MS.reloadPlaces()
					local P = rig(newPlayer("Roof_" .. tostring(roofOn), seedTo("yard")))
					take(P, "yard")
					on(P, w2)
					driveThrough(P, { yc.points[ti] }, 40)
					local gotIt = MS.debug(P).count >= 1
					on(P, e3)
					local cpE3 = MS.debug(P).cp == w2i - 1
					advance(F.Cooldown + 0.1)
					local f0 = falls(P)
					-- off the strip, on the same roof
					local side = w2.cf.RightVector * (w2.size.X / 2 + 9)
					if math.abs(side.X) > 40 or math.abs(side.Z) > 40 then
						side = w2.cf.LookVector * (w2.size.Z / 2 + 9)
					end
					local spot2 = Vector3.new(wc.X + side.X, roofTop + 2.9, wc.Z + side.Z)
					local onStrip = Rules.onPad(w2, spot2)
					move(P, spot2, 0.1)
					flush()
					local res = { falls = (falls(P) - f0) / 2, cp = MS.debug(P).cp, got = gotIt, cpE3 = cpE3, onStrip = onStrip, y = spot2.Y, line = e3.cf.Position.Y }
					-- a real fall from the roof (after): back on W2's own footprint
					if roofOn then
						advance(F.Cooldown + 0.1)
						local f1 = falls(P)
						move(P, Vector3.new(spot2.X, roofTop - 60, spot2.Z), 0.1)
						flush()
						local back = P.carPart.Position - wc
						res.realFall = falls(P) == f1 + 2 and math.abs(back.Y - 2.9) < 0.6 and Rules.onPad(w2, P.carPart.Position)
						res.roofs = MS.debug(P).roofs
					end
					handlers.MissionQuit(P)
					return res
				end
				local before = runCase(false)
				local after = runCase(true)
				check(("roof: before (no roof rule): W2's token got, checkpoint E3 (%.1f), landing on W2's roof off its strip (body y %.1f) -> a false fall"):format(
					before.line, before.y), before.got and before.cpE3 and not before.onStrip and before.falls == 1, before.falls)
				check("roof: after: the same landing -> no fall, W2 is the checkpoint", after.got and after.cpE3 and after.falls == 0 and after.cp == w2i,
					("falls %d, cp %d"):format(after.falls, after.cp))
				check("roof: after: a real fall from that roof -> back on W2's own footprint", after.realFall == true)
				check("roof: CRUSHER's roof parts found at the start (W1 / W2 / W3 by a ray at each centre)", (after.roofs or 0) >= 1, after.roofs)
				WS.Raycast = oldRay
				PLACES.Courses.course_yard = savedYard
				MS.reloadPlaces()
			end
		end


		PLACES.Courses.course_cloudring = savedRing
		PLACES.Climbs = nil
		MS.reloadPlaces()
		fakeTask.delay = oldDelay
		WS.Raycast = nil
	end


	-- 20 chase quests (2026-11-06: ESCAPE / DELIVER, Missions.ChaseRules; user: "add chases like ones in admin abuse +
	-- garage local game ... for cop timers dont use default ones use the ones in the local file i gave you")
	do
		local CR = loaded[ChaseRulesTok]
		local CC = loaded[ChaseConfigTok]
		local stuntOn = false
		loaded[child(Services, fakeInst("PoliceService", "ModuleScript"))] = { isStuntAt = function() return stuntOn end }
		local function seedBefore(id)
			local out = {}
			for _, mid in Config.Order do
				if mid == id then
					break
				end
				table.insert(out, mid)
			end
			return out
		end
		local function lastEnd(p)
			local e0 = nil
			for _, e in chaseLog do
				if e.p == p and e.what == "end" then
					e0 = e
				end
			end
			return e0
		end
		local function eventIndex(p, kind)
			for i = #p.events, 1, -1 do
				local e = p.events[i]
				if e.name == "Mission" and e.kind == kind then
					return i
				end
			end
			return 0
		end
		-- drive along +X at `speed` studs/s for `seconds` (10 Hz)
		local function run(p, seconds, speed)
			for _ = 1, math.floor(seconds * 10 + 0.5) do
				move(p, p.carPart.Position + Vector3.new(speed * 0.1, 0, 0), 0.1)
			end
		end
		local function counted(p)
			local d = MS.debug(p)
			return d and d.chase and d.chase.counted or 0
		end

		-- a: the tables per stage against Admin Abuse's own numbers (its Config.Run, read from disk)
		local okAA, AA = pcall(function()
			local src = srcOf("ReplicatedStorage/Shared/AdminAbuse/Config")
			return (loadstring(src, "=AdminAbuseConfig") :: any)()
		end)
		check("tables: Admin Abuse's Config loads from disk (read only)", okAA and type(AA) == "table" and AA.Run ~= nil, if okAA then nil else AA)
		if okAA and type(AA) == "table" and AA.Run then
			local R = AA.Run
			local same, why = #CR.Stages == #R.Stages, "count"
			for i, row in R.Stages do
				local mine = CR.Stages[i]
				if not mine or mine.from[1] ~= row.from[1] or mine.from[2] ~= row.from[2] or mine.units ~= row.units or mine.top ~= row.top
					or mine.accel ~= row.accel or mine.catchUp ~= row.catchUp or (mine.own == true) ~= (row.own == true) then
					same, why = false, "stage " .. (i - 1)
				end
				if CR.Bar.stock[i] ~= R.Bar.stock[i] or CR.Bar.maxed[i] ~= R.Bar.maxed[i] then
					same, why = false, "bar " .. (i - 1)
				end
			end
			for k, v in R.Power do
				if CR.Power[k] ~= v then
					same, why = false, "power " .. k
				end
			end
			check("tables: ChaseRules' 10 stages, Bar (stock / maxed) and Power = Admin Abuse's Config.Run", same, why)
			-- the times its Bar multiplies (the game's hold + run + door wait by mode), from its Config's own comment
			local src = srcOf("ReplicatedStorage/Shared/AdminAbuse/Config")
			local n, h, e, i2 = string.match(src, "NORMAL ([%d%.]+) s in all,%s*%-*%s*HARD ([%d%.]+), EXTREME ([%d%.]+), INSANE ([%d%.]+)")
			check("tables: ChaseRules.Timers = Admin Abuse's NORMAL / HARD / EXTREME / INSANE times", tonumber(n) == CR.Timers.Normal and tonumber(h) == CR.Timers.Hard
				and tonumber(e) == CR.Timers.Extreme and tonumber(i2) == CR.Timers.Insane, tostring(n) .. " " .. tostring(h) .. " " .. tostring(e) .. " " .. tostring(i2))
		end
		local tabOk, tabWhy = true, nil
		local holds = {}
		for st = 0, #CR.Stages - 1 do
			for _, pw in { 0, 1 } do
				local d, name = CR.difficulty(CC, "losethem", { from = 1, to = 3, every = 40, grace = 8 }, st, pw)
				local row = CR.Stages[st + 1]
				local cops = CR.cops(CC, st)
				local wantHold = CR.Timers[row.from[1]] * (if pw == 0 then CR.Bar.stock[st + 1] else CR.Bar.maxed[st + 1])
				if name ~= row.from[1] or d.Levels[1] ~= 0 or d.Levels[2] < 1e8 or d.Fine ~= 0 or d.StuntMult ~= 0 or d.Earn.PerSecond ~= 0
					or d.Ramp ~= nil or d.Ease ~= nil or d.Weak ~= nil or d.Unlock ~= nil or d.MissionChase ~= "losethem" or d.StartGrace ~= 8
					or math.abs(d.PullOver.Hold - wantHold) > 1e-9 or d.TopSpeed[1] ~= cops.top or d.TopSpeed[5] ~= cops.top or d.Units[3] ~= cops.units
					or d.Accel[2] ~= cops.accel then
					tabOk, tabWhy = false, "stage " .. st .. " power " .. pw
				end
				if pw == 0 then
					holds[#holds + 1] = string.format("%d:%.2f", st, d.PullOver.Hold)
				end
			end
		end
		check("tables: every stage x {stock, maxed}: its mode, held levels, no money, StartGrace, Hold = Timers x Bar, its cops", tabOk, tabWhy)
		table.insert(lines, "info tables: stock car's time to pull you out by stage " .. table.concat(holds, " "))
		local d1 = CR.difficulty(CC, "losethem", { from = 1, to = 3, every = 40, grace = 8 }, 2, 0.43)
		local d2 = CR.difficulty(CC, "losethem", { from = 1, to = 3, every = 40, grace = 8 }, 2, 0.38)
		check("tables: cached per stage and power step (0.43 and 0.38 -> one table: ChaseService compares tables)", d1 == d2)
		check("tables: the game's own Normal table untouched", CC.Difficulty.Normal.Fine ~= 0 and CC.Difficulty.Normal.PullOver.Hold ~= d1.PullOver.Hold)

		-- b: ESCAPE counting (LOSE THEM, Big Ray): the chase starts as the talk ends; moving counts, slow counts for
		-- SlowGrace, a stop or a stunt piece doesn't; the stage follows the counted time; full = escaped
		local E = newPlayer("E", seedBefore("losethem"))
		r = take(E, "losethem")
		check("escape: Big Ray offers LOSE THEM after CRUSHER, 2000", r.offer == "losethem" and r.reward == 2000 and r.convo == "ray_escape_offer", r.offer)
		check("escape: accepted: MissionChase, escape, need 120, stage 1; no chase yet (StartDelay)", E.attrs.MissionChase == true and E.attrs.MissionChaseKind == "escape"
			and E.attrs.MissionNeed == 120 and E.attrs.MissionCount == 0 and E.attrs.MissionStage == 1 and E.heat == 0)
		check("escape: start event has the chase (kind escape, need 120)", lastEvent(E, "start") and lastEvent(E, "start").data.chase
			and lastEvent(E, "start").data.chase.kind == "escape" and lastEvent(E, "start").data.chase.need == 120)
		move(E, E.carPart.Position, 0.3)
		check("escape: 0.3 s after: still no chase", E.heat == 0)
		move(E, E.carPart.Position, 0.4)
		check("escape: 0.7 s after: the quest's chase (stage 1 = NORMAL 3 cops, 100 top, no fine, grace 8)", E.heat == 1 and E.chaseD and E.chaseD.MissionChase == "losethem"
			and E.chaseD.MissionStage == 1 and E.chaseD.TopSpeed[1] == 100 and E.chaseD.Fine == 0 and E.chaseD.StartGrace == 8)
		run(E, 10, 60)
		local c1 = counted(E)
		check("escape: 10 s at 60 studs/s counts ~10 s", math.abs(c1 - 10) < 0.7, string.format("%.1f", c1))
		run(E, 2, 5)
		local c2 = counted(E)
		run(E, 5, 5)
		local c3 = counted(E)
		check("escape: slow (5 studs/s) counts for SlowGrace 3 s (+ the 0.5 s speed sample), then not", c3 - c1 > 2.9 and c3 - c1 < 4.1 and c3 - c2 < 2.1, string.format("%.1f -> %.1f -> %.1f", c1, c2, c3))
		for _ = 1, 50 do
			move(E, E.carPart.Position, 0.1)
		end
		local c4 = counted(E)
		check("escape: a stop counts nothing", math.abs(c4 - c3) < 0.01, string.format("%.2f", c4 - c3))
		stuntOn = true
		run(E, 3, 60)
		local c5 = counted(E)
		stuntOn = false
		check("escape: on a stunt piece the cops don't follow onto: nothing", math.abs(c5 - c4) < 0.01, string.format("%.2f", c5 - c4))
		E.arresting = false
		ChaseStub:setMode(E, "Hard", false)
		check("escape: HARD in the picker changes nothing (the override holds)", E.heat == 1 and E.chaseD.MissionChase == "losethem" and E.attrs.MissionId == "losethem")
		run(E, 30, 60)
		check("escape: counted 40+ -> stage 2 (NORMAL 5, 112 top): the table moved on", E.attrs.MissionStage == 2 and E.chaseD.MissionStage == 2 and E.chaseD.TopSpeed[1] == 112,
			E.attrs.MissionStage)
		run(E, 40, 60)
		check("escape: counted 80+ -> stage 3 (HARD 2)", E.attrs.MissionStage == 3 and E.chaseName == "Hard", E.attrs.MissionStage)
		cash0 = profiles[E].cash
		while counted(E) < 118 and E.attrs.MissionId == "losethem" do
			run(E, 0.5, 60)
		end
		check("escape: never past stage 3 (to = 3), still running at 118 s", E.attrs.MissionStage == 3 and E.attrs.MissionId == "losethem" and E.attrs.MissionCount == 118, string.format("%.1f", counted(E)))
		run(E, 3, 60)
		local endE = lastEnd(E)
		local ci = eventIndex(E, "complete")
		check("escape: 2:00 counted -> chase ended (no fine), then MISSION COMPLETE +2000", ci > 0 and endE and endE.why == "mission" and endE.ev < ci
			and profiles[E].cash - cash0 == 2000 and E.heat == 0 and E.attrs.MissionChase == nil and E.attrs.MissionCount == nil, profiles[E].cash - cash0)
		move(E, spot("ray") + Vector3.new(0, 0, 5), 0.1)
		r = talk(E, "ray")
		check("escape: Big Ray's done lines after", r.convo == "ray_escape_done", r.convo)

		-- c: caught (an arrest locked in) = failed, no fine; the cuffs still come (the arrest isn't called off)
		local B = newPlayer("B2", seedBefore("losethem"))
		take(B, "losethem")
		move(B, B.carPart.Position, 0.7)
		run(B, 3, 60)
		B.arresting = true
		B:SetAttribute("Arrest", 0.3)
		move(B, B.carPart.Position, 0.1)
		check("caught: an arrest locked in -> MISSION FAILED (caught), the chase's table has no fine", B.attrs.MissionId == nil and lastEvent(B, "fail")
			and lastEvent(B, "fail").data.reason == "caught" and B.chaseD and B.chaseD.Fine == 0 and B.attrs.MissionChase == nil)
		B.arresting = nil
		B:SetAttribute("Arrest", nil)
		local Bc = newPlayer("B3", seedBefore("losethem"))
		take(Bc, "losethem")
		move(Bc, Bc.carPart.Position, 0.7)
		Bc:SetAttribute("Cuffed", true)
		move(Bc, Bc.carPart.Position, 0.1)
		check("caught: cuffed -> failed (caught)", Bc.attrs.MissionId == nil and lastEvent(Bc, "fail") and lastEvent(Bc, "fail").data.reason == "caught")
		Bc:SetAttribute("Cuffed", nil)

		-- d: NO POLICE in the picker = quit (the hook ends the chase, no fine; MissionService sees it and quits)
		local Q = newPlayer("Q", seedBefore("losethem"))
		take(Q, "losethem")
		move(Q, Q.carPart.Position, 0.7)
		run(Q, 2, 60)
		cash0 = profiles[Q].cash
		ChaseStub:setMode(Q, "None", false)
		move(Q, Q.carPart.Position, 0.1)
		check("no police: NO POLICE in the picker ends the chase and quits the quest (reason police), nothing paid", Q.attrs.MissionId == nil and lastEvent(Q, "quit")
			and lastEvent(Q, "quit").data.reason == "police" and Q.heat == 0 and profiles[Q].cash == cash0 and lastEnd(Q).why == "picker")
		-- the quit X too
		take(Q, "losethem")
		move(Q, Q.carPart.Position, 0.7)
		handlers.MissionQuit(Q)
		check("no police: the quit X ends the quest's chase (no fine)", Q.attrs.MissionId == nil and Q.heat == 0 and lastEnd(Q).why == "mission")

		-- e: DELIVER to a person (THE GALA: Skye's plans to Ms. Vale): arriving ends the chase first, the talk completes it
		local H = newPlayer("H", seedBefore("highsociety"))
		r = take(H, "highsociety")
		check("deliver: Skye offers THE GALA, 2500, 150 s", r.offer == "highsociety" and r.reward == 2500 and r.time == 150, r.offer)
		local fromWant = (Spots.spot_penthouse.cf.Position - (spot("skye") + Vector3.new(0, 0, 5))) * Vector3.new(1, 0, 1)
		check("deliver: drawn as talk, target vale, MissionFrom = the flat distance at the start", H.attrs.MissionKind == "talk" and H.attrs.MissionTarget == "vale"
			and H.attrs.MissionChaseKind == "deliver" and math.abs((H.attrs.MissionFrom or 0) - fromWant.Magnitude) < 1, H.attrs.MissionFrom)
		move(H, H.carPart.Position, 0.7)
		check("deliver: the chase is on (stage 0 = plain NORMAL, StartGrace 15)", H.heat == 1 and H.chaseD.MissionStage == 0 and H.chaseD.StartGrace == 15 and H.chaseName == "Normal")
		r = talk(H, "vale")
		check("deliver: talking from afar in the chase -> refused", r.ok == false)
		driveThrough(H, { spot("vale") + Vector3.new(0, 0, 60) }, 80)
		check("deliver: 60 studs off Ms. Vale: still chased, still on", H.heat == 1 and H.attrs.MissionChase == true and lastEvent(H, "arrived") == nil)
		driveThrough(H, { spot("vale") + Vector3.new(0, 0, 20) }, 80)
		local ai = eventIndex(H, "arrived")
		local endH = lastEnd(H)
		check("deliver: arriving at Ms. Vale (in the car's talk range) ends the chase first, then 'arrived'", ai > 0 and endH and endH.why == "mission" and endH.ev < ai
			and H.heat == 0 and H.attrs.MissionChase == nil and H.attrs.MissionEnds == nil and H.attrs.MissionId == "highsociety")
		advance(200)
		MS:tick()
		check("deliver: arrived: the time limit stopped (200 s later still on)", H.attrs.MissionId == "highsociety")
		cash0 = profiles[H].cash
		r = talk(H, "vale")
		check("deliver: talking to her -> vale_invite, done, +2500", r.convo == "vale_invite" and r.done and profiles[H].cash - cash0 == 2500, r.convo)
		-- KEY RUN: Kenji's key to Margo, timed
		local K = newPlayer("K", seedBefore("keyrun"))
		r = take(K, "keyrun")
		check("deliver: Kenji (SPARE KEY's target) gives KEY RUN, 1500, 120 s, stage 2 cops", r.offer == "keyrun" and r.reward == 1500 and r.time == 120
			and K.attrs.MissionStage == 2 and K.attrs.MissionTarget == "margo", r.offer)
		move(K, K.carPart.Position, 0.7)
		advance(121)
		MS:tick()
		check("deliver: not at Margo in 120 s -> TIME'S UP, the chase ended (no fine)", K.attrs.MissionId == nil and lastEvent(K, "fail") and lastEvent(K, "fail").data.reason == "time"
			and K.heat == 0 and lastEnd(K).why == "mission")
		-- death ends it too
		local Dd = newPlayer("Dd", seedBefore("keyrun"))
		take(Dd, "keyrun")
		move(Dd, Dd.carPart.Position, 0.7)
		Dd.hum.Died:Fire()
		check("deliver: death -> failed (died), the chase ended", Dd.attrs.MissionId == nil and lastEvent(Dd, "fail").data.reason == "died" and Dd.heat == 0)
		-- a mission without a chase never sets the chase attributes
		local N = newPlayer("N")
		take(N, "firstflight")
		move(N, N.carPart.Position, 1)
		check("no chase: FIRST FLIGHT never sets MissionChase, never starts a chase", N.attrs.MissionChase == nil and N.heat == 0)
		-- the chase can't start (a cooldown): it waits, then starts
		local W = newPlayer("W", seedBefore("losethem"))
		W.cooldownUntil = T.clock + 5
		take(W, "losethem")
		move(W, W.carPart.Position, 1)
		check("start: a ChaseService cooldown -> it waits", W.heat == 0 and W.attrs.MissionId == "losethem")
		for _ = 1, 50 do
			move(W, W.carPart.Position, 0.1)
		end
		check("start: ... and starts once it's over", W.heat == 1 and W.chaseD and W.chaseD.MissionChase == "losethem")
		handlers.MissionQuit(W)
		-- power: a maxed car gets the Bar's maxed row
		local Mx = newPlayer("Mx", seedBefore("losethem"))
		Mx.stats = { topSpeed = 191, handlingLevel = 5, boostLevel = 5 }
		take(Mx, "losethem")
		move(Mx, Mx.carPart.Position, 0.7)
		check("power: a maxed car (191 top, levels 5) -> the Bar's maxed row (stage 1 hold 4.6 x 1.8)", Mx.chaseD and math.abs(Mx.chaseD.PullOver.Hold - 4.6 * 1.8) < 1e-6
			and MS.debug(Mx).chase.power == 1, Mx.chaseD and Mx.chaseD.PullOver.Hold)
		handlers.MissionQuit(Mx)

		-- f: fairness (the coordinator's rule: a stock car finishes every chase quest by driving well, a maxed car
		-- comfortably). Cops' top / accel / catch-up per stage reached against the cars (Config.stats), BOOST's share
		local okCfg, GameConfig = pcall(function()
			return loaded[SharedConfigTok] -- (main's, from disk)
		end)
		local okDC, DC = pcall(function()
			return load("ReplicatedStorage/Shared/DriveConfig", fakeInst("DriveConfig", "ModuleScript")) -- (main's, from disk)
		end)
		local boostK = 1 + (okDC and DC.AChassis and DC.AChassis.Boost and DC.AChassis.Boost.TopSpeedBonus or 0.35)
		if okCfg then
			local cars = {
				{ name = "stock", stats = GameConfig.stats({}, {}) },
				{ name = "Speed 5", stats = GameConfig.stats({ Speed = 5 }, {}) },
				{ name = "Speed 5 + Hyper", stats = GameConfig.stats({ Speed = 5, Handling = 5, Boost = 5 }, { Engine = "Hyper" }) },
			}
			local fairOk, fairWhy = true, nil
			for _, id in Config.Order do
				local m = Config.Missions[id]
				if m.chase then
					local top = m.chase.to
					local parts = {}
					for _, car in cars do
						local pw = CR.power(car.stats)
						local worst = math.huge
						local rowTxt = {}
						for st = m.chase.from, top do
							local cops = CR.cops(CC, st)
							local hold = CR.holdFor(st, pw)
							local ratio = car.stats.topSpeed / cops.top
							worst = math.min(worst, ratio)
							table.insert(rowTxt, string.format("s%d %s%d cops %d top %d (catch-up %d) accel %d vs car %d / %d hold %.2f",
								st, cops.mode, cops.level, cops.units, cops.top, math.floor(cops.top * cops.catchUp + 0.5), cops.accel,
								math.floor(car.stats.topSpeed + 0.5), car.stats.accel, hold))
							-- the rule: stock car within BOOST of the fastest cops it meets, maxed car faster than them; >= 1 s to pull you out
							if car.name == "stock" and car.stats.topSpeed * boostK < cops.top then
								fairOk, fairWhy = false, id .. " stage " .. st .. " stock"
							end
							if car.name == "Speed 5 + Hyper" and car.stats.topSpeed < cops.top then
								fairOk, fairWhy = false, id .. " stage " .. st .. " maxed"
							end
							if hold < 1 then
								fairOk, fairWhy = false, id .. " stage " .. st .. " hold"
							end
						end
						table.insert(parts, string.format("%s (power %.1f): car/cop top worst %.2f", car.name, pw, worst))
						if car.name == "stock" then
							table.insert(lines, "info fair " .. id .. " stock: " .. table.concat(rowTxt, "; "))
						end
					end
					table.insert(lines, "info fair " .. id .. " stages " .. m.chase.from .. "-" .. top .. " every " .. m.chase.every .. " s: " .. table.concat(parts, ", "))
				end
			end
			check("fair: stock car within BOOST (x" .. boostK .. ") of every stage's cops, maxed car faster than them, >= 1 s to pull out", fairOk, fairWhy)
		else
			check("fair: the game's Config loads", false, GameConfig)
		end
	end

	-- 21 one conversation (2026-11-06, the user: "if lets say you talk to someone + get a quest form them, dont make it so
	-- players have to talk twice, just do it all in 1 convo"): an arrive or a giver's thanks carries `next` = their offer
	do
		local function seedTo2(id)
			local out = {}
			for _, mid in Config.Order do
				if mid == id then
					break
				end
				table.insert(out, mid)
			end
			return out
		end
		local function arriveChain(id: string, npc: string, want: string)
			local P = newPlayer("Convo_" .. id, seedTo2(id))
			take(P, id)
			local started = P.attrs.MissionId == id
			move(P, spot(npc) + Vector3.new(0, 0, 5), 0.1) -- (a DELIVER to a person: arriving ends its chase)
			local r = talk(P, npc)
			local ev = lastEvent(P, "complete")
			check("one convo: " .. id .. " arrive at " .. npc .. " -> next = " .. want .. " (the reply keeps " .. id .. "'s clear)",
				started and r.done == true and r.mission == id and r.next ~= nil and r.next.offer == want
				and r.next.convo == Config.Missions[want].convo.offer and r.next.reward == Config.Missions[want].reward and r.next.first == true,
				r.next and r.next.offer or tostring(r.reason))
			check("one convo: " .. id .. " complete event here = " .. npc, ev ~= nil and ev.data.id == id and ev.data.here == npc, ev and ev.data.here)
			accept(P, want)
			check("one convo: " .. want .. " accepted from the same talk", P.attrs.MissionId == want, P.attrs.MissionId)
			handlers.MissionQuit(P)
			return P
		end
		arriveChain("meetnova", "nova", "cloudring")
		arriveChain("vip", "kenji", "keyrun")
		arriveChain("keyrun", "margo", "testdrive")
		arriveChain("meetboss", "boss", "getaway")
		-- a chained offer has Rules.Offer.Chained s more (both convos' lines play before its card)
		do
			local X = newPlayer("Convo_expiry", seedTo2("vip"))
			take(X, "vip")
			move(X, spot("kenji") + Vector3.new(0, 0, 5), 0.1)
			local rx = talk(X, "kenji")
			advance(Rules.Offer.Expire + Rules.Offer.Chained / 2)
			accept(X, "keyrun")
			check(("one convo: a chained offer accepted %d s after the talk (Expire %d + Chained %d)"):format(Rules.Offer.Expire + Rules.Offer.Chained / 2,
				Rules.Offer.Expire, Rules.Offer.Chained), rx.next ~= nil and X.attrs.MissionId == "keyrun", X.attrs.MissionId)
			handlers.MissionQuit(X)
			local X2 = newPlayer("Convo_expiry2", seedTo2("vip"))
			take(X2, "vip")
			move(X2, spot("kenji") + Vector3.new(0, 0, 5), 0.1)
			talk(X2, "kenji")
			advance(Rules.Offer.Expire + Rules.Offer.Chained + 1)
			accept(X2, "keyrun")
			check("one convo: ... and refused past Expire + Chained", X2.attrs.MissionId == nil, X2.attrs.MissionId)
			local X3 = newPlayer("Convo_expiry3", seedTo2("vip"))
			drive(X3, true)
			move(X3, spot("dex") + Vector3.new(0, 0, 5), 0.1)
			talk(X3, "dex")
			advance(Rules.Offer.Expire + 1)
			accept(X3, "vip")
			check("one convo: a plain offer still expires after Expire", X3.attrs.MissionId == nil, X3.attrs.MissionId)
		end
		-- the lines before a chained offer never send the player off to talk again
		do
			local bad = {}
			for id, m in Config.Missions do
				-- (a mission with its own cooldown may tell when it's back: GETAWAY's "Come back in 24 hours", user, 2026-11-06)
				for _, key in { m.convo.arrive, if m.cooldown then nil else m.convo.done } do
					for _, l in (if key then Config.Convos[key] else nil) or {} do
						local t = string.lower(l.text)
						if string.find(t, "again", 1, true) or string.find(t, "come back", 1, true) or string.find(t, "talk to me", 1, true) then
							table.insert(bad, id .. ": " .. l.text)
						end
					end
				end
			end
			check("one convo: no arrive / thanks line says to talk again or come back", #bad == 0, table.concat(bad, " | "))
		end
		-- thanks on return
		local Y = newPlayer("Convo_yard", seedTo2("yard"))
		take(Y, "yard")
		local pts = PLACES.Courses.course_yard.points
		move(Y, pts[1] - Vector3.new(0, 0, 30), 0.1) -- (to the course: a jump the judge ignores)
		move(Y, pts[1] - Vector3.new(0, 0, 30), 0.1)
		driveThrough(Y, pts, 60)
		local ce = lastEvent(Y, "complete")
		check("one convo: CRUSHER cleared on the course -> complete here nil (the client may auto-ping RAY)", ce and ce.data.id == "yard" and ce.data.here == nil,
			ce and ce.data.id)
		move(Y, spot("ray") + Vector3.new(0, 0, 5), 0.1)
		local ry = talk(Y, "ray")
		check("one convo: back at RAY -> his thanks (cleared yard) + next = LOSE THEM", ry.cleared == "yard" and ry.convo == Config.Missions.yard.convo.done
			and ry.next ~= nil and ry.next.offer == "losethem", ry.next and ry.next.offer or ry.convo)
		accept(Y, "losethem")
		check("one convo: LOSE THEM accepted from the thanks talk", Y.attrs.MissionId == "losethem", Y.attrs.MissionId)
		handlers.MissionQuit(Y)
		local D = newPlayer("Convo_testdrive", seedTo2("testdrive"))
		take(D, "testdrive")
		move(D, PLACES.Zones.zone_penthouse.cf.Position, 0.1)
		check("one convo: TEST DRIVE cleared in the zone", lastEvent(D, "complete") and lastEvent(D, "complete").data.id == "testdrive")
		move(D, spot("margo") + Vector3.new(0, 0, 5), 0.1)
		local rd = talk(D, "margo")
		check("one convo: back at MARGO -> her thanks + next = THE BOSS", rd.cleared == "testdrive" and rd.next ~= nil and rd.next.offer == "meetboss",
			rd.next and rd.next.offer)
		check("one convo: talking to her again later -> the plain offer (no next, no thanks twice)", (function()
			local r2 = talk(D, "margo")
			return r2.offer == "meetboss" and r2.next == nil and r2.cleared == nil
		end)())
		-- a plain offer has no next; a stale offer id can't be accepted
		local O = newPlayer("Convo_plain", {})
		drive(O, true)
		move(O, spot("rosa") + Vector3.new(0, 0, 5), 0.1)
		local ro = talk(O, "rosa")
		check("one convo: a plain offer (ROSA's FIRST FLIGHT) -> offer, no next", ro.offer == "firstflight" and ro.next == nil, ro.offer)
		accept(O, "groceries")
		check("one convo: accepting a mission that wasn't offered -> nothing", O.attrs.MissionId == nil)
		-- thanks with nothing new on offer: no next
		local G = newPlayer("Convo_groceries", seedTo2("groceries"))
		take(G, "groceries")
		move(G, spot("rosa") + Vector3.new(0, 0, 5), 0.1)
		local rg = talk(G, "rosa") -- (arrive: ROSA's FIRST FLIGHT was cleared long ago: a repeat can be next)
		check("one convo: TIP-OFF arrive at ROSA -> next = her FIRST FLIGHT repeat when it's off cooldown (repeat share)",
			rg.done == true and (rg.next == nil or (rg.next.offer == "firstflight" and rg.next.first == false and rg.next.repeatShare ~= nil)),
			rg.next and rg.next.offer)
	end

	-- 21b the quest's ping on a course: Rules.multiPing (the client's rule; section 18 runs it in the REAL controller)
	do
		local pts = PLACES.Courses.course_firstflight.points
		local k, pos, multi = Rules.multiPing("tokens", pts, 0, false)
		check("multiPing: tokens at the start -> the first in Places order", k == "token:1" and pos == pts[1] and multi == true, k)
		k, pos, multi = Rules.multiPing("tokens", pts, 1, false)
		check("multiPing: tokens, one collected -> none (handled)", k == nil and pos == nil and multi == true)
		k, pos, multi = Rules.multiPing("tokens", pts, 0, true)
		check("multiPing: tokens, spent (a pickup rolled back) -> still none", k == nil and multi == true)
		local rp = PLACES.Courses.course_cloudring.points
		k, pos = Rules.multiPing("rings", rp, 0, false)
		check("multiPing: rings at the start -> ring 1", k == "ring:1" and pos == rp[1])
		k, pos = Rules.multiPing("rings", rp, 1, true)
		check("multiPing: rings, one passed -> none", k == nil)
		for _, kind in { "talk", "reach", "escape", "deliver" } do
			local _, _, m = Rules.multiPing(kind, {}, 0, false)
			check("multiPing: " .. kind .. " -> not a course (the client's own rule)", m == false)
		end
		local k3, p3 = Rules.multiPing("tokens", pts, 0, false, Vector3.new(1, 2, 3))
		check("multiPing: a course with an approach -> the approach, not token 1", k3 == "approach" and p3 == Vector3.new(1, 2, 3))
		k3 = Rules.multiPing("tokens", pts, 1, false, Vector3.new(1, 2, 3))
		check("multiPing: an approach course, one collected -> none", k3 == nil)
		k3, p3 = Rules.multiPing("tokens", pts, 0, false, Vector3.new(1, 2, 3), false)
		check("multiPing: an approach course, not up there yet -> the approach", k3 == "approach" and p3 == Vector3.new(1, 2, 3))
		k3, p3 = Rules.multiPing("tokens", pts, 0, false, Vector3.new(1, 2, 3), true)
		check("multiPing: an approach course, up there (approachDone) -> the first token (the first platform)", k3 == "token:1" and p3 == pts[1])
		k3 = Rules.multiPing("tokens", pts, 1, false, Vector3.new(1, 2, 3), true)
		check("multiPing: an approach course, up there, one collected -> none", k3 == nil)
		k3 = Rules.multiPing("tokens", pts, 0, true, Vector3.new(1, 2, 3), true)
		check("multiPing: an approach course, up there, spent -> none", k3 == nil)
		k3, p3 = Rules.multiPing("rings", PLACES.Courses.course_cloudring.points, 0, false, Vector3.new(1, 2, 3), true)
		check("multiPing: a ring course with an approach, up there -> ring 1", k3 == "ring:1" and p3 == PLACES.Courses.course_cloudring.points[1])
		-- the server's "start": a course's Places approach rides along (pingAt); none without one
		local seed = {}
		for _, mid in Config.Order do
			if mid == "skyline" then
				break
			end
			table.insert(seed, mid)
		end
		local Sk = newPlayer("Ping_skyline", seed)
		take(Sk, "skyline")
		local se = lastEvent(Sk, "start")
		check("approach: SKYLINE without one in Places -> no pingAt (the client falls back to token 1)", se ~= nil and se.data.id == "skyline" and se.data.pingAt == nil)
		handlers.MissionQuit(Sk)
		PLACES.Courses.course_skyline.approach = Vector3.new(404, 0.8, 200)
		MS.reloadPlaces()
		take(Sk, "skyline")
		se = lastEvent(Sk, "start")
		check("approach: SKYLINE with Places approach (404, 0.8, 200) -> pingAt carries it", se ~= nil and se.data.id == "skyline" and se.data.pingAt == Vector3.new(404, 0.8, 200))
		handlers.MissionQuit(Sk)
		PLACES.Courses.course_skyline.approach = "nope"
		MS.reloadPlaces()
		take(Sk, "skyline")
		se = lastEvent(Sk, "start")
		check("approach: a malformed approach -> dropped (no pingAt)", se ~= nil and se.data.pingAt == nil)
		handlers.MissionQuit(Sk)
		PLACES.Courses.course_skyline.approach = nil
		MS.reloadPlaces()
		take(Sk, "firstflight")
		se = lastEvent(Sk, "start")
		check("approach: FIRST FLIGHT has none", se ~= nil and se.data.id == "firstflight" and se.data.pingAt == nil)
		handlers.MissionQuit(Sk)
		do
			local okR2, R2 = pcall(load, "ReplicatedStorage/Shared/Missions/Places", PlacesTok)
			local ap = okR2 and type(R2) == "table" and R2.Courses and R2.Courses.course_skyline and R2.Courses.course_skyline.approach
			check("approach: WORLD's Places has course_skyline.approach yet? " .. tostring(ap), true)
		end
		-- Juno's lines (user: drive up the tower on the ping, then the platforms to the Sky Deck; never the name "I")
		local jl = {}
		for _, key in { "juno_offer", "juno_progress" } do
			for _, l in Config.Convos[key] or {} do
				table.insert(jl, l.text)
			end
		end
		local jOk = #jl > 0
		for _, t in jl do
			if #t > 79 or string.find(t, "tower I", 1, true) or string.find(string.lower(t), "tesla", 1, true) then
				jOk = false
			end
		end
		check("Juno's lines: the tall tower at the ping, then the platforms; none longer than 79 (the longest line in the game), no tower name",
			jOk and string.find(table.concat(jl, " "), "tall tower at your ping", 1, true) ~= nil, table.concat(jl, " | "))
		local okR, R = pcall(load, "ReplicatedStorage/Shared/Missions/Places", PlacesTok)
		local ff = okR and type(R) == "table" and R.Courses and R.Courses.course_firstflight
		local first = ff and ff.points and ff.points[1]
		local k2, p2 = Rules.multiPing("tokens", ff and ff.points or {}, 0, false)
		check("multiPing: the real FIRST FLIGHT pings its first diamond in Places order " .. tostring(first), first ~= nil and k2 == "token:1" and p2 == first)
	end

	-- the Hud hooks in main's Hud (from disk): a chase quest hides the chase panel's money rows (EARNED and FINE; stars
	-- and timer stay)
	do
		local src = srcOf("StarterPlayer/StarterPlayerScripts/UI/Hud")
		check("hud: EARNED and FINE rows hidden while MissionChase; the stars and timer rows not", string.find(src, 'ui:_put(self.earnRow, "Visible", chase and not (player and player:GetAttribute("MissionChase") == true))', 1, true) ~= nil
			and string.find(src, 'ui:_put(self.fineRow, "Visible", chase and not (player and player:GetAttribute("MissionChase") == true))', 1, true) ~= nil
			and string.find(src, 'ui:_put(self.heatRow, "Visible", chase)', 1, true) ~= nil)
	end
	spotsFolder:Destroy()
	table.insert(lines, 1, string.format("PASS %d / FAIL %d", pass, failN))
	return table.concat(lines, "\n")
end
