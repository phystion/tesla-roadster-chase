--!strict
-- SkydiveHud (SKYDIVE 2026-11-22, contract V; REWORKED: SKYDIVE 2 2026-11-23, contract V2 item 4; SKYDIVE 3 2026-11-26, contract
-- V3; SKYDIVE 4 2026-11-27, contract V4; RING RUN 2026-11-27, contract A2b; V5 2026-11-28, design reports/V5_design.md G5, R9,
-- D10, D11, D12, section 7, job D): the skydive's HUD in the fewest words. Reads Controllers/SkydiveController.state() and the
-- player attributes SkyArm / SkyIntro / SkyCar / SkyEvent / SkyRings / SkyPaid each frame.
-- V5 2026-11-28, what it is now:
--   * ONE RATIO: everything sits in one root Frame under a UIScale = the HUD's own UI scale (UIController's ui.scale, re-read
--     on every size change; its own rule when UIController is not there): every size below is in the HUD's units, the
--     design sizes 844 x 390 (phones) / 1280 x 720. Tablets: the readout x1.5 (ui.tabletK), the round buttons x1.3 (the HUD's
--     own BOOST rule). A TV (IsTenFootInterface, not a phone): every element inside the title-safe frame (5 % a side).
--     Screen-space reads (the target, the next ring) are divided by the scale.
--   * THE READOUT: one pill at the bottom centre: [a down chevron] the height in metres | [a ring glyph] got / need (in RING
--     RUN the event's SkyRings / SkyConfig.goal(); else this dive's count / its need; a FREE DIVE: the height alone). Reached
--     = the glyph filled and both cyan. After an islet landing it reads the end (the metres from the bull's-eye, the score, a
--     crown on a new best), as before.
--   * THE GLIDER BUTTON (SkydiveController.switch: also Space / gamepad A): one round button, its picture says what a press
--     does: free fall = OPEN, a cyan face (the SKY DIVE family) with the canopy glyph and two arrows pointing OUT; under the
--     glider = CLOSE, an amber face, the arrows pointing IN. No words. The device's key under it (keyboard a SPACE cap, gamepad
--     the A image, touch none). Dimmed for the 0.35 s debounce only. Touch: the BOOST button's size, centred on Roblox's jump
--     button's x, its bottom 12 units over that button's top (read every 0.5 s; where the button would be when it is hidden);
--     keyboard / gamepad: 76 units, its centre 200 right of the screen's centre, down on the readout's line.
--   * LAND IN TARGET (R9): once a dive, when the quest's rings are reached (view.quest, rings >= need) or in RING RUN when
--     SkyRings >= SkyConfig.goal() and SkyPaid < SkyConfig.landMark(): a gold pill with a bull's-eye and the words, centred at
--     34 % of the safe height, popping in (0.3 s), held 2.4 s, shrinking toward the target marker (0.35 s); the sting
--     (SkydiveConfig.Sfx.targetSting). From then on the islet's marker is GOLD and pulses; above the cloud band a gold edge
--     arrow points at the islet's bearing (under the band as before).
--   * GONE: the controls' cross and its words, the padlock (the glider opens at any height), the pad's card (no sale outside
--     the shop: BUY / bindBuy / BUY_ACTION), the pill under the event's bar (the readout is at the bottom).
--   * Kept: the pad's arming ring; the islet's target marker; the next ring's edge marker (SKYDIVE 4); DIVE AGAIN (RING RUN),
--     now in the HUD's units. Its own ScreenGui (DisplayOrder 48, under MissionHud's 49; inside the safe area: ScreenInsets
--     CoreUISafeInsets); hidden during a talk, the film and while the car is owed (SkyCar). Strokes are a darker shade of their
--     fill, on its edge (BorderStrokePosition Center). The camera is never turned.
-- API: SkydiveHud.again(); SkydiveHud.metrics(class) / SkydiveHud.layout(class, W, H, input, jump?) (pure: the checks and this
-- file place everything from them); SkydiveHud.debug.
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
local okSfx, SkySfxMod = pcall(function()
	return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SkySfx") :: any)
end)
local SkySfx: any = if okSfx and type(SkySfxMod) == "table" then SkySfxMod else { play = function() end }

local C, F = UIKit.C, UIKit.F
local frame, label, corner = UIKit.frame, UIKit.label, UIKit.corner
local K = SkydiveConfig
local KA: any = SkydiveConfig -- (blocks another builder may reshape: read with defaults)
local HUD: any = KA.Hud or {}

local SkydiveHud = {}
local player = Players.LocalPlayer
local ARM_TIME = (KA.Launch and KA.Launch.Arm and KA.Launch.Arm.Time) or 1.0
local STUDS_PER_M = HUD.StudsPerM or 2.5
local END_HOLD = HUD.EndHold or 4.5
-- colours of this HUD's own frames (UIKit's palette, each stroke a darker shade of the fill it goes round)
local PILL_FILL, PILL_STROKE = C.charcoal, Color3.fromRGB(9, 11, 13)
-- V5: the glider button's two faces (OPEN = the SKY DIVE button's cyan family; CLOSE = amber) and LAND IN TARGET's gold
local OPEN_TOP, OPEN_BOTTOM = Color3.fromRGB(168, 242, 255), Color3.fromRGB(58, 196, 240)
local OPEN_LIP, OPEN_STROKE, OPEN_INK = Color3.fromRGB(20, 112, 150), Color3.fromRGB(14, 88, 120), Color3.fromRGB(8, 40, 58)
local CLOSE_TOP, CLOSE_BOTTOM = Color3.fromRGB(255, 214, 140), Color3.fromRGB(255, 186, 70)
local CLOSE_LIP, CLOSE_STROKE, CLOSE_INK = Color3.fromRGB(140, 100, 38), Color3.fromRGB(176, 120, 36), Color3.fromRGB(70, 36, 0)
local GOLD, GOLD_STROKE, GOLD_INK = Color3.fromRGB(255, 196, 40), Color3.fromRGB(150, 104, 10), Color3.fromRGB(40, 26, 0)
local FACE_REST = Color3.fromRGB(236, 236, 236) -- (a gradient multiplies the face's colour: white while hovered)

local gui: ScreenGui? = nil
local ui: any = {}
local builtClass: string? = nil
local alignAt = -math.huge
local jumpRect: { x: number, top: number }? = nil -- Roblox's jump button in units (touch), read every 0.5 s
-- SKYDIVE 4: the next ring (read again NEXT_EVERY s; its place on the screen each frame)
local NEXT_EVERY = 0.2
local nextAt = -math.huge
local nextRow: any = nil
local shownKind: string? = "-"
local shownMode: string? = nil
local shownInput: string? = nil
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
-- V5: LAND IN TARGET (once a dive)
local POP, HOLD, SHRINK = 0.3, 2.4, 0.35
local landAt: number? = nil -- os.clock the prompt began this dive
local landGold = false -- the marker gold from then on (this dive)
local wasDiving = false

---------------------------------------------------------------------------------------------------------------------
-- V5 2026-11-28: THE NUMBERS PER DEVICE CLASS (section 7; units) AND THE LAYOUT (pure)
---------------------------------------------------------------------------------------------------------------------
-- class: "phone" | "tablet" | "pc" | "tv"
function SkydiveHud.metrics(class: string): any
	local phone, tablet = class == "phone", class == "tablet"
	local T15 = if tablet then 1.5 else 1 -- (ui.tabletK: the HUD's touch things on tablets)
	local TB = if tablet then 1.3 else 1 -- (the HUD's round touch buttons on tablets)
	return {
		readH = (if phone then 34 else 40) * T15, readT = (if phone then 22 else 26) * T15, readOff = if phone then 6 else 10,
		-- the touch button = the HUD's BOOST button (Hud.buildBottom: (phone 84, else 92) x 1.3 on tablets); else 76
		touchBtn = (if phone then 84 else 92) * TB, btn = 76, keyCap = 34, keyPad = 42, keyGap = 6, jumpGap = 12, btnRight = 200, -- (V5 ROUND 2: the key 24 / 30 -> 34 / 42, under the button)
		promptH = if phone then 46 else 56, promptT = if phone then 24 else 30, promptAt = 0.34,
		mark = 40 * TB, ringBox = 60, ringPad = 46,
		againW = (if phone then 150 elseif tablet then 150 * 1.3 else 184), againH = (if phone then 54 elseif tablet then 54 * 1.3 else 64),
		againLip = if phone then 5 else 6, againBottom = if phone then 52 elseif tablet then 18 else 56,
		arm = if phone then 84 else 104,
		safe = if class == "tv" then 0.05 else 0, -- (a share of the width / height a side: the TV's title-safe frame)
	}
end

-- the jump button where Roblox puts it (TouchGui: small screens 70 px at (W - 95, H - 90), else 120 px at (W - 170, H - 210)),
-- in px of the screen; used only when the real one cannot be read
function SkydiveHud.defaultJump(screenW: number, screenH: number): (number, number, number)
	local small = math.min(screenW, screenH) <= 500
	local js = if small then 70 else 120
	local x, y = if small then screenW - 95 else screenW - 170, if small then screenH - 90 else screenH - 210
	return x + js / 2, y, js -- (centre x, top, size)
end

-- every element's box in units in the root (W x H units): { x0, y0, x1, y1 }. input = "Touch" | "Keyboard" | "Gamepad";
-- jump = { x = centre x, top } in units (touch). The readout's width is an estimate (its text sets it at run time).
function SkydiveHud.layout(class: string, W: number, H: number, input: string, jump: any?): any
	local M = SkydiveHud.metrics(class)
	local sx, sy = W * M.safe, H * M.safe
	local cx = W / 2
	local out: any = { M = M, safeBox = { sx, sy, W - sx, H - sy } }
	local rb = H - sy - M.readOff
	local rw = 10.5 * M.readT + 28
	out.readout = { cx - rw / 2, rb - M.readH, cx + rw / 2, rb }
	local d, keyH
	if input == "Touch" then
		d, keyH = M.touchBtn, 0
		local jx = if jump then jump.x else W - 60
		local jt = if jump then jump.top else H - 90
		local lip = math.floor(d * 0.06 + 0.5)
		local bottom = jt - M.jumpGap -- (the lip's bottom)
		out.button = { jx - d / 2, bottom - lip - d, jx + d / 2, bottom }
	else
		d = M.btn
		keyH = if input == "Gamepad" then M.keyPad else M.keyCap
		local lip = math.floor(d * 0.06 + 0.5)
		-- V5 ROUND 2 2026-11-28 (the user, on PC: "cant see keybind on pc -> obviously keybinds only for pc/console and not
		-- ipad/phone"): the key stands WHOLE under the button (it rode half over the face's bottom edge, 24 units of dark cap
		-- with 9 px words: not seen), keyGap under the lip, its bottom on the readout's line; a light cap with dark words
		-- (placeButton). Touch has no key (above).
		local gap = M.keyGap or 6
		local faceBottom = rb - keyH - gap - lip
		local bx = cx + M.btnRight
		out.button = { bx - d / 2, faceBottom - d, bx + d / 2, faceBottom + lip }
		local kw = if input == "Gamepad" then keyH / 2 else keyH * 1.25 -- (the A image is square; a SPACE cap 2.5 x its height: UIKit.keycap)
		out.key = { bx - kw, faceBottom + lip + gap, bx + kw, faceBottom + lip + gap + keyH }
	end
	out.btnD, out.keyH = d, keyH
	local pw = 40 + 14 * 0.66 * M.promptT + 40
	local pcy = H * M.promptAt
	out.prompt = { cx - pw / 2, pcy - M.promptH / 2, cx + pw / 2, pcy + M.promptH / 2 }
	local ab = H - sy - M.againBottom
	out.again = { cx - M.againW / 2, ab - M.againH - M.againLip, cx + M.againW / 2, ab }
	out.ringPad = M.ringPad + math.max(sx, sy)
	return out
end

local uiMod: any = nil
local function classNow(): (string, any)
	if uiMod == nil then
		pcall(function()
			local m = script.Parent:FindFirstChild("UIController")
			uiMod = if m then require(m :: any) else nil
		end)
	end
	local UI: any = uiMod
	local okTen, ten = pcall(function()
		return GuiService:IsTenFootInterface()
	end)
	local g = gui
	local cam = workspace.CurrentCamera -- (before the gui exists: the screen as the estimate)
	local abs = if g then g.AbsoluteSize elseif cam then cam.ViewportSize else Vector2.new(1280, 720)
	local phone = if UI and type(UI.phone) == "boolean" then UI.phone else math.min(abs.X, abs.Y) < 520
	local tablet = if UI and type(UI.tablet) == "boolean" then UI.tablet else (UserInputService.TouchEnabled and not phone)
	local class = if phone then "phone" elseif tablet then "tablet" elseif okTen and ten then "tv" else "pc"
	return class, UI
end

-- the HUD's UI scale (UIController's; its own rule when there is none)
local function scaleNow(UI: any): number
	if UI and type(UI.scale) == "number" and UI.scale > 0 then
		return UI.scale
	end
	local g = gui
	local abs = if g then g.AbsoluteSize else Vector2.new(1280, 720)
	if abs.X < 10 or abs.Y < 10 then
		return 1
	end
	local phone = math.min(abs.X, abs.Y) < 520
	local dx, dy = if phone then 844 else 1280, if phone then 390 else 720
	local s = math.clamp(math.min(abs.X / dx, abs.Y / dy), 0.5, 3.2)
	local okTen, ten = pcall(function()
		return GuiService:IsTenFootInterface()
	end)
	if okTen and ten and not phone then
		s = math.min(3.2, s * 1.15)
	end
	return s
end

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
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Touch" else "Keyboard"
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
local function pos(o: GuiObject, p: UDim2)
	if o.Position ~= p then
		o.Position = p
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
local function ringGlyph(parent: Instance, s: number, order: number, c: Color3?): (Frame, Frame, UIStroke)
	local h = frame(parent, { Size = UDim2.fromOffset(s, s), LayoutOrder = order })
	local ring = frame(h, { Name = "Ring", Size = UDim2.fromOffset(s - 4, s - 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	corner(ring, "full")
	local st = UIKit.stroke(ring, c or C.cyan, math.max(2, math.floor(s * 0.12)))
	local d = math.max(4, math.floor(s * 0.42))
	local fill = frame(h, {
		Name = "Fill", Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 0, BackgroundColor3 = c or C.cyan, Visible = false,
	})
	corner(fill, "full")
	return h, fill, st
end
local function targetGlyph(parent: Instance, s: number, order: number, ring: Color3?, dotC: Color3?): (Frame, UIStroke, Frame)
	local h, _, st = ringGlyph(parent, s, order, ring or C.white)
	local dot = frame(h, { Name = "Dot", Size = UDim2.fromOffset(math.floor(s * 0.34), math.floor(s * 0.34)), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 0, BackgroundColor3 = dotC or C.red })
	corner(dot, "full")
	return h, st, dot
end

-- the canopy glyph (the SKY DIVE button's drawing: a dome, three lines, the jumper) in `ink`, `gd` units, and two small
-- arrows beside the dome (OPEN: pointing out; CLOSE: pointing in)
local function canopyGlyph(parent: Instance, gd: number, ink: Color3, z: number): any
	local chute = frame(parent, { Name = "Chute", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromOffset(gd, gd), ZIndex = z })
	local dome = frame(chute, { Name = "Dome", Size = UDim2.fromOffset(gd, gd / 2), ClipsDescendants = true, ZIndex = z })
	local disc = frame(dome, { Name = "Disc", Size = UDim2.fromOffset(gd, gd), BackgroundColor3 = ink, BackgroundTransparency = 0, ZIndex = z })
	corner(disc, "full")
	local thick = math.max(2, math.floor(gd * 0.08 + 0.5))
	local inked: { GuiObject } = { disc }
	local function line(cx: number, cy: number, len: number, rot: number)
		table.insert(inked, frame(chute, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(cx, cy), Size = UDim2.fromOffset(math.floor(len * gd + 0.5), thick), Rotation = rot,
			BackgroundColor3 = ink, BackgroundTransparency = 0, ZIndex = z,
		}))
	end
	line(0.29, 0.68, 0.55, 41)
	line(0.71, 0.68, 0.55, -41)
	line(0.5, 0.68, 0.36, 90)
	local jd = math.max(4, math.floor(gd * 0.22 / 2 + 0.5) * 2)
	local jumper = frame(chute, { Name = "Jumper", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromOffset(jd, jd), BackgroundColor3 = ink, BackgroundTransparency = 0, ZIndex = z })
	corner(jumper, "full")
	table.insert(inked, jumper)
	-- the two arrows (chevrons) at the dome's sides
	local as = math.max(8, math.floor(gd * 0.42))
	local at = math.max(2, math.floor(as * 0.2))
	local arrows = {}
	for _, side in { -1, 1 } do
		for _, dir in { "left", "right" } do
			local ch = UIKit.chevron(chute, dir, as, at, ink, UDim2.new(0.5, side * (gd * 0.5 + as * 0.42), 0.22, 0))
			ch.Name = "Arrow" .. (if side < 0 then "L" else "R") .. dir
			ch.ZIndex = z
			for _, b in ch:GetChildren() do
				if b:IsA("GuiObject") then
					b.ZIndex = z
					table.insert(inked, b)
				end
			end
			arrows[(if side < 0 then "L" else "R") .. dir] = ch
		end
	end
	return { chute = chute, inked = inked, arrows = arrows }
end

local function pill(parent: Instance, name: string, h: number): Frame
	local p = frame(parent, {
		Name = name, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), AutomaticSize = UIKit.X, Size = UDim2.fromOffset(0, h),
		BackgroundTransparency = 0.25, BackgroundColor3 = PILL_FILL, Visible = false,
	})
	corner(p, "full")
	edgeStroke(p, PILL_STROKE, 1.5)
	UIKit.pad(p, math.floor(h * 0.4), math.floor(h * 0.4), 0, 0)
	UIKit.list(p, "x", math.floor(h * 0.22), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	return p
end

local function build(class: string)
	if gui and gui.Parent and builtClass == class then
		return
	end
	if gui then
		gui:Destroy()
		gui = nil
		if againBound then
			ContextActionService:UnbindAction(AGAIN_ACTION)
			againBound = false
		end
	end
	builtClass = class
	local M = SkydiveHud.metrics(class)
	local g = Instance.new("ScreenGui")
	g.Name = "SkydiveHud"
	g.DisplayOrder = 48
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = false
	pcall(function()
		g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- (inside a phone's safe area: the notch, the home bar)
	end)
	-- THE ROOT: every size below is in the HUD's units (its UIScale = the HUD's UI scale)
	local root = frame(g, { Name = "Root", Size = UDim2.fromOffset(1280, 720) })
	local scale = Instance.new("UIScale")
	scale.Name = "Scale"
	scale.Parent = root
	local TEXT = M.readT
	local glyph = math.floor(TEXT * 0.85)
	-- THE READOUT: the height and the rings; the end readout
	local p = pill(root, "Pill", M.readH)
	local down = frame(p, { Name = "Down", Size = UDim2.fromOffset(glyph, glyph), LayoutOrder = 1 })
	UIKit.chevron(down, "down", glyph, math.max(2, math.floor(glyph * 0.14)), C.cyan, UDim2.fromScale(0.5, 0.5))
	local height = label(p, "", TEXT, F.display, C.silver, { Name = "Height", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	local gap = frame(p, { Name = "Gap", Size = UDim2.fromOffset(math.floor(TEXT * 0.25), glyph), LayoutOrder = 3 })
	local ring, ringFill = ringGlyph(p, glyph, 4)
	local rings = label(p, "", TEXT, F.display, C.silver, { Name = "Rings", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 5 })
	local target = targetGlyph(p, glyph, 6)
	local dist = label(p, "", TEXT, F.display, C.silver, { Name = "Dist", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 7 })
	local crownHolder = frame(p, { Name = "Best", Size = UDim2.fromOffset(glyph, glyph), LayoutOrder = 8 })
	pcall(UIKit.crownIcon, crownHolder, glyph, C.cyan, UDim2.fromScale(0.5, 0.5))
	local score = label(p, "", TEXT, F.display, C.cyan, { Name = "Score", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 9 })

	-- the arming ring (on a pad): ticks lit clockwise
	local armD = M.arm
	local armHolder = frame(root, { Name = "Arm", Size = UDim2.fromOffset(armD, armD), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Visible = false })
	local _, ticks = UIKit.tickRing(armHolder, armD, 28, 4, math.floor(armD * 0.13))
	local armUp = frame(armHolder, { Size = UDim2.fromOffset(armD * 0.4, armD * 0.4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	UIKit.chevron(armUp, "up", armD * 0.4, math.max(3, math.floor(armD * 0.05)), C.silver, UDim2.fromScale(0.5, 0.5))

	-- THE GLIDER BUTTON: a holder (its size set per input in step), a soft shadow, a darker lip, a round lit face with the
	-- canopy glyph, a dim disc over it for the debounce, the device's key on its bottom edge
	local sw = M.btn
	local swHolder = frame(root, { Name = "Switch", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(sw, sw), Visible = false })
	local swScale = Instance.new("UIScale")
	swScale.Parent = swHolder
	local swShadow = frame(swHolder, { Name = "Shadow", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 7), Size = UDim2.fromOffset(sw + 4, sw), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.62, ZIndex = 1 })
	corner(swShadow, "full")
	local swLip = frame(swHolder, { Name = "Lip", Position = UDim2.fromOffset(0, 5), Size = UDim2.fromOffset(sw, sw), BackgroundColor3 = OPEN_LIP, BackgroundTransparency = 0, ZIndex = 2 })
	corner(swLip, "full")
	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Text = ""
	face.AutoButtonColor = false
	face.BorderSizePixel = 0
	face.Size = UDim2.fromOffset(sw, sw)
	face.BackgroundColor3 = FACE_REST
	face.BackgroundTransparency = 0
	face.Selectable = false
	face.ZIndex = 3
	corner(face, "full")
	local faceStroke = edgeStroke(face, OPEN_STROKE, 2)
	local faceGrad = Instance.new("UIGradient")
	faceGrad.Rotation = 90
	faceGrad.Color = ColorSequence.new(OPEN_TOP, OPEN_BOTTOM)
	faceGrad.Parent = face
	face.Parent = swHolder
	local glyphBox = frame(face, { Name = "GlyphBox", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	local cg = canopyGlyph(glyphBox, math.floor(sw * 0.46 / 2) * 2, OPEN_INK, 4)
	local dim = frame(face, { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(20, 24, 30), BackgroundTransparency = 0.5, Visible = false, ZIndex = 6 })
	corner(dim, "full")
	local swGlyph = frame(swHolder, { Name = "Glyph", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 7 })
	swGlyph:SetAttribute("AllowKeyChips", true)
	UIKit.list(swGlyph, "x", 0, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local function swPress(down: boolean)
		face.Position = UDim2.fromOffset(0, if down then 4 else 0)
	end
	face.MouseButton1Down:Connect(function()
		swPress(true)
	end)
	face.MouseButton1Up:Connect(function()
		swPress(false)
	end)
	face.MouseEnter:Connect(function()
		face.BackgroundColor3 = C.white
	end)
	face.MouseLeave:Connect(function()
		face.BackgroundColor3 = FACE_REST
		swPress(false)
	end)
	face.Activated:Connect(function()
		local SC = controller()
		if SC and SC.switch then
			SC.switch()
		end
	end)

	-- SKYDIVE 4: THE NEXT RING's marker at the screen's edge: a ring glyph in its kind's colour (a darker ring round it: its
	-- outline) and an arrow beside it pointing at the ring
	local rmB = M.ringBox
	local rm = frame(root, { Name = "RingMark", Size = UDim2.fromOffset(rmB, rmB), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
	local rmD = math.floor(rmB * 0.44)
	local rmOut = frame(rm, { Name = "Outline", Size = UDim2.fromOffset(rmD + 4, rmD + 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	corner(rmOut, "full")
	local rmOutStroke = edgeStroke(rmOut, Color3.fromRGB(20, 60, 80), 8)
	local rmRing = frame(rm, { Name = "Ring", Size = UDim2.fromOffset(rmD + 4, rmD + 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 2 })
	corner(rmRing, "full")
	local rmStroke = edgeStroke(rmRing, C.cyan, 4)
	local rmArrow = UIKit.chevron(rm, "up", math.floor(rmB * 0.4), 5, C.cyan, UDim2.fromScale(0.5, 0.5))
	rmArrow.ZIndex = 2
	local rmBars = {}
	for _, b in rmArrow:GetChildren() do
		if b:IsA("Frame") then
			b.ZIndex = 2
			table.insert(rmBars, { bar = b, stroke = edgeStroke(b, Color3.fromRGB(20, 60, 80), 1.5) })
		end
	end

	-- THE TARGET: a marker on the bull's-eye / an arrow at the screen's edge, with the distance (V5: gold and pulsing once
	-- LAND IN TARGET was told)
	local mk = M.mark
	local mark = frame(root, { Name = "Target", Size = UDim2.fromOffset(mk, mk), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false })
	local markScale = Instance.new("UIScale")
	markScale.Parent = mark
	local onGlyph, onStroke, onDot = targetGlyph(mark, math.floor(mk * 0.75), 1)
	onGlyph.AnchorPoint, onGlyph.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local arrow = frame(mark, { Name = "Arrow", Size = UDim2.fromOffset(math.floor(mk * 0.85), math.floor(mk * 0.85)), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	local arrowCh = UIKit.chevron(arrow, "up", math.floor(mk * 0.85), math.max(3, math.floor(mk * 0.125)), C.white, UDim2.fromScale(0.5, 0.5))
	local arrowBars = {}
	for _, b in arrowCh:GetChildren() do
		if b:IsA("GuiObject") then
			table.insert(arrowBars, b)
		end
	end
	local markDist = label(mark, "", math.floor(TEXT * 0.62), F.display, C.white, {
		Name = "Dist", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 2), Size = UDim2.fromOffset(110, TEXT), TextXAlignment = Enum.TextXAlignment.Center,
	})
	markDist.TextStrokeTransparency = 0.3
	markDist.TextStrokeColor3 = Color3.fromRGB(20, 23, 27)

	-- V5: LAND IN TARGET: a gold pill, a bull's-eye glyph, the words (the user's), dark ink; its own UIScale pops it
	local prompt = frame(root, {
		Name = "LandTarget", AnchorPoint = Vector2.new(0.5, 0.5), AutomaticSize = UIKit.X, Size = UDim2.fromOffset(0, M.promptH),
		BackgroundTransparency = 0, BackgroundColor3 = GOLD, Visible = false, ZIndex = 20,
	})
	corner(prompt, "full")
	edgeStroke(prompt, GOLD_STROKE, 2.5)
	UIKit.pad(prompt, math.floor(M.promptH * 0.36), math.floor(M.promptH * 0.5), 0, 0)
	UIKit.list(prompt, "x", math.floor(M.promptH * 0.2), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local promptScale = Instance.new("UIScale")
	promptScale.Parent = prompt
	local pg = math.floor(M.promptH * 0.62)
	local bull = targetGlyph(prompt, pg, 1, GOLD_INK, GOLD_INK)
	bull.ZIndex = 21
	label(prompt, "LAND IN TARGET", M.promptT, F.display, GOLD_INK, { Name = "Words", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 21 })

	-- RING RUN 2026-11-27: DIVE AGAIN, in the SKY DIVE button's look (its colours, its lip, its shadow, its well), no word;
	-- V5: in the HUD's units (section 7)
	local adh, alip, adw = M.againH, M.againLip, M.againW
	local INK, WELL = OPEN_INK, Color3.fromRGB(22, 122, 162)
	local again = frame(root, { Name = "DiveAgain", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(adw, adh + alip), Visible = false })
	local againScale = Instance.new("UIScale")
	againScale.Parent = again
	local ashadow = frame(again, {
		Name = "Shadow", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, alip + 4), Size = UDim2.fromOffset(adw + 6, adh),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.62, ZIndex = 1,
	})
	corner(ashadow, "full")
	local alipF = frame(again, { Name = "Lip", Position = UDim2.fromOffset(0, alip), Size = UDim2.fromOffset(adw, adh), BackgroundColor3 = OPEN_LIP, BackgroundTransparency = 0, ZIndex = 2 })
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
	edgeStroke(aface, OPEN_STROKE, 2) -- (a darker shade of the face)
	local agrad = Instance.new("UIGradient")
	agrad.Rotation = 90
	agrad.Color = ColorSequence.new(OPEN_TOP, OPEN_BOTTOM)
	agrad.Parent = aface
	aface.Parent = again
	local arow = frame(aface, { Name = "Row", Size = UDim2.fromScale(1, 1), ZIndex = 4 })
	UIKit.list(arow, "x", math.floor(adh * 0.14), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	-- the well and its ring (a circle's outline, white)
	local awd = math.floor(adh * 0.68 / 2) * 2
	local awell = frame(arow, { Name = "Well", Size = UDim2.fromOffset(awd, awd), BackgroundColor3 = WELL, BackgroundTransparency = 0, LayoutOrder = 1, ZIndex = 4 })
	corner(awell, "full")
	edgeStroke(awell, OPEN_STROKE, 1.5)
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
		M = M, root = root, scale = scale, W = 1280, H = 720, s = 1,
		pill = p, down = down, height = height, gap = gap, ring = ring, ringFill = ringFill, rings = rings, target = target, dist = dist,
		best = crownHolder, score = score, arm = armHolder, ticks = ticks,
		switch = swHolder, swScale = swScale, swShadow = swShadow, swLip = swLip, face = face, faceStroke = faceStroke, faceGrad = faceGrad,
		glyphBox = glyphBox, canopy = cg, dim = dim, swGlyph = swGlyph, swD = -1,
		mark = mark, markScale = markScale, onGlyph = onGlyph, onStroke = onStroke, onDot = onDot, arrow = arrow, arrowBars = arrowBars, markDist = markDist, gold = false,
		ringMark = rm, rmStroke = rmStroke, rmOutStroke = rmOutStroke, rmArrow = rmArrow, rmBars = rmBars,
		prompt = prompt, promptScale = promptScale,
		again = again, againFace = aface, againGlyph = aglyph, againScale = againScale, againUp = aup, againWell = awell, -- RING RUN 2026-11-27
	}
	againKind = nil
	shownInput, shownMode = nil, nil
	alignAt = -math.huge
	shownKind = "-"
end

-- the root at the gui's size in units, its scale the HUD's; true when something changed
local function fit(UI: any)
	local g = gui
	if not g then
		return
	end
	local s = scaleNow(UI)
	local abs = g.AbsoluteSize
	local W, H = math.max(1, abs.X / s), math.max(1, abs.Y / s)
	if math.abs(s - ui.s) > 1e-4 or math.abs(W - ui.W) > 0.01 or math.abs(H - ui.H) > 0.01 then
		ui.s, ui.W, ui.H = s, W, H
		ui.scale.Scale = s
		ui.root.Size = UDim2.fromOffset(W, H)
		alignAt = -math.huge
		shownInput = nil
	end
end

-- a screen point (WorldToViewportPoint: px from the window's top-left) in this root's units
local function toUnits(x: number, y: number): (number, number)
	local g = gui
	local inset = GuiService:GetGuiInset()
	local ox, oy = 0, inset.Y
	if g then
		ox, oy = g.AbsolutePosition.X, g.AbsolutePosition.Y + inset.Y
	end
	local s = ui.s
	return (x - ox) / s, (y - oy) / s
end

-- touch: Roblox's own jump button in units (its real Absolute* when shown; where it would be when hidden), every 0.5 s
local function readJump(): any
	local now = os.clock()
	if now - alignAt < 0.5 and jumpRect then
		return jumpRect
	end
	alignAt = now
	local g = gui
	if not g then
		return nil
	end
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local tg = pg and pg:FindFirstChild("TouchGui")
	local jb = tg and tg:FindFirstChild("JumpButton", true)
	local s = ui.s
	if jb and jb:IsA("GuiObject") and jb.Visible and jb.AbsoluteSize.X > 8 then
		local cx = jb.AbsolutePosition.X + jb.AbsoluteSize.X / 2 - g.AbsolutePosition.X
		local top = jb.AbsolutePosition.Y - g.AbsolutePosition.Y
		jumpRect = { x = cx / s, top = top / s }
	else
		-- (hidden: where Roblox puts it; its frame is the screen under the top bar)
		local cam = workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else g.AbsoluteSize
		local inset = GuiService:GetGuiInset()
		local cx, top = SkydiveHud.defaultJump(vp.X, vp.Y - inset.Y)
		jumpRect = { x = (cx - g.AbsolutePosition.X) / s, top = (top - g.AbsolutePosition.Y) / s }
	end
	return jumpRect
end

-- the glider button's face for a mode ("fall" = OPEN, cyan, arrows out; "canopy" = CLOSE, amber, arrows in)
local function paintButton(mode: string)
	local open = mode ~= "canopy"
	ui.faceGrad.Color = ColorSequence.new(if open then OPEN_TOP else CLOSE_TOP, if open then OPEN_BOTTOM else CLOSE_BOTTOM)
	ui.faceStroke.Color = if open then OPEN_STROKE else CLOSE_STROKE
	ui.swLip.BackgroundColor3 = if open then OPEN_LIP else CLOSE_LIP
	local ink = if open then OPEN_INK else CLOSE_INK
	for _, o in ui.canopy.inked do
		o.BackgroundColor3 = ink
	end
	local A = ui.canopy.arrows
	-- OPEN: the left arrow points left, the right one right (out); CLOSE: the reverse (in)
	set(A.Lleft, open)
	set(A.Rright, open)
	set(A.Lright, not open)
	set(A.Rleft, not open)
end

-- the button's size and place for the input in use, and its key
local function placeButton(kind: string, L: any)
	local d = L.btnD
	if ui.swD ~= d then
		ui.swD = d
		local lip = math.floor(d * 0.06 + 0.5)
		ui.switch.Size = UDim2.fromOffset(d, d + lip)
		ui.face.Size = UDim2.fromOffset(d, d)
		ui.swLip.Size = UDim2.fromOffset(d, d)
		ui.swLip.Position = UDim2.fromOffset(0, lip)
		ui.swShadow.Size = UDim2.fromOffset(d + 4, d)
		ui.swShadow.Position = UDim2.new(0.5, 0, 0, lip + 2)
		local gd = math.floor(d * 0.46 / 2) * 2
		ui.canopy.chute.Size = UDim2.fromOffset(gd, gd)
		ui.canopy.chute:FindFirstChild("Dome").Size = UDim2.fromOffset(gd, gd / 2)
		ui.canopy.chute:FindFirstChild("Dome"):FindFirstChild("Disc").Size = UDim2.fromOffset(gd, gd)
	end
	local b = L.button
	pos(ui.switch, UDim2.fromOffset(math.floor((b[1] + b[3]) / 2 + 0.5), math.floor(b[4] + 0.5)))
	if shownInput ~= kind then
		shownInput = kind
		for _, c in ui.swGlyph:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		if kind == "Keyboard" then
			-- V5 ROUND 2: a LIGHT cap with dark words (the game's dark cap was lost against the dive's sky and the button's lip);
			-- its edge a darker shade of its face
			local cap = UIKit.keycap(ui.swGlyph, "SPACE", L.M.keyCap, 1)
			cap.BackgroundColor3 = Color3.fromRGB(244, 247, 251)
			local st = cap:FindFirstChildOfClass("UIStroke")
			if st then
				st.Color = Color3.fromRGB(128, 138, 154)
				st.Transparency = 0
				st.Thickness = 1.5
			end
			for _, c in cap:GetChildren() do
				if c:IsA("TextLabel") then
					c.TextColor3 = Color3.fromRGB(16, 24, 38)
					c.TextSize = math.floor(L.M.keyCap * 0.44)
				elseif c:IsA("Frame") then
					c.BackgroundColor3 = Color3.fromRGB(168, 178, 194) -- (the cap's lower lip)
					c.BackgroundTransparency = 0
				end
			end
		elseif kind == "Gamepad" then
			UIKit.padImage(ui.swGlyph, Enum.KeyCode.ButtonA, L.M.keyPad, 1)
		end
		set(ui.swGlyph, kind ~= "Touch") -- (never on a phone or tablet: the button itself is the control there)
		local keyH = L.keyH or 0
		local lipU = math.floor(d * 0.06 + 0.5)
		ui.swGlyph.Size = UDim2.fromOffset(0, math.max(1, keyH))
		ui.swGlyph.Position = UDim2.new(0.5, 0, 0, d + lipU + (L.M.keyGap or 6) + keyH / 2)
	end
end

local BULL = Vector3.new(K.Land.Islet.x, K.Land.Islet.top, K.Land.Islet.z)

-- the islet's marker: on the bull's-eye while it is on screen, else an arrow at the edge (forceEdge: always the arrow, the
-- islet's bearing: above the band, where the islet cannot be seen)
local function stepTarget(v: any, forceEdge: boolean)
	local cam = workspace.CurrentCamera
	local mark: Frame = ui.mark
	if not cam or not v.pos then
		set(mark, false)
		return
	end
	local sp, onScreen = cam:WorldToViewportPoint(BULL)
	local ux, uy = toUnits(sp.X, sp.Y)
	local W, H = ui.W, ui.H
	local pad = ui.M.ringPad + math.max(W, H) * ui.M.safe
	local inside = not forceEdge and onScreen and sp.Z > 0 and ux > pad and ux < W - pad and uy > pad and uy < H - pad - 40
	local metres = math.floor((BULL - v.pos).Magnitude / STUDS_PER_M + 0.5)
	text(ui.markDist, UIKit.commas(metres) .. " m")
	set(mark, true)
	set(ui.onGlyph, inside)
	set(ui.arrow, not inside)
	if inside then
		mark.Position = UDim2.fromOffset(ux, uy)
	else
		-- the way to it on the screen (behind the camera: mirrored), put on the screen's inset edge
		local cx, cy = W / 2, H / 2
		local dx, dy = ux - cx, uy - cy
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

-- V5: the marker's look: white with a red dot, or GOLD (LAND IN TARGET told) and pulsing
local function goldMarker(on: boolean)
	if ui.gold ~= on then
		ui.gold = on
		ui.onStroke.Color = if on then GOLD else C.white
		ui.onDot.BackgroundColor3 = if on then GOLD_STROKE else C.red
		for _, b in ui.arrowBars do
			b.BackgroundColor3 = if on then GOLD else C.white
		end
		color(ui.markDist, if on then GOLD else C.white)
		if not on then
			ui.markScale.Scale = 1
		end
	end
	if on then
		ui.markScale.Scale = 1 + 0.12 * (0.5 + 0.5 * math.sin(os.clock() * 2 * math.pi / 0.9))
	end
end

-- SKYDIVE 4: THE NEXT RING: read again NEXT_EVERY s (the rings not passed, the diver's place); its place on the screen each
-- frame (a moving ring where Skydive.ringCF has it now). Nothing while it is on screen.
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
	local sp = cam:WorldToViewportPoint(at)
	local depth = -cam.CFrame:PointToObjectSpace(at).Z
	local ux, uy = toUnits(sp.X, sp.Y)
	local W, H = ui.W, ui.H
	local pad = ui.M.ringPad + math.max(W, H) * ui.M.safe
	local inside, x, y, rot = SkydiveView.edgeMark(ux, uy, depth, W, H, pad, 40)
	if inside then
		set(rm, false)
		return
	end
	kindTint(row.kind)
	rm.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
	local a = math.rad(rot)
	local r = ui.M.ringBox * 0.38
	ui.rmArrow.Rotation = rot
	ui.rmArrow.Position = UDim2.new(0.5, math.floor(math.sin(a) * r + 0.5), 0.5, math.floor(-math.cos(a) * r + 0.5))
	set(rm, true)
end

local SKY_BOTTOM = SkydiveView.sky().Band.bottom

local function hideAll()
	set(ui.arm, false)
	set(ui.pill, false)
	set(ui.switch, false)
	set(ui.mark, false)
	set(ui.ringMark, false)
	set(ui.prompt, false)
end

---------------------------------------------------------------------------------------------------------------------
-- RING RUN 2026-11-27: DIVE AGAIN; V5: the event's numbers (SkyConfig.goal / landMark)
---------------------------------------------------------------------------------------------------------------------
local netMod: any = nil
local skyMod: any = nil
local function sky(): any
	if skyMod == nil then
		local ok, mod = pcall(function(): any
			local aa = ReplicatedStorage:WaitForChild("Shared"):FindFirstChild("AdminAbuse")
			local m = aa and aa:FindFirstChild("SkyConfig")
			return if m then require(m :: any) else nil
		end)
		skyMod = if ok and type(mod) == "table" then mod else false
	end
	return skyMod or nil
end
local function minLeft(): number
	local S = sky()
	local again = S and S.Again
	return (type(again) == "table" and tonumber(again.MinLeft)) or AGAIN_MIN_LEFT
end
-- V5: RING RUN's goal (20) and the landing's mark (10), from SkyConfig with defaults
local function skyGoal(): number
	local S = sky()
	if S and type(S.goal) == "function" then
		local ok, n = pcall(S.goal)
		if ok and type(n) == "number" then
			return n
		end
	end
	return (S and tonumber(S.Goal)) or 20
end
local function skyLandMark(): number
	local S = sky()
	if S and type(S.landMark) == "function" then
		local ok, n = pcall(S.landMark)
		if ok and type(n) == "number" then
			return n
		end
	end
	return 10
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

local function stepAgain(kind: string, L: any)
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
	pos(again, UDim2.fromOffset(math.floor((L.again[1] + L.again[3]) / 2 + 0.5), math.floor(L.again[4] + 0.5)))
	if againKind ~= kind then
		againKind = kind
		for _, c in ui.againGlyph:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
		local phone = ui.M.readOff == 6
		if kind == "Keyboard" then
			UIKit.keycap(ui.againGlyph, "U", if phone then 24 else 28, 1)
		elseif kind == "Gamepad" then
			UIKit.padImage(ui.againGlyph, AGAIN_PAD, if phone then 28 else 34, 1)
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

---------------------------------------------------------------------------------------------------------------------
-- V5: LAND IN TARGET
---------------------------------------------------------------------------------------------------------------------
-- may the prompt be told now (a course dive, this dive's count against its need in the quest, or RING RUN's goal before the
-- landing's mark is paid)
local function landWanted(v: any): boolean
	if not v.diving or v.free == true then
		return false
	end
	if v.quest == true and (tonumber(v.rings) or 0) >= math.max(1, tonumber(v.need) or 20) then
		return true
	end
	if player:GetAttribute("SkyEvent") == true then
		local got = tonumber(player:GetAttribute("SkyRings")) or 0
		local paid = tonumber(player:GetAttribute("SkyPaid")) or 0
		return got >= skyGoal() and paid < skyLandMark()
	end
	return false
end
SkydiveHud.landWanted = landWanted -- (checks)

local function backOut(x: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
end

local function stepPrompt(L: any)
	local p: Frame = ui.prompt
	local t0 = landAt
	if not t0 then
		set(p, false)
		return
	end
	local t = os.clock() - t0
	local b = L.prompt
	local cx, cy = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
	if t >= POP + HOLD + SHRINK then
		set(p, false)
		return
	end
	set(p, true)
	local k, x, y = 1, cx, cy
	if t < POP then
		k = math.max(0.01, backOut(t / POP))
	elseif t > POP + HOLD then
		-- shrinking toward the target marker (where it is shown), else in place
		local f = (t - POP - HOLD) / SHRINK
		f = f * f
		k = math.max(0.05, 1 - 0.85 * f)
		local m: Frame = ui.mark
		if m.Visible then
			x = cx + (m.Position.X.Offset - cx) * f
			y = cy + (m.Position.Y.Offset - cy) * f
		end
	end
	ui.promptScale.Scale = k
	pos(p, UDim2.fromOffset(x, y))
end

---------------------------------------------------------------------------------------------------------------------
-- EACH FRAME
---------------------------------------------------------------------------------------------------------------------
-- the layout, made again only when what it depends on changed (no tables made per frame)
local layoutKey = { class = "", W = -1, H = -1, kind = "", jx = -1, jt = -1 }
local layoutNow: any = nil
local function layoutFor(class: string, kind: string): any
	local j = if kind == "Touch" then readJump() else nil
	local jx, jt = if j then j.x else -1, if j then j.top else -1
	local k = layoutKey
	if layoutNow == nil or k.class ~= class or k.W ~= ui.W or k.H ~= ui.H or k.kind ~= kind or k.jx ~= jx or k.jt ~= jt then
		k.class, k.W, k.H, k.kind, k.jx, k.jt = class, ui.W, ui.H, kind, jx, jt
		layoutNow = SkydiveHud.layout(class, ui.W, ui.H, kind, j)
	end
	return layoutNow
end

local function step()
	local class, UI = classNow()
	build(class)
	fit(UI)
	local SC = controller()
	local v = SC and SC.state and SC.state()
	local kind = inputKind()
	local L = layoutFor(class, kind)
	if gui and ui.again then
		stepAgain(kind, L) -- RING RUN 2026-11-27 (before the hides below: the islet's wait for the car offers it too)
	end
	if not gui or not v then
		return
	end
	-- a new dive: LAND IN TARGET may be told again
	local diving = v.diving == true
	if diving and not wasDiving then
		landAt = nil
		landGold = false
	end
	wasDiving = diving
	-- the film (SkyIntro), a talk, or the car owed after a landing (SkyCar): nothing of this HUD
	if player:GetAttribute("TalkActive") == true or player:GetAttribute("SkyIntro") ~= nil or player:GetAttribute("SkyCar") ~= nil then
		hideAll()
		shownMode = nil
		return
	end
	local now = os.clock()
	local last = v.last
	local ending = not diving and type(last) == "table" and last.result == "islet" and now - (v.lastAt or 0) < END_HOLD

	-- the pad: the arming ring
	local armAt = player:GetAttribute("SkyArm")
	local arming = type(armAt) == "number" and not diving
	set(ui.arm, arming)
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

	-- THE READOUT (bottom centre)
	set(ui.pill, diving or ending)
	pos(ui.pill, UDim2.fromOffset(math.floor((L.readout[1] + L.readout[3]) / 2 + 0.5), math.floor(L.readout[4] + 0.5)))
	if diving then
		set(ui.down, true)
		set(ui.height, true)
		text(ui.height, UIKit.commas(v.height or 0) .. " m")
		local free = v.free == true
		set(ui.gap, not free)
		set(ui.ring, not free)
		set(ui.rings, not free)
		if not free then
			local got, need
			if player:GetAttribute("SkyEvent") == true then
				got, need = math.floor(tonumber(player:GetAttribute("SkyRings")) or 0), math.max(1, math.floor(skyGoal()))
			else
				got, need = math.floor(v.rings or 0), math.max(1, math.floor(v.need or 20))
			end
			text(ui.rings, ("%d / %d"):format(got, need))
			local reached = got >= need
			set(ui.ringFill, reached)
			color(ui.rings, if reached then C.cyan else C.silver)
		end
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

	-- THE GLIDER BUTTON, LAND IN TARGET, the target, the next ring
	local mode = if not diving then nil elseif v.phase == "canopy" then "canopy" else "fall"
	set(ui.switch, diving)
	if diving then
		placeButton(kind, L)
		if mode ~= shownMode then
			paintButton(mode :: string)
		end
		set(ui.dim, v.canSwitch ~= true) -- (the 0.35 s debounce only)
		if landAt == nil and landWanted(v) then
			landAt = now
			landGold = true
			SkySfx.play("targetSting")
		end
		local free = v.free == true
		local high = v.pos and (v.pos :: Vector3).Y > SKY_BOTTOM
		if free then
			set(ui.mark, false)
		elseif high and not landGold then
			-- (in the sky stage the islet cannot be seen)
			set(ui.mark, false)
		else
			stepTarget(v, high == true)
		end
		goldMarker(landGold and not free)
		if free then
			set(ui.ringMark, false)
		else
			stepRing(v)
		end
	else
		set(ui.mark, false)
		set(ui.ringMark, false)
		nextRow = nil
		nextAt = -math.huge
		landAt = nil
	end
	stepPrompt(L)
	shownMode = mode
end

SkydiveHud.debug = { againWanted = againWanted, landWanted = landWanted, ui = function()
	return ui
end } -- (tools)

function SkydiveHud:Init() end

function SkydiveHud:Start()
	pcall(function()
		build((classNow()))
	end)
	player.CharacterAdded:Connect(function()
		task.defer(function()
			if not (gui and gui.Parent) then
				builtClass = nil
			end
		end)
	end)
	local said: { [string]: boolean } = {}
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			-- (said once per message, never per frame)
			local m = tostring(err)
			if not said[m] then
				said[m] = true
				warn("[SkydiveHud]", m)
			end
		end
	end)
end

return SkydiveHud
