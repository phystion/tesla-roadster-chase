-- Admin Abuse, all servers, by code. Studio and place 0 never touch MessagingService or MemoryStore, so the real path can't run in a
-- test. This runs the REAL AdminAbuseSync, AdminAbuseService, AdminFreeze, State, Config and AdminAbuseController, from disk, on several
-- fake servers with fake MessagingService, MemoryStore, players and a fake clock, as a live server (IsStudio false, a real PlaceId), with
-- messages that can be lost, late or repeated. It proves the rules, not Roblox's services, and draws no picture: the film is a stub that
-- only says freeze and done. Edit mode, nothing in the place is touched, a whole run takes under a second. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/sync_sim.lua", true))()()            -- this code
--   ... ()({ pre = true }) -- the code with its 10 s wait, from removed\pre_no_delay\ (its film checks expect no wait, so most fail)
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/"
local EPOCH = 1793850000

local NOW_FILES = {
	AdminAbuseService = "src/ServerScriptService/Services/AdminAbuseService.luau",
	AdminAbuseSync = "src/ServerScriptService/Lib/AdminAbuseSync.luau",
	AdminFreeze = "src/ServerScriptService/Lib/AdminFreeze.luau",
	AdminFilmSet = "src/ServerScriptService/Lib/AdminFilmSet.luau",
	AdminAbuseController = "src/StarterPlayer/StarterPlayerScripts/Controllers/AdminAbuseController.luau",
	Config = "src/ReplicatedStorage/Shared/AdminAbuse/Config.luau",
	State = "src/ReplicatedStorage/Shared/AdminAbuse/State.luau",
}

-- pre: true = removed\pre_no_delay\; a folder name ("pre_round15") = the files that folder has, the rest as now
local function loadSources(pre: any)
	local out = {}
	for name, path in NOW_FILES do
		local p = if pre == true then "removed/pre_no_delay/" .. name .. ".luau" else path
		if type(pre) == "string" then
			local okAlt, text = pcall(function()
				return HS:GetAsync(BASE .. "removed/" .. pre .. "/" .. name .. ".luau", true)
			end)
			if okAlt then
				out[name] = (string.gsub(text, "\r", ""))
				continue
			end
		end
		out[name] = (string.gsub(HS:GetAsync(BASE .. p, true), "\r", ""))
	end
	return out
end

---------------------------------------------------------------------------------------------
-- Fake instances
---------------------------------------------------------------------------------------------
local Methods = {}
local Meta = {}
Meta.__index = function(t, k)
	if k == "Parent" then
		return rawget(t, "_parent")
	end
	local m = Methods[k]
	if m ~= nil then
		return m
	end
	return rawget(t, "_named")[k]
end
Meta.__newindex = function(t, k, v)
	if k == "Parent" then
		rawset(t, "_parent", v)
		if v then
			v._named[t.Name] = t
			table.insert(v._kids, t)
		end
	else
		rawset(t, k, v)
	end
end
local function newSignal()
	local s = { conns = {} }
	function s:Connect(fn)
		local c = {}
		c.fn = fn
		function c:Disconnect()
			s.conns[c] = nil
		end
		s.conns[c] = true
		return c
	end
	return s
end
local function inst(class: string, name: string?, parent: any?): any
	local o = setmetatable({ ClassName = class, Name = name or class, _attrs = {}, _sigs = {}, _kids = {}, _named = {} }, Meta) :: any
	if parent then
		o.Parent = parent
	end
	return o
end
function Methods:SetAttribute(k, v)
	if self._attrs[k] ~= v then
		self._attrs[k] = v
		local s = self._sigs[k]
		if s and self._world then
			for c in s.conns do
				self._world.task.spawn(c.fn)
			end
		end
	end
end
function Methods:GetAttribute(k)
	return self._attrs[k]
end
function Methods:GetAttributes()
	return self._attrs
end
function Methods:GetAttributeChangedSignal(k)
	self._sigs[k] = self._sigs[k] or newSignal()
	return self._sigs[k]
end
function Methods:FindFirstChild(n)
	return self._named[n]
end
function Methods:WaitForChild(n)
	local c = self._named[n]
	if not c then
		error("sim: nothing named " .. tostring(n) .. " under " .. tostring(self.Name))
	end
	return c
end
function Methods:GetChildren()
	return self._kids
end
function Methods:FindFirstChildOfClass(_)
	return nil
end
function Methods:Destroy() end

---------------------------------------------------------------------------------------------
-- The world: a clock, a queue, the services every server shares
---------------------------------------------------------------------------------------------
local function newWorld(sources)
	local W: any = {
		t = 0, q = {}, seq = 0, servers = {}, subs = {}, rows = {}, errors = {}, warns = {}, published = 0, sources = sources,
		drop = {}, dupes = false, publishFail = 0, memDownUntil = {}, latency = 0.12, biggest = 0,
	}
	function W.at(delay, fn, ...)
		W.seq += 1
		local ev = { at = W.t + math.max(0, delay), seq = W.seq, fn = fn, args = table.pack(...) }
		local lo, hi = 1, #W.q + 1
		while lo < hi do
			local mid = (lo + hi) // 2
			local m = W.q[mid]
			if m.at < ev.at or (m.at == ev.at and m.seq < ev.seq) then
				lo = mid + 1
			else
				hi = mid
			end
		end
		table.insert(W.q, lo, ev)
	end
	function W.run(untilT)
		while W.q[1] and W.q[1].at <= untilT do
			local ev = table.remove(W.q, 1)
			W.t = ev.at
			ev.fn(table.unpack(ev.args, 1, ev.args.n))
		end
		W.t = untilT
	end
	function W.resume(co, ...)
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			table.insert(W.errors, tostring(err) .. " | " .. debug.traceback(co))
		end
	end
	W.task = {}
	function W.task.spawn(f, ...)
		local co = coroutine.create(f)
		W.resume(co, ...)
		return co
	end
	function W.task.defer(f, ...)
		W.at(0, W.task.spawn, f, ...)
	end
	function W.task.delay(d, f, ...)
		W.at(d or 0, W.task.spawn, f, ...)
	end
	function W.task.wait(d)
		local co = coroutine.running()
		W.at(d or 0.03, W.resume, co)
		coroutine.yield()
		return d or 0.03
	end
	return W
end

---------------------------------------------------------------------------------------------
-- A server
---------------------------------------------------------------------------------------------
local function newServer(W: any, name: string, opts: any?)
	opts = opts or {}
	local S: any = { name = name, skew = opts.skew or 0, clients = {}, mods = {}, W = W, on = {}, list = {} }
	local function now()
		return EPOCH + W.t + S.skew
	end
	S.now = now
	local RS = inst("ReplicatedStorage")
	RS._world = W
	local Shared = inst("Folder", "Shared", RS)
	local AA = inst("Folder", "AdminAbuse", Shared)
	inst("ModuleScript", "Net", Shared)
	inst("ModuleScript", "ProgressConfig", Shared)
	inst("ModuleScript", "Config", AA)
	inst("ModuleScript", "State", AA)
	inst("ModuleScript", "CineDirector", AA)
	inst("ModuleScript", "RunMusic", AA)
	local SSS = inst("ServerScriptService")
	local Services = inst("Folder", "Services", SSS)
	local Lib = inst("Folder", "Lib", SSS)
	local serviceM = inst("ModuleScript", "AdminAbuseService", Services)
	inst("ModuleScript", "DataService", Services) -- (the game's, as far as MY CASH uses it: S.data below)
	inst("ModuleScript", "AdminAbuseSync", Lib)
	inst("ModuleScript", "AdminFreeze", Lib)
	inst("ModuleScript", "AdminFilmSet", Lib)
	inst("ModuleScript", "AdminRun", Lib)
	-- the run itself is checked on its own (tools/reward_run_sim.lua): here, which servers start and stop it, and when
	local run: any = { started = {}, stops = 0, joins = 0, readyBy = {}, cur = nil }
	function run.bind() end
	function run.start(id, untilT)
		if run.cur ~= id then
			run.cur = id
			table.insert(run.started, { id = id, untilT = untilT, at = now() })
		end
	end
	function run.stop()
		run.cur = nil
		run.stops += 1
	end
	function run.active()
		return run.cur ~= nil
	end
	function run.id()
		return run.cur
	end
	function run.join()
		run.joins += 1
	end
	function run.leave() end
	function run.joinAll()
		run.joinedAll = (run.joinedAll or 0) + 1
	end
	function run.ready(p, on)
		run.readyBy[p] = on
	end
	S.mods.AdminRun = run
	S.Run = run
	S.RS = RS

	local heartbeat = newSignal()
	local function beat()
		for c in heartbeat.conns do
			W.task.spawn(c.fn, 0.25)
		end
		W.at(0.25, beat)
	end
	W.at(0.25, beat)

	local Players: any = { PlayerAdded = newSignal(), PlayerRemoving = newSignal() }
	function Players:GetPlayers()
		return table.clone(S.list)
	end
	S.Players = Players

	local Messaging = {}
	function Messaging:SubscribeAsync(_topic, cb)
		W.task.wait(0.05)
		table.insert(W.subs, { server = S, cb = cb })
		return {}
	end
	function Messaging:PublishAsync(_topic, msg)
		W.task.wait(0.02)
		if W.publishFail > 0 then
			W.publishFail -= 1
			error("fake: the publish failed")
		end
		local encoded = HS:JSONEncode(msg)
		W.biggest = math.max(W.biggest, #encoded)
		if #encoded > 1024 then
			error("fake: message over 1 kB")
		end
		W.published += 1
		for _, sub in W.subs do
			if not W.drop[sub.server.name] then
				local function deliver()
					W.task.spawn(sub.cb, { Data = HS:JSONDecode(encoded), Sent = now() })
				end
				W.at(W.latency, deliver)
				if W.dupes then
					W.at(W.latency + 0.5, deliver)
				end
			end
		end
	end
	local Memory = {}
	function Memory:GetHashMap(_name)
		local map = {}
		local function down()
			return W.t < (W.memDownUntil[name] or 0) or W.t < (W.memDownUntil.all or 0)
		end
		function map:GetAsync(key)
			W.task.wait(0.03)
			if down() then
				error("fake: memory store is down")
			end
			local v = W.rows[key]
			return if v then HS:JSONDecode(v) else nil
		end
		function map:UpdateAsync(key, fn, _ttl)
			W.task.wait(W.memWriteDelay or 0.03)
			if down() then
				error("fake: memory store is down")
			end
			local old = W.rows[key]
			local new = fn(if old then HS:JSONDecode(old) else nil)
			if new ~= nil then
				W.rows[key] = HS:JSONEncode(new)
			end
			return new
		end
		return map
	end
	local Text = {}
	function Text:FilterStringAsync(value, _id)
		if not utf8.len(value) then
			error("fake: the filter refuses broken text")
		end
		return { GetNonChatStringForBroadcastAsync = function()
			return value
		end }
	end
	-- Roblox's record of each account (UserService, 11-07: the verified badge when Player.HasVerifiedBadge reads false): W.badges[id] = true has
	-- the badge; W.usersDown = true makes every lookup fail
	local Users = {}
	function Users:GetUserInfosByUserIdsAsync(ids)
		W.task.wait(0.05)
		W.userLookups = (W.userLookups or 0) + 1
		if W.usersDown then
			error("fake: the users service is down")
		end
		local out = {}
		for _, id in ids do
			table.insert(out, { Id = id, Username = "user" .. id, DisplayName = "user" .. id, HasVerifiedBadge = (W.badges or {})[id] == true })
		end
		return out
	end
	local RunService = { Heartbeat = heartbeat }
	function RunService:IsStudio()
		return opts.studio == true
	end
	local dummy = {}
	local services = {
		Players = Players, ReplicatedStorage = RS, RunService = RunService, HttpService = HS, MessagingService = Messaging,
		MemoryStoreService = Memory, TextService = Text, CollectionService = dummy, ServerScriptService = SSS, UserService = Users,
	}
	-- (the live game's place and game ids unless opts.placeId / opts.gameId say otherwise: the [TEST] game's ids open the panel to everyone)
	S.game = { PlaceId = opts.placeId or (if opts.studio then 0 else 122379697375766), GameId = opts.gameId or (if opts.studio then 0 else 10772217708), JobId = name, GetService = function(_, n)
		return services[n] or error("sim: no service " .. tostring(n))
	end }
	local workspaceFake: any = {}
	function workspaceFake:GetServerTimeNow()
		return now()
	end
	function workspaceFake:FindFirstChild(_)
		return nil
	end
	S.workspace = workspaceFake

	function S.baseEnv(extra)
		local env = {
			game = S.game, workspace = S.workspace, task = W.task,
			os = { time = function() return math.floor(now()) end, clock = function() return W.t end, date = os.date },
			DateTime = { now = function() return { UnixTimestampMillis = math.floor(now() * 1000) } end },
			Instance = { new = function(c)
				local o = inst(c)
				o._world = W
				return o
			end },
			warn = function(...)
				table.insert(W.warns, S.name .. ": " .. table.concat(table.pack(tostring((...))), " "))
			end,
			print = function(...) end,
		}
		for k, v in extra do
			env[k] = v
		end
		return setmetatable(env, { __index = getfenv(0) })
	end

	-- the server's Net and modules
	local netServer = {
		on = function(n, fn)
			S.on[n] = fn
		end,
		fireAll = function(n, ...)
			for _, c in S.clients do
				if c.listen[n] then
					W.task.spawn(c.listen[n], ...)
				end
			end
		end,
	}
	local function req(m)
		local n = m.Name
		if S.mods[n] ~= nil then
			return S.mods[n]
		end
		local out
		if n == "Net" then
			out = netServer
		elseif n == "DataService" then
			out = S.data
		elseif n == "ProgressConfig" then
			out = { EventRsvp = { id = "7977781329217585726" } }
		else
			local src = W.sources[n] or error("sim: no source " .. n)
			local chunk = assert(loadstring(src, "=" .. n))
			setfenv(chunk, S.baseEnv({ script = m, require = req }))
			out = chunk()
		end
		S.mods[n] = out
		return out
	end
	-- the game's DataService as far as MY CASH uses it: each player's cash, a credit, a spend
	S.cash = {}
	S.data = {
		get = function(_, p)
			return { cash = S.cash[p] or 0 }
		end,
		addCash = function(_, p, n)
			S.cash[p] = (S.cash[p] or 0) + n
		end,
		spendCash = function(_, p, n)
			if (S.cash[p] or 0) < n then
				return false
			end
			S.cash[p] -= n
			return true
		end,
	}
	S.Service = req(serviceM)
	S.Freeze = S.mods.AdminFreeze
	S.Config = S.mods.Config
	S.Service:Init()
	S.Service:Start()
	table.insert(W.servers, S)

	-- A player and their client: the real controller, a stub film
	function S.join(pname: string, popts: any?)
		popts = popts or {}
		local p = inst("Player", pname)
		p._world = W
		p.UserId = popts.id or (1000 + #S.list)
		p.DisplayName = pname
		rawset(p, "_parent", Players) -- (AdminFreeze lets go of a player with no Parent: one who left)
		p:SetAttribute("ClientMode", popts.mode or "Driving")
		if popts.tutorial then
			p:SetAttribute("TutorialActive", true)
		end
		table.insert(S.list, p)
		for c in Players.PlayerAdded.conns do
			W.task.spawn(c.fn, p)
		end
		local cl: any = { player = p, name = pname, listen = {}, films = {}, banners = {}, prompts = 0 }
		cl.net = {
			send = function(n, ...)
				if S.on[n] then
					W.task.spawn(S.on[n], p, ...)
				end
			end,
			listen = function(n, fn)
				cl.listen[n] = fn
			end,
		}
		local PS = inst("Folder", "PlayerScripts", p)
		local UI = inst("Folder", "UI", PS)
		inst("ModuleScript", "AdminBanner", UI)
		inst("ModuleScript", "AdminAbusePanel", UI)
		inst("ModuleScript", "AdminRunBar", UI)
		local Ctl = inst("Folder", "Controllers", PS)
		local ctlM = inst("ModuleScript", "AdminAbuseController", Ctl)
		local cmods: any = {}
		local Director = {}
		function Director.new(o)
			local d: any = { id = o.id, start = o.start, onDone = o.onDone }
			-- as the real one: the screen goes black (0.9 s), held from then, black until built, then the film from its first frame
			function d.run(self)
				table.insert(cl.films, self)
				self.beganAt = W.t
				local from = now()
				local closed = from + S.Config.Cine.FadeBlack
				while not self.stopped and now() < closed do
					W.task.wait(0.05)
				end
				if not self.stopped then
					cl.net.send("AdminCine", "freeze", self.id)
				end
				local first = from + math.max(S.Config.Cine.FadeBlack, popts.prepare or 2.5)
				while not self.stopped and now() < first + S.Config.Cine.Length do
					W.task.wait(0.05)
				end
				self.whole = not self.stopped
				self.endedAt = now()
				cl.net.send("AdminCine", "done", self.id)
				if self.onDone then
					self.onDone()
				end
			end
			function d.stop(self)
				self.stopped = true
			end
			function d.restore(_self) end
			return d
		end
		local social = {}
		function social:GetEventRsvpStatusAsync(_id)
			return Enum.RsvpStatus.None
		end
		function social:PromptRsvpToEventAsync(_id)
			cl.prompts += 1
		end
		local clientPlayers = { LocalPlayer = p }
		local clientBeat = newSignal()
		local function cbeat()
			for c in clientBeat.conns do
				W.task.spawn(c.fn, 0.25)
			end
			W.at(0.25, cbeat)
		end
		W.at(0.25, cbeat)
		local clientServices = {
			Players = clientPlayers, ReplicatedStorage = RS, RunService = { Heartbeat = clientBeat }, SocialService = social,
		}
		local clientGame = { GetService = function(_, n)
			return clientServices[n] or error("sim: no client service " .. tostring(n))
		end }
		local function creq(m)
			local n = m.Name
			if cmods[n] ~= nil then
				return cmods[n]
			end
			local out
			if n == "Net" then
				out = cl.net
			elseif n == "CineDirector" then
				out = Director
			elseif n == "AdminBanner" then
				out = {
					announce = function(_id, by, text, verified)
						table.insert(cl.banners, { by = by, text = text, at = W.t, verified = verified })
					end,
					step = function() end,
				}
			elseif n == "AdminAbusePanel" then
				out = { mount = function() end }
			elseif n == "RunMusic" then
				-- (the run's music: heard only in a real client; its own rules in tools/run_music_sim.lua)
				cl.music = { starts = 0, stops = 0, steps = 0 }
				out = {
					start = function() cl.music.starts += 1 end, stop = function() cl.music.stops += 1 end, step = function() cl.music.steps += 1 end,
				}
			elseif n == "AdminRunBar" then
				-- (the run's bar: drawn only in a real client)
				cl.runBar = { shows = 0 }
				out = {
					show = function() cl.runBar.shows += 1 end, hide = function() end, set = function() end, step = function() end,
					toast = function() end, shown = function() return false end,
				}
			else
				local chunk = assert(loadstring(W.sources[n] or error("sim: no source " .. n), "=client " .. n))
				setfenv(chunk, S.baseEnv({ game = clientGame, script = m, require = creq }))
				out = chunk()
			end
			cmods[n] = out
			return out
		end
		cl.Controller = creq(ctlM)
		cl.Controller:Init()
		W.task.spawn(function()
			cl.Controller:Start()
		end)
		table.insert(S.clients, cl)
		return cl
	end
	-- the admin's panel press
	function S.press(cl: any, ...)
		cl.net.send("AdminAbuse", ...)
	end
	function S.attr(k)
		return RS:FindFirstChild("AdminAbuseState"):GetAttribute(k)
	end
	return S
end

---------------------------------------------------------------------------------------------
-- Checks
---------------------------------------------------------------------------------------------
return function(opts: any?)
	opts = opts or {}
	local sources = loadSources(opts.pre)
	local fails, oks = {}, 0
	local notes = {}
	local current = ""
	local function ok(cond: any, label: string, detail: any?)
		if cond then
			oks += 1
		else
			table.insert(fails, current .. ": " .. label .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
		end
	end
	local function note(s)
		table.insert(notes, current .. ": " .. s)
	end
	local function fmt(x)
		return if type(x) == "number" then string.format("%.2f", x) else tostring(x)
	end
	local ADMIN = 79943553
	local LENGTH = tonumber(string.match(sources.Config, "Length = ([%d%.]+)")) :: number
	local PREPARE = 2.5 -- the stub film's build time, what a PC takes

	local function three(extra)
		local W = newWorld(sources)
		for k, v in extra or {} do
			W[k] = v
		end
		local A, B, C = newServer(W, "A"), newServer(W, "B"), newServer(W, "C")
		local admin = A.join("admin", { id = ADMIN })
		local a2 = A.join("a2")
		local b1, b2, b3 = B.join("b1"), B.join("b2", { tutorial = true }), B.join("b3", { mode = "Menu" })
		local c1 = C.join("c1", { mode = "OnFoot" })
		W.run(1)
		return W, A, B, C, admin, a2, b1, b2, b3, c1
	end
	local function checkErrors(W)
		ok(#W.errors == 0, "no script errors", W.errors[1])
	end
	-- seconds of sim time after T that a film began on this client (nil = none)
	local function beganAfter(cl, T)
		local d = cl.films[1]
		return if d then d.beganAt - T else nil
	end

	-- The user's own press: PLAY while still in the tutorial, and no wait
	current = "pressed in the tutorial"
	do
		local W = newWorld(sources)
		local A = newServer(W, "A")
		local admin = A.join("admin", { id = ADMIN, tutorial = true })
		local other = A.join("other", { tutorial = true })
		local out = A.join("out")
		W.run(1)
		A.press(admin, "cine", "play")
		W.run(1.1)
		ok(#admin.films == 1, "whoever pressed gets the film, at once", "skipped: " .. tostring(admin.Controller.last.cineSkipped))
		ok(#other.films == 0, "another player in the tutorial isn't pulled out")
		ok(#out.films == 1, "a player in the world gets it, at once")
		W.run(1 + 1.2)
		ok(A.Freeze.state(admin.player) and A.Freeze.state(admin.player).full == true, "the presser is held once the screen has gone black")
		ok(A.Freeze.state(other.player) == nil, "the tutorial player isn't held")
		W.run(1 + PREPARE + LENGTH + 1)
		ok(admin.films[1] and admin.films[1].whole == true, "the whole film")
		ok(A.Freeze.state(admin.player) == nil, "let go when it's done")
		W.run(1 + LENGTH + 36)
		ok(A.attr("CineId") == "", "over by itself")
		checkErrors(W)
	end

	-- The run: every server starts it with the film (one id), STOP ends it on every server, START runs one without a film
	current = "the run on every server"
	do
		local W, A, B, C, admin = three()
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 2)
		local id = A.attr("CineId")
		local all = true
		for _, S in { A, B, C } do
			local s = S.Run.started[1]
			all = all and s ~= nil and s.id == id and S.Run.cur == id
		end
		ok(all, "started with the film, one id on all three")
		local s = A.Run.started[1]
		ok(s and math.abs(s.untilT - (s.at + A.Config.Run.Window)) < 1, "for the hour from PLAY", s and (s.untilT - s.at))
		W.run(T + 3)
		A.press(admin, "run", "stop")
		W.run(T + 12)
		ok(A.Run.cur == nil and B.Run.cur == nil and C.Run.cur == nil, "STOP ends it on every server")
		A.press(admin, "run", "start")
		W.run(T + 22)
		local again = true
		for _, S in { A, B, C } do
			again = again and S.Run.cur ~= nil and S.Run.cur ~= id
		end
		ok(again, "START runs one without a film, on every server")
		checkErrors(W)
	end

	-- The run's music on a client: on with the run's bar, off when they're caught (the server takes them out of the run), not in the garage
	current = "the run's music"
	do
		local W, _, _, _, _, a2 = three()
		local T = W.t
		ok(a2.music and a2.music.starts == 0 and a2.music.steps > 0, "quiet before the run, stepped every frame", a2.music and a2.music.steps)
		a2.player:SetAttribute("AdminRun", true)
		W.run(T + 0.6)
		ok(a2.music.starts == 1 and a2.runBar and a2.runBar.shows == 1, "on with the run's bar", a2.music.starts)
		W.run(T + 3)
		ok(a2.music.starts == 1 and a2.music.stops == 0, "on while the run lasts")
		a2.player:SetAttribute("AdminRun", nil)
		W.run(T + 3.6)
		ok(a2.music.stops == 1, "off when they're caught", a2.music.stops)
		a2.player:SetAttribute("ClientMode", "Garage")
		a2.player:SetAttribute("AdminRun", true)
		W.run(T + 4.2)
		ok(a2.music.starts == 1, "not in the garage")
		a2.player:SetAttribute("ClientMode", "Driving")
		W.run(T + 4.8)
		ok(a2.music.starts == 2, "back in the world, on again", a2.music.starts)
		checkErrors(W)
	end

	-- Three servers, everything works
	current = "three servers"
	do
		local W, A, B, C, admin, a2, b1, b2, b3, c1 = three()
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 1)
		ok(B.attr("CineId") == A.attr("CineId") and C.attr("CineId") == A.attr("CineId"), "one film id")
		for _, cl in { admin, a2, b1, c1 } do
			local at = beganAfter(cl, T)
			ok(at and at < 0.5, cl.name .. " starts within half a second of the press", at)
		end
		ok(#b2.films == 0 and #b3.films == 0, "tutorial and menu players on another server skip")
		W.run(T + 2)
		ok(B.Freeze.state(b1.player) and B.Freeze.state(b1.player).full, "held on the other server too")
		ok(B.Freeze.state(b2.player) == nil and B.Freeze.state(b3.player) == nil, "those who skipped aren't held")
		W.run(T + PREPARE + LENGTH + 1)
		for _, cl in { admin, a2, b1, c1 } do
			ok(cl.films[1] and cl.films[1].whole == true, cl.name .. " sees it whole")
		end
		ok(B.Freeze.state(b1.player) == nil, "let go when it's done")
		A.press(admin, "cine", "play")
		W.run(W.t + 1)
		ok(#b1.films == 2, "PLAY works again straight after the film")
		checkErrors(W)
	end

	-- A slow phone: black for longer, then the whole film from its first shot
	current = "slow device"
	do
		local W = newWorld(sources)
		local A, B = newServer(W, "A"), newServer(W, "B")
		local admin = A.join("admin", { id = ADMIN })
		local slow = B.join("slow", { prepare = 20 })
		W.run(1)
		A.press(admin, "cine", "play")
		W.run(1 + 2)
		ok(B.Freeze.state(slow.player) and B.Freeze.state(slow.player).full, "held behind its bars while it builds")
		W.run(1 + 20 + LENGTH + 1)
		ok(slow.films[1] and slow.films[1].whole == true, "no shot missed", (slow.films[1] or {}).whole)
		ok(B.Freeze.state(slow.player) == nil, "let go when it's done")
		checkErrors(W)
	end

	-- Being arrested as PLAY is pressed
	current = "being arrested"
	do
		local W, A, _, _, admin, a2 = three()
		a2.player:SetAttribute("Arrest", 0.5)
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 3)
		ok(#a2.films == 0, "the arrest ends first")
		ok(#admin.films == 1, "nobody else waits")
		ok(A.Freeze.state(a2.player) ~= nil, "no new arrest from here on")
		a2.player:SetAttribute("Arrest", nil)
		W.run(T + 3.3)
		ok(#a2.films == 1, "then the film, at once")
		checkErrors(W)
	end
	current = "an arrest that never ends"
	do
		local W, A, _, _, admin, a2 = three()
		a2.player:SetAttribute("Cuffed", -1)
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 9)
		ok(#a2.films == 1, "it doesn't wait for ever")
		checkErrors(W)
	end

	-- Clocks a little apart
	current = "clocks apart"
	do
		local W = newWorld(sources)
		local A, B, C = newServer(W, "A"), newServer(W, "B", { skew = 0.3 }), newServer(W, "C", { skew = -0.3 })
		local admin, b1, c1 = A.join("admin", { id = ADMIN }), B.join("b1"), C.join("c1")
		W.run(1)
		A.press(admin, "cine", "play")
		W.run(2)
		ok(#admin.films == 1 and #b1.films == 1 and #c1.films == 1, "everyone gets it")
		checkErrors(W)
	end

	-- The message to B is lost: the row brings it, B plays that far behind, whole
	current = "message lost"
	do
		local W, A, B, C, admin, _, b1, _, _, c1 = three()
		W.drop.B = true
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 0.5)
		ok(C.attr("CineId") ~= "", "C by message")
		ok(#c1.films == 1, "c1 at once")
		ok(#b1.films == 0, "B hasn't heard yet")
		W.run(T + 7)
		local at = beganAfter(b1, T)
		note("B's film began " .. fmt(at) .. " s after the press")
		ok(at and at <= 6.5, "B hears from the row within 6.5 s", at)
		W.run(T + 7 + PREPARE + LENGTH + 1)
		ok(b1.films[1] and b1.films[1].whole == true, "b1 sees it whole")
		checkErrors(W)
	end

	-- B misses the message and can't read the row for a while: late, whole
	current = "heard late"
	do
		local W, _, B, _, admin, _, b1 = three()
		local A = W.servers[1]
		W.drop.B = true
		W.memDownUntil.B = W.t + 12.5
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 30)
		local at = beganAfter(b1, T)
		note("B's film began " .. fmt(at) .. " s after the press")
		ok(B.attr("CineId") ~= "" and at and at > 12, "B plays it, behind the others", at)
		W.run(T + 30 + PREPARE + LENGTH)
		ok(b1.films[1] and b1.films[1].whole == true, "b1 sees it whole")
		ok(B.Freeze.state(b1.player) == nil, "let go")
		W.run(T + 30 + LENGTH + 36)
		ok(B.attr("CineId") == "", "over by itself")
		checkErrors(W)
	end

	-- Both services down for most of a minute: past the window it isn't played, and nothing breaks
	current = "too late even so"
	do
		local W, A, B, _, admin, _, b1 = three()
		W.drop.B = true
		W.memDownUntil.B = W.t + 50
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 120)
		ok(#b1.films == 0, "not played past the window")
		ok(B.attr("CineId") == "", "nothing left")
		ok(B.Freeze.state(b1.player) == nil, "nobody held")
		checkErrors(W)
	end

	-- New servers: opened since the press, no film
	current = "new servers"
	do
		local W, A, _, _, admin = three()
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 3)
		local D = newServer(W, "D")
		local d1 = D.join("d1")
		W.run(T + 20)
		local F = newServer(W, "F")
		local f1 = F.join("f1")
		W.run(T + 30)
		ok(#d1.films == 0 and D.attr("CineId") == "", "opened 3 s after: no film")
		ok(#f1.films == 0 and F.attr("CineId") == "", "opened mid film: no film")
		checkErrors(W)
	end

	-- Someone joining while it plays
	current = "joined mid film"
	do
		local W, A, _, _, admin = three()
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 20)
		local late = A.join("late")
		W.run(T + 30)
		ok(#late.films == 0, "no film part way through")
		ok(A.Freeze.state(late.player) == nil, "not held")
		checkErrors(W)
	end

	-- A Studio test: place 0, the loopback stands in for both services
	current = "Studio test"
	do
		local W = newWorld(sources)
		W.publishFail = 1000 -- (anything that touched the real path would show)
		W.memDownUntil.all = 1e9
		local A = newServer(W, "A", { studio = true })
		local admin = A.join("admin", { id = ADMIN, tutorial = true })
		W.run(1)
		A.press(admin, "cine", "play")
		W.run(1.1)
		ok(#admin.films == 1, "PLAY in the tutorial: the film, at once", "skipped: " .. tostring(admin.Controller.last.cineSkipped))
		W.run(3)
		ok(A.Freeze.state(admin.player) and A.Freeze.state(admin.player).full, "held")
		A.press(admin, "cine", "stop")
		W.run(4)
		ok((admin.films[1] or {}).stopped == true and A.attr("CineId") == "", "STOP ends it")
		ok(A.Freeze.state(admin.player) == nil, "let go")
		A.press(admin, "cine", "play")
		W.run(5)
		ok(#admin.films == 2, "PLAY again straight after")
		A.press(admin, "message", "hello")
		W.run(6)
		ok(#admin.banners == 1, "a message shows once")
		ok(#W.warns == 0, "nothing tried the real services", W.warns[1])
		checkErrors(W)
	end

	-- STOP
	current = "STOP"
	do
		local W, A, B, C, admin, _, b1, _, _, c1 = three()
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 15)
		A.press(admin, "cine", "stop")
		W.run(T + 15.5)
		ok(A.attr("CineId") == "" and B.attr("CineId") == "" and C.attr("CineId") == "", "off everywhere")
		W.run(T + 16)
		ok((b1.films[1] or {}).stopped == true and (c1.films[1] or {}).stopped == true, "the clients stop")
		ok(B.Freeze.state(b1.player) == nil and C.Freeze.state(c1.player) == nil, "let go")
		A.press(admin, "cine", "play")
		W.run(T + 17)
		ok(#b1.films == 2, "PLAY works straight after a STOP")
		checkErrors(W)
	end
	current = "STOP lost on C"
	do
		local W, A, _, C, admin, _, _, _, _, c1 = three()
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 15)
		W.drop.C = true
		A.press(admin, "cine", "stop")
		local heard = nil
		for i = 1, 200 do
			W.run(T + 15 + i * 0.05)
			if C.attr("CineId") == "" then
				heard = W.t - T - 15
				break
			end
		end
		note("C stopped " .. fmt(heard) .. " s after the press")
		ok(heard and heard <= 6.5, "C stops from the row within 6.5 s", heard)
		W.run(W.t + 1)
		ok((c1.films[1] or {}).stopped == true, "c1 stops")
		checkErrors(W)
	end
	current = "stopped before it reached C"
	do
		local W, A, _, C, admin, _, _, _, _, c1 = three()
		W.drop.C = true
		W.memDownUntil.C = W.t + 3
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 1)
		A.press(admin, "cine", "stop")
		W.run(T + 30)
		ok(C.attr("CineId") == "", "C doesn't start a stopped film")
		ok(#c1.films == 0, "c1 never had it")
		checkErrors(W)
	end

	-- Messages repeated, delivered twice, old rows read again much later
	current = "repeats and old rows"
	do
		local W, A, _, _, admin, _, b1 = three({ dupes = true })
		local T = W.t
		A.press(admin, "message", "first")
		W.run(T + 1)
		A.press(admin, "cine", "play")
		W.run(T + 3)
		ok(#b1.films == 1, "a film heard twice plays once", #b1.films)
		ok(#b1.banners == 1, "a message heard twice shows once", #b1.banners)
		W.run(T + 90)
		A.press(admin, "boost", 2, 1, 0)
		W.run(T + 95)
		-- (11-06: a boost says so through the message system, "x2 Cash for 1 min activated!": user, "for 2x cash -make it use the message system")
		local last = b1.banners[#b1.banners]
		ok(#b1.banners == 2 and last and last.text == "x2 Cash for 1 min activated!", "a boost's own message, once", last and last.text)
		W.run(T + 1100) -- past 900 s the ids are forgotten and the rows read as new
		ok(#b1.films == 1, "no old film comes back", #b1.films)
		ok(#b1.banners == 2, "no old message comes back", #b1.banners)
		checkErrors(W)
	end

	-- Two admins press at once on two servers
	current = "two presses at once"
	do
		local W = newWorld(sources)
		local A, B, C = newServer(W, "A"), newServer(W, "B"), newServer(W, "C")
		local a, b, c = A.join("a", { id = ADMIN }), B.join("b", { id = ADMIN }), C.join("c")
		W.run(1)
		A.press(a, "cine", "play")
		B.press(b, "cine", "play")
		W.run(3)
		ok(#a.films == 1, "A one film", #a.films)
		ok(#b.films == 1, "B one film", #b.films)
		ok(#c.films == 1, "C one film", #c.films)
		W.run(14)
		ok(#a.films == 1 and #b.films == 1 and #c.films == 1, "still one each")
		-- (11-07, the all-servers check) the newer press's run on every server, so a run finished on one server is finished on all
		ok(A.Run.cur ~= nil and A.Run.cur == B.Run.cur and B.Run.cur == C.Run.cur, "one run, the same on every server", tostring(A.Run.cur) .. " / " .. tostring(B.Run.cur) .. " / " .. tostring(C.Run.cur))
		W.run(1 + LENGTH + 36)
		ok(A.attr("CineId") == "" and B.attr("CineId") == "" and C.attr("CineId") == "", "over everywhere")
		checkErrors(W)
	end

	-- (11-07, the all-servers check against +1 Jump Verity's admin events) a film STOP: a server opened after it still runs the hour
	current = "a new server after a film STOP"
	do
		local W, A, B, _, admin = three()
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 10)
		local runId = A.Run.cur
		A.press(admin, "cine", "stop")
		W.run(T + 20)
		ok(runId ~= nil and A.Run.cur == runId and B.Run.cur == runId, "the run goes on where the film was stopped", tostring(B.Run.cur))
		local D = newServer(W, "D")
		local d1 = D.join("d1")
		W.run(T + 30)
		ok(D.Run.cur == runId, "a server opened after the STOP runs it too", tostring(D.Run.cur))
		ok(#d1.films == 0 and D.attr("CineId") == "", "and shows no film", #d1.films)
		checkErrors(W)
	end
	-- old rows read again (past 900 s the ids are forgotten): they never replace the run on now
	current = "old rows never replace the run"
	do
		local W, A, B, C, admin = three()
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 60)
		A.press(admin, "run", "stop")
		W.run(T + 62)
		A.press(admin, "run", "start")
		W.run(T + 70)
		local runId = A.Run.cur
		ok(runId ~= nil and B.Run.cur == runId and C.Run.cur == runId, "RUN START's run everywhere", tostring(B.Run.cur))
		-- a server opened now never saw the RUN STOP (RUN START took its place in the row): only the stamps tell it the PLAY's run is older
		local D = newServer(W, "D")
		W.run(T + 90)
		ok(D.Run.cur == runId, "a new server: the newest run, not the older PLAY's", tostring(D.Run.cur))
		local starts = { #A.Run.started, #B.Run.started, #C.Run.started, #D.Run.started }
		W.run(T + 2000) -- twice past 900 s
		ok(A.Run.cur == runId and B.Run.cur == runId and C.Run.cur == runId and D.Run.cur == runId, "still that run on every server", tostring(D.Run.cur))
		ok(#A.Run.started == starts[1] and #B.Run.started == starts[2] and #C.Run.started == starts[3] and #D.Run.started == starts[4],
			"never started again (on a server opened after RUN START it flipped every 15 minutes)", (#D.Run.started - starts[4]))
		checkErrors(W)
	end
	-- a newer PLAY while a server still shows the one before (it heard that one late): it replaces it there (it used to be dropped for good)
	current = "a later PLAY over a late film"
	do
		local W, A, B, _, admin, _, b1 = three()
		local T = W.t
		W.drop.B = true
		W.memDownUntil.B = T + 5 -- B hears the first PLAY 5 s late or more, from the row
		A.press(admin, "cine", "play")
		W.run(T + 12)
		ok(#b1.films == 1, "B plays the first late", #b1.films)
		W.drop.B = false
		W.run(T + (if A.Config.cineSeconds then A.Config.cineSeconds() else A.Config.Cine.Length) + 0.3) -- the admin's own film is over: PLAY works again there
		A.press(admin, "cine", "play")
		W.run(T + (if A.Config.cineSeconds then A.Config.cineSeconds() else A.Config.Cine.Length) + 2)
		ok(#admin.films == 2, "the admin's server plays the second", #admin.films)
		ok(#b1.films == 2 and b1.films[1].stopped == true, "B ends the late one and plays the new one", #b1.films)
		ok(B.attr("CineId") == A.attr("CineId") and B.Run.cur == A.Run.cur, "the same film and run as the admin's server", tostring(B.Run.cur))
		checkErrors(W)
	end
	-- the broadcast doesn't wait for the row's MemoryStore write
	current = "a slow row write"
	do
		local W, A, _, _, admin, _, b1 = three({ memWriteDelay = 3 })
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 1)
		ok(#b1.films == 1, "B hears PLAY at once though the row takes 3 s", #b1.films)
		checkErrors(W)
	end
	current = "the row's life"
	do
		local W = newWorld(sources)
		local A = newServer(W, "A")
		ok(A.Config.StateTtl >= A.Config.MaxCountdownSeconds + 3600, "the row outlives the longest countdown by an hour", A.Config.StateTtl)
	end

	-- PLAY pressed again
	current = "PLAY again"
	do
		local W, A, _, _, admin, _, b1 = three()
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 25)
		A.press(admin, "cine", "play")
		W.run(T + 26)
		ok(#admin.films == 1 and #b1.films == 1, "ignored while the film's up")
		W.run(T + LENGTH + 1) -- the picture's length is up
		A.press(admin, "cine", "play")
		W.run(T + LENGTH + 2)
		ok(#admin.films == 2 and #b1.films == 2, "works straight after", #admin.films)
		ok(A.attr("CineId") ~= "", "a film on")
		W.run(T + LENGTH + 37) -- the first film's own end
		ok(A.attr("CineId") ~= "" and A.Freeze.state(admin.player) and A.Freeze.state(admin.player).full, "the old film's timer doesn't end the new one")
		checkErrors(W)
	end

	-- The services failing
	current = "publish fails a few times"
	do
		local W, A, _, _, admin, _, b1 = three({ publishFail = 3 })
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 9)
		ok(#b1.films == 1, "still there", #b1.films)
		ok(W.published >= 1, "published in the end", W.published)
		checkErrors(W)
	end
	current = "messaging down"
	do
		local W, A, _, _, admin, _, b1, _, _, c1 = three({ publishFail = 1000 })
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 8)
		ok(#b1.films == 1 and #c1.films == 1, "the row carries it")
		checkErrors(W)
	end
	current = "memory store down"
	do
		local W, A, _, _, admin, _, b1 = three()
		W.memDownUntil.all = W.t + 40
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 1)
		ok(#b1.films == 1, "the message carries it")
		W.run(T + 60)
		ok(W.rows.Current ~= nil, "the row is written once it's back")
		checkErrors(W)
	end
	current = "both down, then back"
	do
		local W, A, _, _, admin, _, b1 = three({ publishFail = 1000 })
		W.memDownUntil.all = W.t + 14
		local T = W.t
		A.press(admin, "cine", "play")
		W.run(T + 26)
		note("the presser's server began at once, B " .. fmt(beganAfter(b1, T)) .. " s after the press")
		ok(#admin.films == 1 and beganAfter(admin, T) < 0.5, "the presser's server plays at once")
		ok(#b1.films == 1 and beganAfter(b1, T) > 13, "B plays it late, whole")
		checkErrors(W)
	end

	-- A message and an event prompt
	current = "message"
	do
		local W, A, _, _, admin, a2, b1, _, _, c1 = three({ badges = { [ADMIN] = true } })
		local T = W.t
		A.press(admin, "message", "hello everyone")
		W.run(T + 1)
		for _, cl in { admin, a2, b1, c1 } do
			ok(#cl.banners == 1 and cl.banners[1].text == "hello everyone", cl.name .. " sees it once")
		end
		ok(b1.banners[1].by == "admin", "with the name")
		-- Roblox's verified badge (11-07, user: "add the verified checkmark next to name in message"): the Player property reads false here (as in
		-- a Studio test), Roblox's record says Cedar_RB has one: on every server
		local allBadge = true
		for _, cl in { admin, a2, b1, c1 } do
			allBadge = allBadge and cl.banners[1].verified == true
		end
		ok(allBadge, "with Cedar_RB's verified badge, on every server", b1.banners[1].verified)
		checkErrors(W)
	end
	current = "verified badge"
	do
		local W = newWorld(sources)
		W.badges = { [ADMIN] = true }
		local T1 = newServer(W, "T1", { placeId = 128232781147140, gameId = 10772883442 })
		local admin = T1.join("admin", { id = ADMIN })
		local p = T1.join("tester")
		W.run(1)
		-- someone without one ([TEST]: everyone may send) never gets it
		T1.press(p, "message", "from a tester")
		W.run(W.t + 1)
		ok(admin.banners[1] and admin.banners[1].verified == false, "no badge on a message from someone without one", admin.banners[1] and admin.banners[1].verified)
		-- the lookup failing: no badge on that message, and it's asked again for the next (a failure isn't kept)
		W.usersDown = true
		T1.press(admin, "message", "while it's down")
		W.run(W.t + 1)
		ok(p.banners[2] and p.banners[2].verified == false, "the users service down: no badge, no error", p.banners[2] and p.banners[2].verified)
		W.usersDown = false
		T1.press(admin, "message", "and back")
		W.run(W.t + 1)
		ok(p.banners[3] and p.banners[3].verified == true, "back: the badge again", p.banners[3] and p.banners[3].verified)
		local lookups = W.userLookups or 0
		T1.press(admin, "message", "once more")
		W.run(W.t + 1)
		ok(p.banners[4] and p.banners[4].verified == true and (W.userLookups or 0) == lookups, "kept once known: no lookup for the next", (W.userLookups or 0) - lookups)
		checkErrors(W)
	end
	current = "message lost on B"
	do
		local W, A, _, _, admin, _, b1 = three()
		W.drop.B = true
		local T = W.t
		A.press(admin, "message", "still news")
		W.run(T + 8)
		ok(#b1.banners == 1, "the row brings it", #b1.banners)
		W.run(T + 40)
		ok(#b1.banners == 1, "once")
		local D = newServer(W, "D")
		local d1 = D.join("d1")
		W.run(T + 60)
		ok(#d1.banners == 0, "a server opened long after doesn't show it")
		checkErrors(W)
	end
	current = "long message"
	do
		local W, A, _, _, admin, _, b1 = three()
		local T = W.t
		A.press(admin, "message", string.rep(utf8.char(233), 120)) -- 2 bytes a letter: 160 bytes falls on a letter's edge; next, inside one
		W.run(T + 1)
		A.press(admin, "message", "x" .. string.rep(utf8.char(233), 120))
		W.run(T + 2)
		ok(#b1.banners == 2, "both go out", #b1.banners)
		for _, b in b1.banners do
			ok(utf8.len(b.text) ~= nil and #b.text <= 160, "cut on a letter's edge, 160 bytes at most", #b.text)
		end
		note("largest packet " .. W.biggest .. " bytes of 1024")
		ok(W.biggest <= 1024, "under MessagingService's limit")
		checkErrors(W)
	end
	current = "event prompt"
	do
		local W, A, _, _, admin, _, b1, _, _, c1 = three()
		local T = W.t
		A.press(admin, "rsvp")
		W.run(T + 1)
		ok(b1.prompts == 1 and c1.prompts == 1 and admin.prompts == 1, "every server's players are asked once")
		checkErrors(W)
	end
	current = "not an admin"
	do
		local W, A, B, _, _, a2, b1 = three()
		local before = W.published
		A.press(a2, "cine", "play")
		A.press(a2, "message", "hack")
		B.press(b1, "boost", 10, 60, 0)
		W.run(W.t + 2)
		ok(W.published == before and A.attr("CineId") == "" and B.attr("CashMulti") == 1, "refused on every server")
		ok(A.Service.refused == 2 and B.Service.refused == 1, "and logged", A.Service.refused)
		checkErrors(W)
	end
	-- (11-06, user: "make so players in the [TEST] game ... can use the admin panel. When this is ported to the actual game there should ABSOLUTELY
	-- no way be everyone that can use it ONLY me Cedar_rb")
	current = "[TEST] game: everyone"
	do
		local W = newWorld(sources)
		local T1 = newServer(W, "T1", { placeId = 128232781147140, gameId = 10772883442 })
		local p = T1.join("tester")
		W.run(1)
		local before = W.published
		ok(p.player:GetAttribute("AdminAbuseAdmin") == true, "a player who isn't on the list gets the panel there")
		T1.press(p, "message", "hello")
		W.run(W.t + 1) -- (Config.CommandGap: one player's commands at least 0.4 s apart)
		T1.press(p, "boost", 2, 1, 0)
		W.run(W.t + 2)
		ok(W.published > before and T1.Service.refused == 0, "and their commands go through", T1.Service.refused)
		ok(T1.attr("CashMulti") == 2, "their x2 Cash is on", T1.attr("CashMulti"))
		-- MY CASH (11-06, user: "make it so you can set cash amount in the [test] game via admin panel"): theirs set to what they typed, up and down
		ok(T1.Config.testTools(128232781147140, 10772883442), "MY CASH drawn there")
		T1.press(p, "cash", 250000)
		W.run(W.t + 1)
		ok(T1.cash[p.player] == 250000, "MY CASH sets their cash", T1.cash[p.player])
		T1.press(p, "cash", 1000)
		W.run(W.t + 1)
		ok(T1.cash[p.player] == 1000 and T1.Service.refused == 0, "and lowers it", T1.cash[p.player])
		checkErrors(W)
	end
	for _, case in {
		{ "live game: only Cedar_RB", 122379697375766, 10772217708 },
		{ "live game's place in another game: only Cedar_RB", 122379697375766, 10772883442 },
		{ "[TEST]'s place id in the live game: only Cedar_RB", 128232781147140, 10772217708 },
		{ "a local file (place 0): only Cedar_RB", 0, 0 },
		{ "some other game: only Cedar_RB", 109723797152083, 10774921249 },
	} do
		current = case[1]
		do
			local W = newWorld(sources)
			local L = newServer(W, "L", { placeId = case[2], gameId = case[3] })
			local p = L.join("player")
			local admin = L.join("admin", { id = ADMIN })
			W.run(1)
			local before = W.published
			ok(p.player:GetAttribute("AdminAbuseAdmin") ~= true and admin.player:GetAttribute("AdminAbuseAdmin") == true, "the panel: Cedar_RB yes, the other player no")
			L.press(p, "message", "hello")
			L.press(p, "boost", 10, 60, 0)
			W.run(W.t + 2)
			ok(W.published == before and L.Service.refused == 2 and L.attr("CashMulti") == 1, "the other player's commands refused", L.Service.refused)
			-- even with the live game's own ids typed into OpenToAll by mistake
			local saved = L.Config.OpenToAll
			L.Config.OpenToAll = { placeId = 122379697375766, gameId = 10772217708 }
			L.press(p, "message", "hello again")
			W.run(W.t + 2)
			L.Config.OpenToAll = saved
			if case[2] == 122379697375766 or case[3] == 10772217708 then
				ok(W.published == before and L.Service.refused == 3, "still refused with the live game's ids put in OpenToAll", L.Service.refused)
			end
			-- MY CASH: never outside [TEST], not even for Cedar_RB (user 11-06: "not in live game though the admin panel shouldnt do that")
			local refusedBefore = L.Service.refused
			L.press(admin, "cash", 999999)
			W.run(W.t + 1)
			ok(L.cash[admin.player] == nil and L.Service.refused == refusedBefore + 1, "MY CASH refused, Cedar_RB's too", L.Service.refused - refusedBefore)
			ok(not L.Config.testTools(case[2], case[3]), "and not drawn")
			if case[2] == 122379697375766 or case[3] == 10772217708 then
				local savedT = L.Config.TestTools
				L.Config.TestTools = { placeId = case[2], gameId = case[3] }
				L.press(admin, "cash", 777777)
				W.run(W.t + 1)
				L.Config.TestTools = savedT
				ok(L.cash[admin.player] == nil and L.Service.refused == refusedBefore + 2, "still refused with the live game's ids put in TestTools", L.Service.refused - refusedBefore)
			end
			checkErrors(W)
		end
	end

	-- Cash and countdown
	current = "cash"
	do
		local W, A, B, C, admin = three()
		local T = W.t
		A.press(admin, "boost", 3, 2, 0)
		W.run(T + 1)
		ok(B.attr("CashMulti") == 3 and C.attr("CashMulti") == 3, "every server")
		ok(B.attr("CashUntil") == A.attr("CashUntil"), "one end time")
		W.run(T + 30)
		local D = newServer(W, "D")
		W.run(T + 37)
		ok(D.attr("CashMulti") == 3 and D.attr("CashUntil") == A.attr("CashUntil"), "a new server picks it up")
		W.drop.C = true
		W.run(T + 40)
		A.press(admin, "boost", "stop")
		W.run(T + 47)
		ok(B.attr("CashMulti") == 1 and C.attr("CashMulti") == 1 and D.attr("CashMulti") == 1, "STOP reaches them all, even C by the row")
		checkErrors(W)
	end
	current = "countdown"
	do
		local W, A, B, _, admin = three()
		local T = W.t
		A.press(admin, "countdown", 2, 0)
		W.run(T + 1)
		ok(B.attr("CountdownUntil") == A.attr("CountdownUntil") and B.attr("CountdownUntil") > 0, "every server, one time")
		W.run(T + 20)
		local D = newServer(W, "D")
		W.run(T + 27)
		ok(D.attr("CountdownUntil") == A.attr("CountdownUntil"), "a new server picks it up")
		A.press(admin, "countdown", "stop")
		W.run(T + 28)
		ok(B.attr("CountdownUntil") == 0, "CLEAR reaches them")
		checkErrors(W)
	end

	return { code = if opts.pre then "before no delay" else "this code", passed = oks, failed = #fails, fails = fails, notes = notes }
end
