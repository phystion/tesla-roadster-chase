--!strict
--[[
	TrainController (2026-11-21, agent B; user: "also add a train on the traintracks -> train cant be device intensiuve or be
	hit off tracks either"; their picks: an electric-freight feel, the Creator Store set "freight is best", medium pace, a
	car that hits it takes the game's crash and is shoved aside ("Crash and shoved aside"), working gates with flashing
	lamps and a bell, horn + rumble + bell, no extras). Numbers: Shared/TrainConfig. Timetable and contact maths:
	Shared/Train. Contract: backups\2026-11-21-train\SPEC.md, section 4.

	The train is drawn by every client from one timetable (Train.at of the server clock): nothing replicated, no physics,
	never read back, so nothing can knock it off its rails. This client:
	  * The timetable: Train.new(TrafficController.plan()) in a spawned thread once the traffic plan is here (or
	    PLAN_WAIT s after Start without it); again whenever the plan object changes. Nothing is drawn before.
	  * Drawing: one clone of RoadsterAssets.FreightTrain in workspace[Render.Folder]. Each vehicle (V1..V6) keeps its
	    parts and their reference CFrames; a part's world CFrame is its reference CFrame + (Track.X, Track.RailY, z), never
	    rotated. Only while the nearest point of the train is within Render.Radius of the camera focus (else the folder
	    leaves the world, and every vehicle is placed again on the frame it comes back); a vehicle is moved only while it
	    could show (ViewCull, where it is or where its parts were left), never while it already stands where the
	    timetable has it. All writes of a frame (train, gate arms, sound emitters) go in ONE BulkMoveTo.
	  * Gates: six arms of its own (Folder "LocalTrainGates"), hinged at the posts, Train.gate per crossing within
	    Gates.Range; written only when the arm moved. The map's Lamp parts (Map.Escapes.RailCrossings, streamed) are found
	    by position when a crossing starts warning and whenever one streams in, flash in turn while it warns and get back
	    exactly the Color / Material they had. My car through a lowered arm at SmashSpeed+ hides that arm (and plays
	    PropConfig.Sounds.Small there) until the gate has opened again.
	  * Contact: my car (DriveController.block / crash "block", as a cop's block), my character on foot and my car
	    standing empty (their flat velocity) are put out of the train's box and carried along by Train.contact /
	    Train.respond. Y never touched.
	  * Sound: a rumble at the point of the train nearest the camera, a horn from the leading end Horn.lead s before
	    each crossing, a bell at the nearest warning crossing. None, and no contact, in the menus, a ground race or a film
	    (PedController's rule, PedConfig.Draw.Away); the train itself is still drawn there.
	  * Cost when the train is far and no crossing is near: Train.at, one distance and three crossing distances.
	Off switch: TrainConfig.Enabled = false -> Init / Start do nothing at all.
	Test hooks (edit mode, fake clock): TrainController._step(now, focus, view), .state(), .debugDisplace(),
	._setTimetable(tt), ._build(template) (makes the clone, arms and sounds without waiting), .debugParent (where the two
	folders go instead of the workspace), .debugLampRoot (where the lamps are looked for instead of the map).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrainConfig = require(Shared:WaitForChild("TrainConfig")) :: any
local Train = require(Shared:WaitForChild("Train")) :: any
local ViewCull = require(Shared:WaitForChild("ViewCull")) :: any
local PropConfig = require(Shared:WaitForChild("PropConfig")) :: any
local PedConfig = require(Shared:WaitForChild("PedConfig")) :: any
local Traffic = require(Shared:WaitForChild("Traffic")) :: any

local TC = TrainConfig
local TRACK = TC.Track
local X, RAIL_Y = TRACK.X, TRACK.RailY
local LEN, HALF_W, HEIGHT = TC.Length, TC.HalfWidth, TC.Height
local NORTH_STOP, SOUTH_STOP = TRACK.NorthStop, TRACK.SouthStop -- (the north end's and the south end's furthest)
local CRUISE = TC.Cruise
local G = TC.Gates
local R = TC.Render
local CT = TC.Contact
local SND = TC.Sound
local RU, HO, BE = SND.Rumble, SND.Horn, SND.Bell
local SMALL = PropConfig.Sounds.Small

local MID_Y = RAIL_Y + HEIGHT / 2 -- a vehicle's sphere centre height
local RADIUS = R.Radius
local RANGE2 = G.Range * G.Range
local FAR = math.max(R.Radius, RU.max, HO.max) -- beyond this (and no crossing in range) a frame does nothing
local ARM_LEN_OVER, ARM_X, ARM_Y_SIZE = G.ArmOver, G.ArmSize[1], G.ArmSize[2]
local UP_ANGLE = math.rad(G.UpAngle)
local FLASH = G.Flash
local LAMP_LIT = Color3.fromRGB(G.LampLit[1], G.LampLit[2], G.LampLit[3])
local LAMP_DARK = Color3.fromRGB(G.LampDark[1], G.LampDark[2], G.LampDark[3])
local ARM_COLOR = Color3.fromRGB(G.ArmColor[1], G.ArmColor[2], G.ArmColor[3])
local LIGHT_FRONT = Color3.fromRGB(TC.Lights.Front[1], TC.Lights.Front[2], TC.Lights.Front[3])
local LIGHT_REAR = Color3.fromRGB(TC.Lights.Rear[1], TC.Lights.Rear[2], TC.Lights.Rear[3])
local CAR_HW, CAR_HL = CT.CarHalfWidth, CT.CarHalfLength
local CAR_REACH = CAR_HW + CAR_HL -- (an oriented box's projected half extent never exceeds this)
local FOOT = CT.OnFoot
local AWAY = PedConfig.Draw.Away -- (the menus where nobody is drawn: PedController's rule)

-- numbers of this file (not gameplay tuning; candidates for TrainConfig, see the agent-b report)
local PLAN_WAIT = 15 -- s after Start: build the timetable without the traffic plan (SPEC)
local PLAN_POLL = 0.25 -- s between looks for the plan while waiting for it
local PLAN_EVERY = 0.5 -- s between looks for a new plan object
local MODEL_WAIT = 30 -- s to wait for RoadsterAssets.FreightTrain (SPEC)
local REFRESH_EVERY = 0.25 -- s between reads of my car, my character and the menu / race / film state
local ATTR_TOL = 0.05 -- studs the stored model's Length / HalfWidth / Height may differ from TrainConfig
local GATES_FOLDER = "LocalTrainGates"
local LAMP_MATCH = 1 -- studs: a Lamp this close to its post's Z and to LampY belongs to that post
local LAMP_REACH = 3 -- studs: ... and this close to the post's X (the map has them 1.4 either side)
local SMASH_ARM = 0.5 -- an arm counts as lowered for a smash from this far down (SPEC)
local SMASH_Y = 5 -- studs: my car's centre within this of ArmY can hit an arm
local SOUND_PART = 0.2 -- studs: the invisible parts the Sounds sit on
local SOUND_MOVE = 0.5 -- studs: an emitter part is moved again only once its spot moved this far
local SOUND_STEP = 0.02 -- a Volume / PlaybackSpeed write only when the value moved this much (SPEC)
local RUMBLE_Y = 2 -- studs above the rail top: where the rumble sits (wheels)
local HORN_Y = 12 -- studs above the rail top: where the horn sits (cab roof)
local DISPLACE = 6 -- studs: debugDisplace's largest offset per axis

local player = Players.LocalPlayer
local CAR_NAME = if player then "Roadster_" .. player.UserId else ""

local TrainController = {}
TrainController.debugParent = nil :: Instance? -- (tests: where the two folders go instead of the workspace)
TrainController.debugLampRoot = nil :: Instance? -- (tests: where the Lamp parts are looked for instead of the map)

type Vehicle = { parts: { BasePart }, refs: { CFrame }, zc: number, radius: number, placed: number? }
type Lamp = { part: BasePart?, color: Color3?, material: Enum.Material?, lit: boolean? }
type Arm = { part: BasePart, s: number, hinge: Vector3, len: number, smashed: boolean }
type Site = {
	z: number,
	w: number,
	reach: boolean, -- the train runs over it (the Desert road's: never)
	inRange: boolean,
	arm: number, -- last written
	warning: boolean,
	phase: number,
	dirty: boolean, -- a lamp streamed in while warning: paint again
	arms: { Arm },
	lamps: { { Lamp } }, -- [1] = side s = -1, [2] = side s = 1; each { pair 1 (west lamp), pair 2 (east lamp) }
}

local tt: any = nil -- the timetable
local ttPlan: any = nil -- the traffic plan it was built from
local pinned = false -- _setTimetable: never replaced by a plan
local building = false
local started = false -- the first build has been asked for (PLAN_WAIT over or the plan came)
local built = false
local home: Instance = workspace -- where the two folders live
local folder: Folder? = nil
local gatesFolder: Folder? = nil
local vehicles: { Vehicle } = {}
local headlights: { { part: BasePart, south: boolean } } = {}
local sites: { Site } = {}
local crossings: { { z: number, w: number } } = {}
local hornK: { [number]: number } = {} -- crossing index -> the trip whose horn was sounded
local rumble: Sound? = nil
local horn: Sound? = nil
local bell: Sound? = nil
local smashSound: Sound? = nil
local rumblePart: BasePart? = nil
local hornPart: BasePart? = nil
local bellPart: BasePart? = nil
local smashPart: BasePart? = nil

-- this frame's writes (reused, never new tables per frame)
local partsBuf: { BasePart } = {}
local cfBuf: { CFrame } = {}
local nBuf = 0

-- state
local drawn = false
local live = false -- the last frame ran the full path (something may need turning off when it goes far)
local lightDir = 0 -- the direction the headlights were last painted for (0 = never)
local lastZ, lastV, lastDir, lastK = 0, 0, 1, 0
local moved = 0
local writes = 0 -- property writes + Play / Stop (tests)
local bulks = 0 -- BulkMoveTo calls (tests)
local rumbleOn, bellOn, hornOn = false, false, false
local rumbleAt: Vector3? = nil
local rumbleVol, rumblePitch = -1, -1
local hornAt: Vector3? = nil
local bellSite: Site? = nil
local lampFolder: Instance? = nil
local lampConn: RBXScriptConnection? = nil

-- my car / character / the menus (refreshed every REFRESH_EVERY s by the render binding; nil in edit mode)
local away = false
local driving = false
local carModel: Model? = nil
local carPart: BasePart? = nil
local parkedPart: BasePart? = nil -- my car's body while I am not driving it (it may stand empty on the track)
local footRoot: BasePart? = nil
local footHum: Humanoid? = nil
local refreshAt = 0
local inContact = false
local lastCrash = -math.huge

-- my car this frame (read once, only when something needs it)
local carRead = false
local carX, carY, carZ, carEx, carEz = 0, 0, 0, 0, 0
local carVel = Vector3.zero

local TCm: any = nil -- TrafficController
local driveController: any = nil
local liveView: any = { cf = CFrame.identity, pos = Vector3.zero, tanH = 1, tanV = 1, secH = 1, secV = 1 }

local function W(k: number)
	writes += k
end

local function lazy(name: string): any
	local parent = (script :: any).Parent
	local m = parent and parent:FindFirstChild(name)
	if not m then
		return nil
	end
	local ok, mod = pcall(require, m)
	return if ok and type(mod) == "table" then mod else nil
end

-- DriveController, as TrafficController's drive(): looked up once, tolerant of it missing (edit mode)
local function drive(): any
	if not driveController then
		driveController = lazy("DriveController")
	end
	return driveController
end

---------------------------------------------------------------------------------------------------------------------
-- Building (once)
---------------------------------------------------------------------------------------------------------------------

local function invisiblePart(name: string, size: Vector3, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 1
	p.Parent = parent
	return p
end

local function makeSound(row: any, looped: boolean, parent: Instance): Sound
	local s = Instance.new("Sound")
	s.SoundId = row.id
	s.Volume = row.volume
	s.Looped = looped
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = row.min
	s.RollOffMaxDistance = row.max
	local r = row.region
	if r then
		-- (SPEC "Sound table, final": loops keep to their region, the horn plays only its own)
		s.PlaybackRegionsEnabled = true
		if looped then
			s.LoopRegion = NumberRange.new(r[1], r[2])
		else
			s.PlaybackRegion = NumberRange.new(r[1], r[2])
		end
	end
	s.Parent = parent
	return s
end

-- the SFX group the settings' volume drives, once it exists (SettingsController makes it)
local function group(s: Sound)
	if s.SoundGroup then
		return
	end
	local g = SoundService:FindFirstChild(SND.Group)
	if g and g:IsA("SoundGroup") then
		s.SoundGroup = g
	end
end

local function startSound(s: Sound, row: any)
	group(s)
	s.TimePosition = if row.region then row.region[1] else 0
	s:Play()
	W(2)
end

local function stopSound(s: Sound?)
	if s then
		s:Stop()
		W(1)
	end
end

-- an arm's CFrame at arm (0 up .. 1 down): hinged at its post at ArmY, lying along Z toward the road's centre line
-- (toward -s) when down; open, turned up about the X axis by UpAngle, its tip rising over the post's own side (never
-- through the road)
local function armCFrame(a: Arm, arm: number): CFrame
	local theta = UP_ANGLE * (1 - math.clamp(arm, 0, 1))
	local s = a.s
	local u = Vector3.new(0, math.sin(theta), -s * math.cos(theta))
	return CFrame.new(a.hinge + u * (a.len / 2)) * CFrame.Angles(s * theta, 0, 0)
end

local function warnModel(template: Instance)
	for _, key in { "Length", "HalfWidth", "Height" } do
		local a = template:GetAttribute(key)
		if typeof(a) ~= "number" or math.abs(a - TC[key]) > ATTR_TOL then
			warn(("[TrainController] FreightTrain %s = %s, TrainConfig says %s"):format(key, tostring(a), tostring(TC[key])))
		end
	end
end

local function build(template: Model)
	if built then
		return
	end
	warnModel(template)
	home = TrainController.debugParent or workspace
	-- the train
	local f = Instance.new("Folder")
	f.Name = R.Folder
	local clone = template:Clone()
	clone.Parent = f
	for _, v in clone:GetChildren() do
		if not v:IsA("Model") then
			continue
		end
		local parts, refs = {}, {}
		local lo, hi = math.huge, -math.huge
		for _, p in v:GetChildren() do
			if p:IsA("BasePart") then
				table.insert(parts, p)
				table.insert(refs, p.CFrame)
				local r = p.Size.Magnitude / 2
				lo = math.min(lo, p.Position.Z - r)
				hi = math.max(hi, p.Position.Z + r)
			end
		end
		if #parts == 0 then
			continue
		end
		local zMin, zMax = v:GetAttribute("ZMin"), v:GetAttribute("ZMax")
		if typeof(zMin) ~= "number" or typeof(zMax) ~= "number" then
			zMin, zMax = lo, hi -- (no attributes: its parts' reach)
		end
		local half = ((zMax :: number) - (zMin :: number)) / 2
		table.insert(vehicles, { parts = parts, refs = refs, zc = ((zMax :: number) + (zMin :: number)) / 2, radius = half + ViewCull.MARGIN, placed = nil })
	end
	for _, d in clone:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Headlight" then
			table.insert(headlights, { part = d, south = d:GetAttribute("End") == "S" })
		end
	end
	folder = f -- (out of the world until the train is near)
	-- the gates and the sound emitters
	local gf = Instance.new("Folder")
	gf.Name = GATES_FOLDER
	for _, c in G.Sites do
		local site: Site = {
			z = c.z,
			w = c.w,
			-- (the train's ends never pass beyond NorthStop .. SouthStop: a crossing outside that never warns)
			reach = c.z - c.w / 2 - G.Edge < SOUTH_STOP and c.z + c.w / 2 + G.Edge > NORTH_STOP,
			inRange = false,
			arm = 0,
			warning = false,
			phase = -1,
			dirty = false,
			arms = {},
			lamps = { { {}, {} }, { {}, {} } },
		}
		for _, s in { -1, 1 } do
			local len = c.w / 2 + ARM_LEN_OVER
			local p = Instance.new("Part")
			p.Name = "GateArm"
			p.Size = Vector3.new(ARM_X, ARM_Y_SIZE, len)
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.Material = Enum.Material.SmoothPlastic
			p.Color = ARM_COLOR
			p:SetAttribute("Site", c.z)
			p:SetAttribute("Side", s)
			local a: Arm = { part = p, s = s, hinge = Vector3.new(X + s * G.PostOut, G.ArmY, c.z + s * (c.w / 2 + G.PostBack)), len = len, smashed = false }
			p.CFrame = armCFrame(a, 0) -- (up)
			p.Parent = gf
			table.insert(site.arms, a)
		end
		table.insert(sites, site)
	end
	for _, c in TC.Crossings do
		table.insert(crossings, { z = c.z, w = c.w })
	end
	local small = Vector3.new(SOUND_PART, SOUND_PART, SOUND_PART)
	rumblePart = invisiblePart("TrainRumble", small, gf)
	hornPart = invisiblePart("TrainHorn", small, gf)
	bellPart = invisiblePart("TrainBell", small, gf)
	smashPart = invisiblePart("GateSmash", small, gf)
	rumble = makeSound(RU, true, rumblePart :: BasePart)
	rumble.Volume = 0
	horn = makeSound(HO, false, hornPart :: BasePart)
	bell = makeSound(BE, true, bellPart :: BasePart)
	local sm = Instance.new("Sound")
	sm.SoundId = SMALL.id
	sm.Volume = SMALL.volume
	sm.RollOffMode = Enum.RollOffMode.InverseTapered
	sm.RollOffMaxDistance = PropConfig.Sounds.MaxDistance
	sm.Parent = smashPart
	smashSound = sm
	gf.Parent = home
	gatesFolder = gf
	built = true
end

---------------------------------------------------------------------------------------------------------------------
-- Lamps (the map's, streamed: found by position, never assumed to exist)
---------------------------------------------------------------------------------------------------------------------

-- which site / side / pair a Lamp part belongs to, by where it is
local function matchLamp(p: BasePart): (Site?, number, number)
	local q = p.Position
	if math.abs(q.Y - G.LampY) > LAMP_MATCH then
		return nil, 0, 0
	end
	local s = if q.X >= X then 1 else -1
	local postX = X + s * G.PostOut
	if math.abs(q.X - postX) > LAMP_REACH then
		return nil, 0, 0
	end
	for _, site in sites do
		if math.abs(q.Z - (site.z + s * (site.w / 2 + G.PostBack))) <= LAMP_MATCH then
			return site, if s == 1 then 2 else 1, if q.X < postX then 1 else 2
		end
	end
	return nil, 0, 0
end

-- a lamp at its slot: its own look is the original, kept once per slot (every lamp at a slot is the map builder's same)
local function adopt(slot: Lamp, p: BasePart)
	if slot.color == nil then
		slot.color = p.Color
		slot.material = p.Material
	end
	slot.part = p
	slot.lit = nil
end

local function onLampAdded(d: Instance)
	if not d:IsA("BasePart") or d.Name ~= "Lamp" then
		return
	end
	local site, si, pair = matchLamp(d)
	if not site then
		return
	end
	local slot = site.lamps[si][pair]
	adopt(slot, d)
	if site.warning then
		site.dirty = true -- (painted on the next frame)
	elseif slot.color and (d.Color ~= slot.color or d.Material ~= slot.material) then
		-- (an instance that left the world lit and came back as it was: put back)
		d.Color = slot.color :: Color3
		d.Material = slot.material :: Enum.Material
		W(2)
	end
end

local function lampRoot(): Instance?
	local root = TrainController.debugLampRoot
	if not root then
		if lampFolder and lampFolder.Parent then
			return lampFolder
		end
		local m = workspace:FindFirstChild("Map")
		local e = m and m:FindFirstChild("Escapes")
		root = e and e:FindFirstChild("RailCrossings")
	end
	if root and root ~= lampFolder then
		lampFolder = root
		if lampConn then
			lampConn:Disconnect()
		end
		lampConn = root.DescendantAdded:Connect(onLampAdded)
	end
	return root
end

-- the crossing starts warning: (re)find its lamps
local function scanLamps(site: Site)
	local root = lampRoot()
	if not root then
		return
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Lamp" then
			local s2, si, pair = matchLamp(d)
			if s2 == site then
				adopt(site.lamps[si][pair], d)
			end
		end
	end
end

local function paintLamps(site: Site, ph: number)
	for si = 1, 2 do
		for pair = 1, 2 do
			local slot = site.lamps[si][pair]
			local p = slot.part
			if p and not p.Parent then
				slot.part = nil -- (streamed out: never written while gone, found again when it comes back)
				p = nil
			end
			if p then
				local lit = (pair == 1) == (ph == 0)
				if slot.lit ~= lit then
					p.Color = if lit then LAMP_LIT else LAMP_DARK
					p.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
					slot.lit = lit
					W(2)
				end
			end
		end
	end
end

local function restoreLamps(site: Site)
	for si = 1, 2 do
		for pair = 1, 2 do
			local slot = site.lamps[si][pair]
			local p = slot.part
			if p and not p.Parent then
				slot.part = nil
				p = nil
			end
			if p and slot.lit ~= nil and slot.color then
				p.Color = slot.color :: Color3
				p.Material = slot.material :: Enum.Material
				W(2)
			end
			slot.lit = nil
		end
	end
end

local function leaveRange(site: Site)
	if site.warning then
		restoreLamps(site)
		site.warning = false
	end
	site.inRange = false
end

---------------------------------------------------------------------------------------------------------------------
-- My car / character
---------------------------------------------------------------------------------------------------------------------

-- the menus / a ground race / a film, my car, my character: a few reads, REFRESH_EVERY s apart (render binding)
local function refresh()
	if not player then
		return
	end
	local mode = player:GetAttribute("ClientMode")
	away = (type(mode) == "string" and AWAY[mode] == true) or Traffic.raceOff(player) or player:GetAttribute("AdminCine") ~= nil
	driving = mode == "Driving"
	local cars = workspace:FindFirstChild("Cars")
	local car = cars and cars:FindFirstChild(CAR_NAME)
	carModel = if car and car:IsA("Model") and car.PrimaryPart then car else nil
	carPart = if carModel and driving then carModel.PrimaryPart else nil
	parkedPart = if carModel and not driving then carModel.PrimaryPart else nil
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	footRoot = if root and root:IsA("BasePart") then root else nil
	footHum = if char then char:FindFirstChildOfClass("Humanoid") else nil
end

-- my car's centre, its box projected on world X / Z, its velocity (once a frame, when asked)
local function readCar(): boolean
	local ch = carPart
	if not ch or not ch.Parent then
		return false
	end
	if not carRead then
		carRead = true
		local cf = ch.CFrame
		local right, look = cf.RightVector, cf.LookVector
		carX, carY, carZ = cf.X, cf.Y, cf.Z
		carEx = math.abs(right.X) * CAR_HW + math.abs(look.X) * CAR_HL
		carEz = math.abs(right.Z) * CAR_HW + math.abs(look.Z) * CAR_HL
		carVel = ch.AssemblyLinearVelocity
	end
	return true
end

local function carContact(now: number, z: number, v: number, dir: number)
	local ch = carPart
	if not ch or not ch.Parent then
		inContact = false
		return
	end
	local pos = ch.Position
	if math.abs(pos.X - X) > HALF_W + CAR_REACH or pos.Z < z - LEN - CAR_REACH or pos.Z > z + CAR_REACH then
		inContact = false
		return
	end
	readCar()
	local hit, side, depth, front = Train.contact(carX, carZ, carEx, carEz, carY, z, v, dir)
	if not hit then
		inContact = false
		return
	end
	local vx, vz = carVel.X, carVel.Z
	local outSpeed, carry = Train.respond(vx, vz, side, depth, front, v, "car")
	-- the flat change the two blocks are about to make (Arcade.blockAt: only the excess)
	local dx = if vx * side < outSpeed then side * (outSpeed - vx * side) else 0
	local dz = if carry > 0 and vz * dir < carry then dir * (carry - vz * dir) else 0
	local speed = math.abs(v)
	local closing = math.max(0, -side * vx, if front then speed - dir * vz else 0)
	local dc = drive()
	if not inContact and now - lastCrash >= CT.CrashCooldown and closing >= CT.CrashMin then
		-- first contact: the game's crash, a cop's block (Arcade.crash "block": the impulse IS the change, never a
		-- wreck or a spin); this frame's blocks are that change
		lastCrash = now
		inContact = true
		if dc and dc.crash then
			pcall(dc.crash, Vector3.new(dx, 0, dz), closing, if front then speed else 0, "block")
		end
		return
	end
	inContact = true
	if dc and dc.block then
		pcall(dc.block, Vector3.new(-side, 0, 0), -outSpeed)
		if carry > 0 then
			pcall(dc.block, Vector3.new(0, 0, -dir), -carry)
		end
	end
end

-- My car standing empty on or beside the track (I am on foot): its body's flat velocity is set as my character's is
-- (DriveController's blocks only reach a car I am driving). The same numbers as a driven car; Y kept. A body held
-- anchored is left alone, and a write to a body this client does not own is simply not kept.
local function parkedContact(z: number, v: number, dir: number)
	local ch = parkedPart
	if not ch or not ch.Parent or ch.Anchored then
		return
	end
	local pos = ch.Position
	if math.abs(pos.X - X) > HALF_W + CAR_REACH or pos.Z < z - LEN - CAR_REACH or pos.Z > z + CAR_REACH then
		return
	end
	local cf = ch.CFrame
	local right, look = cf.RightVector, cf.LookVector
	local ex = math.abs(right.X) * CAR_HW + math.abs(look.X) * CAR_HL
	local ez = math.abs(right.Z) * CAR_HW + math.abs(look.Z) * CAR_HL
	local hit, side, depth, front = Train.contact(pos.X, pos.Z, ex, ez, pos.Y, z, v, dir)
	if not hit then
		return
	end
	local vel = ch.AssemblyLinearVelocity
	local outSpeed, carry = Train.respond(vel.X, vel.Z, side, depth, front, v, "car")
	local nx = if vel.X * side < outSpeed then side * outSpeed else vel.X
	local nz = if carry > 0 and vel.Z * dir < carry then dir * carry else vel.Z
	if nx ~= vel.X or nz ~= vel.Z then
		ch.AssemblyLinearVelocity = Vector3.new(nx, vel.Y, nz)
		W(1)
	end
end

local function footContact(z: number, v: number, dir: number)
	local root, hum = footRoot, footHum
	if not root or not root.Parent then
		return
	end
	if hum and (hum.SeatPart ~= nil or hum.Sit) then
		return
	end
	local pos = root.Position
	local pad = FOOT.Pad
	if math.abs(pos.X - X) > HALF_W + pad or pos.Z < z - LEN - pad or pos.Z > z + pad then
		return
	end
	local hit, side, depth, front = Train.contact(pos.X, pos.Z, pad, pad, pos.Y, z, v, dir)
	if not hit then
		return
	end
	local vel = root.AssemblyLinearVelocity
	local outSpeed, carry = Train.respond(vel.X, vel.Z, side, depth, front, v, "foot")
	local nx = if vel.X * side < outSpeed then side * outSpeed else vel.X
	local nz = if carry > 0 and vel.Z * dir < carry then dir * carry else vel.Z
	if nx ~= vel.X or nz ~= vel.Z then
		root.AssemblyLinearVelocity = Vector3.new(nx, vel.Y, nz) -- (its Y speed kept)
		W(1)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------------------------------------------------

local function queue(p: BasePart, cf: CFrame)
	nBuf += 1
	partsBuf[nBuf] = p
	cfBuf[nBuf] = cf
end

-- the nearest point of the train (south end at z) to p
local function nearest(p: Vector3, z: number): number
	local dx = p.X - X
	local dy = p.Y - math.clamp(p.Y, RAIL_Y, RAIL_Y + HEIGHT)
	local dz = p.Z - math.clamp(p.Z, z - LEN, z)
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- the train went far: whatever is still on goes off, once
local function shutDown()
	if drawn and folder then
		folder.Parent = nil
		drawn = false
		W(1)
	end
	if rumbleOn then
		stopSound(rumble)
		rumbleOn = false
	end
	if bellOn then
		stopSound(bell)
		bellOn = false
		bellSite = nil
	end
	for _, site in sites do
		if site.inRange then
			leaveRange(site)
		end
	end
end

local function smash(a: Arm)
	a.smashed = true
	a.part.Transparency = 1
	W(1)
	local sp, sm = smashPart, smashSound
	if sp and sm then
		sp.CFrame = a.part.CFrame
		group(sm)
		sm.PlaybackSpeed = SMALL.pitch[1] + (SMALL.pitch[2] - SMALL.pitch[1]) * math.random()
		sm:Play()
		W(3)
	end
end

local function step(now: number, focus: Vector3, view: any?)
	if not tt or not built then
		return
	end
	local z, v, dir, k = Train.at(tt, now)
	lastZ, lastV, lastDir, lastK = z, v, dir, k
	moved = 0
	carRead = false
	local d = nearest(focus, z)
	local anySite = false
	for _, site in sites do
		local dx, dz = focus.X - X, focus.Z - site.z
		if dx * dx + dz * dz <= RANGE2 then
			anySite = true
		end
	end
	if d > FAR and not anySite then
		if live then
			shutDown()
			live = false
		end
		return
	end
	live = true
	table.clear(partsBuf)
	table.clear(cfBuf)
	nBuf = 0
	local cam = if view then view.pos else focus

	-- the train
	if d <= RADIUS then
		if not drawn and folder then
			folder.Parent = home
			drawn = true
			W(1)
			for _, veh in vehicles do
				veh.placed = nil -- (every vehicle placed on the frame it comes back)
			end
		end
		local off = Vector3.new(X, RAIL_Y, z)
		for _, veh in vehicles do
			local placed = veh.placed
			if placed ~= z then
				local show = placed == nil
				if not show then
					show = ViewCull.visible(view, Vector3.new(X, MID_Y, z + veh.zc), veh.radius)
						or ViewCull.visible(view, Vector3.new(X, MID_Y, (placed :: number) + veh.zc), veh.radius)
				end
				if show then
					local refs = veh.refs
					for i, p in veh.parts do
						queue(p, refs[i] + off)
					end
					moved += #veh.parts
					veh.placed = z
				end
			end
		end
		if dir ~= lightDir then
			lightDir = dir
			for _, h in headlights do
				h.part.Color = if h.south == (dir == 1) then LIGHT_FRONT else LIGHT_REAR
				h.part.Material = Enum.Material.Neon
				W(2)
			end
		end
	elseif drawn and folder then
		folder.Parent = nil
		drawn = false
		W(1)
	end

	-- the gates
	local bestBell, nearBell: Site? = math.huge, nil
	for _, site in sites do
		local dx, dz = focus.X - X, focus.Z - site.z
		if dx * dx + dz * dz > RANGE2 then
			if site.inRange then
				leaveRange(site)
			end
			continue
		end
		site.inRange = true
		local warning, arm = false, 0
		if site.reach then
			warning, arm = Train.gate(tt, now, site.z, site.w)
		end
		if arm ~= site.arm then
			site.arm = arm
			for _, a in site.arms do
				queue(a.part, armCFrame(a, arm))
				if a.smashed and arm <= 0 then
					a.smashed = false -- (the gate has opened again)
					a.part.Transparency = 0
					W(1)
				end
			end
		end
		if warning ~= site.warning then
			site.warning = warning
			site.phase = -1
			if warning then
				scanLamps(site)
			else
				restoreLamps(site)
			end
		end
		if warning then
			local ph = math.floor(now / FLASH) % 2
			if ph ~= site.phase or site.dirty then
				if ph ~= site.phase and not lampFolder then
					scanLamps(site) -- (the map's folder wasn't there yet)
				end
				site.phase = ph
				site.dirty = false
				paintLamps(site, ph)
			end
			local bx, bz = cam.X - X, cam.Z - site.z
			local bd = math.sqrt(bx * bx + bz * bz)
			if bd <= BE.max and bd < bestBell then
				bestBell, nearBell = bd, site
			end
		end
		-- my car through a lowered arm
		if G.SmashGone and arm > SMASH_ARM and not away and readCar() then
			if carVel.X * carVel.X + carVel.Z * carVel.Z >= G.SmashSpeed * G.SmashSpeed and math.abs(carY - G.ArmY) <= SMASH_Y then
				for _, a in site.arms do
					if not a.smashed then
						local zA, zB = a.hinge.Z, a.hinge.Z - a.s * a.len
						if math.abs(carX - a.hinge.X) <= carEx + ARM_X / 2 and carZ + carEz >= math.min(zA, zB) and carZ - carEz <= math.max(zA, zB) then
							smash(a)
						end
					end
				end
			end
		end
	end

	-- sound (none in the menus, a ground race or a film)
	if away then
		if rumbleOn then
			stopSound(rumble)
			rumbleOn = false
		end
		if bellOn then
			stopSound(bell)
			bellOn = false
			bellSite = nil
		end
		if hornOn then
			stopSound(horn)
			hornOn = false
		end
	else
		-- rumble: at the point of the train nearest the camera
		local rs = rumble :: Sound
		if nearest(cam, z) <= RU.max then
			local at = Vector3.new(X, RAIL_Y + RUMBLE_Y, math.clamp(cam.Z, z - LEN, z))
			if not rumbleAt or (at - (rumbleAt :: Vector3)).Magnitude > SOUND_MOVE then
				rumbleAt = at
				queue(rumblePart :: BasePart, CFrame.new(at))
			end
			local f = math.min(1, math.abs(v) / CRUISE)
			local vol = RU.volume * (RU.idle + (1 - RU.idle) * f)
			if math.abs(vol - rumbleVol) > SOUND_STEP then
				rumbleVol = vol
				rs.Volume = vol
				W(1)
			end
			local pitch = RU.pitch[1] + (RU.pitch[2] - RU.pitch[1]) * f
			if math.abs(pitch - rumblePitch) > SOUND_STEP then
				rumblePitch = pitch
				rs.PlaybackSpeed = pitch
				W(1)
			end
			if not rumbleOn then
				rumbleOn = true
				startSound(rs, RU)
			end
		elseif rumbleOn then
			stopSound(rs)
			rumbleOn = false
		end
		-- horn: Horn.lead s before the leading end reaches each crossing, once per pass, from the leading end
		local zLead = if dir == 1 then z else z - LEN
		for i, c in crossings do
			if hornK[i] ~= k then
				local tIn = Train.window(tt, k, c.z, c.w)
				if now >= tIn - HO.lead and now < tIn then
					hornK[i] = k
					local at = Vector3.new(X, RAIL_Y + HORN_Y, zLead)
					-- (not started again while it still sounds: the two crossings are 4 s apart at Cruise, the blasts last 5.4 s)
					if (at - cam).Magnitude <= HO.max and not (hornOn and (horn :: Sound).IsPlaying) then
						hornAt = at
						queue(hornPart :: BasePart, CFrame.new(at))
						hornOn = true
						startSound(horn :: Sound, HO)
					end
				end
			end
		end
		if hornOn then
			if (horn :: Sound).IsPlaying then
				local at = Vector3.new(X, RAIL_Y + HORN_Y, zLead)
				if not hornAt or (at - (hornAt :: Vector3)).Magnitude > SOUND_MOVE then
					hornAt = at
					queue(hornPart :: BasePart, CFrame.new(at))
				end
			else
				hornOn = false
			end
		end
		-- bell: at the nearest warning crossing within its reach
		if nearBell then
			if nearBell ~= bellSite then
				bellSite = nearBell
				queue(bellPart :: BasePart, CFrame.new(X, G.LampY, (nearBell :: Site).z))
			end
			if not bellOn then
				bellOn = true
				startSound(bell :: Sound, BE)
			end
		elseif bellOn then
			stopSound(bell)
			bellOn = false
			bellSite = nil
		end
	end

	-- contact (my car while I drive it, my character on foot)
	if not away and driving then
		carContact(now, z, v, dir)
	else
		inContact = false
	end
	if not away then
		footContact(z, v, dir)
		if parkedPart then
			parkedContact(z, v, dir)
		end
	end

	if nBuf > 0 then
		workspace:BulkMoveTo(partsBuf, cfBuf, Enum.BulkMoveMode.FireCFrameChanged)
		bulks += 1
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Timetable
---------------------------------------------------------------------------------------------------------------------

local function rebuild(p: any)
	building = true
	task.spawn(function()
		local ok, res = pcall(Train.new, p)
		building = false
		if pinned then
			return
		end
		if ok then
			tt, ttPlan = res, p
		else
			ttPlan = p -- (not tried again for this plan)
			warn("[TrainController] Train.new:", res)
		end
	end)
end

local function planNow(): any
	if not TCm then
		TCm = lazy("TrafficController")
	end
	return if TCm and TCm.plan then TCm.plan() else nil
end

local function checkPlan()
	if pinned or building or not started then
		return
	end
	local p = planNow()
	if p ~= nil and p ~= ttPlan then
		rebuild(p)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Render binding
---------------------------------------------------------------------------------------------------------------------

-- ViewCull.frame's numbers into one reused table (no new table per frame)
local function fillView(): any?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end
	local size = cam.ViewportSize
	local aspect = if size.Y > 0 then size.X / size.Y else 16 / 9
	local tanV = math.tan(math.rad(cam.FieldOfView) / 2)
	local tanH = tanV * aspect
	local cf = cam.CFrame
	local view = liveView
	view.cf = cf
	view.pos = cf.Position
	view.tanH = tanH
	view.tanV = tanV
	view.secH = math.sqrt(1 + tanH * tanH)
	view.secV = math.sqrt(1 + tanV * tanV)
	return view
end

local planAt = 0
local function frame()
	if not built or not tt then
		if built then
			local clock = os.clock()
			if clock >= planAt then
				planAt = clock + PLAN_EVERY
				checkPlan()
			end
		end
		return
	end
	local clock = os.clock()
	if clock >= planAt then
		planAt = clock + PLAN_EVERY
		checkPlan()
	end
	if clock >= refreshAt then
		refreshAt = clock + REFRESH_EVERY
		refresh()
	end
	-- the focus: my car, else the camera's focus (TrafficController's)
	local focus: Vector3
	local car = carModel
	local pp = car and car.Parent and car.PrimaryPart
	if pp then
		focus = pp.Position
	else
		local cam = workspace.CurrentCamera
		focus = if cam then cam.Focus.Position else Vector3.zero
	end
	step(workspace:GetServerTimeNow(), focus, fillView())
end

---------------------------------------------------------------------------------------------------------------------
-- API
---------------------------------------------------------------------------------------------------------------------

TrainController._step = step

function TrainController.state(): any
	local arms, warning = {}, {}
	for i, site in sites do
		arms[i] = site.arm
		warning[i] = site.warning
	end
	return {
		drawn = drawn,
		z = lastZ,
		v = lastV,
		dir = lastDir,
		k = lastK,
		moved = moved,
		arms = arms,
		warning = warning,
		writes = writes, -- (property writes + Play / Stop so far)
		bulks = bulks, -- (BulkMoveTo calls so far)
		built = built,
		timetable = tt ~= nil,
	}
end

-- every part of the clone moved by a random offset (tests): the next frame near puts them all back
function TrainController.debugDisplace()
	for _, veh in vehicles do
		for _, p in veh.parts do
			p.CFrame = p.CFrame + Vector3.new((math.random() * 2 - 1) * DISPLACE, (math.random() * 2 - 1) * DISPLACE, (math.random() * 2 - 1) * DISPLACE)
		end
		veh.placed = nil -- (the timetable's pose is written again whether it moves or stands)
	end
end

function TrainController._setTimetable(t: any)
	pinned = true
	tt = t
end

function TrainController._build(template: Model)
	build(template)
end

function TrainController:Init()
	if TrainConfig.Enabled == false then
		return
	end
end

function TrainController:Start()
	if TrainConfig.Enabled == false then
		return
	end
	TCm = lazy("TrafficController")
	-- the model (once), then the timetable once the traffic plan is here or PLAN_WAIT s have passed
	task.spawn(function()
		local t0 = os.clock()
		local assets = ReplicatedStorage:WaitForChild("RoadsterAssets", MODEL_WAIT)
		local left = MODEL_WAIT - (os.clock() - t0)
		local model = assets and left > 0 and assets:WaitForChild("FreightTrain", left)
		if not model or not model:IsA("Model") then
			warn("[TrainController] RoadsterAssets.FreightTrain never came: no train")
			return
		end
		build(model)
	end)
	task.spawn(function()
		local t0 = os.clock()
		while planNow() == nil and os.clock() - t0 < PLAN_WAIT do
			task.wait(PLAN_POLL)
		end
		started = true
		if not pinned and not building then
			rebuild(planNow())
		end
	end)
	-- after the cameras (as TrafficController: ViewCull needs this frame's camera)
	RunService:BindToRenderStep("RoadsterTrain", Enum.RenderPriority.Last.Value - 2, function()
		local ok, err = pcall(frame)
		if not ok then
			warn("[TrainController]", err)
		end
	end)
end

return TrainController
