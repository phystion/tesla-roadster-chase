--!strict
--[[
	PedGetUp (2026-11-21, user: "add a getting up animation for the npc's with them pushing off ground with hands"): a thrown
	pedestrian gets up by itself, played by code (nothing uploaded): every frame the root's CFrame and each Motor6D's
	Transform. Pure functions on a body (its model's joints) and numbers (PedConfig.Hit.GetUp): no state of the controller's,
	so tools\ped_draw_check.lua can run it on a body of its own.

	The move, in the frame of the ground where it lies (G: on the ground under the spot it will stand on, its look = the way
	its body lies, feet to head):
	  (a) Roll    from the pose the ragdoll lay in (the first frame is exactly that pose) it settles onto its front, face
	              down, along the line it lay in; its hands come to the ground beside its chest. A body on its back or side
	              rolls over by its side (a key on its side, arms in front) and takes RollOver s instead of Roll.
	  (b) Push    both hands flat on the ground push: the arms straighten, the chest comes up, the hips stay down. The hands
	              stay exactly where they were planted (two-bone arm IK onto fixed ground points every frame).
	  (c) Stand   the hips go back over the knees (the knees slide along the ground under it, the hands still down), the
	              right foot steps forward to its standing spot (the hands leave the ground), it stands up over that foot
	              (the foot planted), the left foot comes up beside it, and it turns to face its route (r.dir) as it does.
	  It ends in exactly the rest pose: every Transform identity, the root at `to`.
	The body is on the ground throughout: in (a) its lowest part on it, in (b) / (c) the keys' own heights, lifted if anything
	would go under, and from the turn on its standing leg carries it. No part goes under the ground (the hands, knees, feet,
	head included).

	API
	  PedGetUp.joints(model) -> { [name]: Motor6D }        a body's joints (CineRig made every one a Motor6D)
	  PedGetUp.capture(joints) -> { [name]: CFrame }       each joint's present pose from where its two parts are
	                                                       (Transform = C0^-1 * Part0^-1 * Part1 * C1): the ragdoll's pose
	  PedGetUp.hold(joints, pose?)                         every Transform = pose[name] (nil: identity)
	  PedGetUp.rest(joints)                                every Transform identity
	  PedGetUp.rig(model, joints) -> rig                   the body's measures and its own keys (once per body)
	  PedGetUp.start(rig, rootCF, pose, ground, to) -> plan    the move from the root's present CFrame and the captured pose
	                                                       to `to` (upright on the ground at height `ground`); plan.time s
	  PedGetUp.frame(plan, t) -> (CFrame, { [name]: CFrame })  the root and every joint's Transform t s in (a table of the
	                                                       plan's, rewritten every call)
	  PedGetUp.apply(plan, t, root, joints)                writes them
	  PedGetUp.world(rig, rootCF, pose) -> { [part]: CFrame }  every body part by forward kinematics (tests)
]]

local PedConfig = require(script.Parent:WaitForChild("PedConfig"))

local PedGetUp = {}

local G = PedConfig.Hit.GetUp
local V3, CF = Vector3.new, CFrame.new
local ID = CFrame.identity
local rad, sqrt, sin, acos, atan2, abs, max = math.rad, math.sqrt, math.sin, math.acos, math.atan2, math.abs, math.max
local PI = math.pi

-- The body the keys were made on (IntroCast's Robloxian 2.0 at x1.3): its root's height over its soles. Every distance in
-- the keys below is in its studs and scaled by the body's own stand / DESIGN_STAND.
local DESIGN_STAND = 4.114

-- The R15 joints, parents first, and the parts they move
local ORDER = {
	{ "Root", "HumanoidRootPart", "LowerTorso" },
	{ "Waist", "LowerTorso", "UpperTorso" },
	{ "Neck", "UpperTorso", "Head" },
	{ "RightShoulder", "UpperTorso", "RightUpperArm" },
	{ "RightElbow", "RightUpperArm", "RightLowerArm" },
	{ "RightWrist", "RightLowerArm", "RightHand" },
	{ "LeftShoulder", "UpperTorso", "LeftUpperArm" },
	{ "LeftElbow", "LeftUpperArm", "LeftLowerArm" },
	{ "LeftWrist", "LeftLowerArm", "LeftHand" },
	{ "RightHip", "LowerTorso", "RightUpperLeg" },
	{ "RightKnee", "RightUpperLeg", "RightLowerLeg" },
	{ "RightAnkle", "RightLowerLeg", "RightFoot" },
	{ "LeftHip", "LowerTorso", "LeftUpperLeg" },
	{ "LeftKnee", "LeftUpperLeg", "LeftLowerLeg" },
	{ "LeftAnkle", "LeftLowerLeg", "LeftFoot" },
}
local NJ = #ORDER
-- the two-bone limbs: top, middle (a hinge about its X), end, the part the top hangs from, the hinge's range (radians)
local LIMBS = {
	RightArm = { "RightShoulder", "RightElbow", "RightWrist", "UpperTorso", 0, rad(150) },
	LeftArm = { "LeftShoulder", "LeftElbow", "LeftWrist", "UpperTorso", 0, rad(150) },
	RightLeg = { "RightHip", "RightKnee", "RightAnkle", "LowerTorso", rad(-150), 0 },
	LeftLeg = { "LeftHip", "LeftKnee", "LeftAnkle", "LowerTorso", rad(-150), 0 },
}
local LIMB_PARTS = {
	RightArm = { RightUpperArm = true, RightLowerArm = true, RightHand = true },
	LeftArm = { LeftUpperArm = true, LeftLowerArm = true, LeftHand = true },
	RightLeg = { RightUpperLeg = true, RightLowerLeg = true, RightFoot = true },
	LeftLeg = { LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true },
}

-- The keys (2026-11-21, mine): joint angles in degrees (CFrame.Angles X, Y, Z order) for the right side; a left joint is its
-- right one mirrored (Y and Z turned round) unless the key names it. pitch = the root's lean (-90 = lying face down along
-- the ground, 0 = upright). Each key's place on the ground is worked out from the body (place()), the arms and the
-- stepping leg by IK.
local KEYS: { [string]: any } = {
	-- face down, chest on the ground, head up, legs straight back, feet pointed
	prone = { pitch = -88, Waist = { 10 }, Neck = { 30 }, Hip = { -2, 0, 4 }, Ankle = { -80 }, Shoulder = { 0, 0, 25 }, Elbow = { 110 } },
	-- the push: chest up, hips down, the arms straightening onto the planted hands
	push = { pitch = -70, Waist = { 30 }, Neck = { 0 }, Hip = { -22, 0, 4 }, Ankle = { -70 } },
	-- on the knees: hips back over them, toes tucked under, shoulders over the hands, looking ahead
	kneel = { pitch = -75, Waist = { 5 }, Neck = { 55 }, Hip = { 80, 0, 3 }, Knee = { -120 }, Ankle = { 10 } },
	-- the step: the right foot forward on its standing spot, the left knee still down, the hands off the ground
	step = {
		pitch = -50, Waist = { 5 }, Neck = { 30 },
		RightHip = { 100, 0, 6 }, RightKnee = { -110 }, RightAnkle = { 10 },
		LeftHip = { 30, 0, -3 }, LeftKnee = { -120 }, LeftAnkle = { 10 },
		Shoulder = { 40, 0, 10 }, Elbow = { 25 }, Wrist = { -20 },
	},
	-- rising over the right foot, the left knee off the ground
	rise = {
		pitch = -22, Waist = { -5 }, Neck = { 8 },
		RightHip = { 60, 0, 3 }, RightKnee = { -60 }, LeftHip = { 0, 0, -2 }, LeftKnee = { -100 }, LeftAnkle = { -30 },
		Shoulder = { 15, 0, 8 }, Elbow = { 25 },
	},
	-- (a) rolling over: on its side, the arm underneath bent in front of its chest, the arm on top reaching forward, the
	-- top leg bent forward (bottom = the side it lies on)
	side = { BottomShoulder = { 60, 0, -10 }, BottomElbow = { 100 }, TopShoulder = { 50, 0, -10 }, TopElbow = { 70 }, TopHip = { 40, 0, 0 }, TopKnee = { -50 }, Neck = { 10 } },
}
-- where things go, in the design body's studs (scaled): the prone hips' distance behind the spot it stands up on; each hand
-- this far out from its shoulder and this far back toward the feet; the kneeling shoulders this far behind the hands'
-- wrists; the step's hips behind the spot; the rise's root height and its distance behind
local PLACE = { proneZ = 0.6, handOut = 0.7, handBack = 0.55, kneelOver = 0.1, stepZ = 0.7, riseY = 3.0, riseZ = 0.45 }
local SWING = { step = 0.8, left = 0.6, hand = 0.6 } -- studs a swinging foot / hand lifts at the middle of its way

---------------------------------------------------------------------------------------------------------------------
-- Small maths
---------------------------------------------------------------------------------------------------------------------

local function smooth(x: number): number
	x = if x < 0 then 0 elseif x > 1 then 1 else x
	return x * x * (3 - 2 * x)
end

-- 0 before a0, up to 1 by a1, 1 until b0, down to 0 by b1
local function ramp(t: number, a0: number, a1: number, b0: number, b1: number): number
	if t < a0 or t > b1 then
		return 0
	elseif t < a1 then
		return if a1 > a0 then smooth((t - a0) / (a1 - a0)) else 1
	elseif t > b0 then
		return if b1 > b0 then 1 - smooth((t - b0) / (b1 - b0)) else 0
	end
	return 1
end

local function angles(d: { number }?, mirror: boolean?): CFrame
	if not d then
		return ID
	end
	local x, y, z = d[1] or 0, d[2] or 0, d[3] or 0
	if mirror then
		y, z = -y, -z
	end
	return CFrame.Angles(rad(x), rad(y), rad(z))
end

-- a rotation as a quaternion { x, y, z, w }
local function quat(c: CFrame): { number }
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = c:GetComponents()
	local tr = r00 + r11 + r22
	local x, y, z, w
	if tr > 0 then
		local s = sqrt(tr + 1) * 2
		w, x, y, z = 0.25 * s, (r21 - r12) / s, (r02 - r20) / s, (r10 - r01) / s
	elseif r00 > r11 and r00 > r22 then
		local s = sqrt(1 + r00 - r11 - r22) * 2
		w, x, y, z = (r21 - r12) / s, 0.25 * s, (r01 + r10) / s, (r02 + r20) / s
	elseif r11 > r22 then
		local s = sqrt(1 + r11 - r00 - r22) * 2
		w, x, y, z = (r02 - r20) / s, (r01 + r10) / s, 0.25 * s, (r12 + r21) / s
	else
		local s = sqrt(1 + r22 - r00 - r11) * 2
		w, x, y, z = (r10 - r01) / s, (r02 + r20) / s, (r12 + r21) / s, 0.25 * s
	end
	return { x, y, z, w }
end

local function qcf(x: number, y: number, z: number, w: number): CFrame
	local n = sqrt(x * x + y * y + z * z + w * w)
	if n < 1e-9 then
		return ID
	end
	return CF(0, 0, 0, x / n, y / n, z / n, w / n)
end

-- the hinge angle of a joint turning about its X
local function hingeAngle(c: CFrame): number
	local _, _, _, _, _, _, _, r11, _, _, r21 = c:GetComponents()
	return atan2(r21, r11)
end

local function wrapNear(a: number, near: number): number
	return (a - near + PI) % (2 * PI) - PI + near
end

---------------------------------------------------------------------------------------------------------------------
-- The body
---------------------------------------------------------------------------------------------------------------------

function PedGetUp.joints(model: Model): { [string]: Motor6D }
	local out = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			out[d.Name] = d
		end
	end
	return out
end

function PedGetUp.capture(joints: { [string]: Motor6D }): { [string]: CFrame }
	local out = {}
	for name, j in joints do
		local p0, p1 = j.Part0, j.Part1
		out[name] = if p0 and p1 then j.C0:Inverse() * p0.CFrame:Inverse() * p1.CFrame * j.C1 else j.Transform
	end
	return out
end

function PedGetUp.hold(joints: { [string]: Motor6D }, pose: { [string]: CFrame }?)
	for name, j in joints do
		j.Transform = if pose then pose[name] or ID else ID
	end
end

function PedGetUp.rest(joints: { [string]: Motor6D })
	PedGetUp.hold(joints, nil)
end

-- every body part's CFrame for a root CFrame and a pose (in the space the root is given in)
local function fk(rig: any, root: CFrame, pose: { [string]: CFrame }, out: { [string]: CFrame }): { [string]: CFrame }
	out.HumanoidRootPart = root
	for i = 1, NJ do
		local o = ORDER[i]
		local j = rig.j[i]
		if j then
			out[o[3]] = out[o[2]] * j.c0 * (pose[o[1]] or ID) * j.c1i
		end
	end
	return out
end

-- the lowest corner of the body parts (all of them, or those not in `skip`) over y = 0
local function lowest(rig: any, W: { [string]: CFrame }, skip: { [string]: boolean }?): number
	local best = math.huge
	for _, p in rig.parts do
		if not (skip and skip[p.name]) then
			local c = W[p.name]
			if c then
				local h = p.half
				local rv, uv, lv = c.RightVector, c.UpVector, c.LookVector
				local y = c.Y - (h.X * abs(rv.Y) + h.Y * abs(uv.Y) + h.Z * abs(lv.Y))
				if y < best then
					best = y
				end
			end
		end
	end
	return best
end

---------------------------------------------------------------------------------------------------------------------
-- IK (DriverPose's hinge / aim, made general: the middle joint a hinge about its X)
---------------------------------------------------------------------------------------------------------------------

-- the hinge angle that puts the end pivot `f` (middle frame) `d` from the top pivot; M = the middle frame in the top's.
-- Of the two, the one in [lo, hi] nearest `near`.
local function hinge(M: CFrame, f: Vector3, d: number, near: number, lo: number, hi: number): number
	local u = M.Position
	local a = M:VectorToObjectSpace(u)
	local A = a.Y * f.Y + a.Z * f.Z
	local B = a.Z * f.Y - a.Y * f.Z
	local want = (d * d - u:Dot(u) - f:Dot(f)) / 2 - a.X * f.X
	local phi = atan2(B, A)
	local w = acos(math.clamp(want / max(sqrt(A * A + B * B), 1e-6), -1, 1))
	local best, bestOff = near, math.huge
	for _, th in { phi + w, phi - w } do
		th = wrapNear(th, near)
		local c = math.clamp(th, lo, hi)
		local off = abs(c - near) + 10 * abs(c - th) -- (one outside the range only if both are)
		if off < bestOff then
			best, bestOff = c, off
		end
	end
	return best
end

-- the least turn after `ref` that swings the point `q` (in the turned frame) onto the direction of `t`
local function aim(ref: CFrame, q: Vector3, t: Vector3): CFrame
	local a, b = ref:VectorToWorldSpace(q).Unit, t.Unit
	local axis = a:Cross(b)
	local s = axis.Magnitude
	if s < 1e-9 then
		return ref
	end
	return CFrame.fromAxisAngle(axis / s, atan2(s, a:Dot(b))) * ref
end

-- a limb's three joints so its end part sits at `target` (G space); `pose` gives the swivel (its top joint) and the hinge's
-- side; written into `out`
local function solveLimb(rig: any, W: { [string]: CFrame }, pose: { [string]: CFrame }, limb: string, target: CFrame, out: { [string]: CFrame })
	local L = LIMBS[limb]
	local top, mid, endj, parent, lo, hi = L[1], L[2], L[3], L[4], L[5], L[6]
	local jt, jm, je = rig.byName[top], rig.byName[mid], rig.byName[endj]
	local S = W[parent] * jt.c0
	local t = S:PointToObjectSpace((target * je.c1).Position)
	local M = jt.c1i * jm.c0
	local f = (jm.c1i * je.c0).Position
	local th = hinge(M, f, t.Magnitude, hingeAngle(pose[mid] or ID), lo, hi)
	local Tm = CFrame.Angles(th, 0, 0)
	local Tt = aim((pose[top] or ID).Rotation, M * (Tm * f), t)
	local E = S * Tt * jt.c1i * jm.c0 * Tm * jm.c1i * je.c0
	out[top], out[mid], out[endj] = Tt, Tm, (E:Inverse() * target * je.c1).Rotation
end

-- kneeling: the thigh so its knee is on the ground at height yk, at `want`'s sideways place, behind (or under) the hip
-- (the leg's own plane: no sideways swing when the thigh stands upright); then the knee's angle that lays the shin back
-- along the ground (its ankle pivot at height ya)
local function kneel(rig: any, W: { [string]: CFrame }, pose: { [string]: CFrame }, limb: string, want: Vector3, yk: number, ya: number, out: { [string]: CFrame })
	local L = LIMBS[limb]
	local top, mid, endj, parent, lo, hi = L[1], L[2], L[3], L[4], L[5], L[6]
	local jt, jm, je = rig.byName[top], rig.byName[mid], rig.byName[endj]
	local S = W[parent] * jt.c0
	local H = S.Position
	local q = (jt.c1i * jm.c0).Position
	local len = q.Magnitude
	local dx, dy = want.X - H.X, yk - H.Y
	local back = sqrt(max(0, len * len - dx * dx - dy * dy))
	local Tt = aim((pose[top] or ID).Rotation, q, S:PointToObjectSpace(V3(want.X, yk, H.Z + back)))
	out[top] = Tt
	local K = S * Tt * jt.c1i * jm.c0
	local f = (jm.c1i * je.c0).Position
	local R = K.Rotation
	-- y(th) = K.Y + (R * rotX(th) * f).Y = K.Y + R.Y.x f.x + (R.Y.y f.y + R.Y.z f.z) cos + (R.Y.z f.y - R.Y.y f.z) sin
	local _, _, _, _, _, _, r10, r11, r12 = R:GetComponents()
	local A = r11 * f.Y + r12 * f.Z
	local B = r12 * f.Y - r11 * f.Z
	local wantY = ya - K.Y - r10 * f.X
	local phi = atan2(B, A)
	local w = acos(math.clamp(wantY / max(sqrt(A * A + B * B), 1e-6), -1, 1))
	local near = hingeAngle(pose[mid] or ID)
	local best, bz = near, -math.huge
	for _, th in { phi + w, phi - w } do
		local c = math.clamp(wrapNear(th, near), lo, hi)
		local z = (K * (CFrame.Angles(c, 0, 0) * f)).Z -- (the shin lies back: its ankle the furthest behind)
		if z > bz then
			best, bz = c, z
		end
	end
	out[mid] = CFrame.Angles(best, 0, 0)
	out[endj] = pose[endj] or ID -- (the foot as the keys have it)
end

---------------------------------------------------------------------------------------------------------------------
-- Splines: the keys joined by cubic Hermite curves (rotations as quaternions, tangents at half Catmull-Rom; the root's
-- place monotone per axis, so it never overshoots a key); zero speed at a chain's ends
---------------------------------------------------------------------------------------------------------------------

local TENSION = 0.5

local function align(qs: { { number } })
	for i = 2, #qs do
		local a, b = qs[i - 1], qs[i]
		if a[1] * b[1] + a[2] * b[2] + a[3] * b[3] + a[4] * b[4] < 0 then
			b[1], b[2], b[3], b[4] = -b[1], -b[2], -b[3], -b[4]
		end
	end
end

local function qTangents(qs: { { number } }, ts: { number }): { { number } }
	local n = #qs
	local m = {}
	for k = 1, n do
		if k == 1 or k == n then
			m[k] = { 0, 0, 0, 0 }
		else
			local d = (1 - TENSION) / (ts[k + 1] - ts[k - 1])
			local a, b = qs[k - 1], qs[k + 1]
			m[k] = { (b[1] - a[1]) * d, (b[2] - a[2]) * d, (b[3] - a[3]) * d, (b[4] - a[4]) * d }
		end
	end
	return m
end

-- Fritsch-Carlson: tangents that keep each axis monotone between keys
local function monoTangents(ps: { Vector3 }, ts: { number }): { Vector3 }
	local n = #ps
	local out = {}
	local comp = { {}, {}, {} }
	for c = 1, 3 do
		local ys = {}
		for k = 1, n do
			local p = ps[k]
			ys[k] = if c == 1 then p.X elseif c == 2 then p.Y else p.Z
		end
		local d = {}
		for k = 1, n - 1 do
			d[k] = (ys[k + 1] - ys[k]) / (ts[k + 1] - ts[k])
		end
		local m = comp[c]
		m[1], m[n] = 0, 0
		for k = 2, n - 1 do
			if d[k - 1] * d[k] <= 0 then
				m[k] = 0
			else
				local v = (d[k - 1] + d[k]) / 2
				local a, b = v / d[k - 1], v / d[k]
				local s = a * a + b * b
				if s > 9 then
					v = 3 / sqrt(s) * a * d[k - 1]
				end
				m[k] = v
			end
		end
	end
	for k = 1, n do
		out[k] = V3(comp[1][k], comp[2][k], comp[3][k])
	end
	return out
end

-- a chain of keys { root = CFrame (G space), pose = { [joint] = CFrame } } at times ts
local function chain(keys: { any }, ts: { number }): any
	local ch = { ts = ts, n = #keys, jq = {}, jm = {}, jp = {} }
	for i = 1, NJ do
		local name = ORDER[i][1]
		local qs = {}
		for k, key in keys do
			qs[k] = quat(key.pose[name] or ID)
		end
		align(qs)
		ch.jq[name] = qs
		ch.jm[name] = qTangents(qs, ts)
		ch.jp[name] = (keys[1].pose[name] or ID).Position
	end
	local rq, rp = {}, {}
	for k, key in keys do
		rq[k] = quat(key.root)
		rp[k] = key.root.Position
	end
	align(rq)
	ch.rq, ch.rqm, ch.rp, ch.rpm = rq, qTangents(rq, ts), rp, monoTangents(rp, ts)
	return ch
end

-- the chain at t: the root and the pose (into `pose`); jp0 = how much of the first key's joint offsets is left
local function sample(ch: any, t: number, pose: { [string]: CFrame }, jpLeft: number): CFrame
	local ts, n = ch.ts, ch.n
	local i, s, dt
	if t <= ts[1] then
		i, s, dt = 1, 0, 1
	elseif t >= ts[n] then
		i, s, dt = n - 1, 1, 1
	else
		i = 1
		while ts[i + 1] < t do
			i += 1
		end
		dt = ts[i + 1] - ts[i]
		s = (t - ts[i]) / dt
	end
	local s2, s3 = s * s, s * s * s
	local h00, h10, h01, h11 = 2 * s3 - 3 * s2 + 1, (s3 - 2 * s2 + s) * dt, -2 * s3 + 3 * s2, (s3 - s2) * dt
	for k = 1, NJ do
		local name = ORDER[k][1]
		local q, m = ch.jq[name], ch.jm[name]
		local a, b, ma, mb = q[i], q[i + 1], m[i], m[i + 1]
		local c = qcf(
			h00 * a[1] + h10 * ma[1] + h01 * b[1] + h11 * mb[1],
			h00 * a[2] + h10 * ma[2] + h01 * b[2] + h11 * mb[2],
			h00 * a[3] + h10 * ma[3] + h01 * b[3] + h11 * mb[3],
			h00 * a[4] + h10 * ma[4] + h01 * b[4] + h11 * mb[4]
		)
		pose[name] = if jpLeft > 0 then CF(ch.jp[name] * jpLeft) * c else c
	end
	local a, b, ma, mb = ch.rq[i], ch.rq[i + 1], ch.rqm[i], ch.rqm[i + 1]
	local rot = qcf(
		h00 * a[1] + h10 * ma[1] + h01 * b[1] + h11 * mb[1],
		h00 * a[2] + h10 * ma[2] + h01 * b[2] + h11 * mb[2],
		h00 * a[3] + h10 * ma[3] + h01 * b[3] + h11 * mb[3],
		h00 * a[4] + h10 * ma[4] + h01 * b[4] + h11 * mb[4]
	)
	local p = ch.rp[i] * h00 + ch.rpm[i] * h10 + ch.rp[i + 1] * h01 + ch.rpm[i + 1] * h11
	return CF(p) * rot
end

---------------------------------------------------------------------------------------------------------------------
-- The keys of one body (G space: y = 0 the ground, -Z the way it lies, the spot it stands up on at the origin)
---------------------------------------------------------------------------------------------------------------------

local function keyPose(def: any): { [string]: CFrame }
	local pose = {}
	for i = 1, NJ do
		local name = ORDER[i][1]
		if def[name] then
			pose[name] = angles(def[name])
		else
			local side, base = string.match(name, "^(%u%l+)(%u%l+)$")
			if side == "Right" or side == "Left" then
				local d = def[base]
				if d then
					pose[name] = angles(d, side == "Left")
				end
			end
		end
	end
	return pose
end

-- a root turned `pitch` degrees about X, put so `part`'s centre is at x, z and the lowest of the parts not skipped on the ground
local function place(rig: any, pitch: number, pose: { [string]: CFrame }, part: string, x: number, z: number, skip: { [string]: boolean }?): CFrame
	local W = fk(rig, CFrame.Angles(rad(pitch), 0, 0), pose, {})
	local c = W[part].Position
	return CF(x - c.X, -lowest(rig, W, skip), z - c.Z) * CFrame.Angles(rad(pitch), 0, 0)
end

local function union(a: { [string]: boolean }, b: { [string]: boolean }?): { [string]: boolean }
	local o = table.clone(a)
	for k, v in b or {} do
		o[k] = v
	end
	return o
end

local ARMS = union(LIMB_PARTS.RightArm, LIMB_PARTS.LeftArm)
local NOT_LIMB: { [string]: { [string]: boolean } } = {} -- (every part but the limb's: lowest() of the limb alone)
for limb, set in LIMB_PARTS do
	local o = {}
	for i = 1, NJ do
		local p = ORDER[i][3]
		if not set[p] then
			o[p] = true
		end
	end
	NOT_LIMB[limb] = o
end
local STANDING = union(ARMS, LIMB_PARTS.LeftLeg) -- (from the turn on: what carries it is the rest, its right leg)

-- the limb's three joints in `out` from the IK's `sol`, weight w
local function blend(out: { [string]: CFrame }, limb: string, sol: { [string]: CFrame }, w: number)
	local L = LIMBS[limb]
	for i = 1, 3 do
		local n = L[i]
		out[n] = if w >= 1 then sol[n] else out[n]:Lerp(sol[n], w)
	end
end

local function buildKeys(rig: any)
	local k = rig.k
	local sc = rig.scale
	local W = {}
	-- prone (placed by its body, its arms then put on the ground)
	local prone = keyPose(KEYS.prone)
	local r1 = place(rig, KEYS.prone.pitch, prone, "LowerTorso", 0, PLACE.proneZ * sc, ARMS)
	fk(rig, r1, prone, W)
	local hands = {}
	for _, side in { "Right", "Left" } do
		local sx = if side == "Right" then 1 else -1
		local sh = (W.UpperTorso * rig.byName[side .. "Shoulder"].c0).Position
		local h = rig.half[side .. "Hand"]
		-- flat: the fingers ahead, the hand's X across (as the forearm's hinge), its +Z face down
		hands[side] = CFrame.fromMatrix(V3(sh.X + sx * PLACE.handOut * sc, h.Z, sh.Z + PLACE.handBack * sc), Vector3.xAxis, Vector3.zAxis, -Vector3.yAxis)
	end
	for _, side in { "Right", "Left" } do
		solveLimb(rig, W, prone, side .. "Arm", hands[side], prone)
	end
	k.prone = { root = r1, pose = prone }
	-- the push (hips where they were)
	local push = keyPose(KEYS.push)
	for _, n in { "RightShoulder", "LeftShoulder", "RightElbow", "LeftElbow" } do
		push[n] = prone[n]
	end
	local ltz = W.LowerTorso.Position.Z
	local r2 = place(rig, KEYS.push.pitch, push, "LowerTorso", 0, ltz + 0.1 * sc, union(ARMS, { UpperTorso = true, Head = true }))
	fk(rig, r2, push, W)
	for _, side in { "Right", "Left" } do
		solveLimb(rig, W, push, side .. "Arm", hands[side], push)
	end
	k.push = { root = r2, pose = push }
	local Wpush = fk(rig, r2, push, {})
	-- kneeling (the shoulders over the wrists)
	local kn = keyPose(KEYS.kneel)
	for _, n in { "RightShoulder", "LeftShoulder", "RightElbow", "LeftElbow" } do
		kn[n] = push[n]
	end
	local legsOnly = union(ARMS, { UpperTorso = true, Head = true })
	local r3 = place(rig, KEYS.kneel.pitch, kn, "LowerTorso", 0, 0, legsOnly)
	fk(rig, r3, kn, W)
	local wz = (hands.Right * rig.byName.RightWrist.c1).Position.Z
	local sz = (W.UpperTorso * rig.byName.RightShoulder.c0).Position.Z
	r3 = CF(0, 0, wz + PLACE.kneelOver * sc - sz) * r3
	fk(rig, r3, kn, W)
	for _, side in { "Right", "Left" } do
		solveLimb(rig, W, kn, side .. "Arm", hands[side], kn)
	end
	k.kneel = { root = r3, pose = kn }
	local Wkneel = fk(rig, r3, kn, {})
	-- the rest pose and its feet (the right foot steps onto its own standing spot)
	local Wrest = fk(rig, CF(0, rig.stand, 0), {}, {})
	local function flatFoot(side: string): CFrame
		local p = Wrest[side .. "Foot"].Position
		return CF(p.X, rig.half[side .. "Foot"].Y, p.Z)
	end
	local foot = flatFoot("Right")
	-- the step (placed by the kneeling left leg; the right leg reaches its foot's spot)
	local st = keyPose(KEYS.step)
	local leftKnee = union(union(ARMS, LIMB_PARTS.RightLeg), { UpperTorso = true, Head = true, RightFoot = true })
	local r4 = place(rig, KEYS.step.pitch, st, "LowerTorso", 0, PLACE.stepZ * sc, leftKnee)
	fk(rig, r4, st, W)
	solveLimb(rig, W, st, "RightLeg", foot, st)
	k.step = { root = r4, pose = st }
	local Wstep = fk(rig, r4, st, {})
	-- rising
	local ri = keyPose(KEYS.rise)
	local r5 = CF(0, PLACE.riseY * sc, PLACE.riseZ * sc) * CFrame.Angles(rad(KEYS.rise.pitch), 0, 0)
	fk(rig, r5, ri, W)
	solveLimb(rig, W, ri, "RightLeg", foot, ri)
	k.rise = { root = r5, pose = ri }
	k.rest = { root = CF(0, rig.stand, 0), pose = {} }
	-- the contacts' points
	k.hands = hands
	k.foot = foot
	k.leftRest = Wrest.LeftFoot -- (its place, for a root over the origin)
	k.knee0, k.knee1, k.ankle0, k.ankle1 = {}, {}, {}, {}
	for _, side in { "Right", "Left" } do
		k.knee0[side] = (Wpush[side .. "UpperLeg"] * rig.byName[side .. "Knee"].c0).Position
		k.knee1[side] = (Wkneel[side .. "UpperLeg"] * rig.byName[side .. "Knee"].c0).Position
		k.ankle0[side] = (Wpush[side .. "LowerLeg"] * rig.byName[side .. "Ankle"].c0).Position.Y
		k.ankle1[side] = (Wkneel[side .. "LowerLeg"] * rig.byName[side .. "Ankle"].c0).Position.Y
	end
	k.rightFoot0 = Wkneel.RightFoot
	k.leftFoot0 = Wstep.LeftFoot
	-- chain (b) + (c): times from the prone key
	local T = G
	local tb = { 0, T.Push }
	tb[3] = tb[2] + T.Stand[1]
	tb[4] = tb[3] + T.Stand[2]
	tb[5] = tb[4] + T.Stand[3]
	tb[6] = tb[5] + T.Stand[4]
	k.tb = tb
	k.chainB = chain({ k.prone, k.push, k.kneel, k.step, k.rise, k.rest }, tb)
end

function PedGetUp.rig(model: Model, joints: { [string]: Motor6D }): any
	local rig = { j = {}, byName = {}, parts = {}, half = {}, k = {} }
	for i = 1, NJ do
		local o = ORDER[i]
		local m = joints[o[1]]
		if m then
			local j = { c0 = m.C0, c1 = m.C1, c1i = m.C1:Inverse() }
			rig.j[i] = j
			rig.byName[o[1]] = j
		end
	end
	for i = 1, NJ do
		local p = model:FindFirstChild(ORDER[i][3])
		if p and p:IsA("BasePart") then
			table.insert(rig.parts, { name = p.Name, half = p.Size / 2 })
			rig.half[p.Name] = p.Size / 2
		end
	end
	local Wr = fk(rig, ID, {}, {})
	rig.stand = -lowest(rig, Wr)
	rig.scale = rig.stand / DESIGN_STAND
	rig.ok = #rig.parts == NJ and rig.byName.Root ~= nil
	if rig.ok then
		buildKeys(rig)
	end
	return rig
end

function PedGetUp.world(rig: any, root: CFrame, pose: { [string]: CFrame }): { [string]: CFrame }
	return fk(rig, root, pose, {})
end

---------------------------------------------------------------------------------------------------------------------
-- One get-up
---------------------------------------------------------------------------------------------------------------------

-- rootCF: the root's CFrame now (world); pose: the captured Transforms; ground: the floor's height under it; to: where the
-- root ends, upright (the controller's r.to: over the root's spot, facing its route)
function PedGetUp.start(rig: any, rootCF: CFrame, pose: { [string]: CFrame }, ground: number, to: CFrame): any
	local k = rig.k
	-- the way its body lies (feet to head, flat); upright or upside down: the way it faces
	local up = rootCF.UpVector
	local H = V3(up.X, 0, up.Z)
	if H.Magnitude < 0.3 then
		local lv = rootCF.LookVector
		H = V3(lv.X, 0, lv.Z)
	end
	H = if H.Magnitude > 1e-3 then H.Unit else Vector3.zAxis
	local Gw = CFrame.lookAlong(V3(to.X, ground, to.Z), H)
	local root0 = Gw:ToObjectSpace(rootCF)
	-- the turn to its route, about its own upright (radians, the short way)
	local d = Gw:VectorToObjectSpace(to.LookVector)
	local psi = atan2(-d.X, -d.Z)
	local plan: any = { rig = rig, G = Gw, psi = psi, to = to, out = {}, pose = {}, sol = {}, skip = {}, W = {}, W2 = {}, legPose = {}, legW = {} }
	-- (a): face down already, or roll over by its side (its front not toward the ground)
	local front = root0.LookVector -- (the way its chest faces)
	local over = front.Y > -0.5
	local ta = if over then G.RollOver else G.Roll
	local keysA = { { root = root0, pose = pose } }
	local tsA = { 0 }
	if over then
		local s = if front.X >= 0 then 1 else -1
		local bottom = if s > 0 then "Left" else "Right"
		local top = if s > 0 then "Right" else "Left"
		local mirrorB, mirrorT = bottom == "Left", top == "Left"
		local S = KEYS.side
		local sp = {
			[bottom .. "Shoulder"] = angles(S.BottomShoulder, mirrorB),
			[bottom .. "Elbow"] = angles(S.BottomElbow),
			[top .. "Shoulder"] = angles(S.TopShoulder, mirrorT),
			[top .. "Elbow"] = angles(S.TopElbow),
			[top .. "Hip"] = angles(S.TopHip, mirrorT),
			[top .. "Knee"] = angles(S.TopKnee),
			Neck = angles(S.Neck),
		}
		-- on its side facing s (head still ahead): columns X = (0, s, 0), Y = (0, 0, -1), Z = (-s, 0, 0)
		local R = CFrame.fromMatrix(Vector3.zero, V3(0, s, 0), V3(0, 0, -1), V3(-s, 0, 0))
		local Wm = fk(rig, R, sp, {})
		local mid = (root0.Position + k.prone.root.Position) / 2
		table.insert(keysA, { root = CF(mid.X, -lowest(rig, Wm), mid.Z) * R, pose = sp })
		table.insert(tsA, ta / 2)
	end
	table.insert(keysA, k.prone)
	table.insert(tsA, ta)
	plan.chainA = chain(keysA, tsA)
	plan.over = over
	-- the timeline (s)
	local t = { k1 = ta }
	t.k2 = ta + k.tb[2]
	t.c1 = ta + k.tb[3]
	t.c2 = ta + k.tb[4]
	t.c3 = ta + k.tb[5]
	t.rest = ta + k.tb[6]
	t.turn0 = t.c2 + G.Plant
	plan.t = t
	plan.time = t.rest
	-- the ragdoll's own height over the ground (let go of over (a)) and where each hand starts its way down
	local W0 = fk(rig, root0, pose, {})
	plan.off0 = lowest(rig, W0)
	plan.us = if over then ta / 2 else 0
	local p0 = {}
	local r = sample(plan.chainA, plan.us, p0, 1 - smooth(plan.us / ta))
	local Wu = fk(rig, r, p0, {})
	local dy = plan.off0 * (1 - smooth(plan.us / ta)) - lowest(rig, Wu)
	fk(rig, CF(0, dy, 0) * r, p0, Wu)
	plan.hand0 = { Right = Wu.RightHand, Left = Wu.LeftHand }
	return plan
end

local FOREARMS_UP = 0.25 -- share of a hand's way down over which its IK comes in

-- the root (world) and every joint's Transform at t s
function PedGetUp.frame(plan: any, tt: number): (CFrame, { [string]: CFrame })
	local rig, k, t = plan.rig, plan.rig.k, plan.t
	local out = plan.out
	if tt >= plan.time then
		for i = 1, NJ do
			out[ORDER[i][1]] = ID
		end
		return plan.to, out
	end
	tt = max(tt, 0)
	local ta = t.k1
	local pose = plan.pose
	local root
	if tt <= ta then
		root = sample(plan.chainA, tt, pose, 1 - smooth(tt / ta))
	else
		root = sample(k.chainB, tt - ta, pose, 0)
	end
	local turn = 0
	if tt > t.turn0 then
		turn = plan.psi * smooth((tt - t.turn0) / (t.rest - t.turn0))
		root = CF(root.Position) * CFrame.Angles(0, turn, 0) * root.Rotation
	end
	-- the contacts' weights
	local wH = ramp(tt, plan.us, plan.us + FOREARMS_UP * (ta - plan.us), t.c1, t.c1 + 0.1) -- hands: down, planted, up
	local wKR = ramp(tt, t.k2, t.k2 + 0.05, t.c1 - 0.02, t.c1 + 0.05) -- knees on the ground
	local wKL = ramp(tt, t.k2, t.k2 + 0.05, t.c2 + 0.02, t.c2 + 0.1)
	local wSR = ramp(tt, t.c1, t.c1 + 0.05, t.c2, t.c2) -- the right foot's step
	local wPR = ramp(tt, t.c2, t.c2, t.turn0, t.turn0 + 0.1) -- the right foot planted
	local s0 = t.c2 + 0.06
	local wSL = ramp(tt, s0, s0 + 0.05, t.rest - 0.05, t.rest) -- the left foot to its place
	local wG = ramp(tt, t.turn0, t.turn0 + 0.1, math.huge, math.huge) -- standing on its right leg
	local skip = plan.skip
	table.clear(skip)
	if wH > 0.5 then
		for n in ARMS do
			skip[n] = true
		end
	end
	if max(wKR, wSR, wPR) > 0.5 then
		for n in LIMB_PARTS.RightLeg do
			skip[n] = true
		end
	end
	if max(wKL, wSL) > 0.5 then
		for n in LIMB_PARTS.LeftLeg do
			skip[n] = true
		end
	end
	-- on the ground: (a) its lowest part on it; then the keys' heights, lifted if anything would be under; from the turn
	-- on, its right leg carries it
	local W = fk(rig, root, pose, plan.W)
	local l = lowest(rig, W, skip)
	local dy
	if tt < ta then
		dy = plan.off0 * (1 - smooth(tt / ta)) - l
	else
		dy = max(0, -l)
		if wG > 0 then
			dy = dy * (1 - wG) - lowest(rig, W, STANDING) * wG
		end
	end
	root = CF(0, dy, 0) * root
	local sol = plan.sol
	local legPose, legW, Wout = plan.legPose, plan.legW, plan.W2
	for pass = 1, 2 do
		fk(rig, root, pose, W)
		for n, c in pose do
			out[n] = c
		end
		if wH > 0 then
			for _, side in { "Right", "Left" } do
				local tgt = k.hands[side]
				if tt < ta then
					-- on its way down: an arc from where the keys had it to its spot, never under it
					local g = smooth((tt - plan.us) / (ta - plan.us))
					local F0, F1 = plan.hand0[side], tgt
					local p = F0.Position:Lerp(F1.Position, g) + V3(0, SWING.hand * sin(PI * g), 0)
					tgt = CF(p.X, max(p.Y, F1.Y), p.Z) * F0.Rotation:Lerp(F1.Rotation, g)
				end
				solveLimb(rig, W, out, side .. "Arm", tgt, sol)
				blend(out, side .. "Arm", sol, wH)
			end
		end
		for _, side in { "Right", "Left" } do
			local wK = if side == "Right" then wKR else wKL
			if wK > 0 then
				local limb = side .. "Leg"
				local g = smooth((tt - t.k2) / (t.c1 - t.k2))
				local want = k.knee0[side]:Lerp(k.knee1[side], g)
				local yk, ya = want.Y, k.ankle0[side] + (k.ankle1[side] - k.ankle0[side]) * g
				for _ = 1, 2 do
					kneel(rig, W, out, limb, want, yk, ya, sol)
					-- (its boxes' corners can dip where thigh and shin meet: raise the knee by as much)
					for n, c in out do
						legPose[n] = c
					end
					local L = LIMBS[limb]
					legPose[L[1]], legPose[L[2]], legPose[L[3]] = sol[L[1]], sol[L[2]], sol[L[3]]
					local ll = lowest(rig, fk(rig, root, legPose, legW), NOT_LIMB[limb])
					if ll >= -0.01 then
						break
					end
					yk -= ll
					ya -= ll
				end
				blend(out, limb, sol, wK)
			end
		end
		if wSR > 0 then
			local g = smooth((tt - t.c1) / (t.c2 - t.c1))
			local F0, F1 = k.rightFoot0, k.foot
			local p = F0.Position:Lerp(F1.Position, g) + V3(0, SWING.step * sin(PI * g), 0)
			solveLimb(rig, W, out, "RightLeg", CF(p) * F0.Rotation:Lerp(F1.Rotation, g), sol)
			blend(out, "RightLeg", sol, wSR)
		end
		if wPR > 0 then
			solveLimb(rig, W, out, "RightLeg", k.foot, sol)
			blend(out, "RightLeg", sol, wPR)
		end
		if wSL > 0 then
			local g = smooth((tt - s0) / (t.rest - s0))
			local F0 = k.leftFoot0
			-- its place beside the right foot, turned with the body
			local F1 = CF(root.X, 0, root.Z) * CFrame.Angles(0, turn, 0) * k.leftRest
			local p = F0.Position:Lerp(F1.Position, g) + V3(0, SWING.left * sin(PI * g), 0)
			solveLimb(rig, W, out, "LeftLeg", CF(p) * F0.Rotation:Lerp(F1.Rotation, g), sol)
			blend(out, "LeftLeg", sol, wSL)
		end
		-- anything still under the ground: up by that much and solved again (once)
		local lo = lowest(rig, fk(rig, root, out, Wout))
		if lo >= -0.02 or pass == 2 then
			break
		end
		root = CF(0, -lo, 0) * root
	end
	return plan.G * root, out
end

function PedGetUp.apply(plan: any, t: number, root: BasePart, joints: { [string]: Motor6D })
	local cf, pose = PedGetUp.frame(plan, t)
	root.CFrame = cf
	for name, j in joints do
		j.Transform = pose[name] or ID
	end
end

PedGetUp.ORDER = ORDER
PedGetUp.KEYS = KEYS
PedGetUp.PLACE = PLACE

return PedGetUp
