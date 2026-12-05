--!strict
-- SkydiveHud (SKYDIVE 2026-11-22, contract V; REWORKED: SKYDIVE 2 2026-11-23, contract V2 item 4: "you cant first off tell how
-- to do it"; SKYDIVE 3 2026-11-26, contract V3 (report reports/V3_C.md): no ascent, the ring count against the quest's
-- need, nothing on screen during the film or while the car is owed): the skydive in the fewest words and the glyphs of the
-- device in use. Reads Controllers/SkydiveController.state() and the player attributes SkyArm / SkyIntro / SkyCar each frame.
--   * ON A LAUNCH PAD (attribute SkyArm = the server time the arming began): a ring of ticks filling over Launch.Arm.Time.
--     Armed without a parachute (the server's "offer"): THE PAD'S CARD: PARACHUTE, its price, BUY (the key E, gamepad X, a
--     tap): SkydiveController.buy() -> the server buys it and starts the intro (not enough cash: the game's own notice).
--   * THE FILM (attribute SkyIntro, Controllers/SkydiveIntroController): nothing of this HUD at all, the pad's ring too.
--   * THE DIVE: one pill: the height over the sea (the game's metre) and the RINGS against the quest's need ("7 / 10" beside
--     a ring glyph; the glyph filled and both cyan once the need is reached: SkydiveConfig.Mission.Need, or the server's
--     `need`); THE CONTROLS as the device's glyphs (keyboard: W over A S D; gamepad: the left stick's image; touch: a stick
--     glyph, shown on the first dive only), the first dive ever with a word at each side (free fall: DIVE / FLARE / TRACK;
--     canopy: SPEED / BRAKE / TURN); THE SWITCH: one round button (touch: over Roblox's own jump button, which does nothing
--     in a dive, at least its size: re-aligned twice a second; keyboard / gamepad: its key or pad button drawn on it)
--     reading OPEN in free fall and CUT under the canopy, dimmed while it would do nothing (the cooldown, the cut-away's
--     floor); THE TARGET: on the islet's bull's-eye while it is on screen, an arrow at the screen's edge when it is not,
--     with its distance (the camera is never turned to it).
--   * The end readout (the metres from the bull's-eye, the score, a crown on a new best) only after an islet landing that
--     owes no car: while SkyCar is set (the player has to get into their car) nothing of this HUD is on screen.
-- SKYDIVE 4 2026-11-27 (contract V4 section 6 "C" 3: [update 2 tree/map-expansion/contracts/V4_skydive_high_varied.md, report
-- reports/V4_C.md): THE NEXT RING: a marker at the screen's edge toward the next ring not passed yet (SkydiveView.nextRing;
-- a moving one where Skydive.ringCF has it now), in its kind's colour (a ring glyph and an arrow), only while that ring
-- is OFF screen: nothing when it is on screen (the camera is never turned to it). THE SWITCH LOCKED above
-- Canopy.OpenMaxY (SkydiveController's view.locked): dimmed, a padlock drawn from frames in place of its word. The islet's
-- marker is not shown while the diver is in the sky stage (above Sky.Band.bottom: the islet is under the cloud deck).
-- The count is the server's need ("23 / 23"); the height the game's metres, as before.
-- RING RUN 2026-11-27 (contract A2b "C", design reports/A2_design.md 1.4 / 3.2, report reports/A2b_C.md): Admin Abuse's RING
-- RUN. (1) THE PILL UNDER THE EVENT'S BAR: while the player is in the event (attribute SkyEvent) the pill stands just under
-- the bar's bottom (the player attribute AdminRunBottom, screen px: converted into this gui's space), never higher than its
-- own 25 %. (2) DIVE AGAIN: one call to act in the redesigned SKY DIVE button's style (SkydiveIntroController buildScreen: a
-- top-lit cyan face on a darker lip with a soft shadow, a pressed-in well with a ring drawn from frames, a double up chevron
-- in dark ink, the device's key: U / gamepad L3; touch: the button), no word; bottom centre (phones: over the speed pill,
-- inside the safe area, clear of the cash bar and the jump button). Shown while the player is in the event with at least
-- SkyConfig.Again.MinLeft s of it left and free (no film, no dive, no talk, the tutorial, a race, a chase, an arrest, another
-- quest; the islet's wait for the car is fine: the server finishes it): its press = Net "Skydive" "again" (the server asks
-- AdminSky.againOk), then it rests AGAIN_REST s.
-- Its own ScreenGui (DisplayOrder 48, under MissionHud's 49; inside the safe area: ScreenInsets CoreUISafeInsets); hidden
-- during a talk. Strokes are a darker shade of their fill and sit on its edge (BorderStrokePosition Center); the card has a
-- darker lip under it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local SkydiveConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkydiveConfig"))
local Skydive = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Skydive"))
local SkydiveView = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkydiveView"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner = UIKit.frame, UIKit.label, UIKit.corner
local K = SkydiveConfig
local KA: any = SkydiveConfig -- (blocks another builder may reshape: read with defaults)
local HUD: any = KA.Hud or {}

local SkydiveHud = {}
local player = Players.LocalPlayer
local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local TEXT = if PHONE then (HUD.PhoneText or 20) else (HUD.Text or 26)
local BUY_ACTION = "RoadsterSkydiveBuy"
local ARM_TIME = (KA.Launch and KA.Launch.Arm and KA.Launch.Arm.Time) or 1.0
local STUDS_PER_M = HUD.StudsPerM or 2.5
local END_HOLD = HUD.EndHold or 4.5
local EDGE_PAD = HUD.EdgePad or 46
-- colours of this HUD's own frames (UIKit's palette, each stroke a darker shade of the fill it goes round)
local PILL_FILL, PILL_STROKE = C.charcoal, Color3.fromRGB(9, 11, 13)
local CARD_FILL, CARD_STROKE, CARD_LIP = C.panel, Color3.fromRGB(15, 17, 21), Color3.fromRGB(11, 13, 16)

local gui: ScreenGui? = nil
local ui: any = {}
local shownInput: string? = nil
local shownMode: string? = nil
local buyBound = false
local alignAt = -math.huge
-- SKYDIVE 4: the next ring (read again NEXT_EVERY s; its place on the screen each frame)
local NEXT_EVERY = 0.2
local nextAt = -math.huge
local nextRow: any = nil
local shownKind: string? = "-"
-- RING RUN 2026-11-27: DIVE AGAIN
local AGAIN_ACTION = "RoadsterSkyAgain"
local AGAIN_KEY, AGAIN_PAD = Enum.KeyCode.U, Enum.KeyCode.ButtonL3 -- (no other use on foot or driving: the client's binds read)
local AGAIN_REST = 3 -- s the button rests (dimmed) after a press at least
-- (S: a refused "again" is silent) after the rest it stays dimmed until something about the player changes (againSign), at
-- most AGAIN_HOLD s: a refused press is never asked again into the same state
local AGAIN_HOLD = 20
local againSignAt: string? = nil
local AGAIN_MIN_LEFT = 30 -- s of the event left at least (SkyConfig.Again.MinLeft when it has one)
local againBound = false
local againAt = -math.huge
local againKind: string? = nil
local pillHome = UDim2.fromScale(0.5, 0.25)

-- found once, not two FindFirstChild + a require every frame
local controllerMod: any = nil
local function controller(): any
	if controllerMod then
		return controllerMod
	end
	local f = script.Parent.Parent:FindFirstChild("Controllers")
	local m = f and f:FindFirstChild("SkydiveController")
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	controllerMod = if ok then mod else nil
	return controllerMod
end

-- "Keyboard" | "Gamepad" | "Touch": the device in use
local function inputKind(): string
	local t = UserInputService:GetLastInputType()
	local name = t.Name
	if string.sub(name, 1, 7) == "Gamepad" then
		return "Gamepad"
	elseif t == Enum.UserInputType.Touch then
		return "Touch"
	elseif t == Enum.UserInputType.Keyboard or string.sub(name, 1, 5) == "Mouse" then
		return "Keyboard"
	end
	return if PHONE then "Touch" else "Keyboard"
end

local function set(o: GuiObject, visible: boolean)
	if o.Visible ~= visible then
		o.Visible = visible
	end
end
local function text(o: TextLabel, s: string)
	if o.Text ~= s then
		o.Text = s
	end
end
local function color(o: TextLabel, c: Color3)
	if o.TextColor3 ~= c then
		o.TextColor3 = c
	end
end

-- a stroke on the fill's edge (the fill reaches under it)
local function edgeStroke(o: GuiObject, c: Color3, thick: number): UIStroke
	local s = UIKit.stroke(o, c, thick)
	pcall(function()
		(s :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	return s
end

-- a ring glyph (a circle's outline, with a fill that shows when `filled`) / a target glyph (an outline and a dot)
local function ringGlyph(parent: Instance, s: number, order: number, c: Color3?): (Frame, Frame)
	local h = frame(parent, { Size = UDim2.fromOffset(s, s), LayoutOrder = order })
	local ring = frame(h, { Name = "Ring", Size = UDim2.fromOffset(s - 4, s - 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	corner(ring, "full")
	UIKit.stroke(ring, c or C.cyan, math.max(2, math.floor(s * 0.12)))
	local d = math.max(4, math.floor(s * 0.42))
	local fill = frame(h, {
		Name = "Fill", Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 0, BackgroundColor3 = c or C.cyan, Visible = false,
	})
	corner(fill, "full")
	return h, fill
end
local function targetGlyph(parent: Instance, s: number, order: number): Frame
	local h = ringGlyph(parent, s, order, C.white)
	local dot = frame(h, { Size = UDim2.fromOffset(math.floor(s * 0.34), math.floor(s * 0.34)), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 0, BackgroundColor3 = C.red })
	corner(dot, "full")
	return h
end

local function pill(parent: Instance, name: string, pos: UDim2, anchor: Vector2): Frame
	local p = frame(parent, {
		Name = name, AnchorPoint = anchor, Position = pos, AutomaticSize = UIKit.X, Size = UDim2.fromOffset(0, TEXT + 16),
		BackgroundTransparency = 0.25, BackgroundColor3 = PILL_FILL, Visible = false,
	})
	corner(p, "full")
	edgeStroke(p, PILL_STROKE, 1.5)
	UIKit.pad(p, 14, 14, 0, 0)
	UIKit.list(p, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	return p
end

local function build()
	if gui and gui.Parent then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "SkydiveHud"
	g.DisplayOrder = 48
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = false
	pcall(function()
		g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- (inside a phone's safe area: the notch, the home bar)
	end)
	local glyph = TEXT - 4
	-- the pill: the height and the rings in the dive; the end readout
	local p = pill(g, "Pill", UDim2.fromScale(0.5, 0.25), Vector2.new(0.5, 0))
	local down = frame(p, { Name = "Down", Size = UDim2.fromOffset(glyph, glyph), LayoutOrder = 1 })
	UIKit.chevron(down, "down", glyph, math.max(2, math.floor(glyph * 0.14)), C.cyan, UDim2.fromScale(0.5, 0.5))
	local height = label(p, "", TEXT, F.display, C.silver, { Name = "Height", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	local gap = frame(p, { Name = "Gap", Size = UDim2.fromOffset(6, glyph), LayoutOrder = 3 })
	local ring, ringFill = ringGlyph(p, glyph, 4)
	local rings = label(p, "", TEXT, F.display, C.silver, { Name = "Rings", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 5 })
	local target = targetGlyph(p, glyph, 6)
	local dist = label(p, "", TEXT, F.display, C.silver, { Name = "Dist", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 7 })
	local crownHolder = frame(p, { Name = "Best", Size = UDim2.fromOffset(glyph, glyph), LayoutOrder = 8 })
	pcall(UIKit.crownIcon, crownHolder, glyph, C.cyan, UDim2.fromScale(0.5, 0.5))
	local score = label(p, "", TEXT, F.display, C.cyan, { Name = "Score", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 9 })

	-- the arming ring (on a pad): ticks lit clockwise
	local armD = if PHONE then 84 else 104
	local armHolder = frame(g, { Name = "Arm", Size = UDim2.fromOffset(armD, armD), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Visible = false })
	local _, ticks = UIKit.tickRing(armHolder, armD, 28, 4, math.floor(armD * 0.13))
	local armUp = frame(armHolder, { Size = UDim2.fromOffset(armD * 0.4, armD * 0.4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	UIKit.chevron(armUp, "up", armD * 0.4, math.max(3, math.floor(armD * 0.05)), C.silver, UDim2.fromScale(0.5, 0.5))

	-- THE PAD'S CARD: PARACHUTE, the price, BUY; a fixed size (its rows' heights), a darker lip 3 px under it
	local cardW = if PHONE then 230 else 270
	local btnH = if PHONE then 44 else 48
	local cardH = 12 + TEXT + 8 + (TEXT + 6) + 8 + btnH + 12
	local cardBox = frame(g, { Name = "CardBox", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(cardW, cardH + 3), Visible = false })
	local lip = frame(cardBox, { Name = "Lip", Position = UDim2.fromOffset(0, 3), Size = UDim2.fromOffset(cardW, cardH), BackgroundTransparency = 0.12, BackgroundColor3 = CARD_LIP, ZIndex = 1 })
	corner(lip, 12)
	local card = frame(cardBox, { Name = "Card", Size = UDim2.fromOffset(cardW, cardH), BackgroundTransparency = 0.12, BackgroundColor3 = CARD_FILL, ZIndex = 2 })
	corner(card, 12)
	edgeStroke(card, CARD_STROKE, 1.5)
	UIKit.pad(card, 14, 14, 12, 12)
	UIKit.list(card, "y", 8, Enum.HorizontalAlignment.Center)
	label(card, K.Shop.Title, math.floor(TEXT * 0.75), F.display, C.silver, { Size = UDim2.new(1, 0, 0, TEXT), TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 1, ZIndex = 2 })
	local price = label(card, UIKit.cash(K.Shop.Price), TEXT, F.display, Color3.fromRGB(120, 230, 140), {
		Name = "Price", Size = UDim2.new(1, 0, 0, TEXT + 6), TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 2, ZIndex = 2,
	})
	local buy = UIKit.button(card, {
		name = "Buy", text = "BUY", style = "primary", size = UDim2.new(1, 0, 0, btnH), radius = 10, selectable = false,
		onActivate = function()
			local SC = controller()
			if SC and SC.buy then
				SC.buy()
			end
		end,
	})
	buy.LayoutOrder = 3
	local buyGlyph = frame(buy, { Name = "Glyph", Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0) })
	buyGlyph:SetAttribute("AllowKeyChips", true)
	UIKit.style(buy)

	-- THE CONTROLS: a cross of words round the device's glyph(s), bottom centre
	local kh = if PHONE then 24 else 30
	local cross = frame(g, { Name = "Controls", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -(if PHONE then 10 else 120)), Size = UDim2.fromOffset(360, kh * 2 + 44), Visible = false })
	local keys = frame(cross, { Name = "Keys", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(kh * 3 + 8, kh * 2 + 4) })
	keys:SetAttribute("AllowKeyChips", true)
	local wSize = math.floor(TEXT * 0.62)
	local function word(name: string, anchor: Vector2, pos: UDim2, align: Enum.TextXAlignment): TextLabel
		local l = label(cross, "", wSize, F.label, C.silver, { Name = name, AnchorPoint = anchor, Position = pos, Size = UDim2.fromOffset(120, wSize + 4), TextXAlignment = align })
		l.TextStrokeTransparency = 0.4
		l.TextStrokeColor3 = Color3.fromRGB(20, 23, 27)
		return l
	end
	local top = word("Top", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 0.5, -(kh + 6)), Enum.TextXAlignment.Center)
	local bottom = word("Bottom", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0.5, kh + 6), Enum.TextXAlignment.Center)
	local left = word("Left", Vector2.new(1, 0.5), UDim2.new(0.5, -(kh * 1.5 + 14), 0.5, kh * 0.5), Enum.TextXAlignment.Right)
	local right = word("Right", Vector2.new(0, 0.5), UDim2.new(0.5, kh * 1.5 + 14, 0.5, kh * 0.5), Enum.TextXAlignment.Left)

	-- THE SWITCH: one round button (touch: over Roblox's jump button, aligned in step(); here its fallback spot just above
	-- that button's; keyboard / gamepad: bottom centre-right)
	local sw = if PHONE then (HUD.PhoneSwitch or 64) else (HUD.Switch or 76)
	local switch = UIKit.button(g, {
		name = "Switch", text = "OPEN", style = "on", size = UDim2.fromOffset(sw, sw), radius = "full", selectable = false, textSize = math.floor(sw * 0.2),
		anchor = Vector2.new(1, 1), pos = if PHONE then UDim2.new(1, -34, 1, -(sw + 30)) else UDim2.new(0.5, 300, 1, -110),
		onActivate = function()
			local SC = controller()
			if SC and SC.switch then
				SC.switch()
			end
		end,
	})
	switch.Visible = false
	local swGlyph = frame(switch, { Name = "Glyph", Size = UDim2.fromOffset(sw, 26), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6) })
	swGlyph:SetAttribute("AllowKeyChips", true)
	UIKit.list(swGlyph, "x", 4, Enum.HorizontalAlignment.Center)
	-- SKYDIVE 4: THE PADLOCK (frames: a shackle ring half hidden by the body, a keyhole), shown in place of the word while
	-- THE SWITCH is locked; its bars carry the Icon attribute, so the button's style colours it (dimmed when disabled)
	local lockS = math.floor(sw * 0.4)
	local lock = frame(switch, { Name = "Lock", Size = UDim2.fromOffset(lockS, lockS), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false })
	local shackle = frame(lock, {
		Name = "Shackle", Size = UDim2.fromOffset(math.floor(lockS * 0.58), math.floor(lockS * 0.62)), AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0), ZIndex = 2,
	})
	corner(shackle, "full")
	local shStroke = UIKit.stroke(shackle, C.silver, math.max(2, math.floor(lockS * 0.13)))
	shStroke:SetAttribute("IconStroke", true)
	local body = frame(lock, {
		Name = "Body", Size = UDim2.fromOffset(math.floor(lockS * 0.86), math.floor(lockS * 0.56)), AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1), BackgroundTransparency = 0, BackgroundColor3 = C.silver, ZIndex = 3,
	})
	corner(body, math.max(2, math.floor(lockS * 0.12)))
	body:SetAttribute("Icon", true)
	local holeD = math.max(3, math.floor(lockS * 0.16))
	local hole = frame(body, { Name = "Keyhole", Size = UDim2.fromOffset(holeD, holeD), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45),
		BackgroundTransparency = 0, BackgroundColor3 = PILL_FILL, ZIndex = 4 })
	corner(hole, "full")
	UIKit.style(switch)

	-- SKYDIVE 4: THE NEXT RING's marker at the screen's edge: a ring glyph in its kind's colour (a darker ring round it: its
	-- outline) and an arrow beside it pointing at the ring
	local rm = frame(g, { Name = "RingMark", Size = UDim2.fromOffset(60, 60), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
	local rmD = 26
	local rmOut = frame(rm, { Name = "Outline", Size = UDim2.fromOffset(rmD + 4, rmD + 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	corner(rmOut, "full")
	local rmOutStroke = edgeStroke(rmOut, Color3.fromRGB(20, 60, 80), 8)
	local rmRing = frame(rm, { Name = "Ring", Size = UDim2.fromOffset(rmD + 4, rmD + 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2 })
	corner(rmRing, "full")
	local rmStroke = edgeStroke(rmRing, C.cyan, 4)
	local rmArrow = UIKit.chevron(rm, "up", 24, 5, C.cyan, UDim2.fromScale(0.5, 0.5))
	rmArrow.ZIndex = 2
	local rmBars = {}
	for _, b in rmArrow:GetChildren() do
		if b:IsA("Frame") then
			b.ZIndex = 2
			table.insert(rmBars, { bar = b, stroke = edgeStroke(b, Color3.fromRGB(20, 60, 80), 1.5) })
		end
	end

	-- THE TARGET: a marker on the bull's-eye / an arrow at the screen's edge, with the distance
	local mark = frame(g, { Name = "Target", Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
	local onGlyph = targetGlyph(mark, 30, 1)
	onGlyph.AnchorPoint, onGlyph.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local arrow = frame(mark, { Name = "Arrow", Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	UIKit.chevron(arrow, "up", 34, 5, C.white, UDim2.fromScale(0.5, 0.5))
	local markDist = label(mark, "", math.floor(TEXT * 0.62), F.display, C.white, {
		Name = "Dist", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(110, TEXT), TextXAlignment = Enum.TextXAlignment.Center,
	})
	markDist.TextStrokeTransparency = 0.3
	markDist.TextStrokeColor3 = Color3.fromRGB(20, 23, 27)

	-- RING RUN 2026-11-27: DIVE AGAIN, in the SKY DIVE button's look (its colours, its lip, its shadow, its well), no word
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local small = PHONE and math.min(vp.X, vp.Y) < 600 -- (a phone, not a tablet: the HUD's speed pill is at the bottom centre)
	local adh = if PHONE then 54 else 64
	local alip = if PHONE then 5 else 6
	local adw = if PHONE then 150 else 184
	local FACE_TOP, FACE_BOTTOM = Color3.fromRGB(168, 242, 255), Color3.fromRGB(58, 196, 240)
	local FACE_LIP, FACE_STROKE = Color3.fromRGB(20, 112, 150), Color3.fromRGB(14, 88, 120)
	local INK, WELL = Color3.fromRGB(8, 40, 58), Color3.fromRGB(22, 122, 162)
	local FACE_REST = Color3.fromRGB(236, 236, 236) -- (the gradient multiplies the face's colour: white while hovered)
	local again = frame(g, {
		Name = "DiveAgain", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(adw, adh + alip), Visible = false,
		-- phones: over the HUD's bottom-centre speed pill (6 + 34 px) with a gap; tablets / PC: low in the middle
		Position = UDim2.new(0.5, 0, 1, -(if small then 52 elseif PHONE then 18 else 56)),
	})
	local againScale = Instance.new("UIScale")
	againScale.Parent = again
	local ashadow = frame(again, {
		Name = "Shadow", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, alip + 4), Size = UDim2.fromOffset(adw + 6, adh),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.62, ZIndex = 1,
	})
	corner(ashadow, "full")
	local alipF = frame(again, { Name = "Lip", Position = UDim2.fromOffset(0, alip), Size = UDim2.fromOffset(adw, adh), BackgroundColor3 = FACE_LIP, BackgroundTransparency = 0, ZIndex = 2 })
	corner(alipF, "full")
	local aface = Instance.new("TextButton")
	aface.Name = "Face"
	aface.Text = ""
	aface.AutoButtonColor = false
	aface.BorderSizePixel = 0
	aface.Size = UDim2.fromOffset(adw, adh)
	aface.BackgroundColor3 = FACE_REST
	aface.BackgroundTransparency = 0
	aface.Selectable = false
	aface.ZIndex = 3
	corner(aface, "full")
	edgeStroke(aface, FACE_STROKE, 2) -- (a darker shade of the face)
	local agrad = Instance.new("UIGradient")
	agrad.Rotation = 90
	agrad.Color = ColorSequence.new(FACE_TOP, FACE_BOTTOM)
	agrad.Parent = aface
	aface.Parent = again
	local arow = frame(aface, { Name = "Row", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	UIKit.list(arow, "x", math.floor(adh * 0.14), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	-- the well and its ring (a circle's outline, white)
	local awd = math.floor(adh * 0.68 / 2) * 2
	local awell = frame(arow, { Name = "Well", Size = UDim2.fromOffset(awd, awd), BackgroundColor3 = WELL, BackgroundTransparency = 0, LayoutOrder = 1, ZIndex = 4 })
	corner(awell, "full")
	edgeStroke(awell, FACE_STROKE, 1.5)
	local ard = math.floor(awd * 0.58 / 2) * 2
	local aring = frame(awell, { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(ard, ard), ZIndex = 5 })
	corner(aring, "full")
	edgeStroke(aring, C.white, math.max(2, math.floor(ard * 0.16 + 0.5)))
	-- the way: a double up chevron in dark ink
	local acw = math.floor(adh * 0.5)
	local aup = frame(arow, { Name = "Up", Size = UDim2.fromOffset(acw, math.floor(adh * 0.7)), LayoutOrder = 2, ZIndex = 4 })
	local athick = math.max(3, math.floor(acw * 0.16))
	for _, y in { 0.36, 0.68 } do
		local ch = UIKit.chevron(aup, "up", acw, athick, INK, UDim2.fromScale(0.5, y))
		ch.ZIndex = 5
		for _, b in ch:GetChildren() do
			if b:IsA("GuiObject") then
				b.ZIndex = 5
			end
		end
	end
	local aglyph = frame(arow, { Name = "Glyph", Size = UDim2.fromOffset(0, adh), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 3, ZIndex = 4 })
	aglyph:SetAttribute("AllowKeyChips", true)
	UIKit.list(aglyph, "x", 0, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local function apress(down: boolean)
		aface.Position = UDim2.fromOffset(0, if down then alip - 1 else 0)
	end
	aface.MouseButton1Down:Connect(function()
		apress(true)
	end)
	aface.MouseButton1Up:Connect(function()
		apress(false)
	end)
	aface.MouseEnter:Connect(function()
		aface.BackgroundColor3 = C.white
	end)
	aface.MouseLeave:Connect(function()
		aface.BackgroundColor3 = FACE_REST
		apress(false)
	end)
	aface.Activated:Connect(function()
		UIKit.sound("click", aface)
		SkydiveHud.again()
	end)

	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	ui = {
		pill = p, down = down, height = height, gap = gap, ring = ring, ringFill = ringFill, rings = rings, target = target, dist = dist,
		best = crownHolder, score = score, arm = armHolder, ticks = ticks, card = cardBox, price = price, buy = buy, buyGlyph = buyGlyph,
		cross = cross, keys = keys, kh = kh, top = top, bottom = bottom, left = left, right = right,
		switch = switch, swGlyph = swGlyph, swLabel = switch:FindFirstChild("Label"), sw = sw, swHome = switch.Position,
		mark = mark, onGlyph = onGlyph, arrow = arrow, markDist = markDist,
		lock = lock, ringMark = rm, rmStroke = rmStroke, rmOutStroke = rmOutStroke, rmArrow = rmArrow, rmBars = rmBars,
		again = again, againFace = aface, againGlyph = aglyph, againScale = againScale, againUp = aup, againWell = awell, -- RING RUN 2026-11-27
	}
	againKind = nil
	shownInput, shownMode = nil, nil
	alignAt = -math.huge
	shownKind = "-"
end

-- the glyphs of the device in use: the controls' cross, the switch's key, the card's key
local function drawGlyphs(kind: string)
	if shownInput == kind then
		return
	end
	shownInput = kind
	local keys, kh = ui.keys, ui.kh
	for _, c in keys:GetChildren() do
		c:Destroy()
	end
	if kind == "Keyboard" then
		local function cap(s: string, x: number, y: number)
			local k = UIKit.keycap(keys, s, kh)
			k.Position = UDim2.fromOffset(x, y)
		end
		cap("W", kh + 4, 0)
		cap("A", 0, kh + 4)
		cap("S", kh + 4, kh + 4)
		cap("D", (kh + 4) * 2, kh + 4)
	elseif kind == "Gamepad" then
		local img = UIKit.padImage(keys, Enum.KeyCode.Thumbstick1, kh * 2)
		img.AnchorPoint, img.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	else
		-- touch: a stick glyph (its ring and its knob), the thumbstick being the control
		local d = kh * 2
		local base = frame(keys, { Name = "Stick", Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 0.55, BackgroundColor3 = C.charcoal })
		corner(base, "full")
		edgeStroke(base, C.silver, 2)
		local knob = frame(base, { Name = "Knob", Size = UDim2.fromOffset(math.floor(d * 0.42), math.floor(d * 0.42)), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 0, BackgroundColor3 = C.silver })
		corner(knob, "full")
	end
	for _, c in ui.swGlyph:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for _, c in ui.buyGlyph:GetChildren() do
		c:Destroy()
	end
	if kind == "Keyboard" then
		UIKit.keycap(ui.swGlyph, "SPACE", 24, 1)
		UIKit.keycap(ui.buyGlyph, "E", 28, 1)
	elseif kind == "Gamepad" then
		UIKit.padImage(ui.swGlyph, Enum.KeyCode.ButtonA, 26, 1)
		UIKit.padImage(ui.buyGlyph, Enum.KeyCode.ButtonX, 28, 1)
	end
end

-- the card's key (E, gamepad X) is bound only while the card shows
local function bindBuy(on: boolean)
	if on == buyBound then
		return
	end
	buyBound = on
	if on then
		ContextActionService:BindActionAtPriority(BUY_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				local SC = controller()
				if SC and SC.buy then
					SC.buy()
				end
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 41, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	else
		ContextActionService:UnbindAction(BUY_ACTION)
	end
end

-- touch: THE SWITCH over Roblox's own jump button (the same centre, at least its size); its fallback spot when that
-- button is not there. Both ScreenGuis' Absolute* are in one screen space (no inset between them).
local function alignSwitch(kind: string)
	local now = os.clock()
	if now - alignAt < 0.5 then
		return
	end
	alignAt = now
	local switch: GuiObject = ui.switch
	local g = gui
	local jb: Instance? = nil
	if kind == "Touch" then
		local pg = player:FindFirstChildOfClass("PlayerGui")
		local tg = pg and pg:FindFirstChild("TouchGui")
		jb = tg and tg:FindFirstChild("JumpButton", true)
	end
	if g and jb and jb:IsA("GuiObject") and jb.Visible and jb.AbsoluteSize.X > 8 then
		local s = math.max(ui.sw, math.floor(jb.AbsoluteSize.X + 0.5))
		local cx = jb.AbsolutePosition.X + jb.AbsoluteSize.X / 2 - g.AbsolutePosition.X
		local cy = jb.AbsolutePosition.Y + jb.AbsoluteSize.Y / 2 - g.AbsolutePosition.Y
		local size = UDim2.fromOffset(s, s)
		local pos = UDim2.fromOffset(math.floor(cx + s / 2 + 0.5), math.floor(cy + s / 2 + 0.5)) -- (AnchorPoint (1, 1))
		if switch.Size ~= size then
			switch.Size = size
		end
		if switch.Position ~= pos then
			switch.Position = pos
		end
	else
		local size = UDim2.fromOffset(ui.sw, ui.sw)
		if switch.Size ~= size then
			switch.Size = size
		end
		if switch.Position ~= ui.swHome then
			switch.Position = ui.swHome
		end
	end
end

local BULL = Vector3.new(K.Land.Islet.x, K.Land.Islet.top, K.Land.Islet.z)

local function stepTarget(v: any)
	local cam = workspace.CurrentCamera
	local mark: Frame = ui.mark
	if not cam or not v.pos then
		set(mark, false)
		return
	end
	local vp = cam.ViewportSize
	local sp, onScreen = cam:WorldToViewportPoint(BULL)
	local pad = EDGE_PAD
	local inside = onScreen and sp.Z > 0 and sp.X > pad and sp.X < vp.X - pad and sp.Y > pad and sp.Y < vp.Y - pad - 40
	local metres = math.floor((BULL - v.pos).Magnitude / STUDS_PER_M + 0.5)
	text(ui.markDist, UIKit.commas(metres) .. " m")
	set(mark, true)
	set(ui.onGlyph, inside)
	set(ui.arrow, not inside)
	-- SKYDIVE 3: WorldToViewportPoint counts from the window's top-left; Absolute* space starts under the top bar (the
	-- window's top-left reads (0, -inset)), and this ScreenGui's own origin sits at its AbsolutePosition (the safe area).
	-- Was: the viewport point used as this gui's offset, a top bar (36 .. 58 px) low and a notch's width off on phones.
	local g = gui
	local inset = GuiService:GetGuiInset()
	local ox, oy = 0, inset.Y
	if g then
		ox, oy = g.AbsolutePosition.X, g.AbsolutePosition.Y + inset.Y
	end
	if inside then
		mark.Position = UDim2.fromOffset(sp.X - ox, sp.Y - oy)
	else
		-- the way to it on the screen (behind the camera: mirrored), put on the screen's inset edge
		local cx, cy = vp.X / 2, vp.Y / 2
		local dx, dy = sp.X - cx, sp.Y - cy
		if sp.Z < 0 then
			dx, dy = -dx, -dy
		end
		if math.abs(dx) < 1e-3 and math.abs(dy) < 1e-3 then
			dy = 1
		end
		local k = math.min((cx - pad) / math.max(math.abs(dx), 1e-3), (cy - pad - 20) / math.max(math.abs(dy), 1e-3))
		mark.Position = UDim2.fromOffset(cx + dx * k - ox, cy + dy * k - oy)
		ui.arrow.Rotation = math.deg(math.atan2(dx, -dy))
	end
end

-- SKYDIVE 4: THE NEXT RING: read again NEXT_EVERY s (the rings not passed, the diver's place); its place on the screen each
-- frame (a moving ring where Skydive.ringCF has it at the server's time). Nothing while it is on screen.
local function kindTint(kind: string?)
	if kind == shownKind then
		return
	end
	shownKind = kind
	local col = SkydiveView.kindColor(kind)
	local dark = col:Lerp(Color3.new(0, 0, 0), 0.55)
	ui.rmStroke.Color = col
	ui.rmOutStroke.Color = dark
	for _, b in ui.rmBars do
		b.bar.BackgroundColor3 = col
		b.stroke.Color = dark
	end
end

local function stepRing(v: any)
	local rm: Frame = ui.ringMark
	local cam = workspace.CurrentCamera
	if not cam or not v.pos then
		set(rm, false)
		return
	end
	local now = os.clock()
	if now - nextAt >= NEXT_EVERY then
		nextAt = now
		nextRow = SkydiveView.nextRing(SkydiveView.ringList(Skydive), v.pos, v.passed)
	end
	local row = nextRow
	if not row or (type(v.passed) == "table" and v.passed[row.index]) then
		set(rm, false)
		return
	end
	local at = SkydiveView.ringCF(row, workspace:GetServerTimeNow(), Skydive).Position
	local vp = cam.ViewportSize
	local sp = cam:WorldToViewportPoint(at)
	local depth = -cam.CFrame:PointToObjectSpace(at).Z
	local inside, x, y, rot = SkydiveView.edgeMark(sp.X, sp.Y, depth, vp.X, vp.Y, EDGE_PAD, 40)
	if inside then
		set(rm, false)
		return
	end
	kindTint(row.kind)
	-- (WorldToViewportPoint counts from the window's top-left; this gui's origin is its AbsolutePosition under the top bar)
	local g = gui
	local inset = GuiService:GetGuiInset()
	local ox, oy = 0, inset.Y
	if g then
		ox, oy = g.AbsolutePosition.X, g.AbsolutePosition.Y + inset.Y
	end
	rm.Position = UDim2.fromOffset(math.floor(x - ox + 0.5), math.floor(y - oy + 0.5))
	local a = math.rad(rot)
	ui.rmArrow.Rotation = rot
	ui.rmArrow.Position = UDim2.new(0.5, math.floor(math.sin(a) * 23 + 0.5), 0.5, math.floor(-math.cos(a) * 23 + 0.5))
	set(rm, true)
end

local SKY_BOTTOM = SkydiveView.sky().Band.bottom

local function hideAll()
	set(ui.arm, false)
	set(ui.card, false)
	bindBuy(false)
	set(ui.pill, false)
	set(ui.cross, false)
	set(ui.switch, false)
	set(ui.mark, false)
	set(ui.ringMark, false)
end

---------------------------------------------------------------------------------------------------------------------
-- RING RUN 2026-11-27: DIVE AGAIN and the pill under the event's bar
---------------------------------------------------------------------------------------------------------------------
local netMod: any = nil
local skyMod: any = nil
local function minLeft(): number
	if skyMod == nil then
		local ok, mod = pcall(function(): any
			local aa = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("AdminAbuse")
			local m = aa and aa:FindFirstChild("SkyConfig")
			return if m then require(m :: any) else nil
		end)
		skyMod = if ok and type(mod) == "table" then mod else false
	end
	local again = skyMod and skyMod.Again
	return (type(again) == "table" and tonumber(again.MinLeft)) or AGAIN_MIN_LEFT
end

-- the event's state folder's attribute (nil when none)
local function skyState(name: string): any
	local st = ReplicatedStorage:FindFirstChild("AdminAbuseState")
	return st and st:GetAttribute(name)
end

-- DIVE AGAIN is offered: in the event, enough of it left, nothing else holding the player
local function againWanted(): boolean
	if player:GetAttribute("SkyEvent") ~= true then
		return false
	end
	local id = skyState("SkyId")
	local untilT = skyState("SkyUntil")
	if type(id) ~= "string" or id == "" or type(untilT) ~= "number" or untilT - workspace:GetServerTimeNow() < minLeft() then
		return false
	end
	for _, a in { "SkyIntro", "Skydive", "Arrest", "Cuffed", "RaceState", "AdminCine", "SkyArm" } do
		if player:GetAttribute(a) ~= nil then
			return false
		end
	end
	if player:GetAttribute("TalkActive") == true or player:GetAttribute("TutorialActive") == true then
		return false
	end
	if (tonumber(player:GetAttribute("Heat")) or 0) > 0 then
		return false
	end
	local mid = player:GetAttribute("MissionId")
	if mid ~= nil and mid ~= (KA.Mission and KA.Mission.Id) then
		return false
	end
	local mode = player:GetAttribute("ClientMode")
	return mode == "Driving" or mode == "OnFoot"
end

-- what the server's answer to "again" depends on, as one string (a change = worth asking again)
local function againSign(): string
	local parts = {}
	for _, a in { "ClientMode", "SkyCar", "MissionId", "SkyEvent", "Heat", "RaceState", "Arrest" } do
		table.insert(parts, tostring(player:GetAttribute(a)))
	end
	local cars = workspace:FindFirstChild("Cars")
	table.insert(parts, tostring(cars ~= nil and cars:FindFirstChild("Roadster_" .. player.UserId) ~= nil))
	return table.concat(parts, "|")
end

-- resting after a press: the first AGAIN_REST s, then while nothing changed (AGAIN_HOLD s at most)
local function againResting(): boolean
	local since = os.clock() - againAt
	if since < AGAIN_REST then
		return true
	end
	if againSignAt ~= nil and since < AGAIN_HOLD and againSign() == againSignAt then
		return true
	end
	againSignAt = nil
	return false
end

function SkydiveHud.again()
	if not ui.again or not ui.again.Visible or againResting() then
		return
	end
	againAt = os.clock()
	againSignAt = againSign()
	if netMod == nil then
		local ok, mod = pcall(function(): any
			return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net") :: any)
		end)
		netMod = if ok and type(mod) == "table" then mod else false
	end
	if netMod then
		pcall(netMod.send, "Skydive", "again")
	end
end

local function bindAgain(on: boolean)
	if on == againBound then
		return
	end
	againBound = on
	if on then
		ContextActionService:BindActionAtPriority(AGAIN_ACTION, function(_, state, input)
			if state == Enum.UserInputState.Begin then
				SkydiveHud.again()
			end
			-- (L3 also closes an open HUD panel: it is passed on; U is ours)
			return if input and input.KeyCode == AGAIN_PAD then Enum.ContextActionResult.Pass else Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 41, AGAIN_KEY, AGAIN_PAD)
	else
		ContextActionService:UnbindAction(AGAIN_ACTION)
	end
end

local function stepAgain(kind: string)
	local again: Frame? = ui.again
	if not again then
		return
	end
	local want = againWanted()
	set(again, want)
	bindAgain(want and kind ~= "Touch")
	if not want then
		return
	end
	if againKind ~= kind then
		againKind = kind
		for _, c in ui.againGlyph:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		if kind == "Keyboard" then
			UIKit.keycap(ui.againGlyph, "U", if PHONE then 24 else 28, 1)
		elseif kind == "Gamepad" then
			UIKit.padImage(ui.againGlyph, AGAIN_PAD, if PHONE then 28 else 34, 1)
		end
		set(ui.againGlyph, kind ~= "Touch")
	end
	-- resting after a press: dimmed; else a slow pulse that asks for it
	local rest = againResting()
	local want2 = if rest then 0.35 else 0
	if ui.againFace.BackgroundTransparency ~= want2 then
		ui.againFace.BackgroundTransparency = want2
		ui.againWell.BackgroundTransparency = want2
	end
	ui.againScale.Scale = if rest then 0.96 else 1 + 0.03 * math.sin(os.clock() * 2 * math.pi / 1.4)
end

-- the pill just under the event's bar (AdminRunBottom: screen px, the space every ScreenGui's Absolute* share), never higher
-- than its own place
local function placePill()
	local p: Frame = ui.pill
	local g = gui
	local want = pillHome
	local bottom = player:GetAttribute("AdminRunBottom")
	if g and player:GetAttribute("SkyEvent") == true and type(bottom) == "number" then
		local y = math.ceil(bottom - g.AbsolutePosition.Y + 8)
		if y > g.AbsoluteSize.Y * pillHome.Y.Scale then
			want = UDim2.new(0.5, 0, 0, y)
		end
	end
	if p.Position ~= want then
		p.Position = want
	end
end
SkydiveHud.debug = { againWanted = againWanted, placePill = placePill } -- (tools)

local function step()
	local SC = controller()
	local v = SC and SC.state and SC.state()
	if gui and ui.again then
		stepAgain(inputKind()) -- RING RUN 2026-11-27 (before the hides below: the islet's wait for the car offers it too)
		placePill()
	end
	if not gui or not v then
		return
	end
	-- the film (SkyIntro), a talk, or the car owed after a landing (SkyCar): nothing of this HUD
	if player:GetAttribute("TalkActive") == true or player:GetAttribute("SkyIntro") ~= nil or player:GetAttribute("SkyCar") ~= nil then
		hideAll()
		shownMode = nil
		return
	end
	local kind = inputKind()
	drawGlyphs(kind)
	local now = os.clock()
	local last = v.last
	local ending = not v.diving and type(last) == "table" and last.result == "islet" and now - (v.lastAt or 0) < END_HOLD

	-- the pad: the arming ring, the card
	local armAt = player:GetAttribute("SkyArm")
	local arming = type(armAt) == "number" and not v.diving
	set(ui.arm, arming and v.offer == nil)
	if arming then
		local share = math.clamp((workspace:GetServerTimeNow() - (armAt :: number)) / ARM_TIME, 0, 1)
		local lit = math.floor(share * #ui.ticks + 0.5)
		for i, t in ui.ticks do
			local c = if i <= lit then C.cyan else C.hair
			if t.BackgroundColor3 ~= c then
				t.BackgroundColor3 = c
			end
		end
	end
	local offer = arming and v.offer ~= nil
	set(ui.card, offer)
	bindBuy(offer and kind ~= "Touch")

	-- the pill
	set(ui.pill, v.diving or ending)
	if v.diving then
		set(ui.down, true)
		set(ui.height, true)
		text(ui.height, UIKit.commas(v.height or 0) .. " m")
		set(ui.gap, true)
		set(ui.ring, true)
		set(ui.rings, true)
		local got, need = math.floor(v.rings or 0), math.max(1, math.floor(v.need or 10))
		text(ui.rings, ("%d / %d"):format(got, need))
		local reached = got >= need
		set(ui.ringFill, reached)
		color(ui.rings, if reached then C.cyan else C.silver)
		set(ui.target, false)
		set(ui.dist, false)
		set(ui.best, false)
		set(ui.score, false)
	elseif ending then
		set(ui.down, false)
		set(ui.height, false)
		set(ui.gap, false)
		set(ui.ring, false)
		set(ui.rings, false)
		set(ui.target, true)
		set(ui.dist, true)
		text(ui.dist, UIKit.commas(tonumber(last.dist) or 0) .. " m")
		set(ui.best, last.newBest == true)
		set(ui.score, true)
		text(ui.score, UIKit.commas(tonumber(last.score) or 0))
	end

	-- the dive: the controls, the switch, the target
	local diving = v.diving == true
	local mode = if not diving then nil elseif v.phase == "canopy" then "canopy" else "fall"
	local showCross = diving and (kind ~= "Touch" or v.first == true)
	set(ui.cross, showCross)
	if showCross and mode ~= shownMode then
		text(ui.top, if mode == "canopy" then "SPEED" else "DIVE")
		text(ui.bottom, if mode == "canopy" then "BRAKE" else "FLARE")
		text(ui.left, if mode == "canopy" then "TURN" else "TRACK")
		text(ui.right, if mode == "canopy" then "TURN" else "TRACK")
	end
	if showCross then
		local wordsOn = v.first == true
		set(ui.top, wordsOn)
		set(ui.bottom, wordsOn)
		set(ui.left, wordsOn)
		set(ui.right, wordsOn)
	end
	set(ui.switch, diving)
	if diving then
		alignSwitch(kind)
		if mode ~= shownMode and ui.swLabel then
			text(ui.swLabel, if mode == "canopy" then "CUT" else "OPEN")
		end
		-- SKYDIVE 4: above Canopy.OpenMaxY the switch is locked: dimmed, the padlock in place of its word
		local locked = v.locked == true and mode == "fall"
		if ui.swLabel then
			set(ui.swLabel, not locked)
		end
		set(ui.lock, locked)
		local want = if v.canSwitch and not locked then (if mode == "canopy" then "danger" else "on") else "disabled"
		if ui.switch:GetAttribute("Style") ~= want then
			UIKit.style(ui.switch, want)
		end
		-- the islet's marker under the cloud deck only (in the sky stage the islet cannot be seen)
		if v.pos and (v.pos :: Vector3).Y > SKY_BOTTOM then
			set(ui.mark, false)
		else
			stepTarget(v)
		end
		stepRing(v)
	else
		alignAt = -math.huge
		set(ui.mark, false)
		set(ui.ringMark, false)
		nextRow = nil
		nextAt = -math.huge
	end
	shownMode = mode
end

function SkydiveHud:Init() end

function SkydiveHud:Start()
	build()
	player.CharacterAdded:Connect(function()
		task.defer(build)
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn("[SkydiveHud]", err)
		end
	end)
end

return SkydiveHud
