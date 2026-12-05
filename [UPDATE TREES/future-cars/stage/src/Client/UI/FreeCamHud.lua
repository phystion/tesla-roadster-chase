--!strict
-- FreeCamHud: the FREE CAM's controls on screen (Controllers/FreeCamController; numbers in Shared/FreeCamConfig.Hud).
-- Its own ScreenGui (RoadsterFreeCam, safe area, scaled like the interface) and a full-screen one behind it for the
-- fade (RoadsterFreeCamFade), up only while the free cam is on.
-- Second layout, 2026-11-14 (user, after playing the first: "use better icons for the zoom, more accurate ones for r, no
-- clue qwhat that is and the overall layout make it smoother and cleaner and opositioned right"). The first had two
-- boxes of different widths stacked at the bottom centre, faint buttons, a key under only some of them, bare - / + for
-- the zoom and an open ring for NORMAL ZOOM.
--   * One row on a soft black fade that runs the screen's whole width and thins out toward the picture (no boxes):
--     the standard photo-mode footer. Keys / controller: along the bottom edge. Touch: along the top edge (thumbs stay
--     on the stick and the round buttons below).
--   * In the row: the hints at the left (keys / controller only, three short lines: W A S D MOVE, Q DOWN, E UP /
--     mouse LOOK, wheel ZOOM / SHIFT FAST, CTRL SLOW), SPEED and ZOOM in the middle: [-] 1x [+] and [zoom out] 1.0x
--     [zoom in] (two magnifying glasses: - / + in the lens; no NORMAL ZOOM button: user, 11-14, "dont add the r it
--     makes no sense" of the R under it, then "Remove it" of the button; 1.0x is a notch the zoom stops on when
--     stepped past, FreeCamController setZoom), each with its word (user, 11-14:
--     "instead of click make it say Speed or Zoom dont need an icon for that": the speedometer drawing read as a
--     clock) CENTRED UNDER ITS NUMBER, on the line of the key glyphs (user, 11-14: "make speed and zoom centered under
--     the x for each one instead of off to side"; before, each word stood left of its group; touch has no glyphs, so
--     the row is a word's height taller there), HIDE and EXIT at the right.
--   * Every button is the same round disc as the touch UP / DOWN / FAST (Roblox's jump-button look: a black disc at
--     50 %, a thin white ring), with LINE-DRAWN icons (DRAW below, the settings rows' style; user, 11-14: "dont use
--     gened image the style of the current ones are good". FreeCamConfig.Icons could name an image per icon, drawn over
--     its drawing once loaded: every id is ""); the numbers in the display font. A button at its end stop is dim.
--   * Keys: a button's key is under it (Z X speed, C V zoom, H hide, F exit). Controller: the
--     pad's own glyphs (D-pad left / right speed, down / up zoom, Y hide, B exit); every control is a
--     press on the pad, so nothing is selected and no cursor is needed.
--   * Touch (phone / tablet): buttons never under the interface's touch floor (x1.5 on tablets, left of Roblox's
--     leaderboard there); a round move stick bottom left, UP and DOWN discs bottom right (the GAS / BRAKE discs' sizes
--     and look) with FAST (hold) above UP (the BOOST ring's size): from UI/TouchControls.sizes, one ratio on phones and
--     tablets. A finger on the open screen looks round, two pinch the zoom (FreeCamController).
--   * HIDE CONTROLS: everything goes, the fade too; a small hint (the eye + the key / button, TAP on touch) shows for
--     FreeCamConfig.Hide.Hint s where the row was, then fades.
-- FreeCamHud.layout(ui, W, H) -> every box (design units; pure: the checks read it); .show(api) / .hide() /
-- .rebuild() / .update(state) / .setHidden(on). Checks: FreeCamHud.debugUi (a stand-in interface), .debugParent (where
-- the ScreenGuis go), .debugSize (Vector2: the screen in px).
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local Cfg = require(UIKit.Shared:WaitForChild("FreeCamConfig")) :: any

local C, F = UIKit.C, UIKit.F
local frame, label, corner, stroke, new = UIKit.frame, UIKit.label, UIKit.corner, UIKit.stroke, UIKit.new

local FreeCamHud = {}
FreeCamHud.debugUi = nil :: any
FreeCamHud.debugParent = nil :: Instance?
FreeCamHud.debugSize = nil :: Vector2?

local api: any = nil
local gui: ScreenGui? = nil
local fadeGui: ScreenGui? = nil
local built: any = nil -- { root, peek, band, speedValue, zoomValue, buttons, L, conns }
local hidden = false
local peekToken = 0
local lastState: any = nil

-- The row's discs, as button styles (UIKit.style: hover brightens the disc, the icon's drawing takes `text`).
local DARK, LIGHT = Color3.new(0, 0, 0), Color3.fromRGB(248, 248, 248) -- the jump button's two colours
UIKit.STYLE.camDisc = { bg = DARK, hover = Color3.fromRGB(46, 52, 60), bgT = 0.5, text = C.white, stroke = C.white, strokeT = 0.6 }
UIKit.STYLE.camDiscOff = { bg = DARK, hover = DARK, bgT = 0.7, text = C.muted, stroke = C.white, strokeT = 0.85 }
UIKit.STYLE.camDiscExit = { bg = DARK, hover = Color3.fromRGB(70, 28, 32), bgT = 0.5, text = C.red, stroke = C.red, strokeT = 0.25 }

local function interface(): any
	if FreeCamHud.debugUi then
		return FreeCamHud.debugUi
	end
	local ok, ui = pcall(function(): any
		return require(script.Parent:WaitForChild("UIController") :: any)
	end)
	return if ok then ui else nil
end

local function kindOf(ui: any): string
	return if ui.input == "Touch" then "Touch" elseif ui.input == "Gamepad" then "Gamepad" else "Keyboard"
end

---------------------------------------------------------------------------------------------------------------------
-- Glyphs
---------------------------------------------------------------------------------------------------------------------
-- UIKit.keycap's width for a word
local function capW(str: string, h: number): number
	return math.floor(if #str <= 1 then h elseif str == "SPACE" then h * 2.5 else h * (0.55 + 0.4 * #str))
end

local function keyText(kc: Enum.KeyCode): string?
	local t = Cfg.KeyText[kc]
	if t then
		return t
	end
	return if #kc.Name == 1 then kc.Name else nil
end

-- What a control shows under it for this device: { text } (a key), { pad } (a controller button) or nil.
local function glyphFor(name: string, kind: string): any
	if kind == "Keyboard" then
		local list = Cfg.Keys[name]
		local kc = list and list[1] -- (a control with no key has nothing under its button)
		local t = kc and keyText(kc)
		return if t then { text = t } else nil
	elseif kind == "Gamepad" then
		local kc = Cfg.Pad[name]
		return if kc then { pad = kc } else nil
	end
	return nil
end

-- The hints, in lines: { { glyphs = { { text } | { pad } | { mouse = "right" | "wheel" } }, word } }
local function hintLines(kind: string): { { any } }
	if kind == "Keyboard" then
		local K = Cfg.Keys
		local function key(name: string): any
			return { text = keyText(K[name][1]) or "?" }
		end
		return {
			{
				{ glyphs = { key("forward"), key("left"), key("back"), key("right") }, word = "MOVE" },
				{ glyphs = { key("down") }, word = "DOWN" },
				{ glyphs = { key("up") }, word = "UP" },
			},
			{
				{ glyphs = { { mouse = "right" } }, word = "LOOK" },
				{ glyphs = { { mouse = "wheel" } }, word = "ZOOM" },
			},
			{
				{ glyphs = { key("fast") }, word = "FAST" },
				{ glyphs = { key("slow") }, word = "SLOW" },
			},
		}
	elseif kind == "Gamepad" then
		local P = Cfg.Pad
		return {
			{
				{ glyphs = { { pad = Enum.KeyCode.Thumbstick1 } }, word = "MOVE" },
				{ glyphs = { { pad = Enum.KeyCode.Thumbstick2 } }, word = "LOOK" },
			},
			{
				{ glyphs = { { pad = P.down } }, word = "DOWN" },
				{ glyphs = { { pad = P.up } }, word = "UP" },
			},
			{
				{ glyphs = { { pad = P.fast } }, word = "FAST" },
				{ glyphs = { { pad = P.slow } }, word = "SLOW" },
			},
		}
	end
	return {}
end

local MOUSE_W = 0.78 -- a mouse glyph's width as a share of its height
local function glyphW(g: any, h: number): number
	if g.text then
		return capW(g.text, h)
	elseif g.mouse then
		return math.floor(h * MOUSE_W)
	end
	return h
end

local function textW(str: string, size: number, font: Enum.Font): number
	local px = if UIKit.textK ~= 1 then math.max(6, math.floor(size * UIKit.textK + 0.5)) else size
	local ok, v = pcall(function(): Vector2
		return TextService:GetTextSize(str, px, font, Vector2.new(4000, 200))
	end)
	return if ok then math.ceil(v.X) + 2 else math.ceil(#str * px * 0.7)
end

---------------------------------------------------------------------------------------------------------------------
-- Layout (pure)
---------------------------------------------------------------------------------------------------------------------
-- Every box in the interface's design units (the root is W x H). Returns
--   { kind, k (the row's shrink on a narrow screen, 1 = none), cut (Roblox's leaderboard, touch tablets),
--     bar = { y, h, b, g, chip } (the row: its top, its height with the glyphs, a button's side),
--     centre / right = { x, y, w, h } (the SPEED + ZOOM block, the HIDE + EXIT block),
--     items = { { name, kind = "label" | "button" | "value", x, y, w, h, text?, size? } } (absolute),
--     hints = { x, y, w, h, lines, glyph, text }?, band = { side = "bottom" | "top", h },
--     stick / up / down / fast = { x, y, w, h }?, word }
function FreeCamHud.layout(ui: any, W: number, H: number): any
	local kind = kindOf(ui)
	local touch = kind == "Touch"
	local B = Cfg.Hud.Bar
	local Hn = Cfg.Hud.Hints
	local P = ui.phone == true
	local dev = if P then "phone" else "other"
	local edge = B.Edge[dev]
	-- touch: the row is at the top, where Roblox's leaderboard covers the right end on tablets (UI:listCovers / listCut,
	-- design units from the right edge): it keeps left of it
	local cut = 0
	if touch and ui.listCovers and ui.listCut and ui:listCovers() then
		cut = math.max(0, tonumber(ui:listCut()) or 0)
	end
	local function make(k: number, withHints: boolean): any
		local b = B.Button[dev]
		if touch then
			b = ui:_t(b) * (ui.tabletK or 1) -- (the touch floor; tablets x their HUD touch factor, like the round buttons)
		end
		b = math.floor(b * k)
		local g = math.max(3, math.floor(B.Gap * k))
		local group = math.max(8, math.floor(B.Group * k))
		local chip = if touch then 0 else math.max(12, math.floor(B.Chip * k))
		local vw = math.floor(b * B.Value)
		local ls = math.max(8, math.floor(b * B.Label)) -- the words SPEED / ZOOM
		-- the line under the buttons: the keys / controller glyphs and the two words (touch: the words alone)
		local wordH = if touch then ls + 4 else chip
		local x = 0
		local function add(list: { any }, name: string, what: string, w: number, after: number)
			table.insert(list, { name = name, kind = what, x = x, w = w })
			x += w + after
		end
		-- A group's word, centred under its number (the last item added): user, 11-14, "make speed and zoom centered
		-- under the x for each one instead of off to side". Its box differs from the number's by a whole even amount,
		-- so the two centres are the same point.
		local function under(list: { any }, name: string, text: string)
			local v = list[#list]
			local lw = textW(text, ls, F.label)
			local w = lw + ((v.w - lw) % 2)
			table.insert(list, { name = name, kind = "label", x = v.x + (v.w - w) / 2, w = w, dy = b + B.ChipGap, h = wordH, text = text, size = ls })
		end
		local centre = {}
		add(centre, "speedDown", "button", b, g)
		add(centre, "speedValue", "value", vw, g)
		under(centre, "labelSpeed", "SPEED")
		add(centre, "speedUp", "button", b, group)
		add(centre, "zoomOut", "button", b, g)
		add(centre, "zoomValue", "value", vw, g)
		under(centre, "labelZoom", "ZOOM")
		add(centre, "zoomIn", "button", b, 0)
		local cw = x
		x = 0
		local right = {}
		add(right, "hide", "button", b, g)
		add(right, "exit", "button", b, 0)
		local rw = x
		local hints: any = nil
		if withHints and not touch then
			local gh = math.max(12, math.floor(Hn.Glyph * k))
			local ts = math.max(8, math.floor(Hn.Text * k))
			local lines = hintLines(kind)
			local w = 0
			for _, line in lines do
				local lw = 0
				for i, h in line do
					for j, gl in h.glyphs do
						lw += glyphW(gl, gh) + (if j > 1 then Hn.Key else 0)
					end
					lw += Hn.Pair + textW(h.word, ts, F.label)
					if i > 1 then
						lw += Hn.Gap
					end
				end
				w = math.max(w, lw)
			end
			hints = { w = math.ceil(w), h = #lines * gh + (#lines - 1) * Hn.Line, lines = lines, glyph = gh, text = ts }
		end
		local need = edge * 2 + cut + cw + group + rw + (if hints then hints.w + group else 0)
		return { b = b, g = g, group = group, chip = chip, word = wordH, centre = centre, cw = cw, right = right, rw = rw, hints = hints, need = need,
			rowH = b + B.ChipGap + wordH }
	end
	-- fit: shrink a little, then let the hints go, then shrink as far as it takes
	local k, withHints = 1, not touch
	local s = make(k, withHints)
	while s.need > W and k > 0.82 do
		k -= 0.02
		s = make(k, withHints)
	end
	if s.need > W and withHints then
		k, withHints = 1, false
		s = make(k, withHints)
	end
	while s.need > W and k > 0.4 do
		k -= 0.02
		s = make(k, withHints)
	end
	local top = if touch then B.Top else H - B.Bottom - s.rowH
	local L: any = { kind = kind, k = k, cut = cut }
	L.bar = { y = top, h = s.rowH, b = s.b, g = s.g, chip = s.chip, word = s.word }
	local rx = W - edge - cut - s.rw
	local lo = if s.hints then edge + s.hints.w + s.group else edge
	local hi = rx - s.group - s.cw
	local cx = math.max(lo, math.min(math.floor((W - s.cw) / 2), hi))
	L.centre = { x = cx, y = top, w = s.cw, h = s.rowH }
	L.right = { x = rx, y = top, w = s.rw, h = s.rowH }
	L.items = {}
	for _, block in { { cx, s.centre }, { rx, s.right } } do
		for _, it in block[2] do
			table.insert(L.items, { name = it.name, kind = it.kind, x = block[1] + it.x, y = top + (it.dy or 0), w = it.w, h = it.h or s.b, text = it.text, size = it.size })
		end
	end
	if s.hints then
		local hh = s.hints
		L.hints = { x = edge, y = top + math.floor((s.rowH - hh.h) / 2), w = hh.w, h = hh.h, lines = hh.lines, glyph = hh.glyph, text = hh.text }
	end
	L.band = { side = if touch then "top" else "bottom", h = math.floor((s.rowH + (if touch then B.Top else B.Bottom)) * Cfg.Hud.Fade.Band) }
	if touch then
		local T = Cfg.Hud.Touch
		local tk = ui.tabletK or 1
		local kT = T.Scale[dev]
		local ring = TouchControls.ringFor(ui)
		local _, ph, gd, _, bd = TouchControls.sizes(ui, ring)
		local m = math.floor(T.Margin[dev] * tk)
		local D = math.floor(ph * T.Stick * kT)
		local up, down, fast = math.floor(gd * kT), math.floor(bd * kT), math.floor(ring * kT)
		local pg = math.floor(10 * tk)
		L.stick = { x = m, y = H - m - D, w = D, h = D, thumb = math.floor(D * T.Thumb) }
		L.up = { x = W - m - up, y = H - m - up, w = up, h = up }
		L.down = { x = W - m - up - pg - down, y = H - m - down, w = down, h = down }
		L.fast = { x = W - m - up / 2 - fast / 2, y = H - m - up - math.floor(T.Lift * tk) - fast, w = fast, h = fast }
		L.word = math.max(8, math.floor(TouchControls.wordSize(ring) * kT))
	end
	return L
end

---------------------------------------------------------------------------------------------------------------------
-- Icons
---------------------------------------------------------------------------------------------------------------------
local function bar(h: Instance, color: Color3, w: number, ht: number, x: number, y: number, rot: number?): any
	local b = frame(h, {
		BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(w, ht),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x, 0.5, y), Rotation = rot or 0,
	})
	corner(b, "full")
	b:SetAttribute("Icon", true)
	return b
end

-- A magnifying glass (lens up left, handle down right); returns the lens' centre and its inner width.
local function glass(h: any, s: number, c: Color3): (number, number, number)
	local t = math.max(2, math.floor(s * 0.1 + 0.5))
	local d = s * 0.66
	local ox, oy = -s * 0.1, -s * 0.1
	local ring = frame(h, { Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, ox, 0.5, oy) })
	corner(ring, "full")
	stroke(ring, c, t):SetAttribute("IconStroke", true)
	bar(h, c, s * 0.3, t * 1.2, s * 0.32, s * 0.32, 45)
	return ox, oy, d - t * 2
end

-- The line drawings shown until an icon's art has loaded (and alone while its id is "").
local DRAW: { [string]: (any, number, Color3) -> () } = {
	zoomIn = function(h, s, c)
		local x, y, w = glass(h, s, c)
		local t = math.max(2, math.floor(s * 0.09 + 0.5))
		bar(h, c, w * 0.62, t, x, y)
		bar(h, c, t, w * 0.62, x, y)
	end,
	zoomOut = function(h, s, c)
		local x, y, w = glass(h, s, c)
		bar(h, c, w * 0.62, math.max(2, math.floor(s * 0.09 + 0.5)), x, y)
	end,
	hide = function(h, s, c)
		ShopIcons.draw("eye", h, s, c)
		bar(h, c, s * 0.96, math.max(2, math.floor(s * 0.1 + 0.5)), 0, 0, -38)
	end,
	exit = function(h, s, c)
		UIKit.doorIcon(h, s, c, true)
	end,
	fast = function(h, s, c)
		UIKit.boostIcon(h, s, c)
	end,
	minus = function(h, s, c)
		bar(h, c, s * 0.62, math.max(2, math.floor(s * 0.15 + 0.5)), 0, 0)
	end,
	plus = function(h, s, c)
		local t = math.max(2, math.floor(s * 0.15 + 0.5))
		bar(h, c, s * 0.62, t, 0, 0)
		bar(h, c, t, s * 0.62, 0, 0)
	end,
	eye = function(h, s, c)
		ShopIcons.draw("eye", h, s, c)
	end,
}

-- An icon, centred in its parent (pos = another place): the uploaded art over its drawing.
function FreeCamHud.icon(parent: Instance?, key: string, size: number, color: Color3, pos: UDim2?): any
	local h = frame(parent, {
		Name = "Icon_" .. key, Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5), Interactable = false,
	})
	local drawn: any = nil
	if DRAW[key] then
		drawn = frame(h, { Name = "Drawn", Size = UDim2.fromScale(1, 1), Interactable = false })
		DRAW[key](drawn, size, color)
	end
	local id = Cfg.Icons[key]
	if type(id) == "string" and id ~= "" then
		local img: any = new("ImageLabel", {
			Name = "Image", BackgroundTransparency = 1, Image = id, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1.15, 1.15), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		}, h)
		if drawn then
			-- the drawing stands in until the art has loaded (a fresh upload can take seconds; a failed load keeps it)
			local function sync()
				drawn.Visible = not img.IsLoaded
			end
			sync()
			img:GetPropertyChangedSignal("IsLoaded"):Connect(sync)
			task.spawn(function()
				for _ = 1, 40 do
					if img.IsLoaded or not img.Parent then
						break
					end
					task.wait(0.25)
				end
				if img.Parent then
					sync()
				end
			end)
		end
	end
	return h
end

-- A mouse with its right button (LOOK) or its wheel (ZOOM) lit: a hint glyph, drawn like the key caps.
local function mouseGlyph(parent: Instance, which: string, h: number, order: number?): any
	local w = math.floor(h * MOUSE_W)
	local m = frame(parent, { Name = "Mouse_" .. which, Size = UDim2.fromOffset(w, h), LayoutOrder = order or 0 })
	local body = frame(m, { Size = UDim2.new(1, -2, 1, -2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 0, BackgroundColor3 = C.raised })
	corner(body, math.floor(w * 0.45))
	stroke(body, C.silver, 1, 0.45)
	if which == "right" then
		local lit = frame(body, { BackgroundTransparency = 0, BackgroundColor3 = C.cyan, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -2, 0, 2), Size = UDim2.new(0.5, -2, 0.46, -2) })
		corner(lit, math.max(2, math.floor(w * 0.3)))
	else
		local lit = frame(body, { BackgroundTransparency = 0, BackgroundColor3 = C.cyan, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.new(0, math.max(4, math.floor(w * 0.3)), 0.4, 0) })
		corner(lit, "full")
	end
	return m
end

local function drawGlyph(parent: Instance, g: any, h: number, order: number?): any
	if g.text then
		return UIKit.keycap(parent, g.text, h, order)
	elseif g.mouse then
		return mouseGlyph(parent, g.mouse, h, order)
	end
	return UIKit.padImage(parent, g.pad, h, order)
end

---------------------------------------------------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------------------------------------------------
local ICON_OF = { speedDown = "minus", speedUp = "plus", zoomOut = "zoomOut", zoomIn = "zoomIn", hide = "hide", exit = "exit" }
local DRAWN_ONLY = { minus = true, plus = true }

local function call(name: string, ...: any)
	local fn = api and api[name]
	if type(fn) == "function" then
		fn(...)
	end
end

local PRESS: { [string]: () -> () } = {
	speedDown = function()
		call("speedStep", -1)
	end,
	speedUp = function()
		call("speedStep", 1)
	end,
	zoomOut = function()
		call("zoomStep", -1)
	end,
	zoomIn = function()
		call("zoomStep", 1)
	end,
	hide = function()
		call("setHidden", true)
	end,
	exit = function()
		call("exit", "exit")
	end,
}

local function pressInput(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

-- A round hold button in the look of the HUD's GAS / BRAKE discs (Roblox's jump button: a black disc at 50 %, a thin
-- white ring just inside its edge; held: a white disc, a dark rim, a dark glyph). glyph(btn, d) draws its picture;
-- onHold(down).
local function disc(parent: Instance, name: string, r: any, word: string, wordSize: number, glyph: (any, number) -> any, onHold: (boolean) -> (), conns: { RBXScriptConnection }): any
	local d = r.w
	local btn: any = new("TextButton", {
		Name = name, Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
		BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Size = UDim2.fromOffset(d, d), Position = UDim2.fromOffset(r.x, r.y),
	}, parent)
	corner(btn, "full")
	local inset = math.max(1, math.floor(d * 0.02 + 0.5))
	local ring = frame(btn, { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -2 * inset, 1, -2 * inset) })
	corner(ring, "full")
	local ringStroke = stroke(ring, C.white, math.max(1.5, d * 0.02), 0.6)
	local rim = frame(btn, { Name = "Rim", Size = UDim2.fromScale(1, 1), Visible = false })
	corner(rim, "full")
	stroke(rim, DARK, math.max(1.5, d * 0.022), 0.5)
	local art = glyph(btn, d)
	local text = label(btn, word, wordSize, F.display, C.white, {
		Name = "Word", TextXAlignment = UIKit.CENTER, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.71),
		Size = UDim2.new(0.84, 0, 0, wordSize + 4), TextTransparency = TouchControls.WORD_TRANSPARENCY, Interactable = false,
	})
	local held: InputObject? = nil
	local function look(down: boolean)
		if not btn.Parent then
			return
		end
		btn.BackgroundColor3 = if down then LIGHT else DARK
		btn.BackgroundTransparency = if down then 0.6 else 0.5
		ringStroke.Enabled = not down
		rim.Visible = down
		text.TextColor3 = if down then DARK else C.white
		if art and art:IsA("ImageLabel") then
			art.ImageColor3 = if down then DARK else C.white
		elseif art then
			UIKit.tint(art, if down then DARK else C.white)
		end
	end
	local function let(input: InputObject)
		if held == input then
			held = nil
			look(false)
			onHold(false)
		end
	end
	btn.InputBegan:Connect(function(input: InputObject)
		if not pressInput(input) or held then
			return
		end
		held = input
		look(true)
		onHold(true)
		local conn: RBXScriptConnection
		conn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			local s = input.UserInputState
			if s == Enum.UserInputState.End or s == Enum.UserInputState.Cancel then
				conn:Disconnect()
				let(input)
			end
		end)
		table.insert(conns, conn)
	end)
	table.insert(conns, UserInputService.InputEnded:Connect(function(input: InputObject)
		if held and (input == held or (input.UserInputType == Enum.UserInputType.MouseButton1 and held.UserInputType == Enum.UserInputType.MouseButton1)) then
			let(held)
		end
	end))
	return btn
end

local function build(ui: any, parent: Instance, W: number, H: number): any
	local L = FreeCamHud.layout(ui, W, H)
	local Hn = Cfg.Hud.Hints
	local conns: { RBXScriptConnection } = {}
	local root = frame(parent, { Name = "Controls", Size = UDim2.fromScale(1, 1), Visible = not hidden })
	local out: any = { root = root, L = L, conns = conns, buttons = {} }
	local br = L.bar

	-- the row: SPEED and ZOOM in the middle, HIDE and EXIT at the right
	for _, it in L.items do
		if it.kind == "label" then
			-- the group's word, centred under its number: SPEED / ZOOM (no icon)
			out[it.name] = label(root, it.text, it.size, F.label, C.white, {
				Name = it.name, TextXAlignment = UIKit.CENTER, Position = UDim2.fromOffset(it.x, it.y), Size = UDim2.fromOffset(it.w, it.h),
			})
		elseif it.kind == "value" then
			out[it.name] = label(root, "", math.max(9, math.floor(it.h * 0.42)), F.display, C.white, {
				Name = it.name, TextXAlignment = UIKit.CENTER, Position = UDim2.fromOffset(it.x, it.y), Size = UDim2.fromOffset(it.w, it.h),
			})
		else
			local btn = UIKit.button(root, {
				name = it.name, style = if it.name == "exit" then "camDiscExit" else "camDisc", size = UDim2.fromOffset(it.w, it.h),
				pos = UDim2.fromOffset(it.x, it.y), radius = "full", selectable = false, onActivate = PRESS[it.name],
			})
			local key = ICON_OF[it.name]
			FreeCamHud.icon(btn, key, math.floor(it.w * (if DRAWN_ONLY[key] then 0.5 else 0.64)), C.white)
			UIKit.style(btn)
			if it.name == "exit" then
				btn:SetAttribute("Sfx", "back")
			end
			out.buttons[it.name] = btn
			-- its key / controller button under it
			local g = if br.chip > 0 then glyphFor(it.name, L.kind) else nil
			if g then
				local slot = frame(root, {
					Name = "Glyph_" .. it.name, AnchorPoint = Vector2.new(0.5, 0), AutomaticSize = UIKit.X,
					Position = UDim2.fromOffset(it.x + it.w / 2, it.y + it.h + Cfg.Hud.Bar.ChipGap), Size = UDim2.fromOffset(0, br.chip),
				})
				drawGlyph(slot, g, br.chip)
			end
		end
	end

	-- the hints (keys / controller): short lines at the left, level with the row
	if L.hints then
		local hr = L.hints
		local hints = frame(root, { Name = "Hints", Position = UDim2.fromOffset(hr.x, hr.y), Size = UDim2.fromOffset(hr.w, hr.h) })
		UIKit.list(hints, "y", Hn.Line, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
		for li, line in hr.lines do
			local row = frame(hints, { Name = "Line" .. li, AutomaticSize = UIKit.X, Size = UDim2.fromOffset(0, hr.glyph), LayoutOrder = li })
			UIKit.list(row, "x", Hn.Gap, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
			for i, h in line do
				local pair = frame(row, { Name = "Hint_" .. h.word, AutomaticSize = UIKit.X, Size = UDim2.fromOffset(0, hr.glyph), LayoutOrder = i })
				UIKit.list(pair, "x", Hn.Key, nil, Enum.VerticalAlignment.Center)
				for j, g in h.glyphs do
					drawGlyph(pair, g, hr.glyph, j)
				end
				frame(pair, { Size = UDim2.fromOffset(math.max(0, Hn.Pair - 2 * Hn.Key), 1), LayoutOrder = 50 })
				label(pair, h.word, hr.text, F.label, C.white, { Name = "Word", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 51 })
			end
		end
		out.hints = hints
	end

	-- touch: the move stick and the round buttons
	if L.stick then
		local sr = L.stick
		local touch = { x = 0, z = 0, lift = 0, up = false, down = false, fast = false }
		local function push()
			touch.lift = (if touch.up then 1 else 0) - (if touch.down then 1 else 0)
			call("setTouch", touch.x, touch.z, touch.lift, touch.fast)
		end
		local pad: any = new("TextButton", {
			Name = "MoveStick", Text = "", AutoButtonColor = false, Selectable = false, BorderSizePixel = 0,
			BackgroundColor3 = DARK, BackgroundTransparency = 0.5, Size = UDim2.fromOffset(sr.w, sr.h), Position = UDim2.fromOffset(sr.x, sr.y),
		}, root)
		corner(pad, "full")
		local inset = math.max(1, math.floor(sr.w * 0.02 + 0.5))
		local ring = frame(pad, { Name = "Ring", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -2 * inset, 1, -2 * inset), Interactable = false })
		corner(ring, "full")
		stroke(ring, C.white, math.max(1.5, sr.w * 0.012), 0.6)
		for i = 0, 3 do
			local a = math.rad(i * 90)
			frame(pad, {
				BackgroundTransparency = 0.35, BackgroundColor3 = C.white, Size = UDim2.fromOffset(5, 5), AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5 + math.sin(a) * 0.4, 0.5 - math.cos(a) * 0.4), Interactable = false,
			})
		end
		local thumb = UIKit.circle(pad, sr.thumb, { BackgroundTransparency = 0.25, BackgroundColor3 = LIGHT, ZIndex = 2, Interactable = false })
		local thumbStroke = stroke(thumb, C.white, 2, 0.2)
		local travel = (sr.w - sr.thumb) / 2
		local stickInput: InputObject? = nil
		local function setStick(x: number, y: number)
			if math.abs(x) < 0.08 then
				x = 0
			end
			if math.abs(y) < 0.08 then
				y = 0
			end
			touch.x, touch.z = x, -y -- (up on the stick = forward)
			thumb.Position = UDim2.new(0.5, x * travel, 0.5, y * travel)
			thumbStroke.Color = if x ~= 0 or y ~= 0 then C.cyan else C.white
			push()
		end
		local function from(input: InputObject)
			local c = pad.AbsolutePosition + pad.AbsoluteSize / 2
			local v = (Vector2.new(input.Position.X, input.Position.Y) - c) / math.max(1, travel * (ui.scale or 1))
			if v.Magnitude > 1 then
				v = v.Unit
			end
			setStick(v.X, v.Y)
		end
		local function letGo(input: InputObject)
			if stickInput == input then
				stickInput = nil
				setStick(0, 0)
			end
		end
		pad.InputBegan:Connect(function(input: InputObject)
			if not pressInput(input) or stickInput then
				return
			end
			stickInput = input
			from(input)
			local conn: RBXScriptConnection
			conn = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
				local s = input.UserInputState
				if s == Enum.UserInputState.End or s == Enum.UserInputState.Cancel then
					conn:Disconnect()
					letGo(input)
				end
			end)
			table.insert(conns, conn)
		end)
		table.insert(conns, UserInputService.InputChanged:Connect(function(input: InputObject)
			local s = stickInput
			if s and (input == s or (input.UserInputType == Enum.UserInputType.MouseMovement and s.UserInputType == Enum.UserInputType.MouseButton1)) then
				from(input)
			end
		end))
		table.insert(conns, UserInputService.InputEnded:Connect(function(input: InputObject)
			local s = stickInput
			if s and (input == s or (input.UserInputType == Enum.UserInputType.MouseButton1 and s.UserInputType == Enum.UserInputType.MouseButton1)) then
				letGo(s)
			end
		end))
		out.stick = pad
		local function arrow(rot: number): (any, number) -> any
			return function(btn: any, _d: number): any
				return new("ImageLabel", {
					Name = "Arrow", BackgroundTransparency = 1, Image = TouchControls.ARROW_IMAGE, ImageColor3 = C.white, ImageTransparency = 0.35,
					ScaleType = Enum.ScaleType.Stretch, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4),
					Size = UDim2.fromScale(0.34, 0.5), Rotation = rot, Interactable = false,
				}, btn)
			end
		end
		out.up = disc(root, "Lift_UP", L.up, "UP", L.word, arrow(180), function(down: boolean)
			touch.up = down
			push()
		end, conns)
		out.down = disc(root, "Lift_DOWN", L.down, "DOWN", L.word, arrow(0), function(down: boolean)
			touch.down = down
			push()
		end, conns)
		out.fast = disc(root, "Fast", L.fast, "FAST", L.word, function(btn: any, d: number): any
			return FreeCamHud.icon(btn, "fast", math.floor(d * 0.4), C.white, UDim2.fromScale(0.5, 0.4))
		end, function(down: boolean)
			touch.fast = down
			push()
		end, conns)
		out.release = function()
			touch.x, touch.z, touch.up, touch.down, touch.fast = 0, 0, false, false, false
			push()
		end
	end

	-- HIDE CONTROLS' hint, where the row is: the eye and what brings the controls back
	local peek: any = new("CanvasGroup", {
		Name = "Peek", BackgroundTransparency = 0.45, BackgroundColor3 = C.black, BorderSizePixel = 0, Visible = false,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(W / 2, br.y + (br.h - 34) / 2), Size = UDim2.fromOffset(0, 34),
		AutomaticSize = UIKit.X, Interactable = false,
	}, parent)
	corner(peek, "full")
	UIKit.pad(peek, 12, 12)
	UIKit.list(peek, "x", 8, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local eyeBox = frame(peek, { Name = "Eye", Size = UDim2.fromOffset(22, 22), LayoutOrder = 1 })
	FreeCamHud.icon(eyeBox, "eye", 20, C.silver)
	local g = glyphFor("hide", L.kind)
	if g then
		drawGlyph(peek, g, 20, 2)
	else
		label(peek, "TAP", 11, F.label, C.silver, { Name = "Word", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2 })
	end
	out.peek = peek
	return out
end

-- The fade behind the row: black, full width, from the screen's own edge (past the safe area), clear toward the picture.
local function buildBand(L: any, scale: number): any
	local fg = fadeGui
	if not fg then
		return nil
	end
	local Fd = Cfg.Hud.Fade
	local bottom = L.band.side == "bottom"
	local band = frame(fg, {
		Name = "Band", BackgroundTransparency = 0, BackgroundColor3 = C.black, Visible = not hidden,
		AnchorPoint = Vector2.new(0, if bottom then 1 else 0), Position = UDim2.fromScale(0, if bottom then 1 else 0),
		Size = UDim2.new(1, 0, 0, math.floor(L.band.h * scale) + Fd.Past),
	})
	local dark, mid = Fd.Dark, Fd.Mid
	new("UIGradient", {
		Rotation = 90,
		Transparency = if bottom
			then NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, mid), NumberSequenceKeypoint.new(1, dark) })
			else NumberSequence.new({ NumberSequenceKeypoint.new(0, dark), NumberSequenceKeypoint.new(0.5, mid), NumberSequenceKeypoint.new(1, 1) }),
	}, band)
	return band
end

local function clear()
	if built then
		if built.release then
			pcall(built.release)
		end
		for _, c in built.conns do
			c:Disconnect()
		end
		for _, x in { built.root, built.peek, built.band } do
			if x then
				x:Destroy()
			end
		end
		built = nil
	end
end

local function showPeek(on: boolean)
	peekToken += 1
	local token = peekToken
	local b = built
	if not b or not b.peek then
		return
	end
	local peek = b.peek
	if not on then
		peek.Visible = false
		return
	end
	peek.GroupTransparency = 0
	peek.Visible = true
	task.delay(Cfg.Hide.Hint, function()
		if token ~= peekToken or not peek.Parent then
			return
		end
		local tw = TweenService:Create(peek, TweenInfo.new(Cfg.Hide.Fade), { GroupTransparency = 1 })
		tw:Play()
		task.delay(Cfg.Hide.Fade, function()
			if token == peekToken and peek.Parent then
				peek.Visible = false
			end
		end)
	end)
end

-- (Re)builds the controls for the device in hand and the screen as it is now.
function FreeCamHud.rebuild()
	local g = gui
	local ui = interface()
	if not g or not ui then
		return
	end
	clear()
	local s = tonumber(ui.scale) or 1
	if s <= 0 then
		s = 1
	end
	local abs = FreeCamHud.debugSize or g.AbsoluteSize
	local W, H = abs.X / s, abs.Y / s
	local holder = g:FindFirstChild("Root") :: any
	if not holder then
		holder = frame(g, { Name = "Root" })
		new("UIScale", { Name = "Scale" }, holder)
	end
	holder.Scale.Scale = s
	holder.Size = UDim2.fromOffset(W, H)
	built = build(ui, holder, W, H)
	built.band = buildBand(built.L, s)
	built.size = abs
	built.kind = kindOf(ui)
	if lastState then
		FreeCamHud.update(lastState)
	end
	if hidden then
		showPeek(true)
	end
end

-- The numbers and the buttons' states (state = FreeCamController.state()).
function FreeCamHud.update(state: any)
	lastState = state
	local b = built
	if not b or type(state) ~= "table" then
		return
	end
	if b.speedValue then
		b.speedValue.Text = tostring(state.speedText or "")
	end
	if b.zoomValue then
		b.zoomValue.Text = tostring(state.zoomText or "")
	end
	local function look(name: string, want: string)
		local btn = b.buttons[name]
		if btn and btn:GetAttribute("Style") ~= want then
			UIKit.style(btn, want)
			-- (the style dims a drawn icon; an icon's art dims here)
			local img = btn:FindFirstChild("Image", true)
			if img and img:IsA("ImageLabel") then
				img.ImageTransparency = if want == "camDiscOff" then 0.55 else 0
			end
		end
	end
	-- a button at its end stop is dim
	local steps = #Cfg.Speed.Steps
	local zoom = state.zoom or 1
	look("speedDown", if (state.speed or 1) <= 1 then "camDiscOff" else "camDisc")
	look("speedUp", if (state.speed or 1) >= steps then "camDiscOff" else "camDisc")
	look("zoomOut", if zoom <= Cfg.Zoom.Min + 1e-3 then "camDiscOff" else "camDisc")
	look("zoomIn", if zoom >= Cfg.Zoom.Max - 1e-3 then "camDiscOff" else "camDisc")
end

function FreeCamHud.setHidden(on: boolean)
	hidden = on == true
	local b = built
	if b and b.root then
		b.root.Visible = not hidden
		if b.band then
			b.band.Visible = not hidden
		end
		if hidden and b.release then
			pcall(b.release) -- (a finger on the stick: let go)
		end
	end
	showPeek(hidden)
end

-- controller = FreeCamController (speedStep, zoomStep, setHidden, exit, setTouch).
function FreeCamHud.show(controller: any)
	api = controller
	hidden = false
	lastState = nil
	clear()
	for _, old in { gui, fadeGui } do
		if old then
			old:Destroy()
		end
	end
	gui, fadeGui = nil, nil
	local parent = FreeCamHud.debugParent
	if not parent then
		local p = Players.LocalPlayer
		parent = p and p:FindFirstChildOfClass("PlayerGui")
	end
	if not parent then
		return
	end
	local fg: any = new("ScreenGui", {
		Name = "RoadsterFreeCamFade", ResetOnSpawn = false, DisplayOrder = Cfg.Hud.Order - 1, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	fg.IgnoreGuiInset = true
	fg.ScreenInsets = Enum.ScreenInsets.None
	fg.Parent = parent
	fadeGui = fg
	local g: any = new("ScreenGui", {
		Name = "RoadsterFreeCam", ResetOnSpawn = false, DisplayOrder = Cfg.Hud.Order, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	g.IgnoreGuiInset = false
	g.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	g.Parent = parent
	gui = g
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if gui == g and built and built.size ~= (FreeCamHud.debugSize or g.AbsoluteSize) then
			FreeCamHud.rebuild()
		end
	end)
	FreeCamHud.rebuild()
end

function FreeCamHud.hide()
	peekToken += 1
	clear()
	for _, old in { gui, fadeGui } do
		if old then
			old:Destroy()
		end
	end
	gui, fadeGui = nil, nil
	api = nil
	hidden = false
end

-- Checks: what is built now.
function FreeCamHud.debug(): any
	return { gui = gui, fade = fadeGui, built = built, hidden = hidden }
end

return FreeCamHud
