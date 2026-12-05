-- mt2/soccer2.lua: the soccer field, THIRD version (local copy maptest2). The user's asks, 2026-11-14:
-- v2: "make it so players can drive in on it, and then when going into the filed the walls go up for each client ...
--      curved up for players to go onto the wall", a lighter ball, a white trail, confetti + sfx on a goal.
-- v3: "going into the stadium theres still an invisible wall on outside you have to climb. Make each side ground color
--      the color of side ... add a 5 minute timer after the ball is hit. add a hit sfx for ball after hit. Make edges
--      rounded instead of having a gap. add a exit ui button on screen ... give the ball less gravity still and dont
--      make it ... have this extreme effect on car when hit. make it so players can roll ball on top of car and ball
--      can go in air too. make ball explode as soon as it goes in goal and make the goal post itself rounded so cars
--      can drive up it and get out easily. make goals deeper too slightly."
-- Builds: Map.MidPark.Soccer (pitch in two side colours, lines, two goals = a frame + a curved ramp behind the line,
-- two scoreboards with both counts and the clock, the ball, sounds, confetti, the server Script),
-- ReplicatedStorage.SoccerField (numbers + Walls: curved walls with rounded corners that each client raises) and
-- StarterPlayerScripts.SoccerFieldClient. There is NO invisible cage any more (cars met it): the scripts keep the
-- ball in (it bounces off the field's edge and lid).
local C = ...
local L = C.lib()
local map = C.map
local V3 = Vector3.new
local UP = Vector3.yAxis
local TOP, LIFT = 0.4, 0.2
local CX, HW, Z0, Z1 = 1152, 150, 1200, 1660
local ZM = (Z0 + Z1) / 2
local FOOT, DEEP = 6, 34
local OUT = FOOT + DEEP
local RC = 50
local GW, GH = 45, 30
local RAMP_R, RAMP_DEG, LEAD = 45, 70, 10
local NORTH, SOUTH = Color3.fromRGB(90, 210, 255), Color3.fromRGB(255, 150, 60)
C.waypoint("Before soccer field v3")
local mp = L.folder(map, "MidPark")
local old = mp:FindFirstChild("Soccer")
if old then old:Destroy() end
local m = Instance.new("Model")
m.Name = "Soccer"
m.Parent = mp
-- trees and bushes out of the field and 12 round it (eight stood in the walls' line, the boards and a goal's ramp)
do
	local removed = C.removed("Mid")
	for _, t in map.Forest:GetDescendants() do
		if t:IsA("Model") then
			local p = t:GetPivot().Position
			if math.abs(p.X - CX) < HW + OUT + 28 and p.Z > Z0 - OUT - 36 and p.Z < Z1 + OUT + 36 then
				t:SetAttribute("MT2Parent", t.Parent:GetFullName())
				t.Parent = removed
			end
		end
	end
end

-- each half in its side's OWN colour, exactly (user: "ground colors dont match their actual colors its not vibrant
-- enough": the darker grass tones of before are gone; a smooth surface keeps the colour as it is)
for _, h in { { Z0 - OUT, ZM, NORTH }, { ZM, Z1 + OUT, SOUTH } } do
	L.part({ Name = "Pitch", Material = Enum.Material.SmoothPlastic, Color = h[3],
		Size = V3((HW + OUT) * 2, 1, h[2] - h[1]), CFrame = CFrame.new(CX, TOP - 0.5, (h[1] + h[2]) / 2), Parent = m })
end
local white = Color3.fromRGB(240, 240, 236)
local function line(ax, az, bx, bz)
	L.paintLine(V3(ax, TOP, az), V3(bx, TOP, bz), 1.2, white, { up = UP })
end
line(CX - HW, Z0, CX + HW, Z0); line(CX - HW, Z1, CX + HW, Z1)
line(CX - HW, Z0, CX - HW, ZM); line(CX - HW, ZM, CX - HW, Z1)
line(CX + HW, Z0, CX + HW, ZM); line(CX + HW, ZM, CX + HW, Z1)
line(CX - HW, ZM - 0.8, CX + HW, ZM - 0.8); line(CX - HW, ZM + 0.8, CX + HW, ZM + 0.8)
for k = 0, 23 do
	local a, b = k / 24 * math.pi * 2, (k + 1) / 24 * math.pi * 2
	line(CX + 50 * math.cos(a), ZM + 50 * math.sin(a), CX + 50 * math.cos(b), ZM + 50 * math.sin(b))
end
for _, e in { { Z0, 1 }, { Z1, -1 } } do
	local z, s = e[1], e[2]
	line(CX - 90, z, CX - 90, z + s * 70); line(CX + 90, z, CX + 90, z + s * 70); line(CX - 90, z + s * 70, CX + 90, z + s * 70)
end

local post = { Name = "GoalFrame", Material = Enum.Material.Metal, Color = white, Parent = m }
local rampP = { Name = "GoalRamp", Material = Enum.Material.Concrete, MaterialVariant = L.MV.Concrete, Color = Color3.fromRGB(146, 142, 136), Parent = m }
local CONFETTI = { Color3.fromRGB(255, 70, 70), Color3.fromRGB(255, 214, 60), Color3.fromRGB(70, 200, 255), Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 235, 120) }
local depth = LEAD + RAMP_R * math.sin(math.rad(RAMP_DEG))
for _, e in { { Z0 - FOOT, -1, "North", NORTH }, { Z1 + FOOT, 1, "South", SOUTH } } do
	local z, s, name, accent = e[1], e[2], e[3], e[4]
	for _, sx in { -1, 1 } do
		L.part(C.with(post, { Shape = Enum.PartType.Cylinder, Size = V3(GH, 2.6, 2.6), CFrame = CFrame.new(CX + sx * GW, TOP + GH / 2, z) * CFrame.Angles(0, 0, math.pi / 2) }))
	end
	L.part(C.with(post, { Shape = Enum.PartType.Cylinder, Size = V3(GW * 2 + 2.6, 2.6, 2.6), CFrame = CFrame.new(CX, TOP + GH + 1.3, z) }))
	L.deco({ Name = "GoalLight", Size = V3(GW * 2 - 3, 0.5, 0.5), CFrame = CFrame.new(CX, TOP + GH + 1.3, z - s * 1.6),
		Material = Enum.Material.Neon, Color = accent, Parent = m })
	local steps = 7
	for k = 1, steps do
		local a0, a1 = math.rad(RAMP_DEG * (k - 1) / steps), math.rad(RAMP_DEG * k / steps)
		local am = (a0 + a1) / 2
		local pos = V3(CX, TOP + RAMP_R * (1 - math.cos(am)), z + s * (LEAD + RAMP_R * math.sin(am)))
		local n = V3(0, math.cos(am), -s * math.sin(am))
		local t = V3(0, math.sin(am), s * math.cos(am))
		local c = pos - n * 0.6
		L.part(C.with(rampP, { Size = V3(GW * 2 - 3, 1.2, 2 * RAMP_R * math.sin((a1 - a0) / 2) + 0.15), CFrame = CFrame.lookAt(c, c + t, n), Tags = { "Ramp" } }))
	end
	L.part({ Name = "Goal" .. name, Size = V3(GW * 2 - 6, 50, depth), CFrame = CFrame.new(CX, TOP + 25, z + s * (depth / 2 + 5)),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Parent = m })
	local bar = L.part({ Name = "Confetti" .. name, Size = V3(GW * 2, 1, 1), CFrame = CFrame.lookAt(V3(CX, TOP + GH + 4, z), V3(CX, TOP + GH + 60, z - s * 60)),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Parent = m })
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

for _, e in { { "West", -1 }, { "East", 1 } } do
	local sbm = Instance.new("Model")
	sbm.Name = "Scoreboard" .. e[1]
	local px = CX + e[2] * (HW + OUT + 12) -- (16 before: the east board stood 2 studs onto the jump lane; 12 clears it and the walls)
	local base = CFrame.lookAt(V3(px, 0, ZM), V3(CX, 0, ZM))
	local BW, BH, BD = 72, 30, 3.2
	local BY = 62 + BH / 2
	local steel = { Material = Enum.Material.Metal, Color = Color3.fromRGB(58, 62, 70), Parent = sbm }
	local trim = { Material = Enum.Material.Metal, Color = Color3.fromRGB(128, 134, 142), CastShadow = false, Parent = sbm }
	local function at(x: number, y: number, fwd: number): CFrame
		return base * CFrame.new(x, y, -fwd)
	end
	local legH = BY - BH / 2 - TOP + 1
	for _, sx in { -1, 1 } do
		L.part(C.with(steel, { Name = "Leg", Size = V3(3, legH, 3), CFrame = at(sx * 26, TOP - 0.5 + legH / 2, -0.4) }))
		L.part(C.with(steel, { Name = "Foot", Size = V3(8, 1.2, 8), CFrame = at(sx * 26, TOP + 0.1, -0.4), CastShadow = false }))
	end
	L.part(C.with(steel, { Name = "Brace", Size = V3(50, 1.6, 1.6), CFrame = at(0, legH * 0.6, -0.4), CastShadow = false }))
	L.part(C.with(steel, { Name = "Brace", Size = V3(50, 1.6, 1.6), CFrame = at(0, legH * 0.25, -0.4), CastShadow = false }))
	L.part(C.with(steel, { Name = "Housing", Size = V3(BW, BH, BD), CFrame = at(0, BY, 0), Color = Color3.fromRGB(30, 33, 39) }))
	for _, sy in { -1, 1 } do
		L.part(C.with(trim, { Name = "Bezel", Size = V3(BW, 1.4, 0.7), CFrame = at(0, BY + sy * (BH / 2 - 0.7), BD / 2 + 0.3) }))
		L.part(C.with(trim, { Name = "Bezel", Size = V3(1.4, BH - 2.8, 0.7), CFrame = at(sy * (BW / 2 - 0.7), BY, BD / 2 + 0.3) }))
	end
	L.part(C.with(steel, { Name = "Hood", Size = V3(BW + 3, 0.8, 8), CFrame = at(0, BY + BH / 2 + 0.4, 2.6), CastShadow = false }))
	local sb = L.part({ Name = "Screen", Material = Enum.Material.SmoothPlastic, Color = Color3.fromRGB(6, 7, 9),
		Size = V3(BW - 4.4, BH - 4.4, 0.3), CFrame = at(0, BY, BD / 2 + 0.16), CastShadow = false, Parent = sbm })
	local g = Instance.new("SurfaceGui")
	g.Name = "Board"
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 6 -- (TextScaled stops at 100 px: on a finer canvas the digits stay small)
	g.LightInfluence = 0
	g.Brightness = 1.4
	g.MaxDistance = 1200
	g.Parent = sb
	-- the north goal is on the viewer's left on the east board (it looks west), on their right on the west board
	local leftIsNorth = e[2] > 0
	local leftName, rightName = if leftIsNorth then "North" else "South", if leftIsNorth then "South" else "North"
	local leftCol, rightCol = if leftIsNorth then NORTH else SOUTH, if leftIsNorth then SOUTH else NORTH
	local function frame(props)
		local fr = Instance.new("Frame")
		fr.BorderSizePixel = 0
		for k, v in props do (fr :: any)[k] = v end
		fr.Parent = g
	end
	frame({ Size = UDim2.fromScale(0.5, 0.06), BackgroundColor3 = leftCol })
	frame({ Size = UDim2.fromScale(0.5, 0.06), Position = UDim2.fromScale(0.5, 0), BackgroundColor3 = rightCol })
	local function text(nm: string, x: number, y: number, w: number, h: number, col: Color3, str: string)
		local t = Instance.new("TextLabel")
		t.Name = nm
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(x, y)
		t.Size = UDim2.fromScale(w, h)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.TextColor3 = col
		t.Text = str
		t.Parent = g
		local st = Instance.new("UIStroke")
		st.Thickness = 2
		st.Color = Color3.new(col.R * 0.35, col.G * 0.35, col.B * 0.35)
		st.Parent = t
	end
	text("Timer", 0.5, 0.25, 0.4, 0.3, Color3.fromRGB(235, 238, 242), "5:00")
	text("Count" .. leftName, 0.2, 0.64, 0.34, 0.6, leftCol, "0")
	text("Colon", 0.5, 0.68, 0.08, 0.44, Color3.fromRGB(210, 214, 220), ":")
	text("Count" .. rightName, 0.8, 0.64, 0.34, 0.6, rightCol, "0")
	sbm.Parent = m
end

local ball = Instance.new("Part")
ball.Name = "Ball"
ball.Shape = Enum.PartType.Ball
ball.Size = V3(14, 14, 14)
ball.Material = Enum.Material.SmoothPlastic
ball.Color = Color3.fromRGB(245, 245, 245)
ball.TopSurface = Enum.SurfaceType.Smooth
ball.BottomSurface = Enum.SurfaceType.Smooth
ball.CustomPhysicalProperties = PhysicalProperties.new(0.02, 0.4, 0.75, 1, 1) -- very light: a car barely feels it
ball.CFrame = CFrame.new(CX, TOP + 7.2, ZM)
ball.Anchored = false
ball.Parent = m
for _, turn in { CFrame.new(), CFrame.Angles(0, 0, math.pi / 2), CFrame.Angles(0, math.pi / 2, 0) } do
	local band = Instance.new("Part")
	band.Name = "Band"
	band.Shape = Enum.PartType.Cylinder
	band.Size = V3(1.6, 14.15, 14.15)
	band.Material = Enum.Material.SmoothPlastic
	band.Color = Color3.fromRGB(24, 24, 26)
	band.CanCollide = false
	band.CanQuery = false
	band.CanTouch = false
	band.Massless = true
	band.CastShadow = false
	band.CFrame = CFrame.new(ball.Position) * turn
	band.Parent = ball
	local w = Instance.new("WeldConstraint")
	w.Part0 = ball
	w.Part1 = band
	w.Parent = band
end
local centre = Instance.new("Attachment")
centre.Name = "Centre"
centre.Parent = ball
local float = Instance.new("VectorForce")
float.Name = "Float"
float.Attachment0 = centre
float.RelativeTo = Enum.ActuatorRelativeTo.World
float.ApplyAtCenterOfMass = true
float.Force = V3(0, ball:GetMass() * workspace.Gravity * 0.5, 0) -- half its weight held up: it hangs in the air
float.Parent = ball
local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
a0.Name, a1.Name = "TrailA", "TrailB"
a0.Position, a1.Position = V3(0, 4.5, 0), V3(0, -4.5, 0)
a0.Parent, a1.Parent = ball, ball
local trail = Instance.new("Trail")
trail.Attachment0, trail.Attachment1 = a0, a1
trail.FaceCamera = true
trail.Lifetime = 0.6
trail.MinLength = 0.4
trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.25) })
trail.LightEmission = 0.5
trail.Parent = ball
local function sound(name: string, id: string, volume: number, speed: number)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.RollOffMinDistance = 120
	s.RollOffMaxDistance = 800
	s.Parent = ball
end
sound("GoalSound", "rbxassetid://125811601210646", 0.9, 1.3) -- the game's ring sound, pitched up (no goal sound yet)
sound("HitSound", "rbxassetid://9113805607", 0.9, 1.5) -- the game's "thud", pitched up: a kick

local x0, x1, z0, z1 = CX - HW - OUT + 9, CX + HW + OUT - 9, Z0 - OUT + 9, Z1 + OUT - 9
local RS = game:GetService("ReplicatedStorage")
local oldF = RS:FindFirstChild("SoccerField")
if oldF then oldF:Destroy() end
local field = Instance.new("Folder")
field.Name = "SoccerField"
m:SetAttribute("Home", ball.Position)
for _, holder in { m, field } do
	holder:SetAttribute("Min", V3(x0, 0, z0))
	holder:SetAttribute("Max", V3(x1, 170, z1))
	holder:SetAttribute("GoalHalf", GW - 9)
	holder:SetAttribute("GoalDepth", depth + 6)
	holder:SetAttribute("CentreX", CX)
end
field:SetAttribute("Centre", V3(CX, TOP, ZM))
field:SetAttribute("HalfX", HW)
field:SetAttribute("Z0", Z0)
field:SetAttribute("Z1", Z1)
field:SetAttribute("Drop", 64)
for _, x in { CX - HW - OUT - 8, CX + HW + OUT + 8 } do
	for _, z in { Z0 + 20, Z1 - 20 } do
		C.lamp(m, V3(x, TOP - 0.6, z), V3(if x < CX then 1 else -1, 0, 0), { height = 26, arm = 9, brightness = 5, name = "StreetLamp" })
	end
end
local sc = Instance.new("Script")
sc.Name = "SoccerBall"
sc.Source = C.fetch(C.BASE .. "soccer_server.lua")
sc.Parent = m

-- the walls each client raises: the half pipe's curled wall, straight runs + rounded corners
local walls = Instance.new("Model")
walls.Name = "Walls"
local src = map.StuntPark
local hpcf = src.HalfPipe:GetBoundingBox()
local wallParts = {}
for _, p in src.HalfPipe:GetChildren() do
	if p:IsA("BasePart") and p.Position.X - hpcf.X > 10 then table.insert(wallParts, p) end
end
local function rim(px: number, pz: number, ox: number, oz: number, length: number?, radius: number?, step: number?)
	local out = V3(ox, 0, oz)
	local frame = CFrame.fromMatrix(V3(px, LIFT, pz), out, UP, out:Cross(UP))
	for _, p in wallParts do
		if radius and p.Name == "Backing" then continue end
		local len = length
		if radius then
			-- a corner: each strip as long as the arc at its own distance from the corner's centre
			len = (radius + (p.Position.X - hpcf.X - 20)) * (step :: number) + 0.5
		end
		local c = p:Clone()
		c.Size = V3(p.Size.X, p.Size.Y, (len :: number) + (p.Size.Z - 600))
		c.CFrame = frame * CFrame.new(-(hpcf.X + 20), 0, -hpcf.Z) * p.CFrame
		c.Anchored = true
		c.Parent = walls
	end
end
local sideLen = (Z1 - Z0 + FOOT * 2) - RC * 2
rim(CX + HW + FOOT, ZM, 1, 0, sideLen)
rim(CX - HW - FOOT, ZM, -1, 0, sideLen)
local endLen = HW + FOOT - RC - GW - 2
for _, sx in { -1, 1 } do
	rim(CX + sx * (GW + 2 + endLen / 2), Z0 - FOOT, 0, -1, endLen)
	rim(CX + sx * (GW + 2 + endLen / 2), Z1 + FOOT, 0, 1, endLen)
end
local SEG = 6
local stepA = math.rad(90 / SEG)
for _, c in { { -1, -1, 180 }, { 1, -1, 270 }, { 1, 1, 0 }, { -1, 1, 90 } } do
	local ox = CX + c[1] * (HW + FOOT - RC)
	local oz = if c[2] < 0 then Z0 - FOOT + RC else Z1 + FOOT - RC
	for s = 1, SEG do
		local phi = math.rad(c[3]) + stepA * (s - 0.5)
		local dx, dz = math.cos(phi), math.sin(phi)
		rim(ox + dx * RC, oz + dz * RC, dx, dz, nil, RC, stepA)
	end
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
C.waypoint("Soccer field v3")
local parts = C.count(m)
return ("soccer v3: %d parts in the field, %d wall parts for clients (rounded corners), ball mass %.1f with half its weight held up, no cage; server script %d bytes, client script %d bytes"):format(parts, #walls:GetChildren(), ball:GetMass(), #sc.Source, #ls.Source)
