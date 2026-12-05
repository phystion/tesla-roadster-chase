--!strict
-- MinimapPOI: key places on the HUD minimap (user: "key parts of map like key points add into
-- map as icons"). Data-driven (POIS below): each place comes from the live map at runtime, so
-- the map agent's rebuilds move them along:
--   tag      a CollectionService tag (optionally filtered by an attribute)
--   folder   a child of workspace.Map (the centre of its streamed-in parts)
--   attr     a Vector3 / CFrame attribute on workspace.Map
-- Home and Garage are "pinned": out of range they sit on the minimap's rim with a small
-- arrow toward them. The rest only show inside the radar. Stunt gates stay the Minimap's own
-- diamonds. Mounts itself into the HUD's minimap and re-mounts when the HUD is rebuilt (same
-- pattern as DayNightBadge), so Minimap.lua / Hud.lua need no hook.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))
local ShopIcons = require(script.Parent:WaitForChild("ShopIcons"))

local C = UIKit.C
local frame, corner, stroke = UIKit.frame, UIKit.corner, UIKit.stroke

local MinimapPOI = {}

local POIS = {
	{ id = "Home", tag = "PlayerSpawn", attrName = "Area", attrValue = "Home", icon = "home", color = Color3.fromRGB(95, 227, 255), pinned = true },
	{ id = "Garage", tag = "GarageZone", icon = "wrench", color = Color3.fromRGB(255, 190, 60), pinned = true },
	{ id = "Downtown", folder = "Downtown", icon = "city", color = C.silver },
	{ id = "Uptown", folder = "Uptown", icon = "city", color = Color3.fromRGB(150, 200, 255) },
	{ id = "StuntPark", folder = "StuntPark", icon = "loop", color = Color3.fromRGB(175, 100, 255) },
	{ id = "Industrial", folder = "Industrial", icon = "factory", color = C.silver },
	{ id = "Coast", folder = "Coast", icon = "wave", color = Color3.fromRGB(110, 190, 255) },
	{ id = "Forest", folder = "Forest", icon = "tree", color = Color3.fromRGB(120, 200, 120) },
	{ id = "Venue", attr = "VenueCenter", icon = "star", color = C.red },
}
local REFRESH = 20 -- seconds between position re-reads (streaming, map rebuilds)

local player = Players.LocalPlayer
local UI: any = nil
local mounted: any = nil -- { minimap, root, items = { [id] = { holder, arrow, pos } } }
local positions: { [string]: Vector3 } = {}
local readAt = -math.huge

local function centerOf(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		local ok, cf = pcall(function()
			return inst:GetPivot()
		end)
		if ok then
			return cf.Position
		end
	end
	-- a folder: the middle of what has streamed in so far, from its parts and its models' pivots,
	-- walking folders level by level up to 800 children (2026-10-25 perf pass: GetDescendants of a
	-- district built a table of thousands of instances every REFRESH, a hitch)
	local lo, hi, n = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, 0, -math.huge), 0
	local queue, qi, visits = { inst }, 1, 0
	while qi <= #queue and visits < 800 do
		local node = queue[qi]
		qi += 1
		for _, c in node:GetChildren() do
			visits += 1
			local p: Vector3? = nil
			if c:IsA("BasePart") then
				p = c.Position
			elseif c:IsA("Model") then
				local ok, cf = pcall(function()
					return c:GetPivot()
				end)
				p = if ok then cf.Position else nil
			elseif c:IsA("Folder") then
				table.insert(queue, c)
			end
			if p then
				lo = Vector3.new(math.min(lo.X, p.X), 0, math.min(lo.Z, p.Z))
				hi = Vector3.new(math.max(hi.X, p.X), 0, math.max(hi.Z, p.Z))
				n += 1
			end
		end
	end
	return if n > 0 then (lo + hi) / 2 else nil
end

local function readPositions()
	readAt = os.clock()
	local map = workspace:FindFirstChild("Map")
	for _, poi in POIS do
		local pos: Vector3? = nil
		if poi.tag then
			local sum, n = Vector3.zero, 0
			for _, inst in CollectionService:GetTagged(poi.tag) do
				if not poi.attrName or inst:GetAttribute(poi.attrName) == poi.attrValue then
					local p = centerOf(inst)
					if p then
						sum += p
						n += 1
					end
				end
			end
			pos = if n > 0 then sum / n else nil
		elseif poi.folder and map then
			local f = map:FindFirstChild(poi.folder)
			pos = f and centerOf(f) or nil
		elseif poi.attr and map then
			local v = map:GetAttribute(poi.attr)
			pos = if typeof(v) == "Vector3" then v elseif typeof(v) == "CFrame" then v.Position else nil
		end
		if pos then
			positions[poi.id] = pos
		end
	end
end

local function build(mm: any): any
	local P = UI.phone
	local d = if P then 18 else 22
	local out = { minimap = mm, items = {} }
	for _, poi in POIS do
		-- pinned ones live on the radar itself (they clamp to the rim); the rest ride the canvas
		local parent = if poi.pinned then mm.root else mm.canvas
		local holder = frame(parent, {
			Name = "POI_" .. poi.id, Size = UDim2.fromOffset(d, d), AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 0.15, BackgroundColor3 = C.charcoal, ZIndex = if poi.pinned then 5 else 2, Visible = false,
		})
		corner(holder, "full")
		stroke(holder, poi.color, 1.5, 0.1)
		ShopIcons.draw(poi.icon, holder, math.floor(d * 0.62), poi.color)
		local arrow
		if poi.pinned then
			arrow = frame(mm.root, {
				Name = "POIArrow_" .. poi.id, Size = UDim2.fromOffset(math.floor(d * 0.45), math.floor(d * 0.45)), AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 0, BackgroundColor3 = poi.color, Rotation = 45, ZIndex = 4, Visible = false,
			})
		end
		out.items[poi.id] = { holder = holder, arrow = arrow, poi = poi }
	end
	return out
end

local function tick()
	if not UI then
		local ok, mod = pcall(require, script.Parent:WaitForChild("UIController") :: any)
		UI = if ok then mod else nil
		if not UI then
			return
		end
	end
	local mm = UI.hud and UI.hud.minimap
	if mounted and (mounted.minimap ~= mm or not mounted.minimap.root.Parent) then
		mounted = nil
	end
	if not mm or not mm.root or not mm.root.Parent then
		return
	end
	if not mounted then
		mounted = build(mm)
	end
	if os.clock() - readAt > REFRESH then
		readPositions()
	end
	local half = mm.size / 2
	local k = mm.k
	-- the player's spot from the canvas offset (Minimap: canvas = half - here * k)
	local cp = mm.canvas.Position
	local hereX, hereZ = (half - cp.X.Offset) / k, (half - cp.Y.Offset) / k
	for id, item in mounted.items do
		local pos = positions[id]
		if not pos then
			item.holder.Visible = false
			if item.arrow then
				item.arrow.Visible = false
			end
			continue
		end
		if item.poi.pinned then
			local rx, rz = (pos.X - hereX) * k, (pos.Z - hereZ) * k
			local dist = math.sqrt(rx * rx + rz * rz)
			local edge = half - item.holder.Size.X.Offset / 2 - 3
			local out = dist > edge
			if out then
				rx, rz = rx / dist * edge, rz / dist * edge
			end
			item.holder.Position = UDim2.fromOffset(half + rx, half + rz)
			item.holder.Visible = true
			if item.arrow then
				item.arrow.Visible = out
				if out then
					local ux, uz = rx / math.max(1, edge), rz / math.max(1, edge)
					item.arrow.Position = UDim2.fromOffset(half + rx - ux * (item.holder.Size.X.Offset * 0.62), half + rz - uz * (item.holder.Size.X.Offset * 0.62))
				end
			end
		else
			item.holder.Position = UDim2.fromOffset(pos.X * k, pos.Z * k)
			local dx, dz = pos.X - hereX, pos.Z - hereZ
			item.holder.Visible = dx * dx + dz * dz < (mm.range * 1.05) ^ 2
		end
	end
end

function MinimapPOI:Start()
	while true do
		local ok, err = pcall(tick)
		if not ok then
			warn("[MinimapPOI]", err)
		end
		task.wait(0.1)
	end
end

local _ = player
return MinimapPOI
