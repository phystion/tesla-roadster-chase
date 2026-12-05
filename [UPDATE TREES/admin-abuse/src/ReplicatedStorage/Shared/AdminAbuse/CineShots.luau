--!strict
-- CineShots: the film as data (SHOTLIST.md row for row). Every shot places the cars and the camera on the stage by keys, so any frame can
-- be drawn from its time alone (CineDirector.pose). A shot's start time is worked out from the lengths before it, so a shot can be made
-- longer, or moved, by changing its row; sound cues, the voices and the flip follow by shot id.
-- WHERE IT HAPPENS: the real map (user: "make the backdrop based on the current map not the map you used"). Shots.Places names real spots; a shot's
-- coordinates are local to its place: x across the street, z along it (cars drive toward -Z, right lane +X, the road's top y = 0), so a shot can move
-- to another street by one word. The streets are copied off the map by AdminAbuseService (Config.FilmSet), CineStage shows the copy.
-- THE STORY (user: "It should be in car getting chased -> show that, then car makes a sharp turn with the boosts -> show that via camera
-- angle form 3rd person perspetive, then the police car crashes trying to chase. Then close up in car looking behind then looking foward
-- and being shocked, and then we see coops barricading, then we have the car flip over them and then we see inside the 2 plays losing
-- gravity while the car filps it bumps back and they drive off", "fly off moving left to right with jets past the camera"):
--   chased: hook (one chase, one take, user: "make the start, only 1 chase befoere the in car close shot. Make the initial hook better"), eyes
--   the sharp turn: turn, from behind the car as the game's own camera sees it; flames down the street, sideways round the corner, flames out
--   the crash: copturn (the Roadster at the lens, behind it a cruiser that can't make the corner), impact, wreck (the Roadster away down the street)
--   the shock: lookback (over his shoulder, a smile; forward; shocked, red and blue on his face), whoa
--   the barricade: roof (it closes ahead of them; longer, the shot of officers running out cut: user "that makes no sense"), behind (the
--     Roadster isn't slowing),
--     set (the long beat inside before the flip, user: "make the scene longer in the car shot")
--   the flip: jets, over, upside, float (weightless inside), land (it bumps back), slam (slammed into the seats, laughing)
--   away: flyoff (drives off, the jets fire, it lifts off past the camera, left to right), gone (the cops' view: it dwindles up the street to nothing, user: "from cops
--     perspective of the car flying out into distance until its so smalll it dissapears")
--   the police: officer (longer, user: "needs to be longer too"), leg (longer and slower, user: "he needs to walk in slower to adjust. not too
--     much longer"), rant (his first line in one shot: the 0.31 s "arh" close-up before it is gone, user 11-06), phone, call, point
--   hero, cops[i], civ[name], people[name]: keys { t, x, z, yaw (deg), y?, pitch?, roll? } (t in the shot), Catmull-Rom. The first key says
--     how many channels a track has. Yaw 0 faces -Z, -90 faces +X; +pitch is nose up; +roll puts the left side down.
--   hero = "flip" / "land": the flip's own path (Shots.flipPose, Shots.landPose: one curve across those shots, so the cuts stay continuous). heroTo: it's gone from this time in the shot
--   cam: keys { t, ex, ey, ez, ax, ay, az, fov } in stage space; camIn = true: eye and aim are in the hero's own frame (inside the car);
--     camHead = "driver" | "friend": and from that person's head, so a close shot frames any avatar's face the same.
--     camChase = true: the game's chase camera: keys { t, back, up, ahead, lookUp, lag, roll, fov }; it follows the car's heading `lag` s late,
--     so a car going sideways shows its side. Fov: on the 16:9 master; CineDirector keeps the picture the same on every screen.
--   Screen direction: seen from the side the Roadster always travels left to right, as in the reference.
--   rigs: which clip each person plays (CineClips)
--   fx (all times in the shot): boostAt { { from, to } }: BOOST flames; jets = true, or jetsTo, jetsFrom: FLY jets; smoke, sparks (rates on the
--     hero), smokeAt, sparksAt { from, len }; cop1Smoke, cop1Sparks { from, to }; crash (s): debris and a burst of smoke there; stage: smoke by
--     name; strobe (red / blue through the back glass), strobeFront, strobeFrontFrom (through the windscreen), strobeBehind (on the car from
--     behind), strobeFace (the police lights round the people outside: glowAt where they stand, fillAt the soft light on faces; glowSteady: that
--     light doesn't flash, it eases red to blue and back: the chief's scene, leg to point, user 11-06), flash,
--     jolt / joltAt (the camera), blurAt (a whip-by)
--   rack { from, to, focus, radius, near, far }: from `from` to `to` the blur eases from all that's nearer than focus to all that's further; the sharp distance never moves
--   mix: loop levels 0-1 for this shot (the reference's mix: exteriors loud, every interior a step down), a number or keys { { u, level }, ... }
--   pitch: loop speed by keys through the shot (a siren or an engine dropping as it goes by)

local Shots = {}

-- The real spots, in the map's own coordinates: { x, z, heading in degrees about Y: 0 = driving north (-Z), -90 = driving east (+X) }.
Shots.ROAD_TOP = 0.4 -- RoadNetwork.ROAD_TOP
Shots.Places = {
	-- C Street northbound from 4th, over 3rd: the long lens looks back down it at the buildings closing its end. z 0 here = z -352 on the map
	cstreet = { 100, -352, 0 },
	-- the crossing of C Street and 2nd (C2): up C Street, a sharp right, east along 2nd; the parking garage's wall on the far corner
	c2 = { 100, -110, 0 },
	-- the boulevard east of downtown, heading east, Uptown on the left
	boulevard = { 700, -110, -90 },
	-- Grand northbound, Uptown either side: the barricade across its crossing with the Uptown cross street (UB1, z 0 here = z 295 on the map)
	grand = { 900, 295, 0 },
	-- Grand again, southbound: the fly-off, Uptown's tall east side behind it right to the end of the shot
	grandSouth = { 900, -1683, 180 },
}
local PLACE_CF: { [string]: CFrame } = {}
function Shots.placeCF(name: string?): CFrame
	local key = name or "grand"
	local cf = PLACE_CF[key]
	if not cf then
		local p = Shots.Places[key]
		cf = CFrame.new(p[1], Shots.ROAD_TOP, p[2]) * CFrame.Angles(0, math.rad(p[3]), 0)
		PLACE_CF[key] = cf
	end
	return cf
end
-- What the stage builds by code, where the film needs it: { place, at (local to it) }
Shots.Spots = {
	Junction = { place = "c2", at = Vector3.new(60, 1.5, -21), width = 20 }, -- smoke over the crash
	Block = { place = "grand", at = Vector3.new(4, 1.5, -705), width = 40 }, -- smoke over the barricade
	Debris = { place = "c2", at = Vector3.new(44, 2.5, -18) }, -- what flies off the crash: where the cruiser trips on the kerb
}

-- The flip: from the takeoff at z -600 over the roadblock to the landing at z -830. tau 0-1 is time; s is ground covered,
-- quick at both ends and slow over the top (the film's slow motion).
local FLIP_LEN = 3.9
local FLIP_Z0, FLIP_DZ, FLIP_H, FLIP_X0, FLIP_X1 = -600, 230, 26, 8, 7
-- (user 11-06: "closeup when driving we can see the player pull up the wheel and the car start to go up"): the flip starts FLIP_LEAD s before the
-- jets shot, inside the "pull" close-up, so its first rise is seen from in the car; before it, the car runs up to the takeoff at the flip's own
-- starting speed (FLIP_V0, its ground speed at tau 0), level, along the road
local FLIP_LEAD = 0.3
local FLIP_V0 = FLIP_DZ * 1.6 / FLIP_LEN
Shots.FlipStart, Shots.FlipEnd = 0, FLIP_LEN -- set below, from the shot called "jets"

local function smoother(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * t * (t * (t * 6 - 15) + 10)
end

-- Ground position, height and nose-up angle at film time t. The car turns about its middle, not its wheels.
function Shots.flipPose(t: number): CFrame
	if t < Shots.FlipStart then
		return CFrame.new(FLIP_X0, 0, FLIP_Z0 + FLIP_V0 * (Shots.FlipStart - t))
	end
	local tau = math.clamp((t - Shots.FlipStart) / (Shots.FlipEnd - Shots.FlipStart), 0, 1)
	local s = tau + 0.6 * math.sin(2 * math.pi * tau) / (2 * math.pi)
	local y = FLIP_H * 4 * s * (1 - s)
	local pitch = 2 * math.pi * smoother((s - 0.02) / 0.96)
	local x = FLIP_X0 + (FLIP_X1 - FLIP_X0) * s
	local z = FLIP_Z0 - FLIP_DZ * s
	return CFrame.new(x, y + 1.8, z) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, -1.8, 0)
end

-- A "land" shot: the flip's curve, then down the road, bumping back up off its landing.
function Shots.landPose(t: number): CFrame
	if t <= Shots.FlipEnd then
		return Shots.flipPose(t)
	end
	local u = t - Shots.FlipEnd
	local z = -830 - (86 * u + 12 * u * u)
	local bounce = 3.4 * math.exp(-5 * u) * math.abs(math.sin(9 * u))
	local nod = -0.12 * math.exp(-4 * u) * math.sin(13 * u)
	return CFrame.new(7 + u, bounce, z) * CFrame.Angles(nod, 0, 0.04 * math.exp(-4 * u) * math.sin(11 * u))
end

local function drive(z0: number, v: number, x0: number, x1: number, yaw0: number, yaw1: number, len: number): { any }
	return { { 0, x0, z0, yaw0 }, { len, x1, z0 - v * len, yaw1 } }
end

-- INT cameras in the car's own frame (wheels on y = 0, -Z ahead, driver x -1.3, friend x +1.3, heads about y 3.4, z 1.2)
local ACROSS_FROM_DRIVER = { -2.55, 3.42, -1.0, 0.7, 3.5, 1.4 } -- the driver near, facing screen left; the friend beyond; the arms under the frame

-- (inside, the sirens are also muffled: CineAudio cuts their highs on an INT shot)
local MIX_INT = { engine = 0, engineIn = 0.75, siren = 0.6, yelp = 0.5, score = 0.55, road = 0.45, wind = 0.12 }
local MIX_EXT = { engine = 0.8, engineIn = 0, siren = 0.8, yelp = 0.7, score = 0.6, road = 0.5, wind = 0.35 }
local MIX_QUIET_INT = { engine = 0, engineIn = 0.5, siren = 0.25, yelp = 0.15, score = 0.45, road = 0.4, wind = 0.1 }

-- The barricade: three cruisers broadside right across the road, so there's no way through. Shots from "roof" to "leg" happen here.
local COP1_BLOCK = { -19, -714, 97 }
local COP2_BLOCK = { 0.5, -716, 84 }
local COP3_BLOCK = { 20, -714, 101 }
-- Where the chief stands: two more cruisers behind him, their lights round him and in the background of every shot of him
local COP_BEHIND1 = { -15, -668, 128 }
local COP_BEHIND2 = { 9, -660, 52 }
local parked = function(p: { number }, len: number): { any }
	return { { 0, p[1], p[2], p[3] }, { len, p[1], p[2], p[3] } }
end
local function block(len: number): { any }
	return { parked(COP1_BLOCK, len), parked(COP2_BLOCK, len), parked(COP3_BLOCK, len) }
end

-- The opening take (tools/hook_paths.py): the Roadster at the lens at 125 studs/s, by it at 2.15 s as BOOST lights; the cruisers go by at 2.56, 2.86.
local HOOK_HERO = { { 0, 8.45, 699.89, -7.89, 0, 0, 0.51 }, { 0.1, 9.55, 687.39, -7.89, 0, 0, -0.51 }, { 0.2, 10.56, 674.89, -6.69, 0, 0, -1.44 }, { 0.3, 11.33, 662.39, -4.48, 0, 0, -2.15 }, { 0.4, 11.75, 649.89, -1.57, 0, 0, -2.54 }, { 0.5, 11.75, 637.39, 1.57, 0, 0, -2.54 }, { 0.6, 11.33, 624.89, 4.48, 0, 0, -2.15 }, { 0.7, 10.56, 612.39, 6.69, 0, 0, -1.44 }, { 0.8, 9.55, 599.89, 7.89, 0, 0, -0.51 }, { 0.9, 8.45, 587.39, 7.89, 0, 0, 0.51 }, { 1, 7.44, 574.89, 6.69, 0, 0, 1.44 }, { 1.1, 6.67, 562.39, 4.48, 0, 0, 2.15 }, { 1.2, 6.25, 549.89, 1.57, 0, 0, 2.54 }, { 1.3, 6.25, 537.39, -1.64, 0, 0, 3.5 }, { 1.4, 6.82, 524.89, -6.23, 0, 0, 2.51 }, { 1.5, 7.8, 512.39, -7.41, 0, 0, -0.53 }, { 1.6, 8.7, 499.89, -5.32, 0, 0, -2.64 }, { 1.7, 9.18, 487.39, -1.74, 0, 0, -2.88 }, { 1.8, 9.21, 474.89, 0.96, 0, 0, -1.28 }, { 1.9, 9.04, 462.39, 1.04, 0, 0, 1.16 }, { 2, 9, 449.89, 0, 0, 0, 0 }, { 2.1, 9, 437.37, 0, 0, 0.56, 0 }, { 2.2, 9, 424.48, 0, 0, 0.9, 0 }, { 2.3, 9, 410.7, 0, 0, 0.9, 0 }, { 2.4, 9, 395.73, 0, 0, 0.87, 0 }, { 2.5, 9, 379.56, 0, 0, 0.71, 0 }, { 2.6, 9, 362.47, 0, 0, 0.45, 0 }, { 2.7, 9, 344.99, 0, 0, 0.19, 0 }, { 2.8, 9, 327.49, 0, 0, 0.03, 0 }, { 2.9, 9, 309.99, 0, 0, 0, 0 }, { 3, 9, 292.49, 0, 0, 0, 0 }, { 3.1, 9, 274.99, 0, 0, 0, 0 }, { 3.2, 9, 257.49, 0, 0, 0, 0 } }
local HOOK_COP1 = { { 0, -5.48, 733.89, -2.75 }, { 0.1, -5.13, 721.39, -5.09 }, { 0.2, -4.61, 708.89, -6.65 }, { 0.3, -4, 696.39, -7.19 }, { 0.4, -3.39, 683.89, -6.65 }, { 0.5, -2.87, 671.39, -5.09 }, { 0.6, -2.52, 658.89, -2.75 }, { 0.7, -2.4, 646.39, 0 }, { 0.8, -2.52, 633.89, 2.75 }, { 0.9, -2.87, 621.39, 5.09 }, { 1, -3.39, 608.89, 6.65 }, { 1.1, -4, 596.39, 7.19 }, { 1.2, -4.61, 583.89, 6.65 }, { 1.3, -5.13, 571.39, 5.09 }, { 1.4, -5.48, 558.89, 2.75 }, { 1.5, -5.6, 546.39, 0 }, { 1.6, -5.48, 533.89, -2.75 }, { 1.7, -5.13, 521.39, -5.09 }, { 1.8, -4.61, 508.89, -6.65 }, { 1.9, -4, 496.39, -7.19 }, { 2, -3.39, 483.89, -6.65 }, { 2.1, -2.87, 471.39, -5.09 }, { 2.2, -2.52, 458.89, -2.75 }, { 2.3, -2.4, 446.39, 0 }, { 2.4, -2.52, 433.89, 2.75 }, { 2.5, -2.87, 421.39, 5.09 }, { 2.6, -3.39, 408.89, 6.65 }, { 2.7, -4, 396.39, 7.19 }, { 2.8, -4.61, 383.89, 6.65 }, { 2.9, -5.13, 371.39, 5.09 }, { 3, -5.48, 358.89, 2.75 }, { 3.1, -5.6, 346.39, 0 }, { 3.2, -5.48, 333.89, -2.75 } }
local HOOK_COP2 = { { 0, 13.61, 761.89, 6.65 }, { 0.1, 13, 749.39, 7.19 }, { 0.2, 12.39, 736.89, 6.65 }, { 0.3, 11.87, 724.39, 5.09 }, { 0.4, 11.52, 711.89, 2.75 }, { 0.5, 11.4, 699.39, 0 }, { 0.6, 11.52, 686.89, -2.75 }, { 0.7, 11.87, 674.39, -5.09 }, { 0.8, 12.39, 661.89, -6.65 }, { 0.9, 13, 649.39, -7.19 }, { 1, 13.61, 636.89, -6.65 }, { 1.1, 14.13, 624.39, -5.09 }, { 1.2, 14.48, 611.89, -2.75 }, { 1.3, 14.6, 599.39, 0 }, { 1.4, 14.48, 586.89, 2.75 }, { 1.5, 14.13, 574.39, 5.09 }, { 1.6, 13.61, 561.89, 6.65 }, { 1.7, 13, 549.39, 7.19 }, { 1.8, 12.39, 536.89, 6.65 }, { 1.9, 11.87, 524.39, 5.09 }, { 2, 11.52, 511.89, 2.75 }, { 2.1, 11.4, 499.39, 0 }, { 2.2, 11.52, 486.89, -2.75 }, { 2.3, 11.87, 474.39, -5.09 }, { 2.4, 12.39, 461.89, -6.65 }, { 2.5, 13, 449.39, -7.19 }, { 2.6, 13.61, 436.89, -6.65 }, { 2.7, 14.13, 424.39, -5.09 }, { 2.8, 14.48, 411.89, -2.75 }, { 2.9, 14.6, 399.39, 0 }, { 3, 14.48, 386.89, 2.75 }, { 3.1, 14.13, 374.39, 5.09 }, { 3.2, 13.61, 361.89, 6.65 } }
local HOOK_CAM = { { 0, 2.6, 1.35, 611.49, 8.45, 2, 699.89, 13.47 }, { 0.2, 2.6, 1.35, 591.49, 10.56, 2, 674.89, 13.83 }, { 0.4, 2.6, 1.35, 571.49, 11.75, 2, 649.89, 14.19 }, { 0.6, 2.6, 1.35, 551.49, 11.33, 2, 624.89, 14.54 }, { 0.8, 2.6, 1.35, 531.49, 9.55, 2, 599.89, 14.9 }, { 1, 2.6, 1.35, 511.52, 7.44, 2, 574.89, 15.26 }, { 1.2, 2.6, 1.35, 492.34, 6.25, 2, 549.89, 16.05 }, { 1.4, 2.6, 1.35, 475.06, 6.82, 2, 524.89, 17.79 }, { 1.6, 2.6, 1.35, 460.26, 8.7, 2, 499.89, 20.2 }, { 1.7, 2.6, 1.35, 453.84, 9.18, 2, 487.39, 23.44 }, { 1.8, 2.6, 1.35, 448.02, 9.21, 2, 474.89, 27.01 }, { 1.85, 2.6, 1.35, 445.32, 9.13, 2, 468.64, 29.96 }, { 1.9, 2.6, 1.35, 442.73, 9.04, 2, 462.39, 34.23 }, { 1.95, 2.6, 1.35, 440.25, 9, 2, 456.14, 38.63 }, { 2, 2.6, 1.35, 437.86, 9, 2, 449.89, 44.49 }, { 2.03, 2.6, 1.35, 436.45, 9, 2, 446.14, 50.53 }, { 2.06, 2.6, 1.35, 435.07, 9, 2, 442.39, 56.62 }, { 2.09, 2.6, 1.35, 433.71, 9, 2, 438.63, 65.55 }, { 2.12, 2.6, 1.35, 432.35, 9, 2, 434.84, 78.02 }, { 2.15, 2.6, 1.35, 431, 9, 2, 431, 82 }, { 2.18, 2.6, 1.35, 429.65, 9, 2, 427.11, 81.75 }, { 2.21, 2.6, 1.36, 428.32, 9, 2, 423.15, 81.03 }, { 2.24, 2.6, 1.37, 427.01, 9, 2, 419.1, 79.92 }, { 2.27, 2.6, 1.38, 425.74, 9, 2, 414.95, 78.49 }, { 2.3, 2.6, 1.39, 424.52, 9, 2, 410.7, 76.81 }, { 2.35, 2.6, 1.41, 422.57, 9, 2, 403.37, 73.66 }, { 2.4, 2.6, 1.44, 420.74, 9, 2, 395.73, 70.34 }, { 2.5, 2.6, 1.51, 417.22, 9, 2, 379.56, 64.52 }, { 2.6, 2.6, 1.56, 413.72, 9, 2, 362.47, 62 }, { 2.7, 2.6, 1.6, 410.22, 9, 2, 344.99, 61.11 }, { 2.8, 2.6, 1.6, 406.72, 9, 2, 327.49, 58.89 }, { 2.9, 2.6, 1.6, 403.22, 9, 2, 309.99, 56 }, { 3, 2.6, 1.6, 399.72, 9, 2, 292.49, 53.11 }, { 3.1, 2.6, 1.6, 396.22, 9, 2, 274.99, 50.89 }, { 3.2, 2.6, 1.6, 392.72, 9, 2, 257.49, 50 } }
-- Worked out from speed and heading (tools/film_paths.py), so the motion is smooth. { t, x, z, yaw, y, pitch, roll }
-- The Roadster's sharp right: lane x -9, 170 studs/s, a flick left, sideways through the crossing, into the lane z 10.
local TURN_KEYS = {
	{ 0, -9, 258.91, 0, 0, 0, 0 }, { 0.1, -9, 241.91, 0, 0, 0, 0 }, { 0.2, -9, 224.91, 0, 0, 0, 0 }, { 0.3, -9, 207.91, 0, 0, 0, 0 }, { 0.4, -9, 190.91, 0, 0, 0, 0 },
	{ 0.5, -9, 173.91, 0, 0, 0, 0 }, { 0.6, -9, 156.91, 0, 0, 0, 0 }, { 0.7, -9, 139.91, 0, 0, 0, 0 }, { 0.8, -9, 122.91, 0, 0, 0, 0 }, { 0.9, -9, 105.91, 2.1, 0, -0.44, 0 },
	{ 1, -9, 88.91, 6.39, 0, -1.33, 0 }, { 1.1, -9, 72.25, 5.19, 0, -2.08, 0.24 }, { 1.2, -8.69, 56.85, -9.17, 0, -2.04, 1.74 }, { 1.3, -6.83, 43.34, -32.02, 0, -1.1, 3.76 },
	{ 1.4, -2.84, 32.17, -59.39, 0, -0.16, 5.26 }, { 1.5, 3.25, 23.42, -83.09, 0, 0, 5.41 }, { 1.6, 11.38, 16.89, -99.58, 0, 0, 4.8 }, { 1.7, 21.37, 12.6, -114.04, 0, 0.04, 3.77 },
	{ 1.8, 32.92, 10.5, -121.82, 0, 0.62, 2.57 }, { 1.9, 45.79, 10, -117.19, 0, 1.46, 1.39 }, { 2, 60, 10, -104.85, 0, 1.98, 0.47 }, { 2.1, 75.6, 10, -91.84, 0, 1.85, -0.51 },
	{ 2.2, 92.53, 10, -85.09, 0, 1.37, -1.46 },
}
-- On from there: down the street at the lens, as the first cruiser reaches the corner.
local AWAY_KEYS = {
	{ 0, 92.53, 10, -85.09, 0, 1.37, -1.46 }, { 0.1, 110.63, 10, -85.99, 0, 0.75, -1.2 }, { 0.2, 129.63, 10, -88.54, 0, 0.22, -0.44 }, { 0.3, 149.14, 10, -90, 0, 0, 0 },
	{ 0.4, 168.74, 10, -90, 0, 0, 0 }, { 0.5, 188.34, 10, -90, 0, 0, 0 }, { 1.4, 364.74, 10, -90, 0, 0, 0 },
}
-- The first cruiser: in too fast, sliding out, broadside, trips on the kerb at 1.12 s, over onto its roof against the wall.
local COP_TURN_KEYS = {
	{ 0, 8, 121.95, 0, 0, 0, 0 }, { 0.1, 8, 106.15, 0, 0, 0, 0 }, { 0.2, 8, 90.35, 0, 0, 0, 0 }, { 0.3, 8, 74.55, 0, 0, 0, 0 }, { 0.4, 8.04, 58.8, -0.85, 0, -0.23, 0 },
	{ 0.5, 8.78, 43.38, -8.26, 0, -0.75, 0 }, { 0.6, 11.05, 28.64, -25.3, 0, -1.27, 0.31 }, { 0.7, 15.18, 15.02, -47.55, 0, -1.5, 1.1 }, { 0.8, 21.01, 2.83, -70.37, 0, -1.5, 2.14 },
	{ 0.9, 28.11, -7.85, -89.14, 0, -1.5, 3.2 }, { 1, 35.91, -17.31, -99.22, 0, -1.5, 4.06 }, { 1.1, 43.85, -26.17, -100, 0, -1.5, 4.49 }, { 1.2, 53.21, -35.32, -101.1, 2.13, 0, 22.75 },
	{ 1.3, 59.05, -38.46, -104.73, 6.41, 0, 79.13 },
}
-- The same from 1.05 s, finer: the roll. (t 0 here = 1.05 s above.)
local COP_ROLL_KEYS = {
	{ 0, 39.89, -21.77, -100, 0, -1.5, 4.34 }, { 0.05, 43.85, -26.17, -100, 0, -1.5, 4.49 }, { 0.1, 48.78, -31.51, -100.17, 0.37, 0, 7.31 }, { 0.15, 53.21, -35.32, -101.1, 2.13, 0, 22.75 },
	{ 0.2, 56.52, -37.25, -102.68, 4.52, 0, 48.06 }, { 0.25, 59.05, -38.46, -104.73, 6.41, 0, 79.13 }, { 0.3, 61.15, -39.8, -107.04, 7.36, 0, 111.85 }, { 0.35, 63.02, -41.4, -109.43, 7.4, 0, 142.09 },
	{ 0.4, 64.64, -42.84, -111.71, 6.66, 0.07, 165.76 }, { 0.45, 65.88, -43.71, -113.68, 5.79, 0.44, 178.73 }, { 0.5, 66.76, -44.09, -115.15, 5.53, 1, 182.97 }, { 0.55, 67.42, -44.28, -115.93, 5.61, 1.62, 184.63 },
	{ 0.6, 67.88, -44.31, -116, 5.59, 2.16, 183.51 }, { 0.65, 68.21, -44.28, -116, 5.53, 2.47, 181.49 }, { 0.7, 68.47, -44.24, -116, 5.51, 2.5, 179.86 }, { 0.75, 68.68, -44.23, -116, 5.52, 2.5, 179.11 },
	{ 0.8, 68.86, -44.24, -116, 5.51, 2.5, 179.11 }, { 0.85, 69, -44.26, -116, 5.5, 2.5, 179.48 }, { 0.9, 69.12, -44.29, -116, 5.5, 2.5, 179.88 },
}
local COP_WRECK = { 69.48, -44.3, -116, 5.5, 2.5, 180 }
-- That was for a wider street. The real corner (C2): the kerb at z -18, the parking garage's wall at z -28: it trips on the kerb, and rolls along the wall.
local function toRealCorner(keyRows: { any }, zAt: number)
	for _, k in keyRows do
		local z = k[zAt]
		if z < -8 then
			if z > -26.17 then
				z = -8 + (z + 8) * 0.5
			else
				z = -17.09 + (z + 26.17) * 0.27
			end
			k[zAt] = z
		end
	end
end
toRealCorner(COP_TURN_KEYS, 3)
toRealCorner(COP_ROLL_KEYS, 3)
toRealCorner({ COP_WRECK }, 2)
-- The second cruiser: right behind, brakes hard, stops short in the crossing.
local COP2_STOP = { 15, 26 }
-- The fly-off: on the road, the jets at 0.3 s, level with the camera at 0.85 s, 8-12 up, climbing away.
local FLY_KEYS = { { 0, -6, -983.35, 0, 0.2, 0, 0 }, { 0.15, -5.8, -1005.85, 0, 0.2, 0, 0 }, { 0.3, -5.61, -1028.31, 0, 0.2, 0, 0 }, { 0.45, -5.42, -1050.71, 0, 1.09, 2.85, -0.07 }, { 0.6, -5.22, -1073.04, 0, 3.15, 7.59, -0.99 }, { 0.75, -5.03, -1095.25, 0, 6.19, 9, -2.5 }, { 0.9, -4.83, -1117.35, 0, 9.33, 9, -4.01 }, { 1.05, -4.63, -1139.32, 0, 11.61, 9, -4.93 }, { 1.2, -4.44, -1161.14, 0, 13.9, 9, -4.94 }, { 1.35, -4.25, -1182.81, 0, 16.56, 9, -4.67 }, { 1.5, -4.05, -1204.34, 0, 19.56, 8.93, -4.22 }, { 1.65, -3.86, -1225.72, 0, 22.87, 8.61, -3.63 }, { 1.8, -3.66, -1246.95, 0, 26.49, 8.09, -2.97 }, { 1.95, -3.47, -1268.05, 0, 30.39, 7.44, -2.27 }, { 2.1, -3.27, -1289.04, 0, 34.55, 6.74, -1.58 }, { 2.25, -3.08, -1309.91, 0, 38.97, 6.07, -0.96 }, { 2.4, -2.88, -1330.71, 0, 43.65, 5.5, -0.46 }, { 2.55, -2.69, -1351.45, 0, 48.56, 5.1, -0.12 }, { 2.7, -2.49, -1372.15, 0, 53.7, 4.95, 0 } }
-- Its camera: on the far pavement, panning after it, so the car crosses the picture from left to right.
local FLY_CAM = { { 0, 41, 3, -1110, -43.98, 2.1, -1004.99, 34 }, { 0.15, 41, 3, -1110, -36.42, 2.1, -1026.07, 34 }, { 0.3, 41, 3, -1110, -28.39, 2.1, -1046.51, 34 }, { 0.45, 41, 3, -1110, -20.48, 2.9, -1066.53, 34 }, { 0.6, 41, 3, -1110, -13.25, 4.76, -1086.33, 34 }, { 0.75, 41, 3, -1110, -7.17, 7.49, -1106.06, 34 }, { 0.9, 41, 3, -1110, -2.65, 10.32, -1125.8, 34 }, { 1.05, 41, 3, -1110, 0.02, 12.37, -1145.54, 34 }, { 1.2, 41, 3, -1110, 0.64, 14.43, -1165.24, 34 }, { 1.35, 41, 3, -1110, -0.85, 16.82, -1184.82, 34 }, { 1.5, 41, 3, -1110, -4.38, 19.52, -1204.18, 34 }, { 1.65, 41, 3, -1110, -9.73, 22.51, -1223.26, 34 }, { 1.8, 41, 3, -1110, -16.58, 25.76, -1242.04, 34 }, { 1.95, 41, 3, -1110, -24.48, 29.27, -1260.57, 34 }, { 2.1, 41, 3, -1110, -32.91, 33.02, -1278.97, 34 }, { 2.25, 41, 3, -1110, -41.29, 37, -1297.45, 34 }, { 2.4, 41, 3, -1110, -48.96, 41.2, -1316.27, 34 }, { 2.55, 41, 3, -1110, -55.19, 45.62, -1335.73, 34 }, { 2.7, 41, 3, -1110, -59.74, 50.25, -1355.9, 34 } }
-- The cops' view of it going (tools/gone_path.py): straight away up Grand, the distance growing by the same share each second, so it shrinks at a steady rate to nothing.
local GONE_KEYS = { { 0, 1, -772.50, 0, 16.15, 8.00, -2.00 }, { 0.1, 1, -787.31, 0, 17.03, 7.34, -1.64 }, { 0.2, 1, -804.87, 0, 18.08, 6.82, -1.34 }, { 0.3, 1, -825.68, 0, 19.31, 6.42, -1.10 }, { 0.4, 1, -850.34, 0, 20.78, 6.10, -0.90 }, { 0.5, 1, -879.57, 0, 22.51, 5.86, -0.74 }, { 0.6, 1, -914.21, 0, 24.57, 5.67, -0.60 }, { 0.7, 1, -955.27, 0, 27.01, 5.52, -0.49 }, { 0.8, 1, -1003.92, 0, 29.90, 5.41, -0.40 }, { 0.9, 1, -1061.59, 0, 33.33, 5.32, -0.33 }, { 1, 1, -1129.94, 0, 37.39, 5.25, -0.27 }, { 1.1, 1, -1210.94, 0, 42.20, 5.19, -0.22 }, { 1.2, 1, -1306.95, 0, 47.90, 5.15, -0.18 }, { 1.3, 1, -1420.73, 0, 54.66, 5.12, -0.15 }, { 1.4, 1, -1555.58, 0, 62.68, 5.09, -0.12 }, { 1.5, 1, -1715.40, 0, 72.17, 5.07, -0.10 }, { 1.6, 1, -1904.81, 0, 83.42, 5.05, -0.08 }, { 1.7, 1, -2129.30, 0, 96.76, 5.04, -0.07 }, { 1.8, 1, -2395.36, 0, 112.57, 5.03, -0.05 }, { 1.9, 1, -2710.69, 0, 131.30, 5.03, -0.04 }, { 2, 1, -3084.41, 0, 153.51, 5.02, -0.04 }, { 2.1, 1, -3527.34, 0, 179.82, 5.02, -0.03 }, { 2.2, 1, -4052.28, 0, 211.01, 5.01, -0.02 }, { 2.3, 1, -4674.43, 0, 247.97, 5.01, -0.02 }, { 2.4, 1, -5411.79, 0, 291.78, 5.01, -0.02 }, { 2.5, 1, -6285.69, 0, 343.70, 5.01, -0.01 }, { 2.6, 1, -7321.41, 0, 405.23, 5.00, -0.01 }, { 2.7, 1, -8548.92, 0, 478.16, 5.00, -0.01 }, { 2.8, 1, -10003.74, 0, 564.59, 5.00, -0.01 }, { 2.9, 1, -11727.96, 0, 667.03, 5.00, -0.01 }, { 3, 1, -13771.46, 0, 788.43, 5.00, -0.00 }, { 3.1, 1, -16193.36, 0, 932.32, 5.00, -0.00 }, { 3.2, 1, -19063.75, 0, 1102.85, 5.00, -0.00 }, { 3.3, 1, -22465.66, 0, 1304.96, 5.00, -0.00 } }
-- The bye's last beat (user 11-06: "have a little delay between the next scene when the bye scene happens. add a star twinkle too on the car in that
-- scene and then when the twinkle ends the car should be gone ... just added at the end to the bye"): a star twinkles on the speck from `at` for `len` s,
-- `size` of the picture's height across (CineFx.twinkle, drawn `near` studs out on the line from the lens to the car), and the car is taken away `hide`
-- of the way through, under the star, so it's gone as the twinkle ends. 1.0 s since 11-06 later (user: "make it last a little longer too", with its
-- sound: "make sparkle sound '118315466257318'", Config.CineSounds.sparkle, its chime ringing out over about 1.1 s; it was 0.6).
local GONE_TWINKLE = { at = 2.0, len = 1.0, size = 0.11, near = 120, hide = 0.75 }

Shots.List = {
	---------------------------------------------------------------------------------------------
	-- Chased
	---------------------------------------------------------------------------------------------
	-- EXT, one take, the hook: low on the road on a long lens, the Roadster weaving at the lens with two cruisers on its tail, red and blue behind it,
	-- past a street car; it goes by right beside the lens as BOOST lights, the camera whips round after it, the cruisers tear past either side
	{
		id = "hook", len = 3.2, kind = "EXT",
		hero = HOOK_HERO,
		cops = { HOOK_COP1, HOOK_COP2 },
		civ = { red = { { 0, -13, 488, 180 }, { 3.2, -13, 632, 180 } } }, -- oncoming, in its own lane
		cam = HOOK_CAM,
		rigs = { driver = "driverDrift", friend = "friendIdle" },
		fx = {
			boostAt = { { 2.05, 9 } }, heroFlare = 0.5, heroFill = 0.35, strobeBehind = 0.9, sparksAt = { 1.3, 0.5 },
			blurAt = { { 2.15, 0.2, 12 }, { 2.56, 0.14, 6 }, { 2.86, 0.12, 4 } }, jolt = 0.45, joltAt = 2.12,
		},
		mix = {
			engine = { { 0, 0.45 }, { 1.5, 0.7 }, { 2.1, 1 }, { 2.4, 0.6 }, { 3.2, 0.4 } }, engineIn = 0,
			siren = { { 0, 0.6 }, { 2.5, 1 }, { 3.2, 0.8 } }, yelp = { { 0, 0.5 }, { 2.8, 1 }, { 3.2, 0.9 } }, score = { { 0, 0.35 }, { 2.05, 0.4 }, { 2.15, 0.75 } },
			road = { { 0, 0.35 }, { 1.5, 0.6 }, { 2.1, 1 }, { 2.4, 0.7 }, { 3.2, 0.5 } }, wind = { { 0, 0.2 }, { 2.1, 1 }, { 2.35, 0.5 }, { 3.2, 0.3 } },
		},
		pitch = {
			engine = { { 0, 1 }, { 2.1, 1.08 }, { 2.25, 0.86 }, { 3.2, 0.82 } },
			siren = { { 0, 1.03 }, { 2.5, 1.05 }, { 2.64, 0.93 }, { 3.2, 0.92 } }, yelp = { { 0, 1.03 }, { 2.8, 1.05 }, { 2.92, 0.93 } },
		},
	},
	-- INT close on the driver from the dash: he's seen his way out; brows down, leans into it
	{
		id = "eyes", len = 1.25, kind = "INT",
		hero = drive(446, 150, -9, -9, 0, 0, 1.25),
		cops = { drive(530, 150, 6, 7, 0, 0, 1.25) },
		camIn = true,
		camHead = "driver",
		cam = {
			{ 0, 0.42, -0.06, -3.25, 0, 0.02, 0, 40 },
			{ 1.25, 0.42, -0.06, -3.05, 0, 0.02, 0, 38 },
		},
		rigs = { driver = "driverEyes", friend = "friendIdle" },
		fx = { strobe = 0.5, flash = { { 0.85, 0.3, 0.25 } } },
		dof = { focus = 3.2, radius = 2.5, far = 0.55 },
		mix = MIX_INT,
	},
	---------------------------------------------------------------------------------------------
	-- The sharp turn with the boosts, from behind the car as the player sees it in the game
	---------------------------------------------------------------------------------------------
	{
		id = "turn", len = 2.2, kind = "EXT",
		hero = TURN_KEYS,
		camChase = true,
		cam = {
			{ 0, 21, 7, 18, 0.5, 0.16, 0, 56 },
			{ 1.0, 20, 7, 18, 0.5, 0.16, 0, 58 },
			{ 1.5, 17, 7.4, 16, 0.5, 0.22, -5, 60 },
			{ 1.8, 17.5, 7.4, 16, 0.5, 0.22, -3, 60 },
			{ 2.2, 23, 7, 18, 0.5, 0.16, 0, 64 },
		},
		rigs = { driver = "driverDrift", friend = "friendGrab" },
		fx = { boostAt = { { 0, 1.02 }, { 1.72, 9 } }, smokeAt = { 1.12, 0.85 }, strobeBehind = 0.9, heroFlare = 0.45 },
		mix = { engine = 0.95, engineIn = 0, siren = 0.55, yelp = 0.45, score = 0.65, road = 0.85, wind = 0.7 },
		pitch = { engine = { { 0, 1.05 }, { 1, 1.12 }, { 1.2, 0.9 }, { 1.7, 1 }, { 2.2, 1.15 } } },
	},
	---------------------------------------------------------------------------------------------
	-- The police car crashes trying to chase
	---------------------------------------------------------------------------------------------
	-- EXT long lens down the street they've just taken: the Roadster coming at the lens, past it; behind it the first cruiser takes the corner
	-- too fast and slides across; the second one brakes
	{
		id = "copturn", len = 1.2, kind = "EXT",
		hero = AWAY_KEYS,
		cops = { COP_TURN_KEYS, { { 0, -2, 196, 0 }, { 0.3, -2, 151, 0 }, { 0.6, -2, 108, 3 }, { 0.9, -2, 72, 9 }, { 1.2, -2, 48, COP2_STOP[1] } } },
		cam = {
			{ 0, 200, 3, 2, 0, 3.5, -18, 20 }, { 0.15, 200, 3, 2, 0, 3.5, -18, 20 }, { 0.3, 200, 3, 2, 0, 3.5, -18, 20 }, { 0.45, 200, 3, 2, 6, 3.5, 26, 16 },
			{ 0.6, 200, 3, 2, 10, 3.5, 26, 12.5 }, { 0.75, 200, 3, 2, 17, 3.5, 10, 11.5 }, { 0.9, 200, 3, 2, 27, 3.5, -7, 11 }, { 1.05, 200, 3, 2, 39, 3.5, -20, 11 }, { 1.2, 200, 3, 2, 52, 4, -32, 11 },
		},
		rigs = { driver = "driverIdle", friend = "friendIdle" },
		fx = { boostAt = { { 0, 9 } }, cop1Smoke = { 0.45, 9 }, fillAt = { 40, 12, -6 }, fill = 1.3, heroFlare = 0.5 },
		mix = MIX_EXT,
		pitch = { engine = { { 0, 1.1 }, { 0.28, 1.1 }, { 0.42, 0.84 }, { 1.2, 0.8 } } },
	},
	-- EXT closer on the same line, low: it trips on the kerb and goes over, into the wall
	{
		id = "impact", len = 0.9, kind = "EXT",
		cops = { COP_ROLL_KEYS, { { 0, -2, 48, COP2_STOP[1] }, { 0.9, -2, COP2_STOP[2], COP2_STOP[1] } } },
		cam = { { 0, 108, 2.2, -8, 52, 4, -17, 36 }, { 0.9, 108, 2.2, -8, 60, 3.5, -20, 34 } },
		rigs = {},
		fx = {
			crash = 0.1, cop1Smoke = { 0, 9 }, cop1Sparks = { 0.05, 0.6 }, stage = { Junction = 7 }, flash = { { 0.08, 0.22, 0.35 }, { 0.42, 0.14, 0.18 } },
			jolt = 0.8, joltAt = 0.1, fillAt = { 84, 9, -12 }, fill = 0.8, flareScale = 0.45,
		},
		-- the first cruiser's siren winds down from the hit on, through the wreck
		mix = { engine = 0.8, engineIn = 0, siren = { { 0, 0.8 }, { 0.12, 0.9 }, { 0.9, 0.6 } }, yelp = 0.7, score = 0.6, road = 0.2, fire = { { 0, 0 }, { 0.3, 0 }, { 0.6, 0.6 } } },
		pitch = { siren = { { 0, 1 }, { 0.12, 1 }, { 0.9, 0.82 } } },
	},
	-- EXT from the crossing: the wreck on its roof in the smoke, close, its lights still going; beyond it, far off down the street, the Roadster's flames
	{
		id = "wreck", len = 1.25, kind = "EXT",
		hero = drive(10, 0, 300, 520, -90, -90, 1.25),
		cops = { { { 0, COP_WRECK[1], COP_WRECK[2], COP_WRECK[3], COP_WRECK[4], COP_WRECK[5], COP_WRECK[6] }, { 1.25, COP_WRECK[1], COP_WRECK[2], COP_WRECK[3], COP_WRECK[4], COP_WRECK[5], COP_WRECK[6] } } },
		cam = { { 0, 30, 4, -9, 200, 4, -14, 56 }, { 1.25, 30, 4.2, -9.6, 200, 4, -14, 55 } },
		rigs = { driver = "driverIdle", friend = "friendIdle" },
		fx = { boostAt = { { 0, 9 } }, stage = { Junction = 4 }, cop1Smoke = { 0, 9 }, heroFlare = 3, flareScale = 0.5, fillAt = { 50, 11, -12 }, fill = 1.3 },
		mix = { engine = 0.15, engineIn = 0, siren = { { 0, 0.35 }, { 1.25, 0.12 } }, yelp = 0.3, score = 0.55, air = 0.25, fire = 1 },
		pitch = { siren = { { 0, 0.82 }, { 1.25, 0.5 } } },
	},
	---------------------------------------------------------------------------------------------
	-- The shock
	---------------------------------------------------------------------------------------------
	-- INT close on the driver: over his shoulder at the wreck, a smile; forward again; shocked, red and blue coming through the windscreen
	{
		id = "lookback", len = 2.7, kind = "INT",
		hero = drive(-20, 104, 8, 8, 0, 0, 2.7),
		camIn = true,
		camHead = "driver",
		cam = {
			{ 0, 1.7, 0.42, -2.55, 0, 0.05, 0, 42 },
			{ 1.3, 1.65, 0.42, -2.45, 0, 0.05, 0, 42 },
			{ 2.0, 1.0, 0.36, -2.5, 0, 0.05, 0, 40 },
			{ 2.7, 0.85, 0.34, -2.35, 0, 0.05, 0, 38 },
		},
		rigs = { driver = "driverLookBack", friend = "friendRelief" },
		fx = { strobeFront = 0.9, strobeFrontFrom = 1.55 },
		dof = { focus = 3.2, radius = 2.5, far = 0.55 },
		mix = { engine = 0, engineIn = 0.5, siren = { { 0, 0.15 }, { 1.6, 0.2 }, { 2, 0.55 } }, yelp = { { 0, 0.1 }, { 1.6, 0.15 }, { 2, 0.45 } }, score = { { 0, 0.45 }, { 1.6, 0.45 }, { 1.85, 0.3 } }, road = 0.4, wind = 0.12 },
	},
	-- INT the friend near in profile, the driver beyond, the windscreen: he lurches forward: "Oh no!" in his squeaky voice (user 11-06: "the passenger
	-- makes a face keep the squeeky voice and make him say oh no!": voice 3 from 0.14, his mouth on it; the shot 0.24 s longer for it)
	{
		id = "whoa", len = 1.2, kind = "INT",
		hero = drive(-200, 104, 9, 7.75, 0, 0, 1.2),
		camIn = true,
		cam = { { 0, 2.62, 3.05, -1.4, -0.6, 3.1, 1.2, 52 }, { 1.2, 2.62, 3.05, -1.5, -0.6, 3.1, 1.2, 52 } },
		rigs = { driver = "driverShockHold", friend = "friendWhoa" },
		fx = { strobeFront = 0.9 },
		mix = { engine = 0, engineIn = 0.6, siren = 0.65, yelp = 0.55, score = 0.35, road = 0.45, wind = 0.12 },
	},
	---------------------------------------------------------------------------------------------
	-- The barricade
	---------------------------------------------------------------------------------------------
	-- EXT what they see, on a long lens: the cruisers swing out of the cross street one behind the other from the first frame and stop broadside: the
	-- road's shut; a beat on the barricade, still rocking on their springs. (User 11-06: "When cops pull out into street the time when they do that in the
	-- cut is delayed for some reason dont have a delay": until then the shot held 1.2 s on the empty crossing first. The same motion, lens and speed as
	-- that version's last 1.4 s, then 0.3 s on the barricade. Before: "for scene where cops walk out that makes no sense just keep it the one before and
	-- make it longer so it flows"; the cut shot of officers running out is in removed\pre_no_blockfront\.)
	{
		id = "roof", len = 1.7, kind = "EXT",
		hero = drive(-279, 112, 9, 9, 0, 0, 1.7),
		cops = { -- along the real cross street from the east, one behind the other, swinging to a stop across Grand
			{ { 0, 123, -718, 90 }, { 0.19, 100, -718, 90 }, { 0.69, 40, -717, 92 }, { 1.19, -13, -715, 92 }, { 1.4, COP1_BLOCK[1], COP1_BLOCK[2], COP1_BLOCK[3] }, { 1.7, COP1_BLOCK[1], COP1_BLOCK[2], COP1_BLOCK[3] } },
			{ { 0, 158, -718, 90 }, { 0.19, 135, -718, 90 }, { 0.69, 75, -717, 88 }, { 1.19, 12, -716, 87 }, { 1.4, COP2_BLOCK[1], COP2_BLOCK[2], COP2_BLOCK[3] }, { 1.7, COP2_BLOCK[1], COP2_BLOCK[2], COP2_BLOCK[3] } },
			{ { 0, 193, -716, 90 }, { 0.19, 170, -716, 90 }, { 0.69, 105, -716, 92 }, { 1.19, 32, -715, 96 }, { 1.4, COP3_BLOCK[1], COP3_BLOCK[2], COP3_BLOCK[3] }, { 1.7, COP3_BLOCK[1], COP3_BLOCK[2], COP3_BLOCK[3] } },
		},
		cam = { { 0, 6, 4.5, -318.5, 1, 4, -760, 9.5 }, { 1.7, 6, 4.5, -509.75, 1, 4, -760, 9.5 } },
		rigs = { driver = "driverIdle", friend = "friendWhoa" },
		fx = { stage = { Block = 2 }, cop1Smoke = { 0.89, 9 }, flareScale = 0.7 },
		mix = { engine = 0.25, engineIn = 0, siren = { { 0, 0.6 }, { 0.3, 0.7 } }, yelp = { { 0, 0.5 }, { 0.3, 0.6 } }, score = 0.6, road = 0.3, wind = 0.15 },
	},
	-- EXT from behind it, over the cruisers' roofs: the officers with a hand up, the Roadster straight at them, not slowing
	{
		id = "behind", len = 1.6, kind = "EXT",
		hero = drive(-370, 118, 8, 8, 0, 0, 1.6),
		cops = block(1.6),
		people = { off1 = { { 0, 8, -697, 182 }, { 1.6, 8, -697, 182 } }, off2 = { { 0, -10, -696, 176 }, { 1.6, -10, -696, 176 } } },
		cam = { { 0, -12, 8.5, -762, 1, 3.4, -640, 26 }, { 1.6, -12, 8.5, -763, 1, 3.4, -640, 26 } },
		rigs = { driver = "driverDrift", friend = "friendIdle", off1 = "officerWaveStop", off2 = "officerShoutStop" }, -- (user 11-06: "animate the cops")
		fx = { smoke = 8, stage = { Block = 6 }, heroFlare = 2.4, strobeFace = 1, glowAt = { 0, 7, -722 }, fillAt = { 0, 6, -700 } },
		mix = { engine = { { 0, 0.45 }, { 1.6, 0.85 } }, engineIn = 0, siren = 0.9, yelp = 0.8, score = 0.6, road = { { 0, 0.3 }, { 1.6, 0.7 } }, wind = { { 0, 0.15 }, { 1.6, 0.4 } }, idle = 0.4 },
		pitch = { engine = { { 0, 1 }, { 1.6, 1.12 } } },
	},
	-- INT close on the driver from the front, a slow push in, the long beat before the flip: the shock goes, his jaw shuts, he leans in, a look at
	-- the friend (beyond him, out of focus, a hand out: stop, stop), a smile, the police lights growing on his face; only his heart and the jets winding up
	{
		id = "set", len = 2.4, kind = "INT",
		hero = drive(-251, 118, 8, 8, 0, 0, 2.4), -- (ends at -534, where "pull" takes over)
		camIn = true,
		camHead = "driver",
		cam = { { 0, 0.12, 0.02, -3.45, 0, 0.12, 0, 44 }, { 2.4, 0.12, 0.02, -2.85, 0, 0.12, 0, 42 } },
		rigs = { driver = "driverSet", friend = "friendPanic" },
		fx = { strobeFront = 1, flash = { { 2.02, 0.3, 0.3 } } },
		dof = { focus = 3, radius = 2.5, far = 0.55 },
		mix = {
			engine = 0, engineIn = { { 0, 0.35 }, { 2.4, 0.8 } }, siren = { { 0, 0.3 }, { 2.4, 0.7 } }, yelp = { { 0, 0.2 }, { 2.4, 0.6 } },
			score = { { 0, 0.3 }, { 0.5, 0.1 } }, heart = 1, road = { { 0, 0.35 }, { 2.4, 0.6 } }, wind = 0.15,
		},
		pitch = { engineIn = { { 0, 0.95 }, { 2.4, 1.15 } }, heart = { { 0, 1 }, { 2.4, 1.2 } } },
	},
	-- INT close on his hands, from beside him: he hauls the yoke back, it slides toward him, and the street drops away outside the window as the car
	-- lifts off (user 11-06: "When the policeman . before the car flips scenes, make it so closeup when driving we can see the player pull up the wheel
	-- and the car start to go up"). The flip starts at 0.7 (FLIP_LEAD before the end); the yoke moves with his arms (Shots.YokePull, CineDirector).
	-- The lens: his face, the yoke and both hands in the picture for the user's avatar and the stand-in, nothing of the cabin in between (tools/pull_cam.lua).
	{
		id = "pull", len = 1.0, kind = "INT",
		hero = "flip",
		camIn = true,
		camHead = "driver",
		cam = { { 0, 1.65, -0.25, -0.65, 0, -0.4, -0.78, 55 }, { 1.0, 1.5, -0.25, -0.62, 0, -0.38, -0.78, 52 } },
		rigs = { driver = "driverPull", friend = "friendIdle" },
		fx = { strobeFront = 1, jetsFrom = 0.7, boostAt = { { 0.7, 9 } } },
		dof = { focus = 1.7, radius = 1.4, far = 0.35 },
		mix = {
			engine = 0, engineIn = { { 0, 0.8 }, { 0.7, 0.95 } }, siren = 0.7, yelp = 0.6, score = { { 0, 0.15 }, { 0.7, 0.8 } }, heart = { { 0, 1 }, { 0.7, 0 } },
			jet = { { 0, 0 }, { 0.68, 0 }, { 0.76, 1 } }, road = { { 0, 0.6 }, { 0.7, 0.15 } }, wind = { { 0, 0.15 }, { 1.0, 0.6 } },
		},
		pitch = { engineIn = { { 0, 1.15 }, { 0.7, 1.25 } } },
	},
	---------------------------------------------------------------------------------------------
	-- The flip
	---------------------------------------------------------------------------------------------
	-- EXT a long lens over a cruiser's roof: the FLY jets lit, the nose lifting (its first 0.3 s are inside the car now, "pull": this is the old shot
	-- from 0.3 s on, its camera re-keyed from there)
	{
		id = "jets", len = 0.45, kind = "EXT",
		hero = "flip",
		cops = block(0.45),
		people = { off1 = { { 0, 8, -697, 182 }, { 0.45, 8, -697, 182 } }, off2 = { { 0, -10, -696, 176 }, { 0.45, -10, -696, 176 } } },
		cam = { { 0, 24, 7, -745, 8, 8.58, -624.4, 18.9 }, { 0.225, 24, 7, -745, 8, 13.52, -642.4, 20.7 }, { 0.45, 24, 7, -745, 8, 17, -655, 22 } },
		rigs = { driver = "driverIdle", friend = "friendIdle", off1 = "officerLookUp", off2 = "officerLookUp" },
		fx = { jets = true, boostAt = { { 0, 9 } }, smoke = 20, stage = { Block = 6 }, heroFill = 1.5 },
		mix = { engine = 0.8, engineIn = 0, siren = 0.8, yelp = 0.6, score = 0.8, jet = 1, road = 0.6, wind = 0.6, idle = 0.3 },
	},
	-- EXT low from behind the three cruisers, looking up: it goes over them turning over backwards
	{
		id = "over", len = 0.6, kind = "EXT",
		hero = "flip",
		cops = block(0.6),
		cam = { { 0, -6, 1.4, -734, 7.4, 20, -664, 46 }, { 0.6, -6, 1.4, -734, 7.2, 24, -694, 56 } },
		rigs = { driver = "driverFloat", friend = "friendFloat" },
		fx = { jets = true, stage = { Block = 6 }, heroFill = 2.5, flareScale = 0.6, strobeFace = 1, glowAt = { 4, 8, -716 }, fillAt = { -6, 4, -726 } },
		mix = { engine = 0.6, engineIn = 0, siren = 0.7, yelp = 0.5, score = 0.8, jet = 1, wind = 0.8, idle = 0.25 },
	},
	-- EXT wide on the building: upside down crossing the frame, the police lights and the officers looking up under it
	{
		id = "upside", len = 0.6, kind = "EXT",
		hero = "flip",
		cops = block(0.6),
		people = { off1 = { { 0, 21, -725, 56 }, { 0.6, 21, -725, 62 } }, off2 = { { 0, 8, -700, 110 }, { 0.6, 8, -700, 116 } } },
		cam = { { 0, 40, 2, -700, 4, 14, -712, 66 }, { 0.6, 40, 2, -700, 4, 14.5, -718, 66 } },
		rigs = { off1 = "officerLookUp", off2 = "officerLookUp" },
		fx = { jets = true, stage = { Block = 6 }, heroFill = 2.5, strobeFace = 1, glowAt = { 4, 8, -716 }, fillAt = { 26, 6, -722 } },
		mix = { engine = 0.25, engineIn = 0, siren = 0.8, yelp = 0.6, score = 0.6, jet = 0.8, wind = 0.6, idle = 0.25 },
	},
	-- INT across the cabin, the street turning over outside: both lose gravity
	{
		id = "float", len = 1.1, kind = "INT",
		hero = "flip",
		cops = block(1.1),
		camIn = true,
		cam = {
			{ 0, 0, 3.35, -2.85, 0, 3.6, 1.3, 56 },
			{ 1.1, 0, 3.35, -2.75, 0, 3.72, 1.3, 54 },
		},
		rigs = { driver = "driverFloat", friend = "friendFloat" },
		fx = { strobe = 0.45 },
		mix = { engine = 0, engineIn = 0.12, siren = 0.12, yelp = 0.08, score = 0.1, jet = 0.12, heart = 0.7, wind = 0.05, weightless = 1 },
	},
	-- EXT head on, a long lens: it comes down at the lens, the block behind it, hits, sparks, bumps back up
	{
		id = "land", len = 1.25, kind = "EXT",
		hero = "land",
		cops = block(1.25),
		cam = { { 0, 12, 1.3, -905, 7, 14, -770, 15 }, { 0.85, 12, 1.3, -905, 7.5, 3, -830, 20 }, { 1.25, 12, 1.3, -905, 7.7, 2.8, -852, 25 } },
		rigs = { driver = "driverIdle", friend = "friendIdle" },
		fx = { jetsTo = 0.82, sparksAt = { 0.85, 0.6 }, smokeAt = { 0.85, 0.5 }, jolt = 0.5, joltAt = 0.85 },
		mix = {
			engine = 0.7, engineIn = 0, siren = 0.2, yelp = 0.15, score = 0.8, jet = { { 0, 0.6 }, { 0.8, 0.6 }, { 0.86, 0 } },
			road = { { 0, 0 }, { 0.84, 0 }, { 0.87, 1 }, { 1.25, 0.7 } }, wind = 0.3, weightless = { { 0, 0.5 }, { 0.5, 0 } },
		},
	},
	-- INT both, close: slammed into the seats, a jolt, the friend's woah, then "Phew!" (user 11-06: "when they land say 'fhew'": voice 4 from 1.05, the
	-- shot 0.37 s longer for it), then they're laughing
	{
		id = "slam", len = 1.75, kind = "INT",
		hero = drive(-920, 104, 8, 9.27, 2, 0, 1.75),
		camIn = true,
		cam = { { 0, 2.55, 3.06, -0.95, -0.7, 3.1, 1.25, 50 }, { 1.75, 2.55, 3.06, -0.83, -0.7, 3.1, 1.25, 50 } },
		rigs = { driver = "driverLand", friend = "friendLand" },
		fx = { jolt = 1, joltAt = 0, strobe = 0.2 },
		dof = { focus = 3.2, radius = 3.5, far = 0.6 },
		mix = MIX_QUIET_INT,
	},
	---------------------------------------------------------------------------------------------
	-- Away: it drives off, the jets fire, and it flies off past the camera, left to right
	---------------------------------------------------------------------------------------------
	{
		id = "flyoff", len = 2.35, kind = "EXT",
		hero = FLY_KEYS,
		cam = FLY_CAM,
		rigs = { driver = "driverIdle", friend = "friendIdle" },
		fx = {
			jetsFrom = 0.3, boostAt = { { 0.3, 9 } }, sparksAt = { 0, 0.3 }, heroFill = 1.8, flareScale = 1.6, heroFlare = 0.7,
		},
		mix = {
			engine = 0.55, engineIn = 0, siren = 0.12, score = 0.8, air = 0.3, jet = { { 0, 0 }, { 0.28, 0 }, { 0.36, 1 }, { 1.2, 0.9 }, { 2.35, 0.5 } },
			road = { { 0, 0.6 }, { 0.3, 0.6 }, { 0.6, 0 } }, wind = { { 0, 0.3 }, { 0.85, 1 }, { 2.35, 0.5 } },
		},
		pitch = { jet = { { 0.3, 0.9 }, { 0.85, 1.12 }, { 1.1, 0.86 }, { 2.35, 0.76 } } },
	},
	-- EXT the cops' view: behind the two officers at the barricade, a long lens up Grand over the cruisers' roofs: the Roadster climbing away, jets lit, the
	-- bye and the laugh as it goes (user 11-06: "make the scene when it says bye and laugh end when the laugh sfx ends": was 3.7 s, to a speck and the empty
	-- sky, then 1.9 to the laugh's end). Then a beat more (user 11-06, after: "have a little delay between the next scene when the bye scene happens. add a
	-- star twinkle too on the car in that scene and then when the twinkle ends the car should be gone"): the laugh over, a star twinkles on the speck
	-- with its chime (GONE_TWINKLE, 2.0-3.0 s), the car gone under it, a moment of empty sky, the cut at 3.4. They stand where the next shot finds them;
	-- the nearer one's arms come up (officerGoneBy: up from 1.6 s, held to 3.0, coming down at the cut): there it goes.
	{
		id = "gone", len = 3.4, kind = "EXT",
		hero = GONE_KEYS,
		heroTo = GONE_TWINKLE.at + GONE_TWINKLE.len * GONE_TWINKLE.hide,
		cops = block(3.4),
		-- (the officers' slow turn and the lens's drift of the first 1.9 s carried on to 3.4)
		people = {
			off1 = { { 0, 6, -703, 6 }, { 1.9, 6, -703, 4.5 }, { 3.4, 6, -703, 3.32 } },
			off2 = { { 0, -2, -708, -8 }, { 1.9, -2, -708, -6.5 }, { 3.4, -2, -708, -5.32 } },
		},
		cam = {
			{ 0, 2.5, 4.9, -692.5, 1, 14, -1000, 30 }, { 1.9, 2.47, 4.9, -692.71, 1, 13.69, -1000, 29.74 },
			{ 3.4, 2.4463, 4.9, -692.8758, 1, 13.4453, -1000, 29.5347 },
		},
		rigs = { driver = "driverIdle", friend = "friendIdle", off1 = "officerGoneBy", off2 = "officerStand" },
		fx = {
			jets = true, boostAt = { { 0, 9 } }, heroFill = 1.8, heroFlare = 1.8, flareScale = 0.6,
			strobeFace = 0.8, glowAt = { -2, 7, -713 }, fillAt = { 1, 6, -692 }, stage = { Block = 3 }, twinkle = GONE_TWINKLE,
		},
		-- the jets falling away and dropping in pitch, the scene they've been left in coming up under it
		mix = {
			engine = { { 0, 0.3 }, { 1.2, 0.08 }, { 2.4, 0 } }, engineIn = 0, jet = { { 0, 0.5 }, { 1, 0.26 }, { 2.2, 0.07 }, { 3.2, 0 } }, wind = { { 0, 0.3 }, { 1.6, 0.1 } },
			sirenFar = { { 0, 0.25 }, { 3.7, 0.5 } }, score = { { 0, 0.6 }, { 1.6, 0.4 }, { 3.7, 0.3 } }, air = 0.7, idle = { { 0, 0.3 }, { 2.2, 0.5 } },
			scene = { { 0, 0.15 }, { 3.7, 0.45 } }, heli = { { 0, 0 }, { 2, 0 }, { 3.7, 0.2 } },
		},
		pitch = { jet = { { 0, 0.76 }, { 3.2, 0.58 } } },
	},
	---------------------------------------------------------------------------------------------
	-- The police
	---------------------------------------------------------------------------------------------
	-- Close on the police: an officer on his radio, sick about it, a hand out at where it went, the cruisers flashing behind him; the radio answers; at the
	-- end he hears the first footstep and turns his head
	-- (11-06: his own line now, "Oh no, the boss is not going to like this..." (user: "cop should say '119001653758473' in scene when he speaks"),
	-- in place of the radio's voice; the shot 3.2 -> 4.0 s so the line ends before the footstep. Then 4.9 (user 11-06 later: "the time after the cop
	-- says his lines too add a little wait before next scene instead of it being cut so fast"): after his line a beat, the radio hand down, the first
	-- footstep at 4.35, his head turns to it, and the close-up of his gasp (`gasp`) before the shoe)
	{
		id = "officer", len = 4.9, kind = "EXT",
		cops = block(4.9),
		people = { off1 = { { 0, 6, -703, 143 }, { 4.9, 6, -703, 143 } }, off2 = { { 0, -2, -708, 188 }, { 4.9, -2, -708, 180.65 } } },
		-- (the slow push-in carried on through the beat: 30 -> 23.9)
		cam = { { 0, -0.5, 3.9, -694.5, 6, 4.7, -703, 30 }, { 4.9, -1.0513, 3.9, -696.0925, 6, 4.7, -703, 23.875 } },
		rigs = { off1 = "officerWatch", off2 = "officerStand" },
		fx = { strobeFace = 1, glowAt = { -2, 7, -713 }, fillAt = { 1, 6, -692 }, stage = { Block = 4 }, flareScale = 0.6 },
		dof = { focus = 11, radius = 6, far = 0.6 },
		mix = { engine = 0, engineIn = 0, sirenFar = 0.3, score = { { 0, 0.3 }, { 1, 0.12 } }, air = 0.6, idle = 0.35, scene = 0.3, heli = 0.15 }, -- under his line (11-06: the street lower)
	},
	-- Close-up, his face (user 11-06: "Maybe add a scene between them where its a closeup of the cop ghasping. gasp sfx '9125572450'"): he's turned to
	-- the footstep; the gasp (Config.Voices row 10, his mouth with it), eyes wide, his head jerks back, his arms flinch; another footstep, nearer, and
	-- the shoe steps in. The lens is set from his own head (camFace: keys in his frame from his head at rest, x to his right, y up, z behind him): a
	-- little to his left, the way his head has turned, pushing in.
	{
		id = "gasp", len = 1.6, kind = "EXT",
		cops = block(1.6),
		people = { off1 = { { 0, 6, -703, 143 }, { 1.6, 6, -703, 143 } }, off2 = { { 0, -2, -708, 180.65 }, { 1.6, -2, -708, 180 } } },
		camFace = "off1",
		cam = { { 0, -1.8, -0.2, -3.1, -0.1, -0.05, -0.3, 32 }, { 1.6, -1.65, -0.18, -2.8, -0.1, -0.05, -0.3, 30 } },
		rigs = { off1 = "officerGasp", off2 = "officerStand" },
		fx = { strobeFace = 1, glowAt = { -2, 7, -713 }, fillAt = { 1, 6, -692 }, stage = { Block = 4 }, flareScale = 0.6 },
		dof = { focus = 3.4, radius = 1, far = 0.8 },
		mix = {
			engine = 0, engineIn = 0, sirenFar = 0.3, score = 0.12, air = 0.6, idle = 0.35, scene = 0.3, heli = 0.15,
			heart = { { 0, 0 }, { 0.5, 0 }, { 1.6, 0.25 } }, -- (the heartbeat the shoe's shot has, coming up under the gasp)
		},
	},
	-- On the road: a shoe steps in close to the lens, slowly; focus comes from the cruisers to the leg; what's far away goes soft, what's close stays sharp
	{
		id = "leg", len = 3.2, kind = "EXT",
		cops = block(3.2),
		people = {
			off1 = { { 0, 6, -703, 150 }, { 3.2, 6, -703, 158 } },
			off2 = { { 0, -2, -708, 182 }, { 3.2, -2, -708, 174 } },
			chief = { { 0, -2.5, -679.2, 0 }, { 3.2, -2.5, -686.2, 0 } },
		},
		cam = { { 0, -1.05, 0.7, -679.5, -0.8, 1.6, -716, 44 }, { 3.2, -1.05, 0.7, -679.5, -0.8, 1.6, -716, 44 } },
		rigs = { off1 = "officerStand", off2 = "officerStand", chief = "chiefWalkSlow" },
		rack = { from = 0.7, to = 2.3, focus = 9, radius = 0.5, near = 0.7, far = 0.8 }, -- past the shoe all the way (under 7 studs off), short of the officers (24+)
		fx = { strobeFace = 0.8, glowSteady = true, glowAt = { -2, 7, -713 }, fillAt = { 1, 6, -692 }, stage = { Block = 3 }, flareScale = 0.6 },
		mix = { engine = 0, engineIn = 0, sirenFar = 0.35, score = 0.12, air = 0.7, heart = 0.3, idle = 0.7, scene = 0.8, heli = 0.35 },
	},
	-- Medium close (a medium with an officer either side until 11-07): "Ugh! You still haven't got that car!?" in one shot, voice 1 from its first frame ("Ugh!" 0.09-0.30, the sentence
	-- to 1.87), his arms snapping up on "Ugh!", then the same beat as before until the phone. (A 0.31 s close-up on "Ugh!", `arh`, stood before it until
	-- 11-06, user: "first time the guy speaks at end theres a really fast cut that you can barely see. Remove that cut".)
	{
		id = "rant", len = 2.26, kind = "EXT",
		people = {
			chief = { { 0, -4, -696, 0 }, { 2.26, -4, -696, 0 } },
			off1 = { { 0, 0.8, -698, 58 }, { 2.26, 0.8, -698, 58 } },
			off2 = { { 0, -8.8, -698, -58 }, { 2.26, -8.8, -698, -58 } },
		},
		cops = { parked(COP_BEHIND1, 2.26), parked(COP_BEHIND2, 2.26) },
		-- (11-07 later, user: "first time boss talks make the camera scene closer to him": a medium close-up, chest up, was a medium shot with an
		-- officer either side: { 0, -4.2, 4.1, -707, -4, 3.7, -696, 42 } -> { 2.26, -4.2, 4.1, -706.47, -4, 3.79, -696, 42 }. Measured on the real chief
		-- (backups\2026-11-07-rant-closer\tools\rant_cam.lua): his head 0.39-0.43 of the picture's height (was 0.18-0.19; the phone shot after it
		-- 0.29-0.33, the call 0.49-0.56), his mouth a third up from the middle, the same line of sight, the same slow push in; the officers now out of
		-- the frame, the two cruisers behind him in it)
		cam = { { 0, -4.2, 4.6, -702.7, -4, 4.1, -696, 32 }, { 2.26, -4.2, 4.6, -702.3, -4, 4.15, -696, 32 } },
		rigs = { chief = "chiefShout", off1 = "officerCower", off2 = "officerCower" },
		fx = { strobeFace = 0.9, glowSteady = true, glowAt = { -8, 6, -684 }, fillAt = { -3, 6, -704 }, stage = { Block = 2 } },
		mix = { engine = 0, engineIn = 0, sirenFar = 0.2, score = 0.15, air = 0.7, idle = 0.3, scene = 0.3, heli = 0.25 }, -- under his voice
	},
	-- Medium close: the phone out of the jacket, thumbed, up to the ear
	{
		id = "phone", len = 2.20, kind = "EXT",
		people = {
			chief = { { 0, -4, -696, 0 }, { 2.2, -4, -696, 0 } },
			off1 = { { 0, 1.5, -700, 58 }, { 2.2, 1.5, -700, 58 } },
		},
		cops = { parked(COP_BEHIND1, 2.2), parked(COP_BEHIND2, 2.2) },
		cam = { { 0, -2.6, 4.2, -703.4, -3.9, 4, -696, 38 }, { 2.2, -2.6, 4.2, -703.1, -3.9, 4.15, -696, 36 } },
		rigs = { chief = "chiefPhone", off1 = "officerCower" },
		phoneFrom = 0.72,
		fx = { strobeFace = 0.7, glowSteady = true, glowAt = { -8, 6, -684 }, fillAt = { -3, 6, -704 }, stage = { Block = 2 } },
		mix = { engine = 0, engineIn = 0, sirenFar = 0.16, score = 0.15, air = 0.7, idle = 0.5, scene = 0.6, heli = 0.5 }, -- no voice in this one
	},
	-- Close, the phone at his ear: "Call backup and get the CIA!"
	{
		id = "call", len = 2.08, kind = "EXT",
		people = {
			chief = { { 0, -4, -696, 0 }, { 2.08, -4, -696, 0 } },
		},
		cops = { parked(COP_BEHIND1, 2.08), parked(COP_BEHIND2, 2.08) },
		cam = { { 0, -3.3, 4.9, -701.6, -3.7, 4.85, -696, 30 }, { 2.08, -3.3, 4.9, -701.3, -3.7, 4.85, -696, 29 } },
		rigs = { chief = "chiefOnPhone" },
		phoneFrom = 0,
		fx = { strobeFace = 0.8, glowSteady = true, glowAt = { -8, 6, -684 }, fillAt = { -2, 6, -703 }, stage = { Block = 2 } },
		dof = { focus = 5.5, radius = 2.5, far = 0.7 },
		mix = { engine = 0, engineIn = 0, sirenFar = 0.14, score = 0.15, air = 0.7, idle = 0.3, scene = 0.3, heli = 0.5 }, -- under his voice
	},
	-- Over an officer's shoulder: turns and points: "You guys will get me that car!"
	{
		id = "point", len = 3.60, kind = "EXT",
		people = {
			chief = { { 0, -4, -696, -14 }, { 3.6, -4, -696, -14 } },
			off1 = { { 0, 3.1, -703, 132 }, { 3.6, 3.1, -703, 132 } },
		},
		cops = { parked(COP_BEHIND1, 3.6), parked(COP_BEHIND2, 3.6) },
		cam = { { 0, 4.2, 5.6, -709.5, -3.4, 4.5, -696, 26 }, { 3.6, 4.05, 5.6, -709.1, -3.4, 4.7, -696, 19 } },
		rigs = { chief = "chiefPoint", off1 = "officerCower" },
		phoneFrom = 0,
		fx = { strobeFace = 0.8, glowSteady = true, glowAt = { -8, 6, -684 }, fillAt = { -3, 6, -704 }, stage = { Block = 2 } },
		-- his last word ends at 2.16 s: only then do the beds come up, the helicopter nearer all through
		mix = {
			engine = 0, engineIn = 0, sirenFar = 0.14, score = { { 0, 0.2 }, { 2.8, 0.45 } }, air = 0.7, idle = 0.3,
			scene = { { 0, 0.3 }, { 2.2, 0.3 }, { 2.6, 0.7 } }, heli = { { 0, 0.5 }, { 2.2, 0.6 }, { 3.6, 1 } },
		},
	},
}

-- Which real spot each shot is at (the rest: Grand)
do
	local placeOf = { hook = "cstreet", eyes = "cstreet", turn = "c2", copturn = "c2", impact = "c2", wreck = "c2", lookback = "boulevard", whoa = "boulevard", flyoff = "grandSouth" }
	for _, shot in Shots.List do
		shot.place = placeOf[shot.id] or "grand"
	end
end

-- Each shot's start, from the lengths before it
Shots.ById = {} :: { [string]: any }
do
	local t = 0
	for _, shot in Shots.List do
		shot.t = t
		t += shot.len
		Shots.ById[shot.id] = shot
	end
	Shots.Length = t
	Shots.FlipStart = Shots.ById.jets.t - FLIP_LEAD
	Shots.FlipEnd = Shots.FlipStart + FLIP_LEN
	-- the yoke in the car: pulled back in the close-up, in step with his arms (CineClips.driverPull 0.2-0.6, the same easing), held through the flip,
	-- let go as they land (out of sight: the landing's outside shot)
	Shots.YokePull = { from = Shots.ById.pull.t + 0.2, to = Shots.ById.pull.t + 0.6, back = Shots.ById.land.t, backTo = Shots.ById.land.t + 0.4, studs = 0.3 }
	-- the moments drawn behind the black before the film opens (Director:_settle), so the renderer has fetched and fitted everyone it shows: the first
	-- frame, the two inside the car, the officers close, the chief close (no crash, no jets: nothing that throws out particles)
	Shots.Settle = { 0.05, Shots.ById.set.t + 1.0, Shots.ById.officer.t + 1.0, Shots.ById.rant.t + 0.5, Shots.ById.point.t + 1.0 }
end

-- One-shots, by shot and the time in it; names are rows in Config.CineSounds: { shot, s, name, volume x, pitch x, from }. from: where in the file.
local function cues(rows: { any }): { any }
	local out = {}
	for _, r in rows do
		-- { t, name, volume, pitch, from, length, fade }: a row's own length and fade (s) override its sound's `dur` (11-06: the crash's tails)
		table.insert(out, { Shots.ById[r[1]].t + r[2], r[3], r[4], r[5], r[6], r[7], r[8] })
	end
	table.sort(out, function(a, b)
		return a[1] < b[1]
	end)
	return out
end
Shots.Cues = cues({
	-- the hook: a rise from the first frame into the pass at 2.15; the boom, the car's own pass-by peaking on it, BOOST; a cruiser each side
	{ "hook", 0, "hookRise", 1 },
	{ "hook", 0.85, "whoosh", 0.4, 1.15 }, -- the street car by the lens
	{ "hook", 1.02, "passHero", 1 }, { "hook", 2.05, "hit", 0.9 }, { "hook", 2.06, "whoosh", 1.2 }, { "hook", 2.08, "whooshLow", 1, nil, 0.45 },
	{ "hook", 2.09, "passCop", 1 }, { "hook", 2.47, "whoosh", 0.7, 0.95 },
	{ "hook", 2.39, "passCop", 0.8, 0.93 }, { "hook", 2.77, "whoosh", 0.5, 0.9 },
	-- he's seen his way out
	{ "eyes", 0.85, "metalHit", 0.35 },
	-- the sharp turn: the boost, the slide, the boost again
	{ "turn", 0, "whooshLow", 0.9 }, { "turn", 1.0, "skid", 1 }, { "turn", 1.2, "drift", 0.8 }, { "turn", 1.7, "whooshLow", 1 },
	-- at the lens; the cruiser can't make it
	{ "copturn", 0, "passHero", 0.9, 1.05, 1.5 }, { "copturn", 0.22, "whoosh", 1.1 }, { "copturn", 0.48, "skidStop", 1 }, { "copturn", 0.8, "tyres", 0.7 },
	-- over, onto its roof
	-- (11-06, user: "the crash from the police after he turns also lingers way too long and is a little loud": about 3 dB down (the glass, the loudest,
	-- 4), and every piece faded out by the cut to the look back (lookback, impact + 2.15): the hit rang 3 s into it. Rows: { shot, at, sound, volume,
	-- pitch, from, length, fade }; the landing's uses of these sounds keep their own)
	{ "impact", 0.1, "crash", 0.7, nil, nil, 1.65, 0.4 }, { "impact", 0.1, "crashHit", 0.7, nil, nil, 1.65, 0.4 }, { "impact", 0.12, "crashLow", 0.7, nil, nil, 1.2, 0.4 },
	{ "impact", 0.44, "landingLow", 0.5 }, { "impact", 0.46, "glass", 0.5, nil, nil, 1.1, 0.3 }, { "impact", 0.5, "scrape", 0.45 },
	-- the wreck burning
	{ "wreck", 0, "burn", 0.6, nil, nil, 0.95, 0.3 },
	-- forward: shocked
	{ "lookback", 1.8, "metalHit", 0.8 },
	-- the barricade closing
	{ "roof", 0.39, "skidStop", 0.7 }, { "roof", 0.89, "brake", 0.6 }, { "roof", 1.24, "whomp", 0.45 },
	{ "behind", 0.02, "door", 0.7 }, { "behind", 0.2, "door", 0.55, 1.08 },
	-- the jets winding up, over the long beat inside, peaking as they fire
	-- (3 dB down since 11-06: the friend's quiet scream rides on it in the beat inside)
	{ "behind", 0.4, "jetRise", 0.7 }, { "pull", 0.56, "whooshLow", 0.8 },
	-- the flip: it fires inside the close-up (pull 0.7), the outside shot picks it up 0.3 s later
	{ "pull", 0.7, "hit", 1 }, { "pull", 0.7, "jets", 1 }, { "pull", 0.76, "whooshLow", 1 }, { "over", 0, "whoosh", 1 }, { "upside", 0.08, "whoosh", 0.6 },
	{ "float", 0.02, "floatAir", 1 },
	{ "land", 0.85, "crashHit", 1 }, { "land", 0.85, "hit", 0.8 }, { "land", 0.85, "landing", 1 }, { "land", 0.86, "landingLow", 1 }, { "land", 0.89, "scrape", 1 }, { "land", 1.12, "thud", 0.6 },
	{ "slam", 0.02, "thud", 0.8 }, { "slam", 0.02, "whomp", 0.7 },
	-- away
	{ "flyoff", 0.02, "scrape", 0.5 }, { "flyoff", 0.3, "jets", 1 }, { "flyoff", 0.3, "whooshLow", 1 }, { "flyoff", 0.15, "zoom", 1 }, { "flyoff", 0.62, "whoosh", 1.1 },
	-- the police: his radio clicks on, he says his line into it (Config.Voices CopBoss, from 0.15), it clicks off
	{ "officer", 0, "squelch", 0.9 }, { "officer", 3.5, "squelch", 0.7 },
	-- the shout
	{ "rant", 0, "metalHit", 0.45 },
	-- the phone
	{ "phone", 0.23, "cloth", 1 }, { "phone", 1.0, "beep", 1 }, { "phone", 1.23, "beep", 1, 1.12 }, { "phone", 1.46, "beep", 1, 0.94 }, { "phone", 1.76, "ring", 0.7 },
	-- the last word
	{ "point", 2.9, "hit", 0.7 },

	-- MORE LAYERS (user: "add as many sfx from toolbox on your own now"), each on what's on screen. Where a file peaks later than its start, the cue leads by that much.
	-- the hook: the street car's horn as it goes by the lens at 0.87; sparks at 1.3; the whoof as BOOST lights at 2.05; the Roadster's whine peaking at the pass, 2.15; flames away
	{ "hook", 0.37, "hornPass", 1 }, { "hook", 1.3, "drag", 0.5 }, { "hook", 1.65, "elecPass", 1 }, { "hook", 1.93, "flame", 0.8 }, { "hook", 2.2, "flameBy", 0.7 },
	-- leans in, grips the wheel, something winding up, a gear on the cut
	{ "eyes", 0.1, "whine", 1 }, { "eyes", 0.3, "seat", 0.7 }, { "eyes", 0.55, "leather", 1 }, { "eyes", 1.05, "gear", 0.8 },
	-- the turn: BOOST lights, lets go at 1.02, the slide, lights again at 1.72 with the tyres biting
	{ "eyes", 1.13, "flame", 1 }, { "turn", 0, "flameBy", 0.8 }, { "turn", 1.0, "blowoff", 1 }, { "turn", 1.12, "brake", 0.55 },
	{ "turn", 1.6, "flame", 1 }, { "turn", 1.72, "flameBy", 0.8 }, { "turn", 1.74, "chirp", 1 },
	-- at the lens, its whine and flames go by at 0.25; the second cruiser on its brakes
	{ "copturn", 0, "elecPass", 0.8, 1.05, 1.6 }, { "copturn", 0, "flameBy", 0.8, nil, 0.4 }, { "copturn", 0.62, "brake", 0.5 },
	-- the crash: a deep roll under it, then the bits coming down
	{ "impact", 0.05, "rolling", 0.7, nil, nil, 1.55, 0.4 }, { "impact", 0.55, "junk", 0.7, nil, nil, 1.0, 0.3 }, { "impact", 0.6, "glassFall", 0.7 },
	-- the wreck: a hubcap spinning out, the horn stuck on (its siren winding down and the fire are in the mix)
	{ "wreck", 0.05, "hubcap", 0.75, nil, nil, 0.9, 0.3 }, { "wreck", 0.15, "hornStuck", 0.75, nil, nil, 0.75, 0.2 },
	-- he turns back to look, turns forward at 1.2; a swell that stops dead on the shock at 1.8; a low hit under it
	{ "lookback", 0.02, "seat", 0.6 }, { "lookback", 0.72, "reverse", 1 }, { "lookback", 1.2, "seat", 0.7, 1.1 }, { "lookback", 1.82, "sub", 0.6 },
	-- the friend lurches
	{ "whoa", 0.08, "seat", 1 }, { "whoa", 0.12, "cloth", 0.7 },
	-- a cruiser's whoop as the first comes into the picture; they whoop as they swing out; tyres bite as they stop
	{ "roof", 0, "blat", 0.5, 1.05 }, { "roof", 0.31, "blat", 1 }, { "roof", 0.81, "blat", 0.8, 0.92 }, { "roof", 1.21, "chirp", 0.8 },
	-- the officers out of their cruisers in front of them, belts jingling, another radio
	{ "behind", 0.05, "keys", 0.5 }, { "behind", 0.3, "radioFar", 0.8 },
	-- whistles at the car that isn't slowing
	{ "behind", 0.1, "whistle", 0.9 }, { "behind", 0.7, "radioFar2", 1 }, { "behind", 1.0, "whistle", 0.7, 1.02 },
	-- the long beat inside: the seat, the friend's hand out at him, hands tight on the wheel, a look; something winding up, a gear, his foot down, the whoof on the cut to the jets
	{ "set", 0.15, "seat", 0.6 }, { "set", 0.35, "cloth", 0.5 }, { "set", 0.7, "leather", 1.2 }, { "set", 1.25, "seat", 0.4, 1.1 }, { "set", 1.3, "whine", 0.8 },
	{ "set", 1.85, "gear", 1 }, { "set", 1.95, "pedal", 1 },
	-- the yoke hauled back: the grip's leather, his sleeves; the whoof as the jets light
	{ "pull", 0.2, "leather", 1 }, { "pull", 0.3, "cloth", 0.5 }, { "pull", 0.58, "flame", 1 },
	-- the flip: the blast, a big whoosh peaking as it goes over (over 0.25), flames; everything slows
	{ "pull", 0.7, "thruster", 1 }, { "jets", 0, "whooshBig", 1 }, { "over", 0.02, "flameBy", 0.9 }, { "upside", 0.25, "whoosh", 0.8, 0.5 },
	-- weightless: a low drop on the cut, loose things drifting and ringing slower; a swell that stops dead on the landing (land 0.85)
	{ "float", 0, "sub", 0.7 }, { "float", 0.18, "keys", 0.6, 0.75 }, { "float", 0.45, "reverseLand", 1 }, { "float", 0.5, "dogTags", 0.8, 0.8 }, { "float", 0.75, "keys", 0.5, 0.7 },
	-- down: the springs bottom out, sparks, the tyres on the second touch
	{ "land", 0.95, "springs", 1 }, { "land", 0.98, "drag", 1 }, { "land", 1.12, "chirp", 1 },
	-- thrown into the seats, the car still bouncing, things rattling
	{ "slam", 0, "cabinHit", 1 }, { "slam", 0.12, "seat", 1 }, { "slam", 0.15, "keys", 0.5 }, { "slam", 0.2, "springs", 0.4 },
	-- away: tyres, the whoof and blast at 0.3, whine and big whoosh peaking level with the lens at 0.85, a deep whoomp as it goes, flames
	{ "flyoff", 0, "chirp", 0.8 }, { "flyoff", 0.15, "whooshBig", 1 }, { "flyoff", 0.18, "flame", 1 }, { "flyoff", 0.3, "thruster", 1 }, { "flyoff", 0.35, "elecPass", 1 },
	{ "flyoff", 0.62, "rolling", 0.8 }, { "flyoff", 0.9, "flameBy", 1 },
	-- the cops' view: it's already going, a blast far off; his arms come up and down, his belt; a radio somewhere; a far low roll as it goes
	{ "gone", 0, "whooshLow", 0.5, 0.85 }, { "gone", 0.12, "thruster", 0.3, 0.8 }, { "gone", 0.95, "cloth", 0.5 }, { "gone", 1.02, "keys", 0.3 },
	{ "gone", 3.3, "radioFar", 0.45 }, -- 0.1 s before the cut, into the officer's scene (1.8 while the cut was at 1.9), clear of the twinkle
	-- the twinkle's chime (user 11-06: "make sparkle sound '118315466257318'"), its ring faded out by the cut
	{ "gone", GONE_TWINKLE.at, "sparkle", 1, nil, nil, 1.4, 0.4 },
	-- the officer: his sleeve as the free hand goes out and comes down; his belt as he turns to the footstep (times x 1.25 with the shot)
	{ "officer", 1.15, "cloth", 0.5 }, { "officer", 2.13, "cloth", 0.35 }, { "officer", 3.31, "cloth", 0.4 }, { "officer", 3.6, "keys", 0.35 },
	-- the chief's walk: keys on each foot-down, a trouser swish between, another radio far behind
	{ "leg", 0.07, "keys", 0.3 }, { "leg", 0.45, "cloth", 0.3 }, { "leg", 0.87, "keys", 0.45, 0.95 }, { "leg", 1.1, "radioFar", 0.5 }, { "leg", 1.67, "keys", 0.45, 1.05 },
	{ "leg", 2.05, "cloth", 0.3 }, { "leg", 2.47, "keys", 0.4 }, { "leg", 2.7, "radioFar2", 0.7 },
	-- the voice is on top from here: sleeves only, low; the arms snap up on "Ugh!" at 0.12, jabs at 0.61 and 1.66
	{ "rant", 0.06, "cloth", 0.7 }, { "rant", 0.41, "keys", 0.2 }, { "rant", 0.56, "cloth", 0.3 }, { "rant", 1.61, "cloth", 0.3 },
	-- the phone (no voice in this shot): radio behind him, the phone out at 0.8, up to the ear at 1.5, a click as it connects
	{ "phone", 0.25, "radioFar2", 0.5 }, { "phone", 0.8, "cloth", 0.4 }, { "phone", 1.52, "cloth", 0.6 }, { "phone", 1.62, "phoneClick", 1 },
	{ "call", 0.42, "cloth", 0.3 },
	-- the last word: turns and points; once it's said (2.16), a cruiser's whoop, then the big one as the picture goes
	{ "point", 0.18, "cloth", 0.5 }, { "point", 2.35, "blat", 0.45 }, { "point", 2.9, "braam", 1 },

	-- THE USER'S PICKS (11-05). The cruiser behind on its loudspeaker while we're close on him: "Pull over!" (0.05-0.75); he hears it, brows down, leans into it, the hit at 0.85
	{ "eyes", 0.05, "pullOver", 1 },
	-- both mouths wide in the air (user: "you have to adjust scream audio in air to match"): the file's silence skipped and slowed a little with the float, so the scream
	-- runs from 0.12 to 1.07 of it, the mouths opening from 0 to 0.45 and open to the cut
	{ "float", 0.08, "scream", 1, 0.85 },
	-- thrown into their seats (slam 0-0.1), then the friend's woah from 0.12 to 0.97 (CineClips.friendLand's mouth goes with it)
	{ "slam", 0.07, "woah", 1 },
})
-- Footsteps: on the chief's foot-downs (chiefWalkSlow: a foot down every 0.8 s). The first is heard before we see him, over the officer. { time, volume x }
-- (11-06 later, with the gasp's close-up before the shoe: the first one at the end of the officer's shot, the one he turns to and gasps at, the next
-- in the close-up after his gasp)
do
	local at = Shots.ById.leg.t
	local gasp = Shots.ById.gasp.t
	Shots.Steps = { { gasp - 0.55, 0.4 }, { gasp + 0.8, 0.55 }, { at + 0.05, 0.7 }, { at + 0.85, 1 }, { at + 1.65, 1 }, { at + 2.45, 0.9 } }
end

-- Voice lines by film time (Config.Voices rows), in time order: the chief's (the shots' cuts land in their gaps) and the friend's (user 11-06: "make him
-- say oh no!", "when they land say 'fhew'", "when they leave they need to say '109141386783978' bye as they fade away": the bye while the car is a speck
-- going away up Grand; since 11-06 it's gone under a star's twinkle at 2.45, GONE_TWINKLE).
-- 11-06 later: "make the bye earlier" (gone +1.5 -> +0.3, the car still close), the laugh right after it, and the cops' "Police, stop your car!" as the
-- Roadster comes at the barricade (behind, from its first frame).
do
	local list = {
		{ Shots.ById.rant.t, 1 }, { Shots.ById.call.t, 2 },
		{ Shots.ById.whoa.t + 0.14, 3 }, { Shots.ById.slam.t + 1.05, 4 }, { Shots.ById.gone.t + 0.3, 5 }, { Shots.ById.gone.t + 0.95, 6 },
		{ Shots.ById.behind.t + 0.05, 7 }, { Shots.ById.officer.t + 0.15, 8 },
		-- (11-06: "when driving at the cops have the passenget say "78401223414948" quietly though") the friend's scream in the in-car beat as they drive
		-- at the barricade, once "Police, stop your car!" is over (its words end at behind + 2.63), done before the yoke pull
		{ Shots.ById.set.t + 1.05, 9 },
		-- (11-06 later, user: "add a scene between them where its a closeup of the cop ghasping. gasp sfx '9125572450'") his gasp in the close-up
		{ Shots.ById.gasp.t + 0.1, 10 },
	}
	table.sort(list, function(a, b)
		return a[1] < b[1]
	end)
	Shots.Voices = list
end
-- Words in a one-shot (Shots.Cues) shown like a voice's, so every word heard has its subtitle: { from, to, text } in film time.
Shots.Captions = {
	{ Shots.ById.eyes.t + 0.05, Shots.ById.eyes.t + 0.75, "Pull over!" }, -- the cruiser's loudspeaker (the file's words 0-0.7)
	{ Shots.ById.slam.t + 0.12, Shots.ById.slam.t + 0.97, "Woah!" }, -- the friend's woah (its cue at 0.07, from 0.2 into the file)
}

-- The film-time windows its clock runs at x1 (Config.Cine.Natural): each `natural` voice row's line, from the cut it starts on to the cut after it
-- ends (the film's end for the last shot), so the speed only changes on a cut. voices = Config.Voices.
function Shots.naturalWindows(voices: { any }): { { number } }
	local out = {}
	for _, v in Shots.Voices do
		local row = voices[v[2]]
		if row and row.natural then
			local from = Shots.shotAt(v[1]).t
			local last = Shots.shotAt(v[1] + row.length - 1e-6)
			table.insert(out, { from, last.t + last.len })
		end
	end
	table.sort(out, function(a, b)
		return a[1] < b[1]
	end)
	return out
end

function Shots.shotAt(t: number): (any, number)
	local list = Shots.List
	for i = #list, 1, -1 do
		if t >= list[i].t then
			return list[i], i
		end
	end
	return list[1], 1
end

return Shots
