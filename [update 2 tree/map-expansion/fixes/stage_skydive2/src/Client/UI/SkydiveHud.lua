--!strict
-- SkydiveHud (SKYDIVE 2026-11-22, contract V; REWORKED: SKYDIVE 2 2026-11-23, contract V2 item 4: "you cant first off tell how
-- to do it"): the skydive says what to do, in the fewest words and the glyphs of the device in use, from the pad to the
-- landing. Reads Controllers/SkydiveController.state() and the player attributes SkyArm / SkyPad each frame.
--   * ON A LAUNCH PAD (attribute SkyArm = the server time the arming began): a ring of ticks filling over Launch.Arm.Time.
--     Armed without a parachute (the server's "offer"): THE PAD'S CARD: PARACHUTE, its price, BUY (the key E, gamepad X, a
--     tap): SkydiveController.buy() -> the server buys it and launches (not enough cash: the game's own notice).
--   * THE ASCENT: the height over the sea counting up (the game's metre); the first time: AUTO JUMP AT THE TOP.
--   * THE DIVE: the height; THE CONTROLS as the device's glyphs (keyboard: W over A S D; gamepad: the left stick's image;
--     touch: nothing, the thumbstick is the control), the first dive ever with a word at each side (free fall: DIVE /
--     FLARE / TRACK; canopy: SPEED / BRAKE / TURN); THE SWITCH: one round button (touch: tap it; keyboard / gamepad: its
--     key or pad button drawn on it) reading OPEN in free fall and CUT under the canopy, dimmed while it would do nothing
--     (the cooldown, the cut-away's floor); THE TARGET: on the islet's bull's-eye while it is on screen, an arrow at the
--     screen's edge when it is not, with its distance (the camera is never turned to it).
--     Outside JETT's quest also the rings passed ("3/18": in the quest MissionHud's tracker counts them).
--   * After a landing on the islet, for SkydiveConfig.Hud.EndHold s: the metres from the bull's-eye and the score (a crown on
--     a new best). No ring count in it: a ring pays and scores nothing.
-- Its own ScreenGui (DisplayOrder 48, under MissionHud's 49); hidden during a talk. Buttons stay off the bottom corners'
-- touch controls but for THE SWITCH, which stands where the jump button does (there is no jumping in a dive).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local SkydiveConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkydiveConfig"))

local C, F = UIKit.C, UIKit.F
local frame, label, corner = UIKit.frame, UIKit.label, UIKit.corner
local K = SkydiveConfig

local SkydiveHud = {}
local player = Players.LocalPlayer
local PHONE = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local TEXT = if PHONE then K.Hud.PhoneText else K.Hud.Text
local BUY_ACTION = "RoadsterSkydiveBuy"

local gui: ScreenGui? = nil
local ui: any = {}
local shownInput: string? = nil
local shownMode: string? = nil
local buyBound = false

-- SKYDIVE review: found once, not two FindFirstChild + a require every frame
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

-- a ring glyph (a circle's outline) / a target glyph (an outline and a dot)
local function ringGlyph(parent: Instance, s: number, order: number, color: Color3?): Frame
	local h = frame(parent, { Size = UDim2.fromOffset(s, s), LayoutOrder = order })
	local c = frame(h, { Size = UDim2.fromOffset(s - 4, s - 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	corner(c, "full")
	UIKit.stroke(c, color or C.cyan, math.max(2, math.floor(s * 0.12)))
	return h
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
		BackgroundTransparency = 0.25, BackgroundColor3 = C.charcoal, Visible = false,
	})
	corner(p, "full")
	UIKit.stroke(p, C.hair, 1.5)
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
	local glyph = TEXT - 4
	-- the height pill (the ascent, the dive) and the end readout share one pill, top centre a quarter down
	local p = pill(g, "Pill", UDim2.fromScale(0.5, 0.25), Vector2.new(0.5, 0))
	local up = frame(p, { Name = "Up", Size = UDim2.fromOffset(glyph, glyph), LayoutOrder = 1 })
	UIKit.chevron(up, "up", glyph, math.max(2, math.floor(glyph * 0.14)), C.cyan, UDim2.fromScale(0.5, 0.5))
	local down = frame(p, { Name = "Down", Size = UDim2.fromOffset(glyph, glyph), LayoutOrder = 1 })
	UIKit.chevron(down, "down", glyph, math.max(2, math.floor(glyph * 0.14)), C.cyan, UDim2.fromScale(0.5, 0.5))
	local height = label(p, "", TEXT, F.display, C.silver, { Name = "Height", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	local ring = ringGlyph(p, glyph, 3)
	local rings = label(p, "", TEXT, F.display, C.silver, { Name = "Rings", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 4 })
	local target = targetGlyph(p, glyph, 5)
	local dist = label(p, "", TEXT, F.display, C.silver, { Name = "Dist", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 6 })
	local crownHolder = frame(p, { Name = "Best", Size = UDim2.fromOffset(glyph, glyph), LayoutOrder = 7 })
	pcall(UIKit.crownIcon, crownHolder, glyph, C.cyan, UDim2.fromScale(0.5, 0.5))
	local score = label(p, "", TEXT, F.display, C.cyan, { Name = "Score", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 8 })
	-- one line of words under the pill (the ascent's first time)
	local words = label(g, "", math.floor(TEXT * 0.7), F.label, C.silver, {
		Name = "Words", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.25, TEXT + 24), Size = UDim2.fromOffset(420, TEXT),
		TextXAlignment = Enum.TextXAlignment.Center, Visible = false,
	})
	words.TextStrokeTransparency = 0.4
	words.TextStrokeColor3 = Color3.fromRGB(20, 23, 27)

	-- the arming ring (on a pad): ticks lit clockwise
	local armD = if PHONE then 84 else 104
	local armHolder = frame(g, { Name = "Arm", Size = UDim2.fromOffset(armD, armD), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Visible = false })
	local _, ticks = UIKit.tickRing(armHolder, armD, 28, 4, math.floor(armD * 0.13))
	local armUp = frame(armHolder, { Size = UDim2.fromOffset(armD * 0.4, armD * 0.4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	UIKit.chevron(armUp, "up", armD * 0.4, math.max(3, math.floor(armD * 0.05)), C.silver, UDim2.fromScale(0.5, 0.5))

	-- THE PAD'S CARD: PARACHUTE, the price, BUY
	local card = frame(g, {
		Name = "Card", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(if PHONE then 230 else 270, 0),
		AutomaticSize = UIKit.Y, BackgroundTransparency = 0.12, BackgroundColor3 = C.panel, Visible = false,
	})
	corner(card, 12)
	UIKit.stroke(card, C.hair, 1.5)
	UIKit.pad(card, 14, 14, 12, 12)
	UIKit.list(card, "y", 8, Enum.HorizontalAlignment.Center)
	label(card, K.Shop.Title, math.floor(TEXT * 0.75), F.display, C.silver, { Size = UDim2.new(1, 0, 0, TEXT), TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 1 })
	local price = label(card, UIKit.cash(K.Shop.Price), TEXT, F.display, Color3.fromRGB(120, 230, 140), {
		Name = "Price", Size = UDim2.new(1, 0, 0, TEXT + 6), TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 2,
	})
	local buy = UIKit.button(card, {
		name = "Buy", text = "BUY", style = "primary", size = UDim2.new(1, 0, 0, if PHONE then 44 else 48), radius = 10, selectable = false,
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
	local cross = frame(g, { Name = "Controls", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -(if PHONE then 96 else 120)), Size = UDim2.fromOffset(360, kh * 2 + 44), Visible = false })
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

	-- THE SWITCH: one round button (bottom right on touch, where the jump button stands; bottom centre-right otherwise)
	local sw = if PHONE then K.Hud.PhoneSwitch else K.Hud.Switch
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
	UIKit.style(switch)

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

	g.Parent = player:WaitForChild("PlayerGui")
	gui = g
	ui = {
		pill = p, up = up, down = down, height = height, ring = ring, rings = rings, target = target, dist = dist, best = crownHolder, score = score,
		words = words, arm = armHolder, ticks = ticks, card = card, price = price, buy = buy, buyGlyph = buyGlyph,
		cross = cross, keys = keys, kh = kh, top = top, bottom = bottom, left = left, right = right,
		switch = switch, swGlyph = swGlyph, swLabel = switch:FindFirstChild("Label"),
		mark = mark, onGlyph = onGlyph, arrow = arrow, markDist = markDist,
	}
	shownInput, shownMode = nil, nil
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
	local pad = K.Hud.EdgePad
	local inside = onScreen and sp.Z > 0 and sp.X > pad and sp.X < vp.X - pad and sp.Y > pad and sp.Y < vp.Y - pad - 40
	local metres = math.floor((BULL - v.pos).Magnitude / K.Hud.StudsPerM + 0.5)
	text(ui.markDist, UIKit.commas(metres) .. " m")
	set(mark, true)
	set(ui.onGlyph, inside)
	set(ui.arrow, not inside)
	if inside then
		mark.Position = UDim2.fromOffset(sp.X, sp.Y)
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
		mark.Position = UDim2.fromOffset(cx + dx * k, cy + dy * k)
		ui.arrow.Rotation = math.deg(math.atan2(dx, -dy))
	end
end

local function step()
	local SC = controller()
	local v = SC and SC.state and SC.state()
	if not gui or not v then
		return
	end
	local talk = player:GetAttribute("TalkActive") == true
	local kind = inputKind()
	drawGlyphs(kind)
	local now = os.clock()
	local last = v.last
	local ending = not v.diving and type(last) == "table" and last.result == "islet" and now - (v.lastAt or 0) < K.Hud.EndHold
	local ascent = v.phase == "ascent"

	-- the pad: the arming ring, the card
	local armAt = player:GetAttribute("SkyArm")
	local arming = type(armAt) == "number" and not ascent and not v.diving and not talk
	set(ui.arm, arming and v.offer == nil)
	if arming then
		local share = math.clamp((workspace:GetServerTimeNow() - (armAt :: number)) / K.Launch.Arm.Time, 0, 1)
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
	set(ui.pill, (v.diving or ending or ascent) and not talk)
	if v.diving or ascent then
		set(ui.up, ascent)
		set(ui.down, not ascent)
		set(ui.height, true)
		text(ui.height, UIKit.commas(v.height or 0) .. " m")
		local showRings = v.diving and not v.quest
		set(ui.ring, showRings)
		set(ui.rings, showRings)
		if showRings then
			text(ui.rings, ("%d/%d"):format(math.floor(v.rings or 0), math.floor(v.total or 0)))
		end
		set(ui.target, false)
		set(ui.dist, false)
		set(ui.best, false)
		set(ui.score, false)
	elseif ending then
		set(ui.up, false)
		set(ui.down, false)
		set(ui.height, false)
		set(ui.ring, false)
		set(ui.rings, false)
		set(ui.target, true)
		set(ui.dist, true)
		text(ui.dist, UIKit.commas(tonumber(last.dist) or 0) .. " m")
		set(ui.best, last.newBest == true)
		set(ui.score, true)
		text(ui.score, UIKit.commas(tonumber(last.score) or 0))
	end
	local firstRide = ascent and v.rideFirst == true and not talk
	set(ui.words, firstRide)
	if firstRide then
		text(ui.words, "AUTO JUMP AT THE TOP")
	end

	-- the dive: the controls, the switch, the target
	local diving = v.diving and not talk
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
		if mode ~= shownMode and ui.swLabel then
			text(ui.swLabel, if mode == "canopy" then "CUT" else "OPEN")
		end
		local want = if v.canSwitch then (if mode == "canopy" then "danger" else "on") else "disabled"
		if ui.switch:GetAttribute("Style") ~= want then
			UIKit.style(ui.switch, want)
		end
		stepTarget(v)
	else
		set(ui.mark, false)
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
