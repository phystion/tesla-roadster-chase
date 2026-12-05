--!nonstrict
-- DriverPose: the Roadster driver's seated pose, shared by DriverPoseController (every player
-- in a DriverSeat, in game) and Cinematic.MenuChase (the avatar clone at the wheel in the main
-- menu), so both look the same. Since 2026-10-21 (user: "player model in car looks really
-- strange but it needs to be a little lower without clipping under car or sides, and also more
-- upright too to look more normal"): an 18-degree seat (was a 32-degree racing recline with the
-- head tipped back to the sky), the head level and looking ahead, sitting on a cushion 0.2 lower,
-- thighs forward a little above level, legs out to the pedals, hands on the yoke grips.
--   DriverPose.RECLINE                 seat recline in degrees (VehicleService DriverSeat
--                                      "Recline", Visuals SEAT.recline)
--   DriverPose.HIP                     hip joint of a standard R15 driver in the car's ground
--                                      frame (wheels on y = 0, -Z forward; Visuals SEAT)
--   DriverPose.CUSHION_Y, ROOF_Y       cushion top under the hips / highest head top allowed
--   DriverPose.pose(r6, R, passenger?) { [Motor6D name] = Transform } for a seat reclined R
--                                      (passenger = the right seat: arms in the lap)
--   DriverPose.apply(char, R)          writes those Transforms into the character's joints
--   DriverPose.joints(char, R) / applyJoints(list)   the same, cached for every frame
--   DriverPose.measure(char)           upright sizes: { headUp, hipDrop, thighHalf, r6 }
--   DriverPose.rootIn(m, scale?)       the root's CFrame in the car's ground frame, seated
--                                      with the butt on the cushion
--   DriverPose.fitScale(m)             the scale that keeps the head under ROOF_Y (<= 1)
--   DriverPose.roofAt(z), CABIN         the cabin box under the glass roof (car ground frame)
--   DriverPose.accessoriesOutside(char, carFrame) -> { [Handle] = outside? }
--   DriverPose.Arms, YOKE                 the yoke's turn and how sharply it (and the hands on it) follows
--   DriverPose.follow(cur, target, dt)    the yoke's steer one frame on (Visuals / VisualsV2 animate)
--   DriverPose.ARM_PARTS                  the arm parts shown in first person
--   DriverPose.armRig(char, R, yokeAt) / armPose(rig, angle)   the first-person driver's arms on the
--                                      turning yoke (DriverPoseController)

local DriverPose = {}

local rad = math.rad

DriverPose.RECLINE = 18
DriverPose.HIP = Vector3.new(-1.3, 1.35, 0.75)
DriverPose.CUSHION_Y = 0.85
DriverPose.ROOF_Y = 3.83

-- Joint space. R = the seat's recline in degrees: the whole body already leans back by R, so
-- the limbs are set relative to it (the world angles below stay the same for any recline).
-- (Angles applies Z first: +Z swings a limb toward the character's right.)
-- Measured in game (default R15, joint-upgrade rig): +X on a hip swings the thigh forward, on
-- the neck tips the head back, on an ankle points the toes down. The head turns back down by R
-- so it stays level; the arms aim from the shoulders at the yoke grips; the knees and feet stay
-- clear of the dash and console and above the floor.
local POSE = {
	thigh = 102, -- thigh world angle from straight down (12 degrees above level)
	knee = -24, ankle = -26,
	arm = 82, armIn = 34, elbow = 12, -- arm world angle from down, inward swing, elbow bend
	r6Thigh = 100, r6Arm = 84,
	-- passenger: arms in the lap
	lapArm = 28, lapIn = 22, lapElbow = 46, r6LapArm = 26,
	-- first-person arms on the turning yoke (armPose): the share of the yoke's turn each hand turns
	-- with (the forearm takes the rest; locked to the grip a wrist twists ~100 degrees at full lock), and
	-- the most a shoulder slides toward the wheel when the arm can't reach its grip (the arms are almost
	-- straight with the yoke straight; the shoulders are out of the first-person view)
	handTurn = 0.5, shoulderReach = 0.4,
}
DriverPose.POSE = POSE
local function r15(R: number)
	return {
		RightHip = CFrame.Angles(rad(POSE.thigh - R), 0, rad(-2)),
		LeftHip = CFrame.Angles(rad(POSE.thigh - R), 0, rad(2)),
		RightKnee = CFrame.Angles(rad(POSE.knee), 0, 0),
		LeftKnee = CFrame.Angles(rad(POSE.knee), 0, 0),
		RightAnkle = CFrame.Angles(rad(POSE.ankle), 0, 0),
		LeftAnkle = CFrame.Angles(rad(POSE.ankle), 0, 0),
		RightShoulder = CFrame.Angles(rad(POSE.arm - R), 0, rad(-POSE.armIn)),
		LeftShoulder = CFrame.Angles(rad(POSE.arm - R), 0, rad(POSE.armIn)),
		RightElbow = CFrame.Angles(rad(POSE.elbow), 0, 0),
		LeftElbow = CFrame.Angles(rad(POSE.elbow), 0, 0),
		Neck = CFrame.Angles(rad(-R), 0, 0),
		Waist = CFrame.Angles(0, 0, 0),
	}
end
-- R6 limbs turn about their joint's Z axis (left side mirrored)
local function r6(R: number)
	return {
		["Right Hip"] = CFrame.Angles(0, 0, rad(POSE.r6Thigh - R)),
		["Left Hip"] = CFrame.Angles(0, 0, -rad(POSE.r6Thigh - R)),
		["Right Shoulder"] = CFrame.Angles(0, 0, rad(POSE.r6Arm - R)),
		["Left Shoulder"] = CFrame.Angles(0, 0, -rad(POSE.r6Arm - R)),
	}
end

-- The passenger (2026-10-21, user: "make it so a passenger can get in the car, only 1"): the same
-- seat, legs and head, but the arms rest in the lap instead of reaching for a yoke: upper arms a
-- little forward of the torso and in toward the thighs (away from the door), forearms along the
-- thighs.
local function passenger(isR6: boolean, R: number)
	local p = table.clone(if isR6 then r6(R) else r15(R))
	if isR6 then
		p["Right Shoulder"] = CFrame.Angles(0, 0, rad(POSE.r6LapArm))
		p["Left Shoulder"] = CFrame.Angles(0, 0, -rad(POSE.r6LapArm))
	else
		p.RightShoulder = CFrame.Angles(rad(POSE.lapArm), 0, rad(-POSE.lapIn))
		p.LeftShoulder = CFrame.Angles(rad(POSE.lapArm), 0, rad(POSE.lapIn))
		p.RightElbow = CFrame.Angles(rad(POSE.lapElbow), 0, 0)
		p.LeftElbow = CFrame.Angles(rad(POSE.lapElbow), 0, 0)
	end
	return p
end

-- Avatar joints are Motor6Ds, or AnimationConstraints on avatars with Roblox's avatar joint
-- upgrade (same names, same Transform meaning; the menu clone and live characters both).
local function isJoint(x: Instance): boolean
	return x:IsA("Motor6D") or x:IsA("AnimationConstraint")
end
DriverPose.isJoint = isJoint

local cache: { [string]: { [string]: CFrame } } = {}
-- isPassenger: the right-seat rider's pose (arms in the lap)
function DriverPose.pose(isR6: boolean, R: number, isPassenger: boolean?): { [string]: CFrame }
	local key = (if isR6 then "6:" else "15:") .. R .. (if isPassenger then "p" else "")
	local p = cache[key]
	if not p then
		p = if isPassenger then passenger(isR6, R) elseif isR6 then r6(R) else r15(R)
		cache[key] = p
	end
	return p
end

function DriverPose.apply(char: Model, R: number)
	local pose = DriverPose.pose(char:FindFirstChild("Torso") ~= nil, R)
	for _, m in char:GetDescendants() do
		if pose[m.Name] and isJoint(m) then
			(m :: any).Transform = pose[m.Name]
		end
	end
end

-- The pose's joints in `char` as { { Motor6D, Transform } }: cache it once, then
-- DriverPose.applyJoints(list) every frame (cheap; ScaleTo and the engine may reset Transforms).
function DriverPose.joints(char: Model, R: number): { { any } }
	local pose = DriverPose.pose(char:FindFirstChild("Torso") ~= nil, R)
	local list = {}
	for _, m in char:GetDescendants() do
		if pose[m.Name] and isJoint(m) then
			list[#list + 1] = { m, pose[m.Name] }
		end
	end
	return list
end

function DriverPose.applyJoints(list: { { any } })
	for _, j in list do
		if j[1].Parent then
			j[1].Transform = j[2]
		end
	end
end

-- A joint of `char` by name as its two parts and the frames it joins them by (Motor6D C0 / C1, or
-- an AnimationConstraint's attachments): Part1 = Part0 * c0 * Transform * c1:Inverse().
local function jointFrames(char: Model, name: string): (BasePart?, CFrame, BasePart?, CFrame)
	local j = char:FindFirstChild(name, true)
	if j and j:IsA("Motor6D") and j.Part0 and j.Part1 then
		return j.Part0, j.C0, j.Part1, j.C1
	elseif j and j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
		local p0, p1 = j.Attachment0.Parent, j.Attachment1.Parent
		if p0 and p0:IsA("BasePart") and p1 and p1:IsA("BasePart") then
			return p0, j.Attachment0.CFrame, p1, j.Attachment1.CFrame
		end
	end
	return nil, CFrame.identity, nil, CFrame.identity
end

-- Upright measurements from the rig's own joints (any avatar size): how far the head top is
-- above the root, the hip joint below it, and half the thigh's thickness.
function DriverPose.measure(char: Model)
	local root = char:FindFirstChild("HumanoidRootPart")
	local head = char:FindFirstChild("Head")
	local m = {
		r6 = char:FindFirstChild("Torso") ~= nil,
		headUp = 2.2,
		hipDrop = 0.45,
		thighHalf = 0.5,
	}
	if root and head then
		m.headUp = root.CFrame:PointToObjectSpace(head.Position).Y + head.Size.Y / 2
	end
	for _, name in { "RightHip", "Right Hip" } do
		local p0, c0, leg = jointFrames(char, name)
		if root and p0 and leg then
			m.hipDrop = -root.CFrame:PointToObjectSpace((p0.CFrame * c0).Position).Y
			m.thighHalf = leg.Size.Z / 2
			break
		end
	end
	return m
end

-- The root's CFrame in the car's ground frame for a driver measured `m` (scaled by `scale`):
-- the seat of the pants on the cushion under the hip point, the torso reclined with the seat.
function DriverPose.rootIn(m, scale: number?): CFrame
	local k = scale or 1
	local R = rad(DriverPose.RECLINE)
	local hip = Vector3.new(DriverPose.HIP.X, DriverPose.CUSHION_Y + m.thighHalf * k, DriverPose.HIP.Z)
	return CFrame.new(hip) * CFrame.Angles(R, 0, 0) * CFrame.new(0, m.hipDrop * k, 0)
end

-- The cabin under the glass roof in the car's ground frame: accessory handles that reach
-- outside it are hidden while seated (wings, big hats, capes, tails, oversized heads). The top
-- follows the canopy (RoadsterGeometry, lowest across the seats' width) less a margin.
DriverPose.CABIN = { x = 2.7, yMin = 0.75, zMin = -3.4, zMax = 3.9 }
local ROOF = { { -3.6, 3.05 }, { -3.0, 3.33 }, { -2.4, 3.55 }, { -1.8, 3.72 }, { -1.2, 3.84 }, { -0.5, 3.91 },
	{ 0.3, 3.94 }, { 1.0, 3.95 }, { 1.7, 3.92 }, { 2.4, 3.83 }, { 3.0, 3.7 }, { 3.6, 3.51 }, { 4.1, 3.32 } }
local ROOF_MARGIN = 0.05
function DriverPose.roofAt(z: number): number
	if z <= ROOF[1][1] then
		return ROOF[1][2] - ROOF_MARGIN
	end
	for i = 2, #ROOF do
		local a, b = ROOF[i - 1], ROOF[i]
		if z <= b[1] then
			return a[2] + (b[2] - a[2]) * (z - a[1]) / (b[1] - a[1]) - ROOF_MARGIN
		end
	end
	return ROOF[#ROOF][2] - ROOF_MARGIN
end

-- Accessory handles of `char` reaching outside the cabin (carFrame = the car's ground frame).
-- Layered clothing (a WrapLayer in the handle) wraps the body and never counts: its handle box
-- is the standing body's, not the seated shape. Corners are taken at 3/4 of the box, since a
-- mesh rarely fills its box's corners.
function DriverPose.accessoriesOutside(char: Model, carFrame: CFrame): { [BasePart]: boolean }
	local C = DriverPose.CABIN
	local out = {}
	for _, acc in char:GetChildren() do
		local h = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
		if h and h:IsA("BasePart") and not h:FindFirstChildOfClass("WrapLayer") then
			local cf, half = h.CFrame, h.Size * 0.375
			local outside = false
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local p = carFrame:PointToObjectSpace(cf:PointToWorldSpace(Vector3.new(sx * half.X, sy * half.Y, sz * half.Z)))
						if math.abs(p.X) > C.x or p.Y < C.yMin or p.Y > DriverPose.roofAt(p.Z) or p.Z < C.zMin or p.Z > C.zMax then
							outside = true
						end
					end
				end
			end
			out[h] = outside
		end
	end
	return out
end

-- The scale that keeps that driver's head top under ROOF_Y (1 when it already fits).
function DriverPose.fitScale(m): number
	local R = rad(DriverPose.RECLINE)
	local top = DriverPose.CUSHION_Y + m.thighHalf + (m.hipDrop + m.headUp) * math.cos(R)
	if top <= DriverPose.ROOF_Y then
		return 1
	end
	-- everything above the cushion shrinks with the avatar
	return math.clamp((DriverPose.ROOF_Y - DriverPose.CUSHION_Y) / (top - DriverPose.CUSHION_Y), 0.7, 1)
end

-- First-person arms on the turning yoke (2026-11-20, user: "in first person add the characters arms and
-- have animations adjust on left and right depending on the wheel turning. just jerkey arm animations so
-- make the arms sharp"). While I drive my own car in first person, my arms show and each hand holds its
-- grip of the yoke as it turns (DriverPoseController). "Sharp" = the yoke snaps to the steering with no
-- slow ease (it eased at 10/s, ~0.3 s, until then), and the hands go with it because they are solved
-- from the yoke's real angle each time it changes. Everyone else's body keeps the pose above.
DriverPose.Arms = {
	-- THE LOCAL COPY [ new modelsp-body.rbxl ONLY (2026-11-21; the main place has Show = false: user, "ok for now
	-- remove all hands etc in first person model in live game", "set it to normal and work in local file").
	-- MY BODY IN FIRST PERSON (user: "first person hands i still just see hands and not the entire arm and body of the
	-- player in first person, player should be able to see themselves and thier arms"): driving my own car in first
	-- person I see my whole arms on the yoke and, looking down, my lap and legs; only what would sit on the lens is
	-- hidden (DriverPose.firstPersonShown). The eye is DriverPose.FirstPerson's. Measured in a real client: from the
	-- driver's own eyes the yoke and hands are ~60 degrees below the horizon (out of every screen), and anything
	-- further back looks at the chest and shoulders from right above them, so the eye sits just behind the head with
	-- the head, the upper torso and the clothes round it hidden. The fp-arms session's numbers.
	Show = true, -- false = my whole body hidden in first person (as in the main place), with its own eye (CameraController)
	Response = 0.06, -- seconds for the yoke (and the hands on it) to reach a new steer, lock to lock: lower = sharper
	Steps = 0, -- 0 = the yoke follows the steer smoothly; n = it jumps between n fixed angles each side (chunkier)
	Thin = 1, -- my arm parts' thickness in first person, x their own (length unchanged); 1 = the avatar's own (11-21's
	-- thin arms, 0.45, read as "just hands": seen end-on they were slivers)
	HandMax = 30, -- degrees: my hands turn with the yoke up to this; past it the yoke turns on under them (followed all
	-- the way to the 75-degree lock, the far hand swung up over the middle in front of the lens and hid the road)
	Elbow = Vector3.new(0.8, -1, 0.3), -- the way the right elbow points with the yoke straight, car axes (out, down and a
	-- little back, so each forearm runs up to its hand in the picture; pointed out, (1, -0.5, 0), the upper arm hid the
	-- forearm and the hand looked cut off: user, "theres a clear gap the arms are weirdly not aligned with hands"; left = -X)
}
-- The driver's first-person eye while the body shows (CameraController; the passenger and Show = false keep its own
-- FP_EYE): car ground frame (wheels on y = 0, -Z forward), just behind the head and under the glass roof (3.95 there).
DriverPose.FirstPerson = {
	eye = Vector3.new(-1.3, 3.6, 1.0),
	pitch = -14, -- degrees the view rests down (the yoke, the hands and the road ahead in the picture on a phone)
	near = 0.35, -- studs: a shown part whose box comes this close to the eye is hidden too (the near plane is 0.1)
}
DriverPose.YOKE = {
	max = rad(75), -- the yoke's turn at full steering lock (Visuals / VisualsV2 animate)
	grip = Vector3.new(0.37, 0.22, 0), -- right grip's centre in the yoke frame (left = -X): (the local copy) on the yoke
	-- mesh's white upright handle, measured on screen in a real client (0.43, -0.01 = the side bar under it, where the
	-- hand hung beside the handle: user, "theres a clear gap the arms are weirdly not aligned with hands")
}
-- the arm parts (R15, R6): the ones turned onto the yoke and drawn Arms.Thin as thick
DriverPose.ARM_PARTS = {
	RightUpperArm = true, RightLowerArm = true, RightHand = true,
	LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
	["Right Arm"] = true, ["Left Arm"] = true,
}

-- What first person keeps hidden of my body (the rest shows): parts that sit at the lens.
local FP_HIDE_PARTS = { Head = true, UpperTorso = true, Torso = true } -- R15 / R6 (the eye is just behind the head)
-- accessories by type that sit on the head, neck or chest, round the lens: hats, hair, faces, necks, shoulders, fronts,
-- backs, and the layered clothes that wrap the upper body (a jacket's sleeves go with it: one mesh)
local FP_HIDE_ACC = {}
for _, n in { "Hat", "Hair", "Face", "Neck", "Shoulder", "Front", "Back", "Jacket", "Sweater", "Shirt", "TShirt" } do
	local ok, e = pcall(function()
		return (Enum.AccessoryType :: any)[n]
	end)
	if ok and e then
		FP_HIDE_ACC[e] = true
	end
end
-- My body's BaseParts and Decals that show in first person: { [Instance] = true }. Everything but the parts above, what
-- is in or on them (the face, the head's mesh), accessories of those types or welded to those parts.
function DriverPose.firstPersonShown(char: Model): { [Instance]: boolean }
	local shown = {}
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			local hide = false
			local p: Instance? = d
			while p and p ~= char do
				if p:IsA("Accessory") then
					local h = p:FindFirstChild("Handle")
					local w = h and (h:FindFirstChild("AccessoryWeld") or h:FindFirstChildWhichIsA("JointInstance"))
					local to = w and (w :: any).Part1
					hide = FP_HIDE_ACC[p.AccessoryType] == true or (to ~= nil and FP_HIDE_PARTS[to.Name] == true)
					break
				elseif p.Parent == char and FP_HIDE_PARTS[p.Name] then
					hide = true
					break
				end
				p = p.Parent
			end
			if not hide then
				shown[d] = true
			end
		end
	end
	return shown
end

-- The distance from `point` to the nearest point of `part`'s box.
function DriverPose.boxDistance(part: BasePart, point: Vector3): number
	local q = part.CFrame:PointToObjectSpace(point)
	local h = part.Size / 2
	local c = Vector3.new(math.clamp(q.X, -h.X, h.X), math.clamp(q.Y, -h.Y, h.Y), math.clamp(q.Z, -h.Z, h.Z))
	return (q - c).Magnitude
end

-- The yoke's steer `cur` one frame of `dt` on toward the input `target` (-1..1): straight at it, any step
-- reached within Arms.Response (no easing tail), on Arms.Steps fixed angles when set.
function DriverPose.follow(cur: number, target: number, dt: number): number
	local A = DriverPose.Arms
	if A.Steps > 0 then
		target = math.round(target * A.Steps) / A.Steps
	end
	if A.Response <= 0 then
		return target
	end
	local k = 2 * dt / A.Response
	return cur + math.clamp(target - cur, -k, k)
end

-- The yoke one frame on (Visuals / VisualsV2 animate): `turn` = its logical turn now (radians, negative =
-- clockwise as the driver sees it), `target` = the steer input -1..1, `shake` = the first-person shake on
-- top (radians, DriverPose.shakeStep; nil = none). -> the logical turn (what the lock and the steering
-- follow: the shake never feeds into them) and the turn to draw.
function DriverPose.yokeTurn(turn: number, target: number, dt: number, shake: number?): (number, number)
	local Y = DriverPose.YOKE
	local logical = -DriverPose.follow(-turn / Y.max, target, dt) * Y.max
	return logical, logical + (shake or 0)
end

-- STEERING-WHEEL SHAKE (2026-11-21, user: "for first person add a little shake on steering wheel"): in first
-- person, driving my own car, the yoke I hold trembles a little the way a wheel does on a moving car, and my
-- hands and arms go with it. Drawn on top of the yoke's real turn on my screen only (DriverPoseController ->
-- Visuals.setYokeShake); the steering, the lock, the camera and every other view are untouched. Smooth noise
-- (two layers of math.noise along slanted lines, so no regular beat), a function of time: the same at any
-- frame rate. The fp-arms session's numbers; the sizes are the shake's PEAK turn in degrees (its typical,
-- rms, size is ~0.3 of that).
DriverPose.Shake = {
	-- (THE LOCAL COPY, 2026-11-21, user: "make the shake for the wheel a little more extreme and just do it when at a fast
	-- speed so accelorating or at 65+"): no shake in ordinary slow driving; it shakes at 65 MPH or more on the speedometer
	-- (Config.MphPerStud), and at any speed while the car is really gaining speed (the gas down and the speed climbing
	-- AccelOn studs/s per second or more) or BOOST burns; about 1.5 x the first version's size. The crash kick as before.
	Enabled = true, -- false = no shake at all
	Strength = 1, -- x every size below: the one number for "a little more" / "a little less"
	OnMph = 65, -- MPH on the speedometer from which it shakes
	OffMph = 62, -- MPH under which it stops again (a little lower, so it does not flicker at 65)
	AccelOn = 15, -- studs/s per second of real speed gain (gas down) that counts as accelerating hard
	AccelTime = 0.25, -- s: the speed gain is measured over about this long (to 1/e)
	MinSpeed = 4, -- studs/s: the road wobble's size grows from here...
	FullSpeed = 160, -- ...as the square root of the speed share, to Road at this speed
	Road = 1.8, -- degrees: the road wobble at FullSpeed and above (1.2 before)
	Accel = 1.2, -- degrees: the least wobble while accelerating hard (at low speed the road wobble alone is small)
	Boost = 0.9, -- degrees added while BOOST burns (0.6 before)
	Air = 0.3, -- x the road wobble while the wheels are off the ground (the motor's buzz without the road)
	Kick = 3, -- degrees of a crash / hard-landing kick at an impact of KickFull, dying away over KickTime (any speed)
	KickMin = 12, -- studs/s: smaller impacts give none (the sim's own Arcade impact, as PadRumbleController's)
	KickFull = 80, -- studs/s of impact for the whole Kick
	KickTime = 0.3, -- s: the kick's decay (to 1/e)
	Freq = { 6.5, 11 }, -- Hz: a road wobble and a finer buzz (under 15: a 30 fps frame still draws it smooth)
	Mix = 0.5, -- the buzz against the wobble
	Ease = 0.12, -- s: how fast the shake comes in (to 1/e)
	EaseOut = 0.35, -- s: how fast it dies away when the car slows under OffMph / stops accelerating
}
local SHAKE_NORM = 0.95 -- the two noise layers' sum peaks at ~1.04 (measured over 600 s): sizes are peaks
local MPH_PER_STUD = 0.9 -- Config.MphPerStud (the HUD's speedometer)

function DriverPose.newShake()
	return { size = 0, kick = 0, kickAt = -math.huge, seen = nil :: number?, on = false, last = nil :: number?, accel = 0 }
end

-- The shake's turn (radians) at os.clock time `t`, `dt` after the last call, for my car going `speed` studs/s, BOOST on
-- or not, airborne or not, the gas `pedal` (0..1), and the sim's last impact (`impact` studs/s at `impactAt`, Arcade
-- a.impact / a.impactAt). `s` = DriverPose.newShake(), kept by the caller.
function DriverPose.shakeStep(s, t: number, dt: number, speed: number, boost: boolean, air: boolean, impact: number, impactAt: number?, pedal: number?): number
	local S = DriverPose.Shake
	if not S.Enabled then
		return 0
	end
	dt = math.max(dt, 0)
	-- the speed gain, eased (a frame's own difference is noisy)
	if s.last and dt > 0 then
		local gain = (speed - s.last) / dt
		s.accel += (gain - s.accel) * (1 - math.exp(-dt / S.AccelTime))
	end
	s.last = speed
	local mph = speed * MPH_PER_STUD
	s.on = if s.on then mph >= S.OffMph else mph >= S.OnMph
	local accelerating = (pedal or 0) > 0.5 and s.accel >= S.AccelOn and not air
	local want = 0
	if s.on or accelerating or boost then
		local share = math.clamp((speed - S.MinSpeed) / (S.FullSpeed - S.MinSpeed), 0, 1)
		local road = S.Road * math.sqrt(share)
		if accelerating then
			road = math.max(road, S.Accel)
		end
		want = road * (if air then S.Air else 1) + (if boost then S.Boost else 0)
	end
	s.size += (want - s.size) * (1 - math.exp(-dt / (if want > s.size then S.Ease else S.EaseOut)))
	if impactAt and impactAt ~= s.seen then
		s.seen = impactAt
		if impact > S.KickMin and t - impactAt < 0.5 then
			s.kick, s.kickAt = S.Kick * math.clamp(impact / S.KickFull, 0, 1), impactAt
		end
	end
	local size = S.Strength * (s.size + s.kick * math.exp(-math.max(t - s.kickAt, 0) / S.KickTime))
	if size < 1e-3 then
		return 0
	end
	local n = math.noise(t * S.Freq[1], 0.37 + t * 0.13, 0.71) + S.Mix * math.noise(t * S.Freq[2], 5.3 - t * 0.11, 2.9)
	return rad(size * n * SHAKE_NORM)
end

-- The shoulder's slide toward (+) or back from (-) the target `t` (shoulder frame) for an arm that
-- reaches `len`: what it can't reach, at most POSE.shoulderReach; `pushOnly` = never back.
local function reachShift(t: Vector3, len: number, pushOnly: boolean): Vector3
	local k = math.clamp(t.Magnitude - len, if pushOnly then 0 else -POSE.shoulderReach, POSE.shoulderReach)
	return t.Unit * k
end

-- The least turn after `ref` that swings the joint-frame point `p` onto the direction of `t`.
local function aim(ref: CFrame, p: Vector3, t: Vector3): CFrame
	local a, b = ref:VectorToWorldSpace(p).Unit, t.Unit
	local axis = a:Cross(b)
	local s = axis.Magnitude
	if s < 1e-6 then
		return ref
	end
	return CFrame.fromAxisAngle(axis / s, math.atan2(s, a:Dot(b))) * ref
end

-- The elbow hinge angle (about its own X axis, the pose's elbow bend) that puts the forearm point `f`
-- (elbow frame) `d` from the shoulder, the root nearest `near`. M = the elbow's frame in the shoulder's.
local function hinge(M: CFrame, f: Vector3, d: number, near: number): number
	local u = M.Position
	local a = M:VectorToObjectSpace(u)
	-- |u + Q rotX(th) f|^2 = d^2  ->  A cos th + B sin th = want
	local A = a.Y * f.Y + a.Z * f.Z
	local B = a.Z * f.Y - a.Y * f.Z
	local want = (d * d - u:Dot(u) - f:Dot(f)) / 2 - a.X * f.X
	local phi = math.atan2(B, A)
	local w = math.acos(math.clamp(want / math.max(math.sqrt(A * A + B * B), 1e-6), -1, 1))
	local best, bestOff = phi + w, math.huge
	for _, th in { phi + w, phi - w } do
		local off = math.abs((th - near + math.pi) % (2 * math.pi) - math.pi)
		if off < bestOff then
			best, bestOff = near + (th - near + math.pi) % (2 * math.pi) - math.pi, off
		end
	end
	return best
end

-- One R15 arm on the target `t` (shoulder frame): the shoulder slid toward `t` if the arm can't reach it,
-- the elbow bent to reach (`seg` = the forearm's end in the elbow frame, the root nearest `near`), the arm
-- swung onto `t` by the least turn after s.Ts, and, given a `pole` (shoulder frame), turned about the line
-- to `t` so the elbow points along it (the hand stays on `t`). -> shoulder Transform, elbow angle.
local function solve(s, seg: Vector3, t: Vector3, len: number, near: number, pole: Vector3?): (CFrame, number)
	local shift = reachShift(t, len, true)
	local d = t - shift
	local th = hinge(s.M, seg, d.Magnitude, near)
	local rot = aim(s.Ts, s.M * (CFrame.Angles(th, 0, 0) * seg), d)
	if pole then
		local n = d.Unit
		local e = rot:VectorToWorldSpace(s.M.Position)
		local e1, p1 = e - n * n:Dot(e), pole - n * n:Dot(pole)
		if e1.Magnitude > 1e-4 and p1.Magnitude > 1e-4 then
			rot = CFrame.fromAxisAngle(n, math.atan2(n:Dot(e1:Cross(p1)), e1:Dot(p1))) * rot
		end
	end
	return CFrame.new(shift) * rot, th
end

-- My arms' geometry on the yoke whose unturned frame is `yokeFrame` in the car model at `carAt` (world):
-- per side the joints' frames read from the rig (any avatar size, Motor6Ds or AnimationConstraints), the
-- shoulder's pivot frame in the yoke frame, and the hand on its grip with the yoke straight, the elbow
-- turned toward Arms.Elbow. R = the seat's recline. nil when the rig has no arms.
function DriverPose.armRig(char: Model, R: number, carAt: CFrame, yokeFrame: CFrame)
	local r6 = char:FindFirstChild("Torso") ~= nil
	local base = DriverPose.pose(r6, R)
	local rig = { r6 = r6, sides = {}, out = table.clone(base) }
	local yokeAt = carAt * yokeFrame
	for _, side in { "Right", "Left" } do
		local mirror = Vector3.new(if side == "Right" then 1 else -1, 1, 1)
		local grip0 = DriverPose.YOKE.grip * mirror
		local sName = if r6 then side .. " Shoulder" else side .. "Shoulder"
		local torso, c0s, arm, c1s = jointFrames(char, sName)
		if not torso or not arm then
			return nil
		end
		local A = yokeAt:ToObjectSpace(torso.CFrame * c0s) -- the shoulder pivot's frame in the yoke frame
		local s = { shoulder = sName, A = A, Ts = base[sName] }
		if r6 then
			local g = arm:FindFirstChild(side .. "GripAttachment")
			s.p = c1s:Inverse() * (if g and g:IsA("Attachment") then g.Position else Vector3.zero)
			s.gp0 = grip0
		else
			local _, c0e, lower, c1e = jointFrames(char, side .. "Elbow")
			local _, c0w, hand, c1w = jointFrames(char, side .. "Wrist")
			if not lower or not hand then
				return nil
			end
			local g = hand:FindFirstChild(side .. "GripAttachment")
			local toWrist = c1e:Inverse() * c0w
			s.elbow, s.wrist = side .. "Elbow", side .. "Wrist"
			s.M, s.c1e, s.c0w, s.c1w = c1s:Inverse() * c0e, c1e, c0w, c1w
			s.v = toWrist.Position -- the wrist pivot in the elbow's frame
			local gHand = if g and g:IsA("Attachment") then g.Position else Vector3.zero
			local f = toWrist * c1w:Inverse() * gHand
			s.reach = (s.M.Position.Magnitude + s.v.Magnitude) * 0.995 -- shoulder to wrist, all but straight
			-- the yoke straight: the grip point on the grip, the hand carried by the forearm, the elbow turned
			-- toward Arms.Elbow (car axes into the shoulder's frame); the turns after this are the least ones
			local Ts, th = solve(s, f, A:PointToObjectSpace(grip0), (s.M.Position.Magnitude + f.Magnitude) * 0.995, rad(POSE.elbow),
				A:VectorToObjectSpace(yokeFrame:VectorToObjectSpace(DriverPose.Arms.Elbow * mirror)))
			s.Ts, s.th = Ts.Rotation, th
			s.H0 = A * Ts * s.M * CFrame.Angles(th, 0, 0) * toWrist * c1w:Inverse() -- the hand, yoke frame
			s.gp0 = s.H0 * gHand -- its grip point (on the grip unless out of reach)
		end
		rig.sides[side] = s
	end
	return rig
end

-- The driving pose with the arms on the yoke turned by `angle` (radians about its axis, Visuals' sign:
-- negative = clockwise as the driver sees it). Each grip point is carried round the yoke's axis. R15: the
-- hand turns POSE.handTurn of the yoke's turn about its grip point, the wrist pivot is solved two-bone
-- (solve) and the wrist turns the hand; R6: each rigid arm swung to point its grip at the grip, the
-- shoulder sliding to make up the length (reachShift). Returns rig.out, written in place (one table per rig).
function DriverPose.armPose(rig, angle: number): { [string]: CFrame }
	local cap = rad(DriverPose.Arms.HandMax or 90)
	angle = math.clamp(angle, -cap, cap)
	local turn = CFrame.Angles(0, 0, angle)
	for _, s in rig.sides do
		local gp = turn * s.gp0
		local t = s.A:PointToObjectSpace(gp)
		if rig.r6 then
			local shift = reachShift(t, s.p.Magnitude, false)
			rig.out[s.shoulder] = CFrame.new(shift) * aim(s.Ts, s.p, t - shift)
		else
			local H = CFrame.new(gp) * CFrame.Angles(0, 0, angle * POSE.handTurn) * CFrame.new(-s.gp0) * s.H0
			local Ts, th = solve(s, s.v, s.A:PointToObjectSpace((H * s.c1w).Position), s.reach, s.th)
			local Te = CFrame.Angles(th, 0, 0)
			local lower = s.A * Ts * s.M * Te * s.c1e:Inverse()
			rig.out[s.shoulder] = Ts
			rig.out[s.elbow] = Te
			rig.out[s.wrist] = ((lower * s.c0w):Inverse() * H * s.c1w).Rotation
		end
	end
	return rig.out
end

return DriverPose
