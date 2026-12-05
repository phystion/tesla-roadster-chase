--!strict
-- CameraController: the driving camera, in charge only while LocalPlayer.ClientMode is
-- "Driving" and our car exists, or while we ride along in another player's PassengerSeat
-- (ClientMode stays "OnFoot" then; MenuController / Roblox's camera own it everywhere else).
--  * Third person (default): chase camera behind the car, FOV widening with speed and
--    BOOST. On Stick surfaces (loops, walls) it rolls with the car; the barrel roll is
--    visual only, so the camera never rolls with it. In a turn it leans a little into the
--    turn (2026-10-28, user: "on console and pc only add a very slight rotate of camera in 3rd
--    person going left and right", then "add this rotation to mobile too"): ROLL below, every
--    device, never in first person.
--  * First person (V / RB / the HUD button, via DriveController): the driver's eyes
--    in the cockpit, ported from the reference game's first-person view (horizontal-FOV
--    clamp, look limits); the driver model is hidden and the glass cleared
--    (CarVisualController.setFirstPerson). The view is built from the car's heading on a
--    level horizon: looking left/right turns about world up only, the car's body roll and
--    suspension pitch never tilt it, and the road's slope only pitches the view while
--    looking ahead (user: "when looking right and left in car it rotates camera weirdly").
--    Only on Stick surfaces (loops, walls) does it follow the car's full orientation.
--  * Free look in both: right mouse drag, right stick, or a finger dragged on open screen
--    turns the view left/right (and a little up/down); it springs back behind the car
--    once released.
--  * Zoom in both (ZOOM below): the mouse wheel, a two-finger pinch on open screen, R3 tapped.
--  * Passenger (2026-10-27, user: "make it so we can see first and third person view for the
--    passenger"): both views on the car we ride in, first person from the passenger's seat
--    (FP_EYE mirrored), switched like the driver's (V / RB / the HUD CAMERA button, the same
--    saved setting), with the same free look and zoom. That car's chassis sim runs on its
--    owner's client, so the views read the car's motion instead (rideState): speed = its
--    velocity, BOOST = its BoostActive attribute; turning fast about its pitch / roll axes = a
--    flip (or a crash tumble): first person turns over with the car, the chase view holds its
--    heading; well off upright with ground under the wheels = a Stick surface (loop, wall): both
--    views follow the car like the driver's. Every switch eases (no snap).
--  * The race start (races local copy 2026-11-06, user: "when starting a race player should always be
--    looking forward in car"): CameraController.snapForward(seconds), called by Controllers/RaceController
--    at "grid" (until just after GO) and again at "go". While it lasts: the free look stays at the middle,
--    the chase view sits straight behind the car with no ease (its distance and FOV too), and it reads the
--    car's own nose: the car held on the grid is anchored by the server, so DriveController doesn't step
--    and its heading is the one from before the teleport. Never otherwise: the game doesn't steer the
--    player's camera.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DriveConfig = require(Shared:WaitForChild("DriveConfig"))
local DriverPose = require(Shared:WaitForChild("DriverPose"))

local player = Players.LocalPlayer

local CameraController = {}

-- third person
-- Close and nearly level (user: "closer to car and more level, not so high up"): the car
-- sits in the lower third with the road visible over its roof.
local DIST = 12.5
local DIST_AT_SPEED = 3.5 -- extra distance at top speed
local HEIGHT = 2.4
local FOCUS_UP = 2.35 -- the A-Chassis chassis centre sits 1.85 above the road (was 2.2)
local LOOK_AHEAD = 10
local FOV_BASE, FOV_SPEED, FOV_BOOST = 70, 18, 7
local FOLLOW_RATE = 5 -- how fast the camera swings behind the car
-- the lean into a turn: up to ROLL_MAX at a cornering load (speed x yaw rate, studs/s^2) of
-- ROLL_LOAD (a full-lock corner at speed loads ~130-180, a gentle bend ~80-120, a lane change
-- ~30-60), eased in and out at ROLL_RATE /s; level on Stick surfaces and in flips
local ROLL_MAX = math.rad(1.8)
local ROLL_LOAD = 150
local ROLL_RATE = 4
-- first person (reference: FP_EYE seat offset, FP_HFOV, YAW_LIMIT, pitch limits)
-- In the visual model (wheels at y = 0): a seated driver's eyes in front of the headrest. Back
-- and low enough that the yoke (centre -1.3, 2.6, -0.36) shows at the bottom of the screen
-- even on a phone (user: "cant see wheel on 1st person view"); 3.8/0.2 put it 47-74 deg down.
-- (2026-11-21 it sat 1.15 further back at (-1.3, 3.65, 2.2), 11 degrees down, for the first-person
-- arms; back here the same day with the arms off, user: "ok for now remove all hands etc in first
-- person model in live game", "set it to normal". DriverPose.Arms.Show.)
local FP_EYE = Vector3.new(-1.3, 3.45, 1.05)
-- a passenger's eyes: the right seat (VehicleService SEATS.PassengerSeat mirrors the driver's)
local FP_EYE_PASSENGER = Vector3.new(1.3, 3.45, 1.05)
local FP_HFOV = 100
local FP_REST_PITCH = math.rad(-5)
-- (THE LOCAL COPY [ new modelsp-body.rbxl, 2026-11-21: "player should be able to see themselves and thier arms")
-- while my body shows in first person (DriverPose.Arms.Show) the driver's eye and rest pitch are
-- DriverPose.FirstPerson's, just behind the head; a passenger keeps FP_EYE_PASSENGER and FP_REST_PITCH
local function fpEye(state: any): (Vector3, number)
	if state.passenger then
		return FP_EYE_PASSENGER, FP_REST_PITCH
	elseif DriverPose.Arms.Show then
		return DriverPose.FirstPerson.eye, math.rad(DriverPose.FirstPerson.pitch)
	end
	return FP_EYE, FP_REST_PITCH
end
-- free look
local YAW_LIMIT = math.rad(150)
local PITCH_UP, PITCH_DOWN = math.rad(25), math.rad(-20)
local FP_PITCH_UP, FP_PITCH_DOWN = math.rad(35), math.rad(-45)
local MOUSE_SENS = math.rad(0.3)
local TOUCH_SENS = math.rad(0.32)
local STICK_SPEED = math.rad(160)
local RETURN_DELAY = 0.35
local RETURN_RATE = 3.5

-- Zoom (2026-10-27, user: "for pc make it so you can scroll wheel zoom a little bit obvbiously have
-- ranges, but make that adjust fov, and then you can do same thing with pinching on tablet/mobile",
-- "This doesnt mean if you are third person you can zoom to first. have bounds for both", "right
-- stick click on controller can go through different fov options so i guess no need to have it in
-- any settings for fov"): each view keeps its own FOV within its bounds and zooming never switches
-- the view. The mouse wheel steps it (`step` a notch), two fingers on open screen pinch it
-- (PINCH_DEG per pixel; fingers on the HUD's buttons and pedals don't count), R3 tapped steps
-- through `presets` (held R3_HOLD it is still the car reset). Third = the chase view's base FOV
-- (speed / BOOST widen it on top, less the wider it is: FOV_WIDE), First = degrees on the cockpit's
-- own FOV. Defaults: Third 80 (the middle of its first range, 60-100; user: "make defailt fov the
-- middle one of range. Make it go to 100 fov top end"), First 0. Saved SAVE_AFTER s after the last
-- change in profile.settings (`key`; SettingsController sets `attr` from it), no SETTINGS row.
-- 2026-10-27 later (user: "make it so in 3rd person you can zoom a little bit more out. and in 1st
-- make it so you can zoom more out and make most zoomed in what i have now"): Third goes out to 110
-- (was 100; the default stays 80), First 0 .. +24 (was -12 .. +12: the default cockpit view is now
-- the closest). Then (user: "make it so player can zoom in a little more in 3rd person. and zoom out
-- a little more in 1st person. 1st person make it default zoom i have now"): Third in to 50 (was 60),
-- First out to +30 (was +24); the defaults stay 80 and 0.
local ZOOM = {
	Third = { min = 50, max = 110, step = 5, presets = { 50, 60, 70, 80, 90, 100, 110 }, default = 80, key = "fovThird", attr = "SettingFov" },
	First = { min = 0, max = 30, step = 3, presets = { 0, 6, 12, 18, 24, 30 }, default = 0, key = "fovFirst", attr = "SettingFovFirst" },
}
-- the chase view's speed / BOOST widening, in full up to a base FOV of FOV_WIDE[1], a quarter of
-- it from FOV_WIDE[2] (zoomed out to 100 it would pass 120, a fisheye)
local FOV_WIDE = { 70, 100 }
local PINCH_DEG = 0.08
local R3_HOLD = 0.6
local SAVE_AFTER = 1.2

local DriveController: any = nil
local SettingsController: any = nil
local active = false
local look = { mouse = false, touch = nil :: InputObject?, stick = Vector2.zero, yaw = 0, pitch = 0, lastInput = 0 }
local cam3 = { fwd = nil :: Vector3?, up = Vector3.yAxis, fov = FOV_BASE, roll = 0, k = nil :: number? }
local zoom = { Third = ZOOM.Third.default, First = ZOOM.First.default } -- the wanted zoom per view
local zoomShown = 0 -- the cockpit's zoom, eased (the chase view eases its whole FOV)
local zoomAt = -math.huge -- last zoom input (os.clock)
local saveToken = 0
-- fingers on open screen while driving (the pinch takes the first two)
local fingers: { InputObject } = {}
local pinch: { a: InputObject, b: InputObject, d0: number, z0: number }? = nil
local r3: { at: number, token: number }? = nil
local r3Token = 0
-- 0 at 16:9 and wider, 1 at 4:3 (the iPad): how much the third-person view opens up
local function aspectNarrow(): number
	local vp = workspace.CurrentCamera.ViewportSize
	local a = vp.X / math.max(1, vp.Y)
	return math.clamp((16 / 9 - a) / (16 / 9 - 4 / 3), 0, 1)
end
local fpRot: CFrame? = nil
local fpPitch = 0
local camMode = "Third"
-- the race start (CameraController.snapForward): until `untilT` (os.clock), and for at least one frame after a call, the
-- views face straight ahead along the car
local snap = { untilT = -math.huge, pending = false, calls = 0 }
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

-- the zoom is saved SAVE_AFTER s after its last change, on the view's step
local saveTokens = { Third = 0, First = 0 }
local function saveZoom(mode: string)
	saveTokens[mode] += 1
	local token = saveTokens[mode]
	task.delay(SAVE_AFTER, function()
		if token ~= saveTokens[mode] then
			return
		end
		if not SettingsController then
			local ok, mod = pcall(require, script.Parent:FindFirstChild("SettingsController") :: any)
			SettingsController = if ok then mod else nil
		end
		local Z = ZOOM[mode]
		if SettingsController and SettingsController.set then
			pcall(SettingsController.set, Z.key, math.clamp(math.floor(zoom[mode] / Z.step + 0.5) * Z.step, Z.min, Z.max))
		end
	end)
end

local function setZoom(mode: string, v: number)
	local Z = ZOOM[mode]
	v = math.clamp(v, Z.min, Z.max)
	zoomAt = os.clock()
	if v ~= zoom[mode] then
		zoom[mode] = v
		saveZoom(mode)
	end
end

-- R3 tapped: the next preset up from the zoom now (past the widest, back to the narrowest)
local function cycleZoom(mode: string)
	local Z = ZOOM[mode]
	local nextV = Z.presets[1]
	for _, p in Z.presets do
		if p > zoom[mode] + 0.5 then
			nextV = p
			break
		end
	end
	setZoom(mode, nextV)
end

-- the saved zoom (the profile arriving) is taken, unless the player is zooming right now
local function adoptSaved(mode: string)
	local v = player:GetAttribute(ZOOM[mode].attr)
	if type(v) == "number" and os.clock() - zoomAt > SAVE_AFTER + 1 then
		zoom[mode] = math.clamp(v, ZOOM[mode].min, ZOOM[mode].max)
	end
end

local function touchPos(t: InputObject): Vector2
	return Vector2.new(t.Position.X, t.Position.Y)
end

local function turn(dYaw: number, dPitch: number)
	look.yaw = math.clamp(look.yaw - dYaw, -YAW_LIMIT, YAW_LIMIT)
	local up, down = PITCH_UP, PITCH_DOWN
	if camMode == "First" then
		up, down = FP_PITCH_UP, FP_PITCH_DOWN
	end
	look.pitch = math.clamp(look.pitch - dPitch, down, up)
	look.lastInput = os.clock()
end

local function stopLook()
	if look.mouse then
		look.mouse = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	look.touch = nil
	look.stick = Vector2.zero
	table.clear(fingers)
	pinch = nil
end

local function tangent(v: Vector3, up: Vector3): Vector3
	local t = v - up * v:Dot(up)
	return if t.Magnitude > 1e-3 then t.Unit else up:Cross(Vector3.xAxis).Unit
end

-- The car we ride in as a passenger: our humanoid sits in the PassengerSeat of a car in
-- workspace.Cars (CharacterService RideCar), else nil.
local function rideCar(): Model?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if not seat or seat.Name ~= "PassengerSeat" then
		return nil
	end
	local car = seat.Parent
	return if car and car:IsA("Model") and car.Parent == workspace:FindFirstChild("Cars") then car :: Model else nil
end

-- What the views read from DriveController.state(), for the car we ride in. Its sim runs on the
-- owner's client (DriveController's own state and sim() are OUR car's, parked somewhere), so
-- the driver's Stick / flip flags and frozen heading come from the car's motion here:
--   spinning = it turned faster than SPIN_FOLLOW about its own pitch / roll axes in the last
--     SPIN_HOLD s: a flip (or a crash tumble; air tilt tops out at 2.6 rad/s)
--   stick = its up under STICK_UP (40 degrees off upright) with ground right under its wheels: a
--     loop or a wall (a flip or a tumble has none there); it wins over spinning (a fast loop
--     turns the car faster than SPIN_FOLLOW too)
-- follow / stickW ease toward them (FOLLOW_EASE), so a view never snaps onto the car.
local SPIN_FOLLOW, SPIN_HOLD = 4, 0.3
local STICK_UP = 0.77
local FOLLOW_EASE = 10
local rider = { rot = nil :: CFrame?, spinAt = -math.huge, heading = nil :: Vector3?, follow = 0, stick = 0 }
local function rideState(dt: number, car: Model, ch: BasePart): any
	local cf = ch.CFrame
	local now = os.clock()
	if rider.rot and dt > 0 then
		local axis, angle = (rider.rot :: CFrame):ToObjectSpace(cf.Rotation):ToAxisAngle()
		if Vector3.new(axis.X, 0, axis.Z).Magnitude * math.abs(angle) / dt > SPIN_FOLLOW then
			rider.spinAt = now
		end
	end
	rider.rot = cf.Rotation
	local spinning = now - rider.spinAt < SPIN_HOLD
	local stick = false
	if cf.UpVector.Y < STICK_UP then
		local reach = (car:GetAttribute("RideHeight") or DriveConfig.RideHeight) + 2.5
		stick = workspace:Raycast(cf.Position, -cf.UpVector * reach, rayParams) ~= nil
	end
	local k = 1 - math.exp(-dt * FOLLOW_EASE)
	rider.follow += ((if spinning or stick then 1 else 0) - rider.follow) * k
	rider.stick += ((if stick then 1 else 0) - rider.stick) * k
	-- the chase view's heading: the car's nose (along a Stick surface too), held while it spins in
	-- the air or points straight up / down
	local lv = cf.LookVector
	if stick or (not spinning and math.abs(lv.Y) < 0.9) then
		rider.heading = lv
	end
	return {
		passenger = true,
		camera = DriveController.state().camera,
		speed = ch.AssemblyLinearVelocity.Magnitude,
		boostActive = car:GetAttribute("BoostActive") == true,
		heading = rider.heading or lv,
		follow = rider.follow,
		stickW = rider.stick,
	}
end

local function updateFilter()
	local list: { Instance } = { workspace.CurrentCamera }
	for _, name in { "Cars", "LocalTraffic", "LocalEffects" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(list, f)
		end
	end
	-- characters sit in the cars now (2026-10-20): never let a head pull the camera in
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
end

local function thirdPerson(dt: number, car: Model, ch: BasePart, state: any): CFrame
	local cf = ch.CFrame
	local sim = if state.passenger then nil else DriveController.sim()
	local stick = state.stick == true
	-- camera up: world up, or the car's up while on a Stick surface (a passenger: eased by stickW)
	local targetUp = if stick then cf.UpVector else Vector3.yAxis
	local upRate = if stick then 6 else 3
	local stickW = state.stickW
	if stickW and stickW > 0 then
		local u = Vector3.yAxis:Lerp(cf.UpVector, stickW)
		targetUp = if u.Magnitude > 0.1 then u.Unit else cf.UpVector
		upRate = 3 + 3 * stickW
	end
	cam3.up = cam3.up:Lerp(targetUp, math.clamp(dt * upRate, 0, 1)).Unit
	local up = cam3.up
	-- swing behind the car's heading (not its velocity, so spins read clearly)
	local heading = if state.heading then state.heading elseif sim and sim.heading then sim.heading else cf.LookVector
	local targetFwd = tangent(heading, up)
	local fwd = cam3.fwd and tangent(cam3.fwd, up) or targetFwd
	local speed = math.abs(state.speed or 0)
	local rate = FOLLOW_RATE + speed / 30
	fwd = fwd:Lerp(targetFwd, math.clamp(dt * rate, 0, 1))
	if fwd.Magnitude < 1e-3 then
		fwd = targetFwd
	end
	fwd = fwd.Unit
	cam3.fwd = fwd

	local top = car:GetAttribute("TopSpeed") or DriveConfig.TopSpeed
	local k = math.clamp(speed / top, 0, 1.3)
	-- eased (2026-11-03, user: "make the car not shaky at all when moving"): the distance read the speed raw, so
	-- each tiny change of speed moved the car on screen, most at its tail, up to 0.8 px on a 1080p screen
	local kShown = (cam3.k or k) + (k - (cam3.k or k)) * math.clamp(dt * 4, 0, 1)
	cam3.k = kShown
	local viewFwd = (CFrame.fromAxisAngle(up, look.yaw) * fwd).Unit
	local viewRight = viewFwd:Cross(up).Unit
	viewFwd = (CFrame.fromAxisAngle(viewRight, look.pitch) * viewFwd).Unit

	local focus = ch.Position + up * FOCUS_UP
	-- narrow screens (4:3 / 3:2 tablets): Roblox's FOV is vertical, so the same view shows far
	-- less to the sides and the car fills the frame; back off a little and widen the view, full
	-- at 4:3, nothing from 16:9 up (phones and PC unchanged)
	local narrow = aspectNarrow()
	local dist = (DIST + DIST_AT_SPEED * kShown) * (1 + 0.22 * narrow)
	local want = focus - viewFwd * dist + up * HEIGHT * (1 + 0.25 * narrow)
	-- keep walls and buildings from cutting between us and the car
	local dir = want - focus
	local res = workspace:Raycast(focus, dir, rayParams)
	if res then
		want = res.Position - dir.Unit * 0.8
	end
	local lookAt = focus + viewFwd * LOOK_AHEAD
	local wide = 1 - 0.75 * math.clamp((zoom.Third - FOV_WIDE[1]) / (FOV_WIDE[2] - FOV_WIDE[1]), 0, 1)
	local extra = (FOV_SPEED * math.min(k, 1) + (if state.boostActive then FOV_BOOST else 0)) * wide
	local fovWant = zoom.Third + 8 * narrow + extra
	if state.snap then
		cam3.fov = fovWant -- (the race start: no ease from a wide BOOST view before the teleport)
	else
		cam3.fov += (fovWant - cam3.fov) * math.clamp(dt * 4, 0, 1)
	end
	-- lean into the turn (ROLL): turning right (a negative yaw rate about up) rolls the view's right
	-- side down
	local rollWant = 0
	local level = stick or (stickW or 0) > 0.5 or state.flipping == true or (state.follow or 0) > 0.5
	if not level then
		local load = speed * ch.AssemblyAngularVelocity:Dot(up)
		rollWant = ROLL_MAX * math.clamp(load / ROLL_LOAD, -1, 1)
	end
	cam3.roll += (rollWant - cam3.roll) * (1 - math.exp(-dt * ROLL_RATE))
	return CFrame.lookAt(want, lookAt, up) * CFrame.Angles(0, 0, cam3.roll)
end

local function firstPerson(dt: number, car: Model, ch: BasePart, state: any): CFrame
	local ride = car:GetAttribute("RideHeight") or DriveConfig.RideHeight
	local cf = ch.CFrame
	local eyeAt, rest = fpEye(state)
	local eye = cf:PointToWorldSpace(eyeAt - Vector3.new(0, ride, 0))
	if state.stick == true then
		-- loops and walls: ride with the car (smoothed), looking around its own up
		local target = cf.Rotation
		fpRot = if fpRot then fpRot:Lerp(target, 1 - math.exp(-dt * 22)) else target
		return CFrame.new(eye) * (fpRot :: CFrame) * CFrame.Angles(0, look.yaw, 0) * CFrame.Angles(rest + look.pitch, 0, 0)
	end
	if state.flipping == true then
		-- a FLIP turns the view over with the car, exactly (user 2026-10-26: "first person make the
		-- view match the flip too"); it ends where it started, so the level view picks up after
		return CFrame.new(eye) * cf.Rotation * CFrame.Angles(0, look.yaw, 0) * CFrame.Angles(rest + look.pitch, 0, 0)
	end
	fpRot = nil
	-- level horizon: heading only (no body roll), yaw about world up
	local lv = cf.LookVector
	local h = if math.abs(lv.Y) < 0.95 then lv else -cf.UpVector
	h = Vector3.new(h.X, 0, h.Z)
	h = if h.Magnitude > 1e-3 then h.Unit else Vector3.new(0, 0, -1)
	local slope = math.asin(math.clamp(lv.Y, -1, 1))
	fpPitch += (slope - fpPitch) * (1 - math.exp(-dt * 8))
	local yaw = math.atan2(-h.X, -h.Z) + look.yaw
	-- the road's slope pitches the view only as much as we look along it
	local pitch = fpPitch * math.cos(look.yaw) + rest + look.pitch
	local level = CFrame.new(eye) * CFrame.fromAxisAngle(Vector3.yAxis, yaw) * CFrame.Angles(pitch, 0, 0)
	-- a passenger: eased onto the car's own orientation in a flip and on Stick surfaces (follow)
	local follow = state.follow
	if follow and follow > 0.001 then
		return level:Lerp(CFrame.new(eye) * cf.Rotation * CFrame.Angles(0, look.yaw, 0) * CFrame.Angles(rest + look.pitch, 0, 0), follow)
	end
	return level
end

local activeCar: Model? = nil

local function render(dt: number)
	local mode = player:GetAttribute("ClientMode")
	local car: Model? = nil
	local passenger = false
	if mode == "Driving" then
		car = DriveController and DriveController.getCar()
	elseif mode == "OnFoot" then
		-- riding along in another player's car: this camera too (OnFootController leaves it alone)
		car = rideCar()
		passenger = car ~= nil
	end
	local ch = car and car.PrimaryPart
	if not car or not ch then
		if active then
			active = false
			activeCar = nil
			stopLook()
			cam3.fwd = nil
			fpRot = nil
			fpPitch = 0
		end
		return
	end
	local cam = workspace.CurrentCamera
	if not active or car ~= activeCar then
		active = true
		activeCar = car
		look.yaw, look.pitch = 0, 0
		cam3.up = Vector3.yAxis
		cam3.fwd = nil
		cam3.fov = zoom.Third
		cam3.roll = 0
		cam3.k = nil
		zoomShown = zoom.First
		rider.rot, rider.heading, rider.spinAt, rider.follow, rider.stick = nil, nil, -math.huge, 0, 0
		updateFilter()
	end
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	local state = if passenger then rideState(dt, car, ch) else DriveController.state()
	camMode = state.camera

	-- free look: right stick turns; released input springs back
	if look.stick.Magnitude > 0.15 then
		turn(look.stick.X * STICK_SPEED * dt, -look.stick.Y * STICK_SPEED * 0.6 * dt)
	end
	local holding = look.mouse or look.touch ~= nil or look.stick.Magnitude > 0.15
	if not holding and os.clock() - look.lastInput > RETURN_DELAY then
		local decay = math.exp(-RETURN_RATE * dt)
		look.yaw *= decay
		look.pitch *= decay
	end

	-- the race start (snapForward): straight ahead along the car, no ease from where the view was
	if snap.pending or os.clock() < snap.untilT then
		snap.pending = false
		look.yaw, look.pitch = 0, 0
		cam3.fwd = nil -- (the chase view: straight behind this frame's heading)
		cam3.k = nil -- (its distance: for this frame's speed)
		cam3.roll = 0
		if state.stick ~= true then
			cam3.up = Vector3.yAxis
		end
		fpRot = nil
		zoomShown = zoom.First
		local lv = ch.CFrame.LookVector
		fpPitch = math.asin(math.clamp(lv.Y, -1, 1))
		-- the car's own nose: on the grid it is held (anchored), DriveController doesn't step, and its heading is the one from
		-- before the teleport
		state = table.clone(state)
		state.heading = lv
		state.snap = true
	end

	local cf
	if camMode == "First" then
		cf = firstPerson(dt, car, ch, state)
		local vp = cam.ViewportSize
		local aspect = vp.X / math.max(1, vp.Y)
		-- 4:3 tablets may open up to 84 (the same side view as a phone); phones / PC keep 74
		local fov = math.clamp(math.deg(2 * math.atan(math.tan(math.rad(FP_HFOV / 2)) / aspect)), 56, 74 + 10 * aspectNarrow())
		zoomShown += (zoom.First - zoomShown) * math.clamp(dt * 10, 0, 1)
		cam.FieldOfView = fov + math.clamp(state.speed / 160, 0, 1) * 6 + zoomShown
	else
		fpRot = nil
		cf = thirdPerson(dt, car, ch, state)
		cam.FieldOfView = cam3.fov
	end
	cam.CFrame = cf
	cam.Focus = CFrame.new(ch.Position)
end

-- The race start (Controllers/RaceController, 2026-11-06): for `seconds` (and at least the next frame) the driving camera
-- faces straight ahead along the car: the free look back at the middle, the chase view straight behind the car with no ease
-- (heading, distance, FOV), first person level with the car. Only the race start calls it.
function CameraController.snapForward(seconds: number?)
	local s = math.clamp(tonumber(seconds) or 0, 0, 10)
	snap.untilT = math.max(snap.untilT, os.clock() + s)
	snap.pending = true
	snap.calls += 1
end

-- Studio tests: the zoom per view, the cockpit's eased one, a pinch running
function CameraController.zoomState()
	return { Third = zoom.Third, First = zoom.First, shown = zoomShown, pinch = pinch ~= nil, fingers = #fingers }
end

-- Studio tests (the MCP can't scroll a wheel or press R3): "wheel" with notches (+ = in), "r3"
function CameraController.debugZoom(kind: string, notches: number?)
	if kind == "wheel" then
		setZoom(camMode, zoom[camMode] - (notches or 1) * ZOOM[camMode].step)
	elseif kind == "r3" then
		cycleZoom(camMode)
	end
	return CameraController.zoomState()
end

-- Studio tests (the MCP can't drag the mouse or move a stick): the car the camera follows (a
-- passenger's is someone else's), the view, and a free-look turn in radians like a drag; roll =
-- the chase view's turn lean in degrees (+ = leaning left)
function CameraController.debugState(dYaw: number?, dPitch: number?)
	if dYaw or dPitch then
		turn(dYaw or 0, dPitch or 0)
	end
	return {
		active = active, car = if activeCar then activeCar.Name else nil, mode = camMode, yaw = look.yaw, pitch = look.pitch,
		follow = rider.follow, stick = rider.stick, spinning = os.clock() - rider.spinAt < SPIN_HOLD,
		roll = math.deg(cam3.roll),
		snapping = snap.pending or os.clock() < snap.untilT, snapLeft = math.max(0, snap.untilT - os.clock()), snapCalls = snap.calls,
	}
end

function CameraController:Init() end

function CameraController:Start()
	DriveController = require(script.Parent:WaitForChild("DriveController")) :: any

	UserInputService.InputBegan:Connect(function(input, processed)
		if not active or processed or player:GetAttribute("TalkActive") then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			look.mouse = true
			look.lastInput = os.clock()
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		elseif input.UserInputType == Enum.UserInputType.Touch then
			-- fingers on the open screen (not on a button): one looks around, a second makes a pinch
			table.insert(fingers, input)
			if #fingers == 2 and not pinch then
				local a, b = fingers[1], fingers[2]
				pinch = { a = a, b = b, d0 = (touchPos(a) - touchPos(b)).Magnitude, z0 = zoom[camMode] }
				look.touch = nil
				look.lastInput = os.clock()
			elseif not look.touch and not pinch then
				look.touch = input
				look.lastInput = os.clock()
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local p = input.Position
			look.stick = if p.Magnitude > 0.15 then Vector2.new(p.X, p.Y) else Vector2.zero
			return
		end
		if not active or player:GetAttribute("TalkActive") then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			-- wheel up = in (a narrower FOV); not over a scrolling panel
			if not processed then
				setZoom(camMode, zoom[camMode] - input.Position.Z * ZOOM[camMode].step)
			end
		elseif input.UserInputType == Enum.UserInputType.MouseMovement and look.mouse then
			turn(input.Delta.X * MOUSE_SENS, input.Delta.Y * MOUSE_SENS)
		elseif pinch and (input == pinch.a or input == pinch.b) then
			-- fingers apart = in
			setZoom(camMode, pinch.z0 - ((touchPos(pinch.a) - touchPos(pinch.b)).Magnitude - pinch.d0) * PINCH_DEG)
		elseif input == look.touch then
			turn(input.Delta.X * TOUCH_SENS, input.Delta.Y * TOUCH_SENS)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and look.mouse then
			look.mouse = false
			look.lastInput = os.clock()
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local i = table.find(fingers, input)
			if i then
				table.remove(fingers, i)
			end
			if pinch and (input == pinch.a or input == pinch.b) then
				pinch = nil
			end
			if input == look.touch then
				look.touch = nil
				look.lastInput = os.clock()
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			look.stick = Vector2.zero
		end
	end)
	UserInputService.WindowFocusReleased:Connect(stopLook)
	-- R3: tapped = the next zoom preset; held R3_HOLD = the car reset (DriveController, 2026-10-26)
	ContextActionService:BindActionAtPriority("RoadsterCameraZoom", function(_, state)
		if not active then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			r3Token += 1
			local token = r3Token
			r3 = { at = os.clock(), token = token }
			task.delay(R3_HOLD, function()
				if r3 and r3.token == token then
					r3 = nil
					pcall(DriveController.action, "Reset")
				end
			end)
		elseif state == Enum.UserInputState.End and r3 then
			r3 = nil
			cycleZoom(camMode)
		else
			r3 = nil
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 1, Enum.KeyCode.ButtonR3)
	-- the saved zoom, when the profile arrives (SettingsController sets the attributes)
	for mode, Z in ZOOM do
		adoptSaved(mode)
		player:GetAttributeChangedSignal(Z.attr):Connect(function()
			adoptSaved(mode)
		end)
	end

	task.spawn(function()
		while true do
			task.wait(3)
			if active then
				updateFilter()
			end
		end
	end)
	RunService:BindToRenderStep("RoadsterDriveCamera", Enum.RenderPriority.Camera.Value + 1, render)
end

return CameraController
