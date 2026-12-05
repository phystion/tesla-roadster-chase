--!strict
-- EscapeBar: the cops reward timer's bar, top centre of the HUD while a chase is on (2026-11-06, user: "See the rewards in admin abuse -> make it
-- so the hud/ui is there, but each level you have a timer to escape. each reward should scale up as difficulty scales").
-- Built like Admin Abuse's run bar (UI/AdminRunBar in that copy: the rewards in one straight row, each in a white-ringed circle, the timer centred,
-- the Roadster riding the end of the fill), smaller, under the HUD's top row, with the rest of the HUD still there:
--   * ESCAPE, police red and blue running through it, and the escape timer beside it counting up from 0:00 (2026-11-06, user: "Make timer
--     escape count up, not count down to each timer"; it counted down to the next level until then), grey while the timer isn't running:
--     slow, no cop near, on a stunt piece, being arrested (ChaseService runs it only while the chase money does)
--   * a rounded bar, the whole chase end to end (ChaseConfig.escapeMarks: one mark a level, the last one the escape), filling in the same red
--     and blue; a line at each mark; the Roadster (NC_TRC_Icon_RunCar, the run bar's Astra image) riding the end of the fill
--   * under it one straight row of circles, one a level: the cash icon in a white ring, the reward under it (x the cash passes, as it's paid);
--     dim until escaped, the current level's ring pulsing, escaped ones gold; the last one, the escape, a little bigger with a gold ring
--   * the HUD's centre column under it moves down while it shows (the air multiplier and the popups; on phones and tablets the "being caught"
--     bar too, which sits in the same band there), as far as it takes to clear the bar, and back after
-- Where (2026-11-06, user: "adjust the chase on mobile so top bar is higher -> left side hud for 2 stars rearange so we can see stars -> $
-- collected and the fine. adjust for all devices so mobile vs pc/tablet/console"; on a phone the bar's left end and its Roadster sat on the
-- chase panel's stars and clock, and the air multiplier on ESCAPE): EscapeBar:spot
--   * phones: up in Roblox's topbar band, level with the POLICE / RADIO / EXIT / CAMERA row, in the free part between Roblox's own buttons and
--     that row (Hud:bandSpan), the track as wide as fits there (260 at most, MIN_W at least; narrower 16:9 phones get a narrower track); where
--     the band isn't free, under the row as before
--   * PC, tablets, consoles: under the top row as before, centred, but moved right where it would reach the chase panel (tablets: the panel
--     stands right of the two columns), never into Roblox's leaderboard (tablets)
--   * the Roadster stays inside the bar's own width (at the start it waits at the left end, its tail on the bar's edge)
--   * hidden while the POLICE picker or the radio panel is open (they fold out under the top row, where the bar is)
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
local CAR_NOSE = 0.86 -- the car's nose, across its width: at the end of the fill

-- where it goes (EscapeBar:spot): a phone's topbar band takes a track of at least MIN_W, else the bar goes under the band; PANEL_GAP clear of
-- the chase panel; worked out again every PLACE_EVERY s (a resize, the leaderboard turning on or off)
local MIN_W = 150
local PANEL_GAP = 16
local PLACE_EVERY = 0.5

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

-- the bar's sizes (HUD units) for a track W wide; D / DL the circles (the escape's bigger), gap the closest two marks as a share of the track
local function sizes(P: boolean, W: number, gap: number): any
	local z: any = {
		titleS = if P then 13 else 17, clockS = if P then 14 else 18, H = if P then 8 else 11, cashS = if P then 9 else 11,
		rowGap = if P then 3 else 4, listGap = if P then 2 else 3,
	}
	z.D = math.max(12, math.min(if P then 18 else 24, math.floor(W * gap * 0.9)))
	z.DL = math.floor(z.D * 1.25)
	z.headH = math.max(z.titleS, z.clockS) + 6
	z.holderH = z.H + z.rowGap + z.DL + z.cashS + 2
	z.height = z.headH + z.listGap + z.holderH
	return z
end

-- the closest two marks, as a share of the whole escape
local function closest(marks: { any }): number
	local total = marks[#marks].at
	local gap = 1
	for i = 1, #marks do
		local prev = if i > 1 then marks[i - 1].at else 0
		gap = math.min(gap, (marks[i].at - prev) / total)
	end
	return gap
end

function EscapeBar.new(hud: any): any
	local self = setmetatable({}, EscapeBar) :: any
	self.hud = hud
	self.P = hud.ui.phone == true
	self.player = Players.LocalPlayer
	-- under the band: PC / console under the top row's line, where the air multiplier is; phones and tablets in the "being caught" bar's place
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
	self.placeAt = nil
	self.a = {}
	self.t, self.tAt = 0, os.clock()
	self.shownK = 0
	self.phase, self.acc = 0, 0
	self.stage = 0
	self.ui = nil
	return self
end

-- Where the bar goes for these marks, in HUD units: its top, its centre x (nil = the screen's middle) and its track's width; inBand = up in a
-- phone's topbar band. (A HUD without Hud:bandSpan / chaseRect, the check's stand-in, gets the old place: under the row, centred.)
function EscapeBar:spot(marks: { any }): (number, number?, number, boolean)
	local hud, P = self.hud, self.P
	local Wmax = if P then 260 else 400
	local gap = closest(marks)
	local screenW = hud.ui and hud.ui.width
	local py0, px1, py1 = nil, nil, nil
	if hud.chaseRect then
		local _
		_, py0, px1, py1 = hud:chaseRect()
	end
	-- phones: up in Roblox's topbar band, level with the top-right row (user: "adjust the chase on mobile so top bar is higher"), in the free
	-- part between Roblox's buttons and the row; its bottom must stay above the chase panel
	if P and hud.bandSpan then
		local left, right = hud:bandSpan()
		if left and right then
			local zMax = sizes(true, Wmax, gap)
			local W = math.min(Wmax, math.floor(right - left - zMax.DL - 2))
			local y = hud.topR or 0
			local z = sizes(true, W, gap)
			if W >= MIN_W and (not py0 or y + z.height + 4 <= py0) then
				return y, (left + right) / 2, W, true
			end
		end
	end
	local cx: number? = nil
	if type(screenW) == "number" and screenW > 0 and px1 then
		-- clear of the chase panel on the left (it stands right of the two columns on tablets and phones), of the screen's edge or Roblox's
		-- leaderboard (tablets) on the right; the screen's middle when that's clear already
		local z = sizes(P, Wmax, gap)
		local rootW = Wmax + z.DL
		local y = self.y0
		local edge = if hud.ui.listCovers and hud.ui:listCovers() then hud.ui:listCut() else (hud.m or 0)
		cx = screenW / 2
		if py0 and py1 and y < py1 and y + z.height > py0 then
			cx = math.max(cx :: number, px1 + PANEL_GAP + rootW / 2)
		end
		cx = math.min(cx :: number, screenW - edge - rootW / 2)
	end
	return self.y0, cx, Wmax, false
end

-- Moves what sits under the bar (the air multiplier, the popups, the caught bar: whatever doesn't end above the bar's top) down by the same
-- amount, just enough for the highest of them to clear the bar's bottom, or back (top = nil). (Until 2026-11-06 only what STARTED below the
-- bar's top moved: on a phone the air multiplier starts just above it and stayed on ESCAPE.)
function EscapeBar:clearUnder(top: number?, bottom: number?)
	local hud, b = self.hud, self.base
	local ab = hud.airBar
	local airH = if ab and ab.root then ab.root.Size.Y.Offset else 0
	local caughtH = if hud.caught then hud.caught.Size.Y.Offset else 0
	local POP_H = 30
	local moves = {
		air = top ~= nil and ab ~= nil and b.air ~= nil and b.air + airH > top,
		pop = top ~= nil and hud.popCol ~= nil and b.pop ~= nil and b.pop.Y.Offset + POP_H > top,
		caught = top ~= nil and hud.caught ~= nil and b.caught ~= nil and b.caught.Y.Offset + caughtH > top,
	}
	local dy = 0
	if top and bottom then
		local first = math.huge
		if moves.air then
			first = math.min(first, b.air)
		end
		if moves.pop then
			first = math.min(first, b.pop.Y.Offset)
		end
		if moves.caught then
			first = math.min(first, b.caught.Y.Offset)
		end
		if first < math.huge then
			dy = math.max(0, bottom + (if self.P then 6 else 8) - first)
		end
	end
	if dy == self.shift and top == self.shiftTop then
		return
	end
	self.shift, self.shiftTop = dy, top
	if ab and b.air then
		ab.y = b.air + (if moves.air then dy else 0)
		if ab.root and ab.state == "air" then
			ab.root.Position = UDim2.new(0.5, 0, 0, ab.y)
		end
	end
	if hud.popCol and b.pop then
		local d = if moves.pop then dy else 0
		hud.popCol.Position = UDim2.new(b.pop.X.Scale, b.pop.X.Offset, b.pop.Y.Scale, b.pop.Y.Offset + d)
	end
	if hud.caught and b.caught then
		local d = if moves.caught then dy else 0
		hud.caught.Position = UDim2.new(b.caught.X.Scale, b.caught.X.Offset, b.caught.Y.Scale, b.caught.Y.Offset + d)
	end
end

-- Puts the built bar where spot says (a new track width builds it again); the column under it follows
function EscapeBar:place(force: boolean?)
	local u = self.ui
	if not u then
		return
	end
	local now = os.clock()
	if not force and self.placeAt and now - self.placeAt < PLACE_EVERY then
		return
	end
	self.placeAt = now
	local y, cx, W, band = self:spot(u.marks)
	if W ~= u.W then
		self:build(u.name, u.marks, u.multi)
		return
	end
	u.band = band
	u.root.Position = if cx then UDim2.new(0, math.floor(cx + 0.5), 0, y) else UDim2.new(0.5, 0, 0, y)
	self:clearUnder(y, y + u.height)
end

function EscapeBar:build(name: string, marks: { any }, multi: number)
	if self.ui then
		self.ui.root:Destroy()
		self.ui = nil
	end
	local P = self.P
	local y0, cx, W, band = self:spot(marks)
	local gapShare = closest(marks)
	local z = sizes(P, W, gapShare)
	local titleS, clockS, H, cashS, rowGap, listGap = z.titleS, z.clockS, z.H, z.cashS, z.rowGap, z.listGap
	local total = marks[#marks].at
	-- (the closest two marks set how big a circle can be and still keep the row in one line: sizes)
	local D, DL = z.D, z.DL -- DL: the escape's circle
	local root = frame(self.hud.root, {
		Name = "Escape", AnchorPoint = Vector2.new(0.5, 0),
		Position = if cx then UDim2.new(0, math.floor(cx + 0.5), 0, y0) else UDim2.new(0.5, 0, 0, y0),
		Size = UDim2.fromOffset(W + DL, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 5,
	})
	UIKit.list(root, "y", listGap, Enum.HorizontalAlignment.Center)
	-- ESCAPE and the time left on this level
	local headH = z.headH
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
	local holderH = z.holderH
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
	-- each amount's box: no wider than the room to the circles either side (less 2), so neighbours never touch; its text shrinks only if it
	-- must (a narrow phone bar with big rewards and the cash passes: INSANE x3's "13.5K" beside "30K")
	local xs = {}
	for i, m in marks do
		xs[i] = m.at / total * W
	end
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
		local amtW = D * 3
		if i > 1 then
			amtW = math.min(amtW, xs[i] - xs[i - 1] - 2)
		end
		if i < #marks then
			amtW = math.min(amtW, xs[i + 1] - xs[i] - 2)
		end
		-- (the box is taller than the text so only its width can shrink it: TextScaled fits the line's whole height)
		local amt = label(slot, short(m.cash * multi), cashS, F.display, DIM, {
			Name = "Cash", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, d - 1),
			Size = UDim2.fromOffset(math.max(8, math.floor(amtW)), math.ceil(cashS * 1.45)),
			TextXAlignment = UIKit.CENTER, TextStrokeColor3 = C.black, TextStrokeTransparency = 0.35, TextScaled = true,
		})
		amt.TextSize = cashS
		-- (the constraint counts screen px, not the HUD's units: the HUD's UIScale doesn't reach it, so on a big screen, where that scale is
		-- over 1, it goes in by hand; never under the unit size, so phones and small screens stay as they were. Until 2026-11-06 a 1080p PC
		-- drew the amounts 11 px tall instead of 16)
		local k = math.max(1, num(self.hud.ui and self.hud.ui.scale))
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = math.floor(cashS * k + 0.5)
		fit.MinTextSize = math.floor(6 * k + 0.5)
		fit.Parent = amt
		local pop = Instance.new("UIScale")
		pop.Parent = slot
		slots[i] = { line = line, disc = disc, ring = ring, icon = icon, amt = amt, pop = pop, last = last, lit = nil :: string? }
	end
	-- the outline, over the fill (a stroke on the fill itself would be covered by it)
	local outline = frame(track, { Name = "Outline", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	corner(outline, "full")
	edgeOn(outline, EDGE, math.max(1.5, H * 0.14))
	-- the Roadster at the end of the fill; never further left than the bar's own left edge (carMin: at the start it waits there, its tail on the
	-- edge; it used to hang out past the bar, onto whatever was beside it)
	local car: ImageLabel? = nil
	local carMin = 0
	if CAR_ICON > 0 then
		local ch = math.floor(H * 2.1)
		local cw = math.floor(ch * CAR_ASPECT)
		local im = Instance.new("ImageLabel")
		im.Name = "Car"
		im.BackgroundTransparency = 1
		im.Image = "rbxassetid://" .. CAR_ICON
		im.ScaleType = Enum.ScaleType.Fit
		im.Size = UDim2.fromOffset(cw, ch)
		im.AnchorPoint = Vector2.new(CAR_NOSE, 0.58) -- the nose at the end of the fill, the car over the bar's middle
		carMin = math.max(0, math.ceil(cw * CAR_NOSE - DL / 2)) -- (the track starts DL / 2 in from the bar's left edge)
		im.Position = UDim2.new(0, carMin, 0, math.floor(H * 0.5))
		im.ZIndex = 6
		im.Parent = holder
		car = im
	end
	self.ui = {
		root = root, title = title, tg = tg, clock = clock, fg = fg, car = car, carMin = carMin, slots = slots, W = W, H = H,
		name = name, marks = marks, total = total, multi = multi, height = z.height, band = band,
	}
	self.shownK = math.clamp(self.t / total, 0, 1)
	self.placeAt = os.clock()
	-- the HUD's centre column goes under it
	self:clearUnder(y0, y0 + z.height)
end

function EscapeBar:hide()
	if self.ui then
		self.ui.root:Destroy()
		self.ui = nil
	end
	self:clearUnder(nil, nil)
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
	-- where it goes (twice a second: a resize, the leaderboard), and out of the way while the POLICE picker or the radio panel is open (they
	-- fold out under the top row)
	self:place()
	u = self.ui
	if not u then
		return
	end
	local radio = hud.radio
	local folded = hud.pickerOpen == true or (radio ~= nil and radio.root ~= nil and radio.root.Visible == true)
	if u.root.Visible == folded then
		u.root.Visible = not folded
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
		u.car.Position = UDim2.new(0, math.max(u.carMin or 0, math.floor(u.W * self.shownK)), 0, math.floor(u.H * 0.5))
	end
	-- the escape timer counting up: the server's whole seconds, up to the whole escape's length
	local txt = clockText(math.min(self.t, u.total))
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
