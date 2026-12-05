--!strict
-- CarVisualController: every client builds the Roadster visuals (Shared/Visuals) for every
-- player car in workspace.Cars (attribute Owner) and welds them to the invisible chassis.
-- Look attributes (Paint, BoostColor, Interior, Wing, WingFinish) apply live (a wing item
-- simply stands out on the rear deck); Flying/Rolling drive
-- the under-body jets and the barrel roll (the local player's own car uses its local state so
-- there is no round-trip delay); wheels spin and steer. Beyond 150 studs the cabin,
-- driver and spokes are hidden. Other players get a small camera-facing nameplate (a gold VIP
-- badge beside the name while the owner's VIP attribute is set, 2026-10-24); not the car you
-- ride in as a passenger (2026-10-27: its chase view looks like the driver's, no name over it).
-- Police cars (attribute Police = true) are skipped: PoliceController renders those.
-- A-Chassis cars (attribute AChassis, the player Roadsters): the body's pitch/roll and the
-- air tilt are real physics, so the visual body just rides the chassis; each visual wheel
-- follows its physical wheel (suspension travel, steering, camber; spin: WHEEL_SPIN). The under-wheel
-- vapor jets show while FLYING (no rocket jump any more, 2026-10-20); BOOST (BoostActive)
-- lights blue-white plasma jets out of the four round rear ports. Since the 2026-10-20 feel
-- pass ExhaustFxController draws both for A-Chassis Roadsters instead (EXHAUST_FX).
--
-- On foot (2026-10-20): the Roadster's built-in driver dummy is gone; the player's own
-- character sits in the car now.
-- Model body (2026-10-20 "model" pass): each visual wheel is placed at its physical wheel
-- plus the knuckle's WheelOffset attribute (the store model's wheels sit a little inboard and
-- lower than the rig's); Visuals.animate gets brake / reverse for the lamps (your own car
-- from its drive state, others' from deceleration / rolling backwards); parts with attribute
-- Detail join the LOD set; screens marked LiveScreen belong to CockpitScreenController.
-- API: CarVisualController.visualOf(car) -> Model?
--      CarVisualController.debugNoArchClamp = true   (Studio tests: wheels follow the physics even into the arches)
--      CarVisualController.setFirstPerson(on)   hides your own driver, clears the glass

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Visuals = require(Shared:WaitForChild("Visuals"))
local Config = require(Shared:WaitForChild("Config"))
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))
local Geometry = require(Shared:WaitForChild("RoadsterGeometry"))
local WheelRay = require(Shared:WaitForChild("AChassis"):WaitForChild("WheelRay"))

-- Wheel arches (user: "fix clipping for wheel"): the visual wheels follow the physical ones, but
-- a hard landing compresses the suspension further than the tight arches allow, and a steered
-- tyre's corners sweep closer to the arch edge. A visual axle rises only as far as keeps the
-- tyre (steered, seen from the side) inside the arch circle; past that it holds for the moment
-- (dipping into the road a touch instead of poking up through the fender).
local ARCH = (function()
	local P = Geometry.P
	local R = P.RA - 0.03
	local function allowance(steer: number, halfWidth: number): number
		local best = math.huge
		for k = -18, 18 do
			local phi = math.rad(k * 5)
			local z = math.abs(P.RW * math.sin(phi)) * math.cos(steer) + halfWidth * math.sin(steer)
			if z < R then
				best = math.min(best, math.sqrt(R * R - z * z) - P.RW * math.cos(phi))
			end
		end
		return math.max(0, best)
	end
	local t = { restY = P.YA, front = {}, rear = {} }
	for i = 0, 9 do
		t.front[i] = allowance(math.rad(i * 5), P.TW / 2)
		t.rear[i] = allowance(math.rad(i * 5), (P.TWR or P.TW) / 2)
	end
	return t
end)()
local function archLimit(front: boolean, steer: number): number
	local list = if front then ARCH.front else ARCH.rear
	local f = math.clamp(math.deg(steer) / 5, 0, 9)
	local i = math.floor(f)
	local a, b = list[i], list[math.min(9, i + 1)]
	return ARCH.restY + a + (b - a) * (f - i)
end

-- How much of a physics wheel's shake a visual wheel ignores, and how fast it catches up past that.
local WHEEL_HOLD = 0.05
local WHEEL_HOLD_RATE = 40
-- The deck wing (2026-11-06, user: "when equipped when moving it opens. When stopped it closes"; then "when car slows down the wing should go down too"):
-- how far out it stands follows the car's speed: in under WING_LOW studs/s, all the way out from WING_FULL (and while flying), in between in proportion,
-- so it comes down as the car slows. Visuals eases it there (WING.deployTime / stowTime for the whole way), so a bump in the speed doesn't shake it.
-- (Until the fourteenth version out or in: out past 6 studs/s, in after 0.6 s under 1.5.)
local WING_LOW, WING_FULL = 6, 60

-- Wheel spin (2026-11-03, user: "make sure they spin properly, also in air not sure if old wheels
-- spun in air but these dont"). A visual wheel turns at a RATE, added up frame by frame, instead of
-- copying the physics wheel's angle:
-- * Touching something: the physics wheel's own rate (wheelspin, ABS, reversing all show as they do).
-- * In the air: physics stops a free wheel at once (with no road to turn it, the brake motor's drag and
--   regen win; the old wheels read the same physics and stopped too). A real wheel coasts, so this one
--   holds the rate the car's speed over the ground asks for: comes up in about a third of a second,
--   runs down over about three when the car slows. Gas held in the air turns the physics wheel faster:
--   that shows. Your own brake pedal stops it (other cars send no pedal).
-- * MaxStep: the six bars look the same every 60 degrees, so a wheel turning 30+ degrees a frame seems to
--   stop or run backwards (at 60 fps from about 37 MPH, and it stands still near 74). It never turns more
--   than this in one frame: always forwards, as fast as a screen can show.
local WHEEL_SPIN = {
	Reach = 0.15, -- studs past the tyre: closer than this to something = touching
	GroundEase = 40, -- per s, towards the physics rate (a landing wheel's physics rate starts at 0)
	AirUp = 3, -- per s, towards a higher rate in the air
	AirDown = 0.35, -- per s, towards a lower one
	AirBrake = 8, -- per s, your own brake in the air
	KeepDir = 1, -- rad/s: a wheel turning faster keeps its way round in the air; a slower one takes the car's
	MaxStep = math.rad(24), -- rad a frame
}

local player = Players.LocalPlayer

local CarVisualController = {}

local LOD_DISTANCE = 150
local EXHAUST_FX = true -- ExhaustFxController draws the Roadsters' BOOST / FLY effects
local ANIMATE_DISTANCE = 700
local NAME_DISTANCE = 600
-- Deck wing: with a wing item equipped it simply stands out (static; 2026-10-24, user: "dont make
-- it pop out in game"; the old near / far deploy is gone). Only the garage turntable loops it.
local LOOK_KEYS = { "Paint", "BoostColor", "Interior", "Wing", "WingFinish" }
local DETAIL = {
	Dashboard = true, DashLip = true, DashAmbient = true, ScreenStalk = true, CenterScreen = true,
	ScreenAccent = true, CenterStack = true, CenterConsole = true, ConsoleTop = true,
	SteeringColumn = true, YokeBar = true, YokeHub = true, YokeGrip = true, SeatCushion = true,
	SeatBack = true, SeatHeadrest = true, SeatBolster = true, CushionBolster = true, SeatShell = true,
	SeatAccent = true, DoorAmbient = true, StarSpoke = true, HubCap = true,
	-- (2026-11-03, the mesh wheel: the lip goes too; the dark cone behind it fills the ring, one draw a
	-- wheel less. The bars' places stay dark for the same reason, so a far wheel still shows its star)
	RimEdge = true,
	DashFace = true, DashArch = true, Binnacle = true, ScreenBezel = true, ConsoleRim = true, DoorSill = true,
	InstrumentCluster = true, ClusterHood = true,
}
-- (model body, 2026-10-20: Visuals also marks cabin / wheel-detail parts with attribute Detail)

type Rec = {
	car: Model,
	chassis: BasePart,
	own: boolean,
	visual: Model?,
	weld: Weld?,
	ride: number,
	detail: { BasePart },
	driver: { BasePart },
	far: boolean,
	steer: number,
	rolling: boolean,
	rollStart: number,
	flight: boolean?,
	auroraGrad: UIGradient?, -- the floating name's flowing colours while the car wears Aurora paint
	plate: Part?,
	plateScale: number,
	conns: { RBXScriptConnection },
	ac: boolean,
	plasma: { any }?,
	plasmaOn: boolean,
	wheels: { { k: Weld, t: Weld?, wheel: BasePart, arm: BasePart, flip: boolean, front: boolean, offset: Vector3, r: number, rate: number, angle: number, ground: boolean, lastK: CFrame?, lastT: CFrame? } },
	lastFwd: number?,
	brakeUntil: number?,
	ownerId: number,
}

local recs: { [Model]: Rec } = {}
local meshCheckAt = 0
local DriveController: any = nil
local firstPerson = false
local plateFolder: Folder? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

local function equippedOf(car: Model)
	local e = {}
	for _, k in LOOK_KEYS do
		e[k] = car:GetAttribute(k)
	end
	return e
end

local function setDetail(rec: Rec, hidden: boolean)
	local v = if hidden then 1 else 0
	for _, p in rec.detail do
		p.LocalTransparencyModifier = v
		for _, gui in p:GetChildren() do
			-- the static screens; a live cockpit display (CockpitScreenController, attribute
			-- LiveScreen on the part) keeps its own state
			if gui:IsA("SurfaceGui") and gui.Name ~= "LiveDisplay" then
				gui.Enabled = not hidden and p:GetAttribute("LiveScreen") ~= true
			end
		end
	end
	local hideDriver = hidden or (rec.own and firstPerson)
	for _, p in rec.driver do
		p.LocalTransparencyModifier = if hideDriver then 1 else 0
	end
end

-- The name's size: as big as fits the 500 px canvas (with the VIP badge beside it when shown).
local PLATE_VIP = { gold = Color3.fromRGB(236, 190, 70), ink = Color3.fromRGB(40, 42, 47) } -- Visuals' plate badge

-- [Aurora] (2026-10-24, user: "players that buy it the name over their heads is a special color too
-- that moves" / "should say [Aurora] ... when they equip the aurora color"; not the licence plate):
-- while a car's Paint is Aurora its floating name reads "[Aurora] Name" in flowing aurora colours,
-- seen by everyone (white text under a UIGradient whose colours slide; CarVisualController:Start).
local AURORA_TAG = "[Aurora] "
local AURORA_PAL = {
	Color3.fromRGB(40, 235, 190), Color3.fromRGB(90, 255, 140), Color3.fromRGB(95, 227, 255),
	Color3.fromRGB(160, 90, 255), Color3.fromRGB(255, 110, 210),
}
local function auroraSeq(phase: number): ColorSequence
	local kps, n = {}, #AURORA_PAL
	for i = 0, 6 do
		local u = ((i / 6 * 0.6 + phase) % 1) * n
		local k = math.floor(u)
		table.insert(kps, ColorSequenceKeypoint.new(i / 6, AURORA_PAL[k % n + 1]:Lerp(AURORA_PAL[(k + 1) % n + 1], u - k)))
	end
	return ColorSequence.new(kps)
end
local function layoutPlate(label: TextLabel, badge: Frame, vip: boolean)
	badge.Visible = vip
	local room = 492 - (if vip then badge.Size.X.Offset + 12 else 0)
	local size, w = 62, 0
	for _ = 1, 6 do
		local ok, v = pcall(function()
			return TextService:GetTextSize(label.Text, size, label.Font, Vector2.new(4000, 100)).X
		end)
		w = if ok then v else room
		if w <= room or size <= 24 then
			break
		end
		size = math.max(24, math.floor(size * room / w))
	end
	label.TextSize = size
	label.Size = UDim2.fromOffset(math.min(w, room) + 6, 80)
end

local function makePlate(rec: Rec, owner: Player)
	local part = Instance.new("Part")
	part.Name = "Nameplate"
	part.Size = Vector3.new(10, 1.6, 0.05)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(500, 80)
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	gui.Parent = part
	-- [VIP] Name, centred as one group (user 2026-10-24: "vip plate and vip nametag too": the
	-- licence plate's gold VIP badge, visible to everyone, from the owner's VIP attribute)
	local row = Instance.new("Frame")
	row.Name = "Row"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 1)
	row.Parent = gui
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.VerticalAlignment = Enum.VerticalAlignment.Center
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Padding = UDim.new(0, 12)
	lay.Parent = row
	local badge = Instance.new("Frame")
	badge.Name = "VipBadge"
	badge.LayoutOrder = 1
	badge.Size = UDim2.fromOffset(96, 60)
	badge.BackgroundColor3 = PLATE_VIP.gold
	badge.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = badge
	local stroke = Instance.new("UIStroke")
	stroke.Color = PLATE_VIP.ink
	stroke.Thickness = 3
	stroke.Parent = badge
	local vipText = Instance.new("TextLabel")
	vipText.BackgroundTransparency = 1
	vipText.AnchorPoint = Vector2.new(0.5, 0.5)
	vipText.Position = UDim2.fromScale(0.5, 0.5)
	vipText.Size = UDim2.fromScale(0.82, 0.8)
	vipText.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	vipText.TextScaled = true
	vipText.TextColor3 = PLATE_VIP.ink
	vipText.Text = "VIP"
	vipText.Parent = badge
	badge.Parent = row
	local label = Instance.new("TextLabel")
	label.Name = "PlayerName"
	label.LayoutOrder = 2
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(230, 233, 237)
	label.TextStrokeColor3 = Color3.fromRGB(14, 15, 18)
	label.TextStrokeTransparency = 0.35
	label.Text = owner.DisplayName
	label.Parent = row
	local grad = Instance.new("UIGradient")
	grad.Enabled = false
	grad.Parent = label
	rec.auroraGrad = grad
	local function refreshName()
		local aurora = rec.car:GetAttribute("Paint") == "Aurora"
		label.Text = (if aurora then AURORA_TAG else "") .. owner.DisplayName
		label.TextColor3 = if aurora then Color3.new(1, 1, 1) else Color3.fromRGB(230, 233, 237)
		grad.Enabled = aurora
		layoutPlate(label, badge, owner:GetAttribute("VIP") == true)
	end
	refreshName()
	table.insert(rec.conns, owner:GetAttributeChangedSignal("VIP"):Connect(refreshName))
	table.insert(rec.conns, rec.car:GetAttributeChangedSignal("Paint"):Connect(refreshName))
	part.Parent = plateFolder
	rec.plate = part
end

local function cleanup(car: Model)
	local rec = recs[car]
	if not rec then
		return
	end
	recs[car] = nil
	for _, c in rec.conns do
		c:Disconnect()
	end
	if rec.plate then
		rec.plate:Destroy()
	end
	if rec.visual then
		rec.visual:Destroy()
	end
end

-- BOOST plasma: a blue-white jet out of each of the four round rear ports (Visuals'
-- RearPort1..4, whose X axis is the tail face's outward normal).
local PLASMA = Color3.fromRGB(150, 215, 255)
local PLASMA_CORE = Color3.fromRGB(235, 248, 255)
local function buildPlasma(visual: Model): { any }
	local list = {}
	for i = 1, 4 do
		local port = visual:FindFirstChild("RearPort" .. i, true)
		if not (port and port:IsA("BasePart")) then
			continue
		end
		local a0 = Instance.new("Attachment")
		a0.Name = "PlasmaA"
		a0.Position = Vector3.new(0.06, 0, 0)
		a0.Parent = port
		local a1 = Instance.new("Attachment")
		a1.Name = "PlasmaB"
		a1.Position = Vector3.new(2.8, 0, 0)
		a1.Parent = port
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.FaceCamera = true
		beam.Width0 = 0.48
		beam.Width1 = 0.08
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(PLASMA_CORE, PLASMA)
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.6, 0.45), NumberSequenceKeypoint.new(1, 1) })
		beam.Segments = 6
		beam.Enabled = false
		beam.Parent = port
		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.EmissionDirection = Enum.NormalId.Right
		sparks.Speed = NumberRange.new(14, 22)
		sparks.Lifetime = NumberRange.new(0.12, 0.25)
		sparks.Rate = 60
		sparks.SpreadAngle = Vector2.new(6, 6)
		sparks.Size = NumberSequence.new(0.35, 0.05)
		sparks.Color = ColorSequence.new(PLASMA_CORE, PLASMA)
		sparks.LightEmission = 1
		sparks.LightInfluence = 0
		sparks.Enabled = false
		sparks.Parent = a0
		local entry = { beam = beam, sparks = sparks, port = port, color = port.Color, material = port.Material, light = nil :: PointLight? }
		if i == 2 then
			local light = Instance.new("PointLight")
			light.Color = PLASMA
			light.Range = 12
			light.Brightness = 2.2
			light.Enabled = false
			light.Parent = a1
			entry.light = light
		end
		table.insert(list, entry)
	end
	return list
end

local function setPlasma(rec: Rec, on: boolean)
	if rec.plasmaOn == on or not rec.plasma then
		return
	end
	rec.plasmaOn = on
	for _, e in rec.plasma do
		e.beam.Enabled = on
		e.sparks.Enabled = on
		if e.light then
			e.light.Enabled = on
		end
		e.port.Color = if on then PLASMA else e.color
		e.port.Material = if on then Enum.Material.Neon else e.material
	end
end

local function build(car: Model)
	if recs[car] or car:GetAttribute("Police") == true then
		return
	end
	local ownerId = car:GetAttribute("Owner")
	if type(ownerId) ~= "number" then
		return
	end
	local chassis = (car.PrimaryPart or car:WaitForChild("Chassis", 10)) :: BasePart?
	if not chassis or not car.Parent then
		return
	end
	local rec: Rec = {
		car = car,
		chassis = chassis,
		own = ownerId == player.UserId,
		visual = nil,
		weld = nil,
		ride = car:GetAttribute("RideHeight") or DriveConfig.RideHeight,
		detail = {},
		driver = {},
		far = false,
		steer = 0,
		rolling = false,
		rollStart = -math.huge,
		flight = nil,
		plate = nil,
		plateScale = 1,
		conns = {},
		ac = car:GetAttribute("AChassis") == true,
		plasma = nil,
		plasmaOn = false,
		wheels = {},
		ownerId = ownerId,
	}
	recs[car] = rec
	local ok, visual = pcall(Visuals.createRoadster, nil, equippedOf(car), Config)
	if not ok or not visual then
		warn("[CarVisualController] createRoadster failed:", visual)
		return
	end
	if recs[car] ~= rec or not car.Parent then
		visual:Destroy()
		return
	end
	visual.Name = "Visual"
	-- licence plate: the owner's username (user: "Player's name")
	local owner = Players:GetPlayerByUserId(ownerId)
	if owner and Visuals.setPlate then
		pcall(Visuals.setPlate, visual, owner.Name)
	end
	for _, d in visual:GetDescendants() do
		if d:IsA("BasePart") then
			if string.sub(d.Name, 1, 6) == "Driver" then
				d:Destroy() -- the player's own character sits in the seat
			elseif DETAIL[d.Name] or d:GetAttribute("Detail") == true then
				table.insert(rec.detail, d)
			end
		end
	end
	local root = visual.PrimaryPart :: BasePart
	root.Anchored = false
	root.Massless = true
	local weld = Instance.new("Weld")
	weld.Name = "VisualWeld"
	weld.Part0 = chassis
	weld.Part1 = root
	weld.C0 = CFrame.new(0, -rec.ride, 0)
	weld.Parent = root
	rec.visual = visual
	rec.weld = weld
	if rec.ac then
		-- pair each visual knuckle (and its tyre weld) with the physical wheel at its corner
		local phys = car:FindFirstChild("Wheels")
		local tyreWelds = {}
		for _, d in visual:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Tyre" then
				local w = d:FindFirstChildOfClass("Weld")
				if w and w.Part0 then
					tyreWelds[w.Part0] = w
				end
			end
		end
		for _, d in visual:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "WheelKnuckle" then
				local kw = d:FindFirstChildOfClass("Weld")
				if kw then
					local p = kw.C0.Position
					local name = (if p.Z < 0 then "F" else "R") .. (if p.X < 0 then "L" else "R")
					local pw = phys and phys:WaitForChild(name, 5)
					local arm = pw and pw:WaitForChild("Arm", 5)
					if pw and arm then
						-- model body: its wheels sit a little inboard / lower than the rig's
						local off = d:GetAttribute("WheelOffset")
						table.insert(rec.wheels, { k = kw, t = tyreWelds[d], wheel = pw, arm = arm, flip = p.X > 0, front = p.Z < 0, offset = if typeof(off) == "Vector3" then off else Vector3.zero,
							r = pw.Size.Y / 2, rate = 0, angle = 0, ground = true })
					end
				end
			end
		end
	end
	visual.Parent = car
	-- (2026-10-20 feel pass: the BOOST afterburner and FLY thrust of A-Chassis Roadsters are
	-- ExhaustFxController's now, so no plasma jets and no vapour columns are built for them)
	if rec.ac and not EXHAUST_FX then
		rec.plasma = buildPlasma(visual)
	end
	setDetail(rec, false)
	if rec.own and firstPerson then
		Visuals.setInteriorView(visual, true)
	end

	table.insert(rec.conns, car.AttributeChanged:Connect(function(name)
		if table.find(LOOK_KEYS, name) and rec.visual then
			Visuals.applyCustomization(rec.visual, equippedOf(car), Config)
		end
	end))
	if not rec.own then
		local owner = Players:GetPlayerByUserId(ownerId)
		if owner then
			makePlate(rec, owner)
		end
	end
end

function CarVisualController.visualOf(car: Model?): Model?
	local rec = car and recs[car]
	return if rec then rec.visual else nil
end

function CarVisualController.setFirstPerson(...: any)
	local on = select(select("#", ...), ...)
	firstPerson = on == true
	for _, rec in recs do
		if rec.own and rec.visual then
			setDetail(rec, rec.far)
			Visuals.setInteriorView(rec.visual, firstPerson)
		end
	end
end

-- One wheel's turn this frame (WHEEL_SPIN above): rates in the knuckle's frame, forward = negative.
-- flat = the car's speed over the ground (a flip in the air doesn't change it, its nose's direction would).
local function spinWheel(w: any, dt: number, up: Vector3, fwd: number, flat: number, ownBrake: boolean): number
	local S = WHEEL_SPIN
	local phys = (w.wheel.AssemblyAngularVelocity - w.arm.AssemblyAngularVelocity):Dot(w.arm.CFrame.XVector)
	if w.flip then
		phys = -phys
	end
	-- Tires' ray for this wheel (no new rays); past Tires' range none is cast: the last answer stands
	local found, res = WheelRay.reuse(w.wheel, up, w.r + S.Reach)
	if found then
		w.ground = res ~= nil
	end
	local rate = w.rate
	if w.ground then
		rate += (phys - rate) * math.min(1, dt * S.GroundEase)
	elseif ownBrake then
		rate -= rate * math.min(1, dt * S.AirBrake)
	else
		-- (a parked wheel's rate is a tiny number of either sign: going by it, FLY from a standstill spun wheels backward)
		local want = (if math.abs(rate) > S.KeepDir then math.sign(rate) else -math.sign(fwd)) * flat / w.r
		if math.abs(phys) > math.abs(want) then
			want = phys
		end
		rate += (want - rate) * math.min(1, dt * (if math.abs(want) > math.abs(rate) then S.AirUp else S.AirDown))
	end
	w.rate = rate
	w.angle = (w.angle + math.clamp(rate * dt, -S.MaxStep, S.MaxStep)) % (2 * math.pi)
	return w.angle
end

local function remoteRoll(rec: Rec): number
	local rolling = rec.car:GetAttribute("Rolling") == true
	local now = os.clock()
	if rolling and not rec.rolling then
		rec.rollStart = now
	end
	rec.rolling = rolling
	local k = (now - rec.rollStart) / DriveConfig.Roll.Time
	if k < 0 or k >= 1 then
		return 0
	end
	return -(k * k * (3 - 2 * k)) * 2 * math.pi
end

local function update(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local camPos = cam.CFrame.Position
	-- the nameplates' turn: their Front face (the SurfaceGui) square to the screen
	local faceCam = cam.CFrame.Rotation * CFrame.Angles(0, math.pi, 0)
	local clock = os.clock()
	-- a car built while the editable memory budget was full wears the WedgePart body: swap in
	-- the real body (opening doors) once Visuals can make it, own car first, one per check; a car
	-- whose cabin fell back to parts (CabinMode "Parts" while the cabin meshes were unavailable) is
	-- rebuilt the same way once Visuals.ensureCabin() says the mesh cabin is ready (never while the
	-- mesh cabin is off: ensureCabin is false then)
	if clock >= meshCheckAt then
		meshCheckAt = clock + 4
		local cabinReady = Visuals.ensureCabin ~= nil and Visuals.ensureCabin()
		-- (the same for wheels of parts: WheelMode "Parts" while the wheel meshes were unavailable)
		local wheelsReady = Visuals.ensureWheels ~= nil and Visuals.ensureWheels()
		local upgrade: Model? = nil
		for car, rec in recs do
			local v = rec.visual
			local due = v ~= nil and (v:GetAttribute("BodyMode") == "Parts" or (cabinReady and v:GetAttribute("CabinMode") == "Parts")
				or (wheelsReady and v:GetAttribute("WheelMode") == "Parts"))
			if due and (upgrade == nil or rec.own) then
				upgrade = car
			end
		end
		local v = upgrade and recs[upgrade].visual
		if v and ((cabinReady and v:GetAttribute("CabinMode") == "Parts")
			or (wheelsReady and v:GetAttribute("WheelMode") == "Parts")
			or (v:GetAttribute("BodyMode") == "Parts" and Visuals.ensureMesh and Visuals.ensureMesh())) then
			cleanup(upgrade :: Model)
			task.spawn(build, upgrade)
		end
	end
	local ownState = DriveController and DriveController.state() or nil
	local ownSim = DriveController and DriveController.sim() or nil
	-- the owner of the car I ride in as a passenger (CharacterService Seat / SeatCar): no plate on it
	local rideOwner = if player:GetAttribute("Seat") == "PassengerSeat" then player:GetAttribute("SeatCar") else nil
	for car, rec in recs do
		local ch = rec.chassis
		if not car.Parent or not ch.Parent then
			cleanup(car)
			continue
		end
		local visual, weld = rec.visual, rec.weld
		if not visual or not weld then
			continue
		end
		local dist = (ch.Position - camPos).Magnitude
		local far = if rec.far then dist > LOD_DISTANCE - 10 else dist > LOD_DISTANCE + 10
		if far ~= rec.far then
			rec.far = far
			setDetail(rec, far)
		end

		local roll, boosting, rolling, plasma = 0, false, false, false
		if rec.own and ownState then
			boosting = ownState.flying == true
			plasma = ownState.boostActive == true
		else
			if not rec.ac then
				roll = remoteRoll(rec)
				rolling = rec.rolling
			end
			boosting = car:GetAttribute("Flying") == true
			plasma = car:GetAttribute("BoostActive") == true
		end
		-- joint writes cost work through the whole ~300-part car: only when the value changed
		-- (2026-10-24 perf pass; the A-Chassis body never rolls, so this is written once)
		local bodyC0 = CFrame.Angles(0, 0, roll) * CFrame.new(0, -rec.ride, 0)
		if weld.C0 ~= bodyC0 then
			weld.C0 = bodyC0
		end
		if rec.flight ~= boosting then
			rec.flight = boosting
			if not (rec.ac and EXHAUST_FX) then
				Visuals.setFlight(visual, boosting, rolling)
			end
		end
		setPlasma(rec, plasma and dist < ANIMATE_DISTANCE)

		if dist < ANIMATE_DISTANCE then
			local cf = ch.CFrame
			local vel = ch.AssemblyLinearVelocity
			local fwd = vel:Dot(cf.LookVector)
			local steer, height = 0, 0
			if rec.own and ownSim then
				steer = ownSim.steer
				height = ownSim.height
			else
				local yaw = ch.AssemblyAngularVelocity:Dot(cf.UpVector)
				local target = if math.abs(fwd) > 2 then math.clamp(-yaw / math.max(0.4, math.abs(fwd) / 30) * 0.6, -1, 1) else 0
				rec.steer += (target - rec.steer) * math.clamp(dt * 10, 0, 1)
				steer = rec.steer
				if boosting then
					rayParams.FilterDescendantsInstances = { car.Parent :: Instance, cam }
					local res = workspace:Raycast(cf.Position, Vector3.new(0, -400, 0), rayParams)
					height = if res then math.max(0, res.Distance - rec.ride) else 400
				end
			end
			-- brake / reverse lamps: your own car from its drive state, others from how they move
			local braking, reversing = false, fwd < -1.5
			local d = rec.own and ownSim and ownSim.drive
			if d then
				braking = (tonumber(d.brake) or 0) > 0.05
				reversing = (tonumber(d.gear) or 0) < 0
			else
				local last = rec.lastFwd or fwd
				if dt > 0 and fwd > 3 and (last - fwd) / dt > 28 then
					rec.brakeUntil = clock + 0.25 -- decelerating harder than coasting
				end
				braking = (rec.brakeUntil or 0) > clock
			end
			rec.lastFwd = fwd
			local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
			rec.wingOut = if boosting then 1 else math.clamp((flatSpeed - WING_LOW) / (WING_FULL - WING_LOW), 0, 1)
			-- doors: the server's DoorState ("Open" = driver's door) and the car's DoorStyle; the deck
			-- wing stands out by the car's speed and is in when stopped (WING_LOW / WING_FULL; it stood out all the
			-- time from 2026-10-24, user then: "for the wing dont make it pop out in game")
			-- skipWheels: the A-Chassis branch below poses the same wheel welds from the physics
			-- wheels, so Visuals' own wheel writes would only be overwritten this frame
			Visuals.animate(visual, dt, { speed = fwd, steer = steer, thrust = 1, time = clock, height = height, brake = braking, reverse = reversing,
				doors = car:GetAttribute("DoorState"), doorStyle = car:GetAttribute("DoorStyle"), wingDeploy = rec.wingOut or 0,
				skipWheels = rec.ac and #rec.wheels > 0 })
			if rec.ac then
				local rootCF = ch.CFrame * weld.C0
				local flat = Vector3.new(vel.X, 0, vel.Z).Magnitude
				-- the pedal, not `braking`: d.brake also holds the speed limiter's brake (a fast fall in reverse gear reads 0.5)
				local ownBrake = (d and (tonumber(d.IBrake) or 0) > 0.05 and not reversing) == true
				for _, w in rec.wheels do
					local acf = w.arm.CFrame
					local knuckle = if w.flip then acf * CFrame.Angles(0, math.pi, 0) else acf
					local pos = rootCF:PointToObjectSpace(w.wheel.Position + rootCF:VectorToWorldSpace(w.offset))
					-- held still through the tyres' own buzz (2026-11-03, user: "make the car not shaky at all when
					-- moving"): the physics wheel shakes a few hundredths of a stud on a smooth road, which read as
					-- about 2 px on a 1080p screen. Up to WHEEL_HOLD studs of it never shows; real suspension travel goes through
					local held = w.heldPos
					if held then
						local d = pos - held
						if d.Magnitude > WHEEL_HOLD then
							held += d * ((d.Magnitude - WHEEL_HOLD) / d.Magnitude) * math.min(1, dt * WHEEL_HOLD_RATE)
							w.heldPos = held
						end
						pos = held
					else
						w.heldPos = pos
					end
					local rot = rootCF:ToObjectSpace(knuckle).Rotation
					local maxY = archLimit(w.front, math.acos(math.clamp(math.abs(rot.XVector.X), 0, 1)))
					if pos.Y > maxY and not CarVisualController.debugNoArchClamp then
						pos = Vector3.new(pos.X, maxY, pos.Z)
					end
					-- written only when it moved (a parked car's physics creeps by far less than this)
					local kc = CFrame.new(pos) * rot
					if not (w.lastK and kc:FuzzyEq(w.lastK, 1e-4)) then
						w.lastK = kc
						w.k.C0 = kc
					end
					if w.t then
						local tc = CFrame.Angles(spinWheel(w, dt, cf.UpVector, fwd, flat, ownBrake), 0, 0)
						if not (w.lastT and tc:FuzzyEq(w.lastT, 1e-4)) then
							w.lastT = tc
							w.t.C0 = tc
						end
					end
				end
			end
		end

		local plate = rec.plate
		if plate then
			if dist < NAME_DISTANCE and rec.ownerId ~= rideOwner then
				-- smooth (2026-10-29, user: "for the billboard gui over head make sure its not stuttering"):
				-- the size follows the distance every frame (it jumped in 5 % steps), the name sits straight
				-- up from the car in world space (along the car's own up, its pitch / roll and a remote car's
				-- replicated wobble swung it on a 4-10 stud lever) and it turns with the camera like a
				-- billboard (lookAt flipped when the camera looked down on it)
				local scale = math.clamp(dist / 45, 1, 8)
				if math.abs(scale - rec.plateScale) > rec.plateScale * 0.002 then
					rec.plateScale = scale
					plate.Size = Vector3.new(10 * scale, 1.6 * scale, 0.05)
				end
				plate.CFrame = CFrame.new(ch.Position + Vector3.yAxis * (3.6 + 0.8 * rec.plateScale)) * faceCam
			else
				plate.CFrame = CFrame.new(0, -1e5, 0)
			end
		end
	end
end

function CarVisualController:Init() end

function CarVisualController:Start()
	-- the [Aurora] names' flowing colours, ~20 Hz, only for names that show the tag
	local auroraAcc = 0
	RunService.Heartbeat:Connect(function(dt)
		auroraAcc += dt
		if auroraAcc < 0.05 then
			return
		end
		auroraAcc = 0
		local seq: ColorSequence? = nil
		for _, r in recs do
			local g = r.auroraGrad
			if g and g.Enabled then
				seq = seq or auroraSeq(os.clock() * 0.18)
				g.Color = seq :: ColorSequence
			end
		end
	end)
	local ok, dc = pcall(require, script.Parent:WaitForChild("DriveController"))
	DriveController = if ok then dc else nil
	if DriveController and DriveController.Changed then
		DriveController.Changed:Connect(function(what, value)
			if what == "camera" then
				CarVisualController.setFirstPerson(value == "First")
			end
		end)
		firstPerson = DriveController.state().camera == "First"
	end
	local folder = Instance.new("Folder")
	folder.Name = "Nameplates"
	folder.Parent = workspace.CurrentCamera
	plateFolder = folder

	local cars = workspace:WaitForChild("Cars")
	for _, m in cars:GetChildren() do
		if m:IsA("Model") then
			task.spawn(build, m)
		end
	end
	cars.ChildAdded:Connect(function(m)
		if m:IsA("Model") then
			task.spawn(build, m)
		end
	end)
	cars.ChildRemoved:Connect(function(m)
		if m:IsA("Model") then
			cleanup(m)
		end
	end)
	RunService:BindToRenderStep("RoadsterCarVisuals", Enum.RenderPriority.Camera.Value + 5, update)
end

return CarVisualController
