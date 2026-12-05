--!strict
-- UIKit: the Glam Ride look (light pink panels, glossy pink/cyan pills, white
-- outlines, chunky FredokaOne text) as small builder functions, plus the
-- responsive scale. Every screen is laid out at a design size — 1280x720 on
-- PC/tablet, 844x390 on phones — and a UIScale maps it onto the real screen.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

local UIKit = {}

UIKit.Colors = {
	Text = Color3.fromRGB(91, 31, 78),
	TextSoft = Color3.fromRGB(138, 61, 122),
	Panel = Color3.fromRGB(255, 244, 249),
	PanelStroke = Color3.fromRGB(255, 141, 198),
	PanelShadow = Color3.fromRGB(226, 88, 156),
	Pink = Color3.fromRGB(255, 79, 163),
	PinkLight = Color3.fromRGB(255, 154, 207),
	PinkDark = Color3.fromRGB(184, 22, 106),
	Cyan = Color3.fromRGB(63, 211, 234),
	CyanLight = Color3.fromRGB(166, 243, 251),
	CyanDark = Color3.fromRGB(11, 127, 148),
	Lilac = Color3.fromRGB(169, 131, 255),
	LilacDark = Color3.fromRGB(90, 43, 168),
	Gold = Color3.fromRGB(255, 201, 60),
	GoldDark = Color3.fromRGB(183, 116, 10),
	White = Color3.fromRGB(255, 255, 255),
	Row = Color3.fromRGB(255, 255, 255),
	RowStroke = Color3.fromRGB(255, 208, 230),
}
local C = UIKit.Colors

UIKit.Font = Enum.Font.FredokaOne
UIKit.BodyFont = Enum.Font.GothamBold

UIKit.Styles = {
	pink = { top = C.PinkLight, mid = C.Pink, bottom = Color3.fromRGB(238, 60, 147), shadow = C.PinkDark, text = C.White, stroke = C.PinkDark },
	cyan = { top = C.CyanLight, mid = C.Cyan, bottom = Color3.fromRGB(34, 188, 216), shadow = C.CyanDark, text = C.White, stroke = Color3.fromRGB(11, 110, 130) },
	lilac = { top = Color3.fromRGB(216, 194, 255), mid = C.Lilac, bottom = Color3.fromRGB(142, 102, 242), shadow = C.LilacDark, text = C.White, stroke = C.LilacDark },
	gold = { top = Color3.fromRGB(255, 243, 176), mid = Color3.fromRGB(255, 212, 94), bottom = Color3.fromRGB(255, 190, 40), shadow = Color3.fromRGB(217, 154, 18), text = Color3.fromRGB(122, 74, 0), stroke = nil },
	white = { top = C.White, mid = C.White, bottom = Color3.fromRGB(255, 233, 244), shadow = Color3.fromRGB(242, 169, 207), text = Color3.fromRGB(122, 42, 99), stroke = nil, border = C.RowStroke },
	mute = { top = Color3.fromRGB(240, 220, 232), mid = Color3.fromRGB(233, 207, 224), bottom = Color3.fromRGB(226, 196, 216), shadow = Color3.fromRGB(201, 160, 188), text = C.White, stroke = Color3.fromRGB(185, 138, 170) },
}

-- The UI uses words, not emoji. Any old emoji lookup gives an empty string, so a
-- leftover reference can never put an emoji on screen.
UIKit.Emoji = setmetatable({}, { __index = function()
	return ""
end }) :: any

-- Words for icon-only buttons (a button with an Icon and no Text shows its word).
UIKit.IconWords = {
	close = "X", left = "LEFT", right = "RIGHT", horn = "HONK", prev = "BACK", next = "NEXT",
	play = "PLAY", pause = "STOP", swap = "SWAP", undo = "UNDO", redo = "REDO", trash = "CLEAR",
	twin = "BOTH", face = "FACE", eye = "EYES", lips = "LIPS", star = "STAR", heart = "LOVE",
	bag = "SHOP", trophy = "TOP", gear = "SETTINGS", gift = "GIFT", music = "RADIO", check = "OK",
} :: { [string]: string }
UIKit.IconImages = {} :: { [string]: string } -- glyph -> "rbxassetid://..." once real icons exist

function UIKit.isPhone(): boolean
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize or Vector2.new(1280, 720)
	return math.min(v.X, v.Y) < 520
end

-- touch-first device (phone/tablet): touch and no keyboard. A touchscreen laptop keeps the keyboard hints.
function UIKit.isTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function make(className: string, props: { [string]: any }): any
	local inst = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" and k ~= "Children" then
			(inst :: any)[k] = v
		end
	end
	if props.Children then
		for _, c in props.Children do
			c.Parent = inst
		end
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end
UIKit.make = make

function UIKit.corner(parent: Instance, radius: number?): UICorner
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 16), Parent = parent })
end

function UIKit.stroke(parent: Instance, color: Color3, thickness: number?): UIStroke
	return make("UIStroke", { Color = color, Thickness = thickness or 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = parent })
end

function UIKit.textStroke(parent: Instance, color: Color3, thickness: number?): UIStroke
	return make("UIStroke", { Color = color, Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, LineJoinMode = Enum.LineJoinMode.Round, Parent = parent })
end

function UIKit.gradient(parent: Instance, top: Color3, mid: Color3, bottom: Color3): UIGradient
	return make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, top), ColorSequenceKeypoint.new(0.55, mid), ColorSequenceKeypoint.new(1, bottom) }),
		Parent = parent,
	})
end

-- A ScreenGui with a responsive UIScale. `onLayout(isPhone)` runs on resize.
function UIKit.screen(name: string, order: number?, onLayout: ((boolean) -> ())?): (ScreenGui, UIScale, Frame)
	local gui = make("ScreenGui", { Name = name, ResetOnSpawn = false, DisplayOrder = order or 1, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = false })
	local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	local scale = make("UIScale", { Parent = root })
	local lastPhone: boolean? = nil
	local function refresh()
		local abs = gui.AbsoluteSize
		if abs.X < 10 then
			return
		end
		local phone = math.min(abs.X, abs.Y) < 520
		local s = if phone then math.min(abs.X / 844, abs.Y / 390) else math.min(abs.X / 1280, abs.Y / 720)
		s = math.clamp(s, 0.45, 2)
		scale.Scale = s
		root.Size = UDim2.fromOffset(abs.X / s, abs.Y / s)
		if onLayout and phone ~= lastPhone then
			lastPhone = phone
			onLayout(phone)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	task.defer(refresh)
	return gui, scale, root
end

-- Light pink panel with a white rim, pink outline and a 3D bottom edge.
function UIKit.panel(parent: Instance, props: { [string]: any }?): Frame
	local p = props or {}
	local holder = make("Frame", {
		Name = p.Name or "Panel",
		Size = p.Size or UDim2.fromOffset(300, 200),
		Position = p.Position or UDim2.new(),
		AnchorPoint = p.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		Visible = if p.Visible == nil then true else p.Visible,
		ZIndex = p.ZIndex or 1,
		Parent = parent,
	})
	local shadow = make("Frame", { Name = "Shadow", Size = UDim2.new(1, 0, 1, 0), Position = UDim2.fromOffset(0, p.Depth or 7), BackgroundColor3 = p.ShadowColor or C.PanelShadow, ZIndex = holder.ZIndex, Parent = holder })
	UIKit.corner(shadow, p.Radius or 26)
	local body = make("Frame", { Name = "Body", Size = UDim2.fromScale(1, 1), BackgroundColor3 = p.Color or C.Panel, BackgroundTransparency = p.Transparency or 0, ZIndex = holder.ZIndex, Parent = holder })
	UIKit.corner(body, p.Radius or 26)
	UIKit.stroke(body, p.StrokeColor or C.PanelStroke, p.StrokeThickness or 4)
	return body
end

local clickSound: Sound? = nil
function UIKit.click()
	if not clickSound then
		clickSound = make("Sound", { Name = "UIClick", SoundId = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.35, Parent = SoundService })
	end
	(clickSound :: Sound):Play()
end

-- Glossy pill button. opts: Text, Style, Size, Position, AnchorPoint, Icon, TextSize, OnClick, Radius, Name
function UIKit.button(parent: Instance, opts: { [string]: any }): TextButton
	local style = UIKit.Styles[opts.Style or "pink"]
	local radius = opts.Radius or 999
	local btn = make("TextButton", {
		Name = opts.Name or "Button",
		Size = opts.Size or UDim2.fromOffset(200, 56),
		Position = opts.Position or UDim2.new(),
		AnchorPoint = opts.AnchorPoint or Vector2.zero,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = opts.ZIndex or 2,
		Parent = parent,
	})
	local shadow = make("Frame", { Name = "Shadow", Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, opts.Depth or 5), BackgroundColor3 = style.shadow, ZIndex = btn.ZIndex, Parent = btn })
	UIKit.corner(shadow, if radius == 999 then 999 else radius)
	local face = make("Frame", { Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = btn.ZIndex, Parent = btn })
	UIKit.corner(face, if radius == 999 then 999 else radius)
	UIKit.gradient(face, style.top, style.mid, style.bottom)
	UIKit.stroke(face, style.border or C.White, opts.BorderThickness or 3)
	local shine = make("Frame", { Name = "Shine", Size = UDim2.new(1, -16, 0.32, 0), Position = UDim2.fromOffset(8, 4), BackgroundColor3 = C.White, BackgroundTransparency = 0.72, ZIndex = btn.ZIndex, Parent = face })
	UIKit.corner(shine, 999)
	local row = make("Frame", { Name = "Row", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = btn.ZIndex, Parent = face })
	make("UIListLayout", { FillDirection = opts.Vertical and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, opts.Gap or 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
	local text = opts.Text
	local textSize = opts.TextSize
	if opts.Icon and (not text or text == "") then
		text = UIKit.IconWords[opts.Icon] or string.upper(opts.Icon)
		textSize = opts.TextSize or math.max(10, math.floor((opts.IconSize or 18) * 0.7))
	end
	if text and text ~= "" then
		local label = make("TextLabel", {
			Name = "Label",
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.XY,
			Size = UDim2.fromOffset(0, 0),
			Font = UIKit.Font,
			Text = text,
			TextSize = textSize or 24,
			TextColor3 = style.text,
			LayoutOrder = 2,
			ZIndex = btn.ZIndex,
			Parent = row,
		})
		if style.stroke then
			UIKit.textStroke(label, style.stroke, opts.TextStroke or 2.5)
		end
	end
	local uiScale = make("UIScale", { Parent = btn })
	local function tweenTo(s: number)
		TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = s }):Play()
	end
	btn.MouseEnter:Connect(function()
		tweenTo(1.04)
	end)
	btn.MouseLeave:Connect(function()
		tweenTo(1)
	end)
	btn.MouseButton1Down:Connect(function()
		tweenTo(0.93)
	end)
	btn.MouseButton1Up:Connect(function()
		tweenTo(1)
	end)
	if opts.OnClick then
		btn.Activated:Connect(function()
			if not opts.Silent then
				UIKit.click()
			end
			opts.OnClick()
		end)
	end
	return btn
end

function UIKit.setButtonText(btn: Instance, text: string)
	local label = btn:FindFirstChild("Label", true) :: TextLabel?
	if label then
		label.Text = text
	end
end

function UIKit.setButtonStyle(btn: Instance, styleName: string)
	local style = UIKit.Styles[styleName]
	local face = btn:FindFirstChild("Face") :: Frame?
	local shadow = btn:FindFirstChild("Shadow") :: Frame?
	if face then
		local g = face:FindFirstChildOfClass("UIGradient")
		if g then
			g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, style.top), ColorSequenceKeypoint.new(0.55, style.mid), ColorSequenceKeypoint.new(1, style.bottom) })
		end
		local s = face:FindFirstChildOfClass("UIStroke")
		if s then
			s.Color = style.border or C.White
		end
	end
	if shadow then
		shadow.BackgroundColor3 = style.shadow
	end
	local row = face and face:FindFirstChild("Row")
	if row then
		for _, c in row:GetChildren() do
			if c:IsA("TextLabel") and string.sub(c.Name, 1, 5) == "Icon_" then
				c.TextColor3 = style.text
			end
		end
	end
	local label = btn:FindFirstChild("Label", true) :: TextLabel?
	if label then
		label.TextColor3 = style.text
		local ts = label:FindFirstChildOfClass("UIStroke")
		if ts then
			ts.Enabled = style.stroke ~= nil
			if style.stroke then
				ts.Color = style.stroke
			end
		end
	end
end

function UIKit.text(parent: Instance, opts: { [string]: any }): TextLabel
	local label = make("TextLabel", {
		Name = opts.Name or "Text",
		BackgroundTransparency = 1,
		Size = opts.Size or UDim2.fromOffset(200, 30),
		Position = opts.Position or UDim2.new(),
		AnchorPoint = opts.AnchorPoint or Vector2.zero,
		AutomaticSize = opts.AutomaticSize or Enum.AutomaticSize.None,
		Font = opts.Font or UIKit.Font,
		Text = opts.Text or "",
		TextSize = opts.TextSize or 22,
		TextColor3 = opts.Color or C.Text,
		TextXAlignment = opts.XAlign or Enum.TextXAlignment.Left,
		TextYAlignment = opts.YAlign or Enum.TextYAlignment.Center,
		TextWrapped = opts.Wrap or false,
		TextScaled = opts.Scaled or false,
		RichText = opts.Rich or false,
		ZIndex = opts.ZIndex or 2,
		LayoutOrder = opts.LayoutOrder or 0,
		Parent = parent,
	})
	if opts.Stroke then
		UIKit.textStroke(label, opts.Stroke, opts.StrokeThickness or 2.5)
	end
	return label
end

-- Icon: an uploaded image if one is registered for the glyph. There are no emoji
-- stand-ins any more: without an image the icon is an empty, hidden label (list
-- layouts skip it), and the words around it carry the meaning.
function UIKit.icon(parent: Instance, glyph: string, size: number?, color: Color3?): GuiObject
	local s = size or 24
	local img = UIKit.IconImages[glyph]
	if img then
		return make("ImageLabel", { Name = "Icon_" .. glyph, BackgroundTransparency = 1, Size = UDim2.fromOffset(s, s), Image = img, ImageColor3 = color or C.White, Parent = parent })
	end
	return make("TextLabel", {
		Name = "Icon_" .. glyph,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(s, s),
		Font = UIKit.Font,
		Text = "",
		TextScaled = true,
		TextColor3 = color or C.White,
		Visible = false,
		Parent = parent,
	})
end

-- Small pill chip (label in a white or tinted capsule)
function UIKit.chip(parent: Instance, opts: { [string]: any }): Frame
	local f = make("Frame", {
		Name = opts.Name or "Chip",
		Size = opts.Size or UDim2.fromOffset(160, 36),
		Position = opts.Position or UDim2.new(),
		AnchorPoint = opts.AnchorPoint or Vector2.zero,
		AutomaticSize = opts.AutomaticSize or Enum.AutomaticSize.None,
		BackgroundColor3 = opts.Color or C.Panel,
		ZIndex = opts.ZIndex or 2,
		Parent = parent,
	})
	UIKit.corner(f, 999)
	UIKit.stroke(f, opts.StrokeColor or C.PanelStroke, opts.StrokeThickness or 3)
	make("UIPadding", { PaddingLeft = UDim.new(0, opts.PadX or 12), PaddingRight = UDim.new(0, opts.PadX or 12), Parent = f })
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, HorizontalAlignment = opts.HAlign or Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = f })
	return f
end

function UIKit.tween(inst: Instance, props: { [string]: any }, t: number?, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local tw = TweenService:Create(inst, TweenInfo.new(t or 0.25, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

-- A pink slider. opts: Label, Value (0..1), Size, Position, OnChanged(v), Width (label width)
function UIKit.slider(parent: Instance, opts: { [string]: any }): (Frame, (number) -> ())
	local holder = make("Frame", {
		Name = opts.Name or "Slider",
		BackgroundTransparency = 1,
		Size = opts.Size or UDim2.fromOffset(280, 34),
		Position = opts.Position or UDim2.new(),
		LayoutOrder = opts.LayoutOrder or 0,
		Parent = parent,
	})
	local labelW = opts.Width or 96
	if opts.Label then
		UIKit.text(holder, { Text = opts.Label, TextSize = opts.TextSize or 18, Size = UDim2.new(0, labelW, 1, 0) })
	else
		labelW = 0
	end
	local track = make("TextButton", { Name = "Track", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(255, 220, 236), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, labelW + 8, 0.5, 0), Size = UDim2.new(1, -labelW - 18, 0, 12), Parent = holder })
	UIKit.corner(track, 999)
	local fill = make("Frame", { Name = "Fill", BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(0.5, 1), Parent = track })
	UIKit.corner(fill, 999)
	UIKit.gradient(fill, C.PinkLight, C.Pink, Color3.fromRGB(238, 60, 147))
	local knob = make("Frame", { Name = "Knob", BackgroundColor3 = C.White, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(24, 24), ZIndex = 3, Parent = track })
	UIKit.corner(knob, 999)
	UIKit.stroke(knob, C.Pink, 3)
	local value = math.clamp(opts.Value or 0.5, 0, 1)
	local function set(v: number)
		value = math.clamp(v, 0, 1)
		fill.Size = UDim2.fromScale(value, 1)
		knob.Position = UDim2.fromScale(value, 0.5)
	end
	set(value)
	local dragging: InputObject? = nil
	local function fromInput(input: InputObject)
		local x = (input.Position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
		set(x)
		if opts.OnChanged then
			opts.OnChanged(value)
		end
	end
	track.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = input
			fromInput(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input == dragging then
			fromInput(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
	end)
	return holder, set
end

-- A pill on/off switch. Returns the button and a setter.
function UIKit.toggle(parent: Instance, opts: { [string]: any }): (TextButton, (boolean) -> ())
	local on = opts.Value == true
	local btn = make("TextButton", { Name = opts.Name or "Toggle", Text = "", AutoButtonColor = false, BackgroundColor3 = C.Pink, Size = opts.Size or UDim2.fromOffset(54, 30), Position = opts.Position or UDim2.new(), AnchorPoint = opts.AnchorPoint or Vector2.zero, LayoutOrder = opts.LayoutOrder or 0, ZIndex = opts.ZIndex or 2, Parent = parent })
	UIKit.corner(btn, 999)
	UIKit.stroke(btn, C.White, 2)
	local knob = make("Frame", { BackgroundColor3 = C.White, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0, 22, 0, 22), ZIndex = btn.ZIndex, Parent = btn })
	UIKit.corner(knob, 999)
	local function set(v: boolean)
		on = v
		btn.BackgroundColor3 = if on then C.Pink else Color3.fromRGB(226, 196, 216)
		knob.Position = if on then UDim2.new(1, -15, 0.5, 0) else UDim2.new(0, 15, 0.5, 0)
	end
	set(on)
	btn.Activated:Connect(function()
		UIKit.click()
		set(not on)
		if opts.OnChanged then
			opts.OnChanged(on)
		end
	end)
	return btn, set
end

-- Pop a frame in with a little bounce
function UIKit.popIn(frame: GuiObject)
	local s = frame:FindFirstChild("PopScale") :: UIScale?
	if not s then
		s = make("UIScale", { Name = "PopScale", Parent = frame })
	end
	(s :: UIScale).Scale = 0.6
	frame.Visible = true
	UIKit.tween(s :: UIScale, { Scale = 1 }, 0.32, Enum.EasingStyle.Back)
end

return UIKit
