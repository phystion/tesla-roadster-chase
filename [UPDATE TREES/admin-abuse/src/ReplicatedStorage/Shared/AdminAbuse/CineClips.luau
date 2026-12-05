--!strict
-- CineClips: the cinematic's character animation as keyframe tables. Each clip: { len, loop?, tracks = { Joint = keys } }
-- with keys { time (s, in the shot), rx, ry, rz, ease? } in DEGREES, on top of the rig's base pose (CineRig). A joint with no
-- track stays at base. Offset is a special track: { time, x, y, z, ease? } in studs, the root's own shift.
-- Sign notes, measured on an R15 in this game (DriverPose): +rx on a hip swings the thigh forward, on the neck tips the head
-- back, on an ankle points the toes down, on a shoulder lifts the arm forward; +ry turns left (waist, neck); on a shoulder +rz
-- swings the limb toward the character's right. Elbows and knees bend one way: +rx at the elbow, -rx at the knee.
-- face = { { time, { JawDrop = 0.6, ... } }, ... }: a dynamic head's FaceControls (0..1), eased between keys; every avatar's default
-- head has them. A classic head just ignores them.

local Clips = {}

-- Faces used more than once
local function both(name: string, v: number, into: { [string]: number }?): { [string]: number }
	local t = into or {}
	t["Left" .. name] = v
	t["Right" .. name] = v
	return t
end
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

-- The right arm with the phone at his ear (found by forward kinematics on the chief's rig: the hand 0.92 out from the head's centre).
local PHONE_EAR = { 60, 30, 65 } -- elbow out to the side, so the arm doesn't stand between the lens and his face
local PHONE_ELBOW = 135

---------------------------------------------------------------------------------------------
-- The driver (base: DriverPose hands on the yoke)
---------------------------------------------------------------------------------------------
Clips.driverAhead = { -- 01: eyes on the road, a small correction of the wheel
	len = 2.04,
	tracks = {
		Neck = { { 0, 0, 4, 0 }, { 0.8, 0, -2, 0 }, { 2.04, -2, 2, 0 } },
		Waist = { { 0, 0, 0, 0 }, { 1, 0, 2, 1 }, { 2.04, 0, -1, 0 } },
	},
	face = { { 0, look(nil, 0.35) }, { 2.04, look(nil, 0.35) } },
}
Clips.driverEyes = { -- "eyes": close on the face: he's seen his way out: brows down, leans into it
	len = 1.25,
	tracks = {
		Neck = { { 0, 0, 0, 0 }, { 0.45, -2, 4, 0 }, { 0.85, -7, 0, 0 }, { 1.25, -8, 0, 0 } },
		Waist = { { 0, 0, 0, 0 }, { 0.85, 6, 0, 0 }, { 1.25, 8, 0, 0 } },
	},
	face = { { 0, look(nil, 0.5) }, { 0.85, look(nil, 1) }, { 1.25, look(nil, 1) } },
}
Clips.driverLookBack = { -- "lookback": over his right shoulder (toward the lens) at the wreck, a smile; forward again; his head snaps back: shocked
	len = 2.7,
	tracks = {
		Neck = { { 0, 0, -30, 0 }, { 0.25, -2, -60, 0, "out" }, { 1.2, -1, -64, 0 }, { 1.5, 0, -6, 0 }, { 1.62, -2, 0, 0 }, { 1.82, 9, 0, 0, "snap" }, { 2.7, 11, 2, 0 } },
		Waist = { { 0, 0, -8, 0 }, { 0.25, 0, -16, 0, "out" }, { 1.2, 0, -16, 0 }, { 1.5, 0, 0, 0 }, { 1.82, -7, 0, 0, "snap" }, { 2.7, -8, 0, 0 } },
	},
	face = {
		{ 0, look(0.1, nil, 0.4) }, { 0.5, look(nil, nil, nil, 0.6) }, { 1.3, look(nil, nil, nil, 0.7) }, { 1.62, look(0.1, nil, 0.6) }, { 1.85, look(0.9, nil, 1) }, { 2.7, look(1, nil, 1) },
	},
}
Clips.driverShockHold = { -- "whoa", beyond the friend: still shocked
	len = 0.96,
	tracks = {
		Neck = { { 0, 11, 2, 0 }, { 0.96, 9, -2, 0 } },
		Waist = { { 0, -8, 0, 0 }, { 0.96, -6, 0, 0 } },
	},
	face = { { 0, look(1, nil, 1) }, { 0.96, look(1, nil, 1) } },
}
Clips.driverFocus = { -- close on the face: a glance at the mirror, back to the road
	len = 2.71,
	tracks = {
		Neck = { { 0, 0, 0, 0 }, { 0.5, -2, 4, 0 }, { 1.0, -2, 4, 0 }, { 1.35, -6, -14, 0 }, { 1.75, -6, -14, 0 }, { 2.1, -1, 2, 0 }, { 2.71, 0, 0, 0 } },
		Waist = { { 0, 0, 0, 0 }, { 2.71, 3, 0, 0 } },
	},
	face = { { 0, look(nil, 0.5) }, { 1.35, look(nil, 0.8) }, { 2.71, look(nil, 0.5) } },
}
Clips.driverCheck = { -- 05: over his right shoulder and back: turns toward the lens, so it's his face we see
	len = 1.25,
	tracks = {
		Neck = { { 0, 0, 0, 0 }, { 0.28, -2, -58, 0, "out" }, { 0.78, -2, -62, 0 }, { 1.1, 0, -6, 0 } , { 1.25, 0, 0, 0 } },
		Waist = { { 0, 0, 0, 0 }, { 0.3, 0, -14, 0, "out" }, { 0.8, 0, -14, 0 }, { 1.15, 0, 0, 0 } },
	},
	face = { { 0, look(nil, 0.4) }, { 0.3, look(0.2, nil, 0.6) }, { 1.25, look(nil, 0.4) } },
}
Clips.driverRelief = { -- 14
	len = 0.88,
	tracks = {
		Neck = { { 0, 0, 0, 0 }, { 0.3, 2, -22, 0 }, { 0.65, 2, -22, 0 }, { 0.88, 0, -6, 0 } },
	},
	face = { { 0, look(nil, nil, nil, 0.1) }, { 0.3, look(nil, nil, nil, 0.7) }, { 0.88, look(nil, nil, nil, 0.5) } },
}
Clips.driverSet = { -- "set": the long beat before the flip: the shock goes, his jaw shuts, he leans in; a look at the friend, a smile; back to the road, set
	-- (11-06: the lean stays small, 2-3, and the arms hold the yoke through it: at 9-11 the hands floated 0.3 behind it, and "pull" starts from here.
	-- tools/pull_fit.lua: the hands within 0.06 of the base pose's on every key and between them, the user's avatar and the stand-in)
	len = 2.4,
	tracks = {
		Waist = { { 0, -4, 0, 0 }, { 0.7, 2, 0, 0 }, { 1.45, 3, 0, 0 }, { 2.4, 2, 0, 0 } },
		RightShoulder = { { 0, -11, 0, 0 }, { 0.7, 4, 0, 0 }, { 1.45, 4, 0, 0 }, { 2.4, 4, 0, 0 } },
		LeftShoulder = { { 0, -11, 0, 0 }, { 0.7, 4, 0, 0 }, { 1.45, 4, 0, 0 }, { 2.4, 4, 0, 0 } },
		RightElbow = { { 0, 25, 0, 0 }, { 0.7, -10, 0, 0 }, { 1.45, -11, 0, 0 }, { 2.4, -10, 0, 0 } },
		LeftElbow = { { 0, 25, 0, 0 }, { 0.7, -10, 0, 0 }, { 1.45, -11, 0, 0 }, { 2.4, -10, 0, 0 } },
		Neck = { { 0, 6, 2, 0 }, { 0.6, 0, 0, 0 }, { 1.2, -6, 0, 0 }, { 1.42, -6, -20, 0, "out" }, { 1.8, -6, -22, 0 }, { 2.02, -8, 0, 0, "out" }, { 2.4, -9, 0, 0 } },
	},
	face = {
		{ 0, look(0.6, nil, 0.8) }, { 0.5, look(0.1, 0.7) }, { 1.15, look(nil, 1) }, { 1.45, look(nil, 0.6, nil, 0.35) }, { 1.85, look(nil, 0.6, nil, 0.55) },
		{ 2.1, look(nil, 1, nil, 0.4) }, { 2.4, look(nil, 1, nil, 0.3) },
	},
}
Clips.driverPull = { -- "pull" (user 11-06: "closeup when driving we can see the player pull up the wheel and the car start to go up"): from driverSet's last
	-- pose, a beat, then he hauls the yoke back (0.2-0.6, the yoke sliding 0.3 toward him with it: Shots.YokePull, the same easing), leaning back into it;
	-- the car lifts at 0.7: chin up, a grin. tools/pull_fit.lua: both hands within 0.05 of the moving yoke all the way, the user's avatar and the stand-in
	len = 1.0,
	tracks = {
		Waist = { { 0, 2, 0, 0 }, { 0.2, 2, 0, 0 }, { 0.6, 12, 0, 0 }, { 1.0, 13, 0, 0 } },
		RightShoulder = { { 0, 4, 0, 0 }, { 0.2, 4, 0, 0 }, { 0.6, -12, 0, 0 }, { 1.0, -9, 0, 0 } },
		LeftShoulder = { { 0, 4, 0, 0 }, { 0.2, 4, 0, 0 }, { 0.6, -12, 0, 0 }, { 1.0, -9, 0, 0 } },
		RightElbow = { { 0, -10, 0, 0 }, { 0.2, -10, 0, 0 }, { 0.6, 16, 0, 0 }, { 1.0, 9, 0, 0 } },
		LeftElbow = { { 0, -10, 0, 0 }, { 0.2, -10, 0, 0 }, { 0.6, 16, 0, 0 }, { 1.0, 9, 0, 0 } },
		Neck = { { 0, -9, 0, 0 }, { 0.2, -9, 0, 0 }, { 0.6, -3, 0, 0 }, { 1.0, 7, 0, 0, "out" } },
	},
	face = { { 0, look(nil, 1, nil, 0.3) }, { 0.6, look(0.05, 1, nil, 0.45) }, { 0.85, look(0.12, 0.7, 0.25, 0.75) }, { 1.0, look(0.12, 0.6, 0.3, 0.8) } },
}
Clips.driverDrift = { -- exterior close-ups: working the wheel
	len = 1.2, loop = true,
	tracks = {
		Waist = { { 0, 0, 0, -3 }, { 0.6, 0, 0, 3 }, { 1.2, 0, 0, -3 } },
		Neck = { { 0, 0, 6, 0 }, { 0.6, 0, -6, 0 }, { 1.2, 0, 6, 0 } },
	},
}
-- The float (user 11-06: "When the car is in air and we see the 2 lose gravity, they clip though the ceiling fix that"): a seated head is right under the
-- glass already (DriverPose fits most to 0.04 under it), so the lift is only what each person's own room allows (CineDirector, rig.room), the head
-- hardly tips back (a box of hair tipped back rises), and the arms float up and forward inside the cabin, never out through the roof or the doors
-- (tools/rig_check.lua: every part against the glass and the cabin's sides, frame by frame).
Clips.driverFloat = { -- 23: weightless, hands drift off the wheel
	len = 1.13,
	tracks = {
		Offset = { { 0, 0, 0, 0 }, { 0.5, 0, 0.3, 0.05 }, { 1.13, 0, 0.42, 0.08 } },
		Waist = { { 0, 0, 0, 0 }, { 1.13, -6, 0, 0 } },
		Neck = { { 0, 0, 0, 0 }, { 0.4, 2, 3, 0 }, { 1.13, 2, -5, 0 } },
		RightShoulder = { { 0, 0, 0, 0 }, { 0.5, 10, 0, 7 }, { 1.13, 20, 0, 14 } },
		LeftShoulder = { { 0, 0, 0, 0 }, { 0.5, 8, 0, 6 }, { 1.13, 16, 0, 12 } },
		RightElbow = { { 0, 0, 0, 0 }, { 1.13, 22, 0, 0 } },
		LeftElbow = { { 0, 0, 0, 0 }, { 1.13, 30, 0, 0 } },
		RightHip = { { 0, 0, 0, 0 }, { 1.13, 12, 0, 4 } },
		LeftHip = { { 0, 0, 0, 0 }, { 1.13, 18, 0, -4 } },
		RightKnee = { { 0, 0, 0, 0 }, { 1.13, -10, 0, 0 } },
		LeftKnee = { { 0, 0, 0, 0 }, { 1.13, 8, 0, 0 } },
	},
	face = { { 0, look(0.2, nil, 0.4) }, { 0.5, look(0.75, nil, 1) }, { 1.13, look(0.85, nil, 1) } },
}
Clips.driverLand = { -- 27: slammed down, comes up breathing, a grin at the friend
	len = 1.75,
	tracks = {
		Offset = { { 0, 0, 0.5, 0 }, { 0.09, 0, -0.24, 0, "in" }, { 0.3, 0, 0.1, 0 }, { 0.6, 0, -0.03, 0 }, { 0.9, 0, 0, 0 } },
		Neck = { { 0, 4, 0, 0 }, { 0.12, -20, 0, 0, "in" }, { 0.42, 6, 0, 0 }, { 0.8, -2, 0, 0 }, { 1.38, 0, 6, 0 }, { 1.75, 2, 8, 0 } },
		Waist = { { 0, -4, 0, 0 }, { 0.12, 12, 0, 0, "in" }, { 0.5, 2, 0, 0 }, { 1.38, 0, 0, 0 }, { 1.75, 0, 2, 0 } },
	},
	face = { { 0, look(0.7, nil, 0.8) }, { 0.14, look(0.15, 0.8) }, { 0.7, look(0.3, 0.2) }, { 1.38, look(0.1, nil, nil, 0.6) }, { 1.75, look(0.15, nil, nil, 0.8) } },
}
Clips.driverIdle = { len = 2, loop = true, tracks = { Neck = { { 0, 0, 2, 0 }, { 1, 0, -2, 0 }, { 2, 0, 2, 0 } } } }

---------------------------------------------------------------------------------------------
-- The friend (base: DriverPose passenger, arms in the lap)
---------------------------------------------------------------------------------------------
Clips.friendLookBack = { -- 01: twisted round, looking out the back, an arm over the seat
	len = 2.04,
	tracks = {
		Waist = { { 0, 2, 34, 0 }, { 1.2, 2, 46, 0 }, { 2.04, 2, 40, 0 } },
		Neck = { { 0, -4, 38, 0 }, { 0.9, -2, 56, 0 }, { 1.5, -2, 56, 0 }, { 2.04, -2, 40, 0 } },
		LeftShoulder = { { 0, 62, 0, -34 }, { 2.04, 66, 0, -38 } },
		LeftElbow = { { 0, 40, 0, 0 }, { 2.04, 34, 0, 0 } },
		RightShoulder = { { 0, 30, 0, 10 }, { 2.04, 30, 0, 12 } },
	},
	face = { { 0, look(0.2, nil, 0.5) }, { 2.04, look(0.3, nil, 0.7) } },
}
Clips.friendGrab = { -- 07: an arm up on the grab handle, riding the drift
	len = 1.25,
	tracks = {
		RightShoulder = { { 0, 96, 0, 22 }, { 0.2, 130, 0, 40, "out" }, { 1.25, 134, 0, 42 } },
		RightElbow = { { 0, 30, 0, 0 }, { 0.2, 56, 0, 0, "out" }, { 1.25, 60, 0, 0 } },
		Waist = { { 0, 0, 0, 2 }, { 0.5, 0, 0, -9 }, { 1.25, 0, 4, 6 } },
		Neck = { { 0, -2, 10, 0 }, { 0.6, -2, -6, 6 }, { 1.25, -4, 2, 0 } },
	},
	face = { { 0, look(0.2, 0.4) }, { 0.5, look(0.5, nil, 0.8) }, { 1.25, look(0.35, nil, 0.6) } },
}
Clips.friendRelief = { -- 14
	len = 0.88,
	tracks = {
		Neck = { { 0, 0, 4, 0 }, { 0.3, 2, 22, 0 }, { 0.7, 2, 24, 0 }, { 0.88, 0, 12, 0 } },
		Waist = { { 0, 0, 0, 0 }, { 0.88, -3, 6, 0 } },
	},
	face = { { 0, look(nil, nil, nil, 0.2) }, { 0.3, look(0.15, nil, nil, 0.9) }, { 0.88, look(0.1, nil, nil, 0.8) } },
}
Clips.friendWhoa = { -- 16: lights ahead: lurches forward, the near hand to the dash, eyes wide: "Oh no!" (Config.Voices FriendOhNo from 0.14 moves his mouth)
	len = 1.2,
	tracks = {
		Waist = { { 0, 0, 0, 0 }, { 0.2, 16, -4, 0, "out" }, { 0.96, 22, -6, 0 }, { 1.2, 20, -5, 0 } },
		Neck = { { 0, 0, 0, 0 }, { 0.2, -14, 0, 0, "out" }, { 0.96, -18, -4, 0 }, { 1.2, -17, -6, 0 } },
		RightShoulder = { { 0, 0, 0, 0 }, { 0.25, 40, 0, 6, "out" }, { 0.96, 44, 0, 8 }, { 1.2, 44, 0, 8 } },
		RightElbow = { { 0, 0, 0, 0 }, { 0.25, 12, 0, 0, "out" }, { 0.96, 10, 0, 0 }, { 1.2, 10, 0, 0 } },
	},
	face = { { 0, look(0.1, nil, 0.3) }, { 0.2, look(0.8, nil, 1) }, { 0.96, look(0.9, nil, 1) }, { 1.2, look(0.7, nil, 1) } },
}
Clips.friendWave = { -- 18: a hand out toward the driver, "stop, stop", mouth working
	len = 0.87,
	tracks = {
		Waist = { { 0, 14, -4, 0 }, { 0.87, 16, 4, 0 } },
		Neck = { { 0, -8, 0, 0 }, { 0.4, -12, 8, 0 }, { 0.87, -8, -6, 0 } },
		LeftShoulder = { { 0, 58, 0, 14 }, { 0.14, 74, 0, -6 }, { 0.3, 72, 0, 18 }, { 0.46, 74, 0, -6 }, { 0.62, 72, 0, 18 }, { 0.87, 74, 0, -2 } },
		LeftElbow = { { 0, 12, 0, 0 }, { 0.87, 18, 0, 0 } },
		LeftWrist = { { 0, -30, 0, 0 }, { 0.87, -40, 0, 0 } },
		RightShoulder = { { 0, 34, 0, -6 }, { 0.87, 38, 0, -8 } },
		RightElbow = { { 0, 16, 0, 0 }, { 0.87, 18, 0, 0 } },
	},
	face = {
		{ 0, look(0.8, nil, 1) }, { 0.18, look(0.35, nil, 1) }, { 0.36, look(0.9, nil, 1) }, { 0.54, look(0.35, nil, 1) }, { 0.72, look(0.9, nil, 1) }, { 0.87, look(0.6, nil, 1) },
	},
}
Clips.friendPanic = { -- "set", beyond the driver, out of focus: a hand out at him, "stop, stop!", mouth going
	len = 2.4,
	tracks = {
		Waist = { { 0, 10, -2, 0 }, { 1.2, 16, 2, 0 }, { 2.4, 18, 4, 0 } },
		Neck = { { 0, -6, -8, 0 }, { 0.6, -10, 8, 0 }, { 1.2, -8, -10, 0 }, { 1.8, -12, 10, 0 }, { 2.4, -10, -6, 0 } },
		LeftShoulder = { { 0, 40, 0, 8 }, { 0.3, 74, 0, -6 }, { 0.6, 70, 0, 18 }, { 0.9, 74, 0, -6 }, { 1.2, 70, 0, 18 }, { 1.5, 74, 0, -6 }, { 1.8, 70, 0, 18 }, { 2.1, 74, 0, -6 }, { 2.4, 70, 0, 12 } },
		LeftElbow = { { 0, 14, 0, 0 }, { 2.4, 18, 0, 0 } },
		LeftWrist = { { 0, -30, 0, 0 }, { 2.4, -40, 0, 0 } },
		RightShoulder = { { 0, 30, 0, -6 }, { 2.4, 38, 0, -8 } },
		RightElbow = { { 0, 14, 0, 0 }, { 2.4, 18, 0, 0 } },
	},
	face = {
		{ 0, look(0.5, nil, 1) }, { 0.2, look(0.9, nil, 1) }, { 0.4, look(0.35, nil, 1) }, { 0.6, look(0.9, nil, 1) }, { 0.8, look(0.35, nil, 1) }, { 1.0, look(0.95, nil, 1) }, { 1.2, look(0.4, nil, 1) },
		{ 1.4, look(0.9, nil, 1) }, { 1.6, look(0.35, nil, 1) }, { 1.8, look(0.95, nil, 1) }, { 2.0, look(0.4, nil, 1) }, { 2.2, look(0.9, nil, 1) }, { 2.4, look(0.5, nil, 1) },
	},
}
Clips.friendFloat = { -- 23: weightless, arms floating up, eyes up at where the street went (the float's rules: see driverFloat)
	len = 1.13,
	tracks = {
		Offset = { { 0, 0, 0, 0 }, { 0.45, 0, 0.34, -0.05 }, { 1.13, 0, 0.48, -0.08 } },
		Waist = { { 0, 0, 0, 0 }, { 1.13, -5, -6, 0 } },
		Neck = { { 0, 0, 0, 0 }, { 0.35, 3, -4, 0 }, { 1.13, 3, 5, 0 } },
		RightShoulder = { { 0, 0, 0, 0 }, { 0.5, 22, 0, -30 }, { 1.13, 35, 0, -35 } },
		LeftShoulder = { { 0, 0, 0, 0 }, { 0.5, 30, 0, -14 }, { 1.13, 45, 0, -18 } },
		RightElbow = { { 0, 0, 0, 0 }, { 1.13, 40, 0, 0 } },
		LeftElbow = { { 0, 0, 0, 0 }, { 1.13, 36, 0, 0 } },
		RightHip = { { 0, 0, 0, 0 }, { 1.13, 20, 0, 6 } },
		LeftHip = { { 0, 0, 0, 0 }, { 1.13, 8, 0, -6 } },
		RightKnee = { { 0, 0, 0, 0 }, { 1.13, 12, 0, 0 } },
		LeftKnee = { { 0, 0, 0, 0 }, { 1.13, -8, 0, 0 } },
	},
	face = { { 0, look(0.3, nil, 0.5) }, { 0.45, look(0.9, nil, 1) }, { 1.13, look(1, nil, 1) } },
}
Clips.friendLand = { -- 27: slammed down, "woah" (the sound, 0.12-0.97: CineShots cue), head back in relief on "Phew!" (Config.Voices FriendPhew, 1.13-1.51,
	-- moves his mouth), then turns to the driver laughing
	len = 1.75,
	tracks = {
		Offset = { { 0, 0, 0.6, 0 }, { 0.1, 0, -0.28, 0, "in" }, { 0.32, 0, 0.12, 0 }, { 0.62, 0, -0.03, 0 }, { 0.9, 0, 0, 0 } },
		Neck = { { 0, 4, 0, 0 }, { 0.12, -24, 0, 0, "in" }, { 0.45, 6, 0, 0 }, { 0.8, -2, 0, 0 }, { 1.0, -2, 6, 0 }, { 1.25, 4, 4, 0 }, { 1.5, 3, 5, 0 }, { 1.75, -4, 9, 0 } },
		Waist = { { 0, -6, 0, 0 }, { 0.12, 14, 0, 0, "in" }, { 0.5, 2, 0, 0 }, { 1.05, -2, 2, 0 }, { 1.4, -9, 2, 0 }, { 1.75, -4, 6, 0 } },
		RightShoulder = { { 0, 30, 0, -30 }, { 0.14, 8, 0, 0, "in" }, { 1.75, 4, 0, 0 } },
		LeftShoulder = { { 0, 38, 0, -16 }, { 0.14, 8, 0, 0, "in" }, { 1.75, 4, 0, 0 } },
	},
	-- the hit, a wince, the woah's open mouth while it lasts, brows up on the phew (the voice opens the mouth), then the laugh
	face = {
		{ 0, look(0.8, nil, 0.8) }, { 0.12, look(0.45, 0.4, 0.5) }, { 0.25, look(0.75, nil, 0.9) }, { 0.7, look(0.6, nil, 0.8) },
		{ 0.97, look(0.2, nil, 0.4) }, { 1.12, look(0.15, nil, 0.7) }, { 1.5, look(0.2, nil, 0.5, 0.3) }, { 1.75, look(0.35, nil, nil, 1) },
	},
}
Clips.friendIdle = { len = 2, loop = true, tracks = { Neck = { { 0, 0, -2, 0 }, { 1, 0, 3, 0 }, { 2, 0, -2, 0 } } } }

---------------------------------------------------------------------------------------------
-- The chief (standing; base = nothing)
---------------------------------------------------------------------------------------------
-- A walk, one step 0.5 s: the left foot is down at 0, the right at 0.5, the period 1 s.
Clips.chiefWalk = {
	len = 1, loop = true,
	tracks = {
		LeftHip = { { 0, 24, 0, 0, "lin" }, { 0.5, -22, 0, 0 }, { 1, 24, 0, 0 } },
		RightHip = { { 0, -22, 0, 0, "lin" }, { 0.5, 24, 0, 0 }, { 1, -22, 0, 0 } },
		LeftKnee = { { 0, -4, 0, 0, "lin" }, { 0.25, -10, 0, 0 }, { 0.5, -18, 0, 0 }, { 0.75, -52, 0, 0 }, { 1, -4, 0, 0 } },
		RightKnee = { { 0, -18, 0, 0, "lin" }, { 0.25, -52, 0, 0 }, { 0.5, -4, 0, 0 }, { 0.75, -10, 0, 0 }, { 1, -18, 0, 0 } },
		LeftAnkle = { { 0, -14, 0, 0, "lin" }, { 0.2, 4, 0, 0 }, { 0.5, 22, 0, 0 }, { 0.75, 8, 0, 0 }, { 1, -14, 0, 0 } },
		RightAnkle = { { 0, 22, 0, 0, "lin" }, { 0.25, 8, 0, 0 }, { 0.5, -14, 0, 0 }, { 0.7, 4, 0, 0 }, { 1, 22, 0, 0 } },
		LeftShoulder = { { 0, -14, 0, 0 }, { 0.5, 16, 0, 0 }, { 1, -14, 0, 0 } },
		RightShoulder = { { 0, 16, 0, 0 }, { 0.5, -14, 0, 0 }, { 1, 16, 0, 0 } },
		LeftElbow = { { 0, 14, 0, 0 }, { 0.5, 26, 0, 0 }, { 1, 14, 0, 0 } },
		RightElbow = { { 0, 26, 0, 0 }, { 0.5, 14, 0, 0 }, { 1, 26, 0, 0 } },
		Waist = { { 0, 3, 6, 0 }, { 0.5, 3, -6, 0 }, { 1, 3, 6, 0 } },
		Offset = { { 0, 0, -0.12, 0 }, { 0.25, 0, 0.06, 0 }, { 0.5, 0, -0.12, 0 }, { 0.75, 0, 0.06, 0 }, { 1, 0, -0.12, 0 } },
	},
}
-- The same walk, slower: a foot down every 0.8 s (user: "he needs to walk in slower to adjust").
local function slowed(clip: any, k: number): any
	local tracks = {}
	for joint, keys in clip.tracks do
		local list = {}
		for _, key in keys do
			local c = table.clone(key)
			c[1] = key[1] * k
			table.insert(list, c)
		end
		tracks[joint] = list
	end
	return { len = clip.len * k, loop = clip.loop, tracks = tracks }
end
Clips.chiefWalkSlow = slowed(Clips.chiefWalk, 1.6)
Clips.chiefArh = { -- 32: the shout ("Ugh!")
	len = 0.62,
	tracks = {
		Waist = { { 0, 2, 0, 0 }, { 0.12, 14, 0, 0, "snap" }, { 0.62, 10, 0, 0 } },
		Neck = { { 0, 6, 0, 0 }, { 0.12, -10, 0, 0, "snap" }, { 0.45, -6, 3, 0 }, { 0.62, -6, -3, 0 } },
		LeftShoulder = { { 0, 10, 0, -10 }, { 0.14, 34, 0, -28, "snap" }, { 0.62, 38, 0, -28 } },
		RightShoulder = { { 0, 10, 0, 10 }, { 0.14, 34, 0, 28, "snap" }, { 0.62, 38, 0, 28 } },
		LeftElbow = { { 0, 20, 0, 0 }, { 0.14, 80, 0, 0, "snap" }, { 0.62, 88, 0, 0 } },
		RightElbow = { { 0, 20, 0, 0 }, { 0.14, 80, 0, 0, "snap" }, { 0.62, 88, 0, 0 } },
	},
}
Clips.chiefRant = { -- 33: "You still haven't got that car!?" jabbing at them
	len = 2.7,
	tracks = {
		Waist = { { 0, 8, 0, 0 }, { 0.5, 12, 8, 0 }, { 1.0, 8, -8, 0 }, { 1.5, 12, 6, 0 }, { 2.1, 10, -4, 0 }, { 2.7, 6, 0, 0 } },
		Neck = { { 0, -6, 0, 0 }, { 0.5, -8, 12, 0 }, { 1.0, -4, -14, 0 }, { 1.5, -8, 10, 0 }, { 2.1, -6, -8, 0 }, { 2.7, -2, 0, 0 } },
		RightShoulder = { { 0, 34, 0, 20 }, { 0.3, 86, 0, 2, "snap" }, { 0.55, 72, 0, 2 }, { 0.8, 88, 0, -6, "snap" }, { 1.05, 72, 0, -6 }, { 1.35, 90, 0, 10, "snap" }, { 1.65, 74, 0, 10 }, { 1.95, 90, 0, 2, "snap" }, { 2.3, 70, 0, 2 }, { 2.7, 24, 0, 10 } },
		RightElbow = { { 0, 70, 0, 0 }, { 0.3, 14, 0, 0, "snap" }, { 0.55, 32, 0, 0 }, { 0.8, 12, 0, 0, "snap" }, { 1.05, 34, 0, 0 }, { 1.35, 12, 0, 0, "snap" }, { 1.65, 34, 0, 0 }, { 1.95, 12, 0, 0, "snap" }, { 2.3, 34, 0, 0 }, { 2.7, 30, 0, 0 } },
		LeftShoulder = { { 0, 30, 0, -22 }, { 2.7, 10, 0, -12 } },
		LeftElbow = { { 0, 70, 0, 0 }, { 2.7, 30, 0, 0 } },
	},
}
Clips.chiefPhone = { -- 34: hand into the jacket, phone out, thumb, up to the ear (the hand is at the jacket's front when the phone shows, CineShots phoneFrom
	-- 0.72: until 11-06 it stopped 0.58 in front of it and the phone came out of thin air; tools/rig_check.lua reads where it is)
	len = 2.2,
	tracks = {
		RightShoulder = { { 0, 20, 0, 6 }, { 0.4, 8, 0, -48 }, { 0.75, 5, 0, -50 }, { 1.05, 28, 0, -14 }, { 1.5, 28, 0, -14 }, { 1.9, PHONE_EAR[1], PHONE_EAR[2], PHONE_EAR[3] }, { 2.2, PHONE_EAR[1], PHONE_EAR[2], PHONE_EAR[3] } },
		RightElbow = { { 0, 30, 0, 0 }, { 0.4, 128, 0, 0 }, { 0.75, 135, 0, 0 }, { 1.05, 88, 0, 0 }, { 1.5, 88, 0, 0 }, { 1.9, PHONE_ELBOW, 0, 0 }, { 2.2, PHONE_ELBOW, 0, 0 } },
		Neck = { { 0, -2, 0, 0 }, { 0.5, 12, 0, 0 }, { 1.2, 22, 0, 0 }, { 1.55, 20, 0, 0 }, { 1.95, 2, -6, -8 }, { 2.2, 0, -8, -10 } },
		Waist = { { 0, 4, 0, 0 }, { 2.2, 3, -6, 0 } },
		LeftShoulder = { { 0, 6, 0, -6 }, { 1.2, 24, 0, 18 }, { 1.55, 24, 0, 18 }, { 1.95, 4, 0, -6 }, { 2.2, 10, 0, -8 } },
		LeftElbow = { { 0, 14, 0, 0 }, { 1.2, 95, 0, 0 }, { 1.55, 95, 0, 0 }, { 1.95, 16, 0, 0 }, { 2.2, 20, 0, 0 } },
	},
	face = { { 0, look(nil, 0.6) }, { 2.2, look(nil, 0.9) } },
}
Clips.chiefOnPhone = { -- 35: "Call backup and get the CIA!"
	len = 2.08,
	tracks = {
		RightShoulder = { { 0, PHONE_EAR[1], PHONE_EAR[2], PHONE_EAR[3] }, { 2.08, PHONE_EAR[1], PHONE_EAR[2], PHONE_EAR[3] } },
		RightElbow = { { 0, PHONE_ELBOW, 0, 0 }, { 2.08, PHONE_ELBOW, 0, 0 } },
		Neck = { { 0, 0, -8, -10 }, { 0.4, -6, -4, -10 }, { 0.9, 4, -10, -10 }, { 1.4, -6, -4, -10 }, { 2.08, 0, -8, -10 } },
		Waist = { { 0, 5, -6, 0 }, { 0.9, 8, -2, 0 }, { 2.08, 6, -6, 0 } },
		LeftShoulder = { { 0, 10, 0, -8 }, { 0.5, 46, 0, 4 }, { 0.8, 40, 0, 4 }, { 1.1, 48, 0, 4 }, { 1.5, 42, 0, 4 }, { 2.08, 20, 0, -6 } },
		LeftElbow = { { 0, 20, 0, 0 }, { 0.5, 74, 0, 0 }, { 0.8, 60, 0, 0 }, { 1.1, 78, 0, 0 }, { 1.5, 62, 0, 0 }, { 2.08, 30, 0, 0 } },
	},
	face = { { 0, look(nil, 0.9) }, { 2.08, look(nil, 0.9) } },
}
Clips.chiefPoint = { -- 36: phone still up, points at them: "You guys will get me that car!"
	len = 3.6,
	tracks = {
		RightShoulder = { { 0, PHONE_EAR[1], PHONE_EAR[2], PHONE_EAR[3] }, { 3.6, PHONE_EAR[1], PHONE_EAR[2], PHONE_EAR[3] } },
		RightElbow = { { 0, PHONE_ELBOW, 0, 0 }, { 3.6, PHONE_ELBOW, 0, 0 } },
		Waist = { { 0, 6, -6, 0 }, { 0.3, 10, 16, 0, "out" }, { 2.4, 10, 16, 0 }, { 3.6, 6, 8, 0 } },
		Neck = { { 0, 0, -8, -6 }, { 0.3, -8, 10, -4, "out" }, { 0.9, -10, 6, -4 }, { 1.5, -6, 12, -4 }, { 2.4, -8, 8, -4 }, { 3.6, -2, 2, -2 } },
		LeftShoulder = { { 0, 20, 0, -6 }, { 0.3, 90, 0, 6, "snap" }, { 0.6, 78, 0, 6 }, { 0.9, 92, 0, 2, "snap" }, { 1.2, 78, 0, 2 }, { 1.55, 94, 0, 8, "snap" }, { 1.85, 78, 0, 8 }, { 2.15, 94, 0, 2, "snap" }, { 2.5, 76, 0, 2 }, { 3.6, 30, 0, -6 } },
		LeftElbow = { { 0, 30, 0, 0 }, { 0.3, 10, 0, 0, "snap" }, { 0.6, 30, 0, 0 }, { 0.9, 8, 0, 0, "snap" }, { 1.2, 30, 0, 0 }, { 1.55, 8, 0, 0, "snap" }, { 1.85, 30, 0, 0 }, { 2.15, 8, 0, 0, "snap" }, { 2.5, 30, 0, 0 }, { 3.6, 40, 0, 0 } },
	},
	face = { { 0, look(nil, 0.9) }, { 3.6, look(nil, 1) } },
}
-- All his clips: the brows stay down through the shout and the rant too.
Clips.chiefArh.face = { { 0, look(nil, 1) }, { 0.62, look(nil, 1) } }
Clips.chiefRant.face = { { 0, look(nil, 0.9) }, { 2.7, look(nil, 0.9) } }
-- 32 + 33 in one take, for "rant" as one shot (user 11-06: no cut on "Ugh!"): the shout's first 0.31 s (the arms snap up at 0.12), then from where they
-- are the rant's jabs at the same moments as before (chiefRant's keys + 0.31), and once the line's said he settles into chiefPhone's first pose by the
-- cut at 2.26. (User 11-06: "When he pulls out his phone he flickers": the rant used to cut away on a jab's peak, arm straight out, to the phone shot
-- from nearly the same angle with his arm down: a jump in one frame. chiefArh and chiefRant on their own are no longer in a shot.)
Clips.chiefShout = {
	len = 2.26,
	tracks = {
		Waist = { { 0, 2, 0, 0 }, { 0.12, 14, 0, 0, "snap" }, { 0.31, 12.7, 0, 0 }, { 0.81, 12, 8, 0 }, { 1.31, 8, -8, 0 }, { 1.81, 12, 6, 0 }, { 2.26, 4, 0, 0 } },
		Neck = { { 0, 6, 0, 0 }, { 0.12, -10, 0, 0, "snap" }, { 0.31, -7.5, 1.8, 0 }, { 0.81, -8, 12, 0 }, { 1.31, -4, -14, 0 }, { 1.81, -8, 10, 0 }, { 2.26, -2, 0, 0 } },
		RightShoulder = {
			{ 0, 10, 0, 10 }, { 0.14, 34, 0, 28, "snap" }, { 0.31, 35, 0, 28 }, { 0.61, 86, 0, 2, "snap" }, { 0.86, 72, 0, 2 }, { 1.11, 88, 0, -6, "snap" }, { 1.36, 72, 0, -6 },
			{ 1.66, 90, 0, 10, "snap" }, { 1.96, 70, 0, 10 }, { 2.26, 20, 0, 6 },
		},
		RightElbow = {
			{ 0, 20, 0, 0 }, { 0.14, 80, 0, 0, "snap" }, { 0.31, 82, 0, 0 }, { 0.61, 14, 0, 0, "snap" }, { 0.86, 32, 0, 0 }, { 1.11, 12, 0, 0, "snap" }, { 1.36, 34, 0, 0 },
			{ 1.66, 12, 0, 0, "snap" }, { 1.96, 34, 0, 0 }, { 2.26, 30, 0, 0 },
		},
		LeftShoulder = { { 0, 10, 0, -10 }, { 0.14, 34, 0, -28, "snap" }, { 0.31, 35, 0, -28 }, { 1.9, 18, 0, -16 }, { 2.26, 6, 0, -6 } },
		LeftElbow = { { 0, 20, 0, 0 }, { 0.14, 80, 0, 0, "snap" }, { 0.31, 82, 0, 0 }, { 1.9, 44, 0, 0 }, { 2.26, 14, 0, 0 } },
	},
	face = { { 0, look(nil, 1) }, { 0.31, look(nil, 1) }, { 0.7, look(nil, 0.9) }, { 1.9, look(nil, 0.9) }, { 2.26, look(nil, 0.6) } },
}

---------------------------------------------------------------------------------------------
-- Officers
---------------------------------------------------------------------------------------------
Clips.officerWatch = { -- "officer": a hand on the radio at his shoulder, telling it they lost the car, sick about it; the free hand out at where it went; the
	-- radio answers, he stops talking; a footstep: the hand comes down, his head turns toward it
	-- (3.2 until 11-06: x 1.25 with the shot, his line in it. 4.9 since 11-06 later, a beat after his line: the radio hand down by 4.0, his head still
	-- until the first footstep at 4.35, then turned to it, into the gasp's close-up, officerGasp, which starts from this last pose)
	len = 4.9,
	tracks = {
		Neck = { { 0, 8, -6, 0 }, { 0.875, 6, -14, 0 }, { 1.75, 10, -20, 0 }, { 2.5, 4, -10, 0 }, { 3.125, 8, -16, 0 }, { 4.35, 8, -16, 0 }, { 4.6, 2, 8, 0, "out" }, { 4.9, 2, 14, 0 } },
		RightShoulder = { { 0, 28, 0, -30 }, { 0.375, 44, 0, -46 }, { 3.25, 46, 0, -48 }, { 4, 30, 0, -34 } },
		RightElbow = { { 0, 60, 0, 0 }, { 0.375, 128, 0, 0 }, { 3.25, 130, 0, 0 }, { 4, 80, 0, 0 } },
		LeftShoulder = { { 0, 2, 0, -8 }, { 1.125, 2, 0, -8 }, { 1.5, 58, 0, -14, "out" }, { 2.062, 62, 0, -10 }, { 2.5, 4, 0, -8 }, { 4, 4, 0, -8 } },
		LeftElbow = { { 0, 14, 0, 0 }, { 1.125, 14, 0, 0 }, { 1.5, 30, 0, 0 }, { 2.062, 26, 0, 0 }, { 2.5, 14, 0, 0 }, { 4, 14, 0, 0 } },
		Waist = { { 0, 0, 0, 0 }, { 1.75, 3, -6, 0 }, { 4, 2, 4, 0 } },
	},
	face = {
		{ 0, look(0.1, nil, 0.6) }, { 0.225, look(0.5, nil, 0.7) }, { 0.45, look(0.2, nil, 0.7) }, { 0.675, look(0.55, nil, 0.8) }, { 0.9, look(0.15, nil, 0.8) },
		{ 1.125, look(0.5, nil, 0.8) }, { 1.35, look(0.1, nil, 0.8) }, { 1.575, look(0.55, nil, 0.9) }, { 1.8, look(0.2, nil, 0.9) }, { 2.025, look(0.6, nil, 0.9) }, { 2.25, look(0.15, nil, 0.8) },
		{ 2.475, look(0.45, nil, 0.8) }, { 2.7, look(0.1, nil, 0.8) }, { 2.925, look(0.4, nil, 0.8) }, { 3.188, look(0, nil, 0.8) }, { 4, look(0, nil, 0.9) },
		{ 4.35, look(0, nil, 0.9) }, { 4.9, look(0.08, nil, 1) },
	},
}
Clips.officerGasp = { -- "gasp" (11-06 later, user: "add a scene between them where its a closeup of the cop ghasping"): from officerWatch's last pose (his
	-- head turned to the footstep), the gasp at 0.1 (Config.Voices row 10 opens his mouth): his head jerks back, his upper body with it, both arms
	-- flinch up; eyes wide and brows up throughout; settling, still staring
	len = 1.6,
	tracks = {
		Neck = { { 0, 2, 14, 0 }, { 0.1, 2, 14, 0 }, { 0.3, 11, 10, 0, "out" }, { 0.8, 7, 12, 0 }, { 1.6, 6, 13, 0 } },
		Waist = { { 0, 2, 4, 0 }, { 0.1, 2, 4, 0 }, { 0.32, 6, 5, 0, "out" }, { 1.6, 4, 5, 0 } },
		RightShoulder = { { 0, 30, 0, -34 }, { 0.1, 30, 0, -34 }, { 0.35, 38, 0, -38, "out" }, { 1.6, 35, 0, -36 } },
		RightElbow = { { 0, 80, 0, 0 }, { 0.1, 80, 0, 0 }, { 0.35, 94, 0, 0, "out" }, { 1.6, 90, 0, 0 } },
		LeftShoulder = { { 0, 4, 0, -8 }, { 0.1, 4, 0, -8 }, { 0.35, 16, 0, -14, "out" }, { 1.6, 13, 0, -12 } },
		LeftElbow = { { 0, 14, 0, 0 }, { 0.1, 14, 0, 0 }, { 0.35, 32, 0, 0, "out" }, { 1.6, 28, 0, 0 } },
	},
	face = { { 0, look(0.08, nil, 1) }, { 0.1, look(0.1, nil, 1) }, { 0.35, look(0.45, nil, 1) }, { 1.6, look(0.35, nil, 1) } },
}
Clips.officerBrace = { -- 19: at the roadblock, a hand up: stop
	len = 1.8,
	tracks = {
		RightShoulder = { { 0, 20, 0, 6 }, { 0.3, 104, 0, 0, "out" }, { 1.8, 110, 0, 0 } },
		RightElbow = { { 0, 14, 0, 0 }, { 0.3, 24, 0, 0, "out" }, { 1.8, 18, 0, 0 } },
		Waist = { { 0, 0, 0, 0 }, { 1.8, -3, 0, 0 } },
		Neck = { { 0, 0, 0, 0 }, { 1.8, -3, 0, 0 } },
	},
	face = { { 0, look(0.1, 0.5) }, { 1.8, look(0.3, nil, 0.8) } },
}
-- "behind" (user 11-06: "for the scene where the car is coming at the cops -> animate the cops and make them say ... police stop your car"): seen from
-- behind, so it's all arms. One waves both arms over his head, crossing them; the other pumps a hand out (stop!) with the other at his mouth, shouting.
Clips.officerWaveStop = {
	len = 1.6,
	tracks = {
		RightShoulder = { { 0, 20, 0, 6 }, { 0.2, 150, 0, 34, "out" }, { 0.45, 156, 0, -6 }, { 0.7, 150, 0, 34 }, { 0.95, 156, 0, -6 }, { 1.2, 150, 0, 34 }, { 1.45, 156, 0, -6 }, { 1.6, 152, 0, 14 } },
		LeftShoulder = { { 0, 20, 0, -6 }, { 0.2, 150, 0, -34, "out" }, { 0.45, 156, 0, 6 }, { 0.7, 150, 0, -34 }, { 0.95, 156, 0, 6 }, { 1.2, 150, 0, -34 }, { 1.45, 156, 0, 6 }, { 1.6, 152, 0, -14 } },
		RightElbow = { { 0, 14, 0, 0 }, { 0.2, 30, 0, 0 }, { 1.6, 30, 0, 0 } },
		LeftElbow = { { 0, 14, 0, 0 }, { 0.2, 30, 0, 0 }, { 1.6, 30, 0, 0 } },
		Waist = { { 0, 0, 0, 0 }, { 0.2, -4, 0, 0 }, { 0.45, -4, 0, 3 }, { 0.7, -4, 0, -3 }, { 0.95, -4, 0, 3 }, { 1.2, -4, 0, -3 }, { 1.6, -5, 0, 0 } },
		Neck = { { 0, 0, 0, 0 }, { 0.2, -6, 0, 0 }, { 1.6, -6, 0, 0 } },
	},
	face = { { 0, look(0.3, 0.6) }, { 0.2, look(0.8, 0.8) }, { 1.6, look(0.7, 0.8) } },
}
Clips.officerShoutStop = {
	len = 1.6,
	tracks = {
		RightShoulder = { { 0, 20, 0, 6 }, { 0.25, 100, 0, 0, "out" }, { 0.45, 116, 0, 0, "snap" }, { 0.7, 100, 0, 0 }, { 0.9, 116, 0, 0, "snap" }, { 1.15, 100, 0, 0 }, { 1.35, 116, 0, 0, "snap" }, { 1.6, 106, 0, 0 } },
		RightElbow = { { 0, 14, 0, 0 }, { 0.25, 30, 0, 0 }, { 0.45, 8, 0, 0, "snap" }, { 0.7, 30, 0, 0 }, { 0.9, 8, 0, 0, "snap" }, { 1.15, 30, 0, 0 }, { 1.35, 8, 0, 0, "snap" }, { 1.6, 20, 0, 0 } },
		LeftShoulder = { { 0, 4, 0, -6 }, { 0.3, 62, 0, 18, "out" }, { 1.6, 64, 0, 20 } },
		LeftElbow = { { 0, 14, 0, 0 }, { 0.3, 128, 0, 0, "out" }, { 1.6, 130, 0, 0 } },
		Waist = { { 0, 0, 0, 0 }, { 0.3, 6, 0, 0 }, { 1.6, 8, 0, 0 } },
		Neck = { { 0, 0, 0, 0 }, { 0.3, -8, 0, 0 }, { 1.6, -10, 0, 0 } },
	},
	face = { { 0, look(0.3, 0.6) }, { 0.3, look(0.9, 0.9) }, { 1.6, look(0.85, 0.9) } },
}
Clips.officerRunBrace = { -- "blockfront": runs out from the cruisers, stops, a hand up: stop
	len = 1.6,
	tracks = {
		LeftHip = { { 0, 34, 0, 0, "lin" }, { 0.175, -28, 0, 0, "lin" }, { 0.35, 34, 0, 0, "lin" }, { 0.525, -28, 0, 0, "lin" }, { 0.7, 10, 0, 0 }, { 0.85, 0, 0, 0 } },
		RightHip = { { 0, -28, 0, 0, "lin" }, { 0.175, 34, 0, 0, "lin" }, { 0.35, -28, 0, 0, "lin" }, { 0.525, 34, 0, 0, "lin" }, { 0.7, -8, 0, 0 }, { 0.85, 0, 0, 0 } },
		LeftKnee = { { 0, -12, 0, 0, "lin" }, { 0.175, -62, 0, 0, "lin" }, { 0.35, -12, 0, 0, "lin" }, { 0.525, -62, 0, 0, "lin" }, { 0.7, -14, 0, 0 }, { 0.85, -2, 0, 0 } },
		RightKnee = { { 0, -62, 0, 0, "lin" }, { 0.175, -12, 0, 0, "lin" }, { 0.35, -62, 0, 0, "lin" }, { 0.525, -12, 0, 0, "lin" }, { 0.7, -16, 0, 0 }, { 0.85, -2, 0, 0 } },
		LeftShoulder = { { 0, -36, 0, 0, "lin" }, { 0.175, 38, 0, 0, "lin" }, { 0.35, -36, 0, 0, "lin" }, { 0.525, 38, 0, 0, "lin" }, { 0.75, 8, 0, -6 } },
		RightShoulder = { { 0, 38, 0, 0, "lin" }, { 0.175, -36, 0, 0, "lin" }, { 0.35, 38, 0, 0, "lin" }, { 0.525, -36, 0, 0, "lin" }, { 0.85, 104, 0, 0, "out" }, { 1.6, 110, 0, 0 } },
		LeftElbow = { { 0, 70, 0, 0 }, { 0.6, 70, 0, 0 }, { 0.85, 14, 0, 0 } },
		RightElbow = { { 0, 70, 0, 0 }, { 0.6, 70, 0, 0 }, { 0.85, 24, 0, 0, "out" }, { 1.6, 18, 0, 0 } },
		Waist = { { 0, 12, 0, 0 }, { 0.6, 12, 0, 0 }, { 0.85, -2, 0, 0 }, { 1.6, -3, 0, 0 } },
		Neck = { { 0, -10, 0, 0 }, { 0.6, -10, 0, 0 }, { 0.85, 0, 0, 0 }, { 1.6, -3, 0, 0 } },
		Offset = { { 0, 0, -0.2, 0 }, { 0.09, 0, 0.1, 0 }, { 0.175, 0, -0.2, 0 }, { 0.26, 0, 0.1, 0 }, { 0.35, 0, -0.2, 0 }, { 0.44, 0, 0.1, 0 }, { 0.525, 0, -0.2, 0 }, { 0.7, 0, 0, 0 } },
	},
	face = { { 0, look(0.1, 0.5) }, { 0.85, look(0.2, 0.6) }, { 1.6, look(0.3, nil, 0.8) } },
}
Clips.officerLookUp = { -- the car going over his head, upside down
	len = 1.2, loop = true,
	tracks = {
		Neck = { { 0, 34, 0, 0 }, { 1.2, 40, 0, 0 } },
		Waist = { { 0, -10, 0, 0 }, { 1.2, -14, 0, 0 } },
		LeftShoulder = { { 0, 16, 0, -14 }, { 1.2, 22, 0, -18 } },
		RightShoulder = { { 0, 16, 0, 14 }, { 1.2, 22, 0, 18 } },
		LeftElbow = { { 0, 20, 0, 0 }, { 1.2, 20, 0, 0 } },
		RightElbow = { { 0, 20, 0, 0 }, { 1.2, 20, 0, 0 } },
	},
	face = { { 0, look(0.8, nil, 1) }, { 1.2, look(0.9, nil, 1) } },
}
Clips.officerGoneBy = { -- "gone": seen from behind, watching it go: head up a little, and his arms come up from his sides: there it goes
	len = 3.7,
	tracks = {
		Neck = { { 0, 14, 0, 0 }, { 3.7, 10, 0, 0 } },
		Waist = { { 0, -3, 0, 0 }, { 3.7, -2, 0, 0 } },
		LeftShoulder = { { 0, 3, 0, -6 }, { 1, 3, 0, -6 }, { 1.6, 12, 0, -30 }, { 3, 12, 0, -26 }, { 3.6, 5, 0, -10 } },
		RightShoulder = { { 0, 3, 0, 6 }, { 1, 3, 0, 6 }, { 1.6, 12, 0, 30 }, { 3, 12, 0, 26 }, { 3.6, 5, 0, 10 } },
		LeftElbow = { { 0, 12, 0, 0 }, { 1.6, 22, 0, 0 }, { 3.6, 14, 0, 0 } },
		RightElbow = { { 0, 12, 0, 0 }, { 1.6, 22, 0, 0 }, { 3.6, 14, 0, 0 } },
	},
	face = { { 0, look(0.3, nil, 0.6) }, { 3.7, look(0.2, nil, 0.8) } },
}
Clips.officerStand = {
	len = 2.4, loop = true,
	tracks = {
		Neck = { { 0, 6, 4, 0 }, { 1.2, 8, -4, 0 }, { 2.4, 6, 4, 0 } },
		LeftShoulder = { { 0, 2, 0, -6 }, { 2.4, 2, 0, -6 } },
		RightShoulder = { { 0, 2, 0, 6 }, { 2.4, 2, 0, 6 } },
		LeftElbow = { { 0, 12, 0, 0 }, { 2.4, 12, 0, 0 } },
		RightElbow = { { 0, 12, 0, 0 }, { 2.4, 12, 0, 0 } },
	},
	face = { { 0, look(nil, nil, 0.4) }, { 2.4, look(nil, nil, 0.4) } },
}
Clips.officerCower = { -- 33, 36: being shouted at: head down, shoulders in
	len = 2, loop = true,
	tracks = {
		Neck = { { 0, 16, 0, 0 }, { 1, 20, 4, 0 }, { 2, 16, 0, 0 } },
		Waist = { { 0, 5, 0, 0 }, { 2, 5, 0, 0 } },
		LeftShoulder = { { 0, 8, 0, 6 }, { 2, 8, 0, 6 } },
		RightShoulder = { { 0, 8, 0, -6 }, { 2, 8, 0, -6 } },
		LeftElbow = { { 0, 24, 0, 0 }, { 2, 24, 0, 0 } },
		RightElbow = { { 0, 24, 0, 0 }, { 2, 24, 0, 0 } },
	},
	face = { { 0, look(0.08, nil, 0.8) }, { 2, look(0.08, nil, 0.8) } },
}

return Clips
