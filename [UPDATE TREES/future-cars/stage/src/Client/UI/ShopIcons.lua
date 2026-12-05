--!strict
-- ShopIcons: frame-drawn icons for the shop, quests, daily rewards and settings, in the same
-- language as UIKit's icons (rounded bars and outlined shapes, no images, no uploads). Every
-- bar carries the "Icon" attribute and every outline "IconStroke", so UIKit.style / UIKit.tint
-- recolour them with their button. ShopIcons.draw(name, parent, size, color, pos?) -> holder.
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ProgressConfig = require(UIKit.Shared:WaitForChild("ProgressConfig"))

local frame, corner, stroke, new = UIKit.frame, UIKit.corner, UIKit.stroke, UIKit.new

local ShopIcons = {}

local function holder(parent: Instance?, name: string, s: number, pos: UDim2?): any
	return frame(parent, {
		Name = name, Size = UDim2.fromOffset(s, s), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5),
	})
end

local function bar(h: Instance, color: Color3, w: number, ht: number, x: number, y: number, rot: number?, round: any?): any
	local b = frame(h, {
		BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(w, ht),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x, 0.5, y), Rotation = rot or 0,
	})
	corner(b, round or "full")
	b:SetAttribute("Icon", true)
	return b
end

local function outline(h: Instance, color: Color3, w: number, ht: number, x: number, y: number, thick: number, radius: any?): any
	local f = frame(h, { Size = UDim2.fromOffset(w, ht), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x, 0.5, y) })
	corner(f, radius or 3)
	local st = stroke(f, color, thick)
	st:SetAttribute("IconStroke", true)
	return f
end

local function thickOf(s: number): number
	return math.max(2, math.floor(s * 0.1 + 0.5))
end

-- A smaller icon inside this one: DRAW.x(inner(h, k, x, y), k, c).
local function inner(h: Instance, k: number, x: number, y: number, rot: number?): any
	return frame(h, { Size = UDim2.fromOffset(k, k), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x, 0.5, y), Rotation = rot or 0 })
end

-- A bar from one point to another.
local function line(h: Instance, color: Color3, t: number, x0: number, y0: number, x1: number, y1: number)
	local dx, dy = x1 - x0, y1 - y0
	bar(h, color, math.sqrt(dx * dx + dy * dy) + t * 0.6, t, (x0 + x1) / 2, (y0 + y1) / 2, math.deg(math.atan2(dy, dx)))
end

-- Crash lines: bars going out from (cx, cy), r0 to r1 away from it, at these angles (degrees; 0 = right, -90 = up).
local function rays(h: Instance, color: Color3, t: number, cx: number, cy: number, angles: { number }, r0: number, r1: number)
	for _, a in angles do
		local ca, sa = math.cos(math.rad(a)), math.sin(math.rad(a))
		line(h, color, t, cx + ca * r0, cy + sa * r0, cx + ca * r1, cy + sa * r1)
	end
end

-- A low coupe from the side, cabin bubble and two wheels; facing -1 = the other way (mirrored).
local function coupe(h: Instance, s: number, c: Color3, facing: number?)
	local t = thickOf(s)
	bar(h, c, s * 0.86, s * 0.2, 0, s * 0.06, 0, 3)
	outline(h, c, s * 0.42, s * 0.24, -s * 0.04 * (facing or 1), -s * 0.1, t, 6)
	bar(h, c, s * 0.2, s * 0.2, -s * 0.24, s * 0.2, 0, "full")
	bar(h, c, s * 0.2, s * 0.2, s * 0.24, s * 0.2, 0, "full")
end

-- A police car: the coupe with a red and a blue light on its roof (no Icon attribute: UIKit.tint leaves them their colours).
local LIGHT_RED, LIGHT_BLUE = Color3.fromRGB(255, 72, 72), Color3.fromRGB(90, 170, 255)
local function policeCar(h: Instance, s: number, c: Color3)
	coupe(h, s, c)
	local tall, w = math.max(3, s * 0.15), s * 0.42
	local y = -s * 0.22 - thickOf(s) * 0.3 - tall * 0.5 -- (sinks into the roof line: at phone size a gap showed under the lights)
	bar(h, LIGHT_RED, w / 2, tall, -s * 0.04 - w / 4, y, 0, 1):SetAttribute("Icon", nil)
	bar(h, LIGHT_BLUE, w / 2, tall, -s * 0.04 + w / 4, y, 0, 1):SetAttribute("Icon", nil)
end

local DRAW: { [string]: (any, number, Color3) -> () } = {}

-- Shop: a shopping bag with a handle.
DRAW.shop = function(h, s, c)
	local t = thickOf(s)
	outline(h, c, s * 0.7, s * 0.56, 0, s * 0.14, t, math.floor(s * 0.1))
	bar(h, c, t, s * 0.26, -s * 0.16, -s * 0.2)
	bar(h, c, t, s * 0.26, s * 0.16, -s * 0.2)
	bar(h, c, s * 0.32 + t, t, 0, -s * 0.32)
end

-- Quests: a flag on a pole.
DRAW.quests = function(h, s, c)
	local t = thickOf(s)
	bar(h, c, t, s * 0.8, -s * 0.24, 0)
	bar(h, c, s * 0.46, s * 0.3, s * 0.02, -s * 0.2, 0, 2)
end

-- Daily: a gift box with a ribbon and a bow.
DRAW.daily = function(h, s, c)
	local t = thickOf(s)
	outline(h, c, s * 0.66, s * 0.46, 0, s * 0.16, t, 3)
	bar(h, c, s * 0.8, t + 1, 0, -s * 0.1, 0, 2)
	bar(h, c, t, s * 0.56, 0, s * 0.12, 0, 1)
	bar(h, c, s * 0.2, s * 0.14, -s * 0.1, -s * 0.24, 30, 3)
	bar(h, c, s * 0.2, s * 0.14, s * 0.1, -s * 0.24, -30, 3)
end

-- Races (HUD second column + the Settings row RACES, races local copy 2026-11-06): a race start-light tree, a
-- rounded housing standing upright with three round lamps stacked in it. Not a flag: QUESTS' art is a
-- checkered flag. Only a fallback: the HUD and Settings show ProgressConfig.Icons.races (Astra art, a racing helmet;
-- user: "hud needs to be astra images"); this draws only if that id is removed.
DRAW.races = function(h, s, c)
	local t = thickOf(s)
	local H = s * 0.8 -- (the outline's stroke draws outside this box)
	outline(h, c, s * 0.42, H, 0, 0, t, math.floor(s * 0.16))
	local d = s * 0.17
	local step = (H - d) / 2 - s * 0.08 -- the three lamps evenly inside the housing, a gap round each
	for i = -1, 1 do
		bar(h, c, d, d, 0, i * step, 0, "full")
	end
end

-- One person, head and shoulders: a round head over a dome (a pill with its lower half cut away).
local function person(h: Instance, c: Color3, k: number, x: number, y: number)
	bar(h, c, k * 0.5, k * 0.5, x, y - k * 0.36, 0, "full")
	local body = bar(h, c, k, k, x, y + k * 0.5, 0, "full")
	new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1) }),
	}, body)
end

-- Crew (HUD second column, races local copy 2026-11-06): three people, head and shoulders, the middle one in
-- front and bigger. Only a fallback: the HUD shows ProgressConfig.Icons.crew (Astra art).
DRAW.crew = function(h, s, c)
	person(h, c, s * 0.34, -s * 0.3, -s * 0.03)
	person(h, c, s * 0.34, s * 0.3, -s * 0.03)
	person(h, c, s * 0.5, 0, s * 0.03)
end

-- SETTINGS' two race rows (races local copy 2026-11-06; user: "make the 2 icons not like astra images but in the style of
-- the other settings icons"). Keys of their own with no ProgressConfig.Icons entry, so they are always drawn (the HUD's
-- RACES button and the lobby's INVITE keep their Astra art under "races" / "invite").
-- RACE NOTIFICATION: the race start lights above.
DRAW.raceLights = DRAW.races
-- RACE INVITES: a person, head and shoulders, with a plus at his upper right ("add someone").
DRAW.raceInvite = function(h, s, c)
	local t = thickOf(s)
	person(h, c, s * 0.62, -s * 0.12, s * 0.04)
	bar(h, c, s * 0.32, t, s * 0.3, -s * 0.2)
	bar(h, c, t, s * 0.32, s * 0.3, -s * 0.2)
end

-- Codes (SETTINGS > CODES; ported 2026-11-06 from the cops reward timer local copy): three dots in a row, like a hidden
-- code (user: "please us a different icon for codes or at least like make it 3 dots or something not like that").
DRAW.codes = function(h, s, c)
	local d = math.max(3, math.floor(s * 0.2 + 0.5))
	local step = math.floor(d * 1.8 + 0.5)
	for i = -1, 1 do
		bar(h, c, d, d, i * step, 0, 0, "full")
	end
end

-- Settings: a gear (ring + eight teeth).
DRAW.settings = function(h, s, c)
	local t = thickOf(s)
	local ring = outline(h, c, s * 0.52, s * 0.52, 0, 0, t + 1, "full")
	ring.Name = "Ring"
	for i = 0, 7 do
		local a = math.rad(i * 45)
		local r = s * 0.34
		bar(h, c, s * 0.16, s * 0.2, math.sin(a) * r, -math.cos(a) * r, i * 45, 2)
	end
end

-- Robux: Roblox's own Robux symbol, the private-use glyph U+E002 that Roblox fonts render as
-- the official icon (user: "robux icon needs to be proper robux icon").
ShopIcons.ROBUX = utf8.char(0xE002)
DRAW.robux = function(h, s, c)
	local l = UIKit.label(h, ShopIcons.ROBUX, math.floor(s * 1.3), Enum.Font.BuilderSansBold, c, {
		TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1),
	})
	l:SetAttribute("Icon", true)
end

-- Cash: a dollar sign in a ring.
DRAW.cash = function(h, s, c)
	local t = thickOf(s)
	outline(h, c, s * 0.8, s * 0.8, 0, 0, t, "full")
	local l = UIKit.label(h, "$", math.floor(s * 0.62), UIKit.F.display, c, { TextXAlignment = Enum.TextXAlignment.Center })
	l:SetAttribute("Icon", true)
end

-- Crate: a box with a lid band and cross braces.
DRAW.crate = function(h, s, c)
	local t = thickOf(s)
	outline(h, c, s * 0.74, s * 0.62, 0, s * 0.06, t, 3)
	bar(h, c, s * 0.82, t + 1, 0, -s * 0.12, 0, 1)
	bar(h, c, t, s * 0.36, 0, s * 0.13, 0, 1)
	bar(h, c, s * 0.22, t, 0, s * 0.03, 0, 1)
end

-- Fast-forward: two chevrons (>>), the Quick Open pass (crate reveal skip).
DRAW.fastForward = function(h, s, c)
	local t = thickOf(s) + 1
	for _, x in { -s * 0.14, s * 0.14 } do
		bar(h, c, s * 0.36, t, x, -s * 0.11, 45)
		bar(h, c, s * 0.36, t, x, s * 0.11, -45)
	end
end

-- Lock: a padlock.
DRAW.lock = function(h, s, c)
	local t = thickOf(s)
	local arch = outline(h, c, s * 0.42, s * 0.5, 0, -s * 0.12, t, "full")
	new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.51, 1), NumberSequenceKeypoint.new(1, 1) }),
	}, arch:FindFirstChildOfClass("UIStroke"))
	bar(h, c, s * 0.62, s * 0.44, 0, s * 0.16, 0, 3)
end

-- Check mark.
DRAW.check = function(h, s, c)
	local t = thickOf(s) + 1
	bar(h, c, s * 0.3, t, -s * 0.16, s * 0.08, 45)
	bar(h, c, s * 0.58, t, s * 0.1, -s * 0.02, -50)
end

-- Plus (for crates in the inventory count).
DRAW.plus = function(h, s, c)
	local t = thickOf(s)
	bar(h, c, s * 0.6, t, 0, 0)
	bar(h, c, t, s * 0.6, 0, 0)
end

-- Engine: a piston-style block with a lightning cut.
DRAW.engine = function(h, s, c)
	local t = thickOf(s)
	outline(h, c, s * 0.7, s * 0.5, 0, s * 0.08, t, 3)
	bar(h, c, s * 0.3, t, 0, -s * 0.28)
	bar(h, c, t, s * 0.14, 0, -s * 0.22)
	bar(h, c, s * 0.14, t, -s * 0.42, s * 0.08)
	bar(h, c, s * 0.14, t, s * 0.42, s * 0.08)
	bar(h, c, s * 0.26, t, -s * 0.02, s * 0.06, -60)
end

-- Metric icons ----------------------------------------------------------------------------
DRAW.road = function(h, s, c)
	local t = thickOf(s)
	bar(h, c, t, s * 0.84, -s * 0.2, 0, 12)
	bar(h, c, t, s * 0.84, s * 0.2, 0, -12)
	for i = -1, 1 do
		bar(h, c, t, s * 0.14, 0, i * s * 0.26, 0, 1)
	end
end
DRAW.loop = function(h, s, c)
	local t = thickOf(s)
	local ring = outline(h, c, s * 0.62, s * 0.62, 0, -s * 0.06, t, "full")
	ring.Name = "Loop"
	bar(h, c, s * 0.86, t, 0, s * 0.3)
end
-- A loop on the quest rows (user: "improve do loops"): a path that comes in, goes round and leaves with an arrow. (DRAW.loop
-- stays on the minimap.)
DRAW.loopPath = function(h, s, c)
	local t = thickOf(s)
	local gy, r = s * 0.4, s * 0.38
	bar(h, c, s * 0.98, t, -s * 0.03, gy)
	outline(h, c, r * 2 - t, r * 2 - t, -s * 0.04, gy - r, t, "full")
	line(h, c, t, s * 0.46, gy, s * 0.3, gy - s * 0.15)
	line(h, c, t, s * 0.46, gy, s * 0.3, gy + s * 0.15)
end
-- A trick (user: "do tricks icon makes no sense"; it was the old air-roll ring): a car in the air off a ramp.
DRAW.stunt = function(h, s, c)
	local t = thickOf(s)
	local foot, tip, run = s * 0.46, s * 0.2, s * 0.5
	local rise = foot - tip
	bar(h, c, run + t, t, -run / 2, foot)
	line(h, c, t, -run, foot, 0, tip)
	bar(h, c, t, rise + t * 0.6, 0, (foot + tip) / 2)
	local k = s * 0.74
	DRAW.car(inner(h, k, s * 0.14, -s * 0.2, -22), k, c)
end
-- A crash (user: "bump cars should be a crash"): two cars nose to nose, crash lines over them.
DRAW.crash = function(h, s, c)
	local k = s * 0.62
	coupe(inner(h, k, -s * 0.28, s * 0.2, -14), k, c)
	coupe(inner(h, k, s * 0.28, s * 0.2, 14), k, c, -1)
	rays(h, c, thickOf(s), 0, s * 0.04, { -90, -40, -140 }, s * 0.15, s * 0.42)
end
-- A wall ride (user: "wall ride icon needs improving too, keep it same style"): a car on a road that curves up into an
-- arrow, the wall beside it.
DRAW.wall = function(h, s, c)
	local t = thickOf(s)
	bar(h, c, t, s, s * 0.48, 0)
	local gy, r, ax = s * 0.42, s * 0.3, s * 0.22 -- the road's level, the curve, the arrow's line
	bar(h, c, s * 0.5, t, ax - r - s * 0.25, gy)
	for i = 1, 4 do
		local a = (i - 0.5) / 4 * math.pi / 2
		bar(h, c, r * math.pi / 8 + t * 0.6, t, ax - r + math.sin(a) * r, gy - r + math.cos(a) * r, -math.deg(a))
	end
	bar(h, c, t, s * 0.46, ax, gy - r - s * 0.23)
	bar(h, c, s * 0.26, t, ax - s * 0.09, gy - r - s * 0.38, -45)
	bar(h, c, s * 0.26, t, ax + s * 0.09, gy - r - s * 0.38, 45)
	local k = s * 0.5
	DRAW.car(inner(h, k, ax - r - s * 0.24, gy - t / 2 - k * 0.31), k, c)
end
-- A close call (user: "Near miss icon should be like other quest. icons not like ui icons"): two cars passing each
-- other at speed, speed lines behind each.
DRAW.near = function(h, s, c)
	local line = math.max(1, thickOf(s) - 1)
	local k = s * 0.62
	DRAW.car(inner(h, k, -s * 0.18, -s * 0.22), k, c)
	DRAW.car(inner(h, k, s * 0.18, s * 0.22), k, c)
	bar(h, c, s * 0.3, line, s * 0.3, -s * 0.3)
	bar(h, c, s * 0.2, line, s * 0.35, -s * 0.16)
	bar(h, c, s * 0.3, line, -s * 0.3, s * 0.3)
	bar(h, c, s * 0.2, line, -s * 0.35, s * 0.16)
end
-- An object you broke (user: "objects should look better"): a box from a corner, crash lines at its top.
local BOX_CORNERS = { { 0, -0.42 }, { 0.38, -0.21 }, { 0.38, 0.21 }, { 0, 0.42 }, { -0.38, 0.21 }, { -0.38, -0.21 } }
DRAW.prop = function(h, s, c)
	local t = thickOf(s)
	local k, ox, oy = s * 0.78, -s * 0.08, s * 0.1
	local function at(i: number): (number, number)
		return ox + BOX_CORNERS[i][1] * k, oy + BOX_CORNERS[i][2] * k
	end
	for i = 1, 6 do
		local x0, y0 = at(i)
		local x1, y1 = at(i % 6 + 1)
		line(h, c, t, x0, y0, x1, y1)
	end
	for _, i in { 2, 4, 6 } do
		local x1, y1 = at(i)
		line(h, c, t, ox, oy, x1, y1)
	end
	rays(h, c, t, s * 0.2, -s * 0.22, { -80, -35, 10 }, s * 0.1, s * 0.28)
end
DRAW.fly = function(h, s, c)
	UIKit.flyIcon(h, s, c)
end
-- Police chases (user: "instead of starts do police vehicle").
DRAW.police = function(h, s, c)
	local k = s * 1.02
	policeCar(inner(h, k, 0, s * 0.12), k, c)
end
-- A cop taken down (user: "take down cops should be a cop in a crash"): the police car thrown up, crash lines at its nose.
DRAW.takedown = function(h, s, c)
	local k = s * 0.84
	policeCar(inner(h, k, -s * 0.1, s * 0.12, -26), k, c)
	rays(h, c, thickOf(s), s * 0.22, -s * 0.1, { -75, -30, 15 }, s * 0.15, s * 0.32)
end
DRAW.star = function(h, s, c)
	UIKit.starIcon(h, s, c)
end
DRAW.speed = function(h, s, c)
	local t = thickOf(s)
	local ring = outline(h, c, s * 0.82, s * 0.82, 0, s * 0.06, t, "full")
	new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0), NumberSequenceKeypoint.new(0.61, 1), NumberSequenceKeypoint.new(1, 1) }),
	}, ring:FindFirstChildOfClass("UIStroke"))
	bar(h, c, s * 0.36, t, s * 0.1, -s * 0.04, -40)
end

-- Eye (HIDE HUD / show the HUD again): an almond outline with a round pupil.
DRAW.eye = function(h, s, c)
	local t = thickOf(s)
	outline(h, c, s * 0.86, s * 0.5, 0, 0, t, "full")
	bar(h, c, s * 0.26, s * 0.26, 0, 0, 0, "full")
end

-- Car (CALL CAR): a low coupe side view, cabin bubble and two wheels.
DRAW.car = function(h, s, c)
	coupe(h, s, c)
end

DRAW.callCar = DRAW.car
-- quests (2026-11-01): a coin; a car upside down; an arrow up off the ground; a light post; a fir tree
-- The coin's line sits dead centre (user: "coin line looks fine but when i saw it the line wasnt centered"; it was up to ~1 px
-- off on a phone): each edge rounds to the screen on its own, so the ring and the line get even sizes in whole screen units and
-- all their edges round the same way. Scale, because an Offset is a whole number before the UIScale above it.
DRAW.coin = function(h, s, c)
	local t = thickOf(s)
	local ring = outline(h, c, s * 0.82, s * 0.82, 0, 0, t, "full")
	local mark = bar(h, c, t, s * 0.42, 0, 0)
	local function snap()
		local abs = h.AbsoluteSize.X
		if abs > 0 then
			local function even(v: number): number
				return math.max(2, math.round(v * abs / s / 2) * 2) / abs
			end
			ring.Size = UDim2.fromScale(even(s * 0.82), even(s * 0.82))
			mark.Size = UDim2.fromScale(even(t), even(s * 0.42))
		end
	end
	h:GetPropertyChangedSignal("AbsoluteSize"):Connect(snap)
	snap()
end
-- One tier of the fir: a square on its corner with its lower half see-through, base w centred on (0, y).
local function firTier(h: Instance, c: Color3, w: number, y: number)
	local d = w / math.sqrt(2)
	local f = bar(h, c, d, d, 0, y, 45, 0)
	new("UIGradient", {
		Rotation = 45,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1) }),
	}, f)
end
-- Trees on the quest rows (user: "trees should look more like trees"). (DRAW.tree stays on the minimap.)
DRAW.fir = function(h, s, c)
	bar(h, c, thickOf(s) + 1, s * 0.2, 0, s * 0.39, 0, 1)
	firTier(h, c, s * 0.56, -s * 0.14)
	firTier(h, c, s * 0.76, s * 0.07)
	firTier(h, c, s * 0.96, s * 0.31)
end
DRAW.flip = function(h, s, c)
	DRAW.car(h, s, c)
	h.Rotation = 180
end
DRAW.height = function(h, s, c)
	local t = thickOf(s)
	bar(h, c, t, s * 0.66, 0, -s * 0.06)
	bar(h, c, s * 0.34, t, -s * 0.11, -s * 0.28, -45)
	bar(h, c, s * 0.34, t, s * 0.11, -s * 0.28, 45)
	bar(h, c, s * 0.76, t, 0, s * 0.38)
end
DRAW.lamp = function(h, s, c)
	local t = thickOf(s)
	bar(h, c, t, s * 0.78, -s * 0.14, s * 0.04)
	bar(h, c, s * 0.44, t, s * 0.06, -s * 0.34)
	bar(h, c, s * 0.2, s * 0.14, s * 0.24, -s * 0.25, 0, 2)
	bar(h, c, s * 0.44, t, -s * 0.14, s * 0.42)
end

-- Clock (PLAY time): a ring with two hands.
DRAW.clock = function(h, s, c)
	local t = thickOf(s)
	outline(h, c, s * 0.8, s * 0.8, 0, 0, t, "full")
	bar(h, c, t, s * 0.26, 0, -s * 0.11)
	bar(h, c, s * 0.2, t, s * 0.08, 0)
end

-- Map icons (minimap points of interest) ---------------------------------------------------
DRAW.home = function(h, s, c)
	bar(h, c, s * 0.52, s * 0.4, 0, s * 0.16, 0, 2)
	bar(h, c, s * 0.46, s * 0.46, 0, -s * 0.08, 45, 2)
end
DRAW.wrench = function(h, s, c)
	local t = thickOf(s) + 1
	bar(h, c, t, s * 0.66, s * 0.04, s * 0.06, 45)
	local ring = outline(h, c, s * 0.38, s * 0.38, -s * 0.16, -s * 0.18, t, "full")
	ring.Name = "Jaw"
end
DRAW.city = function(h, s, c)
	bar(h, c, s * 0.2, s * 0.5, -s * 0.24, s * 0.12, 0, 1)
	bar(h, c, s * 0.2, s * 0.78, 0, -s * 0.02, 0, 1)
	bar(h, c, s * 0.2, s * 0.36, s * 0.24, s * 0.19, 0, 1)
end
DRAW.building = DRAW.city -- (ProgressConfig.Icons.building is the art)
DRAW.factory = function(h, s, c)
	bar(h, c, s * 0.76, s * 0.36, 0, s * 0.2, 0, 1)
	bar(h, c, s * 0.16, s * 0.5, s * 0.22, -s * 0.12, 0, 1)
	bar(h, c, s * 0.3, s * 0.18, -s * 0.18, -s * 0.04, -25, 1)
end
DRAW.wave = function(h, s, c)
	local t = thickOf(s)
	for i = -1, 0 do
		local arc = outline(h, c, s * 0.42, s * 0.42, i * s * 0.32 + s * 0.16, i * -s * 0.02, t, "full")
		new("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.51, 1), NumberSequenceKeypoint.new(1, 1) }),
		}, arc:FindFirstChildOfClass("UIStroke"))
	end
	bar(h, c, s * 0.8, thickOf(s), 0, s * 0.24)
end
DRAW.tree = function(h, s, c)
	bar(h, c, s * 0.56, s * 0.56, 0, -s * 0.1, 0, "full")
	bar(h, c, thickOf(s) + 1, s * 0.34, 0, s * 0.26)
end

-- Settings icons --------------------------------------------------------------------------
DRAW.music = function(h, s, c)
	local t = thickOf(s)
	bar(h, c, s * 0.3, s * 0.24, -s * 0.12, s * 0.26, -20, "full")
	bar(h, c, t, s * 0.62, s * 0.02, -s * 0.04)
	bar(h, c, s * 0.26, t + 1, s * 0.14, -s * 0.32, 25, 1)
end
DRAW.sfx = function(h, s, c)
	local t = thickOf(s)
	bar(h, c, s * 0.16, s * 0.26, -s * 0.3, 0, 0, 1)
	bar(h, c, s * 0.3, s * 0.3, -s * 0.12, 0, 45, 2)
	local arc = outline(h, c, s * 0.5, s * 0.6, s * 0.08, 0, t, "full")
	new("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(0.61, 0), NumberSequenceKeypoint.new(1, 0) }),
	}, arc:FindFirstChildOfClass("UIStroke"))
end
DRAW.camera = function(h, s, c)
	UIKit.cameraIcon(h, s, c)
end
-- Free cam (SETTINGS > FREE CAM, 2026-11-13): a lens with an arrow on each side (the view goes any way), in the
-- settings rows' line style.
DRAW.freecam = function(h, s, c)
	local t = thickOf(s)
	outline(h, c, s * 0.32, s * 0.32, 0, 0, t, "full")
	for _, d in { { "up", 0, -1 }, { "down", 0, 1 }, { "left", -1, 0 }, { "right", 1, 0 } } do
		UIKit.chevron(h, d[1] :: string, s * 0.36, t, c, UDim2.new(0.5, (d[2] :: number) * s * 0.38, 0.5, (d[3] :: number) * s * 0.38))
	end
end
DRAW.fov = function(h, s, c)
	local t = thickOf(s)
	bar(h, c, s * 0.7, t, s * 0.02, -s * 0.18, -22)
	bar(h, c, s * 0.7, t, s * 0.02, s * 0.18, 22)
	bar(h, c, s * 0.16, s * 0.16, -s * 0.34, 0, 0, "full")
end
DRAW.blur = function(h, s, c)
	local t = thickOf(s)
	for i, k in { 0.8, 0.56, 0.32 } do
		local b = bar(h, c, s * k, t, s * (0.8 - k) / 2, (i - 2) * s * 0.26)
		b.BackgroundTransparency = (i - 1) * 0.25
	end
end
DRAW.graphics = function(h, s, c)
	bar(h, c, s * 0.4, s * 0.4, -s * 0.12, s * 0.06, 45, 2)
	bar(h, c, s * 0.22, s * 0.22, s * 0.24, -s * 0.22, 45, 2)
end
-- Moon (NIGHT; user: "night is supposed to be a moon emoji"): a solid crescent, a filled disc with
-- an offset disc in the colour behind the icon cut out of it, and a small star in the cut. The
-- cut takes the first ancestor with a visible background (the settings panel); with none found it
-- falls back to a thick ring with its right side faded away.
local function behind(h: Instance): (Color3?, number)
	local p = h.Parent
	while p do
		if p:IsA("GuiObject") and p.BackgroundTransparency < 0.6 then
			return p.BackgroundColor3, p.BackgroundTransparency
		end
		p = p.Parent
	end
	return nil, 1
end
DRAW.moon = function(h, s, c)
	local bg, tr = behind(h)
	if bg then
		bar(h, c, s * 0.76, s * 0.76, -s * 0.04, s * 0.04, 0, "full")
		local cut = frame(h, {
			Name = "MoonCut", BackgroundTransparency = math.min(tr, 0.1), BackgroundColor3 = bg,
			Size = UDim2.fromOffset(s * 0.6, s * 0.6), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, s * 0.2, 0.5, -s * 0.14),
		})
		corner(cut, "full")
		local star = bar(h, c, s * 0.13, s * 0.13, s * 0.3, -s * 0.3, 45, 1)
		star.ZIndex = cut.ZIndex + 1
		return
	end
	local t = thickOf(s)
	local ring = outline(h, c, s * 0.56, s * 0.56, -s * 0.06, s * 0.04, math.max(t + 1, math.floor(s * 0.2)), "full")
	ring.Name = "Moon"
	new("UIGradient", {
		Rotation = -35,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.62, 1), NumberSequenceKeypoint.new(1, 1) }),
	}, ring:FindFirstChildOfClass("UIStroke"))
	bar(h, c, s * 0.14, s * 0.14, s * 0.27, -s * 0.27, 45, 1)
end
-- DAY / NIGHT CYCLE (SETTINGS, 2026-11-20): DayNightBadge's sun (a disc and eight rays, its proportions) up left, the
-- NIGHT row's moon down right.
DRAW.dayCycle = function(h, s, c)
	local k = s * 0.64
	local sun = inner(h, k, -s * 0.17, -s * 0.17)
	bar(sun, c, k * 0.46, k * 0.46, 0, 0, 0, "full")
	rays(sun, c, thickOf(k), 0, 0, { 0, 45, 90, 135, 180, 225, 270, 315 }, k * 0.31, k * 0.47)
	DRAW.moon(inner(h, s * 0.52, s * 0.22, s * 0.22), s * 0.52, c)
end
DRAW.keys = function(h, s, c)
	local t = thickOf(s)
	outline(h, c, s * 0.7, s * 0.6, 0, 0, t, 4)
	bar(h, c, s * 0.3, t, 0, s * 0.12, 0, 1)
end
DRAW.touch = function(h, s, c)
	local t = thickOf(s)
	outline(h, c, s * 0.76, s * 0.76, 0, 0, t, "full")
	bar(h, c, s * 0.3, s * 0.3, 0, 0, 0, "full")
end
-- VIBRATION (controller rumble): a filled gamepad (a wide pill with two round grips) with its D-pad
-- and buttons cut out in the colour behind it (like the moon), and shake marks either side, the
-- outer ones taller. An outlined pad was unreadable at the settings rows' 20-24 px.
DRAW.vibration = function(h, s, c)
	local t = thickOf(s)
	local y = -s * 0.03
	bar(h, c, s * 0.6, s * 0.3, 0, y)
	bar(h, c, s * 0.25, s * 0.25, -s * 0.19, y + s * 0.1)
	bar(h, c, s * 0.25, s * 0.25, s * 0.19, y + s * 0.1)
	local bg, tr = behind(h)
	local k = math.max(1, math.floor(s * 0.06 + 0.5))
	local function hole(w: number, ht: number, x: number, yy: number, round: any)
		local f = frame(h, {
			Name = "PadCut", BackgroundTransparency = if bg then math.min(tr, 0.1) else 0, BackgroundColor3 = bg or UIKit.C.charcoal,
			Size = UDim2.fromOffset(w, ht), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x, 0.5, yy), ZIndex = 2,
		})
		corner(f, round)
	end
	hole(s * 0.15, k, -s * 0.15, y, 1)
	hole(k, s * 0.15, -s * 0.15, y, 1)
	hole(s * 0.075, s * 0.075, s * 0.12, y - s * 0.035, "full")
	hole(s * 0.075, s * 0.075, s * 0.19, y + s * 0.03, "full")
	for _, side in { -1, 1 } do
		bar(h, c, t, s * 0.2, side * s * 0.41, y + s * 0.02)
		bar(h, c, t, s * 0.34, side * s * 0.49, y + s * 0.02)
	end
end

-- Like: a thumbs-up (fist + raised thumb + cuff), the FREE REWARD "LIKE THE GAME" fallback until
-- the art agent's chrome icon id is pasted into ProgressConfig.Icons.like.
DRAW.like = function(h, s, c)
	local t = thickOf(s)
	outline(h, c, s * 0.42, s * 0.4, s * 0.1, s * 0.14, t, math.floor(s * 0.1))
	bar(h, c, s * 0.16, s * 0.46, -s * 0.24, s * 0.12, 0, 3)
	bar(h, c, t * 1.5, s * 0.36, s * 0.0, -s * 0.2, 18)
end

-- An uploaded icon image (ProgressConfig.Icons) wins; otherwise the frame drawing.
-- "crate" uses the Street crate art; "crate_street" / "crate_pro" fall back to the drawn crate.
local ALIAS = { crate = "crate_street" }
function ShopIcons.draw(name: string, parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	if name == "despawnCar" then
		-- DESPAWN (the CALL CAR button while the car is close, 2026-10-23): the same car icon with a
		-- red X badge at its upper right (clear of the word under it on touch), outlined like the
		-- set (#101318); drawn, no upload
		local h = ShopIcons.draw("callCar", parent, size, color, pos)
		h.Name = "Icon_despawnCar"
		local d = math.floor(size * 0.5)
		local badge = frame(h, {
			Name = "XBadge", BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(226, 58, 58),
			Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.floor(size * 0.36), 0.5, -math.floor(size * 0.2)), ZIndex = 3,
		})
		corner(badge, "full")
		stroke(badge, Color3.fromRGB(16, 19, 24), math.max(1.5, size * 0.035))
		local t = math.max(2, math.floor(d * 0.16 + 0.5))
		for _, rot in { 45, -45 } do
			local b = frame(badge, {
				BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(255, 255, 255), Size = UDim2.fromOffset(math.floor(d * 0.58), t),
				AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = rot, ZIndex = 4,
			})
			corner(b, "full")
		end
		return h
	end
	local h = holder(parent, "Icon_" .. name, size, pos)
	local image = ProgressConfig.Icons[name] or ProgressConfig.Icons[ALIAS[name] or ""]
	if type(image) == "string" and image ~= "" then
		UIKit.new("ImageLabel", {
			Name = "Image", BackgroundTransparency = 1, Image = image, ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(1.15, 1.15), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		}, h)
		return h
	end
	if name == "crate_street" or name == "crate_pro" or name == "crate_premium" then -- (crate_premium: 2026-11-06, until its art is uploaded)
		name = "crate"
	end
	local fn = DRAW[name]
	if fn then
		fn(h, size, color)
	end
	return h
end

-- Cash as the dollar ICON + the number (user: "for cash use dollar icon instead of $"): a row
-- with the cash icon (ProgressConfig.Icons.cash, ~1.15x the text size) and the amount with
-- thousands commas; prefix "+" / "-" goes before the icon. Returns the row (AutomaticSize X) and
-- the number label. props go on the row (Position, AnchorPoint, LayoutOrder...).
function ShopIcons.money(parent: Instance?, amount: number, textSize: number, color: Color3, prefix: string?, font: any?, props: any?): (any, any)
	local row = UIKit.frame(parent, { Name = "Money", AutomaticSize = UIKit.X, Size = UDim2.fromOffset(0, math.ceil(textSize * 1.3)) })
	UIKit.list(row, "x", math.max(2, math.floor(textSize * 0.2)), nil, Enum.VerticalAlignment.Center)
	if prefix and prefix ~= "" then
		UIKit.label(row, prefix, textSize, font or UIKit.F.display, color, { Name = "Sign", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 1 })
	end
	local ic = ShopIcons.draw("cash", row, math.floor(textSize * 1.15), color)
	ic.LayoutOrder = 2
	local value = UIKit.label(row, UIKit.commas(math.floor(math.abs(tonumber(amount) or 0) + 0.5)), textSize, font or UIKit.F.display, color, {
		Name = "Value", AutomaticSize = UIKit.X, Size = UDim2.fromScale(0, 1), LayoutOrder = 3,
	})
	if props then
		for k, v in props do
			row[k] = v
		end
	end
	return row, value
end

function ShopIcons.has(name: string): boolean
	return DRAW[name] ~= nil or name == "despawnCar"
end

return ShopIcons
