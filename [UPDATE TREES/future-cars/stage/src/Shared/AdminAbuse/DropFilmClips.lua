--!strict
-- DropFilmClips: the people of the MONEY DROP's film (2026-11-13, Shared/AdminAbuse/DropFilm), as keyframe tables in CineClips' shape:
-- { len, loop?, tracks = { Joint = keys }, face = keys }, keys { time (s, in the shot), rx, ry, rz, ease? } in DEGREES on top of the rig's base
-- pose (CineRig). Offset = the root's own shift { time, x, y, z, ease? } in studs, in the rig's frame (x to its right, y up, z behind it).
-- The signs (checked by forward kinematics on the rig, backups\2026-11-13-film2\tools\drop_signs.lua): +rx tips the head back (neck)
-- and leans the body back (waist), lifts an arm forward (shoulder), swings a thigh forward (hip), bends an elbow; -rx bends a knee;
-- +ry turns left (waist, neck); +rz tilts the head or the body to their left, and on a shoulder swings the arm toward their right.
-- Who: the driver (the viewer's avatar, seated, hands on the yoke: DriverPose) and the friend in their own Roadster (seated the same
-- way). Nobody is on their feet since the third cut (2026-11-14: the stand-up, the run and the officers went with the ending they
-- were for; they are in backups\2026-11-14-film2-cut3\pre).
-- Pure data: the server requires the film for its clock, and this with it.

local Clips = {}

local function both(name: string, v: number, into: { [string]: number })
	into["Left" .. name] = v
	into["Right" .. name] = v
end

-- A face: jaw open, brows down, brows + lids up (surprise), smile; then where the eyes look (up / down / left / right, 0..1)
local function look(jaw: number?, brows: number?, raise: number?, smile: number?, eyes: { [string]: number }?): { [string]: number }
	local t = {} :: { [string]: number }
	if jaw then
		t.JawDrop = jaw
	end
	if brows then
		both("BrowLowerer", brows, t)
	end
	if raise then
		both("InnerBrowRaiser", raise, t)
		both("OuterBrowRaiser", raise * 0.8, t)
		both("EyeUpperLidRaiser", raise, t)
	end
	if smile then
		both("LipCornerPuller", smile, t)
		both("CheekRaiser", smile * 0.6, t)
	end
	for name, v in eyes or {} do
		t["EyesLook" .. name] = v
	end
	return t
end

---------------------------------------------------------------------------------------------
-- The driver, flying (base: DriverPose, hands on the yoke)
---------------------------------------------------------------------------------------------
-- "fly": pleased with themself: leaning back into the seat, a smile; a long look out of the far side window and down at the jam, a
-- bigger grin; back to the sky ahead, chin up. (The lens is in front of them on that side, so the look turns their face to it.)
Clips.dropPleased = {
	len = 2.6,
	tracks = {
		-- (sunk into the seat a little while they look out: a head turned and tipped stands 0.1 taller, and the glass is right there)
		Offset = { { 0, 0, -0.04, 0 }, { 0.5, 0, -0.04, 0 }, { 0.9, 0, -0.16, 0 }, { 1.7, 0, -0.16, 0 }, { 2.25, 0, -0.04, 0 }, { 2.6, 0, -0.04, 0 } },
		Waist = { { 0, 4, 0, 0 }, { 0.9, 5, -7, -2 }, { 1.7, 5, -9, -2 }, { 2.25, 4, -1, 0 }, { 2.6, 4, 0, 0 } },
		Neck = { { 0, 2, 0, 0 }, { 0.5, 2, 0, 0 }, { 0.9, -11, -38, 0, "out" }, { 1.7, -13, -42, 0 }, { 2.15, 1, -6, 0 }, { 2.6, 3, 0, 0 } },
	},
	face = {
		{ 0, look(nil, nil, 0.1, 0.55) }, { 0.5, look(nil, nil, 0.1, 0.6) }, { 0.95, look(0.08, nil, 0.3, 0.8, { Down = 0.5 }) },
		{ 1.7, look(0.12, nil, 0.3, 0.95, { Down = 0.6 }) }, { 2.15, look(nil, nil, 0.15, 0.85) }, { 2.6, look(nil, nil, 0.15, 0.8) },
	},
}
-- "dash" (the lens is on the screen; their arm may show at its edge): as "fly" left them; at the first NO GAS (1.2 s) the head snaps
-- down to the screen and the smile goes. Ends where "uhoh" starts.
Clips.dropGauge = {
	len = 3.2,
	tracks = {
		-- (leaning to the screen brings the head up under the glass where it slopes to the windscreen: 0.1 further down in the seat)
		Offset = { { 0, 0, -0.04, 0 }, { 1.2, 0, -0.04, 0 }, { 1.5, 0, -0.14, 0, "out" }, { 3.2, 0, -0.15, 0 } },
		Waist = { { 0, 4, 0, 0 }, { 1.2, 4, 0, 0 }, { 1.5, -3, -4, 0, "out" }, { 3.2, -3, -4, 0 } },
		Neck = { { 0, 3, 0, 0 }, { 1.2, 3, 0, 0 }, { 1.45, -12, -24, 0, "out" }, { 3.2, -14, -26, 0 } },
	},
	face = {
		{ 0, look(nil, nil, 0.15, 0.8) }, { 1.2, look(nil, nil, 0.15, 0.8) }, { 1.5, look(0.15, nil, 0.7, nil, { Down = 0.5 }) },
		{ 3.2, look(0.3, nil, 1, nil, { Down = 0.5 }) },
	},
}
-- "uhoh": eyes on the screen, wide; then straight ahead, pressed back into the seat: "Uh, oh" (2026-11-14, the third cut: the user's
-- own clip, from 0.72 s: DropFilm's voice row moves their mouth over this clip's jaw, so the jaw here opens only as far as the line
-- leaves it). Held to the cut.
Clips.dropUhOh = {
	len = 1.7,
	tracks = {
		Offset = { { 0, 0, -0.15, 0 }, { 0.45, 0, -0.16, 0 }, { 0.7, 0, -0.04, 0, "out" }, { 1.7, 0, -0.04, 0 } },
		Waist = { { 0, -3, -4, 0 }, { 0.45, -4, -4, 0 }, { 0.7, 5, 0, 0, "out" }, { 1.4, 6, 0, 0 }, { 1.7, 6, 0, 0 } },
		Neck = { { 0, -14, -26, 0 }, { 0.45, -14, -26, 0 }, { 0.7, 6, 0, 0, "out" }, { 1.4, 8, 0, 0 }, { 1.7, 8, 0, 0 } },
	},
	face = {
		{ 0, look(0.3, nil, 1, nil, { Down = 0.5 }) }, { 0.45, look(0.35, nil, 1, nil, { Down = 0.5 }) }, { 0.72, look(0.4, nil, 1) },
		{ 1.7, look(0.4, nil, 1) },
	},
}
-- "hang", "drop", "crash" and in the wreck (seen from outside, small): as "uhoh" left them, braced
Clips.dropBrace = {
	len = 2, loop = true,
	tracks = {
		Offset = { { 0, 0, -0.04, 0 }, { 2, 0, -0.04, 0 } },
		Waist = { { 0, 6, 0, 0 }, { 1, 7, 0, 0 }, { 2, 6, 0, 0 } },
		Neck = { { 0, 8, 0, 0 }, { 1, 9, 0, 0 }, { 2, 8, 0, 0 } },
	},
	face = { { 0, look(1, nil, 1) }, { 2, look(1, nil, 1) } },
}

---------------------------------------------------------------------------------------------
-- The friend, stuck in the jam in their own Roadster (base: DriverPose, hands on the yoke)
---------------------------------------------------------------------------------------------
-- "friend" (user: "a closeup of somoene s friend the clients friend in a car looking up confused"): slumped and bored; the roar goes
-- over (0.37 s): the head tips right back, eyes up through the glass roof; then follows it away down the street, leaning forward over
-- the yoke to keep it in sight, one brow up: what was that? ("Huh?" from 1.2 s moves the mouth: DropFilm's voice row.)
Clips.dropFriendLook = {
	len = 2.4,
	tracks = {
		-- (slumped: 0.1 down in the seat all through, so the head tipped back stays under the glass)
		Offset = { { 0, 0, -0.1, 0 }, { 2.4, 0, -0.1, 0 } },
		Waist = { { 0, -6, 0, 3 }, { 0.3, -6, 0, 3 }, { 0.62, 5, 0, 0, "out" }, { 1.0, 4, 0, 0 }, { 1.7, -5, 0, -1 }, { 2.4, -9, 0, -1 } },
		Neck = { { 0, -7, 0, 8 }, { 0.3, -7, 0, 8 }, { 0.58, 30, 0, 0, "out" }, { 0.95, 34, 0, 0 }, { 1.6, 20, 0, -3 }, { 2.4, 11, 0, -4 } },
	},
	face = {
		{ 0, look(nil, 0.3, nil, nil, { Down = 0.4 }) }, { 0.3, look(nil, 0.3, nil, nil, { Down = 0.4 }) },
		{ 0.6, look(nil, nil, 1, nil, { Up = 0.9 }) }, { 1.0, look(nil, nil, 1, nil, { Up = 0.8 }) },
		-- one brow up, the other down: confused
		{ 1.5, { LeftInnerBrowRaiser = 1, LeftOuterBrowRaiser = 1, LeftEyeUpperLidRaiser = 0.8, RightBrowLowerer = 0.7, EyesLookUp = 0.5 } },
		{ 2.4, { LeftInnerBrowRaiser = 1, LeftOuterBrowRaiser = 1, LeftEyeUpperLidRaiser = 0.7, RightBrowLowerer = 0.8, EyesLookUp = 0.35 } },
	},
}

---------------------------------------------------------------------------------------------
-- The driver, getting away (2026-11-14, the third cut; user: "remove the running from cops animation at very last scene which
-- doesnt make sense since it should be with a car"). Both are seen from far off, through the glass.
---------------------------------------------------------------------------------------------
-- "burst": braced in the wreck, as "crash" left them; the wheels spin (1.15 s); out backward (1.35): a look back over their right
-- shoulder (they sit on the left: the car's middle is that way), the body twisted with it, sunk a little in the seat (a turned
-- head stands taller: the glass is right there); the car spins round (2.04): the head comes round with it; away (2.64): pressed
-- back into the seat, eyes ahead, the fright turning into a grin.
Clips.dropFlee = {
	len = 3.0,
	tracks = {
		Offset = { { 0, 0, -0.04, 0 }, { 1.1, 0, -0.04, 0 }, { 1.4, 0, -0.15, 0, "out" }, { 2.0, 0, -0.15, 0 }, { 2.4, 0, -0.04, 0 }, { 3.0, 0, -0.04, 0 } },
		Waist = { { 0, 7, 0, 0 }, { 1.1, 7, 0, 0 }, { 1.4, 2, -22, 0, "out" }, { 2.0, 2, -24, 0 }, { 2.35, 3, -6, 4 }, { 2.64, 6, 0, 0 }, { 3.0, 8, 0, 0 } },
		Neck = { { 0, 9, 0, 0 }, { 1.1, 9, 0, 0 }, { 1.4, 2, -56, 0, "out" }, { 2.0, 2, -58, 0 }, { 2.35, 2, -12, 3 }, { 2.64, 6, 0, 0 }, { 3.0, 8, 0, 0 } },
	},
	face = {
		{ 0, look(1, nil, 1) }, { 1.1, look(1, nil, 1) }, { 1.4, look(0.5, 0.5) }, { 2.0, look(0.5, 0.6) }, { 2.64, look(0.3, 0.4, nil, 0.3) },
		{ 3.0, look(0.2, 0.3, nil, 0.5) },
	},
}
-- "chase" (from behind, going away): as "burst" left them; a glance up at the mirror at what is behind them
Clips.dropChase = {
	len = 2.6,
	tracks = {
		Offset = { { 0, 0, -0.04, 0 }, { 2.6, 0, -0.04, 0 } },
		Waist = { { 0, 8, 0, 0 }, { 1.0, 6, 0, 0 }, { 2.6, 5, 0, 0 } },
		Neck = { { 0, 8, 0, 0 }, { 0.9, 6, 0, 0 }, { 1.3, 10, -8, 0 }, { 1.8, 6, 0, 0 }, { 2.6, 5, 0, 0 } },
	},
	face = { { 0, look(0.2, 0.3, nil, 0.5) }, { 2.6, look(0.1, 0.3, nil, 0.6) } },
}

return Clips
