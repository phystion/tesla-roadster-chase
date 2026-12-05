--!strict
-- TutorialOverlay: the look of the first-time tutorial (driven by Controllers/TutorialController).
--   * FOCUS: a near-black dim (default 0.85) over the whole screen except ONE hole around the
--     target GuiObject(s): four dark TextButtons around the hole (they also swallow taps, so only
--     the target can be pressed) + a pulsing cyan ring and a soft glow. The hole follows the
--     target every frame (AbsolutePosition is one shared space for every ScreenGui).
--   * VIGNETTE: for 3D targets / driving: four soft gradient edges that never block input.
--   * CARD: a compact instruction (a few words + one small line) in a TOP BAND under the top HUD
--     row, clear of the HUD (cash, side column, POLICE / RADIO row, minimap, touch controls) and
--     of the hole (user: "put it in less invasive spot typically higher up"); a small bouncing
--     chevron sits by the hole pointing at it.
--   * METER (drive distance), NEXT button (Enter / A / tap), SKIP TUTORIAL (always visible: on PC
--     and tablets in the top-right corner, raised into Roblox's top bar level with the HUD row; on
--     phones and consoles under the top-right HUD unless the hole is there; gamepad L3; skips at
--     once, no "are you sure" panel since 2026-10-25, user: "remove the extra are you sure page for
--     skip tutorial"), a
--     small TOAST at the top that fades ("Nice!", "Tutorial gift +$x", "You're ready!").
-- Two ScreenGuis: RoadsterTutorialDim (DisplayOrder 60, edge to edge) and RoadsterTutorial
-- (61, CoreUISafeInsets). The crate reveal (70/71) draws above both.
-- API: TutorialOverlay.new(ui) -> o
--   o:focus(targets: {GuiObject}?, alpha?)   o:vignette(alpha)   o:text(title?, sub?)
--   o:meter(frac?, text?)   o:next(fn?)   o:onSkip(fn)   o:splash(title, sub?, seconds?, money?)
--   o:activate(fn?)   o:avoid(fn)   o:skip()   (presses SKIP)
--   o:setVisible(bool)   o:step(dt)   o:destroy()   o.skipButton / o.card / o.nextButton
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local ContextActionService = game:GetService("ContextActionService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, new = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.new

local TutorialOverlay = {}
TutorialOverlay.__index = TutorialOverlay

local DEFAULT_DIM = 0.85
local ZOOM_TIME = 0.55 -- s the lit spot takes to close in on its target (focus's `zoom`)
local RING = Color3.fromRGB(95, 227, 255)
-- the tutorial text's fixed spot: GUI px from the screen's top edge (phones / everything else)
local FIXED_Y_PHONE, FIXED_Y = 56, 70
-- The text card and the toast grow with the screen like the HUD (UIController's scale: 1280 x 720
-- = 1, 1080p ~1.4, 1440p ~1.9, 4K ~2.9, consoles x1.15; never below 1) and a step bigger on every
-- device (2026-10-25, user: "make tutorial text bigger, especially on bigger resolutions like
-- pc/console"). Only those two scale: the spotlight / pointer / SKIP maths stay in screen px.
local TEXT_BOOST = 1.1
local GOLD = Color3.fromRGB(255, 200, 70)

local function shown(g: GuiObject): boolean
	local node: Instance? = g
	while node do
		if node:IsA("GuiObject") then
			if not node.Visible then
				return false
			end
		elseif node:IsA("LayerCollector") then
			return (node :: any).Enabled and node:IsDescendantOf(Players.LocalPlayer)
		end
		node = node.Parent
	end
	return false
end
TutorialOverlay.shown = shown

local function blocker(parent: Instance, name: string): TextButton
	return new("TextButton", {
		Name = name, Text = "", AutoButtonColor = false, BorderSizePixel = 0, Selectable = false,
		BackgroundColor3 = C.black, BackgroundTransparency = 1, Size = UDim2.new(), Visible = false,
	}, parent)
end

local function edge(parent: Instance, rot: number, anchor: Vector2, pos: UDim2, size: UDim2): Frame
	local f = frame(parent, { BackgroundTransparency = 0, BackgroundColor3 = C.black, AnchorPoint = anchor, Position = pos, Size = size, Interactable = false })
	new("UIGradient", {
		Rotation = rot,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
	}, f)
	return f
end

function TutorialOverlay.new(ui: any): any
	local self = setmetatable({}, TutorialOverlay) :: any
	self.ui = ui
	local P = ui and ui.phone or false
	self.phone = P
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- dim layer ---------------------------------------------------------------------------
	local dimGui = new("ScreenGui", { Name = "RoadsterTutorialDim", ResetOnSpawn = false, DisplayOrder = 60, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, IgnoreGuiInset = true })
	dimGui.ScreenInsets = Enum.ScreenInsets.None
	local droot = frame(dimGui, { Name = "Root", Size = UDim2.fromScale(1, 1) })
	self.dimRoot = droot
	self.blocks = { blocker(droot, "Top"), blocker(droot, "Bottom"), blocker(droot, "Left"), blocker(droot, "Right") }
	local glow = frame(droot, { Name = "Glow", Visible = false, Interactable = false })
	corner(glow, 18)
	self.glowStroke = stroke(glow, RING, 10, 0.75)
	local ring = frame(droot, { Name = "Ring", Visible = false, Interactable = false })
	corner(ring, 12)
	self.ringStroke = stroke(ring, RING, 3, 0)
	self.glow, self.ring = glow, ring
	local vig = frame(droot, { Name = "Vignette", Size = UDim2.fromScale(1, 1), Interactable = false, Visible = false })
	edge(vig, 90, Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.26))
	edge(vig, -90, Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.26))
	edge(vig, 0, Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(0.2, 1))
	edge(vig, 180, Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.2, 1))
	self.vig = vig
	dimGui.Parent = playerGui
	self.dimGui = dimGui

	-- text / buttons layer ------------------------------------------------------------------
	local gui = new("ScreenGui", { Name = "RoadsterTutorial", ResetOnSpawn = false, DisplayOrder = 61, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local root = frame(gui, { Name = "Root", Size = UDim2.fromScale(1, 1) })
	self.root = root

	-- just text, no container (user 2026-10-23: "make it so the tutorial text notifications arent
	-- in a container -> they should never move down from where they are even if its covering other
	-- ui"): no panel, frame or outline, a heavy dark text stroke keeps it readable; ONE fixed spot
	-- at the top centre (FIXED_Y), never moved to dodge the HUD (step)
	local cardW = if P then 300 else 420
	self.maxW, self.minW, self.cardW = cardW, cardW, cardW
	local card = frame(root, {
		Name = "Card", Size = UDim2.fromOffset(cardW, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Visible = false,
	})
	UIKit.pad(card, 12, 12, if P then 2 else 4, if P then 4 else 6)
	UIKit.list(card, "y", if P then 2 else 3, Enum.HorizontalAlignment.Center)
	self.title = label(card, "", if P then 17 else 22, F.display, C.white, {
		Name = "Title", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 1,
	})
	new("UIStroke", { Color = C.black, Thickness = if P then 2.5 else 3, Transparency = 0 }, self.title)
	self.sub = label(card, "", if P then 14 else 17, F.body, Color3.fromRGB(214, 242, 250), {
		Name = "Sub", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 3,
	})
	new("UIStroke", { Color = C.black, Thickness = 2, Transparency = 0 }, self.sub)
	-- gamepad glyphs (console: the buttons to press, Roblox's own images)
	local glyphs = frame(card, { Name = "Pads", Size = UDim2.new(1, 0, 0, if P then 24 else 28), LayoutOrder = 2, Visible = false })
	UIKit.list(glyphs, "x", 8, Enum.HorizontalAlignment.Center)
	self.glyphRow = glyphs
	self.padKeys = {}
	-- meter (drive distance)
	local mh = if P then 6 else 8
	local track = frame(card, { Name = "Meter", BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.new(1, -20, 0, mh), LayoutOrder = 4, Visible = false })
	corner(track, "full")
	self.meterFill = frame(track, { BackgroundTransparency = 0, BackgroundColor3 = RING, Size = UDim2.fromScale(0, 1) })
	corner(self.meterFill, "full")
	self.meterTrack = track
	-- NEXT
	local nb = UIKit.button(card, {
		name = "TutorialNext", text = "NEXT", style = "primary", size = UDim2.fromOffset(if P then 100 else 120, if P then 34 else 36),
		textSize = if P then 13 else 15, onActivate = function()
			self:_fireNext()
		end,
	})
	nb.LayoutOrder = 5
	nb.Visible = false
	self.nextButton = nb
	self.card = card
	self.textScale = new("UIScale", { Scale = TEXT_BOOST }, card)

	-- pointer chevron from the card to the hole
	-- tap hint: the user's pointing hand (finger up-right) tapping the spotlit target
	local hand = new("ImageLabel", {
		Name = "TapHand", BackgroundTransparency = 1, Image = "", ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromOffset(if P then 44 else 56, if P then 44 else 56), AnchorPoint = Vector2.new(0.78, 0.08),
		Visible = false, Interactable = false, ZIndex = 5,
	}, root)
	self.hand = hand
	-- screen-edge marker toward an off-screen 3D target (the car behind you); never moves the camera
	local edgeArrow = new("ImageLabel", {
		Name = "EdgeArrow", BackgroundTransparency = 1, Image = "", ImageColor3 = RING, ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromOffset(if P then 40 else 50, if P then 40 else 50), AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false, Interactable = false, ZIndex = 6,
	}, root)
	self.edgeArrowImg = edgeArrow
	local ptr = frame(root, { Name = "Pointer", Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Interactable = false })
	UIKit.chevron(ptr, "down", 26, 4, RING) -- fallback until the user's arrow image loads
	local ptrImg = new("ImageLabel", {
		Name = "Img", BackgroundTransparency = 1, Image = "", ImageColor3 = RING, ScaleType = Enum.ScaleType.Fit,
		Size = UDim2.fromScale(1.2, 1.2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Interactable = false,
	}, ptr)
	self.ptrImg = ptrImg
	self.pointer = ptr

	-- SKIP TUTORIAL (phones 116 x 30 px, 11 pt since 2026-10-28, was 140 x 36, 12 pt; user: "why is skip
	-- tutorial so big on mobile", "Yes, shrink it"; the text is 90 px wide at 11 pt). Consoles: x the HUD's
	-- scale (UIController: ~1.6 on a 1080p TV), since 170 x 40 screen px read tiny next to a HUD drawn
	-- that much bigger (2026-10-28, user: "skip tutoral button way too small on console").
	local okTen, ten = pcall(function()
		return GuiService:IsTenFootInterface()
	end)
	local K = if okTen and ten and not P then math.max(1, tonumber(ui and ui.scale) or 1) else 1
	local sh = math.floor((if P then 30 else 40) * K)
	local skipW = if P then 116 else math.floor(170 * K)
	local skip = UIKit.button(root, {
		name = "SkipTutorial", text = "SKIP TUTORIAL", style = "secondary", -- near opaque: its own clean chip over the HUD
		 size = UDim2.fromOffset(skipW, sh),
		textSize = if P then 11 else math.floor(14 * K), radius = sh // 2, onActivate = function()
			self:_skip()
		end,
	})
	skip.AnchorPoint = Vector2.new(1, 0)
	skip:SetAttribute("Sfx", "back")
	self.skipFullW = skipW
	local skipPad = UIKit.padImage(skip, Enum.KeyCode.ButtonL3, sh - 10)
	skipPad.AnchorPoint = Vector2.new(1, 0.5)
	skipPad.Position = UDim2.new(0, -4, 0.5, 0)
	skipPad.Visible = false
	self.skipPad = skipPad
	self.skipButton = skip

	-- toast: a small top message that fades ("Nice!", "Tutorial gift +$2,000", "You're ready!")
	local toast = frame(root, {
		Name = "Toast", AnchorPoint = Vector2.new(0.5, 0), AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1, Visible = false, ZIndex = 10,
	})
	-- no container either: just the text with a heavy stroke (the old outline kept, disabled)
	self.toastStroke = stroke(toast, GOLD, 1.2, 1)
	self.toastStroke.Enabled = false
	UIKit.pad(toast, 14, 14, if P then 4 else 6, if P then 5 else 7)
	UIKit.list(toast, "x", 10, Enum.HorizontalAlignment.Center)
	self.toastTitle = label(toast, "", if P then 18 else 22, F.display, C.white, {
		Name = "Title", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 1, ZIndex = 11,
	})
	new("UIStroke", { Color = C.black, Thickness = if P then 2.5 else 3, Transparency = 0 }, self.toastTitle)
	self.toastSub = label(toast, "", if P then 14 else 17, F.body, GOLD, {
		Name = "Sub", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 3, ZIndex = 11,
	})
	new("UIStroke", { Color = C.black, Thickness = 2, Transparency = 0 }, self.toastSub)
	self.toast = toast
	self.toastScale = new("UIScale", { Scale = TEXT_BOOST }, toast)

	gui.Parent = playerGui
	self.gui = gui

	self.targets = nil
	self.pass = false
	self.want = 0 -- dim alpha wanted
	self.cur = 0
	self.shade = true -- the dim is drawn dark (focus's `shade`); false = unseen, it only keeps taps off the rest
	self.shadeCur = 0
	self.zoomKey = nil -- the target the lit spot is closing in on (focus's `zoom`)
	self.zoomT = 1 -- 0 .. 1: how far it has closed (1 = the hole is the target's own)
	self.vigWant, self.vigCur = 0, 0
	self.t = 0
	self.visible = true
	self:_bindKeys()
	return self
end

local keySeq = 0
function TutorialOverlay:_bindKeys()
	-- one action per overlay: the tutorial's and the crate hint's can exist at once
	keySeq += 1
	self.action = "RoadsterTutorialKeys" .. keySeq
	ContextActionService:BindActionAtPriority(self.action, function(_, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		if input.KeyCode == Enum.KeyCode.ButtonL3 and self.visible and self.skipButton.Visible then
			self:_skip()
			return Enum.ContextActionResult.Sink
		end
		if self.nextFn and self.visible and self.nextButton.Visible
			and (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.ButtonA) then
			self:_fireNext()
			return Enum.ContextActionResult.Sink
		end
		if self.activateFn and self.visible and input.KeyCode == Enum.KeyCode.ButtonA then
			self:_tap()
			task.spawn(self.activateFn)
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value + 80, Enum.KeyCode.Return, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonL3)
end

function TutorialOverlay:_fireNext()
	local fn = self.nextFn
	if fn then
		self:_tap()
		self.nextFn = nil
		self.nextButton.Visible = false
		task.spawn(fn)
	end
end

-- SKIP TUTORIAL pressed (button, gamepad L3): skips at once (no "are you sure" panel).
function TutorialOverlay:_skip()
	self:_tap()
	if self.skipFn then
		self.skipFn()
	end
end

function TutorialOverlay:onSkip(fn: () -> ())
	self.skipFn = fn
end

-- targets: a list of GuiObjects (their union is the hole) or nil (no hole: the dim covers all).
-- passThrough: the dim lets taps / clicks reach what is under it (driving on touch).
-- Tap sound (user: "for tapping use 5709815834"): o.sfx(name) is set by the controller; every
-- press of a spotlit button, NEXT, SKIP and the confirm buttons plays "tap".
function TutorialOverlay:_tap()
	if self.sfx then
		pcall(self.sfx, "tap")
	end
end

function TutorialOverlay:_watchTargets(targets: { any }?)
	local first = targets and targets[1]
	if first == self.watched then
		return
	end
	self.watched = first
	for _, c in self.tapConns or {} do
		c:Disconnect()
	end
	self.tapConns = {}
	for _, g in targets or {} do
		if typeof(g) == "Instance" and g:IsA("GuiButton") then
			table.insert(self.tapConns, g.Activated:Connect(function()
				self:_tap()
			end))
		end
	end
end

-- pointAt: what the tap hand and the arrow point at, when not the whole hole (2026-10-31: the tutorial's
-- quest claim lights the quest's row, the hand taps its claim button)
-- shade (default true): false = nothing dark is drawn (2026-11-20, user: "in tutorial dont make screen black except for the
-- initial enter vehicle button"); the hole still works as before: the rest of the screen takes no taps unless passThrough, and
-- the pointer and the tap hand show by `alpha` as they did.
-- zoom (2026-11-23, user: "in tutorial changing view have it make screen dark and then have the non darked spot like scale into the
-- view part, same for radio and the on button and then police too"): true = when this target is first lit, the lit spot starts
-- as the whole screen and closes in on the target over ZOOM_TIME (the dark coming in round it), then stays on it. Asked for again
-- with the same first target it does nothing more; another target (or none) starts it again.
function TutorialOverlay:focus(targets: { any }?, alpha: number?, passThrough: boolean?, pointAt: GuiObject?, shade: boolean?, zoom: boolean?)
	self:_watchTargets(targets)
	self.targets = targets
	self.pointAt = pointAt
	self.shade = shade ~= false
	local key = if zoom == true and targets then targets[1] else nil
	if key ~= self.zoomKey then
		self.zoomKey = key
		self.zoomT = if key then 0 else 1
	end
	self.want = if targets ~= nil then (alpha or DEFAULT_DIM) else 0
	if self.pass ~= (passThrough == true) then
		self.pass = passThrough == true
		for _, b in self.blocks do
			b.Interactable = not self.pass
		end
	end
end

function TutorialOverlay:tapImage(image: string)
	self.hand.Image = image
end

-- dir: screen direction (x right, y down) toward an off-screen target, or nil to hide.
-- image: a triangle pointing DOWN at Rotation 0.
function TutorialOverlay:edgeArrow(dir: Vector2?, image: string?)
	self.edgeDir = dir
	if image then
		self.edgeArrowImg.Image = image
	end
end

-- The one arrow image used everywhere (spotlight pointer + edge marker): a triangle pointing DOWN.
function TutorialOverlay:arrowImage(image: string)
	self.ptrImg.Image = image
	self.edgeArrowImg.Image = image
end

-- Gamepad A presses the spotlit thing through fn (HUD buttons are not gamepad-selectable).
function TutorialOverlay:activate(fn: (() -> ())?)
	self.activateFn = fn
end

function TutorialOverlay:clearFocus()
	self.targets = nil
	self.pointAt = nil
	self.want = 0
	self.zoomKey, self.zoomT = nil, 1
end

function TutorialOverlay:vignette(alpha: number?)
	self.vigWant = alpha or 0
end

local function sameKeys(a: { Enum.KeyCode }, b: { Enum.KeyCode }): boolean
	if #a ~= #b then
		return false
	end
	for i, k in a do
		if b[i] ~= k then
			return false
		end
	end
	return true
end

-- pads: gamepad KeyCodes shown as Roblox's button images under the title (console only).
function TutorialOverlay:text(title: string?, sub: string?, pads: { Enum.KeyCode }?)
	local want = if self.ui and self.ui.input == "Gamepad" and pads then pads else {}
	if not sameKeys(want, self.padKeys) then
		self.padKeys = want
		for _, c in self.glyphRow:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		for i, kc in want do
			UIKit.padImage(self.glyphRow, kc, if self.phone then 22 else 26, i)
		end
	end
	self.glyphRow.Visible = #want > 0
	self.title.Text = title or ""
	self.sub.Text = sub or ""
	self.sub.Visible = sub ~= nil and sub ~= ""
	self.card.Visible = (title ~= nil and title ~= "") or self.sub.Visible
end

function TutorialOverlay:meter(frac: number?, _text: string?)
	self.meterTrack.Visible = frac ~= nil
	if frac then
		self.meterFill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
	end
end

function TutorialOverlay:next(fn: (() -> ())?)
	self.nextFn = fn
	self.nextButton.Visible = fn ~= nil
	if not fn and GuiService.SelectedObject == self.nextButton then
		pcall(function()
			GuiService.SelectedObject = nil
		end)
	end
	if fn and self.ui and self.ui.input == "Gamepad" then
		pcall(function()
			GuiService.SelectedObject = self.nextButton
		end)
	end
end

-- A small top message that fades out. money: shows "+<cash icon> amount" in gold after the title.
function TutorialOverlay:splash(title: string, sub: string?, seconds: number?, money: number?)
	local t = self.toast
	self.toastTitle.Text = title
	self.toastSub.Text = sub or ""
	self.toastSub.Visible = sub ~= nil and sub ~= ""
	local old = t:FindFirstChild("Money")
	if old then
		old:Destroy()
	end
	if money then
		local okIcons, ShopIcons = pcall(require, script.Parent:WaitForChild("ShopIcons") :: any)
		if okIcons and ShopIcons and ShopIcons.money then
			local row = ShopIcons.money(t, money, if self.phone then 15 else 18, GOLD, "+")
			row.LayoutOrder = 2
		end
	end
	t.Visible = true
	t.BackgroundTransparency = 1
	for _, d in t:GetDescendants() do
		if d:IsA("TextLabel") then
			d.TextTransparency = 0
		elseif d:IsA("Frame") and d:GetAttribute("Icon") then
			d.BackgroundTransparency = 0
		end
	end
	self.toastToken = (self.toastToken or 0) + 1
	local token = self.toastToken
	task.delay(seconds or 1.6, function()
		if self.toastToken ~= token or not t.Parent then
			return
		end
		UIKit.tween(t, 0.4, { BackgroundTransparency = 1 })
		UIKit.tween(self.toastStroke, 0.4, { Transparency = 1 })
		for _, d in t:GetDescendants() do
			if d:IsA("TextLabel") then
				UIKit.tween(d, 0.4, { TextTransparency = 1 })
			elseif d:IsA("GuiObject") and d.BackgroundTransparency < 1 then
				UIKit.tween(d, 0.4, { BackgroundTransparency = 1 })
			end
		end
		task.delay(0.42, function()
			if self.toastToken == token and t.Parent then
				t.Visible = false
			end
		end)
	end)
end

function TutorialOverlay:setVisible(on: boolean)
	self.visible = on
	self.dimGui.Enabled = on
	self.gui.Enabled = on
end

-- A target inside a ScrollingFrame (the shop's tab strip) is scrolled into view first, and its
-- rect is clipped to the frame's window.
local function inView(g: GuiObject): (Vector2, Vector2)
	local p, s = g.AbsolutePosition, g.AbsoluteSize
	local lo, hi = p, p + s
	local node = g.Parent
	while node and not node:IsA("LayerCollector") do
		if node:IsA("ScrollingFrame") then
			local wp, ws = node.AbsolutePosition, node.AbsoluteWindowSize
			local dx = if lo.X < wp.X then lo.X - wp.X - 8 elseif hi.X > wp.X + ws.X then hi.X - (wp.X + ws.X) + 8 else 0
			local dy = if lo.Y < wp.Y then lo.Y - wp.Y - 8 elseif hi.Y > wp.Y + ws.Y then hi.Y - (wp.Y + ws.Y) + 8 else 0
			if dx ~= 0 or dy ~= 0 then
				-- half the distance per frame: converges whatever the canvas / screen scale
				node.CanvasPosition = node.CanvasPosition + Vector2.new(dx, dy) * 0.5
			end
			lo = Vector2.new(math.max(lo.X, wp.X), math.max(lo.Y, wp.Y))
			hi = Vector2.new(math.min(hi.X, wp.X + ws.X), math.min(hi.Y, wp.Y + ws.Y))
		end
		node = node.Parent
	end
	return lo, hi
end

local function rectOf(list: { any }?): (Vector2?, Vector2?)
	if not list then
		return nil, nil
	end
	local lo, hi
	for _, g in list do
		if typeof(g) == "Instance" and g:IsA("GuiObject") and shown(g) then
			local a, b = inView(g)
			if b.X - a.X > 2 and b.Y - a.Y > 2 then
				lo = if lo then Vector2.new(math.min(lo.X, a.X), math.min(lo.Y, a.Y)) else a
				hi = if hi then Vector2.new(math.max(hi.X, b.X), math.max(hi.Y, b.Y)) else b
			end
		end
	end
	return lo, hi
end

local function overlaps(aLo: Vector2, aHi: Vector2, bLo: Vector2, bHi: Vector2): boolean
	return aLo.X < bHi.X and bLo.X < aHi.X and aLo.Y < bHi.Y and bLo.Y < aHi.Y
end

-- The HUD the card must not cover: avoidFn() -> { GuiObject } (the controller passes the HUD's
-- cash, side column, top-right row, minimap, gauges, touch controls). Refreshed 5x a second.
function TutorialOverlay:avoid(fn: (() -> { any })?)
	self.avoidFn = fn
	self.avoidAt = 0
end

function TutorialOverlay:_avoidRects(): { { Vector2 } }
	if not self.avoidFn then
		return {}
	end
	if os.clock() - (self.avoidAt or 0) > 0.2 then
		self.avoidAt = os.clock()
		local rects = {}
		local ok, list = pcall(self.avoidFn)
		if ok and type(list) == "table" then
			for _, g in list do
				if typeof(g) == "Instance" and g:IsA("GuiObject") and shown(g) and g.AbsoluteSize.X > 0 then
					table.insert(rects, { g.AbsolutePosition, g.AbsolutePosition + g.AbsoluteSize })
				end
			end
		end
		self.avoidCache = rects
	end
	return self.avoidCache or {}
end

-- The free horizontal span (root space) between the HUD rects (and extras, root space) that
-- cross the band y0..y1, around x = cx; nil when a rect covers cx itself.
function TutorialOverlay:_span(y0: number, y1: number, cx: number, origin: Vector2, extras: { { Vector2 } }): (number?, number)
	local margin = if self.phone then 8 else 14
	local gap = if self.phone then 6 else 10
	local l, r = margin, self.root.AbsoluteSize.X - margin
	local function test(lo: Vector2, hi: Vector2): boolean
		if lo.Y < y1 + gap and hi.Y > y0 - gap then
			if lo.X <= cx and hi.X >= cx then
				return false
			elseif hi.X < cx then
				l = math.max(l, hi.X + gap)
			else
				r = math.min(r, lo.X - gap)
			end
		end
		return true
	end
	for _, rc in self:_avoidRects() do
		if not test(rc[1] - origin, rc[2] - origin) then
			return nil, 0
		end
	end
	for _, rc in extras do
		if not test(rc[1], rc[2]) then
			return nil, 0
		end
	end
	return l, r
end

-- The highest band (from the top) where a box of height h fits between everything to avoid,
-- centred as near the middle as it can; returns (x centre, y top, width) or nil.
function TutorialOverlay:_band(h: number, origin: Vector2, extras: { { Vector2 } }): (number?, number, number)
	-- ALWAYS centred on the SCREEN (user: "why is it off centered"): the root sits inside the safe
	-- insets, which can be uneven, so the centre comes from the edge-to-edge dim layer. When the
	-- centred spot meets the HUD it narrows symmetrically (down to minW), then moves DOWN, never
	-- sideways.
	local rSize = self.root.AbsoluteSize
	local scr = self.dimRoot.AbsolutePosition.X + self.dimRoot.AbsoluteSize.X / 2
	local cx = scr - origin.X
	local margin = if self.phone then 6 else 10
	local y = margin
	while y < rSize.Y * 0.7 do
		local l, r = self:_span(y, y + h, cx, origin, extras)
		if l then
			local w = math.min(self.maxW, 2 * math.min(cx - l, r - cx))
			if w >= self.minW then
				return cx, y, w
			end
		end
		y += 6
	end
	return cx, margin, self.maxW
end

function TutorialOverlay:_skipWidth(w: number)
	w = math.floor(w)
	if self.skipW ~= w then
		self.skipW = w
		local sb = self.skipButton
		sb.Size = UDim2.fromOffset(w, sb.Size.Y.Offset)
		local lab = sb:FindFirstChild("Label")
		if lab and lab:IsA("TextLabel") then
			lab.Text = if w < self.skipFullW then "SKIP" else "SKIP TUTORIAL"
		end
	end
end

-- The HUD's top-right button row (POLICE / RADIO / EXIT / CAMERA): on PC and tablets SKIP sits level
-- with it, in the top-right corner, and never over it.
function TutorialOverlay:topRow(fn: (() -> { any })?)
	self.topRowFn = fn
end

function TutorialOverlay:_width(w: number)
	w = math.floor(w)
	if self.cardW ~= w then
		self.cardW = w
		self.card.Size = UDim2.fromOffset(w, 0)
	end
end

-- The hole's rect on screen (absolute space) or nil.
function TutorialOverlay:holeRect(): (Vector2?, Vector2?)
	return rectOf(self.targets)
end

function TutorialOverlay:step(dt: number)
	if not self.visible then
		return
	end
	self.t += dt
	local ts = math.max(1, tonumber(self.ui and self.ui.scale) or 1) * TEXT_BOOST
	if self.textScale.Scale ~= ts then
		self.textScale.Scale = ts
		self.toastScale.Scale = ts
	end
	local lo, hi = rectOf(self.targets)
	-- no visible target (HUD hidden, not built yet): never black out the whole screen
	local want = if lo then self.want else 0
	local k = math.min(1, dt * 8)
	self.cur += (want - self.cur) * k
	self.shadeCur += ((if self.shade then want else 0) - self.shadeCur) * k -- what is drawn; `cur` still says whether the blocks are up
	self.vigCur += (self.vigWant - self.vigCur) * math.min(1, dt * 5)
	local dimT = 1 - self.shadeCur
	local P = self.phone

	-- hole ------------------------------------------------------------------------------------
	local dOrigin = self.dimRoot.AbsolutePosition
	local dSize = self.dimRoot.AbsoluteSize
	local padPx = if P then 8 else 10
	local top, bottom, left, right = self.blocks[1], self.blocks[2], self.blocks[3], self.blocks[4]
	local dimOn = self.cur > 0.02
	if lo and hi then
		-- whole pixels, so the four blocks meet without a hairline seam
		local a0 = lo - dOrigin - Vector2.new(padPx, padPx)
		local b0 = hi - dOrigin + Vector2.new(padPx, padPx)
		local a = Vector2.new(math.floor(a0.X), math.floor(a0.Y))
		local b = Vector2.new(math.ceil(b0.X), math.ceil(b0.Y))
		if self.zoomT < 1 then
			-- the lit spot closing in from the whole screen onto the target (focus's `zoom`), easing out
			self.zoomT = math.min(1, self.zoomT + dt / ZOOM_TIME)
			local e = 1 - (1 - self.zoomT) ^ 3
			a = Vector2.new(math.floor(a.X * e), math.floor(a.Y * e))
			b = Vector2.new(math.ceil(dSize.X + (b.X - dSize.X) * e), math.ceil(dSize.Y + (b.Y - dSize.Y) * e))
		end
		top.Position, top.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(dSize.X, math.max(0, a.Y))
		bottom.Position, bottom.Size = UDim2.fromOffset(0, b.Y), UDim2.fromOffset(dSize.X, math.max(0, dSize.Y - b.Y))
		left.Position, left.Size = UDim2.fromOffset(0, a.Y), UDim2.fromOffset(math.max(0, a.X), b.Y - a.Y)
		right.Position, right.Size = UDim2.fromOffset(b.X, a.Y), UDim2.fromOffset(math.max(0, dSize.X - b.X), b.Y - a.Y)
		for _, f in self.blocks do
			f.Visible = dimOn
			f.BackgroundTransparency = dimT
		end
		local pulse = 0.5 + 0.5 * math.sin(self.t * 5)
		-- no outline around the hole (user: "remove the neon stroke when you have the dark
		-- background highlight button"): just the dark dim and the hole
		self.ring.Visible, self.glow.Visible = false, false
		self.ring.Position, self.ring.Size = UDim2.fromOffset(a.X, a.Y), UDim2.fromOffset(b.X - a.X, b.Y - a.Y)
		local g = 4 + pulse * 4
		self.glow.Position, self.glow.Size = UDim2.fromOffset(a.X - g, a.Y - g), UDim2.fromOffset(b.X - a.X + g * 2, b.Y - a.Y + g * 2)
		self.glowStroke.Transparency = 0.55 + 0.3 * (1 - pulse)
		self.ringStroke.Transparency = 0.15 * (1 - pulse)
	else
		top.Position, top.Size = UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1)
		top.Visible = dimOn
		top.BackgroundTransparency = dimT
		bottom.Visible, left.Visible, right.Visible = false, false, false
		self.ring.Visible, self.glow.Visible = false, false
	end
	self.vig.Visible = self.vigCur > 0.02
	for _, e in self.vig:GetChildren() do
		if e:IsA("Frame") then
			e.BackgroundTransparency = 1 - self.vigCur
		end
	end

	-- card + toast: a top band clear of the HUD and the hole; a small chevron points at the hole
	local rOrigin = self.root.AbsolutePosition
	local rSize = self.root.AbsoluteSize
	local card = self.card
	local cs = card.AbsoluteSize
	local margin = if P then 8 else 14
	local ptr = self.pointer
	local extras: { { Vector2 } } = {}
	if lo and hi then
		local pad = Vector2.new(14, 14)
		table.insert(extras, { lo - rOrigin - pad, hi - rOrigin + pad })
	end

	-- SKIP: in the top-right corner on every device: on PC and tablets raised into Roblox's top bar,
	-- level with the top-right HUD row; on phones and consoles under that HUD (the rules below).
	local sb = self.skipButton
	self.skipPad.Visible = self.ui ~= nil and self.ui.input == "Gamepad"
	do
		local gap = if P then 8 else 10
		local h = sb.AbsoluteSize.Y
		local rowLo, rowHi
		if self.topRowFn then
			local ok, list = pcall(self.topRowFn)
			if ok and type(list) == "table" then
				for _, g in list do
					if typeof(g) == "Instance" and g:IsA("GuiObject") and shown(g) and g.AbsoluteSize.X > 0 then
						local a, b = g.AbsolutePosition - rOrigin, g.AbsolutePosition + g.AbsoluteSize - rOrigin
						rowLo = if rowLo then Vector2.new(math.min(rowLo.X, a.X), math.min(rowLo.Y, a.Y)) else a
						rowHi = if rowHi then Vector2.new(math.max(rowHi.X, b.X), math.max(rowHi.Y, b.Y)) else b
					end
				end
			end
		end
		local placed = false
		-- PC and tablets, the devices with Roblox's leaderboard in the top-right corner (2026-10-28, user:
		-- "put skip cutscene and skip tutorial at that level for leaderboard devices so tablet and pc",
		-- "we still need to make sure its not within the leaderboard", then "keep it on right side"):
		-- right-aligned with the right safe edge, raised up level with the POLICE / RADIO / EXIT / CAMERA
		-- row into Roblox's top-bar band, and never lower than 2 px under the band's bottom edge (this
		-- root's top): Roblox's leaderboard starts 4 px under it, so it never covers SKIP. Where the row
		-- reaches below the band (big screens) SKIP stays in the band. It sits over the top of the
		-- minimap (dimmed while the tutorial runs), never over the row, the spotlit target or Roblox's
		-- own top-bar buttons; otherwise the phone rule below. The pointer moves to the hole's left side
		-- when SKIP holds its right-side spot (the pointer code below). History: 2026-10-23 a chip in the
		-- band moved right into this corner (user: "move skip tutorial to the right theres space still");
		-- 10-28 ~14:35Z under the minimap on every device (user: "since top right its hard to see or gets
		-- covered in the aniamtion").
		local listDevice = self.ui ~= nil and self.ui.listDevice ~= nil and self.ui:listDevice()
		if listDevice and rowLo and rowHi then
			local w = self.skipFullW
			local right = rSize.X - margin
			local screenTop = self.dimRoot.AbsolutePosition.Y - rOrigin.Y
			local y = math.clamp((rowLo.Y + rowHi.Y) / 2 - h / 2, screenTop + 2, math.max(screenTop + 2, 2 - h))
			local sLo, sHi = Vector2.new(right - w, y), Vector2.new(right, y + h)
			local free = not overlaps(sLo, sHi, rowLo, rowHi)
				and not (lo ~= nil and hi ~= nil and overlaps(sLo, sHi, lo - rOrigin, hi - rOrigin))
			local okT, tb = pcall(function()
				return GuiService.TopbarInset
			end)
			if free and okT and typeof(tb) == "Rect" and tb.Width > 0 then
				local aLo, aHi = sLo + rOrigin, sHi + rOrigin
				local d = self.dimRoot.AbsolutePosition
				if aLo.Y < d.Y + tb.Max.Y and aHi.Y > d.Y + tb.Min.Y and (aLo.X < d.X + tb.Min.X or aHi.X > d.X + tb.Max.X) then
					free = false
				end
			end
			if free then
				self:_skipWidth(w)
				sb.Position = UDim2.fromOffset(right, y)
				placed = true
			end
		end
		-- Phones and consoles (and PC / tablets when the row spot is taken), where phones have had it since
		-- 2026-10-23 (on every device 10-28, user: "we do need to move skip tutorial like it is on mobile"),
		-- from the real rects every frame (devices, resizes, on foot / driving): right-aligned with the
		-- right safe edge, at the first free spot going down, below every HUD rect it would cover (`avoid`
		-- list: the top-right row, the minimap, the side columns) and below the spotlit target. Roblox's leaderboard
		-- is on in the tutorial too since 2026-10-29 (MenuController: PC / tablets, where SKIP takes the band spot
		-- above). Drawn above the dim and the HUD (DisplayOrder 61 > dim
		-- 60 > HUD 50).
		if not placed then
			self:_skipWidth(self.skipFullW)
			local w = self.skipFullW
			local safeRight = rSize.X - margin
			local y = margin
			for _ = 1, 10 do
				local sLo, sHi = Vector2.new(safeRight - w, y), Vector2.new(safeRight, y + h)
				local below: number? = nil
				for _, rc in self:_avoidRects() do
					local a2, b2 = rc[1] - rOrigin, rc[2] - rOrigin
					if overlaps(sLo, sHi, a2, b2) then
						below = math.max(below or 0, b2.Y)
					end
				end
				if lo ~= nil and hi ~= nil and overlaps(sLo, sHi, lo - rOrigin, hi - rOrigin) then
					below = math.max(below or 0, (hi - rOrigin).Y)
				end
				if not below then
					break
				end
				y = below + gap
			end
			y = math.min(y, rSize.Y - margin - h)
			sb.Position = UDim2.fromOffset(safeRight, y)
		end
		local sLo = sb.AbsolutePosition - rOrigin
		table.insert(extras, { sLo - Vector2.new(4, 4), sLo + sb.AbsoluteSize + Vector2.new(4, 4) })
	end
	-- ONE fixed spot for the text (user: "they should never move down from where they are even if
	-- its covering other ui"): the screen's top centre, FIXED_Y GUI px from the screen's top edge on
	-- every device; the toast takes the same spot (just under the text when both show)
	local _ = cs
	local fx = self.dimRoot.AbsolutePosition.X + self.dimRoot.AbsoluteSize.X / 2 - rOrigin.X
	local fy = self.dimRoot.AbsolutePosition.Y - rOrigin.Y + (if P then FIXED_Y_PHONE else FIXED_Y)
	-- tablets: the POLICE picker sits further left there, clear of Roblox's leaderboard (Hud.applyListClear,
	-- 2026-11-01; user: "Adjust tutorial too for tablet if needed"), so its NORMAL card comes under the text:
	-- while the text would cover the spotlit target it slides sideways (never down) just clear of it
	if card.Visible and lo and hi and self.ui ~= nil and self.ui.tablet then
		local k = card.AbsoluteSize.X / math.max(1, card.Size.X.Offset)
		local tw = 0
		for _, c in card:GetChildren() do
			if c:IsA("TextLabel") and c.Visible then
				tw = math.max(tw, c.TextBounds.X)
			end
		end
		tw = tw * k
		local cy0, cy1 = card.AbsolutePosition.Y - rOrigin.Y, card.AbsolutePosition.Y - rOrigin.Y + card.AbsoluteSize.Y
		local hLo, hHi = lo - rOrigin, hi - rOrigin
		local gap = 12
		if tw > 0 and hLo.Y < cy1 and hHi.Y > cy0 and hLo.X < fx + tw / 2 + gap and hHi.X > fx - tw / 2 - gap then
			fx = if (hLo.X + hHi.X) / 2 >= fx then hLo.X - gap - tw / 2 else hHi.X + gap + tw / 2
			fx = math.clamp(fx, margin + tw / 2, math.max(margin + tw / 2, rSize.X - margin - tw / 2))
		end
	end
	if card.Visible then
		self:_width(self.maxW)
		card.Position = UDim2.fromOffset(fx, fy)
		local cLo = card.AbsolutePosition - rOrigin
		table.insert(extras, { cLo, cLo + card.AbsoluteSize })
	end
	if self.toast.Visible then
		self.toast.Position = UDim2.fromOffset(fx, if card.Visible then fy + card.AbsoluteSize.Y + 4 else fy)
	end
	-- the edge marker: on the screen border in the target's direction, bobbing outward
	local ea = self.edgeArrowImg
	if self.edgeDir and self.edgeDir.Magnitude > 0.01 and ea.Image ~= "" and not (lo and hi) then
		local d = self.edgeDir.Unit
		local half = rSize / 2 - Vector2.new(48, 48)
		local k = math.min(half.X / math.max(1e-3, math.abs(d.X)), half.Y / math.max(1e-3, math.abs(d.Y)))
		-- keep clear of the HUD on every device (cash, side column, steer / pedals / gauges, the
		-- top-right row, minimap, SKIP, the card): slide inward along the same ray until the arrow's
		-- box touches none of them, so it still points the right way
		local blocks: { { Vector2 } } = {}
		for _, rc in self:_avoidRects() do
			table.insert(blocks, { rc[1] - rOrigin, rc[2] - rOrigin })
		end
		for _, g in { self.skipButton, card } do
			if g.Visible then
				local gLo = g.AbsolutePosition - rOrigin
				table.insert(blocks, { gLo, gLo + g.AbsoluteSize })
			end
		end
		local hs = ea.AbsoluteSize / 2 + Vector2.new(6, 6)
		local dist = k
		while dist > 40 do
			local q = rSize / 2 + d * dist
			local hit = false
			for _, b in blocks do
				if overlaps(q - hs, q + hs, b[1], b[2]) then
					hit = true
					break
				end
			end
			if not hit then
				break
			end
			dist -= 8
		end
		local p = rSize / 2 + d * (dist + math.sin(self.t * 6) * 4)
		ea.Position = UDim2.fromOffset(p.X, p.Y)
		ea.Rotation = math.deg(math.atan2(d.Y, d.X)) - 90
		ea.Visible = true
	else
		ea.Visible = false
	end

	-- what the hand and the arrow point at: pointAt's rect inside the hole when given, else the hole
	local pLo, pHi = lo, hi
	if lo and self.pointAt then
		local a2, b2 = rectOf({ self.pointAt })
		if a2 and b2 then
			pLo, pHi = a2, b2
		end
	end
	-- the tap hand on press steps (a dim hole), fingertip on the target, a small tapping motion
	local hand = self.hand
	-- (no IsLoaded gate: an image that is never shown never loads)
	-- touch only (PC / console show the key or the pad glyph in the card instead)
	if pLo and pHi and self.want > 0.05 and hand.Image ~= "" and self.ui ~= nil and self.ui.input == "Touch" then
		local a, b = pLo - rOrigin, pHi - rOrigin
		local c = (a + b) / 2
		local tap = (math.sin(self.t * 5) + 1) * 0.5 -- 0..1
		local off = Vector2.new(6, 10) + Vector2.new(-1, 1) * tap * 8
		hand.Position = UDim2.fromOffset(c.X + off.X, c.Y + off.Y)
		hand.Visible = true
	else
		hand.Visible = false
	end
	if lo and hi then
		local a, b = lo - rOrigin, hi - rOrigin
		local bob = math.sin(self.t * 6) * 4
		-- the spot right of the hole is SKIP's when the hole is CAMERA on PC / tablets (SKIP sits in the
		-- top-right corner): the pointer goes left of the hole then, so it never covers SKIP
		local kLo = sb.AbsolutePosition - rOrigin
		local rightFree = b.X < rSize.X - 44
			and not (sb.Visible and overlaps(Vector2.new(b.X, a.Y), Vector2.new(b.X + 44, b.Y), kLo, kLo + sb.AbsoluteSize))
		if a.Y > 44 then
			ptr.Rotation = 0 -- above the hole, pointing down at it (over pointAt when there is one)
			local px = if pLo and pHi and self.pointAt then (pLo.X + pHi.X) / 2 - rOrigin.X else (a.X + b.X) / 2
			ptr.Position = UDim2.fromOffset(px, a.Y - 22 + bob)
		elseif rightFree then
			-- no room above (top-row buttons): beside it on the right, pointing left; below would sit
			-- on the tap hand
			ptr.Rotation = 90
			ptr.Position = UDim2.fromOffset(b.X + 22 + bob, (a.Y + b.Y) / 2)
		else
			ptr.Rotation = -90
			ptr.Position = UDim2.fromOffset(a.X - 22 - bob, (a.Y + b.Y) / 2)
		end
		ptr.Visible = true
		-- ONE arrow (user: "dont add 2 arrows"): the image once loaded, else the drawn chevron
		local useImg = self.ptrImg.Image ~= "" and self.ptrImg.IsLoaded
		for _, c in ptr:GetChildren() do
			if c ~= self.ptrImg and c:IsA("GuiObject") then
				c.Visible = not useImg
			end
		end
	else
		ptr.Visible = false
	end

end

function TutorialOverlay:destroy()
	pcall(function()
		ContextActionService:UnbindAction(self.action)
	end)
	for _, c in self.tapConns or {} do
		c:Disconnect()
	end
	self.dimGui:Destroy()
	self.gui:Destroy()
end

-- public names (the controller's Studio test hook uses them)
TutorialOverlay.skip = TutorialOverlay._skip
TutorialOverlay.fireNext = TutorialOverlay._fireNext

return TutorialOverlay
