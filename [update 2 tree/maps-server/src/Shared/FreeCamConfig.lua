--!strict
-- FreeCamConfig: every number, key, rule and icon of the FREE CAM (2026-11-13, user: "in settings also let players go in
-- free cam, use a more standared faded backdrop option to look move, zoom in, move faster, speed. normal zoom, hide controls
-- and exit. so they can adjust speed and zoom of camera, and hide all controls/etxit in its own buttons with icons in same
-- style. adjust for each device so pc/touch/controller").
-- SETTINGS > FREE CAM (UI/SettingsPanel) -> Controllers/FreeCamController (the camera, the input, when it may run) ->
-- UI/FreeCamHud (the controls on screen, per device). Nothing here is saved: speed and zoom start over each time.
local FreeCamConfig = {}

-- LocalPlayer attribute, true while the free cam is on (this client only).
FreeCamConfig.Attr = "FreeCam"

-- Move speed. Steps = studs/s, the - / + buttons walk them; Default = the step it starts on; Unit = the step shown as
-- "1x" (the others as their ratio to it); Fast = x while FAST is held, Slow = x while SLOW is held (user, 2026-11-14:
-- "cntrl should slow down"; held together, SLOW wins); Ease = how fast the speed follows the input (1/s).
FreeCamConfig.Speed = { Steps = { 8, 16, 32, 64, 128, 256 }, Default = 3, Unit = 32, Fast = 3, Slow = 0.3, Ease = 9 }

-- Zoom = the field of view, kept as a magnification of Normal ("1.0x" = NORMAL ZOOM): fov = 2 atan(tan(Normal / 2) / zoom).
-- Min / Max = the zoom range (0.6x = 100 degrees, 6x = 13.3); Button = x per press of - / +, Wheel = x per wheel notch,
-- Pinch = x per 100 px the fingers move apart; Ease = how fast the picture follows (1/s).
FreeCamConfig.Zoom = { Normal = 70, Min = 0.6, Max = 6, Button = 1.3, Wheel = 1.15, Pinch = 1.35, Ease = 10 }

-- Looking round. Mouse / Touch = degrees per pixel dragged, Stick = degrees per second at full tilt, all at 1x zoom
-- (zoomed in they turn slower by the zoom, so a far subject stays easy to frame); Pitch = how far up / down (degrees);
-- StickDead = the sticks' dead zone; Tap = a finger down for at most Seconds and moved at most Pixels is a tap (it brings
-- hidden controls back on touch).
FreeCamConfig.Look = { Mouse = 0.3, Touch = 0.32, Stick = 150, Pitch = 85, StickDead = 0.15, Tap = { Seconds = 0.35, Pixels = 12 } }

-- How far the camera may go from the player's own car / character (studs, any direction) and how low (world Y). The map
-- is streamed (StreamingEnabled, target radius 1024 round the player's body, not round the camera): past that there is
-- nothing to see, so the camera stays inside it. The map's lowest part is at Y -27.
FreeCamConfig.Range = { Max = 900, Floor = -20 }

-- HIDE CONTROLS: how long the "this brings them back" hint stays (s) before it fades (Fade s).
FreeCamConfig.Hide = { Hint = 3, Fade = 0.6 }

-- When it may not run. Each rule reads one LocalPlayer attribute: test "set" (not nil / false), "true", "positive" (a
-- number over 0); why = the notice shown on a refused press (Shared/NoticeConfig key). Checked in this order. `enter`
-- false = only ends a free cam that is on (our own TalkActive must not refuse us). A rule that turns true while the free
-- cam is on ends it at once, with no notice.
-- Modes = the ClientModes it runs in (anything else: "busy").
FreeCamConfig.Modes = { Driving = true, OnFoot = true }
FreeCamConfig.Rules = {
	{ attr = "Cuffed", test = "set", why = "arrest" },
	{ attr = "Arrest", test = "set", why = "arrest" },
	{ attr = "PullOver", test = "positive", why = "arrest" },
	{ attr = "Heat", test = "positive", why = "chase" },
	{ attr = "MissionChase", test = "true", why = "chase" },
	{ attr = "AdminRunHud", test = "true", why = "chase" }, -- Admin Abuse's run
	{ attr = "AdminCine", test = "set", why = "busy" }, -- Admin Abuse's film
	{ attr = "RaceState", test = "set", why = "racing", lobbyWhy = "lobby" },
	{ attr = "TutorialActive", test = "set", why = "tutorial" },
	{ attr = "MissionId", test = "set", why = "quest" },
}
FreeCamConfig.RaceStates = { Count = true, Grid = true, Racing = true, Finished = true } -- (any other RaceState = a lobby)

-- Keyboard + mouse. The first key of each list is the one the controls show under its button; the four adjusters sit
-- side by side on the keyboard (Z X speed, C V zoom; - / = and the wheel zoom too).
-- There is no NORMAL ZOOM control: user, 11-14, of the R under its button "dont add the r it makes no sense", then of
-- the button itself (the glass with "1") "Remove it". No key, no controller button, no button on screen; R and R3 are
-- held back with the game's other keys (Sink). 1.0x is still a notch the zoom stops on when stepped or scrolled past
-- (Controllers/FreeCamController setZoom), and every free cam starts at it.
FreeCamConfig.Keys = {
	forward = { Enum.KeyCode.W, Enum.KeyCode.Up }, back = { Enum.KeyCode.S, Enum.KeyCode.Down },
	left = { Enum.KeyCode.A, Enum.KeyCode.Left }, right = { Enum.KeyCode.D, Enum.KeyCode.Right },
	up = { Enum.KeyCode.E, Enum.KeyCode.Space }, down = { Enum.KeyCode.Q },
	fast = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift },
	slow = { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl },
	speedDown = { Enum.KeyCode.Z }, speedUp = { Enum.KeyCode.X },
	zoomOut = { Enum.KeyCode.C, Enum.KeyCode.Minus, Enum.KeyCode.KeypadMinus },
	zoomIn = { Enum.KeyCode.V, Enum.KeyCode.Equals, Enum.KeyCode.KeypadPlus },
	hide = { Enum.KeyCode.H }, exit = { Enum.KeyCode.F },
}
-- Controller: the left stick moves, the right stick looks; these are the buttons.
FreeCamConfig.Pad = {
	up = Enum.KeyCode.ButtonR2, down = Enum.KeyCode.ButtonL2, fast = Enum.KeyCode.ButtonR1, slow = Enum.KeyCode.ButtonL1,
	speedDown = Enum.KeyCode.DPadLeft, speedUp = Enum.KeyCode.DPadRight,
	zoomOut = Enum.KeyCode.DPadDown, zoomIn = Enum.KeyCode.DPadUp,
	hide = Enum.KeyCode.ButtonY, exit = Enum.KeyCode.ButtonB,
}
-- The game's other keys and buttons, held back while the free cam is on (nothing else reacts to them).
FreeCamConfig.Sink = {
	Enum.KeyCode.G, Enum.KeyCode.T, Enum.KeyCode.B, Enum.KeyCode.J, Enum.KeyCode.K,
	Enum.KeyCode.N, Enum.KeyCode.M, Enum.KeyCode.R, Enum.KeyCode.Backspace,
	Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonL3, Enum.KeyCode.ButtonR3, Enum.KeyCode.ButtonSelect,
}
-- The words on the key chips that aren't one letter (the mouse is drawn: UI/FreeCamHud's mouse glyphs).
FreeCamConfig.KeyText = {
	[Enum.KeyCode.LeftShift] = "SHIFT", [Enum.KeyCode.Space] = "SPACE", [Enum.KeyCode.LeftControl] = "CTRL",
}

-- The buttons' icons are LINE DRAWINGS (UI/FreeCamHud's DRAW: the settings rows' style, white lines on the discs), no
-- images. User, 2026-11-14, with the drawings on screen in their test and three more generated icons about to go up:
-- "dont use gened image the style of the current ones are good". Every id is "" = the drawing alone.
--   Not used (Astra art uploaded to North & Co. Games 427251353 on 11-14 before that, left on the group; files in
--   assets\icons\freecam_*.png): NC_TRC_Icon_FreeCamSpeed 98693818486895, ...Hide 112518207367427, ...Exit
--   104966882202702, ...Fast 131548348529795, ...Zoom 105746465598419, ...Reset 119485647406616. In the user's test
--   none of them had loaded (an hour and more after upload), so the drawings were what they saw and liked. The three
--   zoom glasses' art (freecam_zoomin / zoomout / zoomreset_b) was never uploaded.
--   (An id here would draw that image over the drawing once it has loaded: UI/FreeCamHud.icon.)
-- SPEED and ZOOM have no icon: the row says the words (user, 11-14: "instead of click make it say Speed or Zoom dont
-- need an icon for that"; the speedometer drawing read as a clock), each centred under its number ("make speed and
-- zoom centered under the x for each one instead of off to side").
FreeCamConfig.Icons = {
	zoomIn = "", -- a magnifying glass with a plus
	zoomOut = "", -- a magnifying glass with a minus
	hide = "", -- an eye struck through: HIDE CONTROLS
	exit = "", -- a door with an arrow out: EXIT
	fast = "", -- two chevrons: FAST (touch, held)
}

-- The controls on screen (UI/FreeCamHud), in the interface's design units (phone 844 x 390, others 1280 x 720).
-- One row on a soft black fade along a screen edge (the photo-mode footer; second layout, 2026-11-14): the bottom
-- edge with keys / a controller, the top edge on touch. Hints at the left (keys / controller), SPEED and ZOOM in the
-- middle (each with its word, SPEED / ZOOM, centred under its number), HIDE and EXIT at the right.
--   Fade: black, the screen's whole width. Dark = its transparency at the screen's edge, Mid = halfway, clear at its
--     inner edge; Band = its height as a multiple of the row's own (row + margin); Past = px added past the safe area.
--   Bar: Button = a button's side (touch: never under the interface's touch floor, x1.5 on tablets), Gap between
--     buttons, Group = the gap between SPEED, ZOOM and the blocks, Value = the number's box as a share of a button,
--     Label = the words SPEED / ZOOM: their text size as a share of a button, Chip = the key / controller glyph's
--     height under a button, ChipGap above it, Edge = the side margins, Bottom / Top = from the screen's edge.
--   Hints: three short lines of glyph + word, together as tall as the row. Glyph = their height, Text = the words'
--     size, Gap between pairs, Pair = glyph to word, Key = between the keys of one pair, Line = between the lines.
FreeCamConfig.Hud = {
	Order = 60, -- its ScreenGui's DisplayOrder (over the HUD 50 and the panels 53, under the notices 72); the fade is one under
	Fade = { Dark = 0.3, Mid = 0.62, Band = 1.9, Past = 40 },
	Bar = {
		Button = { phone = 34, other = 44 }, Gap = 8, Group = 26, Value = 1.3, Label = 0.29, Chip = 18, ChipGap = 5,
		Edge = { phone = 12, other = 26 }, Bottom = 14, Top = 8,
	},
	Hints = { Glyph = 19, Text = 11, Gap = 14, Pair = 6, Key = 3, Line = 5 },
	-- touch (sized from the HUD's own touch controls, UI/TouchControls.sizes: one ratio on phones and tablets):
	--   Stick = the move stick's diameter as a share of the steering pad's height; Up / Down = the GAS / BRAKE discs;
	--   Fast = the BOOST / FLY ring; Scale = the phones' HUD touch scale (SettingsController applyButtonSize);
	--   Margin = from the screen's edges (x the tablet factor); Lift = FAST's gap above UP
	Touch = { Stick = 1.25, Thumb = 0.42, Scale = { phone = 0.85, other = 1 }, Margin = { phone = 14, other = 20 }, Lift = 10 },
}

-- A rule's verdict on an attribute's value.
function FreeCamConfig.hit(rule: any, value: any): boolean
	if rule.test == "true" then
		return value == true
	elseif rule.test == "positive" then
		return (tonumber(value) or 0) > 0
	end
	return value ~= nil and value ~= false
end

-- Field of view (degrees) for a zoom.
function FreeCamConfig.fov(zoom: number): number
	local Z = FreeCamConfig.Zoom
	local z = math.clamp(zoom, Z.Min, Z.Max)
	return math.deg(2 * math.atan(math.tan(math.rad(Z.Normal / 2)) / z))
end

-- "1x" / "0.5x" / "2x": a speed step against Unit.
function FreeCamConfig.speedText(step: number): string
	local S = FreeCamConfig.Speed
	local v = (S.Steps[step] or S.Unit) / S.Unit
	if v >= 1 then
		return string.format("%dx", math.floor(v + 0.5))
	end
	return (string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", "")) .. "x"
end

-- "1.0x": the zoom.
function FreeCamConfig.zoomText(zoom: number): string
	return string.format("%.1fx", zoom)
end

return FreeCamConfig
