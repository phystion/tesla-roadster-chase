-- RoadsterGeometryV2: the Roadster V2's body (2026-11-06; the car model local copy's RoadsterGeometry, taken whole). VisualsV2 builds from it.
-- RoadsterGeometry: pure-Luau generator for the hero Roadster body shell.
-- No Instances are created here. build(res) returns triangle lists per material
-- group so Visuals can turn the same shape into EditableMesh MeshParts or into
-- exact WedgePart triangles (fallback).
-- Car faces -Z, wheels rest on y = 0, centred on x = 0 / z = 0. Units are studs.
--
-- Faceted body after the user's reference sheet (assets/references/roadster-rear/reference_sheet.png), read off it 1:1 on 2026-11-04. Flat panels,
-- crisp straight creases, only the glass roof gently arced. Each half-section is a fixed chain of points with one panel between neighbours:
--   C    centre line (hood plane / roof glass / deck plane)
--   ...  roof arc points (on the flat plane on the hood and deck)
--   X1   hood: the plane's edge; cabin: roof-glass edge
--   F    cabin: the white roof rail's lower edge = the side window's top (hood, deck: a row on the facet)
--   B    hood: K1, the fender's inner crease; cabin: side-window bottom (the belt); deck: where the buttress begins
--   K    hood: K2, the fender's outer crease; door: a row on the shoulder between the belt and M
--   M    the widest crease, the car's main line from the nose's corner to the tail's sharp corner
--   D    where the paint ends and the black lower body begins (also the door's bottom edge)
--   L    a row on the black
--   E    lower edge: sill line, or the wheel-arch circle inside the arches
-- Inside a region the vertex normals are angle-weighted averages across every edge folding less than CREASE_DEG (smoothNormals); region borders stay
-- crisp. Strips that meet share their edge points and a final pass splits any triangle with a vertex inside its edge (T-junctions crack open as
-- sparkling seams). The cabin sees the canopy frame and C-pillar from inside through reversed copies in the Cabin group.

local Geometry = {}

local V3 = Vector3.new
local sqrt, abs, max, min, clamp = math.sqrt, math.abs, math.max, math.min, math.clamp

local P = {
	-- 2026-11-04, the user's reference sheet, 1:1 ("add 1:1 rounding, car shape and depth in that image", "make back and car sharp like
	-- referenced model"): every number below was read off the sheet's side and top views through a grid in car coordinates (scale: studs per
	-- pixel that fits our 1.3 radius wheels; a 3 % shorter wheelbase between the axles, which are the physics and don't move).
	-- 2026-11-04 evening, the real car (the user's photos and "The Ramp Roadster.mp4"; "back of the car needs to be more accurate", "back sticks out too much", "make the car body sharper"):
	-- the side photo, its perspective taken out with the two wheels: the tail ends 0.75 behind the tyre (the drawn sheet had it 1.2), its top a flat shelf; a long pointed nose;
	-- the windshield one straight line up to a corner at the roof's front, the roof then falling in nearly a straight line to the shelf.
	-- 2026-11-04 night (user: "back sticks out way too much", "back needs to be improved too to look shaped and sharper like actual model"), the daylight photo straight from behind and the side
	-- photo, with the wheels' true size as the scale: the tail's top is a thin flat shelf at y 3.24, the wall under it leans in 0.31 a stud, so low down the tyres are the rearmost thing; the
	-- fender's rear edge runs straight from the shelf's corner down to the arch at z 6.2, and behind that edge there is no body side at all.
	ZNOSE = -8.0, ZTAIL = 6.9,        -- the body's ends; nothing stands further back than the tail's top edge
	ZFEND = 6.2,                      -- where the rear arch stops and the fender's rear edge starts (the wing's raised trailing edge, 8.4, stands further back: measured off the rear shot)
	ZF = -4.8, ZR = 5.0,              -- axles, wheelbase 9.8
	WX = 3.08, RW = 1.3, TW = 0.9,    -- visual wheel centre x (the physics wheel is at 3.2: on the sheet the tyres sit under the body's edge), radius (2.6 dia), tyre width
	TWR = 1.1,                        -- wider rear tyres (visual only; rear sheet)
	RA = 1.42, RAR = 1.48, LEG = 0.14, -- arch radius front, rear (the sheet's rear arch is bigger), near-vertical arch leg ramp
	XIN = 2.42,                       -- inner wheel-well wall
	ZCOWL = -4.46, ZAP = -3.55,       -- windshield base across the hood; the A-pillar's foot, where the glass is widest (the side photos and photos 1, 2: the base far forward, long diagonals to the feet. The overhead shot alone reads it further back: its close camera squashes depth at the far end)
	ZRG = 4.1,                        -- the cabin's rear wall
	ZSW = 3.0,                        -- rear end of the side windows
	-- 2026-11-05, the sixth version, the overhead shot (user: "make back and top shape of car 1:1 with last 2 images"), read through cameras fitted to five frames of "The Ramp Roadster.mp4" and the user's picture, 1 px rms: the glass runs on much further back than the sheet drew it
	ZGE = 5.58, ZTIP = 5.62,          -- the roof glass's chopped rear end: corners, middle of its very shallow V
	-- Fourteenth version (user: "make the wing poart that connects to car the wing and the car need straight edges"): the wing's cut (WING_CUT) runs exactly along a section here and
	-- along a row of its own (YWING, sectionPoints' W) down the side, so no triangle is split by it; split, the lid's corner where the two cuts meet was a staircase
	ZWING = 5.66, YWING = 2.73,
	ZBP0 = 1.17, ZBP1 = 1.31,         -- where the door's glass ends; no pillar between them (user: "dont add a gap in the window")
	-- cabin floor top (0.95 until 2026-10-21; lowered 0.2 with the seats so the more upright
	-- occupants sit lower in the cabin, user: "it needs to be a little lower")
	FLOOR_IN = 0.75,
	ROOFCTL = 0.7,                    -- roof glass arc: flat top rounding gently to its edge
	FRAME = 0.13,                     -- width of the body-colour frame strip (A-pillar / roof rail)
	-- Nose: a slightly convex edge in plan, the face under the hood leaning back. Tail: leaning forward toward the bottom.
	WARPN = 0.08, LEANN = 0.26, WARPPOWN = 4, WARPLN = 1.2,
	LEANT = 0.31, WARPLT = 0.35,
}
P.YA = P.RW
Geometry.P = P

-- Monotone cubic (Fritsch-Carlson) interpolation through {x, y} keys.
local function curve(keys)
	local n = #keys
	local xs, ys, ms, ds = table.create(n), table.create(n), table.create(n), table.create(n)
	for i, k in ipairs(keys) do xs[i], ys[i] = k[1], k[2] end
	for i = 1, n - 1 do ds[i] = (ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]) end
	ms[1], ms[n] = ds[1], ds[n - 1]
	for i = 2, n - 1 do
		if ds[i - 1] * ds[i] <= 0 then ms[i] = 0 else ms[i] = (ds[i - 1] + ds[i]) / 2 end
	end
	for i = 1, n - 1 do
		if ds[i] == 0 then
			ms[i], ms[i + 1] = 0, 0
		else
			local a, b = ms[i] / ds[i], ms[i + 1] / ds[i]
			local s = a * a + b * b
			if s > 9 then
				local t = 3 / sqrt(s)
				ms[i], ms[i + 1] = t * a * ds[i], t * b * ds[i]
			end
		end
	end
	return function(x)
		if x <= xs[1] then return ys[1] end
		if x >= xs[n] then return ys[n] end
		local lo, hi = 1, n
		while hi - lo > 1 do
			local mid = (lo + hi) // 2
			if xs[mid] <= x then lo = mid else hi = mid end
		end
		local h = xs[hi] - xs[lo]
		local t = (x - xs[lo]) / h
		local t2, t3 = t * t, t * t * t
		return (2 * t3 - 3 * t2 + 1) * ys[lo] + (t3 - 2 * t2 + t) * h * ms[lo]
			+ (-2 * t3 + 3 * t2) * ys[hi] + (t3 - t2) * h * ms[hi]
	end
end

local function lerp(a, b, t) return a + (b - a) * t end

-- Straight between its keys: the sheet's creases are straight lines.
local function straight(keys)
	return function(z)
		if z <= keys[1][1] then return keys[1][2] end
		for i = 1, #keys - 1 do
			local a, b = keys[i], keys[i + 1]
			if z <= b[1] then return a[2] + (b[2] - a[2]) * (z - a[1]) / (b[1] - a[1]) end
		end
		return keys[#keys][2]
	end
end

-- Thirteenth version (2026-11-06, user: "the edges of the car FIX THEM, they are not straight they are really weirdly ridgid"): a line drawn straight between keys
-- bends at every key, and on the long lines those bends were 2 to 14 degrees each (measured along every row at 0.25 steps): the band's top edge, the shoulder M along
-- the door, the window's lower edge, the A-pillar, the roof rail, the rear glass's sides and the fins' crests each read as a row of little ridges. Now a line is either
-- one straight line where the real car's is straight (the A-pillar, the rear glass's sides, the crests) or one smooth curve through the same keys (no bend anywhere);
-- the corners the car really has (the nose, the roof's front, the window's tip, the glass's end) stay corners. joined: one function up to z0, the other after it.
local function joined(z0, a, b)
	return function(z)
		if z <= z0 then return a(z) end
		return b(z)
	end
end

-- Feature lines as functions of z (right half; the left side mirrors).
local C = {}
-- Hood: one flat plane between straight parallel edges, from the light bar up to the windshield base.
-- 2026-11-05, user: "car needs to be more flat for its shape". The side photo laid over this car with the wheels matched: the real nose is about 2.4 studs longer, so its hood rises less steeply (about 11 degrees; ours rose 18, 13 now),
-- and the cabin hunched up at the end of it. The nose's length stays (the collision box), so: its edge up to the real car's height (1.95), the cowl and the roof down, the shoulder M one straight line from the door to the tail.
-- 2026-11-05, user: "The front isnt too bad but it looks like it has an indent": the hood sat in a valley between the fender's top and the arch's bulge (the wheels are bigger than the real car's against the body). The real hood's edge is its ridge: the cowl up 0.1, and from the hood's edge the fender's top goes level or down, never up.
local NOSE_Y, COWL_Y = 1.95, 2.89 -- (cowl 2.85 until the eighth version: the hood now rises with M, so the fender's flat top is level with its edge to 0.03, no valley)
local TAIL_Y = 3.24 -- the shelf
C.hoodY = function(z)
	local t = clamp((z - P.ZNOSE) / (P.ZCOWL - P.ZNOSE), 0, 1)
	-- one flat plane (eighth version, user: "car model front has bumps and isnt straight, make sure no bumps at all"; the sixth's hair of crown is gone, and the fenders' tops are now one flat surface from its edge down to M, so no valley)
	return lerp(NOSE_Y, COWL_Y, t)
end
C.xHood = straight({ { P.ZNOSE, 2.2 }, { P.ZCOWL, 2.0 } })
-- The fender's top is two flat facets meeting at the hood's front corner (the sheet's front 3/4 and top): K1 runs from that corner to the
-- high point beside the A-pillar's foot, K2 out to the wheel arch, then back along the arch's top to the same high point.
C.xK1 = straight({ { P.ZNOSE, 2.2 }, { -4.37, 3.0 }, { P.ZAP, 2.9 } })
C.xK2 = straight({ { P.ZNOSE, 2.2 }, { -5.98, 3.42 }, { -4.37, 3.0 }, { P.ZAP, 2.9 } })
C.yK2 = straight({ { P.ZNOSE, NOSE_Y }, { -5.98, 2.18 }, { -5.83, 2.34 }, { -5.5, 2.57 }, { -5.2, 2.68 }, { -5, 2.72 }, { -4.37, 2.86 }, { P.ZAP, 2.88 } })
-- K1 lies on the straight line from the hood's edge to K2: one flat facet, so no valley along the hood
local yK1Rear = straight({ { -4.37, 2.86 }, { P.ZAP, 2.88 } })
C.yK1 = function(z)
	if z >= -4.37 then return yK1Rear(z) end
	local xa, ya, xb, yb = C.xHood(z), C.hoodY(z), C.xK2(z), C.yK2(z)
	return lerp(ya, yb, clamp((C.xK1(z) - xa) / max(1e-6, xb - xa), 0, 1))
end
-- M: the car's main line, the widest crease: from the nose's corner over the front arch, along the top of the side to the tail's sharp corner.
-- (thirteenth: one smooth curve from the nose's corner to z 5 through the same keys; straight between them it bent at each, up to 9 degrees over the front wheel. From 5 back
-- the old straight line, so nothing behind the wing's cut (5.66) moves: the lid's meshes stay as uploaded)
C.xM = joined(5, joined(-5.98, straight({ { P.ZNOSE, 2.2 }, { -5.98, 3.42 } }),
	curve({ { -5.98, 3.42 }, { -5.4, 3.46 }, { -4.8, 3.47 }, { -4.2, 3.5 }, { -3.85, 3.54 }, { -2.75, 3.53 }, { 1.41, 3.46 }, { 3, 3.42 }, { 5, 3.34 } })),
	straight({ { 5, 3.34 }, { P.ZTAIL, 3.2 } }))
-- In plan M is one straight line to the tail's corner (it stays straight in every overhead frame). From the side it sweeps: climbing along the door, nearly level behind the rear axle, so the top surface and the side close to a needle at the tail's corner (the dark front 3/4).
-- Eighth version (user: "car model front has bumps and isnt straight, make sure no bumps at all on car model", "Make it 1:1 with rreference imagees"): one straight line from the nose's corner
-- up over the front wheel (slope 0.275: it clears the arch by 0.06 where it comes closest, z -5.19), then nearly level along the door, then up to the tail. The sixth's M ran
-- low along the door (2.33 at -3.85) and was lifted over the arch onto its lip (maxWidthY), a hump over each front wheel. On the real car (the side photo, the front 3/4,
-- the wing photo) the side is one tall flat face with the arch cut into it and the window sitting right on top of it; nothing rises and falls over the wheel.
-- (thirteenth: from -3.05 to 5 one smooth curve through the same keys; straight between them M bent 3 degrees at the door's rear edge and again behind it. The straight
-- rise over the front wheel and its corner at -4.8 stay: that is the eighth version's line. From 5 back the old straight lines: the lid's meshes don't move)
C.yMbody = joined(5, joined(-3.05, straight({ { P.ZNOSE, NOSE_Y }, { -4.8, 2.83 }, { -3.05, 2.835 } }),
	curve({ { -3.05, 2.835 }, { 1.41, 2.86 }, { 3, 3.02 }, { 4, 3.1 }, { 5, 3.17 } })),
	straight({ { 5, 3.17 }, { 5.9, 3.21 }, { P.ZTAIL, TAIL_Y } }))
-- D: where the paint ends and the black lower body begins: level at the front, rising toward the rear wheel; behind it from the arch up to the
-- tail's corner. Its x is the arch lip's where the lip is lower than M, so the haunch flares from M out to the lip.
-- (thirteenth: between the arches and round the rear one each is one smooth curve through the same keys. Straight between them the white edge over the set-in black band
-- bent at every key, 2 to 4.5 degrees along the door: with the band set in, that edge is the sharpest line on the side)
-- Fourteenth version (user: "you didnt make all surfaces straight theres still lines from surfaces not being perfectly straight", "i still see edges that are not straight"):
-- the fender's rear edge, from the arch's end (ZFEND) to the tail's corner, is ONE straight line as it lies on the car: the very line the pale fin's outer edge runs along
-- (rear_model.py: XB, YB, ZB -> XK, YK, ZK). The tail's lean (endWarp) moves every point under the shelf forward near the tail, the more the closer to it, so at each
-- section the edge is put where the lean lands it on that line. Until now it ran straight to (6.75, 2.73) before the lean and level from there: the lean bent it at 6.55
-- and again at 6.75, and between it and the fin's edge a dark notch opened at the corner.
local REAR_A = { x = 3.6, y = 2.166, z = P.ZFEND }
local REAR_K = { x = 3.386, y = 2.73, z = P.ZTAIL - P.LEANT * (TAIL_Y - 2.73) } -- the tail's corner where it lies (6.742)
local function rearEdgeAt(z)
	local tt = (P.ZTAIL - z) / P.WARPLT
	local w = if tt < 1 then (1 - max(0, tt)) ^ 2 else 0
	local dzK, dyK = REAR_K.z - REAR_A.z, REAR_K.y - REAR_A.y
	-- the leaned z of the point at s along A -> K: z - LEANT * (TAIL_Y - y(s)) * w = A.z + s * dzK, with y(s) = A.y + s * dyK
	local s = clamp((z - REAR_A.z - P.LEANT * (TAIL_Y - REAR_A.y) * w) / (dzK - P.LEANT * dyK * w), 0, 1)
	return lerp(REAR_A.x, REAR_K.x, s), lerp(REAR_A.y, REAR_K.y, s)
end
local xDFront = joined(-3.38, straight({ { P.ZNOSE, 2.38 }, { -5.98, 3.46 }, { -5.4, 3.5 }, { -4.8, 3.52 }, { -4.2, 3.56 }, { -3.38, 3.54 } }),
	curve({ { -3.38, 3.54 }, { -3, 3.46 }, { 1, 3.3 }, { 3.5, 3.42 }, { 4.2, 3.56 }, { 5, 3.62 }, { 5.6, 3.64 } }))
local xDArchEnd = straight({ { 5.6, 3.64 }, { P.ZFEND, 3.6 } }) -- (from 5.6 the old straight line: behind the wing's cut, 5.66, nothing moved until the fourteenth)
C.xD = function(z)
	if z <= 5.6 then return xDFront(z) end
	if z <= P.ZFEND then return xDArchEnd(z) end
	return (rearEdgeAt(z)) -- behind the arch: the fender's rear edge, seen from behind it flares out from the shelf's corner down to the widest point
end
C.yRear = function(z)
	if z <= P.ZFEND then return REAR_A.y end
	local _, y = rearEdgeAt(z)
	return y
end
C.yD = joined(P.ZFEND, joined(-3.38, straight({ { P.ZNOSE, 0.98 }, { -3.38, 0.98 } }),
	curve({ { -3.38, 0.98 }, { -3, 0.98 }, { 0.52, 1.13 }, { 1.17, 1.19 }, { 2.04, 1.33 }, { 3.5, 1.62 }, { P.ZFEND, 2.166 } })),
	C.yRear)
-- The fender's rear edge in the side view: from the arch (at ZFEND the arch circle is at y 2.166) up to the tail's corner at y 2.73, then a short upright face up to the shelf (the side photo: no needle). From behind it's still one straight line to the shelf's corner: C.xD.
-- (No black cheek in the side skin any more: behind the arch the black is on the wall, rear_model.py's plates.)
-- Behind the rear arch the side stops at about the axle's height: under it the tyre stands in the open, seen from behind too (the stage photo's tread)
local xSillBase = straight({ { P.ZNOSE, 2.44 }, { -6.36, 3.25 }, { -3.24, 3.15 }, { 3.38, 3.15 }, { P.ZFEND, 3.58 } })
local ySillBase = straight({ { P.ZNOSE, 0.6 }, { -6.36, 0.5 }, { -3.24, 0.46 }, { 3.38, 0.45 }, { P.ZFEND, 0.45 } })
C.xSill = function(z) return z >= P.ZFEND and C.xD(z) or xSillBase(z) end
C.ySill = function(z) return z >= P.ZFEND and C.yRear(z) or ySillBase(z) end
-- Side windows: bottom edge (beltline) in plan and height, straight from the door's front to the sharp rear tip.
-- The window's lower edge, off the overhead frames and the side photo: nearly straight back to a lower corner at z 2.6, then a short blunt end up to the rail (not a needle: every photo has it).
-- (thirteenth: the window's lower edge one smooth curve from the A-pillar's foot to its lower rear corner at 2.6, then the straight blunt end; it bent at every key)
C.xBelt = joined(2.6, curve({ { P.ZAP, 2.92 }, { -2.1, 2.85 }, { -0.87, 2.76 }, { 0.55, 2.68 }, { 1.44, 2.62 }, { 2.15, 2.53 }, { 2.6, 2.44 } }),
	straight({ { 2.6, 2.44 }, { P.ZSW, 2.08 } }))
-- Eighth version (user: "make sure no bumps at all on car model"): it only ever rises. The seventh's sagged 0.06 along the front of the door (2.88 -> 2.82 at -1.33), which with M
-- now level along the door put the window's edge under M there (a trough along the door's top). Starts where the fender's flat top puts the A-pillar's foot (section at ZAP: 2.900).
C.yBelt = joined(2.6, curve({ { P.ZAP, 2.9 }, { -2.6, 2.905 }, { -1.33, 2.915 }, { 0, 2.98 }, { 1.43, 3.17 }, { 2.6, 3.33 } }),
	straight({ { 2.6, 3.33 }, { P.ZSW, 3.7 } }))
-- Roof glass: one long sheet from the hood to the blunt end on the deck. X1 is its half-width: widest at the A-pillar's foot, narrowing in a
-- straight line, a convex arc across its rear end.
-- The roof, off the side photo: the windshield is one straight line up to a corner at z -1.96, then a shallow top, then nearly straight down to the tail's shelf.
-- (the side photo, the car scaled to our length, the daylight photo for the deck: the windshield one straight line, rounding over at about -1.25; full over the seats; still high past the window's tip, falling to the deck)
local ROOF_Z = -1.62
-- Eleventh version (user: "1:1 with" the high rear view, shots\ref_rear_high_user_2026-11-06.webp): behind the side window the glass sinks between the fins, 0.15 lower at its end
-- (3.46 until then), so the fins' inner walls stand tall and steep beside it (the photo's bright and dark triangles) and the glass faces back more (the photo reads it long).
-- The crests stay exactly where they were (roofTopTenth below), so the side view's line over the back doesn't move.
local roofTop = curve({ { ROOF_Z, 3.81 }, { -1.25, 3.925 }, { -0.9, 3.98 }, { -0.5, 4.01 }, { -0.18, 4.02 }, { 0.74, 4.02 }, { 1.68, 3.97 }, { 2.64, 3.89 }, { 3.3, 3.785 }, { 3.94, 3.66 }, { 4.8, 3.48 }, { P.ZTIP, 3.31 } })
local roofTopTenth = curve({ { ROOF_Z, 3.81 }, { -1.25, 3.925 }, { -0.9, 3.98 }, { -0.5, 4.01 }, { -0.18, 4.02 }, { 0.74, 4.02 }, { 1.68, 3.97 }, { 2.64, 3.89 }, { 3.3, 3.8 }, { 3.94, 3.71 }, { 4.8, 3.57 }, { P.ZTIP, 3.46 } })
C.roofY = function(z)
	if z <= ROOF_Z then return lerp(COWL_Y, 3.81, clamp((z - P.ZCOWL) / (ROOF_Z - P.ZCOWL), 0, 1)) end
	return roofTop(z)
end
-- Thirteenth version ("the edges of the car ... not straight ... weirdly ridgid"): the A-pillar, from its foot (ZAP) to the roof's front corner (ROOF_Z), is ONE straight line: the
-- glass's half-width, the crown and the roof's centre are all straight there (they bent at -3, -2.35 and -2: the pillar's edge kinked 6.5, 4.5 and 3 degrees). Over the roof
-- to the side window's tip each is one smooth curve through the old keys; behind the tip the rear glass's sides are straight to its end (they bent at 3.65 and 4.25).
-- The A-pillar's top at ROOF_Z keeps the old values there (half-width 2.1208, crown 0.0948).
local ROOF_X, ROOF_CROWN = 2.1208, 0.0948
C.crown = joined(ROOF_Z, straight({ { P.ZCOWL, 0 }, { P.ZAP, 0.27 }, { ROOF_Z, ROOF_CROWN } }),
	curve({ { ROOF_Z, ROOF_CROWN }, { -1, 0.07 }, { 1, 0.05 }, { P.ZSW, 0.02 }, { 4.25, 0 }, { P.ZTIP, 0 } }))
-- The roof glass from above, read off the overhead frames: in fast from the A-pillar's foot to where the pillar meets the roof, nearly parallel along the seats, straight in to a short chopped end close to the tail.
local xGlass = joined(P.ZSW, joined(ROOF_Z, straight({ { P.ZCOWL, 2.0 }, { P.ZAP, 2.78 }, { ROOF_Z, ROOF_X } }),
	curve({ { ROOF_Z, ROOF_X }, { -1.25, 2.03 }, { -0.5, 1.96 }, { P.ZBP0, 1.92 }, { 2.4, 1.88 }, { P.ZSW, 1.78 } })),
	straight({ { P.ZSW, 1.78 }, { P.ZGE, 1.02 } }))
C.xX1 = function(z)
	if z <= P.ZGE then return xGlass(z) end
	return xGlass(P.ZGE) * clamp(1 - (z - P.ZGE) / (P.ZTIP - P.ZGE), 0, 1)
end
-- The white rail between the roof glass and the side windows: thin, widening only toward the window's tip, then running out on the deck (the overhead frames).
-- (thirteenth: straight up the A-pillar, one smooth curve over the roof, straight beside the rear glass; the rail's top at ROOF_Z keeps the old 0.1216)
C.frame = joined(ROOF_Z, straight({ { P.ZAP, 0.13 }, { ROOF_Z, 0.1216 } }),
	curve({ { ROOF_Z, 0.1216 }, { -1.25, 0.12 }, { 0.09, 0.15 }, { 1.7, 0.22 }, { 2.7, 0.27 }, { P.ZSW, 0.3 } }))
C.frameRear = straight({ { P.ZSW, 0.3 }, { P.ZGE, 0.25 } })
-- The white roof rail's lower edge = the side windows' top edge: straight lines under the roof's.
-- (Starts at 2.901, 2.88 until the eighth version: the raised cowl put the fender's F row 0.02 higher at the A-pillar's foot, a step.)
-- (thirteenth: straight up the A-pillar to ROOF_Z, where it keeps its old height 3.6769, then one smooth curve over the roof to the window's tip)
C.yF = joined(ROOF_Z, straight({ { P.ZAP, 2.901 }, { ROOF_Z, 3.6769 } }),
	curve({ { ROOF_Z, 3.6769 }, { -1.25, 3.82 }, { -0.6, 3.9 }, { 0.5, 3.92 }, { 1.5, 3.85 }, { 2.2, 3.78 }, { 2.66, 3.72 }, { P.ZSW, 3.7 } }))
-- Deck, behind the glass: nearly level to the shelf at the tail. Behind the side window the top of the car is a crest and a big flat haunch: the crest (B) runs straight from the window's tip to the tail's edge at x 1.5 (a soft light band in every overhead frame), the haunch falls from it to M, steep at the window, flat at the tail, a needle at the tail's corner. K: a row half way down the haunch.
-- (eleventh version: starts at the lowered glass's end, 3.31; 3.46 until then. Nearly level to the shelf: "make top surface of car flat")
C.deckY = straight({ { P.ZTIP, 3.31 }, { P.ZTAIL, TAIL_Y } })
C.xBd = straight({ { P.ZSW, 2.08 }, { P.ZTAIL, 1.5 } })
-- Tenth version (user: "1:1 with" the high rear view, shots\ref_rear_high_user_2026-11-06.webp): fins. Along the rear glass the crest stands above the glass's edge, so its inner wall
-- faces the glass (the photo's dark bands beside it), highest near the glass's end; behind the glass it fades to the deck's level at the tail (the photo's dark triangles behind the
-- glass's corners), and the deck between the fins stays one flat plane (2026-11-05, user: "make top surface of car flat"; the sixth's peaks stood on the deck itself).
-- At ZSW it starts at the side window's rear tip (3.70), where it always met it.
-- Thirteenth version ("the edges of the car ... not straight ... weirdly ridgid"): the crest is two straight lines, from the window's tip to its highest point over the glass's end
-- (the tenth's height there, 0.37 over the glass: the photo's tall dark walls) and from there down to the tail, as in the high rear view, where it is one sharp straight line.
-- It used to follow the tenth version's glass edge plus a lift (FIN), which rose 0.12 over that line by z 3.9 and bent at 3.9, 4.8 and the glass's end: a wavy crest.
local YB_GE = roofTopTenth(P.ZGE) + 0.22 -- (the tenth's glass edge there plus the tenth's FIN at the glass's end: 3.685)
local crestFront = straight({ { P.ZSW, 3.7 }, { P.ZGE, YB_GE } })
-- behind the glass's end exactly the old crest (the tenth's deck plus the lift running out to the tail), so nothing behind the wing's cut moves
local deckYTenth = straight({ { P.ZTIP, 3.46 }, { P.ZTAIL, TAIL_Y } })
local FIN_REAR = straight({ { P.ZGE, 0.22 }, { P.ZTAIL, 0 } })
C.yBd = function(z)
	if z <= P.ZGE then return crestFront(z) end
	return deckYTenth(z) + FIN_REAR(z)
end
-- Tail face: a black band under the sharp top edge (Visuals lays the red bar on it); under REAR_OPEN_Y it's open: the tail panel, the grill
-- and the side plates are build/tools rear_model.py's meshes (no mesh: Visuals' TailCover parts).
local REAR_PAINT_Y = 2.9
local REAR_OPEN_Y = 2.96
Geometry.curves = C
-- Doors (2026-10-21): the shut lines Visuals draws, which also cut the doors out of the shell.
-- Painted panel from FRONT back to a rear edge leaning from (door bottom, REAR_BOTTOM) up to
-- (ridge K, REAR_TOP), from ABOVE_SILL over the sill crease up to the window bottom; the side
-- window (cowl to the B-pillar) and the cabin wall behind the panel go with it. A gull-wing door
-- also takes its half of the roof glass and the roof rail from GULL_FRONT to the B-pillar.
local DOOR = { FRONT = -3.05, REAR_BOTTOM = 0.52, REAR_TOP = 1.41, ABOVE_SILL = 0.16, GULL_FRONT = -2.0 }
Geometry.DOOR = DOOR

local function nearestAxle(z)
	local dF, dR = z - P.ZF, z - P.ZR
	if abs(dF) < abs(dR) then return dF, P.ZF, P.RA end
	return dR, P.ZR, P.RAR
end

-- Lower edge of the side panel: arch circle, steep leg ramp, or sill line.
-- mode "sill"/"arch" pins one side of a vertical leg (low-resolution build).
local function lowerEdge(z, mode)
	if z >= P.ZFEND then return C.yRear(z) end
	local dz, _, R = nearestAxle(z)
	local a = abs(dz)
	local sill = C.ySill(z)
	if mode == "sill" then return sill end
	if a <= R + 1e-6 then return P.YA + sqrt(max(0, R * R - dz * dz)) end
	if mode == "arch" then return P.YA end
	if a < R + P.LEG then
		local t = (a - R) / P.LEG
		t = t * t * (3 - 2 * t)
		return P.YA + (sill - P.YA) * t
	end
	return sill
end
Geometry.lowerEdge = lowerEdge

-- Height of the widest crease M: its line, lifted onto the arch lip where the lip rises above it.
local function maxWidthY(z)
	local y = C.yMbody(z)
	local dz, _, R = nearestAxle(z)
	if abs(dz) <= R then
		y = max(y, P.YA + sqrt(max(0, R * R - dz * dz)))
	end
	return y
end

local function section(z, mode)
	local s = { z = z, mode = mode }
	s.xM, s.yM = C.xM(z), maxWidthY(z)
	s.xD, s.yD = C.xD(z), C.yD(z)
	s.xSill, s.ySill = C.xSill(z), C.ySill(z)
	s.yL = s.yD - DOOR.ABOVE_SILL
	s.yE = lowerEdge(z, mode)
	local function onLine(ax, ay, bx, by, d)
		local len = sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay))
		local f = len > 1e-6 and min(d / len, 1) or 0
		return lerp(ax, bx, f), lerp(ay, by, f)
	end
	-- the fender's top ahead of the window: ONE flat surface from X1 (the hood's edge, then the windshield's) down to M, with its rows B and K on that line (eighth version:
	-- the sixth's K1 / K2 were creases of their own, K2 out to 3.42 and up along the arch, the bumps the user saw). At ZAP B lands on the side window's front corner.
	local function fenderRows()
		local t = clamp((z - P.ZNOSE) / (P.ZAP - P.ZNOSE), 0, 1)
		local tB = lerp(0.33, clamp((C.xBelt(P.ZAP) - s.xX1) / max(1e-6, s.xM - s.xX1), 0.05, 0.5), t)
		local tK = lerp(0.66, (tB + 1) / 2, t)
		s.xB, s.yB = lerp(s.xX1, s.xM, tB), lerp(s.yX1, s.yM, tB)
		s.xK, s.yK = lerp(s.xX1, s.xM, tK), lerp(s.yX1, s.yM, tK)
		s.xF, s.yF = onLine(s.xX1, s.yX1, s.xB, s.yB, P.FRAME)
	end
	if z <= P.ZCOWL + 1e-6 then
		-- the hood: plane out to X1, then the fender's flat top down to M (F, B, K rows on it)
		s.region = "hood"
		s.yC = C.hoodY(z)
		s.xX1, s.yX1 = C.xHood(z), s.yC
		fenderRows()
	elseif z >= P.ZTIP - 1e-6 then
		-- the deck behind the glass: its plane from the centre line to B, then the buttress down to M
		s.region = "deck"
		s.yC = C.deckY(z)
		s.xB, s.yB = C.xBd(z), C.yBd(z)
		-- the flat deck as wide as the glass's end there, widening to meet the crests at the tail: each fin ends in one flat triangle (the glass's corner, the crest
		-- at the glass's end, the crest at the tail), the high rear view's bright and dark triangles (eleventh version; until then 1.02 wide all the way, a twisted strip)
		local tDeck = clamp((z - P.ZTIP) / (P.ZTAIL - P.ZTIP), 0, 1)
		s.xX1, s.yX1 = lerp(C.xX1(P.ZGE), C.xBd(P.ZTAIL) - 0.03, tDeck), s.yC
		s.xK, s.yK = lerp(s.xB, s.xM, 0.5), lerp(s.yB, s.yM, 0.5)
		s.xF, s.yF = lerp(s.xX1, s.xB, 0.5), lerp(s.yC, s.yB, 0.5)
	else
		s.region = "glass"
		s.yC = C.roofY(z)
		s.xX1 = C.xX1(z)
		s.yX1 = s.yC - C.crown(z)
		s.roofCtl = P.ROOFCTL
		if z <= P.ZAP + 1e-6 then
			-- the windshield's lower corners, out over the fender's flat top
			fenderRows()
		elseif z <= P.ZSW + 1e-6 then
			s.xF = s.xX1 + C.frame(z)
			s.yF = C.yF(z)
			s.xB, s.yB = C.xBelt(z), C.yBelt(z)
			-- K half way down the shoulder from the A-pillar back, where the fender's flat top leaves it (eighth version; the seventh's K started on B at ZAP, as K2 did then)
			s.xK, s.yK = lerp(s.xB, s.xM, 0.5), lerp(s.yB, s.yM, 0.5)
		else
			-- behind the side window: the crest, the haunch, and a row (F) between the glass and the crest, where the wing's lid is cut
			s.xB, s.yB = C.xBd(z), C.yBd(z)
			s.xK, s.yK = lerp(s.xB, s.xM, 0.5), lerp(s.yB, s.yM, 0.5)
			s.xF = s.xX1 + C.frameRear(min(z, P.ZGE))
			s.yF = lerp(s.yX1, s.yB, clamp((s.xF - s.xX1) / max(1e-6, s.xB - s.xX1), 0, 1))
		end
	end
	return s
end
Geometry.section = section

-- Side polyline B -> K -> M -> D -> L -> sill bottom, and the point on it at height y.
-- Eleventh version (user: "as for the sides of the car, make it so they are indented in its not a black decal in the 1:1 actual image of the car the car goes in like
-- its a hole"; the wing-side and front 3/4 photos: the white side ends in a sharp edge and the black band under it lies well in, in its shadow): from D the white
-- panel's underside runs SIDE_RECESS in and SIDE_LEDGE down to L, then the black face down to the sill. It was 0.1 in and 0.16 down, nearly flush: a black band
-- painted on. The band is the matte black now (Liner, the build's spans), not the shiny trim.
local SIDE_RECESS, SIDE_LEDGE = 0.28, 0.05
local function sidePolyline(s)
	local yD = max(s.yD, s.yE)
	local xL, yL = s.xD - SIDE_RECESS, s.yD - SIDE_LEDGE
	if s.z >= P.ZFEND then
		xL, yL = s.xD, yD - 0.001 -- no black here: every row below M ends on the fender's rear edge
	elseif s.z > P.ZR then
		xL = s.xD
	elseif s.z < P.ZF - P.RA - P.LEG then
		xL = s.xD + (s.xSill - s.xD) * 0.3 -- the nose: no step in under the silver corner
	end
	return { { s.xB, s.yB }, { s.xK, s.yK }, { s.xM, s.yM }, { s.xD, yD }, { xL, min(yL, yD - 0.001) }, { s.xSill, s.ySill } }
end
local function pointAtY(poly, y)
	for k = 1, #poly - 1 do
		local a, b = poly[k], poly[k + 1]
		if y <= a[2] + 1e-9 and y >= b[2] - 1e-9 then
			local t = (a[2] - y) / max(1e-9, a[2] - b[2])
			return { a[1] + (b[1] - a[1]) * t, y }
		end
	end
	if y > poly[1][2] then return { poly[1][1], poly[1][2] } end
	return { poly[#poly][1], y }
end

-- Nose: slight plan rounding of the edge plus the face under it leaning back. Tail: leaning forward toward the bottom. Both decay away from the ends.
local YTT = C.deckY(P.ZTAIL)
local XREFN = C.xHood(P.ZNOSE)
-- The tail's top edge is arched in plan, its middle 0.25 further back than its corners (the overhead frames; the raised wing's trailing edge the same: 8.57 in the middle, 8.27 at its ends). Only the deck's edge: from the light down everything is straight (the rear shot's rings sit in one level row; user: "keep red light in back of car straight"), and a black soffit closes under the overhang.
-- Eleventh version: 0.12 (0.25 until then). The high rear view looks down 28 degrees and still shows the red line right across; 0.25 of overhang hid its middle from there.
local ARCH_A, ARCH_R = 0.12, 1.5
local ARCH_Y = TAIL_Y - 0.04 -- under this height no arch
local ARCH_D = sqrt(3.2 * 3.2 + ARCH_R * ARCH_R) - ARCH_R
local function tailArch(x)
	return ARCH_A * max(0, 1 - (sqrt(x * x + ARCH_R * ARCH_R) - ARCH_R) / ARCH_D)
end
Geometry.tailArch = tailArch
local function endWarp(x, y, z)
	local dz = 0
	local tn = (z - P.ZNOSE) / P.WARPLN
	if tn < 1 then
		local w = (1 - max(0, tn)) ^ 2
		dz += (P.WARPN * min(1, abs(x) / XREFN) ^ P.WARPPOWN + P.LEANN * max(0, NOSE_Y - y)) * w
	end
	local tt = (P.ZTAIL - z) / P.WARPLT
	if tt < 1 then
		local w = (1 - max(0, tt)) ^ 2
		dz -= P.LEANT * max(0, YTT - y) * w
	end
	local ta = (P.ZTAIL - z) / 1.3
	if ta < 1 then
		local w = (1 - max(0, ta)) ^ 2
		dz += tailArch(x) * w * clamp((y - ARCH_Y) / 0.04, 0, 1)
	end
	return dz
end

-- Half-section points {x, y} from the centre line outward and down, plus band indices.
local function sectionPoints(s, res)
	local pts = {}
	local nA = res.nArc
	if s.region == "glass" then
		-- Gently arced roof glass from the centre line to its edge X1.
		local ctl = (s.roofCtl or P.ROOFCTL) * s.xX1
		for j = 0, nA do
			local t = j / nA
			local b, c = 2 * (1 - t) * t, t * t
			pts[#pts + 1] = { b * ctl + c * s.xX1, (1 - c) * s.yC + c * s.yX1 }
		end
	else
		-- hood / deck: points on the flat plane from the centre line to X1
		for j = 0, nA do
			pts[#pts + 1] = { s.xX1 * j / nA, s.yC }
		end
	end
	local iX1 = #pts
	pts[#pts + 1] = { s.xF, s.yF }
	local iF = #pts
	pts[#pts + 1] = { s.xB, s.yB }
	local iB = #pts
	pts[#pts + 1] = { s.xK, s.yK }
	local iK = #pts
	local poly = sidePolyline(s)
	local yE = s.yE
	pts[#pts + 1] = { s.xM, s.yM }
	-- W (fourteenth version): a row at the wing cut's height (P.YWING) between M and D from the cut back (P.ZWING), so the cut along the side runs on the mesh's own edges;
	-- ahead of the cut it sits on M (no width: those strips make no triangles)
	local yLow = max(poly[4][2], yE)
	if s.z >= P.ZWING - 1e-4 and s.yM > yLow + 1e-4 then
		pts[#pts + 1] = pointAtY(poly, clamp(P.YWING, yLow, s.yM))
	else
		pts[#pts + 1] = { s.xM, s.yM }
	end
	local iW = #pts
	-- D: the paint's lower edge and the door's bottom edge
	pts[#pts + 1] = pointAtY(poly, yLow)
	local iD = #pts
	pts[#pts + 1] = pointAtY(poly, max(poly[5][2], yE))
	local iL = #pts
	pts[#pts + 1] = pointAtY(poly, yE)
	return pts, { iX1 = iX1, iF = iF, iB = iB, iK = iK, iW = iW, iD = iD, iL = iL, iE = #pts }
end

local DECK_STEP = 3 -- hi's six plane points a side, taken in threes behind the glass
local RES = {
	-- hi: the EditableMesh body (nArc 6 since the smoothing pass: a rounder canopy cross-section)
	-- (archSteps 22, 15 until the fourteenth: the arches' rims turned 12 degrees at every step and read as polygons; "i still see edges that are not straight")
	hi = { nArc = 6, capCols = 6, archSteps = 22, ramps = true, tubSegs = 3 },
	lo = { nArc = 1, capCols = 2, archSteps = 0, ramps = false, tubSegs = 1 },
}

local function sectionList(res)
	local list = {}
	local function add(z, mode, breakAfter) list[#list + 1] = { z = z, mode = mode, breakAfter = breakAfter } end
	if res.ramps then
		for _, z in ipairs({ P.ZNOSE, -7.7, -7.3, -6.9, -6.4 }) do add(z) end -- (-6.2 until the fourteenth: 0.005 from an arch step, a sliver strip)
		for _, axle in ipairs({ P.ZF, P.ZR }) do
			local R = axle == P.ZF and P.RA or P.RAR
			add(axle - R - P.LEG)
			for k = 0, res.archSteps do
				local z = axle - R * math.cos(k / res.archSteps * math.pi)
				-- (fourteenth version: not the steps next to the arch's ends, 0.015 from them: the arch is upright there, and each made a sliver strip right across the car)
				if z < P.ZFEND - 0.02 and k ~= 1 and k ~= res.archSteps - 1 then add(z) end
			end
			if axle + R + P.LEG < P.ZFEND then add(axle + R + P.LEG) end
		end
		-- (thirteenth: -1.45, -1.35, -1.15, -1.05, -0.9, -0.25, 2.3 and 2.8 added: where the windshield rounds into the roof and the roof rounds down at the back the sections were
		-- 0.4 to 0.6 apart, and the rail turned 5 to 9 degrees at each, part of "the edges ... not straight". Between the arches only: the arches' own steps are 0.25 apart)
		-- (fourteenth: 3.65, 4.8 and 5.2 out, the rear arch's steps lie within 0.01 of them now; 6.3, 6.42, 6.65 and 6.82 in: behind the arch the haunch, the wing's lid and the tail's
		-- lean folded 10 to 12 degrees across sections 0.2 to 0.35 apart, and those folds read as lines across the panels)
		for _, z in ipairs({ P.ZCOWL, -4.37, P.ZAP, -2.75, -2.33, -1.96, -1.62, -1.45, -1.35, -1.25, -1.15, -1.05, -0.9, -0.77, -0.5, -0.25, 0.09, 0.85, P.ZBP0, P.ZBP1, 1.68, 2.04, 2.3, 2.6, 2.8, P.ZSW, 3.3, P.ZRG, 4.25,
			P.ZGE, P.ZTIP, P.ZWING, 5.85, P.ZFEND, 6.3, 6.42, 6.55, 6.65, 6.75, 6.82, P.ZTAIL, DOOR.FRONT, DOOR.REAR_BOTTOM, DOOR.REAR_TOP }) do add(z) end
	else
		for _, z in ipairs({ P.ZNOSE, -7.0, P.ZCOWL, P.ZAP, -2.3, -1.0, 1.0, P.ZSW, P.ZTIP, P.ZFEND, P.ZTAIL }) do add(z) end
		for _, axle in ipairs({ P.ZF, P.ZR }) do
			local R = axle == P.ZF and P.RA or P.RAR
			add(axle - R, "sill", true)
			add(axle - R, "arch")
			add(axle - 0.62 * R)
			add(axle)
			add(axle + 0.62 * R)
			if axle + R < P.ZFEND then
				add(axle + R, "arch", true)
				add(axle + R, "sill")
			end
		end
		add(P.ZRG)
	end
	-- Stable sort by z keeps each break pair in insertion order.
	for i = 2, #list do
		local item, j = list[i], i - 1
		while j >= 1 and list[j].z > item.z + 1e-9 do list[j + 1] = list[j]; j -= 1 end
		list[j + 1] = item
	end
	local out = {}
	for _, item in ipairs(list) do
		local last = out[#out]
		if last and abs(last.z - item.z) < 1e-4 and not last.breakAfter and item.mode == nil and last.mode == nil then
			-- duplicate z: keep one
		elseif res.ramps and ((abs(item.z - P.ZTIP) > 1e-4 and abs(item.z - P.ZTIP) < 0.02) or (abs(item.z - P.ZGE) > 1e-4 and abs(item.z - P.ZGE) < 0.02)) then
			-- a rear-arch step 3 mm ahead of the glass tip (6.297) made a sliver strip between the
			-- canopy's lip profile and the deck plane: the tip section samples the arch there instead
		else
			out[#out + 1] = item
		end
	end
	return out
end

-- Mesh group builder with keyed vertex sharing. Each triangle keeps the tag that was current when
-- it was made (curTag: side, panel, section span), so the door pass can lift the door panels out
-- of the finished shell, and its smoothing region (curRegion, see regionOf / smoothNormals).
local function newGroup() return { verts = {}, tris = {}, keys = {}, tags = {}, regions = {} } end
local curTag = nil
local curRegion = nil
local function vert(g, key, p)
	if key ~= nil then
		local id = g.keys[key]
		if id then return id end
	end
	local id = #g.verts + 1
	g.verts[id] = p
	if key ~= nil then g.keys[key] = id end
	return id
end
local function tri(g, a, b, c)
	local pa, pb, pc = g.verts[a], g.verts[b], g.verts[c]
	if (pb - pa):Cross(pc - pa).Magnitude < 1e-6 then return end
	g.tris[#g.tris + 1] = { a, b, c }
	g.tags[#g.tris] = curTag
	g.regions[#g.tris] = curRegion
end
local function triH(g, a, b, c, hint)
	local pa, pb, pc = g.verts[a], g.verts[b], g.verts[c]
	local n = (pb - pa):Cross(pc - pa)
	if n.Magnitude < 1e-6 then return end
	if n:Dot(hint) < 0 then b, c = c, b end
	g.tris[#g.tris + 1] = { a, b, c }
	g.tags[#g.tris] = curTag
	g.regions[#g.tris] = curRegion
end
local function quadH(g, a, b, c, d, hint)
	triH(g, a, b, c, hint)
	triH(g, a, c, d, hint)
end

-- Panel namespaces (vertex keys, door tags, smoothing regions).
local NS = {
	HOOD = 1, DECK = 2, ROOF = 3, FRAME = 4, WINDOW = 5, CPILLAR = 6,
	RIDGE_IN = 7, UPPER = 8, LOWER = 9, ROCKER = 10, BPILLAR = 11,
	FENDER_IN = 12, FENDER_TOP = 13, FENDER_OUT = 14,
}
local function vkey(ns, side, i, j) return ns * 10000000 + side * 1000000 + i * 1000 + j end

-- Smoothing regions of the lofted panels: normals only average between faces of one region, so region borders are the crisp feature lines.
-- Both halves of the hood, the deck and the roof glass share one (no crease down the centre line). What runs from the belt or the roof rail
-- down to M is one surface (a door's two top strips, the C-pillar, the buttress); M itself is the hard line.
local function regionOf(ns, side)
	if ns == NS.HOOD or ns == NS.DECK or ns == NS.ROOF then return ns * 10 end
	if ns == NS.CPILLAR or ns == NS.RIDGE_IN then return NS.UPPER * 10 + (side < 0 and 2 or 1) end
	return ns * 10 + (side < 0 and 2 or 1)
end

-- How a panel shades (2026-11-05, user: "car needs to look sharper and smoother with no clipping", "the back wing part it should be smooth the part of the car that turns into wing", "fix the gap in the windows too theres no gap"):
-- hard edges only on the car's real lines, M and the paint's lower edge above all; between them no steps. (One flat normal per panel, tried first for "more flat", put a step in the shade at every shut line and read as blocks.)
--   TOP_REGION   the deck, the buttresses, the door's shoulder, the C-pillar and the fender's top: one smooth surface, folding only where it really folds (CREASE_DEG). So the part of the deck that becomes the wing has no creases
--   BAND_REGION  the side under M behind the front axle: its normal goes by z alone. A long thin quad round an arch has triangles that fold more than any crease angle and drew fans of streaks; this can't
--   FACET_REGION one normal: the side window, door glass and rear glass alike, so the reflection across it is one calm tone with no seam and no hard horizon in it; the cheek ahead of the front arch
local TOP_REGION = 900
local FACET_REGION = 1000
local BAND_REGION = 1100
local BAND_BIN, BAND_SIGMA = 0.5, 0.9
local function isFacet(r) return r >= FACET_REGION and r < FACET_REGION + 100 end
local function isBand(r) return r >= BAND_REGION and r < BAND_REGION + 10 end
local function shadeRegion(ns, side, zm)
	local s = side < 0 and 2 or 1
	if ns == NS.WINDOW then return FACET_REGION + 80 + s end
	if ns == NS.LOWER then
		if zm < P.ZF then return FACET_REGION + 40 + s end
		return BAND_REGION + s
	end
	-- the deck behind the glass out to the crests: one flat plane, one normal, a clean edge where the haunch starts (seventh version, user: "make top surface of car flat")
	if ns == NS.DECK then return FACET_REGION + 60 end
	-- the hood and the fenders' tops one smooth surface: the hood's edge rounds into them instead of folding (seventh version, user: "improve front and back and make them more smooth"); its shut line still marks it
	if ns == NS.HOOD then return TOP_REGION end
	-- the fins' inner walls behind the side window (the glass's edge up to the crest, and behind the glass the deck's edge up to it): a smooth surface of their own, so the
	-- crest is a hard line against the haunch and the wall against the deck (tenth version, user: "1:1 with" the high rear view, where those walls read as dark bands)
	if ns == NS.CPILLAR or (ns == NS.FRAME and zm > P.ZSW) then return TOP_REGION + 10 + s end
	if ns == NS.UPPER or ns == NS.RIDGE_IN or ns == NS.FENDER_IN or ns == NS.FENDER_TOP or ns == NS.FENDER_OUT then return TOP_REGION end
	return nil
end

-- Faces of one region meeting at an edge that folds more than this stay crisp there.
local CREASE_DEG = 20 -- (40 until the photos: "make the car body sharper")
local CREASE_COS = math.cos(math.rad(CREASE_DEG))
local TOP_COS = math.cos(math.rad(32))

-- Position key (numeric, 0.001-stud grid; the car fits in +-32 studs): welds equal positions.
local floor = math.floor
local function posKeyOf(p)
	return ((floor(p.X * 1000 + 0.5) + 32768) * 65536 + (floor(p.Y * 1000 + 0.5) + 32768)) * 65536
		+ (floor(p.Z * 1000 + 0.5) + 32768)
end

-- Fourteenth version (user: "make back sides of car and in general car model not have line streaks on it"): the pieces built flat, one normal per triangle, where a
-- strip of quads curves along the car. A quad whose corners aren't in one plane folds along its diagonal, its two halves shade differently, and along the strip that's a
-- row of light and dark slants: the door's underside along the top of the black band, the lid's edges, the cavity's back wall. Here each corner of the triangles from
-- fromTri on gets the sum of the faces meeting at its position that turn less than creaseDeg from its own (area weighted), so a strip shades as one surface and its
-- real corners stay sharp. Only for groups whose triangles have corners of their own (flatTri, addTri): a shared vertex can't hold two normals.
local function autoSmooth(g, fromTri, creaseDeg)
	local cosC = math.cos(math.rad(creaseDeg or 30))
	local face, unit, byPos = {}, {}, {}
	for t = fromTri or 1, #g.tris do
		local tr = g.tris[t]
		local a, b, c = g.verts[tr[1]], g.verts[tr[2]], g.verts[tr[3]]
		local n = (b - a):Cross(c - a)
		if n.Magnitude > 1e-12 then
			if g.normals[tr[1]] and n:Dot(g.normals[tr[1]]) < 0 then n = -n end -- (the stored normal says which way it faces)
			face[t], unit[t] = n, n.Unit
			for k = 1, 3 do
				local key = posKeyOf(g.verts[tr[k]])
				local list = byPos[key]
				if not list then
					list = {}
					byPos[key] = list
				end
				list[#list + 1] = t
			end
		end
	end
	local out = {}
	for t, nu in pairs(unit) do
		local tr = g.tris[t]
		for k = 1, 3 do
			local sum = Vector3.zero
			for _, o in ipairs(byPos[posKeyOf(g.verts[tr[k]])]) do
				if unit[o]:Dot(nu) >= cosC then sum += face[o] end
			end
			out[#out + 1] = { tr[k], if sum.Magnitude > 1e-12 then sum.Unit else nu }
		end
	end
	for _, e in ipairs(out) do g.normals[e[1]] = e[2] end
end

-- T-junction repair: a vertex of any group lying inside another triangle's edge (where strips
-- with different sampling meet) leaves pixel cracks along the seam, so every such triangle is
-- split there and all surfaces meet vertex to vertex. withNormals (after the normal pass) gives
-- each new vertex the normal interpolated along its edge. Tags and regions follow the triangle.
local TJ_TOL = 1e-3
local TJ_CELL = 0.5
local function cellKeyOf(cx, cy, cz) return ((cx + 1024) * 2048 + (cy + 1024)) * 2048 + (cz + 1024) end
local function repairTJunctions(groups, withNormals, zMin, zMax)
	-- optional z band: only triangles reaching into it are checked (the door cut)
	zMin, zMax = zMin or -math.huge, zMax or math.huge
	local function outside(p1, p2, p3)
		return (p1.Z < zMin and p2.Z < zMin and p3.Z < zMin) or (p1.Z > zMax and p2.Z > zMax and p3.Z > zMax)
	end
	local cells, seen = {}, {}
	for _, g in pairs(groups) do
		local verts = g.verts
		for _, tr in ipairs(g.tris) do
			for k = 1, 3 do
				local p = verts[tr[k]]
				local key = posKeyOf(p)
				if p.Z >= zMin - 1 and p.Z <= zMax + 1 and not seen[key] then
					seen[key] = true
					local ck = cellKeyOf(floor(p.X / TJ_CELL), floor(p.Y / TJ_CELL), floor(p.Z / TJ_CELL))
					local list = cells[ck]
					if not list then
						list = {}
						cells[ck] = list
					end
					list[#list + 1] = p
				end
			end
		end
	end
	local tol2 = TJ_TOL * TJ_TOL
	-- positions strictly inside segment a..b, sorted from a
	local function inside(a, b)
		local ax, ay, az, bx, by, bz = a.X, a.Y, a.Z, b.X, b.Y, b.Z
		local dx, dy, dz = bx - ax, by - ay, bz - az
		local len = sqrt(dx * dx + dy * dy + dz * dz)
		if len < 4 * TJ_TOL then return nil, len end
		local ux, uy, uz = dx / len, dy / len, dz / len
		local tMax = len - TJ_TOL
		local found = nil
		for cx = floor((min(ax, bx) - TJ_TOL) / TJ_CELL), floor((max(ax, bx) + TJ_TOL) / TJ_CELL) do
			for cy = floor((min(ay, by) - TJ_TOL) / TJ_CELL), floor((max(ay, by) + TJ_TOL) / TJ_CELL) do
				for cz = floor((min(az, bz) - TJ_TOL) / TJ_CELL), floor((max(az, bz) + TJ_TOL) / TJ_CELL) do
					local list = cells[cellKeyOf(cx, cy, cz)]
					if list then
						for _, p in ipairs(list) do
							local rx, ry, rz = p.X - ax, p.Y - ay, p.Z - az
							local t = rx * ux + ry * uy + rz * uz
							if t > TJ_TOL and t < tMax then
								local ox, oy, oz = rx - ux * t, ry - uy * t, rz - uz * t
								if ox * ox + oy * oy + oz * oz < tol2 then
									found = found or {}
									found[#found + 1] = { t = t, p = p }
								end
							end
						end
					end
				end
			end
		end
		if found and #found > 1 then table.sort(found, function(m, n) return m.t < n.t end) end
		return found, len
	end
	local splits = 0
	for _, g in pairs(groups) do
		local tags, regions = g.tags, g.regions
		local outT, outTags, outRegions = {}, tags and {} or nil, regions and {} or nil
		local made = {}
		local function vidAt(p, ia, ib, t)
			if withNormals then
				local id = #g.verts + 1
				g.verts[id] = p
				local n = g.normals[ia]:Lerp(g.normals[ib], t)
				g.normals[id] = n.Magnitude > 1e-9 and n.Unit or g.normals[ia]
				if g.colors then g.colors[id] = g.colors[ia]:Lerp(g.colors[ib], t) end
				return id
			end
			local key = posKeyOf(p)
			local id = made[key]
			if not id then
				id = #g.verts + 1
				g.verts[id] = p
				made[key] = id
			end
			return id
		end
		for t, tr in ipairs(g.tris) do
			local stack = { { tr[1], tr[2], tr[3] } }
			local budget = outside(g.verts[tr[1]], g.verts[tr[2]], g.verts[tr[3]]) and 0 or 64
			while #stack > 0 do
				local f = table.remove(stack)
				local split = false
				if budget > 0 then
					for e = 1, 3 do
						local ia, ib, ic = f[e], f[e % 3 + 1], f[(e + 1) % 3 + 1]
						local found, len = inside(g.verts[ia], g.verts[ib])
						if found then
							budget -= 1
							splits += 1
							local prev = ia
							for _, h in ipairs(found) do
								local id = vidAt(h.p, ia, ib, h.t / len)
								stack[#stack + 1] = { prev, id, ic }
								prev = id
							end
							stack[#stack + 1] = { prev, ib, ic }
							split = true
							break
						end
					end
				end
				if not split then
					outT[#outT + 1] = f
					if outTags then outTags[#outT] = tags[t] end
					if outRegions then outRegions[#outT] = regions[t] end
				end
			end
		end
		g.tris, g.tags, g.regions = outT, outTags, outRegions
	end
	return splits
end

-- Vertex normals: at every position, the faces of one region joined through edges folding less
-- than CREASE_DEG share one angle-weighted normal; the rest keep their own, so the feature lines
-- stay crisp and everything between them shades smoothly. Vertices are re-made per (position,
-- normal) in every group (a region can span groups: the hood's paint and its dark vent shade as
-- one surface); triangle order (and so tags / regions) is kept.
local exp = math.exp
local function smoothNormals(groups)
	-- flat arrays; corner c = 3 * (face - 1) + k
	local fN, fA, fRegion, fGroup, fT = {}, {}, {}, {}, {}
	local cKey, cNormal, cComp = {}, {}, {}
	local byPos = {}
	local facetSum, bandBins = {}, {}
	local nf = 0
	for _, g in pairs(groups) do
		local verts, regions = g.verts, g.regions
		for t, tr in ipairs(g.tris) do
			nf += 1
			local p1, p2, p3 = verts[tr[1]], verts[tr[2]], verts[tr[3]]
			local n = (p2 - p1):Cross(p3 - p1)
			fN[nf] = n.Magnitude > 1e-12 and n.Unit or Vector3.yAxis
			fA[nf] = n
			local region = regions and regions[t] or 0
			fRegion[nf] = region
			if isFacet(region) then
				facetSum[region] = (facetSum[region] or Vector3.zero) + n
			elseif isBand(region) then
				local bins = bandBins[region]
				if not bins then
					bins = {}
					bandBins[region] = bins
				end
				local b = floor(((p1.Z + p2.Z + p3.Z) / 3 + 10) / BAND_BIN)
				bins[b] = (bins[b] or Vector3.zero) + n
			end
			fGroup[nf], fT[nf] = g, t
			local base = 3 * (nf - 1)
			cKey[base + 1], cKey[base + 2], cKey[base + 3] = posKeyOf(p1), posKeyOf(p2), posKeyOf(p3)
			for k = 1, 3 do
				local key = cKey[base + k]
				local at = byPos[key]
				if not at then
					at = {}
					byPos[key] = at
				end
				at[#at + 1] = base + k
			end
		end
	end
	local function bandNormal(region, z)
		local sum = Vector3.zero
		for b, v in pairs(bandBins[region]) do
			local d = ((b + 0.5) * BAND_BIN - 10 - z) / BAND_SIGMA
			sum += v * exp(-d * d)
		end
		return sum
	end
	local nextComp = 0
	local parent = {}
	for _, at in pairs(byPos) do
		local m = #at
		for i = 1, m do parent[i] = i end
		for i = 1, m - 1 do
			local ci = at[i]
			local fi = (ci - 1) // 3 + 1
			local bi, ki = 3 * (fi - 1), (ci - 1) % 3 + 1
			local ri, ni = fRegion[fi], fN[fi]
			local whole = isFacet(ri) or isBand(ri)
			local foldCos = ri == TOP_REGION and TOP_COS or CREASE_COS
			-- the face's other two corners: joined only across a shared edge (a second common position)
			local o1, o2 = cKey[bi + ki % 3 + 1], cKey[bi + (ki + 1) % 3 + 1]
			for j = i + 1, m do
				local cj = at[j]
				local fj = (cj - 1) // 3 + 1
				if fRegion[fj] == ri and (whole or ni:Dot(fN[fj]) >= foldCos) then
					local bj, kj = 3 * (fj - 1), (cj - 1) % 3 + 1
					local q1, q2 = cKey[bj + kj % 3 + 1], cKey[bj + (kj + 1) % 3 + 1]
					if o1 == q1 or o1 == q2 or o2 == q1 or o2 == q2 then
						local ra = i
						while parent[ra] ~= ra do ra = parent[ra] end
						local rb = j
						while parent[rb] ~= rb do rb = parent[rb] end
						if ra ~= rb then parent[ra] = rb end
					end
				end
			end
		end
		-- by area: a big flat panel keeps its shade right up to its edge, a sliver can't swing a corner's normal (by angle one did: blotches)
		local sums, ids = {}, {}
		for i = 1, m do
			local r = i
			while parent[r] ~= r do r = parent[r] end
			parent[i] = r
			local ci = at[i]
			sums[r] = (sums[r] or Vector3.zero) + fA[(ci - 1) // 3 + 1]
			if not ids[r] then
				nextComp += 1
				ids[r] = nextComp
			end
		end
		for i = 1, m do
			local ci, r = at[i], parent[i]
			local s = sums[r]
			local fi = (ci - 1) // 3 + 1
			local fr = fRegion[fi]
			if isFacet(fr) then
				s = facetSum[fr]
			elseif isBand(fr) then
				local g = fGroup[fi]
				s = bandNormal(fr, g.verts[g.tris[fT[fi]][(ci - 1) % 3 + 1]].Z)
			end
			cNormal[ci] = s.Magnitude > 1e-9 and s.Unit or fN[fi]
			cComp[ci] = ids[r]
		end
	end
	-- one vertex per (position, normal) in every group, triangle order kept
	local state = {}
	for fi = 1, nf do
		local g = fGroup[fi]
		local s = state[g]
		if not s then
			s = { verts = {}, normals = {}, ids = {} }
			state[g] = s
		end
		local t = fT[fi]
		local old = g.tris[t]
		local tr = {}
		for k = 1, 3 do
			local ci = 3 * (fi - 1) + k
			local comp = cComp[ci]
			local id = s.ids[comp]
			if not id then
				id = #s.verts + 1
				s.verts[id] = g.verts[old[k]]
				s.normals[id] = cNormal[ci]
				s.ids[comp] = id
			end
			tr[k] = id
		end
		g.tris[t] = tr
	end
	for _, g in pairs(groups) do
		local s = state[g]
		if s then
			g.verts, g.normals = s.verts, s.normals
		else
			g.normals = {}
		end
		g.keys = {}
	end
end

function Geometry.build(resName)
	local res = RES[resName] or RES.hi
	__mark("start")
	local groups = {
		Paint = newGroup(), Trim = newGroup(), Glass = newGroup(), Liner = newGroup(), Cabin = newGroup(),
		-- the canopy's part over the rear deck (behind the cabin's rear wall): the same dark glass,
		-- opaque, since there is no cabin under it to see into
		GlassDeck = newGroup(),
	}
	local boxes = {}
	local secs = sectionList(res)
	__mark("sectionList")
	local data = {}
	for i, item in ipairs(secs) do
		local s = section(item.z, item.mode)
		local pts, ix = sectionPoints(s, res)
		local w = {}
		for j, p in ipairs(pts) do
			w[j] = V3(p[1], p[2], s.z + endWarp(p[1], p[2], s.z))
		end
		data[i] = { s = s, pts = pts, w = w, ix = ix, breakAfter = item.breakAfter }
	end

	__mark("section data")
	-- 1. Lofted outer shell, one panel (namespace + smoothing region) per strip.
	local function shellVert(g, ns, side, i, j, shareCentre)
		local p = data[i].w[j]
		if j == 1 and shareCentre then return vert(g, vkey(ns, 0, i, j), p) end
		if side < 0 then p = V3(-p.X, p.Y, p.Z) end
		return vert(g, vkey(ns, side < 0 and 2 or 1, i, j), p)
	end
	-- inner: also the quad seen from the cabin (reversed winding, at the same place) in that group,
	-- for panels the first-person eye sees from behind: from inside only the copy renders, from
	-- outside only the panel (single-sided faces, so no z-fighting)
	local function emitQuadStrip(g, ns, share, i, ja, jb, inner)
		for _, side in ipairs({ 1, -1 }) do
			curTag = { side = side, ns = ns, ja = ja, za = data[i].s.z, zb = data[i + 1].s.z }
			curRegion = shadeRegion(ns, side, (data[i].s.z + data[i + 1].s.z) / 2) or regionOf(ns, side)
			local a = shellVert(g, ns, side, i, ja, share)
			local b = shellVert(g, ns, side, i + 1, ja, share)
			local c = shellVert(g, ns, side, i + 1, jb, share)
			local d = shellVert(g, ns, side, i, jb, share)
			local acShorter = (g.verts[a] - g.verts[c]).Magnitude <= (g.verts[b] - g.verts[d]).Magnitude
			if side > 0 then
				if acShorter then tri(g, a, b, c); tri(g, a, c, d) else tri(g, a, b, d); tri(g, b, c, d) end
			else
				if acShorter then tri(g, a, c, b); tri(g, a, d, c) else tri(g, a, d, b); tri(g, b, d, c) end
			end
			if inner then
				curTag = { side = side, ns = ns, ja = ja, za = data[i].s.z, zb = data[i + 1].s.z, inner = true }
				curRegion = 600 + ns * 10 + (side < 0 and 2 or 1)
				local ia = shellVert(inner, 60 + ns, side, i, ja, false)
				local ib = shellVert(inner, 60 + ns, side, i + 1, ja, false)
				local ic = shellVert(inner, 60 + ns, side, i + 1, jb, false)
				local id = shellVert(inner, 60 + ns, side, i, jb, false)
				if side > 0 then
					if acShorter then tri(inner, ia, ic, ib); tri(inner, ia, id, ic) else tri(inner, ia, id, ib); tri(inner, ib, id, ic) end
				else
					if acShorter then tri(inner, ia, ib, ic); tri(inner, ia, ic, id) else tri(inner, ia, ib, id); tri(inner, ib, ic, id) end
				end
			end
		end
		curTag, curRegion = nil, nil
	end
	for i = 1, #data - 1 do
		local A, Bd = data[i], data[i + 1]
		if not A.breakAfter and Bd.s.z - A.s.z > 1e-5 then
			local zm = (A.s.z + Bd.s.z) / 2
			local ix = A.ix
			local spans = {}
			local paint, trim = groups.Paint, groups.Trim
			local function fender()
				spans[#spans + 1] = { ix.iF, ix.iB, paint, NS.FENDER_IN, false }
				spans[#spans + 1] = { ix.iB, ix.iK, paint, NS.FENDER_TOP, false }
				spans[#spans + 1] = { ix.iK, ix.iK + 1, paint, NS.FENDER_OUT, false }
			end
			if zm < P.ZCOWL then
				-- the hood's flat plane: a strip between every pair of plane points in hi, the same edge points the canopy and the end caps have
				if res.ramps then
					for j = 1, ix.iX1 - 1 do spans[#spans + 1] = { j, j + 1, paint, NS.HOOD, true } end
				else
					spans[#spans + 1] = { 1, ix.iX1, paint, NS.HOOD, false }
				end
				spans[#spans + 1] = { ix.iX1, ix.iF, paint, NS.FENDER_IN, false }
				fender()
			elseif zm > P.ZTIP then
				if res.ramps then
					-- the flat middle in two strips a side (a third of the plane's points: DECK_STEP), then up to the crest
					for j = 1, ix.iX1 - 1, DECK_STEP do spans[#spans + 1] = { j, j + DECK_STEP, paint, NS.DECK, true } end
					-- from the deck's edge up to the crest: the fin's inner wall (tenth version: its own shading, NS.CPILLAR's region; the deck stays one flat plane)
					for j = ix.iX1, ix.iB - 1 do spans[#spans + 1] = { j, j + 1, paint, NS.CPILLAR, false } end
				else
					spans[#spans + 1] = { 1, ix.iX1, paint, NS.DECK, false }
					spans[#spans + 1] = { ix.iX1, ix.iB, paint, NS.CPILLAR, false }
				end
				spans[#spans + 1] = { ix.iB, ix.iK, paint, NS.RIDGE_IN, false }
				spans[#spans + 1] = { ix.iK, ix.iK + 1, paint, NS.UPPER, false }
			else
				local roof = zm > P.ZRG and groups.GlassDeck or groups.Glass
				-- the cabin side of the frame and pillars (hi; up to the cabin's rear wall)
				local inner = res.ramps and zm < P.ZRG and groups.Cabin or nil
				for j = 1, ix.iX1 - 1 do spans[#spans + 1] = { j, j + 1, roof, NS.ROOF, true } end
				-- body-colour frame strip (A-pillar and roof rail) between the roof sheet and the side windows
				spans[#spans + 1] = { ix.iX1, ix.iF, paint, NS.FRAME, false, inner }
				if zm < P.ZAP then
					fender()
				else
					if zm < P.ZSW then -- one sheet of glass, no pillar in it (user: "dont add a gap in the window")
						spans[#spans + 1] = { ix.iF, ix.iB, groups.Glass, NS.WINDOW, false }
					else
						spans[#spans + 1] = { ix.iF, ix.iB, paint, NS.CPILLAR, false, inner }
					end
					spans[#spans + 1] = { ix.iB, ix.iK, paint, NS.RIDGE_IN, false }
					spans[#spans + 1] = { ix.iK, ix.iK + 1, paint, NS.UPPER, false }
				end
			end
			-- from M to D paint; below D the black lower body, all along the car (the sheet's rising black band and rear cheek). M -> W -> D: W is the wing cut's row (behind
			-- P.ZWING; ahead of it W sits on M and the first strip makes no triangles), one smoothing region, so the side shades as one surface
			spans[#spans + 1] = { ix.iK + 1, ix.iW, paint, NS.LOWER, false }
			spans[#spans + 1] = { ix.iW, ix.iD, paint, NS.LOWER, false }
			-- (eleventh version: the band set in under the white edge, in the matte black "Liner": the shiny trim mirrored the sky and read as a surface)
			spans[#spans + 1] = { ix.iD, ix.iL, groups.Liner, NS.ROCKER, false }
			spans[#spans + 1] = { ix.iL, ix.iE, groups.Liner, NS.ROCKER, false }
			for _, sp in ipairs(spans) do
				emitQuadStrip(sp[3], sp[4], sp[5], i, sp[1], sp[2], sp[6])
			end
		end
	end

	__mark("1 shell")
	-- 2. End caps: zipper from the top chain to a grid that spans the face row by row.
	-- Separate smoothing groups, so the nose and the Kamm tail edges stay crisp.
	local function cap(idx, front, nsBase)
		local D = data[idx]
		local s = D.s
		local ix = D.ix
		local hint = front and V3(0, 0, -1) or V3(0, 0, 1)
		local blackBelow = NOSE_Y - 0.03 -- nose: black from just under the silver edge: the light bar sits on it
		-- the mouth lies back behind the sharp silver corners (the sheet's front detail): 0 under the light bar, MOUTH at its foot
		local MOUTH = 0.32
		local function at(x, y, back) return V3(x, y, s.z + endWarp(x, y, s.z) + (back or 0)) end
		local paint, trim = groups.Paint, groups.Trim
		curRegion = 100 + nsBase
		-- top chain = the loft's top edge; hi: every plane point, lo: centre -> B -> K
		local chain = {}
		local onPlane = s.region ~= "glass"
		local function use(j)
			if res.ramps and not front then return j >= ix.iX1 or (j - 1) % DECK_STEP == 0 end
			return res.ramps or not onPlane or j == 1 or j >= ix.iB
		end
		for j = ix.iK, 2, -1 do if use(j) then chain[#chain + 1] = { -D.pts[j][1], D.pts[j][2] } end end
		for j = 1, ix.iK do if use(j) then chain[#chain + 1] = { D.pts[j][1], D.pts[j][2] } end end
		-- both ends of this car have a straight flat top edge: the first row IS the loft's edge
		local yTop, xTop = D.pts[ix.iK][2], D.pts[ix.iK][1]
		local us = {}
		for _, c in ipairs(chain) do
			local u = c[1] / xTop
			if #us == 0 or abs(us[#us] - u) > 1e-3 then us[#us + 1] = u end
		end
		-- columns: the outer edge, then just inside it the mouth's wall (front), the rest across
		local fr = {}
		for i, u in ipairs(us) do
			fr[#fr + 1] = u
			if front and i == 1 then fr[#fr + 1] = -0.97 end
			if front and i == #us - 1 then fr[#fr + 1] = 0.97 end
		end
		local rowAt = {} -- {xr, yr} per row
		for k = ix.iK, ix.iE do
			rowAt[#rowAt + 1] = { D.pts[k][1], D.pts[k][2] }
		end
		-- an extra row where the black begins (nose) or where the tail's face stops: just under its top edge, the lamp's black band (Visuals) and rear_model.py's panel are what's below
		local splitY = front and blackBelow or (TAIL_Y - 0.02)
		for r = 1, #rowAt - 1 do
			local a, b = rowAt[r], rowAt[r + 1]
			if a[2] > splitY + 0.02 and b[2] < splitY - 0.02 then
				local t = (a[2] - splitY) / (a[2] - b[2])
				table.insert(rowAt, r + 1, { a[1] + (b[1] - a[1]) * t, splitY })
				break
			end
		end
		local rows = {}
		for _, rr in ipairs(rowAt) do
			local xr, yr = rr[1], rr[2]
			local row = {}
			local back = front and MOUTH * clamp((NOSE_Y - 0.12 - yr) / 0.6, 0, 1) or 0
			for c, u in ipairs(fr) do row[c] = { u * xr, yr, abs(u) < 0.999 and back or 0 } end
			rows[#rows + 1] = row
		end
		local function cv(g, key, xy) return vert(g, key, at(xy[1], xy[2], xy[3])) end
		local cols = #fr - 1
		for r = 1, #rows - 1 do
			local yNext = rows[r + 1][1][2]
			-- the tail is open below REAR_OPEN_Y (no flat black panel: you look in at the tyres); rear_model.py is what hangs in that cavity
			if front or yNext >= splitY - 1e-4 then
				local isTrim = not front or yNext < blackBelow - 1e-4
				local g = isTrim and trim or paint
				for c = 1, cols do
					local k1 = nsBase * 10000000 + (isTrim and 500000 or 0) + r * 100 + c
					local k2 = nsBase * 10000000 + (isTrim and 500000 or 0) + (r + 1) * 100 + c
					local a = cv(g, k1, rows[r][c])
					local b = cv(g, k1 + 1, rows[r][c + 1])
					local cc = cv(g, k2 + 1, rows[r + 1][c + 1])
					local d = cv(g, k2, rows[r + 1][c])
					quadH(g, a, b, cc, d, hint)
				end
			end
		end
		curRegion = nil
	end
	cap(1, true, 11)
	if not res.ramps then cap(#data, false, 12) end -- (hi: the soffit below closes it)
	-- the soffit under the arched edge, from the edge in to the top of the light's black band (Visuals' RearLightBand)
	do
		local D = data[#data]
		local ix = D.ix
		local g = groups.Trim
		curRegion = 112
		local zWall = P.ZTAIL - P.LEANT * (TAIL_Y - ARCH_Y) - 0.04
		local line = {}
		for j = ix.iK + 1, 1, -1 do
			if j >= ix.iX1 or (res.ramps and (j - 1) % DECK_STEP == 0) or j == 1 then
				line[#line + 1] = D.w[j]
			end
		end
		local hint = V3(0, -1, 0.1)
		for k = 1, #line - 1 do
			for _, side in ipairs({ 1, -1 }) do
				local function M(q) return V3(side * q.X, q.Y, q.Z) end
				local a, b = M(line[k]), M(line[k + 1])
				local c, d = V3(b.X, ARCH_Y, zWall), V3(a.X, ARCH_Y, zWall)
				local key = 112 * 10000000 + (side > 0 and 0 or 500000) + k * 10
				quadH(g, vert(g, key + 1, a), vert(g, key + 2, b), vert(g, key + 3, c), vert(g, key + 4, d), hint)
			end
		end
		curRegion = nil
	end

	__mark("2 caps")
	-- 3. Wheel-arch liner tunnels (lip -> inner wall); the lip stays a crisp edge. Where the
	-- hood sits low over the front arch, the inner end ducks under the hood surface.
	local function innerY(D)
		local y = D.w[D.ix.iE].Y
		if D.s.z < P.ZAP then
			for j = 1, D.ix.iK - 1 do
				local a, b = D.pts[j], D.pts[j + 1]
				if P.XIN >= a[1] and P.XIN <= b[1] and b[1] > a[1] then
					y = min(y, a[2] + (b[2] - a[2]) * (P.XIN - a[1]) / (b[1] - a[1]) - 0.06)
					break
				end
			end
		end
		return y
	end
	for ai, axle in ipairs({ P.ZF, P.ZR }) do
		local idx = {}
		for i, D in ipairs(data) do
			local a = abs(D.s.z - axle)
			if a <= (axle == P.ZF and P.RA or P.RAR) + P.LEG + 1e-4 and D.s.mode ~= "sill" then idx[#idx + 1] = i end
		end
		for _, side in ipairs({ 1, -1 }) do
			local g = groups.Liner
			for n = 1, #idx - 1 do
				local i0, i1 = idx[n], idx[n + 1]
				local D0, D1 = data[i0], data[i1]
				if D1.s.z - D0.s.z > 1e-5 then
					local function lip(D) local p = D.w[D.ix.iE]; return V3(p.X * side, p.Y, p.Z) end
					local function inner(D) local p = D.w[D.ix.iE]; return V3(P.XIN * side, innerY(D), p.Z) end
					local ns = 20 + ai * 2 + (side > 0 and 0 or 1)
					curRegion = 200 + ns
					local a = vert(g, ns * 10000000 + i0 * 10 + 1, lip(D0))
					local b = vert(g, ns * 10000000 + i1 * 10 + 1, lip(D1))
					local c = vert(g, ns * 10000000 + i1 * 10 + 2, inner(D1))
					local d = vert(g, ns * 10000000 + i0 * 10 + 2, inner(D0))
					local mid = (lip(D0) + inner(D1)) / 2
					local hint = V3(0, P.YA, axle) - V3(0, mid.Y, mid.Z)
					quadH(g, a, b, c, d, hint)
				end
			end
		end
		-- Inner wall of the wheel well: a fan following the arch curve. In the low-res build
		-- the vertical legs are thin boxes.
		for _, side in ipairs({ 1, -1 }) do
			local g = groups.Liner
			local x = P.XIN * side
			local first, last = data[idx[1]], data[idx[#idx]]
			local poly = { V3(x, C.ySill(first.s.z), first.w[first.ix.iE].Z) }
			for _, i in ipairs(idx) do
				local p = data[i].w[data[i].ix.iE]
				poly[#poly + 1] = V3(x, innerY(data[i]), p.Z)
			end
			poly[#poly + 1] = V3(x, C.ySill(last.s.z), last.w[last.ix.iE].Z)
			local ns = 30 + ai * 2 + (side > 0 and 0 or 1)
			curRegion = 300 + ns
			local c = vert(g, ns * 10000000, V3(x, C.ySill(axle), axle))
			for k = 1, #poly - 1 do
				local a = vert(g, ns * 10000000 + k, poly[k])
				local b = vert(g, ns * 10000000 + k + 1, poly[k + 1])
				triH(g, c, a, b, V3(side, 0, 0))
			end
			if not res.ramps then
				for _, zl in ipairs({ axle - (axle == P.ZF and P.RA or P.RAR), axle + (axle == P.ZF and P.RA or P.RAR) }) do
					local s0 = section(zl, "sill")
					local xo = pointAtY(sidePolyline(s0), (P.YA + s0.ySill) / 2)[1] - 0.03
					boxes[#boxes + 1] = { name = "WheelWellLeg", group = "Liner",
						cf = CFrame.new(side * (P.XIN + xo) / 2, (P.YA + s0.ySill) / 2, zl),
						size = V3(xo - P.XIN, P.YA - s0.ySill, 0.06) }
				end
			end
		end
	end

	__mark("3 arches")
	-- 4. Cabin tub walls under the side-window bottom edge, facing into the cabin.
	-- The wall's half-section {x, y} from the window bottom B down to the cabin floor.
	local function tubProfile(D)
		local xB, yB = D.pts[D.ix.iB][1], D.pts[D.ix.iB][2]
		-- over the wheel arches the wall stays inside the wheel wells
		local dz, _, R = nearestAxle(D.s.z)
		local cap = abs(dz) < R + P.LEG + 0.05 and P.XIN - 0.02 or math.huge
		if res.tubSegs >= 3 then
			return {
				{ xB, yB }, { xB - 0.02, yB - 0.03 }, { min(2.9, cap), min(yB - 0.2, 2.72) }, { min(2.84, cap), P.FLOOR_IN },
			}
		end
		return { { xB, yB }, { min(2.84, cap), P.FLOOR_IN } }
	end
	do
		local cab = {}
		for i, D in ipairs(data) do
			if D.s.z >= P.ZCOWL - 1e-4 and D.s.z <= P.ZRG + 1e-4 then
				local last = cab[#cab]
				if not last or D.s.z - data[last].s.z > 1e-4 then cab[#cab + 1] = i end
			end
		end
		local g = groups.Cabin
		local profile = tubProfile
		for n = 1, #cab - 1 do
			local D0, D1 = data[cab[n]], data[cab[n + 1]]
			local p0, p1 = profile(D0), profile(D1)
			for _, side in ipairs({ 1, -1 }) do
				curTag = { side = side, cabin = true, za = D0.s.z, zb = D1.s.z }
				curRegion = 400 + (side > 0 and 1 or 2)
				for k = 1, #p0 - 1 do
					local function wp(D, p) return V3(p[1] * side, p[2], D.w[D.ix.iB].Z) end
					local key = 40 * 10000000 + (side > 0 and 0 or 500000)
					local a = vert(g, key + n * 100 + k, wp(D0, p0[k]))
					local b = vert(g, key + (n + 1) * 100 + k, wp(D1, p1[k]))
					local c = vert(g, key + (n + 1) * 100 + k + 1, wp(D1, p1[k + 1]))
					local d = vert(g, key + n * 100 + k + 1, wp(D0, p0[k + 1]))
					local hint = (k == 1 and #p0 > 2) and V3(0, 1, 0) or V3(-side, 0, 0)
					quadH(g, a, b, c, d, hint)
				end
			end
		end
		curTag, curRegion = nil, nil
	end

	__mark("4 tubs")
	-- 5. Flat underbody plates and cabin boxes (Parts in both build paths).
	do
		local zA, zB = P.ZF + P.RA + P.LEG, P.ZR - P.RAR - P.LEG
		local function plate(name, x0, x1, z0, z1, y)
			boxes[#boxes + 1] = { name = name, group = "Trim",
				cf = CFrame.new((x0 + x1) / 2, y - 0.03, (z0 + z1) / 2), size = V3(x1 - x0, 0.06, z1 - z0) }
		end
		-- stops short of the tail (2026-11-04, user: "the bottom of the grill shouldnt be there"): its shiny top showed under the grill's lip
		-- like a tray. rear_model.py's ramp rises from here to the lip; no mesh: Visuals' DiffuserPlate
		plate("Underbody", -P.XIN - 0.04, P.XIN + 0.04, -7.45, 5.62, 0.46)
		for _, side in ipairs({ 1, -1 }) do
			local xo = 3.1
			local x0, x1 = side > 0 and P.XIN or -xo, side > 0 and xo or -P.XIN
			plate("SillFloor", x0, x1, zA, zB, 0.44)
			plate("NoseFloor", side > 0 and P.XIN or -2.7, side > 0 and 2.7 or -P.XIN, -7.35, P.ZF - P.RA - P.LEG, 0.5)
		end
		local cowlTop = COWL_Y
		local halfIn = 2.3
		boxes[#boxes + 1] = { name = "CabinFloor", group = "Cabin",
			cf = CFrame.new(0, P.FLOOR_IN - 0.05, (P.ZCOWL + P.ZRG) / 2), size = V3(2 * halfIn, 0.1, P.ZRG - P.ZCOWL) }
		boxes[#boxes + 1] = { name = "Firewall", group = "Cabin",
			cf = CFrame.new(0, (P.FLOOR_IN + cowlTop - 0.04) / 2, P.ZCOWL + 0.05),
			size = V3(2 * (P.XIN - 0.02), cowlTop - 0.04 - P.FLOOR_IN, 0.1) }
		-- the cabin's rear wall: full width up to just under the scoop's valley, narrower above it
		-- up to just under the glass, so nothing pokes through the scooped panels outside
		local sR = section(P.ZRG)
		local lowTop, upTop = min(sR.yB - 0.05, 2.6), sR.yX1 - 0.05 -- (the wide part stays under the wing's opening)
		boxes[#boxes + 1] = { name = "RearBulkhead", group = "Cabin",
			cf = CFrame.new(0, (P.FLOOR_IN + lowTop) / 2, P.ZRG - 0.06), size = V3(2 * halfIn, lowTop - P.FLOOR_IN, 0.1) }
		boxes[#boxes + 1] = { name = "RearBulkhead", group = "Cabin",
			cf = CFrame.new(0, (lowTop + upTop) / 2, P.ZRG - 0.06), size = V3(2 * (sR.xX1 - 0.08), upTop - lowTop, 0.1) }
		-- (no parcel shelf since the 2026-10-21 interior sheet: two small rear seats sit there, 2+2)
	end

	__mark("5 plates")
	curRegion = nil
	-- Seams vertex to vertex (hi), then the vertex normals of the whole shell (smoothNormals),
	-- carried into any group a vertex moves to, so the doors cut out below shade exactly like the
	-- closed shell did.
	local tjSplits = res.ramps and repairTJunctions(groups, false) or 0
	__mark("repairTJ")
	__mark("smoothNormals")
	smoothNormals(groups)

	-- 6. Doors (hi-res build): each side's door is lifted out of the finished shell into its own
	-- groups, which Visuals hinges (butterfly or gull-wing). Triangles go by their tags; those
	-- that straddle the leaning rear edge are clipped against it. Painted jambs close the
	-- aperture in the body and the door's own edges, so neither is hollow when the door is open.
	local doors = nil
	if res.ramps then
		doors = {}
		local EPS = 1e-4
		local ix0 = data[1].ix
		local function findData(z)
			for i, D in ipairs(data) do
				if abs(D.s.z - z) < EPS and D.s.mode == nil then return D end
			end
			return nil
		end
		local Dfront, Drb, Drt, Dglass = findData(DOOR.FRONT), findData(DOOR.REAR_BOTTOM), findData(DOOR.REAR_TOP), findData(P.ZBP0)
		local y0 = Drb.pts[Drb.ix.iD][2]
		local y1 = Drt.pts[Drt.ix.iK + 1][2]
		local y2 = Dglass.pts[Dglass.ix.iB][2]
		-- the rear edge: z of the shut line at height y: leaning back up to the crease M, then forward to where the door's glass ends, as the real car's
		local function rearZ(y)
			if y <= y1 then return DOOR.REAR_BOTTOM + (DOOR.REAR_TOP - DOOR.REAR_BOTTOM) * (y - y0) / (y1 - y0) end
			return DOOR.REAR_TOP + (P.ZBP0 - DOOR.REAR_TOP) * clamp((y - y1) / (y2 - y1), 0, 1)
		end
		local function sfx(side) return side < 0 and "L" or "R" end
		local function within(tag, z0, z1) return tag.za >= z0 - EPS and tag.zb <= z1 + EPS end
		-- destination group (and whether to clip) for a tagged triangle of a shell group
		local function classify(name, tag)
			if not tag then return nil end
			local s = tag.side and sfx(tag.side)
			if tag.cabin then
				if name ~= "Cabin" then return nil end
				if within(tag, DOOR.FRONT, DOOR.REAR_BOTTOM) then return "DoorCard" .. s end
				if within(tag, DOOR.REAR_BOTTOM, DOOR.REAR_TOP) then return "DoorCard" .. s, true end
				return nil
			end
			if name == "Paint" then
				local skin = tag.ns == NS.RIDGE_IN or tag.ns == NS.UPPER or tag.ns == NS.LOWER
				if skin then
					if within(tag, DOOR.FRONT, DOOR.REAR_BOTTOM) then return "DoorPaint" .. s end
					if within(tag, DOOR.REAR_BOTTOM, DOOR.REAR_TOP) then return "DoorPaint" .. s, true end
				elseif tag.ns == NS.FRAME and within(tag, DOOR.GULL_FRONT, P.ZBP0) then
					return "DoorRoofFrame" .. s
				end
			elseif name == "Glass" then
				if tag.ns == NS.WINDOW and within(tag, P.ZCOWL, P.ZBP0) then return "DoorGlass" .. s end
				if tag.ns == NS.ROOF and within(tag, DOOR.GULL_FRONT, P.ZBP0) then return "DoorRoofGlass" .. s end
			elseif name == "Cabin" then
				-- the cabin side of the gull-wing door's roof rail goes up with it
				if tag.inner and tag.ns == NS.FRAME and within(tag, DOOR.GULL_FRONT, P.ZBP0) then return "DoorRoofFrameIn" .. s end
			end
			return nil
		end
		local out = {}
		local function dest(name)
			local g = out[name]
			if not g then
				g = { verts = {}, tris = {}, normals = {}, remap = {}, pkeys = {} }
				out[name] = g
			end
			return g
		end
		local function copyV(g, src, i)
			local id = g.remap[i]
			if not id then
				id = #g.verts + 1
				g.verts[id] = src.verts[i]
				g.normals[id] = src.normals[i]
				g.remap[i] = id
			end
			return id
		end
		local function posV(g, p, n)
			local key = string.format("%.4f|%.4f|%.4f|%.3f|%.3f|%.3f", p.X, p.Y, p.Z, n.X, n.Y, n.Z)
			local id = g.pkeys[key]
			if not id then
				id = #g.verts + 1
				g.verts[id] = p
				g.normals[id] = n
				g.pkeys[key] = id
			end
			return id
		end
		-- Sutherland-Hodgman against the rear edge: keep z <= rearZ(y) (inside) or the rest
		local function clipPoly(vs, keepInside)
			local res2 = {}
			for k = 1, #vs do
				local A, B = vs[k], vs[k % #vs + 1]
				local fa, fb = rearZ(A.p.Y) - A.p.Z, rearZ(B.p.Y) - B.p.Z
				local ina, inb = (fa >= 0) == keepInside, (fb >= 0) == keepInside
				if ina then res2[#res2 + 1] = A end
				if ina ~= inb then
					local t = fa / (fa - fb)
					res2[#res2 + 1] = { p = A.p:Lerp(B.p, t), n = A.n:Lerp(B.n, t).Unit }
				end
			end
			return res2
		end
		local function emitPoly(g, src, poly)
			if #poly < 3 then return end
			local ids = {}
			for k, v in ipairs(poly) do
				ids[k] = v.i and copyV(g, src, v.i) or posV(g, v.p, v.n)
			end
			for k = 2, #poly - 1 do
				local pa, pb, pc = g.verts[ids[1]], g.verts[ids[k]], g.verts[ids[k + 1]]
				if (pb - pa):Cross(pc - pa).Magnitude > 1e-7 then
					g.tris[#g.tris + 1] = { ids[1], ids[k], ids[k + 1] }
				end
			end
		end
		for name, src in pairs(groups) do
			for t, tr in ipairs(src.tris) do
				local to, clip = classify(name, src.tags[t])
				if not to then
					local g = dest(name)
					g.tris[#g.tris + 1] = { copyV(g, src, tr[1]), copyV(g, src, tr[2]), copyV(g, src, tr[3]) }
				elseif not clip then
					local g = dest(to)
					g.tris[#g.tris + 1] = { copyV(g, src, tr[1]), copyV(g, src, tr[2]), copyV(g, src, tr[3]) }
				else
					local poly = {}
					for k = 1, 3 do poly[k] = { p = src.verts[tr[k]], n = src.normals[tr[k]], i = tr[k] } end
					emitPoly(dest(to), src, clipPoly(poly, true))
					emitPoly(dest(name), src, clipPoly(poly, false))
				end
			end
		end

		-- The whole glass, for while both doors are shut (eleventh version, 2026-11-06, user: "fix the windshield that has small gaps i can see through it like its
		-- separated not one piece"): the shell's glass before the cut above, the windshield, the roof, the rear glass and the side windows one mesh with shared
		-- vertices, so there is no seam in it to crack. The cut pieces (Glass, DoorGlass, DoorRoofGlass) are the same triangles with the same normals; Visuals shows
		-- this one while the doors are shut and the pieces only while a door moves (UI/DoorLoop the same in the shop).
		do
			local src = groups.Glass
			local g = dest("GlassShut")
			for _, tr in ipairs(src.tris) do
				g.tris[#g.tris + 1] = { copyV(g, src, tr[1]), copyV(g, src, tr[2]), copyV(g, src, tr[3]) }
			end
		end

		-- A dark strip of glass just under every glass seam (seventh version; user: "theres still a gap in the window too, make sure no gaps"). Two meshes meeting
		-- along an edge leave pixel cracks there, and the sixth's showed the light through them in a sparkling line up the side window where the door's glass ends.
		-- Through a crack you now see glass. In the fixed glass: when a door opens, a hair of it stays at the opening's edge (the gull-wing's roof: a thin spine).
		-- (tenth version, user: "For the window also adjust the gap thats up top", with a picture of a light line across the roof glass: the strips were in the glass's own
		-- mesh, after its triangles. A see-through mesh draws its triangles in order without hiding what's behind, so they painted over the glass and showed through it as
		-- lines along every seam. Now they're in "Liner", plain black Plastic and solid: drawn first, hidden under the glass, seen only through a real crack.)
		-- (eleventh version: in "GlassDeck", the solid glass over the engine, the glass's own material and colour, so a crack shows glass, not a black hairline
		-- on the glass's sky sheen; and the same strip under the whole glass's outer edge, where it meets the paint, below)
		do
			local glassG = dest("GlassDeck")
			local SEAM_IN, SEAM_W = 0.02, 0.05
			-- line: points on the seam; tan: at each point, the glass's own direction across the seam (so the strip follows its slope and never pokes out of it)
			-- extra: a little deeper (fourteenth version: the strip down the roof's centre line crossed the ones across it at one depth, two surfaces in one place)
			local function backer(line, tan, upHint, extra)
				local inDepth = SEAM_IN + (extra or 0)
				for k = 1, #line - 1 do
					local p, q = line[k], line[k + 1]
					local tp, tq = tan[k].Unit, tan[k + 1].Unit
					local n = (q - p):Cross(tp + tq)
					if n.Magnitude > 1e-9 then
						n = n.Unit
						if n:Dot(upHint) < 0 then n = -n end
						local a, b = p - n * inDepth + tp * SEAM_W, q - n * inDepth + tq * SEAM_W
						local c, d = q - n * inDepth - tq * SEAM_W, p - n * inDepth - tp * SEAM_W
						if (b - a):Cross(c - a):Dot(n) < 0 then b, d = d, b end
						local i0 = #glassG.verts
						glassG.verts[i0 + 1], glassG.verts[i0 + 2], glassG.verts[i0 + 3], glassG.verts[i0 + 4] = a, b, c, d
						for m = 1, 4 do glassG.normals[i0 + m] = n end
						glassG.tris[#glassG.tris + 1] = { i0 + 1, i0 + 2, i0 + 3 }
						glassG.tris[#glassG.tris + 1] = { i0 + 1, i0 + 3, i0 + 4 }
					end
				end
			end
			-- the section's neighbours (to read the glass's slope along the car)
			local function indexOf(D)
				for i, E in ipairs(data) do
					if E == D then return i end
				end
				return nil
			end
			local function along(D, j, side)
				local i = indexOf(D)
				local A, Bn = data[max(i - 1, 1)], data[min(i + 1, #data)]
				local d = Bn.w[j] - A.w[j]
				return V3(side * d.X, d.Y, d.Z)
			end
			local Droof0 = findData(-1.96)
			for _, side in ipairs({ 1, -1 }) do
				local function onSide(D, j) local p = D.w[j]; return V3(side * p.X, p.Y, p.Z) end
				-- the side window, where the door's glass meets the fixed glass: from the rail down to the belt
				local ixg = Dglass.ix
				local line, tan = {}, {}
				for j = ixg.iF, ixg.iB do
					line[#line + 1] = onSide(Dglass, j)
					tan[#tan + 1] = along(Dglass, j, side)
				end
				backer(line, tan, V3(side, 0.3, 0))
				-- the roof glass's seams round the gull-wing door's part: across at its front and rear, centre line out to the glass's edge
				for _, D in ipairs({ Droof0, Dglass }) do
					if D then
						local rl, rt = {}, {}
						for j = 1, D.ix.iX1 do
							rl[#rl + 1] = onSide(D, j)
							rt[#rt + 1] = along(D, j, side)
						end
						backer(rl, rt, V3(0, 1, 0))
					end
				end
			end
			-- and down the roof's centre line, between the two halves (across it the glass is level: its top)
			if Droof0 then
				local cl, ct = {}, {}
				for _, D in ipairs(data) do
					if D.s.mode == nil and D.s.z >= Droof0.s.z - EPS and D.s.z <= P.ZBP0 + EPS then
						cl[#cl + 1] = D.w[1]
						ct[#ct + 1] = V3(1, 0, 0)
					end
				end
				backer(cl, ct, V3(0, 1, 0), 0.006)
			end
			-- under the whole glass's outer edge (the A-pillars, the cowl, the roof rails, the side windows' and the rear glass's edges): the glass meets the paint
			-- there, two meshes along one edge, and the one crack seen from the front in the lab (2026-11-06, the cabin coloured magenta behind the glass) was on that
			-- edge. EDGE_IN under the glass, EDGE_OUT past its edge under the paint, EDGE_DEEP below: the paint closes over that side, so it shows only through a crack.
			do
				local g = out.GlassShut
				-- (EDGE_OUT 0.008: at 0.03 they showed through the A-pillar's narrow frame as dashed dark lines, where the frame bends away from the glass's plane)
				local EDGE_IN, EDGE_OUT, EDGE_DEEP = 0.05, 0.008, 0.02
				local count = {}
				local function ek(a, b) return if a < b then a * 1000000 + b else b * 1000000 + a end
				for _, tr in ipairs(g.tris) do
					for k = 1, 3 do
						local key = ek(tr[k], tr[k % 3 + 1])
						count[key] = (count[key] or 0) + 1
					end
				end
				for _, tr in ipairs(g.tris) do
					for k = 1, 3 do
						local a, b, c = tr[k], tr[k % 3 + 1], tr[(k + 1) % 3 + 1]
						local p, q, r = g.verts[a], g.verts[b], g.verts[c]
						-- (none at the A-pillar's foot, where the glass's corner meets the fender: fit/clip_check.py found the strip's end showing there, 6 px in 48 views)
						local function foot(v) return v.Z < P.ZAP + 0.05 and abs(v.X) > 2.6 end
						if count[ek(a, b)] == 1 and (q - p).Magnitude > 1e-6 and not foot(p) and not foot(q) then
							local np, nq = g.normals[a], g.normals[b]
							local e = (q - p).Unit
							local nAvg = np + nq
							nAvg = if nAvg.Magnitude > 1e-9 then nAvg.Unit else (q - p):Cross(r - p).Unit
							local outDir = nAvg:Cross(e).Unit
							if outDir:Dot(r - p) > 0 then outDir = -outDir end -- past the edge, away from the glass
							local A = p - np * EDGE_DEEP - outDir * EDGE_IN
							local B = q - nq * EDGE_DEEP - outDir * EDGE_IN
							local Cc = q - nq * EDGE_DEEP + outDir * EDGE_OUT
							local Dd = p - np * EDGE_DEEP + outDir * EDGE_OUT
							if (B - A):Cross(Cc - A):Dot(nAvg) < 0 then B, Dd = Dd, B end
							local i0 = #glassG.verts
							glassG.verts[i0 + 1], glassG.verts[i0 + 2], glassG.verts[i0 + 3], glassG.verts[i0 + 4] = A, B, Cc, Dd
							for m = 1, 4 do glassG.normals[i0 + m] = nAvg end
							glassG.tris[#glassG.tris + 1] = { i0 + 1, i0 + 2, i0 + 3 }
							glassG.tris[#glassG.tris + 1] = { i0 + 1, i0 + 3, i0 + 4 }
						end
					end
				end
			end
		end

		-- Jambs: flat painted strips between two polylines (resampled to the same count), one copy
		-- in the body facing the opening and one in the door facing the body.
		local function resample(line, n)
			local len, acc = 0, { 0 }
			for k = 2, #line do
				len += (line[k] - line[k - 1]).Magnitude
				acc[k] = len
			end
			local res3 = {}
			for m = 0, n - 1 do
				local d = len * m / (n - 1)
				local k = 2
				while k < #line and acc[k] < d do k += 1 end
				local seg = acc[k] - acc[k - 1]
				res3[m + 1] = line[k - 1]:Lerp(line[k], seg > 1e-9 and (d - acc[k - 1]) / seg or 0)
			end
			return res3
		end
		local function flatTri(g, a, b, c)
			local n = (b - a):Cross(c - a)
			if n.Magnitude < 1e-9 then return end
			n = n.Unit
			local i0 = #g.verts
			g.verts[i0 + 1], g.verts[i0 + 2], g.verts[i0 + 3] = a, b, c
			g.normals[i0 + 1], g.normals[i0 + 2], g.normals[i0 + 3] = n, n, n
			g.tris[#g.tris + 1] = { i0 + 1, i0 + 2, i0 + 3 }
		end
		local function quad(g, a, b, c, d, hint)
			local n = (b - a):Cross(c - a)
			if n.Magnitude < 1e-9 then n = (c - a):Cross(d - a) end
			if n.Magnitude < 1e-9 then return end
			if n:Dot(hint) < 0 then b, d = d, b end
			-- each half flat on its own (a resampled jamb quad can fold round a corner of its outline)
			flatTri(g, a, b, c)
			flatTri(g, a, c, d)
		end
		local function jamb(side, outer, inner, bodyHint, n)
			local o, inn = resample(outer, n), resample(inner, n)
			-- its outer edge a fixed 0.025 in from the skin (3 % of the way in was a hair near the window, where the cabin wall comes close: a wedge of the jamb showed as a light sliver at the glass)
			for k = 1, n do
				local d = inn[k] - o[k]
				if d.Magnitude > 1e-6 then o[k] += d.Unit * min(0.025, d.Magnitude * 0.5) end
			end
			local body, door = dest("Paint"), dest("DoorPaint" .. sfx(side))
			for k = 1, n - 1 do
				quad(body, o[k], o[k + 1], inn[k + 1], inn[k], bodyHint)
				quad(door, o[k], o[k + 1], inn[k + 1], inn[k], -bodyHint)
			end
		end
		local function tubAt(D, side)
			local line = {}
			for _, p in ipairs(tubProfile(D)) do line[#line + 1] = V3(side * p[1], p[2], D.s.z) end
			return line
		end
		for _, side in ipairs({ 1, -1 }) do
			local function onSide(D, j) local p = D.w[j]; return V3(side * p.X, p.Y, p.Z) end
			-- front: B -> K -> M -> D at FRONT, to the cabin wall
			local ixf = Dfront.ix
			-- (fourteenth version, user: "fix the clipping thats occuring on black bottom part of car by the wheel") the painted face stops at the line of the white edge's
			-- underside (D -> L, carried on in to the cabin wall's foot); under that line the door's front is its own dark underside (DoorCard) and the body's face the black
			-- (Liner). It ran down to the door's underside line, in the very plane of the black piece that closed the recess there: a light wedge flickered on the black
			-- band's front end, right behind the wheel.
			local tubF = tubAt(Dfront, side)
			local Df, Lf, footF = onSide(Dfront, ixf.iD), onSide(Dfront, ixf.iL), tubF[#tubF]
			local ledge = (Lf.Y - Df.Y) / min(-1e-6, abs(Lf.X) - abs(Df.X)) -- (rise per stud in toward the centre)
			local Pf = V3(footF.X, Df.Y + ledge * (abs(footF.X) - abs(Df.X)), footF.Z)
			tubF[#tubF] = Pf
			jamb(side, { onSide(Dfront, ixf.iB), onSide(Dfront, ixf.iK), onSide(Dfront, ixf.iK + 1), Df }, tubF, V3(0, 0, 1), 7)
			quad(dest("DoorCard" .. sfx(side)), Df, Pf, footF, footF, V3(0, 0, -1))
			quad(dest("Liner"), Df, Pf, footF, footF, V3(0, 0, 1))
			-- bottom: the D row from FRONT to REAR_BOTTOM; the body's sill top runs in to the cabin
			-- floor's edge, the door's bottom edge to the foot of its cabin wall
			-- (fourteenth version: both strips shade smoothly along the car, autoSmooth; flat, the door's underside showed a row of light and dark slants)
			local prev = nil
			local gSill, gUnder = dest("Liner"), dest("DoorCard" .. sfx(side))
			local sill0, under0 = #gSill.tris + 1, #gUnder.tris + 1
			for _, D in ipairs(data) do
				if D.s.mode == nil and D.s.z >= DOOR.FRONT - EPS and D.s.z <= DOOR.REAR_BOTTOM + EPS then
					local o = onSide(D, D.ix.iD)
					local tub = tubAt(D, side)
					local card = tub[#tub]
					local floor = V3(side * 2.3, P.FLOOR_IN, D.s.z)
					if prev and D.s.z - prev.z > EPS then
						-- (eleventh version: with the side set in under the door's bottom edge (sidePolyline SIDE_RECESS), these two show in the recess from above and
						-- from below: the body's sill top in the matte black, the door's underside with its dark card; both were paint)
						quad(dest("Liner"), prev.o, o, floor, prev.floor, V3(0, 1, 0))
						quad(dest("DoorCard" .. sfx(side)), prev.o, o, card, prev.card, V3(0, -1, 0))
					end
					prev = { z = D.s.z, o = o, card = card, floor = floor }
				end
			end
			autoSmooth(gSill, sill0, 30)
			autoSmooth(gUnder, under0, 30)
			-- (eleventh version) the recess's ends at the door's front and rear: between the body's underside of the white edge (D -> L) and the door's own underside
			-- (D -> the card's foot) the space under the door's bottom edge was open at both ends, a small triangle of sky through it beside the shut line
			-- (fourteenth version: the front one is above, with the front jamb)
			for _, Dx in ipairs({ Drb }) do
				local Dp, Lp = onSide(Dx, Dx.ix.iD), onSide(Dx, Dx.ix.iL)
				local foot = V3(side * 2.84, P.FLOOR_IN, Dx.s.z)
				local t = clamp((abs(Dp.X) - abs(Lp.X)) / max(1e-6, abs(Dp.X) - 2.84), 0, 1)
				local under = Dp:Lerp(foot, t) -- the door's underside under L
				local hint = Dx == Dfront and V3(0, 0, 1) or V3(0, 0, -1) -- (facing into the door's span: seen from the side through the opening at each end)
				quad(dest("Liner"), Dp, Lp, under, under, hint)
				quad(dest("Liner"), Dp, Lp, under, under, -hint)
			end
			-- rear: up the leaning edge from the door bottom to the ridge, over the ledge to B
			local outer = {}
			for m = 0, 6 do
				local y = y0 + (y1 - y0) * m / 6
				local z = rearZ(y)
				outer[#outer + 1] = V3(side * Geometry.sideX(y, z), y, z)
			end
			-- on up to the window along the skin itself (one straight chord from M to the belt cut across the curved shoulder and stood out of it)
			for m = 1, 6 do
				local y = y1 + (y2 - y1) * m / 6
				local z = rearZ(y)
				outer[#outer + 1] = V3(side * Geometry.sideX(y, z), y, z)
			end
			local inner = {}
			local tub = tubAt(Drt, side)
			for k = #tub, 1, -1 do
				local p = tub[k]
				-- never above the window's bottom edge where the shut line meets it (the tub's top at REAR_TOP is 0.03 higher: its corner stood up beside the glass as a light wedge)
				local y = min(p.Y, y2 - 0.015)
				inner[#inner + 1] = V3(p.X, y, rearZ(y))
			end
			jamb(side, outer, inner, V3(0, 0, -1), 8)
		end
		groups = {}
		for name, g in pairs(out) do
			g.remap, g.pkeys = nil, nil
			groups[name] = g
		end
		-- the cut along the shut lines and the jambs leave vertices inside neighbouring edges too
		tjSplits += repairTJunctions(groups, true, DOOR.FRONT - 0.3, DOOR.REAR_TOP + 0.3)
		-- Hinges (Visuals builds the axes and mirrors them per side): the butterfly door turns about
		-- the A-pillar (cowl corner up the window frame), the gull-wing door about the roof centre.
		local sC, sA = section(P.ZAP), section(DOOR.GULL_FRONT)
		doors.butterfly = { base = V3(sC.xB, sC.yB, P.ZAP), top = V3(sA.xF, sA.yF, DOOR.GULL_FRONT) }
		doors.gull = { y = C.roofY((DOOR.GULL_FRONT + P.ZBP0) / 2), z = (DOOR.GULL_FRONT + P.ZBP0) / 2 }
	else
		for _, g in pairs(groups) do g.tags = nil end
	end

	__mark("6 doors")
	if res.ramps then
		Geometry.buildWingGroups(groups)
	__mark("wingGroups")
		tjSplits += Geometry.bakeLines(groups)
	__mark("bakeLines")
	end

	local counts, total = {}, 0
	for name, g in pairs(groups) do
		counts[name] = #g.tris
		total += #g.tris
		g.keys = nil
		g.tags = nil
		g.regions = nil
	end
	counts.total = total
	counts.tjSplits = tjSplits
	__mark("counts")
	return { groups = groups, boxes = boxes, counts = counts, sections = #data, doors = doors }
end

-- The wing (user, with the real car's photos: "make it come up and out of the car model", then "Theres no gap in the top of the car since it doesnt have a back trunk you can see it like should go into
-- the car", "the back wing part it should be smooth the part of the car that turns into wing"): on the real car the deck's rear and the top of the tail's sides lift off, and under them there is no trunk, an open cavity going into the car. So the paint really has a hole there:
--   WingBlade  the lid: the very triangles cut out of the paint (their shading goes with them, so shut it can't be told from the deck), and its edges. Vertex colours: the finish goes on Part.Color,
--              the rear edges bright. Visuals clones it twice: DeckLid (the paint's, shut, no wing item) and WingBlade (the wing item's finish, on the hinge)
--   WingUnder  the lid's underside, a part of its own with no reflectance: a finish's Reflectance would mirror the sky on it, however dark its vertex colour
--   WingWell   the cavity: walls and floor in one plain dark tone, shaded by the real light only
--   WingHole   the cavity's deep floor between the tyres, black
-- The cut (seventh version, 2026-11-05; user: "make the wing coming out more straight edged and not ridged", "like the hole of the car and the wing too i noticed you make the
-- wing not straight edged at all thats why the hole looks so weird"): ONE straight line across the whole car at z 5.66, right behind the glass, then down each side and back
-- along one level edge at y 2.72 (just under the foot of the tail's short upright face, 2.73) to the tail. So the lid is the flat deck behind the glass, the haunches, and an
-- oblong strip of each side under M: its endplates, their lower edge level. (The sixth swept the cut back past the crests and cut each side by a slanting plane: long
-- triangular endplates, a wedge-shaped hole.)
-- finTop, finLow: the inner edge of the pale fin (rear_model.py FIN_TOP, FIN_LOW).
-- Fourteenth version (user: "make the wing poart that connects to car the wing and the car need straight edges"): the cut lies on the mesh's own edges, a section at P.ZWING
-- and the W row at P.YWING (2.73: the fender's rear edge's flat foot, so the side cut ends right in the tail's corner). Until now it ran through the triangles at 2.72 and
-- each one it crossed was cut on its own: along the side a row of little steps, and where the two cuts met a staircase corner.
local WING_CUT = { zCenter = P.ZWING, yFlap = P.YWING, finTop = V3(3.2, 3.1, 6.84), finLow = V3(3.32, 2.36, 6.52) }
local function wingCutZ(_ax)
	return WING_CUT.zCenter
end
local function wingF(p)
	return min(p.Z - WING_CUT.zCenter, p.Y - WING_CUT.yFlap)
end
-- which way the lid lies from a point on the cut, along the skin
local function wingGrad(p)
	local h = 0.01
	return V3(wingF(p + V3(h, 0, 0)) - wingF(p - V3(h, 0, 0)), wingF(p + V3(0, h, 0)) - wingF(p - V3(0, h, 0)), wingF(p + V3(0, 0, h)) - wingF(p - V3(0, 0, h)))
end
Geometry.WING_CUT = WING_CUT
-- the lid's pivot: its front edge at the centre line
function Geometry.wingFrontZ() return WING_CUT.zCenter end
Geometry.wingCutZ = wingCutZ
-- The endplate's edges, right side: its lower edge from the cut (a) back to where it meets the fender's rear edge (k), then up the tail's corner to the shelf's corner (c).
function Geometry.wingEdge()
	local W = WING_CUT
	local function warped(q) return V3(q.X, q.Y, q.Z + endWarp(q.X, q.Y, q.Z)) end
	local z0, z1 = P.ZFEND, P.ZTAIL
	for _ = 1, 24 do
		local z = (z0 + z1) / 2
		if C.yRear(z) < W.yFlap then z0 = z else z1 = z end
	end
	return { a = warped(V3(Geometry.sideX(W.yFlap, W.zCenter), W.yFlap, W.zCenter)), k = warped(V3(C.xD(z1), W.yFlap, z1)), c = warped(V3(C.xM(P.ZTAIL), TAIL_Y - 0.02, P.ZTAIL)) }
end
function Geometry.buildWingGroups(groups)
	local paint = groups.Paint
	local verts, normals = paint.verts, paint.normals
	-- (1e-5 until the fourteenth version; now the cut runs on vertices, and the tail's arch warp moves the section at P.ZWING up to 0.0003 back: those count as on it)
	local EPS = 1e-3
	-- the paint keeps what's outside; a new corner per position and normal
	local added = {}
	local function paintVertex(p, n)
		local key = string.format("%.4f|%.4f|%.4f|%.3f|%.3f|%.3f", p.X, p.Y, p.Z, n.X, n.Y, n.Z)
		local id = added[key]
		if not id then
			id = #verts + 1
			verts[id], normals[id] = p, n
			added[key] = id
		end
		return id
	end
	local onCut = {}
	local function crossing(A, B, fa, fb)
		-- always from the same end of an edge: both triangles sharing it get the very same point
		if posKeyOf(A.p) > posKeyOf(B.p) then A, B, fa, fb = B, A, fb, fa end
		local t = fa / (fa - fb)
		local n = A.n:Lerp(B.n, t)
		local X = { p = A.p:Lerp(B.p, t), n = n.Magnitude > 1e-9 and n.Unit or A.n }
		onCut[posKeyOf(X.p)] = true
		return X
	end
	local function split(poly)
		local inside, outside = {}, {}
		for k = 1, #poly do
			local A, B = poly[k], poly[k % #poly + 1]
			local fa, fb = wingF(A.p), wingF(B.p)
			if fa >= -EPS then inside[#inside + 1] = A end
			if fa <= EPS then outside[#outside + 1] = A end
			if abs(fa) <= EPS then onCut[posKeyOf(A.p)] = true end
			if (fa > EPS and fb < -EPS) or (fa < -EPS and fb > EPS) then
				local X = crossing(A, B, fa, fb)
				inside[#inside + 1] = X
				outside[#outside + 1] = X
			end
		end
		return inside, outside
	end
	-- the triangles the cut runs through, split at their edges' middles; their neighbours split at the same points, so no seam opens. Edges on the panel's own border stay whole: they're shared with other groups
	for _ = 1, 1 do
		local uses, marked = {}, {}
		local function edgeKey(a, b)
			local ka, kb = posKeyOf(verts[a]), posKeyOf(verts[b])
			return ka < kb and (ka .. "_" .. kb) or (kb .. "_" .. ka)
		end
		for _, tr in ipairs(paint.tris) do
			for k = 1, 3 do
				local key = edgeKey(tr[k], tr[k % 3 + 1])
				uses[key] = (uses[key] or 0) + 1
			end
		end
		for _, tr in ipairs(paint.tris) do
			local fa, fb, fc = wingF(verts[tr[1]]), wingF(verts[tr[2]]), wingF(verts[tr[3]])
			if max(fa, fb, fc) > EPS and min(fa, fb, fc) < -EPS then
				for k = 1, 3 do
					local a, b = tr[k], tr[k % 3 + 1]
					local key = edgeKey(a, b)
					if uses[key] == 2 and (verts[a] - verts[b]).Magnitude > 0.2 then marked[key] = true end
				end
			end
		end
		local mids = {}
		local function midOf(a, b)
			local ka, kb = posKeyOf(verts[a]), posKeyOf(verts[b])
			if ka > kb then a, b = b, a end
			local key = a .. "_" .. b
			local id = mids[key]
			if not id then
				id = #verts + 1
				verts[id] = (verts[a] + verts[b]) / 2
				local n = normals[a] + normals[b]
				normals[id] = n.Magnitude > 1e-9 and n.Unit or normals[a]
				mids[key] = id
			end
			return id
		end
		local out = {}
		for _, tr in ipairs(paint.tris) do
			local a, b, c = tr[1], tr[2], tr[3]
			local ab, bc, ca = marked[edgeKey(a, b)], marked[edgeKey(b, c)], marked[edgeKey(c, a)]
			if ab and bc and ca then
				local p, q, r = midOf(a, b), midOf(b, c), midOf(c, a)
				out[#out + 1], out[#out + 2], out[#out + 3], out[#out + 4] = { a, p, r }, { p, b, q }, { r, q, c }, { p, q, r }
			elseif ab and bc then
				local p, q = midOf(a, b), midOf(b, c)
				out[#out + 1], out[#out + 2], out[#out + 3] = { p, b, q }, { a, p, q }, { a, q, c }
			elseif bc and ca then
				local q, r = midOf(b, c), midOf(c, a)
				out[#out + 1], out[#out + 2], out[#out + 3] = { r, q, c }, { b, q, r }, { b, r, a }
			elseif ca and ab then
				local r, p = midOf(c, a), midOf(a, b)
				out[#out + 1], out[#out + 2], out[#out + 3] = { a, p, r }, { c, r, p }, { c, p, b }
			elseif ab then
				local p = midOf(a, b)
				out[#out + 1], out[#out + 2] = { a, p, c }, { p, b, c }
			elseif bc then
				local q = midOf(b, c)
				out[#out + 1], out[#out + 2] = { b, q, a }, { q, c, a }
			elseif ca then
				local r = midOf(c, a)
				out[#out + 1], out[#out + 2] = { c, r, b }, { r, a, b }
			else
				out[#out + 1] = tr
			end
		end
		paint.tris = out
	end
	local keep, skin = {}, {}
	local function keepPoly(poly)
		if #poly < 3 then return end
		local ids = {}
		for k, v in ipairs(poly) do ids[k] = v.i or paintVertex(v.p, v.n) end
		for k = 2, #poly - 1 do
			local pa, pb, pc = verts[ids[1]], verts[ids[k]], verts[ids[k + 1]]
			if (pb - pa):Cross(pc - pa).Magnitude > 1e-7 then keep[#keep + 1] = { ids[1], ids[k], ids[k + 1] } end
		end
	end
	local function skinPoly(poly)
		for k = 2, #poly - 1 do
			local a, b, c = poly[1], poly[k], poly[k + 1]
			if (b.p - a.p):Cross(c.p - a.p).Magnitude > 1e-7 then skin[#skin + 1] = { a, b, c } end
		end
	end
	for _, tr in ipairs(paint.tris) do
		local poly = {}
		for k = 1, 3 do poly[k] = { p = verts[tr[k]], n = normals[tr[k]], i = tr[k] } end
		if poly[1].p.Z < WING_CUT.zCenter - EPS and poly[2].p.Z < WING_CUT.zCenter - EPS and poly[3].p.Z < WING_CUT.zCenter - EPS then
			keep[#keep + 1] = tr
		elseif abs(wingF(poly[1].p)) <= EPS and abs(wingF(poly[2].p)) <= EPS and abs(wingF(poly[3].p)) <= EPS then
			-- every corner on the cut: the side it lies on is where its middle is (the corner triangles where the cut turns down the side); one lying in the cut
			-- itself is the paint's alone (in both it would be two copies in one place)
			if wingF((poly[1].p + poly[2].p + poly[3].p) / 3) > EPS then skinPoly(poly) else keep[#keep + 1] = tr end
		else
			local inside, outside = split(poly)
			keepPoly(outside)
			if #inside >= 3 then skinPoly(inside) end
		end
	end
	paint.tris = keep

	local function newFlat() return { verts = {}, normals = {}, colors = {}, tris = {} } end
	local function grey(k) return Color3.new(k, k, k) end
	local function addTri(g, a, b, c, na, nb, nc, ca, cb, cc)
		local i = #g.verts
		g.verts[i + 1], g.verts[i + 2], g.verts[i + 3] = a, b, c
		g.normals[i + 1], g.normals[i + 2], g.normals[i + 3] = na, nb, nc
		g.colors[i + 1], g.colors[i + 2], g.colors[i + 3] = ca, cb, cc
		g.tris[#g.tris + 1] = { i + 1, i + 2, i + 3 }
	end
	local function flatTri(g, a, b, c, hint, ca, cb, cc)
		local n = (b - a):Cross(c - a)
		if n.Magnitude < 1e-7 then return end
		n = n.Unit
		if n:Dot(hint) < 0 then
			addTri(g, a, c, b, -n, -n, -n, ca, cc or ca, cb or ca)
		else
			addTri(g, a, b, c, n, n, n, ca, cb or ca, cc or ca)
		end
	end
	local function flatQuad(g, a, b, c, d, hint, ca, cb, cc, cd)
		flatTri(g, a, b, c, hint, ca, cb or ca, cc or ca)
		flatTri(g, a, c, d, hint, ca, cc or ca, cd or ca)
	end

	-- the lid
	local lid, under, well = newFlat(), newFlat(), newFlat()
	local THICK = 0.03
	local white = grey(1)
	-- the underside: under the skin, but never above the deck's middle: the peaks over the crests are all on top, and from behind the lower edge runs straight across (the daylight and stage photos)
	local function underOf(v)
		local q = v.p - v.n * THICK
		local flat = C.deckY(max(q.Z, P.ZTIP)) - THICK
		if q.Y > flat then q = V3(q.X, flat, q.Z) end
		return q
	end
	local edges = {}
	local function edgeOf(A, B, Other)
		local ka, kb = posKeyOf(A.p), posKeyOf(B.p)
		local key = ka < kb and (ka .. "_" .. kb) or (kb .. "_" .. ka)
		local e = edges[key]
		if e then
			e.n += 1
		else
			edges[key] = { n = 1, A = A, B = B, other = Other.p }
		end
	end
	-- the underside: one plain tone, no light painted on (the real light shades it); one normal for the top and one for each endplate, so it reads as clean flat sheets
	local UNDER = Color3.new(0.6, 0.56, 0.52)
	local underSum = {}
	local function underClass(n)
		if n.Y < -0.5 then return 0 end
		return n.X >= 0 and 1 or -1
	end
	for _, t in ipairs(skin) do
		local a, b, c = t[1], t[2], t[3]
		local k = underClass(-(a.n + b.n + c.n).Unit)
		underSum[k] = (underSum[k] or Vector3.zero) - (b.p - a.p):Cross(c.p - a.p)
	end
	for _, t in ipairs(skin) do
		local a, b, c = t[1], t[2], t[3]
		addTri(lid, a.p, b.p, c.p, a.n, b.n, c.n, white, white, white)
		local nu = underSum[underClass(-(a.n + b.n + c.n).Unit)].Unit
		local ua, ub, uc = underOf(a), underOf(b), underOf(c)
		if (ub - ua):Cross(uc - ua):Dot(nu) < 0 then ub, uc = uc, ub end
		addTri(under, ua, ub, uc, nu, nu, nu, UNDER, UNDER, UNDER)
		edgeOf(a, b, c)
		edgeOf(b, c, a)
		edgeOf(c, a, b)
	end

	-- the boundary: the cut, the tail's top edge, the fender's rear edge. The lid's edges are its own thickness, in its own finish (white vertices)
	local cuts, rears, sides = {}, {}, {}
	for _, e in pairs(edges) do
		if e.n == 1 then
			if onCut[posKeyOf(e.A.p)] and onCut[posKeyOf(e.B.p)] then
				cuts[#cuts + 1] = e
			elseif e.A.p.Z > P.ZTAIL - 0.02 and e.B.p.Z > P.ZTAIL - 0.02 then
				rears[#rears + 1] = e
			else
				sides[#sides + 1] = e
			end
		end
	end
	local function lidEdge(e, hint)
		local a, b = e.A, e.B
		flatQuad(lid, a.p, b.p, underOf(b), underOf(a), hint, white)
	end
	local edge0 = #lid.tris + 1
	for _, e in ipairs(cuts) do lidEdge(e, (e.A.p + e.B.p) / 2 - e.other) end
	for _, e in ipairs(rears) do lidEdge(e, V3(0, 0, 1)) end
	for _, e in ipairs(sides) do
		local s = (e.A.p.X + e.B.p.X) >= 0 and 1 or -1
		lidEdge(e, V3(s * 0.6, -0.8, 0.5))
	end
	autoSmooth(lid, edge0, 35) -- (fourteenth version: each edge one smooth strip, no light and dark slants along it)
	-- A flange of the paint under the cut, round the whole hole (fourteenth version; user: "make back sides of car and in general car model not have line streaks on it",
	-- "you didnt make all surfaces straight theres still lines"): the lid is a mesh of its own, and where two meshes meet edge to edge the renderer leaves pixel cracks;
	-- through them the dark cavity showed as a dotted line along the cut. FLANGE_IN under the paint, FLANGE_OUT under the lid, FLANGE_DEEP below the skin, facing out:
	-- shut, it shows only through a crack, in the body's colour; open, a narrow lip of the body's colour round the hole.
	local FLANGE_IN, FLANGE_OUT, FLANGE_DEEP = 0.012, 0.035, 0.012
	for _, e in ipairs(cuts) do
		local a, b = e.A, e.B
		local along = b.p - a.p
		local toLid = e.other - a.p
		if along.Magnitude > 1e-6 then
			toLid -= along.Unit * toLid:Dot(along.Unit)
		end
		local n = a.n + b.n
		if along.Magnitude > 1e-6 and toLid.Magnitude > 1e-6 and n.Magnitude > 1e-6 then
			toLid, n = toLid.Unit, n.Unit
			local pa, pb = a.p - a.n * FLANGE_DEEP, b.p - b.n * FLANGE_DEEP
			local q = { pa - toLid * FLANGE_IN, pb - toLid * FLANGE_IN, pb + toLid * FLANGE_OUT, pa + toLid * FLANGE_OUT }
			local i0 = #verts
			for k = 1, 4 do
				verts[i0 + k], normals[i0 + k] = q[k], n
			end
			if (q[2] - q[1]):Cross(q[3] - q[1]):Dot(n) >= 0 then
				paint.tris[#paint.tris + 1] = { i0 + 1, i0 + 2, i0 + 3 }
				paint.tris[#paint.tris + 1] = { i0 + 1, i0 + 3, i0 + 4 }
			else
				paint.tris[#paint.tris + 1] = { i0 + 1, i0 + 3, i0 + 2 }
				paint.tris[#paint.tris + 1] = { i0 + 1, i0 + 4, i0 + 3 }
			end
		end
	end

	-- The cavity (seventh version): no trunk under the lid, and the model really goes in, nothing painted on to fake it (user: "the back of the car instead of making it
	-- so the model goes in you added the shading your self which is weird"). Every wall and the floor over the tyres in one plain dark tone (WingWell), shaded by the
	-- real light only. Over each tyre (their top is at 2.6) and out to the wing's rods the floor is a shelf at YF; between the rods it drops to YD (WingHole, black: the bottom of the pit), above the
	-- cells' ceiling (rear_model.py Y_CEIL 1.6) and the black behind the panel. A front wall straight down from the cut, a step at XT, a wall up to the shelf at the back.
	local hole = newFlat()
	local TONE = grey(0.14)
	local YF, YD, XT = 2.66, 1.9, 1.45 -- (the deep part between the wing's rods, Visuals WING.rods x 1.62: they stand on the shelf)
	local zf = WING_CUT.zCenter - 0.025 -- the front wall: just ahead of the cut, under the paint
	local function zBackAt(y) return P.ZTAIL - P.LEANT * (TAIL_Y - y) - 0.3 end
	local function floorY(ax) return ax < XT - 1e-6 and YD or YF end
	local zbF, zbD = zBackAt(YF), zBackAt(YD)
	for _, s in ipairs({ 1, -1 }) do
		local function Q(x, y, z) return V3(s * x, y, z) end
		-- the front wall's top: the skin's profile at zf (centre -> M), a hair under it, then down the side skin to the high floor
		local pts, ix = sectionPoints(section(zf), RES.hi)
		local top = {}
		for j = 1, ix.iK + 1 do
			top[#top + 1] = { pts[j][1] - (j == ix.iK + 1 and 0.015 or 0), pts[j][2] - 0.012 }
		end
		local yM = pts[ix.iK + 1][2]
		for _, y in ipairs({ lerp(yM, WING_CUT.yFlap, 0.5), WING_CUT.yFlap, YF }) do
			top[#top + 1] = { Geometry.sideX(y, zf) - 0.015, y }
		end
		-- a point exactly at the step, so the wall's foot steps straight up
		local chain = {}
		for k, p in ipairs(top) do
			chain[#chain + 1] = p
			local q = top[k + 1]
			if q and (p[1] - XT) * (q[1] - XT) < 0 then
				local t = (XT - p[1]) / (q[1] - p[1])
				chain[#chain + 1] = { XT, lerp(p[2], q[2], t) }
			end
		end
		for k = 1, #chain - 1 do
			local p, q = chain[k], chain[k + 1]
			local mx = (p[1] + q[1]) / 2
			local fy = floorY(mx)
			local A, B = Q(p[1], p[2], zf), Q(q[1], q[2], zf)
			local Bf, Af = Q(q[1], min(fy, q[2]), zf), Q(p[1], min(fy, p[2]), zf)
			flatQuad(well, A, B, Bf, Af, V3(0, 0, 1), TONE)
		end
		-- a ledge forward from the wall's top, a hair under the skin: a low look just over the wall's top edge, under the paint's cut edge, went on into the cabin (pinholes)
		for k = 1, #chain - 1 do
			local p, q = chain[k], chain[k + 1]
			if p[2] > WING_CUT.yFlap and q[2] > WING_CUT.yFlap then
				flatQuad(well, Q(p[1], p[2], zf), Q(q[1], q[2], zf), Q(q[1], q[2], zf - 0.1), Q(p[1], p[2], zf - 0.1), V3(0, 1, 0), TONE)
			end
		end
		-- the high floor's outer edge, a little in from the side skin at both its ends (the skin comes in toward the tail: one width all along poked out at the back corner)
		local xsF, xsB = Geometry.sideX(YF, zf) - 0.04, Geometry.sideX(YF, zbF) - 0.04
		-- the deep floor between the rods (black), and the step up to the high floor
		flatQuad(hole, Q(0, YD, zf), Q(XT, YD, zf), Q(XT, YD, zbD), Q(0, YD, zbD), V3(0, 1, 0), white)
		flatQuad(well, Q(XT, YD, zf), Q(XT, YF, zf), Q(XT, YF, zbF), Q(XT, YD, zbD), V3(-s, 0, 0), TONE)
		-- the high floor over the tyre, out to the side skin
		flatQuad(well, Q(XT, YF, zf), Q(xsF, YF, zf), Q(xsB, YF, zbF), Q(XT, YF, zbF), V3(0, 1, 0), TONE)
		-- the corner behind it, up to the shelf's corner and the endplate's rear corner: closes the cavity at the tail's corner, a little inside the skin everywhere
		local edge = Geometry.wingEdge()
		local kq, cq = Q(edge.k.X - 0.06, edge.k.Y - 0.01, edge.k.Z - 0.05), Q(edge.c.X - 0.05, edge.c.Y - 0.02, edge.c.Z - 0.06)
		local cm = Q(edge.c.X - 0.05, TAIL_Y - 0.34, P.ZTAIL - P.LEANT * 0.34 - 0.42) -- the back wall's mid line at the corner (wallMid below)
		flatTri(well, Q(xsB, YF, zbF), kq, cm, V3(-s * 0.5, 0.3, -1), TONE)
		flatTri(well, kq, cq, cm, V3(-s * 0.5, -0.3, -1), TONE)
		flatTri(well, Q(xsF, YF, zf), Q(xsB, YF, zbF), kq, V3(-s, 0.2, 0), TONE)
	end
	-- the wall behind the lamp: from the tail's top edge in under the shelf to just in front of the lamp and the panel (YQ, a hand's width inside them), then down to
	-- the floor's back edge (the deep part's between the rods, the shelf's elsewhere). (Straight down from the edge to the floor, as the sixth had it, it ran through the
	-- lamp and the panel: in pure black that never showed, in a lit tone it drew a hairline through them.)
	local YQ = TAIL_Y - 0.34
	local zq = P.ZTAIL - P.LEANT * (TAIL_Y - YQ) - 0.42
	local function wallFoot(p)
		local fy = floorY(abs(p.X))
		return V3(p.X, fy, fy == YD and zbD or zbF)
	end
	local function wallMid(p) return V3(p.X, YQ, zq) end
	for _, e in ipairs(rears) do
		local a, b = e.A.p, e.B.p
		flatQuad(well, a, b, wallMid(b), wallMid(a), V3(0, -1, -0.5), TONE)
		local ka, kb = abs(a.X) < XT, abs(b.X) < XT
		if ka ~= kb then
			-- split exactly at the step
			local t = (XT - abs(a.X)) / (abs(b.X) - abs(a.X))
			local m = wallMid(a:Lerp(b, t))
			local mIn, mOut = V3(m.X, YD, zbD), V3(m.X, YF, zbF)
			flatQuad(well, wallMid(a), m, ka and mIn or mOut, wallFoot(a), V3(0, 0.2, -1), TONE)
			flatQuad(well, m, wallMid(b), wallFoot(b), kb and mIn or mOut, V3(0, 0.2, -1), TONE)
			-- the little triangle the step leaves in the back wall
			flatTri(well, m, mIn, mOut, V3(0, 0.2, -1), TONE)
		else
			flatQuad(well, wallMid(a), wallMid(b), wallFoot(b), wallFoot(a), V3(0, 0.2, -1), TONE)
		end
	end
	autoSmooth(well, 1, 30) -- (fourteenth version: the back wall under the arched edge is a curved strip)
	hole.colors = nil -- (Visuals draws it black)
	groups.WingBlade, groups.WingUnder, groups.WingWell, groups.WingHole = lid, under, well, hole
end

-- The car's lines (user: "door lines too thick", then "the car lines are way too thick", "no clipping"): soft ribbons in the panels' own meshes, a hair off the surface, dark along the middle and the paint's own shade at their edges.
-- The boxes laid on the body until now stood off it, showed a side of their own and dipped in and out of a curved panel. These follow the mesh (each corner is looked up on it, with its normal), take every paint (vertex colours
-- multiply Part.Color), cost no part and hardly a triangle (cutting them into the panels cost 1,800), and fade out with distance instead of flickering. The doors carry their half.
local LINE_W, LINE_DARK, LINE_OFF = 0.016, 0.45, 0.004
function Geometry.bakeLines(groups)
	local WHITE = Color3.new(1, 1, 1)
	for _, name in ipairs({ "Paint", "DoorPaintL", "DoorPaintR" }) do
		local g = groups[name]
		g.colors = {}
		for i = 1, #g.verts do g.colors[i] = WHITE end
	end
	local function grey(k) return Color3.new(k, k, k) end
	local function tri(g, a, b, c, n, ca, cb, cc)
		if (b.p - a.p):Cross(c.p - a.p):Dot(n) < 0 then
			b, c, cb, cc = c, b, cc, cb
		end
		local i = #g.verts
		for k, v in ipairs({ { a, ca }, { b, cb }, { c, cc } }) do
			g.verts[i + k] = v[1].p + v[1].n * LINE_OFF
			g.normals[i + k] = v[1].n
			g.colors[i + k] = v[2]
		end
		g.tris[#g.tris + 1] = { i + 1, i + 2, i + 3 }
	end
	-- the side skin the lines lie on, door and body: faces looking out, not the jambs, which look along the car
	local function skin(side)
		local list = {}
		for _, name in ipairs({ "Paint", side > 0 and "DoorPaintR" or "DoorPaintL" }) do
			local g = groups[name]
			for _, tr in ipairs(g.tris) do
				local a, b, c = g.verts[tr[1]], g.verts[tr[2]], g.verts[tr[3]]
				local n = (b - a):Cross(c - a)
				if a.X * side > 0 and max(a.Z, b.Z, c.Z) > DOOR.FRONT - 0.8 and min(a.Z, b.Z, c.Z) < DOOR.REAR_TOP + 0.2 and n.Magnitude > 1e-9 then
					local nn = g.normals[tr[1]] + g.normals[tr[2]] + g.normals[tr[3]]
					if nn.X * side + nn.Y * 0.9 > 0.2 * nn.Magnitude then
						list[#list + 1] = { a, b, c, g.normals[tr[1]], g.normals[tr[2]], g.normals[tr[3]] }
					end
				end
			end
		end
		return list
	end
	-- the point of the skin at (y, z), with its normal: the outermost face over it
	local function surface(list, y, z)
		local best, bestN = nil, nil
		for _, t in ipairs(list) do
			local a, b, c = t[1], t[2], t[3]
			local d = (b.Y - a.Y) * (c.Z - a.Z) - (c.Y - a.Y) * (b.Z - a.Z)
			if abs(d) > 1e-9 then
				local u = ((y - a.Y) * (c.Z - a.Z) - (c.Y - a.Y) * (z - a.Z)) / d
				local v = ((b.Y - a.Y) * (z - a.Z) - (y - a.Y) * (b.Z - a.Z)) / d
				if u >= -1e-4 and v >= -1e-4 and u + v <= 1 + 1e-4 then
					local x = a.X + (b.X - a.X) * u + (c.X - a.X) * v
					if not best or abs(x) > abs(best) then
						best = x
						bestN = (t[4] * (1 - u - v) + t[5] * u + t[6] * v)
					end
				end
			end
		end
		if not best then return nil end
		return V3(best, y, z), bestN.Unit
	end
	local function bottomY(z)
		local s = section(z)
		return max(s.yD, s.yE)
	end
	for _, side in ipairs({ 1, -1 }) do
		local list = skin(side)
		local door = groups[side > 0 and "DoorPaintR" or "DoorPaintL"]
		local paint = groups.Paint
		-- the line from (y0, z0) to (y1, z1): a station wherever it crosses an edge of the panels, the only places the surface can fold, so the ribbon lies exactly on it. Each has its centre, its normal and the way across the line
		local function stations(y0, z0, y1, z1)
			local dy, dz = y1 - y0, z1 - z0
			local len = sqrt(dy * dy + dz * dz)
			local function dist(p) return ((p.Y - y0) * dz - (p.Z - z0) * dy) / len end
			local function along(p) return ((p.Y - y0) * dy + (p.Z - z0) * dz) / (len * len) end
			local ts = { 0.002, 0.998 }
			for _, t in ipairs(list) do
				for k = 1, 3 do
					local pa, pb = t[k], t[k % 3 + 1]
					local da, db = dist(pa), dist(pb)
					if abs(da) < 1e-4 then
						ts[#ts + 1] = along(pa)
					elseif da * db < 0 then
						ts[#ts + 1] = along(pa:Lerp(pb, da / (da - db)))
					end
				end
			end
			table.sort(ts)
			local out, last = {}, -1
			for _, t in ipairs(ts) do
				if t >= 0.002 and t <= 0.998 and (t - last) * len > 0.03 then
					local p, n = surface(list, lerp(y0, y1, t), lerp(z0, z1, t))
					if p then
						out[#out + 1] = { p = p, n = n }
						last = t
					end
				end
			end
			for k, s in ipairs(out) do
				local along2 = out[min(k + 1, #out)].p - out[max(k - 1, 1)].p
				s.across = along2:Cross(s.n).Unit
				-- toward the rear of the car
				if s.across.Z < 0 then s.across = -s.across end
			end
			return out
		end
		local function halfStrip(g, st, sign)
			local c, e = grey(LINE_DARK), WHITE
			for k = 1, #st - 1 do
				local A, B = st[k], st[k + 1]
				local Ae, Be = { p = A.p + A.across * sign * LINE_W, n = A.n }, { p = B.p + B.across * sign * LINE_W, n = B.n }
				tri(g, A, B, Be, A.n, c, c, e)
				tri(g, A, Be, Ae, A.n, c, e, e)
			end
		end
		-- the door's front: from the paint's lower edge up to M, on the cut; then back over the shoulder to the window, on the door
		local yMf = section(DOOR.FRONT).yM
		local st = stations(bottomY(DOOR.FRONT), DOOR.FRONT, yMf, DOOR.FRONT)
		halfStrip(paint, st, -1)
		halfStrip(door, st, 1)
		st = stations(yMf, DOOR.FRONT, section(-2.77).yB, -2.77)
		halfStrip(door, st, -1)
		halfStrip(door, st, 1)
		-- its rear: leaning back up to M, then forward to where its glass ends, on the cut
		local yMr = section(DOOR.REAR_TOP).yM
		st = stations(bottomY(DOOR.REAR_BOTTOM), DOOR.REAR_BOTTOM, yMr, DOOR.REAR_TOP)
		halfStrip(door, st, -1)
		halfStrip(paint, st, 1)
		-- (stops just short of the window: run right into the belt's corner its last piece folded up into a light sliver at the glass; user, of the sixth: "theres still a gap in the window too, make sure no gaps")
		local yBg = section(P.ZBP0).yB
		st = stations(yMr, DOOR.REAR_TOP, lerp(yMr, yBg, 0.93), lerp(DOOR.REAR_TOP, P.ZBP0, 0.93))
		halfStrip(door, st, -1)
		halfStrip(paint, st, 1)
		-- the hood's shut line, along the hood's edge: its plane on one side, the fender's inner facet on the other
		local zs = { P.ZNOSE + 0.1, -6.9, -5.6, P.ZCOWL }
		local up = V3(0, 1, 0)
		for k = 1, #zs - 1 do
			local function at(z)
				local s0 = section(z)
				local c = V3(side * s0.xX1, s0.yX1, z)
				local out = V3(side * (s0.xF - s0.xX1), s0.yF - s0.yX1, 0)
				out = out.Magnitude > 1e-6 and out.Unit or V3(side, 0, 0)
				return { p = c, n = up, out = c + out * LINE_W, inn = c - V3(side * LINE_W, 0, 0) }
			end
			local A, B = at(zs[k]), at(zs[k + 1])
			local dark = grey(LINE_DARK)
			local Ao, Bo, Ai, Bi = { p = A.out, n = up }, { p = B.out, n = up }, { p = A.inn, n = up }, { p = B.inn, n = up }
			tri(paint, A, B, Bo, up, dark, dark, WHITE)
			tri(paint, A, Bo, Ao, up, dark, WHITE, WHITE)
			tri(paint, A, B, Bi, up, dark, dark, WHITE)
			tri(paint, A, Bi, Ai, up, dark, WHITE, WHITE)
		end
		-- (2026-11-05, user: "Dont have door handles": the thin dark slit that stood here, ahead of the door, read as a handle. Gone)
	end
	return 0
end

-- Surface queries for placing accessories exactly on the body ---------------------------

-- Right-half section points (hi-res sampling) and their band indices at z.
function Geometry.profile(z)
	return sectionPoints(section(z), RES.hi)
end

-- Height of the top chain (roof / hood / deck, window, ridge) at half-width |x| and z.
function Geometry.edgeY(x, z)
	local pts, ix = sectionPoints(section(z), RES.hi)
	local ax = abs(x)
	for j = 1, ix.iK - 1 do
		local a, b = pts[j], pts[j + 1]
		if ax <= b[1] and b[1] > a[1] then
			local t = (ax - a[1]) / max(1e-6, b[1] - a[1])
			return a[2] + (b[2] - a[2]) * clamp(t, 0, 1)
		end
	end
	return pts[ix.iK][2]
end

-- Half-width of the body side at height y (between the ridge and the sill) and z.
function Geometry.sideX(y, z)
	local s = section(z)
	return pointAtY(sidePolyline(s), clamp(y, s.ySill, s.yB))[1]
end

-- z of the nose (front = true) or tail face at (x, y).
function Geometry.endZ(x, y, front)
	local z = front and P.ZNOSE or P.ZTAIL
	return z + endWarp(x, y, z)
end

-- Outward unit normal of the nose / tail face at (x, y) (finite differences).
function Geometry.endNormal(x, y, front)
	local e = 0.05
	local dzdx = (Geometry.endZ(x + e, y, front) - Geometry.endZ(x - e, y, front)) / (2 * e)
	local dzdy = (Geometry.endZ(x, y + e, front) - Geometry.endZ(x, y - e, front)) / (2 * e)
	local n = V3(-dzdx, -dzdy, 1)
	if front then n = V3(dzdx, dzdy, -1) end
	return n.Unit
end

-- Cabin wall line: half-width and height of the side-window bottom edge at z.
function Geometry.glassEdge(z)
	local s = section(z)
	return s.xB, s.yB
end

Geometry.NOSE_Y = NOSE_Y
Geometry.REAR_PAINT_Y = REAR_PAINT_Y
return Geometry
