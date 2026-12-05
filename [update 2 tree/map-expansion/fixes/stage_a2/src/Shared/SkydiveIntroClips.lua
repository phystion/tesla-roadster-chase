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
-- THE DRIVER (seated: DriverPose's hands-on-the-yoke pose is the base; these are small moves over it)
---------------------------------------------------------------------------------------------------------------------
-- ev = { start, contact?, release?, sky, top }: film seconds. One take from `start` (the first shot the driver is in) to the
-- hold: the same instant on both sides of every cut. Arms are left at the base pose (on the yoke) throughout.
-- RING RUN 2026-11-27: ev.call (film s): the glance at the centre screen during the event cut's E1 (Clips.Call: s after it;
-- the neck's degrees: +rx tips the head back, +ry turns it left, so Down < 0 and Turn < 0 = down and to the right). GUESSES.
Clips.Call = { From = 0.3, At = 0.75, Hold = 1.6, Back = 2.0, Down = -10, Turn = -25 }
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
	-- RING RUN 2026-11-27 (the event cut, ev.call = the film second the call's shot E1 begins): a glance down and right at the
	-- centre screen as it rings, held while the admin's face is up, back on the road ahead by Call.Back s: the E1 -> E2 cut is
	-- on a still head (no pose jump at the cut)
	local call = ev.call
	if type(call) == "number" then
		local CT = Clips.Call
		key(neck, call + CT.From, 0, 3, 0)
		key(neck, call + CT.At, CT.Down, CT.Turn, 0, "out")
		key(neck, call + CT.Hold, CT.Down, CT.Turn, 0)
		key(neck, call + CT.Back, 0, 3, 0)
		key(waist, call + CT.At, 0, CT.Turn * 0.2, 0)
		key(waist, call + CT.Hold, 0, CT.Turn * 0.2, 0)
		key(waist, call + CT.Back, 0, 0, 0)
		table.insert(face, { call + CT.At, look(nil, nil, 0.55, 0.35) })
		table.insert(face, { call + CT.Hold, look(nil, nil, 0.2, 0.75) })
		table.insert(face, { call + CT.Back, look(nil, 0.5, nil, 0.4) })
	end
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
