-- Roadster Escape interface (UI agent). Contract: docs/OVERHAUL_CONTRACT.md, section "UI.lua".
-- Every shape is drawn with Frame, UICorner, UIStroke and UIGradient. The only images are the
-- engine's own gamepad glyphs from UserInputService:GetImageForKeyCode. No uploads, no assets.
--
-- Layers
--   RoadsterEscapeUI      DisplayOrder 50, ScreenInsets CoreUISafeInsets: screens, HUD, toasts
--   RoadsterEscapeBack    DisplayOrder 45, full screen: side scrim, letterbox, hit vignette,
--                         subtitles and title cards (cinematic layer under the interface)
--   RoadsterEscapeFade    DisplayOrder 100, full screen: the black fade only
-- Both scaled layers share one UIScale, from an 844x390 phone baseline or a 1280x720 desktop one.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("RoadsterEscape"):WaitForChild("Config"))

local UI = {}
UI.__index = UI

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local C = {
	charcoal = rgb(20, 23, 27), panel = rgb(28, 32, 38), raised = rgb(38, 43, 50), hair = rgb(58, 64, 73),
	silver = rgb(230, 233, 237), muted = rgb(140, 147, 156), dim = rgb(84, 90, 99),
	red = rgb(224, 49, 59), cyan = rgb(95, 227, 255),
	black = Color3.new(0, 0, 0), white = Color3.new(1, 1, 1),
}
local F = {
	display = Enum.Font.Michroma, -- wordmark, headings, numbers, button labels
	label = Enum.Font.GothamBold, -- small uppercase captions and keycaps
	body = Enum.Font.BuilderSansBold, -- subtitles and notices
}
local MAXHP = Config.MaxHP or 3
local MPH = Config.MphPerStud or 1.25
local X, Y = Enum.AutomaticSize.X, Enum.AutomaticSize.XY
local CENTER = Enum.TextXAlignment.Center
local VBOTTOM = Enum.VerticalAlignment.Bottom

---------------------------------------------------------------------------------------------
-- Formatting
---------------------------------------------------------------------------------------------
local function num(v)
	v = tonumber(v)
	if v == nil or v ~= v then
		return 0
	end
	return v
end
local function commas(n)
	local s = tostring(math.floor(math.abs(num(n)) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end
local function cashText(n)
	return "$" .. commas(n)
end
-- Distances are studs; MphPerStud makes 1 stud/s read as 1.25 MPH, so miles = studs*MPH/3600.
local function distNumber(studs)
	local m = math.max(0, num(studs)) * MPH / 3600
	return m >= 100 and string.format("%.1f", m) or string.format("%.2f", m)
end
local function timeText(sec)
	sec = math.max(0, math.floor(num(sec)))
	return string.format("%d:%02d", sec // 60, sec % 60)
end
local function mph(studsPerSecond)
	return math.floor(math.max(0, num(studsPerSecond)) * MPH + 0.5)
end

---------------------------------------------------------------------------------------------
-- Profile helpers
---------------------------------------------------------------------------------------------
local function colorOf(c)
	if typeof(c) == "Color3" then
		return c
	end
	if type(c) == "table" then
		return rgb(c[1] or 180, c[2] or 180, c[3] or 180)
	end
	return C.silver
end
local function levelsOf(profile)
	return type(profile.levels) == "table" and profile.levels or {}
end
local function isOwned(profile, category, item)
	if num(item.cost) <= 0 then
		return true
	end
	local owned = type(profile.owned) == "table" and profile.owned[category]
	return type(owned) == "table" and owned[item.id] == true
end
local function equippedId(profile, category)
	local e = type(profile.equipped) == "table" and profile.equipped[category]
	if e then
		return e
	end
	local catalog = Config.Cosmetics[category]
	return catalog and catalog[1] and catalog[1].id
end

---------------------------------------------------------------------------------------------
-- Instance helpers
---------------------------------------------------------------------------------------------
local function new(class, props, parent)
	local o = Instance.new(class)
	if props then
		for k, v in pairs(props) do
			o[k] = v
		end
	end
	if parent then
		o.Parent = parent
	end
	return o
end
local function frame(parent, props)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	if props then
		for k, v in pairs(props) do
			f[k] = v
		end
	end
	f.Parent = parent
	return f
end
local function corner(o, r)
	return new("UICorner", {CornerRadius = r == "full" and UDim.new(1, 0) or UDim.new(0, r or 8)}, o)
end
local function stroke(o, color, thickness, transparency)
	return new("UIStroke", {
		Name = "Stroke", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = color or C.hair,
		Thickness = thickness or 1, Transparency = transparency or 0,
	}, o)
end
local function label(parent, str, size, font, color, props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.Text = str or ""
	t.TextSize = size or 14
	t.Font = font or F.label
	t.TextColor3 = color or C.silver
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.Size = UDim2.fromScale(1, 1)
	if props then
		for k, v in pairs(props) do
			t[k] = v
		end
	end
	t.Parent = parent
	return t
end
local function list(parent, dir, pad, halign, valign)
	return new("UIListLayout", {
		FillDirection = dir == "x" and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, pad or 0), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Center,
	}, parent)
end
local function pad(parent, l, r, t, b)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, l or 0), PaddingRight = UDim.new(0, r or l or 0),
		PaddingTop = UDim.new(0, t or 0), PaddingBottom = UDim.new(0, b or t or 0),
	}, parent)
end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function circle(parent, d, props)
	local f = frame(parent, {Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5)})
	corner(f, "full")
	if props then
		for k, v in pairs(props) do
			f[k] = v
		end
	end
	return f
end

-- Chevrons: two rounded bars at 45 degrees (no font glyphs needed). Bars carry an "Icon"
-- attribute so a button restyle can recolour them.
local CHEVRON = {
	left = {{0, -1, -45}, {0, 1, 45}}, right = {{0, -1, 45}, {0, 1, -45}},
	up = {{-1, 0, -45}, {1, 0, 45}}, down = {{-1, 0, 45}, {1, 0, -45}},
}
local function chevron(parent, dir, size, thick, color, pos)
	local h = frame(parent, {
		Name = "Chevron", Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5),
	})
	local len = size * 0.62
	local d = len * 0.5 * 0.7071
	for _, b in ipairs(CHEVRON[dir]) do
		local bar = frame(h, {
			BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(len, thick),
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, b[1] * d, 0.5, b[2] * d), Rotation = b[3],
		})
		corner(bar, "full")
		bar:SetAttribute("Icon", true)
	end
	return h
end
local function cross(parent, size, thick, color, pos)
	local h = frame(parent, {
		Name = "Cross", Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5),
	})
	for _, r in ipairs({45, -45}) do
		local bar = frame(h, {
			BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(size, thick),
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = r,
		})
		corner(bar, "full")
		bar:SetAttribute("Icon", true)
	end
	return h
end
-- Two stacked up-chevrons: the rocket mark.
local function rocketIcon(parent, size, color, pos)
	local h = frame(parent, {
		Name = "RocketIcon", Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5),
	})
	local thick = math.max(2, math.floor(size * 0.11))
	chevron(h, "up", size * 0.8, thick, color, UDim2.new(0.5, 0, 0.5, -size * 0.14))
	chevron(h, "up", size * 0.8, thick, color, UDim2.new(0.5, 0, 0.5, size * 0.2))
	return h
end
-- An open ring with a lead dot: the barrel-roll mark. Spins while a roll runs.
local function rollIcon(parent, size, color, pos)
	local r = frame(parent, {
		Name = "RollIcon", Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5),
	})
	corner(r, "full")
	local thick = math.max(2, math.floor(size * 0.11))
	local st = stroke(r, color, thick)
	new("UIGradient", {
		Rotation = 35,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.64, 0),
			NumberSequenceKeypoint.new(0.66, 1), NumberSequenceKeypoint.new(1, 1),
		}),
	}, st)
	local dot = frame(r, {
		BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(thick * 2, thick * 2),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0),
	})
	corner(dot, "full")
	dot:SetAttribute("Icon", true)
	return r, st
end
local function tint(holder, color)
	for _, d in ipairs(holder:GetDescendants()) do
		if d:IsA("Frame") and d:GetAttribute("Icon") then
			d.BackgroundColor3 = color
		elseif d:IsA("UIStroke") and d.Parent and d.Parent.Name == "RollIcon" then
			d.Color = color
		end
	end
end
local function spinner(parent, size, color, pos)
	local f = frame(parent, {
		Name = "Spinner", Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos, Visible = false,
	})
	corner(f, "full")
	local st = stroke(f, color, math.max(2, math.floor(size / 8)))
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(1, 1),
		}),
	}, st)
	return f
end
-- A gauge ring of small ticks, lit clockwise from 12 o'clock.
local function tickRing(parent, diameter, count, tw, th, pos)
	local holder = frame(parent, {
		Name = "Ring", Size = UDim2.fromOffset(diameter, diameter), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5),
	})
	local ticks = {}
	local r = diameter / 2 - th / 2
	for i = 1, count do
		local a = (i - 0.5) / count * math.pi * 2
		local t = frame(holder, {
			BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.fromOffset(tw, th),
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(a) * r, 0.5, -math.cos(a) * r),
			Rotation = math.deg(a),
		})
		corner(t, math.max(1, math.floor(tw / 2)))
		ticks[i] = t
	end
	return holder, ticks
end

-- Input glyphs ------------------------------------------------------------------------------
local PAD_FALLBACK = {
	[Enum.KeyCode.ButtonA] = "A", [Enum.KeyCode.ButtonB] = "B", [Enum.KeyCode.ButtonX] = "X",
	[Enum.KeyCode.ButtonL1] = "LB", [Enum.KeyCode.ButtonR1] = "RB", [Enum.KeyCode.Thumbstick1] = "LS",
}
local function keycap(parent, str, h, order)
	local w = #str <= 1 and h or (str == "SPACE" and h * 2.5 or h * (0.55 + 0.4 * #str))
	local k = frame(parent, {
		Name = "Key", BackgroundTransparency = 0, BackgroundColor3 = C.raised,
		Size = UDim2.fromOffset(math.floor(w), h), LayoutOrder = order or 0,
	})
	corner(k, math.max(3, math.floor(h * 0.2)))
	stroke(k, C.silver, 1, 0.45)
	local base = frame(k, {
		BackgroundTransparency = 0.25, BackgroundColor3 = C.charcoal,
		Size = UDim2.new(1, -4, 0, math.max(2, math.floor(h * 0.12))), AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -1),
	})
	corner(base, 2)
	label(k, str, math.floor(h * (#str > 2 and 0.36 or 0.5)), F.label, C.silver, {
		TextXAlignment = CENTER, Size = UDim2.new(1, 0, 1, -2),
	})
	return k
end
local function padImage(parent, keyCode, h, order)
	local ok, img = pcall(function()
		return UserInputService:GetImageForKeyCode(keyCode)
	end)
	if ok and type(img) == "string" and img ~= "" then
		return new("ImageLabel", {
			Name = "Pad", BackgroundTransparency = 1, Image = img, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(h, h), LayoutOrder = order or 0,
		}, parent)
	end
	return keycap(parent, PAD_FALLBACK[keyCode] or keyCode.Name, h, order)
end
local function miniPad(parent, dir, h, order)
	local f = frame(parent, {
		Name = "MiniPad", BackgroundTransparency = 0.1, BackgroundColor3 = C.raised,
		Size = UDim2.fromOffset(h, h), LayoutOrder = order or 0,
	})
	corner(f, math.floor(h * 0.24))
	stroke(f, C.silver, 1, 0.35)
	chevron(f, dir, math.floor(h * 0.62), math.max(2, math.floor(h * 0.1)), C.silver)
	return f
end
local function miniCircle(parent, kind, h, order)
	local f = frame(parent, {
		Name = "MiniButton", BackgroundTransparency = 0.1, BackgroundColor3 = C.raised,
		Size = UDim2.fromOffset(h, h), LayoutOrder = order or 0,
	})
	corner(f, "full")
	stroke(f, kind == "launch" and C.cyan or C.silver, 1.5, 0.15)
	if kind == "launch" then
		rocketIcon(f, math.floor(h * 0.6), C.cyan)
	else
		rollIcon(f, math.floor(h * 0.5), C.silver)
	end
	return f
end

---------------------------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------------------------
local STYLE = {
	primary = {bg = C.silver, hover = C.white, bgT = 0, text = C.charcoal, stroke = C.silver, strokeT = 1},
	secondary = {bg = C.raised, hover = rgb(50, 56, 64), bgT = 0.06, text = C.silver, stroke = C.hair, strokeT = 0},
	ghost = {bg = C.panel, hover = C.raised, bgT = 0.25, text = C.silver, stroke = C.hair, strokeT = 0.15},
	disabled = {bg = C.panel, bgT = 0.35, text = C.muted, stroke = C.hair, strokeT = 0.4},
	owned = {bg = C.panel, bgT = 0.2, text = C.cyan, stroke = C.cyan, strokeT = 0.35},
	tab = {bg = C.panel, hover = C.raised, bgT = 1, text = C.muted, stroke = C.hair, strokeT = 1},
	tabOn = {bg = C.raised, bgT = 0.35, text = C.silver, stroke = C.hair, strokeT = 1},
	swatch = {keepBg = true, bgT = 0, text = C.silver, stroke = C.hair, strokeT = 0},
}
local INSTANT = {primary = true}

---------------------------------------------------------------------------------------------
-- Static content tables
---------------------------------------------------------------------------------------------
local TABS = {
	{id = "Performance", label = "PERFORMANCE", view = "Performance"},
	{id = "Paint", label = "PAINT", view = "Exterior", category = "Paint"},
	{id = "Rockets", label = "ROCKETS", view = "Rockets", category = "BoostColor"},
	{id = "Wing", label = "WING", view = "Aero", category = "Wing"},
	{id = "Interior", label = "INTERIOR", view = "Interior", category = "Interior"},
}
local UPGRADES = {
	{id = "Boost", label = "BOOST", stats = {{"FLIGHT", "flightDuration", "sec"}, {"RECHARGE", "recharge", "sec"}}},
	{id = "Speed", label = "SPEED", stats = {{"TOP", "topSpeed", "mph"}}},
	{id = "Handling", label = "HANDLING", stats = {{"RESPONSE", "steerResponse", "plain"}}},
}
local function statText(value, kind)
	if kind == "sec" then
		return string.format("%.1fs", value)
	elseif kind == "mph" then
		return tostring(mph(value)) .. " MPH"
	end
	return string.format("%.1f", value)
end
local TUTORIAL = {
	{action = "left", word = "LEFT", touchWord = "HOLD", pulse = "left"},
	{action = "right", word = "RIGHT", touchWord = "HOLD", pulse = "right"},
	{action = "launch", word = "LAUNCH", touchWord = "TAP", pulse = "launch"},
	{action = "roll", word = "ROLL", touchWord = "TAP", pulse = "roll"},
	{word = "READY"},
}

local function classify(t)
	if t == nil then
		return nil
	end
	local n = t.Name
	if n:find("Gamepad") then
		return "Gamepad"
	elseif t == Enum.UserInputType.Touch then
		return "Touch"
	elseif t == Enum.UserInputType.Keyboard or n:find("Mouse") then
		return "Keyboard"
	end
	return nil
end
local function playerGuiOf(player)
	if typeof(player) == "Instance" then
		return player:WaitForChild("PlayerGui")
	end
	return player.PlayerGui -- stub players in Studio previews
end

---------------------------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------------------------
function UI.new(player, callbacks)
	local self = setmetatable({}, UI)
	self.player = player or Players.LocalPlayer
	self.callbacks = callbacks or {}
	self.profile = Config.newProfile and Config.newProfile() or {cash = 0, best = 0, levels = {}, owned = {}, equipped = {}}
	self.mode = "None"
	self.status = "ready"
	self.connections, self.screenConns = {}, {}
	self.anims, self.screenAnims = {}, {}
	self.inputHooks = {}
	self.cache = {}
	self.held = {}
	self.lastAxis = 0
	self.glyphSlots = {}
	self.startButtons = {}
	self.gTab = "Performance"
	self.gSel = {}
	self.phone, self.scale, self.minT = false, 1, 0
	self.textAt = 0
	self.input = classify(UserInputService:GetLastInputType())
		or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and "Touch")
		or (UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled and "Gamepad")
		or "Keyboard"

	local playerGui = playerGuiOf(self.player)
	self.blank = new("Frame", {BackgroundTransparency = 1, BorderSizePixel = 0})

	-- Cinematic and backdrop layer: full screen, below the interface.
	self.backGui = new("ScreenGui", {Name = "RoadsterEscapeBack", ResetOnSpawn = false, DisplayOrder = 45, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
	self.backGui.IgnoreGuiInset = true
	self.backGui.ScreenInsets = Enum.ScreenInsets.None
	self.back = frame(self.backGui, {Name = "Root", Size = UDim2.fromScale(1, 1)})
	self.backScale = new("UIScale", nil, self.back)
	self.backGui.Parent = playerGui

	-- Interface layer: safe-area inset, scaled.
	self.gui = new("ScreenGui", {Name = "RoadsterEscapeUI", ResetOnSpawn = false, DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
	self.gui.IgnoreGuiInset = false
	self.gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	self.root = frame(self.gui, {Name = "Root", Size = UDim2.fromScale(1, 1)})
	self.uiscale = new("UIScale", nil, self.root)
	self.screen = frame(self.root, {Name = "Screen", Size = UDim2.fromScale(1, 1), ZIndex = 1})
	self.overlay = frame(self.root, {Name = "Overlay", Size = UDim2.fromScale(1, 1), ZIndex = 20})
	self.gui.Parent = playerGui

	-- Fade layer: its own gui so the black covers the top bar and notch areas too.
	self.fadeGui = new("ScreenGui", {Name = "RoadsterEscapeFade", ResetOnSpawn = false, DisplayOrder = 100, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
	self.fadeGui.IgnoreGuiInset = true
	self.fadeGui.ScreenInsets = Enum.ScreenInsets.None
	self.fadeFrame = frame(self.fadeGui, {Name = "Black", BackgroundColor3 = C.black, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1)})
	self.fadeGui.Parent = playerGui

	self:_buildBackLayer()
	self:_buildOverlay()

	local function resize()
		self:_resize()
	end
	table.insert(self.connections, self.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
	table.insert(self.connections, self.backGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
	table.insert(self.connections, UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(resize))
	table.insert(self.connections, UserInputService.LastInputTypeChanged:Connect(function(t)
		local kind = classify(t)
		if kind then
			self:_setInput(kind)
		end
	end))
	table.insert(self.connections, UserInputService.WindowFocusReleased:Connect(function()
		self:_releaseSteer()
	end))
	table.insert(self.connections, UserInputService.TouchEnded:Connect(function(input)
		if self.held[input] then
			self.held[input] = nil
			self:_steerUpdate()
		end
	end))
	table.insert(self.connections, UserInputService.InputBegan:Connect(function(input, processed)
		self:_onKey(input, processed)
	end))
	table.insert(self.connections, RunService.RenderStepped:Connect(function(dt)
		self:_animate(dt)
	end))
	self:_resize()
	self.built = true
	return self
end

function UI:_call(name, ...)
	local cb = self.callbacks[name]
	if type(cb) == "function" then
		local ok, err = pcall(cb, ...)
		if not ok then
			warn("[RoadsterUI] callback " .. name .. " failed: " .. tostring(err))
		end
	end
end

-- Cached property writes: update() runs every frame, so only touch properties that change.
function UI:_put(obj, prop, value)
	local c = self.cache[obj]
	if not c then
		c = {}
		self.cache[obj] = c
	end
	if c[prop] ~= value then
		c[prop] = value
		obj[prop] = value
	end
end

function UI:_animate(dt)
	if self.destroyed then
		return
	end
	local t = os.clock()
	for k, fn in pairs(self.anims) do
		if fn(t, dt) == false then
			self.anims[k] = nil
		end
	end
	for k, fn in pairs(self.screenAnims) do
		if fn(t, dt) == false then
			self.screenAnims[k] = nil
		end
	end
end

function UI:_resize()
	if self.destroyed then
		return
	end
	local abs = self.gui.AbsoluteSize
	if abs.X < 10 or abs.Y < 10 then
		return
	end
	local phone = math.min(abs.X, abs.Y) < 520
	if self.debugPhone ~= nil then
		phone = self.debugPhone
	end
	local design = phone and Vector2.new(844, 390) or Vector2.new(1280, 720)
	local s = self.debugScale or math.clamp(math.min(abs.X / design.X, abs.Y / design.Y), 0.5, 2.5)
	local minT = self.debugMinT or ((UserInputService.TouchEnabled or self.debugTouch) and math.ceil(44 / s) or 0)
	self.uiscale.Scale = s
	self.root.Size = UDim2.fromOffset(abs.X / s, abs.Y / s)
	local babs = self.backGui.AbsoluteSize
	self.backScale.Scale = s
	if babs.X > 10 then
		self.back.Size = UDim2.fromOffset(babs.X / s, babs.Y / s)
	end
	local rebuild = self.built and (phone ~= self.phone or minT ~= self.minT)
	self.phone, self.scale, self.minT = phone, s, minT
	if rebuild then
		self:_buildPillCancel()
		self:_restyleBack()
		self:_refresh()
	end
end

function UI:_refresh()
	local mode = self.mode
	if mode == "Menu" then
		self.menuRefs = nil
		self:showMenu()
	elseif mode == "Garage" then
		self:_buildGarage(false)
	elseif mode == "HUD" then
		self:showHUD()
	elseif mode == "Result" then
		self:_buildResult(false)
	elseif mode == "Intro" then
		self:_buildIntro(false)
	end
end

-- Testing hook for Studio previews (Edit mode has no device or input switching).
function UI:_debug(opts)
	opts = opts or {}
	if opts.phone ~= nil then
		self.debugPhone = opts.phone
		self.phone = not opts.phone
		self:_resize()
	end
	if opts.scale ~= nil or opts.touch ~= nil or opts.minT ~= nil then
		self.debugScale = opts.scale or self.debugScale
		self.debugTouch = opts.touch
		self.debugMinT = opts.minT
		self.minT = -1 -- force a rebuild
		self:_resize()
	end
	if opts.input then
		self:_setInput(opts.input)
	end
end

---------------------------------------------------------------------------------------------
-- Input type and gamepad focus
---------------------------------------------------------------------------------------------
function UI:_setInput(kind)
	if kind == self.input then
		return
	end
	self.input = kind
	self:_refreshGlyphs()
	for _, hook in ipairs(self.inputHooks) do
		hook(kind)
	end
	if self.mode == "HUD" and self.hud then
		self:_buildControls()
		self.hud.tKey = nil
		if self.snapshot then
			self:update(self.snapshot, true)
		end
	end
	if kind == "Gamepad" then
		self:_focusDefault()
	end
end

function UI:_focusDefault()
	if self.input ~= "Gamepad" or self.mode == "HUD" then
		return
	end
	local b = self.defaultButton
	if b and b.Parent and b:IsDescendantOf(self.gui) and b.Visible and b.Selectable then
		pcall(function()
			GuiService.SelectedObject = b
		end)
	end
end

function UI:_selectedInGui()
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(self.gui) then
		return sel
	end
	return nil
end

function UI:_onKey(input, processed)
	local kc = input.KeyCode
	if kc == Enum.KeyCode.Unknown then
		return
	end
	if self.status == "starting" and kc == Enum.KeyCode.ButtonB then
		self:_call("cancelStart")
		return
	end
	if self.mode == "Intro" then
		local typing = UserInputService:GetFocusedTextBox() ~= nil
		if kc == Enum.KeyCode.ButtonB or (kc == Enum.KeyCode.Space and not typing) then
			self:_skip()
		end
	elseif self.mode == "Garage" then
		if kc == Enum.KeyCode.ButtonB then
			self:_call("menu")
		elseif kc == Enum.KeyCode.ButtonL1 or kc == Enum.KeyCode.ButtonR1 then
			local idx = 1
			for i, tab in ipairs(TABS) do
				if tab.id == self.gTab then
					idx = i
				end
			end
			idx = (idx - 1 + (kc == Enum.KeyCode.ButtonR1 and 1 or -1)) % #TABS + 1
			self:_selectTab(TABS[idx].id)
		end
	end
end

-- Glyph slots: frames that show the right key, button image or touch mark for an action and
-- are rebuilt whenever the last input type changes.
function UI:_glyphSlot(parent, action, h, props)
	local f = frame(parent, {Name = "Glyph_" .. action, Size = UDim2.fromOffset(0, h), AutomaticSize = X})
	if props then
		for k, v in pairs(props) do
			f[k] = v
		end
	end
	list(f, "x", math.max(3, math.floor(h * 0.15)))
	local slot = {frame = f, action = action, h = h}
	table.insert(self.glyphSlots, slot)
	self:_fillGlyph(slot)
	return f
end

local PAD_KEYS = {
	launch = Enum.KeyCode.ButtonA, roll = Enum.KeyCode.ButtonX, skip = Enum.KeyCode.ButtonB,
	cancel = Enum.KeyCode.ButtonB, back = Enum.KeyCode.ButtonB, steer = Enum.KeyCode.Thumbstick1,
}
local KEYS = {left = {"A"}, right = {"D"}, steer = {"A", "D"}, launch = {"SPACE"}, roll = {"Q"}, skip = {"SPACE"}}

function UI:_fillGlyph(slot)
	local f, h, action = slot.frame, slot.h, slot.action
	for _, c in ipairs(f:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local shown = true
	if self.input == "Keyboard" then
		local keys = KEYS[action]
		if keys then
			for i, k in ipairs(keys) do
				keycap(f, k, h, i)
			end
		else
			shown = false
		end
	elseif self.input == "Gamepad" then
		if action == "left" or action == "right" then
			padImage(f, Enum.KeyCode.Thumbstick1, h, 1)
			local c = chevron(f, action, math.floor(h * 0.7), math.max(2, math.floor(h * 0.1)), C.silver)
			c.LayoutOrder = 2
		elseif PAD_KEYS[action] then
			padImage(f, PAD_KEYS[action], h, 1)
		else
			shown = false
		end
	else
		if action == "left" or action == "right" then
			miniPad(f, action, h, 1)
		elseif action == "launch" or action == "roll" then
			miniCircle(f, action, h, 1)
		else
			shown = false
		end
	end
	f.Visible = shown
end

function UI:_refreshGlyphs()
	local keep = {}
	for _, slot in ipairs(self.glyphSlots) do
		if slot.frame.Parent then
			self:_fillGlyph(slot)
			table.insert(keep, slot)
		end
	end
	self.glyphSlots = keep
end

---------------------------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------------------------
-- o = {name, text, style, size, pos, anchor, font, textSize, align, inset, radius, onActivate, selectable}
function UI:_button(parent, o)
	local btn = new("TextButton", {
		Name = o.name or "Button", Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		Size = o.size or UDim2.fromOffset(160, 44), Position = o.pos or UDim2.new(),
		AnchorPoint = o.anchor or Vector2.new(0, 0), Selectable = o.selectable ~= false,
	})
	btn.SelectionImageObject = self.blank
	local radius = o.radius or 8
	corner(btn, radius)
	stroke(btn)
	local accent = frame(btn, {
		Name = "Accent", BackgroundTransparency = 0, BackgroundColor3 = C.red, Visible = false,
		Size = UDim2.new(0, 4, 1, -20), Position = UDim2.new(0, 10, 0, 10),
	})
	corner(accent, 2)
	local lbl
	if o.text then
		local inset = o.inset or 0
		lbl = label(btn, o.text, o.textSize or 15, o.font or F.display, C.silver, {
			Name = "Label", TextXAlignment = o.align or CENTER,
			Position = UDim2.fromOffset(inset, 0), Size = UDim2.new(1, -inset * (o.align and 1 or 2), 1, 0),
		})
	end
	local focus = frame(btn, {
		Name = "Focus", Size = UDim2.new(1, 8, 1, 8), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), Visible = false,
	})
	corner(focus, radius + 4)
	stroke(focus, C.cyan, 2)
	local sc = new("UIScale", {Name = "PressScale"}, btn)
	btn.SelectionGained:Connect(function()
		focus.Visible = true
	end)
	btn.SelectionLost:Connect(function()
		focus.Visible = false
	end)
	btn.MouseEnter:Connect(function()
		btn:SetAttribute("Hover", true)
		self:_style(btn)
	end)
	btn.MouseLeave:Connect(function()
		btn:SetAttribute("Hover", false)
		sc.Scale = 1
		self:_style(btn)
	end)
	btn.MouseButton1Down:Connect(function()
		sc.Scale = 0.97
	end)
	btn.MouseButton1Up:Connect(function()
		sc.Scale = 1
	end)
	if o.onActivate then
		btn.Activated:Connect(function()
			if btn:GetAttribute("Disabled") then
				return
			end
			o.onActivate()
		end)
	end
	btn:SetAttribute("Accent", o.accent == true)
	btn.Parent = parent
	self:_style(btn, o.style or "secondary")
	return btn, lbl
end

function UI:_style(btn, style)
	if style then
		btn:SetAttribute("Style", style)
	else
		style = btn:GetAttribute("Style") or "secondary"
	end
	local s = STYLE[style] or STYLE.secondary
	btn:SetAttribute("Disabled", style == "disabled")
	local hover = btn:GetAttribute("Hover") == true and style ~= "disabled"
	if not s.keepBg then
		btn.BackgroundColor3 = (hover and s.hover) or s.bg
	end
	btn.BackgroundTransparency = hover and math.min(s.bgT, 0.15) or s.bgT
	local st = btn:FindFirstChild("Stroke")
	if st then
		if btn:GetAttribute("Selected") then
			st.Color, st.Thickness, st.Transparency = C.silver, 3, 0
		else
			st.Color = hover and C.silver or s.stroke
			st.Thickness = 1
			st.Transparency = hover and math.min(s.strokeT, 0.35) or s.strokeT
		end
	end
	local accent = btn:FindFirstChild("Accent")
	if accent then
		accent.Visible = btn:GetAttribute("Accent") == true and style == "primary"
	end
	for _, d in ipairs(btn:GetDescendants()) do
		if d:IsA("TextLabel") and d:GetAttribute("Fixed") ~= true then
			d.TextColor3 = s.text
		elseif d:IsA("Frame") and d:GetAttribute("Icon") then
			d.BackgroundColor3 = s.text
		end
	end
end

local function linkV(items)
	for i, b in ipairs(items) do
		b.NextSelectionUp = items[i - 1]
		b.NextSelectionDown = items[i + 1]
	end
end
local function linkH(items)
	for i, b in ipairs(items) do
		b.NextSelectionLeft = items[i - 1]
		b.NextSelectionRight = items[i + 1]
	end
end

---------------------------------------------------------------------------------------------
-- Shared layers: scrim, letterbox, vignette, subtitles, title card, toast, status pill
---------------------------------------------------------------------------------------------
function UI:_buildBackLayer()
	local b = self.back
	-- Left-side scrim for menu, garage and results: the car stays visible on the right.
	self.scrim = frame(b, {Name = "Scrim", BackgroundTransparency = 0, BackgroundColor3 = C.charcoal, Size = UDim2.fromScale(0.62, 1), Visible = false})
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.45, 0.4), NumberSequenceKeypoint.new(1, 1),
		}),
	}, self.scrim)
	-- Letterbox bars (Intro).
	self.lbTop = frame(b, {Name = "LetterboxTop", BackgroundTransparency = 0, BackgroundColor3 = C.black, Size = UDim2.fromScale(1, 0), ZIndex = 2})
	self.lbBottom = frame(b, {Name = "LetterboxBottom", BackgroundTransparency = 0, BackgroundColor3 = C.black, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 2})
	-- Red edge vignette for hits.
	self.vignette = {}
	local edges = {
		{UDim2.fromScale(1, 0.24), UDim2.fromScale(0, 0), Vector2.new(0, 0), 90},
		{UDim2.fromScale(1, 0.24), UDim2.fromScale(0, 1), Vector2.new(0, 1), 270},
		{UDim2.fromScale(0.16, 1), UDim2.fromScale(0, 0), Vector2.new(0, 0), 0},
		{UDim2.fromScale(0.16, 1), UDim2.fromScale(1, 0), Vector2.new(1, 0), 180},
	}
	for _, e in ipairs(edges) do
		local f = frame(b, {Name = "Vignette", BackgroundTransparency = 1, BackgroundColor3 = C.red, Size = e[1], Position = e[2], AnchorPoint = e[3], ZIndex = 3})
		new("UIGradient", {
			Rotation = e[4],
			Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 1)}),
		}, f)
		table.insert(self.vignette, f)
	end
	-- Lower-third subtitle.
	local sub = frame(b, {
		Name = "Subtitle", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.07, -20, 0.89, -10), AutomaticSize = Y,
		Size = UDim2.fromOffset(0, 0), Visible = false, ZIndex = 4, BackgroundTransparency = 0, BackgroundColor3 = C.charcoal,
	})
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1),
		}),
	}, sub)
	corner(sub, 6)
	pad(sub, 20, 80, 10, 12)
	list(sub, "y", 4)
	local who = frame(sub, {Name = "Speaker", AutomaticSize = X, Size = UDim2.fromOffset(0, 16), LayoutOrder = 1})
	list(who, "x", 8)
	frame(who, {BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromOffset(3, 14), LayoutOrder = 1})
	self.subSpeaker = label(who, "", 12, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromOffset(0, 16), LayoutOrder = 2})
	self.subLine = label(sub, "", 22, F.body, C.silver, {
		AutomaticSize = X, Size = UDim2.fromOffset(0, 30), LayoutOrder = 2, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.55,
	})
	self.subRoot, self.subWho = sub, who
	-- Title card.
	local card = frame(b, {Name = "TitleCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), AutomaticSize = Y, Size = UDim2.fromOffset(0, 0), Visible = false, ZIndex = 4})
	list(card, "y", 10, Enum.HorizontalAlignment.Center)
	self.cardTitle = label(card, "", 56, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromOffset(0, 64), TextXAlignment = CENTER, LayoutOrder = 1, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.7})
	self.cardBar = frame(card, {BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromOffset(56, 3), LayoutOrder = 2})
	self.cardSub = label(card, "", 18, F.body, C.silver, {AutomaticSize = X, Size = UDim2.fromOffset(0, 24), TextXAlignment = CENTER, LayoutOrder = 3, TextStrokeColor3 = C.charcoal, TextStrokeTransparency = 0.6})
	self.cardRoot = card
	self:_restyleBack()
end

function UI:_restyleBack()
	local P = self.phone
	self.subSpeaker.TextSize = P and 10 or 12
	self.subLine.TextSize = P and 17 or 22
	self.subLine.Size = UDim2.fromOffset(0, P and 24 or 30)
	self.cardTitle.TextSize = P and 34 or 56
	self.cardTitle.Size = UDim2.fromOffset(0, P and 42 or 64)
	self.cardSub.TextSize = P and 14 or 18
	self.scrim.Size = UDim2.fromScale(P and 0.6 or 0.55, 1)
end

function UI:_scrim(on)
	self.scrim.Visible = on
end

function UI:_letterbox(on, instant)
	local size = UDim2.fromScale(1, on and 0.11 or 0)
	for _, bar in ipairs({self.lbTop, self.lbBottom}) do
		if instant then
			bar.Size = size
		else
			tween(bar, on and 0.7 or 0.45, {Size = size}, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
		end
	end
end

function UI:_buildOverlay()
	local o = self.overlay
	-- Toast (notify).
	local toast = frame(o, {
		Name = "Toast", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12),
		AutomaticSize = X, Size = UDim2.fromOffset(0, 36), BackgroundTransparency = 0.06, BackgroundColor3 = C.raised, Visible = false, ZIndex = 5,
	})
	corner(toast, "full")
	stroke(toast, C.hair)
	pad(toast, 18, 18)
	self.toastLabel = label(toast, "", 15, F.body, C.silver, {AutomaticSize = X, Size = UDim2.fromScale(0, 1)})
	self.toast = toast
	-- Status pill (setStatus "starting").
	local pill = frame(o, {
		Name = "StatusPill", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12),
		AutomaticSize = X, Size = UDim2.fromOffset(0, 40), BackgroundTransparency = 0.08, BackgroundColor3 = C.panel, Visible = false, ZIndex = 4,
	})
	corner(pill, "full")
	stroke(pill, C.hair)
	pad(pill, 16, 5)
	list(pill, "x", 10)
	self.pillDot = frame(pill, {BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromOffset(8, 8), LayoutOrder = 1})
	corner(self.pillDot, "full")
	self.pillLabel = label(pill, "STARTING", 12, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2})
	self.pill = pill
	self:_buildPillCancel()
end

function UI:_buildPillCancel()
	if self.pillCancel then
		self.pillCancel:Destroy()
	end
	local h = math.max(30, self.minT)
	self.pill.Size = UDim2.fromOffset(0, h + 10)
	local cancel = self:_button(self.pill, {
		name = "Cancel", style = "ghost", size = UDim2.fromOffset(h, h), radius = h // 2,
		onActivate = function()
			self:_call("cancelStart")
		end,
	})
	cancel.LayoutOrder = 3
	cross(cancel, math.floor(h * 0.4), 2, C.silver)
	self.pillCancel = cancel
	if self.pillGlyph then
		self.pillGlyph:Destroy()
	end
	self.pillGlyph = self:_glyphSlot(self.pill, "cancel", 24, {LayoutOrder = 4})
end

function UI:_restackOverlay()
	local y = 12
	if self.pill.Visible then
		y += self.pill.Size.Y.Offset + 8
	end
	self.toast.Position = UDim2.new(0.5, 0, 0, y)
end

---------------------------------------------------------------------------------------------
-- Screen lifecycle
---------------------------------------------------------------------------------------------
function UI:_clear(mode)
	local prev = self.mode
	self:_releaseSteer()
	if prev == "Garage" and mode ~= "Garage" then
		self:_call("preview", nil)
	end
	if prev == "Intro" and mode ~= "Intro" then
		self:_letterbox(false)
		self:subtitle("")
	end
	local sel = self:_selectedInGui()
	if sel then
		pcall(function()
			GuiService.SelectedObject = nil
		end)
	end
	for _, c in ipairs(self.screenConns) do
		c:Disconnect()
	end
	self.screenConns = {}
	self.screenAnims = {}
	self.inputHooks = {}
	self.cache = {}
	self.defaultButton = nil
	self.hud, self.menuRefs, self.g, self.resultRefs, self.introRefs = nil, nil, nil, nil, nil
	self.startButtons = {}
	self.screen:ClearAllChildren()
	self.mode = mode
	self:_refreshGlyphs() -- prunes slots that were just destroyed
	self:_applyStatus()
end

function UI:getMode()
	return self.mode
end

function UI:setProfile(profile)
	if type(profile) ~= "table" then
		return
	end
	self.profile = profile
	if self.mode == "Menu" and self.menuRefs then
		self:_menuProfile()
	elseif self.mode == "Garage" and self.g then
		self:_garageProfile()
	end
end

---------------------------------------------------------------------------------------------
-- Status (loading / ready / starting / error)
---------------------------------------------------------------------------------------------
function UI:setStatus(kind, txt)
	kind = kind or "ready"
	self.status = kind
	if kind == "error" then
		self.errorText = txt and tostring(txt) or ""
		self.errorToken = (self.errorToken or 0) + 1
		local token = self.errorToken
		if self.mode ~= "Menu" and self.errorText ~= "" then
			self:notify(self.errorText)
		end
		task.delay(3, function()
			if not self.destroyed and self.errorToken == token and self.status == "error" then
				self.status = "ready"
				self:_applyStatus()
			end
		end)
	end
	self:_applyStatus()
end

function UI:_applyStatus()
	if self.destroyed then
		return
	end
	local loading = self.status == "loading"
	for _, e in ipairs(self.startButtons) do
		if e.btn.Parent then
			e.spin.Visible = loading
			e.chev.Visible = not loading
		end
	end
	if loading then
		self.anims.spinner = function(t)
			for _, e in ipairs(self.startButtons) do
				if e.spin.Parent then
					e.spin.Rotation = (t * 360) % 360
				end
			end
		end
	else
		self.anims.spinner = nil
	end
	local starting = self.status == "starting" and self.mode ~= "Intro"
	self.pill.Visible = starting
	if starting then
		self.anims.pill = function(t)
			self.pillDot.BackgroundTransparency = 0.5 - 0.5 * math.sin(t * 6)
		end
	else
		self.anims.pill = nil
	end
	if self.menuRefs then
		local err = self.status == "error" and self.errorText or ""
		self.menuRefs.err.Text = err
	end
	self:_restackOverlay()
end

function UI:_registerStart(btn, chev, spin)
	table.insert(self.startButtons, {btn = btn, chev = chev, spin = spin})
end

---------------------------------------------------------------------------------------------
-- Menu
---------------------------------------------------------------------------------------------
function UI:showMenu(profile)
	if type(profile) == "table" then
		self.profile = profile
	end
	if self.mode == "Menu" and self.menuRefs then
		self:_menuProfile()
		self:_applyStatus()
		self:_focusDefault()
		return
	end
	self:_clear("Menu")
	self:_scrim(true)
	local P = self.phone
	local W = P and 300 or 380
	local col = frame(self.screen, {Name = "Menu", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, P and 34 or 84, 0.5, 0)})
	local refs = {}
	local y = 0
	local wm = P and 32 or 54
	label(col, "ROADSTER", wm, F.display, C.silver, {Name = "Wordmark1", Size = UDim2.new(1, 40, 0, wm + 6), Position = UDim2.fromOffset(0, y)})
	y += wm + 4
	label(col, "ESCAPE", wm, F.display, C.silver, {Name = "Wordmark2", Size = UDim2.new(1, 40, 0, wm + 6), Position = UDim2.fromOffset(0, y)})
	y += wm + (P and 14 or 20)
	frame(col, {Name = "Rule", BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromOffset(P and 40 or 56, P and 3 or 4), Position = UDim2.fromOffset(0, y)})
	y += P and 16 or 24
	local cellW = P and 130 or 160
	local function stat(x, name)
		label(col, name, P and 10 or 11, F.label, C.muted, {Size = UDim2.fromOffset(cellW, 14), Position = UDim2.fromOffset(x, y)})
		return label(col, "", P and 17 or 22, F.display, C.silver, {Size = UDim2.fromOffset(cellW, P and 22 or 28), Position = UDim2.fromOffset(x, y + 16)})
	end
	refs.best = stat(0, "BEST")
	refs.cash = stat(cellW, "CASH")
	y += P and 50 or 64

	local ph = math.max(P and 56 or 70, self.minT)
	local play = self:_button(col, {
		name = "Play", text = "PLAY", style = "primary", accent = true, textSize = P and 21 or 27, align = Enum.TextXAlignment.Left,
		inset = P and 26 or 34, size = UDim2.new(1, 0, 0, ph), pos = UDim2.fromOffset(0, y),
		onActivate = function()
			self:_call("start", false)
		end,
	})
	local chevPos = UDim2.new(1, -(P and 28 or 36), 0.5, 0)
	local chev = chevron(play, "right", P and 22 or 26, P and 3 or 4, C.charcoal, chevPos)
	local spin = spinner(play, P and 20 or 24, C.charcoal, chevPos)
	self:_registerStart(play, chev, spin)
	y += ph + (P and 10 or 12)

	local gh = math.max(P and 44 or 52, self.minT)
	local garage = self:_button(col, {
		name = "Garage", text = "GARAGE", style = "secondary", textSize = P and 14 or 16, align = Enum.TextXAlignment.Left,
		inset = P and 26 or 34, size = UDim2.new(1, 0, 0, gh), pos = UDim2.fromOffset(0, y),
		onActivate = function()
			self:_call("garage")
		end,
	})
	chevron(garage, "right", P and 16 or 18, 2, C.silver, UDim2.new(1, -(P and 26 or 32), 0.5, 0))
	y += gh + (P and 10 or 12)

	local th = math.max(P and 40 or 44, self.minT)
	local half = (W - 10) / 2
	local training = self:_button(col, {
		name = "Training", text = "TRAINING", style = "ghost", textSize = P and 11 or 12,
		size = UDim2.fromOffset(half, th), pos = UDim2.fromOffset(0, y),
		onActivate = function()
			self:_call("start", true)
		end,
	})
	local intro = self:_button(col, {
		name = "Intro", text = "INTRO", style = "ghost", textSize = P and 11 or 12,
		size = UDim2.fromOffset(half, th), pos = UDim2.fromOffset(half + 10, y),
		onActivate = function()
			self:_call("replayIntro")
		end,
	})
	y += th + 10
	refs.err = label(col, "", P and 13 or 15, F.body, C.red, {Name = "Error", Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, y), TextTruncate = Enum.TextTruncate.AtEnd})
	y += 20
	col.Size = UDim2.fromOffset(W, y)

	linkV({play, garage, training})
	linkH({training, intro})
	intro.NextSelectionUp = garage
	garage.NextSelectionLeft, garage.NextSelectionRight = nil, nil
	play.NextSelectionLeft, play.NextSelectionRight = nil, nil
	self.menuRefs = refs
	self.defaultButton = play
	self:_menuProfile()
	self:_applyStatus()
	self:_focusDefault()
end

function UI:_menuProfile()
	local refs = self.menuRefs
	if not refs then
		return
	end
	refs.best.Text = distNumber(self.profile.best) .. " MI"
	refs.cash.Text = cashText(self.profile.cash)
end

---------------------------------------------------------------------------------------------
-- Garage
---------------------------------------------------------------------------------------------
function UI:showGarage(profile)
	if type(profile) == "table" then
		self.profile = profile
	end
	if self.mode == "Garage" and self.g then
		self:_garageProfile()
		return
	end
	self:_buildGarage(true)
end

function UI:_buildGarage(fresh)
	if fresh then
		self.gSel = {}
	end
	self:_clear("Garage")
	self:_scrim(true)
	local P = self.phone
	local g = {tabs = {}}
	self.g = g
	local W = P and 410 or 480
	local top = P and 8 or 40
	local pd = P and 10 or 18
	local panel = frame(self.screen, {
		Name = "Garage", Position = UDim2.fromOffset(P and 14 or 40, top), Size = UDim2.new(0, W, 1, -top * 2),
		BackgroundTransparency = 0.1, BackgroundColor3 = C.panel,
	})
	corner(panel, 14)
	stroke(panel, C.hair, 1, 0.2)
	g.panel = panel

	-- Header: BACK, title, cash.
	local hh = math.max(P and 36 or 42, self.minT)
	local bw = P and 86 or 100
	local back = self:_button(panel, {
		name = "Back", text = "BACK", style = "ghost", textSize = P and 11 or 12, align = Enum.TextXAlignment.Left,
		inset = P and 30 or 34, size = UDim2.fromOffset(bw, hh), pos = UDim2.fromOffset(pd, pd),
		onActivate = function()
			self:_call("menu")
		end,
	})
	chevron(back, "left", P and 14 or 16, 2, C.silver, UDim2.new(0, P and 17 or 19, 0.5, 0))
	label(panel, "GARAGE", P and 16 or 21, F.display, C.silver, {Size = UDim2.fromOffset(200, hh), Position = UDim2.fromOffset(pd + bw + 14, pd)})
	g.cash = label(panel, "", P and 16 or 20, F.display, C.silver, {
		AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(150, hh), Position = UDim2.new(1, -pd, 0, pd),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	g.back = back

	-- Tabs.
	local tabY = pd + hh + (P and 6 or 14)
	local tabH = math.max(P and 34 or 40, self.minT)
	-- Tab widths follow label length so five tabs fit the phone panel (PERFORMANCE is long).
	local weights, total = {}, 0
	for i, tab in ipairs(TABS) do
		weights[i] = #tab.label + 3
		total += weights[i]
	end
	local tabX = pd
	for i, tab in ipairs(TABS) do
		local tabW = (W - pd * 2) * weights[i] / total
		local x = tabX
		tabX += tabW
		local b = self:_button(panel, {
			name = "Tab_" .. tab.id, text = tab.label, style = "tab", font = F.label, textSize = P and 11 or 12,
			size = UDim2.fromOffset(tabW - 4, tabH), pos = UDim2.fromOffset(x + 2, tabY), radius = 6,
			onActivate = function()
				self:_selectTab(tab.id)
			end,
		})
		local underline = frame(b, {
			Name = "Underline", BackgroundTransparency = 0, BackgroundColor3 = C.red, AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, -16, 0, 2), Visible = false,
		})
		underline:SetAttribute("Fixed", true)
		g.tabs[tab.id] = b
	end
	frame(panel, {Name = "Hairline", BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.new(1, -pd * 2, 0, 1), Position = UDim2.fromOffset(pd, tabY + tabH + 2)})

	-- Body.
	local bodyY = tabY + tabH + (P and 6 or 16)
	g.body = new("ScrollingFrame", {
		Name = "Body", BackgroundTransparency = 1, BorderSizePixel = 0, Selectable = false,
		Position = UDim2.fromOffset(pd - 6, bodyY), Size = UDim2.new(1, -(pd - 6) * 2, 1, -(bodyY + pd - 4)),
		CanvasSize = UDim2.new(), ScrollBarThickness = 3, ScrollBarImageColor3 = C.hair,
		ScrollingDirection = Enum.ScrollingDirection.Y, VerticalScrollBarInset = Enum.ScrollBarInset.Always,
	}, panel)
	g.bodyW = W - (pd - 6) * 2 - 3 - 12 -- minus scrollbar and the 6 px focus margin each side
	g.W, g.top, g.bodyY, g.pd = W, top, bodyY, pd

	back.NextSelectionUp = nil
	linkH({back})
	self:_garageProfileCash()
	self:_selectTab(self.gTab, true, fresh)
end

function UI:_garageProfileCash()
	if self.g then
		self.g.cash.Text = cashText(self.profile.cash)
	end
end

-- A new profile (purchase, equip, save) arrived: refresh in place, keeping tab and swatch.
function UI:_garageProfile()
	self:_garageProfileCash()
	self:_renderGarageBody(true)
end

function UI:_selectTab(id, force, announce)
	local g = self.g
	if not g then
		return
	end
	local changed = id ~= self.gTab
	if not changed and not force then
		return
	end
	local tab
	for _, t in ipairs(TABS) do
		if t.id == id then
			tab = t
		end
	end
	if not tab then
		tab = TABS[1]
		id = tab.id
	end
	if changed then
		self:_call("preview", nil)
		local cat = tab.category
		if cat then
			self.gSel[cat] = nil -- each visit starts on the equipped finish
		end
	end
	self.gTab = id
	if changed or announce then
		self:_call("garageView", tab.view)
	end
	for tid, b in pairs(g.tabs) do
		local on = tid == id
		self:_style(b, on and "tabOn" or "tab")
		b.Underline.Visible = on
	end
	self:_renderGarageBody(not changed)
end

function UI:_renderGarageBody(keepSelection)
	local g = self.g
	if not g then
		return
	end
	local selName
	local sel = self:_selectedInGui()
	if keepSelection and sel and sel:IsDescendantOf(g.panel) then
		selName = sel.Name
	end
	for _, c in ipairs(g.body:GetChildren()) do
		c:Destroy()
	end
	g.items, g.swatches, g.action, g.grid, g.actionBar = {}, {}, nil, nil, nil
	local currentTab = g.tabs[self.gTab]
	local first
	if self.gTab == "Performance" then
		first = self:_renderPerformance()
	else
		first = self:_renderFinishes()
	end
	-- Panel hugs its content (up to the full height; the body scrolls beyond that).
	local maxH = self.root.Size.Y.Offset - g.top * 2
	local want = g.bodyY + g.body.CanvasSize.Y.Offset + g.pd
	if maxH > 100 then
		g.panel.Size = UDim2.fromOffset(g.W, math.min(maxH, want))
	end
	-- Navigation: BACK <-> tabs <-> body.
	local tabList = {}
	for _, t in ipairs(TABS) do
		table.insert(tabList, g.tabs[t.id])
	end
	linkH(tabList)
	for _, b in ipairs(tabList) do
		b.NextSelectionUp = g.back
		b.NextSelectionDown = first
	end
	g.back.NextSelectionDown = currentTab
	g.back.NextSelectionRight = nil
	self.defaultButton = first or currentTab
	-- Restore gamepad selection.
	if self.input == "Gamepad" then
		local target
		if selName then
			local found = g.panel:FindFirstChild(selName, true)
			if found and found:IsA("GuiButton") and found.Selectable and found.Visible then
				target = found
			elseif selName == "Action" or selName:find("^Swatch_") then
				target = g.selectedSwatch
			end
		end
		if not target and not (sel and sel.Parent and sel:IsDescendantOf(g.panel)) then
			target = self.defaultButton
		end
		if target then
			pcall(function()
				GuiService.SelectedObject = target
			end)
		end
	end
end

function UI:_renderPerformance()
	local g, P = self.g, self.phone
	local body = g.body
	local profile = self.profile
	local cash = num(profile.cash)
	local levels = levelsOf(profile)
	local current = Config.stats(levels)
	local x0 = 6
	local W = g.bodyW
	local y = 4
	local gap = P and 6 or 12
	local btnW = P and 116 or 150
	local btnH = math.max(P and 48 or 54, self.minT)
	local buttons = {}
	for _, up in ipairs(UPGRADES) do
		local maxLevel = #Config.UpgradePrices[up.id]
		local level = math.clamp(math.floor(num(levels[up.id])), 0, maxLevel)
		local nextLevels = table.clone(levels)
		nextLevels[up.id] = math.min(maxLevel, level + 1)
		local nextStats = Config.stats(nextLevels)
		local maxed = level >= maxLevel
		local price = Config.UpgradePrices[up.id][level + 1]

		local lineH = P and 18 or 24
		local statsY = P and 44 or 62
		local rowH = math.max(statsY + #up.stats * lineH + (P and 8 or 14), btnH + (P and 16 or 24))
		local row = frame(body, {
			Name = "Row_" .. up.id, BackgroundTransparency = 0.35, BackgroundColor3 = C.raised,
			Size = UDim2.fromOffset(W, rowH), Position = UDim2.fromOffset(x0, y),
		})
		corner(row, 10)
		local ip = P and 12 or 16
		label(row, up.label, P and 14 or 17, F.display, C.silver, {Size = UDim2.fromOffset(200, P and 18 or 22), Position = UDim2.fromOffset(ip, P and 9 or 14)})
		-- Level pips.
		local pipW, pipH = P and 20 or 28, P and 5 or 6
		for i = 1, maxLevel do
			local pip = frame(row, {
				BackgroundTransparency = i <= level and 0 or 1, BackgroundColor3 = C.silver,
				Size = UDim2.fromOffset(pipW, pipH), Position = UDim2.fromOffset(ip + (i - 1) * (pipW + 4), P and 32 or 44),
			})
			corner(pip, 2)
			if i > level then
				stroke(pip, i == level + 1 and C.cyan or C.hair, 1, i == level + 1 and 0.1 or 0)
			end
		end
		-- Stat lines: label, current value, chevron, next value.
		for i, st in ipairs(up.stats) do
			local line = frame(row, {Size = UDim2.new(1, -(btnW + ip * 2), 0, lineH), Position = UDim2.fromOffset(ip, statsY + (i - 1) * lineH)})
			list(line, "x", P and 6 or 8)
			label(line, st[1], P and 9 or 11, F.label, C.muted, {Size = UDim2.fromOffset(P and 62 or 80, lineH), LayoutOrder = 1})
			label(line, statText(current[st[2]], st[3]), P and 11 or 14, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromOffset(0, lineH), LayoutOrder = 2})
			if not maxed then
				local c = chevron(line, "right", P and 10 or 12, 2, C.cyan)
				c.LayoutOrder = 3
				label(line, statText(nextStats[st[2]], st[3]), P and 11 or 14, F.display, C.cyan, {AutomaticSize = X, Size = UDim2.fromOffset(0, lineH), LayoutOrder = 4})
			end
		end
		-- Upgrade button: caption + price, or MAX.
		local afford = price and cash >= price
		local btn = self:_button(row, {
			name = "Upgrade_" .. up.id, style = maxed and "disabled" or (afford and "primary" or "secondary"),
			size = UDim2.fromOffset(btnW, btnH), anchor = Vector2.new(1, 0.5), pos = UDim2.new(1, -ip, 0.5, 0),
			selectable = not maxed,
			onActivate = function()
				self:_call("buy", up.id, nil)
			end,
		})
		if maxed then
			label(btn, "MAX", P and 14 or 16, F.display, C.muted, {TextXAlignment = CENTER})
		else
			label(btn, "UPGRADE", P and 9 or 10, F.label, C.charcoal, {TextXAlignment = CENTER, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 0.5, P and -15 or -17)})
			label(btn, cashText(price), P and 14 or 17, F.display, C.charcoal, {TextXAlignment = CENTER, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.new(0, 0, 0.5, P and -1 or 0)})
		end
		self:_style(btn)
		if not maxed then
			table.insert(buttons, btn)
		end
		y += rowH + gap
	end
	body.CanvasSize = UDim2.fromOffset(0, y)
	linkV(buttons)
	local currentTab = g.tabs[self.gTab]
	if buttons[1] then
		buttons[1].NextSelectionUp = currentTab
	end
	for _, b in ipairs(buttons) do
		b.NextSelectionLeft, b.NextSelectionRight = nil, nil
	end
	g.items = buttons
	return buttons[1]
end

function UI:_renderFinishes()
	local g, P = self.g, self.phone
	local body = g.body
	local tab
	for _, t in ipairs(TABS) do
		if t.id == self.gTab then
			tab = t
		end
	end
	local cat = tab.category
	local catalog = Config.Cosmetics[cat] or {}
	local profile = self.profile
	local equipped = equippedId(profile, cat)
	if not self.gSel[cat] or not Config.findCosmetic(cat, self.gSel[cat]) then
		self.gSel[cat] = equipped
	end
	local cols = 3
	local gap = P and 8 or 12
	local W = g.bodyW
	local cw = math.floor((W - gap * (cols - 1)) / cols)
	local ch = math.max(P and 60 or 92, self.minT)
	local x0, y0 = 6, 6
	local grid = {}
	for i, item in ipairs(catalog) do
		local col = (i - 1) % cols
		local rowI = (i - 1) // cols
		local btn = self:_button(body, {
			name = "Swatch_" .. item.id, style = "swatch", size = UDim2.fromOffset(cw, ch), radius = 10,
			pos = UDim2.fromOffset(x0 + col * (cw + gap), y0 + rowI * (ch + gap)),
			onActivate = function()
				self:_selectSwatch(cat, item.id)
			end,
		})
		btn.BackgroundColor3 = cat == "Wing" and C.raised or colorOf(item.color)
		new("UIGradient", {Rotation = 90, Color = ColorSequence.new(C.white, Color3.new(0.68, 0.68, 0.72))}, btn)
		if cat == "Wing" then
			self:_wingSilhouette(btn, item, ch)
		end
		local owned = isOwned(profile, cat, item)
		if not owned then
			local tag = frame(btn, {
				Name = "Price", BackgroundTransparency = 0.12, BackgroundColor3 = C.charcoal, AutomaticSize = X,
				Size = UDim2.fromOffset(0, P and 18 or 22), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 6, 1, -6),
			})
			corner(tag, "full")
			pad(tag, 8, 8)
			local t = label(tag, cashText(item.cost), P and 10 or 12, F.label, C.silver, {AutomaticSize = X, Size = UDim2.fromScale(0, 1)})
			t:SetAttribute("Fixed", true)
		end
		if item.id == equipped then
			local ds = P and 16 or 20
			local disc = frame(btn, {
				Name = "Equipped", BackgroundTransparency = 0.05, BackgroundColor3 = C.charcoal, Size = UDim2.fromOffset(ds, ds),
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6),
			})
			corner(disc, "full")
			local core = circle(disc, math.floor(ds * 0.5), {BackgroundTransparency = 0, BackgroundColor3 = C.cyan})
			core:SetAttribute("Fixed", true)
		end
		g.swatches[item.id] = btn
		grid[i] = btn
	end
	local rows = math.ceil(#catalog / cols)
	g.grid, g.gridCols, g.gridRows = grid, cols, rows
	local y = y0 + rows * (ch + gap) + (P and 2 or 6)
	-- Action bar: selected finish name + BUY / EQUIP / EQUIPPED.
	local ah = math.max(P and 46 or 54, self.minT)
	local bar = frame(body, {Name = "ActionBar", Size = UDim2.fromOffset(W, ah), Position = UDim2.fromOffset(x0, y)})
	g.actionBar = bar
	g.actionCat = cat
	y += ah + 8
	body.CanvasSize = UDim2.fromOffset(0, y)
	-- Grid navigation (the bottom row's Down link is set by _renderAction).
	local currentTab = g.tabs[self.gTab]
	for i, btn in ipairs(grid) do
		local col = (i - 1) % cols
		local row = (i - 1) // cols
		btn.NextSelectionLeft = col > 0 and grid[i - 1] or nil
		btn.NextSelectionRight = (col < cols - 1) and grid[i + 1] or nil
		btn.NextSelectionUp = grid[i - cols] or currentTab
		btn.NextSelectionDown = grid[i + cols] or (row < rows - 1 and grid[#grid]) or nil
	end
	self:_styleSwatches()
	self:_renderAction()
	return g.swatches[self.gSel[cat]] or grid[1]
end

-- Wing swatch: a rear-deck line for every item; Track adds uprights, end plates and the
-- wing plane in the item's colour. Upper-centre, clear of the price tag and equipped mark.
function UI:_wingSilhouette(btn, item, ch)
	local P = self.phone
	local t = P and 3 or 4
	local deckY = math.floor(ch * 0.52)
	local deck = frame(btn, {
		Name = "Deck", BackgroundTransparency = 0, BackgroundColor3 = C.muted, AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.new(0.62, 0, 0, t), Position = UDim2.new(0.5, 0, 0, deckY),
	})
	corner(deck, "full")
	if item.id == "None" then
		return
	end
	local planeY = math.floor(ch * 0.24)
	local wingColor = item.color and colorOf(item.color) or C.silver
	for _, x in ipairs({0.38, 0.62}) do
		frame(btn, {
			Name = "Upright", BackgroundTransparency = 0, BackgroundColor3 = C.muted, AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.fromOffset(t, deckY - planeY), Position = UDim2.new(x, 0, 0, planeY),
		})
	end
	local plane = frame(btn, {
		Name = "Plane", BackgroundTransparency = 0, BackgroundColor3 = wingColor, AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.new(0.66, 0, 0, t + 3), Position = UDim2.new(0.5, 0, 0, planeY),
	})
	corner(plane, 2)
	for _, x in ipairs({0, 1}) do
		local plate = frame(plane, {
			Name = "EndPlate", BackgroundTransparency = 0, BackgroundColor3 = wingColor, AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(t, math.floor(ch * 0.2)), Position = UDim2.fromScale(x, 0.5),
		})
		corner(plate, 1)
	end
end

function UI:_styleSwatches()
	local g = self.g
	local cat = g.actionCat
	g.selectedSwatch = nil
	for id, btn in pairs(g.swatches) do
		local on = id == self.gSel[cat]
		btn:SetAttribute("Selected", on)
		self:_style(btn)
		if on then
			g.selectedSwatch = btn
		end
	end
end

function UI:_renderAction()
	local g, P = self.g, self.phone
	local bar = g.actionBar
	if not bar then
		return
	end
	bar:ClearAllChildren()
	local cat = g.actionCat
	local id = self.gSel[cat]
	local item = Config.findCosmetic(cat, id)
	if not item then
		return
	end
	local owned = isOwned(self.profile, cat, item)
	local isOn = equippedId(self.profile, cat) == id
	local ah = bar.Size.Y.Offset
	local bw = P and 150 or 180
	label(bar, string.upper(item.name or id), P and 13 or 15, F.display, C.silver, {
		Size = UDim2.new(1, -(bw + 12), 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
	})
	local text, style
	if isOn then
		text, style = "EQUIPPED", "owned"
	elseif owned then
		text, style = "EQUIP", "primary"
	else
		text = "BUY  " .. cashText(item.cost)
		style = num(self.profile.cash) >= num(item.cost) and "primary" or "secondary"
	end
	local btn = self:_button(bar, {
		name = "Action", text = text, style = style, textSize = P and 12 or 14,
		size = UDim2.fromOffset(bw, ah), anchor = Vector2.new(1, 0), pos = UDim2.new(1, 0, 0, 0),
		selectable = not isOn,
		onActivate = function()
			local selId = self.gSel[cat]
			local selItem = Config.findCosmetic(cat, selId)
			if not selItem then
				return
			end
			if equippedId(self.profile, cat) == selId then
				return
			end
			if isOwned(self.profile, cat, selItem) then
				self:_call("equip", cat, selId)
			else
				self:_call("buy", cat, selId)
			end
		end,
	})
	if isOn then
		btn.Active = false
	end
	g.action = not isOn and btn or nil
	if g.action then
		g.action.NextSelectionUp = g.selectedSwatch
		g.action.NextSelectionLeft, g.action.NextSelectionRight = nil, nil
	end
	-- Bottom-row swatches point down at the action button.
	if g.grid then
		for i, b in ipairs(g.grid) do
			if (i - 1) // g.gridCols == g.gridRows - 1 then
				b.NextSelectionDown = g.action
			end
		end
	end
end

function UI:_selectSwatch(cat, id)
	if not self.g then
		return
	end
	self.gSel[cat] = id
	self:_call("preview", cat, id)
	self:_styleSwatches()
	self:_renderAction()
end

---------------------------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------------------------
function UI:showHUD(isTutorial)
	if isTutorial ~= nil then
		self.isTutorial = isTutorial == true
	end
	self:_clear("HUD")
	self:_scrim(false)
	local P = self.phone
	local hud = {state = {}, pops = {}}
	self.hud = hud
	local scr = self.screen
	local m = P and 12 or 20
	local top = P and 8 or 14

	-- Telemetry: distance (hero), speed / cash / time, integrity pips.
	local panel = frame(scr, {
		Name = "Telemetry", Position = UDim2.fromOffset(m, top), AutomaticSize = Y, Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 0.35, BackgroundColor3 = C.charcoal,
	})
	corner(panel, 10)
	pad(panel, P and 12 or 16, P and 14 or 18, P and 6 or 8, P and 8 or 12)
	list(panel, "y", P and 3 or 5)
	hud.panel = panel
	local r1h = P and 32 or 46
	local r1 = frame(panel, {Name = "Distance", AutomaticSize = X, Size = UDim2.fromOffset(0, r1h), LayoutOrder = 1})
	list(r1, "x", 6, nil, VBOTTOM)
	hud.dist = label(r1, "0.00", P and 28 or 42, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromOffset(0, r1h), LayoutOrder = 1})
	label(r1, "MI", P and 11 or 13, F.display, C.muted, {AutomaticSize = X, Size = UDim2.fromOffset(0, P and 22 or 30), LayoutOrder = 2})
	local r2h = P and 18 or 24
	local r2 = frame(panel, {Name = "Readouts", AutomaticSize = X, Size = UDim2.fromOffset(0, r2h), LayoutOrder = 2})
	list(r2, "x", P and 6 or 8)
	hud.speed = label(r2, "0", P and 14 or 18, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromOffset(0, r2h), LayoutOrder = 1})
	label(r2, "MPH", P and 9 or 10, F.label, C.muted, {AutomaticSize = X, Size = UDim2.fromOffset(0, r2h), LayoutOrder = 2})
	frame(r2, {BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.fromOffset(1, r2h - 6), LayoutOrder = 3})
	hud.cash = label(r2, "$0", P and 14 or 18, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromOffset(0, r2h), LayoutOrder = 4})
	frame(r2, {BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.fromOffset(1, r2h - 6), LayoutOrder = 5})
	hud.time = label(r2, "0:00", P and 14 or 17, F.body, C.muted, {AutomaticSize = X, Size = UDim2.fromOffset(0, r2h), LayoutOrder = 6})
	local r3h = P and 12 or 14
	local r3 = frame(panel, {Name = "Integrity", AutomaticSize = X, Size = UDim2.fromOffset(0, r3h), LayoutOrder = 3})
	list(r3, "x", P and 4 or 5)
	hud.pips = {}
	for i = 1, MAXHP do
		local pip = frame(r3, {
			Name = "Pip" .. i, BackgroundTransparency = 0, BackgroundColor3 = C.silver,
			Size = UDim2.fromOffset(P and 22 or 30, P and 6 or 8), LayoutOrder = i,
		})
		corner(pip, 2)
		hud.pips[i] = {f = pip, s = stroke(pip, C.red, 1, 1)}
	end

	-- Quit (top-right).
	local q = math.max(P and 36 or 40, self.minT)
	local quit = self:_button(scr, {
		name = "Quit", style = "ghost", size = UDim2.fromOffset(q, q), radius = q // 2, selectable = false,
		anchor = Vector2.new(1, 0), pos = UDim2.new(1, -m, 0, top),
		onActivate = function()
			self:_call("quit")
		end,
	})
	cross(quit, math.floor(q * 0.36), 2, C.silver)

	-- Roadblock banner (top-centre) with the timing bar.
	local bw, bh = P and 280 or 360, P and 48 or 58
	local banner = frame(scr, {
		Name = "Roadblock", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, top),
		Size = UDim2.fromOffset(bw, bh), BackgroundTransparency = 0.18, BackgroundColor3 = C.charcoal, Visible = false,
	})
	corner(banner, 10)
	hud.bannerStroke = stroke(banner, C.red, 1.5)
	hud.bannerScale = new("UIScale", nil, banner)
	hud.bannerDot = frame(banner, {BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromOffset(8, 8), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(14, P and 15 or 18)})
	corner(hud.bannerDot, "full")
	hud.bannerLabel = label(banner, "ROADBLOCK", P and 14 or 17, F.display, C.silver, {Size = UDim2.new(1, -90, 0, P and 22 or 26), Position = UDim2.fromOffset(30, P and 4 or 5)})
	hud.bannerEta = label(banner, "", P and 13 or 15, F.display, C.muted, {
		AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(70, P and 22 or 26), Position = UDim2.new(1, -14, 0, P and 4 or 5),
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	local track = frame(banner, {
		Name = "Track", BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.new(1, -28, 0, 6),
		Position = UDim2.new(0, 14, 1, P and -13 or -16),
	})
	corner(track, "full")
	hud.window = frame(track, {Name = "Window", BackgroundTransparency = 0.15, BackgroundColor3 = C.cyan, Size = UDim2.fromScale(0, 1)})
	corner(hud.window, "full")
	local wall = frame(track, {Name = "Wall", BackgroundTransparency = 0, BackgroundColor3 = C.red, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(5, 16)})
	corner(wall, 2)
	hud.cursor = frame(track, {Name = "Car", BackgroundTransparency = 0, BackgroundColor3 = C.silver, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(4, 16)})
	corner(hud.cursor, 2)
	hud.track = track
	hud.banner = banner

	-- Tutorial prompt (upper middle, under the banner slot).
	local tY = top + bh + (P and 8 or 12)
	local tH = P and 42 or 52
	local tutorial = frame(scr, {Name = "Tutorial", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, tY), AutomaticSize = X, Size = UDim2.fromOffset(0, tH + 16), Visible = false})
	list(tutorial, "y", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Top)
	local tBox = frame(tutorial, {Name = "Prompt", AutomaticSize = X, Size = UDim2.fromOffset(0, tH), BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal, LayoutOrder = 1})
	corner(tBox, "full")
	stroke(tBox, C.hair, 1, 0.2)
	pad(tBox, P and 8 or 10, P and 18 or 22)
	list(tBox, "x", P and 10 or 12)
	hud.tScale = new("UIScale", nil, tBox)
	local dots = frame(tutorial, {Name = "Dots", AutomaticSize = X, Size = UDim2.fromOffset(0, 8), LayoutOrder = 2})
	list(dots, "x", 8)
	hud.tDots = {}
	for i = 1, 4 do
		local d = frame(dots, {BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.fromOffset(8, 8), LayoutOrder = i})
		corner(d, "full")
		hud.tDots[i] = d
	end
	hud.tutorial, hud.tBox, hud.tH = tutorial, tBox, tH

	-- Tunnel cues: right side at ~30% height, clear of the top-centre banner and tutorial
	-- pill and above the bottom-right controls. One slot; EXIT replaces WALL RIDE.
	local cueH = P and 52 or 64
	local wall = frame(scr, {
		Name = "WallRide", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -m, 0.3, 0), AutomaticSize = X,
		Size = UDim2.fromOffset(0, cueH), BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal, Visible = false,
	})
	corner(wall, "full")
	stroke(wall, C.cyan, 1.5, 0.2)
	pad(wall, P and 12 or 14, P and 18 or 22)
	list(wall, "x", P and 10 or 12)
	local uD = P and 28 or 36
	local uHolder = frame(wall, {Name = "U", Size = UDim2.fromOffset(uD + 8, uD + 4), LayoutOrder = 1})
	local u = frame(uHolder, {Size = UDim2.fromOffset(uD, uD), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2)})
	local uThick = P and 3 or 4
	local arc = circle(u, uD)
	local arcStroke = stroke(arc, C.cyan, uThick)
	new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 1),
			NumberSequenceKeypoint.new(0.501, 0), NumberSequenceKeypoint.new(1, 0),
		}),
	}, arcStroke)
	for _, side in ipairs({0, 1}) do
		local bar = frame(u, {
			BackgroundTransparency = 0, BackgroundColor3 = C.cyan, Size = UDim2.fromOffset(uThick, uD / 2 + 1),
			AnchorPoint = Vector2.new(side, 0), Position = UDim2.new(side, side == 0 and -uThick or uThick, 0, 0),
		})
		corner(bar, "full")
	end
	local carDot = frame(u, {
		Name = "Car", BackgroundTransparency = 0, BackgroundColor3 = C.silver,
		Size = UDim2.fromOffset(uThick * 2 + 2, uThick * 2 + 2), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, uThick / 2),
	})
	corner(carDot, "full")
	label(wall, "WALL RIDE", P and 13 or 16, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2})
	hud.wallCue, hud.wallDot, hud.wallScale = wall, carDot, new("UIScale", nil, wall)
	hud.wallR = uD / 2 + uThick / 2

	local exitH = P and 40 or 48
	local exit = frame(scr, {
		Name = "TunnelExit", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -m, 0.3, 0), AutomaticSize = X,
		Size = UDim2.fromOffset(0, exitH), BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal, Visible = false,
	})
	corner(exit, "full")
	stroke(exit, C.hair, 1, 0.1)
	pad(exit, P and 10 or 12, P and 16 or 18)
	list(exit, "x", P and 8 or 10)
	local chevBox = frame(exit, {Size = UDim2.fromOffset(exitH - 16, exitH - 8), LayoutOrder = 1})
	hud.exitChev = chevron(chevBox, "down", exitH - 18, P and 3 or 4, C.silver)
	label(exit, "EXIT", P and 13 or 15, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2})
	hud.exitSecs = label(exit, "", P and 13 or 15, F.display, C.muted, {AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3})
	hud.exitCue, hud.exitScale = exit, new("UIScale", nil, exit)

	self:_buildControls()

	self.screenAnims.hud = function(t)
		return self:_animateHud(t)
	end
	if self.snapshot then
		self:update(self.snapshot, true)
	end
end

-- Bottom controls. Touch: steering pads (left) + LAUNCH and ROLL buttons (right).
-- Keyboard / gamepad: compact LAUNCH and ROLL gauges with key glyphs, plus a steer hint.
function UI:_buildControls()
	local hud = self.hud
	if not hud then
		return
	end
	self:_releaseSteer()
	if hud.controls then
		hud.controls:Destroy()
	end
	local P = self.phone
	local root = frame(self.screen, {Name = "Controls", Size = UDim2.fromScale(1, 1)})
	hud.controls = root
	hud.pulseScales = {}
	hud.pads = {}
	local m = P and 16 or 26
	local touch = self.input == "Touch"
	if touch then
		local S = math.max(P and 108 or 116, math.ceil(100 / self.scale))
		for i, side in ipairs({"left", "right"}) do
			local padBtn = new("TextButton", {
				Name = "Steer_" .. side, Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
				BackgroundColor3 = C.panel, BackgroundTransparency = 0.35, Size = UDim2.fromOffset(S, S),
				AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, m + (i - 1) * (S + 18), 1, -m),
			}, root)
			corner(padBtn, 20)
			local st = stroke(padBtn, C.hair, 1.5)
			chevron(padBtn, side, math.floor(S * 0.42), P and 6 or 7, C.silver)
			hud.pulseScales[side] = new("UIScale", nil, padBtn)
			hud.pads[side] = {btn = padBtn, stroke = st}
			self:_bindPad(padBtn, side)
		end
		local lb = P and 112 or 124
		hud.launch = self:_launchControl(root, true, lb, UDim2.new(1, -m, 1, -m))
		local rb = P and 80 or 88
		hud.roll = self:_rollControl(root, true, rb, UDim2.new(1, -(m + hud.launch.width + 8), 1, -(m + math.floor(hud.launch.width * 0.5))))
	else
		local ring = P and 66 or 92
		hud.launch = self:_launchControl(root, false, ring, UDim2.new(1, -m, 1, -m))
		local rring = P and 52 or 68
		hud.roll = self:_rollControl(root, false, rring, UDim2.new(1, -(m + hud.launch.width + 6), 1, -m))
		-- Steer hint.
		local gh = P and 20 or 24
		local hint = frame(root, {
			Name = "SteerHint", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, m, 1, -m), AutomaticSize = X,
			Size = UDim2.fromOffset(0, gh + 8), BackgroundTransparency = 0.3, BackgroundColor3 = C.charcoal,
		})
		corner(hint, "full")
		pad(hint, 4, 12)
		list(hint, "x", 8)
		self:_glyphSlot(hint, "steer", gh, {LayoutOrder = 1})
		label(hint, "STEER", P and 10 or 11, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2})
		local sc = new("UIScale", nil, hint)
		hud.pulseScales.left = sc
		hud.pulseScales.right = sc
	end
	hud.pulseScales.launch = hud.launch.scale
	hud.pulseScales.roll = hud.roll.scale
	hud.rocketKey, hud.rollKey = nil, nil
end

function UI:_launchControl(parent, touch, size, pos)
	local P = self.phone
	local ringD = touch and size + (P and 22 or 24) or size
	local tickH = P and 8 or 10
	local rowH = touch and 0 or (P and 24 or 28)
	local w = touch and ringD or math.max(ringD, P and 100 or 120)
	local root = frame(parent, {Name = "Launch", AnchorPoint = Vector2.new(1, 1), Position = pos, Size = UDim2.fromOffset(w, ringD + (touch and 0 or rowH + 6))})
	local scale = new("UIScale", nil, root)
	local ringCenter = UDim2.new(0.5, 0, 0, ringD / 2)
	local glow = circle(root, ringD + 8, {Name = "ArmedGlow", Position = ringCenter, Visible = false})
	stroke(glow, C.cyan, 2)
	local _, ticks = tickRing(root, ringD, touch and 30 or 24, P and 3 or 4, tickH, ringCenter)
	local coreD = touch and size or (ringD - 2 * (tickH + 5))
	local core = new("TextButton", {
		Name = "Core", Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
		BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, Size = UDim2.fromOffset(coreD, coreD),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = ringCenter,
	}, root)
	corner(core, "full")
	local coreStroke = stroke(core, C.hair, 1.5)
	local iconSize = math.floor(coreD * (touch and 0.34 or 0.42))
	local icon = rocketIcon(core, iconSize, C.cyan, UDim2.new(0.5, 0, 0.5, touch and -math.floor(coreD * 0.1) or 0))
	local secs = label(core, "", touch and (P and 22 or 24) or (P and 14 or 17), F.display, C.silver, {
		TextXAlignment = CENTER, Visible = false, Size = UDim2.new(1, 0, 0, 30), AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, touch and -math.floor(coreD * 0.08) or 0),
	})
	local word
	if touch then
		word = label(core, "LAUNCH", P and 12 or 13, F.display, C.silver, {
			TextXAlignment = CENTER, Size = UDim2.new(1, 0, 0, 16), AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, math.floor(coreD * 0.24)),
		})
		self:_bindPress(core, "launch", scale)
	else
		local row = self:_keyRow(root, rowH)
		self:_glyphSlot(row, "launch", rowH - 6, {LayoutOrder = 1})
		word = label(row, "LAUNCH", P and 10 or 11, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromOffset(0, rowH), LayoutOrder = 2})
		core.Activated:Connect(function()
			self:_call("launch")
		end)
	end
	return {root = root, width = w, scale = scale, ticks = ticks, core = core, coreStroke = coreStroke, glow = glow, icon = icon, secs = secs, word = word, touch = touch}
end

-- Dark pill under a gauge: [glyph] WORD, readable over bright sky.
function UI:_keyRow(parent, h)
	local row = frame(parent, {
		Name = "Key", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), AutomaticSize = X,
		Size = UDim2.fromOffset(0, h), BackgroundTransparency = 0.3, BackgroundColor3 = C.charcoal,
	})
	corner(row, "full")
	pad(row, 4, 10)
	list(row, "x", 6)
	return row
end

function UI:_rollControl(parent, touch, size, pos)
	local P = self.phone
	local rowH = touch and 0 or (P and 24 or 28)
	local w = touch and size or math.max(size, P and 76 or 90)
	local root = frame(parent, {Name = "Roll", AnchorPoint = Vector2.new(1, 1), Position = pos, Size = UDim2.fromOffset(w, size + (touch and 0 or rowH + 6))})
	local scale = new("UIScale", nil, root)
	local center = UDim2.new(0.5, 0, 0, size / 2)
	local core = new("TextButton", {
		Name = "Core", Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
		BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, Size = UDim2.fromOffset(size, size),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = center,
	}, root)
	corner(core, "full")
	local coreStroke = stroke(core, C.hair, 1.5)
	local iconSize = math.floor(size * (touch and 0.34 or 0.42))
	local icon = rollIcon(core, iconSize, C.silver, UDim2.new(0.5, 0, 0.5, touch and -math.floor(size * 0.1) or 0))
	local word
	if touch then
		word = label(core, "ROLL", P and 11 or 12, F.display, C.silver, {
			TextXAlignment = CENTER, Size = UDim2.new(1, 0, 0, 16), AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, math.floor(size * 0.25)),
		})
		self:_bindPress(core, "roll", scale)
	else
		local row = self:_keyRow(root, rowH)
		self:_glyphSlot(row, "roll", rowH - 6, {LayoutOrder = 1})
		word = label(row, "ROLL", P and 10 or 11, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromOffset(0, rowH), LayoutOrder = 2})
		core.Activated:Connect(function()
			self:_call("roll")
		end)
	end
	return {root = root, width = w, scale = scale, core = core, coreStroke = coreStroke, icon = icon, word = word, touch = touch}
end

-- Touch LAUNCH / ROLL fire on press (not release) so timing feels immediate.
function UI:_bindPress(btn, action, scale)
	btn.InputBegan:Connect(function(input)
		local ut = input.UserInputType
		if ut ~= Enum.UserInputType.Touch and ut ~= Enum.UserInputType.MouseButton1 then
			return
		end
		self:_call(action)
		btn.BackgroundTransparency = 0.05
		task.delay(0.12, function()
			if btn.Parent then
				btn.BackgroundTransparency = 0.2
			end
		end)
	end)
end

function UI:_bindPad(btn, side)
	btn.InputBegan:Connect(function(input)
		local ut = input.UserInputType
		if ut ~= Enum.UserInputType.Touch and ut ~= Enum.UserInputType.MouseButton1 then
			return
		end
		self.held[input] = side
		self:_steerUpdate()
		local conn
		conn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			local st = input.UserInputState
			if st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel then
				conn:Disconnect()
				if self.held[input] then
					self.held[input] = nil
					self:_steerUpdate()
				end
			end
		end)
		table.insert(self.screenConns, conn)
	end)
	btn.InputEnded:Connect(function(input)
		if self.held[input] then
			self.held[input] = nil
			self:_steerUpdate()
		end
	end)
end

function UI:_steerUpdate()
	local left, right = false, false
	for _, side in pairs(self.held) do
		if side == "left" then
			left = true
		elseif side == "right" then
			right = true
		end
	end
	local axis = (right and 1 or 0) - (left and 1 or 0)
	local hud = self.hud
	if hud and hud.pads then
		for side, p in pairs(hud.pads) do
			local on = (side == "left" and left) or (side == "right" and right)
			if p.btn.Parent then
				p.btn.BackgroundTransparency = on and 0.05 or 0.35
				p.stroke.Color = on and C.silver or C.hair
				self.cache[p.stroke] = nil
			end
		end
	end
	if axis ~= self.lastAxis then
		self.lastAxis = axis
		self:_call("steer", axis)
	end
end

function UI:_releaseSteer()
	self.held = {}
	if self.lastAxis ~= 0 then
		self.lastAxis = 0
		self:_call("steer", 0)
	end
	local hud = self.hud
	if hud and hud.pads then
		for _, p in pairs(hud.pads) do
			if p.btn.Parent then
				p.btn.BackgroundTransparency = 0.35
				p.stroke.Color = C.hair
				self.cache[p.stroke] = nil
			end
		end
	end
end

function UI:update(s, force)
	if type(s) ~= "table" then
		return
	end
	self.snapshot = s
	local hud = self.hud
	if self.mode ~= "HUD" or not hud then
		return
	end
	local now = os.clock()
	local textDue = force or now - self.textAt >= 0.1
	if textDue then
		self.textAt = now
	end
	local st = hud.state

	-- Readouts (about 10 Hz).
	if textDue then
		self:_put(hud.dist, "Text", distNumber(s.survivalDistance or s.distance))
		self:_put(hud.speed, "Text", tostring(mph(s.speed)))
		self:_put(hud.cash, "Text", cashText(s.cash))
		self:_put(hud.time, "Text", timeText(s.survivalTime or s.time))
	end

	-- Integrity pips.
	local hp = math.clamp(math.ceil(num(s.hp == nil and MAXHP or s.hp)), 0, MAXHP)
	for i, pip in ipairs(hud.pips) do
		local alive = i <= hp
		self:_put(pip.f, "BackgroundTransparency", alive and 0 or 1)
		self:_put(pip.f, "BackgroundColor3", (alive and hp == 1) and C.red or C.silver)
		self:_put(pip.s, "Transparency", alive and 1 or 0.25)
	end

	-- Rocket gauge.
	local charge = math.clamp(num(s.charge == nil and 1 or s.charge), 0, 1)
	local armed = s.armed == true
	local canLaunch = s.canLaunch == true
	local state = armed and "armed" or (canLaunch and "ready") or (charge < 0.999 and "charging") or "idle"
	local L = hud.launch
	local count = #L.ticks
	local lit = state == "charging" and math.floor(charge * count + 1e-6) or count
	local key = state .. lit
	if hud.rocketKey ~= key then
		local stateChanged = not hud.rocketKey or hud.rocketKey:match("^%a+") ~= state
		hud.rocketKey = key
		local on = (state == "ready" or state == "armed") and C.cyan or (state == "charging" and C.silver or C.dim)
		for i, tk in ipairs(L.ticks) do
			tk.BackgroundColor3 = i <= lit and on or C.hair
		end
		if stateChanged then
			local armedTouch = state == "armed"
			local armedWord = armedTouch and L.touch
			L.core.BackgroundColor3 = armedTouch and C.cyan or C.panel
			L.core.BackgroundTransparency = armedTouch and 0.1 or 0.2
			L.coreStroke.Color = (state == "ready" or state == "armed") and C.cyan or C.hair
			L.coreStroke.Thickness = state == "ready" and 2 or 1.5
			L.icon.Visible = state ~= "charging"
			L.secs.Visible = state == "charging"
			tint(L.icon, armedTouch and C.charcoal or (state == "ready" or state == "armed") and C.cyan or C.dim)
			L.word.Text = state == "armed" and "ARMED" or "LAUNCH"
			L.word.TextColor3 = armedWord and C.charcoal or (state == "armed" and C.cyan) or (state == "ready" and C.silver) or C.muted
			if state ~= "armed" then
				L.glow.Visible = false
			end
		end
	end
	if state == "charging" and textDue then
		local remain = (1 - charge) * math.max(0, num(s.recharge == nil and Config.RechargeTime or s.recharge))
		self:_put(L.secs, "Text", string.format("%.1f", remain))
	end
	st.launchReady = state == "ready"
	st.armed = armed

	-- Roll button: lit only while a roll is available.
	local R = hud.roll
	local canRoll = s.canRoll == true
	local rollKey = canRoll and "on" or "off"
	if hud.rollKey ~= rollKey then
		hud.rollKey = rollKey
		R.coreStroke.Color = canRoll and C.silver or C.hair
		R.coreStroke.Thickness = canRoll and 2 or 1.5
		R.coreStroke.Transparency = canRoll and 0 or 0.4
		R.core.BackgroundTransparency = canRoll and 0.12 or 0.5
		tint(R.icon, canRoll and C.silver or C.dim)
		R.word.TextColor3 = canRoll and C.silver or C.dim
	end
	st.rollReady = canRoll
	local rollT = num(s.roll == nil and -1 or s.roll)
	self:_put(R.icon, "Rotation", rollT >= 0 and (rollT / (Config.RollDuration or 0.75)) * 360 % 360 or 0)

	-- Roadblock banner and timing bar.
	local alert = num(s.alert)
	local eta = s.blockEta == nil and -1 or num(s.blockEta)
	local show = alert > 0 or (armed and eta >= 0)
	if show ~= hud.bannerShown then
		hud.bannerShown = show
		hud.banner.Visible = show
		hud.alertMax = nil
		if show then
			self:_emphasise(hud.bannerScale, 1.12)
		end
	end
	if show then
		local kind = armed and "armed" or (alert >= 2 and "launch") or "block"
		if kind ~= hud.bannerKind then
			hud.bannerKind = kind
			hud.bannerLabel.Text = kind == "armed" and "ARMED" or (kind == "launch" and "LAUNCH" or "ROADBLOCK")
			hud.bannerLabel.TextColor3 = kind == "block" and C.silver or C.cyan
			hud.bannerLabel.TextTransparency = 0
			hud.bannerStroke.Color = kind == "block" and C.red or C.cyan
			hud.bannerDot.BackgroundColor3 = kind == "block" and C.red or C.cyan
		end
		local hasEta = eta >= 0
		self:_put(hud.track, "Visible", hasEta)
		if hasEta then
			local early, late = num(s.launchEarliest), num(s.launchLatest)
			hud.alertMax = math.max(hud.alertMax or 0, eta, late + 1)
			local span = hud.alertMax
			local function xOf(v)
				return math.clamp(1 - v / span, 0, 1)
			end
			if late > early then
				local a, b = xOf(late), xOf(early)
				self:_put(hud.window, "Position", UDim2.fromScale(a, 0))
				self:_put(hud.window, "Size", UDim2.fromScale(b - a, 1))
				self:_put(hud.window, "Visible", true)
			else
				self:_put(hud.window, "Visible", false)
			end
			hud.cursor.Position = UDim2.fromScale(xOf(eta), 0.5)
			if textDue then
				self:_put(hud.bannerEta, "Text", string.format("%.1f", eta))
			end
		elseif textDue then
			self:_put(hud.bannerEta, "Text", "")
		end
	else
		hud.bannerKind = nil
	end

	-- Tunnel cues. Only a 0 -> 1 transition shows WALL RIDE (a HUD rebuild mid-tunnel
	-- starts from nil, so it does not replay).
	local tunnel = math.floor(num(s.tunnel))
	if tunnel ~= hud.tunnelState then
		local prev = hud.tunnelState
		hud.tunnelState = tunnel
		if tunnel == 1 and prev == 0 then
			local first = not self.wallRideSeen
			self.wallRideSeen = true
			hud.wallStart = now
			hud.wallUntil = now + (first and 1.5 or 0.8)
			hud.wallCue.Visible = true
			self:_emphasise(hud.wallScale, first and 1.15 or 1.08)
		end
		if tunnel ~= 1 then
			hud.wallUntil = nil
			hud.wallCue.Visible = false
		end
		hud.exitCue.Visible = tunnel == 2
		if tunnel == 2 then
			self:_emphasise(hud.exitScale, 1.1)
			self.cache[hud.exitSecs] = nil
		end
	end
	if tunnel == 2 and textDue then
		local te = s.tunnelExit == nil and -1 or num(s.tunnelExit)
		self:_put(hud.exitSecs, "Text", te >= 0 and string.format("%.1f", te) or "")
	end

	-- Tutorial prompt.
	local stage = math.floor(num(s.tutorialStage))
	local tKey = stage .. self.input
	if hud.tKey ~= tKey then
		local stageChanged = hud.tStage ~= stage
		hud.tKey = tKey
		hud.tStage = stage
		self:_tutorialPrompt(stage)
		if stageChanged then
			hud.tStageAt = now
			if stage > 0 then
				self:_emphasise(hud.tScale, 1.1)
			end
		end
	end
	if stage == 5 and hud.tStageAt and now - hud.tStageAt > 3 then
		self:_put(hud.tutorial, "Visible", false)
	end
	local tut = TUTORIAL[stage]
	st.tutorialPulse = tut and tut.pulse or nil
end

function UI:_tutorialPrompt(stage)
	local hud = self.hud
	local box = hud.tBox
	for _, c in ipairs(box:GetChildren()) do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local tut = TUTORIAL[stage]
	hud.tutorial.Visible = tut ~= nil
	self.cache[hud.tutorial] = nil
	if not tut then
		return
	end
	local P = self.phone
	if tut.action then
		self:_glyphSlot(box, tut.action, hud.tH - (P and 14 or 18), {LayoutOrder = 1})
	end
	local word = (self.input == "Touch" and tut.touchWord) or tut.word
	label(box, word, P and 15 or 19, F.display, stage == 5 and C.cyan or C.silver, {AutomaticSize = X, Size = UDim2.fromOffset(0, hud.tH), LayoutOrder = 2})
	for i, d in ipairs(hud.tDots) do
		local done = i < stage or stage == 5
		d.BackgroundColor3 = done and C.silver or (i == stage and C.cyan or C.hair)
		d.Size = i == stage and UDim2.fromOffset(18, 8) or UDim2.fromOffset(8, 8)
	end
end

function UI:_animateHud(t)
	local hud = self.hud
	if not hud then
		return false
	end
	local st = hud.state
	local wave = 0.5 + 0.5 * math.sin(t * 7)
	local want = {}
	if st.tutorialPulse and hud.pulseScales[st.tutorialPulse] then
		want[hud.pulseScales[st.tutorialPulse]] = 1 + 0.06 * wave
	end
	if hud.pads then
		for side, p in pairs(hud.pads) do
			local held = false
			for _, h in pairs(self.held) do
				if h == side then
					held = true
				end
			end
			if not held then
				self:_put(p.stroke, "Color", st.tutorialPulse == side and C.cyan or C.hair)
			end
		end
	end
	if st.launchReady then
		local sc = hud.pulseScales.launch
		want[sc] = math.max(want[sc] or 1, 1 + 0.05 * wave)
	end
	if st.rollReady then
		local sc = hud.pulseScales.roll
		want[sc] = math.max(want[sc] or 1, 1 + 0.04 * wave)
	end
	for _, sc in pairs(hud.pulseScales) do
		if not hud.emph or not hud.emph[sc] then
			self:_put(sc, "Scale", want[sc] or 1)
		end
	end
	if hud.bannerKind == "launch" then
		self:_put(hud.bannerLabel, "TextTransparency", math.sin(t * 16) > -0.3 and 0 or 0.7)
	elseif hud.bannerKind then
		self:_put(hud.bannerLabel, "TextTransparency", 0)
	end
	if hud.bannerKind == "block" then
		self:_put(hud.bannerDot, "BackgroundTransparency", math.sin(t * 8) > 0 and 0 or 0.6)
	else
		self:_put(hud.bannerDot, "BackgroundTransparency", 0)
	end
	if hud.launch then
		self:_put(hud.launch.glow, "Visible", st.armed == true and math.sin(t * 14) > 0)
	end
	if hud.wallUntil then
		if t > hud.wallUntil then
			hud.wallUntil = nil
			hud.wallCue.Visible = false
		else
			-- Bottom of the U, round the curve, up one wall, back, then the other wall.
			local a = math.sin((t - hud.wallStart) * 4.2) * 2.3
			local r = hud.wallR
			local x, y
			if math.abs(a) <= math.pi / 2 then
				x, y = math.sin(a) * r, math.cos(a) * r
			else
				x, y = (a > 0 and r or -r), -(math.abs(a) - math.pi / 2) * r
			end
			hud.wallDot.Position = UDim2.new(0.5, x, 0.5, y)
		end
	end
	if hud.exitCue and hud.exitCue.Visible then
		hud.exitChev.Position = UDim2.new(0.5, 0, 0.5, math.floor(math.abs(math.sin(t * 6)) * 4 - 2))
	end
	return true
end

-- A quick scale kick (1 -> k -> 1) that the pulse loop leaves alone while it runs.
function UI:_emphasise(scale, k)
	if not scale or not scale.Parent then
		return
	end
	local hud = self.hud
	if hud then
		hud.emph = hud.emph or {}
		hud.emph[scale] = true
	end
	self.cache[scale] = nil
	scale.Scale = k
	local tw = tween(scale, 0.35, {Scale = 1}, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	tw.Completed:Connect(function()
		if hud and hud.emph then
			hud.emph[scale] = nil
		end
	end)
end

---------------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------------
function UI:event(evt)
	if type(evt) ~= "table" then
		return
	end
	local kind = evt.type
	local hud = self.hud
	if kind == "Hit" then
		self:_vignette()
		if hud then
			self:_breakPip(math.floor(num(evt.hp)) + 1)
		end
	elseif kind == "NearMiss" then
		self:_popup("+" .. cashText(evt.cash or Config.NearMissCash), C.silver)
	elseif kind == "Roll" then
		self:_popup("+" .. cashText(evt.cash or Config.RollCash), C.cyan)
	elseif kind == "Roadblock" then
		if hud then
			self:_emphasise(hud.bannerScale, 1.18)
		end
	elseif kind == "Armed" then
		if hud then
			self:_emphasise(hud.bannerScale, 1.12)
			if hud.launch then
				self:_emphasise(hud.launch.scale, 1.15)
			end
		end
	elseif kind == "Launch" then
		if hud and hud.launch then
			self:_emphasise(hud.launch.scale, 0.9)
		end
	elseif kind == "NewBest" then
		self:_popup("NEW BEST", C.cyan, true)
	end
end

function UI:_vignette()
	for _, f in ipairs(self.vignette) do
		f.BackgroundTransparency = 0.1
		tween(f, 0.55, {BackgroundTransparency = 1}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end
end

function UI:_breakPip(index)
	local hud = self.hud
	local pip = hud and hud.pips[index]
	if not pip then
		return
	end
	local flash = frame(pip.f, {
		BackgroundTransparency = 0, BackgroundColor3 = C.red, Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	corner(flash, 2)
	local tw = tween(flash, 0.5, {Size = UDim2.new(1, 10, 1, 8), BackgroundTransparency = 1})
	tw.Completed:Connect(function()
		flash:Destroy()
	end)
end

function UI:_popup(str, color, badge)
	local hud = self.hud
	if not hud or not hud.panel.Parent then
		return
	end
	local s = math.max(0.01, self.scale)
	local panelPos = (hud.panel.AbsolutePosition - self.root.AbsolutePosition) / s
	local panelSize = hud.panel.AbsoluteSize / s
	local P = self.phone
	local active = 0
	for _, old in ipairs(hud.pops) do
		if old.Parent then
			active += 1
		end
	end
	local pop = frame(self.screen, {
		Name = "Popup", AutomaticSize = X, Size = UDim2.fromOffset(0, P and 20 or 26),
		Position = UDim2.fromOffset(panelPos.X + panelSize.X + 10, panelPos.Y + (P and 30 or 44) + active * (P and 22 or 28)),
		BackgroundTransparency = badge and 0.15 or 1, BackgroundColor3 = C.charcoal,
	})
	local lbl = label(pop, str, P and 13 or 16, F.display, color, {
		AutomaticSize = X, Size = UDim2.fromScale(0, 1), TextStrokeColor3 = C.charcoal, TextStrokeTransparency = badge and 1 or 0.5,
	})
	local st
	if badge then
		corner(pop, "full")
		st = stroke(pop, C.cyan, 1.5)
		pad(pop, 12, 12)
	end
	table.insert(hud.pops, 1, pop)
	while #hud.pops > 4 do
		local last = table.remove(hud.pops)
		if last.Parent then
			last:Destroy()
		end
	end
	local hold = badge and 2.2 or 0.45
	tween(pop, hold + 0.5, {Position = pop.Position - UDim2.fromOffset(0, P and 14 or 18)})
	task.delay(hold, function()
		if not pop.Parent then
			return
		end
		tween(lbl, 0.5, {TextTransparency = 1, TextStrokeTransparency = 1})
		if badge then
			tween(pop, 0.5, {BackgroundTransparency = 1})
			if st then
				tween(st, 0.5, {Transparency = 1})
			end
		end
		task.delay(0.55, function()
			if pop.Parent then
				pop:Destroy()
			end
		end)
	end)
end

---------------------------------------------------------------------------------------------
-- Results
---------------------------------------------------------------------------------------------
function UI:showResult(data)
	self.resultData = type(data) == "table" and data or {}
	self:_buildResult(true)
end

function UI:_buildResult(animate)
	self:_clear("Result")
	self:_scrim(true)
	local d = self.resultData or {}
	local P = self.phone
	local W = P and 320 or 420
	local col = frame(self.screen, {Name = "Results", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, P and 34 or 84, 0.5, 0)})
	local refs = {}
	local y = 0
	local headline, accent
	if d.tutorial then
		headline, accent = "TRAINING COMPLETE", C.cyan
	elseif string.upper(tostring(d.reason or "")) == "BUSTED" then
		headline, accent = "BUSTED", C.red
	else
		headline, accent = "CHASE ENDED", C.silver
	end
	frame(col, {BackgroundTransparency = 0, BackgroundColor3 = accent, Size = UDim2.fromOffset(P and 40 or 56, P and 3 or 4), Position = UDim2.fromOffset(0, y)})
	y += P and 12 or 16
	local hh = P and 34 or 50
	local head = label(col, headline, hh, F.display, C.silver, {Name = "Headline", TextScaled = true, Size = UDim2.new(1, 0, 0, hh), Position = UDim2.fromOffset(0, y)})
	new("UITextSizeConstraint", {MaxTextSize = hh, MinTextSize = 12}, head)
	y += hh + (P and 12 or 20)

	label(col, "DISTANCE", P and 10 or 11, F.label, C.muted, {Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, y)})
	y += P and 14 or 16
	local dh = P and 44 or 64
	local drow = frame(col, {Size = UDim2.new(1, 0, 0, dh), Position = UDim2.fromOffset(0, y)})
	list(drow, "x", 8, nil, VBOTTOM)
	refs.dist = label(drow, distNumber(d.distance), P and 40 or 60, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromOffset(0, dh), LayoutOrder = 1})
	label(drow, "MI", P and 14 or 18, F.display, C.muted, {AutomaticSize = X, Size = UDim2.fromOffset(0, P and 28 or 40), LayoutOrder = 2})
	y += dh + (P and 10 or 16)

	local cellW = W / 3
	local cells = {
		{"TIME", timeText(d.time)},
		{"CASH", "+" .. cashText(d.cash)},
		{"NEAR MISS", tostring(math.floor(num(d.nearMisses)))},
	}
	for i, cell in ipairs(cells) do
		local x = (i - 1) * cellW
		label(col, cell[1], P and 10 or 11, F.label, C.muted, {Size = UDim2.fromOffset(cellW, 14), Position = UDim2.fromOffset(x, y)})
		local v = label(col, cell[2], P and 16 or 21, F.display, i == 2 and C.cyan or C.silver, {Size = UDim2.fromOffset(cellW, P and 22 or 28), Position = UDim2.fromOffset(x, y + 16)})
		if i == 2 then
			refs.cash = v
		end
	end
	y += P and 44 or 54

	local brow = frame(col, {Size = UDim2.new(1, 0, 0, P and 24 or 28), Position = UDim2.fromOffset(0, y)})
	list(brow, "x", 10)
	label(brow, "BEST", P and 10 or 11, F.label, C.muted, {AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1})
	label(brow, distNumber(d.best) .. " MI", P and 13 or 16, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2})
	if d.newBest then
		local badge = frame(brow, {AutomaticSize = X, Size = UDim2.new(0, 0, 1, 0), BackgroundTransparency = 0.1, BackgroundColor3 = C.charcoal, LayoutOrder = 3})
		corner(badge, "full")
		stroke(badge, C.cyan, 1.5)
		pad(badge, 10, 10)
		label(badge, "NEW BEST", P and 10 or 11, F.display, C.cyan, {AutomaticSize = X, Size = UDim2.fromScale(0, 1)})
		refs.badge = badge
	end
	y += (P and 24 or 28) + (P and 14 or 22)

	local rh = math.max(P and 54 or 64, self.minT)
	local retry = self:_button(col, {
		name = "Retry", text = "RETRY", style = "primary", accent = true, textSize = P and 19 or 24, align = Enum.TextXAlignment.Left,
		inset = P and 26 or 34, size = UDim2.new(1, 0, 0, rh), pos = UDim2.fromOffset(0, y),
		onActivate = function()
			self:_call("start", false)
		end,
	})
	local chevPos = UDim2.new(1, -(P and 28 or 36), 0.5, 0)
	local chev = chevron(retry, "right", P and 22 or 26, P and 3 or 4, C.charcoal, chevPos)
	local spin = spinner(retry, P and 20 or 24, C.charcoal, chevPos)
	self:_registerStart(retry, chev, spin)
	y += rh + (P and 10 or 12)
	local sh = math.max(P and 44 or 50, self.minT)
	local half = (W - 10) / 2
	local garage = self:_button(col, {
		name = "Garage", text = "GARAGE", style = "secondary", textSize = P and 12 or 14,
		size = UDim2.fromOffset(half, sh), pos = UDim2.fromOffset(0, y),
		onActivate = function()
			self:_call("garage")
		end,
	})
	local menu = self:_button(col, {
		name = "Menu", text = "MENU", style = "secondary", textSize = P and 12 or 14,
		size = UDim2.fromOffset(half, sh), pos = UDim2.fromOffset(half + 10, y),
		onActivate = function()
			self:_call("menu")
		end,
	})
	y += sh
	col.Size = UDim2.fromOffset(W, y)

	retry.NextSelectionDown = garage
	retry.NextSelectionLeft, retry.NextSelectionRight = nil, nil
	linkH({garage, menu})
	garage.NextSelectionUp, menu.NextSelectionUp = retry, retry
	self.resultRefs = refs
	self.defaultButton = retry
	self:_applyStatus()
	self:_focusDefault()

	if animate then
		local start = os.clock()
		local dist, cash = num(d.distance), num(d.cash)
		if refs.badge then
			refs.badge.Visible = false
		end
		self.screenAnims.count = function(t)
			local k = math.clamp((t - start) / 0.9, 0, 1)
			local e = 1 - (1 - k) ^ 3
			self:_put(refs.dist, "Text", distNumber(dist * e))
			if refs.cash then
				self:_put(refs.cash, "Text", "+" .. cashText(cash * e))
			end
			if k >= 1 then
				if refs.badge and refs.badge.Parent then
					refs.badge.Visible = true
					local sc = new("UIScale", {Scale = 1.3}, refs.badge)
					tween(sc, 0.35, {Scale = 1}, Enum.EasingStyle.Back)
				end
				return false
			end
			return true
		end
	end
end

---------------------------------------------------------------------------------------------
-- Intro, subtitles, title cards
---------------------------------------------------------------------------------------------
function UI:showIntro()
	self:_buildIntro(true)
end

function UI:_skip()
	if self.mode ~= "Intro" or self.skipSent then
		return
	end
	self.skipSent = true
	self:_call("skip")
end

function UI:_buildIntro(fresh)
	self:_clear("Intro")
	self:_scrim(false)
	if fresh then
		self.skipSent = false
		self:_letterbox(true)
	else
		self:_letterbox(true, true)
	end
	local P = self.phone
	local h = math.max(P and 36 or 42, self.minT)
	local skip = self:_button(self.screen, {
		name = "Skip", style = "ghost", size = UDim2.fromOffset(120, h), radius = h // 2,
		anchor = Vector2.new(1, 0), pos = UDim2.new(1, -(P and 14 or 24), 0, P and 10 or 16),
		onActivate = function()
			self:_skip()
		end,
	})
	local content = frame(skip, {Name = "Content", Size = UDim2.fromScale(1, 1)})
	list(content, "x", 8, Enum.HorizontalAlignment.Center)
	local glyph = self:_glyphSlot(content, "skip", P and 20 or 24, {LayoutOrder = 1})
	label(content, "SKIP", P and 12 or 13, F.display, C.silver, {AutomaticSize = X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2})
	local function fit()
		local w = 36 + (P and 40 or 46)
		if glyph.Visible then
			w += glyph.AbsoluteSize.X / math.max(0.01, self.scale) + 8
		end
		skip.Size = UDim2.fromOffset(math.max(w, h), h)
	end
	table.insert(self.inputHooks, function()
		task.defer(fit)
	end)
	task.defer(fit)
	self.introRefs = {skip = skip}
	self.defaultButton = skip
	self:_focusDefault()
end

function UI:subtitle(text, speaker)
	local show = type(text) == "string" and text ~= ""
	if not show then
		self.subRoot.Visible = false
		return
	end
	local who = type(speaker) == "string" and speaker ~= "" and string.upper(speaker) or nil
	self.subWho.Visible = who ~= nil
	self.subSpeaker.Text = who or ""
	local changed = self.subLine.Text ~= text or not self.subRoot.Visible
	self.subLine.Text = text
	self.subRoot.Visible = true
	if changed then
		self.subLine.TextTransparency = 1
		tween(self.subLine, 0.2, {TextTransparency = 0})
	end
end

function UI:titleCard(title, sub, seconds)
	self.cardToken = (self.cardToken or 0) + 1
	local token = self.cardToken
	local hold = num(seconds) > 0 and num(seconds) or 2.2
	self.cardTitle.Text = title and tostring(title) or ""
	local hasSub = type(sub) == "string" and sub ~= ""
	self.cardSub.Text = hasSub and sub or ""
	self.cardSub.Visible = hasSub
	self.cardRoot.Visible = true
	self.cardTitle.TextTransparency, self.cardSub.TextTransparency, self.cardBar.BackgroundTransparency = 1, 1, 1
	self.cardTitle.TextStrokeTransparency, self.cardSub.TextStrokeTransparency = 1, 1
	local sc = self.cardRoot:FindFirstChildOfClass("UIScale") or new("UIScale", nil, self.cardRoot)
	sc.Scale = 0.96
	tween(sc, 0.5 + hold + 0.6, {Scale = 1.03}, Enum.EasingStyle.Linear)
	tween(self.cardTitle, 0.45, {TextTransparency = 0, TextStrokeTransparency = 0.7})
	tween(self.cardSub, 0.45, {TextTransparency = 0, TextStrokeTransparency = 0.6})
	tween(self.cardBar, 0.45, {BackgroundTransparency = 0})
	task.delay(0.45 + hold, function()
		if self.destroyed or self.cardToken ~= token then
			return
		end
		tween(self.cardTitle, 0.6, {TextTransparency = 1, TextStrokeTransparency = 1})
		tween(self.cardSub, 0.6, {TextTransparency = 1, TextStrokeTransparency = 1})
		tween(self.cardBar, 0.6, {BackgroundTransparency = 1})
		task.delay(0.6, function()
			if not self.destroyed and self.cardToken == token then
				self.cardRoot.Visible = false
			end
		end)
	end)
end

---------------------------------------------------------------------------------------------
-- Fade and notices
---------------------------------------------------------------------------------------------
function UI:fade(alpha, seconds)
	if self.fadeTween then
		self.fadeTween:Cancel()
	end
	local target = 1 - math.clamp(num(alpha), 0, 1)
	self.fadeTween = TweenService:Create(self.fadeFrame, TweenInfo.new(math.max(0, num(seconds)), Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), {BackgroundTransparency = target})
	self.fadeTween:Play()
	return self.fadeTween
end

function UI:notify(text)
	if self.destroyed then
		return
	end
	self.noticeToken = (self.noticeToken or 0) + 1
	local token = self.noticeToken
	self.toastLabel.Text = tostring(text or "")
	self:_restackOverlay()
	self.toast.Visible = true
	self.toastLabel.TextTransparency = 0
	self.toast.BackgroundTransparency = 0.06
	task.delay(2.6, function()
		if self.destroyed or token ~= self.noticeToken then
			return
		end
		tween(self.toastLabel, 0.3, {TextTransparency = 1})
		tween(self.toast, 0.3, {BackgroundTransparency = 1})
		task.delay(0.32, function()
			if not self.destroyed and token == self.noticeToken then
				self.toast.Visible = false
			end
		end)
	end)
end

---------------------------------------------------------------------------------------------
-- Teardown
---------------------------------------------------------------------------------------------
function UI:destroy()
	if self.destroyed then
		return
	end
	self:_releaseSteer()
	self.destroyed = true
	if self.mode == "Garage" then
		self:_call("preview", nil)
	end
	for _, c in ipairs(self.connections) do
		c:Disconnect()
	end
	for _, c in ipairs(self.screenConns) do
		c:Disconnect()
	end
	self.connections, self.screenConns = {}, {}
	self.anims, self.screenAnims, self.inputHooks = {}, {}, {}
	if self.fadeTween then
		self.fadeTween:Cancel()
	end
	local sel = GuiService.SelectedObject
	if sel and sel:IsDescendantOf(self.gui) then
		pcall(function()
			GuiService.SelectedObject = nil
		end)
	end
	self.gui:Destroy()
	self.backGui:Destroy()
	self.fadeGui:Destroy()
	self.blank:Destroy()
	self.cache = {}
	self.held = {}
end

return UI
