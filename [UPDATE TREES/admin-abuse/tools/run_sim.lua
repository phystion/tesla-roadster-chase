-- The film's start, by code: the REAL CineDirector run loop, bars, jaws, _enter and restore from disk, on a fake clock at 60 frames a second,
-- with only its street (prepare), its picture (pose) and the game's services stubbed. Edit mode, needs no test; its bars are real frames under
-- CoreGui for a moment, nothing goes in the place. Checks when things happen and where the bars are, never how they look. It yields as it goes, so a test
-- running in the same Studio only feels small hitches. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/run_sim.lua", true))()()
-- For a look: ...()({ preview = 0.4 }) leaves the real bars under CoreGui at 0.4 of the way through the opening, in the edit view (PrintWindow shows it; no test
-- running in that Studio, or nothing's drawn). ...()({ preview = false }) takes them away.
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
		UserInputService = { MouseIconEnabled = true },
		-- (nothing left to download: the settle behind the black then takes only its moments, Director:_settle)
		ContentProvider = setmetatable({ RequestQueueSize = 0 }, { __index = function() return anything end }),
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

return function(opts)
	if opts and opts.preview ~= nil then
		local old = CoreGui:FindFirstChild("AdminCineBars")
		if old then
			old:Destroy()
		end
		if opts.preview == false then
			return "cleared"
		end
		local W = newWorld()
		local Director, Config = loadDirector(W)
		local d = Director.new({ id = "x" })
		function d.prepare(self)
			self.state = "ready"
		end
		local began = nil
		function d.pose(self, t)
			if self.settling and not self.settled then
				return -- (the moments posed behind the black before it opens: not the film)
			end
			began = began or W.t - t
		end
		W.task.spawn(function()
			d:run()
		end)
		for _ = 1, 6000 do
			W.frame()
			if began and W.t - began >= opts.preview * Config.Cine.JawsOpen then
				break
			end
		end
		return { x = d.jawX, screen = tostring(d.barsGui.AbsoluteSize), bar = d.barShare, edge = Config.jawEdge(d.barShare, opts.preview) }
	end
	local fails, oks, notes = {}, 0, {}
	local current = ""
	local function ok(cond, label, detail)
		if cond then
			oks += 1
		else
			table.insert(fails, current .. ": " .. label .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
		end
	end

	-- (11-06) after it's built, the film is drawn behind the black at Shots.Settle's moments (0.25 s each) and waits 0.5 s of an empty download
	-- queue before the picture opens (Director:_settle): this long, give or take a frame
	local settleShots = nil
	local function settleTime(_)
		if not settleShots then
			local _, _, S = loadDirector(newWorld())
			settleShots = S
		end
		return #(settleShots.Settle or {}) * 0.25 + 0.5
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
		local firstDark = nil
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
		function d.pose(self, t, dt)
			if self.settling and not self.settled then
				W.settlePoses = (W.settlePoses or 0) + 1 -- (Director:_settle behind the black: not the film's frames)
				return
			end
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
			if nframes % 120 == 0 then
				task.wait()
			end
			if not firstDark and d.veil and d.veil.BackgroundTransparency < 0.98 then
				firstDark = W.t
			end
			if script then
				script(W, d)
			end
		end
		W.firstDark = firstDark
		W.out = {}
		for _ = 1, 90 do
			W.frame() -- the black fades away, the gui goes
			if d.barsGui and d.barsGui.Parent then
				table.insert(W.out, { t = W.t, veil = d.veil.BackgroundTransparency, bars = d.barTop.BackgroundTransparency, edge = d.barTop.Size.Y.Scale })
			end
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
		local barsEarly, opening, closing, screen = false, {}, {}, nil
		local W, d = film(2.5, function(W, d)
			screen = screen or d.barsGui.AbsoluteSize
			if not closedAt and d.veil and d.veil.BackgroundTransparency <= 0.001 then
				closedAt = W.t
			end
			if not W.poses[1] and d.veil.BackgroundTransparency > 0.001 and d.barTop.BackgroundTransparency < 1 then
				barsEarly = true
			end
			if W.poses[1] and W.poses[#W.poses] <= W.Config.Cine.JawsOpen + 0.2 then
				table.insert(opening, { t = W.poses[#W.poses], edge = d.barTop.Size.Y.Scale, low = d.barBottom.Size.Y.Scale, veil = d.veil.BackgroundTransparency, solid = d.barTop.BackgroundTransparency })
			end
			if W.poses[1] and W.poses[#W.poses] >= W.Shots.Length - W.Config.Cine.JawsOpen - 0.2 and not W.restoredAt then
				table.insert(closing, { t = W.poses[#W.poses], edge = d.barTop.Size.Y.Scale, low = d.barBottom.Size.Y.Scale, veil = d.veil.BackgroundTransparency, solid = d.barTop.BackgroundTransparency })
			end
			if W.poses[1] and W.t > W.posesAt[1] + W.Config.Cine.JawsOpen + 0.1 and not atRest then
				atRest = { d.barTop.BackgroundTransparency, d.veil.BackgroundTransparency, d.barTop.Size.Y.Scale }
			end
		end)
		ok(W.barsAtStart, "the curtain exists from the very first frame")
		ok(W.firstDark and W.firstDark < 0.2, "the screen's going dark within 0.2 s of the press", W.firstDark)
		ok(not barsEarly, "no bars until it's black: the fade is the whole screen")
		ok(closedAt and math.abs(closedAt - 0.9) < 0.05, "full black at 0.9 s", closedAt)
		ok(W.enteredAt and math.abs(W.enteredAt - 0.9) < 0.05 and W.enters == 1, "the world swapped once, as it goes black", W.enteredAt)
		local freeze = nil
		for _, s in W.sent do
			if s.args[1] == "freeze" then
				freeze = s.t
			end
		end
		ok(freeze and math.abs(freeze - 0.9) < 0.05, "held from then", freeze)
		ok(W.posesAt[1] and math.abs(W.posesAt[1] - (2.5 + settleTime(Shots))) < 0.25, "the picture when it's built, then settled behind the black", W.posesAt[1])
		ok(W.poses[1] and W.poses[1] < 0.02, "from the film's first frame", W.poses[1])
		table.insert(notes, current .. ": press to picture " .. string.format("%.2f", W.posesAt[1] or -1) .. " s")
		ok(atRest and atRest[1] == 0 and atRest[2] == 1, "during the film the bars are solid and the picture clear", atRest and atRest[1])
		ok(atRest and math.abs(atRest[3] - d.barShare) < 0.001, "at their place", atRest and atRest[3])
		-- the black opening
		local open = W.Config.Cine.JawsOpen
		local first, last = opening[1], opening[#opening]
		local shut = 0.5
		ok(first and first.t < 0.02 and math.abs(first.edge - shut) < 0.005, "shut on the film's first frame", first and first.edge)
		local solid, even, oneWay, maxStep = true, true, true, 0
		for i, o in opening do
			solid = solid and o.veil == 1 and o.solid == 0
			even = even and o.edge == o.low
			if i > 1 then
				local before = math.abs(opening[i - 1].edge - d.barShare)
				oneWay = oneWay and math.abs(o.edge - d.barShare) <= before + 1e-6
				maxStep = math.max(maxStep, before - math.abs(o.edge - d.barShare))
			end
		end
		ok(solid, "solid black all the way: no fade in it")
		ok(even, "the two bars the same")
		ok(oneWay, "it only ever opens")
		ok(maxStep < 0.02, "with no jump: the most it moves in a frame", maxStep)
		ok(last and last.t > open and math.abs(last.edge - d.barShare) < 0.001, "at the bars' place by the end of it", last and last.edge)
		table.insert(notes, string.format("the black opens over %.2f s, %d frames of the film", open, #opening))
		-- the black closing, the same way, on the last shot
		local lastWord = W.Shots.ById.point.t + 2.16
		local closeFrom = W.Shots.Length - open
		ok(closeFrom >= lastWord, "it starts closing only after his last word", closeFrom - lastWord)
		local firstC, lastC = closing[1], closing[#closing]
		ok(firstC and firstC.t < closeFrom and math.abs(firstC.edge - d.barShare) < 0.001, "the bars at rest until then", firstC and firstC.edge)
		local cSolid, cEven, cOneWay, cStep, cAt = true, true, true, 0, nil
		for i, o in closing do
			cSolid = cSolid and (o.veil == 1 or i == #closing) and o.solid == 0
			cEven = cEven and o.edge == o.low
			if i > 1 then
				local before = math.abs(closing[i - 1].edge - d.barShare)
				cOneWay = cOneWay and math.abs(o.edge - d.barShare) >= before - 1e-6
				cStep = math.max(cStep, math.abs(o.edge - d.barShare) - before)
			end
			if not cAt and math.abs(o.edge - d.barShare) > 1e-5 then
				cAt = o.t
			end
		end
		ok(cSolid, "solid black all the way, the picture clear: no fade in it")
		ok(cEven, "the two bars the same")
		ok(cOneWay, "it only ever closes")
		ok(cStep < 0.02, "with no jump: the most it moves in a frame", cStep)
		ok(cAt and cAt >= closeFrom - 0.02 and cAt < closeFrom + 0.3, "and it does start then", cAt)
		ok(lastC and math.abs(lastC.edge - shut) < 0.005, "shut on the film's last frame", lastC and lastC.edge)
		-- the same shape at the same distance from each end: the way out is the way in backwards
		local mirrored = true
		for _, o in closing do
			local x = (W.Shots.Length - o.t) / open
			if x <= 1 then
				local e = W.Config.jawEdge(d.barShare, x)
				mirrored = mirrored and math.abs(e - o.edge) < 1e-4
			end
		end
		ok(mirrored, "the opening, backwards")
		-- then black, the world back, and the black fading away over the game with no bars
		local out = W.out
		ok(W.restoredAt and W.restoredAt >= W.posesAt[#W.posesAt], "the world back only once it's black", W.restoredAt)
		ok(out[1] and out[1].veil < 0.05, "black when the world's back", out[1] and out[1].veil)
		local noBars, clearing = true, true
		for i, o in out do
			noBars = noBars and o.bars == 1
			if i > 1 then
				clearing = clearing and o.veil >= out[i - 1].veil
			end
		end
		ok(noBars, "no bars on the way back to the game")
		ok(clearing, "the black only ever fades away")
		local gone = out[#out] and out[#out].t - W.restoredAt
		ok(gone and math.abs(gone - W.Config.Cine.FadeBlack) < 0.05, "over the same time as the first fade", gone)
		ok(math.abs(out[#out].edge - d.barShare) < 0.001, "(the frames at rest)", out[#out].edge)
		local mono = true
		for i = 2, #W.poses do
			if W.poses[i] <= W.poses[i - 1] then
				mono = false
			end
		end
		ok(mono, "time only goes forward")
		ok(W.poses[#W.poses] > W.Shots.Length - 0.05, "right to its end", W.poses[#W.poses])
		-- (the film runs Cine.Rate times faster than it's cut, 11-07: its real length is Length / Rate)
		ok(#W.poses > 60 * W.Shots.Length / (W.Config.Cine.Rate or 1) - 10, "every frame drawn", #W.poses)
		local realRun = W.posesAt[#W.posesAt] - W.posesAt[1]
		ok(math.abs(realRun - W.Config.cineSeconds()) < 0.1, "it runs its cut length / Rate in real seconds (Config.cineSeconds)", realRun)
		table.insert(notes, string.format("the film's %.2f s of picture in %.2f real s (Rate %.2f)", W.Shots.Length, realRun, W.Config.Cine.Rate or 1))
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

	current = "built before the screen is black"
	do
		local W = film(0.2)
		ok(W.posesAt[1] and math.abs(W.posesAt[1] - (0.9 + settleTime(Shots))) < 0.25, "the picture waits for the black, then the settle", W.posesAt[1])
		ok(#W.warns == 0, "no warnings", W.warns[1])
	end

	current = "a slow phone, built in 12 s"
	do
		local W = film(12)
		ok(W.posesAt[1] and math.abs(W.posesAt[1] - (12 + settleTime(Shots))) < 0.25, "black until then, and the settle", W.posesAt[1])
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

	current = "STOP as it goes black"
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

	current = "STOP as the black opens"
	do
		local stopAt = nil
		local W, d = film(2.5, function(W, d)
			if W.poses[1] and not stopAt and W.t >= W.posesAt[1] + 0.5 then
				stopAt = W.t
				d:stop()
			end
		end)
		ok(W.restores == 1 and W.restoredAt < stopAt + 0.2, "put back at once", W.restoredAt)
		ok(d.jawX == 1, "the bars at rest for the way out")
		ok(math.abs(d.barTop.Size.Y.Scale - d.barShare) < 0.001, "the frames at rest", d.barTop.Size.Y.Scale)
		ok(d.barTop.BackgroundTransparency == 1, "no bars on the way back to the game")
		ok(not W.barsLeft and #W.warns == 0, "nothing left", W.warns[1])
	end

	current = "STOP while it's black, built, the bars shut"
	do
		local W, d = film(10, function(W, d)
			if W.t >= 2 then
				d:stop()
			end
		end)
		ok(d.jawX == 1, "the bars at rest for the way out")
		ok(math.abs(d.barTop.Size.Y.Scale - d.barShare) < 0.001, "the frames at rest", d.barTop.Size.Y.Scale)
		ok(d.barTop.BackgroundTransparency == 1, "no bars on the way back to the game")
		ok(not W.barsLeft and #W.warns == 0, "nothing left", W.warns[1])
	end

	-- The real bars at each step, on every shape of screen: straight edges, just the two of them.
	current = "the black's shape"
	do
		local SCREENS = { { "HD 1080", 1920, 1080 }, { "HD 720", 1280, 720 }, { "S25 Ultra", 2340, 1080 }, { "iPhone 17 Pro", 874, 402 }, { "iPhone 7", 667, 375 }, { "iPad", 1180, 820 }, { "old iPad", 1024, 768 }, { "ultrawide", 3440, 1440 } }
		local tested = false
		film(2.5, function(W, d)
			if tested or W.t < 1.2 then
				return
			end
			tested = true
			local Config = W.Config
			local real = d.barsGui
			local names = {}
			for _, c in real:GetChildren() do
				table.insert(names, c.Name)
			end
			table.sort(names)
			ok(table.concat(names, " ") == "Bottom Subtitle Top Veil", "nothing but the two bars, the veil and the subtitle", table.concat(names, " "))
			ok(d.barTop.Rotation == 0 and d.barBottom.Rotation == 0 and not d.barTop:FindFirstChildWhichIsA("GuiObject"), "straight edges")
			ok(d.barBottom.AnchorPoint.Y == 1 and d.barBottom.Position.Y.Scale == 1 and d.barTop.AnchorPoint.Y == 0 and d.barTop.Position.Y.Scale == 0, "one from each side of the screen")
			for _, sc in SCREENS do
				local w, h = sc[2], sc[3]
				d.barsGui = { AbsoluteSize = Vector2.new(w, h) }
				d:_fitScreen()
				local bar = d.barShare
				d:_jaws(0)
				ok(math.abs(d.barTop.Size.Y.Scale - 0.5) < 1e-5 and math.abs(d.barBottom.Size.Y.Scale - 0.5) < 1e-5, sc[1] .. ": shut, they meet in the middle", d.barTop.Size.Y.Scale)
				local oneWay, even, maxStep, prev = true, true, 0, 0.5
				for step = 1, 78 do
					d:_jaws(step / 78) -- a frame at 60 fps
					local e = d.barTop.Size.Y.Scale
					oneWay = oneWay and e <= prev + 1e-6
					even = even and e == d.barBottom.Size.Y.Scale
					maxStep = math.max(maxStep, prev - e)
					prev = e
				end
				ok(oneWay and even, sc[1] .. ": only ever opening, the two the same")
				ok(maxStep < 0.012, sc[1] .. ": the most it moves in a frame, a share of the height", maxStep)
				ok(math.abs(d.barTop.Size.Y.Scale - bar) < 1e-5, sc[1] .. ": at rest, at the bars' place", d.barTop.Size.Y.Scale)
				table.insert(notes, string.format("%s: bars %.1f %%, the most in a frame %.1f px", sc[1], bar * 100, maxStep * h))
				d.jawX = nil
			end
			-- the screen changing shape while it opens: it carries on from there
			d.barsGui = { AbsoluteSize = Vector2.new(1920, 1080) }
			d:_fitScreen()
			d:_jaws(0.5)
			d.barsGui = { AbsoluteSize = Vector2.new(874, 402) }
			d:_fitScreen()
			ok(d.jawX == 0.5 and math.abs(d.barTop.Size.Y.Scale - Config.jawEdge(d.barShare, 0.5)) < 1e-5, "a new screen shape as it opens: the new bars, the same point on the way", d.barTop.Size.Y.Scale)
			d.barsGui = real
			d:_fitScreen()
			d:stop()
		end)
		ok(tested, "ran")
	end

	-- The foot shot's focus: the real code on the real shot, a frame at a time. Nothing about how the engine draws it.
	current = "the foot's focus"
	do
		local W = newWorld()
		local Director, _, Shots = loadDirector(W)
		local d = Director.new({ id = "x" })
		local shot = Shots.ById.leg
		local r = shot.rack
		local fx: any = {}
		d.dofFx = fx
		local focus, radius = nil, nil
		local still, nearDown, farUp, near0, far0 = true, true, true, nil, nil
		local maxStep, prevN, prevF = 0, nil, nil
		local u = 0
		while u <= shot.len do
			d:_focus(shot, u)
			focus = focus or fx.FocusDistance
			radius = radius or fx.InFocusRadius
			still = still and fx.FocusDistance == focus and fx.InFocusRadius == radius and fx.Enabled == true
			if prevN then
				nearDown = nearDown and fx.NearIntensity <= prevN + 1e-9
				farUp = farUp and fx.FarIntensity >= prevF - 1e-9
				maxStep = math.max(maxStep, prevN - fx.NearIntensity, fx.FarIntensity - prevF)
			else
				near0, far0 = fx.NearIntensity, fx.FarIntensity
			end
			prevN, prevF = fx.NearIntensity, fx.FarIntensity
			u += 1 / 60
		end
		ok(still, "the sharp distance never moves, so no line slides through the picture")
		ok(nearDown and farUp, "what's near only ever gets sharper, what's far only softer")
		ok(near0 == r.near and far0 == 0, "at first the far cruisers are sharp and what's near is soft", near0)
		ok(prevN == 0 and prevF == r.far, "at the end what's near is sharp and what's far is soft", prevF)
		ok(r.to - r.from >= 1.2 and r.to < shot.len - 0.5, "slowly, and it's held before the cut", r.to - r.from)
		ok(maxStep < 0.02, "with no jump: the most it changes in a frame", maxStep)
		-- the sharp distance against who's where in that shot
		local lens = shot.cam[1]
		local function far(key)
			return math.sqrt((key[2] - lens[2]) ^ 2 + (key[3] - lens[4]) ^ 2)
		end
		local chief = shot.people.chief
		local foot = math.max(far(chief[1]), far(chief[#chief]))
		ok(foot < focus - radius, "the shoe stays nearer than that all the way, studs", foot)
		ok(far(shot.people.off1[1]) > focus + radius and far(shot.people.off2[1]) > focus + radius, "the officers are further", far(shot.people.off1[1]))
		table.insert(notes, string.format("the foot's focus: over %.1f s, the shoe at most %.1f studs off, sharp at %.1f, the officers %.0f+", r.to - r.from, foot, focus, far(shot.people.off1[1])))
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
		ok(W.out[1] and W.out[1].veil < 0.05 and W.out[1].bars == 1, "straight to black, no bars on the way back", W.out[1] and W.out[1].veil)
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
