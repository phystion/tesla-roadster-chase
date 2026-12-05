-- mt2/mid.lua: the places in the MIDDLE of the map (user, 2026-11-14: "dont add them to the edjes add it to the
-- middle open sections, make it have more variety ... For the skatepark i told you to make things bigger and add more
-- variety"). The open flat land south of the Ring, between it and the suburbs / the Coast highway:
--   "skate"  : between the suburbs' road (x -160) and the Marina road (x 900): a 1,012 x 790 plaza. The Midnight
--              Skatepark's own pieces at x5 (bowl, two wooden ramps, rails, graffiti and concrete walls: import
--              mt2/skatepark_ref.rbxm under Workspace.Map first) + the game's own: a front straight of loop ->
--              wooden mega jump -> loop, a fun box, a 600-long half pipe, the wall-ride tunnel
--   "stunt"  : west of the suburbs, under the new South Link's viaduct: the stunt yard (strip.lua's)
--   "soccer" : east of the Marina road: the soccer field with its ball (strip.lua's)
--   "lane"   : beside the soccer field: the beach's kicker-loop-landing line and a wall ride
-- Everything goes under Map.MidPark.
local C, mode = ...
local L = C.lib()
local map = C.map
local T = workspace.Terrain
local V3 = Vector3.new
local UP = Vector3.yAxis
local TOP, LIFT = 0.4, 0.2
local src = map.StuntPark
local RAMP = { Material = Enum.Material.Concrete, MaterialVariant = L.MV.Concrete, Color = Color3.fromRGB(146, 142, 136) }
local SLAB = { Name = "Plaza", Material = Enum.Material.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(70, 70, 73) }
local function mp(): Folder
	return L.folder(map, "MidPark") :: Folder
end
local removed = C.removed("Mid")
local function clearBox(x0: number, x1: number, z0: number, z1: number): number
	local n = 0
	for _, t in map.Forest:GetDescendants() do
		if t:IsA("Model") then
			local p = t:GetPivot().Position
			if p.X > x0 and p.X < x1 and p.Z > z0 and p.Z < z1 then
				t:SetAttribute("MT2Parent", t.Parent:GetFullName())
				t.Parent = removed
				n += 1
			end
		end
	end
	return n
end
local function piece(from: Instance, name: string, x: number, z: number, yaw: number, parent: Instance, lift: number?): Model
	local m = from[name]:Clone()
	local cf = m:GetBoundingBox()
	m:PivotTo(CFrame.new(x, cf.Y + (lift or LIFT), z) * CFrame.Angles(0, math.rad(yaw), 0) * cf.Rotation * cf:ToObjectSpace(m:GetPivot()))
	-- a turned copy: its world-space guide directions turn with it (every loop segment's GuideAxis, read by
	-- AChassis/Arcade: left as the original's, the loop steered the car along the old loop's line)
	if yaw ~= 0 then
		local rot = CFrame.Angles(0, math.rad(yaw), 0)
		for _, d in m:GetDescendants() do
			local g = d:GetAttribute("GuideAxis")
			if typeof(g) == "Vector3" then d:SetAttribute("GuideAxis", rot:VectorToWorldSpace(g)) end
		end
	end
	m.Parent = parent
	return m
end
local function group(parts: { BasePart }, sx: number, sz: number, yaw: number, x: number, z: number, name: string, parent: Instance)
	local m = Instance.new("Model")
	m.Name = name
	for _, part in parts do
		local c = part:Clone()
		c.CFrame = CFrame.new(x, LIFT, z) * CFrame.Angles(0, yaw, 0) * CFrame.new(-sx, 0, -sz) * part.CFrame
		c.Parent = m
	end
	m.Parent = parent
end
local function near(list: { Instance }, x: number, z: number, r: number): { BasePart }
	local t = {}
	for _, d in list do
		if d:IsA("BasePart") and math.abs(d.Position.X - x) < 30 and math.abs(d.Position.Z - z) < r then table.insert(t, d) end
	end
	return t
end
local function lampAt(parent: Instance, x: number, z: number, ix: number, iz: number)
	C.lamp(parent, V3(x, TOP - 0.6, z), V3(ix, 0, iz), { height = 26, arm = 9, brightness = 5, name = "StreetLamp" })
end
local function slab(parent: Instance, x0: number, x1: number, z0: number, z1: number)
	if x1 - x0 > 1 and z1 - z0 > 1 then
		L.part(C.with(SLAB, { Size = V3(x1 - x0, 1, z1 - z0), CFrame = CFrame.new((x0 + x1) / 2, TOP - 0.5, (z0 + z1) / 2), Parent = parent }))
	end
end
-- a part's box on the ground plane
local function box(p: BasePart): (number, number, number, number)
	local s, cf = p.Size, p.CFrame
	local ex = math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z
	local ez = math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
	return p.Position.X - ex / 2, p.Position.X + ex / 2, p.Position.Z - ez / 2, p.Position.Z + ez / 2
end
local ramps = src.Ramps:GetChildren()

-- driveways (the road's deck, 36 wide), one folder: the Marina road -> the soccer field's apron -> the jump lane;
-- the suburbs' west road -> the skate park's rim; the Marina road -> the stunt yard's open south-east corner
local function drives(): number
	local d = C.own(mp(), "Driveways")
	for _, r in { { 918, 990, 1696 }, { 1314, 1360, 1696 }, { -950, -918, 1800 }, { 846, 882, 1926 } } do
		L.beam(V3(r[1], TOP - 0.04, r[3]), V3(r[2], TOP - 0.04, r[3]), 36, 2, UP, C.with(C.ROAD, { Name = "Driveway", Parent = d }), 0)
	end
	return clearBox(910, 1000, 1672, 1720) + clearBox(-960, -910, 1776, 1824) + clearBox(840, 890, 1902, 1950)
end

if mode == "stunt" then
	-- (the middle slot's east end, beside the Marina road, since the skate park moved west: the user did not want
	-- the skate park next to the soccer field)
	return C.run("strip.lua", "stunt", { folder = "MidPark", CX = 571, EDGE = 1950 })
elseif mode == "soccer" then
	return C.run("soccer2.lua")
elseif mode == "skate" then
	return C.run("skate3.lua")
elseif mode == "drives" then
	C.waypoint("Before mid map: driveways")
	local cut = drives()
	C.waypoint("Mid map: driveways")
	return ("4 driveways; %d trees moved out"):format(cut)
end

if mode == "lane" then
	C.waypoint("Before mid map: jump lane and driveways")
	local f = C.own(mp(), "JumpLane")
	local cut = clearBox(1350, 1630, 1200, 1800)
	slab(f, 1360, 1620, 1220, 1780)
	local m = piece(map.CityStunts, "BeachStunts", 1440, 1500, 0, f)
	local cf, size = m:GetBoundingBox()
	if math.abs(cf.RightVector.X) * size.X + math.abs(cf.LookVector.X) * size.Z > 200 then
		m:Destroy()
		piece(map.CityStunts, "BeachStunts", 1440, 1500, 90, f)
	end
	local w = piece(map.CityStunts, "RingEastWall", 1570, 1500, 0, f, 0)
	local sum, n, back = 0, 0, nil
	for _, d in w:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "WallRide" then sum += d.Position.X; n += 1 end
		if d:IsA("BasePart") and d.Name == "Backing" then back = d.Position.X end
	end
	if back and n > 0 and sum / n > back then
		w:Destroy() -- its riding face looked away from the lane
		piece(map.CityStunts, "RingEastWall", 1570, 1500, 180, f, 0)
	end
	for _, z in { 1260, 1500, 1740 } do lampAt(f, 1366, z, 1, 0) end
	cut += drives()
	C.waypoint("Mid map: jump lane and driveways")
	local parts, lights = C.count(f)
	return ("jump lane: %d parts, %d lights; 4 driveways; %d trees moved out"):format(parts, lights, cut)
end

assert(mode == "skate_v2_old", "mode?") -- (the x5 plaza below is the rejected second version: never run)
C.waypoint("Before mid map: skate park")
local X0, X1, Z0, Z1 = -136, 876, 1160, 1950
local SCALE = 5
local park = mp():FindFirstChild("SkatePark")
if park then park:Destroy() end
park = Instance.new("Folder")
park.Name = "SkatePark"
park.Parent = mp()
local cut = clearBox(X0 - 6, X1 + 6, Z0 - 6, Z1 + 6)
local m = map:FindFirstChild("SkateparkExport")
assert(m, "import mt2/skatepark_ref.rbxm under Workspace.Map first")
for _, p in m:GetChildren() do
	if p:IsA("BasePart") and p.Position.Z < -100 then p:Destroy() end -- the wall piece that stood away from the plaza
end
m.Name = "Midnight"
m:ScaleTo(SCALE)
m.Parent = park
-- turned so its open side (the reference's +x) faces north, its graffiti wall along the plaza's south edge
local pv = m:GetPivot()
m:PivotTo(CFrame.new(pv.Position) * CFrame.Angles(0, math.pi / 2, 0) * pv.Rotation)
local floor = m:FindFirstChild("Plane.013") :: BasePart
local bowl = m:FindFirstChild("Bowl") :: BasePart
local fx0, fx1, fz0, fz1 = box(floor)
-- the whole set's south reach past the floor (the graffiti wall), so that wall ends at the plaza's edge
local reach = 0
for _, p in m:GetChildren() do
	if p:IsA("BasePart") then
		local _, _, _, pz1 = box(p)
		reach = math.max(reach, pz1 - fz1)
	end
end
m:PivotTo(m:GetPivot() + V3((X0 + X1) / 2 - (fx0 + fx1) / 2, TOP + 0.05 - floor.Position.Y, (Z1 - 4 - reach) - fz1))
fx0, fx1, fz0, fz1 = box(floor)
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
floor.CanCollide = false
local fid = pcall(function() (bowl :: any).CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition end)
local bx0, bx1, bz0, bz1 = box(bowl)
-- the plaza: one dark slab round the bowl's box; the bowl's pit dug out of the ground
slab(park, X0, bx0, Z0, Z1)
slab(park, bx1, X1, Z0, Z1)
slab(park, bx0, bx1, Z0, bz0)
slab(park, bx0, bx1, bz1, Z1)
T:FillBlock(CFrame.new((bx0 + bx1) / 2, -30, (bz0 + bz1) / 2), V3(bx1 - bx0 - 8, 62, bz1 - bz0 - 8), Enum.Material.Air)
-- THE FRONT STRAIGHT along the north side: loop -> wooden mega jump -> loop
local ZF = Z0 + 110
piece(src, "Loop", 85, ZF, 90, park)
group(near(ramps, 1259, 595, 112), 1259, 595.5, math.pi / 2, 350, ZF, "MegaJump", park)
piece(src, "Loop", 600, ZF, 90, park)
-- a half pipe down the east side, the wall-ride tunnel down the west side
piece(src, "HalfPipe", X1 - 61, 1560, 0, park)
piece(src, "WallRideTunnel", X0 + 66, 1620, 0, park)
-- the fun box on the floor's open side of the bowl
do
	local bcx, bcz = (bx0 + bx1) / 2, (bz0 + bz1) / 2
	local west = bcx > (fx0 + fx1) / 2
	local FW, FH, RUN = 100, 20, 50
	local CXF = if west then (fx0 + bx0) / 2 else (bx1 + fx1) / 2
	local fm = Instance.new("Model")
	fm.Name = "FunBox"
	fm.Parent = park
	local props = C.with(RAMP, { Parent = fm })
	L.part(C.with(props, { Name = "Deck", Size = V3(FW, FH, FW), CFrame = CFrame.new(CXF, TOP + FH / 2, bcz) }))
	for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local dir = V3(d[1], 0, d[2])
		local low = V3(CXF, TOP, bcz) - dir * (FW / 2 + RUN)
		local centre = low + dir * (RUN / 2) + UP * (FH / 2)
		L.part(C.with(props, { Name = "Incline", Size = V3(FW, FH, RUN), CFrame = CFrame.lookAt(centre, centre - dir), Tags = { "Ramp" } }), "WedgePart")
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local c = L.part(C.with(props, { Name = "InclineCorner", Size = V3(RUN, FH, RUN) }), "CornerWedgePart")
			local centre = V3(CXF + sx * (FW / 2 + RUN / 2), TOP + FH / 2, bcz + sz * (FW / 2 + RUN / 2))
			local probe = V3(CXF + sx * (FW / 2 + 6), 200, bcz + sz * (FW / 2 + 6))
			rp.FilterDescendantsInstances = { c }
			local best, bestY = 0, -math.huge
			for k = 0, 3 do
				c.CFrame = CFrame.new(centre) * CFrame.Angles(0, k * math.pi / 2, 0)
				local r = workspace:Raycast(probe, V3(0, -400, 0), rp)
				local y = if r then r.Position.Y else -math.huge
				if y > bestY then best, bestY = k, y end
			end
			c.CFrame = CFrame.new(centre) * CFrame.Angles(0, best * math.pi / 2, 0)
		end
	end
end
-- lamps along the two road sides and the north side
local lamps = 0
for z = Z0 + 60, Z1 - 60, 170 do
	lampAt(park, X0 + 6, z, 1, 0)
	lampAt(park, X1 - 6, z, -1, 0)
	lamps += 2
end
for x = X0 + 130, X1 - 130, 190 do
	lampAt(park, x, Z0 + 6, 0, 1)
	lamps += 1
end
C.waypoint("Mid map: skate park")
local parts, lights = C.count(park)
local list = {}
for _, p in m:GetChildren() do
	if p:IsA("BasePart") and (p.Name == "Bowl" or string.find(p.Name, "Ramp")) then
		local a, b, c, d = box(p)
		table.insert(list, ("%s x %.0f..%.0f z %.0f..%.0f"):format(p.Name, a, b, c, d))
	end
end
return ("skate park %d x %d: %d parts, %d lights; the reference's floor x %.0f..%.0f z %.0f..%.0f; %s; bowl %.0f deep under the plaza, precise collision %s; %d trees moved out; %d lamps"):format(
	X1 - X0, Z1 - Z0, parts, lights, fx0, fx1, fz0, fz1, table.concat(list, "; "), TOP - (bowl.Position.Y - bowl.Size.Y / 2), tostring(fid), cut, lamps)
