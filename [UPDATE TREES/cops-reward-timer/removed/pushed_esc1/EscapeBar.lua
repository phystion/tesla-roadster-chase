--!strict
-- EscapeBar: the cops reward timer's bar, top centre of the HUD while a chase is on (2026-11-06, user: "See the rewards in admin abuse -> make it
-- so the hud/ui is there, but each level you have a timer to escape. each reward should scale up as difficulty scales").
-- Built like Admin Abuse's run bar (UI/AdminRunBar in that copy: the rewards in one straight row, each in a white-ringed circle, the timer centred,
-- the Roadster riding the end of the fill), smaller, under the HUD's top row, with the rest of the HUD still there:
--   * ESCAPE, police red and blue running through it, and the time left on this level's timer beside it (grey while the timer isn't running:
--     slow, no cop near, on a stunt piece, being arrested; ChaseService runs it only while the chase money does)
--   * a rounded bar, the whole chase end to end (ChaseConfig.escapeMarks: one mark a level, the last one the escape), filling in the same red
--     and blue; a line at each mark; the Roadster (NC_TRC_Icon_RunCar, the run bar's Astra image) riding the end of the fill
--   * under it one straight row of circles, one a level: the cash icon in a white ring, the reward under it (x the cash passes, as it's paid);
--     dim until escaped, the current level's ring pulsing, escaped ones gold; the last one, the escape, a little bigger with a gold ring
--   * the HUD's centre column under it moves down while it shows (the air multiplier and the popups; on phones and tablets the "being caught"
--     bar too, which sits in the same band there), and back after
-- Reads the player attributes ChaseDifficulty, EscapeTime, EscapeStage, EscapePaused, CashMulti (ChaseService, ShopService). Events (Hud:event):
-- Escape (a level escaped: its circle pops, the reward sound, a LEVEL n +$x popup), Escaped (the ESCAPED banner with the pot + the last reward).
-- Not during the tutorial (its card sits in that band) or with HIDE HUD on.
-- API: EscapeBar.new(hud) -> o ; o:step(dt) every HUD frame ; o:event(evt) ; o:destroy()

local Players = game:GetService("Players")

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner, tween = UIKit.frame, UIKit.label, UIKit.corner, UIKit.tween
local ChaseCfg = UIKit.optional("ChaseConfig")
local ProgressConfig = UIKit.optional("ProgressConfig")

local EscapeBar = {}
EscapeBar.__index = EscapeBar

-- the Roadster at the end of the fill: Admin Abuse's run bar image (Astra, North & Co.); 0 = no car
local CAR_ICON = 129347045714000
local CAR_ASPECT = 512 / 161

local RED = Color3.fromRGB(255, 46, 58)
local BLUE = Color3.fromRGB(40, 118, 255)
local EDGE = Color3.fromRGB(10, 11, 16) -- outlines round the dark track and the lights: a darker shade of the track
local TRACK = Color3.fromRGB(22, 24, 30)
local DIM = Color3.fromRGB(150, 150, 158)
local GOLD = Color3.fromRGB(255, 200, 70)
local GOLD_EDGE = Color3.fromRGB(120, 80, 10)
local RING = Color3.fromRGB(255, 255, 255)

-- police lights along it: red and blue in bands with short blends between, moving with t (20 keypoints at most)
local function lights(t: number, waves: number): ColorSequence
	local kp = {}
	for i = 0, 15 do
		local x = i / 15
		local s = math.sin((x * waves - t) * math.pi * 2)
		local k = math.clamp(0.5 + 1.6 * s, 0, 1)
		kp[i + 1] = ColorSequenceKeypoint.new(x, RED:Lerp(BLUE, k))
	end
	return ColorSequence.new(kp)
end

-- the fill: solid up to k, nothing after
local function cut(k: number): NumberSequence
	if k <= 0.002 then
		return NumberSequence.new(1)
	elseif k >= 0.997 then
		return NumberSequence.new(0)
	end
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(k, 0), NumberSequenceKeypoint.new(k + 0.002, 1), NumberSequenceKeypoint.new(1, 1) })
end

-- the cash under a circle: the icon says it's cash, so no $
local function short(n: number): string
	if n >= 1000 then
		local k = math.floor(n / 10 + 0.5) / 100
		local txt = if k == math.floor(k) then tostring(math.floor(k)) elseif k * 10 == math.floor(k * 10) then string.format("%.1f", k) else string.format("%.2f", k)
		return txt .. "K"
	end
	return tostring(math.floor(n))
end

local function clockText(s: number): string
	s = math.max(0, math.ceil(s - 1e-6))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function edgeOn(o: Instance, color: Color3, thick: number): UIStroke
	local st = UIKit.stroke(o, color, thick)
	pcall(function()
		(st :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	return st
end

local function num(v: any): number
	return if type(v) == "number" and v == v then v else 0
end

function EscapeBar.new(hud: any): any
	local self = setmetatable({}, EscapeBar) :: any
	self.hud = hud
	self.P = hud.ui.phone == true
	self.player = Players.LocalPlayer
	-- where it sits: PC / console under the top row's line, where the air multiplier is; phones and tablets in the "being caught" bar's place
	-- (their top row reaches the centre, so that band already starts under it)
	local ab = hud.airBar
	self.y0 = if hud.compact then (hud.centreTop or hud.top or 0) else (if ab then ab.y else (hud.top or 0) + 46)
	self.base = {
		air = ab and ab.y,
		pop = hud.popCol and hud.popCol.Position,
		caught = hud.caught and hud.caught.Position,
	}
	self.shift = 0
	self.attrAt = -math.huge
	self.a = {}
	self.t, self.tAt = 0, os.clock()
	self.shownK = 0
	self.phase, self.acc = 0, 0
	self.stage = 0
	self.ui = nil
	return self
end

-- Moves the HUD's centre column under the bar (dy > 0) or back (0). Only what sits at or under the bar's top moves.
function EscapeBar:setShift(dy: number)
	if dy == self.shift then
		return
	end
	self.shift = dy
	local hud, b = self.hud, self.base
	local y0 = self.y0 - 1
	local ab = hud.airBar
	if ab and b.air and b.air >= y0 then
		ab.y = b.air + dy
		if ab.root and ab.state == "air" then
			ab.root.Position = UDim2.new(0.5, 0, 0, ab.y)
		end
	end
	if hud.popCol and b.pop and b.pop.Y.Offset >= y0 then
		hud.popCol.Position = UDim2.new(b.pop.X.Scale, b.pop.X.Offset, b.pop.Y.Scale, b.pop.Y.Offset + dy)
	end
	if hud.caught and b.caught and b.caught.Y.Offset >= y0 then
		hud.caught.Position = UDim2.new(b.caught.X.Scale, b.caught.X.Offset, b.caught.Y.Scale, b.caught.Y.Offset + dy)
	end
end

function EscapeBar:build(name: string, marks: { any }, multi: number)
	if self.ui then
		self.ui.root:Destroy()
		self.ui = nil
	end
	local P = self.P
	local W = if P then 260 else 400
	local titleS = if P then 13 else 17
	local clockS = if P then 14 else 18
	local H = if P then 8 else 11
	local cashS = if P then 9 else 11
	local rowGap = if P then 3 else 4
	local listGap = if P then 2 else 3
	local total = marks[#marks].at
	-- the closest two marks set how big a circle can be and still keep the row in one line
	local gap = 1
	for i = 1, #marks do
		local prev = if i > 1 then marks[i - 1].at else 0
		gap = math.min(gap, (marks[i].at - prev) / total)
	end
	local D = math.max(12, math.min(if P then 18 else 24, math.floor(W * gap * 0.9)))
	local DL = math.floor(D * 1.25) -- the escape's circle
	local root = frame(self.hud.root, {
		Name = "Escape", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, self.y0),
		Size = UDim2.fromOffset(W + DL, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 5,
	})
	UIKit.list(root, "y", listGap, Enum.HorizontalAlignment.Center)
	-- ESCAPE and the time left on this level
	local headH = math.max(titleS, clockS) + 6
	local head = frame(root, { Name = "Head", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, headH), LayoutOrder = 1 })
	UIKit.list(head, "x", if P then 6 else 9, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local title = label(head, "ESCAPE", titleS, F.display, C.white, {
		Name = "Title", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, headH), LayoutOrder = 1,
	})
	title.TextSize = titleS
	local tg = Instance.new("UIGradient")
	tg.Color = lights(0, 1.1)
	tg.Parent = title
	local ts = Instance.new("UIStroke")
	ts.Color = EDGE
	ts.Thickness = math.max(1.5, titleS * 0.1)
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ts.Parent = title
	local clock = label(head, "0:00", clockS, F.display, C.white, {
		Name = "Clock", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, headH), LayoutOrder = 2,
		TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.2,
	})
	clock.TextSize = clockS
	-- the bar and the row of rewards under it
	local holderH = H + rowGap + DL + cashS + 2
	local holder = frame(root, { Name = "Holder", Size = UDim2.fromOffset(W, holderH), LayoutOrder = 2 })
	local track = frame(holder, { Name = "Track", BackgroundTransparency = 0.15, BackgroundColor3 = TRACK, Size = UDim2.fromOffset(W, H) })
	corner(track, "full")
	local fill = frame(track, { Name = "Fill", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	corner(fill, "full")
	local fg = Instance.new("UIGradient")
	fg.Color = lights(0, 2.5)
	fg.Transparency = cut(0)
	fg.Parent = fill
	local gloss = frame(track, { Name = "Gloss", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	corner(gloss, "full")
	local gg = Instance.new("UIGradient")
	gg.Rotation = 90
	gg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(0.45, 0.92), NumberSequenceKeypoint.new(1, 1) })
	gg.Parent = gloss
	local cashIcon = ProgressConfig and ProgressConfig.Icons and ProgressConfig.Icons.cash or ""
	local slots = {}
	for i, m in marks do
		local x = m.at / total
		local last = i == #marks
		local d = if last then DL else D
		local line: Frame? = nil
		if x < 0.999 then
			line = frame(track, {
				Name = "Mark" .. i, BackgroundTransparency = 0.45, BackgroundColor3 = C.white, AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(x, 0), Size = UDim2.new(0, math.max(2, math.floor(H * 0.16)), 1, 0), ZIndex = 3,
			})
		end
		local slot = frame(holder, {
			Name = "Reward" .. i, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(x, 0, 0, H + rowGap),
			Size = UDim2.fromOffset(d, DL + cashS + 2),
		})
		local disc = UIKit.circle(slot, d, { Name = "Disc", BackgroundTransparency = 0.15, BackgroundColor3 = TRACK })
		disc.AnchorPoint = Vector2.new(0.5, 0)
		disc.Position = UDim2.fromScale(0.5, 0)
		local ring = edgeOn(disc, if last then GOLD else RING, math.max(1.5, math.floor(d * 0.08)))
		local icon = Instance.new("ImageLabel")
		icon.BackgroundTransparency = 1
		icon.Image = cashIcon
		icon.ScaleType = Enum.ScaleType.Fit
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromScale(0.66, 0.66)
		icon.Parent = disc
		local amt = label(slot, short(m.cash * multi), cashS, F.display, DIM, {
			Name = "Cash", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, d + 1), Size = UDim2.fromOffset(D * 3, cashS + 1),
			TextXAlignment = UIKit.CENTER, TextStrokeColor3 = C.black, TextStrokeTransparency = 0.35,
		})
		amt.TextSize = cashS
		local pop = Instance.new("UIScale")
		pop.Parent = slot
		slots[i] = { line = line, disc = disc, ring = ring, icon = icon, amt = amt, pop = pop, last = last, lit = nil :: string? }
	end
	-- the outline, over the fill (a stroke on the fill itself would be covered by it)
	local outline = frame(track, { Name = "Outline", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	corner(outline, "full")
	edgeOn(outline, EDGE, math.max(1.5, H * 0.14))
	-- the Roadster at the end of the fill
	local car: ImageLabel? = nil
	if CAR_ICON > 0 then
		local ch = math.floor(H * 2.1)
		local im = Instance.new("ImageLabel")
		im.Name = "Car"
		im.BackgroundTransparency = 1
		im.Image = "rbxassetid://" .. CAR_ICON
		im.ScaleType = Enum.ScaleType.Fit
		im.Size = UDim2.fromOffset(math.floor(ch * CAR_ASPECT), ch)
		im.AnchorPoint = Vector2.new(0.86, 0.58) -- the nose at the end of the fill, the car over the bar's middle
		im.Position = UDim2.new(0, 0, 0, math.floor(H * 0.5))
		im.ZIndex = 6
		im.Parent = holder
		car = im
	end
	self.ui = {
		root = root, title = title, tg = tg, clock = clock, fg = fg, car = car, slots = slots, W = W, H = H,
		name = name, marks = marks, total = total, multi = multi,
	}
	self.shownK = math.clamp(self.t / total, 0, 1)
	-- the HUD's centre column goes under it
	self:setShift(headH + listGap + holderH + (if P then 6 else 8))
end

function EscapeBar:hide()
	if self.ui then
		self.ui.root:Destroy()
		self.ui = nil
	end
	self:setShift(0)
end

function EscapeBar:step(dt: number)
	local hud, p = self.hud, self.player
	if not p then
		return
	end
	local now = os.clock()
	local a = self.a
	if now - self.attrAt >= 1 / 15 then
		self.attrAt = now
		for _, n in { "ChaseDifficulty", "EscapeTime", "EscapeStage", "EscapePaused", "CashMulti", "TutorialActive" } do
			a[n] = p:GetAttribute(n)
		end
		local t = num(a.EscapeTime)
		if t ~= self.t then
			self.t, self.tAt = t, now
		end
	end
	local name = a.ChaseDifficulty
	local marks = if ChaseCfg and ChaseCfg.escapeMarks and a.EscapeTime ~= nil then ChaseCfg.escapeMarks(name) else nil
	local want = marks ~= nil and a.TutorialActive ~= true and hud.hidden ~= true
	if not want then
		if self.ui then
			self:hide()
		end
		self.stage = 0
		return
	end
	local multi = num(a.CashMulti)
	multi = if multi >= 1 and multi <= 10 then multi else 1
	local u = self.ui
	if not u or u.name ~= name or u.multi ~= multi then
		self.stage = num(a.EscapeStage)
		self:build(name, marks :: any, multi)
		u = self.ui
	end
	if not u then
		return
	end
	local stage = math.clamp(math.floor(num(a.EscapeStage)), 0, #u.marks)
	self.stage = stage
	-- the timer: the server's whole seconds, carried on smoothly in between while it runs
	local paused = a.EscapePaused == true
	local t = self.t + (if paused then 0 else math.min(1, now - self.tAt))
	local target = math.clamp(t / u.total, 0, 1)
	if target < self.shownK then
		self.shownK = math.max(target, self.shownK - dt * 0.6)
	else
		self.shownK = target
	end
	self.phase += dt * (if paused then 0.12 else 0.5)
	self.acc += dt
	if self.acc < 1 / 30 then
		return
	end
	self.acc = 0
	u.fg.Color = lights(self.phase, 2.5)
	u.fg.Transparency = cut(self.shownK)
	u.tg.Color = lights(self.phase * 0.8, 1.1)
	if u.car then
		u.car.Position = UDim2.new(0, math.floor(u.W * self.shownK), 0, math.floor(u.H * 0.5))
	end
	local nextMark = u.marks[math.min(stage + 1, #u.marks)]
	local txt = clockText(if stage < #u.marks then nextMark.at - self.t else 0)
	if u.clock.Text ~= txt then
		u.clock.Text = txt
	end
	local clockColor = if paused then C.muted else C.white
	if u.clock.TextColor3 ~= clockColor then
		u.clock.TextColor3 = clockColor
	end
	-- the rewards: escaped ones gold, the current level's ring pulsing, the rest dim
	local pulse = 0.5 + 0.5 * math.sin(self.phase * 9)
	for i, s in u.slots do
		local state = if i <= stage then "paid" elseif i == stage + 1 then "next" else "dim"
		if state ~= s.lit or state == "next" then
			s.lit = state
			s.disc.BackgroundColor3 = if state == "paid" then GOLD else TRACK
			s.disc.BackgroundTransparency = if state == "dim" then 0.4 else 0.1
			s.ring.Color = if state == "paid" then GOLD_EDGE elseif s.last then GOLD else RING
			s.ring.Transparency = if state == "dim" then 0.45 elseif state == "next" then 0.5 * (1 - pulse) else 0
			s.icon.ImageTransparency = if state == "dim" then 0.45 else 0
			s.amt.TextColor3 = if state == "paid" then GOLD elseif state == "next" then DIM:Lerp(C.white, pulse) else DIM
			if s.line then
				s.line.BackgroundTransparency = if state == "paid" then 0.1 else 0.45
			end
		end
	end
end

function EscapeBar:event(evt: any)
	local kind = evt.type
	local hud = self.hud
	if kind == "Escape" then
		local stage = math.floor(num(evt.stage))
		local u = self.ui
		local s = u and u.slots[stage]
		if s then
			s.pop.Scale = 1.45
			tween(s.pop, 0.45, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
		UIKit.sound("reward")
		if evt.last ~= true then
			-- (the last one: the ESCAPED banner says it)
			hud:popup("LEVEL " .. stage, "+$" .. UIKit.commas(math.floor(num(evt.cash))), GOLD)
		end
	elseif kind == "Escaped" then
		local total = math.floor(num(evt.earned) + num(evt.reward))
		hud:showBanner("ESCAPED", if total > 0 then "+$" .. UIKit.commas(total) else nil, C.cyan, 3.2)
		pcall(function()
			hud.ui:_vignette(C.cyan)
		end)
	end
end

function EscapeBar:destroy()
	self:hide()
end

return EscapeBar
