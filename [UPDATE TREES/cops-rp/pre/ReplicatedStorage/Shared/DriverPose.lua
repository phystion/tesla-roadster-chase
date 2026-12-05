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
		local j = char:FindFirstChild(name, true)
		if root and j and j:IsA("Motor6D") and j.Part0 and j.Part1 then
			m.hipDrop = -root.CFrame:PointToObjectSpace((j.Part0.CFrame * j.C0).Position).Y
			m.thighHalf = j.Part1.Size.Z / 2
			break
		elseif root and j and j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
			m.hipDrop = -root.CFrame:PointToObjectSpace(j.Attachment0.WorldPosition).Y
			local leg = j.Attachment1.Parent
			if leg and leg:IsA("BasePart") then
				m.thighHalf = leg.Size.Z / 2
			end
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

return DriverPose
