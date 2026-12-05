--!strict
-- AdminRunBar: the bar across the top of the screen during Admin Abuse's run (user: "add a top bar that says "RUN FOR REWARDS" in a gradient moving
-- style orange and yellow text. The bar itself should have rounded adges left and right, it should fill with that same color and at the end of the bar
-- when it fills should be like a tesla roadster icon. Have rewards increasing as the bar increases ... Add lines in the bar with rewards").
--   * the title, its orange and yellow running through it, and the time of this run beside it
--   * a rounded bar, 30:00 end to end (Config.Run.Total), filling in the same running colours; the fill is the whole bar's shape cut off where the run
--     is (a transparency step in the same gradient), so its ends stay round at any length
--   * the player's own Roadster riding the end of the fill: the real car in their look, side on, in a ViewportFrame (it doesn't move, so it's drawn once)
--   * a line at each mark, its reward under it (two rows, so they don't run into each other on a phone): dim until it's paid, then bright; the next
--     one pulses; the last is the exclusive paint
--   Bar.show(look) / Bar.hide() / Bar.set(seconds, paid) / Bar.step(dt) (every frame while shown)
-- Every size follows the screen like AdminBanner's: a size on a 1280 x 720 screen, kept at a least size a phone can read.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

local ORANGE = Color3.fromRGB(255, 116, 18)
local YELLOW = Color3.fromRGB(255, 216, 60)
local EDGE = Color3.fromRGB(110, 48, 6) -- the outline round the orange: a darker shade of it
local TRACK = Color3.fromRGB(30, 24, 20)
local DIM = Color3.fromRGB(150, 140, 128)
local GOLD = Color3.fromRGB(255, 214, 90)

local function screenOf(g: ScreenGui): Vector2
	return Bar.debugScreen or g.AbsoluteSize
end

local function screenK(size: Vector2): number
	return math.clamp(math.min(size.X / 1280, size.Y / 720), 0.3, 3.2)
end

local function sizeOf(design: number, least: number, k: number): number
	return math.floor(math.max(least, design * k) + 0.5)
end

-- orange and yellow in waves along it, moving with t
local function wave(t: number, waves: number): ColorSequence
	local kp = {}
	for i = 0, 12 do
		local x = i / 12
		local k = 0.5 + 0.5 * math.sin((x * waves - t) * math.pi * 2)
		kp[i + 1] = ColorSequenceKeypoint.new(x, ORANGE:Lerp(YELLOW, k))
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

local function short(n: number): string
	if n >= 1000 then
		local k = n / 1000
		return "$" .. (if k == math.floor(k) then tostring(math.floor(k)) else string.format("%.1f", k)) .. "K"
	end
	return "$" .. tostring(n)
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

local function image(parent: Instance, id: string?, size: number, order: number): ImageLabel
	local im = Instance.new("ImageLabel")
	im.BackgroundTransparency = 1
	im.Image = id or ""
	im.ScaleType = Enum.ScaleType.Fit
	im.Size = UDim2.fromOffset(size, size)
	im.LayoutOrder = order
	im.Parent = parent
	return im
end

-- The player's Roadster, side on, nose to the right (toward where the bar fills): drawn once.
local function carView(parent: Instance, w: number, h: number): Instance
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Car"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(w, h)
	vp.AnchorPoint = Vector2.new(0.5, 0.62)
	vp.Ambient = Color3.fromRGB(150, 150, 158)
	vp.LightColor = Color3.fromRGB(255, 246, 232)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vp.ZIndex = 4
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
		-- from the car's right: the screen's right is the car's front (-Z)
		local dist = (size.Z * 0.5) / (math.tan(math.rad(cam.FieldOfView * 0.5)) * (w / h)) * 1.08
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(dist, dist * 0.12, -dist * 0.06), cf.Position)
		cam.Parent = vp
		vp.CurrentCamera = cam
	end)
	if not ok then
		-- (no car to draw: the game's own little car icon)
		vp:ClearAllChildren()
		UIKit.carIcon(vp, h, YELLOW, UDim2.fromScale(0.5, 0.5))
	end
	return vp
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
	local titleS = sizeOf(22, 12, k)
	local chipS = sizeOf(13, 9, k)
	local timeS = sizeOf(11, 8, k)
	local icon = chipS + sizeOf(5, 3, k)
	local rowH = icon + timeS + sizeOf(2, 1, k)
	local root = frame(g, {
		Name = "Run", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, sizeOf(6, 3, k)),
		Size = UDim2.fromOffset(W + H * 4, 0), AutomaticSize = Enum.AutomaticSize.Y,
	})
	UIKit.list(root, "y", sizeOf(4, 2, k), Enum.HorizontalAlignment.Center)
	-- the title and the clock
	local top = frame(root, { Name = "Title", Size = UDim2.fromOffset(0, titleS + 4), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1 })
	UIKit.list(top, "x", sizeOf(10, 5, k), Enum.HorizontalAlignment.Center)
	local title = label(top, "RUN FOR REWARDS", titleS, F.display, C.white, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
	title.TextSize = titleS
	local tg = Instance.new("UIGradient")
	tg.Color = wave(0, 1.2)
	tg.Parent = title
	local ts = Instance.new("UIStroke")
	ts.Color = EDGE
	ts.Thickness = math.max(1.5, titleS * 0.09)
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ts.Parent = title
	local clock = label(top, "0:00", math.floor(titleS * 0.9), F.display, C.white, {
		AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, TextStrokeColor3 = C.black, TextStrokeTransparency = 0.2,
	})
	clock.TextSize = math.floor(titleS * 0.9)
	-- the bar, and room for two rows of rewards under it
	local holder = frame(root, { Name = "Holder", Size = UDim2.fromOffset(W, H + rowH * 2 + sizeOf(6, 3, k)), LayoutOrder = 2 })
	local track = frame(holder, { Name = "Track", BackgroundTransparency = 0.15, BackgroundColor3 = TRACK, Size = UDim2.fromOffset(W, H) })
	corner(track, "full")
	local fill = frame(track, { Name = "Fill", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	corner(fill, "full")
	local fg = Instance.new("UIGradient")
	fg.Color = wave(0, 3)
	fg.Transparency = cut(0)
	fg.Parent = fill
	-- a soft light along the top for depth, over all of it
	local gloss = frame(track, { Name = "Gloss", BackgroundTransparency = 0, BackgroundColor3 = C.white, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	corner(gloss, "full")
	local gg = Instance.new("UIGradient")
	gg.Rotation = 90
	gg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(0.45, 0.92), NumberSequenceKeypoint.new(1, 1) })
	gg.Parent = gloss
	-- the marks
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
		-- its reward under it: the icon(s), the amount, its time
		local row = (i - 1) % 2
		local chip = frame(holder, {
			Name = "Reward" .. i, AnchorPoint = Vector2.new(if x >= 0.999 then 1 else 0.5, 0),
			Position = UDim2.new(x, if x >= 0.999 then H * 0.5 else 0, 0, H + sizeOf(4, 2, k) + row * rowH),
			Size = UDim2.fromOffset(0, rowH), AutomaticSize = Enum.AutomaticSize.X,
		})
		local stack = frame(chip, { Size = UDim2.fromOffset(0, rowH), AutomaticSize = Enum.AutomaticSize.X })
		UIKit.list(stack, "y", 0, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)
		local line1 = frame(stack, { Size = UDim2.fromOffset(0, icon), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1 })
		UIKit.list(line1, "x", math.floor(icon * 0.12), Enum.HorizontalAlignment.Center)
		local parts = {}
		if m.paint then
			local sw = UIKit.circle(line1, icon, { BackgroundTransparency = 0, BackgroundColor3 = Config.Run.PaintColor })
			sw.LayoutOrder = 1
			edgeOn(sw, Color3.fromRGB(120, 54, 8), math.max(1, math.floor(icon * 0.1)))
			table.insert(parts, sw)
		end
		if m.cash and m.cash > 0 then
			table.insert(parts, image(line1, ProgressConfig.Icons.cash, icon, 2))
			local amt = label(line1, short(m.cash), chipS, F.display, DIM, { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3 })
			amt.TextSize = chipS
			table.insert(parts, amt)
		end
		if m.crate then
			table.insert(parts, image(line1, ProgressConfig.Icons["crate_" .. string.lower(m.crate)], icon, 4))
		end
		local when = label(stack, clockText(m.at), timeS, F.display, DIM, {
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, timeS + 2), LayoutOrder = 2, TextXAlignment = UIKit.CENTER,
		})
		when.TextSize = timeS
		local pop = Instance.new("UIScale")
		pop.Parent = chip
		marks[i] = { line = line, chip = chip, parts = parts, when = when, pop = pop, lit = nil }
	end
	-- the outline, over the fill (a stroke on the fill itself would be covered by it)
	local outline = frame(track, { Name = "Outline", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	corner(outline, "full")
	edgeOn(outline, EDGE, math.max(1.5, H * 0.1))
	-- the car at the end of the fill
	local car = carView(holder, math.floor(H * 3.6), math.floor(H * 1.3))
	car.Position = UDim2.new(0, 0, 0, math.floor(H * 0.5))
	-- what a mark just gave, under it all for a moment
	local toastS = sizeOf(16, 10, k)
	local toast = label(root, "", toastS, F.display, GOLD, {
		Name = "Toast", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, toastS + 4), LayoutOrder = 3, TextXAlignment = UIKit.CENTER,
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
	g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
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
	-- the fill: follows the run up, drains quickly when it starts again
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
	local txt = clockText(seconds)
	if ui.clock.Text ~= txt then
		ui.clock.Text = txt
	end
	-- the marks: paid ones bright, the next one pulsing, the rest dim
	local pulse = 0.5 + 0.5 * math.sin(phase * 9)
	for i, m in ui.marks do
		local state = if i <= paid then "paid" elseif i == paid + 1 then "next" else "dim"
		if state ~= m.lit or state == "next" then
			m.lit = state
			local col = if state == "paid" then GOLD elseif state == "next" then DIM:Lerp(C.white, pulse) else DIM
			local fade = if state == "dim" then 0.45 else 0
			for _, p in m.parts do
				if p:IsA("TextLabel") then
					p.TextColor3 = col
				elseif p:IsA("ImageLabel") then
					p.ImageTransparency = fade
				else
					p.BackgroundTransparency = fade
				end
			end
			m.when.TextColor3 = if state == "paid" then GOLD else DIM
			if m.line then
				m.line.BackgroundTransparency = if state == "paid" then 0.1 else 0.45
			end
		end
	end
end

return Bar
