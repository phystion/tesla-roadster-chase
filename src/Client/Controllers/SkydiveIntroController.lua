--!strict
-- SkydiveIntroController (SKYDIVE 3 2026-11-26, contract V3 "F": [update 2 tree/map-expansion/contracts/V3_skydive_intro.md):
-- plays THE SKYDIVE INTRO on this client. The film itself (shots, the car's path, the lens, the castle's squash, the vest) is
-- Shared/SkydiveIntro, pure functions of the film's time; this builds its copies on the REAL map, poses them each frame and
-- puts EVERYTHING back in finish(), whatever ends it.
--   * The server's word (Net "Skydive", several listeners on one event are fine: Net.listen connects each):
--       "intro" { cut, pad?, skip, t0, apex }  -> the screen goes black at once (the server takes the car Intro.Fade s after t0),
--                                                  the copies are built behind it, the film runs on this client's own clock from
--                                                  its first frame, then THE HOLD: the car hanging at the apex, SKY DIVE up
--       "start" (intro = true)                 -> the dive took over: the camera and every hidden thing given back IN THAT FRAME
--                                                  (a hard cut), the car copy flies on a moment (empty: the driver is the real
--                                                  body now) and is gone
--       "introEnd" { why }                     -> called off: everything back at once
--     and sends "ready" (the hold began), "skip" (the corner control, only when the server allowed it), "dive" (the button).
--   * The copies: the player's car from their look (Visuals.createRoadster: the newer bodies through BodyKits / KitCar, as
--     Shared/AdminAbuse/CineDirector builds its film car), their avatar copied from the character they stand in (everything
--     they wear: CineRig.fromCharacter; CineRig.fromUser if that fails), seated at the wheel by CineCast.seated with the car's
--     own seat (BodyKits.seat); cut "full" a second, standing copy for the lifejacket's close-ups. The vests: clones of
--     ReplicatedStorage.RoadsterAssets.SkyProps.LifeJacket (its pivot = the fitting frame for UpperTorso.CFrame), scaled by
--     the torso's size / (2, 2, 1) (UpperTorso width, Upper + Lower torso height, UpperTorso depth).
--   * The world while it plays (as CineDirector): the HUD's ScreenGuis, the player list and chat off, the world's sounds
--     quieted (WorldQuiet), the camera Scriptable, UI.modal on; on the real map, so hidden on this client only (LocalHide): every
--     character (the player's own, held by the server where it stood), every car in workspace.Cars, the name plates, and for
--     cut "full" (shot by the kiosk) the street's people, traffic and the quest people. The bouncer
--     (workspace.Map.MXLand.Skydive2.Bouncer) is squashed by a local change of its mesh's size, put back exactly after.
--   * finish() never leaves the camera Scriptable (Custom on the player's humanoid), a hidden GUI, a hidden character, a
--     squashed castle, a quieted world or a bound render step / action; an error in a frame is caught (5 = finish, then the
--     dive is asked for by itself so nobody is left standing).
--   * RING RUN 2026-11-27 (contract A2b "C": [update 2 tree/map-expansion/contracts/A2b_ring_run_build.md, design
--     reports/A2_design.md 2.2 .. 2.4, report reports/A2b_C.md): THE EVENT CUT ("intro" { cut = "event" | "run", event =
--     true, by = the admin's user id }): the call card on the car copy's centre screen (a SurfaceGui in PlayerGui adorned to
--     the copy's CenterScreen; a car with none: a card in the frame's lower right), the admin's head (Roblox's thumbnail), the
--     parachute card's cloud-ring glyph and an up chevron, no word; up to N.Event.Count convoy copies (phones N.Event.Phone)
--     from the looks of the other cars on this server, then the game's default Roadster in four paints, empty and tinted,
--     Roadsters only; THE STREAMING WAIT: the black stays until a ray finds the deck under every point of
--     SkydiveIntro.eventSpots, at most Intro.EventLoad s from the "intro"; THE FALLBACK CHAIN: all found = the cut, only the
--     runway's = the run cut, none = straight to the hold (over the cloud sea: nothing to stream); an event intro's hold never
--     begins before the server takes the dive (t0 + its cut - Early). The event cut is never skippable (the server's skip).
--   * V5 2026-11-28 (design reports/V5_design.md F17 / F18 / section 7, report reports/V5_F.md): THE RE-CUT. The call card
--     (E1) is gone. The event cut's gear-on is shot at a FIXED set at the runway's head (Intro.eventSetCar(): the car at
--     Car.Runway, the copy at BodyInCar, the vest on the bonnet): the standing copy is made for "event" too; no set = the
--     run cut (as "full" does). NEW SHOT G: the standing copy walks to the driver's door, the door opens (Visuals.animate's
--     doors), it sits; at the plan's swap the seated copy is shown and the standing one hidden (the seated copy's scale and
--     seat are handed to the plan: ctx.seat; the standing copy is scaled to the seated one's, so the two match at the swap);
--     the seated copy wears no vest in E2 / E4. The film's sound fades over 0.4 s at the hand-over (V5_sounds.md rule 5).
--     SKY DIVE and SKIP are sized in the HUD's units x its UI scale (section 7; a TV's SKIP inside the 5 % title-safe frame).
--   * V5 ROUND 3 2026-11-28 (reports/V5_F.md "ROUND 3"): SHOT G REWORKED in Shared/SkydiveIntro + SkydiveIntroClips (a real
--     walk and sit, solved for the body that plays them). Here: the standing copy's own joints go to the plan (ctx.set.chains
--     / sizes, standChains: its legs', arms' and head's pivots, so the planted feet and the reach fit ITS size); the set's
--     search scores the new walk's lane and G's two lens points. The standing copy's scale is still set ONCE in build, before
--     its rig is made and behind the black: nothing changes size in the film.
-- API: SkydiveIntroController.onNet(kind, data)    (the same handler; an "intro" already playing is not started again)
--      SkydiveIntroController.active() -> boolean  (the film owns the screen)
--      SkydiveIntroController.debugState() -> any  (tests)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ContentProvider = game:GetService("ContentProvider")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local SkydiveConfig = require(Shared:WaitForChild("SkydiveConfig"))

local K = SkydiveConfig
local SkydiveIntroController = {}
local player = Players.LocalPlayer
local V3 = Vector3.new
local CF = CFrame.new

local BIND = "RoadsterSkyIntro" -- the frame (Camera + 25: after TalkController's Camera + 20 and every other camera)
local BIND_FOV = "RoadsterSkyIntroFov" -- First: the game's field of view back for anyone who reads it during the frame
local SKIP_ACTION, DIVE_ACTION = "RoadsterSkyIntroSkip", "RoadsterSkyIntroDive"
local HIDDEN = CF(40000, 500, 40000) -- where a copy waits when it is in no shot
local GAME_FOV = 70 -- the on-foot field of view (SettingsController ON_FOOT_FOV: Roblox's default)
local T = {
	Black = 0.12, -- s to a black screen from the "intro"
	MinBlack = 0.3, -- s of black at least (the server takes the car SkydiveConfig.Intro.Fade s after t0)
	BuildMax = 6, -- s the black waits for the copies, then plays with what it has
	PreloadMax = 2.5, -- s of that for downloads (the vest, the sounds, the clothes)
	JawsOpen = 0.9, -- s: the black splits into the bars over the first shot's start
	SkipFrom = 0.6, -- s into the film before the corner control shows
	PressFrom = 0.35, -- s of the hold before a press counts (a key still held from the skip)
	Resend = 1.5, Resends = 3, -- the press again after this, at most this many times, while no "start" came
	HoldSpare = 10, -- s past SkydiveConfig.Intro.HoldMax in the hold with no "start": everything back (the server failed)
	Errors = 5, -- frames that errored before the film gives up
	-- RING RUN 2026-11-27: an event intro's streaming wait (S's SkydiveConfig.Intro.EventLoad, else this) and its black's cap
	EventLoad = 10, -- s from the "intro" at most
	SpotEvery = 0.25, -- s between two rounds of the deck's rays
	-- (V5 2026-11-28: CallPop went with the call card)
	HandOverFade = 0.4, -- V5 2026-11-28: s the film's sound fades from the dive's first frame (V5_sounds.md rule 5)
}
local function eventLoad(): number
	return tonumber((K.Intro :: any).EventLoad) or T.EventLoad
end

-- ScreenGuis the film never turns off: the game's fade, and the talk's own (it closes itself as the intro starts, after its
-- ACCEPT: turned back on at the end they would leave its full-screen tap layer over the game)
-- SKYDIVE 4 2026-11-27: and the sky stage's white-out (Controllers/SkydiveSkyController: the film climbs through the deck)
local LEAVE_GUIS = { RoadsterFade = true, HeistTalk = true, HeistTalkBack = true, HeistCall = true, SkyStageWhite = true }

local S: any = nil -- the intro on this screen (nil = none)
local lastT0: number? = nil

---------------------------------------------------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------------------------------------------------
local function lazy(folder: string, name: string): any
	local f = script.Parent.Parent:FindFirstChild(folder)
	local m = f and f:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m :: any)
	return if ok and type(mod) == "table" then mod else nil
end

local function warnOnce(s: any, key: string, ...: any)
	if s and not s.warned[key] then
		s.warned[key] = true
		warn("[SkydiveIntro]", key, ...)
	end
end

local function phone(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- "Keyboard" | "Gamepad" | "Touch": the device in use (UI/SkydiveHud's rule)
local function inputKind(): string
	local tp = UserInputService:GetLastInputType()
	local name = tp.Name
	if string.sub(name, 1, 7) == "Gamepad" then
		return "Gamepad"
	elseif tp == Enum.UserInputType.Touch then
		return "Touch"
	elseif tp == Enum.UserInputType.Keyboard or string.sub(name, 1, 5) == "Mouse" then
		return "Keyboard"
	end
	return if phone() then "Touch" else "Keyboard"
end

local function noCollide(m: Instance)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
		end
	end
end

-- the ground under a point (the map and the terrain only: no car, character or copy)
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true
local function groundAt(p: Vector3, up: number?, down: number?): number?
	local map = workspace:FindFirstChild("Map")
	groundParams.FilterDescendantsInstances = if map then { map, workspace.Terrain } else { workspace.Terrain }
	local hit = workspace:Raycast(p + V3(0, up or 6, 0), V3(0, -((up or 6) + (down or 30)), 0), groundParams)
	return if hit then hit.Position.Y else nil
end

-- the ground frame (wheels on y = 0, -Z = the nose) under a car's chassis
local function groundFrame(cf: CFrame, fallbackY: number?): CFrame
	local look = V3(cf.LookVector.X, 0, cf.LookVector.Z)
	look = if look.Magnitude > 1e-3 then look.Unit else V3(0, 0, -1)
	local y = groundAt(cf.Position, 2, 12) or fallbackY or (cf.Position.Y - 1.85)
	return CFrame.lookAt(V3(cf.Position.X, y, cf.Position.Z), V3(cf.Position.X, y, cf.Position.Z) + look)
end

---------------------------------------------------------------------------------------------------------------------
-- The screen: the black and the bars (the film's), the corner SKIP and the SKY DIVE button (the kit's look)
---------------------------------------------------------------------------------------------------------------------
-- V5 2026-11-28 (design section 7): the HUD's own units. UIController's scale (s = clamp(min(w / dx, h / dy), 0.5, 3.2) on
-- its safe-area gui, design 844 x 390 on phones else 1280 x 720, a TV x 1.15), else the same rule on `gui`'s size; and the
-- device class: phone, tablet (touch, not a phone), tv (IsTenFootInterface, not a phone)
local function hudUnits(gui: GuiBase2d?): (number, boolean, boolean, boolean)
	local UI = lazy("UI", "UIController")
	local abs = if gui then gui.AbsoluteSize else Vector2.new(1280, 720)
	local isPhone = if UI and type(UI.phone) == "boolean" and (UI.scale or 0) > 0 and UI.gui then UI.phone else math.min(abs.X, abs.Y) < 520
	local okTen, ten = pcall(function()
		return game:GetService("GuiService"):IsTenFootInterface()
	end)
	local tv = okTen and ten == true and not isPhone
	local sc = if UI and UI.gui and tonumber(UI.scale) and UI.scale > 0 then UI.scale else nil
	if not sc then
		local design = if isPhone then Vector2.new(844, 390) else Vector2.new(1280, 720)
		sc = math.clamp(math.min(abs.X / design.X, abs.Y / design.Y), 0.5, 3.2)
		if tv then
			sc = math.min(3.2, sc * 1.15)
		end
	end
	local tablet = UserInputService.TouchEnabled and not isPhone
	return sc :: number, isPhone, tablet, tv
end
SkydiveIntroController._hudUnits = hudUnits

-- V5 2026-11-28 ROUND 2: a touch button's invisible hit area (a transparent TextButton over the drawn one, at least HIT_PX
-- screen px both ways, centred on it); syncHit keeps it on its button each frame (written only when it moved)
local HIT_PX = 44
SkydiveIntroController.HIT_PX = HIT_PX
function SkydiveIntroController.hitSize(w: number, h: number): (number, number)
	return math.max(w, HIT_PX), math.max(h, HIT_PX)
end
local function makeHit(parent: Instance, z: number, onDown: (() -> ())?, onUp: (() -> ())?, onActivate: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Name = "Hit"
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Selectable = false
	b.Visible = false
	b.ZIndex = z
	if onDown then
		b.MouseButton1Down:Connect(onDown)
	end
	if onUp then
		b.MouseButton1Up:Connect(onUp)
		b.MouseLeave:Connect(onUp)
	end
	b.Activated:Connect(onActivate)
	b.Parent = parent
	return b
end
local function syncHit(hit: TextButton?, target: GuiObject?, on: boolean)
	if not hit then
		return
	end
	local show = on and target ~= nil and target.Visible
	if hit.Visible ~= show then
		hit.Visible = show
	end
	if not show or not target then
		return
	end
	local parent = hit.Parent :: GuiBase2d
	local size, at = target.AbsoluteSize, target.AbsolutePosition - parent.AbsolutePosition
	local w, h = SkydiveIntroController.hitSize(size.X, size.Y)
	local cx, cy = at.X + size.X / 2, at.Y + size.Y / 2
	local pos = UDim2.fromOffset(math.floor(cx - w / 2 + 0.5), math.floor(cy - h / 2 + 0.5))
	local sz = UDim2.fromOffset(math.ceil(w), math.ceil(h))
	if hit.Position ~= pos then
		hit.Position = pos
	end
	if hit.Size ~= sz then
		hit.Size = sz
	end
end

local function buildScreen(s: any)
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local AAC = s.mods.AAConfig
	local UIKit = s.mods.UIKit
	local g = Instance.new("ScreenGui")
	g.Name = "SkyIntroFilm"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.ScreenInsets = Enum.ScreenInsets.None
	g.DisplayOrder = 96
	g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local function black(name: string, z: number): Frame
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundColor3 = Color3.new(0, 0, 0)
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.ZIndex = z
		f.Parent = g
		return f
	end
	s.barTop = black("Top", 5)
	s.barBottom = black("Bottom", 5)
	s.barBottom.AnchorPoint = Vector2.new(0, 1)
	s.barBottom.Position = UDim2.fromScale(0, 1)
	s.veil = black("Veil", 9)
	s.veil.Size = UDim2.fromScale(1, 1)
	s.jawX = 1
	s.barShare, s.fovK = 0.128, 1
	g.Parent = pg
	s.filmGui = g
	local function fit()
		local size = g.AbsoluteSize
		if AAC and AAC.filmShape and size.Y > 0 then
			local bar, fovK = AAC.filmShape(size.X, size.Y)
			s.barShare, s.fovK = bar, fovK
		end
		local x = s.jawX
		s.jawX = nil
		s.jaws(x)
		if s.dive then
			s.dive.Position = UDim2.new(0.5, 0, 1 - s.barShare, -math.floor(size.Y * 0.025))
		end
		-- V5 2026-11-28: the HUD's units (section 7): the controls x its UI scale, SKIP's corner in units (a TV: title-safe)
		local sc, isPhone, _, tv = hudUnits(s.ctrlGui or g)
		s.unitScale = sc
		if s.skipBtn and s.skipScale then
			s.skipScale.Scale = sc
			local inX, inY = (if isPhone then 12 else 18) * sc, (if isPhone then 8 else 12) * sc
			if tv then
				local full = g.AbsoluteSize
				inX, inY = math.max(inX, full.X * 0.05), math.max(inY, full.Y * 0.05)
			end
			s.skipBtn.Position = UDim2.new(1, -math.floor(inX + 0.5), 0, math.floor(inY + 0.5))
		end
	end
	s.jaws = function(x: number)
		if s.jawX == x then
			return
		end
		s.jawX = x
		local edge = if AAC and AAC.jawEdge then AAC.jawEdge(s.barShare, x) else s.barShare + (0.5 - s.barShare) * (1 - x)
		s.barTop.Size = UDim2.fromScale(1, edge)
		s.barBottom.Size = UDim2.fromScale(1, edge)
	end
	s.curtain = function(bars: number, veil: number)
		s.barTop.BackgroundTransparency = 1 - bars
		s.barBottom.BackgroundTransparency = 1 - bars
		s.veil.BackgroundTransparency = 1 - veil
	end
	table.insert(s.conns, g:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))

	-- the controls: their own ScreenGui inside the device's safe area (phones: clear of the notch and Roblox's top bar)
	local c = Instance.new("ScreenGui")
	c.Name = "SkyIntroControls"
	c.ResetOnSpawn = false
	c.IgnoreGuiInset = false
	c.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	c.DisplayOrder = 97
	c.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	c.Parent = pg
	s.ctrlGui = c
	if UIKit then
		local C, F = UIKit.C, UIKit.F
		-- V5 2026-11-28: the phone's sizes on a phone only (a tablet takes the 348 x 78 button: section 7)
		local _, P = hudUnits(c)
		local function strokeOf(o: Instance, color: Color3, thick: number)
			local st = UIKit.stroke(o, color, thick)
			pcall(function()
				(st :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center -- (the fill reaches under its stroke)
			end)
			return st
		end
		-- SKIP: a small pill in the top-right corner: two chevrons (fast forward) and the device's key, no word
		local sh = if P then 34 else 40 -- (V5 2026-11-28: units, x the HUD's scale by its UIScale: section 7)
		local skip = Instance.new("TextButton")
		skip.Name = "Skip"
		skip.Text = ""
		skip.AutoButtonColor = false
		skip.BorderSizePixel = 0
		skip.AnchorPoint = Vector2.new(1, 0)
		skip.Position = UDim2.new(1, -(if P then 12 else 18), 0, if P then 8 else 12)
		skip.Size = UDim2.fromOffset(sh * 2, sh)
		skip.AutomaticSize = Enum.AutomaticSize.X
		skip.BackgroundColor3 = C.raised
		skip.BackgroundTransparency = 0.15
		skip.Visible = false
		skip.Selectable = false
		UIKit.corner(skip, "full")
		strokeOf(skip, C.panel, 1.5) -- (a darker shade of its fill)
		UIKit.pad(skip, math.floor(sh * 0.32), math.floor(sh * 0.32), 0, 0)
		UIKit.list(skip, "x", 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		local chev = UIKit.frame(skip, { Name = "Chevrons", Size = UDim2.fromOffset(math.floor(sh * 0.62), math.floor(sh * 0.62)), LayoutOrder = 1 })
		UIKit.boostIcon(chev, math.floor(sh * 0.62), C.silver, UDim2.fromScale(0.5, 0.5))
		local skipGlyph = UIKit.frame(skip, { Name = "Glyph", Size = UDim2.fromOffset(0, sh), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2 })
		UIKit.list(skipGlyph, "x", 0, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		local skipScale = Instance.new("UIScale")
		skipScale.Parent = skip
		skip.Parent = c
		s.skipBtn, s.skipGlyph, s.skipScale = skip, skipGlyph, skipScale
		skip.Activated:Connect(function()
			UIKit.sound("click", skip)
			if S == s then
				s.onSkip()
			end
		end)

		-- SKY DIVE (SKYDIVE 4 2026-11-27; the user: "make sky dive button designed better"): the film's one call to act, in the
		-- game's cyan and with depth: a soft shadow, a darker lip the face stands on (the face goes down onto it while pressed),
		-- a face lit from above (a gradient), its stroke a darker shade of the face, a pressed-in well with a parachute drawn
		-- from frames, the words, the device's key. Low in the middle, over the bottom bar's top edge (the film's gui: no
		-- insets; the bottom middle is inside every phone's safe area, and Roblox's jump button is hidden while the film plays).
		local dh = if P then 60 else 78
		local dw = if P then 256 else 348
		local LIP = if P then 5 else 6
		local FACE_TOP, FACE_BOTTOM = Color3.fromRGB(168, 242, 255), Color3.fromRGB(58, 196, 240)
		local FACE_LIP, FACE_STROKE = Color3.fromRGB(20, 112, 150), Color3.fromRGB(14, 88, 120)
		local INK, WELL = Color3.fromRGB(8, 40, 58), Color3.fromRGB(22, 122, 162)
		local FACE_REST = Color3.fromRGB(236, 236, 236) -- (the gradient multiplies the face's colour: white while hovered)
		local dive = UIKit.frame(g, { Name = "SkyDive", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(dw, dh + LIP), Visible = false, ZIndex = 12 })
		local scale = Instance.new("UIScale")
		scale.Parent = dive
		local shadow = UIKit.frame(dive, {
			Name = "Shadow", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, LIP + 5), Size = UDim2.fromOffset(dw + 8, dh),
			BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.62, ZIndex = 11,
		})
		UIKit.corner(shadow, "full")
		local lip = UIKit.frame(dive, { Name = "Lip", Position = UDim2.fromOffset(0, LIP), Size = UDim2.fromOffset(dw, dh), BackgroundColor3 = FACE_LIP, BackgroundTransparency = 0, ZIndex = 12 })
		UIKit.corner(lip, "full")
		local face = Instance.new("TextButton")
		face.Name = "Face"
		face.Text = ""
		face.AutoButtonColor = false
		face.BorderSizePixel = 0
		face.Size = UDim2.fromOffset(dw, dh)
		face.BackgroundColor3 = FACE_REST
		face.BackgroundTransparency = 0
		face.Selectable = false
		face.ZIndex = 13
		UIKit.corner(face, "full")
		strokeOf(face, FACE_STROKE, 2) -- (a darker shade of the face)
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new(FACE_TOP, FACE_BOTTOM)
		grad.Parent = face
		face.Parent = dive
		local row = UIKit.frame(face, { Name = "Row", Size = UDim2.fromScale(1, 1), ZIndex = 14 })
		UIKit.list(row, "x", math.floor(dh * 0.16), Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		-- the well and its parachute: a dome (the top half of a disc), three lines down to the jumper
		local wd = math.floor(dh * 0.68 / 2) * 2
		local well = UIKit.frame(row, { Name = "Well", Size = UDim2.fromOffset(wd, wd), BackgroundColor3 = WELL, BackgroundTransparency = 0, LayoutOrder = 1, ZIndex = 14 })
		UIKit.corner(well, "full")
		strokeOf(well, FACE_STROKE, 1.5)
		local gd = math.floor(wd * 0.62 / 2) * 2
		local chute = UIKit.frame(well, { Name = "Chute", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(gd, gd), ZIndex = 15 })
		local dome = UIKit.frame(chute, { Name = "Dome", Size = UDim2.fromOffset(gd, gd / 2), ClipsDescendants = true, ZIndex = 15 })
		local disc = UIKit.frame(dome, { Name = "Disc", Size = UDim2.fromOffset(gd, gd), BackgroundColor3 = C.white, BackgroundTransparency = 0, ZIndex = 15 })
		UIKit.corner(disc, "full")
		local thick = math.max(2, math.floor(gd * 0.08 + 0.5))
		local function line(cx: number, cy: number, len: number, rot: number)
			UIKit.frame(chute, {
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(cx, cy), Size = UDim2.fromOffset(math.floor(len * gd + 0.5), thick), Rotation = rot,
				BackgroundColor3 = C.white, BackgroundTransparency = 0, ZIndex = 15,
			})
		end
		line(0.29, 0.68, 0.55, 41)
		line(0.71, 0.68, 0.55, -41)
		line(0.5, 0.68, 0.36, 90)
		local jd = math.max(4, math.floor(gd * 0.22 / 2 + 0.5) * 2)
		local jumper = UIKit.frame(chute, { Name = "Jumper", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.92), Size = UDim2.fromOffset(jd, jd), BackgroundColor3 = C.white, BackgroundTransparency = 0, ZIndex = 15 })
		UIKit.corner(jumper, "full")
		local words = UIKit.label(row, "SKY DIVE", if P then 22 else 28, F.display, INK, {
			Name = "Words", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 2, ZIndex = 14,
		})
		words.TextXAlignment = Enum.TextXAlignment.Center
		local diveGlyph = UIKit.frame(row, { Name = "Glyph", Size = UDim2.fromOffset(0, dh), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 3, ZIndex = 14 })
		UIKit.list(diveGlyph, "x", 0, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
		s.dive, s.diveFace, s.diveScale, s.diveGlyph, s.diveWords = dive, face, scale, diveGlyph, words
		local function press(down: boolean)
			face.Position = UDim2.fromOffset(0, if down then LIP - 1 else 0)
		end
		face.MouseButton1Down:Connect(function()
			press(true)
		end)
		face.MouseButton1Up:Connect(function()
			press(false)
		end)
		face.Activated:Connect(function()
			UIKit.sound("click", face)
			if S == s then
				s.onDive()
			end
		end)
		face.MouseEnter:Connect(function()
			face.BackgroundColor3 = C.white
		end)
		face.MouseLeave:Connect(function()
			face.BackgroundColor3 = FACE_REST
			press(false)
		end)
		-- V5 2026-11-28 ROUND 2 (the coordinator): on touch devices each button gets an invisible HIT AREA of at least HIT_PX
		-- screen px both ways, centred on what is drawn (the drawn sizes stay the one-ratio rule's); it presses the same way
		if UserInputService.TouchEnabled then
			s.skipHit = makeHit(c, 20, nil, nil, function()
				UIKit.sound("click", skip)
				if S == s then
					s.onSkip()
				end
			end)
			s.diveHit = makeHit(g, 20, function()
				press(true)
			end, function()
				press(false)
			end, function()
				UIKit.sound("click", face)
				if S == s then
					s.onDive()
				end
			end)
		end
	else
		warnOnce(s, "no UIKit: the hold's button can't be drawn (the key and pad button still work)")
	end
	table.insert(s.conns, c:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)) -- V5 2026-11-28: the units follow the safe area
	fit()
end

-- the device's glyphs on the two controls (change-only)
local function drawGlyphs(s: any)
	local UIKit = s.mods.UIKit
	if not UIKit or not s.dive then
		return
	end
	local kind = inputKind()
	if s.glyphKind == kind then
		return
	end
	s.glyphKind = kind
	for _, holder in { s.skipGlyph, s.diveGlyph } do
		for _, ch in holder:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
	end
	local _, P = hudUnits(s.ctrlGui)
	if kind == "Keyboard" then
		UIKit.keycap(s.skipGlyph, "SPACE", if P then 20 else 24, 1)
		UIKit.keycap(s.diveGlyph, "SPACE", if P then 26 else 30, 1)
	elseif kind == "Gamepad" then
		UIKit.padImage(s.skipGlyph, Enum.KeyCode.ButtonB, if P then 24 else 28, 1)
		UIKit.padImage(s.diveGlyph, Enum.KeyCode.ButtonA, if P then 32 else 38, 1)
	end
	-- (touch: none; the control itself is the hint)
	s.skipGlyph.Visible = kind ~= "Touch"
	s.diveGlyph.Visible = kind ~= "Touch"
end
-- (V5 2026-11-28: the glyphs' sizes are units now: their buttons carry the HUD's UIScale)

---------------------------------------------------------------------------------------------------------------------
-- The copies
---------------------------------------------------------------------------------------------------------------------
-- a vest clone, scaled to a body's torso about its fitting frame, its parts unanchored for welds (none made here)
local function makeVest(s: any, upper: BasePart, lower: BasePart?, parent: Instance): any
	local tpl = s.vestTpl
	if not tpl then
		return nil
	end
	local m = tpl:Clone()
	m.Name = "IntroVest"
	local pivot = tpl:GetPivot()
	local k = V3(upper.Size.X / 2, (upper.Size.Y + (if lower then lower.Size.Y else upper.Size.Y * 0.25)) / 2, upper.Size.Z)
	local parts = {}
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then
			d:Destroy() -- (its own joints: these welds hold it; never run anything of a model)
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(d.CFrame)
			local R = rel.Rotation
			local function along(axis: Vector3): number
				return math.abs(axis.X) * k.X + math.abs(axis.Y) * k.Y + math.abs(axis.Z) * k.Z
			end
			d.Size = V3(d.Size.X * along(R.XVector), d.Size.Y * along(R.YVector), d.Size.Z * along(R.ZVector))
			d.Anchored = false
			d.Massless = true
			d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			d.CastShadow = false
			local w = Instance.new("Weld")
			w.Name = "IntroVestWeld"
			w.Part1 = d
			w.Parent = d
			table.insert(parts, { part = d, rel = CF(rel.Position * k) * R, weld = w })
		end
	end
	m.Parent = parent
	return { model = m, parts = parts, k = k, kU = (k.X + k.Y + k.Z) / 3, anchor = nil :: BasePart? }
end

-- the vest's welds: held by `part` (its frame now `partCF`, by the joints), its pivot at `world`
local function holdVest(vest: any, part: BasePart, partCF: CFrame, world: CFrame)
	local inv = partCF:Inverse() * world
	for _, p in vest.parts do
		if p.weld.Part0 ~= part then
			p.weld.Part0 = part
		end
		p.weld.C0 = inv * p.rel
	end
end

-- a copy of the player's avatar as they stand now (everything they wear), else their saved avatar. Taken once the server has
-- them out of the car (at most SeatWait s): seated, DriverPoseController hides the hats that stand out of the cabin
-- (Transparency 1 on their handles, this client only), and a copy would keep that.
local SEAT_WAIT = 1.2
local SEATED_SETTLE = 1.0 -- V5 2026-11-28: s at most for CineCast's late fit of the seated copy (its rig.room set last)
local function avatarCopy(s: any): Model?
	local Rig = s.mods.Rig
	local by = os.clock() + SEAT_WAIT
	while os.clock() < by and not s.done do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.SeatPart == nil then
			break
		end
		task.wait(0.05)
	end
	task.wait() -- (DriverPoseController puts the hats back on its next frame)
	if s.done then
		return nil
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local m = if hum and hum.SeatPart == nil then Rig.fromCharacter(player) else nil
	if not m then
		m = Rig.fromUser(player.UserId)
	end
	if m then
		for _, n in { K.Intro.Vest.Name, "IntroVest" } do
			local v = m:FindFirstChild(n)
			if v then
				v:Destroy() -- (never the server's own vest on a copy)
			end
		end
		for _, d in m:GetDescendants() do
			if d:IsA("Decal") then
				d.LocalTransparencyModifier = 0 -- (the face: a first-person or seated hide carried over)
			end
		end
	end
	return m
end

-- the standing copy's joints: a part's frame at film time t by its own joints and the take's angles (no engine involved)
local function makeFK(s: any, rig: any): (string, number) -> CFrame
	local Rig, DriverPose = s.mods.Rig, s.mods.DriverPose
	local chains = {}
	local RAD = math.rad
	return function(partName: string, t: number): CFrame
		local chain = chains[partName]
		if chain == nil then
			local part = rig.model:FindFirstChild(partName)
			chain = if part and part:IsA("BasePart") then DriverPose.chainTo(rig.model, part) or false else false
			chains[partName] = chain
		end
		local root = s.mods.Intro.standRoot(s.plan, t)
		if not chain then
			return root
		end
		-- V5 2026-11-28: the take at film time t (the vest's from plan.take, G's from G's start)
		local clip, ct = s.mods.Intro.standClip(s.plan, t)
		local cf = root
		for _, j in chain do
			local tr = clip.tracks[j[2]]
			local a = CFrame.identity
			if tr then
				local rx, ry, rz = Rig.sample(tr, ct)
				a = CFrame.Angles(RAD(rx), RAD(ry), RAD(rz))
			end
			cf = cf * j[1] * a * j[3]
		end
		return cf
	end
end

-- V5 ROUND 3 2026-11-28: the standing copy's own joints for shot G's solve (Shared/SkydiveIntroClips.rigOf): for each of
-- Clips.RigChains' parts the joints from its root to it ({ C0, name, C1 inverse }: DriverPose.chainTo), and the foot's and
-- the head's sizes. nil when a part or a joint is missing (the plan then solves for a standard R15 of the copy's standY).
local function standChains(s: any, model: Model): (any, any)
	local Clips, DriverPose = s.mods.Intro.Clips, s.mods.DriverPose
	if type(Clips.RigChains) ~= "table" then
		return nil, nil
	end
	local chains = {}
	for partName, names in Clips.RigChains do
		local part = model:FindFirstChild(partName)
		local chain = if part and part:IsA("BasePart") then DriverPose.chainTo(model, part) else nil
		if not chain or #chain ~= #names then
			return nil, nil
		end
		for i, n in names do
			if chain[i][2] ~= n then
				return nil, nil
			end
		end
		chains[partName] = chain
	end
	local foot, head = model:FindFirstChild("RightFoot"), model:FindFirstChild("Head")
	if not (foot and foot:IsA("BasePart") and head and head:IsA("BasePart")) then
		return nil, nil
	end
	return chains, { foot = foot.Size, head = head.Size }
end

-- the root's height over the soles by the joints (exact before anything is solved: PedController's standHeight)
local function standHeight(model: Model, fallback: number): number
	local cf = CFrame.identity
	for _, name in { "Root", "RightHip", "RightKnee", "RightAnkle" } do
		local j = model:FindFirstChild(name, true)
		if not j or not j:IsA("Motor6D") then
			return fallback
		end
		cf = cf * j.C0 * j.C1:Inverse()
	end
	local foot = model:FindFirstChild("RightFoot") :: BasePart?
	return -(cf.Y - (if foot then foot.Size.Y / 2 else 0.25))
end

---------------------------------------------------------------------------------------------------------------------
-- The set for the lifejacket (cut "full"): the car by the player, the copy in front of its nose, the vest on the bonnet
---------------------------------------------------------------------------------------------------------------------
-- the bonnet's height (car frame) at (x, z): the Roadster's own geometry where the body has it, else rays on the copy
local function surfaceFn(s: any, car: Model): (number, number) -> number
	local look = s.look or {}
	local row = s.mods.BodyKits.get(look.Body)
	local geomName = row and row.geometry
	if type(geomName) == "string" then
		local m = Shared:FindFirstChild(geomName)
		local ok, G = pcall(function()
			return require(m :: any)
		end)
		if ok and type(G) == "table" and G.edgeY then
			return function(x: number, z: number): number
				local ok2, y = pcall(G.edgeY, math.abs(x), z)
				return if ok2 and type(y) == "number" then y else 2
			end
		end
	end
	-- a template car: rays straight down on the copy along the bonnet's left half (its parts queryable for a moment)
	local H = (row and row.size and row.size.Y) or 4
	local root = car.PrimaryPart :: BasePart
	local was = {}
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.6 then
			was[d] = d.CanQuery
			d.CanQuery = true
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { car }
	local samples = {}
	for i = 0, 10 do
		local z = -8.5 + i * 0.6
		local from = root.CFrame * V3(-1.9, H + 3, z)
		local hit = workspace:Raycast(from, root.CFrame:VectorToWorldSpace(V3(0, -(H + 3), 0)), params)
		local y = if hit then root.CFrame:PointToObjectSpace(hit.Position).Y else nil
		if y and y > 0.3 and y < H * 0.9 then
			table.insert(samples, { z, y })
		end
	end
	for d, q in was do
		d.CanQuery = q
	end
	if #samples == 0 then
		warnOnce(s, "the car's bonnet was not found by rays: the vest lies at a guessed height", look.Body)
		return function()
			return H * 0.45
		end
	end
	return function(_x: number, z: number): number
		if z <= samples[1][1] then
			return samples[1][2]
		end
		for i = 2, #samples do
			if z <= samples[i][1] then
				local a, b = samples[i - 1], samples[i]
				return a[2] + (b[2] - a[2]) * (z - a[1]) / (b[1] - a[1])
			end
		end
		return samples[#samples][2]
	end
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.RespectCanCollide = false
-- how many visible map parts a box (in frame cf) meets
local function blocked(cf: CFrame, size: Vector3): number
	local map = workspace:FindFirstChild("Map")
	if not map then
		return 0
	end
	overlap.FilterDescendantsInstances = { map }
	local n = 0
	for _, p in workspace:GetPartBoundsInBox(cf, size, overlap) do
		if p.Transparency < 0.9 then
			n += 1
		end
	end
	return n
end

local function placeSet(s: any): any
	local Intro = s.mods.Intro
	local bodyInCar: CFrame = Intro.BodyInCar
	local cands = {}
	local root = s.rootCF :: CFrame?
	if s.carCF and (not root or ((s.carCF :: CFrame).Position - root.Position).Magnitude < 30) then
		table.insert(cands, groundFrame(s.carCF))
	end
	if root then
		local look = V3(root.LookVector.X, 0, root.LookVector.Z)
		look = if look.Magnitude > 1e-3 then look.Unit else V3(0, 0, -1)
		local y = groundAt(root.Position, 1, 12) or (root.Position.Y - 3)
		local p = V3(root.Position.X, y, root.Position.Z)
		for _, deg in { 0, 45, -45, 90, -90, 135, -135, 180 } do
			local body = CFrame.lookAt(p, p + look) * CFrame.Angles(0, math.rad(deg), 0)
			table.insert(cands, body * bodyInCar:Inverse())
		end
	end
	if #cands == 0 then
		return nil
	end
	local best, bestN = nil, math.huge
	for _, car in cands do
		local n = 0
		-- the ground under the wheels near the car's own level
		for _, w in { V3(-3.2, 0, -4.8), V3(3.2, 0, -4.8), V3(-3.2, 0, 5), V3(3.2, 0, 5) } do
			local g = groundAt(car * w, 2, 6)
			if not g or math.abs(g - car.Position.Y) > 1.2 then
				n += 3
			end
		end
		n += blocked(car * CF(0, 2.4, 0), V3(7.4, 3.8, 15.6)) * 2
		n += blocked(car * bodyInCar * CF(0, 3, 0), V3(2.4, 4.6, 1.4)) * 2
		n += blocked(car * CF(1.0, 4.6, -6.0), V3(1.2, 1.2, 1.2)) -- (shot A1's lens)
		-- V5 2026-11-28: shot G: the walk round the nose's left corner to the door, and G's lens beside the left front
		-- V5 ROUND 3 2026-11-28: the reworked walk's lane (out round the open door's corner: x -7.9 .. -4.6 down the
		-- car's side, the turn-in to the sill) and G's two lens points (Intro.Cam.G's eye and eye1)
		local camG = Intro.Cam.G
		n += blocked(car * CF(-6.2, 3, -4.3), V3(3.4, 4.6, 9.4)) * 2
		n += blocked(car * CF(-4.9, 3, -0.3), V3(2.2, 4.6, 2.2)) * 2 -- (in to the sill)
		n += blocked(car * CF(-3.6, 3, -9.6), V3(5.0, 4.6, 2.0)) -- (across the front of the nose)
		n += blocked(car * CF(camG.eye), V3(1.2, 1.2, 1.2))
		n += blocked(car * CF(camG.eye1 or camG.eye), V3(1.2, 1.2, 1.2))
		if n < bestN then
			best, bestN = car, n
		end
		if n == 0 then
			break
		end
	end
	if bestN > 0 then
		warnOnce(s, "no clear spot for the lifejacket's set: the least blocked one", bestN)
	end
	return best
end

-- the vest on the bonnet under the copy's right hand: the car slid along its length until the bonnet is where the vest lies
local function solveRest(s: any, carCF: CFrame, body: CFrame, fk: (string, number) -> CFrame, surf: (number, number) -> number, vest: any): (CFrame, CFrame)
	local Intro = s.mods.Intro
	local T = Intro.Clips.Times
	local hand = fk("RightHand", (s.plan and s.plan.take or 0) + T.Grab) -- (V5 2026-11-28: film time)
	local att = s.stand.model:FindFirstChild("RightGripAttachment", true)
	local grip = (hand * (if att and att:IsA("Attachment") then att.CFrame else CF(0, -0.15, 0))).Position
	local kU = if vest then vest.kU else 1
	local thick = Intro.Vest.Thick * (if vest then vest.k.Z else 1)
	local n = V3(0, 1, 0)
	local car = carCF
	local rest = Intro.vestRest(body, grip, n, kU)
	for _ = 1, 3 do
		rest = Intro.vestRest(body, grip, n, kU)
		local back = rest * V3(0, 0, thick) -- the point of its back on the bonnet
		local function f(dz: number): number
			local c = carCF * CF(0, 0, dz)
			local l = c:PointToObjectSpace(back)
			return l.Y - surf(l.X, l.Z)
		end
		local lo, hi = -3, 3
		local flo, fhi = f(lo), f(hi)
		local dz = 0
		if flo * fhi <= 0 then
			for _ = 1, 30 do
				local mid = (lo + hi) / 2
				local fm = f(mid)
				if (fm <= 0) == (flo <= 0) then
					lo, flo = mid, fm
				else
					hi = mid
				end
			end
			dz = (lo + hi) / 2
		else
			dz = if math.abs(flo) < math.abs(fhi) then lo else hi
			warnOnce(s, "the vest can't lie flush on this bonnet: a gap of", math.min(math.abs(flo), math.abs(fhi)))
		end
		car = carCF * CF(0, 0, dz)
		-- the bonnet's slope where it lies
		local l = car:PointToObjectSpace(back)
		local e = 0.15
		local dx = (surf(l.X + e, l.Z) - surf(l.X - e, l.Z)) / (2 * e)
		local dzs = (surf(l.X, l.Z + e) - surf(l.X, l.Z - e)) / (2 * e)
		n = car:VectorToWorldSpace(V3(-dx, 1, -dzs).Unit)
	end
	return Intro.vestRest(body, grip, n, kU), car
end

---------------------------------------------------------------------------------------------------------------------
-- RING RUN 2026-11-27: the event cut's pieces (the call card, the convoy, the streaming wait)
---------------------------------------------------------------------------------------------------------------------
-- (V5 2026-11-28: the call card, its colours, callCard / callHead / buildCall, went with shot E1)
local CONVOY_PAINTS = { "Red", "Blue", "White", "Orange" } -- (Config Cosmetics.Paint ids: Signature Red, Electric Blue, Pearl White, Sunset Orange)

-- the convoy's looks: the other cars on this server (their attributes, as AdminAbuseController reads its own), always the
-- Roadster's body; then the default car in four paints
local function convoyLooks(s: any, n: number): { any }
	local GameConfig = s.mods.GameConfig
	local base = GameConfig.lookAttributes({})
	local out = {}
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		for _, m in cars:GetChildren() do
			if #out >= n then
				break
			end
			if m:IsA("Model") and string.sub(m.Name, 1, 9) == "Roadster_" and m.Name ~= "Roadster_" .. player.UserId then
				local look = table.clone(base)
				for key in base do
					local v = m:GetAttribute(key)
					if type(v) == "string" and v ~= "" then
						look[key] = v
					end
				end
				look.Body = base.Body -- (Roadsters only: the convoy is the player's crowd, not a showroom)
				table.insert(out, look)
			end
		end
	end
	local i = 0
	while #out < n do
		i += 1
		local look = table.clone(base)
		local paint = CONVOY_PAINTS[(i - 1) % #CONVOY_PAINTS + 1]
		if GameConfig.findCosmetic("Paint", paint) then
			look.Paint = paint
		end
		table.insert(out, look)
	end
	return out
end

local function buildConvoy(s: any, folder: Instance)
	local M = s.mods
	local Intro, Visuals, GameConfig = M.Intro, M.Visuals, M.GameConfig
	local E = Intro.N.Event
	local n = if phone() then E.Phone else E.Count
	s.convoy = {}
	for _, look in convoyLooks(s, n) do
		if s.done then
			return
		end
		local ok, car = pcall(Visuals.createRoadster, folder, look, GameConfig)
		if ok and car then
			for _, d in car:GetDescendants() do
				if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then
					d:Destroy() -- (empty: tinted glass, nobody at the wheel)
				end
			end
			noCollide(car)
			Visuals.place(car, HIDDEN)
			local item = GameConfig.findCosmetic("BoostColor", look.BoostColor) or GameConfig.defaultItem("BoostColor")
			local c = item and item.color
			local tint = if typeof(c) == "Color3" then c elseif type(c) == "table" and c[1] then Color3.fromRGB(c[1], c[2], c[3]) else Color3.fromRGB(130, 190, 255)
			local okB, b = pcall(M.Fx.boost, car, tint)
			table.insert(s.convoy, { car = car, boost = if okB then b else nil })
		else
			warnOnce(s, "a convoy car could not be built", car)
		end
	end
end

-- the deck under a point (the map's or the terrain's, within 2.5 studs of it): streamed in
local function deckFound(p: Vector3): boolean
	local y = groundAt(p, 6, 30)
	return y ~= nil and math.abs(y - p.Y) < 2.5
end

-- THE STREAMING WAIT: "all" (every point found), "runway" (only the runway's), "none"; at most until s.got + EventLoad
local function waitSpots(s: any, plan: any): string
	local spots = s.mods.Intro.eventSpots(plan)
	local deadline = s.got + eventLoad()
	while true do
		local road, runway = true, true
		for _, sp in spots do
			if not deckFound(sp.pos) then
				if sp.runway then
					runway = false
				else
					road = false
				end
			end
		end
		if road and runway then
			return "all"
		end
		if os.clock() >= deadline or s.done then
			return if runway then "runway" else "none"
		end
		task.wait(T.SpotEvery)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The build (behind the black; it yields)
---------------------------------------------------------------------------------------------------------------------
local function build(s: any)
	local M = s.mods
	local Intro, Visuals, GameConfig = M.Intro, M.Visuals, M.GameConfig
	local folder = Instance.new("Folder")
	folder.Name = "SkyIntroFilm"
	folder.Parent = workspace
	s.folder = folder
	-- the look: the player's equipped, as CineDirector reads it
	local UI = lazy("UI", "UIController")
	s.UI = UI
	local look = GameConfig.lookAttributes(UI and UI.profile and UI.profile.equipped)
	s.look = look
	-- the car
	local okCar, car = pcall(Visuals.createRoadster, folder, look, GameConfig)
	if okCar and car then
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then
				d:Destroy() -- (the builder's own seated figure: the copy drives)
			end
		end
		noCollide(car)
		pcall(Visuals.setPlate, car, player.Name)
		pcall(Visuals.setInteriorView, car, true) -- (see-through glass: the driver and the vest show from outside)
		local fx = lazy("Controllers", "CosmeticFxController")
		if fx and fx.applyTo then
			pcall(fx.applyTo, car, look)
		end
		Visuals.place(car, HIDDEN)
		s.car = car
		-- BOOST in the car's own jet colour (CineDirector's way)
		local item = GameConfig.findCosmetic("BoostColor", look.BoostColor) or GameConfig.defaultItem("BoostColor")
		local c = item and item.color
		local tint = if typeof(c) == "Color3" then c elseif type(c) == "table" and c[1] then Color3.fromRGB(c[1], c[2], c[3]) else Color3.fromRGB(130, 190, 255)
		local okB, b = pcall(M.Fx.boost, car, tint)
		s.boost = if okB then b else nil
		-- (V5 2026-11-28: the call's centre-screen face is no longer measured: E1 is gone)
	else
		warnOnce(s, "the car copy could not be built", car)
	end
	s.exhaust = lazy("Controllers", "ExhaustFxController")
	-- the vest
	local assets = ReplicatedStorage:FindFirstChild("RoadsterAssets") or ReplicatedStorage:WaitForChild("RoadsterAssets", 2)
	local props = assets and (assets:FindFirstChild("SkyProps") or assets:WaitForChild("SkyProps", 2))
	local tpl = props and (props:FindFirstChild(K.Intro.Vest.Template) or props:WaitForChild(K.Intro.Vest.Template, 2))
	s.vestTpl = if tpl and tpl:IsA("Model") then tpl else nil
	if not s.vestTpl then
		warnOnce(s, "no vest at ReplicatedStorage.RoadsterAssets.SkyProps." .. K.Intro.Vest.Template .. ": the film plays without it")
	end
	if s.done then
		return
	end
	-- the driver (every cut)
	local seatModel = avatarCopy(s)
	if seatModel then
		local okS, rig = pcall(M.Cast.seated, seatModel, folder, false, HIDDEN, M.BodyKits.seat(look.Body, false))
		if okS and rig then
			s.seated = rig
			local up = rig.model:FindFirstChild("UpperTorso") :: BasePart?
			if up then
				local v = makeVest(s, up, rig.model:FindFirstChild("LowerTorso") :: BasePart?, rig.model)
				if v then
					holdVest(v, up, up.CFrame, up.CFrame) -- worn: its pivot on the UpperTorso (C0 = the fitting frame)
					s.seatVest = v
				end
			end
		else
			warnOnce(s, "the driver copy could not be seated", rig)
			seatModel:Destroy()
		end
	else
		warnOnce(s, "no avatar copy for the driver")
	end
	-- RING RUN 2026-11-27: the event cut's convoy (copies behind the player's car in E2 .. E4)
	if s.cut == "event" and not s.done then
		local okC, errC = pcall(buildConvoy, s, folder)
		if not okC then
			warnOnce(s, "the convoy: " .. tostring(errC))
		end
	end
	-- the standing copy and the set (the lifejacket)
	local ctx: any = { apex = s.apex, facing = Intro.facing(s.pad) }
	if s.cut == "event" then
		ctx.convoy = if s.convoy then #s.convoy else 0
	end
	-- V5 2026-11-28: shot G ends in the seated copy's own seat and pose (CineCast fits it a moment after it is made: wait
	-- for that, at most SEATED_SETTLE s), and the standing copy is scaled as the seated one is, so the two match at the swap
	local gearOn = s.cut == "full" or s.cut == "event"
	if gearOn and s.seated then
		local by = os.clock() + SEATED_SETTLE
		while s.seated.room == nil and os.clock() < by and not s.done do
			task.wait(0.05)
		end
		if typeof(s.seated.seat) == "CFrame" and type(s.seated.base) == "table" then
			ctx.seat = { root = s.seated.seat, base = s.seated.base }
		end
	end
	-- SKYDIVE 4 2026-11-27: the first sky rings under the apex, for the hold's aim (Shared/SkydiveIntro.holdAim)
	pcall(function()
		local View = require(Shared:WaitForChild("SkydiveView") :: any)
		local Sky = require(Shared:WaitForChild("Skydive") :: any)
		local first = nil
		for _, row in View.ringList(Sky) do
			if row.stage == "sky" and (not first or row.index < first.index) then
				first = row
			end
		end
		if first then
			ctx.rings = { first.pos }
		end
	end)
	if gearOn and not s.done then
		local m = avatarCopy(s)
		if m and s.seated then
			-- V5 2026-11-28: the seated copy's size (CineCast may have scaled it to fit the cabin)
			local okK, k = pcall(function()
				return s.seated.model:GetScale()
			end)
			local okM, mk = pcall(function()
				return m:GetScale()
			end)
			if okK and okM and type(k) == "number" and type(mk) == "number" and math.abs(k - mk) > 0.005 then
				pcall(function()
					m:ScaleTo(k)
				end)
			end
		end
		if m then
			local okR, rig = pcall(M.Rig.new, m, folder)
			if okR and rig then
				rig:setBase({})
				s.stand = rig
				s.standY = standHeight(m, rig.standY or 3)
				local up = m:FindFirstChild("UpperTorso") :: BasePart?
				if up then
					local v = makeVest(s, up, m:FindFirstChild("LowerTorso") :: BasePart?, folder)
					if v then
						-- held at once (unwelded, its unanchored parts would fall): by the copy's root until its first shot
						local r = rig.root :: BasePart
						holdVest(v, r, r.CFrame, r.CFrame)
						s.standVest = v
					end
				end
			else
				m:Destroy()
			end
		end
		-- V5 2026-11-28: the event's set is FIXED at the runway's head (the car at Car.Runway, where E4 stops it); "full" finds
		-- its spot by the player (placeSet)
		local fixed = s.cut == "event"
		local carCF = if fixed then Intro.eventSetCar() else placeSet(s)
		if carCF and s.stand and s.car then
			local body = carCF * Intro.BodyInCar
			local by = if fixed then nil else groundAt(body.Position, 2, 6)
			if by then
				body = body + V3(0, by - body.Position.Y, 0)
			end
			ctx.set = { car = carCF, body = body, standY = s.standY, points = {} }
			-- V5 ROUND 3 2026-11-28: the copy's own joints for shot G's walk and sit (after its scale is set: as it is shown)
			local okC, chains, sizes = pcall(standChains, s, s.stand.model)
			if okC and chains then
				ctx.set.chains = chains
				ctx.set.sizes = sizes
			else
				warnOnce(s, "the standing copy's joints could not be read: shot G is solved for a standard body", if okC then nil else chains)
			end
			s.plan = Intro.plan(s.cut, ctx) -- (a first plan: the joints need it to stand the copy)
			local a0 = s.plan.take or 0 -- (V5 2026-11-28: the vest's take starts here in film time)
			local fk = makeFK(s, s.stand)
			s.fk = fk
			Visuals.place(s.car, carCF)
			local surf = surfaceFn(s, s.car)
			local rest, car2 = solveRest(s, carCF, body, fk, surf, s.standVest)
			if fixed then
				-- (the car stays where E4 stopped it: the copy and the vest move along its length instead, by the same amount)
				local back = carCF * car2:Inverse()
				body = back * body
				rest = back * rest
				ctx.set.body = body
				s.plan = Intro.plan(s.cut, ctx)
			else
				ctx.set.car = car2
			end
			ctx.set.vestRest = rest
			local T = Intro.Clips.Times
			local k = if s.standVest then s.standVest.k else V3(1, 1, 1)
			ctx.set.points = {
				vest = rest.Position,
				chest = fk("UpperTorso", a0 + 2.8).Position,
				waist = (fk("UpperTorso", a0 + T.Click) * CF(0, -0.62 * k.Y, -0.62 * k.Z)).Position,
				head = fk("Head", a0 + 6.45).Position,
			}
		else
			warnOnce(s, "the lifejacket's set could not be made: the film starts at the run")
		end
	end
	-- (RING RUN 2026-11-27: DIVE AGAIN's jets cut lifts off where the server says, its "intro" start: the car's ground, else
	-- where the player stands)
	local startAt: CFrame? = s.startCF or s.carCF
	if (s.cut == "bounce" or s.cut == "jets") and startAt then
		ctx.start = groundFrame(startAt, if s.cut == "bounce" then K.World.Street else K.Land.Islet.top)
	end
	local cut = s.cut
	if cut == "full" and not (ctx.set and ctx.set.vestRest) then
		cut = "run" -- (no set: the run's shots; the server's clock is the full cut's, the hold only waits longer)
		s.lateHold = (K.Intro.Cuts :: any).full - (K.Intro.Cuts :: any).run
	elseif cut == "event" and not (ctx.set and ctx.set.vestRest) then
		-- V5 2026-11-28: no gear-on set for the event: the run cut (its hold waits for the server's moment: eventHold)
		cut = "run"
		warnOnce(s, "the event's gear-on set could not be made: the run cut plays")
	end
	s.plan = Intro.plan(cut, ctx)
	if s.plan.warn then
		warn("[SkydiveIntro]", s.plan.warn)
	end
	-- RING RUN 2026-11-27: an event intro waits (behind the black) for the places its shots stand on to stream in, then
	-- plays what it can: the cut, else the run cut (the runway is in), else straight to the hold (nothing to stream up there)
	if s.event then
		if s.plan.fellBack then
			warnOnce(s, "the event cut's road could not be read (" .. tostring(s.plan.fellBack) .. "): the run cut plays")
		end
		local got = waitSpots(s, s.plan)
		s.spots = got
		if s.done then
			return
		end
		if got == "runway" and s.plan.cut == "event" then
			s.plan = Intro.plan("run", ctx)
			warnOnce(s, "the sky road did not stream in time: the run cut plays")
		elseif got == "none" then
			s.startAt = s.plan.length
			warnOnce(s, "the runway did not stream in time: straight to the hold")
		end
	end
	-- the bouncer: the map's own (Persistent): squashed locally, put back after
	local map = workspace:FindFirstChild("Map")
	local land = map and (map:FindFirstChild("MXLand") or map:WaitForChild("MXLand", 1))
	local sky = land and (land:FindFirstChild("Skydive2") or land:WaitForChild("Skydive2", 1))
	local bouncer = sky and (sky:FindFirstChild("Bouncer") or sky:WaitForChild("Bouncer", 1))
	local mesh = bouncer and bouncer:IsA("Model") and bouncer.PrimaryPart
	if mesh and s.plan.ev.contact then
		local cf = mesh.CFrame
		local axes = { cf.XVector, cf.YVector, cf.ZVector }
		local upAxis, best = 2, -1
		for i, a in axes do
			if math.abs(a.Y) > best then
				upAxis, best = i, math.abs(a.Y)
			end
		end
		s.castle = { part = mesh, size = mesh.Size, cf = cf, up = upAxis, sign = if axes[upAxis].Y >= 0 then 1 else -1, on = false }
	elseif s.plan.ev.contact then
		warnOnce(s, "no bouncer at workspace.Map.MXLand.Skydive2.Bouncer: the bounce plays without the castle's squash")
	end
	if s.done then
		return -- (ended while it was building: finish() has taken back what stood; nothing more is made)
	end
	-- sound: CineAudio on the film's own table (the game's sounds)
	local okA, audio = pcall(function()
		local a = M.Audio.new(look, Intro.audio(s.plan, M.AAConfig.CineSounds or {}))
		a:prepare()
		return a
	end)
	s.audio = if okA then audio else nil
	if not okA then
		warnOnce(s, "no film sound", audio)
	end
	if s.done and s.audio then
		pcall(function()
			s.audio:stop(0)
		end)
		return
	end
	-- downloads (the vest, the clothes, the sounds) before the black opens, at most PreloadMax s
	local roots = { folder } :: { any }
	if s.audio and s.audio.folder then
		table.insert(roots, s.audio.folder)
	end
	if s.vestTpl then
		table.insert(roots, s.vestTpl)
	end
	local done = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(roots)
		end)
		done = true
	end)
	local by = os.clock() + T.PreloadMax
	while not done and os.clock() < by and S == s do
		task.wait(0.05)
	end
	-- everyone waits out of sight until their first shot
	if s.stand then
		s.stand:place(HIDDEN)
	end
	if s.seated then
		s.seated:place(HIDDEN)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- In and out
---------------------------------------------------------------------------------------------------------------------
local function enter(s: any)
	if s.entered then
		return
	end
	s.entered = true
	local cam = workspace.CurrentCamera
	s.camWas = { subject = cam.CameraSubject }
	-- every ScreenGui but ours and the game's fade (CineDirector's hideEverythingElse)
	s.hiddenGuis = {}
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if pg then
		for _, g in pg:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and g ~= s.filmGui and g ~= s.ctrlGui and not LEAVE_GUIS[g.Name] then
				g.Enabled = false
				table.insert(s.hiddenGuis, g)
			end
		end
	end
	s.coreWas = {}
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat } do
		local ok, on = pcall(function()
			return StarterGui:GetCoreGuiEnabled(kind)
		end)
		if ok and on then
			s.coreWas[kind] = true
			pcall(function()
				StarterGui:SetCoreGuiEnabled(kind, false)
			end)
		end
	end
	s.mouseWas = UserInputService.MouseIconEnabled
	UserInputService.MouseIconEnabled = false
	if s.UI then
		s.UI.modal = true
	end
	-- the real map's other things in the frame, on this client only
	local h = s.mods.LocalHide.new()
	s.hide = h
	h:characters()
	h:watch(workspace, "Cars")
	local cam2 = workspace.CurrentCamera
	h:watch(cam2, "Nameplates")
	h:watch(cam2, "CrewNametags")
	h:watch(workspace, "WorldBillboards")
	h:watch(workspace, "TaskTrailLocal")
	if s.cut == "full" then
		for _, name in { "LocalPeds", "LocalTraffic", "HeistNpcs", "MissionLocal" } do
			h:watch(workspace, name)
		end
	elseif s.cut == "event" then
		-- RING RUN 2026-11-27: the avenue's lens stands on its sidewalk: its people and any traffic out of the way
		for _, name in { "LocalPeds", "LocalTraffic" } do
			h:watch(workspace, name)
		end
	end
	s.quiet = s.mods.WorldQuiet.new({ fadeOut = 0.3, fadeIn = 1 })
	s.quiet:start()
end

local finish: (string, boolean?) -> ()

-- the car flies on for a moment after the dive took over (empty: the driver is the real body now), fading, then gone
local function linger(s: any)
	local car = s.car
	local plan = s.plan
	if not car or not plan or not car.Parent then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "SkyIntroLinger"
	f.Parent = workspace
	car.Parent = f
	s.car = nil
	local from = car:GetPivot()
	local parts = {}
	for _, d in car:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			table.insert(parts, d)
		end
	end
	local Intro, Visuals = s.mods.Intro, s.mods.Visuals
	local exhaust = s.exhaust
	local t0 = os.clock()
	local conn: RBXScriptConnection? = nil
	local function stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
		pcall(function()
			if exhaust and exhaust.display then
				exhaust.display(nil)
			end
		end)
		f:Destroy()
	end
	conn = RunService.Heartbeat:Connect(function()
		local ok = pcall(function()
			local age = os.clock() - t0
			if age >= Intro.LingerTime then
				stop()
				return
			end
			Visuals.place(car, Intro.linger(plan, from, age))
			local fade = math.clamp((age - (Intro.LingerTime - 0.3)) / 0.3, 0, 1)
			if fade > 0 then
				for _, p in parts do
					(p :: any).LocalTransparencyModifier = fade
				end
			end
		end)
		if not ok then
			stop()
		end
	end)
	task.delay(Intro.LingerTime + 1, function()
		if f.Parent then
			stop()
		end
	end)
end

-- Everything back. Runs once whatever happened; each step on its own, so one failing can't strand the player.
-- handOver = the dive took over: a hard cut to the game's camera this frame, the car copy flies on a moment.
finish = function(why: string, handOver: boolean?)
	local s = S
	if not s then
		return
	end
	S = nil
	s.done = true
	local function try(name: string, fn: () -> ())
		local ok, err = pcall(fn)
		if not ok then
			warn("[SkydiveIntro] restore", name, why, err)
		end
	end
	try("binds", function()
		RunService:UnbindFromRenderStep(BIND)
	end)
	try("bindFov", function()
		RunService:UnbindFromRenderStep(BIND_FOV)
	end)
	try("actions", function()
		ContextActionService:UnbindAction(SKIP_ACTION)
		ContextActionService:UnbindAction(DIVE_ACTION)
	end)
	for _, c in s.conns do
		try("conn", function()
			c:Disconnect()
		end)
	end
	try("audio", function()
		if s.audio then
			s.audio:stop(if handOver then T.HandOverFade else 0.25) -- (V5 2026-11-28: 0.4 s, the dive's wind in over the same)
		end
	end)
	try("castle", function()
		local c = s.castle
		if c and c.part.Parent then
			c.part.Size = c.size
			c.part.CFrame = c.cf
		end
	end)
	-- the driver copy goes at once (at a hand-over the real body is in the sky now); the car flies on or goes
	try("seated", function()
		if s.seated then
			s.seated:destroy()
			s.seated = nil
		end
	end)
	if handOver and s.car and s.entered then
		try("linger", function()
			linger(s)
		end)
	else
		try("jets", function()
			if s.exhaust and s.exhaust.display and s.jetsOn then
				s.exhaust.display(nil)
			end
		end)
	end
	if s.entered then
		try("camera", function()
			local cam = workspace.CurrentCamera
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			cam.CameraType = Enum.CameraType.Custom
			cam.CameraSubject = hum or s.camWas.subject
			if player:GetAttribute("ClientMode") ~= "Driving" then
				cam.FieldOfView = GAME_FOV
			end
		end)
		try("guis", function()
			for _, g in s.hiddenGuis or {} do
				if g.Parent then
					g.Enabled = true
				end
			end
		end)
		try("core", function()
			for kind in s.coreWas or {} do
				StarterGui:SetCoreGuiEnabled(kind, true)
			end
		end)
		try("mouse", function()
			UserInputService.MouseIconEnabled = if s.mouseWas == nil then true else s.mouseWas
		end)
		try("modal", function()
			if s.UI and player:GetAttribute("TalkActive") ~= true then
				s.UI.modal = false
			end
		end)
		try("hide", function()
			if s.hide then
				s.hide:restore()
			end
		end)
		try("quiet", function()
			if s.quiet then
				s.quiet:stop()
			end
		end)
	else
		-- (never entered: still nothing of ours may stay; the camera was never taken)
		try("hide0", function()
			if s.hide then
				s.hide:restore()
			end
		end)
	end
	try("screen", function()
		if s.filmGui then
			s.filmGui:Destroy()
		end
		if s.ctrlGui then
			s.ctrlGui:Destroy()
		end
	end)
	try("folder", function()
		if s.folder then
			s.folder:Destroy()
		end
	end)
	-- SKYDIVE 4 2026-11-27: the sky stage (the deck, the clouds, the white, the rings) is read again now: gone unless a dive
	-- took over (it also goes by itself the moment neither SkyIntro nor Skydive is set or the camera is under the band)
	try("sky", function()
		local sky = lazy("Controllers", "SkydiveSkyController")
		if sky and sky.sync then
			sky.sync()
		end
	end)
	s.why = why
end

-- nobody is left standing: when the film could not play, the dive is asked for at the first moment the server takes it
local function failSafeDive(s: any)
	local t0 = s.t0
	if type(t0) ~= "number" then
		return
	end
	local I = K.Intro
	-- (RING RUN 2026-11-27: the cut's length by SkydiveIntro.cutLength: "event" too, before S's row lands)
	local len = (I.Cuts :: any)[s.cut] or (s.mods and s.mods.Intro and s.mods.Intro.cutLength(s.cut)) or (if s.cut == "event" then 28.6 else 0) -- (V5 2026-11-28: 25.8; V5 ROUND 3 2026-11-28: 28.6, G is 6.0 s)
	local wantAt = if s.skip then t0 + I.SkipAfter + 0.1 else t0 + len - I.Early + 0.1
	if s.skip then
		pcall(Net.send, "Skydive", "skip")
	end
	task.delay(math.max(0, wantAt - workspace:GetServerTimeNow()), function()
		if S == nil and player:GetAttribute("SkyIntro") ~= nil and player:GetAttribute("Skydive") == nil then
			pcall(Net.send, "Skydive", "dive")
		end
	end)
end

---------------------------------------------------------------------------------------------------------------------
-- A frame
---------------------------------------------------------------------------------------------------------------------

-- RING RUN 2026-11-27: an event intro's hold (and its button) never begins before the server takes the dive: the server's
-- clock is its own cut's (t0 + cut - Early) whatever this screen plays after the streaming wait (the cut, the run cut, the
-- hold alone); s.lateHold = what is missing
local function eventHold(s: any)
	if not s.event or type(s.t0) ~= "number" or not s.plan then
		return
	end
	local due = s.t0 + (s.mods.Intro.cutLength(s.cut) or 0) - K.Intro.Early + 0.15
	local holdServer = workspace:GetServerTimeNow() + (s.plan.length - (s.startAt or 0))
	s.lateHold = math.max(s.lateHold or 0, due - holdServer)
end

-- RING RUN 2026-11-27: the convoy at film time t (the event cut only). V5 2026-11-28: the call card is gone; the convoy's
-- BOOST burns with the lead's (up the rock, not while braking down the avenue)
local function poseEvent(s: any, t: number, dt: number, speed: number, boost: boolean)
	local M = s.mods
	local Intro, Visuals = M.Intro, M.Visuals
	local plan = s.plan
	if s.convoy then
		for k, c in s.convoy do
			local cf = if plan.eshot then Intro.convoy(plan, t, k) else nil
			if cf then
				if c.at ~= cf then
					c.at = cf
					Visuals.place(c.car, cf)
					pcall(Visuals.animate, c.car, dt, { speed = speed, steer = 0, time = t + k * 0.37, height = 0, thrust = 1, wingDeploy = true, brake = not boost })
				end
				c.shown = true
			elseif c.shown ~= false then
				c.shown = false
				c.at = nil
				Visuals.place(c.car, HIDDEN)
			end
			if c.boost then
				c.boost:set(cf ~= nil and boost)
			end
		end
	end
end

local function setJets(s: any, on: boolean)
	if (s.jetsOn == true) == on or not s.car then
		return
	end
	s.jetsOn = on
	if s.exhaust and s.exhaust.display then
		s.exhaust.display(if on then s.car else nil, if s.look then s.look.BoostColor else nil)
	else
		pcall(s.mods.Visuals.setFlight, s.car, on, false)
	end
end

local function poseCastle(s: any, t: number)
	local c = s.castle
	if not c or not c.part.Parent then
		return
	end
	local k, w = s.mods.Intro.squash(s.plan, t)
	if k == 1 and w == 1 then
		if c.on then
			c.on = false
			c.part.Size = c.size
			c.part.CFrame = c.cf
		end
		return
	end
	c.on = true
	local sz = c.size
	local scaled = { sz.X * w, sz.Y * w, sz.Z * w }
	local base = ({ sz.X, sz.Y, sz.Z })[c.up]
	scaled[c.up] = base * k
	c.part.Size = V3(scaled[1], scaled[2], scaled[3])
	-- the bottom stays: the centre down by what the height lost, along the world's up
	c.part.CFrame = c.cf - V3(0, (1 - k) * base / 2, 0)
end

local function showStand(s: any, on: boolean)
	if s.stand and s.standShown ~= on then
		s.standShown = on
		if not on then
			s.stand:place(HIDDEN)
			if s.standVest then
				local root = s.stand.root :: BasePart
				holdVest(s.standVest, root, root.CFrame, root.CFrame)
			end
		end
	end
end

local function pose(s: any, t: number, dt: number)
	local M = s.mods
	local Intro, Visuals = M.Intro, M.Visuals
	local plan = s.plan
	local shot, index = Intro.shotAt(plan, t)
	if t >= plan.length then
		index = 0
	end
	-- V5 2026-11-28: the set's shots (A1 .. A4 and G) and who is shown, from the plan
	local inSet = t < plan.length and (string.sub(shot.id, 1, 1) == "A" or shot.id == "G")
	local standOn = Intro.standOn(plan, t)
	-- the car
	local st = Intro.car(plan, t)
	if s.car then
		-- (V5 2026-11-28: in G the door eases open and shut and the engine starts while it stands: animated every frame)
		local doorsMove = shot.id == "G" and t < plan.length
		if st.shown and (s.carAt ~= st.cf or doorsMove) then
			s.carAt = st.cf
			Visuals.place(s.car, st.cf)
			pcall(Visuals.animate, s.car, dt, {
				speed = st.speed, steer = 0, time = t, height = if st.fly then 6 else 0, thrust = if inSet then (st.thrust or 0) else 1,
				wingDeploy = true, brake = false, doors = st.doors, doorStyle = if s.look then s.look.DoorStyle else nil,
			})
		end
		setJets(s, st.fly and not inSet)
		if s.boost then
			s.boost:set(st.boost and not inSet)
		end
	end
	-- the standing copy (the lifejacket; V5 2026-11-28: and GET IN until the swap)
	if s.stand and plan.ctx.set then
		showStand(s, standOn)
		if standOn then
			local clip, ct = Intro.standClip(plan, t)
			s.stand:play(clip, ct)
			s.stand:blink(t)
			s.stand:place(Intro.standRoot(plan, t))
			if s.standVest and s.fk then
				local fk = s.fk
				local kU = s.standVest.kU
				local function frames(at: number): any
					local hand = fk("RightHand", at)
					local att = s.stand.model:FindFirstChild("RightGripAttachment", true)
					return { hand = hand, grip = hand * (if att and att:IsA("Attachment") then att.CFrame else CF(0, -0.15, 0)), ut = fk("UpperTorso", at) }
				end
				local attach, world = Intro.vest(plan, t, frames, kU)
				local part: BasePart?, partCF: CFrame?
				if attach == "car" then
					part = s.car and s.car.PrimaryPart
					partCF = part and part.CFrame
				elseif attach == "hand" then
					part = s.stand.model:FindFirstChild("RightHand") :: BasePart?
					partCF = fk("RightHand", t)
				else
					part = s.stand.model:FindFirstChild("UpperTorso") :: BasePart?
					partCF = fk("UpperTorso", t)
				end
				if part and partCF then
					holdVest(s.standVest, part, partCF, world)
				end
			end
		end
	end
	-- the driver (V5 2026-11-28: from the swap in G; in E2 / E4 without the vest)
	if s.seated then
		local seated = st.shown and Intro.driverOn(plan, t)
		if s.seatVest then
			local vestOn = seated and Intro.driverVest(plan, t)
			if s.seatVestOn ~= vestOn then
				s.seatVestOn = vestOn
				for _, p in s.seatVest.parts do
					p.part.LocalTransparencyModifier = if vestOn then 0 else 1
				end
			end
		end
		if seated then
			local clip = plan.seat
			s.seated:play(clip, Intro.Clips.seatTime(clip, t))
			local room = s.seated.room or 0
			if s.seated.offset.Y > room then
				s.seated.offset = CF(s.seated.offset.X, room, s.seated.offset.Z)
			end
			s.seated:blink(t)
			s.seated:place(st.cf * s.seated.seat)
			s.seatedShown = true
		elseif s.seatedShown ~= false then
			s.seatedShown = false
			s.seated:place(HIDDEN)
		end
	end
	poseCastle(s, t)
	if s.convoy then
		poseEvent(s, t, dt, st.speed, st.boost == true) -- RING RUN 2026-11-27
	end
	-- the lens
	local cam = workspace.CurrentCamera
	local cf, fov, focus = Intro.camera(plan, t)
	local k = s.fovK or 1
	cam.CameraType = Enum.CameraType.Scriptable
	cam.CFrame = cf
	cam.Focus = CF(focus)
	cam.FieldOfView = 2 * math.deg(math.atan(math.tan(math.rad(fov) / 2) * k))
	-- sound
	if s.audio then
		local ashot = if index > 0 then plan.audioShots[index] else plan.audioHold
		s.audio:update(t, ashot, dt)
	end
end
local function step(s: any, clock: number, dt: number)
	if s.phase == "black" then
		local since = clock - s.got
		local k = math.clamp(since / T.Black, 0, 1)
		s.curtain(if k >= 1 then 1 else 0, k)
		if k >= 1 then
			s.jaws(0)
			if s.ready and s.plan and since >= T.MinBlack then
				enter(s)
				s.phase = "film"
				s.filmFrom = clock - (s.startAt or 0)
				eventHold(s)
			elseif since > (s.buildMax or T.BuildMax) then
				if s.plan then
					enter(s)
					s.phase = "film"
					s.filmFrom = clock - (s.startAt or 0)
					eventHold(s)
				else
					warnOnce(s, "the film could not be built in time")
					finish("build")
					failSafeDive(s)
				end
			end
		end
		return
	end
	local plan = s.plan
	local t = clock - s.filmFrom
	-- (a film shorter than the server's cut: the hold waits for the server's moment, s.lateHold s)
	pose(s, t, dt)
	s.jaws(math.min(t / T.JawsOpen, 1))
	s.curtain(1, 0)
	if s.hide then
		s.hide:step(250)
	end
	if s.UI and s.UI.modal ~= true then
		s.UI.modal = true
	end
	drawGlyphs(s)
	local inHold = t >= plan.length + (s.lateHold or 0)
	-- the corner SKIP while the film plays (only when the server allowed it)
	local skipOn = s.skip and not inHold and t >= T.SkipFrom
	if s.skipBtn and s.skipBtn.Visible ~= skipOn then
		s.skipBtn.Visible = skipOn
	end
	syncHit(s.skipHit, s.skipBtn, skipOn) -- V5 2026-11-28 ROUND 2: its touch hit area (touch devices only)
	if skipOn ~= (s.skipBound == true) then
		s.skipBound = skipOn
		if skipOn then
			ContextActionService:BindActionAtPriority(SKIP_ACTION, function(_, state)
				if state == Enum.UserInputState.Begin and S == s then
					s.onSkip()
				end
				return Enum.ContextActionResult.Sink
			end, false, Enum.ContextActionPriority.High.Value + 45, Enum.KeyCode.Space, Enum.KeyCode.ButtonB)
		else
			ContextActionService:UnbindAction(SKIP_ACTION)
		end
	end
	if not inHold then
		UserInputService.MouseIconEnabled = false
		return
	end
	-- THE HOLD
	if not s.holdAt then
		s.holdAt = clock
		pcall(Net.send, "Skydive", "ready")
		ContextActionService:BindActionAtPriority(DIVE_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin and S == s then
				s.onDive()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 45, Enum.KeyCode.Space, Enum.KeyCode.ButtonA, Enum.KeyCode.Return)
	end
	local h = clock - s.holdAt
	-- the pointer free to press the button (written after every camera, each frame: never a saved behaviour written back)
	UserInputService.MouseIconEnabled = true
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	if s.dive then
		s.dive.Visible = true
		syncHit(s.diveHit, s.diveFace, true) -- V5 2026-11-28 ROUND 2: its touch hit area (touch devices only)
		local pop = math.clamp(h / 0.28, 0, 1)
		local back = 1 + 2.2 * (pop - 1) ^ 3 + 1.2 * (pop - 1) ^ 2 -- (an overshoot in: Back easing)
		local pulse = if s.diveAt then 0.96 else 1 + 0.035 * math.sin(h * 2 * math.pi / 1.2)
		s.diveScale.Scale = math.max(0.01, back) * pulse * (s.unitScale or 1) -- (V5 2026-11-28: x the HUD's UI scale)
		local dim = s.diveAt ~= nil
		local want = if dim then 0.35 else 0
		local face = s.diveFace or s.dive -- (SKYDIVE 4: the button's face; s.dive is its holder)
		if face.BackgroundTransparency ~= want then
			face.BackgroundTransparency = want
			s.diveWords.TextTransparency = want
		end
	end
	-- the press again while no "start" came; the server starts it by itself HoldMax after the hold; past that, give up
	if s.diveAt and clock - s.diveAt > T.Resend and (s.diveSends or 0) < T.Resends then
		s.diveAt = clock
		s.diveSends = (s.diveSends or 0) + 1
		pcall(Net.send, "Skydive", "dive")
	end
	if h > K.Intro.HoldMax + T.HoldSpare then
		warnOnce(s, "no dive came from the server: the film gives up")
		finish("hold")
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The server's words
---------------------------------------------------------------------------------------------------------------------
local function modules(): any
	local ok, M = pcall(function()
		local AA = Shared:WaitForChild("AdminAbuse")
		return {
			Intro = require(Shared:WaitForChild("SkydiveIntro")),
			GameConfig = require(Shared:WaitForChild("Config")),
			Visuals = require(Shared:WaitForChild("Visuals")),
			BodyKits = require(Shared:WaitForChild("BodyKits")),
			DriverPose = require(Shared:WaitForChild("DriverPose")),
			WorldQuiet = require(Shared:WaitForChild("WorldQuiet")),
			LocalHide = require(Shared:WaitForChild("LocalHide")),
			Rig = require(AA:WaitForChild("CineRig")),
			Cast = require(AA:WaitForChild("CineCast")),
			Fx = require(AA:WaitForChild("CineFx")),
			Audio = require(AA:WaitForChild("CineAudio")),
			AAConfig = require(AA:WaitForChild("Config")),
			UIKit = lazy("UI", "UIKit"),
		}
	end)
	return if ok then M else nil, if ok then nil else M
end

local function begin(data: any)
	local I = K.Intro
	local cut = data.cut
	-- (RING RUN 2026-11-27: "event" is known before S's Cuts.event lands: SkydiveIntro.cutLength's default)
	if type(cut) ~= "string" or not ((I.Cuts :: any)[cut] or cut == "event") then
		warn("[SkydiveIntro] an intro with no known cut:", cut)
		return
	end
	if type(data.t0) == "number" and data.t0 == lastT0 then
		return -- (the same intro twice: a second listener calling onNet too)
	end
	lastT0 = if type(data.t0) == "number" then data.t0 else nil
	if S then
		finish("again")
	end
	local M, err = modules()
	local s: any = {
		cut = cut, pad = data.pad, skip = data.skip == true, t0 = data.t0,
		apex = if typeof(data.apex) == "Vector3" then data.apex else K.Launch.Apex,
		got = os.clock(), conns = {}, warned = {}, phase = "black", errors = 0, mods = M,
	}
	-- RING RUN 2026-11-27: Admin Abuse's RING RUN (data.event; its cut "event" or START's "run"): the streaming wait, the call's
	-- admin (data.by, else the state's SkyBy), a longer black before the film plays with what it has
	s.startCF = if typeof(data.start) == "CFrame" then data.start else nil -- (DIVE AGAIN: where its jets cut lifts off)
	s.event = data.event == true or cut == "event"
	if s.event then
		local by = tonumber(data.by)
		if not by then
			local st = ReplicatedStorage:FindFirstChild("AdminAbuseState")
			by = st and tonumber(st:GetAttribute("SkyBy")) or nil
		end
		s.by = by
		s.buildMax = eventLoad() + 2 + T.PreloadMax
	end
	if not M then
		warn("[SkydiveIntro] the film's modules did not load:", err)
		failSafeDive(s)
		return
	end
	if player:GetAttribute("AdminCine") ~= nil then
		-- (an Admin Abuse film owns the screen: no second film over it; the dive is asked for when the server takes it)
		warn("[SkydiveIntro] an Admin Abuse film is on: the intro is not played")
		failSafeDive(s)
		return
	end
	S = s
	-- what stood where at this moment (the server takes the car Intro.Fade s after t0)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	s.rootCF = if root and root:IsA("BasePart") then root.CFrame else nil
	local cars = workspace:FindFirstChild("Cars")
	local mine = cars and cars:FindFirstChild("Roadster_" .. player.UserId)
	local ch = mine and mine:IsA("Model") and mine.PrimaryPart
	s.carCF = if ch then ch.CFrame else nil
	-- the presses
	s.onSkip = function()
		if not s.skip or s.holdAt or not s.filmFrom or not s.plan then
			return
		end
		-- straight to the hold: a hard cut to the car hanging at the top
		s.filmFrom = os.clock() - s.plan.length - (s.lateHold or 0)
		pcall(Net.send, "Skydive", "skip")
	end
	s.onDive = function()
		if not s.holdAt or os.clock() - s.holdAt < T.PressFrom or s.diveAt then
			return
		end
		s.diveAt = os.clock()
		pcall(Net.send, "Skydive", "dive")
	end
	local okS, errS = pcall(buildScreen, s)
	if not okS then
		warn("[SkydiveIntro] screen:", errS)
	end
	-- the frame, and the game's field of view for whoever reads it before our lens is written (SkydiveCamController keeps
	-- the on-foot FOV it sees while it is not in charge)
	RunService:BindToRenderStep(BIND_FOV, Enum.RenderPriority.First.Value, function()
		if S == s and s.entered then
			workspace.CurrentCamera.FieldOfView = GAME_FOV
		end
	end)
	RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 25, function(dt: number)
		if S ~= s then
			return
		end
		local ok, e = pcall(step, s, os.clock(), math.min(dt, 0.1))
		if not ok then
			s.errors += 1
			warnOnce(s, "frame: " .. tostring(e))
			if s.errors > T.Errors and S == s then
				finish("error")
				failSafeDive(s)
			end
		end
	end)
	-- every way out
	table.insert(s.conns, player.CharacterRemoving:Connect(function()
		if S == s then
			finish("character")
		end
	end))
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		table.insert(s.conns, hum.Died:Connect(function()
			if S == s then
				finish("died")
			end
		end))
	end
	table.insert(s.conns, player:GetAttributeChangedSignal("SkyIntro"):Connect(function()
		if player:GetAttribute("SkyIntro") == nil then
			-- cleared: the dive's start ("start" follows) or called off ("introEnd" should follow); a moment's grace
			task.delay(0.6, function()
				if S == s and player:GetAttribute("Skydive") == nil then
					finish("cleared")
				end
			end)
		end
	end))
	task.spawn(function()
		local ok, e = pcall(build, s)
		if not ok then
			warnOnce(s, "build: " .. tostring(e))
		end
		s.ready = true
	end)
end

function SkydiveIntroController.onNet(kind: string, data: any)
	if kind == "intro" then
		if type(data) == "table" then
			begin(data)
		end
	elseif kind == "start" then
		if S then
			finish("start", true)
		end
	elseif kind == "introEnd" then
		if S then
			finish("introEnd")
		end
	end
end

function SkydiveIntroController.active(): boolean
	return S ~= nil and S.entered == true
end

function SkydiveIntroController.debugState(): any
	local s = S
	if not s then
		return { active = false }
	end
	return { active = true, cut = s.cut, phase = s.phase, entered = s.entered == true, hold = s.holdAt ~= nil, length = s.plan and s.plan.length,
		-- RING RUN 2026-11-27: what an event intro played (its cut after the streaming wait), the wait's answer, the convoy
		played = s.plan and s.plan.cut, event = s.event == true, spots = s.spots, startAt = s.startAt, lateHold = s.lateHold,
		convoy = if s.convoy then #s.convoy else 0,
		-- V5 2026-11-28: the gear-on set and shot G (the call card is gone)
		set = s.plan ~= nil and s.plan.ctx.set ~= nil, swap = s.plan and s.plan.swap, stand = s.stand ~= nil }
end

function SkydiveIntroController:Init() end

function SkydiveIntroController:Start()
	Net.listen("Skydive", function(kind: string, data: any)
		local ok, err = pcall(SkydiveIntroController.onNet, kind, data)
		if not ok then
			warn("[SkydiveIntro]", kind, err)
			if S and kind ~= "intro" then
				finish("handler")
			end
		end
	end)
end

return SkydiveIntroController
