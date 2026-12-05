--!strict
-- CarService: spawns the red cars, seats riders, and hands physics to whoever
-- drives (a player, or the car's controller running the AI autopilot).
-- The client that owns a car simulates it (DriveController); the server only
-- owns state: who sits where, who controls, where the autopilot is headed.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Config = require(Shared.Config)
local Stops = require(Shared.Stops)

local CarService = {}

type CarState = {
	model: Model,
	chassis: BasePart,
	driver: Humanoid?,
	artist: Humanoid?,
	controller: Player?,
	locked: boolean,
	lastHorn: number,
	conns: { RBXScriptConnection },
	seatConns: { [Humanoid]: RBXScriptConnection },
}

local cars: { [Model]: CarState } = {}
local folder: Folder

local function setupCollisionGroups()
	pcall(function()
		PhysicsService:RegisterCollisionGroup("Cars")
		PhysicsService:RegisterCollisionGroup("GhostCars")
	end)
	PhysicsService:CollisionGroupSetCollidable("GhostCars", "GhostCars", false)
	PhysicsService:CollisionGroupSetCollidable("GhostCars", "Cars", false)
	PhysicsService:CollisionGroupSetCollidable("Cars", "Cars", true)
end

-- The steering wheel turns on the client, so it rides a Motor6D instead of a weld.
local function rigSteeringWheel(model: Model, chassis: BasePart)
	local interior = model:FindFirstChild("Interior")
	if not interior then
		return
	end
	local wheel = interior:FindFirstChild("SteeringWheel") :: BasePart?
	local hub = interior:FindFirstChild("SteeringHub") :: BasePart?
	if not wheel then
		return
	end
	for _, p in { wheel, hub } do
		if p then
			for _, w in p:GetChildren() do
				if w:IsA("WeldConstraint") then
					w:Destroy()
				end
			end
		end
	end
	local m = Instance.new("Motor6D")
	m.Name = "SteeringMotor"
	m.Part0 = chassis
	m.Part1 = wheel
	m.C0 = chassis.CFrame:ToObjectSpace(wheel.CFrame)
	m.Parent = chassis
	if hub then
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = wheel
		wc.Part1 = hub
		wc.Parent = hub
	end
end

local function addConstraints(chassis: BasePart)
	local root = chassis:FindFirstChild("Root") :: Attachment
	local ao = Instance.new("AlignOrientation")
	ao.Name = "Steer"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = root
	ao.Responsiveness = 22
	ao.MaxTorque = math.huge
	ao.MaxAngularVelocity = 8
	ao.RigidityEnabled = false
	ao.CFrame = chassis.CFrame.Rotation
	ao.Parent = chassis
	local lv = Instance.new("LinearVelocity")
	lv.Name = "DriveVelocity"
	lv.Attachment0 = root
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	lv.MaxForce = 0
	lv.PlaneVelocity = Vector2.zero
	lv.Parent = chassis
	local vf = Instance.new("VectorForce")
	vf.Name = "HoverForce"
	vf.Attachment0 = root
	vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.ApplyAtCenterOfMass = true
	vf.Force = Vector3.zero
	vf.Parent = chassis
end

function CarService:Init()
	setupCollisionGroups()
	folder = Instance.new("Folder")
	folder.Name = "Cars"
	folder.Parent = workspace

	Net.on("CarHorn", function(player)
		local car = self:CarOfPlayer(player)
		if not car then
			return
		end
		local st = cars[car]
		local now = os.clock()
		if now - st.lastHorn < Config.Drive.HornCooldown then
			return
		end
		st.lastHorn = now
		local horn = st.chassis:FindFirstChild("Horn") :: Sound?
		if horn then
			horn:Play()
		end
	end)

	-- the driver picks the next stop (the glam artist does when an AI friend drives)
	Net.on("SetDestination", function(player, stopId)
		local stop = Stops.ById[stopId]
		local car = self:CarOfPlayer(player)
		if not stop or not car then
			return
		end
		local role = self:RoleOf(player)
		local aiDriving = car:GetAttribute("DriverUserId") == -1 or car:GetAttribute("Autopilot") == true
		if role ~= "Driver" and not (role == "Artist" and aiDriving) then
			return
		end
		car:SetAttribute("Destination", stopId)
		if aiDriving then
			car:SetAttribute("AutopilotTarget", stop.zone)
			car:SetAttribute("AutopilotArrived", nil)
		end
	end)

	Players.PlayerRemoving:Connect(function(p)
		for model, st in cars do
			if st.controller == p then
				st.controller = nil
				model:SetAttribute("ControllerUserId", nil)
				self:_promoteController(model)
			end
		end
	end)
end

function CarService:Start() end

-- Spawn a car of `kind` at `cframe` (ground level, facing LookVector).
function CarService:Spawn(kind: string, cframe: CFrame, opts: { ghost: boolean?, name: string? }?): Model
	-- the car templates live in ReplicatedStorage.Assets.Cars (the Garage previews them too)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local templates = (assets and assets:FindFirstChild("Cars")) or ServerStorage:WaitForChild("Cars")
	local src = templates:FindFirstChild(kind) or templates:FindFirstChild(Config.DefaultCar)
	local model = (src :: Model):Clone()
	model.Name = (opts and opts.name) or kind
	local chassis = model.PrimaryPart :: BasePart
	rigSteeringWheel(model, chassis)
	addConstraints(chassis)
	model:PivotTo(cframe + Vector3.new(0, 0.1, 0))
	local group = if opts and opts.ghost then "GhostCars" else "Cars"
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = group
		end
	end
	chassis.Anchored = true
	model:SetAttribute("CarKind", kind)
	model:SetAttribute("Ghost", opts and opts.ghost or false)
	CollectionService:AddTag(model, "GlamCar")
	model.Parent = folder
	cars[model] = {
		model = model,
		chassis = chassis,
		driver = nil,
		artist = nil,
		controller = nil,
		locked = false,
		lastHorn = 0,
		conns = {},
		seatConns = {},
	}
	-- radio sound starts silent
	return model
end

-- Puts the glam head on its stand on the dash, facing the passenger seat.
function CarService:MountHead(model: Model): Model?
	local st = cars[model]
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("GlamHead") :: Model?
	if not st or not template then
		return nil
	end
	local old = model:FindFirstChild("GlamHead", true)
	if old then
		old:Destroy()
	end
	local mount = Config.HeadMount[model:GetAttribute("CarKind") or ""] or Config.HeadMount.RangeRover
	local head = template:Clone()
	head.Name = "GlamHead"
	head:PivotTo(st.chassis.CFrame * mount)
	for _, p in head:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.CanTouch = false
			p.Massless = true
			p.CollisionGroup = st.chassis.CollisionGroup
			local w = Instance.new("WeldConstraint")
			w.Part0 = st.chassis
			w.Part1 = p
			w.Parent = p
		end
	end
	head.Parent = model:FindFirstChild("Interior") or model
	CollectionService:AddTag(head, "GlamHead")
	return head
end

function CarService:Despawn(model: Model)
	local st = cars[model]
	if st then
		for _, c in st.conns do
			c:Disconnect()
		end
		for _, c in st.seatConns do
			c:Disconnect()
		end
		cars[model] = nil
	end
	for _, seatName in { "DriverSeat", "PassengerSeat" } do
		local seat = model:FindFirstChild(seatName, true) :: Seat?
		if seat and seat.Occupant then
			seat.Occupant.Sit = false
			local weld = seat:FindFirstChild("SeatWeld")
			if weld then
				weld:Destroy()
			end
		end
	end
	model:Destroy()
end

function CarService:Get(model: Model)
	return cars[model]
end

function CarService:CarOfPlayer(player: Player): Model?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return nil
	end
	for model, st in cars do
		if st.driver == hum or st.artist == hum then
			return model
		end
	end
	return nil
end

function CarService:RoleOf(player: Player): string?
	local car = self:CarOfPlayer(player)
	if not car then
		return nil
	end
	local hum = (player.Character :: Model):FindFirstChildOfClass("Humanoid")
	local st = cars[car]
	if st.driver == hum then
		return "Driver"
	elseif st.artist == hum then
		return "Artist"
	end
	return nil
end

local function seatOf(model: Model, role: string): Seat?
	return model:FindFirstChild(if role == "Driver" then "DriverSeat" else "PassengerSeat", true) :: Seat?
end

-- Seats a humanoid (player or NPC). Keeps re-seating while the car is locked.
function CarService:SeatHumanoid(model: Model, humanoid: Humanoid, role: string)
	local st = cars[model]
	assert(st, "unknown car")
	local seat = seatOf(model, role)
	if not seat then
		return
	end
	if role == "Driver" then
		st.driver = humanoid
		local plr = Players:GetPlayerFromCharacter(humanoid.Parent)
		model:SetAttribute("DriverUserId", if plr then plr.UserId else -1)
	else
		st.artist = humanoid
		local plr = Players:GetPlayerFromCharacter(humanoid.Parent)
		model:SetAttribute("ArtistUserId", if plr then plr.UserId else -1)
	end
	-- one re-seat watcher per humanoid: a seat swap must not leave the old one behind
	local oldConn = st.seatConns[humanoid]
	if oldConn then
		oldConn:Disconnect()
		st.seatConns[humanoid] = nil
	end
	-- a seat swap: whoever sits in the target seat gets out first, or Sit() fails
	-- ("This Seat is occupied") and the newcomer is left standing in the car
	local occupant = seat.Occupant
	if occupant and occupant ~= humanoid then
		local w = seat:FindFirstChild("SeatWeld")
		if w then
			w:Destroy()
		end
		if occupant.SeatPart == seat then
			occupant.Sit = false
		end
		local deadline = os.clock() + 0.5
		while seat.Occupant ~= nil and seat.Occupant ~= humanoid and os.clock() < deadline do
			RunService.Heartbeat:Wait()
		end
	end
	-- free them from any seat they are still welded to (a lobby bay car, the other seat)
	local oldSeat = humanoid.SeatPart
	if oldSeat then
		local oldWeld = oldSeat:FindFirstChild("SeatWeld")
		if oldWeld then
			oldWeld:Destroy()
		end
		humanoid.Sit = false
	end
	local char = humanoid.Parent :: Model
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and not root.Anchored then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	if char then
		char:PivotTo(seat.CFrame + Vector3.new(0, 3, 0))
	end
	seat:Sit(humanoid)
	st.seatConns[humanoid] = humanoid.Seated:Connect(function(active)
		if not active and st.locked and cars[model] and humanoid.Health > 0 then
			task.delay(0.15, function()
				if cars[model] and st.locked and humanoid.Parent and not humanoid.SeatPart and st.seatConns[humanoid] then
					seat:Sit(humanoid)
				end
			end)
		end
	end)
end

function CarService:SetLocked(model: Model, locked: boolean)
	local st = cars[model]
	if st then
		st.locked = locked
		model:SetAttribute("Locked", locked)
	end
end

-- Gives the car's physics to `player` (they drive or run the autopilot).
function CarService:SetController(model: Model, player: Player?)
	local st = cars[model]
	if not st then
		return
	end
	st.controller = player
	if player then
		model:SetAttribute("AiDriven", nil)
		st.chassis.Anchored = false
		local ok, err = pcall(function()
			st.chassis:SetNetworkOwner(player)
		end)
		if not ok then
			warn("[CarService] could not hand network ownership:", err)
		end
		model:SetAttribute("ControllerUserId", player.UserId)
	else
		model:SetAttribute("ControllerUserId", nil)
		self:Park(model)
	end
end

function CarService:_promoteController(model: Model)
	local st = cars[model]
	if not st then
		return
	end
	-- driver left: the artist's client takes over with the autopilot
	for _, hum in { st.driver, st.artist } do
		if hum and hum.Parent then
			local plr = Players:GetPlayerFromCharacter(hum.Parent)
			if plr then
				model:SetAttribute("Autopilot", true)
				self:SetController(model, plr)
				return
			end
		end
	end
	self:Park(model)
end

function CarService:SetAutopilot(model: Model, enabled: boolean, target: Vector3?)
	model:SetAttribute("Autopilot", enabled)
	model:SetAttribute("AutopilotTarget", target)
	model:SetAttribute("AutopilotArrived", nil)
end

-- An AI friend drives: the server owns the physics (AiCarService steps it).
function CarService:SetAiDriven(model: Model, target: Vector3?)
	local st = cars[model]
	if not st then
		return
	end
	st.controller = nil
	model:SetAttribute("ControllerUserId", nil)
	model:SetAttribute("AiDriven", true)
	self:SetAutopilot(model, true, target)
	st.chassis.Anchored = false
	pcall(function()
		st.chassis:SetNetworkOwner(nil)
	end)
end

function CarService:Park(model: Model)
	local st = cars[model]
	if not st then
		return
	end
	pcall(function()
		st.chassis:SetNetworkOwner(nil)
	end)
	st.chassis.AssemblyLinearVelocity = Vector3.zero
	st.chassis.AssemblyAngularVelocity = Vector3.zero
end

-- Moves a car (and everyone in it) — server-authoritative, holding ownership while it lands.
function CarService:Teleport(model: Model, cframe: CFrame)
	local st = cars[model]
	if not st then
		model:PivotTo(cframe)
		return
	end
	local owner = st.controller
	pcall(function()
		st.chassis:SetNetworkOwner(nil)
	end)
	local wasAnchored = st.chassis.Anchored
	st.chassis.Anchored = true
	model:PivotTo(cframe + Vector3.new(0, 0.2, 0))
	task.wait(0.2)
	model:PivotTo(cframe + Vector3.new(0, 0.2, 0))
	st.chassis.AssemblyLinearVelocity = Vector3.zero
	if owner and owner.Parent and not wasAnchored then
		st.chassis.Anchored = false
		pcall(function()
			st.chassis:SetNetworkOwner(owner)
		end)
	else
		st.chassis.Anchored = wasAnchored
	end
end

function CarService:Unseat(model: Model)
	local st = cars[model]
	if not st then
		return
	end
	st.locked = false
	for _, c in st.seatConns do
		c:Disconnect()
	end
	table.clear(st.seatConns)
	for _, hum in { st.driver, st.artist } do
		if hum and hum.Parent then
			hum.Sit = false
			local seat = hum.SeatPart
			if seat then
				local weld = seat:FindFirstChild("SeatWeld")
				if weld then
					weld:Destroy()
				end
			end
			-- a player's character goes back to being simulated by its own client
			local plr = Players:GetPlayerFromCharacter(hum.Parent)
			local root = (hum.Parent :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
			if plr and root and not root.Anchored then
				pcall(function()
					root:SetNetworkOwner(plr)
				end)
			end
		end
	end
	st.driver = nil
	st.artist = nil
	model:SetAttribute("DriverUserId", nil)
	model:SetAttribute("ArtistUserId", nil)
end

function CarService:All(): { [Model]: CarState }
	return cars
end

return CarService
