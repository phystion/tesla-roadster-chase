--!strict
-- UIKit: the Roadster interface style and drawing primitives shared by every UI module.
-- Charcoal / panel / raised greys, silver text, signal red and cyan accents, Michroma for
-- display type and Gotham / Builder Sans for captions. Every shape is a Frame with
-- UICorner / UIStroke / UIGradient; the only images are the engine's own gamepad glyphs
-- (UserInputService:GetImageForKeyCode). No uploads, no external assets.
-- Pure module: nothing happens on require except one invisible Frame for selection.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UIKit = {}

UIKit.Shared = ReplicatedStorage:WaitForChild("Shared")

-- Optional shared module (RoadNetwork, ChaseConfig...): nil when missing or broken.
function UIKit.optional(name: string): any
	if name == "RoadNetwork" and require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MapsServer")).Enabled then
		return nil -- ([MAPS] Testing Server: the maps draw the scanned ground, never a road network)
	end
	local m = UIKit.Shared:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, result = pcall(require, m)
	return if ok then result else nil
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

UIKit.C = {
	charcoal = rgb(20, 23, 27), panel = rgb(28, 32, 38), raised = rgb(38, 43, 50), hair = rgb(58, 64, 73),
	silver = rgb(230, 233, 237), muted = rgb(140, 147, 156), dim = rgb(84, 90, 99),
	red = rgb(224, 49, 59), cyan = rgb(95, 227, 255),
	black = Color3.new(0, 0, 0), white = Color3.new(1, 1, 1),
}
UIKit.F = {
	display = Enum.Font.Michroma, -- wordmark, headings, numbers, button labels
	label = Enum.Font.GothamBold, -- small uppercase captions and keycaps
	body = Enum.Font.BuilderSansBold, -- subtitles, notices, song names
}
local C, F = UIKit.C, UIKit.F
UIKit.X = Enum.AutomaticSize.X
UIKit.XY = Enum.AutomaticSize.XY
UIKit.Y = Enum.AutomaticSize.Y
UIKit.CENTER = Enum.TextXAlignment.Center
UIKit.RIGHT = Enum.TextXAlignment.Right
UIKit.LEFT = Enum.TextXAlignment.Left

---------------------------------------------------------------------------------------------
-- Formatting
---------------------------------------------------------------------------------------------
function UIKit.num(v: any): number
	local n = tonumber(v)
	if n == nil or n ~= n then
		return 0
	end
	return n
end
local num = UIKit.num

function UIKit.commas(n: any): string
	local s = tostring(math.floor(math.abs(num(n)) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end
function UIKit.cash(n: any): string
	return "$" .. UIKit.commas(n)
end
function UIKit.time(sec: any): string
	local s = math.max(0, math.floor(num(sec)))
	return string.format("%d:%02d", s // 60, s % 60)
end
function UIKit.colorOf(c: any): Color3
	if typeof(c) == "Color3" then
		return c
	end
	if type(c) == "table" then
		return rgb(c[1] or 180, c[2] or 180, c[3] or 180)
	end
	return C.silver
end

---------------------------------------------------------------------------------------------
-- Instances
---------------------------------------------------------------------------------------------
function UIKit.new(class: string, props: { [string]: any }?, parent: Instance?): any
	local o: any = Instance.new(class :: any)
	if props then
		for k, v in props do
			o[k] = v
		end
	end
	if parent then
		o.Parent = parent
	end
	return o
end
local new = UIKit.new

function UIKit.frame(parent: Instance?, props: { [string]: any }?): any
	local f: any = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	if props then
		for k, v in props do
			f[k] = v
		end
	end
	f.Parent = parent
	return f
end
local frame = UIKit.frame

function UIKit.corner(o: Instance, r: any): any
	return new("UICorner", { CornerRadius = if r == "full" then UDim.new(1, 0) else UDim.new(0, r or 8) }, o)
end
local corner = UIKit.corner

function UIKit.stroke(o: Instance, color: Color3?, thickness: number?, transparency: number?): any
	return new("UIStroke", {
		Name = "Stroke", ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = color or C.hair,
		Thickness = thickness or 1, Transparency = transparency or 0,
	}, o)
end
local stroke = UIKit.stroke

-- Text size factor for small touch screens (UIController._resize sets it): screens whose short
-- side is under 380 points (Android phones at 360: Galaxy A06 / A16 / S22 / S25 Ultra; iPhone 7 /
-- SE at 375) draw every UIKit.label 12 % smaller (user: Android text looks bigger); iPhone 12-17
-- (390+), iPads, PC and console keep 1. Only text: boxes and tap areas keep their sizes.
UIKit.textK = 1

function UIKit.label(parent: Instance?, str: string?, size: number?, font: Enum.Font?, color: Color3?, props: { [string]: any }?): any
	local t: any = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.BorderSizePixel = 0
	t.Text = str or ""
	t.TextSize = if UIKit.textK ~= 1 then math.max(6, math.floor((size or 14) * UIKit.textK + 0.5)) else (size or 14)
	t.Font = font or F.label
	t.TextColor3 = color or C.silver
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.Size = UDim2.fromScale(1, 1)
	if props then
		for k, v in props do
			t[k] = v
		end
	end
	t.Parent = parent
	return t
end
local label = UIKit.label

function UIKit.list(parent: Instance, dir: string?, padding: number?, halign: any?, valign: any?): any
	return new("UIListLayout", {
		FillDirection = if dir == "x" then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, padding or 0), SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Center,
	}, parent)
end

function UIKit.pad(parent: Instance, l: number?, r: number?, t: number?, b: number?): any
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, l or 0), PaddingRight = UDim.new(0, r or l or 0),
		PaddingTop = UDim.new(0, t or 0), PaddingBottom = UDim.new(0, b or t or 0),
	}, parent)
end

function UIKit.tween(o: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

function UIKit.circle(parent: Instance?, d: number, props: { [string]: any }?): any
	local f = frame(parent, { Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	corner(f, "full")
	if props then
		for k, v in props do
			f[k] = v
		end
	end
	return f
end
local circle = UIKit.circle

---------------------------------------------------------------------------------------------
-- Icons (frames only; bars carry an "Icon" attribute so restyles can recolour them)
---------------------------------------------------------------------------------------------
local CHEVRON = {
	left = { { 0, -1, -45 }, { 0, 1, 45 } }, right = { { 0, -1, 45 }, { 0, 1, -45 } },
	up = { { -1, 0, -45 }, { 1, 0, 45 } }, down = { { -1, 0, 45 }, { 1, 0, -45 } },
}
local function holder(parent: Instance?, name: string, size: number, pos: UDim2?): any
	return frame(parent, {
		Name = name, Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5),
	})
end
local function bar(parent: Instance, color: Color3, size: UDim2, pos: UDim2, rot: number?): any
	local b = frame(parent, {
		BackgroundTransparency = 0, BackgroundColor3 = color, Size = size,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = pos, Rotation = rot or 0,
	})
	corner(b, "full")
	b:SetAttribute("Icon", true)
	return b
end

function UIKit.chevron(parent: Instance?, dir: string, size: number, thick: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "Chevron", size, pos)
	local len = size * 0.62
	local d = len * 0.5 * 0.7071
	for _, b in CHEVRON[dir] do
		bar(h, color, UDim2.fromOffset(len, thick), UDim2.new(0.5, b[1] * d, 0.5, b[2] * d), b[3])
	end
	return h
end
local chevron = UIKit.chevron

function UIKit.cross(parent: Instance?, size: number, thick: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "Cross", size, pos)
	bar(h, color, UDim2.fromOffset(size, thick), UDim2.fromScale(0.5, 0.5), 45)
	bar(h, color, UDim2.fromOffset(size, thick), UDim2.fromScale(0.5, 0.5), -45)
	return h
end

-- Two right chevrons (fast-forward): the forward boost.
function UIKit.boostIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "BoostIcon", size, pos)
	local thick = math.max(2, math.floor(size * 0.11))
	chevron(h, "right", size * 0.8, thick, color, UDim2.new(0.5, -size * 0.16, 0.5, 0))
	chevron(h, "right", size * 0.8, thick, color, UDim2.new(0.5, size * 0.18, 0.5, 0))
	return h
end

-- A spread wing over a small body dot: fly.
function UIKit.flyIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "FlyIcon", size, pos)
	local thick = math.max(2, math.floor(size * 0.11))
	for _, s in { -1, 1 } do
		bar(h, color, UDim2.fromOffset(size * 0.48, thick), UDim2.new(0.5, s * size * 0.2, 0.5, -size * 0.06), s * -22)
		bar(h, color, UDim2.fromOffset(size * 0.3, thick), UDim2.new(0.5, s * size * 0.17, 0.5, size * 0.12), s * -22)
	end
	local dot = frame(h, {
		BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(thick * 2, thick * 2),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, size * 0.04),
	})
	corner(dot, "full")
	dot:SetAttribute("Icon", true)
	return h
end

-- An open ring (gradient-cut stroke) with a lead dot: barrel roll. Also the base of power.
local function openRing(parent: Instance?, name: string, size: number, color: Color3, pos: UDim2?, rotation: number, cut: number): (any, any)
	local r = holder(parent, name, size, pos)
	corner(r, "full")
	local thick = math.max(2, math.floor(size * 0.11))
	local st = stroke(r, color, thick)
	st:SetAttribute("IconStroke", true)
	new("UIGradient", {
		Rotation = rotation,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(cut, 0),
			NumberSequenceKeypoint.new(math.min(0.999, cut + 0.02), 1), NumberSequenceKeypoint.new(1, 1),
		}),
	}, st)
	return r, thick
end

function UIKit.rollIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local r, thick = openRing(parent, "RollIcon", size, color, pos, 35, 0.64)
	local dot = frame(r, {
		BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(thick * 2, thick * 2),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0),
	})
	corner(dot, "full")
	dot:SetAttribute("Icon", true)
	return r
end

-- Power: ring open at the top plus a vertical bar.
function UIKit.powerIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "PowerIcon", size, pos)
	local ringSize = math.floor(size * 0.8)
	openRing(h, "Ring", ringSize, color, UDim2.new(0.5, 0, 0.5, size * 0.06), -90, 0.8)
	local thick = math.max(2, math.floor(size * 0.11))
	bar(h, color, UDim2.fromOffset(thick, size * 0.46), UDim2.new(0.5, 0, 0.5, -size * 0.16), 0)
	return h
end

-- Camera: a body with a lens.
function UIKit.cameraIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "CameraIcon", size, pos)
	local thick = math.max(2, math.floor(size * 0.09))
	local body = frame(h, {
		Size = UDim2.fromOffset(size * 0.8, size * 0.56), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, size * 0.05),
	})
	corner(body, math.floor(size * 0.1))
	local st = stroke(body, color, thick)
	st:SetAttribute("IconStroke", true)
	local lens = circle(body, math.floor(size * 0.26))
	local ls = stroke(lens, color, thick)
	ls:SetAttribute("IconStroke", true)
	bar(h, color, UDim2.fromOffset(size * 0.24, thick), UDim2.new(0.5, -size * 0.14, 0.5, -size * 0.27), 0)
	return h
end

-- Radio: a dot with broadcast arcs either side, (( . )).
function UIKit.radioIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "RadioIcon", size, pos)
	local thick = math.max(2, math.floor(size * 0.09))
	for _, k in { 1, 0.6 } do
		local r = circle(h, math.floor(size * k))
		local st = stroke(r, color, thick)
		st:SetAttribute("IconStroke", true)
		new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0), NumberSequenceKeypoint.new(0.31, 1),
				NumberSequenceKeypoint.new(0.69, 1), NumberSequenceKeypoint.new(0.7, 0), NumberSequenceKeypoint.new(1, 0),
			}),
		}, st)
	end
	local dot = circle(h, math.floor(size * 0.2), { BackgroundTransparency = 0, BackgroundColor3 = color })
	dot:SetAttribute("Icon", true)
	return h
end

-- Heat: three rising bars, the same language as the HUD's heat meter.
function UIKit.heatIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "HeatIcon", size, pos)
	local w = math.max(2, math.floor(size * 0.18))
	for i, k in { 0.4, 0.65, 0.9 } do
		local b = frame(h, {
			BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(w, size * k),
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, (i - 2) * w * 1.7, 0.5, size * 0.45),
		})
		corner(b, 1)
		b:SetAttribute("Icon", true)
	end
	return h
end

-- Wanted: a five-point star (the wanted level everyone knows; the user found "heat" unclear).
UIKit.STAR = utf8.char(0x2605)
-- centred: truly in the middle of its holder (the glyph draws low in its line; measured in the quest rows at 15-38 pt).
function UIKit.starIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "StarIcon", size, pos)
	local s = label(h, UIKit.STAR, math.floor(size * 1.05), F.display, color, {
		Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center,
	})
	s:SetAttribute("Icon", true)
	return h
end

-- A crown (2026-11-14, the crew's leader; user: "make it so that the star icon is really a crown and make it centered", then, of
-- a first one made of squares on their corners: "improve crown icon / not using astra"). Drawn, no image: a rounded band, the body
-- on it, three sharp spikes (the middle one taller, the outer two with upright outer edges) and a ball on each tip. A spike's
-- slope is a box cut along its diagonal by a UIGradient (the cut goes square to the gradient's direction through the box's middle,
-- in pixels: MapIcons' rtri). From `Gap` px up a thin line of the backdrop parts the band from the body, as a jewelled crown's.
-- Its ink is as wide as 0.9 of the holder and 0.79 tall, and stands exactly about the holder's middle (Y and X).
local CROWN_CUT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.47, 0),
	NumberSequenceKeypoint.new(0.53, 1), NumberSequenceKeypoint.new(1, 1),
})
local CROWN_KEEP = { br = { 1, 1 }, bl = { -1, 1 }, tr = { 1, -1 }, tl = { -1, -1 } }
local CROWN = { Half = 0.40, Valley = 0.19, Body = 0.20, Mid = 0.54, Side = 0.42, Band = 0.14, Ball = 0.15, Gap = 22, GapK = 0.035 }
-- THE CROWN THAT SHOWS is an image (user, of the drawn one: "instead of making it from scratch why not use transparent pngs found
-- online and make it the right color", "Use a PNG", "mdi is the best"): Material Design Icons' "crown" (Pictogrammers, Apache 2.0),
-- made white on clear at 512 px (assets/icons/crown_white_512.png, its ink centred: 0.87 of the canvas across, 0.77 tall) and
-- tinted by ImageColor3. NC_TRC_Icon_Crown, North & Co. Games, uploaded 2026-11-14. The drawing above stays under it until the
-- image has loaded (a fresh upload can take a while; a failed load keeps the drawing). "" = the drawing only.
UIKit.CROWN_ART = "rbxassetid://95868887586486"
function UIKit.crownIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local top = holder(parent, "CrownIcon", size, pos)
	local h = frame(top, { Name = "Drawn", Size = UDim2.fromScale(1, 1) })
	local s, K = size, CROWN
	-- x0..x1, y0..y1 in px from the holder's middle (y down)
	local function box(x0: number, y0: number, x1: number, y1: number, round: any?, keep: string?): any
		local f = frame(h, {
			BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(x1 - x0, y1 - y0),
			Position = UDim2.new(0.5, x0, 0.5, y0),
		})
		if round then
			corner(f, if round == true then "full" else round)
		end
		if keep then
			-- the half with this corner stays: the gradient points away from it, square to the diagonal
			local k = CROWN_KEEP[keep]
			new("UIGradient", { Rotation = math.deg(math.atan2(-k[2] * (x1 - x0), -k[1] * (y1 - y0))), Transparency = CROWN_CUT }, f)
		end
		f:SetAttribute("Icon", true)
		return f
	end
	local gap = if s >= K.Gap then math.max(1, s * K.GapK) else 0
	local ball = math.max(2, s * K.Ball)
	-- heights, measured up from the band's foot; then the whole is moved so its top and foot are equally far from the middle
	local band = math.max(2, s * K.Band)
	local total = band + gap + s * K.Mid + ball / 2
	local foot = total / 2 -- y of the band's foot
	local yb = foot - band - gap -- the body's foot
	local yt = yb - s * K.Body -- where the spikes grow from (the valleys)
	local half, valley = s * K.Half, s * K.Valley
	local midTip, sideTip = yb - s * K.Mid, yb - s * K.Side
	box(-half, foot - band, half, foot, math.max(1, math.floor(band * 0.35 + 0.5))) -- band: as wide as the body, its corners eased
	box(-half, yt - 1, half, yb) -- body (a pixel up into the spikes: no seam under them)
	-- the middle spike: two halves, a hair over each other at the tip
	box(-valley, midTip, 0.5, yt, false, "br")
	box(-0.5, midTip, valley, yt, false, "bl")
	-- the outer spikes: upright outside, sloping in to the valleys
	box(-half, sideTip, -valley, yt, false, "bl")
	box(valley, sideTip, half, yt, false, "br")
	-- a ball on each tip
	box(-ball / 2, midTip - ball / 2, ball / 2, midTip + ball / 2, true)
	local bx = half - ball * 0.2
	box(-bx - ball / 2, sideTip - ball / 2, -bx + ball / 2, sideTip + ball / 2, true)
	box(bx - ball / 2, sideTip - ball / 2, bx + ball / 2, sideTip + ball / 2, true)
	local art = UIKit.CROWN_ART
	if type(art) == "string" and art ~= "" then
		local img: any = new("ImageLabel", {
			Name = "Art", BackgroundTransparency = 1, Image = art, ImageColor3 = color, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		}, top)
		img:SetAttribute("Icon", true)
		local function sync()
			h.Visible = not img.IsLoaded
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
	return top
end

-- On-foot and arrest icons (2026-10-20) ------------------------------------------------------

-- A car door (rounded outline) with an arrow going in (enter) or coming out (exit).
function UIKit.doorIcon(parent: Instance?, size: number, color: Color3, out: boolean, pos: UDim2?): any
	local h = holder(parent, if out then "ExitIcon" else "EnterIcon", size, pos)
	local thick = math.max(2, math.floor(size * 0.1))
	local door = frame(h, {
		Size = UDim2.fromOffset(size * 0.46, size * 0.78), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, size * 0.2, 0.5, 0),
	})
	corner(door, math.floor(size * 0.1))
	local st = stroke(door, color, thick)
	st:SetAttribute("IconStroke", true)
	bar(h, color, UDim2.fromOffset(size * 0.5, thick), UDim2.new(0.5, -size * 0.14, 0.5, 0), 0)
	chevron(h, if out then "left" else "right", size * 0.42, thick, color, UDim2.new(0.5, if out then -size * 0.3 else size * 0.04, 0.5, 0))
	return h
end

-- Handcuffs: two rings joined by a short chain bar.
function UIKit.cuffsIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "CuffsIcon", size, pos)
	local thick = math.max(2, math.floor(size * 0.1))
	for _, s in { -1, 1 } do
		local ring = frame(h, {
			Size = UDim2.fromOffset(size * 0.44, size * 0.44), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, s * size * 0.25, 0.5, size * 0.06),
		})
		corner(ring, "full")
		local st = stroke(ring, color, thick)
		st:SetAttribute("IconStroke", true)
	end
	bar(h, color, UDim2.fromOffset(size * 0.2, thick), UDim2.new(0.5, 0, 0.5, -size * 0.12), 0)
	return h
end

-- Siren: a dome on a base with three rays.
function UIKit.sirenIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "SirenIcon", size, pos)
	local thick = math.max(2, math.floor(size * 0.1))
	local dome = frame(h, {
		BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(size * 0.46, size * 0.4),
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, size * 0.26),
	})
	corner(dome, math.floor(size * 0.2))
	dome:SetAttribute("Icon", true)
	bar(h, color, UDim2.fromOffset(size * 0.72, thick), UDim2.new(0.5, 0, 0.5, size * 0.32), 0)
	bar(h, color, UDim2.fromOffset(thick, size * 0.2), UDim2.new(0.5, 0, 0.5, -size * 0.36), 0)
	bar(h, color, UDim2.fromOffset(thick, size * 0.2), UDim2.new(0.5, -size * 0.34, 0.5, -size * 0.22), -45)
	bar(h, color, UDim2.fromOffset(thick, size * 0.2), UDim2.new(0.5, size * 0.34, 0.5, -size * 0.22), 45)
	return h
end

-- NO POLICE: the siren struck through.
function UIKit.noPoliceIcon(parent: Instance?, size: number, color: Color3, strike: Color3, pos: UDim2?): any
	local h = UIKit.sirenIcon(parent, size, color, pos)
	local thick = math.max(2, math.floor(size * 0.12))
	local s = frame(h, {
		BackgroundTransparency = 0, BackgroundColor3 = strike, Size = UDim2.fromOffset(size * 1.05, thick),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = -40,
	})
	corner(s, "full")
	return h
end

-- Car: a body outline over two wheels (call my car).
function UIKit.carIcon(parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "CarIcon", size, pos)
	local thick = math.max(2, math.floor(size * 0.09))
	local body = frame(h, {
		Size = UDim2.fromOffset(size * 0.86, size * 0.3), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, size * 0.04),
	})
	corner(body, math.floor(size * 0.1))
	local st = stroke(body, color, thick)
	st:SetAttribute("IconStroke", true)
	local cab = frame(h, {
		Size = UDim2.fromOffset(size * 0.46, size * 0.22), AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, -size * 0.04, 0.5, -size * 0.11),
	})
	corner(cab, math.floor(size * 0.08))
	local cs = stroke(cab, color, thick)
	cs:SetAttribute("IconStroke", true)
	for _, s in { -1, 1 } do
		local w = circle(h, math.floor(size * 0.22), { BackgroundTransparency = 0, BackgroundColor3 = color })
		w.Position = UDim2.new(0.5, s * size * 0.24, 0.5, size * 0.22)
		w:SetAttribute("Icon", true)
	end
	return h
end

function UIKit.tint(h: Instance, color: Color3)
	for _, d in h:GetDescendants() do
		if d:IsA("TextLabel") and d:GetAttribute("Icon") then
			d.TextColor3 = color
		elseif d:IsA("Frame") and d:GetAttribute("Icon") then
			d.BackgroundColor3 = color
		elseif d:IsA("UIStroke") and d:GetAttribute("IconStroke") then
			d.Color = color
		end
	end
end

-- A gauge of small ticks, lit clockwise. from/to in degrees (0 = 12 o'clock).
function UIKit.tickRing(parent: Instance?, diameter: number, count: number, tw: number, th: number, pos: UDim2?, from: number?, to: number?): (any, { any })
	local h = frame(parent, {
		Name = "Ring", Size = UDim2.fromOffset(diameter, diameter), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5),
	})
	local a0, a1 = from or 0, to or 360
	local full = (a1 - a0) >= 360
	local ticks = {}
	local r = diameter / 2 - th / 2
	for i = 1, count do
		local k = if full then (i - 0.5) / count else (i - 1) / math.max(1, count - 1)
		local a = math.rad(a0 + (a1 - a0) * k)
		local t = frame(h, {
			BackgroundTransparency = 0, BackgroundColor3 = C.hair, Size = UDim2.fromOffset(tw, th),
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(a) * r, 0.5, -math.cos(a) * r),
			Rotation = math.deg(a),
		})
		corner(t, math.max(1, math.floor(tw / 2)))
		ticks[i] = t
	end
	return h, ticks
end

---------------------------------------------------------------------------------------------
-- Input glyphs
---------------------------------------------------------------------------------------------
local PAD_FALLBACK: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.ButtonA] = "A", [Enum.KeyCode.ButtonB] = "B", [Enum.KeyCode.ButtonX] = "X", [Enum.KeyCode.ButtonY] = "Y",
	[Enum.KeyCode.ButtonL1] = "LB", [Enum.KeyCode.ButtonR1] = "RB", [Enum.KeyCode.Thumbstick1] = "LS",
	[Enum.KeyCode.ButtonR2] = "RT", [Enum.KeyCode.ButtonL2] = "LT",
	[Enum.KeyCode.DPadUp] = "UP", [Enum.KeyCode.DPadDown] = "DN", [Enum.KeyCode.DPadLeft] = "LEFT", [Enum.KeyCode.DPadRight] = "RIGHT",
}
function UIKit.keycap(parent: Instance?, str: string, h: number, order: number?): any
	local w = if #str <= 1 then h elseif str == "SPACE" then h * 2.5 else h * (0.55 + 0.4 * #str)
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
	label(k, str, math.floor(h * (if #str > 2 then 0.36 else 0.5)), F.label, C.silver, {
		TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 1, -2),
	})
	return k
end
function UIKit.padImage(parent: Instance?, keyCode: Enum.KeyCode, h: number, order: number?): any
	local ok, img = pcall(function()
		return UserInputService:GetImageForKeyCode(keyCode)
	end)
	if ok and type(img) == "string" and img ~= "" then
		return new("ImageLabel", {
			Name = "Pad", BackgroundTransparency = 1, Image = img, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromOffset(h, h), LayoutOrder = order or 0,
		}, parent)
	end
	return UIKit.keycap(parent, PAD_FALLBACK[keyCode] or keyCode.Name, h, order)
end

-- Glyph table: action -> keyboard keys / gamepad key code. Touch shows nothing (the
-- control itself is the hint).
UIKit.KEYS = {
	boost = { "SHIFT" }, fly = { "SPACE" }, camera = { "V" }, radio = { "R" },
	heat = { "H" }, skip = { "SPACE" }, steer = { "A", "D" }, gas = { "W" }, brake = { "S" },
	enter = { "E" }, call = { "C" },
	exit = { "F" }, -- (Q / E were the drive modes 2026-10-20 .. 10-28; X was the handbrake until 2026-10-31)
	toRoad = { "G" }, -- TELEPORT TO ROAD while the car is stuck (UI/RoadButton, 2026-10-31; G since 2026-11-07: T is the talk key)
	shop = { "B" }, quests = { "J" }, daily = { "K" }, settings = { "N" }, -- side column keys (MENU has no key
	-- since 2026-10-24, user: "pressing m takes you to menu it shouldnt")
}
UIKit.PAD = {
	boost = Enum.KeyCode.ButtonB, fly = Enum.KeyCode.ButtonA, -- no rocket any more: FLY took Space / A
	camera = Enum.KeyCode.ButtonR1, skip = Enum.KeyCode.ButtonB, back = Enum.KeyCode.ButtonB,
	-- D-pad down opens the controller focus over the HUD (PanelHost) since 2026-10-26, so POLICE moved
	-- to D-pad left (radio panel open: left / right = song, down = station)
	radio = Enum.KeyCode.DPadUp, heat = Enum.KeyCode.DPadLeft,
	gas = Enum.KeyCode.ButtonR2, brake = Enum.KeyCode.ButtonL2, steer = Enum.KeyCode.Thumbstick1,
	tabPrev = Enum.KeyCode.ButtonL1, tabNext = Enum.KeyCode.ButtonR1,
	enter = Enum.KeyCode.ButtonX, exit = Enum.KeyCode.ButtonX,
	call = Enum.KeyCode.ButtonY, -- on foot only (CALL CAR); in the car Y does nothing since the drive modes went (2026-10-28)
	toRoad = Enum.KeyCode.ButtonY, -- in the car, while TELEPORT TO ROAD shows (UI/RoadButton, 2026-10-31)
	-- under SHOP only (2026-10-27, user: "make it so on controller the dpad down keybind appears under
	-- shop hud. just for shop to make it so you can see the cursor"): D-pad down turns the controller
	-- cursor on over SHOP (PanelHost); QUESTS / SETTINGS show no glyph
	shop = Enum.KeyCode.DPadDown,
}

-- Fill a glyph slot frame for an action and input kind ("Keyboard" | "Gamepad" | "Touch").
-- Returns whether anything is shown.
function UIKit.fillGlyph(f: any, action: string, h: number, input: string): boolean
	for _, c in f:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local shown = false
	-- the HUD shows no keyboard chips (user: "remove the keybinds for hud on pc"); its root carries
	-- the attribute NoKeyChips. Gamepad glyphs and every other screen keep theirs.
	-- A frame marked AllowKeyChips (the MODE / BOOST / FLY key pills; user: "on pc add keybinds for
	-- sport boost and fly") shows its keys anyway.
	local noChips = false
	local node: Instance? = f
	while node do
		if node:GetAttribute("AllowKeyChips") == true then
			break
		end
		if node:GetAttribute("NoKeyChips") == true then
			noChips = true
			break
		end
		node = node.Parent
	end
	if input == "Keyboard" and noChips then
		f.Visible = false
		return false
	elseif input == "Keyboard" then
		local keys = UIKit.KEYS[action]
		if keys then
			for i, k in keys do
				UIKit.keycap(f, k, h, i)
			end
			shown = true
		end
	elseif input == "Gamepad" then
		local kc = UIKit.PAD[action]
		if kc then
			UIKit.padImage(f, kc, h, 1)
			shown = true
		end
	end
	f.Visible = shown and UIKit.hints ~= false -- settings: controls hints off hides every glyph
	return shown
end

---------------------------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------------------------
UIKit.blank = new("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0 })

UIKit.STYLE = {
	primary = { bg = C.silver, hover = C.white, bgT = 0, text = C.charcoal, stroke = C.silver, strokeT = 1 },
	secondary = { bg = C.raised, hover = rgb(50, 56, 64), bgT = 0.06, text = C.silver, stroke = C.hair, strokeT = 0 },
	ghost = { bg = C.panel, hover = C.raised, bgT = 0.25, text = C.silver, stroke = C.hair, strokeT = 0.15 },
	disabled = { bg = C.panel, bgT = 0.35, text = C.muted, stroke = C.hair, strokeT = 0.4 },
	owned = { bg = C.panel, bgT = 0.2, text = C.cyan, stroke = C.cyan, strokeT = 0.35 },
	danger = { bg = C.charcoal, hover = C.raised, bgT = 0.15, text = C.red, stroke = C.red, strokeT = 0.1 },
	on = { bg = C.raised, hover = C.raised, bgT = 0.05, text = C.cyan, stroke = C.cyan, strokeT = 0.1 },
	tab = { bg = C.panel, hover = C.raised, bgT = 1, text = C.muted, stroke = C.hair, strokeT = 1 },
	tabOn = { bg = C.raised, bgT = 0.35, text = C.silver, stroke = C.hair, strokeT = 1 },
	swatch = { keepBg = true, bgT = 0, text = C.silver, stroke = C.hair, strokeT = 0 },
}

function UIKit.style(btn: any, style: string?)
	if style then
		btn:SetAttribute("Style", style)
	else
		style = btn:GetAttribute("Style") or "secondary"
	end
	local s = UIKit.STYLE[style :: string] or UIKit.STYLE.secondary
	btn:SetAttribute("Disabled", style == "disabled")
	local hover = btn:GetAttribute("Hover") == true and style ~= "disabled"
	if not s.keepBg then
		btn.BackgroundColor3 = (hover and s.hover) or s.bg
	end
	btn.BackgroundTransparency = if hover then math.min(s.bgT, 0.15) else s.bgT
	local st = btn:FindFirstChild("Stroke")
	if st then
		if btn:GetAttribute("Selected") then
			st.Color, st.Thickness, st.Transparency = C.silver, 3, 0
		else
			st.Color = if hover then C.silver else s.stroke
			st.Thickness = 1
			st.Transparency = if hover then math.min(s.strokeT, 0.35) else s.strokeT
		end
	end
	local accent = btn:FindFirstChild("Accent")
	if accent then
		accent.Visible = btn:GetAttribute("Accent") == true and style == "primary"
	end
	for _, d in btn:GetDescendants() do
		if d:IsA("TextLabel") and d:GetAttribute("Fixed") ~= true then
			d.TextColor3 = s.text
		elseif d:IsA("Frame") and d:GetAttribute("Icon") then
			d.BackgroundColor3 = s.text
		elseif d:IsA("ImageLabel") and d:GetAttribute("Icon") then
			d.ImageColor3 = s.text -- (a white image icon, tinted: UIKit.crownIcon's art)
		elseif d:IsA("UIStroke") and d:GetAttribute("IconStroke") then
			d.Color = s.text
		end
	end
end

-- o = {name, text, style, size, pos, anchor, font, textSize, align, inset, radius, accent,
--      onActivate, selectable}
function UIKit.button(parent: Instance?, o: { [string]: any }): (any, any)
	local btn: any = new("TextButton", {
		Name = o.name or "Button", Text = "", AutoButtonColor = false, BorderSizePixel = 0,
		Size = o.size or UDim2.fromOffset(160, 44), Position = o.pos or UDim2.new(),
		AnchorPoint = o.anchor or Vector2.new(0, 0), Selectable = o.selectable ~= false,
	})
	btn.SelectionImageObject = UIKit.blank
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
			Name = "Label", TextXAlignment = o.align or Enum.TextXAlignment.Center,
			Position = UDim2.fromOffset(inset, 0), Size = UDim2.new(1, -inset * (if o.align then 1 else 2), 1, 0),
		})
	end
	local focus = frame(btn, {
		Name = "Focus", Size = UDim2.new(1, 8, 1, 8), Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5), Visible = false,
	})
	corner(focus, if radius == "full" then "full" else radius + 4)
	stroke(focus, C.cyan, 2)
	local sc = new("UIScale", { Name = "PressScale" }, btn)
	btn.SelectionGained:Connect(function()
		focus.Visible = true
		UIKit.sound("hover", true)
	end)
	btn.SelectionLost:Connect(function()
		focus.Visible = false
	end)
	btn.MouseEnter:Connect(function()
		btn:SetAttribute("Hover", true)
		UIKit.style(btn)
		UIKit.sound("hover")
	end)
	btn.MouseLeave:Connect(function()
		btn:SetAttribute("Hover", false)
		sc.Scale = 1
		UIKit.style(btn)
	end)
	btn.MouseButton1Down:Connect(function()
		sc.Scale = 0.97
	end)
	btn.MouseButton1Up:Connect(function()
		sc.Scale = 1
	end)
	-- every press clicks (UI/UISounds; attribute Sfx picks back / confirm / error / none); a disabled one says why when it
	-- knows (its NoticeWhy: UIKit.why). One Activated connection: the click first, then the presses (UIKit.ownPress)
	UIKit.ownPress(btn, function()
		local off = btn:GetAttribute("Disabled") == true
		UIKit.sound(if off then "error" else "click", btn)
		if off then
			UIKit.why(btn)
		end
	end)
	if o.onActivate then
		UIKit.onPress(btn, function()
			if btn:GetAttribute("Disabled") then
				return
			end
			o.onActivate()
		end)
	end
	btn:SetAttribute("Accent", o.accent == true)
	btn.Parent = parent
	UIKit.style(btn, o.style or "secondary")
	return btn, lbl
end

-- Presses (2026-11-07, user: "in the garage the upgrades click effect for each card i cant hear", "sometimes clicking on
-- cabin and crates too in garage i cant hear click effect so find the underlying issue here"). Roblox runs a signal's
-- NEWEST connection first, and Destroy() drops every connection still waiting. The click was the button's first
-- Activated connection and its press a later one, so a press that redraws its page (a garage card, the % odds, a crate
-- reveal's EQUIP / OK, a cabin item's CRATES, any rebuild) destroyed the button before the click ran: silent. Now each
-- UIKit / MenuKit button has ONE Activated connection: its sound first, then its presses in the order added
-- (UIKit.onPress; PanelHost.register adds its press here too, and its gamepad A runs the same UIKit.activate).
local pressSound: { [Instance]: () -> () } = {}
local pressList: { [Instance]: { (...any) -> () } } = {}

-- Runs a button's click and then each of its presses (the Activated arguments passed on). A press that errors is reported
-- and the others still run (task.spawn starts each at once, in order).
function UIKit.activate(btn: Instance, ...: any)
	local snd = pressSound[btn]
	if snd then
		snd()
	end
	local list = pressList[btn]
	if list then
		for _, fn in table.clone(list) do
			task.spawn(fn, ...)
		end
	end
end

-- Makes `sound` the button's click and gives it its one Activated connection.
function UIKit.ownPress(btn: any, sound: () -> ())
	if pressList[btn] then
		pressSound[btn] = sound
		return
	end
	pressSound[btn] = sound
	pressList[btn] = {}
	btn.Activated:Connect(function(...)
		UIKit.activate(btn, ...)
	end)
	btn.Destroying:Connect(function()
		pressSound[btn] = nil
		pressList[btn] = nil
	end)
end

-- Adds a press to a button. true = after its click (a UIKit / MenuKit button); false = an Activated connection of its own.
function UIKit.onPress(btn: any, fn: (...any) -> ()): boolean
	local list = pressList[btn]
	if list then
		table.insert(list, fn)
		return true
	end
	btn.Activated:Connect(fn)
	return false
end

-- true = the button plays its own click through UIKit.activate
function UIKit.ownsPress(btn: Instance): boolean
	return pressList[btn] ~= nil
end

-- A refused press says why (2026-11-07, user: "Notifications for whenever you can't access stuff ... instead of just making
-- the button do nothing"): `key` (a Shared/NoticeConfig reason) or the button's NoticeWhy attribute (NoticeN = the number its
-- words carry), shown by UI/Notice (required lazily: it requires this module). Disabled UIKit / RaceKit buttons call it on a
-- press, PanelHost on a gamepad A; nothing happens without a key.
local noticeMod: any = nil
function UIKit.why(btn: Instance?, key: string?, n: number?)
	local k = key
	if k == nil and btn then
		local a = btn:GetAttribute("NoticeWhy")
		k = if type(a) == "string" and a ~= "" then a else nil
	end
	if not k then
		return
	end
	if noticeMod == nil then
		local ok, m = pcall(function()
			return require(script.Parent:WaitForChild("Notice", 2) :: any)
		end)
		noticeMod = if ok and type(m) == "table" then m else false
	end
	if noticeMod and noticeMod.show then
		local num = n
		if num == nil and btn then
			local a = btn:GetAttribute("NoticeN")
			num = if type(a) == "number" then a else nil
		end
		pcall(noticeMod.show, k, num)
	end
end

-- UI sounds (UI/UISounds, required lazily: it is a sibling UI module).
local uiSounds: any = nil
function UIKit.sound(kind: string, arg: any?)
	if uiSounds == nil then
		local ok, mod = pcall(function()
			return require(script.Parent:WaitForChild("UISounds") :: any)
		end)
		uiSounds = if ok then mod else false
	end
	if not uiSounds then
		return
	end
	if kind == "hover" then
		uiSounds.hover(arg == true)
	elseif kind == "click" then
		uiSounds.click(arg)
	else
		uiSounds.play(kind)
	end
end

function UIKit.linkV(items: { any })
	for i, b in items do
		b.NextSelectionUp = items[i - 1]
		b.NextSelectionDown = items[i + 1]
	end
end
function UIKit.linkH(items: { any })
	for i, b in items do
		b.NextSelectionLeft = items[i - 1]
		b.NextSelectionRight = items[i + 1]
	end
end

return UIKit
