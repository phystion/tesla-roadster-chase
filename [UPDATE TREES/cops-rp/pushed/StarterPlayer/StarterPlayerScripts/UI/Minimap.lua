--!strict
-- Minimap: north-up radar, top-right of the HUD. Roads are thin rotated Frames built once
-- from Shared.RoadNetwork (retried every few seconds until the module exists); stunts (tag StuntGate, first gate of each) are silver
-- diamonds, all on one canvas that slides under a fixed player arrow. Police cars
-- (workspace.Cars models with attribute Police; only the ones Shared/CopView shows this player) are
-- red dots, other players silver dots,
-- pinned to the rim when out of range. The radar is north-up so ClipsDescendants works
-- (a rotated clip container would stop clipping).
-- On foot (2026-10-20): the arrow follows you (your car while driving, your character on
-- foot); on foot your parked car is a small white square. AI police red, other players
-- silver (in their car or on foot).
local CollectionService = game:GetService("CollectionService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local CopView = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("CopView"))
local C = UIKit.C
local frame, corner, stroke = UIKit.frame, UIKit.corner, UIKit.stroke

local Minimap = {}
Minimap.__index = Minimap

-- COPS RP (local copy only, 2026-11-06): a cop's calls as large yellow circles (Controllers/CopsController's pings; pinned to the rim
-- when out of range), cops as blue dots for everyone, PLAYER CHASE thieves as yellow dots for cops
local COP_BLUE = Color3.fromRGB(70, 140, 255)
local PING_YELLOW = Color3.fromRGB(255, 206, 46)
local copsCtl: any = nil
local copsTry = -math.huge
local function cops(): any
	if copsCtl == nil and os.clock() - copsTry > 2 then
		copsTry = os.clock()
		local folder = script.Parent.Parent:FindFirstChild("Controllers")
		local m = folder and folder:FindFirstChild("CopsController")
		if m then
			local ok, mod = pcall(require, m)
			copsCtl = if ok and type(mod) == "table" then mod else nil
		end
	end
	return copsCtl
end

local ROAD_STYLE = {
	highway = { color = Color3.fromRGB(150, 156, 166), t = 0.15 },
	road = { color = Color3.fromRGB(96, 102, 112), t = 0.1 },
	dirt = { color = Color3.fromRGB(120, 104, 80), t = 0.25 },
}

function Minimap.new(ui: any, parent: Instance, size: number, pos: UDim2, anchor: Vector2): any
	local self = setmetatable({}, Minimap) :: any
	self.ui = ui
	self.size = size
	self.range = if ui.phone then 380 else 460 -- studs from centre to edge
	self.k = (size / 2) / self.range
	self.conns = {}
	self.icons = {}
	self.dots = {}
	local root = frame(parent, {
		Name = "Minimap", Size = UDim2.fromOffset(size, size), Position = pos, AnchorPoint = anchor,
		BackgroundTransparency = 0.2, BackgroundColor3 = C.charcoal, ClipsDescendants = true,
	})
	corner(root, 8)
	self.rim = stroke(root, C.hair, 1.5)
	self.root = root
	self.canvas = frame(root, { Name = "Canvas", Size = UDim2.fromOffset(0, 0) })
	self.roads = frame(self.canvas, { Name = "Roads", Size = UDim2.fromOffset(0, 0) })
	self.zoneLayer = frame(self.canvas, { Name = "Zones", Size = UDim2.fromOffset(0, 0), ZIndex = 2 }) -- (COPS RP: the calls' circles)
	self.zones = {}
	self.marks = frame(self.canvas, { Name = "Marks", Size = UDim2.fromOffset(0, 0), ZIndex = 2 })
	self.dotLayer = frame(root, { Name = "Dots", Size = UDim2.fromScale(1, 1), ZIndex = 3 })
	-- Player arrow (fixed at the centre, rotated by heading).
	local arrow = UIKit.circle(root, 18, { Name = "Player", BackgroundTransparency = 0.1, BackgroundColor3 = C.charcoal, ZIndex = 4 })
	stroke(arrow, C.white, 1.5)
	UIKit.chevron(arrow, "up", 16, 4, C.white, UDim2.new(0.5, 0, 0.5, -2))
	self.arrow = arrow
	-- Faint range ring.
	local ring = UIKit.circle(root, size * 0.5, { ZIndex = 1 })
	stroke(ring, C.hair, 1, 0.5)

	self:tryRoads()
	-- (no hideout markers: chases can't be escaped any more, 2026-10-20)
	self:watchTag("StuntGate", function(inst: Instance): any
		local order = inst:GetAttribute("Order")
		if order ~= nil and order ~= 1 then
			return nil
		end
		local icon = frame(self.marks, {
			Name = "Stunt", BackgroundTransparency = 0, BackgroundColor3 = C.silver, Size = UDim2.fromOffset(8, 8),
			AnchorPoint = Vector2.new(0.5, 0.5), Rotation = 45,
		})
		stroke(icon, C.charcoal, 1.5)
		return icon
	end)
	return self
end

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

function Minimap:place(obj: any, p: Vector3)
	obj.Position = UDim2.fromOffset(p.X * self.k, p.Z * self.k)
end

function Minimap:watchTag(tag: string, make: (Instance) -> any)
	local function add(inst: Instance)
		if self.icons[inst] then
			return
		end
		local p = worldPos(inst)
		if not p then
			return
		end
		local icon = make(inst)
		if icon then
			self:place(icon, p)
			self.icons[inst] = icon
		end
	end
	for _, inst in CollectionService:GetTagged(tag) do
		add(inst)
	end
	table.insert(self.conns, CollectionService:GetInstanceAddedSignal(tag):Connect(add))
	table.insert(self.conns, CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		local icon = self.icons[inst]
		if icon then
			icon:Destroy()
			self.icons[inst] = nil
		end
	end))
end

-- Roads from RoadNetwork: Nodes = {name = Vector3}, Edges = {{a, b, kind, lanes}}.
function Minimap:tryRoads()
	if self.roadsBuilt then
		return
	end
	self.lastRoadTry = os.clock()
	local RN = UIKit.optional("RoadNetwork")
	if type(RN) ~= "table" or type(RN.Nodes) ~= "table" or type(RN.Edges) ~= "table" then
		return
	end
	self.roadsBuilt = true
	local k = self.k
	for _, e in RN.Edges do
		local a = RN.Nodes[e.a or e[1]]
		local b = RN.Nodes[e.b or e[2]]
		if typeof(a) == "Vector3" and typeof(b) == "Vector3" then
			local kind = e.kind or "road"
			local style = ROAD_STYLE[kind] or ROAD_STYLE.road
			local lanes = tonumber(e.lanes) or 2
			local w = if kind == "dirt" then 2 elseif lanes >= 6 then 4 elseif lanes >= 4 then 3 else 2
			local dx, dz = (b.X - a.X) * k, (b.Z - a.Z) * k
			local len = math.sqrt(dx * dx + dz * dz)
			local seg = frame(self.roads, {
				BackgroundTransparency = style.t, BackgroundColor3 = style.color,
				Size = UDim2.fromOffset(len + w, w), AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset((a.X + b.X) * 0.5 * k, (a.Z + b.Z) * 0.5 * k),
				Rotation = math.deg(math.atan2(dz, dx)),
			})
			corner(seg, "full")
		end
	end
end

function Minimap:dot(i: number, color: Color3, d: number): any
	local dot = self.dots[i]
	if not dot then
		dot = frame(self.dotLayer, { BackgroundTransparency = 0, Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5) })
		corner(dot, "full")
		stroke(dot, C.charcoal, 1.5)
		self.dots[i] = dot
	end
	dot.BackgroundColor3 = color
	dot.Size = UDim2.fromOffset(d, d)
	dot.Visible = true
	return dot
end

-- Called by the HUD at ~15 Hz.
function Minimap:update(heat: number)
	if not self.roadsBuilt and os.clock() - (self.lastRoadTry or 0) > 4 then
		self:tryRoads()
	end
	local player = self.ui.player
	local cars = self.ui:_cars()
	local mine = cars and player and cars:FindFirstChild("Roadster_" .. player.UserId)
	local driving = not (typeof(player) == "Instance" and player:GetAttribute("ClientMode") == "OnFoot")
	local cf: CFrame?
	if mine and mine:IsA("Model") and driving then
		local ok, pivot = pcall(function()
			return mine:GetPivot()
		end)
		if ok then
			cf = pivot
		end
	end
	if not cf and player and typeof(player) == "Instance" then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			cf = root.CFrame
		end
	end
	if not cf then
		local cam = workspace.CurrentCamera
		cf = if cam then CFrame.new(cam.Focus.Position) * (cam.CFrame - cam.CFrame.Position) else CFrame.new()
	end
	local here = (cf :: CFrame).Position
	local look = (cf :: CFrame).LookVector
	local half = self.size / 2
	local k = self.k
	self.canvas.Position = UDim2.fromOffset(half - here.X * k, half - here.Z * k)
	self.arrow.Rotation = math.deg(math.atan2(look.X, -look.Z))
	self.ui:_put(self.rim, "Color", if heat > 0 then C.red else C.hair)

	local n = 0
	local function put(p: Vector3, color: Color3, d: number, square: boolean?)
		n += 1
		local dot = self:dot(n, color, d)
		local cr = dot:FindFirstChildOfClass("UICorner")
		if cr then
			cr.CornerRadius = if square then UDim.new(0, 2) else UDim.new(1, 0)
		end
		local rx, rz = (p.X - here.X) * k, (p.Z - here.Z) * k
		local dist = math.sqrt(rx * rx + rz * rz)
		local edge = half - 5
		if dist > edge then
			rx, rz = rx / dist * edge, rz / dist * edge
			dot.BackgroundTransparency = 0.35
		else
			dot.BackgroundTransparency = 0
		end
		dot.Position = UDim2.fromOffset(half + rx, half + rz)
	end
	if cars then
		for _, car in cars:GetChildren() do
			if car:IsA("Model") then
				local p = worldPos(car)
				if not p then
					continue
				end
				if car:GetAttribute("Police") == true then
					-- AI police: only the ones this player sees (Shared/CopView, 2026-10-29: your own cops,
					-- the driver's as a passenger, patrols)
					if CopView.shows(car) then
						put(p, C.red, 7)
					end
				elseif car == mine and not driving then
					put(p, C.white, 7, true) -- my parked car
				end
			end
		end
	end
	if player and typeof(player) == "Instance" then
		local Players = game:GetService("Players")
		for _, other in Players:GetPlayers() do
			if other == player then
				continue
			end
			local p: Vector3? = nil
			local seatCar = other:GetAttribute("SeatCar")
			local car = cars and seatCar and cars:FindFirstChild("Roadster_" .. tostring(seatCar))
			if car then
				p = worldPos(car)
			else
				local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
				p = if root and root:IsA("BasePart") then root.Position else nil
			end
			if p then
				-- COPS RP: cops blue for everyone; for a cop, PLAYER CHASE thieves yellow (a little bigger)
				if other:GetAttribute("Role") == "Cop" then
					put(p, COP_BLUE, 7)
				elseif player:GetAttribute("Role") == "Cop" and other:GetAttribute("ChaseDifficulty") == "Player" then
					put(p, PING_YELLOW, 8)
				else
					put(p, C.silver, 6)
				end
			end
		end
	end
	-- COPS RP: a cop's calls, each a large yellow circle where the thief is somewhere inside; out of range a yellow pin on the rim
	local ctl = cops()
	local pings = if ctl and ctl.pings and player and typeof(player) == "Instance" and player:GetAttribute("Role") == "Cop" then ctl.pings() else nil
	local used = 0
	for _, pg in pings or {} do
		if typeof(pg.centre) ~= "Vector3" or type(pg.radius) ~= "number" then
			continue
		end
		used += 1
		local ring = self:zone(used)
		local dpx = pg.radius * 2 * k
		ring.Size = UDim2.fromOffset(dpx, dpx)
		ring.Position = UDim2.fromOffset(pg.centre.X * k, pg.centre.Z * k)
		ring.Visible = true
		local rx, rz = (pg.centre.X - here.X) * k, (pg.centre.Z - here.Z) * k
		if math.sqrt(rx * rx + rz * rz) - pg.radius * k > half - 4 then
			put(pg.centre, PING_YELLOW, 9)
		end
	end
	for i = used + 1, #self.zones do
		self.zones[i].Visible = false
	end
	for i = n + 1, #self.dots do
		self.dots[i].Visible = false
	end
end

-- COPS RP: a pooled circle on the canvas (world scale), yellow wash + ring
function Minimap:zone(i: number): any
	local z = self.zones[i]
	if not z then
		z = frame(self.zoneLayer, {
			Name = "Call", BackgroundTransparency = 0.8, BackgroundColor3 = PING_YELLOW, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2,
		})
		corner(z, "full")
		stroke(z, PING_YELLOW, 2, 0.1)
		self.zones[i] = z
	end
	return z
end

function Minimap:destroy()
	for _, c in self.conns do
		c:Disconnect()
	end
	self.conns = {}
	self.icons = {}
	self.root:Destroy()
end

return Minimap
