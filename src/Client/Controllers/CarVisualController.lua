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
-- follows its physical wheel (suspension travel, steering, camber, spin). The under-wheel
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
-- Races (races local copy, 2026-11-06, user: "for races make other player cars lower opacity -> obviously not
-- colldible and no names over cars in this racing mode"): while YOU race (RaceState Grid / Racing / Finished,
-- or your car has RaceGhost) every other player's car is drawn see-through (GHOST_T) with no nameplate, and a
-- racer's car (RaceGhost: the server's RaceRig puts it in the RaceCars group, which collides with no car) is
-- drawn the same way for everyone else. Collision is the server's RaceRig; this file only draws.
-- Testers (2026-11-09; user: "a gradient moving green [TESTER] Role above a players name"): over the name of a car whose
-- owner the server marks Tester (attribute; Shared/Roles), a "[TESTER]" line in flowing greens. The canvas grows
-- upward by TESTER_H (the name's row stays where it was), the part with it (same studs per pixel); others as before.
-- API: CarVisualController.visualOf(car) -> Model?
--      CarVisualController.studioOwnPlate(on)   (Studio only: your own car's floating name too, to look at it)
--      CarVisualController.ghostState() -> { me = bool, cars = { [ownerId] = bool } }   (checks)
--      CarVisualController.debugGhost(visual, on)   (edit-mode check on a built Visuals car)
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
local CrewConfig = require(Shared:WaitForChild("CrewConfig")) -- (the crew tag on the name: tagPlain / color3)
local Roles = require(Shared:WaitForChild("Roles")) -- (the [TESTER] line over the name)
local WheelRay = require(Shared:WaitForChild("AChassis"):WaitForChild("WheelRay")) -- (the Roadster V2's wheel spin: WHEEL_SPIN)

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

-- How much of a physics wheel's shake a visual wheel ignores, and how fast it catches up past that (2026-11-03 no-shake
-- pass, lost with the 11-04 restore of this file to the published copy; back 2026-11-06, user: "make it so on slow speed the
-- car is smoother riding its shaking on slower speed")
local WHEEL_HOLD = 0.05
local WHEEL_HOLD_RATE = 40
-- The Roadster V2 (2026-11-06, from the car model local copy; Roadsters drawn by VisualsV2 only, rec.v2):
-- its deck wing (user there: "when equipped when moving it opens. When stopped it closes"; then "when car slows down the wing should go down too"):
-- how far out it stands follows the car's speed: in under WING_LOW studs/s, all the way out from WING_FULL (and while flying), in between in proportion,
-- so it comes down as the car slows. VisualsV2 eases it there (WING.deployTime / stowTime for the whole way), so a bump in the speed doesn't shake it.
local WING_LOW, WING_FULL = 6, 60
-- Its wheel spin (2026-11-03 there, user: "make sure they spin properly, also in air not sure if old wheels spun in air but these dont"). A visual
-- wheel turns at a RATE, added up frame by frame, instead of copying the physics wheel's angle:
-- * Touching something: the physics wheel's own rate (wheelspin, ABS, reversing all show as they do).
-- * In the air: physics stops a free wheel at once (with no road to turn it, the brake motor's drag and
--   regen win). A real wheel coasts, so this one holds the rate the car's speed over the ground asks for: comes up in about a third of a
--   second, runs down over about three when the car slows. Gas held in the air turns the physics wheel faster: that shows. Your own brake
--   pedal stops it (other cars send no pedal).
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
-- race ghosts: LocalTransparencyModifier on the visual's parts / decals (glass at 0.2 ends near 0.68);
-- its SurfaceGuis (lamp faces, plate, underglow strips) stop drawing (MaxDistance tiny, put back after)
local GHOST_T = 0.6
local GHOST_GUI_DISTANCE = 0.01
local RACE_GHOST_STATES = { Grid = true, Racing = true, Finished = true }
-- Deck wing: with a wing item equipped it simply stands out (static; 2026-10-24, user: "dont make
-- it pop out in game"; the old near / far deploy is gone). Only the garage turntable loops it.
-- (The Roadster V2's follows the speed: WING_LOW / WING_FULL.) Body: the car itself (2026-11-06: "Roadster" or "V2"); a change
-- builds a new visual (Visuals.createRoadster picks the module by it).
local LOOK_KEYS = { "Paint", "BoostColor", "Interior", "Wing", "WingFinish", "Body" }
local DETAIL = {
	Dashboard = true, DashLip = true, DashAmbient = true, ScreenStalk = true, CenterScreen = true,
	ScreenAccent = true, CenterStack = true, CenterConsole = true, ConsoleTop = true,
	SteeringColumn = true, YokeBar = true, YokeHub = true, YokeGrip = true, SeatCushion = true,
	SeatBack = true, SeatHeadrest = true, SeatBolster = true, CushionBolster = true, SeatShell = true,
	SeatAccent = true, DoorAmbient = true, StarSpoke = true, HubCap = true,
	-- (2026-11-03, the mesh wheel; both cars since 2026-11-07: the lip goes too; the dark cone behind it fills the ring, one draw a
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
	plateRows: number?, -- the plate's height in name rows (a [TESTER] line over the name makes it taller)
	conns: { RBXScriptConnection },
	ac: boolean,
	plasma: { any }?,
	plasmaOn: boolean,
	wheels: { { k: Weld, t: Weld?, wheel: BasePart, arm: BasePart, flip: boolean, front: boolean, offset: Vector3, r: number, rate: number, angle: number, ground: boolean, archMax: number?, spin: number, lastK: CFrame?, lastT: CFrame? } },
	v2: boolean?, -- a Roadster V2 visual (VisualsV2 marks its cars Body "V2"): its wing by the speed
	meshWheels: boolean?, -- the six-bar mesh wheels (WheelMode "Mesh", both cars since 2026-11-07): their spin by a rate (WHEEL_SPIN)
	wingOut: number?, -- its wing's share out (WING_LOW / WING_FULL)
	lastFwd: number?,
	brakeUntil: number?,
	ownerId: number,
	ghost: boolean?, -- drawn as a race ghost (see the header)
	ghostGuis: { [SurfaceGui]: number }?, -- each hidden SurfaceGui's own MaxDistance, for the way back
	detailSet: { [BasePart]: boolean }?,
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
	local base = if rec.ghost then GHOST_T else 0
	local v = if hidden then 1 else base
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
		p.LocalTransparencyModifier = if hideDriver then 1 else base
	end
end

-- one descendant of a visual in or out of the race-ghost look (detail parts: setDetail owns those)
local function ghostOne(rec: Rec, d: Instance, on: boolean)
	if d:IsA("BasePart") then
		if not (rec.detailSet and rec.detailSet[d]) then
			d.LocalTransparencyModifier = if on then GHOST_T else 0
		end
	elseif d:IsA("Decal") then -- Decals and Textures (the galaxy paints)
		d.LocalTransparencyModifier = if on then GHOST_T else 0
	elseif d:IsA("SurfaceGui") then
		local saved = rec.ghostGuis or {}
		rec.ghostGuis = saved
		if on then
			if saved[d] == nil then
				saved[d] = d.MaxDistance
			end
			d.MaxDistance = GHOST_GUI_DISTANCE
		elseif saved[d] ~= nil then
			d.MaxDistance = saved[d]
			saved[d] = nil
		end
	end
end

local function setGhost(rec: Rec, on: boolean)
	rec.ghost = on
	local v = rec.visual
	if v then
		for _, d in v:GetDescendants() do
			ghostOne(rec, d, on)
		end
	end
	setDetail(rec, rec.far)
end

-- The name's size: as big as fits the 500 px canvas (with the VIP badge beside it when shown).
local PLATE_VIP = { gold = Color3.fromRGB(236, 190, 70), ink = Color3.fromRGB(40, 42, 47) } -- Visuals' plate badge

-- Aurora (2026-10-24, user: "players that buy it the name over their heads is a special color too
-- that moves"; not the licence plate): while a car's Paint is Aurora its floating name flows in aurora
-- colours, seen by everyone (white text under a UIGradient whose colours slide; CarVisualController:Start).
-- It read "[Aurora] Name" until 11-07 (user: "For aurora, make it have the moving dynamic gradient color not
-- the [Aurora] anymore"): now only the name flows; a crew tag before it keeps its crew's colour (its own label).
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
-- [VIP] [TAG] Name in the 500 px canvas: one text size for the tag and the name, as big as fits (62 down to 24), the
-- tag's label and the name's each as wide as its words; the row's gap a share of the size. tagLabel shown only with a
-- tag. (A long name at 24 is cut: the labels clip their own text.)
local function layoutPlate(label: TextLabel, tagLabel: TextLabel, lay: UIListLayout, badge: Frame, vip: boolean)
	badge.Visible = vip
	local tagged = tagLabel.Text ~= ""
	tagLabel.Visible = tagged
	local room = 492 - (if vip then badge.Size.X.Offset + 12 else 0)
	local function width(s: string, size: number): number
		local ok, v = pcall(function()
			return TextService:GetTextSize(s, size, label.Font, Vector2.new(4000, 100)).X
		end)
		return if ok then v else room
	end
	local size, tw, nw, gap = 62, 0, 0, 0
	for _ = 1, 6 do
		gap = if tagged then math.max(6, math.floor(size * 0.24)) else 0
		tw = if tagged then width(tagLabel.Text, size) else 0
		nw = width(label.Text, size)
		local w = (if tagged then tw + 6 + gap else 0) + nw + 6 -- (each label 6 wider than its words)
		if w <= room or size <= 24 then
			break
		end
		size = math.max(24, math.floor(size * room / w))
	end
	lay.Padding = UDim.new(0, if tagged then gap else 12)
	label.TextSize = size
	tagLabel.TextSize = size
	tagLabel.Size = UDim2.fromOffset(tw + 6, 80)
	label.Size = UDim2.fromOffset(math.min(nw + 6, math.max(0, room - (if tagged then tw + 6 + gap else 0))), 80)
end

local PLATE_NAME_H, PLATE_TESTER_H = 80, 56 -- canvas px: the name's row, the [TESTER] line over it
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
	row.AnchorPoint = Vector2.new(0, 1) -- the bottom PLATE_NAME_H px (a [TESTER] line goes over it)
	row.Position = UDim2.fromScale(0, 1)
	row.Size = UDim2.new(1, 0, 0, PLATE_NAME_H)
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
	label.LayoutOrder = 3
	label.Parent = row
	-- [TAG] (crews, ported 2026-11-06 from the cops reward timer local copy; user: crew tag "Over their car too"): the
	-- owner's crew tag right before the name, from the server's player attributes CrewTag / CrewColor, the whole tag in
	-- the crew's colour (11-07; was blue brackets: "for crews can you make it so people can set a color -> for their crew
	-- it should show [crew index] name"). Its own label, so the Aurora gradient on the name never tints it.
	local tagLabel = Instance.new("TextLabel")
	tagLabel.Name = "CrewTag"
	tagLabel.LayoutOrder = 2
	tagLabel.BackgroundTransparency = 1
	tagLabel.Font = Enum.Font.GothamBold
	tagLabel.TextStrokeColor3 = Color3.fromRGB(14, 15, 18)
	tagLabel.TextStrokeTransparency = 0.35
	tagLabel.Text = ""
	tagLabel.Visible = false
	tagLabel.Parent = row
	local grad = Instance.new("UIGradient")
	grad.Enabled = false
	grad.Parent = label
	rec.auroraGrad = grad
	local tester = Roles.testerLabel(gui, {
		Size = UDim2.new(1, 0, 0, PLATE_TESTER_H), Font = Enum.Font.GothamBold, TextSize = 44, Visible = false,
	})
	local function refreshName()
		local aurora = rec.car:GetAttribute("Paint") == "Aurora"
		local tag = owner:GetAttribute("CrewTag")
		tagLabel.Text = CrewConfig.tagPlain(tag)
		tagLabel.TextColor3 = CrewConfig.color3(owner:GetAttribute("CrewColor"))
		label.RichText = false
		label.Text = owner.DisplayName
		label.TextColor3 = if aurora then Color3.new(1, 1, 1) else Color3.fromRGB(230, 233, 237)
		grad.Enabled = aurora
		layoutPlate(label, tagLabel, lay, badge, owner:GetAttribute("VIP") == true)
		-- [TESTER] over the name, its words 0.72 of the name's size (at most 44)
		local isTester = Roles.isTester(owner)
		tester.Visible = isTester
		tester.TextSize = math.min(44, math.floor(label.TextSize * 0.72))
		local rows = if isTester then (PLATE_NAME_H + PLATE_TESTER_H) / PLATE_NAME_H else 1
		if rows ~= (rec.plateRows or 1) then
			rec.plateRows = rows
			gui.CanvasSize = Vector2.new(500, PLATE_NAME_H * rows)
			part.Size = Vector3.new(10 * rec.plateScale, 1.6 * rec.plateScale * rows, 0.05)
		end
	end
	refreshName()
	table.insert(rec.conns, owner:GetAttributeChangedSignal("VIP"):Connect(refreshName))
	table.insert(rec.conns, owner:GetAttributeChangedSignal("CrewTag"):Connect(refreshName))
	table.insert(rec.conns, owner:GetAttributeChangedSignal("CrewColor"):Connect(refreshName))
	table.insert(rec.conns, owner:GetAttributeChangedSignal(Roles.Tester.Attr):Connect(refreshName))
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
	rec.v2 = visual:GetAttribute("Body") == "V2"
	rec.meshWheels = visual:GetAttribute("WheelMode") == "Mesh"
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
				local set = rec.detailSet or {}
				rec.detailSet = set
				set[d] = true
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
						-- (2026-11-21) a template car's own wheels: the highest its axle may rise (ArchMax; none = the Roadster's arches, -1 = no
						-- limit) and how much faster than the physics wheel it turns (SpinScale = physics radius / its radius)
						table.insert(rec.wheels, { k = kw, t = tyreWelds[d], wheel = pw, arm = arm, flip = p.X > 0, front = p.Z < 0, offset = if typeof(off) == "Vector3" then off else Vector3.zero,
							r = pw.Size.Y / 2, rate = 0, angle = 0, ground = true, archMax = tonumber(d:GetAttribute("ArchMax")), spin = tonumber(d:GetAttribute("SpinScale")) or 1 })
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
		if name == "Body" and rec.visual and (rec.visual:GetAttribute("Body") or "Roadster") ~= (car:GetAttribute("Body") or "Roadster") then
			-- another car (2026-11-06: the Roadster or the Roadster V2): a new visual from its own module
			if recs[car] == rec then
				cleanup(car)
				task.spawn(build, car)
			end
		elseif table.find(LOOK_KEYS, name) and rec.visual then
			Visuals.applyCustomization(rec.visual, equippedOf(car), Config)
		end
	end))
	-- parts / guis added later (a look change, the plate, cosmetic strips) join a running ghost look
	table.insert(rec.conns, visual.DescendantAdded:Connect(function(d)
		if rec.ghost then
			ghostOne(rec, d, true)
		end
	end))
	if not rec.own then
		local owner = Players:GetPlayerByUserId(ownerId)
		if owner then
			makePlate(rec, owner)
		end
	elseif Roles.isTester(player) then
		-- (2026-11-22, user: "you never gave \"473200172\" tester role": they had it, but nobody saw their own name, so a tester
		-- never saw their own tag; asked "Should testers also see their own [TESTER] tag over their own car and character?":
		-- "Yes, show own tag") a tester's own car wears its floating name too, as others see it
		makePlate(rec, player)
	end
end

function CarVisualController.ghostState(): { me: boolean, cars: { [number]: boolean } }
	local cars = {}
	local me = RACE_GHOST_STATES[player:GetAttribute("RaceState") :: any] == true
	for c, r in recs do
		if r.own then
			me = me or c:GetAttribute("RaceGhost") == true
		else
			cars[r.ownerId] = r.ghost == true
		end
	end
	return { me = me, cars = cars }
end

-- edit-mode check: the ghost look on any built Visuals car (a throwaway record, nothing else touched)
local ghostProbes: { [Model]: any } = {}
function CarVisualController.debugGhost(visual: Model, on: boolean)
	local probe = ghostProbes
	local rec = probe[visual]
	if not rec then
		rec = { visual = visual, detail = {}, driver = {}, detailSet = {}, far = false, own = false } :: any
		for _, d in visual:GetDescendants() do
			if d:IsA("BasePart") and (DETAIL[d.Name] or d:GetAttribute("Detail") == true) then
				table.insert(rec.detail, d)
				rec.detailSet[d] = true
			end
		end
		probe[visual] = rec
	end
	setGhost(rec, on)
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

-- One Roadster V2 wheel's turn this frame (WHEEL_SPIN above; the car model local copy's, word for word): rates in the knuckle's
-- frame, forward = negative. flat = the car's speed over the ground (a flip in the air doesn't change it, its nose's direction would).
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
	w.angle = (w.angle + math.clamp(rate * w.spin * dt, -S.MaxStep, S.MaxStep)) % (2 * math.pi)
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
		-- per body (2026-11-06): the Roadster V2's meshes are its own module's (ensureMesh / ensureCabin / ensureWheels "V2"); both cars' six-bar
		-- wheels (since 2026-11-07): WheelMode "Parts" while the wheel meshes were unavailable, rebuilt once they load
		local readyOf: { [string]: { cabin: boolean, wheels: boolean } } = {}
		local function ready(v: Model): { cabin: boolean, wheels: boolean }
			local body = if v:GetAttribute("Body") == "V2" then "V2" else "Roadster"
			local r = readyOf[body]
			if not r then
				r = {
					cabin = Visuals.ensureCabin ~= nil and Visuals.ensureCabin(body) == true,
					wheels = Visuals.ensureWheels ~= nil and Visuals.ensureWheels(body) == true,
				}
				readyOf[body] = r
			end
			return r
		end
		local upgrade: Model? = nil
		for car, rec in recs do
			local v = rec.visual
			local due = v ~= nil and (v:GetAttribute("BodyMode") == "Parts" or (ready(v).cabin and v:GetAttribute("CabinMode") == "Parts")
				or (ready(v).wheels and v:GetAttribute("WheelMode") == "Parts"))
			if due and (upgrade == nil or rec.own) then
				upgrade = car
			end
		end
		local v = upgrade and recs[upgrade].visual
		if v and ((ready(v).cabin and v:GetAttribute("CabinMode") == "Parts") or (ready(v).wheels and v:GetAttribute("WheelMode") == "Parts")
			or (v:GetAttribute("BodyMode") == "Parts" and Visuals.ensureMesh and Visuals.ensureMesh(if v:GetAttribute("Body") == "V2" then "V2" else nil))) then
			cleanup(upgrade :: Model)
			task.spawn(build, upgrade)
		end
	end
	local ownState = DriveController and DriveController.state() or nil
	local ownSim = DriveController and DriveController.sim() or nil
	-- the owner of the car I ride in as a passenger (CharacterService Seat / SeatCar): no plate on it
	local rideOwner = if player:GetAttribute("Seat") == "PassengerSeat" then player:GetAttribute("SeatCar") else nil
	-- (a tester's own plate shows only in play: not in the menu, the garage, the intro, a talk or a film)
	local cmOwn = player:GetAttribute("ClientMode")
	local ownHidden = firstPerson or not (cmOwn == nil or cmOwn == "Driving" or cmOwn == "OnFoot") or player:GetAttribute("TalkActive") == true or player:GetAttribute("AdminCine") == true
	-- am I racing? (then every other car is a ghost)
	local meGhost = RACE_GHOST_STATES[player:GetAttribute("RaceState") :: any] == true
	if not meGhost then
		for c, r in recs do
			if r.own then
				meGhost = c:GetAttribute("RaceGhost") == true
				break
			end
		end
	end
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
		local ghost = not rec.own and (meGhost or car:GetAttribute("RaceGhost") == true)
		if ghost ~= (rec.ghost == true) then
			setGhost(rec, ghost)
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
			local flat = Vector3.new(vel.X, 0, vel.Z).Magnitude
			if rec.v2 then
				-- the Roadster V2's deck wing: out by the speed, all the way while flying (WING_LOW / WING_FULL)
				rec.wingOut = if boosting then 1 else math.clamp((flat - WING_LOW) / (WING_FULL - WING_LOW), 0, 1)
			end
			-- doors: the server's DoorState ("Open" = driver's door) and the car's DoorStyle; the deck
			-- wing simply stands out (2026-10-24, user: "for the wing dont make it pop out in game"; the V2's: rec.wingOut)
			-- skipWheels: the A-Chassis branch below poses the same wheel welds from the physics
			-- wheels, so Visuals' own wheel writes would only be overwritten this frame
			Visuals.animate(visual, dt, { speed = fwd, steer = steer, thrust = 1, time = clock, height = height, brake = braking, reverse = reversing,
				doors = car:GetAttribute("DoorState"), doorStyle = car:GetAttribute("DoorStyle"), wingDeploy = if rec.v2 then rec.wingOut or 0 else true,
				skipWheels = rec.ac and #rec.wheels > 0 })
			if rec.ac then
				local rootCF = ch.CFrame * weld.C0
				-- (the V2's wheel spin) the pedal, not `braking`: d.brake also holds the speed limiter's brake (a fast fall in reverse gear reads 0.5)
				local ownBrake = (d and (tonumber(d.IBrake) or 0) > 0.05 and not reversing) == true
				for _, w in rec.wheels do
					local acf = w.arm.CFrame
					local knuckle = if w.flip then acf * CFrame.Angles(0, math.pi, 0) else acf
					local pos = rootCF:PointToObjectSpace(w.wheel.Position + rootCF:VectorToWorldSpace(w.offset))
					-- held still through the tyres' own buzz: the physics wheel shakes a few hundredths of a stud on a smooth road,
					-- about 2 px on a 1080p screen. Up to WHEEL_HOLD studs of it never shows; real suspension travel goes through
					local held = w.heldPos
					if held then
						local dv = pos - held
						if dv.Magnitude > WHEEL_HOLD then
							held += dv * ((dv.Magnitude - WHEEL_HOLD) / dv.Magnitude) * math.min(1, dt * WHEEL_HOLD_RATE)
							w.heldPos = held
						end
						pos = held
					else
						w.heldPos = pos
					end
					local rot = rootCF:ToObjectSpace(knuckle).Rotation
					local maxY = if w.archMax == nil then archLimit(w.front, math.acos(math.clamp(math.abs(rot.XVector.X), 0, 1)))
						elseif w.archMax < 0 then math.huge
						else w.archMax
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
						local tc: CFrame
						if rec.meshWheels then
							-- the six-bar wheels turn at a rate (WHEEL_SPIN; both cars since 2026-11-07)
							tc = CFrame.Angles(spinWheel(w, dt, cf.UpVector, fwd, flat, ownBrake), 0, 0)
						else
							local up = acf:ToObjectSpace(w.wheel.CFrame).UpVector
							local spin = math.atan2(up.Z, up.Y)
							tc = CFrame.Angles(if w.flip then -spin else spin, 0, 0)
						end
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
			-- (a tester's own plate: not in their own first person, where it would hang right over the camera, nor out of play)
			if dist < NAME_DISTANCE and rec.ownerId ~= rideOwner and not rec.ghost and not (rec.own and ownHidden) then
				-- smooth (2026-10-29, user: "for the billboard gui over head make sure its not stuttering"):
				-- the size follows the distance every frame (it jumped in 5 % steps), the name sits straight
				-- up from the car in world space (along the car's own up, its pitch / roll and a remote car's
				-- replicated wobble swung it on a 4-10 stud lever) and it turns with the camera like a
				-- billboard (lookAt flipped when the camera looked down on it)
				local scale = math.clamp(dist / 45, 1, 8)
				if math.abs(scale - rec.plateScale) > rec.plateScale * 0.002 then
					rec.plateScale = scale
					plate.Size = Vector3.new(10 * scale, 1.6 * scale * (rec.plateRows or 1), 0.05)
				end
				-- (its bottom edge 3.6 over the chassis as before; a [TESTER] line makes it taller upward)
				plate.CFrame = CFrame.new(ch.Position + Vector3.yAxis * (3.6 + 0.8 * rec.plateScale * (rec.plateRows or 1))) * faceCam
			else
				plate.CFrame = CFrame.new(0, -1e5, 0)
			end
		end
	end
end

-- (Studio only, for looking at it in a solo test) your own car's floating name too, as others see it; off: gone again
local studioOwn = false
-- your own car's plate as it should be now: there for a tester (or the Studio switch), else gone
local function ownPlates()
	local want = studioOwn or Roles.isTester(player)
	for _, rec in recs do
		if rec.own then
			if want and not rec.plate and rec.visual then
				makePlate(rec, player)
			elseif not want and rec.plate then
				rec.plate:Destroy()
				rec.plate, rec.plateRows = nil, nil
			end
		end
	end
end
function CarVisualController.studioOwnPlate(on: boolean): boolean
	if not RunService:IsStudio() then
		return false
	end
	studioOwn = on == true
	ownPlates()
	return true
end

function CarVisualController:Init() end

function CarVisualController:Start()
	-- the Aurora names' flowing colours, ~20 Hz, only for cars wearing Aurora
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
	-- (a tester's own car plate follows the role: the server sets the attribute as they join)
	player:GetAttributeChangedSignal(Roles.Tester.Attr):Connect(ownPlates)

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
