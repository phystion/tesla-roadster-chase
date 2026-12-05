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
--   DriverPose.riderPose(char, rider, rootAt)   the rider of an open body (BodyKits `rider`) on it
-- SEATS 2026-11-24 (user: "Yes, per-car seats"): a body's own seat (BodyKits.seat(body, passenger?), its row's `seat` entry) is
-- the optional last argument of rootIn, fitScale and accessoriesOutside; without one, or with a seat of a body without the entry
-- (custom = false), each does exactly what it did before. With a custom seat the head is fitted EXACTLY:
--   DriverPose.headTopAt(m, rootAt, R, passenger?, scale?)   the highest point of the seated head's box in rootAt's frame, the
--                                      head carried through the rig's joints in the seated pose (measure's m.headChain)

local DriverPose = {}

local rad = math.rad

-- SEATS 2026-11-24: these four are the Roadster's seat, held in ONE place (BodyKits.Seat.Driver: 18, (-1.3, 1.35, 0.75), 0.85, 3.83)
local SEAT0 = require(script.Parent:WaitForChild("BodyKits")).Seat.Driver
DriverPose.RECLINE = SEAT0.recline
DriverPose.HIP = SEAT0.hip
DriverPose.CUSHION_Y = SEAT0.cushion
DriverPose.ROOF_Y = SEAT0.roof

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
	-- SEATS 2026-11-24: the head as the joints carry it (for headTopAt): the joints from the root to the head, each { C0, name, C1 inverse },
	-- and the head's half size. Read from the joints' own frames, never from where the parts stand: a rig just made by
	-- CreateHumanoidModelFromDescription (a stand-in, a film's cast) has its UpperTorso and Head parts 0.05 / 0.09 under their joints until
	-- it is simulated (measured on the default R15 in cars2), which headUp above reads as it stands.
	if root and head then
		local chain = DriverPose.chainTo(char, head)
		if chain then
			m.headChain = chain
			m.headHalf = head.Size / 2
		end
	end
	return m
end

-- SEATS 2026-11-24: the rig's joints from its HumanoidRootPart to `part`, each { C0, joint name, C1 inverse } (Motor6Ds or the joint
-- upgrade's AnimationConstraints, their own frames); nil when `part` can't be reached that way.
function DriverPose.chainTo(char: Model, part: BasePart): { any }?
	local root = char:FindFirstChild("HumanoidRootPart")
	local up: { [Instance]: any } = {}
	for _, j in char:GetDescendants() do
		local p0, c0, p1, c1 = nil, CFrame.identity, nil, CFrame.identity
		if j:IsA("Motor6D") then
			p0, c0, p1, c1 = j.Part0, j.C0, j.Part1, j.C1
		elseif j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
			p0, c0, p1, c1 = j.Attachment0.Parent, j.Attachment0.CFrame, j.Attachment1.Parent, j.Attachment1.CFrame
		end
		if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") then
			up[p1] = { p0 = p0, c0 = c0, name = j.Name, c1i = c1:Inverse() }
		end
	end
	local chain, p = {}, part
	while p ~= root and up[p] and #chain < 8 do
		local u = up[p]
		table.insert(chain, 1, { u.c0, u.name, u.c1i })
		p = u.p0
	end
	return if root and p == root then chain else nil
end

-- SEATS 2026-11-24: where `part` stands with the root at `rootAt`, through its joints (chainTo) in `pose` (nil = upright).
function DriverPose.partAt(char: Model, part: BasePart, rootAt: CFrame, pose: { [string]: CFrame }?): CFrame?
	local chain = DriverPose.chainTo(char, part)
	if not chain then
		return nil
	end
	local cf = rootAt
	for _, j in chain do
		cf = cf * j[1] * (pose and pose[j[2]] or CFrame.identity) * j[3]
	end
	return cf
end

-- SEATS 2026-11-24: the highest point of the seated head's box, in the frame `rootAt` is given in, for a body measured `m` (m.headChain),
-- its root at `rootAt`, in the seated pose of recline R (degrees; passenger = the passenger's pose), the body scaled `scale` (nil = 1)
-- from its size when measured. nil when the rig's head can't be followed through its joints.
function DriverPose.headTopAt(m, rootAt: CFrame, R: number, passenger: boolean?, scale: number?): number?
	local chain = m.headChain
	if not chain then
		return nil
	end
	local k = scale or 1
	local pose = DriverPose.pose(m.r6, R, passenger)
	local cf = rootAt
	for _, j in chain do
		local c0, c1i = j[1], j[3]
		cf = cf * (CFrame.new(c0.Position * k) * c0.Rotation) * (pose[j[2]] or CFrame.identity) * (CFrame.new(c1i.Position * k) * c1i.Rotation)
	end
	local h = m.headHalf * k
	local top = -math.huge
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				top = math.max(top, cf:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)).Y)
			end
		end
	end
	return top
end

-- The root's CFrame in the car's ground frame for a driver measured `m` (scaled by `scale`):
-- the seat of the pants on the cushion under the hip point, the torso reclined with the seat.
-- SEATS 2026-11-24: `seat` = BodyKits.seat(body, passenger?): a custom one puts the hips on its own hip point / cushion, reclined
-- its own recline (a passenger's hip is its own, not a mirror); without one, or not custom, as before.
function DriverPose.rootIn(m, scale: number?, seat: any?): CFrame
	local k = scale or 1
	if seat and seat.custom then
		local hip = Vector3.new(seat.hip.X, seat.cushion + m.thighHalf * k, seat.hip.Z)
		return CFrame.new(hip) * CFrame.Angles(rad(seat.recline), 0, 0) * CFrame.new(0, m.hipDrop * k, 0)
	end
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
-- SEATS 2026-11-24: with a custom `seat` (BodyKits.seat) nothing may reach over its headTop either (the cabin's roof over the heads
-- is that body's, not the Roadster's canopy); without one, or not custom, as before.
function DriverPose.accessoriesOutside(char: Model, carFrame: CFrame, seat: any?): { [BasePart]: boolean }
	local C = DriverPose.CABIN
	local cap = if seat and seat.custom then seat.headTop else math.huge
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
						if math.abs(p.X) > C.x or p.Y < C.yMin or p.Y > DriverPose.roofAt(p.Z) or p.Y > cap or p.Z < C.zMin or p.Z > C.zMax then -- SEATS 2026-11-24: `or p.Y > cap`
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
-- SEATS 2026-11-24: with a custom `seat` (BodyKits.seat), the scale that puts the highest point of the head as it is drawn seated
-- (headTopAt) exactly on the seat's headTop when it would reach over it: rootIn keeps the cushion point fixed and scales everything
-- above it, so the head's top over the cushion is proportional to the scale; never under the seat's minScale (BodyKits.Seat.MinScale).
-- Without one, or not custom, as before.
function DriverPose.fitScale(m, seat: any?): number
	if seat and seat.custom then
		local top = DriverPose.headTopAt(m, DriverPose.rootIn(m, 1, seat), seat.recline, seat.passenger)
		if top == nil then
			-- a rig whose head can't be followed: the body's axis, as the Roadster's seat does
			top = seat.cushion + m.thighHalf + (m.hipDrop + m.headUp) * math.cos(rad(seat.recline))
		end
		if top <= seat.headTop then
			return 1
		end
		return math.clamp((seat.headTop - seat.cushion) / (top - seat.cushion), seat.minScale or 0.7, 1)
	end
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
	-- OFF since 2026-11-21 (user, after playing the arms: "ok for now remove all hands etc in first person model in
	-- live game", "set it to normal"): in first person my whole body is hidden again, as before 11-20, and the
	-- first-person eye is back where it was (CameraController FP_EYE). The yoke's snap and its shake stay.
	-- true = my arms on the yoke again (with CameraController's 11-21 eye: see its comment).
	Show = false,
	Response = 0.06, -- seconds for the yoke (and the hands on it) to reach a new steer, lock to lock: lower = sharper
	Steps = 0, -- 0 = the yoke follows the steer smoothly; n = it jumps between n fixed angles each side (chunkier)
	-- WHOLE ARMS IN VIEW (2026-11-21, user: "fix first person hands so its not just hands but your entire arm
	-- in view.", then "ok but the model shouldnt just be hands it looks weird"): the first-person eye moved
	-- back over the seat back and the view tilted down a little (CameraController FP_EYE / FP_REST_PITCH),
	-- so upper arms, forearms and hands come into the picture from its lower corners. From there the
	-- avatar's own arms (1 stud thick, a stud or two from the lens) covered up to 87 % of a phone screen;
	-- the coordinator chose arms drawn thinner on my own screen over arms that fill it. The fp-arms
	-- session's numbers, measured on the phone's frame (backups\2026-11-21-getup-radio-admin\tools\fp_arms_check.lua):
	Thin = 0.45, -- my arm parts' thickness in first person, x their own (length unchanged); 1 = the avatar's own
	Elbow = Vector3.new(1, -0.5, 0), -- the way the right elbow points with the yoke straight, car axes (out and a
	-- little down; left = -X)
}
DriverPose.YOKE = {
	max = rad(75), -- the yoke's turn at full steering lock (Visuals / VisualsV2 animate)
	grip = Vector3.new(0.43, -0.01, 0), -- right grip's centre in the yoke frame (Visuals buildYoke; left = -X)
}
-- the arm parts first person shows (R15, R6); every other part of my body stays hidden
DriverPose.ARM_PARTS = {
	RightUpperArm = true, RightLowerArm = true, RightHand = true,
	LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
	["Right Arm"] = true, ["Left Arm"] = true,
}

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
	Enabled = true, -- false = no shake at all
	Strength = 1, -- x every size below: the one number for "a little more" / "a little less"
	MinSpeed = 4, -- studs/s: slower = no shake (the Roadster is electric: nothing idles to shake it parked)
	FullSpeed = 160, -- studs/s where the road wobble reaches Road (it grows as the square root of the speed share)
	Road = 1.2, -- degrees: the road wobble at FullSpeed and above
	Boost = 0.6, -- degrees added while BOOST burns (DriveController.state().boostActive = the car's BoostActive)
	Air = 0.3, -- x the road wobble while the wheels are off the ground (the motor's buzz without the road)
	Kick = 3, -- degrees of a crash / hard-landing kick at an impact of KickFull, dying away over KickTime
	KickMin = 12, -- studs/s: smaller impacts give none (the sim's own Arcade impact, as PadRumbleController's)
	KickFull = 80, -- studs/s of impact for the whole Kick
	KickTime = 0.3, -- s: the kick's decay (to 1/e)
	Freq = { 6.5, 11 }, -- Hz: a road wobble and a finer buzz (under 15: a 30 fps frame still draws it smooth)
	Mix = 0.5, -- the buzz against the wobble
	Ease = 0.12, -- s: how fast the size follows speed / BOOST / the ground (to 1/e)
}
local SHAKE_NORM = 0.95 -- the two noise layers' sum peaks at ~1.04 (measured over 600 s): sizes are peaks

function DriverPose.newShake()
	return { size = 0, kick = 0, kickAt = -math.huge, seen = nil :: number? }
end

-- The shake's turn (radians) at os.clock time `t`, `dt` after the last call, for my car going `speed`
-- studs/s, BOOST on or not, airborne or not, and the sim's last impact (`impact` studs/s at `impactAt`,
-- Arcade a.impact / a.impactAt). `s` = DriverPose.newShake(), kept by the caller.
function DriverPose.shakeStep(s, t: number, dt: number, speed: number, boost: boolean, air: boolean, impact: number, impactAt: number?): number
	local S = DriverPose.Shake
	if not S.Enabled then
		return 0
	end
	local want = 0
	if speed > S.MinSpeed then
		local share = math.clamp((speed - S.MinSpeed) / (S.FullSpeed - S.MinSpeed), 0, 1)
		want = S.Road * math.sqrt(share) * (if air then S.Air else 1) + (if boost then S.Boost else 0)
	end
	s.size += (want - s.size) * (1 - math.exp(-math.max(dt, 0) / S.Ease))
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
-- G6 2026-11-28: the two-bone solve and a joint's frames, for Shared/GliderHold (the shop's copy's hands on a glider's lines / bar):
-- the very functions riderPose and armRig use, unchanged
DriverPose.solve = solve
DriverPose.jointFrames = jointFrames

-- My arms' geometry on the yoke whose unturned frame is `yokeFrame` in the car model at `carAt` (world):
-- per side the joints' frames read from the rig (any avatar size, Motor6Ds or AnimationConstraints), the
-- shoulder's pivot frame in the yoke frame, and the hand on its grip with the yoke straight, the elbow
-- turned toward Arms.Elbow. R = the seat's recline. nil when the rig has no arms.
-- SEATS 2026-11-24: `elbow` = the way the right elbow points instead of Arms.Elbow (a body's seat `elbow`: its driver holding the
-- yoke as everyone else sees them, DriverPoseController / the menu chase); nil = Arms.Elbow, as before.
function DriverPose.armRig(char: Model, R: number, carAt: CFrame, yokeFrame: CFrame, elbow: Vector3?)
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
				A:VectorToObjectSpace(yokeFrame:VectorToObjectSpace((elbow or DriverPose.Arms.Elbow) * mirror))) -- SEATS 2026-11-24: elbow or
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

-- The rider of an open body (2026-11-21, the Neon Rider bike; user: "Show the rider": your character sits on the bike in a riding pose,
-- centred on it, seen in third person). `rider` = its BodyKits row's (hip, lean, grip, foot). The server's seat stays where it is (the
-- Roadster's, 1.3 left of the centre line): the root joint carries the body from there onto the row's hip point, the torso leaned
-- forward `lean` degrees and the head level, and each limb is solved two-bone (solve) so the hand's grip point is on its grip and the
-- ankle on its peg, the hands straight on the forearms, the feet level. rootAt = the HumanoidRootPart in the car's ground frame.
-- -> { [joint name] = Transform }; nil for a rig without these joints (R6: it stays hidden as in a car).
local RIDER_POLE = { Shoulder = Vector3.new(1, -1, 0.5), Hip = Vector3.new(0.3, 0, -1) } -- the right elbow's / knee's way (car axes; left = -X)
function DriverPose.riderPose(char: Model, rider, rootAt: CFrame): { [string]: CFrame }?
	local lean = rad(rider.lean)
	local _, c0, lower, c1 = jointFrames(char, "Root")
	local _, c0w, upper, c1w = jointFrames(char, "Waist")
	local _, hipR = jointFrames(char, "RightHip")
	local _, hipL = jointFrames(char, "LeftHip")
	if not lower or not upper then
		return nil
	end
	-- the LowerTorso (its hips' midpoint on the hip point) and the UpperTorso, in the car's ground frame
	local LT = CFrame.new(rider.hip) * CFrame.Angles(-lean, 0, 0) * CFrame.new(-(hipR.Position + hipL.Position) / 2)
	local UT = LT * c0w * c1w:Inverse()
	local out = { Root = c0:Inverse() * rootAt:Inverse() * LT * c1, Waist = CFrame.identity, Neck = CFrame.Angles(lean, 0, 0) }
	for _, side in { "Right", "Left" } do
		local mirror = Vector3.new(if side == "Right" then 1 else -1, 1, 1)
		for _, limb in { { "Shoulder", "Elbow", "Wrist", UT, rider.grip, POSE.elbow }, { "Hip", "Knee", "Ankle", LT, rider.foot, POSE.knee } } do
			local _, c0a, _, c1a = jointFrames(char, side .. limb[1])
			local _, c0b, _, c1b = jointFrames(char, side .. limb[2])
			local _, c0c, last, c1c = jointFrames(char, side .. limb[3])
			if not last then
				return nil
			end
			local P = limb[4] * c0a -- the limb's pivot
			local toEnd = c1b:Inverse() * c0c -- the wrist / ankle pivot in the elbow / knee frame
			local g = last:FindFirstChild(side .. "GripAttachment")
			-- the point that goes on the target, in the elbow / knee frame: the hand's grip point, the ankle
			local seg = if limb[1] == "Shoulder" then toEnd * c1c:Inverse() * (if g then g.Position else Vector3.zero) else toEnd.Position
			local s = { S = Vector3.zero, M = c1a:Inverse() * c0b, Ts = CFrame.identity, pole = P:VectorToObjectSpace(RIDER_POLE[limb[1]] * mirror) }
			-- (2026-11-21, later: the pole is passed now. It was worked out and never given to solve, so the knees hung straight down
			-- through the bike's body; with it they point forward and out, the elbows out and down)
			local Ts, th = solve(s, seg, P:PointToObjectSpace(limb[5] * mirror), (s.M.Position.Magnitude + seg.Magnitude) * 0.995, rad(limb[6]), s.pole)
			out[side .. limb[1]] = Ts
			out[side .. limb[2]] = CFrame.Angles(th, 0, 0)
			out[side .. limb[3]] = if limb[1] == "Shoulder" then CFrame.identity
				else (P * Ts * s.M * CFrame.Angles(th, 0, 0) * toEnd).Rotation:Inverse() * c1c.Rotation
		end
	end
	return out
end

return DriverPose
