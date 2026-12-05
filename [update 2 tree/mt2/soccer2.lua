-- mt2/soccer2.lua: the soccer field, THIRD version (local copy maptest2). The user's asks, 2026-11-14:
-- v2: "make it so players can drive in on it, and then when going into the filed the walls go up for each client ...
--      curved up for players to go onto the wall", a lighter ball, a white trail, confetti + sfx on a goal.
-- v3: "going into the stadium theres still an invisible wall on outside you have to climb. Make each side ground color
--      the color of side ... add a 5 minute timer after the ball is hit. add a hit sfx for ball after hit. Make edges
--      rounded instead of having a gap. add a exit ui button on screen ... give the ball less gravity still and dont
--      make it ... have this extreme effect on car when hit. make it so players can roll ball on top of car and ball
--      can go in air too. make ball explode as soon as it goes in goal and make the goal post itself rounded so cars
--      can drive up it and get out easily. make goals deeper too slightly."
-- v4 (after the user's drive): "the ramps should be part of the net itself" (each goal is a NET now: the curved ramp is
--      its back, white cords run over it, over the roof and down the sides; only the ramp is solid), "going into the
--      stadium from outside isnt a smooth drive, you have to drive up an invisible wall" (the pitch stands 0.6 over the
--      grass: a sloped skirt runs all round it now), the walls' rules, the EXIT button and the kick: soccer_client.lua /
--      soccer_server.lua.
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
-- THE GOAL'S BACK (third shape, 2026-11-14; user: "the net curve bottom is still way too long, first off dont make the ramp
-- white or different opacity then regular net, make the net itself slightly curfed in its back"): a net 38 deep (25 at first: "expand the back of the net so its furthur back").
-- Its back is the NET itself: a small curve at the foot (radius 14 up to 75 degrees), then straight on up at 75 degrees to
-- the roof. That back is solid and unseen (only the net's cords show, the same cords as everywhere on the net): a ball
-- stops in it, a fast car rides up it and out over the top. (Before: radius 70 / 42 degrees, 47 long, drawn as a
-- see-through white ramp; first: radius 45 / 70 degrees.)
-- (fourth, same day: "for the net, the back needs to be able to be climbed up against and look more properly integrated
-- into the model": the foot's curve is radius 22 now (a car's length follows it; 14 was a kink), the back's parts are tagged
-- Stick (the game's sticky wall handling, as its bowls and loops) so a car climbs it, and the net hangs on a frame: rails
-- from the posts' tops to the back, a rail across the back's top and one down each side of the back.)
-- (fifth: "back of net needs to be furthur back": LEAD 13 -> 30, the net is 55 deep; the pitch carries on under it on a goal
-- apron, since the back now stands past the pitch's own edge)
local RAMP_R, RAMP_DEG, LEAD = 22, 75, 30
local NORTH, SOUTH = Color3.fromRGB(90, 210, 255), Color3.fromRGB(255, 150, 60)
C.waypoint("Before soccer field v4")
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
-- a sloped skirt all round the pitch: from its edge (0.6 over the grass: that step was the "invisible wall" driving in)
-- down into the ground over 9 studs
do
	local SK, FALL = 9, 0.95
	local skirt = { Name = "PitchSkirt", Material = Enum.Material.Concrete, MaterialVariant = L.MV.Concrete, Color = Color3.fromRGB(146, 142, 136), CastShadow = false, Parent = m }
	for _, e in {
		{ CX, Z0 - OUT, 0, -1, (HW + OUT) * 2 + SK * 2 }, { CX, Z1 + OUT, 0, 1, (HW + OUT) * 2 + SK * 2 },
		{ CX - HW - OUT, ZM, -1, 0, Z1 - Z0 + OUT * 2 + SK * 2 }, { CX + HW + OUT, ZM, 1, 0, Z1 - Z0 + OUT * 2 + SK * 2 },
	} do
		local out = V3(e[3], 0, e[4])
		local high = V3(e[1], TOP, e[2])
		local low = high + out * SK - UP * FALL
		local slope = (low - high).Unit
		local along = out:Cross(UP)
		local normal = slope:Cross(along)
		if normal.Y < 0 then normal = -normal end
		L.part(C.with(skirt, { Size = V3(e[5], 0.6, (low - high).Magnitude + 0.3),
			CFrame = CFrame.fromMatrix((high + low) / 2 - normal * 0.3, along, normal), Tags = { "Ramp" } }))
	end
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
local rampP = { Name = "GoalRamp", Material = Enum.Material.SmoothPlastic, Color = white, Transparency = 1, CastShadow = false, Parent = m } -- (the net's back: solid, unseen)
local CONFETTI = { Color3.fromRGB(255, 70, 70), Color3.fromRGB(255, 214, 60), Color3.fromRGB(70, 200, 255), Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 235, 120) }
-- the back's profile, measured from the goal line (d = how far behind it, y = how high over the pitch)
local TOPA = math.rad(RAMP_DEG)
local ROOF = GH + 1.3 -- the roof's height over the pitch (the crossbar's middle)
local ARC_D, ARC_Y = RAMP_R * math.sin(TOPA), RAMP_R * (1 - math.cos(TOPA)) -- where the curve ends
local depth = LEAD + ARC_D + (ROOF - ARC_Y) / math.tan(TOPA) -- the net's depth at the roof
local function backY(d: number): number -- the back's height at d
	if d <= LEAD then return 0 end
	if d <= LEAD + ARC_D then return RAMP_R - math.sqrt(RAMP_R * RAMP_R - (d - LEAD) ^ 2) end
	return ARC_Y + (d - LEAD - ARC_D) * math.tan(TOPA)
end
local function backD(y: number): number -- how deep the net is at height y
	if y <= ARC_Y then return LEAD + math.sqrt(RAMP_R * RAMP_R - (RAMP_R - y) ^ 2) end
	return LEAD + ARC_D + (y - ARC_Y) / math.tan(TOPA)
end
for _, e in { { Z0 - FOOT, -1, "North", NORTH }, { Z1 + FOOT, 1, "South", SOUTH } } do
	local z, s, name, accent = e[1], e[2], e[3], e[4]
	for _, sx in { -1, 1 } do
		L.part(C.with(post, { Shape = Enum.PartType.Cylinder, Size = V3(GH, 2.6, 2.6), CFrame = CFrame.new(CX + sx * GW, TOP + GH / 2, z) * CFrame.Angles(0, 0, math.pi / 2) }))
	end
	L.part(C.with(post, { Shape = Enum.PartType.Cylinder, Size = V3(GW * 2 + 2.6, 2.6, 2.6), CFrame = CFrame.new(CX, TOP + GH + 1.3, z) }))
	L.deco({ Name = "GoalLight", Size = V3(GW * 2 - 3, 0.5, 0.5), CFrame = CFrame.new(CX, TOP + GH + 1.3, z - s * 1.6),
		Material = Enum.Material.Neon, Color = accent, Parent = m })
	-- THE GOAL APRON: the pitch carries on under the net as far as its back stands (in the side's colour), with the same
	-- sloped edge as the pitch on its three open sides
	do
		local d0, d1, half = OUT - FOOT, depth + 3, GW + 8 -- from the posts: where the pitch ends .. past the back
		if d1 > d0 then
			L.part({ Name = "GoalApron", Material = Enum.Material.SmoothPlastic, Color = accent, Size = V3(half * 2, 1, d1 - d0),
				CFrame = CFrame.new(CX, TOP - 0.5, z + s * (d0 + d1) / 2), Parent = m })
			local SK, FALL = 9, 0.95
			local skirt = { Name = "PitchSkirt", Material = Enum.Material.Concrete, MaterialVariant = L.MV.Concrete, Color = Color3.fromRGB(146, 142, 136), CastShadow = false, Parent = m }
			for _, e in {
				{ V3(CX, TOP, z + s * d1), V3(0, 0, s), half * 2 + SK * 2 },
				{ V3(CX - half, TOP, z + s * (d0 + d1 + SK) / 2), V3(-1, 0, 0), d1 - d0 + SK },
				{ V3(CX + half, TOP, z + s * (d0 + d1 + SK) / 2), V3(1, 0, 0), d1 - d0 + SK },
			} do
				local high, out = e[1], e[2]
				local low = high + out * SK - UP * FALL
				local slope = (low - high).Unit
				local along = out:Cross(UP)
				local normal = slope:Cross(along)
				if normal.Y < 0 then normal = -normal end
				L.part(C.with(skirt, { Size = V3(e[3], 0.6, (low - high).Magnitude + 0.3),
					CFrame = CFrame.fromMatrix((high + low) / 2 - normal * 0.3, along, normal), Tags = { "Ramp" } }))
			end
		end
	end
	-- the back: the curve at its foot in 8 strips, then one straight panel up to the roof
	local steps = 8
	for k = 1, steps do
		local a0, a1 = TOPA * (k - 1) / steps, TOPA * k / steps
		local am = (a0 + a1) / 2
		local pos = V3(CX, TOP + RAMP_R * (1 - math.cos(am)), z + s * (LEAD + RAMP_R * math.sin(am)))
		local n = V3(0, math.cos(am), -s * math.sin(am))
		local t = V3(0, math.sin(am), s * math.cos(am))
		local c = pos - n * 0.6
		L.part(C.with(rampP, { Size = V3(GW * 2 - 3, 1.2, 2 * RAMP_R * math.sin((a1 - a0) / 2) + 0.15), CFrame = CFrame.lookAt(c, c + t, n), Tags = { "Ramp", "Stick" } }))
	end
	do
		local n = V3(0, math.cos(TOPA), -s * math.sin(TOPA))
		local t = V3(0, math.sin(TOPA), s * math.cos(TOPA))
		local low = V3(CX, TOP + ARC_Y, z + s * (LEAD + ARC_D))
		local high = V3(CX, TOP + ROOF, z + s * depth)
		local c = (low + high) / 2 - n * 0.6
		L.part(C.with(rampP, { Size = V3(GW * 2 - 3, 1.2, (high - low).Magnitude + 0.15), CFrame = CFrame.lookAt(c, c + t, n), Tags = { "Ramp", "Stick" } }))
	end
	-- THE FRAME the net hangs on (the posts' own metal, solid like them): a rail from each post's top back to the back's top corner, a rail across the back's top, and down each side of
	-- the back a rail that follows it (straight, then round the foot's curve)
	do
		local rail = { Name = "GoalFrame", Material = Enum.Material.Metal, Color = white, CastShadow = false, Parent = m }
		local function tube(a: Vector3, b: Vector3, thick: number)
			L.part(C.with(rail, { Shape = Enum.PartType.Cylinder, Size = V3((b - a).Magnitude + thick * 0.5, thick, thick),
				CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0) }))
		end
		local function at(x: number, d: number, y: number): Vector3
			return V3(x, TOP + y, z + s * d)
		end
		for _, sx in { -1, 1 } do
			local x = CX + sx * GW
			tube(at(x, 0, ROOF), at(x, depth, ROOF), 2)
			tube(at(x, LEAD + ARC_D, ARC_Y), at(x, depth, ROOF), 1.6)
			for k = 1, 4 do
				local a0, a1 = TOPA * (k - 1) / 4, TOPA * k / 4
				tube(at(x, LEAD + RAMP_R * math.sin(a0), RAMP_R * (1 - math.cos(a0)) + 0.5), at(x, LEAD + RAMP_R * math.sin(a1), RAMP_R * (1 - math.cos(a1)) + 0.5), 1.6)
			end
		end
		tube(at(CX - GW, depth, ROOF), at(CX + GW, depth, ROOF), 2)
	end
	-- THE NET IS SOLID (user: "make it so the nets are solid since you can drive through the top of them"): an unseen
	-- panel behind the roof's cords and behind each side's, so nothing drives or flies through the net (in or out); the
	-- frame's rails are solid too. The way in and out of a goal is its mouth.
	L.part({ Name = "GoalNetWall", Size = V3(GW * 2, 1, depth), CFrame = CFrame.new(CX, TOP + ROOF, z + s * depth / 2),
		Transparency = 1, CastShadow = false, Parent = m })
	for _, sx in { -1, 1 } do
		L.part({ Name = "GoalNetWall", Size = V3(1, ROOF, depth), CFrame = CFrame.new(CX + sx * GW, TOP + ROOF / 2, z + s * depth / 2),
			Transparency = 1, CastShadow = false, Parent = m })
	end
	-- THE NET: white cords (Beams: no parts, nothing solid), the same everywhere: up the back (its
	-- curve, then straight), over the roof and down both sides
	do
		local holder = L.deco({ Name = "GoalNet", Size = V3(1, 1, 1), CFrame = CFrame.new(CX, TOP, z), Transparency = 1, Parent = m })
		local function cord(a: Vector3, b: Vector3, ta: Vector3?, tb: Vector3?, curve: number?)
			local A0, A1 = Instance.new("Attachment"), Instance.new("Attachment")
			A0.Parent, A1.Parent = holder, holder
			if ta and tb then
				A0.WorldCFrame = CFrame.fromMatrix(a, ta, V3(1, 0, 0):Cross(ta).Unit)
				A1.WorldCFrame = CFrame.fromMatrix(b, tb, V3(1, 0, 0):Cross(tb).Unit)
			else
				A0.WorldPosition, A1.WorldPosition = a, b
			end
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = A0, A1
			beam.Width0, beam.Width1 = 0.5, 0.5
			beam.FaceCamera = true
			beam.Color = ColorSequence.new(white)
			beam.Transparency = NumberSequence.new(0.05)
			beam.LightEmission = 0.25
			beam.LightInfluence = 0.5
			beam.Segments = if curve then 12 else 1
			beam.CurveSize0, beam.CurveSize1 = curve or 0, curve or 0
			beam.Parent = holder
		end
		local OFF = 0.45 -- the cords lie this far inside the back
		local nTop = V3(0, math.cos(TOPA), -s * math.sin(TOPA))
		local function onArc(x: number, a: number): Vector3
			local nrm = V3(0, math.cos(a), -s * math.sin(a))
			return V3(x, TOP + RAMP_R * (1 - math.cos(a)), z + s * (LEAD + RAMP_R * math.sin(a))) + nrm * OFF
		end
		local function onPanel(x: number, f: number): Vector3 -- f = 0 at the curve's end .. 1 at the roof
			local low = V3(x, TOP + ARC_Y, z + s * (LEAD + ARC_D))
			local high = V3(x, TOP + ROOF, z + s * depth)
			return low + (high - low) * f + nTop * OFF
		end
		local roofY = TOP + ROOF
		local backZ = z + s * depth
		local curve = 4 / 3 * math.tan(TOPA / 4) * RAMP_R
		local RIBS = 11
		for i = 0, RIBS - 1 do
			local x = CX - GW + 1.5 + (GW * 2 - 3) * i / (RIBS - 1)
			-- (no cords along the ground: user, "you dont need to have net under it just make the back furthur back")
			cord(onArc(x, 0), onArc(x, TOPA), V3(0, 0, s), V3(0, math.sin(TOPA), s * math.cos(TOPA)), curve) -- up the curve
			cord(onArc(x, TOPA), onPanel(x, 1)) -- straight up the back
			cord(V3(x, roofY, z), V3(x, roofY, backZ)) -- over the roof
		end
		local xl, xr = CX - GW + 1.5, CX + GW - 1.5
		for k = 0, 3 do -- across the back: on the curve ...
			local a = TOPA * k / 3
			cord(onArc(xl, a), onArc(xr, a))
		end
		for k = 1, 3 do -- ... and on the straight part
			cord(onPanel(xl, k / 3), onPanel(xr, k / 3))
		end
		for k = 1, 3 do
			local zz = z + (backZ - z) * k / 3
			cord(V3(CX - GW, roofY, zz), V3(CX + GW, roofY, zz)) -- across the roof
		end
		for _, sx in { -1, 1 } do
			local x = CX + sx * GW
			for k = 1, 4 do -- down the side, from the roof to the back's own line
				local d = depth * k / 4
				cord(V3(x, TOP + math.min(backY(d), ROOF), z + s * d), V3(x, roofY, z + s * d))
			end
			for k = 1, 3 do -- along the side, from the post to the back
				local y = ROOF * k / 4
				cord(V3(x, TOP + y, z), V3(x, TOP + y, z + s * backD(y)))
			end
		end
	end
	L.part({ Name = "Goal" .. name, Size = V3(GW * 2 - 6, 50, depth), CFrame = CFrame.new(CX, TOP + 25, z + s * (depth / 2 + 1.5)), -- (a goal = the ball's middle 1.5 past the posts)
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
ball.CFrame = CFrame.new(CX, TOP + 7.02, ZM) -- (resting on the pitch: 7.2 before = a little drop and bounce at every spawn)
ball.Anchored = true -- (still at its spot; the server script sets it free when a car comes near)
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
-- (0.72 of its weight held up = it falls as under 28 % gravity; 0.5 until the user's "still make the ball floatier ,
-- accelerate faster and lower gravity")
float.Force = V3(0, ball:GetMass() * workspace.Gravity * 0.72, 0)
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
field:SetAttribute("WallFoot", FOOT) -- (the walls' foot stands this far outside the lines: the client's pinch)
field:SetAttribute("WallOut", FOOT + 46) -- past the lines by this much = outside the walls = out of the stadium
field:SetAttribute("TimeUp", false)
local kick = Instance.new("RemoteEvent")
kick.Name = "Kick"
kick.Parent = field
for _, x in { CX - HW - OUT - 8, CX + HW + OUT + 8 } do
	for _, z in { Z0 + 20, Z1 - 20 } do
		C.lamp(m, V3(x, TOP - 0.6, z), V3(if x < CX then 1 else -1, 0, 0), { height = 26, arm = 9, brightness = 5, name = "StreetLamp" })
	end
end
-- the server side: in the copy a plain Script in the model; in the MAIN place Services/SoccerService (made from the same
-- file by port/make_modules.py) does it
local serverBytes = 0
if not C.main then
	local sc = Instance.new("Script")
	sc.Name = "SoccerBall"
	sc.Source = C.fetch(C.BASE .. "soccer_server.lua")
	sc.Parent = m
	serverBytes = #sc.Source
end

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
		-- NO RideWall tag on the stored walls. The half pipe's Backing carries it, and AChassis/WallRide takes EVERY tagged
		-- instance, also one that is not in the world: with the tag on this template (which lies at the walls' final
		-- place) the car's wall-ride assist built its unseen quarter-pipe and wall there while no wall was up (user, three
		-- times: "going into the stadium ... you have to drive up an invisible wall", "the invisible walls still are
		-- collidible before they go up"). The riding surface keeps Stick: that only counts on a part a wheel touches.
		game:GetService("CollectionService"):RemoveTag(c, "RideWall")
		c:SetAttribute("RideFaces", nil)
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
local clientBytes = 0
if not C.main then -- (in the MAIN place: Controllers/SoccerController)
	local ls = Instance.new("LocalScript")
	ls.Name = "SoccerFieldClient"
	ls.Source = C.fetch(C.BASE .. "soccer_client.lua")
	ls.Parent = sps
	clientBytes = #ls.Source
end
C.waypoint("Soccer field v4")
local parts = C.count(m)
return ("soccer v4: %d parts in the field, %d wall parts for clients (rounded corners), ball mass %.1f with 0.72 of its weight held up, no cage; server script %d bytes, client script %d bytes"):format(parts, #walls:GetChildren(), ball:GetMass(), serverBytes, clientBytes)
