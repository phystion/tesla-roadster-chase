--!strict
-- RaceMoments (ui agent, races local copy 2026-11-06): the big race moments, centred on the screen.
--   * RACE IN 3, 2, 1 (user: "players when races starts gets a Race in: 3, etc timer with sfx"): from the "count" message
--     ({ at } = the server time of the teleport). Each number pops in with a beep, synced to the server clock (a late
--     message starts at the number it is at). Over a soft dark band: RACE IN with the police light bar, the number, the track.
--   * The start lights at the grid ("grid" { goAt }, or RaceStartAt): a smoked gantry over the moment band, three red lights,
--     a hairline, a green one (each in a dark cup with a chrome rim); the reds snap on one by one with a low beep (a white-hot
--     middle, a glow round them, a small pop), then at goAt the green and a big GO with the high beep and a whoosh.
--   * Finishing ("finish" { pos, time, cash, ms?, best?, prev?, rank?, record? }): FINISHED, "1ST" (gold / silver / bronze, the
--     rest white), the time (m:ss.mmm when the server sends ms) and the cash; 1ST plays the victory sting, the rest the game's
--     reward stinger. A new best on this map (third pass, the boards): NEW BEST (cyan) or NEW RECORD (gold: now the map's #1)
--     under it, with how much faster than my old best.
--   * The results card ("results" { rows = { { userId, name, pos, time, dnf, cash, best? } } }): a header over the track's
--     screenshot (RESULTS + the track), then one row a racer: place, headshot, name (+ NEW BEST on a best), time (or DNF),
--     cash with the cash icon; my row lit. Closed at "end".
-- Redesign 2026-11-06 (user: "dont use icons ... make it look cleaner and more presentible"): no kind / clock / podium icons.
-- No buttons here (nothing to tap over the touch controls); the cards draw over the world only for a few seconds.
local Players = game:GetService("Players")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local RaceKit = require(script.Parent:WaitForChild("RaceKit"))
local RaceUIConfig = require(UIKit.Shared:WaitForChild("Race"):WaitForChild("RaceUIConfig"))

local C = UIKit.C
local RC = RaceUIConfig.Color
local T = RaceUIConfig.Time
local TS = RaceUIConfig.TrackShots
local frame, list, corner, new, tween = UIKit.frame, UIKit.list, UIKit.corner, UIKit.new, UIKit.tween
local X = Enum.AutomaticSize.X
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right

local RaceMoments = {}

local token = { count = 0, lights = 0, finish = 0 }
RaceMoments.debugHold = false -- the preview tool: GO and the "1ST" moment stay on screen (screenshots)
local holders: { [string]: Frame? } = {}
local lightsBand: Frame? = nil -- (the start lights' band, faded with them after GO)

local function now(): number
	local rc = RaceKit.rc()
	return if rc then rc.now() else workspace:GetServerTimeNow()
end

local function root(): Frame
	return RaceKit.layer("RoadsterRace", 51)
end

local function clearOne(name: string)
	local h = holders[name]
	if h then
		h:Destroy()
		holders[name] = nil
	end
end

local function trackOf(id: any): any
	local rc = RaceKit.rc()
	return rc and rc.track(id)
end

-- waits until server time t (or the token moved on); false = cancelled
local function waitUntil(key: string, my: number, t: number): boolean
	while now() < t do
		if (token :: any)[key] ~= my then
			return false
		end
		task.wait(math.min(0.03, math.max(0.005, t - now())))
	end
	return (token :: any)[key] == my
end

-- Fades every text and filled frame under `h` out over `t` s.
local function fadeAll(h: Instance, t: number)
	for _, d in h:GetDescendants() do
		if d:IsA("TextLabel") then
			tween(d, t, { TextTransparency = 1, TextStrokeTransparency = 1 })
		elseif d:IsA("ImageLabel") then
			tween(d, t, { ImageTransparency = 1, BackgroundTransparency = 1 })
		elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
			tween(d, t, { BackgroundTransparency = 1 })
		elseif d:IsA("UIStroke") then
			tween(d, t, { Transparency = 1 })
		end
	end
end

-- A small caps heading with the police light bar under it, centred (RACE IN, FINISHED). Returns the holder.
local function heading(parent: Instance, str: string, size: number, y: number, z: number): Frame
	local h = frame(parent, { Name = "Heading", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.new(1, 0, 0, size + 10), ZIndex = z })
	RaceKit.caps(h, str, size, RC.text, { Name = "Caption", Size = UDim2.new(1, 0, 0, size + 4), TextXAlignment = CENTER, ZIndex = z }, true)
	RaceKit.lightBar(h, math.floor(size * 3.4), 2, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, size + 7), ZIndex = z })
	return h
end

---------------------------------------------------------------------------------------------
-- RACE IN 3, 2, 1
---------------------------------------------------------------------------------------------
function RaceMoments.count(data: any)
	if type(data) ~= "table" then
		return
	end
	local at = tonumber(data.at) or (now() + 3)
	token.count += 1
	local my = token.count
	clearOne("count")
	clearOne("results")
	clearOne("finish")
	local P = RaceKit.phone()
	local big = if P then RaceUIConfig.Size.count.phone else RaceUIConfig.Size.count.pc
	local capS = if P then 15 else 21 -- (RACE IN reads with the number: about a seventh of its size)
	local nameS = if P then 16 else 22
	local hgt = math.floor(big * 1.95)
	local h = frame(root(), {
		Name = "RaceIn", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.new(1, 0, 0, hgt), ZIndex = 10,
	})
	holders.count = h
	local band = RaceKit.bandBehind(h, 0.5)
	heading(h, "RACE IN", capS, math.floor(big * 0.12), 10)
	local num, sc = RaceKit.bigText(h, "", big, RC.text, {
		Name = "Number", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(big * 2, big * 1.15),
		ZIndex = 10,
	})
	local tr = trackOf(data.track)
	local kind = if tr then tr.kind else RaceUIConfig.kindOf(data.track)
	local row = frame(h, {
		Name = "Track", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -math.floor(big * 0.1)), AutomaticSize = X,
		Size = UDim2.fromOffset(0, nameS + 8), ZIndex = 10,
	})
	list(row, "x", if P then 8 else 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	RaceKit.title(row, string.upper(tr and tr.name or tostring(data.track or "")), nameS, RC.text, {
		Name = "Name", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, ZIndex = 10,
	}, true)
	RaceKit.kindTag(row, kind, if P then 8 else 10, { LayoutOrder = 2, ZIndex = 10 })
	task.spawn(function()
		-- the number showing = whole seconds left (3, 2, 1); each new one pops and beeps
		local shown = -1
		while token.count == my do
			local left = at - now()
			if left <= 0 then
				break
			end
			local n = math.ceil(left)
			if n ~= shown and n <= 9 then
				shown = n
				num.Text = tostring(n)
				num.TextColor3 = if n == 1 then RC.gold else RC.text
				sc.Scale = 1.45
				num.TextTransparency = 0
				tween(sc, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
				RaceKit.play("beep")
			end
			task.wait(0.02)
		end
		if token.count == my then
			-- the teleport: the grid takes over (lights)
			fadeAll(h, 0.2)
			tween(band, 0.2, { BackgroundTransparency = 1 })
			task.wait(0.2)
			if token.count == my then
				clearOne("count")
			end
		end
	end)
end

---------------------------------------------------------------------------------------------
-- Start lights
---------------------------------------------------------------------------------------------
-- The gantry (second pass 2026-11-06, user: "light ui needs to be improved"): a smoked housing with the chrome catch light
-- and a soft shadow over the moment band; every light sits in a dark cup inside a chrome rim, its lens darker at the top and
-- brighter low like a real lens, with a glass glint. Lit = the lens in its colour, a white-hot middle, a glow on the housing
-- round it and a small pop; LEDs snap on (no fades: the preview shows them as they are). Three reds, a hairline, the green.
-- Every size is a multiple of the lens (RaceUIConfig.Size.lens), so phones keep the same look smaller.
local LIGHT = {
	cup = 1.32, rim = 1.44, gap = 0.34, pad = 0.44, split = 0.42, -- x the lens diameter
	-- the glow round a lit lens: discs stacked from wide and faint to small and strong, so it falls off softly (no rings);
	-- the widest stays inside the housing
	halo = { 1.92, 1.76, 1.62, 1.5, 1.4 }, haloT = { 0.95, 0.93, 0.9, 0.87, 0.83 },
	-- the white-hot middle the same way (size x lens, transparency, how white)
	core = { 0.86, 0.68, 0.5, 0.32 }, coreT = { 0.72, 0.6, 0.42, 0.2 }, coreWhite = { 0.2, 0.42, 0.65, 0.88 },
	cupColor = Color3.fromRGB(7, 8, 10),
	rimTop = Color3.fromRGB(118, 126, 138), rimBottom = Color3.fromRGB(20, 22, 26),
}

local function lerpC(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

local function disc(parent: Instance, name: string, size: number, col: Color3, tr: number, z: number): Frame
	local f = frame(parent, {
		Name = name, BackgroundTransparency = tr, BackgroundColor3 = col, Size = UDim2.fromOffset(size, size),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = z,
	})
	corner(f, "full")
	return f
end

-- The lens colour as a lens: darker under the hood (top), brighter where the light pools (bottom).
local function paintLens(l: any, col: Color3)
	l.grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, lerpC(col, Color3.new(0, 0, 0), 0.38)),
		ColorSequenceKeypoint.new(0.55, col),
		ColorSequenceKeypoint.new(1, lerpC(col, Color3.new(1, 1, 1), 0.16)),
	})
	l.stroke.Color = RaceUIConfig.shade(col, 0.42)
end

-- One light: halo discs (lit only) behind a chrome rim, the cup, the lens with its hot middle and glint. Centred at (cx, cy).
local function lamp(parent: Instance, d: number, cx: number, cy: number, on: Color3, off: Color3): any
	local box = frame(parent, {
		Name = "Lamp", Size = UDim2.fromOffset(math.floor(d * LIGHT.halo[1]), math.floor(d * LIGHT.halo[1])),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), ZIndex = 11,
	})
	local pop = new("UIScale", { Name = "Pop" }, box)
	local halos = {}
	for i, k in LIGHT.halo do
		halos[i] = disc(box, "Halo" .. i, math.floor(d * k), on, 1, 11)
	end
	local rim = disc(box, "Rim", math.floor(d * LIGHT.rim), Color3.new(1, 1, 1), 0, 12)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(LIGHT.rimTop, LIGHT.rimBottom) }, rim)
	local cup = disc(box, "Cup", math.floor(d * LIGHT.cup), LIGHT.cupColor, 0, 13)
	local lens = disc(cup, "Lens", d, Color3.new(1, 1, 1), 0, 14)
	local grad = new("UIGradient", { Rotation = 90 }, lens)
	local stroke = RaceKit.stroke(lens, RaceUIConfig.shade(off, 0.42), math.max(1, math.floor(d * 0.04)))
	local cores = {}
	for i, k in LIGHT.core do
		cores[i] = disc(lens, "Core" .. i, math.floor(d * k), lerpC(on, Color3.new(1, 1, 1), LIGHT.coreWhite[i]), 1, 15)
	end
	local glint = frame(lens, {
		Name = "Glass", BackgroundTransparency = 0.8, BackgroundColor3 = C.white, Size = UDim2.fromScale(0.56, 0.24),
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.42, 0.1), ZIndex = 16,
	})
	corner(glint, "full")
	local l = { box = box, pop = pop, halos = halos, lens = lens, grad = grad, stroke = stroke, cores = cores, glint = glint, on = on, off = off, lit = false }
	paintLens(l, off)
	return l
end

-- Lights a lamp (its colour, the hot middle, the glow, a pop) or puts it out.
local function setLamp(l: any, lit: boolean)
	if l.lit == lit then
		return
	end
	l.lit = lit
	paintLens(l, if lit then l.on else l.off)
	for i, hd in l.halos do
		hd.BackgroundTransparency = if lit then LIGHT.haloT[i] else 1
	end
	for i, c in l.cores do
		c.BackgroundTransparency = if lit then LIGHT.coreT[i] else 1
	end
	l.glint.BackgroundTransparency = if lit then 0.64 else 0.8
	if lit then
		l.pop.Scale = 1.14
		tween(l.pop, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

function RaceMoments.grid(data: any)
	local goAt = (type(data) == "table" and tonumber(data.goAt)) or nil
	if not goAt then
		local rc = RaceKit.rc()
		goAt = rc and tonumber(rc.attr("RaceStartAt")) or (now() + T.GridHoldFallback)
	end
	token.lights += 1
	local my = token.lights
	token.count += 1 -- (a late count still on screen goes)
	clearOne("count")
	clearOne("lights")
	local P = RaceKit.phone()
	local d = if P then RaceUIConfig.Size.lens.phone else RaceUIConfig.Size.lens.pc
	local cup = math.floor(d * LIGHT.cup)
	local gap = math.floor(d * LIGHT.gap)
	local pad = math.floor(d * LIGHT.pad)
	local split = math.floor(d * LIGHT.split)
	local w = cup * 4 + gap * 3 + split + pad * 2
	local hgt = cup + pad * 2
	local r = math.floor(hgt * 0.32)
	local goSize = if P then 72 else 104
	local h = frame(root(), {
		Name = "Lights", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34),
		Size = UDim2.fromOffset(w + 80, hgt + 10 + goSize * 1.1), ZIndex = 10,
	})
	holders.lights = h
	local band = RaceKit.bandBehind(h, 0.42)
	local gantry = frame(h, { Name = "Gantry", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(w, hgt), ZIndex = 10 })
	RaceKit.dropShadow(gantry, r, 5)
	local face = RaceKit.glass(gantry, { Name = "Housing", Size = UDim2.fromScale(1, 1), ZIndex = 10 }, r, RC.glass, 0.04)
	local cy = math.floor(hgt / 2)
	local reds = {}
	for i = 1, 3 do
		reds[i] = lamp(face, d, pad + cup / 2 + (i - 1) * (cup + gap), cy, RC.red, RC.redOff)
	end
	-- a hairline between the reds and GO
	frame(face, {
		Name = "Split", BackgroundTransparency = 0.25, BackgroundColor3 = RC.line, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 11,
		Size = UDim2.fromOffset(1, math.floor(hgt * 0.46)), Position = UDim2.fromOffset(math.floor(pad + cup * 3 + gap * 2 + (gap + split) / 2), cy),
	})
	local green = lamp(face, d, pad + cup / 2 + 3 * (cup + gap) + split, cy, RC.green, RC.greenOff)
	local goText, goScale = RaceKit.bigText(h, "GO", goSize, RC.green, {
		Name = "Go", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, hgt + 8), Size = UDim2.fromOffset(w + 80, goSize * 1.1),
		ZIndex = 11,
	})
	goText.TextTransparency = 1
	goText.TextStrokeTransparency = 1
	lightsBand = band
	task.spawn(function()
		local hold = goAt - now()
		local step = math.clamp((hold - 0.15) / 3, T.LightStepMin, T.LightStepMax)
		for i = 1, 3 do
			local t = goAt - (4 - i) * step
			if not waitUntil("lights", my, t) then
				return
			end
			setLamp(reds[i], true)
			RaceKit.play("beep")
		end
		if not waitUntil("lights", my, goAt) then
			return
		end
		RaceMoments.goNow(my, reds, green, goText, goScale)
	end)
end

-- GO (from the lights' own clock, or the server's "go" when the lights missed it).
function RaceMoments.goNow(my: number, reds: { any }, green: any, goText: TextLabel, goScale: UIScale)
	if token.lights ~= my or (holders.lights and holders.lights:GetAttribute("Gone")) then
		return
	end
	local h = holders.lights
	if h then
		h:SetAttribute("Gone", true)
	end
	for _, rl in reds do
		setLamp(rl, false)
	end
	setLamp(green, true)
	goText.TextTransparency = 0
	goText.TextStrokeTransparency = 0.25
	goScale.Scale = 1.6
	tween(goScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	RaceKit.play("go")
	RaceKit.play("whoosh")
	task.delay(T.GoShow, function()
		if token.lights ~= my or RaceMoments.debugHold then
			return
		end
		local hh = holders.lights
		if hh then
			fadeAll(hh, 0.3)
			if lightsBand and lightsBand.Parent then
				tween(lightsBand, 0.3, { BackgroundTransparency = 1 })
			end
			tween(hh, 0.3, { Position = UDim2.fromScale(0.5, 0.2) })
			task.wait(0.3)
			if token.lights == my then
				clearOne("lights")
			end
		end
	end)
end

function RaceMoments.go(data: any)
	-- the lights run on their own clock to goAt; a "go" with no lights on screen (joined late) shows GO alone
	local h = holders.lights
	if h and not h:GetAttribute("Gone") then
		return
	end
	if not h then
		RaceMoments.grid({ goAt = now() })
	end
end

---------------------------------------------------------------------------------------------
-- Finish
---------------------------------------------------------------------------------------------
function RaceMoments.finish(data: any)
	if type(data) ~= "table" then
		return
	end
	token.finish += 1
	local my = token.finish
	clearOne("finish")
	local P = RaceKit.phone()
	local pos = tonumber(data.pos)
	local bigS = if P then 80 else 116
	local capS = if P then 14 else 19
	local lineS = if P then 20 else 28
	local best = data.best == true
	local record = best and data.record == true
	local tagS = if P then 11 else 14
	local tagH = if best then math.floor(tagS * 1.75 + 0.5) + (if P then 8 else 12) else 0
	local hgt = capS + 12 + math.floor(bigS * 1.02) + lineS + 22 + tagH
	local h = frame(root(), {
		Name = "Finish", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.new(1, 0, 0, hgt + 24), ZIndex = 10,
	})
	holders.finish = h
	local band = RaceKit.bandBehind(h, 0.45)
	heading(h, "FINISHED", capS, 10, 10)
	local col = RaceUIConfig.posColor(pos)
	local big, sc = RaceKit.bigText(h, if pos and pos > 0 then RaceUIConfig.ordinal(pos) else "DNF", bigS, col, {
		Name = "Place", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, capS + 14), Size = UDim2.fromOffset(if P then 360 else 520, math.floor(bigS * 1.02)),
		ZIndex = 10,
	})
	big.TextStrokeTransparency = 0.15
	sc.Scale = 2
	tween(sc, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)
	local row = frame(h, {
		Name = "Line", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, capS + 14 + math.floor(bigS * 1.02) + 2),
		AutomaticSize = X, Size = UDim2.fromOffset(0, lineS + 8), ZIndex = 10,
	})
	list(row, "x", if P then 16 else 24, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local ms = tonumber(data.ms)
	RaceKit.title(row, if ms then RaceUIConfig.boardTime(ms) else RaceUIConfig.raceTime(data.time), lineS, if best then (if record then RC.record else RC.best) else RC.text, {
		Name = "Time", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1, ZIndex = 10,
	}, true)
	if tonumber(data.cash) and data.cash > 0 then
		local money = ShopIcons.money(row, data.cash, lineS, RC.green, "+", nil, { LayoutOrder = 2 })
		for _, d in money:GetDescendants() do
			if d:IsA("TextLabel") then
				d.FontFace = RaceKit.F.title
				d.TextStrokeColor3 = RC.ink
				d.TextStrokeTransparency = 0.4
			end
		end
	end
	RaceKit.z(row, 10)
	-- a new best on this map: NEW BEST (cyan) / NEW RECORD (gold), and how much faster than my old best
	if best then
		local tagRow = frame(h, {
			Name = "Best", AnchorPoint = Vector2.new(0.5, 0), AutomaticSize = X, Size = UDim2.fromOffset(0, math.floor(tagS * 1.75 + 0.5) + 2),
			Position = UDim2.new(0.5, 0, 0, capS + 14 + math.floor(bigS * 1.02) + 2 + lineS + 8 + (if P then 6 else 10)), ZIndex = 10,
		})
		list(tagRow, "x", if P then 8 else 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		local col = if record then RC.record else RC.best
		local tag = RaceKit.pill(tagRow, if record then "NEW RECORD" else "NEW BEST", col, tagS, { LayoutOrder = 1, ZIndex = 10 })
		tag.BackgroundTransparency = 0.05
		local gain = RaceUIConfig.gain(ms, tonumber(data.prev))
		if gain then
			local g = RaceKit.text(tagRow, gain, tagS + 3, col, {
				Name = "Gain", AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 10,
			}, true)
			g.FontFace = RaceKit.F.time
		end
		RaceKit.z(tagRow, 10)
		local tsc = new("UIScale", { Name = "Pop", Scale = 0.4 }, tagRow)
		task.delay(0.35, function()
			if tsc.Parent then
				tween(tsc, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end)
	end
	RaceKit.play(if pos == 1 then "win" else "finish")
	task.delay(T.FinishShow, function()
		if token.finish == my and holders.finish == h and not RaceMoments.debugHold then
			fadeAll(h, 0.35)
			tween(band, 0.35, { BackgroundTransparency = 1 })
			task.wait(0.4)
			if holders.finish == h then
				clearOne("finish")
			end
		end
	end)
end

---------------------------------------------------------------------------------------------
-- Results
---------------------------------------------------------------------------------------------
function RaceMoments.results(data: any)
	if type(data) ~= "table" or type(data.rows) ~= "table" then
		return
	end
	clearOne("results")
	local P = RaceKit.phone()
	local rows = table.clone(data.rows)
	table.sort(rows, function(a, b)
		local pa = if a.dnf then 1e6 else (tonumber(a.pos) or 1e5)
		local pb = if b.dnf then 1e6 else (tonumber(b.pos) or 1e5)
		return pa < pb
	end)
	local n = math.min(#rows, 8)
	local rowH = if P then 30 else 40
	local gap = if P then 4 else 6
	local headH = if P then 46 else 70
	local pad = if P then 8 else 12
	local W = if P then 376 else 560 -- (phones: clear of the steering pad and the pedals, measured on iPhone 13)
	local H = pad + headH + pad + n * (rowH + gap) - gap + pad -- (the same margin under the last row as round the header)
	local layer = root()
	local avail = RaceKit.size(layer).Y
	local fitK = if avail > 50 and H > avail - 16 then (avail - 16) / H else 1
	local holder = frame(layer, { Name = "Results", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), ZIndex = 8 })
	holders.results = holder
	local pop = new("UIScale", { Name = "Pop", Scale = fitK * 0.85 }, holder)
	RaceKit.dropShadow(holder, 16, 5)
	local face = RaceKit.glass(holder, { Name = "Face", Size = UDim2.fromScale(1, 1), ZIndex = 8 }, 16, RC.panelBottom, 0.04)
	-- header: RESULTS and the track over its screenshot
	local tr = trackOf(data.track)
	local head = RaceKit.trackShot(face, tr or data.track, {
		Name = "Head", Position = UDim2.fromOffset(pad, pad), Size = UDim2.new(1, -pad * 2, 0, headH), radius = 12, transparency = TS.banner,
		scrim = "left", ZIndex = 9,
	})
	local blk = frame(head, {
		Name = "Text", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, if P then 10 else 16, 0.5, 0), Size = UDim2.new(1, -32, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 12,
	})
	list(blk, "y", if P then 1 else 3, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	RaceKit.caps(blk, "RESULTS", if P then 9 else 11, RC.blue, { Size = UDim2.new(1, 0, 0, (if P then 9 else 11) + 4), LayoutOrder = 1, ZIndex = 12 }, true)
	RaceKit.title(blk, string.upper(tr and tr.name or tostring(data.track or "")), if P then 17 else 24, RC.text, {
		Size = UDim2.new(1, 0, 0, (if P then 17 else 24) + 6), LayoutOrder = 2, ZIndex = 12, TextTruncate = Enum.TextTruncate.AtEnd,
	}, true)
	local me = Players.LocalPlayer and Players.LocalPlayer.UserId or 0
	local textS = if P then 12 else 15
	local posW = if P then 40 else 56
	local timeW = if P then 66 else 92
	local cashW = if P then 76 else 108
	for i = 1, n do
		local r = rows[i]
		local mine = tonumber(r.userId) == me
		local y = headH + pad * 2 + (i - 1) * (rowH + gap)
		local row = frame(face, {
			Name = "Row" .. i, BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1),
			Size = UDim2.new(1, -pad * 2, 0, rowH), Position = UDim2.fromOffset(pad, y), ZIndex = 9,
		})
		corner(row, 10)
		RaceKit.tone(row, if mine then RC.cardHi else RC.card)
		RaceKit.stroke(row, if mine then RC.cyan else RaceUIConfig.shade(RC.card, 0.55), if mine then 1.5 else 1)
		local pos = tonumber(r.pos)
		local posCol = if r.dnf then RC.faint else RaceUIConfig.posColor(pos)
		RaceKit.title(row, if r.dnf or not pos then "-" else RaceUIConfig.ordinal(pos), textS + 2, posCol, {
			Name = "Place", Size = UDim2.fromOffset(posW, rowH), Position = UDim2.fromOffset(4, 0), TextXAlignment = CENTER, ZIndex = 10,
		})
		local avS = rowH - 8
		local av = RaceKit.avatar(row, tonumber(r.userId) or 0, avS, if pos == 1 and not r.dnf then RC.gold elseif mine then RC.cyan else nil,
			UDim2.fromOffset(posW + 8 + avS / 2, rowH / 2))
		RaceKit.z(av, 10)
		local nameX = posW + 8 + avS + 10
		-- a new best on this map (third pass, the boards): a NEW BEST tag at the end of the name's space
		local tagW = 0
		if r.best == true and not r.dnf then
			local tagS = if P then 8 else 10
			local tag = RaceKit.pill(row, "NEW BEST", RC.best, tagS, {
				Name = "Best", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -(cashW + timeW + 14), 0.5, 0), ZIndex = 10,
			})
			tagW = RaceKit.textWidth("NEW BEST", tagS) + math.floor(tagS * 1.5 + 0.5) + (if P then 6 else 10)
			local _ = tag
		end
		local nm = RaceKit.text(row, tostring(r.name or ""), textS, if mine then RC.text else RC.sub, {
			Name = "Name", Size = UDim2.new(1, -(nameX + timeW + cashW + 16 + tagW), 1, 0), Position = UDim2.fromOffset(nameX, 0), ZIndex = 10,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		nm.FontFace = RaceKit.F.body
		local tl = RaceKit.text(row, if r.dnf then "DNF" else RaceUIConfig.raceTime(r.time), textS, if r.dnf then RC.police else RC.text, {
			Name = "Time", Size = UDim2.fromOffset(timeW, rowH), Position = UDim2.new(1, -(cashW + timeW + 8), 0, 0), TextXAlignment = RIGHT, ZIndex = 10,
		})
		tl.FontFace = RaceKit.F.time
		local cash = tonumber(r.cash) or 0
		if cash > 0 then
			local m = ShopIcons.money(row, cash, textS, RC.green, nil, nil, {
				AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
			})
			RaceKit.z(m, 10)
		end
	end
	tween(pop, 0.3, { Scale = fitK }, Enum.EasingStyle.Back)
end

function RaceMoments.close()
	token.count += 1
	token.lights += 1
	token.finish += 1
	for name in holders do
		clearOne(name)
	end
end

---------------------------------------------------------------------------------------------
-- Back home: the winnings fly into the balance (fourth pass, user: "when you come back from race have a vfx that shows the
-- money + you got and it going into your balence")
---------------------------------------------------------------------------------------------
-- The server pays at the finish; the HUD holds that credit off its balance (Hud:holdCash: no "+$x" pop, the balance stays
-- where it was) until the trip home. Then "+[cash] 1,234" pops up in the middle with a soft green glow, waits a moment,
-- and flies into the HUD's balance trailed by a few cash icons; as it lands the HUD lets the held credit go
-- (Hud:releaseCash), so the balance counts up from there, the bar flashes and the coin sound plays. Nothing when nothing
-- was won (no credit held). If the balance can't be seen (HIDE HUD) the money fades where it is and the balance just
-- counts up.
local payoutToken = 0
RaceMoments.debugPayout = nil :: any -- the preview tool: { amount } stands in for the HUD's held credit

-- RaceController at "finish" (cash > 0): hold it off the balance.
function RaceMoments.holdPay(cash: number)
	local hud = RaceKit.hud()
	if hud and hud.holdCash then
		local ok, err = pcall(hud.holdCash, hud, cash)
		if not ok then
			warn("[RaceMoments] holdCash:", err)
		end
	end
end

local function heldNow(): number
	local d = RaceMoments.debugPayout
	if d then
		return tonumber(d.amount) or 0
	end
	local hud = RaceKit.hud()
	return if hud and hud.heldCash then (tonumber(hud:heldCash()) or 0) else 0
end

local function releaseNow()
	if RaceMoments.debugPayout then
		RaceMoments.debugPayout.released = (RaceMoments.debugPayout.released or 0) + 1
		return
	end
	local hud = RaceKit.hud()
	if hud and hud.releaseCash then
		pcall(hud.releaseCash, hud)
	end
end

-- Where the balance's amount is on screen (the HUD's cash label: the middle of its digits), in the race layer's units, and
-- the cash bar's centre and size (the flash); nil when it can't be seen (HIDE HUD, a hidden HUD).
local function balanceSpot(r: Frame): (Vector2?, Vector2?, Vector2?)
	local hud = RaceKit.hud()
	local g = hud and hud.cashValue
	if not g or not g.Parent then
		return nil, nil, nil
	end
	local cur: Instance? = g
	while cur and cur:IsA("GuiObject") do
		if not (cur :: GuiObject).Visible or (cur:IsA("CanvasGroup") and (cur :: CanvasGroup).GroupTransparency > 0.95) then
			return nil, nil, nil
		end
		cur = cur.Parent
	end
	local sg = g:FindFirstAncestorOfClass("ScreenGui")
	if sg and not sg.Enabled then
		return nil, nil, nil
	end
	local pos, size = RaceKit.rectIn(r, g)
	if not pos or not size or size.X < 1 then
		return nil, nil, nil
	end
	local drawn = math.min(size.X, tonumber(hud.cashDrawnW) or size.X)
	local to = Vector2.new(pos.X + drawn / 2, pos.Y + size.Y / 2)
	local bpos, bsize = RaceKit.rectIn(r, hud.cashBar)
	if bpos and bsize then
		return to, bpos + bsize / 2, bsize
	end
	return to, to, size
end

-- RaceController at "end" (back in the city).
function RaceMoments.payout()
	payoutToken += 1
	local my = payoutToken
	task.delay(T.PayoutDelay, function()
		if payoutToken ~= my then
			return
		end
		local amount = math.floor(heldNow())
		if amount <= 0 then
			return
		end
		clearOne("payout")
		local P = RaceKit.phone()
		local r = root()
		local s = RaceKit.scale()
		local view = r.AbsoluteSize / s
		local start = Vector2.new(view.X * 0.5, view.Y * 0.4)
		local size = if P then 34 else 52
		-- (a point: the money is centred on it, and the pop / the shrink in flight scale round it)
		local h = frame(r, {
			Name = "Payout", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(start.X, start.Y), Size = UDim2.fromOffset(0, 0),
			ZIndex = 20,
		})
		holders.payout = h
		-- a soft green glow behind the money (wide and faint to small and strong)
		local glow = frame(h, { Name = "Glow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0), ZIndex = 19 })
		local glows = {}
		for i, k in { 4.2, 3.0, 1.9 } do
			table.insert(glows, disc(glow, "G" .. i, math.floor(size * k), RC.green, 1, 19))
		end
		local money = ShopIcons.money(h, amount, size, RC.green, "+", nil, { Name = "Money", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		for _, d in money:GetDescendants() do
			if d:IsA("TextLabel") then
				d.FontFace = RaceKit.F.title
				d.TextStrokeColor3 = RC.ink
				d.TextStrokeTransparency = 0.25
			end
		end
		RaceKit.z(h, 20)
		RaceKit.z(glow, 19)
		local pop = new("UIScale", { Name = "Pop", Scale = 0.5 }, h)
		tween(pop, 0.32, { Scale = 1 }, Enum.EasingStyle.Back)
		for i, g in glows do
			tween(g, 0.3, { BackgroundTransparency = ({ 0.93, 0.88, 0.8 })[i] })
		end
		RaceKit.playUI("confirm")
		task.wait(T.PayoutHold)
		if payoutToken ~= my or holders.payout ~= h then
			releaseNow()
			return
		end
		local to, barAt, barSize = balanceSpot(r)
		for _, g in glows do
			tween(g, 0.2, { BackgroundTransparency = 1 })
		end
		if not to then
			-- the balance can't be seen: the money fades where it is, the balance counts up
			fadeAll(h, 0.35)
			releaseNow()
			task.wait(0.4)
			if holders.payout == h then
				clearOne("payout")
			end
			return
		end
		-- the flight: the money shrinks into the balance, a few cash icons trailing it
		local fly = T.PayoutFly
		local target = to :: Vector2
		tween(h, fly, { Position = UDim2.fromOffset(target.X, target.Y) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween(pop, fly, { Scale = 0.32 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local trail = {}
		local coinS = math.floor(size * 0.7)
		for i = 1, 5 do
			-- (each a point too, the icon centred on it; its UIScale shrinks it in flight)
			local c = frame(r, {
				Name = "Coin" .. i, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(0, 0),
				Position = UDim2.fromOffset(start.X + (i - 3) * size * 0.4, start.Y + ((i % 2) * 2 - 1) * size * 0.32), ZIndex = 18,
			})
			ShopIcons.draw("cash", c, coinS, RC.green)
			RaceKit.z(c, 18)
			local cs = new("UIScale", { Name = "Shrink", Scale = 0.85 }, c)
			table.insert(trail, c)
			task.delay(0.05 * i, function()
				if c.Parent then
					tween(c, fly, { Position = UDim2.fromOffset(target.X, target.Y) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
					tween(cs, fly, { Scale = 0.35 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				end
			end)
		end
		task.wait(fly)
		-- landed: the balance counts up from here, the bar flashes, the coin sound
		releaseNow()
		RaceKit.playUI("coin")
		RaceKit.playUI("coin2")
		local bs = (barSize or Vector2.new(size * 4, size)) :: Vector2
		local bc = (barAt or target) :: Vector2
		local flash = frame(r, {
			Name = "PayoutFlash", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(bc.X, bc.Y),
			Size = UDim2.fromOffset(bs.X + 8, bs.Y + 6), BackgroundTransparency = 0.5, BackgroundColor3 = RC.green, ZIndex = 17,
		})
		corner(flash, if P then 10 else 12)
		tween(flash, 0.5, { BackgroundTransparency = 1, Size = UDim2.fromOffset(bs.X + 26, bs.Y + 18) })
		if holders.payout == h then
			clearOne("payout")
		end
		for i, c in trail do
			task.delay(0.05 * i, function()
				c:Destroy()
			end)
		end
		task.delay(0.55, function()
			flash:Destroy()
		end)
	end)
end

-- Out of the race without an "end" (left, kicked): everything but a results card still due to show.
function RaceMoments.closeUnlessResults()
	token.count += 1
	token.lights += 1
	for _, name in { "count", "lights" } do
		clearOne(name)
	end
end

function RaceMoments.debugHolders(): { [string]: Frame? }
	return holders
end

return RaceMoments
