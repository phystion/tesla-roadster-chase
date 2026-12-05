--!strict
-- MakeupScreen: the glam artist's tools while riding. The car's vanity mirror is
-- the middle of the screen: a lit frame around a ViewportFrame where
-- MakeupController shows (and you paint) the glam head. Left of it: the
-- categories (Style = accessories) and that category's products. Right of it:
-- the brush size, the palettes and their colours. On the mirror's frame: the
-- theme and timer on top, UNDO / REDO / BLEND / ERASE / BOTH / CLEAR below.
-- DONE sits in the bottom-right corner. Words, no emoji, and as few as possible:
-- locks are a drawn padlock, palettes are little colour pans, sizes are circles,
-- and the mirror's bulbs flash amber before a speed bump.

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local MakeupData = require(Shared.MakeupData)

local UIKit = require(script.Parent.UIKit)
local Store = require(script.Parent.Store)

local C = UIKit.Colors

local MakeupScreen = {}

local gui: ScreenGui
local root: Frame
local phone = false
local open = false
local els: { [string]: any } = {}
local Makeup: any = nil
local category = "Lips"
local palette = "Classic"
local custom = { h = 0.92, s = 0.6, v = 1 }

local CATEGORIES = { "Base", "Cheeks", "Eyes", "Lips", "Lashes", "Stickers", "Style" }
local CATEGORY_WORD = { Base = "BASE", Cheeks = "CHEEKS", Eyes = "EYES", Lips = "LIPS", Lashes = "LASHES", Stickers = "STICKERS", Style = "STYLE" }
local SIZE_MIN, SIZE_MAX = 0.02, 0.75 -- the size slider's range of MakeupData sizes

local function fmtTime(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", sec // 60, sec % 60)
end

local function block(frame: GuiObject)
	frame.Active = true -- keeps clicks on panels from reaching the mirror
end

-- Layout numbers for the two design sizes (PC 1280x720, phone 844x390).
local function L()
	if phone then
		return {
			mirrorW = 316, mirrorH = 378, mirrorX = -16, mirrorY = 6, inset = 14, frameR = 30, glassR = 18,
			catX = 8, catY = 8, catW = 66, catH = 40, catGap = 5, catText = 11,
			prodX = 80, prodW = 112, prodH = 38, prodGap = 5, prodText = 12,
			sliderX = 22, sliderW = 36, sliderH = 210, sliderY = 52,
			colX = 46, colW = 200, swatch = 34, swatchGap = 6, palSize = 30, palY = 8,
			toolH = 26, toolText = 11, toolGap = 4,
			doneW = 104, doneH = 44, doneText = 20,
			chipH = 26, chipText = 13, bulb = 12,
		}
	end
	return {
		mirrorW = 520, mirrorH = 610, mirrorX = 0, mirrorY = 62, inset = 22, frameR = 44, glassR = 26,
		catX = 24, catY = 84, catW = 130, catH = 52, catGap = 10, catText = 17,
		prodX = 166, prodW = 190, prodH = 52, prodGap = 9, prodText = 17,
		sliderX = 34, sliderW = 44, sliderH = 340, sliderY = 96,
		colX = 88, colW = 260, swatch = 44, swatchGap = 10, palSize = 40, palY = 84,
		toolH = 36, toolText = 14, toolGap = 6,
		doneW = 164, doneH = 64, doneText = 26,
		chipH = 44, chipText = 20, bulb = 18,
	}
end

-- A small drawn padlock (no emoji): a rounded body and a shackle.
local function padlock(parent: Instance, size: number, pos: UDim2, anchor: Vector2?, z: number?)
	local holder = UIKit.make("Frame", { Name = "Lock", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), Position = pos, AnchorPoint = anchor or Vector2.new(0.5, 0.5), ZIndex = z or 6, Parent = parent })
	local shackle = UIKit.make("Frame", { Name = "Shackle", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.56, 0.6), ZIndex = holder.ZIndex, Parent = holder })
	UIKit.corner(shackle, 999)
	UIKit.stroke(shackle, Color3.fromRGB(150, 110, 140), math.max(2, size * 0.13))
	local body = UIKit.make("Frame", { Name = "Body", BackgroundColor3 = Color3.fromRGB(150, 110, 140), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromScale(0.82, 0.58), ZIndex = holder.ZIndex + 1, Parent = holder })
	UIKit.corner(body, math.max(2, size * 0.14))
	return holder
end

---------------------------------------------------------------------------
-- building
---------------------------------------------------------------------------

-- The vanity mirror: a lit, Hollywood-style frame around the glass. The glass is a
-- ViewportFrame that MakeupController fills with the glam head and a camera, so
-- nothing in the car can ever get between you and the face.
local function buildMirror()
	local l = L()
	local w, h = l.mirrorW, l.mirrorH
	local holder = UIKit.make("Frame", {
		Name = "Mirror",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, l.mirrorX, 0, l.mirrorY),
		Size = UDim2.fromOffset(w, h),
		Parent = root,
	})
	local frame = UIKit.make("Frame", { Name = "Frame", BackgroundColor3 = C.White, Size = UDim2.fromScale(1, 1), Parent = holder })
	UIKit.corner(frame, l.frameR)
	UIKit.gradient(frame, Color3.fromRGB(255, 214, 236), Color3.fromRGB(255, 160, 205), Color3.fromRGB(232, 118, 188))
	UIKit.stroke(frame, C.White, 4)
	local inset = l.inset
	local glass = UIKit.make("Frame", { Name = "Glass", BackgroundColor3 = C.White, Position = UDim2.fromOffset(inset, inset), Size = UDim2.new(1, -inset * 2, 1, -inset * 2), ClipsDescendants = true, Parent = frame })
	UIKit.corner(glass, l.glassR)
	UIKit.gradient(glass, Color3.fromRGB(252, 246, 255), Color3.fromRGB(242, 232, 252), Color3.fromRGB(255, 232, 244))
	UIKit.stroke(glass, Color3.fromRGB(255, 244, 250), 3)
	local vpf = UIKit.make("ViewportFrame", {
		Name = "View",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Ambient = Color3.fromRGB(196, 178, 172), -- warm vanity light, so skin doesn't read grey
		LightColor = Color3.fromRGB(255, 242, 232),
		LightDirection = Vector3.new(0.3, -0.45, 1),
		Parent = glass,
	})
	UIKit.corner(vpf, l.glassR)
	-- bulbs along the top and both sides of the frame
	local bulbs = {}
	local size = l.bulb
	local function bulb(x: number, y: number)
		local glow = UIKit.make("Frame", { Name = "Glow", BackgroundColor3 = Color3.fromRGB(255, 240, 170), BackgroundTransparency = 0.6, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, 0, y, 0), Size = UDim2.fromOffset(size * 1.9, size * 1.9), ZIndex = 4, Parent = holder })
		UIKit.corner(glow, 999)
		local b = UIKit.make("Frame", { Name = "Bulb", BackgroundColor3 = Color3.fromRGB(255, 252, 236), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, 0, y, 0), Size = UDim2.fromOffset(size, size), ZIndex = 5, Parent = holder })
		UIKit.corner(b, 999)
		UIKit.stroke(b, Color3.fromRGB(255, 206, 110), 2)
		table.insert(bulbs, { glow = glow, bulb = b })
	end
	local edgeX = inset / 2 / w
	for _, y in (if phone then { 0.2, 0.4, 0.6, 0.8 } else { 0.2, 0.36, 0.52, 0.68, 0.84 }) do
		bulb(edgeX, y)
		bulb(1 - edgeX, y)
	end
	els.bulbs = bulbs
	els.mirror = holder
	Makeup:SetViewport(vpf)
	return holder
end

-- theme + timer: a chip on the mirror's top edge (phone) or above it (PC)
local function buildTop(mirror: Frame)
	local l = L()
	local parent: Instance = if phone then mirror else root
	local top = UIKit.make("Frame", {
		Name = "Top",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = if phone then UDim2.new(0.5, 0, 0, l.inset / 2) else UDim2.new(0.5, l.mirrorX, 0, l.mirrorY / 2 + 1),
		Size = UDim2.fromOffset(l.mirrorW - 40, l.chipH),
		ZIndex = 7,
		Parent = parent,
	})
	block(top)
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = top })
	local theme = UIKit.chip(top, { Name = "Theme", Size = UDim2.fromOffset(0, l.chipH), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 7, PadX = if phone then 8 else 14 })
	theme.LayoutOrder = 1
	els.themeDots = {}
	for i = 1, 3 do
		local d = UIKit.make("Frame", { Name = "Dot" .. i, BackgroundColor3 = C.Pink, Size = UDim2.fromOffset(l.chipH * 0.36, l.chipH * 0.36), LayoutOrder = i, ZIndex = 7, Parent = theme })
		UIKit.corner(d, 999)
		UIKit.stroke(d, C.White, 1.5)
		table.insert(els.themeDots, d)
	end
	els.themeText = UIKit.text(theme, { Text = "", TextSize = l.chipText, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, l.chipH - 8), LayoutOrder = 4, ZIndex = 7 })
	local timer = UIKit.chip(top, { Name = "Timer", Size = UDim2.fromOffset(0, l.chipH), AutomaticSize = Enum.AutomaticSize.X, Color = C.Pink, StrokeColor = C.White, ZIndex = 7, PadX = if phone then 8 else 14 })
	timer.LayoutOrder = 2
	els.timerText = UIKit.text(timer, { Text = "", TextSize = l.chipText + 2, Color = C.White, Stroke = C.PinkDark, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, l.chipH - 6), ZIndex = 7 })
	els.timer = timer
end

-- UNDO / REDO / BLEND / ERASE / BOTH / CLEAR on the mirror's bottom edge
local function buildTools(mirror: Frame)
	local l = L()
	local row = UIKit.make("Frame", {
		Name = "Tools",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, -l.inset / 2),
		Size = UDim2.fromOffset(l.mirrorW, l.toolH),
		ZIndex = 7,
		Parent = mirror,
	})
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, l.toolGap), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
	local function tool(order: number, name: string, text: string, width: number, style: string, fn: () -> ())
		local b = UIKit.button(row, { Name = name, Style = style, Text = text, TextSize = l.toolText, TextStroke = 1.5, Size = UDim2.fromOffset(width, l.toolH), Radius = 999, Depth = if phone then 3 else 4, BorderThickness = 2, ZIndex = 7, OnClick = fn })
		b.LayoutOrder = order
		return b
	end
	local s = if phone then 1 else 1.3
	els.undo = tool(1, "Undo", "UNDO", 46 * s, "cyan", function()
		Makeup:Undo()
	end)
	els.redo = tool(2, "Redo", "REDO", 46 * s, "cyan", function()
		Makeup:Redo()
	end)
	els.blend = tool(3, "Blend", "BLEND", 52 * s, "white", function()
		Makeup:SetItem(MakeupData.BLEND_ITEM)
	end)
	els.wipe = tool(4, "Erase", "ERASE", 52 * s, "white", function()
		Makeup:SetItem(MakeupData.WIPE_ITEM)
	end)
	els.symmetry = tool(5, "Both", "BOTH", 46 * s, "white", function()
		Makeup:SetMirror(not Makeup:GetSettings().mirror)
	end)
	els.clear = tool(6, "Clear", "CLEAR", 50 * s, "white", function()
		Makeup:Clear()
	end)
end

local function buildCategories()
	local l = L()
	local col = UIKit.make("Frame", { Name = "Categories", BackgroundTransparency = 1, Position = UDim2.fromOffset(l.catX, l.catY), Size = UDim2.fromOffset(l.catW, (#CATEGORIES) * (l.catH + l.catGap)), Parent = root })
	block(col)
	UIKit.make("UIListLayout", { Padding = UDim.new(0, l.catGap), SortOrder = Enum.SortOrder.LayoutOrder, Parent = col })
	els.cats = {}
	for i, id in CATEGORIES do
		local b = UIKit.button(col, {
			Name = id,
			Style = if category == id then "pink" else "white",
			Text = CATEGORY_WORD[id],
			TextSize = l.catText,
			TextStroke = 1.5,
			Size = UDim2.new(1, 0, 0, l.catH),
			Radius = if phone then 12 else 16,
			Depth = if phone then 3 else 5,
			OnClick = function()
				category = id
				if id == "Stickers" then
					Makeup:SetItem(16)
				elseif id ~= "Style" then
					for _, cat in MakeupData.Categories do
						if cat.id == id then
							Makeup:SetItem(cat.items[1])
						end
					end
				end
				MakeupScreen:Refresh(true)
			end,
		})
		b.LayoutOrder = i
		els.cats[id] = b
	end
end

local function buildProducts()
	local l = L()
	local list = UIKit.make("ScrollingFrame", {
		Name = "Products",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(l.prodX - 2, l.catY - 2),
		Size = UDim2.fromOffset(l.prodW + 8, l.mirrorH + l.mirrorY - l.catY - (if phone then 44 else 70)),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.PinkLight,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = root,
	})
	block(list)
	UIKit.make("UIListLayout", { Padding = UDim.new(0, l.prodGap), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	UIKit.make("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 8), Parent = list })
	els.products = list
end

-- one product row: selected pink, open white, locked mute with a padlock
local function productButton(list: Instance, order: number, name: string, text: string, state: string, fn: () -> ())
	local l = L()
	local b = UIKit.button(list, {
		Name = name,
		Style = state,
		Text = text,
		TextSize = l.prodText,
		TextStroke = 1.5,
		Size = UDim2.new(1, -2, 0, l.prodH),
		Radius = if phone then 12 else 16,
		Depth = if phone then 3 else 5,
		OnClick = fn,
	})
	b.LayoutOrder = order
	if state == "mute" then
		padlock(b:FindFirstChild("Face") :: Instance, if phone then 14 else 18, UDim2.new(1, if phone then -12 else -16, 0.5, 0), nil, b.ZIndex + 2)
	end
	return b
end

local function rebuildProducts()
	local list = els.products
	if not list then
		return
	end
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local settings = Makeup:GetSettings()
	if category == "Style" then
		for i, acc in MakeupData.Accessories do
			local openA = Makeup:IsAccessoryOpen(acc.id)
			local on = Makeup:HasAccessory(acc.id)
			productButton(list, i, acc.name, string.upper(acc.name), if on then "pink" elseif openA then "white" else "mute", function()
				if openA then
					Makeup:ToggleAccessory(acc.id)
					MakeupScreen:Refresh(true)
				end
			end)
		end
		return
	end
	if category == "Stickers" then
		for i, st in MakeupData.Stickers do
			local openS = Makeup:IsStickerOpen(st.id)
			local selected = settings.item == 16 and settings.param == st.id
			productButton(list, i, st.name, string.upper(st.name), if selected then "pink" elseif openS then "white" else "mute", function()
				if openS then
					Makeup:SetSticker(st.id)
				end
			end)
		end
		return
	end
	for _, cat in MakeupData.Categories do
		if cat.id == category then
			for i, itemId in cat.items do
				local item = MakeupData.Items[itemId]
				local openI = Makeup:IsItemOpen(itemId)
				local selected = settings.item == itemId
				productButton(list, i, item.name, string.upper(item.name), if selected then "pink" elseif openI then "white" else "mute", function()
					if openI then
						Makeup:SetItem(itemId)
					end
				end)
			end
		end
	end
end

-- The brush size: a vertical slider whose knob is a dot of the current colour that
-- grows with the brush; a small and a big circle mark the ends.
local function buildSizeSlider(right: Frame)
	local l = L()
	local holder = UIKit.make("Frame", { Name = "Size", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(l.sliderX, l.sliderY), Size = UDim2.fromOffset(l.sliderW, l.sliderH), Parent = right })
	block(holder)
	local function endCircle(y: number, d: number)
		local c = UIKit.make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, y, 0), Size = UDim2.fromOffset(d, d), Parent = holder })
		UIKit.corner(c, 999)
		UIKit.stroke(c, C.PinkDark, 2)
	end
	local pad = if phone then 18 else 24
	endCircle(0, if phone then 18 else 24) -- big brush at the top
	endCircle(1, if phone then 7 else 9) -- small brush at the bottom
	local track = UIKit.make("TextButton", { Name = "Track", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.fromRGB(255, 220, 236), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, pad), Size = UDim2.new(0, if phone then 10 else 12, 1, -pad * 2), Parent = holder })
	UIKit.corner(track, 999)
	UIKit.stroke(track, C.White, 2)
	local fill = UIKit.make("Frame", { Name = "Fill", BackgroundColor3 = C.Pink, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.5), Parent = track })
	UIKit.corner(fill, 999)
	local knob = UIKit.make("Frame", { Name = "Knob", BackgroundColor3 = C.Pink, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(24, 24), ZIndex = 3, Parent = track })
	UIKit.corner(knob, 999)
	UIKit.stroke(knob, C.White, 3)
	local value = 0.5
	local function set(v: number)
		value = math.clamp(v, 0, 1)
		fill.Size = UDim2.fromScale(1, value)
		knob.Position = UDim2.fromScale(0.5, 1 - value)
		local d = (if phone then 14 else 18) + value * (if phone then 16 else 22)
		knob.Size = UDim2.fromOffset(d, d)
	end
	set(value)
	local dragging: InputObject? = nil
	local function fromInput(input: InputObject)
		local y = (input.Position.Y - track.AbsolutePosition.Y) / math.max(1, track.AbsoluteSize.Y)
		set(1 - y)
		Makeup:SetSlider("size", SIZE_MIN + value * (SIZE_MAX - SIZE_MIN))
	end
	-- the whole column is the grab area, not just the thin track
	local grab = UIKit.make("TextButton", { Name = "Grab", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = holder })
	grab.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = input
			fromInput(input)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragging) then
			fromInput(input)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
	end)
	els.sizeKnob = knob
	els.setSize = function(size: number)
		if not dragging then
			set((size - SIZE_MIN) / (SIZE_MAX - SIZE_MIN))
		end
	end
end

-- a palette "pan": four little colours; dimmed with a padlock until it unlocks
local function buildPalettes(right: Frame)
	local l = L()
	local row = UIKit.make("Frame", { Name = "Palettes", BackgroundTransparency = 1, Position = UDim2.fromOffset(l.colX, l.palY), Size = UDim2.fromOffset(l.colW, l.palSize + 6), Parent = right })
	block(row)
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, math.floor((l.colW - #MakeupData.PaletteOrder * l.palSize) / (#MakeupData.PaletteOrder - 1))), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
	els.pals = {}
	for i, name in MakeupData.PaletteOrder do
		local p = MakeupData.Palettes[name]
		local pan = UIKit.make("TextButton", { Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = C.White, Size = UDim2.fromOffset(l.palSize, l.palSize), LayoutOrder = i, Parent = row })
		UIKit.corner(pan, 999)
		local stroke = UIKit.stroke(pan, C.PinkLight, 2)
		if name == "Custom" then
			local wheel = UIKit.make("Frame", { BackgroundColor3 = C.White, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.78, 0.78), Parent = pan })
			UIKit.corner(wheel, 999)
			UIKit.make("UIGradient", { Rotation = 0, Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 0.8, 1)), ColorSequenceKeypoint.new(0.2, Color3.fromHSV(0.15, 0.8, 1)),
				ColorSequenceKeypoint.new(0.4, Color3.fromHSV(0.35, 0.8, 1)), ColorSequenceKeypoint.new(0.6, Color3.fromHSV(0.55, 0.8, 1)),
				ColorSequenceKeypoint.new(0.8, Color3.fromHSV(0.75, 0.8, 1)), ColorSequenceKeypoint.new(1, Color3.fromHSV(0.92, 0.8, 1)),
			}), Parent = wheel })
		elseif p then
			local q = l.palSize * 0.3
			for k = 1, 4 do
				local col = p.colors[({ 1, 2, 4, 7 })[k]] or p.colors[k] or C.White
				local dx, dy = if k % 2 == 1 then -1 else 1, if k <= 2 then -1 else 1
				local d = UIKit.make("Frame", { BackgroundColor3 = col, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, dx * q * 0.62, 0.5, dy * q * 0.62), Size = UDim2.fromOffset(q, q), Parent = pan })
				UIKit.corner(d, 999)
			end
		end
		local lock = padlock(pan, l.palSize * 0.5, UDim2.fromScale(0.5, 0.5), nil, 6)
		pan.Activated:Connect(function()
			UIKit.click()
			palette = name
			MakeupScreen:Refresh(true)
		end)
		els.pals[name] = { pan = pan, stroke = stroke, lock = lock }
	end
end

local function rebuildColors()
	local grid = els.colors
	if not grid then
		return
	end
	for _, c in grid:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local l = L()
	if palette == "Custom" then
		-- three bars, no words: colour, how vivid, how light
		local function bar(order: number, getKeys: () -> ColorSequence, value: number, onChanged: (number) -> ())
			local holder = UIKit.make("Frame", { Name = "Bar" .. order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, if phone then 30 else 40), LayoutOrder = order, Parent = grid })
			local track = UIKit.make("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = C.White, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), Size = UDim2.new(1, -8, 0, if phone then 16 else 20), Parent = holder })
			UIKit.corner(track, 999)
			UIKit.stroke(track, C.White, 2)
			local g = UIKit.make("UIGradient", { Color = getKeys(), Parent = track })
			local knob = UIKit.make("Frame", { BackgroundColor3 = C.White, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(value, 0.5), Size = UDim2.fromOffset(if phone then 20 else 26, if phone then 20 else 26), ZIndex = 3, Parent = track })
			UIKit.corner(knob, 999)
			UIKit.stroke(knob, C.PinkDark, 2)
			local dragging: InputObject? = nil
			local function fromInput(input: InputObject)
				local v = math.clamp((input.Position.X - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
				knob.Position = UDim2.fromScale(v, 0.5)
				onChanged(v)
			end
			track.InputBegan:Connect(function(input)
				local t = input.UserInputType
				if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
					dragging = input
					fromInput(input)
				end
			end)
			UserInputService.InputChanged:Connect(function(input)
				if dragging and holder.Parent and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragging) then
					fromInput(input)
				end
			end)
			UserInputService.InputEnded:Connect(function(input)
				if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
					dragging = nil
				end
			end)
			return g
		end
		local gS, gV
		local function apply()
			Makeup:SetColor(Color3.fromHSV(custom.h, custom.s, custom.v))
			if gS then
				gS.Color = ColorSequence.new(Color3.fromHSV(custom.h, 0, custom.v), Color3.fromHSV(custom.h, 1, custom.v))
			end
			if gV then
				gV.Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.fromHSV(custom.h, custom.s, 1))
			end
		end
		bar(1, function()
			local keys = {}
			for i = 0, 6 do
				table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 * 0.999, 0.85, 1)))
			end
			return ColorSequence.new(keys)
		end, custom.h, function(v)
			custom.h = v
			apply()
		end)
		gS = bar(2, function()
			return ColorSequence.new(Color3.fromHSV(custom.h, 0, custom.v), Color3.fromHSV(custom.h, 1, custom.v))
		end, custom.s, function(v)
			custom.s = v
			apply()
		end)
		gV = bar(3, function()
			return ColorSequence.new(Color3.new(0, 0, 0), Color3.fromHSV(custom.h, custom.s, 1))
		end, custom.v, function(v)
			custom.v = v
			apply()
		end)
		return
	end
	local p = MakeupData.Palettes[palette]
	if not p then
		return
	end
	local openP = Makeup:IsPaletteOpen(palette)
	local settings = Makeup:GetSettings()
	for i, col in p.colors do
		local sw = UIKit.make("TextButton", { Name = "Swatch" .. i, Text = "", AutoButtonColor = false, BackgroundColor3 = col, LayoutOrder = i, Parent = grid })
		UIKit.corner(sw, 999)
		UIKit.stroke(sw, if settings.color == col then C.Pink else C.White, if settings.color == col then 4 else 3)
		if openP then
			sw.Activated:Connect(function()
				UIKit.click()
				Makeup:SetColor(col)
			end)
		else
			sw.BackgroundTransparency = 0.55
		end
	end
	if not openP then
		padlock(grid.Parent :: Instance, l.swatch, UDim2.new(0, l.colX + l.colW / 2, 0, grid.Position.Y.Offset + l.swatch * 1.6), nil, 8).Name = "GridLock"
	end
end

local function buildRight()
	local l = L()
	-- the right column hangs off the mirror's right edge
	local right = UIKit.make("Frame", { Name = "Right", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0.5, l.mirrorX + l.mirrorW / 2 + 6, 0, 0), Size = UDim2.fromOffset(l.colX + l.colW + 8, l.mirrorH + l.mirrorY), Parent = root })
	els.right = right
	buildSizeSlider(right)
	buildPalettes(right)
	local gridY = l.palY + l.palSize + (if phone then 10 else 16)
	local grid = UIKit.make("Frame", {
		Name = "Colors",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(l.colX, gridY),
		Size = UDim2.fromOffset(l.colW, 4 * (l.swatch + l.swatchGap)),
		Parent = right,
	})
	block(grid)
	local layout = UIKit.make("UIGridLayout", { CellSize = UDim2.fromOffset(l.swatch, l.swatch), CellPadding = UDim2.fromOffset(l.swatchGap, l.swatchGap), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	els.colorLayout = layout
	els.colors = grid
end

local function buildDone()
	local l = L()
	els.done = UIKit.button(root, {
		Name = "Done",
		Style = "white",
		Text = "DONE",
		TextSize = l.doneText,
		Size = UDim2.fromOffset(l.doneW, l.doneH),
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, if phone then -10 else -24, 1, if phone then -8 else -22),
		Radius = if phone then 16 else 22,
		OnClick = function()
			Makeup:Done()
		end,
	})
end

-- the brush outline under the mouse (screen pixels, so it lives outside the scaled root)
local function buildRing()
	-- the ring lives on the ScreenGui itself, so a rebuild must remove the old one
	for _, old in gui:GetChildren() do
		if old.Name == "BrushRing" then
			old:Destroy()
		end
	end
	local ringFrame = UIKit.make("Frame", { Name = "BrushRing", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(20, 20), Visible = false, ZIndex = 20, Parent = gui })
	UIKit.corner(ringFrame, 999)
	local outer = UIKit.stroke(ringFrame, Color3.fromRGB(60, 30, 50), 3)
	outer.Transparency = 0.55
	local inner = UIKit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -4, 1, -4), Position = UDim2.fromOffset(2, 2), ZIndex = 20, Parent = ringFrame })
	UIKit.corner(inner, 999)
	UIKit.stroke(inner, C.White, 1.5)
	els.ring = ringFrame
end

local function build()
	for _, c in root:GetChildren() do
		if not c:IsA("UIScale") then
			c:Destroy()
		end
	end
	els = {}
	if not Makeup then
		return
	end
	local mirror = buildMirror()
	buildTop(mirror)
	buildTools(mirror)
	buildCategories()
	buildProducts()
	buildRight()
	buildDone()
	buildRing()
	MakeupScreen:Refresh(true)
end

---------------------------------------------------------------------------
-- refreshing
---------------------------------------------------------------------------

function MakeupScreen:Refresh(full: boolean?)
	if not Makeup or not els.cats then
		return
	end
	local settings = Makeup:GetSettings()
	-- the selected item's category stays lit (BLEND / ERASE keep the last one)
	local item = MakeupData.Items[settings.item]
	if item and item.cat ~= "Tools" and category ~= "Style" and CATEGORY_WORD[item.cat] then
		category = item.cat
	end
	for id, b in els.cats do
		UIKit.setButtonStyle(b, if category == id then "pink" else "white")
	end
	for name, pal in els.pals do
		local openP = Makeup:IsPaletteOpen(name)
		pal.stroke.Color = if palette == name then C.Pink else C.PinkLight
		pal.stroke.Thickness = if palette == name then 4 else 2
		pal.lock.Visible = not openP
		pal.pan.BackgroundColor3 = if openP then C.White else Color3.fromRGB(236, 222, 232)
		for _, d in pal.pan:GetChildren() do
			if d:IsA("Frame") and d.Name ~= "Lock" then
				d.BackgroundTransparency = if openP then 0 else 0.6
			end
		end
	end
	if full then
		local old = els.colors and els.colors.Parent and els.colors.Parent:FindFirstChild("GridLock")
		if old then
			old:Destroy()
		end
		rebuildProducts()
		rebuildColors()
	else
		-- products follow the selection without a rebuild
		for _, b in els.products:GetChildren() do
			if b:IsA("TextButton") then
				local sel = false
				if category == "Stickers" then
					for _, st in MakeupData.Stickers do
						if st.name == b.Name then
							sel = settings.item == 16 and settings.param == st.id
						end
					end
				elseif category ~= "Style" then
					sel = item ~= nil and item.name == b.Name
				end
				local locked = b:FindFirstChild("Lock", true) ~= nil
				if not locked and category ~= "Style" then
					UIKit.setButtonStyle(b, if sel then "pink" else "white")
				end
			end
		end
	end
	els.setSize(settings.size)
	els.sizeKnob.BackgroundColor3 = settings.color
	UIKit.setButtonStyle(els.symmetry, if settings.mirror then "pink" else "white")
	UIKit.setButtonStyle(els.undo, if Makeup:CanUndo() then "cyan" else "mute")
	UIKit.setButtonStyle(els.redo, if Makeup:CanRedo() then "cyan" else "mute")
	UIKit.setButtonStyle(els.clear, if Makeup:StrokeCount() > 0 then "white" else "mute")
	UIKit.setButtonStyle(els.blend, if settings.item == MakeupData.BLEND_ITEM then "pink" else "white")
	UIKit.setButtonStyle(els.wipe, if settings.item == MakeupData.WIPE_ITEM then "pink" else "white")
	local saved = Makeup:IsSaved()
	UIKit.setButtonStyle(els.done, if saved then "gold" else "white")
	UIKit.setButtonText(els.done, if saved then "SAVED" else "DONE")
	-- swatch outlines follow the selected colour
	for _, sw in els.colors:GetChildren() do
		if sw:IsA("TextButton") then
			local st = sw:FindFirstChildOfClass("UIStroke")
			local sel = sw.BackgroundColor3 == settings.color
			if st then
				st.Color = if sel then C.Pink else C.White
				st.Thickness = if sel then 4 else 3
			end
		end
	end
end

local function tick()
	if not open or not els.timerText then
		return
	end
	local car: Model? = Store.get("car")
	if not car then
		return
	end
	local endsAt = car:GetAttribute("EndsAt")
	els.timer.Visible = typeof(endsAt) == "number"
	if typeof(endsAt) == "number" then
		els.timerText.Text = fmtTime(endsAt - workspace:GetServerTimeNow())
	end
	local theme = Config.themeById(car:GetAttribute("Theme"))
	els.themeText.Text = if theme then theme.name else "Free style"
	for i, d in els.themeDots do
		local c = theme and theme.colors[i]
		d.Visible = c ~= nil
		if c then
			d.BackgroundColor3 = c
		end
	end
	-- the bulbs twinkle; before a speed bump they all flash amber
	if els.bulbs then
		local t = os.clock()
		local bump = Store.get("bumpAhead") == true and (t % 0.5) < 0.3
		for i, b in els.bulbs do
			b.glow.BackgroundColor3 = if bump then Color3.fromRGB(255, 150, 30) else Color3.fromRGB(255, 240, 170)
			b.bulb.BackgroundColor3 = if bump then Color3.fromRGB(255, 196, 90) else Color3.fromRGB(255, 252, 236)
			b.glow.BackgroundTransparency = if bump then 0.25 else 0.55 + 0.25 * (0.5 + 0.5 * math.sin(t * 2.2 + i * 1.7))
		end
	end
	-- the brush outline follows the mouse over the head
	if els.ring then
		local visible, pos, radius = Makeup:GetBrushRing()
		els.ring.Visible = visible
		if visible then
			local origin = gui.AbsolutePosition
			local d = math.max(6, radius * 2)
			els.ring.Size = UDim2.fromOffset(d, d)
			els.ring.Position = UDim2.fromOffset(pos.X - origin.X, pos.Y - origin.Y)
		end
	end
end

function MakeupScreen:Open()
	if open then
		return
	end
	open = true
	gui.Enabled = true
	if not els.cats then
		build()
	else
		MakeupScreen:Refresh(true)
	end
end

function MakeupScreen:Close()
	open = false
	gui.Enabled = false
end

function MakeupScreen:Init()
	gui, _, root = UIKit.screen("MakeupScreen", 6, function(isPhone)
		phone = isPhone
		build()
	end)
	gui.Enabled = false
end

function MakeupScreen:Start()
	Makeup = require(script.Parent.Parent.Controllers.MakeupController)
	Makeup:On(function()
		if open then
			MakeupScreen:Refresh(false)
		end
	end)
	build()
	RunService.Heartbeat:Connect(tick)
	-- unlocks can arrive mid-ride (a stop reached) or from the shop
	Store.observe("arrival", function()
		if open then
			task.wait(0.3)
			MakeupScreen:Refresh(true)
		end
	end)
	Store.observe("profile", function()
		if open then
			MakeupScreen:Refresh(true)
		end
	end)
end

return MakeupScreen
