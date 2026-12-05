--!strict
-- AdminWheel: the Admin Abuse reward wheel (user: "a wheel spin spins, and then it either lands on a timer that has a $ multi,
-- a crate, or something else. use spin wheel pack as reference and sounds, but make it more styled like game. Obviously on left
-- side too so much bigger and adjusted for all players"; then "make the arrow on the right side of wheel", "the wheel half of it
-- on the left side of screen and hud transforming to left of screen too"). HALF a big wheel shows: its centre on the screen's
-- left edge, the pointer on its right pointing left at it. As it comes in the left HUD slides out to the left, and back when
-- it goes (cash bar excepted: that never moves). Timing and sounds as the pack's (Quint-out spin, a tick per slice with the
-- pointer flicking, Back settle, Chosen, Unlock), drawn in the game's own style with nothing uploaded: police red and blue
-- lights round a chrome rim. It sinks no input: the game plays on under it, and every control stays drawn over it.
-- Everything is a function of the server time since its start, so every player, on every server, sees the same frame; someone
-- joining mid spin sees the rest. The server pays at the landing (AdminAbuseService); this only shows it.
--   AdminWheel.play(sliceId, start)     start: server time from AdminAbuseState
--   AdminWheel.stop()
--   AdminWheel.debugPose(sliceId, u)    tests: hold the wheel at u seconds, no sound; stop() puts all back
--   AdminWheel.info() -> { D, R, cy, rotation, slice, hudAway }

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local AA = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local ProgressConfig = require(ReplicatedStorage.Shared:WaitForChild("ProgressConfig")) :: any

local C = UIKit.C
local F = UIKit.F
local frame, corner = UIKit.frame, UIKit.corner

local Wheel = {}

local player = Players.LocalPlayer
local W = Config.Wheel
local N = #W.Slices
local STEP = 360 / N
local POINTER = 90 -- where the pointer stands, degrees clockwise from the top: the wheel's right side

local gui: ScreenGui? = nil
local conn: RBXScriptConnection? = nil
local sounds: { [string]: any } = {}
local info: any = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function shade(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end

local function soundFolder(): Instance
	local f = SoundService:FindFirstChild("AdminWheelSounds")
	if f then
		return f
	end
	local n = Instance.new("Folder")
	n.Name = "AdminWheelSounds"
	n.Parent = SoundService
	return n
end

local function sound(name: string, copies: number?): any
	if sounds[name] then
		return sounds[name]
	end
	local row = Config.WheelSounds[name]
	local list = {}
	for i = 1, copies or 1 do
		local s = Instance.new("Sound")
		s.Name = name .. i
		s.SoundId = row.id
		s.Volume = row.volume
		s.Parent = soundFolder()
		list[i] = s
	end
	sounds[name] = { list = list, next = 1 }
	-- a pack's sound its owner hasn't shared never loads here: the game's own in its place
	if row.fallback then
		task.delay(6, function()
			for _, s in list do
				if not s.IsLoaded then
					s.SoundId = row.fallback
					s.Volume = row.fallbackVolume or row.volume
					info.fallback = true
				end
			end
		end)
	end
	return sounds[name]
end

-- Ready before the first spin (AdminAbuseController at join).
function Wheel.preload()
	sound("Tick", 4)
	sound("Chosen")
	sound("Unlock")
end

function Wheel.soundState(): any
	local out = {}
	for name, e in sounds do
		out[name] = { id = e.list[1].SoundId, loaded = e.list[1].IsLoaded }
	end
	return out
end

local function play(name: string)
	local e = sound(name)
	local s = e.list[e.next]
	e.next = e.next % #e.list + 1
	s.TimePosition = 0
	s:Play()
end

-- One half of a slice: a right triangle with its corner at the wheel's centre. A rect cut along its diagonal (UIGradient's
-- hard stop); the far end of the slice is a straight chord, hidden under the rim.
local function halfSlice(parent: Instance, color: Color3, w: number, h: number, cx: number, cy: number, right: boolean)
	local f = frame(parent, {
		Name = if right then "HalfR" else "HalfL",
		BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(w + 1, h),
		Position = UDim2.fromOffset(if right then cx - 0.5 else cx - w - 0.5, cy - h),
	})
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, color), ColorSequenceKeypoint.new(1, shade(color, 0.72)) })
	-- opaque on the side of the slice's axis, transparent beyond the diagonal
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.495, 1),
		NumberSequenceKeypoint.new(0.505, 0), NumberSequenceKeypoint.new(1, 0),
	})
	-- a gradient's angle is the screen's, not stretched to the rect: its 0.5 line runs through the rect's centre square to this
	-- direction, so to lie on the rect's diagonal it points off it by half the slice's angle (w / h = tan(STEP / 2))
	g.Rotation = if right then 180 + STEP / 2 else 360 - STEP / 2
	g.Parent = f
	return f
end

-- The left HUD out of the wheel's way. p: 0 at home, 1 past the screen's left edge. The cash bar never moves (the user's rule), and
-- what stands at the bottom with the touch controls isn't in the way: they're drawn over the wheel. The HUD rebuilds on an input
-- change, so its frames are looked up every time; nothing in Hud knows about this:
--   the column: Hud:step tweens its Position with the driving mode, so its CELLS move instead, through a UIPadding on it (an
--     AnchorPoint would do it, but the engine holds that to 0..1, which isn't enough to clear the edge)
--   the DAILY cell (tablets): DailyButton rewrites its place 4 times a second, so the same
--   the chase panel, a tablet's minimap: Hud only places those when it lays out, so their Position
local moved: { [GuiObject]: any } = {}

local function scaleOf(o: Instance): number
	local k = 1
	local a: Instance? = o
	while a and not a:IsA("ScreenGui") do
		local s = a:FindFirstChildOfClass("UIScale")
		if s then
			k *= s.Scale
		end
		a = a.Parent
	end
	return k
end

local function slideCells(o: any, p: number, edge: number)
	if not o or not o.Parent then
		return
	end
	local rec = moved[o]
	if not rec then
		local pad = Instance.new("UIPadding")
		pad.Name = "AdminWheelSlide"
		pad.Parent = o
		rec = { pad = pad, x = o.AbsolutePosition.X }
		moved[o] = rec
	end
	local w = o.AbsoluteSize.X
	if w < 1 then
		return
	end
	rec.pad.PaddingLeft = UDim.new(0, -(rec.x - edge + w + 30) * p / scaleOf(o))
end

local function slidePlace(o: any, p: number, edge: number)
	if not o or not o.Parent then
		return
	end
	local rec = moved[o]
	if not rec then
		rec = { home = o.Position, x = o.AbsolutePosition.X }
		moved[o] = rec
	end
	local h = rec.home
	local want = UDim2.new(h.X.Scale, h.X.Offset - (rec.x - edge + o.AbsoluteSize.X + 30) * p / scaleOf(o), h.Y.Scale, h.Y.Offset)
	if o.Position ~= want then
		o.Position = want
		rec.wrote = want
	end
end

local function hudNow(): any
	local UI: any = nil
	pcall(function()
		UI = require(script.Parent:WaitForChild("UIController") :: any)
	end)
	return UI and UI.hud
end

local function slideHud(p: number)
	info.hudAway = p
	if p <= 0 and next(moved) == nil then
		return
	end
	local hud = hudNow()
	if not hud then
		return
	end
	local edge = if gui then gui.AbsolutePosition.X else 0
	slideCells(hud.side, p, edge)
	slidePlace(hud.leftCol, p, edge)
	if hud.sideGrid and hud.root then
		slideCells(hud.root:FindFirstChild("DailyCell"), p, edge)
	end
	if hud.ui and hud.ui.tablet and hud.minimap then
		slidePlace(hud.minimap.root, p, edge)
	end
end

local function hudHome()
	for o, rec in moved do
		if rec.pad then
			rec.pad:Destroy()
		elseif o.Parent and o.Position == rec.wrote then -- (not if the HUD has laid it out again since)
			o.Position = rec.home
		end
	end
	table.clear(moved)
end

-- One half of the pointer (tip to the left): a rect cut along its diagonal. A gradient's angle is the screen's: see halfSlice.
local function pointerHalf(parent: Instance, c0: Color3, c1: Color3, tipX: number, y: number, L: number, H: number, upper: boolean, z: number)
	local f = frame(parent, {
		Name = if upper then "Upper" else "Lower", BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(L, H + 1), Position = UDim2.fromOffset(tipX, if upper then y - H else y - 1), ZIndex = z,
	})
	local a = math.deg(math.atan2(L, H))
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(c0, c1)
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.49, 1),
		NumberSequenceKeypoint.new(0.51, 0), NumberSequenceKeypoint.new(1, 0),
	})
	g.Rotation = if upper then a else 360 - a
	g.Parent = f
	return f
end

local function build(sliceId: string)
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local g = Instance.new("ScreenGui")
	g.Name = "AdminWheel"
	g.ResetOnSpawn = false
	g.DisplayOrder = W.DisplayOrder -- under the HUD: the controls and the cash bar stay drawn over it
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	g.IgnoreGuiInset = true
	g.ScreenInsets = Enum.ScreenInsets.None
	pcall(function()
		(g :: any).ClipToDeviceSafeArea = false
	end)
	g.Parent = pg
	gui = g
	local size = g.AbsoluteSize
	if size.X < 10 then
		task.wait()
		size = g.AbsoluteSize
	end
	-- one rule for every device: a share of the screen's height (the whole screen, notch and top bar too), capped by a share of
	-- its width; centre on the left edge
	local R = math.floor(math.min(size.Y * W.RadiusH, size.X * W.RadiusW))
	local D = R * 2
	local cy = math.floor(size.Y * W.CentreY)
	info = { D = D, R = R, cy = cy, screen = size }

	local root = frame(g, { Name = "Root", Size = UDim2.fromOffset(D, D), Position = UDim2.fromOffset(-R, cy - R) })
	-- depth: a soft shadow disc under it all
	local shadow = frame(root, {
		Name = "Shadow", BackgroundTransparency = 0.55, BackgroundColor3 = Color3.new(0, 0, 0),
		Size = UDim2.fromOffset(D, D), Position = UDim2.fromOffset(0, math.floor(D * 0.018)),
	})
	corner(shadow, "full")
	local base = frame(root, {
		Name = "Base", BackgroundTransparency = 0, BackgroundColor3 = C.charcoal,
		Size = UDim2.fromOffset(math.floor(D * 0.96), math.floor(D * 0.96)), Position = UDim2.fromOffset(math.floor(D * 0.02), math.floor(D * 0.02)),
	})
	corner(base, "full")
	-- the spinning part
	local spin = frame(root, { Name = "Spin", Size = UDim2.fromOffset(D, D) })
	local h = D * 0.445
	local w = h * math.tan(math.rad(STEP / 2))
	for i, s in W.Slices do
		local holder = frame(spin, { Name = "Slice" .. i, Size = UDim2.fromOffset(D, D), Rotation = (i - 1) * STEP })
		halfSlice(holder, s.fill, w, h, R, R, true)
		halfSlice(holder, s.fill, w, h, R, R, false)
		local at = D * 0.285 -- how far out the row's picture and number stand
		local holderCx, holderCy = R, R - at
		local stack = frame(holder, { Name = "Face", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(holderCx, holderCy), Size = UDim2.fromOffset(D * 0.24, D * 0.24), Rotation = -POINTER, ZIndex = 3 })
		local big = math.floor(D * 0.082)
		local small = math.floor(D * 0.043)
		if s.kind == "cash" then
			local t = UIKit.label(stack, s.text, big, F.display, Color3.fromRGB(255, 226, 120), {
				Name = "Mult", TextXAlignment = UIKit.CENTER, Size = UDim2.fromScale(1, 0.6), Position = UDim2.fromScale(0, 0.04),
				TextStrokeColor3 = shade(s.fill, 0.35), TextStrokeTransparency = 0, ZIndex = 3,
			})
			t.TextSize = big
			local c = UIKit.label(stack, s.sub, small, F.display, C.white, {
				Name = "Clock", TextXAlignment = UIKit.CENTER, Size = UDim2.fromScale(1, 0.32), Position = UDim2.fromScale(0, 0.6),
				TextStrokeColor3 = shade(s.fill, 0.35), TextStrokeTransparency = 0, ZIndex = 3,
			})
			c.TextSize = small
		else
			local icon = Instance.new("ImageLabel")
			icon.Name = "Icon"
			icon.BackgroundTransparency = 1
			icon.Image = ProgressConfig.Icons[s.icon] or ""
			icon.ScaleType = Enum.ScaleType.Fit
			icon.Size = UDim2.fromScale(0.72, 0.62)
			icon.Position = UDim2.fromScale(0.14, 0.0)
			icon.ZIndex = 3
			icon.Parent = stack
			local t = UIKit.label(stack, s.text, small + 2, F.display, C.white, {
				Name = "Number", TextXAlignment = UIKit.CENTER, Size = UDim2.fromScale(1, 0.32), Position = UDim2.fromScale(0, 0.62),
				TextStrokeColor3 = shade(s.fill, 0.35), TextStrokeTransparency = 0, ZIndex = 3,
			})
			t.TextSize = small + 2
		end
		-- the seam to the next slice
		local seamAt = math.rad((i - 0.5) * STEP)
		local line = frame(spin, {
			Name = "Seam" .. i, BackgroundTransparency = 0, BackgroundColor3 = rgb(10, 12, 16),
			-- a GuiObject turns about its centre, whatever its anchor: so its centre is halfway along the seam
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(R + math.sin(seamAt) * h / 2, R - math.cos(seamAt) * h / 2),
			Size = UDim2.fromOffset(math.max(2, math.floor(D * 0.008)), h + 2),
			Rotation = (i - 0.5) * STEP, ZIndex = 2,
		})
		line:SetAttribute("Seam", true)
	end
	-- the rim, chrome with a dark edge; it hides the slices' straight ends
	local rimT = math.floor(D * 0.072)
	local rim = frame(root, {
		Name = "Rim", Size = UDim2.fromOffset(D - rimT, D - rimT), Position = UDim2.fromOffset(rimT / 2, rimT / 2), ZIndex = 4,
	})
	corner(rim, "full")
	local rs = Instance.new("UIStroke")
	rs.Thickness = rimT
	rs.Color = Color3.new(1, 1, 1)
	rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pcall(function()
		(rs :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	local rg = Instance.new("UIGradient")
	rg.Rotation = 60
	rg.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rgb(226, 230, 238)), ColorSequenceKeypoint.new(0.35, rgb(92, 98, 110)),
		ColorSequenceKeypoint.new(0.55, rgb(196, 202, 212)), ColorSequenceKeypoint.new(1, rgb(58, 62, 72)),
	})
	rg.Parent = rs
	rs.Parent = rim
	-- lights round the rim, police red and blue
	local lamps = {}
	local lampD = math.max(4, math.floor(D * 0.028))
	for i = 1, 16 do
		local a = math.rad((i - 1) * 22.5)
		local rr = R - rimT / 2
		local l = frame(root, {
			Name = "Lamp" .. i, BackgroundTransparency = 0, BackgroundColor3 = C.white,
			AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(lampD, lampD),
			Position = UDim2.fromOffset(R + math.sin(a) * rr, R - math.cos(a) * rr), ZIndex = 5,
		})
		corner(l, "full")
		lamps[i] = l
	end
	-- the hub
	local hubD = math.floor(D * 0.19)
	local hub = frame(root, {
		Name = "Hub", BackgroundTransparency = 0, BackgroundColor3 = C.panel, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(R, R), Size = UDim2.fromOffset(hubD, hubD), ZIndex = 5,
	})
	corner(hub, "full")
	local hs = UIKit.stroke(hub, rgb(150, 156, 168), math.max(2, math.floor(D * 0.012)))
	pcall(function()
		(hs :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	local star = UIKit.starIcon(hub, math.floor(hubD * 0.42), rgb(255, 214, 90), UDim2.fromScale(0.74, 0.5)) -- in the half on screen
	star.ZIndex = 6
	for _, d in star:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 6
		end
	end
	-- the pointer on the wheel's right, pointing left at it: a long red arrow on a dark edge, on a pin at its base; each slice flicks
	-- it. A frame turns about its centre, so the holder's centre is the pin and the arrow is drawn out to its left.
	local L = math.floor(D * 0.17)
	local H = math.floor(D * 0.062)
	local edgeT = math.max(2, math.floor(D * 0.007))
	local tipIn = math.floor(rimT * 1.2) -- the tip reaches over the rim, onto the slices
	local pin = D - tipIn + L
	local pointer = frame(root, {
		Name = "Pointer", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(pin, R), Size = UDim2.fromOffset(L * 2, L * 2), ZIndex = 7,
	})
	local tipX = 0 -- the holder's left edge is L left of the pin
	local dark = rgb(70, 8, 14)
	pointerHalf(pointer, dark, dark, tipX - edgeT * 2, L, L + edgeT * 2, H + edgeT, true, 7)
	pointerHalf(pointer, dark, dark, tipX - edgeT * 2, L, L + edgeT * 2, H + edgeT, false, 7)
	pointerHalf(pointer, rgb(255, 104, 96), rgb(226, 34, 44), tipX, L, L, H, true, 8)
	pointerHalf(pointer, rgb(214, 32, 42), rgb(150, 16, 26), tipX, L, L, H, false, 8)
	local pinD = math.floor(H * 1.5)
	local pinF = frame(pointer, {
		Name = "Pin", BackgroundTransparency = 0, BackgroundColor3 = rgb(196, 202, 212), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(L, L), Size = UDim2.fromOffset(pinD, pinD), ZIndex = 9,
	})
	corner(pinF, "full")
	local pinS = UIKit.stroke(pinF, rgb(70, 74, 84), edgeT)
	pcall(function()
		(pinS :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)

	-- the result, right of the pointer
	local slice = Config.sliceById(sliceId)
	local cardH = math.floor(math.clamp(D * 0.28, 84, 170))
	local cardW = math.floor(cardH * 1.9)
	local card = frame(root, {
		Name = "Result", BackgroundTransparency = 0, BackgroundColor3 = shade(slice.fill, 0.6), AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(1, L + math.floor(D * 0.02), 0.5, 0), Size = UDim2.fromOffset(cardW, cardH), Visible = false, ZIndex = 10,
	})
	corner(card, math.floor(cardH * 0.12))
	local cs = UIKit.stroke(card, shade(slice.fill, 0.3), math.max(2, math.floor(D * 0.012)))
	pcall(function()
		(cs :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = card
	local inner = frame(card, { Name = "Inner", Size = UDim2.fromScale(1, 1), ZIndex = 10 })
	UIKit.list(inner, "x", math.floor(cardH * 0.08), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	local iconS = math.floor(cardH * 0.72)
	local iconId = slice.icon or "cash"
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Image = ProgressConfig.Icons[iconId] or ""
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromOffset(iconS, iconS)
	icon.LayoutOrder = 1
	icon.ZIndex = 10
	icon.Parent = inner
	local words = if slice.kind == "drop" then "+" .. UIKit.cash(slice.cash) elseif slice.kind == "crate" then "x" .. tostring(slice.n or 1) else slice.text
	local size1 = math.floor(cardH * (if slice.kind == "drop" then 0.26 else 0.42))
	local stack = frame(inner, { Name = "Words", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 2, ZIndex = 10 })
	UIKit.list(stack, "y", 0, Enum.HorizontalAlignment.Left)
	local l1 = UIKit.label(stack, words, size1, F.display, Color3.fromRGB(255, 226, 120), {
		Name = "Big", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 1, ZIndex = 10,
	})
	l1.TextSize = size1
	if slice.sub then
		local size2 = math.floor(cardH * 0.22)
		local l2 = UIKit.label(stack, slice.sub, size2, F.display, C.silver, {
			Name = "Clock", AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 2, ZIndex = 10,
		})
		l2.TextSize = size2
	end
	-- confetti: little frames thrown out of the card
	local confetti = {}
	local colors = { rgb(255, 60, 70), rgb(70, 130, 255), rgb(255, 226, 120), C.white }
	local rng = Random.new(7)
	for i = 1, 26 do
		local cf = frame(root, {
			Name = "Bit", BackgroundTransparency = 0, BackgroundColor3 = colors[(i % #colors) + 1], AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(math.max(3, math.floor(D * 0.018)), math.max(5, math.floor(D * 0.03))), Visible = false, ZIndex = 11,
		})
		confetti[i] = { f = cf, vx = rng:NextNumber(-1, 1), vy = rng:NextNumber(-1.6, -0.5), spin = rng:NextNumber(-600, 600), rot = rng:NextNumber(0, 360) }
	end
	return {
		root = root, spin = spin, lamps = lamps, pointer = pointer, card = card, scale = scale, confetti = confetti, D = D, R = R, cy = cy, reach = pin + L * 0.2 - R,
		cardEnd = R + L + D * 0.02 + cardW, sliceIndex = table.find(W.Slices, slice) or 1, slice = slice, hub = hub,
	}
end

local function quintOut(x: number): number
	x = math.clamp(x, 0, 1)
	return 1 - (1 - x) ^ 5
end

local function backOut(x: number): number
	x = math.clamp(x, 0, 1)
	local c = 1.70158
	local y = x - 1
	return 1 + (c + 1) * y * y * y + c * y * y
end

-- The wheel's rotation at u seconds after its start: the spin ends just short of the slice's centre, then settles on it. It
-- arrives already turning: before SlideIn the same curve runs on backwards.
local function rotationAt(e: any, u: number): number
	local final = POINTER - (e.sliceIndex - 1) * STEP
	local spinStart = W.SlideIn
	local x = (u - spinStart) / W.Spin
	local off = STEP * 0.22 -- where the spin stops, inside the slice
	local stop = final - off
	if x < 1 then
		return stop - 360 * W.Turns * (1 - x) ^ 5
	end
	return stop + off * backOut((u - spinStart - W.Spin) / W.Settle)
end

-- How far out the left HUD is at u: goes first, the wheel comes through where it was; comes back as the wheel leaves.
local function hudAwayAt(u: number, holdEnd: number): number
	if u < W.HudOut then
		local x = math.max(u, 0) / W.HudOut
		return x * x * (3 - 2 * x)
	end
	local back = u - holdEnd - W.HudBackAfter
	if back <= 0 then
		return 1
	end
	return 1 - backOut(back / W.HudBack)
end

-- When it's all over, seconds after its start.
local function endsAt(holdEnd: number): number
	return holdEnd + math.max(W.SlideOut, W.HudBackAfter + W.HudBack)
end

local function poseWheel(e: any, u: number, silent: boolean)
	local lands = Config.wheelLands()
	local holdEnd = lands + W.Hold
	-- slide in from the left, out to the left: the hidden wheel's right end, pointer and all, stands past the screen's edge
	local hide = e.reach + 30
	local dx = 0
	local comeIn = (u - W.SlideAfter) / (W.SlideIn - W.SlideAfter)
	if comeIn < 1 then
		dx = -hide * (1 - backOut(math.max(comeIn, 0)))
	elseif u > holdEnd then
		local k = math.clamp((u - holdEnd) / W.SlideOut, 0, 1)
		dx = -hide * k * k
	end
	e.root.Position = UDim2.fromOffset(-e.R + dx, e.cy - e.R)
	slideHud(hudAwayAt(u, holdEnd))
	local rot = rotationAt(e, u)
	e.spin.Rotation = rot
	info.rotation = rot
	-- a tick each time a seam passes the pointer
	local stepNow = math.floor((rot - POINTER + STEP / 2) / STEP)
	if e.lastStep and stepNow ~= e.lastStep then
		e.flick = 26
		if not silent and os.clock() - (e.tickAt or 0) > 0.045 then
			e.tickAt = os.clock()
			play("Tick")
		end
	end
	e.lastStep = stepNow
	e.flick = (e.flick or 0) * 0.82
	e.pointer.Rotation = -e.flick
	-- lamps: the lightbar's pattern, racing during the spin, slow when it has landed
	local rate = if u < lands then 10 else 3
	local phase = math.floor(u * rate)
	for i, l in e.lamps do
		local on = (i + phase) % 2 == 0
		l.BackgroundColor3 = if on then Color3.fromRGB(255, 56, 60) else Color3.fromRGB(70, 120, 255)
	end
	-- landed
	if u >= lands and not e.landed then
		e.landed = true
		if not silent then
			play("Chosen")
		end
	end
	local revealAt = lands + 0.12
	if u >= revealAt then
		if not e.revealed then
			e.revealed = true
			e.card.Visible = true
			if not silent then
				play("Unlock")
			end
		end
		-- it pops up, and goes before the wheel does: it stands further out than the wheel's slide takes it
		local gone = math.clamp((u - holdEnd + 0.05) / 0.22, 0, 1)
		e.scale.Scale = backOut((u - revealAt) / 0.32) * (1 - gone * gone)
		-- confetti for 1.4 s
		local ct = u - revealAt
		local cx = e.card.AbsolutePosition.X + e.card.AbsoluteSize.X / 2 - e.root.AbsolutePosition.X
		local cy = e.card.AbsolutePosition.Y + e.card.AbsoluteSize.Y / 2 - e.root.AbsolutePosition.Y
		for _, b in e.confetti do
			if ct < 1.4 then
				b.f.Visible = true
				local d = e.D * 0.9
				b.f.Position = UDim2.fromOffset(cx + b.vx * d * ct, cy + b.vy * d * ct + d * 1.1 * ct * ct)
				b.f.Rotation = b.rot + b.spin * ct
				b.f.BackgroundTransparency = math.clamp((ct - 0.9) / 0.5, 0, 1)
			else
				b.f.Visible = false
			end
		end
	end
	return u >= endsAt(holdEnd)
end

function Wheel.stop()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	hudHome()
	info.hudAway = 0
	if gui then
		gui:Destroy()
		gui = nil
	end
end

function Wheel.play(sliceId: string, start: number)
	Wheel.stop()
	local slice = Config.sliceById(sliceId)
	if not slice then
		return
	end
	if workspace:GetServerTimeNow() - start > Config.wheelLands() + W.Hold then
		return -- long over
	end
	local e = build(sliceId)
	sound("Tick", 4)
	sound("Chosen")
	sound("Unlock")
	info.slice = sliceId
	local thisGui = gui
	conn = RunService.RenderStepped:Connect(function()
		if gui ~= thisGui then
			return
		end
		local u = workspace:GetServerTimeNow() - start
		if u < 0 then
			e.root.Visible = false
			return
		end
		e.root.Visible = true
		-- only over the world: not in a menu, the garage or the film
		local mode = player:GetAttribute("ClientMode")
		local inWorld = mode == "Driving" or mode == "OnFoot" or mode == nil
		if (gui :: ScreenGui).Enabled ~= inWorld then
			(gui :: ScreenGui).Enabled = inWorld
		end
		local ok, doneOrErr = pcall(poseWheel, e, u, not inWorld)
		if not ok then
			warn("[AdminWheel]", doneOrErr)
			Wheel.stop()
		elseif doneOrErr then
			Wheel.stop()
		end
	end)
end

-- Tests: the wheel held at u seconds after its start.
function Wheel.debugPose(sliceId: string, u: number)
	Wheel.stop()
	local e = build(sliceId)
	info.slice = sliceId
	e.root.Visible = true
	for v = 0, u, 0.05 do
		poseWheel(e, v, true)
	end
	poseWheel(e, u, true)
	return e
end

function Wheel.info(): any
	return info
end

return Wheel
