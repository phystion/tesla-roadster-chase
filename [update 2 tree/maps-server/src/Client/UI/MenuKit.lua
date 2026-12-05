--!strict
-- MenuKit: main-menu components (2026-10-21 menu redesign, user: "make menu screen look much
-- better -> use astra / codex image gen to make the ui way better"). Codex-made frames
-- (assets/menu/*.png, uploaded to North & Co. Games) drawn as 9-slice ImageLabels; an empty id
-- falls back to a code-drawn frame of the same shape so the menu always works. Kept apart from
-- UIKit so the HUD's styles never change. Buttons keep UIKit's hover / click sounds.
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local C, F = UIKit.C, UIKit.F
local new, frame, label = UIKit.new, UIKit.frame, UIKit.label

local MenuKit = {}

-- Gamepad glyphs used by the menu / garage (console support): A confirms the focused button,
-- Y = MENU in the garage. Keyboard has no chip for them (Enter isn't bound).
UIKit.PAD.confirm = UIKit.PAD.confirm or Enum.KeyCode.ButtonA
UIKit.PAD.home = UIKit.PAD.home or Enum.KeyCode.ButtonY

-- Direction "Midnight Chrome" (the user's pick of three Codex mockups, assets/menu/mockups).
-- image: "rbxassetid://<id>" ("" = fallback); px: the uploaded image size (build/tools/pack_menu.py
-- output); slice: SliceCenter in image px (chamfers ~45 px, PLAY's red strip x 36-71 sits in the
-- left margin). SliceScale follows the frame's own height (its on-screen height / the UIScales above it, / px.Y), so
-- the corners keep the art's proportions at every size and UIScale (a UIScale scales the slice edges itself).
MenuKit.Art = {
	-- the logo itself is ProgressConfig.Branding.logo (NC_TRC_Menu_Logo_Police 88394598956948); only its aspect lives here
	logo = { px = Vector2.new(1024, 462) },
	primary = { image = "rbxassetid://87147648342482", px = Vector2.new(1024, 195), slice = Rect.new(84, 56, 940, 140) },
	secondary = { image = "rbxassetid://135292939159108", px = Vector2.new(1024, 185), slice = Rect.new(56, 50, 968, 136) },
}
-- Text hierarchy (user: "make the text colors not all the same"): ink on pearl, white labels,
-- muted silver for secondary words, police accents (then "make the text like reed and blue themed
-- like cops"): light-bar blue for secondary highlights / stats, red for the key number.
MenuKit.P = {
	ink = Color3.fromRGB(16, 19, 24), white = Color3.fromRGB(250, 251, 253), silver = Color3.fromRGB(176, 183, 194),
	red = Color3.fromRGB(255, 76, 86), redDeep = Color3.fromRGB(214, 34, 46),
	blue = Color3.fromRGB(96, 166, 255), blueDeep = Color3.fromRGB(46, 112, 255), cyan = Color3.fromRGB(95, 227, 255),
}
-- button type: heavy italic like the mockup (Michroma has no italic)
MenuKit.Font = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)

-- Menu-only icons in the shop icon set's style (chrome + cyan edge, outline 0.035 #101318);
-- "" = UIController's frame-drawn fallback. Other keys fall through to ShopIcons / ProgressConfig.Icons.
-- Uploaded 2026-10-21 to North & Co. Games (512 px): NC_RE_Icon_garage2 (house + roll-up door + car;
-- the first garage icon 117796199448830 "looks bad", unused) and NC_RE_Icon_bestchase (stopwatch with a
-- red/blue siren; replaced the trophy 95426007274944 the user couldn't read).
-- Upgrade icons (art agent, same chrome set, both user-checked): NC_TRC_Icon_Upgrade_Handling and
-- NC_TRC_Icon_Upgrade_Speed (garage upgrade cards + detail view; the quest rows keep ShopIcons' dial).
MenuKit.Icons = {
	garage = "rbxassetid://133155245819723", bestchase = "rbxassetid://124731647931625",
	handling = "rbxassetid://96145580186656", speed = "rbxassetid://133655182663419",
	invite = "rbxassetid://136334399732753", -- NC_TRC_Icon_Invite (art agent; lobby INVITE, drawn 1.15x like the gear)
}
-- Garage tab icons (same set and outline): "" = the drawn fallback / word only.
MenuKit.TabIcons = {
	wing = "rbxassetid://109741466404628", upgrades = "rbxassetid://90151392002149", rims = "rbxassetid://113670776569199",
	doors = "rbxassetid://139104632061963", cabin = "rbxassetid://107758045870451",
}

-- Paint bucket (user: "instead of it just being a color maybe use a paint bucket with different
-- colors of the paint"): two stacked 512 px layers from build/tools/split_paint_bucket.py, the can
-- (NC_TRC_Icon_PaintBucket_Body, with the icon-set outline) and the paint (greyscale, tinted per
-- paint with ImageColor3). Either id "" = the old flat colour swatch everywhere.
MenuKit.Bucket = { body = "rbxassetid://122253967811150", paint = "rbxassetid://121741065889829" } -- NC_TRC_Icon_PaintBucket_Body / _Paint
-- Galaxy paints (item.galaxy): the art agent's paint layer with the nebula baked in, drawn untinted
-- over the same can (user: "make the 2 last galaxy and other crate in a bucket"); "" = the normal
-- paint layer tinted with the item's dark base colour.
MenuKit.BucketGalaxy = {
	Violet = "rbxassetid://78866283966003", Rose = "rbxassetid://139508105585886", -- NC_TRC_Icon_PaintBucket_GalaxyViolet / _GalaxyRose (art agent)
	Aurora = "rbxassetid://126706855258223", -- NC_TRC_Icon_PaintBucket_Aurora (economy agent, 2026-10-23, user-checked): the ROADSTER AURORA paint
	AdminBlue = "rbxassetid://119100638954746", -- NC_TRC_Icon_PaintBucket_GalaxyAdminHex (11-07, the user's pick of three: a hex energy field; the shield badges' 108374893012702 before): the run's moving Admin Blue paint
	CareerGold = "rbxassetid://72402674409856", -- NC_TRC_Icon_PaintBucket_GalaxyCareerGold (11-06): Career Gold, the career's last prize, gold glitter
	-- Admin Gold (2026-11-13, the MONEY RUN's exclusive paint): NC_TRC_Icon_PaintBucket_GalaxyAdminGold (assets/icons/paintbucket/bucket_galaxy_admingold.png),
	-- NOT uploaded yet. Its id is Shared/EventCosmetics.Images.AdminGoldBucket, the one place for that event's image ids; while it is 0 this is "" = the
	-- plain paint layer in the row's gold.
	AdminGold = (function(): string
		local ok, id = pcall(function()
			return (require(UIKit.Shared:WaitForChild("EventCosmetics", 5) :: any) :: any).image("AdminGoldBucket")
		end)
		return if ok and type(id) == "string" then id else ""
	end)(),
}

local BRIGHT_REST = Color3.fromRGB(222, 224, 228) -- art at rest; hover lifts it to white
local FAST = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SPRING = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function play(o: Instance, info: TweenInfo, props: { [string]: any })
	TweenService:Create(o, info, props):Play()
end

-- Every UIScale above a GUI object, multiplied (its AbsoluteSize already holds them all).
local function scaleAbove(g: Instance): number
	local k = 1
	local p = g.Parent
	while p and not p:IsA("LayerCollector") do
		local s = p:FindFirstChildOfClass("UIScale")
		if s then
			k *= s.Scale
		end
		p = p.Parent
	end
	return if k > 1e-3 then k else 1
end

-- A 9-slice art frame (or its fallback) filling `parent`.
function MenuKit.art(parent: Instance, kind: string, props: { [string]: any }?): any
	local a = MenuKit.Art[kind]
	local img: any
	if a and a.image ~= "" and a.slice then
		img = new("ImageLabel", {
			Name = "Art", BackgroundTransparency = 1, Image = a.image, ScaleType = Enum.ScaleType.Slice,
			SliceCenter = a.slice, Size = UDim2.fromScale(1, 1), ImageColor3 = BRIGHT_REST, ZIndex = 1,
		})
		-- hidden until the first fit: with the default SliceScale 1 the corners drew huge for a
		-- frame on every build (part of the shop's "flickering when opened")
		img.Visible = false
		-- SliceScale in the frame's own units: AbsoluteSize is screen px with every UIScale above already in it, and a UIScale
		-- scales the 9-slice edges again, so h / px.Y drew the corners s times too big (s = the screen's UIScale, ~2 on a 1440p
		-- PC) whenever a fit ran after the scale was set: a hover's scale tween refits, and PLAY's red strip grew over its text
		-- (2026-11-07, user: "Device: PC, sometimes the play text is too big when highlighted")
		local function fit()
			local h = img.AbsoluteSize.Y
			if h > 1 then
				img.SliceScale = (h / scaleAbove(img)) / a.px.Y
				img.Visible = true
			end
		end
		img:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		task.defer(fit)
	else
		img = frame(nil, { Name = "Art", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, ZIndex = 1 })
		if kind == "primary" then
			img.BackgroundColor3 = C.silver
		elseif kind == "panel" then
			img.BackgroundColor3, img.BackgroundTransparency = C.charcoal, 0.25
		else
			img.BackgroundColor3, img.BackgroundTransparency = C.raised, 0.12
		end
		UIKit.corner(img, 6)
		UIKit.stroke(img, if kind == "primary" then C.white else C.hair, 1, if kind == "primary" then 0.4 else 0)
	end
	if props then
		for k, v in props do
			img[k] = v
		end
	end
	img.Parent = parent
	return img
end

local function setLit(art: any, lit: boolean)
	if art:IsA("ImageLabel") then
		play(art, FAST, { ImageColor3 = if lit then Color3.new(1, 1, 1) else BRIGHT_REST })
	else
		local st = art:FindFirstChild("Stroke")
		if st then
			play(st, FAST, { Transparency = if lit then 0 else 0.4 })
		end
	end
end

-- o = { name, kind = "primary" | "secondary", text, textSize, icon (image id), iconSize,
--       drawIcon = function(parent, size, color) -> GuiObject (frame-drawn fallback icon),
--       align = "left" | "center", inset, size, pos, onActivate, chevron, textColor }
function MenuKit.button(parent: Instance, o: { [string]: any }): any
	local kind = o.kind or "secondary"
	local primary = kind == "primary"
	local textColor = o.textColor or (if primary then MenuKit.P.ink else MenuKit.P.white)
	local chevronColor = o.chevronColor or (if primary then MenuKit.P.redDeep else MenuKit.P.blue)
	local btn: any = new("TextButton", {
		Name = o.name or "Button", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 1,
		Size = o.size or UDim2.fromOffset(200, 48), Position = o.pos or UDim2.new(), AnchorPoint = o.anchor or Vector2.zero,
		Selectable = true,
	})
	btn.SelectionImageObject = UIKit.blank
	local scale = new("UIScale", { Name = "Scale" }, btn)
	local art = MenuKit.art(btn, kind)
	-- gamepad / keyboard focus: a slim cyan marker left of the button (shape-agnostic)
	local mark = frame(btn, {
		Name = "Mark", BackgroundTransparency = 0, BackgroundColor3 = MenuKit.P.blue, AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(0, -6, 0.5, 0), Size = UDim2.new(0, 3, 0.62, 0), Visible = false, ZIndex = 3,
	})
	UIKit.corner(mark, 2)

	local h = (o.size and o.size.Y.Offset) or 48
	local content = frame(btn, { Name = "Content", Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local inset = o.inset or math.floor(h * 0.42)
	UIKit.pad(content, inset, inset)
	UIKit.list(content, "x", math.floor(h * 0.22), if o.align == "left" then Enum.HorizontalAlignment.Left else Enum.HorizontalAlignment.Center)
	local iconSize = o.iconSize or math.floor(h * 0.56)
	if type(o.icon) == "string" and o.icon ~= "" then
		new("ImageLabel", {
			Name = "Icon", BackgroundTransparency = 1, Image = o.icon, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(iconSize, iconSize), LayoutOrder = 1, ZIndex = 2,
		}, content)
	elseif o.drawIcon then
		local ic = o.drawIcon(content, iconSize, textColor)
		if ic then
			ic.LayoutOrder = 1
		end
	end
	if o.text then
		local l = label(content, o.text, o.textSize or 16, F.display, textColor, {
			Name = "Label", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 2,
		})
		l.FontFace = o.fontFace or MenuKit.Font
		l:SetAttribute("Fixed", true)
	end
	if o.chevron then
		local cs = math.floor(h * 0.3)
		local ch = UIKit.chevron(btn, "right", cs, if primary then 4 else 2, chevronColor, UDim2.new(1, -math.floor(h * 0.5), 0.5, 0))
		ch.ZIndex = 2
		for _, d in ch:GetDescendants() do
			if d:IsA("GuiObject") then
				d.ZIndex = 2
			end
		end
	end

	local hover, focused, down = false, false, false
	local function refresh()
		local lit = hover or focused
		setLit(art, lit)
		mark.Visible = focused
		play(scale, if down then FAST else SPRING, { Scale = if down then 0.96 elseif lit then 1.035 else 1 })
	end
	btn.MouseEnter:Connect(function()
		hover = true
		refresh()
		UIKit.sound("hover")
	end)
	btn.MouseLeave:Connect(function()
		hover, down = false, false
		refresh()
	end)
	btn.SelectionGained:Connect(function()
		focused = true
		refresh()
		UIKit.sound("hover", true)
	end)
	btn.SelectionLost:Connect(function()
		focused = false
		refresh()
	end)
	btn.MouseButton1Down:Connect(function()
		down = true
		refresh()
	end)
	btn.MouseButton1Up:Connect(function()
		down = false
		refresh()
	end)
	-- one Activated connection, the click first (UIKit.ownPress: a press that redraws the page can't silence it)
	UIKit.ownPress(btn, function()
		UIKit.sound("click", btn)
	end)
	if o.onActivate then
		UIKit.onPress(btn, function()
			o.onActivate()
		end)
	end
	btn.Parent = parent
	return btn
end

-- Full-screen menu shading in UIController's back layer (ScreenInsets None + IgnoreGuiInset):
-- a dark wash from the left edge behind the column and a low bottom fade, so white type reads
-- over the moving chase. Removed with the screen (UIController._clear disconnects screenConns).
function MenuKit.backdrop(ui: any)
	local root = frame(ui.back, { Name = "MenuBackdrop", Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	local left = frame(root, { Name = "Left", BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(6, 8, 12), Size = UDim2.fromScale(if ui.phone then 0.62 else 0.5, 1) })
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(0.55, 0.5), NumberSequenceKeypoint.new(1, 1),
		}),
	}, left)
	local bottom = frame(root, {
		Name = "Bottom", BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(6, 8, 12), AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.3),
	})
	new("UIGradient", {
		Rotation = -90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
	}, bottom)
	ui.scrim.Visible = false
	table.insert(ui.screenConns, {
		Disconnect = function()
			root:Destroy()
		end,
	})
	return root
end

-- Entrance: each item slides in from the left and fades up, staggered. Remembers every
-- descendant's transparency and tweens back to it (no CanvasGroup: it blurs text).
function MenuKit.enter(items: { any }, step: number?, dx: number?)
	local gap = step or 0.06
	for i, item in items do
		local targets = {}
		local function grab(o: Instance)
			local t: { [string]: number } = {}
			if o:IsA("GuiObject") and o.BackgroundTransparency < 1 then
				t.BackgroundTransparency = o.BackgroundTransparency
			end
			if o:IsA("ImageLabel") or o:IsA("ImageButton") then
				t.ImageTransparency = o.ImageTransparency
			end
			if o:IsA("TextLabel") or o:IsA("TextButton") then
				if o.TextTransparency < 1 then
					t.TextTransparency = o.TextTransparency
				end
			end
			if o:IsA("UIStroke") then
				t.Transparency = o.Transparency
			end
			if next(t) then
				targets[o] = t
				for k in t do
					(o :: any)[k] = 1
				end
			end
		end
		grab(item)
		for _, d in item:GetDescendants() do
			grab(d)
		end
		local pos = item.Position
		item.Position = pos + UDim2.fromOffset(-(dx or 28), 0)
		local delay = (i - 1) * gap
		local info = TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, delay)
		play(item, info, { Position = pos })
		local fade = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, delay)
		for o, t in targets do
			play(o, fade, t)
		end
	end
end

-- A paint bucket in a colour (animated = a rainbow ramp over the paint). nil while the ids are
-- missing: the caller keeps its colour swatch.
function MenuKit.bucket(parent: Instance, size: number, color: Color3, animated: boolean?, galaxy: string?): Frame?
	local B = MenuKit.Bucket
	if B.body == "" or B.paint == "" then
		return nil
	end
	local f = Instance.new("Frame")
	f.Name = "Bucket"
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromOffset(size, size)
	for i, key in { "body", "paint" } do
		local img = Instance.new("ImageLabel")
		img.Name = if key == "body" then "Can" else "Paint"
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = B[key]
		img.ZIndex = i
		local galaxyImage = if key == "paint" and galaxy then MenuKit.BucketGalaxy[galaxy] else nil
		if galaxyImage and galaxyImage ~= "" then
			img.Image = galaxyImage -- the nebula is in the image: no tint
		elseif key == "paint" then
			img.ImageColor3 = if animated then Color3.new(1, 1, 1) else color
			if animated then
				local g = Instance.new("UIGradient")
				g.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 210, 60)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 255, 140)), ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 90, 255)),
				})
				g.Parent = img
			end
		end
		img:SetAttribute("Fixed", true)
		img.Parent = f
	end
	f.Parent = parent
	return f
end

return MenuKit
