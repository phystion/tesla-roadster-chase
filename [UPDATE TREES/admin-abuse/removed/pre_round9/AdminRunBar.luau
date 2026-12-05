--!strict
-- AdminRunBar: the bar across the top of the screen during Admin Abuse's run (user: "add a top bar ... The bar itself should have rounded adges left and
-- right, it should fill with that same color and at the end of the bar when it fills should be like a tesla roadster icon ... Add lines in the bar with
-- rewards"; then "rewards should be in one straight line, the text should be RUN FROM THE CIA in red? make timer centered in middle under. Make each
-- reeward in a white stroke circle", "use a astra image for the top bar [roadster] car").
--   * the title, RUN FROM THE CIA, red running through it; the run's time centred under it
--   * a rounded bar, 10:00 end to end (Config.Run.Total), filling in the same running reds; the fill is the whole bar's shape cut off where the run is
--     (a transparency step in the same gradient), so its ends stay round at any length; a dark outline over it, a light along the top
--   * the Roadster riding the end of the fill: Config.Run.CarIcon (an Astra image, North & Co.); without one, the real car in a ViewportFrame
--   * a line at each mark, and under the bar one straight row of rewards, each in a white-ringed circle (its icon; the paint's own colour for the last),
--     the cash under it: dim until it's paid, the next one pulsing, paid ones filled gold
--   Bar.show(look) / Bar.hide() / Bar.set(seconds, paid) / Bar.toast(text) / Bar.step(dt) (every frame while shown)
-- Every size follows the screen like AdminBanner's: a size on a 1280 x 720 screen, kept at a least size a phone can read.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local ProgressConfig = require(Shared:WaitForChild("ProgressConfig")) :: any

local C, F = UIKit.C, UIKit.F
local frame, corner, label = UIKit.frame, UIKit.corner, UIKit.label

local Bar = {}
Bar.debugScreen = nil :: Vector2? -- tools: draw for a screen of this size

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local ui: any = nil
local look: { [string]: any }? = nil
local phase = 0
local acc = 0
local seconds, paid = 0, 0
local shownK = 0
local builtFor = Vector2.zero

local RED = Color3.fromRGB(255, 52, 52)
local DEEP = Color3.fromRGB(176, 0, 18)
local EDGE = Color3.fromRGB(70, 0, 8) -- the outlines round the red: a darker shade of it
local TRACK = Color3.fromRGB(28, 20, 22)
local DIM = Color3.fromRGB(150, 140, 140)
local GOLD = Color3.fromRGB(255, 200, 70)
local RING = Color3.fromRGB(255, 255, 255)

local function screenOf(g: ScreenGui): Vector2
	return Bar.debugScreen or g.AbsoluteSize
end

local function screenK(size: Vector2): number
	return math.clamp(math.min(size.X / 1280, size.Y / 720), 0.3, 3.2)
end

local function sizeOf(design: number, least: number, k: number): number
	return math.floor(math.max(least, design * k) + 0.5)
end

-- bright and deep red in waves along it, moving with t
local function wave(t: number, waves: number): ColorSequence
	local kp = {}
	for i = 0, 12 do
		local x = i / 12
		local k = 0.5 + 0.5 * math.sin((x * waves - t) * math.pi * 2)
		kp[i + 1] = ColorSequenceKeypoint.new(x, DEEP:Lerp(RED, k))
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

-- the cash under a circle: the circle's icon already says it's cash, so no $
local function short(n: number): string
	if n >= 1000 then
		local k = n / 1000
		return (if k == math.floor(k) then tostring(math.floor(k)) else string.format("%.1f", k)) .. "K"
	end
	return tostring(n)
end

local function clockText(s: number): string
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function edgeOn(o: Instance, color: Color3, thick: number): UIStroke
	local st = UIKit.stroke(o, color, thick)
	pcall(function()
		(st :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	return st
end

-- Without the Astra image: the player's Roadster, side on, nose to the right, in a ViewportFrame (drawn once).
local function carView(parent: Instance, w: number, h: number): GuiObject
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Car"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(w, h)
	vp.Ambient = Color3.fromRGB(150, 150, 158)
	vp.LightColor = Color3.fromRGB(255, 246, 232)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vp.Parent = parent
	local ok = pcall(function()
		local Visuals = require(Shared:WaitForChild("Visuals")) :: any
		local SharedConfig = require(Shared:WaitForChild("Config")) :: any
		local attrs = look or {}
		local car = Visuals.createRoadster(nil, attrs, SharedConfig)
		pcall(Visuals.applyCustomization, car, attrs, SharedConfig)
		car.Parent = vp
		local cf, size = car:GetBoundingBox()
		local cam = Instance.new("Camera")
		cam.FieldOfView = 20
		local dist = (size.Z * 0.5) / (math.tan(math.rad(cam.FieldOfView * 0.5)) * (w / h)) * 1.08
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(dist, dist * 0.12, -dist * 0.06), cf.Position)
		cam.Parent = vp
		vp.CurrentCamera = cam
	end)
	if not ok then
		vp:ClearAllChildren()
		UIKit.carIcon(vp, h, RED, UDim2.fromScale(0.5, 0.5))
	end
	return vp
end

local function carIcon(parent: Instance, H: number): GuiObject
	local R = Config.Run
	-- (11-06, user: "make car icon easier to see bar progressing", "middle of car icon should be where it goes", then "car icon up top too big": 1.6 x the
	-- bar's height (it was 1.9, then 2.4), its middle on the end of the fill, was its nose; a soft dark copy under it so it stands off the reds)
	local h = math.floor(H * 1.6)
	local id = R.CarIcon
	local o: GuiObject
	if type(id) == "number" and id > 0 then
		local w = math.floor(h * R.CarIconAspect)
		local holder = frame(parent, { Name = "Car", Size = UDim2.fromOffset(w, h) })
		local shadow = Instance.new("ImageLabel")
		shadow.Name = "Shadow"
		shadow.BackgroundTransparency = 1
		shadow.Image = "rbxassetid://" .. id
		shadow.ImageColor3 = Color3.new(0, 0, 0)
		shadow.ImageTransparency = 0.45
		shadow.ScaleType = Enum.ScaleType.Fit
		shadow.Size = UDim2.fromScale(1, 1)
		shadow.Position = UDim2.fromOffset(math.max(1, math.floor(h * 0.04)), math.max(2, math.floor(h * 0.07)))
		shadow.ZIndex = 6
		shadow.Parent = holder
		local im = Instance.new("ImageLabel")
		im.Name = "Image"
		im.BackgroundTransparency = 1
		im.Image = "rbxassetid://" .. id
		im.ScaleType = Enum.ScaleType.Fit
		im.Size = UDim2.fromScale(1, 1)
		im.ZIndex = 7
		im.Parent = holder
		o = holder
	else
		o = carView(parent, math.floor(H * 3.6), math.floor(H * 1.3))
		o.ZIndex = 6
	end
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	return o
end

local function build(g: ScreenGui)
	if ui then
		ui.root:Destroy()
		ui = nil
	end
	local screen = screenOf(g)
	builtFor = screen
	local k = screenK(screen)
	local R = Config.Run
	local W = math.min(sizeOf(640, 300, k), math.floor(screen.X * 0.62))
	local H = sizeOf(20, 12, k)
	local titleS = sizeOf(24, 13, k)
	local clockS = sizeOf(18, 11, k)
	-- the closest two marks set how big a circle can be and still keep the row in one line
	local gap = 1
	for i = 2, #R.Marks do
		gap = math.min(gap, (R.Marks[i].at - R.Marks[i - 1].at) / R.Total)
	end
	local D = math.max(12, math.min(sizeOf(30, 16, k), math.floor(W * gap * 0.94)))
	local cashS = math.max(8, math.min(sizeOf(12, 8, k), math.floor(D * 0.62)))
	local root = frame(g, {
		Name = "Run", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, sizeOf(2, 1, k)),
		Size = UDim2.fromOffset(W + D * 2, 0), AutomaticSize = Enum.AutomaticSize.Y,
	})
	UIKit.list(root, "y", sizeOf(3, 1, k), Enum.HorizontalAlignment.Center)
	-- the title
	local title = label(root, "RUN FROM THE CIA", titleS, F.display, C.white, {
		Name = "Title", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, titleS + 4), LayoutOrder = 1, TextXAlignment = UIKit.CENTER,
	})
	title.TextSize = titleS
	local tg = Instance.new("UIGradient")
	tg.Color = wave(0, 1.2)
	tg.Parent = title
	local ts = Instance.new("UIStroke")
	ts.Color = EDGE
	ts.Thickness = math.max(1.5, titleS * 0.09)
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ts.Parent = title
	-- the time, centred under it
	local clock = label(root, "0:00", clockS, F.display, C.white, {
		Name = "Clock", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, clockS + 2), LayoutOrder = 2, TextXAlignment = UIKit.CENTER,
		TextStrokeColor3 = C.black, TextStrokeTransparency = 0.2,
	})
	clock.TextSize = clockS
	-- the bar, and the row of rewards under it
	local rowGap = sizeOf(5, 3, k)
	local holder = frame(root, { Name = "Holder", Size = UDim2.fromOffset(W, H + rowGap + D + cashS + 2), LayoutOrder = 3 })
	local track = frame(holder, { Name = "Track", BackgroundTransparency = 0.15, BackgroundColor3 = TRACK, Size = UDim2.fromOffset(W, H) })
	corner(track, "full")
	local fill = frame(track, { Name = "Fill", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	corner(fill, "full")
	local fg = Instance.new("UIGradient")
	fg.Color = wave(0, 3)
	fg.Transparency = cut(0)
	fg.Parent = fill
	local gloss = frame(track, { Name = "Gloss", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	corner(gloss, "full")
	local gg = Instance.new("UIGradient")
	gg.Rotation = 90
	gg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(0.45, 0.92), NumberSequenceKeypoint.new(1, 1) })
	gg.Parent = gloss
	-- the marks: a line in the bar, a circle under it, all the circles in one row
	local marks = {}
	for i, m in R.Marks do
		local x = m.at / R.Total
		local line: Frame? = nil
		if x < 0.999 then
			line = frame(track, {
				Name = "Mark" .. i, BackgroundTransparency = 0.45, BackgroundColor3 = C.white, AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(x, 0), Size = UDim2.new(0, math.max(2, math.floor(H * 0.12)), 1, 0), ZIndex = 3,
			})
		end
		local slot = frame(holder, {
			Name = "Reward" .. i, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(x, 0, 0, H + rowGap),
			Size = UDim2.fromOffset(D, D + cashS + 2),
		})
		-- the paint as the shop draws a moving paint: its can with the paint's own layer (Config.Run.PaintCan / PaintLayer, 11-06), else one picture
		local layers = m.paint and type(R.PaintCan) == "number" and R.PaintCan > 0 and type(R.PaintLayer) == "number" and R.PaintLayer > 0
		local bucket = m.paint and (layers or (type(R.PaintBucket) == "number" and R.PaintBucket > 0))
		local disc = UIKit.circle(slot, D, {
			Name = "Disc", BackgroundTransparency = 0.15, BackgroundColor3 = if m.paint and not bucket then R.PaintColor else TRACK,
		})
		disc.AnchorPoint = Vector2.new(0.5, 0)
		disc.Position = UDim2.fromScale(0.5, 0)
		local ring = edgeOn(disc, RING, math.max(1.5, math.floor(D * 0.08)))
		local icons: { ImageLabel } = {}
		if not m.paint or bucket then
			-- (the last one: the paint's bucket, user 11-06: "last reweard needs to be a paint bucket since that s what it is in shop")
			local ids = if layers then { "rbxassetid://" .. R.PaintCan, "rbxassetid://" .. R.PaintLayer }
				elseif bucket then { "rbxassetid://" .. R.PaintBucket }
				elseif m.crate then { ProgressConfig.Icons["crate_" .. string.lower(m.crate)] }
				else { ProgressConfig.Icons.cash }
			for z, id in ids do
				local im = Instance.new("ImageLabel")
				im.BackgroundTransparency = 1
				im.Image = id or ""
				im.ScaleType = Enum.ScaleType.Fit
				im.AnchorPoint = Vector2.new(0.5, 0.5)
				im.Position = UDim2.fromScale(0.5, 0.5)
				im.Size = UDim2.fromScale(if bucket then 0.78 else 0.66, if bucket then 0.78 else 0.66)
				im.ZIndex = z
				im.Parent = disc
				table.insert(icons, im)
			end
		end
		-- under it: its cash, or for the paint EXCLUSIVE (user 11-06: "make it say EXCLUSIVE instead of 50k"), in the paint's blue
		local word = if m.paint and type(R.PaintLabel) == "string" and R.PaintLabel ~= "" then R.PaintLabel else nil
		local amt = label(slot, word or (if m.cash and m.cash > 0 then short(m.cash) else ""), cashS, F.display, DIM, {
			Name = "Cash", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, D + 1), Size = UDim2.fromOffset(D * 2, cashS + 1),
			TextXAlignment = UIKit.CENTER, TextStrokeColor3 = C.black, TextStrokeTransparency = 0.35,
		})
		amt.TextSize = cashS
		if word then
			-- a long word under the last circle: centred on it while there's room, else leaning right (the bar's end has room) and only
			-- then smaller, never into the cash under the circle before it
			local far = Vector2.new(100000, 100000)
			local need = TextService:GetTextSize(word, cashS, F.display, far).X + 4
			local prev = R.Marks[i - 1]
			local leftRoom = need
			if prev then
				local prevText = if prev.cash and prev.cash > 0 then short(prev.cash) else ""
				local prevW = TextService:GetTextSize(prevText, cashS, F.display, far).X
				leftRoom = math.max(D * 0.5, (x - prev.at / R.Total) * W - prevW / 2 - math.max(3, cashS * 0.4))
			end
			local rightRoom = D * 1.6
			local L = math.min(leftRoom, need / 2)
			local Rr = math.min(rightRoom, need - L)
			if L + Rr < need then
				L = math.min(leftRoom, need - Rr)
			end
			amt.AnchorPoint = Vector2.new(0, 0)
			amt.Position = UDim2.fromOffset(math.floor(D / 2 - L), D + 1)
			amt.Size = UDim2.fromOffset(math.ceil(L + Rr), cashS + 1)
			if L + Rr < need then
				amt.TextScaled = true
				local cap = Instance.new("UITextSizeConstraint")
				cap.MaxTextSize = cashS
				cap.MinTextSize = 1
				cap.Parent = amt
			end
		end
		local pop = Instance.new("UIScale")
		pop.Parent = slot
		marks[i] = { line = line, disc = disc, ring = ring, icons = icons, amt = amt, pop = pop, paint = m.paint == true and not bucket, word = word ~= nil, lit = nil }
	end
	-- the outline, over the fill (a stroke on the fill itself would be covered by it)
	local outline = frame(track, { Name = "Outline", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	corner(outline, "full")
	edgeOn(outline, EDGE, math.max(1.5, H * 0.1))
	-- the car at the end of the fill
	local car = carIcon(holder, H)
	car.Position = UDim2.new(0, 0, 0, math.floor(H * 0.5))
	-- what a mark just gave, under it all for a moment
	local toastS = sizeOf(16, 10, k)
	local toast = label(root, "", toastS, F.display, GOLD, {
		Name = "Toast", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, toastS + 4), LayoutOrder = 4, TextXAlignment = UIKit.CENTER,
		TextTransparency = 1, TextStrokeColor3 = EDGE, TextStrokeTransparency = 1,
	})
	toast.TextSize = toastS
	ui = { root = root, title = title, tg = tg, clock = clock, fill = fill, fg = fg, car = car, marks = marks, toast = toast, W = W, H = H }
	shownK = math.clamp(seconds / R.Total, 0, 1)
end

local function ensure(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local g = Instance.new("ScreenGui")
	g.Name = "AdminRunBar"
	g.ResetOnSpawn = false
	g.DisplayOrder = 54
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- (11-06, user: "place the run from cia higher up": in the top row between Roblox's own buttons, not below them; the device's notch still kept clear)
	g.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	return g
end

function Bar.show(carLook: { [string]: any }?)
	look = carLook
	local g = ensure()
	g.Enabled = true
	build(g)
end

function Bar.hide()
	if gui then
		gui:Destroy()
		gui = nil
	end
	ui = nil
	player:SetAttribute("AdminRunBottom", nil)
end

function Bar.shown(): boolean
	return ui ~= nil
end

-- What the server says: seconds into this run, marks paid (in order).
function Bar.set(s: number, p: number)
	local before = paid
	seconds, paid = s, p
	if ui and p > before then
		for i = before + 1, p do
			local m = ui.marks[i]
			if m then
				m.pop.Scale = 1.45
				UIKit.tween(m.pop, 0.45, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			end
		end
		UIKit.sound("reward")
	end
end

-- A reward's words under the bar: up at once, fading after a moment.
local toastId = 0
function Bar.toast(text: string)
	if not ui or text == "" then
		return
	end
	toastId += 1
	local id = toastId
	local t = ui.toast
	t.Text = text
	t.TextTransparency = 0
	t.TextStrokeTransparency = 0.3
	task.delay(1.8, function()
		if ui and ui.toast == t and toastId == id then
			UIKit.tween(t, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
	end)
end

function Bar.step(dt: number)
	if not ui or not gui then
		return
	end
	if screenOf(gui) ~= builtFor then
		build(gui)
	end
	local R = Config.Run
	local target = math.clamp(seconds / R.Total, 0, 1)
	if target < shownK then
		shownK = math.max(target, shownK - dt * 0.6)
	else
		shownK = target
	end
	phase += dt * 0.45
	acc += dt
	if acc < 1 / 30 then
		return
	end
	acc = 0
	ui.fg.Color = wave(phase, 3)
	ui.fg.Transparency = cut(shownK)
	ui.tg.Color = wave(phase * 0.8, 1.2)
	ui.car.Position = UDim2.new(0, math.floor(ui.W * shownK), 0, math.floor(ui.H * 0.5))
	-- where the bar ends at the bottom, in screen px (user 11-06: "place the arrest notification not covered by the run from cia so make it a container
	-- system"): the HUD's caught bar stacks under this (Hud hook, AdminRunBottom)
	local bottom = math.ceil(ui.root.AbsolutePosition.Y + ui.root.AbsoluteSize.Y)
	if player:GetAttribute("AdminRunBottom") ~= bottom then
		player:SetAttribute("AdminRunBottom", bottom)
	end
	local txt = clockText(seconds)
	if ui.clock.Text ~= txt then
		ui.clock.Text = txt
	end
	-- the rewards: paid ones filled gold, the next one's ring pulsing, the rest dim
	local pulse = 0.5 + 0.5 * math.sin(phase * 9)
	for i, m in ui.marks do
		local state = if i <= paid then "paid" elseif i == paid + 1 then "next" else "dim"
		if state ~= m.lit or state == "next" then
			m.lit = state
			if not m.paint then
				m.disc.BackgroundColor3 = if state == "paid" then GOLD else TRACK
			end
			m.disc.BackgroundTransparency = if state == "dim" then 0.4 else 0.1
			m.ring.Transparency = if state == "dim" then 0.45 elseif state == "next" then 0.5 * (1 - pulse) else 0
			for _, im in m.icons do
				im.ImageTransparency = if state == "dim" then 0.45 else 0
			end
			local rest = if m.word then (R.PaintLabelColor or DIM) else DIM
			m.amt.TextColor3 = if state == "paid" then GOLD elseif state == "next" then rest:Lerp(C.white, pulse) else rest
			if m.line then
				m.line.BackgroundTransparency = if state == "paid" then 0.1 else 0.45
			end
		end
	end
end

return Bar
