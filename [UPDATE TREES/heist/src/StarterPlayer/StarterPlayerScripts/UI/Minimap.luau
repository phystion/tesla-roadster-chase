--!strict
-- Minimap (heist, MAP; replaces the game's UI/Minimap): the north-up map window top-right of the HUD.
-- The look: a raised bezel (a darker lip under it, a soft shadow, lit from the top, its rim a darker shade of it)
-- round a map window sunk into it. In the window the real ground (UI/MapData via UI/MapLayers: water, sand, forest,
-- parks, plazas, buildings), the roads (a dark casing under every road, highways wider and lighter, flyovers on
-- top), one canvas that slides under a fixed navigation arrow (you: your car while driving, your character on
-- foot). North stays up, with N, E, S, W on the bezel (a turning window could not clip). Police cars
-- (workspace.Cars models with attribute Police; only the ones Shared/CopView shows this player) are red dots,
-- other players silver dots, your parked car a white square (on foot), all pinned to the rim when out of range.
-- The rim goes red in a chase (heat > 0). Clicking / tapping the map opens the full map (UI/WorldMap).
-- Hidden while the LocalPlayer attribute TalkActive is true (a conversation owns the screen).
-- The places on it (district badges, MapMarkers) are UI/MinimapPOI's, mounted through Minimap:hook.
-- API (the HUD's): Minimap.new(ui, parent, size, pos, anchor), :update(heat) (~15 Hz), :destroy()
-- Fields other code reads: root (the Frame named "Minimap" under the HUD root; Size = size x size offset, as before),
--   size, range (studs from the centre to the window's edge), k (px per stud), canvas (the sliding frame), rim (the
--   bezel's UIStroke), arrow, dots; and for MinimapPOI: window (the clipping frame), half (its half size), marks
--   (a layer on the canvas), overlay (a layer over it), hereX / hereZ (the world spot at the centre), X0 / Z0 / W / H
--   (the world rect the canvas covers), hook(fn) (fn(self) after every update).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local MapLayers = require(script.Parent:WaitForChild("MapLayers"))
local CopView = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CopView"))

local C = UIKit.C
local frame, corner, stroke, new = UIKit.frame, UIKit.corner, UIKit.stroke, UIKit.new

local Minimap = {}
Minimap.__index = Minimap

local BEZEL = Color3.fromRGB(30, 34, 41)
local LIP = Color3.fromRGB(12, 14, 17)
local RIM = Color3.fromRGB(15, 17, 21) -- a darker shade of the bezel
local RIM_HOVER = Color3.fromRGB(150, 156, 166)
local ARROW = Color3.fromRGB(246, 248, 250)
local ARROW_EDGE = Color3.fromRGB(12, 14, 18)
local TILE_MOVE = 48 -- studs the centre moves before the tiles in view are checked again
local TILE_BUDGET = 1 -- tiles built per update at most (a tile is 1-3 ms on the dev PC; the first view fills in over a few updates)

local player = Players.LocalPlayer

local function worldPos(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		local ok, cf = pcall(function()
			return inst:GetPivot()
		end)
		return if ok then cf.Position else nil
	end
	return nil
end

-- A thick bar from (x0, y0) to (x1, y1), px from the holder's centre.
local function bar(h: Instance, color: Color3, t: number, x0: number, y0: number, x1: number, y1: number, z: number): any
	local dx, dy = x1 - x0, y1 - y0
	local b = frame(h, {
		BackgroundTransparency = 0, BackgroundColor3 = color, Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + t * 0.5, t),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (x0 + x1) / 2, 0.5, (y0 + y1) / 2),
		Rotation = math.deg(math.atan2(dy, dx)), ZIndex = z,
	})
	corner(b, math.max(1, math.floor(t * 0.35)))
	return b
end

-- The navigation arrow: a bold chevron (white over a dark copy a little bigger, so it has an edge on any ground)
-- over a soft glow. Points up; the holder turns with your heading.
local function navArrow(parent: Instance, a: number): any
	local h = frame(parent, {
		Name = "Player", Size = UDim2.fromOffset(a, a), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 70,
	})
	local glow = UIKit.circle(h, math.floor(a * 1.55), { Name = "Glow", BackgroundTransparency = 0.8, BackgroundColor3 = C.cyan, ZIndex = 70 })
	glow.Position = UDim2.new(0.5, 0, 0.5, 1)
	local tip, back, notch = -a * 0.46, a * 0.4, a * 0.14
	local wing = a * 0.38
	local t = math.max(3, math.floor(a * 0.3 + 0.5))
	for _, layer in { { ARROW_EDGE, t + 3, 71 }, { ARROW, t, 72 } } do
		local col, th, z = layer[1], layer[2], layer[3]
		bar(h, col, th, 0, tip, -wing, back, z)
		bar(h, col, th, 0, tip, wing, back, z)
		bar(h, col, math.max(2, th - 2), -wing * 0.42, notch, wing * 0.42, notch, z)
	end
	return h
end

Minimap.navArrow = navArrow -- (UI/WorldMap draws you with it too)

function Minimap.new(ui: any, parent: Instance, size: number, pos: UDim2, anchor: Vector2): any
	local self = setmetatable({}, Minimap) :: any
	self.ui = ui
	self.size = size
	self.conns = {}
	self.dots = {}
	self.hooks = {}
	local P = ui.phone
	self.range = if P then 380 else 460 -- studs from the centre to the window's edge (as before)
	local B = if P then 4 else 5 -- the bezel
	local R = if P then 9 else 12
	local win = size - 2 * B
	self.win = win
	self.half = win / 2
	local X0, Z0, X1, Z1 = MapLayers.world()
	local cw = math.floor((X1 - X0) * self.half / self.range + 0.5)
	self.k = cw / (X1 - X0)
	local ch = math.floor((Z1 - Z0) * self.k + 0.5)
	self.X0, self.Z0, self.W, self.H = X0, Z0, X1 - X0, Z1 - Z0
	self.hereX, self.hereZ = 0, 0

	local root = frame(parent, { Name = "Minimap", Size = UDim2.fromOffset(size, size), Position = pos, AnchorPoint = anchor })
	self.root = root
	-- everything inside one frame, so TalkActive can hide it without touching root.Visible (the HUD owns that)
	local body = frame(root, { Name = "Body", Size = UDim2.fromScale(1, 1) })
	self.body = body
	-- soft shadow: three widening frames, fading out
	for i, tr in { 0.7, 0.82, 0.9 } do
		local sh = frame(body, {
			Name = "Shadow", BackgroundTransparency = tr, BackgroundColor3 = Color3.new(0, 0, 0),
			Size = UDim2.new(1, i * 2, 1, i * 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 3), ZIndex = 1,
		})
		corner(sh, R + i)
	end
	local lip = frame(body, {
		Name = "Lip", BackgroundTransparency = 0, BackgroundColor3 = LIP, Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 2), ZIndex = 2,
	})
	corner(lip, R)
	local bez = frame(body, { Name = "Bezel", BackgroundTransparency = 0, BackgroundColor3 = BEZEL, Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	corner(bez, R)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(0.72, 0.72, 0.72)) }, bez)
	local rim = stroke(bez, RIM, 1.5)
	rim.BorderStrokePosition = Enum.BorderStrokePosition.Center
	self.rim = rim
	self.bezelFrame = bez

	-- the map window, sunk into the bezel
	local window = frame(body, {
		Name = "Window", BackgroundTransparency = 0, BackgroundColor3 = MapLayers.C.land, Size = UDim2.fromOffset(win, win),
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ClipsDescendants = true, ZIndex = 4,
	})
	corner(window, 3)
	self.window = window
	self.canvas = frame(window, { Name = "Canvas", Size = UDim2.fromOffset(cw, ch), ZIndex = 1 })
	self.layers = MapLayers.new(self.canvas)
	self.marks = frame(self.canvas, { Name = "Marks", Size = UDim2.fromScale(1, 1), ZIndex = 40 })
	self.overlay = frame(window, { Name = "Overlay", Size = UDim2.fromScale(1, 1), ZIndex = 50 })
	self.dotLayer = frame(self.overlay, { Name = "Dots", Size = UDim2.fromScale(1, 1), ZIndex = 60 })
	-- the window's top edge in the bezel's shadow (depth)
	local shade = frame(window, {
		Name = "Shade", BackgroundTransparency = 0, BackgroundColor3 = Color3.new(0, 0, 0), Size = UDim2.new(1, 0, 0, math.max(5, math.floor(win * 0.05))), ZIndex = 90,
	})
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.45, 1) }, shade)
	self.arrow = navArrow(self.overlay, if P then 15 else 19)

	-- the compass: N, E, S and W on the bezel (north is always up; user, 2026-11-06: "Why is there only N on map",
	-- then "Add E, S and W")
	for _, c in { { "North", "N", 0.5, 0 }, { "East", "E", 1, 0.5 }, { "South", "S", 0.5, 1 }, { "West", "W", 0, 0.5 } } do
		local sx, sy = c[3], c[4]
		local pill = frame(body, {
			Name = c[1], BackgroundTransparency = 0, BackgroundColor3 = BEZEL, Size = UDim2.fromOffset(if P then 13 else 15, if P then 11 else 13),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(sx, if sx == 0 then B * 0.5 elseif sx == 1 then -B * 0.5 else 0, sy, if sy == 0 then B * 0.5 elseif sy == 1 then -B * 0.5 else 0),
			ZIndex = 6,
		})
		corner(pill, 4)
		local ns = stroke(pill, RIM, 1)
		ns.BorderStrokePosition = Enum.BorderStrokePosition.Center
		local nl = UIKit.label(pill, c[2], if P then 9 else 10, UIKit.F.label, if c[2] == "N" then C.silver else C.muted, { TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 7 })
		nl.Size = UDim2.fromScale(1, 1)
	end

	-- click / tap: the full map
	local btn = new("TextButton", {
		Name = "Open", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), ZIndex = 20, Selectable = false,
	}, body)
	btn.SelectionImageObject = UIKit.blank
	self.button = btn
	table.insert(self.conns, btn.Activated:Connect(function()
		UIKit.sound("click", btn)
		local ok, WorldMap = pcall(function()
			return require(script.Parent:WaitForChild("WorldMap") :: any) :: any
		end)
		if ok and WorldMap and WorldMap.open then
			WorldMap.open()
		end
	end))
	table.insert(self.conns, btn.MouseEnter:Connect(function()
		self.hover = true
		UIKit.sound("hover")
	end))
	table.insert(self.conns, btn.MouseLeave:Connect(function()
		self.hover = false
	end))

	-- a conversation hides the map
	local function talk()
		local on = typeof(player) == "Instance" and player:GetAttribute("TalkActive") == true
		body.Visible = not on
	end
	if typeof(player) == "Instance" then
		table.insert(self.conns, player:GetAttributeChangedSignal("TalkActive"):Connect(talk))
	end
	talk()
	return self
end

-- fn(minimap) after every update (MinimapPOI places its pinned badges with it).
function Minimap:hook(key: string, fn: ((any) -> ())?)
	self.hooks[key] = fn
end

-- px from the window's centre of a world spot
function Minimap:toWindow(x: number, z: number): (number, number)
	return (x - self.hereX) * self.k, (z - self.hereZ) * self.k
end

function Minimap:dot(i: number, color: Color3, d: number, square: boolean): any
	local dot = self.dots[i]
	if not dot then
		dot = frame(self.dotLayer, { BackgroundTransparency = 0, Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 61 })
		dot:SetAttribute("Square", false)
		corner(dot, "full")
		local st = stroke(dot, C.charcoal, 1.5)
		st.BorderStrokePosition = Enum.BorderStrokePosition.Center
		self.dots[i] = dot
	end
	local ui = self.ui
	ui:_put(dot, "BackgroundColor3", color)
	ui:_put(dot, "Size", UDim2.fromOffset(d, d))
	ui:_put(dot, "Visible", true)
	if dot:GetAttribute("Square") ~= square then
		dot:SetAttribute("Square", square)
		local cr = dot:FindFirstChildOfClass("UICorner")
		if cr then
			cr.CornerRadius = if square then UDim.new(0, 2) else UDim.new(1, 0)
		end
	end
	return dot
end

-- Where you are and where you face: your car while driving, your character on foot, else the camera.
function Minimap:pose(): (Vector3, Vector3)
	if self.debugPose then
		return self.debugPose[1], self.debugPose[2] -- (edit-mode previews)
	end
	local cars = self.ui:_cars()
	local mine = cars and typeof(player) == "Instance" and cars:FindFirstChild("Roadster_" .. player.UserId)
	local driving = not (typeof(player) == "Instance" and player:GetAttribute("ClientMode") == "OnFoot")
	if mine and mine:IsA("Model") and driving then
		local ok, pivot = pcall(function()
			return mine:GetPivot()
		end)
		if ok then
			return pivot.Position, pivot.LookVector
		end
	end
	if typeof(player) == "Instance" then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp.Position, hrp.CFrame.LookVector
		end
	end
	local cam = workspace.CurrentCamera
	if cam then
		return cam.Focus.Position, cam.CFrame.LookVector
	end
	return Vector3.zero, Vector3.new(0, 0, -1)
end

-- Called by the HUD at ~15 Hz.
function Minimap:update(heat: number)
	local ui = self.ui
	local here, look = self:pose()
	self.hereX, self.hereZ = here.X, here.Z
	local k, half = self.k, self.half
	local ox = math.floor(half - (here.X - self.X0) * k + 0.5)
	local oz = math.floor(half - (here.Z - self.Z0) * k + 0.5)
	if ox ~= self.ox or oz ~= self.oz then
		self.ox, self.oz = ox, oz
		self.canvas.Position = UDim2.fromOffset(ox, oz)
	end
	-- the tiles in view (the window's corners reach range * sqrt 2), checked again after a move or while some are
	-- still to be built
	local tx, tz = self.tileX, self.tileZ
	if self.tilesPending or not tx or math.abs(here.X - tx) > TILE_MOVE or math.abs(here.Z - tz) > TILE_MOVE then
		self.tileX, self.tileZ = here.X, here.Z
		local r = self.range * 1.45 + TILE_MOVE
		self.tilesPending = self.layers:show(here.X - r, here.Z - r, here.X + r, here.Z + r, TILE_BUDGET)
	end
	local rot = math.floor(math.deg(math.atan2(look.X, -look.Z)) * 2 + 0.5) / 2
	if rot ~= self.arrowRot then
		self.arrowRot = rot
		self.arrow.Rotation = rot
	end
	ui:_put(self.rim, "Color", if heat > 0 then C.red elseif self.hover then RIM_HOVER else RIM)
	ui:_put(self.rim, "Thickness", if heat > 0 then 2 else 1.5)

	-- dots: police (this player's, Shared/CopView), other players, my parked car (on foot)
	local n = 0
	local edge = half - 5
	local P = ui.phone
	local function put(p: Vector3, color: Color3, d: number, square: boolean?)
		n += 1
		local dot = self:dot(n, color, d, square == true)
		local rx, rz = (p.X - here.X) * k, (p.Z - here.Z) * k
		local m = math.max(math.abs(rx), math.abs(rz))
		local out = m > edge
		if out then
			rx, rz = rx / m * edge, rz / m * edge
		end
		ui:_put(dot, "BackgroundTransparency", if out then 0.35 else 0)
		ui:_put(dot, "Position", UDim2.new(0.5, math.floor(rx + 0.5), 0.5, math.floor(rz + 0.5)))
	end
	local cars = ui:_cars()
	local driving = not (typeof(player) == "Instance" and player:GetAttribute("ClientMode") == "OnFoot")
	local mine = cars and typeof(player) == "Instance" and cars:FindFirstChild("Roadster_" .. player.UserId)
	if cars then
		for _, car in cars:GetChildren() do
			if car:IsA("Model") then
				if car:GetAttribute("Police") == true then
					if CopView.shows(car) then
						local p = worldPos(car)
						if p then
							put(p, C.red, if P then 7 else 8)
						end
					end
				elseif car == mine and not driving then
					local p = worldPos(car)
					if p then
						put(p, C.white, if P then 7 else 8, true)
					end
				end
			end
		end
	end
	if typeof(player) == "Instance" then
		for _, other in Players:GetPlayers() do
			if other ~= player then
				local p: Vector3? = nil
				local seatCar = other:GetAttribute("SeatCar")
				local car = cars and seatCar and cars:FindFirstChild("Roadster_" .. tostring(seatCar))
				if car then
					p = worldPos(car)
				else
					local hrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
					p = if hrp and hrp:IsA("BasePart") then hrp.Position else nil
				end
				if p then
					put(p, C.silver, if P then 6 else 7)
				end
			end
		end
	end
	for i = n + 1, #self.dots do
		ui:_put(self.dots[i], "Visible", false)
	end
	for _, fn in self.hooks do
		local ok, err = pcall(fn, self)
		if not ok then
			warn("[Minimap] hook", err)
		end
	end
end

function Minimap:destroy()
	for _, c in self.conns do
		c:Disconnect()
	end
	self.conns = {}
	self.hooks = {}
	self.layers:destroy()
	self.root:Destroy()
end

return Minimap
