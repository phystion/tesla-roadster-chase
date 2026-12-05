--!nonstrict
-- AChassis/Build (server): builds a player's Roadster as a real A-Chassis rig. A port of
-- DP VEXA Chassis' ECT/ChassisLoadHandler (A-Chassis 6.x Initialize), made constructive:
-- instead of welding a modelled car it creates the rig for the Roadster's dimensions
-- (AChassis/Tune.Rig) directly at the spawn CFrame. Same pieces and names as the loader:
--   Chassis (PrimaryPart, invisible body collider; A-Chassis' DriveSeat role) + Cabin collider
--   #Weight brick (sets the car's mass and centre of gravity)
--   Wheels/<FL|FR|RL|RR>: cylinder wheel with Arm (steers), Base, Axle, AxleP,
--     Base.Rotate (steering hinge), Arm.Steer (AlignOrientation, the loader's "New" power
--     steering), #AV (drive hinge motor) and #BV (brake hinge motor),
--     #SA / #SB + SusHinge + Spring: the loader's legacy swing-arm suspension (its
--     surface-hinge MakeJoints is replaced by a HingeConstraint)
--   #GRAVCOMP VectorForces on every massive part (the car feels Tune.GravComp gravity)
--   Chassis.Flip (AlignOrientation, the loader's "New" flip gyro)
-- Extra for Roadster Escape: #Weight.ArcadeForce (VectorForce for rockets, Stick gravity,
-- downforce) and Chassis.AirAssist (AlignOrientation for air control and the barrel roll),
-- both driven by AChassis/Arcade on the owning client.
-- Welds are Weld instances with explicit C0 (WeldConstraints can latch the wrong offset if
-- the model moves before it is parented).
-- Wheels (2026-10-20, user: "when you hit another car the wheels sometimes get messed up"):
-- the four tyre cylinders are in collision group "CarWheels", which touches only the world
-- (Default): another car (police, players) can only hit the body colliders, never shove a
-- wheel out of its arch. AChassis/Drive also puts a displaced wheel back (safety net), to the
-- RigRest pose (chassis space) stored on each moving part here.
-- Swing-arm stops (2026-10-29, a rear wheel found stuck 2.3 studs up inside the body): SusHinge
-- has limits just past the spring's travel (Tune.Rig.SusStop), so a hard hit can't push an arm
-- over centre, past the point where the spring's push turns it up instead of down.
--
-- API: Build.create(name, cframe, opts?) -> Model   (cframe = chassis CFrame, i.e. ground +
--        Rig.ChassisY). opts = { collisionGroup = string?, tune = Tune.forCar copy? }
--      Build.place(model, cframe)    rigid move of every part (teleports)

local Units = require(script.Parent:WaitForChild("Units"))
local TuneModule = require(script.Parent:WaitForChild("Tune"))

local Build = {}

local PhysicsService = game:GetService("PhysicsService")
local WHEEL_GROUP = "CarWheels"
Build.WheelGroup = WHEEL_GROUP

-- CarWheels collides with Default (roads, ramps, props, terrain) and nothing else.
local function wheelGroup(): string?
	local ok = pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(WHEEL_GROUP) then
			PhysicsService:RegisterCollisionGroup(WHEEL_GROUP)
		end
		for _, g in PhysicsService:GetRegisteredCollisionGroups() do
			if g.name ~= "Default" then
				PhysicsService:CollisionGroupSetCollidable(WHEEL_GROUP, g.name, false)
			end
		end
		PhysicsService:CollisionGroupSetCollidable(WHEEL_GROUP, "Default", true)
		-- RampFace (2026-11-03, the Coast tunnel's lips, build/map/tunnelramps.lua): those faces touch a car's tyres and the
		-- world, not the body box of a player's car (rampGroup): its square nose dug in and jammed a car crawling up to them
		if PhysicsService:IsCollisionGroupRegistered("RampFace") then
			PhysicsService:CollisionGroupSetCollidable(WHEEL_GROUP, "RampFace", true)
		end
	end)
	return if ok then WHEEL_GROUP else nil
end

local function rampGroup(bodyGroup: string?)
	pcall(function()
		if bodyGroup and PhysicsService:IsCollisionGroupRegistered("RampFace") then
			PhysicsService:CollisionGroupSetCollidable("RampFace", bodyGroup, false)
		end
	end)
end

-- RideAssist (2026-10-23): the invisible ramps / wall-ride pipes AChassis/Assist makes on the
-- driver's client collide with the car's tyres only (CarWheels): the body box never scrapes or
-- jams on them (its square nose would dig into a tight pipe), and nothing else touches them
-- (not Default: the world, characters, wrecks and every default raycast ignore them).
-- Groups registered later default to colliding with it, so every pair is set again on each
-- car build.
local ASSIST_GROUP = "RideAssist"
Build.AssistGroup = ASSIST_GROUP
local function assistGroup()
	pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(ASSIST_GROUP) then
			PhysicsService:RegisterCollisionGroup(ASSIST_GROUP)
		end
		for _, g in PhysicsService:GetRegisteredCollisionGroups() do
			PhysicsService:CollisionGroupSetCollidable(ASSIST_GROUP, g.name, g.name == WHEEL_GROUP)
		end
	end)
end

local SMOOTH = Enum.SurfaceType.Smooth
local FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

local function newPart(name: string, size: Vector3, cf: CFrame, parent: Instance, density: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	for _, f in FACES do
		(p :: any)[f] = SMOOTH
	end
	if density then
		p.CustomPhysicalProperties = PhysicalProperties.new(math.clamp(density, 0.01, 100), 0, 0, 100, 100)
	end
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart): Weld
	local w = Instance.new("Weld")
	w.Name = "Weld"
	w.Part0 = a
	w.Part1 = b
	w.C0 = a.CFrame:ToObjectSpace(b.CFrame)
	w.Parent = a
	return w
end

local function attach(parent: BasePart, name: string, world: CFrame?): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	if world then
		a.CFrame = parent.CFrame:ToObjectSpace(world)
	end
	a.Parent = parent
	return a
end

local function buildWheel(model: Model, folder: Instance, chassis: BasePart, base: CFrame, t, name: string, sx: number, z: number)
	local R = t.Rig
	local front = string.find(name, "F") ~= nil
	local r, w = R.WheelRadius, R.WheelWidth
	local ax = R.AxleSize
	local yW = r - R.ChassisY
	-- wheel frame: X axis points inboard on both sides (as in DP VEXA's cars)
	local W = base * CFrame.new(sx * R.WheelX, yW, z)
	local wheelCF = W * (if sx > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
	local camber = math.rad(if front then t.FCamber else t.RCamber)
	local toe = math.rad(if front then t.FToe else t.RToe)
	wheelCF = wheelCF * CFrame.Angles(0, if sx < 0 then -toe else toe, camber)

	local v = newPart(name, Vector3.new(w, 2 * r, 2 * r), wheelCF, folder)
	v.Shape = Enum.PartType.Cylinder
	v.CanCollide = true
	local wdensity = ((if front then t.FWheelWeight else t.RWheelWeight) * Units.Mass_kg) / (math.pi * r ^ 2 * w)
	v.CustomPhysicalProperties = PhysicalProperties.new(
		math.clamp(wdensity, 0.01, 100),
		if front then t.FTireFriction else t.RTireFriction,
		0,
		t.TireFrictionWeight,
		1
	)

	local arm = newPart("Arm", Vector3.new(ax, ax, ax), wheelCF, v, t.Rig.AxleDensity)
	local wbase = newPart("Base", Vector3.new(ax, ax, ax), wheelCF * CFrame.new(0, ax, 0), v, t.Rig.AxleDensity)
	local axle = newPart("Axle", Vector3.new(ax, ax, ax), wheelCF * CFrame.new(w / 2 + ax / 2, 0, 0), v, t.Rig.AxleDensity)
	local axlep = newPart("AxleP", Vector3.new(ax, ax, ax), wheelCF, v, t.Rig.AxleDensity)

	-- steering lock (A-Chassis "Auto": from the steering ratio and lock-to-lock)
	local steerOuter = (t.LockToLock * 180) / t.SteerRatio
	local steerInner = math.min(steerOuter - (steerOuter * (1 - t.Ackerman)), steerOuter * 1.2)
	if not front then
		steerOuter, steerInner = t.RSteerOuter, t.RSteerInner
	end

	-- legacy swing-arm suspension: #SA on the chassis, #SB on the wheel carrier, hinged
	-- inboard along the car's length; a coil spring near the wheel takes the load
	local inward = base.RightVector * -sx
	local upV = base.UpVector
	local wheelPos = W.Position
	local bone = if front then t.FWsBoneLen else t.RWsBoneLen
	local pivot = wheelPos + inward * bone + upV * R.PivotY
	local pivotCF = CFrame.fromMatrix(pivot, base.LookVector, upV)
	local sa = newPart("#SA", Vector3.new(ax, ax, ax), pivotCF, v, t.Rig.AxleDensity)
	local sb = newPart("#SB", Vector3.new(ax, ax, ax), pivotCF, v, t.Rig.AxleDensity)
	local hinge = Instance.new("HingeConstraint")
	hinge.Name = "SusHinge"
	hinge.Attachment0 = attach(sa, "SusHingeA", pivotCF)
	hinge.Attachment1 = attach(sb, "SusHingeB", pivotCF)
	-- stops just past the spring's travel (Tune.Rig.SusStop): the axis is the car's forward axis
	-- on both sides, so + lifts a left wheel and drops a right one
	local stop = R.SusStop
	if stop then
		hinge.LimitsEnabled = true
		hinge.UpperAngle = if sx < 0 then stop.Up else stop.Down
		hinge.LowerAngle = -(if sx < 0 then stop.Down else stop.Up)
	end
	hinge.Parent = sa
	local len = if front then t.FSusLength else t.RSusLength
	local ang = math.rad(if front then t.FSusAngle else t.RSusAngle)
	local bottom = wheelPos + inward * R.SpringInset
	local top = bottom + inward * len * math.cos(ang) + upV * len * math.sin(ang)
	local sp = Instance.new("SpringConstraint")
	sp.Name = "Spring"
	sp.Attachment0 = attach(sa, "SAtt", CFrame.new(top))
	sp.Attachment1 = attach(wbase, "SBAtt", CFrame.new(bottom))
	sp.LimitsEnabled = true
	sp.Visible = t.SpringsVisible
	sp.Coils = 6
	sp.Radius = 0.2
	sp.Thickness = 0.1
	if front then
		sp.Damping = t.FSusDamping * 1000 * Units.Damping_N_sdivm
		sp.Stiffness = t.FSusStiffness * 9806.65 * Units.Stiffness_Ndivm
		sp.FreeLength = t.FSusLength + t.FPreCompress
		sp.MaxLength = t.FSusLength + t.FExtensionLim
		sp.MinLength = t.FSusLength - t.FCompressLim
	else
		sp.Damping = t.RSusDamping * 1000 * Units.Damping_N_sdivm
		sp.Stiffness = t.RSusStiffness * 9806.65 * Units.Stiffness_Ndivm
		sp.FreeLength = t.RSusLength + t.RPreCompress
		sp.MaxLength = t.RSusLength + t.RExtensionLim
		sp.MinLength = t.RSusLength - t.RCompressLim
	end
	sp.Parent = v

	-- steering hinge between Base and Arm (vertical axis), rigid at the rear
	local ra0 = Instance.new("Attachment")
	ra0.Name = "RotationAttachment0"
	ra0.Position = Vector3.new(0, -ax / 2, 0)
	ra0.Orientation = Vector3.new(0, 0, 90)
	ra0.Parent = wbase
	local ra1 = Instance.new("Attachment")
	ra1.Name = "RotationAttachment1"
	ra1.Position = Vector3.new(0, ax / 2, 0)
	ra1.Orientation = Vector3.new(0, 0, 90)
	ra1.Parent = arm
	local rot = Instance.new("HingeConstraint")
	rot.Name = "Rotate"
	rot.LimitsEnabled = true
	rot.UpperAngle = math.max(steerOuter, steerInner)
	rot.LowerAngle = -rot.UpperAngle
	rot.Attachment0 = ra0
	rot.Attachment1 = ra1
	rot.Parent = wbase

	if front then
		local s0 = Instance.new("Attachment")
		s0.Name = "SteerAttach0"
		s0.Parent = arm
		local s1 = Instance.new("Attachment")
		s1.Name = "SteerAttach1"
		s1.Position = Vector3.new(0, -ax, 0) -- same pose as SteerAttach0 (Base sits ax above the Arm)
		s1.Parent = wbase
		local steer = Instance.new("AlignOrientation")
		steer.Name = "Steer"
		steer.Mode = Enum.OrientationAlignmentMode.TwoAttachment
		steer.ReactionTorqueEnabled = true
		steer.RigidityEnabled = true
		steer.Attachment0 = s0
		steer.Attachment1 = s1
		steer.Parent = arm
	end

	-- drive (#AV) and brake (#BV) motors between AxleP and the wheel; left wheels flip the
	-- attachments so +AngularVelocity drives forward on both sides
	local function motor(nameM: string, a0: string, a1: string): HingeConstraint
		local h = Instance.new("HingeConstraint")
		h.Name = nameM
		h.ActuatorType = Enum.ActuatorType.Motor
		local at0 = Instance.new("Attachment")
		at0.Name = a0
		local at1 = Instance.new("Attachment")
		at1.Name = a1
		if sx < 0 then
			at0.Orientation = Vector3.new(0, 180, 0)
			at1.Orientation = Vector3.new(0, 180, 0)
		end
		at0.Parent = axlep
		at1.Parent = v
		h.Attachment0 = at0
		h.Attachment1 = at1
		h.AngularVelocity = 0
		h.MotorMaxTorque = 0
		h.Parent = v
		return h
	end
	motor("#AV", "AA", "AB")
	local bv = motor("#BV", "BA", "BB")
	-- parked until the owner's Drive takes over
	bv.MotorMaxTorque = t.PBrakeForce * 9.80665 * Units.Force_N * (if front then t.PBrakeBias else 1 - t.PBrakeBias) + t.BrakeForce * 9.80665 * Units.Force_N * 0.5

	-- welds (all poses are final now)
	weld(chassis, sa)
	weld(sb, wbase)
	weld(arm, axle)
	weld(axlep, axle)
	if not front then
		weld(wbase, axle)
	end
	-- each moving part's rest pose in chassis space: AChassis/Drive's wheel guard puts a displaced
	-- wheel back to these (#SA is welded to the chassis)
	for _, p in { v, arm, wbase, axle, axlep, sb } do
		p:SetAttribute("RigRest", chassis.CFrame:ToObjectSpace(p.CFrame))
	end
	return v
end

function Build.create(name: string, cf: CFrame, opts: { collisionGroup: string?, tune: any? }?): Model
	local t = (opts and opts.tune) or TuneModule.forCar(nil)
	local R = t.Rig
	local model = Instance.new("Model")
	model.Name = name

	local chassis = newPart("Chassis", R.Collider, cf, model)
	chassis.CanCollide = true
	chassis.CanQuery = true
	chassis.CanTouch = true
	chassis.Massless = true
	chassis.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.35, 0.05, 1, 1)
	model.PrimaryPart = chassis
	local root = Instance.new("Attachment")
	root.Name = "Root"
	root.Parent = chassis

	local cabin = newPart("Cabin", R.Cabin.Size, cf * CFrame.new(R.Cabin.Offset), model)
	cabin.CanCollide = true
	cabin.Massless = true
	cabin.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.35, 0.05, 1, 1)
	weld(chassis, cabin)

	local wheels = Instance.new("Model")
	wheels.Name = "Wheels"
	wheels.Parent = model
	local list = {
		{ "FL", -1, R.FrontZ },
		{ "FR", 1, R.FrontZ },
		{ "RL", -1, R.RearZ },
		{ "RR", 1, R.RearZ },
	}
	local wheelParts = {}
	for _, e in list do
		table.insert(wheelParts, buildWheel(model, wheels, chassis, cf, t, e[1], e[2], e[3]))
	end

	-- #Weight: the rest of the car's mass, between the axles, low (battery floor)
	local mass = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and not d.Massless then
			mass += d.Mass
		end
	end
	local centerF = (wheelParts[1].Position + wheelParts[2].Position) / 2
	local centerR = (wheelParts[3].Position + wheelParts[4].Position) / 2
	local center = centerR:Lerp(centerF, t.WeightDist / 100)
	local wsize = Vector3.new(t.WeightBSize[1], t.WeightBSize[2], t.WeightBSize[3]) / Units.Length_mm
	local wcf = (cf - cf.Position + center) * CFrame.new(0, t.CGHeight, 0)
	local weight = newPart("#Weight", wsize, wcf, model)
	local tdensity = (t.Weight * Units.Mass_kg - mass) / (wsize.X * wsize.Y * wsize.Z)
	weight.CustomPhysicalProperties = PhysicalProperties.new(math.clamp(tdensity, 0.01, 100), 0, 0, 0, 0)
	weld(chassis, weight)

	-- gravity compensation: every massive part feels GravComp instead of workspace.Gravity
	local g = workspace.Gravity
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and not p.Massless and t.GravComp > 0 then
			local a = Instance.new("Attachment")
			a.Name = "#GRAVCOMP_ATTACH"
			a.Parent = p
			local f = Instance.new("VectorForce")
			f.Name = "#GRAVCOMP"
			f.RelativeTo = Enum.ActuatorRelativeTo.World
			f.ApplyAtCenterOfMass = true
			f.Attachment0 = a
			f.Force = Vector3.new(0, p.Mass * (g - t.GravComp), 0)
			f.Parent = p
		end
	end

	-- flip gyro (A-Chassis "New"): enabled by the owner's Drive when the car is stuck on its side
	local flipAttach = Instance.new("Attachment")
	flipAttach.Name = "FlipAttach"
	flipAttach.Parent = chassis
	local flip = Instance.new("AlignOrientation")
	flip.Name = "Flip"
	flip.Attachment0 = flipAttach
	flip.Mode = Enum.OrientationAlignmentMode.OneAttachment
	flip.AlignType = Enum.AlignType.PrimaryAxisParallel
	flip.PrimaryAxis = Vector3.yAxis
	flip.RigidityEnabled = false
	flip.Responsiveness = 18
	flip.MaxTorque = math.huge
	flip.Enabled = false
	flip.Parent = chassis

	-- Roadster Escape extras (driven by AChassis/Arcade on the owner)
	local wAtt = Instance.new("Attachment")
	wAtt.Name = "ArcadeAttach"
	wAtt.Parent = weight
	local force = Instance.new("VectorForce")
	force.Name = "ArcadeForce"
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Attachment0 = wAtt
	force.Force = Vector3.zero
	force.Parent = weight
	local air = Instance.new("AlignOrientation")
	air.Name = "AirAssist"
	air.Attachment0 = root
	air.Mode = Enum.OrientationAlignmentMode.OneAttachment
	air.RigidityEnabled = false
	air.Responsiveness = 6
	air.MaxTorque = 0
	air.Enabled = false
	air.Parent = chassis

	local group = opts and opts.collisionGroup
	local total = 0
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			if group then
				p.CollisionGroup = group
			end
			if not p.Massless then
				total += p.Mass
			end
		end
	end
	local wg = wheelGroup()
	if wg then
		for _, v in wheelParts do
			v.CollisionGroup = wg
		end
	end
	assistGroup()
	rampGroup(group)
	model:SetAttribute("AChassis", true)
	model:SetAttribute("RideHeight", R.ChassisY)
	model:SetAttribute("RigMass", total)
	return model
end

-- Rigid move of the whole rig (all parts keep their offsets), velocities cleared.
function Build.place(model: Model, cf: CFrame)
	model:PivotTo(cf)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.AssemblyLinearVelocity = Vector3.zero
			p.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

return Build
