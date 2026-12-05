-- mt2/soccer2.lua: the soccer field, second version (user, 2026-11-14: "make it so players can drive in on it, and
-- then when going into the filed the walls go up for each client. make the ball have a little less weight to it and
-- make it go faster if flipping into it. have a white trail behind the ball. if scoring add a confetti effect + sfx
-- and little ball vfx and spawn it back to middle. make it so the ball cant escape the walls and if hit above the
-- barrier it should bounce back into the field. also make it so the faster you go into the ball the furthur it goes.
-- And then for the walls adjust so they are curved up for players to go onto the wall.").
-- What it builds (local copy maptest2):
--   Map.MidPark.Soccer                  pitch, lines, goals, scoreboards, the ball (trail, burst), an INVISIBLE CAGE only the
--                                       ball touches (collision groups SoccerBall / SoccerCage), confetti + the goal
--                                       sound, the server Script (score, effects, back to the middle, who simulates the ball)
--   ReplicatedStorage.SoccerField       the field's numbers (attributes) + Walls: the curved walls (the half pipe's
--                                       curled wall) as each client raises them
--   StarterPlayerScripts.SoccerFieldClient   a LocalScript: with you out of the field the walls are down (you drive
--                                       straight in); once you are on the pitch they rise round it on YOUR screen; your
--                                       car's hits on the ball get a push that grows with your speed, more in a flip
-- The field has no solid boards any more: the sides are open until the walls come up.
local C = ...
local L = C.lib()
local map = C.map
local V3 = Vector3.new
local UP = Vector3.yAxis
local TOP, LIFT = 0.4, 0.2
local PhysicsService = game:GetService("PhysicsService")
local CX, HW, Z0, Z1 = 1152, 150, 1200, 1660
local ZM = (Z0 + Z1) / 2
local FOOT = 6 -- the walls' foot stands this far outside the lines
local DEEP = 34 -- a wall's depth
C.waypoint("Before soccer field v2")
local mp = L.folder(map, "MidPark")
local old = mp:FindFirstChild("Soccer")
if old then old:Destroy() end
local m = Instance.new("Model")
m.Name = "Soccer"
m.Parent = mp
for _, g in { "SoccerBall", "SoccerCage" } do
	pcall(function() PhysicsService:RegisterCollisionGroup(g) end)
end
for _, g in PhysicsService:GetRegisteredCollisionGroups() do
	if g.name ~= "SoccerBall" then
		PhysicsService:CollisionGroupSetCollidable(g.name, "SoccerCage", false)
	end
end
PhysicsService:CollisionGroupSetCollidable("SoccerBall", "SoccerCage", true)

-- the pitch (out to the walls' backs) and its lines
local OUT = FOOT + DEEP
L.part({ Name = "Pitch", Material = Enum.Material.Grass, Color = Color3.fromRGB(92, 128, 64),
	Size = V3((HW + OUT) * 2, 1, Z1 - Z0 + OUT * 2), CFrame = CFrame.new(CX, TOP - 0.5, ZM), Parent = m })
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

-- goals, nets, goal zones, scoreboards, confetti
local GW, GH, GD = 45, 30, 26
local post = { Name = "GoalFrame", Material = Enum.Material.Metal, Color = white, Parent = m }
local net = { Name = "GoalNet", Material = Enum.Material.Fabric, Color = Color3.fromRGB(225, 228, 232), Transparency = 0.45, CastShadow = false, Parent = m }
local CONFETTI = { Color3.fromRGB(255, 70, 70), Color3.fromRGB(255, 214, 60), Color3.fromRGB(70, 200, 255), Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 235, 120) }
for _, e in { { Z0 - FOOT, -1, "North" }, { Z1 + FOOT, 1, "South" } } do
	local z, s, name = e[1], e[2], e[3]
	for _, sx in { -1, 1 } do
		L.part(C.with(post, { Size = V3(2.4, GH, 2.4), CFrame = CFrame.new(CX + sx * GW, TOP + GH / 2, z) }))
		L.part(C.with(net, { Size = V3(1, GH, GD), CFrame = CFrame.new(CX + sx * GW, TOP + GH / 2, z + s * GD / 2) }))
	end
	L.part(C.with(post, { Size = V3(GW * 2 + 2.4, 2.4, 2.4), CFrame = CFrame.new(CX, TOP + GH + 1.2, z) }))
	L.part(C.with(net, { Size = V3(GW * 2, GH, 1), CFrame = CFrame.new(CX, TOP + GH / 2, z + s * GD) }))
	L.part(C.with(net, { Size = V3(GW * 2, 1, GD), CFrame = CFrame.new(CX, TOP + GH, z + s * GD / 2) }))
	L.part({ Name = "Goal" .. name, Size = V3(GW * 2 - 4, GH, GD - 6), CFrame = CFrame.new(CX, TOP + GH / 2, z + s * (GD / 2 + 3)),
		Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false, Parent = m })
	-- the scoreboard behind the goal: steel legs and a brace, a housing with a bezel and a hood, a lit screen that
	-- shows BOTH counts (left = balls in the north goal, cyan; right = in the south goal, orange), as each goal's bar light
	local accent = if name == "North" then Color3.fromRGB(90, 210, 255) else Color3.fromRGB(255, 150, 60)
	L.deco({ Name = "GoalLight", Size = V3(GW * 2 - 3, 0.5, 0.5), CFrame = CFrame.new(CX, TOP + GH + 1.2, z - s * 1.5),
		Material = Enum.Material.Neon, Color = accent, Parent = m })
	local sbm = Instance.new("Model")
	sbm.Name = "Scoreboard" .. name
	local face = V3(0, 0, -s)
	local bz = z + s * (GD + 8)
	local BW, BH, BD = 64, 26, 3.2
	local BY = TOP + GH + 12 + BH / 2
	local steel = { Material = Enum.Material.Metal, Color = Color3.fromRGB(58, 62, 70), Parent = sbm }
	local trim = { Material = Enum.Material.Metal, Color = Color3.fromRGB(128, 134, 142), CastShadow = false, Parent = sbm }
	local function at(x: number, y: number, fwd: number): CFrame
		local pos = V3(x, y, bz) + face * fwd
		return CFrame.lookAt(pos, pos + face)
	end
	local legH = BY - BH / 2 - TOP + 1
	for _, sx in { -1, 1 } do
		L.part(C.with(steel, { Name = "Leg", Size = V3(2.6, legH, 2.6), CFrame = at(CX + sx * 24, TOP - 0.5 + legH / 2, -0.4) }))
		L.part(C.with(steel, { Name = "Foot", Size = V3(7, 1.2, 7), CFrame = at(CX + sx * 24, TOP + 0.1, -0.4), CastShadow = false }))
	end
	L.part(C.with(steel, { Name = "Brace", Size = V3(46, 1.6, 1.6), CFrame = at(CX, TOP + GH + 6, -0.4), CastShadow = false }))
	L.part(C.with(steel, { Name = "Housing", Size = V3(BW, BH, BD), CFrame = at(CX, BY, 0), Color = Color3.fromRGB(30, 33, 39) }))
	for _, sy in { -1, 1 } do
		L.part(C.with(trim, { Name = "Bezel", Size = V3(BW, 1.4, 0.7), CFrame = at(CX, BY + sy * (BH / 2 - 0.7), BD / 2 + 0.3) }))
		L.part(C.with(trim, { Name = "Bezel", Size = V3(1.4, BH - 2.8, 0.7), CFrame = at(CX + sy * (BW / 2 - 0.7), BY, BD / 2 + 0.3) }))
	end
	L.part(C.with(steel, { Name = "Hood", Size = V3(BW + 3, 0.8, 8), CFrame = at(CX, BY + BH / 2 + 0.4, 2.6), CastShadow = false }))
	local sb = L.part({ Name = "Screen", Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(6, 7, 9),
		Size = V3(BW - 4.4, BH - 4.4, 0.3), CFrame = at(CX, BY, BD / 2 + 0.16), CastShadow = false, Parent = sbm })
	local g = Instance.new("SurfaceGui")
	g.Name = "Board"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 6 -- (TextScaled stops at 100 px: on a finer canvas the digits stay small)
	g.LightInfluence = 0
	g.Brightness = 1.4
	g.MaxDistance = 900
	g.Parent = sb
	local NORTH, SOUTH = Color3.fromRGB(90, 210, 255), Color3.fromRGB(255, 150, 60)
	local function frame(props)
		local fr = Instance.new("Frame")
		fr.BorderSizePixel = 0
		for k, v in props do (fr :: any)[k] = v end
		fr.Parent = g
		return fr
	end
	-- (seen from the pitch the north count is on the left of both boards)
	frame({ Size = UDim2.fromScale(0.5, 0.07), BackgroundColor3 = NORTH })
	frame({ Size = UDim2.fromScale(0.5, 0.07), Position = UDim2.fromScale(0.5, 0), BackgroundColor3 = SOUTH })
	frame({ Size = UDim2.fromScale(0.5, 0.03), Position = UDim2.fromScale(0, 0.97), BackgroundColor3 = NORTH, BackgroundTransparency = 0.5 })
	frame({ Size = UDim2.fromScale(0.5, 0.03), Position = UDim2.fromScale(0.5, 0.97), BackgroundColor3 = SOUTH, BackgroundTransparency = 0.5 })
	local function number(nm: string, x: number, col: Color3, text: string, w: number)
		local t = Instance.new("TextLabel")
		t.Name = nm
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(x, 0.53)
		t.Size = UDim2.fromScale(w, 0.78)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.TextColor3 = col
		t.Text = text
		t.Parent = g
		local st = Instance.new("UIStroke")
		st.Thickness = 2
		st.Color = Color3.new(col.R * 0.35, col.G * 0.35, col.B * 0.35)
		st.Parent = t
	end
	number("CountNorth", 0.24, NORTH, "0", 0.36)
	number("Colon", 0.5, Color3.fromRGB(210, 214, 220), ":", 0.1)
	number("CountSouth", 0.76, SOUTH, "0", 0.36)
	sbm.Parent = m
	-- confetti: a bar over the goal mouth firing up and out over the pitch
	local bar = L.part({ Name = "Confetti" .. name, Size = V3(GW * 2, 1, 1), CFrame = CFrame.lookAt(V3(CX, TOP + GH + 4, z), V3(CX, TOP + GH + 60, z - s * 60)),
		Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false, Parent = m })
	for _, col in CONFETTI do
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Confetti"
		pe.Enabled = false
		pe.Color = ColorSequence.new(col)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.7), NumberSequenceKeypoint.new(1, 1.2) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(1.8, 2.8)
		pe.Rate = 90
		pe.Speed = NumberRange.new(70, 120)
		pe.SpreadAngle = Vector2.new(50, 50)
		pe.Acceleration = V3(0, -75, 0)
		pe.Drag = 1.2
		pe.Rotation = NumberRange.new(0, 360)
		pe.RotSpeed = NumberRange.new(-260, 260)
		pe.EmissionDirection = Enum.NormalId.Front
		pe.Shape = Enum.ParticleEmitterShape.Box
		pe.LightEmission = 0.3
		pe.Squash = NumberSequence.new(0.6)
		pe.Parent = bar
	end
end
local snd = Instance.new("Sound")
snd.Name = "GoalSound"
snd.SoundId = "rbxassetid://125811601210646" -- the game's ring sound, pitched up (no goal sound of its own yet)
snd.Volume = 0.9
snd.PlaybackSpeed = 1.3
snd.RollOffMaxDistance = 700
snd.RollOffMinDistance = 120

-- the ball: lighter, bouncier; a white trail; a burst for a goal
local ball = Instance.new("Part")
ball.Name = "Ball"
ball.Shape = Enum.PartType.Ball
ball.Size = V3(14, 14, 14)
ball.Material = Enum.Material.SmoothPlastic
ball.Color = Color3.fromRGB(245, 245, 245)
ball.TopSurface = Enum.SurfaceType.Smooth
ball.BottomSurface = Enum.SurfaceType.Smooth
ball.CustomPhysicalProperties = PhysicalProperties.new(0.05, 0.4, 0.75, 1, 1)
ball.CollisionGroup = "SoccerBall"
ball.CFrame = CFrame.new(CX, TOP + 7.2, ZM)
ball.Anchored = false
ball.Parent = m
snd.Parent = ball
for _, turn in { CFrame.new(), CFrame.Angles(0, 0, math.pi / 2), CFrame.Angles(0, math.pi / 2, 0) } do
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
	band.CollisionGroup = "SoccerBall"
	band.CFrame = CFrame.new(ball.Position) * turn
	band.Parent = ball
	local w = Instance.new("WeldConstraint")
	w.Part0 = ball
	w.Part1 = band
	w.Parent = band
end
local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
a0.Name, a1.Name = "TrailA", "TrailB"
a0.Position, a1.Position = V3(0, 4.5, 0), V3(0, -4.5, 0)
a0.Parent, a1.Parent = ball, ball
local trail = Instance.new("Trail")
trail.Attachment0, trail.Attachment1 = a0, a1
trail.FaceCamera = true
trail.Lifetime = 0.55
trail.MinLength = 0.4
trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.25) })
trail.LightEmission = 0.5
trail.Parent = ball
local burst = Instance.new("ParticleEmitter")
burst.Name = "GoalBurst"
burst.Enabled = false
burst.Color = ColorSequence.new(Color3.fromRGB(255, 240, 170))
burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 0) })
burst.Lifetime = NumberRange.new(0.5, 0.9)
burst.Rate = 160
burst.Speed = NumberRange.new(30, 60)
burst.SpreadAngle = Vector2.new(180, 180)
burst.LightEmission = 1
burst.Parent = ball

-- the cage: invisible, only the ball touches it (walls at the curved walls' backs, a lid)
local CH = 170
local cage = { Name = "BallCage", Transparency = 1, CanQuery = false, CanTouch = false, CastShadow = false, CollisionGroup = "SoccerCage", Parent = m }
local cx0, cx1, cz0, cz1 = CX - HW - OUT, CX + HW + OUT, Z0 - OUT, Z1 + OUT
L.part(C.with(cage, { Size = V3(4, CH, cz1 - cz0 + 8), CFrame = CFrame.new(cx0 - 2, CH / 2, ZM) }))
L.part(C.with(cage, { Size = V3(4, CH, cz1 - cz0 + 8), CFrame = CFrame.new(cx1 + 2, CH / 2, ZM) }))
L.part(C.with(cage, { Size = V3(cx1 - cx0, CH, 4), CFrame = CFrame.new(CX, CH / 2, cz0 - 2) }))
L.part(C.with(cage, { Size = V3(cx1 - cx0, CH, 4), CFrame = CFrame.new(CX, CH / 2, cz1 + 2) }))
L.part(C.with(cage, { Size = V3(cx1 - cx0 + 8, 4, cz1 - cz0 + 8), CFrame = CFrame.new(CX, CH + 2, ZM) }))
m:SetAttribute("Home", ball.Position)
m:SetAttribute("CageMin", V3(cx0 - 30, -30, cz0 - 30))
m:SetAttribute("CageMax", V3(cx1 + 30, CH + 40, cz1 + 30))
-- lamps outside the walls
for _, x in { cx0 - 8, cx1 + 8 } do
	for _, z in { Z0 + 40, ZM, Z1 - 40 } do
		C.lamp(m, V3(x, TOP - 0.6, z), V3(if x < CX then 1 else -1, 0, 0), { height = 26, arm = 9, brightness = 5, name = "StreetLamp" })
	end
end

local sc = Instance.new("Script")
sc.Name = "SoccerBall"
sc.Source = C.fetch(C.BASE .. "soccer_server.lua")
sc.Parent = m

-- the walls each client raises: the half pipe's curled wall, in ReplicatedStorage
local RS = game:GetService("ReplicatedStorage")
local oldF = RS:FindFirstChild("SoccerField")
if oldF then oldF:Destroy() end
local field = Instance.new("Folder")
field.Name = "SoccerField"
field:SetAttribute("Centre", V3(CX, TOP, ZM))
field:SetAttribute("HalfX", HW)
field:SetAttribute("Z0", Z0)
field:SetAttribute("Z1", Z1)
field:SetAttribute("Drop", 64)
local walls = Instance.new("Model")
walls.Name = "Walls"
local src = map.StuntPark
local hpcf = src.HalfPipe:GetBoundingBox()
local wallParts = {}
for _, p in src.HalfPipe:GetChildren() do
	if p:IsA("BasePart") and p.Position.X - hpcf.X > 10 then table.insert(wallParts, p) end
end
local function rim(px: number, pz: number, ox: number, oz: number, length: number)
	local out = V3(ox, 0, oz)
	local frame = CFrame.fromMatrix(V3(px, LIFT, pz), out, UP, out:Cross(UP))
	for _, p in wallParts do
		local c = p:Clone()
		c.Size = V3(p.Size.X, p.Size.Y, length + (p.Size.Z - 600))
		c.CFrame = frame * CFrame.new(-(hpcf.X + 20), 0, -hpcf.Z) * p.CFrame
		c.Anchored = true
		c.Parent = walls
	end
end
rim(CX + HW + FOOT, ZM, 1, 0, Z1 - Z0 + OUT * 2) -- east
rim(CX - HW - FOOT, ZM, -1, 0, Z1 - Z0 + OUT * 2) -- west
local endLen = HW + FOOT - GW - 2
for _, sx in { -1, 1 } do
	rim(CX + sx * (GW + 2 + endLen / 2), Z0 - FOOT, 0, -1, endLen) -- north, either side of the goal
	rim(CX + sx * (GW + 2 + endLen / 2), Z1 + FOOT, 0, 1, endLen) -- south
end
walls.Parent = field
field.Parent = RS
local sps = game:GetService("StarterPlayer").StarterPlayerScripts
local oldL = sps:FindFirstChild("SoccerFieldClient")
if oldL then oldL:Destroy() end
local ls = Instance.new("LocalScript")
ls.Name = "SoccerFieldClient"
ls.Source = C.fetch(C.BASE .. "soccer_client.lua")
ls.Parent = sps
C.waypoint("Soccer field v2")
local parts, lights, guis = C.count(m)
return ("soccer v2: %d parts in the field (cage 5, ball 4), %d wall parts for clients, ball density 0.05; server script %d bytes, client script %d bytes"):format(parts, #walls:GetChildren(), #sc.Source, #ls.Source)
