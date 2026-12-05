-- map-expansion/layouts/sky.lua (layout.lua's region "sky": _G.MX_REGION = "sky"): CLOUD NINE, THE SKY CITY (contract
-- contracts/U1_sky_frame.md, 2026-11-22), as data in the shape of the four other layouts, for this folder's builders:
-- the road up from the old Coast highway (an exit and a merge lane off its south side at C133; level due south over the
-- beach and the sea; one rising turn round the city on the circle of radius 760 about its centre; a hairpin into the
-- rim's notch; the landing on the ring street's north side), the 36-wide spur to the landing islet, and the city on the
-- floating rock (a ring street inside its rim, a small grid inside the ring). The rock itself, its rim, the clouds, the
-- jump runway and the islet are contract U2's (30_skyrock.lua); this file shares its numbers and nothing else.
-- NO AI TRAFFIC in this phase: every chain traffic = false (the Coast highway's own traffic stays car for car).
-- NO TERRAIN: no W.Slabs (20_terrain.lua then writes nothing: its tile list is empty), no border change (W.Border is nil:
-- 70_border.lua is not run for this region; it stops at its first line, writing nothing). W.noTerrain tells the builders
-- that take a ground height (45_signals.lua, 57_fill.lua and the kit it calls) to take it from W.height, not from a ray
-- at the terrain (which finds the sea floor 440 under the streets).
-- THE FIXED NUMBERS (shared with contract U2; none changed here): the city's centre (2000, 4700), its street nodes at y
-- 420 (a deck's top 420.4); the rock's top slab an oval of half-axes 620 (x) and 500 (z) about the centre, its top 419.8;
-- the turn's foot F (2000, 3940) = the circle's north point; the circle of radius 760; the landing A (2000, 4300); the
-- spur to (2180, 3300) at y 0 (the islet: centre (2260, 3300), radius 110); the jump runway from the ring street's mouth
-- at (2000, 5100) due south to (2000, 5400) at y 420; U2 keeps clear a tube of radius 60 round the circle at the road's
-- height and a notch 90 wide over the arrival along x 2000 from z 3,940 to 4,300.
local V3 = Vector3.new
local W = {}
W.TOP = 0.4
W.SURF = -0.2 -- (the sea-level plain's ground: the old beach under the road's first piece)
W.SEA = -3
W.FLOOR = -22
-- the old map's beach where the road crosses it (measured in the place 2026-11-22 at x 2,000): sand to z 2,380, water
-- from z 2,420 (10_clear.lua: its beds are on land north of this)
W.OldShore = 2420
local ROOT = "MXSky" -- Map.Roads.MXSky
-- THE REGION'S NAMES (common.lua hands them to every builder) and its road data block (60_world.lua): right after the
-- east's; its own lights' prefix MXSK (every node of this region begins with it; no other region's does); the WorldBounds
-- line stays as it stands (this region lies inside the world's box): only its comment changes, and "net-undo" puts the
-- east's line back word for word (wasNote + W.OldBounds)
W.root, W.label, W.tag = ROOT, "MX Sky", "sky"
W.net = { name = "MX SKY", after = "-- MX EAST END\n", prefix = "MXSK", wasNote = " -- MX EAST: max was x 15412, z 10712", run = true }
W.Records = { beds = "SkyBeds", bounds = "SkyBounds", walls = "SkyWalls" }
W.Bounds = { x0 = -19212, x1 = 24212, z0 = -10312, z1 = 10712 } -- (the world's box as built: the east's)
W.OldBounds = { x0 = -19212, x1 = 24212, z0 = -10312, z1 = 10712 }
W.noTerrain = true
W.Existing = { C133 = true }

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
local function with(base: any, extra: any): any
	local t = table.clone(base)
	for k, v in extra do t[k] = v end
	return t
end
local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end
-- distance from (x, z) to the segment a - b (flat)
local function segD(a: Vector3, b: Vector3, x: number, z: number): number
	local dx, dz = b.X - a.X, b.Z - a.Z
	local l2 = dx * dx + dz * dz
	local u = if l2 > 0 then math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / l2, 0, 1) else 0
	return math.sqrt((a.X + dx * u - x) ^ 2 + (a.Z + dz * u - z) ^ 2)
end

----------------------------------------------------------------------------------------
-- THE SHARED NUMBERS
----------------------------------------------------------------------------------------
local CX, CZ = 2000, 4700 -- the city's centre C
local DECK = 420 -- the city's street nodes (a deck's top = DECK + W.TOP)
local GROUND = 419.8 -- the rock's top slab (U2): the ground of every street, sidewalk and building up there
local ROCK = { rx = 620, rz = 500 } -- the slab's oval: half-axes about C
local TURN = { r = 760, foot = 3940 } -- the circle about C; its north point F = (2000, 3940)
local LAND = V3(2000, DECK, 4300) -- A: the road up lands on the ring street's north side here
local SPUR = { at = 3300, x1 = 2180, width = 36 } -- the islet's street: off the level road at z 3,300, east to x 2,180
local RUNWAY = { x = 2000, z = 5100, half = 15 } -- U2's jump runway's head (30 wide): the ring street's deck edge here
local TUBE, NOTCH = 60, 90 -- U2's clear tube round the circle, its notch over the arrival
W.City = { x = CX, z = CZ, ground = GROUND, rock = ROCK, runway = RUNWAY }

-- THE ROCK: the signed distance to the slab's oval (negative inside): the nearest point of the ellipse by the
-- curvature-centre iteration (4 rounds: under 0.001 studs off the true distance on this oval, checked offline)
local function ovalD(x: number, z: number): number
	local a, b = ROCK.rx, ROCK.rz
	local px, pz = math.abs(x - CX), math.abs(z - CZ)
	local tx, tz = 0.70710678, 0.70710678
	for _ = 1, 4 do
		local ex, ez = (a * a - b * b) * tx ^ 3 / a, (b * b - a * a) * tz ^ 3 / b
		local rx, rz = a * tx - ex, b * tz - ez
		local qx, qz = px - ex, pz - ez
		local r, q = math.sqrt(rx * rx + rz * rz), math.sqrt(qx * qx + qz * qz)
		if q < 1e-9 then break end
		tx = math.clamp((qx * r / q + ex) / a, 0, 1)
		tz = math.clamp((qz * r / q + ez) / b, 0, 1)
		local t = math.sqrt(tx * tx + tz * tz)
		tx, tz = tx / t, tz / t
	end
	local d = math.sqrt((px - a * tx) ^ 2 + (pz - b * tz) ^ 2)
	return if (px / a) ^ 2 + (pz / b) ^ 2 < 1 then -d else d
end
function W.sdf(x: number, z: number): number
	return ovalD(x, z)
end
-- THE GROUND: the slab's top on the rock, the sea floor elsewhere (as a ray at the terrain that passes through water
-- finds it: C.groundY's own rule, so a builder sees the same thing off the rock as before)
function W.height(x: number, z: number): (number, string)
	if ovalD(x, z) <= 0 then return GROUND, "Pavement" end
	return W.FLOOR, "Sand"
end

W.Chains = {}
W.Slips = {}
W.Signals = {}
local SLIP = { exit = 110, merge = 110, reach = 80 } -- (the module caps exit and merge to 0.8 x the edge they run on - 2)
local NOSE = 10 -- build/map/sliproads.lua's NOSE_PAD

----------------------------------------------------------------------------------------
-- THE CITY: THE RING STREET (a boulevard: 4 lanes, 52 wide, sidewalks 14) on an ellipse about (2000, 4687), half-axes
-- 505 (x) and 387 (z): its north side through A (2000, 4300), its south side at z 5,074, so its deck's outer edge passes
-- the jump runway's head at (2000, 5100). Clockwise seen from above (the inside on its right), as a polygon: a vertex at
-- each junction and the rest at most RING.maxSeg apart (every vertex on the ellipse: the chords lie inside it). Its
-- outer sidewalk's edge stays 60 or more inside the slab's oval everywhere (asserted below; 60.0 exactly at A).
-- THE GRID (2 lanes, 36 wide, sidewalks 12; the middle avenue a boulevard, 52 and 14): avenues x 1,760 / 2,000 / 2,240
-- from the ring's north side to its south side, streets z 4,560 / 4,820 from its west side to its east side: 12 blocks
-- (4 x 3, the outer ones bounded by the ring). Not 1:1 with any city: an oval ring on a floating rock, its middle avenue
-- running on from the road up (A) to the jump runway (the south mouth).
----------------------------------------------------------------------------------------
local RING = { cx = 2000, cz = 4687, a = 505, b = 387, w = 52, walk = 14, maxSeg = 95 }
assert(RING.cz - RING.b == LAND.Z and RING.cz + RING.b + RING.w / 2 == RUNWAY.z, "the ring misses A or the runway's head")
local WIDE = { kind = "road", width = 52, lanes = 4, speed = 70 }
local NARROW = { kind = "road", width = 36, lanes = 2, speed = 55 }
local WALK = { wide = 14, narrow = 12 }
local DISTRICT = "CloudNine"
local LAMPS = 240 -- a side's street lamps (south's City C: its light budget)
local AVS = { 1760, 2000, 2240 } -- the avenues' x (the middle one the boulevard)
local STS = { 4560, 4820 } -- the streets' z
local TWO = 2 * math.pi
local function ringAt(th: number): Vector3
	return V3(RING.cx + RING.a * math.sin(th), DECK, RING.cz - RING.b * math.cos(th))
end
local function ringSpeed(th: number): number
	return math.sqrt((RING.a * math.cos(th)) ^ 2 + (RING.b * math.sin(th)) ^ 2)
end
local function arcLen(t0: number, t1: number): number
	local n = math.max(8, math.ceil((t1 - t0) / 0.002))
	local sum = 0
	for k = 1, n do sum += ringSpeed(t0 + (t1 - t0) * (k - 0.5) / n) * (t1 - t0) / n end
	return sum
end
local function thN(x: number): number return math.asin((x - RING.cx) / RING.a) end
local function thE(z: number): number return math.acos((RING.cz - z) / RING.b) end
-- the junctions on the ring, clockwise from A: `kind` A (the road up outside, the middle avenue inside), S (the middle
-- avenue inside, the runway's mouth outside), av (an avenue's end), st (a street's end); `u` = into the city along it
local JUNCS = {
	{ th = 0, kind = "A", x = 2000 },
	{ th = thN(2240), kind = "av", x = 2240 },
	{ th = thE(4560), kind = "st", z = 4560 },
	{ th = thE(4820), kind = "st", z = 4820 },
	{ th = math.pi - thN(2240), kind = "av", x = 2240 },
	{ th = math.pi, kind = "S", x = 2000 },
	{ th = math.pi - thN(1760), kind = "av", x = 1760 },
	{ th = TWO - thE(4820), kind = "st", z = 4820 },
	{ th = TWO - thE(4560), kind = "st", z = 4560 },
	{ th = TWO + thN(1760), kind = "av", x = 1760 },
}
for k = 2, #JUNCS do assert(JUNCS[k].th > JUNCS[k - 1].th, "the ring's junctions out of order") end
local function junctionName(p: Vector3): string
	return ("MXSK_%d_%d"):format(math.floor(p.X + 0.5), math.floor(p.Z + 0.5))
end
-- the vertex angles: each junction's, and between two junctions as many as keep every chord within maxSeg (equal arc
-- lengths); the polygon starts at the vertex nearest the ring's west point (no junction is its first or last node)
local verts = {}
for k, j in JUNCS do
	table.insert(verts, { th = j.th, j = j })
	local t0, t1 = j.th, if k < #JUNCS then JUNCS[k + 1].th else JUNCS[1].th + TWO
	local len = arcLen(t0, t1)
	local n = math.ceil(len / RING.maxSeg)
	-- (arc-length steps: each interior vertex where the arc from t0 is len * m / n)
	local th, acc = t0, 0
	for m = 1, n - 1 do
		local want = len * m / n
		while acc < want do
			local d = 0.0005
			acc += ringSpeed(th + d / 2) * d
			th += d
		end
		table.insert(verts, { th = th })
	end
end
do -- (rotate: the first vertex the plain one nearest the west point, th 3 pi / 2)
	local best, at = math.huge, 1
	for i, v in verts do
		local d = math.abs(((v.th - 1.5 * math.pi) + math.pi) % TWO - math.pi)
		if not v.j and d < best then best, at = d, i end
	end
	local rot = {}
	for k = 0, #verts - 1 do table.insert(rot, verts[(at - 1 + k) % #verts + 1]) end
	verts = rot
end
local ringPts, ringNames = {}, {}
local plain = 0
for i, v in verts do
	ringPts[i] = ringAt(v.th)
	if v.j then
		v.j.p, v.j.i = ringPts[i], i
		ringNames[i] = junctionName(ringPts[i])
		v.j.name = ringNames[i]
	else
		plain += 1
		ringNames[i] = ("MXSK_R%02d"):format(plain)
	end
end
table.insert(ringPts, ringPts[1])
table.insert(ringNames, ringNames[1])
local A_NAME = junctionName(LAND)
assert(JUNCS[1].name == A_NAME and math.abs(JUNCS[1].p.Z - LAND.Z) < 1e-6, "A is not the ring's north vertex")
local S = JUNCS[6]
-- every chord: 12 or more (a deck piece under 12 breaks the planner: report L), maxSeg or less
local ringArc = { 0 }
for i = 2, #ringPts do
	local len = (ringPts[i] - ringPts[i - 1]).Magnitude
	assert(len >= 12 and len <= RING.maxSeg + 0.5, ("the ring's chord %d is %.1f long"):format(i - 1, len))
	ringArc[i] = ringArc[i - 1] + len
end
-- the ring's sections as build/map/lib.lua's L.sections makes them (a vertex's right = the bisector's, its mitre factor
-- m), the closed chain's joint at the first point: the deck's and the sidewalks' edges here are exactly the builders'
local function sectionsOf(pts: { Vector3 }): { any }
	local n = #pts
	local secs = {}
	local function sec(prev: Vector3?, at: Vector3, nxt: Vector3?): any
		local tin = if prev then flat(at - prev).Unit else nil
		local tout = if nxt then flat(nxt - at).Unit else nil
		local t = if tin and tout then tin + tout else (tin or tout) :: Vector3
		if t.Magnitude < 1e-4 then t = (tout or tin) :: Vector3 end
		t = t.Unit
		local r = t:Cross(Vector3.yAxis).Unit
		local m = 1
		if tin and tout then m = 1 / math.max(0.5, r:Dot(tin:Cross(Vector3.yAxis).Unit)) end
		return { c = at, r = r, m = m, t = t }
	end
	for i = 1, n do secs[i] = sec(pts[i - 1], pts[i], pts[i + 1]) end
	local joint = sec(pts[n - 1], pts[1], pts[2])
	secs[1], secs[n] = joint, joint
	return secs
end
local ringSecs = sectionsOf(ringPts)
-- the flat distance from (x, z) to the ring's centre line
local function ringDist(x: number, z: number): number
	local best = math.huge
	for i = 2, #ringPts do best = math.min(best, segD(ringPts[i - 1], ringPts[i], x, z)) end
	return best
end
-- (the rule) the ring's outer sidewalk's edge (its centre line + 26 + 14) 60 or more inside the slab's oval: every chord
-- every 2 studs, offset outward, and each vertex's mitred corner
do
	local reach = RING.w / 2 + RING.walk
	local worst, where = math.huge, nil
	for i = 2, #ringPts do
		local a, b = ringPts[i - 1], ringPts[i]
		local d = flat(b - a)
		local out = -(d.Unit:Cross(Vector3.yAxis))
		for s = 0, d.Magnitude, 2 do
			local p = a + d.Unit * s + out * reach
			local g = -ovalD(p.X, p.Z)
			if g < worst then worst, where = g, p end
		end
		local corner = ringSecs[i].c - ringSecs[i].r * (reach * ringSecs[i].m)
		local g = -ovalD(corner.X, corner.Z)
		if g < worst then worst, where = g, corner end
	end
	-- (60.0 exactly at A by the shared numbers: A is 100 inside the rim; the polygon's mitred corner there takes 0.08)
	assert(worst >= 60 - 0.1, ("the ring's outer sidewalk is %.2f inside the oval at (%.0f, %.0f): under 60"):format(worst, where.X, where.Z))
	W.RingRimGap = worst -- (the report)
end

-- A STREET MEETING THE RING (the ring runs through; every junction on its chords is skew but A's and S's, and those turn
-- 5 degrees): the street's chain starts AT the ring's vertex, its deck 0.05 under the ring's (lowStart) and trimmed so
-- its square end lies wholly under the ring's deck (1 stud in at its nearest point); its stop line 2.5 past where its
-- inbound half comes out from under the ring's deck (a `junctions` row at its first node: 40_roads.lua paints the bar
-- `half` + 4 past it and no line under the ring); its barriers (the road up's last piece) start at the ring's deck edge.
-- Measured on the ring's own deck: a point is under it when it lies within the ring's half width of its centre line
-- (on the inner side exactly the mitred deck; on the outer side, at A, the deck reaches 0.03 farther: on the safe side).
local function meet(j: any, u: Vector3, half: number, barrier: number?): any
	local hr = RING.w / 2
	local v = -(u:Cross(Vector3.yAxis)) -- (the street's left looking into the city: its inbound lanes' side)
	local function exitAt(lam: number): number
		local lo, hi = 0, 200
		while hi - lo > 0.005 do
			local mid = (lo + hi) / 2
			local p = j.p + u * mid + v * lam
			if ringDist(p.X, p.Z) <= hr then lo = mid else hi = mid end
		end
		return (lo + hi) / 2
	end
	local nearest, farthestIn = math.huge, 0
	for k = -40, 40 do
		local lam = half * k / 40
		local e = exitAt(lam)
		nearest = math.min(nearest, e)
		if lam >= 0 then farthestIn = math.max(farthestIn, e) end
	end
	local trim = nearest - 1
	local out = { trim0 = trim, lowStart = true, junctions = { { i = 1, half = farthestIn - trim - 1.5 } }, emerge = farthestIn }
	if barrier then
		local gap = math.max(exitAt(barrier), exitAt(-barrier)) - trim + 0.5
		out.barrierGaps = { [1] = { { -1, gap } }, [-1] = { { -1, gap } } }
	end
	return out
end
-- a city street's chain
local function street(wide: boolean, extra: any): any
	return with(with(if wide then WIDE else NARROW, { root = ROOT, lampStep = LAMPS, district = DISTRICT, traffic = false }), extra)
end
local function cross(x: number, z: number): (Vector3, string)
	return V3(x, DECK, z), ("MXSK_%d_%d"):format(x, z)
end
-- the junction of the ring with the avenue at x on the north (south) side, the street at z on the west (east) side
local function ringJ(kind: string, key: number, south: boolean?): any
	for _, j in JUNCS do
		if j.kind == kind or (kind == "av" and (j.kind == "A" or j.kind == "S")) then
			local on = if kind == "st" then j.z == key else j.x == key
			local isSouth = j.th > math.pi / 2 and j.th < 1.5 * math.pi
			local isEast = j.th < math.pi
			if on and (if kind == "st" then isEast == (south == true) else isSouth == (south == true)) then return j end
		end
	end
	error("no ring junction " .. kind .. " " .. key)
end
-- the kit's lines (50_sidewalks.lua, 57_fill.lua): runs = the avenues (they own the crossings' corners), crosses = the
-- streets; a line's ends at the ring (ringLo / ringHi): where its centre meets the ring's inner sidewalk's far edge (the
-- sidewalks' builder cuts each strip there exactly)
local runs, crosses = {}, {}
local function walkEnd(j: any, u: Vector3): number
	local reach = RING.w / 2 + RING.walk
	local lo, hi = 0, 300
	while hi - lo > 0.01 do
		local mid = (lo + hi) / 2
		local p = j.p + u * mid
		if ringDist(p.X, p.Z) <= reach then lo = mid else hi = mid end
	end
	return (lo + hi) / 2
end
-- THE AVENUES: each in two chains meeting at the crossing with the south street (z 4,820), each starting at the ring
-- (so each meets the ring with its own lowered start); through the north street's crossing (z 4,560)
local meets = {} -- (the report) every meeting with the ring: its chain, trim, the stop line's place
for k, x in AVS do
	local wide = x == 2000
	local half = (if wide then WIDE else NARROW).width / 2
	local jn, js = ringJ("av", x, false), ringJ("av", x, true)
	local m1, m2 = meet(jn, V3(0, 0, 1), half), meet(js, V3(0, 0, -1), half)
	local p1, n1 = cross(x, STS[1])
	local p2, n2 = cross(x, STS[2])
	local nameN, nameS = ("SKAv%d_N"):format(k), ("SKAv%d_S"):format(k)
	local north = street(wide, with(m1, { name = nameN, pts = { jn.p, p1, p2 }, nodes = { jn.name, n1, n2 } }))
	table.insert(north.junctions, { i = 2, half = NARROW.width / 2 })
	table.insert(north.junctions, { i = 3, half = NARROW.width / 2 })
	local south = street(wide, with(m2, { name = nameS, pts = { js.p, p2 }, nodes = { js.name, n2 } }))
	table.insert(south.junctions, { i = 2, half = NARROW.width / 2 })
	north.emerge, south.emerge = nil, nil
	table.insert(W.Chains, north)
	table.insert(W.Chains, south)
	table.insert(meets, { chain = nameN, at = jn.name, trim = m1.trim0, bar = m1.junctions[1].half + 4, emerge = m1.emerge })
	table.insert(meets, { chain = nameS, at = js.name, trim = m2.trim0, bar = m2.junctions[1].half + 4, emerge = m2.emerge })
	table.insert(runs, { at = x, from = jn.p.Z + walkEnd(jn, V3(0, 0, 1)), to = js.p.Z - walkEnd(js, V3(0, 0, -1)), wide = wide, ringLo = true, ringHi = true })
end
-- THE STREETS: per block, trimmed to the avenues' deck edges with a stop line at each end; the two outer pieces start
-- at the ring
for k, z in STS do
	local jw, je = ringJ("st", z, false), ringJ("st", z, true)
	local mw, me = meet(jw, V3(1, 0, 0), NARROW.width / 2), meet(je, V3(-1, 0, 0), NARROW.width / 2)
	local function avHalf(x: number): number
		return (if x == 2000 then WIDE else NARROW).width / 2
	end
	local pw, nw = cross(AVS[1], z)
	local pe, ne = cross(AVS[3], z)
	local west = street(false, with(mw, { name = ("SKSt%d_W"):format(k), pts = { jw.p, pw }, nodes = { jw.name, nw }, trim1 = avHalf(AVS[1]), stop1 = true }))
	local east = street(false, with(me, { name = ("SKSt%d_E"):format(k), pts = { je.p, pe }, nodes = { je.name, ne }, trim1 = avHalf(AVS[3]), stop1 = true }))
	west.emerge, east.emerge = nil, nil
	table.insert(W.Chains, west)
	table.insert(W.Chains, east)
	table.insert(meets, { chain = west.name, at = jw.name, trim = mw.trim0, bar = mw.junctions[1].half + 4, emerge = mw.emerge })
	table.insert(meets, { chain = east.name, at = je.name, trim = me.trim0, bar = me.junctions[1].half + 4, emerge = me.emerge })
	for i = 1, #AVS - 1 do
		local a, b = AVS[i], AVS[i + 1]
		local pa, na = cross(a, z)
		local pb, nb = cross(b, z)
		table.insert(W.Chains, street(false, { name = ("SKSt%d_%d"):format(k, i), pts = { pa, pb }, nodes = { na, nb }, trim0 = avHalf(a), trim1 = avHalf(b),
			stop0 = true, stop1 = true }))
	end
	table.insert(crosses, { at = z, from = jw.p.X + walkEnd(jw, V3(1, 0, 0)), to = je.p.X - walkEnd(je, V3(-1, 0, 0)), wide = false, ringLo = true, ringHi = true })
end
-- the junctions with lights: the middle avenue's four (A with the road up, its two crossings, S at the runway's mouth)
W.Signals = { A_NAME, "MXSK_2000_4560", "MXSK_2000_4820", S.name }
table.sort(W.Signals)

----------------------------------------------------------------------------------------
-- THE ROAD UP (66 wide, the game's six lanes, no breakdown lane, barriers both sides the whole way, lamps on the
-- barriers as the sea bridges have them; NO AI TRAFFIC). Its pieces, as chains (each traffic = false):
--   SkyRoadStub0  off the Coast highway's south side at C133 (1,960 .. 2,020: C133 is the node nearest x 2,000), square
--                 to it for 115 (the exit and merge lanes' room: the module caps their reach on the road at 0.8 x this
--                 edge - 2 = 90), then bending 6 degrees to run on to the beach's water line: on the ground, the road
--                 layer lowering the sand under it, lamps beside it on the sand
--   SkyRoad       level (y 0) over the sea along x 2,000 (from z 2,800) on piers, the islet spur's flat mouth at z 3,300
--   SkyTurnLow    THE TURN, on piers while under y 120: from z 3,611 the road leaves x 2,000 by a left bend of radius
--                 400 (a straight line through C cannot meet the circle at its north point: the bend joins it at 20
--                 degrees east of north, 2262, 3987), then CLOCKWISE round the city on the circle of radius 760, climbing
--   SkyTurnHigh   the turn on without piers (held from the rock: W.Hang), drifting 22 out to radius 782 over its last
--                 quarter (in U2's tube: its outer barrier 3 inside it), then a hairpin of radius 86 (the most the tube and
--                 the notch leave, 3 studs to spare: see below) round into the notch, level at y 420, south along x 2,007
--                 .. 2,000 to the rim
--   SkyRoadStub1  the landing on the slab, x 2,000 from z 4,180 to A, laid from A outward (its lowered start under the
--                 ring's deck)
-- WHICH WAY ROUND: CLOCKWISE (seen from above): coming from the north, the car sweeps left once at sea level and then
-- turns right all the way up: the city stays on its right, close above it, and the last turn into the notch carries on
-- the same way (counter-clockwise would turn the climb's last bend against the turn).
-- THE CLIMB: level to z 3,611, then up at 8.6 % (eased over 60 at each change of grade) to y 420 40 studs before the
-- hairpin; level from there through the hairpin to A (the hairpin's inner edge would climb at 1.7 x the line's grade).
----------------------------------------------------------------------------------------
local HW = { kind = "highway", width = 66, lanes = 6, speed = 95, root = ROOT, traffic = false }
local GRADE_MAX = 0.095
local EASE, NEAR = 60, 12
-- the Coast highway's nodes there, by RoadNetwork's own formula (its beach stretch: a node every 60 from x -1,700, z =
-- coastZ(x)): C132 (1960), C133 (2020), C134 (2080)
local function coastZ(x: number): number
	local u = math.clamp((x + 1700) / 4700, 0, 1)
	return 2150 + 80 * (1 - math.cos(u * 4 * math.pi)) / 2
end
local C132, C133, C134 = V3(1960, 0, coastZ(1960)), V3(2020, 0, coastZ(2020)), V3(2080, 0, coastZ(2080))
assert(math.abs(C132.Z - 2227) < 1 and math.abs(C133.Z - 2225) < 1, "the Coast highway's nodes are not where they were measured")
local tCoast = ((C133 - C132).Unit + (C134 - C133).Unit).Unit
local nCoast = tCoast:Cross(Vector3.yAxis).Unit -- (its right: south, 3 degrees east of it)
local STUB = 115
local P1 = C133 + nCoast * STUB
local Q0 = V3(2000, 0, 2800) -- (from here due south along x 2,000)
local P2 = P1:Lerp(Q0, (W.OldShore + 10 - P1.Z) / (Q0.Z - P1.Z)) -- (the road's first piece ends 10 into the water)
-- THE TURN'S GEOMETRY
local BEND = 400 -- the left bend off x 2,000 onto the circle
local zBend = CZ - math.sqrt(TURN.r ^ 2 + 2 * TURN.r * BEND)
local bendC = V3(2000 + BEND, 0, zBend) -- its centre
local K1 = V3(CX, 0, CZ) + (bendC - V3(CX, 0, CZ)) * (TURN.r / (TURN.r + BEND)) -- where it meets the circle
local th1 = math.atan2(K1.X - CX, CZ - K1.Z) -- (clockwise from north)
local DRIFT, HAIR, DX = 22, 86, 7 -- out to radius 782 over the circle's last quarter; the hairpin's radius; its exit at x 2,007
local Rt = TURN.r + DRIFT
local hairC = V3(2000 + DX - HAIR, 0, CZ - math.sqrt((Rt - HAIR) ^ 2 - (DX - HAIR) ^ 2))
local K2 = V3(CX, 0, CZ) + (hairC - V3(CX, 0, CZ)) * (Rt / (Rt - HAIR))
local th2 = math.atan2(K2.X - CX, CZ - K2.Z) + TWO
local thD = th2 - math.pi / 2
local T1 = hairC + V3(HAIR, 0, 0) -- the hairpin's end, heading south
local U = V3(2000, 0, 4180) -- (from here the last piece runs due south to A; the rim is at z 4,200)
-- the road up's line, dense (about a stud apart), from P2: { p, s }
local dense = {}
local function push(p: Vector3)
	local last = dense[#dense]
	if last and (p - last.p).Magnitude < 1e-6 then return end
	table.insert(dense, { p = p, s = if last then last.s + (p - last.p).Magnitude else 0 })
end
local function line(a: Vector3, b: Vector3)
	local n = math.max(1, math.ceil((b - a).Magnitude))
	for k = 0, n do push(a:Lerp(b, k / n)) end
end
local marks = {} -- s of each place the line passes: the islet junction, the bend's start, the pieces' joins
line(P2, Q0)
line(Q0, V3(2000, 0, SPUR.at))
marks.spur = dense[#dense].s
line(V3(2000, 0, SPUR.at), V3(2000, 0, zBend))
marks.bend = dense[#dense].s
do -- the left bend: about its centre from due west of it (180 degrees, atan2(z, x)) down to K1
	local a0, a1 = math.pi, math.atan2(K1.Z - bendC.Z, K1.X - bendC.X)
	local n = math.ceil(BEND * (a0 - a1))
	for k = 1, n do
		local a = a0 + (a1 - a0) * k / n
		push(bendC + V3(math.cos(a), 0, math.sin(a)) * BEND)
	end
end
marks.circle = dense[#dense].s
do -- the circle, clockwise, its radius drifting out over the last quarter
	local n = math.ceil(Rt * (th2 - th1))
	for k = 1, n do
		local th = th1 + (th2 - th1) * k / n
		local r = TURN.r + DRIFT * smooth((th - thD) / (th2 - thD))
		push(V3(CX + r * math.sin(th), 0, CZ - r * math.cos(th)))
	end
end
marks.hairpin = dense[#dense].s
do -- the hairpin about its centre, clockwise (atan2(z, x) rising) to its end heading south
	local a0, a1 = math.atan2(K2.Z - hairC.Z, K2.X - hairC.X), 0
	local n = math.ceil(HAIR * (a1 - a0) * 4)
	for k = 1, n do
		local a = a0 + (a1 - a0) * k / n
		push(hairC + V3(math.cos(a), 0, math.sin(a)) * HAIR)
	end
end
marks.exit = dense[#dense].s
line(T1, U)
local sEnd = dense[#dense].s
local function pointAt(s: number): Vector3
	local lo, hi = 1, #dense
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if dense[mid].s <= s then lo = mid else hi = mid end
	end
	local a, b = dense[lo], dense[hi]
	return a.p:Lerp(b.p, math.clamp((s - a.s) / math.max(b.s - a.s, 1e-9), 0, 1))
end
-- THE PROFILE (south.lua's rule: each change of grade a parabola EASE long, the straight stretches exact)
local sClimb, sTop = marks.bend + EASE / 2, marks.hairpin - 40
local knots = { { 0, 0 }, { sClimb, 0 }, { sTop, DECK }, { sEnd, DECK } }
local grade = DECK / (sTop - sClimb)
assert(grade <= GRADE_MAX, ("the climb is %.2f %%: over 9.5 %%"):format(grade * 100))
local function profileAt(s: number): number
	local function lineAt(t: number): number
		if t <= knots[1][1] then return knots[1][2] end
		for j = 2, #knots do
			if t <= knots[j][1] then
				local a, b = knots[j - 1], knots[j]
				return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])
			end
		end
		return knots[#knots][2]
	end
	local cuts = { s - EASE / 2 }
	for _, k in knots do
		if k[1] > s - EASE / 2 and k[1] < s + EASE / 2 then table.insert(cuts, k[1]) end
	end
	table.insert(cuts, s + EASE / 2)
	local sum = 0
	for j = 2, #cuts do sum += (lineAt(cuts[j - 1]) + lineAt(cuts[j])) / 2 * (cuts[j] - cuts[j - 1]) end
	return sum / EASE
end
W.Profiles = { SkyRoad = knots }
-- THE NODES: the level road's every 150 or less (the junction with the spur one of them), on the curves at most the
-- chord that strays 0.6 off the line (the bend 43, the circle 60, the hairpin 20), one at each end of every easing
-- (none within NEAR of another: a deck piece of a few studs breaks the planner)
local ss = {}
local function steps(s0: number, s1: number, most: number)
	local n = math.max(1, math.ceil((s1 - s0) / most - 1e-9))
	for k = 0, n do table.insert(ss, s0 + (s1 - s0) * k / n) end
end
local sQ = (Q0 - P2).Magnitude
steps(0, sQ, 150)
steps(sQ, marks.spur, 150)
steps(marks.spur, marks.bend, 150)
steps(marks.bend, marks.circle, math.sqrt(4.8 * BEND))
steps(marks.circle, marks.hairpin, math.sqrt(4.8 * TURN.r))
steps(marks.hairpin, marks.exit, math.sqrt(4.8 * HAIR))
steps(marks.exit, sEnd, 150)
for j = 2, #knots - 1 do -- (the two changes of grade: the line's ends are level on both sides)
	local k = knots[j]
	for _, e in { k[1] - EASE / 2, k[1] + EASE / 2 } do
		local clear = e > 0 and e < sEnd
		for _, s in ss do
			if math.abs(s - e) < NEAR then clear = false end
		end
		if clear then table.insert(ss, e) end
	end
end
table.sort(ss)
do
	local keep = {}
	for _, s in ss do
		if #keep == 0 or s - keep[#keep] > 1e-6 then table.insert(keep, s) end
	end
	ss = keep
end
local upPts, upNames, upS = {}, {}, {}
for i, s in ss do
	local p = pointAt(s)
	upPts[i] = V3(p.X, profileAt(s), p.Z)
	upNames[i] = ("MXSKY_%03d"):format(i + 1) -- (MXSKY_001 is P1)
	upS[i] = s
end
upPts[#upPts] = V3(U.X, DECK, U.Z)
-- the places that must be nodes
local function nodeAt(s: number): number
	for i, v in upS do
		if math.abs(v - s) < 1e-6 then return i end
	end
	error("no node of the road up at " .. s)
end
local iSpur, iBend = nodeAt(marks.spur), nodeAt(marks.bend)
assert(math.abs(upPts[iSpur].Z - SPUR.at) < 1e-6 and upPts[iSpur].Y == 0 and upPts[iBend].Y == 0, "the spur's junction or the bend's start is not level")
local iPier
for i = iBend, #upPts do
	if upPts[i].Y >= 120 then
		iPier = i
		break
	end
end
-- (the layout's own checks) every piece 12 or longer, none steeper than 9.5 %, the line within 0.6 of its chords
for i = 2, #upPts do
	local run = (flat(upPts[i]) - flat(upPts[i - 1])).Magnitude
	assert(run >= NEAR, ("the road up has a deck piece %.1f long at %s"):format(run, upNames[i]))
	assert(math.abs(upPts[i].Y - upPts[i - 1].Y) <= GRADE_MAX * run + 0.001, "the road up is steeper than 9.5 % at " .. upNames[i])
end
-- (the tube and the notch: U2 keeps clear a tube of radius TUBE round the circle and a notch NOTCH wide over x 2,000 from
-- z 3,940 to 4,300; the deck with its barriers reaches 35 from the line: the line stays where the deck and barriers are
-- 3 studs or more inside the two, wherever it is over y 100: U2 stands nothing lower outside the rock)
W.TubeWorst = math.huge
for _, d in dense do
	if d.s >= marks.circle then
		local s = d.s
		local y = profileAt(s)
		local inTube = TUBE - 35 - math.abs((flat(d.p) - V3(CX, 0, CZ)).Magnitude - TURN.r)
		local inNotch = if d.p.Z >= TURN.foot then NOTCH / 2 - 35 - math.abs(d.p.X - 2000) else -math.huge
		local spare = math.max(inTube, inNotch)
		if y > 100 then
			assert(spare >= 3 - 0.05, ("the road up leaves U2's tube and notch at (%.0f, %.0f, %.0f)"):format(d.p.X, y, d.p.Z))
			W.TubeWorst = math.min(W.TubeWorst, spare)
		end
	end
end
-- the chains (P1 = MXSKY_001, P2 = MXSKY_002 = upNames[1])
local nameP1 = "MXSKY_001"
assert(upNames[1] == "MXSKY_002")
local function slice(i0: number, i1: number): ({ Vector3 }, { string })
	return table.move(upPts, i0, i1, 1, {}), table.move(upNames, i0, i1, 1, {})
end
-- the first piece: on the beach, square to the Coast highway at C133, its deck starting at the highway's edge (the
-- Coast turns a degree at C133: 1 stud in, 0.05 under it), its barriers from that edge
do
	local pts, nodes = { C133, P1, upPts[1] }, { "C133", nameP1, upNames[1] }
	table.insert(W.Chains, with(HW, { name = "SkyRoadStub0", pts = pts, nodes = nodes, raised = false, piers = false, deckLamps = false, lampStep = 300,
		trim0 = HW.width / 2 - 1, lowStart = true, barrierGaps = { [1] = { { -1, 1.6 } }, [-1] = { { -1, 1.6 } } }, lampGaps = { { -1, SLIP.reach + 60 } } }))
	-- the exit and the merge lane off the Coast highway (the slip roads' builder lays them; the nose closes the mouth)
	table.insert(W.Slips, { node = "C133", road = "SkyRoadStub0", exit = SLIP.exit, merge = SLIP.merge, reach = SLIP.reach })
end
local BRIDGE = with(HW, { raised = true, piers = true, pierStep = 160, seaPiers = true, deckLamps = true, lampStep = 300 })
do
	local pts, nodes = slice(1, iBend)
	-- the spur's flat mouth on its east side (left of the way south): its width + 2 (the spur's barriers' outer faces)
	table.insert(W.Chains, with(BRIDGE, { name = "SkyRoad", pts = pts, nodes = nodes, mouths = { { side = -1, i = iSpur, half = SPUR.width / 2 + 2 } } }))
end
do
	local pts, nodes = slice(iBend, iPier)
	table.insert(W.Chains, with(BRIDGE, { name = "SkyTurnLow", pts = pts, nodes = nodes }))
	pts, nodes = slice(iPier, #upPts)
	table.insert(W.Chains, with(BRIDGE, { name = "SkyTurnHigh", pts = pts, nodes = nodes, piers = false }))
end
-- the landing: from A outward (north) to U, on the slab: no lamps (the junction's lights), no piers
local landMeet = meet(JUNCS[1], V3(0, 0, -1), HW.width / 2, HW.width / 2 + 1)
local landing = with(HW, with(landMeet, { name = "SkyRoadStub1", pts = { LAND, upPts[#upPts] }, nodes = { A_NAME, upNames[#upNames] }, raised = false,
	piers = false, deckLamps = true, lampStep = 300, lampGaps = { { -1, 200 } } }))
landing.emerge = nil
table.insert(W.Chains, landing)
table.insert(meets, { chain = "SkyRoadStub1", at = A_NAME, trim = landMeet.trim0, bar = landMeet.junctions[1].half + 4, emerge = landMeet.emerge })
W.Meets = meets
-- THE ISLET'S SPUR: 36 wide, 2 lanes, on piers over the sea, barriers both sides with their lamps on them, its deck from
-- the road's edge (a flat mouth, its stop line at the mouth: no slip lanes) to (2180, 3300); its last 30 lie on U2's
-- islet (its sand's top there must stay under the deck: the report)
table.insert(W.Chains, {
	name = "SkyIsletSpur", root = ROOT, kind = "road", width = SPUR.width, lanes = 2, speed = 55, traffic = false, barriers = true,
	pts = { upPts[iSpur], V3(SPUR.x1, 0, SPUR.at) }, nodes = { upNames[iSpur], "MXSKI_01" },
	raised = true, piers = true, pierStep = 100, seaPiers = true, deckLamps = true, lampStep = 160, trim0 = HW.width / 2, stop0 = true,
})
-- THE RING'S CHAIN: closed; lights at A and S (their stop lines: `junctions`), no stop line and no paint across the
-- mouths of the T's, no lamp within 16 of one
do
	local junctions, noPaint, gaps = {}, {}, {}
	local hr = RING.w / 2
	for _, j in JUNCS do
		local at = ringArc[j.i]
		if j.kind == "A" then
			table.insert(junctions, { i = j.i, half = HW.width / 2 })
		elseif j.kind == "S" then
			table.insert(junctions, { i = j.i, half = WIDE.width / 2 })
		else
			-- the mouth along the ring's centre line: where the street's deck edges cross the ring's inner deck edge (its
			-- skew) and on to the ring's centre
			local u = if j.kind == "av" then V3(0, 0, if j.th > math.pi / 2 and j.th < 1.5 * math.pi then -1 else 1)
				else V3(if j.th < math.pi then -1 else 1, 0, 0)
			local n = ringSecs[j.i].r
			local cosPhi = u:Dot(n)
			local m = (NARROW.width / 2 + 2) / cosPhi + hr * math.sqrt(1 - cosPhi * cosPhi) / cosPhi
			table.insert(noPaint, { at - m, at + m })
			table.insert(gaps, { at - m - 16, at + m + 16 })
		end
	end
	table.insert(W.Chains, street(true, { name = "SkyRing", pts = ringPts, nodes = ringNames, closed = true, junctions = junctions, noPaint = noPaint, lampGaps = gaps }))
end

----------------------------------------------------------------------------------------
-- THE CITY KIT'S GRID (45_signals, 50_sidewalks, 57_fill: W.Grids). `ringStreet` (not `ring`: south's grid has one, its box): the ring street for the sidewalks' builder
-- (its strips round it, broken where a road meets it: inside at each street's deck edges, outside at the road up's
-- barriers and at the runway's mouth: `cuts`, each a pair of lines across the ring, x = lo / hi or z = lo / hi, round
-- the vertex i) and for 57_fill.lua (buildings facing it along its inside). `box`: the ring's bounds (57_fill.lua: its
-- edges are open lines, no street on them). `paved`: the oval's biggest box (75_map.lua: the city's paving on the maps).
----------------------------------------------------------------------------------------
local ringCuts = {}
for _, j in JUNCS do
	if j.kind == "A" then
		table.insert(ringCuts, { side = 1, i = j.i, axis = "x", lo = 2000 - WIDE.width / 2, hi = 2000 + WIDE.width / 2 })
		table.insert(ringCuts, { side = -1, i = j.i, axis = "x", lo = 2000 - (HW.width / 2 + 2), hi = 2000 + (HW.width / 2 + 2) })
	elseif j.kind == "S" then
		table.insert(ringCuts, { side = 1, i = j.i, axis = "x", lo = 2000 - WIDE.width / 2, hi = 2000 + WIDE.width / 2 })
		table.insert(ringCuts, { side = -1, i = j.i, axis = "x", lo = RUNWAY.x - RUNWAY.half, hi = RUNWAY.x + RUNWAY.half })
	elseif j.kind == "av" then
		table.insert(ringCuts, { side = 1, i = j.i, axis = "x", lo = j.x - NARROW.width / 2, hi = j.x + NARROW.width / 2 })
	else
		table.insert(ringCuts, { side = 1, i = j.i, axis = "z", lo = j.z - NARROW.width / 2, hi = j.z + NARROW.width / 2 })
	end
end
local box = { math.huge, math.huge, -math.huge, -math.huge }
for _, p in ringPts do box = { math.min(box[1], p.X), math.min(box[2], p.Z), math.max(box[3], p.X), math.max(box[4], p.Z) } end
local PAVED = { x0 = CX - ROCK.rx / math.sqrt(2), x1 = CX + ROCK.rx / math.sqrt(2), z0 = CZ - ROCK.rz / math.sqrt(2), z1 = CZ + ROCK.rz / math.sqrt(2) }
W.CloudNine = {
	tag = "SK", district = DISTRICT, prefix = "MXSK_", ground = GROUND, axis = "z",
	widths = { wide = WIDE.width, narrow = NARROW.width }, sidewalk = WALK,
	runs = runs, crosses = crosses, box = box, paved = PAVED,
	ringStreet = { pts = ringPts, width = RING.w, walk = RING.walk, cuts = ringCuts },
}
W.Grids = { W.CloudNine }

----------------------------------------------------------------------------------------
-- THE DECKS (W.roadGap, the kit's "room by a road"): every chain's deck, its ends trimmed, in a 128-stud grid
----------------------------------------------------------------------------------------
local NEARBY = {}
for _, ch in W.Chains do
	for i = 2, #ch.pts do
		local a, b = ch.pts[i - 1], ch.pts[i]
		if i == 2 and ch.trim0 then a += (b - a).Unit * ch.trim0 end
		if i == #ch.pts and ch.trim1 then b += (a - b).Unit * ch.trim1 end
		local s = { ax = a.X, az = a.Z, bx = b.X, bz = b.Z, full = ch.width / 2 }
		local reach = s.full + 48
		for gx = math.floor((math.min(a.X, b.X) - reach) / 128), math.floor((math.max(a.X, b.X) + reach) / 128) do
			for gz = math.floor((math.min(a.Z, b.Z) - reach) / 128), math.floor((math.max(a.Z, b.Z) + reach) / 128) do
				local key = gx * 4096 + gz
				NEARBY[key] = NEARBY[key] or {}
				table.insert(NEARBY[key], s)
			end
		end
	end
end
-- how far (x, z) is from the edge of the nearest deck (negative on one; math.huge where none is within ~48)
function W.roadGap(x: number, z: number): number
	local list = NEARBY[math.floor(x / 128) * 4096 + math.floor(z / 128)]
	if not list then return math.huge end
	local best = math.huge
	for _, s in list do
		local dx, dz = s.bx - s.ax, s.bz - s.az
		local u = math.clamp(((x - s.ax) * dx + (z - s.az) * dz) / (dx * dx + dz * dz), 0, 1)
		best = math.min(best, math.sqrt((s.ax + dx * u - x) ^ 2 + (s.az + dz * u - z) ^ 2) - s.full)
	end
	return best
end

----------------------------------------------------------------------------------------
-- 10_clear.lua: THE BED ON THE OLD BEACH. W.Beds: the road up's line while it is on land (trees and lamps within its
-- deck + 12; none stand there, measured 2026-11-22) and the Coast highway's south barrier it breaks through at C133
-- (`leaves`: within 33 + NOSE of the line along its first straight; the pieces cut there laid again as copies outside).
-- W.BedProps (new, 2026-11-22, contract U1): the beach's own props in boxes (a unit = the folder's child the part is
-- in, taken whole when any of its parts reaches into the box): the boardwalk's 330 studs centred on the road (its Deck,
-- Post, Rail pieces and the two benches at (1972, 2280) and (2094, 2274): the user was told "about 330 studs of
-- boardwalk"), and the beach props the contract lists in the stretch measured (x 1,870 .. 2,130): the two umbrellas at
-- (1968, 2333) and (2003, 2332), the hut at (1903, 2347) and the palm at (1897, 2294). Every one goes to
-- ServerStorage.MXRemoved.SkyBeds and comes back on "undo". The Coast lamp at (2049, 2186) stands outside the north
-- barrier, nowhere near the exit and merge lanes (which run on the south carriageway): it stays.
----------------------------------------------------------------------------------------
do
	local bedPts = { C133, P1 }
	for i = 1, iSpur do table.insert(bedPts, upPts[i]) end
	W.Beds = { { name = "SkyRoadStub0", pts = bedPts, leaves = { "Roads", "Coast" }, across = HW.width / 2 + NOSE, half = HW.width / 2 } }
	W.BedProps = {
		{ path = { "Coast", "Boardwalk" }, box = { x0 = 1835, x1 = 2165, z0 = 2240, z1 = 2300 } },
		{ path = { "Coast", "Beach" }, box = { x0 = 1950, x1 = 2090, z0 = 2240, z1 = 2420 } }, -- (the planning session, 2026-11-22: only what stands in the road's way: the umbrellas at (1968, 2333) and (2003, 2332); the hut, the palm and the other umbrellas stay: the user was told "2 beach umbrellas and a bench")
	}
	W.TallestInBeds = true
end

----------------------------------------------------------------------------------------
-- THE HANGERS (for U2: `_G.MX_SKY_HANG = W.Hang` before 30_skyrock.lua runs): where the turn has no piers (over y 120)
-- until it reaches y 400, every 180 studs along the line, a point on the top of its INNER barrier (the side toward the
-- city: the turn's right), from which U2 draws a cable up to the rock's underside. The turn over y 400 (the circle's
-- last stretch, the hairpin, the way to the rim) is 20 or less under the slab, held at the rim.
----------------------------------------------------------------------------------------
do
	W.Hang = {}
	local s0 = upS[iPier]
	local s = s0
	while true do
		local y = profileAt(s)
		if y > 400 then break end
		local a, b = pointAt(s - 1), pointAt(s + 1)
		local right = flat(b - a).Unit:Cross(Vector3.yAxis)
		local p = a:Lerp(b, 0.5) + right * (HW.width / 2 + 1)
		table.insert(W.Hang, V3(p.X, y + W.TOP + 3.2, p.Z))
		s += 180
	end
end

----------------------------------------------------------------------------------------
-- (90_check.lua "count") where a player stands: the city's middle, the landing, the turn's foot, the junction
----------------------------------------------------------------------------------------
W.Spots = {
	{ "Cloud Nine's middle", V3(CX, DECK, CZ) }, { "the landing A", LAND }, { "the turn's foot", V3(2000, 0, TURN.foot) },
	{ "the Coast junction (C133)", C133 },
}

----------------------------------------------------------------------------------------
-- THE MAPS (75_map.lua; 94_map_check.lua measures them): the sea there is drawn already (south's and the mainland's
-- maps), so this region draws no sea and no shore (`over` empty, `shore` with no corners); it adds the city's paving
-- (the grid's `paved`: drawn over the sea), CLOUD NINE at the city's centre and the road up's name. Between --[[MXSKB]] ..
-- --[[MXSKE]]. Its bounds are laid over the line that stands (`overBounds`; the world's box: the numbers stay). Its
-- buildings are not listed here: south's W.Map.buildings takes every C2Rect model under Map.MXBuildings (a south
-- "apply" draws them).
----------------------------------------------------------------------------------------
W.Map = {
	marks = "MXSK", row = "MX SKY", shore = { corners = {}, round = 0 }, convex = true, overBounds = true, over = {},
	name = { id = "CloudNine", label = "CLOUD NINE", x = CX, z = CZ },
	roads = { { "SkyRoadStub0", "Sky Road" }, { "SkyRoad", "Sky Road" }, { "SkyTurnLow", "Sky Road" }, { "SkyTurnHigh", "Sky Road" }, { "SkyRoadStub1", "Sky Road" } },
	check = {
		at = { { "Downtown", 0, 0, true }, { "Cloud Nine's middle", CX, CZ, false } },
		need = { { "Cloud Nine's middle", CX, CZ }, { "the turn's south point", CX, CZ + TURN.r }, { "the islet", 2260, 3300 } },
		highway = "SkyRoad", street = "SKSt1_1",
	},
}

----------------------------------------------------------------------------------------
-- THE LAYOUT'S OWN CHECKS: names (MXSK..., unique, each node at one place), every deck piece 12 or longer, the city's
-- streets level, no two decks overlapping but where they meet at a node (there one is trimmed to the other's edge or
-- lies under it), every street and the ring on the slab 46 or more inside the rim (its deck's edge)
----------------------------------------------------------------------------------------
do
	local where = {}
	for _, ch in W.Chains do
		assert(#ch.pts == #ch.nodes, ch.name .. ": pts / nodes")
		assert(ch.traffic == false, ch.name .. ": AI traffic is not for this phase")
		for i, n in ch.nodes do
			assert(n == "C133" or string.sub(n, 1, 4) == "MXSK", "a node outside the region's prefix: " .. n)
			local p = ch.pts[i]
			if where[n] then
				assert((where[n] - p).Magnitude < 0.01, "node " .. n .. " stands at two places")
			else
				where[n] = p
			end
		end
		for i = 2, #ch.pts do
			assert((flat(ch.pts[i]) - flat(ch.pts[i - 1])).Magnitude >= 12, ch.name .. ": a deck piece under 12 studs at " .. ch.nodes[i])
		end
		if ch.district then
			for _, p in ch.pts do
				assert(p.Y == DECK, ch.name .. ": the city's streets are level at y 420")
				assert(ovalD(p.X, p.Z) <= -(ch.width / 2 + 46), ch.name .. ": a street within 46 of the rim at " .. tostring(p))
			end
		end
	end
	assert(where.C133 and (where.C133 - C133).Magnitude < 1e-6)
	-- decks: no two overlap (flat) unless they share a node within their two half widths + 60 of the overlap
	local segs = {}
	for _, ch in W.Chains do
		for i = 2, #ch.pts do
			local a, b = flat(ch.pts[i - 1]), flat(ch.pts[i])
			if i == 2 and ch.trim0 then a += (b - a).Unit * ch.trim0 end
			if i == #ch.pts and ch.trim1 then b += (a - b).Unit * ch.trim1 end
			table.insert(segs, { a = a, b = b, half = ch.width / 2, ch = ch, y = (ch.pts[i - 1].Y + ch.pts[i].Y) / 2, i = i })
		end
	end
	local function shares(c1: any, c2: any, p: Vector3, reach: number): boolean
		for _, n in c1.nodes do
			if table.find(c2.nodes, n) and (flat(where[n]) - p).Magnitude <= reach then return true end
		end
		return false
	end
	for i = 1, #segs do
		local p = segs[i]
		for k = i + 1, #segs do
			local q = segs[k]
			if p.ch == q.ch then continue end
			if math.abs(p.y - q.y) > 30 then continue end -- (the turn passes the level road 30+ higher only far from it)
			local reach = p.half + q.half
			if math.min(q.a.X, q.b.X) - math.max(p.a.X, p.b.X) > reach or math.min(p.a.X, p.b.X) - math.max(q.a.X, q.b.X) > reach
				or math.min(q.a.Z, q.b.Z) - math.max(p.a.Z, p.b.Z) > reach or math.min(p.a.Z, p.b.Z) - math.max(q.a.Z, q.b.Z) > reach then
				continue
			end
			local best, near = math.huge, p.a
			for _, c in { { q.a, p.a, p.b }, { q.b, p.a, p.b }, { p.a, q.a, q.b }, { p.b, q.a, q.b } } do
				local dd = segD(c[2], c[3], c[1].X, c[1].Z)
				if dd < best then best, near = dd, c[1] end
			end
			-- (crossing segments)
			local function side(o: Vector3, a: Vector3, b: Vector3): number return (a.X - o.X) * (b.Z - o.Z) - (a.Z - o.Z) * (b.X - o.X) end
			if side(p.a, p.b, q.a) * side(p.a, p.b, q.b) < 0 and side(q.a, q.b, p.a) * side(q.a, q.b, p.b) < 0 then best = 0 end
			assert(best >= reach - 0.01 or shares(p.ch, q.ch, near, reach + 60), ("decks overlap: %s and %s near (%.0f, %.0f)"):format(p.ch.name, q.ch.name, near.X, near.Z))
		end
	end
end
-- (the report) the numbers worked out above
W.Report = {
	grade = grade, sClimb = sClimb, sTop = sTop, sEnd = sEnd, marks = marks, th1 = math.deg(th1), th2 = math.deg(th2 - TWO),
	K1 = K1, K2 = K2, hairC = hairC, T1 = T1, U = U, P1 = P1, P2 = P2, bendC = bendC, iPier = iPier, ringVerts = #ringPts - 1,
	junctions = JUNCS,
}
return W
