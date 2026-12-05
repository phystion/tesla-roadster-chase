--!strict
-- CineStage: the cinematic's street, built on the client by code, far off the map, so it exists on every device wherever the
-- player is and whatever has streamed in (user: the reference's night chase). One long street along Z (cars drive toward -Z,
-- right lane +X) with a crossing at z = 0, and its street along X dressed the same way (the Roadster's sharp turn goes down it, +X;
-- the far corner of that turn is where the first cruiser ends up). The buildings are the map's own low-part kit buildings (11-40
-- MeshParts each, no SurfaceAppearance), which AdminAbuseService copies into ReplicatedStorage.AdminAbuseKit; without them, plain blocks.
-- Coordinates are stage-local: stage.origin * local = world. Nothing collides, nothing casts a shadow except the buildings.
--   Stage.build(origin) -> stage (yields a little every few parts)
--   stage:destroy()
--   stage.lampZ: sorted z of the lamps (the cabin's light sweeps follow them)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Stage = {}
Stage.__index = Stage

-- Kit: which way a building's street front looks in its own pivot space (degrees about Y from -Z; read off the models),
-- and how often it comes up (the cheaper the more).
Stage.Front = { building_01 = 0, building_02 = 0, building_03 = 0, building_04 = 0, building_09 = 0, building_12 = 0 }

local ROAD_W = 56
local WALK_W = 16
local SETBACK = ROAD_W / 2 + WALK_W + 1 -- the fronts stand here
local Z_MAX, Z_MIN = 780, -1620
local JUNCTION = 48 -- half width of the crossing's gap between the corner buildings

Stage.RoadW = ROAD_W
Stage.ZMax, Stage.ZMin = Z_MAX, Z_MIN

local C = Color3.fromRGB
local MAT = Enum.Material

local function newPart(folder: Instance, origin: CFrame, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = origin * cf
	p.Color = color
	p.Material = material or MAT.SmoothPlastic
	p.Parent = folder
	return p
end

-- Built in slices of a few ms: no frame stalls while the bars close, and none goes to waste (it used to give a whole frame to each
-- building: 58 frames of black, more on a slow phone).
local sliceFrom = 0
local function tick()
	if os.clock() - sliceFrom > 0.008 then
		task.wait()
		sliceFrom = os.clock()
	end
end

-- A copy of a kit building (or a block) with its street front toward +X (side -1) or -X (side 1), from zEdge away along the
-- street (dir -1 toward -Z, +1 toward +Z); returns the length it takes and how deep it is. stage.origin may be turned: that's a side street.
local function placeBuilding(stage: any, name: string, side: number, zEdge: number, dir: number): (number, number)
	local kit = ReplicatedStorage:FindFirstChild("AdminAbuseKit")
	local src = kit and kit:FindFirstChild(name)
	local origin = stage.origin
	local yaw = math.rad(if side < 0 then -90 else 90)
	if src and src:IsA("Model") then
		local m = src:Clone()
		local look = yaw + math.rad(Stage.Front[name] or 0)
		m:PivotTo(CFrame.Angles(0, look, 0))
		local box, size = m:GetBoundingBox()
		-- along the street and away from it, whichever way the model's own axes now lie
		local r = box.RightVector
		local alongZ, acrossX
		if math.abs(r.Z) > 0.7 then
			alongZ, acrossX = size.X, size.Z
		else
			alongZ, acrossX = size.Z, size.X
		end
		local target = Vector3.new(side * (SETBACK + acrossX / 2), box.Position.Y - m:GetPivot().Position.Y, zEdge + dir * alongZ / 2)
		local move = target - (box.Position - m:GetPivot().Position)
		m:PivotTo(origin * (CFrame.new(move) * CFrame.Angles(0, look, 0)))
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
			end
		end
		m.Parent = stage.folder
		table.insert(stage.buildings, m)
		tick()
		return alongZ, acrossX
	end
	-- no kit: a block in the street's colours
	local len, h = 110, 60 + (math.abs(zEdge) % 3) * 12
	newPart(stage.folder, origin, "Block", Vector3.new(70, h, len), CFrame.new(side * (SETBACK + 35), h / 2, zEdge + dir * len / 2), C(92, 70, 64), MAT.Brick)
	tick()
	return len, 70
end

local function lamp(stage: any, side: number, z: number, lit: boolean)
	local origin, f = stage.origin, stage.folder
	local x = side * (ROAD_W / 2 + 2.5)
	local steel = C(38, 40, 44)
	newPart(f, origin, "LampPole", Vector3.new(0.9, 27, 0.9), CFrame.new(x, 13.5, z), steel, MAT.Metal)
	newPart(f, origin, "LampArm", Vector3.new(13, 0.6, 0.7), CFrame.new(x - side * 6.5, 27, z), steel, MAT.Metal)
	local head = newPart(f, origin, "LampHead", Vector3.new(4.4, 0.5, 1.7), CFrame.new(x - side * 12, 26.6, z), C(255, 236, 200), MAT.Neon)
	if lit then
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Bottom
		l.Angle = 120
		l.Range = 62
		l.Brightness = 3
		l.Color = C(255, 226, 190)
		l.Shadows = false
		l.Parent = head
	end
	if not stage.sideStreet then
		table.insert(stage.lampZ, z)
	end
	tick()
end

-- A lit sign on a shop front: a colour in the dark, the reference's bokeh when out of focus.
local function sign(stage: any, side: number, z: number, y: number, w: number, h: number, color: Color3, blade: boolean)
	local origin, f = stage.origin, stage.folder
	local x = side * (SETBACK - 0.6)
	if blade then
		newPart(f, origin, "SignBlade", Vector3.new(3.4, h, 0.4), CFrame.new(x - side * 1.7, y, z), color, MAT.Neon)
	else
		newPart(f, origin, "SignFront", Vector3.new(0.4, h, w), CFrame.new(x, y, z), color, MAT.Neon)
	end
	tick()
end

local function trafficLight(stage: any, x: number, z: number, face: number)
	local origin, f = stage.origin, stage.folder
	newPart(f, origin, "SignalPole", Vector3.new(0.7, 18, 0.7), CFrame.new(x, 9, z), C(30, 32, 34), MAT.Metal)
	newPart(f, origin, "SignalBox", Vector3.new(1.6, 4.4, 1.6), CFrame.new(x, 17, z), C(26, 26, 22), MAT.Metal)
	newPart(f, origin, "SignalRed", Vector3.new(1.1, 1.1, 0.3), CFrame.new(x, 18.3, z + face * 0.8), C(255, 40, 34), MAT.Neon)
	tick()
end

function Stage.build(origin: CFrame): any
	local self = setmetatable({}, Stage) :: any
	self.origin = origin
	self.lampZ = {} :: { number }
	self.buildings = {} :: { Model }
	builtCount = 0
	local f = Instance.new("Folder")
	f.Name = "AdminAbuseStage"
	self.folder = f
	-- ground: dark past the street, under everything a high shot can see
	newPart(f, origin, "Ground", Vector3.new(6000, 2, 6000), CFrame.new(0, -2.2, -400), C(20, 22, 26), MAT.Concrete)
	local roadLen = Z_MAX - Z_MIN + 400
	local roadZ = (Z_MAX + Z_MIN) / 2
	local road = newPart(f, origin, "Road", Vector3.new(ROAD_W, 1, roadLen), CFrame.new(0, -0.5, roadZ), C(88, 90, 96), MAT.Asphalt)
	local cross = newPart(f, origin, "Cross", Vector3.new(1600, 1, ROAD_W), CFrame.new(0, -0.52, 0), C(88, 90, 96), MAT.Asphalt)
	pcall(function()
		road.MaterialVariant = "DP Road Wet"
		cross.MaterialVariant = "DP Road Wet"
	end)
	for _, side in { -1, 1 } do
		-- pavements either side of the crossing
		local walkC = C(104, 104, 108)
		local x = side * (ROAD_W / 2 + WALK_W / 2)
		local topLen = Z_MAX + 200 - JUNCTION
		local botLen = -JUNCTION - (Z_MIN - 200)
		newPart(f, origin, "Walk", Vector3.new(WALK_W, 0.8, topLen), CFrame.new(x, -0.2, JUNCTION + topLen / 2), walkC, MAT.Concrete)
		newPart(f, origin, "Walk", Vector3.new(WALK_W, 0.8, botLen), CFrame.new(x, -0.2, -JUNCTION - botLen / 2), walkC, MAT.Concrete)
		newPart(f, origin, "Walk", Vector3.new(800, 0.8, WALK_W), CFrame.new(side * 440, -0.2, ROAD_W / 2 + WALK_W / 2), walkC, MAT.Concrete)
		newPart(f, origin, "Walk", Vector3.new(800, 0.8, WALK_W), CFrame.new(side * 440, -0.2, -(ROAD_W / 2 + WALK_W / 2)), walkC, MAT.Concrete)
	end
	-- lines: a dashed centre line, a stop line each way
	local white = C(112, 112, 106)
	local z = Z_MAX
	while z > Z_MIN do
		if math.abs(z) > ROAD_W / 2 + 6 then
			newPart(f, origin, "Dash", Vector3.new(0.7, 0.05, 11), CFrame.new(0, 0.02, z), C(208, 170, 60))
			tick()
		end
		z -= 34
	end
	for i = -5, 5 do
		for _, s in { -1, 1 } do
			newPart(f, origin, "Zebra", Vector3.new(3, 0.05, 11), CFrame.new(i * 5, 0.02, s * (ROAD_W / 2 + 8)), white)
		end
		tick()
	end
	-- buildings down both sides: the cheap ones twice as often
	local order = { "building_02", "building_12", "building_03", "building_09", "building_02", "building_04", "building_03", "building_01" }
	local n = 0
	local corner = {} :: { [number]: number } -- how far the corner buildings reach along the crossing's street, by side * 10 + dir
	for _, side in { -1, 1 } do
		n += if side < 0 then 0 else 3
		for _, dir in { 1, -1 } do
			local edge = dir * JUNCTION
			while (if dir > 0 then edge < Z_MAX else edge > Z_MIN) do
				n += 1
				local len, deep = placeBuilding(self, order[n % #order + 1], side, edge, dir)
				if not corner[side * 10 + dir] then
					corner[side * 10 + dir] = deep
				end
				edge += dir * (len + 6)
				tick()
			end
		end
	end
	-- the crossing's street, each way: the same street turned, laid out along its own z. turn 90: its z is the stage's +X, its +x the
	-- stage's -Z. Its first building on each side starts past the corner building that's already there.
	local function sideStreet(turn: number, reach: number, xSide: number, signColors: { Color3 })
		local was = self.origin
		self.origin = origin * CFrame.Angles(0, math.rad(turn), 0)
		self.sideStreet = true
		for _, side in { -1, 1 } do
			local zSide = if turn > 0 then -side else side
			local edge = SETBACK + (corner[xSide * 10 + zSide] or 86) + 6
			while edge < reach do
				n += 1
				local len = placeBuilding(self, order[n % #order + 1], side, edge, 1)
				edge += len + 6
				tick()
			end
		end
		-- lamps down one side only: no pole stands between the crash shots' lenses and the corner
		local z = JUNCTION + 40
		local i = 0
		while z < reach do
			i += 1
			lamp(self, if turn > 0 then -1 else 1, z, i % 2 == 0)
			z += 90
		end
		z = ROAD_W / 2 + 22
		while z < reach do
			newPart(f, self.origin, "Dash", Vector3.new(0.7, 0.05, 11), CFrame.new(0, 0.02, z), C(208, 170, 60))
			tick()
			z += 34
		end
		for j = -5, 5 do
			newPart(f, self.origin, "Zebra", Vector3.new(3, 0.05, 11), CFrame.new(j * 5, 0.02, ROAD_W / 2 + 8), C(112, 112, 106))
			tick()
		end
		local rs = Random.new(turn + 200)
		z = JUNCTION + 60
		i = 0
		while z < reach do
			i += 1
			local s = if i % 2 == 0 then -1 else 1
			local col = signColors[rs:NextInteger(1, #signColors)]
			if i % 3 == 0 then
				sign(self, s, z, rs:NextNumber(16, 24), 0, rs:NextNumber(5, 8), col, true)
			else
				sign(self, s, z, rs:NextNumber(11, 15), rs:NextNumber(10, 22), rs:NextNumber(1.6, 3), col, false)
			end
			z += rs:NextNumber(34, 62)
		end
		self.origin = was
		self.sideStreet = false
	end
	local signColors = { C(190, 146, 40), C(186, 52, 44), C(50, 150, 140), C(190, 110, 40), C(176, 60, 96), C(70, 120, 180) }
	sideStreet(90, 760, 1, signColors)
	sideStreet(-90, 400, -1, signColors)
	-- the pavement's corners, where its two runs don't meet
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			newPart(f, origin, "Walk", Vector3.new(18, 0.8, 22), CFrame.new(sx * 37, -0.2, sz * 39), C(104, 104, 108), MAT.Concrete)
		end
	end
	-- lamps: both sides, every 90 studs in turn; not every one throws light
	z = Z_MAX - 20
	local k = 0
	while z > Z_MIN do
		k += 1
		if math.abs(z) > JUNCTION then
			lamp(self, if k % 2 == 0 then -1 else 1, z, k % 2 == 0 or k % 4 == 1)
		end
		z -= 90
	end
	-- and the crossing's four corners: the film's biggest moments happen there
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			lamp(self, sx, sz * 36, true)
		end
	end
	table.sort(self.lampZ)
	-- signs: warm reds and yellows with a teal among them, as in the reference's far street
	local colors = { C(190, 146, 40), C(186, 52, 44), C(50, 150, 140), C(190, 110, 40), C(176, 60, 96), C(70, 120, 180) }
	local rs = Random.new(11)
	z = Z_MAX - 30
	k = 0
	while z > Z_MIN do
		k += 1
		if math.abs(z) > JUNCTION + 14 then
			local side = if k % 2 == 0 then -1 else 1
			local col = colors[rs:NextInteger(1, #colors)]
			if k % 3 == 0 then
				sign(self, side, z, rs:NextNumber(16, 24), 0, rs:NextNumber(5, 8), col, true)
			else
				sign(self, side, z, rs:NextNumber(11, 15), rs:NextNumber(10, 22), rs:NextNumber(1.6, 3), col, false)
			end
		end
		z -= rs:NextNumber(34, 62)
	end
	-- signals at the crossing, a hydrant for the last side shot
	trafficLight(self, ROAD_W / 2 + 3, -ROAD_W / 2 - 4, 1)
	trafficLight(self, -ROAD_W / 2 - 3, -ROAD_W / 2 - 4, 1)
	trafficLight(self, ROAD_W / 2 + 3, ROAD_W / 2 + 4, -1)
	trafficLight(self, -ROAD_W / 2 - 3, ROAD_W / 2 + 4, -1)
	local hydrantCF = CFrame.new(ROAD_W / 2 + 3, 0, -1126)
	local fire = C(170, 36, 28)
	local function hydrantPart(name: string, size: Vector3, at: CFrame, shape: Enum.PartType)
		local p = newPart(f, origin, name, size, hydrantCF * at, fire, MAT.Metal)
		p.Shape = shape
	end
	-- a cylinder's axis is its X
	local up = CFrame.Angles(0, 0, math.rad(90))
	hydrantPart("HydrantFoot", Vector3.new(0.22, 1.5, 1.5), CFrame.new(0, 0.3, 0) * up, Enum.PartType.Cylinder)
	hydrantPart("HydrantBody", Vector3.new(2.1, 1.05, 1.05), CFrame.new(0, 1.35, 0) * up, Enum.PartType.Cylinder)
	hydrantPart("HydrantTop", Vector3.new(1.05, 1.05, 1.05), CFrame.new(0, 2.4, 0), Enum.PartType.Ball)
	hydrantPart("HydrantNub", Vector3.new(0.5, 0.26, 0.26), CFrame.new(0, 2.95, 0) * up, Enum.PartType.Cylinder)
	hydrantPart("HydrantArms", Vector3.new(1.7, 0.42, 0.42), CFrame.new(0, 1.75, 0), Enum.PartType.Cylinder)
	hydrantPart("HydrantNose", Vector3.new(1.3, 0.56, 0.56), CFrame.new(0, 1.75, 0) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
	-- smoke hanging over the crossing and over the roadblock (the shots switch it on)
	self.smoke = {}
	for _, spot in { { "Junction", Vector3.new(60, 1.5, -36), 20 }, { "Block", Vector3.new(4, 1.5, -705), 40 } } do
		local e = newPart(f, origin, "Smoke" .. spot[1], Vector3.new(spot[3] * 2, 1, 26), CFrame.new(spot[2]), C(0, 0, 0))
		e.Transparency = 1
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
		pe.Color = ColorSequence.new(C(150, 156, 170))
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 22) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.72), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(2.5, 4)
		pe.Speed = NumberRange.new(1, 4)
		pe.Rate = 0
		pe.LightInfluence = 0.5
		pe.Rotation = NumberRange.new(0, 360)
		pe.RotSpeed = NumberRange.new(-12, 12)
		pe.Parent = e
		self.smoke[spot[1]] = pe
	end
	-- what flies off the crash: where the cruiser trips on the kerb
	local d = newPart(f, origin, "Debris", Vector3.new(6, 3, 6), CFrame.new(50, 2.5, -32), C(0, 0, 0))
	d.Transparency = 1
	local de = Instance.new("ParticleEmitter")
	de.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	de.Color = ColorSequence.new(C(255, 214, 150))
	de.LightEmission = 0.7
	de.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.1) })
	de.Lifetime = NumberRange.new(0.4, 0.9)
	de.Speed = NumberRange.new(24, 60)
	de.SpreadAngle = Vector2.new(70, 40)
	de.Acceleration = Vector3.new(0, -70, 0)
	de.Rate = 0
	de.EmissionDirection = Enum.NormalId.Top
	de.Parent = d
	self.debris = de
	f.Parent = workspace
	return self
end

-- How close the nearest lamp is at this z (0..1: 1 right under it): the cabin's light sweep.
function Stage:lampNear(z: number): number
	local best = math.huge
	for _, lz in self.lampZ do
		local d = math.abs(lz - z)
		if d < best then
			best = d
		end
	end
	return math.exp(-(best * best) / 300)
end

function Stage:destroy()
	if self.folder then
		self.folder:Destroy()
		self.folder = nil
	end
end

return Stage
