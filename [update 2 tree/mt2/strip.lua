-- mt2/strip.lua: fills the north strip's other gaps (user, 2026-11-14: "Yes, fill the gaps"; of Loop 1: "things were
-- spaced too far from each other and too much open space with nothing going on"). Everything stands along ONE short
-- frontage road just behind the old north wall, a place in every flat gap between the existing mountains:
--   "road"   : Strip Road, 36 wide, z -1575, x -1100 .. 2950 (it crosses Park Road at the skate park's entrance)
--   "soccer" : gap x -1060..-640: a car-size soccer pitch with boards, two goals, scoreboards and a ball (a Script
--              in the model keeps the score and puts the ball back)
--   "stunt"  : gap x 1200..1750: a stunt yard (two loops side by side, the mega jump between them, a fun box, the
--              half pipe's curled wall round three sides)
--   "jump"   : gap x 2400..2950: a jump yard (the beach's kicker-loop-landing line, a half pipe, the wall-ride tunnel)
--   "net"    : Park Road + Strip Road in the copy's RoadNetwork (no AI traffic on them: dead ends)
-- The gap by x -1900 is only 150-250 wide between its mountains: nothing is put there.
local C, mode, cfg = ...
cfg = cfg or {} -- (mid.lua passes other places: folder, ZR / EDGE, CX, Z0, Z1)
local L = C.lib()
local map = C.map
local V3 = Vector3.new
local UP = Vector3.yAxis
local TOP, LIFT = 0.4, 0.2
local ZR = cfg.ZR or -1575 -- Strip Road's line
local EDGE = cfg.EDGE or (ZR - 18) -- its north edge: every plaza starts here
local RX = 359 -- Park Road
local src = map.StuntPark
local RAMP = { Material = Enum.Material.Concrete, MaterialVariant = L.MV.Concrete, Color = Color3.fromRGB(146, 142, 136) }
local SLAB = { Name = "Plaza", Material = Enum.Material.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(70, 70, 73) }
local removed = C.removed("Strip")
local function np(): Folder
	return L.folder(map, cfg.folder or "NorthPark") :: Folder
end
-- trees and other forest props inside a box go to ServerStorage.MT2Removed.Strip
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
local function plaza(parent: Instance, x0: number, x1: number, z0: number, z1: number)
	L.part(C.with(SLAB, { Size = V3(x1 - x0, 1, z1 - z0), CFrame = CFrame.new((x0 + x1) / 2, TOP - 0.5, (z0 + z1) / 2), Parent = parent }))
end

if mode == "road" then
	C.waypoint("Before north strip: Strip Road")
	local f = C.own(map.Roads, "StripRoad")
	local x0, x1 = -1100, 2950
	local cut = clearBox(x0 - 4, x1 + 4, ZR - 26, ZR + 26)
	local white, yellow = L.C.LineWhite, L.C.LineYellow
	local decks = 0
	local function deck(a: number, b: number)
		local from = a
		while from < b - 0.5 do
			local to = math.min(b, from + 450)
			L.beam(V3(from, TOP, ZR), V3(to, TOP, ZR), 36, 2, UP, C.with(C.ROAD, { Name = "Deck", Parent = f }), 0)
			for _, s in { -16.5, 16.5 } do
				L.paintLine(V3(from, TOP, ZR + s), V3(to, TOP, ZR + s), 0.6, white, { up = UP })
			end
			for x = from + 8, to - 10, 26 do
				L.paintLine(V3(x, TOP, ZR), V3(x + 10, TOP, ZR), 0.5, yellow, { up = UP })
			end
			decks += 1
			from = to
		end
	end
	deck(x0, RX - 18)
	deck(RX + 18, x1)
	local lamps = 0
	for x = x0 + 40, x1 - 20, 120 do
		if math.abs(x - RX) > 40 then
			C.lamp(f, V3(x, TOP - 0.6, ZR + 21), V3(0, 0, -1), { height = 22, arm = 7, brightness = 3.6, name = "StreetLamp" })
			lamps += 1
		end
	end
	C.waypoint("North strip: Strip Road")
	return ("Strip Road %d long: %d deck parts, %d lamps, %d trees taken out of its bed"):format(x1 - x0, decks, lamps, cut)
end

if mode == "soccer" then
	C.waypoint("Before north strip: soccer field")
	local m = np():FindFirstChild("Soccer")
	if m then m:Destroy() end
	m = Instance.new("Model")
	m.Name = "Soccer"
	m.Parent = np()
	local CX = cfg.CX or -850
	local HW, Z0, Z1 = 150, cfg.Z0 or -2100, cfg.Z1 or -1640 -- the pitch: 300 wide, z -2100 (north) .. -1640 (south)
	local ZM = (Z0 + Z1) / 2
	local cut = clearBox(CX - HW - 40, CX + HW + 40, Z0 - 60, EDGE + 2)
	plaza(m, CX - HW - 12, CX + HW + 12, Z1 + 6, EDGE) -- the apron between the road and the south boards
	local pitch = L.part({ Name = "Pitch", Material = Enum.Material.Grass, Color = Color3.fromRGB(92, 128, 64),
		Size = V3(HW * 2 + 12, 1, Z1 - Z0 + 12), CFrame = CFrame.new(CX, TOP - 0.5, ZM), Parent = m })
	local white = Color3.fromRGB(240, 240, 236)
	local function line(ax, az, bx, bz)
		L.paintLine(V3(ax, TOP, az), V3(bx, TOP, bz), 1.2, white, { up = UP })
	end
	line(CX - HW, Z0, CX + HW, Z0); line(CX - HW, Z1, CX + HW, Z1)
	line(CX - HW, Z0, CX - HW, Z1); line(CX + HW, Z0, CX + HW, Z1)
	line(CX - HW, ZM, CX + HW, ZM)
	for k = 0, 23 do
		local a, b = k / 24 * math.pi * 2, (k + 1) / 24 * math.pi * 2
		line(CX + 50 * math.cos(a), ZM + 50 * math.sin(a), CX + 50 * math.cos(b), ZM + 50 * math.sin(b))
	end
	for _, e in { { Z0, 1 }, { Z1, -1 } } do
		local z, s = e[1], e[2]
		line(CX - 90, z, CX - 90, z + s * 70); line(CX + 90, z, CX + 90, z + s * 70); line(CX - 90, z + s * 70, CX + 90, z + s * 70)
	end
	-- boards all round (a goal's width open at each end, two drive-in gaps by the south corners)
	local BH = 14
	local board = C.with(C.BARRIER, { Name = "Board", Parent = m })
	local function wall(ax, az, bx, bz)
		L.beam(V3(ax, TOP + BH, az), V3(bx, TOP + BH, bz), 2, BH + 0.6, UP, board, 0)
	end
	local GW = 45 -- half a goal's mouth
	wall(CX - HW - 6, Z0 - 6, CX - HW - 6, Z1 - 50); wall(CX + HW + 6, Z0 - 6, CX + HW + 6, Z1 - 50) -- west / east (open by the south corners)
	wall(CX - HW - 6, Z0 - 6, CX - GW, Z0 - 6); wall(CX + GW, Z0 - 6, CX + HW + 6, Z0 - 6) -- north, either side of the goal
	wall(CX - HW - 6, Z1 + 6, CX - GW, Z1 + 6); wall(CX + GW, Z1 + 6, CX + HW + 6, Z1 + 6) -- south
	-- goals: white posts and bar, a net box behind (solid), a scoreboard over each
	local post = { Name = "GoalFrame", Material = Enum.Material.Metal, Color = white, Parent = m }
	local net = { Name = "GoalNet", Material = Enum.Material.Fabric, Color = Color3.fromRGB(225, 228, 232), Transparency = 0.45, CastShadow = false, Parent = m }
	local GH, GD = 30, 28
	for _, e in { { Z0 - 6, -1, "North" }, { Z1 + 6, 1, "South" } } do
		local z, s, name = e[1], e[2], e[3]
		for _, sx in { -1, 1 } do
			L.part(C.with(post, { Size = V3(2.4, GH, 2.4), CFrame = CFrame.new(CX + sx * GW, TOP + GH / 2, z) }))
			L.part(C.with(net, { Size = V3(1, GH, GD), CFrame = CFrame.new(CX + sx * GW, TOP + GH / 2, z + s * GD / 2) }))
		end
		L.part(C.with(post, { Size = V3(GW * 2 + 2.4, 2.4, 2.4), CFrame = CFrame.new(CX, TOP + GH + 1.2, z) }))
		L.part(C.with(net, { Size = V3(GW * 2, GH, 1), CFrame = CFrame.new(CX, TOP + GH / 2, z + s * GD) }))
		L.part(C.with(net, { Size = V3(GW * 2, 1, GD), CFrame = CFrame.new(CX, TOP + GH, z + s * GD / 2) }))
		local zone = L.part({ Name = "Goal" .. name, Size = V3(GW * 2 - 4, GH, GD - 6), CFrame = CFrame.new(CX, TOP + GH / 2, z + s * (GD / 2 + 3)),
			Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false, Parent = m })
		local sb = L.part({ Name = "Score" .. name, Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(20, 22, 26),
			Size = V3(44, 18, 1.2), CFrame = CFrame.lookAt(V3(CX, TOP + GH + 16, z), V3(CX, TOP + GH + 16, ZM)), CastShadow = false, Parent = m })
		local g = Instance.new("SurfaceGui")
		g.Face = Enum.NormalId.Front
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 12
		g.LightInfluence = 0
		g.MaxDistance = 900
		g.Parent = sb
		local t = Instance.new("TextLabel")
		t.Name = "Count"
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 214, 80)
		t.Text = "0"
		t.Parent = g
	end
	-- the ball: light, bouncy, big enough for a car to push
	local ball = Instance.new("Part")
	ball.Name = "Ball"
	ball.Shape = Enum.PartType.Ball
	ball.Size = V3(14, 14, 14)
	ball.Material = Enum.Material.SmoothPlastic
	ball.Color = Color3.fromRGB(245, 245, 245)
	ball.TopSurface = Enum.SurfaceType.Smooth
	ball.BottomSurface = Enum.SurfaceType.Smooth
	ball.CustomPhysicalProperties = PhysicalProperties.new(0.08, 0.5, 0.65, 1, 1)
	ball.CFrame = CFrame.new(CX, TOP + 7.2, ZM)
	ball.Anchored = false
	ball.Parent = m
	for _, turn in { CFrame.new(), CFrame.Angles(0, 0, math.pi / 2), CFrame.Angles(0, math.pi / 2, 0) } do
		-- three black bands: it reads as a ball when it rolls
		local band = Instance.new("Part")
		band.Name = "Band"
		band.Shape = Enum.PartType.Cylinder
		band.Size = V3(1.6, 14.15, 14.15)
		band.Material = Enum.Material.SmoothPlastic
		band.Color = Color3.fromRGB(24, 24, 26)
		band.CanCollide = false
		band.CanQuery = false
		band.Massless = true
		band.CastShadow = false
		band.CFrame = CFrame.new(ball.Position) * turn
		band.Parent = ball
		local w = Instance.new("WeldConstraint")
		w.Part0 = ball
		w.Part1 = band
		w.Parent = band
	end
	m:SetAttribute("Home", ball.Position)
	m:SetAttribute("FieldMin", V3(CX - HW - 60, -30, Z0 - 90))
	m:SetAttribute("FieldMax", V3(CX + HW + 60, 260, EDGE + 40))
	local sc = Instance.new("Script")
	sc.Name = "SoccerBall"
	sc.Source = [[
-- Keeps the soccer ball in play: a goal counts on that goal's board and the ball goes back to the centre spot;
-- a ball that leaves the field or drops under the map goes back too. Runs on the server (local copy maptest2).
local model = script.Parent
local ball = model:WaitForChild("Ball")
local home = model:GetAttribute("Home")
local lo, hi = model:GetAttribute("FieldMin"), model:GetAttribute("FieldMax")
local goals = {}
for _, name in { "North", "South" } do
	local zone = model:WaitForChild("Goal" .. name)
	goals[name] = { zone = zone, label = model:WaitForChild("Score" .. name):FindFirstChildOfClass("SurfaceGui").Count, n = 0 }
end
local function back()
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	ball.CFrame = CFrame.new(home)
end
local busy = false
while true do
	task.wait(0.2)
	if not busy and ball.Parent then
		local p = ball.Position
		local scored
		for _, g in goals do
			local rel = g.zone.CFrame:PointToObjectSpace(p)
			local s = g.zone.Size / 2
			if math.abs(rel.X) < s.X and math.abs(rel.Y) < s.Y + 6 and math.abs(rel.Z) < s.Z then scored = g end
		end
		if scored then
			busy = true
			scored.n += 1
			scored.label.Text = tostring(scored.n)
			task.wait(1.5)
			back()
			busy = false
		elseif p.X < lo.X or p.X > hi.X or p.Y < lo.Y or p.Y > hi.Y or p.Z < lo.Z or p.Z > hi.Z then
			back()
		end
	end
end
]]
	sc.Parent = m
	for _, x in { CX - HW - 10, CX + HW + 10 } do
		for _, z in { Z0 + 40, ZM, Z1 - 70 } do
			lampAt(m, x, z, if x < CX then 1 else -1, 0)
		end
	end
	C.waypoint("North strip: soccer field")
	local parts, lights, guis = C.count(m)
	return ("soccer: pitch %d x %d at x %d, ball 14 across, 2 goals 90 wide x 30 high; %d parts, %d lights, %d guis; %d trees moved out"):format(HW * 2, Z1 - Z0, CX, parts, lights, guis, cut)
end

-- the half pipe's curled wall as a rim piece (see 55_skate.lua)
local hpcf = src.HalfPipe:GetBoundingBox()
local wallParts = {}
for _, p in src.HalfPipe:GetChildren() do
	if p:IsA("BasePart") and p.Position.X - hpcf.X > 10 then table.insert(wallParts, p) end
end
local function rim(parent: Instance, px: number, pz: number, ox: number, oz: number, length: number)
	local out = V3(ox, 0, oz)
	local frame = CFrame.fromMatrix(V3(px, LIFT, pz), out, UP, out:Cross(UP))
	local m = Instance.new("Model")
	m.Name = "RimWall"
	for _, p in wallParts do
		local c = p:Clone()
		c.Size = V3(p.Size.X, p.Size.Y, length + (p.Size.Z - 600))
		c.CFrame = frame * CFrame.new(-(hpcf.X + 20), 0, -hpcf.Z) * p.CFrame
		c.Parent = m
	end
	m.Parent = parent
end
local ramps = src.Ramps:GetChildren()

if mode == "stunt" then
	C.waypoint("Before north strip: stunt yard")
	local f = C.own(np(), "StuntYard")
	local CX = cfg.CX or 1475
	local DZ = EDGE + 1593 -- (every z below is the north strip's, moved with the yard's open edge)
	local X0, X1, ZN = CX - 275, CX + 275, -2200 + DZ
	local cut = clearBox(X0 - 10, X1 + 10, ZN - 10, EDGE + 2)
	plaza(f, X0, X1, ZN, EDGE)
	for _, dx in { -140, 140 } do
		piece(src, "Loop", CX + dx, -1800 + DZ, 0, f)
	end
	group(near(ramps, 1259, 595, 112), 1259, 595.5, 0, CX, -1790 + DZ, "MegaJump", f)
	-- (no fun box: the user took it out by hand in Studio, 2026-11-14; earlier of the skate park's: "the random pyramid
	-- without the top looks wreird")
	rim(f, CX, ZN + 34, 0, -1, 430)
	rim(f, X0 + 34, -1890 + DZ, -1, 0, 500)
	rim(f, X1 - 34, -1890 + DZ, 1, 0, 500)
	for _, x in { X0 + 60, X1 - 60 } do
		lampAt(f, x, EDGE - 14, 0, -1)
		lampAt(f, x, -2120 + DZ, 0, 1)
	end
	lampAt(f, CX, -1930 + DZ, 0, 1)
	C.waypoint("North strip: stunt yard")
	local parts, lights = C.count(f)
	return ("stunt yard x %d..%d: %d parts, %d lights; %d trees moved out"):format(X0, X1, parts, lights, cut)
end

if mode == "jump" then
	C.waypoint("Before north strip: jump yard")
	local f = C.own(np(), "JumpYard")
	local CX, X0, X1, ZN = 2675, 2400, 2950, -2200
	local cut = clearBox(X0 - 10, X1 + 10, ZN - 10, EDGE + 2)
	plaza(f, X0, X1, ZN, EDGE)
	local out = {}
	local function put(from, name, x, z)
		local m = piece(from, name, x, z, 0, f)
		local cf, size = m:GetBoundingBox()
		-- its long side along z (into the gap)
		local ex = math.abs(cf.RightVector.X) * size.X + math.abs(cf.LookVector.X) * size.Z
		local ez = math.abs(cf.RightVector.Z) * size.X + math.abs(cf.LookVector.Z) * size.Z
		if ex > ez then
			m:Destroy()
			m = piece(from, name, x, z, 90, f)
			ex, ez = ez, ex
		end
		table.insert(out, ("%s %.0f x %.0f"):format(name, ex, ez))
		return m
	end
	put(map.CityStunts, "BeachStunts", CX, -1890)
	put(src, "HalfPipe", CX + 175, -1900)
	put(src, "WallRideTunnel", CX - 175, -1800)
	group(near(ramps, 1160, 466, 14), 1160, 466, math.pi, CX - 175, -2050, "Kicker", f)
	for _, x in { X0 + 40, X1 - 40 } do
		lampAt(f, x, EDGE - 14, 0, -1)
		lampAt(f, x, -1900, if x < CX then 1 else -1, 0)
		lampAt(f, x, -2160, 0, 1)
	end
	C.waypoint("North strip: jump yard")
	local parts, lights = C.count(f)
	return ("jump yard x %d..%d: %s; %d parts, %d lights; %d trees moved out"):format(X0, X1, table.concat(out, ", "), parts, lights, cut)
end

assert(mode == "net", "mode?")
local module = game.ReplicatedStorage.Shared.RoadNetwork
local ANCHOR = 'addEdge("RW_BS", "RW_BN", { kind = "highway", road = "Ring" })\n'
local BEGIN, END = "-- MT2 PARK ROAD BEGIN (local copy maptest2 only)\n", "-- MT2 PARK ROAD END\n"
local lines = { BEGIN, ('node("PR_1", %d, 0, -1320)\nnode("PR_2", %d, 0, -1460)\nnode("SR_J", %d, 0, %d)\n'):format(RX, RX, RX, ZR) }
local names = {}
for _, x in { -1100, -850, -600, -300, 0, RX, 700, 1000, 1250, 1475, 1750, 2050, 2350, 2675, 2950 } do
	if x == RX then
		table.insert(names, '"SR_J"')
	else
		local name = ("SR_%s%d"):format(if x < 0 then "W" else "E", math.abs(x))
		table.insert(lines, ('node("%s", %d, 0, %d)\n'):format(name, x, ZR))
		table.insert(names, '"' .. name .. '"')
	end
end
table.insert(lines, 'chain("ParkRoad", { "RN_N", "PR_1", "PR_2", "SR_J" }, { kind = "road", traffic = false })\n')
table.insert(lines, ('chain("StripRoad", { %s }, { kind = "road", traffic = false })\n'):format(table.concat(names, ", ")))
table.insert(lines, END)
local src_ = string.gsub(module.Source, "\r", "")
local b0 = string.find(src_, BEGIN, 1, true)
if b0 then
	local e0 = select(2, string.find(src_, END, b0, true))
	src_ = string.sub(src_, 1, b0 - 1) .. string.sub(src_, e0 + 1)
end
local a0, a1 = string.find(src_, ANCHOR, 1, true)
assert(a0, "anchor not found")
src_ = string.sub(src_, 1, a1) .. table.concat(lines) .. string.sub(src_, a1 + 1)
assert(loadstring(src_, "=RoadNetwork"))
C.waypoint("Before north strip: road data")
game:GetService("ScriptEditorService"):UpdateSourceAsync(module, function() return src_ end)
C.waypoint("North strip: road data")
return "RoadNetwork: Park Road + Strip Road (" .. #names .. " nodes on the strip), no AI traffic on them"
