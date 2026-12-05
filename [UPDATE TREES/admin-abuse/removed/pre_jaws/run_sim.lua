-- The film's start, by code: the REAL CineDirector run loop, bars, _enter and restore from disk, on a fake clock at 60 frames a second,
-- with only its street (prepare), its picture (pose) and the game's services stubbed. Edit mode, needs no test; its bars are real frames under
-- CoreGui for a moment, nothing goes in the place. Checks when things happen, never how they look. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/run_sim.lua", true))()()
local HS = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/ReplicatedStorage/Shared/AdminAbuse/"

local function source(name)
	return (string.gsub(HS:GetAsync(BASE .. name .. ".luau", true), "\r", ""))
end
local SOURCES = { CineDirector = source("CineDirector"), Config = source("Config"), CineShots = source("CineShots") }

local function noop() end
-- anything at all: every call and field answers with itself
local anything
anything = setmetatable({}, {
	__index = function()
		return anything
	end,
	__call = function()
		return anything
	end,
})

local function newWorld()
	local W: any = { t = 0, waiting = {}, bound = nil, sent = {}, warns = {}, restores = 0 }
	function W.resume(co, ...)
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			table.insert(W.warns, "ERROR " .. tostring(err) .. " | " .. debug.traceback(co))
		end
	end
	W.task = {
		spawn = function(f, ...)
			local co = coroutine.create(f)
			W.resume(co, ...)
			return co
		end,
		wait = function(d)
			local co = coroutine.running()
			table.insert(W.waiting, { at = W.t + (d or 0), co = co })
			coroutine.yield()
			return d or 0
		end,
	}
	W.task.defer = W.task.spawn
	W.task.delay = function(d, f, ...)
		local args = table.pack(...)
		W.task.spawn(function()
			W.task.wait(d)
			f(table.unpack(args, 1, args.n))
		end)
	end
	function W.frame()
		W.t += 1 / 60
		if W.bound then
			W.bound()
		end
		local list = W.waiting
		W.waiting = {}
		for _, w in list do
			if w.at <= W.t then
				W.resume(w.co)
			else
				table.insert(W.waiting, w)
			end
		end
	end
	return W
end

local function loadDirector(W: any)
	local camera = Instance.new("Camera")
	local attrs: any = { ClientMode = "Driving" }
	W.attrs = attrs
	local emptyGui = {}
	function emptyGui:GetChildren()
		return {}
	end
	local player = {
		UserId = 79943553, Name = "Cedar_RB",
		GetAttribute = function(_, k) return attrs[k] end,
		SetAttribute = function(_, k, v) attrs[k] = v end,
		WaitForChild = function(_, n)
			if n == "PlayerGui" then return CoreGui end
			return anything
		end,
		FindFirstChildOfClass = function() return emptyGui end,
		PlayerScripts = anything,
	}
	local render: any = {}
	function render:BindToRenderStep(_name, _prio, fn)
		W.bound = fn
		W.binds = (W.binds or 0) + 1
	end
	function render:UnbindFromRenderStep(_name)
		W.bound = nil
	end
	local starter = {
		GetCoreGuiEnabled = function() return false end,
		SetCoreGuiEnabled = noop,
	}
	local services = {
		Lighting = Instance.new("Folder"),
		Players = { LocalPlayer = player },
		ReplicatedStorage = { WaitForChild = function(_, n)
			return { __module = n, WaitForChild = function(_, m)
				return { __module = m, WaitForChild = function(_, m2) return { __module = m2 } end }
			end }
		end },
		RunService = render, StarterGui = starter,
		UserInputService = { MouseIconEnabled = true }, ContentProvider = anything,
	}
	local fakeGame = { GetService = function(_, n) return services[n] or anything end }
	local baseEnv = {
		game = fakeGame, task = W.task, workspace = { CurrentCamera = camera, FindFirstChild = function() return nil end },
		os = { clock = function() return W.t end, time = os.time, date = os.date },
		warn = function(...)
			local parts = {}
			for _, v in table.pack(...) do
				table.insert(parts, tostring(v))
			end
			table.insert(W.warns, table.concat(parts, " "))
		end,
	}
	local function env()
		local e = table.clone(baseEnv)
		return setmetatable(e, { __index = getfenv(0) })
	end
	local cache = {}
	local function req(m)
		local n = m.__module
		if n == "Net" then
			return { send = function(what, ...)
				table.insert(W.sent, { t = W.t, what = what, args = { ... } })
			end }
		elseif n == "WorldQuiet" then
			return { new = function() return { start = noop, stop = noop } end }
		elseif n == "DayNightConfig" then
			return { PauseModes = {}, Looks = {}, Overrides = {} }
		elseif n == "Config" and cache.ConfigAA == nil and false then
			return nil
		end
		if n == "CineShots" or (n == "Config" and m.aa) then
			if not cache[n] then
				local chunk = assert(loadstring(SOURCES[n], n))
				setfenv(chunk, env())
				cache[n] = chunk()
			end
			return cache[n]
		end
		return anything
	end
	-- Shared.Config is the game's (stubbed); Shared.AdminAbuse.Config is the real one: the director reads AA:WaitForChild("Config")
	services.ReplicatedStorage = { WaitForChild = function()
		return { WaitForChild = function(_, n)
			if n == "AdminAbuse" then
				return { WaitForChild = function(_, m)
					return { __module = m, aa = true }
				end }
			end
			return { __module = n }
		end }
	end }
	local e = env()
	e.require = req
	e.script = anything
	local chunk = assert(loadstring(SOURCES.CineDirector, "CineDirector"))
	setfenv(chunk, e)
	local Director = chunk()
	-- the real Config, as the director has it
	return Director, req({ __module = "Config", aa = true }), req({ __module = "CineShots" })
end

return function()
	local fails, oks, notes = {}, 0, {}
	local current = ""
	local function ok(cond, label, detail)
		if cond then
			oks += 1
		else
			table.insert(fails, current .. ": " .. label .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
		end
	end

	-- prep: seconds to build; "fail" at 1.5 s; "never"
	local function film(prep: any, script: ((any, any) -> ())?)
		local W = newWorld()
		local Director, Config, Shots = loadDirector(W)
		local d = Director.new({ id = "x", onDone = function()
			W.onDone = (W.onDone or 0) + 1
		end })
		W.poses = {}
		W.posesAt = {}
		local firstBars = nil
		function d.prepare(self)
			if prep == "fail" then
				W.task.wait(1.5)
				error("no street")
			elseif prep == "never" then
				W.task.wait(1000)
			else
				W.task.wait(prep)
				self.state = "ready"
			end
		end
		function d.pose(_self, t, dt)
			table.insert(W.poses, t)
			table.insert(W.posesAt, W.t)
		end
		local realRestore = d.restore
		function d.restore(self)
			W.restores += 1
			W.restoredAt = W.t
			realRestore(self)
		end
		local realEnter = d._enter
		function d._enter(self)
			W.enteredAt = W.t
			W.enters = (W.enters or 0) + 1
			realEnter(self)
		end
		W.d, W.Config, W.Shots = d, Config, Shots
		local doneRun = false
		W.task.spawn(function()
			d:run()
			doneRun = true
		end)
		W.barsAtStart = d.barsGui ~= nil
		local nframes = 0
		while not doneRun and nframes < 60 * 120 do
			W.frame()
			nframes += 1
			if not firstBars and d.barTop and d.barTop.BackgroundTransparency < 0.98 then
				firstBars = W.t
			end
			if script then
				script(W, d)
			end
		end
		W.firstBars = firstBars
		for _ = 1, 60 do
			W.frame() -- the bars part, the gui goes
		end
		W.ran = doneRun
		if d.barsGui and d.barsGui.Parent then
			W.barsLeft = true
			d.barsGui:Destroy()
		end
		return W, d
	end

	current = "a PC, built in 2.5 s"
	do
		local closedAt, atRest = nil, nil
		local W, d = film(2.5, function(W, d)
			if not closedAt and d.veil and d.veil.BackgroundTransparency <= 0.001 then
				closedAt = W.t
			end
			if W.poses[1] and W.t > W.posesAt[1] + 1 and not atRest then
				atRest = { d.barTop.BackgroundTransparency, d.veil.BackgroundTransparency, d.barTop.Size.Y.Scale }
			end
		end)
		ok(W.barsAtStart, "the bars exist from the very first frame")
		ok(W.firstBars and W.firstBars < 0.2, "they're moving within 0.2 s of the press", W.firstBars)
		ok(closedAt and math.abs(closedAt - 0.9) < 0.05, "full black at 0.9 s", closedAt)
		ok(W.enteredAt and math.abs(W.enteredAt - 0.9) < 0.05 and W.enters == 1, "the world swapped once, as they close", W.enteredAt)
		local freeze = nil
		for _, s in W.sent do
			if s.args[1] == "freeze" then
				freeze = s.t
			end
		end
		ok(freeze and math.abs(freeze - 0.9) < 0.05, "held from then", freeze)
		ok(W.posesAt[1] and math.abs(W.posesAt[1] - 2.5) < 0.05, "the picture when it's built", W.posesAt[1])
		ok(W.poses[1] and W.poses[1] < 0.02, "from the film's first frame", W.poses[1])
		table.insert(notes, current .. ": press to picture " .. string.format("%.2f", W.posesAt[1] or -1) .. " s")
		ok(atRest and atRest[1] == 0 and atRest[2] == 1, "during the film the bars are solid and the picture clear", atRest and atRest[1])
		ok(atRest and math.abs(atRest[3] - d.barShare) < 0.001, "at their place", atRest and atRest[3])
		local mono = true
		for i = 2, #W.poses do
			if W.poses[i] <= W.poses[i - 1] then
				mono = false
			end
		end
		ok(mono, "time only goes forward")
		ok(W.poses[#W.poses] > W.Shots.Length - 0.05, "right to its end", W.poses[#W.poses])
		ok(#W.poses > 60 * W.Shots.Length - 10, "every frame drawn", #W.poses)
		ok(W.ran and W.restores == 1, "put back once", W.restores)
		ok(W.onDone == 1, "says it's over once", W.onDone)
		local done = 0
		for _, s in W.sent do
			if s.args[1] == "done" then
				done += 1
			end
		end
		ok(done == 1, "tells the server once", done)
		ok(W.attrs.AdminCine == nil and W.attrs.ClientMode == "Driving", "the mode it found comes back", W.attrs.ClientMode)
		ok(not W.barsLeft, "no bars left")
		ok(#W.warns == 0, "no warnings", W.warns[1])
	end

	current = "built before the bars close"
	do
		local W = film(0.2)
		ok(W.posesAt[1] and math.abs(W.posesAt[1] - 0.9) < 0.05, "the picture waits for the bars", W.posesAt[1])
		ok(#W.warns == 0, "no warnings", W.warns[1])
	end

	current = "a slow phone, built in 12 s"
	do
		local W = film(12)
		ok(W.posesAt[1] and math.abs(W.posesAt[1] - 12) < 0.05, "black until then", W.posesAt[1])
		ok(W.poses[1] < 0.02 and W.poses[#W.poses] > W.Shots.Length - 0.05, "no shot missed")
		ok(W.restores == 1, "put back once")
	end

	current = "STOP while it builds"
	do
		local W = film(10, function(W, d)
			if W.t >= 2 then
				d:stop()
			end
		end)
		ok(#W.poses == 0, "no picture")
		ok(W.restores == 1 and W.restoredAt < 2.2, "put back at once", W.restoredAt)
		ok(W.attrs.ClientMode == "Driving" and not W.barsLeft, "nothing left")
		ok(#W.warns == 0, "no warnings", W.warns[1])
	end

	current = "STOP as the bars close"
	do
		local W = film(10, function(W, d)
			if W.t >= 0.4 then
				d:stop()
			end
		end)
		ok(not W.enters, "never swapped")
		ok(W.restores == 1, "put back")
		ok(not W.barsLeft and #W.warns == 0, "nothing left", W.warns[1])
	end

	current = "STOP mid film"
	do
		local W = film(2.5, function(W, d)
			if W.t >= 20 then
				d:stop()
			end
		end)
		ok(W.restores == 1 and W.restoredAt < 20.2, "put back at once", W.restoredAt)
		ok(W.poses[#W.poses] < 18, "the picture stops")
		ok(not W.barsLeft and #W.warns == 0, "nothing left", W.warns[1])
	end

	current = "STOP before it began"
	do
		local W = newWorld()
		local Director = loadDirector(W)
		local d = Director.new({ id = "x" })
		d:stop()
		local returned = false
		W.task.spawn(function()
			d:run()
			returned = true
		end)
		ok(returned and d.barsGui == nil, "nothing built, nothing shown")
		ok(#W.warns == 0, "no warnings", W.warns[1])
	end

	current = "the street fails to build"
	do
		local W = film("fail")
		ok(#W.poses == 0 and W.restores == 1, "no picture, put back")
		ok(W.restoredAt and W.restoredAt < 1.7, "at once", W.restoredAt)
		ok(not W.barsLeft, "no bars left")
	end

	current = "the street never finishes"
	do
		local W = film("never")
		ok(#W.poses == 0 and W.restores == 1, "gives up, put back")
		ok(W.restoredAt and math.abs(W.restoredAt - W.Config.Cine.ReadyLimit) < 0.1, "at its limit", W.restoredAt)
		ok(not W.barsLeft, "no bars left")
	end

	return { passed = oks, failed = #fails, fails = fails, notes = notes }
end
