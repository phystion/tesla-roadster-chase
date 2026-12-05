--!strict
-- MapIcons (heist, MAP): the map's icon set, drawn from frames in the same line language as UI/ShopIcons
-- (the 2026-11-01 quest icons: rounded bars, outlines, triangles cut by a UIGradient; no images, no uploads).
-- Every filled piece carries the "Icon" attribute and every outline's UIStroke "IconStroke", so UIKit.tint /
-- UIKit.style recolour an icon like any other.
--   MapIcons.draw(name, parent, size, color, pos?) -> holder   (a size x size Frame centred on pos, default the
--                                                              middle of parent; unknown names draw a dot)
--   MapIcons.has(name) -> boolean
--   MapIcons.badge(parent, size, name, color, pos?) -> badge   (the map marker look: a disc in `color` with a
--                                                              darker rim and lip, a soft shadow, the icon on it)
--   MapIcons.shade(color, k?) -> Color3                        (a darker shade of a colour: strokes, lips)
--   MapIcons.NAMES                                             (every icon, in sheet order)
-- Pieces are placed and sized in Scale of their holder (so nothing is rounded twice); line weights are whole px.
-- Small sizes drop details that can't show (windows on the towers below 26 px).
-- The quest / mission icons (redrawn 2026-11-06, user: "for the quest icons those need to be improved ... use method
-- used in quest to make them make more sense"): literal pictures from simple shapes, picked from ~40 tries drawn at
-- their real sizes (map badges 17-34 px, MissionHud's 24 px tracker well, the talk offer card's 35-45 px well):
--   people   talk / talkOffer / talkDone = one person with a speech bubble / "!" / a check beside them; boss = The
--            Boss in his suit and tie with a speech bubble
--   heads    bang / bubble = the mark alone ("!" / a speech bubble with dots) for the 3D markers over people's heads
--            (TALK, about 88 px on a billboard), with a rim in a darker shade of their colour
--   goals    token = a cut gem (the courses' cyan gems), ring = the car through a ring, zone = a flag in a ground
--            ring, sky = the car over a cloud, target = a person with a map pin (the person to go to), pin = a map
--            pin (the player's own waypoint)
--   missions m_<id>: each mission's own picture (Missions.Config `icon`)
--   data     (2026-11-23, contract M2) store = a shop you can rob; act_<kind> = a thing to do with the car, by its kind in
--            Shared/Activities (act_trial, act_golf, act_bowl, act_pad, act_updraft, act_orbs), act_labs = ROADSTER
--            LABS: UI/MinimapPOI's badges for the places it makes from the game's data
-- The two police lights (m_getaway, m_escape) keep their red and blue: no Icon attribute, so UIKit.tint leaves them.
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local frame, corner, stroke, new = UIKit.frame, UIKit.corner, UIKit.stroke, UIKit.new

local MapIcons = {}

local SQ2 = math.sqrt(2)
local HALF = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0),
	NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1),
})

local function thickOf(s: number): number
	return math.max(2, math.floor(s * 0.1 + 0.5))
end

local function at(s: number, x: number, y: number): UDim2
	return UDim2.fromScale(0.5 + x / s, 0.5 + y / s)
end

local function sz(s: number, w: number, ht: number): UDim2
	return UDim2.fromScale(w / s, ht / s)
end

local function holder(parent: Instance?, name: string, s: number, pos: UDim2?): any
	return frame(parent, {
		Name = name, Size = UDim2.fromOffset(s, s), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5),
	})
end

-- A filled rounded bar, w x ht, centred on (x, y) (px from the holder's centre, y down), turned rot degrees.
local function bar(h: Instance, s: number, c: Color3, w: number, ht: number, x: number, y: number, rot: number?, round: any?): any
	local b = frame(h, {
		BackgroundTransparency = 0, BackgroundColor3 = c, Size = sz(s, w, ht),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = at(s, x, y), Rotation = rot or 0,
	})
	corner(b, round or "full")
	b:SetAttribute("Icon", true)
	return b
end

-- An outlined box whose OUTER size is w x ht (the stroke sits inside that), centred on (x, y).
local function box(h: Instance, s: number, c: Color3, w: number, ht: number, x: number, y: number, t: number, radius: any?, rot: number?): any
	local f = frame(h, {
		Size = sz(s, math.max(0, w - 2 * t), math.max(0, ht - 2 * t)), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at(s, x, y), Rotation = rot or 0,
	})
	corner(f, radius or 2)
	local st = stroke(f, c, t)
	st:SetAttribute("IconStroke", true)
	return f, st
end

-- A smaller icon inside this one: DRAW.x(inner(h, s, k, x, y), k, c).
local function inner(h: Instance, s: number, k: number, x: number, y: number, rot: number?): any
	return frame(h, { Size = sz(s, k, k), AnchorPoint = Vector2.new(0.5, 0.5), Position = at(s, x, y), Rotation = rot or 0 })
end

-- A bar from one point to another (round ends overlap a little, so joints close).
local function line(h: Instance, s: number, c: Color3, t: number, x0: number, y0: number, x1: number, y1: number): any
	local dx, dy = x1 - x0, y1 - y0
	return bar(h, s, c, math.sqrt(dx * dx + dy * dy) + t * 0.6, t, (x0 + x1) / 2, (y0 + y1) / 2, math.deg(math.atan2(dy, dx)))
end

-- Bars going out from (cx, cy), r0 to r1 away, at these angles (degrees; 0 = right, -90 = up).
local function rays(h: Instance, s: number, c: Color3, t: number, cx: number, cy: number, angles: { number }, r0: number, r1: number)
	for _, a in angles do
		local ca, sa = math.cos(math.rad(a)), math.sin(math.rad(a))
		line(h, s, c, t, cx + ca * r0, cy + sa * r0, cx + ca * r1, cy + sa * r1)
	end
end

-- A filled isosceles right triangle: base w wide, the middle of its base on (x, y), its point dir degrees
-- clockwise from straight up (a square on its corner with one half cut away by a UIGradient).
local function tri(h: Instance, s: number, c: Color3, w: number, x: number, y: number, dir: number?): any
	local d = w / SQ2
	local f = bar(h, s, c, d, d, x, y, 45 + (dir or 0), 0)
	new("UIGradient", { Rotation = 45, Transparency = HALF }, f)
	return f
end

-- A filled right triangle: a w x ht box (centred on (x, y)) cut along a diagonal; keep = the corner that stays
-- whole: "bl" / "br" / "tl" / "tr". A UIGradient cuts square to its direction in PIXELS, through the box's middle,
-- and keeps the half behind that direction: so the direction is the diagonal's normal, away from the kept corner
-- (a fixed 45 degrees only cuts a square corner to corner; measured on a 40 x 100 box).
local KEEP = { br = { 1, 1 }, bl = { -1, 1 }, tr = { 1, -1 }, tl = { -1, -1 } }
local function rtri(h: Instance, s: number, c: Color3, w: number, ht: number, x: number, y: number, keep: string, rot: number?): any
	local f = bar(h, s, c, w, ht, x, y, rot or 0, 0)
	local k = KEEP[keep]
	new("UIGradient", { Rotation = math.deg(math.atan2(-k[2] * w, -k[1] * ht)), Transparency = HALF }, f)
	return f
end

-- A narrow spike: base w wide with its middle on (x, y), len long, pointing ang degrees clockwise from up (two
-- right triangles back to back).
local function spike(h: Instance, s: number, c: Color3, x: number, y: number, len: number, w: number, ang: number)
	local a = math.rad(ang)
	local ca, sa = math.cos(a), math.sin(a)
	for _, side in { -1, 1 } do
		local lx, ly = side * w / 4, -len / 2
		rtri(h, s, c, w / 2, len, x + lx * ca - ly * sa, y + lx * sa + ly * ca, if side < 0 then "br" else "bl", ang)
	end
end

-- A five-point star of outer radius r centred on (x, y) (spikes 0.65 r wide at the middle: the classic star's
-- inner points at 0.38 r).
local function star(h: Instance, s: number, c: Color3, x: number, y: number, r: number)
	for i = 0, 4 do
		spike(h, s, c, x, y, r, r * 0.65, i * 72)
	end
end

-- A ring of outer diameter d with half of it cut away: rot 90 keeps the top half (an arch), -90 the bottom.
local function arc(h: Instance, s: number, c: Color3, d: number, x: number, y: number, t: number, rot: number): any
	local f, st = box(h, s, c, d, d, x, y, t, "full")
	new("UIGradient", { Rotation = rot, Transparency = HALF }, st)
	return f
end

-- A low coupe from the side, cabin bubble and two wheels; facing -1 = the other way.
local function coupe(h: Instance, s: number, c: Color3, facing: number?)
	local t = thickOf(s)
	local f = facing or 1
	bar(h, s, c, s * 0.86, s * 0.2, 0, s * 0.06, 0, 3)
	box(h, s, c, s * 0.42 + 2 * t, s * 0.24 + 2 * t, -s * 0.04 * f, -s * 0.1, t, 6)
	bar(h, s, c, s * 0.2, s * 0.2, -s * 0.24, s * 0.2)
	bar(h, s, c, s * 0.2, s * 0.2, s * 0.24, s * 0.2)
end

-- Ring + centre mark icons (token, target, clock): even sizes in whole screen pixels for every piece, so
-- their centres land on the same pixel (UI/ShopIcons' coin fix: each frame edge rounds on its own).
local function snapEven(h: any, s: number, pieces: { { any } })
	local function snap()
		local abs = h.AbsoluteSize.X
		if abs <= 0 then
			return
		end
		local function even(v: number): number
			return math.max(2, math.round(v * abs / s / 2) * 2) / abs
		end
		for _, p in pieces do
			p[1].Size = UDim2.fromScale(even(p[2]), even(p[3]))
		end
	end
	h:GetPropertyChangedSignal("AbsoluteSize"):Connect(snap)
	snap()
end

local DRAW: { [string]: (any, number, Color3) -> () } = {}

-- Districts --------------------------------------------------------------------------------------------------

-- Home: a house, a pitched roof wider than the walls, a door in the middle.
DRAW.home = function(h, s, c)
	local t = thickOf(s)
	tri(h, s, c, s * 0.94, 0, -s * 0.05, 0)
	box(h, s, c, s * 0.62, s * 0.5, 0, s * 0.2, t, 1)
	bar(h, s, c, s * 0.18, s * 0.28, 0, s * 0.31, 0, 1)
end

-- Garage (the tuning shop): a garage with a pitched roof and a roll-up door.
DRAW.garage = function(h, s, c)
	local t = thickOf(s)
	line(h, s, c, t, -s * 0.46, -s * 0.1, 0, -s * 0.42)
	line(h, s, c, t, 0, -s * 0.42, s * 0.46, -s * 0.1)
	bar(h, s, c, t, s * 0.54, -s * 0.36, s * 0.17, 0, 1)
	bar(h, s, c, t, s * 0.54, s * 0.36, s * 0.17, 0, 1)
	for i = 0, 2 do
		bar(h, s, c, s * 0.5, t, 0, s * (0.06 + i * 0.15), 0, 1)
	end
end

-- Bank (the walk-in bank in Downtown; 2026-11-21): a small temple front, a low pediment (two right triangles back to
-- back) over a beam, columns (3; 4 from 22 px), on a base (a wider step under it from 20 px).
DRAW.bank = function(h, s, c)
	local t = thickOf(s)
	local pw, ph = s * 0.45, s * 0.2 -- each half of the pediment
	rtri(h, s, c, pw, ph, -pw / 2, -s * 0.32, "br")
	rtri(h, s, c, pw, ph, pw / 2, -s * 0.32, "bl")
	bar(h, s, c, s * 0.86, t, 0, -s * 0.2, 0, 1)
	local cols = if s >= 22 then { -0.3, -0.1, 0.1, 0.3 } else { -0.27, 0, 0.27 }
	for _, x in cols do
		bar(h, s, c, t, s * 0.36, s * x, s * 0.05, 0, 1)
	end
	bar(h, s, c, s * 0.8, t, 0, s * 0.28, 0, 1)
	if s >= 20 then
		bar(h, s, c, s * 0.96, t, 0, s * 0.4, 0, 1)
	end
end
-- Windows in a building whose outer box is w x ht at (x, y): cols x rows small squares in the space inside the
-- outline (only from 26 px: smaller, they would blur into the outline).
local function windows(h: Instance, s: number, c: Color3, t: number, w: number, ht: number, x: number, y: number, cols: number, rows: number)
	if s < 26 then
		return
	end
	local iw, ih = w - 2 * t, ht - 2 * t
	local gx, gy = iw / (cols * 2 + 1), ih / (rows * 2 + 1)
	local ws = math.min(gx, gy) * 1.15
	for i = 1, cols do
		for j = 1, rows do
			bar(h, s, c, ws, ws, x - iw / 2 + gx * (2 * i - 0.5), y - ih / 2 + gy * (2 * j - 0.5), 0, 0)
		end
	end
end

-- Downtown: two boxy blocks of different heights on a street line, a grid of windows in each (from 26 px).
DRAW.downtown = function(h, s, c)
	local t = thickOf(s)
	local base = s * 0.42
	local function block(x: number, w: number, ht: number, cols: number, rows: number)
		local y = base - ht / 2
		box(h, s, c, w, ht, x, y, t, 1)
		windows(h, s, c, t, w, ht, x, y, cols, rows)
	end
	block(-s * 0.2, s * 0.44, s * 0.84, 2, 4)
	block(s * 0.25, s * 0.38, s * 0.54, 2, 2)
	bar(h, s, c, s * 0.98, t, 0, base, 0, 1)
end

-- Uptown: two tall glass towers, the taller with a needle on top; floor bands from 26 px.
DRAW.uptown = function(h, s, c)
	local t = thickOf(s)
	local base = s * 0.44
	local function tower(x: number, w: number, ht: number)
		box(h, s, c, w, ht, x, base - ht / 2, t, 1)
		if s >= 26 then
			local n = math.max(2, math.floor(ht / (s * 0.17)))
			for i = 1, n do
				bar(h, s, c, w - 2 * t - s * 0.08, math.max(1, t - 1), x, base - ht + t + (ht - 2 * t) * i / (n + 1), 0, 0)
			end
		end
	end
	tower(-s * 0.2, s * 0.36, s * 0.76)
	tower(s * 0.25, s * 0.32, s * 0.56)
	bar(h, s, c, t, s * 0.18, -s * 0.2, base - s * 0.76 - s * 0.07, 0, 1)
	bar(h, s, c, s * 0.98, t, 0, base, 0, 1)
end

-- Stunt Park: a kicker ramp with a car flying off it.
DRAW.stuntpark = function(h, s, c)
	local t = thickOf(s)
	local gy = s * 0.42
	bar(h, s, c, s * 0.96, t, 0, gy, 0, 1)
	-- the ramp: a right triangle rising to the right
	local rw, rh = s * 0.44, s * 0.3
	rtri(h, s, c, rw, rh, -s * 0.24, gy - rh / 2, "br")
	local k = s * 0.66
	coupe(inner(h, s, k, s * 0.2, -s * 0.2, -24), k, c)
	line(h, s, c, math.max(1, t - 1), -s * 0.12, -s * 0.18, -s * 0.3, -s * 0.12)
	line(h, s, c, math.max(1, t - 1), -s * 0.08, -s * 0.32, -s * 0.24, -s * 0.28)
end

-- Industrial: a factory with a saw-tooth roof, a chimney and two puffs of smoke.
DRAW.industrial = function(h, s, c)
	local t = thickOf(s)
	local gy = s * 0.42
	box(h, s, c, s * 0.7, s * 0.34, -s * 0.08, gy - s * 0.17, t, 1)
	for i = 0, 2 do
		local x0 = -s * 0.43 + i * s * 0.22
		line(h, s, c, t, x0, gy - s * 0.33, x0 + s * 0.2, gy - s * 0.5)
		line(h, s, c, t, x0 + s * 0.2, gy - s * 0.5, x0 + s * 0.2, gy - s * 0.33)
	end
	bar(h, s, c, s * 0.14, s * 0.62, s * 0.36, gy - s * 0.31, 0, 1)
	bar(h, s, c, s * 0.16, s * 0.16, s * 0.3, -s * 0.36, 0, "full")
	bar(h, s, c, s * 0.12, s * 0.12, s * 0.14, -s * 0.44, 0, "full")
end

-- Coast: a sailboat on the waves.
DRAW.coast = function(h, s, c)
	local t = thickOf(s)
	local mx = -s * 0.04
	-- main sail right of the mast, jib left of it (right triangles against the mast)
	rtri(h, s, c, s * 0.36, s * 0.5, mx + t / 2 + s * 0.02 + s * 0.18, -s * 0.2, "bl")
	rtri(h, s, c, s * 0.24, s * 0.36, mx - t / 2 - s * 0.03 - s * 0.12, -s * 0.12, "br")
	bar(h, s, c, t, s * 0.62, mx, -s * 0.17, 0, 1)
	-- hull: the lower half of a wide pill
	local hull = bar(h, s, c, s * 0.84, s * 0.34, 0, s * 0.11, 0, "full")
	new("UIGradient", { Rotation = -90, Transparency = HALF }, hull)
	-- waves
	for i = -1, 1 do
		arc(h, s, c, s * 0.34, i * s * 0.32, s * 0.32, math.max(1, t - 1), -90)
	end
end
-- Forest: a big fir and a small one beside it.
local function fir(h: any, s: number, c: Color3, x: number, k: number)
	local t = thickOf(s)
	bar(h, s, c, t + 1, s * 0.2 * k, x, s * 0.39 - (1 - k) * s * 0.0, 0, 1)
	tri(h, s, c, s * 0.56 * k, x, s * 0.39 - s * 0.53 * k, 0)
	tri(h, s, c, s * 0.76 * k, x, s * 0.39 - s * 0.32 * k, 0)
	tri(h, s, c, s * 0.96 * k, x, s * 0.39 - s * 0.08 * k, 0)
end
DRAW.forest = function(h, s, c)
	fir(h, s, c, s * 0.25, 0.62)
	fir(h, s, c, -s * 0.12, 0.92)
end

-- Venue: a star over a stage with a step.
DRAW.venue = function(h, s, c)
	local t = thickOf(s)
	bar(h, s, c, s * 0.94, s * 0.14, 0, s * 0.4, 0, 2)
	bar(h, s, c, s * 0.62, s * 0.1 + t * 0.5, 0, s * 0.29, 0, 1)
	star(h, s, c, 0, -s * 0.1, s * 0.38)
end
-- Suburbs: a row of two little houses and a fence between.
DRAW.suburbs = function(h, s, c)
	local t = thickOf(s)
	local gy = s * 0.4
	for _, x in { -s * 0.24, s * 0.24 } do
		tri(h, s, c, s * 0.46, x, gy - s * 0.3, 0)
		box(h, s, c, s * 0.32, s * 0.32, x, gy - s * 0.16, t, 1)
	end
	bar(h, s, c, s * 0.96, t, 0, gy, 0, 1)
end

-- Small marks (the map's title, the re-centre button, a clock, a check) ---------------------------------------

-- Clock: a ring with two hands.
DRAW.clock = function(h, s, c)
	local t = thickOf(s)
	local ring = box(h, s, c, s * 0.84, s * 0.84, 0, 0, t, "full")
	local hub = bar(h, s, c, t, t, 0, 0, 0, "full")
	bar(h, s, c, t, s * 0.26, 0, -s * 0.12, 0, "full")
	bar(h, s, c, s * 0.2, t, s * 0.09, 0, 0, "full")
	snapEven(h, s, { { ring, s * 0.84 - 2 * t, s * 0.84 - 2 * t }, { hub, t, t } })
end

-- Check mark.
DRAW.check = function(h, s, c)
	local t = thickOf(s) + 1
	bar(h, s, c, s * 0.32, t, -s * 0.16, s * 0.1, 45)
	bar(h, s, c, s * 0.62, t, s * 0.1, -s * 0.02, -50)
end

-- Map (the full map's title): a folded map, three panels, a pin on it.
DRAW.map = function(h, s, c)
	local t = thickOf(s)
	box(h, s, c, s * 0.9, s * 0.7, 0, s * 0.08, t, 2)
	bar(h, s, c, t, s * 0.7, -s * 0.15, s * 0.08, 0, 0)
	bar(h, s, c, t, s * 0.7, s * 0.15, s * 0.08, 0, 0)
	local pin = s * 0.3
	bar(h, s, c, pin, pin, s * 0.02, -s * 0.24, 0, "full")
	tri(h, s, c, pin * 0.86, s * 0.02, -s * 0.24 + pin * 0.3, 180)
end

-- Nav (re-centre on you): a navigation arrowhead.
DRAW.nav = function(h, s, c)
	spike(h, s, c, 0, s * 0.38, s * 0.84, s * 0.7, 0)
end

-- Quest pieces (2026-11-06: the quest / mission icons redrawn like the QUESTS panel's: literal pictures) ----------

-- The top half of a pill w wide (what shows is ht tall, its middle on (x, y)): round on top, flat below.
local function dome(h: any, s: number, c: Color3, w: number, ht: number, x: number, y: number): any
	local f = bar(h, s, c, w, ht * 2, x, y + ht / 2, 0, "full")
	new("UIGradient", { Rotation = 90, Transparency = HALF }, f)
	return f
end

-- A trapezoid standing upright: wb wide at its bottom yb, wt wide at its top yt (yt above yb), its middle on x.
local function trap(h: any, s: number, c: Color3, x: number, yb: number, wb: number, yt: number, wt: number)
	local ht, cy = yb - yt, (yb + yt) / 2
	local core = math.min(wb, wt)
	bar(h, s, c, core, ht, x, cy, 0, 0)
	local d = math.abs(wb - wt) / 2
	if d > 0.05 then
		local l, r = if wb > wt then "br" else "tr", if wb > wt then "bl" else "tl"
		rtri(h, s, c, d + 0.5, ht, x - core / 2 - d / 2 + 0.25, cy, l)
		rtri(h, s, c, d + 0.5, ht, x + core / 2 + d / 2 - 0.25, cy, r)
	end
end

-- Part of a ring of diameter d: the share keep of its width, from the side rot starts at (UIGradient on the
-- stroke: rot 0 keeps the left part, 180 the right, 90 the top, -90 the bottom).
local function arcPart(h: any, s: number, c: Color3, d: number, x: number, y: number, t: number, rot: number, keep: number): any
	local f, st = box(h, s, c, d, d, x, y, t, "full")
	new("UIGradient", {
		Rotation = rot,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(keep, 0),
			NumberSequenceKeypoint.new(math.min(0.999, keep + 0.001), 1), NumberSequenceKeypoint.new(1, 1),
		}),
	}, st)
	return f
end

-- An outlined box with square corners (its stroke's joins mitred: a thick stroke on a narrow box would otherwise
-- round it into a pill).
local function sbox(h: any, s: number, c: Color3, w: number, ht: number, x: number, y: number, t: number): any
	local f, st = box(h, s, c, w, ht, x, y, t, 0)
	st.LineJoinMode = Enum.LineJoinMode.Miter
	return f, st
end

-- A dashed curve from (x0, y0) to (x1, y1) bending toward (cx, cy): n dashes, equal gaps between them.
local function dashes(h: any, s: number, c: Color3, t: number, x0: number, y0: number, cx: number, cy: number, x1: number, y1: number, n: number)
	local function at(u: number): (number, number)
		local a, b, d = (1 - u) ^ 2, 2 * (1 - u) * u, u ^ 2
		return a * x0 + b * cx + d * x1, a * y0 + b * cy + d * y1
	end
	local seg = 1 / (2 * n - 1)
	for i = 0, n - 1 do
		local ax, ay = at(2 * i * seg)
		local bx, by = at((2 * i + 1) * seg)
		line(h, s, c, t, ax, ay, bx, by)
	end
end

-- Diagonal stripes leaning right in a w x ht box at (x, y), cut off at the box's edges (a clipping frame: none of
-- its pieces is turned, so the clip works): n stripes, each half filled.
local function stripes(h: any, s: number, c: Color3, w: number, ht: number, x: number, y: number, n: number)
	local clip = frame(h, { Size = sz(s, w, ht), AnchorPoint = Vector2.new(0.5, 0.5), Position = at(s, x, y), ClipsDescendants = true })
	local period = w / n
	local lean = math.min(ht * 0.75, period * 0.45)
	local p = period * 0.55
	local function piece(px: number, pw: number, keep: string?)
		if pw <= 0 then
			return
		end
		local f = frame(clip, {
			BackgroundTransparency = 0, BackgroundColor3 = c, Size = UDim2.fromScale(pw / w, 1), Position = UDim2.fromScale(px / w, 0),
		})
		f:SetAttribute("Icon", true)
		if keep then
			local k = KEEP[keep]
			new("UIGradient", { Rotation = math.deg(math.atan2(-k[2] * pw, -k[1] * ht)), Transparency = HALF }, f)
		end
	end
	local a = -lean - period * 0.25
	while a < w do
		piece(a, lean + 0.4, "br")
		piece(a + lean, p - lean, nil)
		piece(a + p - 0.4, lean + 0.4, "tl")
		a += period
	end
	return clip
end

-- A cut gem w wide centred on (x, y) (0.8 w tall): a flat-topped crown over a pointed pavilion (a girdle line between
-- them from 24 px).
local function gem(h: any, s: number, c: Color3, w: number, x: number, y: number)
	local top, girdle, point = y - w * 0.4, y - w * 0.14, y + w * 0.4
	local tw = w * 0.52
	local gap = if s >= 24 then math.max(1, math.floor(w * 0.05 + 0.5)) else 0
	local ch = girdle - top - gap / 2
	bar(h, s, c, tw, ch, x, top + ch / 2, 0, 0)
	local sw = (w - tw) / 2
	rtri(h, s, c, sw + 0.5, ch, x - tw / 2 - sw / 2 + 0.25, top + ch / 2, "br")
	rtri(h, s, c, sw + 0.5, ch, x + tw / 2 + sw / 2 - 0.25, top + ch / 2, "bl")
	spike(h, s, c, x, girdle + gap / 2, point - girdle - gap / 2, w, 180)
end

-- A cloud w wide centred on (x, y) (0.6 w tall): a flat base under three round tops.
local function cloud(h: any, s: number, c: Color3, w: number, x: number, y: number)
	bar(h, s, c, w, w * 0.34, x, y + w * 0.13, 0, "full")
	bar(h, s, c, w * 0.5, w * 0.5, x + w * 0.05, y - w * 0.05, 0, "full")
	bar(h, s, c, w * 0.36, w * 0.36, x - w * 0.23, y + w * 0.04, 0, "full")
	bar(h, s, c, w * 0.3, w * 0.3, x + w * 0.29, y + w * 0.07, 0, "full")
end

-- A person from the chest up, k tall, centred on (x, y): a round head over round shoulders, a gap between them.
local function person(h: any, s: number, c: Color3, k: number, x: number, y: number)
	local hd = k * 0.42
	local top = y - k / 2
	bar(h, s, c, hd, hd, x, top + hd / 2, 0, "full")
	local sTop = top + hd + math.max(1, k * 0.07)
	local ht = y + k / 2 - sTop
	dome(h, s, c, k * 0.92, ht, x, sTop + ht / 2)
end

-- A man in a suit and tie from the chest up (The Boss), k tall, centred on (x, y): a round head; the jacket's two
-- halves, round at the shoulders, square at the collar, sloping in to a V; the shirt's gap down the middle with the
-- tie in it (a knot and a long pointed blade).
local function suit(h: any, s: number, c: Color3, k: number, x: number, y: number)
	local hd = k * 0.4
	local top = y - k / 2
	bar(h, s, c, hd, hd, x, top + hd / 2, 0, "full")
	local sTop = top + hd + math.max(1, k * 0.06)
	local bottom = y + k / 2
	local ht = bottom - sTop
	local W = k * 0.47 -- half the shoulders' width
	local n = k * 0.16 -- half the collar's width (the V's top)
	local g = math.max(1.5, k * 0.075) -- half the shirt's gap under the V
	local r = math.min(W - n, ht) * 0.62 -- the shoulder's roundness
	local vy = sTop + ht * 0.5 -- the V's point
	for _, side in { -1, 1 } do
		bar(h, s, c, r * 2, r * 2, x + side * (W - r), sTop + r, 0, "full")
		if W - r > n then
			bar(h, s, c, W - r - n + 0.5, r + 0.5, x + side * (n + (W - r - n) / 2), sTop + r / 2 + 0.25, 0, 0)
		end
		bar(h, s, c, W - n, bottom - sTop - r + 0.5, x + side * (n + (W - n) / 2), sTop + r + (bottom - sTop - r) / 2 - 0.25, 0, 0)
		rtri(h, s, c, n - g + 0.5, vy - sTop, x + side * (g + (n - g) / 2 + 0.25), sTop + (vy - sTop) / 2, if side < 0 then "bl" else "br")
		bar(h, s, c, n - g + 0.5, bottom - vy + 0.5, x + side * (g + (n - g) / 2 + 0.25), vy + (bottom - vy) / 2 - 0.25, 0, 0)
	end
	local tw = math.max(1, g * 2 - 2)
	bar(h, s, c, math.min(n * 2 - 2, tw * 1.5), math.max(1, tw * 0.9), x, sTop + tw * 0.45, 0, 1)
	local b0, b1 = sTop + tw * 0.9 + math.max(1, tw * 0.3), bottom - k * 0.03
	if b1 - b0 > 2 then
		local wide = b0 + (b1 - b0) * 0.75
		spike(h, s, c, x, wide, wide - b0, tw, 0)
		spike(h, s, c, x, wide, b1 - wide, tw, 180)
	end
end

-- An exclamation mark len tall centred on (x, y): a bar over a dot, w wide.
local function bang(h: any, s: number, c: Color3, x: number, y: number, len: number, w: number)
	bar(h, s, c, w, len * 0.66, x, y - len * 0.17, 0, "full")
	bar(h, s, c, w, w, x, y + len / 2 - w / 2, 0, "full")
end

-- A check mark w wide centred on (x, y).
local function tick(h: any, s: number, c: Color3, t: number, x: number, y: number, w: number)
	line(h, s, c, t, x - w * 0.5, y + w * 0.02, x - w * 0.14, y + w * 0.36)
	line(h, s, c, t, x - w * 0.14, y + w * 0.36, x + w * 0.5, y - w * 0.32)
end

-- A small speech bubble w wide centred on (x, y), its tail down to the lower left: filled, or from 30 px an
-- outline with three dots.
local function chat(h: any, s: number, c: Color3, w: number, x: number, y: number)
	local ht = w * 0.72
	local radius = math.max(2, math.floor(ht * 0.42))
	if s >= 30 then
		local t = math.max(2, thickOf(s) - 1)
		box(h, s, c, w, ht, x, y, t, radius)
		local d = math.max(2, w * 0.13)
		for i = -1, 1 do
			bar(h, s, c, d, d, x + i * w * 0.24, y, 0, "full")
		end
	else
		bar(h, s, c, w, ht, x, y, 0, radius)
	end
	tri(h, s, c, w * 0.4, x - w * 0.2, y + ht / 2 - (if s >= 30 then math.max(1, thickOf(s) - 1) * 0.8 else 0.5), 210)
end

-- A map pin k tall centred on (x, y): a ring with a dot in it over a point.
local function pin(h: any, s: number, c: Color3, k: number, x: number, y: number)
	local t = thickOf(s)
	local d = k * 0.68
	local cy = y - k / 2 + d / 2
	box(h, s, c, d, d, x, cy, t, "full")
	local ty = cy + d * 0.28
	spike(h, s, c, x, ty, y + k / 2 - ty, d * 0.62, 180)
	if d - 2 * t >= 4 then
		bar(h, s, c, d * 0.28, d * 0.28, x, cy, 0, "full")
	end
end

-- A traffic cone k tall standing on (x, yb): a wide base plate, the pointed body cut by its stripe (a gap).
local function cone(h: any, s: number, c: Color3, k: number, x: number, yb: number)
	local base = math.max(2, k * 0.12)
	bar(h, s, c, k * 0.74, base, x, yb - base / 2, 0, 1)
	local y0, y1 = yb - base + 0.5, yb - k
	local bw = k * 0.5
	local function wAt(y: number): number
		return bw * (y - y1) / (y0 - y1)
	end
	local gh = math.max(1, k * 0.09)
	local g1 = y0 - (y0 - y1) * 0.36
	local g0 = g1 - gh
	trap(h, s, c, x, y0, bw, g1, wAt(g1))
	spike(h, s, c, x, g0, g0 - y1, wAt(g0), 0)
end

-- A police car (ShopIcons'): the coupe with a red and a blue light on its roof (no Icon attribute: UIKit.tint leaves
-- them their colours).
local LIGHT_RED, LIGHT_BLUE = Color3.fromRGB(255, 72, 72), Color3.fromRGB(90, 170, 255)
local function policeCar(h: any, s: number, c: Color3)
	coupe(h, s, c)
	local tall, w = math.max(3, s * 0.15), s * 0.42
	local y = -s * 0.22 - thickOf(s) * 0.3 - tall * 0.5
	bar(h, s, LIGHT_RED, w / 2, tall, -s * 0.04 - w / 4, y, 0, 1):SetAttribute("Icon", nil)
	bar(h, s, LIGHT_BLUE, w / 2, tall, -s * 0.04 + w / 4, y, 0, 1):SetAttribute("Icon", nil)
end

-- Speed lines behind something: n bars ending at x, spread around y.
local function speedLines(h: any, s: number, c: Color3, t: number, x: number, y: number, len: number, spread: number, n: number)
	for i = 1, n do
		local f = (i - (n + 1) / 2) / math.max(1, n - 1)
		local l = len * (1 - math.abs(f) * 0.5)
		bar(h, s, c, l, t, x - l / 2, y + f * spread, 0, "full")
	end
end

-- A flame k tall centred on (x, y): a big tongue and a small one beside it, round at the bottom, pointed on top
-- (two drops upside down, joined at their round ends).
local function fire(h: any, s: number, c: Color3, k: number, x: number, y: number)
	local d1 = k * 0.56
	bar(h, s, c, d1, d1, x + k * 0.07, y + k * 0.22, 0, "full")
	spike(h, s, c, x + k * 0.07, y + k * 0.22, k * 0.72, d1, 0)
	local d2 = k * 0.38
	bar(h, s, c, d2, d2, x - k * 0.17, y + k * 0.31, 0, "full")
	spike(h, s, c, x - k * 0.17, y + k * 0.31, k * 0.44, d2, -14)
end

-- Nudges a whole drawing by (dx, dy) so its ink sits in the middle of its box (measured on the 72 px sheet:
-- the bounding box of what is drawn, against the box's centre): draw into the frame this returns, at the same size.
local function shift(h: any, s: number, dx: number, dy: number): any
	return inner(h, s, s, dx, dy)
end

-- People (the person markers: MISSION's MapMarkers "npc_<id>", in the person's own colour) ----------------------
-- Every person marker is the same person (a round head over round shoulders) with what they have for you beside
-- them, so they read at the minimap's 17-27 px badges: someone to talk to, a mission for you, all done.

-- Someone to talk to: a person with a speech bubble.
DRAW.talk = function(h, s, c)
	h = shift(h, s, 0, -s * 0.036)
	person(h, s, c, s * 0.78, -s * 0.15, s * 0.11)
	chat(h, s, c, s * 0.44, s * 0.27, -s * 0.27)
end

-- Has a mission for you: a person with an exclamation mark.
DRAW.talkOffer = function(h, s, c)
	h = shift(h, s, s * 0.04, 0)
	person(h, s, c, s * 0.78, -s * 0.16, s * 0.11)
	bang(h, s, c, s * 0.33, -s * 0.06, s * 0.82, math.max(2, s * 0.15))
end

-- All done with this person: a person with a check.
DRAW.talkDone = function(h, s, c)
	h = shift(h, s, 0, -s * 0.04)
	person(h, s, c, s * 0.78, -s * 0.15, s * 0.11)
	tick(h, s, c, math.max(2, thickOf(s)), s * 0.28, -s * 0.24, s * 0.42)
end

-- The Boss (the Roadster's inventor), still someone to talk to: the man in his suit and tie, a speech bubble beside
-- him.
DRAW.boss = function(h, s, c)
	h = shift(h, s, 0, -s * 0.036)
	suit(h, s, c, s * 0.78, -s * 0.15, s * 0.11)
	chat(h, s, c, s * 0.44, s * 0.27, -s * 0.27)
end

-- Head marks (the 3D markers over people's heads: TALK draws them at about 88 px on a billboard) ------------------
-- No person in them (the person is right under them): just the mark, in the person's colour, with a rim all round in
-- a darker shade of it so it reads over a bright sky and a dark street alike. The rim is drawn first, as the same
-- pieces grown by its width, into its own frame whose pieces carry no Icon attribute (UIKit.tint leaves the rim).

-- The rim's width and colour for a mark of size s in colour c.
local function rimOf(s: number, c: Color3): (number, Color3)
	return math.max(1, math.floor(s * 0.05 + 0.5)), Color3.new(c.R * 0.38, c.G * 0.38, c.B * 0.38)
end

-- Draws shape(frame, colour, grow) twice: grown by the rim's width in the rim's colour (behind), then as it is.
local function rimmed(h: any, s: number, c: Color3, shape: (any, Color3, number) -> ()): Color3
	local o, rim = rimOf(s, c)
	local back = inner(h, s, s, 0, 0)
	back.Name = "Rim"
	shape(back, rim, o)
	for _, d in back:GetDescendants() do
		d:SetAttribute("Icon", nil)
	end
	shape(h, c, 0)
	return rim
end

-- Bang (a person who has a mission for you): a bold exclamation mark, the bar tapering down to a round end, the dot
-- under it.
DRAW.bang = function(h, s, c)
	rimmed(h, s, c, function(f, col, g)
		local wt, wb = s * 0.3, s * 0.19
		local yt, yb = -s * 0.45 + wt / 2, s * 0.13 - wb / 2 -- the round ends' centres
		bar(f, s, col, wt + 2 * g, wt + 2 * g, 0, yt, 0, "full")
		trap(f, s, col, 0, yb, wb + 2 * g, yt, wt + 2 * g)
		bar(f, s, col, wb + 2 * g, wb + 2 * g, 0, yb, 0, "full")
		local d = s * 0.27
		bar(f, s, col, d + 2 * g, d + 2 * g, 0, s * 0.45 - d / 2, 0, "full")
	end)
end

-- Bubble (someone to talk to): a speech bubble with its tail down to the lower left, three dots in it (in the rim's
-- colour; from 16 px).
DRAW.bubble = function(h, s, c)
	local w, ht = s * 0.92, s * 0.64
	local cy = -s * 0.05
	local radius = math.floor(ht * 0.46)
	local rim = rimmed(h, s, c, function(f, col, g)
		bar(f, s, col, w + 2 * g, ht + 2 * g, 0, cy, 0, radius + g)
		tri(f, s, col, s * 0.34 + 2.4 * g, -s * 0.17, cy + ht / 2 - s * 0.06, 200)
	end)
	if s >= 16 then
		local d = math.max(2, s * 0.13)
		for i = -1, 1 do
			bar(h, s, rim, d, d, i * s * 0.23, cy, 0, "full"):SetAttribute("Icon", nil)
		end
	end
end

-- Objectives (MISSION's course markers and the active objective "target") -------------------------------------

-- Token: a cut gem (a course's tokens are cyan gems).
DRAW.token = function(h, s, c)
	gem(h, s, c, s * 0.86, 0, 0)
end

-- Ring: the car flying through a ring, speed lines behind it.
DRAW.ring = function(h, s, c)
	local t = thickOf(s)
	box(h, s, c, s * 0.9, s * 0.9, 0, 0, t, "full")
	local k = s * 0.5
	coupe(inner(h, s, k, s * 0.06, s * 0.04), k, c)
	speedLines(h, s, c, math.max(1, t - 1), -s * 0.2, s * 0.02, s * 0.16, s * 0.14, 2)
end

-- Zone (reach a place): a flag planted in a ring on the ground.
DRAW.zone = function(h, s, c)
	local t = thickOf(s)
	local px = -s * 0.16
	box(h, s, c, s * 0.7, s * 0.24, px + s * 0.12, s * 0.35, math.max(1, t - 1), "full")
	bar(h, s, c, t, s * 0.8, px, -s * 0.06, 0, 1)
	spike(h, s, c, px + t / 2, -s * 0.26, s * 0.52, s * 0.4, 90)
end

-- Sky (a course up in the sky): the car up over a cloud.
DRAW.sky = function(h, s, c)
	cloud(h, s, c, s * 0.96, 0, s * 0.22)
	local k = s * 0.56
	coupe(inner(h, s, k, -s * 0.02, -s * 0.3), k, c)
end

-- Target (the person a talk mission sends you to): a person with a map pin beside them.
DRAW.target = function(h, s, c)
	h = shift(h, s, s * 0.02, 0)
	person(h, s, c, s * 0.78, -s * 0.15, s * 0.11)
	pin(h, s, c, s * 0.5, s * 0.29, -s * 0.22)
end

-- Pin (the player's own pin on the map: MapMarkers' waypoint): a map pin.
DRAW.pin = function(h, s, c)
	pin(h, s, c, s * 0.94, 0, 0)
end

-- Missions (each mission's own picture: MissionHud's tracker and the talk offer card) ----------------------------

-- First Flight: the Roadster lifting off on its jets, a token above it.
DRAW.m_firstflight = function(h, s, c)
	local k, cx, cy = s * 0.78, -s * 0.06, -s * 0.06
	coupe(inner(h, s, k, cx, cy), k, c)
	local wb = cy + k * 0.3
	bar(h, s, c, s * 0.24, s * 0.24, cx, wb + s * 0.06, 0, "full")
	spike(h, s, c, cx, wb + s * 0.06, s * 0.24, s * 0.24, 180)
	local t = math.max(1, thickOf(s) - 1)
	line(h, s, c, t, cx - s * 0.3, wb + s * 0.12, cx - s * 0.36, wb + s * 0.24)
	line(h, s, c, t, cx + s * 0.3, wb + s * 0.12, cx + s * 0.36, wb + s * 0.24)
	gem(h, s, c, s * 0.28, s * 0.32, -s * 0.34)
end

-- Tip-off (warn Rosa): a megaphone with sound waves.
DRAW.m_tipoff = function(h, s, c)
	local t = thickOf(s)
	local x0, x1 = -s * 0.42, s * 0.04
	local n, w = s * 0.12, s * 0.3
	local cx = (x0 + x1) / 2
	bar(h, s, c, x1 - x0, 2 * n + 0.5, cx, 0, 0, 0)
	rtri(h, s, c, x1 - x0, w - n + 0.5, cx, -n - (w - n) / 2 + 0.25, "br")
	rtri(h, s, c, x1 - x0, w - n + 0.5, cx, n + (w - n) / 2 - 0.25, "tr")
	bar(h, s, c, t + 1, 2 * w + s * 0.06, x1, 0, 0, 1)
	bar(h, s, c, s * 0.08, 2 * n + s * 0.06, x0 - s * 0.03, 0, 0, 1)
	line(h, s, c, t, x0 + s * 0.17, n, x0 + s * 0.1, n + s * 0.24)
	arcPart(h, s, c, s * 0.44, x1 + s * 0.02, 0, math.max(1, t), 180, 0.3)
	arcPart(h, s, c, s * 0.76, x1 + s * 0.02, 0, math.max(1, t - 1), 180, 0.3)
end

-- Roadblocks: a striped road barrier and a traffic cone.
DRAW.m_roadblock = function(h, s, c)
	h = shift(h, s, 0, -s * 0.095)
	local t = thickOf(s)
	local bx, by, bw, bh = -s * 0.16, -s * 0.14, s * 0.66, math.max(5, s * 0.26)
	line(h, s, c, t, bx - bw * 0.28, by + bh / 2, bx - bw * 0.36, s * 0.44)
	line(h, s, c, t, bx + bw * 0.28, by + bh / 2, bx + bw * 0.36, s * 0.44)
	local tb = math.max(1, math.floor(s * 0.05 + 0.5))
	box(h, s, c, bw, bh, bx, by, tb, 1)
	stripes(h, s, c, bw - 2 * tb, bh - 2 * tb, bx, by, 3)
	cone(h, s, c, s * 0.54, s * 0.29, s * 0.46)
end

-- Harbour hops: a lighthouse (in bands from 24 px), a dashed hop from pad to pad, the water under them from 30 px.
DRAW.m_harbour = function(h, s, c)
	h = shift(h, s, -s * 0.03, -s * 0.04)
	local t = thickOf(s)
	local lx = -s * 0.25
	local yb, yt, wb, wt = s * 0.44, -s * 0.06, s * 0.3, s * 0.17
	if s >= 24 then
		local gap = math.max(1, math.floor(s * 0.03 + 0.5))
		local function wAt(y: number): number
			return wt + (wb - wt) * (y - yt) / (yb - yt)
		end
		local cut1, cut2 = yt + (yb - yt) * 0.36, yt + (yb - yt) * 0.68
		trap(h, s, c, lx, yb, wb, cut2 + gap / 2, wAt(cut2 + gap / 2))
		trap(h, s, c, lx, cut2 - gap / 2, wAt(cut2 - gap / 2), cut1 + gap / 2, wAt(cut1 + gap / 2))
		trap(h, s, c, lx, cut1 - gap / 2, wAt(cut1 - gap / 2), yt, wt)
	else
		trap(h, s, c, lx, yb, wb, yt, wt)
	end
	bar(h, s, c, s * 0.27, math.max(2, t), lx, -s * 0.08, 0, 1)
	bar(h, s, c, s * 0.12, s * 0.13, lx, -s * 0.18, 0, 0)
	tri(h, s, c, s * 0.24, lx, -s * 0.245, 0)
	local d = math.max(1, t - 1)
	bar(h, s, c, s * 0.2, math.max(2, t), s * 0.05, s * 0.3, 0, 1)
	bar(h, s, c, s * 0.2, math.max(2, t), s * 0.36, s * 0.16, 0, 1)
	dashes(h, s, c, d, s * 0.07, s * 0.24, s * 0.2, -s * 0.24, s * 0.35, s * 0.1, if s >= 30 then 4 else 3)
	if s >= 30 then
		for i = 0, 2 do
			arcPart(h, s, c, s * 0.16, s * 0.04 + i * s * 0.16, s * 0.44, d, 90, 0.5)
		end
	end
end

-- The Engineer (Nova really designed the jets): a jet's flame and a wrench standing beside it.
DRAW.m_engineer = function(h, s, c)
	h = shift(h, s, 0, -s * 0.05)
	local t = thickOf(s)
	fire(h, s, c, s * 0.84, -s * 0.18, s * 0.04)
	line(h, s, c, t + 1, s * 0.3, s * 0.44, s * 0.3, -s * 0.1)
	arcPart(h, s, c, s * 0.36, s * 0.3, -s * 0.24, t + 1, 270, 0.62)
end

-- Cloud rings: the car flying through a ring up in the clouds.
DRAW.m_cloudring = function(h, s, c)
	local t = thickOf(s)
	box(h, s, c, s * 0.76, s * 0.76, -s * 0.06, -s * 0.1, t, "full")
	local k = s * 0.42
	coupe(inner(h, s, k, -s * 0.02, -s * 0.08), k, c)
	cloud(h, s, c, s * 0.6, s * 0.18, s * 0.3)
end

-- Skyline: two towers, a dashed hop path up to a floating deck.
DRAW.m_skyline = function(h, s, c)
	h = shift(h, s, 0, -s * 0.04)
	local t = thickOf(s)
	bar(h, s, c, s * 0.22, s * 0.56, -s * 0.35, s * 0.2, 0, 1)
	bar(h, s, c, s * 0.2, s * 0.38, -s * 0.1, s * 0.29, 0, 1)
	local slab = math.max(3, s * 0.12)
	local edge = math.max(1, t - 1)
	bar(h, s, c, s * 0.4, slab, s * 0.28, -s * 0.24, 0, 1)
	bar(h, s, c, s * 0.3, edge, s * 0.28, -s * 0.24 + slab / 2 + edge / 2 + math.max(1, s * 0.03), 0, 1)
	dashes(h, s, c, edge, -s * 0.06, s * 0.04, s * 0.0, -s * 0.38, s * 0.16, -s * 0.36, if s >= 30 then 4 else 3)
end

-- The Gala: an envelope with a star seal (the invitation).
DRAW.m_gala = function(h, s, c)
	h = shift(h, s, 0, -s * 0.04)
	local t = thickOf(s)
	box(h, s, c, s * 0.88, s * 0.62, 0, s * 0.04, t, 2)
	line(h, s, c, math.max(1, t - 1), -s * 0.38, -s * 0.21, 0, s * 0.08)
	line(h, s, c, math.max(1, t - 1), s * 0.38, -s * 0.21, 0, s * 0.08)
	star(h, s, c, 0, s * 0.1, s * 0.2)
end

-- Crusher: a car crusher's press coming down on a car (crash lines at its sides; arrows down from 30 px).
DRAW.m_crusher = function(h, s, c)
	local t = thickOf(s)
	bar(h, s, c, s * 0.2, s * 0.2, 0, -s * 0.4, 0, 0)
	bar(h, s, c, s * 0.84, math.max(4, s * 0.2), 0, -s * 0.22, 0, 2)
	if s >= 30 then
		for _, x in { -0.2, 0, 0.2 } do
			tri(h, s, c, s * 0.14, x * s, -s * 0.1, 180)
		end
	end
	local k = s * 0.64
	coupe(inner(h, s, k, 0, s * 0.25), k, c)
	bar(h, s, c, s * 0.94, t, 0, s * 0.46, 0, 1)
	rays(h, s, c, math.max(1, t - 1), 0, s * 0.24, { 200, 160, -20, 20 }, s * 0.35, s * 0.47)
end

-- Lookout: binoculars.
DRAW.m_lookout = function(h, s, c)
	h = shift(h, s, 0, -s * 0.03)
	local t = thickOf(s) + 1
	for _, side in { -1, 1 } do
		bar(h, s, c, s * 0.24, s * 0.32, side * s * 0.2, -s * 0.16, 0, 3)
		box(h, s, c, s * 0.44, s * 0.44, side * s * 0.25, s * 0.16, t, "full")
	end
	bar(h, s, c, s * 0.2, math.max(2, s * 0.1), 0, -s * 0.14, 0, 1)
end

-- Spare key: a car key, its fob with two buttons, the blade with teeth.
DRAW.m_key = function(h, s, c)
	local t = thickOf(s)
	box(h, s, c, s * 0.42, s * 0.56, -s * 0.15, -s * 0.15, t, math.floor(s * 0.12), -45)
	bar(h, s, c, s * 0.1, s * 0.1, -s * 0.22, -s * 0.22, 0, "full")
	bar(h, s, c, s * 0.1, s * 0.1, -s * 0.09, -s * 0.09, 0, "full")
	line(h, s, c, math.max(3, s * 0.13), s * 0.06, s * 0.06, s * 0.38, s * 0.38)
	bar(h, s, c, s * 0.1, s * 0.1, s * 0.18, s * 0.32, 45, 0)
	bar(h, s, c, s * 0.1, s * 0.1, s * 0.26, s * 0.4, 45, 0)
end

-- Test drive: a car parked on top of a tall tower, an arrow up beside it (the tower solid under 30 px, where an
-- outline and its windows would blur).
DRAW.m_testdrive = function(h, s, c)
	h = shift(h, s, -s * 0.055, 0)
	local t = thickOf(s)
	local tx, tw, tht = -s * 0.15, if s >= 30 then s * 0.36 else s * 0.3, s * 0.58
	local ty = s * 0.48 - tht / 2
	if s >= 30 then
		local tt = math.max(2, t - 1)
		sbox(h, s, c, tw, tht, tx, ty, tt)
		windows(h, s, c, tt, tw, tht, tx, ty, 2, 4)
	else
		bar(h, s, c, tw, tht, tx, ty, 0, 1)
	end
	local k = s * 0.56
	local gap = math.max(1, s * 0.03)
	coupe(inner(h, s, k, tx, ty - tht / 2 - gap - k * 0.3), k, c)
	bar(h, s, c, t + 1, s * 0.54, s * 0.35, s * 0.18, 0, 1)
	tri(h, s, c, s * 0.3, s * 0.35, -s * 0.09, 0)
end

-- The Boss: the man himself, in his suit and tie.
DRAW.m_boss = function(h, s, c)
	suit(h, s, c, s * 0.96, 0, s * 0.02)
end

-- Getaway: the Roadster speeding away, speed lines behind it, a police car further back.
DRAW.m_getaway = function(h, s, c)
	local t = math.max(1, math.floor(thickOf(s) * 0.6 + 0.5))
	local k = s * 0.64
	coupe(inner(h, s, k, s * 0.17, s * 0.14), k, c)
	local kp = s * 0.44
	policeCar(inner(h, s, kp, -s * 0.26, -s * 0.2), kp, c)
	speedLines(h, s, c, t, -s * 0.13, s * 0.15, s * 0.32, s * 0.2, 3)
end

-- Lose Them (escape the police): the QUESTS panel's police car (UI/ShopIcons' DRAW.police: the coupe with its red and
-- blue roof lights), a touch higher so its ink sits in the middle of the box.
DRAW.m_escape = function(h, s, c)
	local k = s * 0.98
	policeCar(inner(h, s, k, 0, s * 0.05), k, c)
end

-- Hot coffee (THEO's coffee for MARV, 2026-11-07): a takeaway cup, its lid on top, steam rising in two soft zigzags.
DRAW.m_coffee = function(h, s, c)
	h = shift(h, s, 0, s * 0.03)
	local t = math.max(1, thickOf(s) - 1)
	local yb, yt = s * 0.45, -s * 0.05
	trap(h, s, c, 0, yb, s * 0.36, yt, s * 0.5)
	local rim = math.max(2, s * 0.1)
	bar(h, s, c, s * 0.62, rim, 0, yt - rim / 2 + 0.5, 0, 1)
	bar(h, s, c, s * 0.4, math.max(2, s * 0.08), 0, yt - rim - math.max(1, s * 0.03), 0, 1)
	local y0, y1, y2 = -s * 0.27, -s * 0.36, -s * 0.46
	for _, x in { -s * 0.1, s * 0.1 } do
		line(h, s, c, t, x, y0, x + s * 0.05, y1)
		line(h, s, c, t, x + s * 0.05, y1, x, y2)
	end
end

-- Pier light (IRIS's lantern for THEO's pier, 2026-11-07): a ship's lantern: the ring to carry it, its cap, the glass
-- with the flame inside, the base.
DRAW.m_lantern = function(h, s, c)
	local t = thickOf(s)
	arcPart(h, s, c, s * 0.26, 0, -s * 0.34, math.max(1, t - 1), 90, 0.5)
	trap(h, s, c, 0, -s * 0.2, s * 0.5, -s * 0.3, s * 0.22)
	sbox(h, s, c, s * 0.44, s * 0.46, 0, s * 0.06, math.max(2, t - 1))
	fire(h, s, c, s * 0.3, 0, s * 0.08)
	bar(h, s, c, s * 0.56, math.max(2, s * 0.1), 0, s * 0.34, 0, 1)
end

-- Opening night (MS. VALE's Sky Park, 2026-11-07): the car through a big ring, nose up, just off the ramp below it.
DRAW.m_megajump = function(h, s, c)
	local t = thickOf(s)
	local rx, ry, rd = s * 0.15, -s * 0.15, s * 0.66
	box(h, s, c, rd, rd, rx, ry, math.max(2, t - 1), "full")
	local k = s * 0.46
	coupe(inner(h, s, k, rx + s * 0.01, ry + s * 0.01, -14), k, c)
	rtri(h, s, c, s * 0.44, s * 0.27, -s * 0.25, s * 0.32, "br")
	bar(h, s, c, s * 0.9, math.max(1, t - 1), -s * 0.03, s * 0.46, 0, 1)
end

-- Places made from the game's data (MAP BADGES 2026-11-23, contract M2; the user, of the plain points: "stores cant be a
-- green dot make it the format of the other places", "adjust purple dots i dont knwo what they are") -------------------
-- The shops you can rob and the things to do with the car, on UI/MinimapPOI's badges (MinimapPOI "FROM DATA": a store's
-- icon is "store", a thing to do's "act_<its kind in Shared/Activities>", ROADSTER LABS' "act_labs"). Drawn for the
-- sizes a badge gives its icon (10 .. 15 px; the line weight there is 2): bold filled shapes, one idea each, no detail
-- that needs more than 2 px. Each differs from the others and from the bank's temple front in its OUTLINE: a cart on
-- two wheels, a flag of squares, a pennant in an oval, a pin beside a ball, a wedge with an arrow, a three-blade
-- rotor on a mast, a cone with a neck.

-- (MAP BADGES 2026-11-23, second pass. The user, of the wind glyph below: "why not make all icons that use this style like
-- this" -> "The new badge icons" -> of the sheet reports/M2_icon_picks.png: "Use your picks".) The store's and the
-- things-to-do icons FOLLOW GLYPHS of Material Design Icons (Apache-2.0: storefront, flag-checkered, golf, bowling,
-- chevron-triple-up, flask; the updraft's is weather-windy), redrawn in frames on the glyph's own 24-unit grid: no image,
-- no upload. A glyph's cut-outs cannot be cut from a frame: they are left as gaps between the pieces (the bowling ball
-- is a ring round its three holes).
-- grid(s) -> k (one grid unit), X / Y (a grid place in this file's units), t (the glyphs' 2-unit stroke, 1.5 px at least)
local function grid(s: number): (number, (number) -> number, (number) -> number, number)
	local k = s * 0.048
	return k, function(x: number): number
		return (x - 12) * k
	end, function(y: number): number
		return (y - 12) * k
	end, math.max(1.5, 2 * k)
end

-- a box given by its grid edges (pad: px added to both sizes, so boxes side by side close)
local function cell(h: any, s: number, c: Color3, x0: number, y0: number, x1: number, y1: number, round: any?, pad: number?): any
	local k = s * 0.048
	local p = pad or 0
	return bar(h, s, c, (x1 - x0) * k + p, (y1 - y0) * k + p, ((x0 + x1) / 2 - 12) * k, ((y0 + y1) / 2 - 12) * k, 0, round or 0)
end

-- Store (a shop you can rob): a shop front: a striped awning with a scalloped edge over the shop (glyph: storefront).
DRAW.store = function(h, s, c)
	local k, X, Y, t = grid(s)
	line(h, s, c, t, X(4.8), Y(4), X(19.2), Y(4))
	-- the awning's two edges and three seams, splaying a little
	for _, d in { { 4.1, 3.1 }, { 8.05, 7.5 }, { 12, 12 }, { 15.95, 16.5 }, { 19.9, 20.9 } } do
		line(h, s, c, t, X(d[1]), Y(4.3), X(d[2]), Y(9.75))
	end
	for _, x in { 5.3, 9.75, 14.25, 18.7 } do
		arc(h, s, c, 4.45 * k + t, X(x), Y(9.75), t, -90)
	end
	cell(h, s, c, 3, 14.9, 21, 21, math.max(1, math.floor(1.6 * k + 0.5)))
end

-- Racetrack / sprint (Activities kind "trial"): a chequered flag on its pole (glyph: flag-checkered; it sits half a
-- unit right and low of the grid's middle: put back here).
DRAW.act_trial = function(h, s, c)
	local function q(x0: number, y0: number, x1: number, y1: number)
		cell(h, s, c, x0 - 0.5, y0 - 0.5, x1 - 0.5, y1 - 0.5, 0, 0.25)
	end
	q(5, 4, 7, 21) -- the pole
	q(7, 4, 14, 6) -- the near half: its top band, its squares, its bottom band
	q(9, 6, 11, 8)
	q(7, 8, 9, 10)
	q(11, 8, 13, 10)
	q(9, 10, 11, 12)
	q(7, 12, 13, 14)
	q(13, 6, 14, 14) -- the fold
	q(14, 6, 20, 8) -- the far half, two units lower
	q(16, 8, 20, 10)
	q(14, 10, 16, 12)
	q(18, 10, 20, 12)
	q(16, 12, 20, 14)
	q(13, 14, 20, 16)
end

-- Car golf (kind "golf"): the pin with its pennant standing in the hole, the ball beside it (glyph: golf).
DRAW.act_golf = function(h, s, c)
	local k, X, Y = grid(s)
	cell(h, s, c, 3.5, 18, 15.5, 22, "full")
	cell(h, s, c, 8.5, 2, 10.5, 20, 0)
	spike(h, s, c, X(10.2), Y(6), 6.3 * k, 8 * k, 90)
	local d = math.max(2, 3 * k)
	bar(h, s, c, d, d, X(19), Y(19.5), 0, "full")
end

-- Car bowling (kind "bowl"): a bowling ball: three finger holes (glyph: bowling; its holes are cut from a full disc:
-- here the ball is a ring and the holes are the ink).
DRAW.act_bowl = function(h, s, c)
	local k, X, Y, t = grid(s)
	box(h, s, c, 20 * k, 20 * k, 0, 0, t, "full")
	local d = math.max(2, 4 * k)
	bar(h, s, c, d, d, X(12), Y(7), 0, "full")
	bar(h, s, c, d, d, X(7.67), Y(9.5), 0, "full")
	local e = math.max(2, 3 * k)
	bar(h, s, c, e, e, X(12.5), Y(12.5), 0, "full")
end

-- Jump pad (kind "pad"): three chevrons up: a launch (glyph: chevron-triple-up).
DRAW.act_pad = function(h, s, c)
	local _, X, Y, t = grid(s)
	for i = 0, 2 do
		local y = 3.7 + i * 6
		line(h, s, c, t, X(12), Y(y), X(6.7), Y(y + 5.3))
		line(h, s, c, t, X(12), Y(y), X(17.3), Y(y + 5.3))
	end
end

-- Updraft (kind "updraft"): WIND: three lines, each curling round at its end. Drawn here in frames (no image) after the
-- Material Design Icons glyph "weather-windy" (Apache-2.0), on its 24-unit grid: the user, 2026-11-23, of a whirlwind
-- of four bars: "thats not a wind emoji look at wind pngs and see it based on that", then of a sheet of four wind
-- icons from free sets: "2 is best" (that glyph). (Before: a turbine on a mast, which read as an aeroplane.)
-- Each row: the line's y, its x0 and x1, the curl's centre y, the curl's outer diameter, the cut's direction (the
-- curl is a ring with 135 degrees cut away: the two upper ones end up and to the left, the lowest down and to the left).
DRAW.act_updraft = function(h, s, c)
	local k = s * 0.048
	local t = math.max(1.5, 2 * k)
	for _, r in { { 9, 4, 12, 6, 8, 157.5 }, { 13, 5, 19, 11, 6, 157.5 }, { 17, 4, 18, 19, 6, 202.5 } } do
		local y, x1, d = (r[1] - 12) * k, (r[3] - 12.5) * k, r[5] * k
		line(h, s, c, t, (r[2] - 12.5) * k, y, x1, y)
		arcPart(h, s, c, d, x1, (r[4] - 12) * k, t, r[6], 0.5 + 0.383 * (d - t) / 2 / (1.307 * d))
	end
end

-- Zero-G (kind "orbs"; today only inside ROADSTER LABS, which has one badge): three orbs floating.
DRAW.act_orbs = function(h, s, c)
	bar(h, s, c, s * 0.5, s * 0.5, -s * 0.12, s * 0.14, 0, "full")
	bar(h, s, c, s * 0.32, s * 0.32, s * 0.26, -s * 0.2, 0, "full")
	bar(h, s, c, s * 0.2, s * 0.2, -s * 0.26, -s * 0.32, 0, "full")
end

-- ROADSTER LABS (the campus: one badge for its machines): a lab flask with its liquid (glyph: flask): the lip, the neck,
-- the two walls, the round foot, and the glass above the liquid's slanting surface; the liquid itself is the gap.
DRAW.act_labs = function(h, s, c)
	local k, X, Y, t = grid(s)
	cell(h, s, c, 8, 2, 16, 6, 1)
	cell(h, s, c, 9, 5, 15, 8.4, 0)
	line(h, s, c, t, X(9.6), Y(8.6), X(4.15), Y(18.9))
	line(h, s, c, t, X(14.4), Y(8.6), X(19.85), Y(18.9))
	cell(h, s, c, 3.1, 20, 20.9, 22, "full")
	trap(h, s, c, 0, Y(12.1), 9.6 * k, Y(8), 6 * k)
	rtri(h, s, c, 5.2 * k, 5.2 * k, X(11.5), Y(14.6), "tr")
	cell(h, s, c, 14, 12, 16.9, 14.6, 0, 0.25)
	rtri(h, s, c, 2.6 * k, 2.6 * k, X(15.3), Y(15.9), "tl")
end

-- Unknown names: a plain dot.
local function dot(h: any, s: number, c: Color3)
	bar(h, s, c, s * 0.42, s * 0.42, 0, 0, 0, "full")
end

MapIcons.NAMES = {
	"home", "garage", "bank", "downtown", "uptown", "stuntpark", "industrial", "coast", "forest", "venue", "suburbs",
	"talk", "talkOffer", "talkDone", "boss", "bang", "bubble", "token", "ring", "zone", "sky", "target", "pin", "clock", "check",
	"map", "nav",
	"m_firstflight", "m_tipoff", "m_roadblock", "m_harbour", "m_engineer", "m_cloudring", "m_skyline", "m_gala",
	"m_crusher", "m_lookout", "m_key", "m_testdrive", "m_boss", "m_getaway", "m_escape",
	"m_coffee", "m_lantern", "m_megajump",
	"store", "act_trial", "act_golf", "act_bowl", "act_pad", "act_updraft", "act_orbs", "act_labs", -- (MAP BADGES 2026-11-23)
}
MapIcons.CANDIDATES = {} -- (other tries are drawn into the preview sheets only while being picked: tools/quest_icons_preview.lua)

function MapIcons.draw(name: string, parent: Instance?, size: number, color: Color3, pos: UDim2?): any
	local h = holder(parent, "Icon_" .. name, size, pos)
	local fn = DRAW[name] or dot
	fn(h, size, color)
	return h
end

function MapIcons.has(name: string): boolean
	return DRAW[name] ~= nil
end

-- A darker shade of a colour (outlines and lips are a darker shade of what they go round).
function MapIcons.shade(c: Color3, k: number?): Color3
	local m = k or 0.5
	return Color3.new(c.R * m, c.G * m, c.B * m)
end

-- Icon colour on a badge of this colour: dark ink on light colours, white on deep ones.
local INK = Color3.fromRGB(16, 19, 24)
local function inkOn(c: Color3): Color3
	local lum = 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
	return if lum > 0.55 then INK else Color3.new(1, 1, 1)
end
MapIcons.inkOn = inkOn

-- The map marker look: a soft shadow, a darker lip under the disc, the disc in `color` lit from the top, a rim a
-- darker shade of it (centred on the edge, so no seam), the icon in ink (dark on light colours, white on deep ones;
-- `ink` overrides it: the maps' quiet grey markers). Returns the badge (size x size, centred on pos).
-- badge:FindFirstChild("Face") is the disc, "Icon_<name>" the icon.
function MapIcons.badge(parent: Instance?, size: number, name: string, color: Color3, pos: UDim2?, ink: Color3?): any
	local b = frame(parent, {
		Name = "Badge_" .. name, Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5),
	})
	local lip = math.max(1, math.floor(size * 0.08 + 0.5))
	local shadow = frame(b, {
		Name = "Shadow", BackgroundTransparency = 0.62, BackgroundColor3 = Color3.new(0, 0, 0),
		Size = UDim2.new(1, 2, 1, 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, lip + 1),
	})
	corner(shadow, "full")
	local under = frame(b, {
		Name = "Lip", BackgroundTransparency = 0, BackgroundColor3 = MapIcons.shade(color, 0.42),
		Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, lip),
	})
	corner(under, "full")
	local face = frame(b, {
		Name = "Face", BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	corner(face, "full")
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0.8, 0.8, 0.8)),
	}, face)
	local rim = stroke(face, MapIcons.shade(color, 0.5), math.max(1, size * 0.06))
	rim.BorderStrokePosition = Enum.BorderStrokePosition.Center
	local icon = MapIcons.draw(name, face, math.floor(size * 0.66 + 0.5), ink or inkOn(color))
	icon.ZIndex = face.ZIndex
	return b
end

-- The QUIET map mark (2026-11-24; the user, of the things to do: "maybe we have like a weaker maybe no backdrops for
-- these places to indicate but show they arent as impoact ful as others"): no coloured disc, no lip, rim or shadow:
-- the icon alone in `color` on a faint dark disc (so it still reads over a road or water). The icon is 0.8 of the
-- mark (a badge's is 0.66): a mark a step smaller than a badge carries the same picture at the same pixels.
-- mark:FindFirstChild("Face") is the faint disc, "Icon_<name>" the icon.
function MapIcons.mark(parent: Instance?, size: number, name: string, color: Color3, pos: UDim2?, ink: Color3?): any
	local b = frame(parent, {
		Name = "Mark_" .. name, Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos or UDim2.fromScale(0.5, 0.5),
	})
	local face = frame(b, {
		Name = "Face", BackgroundTransparency = 0.5, BackgroundColor3 = Color3.fromRGB(10, 12, 16), Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	})
	corner(face, "full")
	local icon = MapIcons.draw(name, face, math.floor(size * 0.8 + 0.5), ink or color)
	icon.ZIndex = face.ZIndex
	return b
end

return MapIcons
