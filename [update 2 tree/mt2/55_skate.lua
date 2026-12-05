-- mt2/55_skate.lua: the SKATE PARK monument beside the Center Link (user, 2026-11-14: "reference the skatepark in
-- midnight skatepark. it needs to be much bigger since its for cars and can add things like loops ... add it as one of
-- the monuments ... dont add any basketball hoops/anything that doesnt make sense"; of the first layout: "add new and
-- more cohesive assets for people to go left and right, in a crate, loops , etc"; of the second: "not too big fan of
-- dips, also use different assets to make it more cohesive still"; then asked for another pass).
-- FOURTH LAYOUT: an ARENA, 1,300 x 1,000, nothing sunk into the ground.
--   * the rim: the half pipe's curled wall stands along all four sides (open at the four corners and at the entrance),
--     so every line across the plaza ends in a wall that sends you back: that is what ties the park together
--   * the middle: a fun box (a raised deck with an incline on each side and at each corner) straight ahead of the
--     entrance, then the wooden mega jump with a wooden kicker either side, then the wall-ride tunnel
--   * left and right: a banked turn each way at the entrance and a second one, into a loop on each side, then a half
--     pipe (north lane) / the Ring's wall-ride wall (south lane), and out through the far corners
-- Loops, half pipe, tunnel, mega jump, kickers, wall-ride wall and the rim's wall are copies of the game's own stunt
-- pieces (Map.StuntPark, Map.CityStunts); new: the fun box (plain concrete wedges) and the four banked turns.
-- No courts, hoops or props. Owns Map.Loop1Land.SkatePark. Re-running rebuilds it.
local C = ...
local W = C.world()
local L = C.lib()
local T = workspace.Terrain
local V3 = Vector3.new
local UP = Vector3.yAxis
local ZC = -3400 -- the spine
local S = { x0 = -1100, x1 = 200, z0 = ZC - 500, z1 = ZC + 500 }
local TOP = 0.4 -- the plaza's surface = a road's
local LIFT = 0.2 -- the stunt park's plaza is 0.2 lower than a road: its pieces are lifted by this
local src = C.map.StuntPark
C.waypoint("Before Loop 1 skate park")
local park = C.own(C.landRoot(), "SkatePark")
local report = {}
local RAMP = { Material = Enum.Material.Concrete, MaterialVariant = L.MV.Concrete, Color = Color3.fromRGB(146, 142, 136) }

-- trees that stand where the plaza now is
local cut = 0
local treesF = C.landRoot():FindFirstChild("Trees")
if treesF then
	for _, m in treesF:GetChildren() do
		local p = m:GetPivot().Position
		if p.X > S.x0 - 30 and p.X < S.x1 + 30 and p.Z > S.z0 - 30 and p.Z < S.z1 + 30 then
			m:Destroy()
			cut += 1
		end
	end
end
-- ground back where the earlier layouts dug pits, then the plaza: one slab
for _, x in { -620, -720 } do
	T:FillBlock(CFrame.new(x, -11.1, ZC), V3(232, 17.8, 232), Enum.Material.Grass)
end
L.part({ Name = "Plaza", Material = Enum.Material.Concrete, MaterialVariant = "DP Road Wet", Color = Color3.fromRGB(70, 70, 73),
	Size = V3(S.x1 - S.x0, 1, S.z1 - S.z0), CFrame = CFrame.new((S.x0 + S.x1) / 2, TOP - 0.5, (S.z0 + S.z1) / 2), Parent = park })

-- a copy of a whole stunt model, its box's centre at (x, z), turned by yaw degrees
local function piece(from: Instance, name: string, x: number, z: number, yaw: number, lift: number?): Model
	local m = from[name]:Clone()
	local cf = m:GetBoundingBox()
	m:PivotTo(CFrame.new(x, cf.Y + (lift or LIFT), z) * CFrame.Angles(0, math.rad(yaw), 0) * cf.Rotation * cf:ToObjectSpace(m:GetPivot()))
	m.Parent = park
	return m
end
-- copies of loose stunt-park parts as one group: turned by yaw (radians) about (sx, sz), set down at (x, z)
local function group(parts: { BasePart }, sx: number, sz: number, yaw: number, x: number, z: number, name: string)
	local m = Instance.new("Model")
	m.Name = name
	for _, part in parts do
		local c = part:Clone()
		c.CFrame = CFrame.new(x, LIFT, z) * CFrame.Angles(0, yaw, 0) * CFrame.new(-sx, 0, -sz) * part.CFrame
		c.Parent = m
	end
	m.Parent = park
end
local function near(list: { Instance }, x: number, z: number, r: number): { BasePart }
	local t = {}
	for _, d in list do
		if d:IsA("BasePart") and math.abs(d.Position.X - x) < 30 and math.abs(d.Position.Z - z) < r then table.insert(t, d) end
	end
	return t
end
local ramps = src.Ramps:GetChildren()

-- THE RIM: one side of the half pipe (its curled wall, coping, cap, backing), any length, its foot along a line.
-- (px, pz) = the middle of the foot line, (ox, oz) = the way out of the arena
local hpcf = src.HalfPipe:GetBoundingBox()
local wallParts = {}
for _, p in src.HalfPipe:GetChildren() do
	if p:IsA("BasePart") and p.Position.X - hpcf.X > 10 then table.insert(wallParts, p) end
end
local rimParts = 0
local function rim(px: number, pz: number, ox: number, oz: number, length: number)
	local out = V3(ox, 0, oz)
	local frame = CFrame.fromMatrix(V3(px, LIFT, pz), out, UP, out:Cross(UP))
	local m = Instance.new("Model")
	m.Name = "RimWall"
	for _, p in wallParts do
		local c = p:Clone()
		c.Size = V3(p.Size.X, p.Size.Y, length + (p.Size.Z - 600))
		c.CFrame = frame * CFrame.new(-(hpcf.X + 20), 0, -hpcf.Z) * p.CFrame
		c.Parent = m
		rimParts += 1
	end
	m.Parent = park
end
local IN = 34 -- the wall's depth: its foot stands this far inside the plaza's edge
rim(-450, S.z0 + IN, 0, -1, 1020) -- north
rim(-450, S.z1 - IN, 0, 1, 1020) -- south
rim(S.x0 + IN, ZC, -1, 0, 460) -- west (the two lanes leave through the corners either side of it)
for _, s in { -1, 1 } do
	rim(S.x1 - IN, ZC + s * 290, 1, 0, 320) -- east, either side of the entrance
end
table.insert(report, ("rim: 5 walls, %d parts"):format(rimParts))

-- THE MIDDLE, west from the entrance: the fun box -> the wooden mega jump (a kicker either side) -> the wall-ride tunnel
do
	local FX, FW, FD, FH, RUN = -150, 200, 160, 24, 80 -- centre x, deck along x, deck along z, height, an incline's length
	local m = Instance.new("Model")
	m.Name = "FunBox"
	m.Parent = park -- (in the world from the start: the corners below are found by rays)
	local props = C.with(RAMP, { Parent = m })
	L.part(C.with(props, { Name = "Deck", Size = V3(FW, FH, FD), CFrame = CFrame.new(FX, TOP + FH / 2, ZC) }))
	local function incline(lowX: number, lowZ: number, dx: number, dz: number, width: number)
		local dir = V3(dx, 0, dz)
		local centre = V3(lowX, TOP, lowZ) + dir * (RUN / 2) + UP * (FH / 2)
		L.part(C.with(props, { Name = "Incline", Size = V3(width, FH, RUN), CFrame = CFrame.lookAt(centre, centre - dir), Tags = { "Ramp" } }), "WedgePart")
	end
	incline(FX - FW / 2 - RUN, ZC, 1, 0, FD)
	incline(FX + FW / 2 + RUN, ZC, -1, 0, FD)
	incline(FX, ZC - FD / 2 - RUN, 0, 1, FW)
	incline(FX, ZC + FD / 2 + RUN, 0, -1, FW)
	-- the four corners: a corner wedge each, turned until its high corner is the deck's
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local c = L.part(C.with(props, { Name = "InclineCorner", Size = V3(RUN, FH, RUN) }), "CornerWedgePart")
			local centre = V3(FX + sx * (FW / 2 + RUN / 2), TOP + FH / 2, ZC + sz * (FD / 2 + RUN / 2))
			local probe = V3(FX + sx * (FW / 2 + 6), 200, ZC + sz * (FD / 2 + 6)) -- just outside the deck's corner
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
	m.Parent = park
	table.insert(report, ("fun box %d x %d, %d high, inclines %d long: 9 parts"):format(FW, FD, FH, RUN))
end
group(near(ramps, 1259, 595, 112), 1259, 595.5, math.pi / 2, -480, ZC, "MegaJump")
for _, dz in { -95, 95 } do
	group(near(ramps, 1160, 466, 14), 1160, 466, -math.pi / 2, -450, ZC + dz, "Kicker")
end
piece(src, "WallRideTunnel", -820, ZC, 90)

-- LEFT AND RIGHT: a loop on each side lane, then a half pipe (north) / the Ring's wall-ride wall (south)
local SIDE = 300
for _, s in { -1, 1 } do
	piece(src, "Loop", -250, ZC + s * SIDE, 90)
end
piece(src, "HalfPipe", -740, ZC - SIDE, 90)
do
	local function wall(yaw: number): Model
		return piece(C.map.CityStunts, "RingEastWall", -740, ZC + SIDE + 40, yaw, 0)
	end
	local m = wall(90)
	local sum, n, back = 0, 0, nil
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "WallRide" then sum += d.Position.Z; n += 1 end
		if d:IsA("BasePart") and d.Name == "Backing" then back = d.Position.Z end
	end
	if back and n > 0 and sum / n > back then
		m:Destroy() -- its riding face looked away from the lane: turned round
		m = wall(270)
	end
	m.Name = "WallRide"
end

-- a banked concrete ribbon along points (y is set here): bank[i] in degrees (+ raises the right side of travel),
-- its low edge flush with the plaza, a wall under its high edge. -> parts made
local ribbons = Instance.new("Folder")
ribbons.Name = "Banks"
ribbons.Parent = park
local function ribbon(points: { Vector3 }, banks: { number }, width: number): number
	local pts = {}
	for i, p in points do
		pts[i] = V3(p.X, TOP + 0.05 + (width / 2) * math.sin(math.rad(math.abs(banks[i]))), p.Z)
	end
	local secs = L.sections(pts, banks, false)
	local n = 0
	local surf = C.with(RAMP, { Name = "Bank", Parent = ribbons })
	local wallP = C.with(RAMP, { Name = "BankWall", Parent = ribbons })
	for i = 1, #secs - 1 do
		for _ in L.quad(secs[i], secs[i + 1], -width / 2, width / 2, 1.2, surf) do n += 1 end
		local side = if banks[i] + banks[i + 1] >= 0 then 1 else -1
		local e1, e2 = L.secPoint(secs[i], side * (width / 2 + 0.7)), L.secPoint(secs[i + 1], side * (width / 2 + 0.7))
		local top = math.max(e1.Y, e2.Y) + 0.4
		if top - TOP > 1.2 then
			L.beam(V3(e1.X, top, e1.Z), V3(e2.X, top, e2.Z), 1.5, top - (TOP - 0.6), UP, wallP, 0.3)
			n += 1
		end
	end
	return n
end
local function rot(x: number, z: number, a: number): (number, number)
	local c, s = math.cos(a), math.sin(a)
	return x * c - z * s, x * s + z * c
end
-- a banked turn: from (x, z) heading (hx, hz), `turn` = 1 right / -1 left, 90 degrees at radius r; the ribbon starts
-- `skip` degrees in (the flat first part is the plaza itself) and runs `exit` studs straight on after the turn
local BANK = 28
local function turnBank(x: number, z: number, hx: number, hz: number, turn: number, r: number, skip: number, exit: number): number
	local ox, oz = x + (-hz) * r * turn, z + hx * r * turn
	local points = {}
	local steps = math.ceil((90 - skip) / 7.5)
	for k = 0, steps do
		local a = math.rad(skip + (90 - skip) * k / steps) * turn
		local px, pz = rot(x - ox, z - oz, a)
		table.insert(points, V3(ox + px, 0, oz + pz))
	end
	local ex, ez = rot(hx, hz, math.rad(90) * turn)
	local last = points[#points]
	for d = 20, exit, 20 do
		table.insert(points, V3(last.X + ex * d, 0, last.Z + ez * d))
	end
	local n = #points
	local banks = {}
	for i = 1, n do
		local u = (i - 1) / (n - 1)
		banks[i] = -turn * BANK * math.clamp(math.min(u, 1 - u) * 3, 0, 1)
	end
	return ribbon(points, banks, 40)
end
local bankParts = 0
for _, s in { 1, -1 } do -- s = 1: the north side (z smaller), -1: the south side
	bankParts += turnBank(190, ZC, -1, 0, s, 110, 40, 40) -- off the entrance, to the side
	bankParts += turnBank(80, ZC - s * (SIDE - 110), 0, -s, -s, 110, 0, 40) -- back to the west, onto the side lane
end
table.insert(report, ("4 banked turns: %d parts"):format(bankParts))

-- lamps: the street lamp at the open corners, beside the entrance, round the fun box and along the lanes
local lamps = 0
local function lampAt(x, z, ix, iz)
	C.lamp(park, V3(x, TOP - 0.6, z), V3(ix, 0, iz), { height = 26, arm = 9, brightness = 5, name = "StreetLamp" })
	lamps += 1
end
for _, sx in { S.x0 + 40, S.x1 - 40 } do
	for _, sz in { S.z0 + 40, S.z1 - 40 } do
		lampAt(sx, sz, if sx < -400 then 1 else -1, 0)
	end
end
for _, s in { -1, 1 } do
	lampAt(S.x1 - 6, ZC + s * 70, -1, 0)
	lampAt(60, ZC + s * 190, 0, -s)
	lampAt(-350, ZC + s * 190, 0, -s)
	for _, x in { -500, -700, -900 } do
		lampAt(x, ZC + s * 170, 0, s)
	end
end
table.insert(report, lamps .. " lamps")

-- the driveway from the Center Link (52 wide, the road's deck), and what stood in its way
local link
for _, ch in W.Chains do
	if ch.name == "CenterLink" then link = ch end
end
local bi, bd = 1, math.huge
for i, p in link.pts do
	if math.abs(p.Z - ZC) < bd then bi, bd = i, math.abs(p.Z - ZC) end
end
local P = link.pts[bi]
local a, b = V3(S.x1, TOP - 0.04, ZC), V3(P.X, TOP - 0.04, P.Z)
L.beam(a, b - (b - a).Unit * 14, 52, 2, UP, C.with(C.ROAD, { Name = "Driveway", Parent = park }), 0)
local function nearLine(p: Vector3): boolean
	local ab = b - a
	local u = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	local q = a + ab * u
	return V3(p.X - q.X, 0, p.Z - q.Z).Magnitude < 36
end
for _, f in { treesF, C.roadsRoot():FindFirstChild("CenterLink") } do
	if f then
		for _, m in f:GetChildren() do
			if m:IsA("Model") and (m.Name == "StreetLamp" or f.Name == "Trees") and nearLine(m:GetPivot().Position) then
				m:Destroy()
				cut += 1
			end
		end
	end
end
table.insert(report, ("driveway %.0f long; %d trees / lamps taken out of the way"):format((b - a).Magnitude, cut))
C.waypoint("Loop 1 skate park")
local parts, lights = C.count(park)
return ("skate park %d x %d: %d parts, %d lights | %s"):format(S.x1 - S.x0, S.z1 - S.z0, parts, lights, table.concat(report, "; "))
