--!strict
-- IntroLoading: the premiere's loading screen, over its black while the crowd is built and drawn behind it (2026-11-07, user: "since the initial
-- animation takes so long to load can you have a loading screen in between the black screen"). The join's loading screen's look
-- (ReplicatedFirst.LoadingScreen: the charcoal-to-black gradient with darkened sides, the logo, the smoked-glass bar with the red tail-light
-- fill; ProgressConfig.Branding), no text. Driven through UIController.introLoading by MenuController / Cinematic:
--   begin()          the black is up and the premiere is being made: shown only once the black has lasted SHOW_AFTER s (a short wait never
--                    flashes it), fading in over the black in FADE_IN s
--   hold()           everything is in: the bar fills; if it is on screen, waits until it has been up MIN_SHOWN s (readable) and the bar is
--                    full; if it never came up, it now never will
--   reveal(seconds)  fades it out over the premiere's first frame; true = it was on screen (UIController then takes the black away under it)
--   hide()           gone (skip, cancel, a failure), a quick fade if it was up
-- The bar follows IntroCast.progress(): people built of the cast, the download queue after them, the 6 moments drawn behind the black and the
-- queue at the end. Inside a stage it creeps toward 90 % of the stage (never reaching it) while the work goes on, so it never stands still and
-- never says done before hold().
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local IntroLoading = {}

IntroLoading.SHOW_AFTER = 0.3 -- s of black before it comes up
IntroLoading.FADE_IN = 0.2 -- s, over the black
IntroLoading.MIN_SHOWN = 0.8 -- s on screen at least (its fade in counted) before it lets the premiere open
IntroLoading.FULL_WAIT = 0.4 -- s at most for the bar to show full in hold()
IntroLoading.HIDE_FADE = 0.25 -- s, hide() while it is up
IntroLoading.CREEP = 1.5 -- s: inside a stage the bar's gap to 90 % of the stage shrinks as CREEP / (CREEP + t) (slower and slower, never still)
-- the bar's stages (0 .. 1): people built, the venue streamed and their last downloads (until IntroCast.attach is done), the stage made
-- ready, the moments drawn, the last quiet queue
IntroLoading.STAGES = { build = { 0, 0.5 }, built = { 0.5, 0.6 }, attached = { 0.6, 0.66 }, settle = { 0.66, 0.95 }, final = { 0.95, 1 } }

local LOGO_ASPECT = 1024 / 462 -- MenuKit.Art.logo.px (read below when it can be)

local function shared(name: string): any
	local ok, m = pcall(function()
		local s = ReplicatedStorage:FindFirstChild("Shared")
		local x = s and s:FindFirstChild(name)
		return if x then require(x :: any) else nil
	end)
	return if ok then m else nil
end

-- Where the pieces go on a screen W x H (the join's loading screen's proportions, from the screen's height): the logo and the bar under it as one
-- block centred on the WHOLE screen (11-07, user: "tesla loading screen aafter pressing play isnt centered": it was centred in the safe area, so
-- Roblox's top bar pushed it down and a notch / title-safe edge sideways, and it sat 3 % of the height above that middle). safe = { x, y, w, h },
-- the area clear of Roblox's bar, a notch, a console's title-safe edge, in the same pixels: the block only shrinks to stay inside it, never moves.
-- Returns { logo = { x, y, w, h }, bar = { x, y, w, h } } in screen pixels.
function IntroLoading.layout(W: number, H: number, safe: { number }?): any
	local logoH = math.clamp(H * 0.3, 80, 300)
	local logoW = math.min(logoH * LOGO_ASPECT, W * 0.78)
	logoH = logoW / LOGO_ASPECT
	local gap = math.clamp(H * 0.055, 16, 60)
	local barW = logoW * 0.82
	local barH = math.clamp(math.floor(H * 0.022), 12, 24)
	local cx, cy = W / 2, H / 2
	-- the room either side of the centre inside the safe area: smaller than the block, and the block shrinks to it
	local halfW, halfH = cx, cy
	if safe and safe[3] > 1 and safe[4] > 1 then
		halfW = math.max(1, math.min(cx - safe[1], safe[1] + safe[3] - cx))
		halfH = math.max(1, math.min(cy - safe[2], safe[2] + safe[4] - cy))
	end
	local k = math.min(1, 2 * halfW / logoW, 2 * halfH / (logoH + gap + barH))
	if k < 1 then
		logoW, logoH, gap, barW = logoW * k, logoH * k, gap * k, barW * k
		barH = math.max(6, math.floor(barH * k))
	end
	local total = logoH + gap + barH
	local top = cy - total / 2
	local function px(v: number): number
		return math.floor(v + 0.5)
	end
	return {
		logo = { px(cx - logoW / 2), px(top), logoW, logoH },
		bar = { px(cx - barW / 2), px(top + logoH + gap), barW, barH },
	}
end

-- Where the bar may be now, from the work's progress (IntroCast.progress()): its floor (what is done: people built of the cast, the stage reached,
-- the moments drawn) and its cap (90 % of the current stage: never past what isn't done yet). A stage name: the bar creeps per stage.
function IntroLoading.span(p: any): (number, number, string)
	local S = IntroLoading.STAGES
	local function within(stage: { number }, done: number): (number, number)
		local lo, hi = stage[1], stage[2]
		return lo + (hi - lo) * math.clamp(done, 0, 1), lo + (hi - lo) * 0.9
	end
	if type(p) ~= "table" then
		local f, c = within(S.build, 0)
		return f, c, "?"
	end
	local phase = p.phase
	if phase == "build" then
		local f, c = within(S.build, (p.built or 0) / math.max(1, p.total or 1))
		return f, math.max(f, c), "build"
	elseif phase == "built" or phase == "attached" or phase == "final" then
		local f, c = within(S[phase], 0)
		return f, c, phase
	elseif phase == "settle" then
		local n = math.max(1, p.moments or 1)
		local lo, hi = S.settle[1], S.settle[2]
		local per = (hi - lo) / n
		local m = math.clamp((p.moment or 1) - 1, 0, n - 1)
		local f, c = within({ lo + per * m, lo + per * (m + 1) }, 0)
		return f, c, "settle" .. m
	elseif phase == "done" then
		return S.final[2], S.final[2], "done"
	end
	local f, c = within(S.build, 0)
	return f, c, "?"
end

local st: any = nil -- the one screen: { token, began, shownAt, gui, ... }
local token = 0

local function build(): any
	local player = Players.LocalPlayer
	local pg = player and player:FindFirstChildOfClass("PlayerGui")
	if not pg then
		return nil
	end
	local PC = shared("ProgressConfig")
	local B = (type(PC) == "table" and PC.Branding) or {}
	local okMK, MK = pcall(function()
		return require(script.Parent:FindFirstChild("MenuKit") :: any)
	end)
	local px = okMK and type(MK) == "table" and MK.Art and MK.Art.logo and MK.Art.logo.px
	if type(px) == "table" and (px[1] or 0) > 0 and (px[2] or 0) > 0 then
		LOGO_ASPECT = px[1] / px[2]
	end
	local function make(class: string, props: { [string]: any }, parent: Instance?): any
		local o: any = Instance.new(class :: any)
		for k, v in props do
			o[k] = v
		end
		if parent then
			o.Parent = parent
		end
		return o
	end
	-- the backdrop to the screen's edges (no safe insets: no bright strips round a notch); the logo and bar on the whole screen too (a second gui
	-- over it), centred on it; a third, empty gui with Roblox's safe insets only tells layout() how far they may reach
	local back = make("ScreenGui", {
		Name = "RoadsterIntroLoading", ResetOnSpawn = false, DisplayOrder = 101, IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = true,
	})
	local bg = make("Frame", { Name = "Screen", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, BackgroundTransparency = 1 }, back)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(34, 35, 39)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(19, 20, 23)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(5, 5, 6)),
		}),
	}, bg)
	local edges = {}
	for _, side in { 0, 1 } do
		local edge = make("Frame", {
			Name = "Edge", BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, AnchorPoint = Vector2.new(side, 0),
			Position = UDim2.fromScale(side, 0), Size = UDim2.fromScale(0.22, 1), BackgroundTransparency = 1,
		}, bg)
		make("UIGradient", {
			Rotation = if side == 0 then 0 else 180,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		}, edge)
		table.insert(edges, edge)
	end
	local front = make("ScreenGui", {
		Name = "RoadsterIntroLoadingFront", ResetOnSpawn = false, DisplayOrder = 102, IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local area = make("Frame", { Name = "Screen", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, front)
	local probe = make("ScreenGui", {
		Name = "RoadsterIntroLoadingSafe", ResetOnSpawn = false, DisplayOrder = 100, IgnoreGuiInset = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	})
	local safeArea = make("Frame", { Name = "Safe", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, probe)
	local logo = make("ImageLabel", { Name = "Logo", BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ImageTransparency = 1 }, area)
	if type(B.logo) == "string" and B.logo ~= "" then
		logo.Image = B.logo
	end
	local track = make("Frame", { Name = "Track", BackgroundTransparency = 1 }, area)
	local glass = make("Frame", { Name = "Glass", BackgroundColor3 = Color3.fromRGB(14, 18, 26), BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1) }, track)
	make("UICorner", { CornerRadius = UDim.new(0, 4) }, glass)
	local glassStroke = make("UIStroke", { Color = Color3.fromRGB(120, 128, 140), Transparency = 1, Thickness = 1 }, glass)
	local trackArt = make("ImageLabel", {
		Name = "GlassArt", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(56, 50, 968, 136), ImageTransparency = 1, Visible = false,
	}, track)
	if type(B.barTrack) == "string" and B.barTrack ~= "" then
		trackArt.Image = B.barTrack
		trackArt.Visible = true
		glass.Visible = false
	end
	local inner = make("Frame", { Name = "Inner", BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), ZIndex = 2 }, track)
	local clip = make("Frame", { Name = "Clip", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(0, 1) }, inner)
	local fill = make("Frame", { Name = "Fill", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, BackgroundTransparency = 1 }, clip)
	make("UICorner", { CornerRadius = UDim.new(0, 3) }, fill)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 14, 24)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 120, 120)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 14, 24)),
		}),
	}, fill)
	local fillArt = make("ImageLabel", { Name = "FillArt", BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Slice, ImageTransparency = 1, Visible = false }, clip)
	local fillPx = 0
	local fs = B.barFillSlice
	if type(B.barFill) == "string" and B.barFill ~= "" and type(B.barFillPx) == "number" and B.barFillPx > 0 and type(fs) == "table" then
		fillPx = B.barFillPx
		fillArt.Image = B.barFill
		fillArt.SliceCenter = Rect.new(fs[1] or 0, fs[2] or 0, fs[3] or 0, fs[4] or 0)
		fillArt.Visible = true
		fill.Visible = false
	end
	local function place()
		local a = area.AbsoluteSize
		if a.X < 2 or a.Y < 2 then
			return
		end
		local so, ss = safeArea.AbsolutePosition - area.AbsolutePosition, safeArea.AbsoluteSize
		local L = IntroLoading.layout(a.X, a.Y, if ss.X > 1 and ss.Y > 1 then { so.X, so.Y, ss.X, ss.Y } else nil)
		logo.Position = UDim2.fromOffset(L.logo[1], L.logo[2])
		logo.Size = UDim2.fromOffset(L.logo[3], L.logo[4])
		track.Position = UDim2.fromOffset(L.bar[1], L.bar[2])
		track.Size = UDim2.fromOffset(L.bar[3], L.bar[4])
	end
	area:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	safeArea:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	safeArea:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
	back.Parent = pg
	probe.Parent = pg
	front.Parent = pg
	place()
	-- how opaque everything is (0 = not there, 1 = fully up): each piece at its own resting transparency
	local function opacity(k: number)
		bg.BackgroundTransparency = 1 - k
		for _, e in edges do
			e.BackgroundTransparency = 1 - k
		end
		logo.ImageTransparency = 1 - k
		glass.BackgroundTransparency = 1 - k * 0.75
		glassStroke.Transparency = 1 - k * 0.65
		trackArt.ImageTransparency = 1 - k
		fill.BackgroundTransparency = 1 - k
		fillArt.ImageTransparency = 1 - k
	end
	local function setBar(v: number)
		clip.Size = UDim2.fromScale(math.clamp(v, 0, 1), 1)
		local a = inner.AbsoluteSize
		fill.Size = UDim2.fromOffset(a.X, a.Y)
		fillArt.Size = fill.Size
		if fillPx > 0 and a.Y > 1 then
			fillArt.SliceScale = a.Y / fillPx
		end
		local th = track.AbsoluteSize.Y
		if th > 1 then
			trackArt.SliceScale = th / 185 -- MenuKit.Art.secondary's px (as the join's loading screen)
		end
	end
	opacity(0)
	return { back = back, front = front, probe = probe, opacity = opacity, setBar = setBar, logo = logo, track = track, area = area, bg = bg }
end

local function destroyGui(s: any)
	if s.gui then
		pcall(function()
			s.gui.back:Destroy()
			s.gui.front:Destroy()
			s.gui.probe:Destroy()
		end)
		s.gui = nil
	end
end

-- the progress of the work, or nil
local IntroCast: any = nil
local function progress(): any
	IntroCast = IntroCast or shared("IntroCast")
	if IntroCast and type(IntroCast.progress) == "function" then
		local ok, p = pcall(IntroCast.progress)
		if ok then
			return p
		end
	end
	return nil
end

-- one frame of a screen: shows it once the black has lasted SHOW_AFTER, moves the bar
local function step(s: any, now: number)
	local p = progress()
	-- (a replay: the last premiere's "done" until its new build starts)
	if type(p) == "table" and p.phase ~= "done" then
		s.fresh = true
	elseif type(p) == "table" and not s.fresh then
		p = nil
	end
	local floor, cap, key = IntroLoading.span(p)
	if key ~= s.stageKey then
		s.stageKey, s.stageFrom = key, now
	end
	local dt = now - (s.lastStep or now)
	s.lastStep = now
	-- never back; up to what is done at once; then on toward the stage's cap, slower the longer the stage takes (its gap shrinks as
	-- CREEP / (CREEP + t)): it never stands still and never reaches the cap
	s.target = math.max(s.target or 0, floor)
	if s.full then
		s.target = 1
	elseif s.target < cap then
		s.target += (cap - s.target) * math.min(1, dt / (IntroLoading.CREEP + (now - s.stageFrom)))
	end
	if not s.shownAt and not s.holding and now - s.began >= IntroLoading.SHOW_AFTER then
		s.gui = build()
		s.shownAt = now
		s.shown = s.target -- it comes up where the work is
	end
	if s.gui then
		local dt = now - (s.lastT or now)
		s.shown = (s.shown or 0) + (s.target - (s.shown or 0)) * math.min(1, dt * (if s.full then 20 else 8)) -- (fills fast once all is in)
		if s.target >= 1 and s.shown > 0.995 then
			s.shown = 1
		end
		s.gui.setBar(s.shown)
		if not s.leaving then
			s.gui.opacity(math.clamp((now - s.shownAt) / IntroLoading.FADE_IN, 0, 1))
		end
	end
	s.lastT = now
end

function IntroLoading.begin()
	if st and not st.leaving then
		return
	end
	if st then
		destroyGui(st)
	end
	token += 1
	local s: any = { token = token, began = os.clock(), target = 0 }
	st = s
	s.conn = RunService.RenderStepped:Connect(function()
		if st ~= s then
			return
		end
		step(s, os.clock())
	end)
end

-- (tests) the screen's state
function IntroLoading.state(): any
	local s = st
	if not s then
		return { on = false }
	end
	return {
		on = s.gui ~= nil, shownAt = s.shownAt, began = s.began, bar = s.shown, target = s.target, holding = s.holding, leaving = s.leaving,
		alpha = if s.gui then 1 - s.gui.bg.BackgroundTransparency else 0, gui = s.gui,
	}
end

function IntroLoading.hold()
	local s = st
	if not s then
		return false
	end
	s.holding = true -- (never comes up from now on)
	s.full = true
	if not s.shownAt then
		return false
	end
	local t0 = os.clock()
	while st == s and (os.clock() - s.shownAt < IntroLoading.MIN_SHOWN or ((s.shown or 0) < 0.995 and os.clock() - t0 < IntroLoading.FULL_WAIT)) do
		task.wait()
	end
	return true
end

local function leave(s: any, seconds: number)
	s.leaving = true
	if s.conn then
		s.conn:Disconnect()
		s.conn = nil
	end
	local g = s.gui
	if not g then
		if st == s then
			st = nil
		end
		return
	end
	if seconds <= 0 then
		destroyGui(s)
		if st == s then
			st = nil
		end
		return
	end
	local from = os.clock()
	local k0 = math.clamp((from - (s.shownAt or from)) / IntroLoading.FADE_IN, 0, 1)
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local u = math.clamp((os.clock() - from) / seconds, 0, 1)
		-- the premiere's own fade's ease (Quad InOut), so the picture comes in at its pace
		local e = TweenService:GetValue(u, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		pcall(g.opacity, k0 * (1 - e))
		if u >= 1 then
			conn:Disconnect()
			destroyGui(s)
			if st == s then
				st = nil
			end
		end
	end)
end

function IntroLoading.reveal(seconds: number?): boolean
	local s = st
	if not s then
		return false
	end
	local was = s.gui ~= nil
	leave(s, if was then math.max(0, seconds or 0.7) else 0)
	return was
end

function IntroLoading.hide()
	local s = st
	if not s then
		return
	end
	leave(s, if s.gui then IntroLoading.HIDE_FADE else 0)
end

return IntroLoading
