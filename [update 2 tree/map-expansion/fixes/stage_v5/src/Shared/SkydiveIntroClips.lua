--!strict
-- SkydiveIntroClips (SKYDIVE 3 2026-11-26, contract V3 "F": [update 2 tree/map-expansion/contracts/V3_skydive_intro.md): the
-- body's keyframes of THE SKYDIVE INTRO's film (Shared/SkydiveIntro plays them through Shared/AdminAbuse/CineRig). Data only,
-- in CineClips' format: a clip = { len, loop?, tracks = { Joint = { { time, rx, ry, rz, ease? }, ... } }, face = ... }, degrees,
-- on top of the rig's base pose (standing: none; seated: DriverPose's seat). Signs (CineClips' header, measured on an R15 in this
-- game): +rx on a shoulder lifts the arm forward, +rz swings a limb toward the character's right, +rx on an elbow bends it, -rx
-- on a knee bends it, +rx on the waist / neck leans / tips back, +ry turns left.
--   SkydiveIntroClips.vest            THE LIFEJACKET, one take of 8.0 s (cut "full", shots A1 .. A4 cut over it at 2.2 / 4.2 /
--                                     6.0): looks at the vest on the bonnet, reaches (the right hand on its right shoulder strap
--                                     from Grab to Lift), lifts it, takes it in both hands, it goes on behind the A1->A2 cut, the
--                                     arms come down through it, the hands smooth it, the waist strap: ends, buckle (Click), pull,
--                                     tug, the arms down; the head up, a nod, the turn toward the door (the root's yaw: VestYaw).
--                                     ONE take for the four shots: the pose at each cut is the same instant on both sides of it.
--   SkydiveIntroClips.VestYaw         the standing root's turn (degrees about its up axis, + = left), keys { time, deg, ease? }
--   SkydiveIntroClips.Times           the take's moments the film keys off (the grab, the click, the tugs ...)
--   SkydiveIntroClips.seat(ev)        the driver's take (seated, hands on the yoke) for a cut whose events are ev = { start,
--                                     contact?, release?, sky, top } (film seconds; nil contact / release = the "jets" cut): eyes on
--                                     the runway, the slam into the bouncer, thrown back on the launch, a grin on the climb, a look
--                                     down at the sea at the top; ends in a loop of small moves (the hold) from `top` + 2 on.
-- Every angle of the take was picked on a standard 5-stud R15 by forward kinematics with a joint-limited solve (the hands on
-- the vest's straps and buckle: [update 2 tree/map-expansion/reports/V3_F.md section 4). They are GUESSES until seen.
-- V5 2026-11-28 (design reports/V5_design.md F17, report reports/V5_F.md):
--   SkydiveIntroClips.GetIn           G's moments; SkydiveIntroClips.sample(track, t) = CineRig's sampler (the same eases)
-- V5 ROUND 3 2026-11-28 (reports/V5_F.md "ROUND 3"): SHOT G REWORKED: a real walk and a real sit, solved for the body that
-- plays them (round 1's hand keys WALK / TURN_SIT are gone):
--   SkydiveIntroClips.rigOf(chains, sizes, standY)   the body's own leg / arm / head measures (a standard R15 without chains)
--   SkydiveIntroClips.getIn(spec) -> { clip, root, info }   the take baked into keys, its root's way, the steps and plants
--   SkydiveIntroClips.GetIn / Gait / Sit   the moments, the gait's and the sit's numbers
--   (RING RUN's glance at the call, Clips.Call, is gone with shot E1)
local Clips = {}

local function both(name: string, v: number, into: { [string]: number }?): { [string]: number }
	local t = into or {}
	t["Left" .. name] = v
	t["Right" .. name] = v
	return t
end
-- a face: jaw open, brows down (focus), brows / lids up (surprise), smile
local function look(jaw: number?, brows: number?, raise: number?, smile: number?): { [string]: number }
	local t = {} :: { [string]: number }
	if jaw then
		t.JawDrop = jaw
	end
	if brows then
		both("BrowLowerer", brows, t)
	end
	if raise then
		both("InnerBrowRaiser", raise, t)
		both("EyeUpperLidRaiser", raise, t)
	end
	if smile then
		both("LipCornerPuller", smile, t)
		both("CheekRaiser", smile * 0.6, t)
	end
	return t
end

-- the take's moments (film seconds from the take's first frame)
Clips.Times = {
	Grab = 1.05, -- the right hand is on the vest's strap (still from 0.95 to 1.15: the vest is put where the hand is)
	Lift = 1.15, -- the vest leaves the bonnet in the hand
	Hang = 1.6, -- it hangs from the hand (turned from lying to hanging)
	Both = 1.85, -- the left hand has it too
	On = 2.2, -- it is on the shoulders, high (the A1 -> A2 cut): it went on while A1 looked at the bonnet
	Settled = 2.75, -- it has dropped into place
	Tugs = { { 3.55, 0.035 }, { 5.12, 0.045 }, { 5.5, 0.06 } }, -- (time, studs down): the hands tug it
	Click = 4.78, -- the buckle closes
	TurnFrom = 7.3, -- the root starts its turn toward the door
	Len = 8.0,
}

-- (rest arms: hanging a little out from the sides, the elbows soft)
local RS0, LS0, EL0 = { 2, 0, 4 }, { 2, 0, -4 }, 10
local function k(t: number, a: { number }, ease: string?): { any }
	return { t, a[1], a[2], a[3], ease }
end

Clips.vest = {
	len = 8.0,
	tracks = {
		Waist = {
			{ 0, -3, 0, 0 }, { 0.35, -3, 0, 0 }, { 0.95, -14, 0, 0 }, { 1.15, -14, 0, 0 }, { 1.55, -8, 0, 0 }, { 1.85, -4, 0, 0 },
			{ 2.2, 2, 0, 0 }, { 2.55, 0, 0, 0 }, { 2.8, 3, 0, 0 }, { 3.3, -2, 0, 0 }, { 3.55, -3, 0, 0 }, { 3.8, -2, 0, 0 },
			{ 4.4, -5, 0, 0 }, { 4.75, -6, 0, 0 }, { 5.05, -5, 0, 0 }, { 5.45, -6, 0, 0 }, { 5.95, -2, 0, 0 }, { 6.45, 1, 0, 0 },
			{ 7.05, 1, 0, 0 }, { 7.55, 0, -12, 0 }, { 8.0, 0, -6, 0 },
		},
		Neck = {
			{ 0, -22, 0, 0 }, { 0.35, -22, 0, 0 }, { 0.95, -28, 0, 0 }, { 1.15, -28, 0, 0 }, { 1.55, -16, 0, 0 }, { 1.85, -10, 0, 0 },
			{ 2.2, 4, 0, 0 }, { 2.55, -6, 0, 0 }, { 2.8, -2, 0, 0 }, { 3.3, -14, 0, 0 }, { 3.55, -16, 0, 0 }, { 3.8, -14, 0, 0 },
			{ 4.4, -20, 0, 0 }, { 4.75, -22, 0, 0 }, { 5.05, -20, 0, 0 }, { 5.45, -18, 0, 0 }, { 5.95, -12, 0, 0 },
			{ 6.45, 3, 0, 0 }, { 6.8, -14, 0, 0, "out" }, { 7.05, 2, 0, 0 }, { 7.3, 0, -14, 0 }, { 7.55, -2, -38, 0, "out" }, { 8.0, -2, -20, 0 },
		},
		RightShoulder = {
			k(0, RS0), k(0.35, RS0), k(0.95, { 37.7, 28.2, -28.1 }), k(1.15, { 37.7, 28.2, -28.1 }), k(1.55, { -6.5, 59, -5.5 }),
			k(1.85, { 8.2, 53.2, -12.2 }), k(2.2, { 105.1, 18.7, -16.9 }), k(2.55, { 9.1, 68.4, -6.2 }), k(2.8, { 9.1, 68.4, -6.2 }),
			k(3.3, { -13.7, 67.6, -7.2 }), k(3.55, { -14.9, 63.1, -12.9 }), k(3.8, { -13.7, 67.6, -7.2 }),
			k(4.4, { -28.3, 36.2, -10.3 }), k(4.75, { 7.9, 43.3, -42.1 }), k(4.85, { 7.9, 43.3, -42.1 }), k(5.05, { -33.9, 31, -10.4 }),
			k(5.45, { -4.1, 37.4, -34 }), k(5.6, { -4.1, 37.4, -34 }), k(5.95, { 3, 0, 5 }), k(7.3, { 3, 0, 5 }), k(8.0, { -10, 0, 6 }),
		},
		RightElbow = {
			{ 0, EL0, 0, 0 }, { 0.35, EL0, 0, 0 }, { 0.95, 64.8, 0, 0 }, { 1.15, 64.8, 0, 0 }, { 1.55, 132.6, 0, 0 }, { 1.85, 120.7, 0, 0 },
			{ 2.2, 97.2, 0, 0 }, { 2.55, 130.8, 0, 0 }, { 2.8, 130.8, 0, 0 }, { 3.3, 125.4, 0, 0 }, { 3.55, 120.4, 0, 0 },
			{ 3.8, 125.4, 0, 0 }, { 4.4, 107.6, 0, 0 }, { 4.75, 77.9, 0, 0 }, { 4.85, 77.9, 0, 0 }, { 5.05, 108.5, 0, 0 },
			{ 5.45, 80.8, 0, 0 }, { 5.6, 80.8, 0, 0 }, { 5.95, 12, 0, 0 }, { 7.3, 12, 0, 0 }, { 8.0, 16, 0, 0 },
		},
		LeftShoulder = {
			k(0, LS0), k(0.35, LS0), k(0.95, { 10, 0, -6 }), k(1.15, { 10, 0, -6 }), k(1.55, { -2.7, -56.9, 15.8 }),
			k(1.85, { 8.2, -53.2, 12.2 }), k(2.2, { 105.1, -18.7, 16.9 }), k(2.55, { 9.1, -68.4, 6.2 }), k(2.8, { 9.1, -68.4, 6.2 }),
			k(3.3, { -13.7, -67.6, 7.2 }), k(3.55, { -14.9, -63.1, 12.9 }), k(3.8, { -13.7, -67.6, 7.2 }),
			k(4.4, { -15.4, -44.9, 21.5 }), k(4.75, { 8.1, -48.8, 37.1 }), k(5.05, { 8.5, -48, 37.2 }), k(5.45, { -4.1, -37.4, 34 }),
			k(5.6, { -4.1, -37.4, 34 }), k(5.95, { 3, 0, -5 }), k(7.3, { 3, 0, -5 }), k(8.0, { 12, 0, -6 }),
		},
		LeftElbow = {
			{ 0, EL0, 0, 0 }, { 0.35, EL0, 0, 0 }, { 0.95, 15, 0, 0 }, { 1.15, 15, 0, 0 }, { 1.55, 104.8, 0, 0 }, { 1.85, 120.7, 0, 0 },
			{ 2.2, 97.2, 0, 0 }, { 2.55, 130.8, 0, 0 }, { 2.8, 130.8, 0, 0 }, { 3.3, 125.4, 0, 0 }, { 3.55, 120.4, 0, 0 },
			{ 3.8, 125.4, 0, 0 }, { 4.4, 98.5, 0, 0 }, { 4.75, 79.2, 0, 0 }, { 5.05, 78, 0, 0 }, { 5.45, 80.8, 0, 0 },
			{ 5.6, 80.8, 0, 0 }, { 5.95, 12, 0, 0 }, { 7.3, 12, 0, 0 }, { 8.0, 20, 0, 0 },
		},
		-- the first step toward the door as the body turns (the right thigh forward, the knee bent, back down)
		RightHip = { { 0, 0, 0, 0 }, { 7.45, 0, 0, 0 }, { 7.8, 14, 0, 0 }, { 8.0, 8, 0, 0 } },
		RightKnee = { { 0, 0, 0, 0 }, { 7.45, 0, 0, 0 }, { 7.8, -18, 0, 0 }, { 8.0, -8, 0, 0 } },
	},
	face = {
		{ 0, look(nil, 0.3) }, { 1.1, look(nil, 0.45) }, { 2.2, look(0.05, nil, 0.25) }, { 2.8, look(nil, nil, nil, 0.3) },
		{ 3.8, look(nil, 0.35) }, { 4.78, look(nil, 0.55) }, { 5.3, look(nil, 0.4, nil, 0.15) }, { 6.45, look(nil, nil, nil, 0.6) },
		{ 7.05, look(nil, 0.2, nil, 0.5) }, { 7.6, look(nil, 0.6, nil, 0.25) }, { 8.0, look(nil, 0.6, nil, 0.2) },
	},
}

-- the root's turn toward the door: still until TurnFrom, then 80 degrees to the right (toward the car's side, the door)
Clips.VestYaw = { { 0, 0 }, { 7.3, 0 }, { 8.0, -80 } }

---------------------------------------------------------------------------------------------------------------------
-- V5 2026-11-28: SHOT G "GET IN" (design F17; every angle and moment a GUESS on a standard R15)
---------------------------------------------------------------------------------------------------------------------
-- CineRig's keyframe sampler (Shared/AdminAbuse/CineRig `sample`, the same eases), here so the film's plan can read a take
-- without the rig module
local function ease(kind: any, x: number): number
	if kind == nil then
		return x * x * (3 - 2 * x)
	elseif kind == "lin" then
		return x
	elseif kind == "out" then
		return 1 - (1 - x) * (1 - x)
	elseif kind == "in" then
		return x * x
	elseif kind == "snap" then
		return 1 - (1 - x) ^ 4
	elseif kind == "back" then
		local c = 1.70158
		local y = x - 1
		return 1 + (c + 1) * y * y * y + c * y * y
	end
	return x
end
function Clips.sample(track: { any }, t: number): (number, number, number)
	local n = #track
	if t <= track[1][1] then
		local k = track[1]
		return k[2], k[3], k[4]
	end
	for i = 2, n do
		local b = track[i]
		if t <= b[1] then
			local a = track[i - 1]
			local u = ease(b[5], (t - a[1]) / math.max(1e-4, b[1] - a[1]))
			return a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u, a[4] + (b[4] - a[4]) * u
		end
	end
	local k = track[n]
	return k[2], k[3], k[4]
end
---------------------------------------------------------------------------------------------------------------------
-- V5 ROUND 3 2026-11-28: SHOT G "GET IN" REWORKED (the user, after watching round 1's: "getting into the car feels very
-- unatural", "there was no walking animation"). The take is no longer hand keys: it is SOLVED for the body that plays it
-- (its own leg and arm lengths, its own seat) and baked into keys (Clips.getIn, CineRig's format, a key every Key s, "lin").
--   * THE WALK: the root goes along the path at a walking pace (eased in and out). Each foot is PLANTED on the ground where
--     its hip will be at the middle of its stance and stays there: a two-bone solve from the hip to the planted foot gives
--     hip, knee and ankle; the heel rolls up on the toe when the leg is stretched behind. The gait's phase advances with
--     the DISTANCE travelled (one step = Gait.Step x the leg), never slower than MinCadence (the first step out of the vest
--     take's last pose and the closing step at the door are taken at once), so the stride matches the pace at every
--     moment and no foot slides. The pelvis rides as high as the two legs allow (its bob). The arms swing against the
--     legs (from where the feet really are), elbows bent; the trunk leans in and counter-turns; the head stays level and
--     looks where the path goes.
--   * THE TURN-IN: over the last steps the root drifts in to the sill while the body turns its back to the seat (the same
--     planner: the feet step under the turning hips); the closing step lands as the root comes to rest.
--   * THE SIT: the hips go back and down on to the sill (feet planted, knees bending), the right hand up to the top edge of the door's opening,
--     the trunk leans back in under the rail (the head ducks under it), the hips slide across to the seat as the body
--     turns to face the wheel, the legs swing in over the sill one after the other; the last moments ease every joint
--     EXACTLY on to the seated copy's pose (THE SWAP).
-- Every number is a GUESS until seen. Units: s, studs, degrees. Frame: the car's ground frame (wheels on y = 0, -Z the nose).
---------------------------------------------------------------------------------------------------------------------
local V3, CF = Vector3.new, CFrame.new
local RAD, DEG = math.rad, math.deg
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function wrapPi(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end
local function flatUnit(v: Vector3): Vector3
	local f = V3(v.X, 0, v.Z)
	return if f.Magnitude > 1e-4 then f.Unit else V3(0, 0, -1)
end
-- { { time, value }, ... } eased (soft in and out) between its keys
local function keyed(keys: { any }, u: number): number
	if u <= keys[1][1] then
		return keys[1][2]
	end
	for i = 2, #keys do
		local b = keys[i]
		if u <= b[1] then
			local a = keys[i - 1]
			return a[2] + (b[2] - a[2]) * smooth((u - a[1]) / math.max(1e-6, b[1] - a[1]))
		end
	end
	return keys[#keys][2]
end

-- G's moments (s into the shot)
Clips.GetIn = {
	Len = 6.0,
	Key = 1 / 40, -- a baked key every this (foot plants and lifts fall on keys; the take's moments are whole numbers of them)
	Ta = 0.45, Td = 0.95, -- the pace eases in over Ta s, out over Td s (the turn-in)
	Rest = 3.7, -- the root has come to rest at the sill, its back to the seat
	Down = 3.55, Sill = 4.05, -- the hips go back and down on to the sill
	Slide = 4.05, Seat = 4.8, -- they slide across to the seat, the body turns to the wheel, the legs swing in
	Swap = 5.0, -- THE SWAP: the seated copy shown from here on
	DoorOpen = 1.2, -- the driver's door starts up (Visuals: 0.6 s), the walker still at the nose's corner
	DoorShut = 4.85, -- it starts down (0.5 s): shut at 5.35
	Start = 5.4, -- the engine
}
-- the gait (shares of the leg's length L = hip to ankle unless said)
Clips.Gait = {
	Step = 1.0, -- one step (plant to the other foot's plant) at the cruise
	Swing = 0.8, -- a foot's swing, in steps (the rest of its two steps it is planted: both feet down 0.2 of a step)
	Bias = 0.38, -- where in its stance the hip is over the foot (0.5 = the middle; less = the foot trails longer, heel up)
	MinCadence = 2.6, -- steps / s at least (starting, stopping)
	Width = 0.85, -- a foot's plant this share of the hip's half width from the path
	ToeOut = 5, -- degrees
	Lift = 0.14, -- the swing foot's height
	ToeUp = 10, -- degrees toes up before the plant
	HeelMax = 42, HeelFrom = 0.1, HeelKnee = 10, -- the heel rolls up (degrees at most) once the hip is this far past the foot, the knee still this bent
	KneeMin = 3, KneeMax = 150, -- degrees
	Drop = 0.05, -- the pelvis's own drop at a walk (a soft knee at mid stance: less of a bob)
	Arm = 22, Elbow = 16, ElbowRest = 14, ArmOut = 5, -- the arm swing (degrees at a full stride), the elbow's extra bend forward
	Twist = 7, Lean = 5, HeadUp = 4, -- the trunk's counter-turn and lean in, the head held level
	LookAhead = 2.2, LookGain = 0.6, LookMax = 28, -- the head turns toward the path's heading this many studs on
	StartEase = 0.35, -- s from the vest take's last pose on to the walk's arms and trunk
	SeatEase = 0.32, RootEase = 0.15, -- s over which every joint / the root eases exactly on to the seat's
}
-- the sit's keys (s into G relative to the moments above are written by Clips.getIn): the root's lean back (degrees; - = forward)
-- and what the trunk, the head and the arms do
Clips.Sit = {
	-- under the raised door on the way in to the sill: the pelvis this share of the leg lower, the trunk and head bowed
	-- (degrees), all of it by this share of the turn-in
	Duck = 0.14, DuckBow = -14, DuckBy = 0.6,
	ReachLead = 0.4, ReachEase = 0.3, -- the right hand starts up this long before the hips go down (s), eased in over this
	SlidePow = 1.5, -- the slide across starts slowly (the legs come up first)
	LeanFwd = -6, LeanSill = 33, LeanIn = 40, -- the root's lean: a little forward as the knees bend, back in under the roof rail
	LeanInAt = 0.38, -- (share of the slide where the lean back is deepest)
	TurnHold = 0.2, -- s of the slide before the body starts to turn to the wheel
	WaistFwd = -12, NeckDuck = -18, -- the trunk folds / the chin drops as the head passes under the rail
	LookSeat = 38, -- degrees the head turns (left, over the shoulder) toward the seat as the body backs in
	LegGap = 0.1, -- s between the right foot's lift and the left's
	LegUpBy = 0.45, -- the legs are up (swung round the hips to the seat's angle) by this share of their way in
	LegTuck = 0.22, -- the knee's tuck on the way (the foot this share of the leg nearer the hip at the middle)
	HoldFor = 0.1, HoldEase = 0.2, -- the right hand at its hold: held this long into the slide (s), let go over this
	-- the hand's way up to its hold, from the shoulder (shares of the leg: to the right, up, and - = in FRONT): the two
	-- inner points of a cubic curve from where it hangs to the hold: out in front of the chest, then up over the shoulder
	ReachA = Vector3.new(0.2, -0.17, -0.66), ReachB = Vector3.new(0.2, 0.66, -0.4),
	ArmTwist = 20, -- degrees: the reaching (right) arm's twist (its elbow out)
}

---------------------------------------------------------------------------------------------------------------------
-- the body (V5 ROUND 3): its joints' pivots from the rig's own chains, so the solve fits any avatar size
---------------------------------------------------------------------------------------------------------------------
-- a standard R15 at scale 1 (joint C0 / C1: its rig attachments, the root 3.0 over the soles; the default when the
-- controller gives no chains)
local STD: { [string]: { Vector3 } } = {
	Root = { V3(0, -1, 0), V3(0, -0.2, 0) }, Waist = { V3(0, 0.2, 0), V3(0, -0.8, 0) }, Neck = { V3(0, 0.8, 0), V3(0, -0.5, 0) },
	RightShoulder = { V3(1, 0.563, 0), V3(-0.5, 0.42, 0) }, RightElbow = { V3(0, -0.334, 0), V3(0, 0.259, 0) },
	RightWrist = { V3(0, -0.501, 0), V3(0, 0.125, 0) },
	LeftShoulder = { V3(-1, 0.563, 0), V3(0.5, 0.42, 0) }, LeftElbow = { V3(0, -0.334, 0), V3(0, 0.259, 0) },
	LeftWrist = { V3(0, -0.501, 0), V3(0, 0.125, 0) },
	RightHip = { V3(0.5, -0.2, 0), V3(0, 0.421, 0) }, RightKnee = { V3(0, -0.401, 0), V3(0, 0.379, 0) },
	RightAnkle = { V3(0, -0.547, 0), V3(0, 0.101, 0) },
	LeftHip = { V3(-0.5, -0.2, 0), V3(0, 0.421, 0) }, LeftKnee = { V3(0, -0.401, 0), V3(0, 0.379, 0) },
	LeftAnkle = { V3(0, -0.547, 0), V3(0, 0.101, 0) },
}
local STD_FOOT, STD_HEAD = V3(1, 0.3, 1), V3(1.2, 1.2, 1.2)
-- the chains the solve reads: part -> the joints from the HumanoidRootPart to it
Clips.RigChains = {
	RightFoot = { "Root", "RightHip", "RightKnee", "RightAnkle" }, LeftFoot = { "Root", "LeftHip", "LeftKnee", "LeftAnkle" },
	RightHand = { "Root", "Waist", "RightShoulder", "RightElbow", "RightWrist" },
	LeftHand = { "Root", "Waist", "LeftShoulder", "LeftElbow", "LeftWrist" },
	Head = { "Root", "Waist", "Neck" },
}

local function buildRig(ch: any, foot: Vector3, head: Vector3): any
	local function leg(c: any): any
		return {
			hip = (c[1][1] * c[1][3] * c[2][1]).Position, -- root -> the hip's pivot
			thigh = (c[2][3] * c[3][1]).Position, -- hip pivot -> knee pivot (the thigh's frame)
			shin = (c[3][3] * c[4][1]).Position, -- knee -> ankle
			sole = c[4][3].Position + V3(0, -foot.Y / 2, 0), -- ankle -> the middle of the sole (the foot's frame)
			toe = foot.Z / 2, -- the sole's middle -> its front edge
		}
	end
	local function arm(c: any): any
		return {
			waist = (c[1][1] * c[1][3] * c[2][1]).Position, -- root -> the waist's pivot
			sh = (c[2][3] * c[3][1]).Position, -- waist pivot -> shoulder pivot (the upper torso's frame)
			upper = (c[3][3] * c[4][1]).Position, -- shoulder -> elbow
			fore = (c[4][3] * c[5][1]).Position + c[5][3].Position, -- elbow -> the hand's middle (wrist straight)
		}
	end
	local h = ch.Head
	local rig: any = {
		leg = { Right = leg(ch.RightFoot), Left = leg(ch.LeftFoot) },
		arm = { Right = arm(ch.RightHand), Left = arm(ch.LeftHand) },
		head = { waist = (h[1][1] * h[1][3] * h[2][1]).Position, neck = (h[2][3] * h[3][1]).Position, centre = h[3][3].Position, half = head / 2 },
	}
	local L = rig.leg.Right
	rig.legLen = L.thigh.Magnitude + L.shin.Magnitude -- hip to ankle, straight
	rig.soleDrop = -(L.hip.Y + L.thigh.Y + L.shin.Y + L.sole.Y) -- the root over the soles, standing
	rig.hipW = math.abs(L.hip.X)
	rig.hipY = L.hip.Y -- (negative: the hips' pivots under the root)
	return rig
end

-- the body the take is solved for. chains = { [part] = { { C0, joint name, C1 inverse }, ... } } for the five parts of
-- Clips.RigChains (DriverPose.chainTo's rows), sizes = { foot = Vector3, head = Vector3 } (the parts' sizes); nil or not
-- those joints = a standard R15 sized so its root stands standY over its soles
function Clips.rigOf(chains: any, sizes: any, standY: number?): any
	local ok = type(chains) == "table" and type(sizes) == "table" and typeof(sizes.foot) == "Vector3" and typeof(sizes.head) == "Vector3"
	if ok then
		for part, names in Clips.RigChains do
			local c = chains[part]
			if type(c) ~= "table" or #c ~= #names then
				ok = false
				break
			end
			for i, n in names do
				if type(c[i]) ~= "table" or c[i][2] ~= n or typeof(c[i][1]) ~= "CFrame" or typeof(c[i][3]) ~= "CFrame" then
					ok = false
				end
			end
		end
	end
	if ok then
		local good, rig = pcall(buildRig, chains, sizes.foot, sizes.head)
		if good and rig.legLen > 0.2 and rig.soleDrop > 0.5 then
			rig.own = true
			return rig
		end
	end
	local function std(k: number): any
		local ch = {}
		for part, names in Clips.RigChains do
			local list = {}
			for _, n in names do
				local j = STD[n]
				table.insert(list, { CF(j[1] * k), n, CF(j[2] * k):Inverse() })
			end
			ch[part] = list
		end
		return buildRig(ch, STD_FOOT * k, STD_HEAD * k)
	end
	local one = std(1)
	local k = math.max(0.2, (standY or 3) / one.soleDrop)
	local rig = std(k)
	rig.own = false
	return rig
end

-- a leg's reach (hip pivot to ankle pivot) with the hinge bent by deg (sign -1: a knee, +1: an elbow)
local function reachAt(k: Vector3, a: Vector3, deg: number, sign: number): number
	local th = sign * RAD(deg)
	local c, s = math.cos(th), math.sin(th)
	return (k + V3(a.X, a.Y * c - a.Z * s, a.Y * s + a.Z * c)).Magnitude
end

-- THE TWO-BONE SOLVE: the proximal segment k (its pivot to the hinge) and the distal a (the hinge to the end), each in its
-- own frame, the hinge about X (sign -1: a knee bends back, +1: an elbow bends forward), the end to reach T (in the
-- proximal joint's frame), the proximal joint's twist tau (its ry). Returns the proximal joint's rx, ry, rz and the hinge's
-- rx (radians, CFrame.Angles' order) and whether T was in reach (else the limb points at it, as long or short as it can be)
local function twoBone(k: Vector3, a: Vector3, T: Vector3, tau: number, sign: number, minDeg: number, maxDeg: number): (number, number, number, number, boolean)
	local D = T.Magnitude
	local c0 = k.X * a.X
	local P = k.Y * a.Y + k.Z * a.Z
	local Q = k.Z * a.Y - k.Y * a.Z
	local M = math.max(1e-9, math.sqrt(P * P + Q * Q))
	local x = ((D * D - k:Dot(k) - a:Dot(a)) / 2 - c0) / M
	local lo, hi = math.cos(RAD(maxDeg)), math.cos(RAD(minDeg))
	local reached = x >= lo - 1e-6 and x <= hi + 1e-6
	x = math.clamp(x, lo, hi)
	local th = math.atan2(Q, P) + sign * math.acos(x)
	local ct, st = math.cos(th), math.sin(th)
	local v = k + V3(a.X, a.Y * ct - a.Z * st, a.Y * st + a.Z * ct) -- the end in the proximal frame, the hinge bent
	local Tn = if D > 1e-6 then T.Unit * v.Magnitude else V3(0, -v.Magnitude, 0)
	-- Rx(al) Ry(tau) Rz(g) v = Tn: g from the X row, al from the turn about X that is left
	local rho = math.max(1e-9, math.sqrt(v.X * v.X + v.Y * v.Y))
	local m = (Tn.X - v.Z * math.sin(tau)) / math.max(0.2, math.cos(tau))
	local g = wrapPi(-math.acos(math.clamp(m / rho, -1, 1)) - math.atan2(v.Y, v.X))
	local cg, sg = math.cos(g), math.sin(g)
	local x1, y1 = v.X * cg - v.Y * sg, v.X * sg + v.Y * cg
	local zt = -x1 * math.sin(tau) + v.Z * math.cos(tau)
	local al = wrapPi(math.atan2(Tn.Z, Tn.Y) - math.atan2(zt, y1))
	return al, tau, g, th, reached
end
Clips._twoBone = twoBone

-- a foot's frame: turned yaw about Y, pitched q about its own X (q < 0 = toes down, the heel up)
local function footRot(yaw: number, q: number): CFrame
	return CFrame.Angles(0, yaw, 0) * CFrame.Angles(q, 0, 0)
end
local function yawOf(cf: CFrame): number
	local l = cf.LookVector
	return math.atan2(-l.X, -l.Z)
end

-- a leg by its joints' angles (degrees): the middle of its sole and the foot's rotation, the root at `root`
local function legFK(leg: any, root: CFrame, h: { number }, kn: number, an: { number }): (Vector3, CFrame)
	local cf = root * CF(leg.hip) * CFrame.Angles(RAD(h[1]), RAD(h[2]), RAD(h[3])) * CF(leg.thigh) * CFrame.Angles(RAD(kn), 0, 0)
		* CF(leg.shin) * CFrame.Angles(RAD(an[1]), RAD(an[2]), RAD(an[3]))
	return cf * leg.sole, cf.Rotation
end
Clips._legFK = legFK

-- every joint the take moves
local GET_IN_JOINTS = { "Waist", "Neck", "RightShoulder", "RightElbow", "LeftShoulder", "LeftElbow", "RightWrist", "LeftWrist",
	"RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle" }
Clips.GetInJoints = GET_IN_JOINTS

-- THE TAKE. spec = {
--   rig          Clips.rigOf's
--   start        the root at G's first frame (the vest take's last: its place, its heading), the car's frame
--   standY       the root over the soles as the set stands the copy (the ground under it = start's height - this)
--   seatRoot     the seated copy's root at the swap, seated = its joints' angles there ({ [joint] = { rx, ry, rz } })
--   N            SkydiveIntro.N.GetIn: the set's numbers (the sill, the lane, the rail)
-- }
-- Returns { clip (len, tracks, face), root = (u) -> CFrame (the car's frame), info = { ... } (the path, the pace, the steps,
-- the plants: the film's cues and the checks read it) }
function Clips.getIn(spec: any): any
	local GI, GT, SIT = Clips.GetIn, Clips.Gait, Clips.Sit
	local rig, N = spec.rig, spec.N
	local legs, arms = rig.leg, rig.arm
	local L: number = rig.legLen
	local start: CFrame = spec.start
	local seatRoot: CFrame = spec.seatRoot
	local seated = spec.seated
	local key: number = GI.Key
	local function snap(u: number): number
		return math.floor(u / key + 0.5) * key
	end

	-- the set: the seat's hip point, the sill beside it, where the copy stands to sit (S)
	local hipC = V3(0, rig.hipY, 0)
	local Cseat = seatRoot * hipC
	local thSeat0 = yawOf(seatRoot)
	local toe: number = legs.Right.toe
	local sillX = Cseat.X - N.SillOut
	local S = V3(sillX - N.HeelGap - toe, 0, Cseat.Z - N.EnterZ)
	-- (the walk goes round the open door's front corner: W1 is abeam of it, PostClear out)
	local W1 = V3(Cseat.X - N.PostOut - N.PostClear, 0, Cseat.Z - N.PostAhead)
	local P0 = V3(start.Position.X, 0, start.Position.Z)
	local look0 = flatUnit(start.LookVector)
	local th0 = math.atan2(-look0.X, -look0.Z)
	-- the ground: under the copy at the start, the car's at the sill (lift = what the set's standY leaves under this rig's soles)
	local lift = spec.standY - rig.soleDrop
	local floor0 = start.Position.Y - rig.soleDrop
	local floor1 = lift
	local Hs = rig.soleDrop + rig.hipY -- the hips' pivots over the ground, standing

	-- THE PATH, three Hermites: from the start along its own heading to a point off the nose's corner, on round the open
	-- door's front corner (W1, along the car's side), then in to the sill (S, arriving toward the car); points every little,
	-- by length
	local pts: { Vector3 }, cum: { number }, head: { number } = {}, {}, {}
	local dW1 = 0 -- (the length to W1)
	do
		local n0, n1, n2 = 50, 110, 60
		local last: Vector3? = nil
		local d = 0
		local function add(p: Vector3)
			if last then
				d += (p - last).Magnitude
			end
			table.insert(pts, p)
			table.insert(cum, d)
			last = p
		end
		local function herm(a: Vector3, m0: Vector3, b: Vector3, m1: Vector3, from: number, n: number)
			for i = from, n do
				local x = i / n
				local x2, x3 = x * x, x * x * x
				add(a * (2 * x3 - 3 * x2 + 1) + m0 * (x3 - 2 * x2 + x) + b * (-2 * x3 + 3 * x2) + m1 * (x3 - x2))
			end
		end
		local diag = V3(-1, 0, 1).Unit
		local NC = V3(N.Corner.X, 0, N.Corner.Z) + V3(-1, 0, -1).Unit * N.CornerClear -- (off the nose's corner)
		local c0, c1, c2 = (NC - P0).Magnitude, (W1 - NC).Magnitude, (S - W1).Magnitude
		herm(P0, look0 * (N.K0 * c0), NC, diag * (N.K1 * c0), 0, n0)
		herm(NC, diag * (N.K2 * c1), W1, V3(0, 0, 1) * (N.K3 * c1), 1, n1)
		dW1 = d
		herm(W1, V3(0, 0, 1) * (N.K4 * c2), S, V3(1, 0, 0) * (N.K5 * c2), 1, n2)
		-- the heading at each point (central differences), unwrapped from the start's
		local prev = th0
		for i = 1, #pts do
			local a, b = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
			local t = b - a
			local th = if t.Magnitude > 1e-6 then math.atan2(-t.X, -t.Z) else prev
			th = prev + wrapPi(th - prev)
			head[i] = th
			prev = th
		end
		head[1] = th0
	end
	local D: number = cum[#cum]
	local dQ: number = dW1 + N.TurnAfter -- (the walk proper ends here: from here to S the body turns its back to the seat)
	local function pathAt(d: number): (Vector3, number)
		local m = #cum
		if d <= 0 then
			return pts[1], head[1]
		elseif d >= D then
			return pts[m], head[m]
		end
		local lo, hi = 1, m
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			if cum[mid] <= d then
				lo = mid
			else
				hi = mid
			end
		end
		local x = (d - cum[lo]) / math.max(1e-9, cum[hi] - cum[lo])
		return pts[lo]:Lerp(pts[hi], x), head[lo] + (head[hi] - head[lo]) * x
	end

	-- THE PACE: up over Ta, the cruise, down over Td to rest at S at Rest
	local Ta: number, Td: number, Rest: number = GI.Ta, GI.Td, GI.Rest
	local vmax = D / (Rest - (Ta + Td) / 2)
	local function dist(u: number): number
		if u <= 0 then
			return 0
		elseif u < Ta then
			local x = u / Ta
			return vmax * Ta * (x * x * x - x * x * x * x / 2)
		elseif u <= Rest - Td then
			return vmax * (u - Ta / 2)
		elseif u < Rest then
			local y = (Rest - u) / Td
			return D - vmax * Td * (y * y * y - y * y * y * y / 2)
		end
		return D
	end
	local function speed(u: number): number
		if u <= 0 or u >= Rest then
			return 0
		elseif u < Ta then
			return vmax * smooth(u / Ta)
		elseif u <= Rest - Td then
			return vmax
		end
		return vmax * smooth((Rest - u) / Td)
	end
	-- the walk's root over the ground: where, its heading (the path's until TurnAfter studs past W1, then round to its back
	-- to the seat by S), how far along
	local dA = dQ
	local _, thA = pathAt(dA)
	local thEnd = thA + wrapPi(math.pi / 2 - thA) -- (facing -X: away from the car)
	local tA = 0 -- (when the walk is at dA)
	do
		local lo, hi = 0, Rest
		for _ = 1, 40 do
			local mid = (lo + hi) / 2
			if dist(mid) < dA then
				lo = mid
			else
				hi = mid
			end
		end
		tA = (lo + hi) / 2
	end
	-- (how far the turn has gone at u, 0 .. 1: by time, eased a little, so the turn has no fast middle)
	local function turnAt(u: number): number
		local x = math.clamp((u - tA) / math.max(0.1, Rest - tA), 0, 1)
		return 0.4 * x + 0.6 * smooth(x)
	end
	local function walkAt(u: number): (Vector3, number, number)
		local d = dist(u)
		local p, th = pathAt(d)
		if u > tA then
			th = thA + (thEnd - thA) * turnAt(u)
		end
		return p, th, d
	end
	local function floorAt(d: number): number
		return floor0 + (floor1 - floor0) * math.clamp(d / D, 0, 1)
	end

	-- THE GAIT'S CLOCK: phase in steps, advancing with the distance (v / step), never slower than MinCadence; the step's
	-- length is fitted (near Gait.Step x L) so the last foot is in mid swing as the root comes to rest
	local dt = 1 / 240
	local nT = math.ceil((Rest + 2) / dt)
	local function clock(Ls: number): { number }
		local phi = table.create(nT + 1, 0)
		local p = 0
		phi[1] = 0
		for i = 1, nT do
			p += math.max(speed((i - 0.5) * dt) / Ls, GT.MinCadence) * dt
			phi[i + 1] = p
		end
		return phi
	end
	local function phiAt(phi: { number }, u: number): number
		local x = math.clamp(u / dt, 0, nT)
		local i = math.min(nT - 1, math.floor(x))
		return phi[i + 1] + (phi[i + 2] - phi[i + 1]) * (x - i)
	end
	local Ls = GT.Step * L
	do
		-- (shorter steps, never longer: the next whole step + 0.45 up from what Gait.Step gives)
		local want = math.ceil(phiAt(clock(Ls), Rest) - 0.45 - 1e-6) + 0.45
		local lo, hi = Ls * 0.55, Ls
		for _ = 1, 30 do
			local mid = (lo + hi) / 2
			if phiAt(clock(mid), Rest) > want then
				lo = mid -- (too many steps: longer ones)
			else
				hi = mid
			end
		end
		Ls = (lo + hi) / 2
	end
	local phi = clock(Ls)
	local function uAtPhi(p: number): number
		if p <= 0 then
			return 0
		end
		local lo, hi = 1, nT + 1
		if phi[hi] <= p then
			return nT * dt
		end
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			if phi[mid] <= p then
				lo = mid
			else
				hi = mid
			end
		end
		return (lo - 1 + (p - phi[lo]) / math.max(1e-12, phi[hi] - phi[lo])) * dt
	end

	-- THE STEPS: step n is the right foot's when n is even; it lifts at phase n, lands Swing later, on the ground where
	-- its hip will be at Bias of its stance (the walk's root there, the foot Width of the hip's half width out, toes out)
	local w = rig.hipW * GT.Width
	local steps: { any } = {}
	do
		local n, final = 0, 0
		while n < 60 do
			local side = if n % 2 == 0 then "Right" else "Left"
			local sgn = if side == "Right" then 1 else -1
			local liftAt = snap(uAtPhi(n))
			local landAt = math.max(snap(uAtPhi(n + GT.Swing)), liftAt + 3 * key)
			local um = uAtPhi(n + GT.Swing + (2 - GT.Swing) * GT.Bias)
			local p, th, d = walkAt(um)
			local pos = p + CFrame.Angles(0, th, 0) * V3(sgn * w, 0, 0)
			table.insert(steps, { n = n, side = side, lift = liftAt, land = landAt, pos = V3(pos.X, floorAt(d), pos.Z), yaw = th - sgn * RAD(GT.ToeOut), d = d })
			final = if D - d <= 0.02 * L then final + 1 else 0 -- (its plant is the standing spot at the sill)
			if final >= 2 then
				break
			end
			n += 1
		end
	end
	local lastLand: number = steps[#steps].land
	-- each foot's row of steps
	local bySide: { [string]: { any } } = { Right = {}, Left = {} }
	for _, st in steps do
		table.insert(bySide[st.side], st)
	end
	-- the feet leave the ground for the seat: the right first (it leads round to the pedals), the left LegGap later
	local sitLift = { Right = GI.Slide, Left = snap(GI.Slide + SIT.LegGap) }
	local sitLand = { Right = snap(GI.Seat - 0.1), Left = GI.Seat }

	-- the feet at the vest take's last pose (the take G continues): the left planted, the right a little up and forward
	local function lastOf(name: string): { number }
		local v = Clips.vest.tracks[name]
		local k = if v then v[#v] else nil
		return if k then { k[2], k[3], k[4] } else { 0, 0, 0 }
	end
	local feet0: { [string]: any } = {}
	for _, side in { "Right", "Left" } do
		local p, r = legFK(legs[side], start, lastOf(side .. "Hip"), lastOf(side .. "Knee")[1], lastOf(side .. "Ankle"))
		feet0[side] = { pos = p, yaw = yawOf(r), q = 0 }
	end
	-- (the planted one's plant: on the ground under it)
	feet0.Left.pos = V3(feet0.Left.pos.X, floor0, feet0.Left.pos.Z)

	-- where a foot is planted at u (nil while it swings): { pos (the sole's middle, flat), yaw }
	local function plantAt(side: string, u: number): any
		if u > sitLift[side] then
			return nil
		end
		local row = bySide[side]
		local cur = if side == "Left" then feet0.Left else nil
		for _, st in row do
			if u >= st.land then
				cur = st
			elseif u > st.lift then
				return nil
			end
		end
		return cur
	end

	-- THE SIT'S ROOT: the hips' middle C (the hip pivots' height), the heading, the lean back
	local CS = V3(S.X, floor1 + Hs, S.Z)
	local dy = math.max(0.02, Cseat.Y - (floor1 - legs.Right.sole.Y)) -- the seat's hips over the planted ankles
	local RfS = reachAt(legs.Right.thigh, legs.Right.shin, 25, -1)
	local back = N.SillReach * math.sqrt(math.max(0.01, RfS * RfS - dy * dy))
	local Csill = V3(S.X + back, Cseat.Y, S.Z)
	local Kc = V3(Csill.X + (Cseat.X - Csill.X) * N.SlideLead, Cseat.Y + N.SlideHop, Csill.Z)
	local recline = math.atan2(seatRoot.UpVector.Z, seatRoot.UpVector.Y) -- (the seat's lean back)
	local thSeat = thEnd + wrapPi(thSeat0 - thEnd)
	local slideLen: number = GI.Seat - GI.Slide
	local RHO = {
		{ GI.Down, 0 }, { GI.Down + (GI.Sill - GI.Down) * 0.4, RAD(SIT.LeanFwd) }, { GI.Sill, RAD(SIT.LeanSill) },
		{ GI.Slide + slideLen * SIT.LeanInAt, RAD(SIT.LeanIn) }, { GI.Seat, recline + RAD(3) }, { GI.Swap, recline },
	}
	local function walkAmount(u: number): number
		return smooth(speed(u) / (0.5 * vmax)) * (1 - smooth((u - GI.Down) / 0.2))
	end
	-- (how far the turn-in has gone, 0 .. 1: the body ducks under the raised door with it)
	local function turnAmount(u: number): number
		return smooth((u - tA) / math.max(0.1, (Rest - tA) * SIT.DuckBy))
	end
	local function planned(u: number): (Vector3, number, number)
		local p, th, d = walkAt(math.min(u, Rest))
		local sd = smooth((u - GI.Down) / (GI.Sill - GI.Down))
		local C = V3(p.X, floorAt(d) + Hs - GT.Drop * L * walkAmount(u) - SIT.Duck * L * turnAmount(u) * (1 - sd), p.Z)
		if sd > 0 then
			C += (Csill - CS) * sd
		end
		local e = smooth((u - GI.Slide) / slideLen) ^ SIT.SlidePow
		if e > 0 then
			C = Csill * ((1 - e) * (1 - e)) + Kc * (2 * e * (1 - e)) + Cseat * (e * e)
			th = thEnd + (thSeat - thEnd) * smooth((u - GI.Slide - SIT.TurnHold) / (slideLen - SIT.TurnHold))
		end
		return C, th, keyed(RHO, u)
	end

	-- THE PELVIS'S HEIGHT: as planned, but never higher than the planted legs reach (a flat foot; a heel rolled up once the
	-- hip is past it), smoothed; `sink` = what that takes off the plan at each key
	local nK = math.floor(GI.Swap / key + 0.5)
	local Rflat = reachAt(legs.Right.thigh, legs.Right.shin, GT.KneeMin + 1, -1)
	local Rheel = reachAt(legs.Right.thigh, legs.Right.shin, GT.HeelKnee, -1)
	local function rootWith(C: Vector3, th: number, rho: number): CFrame
		return CF(C) * CFrame.Angles(0, th, 0) * CFrame.Angles(rho, 0, 0) * CF(0, -rig.hipY, 0)
	end
	local sink: { number } = table.create(nK + 1, 0)
	do
		local raw: { number } = table.create(nK + 1, 0)
		for i = 0, nK do
			local u = i * key
			local C, th, rho = planned(u)
			local root = rootWith(C, th, rho)
			local limit = math.huge
			if u < GI.Slide + SIT.LegGap then
				for _, side in { "Right", "Left" } do
					local pl = plantAt(side, u)
					if pl then
						local leg = legs[side]
						local hip = root * leg.hip
						local best = -math.huge
						local fwd = CFrame.Angles(0, pl.yaw, 0) * V3(0, 0, -1)
						local past = (V3(hip.X, 0, hip.Z) - V3(pl.pos.X, 0, pl.pos.Z)):Dot(fwd)
						for _, q in { 0, -RAD(GT.HeelMax) } do
							if q == 0 or past > GT.HeelFrom * L then
								local F = footRot(pl.yaw, q)
								local toeP = pl.pos + CFrame.Angles(0, pl.yaw, 0) * V3(0, 0, -leg.toe)
								local ankle = toeP - F * V3(0, 0, -leg.toe) - F * leg.sole
								local dh = (V3(hip.X, 0, hip.Z) - V3(ankle.X, 0, ankle.Z)).Magnitude
								local R = if q == 0 then Rflat else Rheel
								if dh < R then
									best = math.max(best, ankle.Y + math.sqrt(R * R - dh * dh))
								end
							end
						end
						if best == -math.huge then
							best = hip.Y - 0.2 * L -- (out of reach whatever the height: the solve falls short, the check says so)
						end
						limit = math.min(limit, best - (hip.Y - C.Y))
					end
				end
			end
			raw[i + 1] = math.max(0, C.Y - limit)
		end
		-- an envelope over it: smoothed (passes of 1 2 1), never under what the legs need at any key (so the pelvis starts
		-- down BEFORE a foot lands far ahead, and comes up after)
		local env = table.clone(raw)
		for _ = 1, 10 do
			local nx = table.clone(env)
			for i = 2, nK do
				nx[i] = math.max(raw[i], (env[i - 1] + 2 * env[i] + env[i + 1]) / 4)
			end
			env = nx
		end
		for _ = 1, 2 do
			local nx = table.clone(env)
			for i = 2, nK do
				nx[i] = math.max(raw[i] * 0.98, (env[i - 1] + 2 * env[i] + env[i + 1]) / 4)
			end
			env = nx
		end
		for i = 1, nK + 1 do
			local u = (i - 1) * key
			-- (none at the first frame: the vest take's own height; none once the feet are off the ground)
			sink[i] = env[i] * smooth(u / 0.2) * (1 - smooth((u - GI.Slide) / (SIT.LegGap + 0.1)))
		end
	end
	local function sinkAt(u: number): number
		local x = math.clamp(u / key, 0, nK)
		local i = math.min(nK - 1, math.floor(x))
		return sink[i + 1] + (sink[i + 2] - sink[i + 1]) * (x - i)
	end
	-- THE ROOT at u s into G (the car's frame): exactly `start` at 0, exactly the seat's from the swap on
	local function rootAt(u: number): CFrame
		if u >= GI.Swap then
			return seatRoot
		end
		local C, th, rho = planned(math.max(0, u))
		local cf = rootWith(V3(C.X, C.Y - sinkAt(u), C.Z), th, rho)
		local e = smooth((u - (GI.Swap - GT.RootEase)) / GT.RootEase)
		return if e > 0 then cf:Lerp(seatRoot, e) else cf
	end
	-- the hips' own frame (level, turned as the root): what the legs swing in with
	local function hipFrame(u: number): CFrame
		local C, th = planned(u)
		return CF(C) * CFrame.Angles(0, th, 0)
	end

	-- the seated feet (the seat's root, the seated joints), in the hips' frame at the swap
	local seatFoot: { [string]: CFrame } = {}
	do
		local B1 = CF(Cseat) * CFrame.Angles(0, thSeat, 0)
		for _, side in { "Right", "Left" } do
			local p, r = legFK(legs[side], seatRoot, seated[side .. "Hip"] or { 0, 0, 0 }, (seated[side .. "Knee"] or { 0 })[1], seated[side .. "Ankle"] or { 0, 0, 0 })
			seatFoot[side] = B1:ToObjectSpace(CF(p) * r)
		end
	end

	-- THE BAKE: a key every `key` s from 0 to the swap
	local tracks: { [string]: { any } } = {}
	for _, name in GET_IN_JOINTS do
		tracks[name] = {}
	end
	local first: { [string]: { number } } = {}
	for _, name in GET_IN_JOINTS do
		first[name] = lastOf(name)
	end
	local function put(name: string, u: number, x: number, y: number, z: number)
		local tr = tracks[name]
		local p = tr[#tr]
		if p then
			-- (the same turn, written nearest the key before: no 360 degree spin between two keys)
			x += 360 * math.floor((p[2] - x) / 360 + 0.5)
			y += 360 * math.floor((p[3] - y) / 360 + 0.5)
			z += 360 * math.floor((p[4] - z) / 360 + 0.5)
		end
		table.insert(tr, { u, x, y, z, "lin" })
	end
	local pose: { [string]: any } = { Right = feet0.Right, Left = feet0.Left } -- each foot's last pose on the ground (a swing starts from it)
	local swingFrom: { [string]: any } = { Right = feet0.Right }
	local sitFrom: { [string]: CFrame } = {}
	local plants: { any } = {} -- { side, from, to, pos, yaw }: when each foot is down where (the checks, the cues)
	local open: { [string]: any } = {}
	local stats = { short = 0, heel = 0 } -- the worst miss of a planted foot (studs), the most a heel rolled (degrees)
	local railAt: Vector3 = N.Rail
	-- (the hold from the right shoulder as the hips come down at the sill, the body leaned back)
	local holdAtSill = (rootAt(GI.Sill) * CF(arms.Right.waist) * CF(arms.Right.sh)):PointToObjectSpace(railAt)

	for i = 0, nK do
		local u = i * key
		local root = rootAt(u)
		local rootYaw = yawOf(root)
		local out: { [string]: { number } } = {}
		local nrm: { [string]: number } = {}
		for _, side in { "Right", "Left" } do
			local leg = legs[side]
			local hip = root * leg.hip
			local sole: Vector3, F: CFrame
			local pl = plantAt(side, u)
			local tau = 0
			if pl then
				-- planted: flat, or the heel rolled up on the toe just far enough for the leg to reach
				local toeP = pl.pos + CFrame.Angles(0, pl.yaw, 0) * V3(0, 0, -leg.toe)
				local function ankleAt(q: number): (Vector3, CFrame)
					local Fq = footRot(pl.yaw, q)
					return toeP - Fq * V3(0, 0, -leg.toe) - Fq * leg.sole, Fq
				end
				local q = 0
				local fwd = CFrame.Angles(0, pl.yaw, 0) * V3(0, 0, -1)
				local past = (V3(hip.X, 0, hip.Z) - V3(pl.pos.X, 0, pl.pos.Z)):Dot(fwd)
				if ((ankleAt(0)) - hip).Magnitude > Rheel and past > GT.HeelFrom * L * 0.5 then
					local lo, hi = 0, -RAD(GT.HeelMax)
					if ((ankleAt(hi)) - hip).Magnitude > Rheel then
						q = hi
					else
						for _ = 1, 14 do
							local mid = (lo + hi) / 2
							if ((ankleAt(mid)) - hip).Magnitude > Rheel then
								lo = mid
							else
								hi = mid
							end
						end
						q = hi
					end
				end
				local a, Fq = ankleAt(q)
				F = Fq
				sole = a + Fq * leg.sole
				pose[side] = { pos = sole, yaw = pl.yaw, q = q }
				swingFrom[side] = pose[side]
				sitFrom[side] = hipFrame(u):ToObjectSpace(CF(sole) * Fq)
				stats.heel = math.max(stats.heel, -DEG(q))
				tau = wrapPi(pl.yaw - rootYaw)
				-- the record of this plant
				local o = open[side]
				if not o or o.pl ~= pl then
					o = { side = side, from = u, to = u, pos = pl.pos, yaw = pl.yaw, pl = pl, toe = toeP }
					open[side] = o
					table.insert(plants, o)
				end
				o.to = u
			elseif u < sitLift[side] then
				-- a walking swing: from where it left the ground to its plant, an arc; the toes down, then up, flat at the plant
				local st: any = nil
				for _, row in bySide[side] do
					if u >= row.lift and u < row.land then
						st = row
					end
				end
				local from = swingFrom[side]
				local s = math.clamp((u - st.lift) / (st.land - st.lift), 0, 1)
				local e = smooth(s)
				local span = (V3(st.pos.X, 0, st.pos.Z) - V3(from.pos.X, 0, from.pos.Z)).Magnitude
				local h = GT.Lift * L * math.clamp(span / (1.2 * Ls), 0.35, 1)
				local p = from.pos:Lerp(st.pos, e) + V3(0, h * math.sin(math.pi * s), 0)
				local yaw = from.yaw + wrapPi(st.yaw - from.yaw) * e
				local q = from.q * (1 - smooth(s / 0.45)) + RAD(GT.ToeUp) * math.sin(math.pi * math.clamp((s - 0.45) / 0.55, 0, 1))
				F = footRot(yaw, q)
				sole = p
				tau = wrapPi(yaw - rootYaw)
			else
				-- in to the seat: with the turning hips, from the ground to the seated foot, over the sill
				local x = math.clamp((u - sitLift[side]) / (sitLand[side] - sitLift[side]), 0, 1)
				local s = smooth(x)
				local l0, l1 = sitFrom[side], seatFoot[side]
				-- (about the hip's pivot, in the hips' own frame: the angle from straight down round to forward, the reach
				-- shortened on the way: the knee comes up, the foot swings out in front; the hips' turn carries it over the sill)
				local pv = V3(leg.hip.X, 0, leg.hip.Z)
				local v0, v1 = l0.Position - pv, l1.Position - pv
				local a0, a1 = math.atan2(-v0.Z, -v0.Y), math.atan2(-v1.Z, -v1.Y)
				local r0, r1 = math.sqrt(v0.Y * v0.Y + v0.Z * v0.Z), math.sqrt(v1.Y * v1.Y + v1.Z * v1.Z)
				local sa = smooth(x / SIT.LegUpBy)
				local a = a0 + (a1 - a0) * sa
				local r = r0 + (r1 - r0) * s - SIT.LegTuck * L * math.sin(math.pi * x)
				local lp = pv + V3(v0.X + (v1.X - v0.X) * s, -r * math.cos(a), -r * math.sin(a))
				local cf = hipFrame(u) * (CF(lp) * l0.Rotation:Lerp(l1.Rotation, sa))
				sole = cf.Position
				F = cf.Rotation
				tau = wrapPi(yawOf(F) - rootYaw) * (1 - s)
			end
			tau = math.clamp(tau, -RAD(50), RAD(50))
			local ankle = sole - F * leg.sole
			local al, ta, g, th, reached = twoBone(leg.thigh, leg.shin, (root * CF(leg.hip)):PointToObjectSpace(ankle), tau, -1, GT.KneeMin, GT.KneeMax)
			local shin = root.Rotation * CFrame.Angles(al, ta, g) * CFrame.Angles(th, 0, 0)
			local ax, ay, az = (shin:Inverse() * F):ToEulerAnglesXYZ()
			out[side .. "Hip"] = { DEG(al), DEG(ta), DEG(g) }
			out[side .. "Knee"] = { DEG(th), 0, 0 }
			out[side .. "Ankle"] = { DEG(ax), DEG(ay), DEG(az) }
			if pl and not reached then
				local got = legFK(leg, root, out[side .. "Hip"], DEG(th), out[side .. "Ankle"])
				stats.short = math.max(stats.short, (got - sole).Magnitude)
			end
			-- how far ahead of the root the foot is, in half steps (the arms swing from it)
			nrm[side] = math.clamp((sole - root.Position):Dot(flatUnit(root.LookVector)) / (0.5 * Ls), -1, 1)
		end

		-- the trunk, the head, the arms
		local m = walkAmount(u)
		local sitK = smooth((u - GI.Down) / 0.25)
		local _, _, dNow = walkAt(math.min(u, Rest))
		local _, thNow = pathAt(dNow)
		local _, thOn = pathAt(math.min(dQ, dNow + GT.LookAhead))
		local lookTurn = math.clamp(DEG(thOn - thNow) * GT.LookGain, -GT.LookMax, GT.LookMax) * m
		local twist = -GT.Twist * (nrm.Right - nrm.Left) / 2 * m
		-- (backing in: the head turns over the left shoulder to the seat, then forward as the body turns to the wheel)
		local lookSeat = SIT.LookSeat * turnAt(u) * (1 - smooth((u - GI.Slide) / (slideLen * 0.6)))
		local duck = math.sin(math.pi * math.clamp((u - GI.Sill + 0.15) / (slideLen * 0.75 + 0.15), 0, 1))
		local bow = SIT.DuckBow * turnAmount(u) * (1 - smooth((u - GI.Down) / (GI.Sill - GI.Down)))
		local waist = { bow - GT.Lean * m + SIT.WaistFwd * math.sin(math.pi * math.clamp((u - GI.Down) / (GI.Sill - GI.Down), 0, 1)) + SIT.WaistFwd * 0.4 * duck, twist, 0 }
		local neck = { bow * 0.6 + GT.HeadUp * m + SIT.NeckDuck * duck - DEG(keyed(RHO, u)) * 0.55 * (1 - duck * 0.3), -twist * 0.8 + lookTurn + lookSeat, 0 }
		local RS = { GT.Arm * nrm.Left * m + 3, 0, GT.ArmOut }
		local LS = { GT.Arm * nrm.Right * m + 3, 0, -GT.ArmOut }
		local RE = { GT.ElbowRest + (GT.Elbow * math.max(0, nrm.Left) + 8) * m, 0, 0 }
		local LE = { GT.ElbowRest + (GT.Elbow * math.max(0, nrm.Right) + 8) * m, 0, 0 }
		local function to(a: { number }, keys: { any }, k: number)
			for c = 1, 3 do
				local list = {}
				for _, row in keys do
					table.insert(list, { row[1], row[1 + c] })
				end
				a[c] += (keyed(list, u) - a[c]) * k
			end
		end
		-- the right arm, let go of its hold, down in front of the chest to the wheel
		local let = GI.Slide + SIT.HoldFor
		local r0 = GI.Down - SIT.ReachLead
		local wheelK = smooth((u - let) / SIT.HoldEase)
		if wheelK > 0 then
			-- (these keys whole from the letting go on: the solved hold below eases out over them)
			to(RS, { { let, 104, 20, -33 }, { let + 0.14, 92, 10, -26 }, { let + 0.3, 70, 0, -24 }, { GI.Seat, 66, 0, -30 } }, 1)
			to(RE, { { let, 115, 0, 0 }, { let + 0.14, 108, 0, 0 }, { let + 0.3, 88, 0, 0 }, { GI.Seat, 28, 0, 0 } }, 1)
		end
		if sitK > 0 then
			-- the left low and forward for balance as the hips go back, then to the wheel
			to(LS, { { GI.Down, 3, 0, -GT.ArmOut }, { GI.Sill, 30, 0, -8 }, { GI.Slide + slideLen * 0.5, 46, 0, 4 }, { GI.Seat, 62, 0, 26 } }, sitK)
			to(LE, { { GI.Down, GT.ElbowRest, 0, 0 }, { GI.Sill, 40, 0, 0 }, { GI.Slide + slideLen * 0.5, 48, 0, 0 }, { GI.Seat, 22, 0, 0 } }, sitK)
		end
		-- the right hand up to the top edge of the door's opening (the side toward the nose: ahead of the B pillar), SOLVED
		-- all the way: from where it hangs, out in front of the chest and up over the shoulder (low while it is out under
		-- the raised door's edge), on to the hold as the body leans back under it, which it keeps while the head goes in
		local reach = smooth((u - r0) / SIT.ReachEase) * (1 - wheelK)
		if reach > 0 then
			local arm = arms.Right
			local sf = root * CF(arm.waist) * CFrame.Angles(RAD(waist[1]), RAD(waist[2]), RAD(waist[3])) * CF(arm.sh)
			local hang = arm.upper + arm.fore + V3(0.12 * L, 0.04 * L, -0.12 * L) -- (the hand hanging, the elbow soft)
			local r = smooth((u - r0) / math.max(0.1, GI.Sill - 0.05 - r0))
			local q = 1 - r
			-- (the curve ends where the hold will be from the shoulder once the body has leaned back to it; the real hold
			-- takes over as the hand gets there: while the body still stands the hold is behind its back)
			local target = hang * (q * q * q) + SIT.ReachA * (L * 3 * q * q * r) + SIT.ReachB * (L * 3 * q * r * r) + holdAtSill * (r * r * r)
			target = target:Lerp(sf:PointToObjectSpace(railAt), smooth((u - (GI.Sill - 0.08)) / 0.1))
			local al, ta, g, th = twoBone(arm.upper, arm.fore, target, RAD(SIT.ArmTwist) * r, 1, 4, 140)
			local rx = DEG(al)
			if rx < -60 then
				rx += 360 -- (up and over the front, never round the back)
			end
			local want = { rx, DEG(ta), DEG(g) }
			for c = 1, 3 do
				RS[c] += (want[c] - RS[c]) * reach
			end
			RE[1] += (DEG(th) - RE[1]) * reach
		end
		out.Waist, out.Neck = waist, neck
		out.RightShoulder, out.LeftShoulder, out.RightElbow, out.LeftElbow = RS, LS, RE, LE
		out.RightWrist, out.LeftWrist = { 0, 0, 0 }, { 0, 0, 0 }

		-- out of the vest take's last pose (the trunk and arms ease from it; the legs are solved from it), on to the seat's
		local w0 = smooth(u / GT.StartEase)
		local w1 = smooth((u - (GI.Swap - GT.SeatEase)) / GT.SeatEase)
		for _, name in GET_IN_JOINTS do
			local v = out[name]
			local f = first[name]
			local legJoint = string.find(name, "Hip") ~= nil or string.find(name, "Knee") ~= nil or string.find(name, "Ankle") ~= nil
			local x, y, z = v[1], v[2], v[3]
			if i == 0 then
				x, y, z = f[1], f[2], f[3]
			elseif not legJoint and w0 < 1 then
				x, y, z = f[1] + (x - f[1]) * w0, f[2] + (y - f[2]) * w0, f[3] + (z - f[3]) * w0
			end
			if w1 > 0 then
				-- (the seat's angles, written as the turn nearest this key's: the same pose, no spin on the way to it)
				local sv = seated[name] or { 0, 0, 0 }
				local sx = sv[1] + 360 * math.floor((x - sv[1]) / 360 + 0.5)
				local sy = sv[2] + 360 * math.floor((y - sv[2]) / 360 + 0.5)
				local sz = sv[3] + 360 * math.floor((z - sv[3]) / 360 + 0.5)
				x, y, z = x + (sx - x) * w1, y + (sy - y) * w1, z + (sz - z) * w1
			end
			put(name, u, x, y, z)
		end
	end
	for _, o in plants do
		o.pl = nil
	end

	local cruise = 0
	for _, st in steps do
		if st.land > Ta and st.lift < Rest - Td then
			cruise += 1
		end
	end
	return {
		clip = {
			len = GI.Len,
			tracks = tracks,
			face = {
				{ 0, look(nil, 0.6, nil, 0.2) }, { 0.6, look(nil, 0.3, nil, 0.3) }, { GI.DoorOpen + 0.4, look(nil, nil, 0.4, 0.5) },
				{ GI.Down, look(nil, 0.3, nil, 0.3) }, { GI.Slide + 0.2, look(0.1, 0.4) }, { GI.Seat, look(nil, nil, 0.3, 0.6) },
				{ GI.Swap, look(nil, 0.4, nil, 0.6) }, { GI.Len, look(nil, 0.5, nil, 0.4) },
			},
		},
		root = rootAt,
		info = {
			length = D, toQ = dQ, vmax = vmax, step = Ls, leg = L, steps = steps, plants = plants, lastLand = lastLand,
			S = S, W1 = W1, sillX = sillX, Csill = Csill, Cseat = Cseat, rail = railAt, floor0 = floor0, floor1 = floor1,
			short = stats.short, heel = stats.heel, sink = sink, sitLift = sitLift, sitLand = sitLand, cruiseSteps = cruise,
			dist = dist, speed = speed, walkAt = walkAt, pathAt = pathAt, tA = tA,
		},
	}
end

---------------------------------------------------------------------------------------------------------------------
-- THE DRIVER (seated: DriverPose's hands-on-the-yoke pose is the base; these are small moves over it)
---------------------------------------------------------------------------------------------------------------------
-- ev = { start, contact?, release?, sky, top }: film seconds. One take from `start` (the first shot the driver is in) to the
-- hold: the same instant on both sides of every cut. Arms are left at the base pose (on the yoke) throughout.
-- (V5 2026-11-28: RING RUN's glance at the call, Clips.Call and ev.call, gone with shot E1)
function Clips.seat(ev: any): any
	local s, sky, top = ev.start, ev.sky, ev.top
	local neck, waist, offset = {}, {}, {}
	local face = {}
	local function key(track: { any }, t: number, x: number, y: number, z: number, ease: string?)
		if #track == 0 or t > track[#track][1] + 1e-4 then
			table.insert(track, { t, x, y, z, ease })
		end
	end
	-- eyes on the runway: a small correction now and then
	key(neck, s, 0, 3, 0)
	key(waist, s, 0, 0, 0)
	key(offset, s, 0, 0, 0)
	table.insert(face, { s, look(nil, 0.5) })
	local c, r = ev.contact, ev.release
	if c and r then
		key(neck, c - 0.6, 0, -3, 0)
		key(neck, c - 0.05, -2, 0, 0)
		key(waist, c - 0.05, 2, 0, 0)
		-- the slam into the mat: thrown forward against the belt, the head nods with it
		key(offset, c, 0, 0, 0)
		key(offset, c + 0.1, 0, -0.12, -0.08, "out")
		key(neck, c + 0.12, -14, 0, 0, "out")
		key(waist, c + 0.12, -7, 0, 0, "out")
		table.insert(face, { c, look(nil, 0.5) })
		table.insert(face, { c + 0.15, look(0.55, nil, 0.9) })
		-- sunk with the castle, then flung: pressed back into the seat
		key(offset, c + 0.32, 0, -0.18, 0)
		key(neck, c + 0.32, -6, 0, 0)
		key(waist, c + 0.32, -3, 0, 0)
		key(offset, r + 0.05, 0, 0.04, 0.06, "out")
		key(neck, r + 0.1, 10, 0, 0, "out")
		key(waist, r + 0.1, 7, 0, 0, "out")
		table.insert(face, { r + 0.1, look(0.85, nil, 1) })
		key(offset, r + 0.6, 0, 0, 0)
		key(neck, r + 0.7, 6, 4, 0)
		key(waist, r + 0.7, 4, 0, 0)
	else
		-- (jets: the lift is gentle) a look out of the side window at the ground going away
		key(neck, s + 0.8, -6, 18, 0)
		key(neck, s + 1.8, -10, 24, 0)
		table.insert(face, { s + 1.0, look(0.2, nil, 0.6) })
	end
	-- the climb: a grin, the head back a little
	key(neck, sky, 4, 0, 0)
	key(waist, sky, 4, 0, 0)
	key(offset, sky, 0, 0, 0)
	table.insert(face, { sky + 0.3, look(0.1, nil, 0.3, 0.8) })
	-- the top: a look down past the door at the sea, then the hold's small moves (a loop of 4 s from top + 2)
	key(neck, top - 0.4, -4, 6, 0)
	key(neck, top + 0.6, -12, 22, 0)
	key(waist, top + 0.6, 2, 0, 0)
	table.insert(face, { top, look(0.15, nil, 0.7, 0.4) })
	local loopFrom = top + 2
	key(neck, loopFrom, -10, 18, 0)
	key(neck, loopFrom + 1, -14, 26, 0)
	key(neck, loopFrom + 2, -9, 10, 0)
	key(neck, loopFrom + 3, -13, 24, 0)
	key(neck, loopFrom + 4, -10, 18, 0)
	key(waist, loopFrom, 2, 0, 0)
	key(waist, loopFrom + 2, 3, 2, 0)
	key(waist, loopFrom + 4, 2, 0, 0)
	table.insert(face, { loopFrom, look(0.1, nil, 0.5, 0.5) })
	return {
		len = loopFrom + 4, loopFrom = loopFrom, loopLen = 4,
		tracks = { Neck = neck, Waist = waist, Offset = offset },
		face = face,
	}
end

-- the film time a seat take is played at: straight through, then its last 4 s again and again (the hold)
function Clips.seatTime(clip: any, t: number): number
	if t <= clip.loopFrom then
		return t
	end
	return clip.loopFrom + (t - clip.loopFrom) % clip.loopLen
end

return Clips
