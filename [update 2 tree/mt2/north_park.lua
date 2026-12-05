-- mt2/north_park.lua: the COMPACT plan (user, 2026-11-14, of Loop 1: "this map was not good since the things were
-- spaced too far from each other and too much open space with nothing going on", "you also didnt add the skatepark
-- from the referneced file"). No new land: the old north wall moves back 780 studs, so the strip behind it (the six
-- existing mountains, their forest, the flat gaps between them: land the map already has) becomes playable, and the
-- gap straight north of the Ring's RN_N junction gets the Midnight Skatepark's own pieces at car size.
--   "edge"  : the north wall and its invisible walls move from z -1540 to -2320; the west / east walls are continued
--   "road"  : Park Road, 36 wide, RN_N -> the skate park's entrance (deck, lines, lamps; the Ring's barrier opened)
--   "place" : the imported reference pieces (Workspace.Map.SkateparkExport, from mt2/skatepark_ref.rbxm) are scaled
--             x4, turned and set down; a solid plaza under the floor mesh; the bowl's pit dug; lamps
--   "net"   : the copy's RoadNetwork gets Park Road and the new WorldBounds
local C, mode = ...
local L = C.lib()
local map = C.map
local T = workspace.Terrain
local V3 = Vector3.new
local UP = Vector3.yAxis
local SHIFT = 780
local NEWZ = -1540 - SHIFT
local RX = 359 -- Park Road's line (RN_N's x)
local ENTRY = -1600 -- the plaza's south edge
local SCALE = 4
local TOP = 0.4
local ANCHOR = 'addEdge("RW_BS", "RW_BN", { kind = "highway", road = "Ring" })\n'

if mode == "edge" then
	C.waypoint("Before north strip: the north edge moved back")
	if map:GetAttribute("MT2NorthMoved") then return "already moved" end
	local n = 0
	for _, d in map.EdgeWallNorth:GetDescendants() do
		if d:IsA("BasePart") then d.CFrame += V3(0, 0, -SHIFT) n += 1 end
	end
	for _, name in { "EdgeBlock", "Bounds" } do
		for _, p in map[name]:GetChildren() do
			if p:IsA("BasePart") and p.Position.Z < -1500 then p.CFrame += V3(0, 0, -SHIFT) n += 1 end
		end
		-- the west / east invisible walls, continued north
		for _, p in map[name]:GetChildren() do
			if p:IsA("BasePart") and math.abs(p.Position.Z + 810) < 12 and not p:GetAttribute("MT2") then
				local c = p:Clone()
				c.Size = V3(p.Size.X, p.Size.Y, SHIFT + 30)
				c.CFrame = CFrame.new(p.Position.X, p.Position.Y, -1540 - SHIFT / 2)
				c:SetAttribute("MT2", true)
				c.Parent = map[name]
				n += 1
			end
		end
	end
	-- the visible west / east walls, continued: the 780 studs just south of the old corner, copied north
	local add = {}
	for _, p in map.EdgeWall:GetChildren() do
		if p:IsA("BasePart") and p.Position.Z < -1540 + SHIFT - 2 and p.Position.Z > -1541 and not p:GetAttribute("MT2") then table.insert(add, p) end
	end
	for _, p in add do
		local c = p:Clone()
		c.CFrame += V3(0, 0, -SHIFT)
		c:SetAttribute("MT2", true)
		c.Parent = map.EdgeWall
		n += 1
	end
	local wmin, wmax = map:GetAttribute("WorldMin"), map:GetAttribute("WorldMax")
	map:SetAttribute("WorldMin", V3(wmin.X, wmin.Y, wmin.Z - SHIFT))
	map:SetAttribute("MT2NorthMoved", true)
	C.waypoint("North strip: the north edge moved back")
	return ("%d wall parts moved / added; the north edge is at z %d; WorldMin %s"):format(n, NEWZ, tostring(map:GetAttribute("WorldMin")))
end

local function folder(): Folder
	return L.folder(map, "NorthPark") :: Folder
end

if mode == "road" then
	C.waypoint("Before north strip: Park Road")
	local f = C.own(map.Roads, "ParkRoad")
	-- what stands in the bed: the Ring's barrier and sound wall across the mouth, trees
	local removed = C.removed("ParkRoad")
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	op.FilterDescendantsInstances = { map }
	local taken = 0
	local z0, z1 = -1183, ENTRY
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(RX, 36, (z0 + z1) / 2), V3(52, 70, z0 - z1 + 6), op) do
		local u: Instance = part
		while u.Parent and u.Parent ~= map and not u:IsA("Model") do u = u.Parent end
		if u:IsA("Folder") then u = part end
		if u:IsA("BasePart") and u.Position.Y + u.Size.Y / 2 < 0.9 then continue end
		if u:IsDescendantOf(f) or u.Parent == removed then continue end
		local top: Instance = u
		while top.Parent and top.Parent ~= map do top = top.Parent end
		if top.Name == "Forest" or (top.Name == "Roads" and u:IsA("BasePart")) or top.Name == "StreetFurniture" then
			u:SetAttribute("MT2Parent", u.Parent:GetFullName())
			u.Parent = removed
			taken += 1
		end
	end
	-- the deck: one part; lines; lamps
	L.beam(V3(RX, TOP, z0), V3(RX, TOP, z1), 36, 2, UP, C.with(C.ROAD, { Name = "Deck", Parent = f }), 0)
	local white, yellow = L.C.LineWhite, L.C.LineYellow
	for _, s in { -16.5, 16.5 } do
		L.paintLine(V3(RX + s, TOP, z0 - 2), V3(RX + s, TOP, z1 + 2), 0.6, white, { up = UP })
	end
	for z = z0 - 8, z1 + 12, -26 do
		L.paintLine(V3(RX, TOP, z), V3(RX, TOP, z - 10), 0.5, yellow, { up = UP })
	end
	local lamps = 0
	for z = z0 - 60, z1 + 30, -110 do
		local side = if lamps % 2 == 0 then 1 else -1
		C.lamp(f, V3(RX + side * 21, TOP - 0.6, z), V3(-side, 0, 0), { height = 22, arm = 7, brightness = 3.6, name = "StreetLamp" })
		lamps += 1
	end
	-- the Ring's north barrier and sound wall again, up to the mouth
	for _, x in { { 206.7, RX - 24 }, { RX + 24, 514 } } do
		L.beam(V3(x[1], TOP + 3.2, -1184), V3(x[2], TOP + 3.2, -1184), 2, 4.2, UP, C.with(C.BARRIER, { Name = "Barrier", Parent = f }), 0.4)
		L.beam(V3(x[1], TOP + 8.6, -1184), V3(x[2], TOP + 8.6, -1184), 0.4, 5.4, UP, {
			Name = "SoundWall", Material = Enum.Material.Metal, MaterialVariant = L.MV.MetalSheet, Color = Color3.fromRGB(150, 138, 118),
			Parent = f, CanQuery = false, CastShadow = true }, 0.3)
	end
	C.waypoint("North strip: Park Road")
	local parts = C.count(f)
	return ("Park Road %d long: %d parts, %d lamps; %d things taken out of its bed (ServerStorage.MT2Removed.ParkRoad)"):format(z0 - z1, parts, lamps, taken)
end

if mode == "place" then
	C.waypoint("Before north strip: the Midnight Skatepark's pieces")
	local m = map:FindFirstChild("SkateparkExport") or folder():FindFirstChild("Skatepark")
	assert(m, "import mt2/skatepark_ref.rbxm under Workspace.Map first")
	if m.Name == "SkateparkExport" then
		-- the wall piece that stood away from the plaza in the reference
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p.Position.Z < -100 then p:Destroy() end
		end
		m.Name = "Skatepark"
		m:ScaleTo(SCALE)
		m.Parent = folder()
	end
	local floor = m:FindFirstChild("Plane.013") :: BasePart
	local bowl = m:FindFirstChild("Bowl") :: BasePart
	-- turn it so the open side (the reference's +x) faces the road (south, +z), its south edge at ENTRY, floor at road level
	if not m:GetAttribute("Turned") then
		local pv = m:GetPivot()
		m:PivotTo(CFrame.new(pv.Position) * CFrame.Angles(0, -math.pi / 2, 0) * pv.Rotation)
		m:SetAttribute("Turned", true)
	end
	local function floorBox(): (number, number, number, number, number)
		local s = floor.Size
		local c = floor.Position
		local ex = math.abs(floor.CFrame.RightVector.X) * s.X + math.abs(floor.CFrame.LookVector.X) * s.Z
		local ez = math.abs(floor.CFrame.RightVector.Z) * s.X + math.abs(floor.CFrame.LookVector.Z) * s.Z
		return c.X - ex / 2, c.X + ex / 2, c.Z - ez / 2, c.Z + ez / 2, c.Y
	end
	local x0, x1, z0, z1, fy = floorBox()
	m:PivotTo(m:GetPivot() + V3(RX - (x0 + x1) / 2, TOP + 0.05 - fy, ENTRY - z1))
	x0, x1, z0, z1, fy = floorBox()
	-- everything anchored, no shadows from small pieces; the rails are for looks (a car passes under and through)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored = true
			if string.find(p.Name, "Rail") then
				p.CanCollide = false
				p.CastShadow = false
			elseif p ~= floor then
				p.CanCollide = true
			end
		end
	end
	local fid = pcall(function() (bowl :: any).CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition end)
	-- the bowl's box in the world
	local bs = bowl.Size
	local bex = math.abs(bowl.CFrame.RightVector.X) * bs.X + math.abs(bowl.CFrame.LookVector.X) * bs.Z
	local bez = math.abs(bowl.CFrame.RightVector.Z) * bs.X + math.abs(bowl.CFrame.LookVector.Z) * bs.Z
	local bx0, bx1, bz0, bz1 = bowl.Position.X - bex / 2, bowl.Position.X + bex / 2, bowl.Position.Z - bez / 2, bowl.Position.Z + bez / 2
	-- a solid plaza under the floor mesh (a flat mesh is a poor floor for a fast car), round the bowl's box
	local extra = folder():FindFirstChild("SkateparkBuilt")
	if extra then extra:Destroy() end
	extra = Instance.new("Folder")
	extra.Name = "SkateparkBuilt"
	extra.Parent = folder()
	floor.CanCollide = false
	local slab = { Name = "PlazaSlab", Material = Enum.Material.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(70, 70, 73), Parent = extra }
	local function plaza(ax, bx, az, bz)
		if bx - ax > 1 and bz - az > 1 then
			L.part(C.with(slab, { Size = V3(bx - ax, 1.2, bz - az), CFrame = CFrame.new((ax + bx) / 2, fy - 0.66, (az + bz) / 2) }))
		end
	end
	plaza(x0, bx0, z0, z1)
	plaza(bx1, x1, z0, z1)
	plaza(bx0, bx1, z0, bz0)
	plaza(bx0, bx1, bz1, z1)
	-- the bowl's pit: the ground inside its box below the plaza
	T:FillBlock(CFrame.new((bx0 + bx1) / 2, -24, (bz0 + bz1) / 2), V3(bx1 - bx0 - 8, 50, bz1 - bz0 - 8), Enum.Material.Air)
	-- trees inside the park's box
	local cf, size = m:GetBoundingBox()
	local cut = 0
	local hx = (math.abs(cf.RightVector.X) * size.X + math.abs(cf.LookVector.X) * size.Z) / 2 + 10
	local hz = (math.abs(cf.RightVector.Z) * size.X + math.abs(cf.LookVector.Z) * size.Z) / 2 + 10
	local removed = C.removed("ParkRoad")
	for _, t in map.Forest:GetDescendants() do
		if t:IsA("Model") and t.Parent ~= removed then
			local p = t:GetPivot().Position
			if math.abs(p.X - cf.X) < hx and math.abs(p.Z - cf.Z) < hz then
				t:SetAttribute("MT2Parent", t.Parent:GetFullName())
				t.Parent = removed
				cut += 1
			end
		end
	end
	-- lamps along the plaza's two long sides
	local lamps = 0
	for z = z0 + 60, z1 - 40, 130 do
		for _, side in { -1, 1 } do
			local x = if side < 0 then x0 + 8 else x1 - 8
			C.lamp(extra, V3(x, fy - 0.6, z), V3(-side, 0, 0), { height = 26, arm = 9, brightness = 5, name = "StreetLamp" })
			lamps += 1
		end
	end
	C.waypoint("North strip: the Midnight Skatepark's pieces")
	return ("skate park x%d: plaza x %.0f..%.0f, z %.0f..%.0f (%.0f x %.0f); bowl %.0f x %.0f, %.0f deep under the plaza, precise collision %s; %d trees moved out; %d lamps; whole box %.0f x %.0f"):format(
		SCALE, x0, x1, z0, z1, x1 - x0, z1 - z0, bx1 - bx0, bz1 - bz0, fy - (bowl.Position.Y - bowl.Size.Y / 2), tostring(fid), cut, lamps, hx * 2 - 20, hz * 2 - 20)
end

assert(mode == "net", "mode?")
local module = game.ReplicatedStorage.Shared.RoadNetwork
local BEGIN, END = "-- MT2 PARK ROAD BEGIN (local copy maptest2 only)\n", "-- MT2 PARK ROAD END\n"
local block = BEGIN .. ('node("PR_1", %d, 0, -1320)\nnode("PR_2", %d, 0, -1460)\nnode("PR_3", %d, 0, %d)\nchain("ParkRoad", { "RN_N", "PR_1", "PR_2", "PR_3" }, { kind = "road" })\n'):format(RX, RX, RX, ENTRY) .. END
local src = string.gsub(module.Source, "\r", "")
local b0 = string.find(src, BEGIN, 1, true)
if b0 then
	local e0 = select(2, string.find(src, END, b0, true))
	src = string.sub(src, 1, b0 - 1) .. string.sub(src, e0 + 1)
end
local a0, a1 = string.find(src, ANCHOR, 1, true)
assert(a0, "anchor not found")
src = string.sub(src, 1, a1) .. block .. string.sub(src, a1 + 1)
local w0 = string.find(src, "RoadNetwork.WorldBounds = ", 1, true)
local w1 = string.find(src, "\n", w0, true)
src = string.sub(src, 1, w0 - 1) .. ("RoadNetwork.WorldBounds = { min = V(-2300, -60, %d), max = V(3600, 960, 2950) } -- MT2: the north edge moved back from -1550\n"):format(-1550 - SHIFT) .. string.sub(src, w1 + 1)
assert(loadstring(src, "=RoadNetwork"))
C.waypoint("Before north strip: road data")
game:GetService("ScriptEditorService"):UpdateSourceAsync(module, function() return src end)
C.waypoint("North strip: road data")
return "RoadNetwork: Park Road (3 nodes) added, WorldBounds z min " .. (-1550 - SHIFT)
