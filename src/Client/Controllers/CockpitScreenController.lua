--!nonstrict
-- CockpitScreenController: the live centre screen and the three live mirrors in YOUR Roadster.
-- Visuals builds the hardware (part "CenterScreen", the rear-view mirror part "MirrorRear";
-- the display surface is each part's Back face). While you drive in first person
-- this controller shows live views on your own car only; in third person, on foot or in someone
-- else's car nothing here runs and the static looks stay.
--
-- The live SurfaceGuis live in PlayerGui with Adornee = the part: a ViewportFrame inside a
-- SurfaceGui parented under a workspace part draws NOTHING (measured 2026-10-21: not even its
-- background); the same SurfaceGui in PlayerGui, adorned, draws fine.
--
-- Centre screen (user: "screen should be like referneced image like actual tesla screen"; then
-- "inner screen way too bright i cant see the road that it has there with other cars"): the
-- Tesla driving visualisation. DARK theme at night (a real Tesla switches to it; this game is
-- always night), LIGHT by day; same layout, both far under the Bloom threshold.
--   Top bar: P R N D (+ steering-wheel glyph), battery = the jet energy (mean of the BOOST and
--     FLY meters). (The drive mode word in the middle left with the modes on 2026-10-28.)
--   Left: nearby police (red / blue pair + count of AI cops within POLICE_R), only while any
--     are near. Status only: the screen isn't interactive, so no button-like glyphs (user:
--     "h hold makes no sense since thats not a keybind its not interactive").
--   Right: speed (MPH) and a US SPEED LIMIT sign from the road you are on (RoadNetwork: edge
--     kind / speed / chain flyover flag; hidden off-road).
--   Main: a 3D view from above and behind your car (ViewportFrame + own Camera): road ribbons
--     from RoadNetwork with solid edge lines, a yellow centre line and dashed lane lines,
--     rebuilt only after the car moved ~60 studs or turned; a pool of smooth car proxies (the
--     CarPack "Tesla" body mesh, untextured) moved onto the real vehicles within VIEW_R:
--     traffic grey, AI police navy with a red / blue roof bar (flashing in pursuit), other
--     players blue-silver, YOUR car white (dark theme) / black (light theme); faint concentric
--     sensor ripples drift out behind it.
--   Chase (player attributes Heat, ChaseDifficulty, ChaseTime, ChaseEarned, ChaseFine): a
--     small pill under the top bar while one runs.
--   Touch screens: the right-thumb buttons sit over the centre screen, so it shows only the
--     3D road view there (no text clutter).
-- Mirrors (user: "just a rear view mirror and side mirrors make it so you can actually see them
-- and behind you", then "not an electronic screen"): a real reflection of the world behind:
-- clones of the nearby map parts and of the real vehicle visuals in a ViewportFrame per mirror,
-- camera from the part's MirrorEye / MirrorLook, the whole thing reflected across x = 0 (see the
-- Mirrors section). Only the REAR-VIEW mirror (user: "remember no side mirrors just rear view
-- since side looks wack like that").
-- Cost: on PC the 3D view and the rear mirror update every frame (smooth; user: "make car in
-- screen not stutter"); phones / touch / graphics 1-3 run LITE (30 Hz screen, 20 Hz mirror,
-- fewer cars, shorter ranges). Text at 10 Hz, the speed limit at 2 Hz, nothing at all outside
-- first person. Self-lit (LightInfluence 0); no Neon, every Part
-- Smooth.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ViewCull = require(Shared:WaitForChild("ViewCull"))
local CopView = require(Shared:WaitForChild("CopView"))

local player = Players.LocalPlayer

local CockpitScreenController = {}

local CANVAS = Vector2.new(800, 387) -- centre screen (1.5 x 0.726 studs)
local TOP_H = 34 -- top bar
local VIEW = Vector2.new(CANVAS.X, CANVAS.Y - TOP_H) -- the 3D view under the bar
-- the 3D views and the mirror move every frame (user: "make car in screen not stutter"): the
-- sources (traffic BulkMoveTo, physics cars) are smooth already, so no sampling / lerp needed
local TEXT_DT, VIEW_DT, MIRROR_DT, LIMIT_DT = 0.1, 0, 0, 0.5
local VIEW_R = 240 -- cars drawn within this many studs
local ROAD_R = 270 -- centre view: road pieces within this of the build centre
local ROAD_AHEAD = 110 -- centre view: build centre ahead of the car
-- mirrors (real reflection, see the Mirrors section)
local MIRROR_R, MIRROR_R_LITE = 150, 110 -- studs behind the car that mirrors show
local MIRROR_CARS = 6 -- vehicles per mirror
local MIRROR_MAX_PARTS, MIRROR_MAX_PARTS_LITE = 350, 140 -- nearest map parts kept
local MIRROR_MOVE, MIRROR_TURN, MIRROR_EVERY = 30, math.rad(15), 1.5 -- re-query the map behind
local CLONE_BUDGET = 120 -- map parts cloned per frame (all mirrors together)
local MIN_PART = { rear = 2.5, lite = 5 } -- LOD: smallest map part cloned
local MIN_CAR_PART = 0.9 -- smallest vehicle part cloned (police lenses always)
local REBUILD_DIST, REBUILD_TURN = 60, math.rad(50)
local POOL = 20 -- other cars drawn at once (centre view)
-- LITE (phones / touch / graphics quality 1-3; user: "keep full quality on PC but make the screen
-- and mirror lighter on phones"): the 3D views redraw less often (a ViewportFrame costs its
-- render every time something in it moves, so a lower update rate is the saving), fewer cars,
-- a shorter road radius and a short-range mirror with only big map parts.
-- 2026-10-25 (user: "make the in-car centre screen lighter on phones only (keep its look)"; it was
-- the biggest first-person-only script while driving, ~33 ms/s, nearly all of it moving the proxy
-- cars' parts): other cars / road 12 Hz (was 20), the screen camera, your car and the ripples at
-- most 30 Hz (was every frame; a phone mostly renders under 30 fps anyway), 6 cars (was 8).
local LITE = {
	viewDt = 1 / 12, -- centre screen: other cars, road
	camDt = 1 / 30, -- centre screen: camera, your car, ripples
	mirrorDt = 1 / 15, -- rear mirror updates
	pool = 6, -- centre screen cars
	roadR = 190, -- centre screen road radius
	mirrorCars = 4,
	mirrorMap = true, -- false = the mirror shows only the ground plane + real cars
}
local POLICE_R = 400 -- the police badge counts cops within this
-- centre camera (car frame: -Z forward): behind and above, looking down the road
local CAM_BACK, CAM_UP, CAM_LOOK, CAM_FOV = 56, 28, 45, 40
local DASH, GAP = 6, 9
-- the rear-view mirror: fallback camera when the part has no MirrorEye / MirrorLook. Off since
-- 2026-10-23 (user: "remove rear view mirror in first person view"): the mirror is hidden in first
-- person (Visuals.setInteriorView), so no live view is built. Put the entry back to revive it:
--   MirrorRear = { side = 0, yaw = 0, fov = 26, pitch = -0.04 },
local MIRRORS = {}

-- Two themes with the same keys. Everything stays far under the Bloom threshold (SurfaceGui
-- Brightness per theme).
local LIGHT = {
	brightness = 0.45,
	bg = Color3.fromRGB(229, 230, 232),
	text = Color3.fromRGB(34, 35, 38),
	sub = Color3.fromRGB(96, 98, 103),
	muted = Color3.fromRGB(160, 162, 166),
	faint = Color3.fromRGB(204, 206, 209),
	divider = Color3.fromRGB(214, 215, 217),
	panel = Color3.fromRGB(252, 252, 252),
	ripple = Color3.fromRGB(200, 202, 206),
	red = Color3.fromRGB(214, 56, 60),
	blue = Color3.fromRGB(62, 106, 225),
	sign = Color3.fromRGB(252, 252, 252),
	signInk = Color3.fromRGB(20, 20, 22),
	-- 3D view (lit by the ViewportFrame's soft light)
	ambient = Color3.fromRGB(196, 197, 200),
	light = Color3.fromRGB(110, 110, 112),
	road = Color3.fromRGB(255, 255, 255),
	edge = Color3.fromRGB(96, 98, 104),
	dash = Color3.fromRGB(110, 112, 118),
	yellow = Color3.fromRGB(222, 160, 28),
	traffic = Color3.fromRGB(150, 153, 158),
	player = Color3.fromRGB(110, 132, 170),
	police = Color3.fromRGB(38, 50, 92),
	mine = Color3.fromRGB(26, 27, 29),
	wheel = Color3.fromRGB(60, 61, 64),
	tail = Color3.fromRGB(218, 44, 44),
	head = Color3.fromRGB(255, 248, 222),
	copRed = Color3.fromRGB(240, 40, 40),
	copBlue = Color3.fromRGB(40, 100, 255),
	copOff = Color3.fromRGB(70, 72, 80),
}
local DARK = {
	brightness = 0.8,
	bg = Color3.fromRGB(17, 18, 20),
	text = Color3.fromRGB(226, 228, 232),
	sub = Color3.fromRGB(150, 154, 160),
	muted = Color3.fromRGB(84, 88, 94),
	faint = Color3.fromRGB(52, 55, 60),
	divider = Color3.fromRGB(44, 46, 51),
	panel = Color3.fromRGB(34, 36, 40),
	ripple = Color3.fromRGB(58, 61, 67),
	red = Color3.fromRGB(240, 72, 76),
	blue = Color3.fromRGB(96, 150, 255),
	sign = Color3.fromRGB(226, 226, 226),
	signInk = Color3.fromRGB(16, 16, 18),
	ambient = Color3.fromRGB(150, 151, 155),
	light = Color3.fromRGB(120, 120, 124),
	road = Color3.fromRGB(44, 46, 51),
	edge = Color3.fromRGB(220, 222, 226),
	dash = Color3.fromRGB(196, 198, 204),
	yellow = Color3.fromRGB(236, 176, 40),
	traffic = Color3.fromRGB(128, 132, 140),
	player = Color3.fromRGB(110, 146, 200),
	police = Color3.fromRGB(46, 60, 112),
	mine = Color3.fromRGB(240, 241, 244),
	wheel = Color3.fromRGB(34, 35, 38),
	tail = Color3.fromRGB(235, 50, 50),
	head = Color3.fromRGB(255, 248, 222),
	copRed = Color3.fromRGB(255, 40, 40),
	copBlue = Color3.fromRGB(50, 110, 255),
	copOff = Color3.fromRGB(70, 72, 80),
}
-- mirrors: the real world behind you at night, lit evenly enough to read at a glance
local MIRROR_LOOK = {
	brightness = 1,
	ambient = Color3.fromRGB(135, 140, 160),
	light = Color3.fromRGB(105, 108, 125),
	skyTop = Color3.fromRGB(12, 16, 28),
	skyLow = Color3.fromRGB(44, 52, 74),
	ground = Color3.fromRGB(34, 40, 34),
}

local COL = DARK

local FAMILY = "rbxasset://fonts/families/GothamSSm.json"
local F_REG = Font.new(FAMILY, Enum.FontWeight.Regular)
local F_MED = Font.new(FAMILY, Enum.FontWeight.Medium)
local F_BOLD = Font.new(FAMILY, Enum.FontWeight.Bold)
local STAR = utf8.char(0x2605)
local MINUS = utf8.char(0x2212)
local HIDE = CFrame.new(0, -5000, 0)

local DriveController: any = nil
local CarVisualController: any = nil
local TrafficController: any = nil
local ChaseConfig: any = nil
local RoadNetwork: any = nil
local TrafficCars: any = nil
local TrafficScale = 0.58

local cur = nil -- the mounted car: { visual, screen?, scr?, mirrors = {...}, ... }

local function themeNow(): string
	local d = CockpitScreenController.debugTheme
	if d == "Light" or d == "Dark" then
		return d
	end
	-- (light by day; the game is always day, so the screen stays LIGHT: user 2026-10-25 "keep screen light")
	local t = Lighting.ClockTime
	return if t < 6.4 or t > 17.7 then "Dark" else "Light"
end

local function optional(name: string): any
	local m = Shared:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, r = pcall(require, m)
	return if ok then r else nil
end

local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local function box(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, t: number?, props: { [string]: any }?): Frame
	local f = new("Frame", {
		BorderSizePixel = 0, BackgroundColor3 = color, BackgroundTransparency = t or 0,
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
	}, parent)
	if props then
		for k, v in props do
			(f :: any)[k] = v
		end
	end
	return f
end

local function text(parent: Instance, x: number, y: number, w: number, h: number, s: string, size: number, color: Color3, font: Font?, align: Enum.TextXAlignment?): TextLabel
	return new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		FontFace = font or F_MED, Text = s, TextSize = size, TextColor3 = color,
		TextXAlignment = align or Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
	}, parent)
end

local function round(f: Instance, r: number)
	new("UICorner", { CornerRadius = UDim.new(0, r) }, f)
end

local function stroke(f: Instance, color: Color3, thickness: number): UIStroke
	return new("UIStroke", { Color = color, Thickness = thickness, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, f)
end

local function surface(part: BasePart, name: string, canvas: Vector2, brightness: number): SurfaceGui
	local pg = player and player:FindFirstChildOfClass("PlayerGui")
	return new("SurfaceGui", {
		Name = name, Adornee = part, Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = canvas, LightInfluence = 0, Brightness = brightness, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ClipsDescendants = true, ResetOnSpawn = false, Enabled = false,
	}, pg or part)
end

local function put(cache: { [any]: any }, obj: Instance, prop: string, value: any)
	local c = cache[obj]
	if not c then
		c = {}
		cache[obj] = c
	end
	if c[prop] ~= value then
		c[prop] = value
		local o: any = obj
		o[prop] = value
	end
end

-- Reflection across the world plane x = 0, for a symmetric box / car: position (-x, y, z),
-- rotation S R S with S = diag(-1, 1, 1) (a proper rotation again).
local function reflect(cf: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end

-- 3D parts --------------------------------------------------------------------------------

local function vpPart(parent: Instance, color: Color3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Size = Vector3.new(1, 0.2, 1)
	p.CFrame = HIDE
	p.Parent = parent
	return p
end

-- One car proxy: the CarPack "Tesla" body + wheels, untextured (smooth), two tail lights and a
-- police roof bar (hidden unless police). Parts + offsets from the ground point under the centre.
local function newProxy(parent: Instance, pal: any): any
	local holder = new("Model", { Name = "Car" }, parent)
	local parts, offsets, paint = {}, {}, {}
	local d = TrafficCars and TrafficCars.Cars and TrafficCars.Cars.Tesla
	local S = TrafficScale
	local L, W, H = 15.6, 6.9, 4.6
	if d then
		L, W, H = d.size[3] * S, d.size[1] * S, d.size[2] * S
		local lift = H / 2
		for _, e in d.parts do
			local wheel = math.abs(e[4] - e[5]) < 0.3 and e[4] > 2.5 and e[7] < 0
			local p = vpPart(holder, if wheel then pal.wheel else pal.traffic)
			p.Size = Vector3.new(math.max(e[3] * S, 0.05), math.max(e[4] * S, 0.05), math.max(e[5] * S, 0.05))
			new("SpecialMesh", {
				MeshType = Enum.MeshType.FileMesh, MeshId = "rbxassetid://" .. tostring(e[1]),
				Scale = Vector3.new(e[3] / e[9], e[4] / e[10], e[5] / e[11]) * S,
			}, p)
			table.insert(parts, p)
			table.insert(offsets, CFrame.new(e[6] * S, e[7] * S + lift, e[8] * S))
			if not wheel then
				table.insert(paint, p)
			end
		end
	else
		local body = vpPart(holder, pal.traffic)
		body.Size = Vector3.new(W, H * 0.55, L)
		table.insert(parts, body)
		table.insert(offsets, CFrame.new(0, H * 0.32, 0))
		table.insert(paint, body)
		local cabin = vpPart(holder, pal.traffic)
		cabin.Size = Vector3.new(W * 0.8, H * 0.4, L * 0.5)
		table.insert(parts, cabin)
		table.insert(offsets, CFrame.new(0, H * 0.78, L * 0.05))
		table.insert(paint, cabin)
	end
	-- tail lights (the car faces -Z, so the tail is +Z)
	for _, s in { -1, 1 } do
		local t = vpPart(holder, pal.tail)
		t.Size = Vector3.new(W * 0.24, 0.32, 0.5)
		table.insert(parts, t)
		table.insert(offsets, CFrame.new(s * W * 0.3, H * 0.6, L / 2 - 0.55))
	end
	-- head lights (front = -Z): what you see of a car behind you in a mirror
	for _, s in { -1, 1 } do
		local h = vpPart(holder, pal.head)
		h.Size = Vector3.new(W * 0.22, 0.42, 0.5)
		table.insert(parts, h)
		table.insert(offsets, CFrame.new(s * W * 0.32, H * 0.45, -L / 2 + 0.5))
	end
	-- police roof bar: red (left) + blue (right), big enough to read in a mirror
	local roof = {}
	for i = 1, 2 do
		local r = vpPart(holder, pal.copOff)
		r.Size = Vector3.new(2.1, 0.55, 1.1)
		table.insert(parts, r)
		table.insert(offsets, CFrame.new((i - 1.5) * 2.2, H - 0.05, 0.9))
		table.insert(roof, r)
	end
	return {
		holder = holder, parts = parts, offsets = offsets, paint = paint, roof = roof, roofFirst = #parts - 1,
		color = nil, shown = true, lights = nil,
	}
end

-- Place a proxy (cf = ground CFrame under the car centre, nil hides it). `lights` = nil (not
-- police), "off" (police, unlit bar), "red" / "blue" (flash phase).
local function placeProxy(px: any, cf: CFrame?, color: Color3?, lights: string?, pal: any, refl: boolean?)
	if not cf then
		if px.shown then
			px.shown = false
			px.roofHidden = true
			for _, p in px.parts do
				p.CFrame = HIDE
			end
		end
		return
	end
	px.shown = true
	if color and color ~= px.color then
		px.color = color
		for _, p in px.paint do
			p.Color = color
		end
	end
	if lights ~= px.lights then
		px.lights = lights
		local r, b = px.roof[1], px.roof[2]
		if lights == "red" then
			r.Color, b.Color = pal.copRed, pal.copOff
		elseif lights == "blue" then
			r.Color, b.Color = pal.copOff, pal.copBlue
		elseif lights == "off" then
			r.Color, b.Color = Color3.fromRGB(120, 30, 34), Color3.fromRGB(30, 50, 120)
		end
	end
	local roofOn = lights ~= nil
	local first = px.roofFirst
	-- a car without a roof bar: its (last) roof parts are parked once, not re-written every update
	local last = if roofOn or not px.roofHidden then #px.parts else first - 1
	for i = 1, last do
		local p = px.parts[i]
		if i >= first and not roofOn then
			p.CFrame = HIDE
		else
			local c = cf * px.offsets[i]
			p.CFrame = if refl then reflect(c) else c
		end
	end
	px.roofHidden = not roofOn
end

-- Roads ----------------------------------------------------------------------------------

local roadMeta = nil -- { chainOf, degree, trim }

local function meta(): any
	if roadMeta then
		return roadMeta
	end
	local RN = RoadNetwork
	if type(RN) ~= "table" or type(RN.Nodes) ~= "table" or type(RN.Edges) ~= "table" then
		return nil
	end
	local chainOf, degree, trim = {}, {}, {}
	for _, c in RN.Chains or {} do
		chainOf[c.name] = c
	end
	for _, e in RN.Edges do
		for _, n in { e.a, e.b } do
			degree[n] = (degree[n] or 0) + 1
			trim[n] = math.max(trim[n] or 0, (e.width or 36) / 2)
		end
	end
	roadMeta = { chainOf = chainOf, degree = degree, trim = trim }
	return roadMeta
end

-- Segment a -> b (XZ) against a circle: the t range inside it, or nil.
local function clipCircle(a: Vector3, b: Vector3, c: Vector3, r: number): (number?, number?)
	local dx, dz = b.X - a.X, b.Z - a.Z
	local fx, fz = a.X - c.X, a.Z - c.Z
	local A = dx * dx + dz * dz
	if A < 1e-6 then
		return nil, nil
	end
	local B = 2 * (fx * dx + fz * dz)
	local C = fx * fx + fz * fz - r * r
	local disc = B * B - 4 * A * C
	if disc <= 0 then
		return nil, nil
	end
	local sq = math.sqrt(disc)
	local t0 = math.max(0, (-B - sq) / (2 * A))
	local t1 = math.min(1, (-B + sq) / (2 * A))
	if t1 <= t0 then
		return nil, nil
	end
	return t0, t1
end

-- Lay the road pieces around `centre` from the view's parts pool (v.pieces), hide the rest.
-- v = { roads (container), pieces, piecesShown, pal, reflect? }.
local function buildRoads(v: any, centre: Vector3, carY: number, radius: number)
	local m = meta()
	if not m then
		return false
	end
	local RN = RoadNetwork
	local pal = v.pal
	local top = Vector3.new(0, RN.ROAD_TOP or 0.4, 0)
	local n = 0
	local refl = v.reflect == true
	local function piece(cf: CFrame, size: Vector3, color: Color3)
		n += 1
		local p = v.pieces[n]
		if not p then
			p = vpPart(v.roads, color)
			v.pieces[n] = p
		end
		if p.Color ~= color then
			p.Color = color
		end
		p.Size = size
		p.CFrame = if refl then reflect(cf) else cf
	end
	for _, e in RN.Edges do
		local na, nb = RN.Nodes[e.a], RN.Nodes[e.b]
		if typeof(na) ~= "Vector3" or typeof(nb) ~= "Vector3" then
			continue
		end
		local pa, pb = na + top, nb + top
		-- roads well above you (flyovers overhead) would cover the view
		if pa.Y > carY + 9 and pb.Y > carY + 9 then
			continue
		end
		local width = e.width or 36
		local t0, t1 = clipCircle(pa, pb, centre, radius + width)
		if not t0 then
			continue
		end
		local len = (pb - pa).Magnitude
		local bank = math.rad(((e.bank or 0) + (e.bank2 or 0)) * 0.5)
		local base = CFrame.lookAt(pa, pb) * CFrame.Angles(0, 0, bank)
		-- surface (ends stretched to fill the joints)
		local s0 = t0 * len - (if t0 <= 0 then width * 0.5 else 0)
		local s1 = t1 * len + (if t1 >= 1 then width * 0.5 else 0)
		piece(base * CFrame.new(0, -0.1, -(s0 + s1) / 2), Vector3.new(width, 0.2, s1 - s0), pal.road)
		-- lines stop short of intersections
		local lo = math.max(t0 * len, if (m.degree[e.a] or 0) >= 3 then m.trim[e.a] else 0)
		local hi = math.min(t1 * len, len - (if (m.degree[e.b] or 0) >= 3 then m.trim[e.b] else 0))
		if hi - lo < 1 then
			continue
		end
		local function solid(x: number, w: number, color: Color3)
			piece(base * CFrame.new(x, 0.06, -(lo + hi) / 2), Vector3.new(w, 0.1, hi - lo), color)
		end
		local half = width / 2
		local lanes = math.max(2, e.lanes or 2)
		if e.kind == "dirt" then
			solid(-half + 1.5, 0.8, pal.edge)
			solid(half - 1.5, 0.8, pal.edge)
			continue
		end
		solid(-half + 1.5, 1.1, pal.edge)
		solid(half - 1.5, 1.1, pal.edge)
		solid(-0.7, 0.7, pal.yellow) -- double yellow centre: the yellow line on your left
		solid(0.7, 0.7, pal.yellow)
		local lw = width / lanes
		-- the dashed lane lines: RoadNetwork.laneLines (contract F3: where the road paint and the AI lanes have them)
		local xs = {}
		if RN.laneLines then
			for _, s in RN.laneLines(e) do
				table.insert(xs, -s)
				table.insert(xs, s)
			end
		else
			for k = 1, lanes - 1 do
				if k * 2 ~= lanes then
					table.insert(xs, (k - lanes / 2) * lw)
				end
			end
		end
		for _, x in xs do
			local d = math.ceil(lo / (DASH + GAP)) * (DASH + GAP)
			while d + DASH <= hi do
				piece(base * CFrame.new(x, 0.06, -(d + DASH / 2)), Vector3.new(0.9, 0.1, DASH), pal.dash)
				d += DASH + GAP
			end
		end
	end
	for i = n + 1, v.piecesShown do
		v.pieces[i].CFrame = HIDE
	end
	v.piecesShown = n
	return true
end

-- Rebuild a view's roads when the car moved / turned enough since its last build.
local function maybeRebuild(v: any, here: Vector3, flat: Vector3, centre: Vector3, radius: number)
	local need = v.builtAt == nil
		or Vector2.new(here.X - v.builtAt.X, here.Z - v.builtAt.Z).Magnitude > REBUILD_DIST
		or math.abs(here.Y - v.builtAt.Y) > 8
		or flat:Dot(v.builtLook) < math.cos(REBUILD_TURN)
	if need and buildRoads(v, centre, here.Y, radius) then
		v.builtAt, v.builtLook = here, flat
	end
end

-- Speed limit ----------------------------------------------------------------------------

local function limitFor(e: any): number
	local m = meta()
	local chain = m and m.chainOf[e.road]
	if chain and chain.flyover then
		return 55
	end
	if e.kind == "highway" then
		return 65
	elseif e.kind == "dirt" then
		return 25
	end
	local v = tonumber(e.speed) or 55
	if v >= 70 then
		return 45
	elseif v >= 60 then
		return 40
	elseif v >= 50 then
		return 35
	end
	return 25
end

local function speedLimit(pos: Vector3): number?
	local RN = RoadNetwork
	if type(RN) ~= "table" or not RN.nearestOnRoad then
		return nil
	end
	local ok, p, _, _, e = pcall(RN.nearestOnRoad, pos)
	if not ok or not e then
		return nil
	end
	if (p - pos).Magnitude > (e.width or 36) / 2 + 18 then
		return nil
	end
	return limitFor(e)
end

-- Centre screen --------------------------------------------------------------------------

local function wheelGlyph(parent: Instance, x: number, y: number, color: Color3)
	local ring = box(parent, x, y, 16, 16, color, 1)
	round(ring, 8)
	stroke(ring, color, 2)
	box(ring, 2, 7, 12, 2, color)
	box(ring, 7, 8, 2, 6, color)
	return ring
end

-- nearby police: a red / blue light pair + the count (only while any cop is within POLICE_R)
local function policeBadge(parent: Instance, x: number, y: number): any
	local pill = box(parent, x, y, 64, 26, COL.panel, 0, { Visible = false })
	round(pill, 13)
	stroke(pill, COL.divider, 1)
	local r = box(pill, 10, 9, 8, 8, COL.copRed)
	round(r, 4)
	local b = box(pill, 20, 9, 8, 8, COL.copBlue)
	round(b, 4)
	local n = text(pill, 32, 0, 24, 26, "0", 15, COL.text, F_MED, Enum.TextXAlignment.Center)
	return { pill = pill, n = n, r = r, b = b }
end

local function buildScreen(part: BasePart)
	local gui = surface(part, "LiveDisplay", CANVAS, COL.brightness)
	local root = box(gui, 0, 0, CANVAS.X, CANVAS.Y, COL.bg)
	-- sensor ripples behind the 3D view
	local ripples = box(root, 0, TOP_H, VIEW.X, VIEW.Y, COL.bg, 1, { ClipsDescendants = true, ZIndex = 1 })
	local rings = {}
	for i = 1, 7 do
		local r = box(ripples, 0, 0, 10, 10, COL.bg, 1, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 1 })
		new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, r)
		rings[i] = { frame = r, stroke = stroke(r, COL.ripple, 1.5) }
	end
	-- the 3D view
	local vp = new("ViewportFrame", {
		Name = "Road", BackgroundTransparency = 1, BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, TOP_H), Size = UDim2.fromOffset(VIEW.X, VIEW.Y), ZIndex = 2,
		Ambient = COL.ambient, LightColor = COL.light, LightDirection = Vector3.new(-0.25, -1, -0.45),
	}, root)
	local cam = new("Camera", { FieldOfView = CAM_FOV }, vp)
	vp.CurrentCamera = cam
	-- parts inside a WorldModel: moving parts directly under a ViewportFrame is expensive
	-- (measured 2026-10-21: 120 moved parts +5.7 ms per frame there, ~0 inside a WorldModel)
	local wm = new("WorldModel", { Name = "World" }, vp)
	local roads = new("Model", { Name = "Roads" }, wm)
	local cars = new("Model", { Name = "Cars" }, wm)
	local mine = newProxy(cars, COL)
	-- horizon fade into the background
	local fade = box(root, 0, TOP_H, VIEW.X, 70, COL.bg, 0, { ZIndex = 3 })
	new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.1), NumberSequenceKeypoint.new(1, 1) }),
	}, fade)

	-- top bar
	local bar = box(root, 0, 0, CANVAS.X, TOP_H, COL.bg, 0, { ZIndex = 4 })
	box(root, 0, TOP_H, CANVAS.X, 1, COL.divider, 0, { ZIndex = 4 })
	local prnd = {}
	for i, g in { "P", "R", "N", "D" } do
		prnd[g] = text(bar, 16 + (i - 1) * 17, 0, 16, TOP_H, g, 15, COL.muted, F_MED, Enum.TextXAlignment.Center)
	end
	wheelGlyph(bar, 92, 9, COL.muted)
	local pct = text(bar, 640, 0, 104, TOP_H, "100 %", 15, COL.text, F_REG, Enum.TextXAlignment.Right)
	local batt = box(bar, 752, 11, 26, 12, COL.bg, 1)
	round(batt, 3)
	stroke(batt, COL.sub, 1.5)
	box(bar, 779, 14, 3, 6, COL.sub)
	local battFill = box(batt, 2, 2, 22, 8, COL.text)
	round(battFill, 2)

	-- left column
	local side = box(root, 0, TOP_H + 1, 100, 60, COL.bg, 1, { ZIndex = 4 })
	local police = policeBadge(side, 16, 12)

	-- speed + limit (top right)
	local speedBox = box(root, 520, TOP_H + 1, 280, 110, COL.bg, 1, { ZIndex = 4 })
	local speed = text(speedBox, 0, 6, 172, 56, "0", 52, COL.text, F_MED, Enum.TextXAlignment.Right)
	text(speedBox, 0, 60, 172, 16, "MPH", 12, COL.sub, F_MED, Enum.TextXAlignment.Right)
	local sign = box(speedBox, 192, 10, 54, 70, COL.sign, 0)
	round(sign, 6)
	stroke(sign, COL.signInk, 2)
	text(sign, 0, 5, 54, 12, "SPEED", 10, COL.signInk, F_BOLD, Enum.TextXAlignment.Center)
	text(sign, 0, 16, 54, 12, "LIMIT", 10, COL.signInk, F_BOLD, Enum.TextXAlignment.Center)
	local limit = text(sign, 0, 29, 54, 36, "35", 32, COL.signInk, F_BOLD, Enum.TextXAlignment.Center)

	-- chase pill (only while a chase runs)
	local pill = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(CANVAS.X / 2, TOP_H + 9),
		Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = COL.panel, BorderSizePixel = 0, ZIndex = 5, Visible = false,
	}, root)
	round(pill, 14)
	stroke(pill, COL.divider, 1)
	new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, pill)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder,
	}, pill)
	local function pillText(order: number, size: number, color: Color3, font: Font): TextLabel
		return new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X,
			FontFace = font, TextSize = size, TextColor3 = color, Text = "", LayoutOrder = order, ZIndex = 5,
		}, pill)
	end
	local stars = pillText(1, 22, COL.red, F_BOLD)
	local ctime = pillText(2, 14, COL.text, F_MED)
	local earn = pillText(3, 14, COL.blue, F_MED)
	local fine = pillText(4, 14, COL.red, F_MED)

	return {
		gui = gui, vp = vp, cam = cam, roads = roads, cars = cars, mine = mine, rings = rings, pal = COL,
		bar = bar, side = side, speedBox = speedBox, prnd = prnd, pct = pct, battFill = battFill,
		police = police, speed = speed, sign = sign, limit = limit,
		pill = pill, stars = stars, ctime = ctime, earn = earn, fine = fine,
		pieces = {}, piecesShown = 0, proxies = {}, builtAt = nil, builtLook = nil, yaw = nil,
		last = {}, touch = false,
	}
end

local function flatLook(cf: CFrame): Vector3
	local look = cf.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

-- Mirrors --------------------------------------------------------------------------------
-- A real reflection, not a screen (user: "For the actual mirrors itself dont display same thing
-- as the screen does, it should be a scripted camera of where its supposed to show - not an
-- electronic screen"). Roblox can't render a second world camera to a texture, so each mirror
-- is a ViewportFrame holding CLONES of the real world behind the car:
--   static: the map parts in a box behind the car (workspace:GetPartBoundsInBox on
--     workspace.Map, refreshed after MIRROR_MOVE studs / MIRROR_TURN or every MIRROR_EVERY s),
--     cloned once each (visual children only), cached while they stay in the box, at most
--     CLONE_BUDGET clones per frame, nearest first; LOD = the smallest part size cloned.
--   dynamic: the real vehicle visuals (traffic CarPack models, the police cars with their lit
--     lenses, other players' Roadsters; your own car in the side mirrors) cloned once per
--     source model and re-posed every update; police lens colours copied, so the bar flashes.
-- Everything (and the camera) is reflected across x = 0, so it reads like a real mirror.
-- Terrain can't be cloned: a ground plane stands in for it under the roads.

local KEEP_CHILD = { SpecialMesh = true, Decal = true, Texture = true, SurfaceAppearance = true, BlockMesh = true, CylinderMesh = true }

-- a visual-only copy of one part: anchored, no collisions, only mesh / texture children
local function visualClone(p: BasePart): BasePart?
	local ok, c = pcall(p.Clone, p)
	if not ok or not c then
		return nil
	end
	for _, d in c:GetDescendants() do
		if not KEEP_CHILD[d.ClassName] and d.Parent then
			d:Destroy()
		end
	end
	c.Anchored = true
	c.CanCollide = false
	c.CanQuery = false
	c.CanTouch = false
	c.CastShadow = false
	return c
end

local function maxDim(p: BasePart): number
	local s = p.Size
	return math.max(s.X, s.Y, s.Z)
end

local function buildMirror(part: BasePart, cfg: any, lite: boolean): any
	local px = math.clamp(math.floor(part.Size.X * 300), 160, 480)
	local canvas = Vector2.new(px, math.max(40, math.floor(px * part.Size.Y / math.max(part.Size.X, 0.01))))
	local look = MIRROR_LOOK
	local gui = surface(part, "LiveMirror", canvas, look.brightness)
	local sky = box(gui, 0, 0, canvas.X, canvas.Y, Color3.new(1, 1, 1))
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(look.skyTop, look.skyLow) }, sky)
	local vp = new("ViewportFrame", {
		Name = "Mirror", BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2,
		Size = UDim2.fromScale(1, 1), Ambient = look.ambient, LightColor = look.light,
		LightDirection = Vector3.new(-0.3, -1, 0.25),
	}, gui)
	local cam = new("Camera", { FieldOfView = cfg.fov }, vp)
	vp.CurrentCamera = cam
	local wm = new("WorldModel", { Name = "WorldModel" }, vp) -- see buildScreen: moving parts is cheap here
	local world = new("Model", { Name = "World" }, wm)
	local cars = new("Model", { Name = "Cars" }, wm)
	local ground = vpPart(wm, look.ground)
	ground.Material = Enum.Material.Grass
	ground.Size = Vector3.new(1200, 0.2, 1200)
	local minSize = if lite then MIN_PART.lite else MIN_PART.rear
	return {
		part = part, cfg = cfg, gui = gui, vp = vp, cam = cam, world = world, cars = cars, ground = ground,
		minSize = minSize, maxParts = MIRROR_MAX_PARTS, static = {}, queue = {}, queued = {}, count = 0, carClones = {}, at = 0, stamp = 0,
	}
end

-- A grid index of every map part (spatial queries skip CanQuery = false parts, and ~9k map
-- parts are: trees, lamps, signals, some road pieces). Built once in the background at start
-- (chunked), then kept up to date as StreamingEnabled streams parts in and out.
local GRID = 64
local index = nil -- { cells = { [key] = { [part] = true } }, big = { [part] = true }, ready = bool }

local function cellsOf(p: BasePart): (number, number, number, number, number)
	local pos = p.Position
	local r = p.Size.Magnitude * 0.5
	return math.floor((pos.X - r) / GRID), math.floor((pos.X + r) / GRID), math.floor((pos.Z - r) / GRID), math.floor((pos.Z + r) / GRID), r
end

local function indexSet(p: Instance, on: boolean)
	if not p:IsA("BasePart") then
		return
	end
	local x0, x1, z0, z1, r = cellsOf(p)
	if r > 160 then
		index.big[p] = if on then true else nil
		return
	end
	for cx = x0, x1 do
		for cz = z0, z1 do
			local k = cx * 65536 + cz
			local c = index.cells[k]
			if on then
				if not c then
					c = {}
					index.cells[k] = c
				end
				c[p] = true
			elseif c then
				c[p] = nil
			end
		end
	end
end

local function buildIndex()
	if index then
		return
	end
	index = { cells = {}, big = {}, ready = false }
	task.spawn(function()
		local map = workspace:WaitForChild("Map", 30)
		if not map then
			return
		end
		map.DescendantAdded:Connect(function(d)
			indexSet(d, true)
		end)
		map.DescendantRemoving:Connect(function(d)
			indexSet(d, false)
		end)
		local all = map:GetDescendants()
		for i, d in all do
			indexSet(d, true)
			if i % 3000 == 0 then
				task.wait()
			end
		end
		index.ready = true
	end)
end

-- the map parts in the box behind the car (shared by every mirror)
local function queryBehind(here: Vector3, flat: Vector3, radius: number): { BasePart }
	if not (index and index.ready) then
		return {}
	end
	local frame = CFrame.lookAt(here, here + flat) -- -Z forward, so +Z is behind
	local half = Vector3.new(radius * 0.65, 90, radius * 0.5 + 15)
	local centre = frame * CFrame.new(0, 20, radius * 0.5 - 15)
	-- grid cells under the box's footprint
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local c = centre * Vector3.new(sx * half.X, 0, sz * half.Z)
			minX, maxX = math.min(minX, c.X), math.max(maxX, c.X)
			minZ, maxZ = math.min(minZ, c.Z), math.max(maxZ, c.Z)
		end
	end
	local out, seen = {}, {}
	local function test(p: BasePart)
		if seen[p] or not p.Parent then
			return
		end
		seen[p] = true
		local l = centre:PointToObjectSpace(p.Position)
		local r = p.Size.Magnitude * 0.5
		if math.abs(l.X) <= half.X + r and math.abs(l.Y) <= half.Y + r and math.abs(l.Z) <= half.Z + r then
			table.insert(out, p)
		end
	end
	for cx = math.floor(minX / GRID), math.floor(maxX / GRID) do
		for cz = math.floor(minZ / GRID), math.floor(maxZ / GRID) do
			local c = index.cells[cx * 65536 + cz]
			if c then
				for p in c do
					test(p)
				end
			end
		end
	end
	for p in index.big do
		test(p)
	end
	return out
end

-- Bring a mirror's static clones in line with the latest query (stamp = query number).
local function syncStatic(m: any, parts: { BasePart }, stamp: number, here: Vector3)
	local minSize = m.minSize
	local want = {}
	for _, p in parts do
		if p.Transparency < 0.95 and maxDim(p) >= minSize then
			table.insert(want, p)
		end
	end
	if #want > m.maxParts then
		-- keep the nearest (big parts count as near: distance minus their reach)
		local key = {}
		for _, p in want do
			key[p] = (p.Position - here).Magnitude - p.Size.Magnitude * 0.5
		end
		table.sort(want, function(a, b)
			return key[a] < key[b]
		end)
		for i = #want, m.maxParts + 1, -1 do
			want[i] = nil
		end
	end
	for _, p in want do
		do
			local rec = m.static[p]
			if rec then
				rec.seen = stamp
				if p.CFrame ~= rec.cf then -- a prop fell over, a gate moved
					rec.cf = p.CFrame
					rec.clone.CFrame = reflect(rec.cf)
				end
			else
				if not m.queued[p] then
					table.insert(m.queue, p)
				end
				m.queued[p] = stamp
			end
		end
	end
	for p, rec in m.static do
		if rec.seen ~= stamp then
			rec.clone:Destroy()
			m.static[p] = nil
			m.count -= 1
		end
	end
	-- nearest first (the queue is popped from the end); drop entries no longer wanted
	local q = {}
	for _, p in m.queue do
		if m.queued[p] == stamp then
			table.insert(q, p)
		else
			m.queued[p] = nil
		end
	end
	table.sort(q, function(a, b)
		return (a.Position - here).Magnitude > (b.Position - here).Magnitude
	end)
	m.queue = q
	m.stamp = stamp
end

-- Clone up to `budget` queued parts; returns how many were made.
local function drainQueue(m: any, budget: number): number
	local made = 0
	while made < budget and #m.queue > 0 do
		local p = table.remove(m.queue)
		m.queued[p] = nil
		if p.Parent and not m.static[p] then
			local c = visualClone(p)
			if c then
				c.CFrame = reflect(p.CFrame)
				c.Parent = m.world
				m.static[p] = { clone = c, cf = p.CFrame, seen = m.stamp }
				m.count += 1
				made += 1
			end
		end
	end
	return made
end

-- Vehicle sources near the car, nearest first: { model, pos } (traffic, police visuals,
-- other players' Roadsters).
local function vehicleSources(myCar: Model, here: Vector3, radius: number): { any }
	local out = {}
	local r2 = radius * radius
	local function consider(model: Instance?, pos: Vector3?)
		if model and pos then
			local d = pos - here
			local d2 = d.X * d.X + d.Z * d.Z
			if d2 <= r2 then
				table.insert(out, { model = model, pos = pos, d2 = d2 })
			end
		end
	end
	if TrafficController and TrafficController.debugActive then
		local ok, active = pcall(TrafficController.debugActive)
		if ok and type(active) == "table" then
			for _, inst in active do
				-- inst.cf: the pose (TrafficController leaves an out-of-view car's parts where they were)
				local p1 = inst.parts and inst.parts[1]
				if p1 and inst.model and inst.model.Parent then
					consider(inst.model, if inst.cf then inst.cf.Position else p1.Position)
				end
			end
		end
	end
	local fx = workspace:FindFirstChild("LocalEffects")
	local police = fx and fx:FindFirstChild("Police")
	if police then
		for _, v in police:GetChildren() do
			if v:IsA("Model") and v.PrimaryPart then
				consider(v, v.PrimaryPart.Position)
			end
		end
	end
	local cars = myCar.Parent
	if cars and CarVisualController then
		for _, c in cars:GetChildren() do
			if c ~= myCar and c:IsA("Model") and c:GetAttribute("Police") ~= true and c.PrimaryPart then
				local v = CarVisualController.visualOf(c)
				if v and v.Parent then
					consider(v, c.PrimaryPart.Position)
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.d2 < b.d2
	end)
	return out
end

-- A car clone: its visible parts (police lenses always kept), paired with their sources.
local function cloneCar(m: any, src: Model): any
	local holder = new("Model", { Name = "Car" }, nil)
	local list = {}
	for _, d in src:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local lens = d:GetAttribute("Lens") ~= nil
			if lens or maxDim(d) >= MIN_CAR_PART then
				local c = visualClone(d)
				if c then
					c.Parent = holder
					table.insert(list, { src = d, dst = c, lens = lens })
				end
			end
		end
	end
	holder.Parent = m.cars
	return { holder = holder, pairs = list, used = 0 }
end

local function poseCar(rec: any)
	for _, pr in rec.pairs do
		local s = pr.src
		if s.Parent then
			pr.dst.CFrame = reflect(s.CFrame)
			if pr.lens then
				pr.dst.Color = s.Color
			end
		end
	end
end

-- One mirror (~15 Hz): camera from the part's suggested view, vehicles re-posed.
local function updateMirror(m: any, me: CFrame, sources: { any }, tick: number)
	local here = me.Position
	local flat = flatLook(me)
	m.ground.CFrame = reflect(CFrame.new(here.X, here.Y - 0.6, here.Z))
	-- camera: the part's suggested view (Visuals attributes MirrorEye / MirrorLook, in the car's
	-- level ground frame: -Z forward), else at the mirror looking back (sides turned outward)
	local carFrame = CFrame.lookAt(here, here + flat)
	local cfg = m.cfg
	local eyeAttr, lookAttr = m.part:GetAttribute("MirrorEye"), m.part:GetAttribute("MirrorLook")
	local eye, back
	if typeof(eyeAttr) == "Vector3" and typeof(lookAttr) == "Vector3" and lookAttr.Magnitude > 0.01 then
		eye, back = carFrame:PointToWorldSpace(eyeAttr), lookAttr.Unit
	else
		local a = math.rad(cfg.yaw)
		eye, back = m.part.Position, Vector3.new(cfg.side * math.sin(a), cfg.pitch, math.cos(a)) -- +Z = behind
	end
	m.cam.CFrame = reflect(CFrame.lookAt(eye, eye + carFrame:VectorToWorldSpace(back)))
	-- vehicles behind the mirror
	local n = 0
	local function show(src: Model)
		local rec = m.carClones[src]
		if not rec then
			rec = cloneCar(m, src)
			m.carClones[src] = rec
		end
		rec.used = tick
		if rec.holder.Parent ~= m.cars then
			rec.holder.Parent = m.cars
		end
		poseCar(rec)
	end
	for _, s in sources do
		if n >= (m.maxCars or MIRROR_CARS) then
			break
		end
		if (s.pos - eye):Dot(flat) < 6 then
			n += 1
			show(s.model)
		end
	end
	for src, rec in m.carClones do
		if rec.used ~= tick then
			if not src.Parent then
				rec.holder:Destroy()
				m.carClones[src] = nil
			elseif rec.holder.Parent then
				rec.holder.Parent = nil -- cached for when it comes back
			end
		end
	end
	m.carsShown = n
end

-- Touch screens: the 3D view only (see the header).
local function setLayout(s: any, touch: boolean)
	if s.touch == touch then
		return
	end
	s.touch = touch
	for _, f in { s.side, s.speedBox } do
		f.Visible = not touch
	end
	for _, c in s.bar:GetChildren() do
		if c:IsA("GuiObject") then
			c.Visible = not touch
		end
	end
	if touch then
		s.pill.Visible = false
		s.last[s.pill] = nil
	end
end

local function isTouch(): boolean
	if CockpitScreenController.debugTouch ~= nil then
		return CockpitScreenController.debugTouch == true
	end
	if UserInputService:GetLastInputType() == Enum.UserInputType.Touch then
		return true
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and not UserInputService.GamepadEnabled
end

-- phones / tablets and the lowest graphics levels run LITE (see the LITE table)
local function liteDevice(): boolean
	if CockpitScreenController.debugLite ~= nil then
		return CockpitScreenController.debugLite == true
	end
	if isTouch() then
		return true
	end
	local ok, q = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel
	end)
	return ok and q ~= nil and q ~= Enum.SavedQualitySetting.Automatic and q.Value <= 3
end

local function setStatic(part: BasePart?, on: boolean)
	if not part then
		return
	end
	-- CarVisualController's LOD leaves the screens alone while this is set
	part:SetAttribute("LiveScreen", not on)
	for _, g in part:GetChildren() do
		if g:IsA("SurfaceGui") then
			g.Enabled = on
		end
	end
end

local function unmount()
	if not cur then
		return
	end
	if cur.scr then
		cur.scr.gui:Destroy()
		setStatic(cur.screen, true)
	end
	for _, m in cur.mirrors do
		m.gui:Destroy()
		setStatic(m.part, true)
	end
	cur = nil
end

local function mount(visual: Model)
	unmount()
	local theme = themeNow()
	COL = if theme == "Light" then LIGHT else DARK
	local screen = visual:FindFirstChild("CenterScreen", true)
	cur = {
		visual = visual, screen = if screen and screen:IsA("BasePart") then screen else nil, mirrors = {},
		live = false, textAt = 0, viewAt = 0, limitAt = 0, lift = 1.6, theme = theme, mirrorIx = 0,
	}
	if cur.screen then
		cur.scr = buildScreen(cur.screen)
	end
	local lite = liteDevice()
	cur.lite = lite
	for name, cfg in MIRRORS do
		local part = visual:FindFirstChild(name, true)
		if part and part:IsA("BasePart") then
			table.insert(cur.mirrors, buildMirror(part, cfg, lite))
		end
	end
	cur.hasMirrorParts = visual:FindFirstChild("MirrorRear", true) ~= nil
	cur.mirrorR = if lite then MIRROR_R_LITE else MIRROR_R
	cur.viewDt = if lite then LITE.viewDt else VIEW_DT
	cur.camDt = if lite then LITE.camDt else 0
	cur.mirrorDt = if lite then LITE.mirrorDt else MIRROR_DT
	if cur.scr then
		cur.scr.pool = if lite then LITE.pool else POOL
		cur.scr.roadR = if lite then LITE.roadR else ROAD_R
	end
	for _, m in cur.mirrors do
		m.maxCars = if lite then LITE.mirrorCars else MIRROR_CARS
		m.maxParts = if lite then MIRROR_MAX_PARTS_LITE else MIRROR_MAX_PARTS
		m.noMap = lite and not LITE.mirrorMap
	end
	cur.mirrorTick = 0
	cur.queries = 0
end

local function setLive(on: boolean)
	if not cur or cur.live == on then
		return
	end
	cur.live = on
	if cur.scr then
		setStatic(cur.screen, not on)
		cur.scr.gui.Enabled = on
	end
	for _, m in cur.mirrors do
		setStatic(m.part, not on)
		m.gui.Enabled = on
	end
end

local function gearLetter(state: any): string
	if not state.inCar then
		return "P"
	end
	local g = tonumber(state.gear) or 0
	if g < 0 then
		return "R"
	elseif g == 0 then
		return "N"
	end
	return "D"
end

-- Text, icons and the chase pill (10 Hz). `info` = { state, limit?, chase?, police? }.
local function updateText(s: any, info: any)
	local state = info.state
	local mph = math.floor(math.max(0, tonumber(state.speed) or 0) * (Config.MphPerStud or 1.25) + 0.5)
	local g = gearLetter(state)
	local L = s.last
	local pal = s.pal
	put(L, s.speed, "Text", tostring(mph))
	for name, label in s.prnd do
		put(L, label, "TextColor3", if name == g then pal.text else pal.muted)
		put(L, label, "FontFace", if name == g then F_BOLD else F_MED)
	end
	-- battery = jet energy
	local e = math.clamp(((tonumber(state.boostMeter) or 1) + (tonumber(state.flyMeter) or 1)) / 2, 0, 1)
	local p = math.floor(e * 100 + 0.5)
	put(L, s.pct, "Text", tostring(p) .. " %")
	put(L, s.battFill, "Size", UDim2.fromOffset(math.max(1, math.floor(22 * e + 0.5)), 8))
	put(L, s.battFill, "BackgroundColor3", if p <= 20 then pal.red else pal.text)
	-- nearby police
	local cops = info.police or 0
	put(L, s.police.pill, "Visible", cops > 0)
	if cops > 0 then
		put(L, s.police.n, "Text", tostring(cops))
	end
	-- speed limit sign
	put(L, s.sign, "Visible", info.limit ~= nil)
	if info.limit then
		put(L, s.limit, "Text", tostring(info.limit))
	end
	-- chase pill
	local ch = info.chase
	put(L, s.pill, "Visible", ch ~= nil and not s.touch)
	if ch and not s.touch then
		put(L, s.stars, "Text", string.rep(STAR, ch.stars))
		put(L, s.ctime, "Text", string.format("%d:%02d", ch.time // 60, ch.time % 60))
		put(L, s.earn, "Text", "+$" .. tostring(ch.earned))
		put(L, s.fine, "Text", MINUS .. "$" .. tostring(ch.fine))
	end
end

local function chaseInfo(): any
	local heat = tonumber(player:GetAttribute("Heat")) or 0
	if heat <= 0 then
		return nil
	end
	local stars = 2
	if ChaseConfig and ChaseConfig.difficulty then
		local ok, d = pcall(ChaseConfig.difficulty, player:GetAttribute("ChaseDifficulty"))
		if ok and type(d) == "table" and tonumber(d.Stars) then
			stars = d.Stars
		end
	end
	return {
		stars = math.clamp(stars, 1, 5),
		time = math.max(0, math.floor(tonumber(player:GetAttribute("ChaseTime")) or 0)),
		earned = math.floor(tonumber(player:GetAttribute("ChaseEarned")) or 0),
		fine = math.floor(tonumber(player:GetAttribute("ChaseFine")) or 0),
	}
end

-- police roof bar state: "red" / "blue" flashing in pursuit (~4 Hz), "off" on patrol
local function lightsFor(o: any, now: number): string?
	if o.kind ~= "police" then
		return nil
	end
	if not o.siren then
		return "off"
	end
	return if (now * 4) % 2 < 1 then "red" else "blue"
end

-- Centre 3D view (20 Hz). `me` = ground CFrame under your car; `others` = gathered list
-- (nearest first); dt = seconds since the last view update.
local function updateView(s: any, me: CFrame, others: { any }?, dt: number)
	local here = me.Position
	local flat = flatLook(me)
	local pal = s.pal
	if others then
		maybeRebuild(s, here, flat, here + flat * ROAD_AHEAD, s.roadR or ROAD_R)
	end
	-- camera: yaw only (level horizon), eased
	local yaw = math.atan2(-flat.X, -flat.Z)
	if s.yaw == nil then
		s.yaw = yaw
		s.camY = here.Y
	else
		local d = (yaw - s.yaw + math.pi) % (2 * math.pi) - math.pi
		s.yaw += d * math.min(1, dt * 7)
		s.camY += (here.Y - s.camY) * math.min(1, dt * 5)
	end
	local base = CFrame.new(here.X, s.camY, here.Z) * CFrame.Angles(0, s.yaw, 0)
	local eye = (base * CFrame.new(0, CAM_UP, CAM_BACK)).Position
	local target = (base * CFrame.new(0, 0, -CAM_LOOK)).Position
	local camCF = CFrame.lookAt(eye, target)
	s.cam.CFrame = camCF
	-- your car moves every frame; other cars, the road and the ripples only on full updates
	local now = os.clock()
	placeProxy(s.mine, me, pal.mine, nil, pal)
	if not others then
		return
	end
	local limit = s.pool or POOL
	for i = 1, POOL do
		local o = if i <= limit then others[i] else nil
		local px = s.proxies[i]
		if o and not px then
			px = newProxy(s.cars, pal)
			s.proxies[i] = px
		end
		if px then
			if o then
				placeProxy(px, o.cf, pal[o.kind] or pal.traffic, lightsFor(o, now), pal)
			else
				placeProxy(px, nil)
			end
		end
	end
	-- sensor ripples: concentric rings centred on your car on screen, drifting outward
	local p = camCF:PointToObjectSpace(here + Vector3.new(0, 1.5, 0))
	if p.Z < -0.1 then
		local k = (VIEW.Y / 2) / math.tan(math.rad(CAM_FOV) / 2)
		local cx = VIEW.X / 2 + (p.X / -p.Z) * k
		local cy = VIEW.Y / 2 - (p.Y / -p.Z) * k
		local phase = (now * 0.12) % 1
		local n = #s.rings
		for i, r in s.rings do
			local f = (i - 1 + phase) / n
			local rad = 30 + f * 520
			r.frame.Position = UDim2.fromOffset(cx, cy)
			r.frame.Size = UDim2.fromOffset(rad * 2, rad * 2)
			-- fade in near the car, fade out far away
			r.stroke.Transparency = math.clamp(0.25 + f * 0.75 + (if f < 0.08 then (0.08 - f) * 9 else 0), 0, 1)
		end
	end
end

-- Every other vehicle near `here`: AI police + players (workspace.Cars) and the traffic
-- TrafficController draws, nearest first, as { cf = ground CFrame, kind, siren }; plus the
-- number of police within POLICE_R.
local found = {}
local function gather(myCar: Model, here: Vector3, lift: number, chase: boolean): ({ any }, number)
	table.clear(found)
	local r2 = VIEW_R * VIEW_R
	local cops = 0
	local cars = myCar.Parent
	if cars then
		for _, m in cars:GetChildren() do
			if m == myCar or not m:IsA("Model") then
				continue
			end
			local pp = m.PrimaryPart
			if not pp then
				continue
			end
			local d = pp.Position - here
			local d2 = d.X * d.X + d.Z * d.Z
			local police = m:GetAttribute("Police") == true
			if police and not CopView.shows(m) then
				continue -- another player's cop (Shared/CopView)
			end
			if police and d2 < POLICE_R * POLICE_R then
				cops += 1
			end
			if d2 > r2 then
				continue
			end
			table.insert(found, {
				d2 = d2, cf = pp.CFrame * CFrame.new(0, -lift, 0),
				kind = if police then "police" else "player",
				siren = police and (chase or m:GetAttribute("Mode") == "pursuit"),
			})
		end
	end
	if TrafficController and TrafficController.debugActive then
		local ok, active = pcall(TrafficController.debugActive)
		if ok and type(active) == "table" then
			for _, inst in active do
				local p1 = inst.parts and inst.parts[1]
				local o1 = inst.offsets and inst.offsets[1]
				if not (p1 and o1) then
					continue
				end
				-- the pose, not the parts: an out-of-view car's parts aren't moved (TrafficController)
				local cf = inst.cf or p1.CFrame * o1:Inverse()
				local d = cf.Position - here
				local d2 = d.X * d.X + d.Z * d.Z
				if d2 <= r2 then
					table.insert(found, { d2 = d2, cf = cf, kind = "traffic", siren = false })
				end
			end
		end
	end
	table.sort(found, function(a, b)
		return a.d2 < b.d2
	end)
	return found, cops
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

-- chassis centre above the ground, measured while grounded (proxies sit on the road)
local function measureLift(car: Model, chassis: BasePart)
	local ex = { car }
	local lt = workspace:FindFirstChild("LocalTraffic")
	if lt then
		table.insert(ex, lt)
	end
	if player.Character then
		table.insert(ex, player.Character)
	end
	if cur.visual then
		table.insert(ex, cur.visual)
	end
	rayParams.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(chassis.Position, Vector3.new(0, -8, 0), rayParams)
	if hit then
		local l = chassis.Position.Y - hit.Position.Y
		if l > 0.3 and l < 5 then
			cur.lift += (l - cur.lift) * 0.5
		end
	end
end

-- Is the part (a screen / mirror) on screen? Views the player isn't looking at are disabled
-- and not updated, so they cost nothing.
local function onScreen(part: BasePart?): boolean
	if not part then
		return false
	end
	local cam = workspace.CurrentCamera
	if not cam then
		return true
	end
	local p, inView = cam:WorldToViewportPoint(part.Position)
	if inView then
		return true
	end
	if p.Z <= 0.05 then
		return false
	end
	local vs = cam.ViewportSize
	-- partly in view: allow the part's projected half size past the edges
	local pxPerStud = vs.Y / (2 * math.tan(math.rad(cam.FieldOfView) / 2) * p.Z)
	local m = part.Size.Magnitude * 0.5 * pxPerStud
	return p.X > -m and p.X < vs.X + m and p.Y > -m and p.Y < vs.Y + m
end

local function step()
	-- a live mirror shows the real cars behind you: while one is on screen the out-of-view movers
	-- (traffic, police bodies) keep moving everything (set below, read next frame)
	ViewCull.always = false
	local car = DriveController and DriveController.getCar and DriveController.getCar()
	local driving = car ~= nil and player:GetAttribute("ClientMode") == "Driving"
	local visual = if car and CarVisualController then CarVisualController.visualOf(car) else nil
	if not visual or not visual.Parent then
		if cur then
			unmount()
		end
		return
	end
	if not cur or cur.visual ~= visual or (cur.screen and not cur.screen.Parent) then
		mount(visual)
		if not cur then
			return
		end
	end
	local state = DriveController.state()
	local first = driving and state.camera == "First"
	setLive(first)
	if not first then
		return
	end
	local chassis = car.PrimaryPart
	local now = os.clock()
	local scrVis = cur.scr ~= nil and onScreen(cur.screen)
	if cur.scr and cur.scr.gui.Enabled ~= scrVis then
		cur.scr.gui.Enabled = scrVis
	end
	if now >= (cur.layoutAt or 0) then
		cur.layoutAt = now + 1
		-- day <-> night theme, side-mirror setting or late mirror parts: rebuild
		local mirrorsChanged = (visual:FindFirstChild("MirrorRear", true) ~= nil) ~= cur.hasMirrorParts
		if themeNow() ~= cur.theme or liteDevice() ~= cur.lite or mirrorsChanged then
			mount(visual)
			if not cur then
				return
			end
			setLive(true)
		end
		if cur.scr then
			setLayout(cur.scr, isTouch())
		end
	end
	if chassis and now - cur.limitAt >= LIMIT_DT then
		cur.limitAt = now
		cur.limit = speedLimit(chassis.Position)
		if state.grounded ~= false then
			measureLift(car, chassis)
		end
	end
	if scrVis and now - cur.textAt >= TEXT_DT then
		cur.textAt = now
		local chase = chaseInfo()
		cur.chase = chase ~= nil
		updateText(cur.scr, {
			state = state, limit = cur.limit, chase = chase, police = cur.police,
		})
	end
	if not chassis then
		return
	end
	local me = chassis.CFrame * CFrame.new(0, -cur.lift, 0)
	-- centre screen: camera + your car every frame (smooth; LITE: at most camDt), the rest at viewDt
	if scrVis then
		local full = now - cur.viewAt >= (cur.viewDt or VIEW_DT)
		if full or now - (cur.camAt or 0) >= (cur.camDt or 0) then
			local dt = math.min(0.25, now - (cur.camAt or now))
			cur.camAt = now
			local others = nil
			if full then
				cur.viewAt = now
				local cops
				others, cops = gather(car, chassis.Position, cur.lift, cur.chase == true)
				cur.police = cops
				cur.others = #others
			end
			updateView(cur.scr, me, others, dt)
		end
	else
		cur.camAt = nil
	end
	-- mirrors: shared map query behind the car, a clone budget per frame, one mirror per frame
	local nm = #cur.mirrors
	local mirrorsOn = false
	for _, m in cur.mirrors do
		local on = CockpitScreenController.debugMirrors ~= false and onScreen(m.part)
		if m.gui.Enabled ~= on then
			m.gui.Enabled = on
		end
		mirrorsOn = mirrorsOn or on
	end
	if nm > 0 and mirrorsOn then
		ViewCull.always = true
		local t0 = os.clock()
		local here, flat = me.Position, flatLook(me)
		local q = cur.mq
		if not q or now - q.at > MIRROR_EVERY or Vector2.new(here.X - q.pos.X, here.Z - q.pos.Z).Magnitude > MIRROR_MOVE
			or math.abs(here.Y - q.pos.Y) > 10 or flat:Dot(q.look) < math.cos(MIRROR_TURN) then
			local parts = queryBehind(here, flat, cur.mirrorR)
			cur.queries += 1
			cur.mq = { at = now, pos = here, look = flat, n = #parts }
			for _, m in cur.mirrors do
				if not m.noMap then
					syncStatic(m, parts, cur.queries, here)
				end
			end
		end
		local budget = CLONE_BUDGET
		for _, m in cur.mirrors do
			budget -= drainQueue(m, budget)
			if budget <= 0 then
				break
			end
		end
		cur.mirrorIx = cur.mirrorIx % nm + 1
		local m = cur.mirrors[cur.mirrorIx]
		if now - m.at >= (cur.mirrorDt or MIRROR_DT) then
			m.at = now
			if not cur.srcAt or now - cur.srcAt >= (cur.mirrorDt or MIRROR_DT) then
				cur.sources = vehicleSources(car, here, cur.mirrorR)
				cur.srcAt = now
			end
			cur.mirrorTick += 1
			updateMirror(m, me, cur.sources, cur.mirrorTick)
		end
		cur.mirrorMs = (cur.mirrorMs or 0) * 0.95 + (os.clock() - t0) * 1000 * 0.05
	end
end

-- Studio test hook: what the live views draw right now.
function CockpitScreenController.debugStats(): any
	if not cur then
		return { mounted = false }
	end
	local out = { mounted = true, live = cur.live, theme = cur.theme, others = cur.others, police = cur.police, lift = cur.lift, limit = cur.limit, mirrors = {} }
	local s = cur.scr
	if s then
		local shown = 0
		for _, px in s.proxies do
			if px.shown then
				shown += 1
			end
		end
		out.proxiesShown, out.pieces, out.touch = shown, s.piecesShown, s.touch
	end
	for _, m in cur.mirrors do
		out.mirrors[m.part.Name] = { static = m.count, queued = #m.queue, cars = m.carsShown, minSize = m.minSize }
	end
	out.mirrorMs = cur.mirrorMs
	out.mapParts = cur.mq and cur.mq.n
	out.queries = cur.queries
	return out
end

function CockpitScreenController:Init() end

function CockpitScreenController:Start()
	local ok, dc = pcall(require, script.Parent:WaitForChild("DriveController"))
	DriveController = if ok then dc else nil
	local ok2, cvc = pcall(require, script.Parent:WaitForChild("CarVisualController"))
	CarVisualController = if ok2 then cvc else nil
	local tc = script.Parent:FindFirstChild("TrafficController")
	if tc then
		local ok4, r = pcall(require, tc)
		TrafficController = if ok4 then r else nil
	end
	ChaseConfig = optional("ChaseConfig")
	RoadNetwork = optional("RoadNetwork")
	TrafficCars = optional("TrafficCars")
	if ChaseConfig and ChaseConfig.Traffic and tonumber(ChaseConfig.Traffic.Scale) then
		TrafficScale = ChaseConfig.Traffic.Scale
	end
	if not (DriveController and CarVisualController) then
		warn("[CockpitScreenController] DriveController / CarVisualController missing")
		return
	end
	buildIndex() -- background, chunked: the mirrors' map index
	local pausedUntil = 0
	-- after the camera and traffic (RoadsterTraffic at Last - 2), so every pose is this frame's
	RunService:BindToRenderStep("CockpitScreen", Enum.RenderPriority.Last.Value, function()
		if os.clock() < pausedUntil then
			return
		end
		local okStep, err = pcall(step)
		if not okStep then
			warn("[CockpitScreenController] " .. tostring(err))
			pcall(unmount)
			pausedUntil = os.clock() + 5 -- never spam: retry a few seconds later
		end
	end)
end

return CockpitScreenController
