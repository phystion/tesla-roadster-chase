--!strict
-- RaceKit (ui agent, races local copy 2026-11-06): the shared pieces of the race screens (RacesPanel, RaceHud, RaceAlerts,
-- RaceMoments), on top of UIKit / MenuKit so they look like the rest of the game ("Midnight Chrome": smoked glass, chrome
-- hairlines, the pearl PLAY button with its red tail-light strip, police red / blue accents).
-- Redesign 2026-11-06 (user: "for races -> dont use icons -> use actual low opacity screenshots as backdrop for each map.
-- Overall for the ui in game and hud for racing make it look cleaner and more presentible"): no icons in the race screens;
-- typography, layout, colour and each track's screenshot (RaceKit.trackShot) instead. Kept: player headshots, the cash icon in
-- money amounts (ShopIcons.money), X marks drawn from two rounded bars.
--   RaceKit.layer(name, order, full?) -> root Frame in its own ScreenGui, sized and scaled like UIController's root
--       (full = edge to edge: ScreenInsets None + IgnoreGuiInset, for flashes and screen-edge chevrons; no UIScale there)
--   RaceKit.stroke(o, color, thick?, transparency?)   Border stroke with BorderStrokePosition Center (no seam under it)
--   RaceKit.title / caps / text                       heavy italic names and numbers / small uppercase labels / plain text
--   RaceKit.glass(parent, props, radius?, color?)     a smoked-glass face: gentle top-to-bottom gradient, darker stroke, a hairline
--                                                     highlight along the top edge
--   RaceKit.card(parent, props, color?) -> holder, face   a card with depth: soft shadow, darker lip, gentle gradient
--   RaceKit.lightBar(parent, w, h, props)              the police light bar: a red / blue hairline under titles
--   RaceKit.pill(parent, text, color, size, props)     a small tag (NEXT, HOST, FRIEND, INVITED, OFF ...): text on a darker
--                                                     wash of its own colour; RaceKit.kindTag = SKY / GROUND
--   RaceKit.trackShot(parent, track, props) -> holder, image?   the track's screenshot as a low-opacity backdrop (RaceUIConfig
--                                                     .TrackShots atlas, cropped to the frame, never stretched), a dark scrim
--                                                     under the text; no atlas yet = a dark SKY / GROUND gradient
--   RaceKit.trackCollage(parent, tracks, props)        several tracks' screenshots side by side as one backdrop (LEADERBOARDS)
--   RaceKit.setShot(holder, transparency)              the backdrop's opacity (hover / picked; a collage: every slice)
--   RaceKit.detailLine(parent, track, size, color, props, withKind?)   "3 LAPS . 1.2 MI . SKY" (dots are small frames)
--   RaceKit.chromeButton(parent, o)                    MenuKit's buttons: pearl primary (red strip), smoked secondary,
--                                                     danger (smoked, red word); disabled, gamepad focus, PanelHost register
--   RaceKit.roundButton(...)                           a flat round button with an X drawn from bars (decline)
--   RaceKit.cross(parent, size, color, pos?)            an X from two rounded bars
--   RaceKit.avatar(parent, userId, size, ringColor?)  round headshot (rbxthumb, no yield)
--   RaceKit.bigText(...)                               big moment text (RACE IN numbers, GO, 1ST)
--   RaceKit.play(kind)                                 a RaceUIConfig.Sounds cue through the SFX volume
--   RaceKit.ui() / rc() / hud() / phone() / scale()    UIController (or RaceKit.debugUI in the preview tool) and friends
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local MenuKit = require(script.Parent:WaitForChild("MenuKit"))
local RaceUIConfig = require(UIKit.Shared:WaitForChild("Race"):WaitForChild("RaceUIConfig"))

local C = UIKit.C
local RC = RaceUIConfig.Color
local frame, new, corner = UIKit.frame, UIKit.new, UIKit.corner

local RaceKit = {}
RaceKit.debugUI = nil :: any -- the preview tool's fake UIController
RaceKit.debugGui = nil :: Instance? -- the preview tool's parent for the ScreenGuis (CoreGui)
RaceKit.debugAtlas = nil :: any -- the preview tool: a Content (Content.fromObject(EditableImage)) standing in for the atlas

-- Type: names, numbers and moments in the menu's heavy italic (MenuKit.Font: GothamSSm Heavy Italic, the PLAY button's type),
-- small caps labels in Gotham Bold, times in GothamSSm Bold upright (in fixed boxes: its digits are not all one width).
RaceKit.F = {
	title = MenuKit.Font,
	caps = Font.fromEnum(Enum.Font.GothamBold),
	body = Font.fromEnum(Enum.Font.BuilderSansBold),
	time = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal),
}
RaceKit.BIG_FONT = MenuKit.Font

local player = Players.LocalPlayer
local uiMod: any = nil

function RaceKit.ui(): any
	if RaceKit.debugUI then
		return RaceKit.debugUI
	end
	if uiMod == nil then
		local ok, m = pcall(function()
			return require(script.Parent:WaitForChild("UIController") :: any)
		end)
		uiMod = if ok then m else false
	end
	return uiMod or nil
end

-- Controllers/RaceController (or RaceKit.debugRC in the preview tool).
RaceKit.debugRC = nil :: any
local rcMod: any = nil
function RaceKit.rc(): any
	if RaceKit.debugRC then
		return RaceKit.debugRC
	end
	if rcMod == nil then
		local ok, m = pcall(function()
			return require(script.Parent.Parent:WaitForChild("Controllers"):WaitForChild("RaceController") :: any)
		end)
		rcMod = if ok then m else false
	end
	return rcMod or nil
end

-- The live HUD (UIController.hud) or nil.
function RaceKit.hud(): any
	local ui = RaceKit.ui()
	local h = ui and ui.hud
	return if h and h.root and h.root.Parent then h else nil
end

function RaceKit.phone(): boolean
	local ui = RaceKit.ui()
	return ui ~= nil and ui.phone == true
end

function RaceKit.scale(): number
	local ui = RaceKit.ui()
	local s = ui and tonumber(ui.scale) or 1
	return if s and s > 0 then s else 1
end

-- A touch target in UI units: never under UIController's 44 px floor (ui:_t).
function RaceKit.t(h: number): number
	local ui = RaceKit.ui()
	return if ui and ui._t then ui:_t(h) else h
end

---------------------------------------------------------------------------------------------
-- Layers
---------------------------------------------------------------------------------------------
local layers: { [string]: { gui: ScreenGui, root: Frame, scale: UIScale?, full: boolean } } = {}
local fitConn: RBXScriptConnection? = nil

local function fitAll()
	local s = RaceKit.scale()
	for _, l in layers do
		if l.scale and l.gui.Parent then
			local abs = l.gui.AbsoluteSize
			if abs.X > 10 then
				if l.scale.Scale ~= s then
					l.scale.Scale = s
				end
				local size = UDim2.fromOffset(abs.X / s, abs.Y / s)
				if l.root.Size ~= size then
					l.root.Size = size
				end
			end
		end
	end
end

function RaceKit.layer(name: string, order: number, full: boolean?): Frame
	local l = layers[name]
	if l and l.gui.Parent then
		return l.root
	end
	local parent: Instance = RaceKit.debugGui or player:WaitForChild("PlayerGui")
	local gui = new("ScreenGui", { Name = name, ResetOnSpawn = false, DisplayOrder = order, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui.IgnoreGuiInset = full == true
	gui.ScreenInsets = if full then Enum.ScreenInsets.None else Enum.ScreenInsets.CoreUISafeInsets
	local root = frame(gui, { Name = "Root", Size = UDim2.fromScale(1, 1) })
	local sc: UIScale? = nil
	if not full then
		sc = new("UIScale", nil, root)
	end
	gui.Parent = parent
	layers[name] = { gui = gui, root = root, scale = sc, full = full == true }
	fitAll()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitAll)
	if not fitConn then
		-- (UIController's scale can change without our gui resizing: a phone / tablet switch in the emulator)
		local acc = 0
		fitConn = RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc >= 0.5 then
				acc = 0
				fitAll()
			end
		end)
	end
	return root
end

function RaceKit.destroyLayers()
	for k, l in layers do
		l.gui:Destroy()
		layers[k] = nil
	end
	if fitConn then
		fitConn:Disconnect()
		fitConn = nil
	end
end

-- The design size of a scaled layer (UI units).
function RaceKit.size(root: Frame): Vector2
	local s = root.Size
	return Vector2.new(s.X.Offset, s.Y.Offset)
end

-- Where a HUD element sits in a scaled race layer (UI units), or nil. Both ScreenGuis use CoreUISafeInsets and the same
-- scale, and AbsolutePosition is one space for every ScreenGui (memory: roblox-absoluteposition-inset).
function RaceKit.rectIn(root: Frame, g: GuiObject?): (Vector2?, Vector2?)
	if not g or not g.Parent then
		return nil, nil
	end
	local s = RaceKit.scale()
	return (g.AbsolutePosition - root.AbsolutePosition) / s, g.AbsoluteSize / s
end

---------------------------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------------------------
-- Plain text with the game's look (UIKit.label: textK on small phones) + an optional soft dark outline (over the world).
function RaceKit.text(parent: Instance?, str: string, size: number, color: Color3?, props: { [string]: any }?, outline: boolean?): TextLabel
	local t = UIKit.label(parent, str, size, UIKit.F.display, color or RC.text, props)
	if outline then
		t.TextStrokeColor3 = RC.ink
		t.TextStrokeTransparency = 0.45
	end
	return t
end

-- Names and numbers: the menu's heavy italic.
function RaceKit.title(parent: Instance?, str: string, size: number, color: Color3?, props: { [string]: any }?, outline: boolean?): TextLabel
	local t = RaceKit.text(parent, str, size, color, props, outline)
	t.FontFace = RaceKit.F.title
	return t
end

-- The width (UI units) a text takes at `size` (the label's own size: UIKit.textK applied as UIKit.label does), so pieces can
-- sit right after it. Measured in the Enum font of the same family (TextService:GetTextSize doesn't yield): Gotham Bold
-- for GothamSSm (the times), +4 % for the italic display face; a few units over rather than under.
local TextService = game:GetService("TextService")
function RaceKit.textWidth(str: string, size: number, font: Font?): number
	local ts = if UIKit.textK ~= 1 then math.max(6, math.floor(size * UIKit.textK + 0.5)) else size
	local enum = Enum.Font.GothamBold
	local k = 1.02
	if font == RaceKit.F.body then
		enum, k = Enum.Font.BuilderSansBold, 1.02
	elseif font == RaceKit.F.title then
		enum, k = Enum.Font.GothamBlack, 1.06
	end
	local ok, v = pcall(function()
		return TextService:GetTextSize(str, ts, enum, Vector2.new(4000, 400))
	end)
	return math.ceil((if ok then v.X else #str * ts * 0.62) * k)
end

-- Small uppercase labels ("NEXT RACE", "RACERS", "LAP").
function RaceKit.caps(parent: Instance?, str: string, size: number, color: Color3?, props: { [string]: any }?, outline: boolean?): TextLabel
	local t = RaceKit.text(parent, string.upper(str), size, color or RC.sub, props, outline)
	t.FontFace = RaceKit.F.caps
	return t
end

---------------------------------------------------------------------------------------------
-- Shapes
---------------------------------------------------------------------------------------------
function RaceKit.stroke(o: Instance, color: Color3, thick: number?, transparency: number?): UIStroke
	local st = UIKit.stroke(o, color, thick or 1.5, transparency or 0)
	pcall(function()
		(st :: any).BorderStrokePosition = Enum.BorderStrokePosition.Center
	end)
	return st
end

local function lerp(a: Color3, b: Color3, k: number): Color3
	return a:Lerp(b, k)
end

-- A gentle top-to-bottom gradient of `col` on a white face (the gradient multiplies BackgroundColor3: memory
-- roblox-uigradient-multiplies-background).
local function tone(face: GuiObject, col: Color3, lift: number?, drop: number?)
	local g: any = face:FindFirstChild("Tone")
	if not g then
		g = new("UIGradient", { Name = "Tone", Rotation = 90 }, face)
	end
	g.Color = ColorSequence.new(lerp(col, Color3.new(1, 1, 1), lift or 0.07), lerp(col, Color3.new(0, 0, 0), drop or 0.18))
end
RaceKit.tone = tone

-- A thin light line just inside the top edge (the chrome catch light of the Midnight Chrome frames).
local function catchLight(face: Instance, r: number, z: number?)
	local l = frame(face, {
		Name = "Catch", BackgroundTransparency = 0.86, BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.new(1, -r * 2, 0, 1),
		Position = UDim2.fromOffset(r, 1), ZIndex = z or 2,
	})
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1),
		}),
	}, l)
	return l
end

-- A smoked-glass face: props on the frame (Size, Position, AnchorPoint, Name, ZIndex ...). transparency = its glass.
function RaceKit.glass(parent: Instance?, props: { [string]: any }, radius: number?, color: Color3?, transparency: number?): Frame
	local col = color or RC.glass
	local r = radius or 10
	local f = frame(parent, props)
	f.BackgroundTransparency = transparency or 0.18
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(f, r)
	tone(f, col, 0.09, 0.12)
	RaceKit.stroke(f, RaceUIConfig.shade(col, 0.45), 1.5)
	catchLight(f, r, f.ZIndex)
	return f
end
RaceKit.catchLight = catchLight

-- A soft shadow under a floating card (alerts, the results card): props go on nothing, the shadow sits behind `holder`.
function RaceKit.dropShadow(holder: GuiObject, radius: number?, depth: number?): Frame
	local r = radius or 12
	local d = depth or 4
	local s = frame(holder, {
		Name = "DropShadow", BackgroundTransparency = 0.55, BackgroundColor3 = C.black, Size = UDim2.new(1, 6, 1, 6),
		Position = UDim2.fromOffset(-3, d - 1), ZIndex = math.max(1, holder.ZIndex - 1),
	})
	corner(s, r + 3)
	return s
end

-- A card standing off its panel: shadow (soft, below), lip (darker, a few units down), face (gradient). props go on the holder
-- (Size, Position, AnchorPoint, LayoutOrder, Name). Returns holder, face.
function RaceKit.card(parent: Instance, props: { [string]: any }, color: Color3?, radius: number?): (Frame, Frame)
	local col = color or RC.card
	local r = radius or 10
	local holder = frame(parent, props)
	local lipD = math.max(2, math.floor(r * 0.3))
	local shadow = frame(holder, {
		Name = "Shadow", BackgroundTransparency = 0.62, BackgroundColor3 = C.black,
		Size = UDim2.new(1, 4, 1, 4), Position = UDim2.fromOffset(-2, lipD + 2), ZIndex = 1,
	})
	corner(shadow, r + 2)
	local lip = frame(holder, {
		Name = "Lip", BackgroundTransparency = 0, BackgroundColor3 = RaceUIConfig.shade(col, 0.5),
		Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, lipD), ZIndex = 1,
	})
	corner(lip, r)
	local face = frame(holder, {
		Name = "Face", BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), ZIndex = 2,
	})
	corner(face, r)
	tone(face, col)
	RaceKit.stroke(face, RaceUIConfig.shade(col, 0.55), 1.5)
	catchLight(face, r, 2)
	return holder, face
end

-- Recolour a card made by RaceKit.card (hover / my row).
function RaceKit.tintCard(face: Frame, col: Color3, strokeColor: Color3?, thick: number?)
	tone(face, col)
	local st = face:FindFirstChild("Stroke") :: UIStroke?
	if st then
		st.Color = strokeColor or RaceUIConfig.shade(col, 0.55)
		st.Thickness = thick or 1.5
	end
	local lip = face.Parent and face.Parent:FindFirstChild("Lip") :: Frame?
	if lip then
		lip.BackgroundColor3 = RaceUIConfig.shade(col, 0.5)
	end
end

-- The police light bar: a short red | blue hairline (the logo's light bar), faded at both ends.
function RaceKit.lightBar(parent: Instance?, w: number, h: number?, props: { [string]: any }?): Frame
	local b = frame(parent, { Name = "LightBar", BackgroundTransparency = 0, BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromOffset(w, h or 2) })
	corner(b, "full")
	new("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, RC.police), ColorSequenceKeypoint.new(0.46, RC.police),
			ColorSequenceKeypoint.new(0.54, RC.blue), ColorSequenceKeypoint.new(1, RC.blue),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.15, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 0.6),
		}),
	}, b)
	if props then
		for k, v in props do
			(b :: any)[k] = v
		end
	end
	return b
end

-- A small tag: the word in its colour on a darker wash of the same colour, the stroke darker still. AutomaticSize X.
function RaceKit.pill(parent: Instance?, str: string, color: Color3, size: number, props: { [string]: any }?): Frame
	local h = math.floor(size * 1.75 + 0.5)
	local p = frame(parent, {
		Name = "Pill", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, h), BackgroundTransparency = 0.12,
		BackgroundColor3 = RaceUIConfig.shade(color, 0.22),
	})
	corner(p, "full")
	RaceKit.stroke(p, RaceUIConfig.shade(color, 0.12), 1)
	UIKit.pad(p, math.floor(size * 0.75 + 0.5), math.floor(size * 0.75 + 0.5), 0, 0)
	local t = RaceKit.caps(p, str, size, color, {
		Name = "Word", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), TextXAlignment = Enum.TextXAlignment.Center,
	})
	t.ZIndex = p.ZIndex
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	RaceKit.z(p, p.ZIndex)
	return p
end

-- SKY / GROUND as a tag in its colour.
function RaceKit.kindTag(parent: Instance?, kind: string?, size: number, props: { [string]: any }?): Frame
	local p = RaceKit.pill(parent, RaceUIConfig.kindWord(kind), RaceUIConfig.kindColor(kind), size, props)
	p.Name = "Kind"
	return p
end

local function z(h: Instance, zi: number)
	for _, d in h:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = zi
		end
	end
	if h:IsA("GuiObject") then
		h.ZIndex = zi
	end
end
RaceKit.z = z

---------------------------------------------------------------------------------------------
-- Track screenshots
---------------------------------------------------------------------------------------------
-- The crop of a 16:9 atlas cell that fills a frame of aspect `aspect` (w / h) without stretching: the full width and a band
-- of its height when the frame is wider than 16:9, the full height and a band of its width when it is narrower.
-- focusY (0..1) = where the band sits when the height is cut (0.5 = the middle).
local function cropRect(off: Vector2, size: Vector2, aspect: number, focusY: number): (Vector2, Vector2)
	local cellA = size.X / size.Y
	if aspect >= cellA then
		local h = size.X / aspect
		return Vector2.new(off.X, off.Y + (size.Y - h) * focusY), Vector2.new(size.X, h)
	end
	local w = size.Y * aspect
	return Vector2.new(off.X + (size.X - w) * 0.5, off.Y), Vector2.new(w, size.Y)
end

local SCRIMS: { [string]: { rot: number, seq: NumberSequence, t: number } } = {
	-- dark under the text: the bottom (cards), the left (banners), all over a little (dimmed)
	bottom = { rot = 90, t = 0, seq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.38, 0.82), NumberSequenceKeypoint.new(1, 0.08) }) },
	left = { rot = 0, t = 0, seq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.55, 0.62), NumberSequenceKeypoint.new(1, 0.9) }) },
	full = { rot = 90, t = 0, seq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.25) }) },
}

-- A track's screenshot as a backdrop. track = the display track (RaceController.track: { id, kind, order }) or a track id.
-- props: Name, Size, Position, AnchorPoint, ZIndex, LayoutOrder; radius (corner, default 10; 0 = square); transparency (the
-- image's, default TrackShots.transparency); scrim ("bottom" default, "left", "full", "none"); focusY (crop, default 0.5);
-- stroke (Color3 or false; default a darker shade of the base). Returns the holder Frame and the ImageLabel (nil without an
-- atlas). Text goes on the holder above the scrim (ZIndex + 2 or more).
function RaceKit.trackShot(parent: Instance?, track: any, props: { [string]: any }?): (Frame, ImageLabel?)
	local o = props or {}
	local T = RaceUIConfig.TrackShots
	local kind = if type(track) == "table" then track.kind else RaceUIConfig.kindOf(track)
	local order = if type(track) == "table" then track.order else nil
	local off, size = RaceUIConfig.shotCell(order)
	local r = if type(o.radius) == "number" then o.radius else 10
	local zi = tonumber(o.ZIndex) or 2
	local holder = frame(parent, {
		Name = o.Name or "Shot", Size = o.Size or UDim2.fromScale(1, 1), Position = o.Position or UDim2.new(),
		AnchorPoint = o.AnchorPoint or Vector2.zero, BackgroundTransparency = 0, BackgroundColor3 = RC.shotBase, ZIndex = zi,
	})
	if o.LayoutOrder then
		holder.LayoutOrder = o.LayoutOrder
	end
	if r > 0 then
		corner(holder, r)
	end
	local img: ImageLabel? = nil
	local preview = RaceKit.debugAtlas -- (the preview tool: the not-yet-uploaded atlas as an EditableImage, edit mode only)
	if (T.atlas ~= "" or preview ~= nil) and off and size then
		local il = new("ImageLabel", {
			Name = "Image", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch,
			ImageTransparency = if type(o.transparency) == "number" then o.transparency else T.transparency, ZIndex = zi,
			ImageRectOffset = off, ImageRectSize = size,
		}, holder)
		if preview ~= nil then
			(il :: any).ImageContent = preview
		else
			il.Image = T.atlas
		end
		if r > 0 then
			corner(il, r)
		end
		local focusY = if type(o.focusY) == "number" then math.clamp(o.focusY, 0, 1) else 0.5
		local function fit()
			local abs = holder.AbsoluteSize
			local w, h = abs.X, abs.Y
			if w < 2 or h < 2 then
				local s = holder.Size
				w, h = s.X.Offset, s.Y.Offset
			end
			if w >= 2 and h >= 2 and off and size then
				local ro, rs = cropRect(off, size, w / h, focusY)
				il.ImageRectOffset, il.ImageRectSize = ro, rs
			end
		end
		fit()
		holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		img = il
	else
		-- no screenshot yet: a dark gradient, the kind's tint in the top-right corner fading to near black
		holder.BackgroundColor3 = Color3.new(1, 1, 1)
		local tint = if kind == "Sky" then RC.skyTint else RC.groundTint
		new("UIGradient", {
			Name = "Fallback", Rotation = 135,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, tint), ColorSequenceKeypoint.new(0.55, lerp(tint, RC.shotLow, 0.7)), ColorSequenceKeypoint.new(1, RC.shotLow),
			}),
		}, holder)
		-- (hover / picked lift it a little: RaceKit.setShot)
		local lift = frame(holder, { Name = "Lift", BackgroundTransparency = 1, BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromScale(1, 1), ZIndex = zi })
		if r > 0 then
			corner(lift, r)
		end
	end
	local scrim = o.scrim or "bottom"
	local sd = SCRIMS[scrim]
	if sd then
		local s = frame(holder, { Name = "Scrim", BackgroundTransparency = sd.t, BackgroundColor3 = C.black, Size = UDim2.fromScale(1, 1), ZIndex = zi + 1 })
		if r > 0 then
			corner(s, r)
		end
		new("UIGradient", { Rotation = sd.rot, Transparency = sd.seq }, s)
	end
	if o.stroke ~= false then
		RaceKit.stroke(holder, if typeof(o.stroke) == "Color3" then o.stroke else Color3.fromRGB(6, 7, 9), 1.5)
	end
	holder:SetAttribute("Shot", if img then "image" else "fallback")
	if not img then
		RaceKit.setShot(holder, if type(o.transparency) == "number" then o.transparency else T.transparency, true)
	end
	return holder, img
end

-- Several tracks' screenshots side by side as one backdrop (third pass: the LEADERBOARDS option = every map): upright slices
-- of the shots (each cropped to its slice, never stretched), a dark hairline between them, one scrim and one stroke over all.
-- The outer slices reach `radius` under their neighbour, so only the holder's outer corners are round. props as trackShot
-- (Name, Size, Position, AnchorPoint, ZIndex, LayoutOrder, radius, transparency, scrim, stroke). Returns the holder;
-- RaceKit.setShot works on it as on one shot.
function RaceKit.trackCollage(parent: Instance?, tracks: { any }, props: { [string]: any }?): Frame
	local o = props or {}
	local T = RaceUIConfig.TrackShots
	local r = if type(o.radius) == "number" then o.radius else 10
	local zi = tonumber(o.ZIndex) or 2
	local holder = frame(parent, {
		Name = o.Name or "Shot", Size = o.Size or UDim2.fromScale(1, 1), Position = o.Position or UDim2.new(),
		AnchorPoint = o.AnchorPoint or Vector2.zero, BackgroundTransparency = 0, BackgroundColor3 = RC.shotBase, ZIndex = zi,
	})
	if o.LayoutOrder then
		holder.LayoutOrder = o.LayoutOrder
	end
	if r > 0 then
		corner(holder, r)
	end
	holder:SetAttribute("Collage", true)
	local n = math.max(1, #tracks)
	local tr = if type(o.transparency) == "number" then o.transparency else T.transparency
	for i, t in tracks do
		local first, last = i == 1, i == n and n > 1
		local x = (i - 1) / n
		-- first: reaches r into the next slice; middle: square, drawn over its neighbours; last: reaches r back under the one
		-- before it (with two slices it sits over the first instead)
		local pos, size, z = UDim2.fromScale(x, 0), UDim2.fromScale(1 / n, 1), zi + 1
		if first then
			size, z = UDim2.new(1 / n, if n > 1 then r else 0, 1, 0), zi
		elseif last and n > 2 then
			pos, size, z = UDim2.new(x, -r, 0, 0), UDim2.new(1 / n, r, 1, 0), zi
		end
		RaceKit.trackShot(holder, t, {
			Name = "Slice" .. i, Size = size, Position = pos, radius = if first or last then r else 0, transparency = tr,
			scrim = "none", stroke = false, ZIndex = z,
		})
		if i > 1 then
			frame(holder, {
				Name = "Seam" .. i, BackgroundTransparency = 0.15, BackgroundColor3 = RC.shotBase, AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromScale(x, 0), Size = UDim2.new(0, 2, 1, 0), ZIndex = zi + 2,
			})
		end
	end
	local sd = SCRIMS[o.scrim or "bottom"]
	if sd then
		local s = frame(holder, { Name = "Scrim", BackgroundTransparency = sd.t, BackgroundColor3 = C.black, Size = UDim2.fromScale(1, 1), ZIndex = zi + 2 })
		if r > 0 then
			corner(s, r)
		end
		new("UIGradient", { Rotation = sd.rot, Transparency = sd.seq }, s)
	end
	if o.stroke ~= false then
		RaceKit.stroke(holder, if typeof(o.stroke) == "Color3" then o.stroke else Color3.fromRGB(6, 7, 9), 1.5)
	end
	return holder
end

-- The backdrop's opacity (hover / picked / dimmed). Without an atlas the fallback gradient answers the same way: brighter =
-- a faint white lift over it, dimmer = more see-through. A collage: every slice.
function RaceKit.setShot(holder: Instance, transparency: number, instant: boolean?)
	if holder:GetAttribute("Collage") then
		for _, c in holder:GetChildren() do
			if c:IsA("Frame") and c:GetAttribute("Shot") ~= nil then
				RaceKit.setShot(c, transparency, instant)
			end
		end
		return
	end
	local img = holder:FindFirstChild("Image") :: ImageLabel?
	if img then
		if img.ImageTransparency ~= transparency then
			if instant then
				img.ImageTransparency = transparency
			else
				TweenService:Create(img, TweenInfo.new(0.12), { ImageTransparency = transparency }):Play()
			end
		end
		return
	end
	local T = RaceUIConfig.TrackShots
	if holder:IsA("GuiObject") then
		local dimK = math.clamp((transparency - T.transparency) / (1 - T.transparency), 0, 1)
		holder.BackgroundTransparency = dimK * 0.7
		local lift = holder:FindFirstChild("Lift") :: Frame?
		if lift then
			lift.BackgroundTransparency = 1 - math.clamp((T.transparency - transparency) * 0.35, 0, 0.2)
		end
	end
end

-- "1.2 MI" (+ ". SKY" with withKind): words with small dots between them (frames, not glyphs). AutomaticSize X.
-- Every race is one lap (user, 2026-11-06: "Make races 1 lap", "get rid of lap"), so the laps word ("3 LAPS") only
-- leads the line on a track with more than one lap.
function RaceKit.detailLine(parent: Instance?, track: any, size: number, color: Color3?, props: { [string]: any }?, withKind: boolean?): Frame
	local col = color or RC.sub
	local line = frame(parent, { Name = "Line", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, math.ceil(size * 1.4)) })
	UIKit.list(line, "x", math.max(4, math.floor(size * 0.55)), nil, Enum.VerticalAlignment.Center)
	local words = {}
	if type(track) == "table" then
		if (tonumber(track.laps) or 1) > 1 then
			table.insert(words, { RaceUIConfig.laps(track.laps), col })
		end
		if (tonumber(track.length) or 0) > 0 then
			table.insert(words, { RaceUIConfig.miles(track.length), col })
		end
		if withKind then
			table.insert(words, { RaceUIConfig.kindWord(track.kind), RaceUIConfig.kindColor(track.kind) })
		end
	end
	local n = 0
	for i, w in words do
		if i > 1 then
			n += 1
			local d = math.max(2, math.floor(size * 0.24 + 0.5))
			local dot = frame(line, { Name = "Dot", BackgroundTransparency = 0.35, BackgroundColor3 = col, Size = UDim2.fromOffset(d, d), LayoutOrder = n })
			corner(dot, "full")
		end
		n += 1
		RaceKit.caps(line, w[1], size, w[2], { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), LayoutOrder = n })
	end
	if props then
		for k, v in props do
			(line :: any)[k] = v
		end
	end
	return line
end

---------------------------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------------------------
function RaceKit.cross(parent: Instance?, size: number, color: Color3, pos: UDim2?): Frame
	return UIKit.cross(parent, size, math.max(2, math.floor(size * 0.16)), color, pos)
end

local BRIGHT_REST = Color3.fromRGB(222, 224, 228) -- MenuKit's art at rest; hover lifts it to white
local FAST = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SPRING = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- A gamepad focus ring round a button (PanelHost presses the selected button with A).
local function focusRing(b: GuiObject, radius: any): Frame
	local focus = frame(b, { Name = "Focus", Size = UDim2.new(1, 8, 1, 8), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false, ZIndex = b.ZIndex + 2 })
	corner(focus, radius)
	RaceKit.stroke(focus, RC.cyan, 2)
	return focus
end

-- Activation: PanelHost's register (gamepad A + one debounce) when given, else Activated with a debounce. press() plays the click.
local function wire(b: GuiObject, press: () -> (), register: ((any, () -> ()) -> ())?)
	local bb: any = b
	if register then
		register(b, press)
	else
		local last = 0
		bb.Activated:Connect(function()
			if b:GetAttribute("Disabled") then
				return
			end
			local now = os.clock()
			if now - last < 0.3 then
				return
			end
			last = now
			press()
		end)
	end
	-- a press on a disabled button: the error sound (register's own press never runs then) and its reason when it has one
	-- (NoticeWhy, UIKit.why -> UI/Notice; a gamepad A comes through PanelHost's register instead)
	bb.Activated:Connect(function()
		if b:GetAttribute("Disabled") then
			UIKit.sound("error", b)
			UIKit.why(b)
		end
	end)
end

-- MenuKit's chamfered art buttons (the menu's PLAY / GARAGE). o = {
--   name, kind = "primary" (pearl, ink word, the red tail-light strip) | "secondary" (smoked glass, white word) | "danger"
--   (smoked glass, police-red word), text, textSize, size, pos, anchor, zIndex, disabled, why, onPress, register, sfx }
-- Disabled: the smoked art, a faint word, attribute Disabled (PanelHost's register then ignores it); `why` = the
-- Shared/NoticeConfig reason a press on it shows (UI/Notice), attribute NoticeWhy.
function RaceKit.chromeButton(parent: Instance?, o: { [string]: any }): TextButton
	local disabled = o.disabled == true
	local kind = o.kind or "secondary"
	local primary = kind == "primary" and not disabled
	local btn: any = new("TextButton", {
		Name = o.name or "Button", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundTransparency = 1,
		Size = o.size or UDim2.fromOffset(160, 44), Position = o.pos or UDim2.new(), AnchorPoint = o.anchor or Vector2.zero,
		Selectable = true, ZIndex = o.zIndex or 3,
	})
	btn.SelectionImageObject = UIKit.blank
	btn:SetAttribute("Disabled", disabled)
	if type(o.why) == "string" then
		btn:SetAttribute("NoticeWhy", o.why)
	end
	if o.sfx then
		btn:SetAttribute("Sfx", o.sfx)
	end
	local scale = new("UIScale", { Name = "Press" }, btn)
	local art = MenuKit.art(btn, if primary then "primary" else "secondary", { ZIndex = btn.ZIndex })
	if disabled then
		if art:IsA("ImageLabel") then
			art.ImageTransparency = 0.45
		else
			art.BackgroundTransparency = 0.5
		end
	end
	local h = (o.size and o.size.Y.Offset) or 44
	local w = (o.size and o.size.X.Offset) or 160
	local col = if disabled then RC.faint elseif primary then RC.ink elseif kind == "danger" then RC.police else RC.text
	-- the word sits in the art's clear middle: the pearl art carries its red strip in the left margin (x 36-71 of a 195 px
	-- tall image, so up to 0.36 of the height), both arts a chamfer at each end; a word too long for that space gets smaller
	local text = o.text or ""
	local padL = math.floor(h * (if primary then 0.39 else 0.2))
	local padR = math.floor(h * 0.2)
	local ts = o.textSize or math.floor(h * 0.36 + 0.5)
	ts = math.max(9, math.min(ts, math.floor((w - padL - padR) / (math.max(1, #text) * 0.72))))
	local lbl = UIKit.label(btn, text, ts, UIKit.F.display, col, {
		Name = "Label", Position = UDim2.fromOffset(padL, 0), Size = UDim2.new(1, -(padL + padR), 1, 0),
		TextXAlignment = Enum.TextXAlignment.Center, ZIndex = btn.ZIndex + 1,
	})
	lbl.FontFace = RaceKit.F.title
	lbl:SetAttribute("Fixed", true)
	local focus = focusRing(btn, 8)
	local hover, focused, down = false, false, false
	local function refresh()
		if disabled then
			return
		end
		local lit = hover or focused
		if art:IsA("ImageLabel") then
			TweenService:Create(art, FAST, { ImageColor3 = if lit then Color3.new(1, 1, 1) else BRIGHT_REST }):Play()
		end
		TweenService:Create(scale, if down then FAST else SPRING, { Scale = if down then 0.96 elseif lit then 1.03 else 1 }):Play()
	end
	btn.MouseEnter:Connect(function()
		hover = true
		refresh()
		if not disabled then
			UIKit.sound("hover")
		end
	end)
	btn.MouseLeave:Connect(function()
		hover, down = false, false
		refresh()
	end)
	btn.SelectionGained:Connect(function()
		focused = true
		focus.Visible = true
		refresh()
		UIKit.sound("hover", true)
	end)
	btn.SelectionLost:Connect(function()
		focused = false
		focus.Visible = false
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
	wire(btn, function()
		UIKit.sound("click", btn)
		if o.onPress then
			o.onPress()
		end
	end, o.register)
	btn.Parent = parent
	return btn
end

-- A flat round button with an X drawn from two rounded bars (DECLINE): fill, a darker stroke of the same colour, press scale,
-- the game's click. draw(parent, size, color) draws the mark (nil = the X).
function RaceKit.roundButton(parent: Instance, name: string, size: number, fill: Color3, iconColor: Color3, draw: ((Instance, number, Color3) -> any)?, onActivate: () -> (), pos: UDim2?, anchor: Vector2?, register: ((any, () -> ()) -> ())?): TextButton
	local b = new("TextButton", {
		Name = name, Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = fill, BackgroundTransparency = 0,
		Size = UDim2.fromOffset(size, size), Position = pos or UDim2.new(), AnchorPoint = anchor or Vector2.zero, Selectable = true,
	})
	b.SelectionImageObject = UIKit.blank
	corner(b, "full")
	RaceKit.stroke(b, RaceUIConfig.shade(fill, 0.5), math.max(1.5, size * 0.04))
	local ic = if draw then draw(b, math.floor(size * 0.5), iconColor) else RaceKit.cross(b, math.floor(size * 0.36), iconColor)
	if ic then
		ic.Position = UDim2.fromScale(0.5, 0.5)
	end
	local sc = new("UIScale", nil, b)
	b.MouseButton1Down:Connect(function()
		sc.Scale = 0.92
	end)
	b.MouseButton1Up:Connect(function()
		sc.Scale = 1
	end)
	b.MouseLeave:Connect(function()
		sc.Scale = 1
		b.BackgroundColor3 = fill
	end)
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = fill:Lerp(Color3.new(1, 1, 1), 0.1)
		UIKit.sound("hover")
	end)
	local focus = focusRing(b, "full")
	b.SelectionGained:Connect(function()
		focus.Visible = true
		UIKit.sound("hover", true)
	end)
	b.SelectionLost:Connect(function()
		focus.Visible = false
	end)
	wire(b, function()
		UIKit.sound("click", b)
		onActivate()
	end, register)
	b.Parent = parent
	return b
end

---------------------------------------------------------------------------------------------
-- People and moments
---------------------------------------------------------------------------------------------
-- Round avatar headshot. rbxthumb needs no yielding call.
function RaceKit.avatar(parent: Instance, userId: number, size: number, ringColor: Color3?, pos: UDim2?): Frame
	local f = frame(parent, {
		Name = "Avatar", BackgroundTransparency = 0, BackgroundColor3 = RC.well, Size = UDim2.fromOffset(size, size),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = pos or UDim2.fromScale(0.5, 0.5),
	})
	corner(f, "full")
	local img = new("ImageLabel", {
		Name = "Head", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop,
		Image = if userId > 0 then string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", userId) else "",
	}, f)
	corner(img, "full")
	RaceKit.stroke(f, ringColor or RaceUIConfig.shade(C.silver, 0.42), math.max(1.5, size * 0.05))
	return f
end

-- Big moment text (RACE IN numbers, GO, 1ST): TextSize stops at 100, so the label is drawn at 100 under a UIScale of size / 100,
-- inside a wrapper that carries the pop scale. The menu's heavy italic with a dark outline.
-- Returns label, popScale (on the wrapper). props go on the wrapper (Name, Size in UI units, Position, AnchorPoint, ZIndex).
function RaceKit.bigText(parent: Instance, str: string, size: number, color: Color3, props: { [string]: any }): (TextLabel, UIScale)
	local wrap = frame(parent, props)
	local pop = new("UIScale", { Name = "Pop" }, wrap)
	local k = math.max(0.05, size / 100)
	local ws = wrap.Size
	local lbl = UIKit.label(wrap, str, 100, UIKit.F.display, color, {
		Name = "Text", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(ws.X.Offset / k, ws.Y.Offset / k), TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeColor3 = RC.ink, TextStrokeTransparency = 0.25, ZIndex = wrap.ZIndex,
	})
	lbl.TextSize = 100 -- (not UIKit.textK: the moment keeps its size on small phones)
	lbl.FontFace = RaceKit.BIG_FONT
	new("UIScale", { Name = "Size", Scale = k }, lbl)
	return lbl, pop
end

-- A soft dark band across the screen behind a moment (RACE IN, the finish), faded at its top and bottom: white type reads
-- over the bright sky without a box. props on the band (Position, Size, ZIndex).
function RaceKit.band(parent: Instance, props: { [string]: any }, strength: number?): Frame
	local b = frame(parent, { Name = "Band", BackgroundTransparency = 0, BackgroundColor3 = RC.ink, Size = UDim2.new(1, 0, 0, 100) })
	for k, v in props do
		(b :: any)[k] = v
	end
	local s = strength or 0.5
	new("UIGradient", {
		Rotation = 90, -- soft top and bottom edges; it spans the whole width
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.28, 1 - s), NumberSequenceKeypoint.new(0.72, 1 - s), NumberSequenceKeypoint.new(1, 1),
		}),
	}, b)
	return b
end

-- The band behind a moment, edge to edge and under the HUD (the full-screen layer, DisplayOrder 49): it follows `holder`
-- (its height and place, in the moments' safe-area layer) and goes when the holder goes. Returns the band (fade it with the
-- holder).
function RaceKit.bandBehind(holder: GuiObject, strength: number?): Frame
	local full = RaceKit.layer("RoadsterRaceEdge", 49, true)
	local b = RaceKit.band(full, { Name = "MomentBand", Size = UDim2.new(1, 0, 0, 0), ZIndex = 1 }, strength)
	local function place()
		if not b.Parent then
			return
		end
		local pos = UDim2.fromOffset(0, math.floor(holder.AbsolutePosition.Y - full.AbsolutePosition.Y + 0.5))
		local size = UDim2.new(1, 0, 0, math.floor(holder.AbsoluteSize.Y + 0.5))
		if b.Position ~= pos then
			b.Position = pos
		end
		if b.Size ~= size then
			b.Size = size
		end
	end
	place()
	holder:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
	holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	full:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
	task.defer(place)
	holder.Destroying:Connect(function()
		b:Destroy()
	end)
	return b
end

---------------------------------------------------------------------------------------------
-- Sounds
---------------------------------------------------------------------------------------------
local sounds: { [string]: Sound } = {}
local soundFolder: Folder? = nil
RaceKit.muted = false -- the preview tool mutes (test sound plays over the user's other Studios)
RaceKit.played = {} :: { string } -- the preview tool reads which cues fired

local function sfxGroup(): SoundGroup?
	local g = SoundService:FindFirstChild("RoadsterSfx")
	return if g and g:IsA("SoundGroup") then g else nil
end

local function sound(kind: string): Sound?
	local s = sounds[kind]
	if s and s.Parent then
		return s
	end
	local d = RaceUIConfig.Sounds[kind]
	if not d then
		return nil
	end
	if not soundFolder or not soundFolder.Parent then
		local f = Instance.new("Folder")
		f.Name = "RoadsterRaceSounds"
		f.Parent = SoundService
		soundFolder = f
	end
	local snd = Instance.new("Sound")
	snd.Name = "Race_" .. kind
	snd.SoundId = d.id
	snd.Volume = d.volume
	snd.PlaybackSpeed = d.speed or 1
	snd.SoundGroup = sfxGroup()
	snd.Parent = soundFolder
	sounds[kind] = snd
	return snd
end

function RaceKit.play(kind: string)
	table.insert(RaceKit.played, kind)
	if #RaceKit.played > 40 then
		table.remove(RaceKit.played, 1)
	end
	if RaceKit.muted then
		return
	end
	local s = sound(kind)
	if s then
		if not s.SoundGroup then
			s.SoundGroup = sfxGroup()
		end
		s.TimePosition = 0
		s:Play()
	end
end

-- One of the game's own UI sounds (UI/UISounds, ProgressConfig.UISounds: "confirm", "coin", "coin2" ...), through the SFX
-- volume; quiet with RaceKit.muted like the race sounds.
local uiSounds: any = nil
function RaceKit.playUI(kind: string)
	table.insert(RaceKit.played, "ui:" .. kind)
	if #RaceKit.played > 40 then
		table.remove(RaceKit.played, 1)
	end
	if RaceKit.muted then
		return
	end
	if uiSounds == nil then
		local ok, m = pcall(function()
			return require(script.Parent:WaitForChild("UISounds", 2) :: any)
		end)
		uiSounds = if ok and type(m) == "table" then m else false
	end
	if uiSounds and uiSounds.play then
		pcall(uiSounds.play, kind)
	end
end

function RaceKit.preload()
	local list = {}
	for kind in RaceUIConfig.Sounds do
		local s = sound(kind)
		if s then
			table.insert(list, s)
		end
	end
	-- the track screenshots' atlas too (one image: the RACES panel opens with it)
	local atlas = RaceUIConfig.TrackShots.atlas
	if atlas ~= "" then
		table.insert(list, atlas)
	end
	pcall(function()
		game:GetService("ContentProvider"):PreloadAsync(list)
	end)
end

-- The top bar's height (px) for full-screen layers.
function RaceKit.insetY(): number
	local ok, inset = pcall(function()
		return GuiService:GetGuiInset()
	end)
	return if ok and typeof(inset) == "Vector2" then inset.Y else 0
end

return RaceKit
