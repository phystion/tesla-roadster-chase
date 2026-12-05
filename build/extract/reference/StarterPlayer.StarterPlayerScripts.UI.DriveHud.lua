--!strict
-- DriveHud: the driver's screen, over the first-person view from the driver's
-- seat (CameraController). Top: the next-stop card and STOPS / RADIO (left), one
-- pill with speed and time left (centre, today's theme beside it on PC), the
-- minimap and the friend's makeup progress (right). On touch devices big
-- see-through buttons leave the road and the wheel in view: LEFT / RIGHT bottom
-- left, GAS with BRAKE and HONK bottom right (the default thumbstick is hidden
-- while driving). UIController opens it while you are the driver.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Config = require(Shared.Config)
local Stops = require(Shared.Stops)
local RoadNetwork = require(Shared.RoadNetwork)
local LookCodec = require(Shared.LookCodec)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)
local RadioPanel = require(script.Parent.RadioPanel)

local player = Players.LocalPlayer
local C = UIKit.Colors

local DriveHud = {}

local gui: ScreenGui
local root: Frame
local DriveController: any
local els: { [string]: any } = {}
local held = { left = false, right = false, gas = false, brake = false }
local phone = false
local open = false
local friendStrokes = 0
local friendId: number? = nil
local stopsOpen = false

local GLASS = Color3.fromRGB(91, 31, 78) -- our deep plum, see-through over the road
local DOT = utf8.char(0xB7)

local MAP_CENTER = Vector3.new(0, 0, -40)
local MAP_EXTENT = 520 -- studs from centre to the map square's edge

local function fmtTime(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", sec // 60, sec % 60)
end

local function sendTouch()
	local throttle = (if held.gas then 1 else 0) - (if held.brake then 1 else 0)
	local steer = (if held.right then 1 else 0) - (if held.left then 1 else 0)
	DriveController:SetTouch(held.gas or held.brake or held.left or held.right, throttle, steer)
end

-- A pedal stays held for as long as the finger that pressed it is down, even if
-- it slides off the button (the InputObject itself reports when it ends).
local function holdButton(btn: GuiButton, key: string)
	local baseT = btn.BackgroundTransparency
	btn.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.Touch and t ~= Enum.UserInputType.MouseButton1 then
			return
		end
		held[key] = true
		btn.BackgroundTransparency = math.max(0, baseT - 0.3)
		sendTouch()
		local conn: RBXScriptConnection
		conn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			local st = input.UserInputState
			if st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel then
				conn:Disconnect()
				held[key] = false
				btn.BackgroundTransparency = baseT
				sendTouch()
			end
		end)
	end)
end

-- see-through driving buttons (the road stays visible behind them): a soft fill,
-- a white rim, a drawn icon and at most one word
local function glassButton(parent: Instance, opts: { [string]: any }): TextButton
	local b = UIKit.make("TextButton", {
		Name = opts.Name,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = opts.Color or GLASS,
		BackgroundTransparency = opts.Transparency or 0.5,
		Size = opts.Size,
		AnchorPoint = opts.AnchorPoint or Vector2.zero,
		Position = opts.Position,
		Parent = parent,
	})
	UIKit.corner(b, opts.Radius or 20)
	UIKit.stroke(b, C.White, 3)
	if opts.Text then
		local size = opts.TextSize or 16
		local centred = opts.Centre == true
		UIKit.text(b, {
			Name = "Label",
			Text = opts.Text,
			TextSize = size,
			Color = C.White,
			Stroke = opts.TextStroke or C.PinkDark,
			XAlign = Enum.TextXAlignment.Center,
			AnchorPoint = if centred then Vector2.new(0.5, 0.5) else Vector2.new(0.5, 1),
			Position = if centred then UDim2.fromScale(0.5, 0.5) else UDim2.new(0.5, 0, 1, -math.floor(size * 0.45)),
			Size = UDim2.new(1, -8, 0, size + 4),
		})
	end
	return b
end

-- "<" or ">" drawn with two rounded bars (dir -1 = left, 1 = right)
local function chevron(parent: Instance, dir: number, size: number)
	local holder = UIKit.make("Frame", { Name = "Chevron", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(size, size), Parent = parent })
	local len, thick = size * 0.66, math.max(5, math.floor(size * 0.17))
	local c45 = math.cos(math.rad(45))
	local ext = -dir -- the bars run back from the point
	local vx = dir * len * c45 / 2
	for _, sgn in { -1, 1 } do
		local bar = UIKit.make("Frame", {
			BackgroundColor3 = C.White,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, vx + ext * (len / 2) * c45, 0.5, sgn * (len / 2) * c45),
			Size = UDim2.fromOffset(len + thick * 0.5, thick),
			Rotation = 45 * sgn * ext,
			Parent = holder,
		})
		UIKit.corner(bar, 999)
	end
end

-- a pedal: a rounded outline with grip lines
local function pedal(parent: Instance, w: number, h: number, y: number)
	local p = UIKit.make("Frame", { Name = "Pedal", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(w, h), Parent = parent })
	UIKit.corner(p, math.floor(math.min(w, h) * 0.3))
	UIKit.stroke(p, C.White, 3)
	for i = 1, 3 do
		local line = UIKit.make("Frame", { BackgroundColor3 = C.White, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(i / 4, 0, 0.5, 0), Size = UDim2.new(0, 3, 1, -math.floor(h * 0.42)), Parent = p })
		UIKit.corner(line, 2)
	end
end

local function honk()
	Net.send("CarHorn")
end

local function myCar(): Model?
	return Store.get("car")
end

local function mapPoint(pos: Vector3, size: number): UDim2
	local x = (pos.X - MAP_CENTER.X) / MAP_EXTENT
	local y = (pos.Z - MAP_CENTER.Z) / MAP_EXTENT
	local half = size * 0.36 -- the town square sits inside the round map
	return UDim2.new(0.5, x * half, 0.5, y * half)
end

local function buildMinimap(parent: Instance, size: number, pos: UDim2, anchor: Vector2)
	local holder = UIKit.make("Frame", { Name = "Minimap", BackgroundColor3 = C.White, Size = UDim2.fromOffset(size, size), Position = pos, AnchorPoint = anchor, Parent = parent })
	UIKit.corner(holder, 999)
	UIKit.stroke(holder, C.PinkLight, 5)
	local map = UIKit.make("Frame", { Name = "Map", BackgroundColor3 = Color3.fromRGB(196, 238, 178), Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5), Parent = holder })
	UIKit.corner(map, 999)
	-- roads
	for _, e in RoadNetwork.Edges do
		local a = RoadNetwork.Nodes[e[1]]
		local b = RoadNetwork.Nodes[e[2]]
		local half = (size - 10) * 0.36
		local ax, ay = (a.X - MAP_CENTER.X) / MAP_EXTENT * half, (a.Z - MAP_CENTER.Z) / MAP_EXTENT * half
		local bx, by = (b.X - MAP_CENTER.X) / MAP_EXTENT * half, (b.Z - MAP_CENTER.Z) / MAP_EXTENT * half
		local len = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
		local road = UIKit.make("Frame", {
			BackgroundColor3 = if e.kind == "dirt" then Color3.fromRGB(214, 170, 120) else Color3.fromRGB(255, 255, 255),
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, (ax + bx) / 2, 0.5, (ay + by) / 2),
			Size = UDim2.fromOffset(len + 4, math.max(3, size / 45)),
			Rotation = math.deg(math.atan2(by - ay, bx - ax)),
			Parent = map,
		})
		road.ZIndex = 2
	end
	-- stops
	local dots = {}
	for _, stop in Stops.List do
		local d = UIKit.make("Frame", { Name = stop.id, BackgroundColor3 = stop.color, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size / 18, size / 18), Position = mapPoint(stop.zone, size - 10), ZIndex = 3, Parent = map })
		UIKit.corner(d, 999)
		UIKit.stroke(d, C.White, 1.5)
		dots[stop.id] = d
	end
	local me = UIKit.make("TextLabel", { Name = "Me", BackgroundTransparency = 1, Text = utf8.char(0x25B2), TextColor3 = C.Pink, Font = Enum.Font.GothamBlack, TextScaled = true, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(size / 9, size / 9), ZIndex = 5, Parent = map })
	UIKit.textStroke(me, C.White, 2)
	local north = UIKit.text(holder, { Text = "N", TextSize = math.max(14, size / 12), Color = C.White, Stroke = C.Pink, XAlign = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(20, 20), ZIndex = 6 })
	north.ZIndex = 6
	els.mapSize = size - 10
	els.mapDots = dots
	els.mapMe = me
end

local function setStopsOpen(on: boolean)
	stopsOpen = on
	if els.stopsPanel then
		els.stopsPanel.Visible = on or not phone
	end
	if on and phone then
		RadioPanel:SetOpen(false) -- both drop down into the same spot
	end
end

local function buildStops(parent: Instance)
	-- PC: a list down the left side. Phones: a two-column dropdown under the STOPS
	-- pill, short enough to clear the steering pedals.
	local cols = if phone then 2 else 1
	local w = if phone then 340 else 330
	local rowH = if phone then 34 else 32 -- phones: taller rows are easier to hit
	local top = if phone then 32 else 34
	local rowsN = math.ceil(#Stops.List / cols)
	local panel = UIKit.panel(parent, {
		Name = "StopsPanel",
		Size = UDim2.fromOffset(w, top + rowH * rowsN + (if phone then 8 else 6)),
		Position = if phone then UDim2.fromOffset(10, 112) else UDim2.fromOffset(20, 176),
		Radius = if phone then 18 else 20,
		Depth = 4,
	})
	local holder = panel.Parent :: Frame
	holder.ZIndex = 5
	UIKit.text(panel, { Text = "STOPS", TextSize = if phone then 16 else 18, Color = C.Pink, Stroke = C.White, Position = UDim2.fromOffset(14, 6), Size = UDim2.fromOffset(80, 22) })
	if not phone then
		UIKit.text(panel, { Text = "tap to set GPS", TextSize = 13, Font = UIKit.BodyFont, Color = C.TextSoft, XAlign = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), Size = UDim2.fromOffset(140, 18) })
	end
	if phone then
		UIKit.button(panel, { Name = "Close", Style = "white", Icon = "close", TextSize = 14, Size = UDim2.fromOffset(30, 26), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), OnClick = function()
			setStopsOpen(false)
		end })
	end
	local rows = {}
	local cellW = (w - 16 - (cols - 1) * 6) / cols
	for i, stop in Stops.List do
		local col = (i - 1) % cols
		local r = (i - 1) // cols
		local row = UIKit.make("TextButton", { Name = stop.id, Text = "", AutoButtonColor = false, BackgroundColor3 = C.Row, Position = UDim2.fromOffset(8 + col * (cellW + 6), top + r * rowH), Size = UDim2.fromOffset(cellW, rowH - 4), Parent = panel })
		UIKit.corner(row, 10)
		local st = UIKit.stroke(row, C.RowStroke, 2)
		local dot = UIKit.make("Frame", { BackgroundColor3 = stop.color, Size = UDim2.fromOffset(rowH - 12, rowH - 12), Position = UDim2.new(0, 4, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row })
		UIKit.corner(dot, 8)
		local ic = UIKit.icon(dot, stop.glyph, rowH - 16)
		ic.Position = UDim2.fromScale(0.5, 0.5)
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		local chipW = if phone then 32 else 76
		local name = UIKit.text(row, { Name = "StopName", Text = stop.name, TextSize = if phone then 14 else 16, Scaled = phone, Wrap = phone, Position = UDim2.fromOffset(rowH - 4, 0), Size = UDim2.new(1, -(rowH - 4) - chipW - 6, 1, 0) })
		if phone then
			UIKit.make("UITextSizeConstraint", { MaxTextSize = 15, MinTextSize = 12, Parent = name })
			UIKit.make("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2), Parent = name })
		end
		local chip = UIKit.text(row, { Name = "Chip", Text = "", TextSize = if phone then 12 else 13, Font = UIKit.BodyFont, Color = C.PinkDark, XAlign = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 0), Size = UDim2.new(0, chipW, 1, 0) })
		row.Activated:Connect(function()
			UIKit.click()
			Net.send("SetDestination", stop.id)
			if phone then
				setStopsOpen(false)
			end
		end)
		rows[stop.id] = { row = row, stroke = st, chip = chip, name = name, inset = rowH - 4, chipW = chipW }
	end
	els.stopRows = rows
	els.stopsPanel = holder
	setStopsOpen(stopsOpen)
end

local function build()
	for _, c in root:GetChildren() do
		if not c:IsA("UIScale") then
			c:Destroy()
		end
	end
	els = {}
	local touchUI = UIKit.isTouch()

	-- top centre: today's theme (PC) and one pill with speed and time left; the
	-- five bars inside fill up with speed
	local top = UIKit.make("Frame", { Name = "Top", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, if phone then 6 else 8), Size = UDim2.fromOffset(if phone then 220 else 640, if phone then 40 else 52), Parent = root })
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = top })
	local theme = UIKit.chip(top, { Name = "Theme", Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X })
	theme.LayoutOrder = 1
	UIKit.icon(theme, "crown", 26)
	els.themeText = UIKit.text(theme, { Text = "", TextSize = 22, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 2 })
	theme.Visible = not phone
	local pillW, pillH = if phone then 200 else 260, if phone then 40 else 52
	local pill = UIKit.make("Frame", { Name = "Speed", BackgroundColor3 = C.White, Size = UDim2.fromOffset(pillW, pillH), LayoutOrder = 2, Parent = top })
	UIKit.corner(pill, 999)
	UIKit.stroke(pill, C.White, 3)
	UIKit.gradient(pill, C.PinkLight, C.Pink, C.PinkDark)
	els.speedText = UIKit.text(pill, { Text = "0 MPH", TextSize = if phone then 19 else 24, Color = C.White, Stroke = C.PinkDark, XAlign = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, if phone then 2 else 3), Size = UDim2.new(1, 0, 0, if phone then 25 else 32) })
	local segRow = UIKit.make("Frame", { Name = "Bars", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, if phone then -6 else -8), Size = UDim2.fromOffset(if phone then 116 else 150, if phone then 5 else 6), Parent = pill })
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = segRow })
	els.segments = {}
	for i = 1, 5 do
		local seg = UIKit.make("Frame", { BackgroundColor3 = C.White, BackgroundTransparency = 0.62, BorderSizePixel = 0, Size = UDim2.new(0.2, -4, 1, 0), LayoutOrder = i, Parent = segRow })
		UIKit.corner(seg, 999)
		els.segments[i] = seg
	end
	els.theme = theme
	els.speedPill = pill

	-- next stop card
	local cardW, cardH = if phone then 230 else 330, if phone then 54 else 84
	local card = UIKit.panel(root, { Name = "NextStop", Size = UDim2.fromOffset(cardW, cardH), Position = if phone then UDim2.fromOffset(10, 8) else UDim2.fromOffset(20, 76), Radius = if phone then 16 else 22, Depth = 4 })
	local iconSize = if phone then 36 else 52
	local iconBox = UIKit.make("Frame", { Name = "IconBox", BackgroundColor3 = C.Cyan, Size = UDim2.fromOffset(iconSize, iconSize), Position = UDim2.new(0, 10, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = card })
	UIKit.corner(iconBox, 12)
	els.stopIcon = UIKit.icon(iconBox, "pin", iconSize * 0.62)
	els.stopIcon.Position = UDim2.fromScale(0.5, 0.5)
	els.stopIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	els.stopIconBox = iconBox
	iconBox.Visible = false -- words only: the stop name says where we're going
	local tx = 14
	els.stopSmall = UIKit.text(card, { Text = "", TextSize = 14, Font = UIKit.BodyFont, Color = C.CyanDark, Position = UDim2.fromOffset(tx, if phone then 6 else 9), Size = UDim2.new(1, -tx - 8, 0, 17) })
	els.stopName = UIKit.text(card, { Text = "", TextSize = if phone then 20 else 25, Position = UDim2.fromOffset(tx, if phone then 24 else 26), Size = UDim2.new(1, -tx - 8, 0, if phone then 24 else 29) })
	els.stopName.TextTruncate = Enum.TextTruncate.AtEnd
	els.stopPerk = UIKit.text(card, { Text = "", TextSize = 14, Font = UIKit.BodyFont, Color = C.PinkDark, Position = UDim2.fromOffset(tx, 57), Size = UDim2.new(1, -tx - 8, 0, 17) })
	els.stopPerk.Visible = not phone -- phones: just where and how far
	els.stopCard = card.Parent

	-- stops list (always on PC, a button on phones)
	buildStops(root)
	if phone then
		els.stopsButton = UIKit.button(root, { Name = "StopsButton", Style = "pink", Text = "STOPS", TextSize = 16, Size = UDim2.fromOffset(110, 36), Position = UDim2.fromOffset(10, 70), OnClick = function()
			setStopsOpen(not stopsOpen)
		end })
	end

	-- minimap + friend progress
	local mapSize = if phone then 110 else 190
	buildMinimap(root, mapSize, UDim2.new(1, if phone then -8 else -20, 0, if phone then 6 else 10), Vector2.new(1, 0))
	local fw = if phone then 170 else 230
	local friend = UIKit.panel(root, { Name = "Friend", Size = UDim2.fromOffset(fw, if phone then 38 else 58), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, if phone then -8 else -20, 0, if phone then 124 else 214), Radius = 16, Depth = 3, Color = Color3.fromRGB(246, 238, 255), StrokeColor = C.Lilac })
	els.friendText = UIKit.text(friend, { Text = "", TextSize = if phone then 14 else 15, Font = UIKit.BodyFont, Color = C.LilacDark, Position = UDim2.fromOffset(12, if phone then 3 else 8), Size = UDim2.new(1, -24, 0, 17) })
	els.friendText.TextTruncate = Enum.TextTruncate.AtEnd
	local bar = UIKit.make("Frame", { BackgroundColor3 = Color3.fromRGB(226, 214, 250), Position = UDim2.new(0, 12, 1, if phone then -10 else -16), Size = UDim2.new(1, -24, 0, if phone then 6 else 8), Parent = friend })
	UIKit.corner(bar, 999)
	local fill = UIKit.make("Frame", { BackgroundColor3 = C.White, Size = UDim2.fromScale(0, 1), Parent = bar })
	UIKit.corner(fill, 999)
	UIKit.gradient(fill, Color3.fromRGB(216, 194, 255), C.Lilac, Color3.fromRGB(142, 102, 242))
	els.friendFill = fill
	els.friend = friend.Parent

	-- radio
	RadioPanel:Build(root, phone)
	RadioPanel.onOpen = function()
		setStopsOpen(false)
	end

	-- controls
	local controls = UIKit.make("Frame", { Name = "Controls", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = root })
	els.controls = controls
	if touchUI then
		local k = if phone then 1 else 1.15
		local pad = math.floor((if phone then 16 else 20) * k)
		local gap = math.floor(10 * k)
		local steerW, steerH = math.floor(92 * k), math.floor(82 * k)
		local steerX = math.floor((if phone then 30 else 40) * k)
		local leftBtn = glassButton(controls, { Name = "SteerLeft", Size = UDim2.fromOffset(steerW, steerH), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, steerX, 1, -pad) })
		chevron(leftBtn, -1, math.floor(42 * k))
		local rightBtn = glassButton(controls, { Name = "SteerRight", Size = UDim2.fromOffset(steerW, steerH), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, steerX + steerW + gap, 1, -pad) })
		chevron(rightBtn, 1, math.floor(42 * k))
		local gasW, gasH = math.floor(92 * k), math.floor(124 * k)
		local gas = glassButton(controls, { Name = "Gas", Text = "GAS", TextSize = math.floor(24 * k), Color = C.Pink, Transparency = 0.3, Size = UDim2.fromOffset(gasW, gasH), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -pad, 1, -pad) })
		pedal(gas, math.floor(30 * k), math.floor(46 * k), math.floor(20 * k))
		local sideW = math.floor(84 * k)
		local brakeH, hornH = math.floor(70 * k), math.floor(56 * k)
		local brake = glassButton(controls, { Name = "Brake", Text = "BRAKE", TextSize = math.floor(15 * k), Size = UDim2.fromOffset(sideW, brakeH), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -pad - gasW - gap, 1, -pad) })
		pedal(brake, math.floor(38 * k), math.floor(22 * k), math.floor(12 * k))
		els.brakeLabel = brake:FindFirstChild("Label")
		local horn = glassButton(controls, { Name = "Horn", Text = "HONK", TextSize = math.floor(18 * k), Centre = true, Size = UDim2.fromOffset(sideW, hornH), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -pad - gasW - gap, 1, -pad - brakeH - gap) })
		horn.Activated:Connect(function()
			UIKit.click()
			honk()
		end)
		holdButton(leftBtn, "left")
		holdButton(rightBtn, "right")
		holdButton(gas, "gas")
		holdButton(brake, "brake")
	else
		local hint = UIKit.chip(controls, { Name = "Keys", Size = UDim2.fromOffset(0, 34), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -18) })
		UIKit.text(hint, { Text = "W/S drive   A/D steer   H horn   right-drag look", TextSize = 17, Font = UIKit.BodyFont, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), Color = C.TextSoft })
	end
end

-- (UIController hides Roblox's own thumbstick while you drive; this only resets the pedals)
local function setTouchControls(drivingTouch: boolean)
	if not drivingTouch then
		held.left, held.right, held.gas, held.brake = false, false, false, false
		if DriveController then
			DriveController:SetTouch(false)
		end
	end
end

function DriveHud:Open()
	if open then
		return
	end
	open = true
	gui.Enabled = true
	if UIKit.isTouch() then
		setTouchControls(true)
	end
end

function DriveHud:Close()
	if not open then
		return
	end
	open = false
	gui.Enabled = false
	setTouchControls(false)
	setStopsOpen(false)
end

local function update()
	local car = myCar()
	if not open or not car or not els.speedText then
		return
	end
	local t = DriveController:GetTelemetry()
	local mph = t.mph
	if DriveController:GetCar() ~= car then
		local ch = car.PrimaryPart
		mph = if ch then math.floor(ch.AssemblyLinearVelocity.Magnitude * Config.Drive.MphPerStud + 0.5) else 0
	end
	local endsAt = car:GetAttribute("EndsAt")
	local timeText = if typeof(endsAt) == "number" then fmtTime(endsAt - workspace:GetServerTimeNow()) else nil
	els.speedText.Text = (if t.reversing then "R  " else "") .. mph .. " MPH" .. (if timeText then "  " .. DOT .. "  " .. timeText else "")
	local frac = math.clamp(mph / (Config.Drive.MaxSpeed * Config.Drive.MphPerStud), 0, 1)
	for i, seg in els.segments do
		seg.BackgroundTransparency = if frac >= (i - 0.5) / 5 then 0 else 0.62
	end
	if els.brakeLabel then
		els.brakeLabel.Text = if t.reversing then "REVERSE" else "BRAKE"
	end

	-- theme
	local theme = Config.themeById(car:GetAttribute("Theme"))
	if theme then
		els.themeText.Text = theme.name
	end
	els.theme.Visible = theme ~= nil and not phone

	-- next stop + stops list
	local ch = car.PrimaryPart
	local flat = if ch then Vector3.new(ch.Position.X, 0, ch.Position.Z) else Vector3.zero
	local destId = car:GetAttribute("Destination")
	local stop = Stops.ById[destId or ""]
	local cars = workspace:FindFirstChild("Cars")
	if stop then
		local dist = math.floor((flat - stop.zone).Magnitude)
		els.stopName.Text = stop.name
		els.stopSmall.Text = ("NEXT STOP  %d m"):format(dist)
		els.stopIconBox.BackgroundColor3 = stop.color
		local taken = cars and cars:GetAttribute("Taken_" .. stop.id) or 0
		els.stopPerk.Text = if taken == 0 then "1st place still open! +" .. Stops.bonusFor(stop.id, 1) else ("%d %s beat you - +%d"):format(taken, if taken == 1 then "crew" else "crews", Stops.bonusFor(stop.id, taken + 1))
	else
		els.stopName.Text = "Pick a stop!"
		els.stopSmall.Text = "NEXT STOP"
		els.stopPerk.Text = if phone then "tap STOPS" else "tap one in the list"
		els.stopIconBox.BackgroundColor3 = C.Cyan
	end
	local visitedCount = 0
	for id, r in els.stopRows or {} do
		local visited = car:GetAttribute("Visited_" .. id)
		local taken = cars and cars:GetAttribute("Taken_" .. id) or 0
		if visited then
			visitedCount += 1
			r.chip.Text = if visited == 1 then "1ST" else ("#%d"):format(visited)
			r.chip.TextColor3 = C.CyanDark
		else
			r.chip.Text = if phone then "" elseif taken == 0 then "+" .. Stops.bonusFor(id, 1) .. " first" else ("+%d"):format(Stops.bonusFor(id, taken + 1))
			r.chip.TextColor3 = C.PinkDark
		end
		local isDest = id == destId
		if phone then
			-- the name gets the chip's room until there's a 1ST / #2 to show
			r.name.Size = UDim2.new(1, -r.inset - (if r.chip.Text ~= "" then r.chipW + 6 else 6), 1, 0)
		end
		r.row.BackgroundColor3 = if isDest then Color3.fromRGB(255, 226, 241) else C.Row
		r.stroke.Color = if isDest then C.Pink else C.RowStroke
	end
	if els.stopsButton then
		UIKit.setButtonText(els.stopsButton, ("STOPS %d/%d"):format(visitedCount, #Stops.List))
	end

	-- minimap
	if ch and els.mapMe then
		local size = els.mapSize
		els.mapMe.Position = mapPoint(ch.Position, size)
		local look = ch.CFrame.LookVector
		els.mapMe.Rotation = math.deg(math.atan2(look.X, -look.Z))
		local pulse = 1 + 0.35 * math.sin(os.clock() * 6)
		for id, dot in els.mapDots do
			local s = size / 18
			if id == destId then
				s *= 1.6 * pulse
			elseif car:GetAttribute("Visited_" .. id) then
				s *= 0.7
			end
			dot.Size = UDim2.fromOffset(s, s)
		end
	end

	-- friend progress
	local artistId = car:GetAttribute("ArtistUserId")
	local artistName = if phone then "Friend" else "Your friend"
	if artistId == -1 then
		local npcFolder = workspace:FindFirstChild("NPCs")
		local seat = car:FindFirstChild("PassengerSeat", true) :: Seat?
		local occ = seat and seat.Occupant
		if occ and occ.Parent and npcFolder and occ:IsDescendantOf(npcFolder) then
			artistName = occ.Parent.Name
		end
	elseif type(artistId) == "number" then
		local p = Players:GetPlayerByUserId(artistId)
		artistName = if p then p.DisplayName else artistName
	end
	local progress = 0
	if artistId == -1 then
		local endsAtN = if typeof(endsAt) == "number" then endsAt else workspace:GetServerTimeNow() + 120
		progress = math.clamp(1 - (endsAtN - workspace:GetServerTimeNow()) / Config.Match.RideSeconds, 0.05, 1)
	elseif friendId == artistId then
		progress = math.clamp(friendStrokes / 24, 0, 1)
	end
	els.friendText.Text = string.upper(artistName) .. (if phone then " - MAKEUP" else " IS DOING MAKEUP")
	els.friendFill.Size = UDim2.fromScale(progress, 1)

	RadioPanel:Update(car)
end

function DriveHud:Init()
	gui, _, root = UIKit.screen("DriveHud", 5, function(isPhone)
		phone = isPhone
		build()
	end)
	gui.Enabled = false
	-- touch turning on or off (tablet mode, the device emulator) swaps pedals and key hints
	local builtTouch = UIKit.isTouch()
	local function recheck()
		if UIKit.isTouch() ~= builtTouch and root then
			builtTouch = UIKit.isTouch()
			build()
		end
	end
	UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(recheck)
	UserInputService:GetPropertyChangedSignal("KeyboardEnabled"):Connect(recheck)
end

function DriveHud:Start()
	DriveController = require(script.Parent.Parent.Controllers.DriveController)
	ContextActionService:BindAction("GlamHorn", function(_, state)
		if state == Enum.UserInputState.Begin and Store.get("role") == "Driver" then
			honk()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.H, Enum.KeyCode.ButtonY)
	Net.listen("LookUpdate", function(userId, buf)
		local look = LookCodec.decode(buf)
		if look then
			friendId = userId
			friendStrokes = #look.strokes
		end
	end)
	RunService.Heartbeat:Connect(update)
end

return DriveHud
