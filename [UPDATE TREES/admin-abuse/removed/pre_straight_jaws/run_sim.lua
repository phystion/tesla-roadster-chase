-- The film's start, by code: the REAL CineDirector run loop, bars, jaws, _enter and restore from disk, on a fake clock at 60 frames a second,
-- with only its street (prepare), its picture (pose) and the game's services stubbed. Edit mode, needs no test; its bars are real frames under
-- CoreGui for a moment, nothing goes in the place. Checks when things happen and where the jaws' frames lie, never how they look. It yields as it goes, so a test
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
		function d.pose(_self, t)
			began = began or W.t - t
		end
		W.task.spawn(function()
			d:run()
		end)
		for _ = 1, 6000 do
			W.frame()
			if began and W.t - began >= opts.preview * Config.Cine.Jaws.Open then
				break
			end
		end
		local edge, tooth = Config.jawShape(d.barsGui.AbsoluteSize.X, d.barsGui.AbsoluteSize.Y, d.barShare, opts.preview)
		return { x = d.jawX, screen = tostring(d.barsGui.AbsoluteSize), bar = d.barShare, edge = edge, tooth = tooth, slopes = #d.slopes }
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
				table.insert(W.out, { t = W.t, veil = d.veil.BackgroundTransparency, bars = d.barTop.BackgroundTransparency, teeth = d.jawTop.Visible, edge = d.barTop.Size.Y.Scale })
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
			if not W.poses[1] and d.veil.BackgroundTransparency > 0.001 and (d.barTop.BackgroundTransparency < 1 or d.jawTop.Visible) then
				barsEarly = true
			end
			if W.poses[1] and W.poses[#W.poses] <= W.Config.Cine.Jaws.Open + 0.2 then
				table.insert(opening, { t = W.poses[#W.poses], edge = d.barTop.Size.Y.Scale, low = d.barBottom.Size.Y.Scale, veil = d.veil.BackgroundTransparency, solid = d.barTop.BackgroundTransparency, teeth = d.jawTop.Visible and d.jawBottom.Visible })
			end
			if W.poses[1] and W.poses[#W.poses] >= W.Shots.Length - W.Config.Cine.Jaws.Open - 0.2 and not W.restoredAt then
				table.insert(closing, { t = W.poses[#W.poses], edge = d.barTop.Size.Y.Scale, low = d.barBottom.Size.Y.Scale, veil = d.veil.BackgroundTransparency, solid = d.barTop.BackgroundTransparency, teeth = d.jawTop.Visible and d.jawBottom.Visible })
			end
			if W.poses[1] and W.t > W.posesAt[1] + W.Config.Cine.Jaws.Open + 0.1 and not atRest then
				atRest = { d.barTop.BackgroundTransparency, d.veil.BackgroundTransparency, d.barTop.Size.Y.Scale }
			end
		end)
		ok(W.barsAtStart, "the curtain exists from the very first frame")
		ok(W.firstDark and W.firstDark < 0.2, "the screen's going dark within 0.2 s of the press", W.firstDark)
		ok(not barsEarly, "no bars or teeth until it's black: the fade is the whole screen")
		ok(closedAt and math.abs(closedAt - 0.9) < 0.05, "full black at 0.9 s", closedAt)
		ok(W.enteredAt and math.abs(W.enteredAt - 0.9) < 0.05 and W.enters == 1, "the world swapped once, as it goes black", W.enteredAt)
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
		-- the black opening
		local J = W.Config.Cine.Jaws
		local first, last = opening[1], opening[#opening]
		local shut = W.Config.jawShape(screen.X, screen.Y, d.barShare, 0)
		ok(first and first.t < 0.02 and math.abs(first.edge - shut) < 0.005, "shut on the film's first frame", first and first.edge)
		ok(first and first.teeth, "with its teeth")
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
		ok(even, "the two jaws the same")
		ok(oneWay, "it only ever opens")
		ok(maxStep < 0.02, "with no jump: the most it moves in a frame", maxStep)
		ok(last and last.t > J.Open and not last.teeth and math.abs(last.edge - d.barShare) < 0.001, "the straight bars, no teeth, by the end of it", last and last.edge)
		table.insert(notes, string.format("the jaws open over %.2f s, %d frames of the film", J.Open, #opening))
		-- the black closing, the same way, on the last shot
		local lastWord = W.Shots.ById.point.t + 2.16
		local closeFrom = W.Shots.Length - J.Open
		ok(closeFrom >= lastWord, "it starts closing only after his last word", closeFrom - lastWord)
		local firstC, lastC = closing[1], closing[#closing]
		ok(firstC and firstC.t < closeFrom and not firstC.teeth and math.abs(firstC.edge - d.barShare) < 0.001, "the straight bars until then", firstC and firstC.edge)
		local cSolid, cEven, cOneWay, cStep, cAt = true, true, true, 0, nil
		for i, o in closing do
			cSolid = cSolid and (o.veil == 1 or i == #closing) and o.solid == 0
			cEven = cEven and o.edge == o.low
			if i > 1 then
				local before = math.abs(closing[i - 1].edge - d.barShare)
				cOneWay = cOneWay and math.abs(o.edge - d.barShare) >= before - 1e-6
				cStep = math.max(cStep, math.abs(o.edge - d.barShare) - before)
			end
			if not cAt and o.teeth then
				cAt = o.t
			end
		end
		ok(cSolid, "solid black all the way, the picture clear: no fade in it")
		ok(cEven, "the two jaws the same")
		ok(cOneWay, "it only ever closes")
		ok(cStep < 0.02, "with no jump: the most it moves in a frame", cStep)
		ok(cAt and cAt < W.Shots.Length - 0.2, "with its teeth", cAt)
		ok(lastC and math.abs(lastC.edge - shut) < 0.005 and lastC.teeth, "shut on the film's last frame", lastC and lastC.edge)
		-- the same shape at the same distance from each end: the way out is the way in backwards
		local mirrored = true
		for _, o in closing do
			local x = (W.Shots.Length - o.t) / J.Open
			if x <= 1 then
				local e = W.Config.jawShape(screen.X, screen.Y, d.barShare, x)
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
			noBars = noBars and o.bars == 1 and not o.teeth
			if i > 1 then
				clearing = clearing and o.veil >= out[i - 1].veil
			end
		end
		ok(noBars, "no bars or teeth on the way back to the game")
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

	current = "built before the screen is black"
	do
		local W = film(0.2)
		ok(W.posesAt[1] and math.abs(W.posesAt[1] - 0.9) < 0.05, "the picture waits for the black", W.posesAt[1])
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
		ok(d.jawX == 1 and not d.jawTop.Visible and not d.jawBottom.Visible, "no teeth for the way out")
		ok(math.abs(d.barTop.Size.Y.Scale - d.barShare) < 0.001, "the frames at rest", d.barTop.Size.Y.Scale)
		ok(d.barTop.BackgroundTransparency == 1, "no bars on the way back to the game")
		ok(not W.barsLeft and #W.warns == 0, "nothing left", W.warns[1])
	end

	current = "STOP while it's black, built, the jaws shut"
	do
		local W, d = film(10, function(W, d)
			if W.t >= 2 then
				d:stop()
			end
		end)
		ok(d.jawX == 1 and not d.jawTop.Visible, "no teeth for the way out")
		ok(math.abs(d.barTop.Size.Y.Scale - d.barShare) < 0.001, "the frames at rest", d.barTop.Size.Y.Scale)
		ok(d.barTop.BackgroundTransparency == 1, "no bars on the way back to the game")
		ok(not W.barsLeft and #W.warns == 0, "nothing left", W.warns[1])
	end

	-- The real frames against the zigzag they're meant to draw, on every shape of screen, all the way through: black on the jaws' side of it, clear on the picture's.
	current = "the jaws' shape"
	do
		local SCREENS = { { "HD 1080", 1920, 1080 }, { "HD 720", 1280, 720 }, { "S25 Ultra", 2340, 1080 }, { "iPhone 17 Pro", 874, 402 }, { "iPhone 7", 667, 375 }, { "iPad", 1180, 820 }, { "old iPad", 1024, 768 }, { "ultrawide", 3440, 1440 } }
		local tested = false
		film(2.5, function(W, d)
			if tested or W.t < 1.2 then
				return
			end
			tested = true
			local Config = W.Config
			local J = Config.Cine.Jaws
			local T = J.Teeth
			ok(J.Sharp <= 1, "a tooth's point isn't under 90 degrees: square-cornered frames can't draw that")
			ok(#d.slopes == 4 * T, "one frame a slope", #d.slopes)
			local real = d.barsGui
			local function black(px, py, w, h)
				if py <= d.barTop.Size.Y.Scale * h or py >= (1 - d.barBottom.Size.Y.Scale) * h then
					return true
				end
				if d.jawTop.Visible then
					for _, s in d.slopes do
						local f = s.frame
						local rowY = (if s.up < 0 then d.jawTop else d.jawBottom).Position.Y.Scale
						local a = math.rad(f.Rotation)
						local dx, dy = px - f.Position.X.Scale * w, py - (rowY + f.Position.Y.Scale) * h
						if math.abs(dx * math.cos(a) + dy * math.sin(a)) <= f.Size.X.Scale * w / 2 and math.abs(-dx * math.sin(a) + dy * math.cos(a)) <= f.Size.Y.Scale * h / 2 then
							return true
						end
					end
				end
				return false
			end
			for n, sc in SCREENS do
				local w, h = sc[2], sc[3]
				d.barsGui = { AbsoluteSize = Vector2.new(w, h) }
				d:_fitScreen()
				local holes, over, biggest = 0, 0, 0
				for step = 0, 20 do
					local x = step / 20
					d:_jaws(x)
					local edge, tooth = Config.jawShape(w, h, d.barShare, x)
					biggest = math.max(biggest, tooth)
					for i = 0, 96 do
						local px = (i + 0.37) / 97 * w
						local u = (px / (w / T)) % 1
						local tri = 1 - math.abs(2 * u - 1) -- 0 at a top gap, 1 at a top tooth's point
						local topY = edge * h + tooth * tri
						local lowY = (1 - edge) * h - tooth * (1 - tri)
						for _, py in { topY - 1.5, topY - tooth * 0.5 - 1.5, topY - tooth - 1.5, lowY + 1.5, lowY + tooth * 0.5 + 1.5, lowY + tooth + 1.5 } do
							if py >= 0 and py <= h and not black(px, py, w, h) then
								holes += 1
							end
						end
						if lowY - topY > 3 then
							for _, py in { topY + 1.5, lowY - 1.5, (topY + lowY) / 2 } do
								if black(px, py, w, h) then
									over += 1
								end
							end
						end
					end
				end
				ok(holes == 0, sc[1] .. ": no hole in the black", holes)
				ok(over == 0, sc[1] .. ": nothing sticks out over the picture", over)
				-- shut: nothing shows anywhere, past the zigzag's own line
				d:_jaws(0)
				local edge, tooth = Config.jawShape(w, h, d.barShare, 0)
				local leaks = 0
				for i = 0, 47 do
					for k = 0, 47 do
						local px, py = (i + 0.41) / 48 * w, (k + 0.43) / 48 * h
						local u = (px / (w / T)) % 1
						local topY = edge * h + tooth * (1 - math.abs(2 * u - 1))
						if math.abs(py - topY) > 1.5 and not black(px, py, w, h) then
							leaks += 1
						end
					end
				end
				ok(leaks == 0, sc[1] .. ": shut, nothing shows", leaks)
				ok(math.abs(edge * h + tooth - (1 - edge) * h) < 0.01, sc[1] .. ": shut, a point reaches the other jaw's edge")
				d:_jaws(1)
				ok(math.abs(d.barTop.Size.Y.Scale - d.barShare) < 1e-6 and not d.jawTop.Visible, sc[1] .. ": at rest, the bars alone")
				table.insert(notes, string.format("%s: bars %.1f %%, %d teeth, %.0f px wide, %.0f px tall", sc[1], d.barShare * 100, T, w / T, biggest))
				d.jawX = nil
				if n % 2 == 0 then
					task.wait()
				end
			end
			-- what it costs while the teeth are changing: every slope written
			d.barsGui = real
			d:_fitScreen()
			local c0 = os.clock()
			for i = 1, 200 do
				d:_jaws(J.FlatFrom + (1 - J.FlatFrom) * i / 201)
			end
			table.insert(notes, string.format("the jaws' writes while the teeth flatten: %.0f us a frame on this PC, %d frames", (os.clock() - c0) / 200 * 1e6, #d.slopes))
			-- no teeth at all, one word
			local was = J.Teeth
			J.Teeth = 0
			local e0, t0 = Config.jawShape(1920, 1080, 0.128, 0)
			local e1, t1 = Config.jawShape(1920, 1080, 0.128, 1)
			J.Teeth = was
			ok(e0 == 0.5 and t0 == 0 and math.abs(e1 - 0.128) < 1e-6 and t1 == 0, "Teeth 0: a straight split", e0)
			d.jawX = 0
			d:stop()
		end)
		ok(tested, "ran")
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
