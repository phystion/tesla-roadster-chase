-- RoadsterGeometry: pure-Luau generator for the hero Roadster body shell.
-- No Instances are created here. build(res) returns triangle lists per material
-- group so Visuals can turn the same shape into EditableMesh MeshParts or into
-- exact WedgePart triangles (fallback).
-- Car faces -Z, wheels rest on y = 0, centred on x = 0 / z = 0. Units are studs.
--
-- Faceted body after claude-model/reference-front-hd.png: flat panels, crisp feature
-- lines, only the glass roof gently arced. Each half-section is a fixed chain of
-- feature points with one panel between neighbours:
--   C    centre line (hood plane / roof glass / deck plane)
--   ...  roof arc points (cabin only; on the flat plane elsewhere)
--   X1   cabin: roof-glass edge          (hood/deck: hidden, on the plane)
--   F    cabin: frame / side-window edge  (hood/deck: hidden, on the plane)
--   B    hood/deck: plane edge (valley crease); cabin: side-window bottom
--   K    ridge: front fender ridge rising above the hood, beltline ledge, haunch ridge
--   M    widest crease (rides over the arch lips as the fender flares); K..M leans inward
--   L    sill crease: the painted side bends under toward the sill
--   E    lower edge: sill line, or the wheel-arch circle inside the arches
-- Panels: roof glass (C..X1), body-colour frame strip (X1..F: A-pillar and roof rail),
-- side window (F..B, glass up to ZSW, body-colour C-pillar behind), inner ridge facet
-- (B..K), outer facet (K..M), lower side (M..L), sill bevel (L..E). All body-side panels are
-- paint (user: no black on the doors or sides); only the rear block below the light bar is
-- black. The tail is a straight, flat Kamm cut leaning forward toward the bottom (undercut
-- beneath the straight light bar).
-- Shading (2026-10-21 smoothing pass, user: "you can tell the model is a collection of
-- triangles ... make it smooth"): every panel is a smoothing region whose borders stay crisp
-- (canopy and window edges, the valley B, the shoulder / haunch ridge K, the widest crease M,
-- the sill crease, the nose and Kamm-tail edges with the light bars); inside a region the
-- vertex normals are angle-weighted averages across every edge folding less than CREASE_DEG
-- (smoothNormals). The hood, the deck and the roof glass are one region across the centre line,
-- and the C-pillar scoops run into the deck behind the glass tip. Strips that meet share their
-- edge points and a final pass splits any triangle with a vertex inside its edge (T-junctions
-- crack open as sparkling seams). The cabin sees the canopy frame, B-pillar and C-pillar from
-- inside through reversed copies in the Cabin group (the outer shell is single-sided).

local Geometry = {}

local V3 = Vector3.new
local sqrt, abs, max, min, clamp = math.sqrt, math.abs, math.max, math.min, math.clamp

local P = {
	ZNOSE = -8.0, ZTAIL = 7.85,       -- body ends at 7.85; the straight light-bar blade reaches 8.0
	ZF = -4.8, ZR = 5.0,              -- axles, wheelbase 9.8
	WX = 3.2, RW = 1.3, TW = 0.9,     -- wheel centre x, wheel radius (2.6 dia), tyre width
	TWR = 1.1,                        -- wider rear tyres (visual only; rear sheet)
	RA = 1.42, LEG = 0.14,            -- tight arch radius, near-vertical arch leg ramp
	XIN = 2.42,                       -- inner wheel-well wall
	ZCOWL = -3.6, ZRG = 4.1,          -- windshield base (cab-forward, over the front arch), rear glass base
	ZSW = 2.7,                        -- rear end of the side windows (body-colour C-pillar behind)
	ZTIP = 6.3,                       -- the glass canopy's pointed tip on the rear deck (top reference)
	ZBP0 = 0.3, ZBP1 = 0.44,          -- thin dark B-pillar dividing the side window
	ZVENT = -4.8,                     -- dark recessed vent panel on the hood from here to the windshield
	-- cabin floor top (0.95 until 2026-10-21; lowered 0.2 with the seats so the more upright
	-- occupants sit lower in the cabin, user: "it needs to be a little lower")
	FLOOR_IN = 0.75,
	ROOFCTL = 0.7,                    -- roof glass arc: flat top rounding gently to its edge
	FRAME = 0.12,                     -- width of the body-colour frame strip (A-pillar / roof rail)
	DECKFADE = 2.6,                   -- deck facets flatten over this many studs before the straight tail edge
	-- Nose: near-square plan corners (crisp vertical corner edges) and a recessed lower face.
	-- Tail: straight in plan, leaning forward toward the bottom.
	WARPN = 0.1, LEANN = 0.2, WARPPOWN = 4, WARPLN = 1.2,
	LEANT = 0.34, WARPLT = 2.4,
	-- Rear (2026-10-20 rear sheet): a sharp crease climbs from the top of the rear wheel arch
	-- diagonally back to the end of the light bar (CREASE_TAIL_Y at the tail corner); below it
	-- the rear quarter is black. The silver tail panel is a trapezoid: full width under the
	-- light bar, DIFF_X half-wide at the top edge of the black diffuser.
	CREASE_TAIL_Y = 2.98, DIFF_X = 2.45,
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

-- Feature lines as functions of z (right half; the left side mirrors).
local C = {}
-- Hood: one flat plane rising straight from the leading edge to the windshield base.
local NOSE_Y, COWL_Y = 1.45, 3.05
C.hoodY = function(z) return lerp(NOSE_Y, COWL_Y, clamp((z - P.ZNOSE) / (P.ZCOWL - P.ZNOSE), 0, 1)) end
-- Shoulder ridge K: from the nose corner up over the front fender (the hood sits in a valley
-- between the ridges), then just under the side-window bottom as a narrow beltline ledge,
-- rising to the rear haunch.
C.yK = curve({ {-8.0, 1.45}, {-7.0, 2.12}, {-6.0, 2.58}, {-4.8, 2.9}, {-3.6, 3.0}, {-2.5, 3.0},
	{-1.0, 3.01}, {0.0, 3.02}, {1.5, 3.06}, {2.7, 3.12}, {3.5, 3.21}, {5.0, 3.36}, {6.0, 3.36},
	{7.0, 3.27}, {7.85, 3.2} })
-- M: the body's widest crease (wraps the arch lips as the fender flares). The upper side
-- facet K..M leans inward above it (tumblehome); K sits `inset` inside M.
-- Behind the rear haunch the body stays nearly full width to a wide, squared-off tail.
C.xM = curve({ {-8.0, 3.22}, {-7.3, 3.45}, {-6.3, 3.66}, {-4.8, 3.78}, {-3.3, 3.7}, {-2.0, 3.62},
	{0.0, 3.6}, {2.0, 3.66}, {3.5, 3.78}, {5.0, 3.86}, {6.5, 3.84}, {7.3, 3.8}, {7.85, 3.74} })
C.inset = curve({ {-8.0, 0.04}, {-7.0, 0.1}, {-6.0, 0.2}, {-4.8, 0.26}, {-3.6, 0.3}, {-2.0, 0.3},
	{0.0, 0.3}, {2.0, 0.3}, {3.5, 0.29}, {5.0, 0.27}, {6.5, 0.22}, {7.4, 0.19}, {7.85, 0.18} })
C.xK = function(z) return C.xM(z) - C.inset(z) end
-- B: hood edge (converging from the nose corners toward the windshield), side-window bottom
-- in the cabin, deck edge behind. Near the arches it stays inside the wheel wells.
C.xB = curve({ {-8.0, 2.95}, {-6.3, 2.9}, {-4.8, 2.87}, {-3.6, 2.85}, {-3.1, 2.98},
	{-2.5, 3.08}, {-1.5, 3.14}, {0.0, 3.16}, {1.5, 3.16}, {2.7, 3.1}, {3.5, 2.98}, {4.1, 2.76},
	{5.5, 2.74}, {7.85, 2.78} })
-- Hood edge sits slightly above the hood centre (shallow valley); deck the same.
C.valley = curve({ {-8.0, 0.0}, {-6.5, 0.08}, {-4.8, 0.1}, {-4.2, 0.06}, {-3.6, 0.0} })
-- Cabin: side-window bottom (beltline), rising gently toward the rear.
C.yBcabin = curve({ {-3.6, COWL_Y}, {-3.1, 3.06}, {-2.0, 3.07}, {0.0, 3.08}, {2.0, 3.13}, {3.0, 3.2},
	{4.1, 3.38} })
-- Roof glass: one long raked windshield/roof sheet peaking above the seats; X1 is the
-- half-width of the glass sheet.
C.roofY = curve({ {-3.6, COWL_Y}, {-3.0, 3.36}, {-2.4, 3.6}, {-1.8, 3.78}, {-1.2, 3.9}, {-0.5, 3.97},
	{0.3, 4.01}, {1.0, 4.02}, {1.7, 4.0}, {2.4, 3.92}, {3.0, 3.8}, {3.6, 3.62}, {4.1, 3.43}, {4.6, 3.39},
	{5.2, 3.355}, {5.8, 3.31}, {6.3, 3.285} })
-- (2026-10-21 top reference, user: "match the car window see how it is longer and goes in"):
-- the canopy narrows steadily from the windshield base back over the roof and the rear deck
-- into a pointed tip at ZTIP (an arrowhead / teardrop in plan), never parallel-sided.
-- (2026-10-21 later, user: "top sides needs to be a little sharper in the back see the top
-- roof", side-jet-reference.png): straighter edges toward the back, closing to a sharp point.
C.xX1 = curve({ {-3.6, 2.62}, {-3.0, 2.66}, {-2.0, 2.62}, {-1.0, 2.55}, {0.0, 2.47}, {1.0, 2.39},
	{2.0, 2.3}, {2.7, 2.16}, {3.5, 1.8}, {4.1, 1.48}, {4.8, 1.07}, {5.5, 0.65}, {6.0, 0.35}, {6.3, 0.14} })
-- Deck plane centre (valley between the haunch ridges), descending to the tail edge.
C.deckY = curve({ {4.1, 3.4}, {5.0, 3.35}, {6.0, 3.29}, {7.0, 3.24}, {7.85, 3.2} })
-- Behind the side windows the panel between the glass frame and the haunch ridge K is scooped
-- (top reference, user: "theres some concaving going on"): its crease B runs down into a valley
-- below both the glass edge and the haunch, fading out toward the straight tail edge.
C.yValley = curve({ {2.7, 3.18}, {3.3, 3.17}, {4.1, 3.12}, {5.0, 3.1}, {6.0, 3.1}, {7.0, 3.14}, {7.85, 3.2} })
C.xValley = curve({ {2.7, 3.1}, {3.3, 2.95}, {4.1, 2.76}, {5.0, 2.6}, {6.0, 2.55}, {7.0, 2.62}, {7.85, 2.78} })
C.yMbody = curve({ {-8.0, 1.25}, {-7.0, 1.62}, {-6.0, 1.95}, {-4.8, 2.2}, {-3.0, 2.32}, {0.0, 2.38},
	{3.0, 2.48}, {5.0, 2.55}, {6.6, 2.58}, {7.3, 2.6}, {7.85, 2.62} })
C.xSill = curve({ {-8.0, 2.95}, {-7.0, 3.15}, {-4.8, 3.35}, {-3.0, 3.22}, {0.0, 3.18}, {3.0, 3.22},
	{5.0, 3.4}, {7.0, 3.42}, {7.85, 3.4} })
C.ySill = curve({ {-8.0, 0.68}, {-6.5, 0.54}, {-4.0, 0.44}, {0.0, 0.42}, {4.0, 0.45}, {6.5, 0.52}, {7.85, 0.6} })
-- Sill crease: a narrow painted bevel just above the sill line.
C.yL = function(z) return C.ySill(z) + 0.22 end
-- Tail face (2026-10-20 reference sheet): body colour from the deck edge down to
-- REAR_PAINT_Y (Visuals lays the black light-bar band, the red bar, a satin strip and the
-- plate recess on it), black valance / diffuser with the four round outlets below.
local REAR_PAINT_Y = 1.6
local REAR_BLACK_Y = REAR_PAINT_Y - 0.02
Geometry.curves = C
-- Doors (2026-10-21): the shut lines Visuals draws, which also cut the doors out of the shell.
-- Painted panel from FRONT back to a rear edge leaning from (door bottom, REAR_BOTTOM) up to
-- (ridge K, REAR_TOP), from ABOVE_SILL over the sill crease up to the window bottom; the side
-- window (cowl to the B-pillar) and the cabin wall behind the panel go with it. A gull-wing door
-- also takes its half of the roof glass and the roof rail from GULL_FRONT to the B-pillar.
local DOOR = { FRONT = -2.95, REAR_BOTTOM = 2.3, REAR_TOP = 2.62, ABOVE_SILL = 0.16, GULL_FRONT = -2.0 }
Geometry.DOOR = DOOR

local function nearestAxle(z)
	local dF, dR = z - P.ZF, z - P.ZR
	if abs(dF) < abs(dR) then return dF, P.ZF end
	return dR, P.ZR
end

-- Lower edge of the side panel: arch circle, steep leg ramp, or sill line.
-- mode "sill"/"arch" pins one side of a vertical leg (low-resolution build).
local function lowerEdge(z, mode)
	local dz = nearestAxle(z)
	local a = abs(dz)
	local sill = C.ySill(z)
	if mode == "sill" then return sill end
	if a <= P.RA + 1e-6 then return P.YA + sqrt(max(0, P.RA * P.RA - dz * dz)) end
	if mode == "arch" then return P.YA end
	if a < P.RA + P.LEG then
		local t = (a - P.RA) / P.LEG
		t = t * t * (3 - 2 * t)
		return P.YA + (sill - P.YA) * t
	end
	return sill
end
Geometry.lowerEdge = lowerEdge

-- Height of the widest crease M: the body line, lifted onto the arch lip where the lip
-- rises above it, so the flare crease rides over each wheel and runs on fore and aft.
local function maxWidthY(z, yK)
	local y = C.yMbody(z)
	local dz = nearestAxle(z)
	if abs(dz) <= P.RA then
		y = max(y, P.YA + sqrt(max(0, P.RA * P.RA - dz * dz)) - 0.02)
	end
	if z > P.ZR then
		-- rear crease: from the top of the rear arch straight back up to the light bar's end
		local t = clamp((z - P.ZR) / (P.ZTAIL - P.ZR), 0, 1)
		y = max(y, lerp(P.YA + P.RA - 0.02, P.CREASE_TAIL_Y, t))
	end
	return min(y, yK - 0.08)
end

-- 1 on the faceted deck, fading to 0 at the straight tail edge.
local function deckFacet(z)
	local t = clamp((P.ZTAIL - z) / P.DECKFADE, 0, 1)
	return t * t * (3 - 2 * t)
end

local function section(z, mode)
	local s = { z = z, mode = mode }
	s.xK, s.xB = C.xK(z), C.xB(z)
	s.yK = C.yK(z)
	if z <= P.ZCOWL + 1e-6 then
		s.region = "hood"
		s.yC = C.hoodY(z)
		s.yB = s.yC + C.valley(z)
		-- hidden plane points line up with the cabin's X1 / F at the cowl
		s.xX1 = min(C.xX1(P.ZCOWL), s.xB - 0.2)
		s.xF = min(s.xX1 + P.FRAME, s.xB - 0.05)
	elseif z >= P.ZTIP - 1e-6 then
		-- the rear deck behind the glass tip: body colour from the centre line down into the
		-- scoop's valley B, fading flat toward the straight tail edge
		s.region = "deck"
		local f = deckFacet(z)
		s.yC = C.deckY(z)
		s.xB = C.xValley(z)
		s.yB = s.yC + (C.yValley(z) - s.yC) * f
		s.yK = s.yC + (s.yK - s.yC) * f
		s.xX1 = min(C.xX1(P.ZTIP), s.xB - 0.2)
		s.xF = min(s.xX1 + P.FRAME, s.xB - 0.05)
	else
		-- glass canopy: windshield, roof and rear glass in one sheet, tapering back to the tip
		s.region = "glass"
		s.yC = C.roofY(z)
		if z > P.ZSW then
			-- behind the side windows: the scooped panel from the glass frame down to the valley
			local f = deckFacet(z)
			local base = C.deckY(max(z, P.ZRG))
			s.xB = C.xValley(z)
			s.yB = base + (C.yValley(z) - base) * f
			if z > P.ZRG then
				s.yK = base + (s.yK - base) * f
			end
		else
			s.yB = C.yBcabin(z)
		end
		s.xX1 = C.xX1(z)
		s.xF = s.xX1 + P.FRAME
		-- roof-glass edge sits a little below the crown; the frame strip steps down from it.
		-- Toward the back the edge sharpens (sharp = 0 at the side windows' end, 1 from the
		-- cabin's rear wall): flatter glass, and the frame strip rises into a crisp lip that
		-- drops straight into the scoop.
		local open = max(0, s.yC - s.yB)
		local sharp = clamp((z - P.ZSW) / (P.ZRG - P.ZSW), 0, 1)
		s.roofCtl = lerp(P.ROOFCTL, 0.9, sharp)
		s.yX1 = s.yC - lerp(min(0.12, open * 0.2), min(0.03, open * 0.1), sharp)
		s.yF = lerp(s.yX1 - min(0.05, open * 0.08), s.yX1 + 0.02, sharp)
	end
	if s.region ~= "glass" then
		-- hidden plane points on the line from the centre to the plane edge B
		local function onPlane(x) return s.yC + (s.yB - s.yC) * clamp(x / s.xB, 0, 1) end
		s.yX1, s.yF = onPlane(s.xX1), onPlane(s.xF)
	end
	s.xM, s.xSill, s.ySill, s.yL = C.xM(z), C.xSill(z), C.ySill(z), C.yL(z)
	s.yE = lowerEdge(z, mode)
	s.yM = maxWidthY(z, s.yK)
	return s
end
Geometry.section = section

-- Side polyline K -> M -> L -> sill bottom, and the point on it at height y.
local function sidePolyline(s)
	local yL = min(s.yL, s.yM - 0.05)
	local xL = s.xM - 0.06 - 0.12 * clamp((s.yM - yL) / 1.5, 0, 1)
	return { { s.xK, s.yK }, { s.xM, s.yM }, { xL, yL }, { s.xSill, s.ySill } }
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

-- Nose: slight plan rounding of the corners plus recessed lower face. Tail: straight cut
-- leaning forward toward the bottom. Both decay away from the ends.
local YTT = C.deckY(P.ZTAIL)
local XREFN = C.xK(P.ZNOSE)
local function endWarp(x, y, z)
	local dz = 0
	local tn = (z - P.ZNOSE) / P.WARPLN
	if tn < 1 then
		local w = (1 - max(0, tn)) ^ 2
		dz += (P.WARPN * (abs(x) / XREFN) ^ P.WARPPOWN + P.LEANN * max(0, NOSE_Y - y)) * w
	end
	local tt = (P.ZTAIL - z) / P.WARPLT
	if tt < 1 then
		local w = (1 - max(0, tt)) ^ 2
		dz -= P.LEANT * max(0, YTT - y) * w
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
		-- hood / deck: points on the flat plane from the centre line to its edge B
		for j = 0, nA do
			local x = s.xX1 * j / nA
			pts[#pts + 1] = { x, s.yC + (s.yB - s.yC) * clamp(x / s.xB, 0, 1) }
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
	pts[#pts + 1] = pointAtY(poly, max(poly[2][2], yE))
	-- D: the door's bottom edge on the lower side facet (a row everywhere, coplanar elsewhere)
	pts[#pts + 1] = pointAtY(poly, max(min(s.yL + DOOR.ABOVE_SILL, poly[2][2]), yE))
	local iD = #pts
	pts[#pts + 1] = pointAtY(poly, max(poly[3][2], yE))
	local iL = #pts
	pts[#pts + 1] = pointAtY(poly, yE)
	return pts, { iX1 = iX1, iF = iF, iB = iB, iK = iK, iD = iD, iL = iL, iE = #pts }
end

local RES = {
	-- hi: the EditableMesh body (nArc 6 since the smoothing pass: a rounder canopy cross-section)
	hi = { nArc = 6, capCols = 6, archSteps = 15, ramps = true, tubSegs = 3 },
	lo = { nArc = 1, capCols = 2, archSteps = 0, ramps = false, tubSegs = 1 },
}

local function sectionList(res)
	local list = {}
	local function add(z, mode, breakAfter) list[#list + 1] = { z = z, mode = mode, breakAfter = breakAfter } end
	if res.ramps then
		for _, z in ipairs({ -8.0, -7.8, -7.5, -7.1, -6.7 }) do add(z) end
		for _, axle in ipairs({ P.ZF, P.ZR }) do
			add(axle - P.RA - P.LEG)
			for k = 0, res.archSteps do add(axle - P.RA * math.cos(k / res.archSteps * math.pi)) end
			add(axle + P.RA + P.LEG)
		end
		for _, z in ipairs({ P.ZVENT, P.ZCOWL, -3.1, -2.75, -2.4, -2.0, -1.6, -1.2, -0.8, -0.4, -0.04, P.ZBP0,
			P.ZBP1, 0.8, 1.22, 1.64, 2.06, 2.4, P.ZSW, 3.24, P.ZRG, P.ZTIP, 6.84, 7.12, 7.4, 7.64, P.ZTAIL,
			DOOR.FRONT, DOOR.REAR_BOTTOM, DOOR.REAR_TOP }) do add(z) end
	else
		for _, z in ipairs({ -8.0, -7.1, P.ZVENT, P.ZCOWL, -2.3, -1.0, 1.0, P.ZSW, 7.2, P.ZTAIL }) do add(z) end
		for _, axle in ipairs({ P.ZF, P.ZR }) do
			add(axle - P.RA, "sill", true)
			add(axle - P.RA, "arch")
			-- the rear glass base (ZRG) already samples the front part of the rear arch
			if axle == P.ZF then add(axle - 0.62 * P.RA) end
			add(axle)
			add(axle + 0.62 * P.RA)
			add(axle + P.RA, "arch", true)
			add(axle + P.RA, "sill")
		end
		add(P.ZRG)
		add(P.ZTIP)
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
		elseif res.ramps and abs(item.z - P.ZTIP) > 1e-4 and abs(item.z - P.ZTIP) < 0.02 then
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
}
local function vkey(ns, side, i, j) return ns * 10000000 + side * 1000000 + i * 1000 + j end

-- Smoothing regions of the lofted panels: normals only average between faces of one region, so
-- region borders are the crisp feature lines. Both halves of the hood, the deck and the roof
-- glass share one (no crease down the centre line); the C-pillar scoops join the deck's, so a
-- scoop runs on into the deck behind the glass tip without a line across it.
local function regionOf(ns, side)
	if ns == NS.CPILLAR then return NS.DECK * 10 end
	if ns == NS.HOOD or ns == NS.DECK or ns == NS.ROOF then return ns * 10 end
	return ns * 10 + (side < 0 and 2 or 1)
end

-- Faces of one region meeting at an edge that folds more than this stay crisp there.
local CREASE_DEG = 40
local CREASE_COS = math.cos(math.rad(CREASE_DEG))

-- Position key (numeric, 0.001-stud grid; the car fits in +-32 studs): welds equal positions.
local floor = math.floor
local function posKeyOf(p)
	return ((floor(p.X * 1000 + 0.5) + 32768) * 65536 + (floor(p.Y * 1000 + 0.5) + 32768)) * 65536
		+ (floor(p.Z * 1000 + 0.5) + 32768)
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
local acos = math.acos
local function smoothNormals(groups)
	-- flat arrays; corner c = 3 * (face - 1) + k
	local fN, fRegion, fGroup, fT = {}, {}, {}, {}
	local cKey, cW, cNormal, cComp = {}, {}, {}, {}
	local byPos = {}
	local nf = 0
	for _, g in pairs(groups) do
		local verts, regions = g.verts, g.regions
		for t, tr in ipairs(g.tris) do
			nf += 1
			local p1, p2, p3 = verts[tr[1]], verts[tr[2]], verts[tr[3]]
			local n = (p2 - p1):Cross(p3 - p1)
			fN[nf] = n.Magnitude > 1e-12 and n.Unit or Vector3.yAxis
			fRegion[nf] = regions and regions[t] or 0
			fGroup[nf], fT[nf] = g, t
			local base = 3 * (nf - 1)
			for k = 1, 3 do
				local a, b, c
				if k == 1 then a, b, c = p1, p2, p3 elseif k == 2 then a, b, c = p2, p3, p1 else a, b, c = p3, p1, p2 end
				local e1, e2 = b - a, c - a
				local m = e1.Magnitude * e2.Magnitude
				local ci = base + k
				cW[ci] = m > 1e-12 and acos(clamp(e1:Dot(e2) / m, -1, 1)) or 0
				local key = posKeyOf(a)
				cKey[ci] = key
				local at = byPos[key]
				if not at then
					at = {}
					byPos[key] = at
				end
				at[#at + 1] = ci
			end
		end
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
			-- the face's other two corners: joined only across a shared edge (a second common position)
			local o1, o2 = cKey[bi + ki % 3 + 1], cKey[bi + (ki + 1) % 3 + 1]
			for j = i + 1, m do
				local cj = at[j]
				local fj = (cj - 1) // 3 + 1
				if fRegion[fj] == ri and ni:Dot(fN[fj]) >= CREASE_COS then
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
		local sums, ids = {}, {}
		for i = 1, m do
			local r = i
			while parent[r] ~= r do r = parent[r] end
			parent[i] = r
			local ci = at[i]
			sums[r] = (sums[r] or Vector3.zero) + fN[(ci - 1) // 3 + 1] * cW[ci]
			if not ids[r] then
				nextComp += 1
				ids[r] = nextComp
			end
		end
		for i = 1, m do
			local ci, r = at[i], parent[i]
			local s = sums[r]
			cNormal[ci] = s.Magnitude > 1e-9 and s.Unit or fN[(ci - 1) // 3 + 1]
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
	local groups = {
		Paint = newGroup(), Trim = newGroup(), Glass = newGroup(), Liner = newGroup(), Cabin = newGroup(),
		-- the canopy's part over the rear deck (behind the cabin's rear wall): the same dark glass,
		-- opaque, since there is no cabin under it to see into
		GlassDeck = newGroup(),
	}
	local boxes = {}
	local secs = sectionList(res)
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
			curRegion = regionOf(ns, side)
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
			if zm < P.ZCOWL or zm > P.ZTIP then
				-- flat hood / deck plane from the centre line to its edge B; the rear half of the
				-- hood is a dark vent panel. hi: a strip between every pair of plane points, the same
				-- edge points the canopy and the end caps have where they meet it (no T-junctions)
				local g = (zm > P.ZVENT and zm < P.ZCOWL) and groups.Trim or groups.Paint
				local ns = zm < P.ZCOWL and NS.HOOD or NS.DECK
				if res.ramps then
					for j = 1, ix.iB - 1 do spans[#spans + 1] = { j, j + 1, g, ns, true } end
				else
					spans[#spans + 1] = { 1, ix.iB, g, ns, false }
				end
			else
				local roof = zm > P.ZRG and groups.GlassDeck or groups.Glass
				-- the cabin side of the frame and pillars (hi; up to the cabin's rear wall)
				local inner = res.ramps and zm < P.ZRG and groups.Cabin or nil
				for j = 1, ix.iX1 - 1 do spans[#spans + 1] = { j, j + 1, roof, NS.ROOF, true } end
				-- body-colour frame strip (A-pillar and roof rail) between the roof sheet and the
				-- side windows, so they read as separate framed windows
				spans[#spans + 1] = { ix.iX1, ix.iF, groups.Paint, NS.FRAME, false, inner }
				if zm > P.ZBP0 and zm < P.ZBP1 then
					spans[#spans + 1] = { ix.iF, ix.iB, groups.Trim, NS.BPILLAR, false, inner } -- thin dark B-pillar
				elseif zm < P.ZSW then
					spans[#spans + 1] = { ix.iF, ix.iB, groups.Glass, NS.WINDOW, false }
				else
					spans[#spans + 1] = { ix.iF, ix.iB, groups.Paint, NS.CPILLAR, false, inner }
				end
			end
			spans[#spans + 1] = { ix.iB, ix.iK, groups.Paint, NS.RIDGE_IN, false }
			spans[#spans + 1] = { ix.iK, ix.iK + 1, groups.Paint, NS.UPPER, false }
			-- behind the top of the rear arch everything below the crease M is the black rear
			-- quarter (user: rear valance black; ahead of the rear wheels the sides stay paint)
			local lower = zm > P.ZR and groups.Trim or groups.Paint
			spans[#spans + 1] = { ix.iK + 1, ix.iD, lower, NS.LOWER, false }
			spans[#spans + 1] = { ix.iD, ix.iL, lower, NS.LOWER, false }
			spans[#spans + 1] = { ix.iL, ix.iE, lower, NS.ROCKER, false }
			for _, sp in ipairs(spans) do
				emitQuadStrip(sp[3], sp[4], sp[5], i, sp[1], sp[2], sp[6])
			end
		end
	end

	-- 2. End caps: zipper from the top chain to a grid that spans the face row by row.
	-- Separate smoothing groups, so the nose and the Kamm tail edges stay crisp.
	local function cap(idx, front, nsBase)
		local D = data[idx]
		local s = D.s
		local ix = D.ix
		local hint = front and V3(0, 0, -1) or V3(0, 0, 1)
		local blackBelow = front and (NOSE_Y - 0.12) or REAR_BLACK_Y
		local function at(x, y) return V3(x, y, s.z + endWarp(x, y, s.z)) end
		local paint, trim = groups.Paint, groups.Trim
		curRegion = 100 + nsBase
		-- top chain = the loft's top edge; on the hood / deck plane that is centre -> B -> K in the
		-- lo build (whose plane is one strip per half), every plane point in hi (a strip each)
		local chain = {}
		local onPlane = s.region ~= "glass"
		local function use(j) return res.ramps or not onPlane or j == 1 or j >= ix.iB end
		for j = ix.iK, 2, -1 do if use(j) then chain[#chain + 1] = { -D.pts[j][1], D.pts[j][2] } end end
		for j = 1, ix.iK do if use(j) then chain[#chain + 1] = { D.pts[j][1], D.pts[j][2] } end end
		local ncol = res.capCols
		-- Column positions (-1..1 of each row's half-width). Where the whole top chain lies at the
		-- first row's height (both ends of this car: the razor nose tip and the flat tail top),
		-- that row IS the loft's edge: it takes the chain's own points, so the face and the loft
		-- meet vertex to vertex (no zipper slivers, no T-junctions along the edge).
		local flat = res.ramps
		local yTop, xTop = D.pts[ix.iK][2], D.pts[ix.iK][1]
		for _, c in ipairs(chain) do
			if abs(c[2] - yTop) > 1e-3 then flat = false end
		end
		local fr = {}
		if flat then
			for k, c in ipairs(chain) do fr[k] = c[1] / xTop end
		else
			for c = 0, ncol do fr[c + 1] = -1 + 2 * c / ncol end
		end
		local rows = {}
		local rowAt = {} -- {xr, yr} per row
		for k = ix.iK, ix.iE do
			rowAt[#rowAt + 1] = { D.pts[k][1], D.pts[k][2] }
		end
		if not front then
			-- an extra grid row where the body colour ends and the black valance begins
			for r = 1, #rowAt - 1 do
				local a, b = rowAt[r], rowAt[r + 1]
				if a[2] > REAR_PAINT_Y + 0.02 and b[2] < REAR_PAINT_Y - 0.02 then
					local t = (a[2] - REAR_PAINT_Y) / (a[2] - b[2])
					table.insert(rowAt, r + 1, { a[1] + (b[1] - a[1]) * t, REAR_PAINT_Y })
					break
				end
			end
		end
		-- Tail: an outer black corner column each side (zero width above the crease end), so the
		-- silver panel is a trapezoid: full width under the light bar, DIFF_X half-wide where the
		-- black diffuser begins (REAR_PAINT_Y); the black rear quarters wrap onto the face.
		local function silverX(xr, yr)
			if yr >= P.CREASE_TAIL_Y - 1e-4 then return xr end
			local t = clamp((yr - REAR_PAINT_Y) / (P.CREASE_TAIL_Y - REAR_PAINT_Y), 0, 1)
			return min(xr, lerp(P.DIFF_X, xr, t))
		end
		for _, rr in ipairs(rowAt) do
			local xr, yr = rr[1], rr[2]
			local row = {}
			if front then
				for c, u in ipairs(fr) do row[c] = { u * xr, yr } end
			else
				local xs = silverX(xr, yr)
				row[1] = { -xr, yr }
				for c, u in ipairs(fr) do row[c + 1] = { u * xs, yr } end
				row[#fr + 2] = { xr, yr }
			end
			rows[#rows + 1] = row
		end
		local function cv(g, key, xy) return vert(g, key, at(xy[1], xy[2])) end
		local A, Bv = chain, rows[1]
		local ia, ib = 1, 1
		local kA = function(i) return nsBase * 10000000 + 900000 + i end
		local kB = function(i) return nsBase * 10000000 + 100 + i end -- same keys as grid row 1
		while not flat and (ia < #A or ib < #Bv) do
			if ia < #A and (ib == #Bv or A[ia + 1][1] <= Bv[ib + 1][1]) then
				triH(paint, cv(paint, kA(ia), A[ia]), cv(paint, kA(ia + 1), A[ia + 1]), cv(paint, kB(ib), Bv[ib]), hint)
				ia += 1
			else
				triH(paint, cv(paint, kA(ia), A[ia]), cv(paint, kB(ib + 1), Bv[ib + 1]), cv(paint, kB(ib), Bv[ib]), hint)
				ib += 1
			end
		end
		local cols = #rows[1] - 1
		for r = 1, #rows - 1 do
			local below = rows[r + 1][1][2] < blackBelow - 1e-4
			for c = 1, cols do
				local isTrim = below or (not front and (c == 1 or c == cols))
				local g = isTrim and trim or paint
				local k1 = nsBase * 10000000 + (isTrim and 500000 or 0) + r * 100 + c
				local k2 = nsBase * 10000000 + (isTrim and 500000 or 0) + (r + 1) * 100 + c
				local a = cv(g, k1, rows[r][c])
				local b = cv(g, k1 + 1, rows[r][c + 1])
				local cc = cv(g, k2 + 1, rows[r + 1][c + 1])
				local d = cv(g, k2, rows[r + 1][c])
				quadH(g, a, b, cc, d, hint)
			end
		end
		curRegion = nil
	end
	cap(1, true, 11)
	cap(#data, false, 12)

	-- 3. Wheel-arch liner tunnels (lip -> inner wall); the lip stays a crisp edge. Where the
	-- hood sits low over the front arch, the inner end ducks under the hood surface.
	local function innerY(D)
		local y = D.w[D.ix.iE].Y
		local s = D.s
		if s.region == "hood" then
			y = min(y, s.yC + (s.yB - s.yC) * clamp(P.XIN / s.xB, 0, 1) - 0.06)
		end
		return y
	end
	for ai, axle in ipairs({ P.ZF, P.ZR }) do
		local idx = {}
		for i, D in ipairs(data) do
			local a = abs(D.s.z - axle)
			if a <= P.RA + P.LEG + 1e-4 and D.s.mode ~= "sill" then idx[#idx + 1] = i end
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
				for _, zl in ipairs({ axle - P.RA, axle + P.RA }) do
					local s0 = section(zl, "sill")
					local xo = pointAtY(sidePolyline(s0), (P.YA + s0.ySill) / 2)[1] - 0.03
					boxes[#boxes + 1] = { name = "WheelWellLeg", group = "Liner",
						cf = CFrame.new(side * (P.XIN + xo) / 2, (P.YA + s0.ySill) / 2, zl),
						size = V3(xo - P.XIN, P.YA - s0.ySill, 0.06) }
				end
			end
		end
	end

	-- 4. Cabin tub walls under the side-window bottom edge, facing into the cabin.
	-- The wall's half-section {x, y} from the window bottom B down to the cabin floor.
	local function tubProfile(D)
		local xB, yB = D.pts[D.ix.iB][1], D.pts[D.ix.iB][2]
		-- over the wheel arches the wall stays inside the wheel wells
		local dz = nearestAxle(D.s.z)
		local cap = abs(dz) < P.RA + P.LEG + 0.05 and P.XIN - 0.02 or math.huge
		if res.tubSegs >= 3 then
			return {
				{ xB, yB }, { xB - 0.2, yB - 0.03 }, { min(xB - 0.3, cap), yB - 0.24 }, { min(xB - 0.36, cap), P.FLOOR_IN },
			}
		end
		return { { xB, yB }, { min(xB - 0.34, cap), P.FLOOR_IN } }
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

	-- 5. Flat underbody plates and cabin boxes (Parts in both build paths).
	do
		local zA, zB = P.ZF + P.RA + P.LEG, P.ZR - P.RA - P.LEG
		local function plate(name, x0, x1, z0, z1, y)
			boxes[#boxes + 1] = { name = name, group = "Trim",
				cf = CFrame.new((x0 + x1) / 2, y - 0.03, (z0 + z1) / 2), size = V3(x1 - x0, 0.06, z1 - z0) }
		end
		plate("Underbody", -P.XIN - 0.04, P.XIN + 0.04, -7.5, 6.8, 0.46)
		for _, side in ipairs({ 1, -1 }) do
			local xo = 3.15
			local x0, x1 = side > 0 and P.XIN or -xo, side > 0 and xo or -P.XIN
			plate("SillFloor", x0, x1, zA, zB, 0.44)
			plate("NoseFloor", side > 0 and P.XIN or -2.9, side > 0 and 2.9 or -P.XIN, -7.4, P.ZF - P.RA - P.LEG, 0.54)
			plate("TailFloor", side > 0 and P.XIN or -2.9, side > 0 and 2.9 or -P.XIN, P.ZR + P.RA + P.LEG, 6.8, 0.54)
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
		local lowTop, upTop = sR.yB - 0.05, sR.yX1 - 0.05
		boxes[#boxes + 1] = { name = "RearBulkhead", group = "Cabin",
			cf = CFrame.new(0, (P.FLOOR_IN + lowTop) / 2, P.ZRG - 0.06), size = V3(2 * halfIn, lowTop - P.FLOOR_IN, 0.1) }
		boxes[#boxes + 1] = { name = "RearBulkhead", group = "Cabin",
			cf = CFrame.new(0, (lowTop + upTop) / 2, P.ZRG - 0.06), size = V3(2 * (sR.xX1 - 0.08), upTop - lowTop, 0.1) }
		-- (no parcel shelf since the 2026-10-21 interior sheet: two small rear seats sit there, 2+2)
	end

	curRegion = nil
	-- Seams vertex to vertex (hi), then the vertex normals of the whole shell (smoothNormals),
	-- carried into any group a vertex moves to, so the doors cut out below shade exactly like the
	-- closed shell did.
	local tjSplits = res.ramps and repairTJunctions(groups, false) or 0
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
		local Dfront, Drb, Drt = findData(DOOR.FRONT), findData(DOOR.REAR_BOTTOM), findData(DOOR.REAR_TOP)
		local y0 = Drb.pts[Drb.ix.iD][2]
		local y1 = Drt.pts[Drt.ix.iK][2]
		-- the rear edge: z of the shut line at height y (vertical at REAR_TOP above the ridge K)
		local function rearZ(y)
			return min(DOOR.REAR_TOP, DOOR.REAR_BOTTOM + (DOOR.REAR_TOP - DOOR.REAR_BOTTOM) * (y - y0) / (y1 - y0))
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
				local skin = tag.ns == NS.RIDGE_IN or tag.ns == NS.UPPER or (tag.ns == NS.LOWER and tag.ja == ix0.iK + 1)
				if skin then
					if within(tag, DOOR.FRONT, DOOR.REAR_BOTTOM) then return "DoorPaint" .. s end
					if within(tag, DOOR.REAR_BOTTOM, DOOR.REAR_TOP) then
						if tag.ns == NS.RIDGE_IN then return "DoorPaint" .. s end
						return "DoorPaint" .. s, true
					end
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
			local key = string.format("%.4f|%.4f|%.4f", p.X, p.Y, p.Z)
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
			jamb(side, { onSide(Dfront, ixf.iB), onSide(Dfront, ixf.iK), onSide(Dfront, ixf.iK + 1), onSide(Dfront, ixf.iD) },
				tubAt(Dfront, side), V3(0, 0, 1), 7)
			-- bottom: the D row from FRONT to REAR_BOTTOM; the body's sill top runs in to the cabin
			-- floor's edge, the door's bottom edge to the foot of its cabin wall
			local prev = nil
			for _, D in ipairs(data) do
				if D.s.mode == nil and D.s.z >= DOOR.FRONT - EPS and D.s.z <= DOOR.REAR_BOTTOM + EPS then
					local o = onSide(D, D.ix.iD)
					local tub = tubAt(D, side)
					local card = tub[#tub]
					local floor = V3(side * 2.3, P.FLOOR_IN, D.s.z)
					if prev and D.s.z - prev.z > EPS then
						quad(dest("Paint"), prev.o, o, floor, prev.floor, V3(0, 1, 0))
						quad(dest("DoorPaint" .. sfx(side)), prev.o, o, card, prev.card, V3(0, -1, 0))
					end
					prev = { z = D.s.z, o = o, card = card, floor = floor }
				end
			end
			-- rear: up the leaning edge from the door bottom to the ridge, over the ledge to B
			local outer = {}
			for m = 0, 6 do
				local y = y0 + (y1 - y0) * m / 6
				local z = rearZ(y)
				outer[#outer + 1] = V3(side * Geometry.sideX(y, z), y, z)
			end
			outer[#outer + 1] = onSide(Drt, Drt.ix.iB)
			local inner = {}
			local tub = tubAt(Drt, side)
			for k = #tub, 1, -1 do
				local p = tub[k]
				inner[#inner + 1] = V3(p.X, p.Y, rearZ(p.Y))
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
		local sC, sA = section(P.ZCOWL), section(DOOR.GULL_FRONT)
		doors.butterfly = { base = V3(sC.xB, sC.yB, P.ZCOWL), top = V3(sA.xF, sA.yF, DOOR.GULL_FRONT) }
		doors.gull = { y = C.roofY((DOOR.GULL_FRONT + P.ZBP0) / 2), z = (DOOR.GULL_FRONT + P.ZBP0) / 2 }
	else
		for _, g in pairs(groups) do g.tags = nil end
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
	return { groups = groups, boxes = boxes, counts = counts, sections = #data, doors = doors }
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
	return pointAtY(sidePolyline(s), clamp(y, s.ySill, s.yK))[1]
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
