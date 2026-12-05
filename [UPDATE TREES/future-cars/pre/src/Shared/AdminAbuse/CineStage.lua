--!strict
-- CineStage: the film's world: the real map's streets (user: "make the backdrop based on the current map not the map you used"). AdminAbuseService copies
-- them off the server's whole map, far off the map at Config.Cine.StageAt, and sends the copy (ReplicatedStorage.AdminAbuseSet) when a film or a countdown
-- is ordered; so it exists on every device wherever the player is and whatever has streamed in, with no other player's car, no traffic and no cop in it.
-- This shows that copy for the film and puts it back after, so a second film has nothing to wait for. By code here: only the ground (terrain can't be
-- copied; it's flat at y -0.5 to -1 under all of this) and the crash's and the barricade's smoke. Nothing collides.
--   Stage.build(origin, Shots, spec?) -> stage (origin: where the map's (0, 0, 0) is; yields until the copy has arrived, Config.FilmSet.WaitMax at the most)
--     spec (2026-11-13, a film's `stage`, CineFilms): { smoke = { Spot names }, debris = a Spot name, plates = { { name, material, x0, z0, x1, z1,
--     top } }, set = the copy's name }; what it leaves out: no smoke, no debris, the map's own ground (PLATES), "AdminAbuseSet"
--   stage:destroy()
--   stage:lampNear(worldPosition): 0..1, 1 right under a lamp (the cabin's light sweep)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))

local Stage = {}
Stage.__index = Stage

local C = Color3.fromRGB
local MAT = Enum.Material

local function newPart(folder: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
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
	p.CFrame = cf
	p.Color = color
	p.Material = material or MAT.SmoothPlastic
	p.Parent = folder
	return p
end

-- The ground under the copied streets, the map's own (any film on this map stands on it): terrain's colours, flat, under everything a high shot
-- can see. { name, material, x0, z0, x1, z1, top } in the map's coordinates.
local PLATES = {
	{ "Grass", MAT.Grass, -4000, -4000, 4000, 4000, -0.7 },
	{ "Downtown", MAT.Pavement, -520, -440, 400, 470, -0.55 }, -- the map's Pavement under downtown
	{ "Uptown", MAT.Ground, 620, -800, 1500, -60, -0.6 }, -- and bare ground round Uptown's blocks
}

-- The copy, whole if it gets here in time (what comes later still shows: it's under the same folder).
local function arrival(name: string): Instance?
	local from = os.clock()
	local most = Config.FilmSet.WaitMax
	local set = ReplicatedStorage:FindFirstChild(name)
	while not set and os.clock() - from < most do
		task.wait(0.1)
		set = ReplicatedStorage:FindFirstChild(name)
	end
	if not set then
		warn("[AdminCine] the film's streets didn't arrive")
		return nil
	end
	local want = (set:GetAttribute("Count") or 0) :: number
	local have = #set:GetDescendants()
	local conn = set.DescendantAdded:Connect(function()
		have += 1
	end)
	while have < want and os.clock() - from < most do
		task.wait(0.05)
	end
	conn:Disconnect()
	if have < want then
		warn("[AdminCine] the film's streets: only", have, "of", want, "arrived in time")
	end
	return set
end

function Stage.build(origin: CFrame, Shots: any, spec: any?): any
	local self = setmetatable({}, Stage) :: any
	local want = spec or {}
	self.origin = origin
	self.lamps = {} :: { Vector3 }
	local f = Instance.new("Folder")
	f.Name = "AdminAbuseStage"
	self.folder = f
	-- the ground: terrain's own colours, flat, under everything a high shot can see
	local terrain = workspace.Terrain
	local function ground(name: string, material: Enum.Material, x0: number, z0: number, x1: number, z1: number, top: number)
		local color = C(40, 44, 40)
		pcall(function()
			color = terrain:GetMaterialColor(material)
		end)
		newPart(f, name, Vector3.new(x1 - x0, 2, z1 - z0), origin * CFrame.new((x0 + x1) / 2, top - 1, (z0 + z1) / 2), color, material)
	end
	for _, row in want.plates or PLATES do
		ground(row[1], row[2], row[3], row[4], row[5], row[6], row[7])
	end
	-- smoke hanging over the film's spots (the chase: the crash and the barricade; the shots switch it on)
	self.smoke = {}
	for _, name in want.smoke or {} do
		local spot = Shots.Spots[name]
		local e = newPart(f, "Smoke" .. name, Vector3.new(spot.width * 2, 1, 26), origin * Shots.placeCF(spot.place) * CFrame.new(spot.at), C(0, 0, 0))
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
		self.smoke[name] = pe
	end
	-- what flies off the crash (a film with one: the Director emits it at a shot's fx.crash)
	local spot = if want.debris then Shots.Spots[want.debris] else nil
	if spot then
		local d = newPart(f, "Debris", Vector3.new(6, 3, 6), origin * Shots.placeCF(spot.place) * CFrame.new(spot.at), C(0, 0, 0))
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
	end
	f.Parent = workspace
	-- the real streets. Under the camera: nothing there is ever streamed out, on any device.
	local set = arrival(want.set or "AdminAbuseSet")
	self.set = set
	if set then
		set.Parent = workspace.CurrentCamera
		-- the real traffic lights: TrafficSignalController read each as it arrived, before its lenses had: it reads them again, and they work
		for _, m in set:GetChildren() do
			if m:IsA("Model") and m:HasTag("TrafficSignal") then
				m:RemoveTag("TrafficSignal")
				m:AddTag("TrafficSignal")
			end
		end
		-- the real lamps, for the light going by in the cabin
		for _, l in set:GetDescendants() do
			if l:IsA("SpotLight") or l:IsA("PointLight") then
				local part = l.Parent
				if part and part:IsA("BasePart") then
					table.insert(self.lamps, part.Position)
				end
			end
		end
	end
	return self
end

-- How close the nearest lamp is (0..1: 1 right under it): the cabin's light sweep. They stand about 24 studs off the car's line.
function Stage:lampNear(at: Vector3): number
	local best = math.huge
	for _, p in self.lamps do
		local dx, dz = p.X - at.X, p.Z - at.Z
		local d = dx * dx + dz * dz
		if d < best then
			best = d
		end
	end
	local reach = math.max(math.sqrt(best) - 24, 0)
	return math.exp(-(reach * reach) / 300)
end

function Stage:destroy()
	if self.folder then
		self.folder:Destroy()
		self.folder = nil
	end
	if self.set then
		-- back where it waits for the next film
		self.set.Parent = ReplicatedStorage
		self.set = nil
	end
end

return Stage
