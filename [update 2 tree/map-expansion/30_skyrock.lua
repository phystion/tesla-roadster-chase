-- map-expansion/30_skyrock.lua: CLOUD NINE'S FLOATING ROCK, ITS CLOUDS, THE JUMP RUNWAY AND THE LANDING ISLET
-- (contracts/U2_sky_rock.md). The user, 2026-11-21 / 22: "Its own floating city"; on sky_city_plan.png the streets "420
-- up", the road "One rising turn round it", the base "A floating rock island" ("A chunk of rock with a tapered underside,
-- clouds round its rim. Few big parts, reads clearly from the ground."), the name CLOUD NINE; of the cloud: "not sure if
-- you put clouds in the floating city yet \"71885479\"" (in the place as ServerStorage.MXKit.Cloud).
-- Everything here is plain parts made by code (the cloud is the only asset), in ONE folder: Map.MXLand.SkyRock.
--   Slab    the city's ground: an oval (half-axes 620 x 500 about (2000, 4700)) whose edge is the rim's centre line, top
--           level at 419.8, 8 thick, Pavement, laid as east-west strips (a block and a flat triangle at each end: the
--           triangles' long sides ARE the rim's chords), so the pieces tile it exactly: no overlap, no gap, no two top
--           faces over each other. A notch 90 wide (x 1955 .. 2045) runs in from the north rim to z 4300: the road up
--           arrives there (U1's) and nothing of this file stands over it; its floor is a rock block under the road.
--   Rim     a stone parapet 3.5 over the slab, 3 thick, in straight pieces of ~68 standing on the slab's edge (outer face
--           1.6 outside the oval at the corners, never inside it), open at the notch and at the runway's mouth (x 1985 ..
--           2015). Neighbours' tops and bottoms stand 0.04 apart (they overlap at the joints). Not breakable: a wall.
--   Rock    five strata: rings of big blocks, each block tangent to the oval scaled 1.00 / 0.90 / 0.68 / 0.44 / 0.21 (the
--           lower four each block +-3.5 % of that, so no step is a true ring), so each stratum steps in from the one
--           above; the lower ones lean in more as they go down; each ring is hung under the one above (its top edge put a
--           few studs into that rock, measured by rays at the plan), so every step is closed; each block runs past its
--           corner far enough to close the joint as far in as the step can be seen. A ragged point of five hanging blocks
--           to y ~160, three hanging spurs, three ledges on the cliff, a prow under the runway, the notch's floor. Slate
--           in one tone for the cliff and the upper strata, Basalt in a darker one for the two lowest strata, the point
--           and the spurs. Only the big blocks cast shadows.
--   Runway  from the ring street's mouth (z 5100, or the south edge of a street deck that already stands there) due south
--           to z 5400, 30 wide, its top at 420.4 (the streets' decks'), low kerbs, a lit edge at its end (a flat band on
--           top, a strip on the end face), no wall across.
--   Islet   at sea level round (2260, 3300): a round sand plateau (radius 110) whose flat top is at 0.4 but round U1's
--           spur street's last 30 studs (x 2150 .. 2180, deck top 0.4: one face would flicker on the other), where it is
--           0.3 under that deck and 2 round it; six round terraces down into the sea floor (-22); a target of three flat
--           lit rings, the bull's-eye 20 across.
--   Lights  16 small warm strips on the cliff under the rim, a PointLight on 12 (not on the four facing away from the
--           mainland); the target's bull's-eye and the runway's end carry one each: 14 lights.
--   Cables  _G.MX_SKY_HANG = { Vector3, ... } (optional, U1's points on the road up): one slender cable, not solid, from
--           each point straight up to the nearest place of the rock's underside or rim with a clear line to it; one whose
--           line would cross the road's tube elsewhere, the low bend or the landing is dropped. None without the list.
--           (_G.MX_SKY_ROAD = { { Vector3, ... }, ... }, the road's centre lines, optional: then the tube is the real one.)
--   Clouds  ~40 copies of ServerStorage.MXKit.Cloud (read at run time, scaled by Model:ScaleTo to 90 .. 240 across) in a
--           loose belt round the rock outside the road's turn, a few between the rim and the turn, five under the rock;
--           not solid, not queried, no shadows, anchored; one seeded generator, so every run lays the same.
-- C.run("30_skyrock.lua", mode): "dry" (the plan, nothing written) | "apply" (undo, build, then the checks) | "undo" |
-- "check" (the checks on what stands). Region "sky" only: _G.MX_REGION = "sky". Nothing outside Map.MXLand.SkyRock is
-- written (no terrain, no road part, no other folder), so "undo" is that folder gone. Run it after U1's roads (the
-- runway starts at the south edge of the ring street's deck when one stands at (2000, 5100)); run "apply" again after any
-- change of theirs there.
local C, mode = ...
assert(mode == "dry" or mode == "apply" or mode == "undo" or mode == "check", "mode: dry | apply | undo | check")
assert(C.region == "sky", ("30_skyrock.lua builds the sky region only: _G.MX_REGION = \"sky\" (the region is %s)"):format(tostring(C.region)))
local map = C.map
local L = C.lib()
local V3 = Vector3.new
local Y = V3(0, 1, 0)
local CS = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local RGB = Color3.fromRGB
local MAT = Enum.Material
local NAME = "SkyRock"
local land = map:FindFirstChild("MXLand")
-- (an "apply" with its checks can outlast the MCP call's waiter (~30 s): its phase and its whole answer are kept in
-- _G.MX_SkyRock { mode, phase, finished, result } for a later short call to read)
local state = { mode = mode, phase = "start", finished = false, result = nil :: string? }
_G.MX_SkyRock = state
local function done(text: string): string
	state.result, state.finished, state.phase = text, true, "done"
	return text
end

----------------------------------------------------------------------------------------
-- UNDO: the folder gone (nothing else of the place was changed)
----------------------------------------------------------------------------------------
local function undo(): string
	local f = land and land:FindFirstChild(NAME)
	if not f then return "nothing of Map.MXLand." .. NAME .. " stood" end
	local n = 0
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then n += 1 end
	end
	f:Destroy()
	return ("Map.MXLand.%s removed (%d parts with its clouds)"):format(NAME, n)
end
if mode == "undo" then
	C.waypoint("Before MX sky rock (undo)")
	local r = undo()
	C.waypoint("MX sky rock (undo)")
	return done("undo: " .. r)
end
state.phase = "plan"

----------------------------------------------------------------------------------------
-- THE FIXED NUMBERS (contract U2, shared with U1: never change one)
----------------------------------------------------------------------------------------
local CX, CZ = 2000, 4700 -- the city's centre
local A, B = 620, 500 -- the oval's half-axes (x, z)
local TOP = 419.8 -- the slab's top
local DECK = 420.4 -- a street deck's top up there (node y 420 + W.TOP 0.4): the runway's
-- the road up's turn: a circle of radius 760 about the centre, starting at its north point at y 0 and coming back there at
-- about 400 (420: U1), at 9.5 % or less, clockwise (U1); nothing of this file in the tube of radius 60 round it. Its
-- height at an angle is U1's; what the contract's own rules leave possible there is below (TURN); the clouds keep out of
-- the whole ring r 700 .. 820 at every height (TUBE)
local TUBE = { r0 = 700, r1 = 820, y0 = -60, y1 = 460 }
local TURN = { R = 760, half = 60, g = 0.095, yEnd = { 390, 425 } }
local NOTCH = { half = 45, z0 = 3940, z1 = 4300 } -- the arrival along x 2000: nothing of this file over it
local RUN = { half = 15, z0 = 5100, z1 = 5400 } -- the jump runway
local ISLET = { x = 2260, z = 3300, r = 110, top = 0.4 } -- the landing islet
local SPUR = { x = 2180, z = 3300, half = 18 } -- U1's 36-wide street ends here, its deck's top at 0.4
local SEA_FLOOR = -22 -- the south sea's floor (the layouts' W.FLOOR)
-- (2026-11-22, added by the planning session after U1: facts of the finished roads layout; reports/U2.md, STATE)
-- the turn runs CLOCKWISE (the city on the car's right) and crosses x 2000 at the south with its deck's top at y 223,
-- under the runway's line; before the circle the road makes a low left bend of radius 400 (BEND, under y 100); after the
-- turn it is level at y 420 through a hairpin of radius 86 into the notch (LANDING: outside the rock nothing of this file
-- there); the parachute shop's lot on the slab (LOT, phase 2: nothing of this file over the slab there)
local BEND = { x0 = 1960, x1 = 2300, z0 = 3570, z1 = 4030, y1 = 100 }
local SOUTH = { x0 = 1940, x1 = 2060, z0 = 5340, z1 = 5530, y1 = 400 } -- nothing of the runway lower than y 400 here
local LOT = { x0 = 2046, x1 = 2106, z0 = 4660, z1 = 4720 }
local LANDING = { x0 = 1900, x1 = 2100, z0 = 3900, z1 = 4320, y0 = 400, y1 = 440, out = 15 } -- (out: beyond the oval by more)

----------------------------------------------------------------------------------------
-- MY NUMBERS
----------------------------------------------------------------------------------------
local SLAB_T = 8 -- the slab from 411.8 to 419.8
-- the parapet: h over the slab, t thick, down = how far its foot goes under the slab's top (into the slab and the rock
-- rim outside it), off = its centre line's corners lie this far outside the oval (so its outer face, 1.5 further out,
-- clears the oval by at least 0.1 at a chord's middle), chord = the longest piece (40 .. 70 asked), alt = neighbours 0.04
-- apart, trim = a piece at an opening ends this far short of it
local RIM = { h = 3.5, t = 3, down = 2.3, off = 0.1, chord = 69.5, alt = 0.04, trim = 0.3 }
-- the notch's floor (the top of a rock block under the arrival), from the cliff (z 4199.5) to z 4310: (2026-11-22, after
-- U1) the road comes in LEVEL at y 420 (its deck 418.4 .. 420.4), so the floor lies 0.9 .. 1.2 under the deck's underside
-- (417.2 rising to 417.5: never level, never in one plane with anything): the strips between the road's barriers and the
-- notch's walls are a shallow shelf 3 under the road, not a trench; and it stands over the slab's underside (411.8), so
-- the notch's end wall is whole. (If the arrival ever climbs into the notch again, lower this line under its deck.)
local NFLOOR = { z0 = 4199.5, y0 = 417.2, z1 = 4310, y1 = 417.5 }
local function floorTop(z: number): number
	return NFLOOR.y0 + (z - NFLOOR.z0) * (NFLOOR.y1 - NFLOOR.y0) / (NFLOOR.z1 - NFLOOR.z0)
end
-- the strata: s = the oval's scale at a block's top outer edge (each block at s x 1 +- jit, so the steps are not rings),
-- o = pushed out along the normal, n = blocks, D = depth (inward: each ring's inner edge lies inside the next one's outer
-- face at any jitter), H = height, lean = the outer face leans in by this many degrees going down, yaw / pitch = turned at
-- random by up to this many degrees, tread = how far in a joint must be closed (the step under the ring + 20), over = how
-- far the top edge goes into the rock above
local RINGS = {
	{ s = 1.00, o = 3, n = 22, D = 135, H = { 46, 52 }, lean = { 0, 0 }, yaw = 1.8, pitch = 0.2, tread = 110, look = "rock" },
	{ s = 0.90, o = 0, n = 17, D = 185, H = { 48, 60 }, lean = { 3, 8 }, yaw = 3, pitch = 3, tread = 165, over = { 3, 6 }, jit = 0.035, look = "rock" },
	{ s = 0.68, o = 0, n = 16, D = 185, H = { 48, 60 }, lean = { 6, 11 }, yaw = 4, pitch = 4, tread = 175, over = { 3, 6 }, jit = 0.035, look = "rock" },
	{ s = 0.44, o = 0, n = 12, D = 175, H = { 46, 58 }, lean = { 9, 15 }, yaw = 5, pitch = 4.5, tread = 170, over = { 3, 6 }, jit = 0.035, look = "dark" },
	{ s = 0.21, o = 0, n = 6, D = 200, H = { 42, 54 }, lean = { 10, 18 }, yaw = 7, pitch = 5, tread = 60, over = { 3, 6 }, jit = 0.035, look = "dark" },
}
local S1_SPAN = 80 -- the top stratum's ring runs from x +80 at the notch's east round to x -80 (two flanks lie between)
local POINT_TIP = 160 -- the lowest point's height
local LIGHT_Y = 414.5 -- the night strips: 5 under the rock rim's top
-- (between the oval + 40 and the road's ring only the north and south sides have room, and little: most of the belt is
-- outside the ring)
local CLOUDS = { outer = 34, inner = 7, under = 6 } -- tried for; the checks say how many found room (36 .. 44 asked)

----------------------------------------------------------------------------------------
-- LOOKS: one tone per material (the user's rule: depth by shape, never painted shading)
----------------------------------------------------------------------------------------
local GREY = RGB(120, 122, 126)
local LOOK = {
	slab = { Material = MAT.Pavement, Color = RGB(190, 182, 166) },
	rim = { Material = MAT.Limestone, Color = RGB(212, 202, 182) },
	rock = { Material = MAT.Slate, Color = RGB(134, 122, 108) },
	dark = { Material = MAT.Basalt, Color = RGB(88, 81, 76) },
	road = { Material = MAT.Concrete, MaterialVariant = "DP Road Wet", Color = RGB(82, 82, 84) },
	cable = { Material = MAT.Metal, Color = RGB(58, 62, 68) },
	plate = { Material = MAT.SmoothPlastic, Color = RGB(24, 26, 30) },
}
local WARM, RED, WHITE, AMBER = RGB(255, 200, 140), RGB(224, 49, 59), RGB(240, 232, 214), RGB(255, 176, 72)
-- the islet's sand: the beach's colour (a part named Sand on the beach, Map.Coast: a part of that name elsewhere may be
-- anything), else the contract's; the terrain's own sand colour is printed beside it (the beach itself is terrain)
local sandColor, sandFrom = RGB(226, 206, 150), "RGB(226, 206, 150): no part named Sand in Map.Coast"
do
	local coast = map:FindFirstChild("Coast")
	local s = coast and coast:FindFirstChild("Sand", true)
	if s and s:IsA("BasePart") then
		sandColor, sandFrom = s.Color, ("the colour of %s"):format(s:GetFullName())
	end
	local ok, tc = pcall(function()
		return workspace.Terrain:GetMaterialColor(Enum.Material.Sand)
	end)
	if ok and typeof(tc) == "Color3" then
		sandFrom ..= (" (the terrain's sand: RGB(%d, %d, %d))"):format(math.floor(tc.R * 255 + 0.5), math.floor(tc.G * 255 + 0.5), math.floor(tc.B * 255 + 0.5))
	end
end
LOOK.sand = { Material = MAT.Sand, Color = sandColor }

----------------------------------------------------------------------------------------
-- ONE seeded generator (Park-Miller): plain arithmetic, so a plain Luau and Studio draw the same numbers and the plan
-- printed offline is the one Studio builds
----------------------------------------------------------------------------------------
local function newRng(seed: number): any
	local r = { s = seed % 2147483647 }
	if r.s <= 0 then r.s += 2147483646 end
	function r.num(a: number, b: number): number
		r.s = (r.s * 16807) % 2147483647
		return a + (b - a) * (r.s / 2147483647)
	end
	return r
end

----------------------------------------------------------------------------------------
-- GEOMETRY: the oval; a part record { class, shape, cf, size } and what can be asked of one (is a point in it, where a
-- ray enters it, points of its surface, does a box overlap it); the same maths in the plan and in the checks
----------------------------------------------------------------------------------------
-- a point of the oval scaled by s, pushed o along its outward normal (x, z from the centre; t = 0 east, pi / 2 south)
local function ell(t: number, s: number, o: number): (number, number)
	local c, si = math.cos(t), math.sin(t)
	local x, z = A * s * c, B * s * si
	if o ~= 0 then
		local nx, nz = c / A, si / B
		local m = math.sqrt(nx * nx + nz * nz)
		x += nx / m * o
		z += nz / m * o
	end
	return x, z
end
local function normalAt(t: number): Vector3
	local nx, nz = math.cos(t) / A, math.sin(t) / B
	local m = math.sqrt(nx * nx + nz * nz)
	return V3(nx / m, 0, nz / m)
end
-- a curve's points by arc length
local function arcOf(f: (number) -> (number, number), t0: number, t1: number, n: number): any
	local ts, ss = table.create(n + 1), table.create(n + 1)
	local px, pz = f(t0)
	ts[1], ss[1] = t0, 0
	for i = 1, n do
		local t = t0 + (t1 - t0) * i / n
		local x, z = f(t)
		ss[i + 1] = ss[i] + math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
		ts[i + 1] = t
		px, pz = x, z
	end
	return { ts = ts, ss = ss, total = ss[n + 1] }
end
local function tOf(arc: any, s: number): number
	local ss, ts = arc.ss, arc.ts
	local lo, hi = 1, #ss
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if ss[mid] <= s then lo = mid else hi = mid end
	end
	local u = if ss[hi] > ss[lo] then (s - ss[lo]) / (ss[hi] - ss[lo]) else 0
	return ts[lo] + (ts[hi] - ts[lo]) * math.clamp(u, 0, 1)
end
-- the t where the curve's x is x, between tA and tB (x monotonic there)
local function solveT(f: (number) -> (number, number), x: number, tA: number, tB: number): number
	local xa = f(tA)
	for _ = 1, 64 do
		local tm = (tA + tB) / 2
		local xm = f(tm)
		if (xm < x) == (xa < x) then
			tA, xa = tm, xm
		else
			tB = tm
		end
	end
	return (tA + tB) / 2
end
local function inOval(x: number, z: number, k: number?): boolean
	local q = k or 1
	return (x / (A * q)) ^ 2 + (z / (B * q)) ^ 2 <= 1
end
-- the distance from a point (relative) to the oval
local OVAL_PTS = table.create(720)
for i = 0, 719 do
	local t = i / 720 * 2 * math.pi
	OVAL_PTS[i + 1] = { A * math.cos(t), B * math.sin(t), t }
end
local function ovalDist(x: number, z: number): number
	local best, bt = math.huge, 0
	for _, p in OVAL_PTS do
		local d = (p[1] - x) ^ 2 + (p[2] - z) ^ 2
		if d < best then best, bt = d, p[3] end
	end
	local lo, hi = bt - 0.01, bt + 0.01
	for _ = 1, 40 do
		local m1, m2 = lo + (hi - lo) / 3, hi - (hi - lo) / 3
		local d1 = (A * math.cos(m1) - x) ^ 2 + (B * math.sin(m1) - z) ^ 2
		local d2 = (A * math.cos(m2) - x) ^ 2 + (B * math.sin(m2) - z) ^ 2
		if d1 < d2 then hi = m2 else lo = m1 end
	end
	local t = (lo + hi) / 2
	return math.sqrt((A * math.cos(t) - x) ^ 2 + (B * math.sin(t) - z) ^ 2)
end
-- a turn of deg degrees about an axis (Rodrigues; CFrame.fromMatrix only, as everywhere in this file)
local function turn(axis: Vector3, deg: number): CFrame
	local k = axis.Unit
	local a = math.rad(deg)
	local ca, sa = math.cos(a), math.sin(a)
	local function rot(v: Vector3): Vector3
		return v * ca + k:Cross(v) * sa + k * (k:Dot(v) * (1 - ca))
	end
	return CFrame.fromMatrix(V3(0, 0, 0), rot(V3(1, 0, 0)), rot(Y), rot(V3(0, 0, 1)))
end
-- a record of a standing part
local function recOf(p: BasePart): any
	local shape = "Block"
	if p:IsA("Part") and (p :: Part).Shape == Enum.PartType.Cylinder then shape = "Cylinder" end
	return { class = p.ClassName, shape = shape, cf = p.CFrame, size = p.Size, inst = p, name = p.Name }
end
-- is a local point inside the shape (a box, a wedge: y / Y - z / Z <= 0, a cylinder along X)? slack widens it
local function inLocal(r: any, l: Vector3, slack: number): boolean
	local h = r.size / 2
	if math.abs(l.X) > h.X + slack or math.abs(l.Y) > h.Y + slack or math.abs(l.Z) > h.Z + slack then return false end
	if r.class == "WedgePart" then
		return l.Y / r.size.Y - l.Z / r.size.Z <= slack / math.min(r.size.Y, r.size.Z)
	elseif r.shape == "Cylinder" then
		local rad = math.min(h.Y, h.Z) + slack
		return l.Y * l.Y + l.Z * l.Z <= rad * rad
	end
	return true
end
local function inRec(r: any, p: Vector3, slack: number?): boolean
	return inLocal(r, r.cf:PointToObjectSpace(p), slack or 0)
end
-- where a ray o + d t first ENTERS the part (0 < t <= tMax; none from inside, as Studio's rays), and that face's normal
local AX = { V3(1, 0, 0), V3(0, 1, 0), V3(0, 0, 1) }
local function rayRec(r: any, o: Vector3, d: Vector3, tMax: number): (number?, Vector3?)
	local lo, ld = r.cf:PointToObjectSpace(o), r.cf:VectorToObjectSpace(d)
	local h = r.size / 2
	local os, ds, hs = { lo.X, lo.Y, lo.Z }, { ld.X, ld.Y, ld.Z }, { h.X, h.Y, h.Z }
	local t0, t1, n0 = -math.huge, math.huge, nil
	local cyl = r.class ~= "WedgePart" and r.shape == "Cylinder"
	for k = 1, (if cyl then 1 else 3) do
		if math.abs(ds[k]) < 1e-12 then
			if math.abs(os[k]) > hs[k] then return nil, nil end
		else
			local ta, tb = (-hs[k] - os[k]) / ds[k], (hs[k] - os[k]) / ds[k]
			local na = -AX[k]
			if ta > tb then ta, tb, na = tb, ta, AX[k] end
			if ta > t0 then t0, n0 = ta, na end
			if tb < t1 then t1 = tb end
		end
	end
	if cyl then
		local rad = math.min(h.Y, h.Z)
		local a = ld.Y * ld.Y + ld.Z * ld.Z
		local b = 2 * (lo.Y * ld.Y + lo.Z * ld.Z)
		local c = lo.Y * lo.Y + lo.Z * lo.Z - rad * rad
		if a < 1e-12 then
			if c > 0 then return nil, nil end
		else
			local disc = b * b - 4 * a * c
			if disc < 0 then return nil, nil end
			local sq = math.sqrt(disc)
			local ta, tb = (-b - sq) / (2 * a), (-b + sq) / (2 * a)
			if ta > t0 then
				local q = lo + ld * ta
				t0, n0 = ta, V3(0, q.Y, q.Z).Unit
			end
			if tb < t1 then t1 = tb end
		end
	end
	if r.class == "WedgePart" then
		local f0 = lo.Y / r.size.Y - lo.Z / r.size.Z
		local f1 = ld.Y / r.size.Y - ld.Z / r.size.Z
		if math.abs(f1) < 1e-12 then
			if f0 > 0 then return nil, nil end
		elseif f1 > 0 then
			t1 = math.min(t1, -f0 / f1)
		else
			local tp = -f0 / f1
			if tp > t0 then t0, n0 = tp, V3(0, 1 / r.size.Y, -1 / r.size.Z).Unit end
		end
	end
	if t0 > t1 or t0 < 1e-6 or t0 > tMax or not n0 then return nil, nil end
	return t0, r.cf:VectorToWorldSpace(n0)
end
-- the first of `list` a ray meets
local function castList(list: { any }, o: Vector3, d: Vector3, tMax: number): (number?, any, Vector3?)
	local best, bestR, bestN = tMax, nil, nil
	for _, r in list do
		local t, n = rayRec(r, o, d, best)
		if t and t < best then best, bestR, bestN = t, r, n end
	end
	if not bestR then return nil, nil, nil end
	return best, bestR, bestN
end
-- the lowest rock of `list` over (x, z) (a ray up from far below), and where that solid ends going up
local function lowestAbove(list: { any }, x: number, z: number): (number?, number?)
	local t, r = castList(list, V3(x, -1000, z), Y, 3000)
	if not t then return nil, nil end
	local t2 = rayRec(r, V3(x, 2000, z), -Y, 4000)
	return -1000 + t, (if t2 then 2000 - t2 else nil)
end
-- points spread over those faces of a part whose outward normal (world) `keep` accepts (n x n per face)
local function surfacePoints(r: any, n: number, keep: (Vector3) -> boolean): { Vector3 }
	local out = {}
	local h = r.size / 2
	local function quad(nl: Vector3, c0: Vector3, ea: Vector3, eb: Vector3)
		if not keep(r.cf:VectorToWorldSpace(nl)) then return end
		for i = 0, n do
			for j = 0, n do table.insert(out, r.cf:PointToWorldSpace(c0 + ea * (i / n) + eb * (j / n))) end
		end
	end
	local function tri(nl: Vector3, c0: Vector3, ea: Vector3, eb: Vector3)
		if not keep(r.cf:VectorToWorldSpace(nl)) then return end
		for i = 0, n do
			for j = 0, n - i do table.insert(out, r.cf:PointToWorldSpace(c0 + ea * (i / n) + eb * (j / n))) end
		end
	end
	local SX, SY, SZ = V3(r.size.X, 0, 0), V3(0, r.size.Y, 0), V3(0, 0, r.size.Z)
	local m = V3(-h.X, -h.Y, -h.Z)
	if r.class == "WedgePart" then
		quad(V3(0, -1, 0), m, SX, SZ) -- bottom
		quad(V3(0, 0, 1), V3(-h.X, -h.Y, h.Z), SX, SY) -- back
		quad(V3(0, 1 / r.size.Y, -1 / r.size.Z).Unit, m, SX, V3(0, r.size.Y, r.size.Z)) -- the slope
		for _, sx in { -1, 1 } do tri(V3(sx, 0, 0), V3(sx * h.X, -h.Y, h.Z), SY, -SZ) end -- the two triangles
	else
		quad(V3(0, -1, 0), m, SX, SZ)
		quad(V3(0, 1, 0), V3(-h.X, h.Y, -h.Z), SX, SZ)
		quad(V3(0, 0, -1), m, SX, SY)
		quad(V3(0, 0, 1), V3(-h.X, -h.Y, h.Z), SX, SY)
		quad(V3(-1, 0, 0), m, SY, SZ)
		quad(V3(1, 0, 0), V3(h.X, -h.Y, -h.Z), SY, SZ)
	end
	return out
end
-- do two boxes overlap (separating axes)? (a wedge or a cylinder is taken as its box: a little more than it is)
local function boxesOverlap(cfA: CFrame, sA: Vector3, cfB: CFrame, sB: Vector3, gap: number?): boolean
	local axA = { cfA.RightVector, cfA.UpVector, cfA.LookVector }
	local axB = { cfB.RightVector, cfB.UpVector, cfB.LookVector }
	local hA, hB = { sA.X / 2, sA.Y / 2, sA.Z / 2 }, { sB.X / 2, sB.Y / 2, sB.Z / 2 }
	local d = cfB.Position - cfA.Position
	local axes = { axA[1], axA[2], axA[3], axB[1], axB[2], axB[3] }
	for i = 1, 3 do
		for j = 1, 3 do
			local c = axA[i]:Cross(axB[j])
			if c.Magnitude > 1e-6 then table.insert(axes, c.Unit) end
		end
	end
	for _, ax in axes do
		local ra, rb = 0, 0
		for i = 1, 3 do
			ra += hA[i] * math.abs(axA[i]:Dot(ax))
			rb += hB[i] * math.abs(axB[i]:Dot(ax))
		end
		if math.abs(d:Dot(ax)) > ra + rb + (gap or 0) then return false end
	end
	return true
end
-- points spread through a part (every `step` studs or less along each axis, at most 24 a side), inside its shape
local function lattice(r: any, step: number): { Vector3 }
	local out = {}
	local s = r.size
	local nx, ny, nz = math.clamp(math.ceil(s.X / step), 1, 24), math.clamp(math.ceil(s.Y / step), 1, 24), math.clamp(math.ceil(s.Z / step), 1, 24)
	for i = 0, nx do
		for j = 0, ny do
			for k = 0, nz do
				local l = V3((i / nx - 0.5) * s.X, (j / ny - 0.5) * s.Y, (k / nz - 0.5) * s.Z)
				if inLocal(r, l, 1e-6) then table.insert(out, r.cf:PointToWorldSpace(l)) end
			end
		end
	end
	return out
end
-- the zones nothing of this file may enter. The road's tube: the turn runs clockwise from its north point (after U1), so
-- at arc a = 760 x the clockwise angle from the north the road can only be between max(0, ~400 - 9.5 % of the arc left)
-- and min(~420, 9.5 % of a) (at the south that gives 163 .. 227: U1's deck top there is 223); a point is in the tube when
-- it is within 60 of the circle and of a height the road can have there. With _G.MX_SKY_ROAD (the road's real centre
-- lines, below) the checks use those instead.
local TURN_L = 2 * math.pi * TURN.R
local function inTube(p: Vector3): boolean
	local dx, dz = p.X - CX, p.Z - CZ
	local dr = math.sqrt(dx * dx + dz * dz) - TURN.R
	if math.abs(dr) >= TURN.half then return false end
	local reach = math.sqrt(TURN.half ^ 2 - dr * dr)
	local a = TURN.R * (math.atan2(dx, -dz) % (2 * math.pi))
	local lo = math.max(0, TURN.yEnd[1] - TURN.g * (TURN_L - a))
	local hi = math.min(TURN.yEnd[2], TURN.g * a)
	return p.Y > lo - reach and p.Y < hi + reach
end
local function inBox(p: Vector3, b: any): boolean
	return p.X > b.x0 and p.X < b.x1 and p.Z > b.z0 and p.Z < b.z1
end
local function inBend(p: Vector3): boolean
	return inBox(p, BEND) and p.Y < BEND.y1
end
local function inSouth(p: Vector3): boolean
	return inBox(p, SOUTH) and p.Y < SOUTH.y1
end
local function onLot(p: Vector3): boolean
	return inBox(p, LOT) and p.Y > TOP + 0.05
end
-- the landing's box outside the rock (more than 15 beyond the oval): where the hairpin runs
local function inLandingOut(p: Vector3): boolean
	if not (inBox(p, LANDING) and p.Y > LANDING.y0 and p.Y < LANDING.y1) then return false end
	local x, z = p.X - CX, p.Z - CZ
	return not inOval(x, z) and ovalDist(x, z) > LANDING.out
end
-- (2026-11-22) the road's real centre lines when the runner gives them: _G.MX_SKY_ROAD = { { Vector3, ... }, ... } (each
-- list one chain's points in order at node height, from layouts/sky.lua). Its straight down the notch's middle (x 2000,
-- z 3,940 .. 4,300) is the notch's rule, not the tube's: left out
local ROAD: { any }? = nil
do
	local list = _G.MX_SKY_ROAD
	if type(list) == "table" then
		ROAD = {}
		for _, chain in list do
			if type(chain) ~= "table" then continue end
			for i = 1, #chain - 1 do
				local a, b = chain[i], chain[i + 1]
				if typeof(a) == "Vector3" and typeof(b) == "Vector3" then
					local straight = math.abs(a.X - CX) < 2 and math.abs(b.X - CX) < 2 and math.min(a.Z, b.Z) >= NOTCH.z0 - 1
					if not straight then table.insert((ROAD :: { any }), { a = a, b = b }) end
				end
			end
		end
	end
end
local function nearRoad(p: Vector3, reach: number?): boolean
	local lim = TURN.half + (reach or 0)
	for _, s in (ROAD :: { any }) do
		local ab = s.b - s.a
		local u = math.clamp((p - s.a):Dot(ab) / math.max(ab:Dot(ab), 1e-9), 0, 1)
		if (s.a + ab * u - p).Magnitude < lim then return true end
	end
	return false
end
-- in the road's tube: the real one when given, else the clockwise turn's bounds
local function inRoadTube(p: Vector3): boolean
	if ROAD then return nearRoad(p) end
	return inTube(p)
end
-- the whole ring at any height (the clouds' rule)
local function inRing(p: Vector3): boolean
	local r = math.sqrt((p.X - CX) ^ 2 + (p.Z - CZ) ^ 2)
	return r > TUBE.r0 and r < TUBE.r1 and p.Y > TUBE.y0 and p.Y < TUBE.y1
end
local function inNotch(p: Vector3): boolean
	if math.abs(p.X - CX) >= NOTCH.half - 0.01 or p.Z <= NOTCH.z0 or p.Z >= NOTCH.z1 then return false end
	return p.Z < NFLOOR.z0 - 0.01 or p.Y > floorTop(p.Z) + 0.05
end
local function inRunwayLine(p: Vector3, z0: number): boolean
	return math.abs(p.X - CX) < RUN.half - 0.01 and p.Z > z0 + 0.01 and p.Z < RUN.z1 + 60 and p.Y > DECK + 0.1 and p.Y < 600
end
-- does an upright box's footprint (any height) cross an axis-aligned rectangle of the map (separating axes in plan)?
local function footprintCrosses(cf: CFrame, size: Vector3, x0: number, x1: number, z0: number, z1: number): boolean
	local c = cf.Position
	local r, l = cf.RightVector, cf.LookVector
	local hx, hz = size.X / 2, size.Z / 2
	local rx, rz = (x1 - x0) / 2, (z1 - z0) / 2
	local dx, dz = (x0 + x1) / 2 - c.X, (z0 + z1) / 2 - c.Z
	local function sep(ax: number, az: number): boolean
		local m = math.sqrt(ax * ax + az * az)
		ax, az = ax / m, az / m
		local pb = hx * math.abs(r.X * ax + r.Z * az) + hz * math.abs(l.X * ax + l.Z * az)
		local pr = rx * math.abs(ax) + rz * math.abs(az)
		return math.abs(dx * ax + dz * az) > pb + pr
	end
	return not (sep(1, 0) or sep(0, 1) or sep(r.X, r.Z) or sep(l.X, l.Z))
end

----------------------------------------------------------------------------------------
-- THE PLAN: every part as a record (nothing made yet)
----------------------------------------------------------------------------------------
local specs = {}
local function addPart(piece: string, class: string, name: string, cf: CFrame, size: Vector3, look: any, solid: boolean, shadow: boolean, extra: any?): any
	local s = { piece = piece, class = class, shape = (extra and extra.shape) or "Block", name = name, cf = cf, size = size, look = look,
		solid = solid, shadow = shadow, extra = extra or {} }
	table.insert(specs, s)
	return s
end
local warnings = {}
local function warn(s: string)
	table.insert(warnings, s)
end

-- THE RIM'S CENTRE LINE: the right half's corners (x, z from the centre) from the notch's east corner (x 45) round the
-- east to the runway mouth's east corner (x 15), equally spaced along the curve; the left half is its mirror
local function rimAt(t: number): (number, number)
	return ell(t, 1, RIM.off)
end
local tN = solveT(rimAt, NOTCH.half, -math.pi / 2, 0)
local tS = solveT(rimAt, RUN.half, 0, math.pi / 2)
local rimArc = arcOf(rimAt, tN, tS, 6000)
local nChord = math.ceil(rimArc.total / RIM.chord)
local right = table.create(nChord + 1)
for i = 0, nChord do
	local x, z = rimAt(tOf(rimArc, rimArc.total * i / nChord))
	right[i + 1] = { x, z }
end
right[1][1] = NOTCH.half
right[nChord + 1][1] = RUN.half
local NOTCH_END = NOTCH.z1 - CZ -- -400

-- THE SLAB: east-west strips between the corners' z (and the notch's end); each a block from the left chord to the right
-- one and a flat right triangle at each end whose long side is that chord
local function chainX(z: number): number
	for i = 1, #right - 1 do
		local a, b = right[i], right[i + 1]
		if z >= a[2] - 1e-9 and z <= b[2] + 1e-9 then
			if b[2] - a[2] < 1e-9 then return math.max(a[1], b[1]) end
			return a[1] + (b[1] - a[1]) * (z - a[2]) / (b[2] - a[2])
		end
	end
	error(("the rim's right half has no point at z %.3f"):format(z))
end
local slabArea, slabRects, slabTris = 0, 0, 0
local function slabRect(x0: number, x1: number, za: number, zb: number)
	local w, d = x1 - x0, zb - za
	if w < 0.02 or d < 0.02 then return end
	addPart("Slab", "Part", "Slab", CFrame.new(CX + (x0 + x1) / 2, TOP - SLAB_T / 2, CZ + (za + zb) / 2), V3(w, SLAB_T, d), LOOK.slab, true, false)
	slabArea += w * d
	slabRects += 1
end
-- a flat right triangle of slab (a WedgePart lying on its side): the right angle at R (relative), one leg a long along u1,
-- the other b long along u2. (A WedgePart's right angle is at local -Y +Z, its legs along +Y and -Z.)
local function slabTri(R: Vector3, u1: Vector3, a: number, u2: Vector3, b: number)
	if a < 0.02 or b < 0.02 then return end
	local yv, zv = u1, -u2
	local pos = V3(CX + R.X, TOP - SLAB_T / 2, CZ + R.Z) + u1 * (a / 2) + u2 * (b / 2)
	addPart("Slab", "WedgePart", "Slab", CFrame.fromMatrix(pos, yv:Cross(zv), yv, zv), V3(SLAB_T, a, b), LOOK.slab, true, false)
	slabArea += a * b / 2
	slabTris += 1
end
do
	local levels = {}
	for _, v in right do table.insert(levels, v[2]) end
	table.insert(levels, NOTCH_END)
	table.sort(levels)
	for k = 1, #levels - 1 do
		local za, zb = levels[k], levels[k + 1]
		if zb - za > 0.02 then
			local xa, xb = chainX(za), chainX(zb)
			local xi = math.min(xa, xb)
			if zb <= NOTCH_END + 1e-6 then
				-- north of the notch's end: the notch (|x| < 45) stays open
				slabRect(-xi, -NOTCH.half, za, zb)
				slabRect(NOTCH.half, xi, za, zb)
			else
				slabRect(-xi, xi, za, zb)
			end
			if math.abs(xa - xb) > 0.02 then
				for _, sx in { 1, -1 } do
					if xa < xb then
						slabTri(V3(sx * xa, 0, zb), V3(sx, 0, 0), xb - xa, V3(0, 0, -1), zb - za)
					else
						slabTri(V3(sx * xb, 0, za), V3(sx, 0, 0), xa - xb, V3(0, 0, 1), zb - za)
					end
				end
			end
		end
	end
end
-- the slab's outline (the rim's centre line with the notch) and its area, to prove the pieces tile it
local outline = {}
for _, v in right do table.insert(outline, { v[1], v[2] }) end
for i = #right, 1, -1 do table.insert(outline, { -right[i][1], right[i][2] }) end
table.insert(outline, { -NOTCH.half, NOTCH_END })
table.insert(outline, { NOTCH.half, NOTCH_END })
local outlineArea = 0
for i = 1, #outline do
	local a, b = outline[i], outline[i % #outline + 1]
	outlineArea += a[1] * b[2] - b[1] * a[2]
end
outlineArea = math.abs(outlineArea) / 2

-- THE RIM: one piece a chord, in ring order (the right half north to south, then the left half south to north)
local chords = {}
for i = 1, nChord do table.insert(chords, { a = right[i], b = right[i + 1] }) end
for i = nChord, 1, -1 do table.insert(chords, { a = { -right[i + 1][1], right[i + 1][2] }, b = { -right[i][1], right[i][2] } }) end
local function chordDir(ch: any): Vector3
	return V3(ch.b[1] - ch.a[1], 0, ch.b[2] - ch.a[2]).Unit
end
-- how far a piece runs past a shared corner so the two outer faces meet (the inner corner then overlaps)
local function rimExt(c1: any, c2: any): number
	local th = math.acos(math.clamp(chordDir(c1):Dot(chordDir(c2)), -1, 1))
	return RIM.t / 2 * math.tan(th / 2) + 0.05
end
local rimLens = {}
for j, ch in chords do
	local a, b = V3(ch.a[1], 0, ch.a[2]), V3(ch.b[1], 0, ch.b[2])
	local len = (b - a).Magnitude
	local u = (b - a) / len
	local opening0 = j == 1 or j == nChord + 1
	local opening1 = j == nChord or j == 2 * nChord
	local e0 = if opening0 then -RIM.trim else rimExt(chords[j - 1], ch)
	local e1 = if opening1 then -RIM.trim else rimExt(ch, chords[j + 1])
	local alt = (j % 2) * RIM.alt
	local y0, y1 = TOP - RIM.down - alt, TOP + RIM.h - alt
	local mid = (a + b) / 2 + u * ((e1 - e0) / 2)
	local cf = CFrame.fromMatrix(V3(CX + mid.X, (y0 + y1) / 2, CZ + mid.Z), u, Y, u:Cross(Y))
	addPart("Rim", "Part", ("Rim_%02d"):format(j), cf, V3(len + e0 + e1, y1 - y0, RIM.t), LOOK.rim, true, false,
		{ attrs = { Order = j, A = V3(CX + a.X, TOP, CZ + a.Z), B = V3(CX + b.X, TOP, CZ + b.Z), OpenBefore = opening0, OpenAfter = opening1 } })
	table.insert(rimLens, len)
end

-- THE ROCK
local rockRng = newRng(4700)
local rock = {} -- every rock record (for the rays of the plan, the cables, the clouds)
local strata = {} -- per stratum: its records and what dry prints
-- a rock block: the middle of its top outer edge at P (world), along tau (plan) from s0 to s1 studs, D deep, H tall, its
-- outer face leaning in by `lean` degrees going down, then turned by yaw (about the vertical through its middle), pitch
-- (about its outward normal) and roll (about tau)
local function rockBlock(P: Vector3, tau: Vector3, nOut: Vector3, s0: number, s1: number, D: number, H: number, lean: number, yaw: number, pitch: number, roll: number): (CFrame, Vector3)
	local b = math.rad(lean)
	local O = nOut * math.cos(b) - Y * math.sin(b)
	local U = Y * math.cos(b) + nOut * math.sin(b)
	local c = P + tau * ((s0 + s1) / 2) - O * (D / 2) - U * (H / 2)
	local cf = CFrame.fromMatrix(c, tau, U, tau:Cross(U)) -- (local -Z = O: the outer face is local z = -D / 2)
	local t = turn(Y, yaw) * turn(nOut, pitch) * turn(tau, roll)
	return CFrame.new(c) * t * (cf - cf.Position), V3(s1 - s0, H, D)
end
-- where line l1 (P + tau a) meets line l2, as the parameters along each
local function meet(l1: any, l2: any): (number, number)
	local dx, dz = l2.P.X - l1.P.X, l2.P.Z - l1.P.Z
	local cr = l1.tau.X * l2.tau.Z - l1.tau.Z * l2.tau.X
	return (dx * l2.tau.Z - dz * l2.tau.X) / cr, (dx * l1.tau.Z - dz * l1.tau.X) / cr
end
local function addRock(name: string, class: string, cf: CFrame, size: Vector3, look: any, shadow: boolean?, extra: any?): any
	local big = math.max(size.X, size.Y, size.Z) >= 100 or size.X * size.Y * size.Z >= 120000
	local s = addPart("Rock", class, name, cf, size, look, true, if shadow == nil then big else shadow, extra)
	table.insert(rock, s)
	return s
end
-- a ring's blocks from its tangent lines (open = S1, whose ends are the notch's flanks)
local function ringBlocks(k: number, lines: { any }, open: boolean, look: any): { any }
	local R = RINGS[k]
	local n = #lines
	for _, l in lines do
		l.s0, l.s1 = l.fixed0, l.fixed1
	end
	for j = 1, (if open then n - 1 else n) do
		local l, nx = lines[j], lines[j % n + 1]
		local a1, a2 = meet(l, nx)
		local dphi = math.acos(math.clamp(l.tau:Dot(nx.tau), -1, 1))
		local e = R.tread * math.tan(dphi / 2) + 4
		l.s1 = if l.fixed1 then l.fixed1 else a1 + e
		nx.s0 = if nx.fixed0 then nx.fixed0 else a2 - e
	end
	local list = {}
	for j, l in lines do
		local H = rockRng.num(R.H[1], R.H[2])
		local lean = if l.flank then 0 else rockRng.num(R.lean[1], R.lean[2])
		local yaw = if l.flank then 0 else rockRng.num(-R.yaw, R.yaw)
		local pitch = if l.flank then 0 else rockRng.num(-R.pitch, R.pitch)
		local roll = if l.flank then (if l.flank == "E" then 0.12 else -0.15) else 0
		local cf, size = rockBlock(V3(CX + l.P.X, 0, CZ + l.P.Z), l.tau, l.n, l.s0, l.s1, R.D, H, lean, yaw, pitch, roll)
		local lift
		if k == 1 then
			-- the top stratum: its highest top corner 0.25 .. 0.4 under the slab's top (the rock rim outside the parapet)
			local hi = -math.huge
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do hi = math.max(hi, cf:PointToWorldSpace(V3(sx * size.X / 2, size.Y / 2, sz * size.Z / 2)).Y) end
			end
			lift = TOP - 0.25 - rockRng.num(0, 0.15) - hi
		else
			-- hung under the stratum above: every point of its top outer edge `over` into the rock over it
			local over = rockRng.num(R.over[1], R.over[2])
			lift = -math.huge
			for i = 0, 8 do
				local p = cf:PointToWorldSpace(V3((i / 8 - 0.5) * size.X * 0.97, size.Y / 2, -size.Z / 2 + 0.5))
				local y0, y1 = lowestAbove(rock, p.X, p.Z)
				if y0 then
					lift = math.max(lift, y0 + over - p.Y)
				else
					warn(("stratum %d block %d: no rock over its top edge at (%.0f, %.0f)"):format(k, j, p.X, p.Z))
				end
			end
			if lift == -math.huge then lift = 0 end
		end
		cf += V3(0, lift, 0)
		local nm = if l.flank then ("Flank" .. l.flank) else ("S%d_%02d"):format(k, j)
		table.insert(list, addRock(nm, "Part", cf, size, look))
	end
	-- a stratum's top edge must lie inside the rock above it (not over its top): checked here, said by dry
	if k > 1 then
		local bad, first = 0, nil
		for _, s in list do
			for i = 0, 4 do
				local p = s.cf:PointToWorldSpace(V3((i / 4 - 0.5) * s.size.X * 0.9, s.size.Y / 2, -s.size.Z / 2 + 0.5))
				local _, y1 = lowestAbove(strata[k - 1].list, p.X, p.Z)
				if y1 and p.Y > y1 - 0.5 then
					bad += 1
					first = first or ("%s at (%.0f, %.1f, %.0f), %.1f over the top of the rock above there, %.0f from the middle"):format(s.name, p.X, p.Y, p.Z, p.Y - y1,
						math.sqrt((p.X - CX) ^ 2 + (p.Z - CZ) ^ 2))
				end
			end
		end
		-- (such a point stands in the rock's closed hollow: the check SHELL says whether anything of the hollow can be seen)
		if bad > 0 then warn(("stratum %d: %d points of its top edges stand over the rock above them, in the hollow (the first: %s)"):format(k, bad, first)) end
	end
	return list
end
local function stratumInfo(k: number, list: { any }): any
	local tops, keels = { math.huge, -math.huge }, { math.huge, -math.huge }
	for _, s in list do
		for _, sx in { -0.5, 0, 0.5 } do
			local t = s.cf:PointToWorldSpace(V3(sx * s.size.X, s.size.Y / 2, -s.size.Z / 2)).Y
			local b = s.cf:PointToWorldSpace(V3(sx * s.size.X, -s.size.Y / 2, -s.size.Z / 2)).Y
			tops = { math.min(tops[1], t), math.max(tops[2], t) }
			keels = { math.min(keels[1], b), math.max(keels[2], b) }
		end
	end
	return { k = k, list = list, tops = tops, keels = keels }
end

-- S1, the cliff: 22 blocks tangent to the oval + 3 from x +80 at the north-east round the east, south and west to x -80,
-- and between them and the notch two flanks along x, whose ends ARE the notch's walls (x 1954.5 and 2045.5)
do
	local R = RINGS[1]
	local function cur(t: number): (number, number)
		return ell(t, R.s, R.o)
	end
	local tE = solveT(cur, S1_SPAN, -math.pi / 2, 0)
	local tW = math.pi - tE
	local arc = arcOf(cur, tE, tW, 6000)
	local lines = { { P = V3(NOTCH.half + 0.5, 0, -501.6), tau = V3(1, 0, 0), n = V3(0, 0, -1), fixed0 = 0, flank = "E" } }
	for k = 1, R.n do
		local t = tOf(arc, arc.total * (k - 0.5) / R.n)
		local x, z = cur(t)
		local n = normalAt(t)
		table.insert(lines, { P = V3(x, 0, z), tau = V3(-n.Z, 0, n.X), n = n })
	end
	table.insert(lines, { P = V3(-NOTCH.half - 0.5, 0, -501.7), tau = V3(1, 0, 0), n = V3(0, 0, -1), fixed1 = 0, flank = "W" })
	strata[1] = stratumInfo(1, ringBlocks(1, lines, true, LOOK.rock))
end
-- the notch's floor: a block under the arrival, its top the line NFLOOR (rising south, under the road), 1.2 behind the
-- flanks' faces, its sides inside the flanks
do
	local len = NFLOOR.z1 - NFLOOR.z0
	local al = math.atan((NFLOOR.y1 - NFLOOR.y0) / len)
	local zAx = V3(0, math.sin(al), math.cos(al))
	local yAx = V3(0, math.cos(al), -math.sin(al))
	local H = 44
	local topMid = V3(CX, (NFLOOR.y0 + NFLOOR.y1) / 2, (NFLOOR.z0 + NFLOOR.z1) / 2)
	local s = addRock("NotchFloor", "Part", CFrame.fromMatrix(topMid - yAx * (H / 2), V3(1, 0, 0), yAx, zAx), V3(2 * (NOTCH.half + 5), H, len / math.cos(al)), LOOK.rock)
	table.insert(strata[1].list, s)
end
-- S2 .. S5: closed rings, each hung under the one above
for k = 2, #RINGS do
	local R = RINGS[k]
	local function cur(t: number): (number, number)
		return ell(t, R.s, R.o)
	end
	local t0 = rockRng.num(0, 2 * math.pi)
	local arc = arcOf(cur, t0, t0 + 2 * math.pi, 6000)
	local lines = {}
	for j = 1, R.n do
		local t = tOf(arc, arc.total * (j - 0.5) / R.n)
		local x, z = ell(t, R.s * (1 + rockRng.num(-R.jit, R.jit)), R.o)
		local n = normalAt(t)
		lines[j] = { P = V3(x, 0, z), tau = V3(-n.Z, 0, n.X), n = n }
	end
	strata[k] = stratumInfo(k, ringBlocks(k, lines, false, if R.look == "dark" then LOOK.dark else LOOK.rock))
end
-- a block hung from the rock in `from`: at plan point (x, z), size, tilted `tilt` degrees about a horizontal axis at
-- azimuth `az`; lifted so every top corner is `embed` into the rock over it
local function hang(from: { any }, x: number, z: number, size: Vector3, az: number, tilt: number, yaw: number, embed: number, what: string?): (CFrame, number)
	local axis = V3(math.cos(math.rad(az)), 0, math.sin(math.rad(az)))
	local cf = CFrame.new(x, 0, z) * turn(axis, tilt) * turn(Y, yaw)
	local lift = -math.huge
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = cf:PointToWorldSpace(V3(sx * size.X / 2 * 0.92, size.Y / 2, sz * size.Z / 2 * 0.92))
			local y0 = lowestAbove(from, p.X, p.Z)
			if y0 then
				lift = math.max(lift, y0 + embed - p.Y)
			elseif what then
				warn(what .. (": a top corner at (%.0f, %.0f) has no rock over it"):format(p.X, p.Z))
			end
		end
	end
	if lift == -math.huge then lift = 0 end
	cf += V3(0, lift, 0)
	local low = math.huge
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do low = math.min(low, cf:PointToWorldSpace(V3(sx * size.X / 2, sy * size.Y / 2, sz * size.Z / 2)).Y) end
		end
	end
	return cf, low
end
-- THE POINT: five blocks under the middle, three in a chain (each hung from the one above; their heights scaled so the
-- lowest corner comes to POINT_TIP) and two shorter ones beside it, leaning out
local pointInfo = {}
do
	local base = { V3(86, 70, 80), V3(58, 56, 54), V3(36, 44, 34) }
	local chain = { { x = CX + 10, z = CZ - 8, az = 30, tilt = 8, yaw = 12, embed = 14 },
		{ x = 0, z = 0, az = 70, tilt = 13, yaw = -20, embed = 11, off = V3(5, 0, 4) },
		{ x = 0, z = 0, az = 160, tilt = 10, yaw = 35, embed = 9, off = V3(-4, 0, 3) } }
	local function build(scale: number, last: boolean): ({ any }, number)
		local made, low = {}, math.huge
		local from = strata[#RINGS].list
		local px, pz = chain[1].x, chain[1].z
		for i, c in chain do
			local size = V3(base[i].X, base[i].Y * scale, base[i].Z)
			local cf, lo = hang(from, px, pz, size, c.az, c.tilt, c.yaw, c.embed, if last then "the point" else nil)
			table.insert(made, { cf = cf, size = size, class = "Part", shape = "Block" })
			low = math.min(low, lo)
			-- the next one hangs under this one's lowest middle
			local bottom = cf:PointToWorldSpace(V3(0, -size.Y / 2, 0))
			local nxt = chain[i + 1]
			if nxt then
				px, pz = bottom.X + nxt.off.X, bottom.Z + nxt.off.Z
				from = { made[#made] }
			end
		end
		return made, low
	end
	local scale, made, low = 1, nil, nil
	for _ = 1, 8 do
		made, low = build(scale, false)
		local top = made[1].cf.Position.Y + made[1].size.Y / 2
		scale = math.clamp(scale * (top - POINT_TIP) / math.max(top - low, 1), 0.4, 3)
	end
	made, low = build(scale, true)
	for i, m in made do addRock("Point_" .. i, "Part", m.cf, m.size, LOOK.dark) end
	-- two more beside the chain, shorter, leaning out: the point's ragged shoulders
	local cf4, low4 = hang(strata[#RINGS].list, CX - 56, CZ + 40, V3(62, 66, 56), 250, 16, 60, 10, "the point")
	addRock("Point_4", "Part", cf4, V3(62, 66, 56), LOOK.dark)
	local cf5, low5 = hang(strata[#RINGS].list, CX + 58, CZ - 44, V3(44, 52, 40), 20, 19, -35, 9, "the point")
	addRock("Point_5", "Part", cf5, V3(44, 52, 40), LOOK.dark)
	pointInfo = { tip = math.min(low, low4, low5), scale = scale }
end
-- THE SPURS: three hanging from the steps' undersides (two blocks each, the lower one hung from the upper)
local spurInfo = {}
do
	-- (each under a step: between one stratum's keel and the next one's outer face)
	local spots = {
		{ t = -50, k = 0.79, up = V3(84, 62, 76), low = V3(52, 58, 48), az = 20, tilt = 10, az2 = 60, tilt2 = 16 },
		{ t = 175, k = 0.56, up = V3(72, 50, 66), low = V3(44, 46, 40), az = 110, tilt = 12, az2 = 140, tilt2 = 18 },
		{ t = 122, k = 0.79, up = V3(80, 58, 72), low = V3(50, 52, 46), az = 200, tilt = 9, az2 = 230, tilt2 = 15 },
	}
	for i, sp in spots do
		local x, z = ell(math.rad(sp.t), sp.k, 0)
		local cf1, _ = hang(rock, CX + x, CZ + z, sp.up, sp.az, sp.tilt, rockRng.num(-30, 30), 10, "spur " .. i)
		local s1 = addRock(("Spur_%d_a"):format(i), "Part", cf1, sp.up, LOOK.dark)
		local bottom = cf1:PointToWorldSpace(V3(0, -sp.up.Y / 2, 0))
		local cf2, low = hang({ s1 }, bottom.X, bottom.Z, sp.low, sp.az2, sp.tilt2, rockRng.num(-40, 40), 9, "spur " .. i)
		addRock(("Spur_%d_b"):format(i), "Part", cf2, sp.low, LOOK.dark, false)
		table.insert(spurInfo, { x = CX + x, z = CZ + z, tip = low })
	end
end
-- THE LEDGES: three shelves on the cliff, 26 out, 18 in, their tops near y 396, the outer edge 2.5 degrees lower
local ledgeInfo = {}
do
	local cliff = {}
	for _, s in strata[1].list do table.insert(cliff, s) end
	for i, sp in { { phi = 197, y = 397 }, { phi = 332, y = 394 }, { phi = 118, y = 399 } } do
		local d = V3(math.cos(math.rad(sp.phi)), 0, math.sin(math.rad(sp.phi)))
		local o = V3(CX, sp.y - 4, CZ) + d * 900
		local t, _, n = castList(cliff, o, -d, 1000)
		if t and n then
			local hit = o - d * t
			local nOut = V3(n.X, 0, n.Z).Unit
			local tau = V3(-nOut.Z, 0, nOut.X)
			local cf = CFrame.fromMatrix(hit + nOut * ((26 - 18) / 2), tau, Y, tau:Cross(Y))
			-- (tau x Y = -nOut: a turn of -2.5 about tau tips the top's normal outward, so the shelf falls away outward)
			cf = CFrame.new(cf.Position) * turn(tau, -2.5) * turn(nOut, rockRng.num(-1.5, 1.5)) * (cf - cf.Position)
			addRock("Ledge_" .. i, "Part", cf, V3(96, 8, 44), LOOK.rock, false)
			table.insert(ledgeInfo, { x = hit.X, z = hit.Z, y = sp.y })
		else
			warn(("ledge %d: no cliff met at %d degrees"):format(i, sp.phi))
		end
	end
end
-- THE PROW under the runway past the rim: a wedge 34 wide whose top lies 0.2 into the runway's deck and whose underside
-- rises from the cliff to its tip (z 5378), and two lower shoulders that widen it toward the cliff
do
	local R0 = V3(CX, DECK - 2 + 0.2, 5183)
	local function prowWedge(name: string, R: Vector3, depth: number, len: number, wide: number, yaw: number)
		local u1 = V3(0, -1, 0) -- down from the right angle (its top at the cliff)
		local u2 = (turn(Y, yaw) * CFrame.new()):VectorToWorldSpace(V3(0, 0, 1)) -- out toward the tip
		local yv, zv = u1, -u2
		local pos = R + u1 * (depth / 2) + u2 * (len / 2)
		return addRock(name, "WedgePart", CFrame.fromMatrix(pos, yv:Cross(zv), yv, zv), V3(wide, depth, len), LOOK.rock)
	end
	prowWedge("Prow", R0, 64, 195, 34, 0)
	prowWedge("ProwShoulderE", V3(CX + 22, DECK - 3.6, 5186), 52, 150, 30, -9)
	prowWedge("ProwShoulderW", V3(CX - 22, DECK - 3.4, 5186), 50, 146, 30, 9.5)
end
for k = 1, #RINGS do strata[k] = stratumInfo(k, strata[k].list) end

-- THE RUNWAY: where the ring street's deck ends (a deck at 420.4 over (2000, 5100) already standing: U1's), else z 5100
local function runwayStart(): (number, string)
	local roads = map:FindFirstChild("Roads")
	if not roads then return RUN.z0, "z 5100 (no Map.Roads)" end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { roads }
	local function deckAt(z: number): boolean
		for _, x in { CX - 12, CX, CX + 12 } do
			local r = workspace:Raycast(V3(x, DECK + 10, z), V3(0, -20, 0), params)
			if r and r.Position.Y > DECK - 0.15 then return true end
		end
		return false
	end
	if not deckAt(RUN.z0 + 0.25) then return RUN.z0, "z 5100: no street deck stands over (2000, 5100) yet" end
	local lo, hi = RUN.z0, RUN.z0 + 120
	if deckAt(hi) then return RUN.z0, "z 5100: A DECK STANDS OVER z 5100 .. 5220 THERE: LOOK" end
	for _ = 1, 30 do
		local m = (lo + hi) / 2
		if deckAt(m) then lo = m else hi = m end
	end
	return hi + 0.02, ("z %.2f, the south edge of the street deck that stands there"):format(hi)
end
local runZ0, runFrom = runwayStart()
do
	local len = RUN.z1 - runZ0
	addPart("Runway", "Part", "Runway", CFrame.new(CX, DECK - 1, (runZ0 + RUN.z1) / 2), V3(2 * RUN.half, 2, len), LOOK.road, true, false, { attrs = { Start = runZ0 } })
	for _, sx in { -1, 1 } do
		local kz0, kz1 = runZ0, RUN.z1 - 2
		addPart("Runway", "Part", "Kerb", CFrame.new(CX + sx * (RUN.half - 0.7), DECK + 0.3, (kz0 + kz1) / 2), V3(1.2, 0.6, kz1 - kz0), LOOK.rim, true, false)
	end
	-- the lit edge: a flat band across the end on top (0.06 proud: no wall) and a strip on the end face
	addPart("Runway", "Part", "EdgeBand", CFrame.new(CX, DECK, RUN.z1 - 1.05), V3(2 * RUN.half - 0.2, 0.12, 1.9), LOOK.plate, false, false, { lit = AMBER })
	addPart("Runway", "Part", "EdgeLight", CFrame.new(CX, DECK - 0.9, RUN.z1 + 0.15), V3(2 * RUN.half - 1, 1, 0.3), LOOK.plate, false, false, { lit = AMBER, range = 36 })
end

-- THE ISLET (reworked 2026-11-22 after U1: the spur street's last 30 studs, x 2150 .. 2180, 36 wide, deck top 0.4, lie
-- on it; under that deck and 2 round it the islet's top is 0.3 or lower, the rest 0.4, flush with the deck's end): a
-- round plateau whose top is 0.3 (a Cylinder down to the sea floor); on it the flat top at 0.4, laid as east-west strips
-- over a 14-cornered polygon on its circle (a block and a flat triangle at each end, as the slab) BUT the recess: the
-- middle strip (|dz| <= 20) starts at x 2182, so round the deck's end the plateau's 0.3 shows; six round terraces below
local ISLET_STRIPS = { -108, -92, -60, -SPUR.half - 2, SPUR.half + 2, 60, 92, 108 } -- (z from its centre; +-20 = the recess)
local RECESS_X = SPUR.x + 2 - ISLET.x -- -78: the 0.4 top starts 2 east of the deck's end
local TOP_T = 1 -- the 0.4 top is 1 thick (into the plateau)
local isletArea = 0
do
	local function disc(name: string, piece: string, r: number, top: number, bottom: number, look: any, solid: boolean, extra: any?)
		local cf = CFrame.new(ISLET.x, (top + bottom) / 2, ISLET.z) * CFrame.Angles(0, 0, math.pi / 2)
		local e = extra or {}
		e.shape = "Cylinder"
		return addPart(piece, "Part", name, cf, V3(top - bottom, 2 * r, 2 * r), look, solid, false, e)
	end
	local terraces = { { 110, ISLET.top - 0.1 }, { 118, -0.4 }, { 126, -1.2 }, { 134, -2.0 }, { 142, -2.8 }, { 162, -6 }, { 192, -12.5 } }
	for i, t in terraces do
		-- (each 4 into the sea floor's sand, whose top is -22 there: build/map/terrain.lua's sea, a 4-stud voxel grid)
		disc(if i == 1 then "Plateau" else ("Terrace_%d"):format(i - 1), "Islet", t[1], t[2], SEA_FLOOR - 4 - 0.04 * (i - 1), LOOK.sand, true)
	end
	-- the flat top at 0.4
	local function cx(z: number): number
		return math.sqrt(ISLET.r * ISLET.r - z * z)
	end
	local yc = ISLET.top - TOP_T / 2
	local function rect(x0: number, x1: number, za: number, zb: number)
		if x1 - x0 < 0.02 or zb - za < 0.02 then return end
		addPart("Islet", "Part", "IsletTop", CFrame.new(ISLET.x + (x0 + x1) / 2, yc, ISLET.z + (za + zb) / 2), V3(x1 - x0, TOP_T, zb - za), LOOK.sand, true, false)
		isletArea += (x1 - x0) * (zb - za)
	end
	local function tri(R: Vector3, u1: Vector3, a: number, u2: Vector3, b: number)
		if a < 0.02 or b < 0.02 then return end
		local yv, zv = u1, -u2
		local pos = V3(ISLET.x + R.X, yc, ISLET.z + R.Z) + u1 * (a / 2) + u2 * (b / 2)
		addPart("Islet", "WedgePart", "IsletTop", CFrame.fromMatrix(pos, yv:Cross(zv), yv, zv), V3(TOP_T, a, b), LOOK.sand, true, false)
		isletArea += a * b / 2
	end
	for k = 1, #ISLET_STRIPS - 1 do
		local za, zb = ISLET_STRIPS[k], ISLET_STRIPS[k + 1]
		local xa, xb = cx(za), cx(zb)
		local xi = math.min(xa, xb)
		local recess = za >= -SPUR.half - 2 - 1e-6 and zb <= SPUR.half + 2 + 1e-6
		rect(if recess then RECESS_X else -xi, xi, za, zb)
		if math.abs(xa - xb) > 0.02 then
			for _, sx in { 1, -1 } do
				if recess and sx < 0 then continue end
				if xa < xb then
					tri(V3(sx * xa, 0, zb), V3(sx, 0, 0), xb - xa, V3(0, 0, -1), zb - za)
				else
					tri(V3(sx * xb, 0, za), V3(sx, 0, 0), xa - xb, V3(0, 0, 1), zb - za)
				end
			end
		end
	end
	-- the target: three flat lit rings (discs stacked 0.03 apart, not solid), the bull's-eye 20 across
	disc("TargetOuter", "Target", 38, ISLET.top + 0.07, ISLET.top - 0.05, LOOK.plate, false, { lit = RED })
	disc("TargetMiddle", "Target", 24, ISLET.top + 0.10, ISLET.top - 0.02, LOOK.plate, false, { lit = WHITE })
	disc("TargetBull", "Target", 10, ISLET.top + 0.13, ISLET.top + 0.01, LOOK.plate, false, { lit = RED, range = 50 })
end

-- THE NIGHT RING: 16 small warm strips on the cliff, 5 under the rock rim's top, a PointLight on the 12 facing the
-- mainland's side (none on the four whose direction points most to the south)
local lightInfo = { strips = 0, lights = 0 }
do
	local cliff = strata[1].list
	for k = 0, 15 do
		local phi = 11.25 + 22.5 * k
		local d = V3(math.cos(math.rad(phi)), 0, math.sin(math.rad(phi)))
		local o = V3(CX, LIGHT_Y, CZ) + d * 900
		local t, _, n = castList(cliff, o, -d, 1000)
		if t and n then
			local hit = o - d * t
			local nOut = V3(n.X, 0, n.Z).Unit
			local tau = V3(-nOut.Z, 0, nOut.X)
			local south = phi > 45 and phi < 135
			addPart("Lights", "Part", "RimLight", CFrame.fromMatrix(hit + nOut * 0.3, tau, Y, tau:Cross(Y)), V3(6, 0.8, 0.6), LOOK.plate, false, false,
				{ lit = WARM, range = if south then nil else 40 })
			lightInfo.strips += 1
			if not south then lightInfo.lights += 1 end
		else
			warn(("night strip at %.2f degrees: no cliff met"):format(phi))
		end
	end
end

-- THE CABLES: from each of U1's points (the turn's inner barrier top) straight up to the nearest place of the rock's
-- underside (a face looking down) or its rim (the parapet; the rock rim's top outside it), 2 or more above the point,
-- whose straight line meets nothing of the rock, the slab or the parapet before it; a cable whose line crosses the road's
-- tube elsewhere (past its first 70 studs: its own stretch of road), the low bend, the landing or the lot is dropped
local cableInfo, cablesDropped = {}, 0
-- where a cable's line leaves its own stretch of road and runs into a zone: nil when it does not
local function cableCrosses(P: Vector3, Q: Vector3): string?
	local len = (Q - P).Magnitude
	local n = math.max(1, math.ceil(len / 2))
	for i = 0, n do
		local p = P:Lerp(Q, i / n)
		if (p - P).Magnitude > 70 and inRoadTube(p) then return ("the road's tube at (%.0f, %.0f, %.0f)"):format(p.X, p.Y, p.Z) end
		if inBend(p) then return "the low bend's box" end
		if inLandingOut(p) then return "the landing's box outside the rock" end
		if onLot(p) then return "the shop's lot" end
	end
	return nil
end
do
	local hangList = _G.MX_SKY_HANG
	local blockers = {}
	for _, s in specs do
		if s.piece == "Rock" or s.piece == "Slab" or s.piece == "Rim" then table.insert(blockers, s) end
	end
	local targets = {}
	local cliff = {}
	for _, s in strata[1].list do cliff[s] = true end
	for _, s in specs do
		if s.piece == "Rock" then
			-- an underside; the top stratum's tops are the rock's rim (where they show outside the parapet)
			table.insert(targets, { r = s, keep = function(n: Vector3): boolean
				return n.Y <= -0.3 or (cliff[s] == true and n.Y > 0.5)
			end })
		elseif s.piece == "Rim" then
			table.insert(targets, { r = s, keep = function(n: Vector3): boolean
				return n.Y > -0.3
			end })
		end
	end
	if type(hangList) == "table" then
		for i, P in ipairs(hangList) do
			if typeof(P) ~= "Vector3" then
				warn(("MX_SKY_HANG[%s] is not a Vector3: skipped"):format(tostring(i)))
				continue
			end
			-- the nearest such point whose straight line from P meets nothing before it (coarse, then fine on that part)
			local function clear(q: Vector3): boolean
				local t = castList(blockers, P, q - P, 1)
				return not t or t > 1 - 1.5 / (q - P).Magnitude
			end
			local function nearest(list: { any }, n: number): (Vector3?, any)
				local cands, d0 = {}, math.huge
				for _, tg in list do
					for _, q in surfacePoints(tg.r, n, tg.keep) do
						if q.Y >= P.Y + 2 then
							local d = (q - P).Magnitude
							table.insert(cands, { q = q, d = d, tg = tg })
							d0 = math.min(d0, d)
						end
					end
				end
				-- (the nearest first: only those within a band over the nearest are sorted, the band widened if none is clear)
				for _, band in { 40, 160, math.huge } do
					local sub = {}
					for _, c in cands do
						if c.d <= d0 + band then table.insert(sub, c) end
					end
					table.sort(sub, function(a, b) return a.d < b.d end)
					for k = 1, math.min(#sub, 300) do
						if clear(sub[k].q) then return sub[k].q, sub[k].tg end
					end
				end
				return nil, nil
			end
			local bestQ, bestT = nearest(targets, 12)
			if bestT then
				local fine = nearest({ bestT }, 60)
				if fine and (fine - P).Magnitude < ((bestQ :: Vector3) - P).Magnitude then bestQ = fine end
			end
			if not bestQ then
				warn(("cable %d from (%.0f, %.0f, %.0f): no underside or rim of the rock above it in a clear line: no cable"):format(i, P.X, P.Y, P.Z))
				cablesDropped += 1
				continue
			end
			local crosses = cableCrosses(P, bestQ :: Vector3)
			if crosses then
				warn(("cable %d from (%.0f, %.0f, %.0f) up to (%.0f, %.0f, %.0f) would cross %s: dropped"):format(i, P.X, P.Y, P.Z, bestQ.X, bestQ.Y, bestQ.Z, crosses))
				cablesDropped += 1
				continue
			end
			local dir = (bestQ - P).Unit
			local Q = bestQ + dir * 1.5 -- (into the rock)
			local up = if math.abs(dir.Y) < 0.99 then Y else V3(1, 0, 0)
			local zv = dir:Cross(up).Unit
			local yv = zv:Cross(dir).Unit
			addPart("Cables", "Part", ("Cable_%02d"):format(i), CFrame.fromMatrix((P + Q) / 2, dir, yv, zv), V3((Q - P).Magnitude, 0.8, 0.8), LOOK.cable, false, false,
				{ shape = "Cylinder", attrs = { From = P, To = bestQ } })
			table.insert(cableInfo, { P = P, Q = bestQ, len = (bestQ - P).Magnitude })
		end
	end
end

-- THE CLOUDS: the model read now; places from one seeded generator
local cloudRng = newRng(71885479)
local cloudPlan = {}
local cloudNote = ""
local proto = ServerStorage:FindFirstChild("MXKit") and ServerStorage.MXKit:FindFirstChild("Cloud")
local protoBox = nil
do
	if not proto then
		cloudNote = "ServerStorage.MXKit.Cloud is missing: no clouds"
	elseif not proto:IsA("Model") then
		cloudNote = ("ServerStorage.MXKit.Cloud is a %s, not a Model: no clouds"):format(proto.ClassName)
	else
		local parts, meshes = 0, 0
		local first = nil
		for _, d in proto:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				first = first or d
				if d:IsA("MeshPart") then meshes += 1 end
			end
		end
		local bcf, bsize = proto:GetBoundingBox()
		protoBox = bsize
		cloudNote = ("ServerStorage.MXKit.Cloud: a Model of %d part%s (%d MeshPart), the first %s %s %.2f x %.2f x %.2f; bounding box %.2f x %.2f x %.2f, its up (%.2f, %.2f, %.2f); scale now %.3f"):format(
			parts, if parts == 1 then "" else "s", meshes, if first then first.ClassName else "-", if first then first.Name else "-",
			if first then first.Size.X else 0, if first then first.Size.Y else 0, if first then first.Size.Z else 0, bsize.X, bsize.Y, bsize.Z,
			bcf.UpVector.X, bcf.UpVector.Y, bcf.UpVector.Z, proto:GetScale())
		if parts == 0 then protoBox, cloudNote = nil, cloudNote .. ": no part in it, no clouds" end
	end
end
local cloudWhy = {}
local function refuse(why: string): boolean
	cloudWhy[why] = (cloudWhy[why] or 0) + 1
	return false
end
-- may a cloud of `size` (across, up, across) stand at c turned by yaw? (kind: "outer" / "inner" = the belt, or "under")
local function cloudFits(c: Vector3, yaw: number, size: Vector3, kind: string): boolean
	local belt = kind ~= "under"
	local cf = CFrame.new(c) * CFrame.Angles(0, yaw, 0)
	if c.Y + size.Y / 2 > 470 then return refuse("over y 470") end
	-- its footprint's edge, 16 points round it
	for i = 0, 15 do
		local u = i / 16
		local sx, sz
		if u < 0.25 then sx, sz = -1 + 8 * u, -1 elseif u < 0.5 then sx, sz = 1, -1 + 8 * (u - 0.25) elseif u < 0.75 then sx, sz = 1 - 8 * (u - 0.5), 1 else sx, sz = -1, 1 - 8 * (u - 0.75) end
		local p = cf:PointToWorldSpace(V3(sx * size.X / 2, 0, sz * size.Z / 2))
		local x, z = p.X - CX, p.Z - CZ
		local r = math.sqrt(x * x + z * z)
		if r > 1100 then return refuse("past radius 1,100") end
		if r > TUBE.r0 - 2 and r < TUBE.r1 + 2 then return refuse("in the road's ring") end
		if belt and (inOval(x, z) or ovalDist(x, z) < 40) then return refuse("within the oval + 40") end
		if not belt and not inOval(x, z, 0.92) then return refuse("not under the rock") end
	end
	-- (and the centre with it: a footprint wider than the gap between the oval and the ring would hold none of its points
	-- in the ring)
	local rc = math.sqrt((c.X - CX) ^ 2 + (c.Z - CZ) ^ 2)
	local inner = rc < TUBE.r0
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = cf:PointToWorldSpace(V3(sx * size.X / 2, 0, sz * size.Z / 2))
			if (math.sqrt((p.X - CX) ^ 2 + (p.Z - CZ) ^ 2) < TUBE.r0) ~= inner then return refuse("in the road's ring") end
		end
	end
	if footprintCrosses(cf, size, CX - NOTCH.half - 20, CX + NOTCH.half + 20, NOTCH.z0 - 60, NOTCH.z1) then return refuse("over the arrival") end
	-- (65 each side of the runway's line: wider than the box where the turn passes under it, x 1940 .. 2060)
	if footprintCrosses(cf, size, CX - RUN.half - 50, CX + RUN.half + 50, RUN.z0 - 50, CZ + 1200) then return refuse("over the runway's line") end
	-- (after U1: the hairpin at y 420 into the notch runs in the landing's box)
	if footprintCrosses(cf, size, LANDING.x0, LANDING.x1, LANDING.z0, LANDING.z1) and c.Y + size.Y / 2 > LANDING.y0 - 10 then return refuse("in the landing's box") end
	if footprintCrosses(cf, size, BEND.x0, BEND.x1, BEND.z0, BEND.z1) and c.Y - size.Y / 2 < BEND.y1 + 10 then return refuse("in the low bend's box") end
	-- under the rock: its top 8 under the rock over each of 9 points of its footprint, its bottom over y 40
	if not belt then
		if c.Y - size.Y / 2 < 40 then return refuse("too low") end
		for _, sx in { -1, 0, 1 } do
			for _, sz in { -1, 0, 1 } do
				local p = cf:PointToWorldSpace(V3(sx * size.X / 2, size.Y / 2, sz * size.Z / 2))
				local y0 = lowestAbove(rock, p.X, p.Z)
				if y0 and p.Y > y0 - 8 then return refuse("into the rock's underside") end
			end
		end
	end
	-- (against what is solid: the cables and the lit strips may pass into a cloud, and so the clouds lie the same with or
	-- without U1's hang points)
	for _, s in specs do
		if s.piece ~= "Cables" and s.piece ~= "Lights" and boxesOverlap(cf, size, s.cf, s.size, 4) then return refuse("against a part of the rock") end
	end
	for _, o in cloudPlan do
		if (o.c - c).Magnitude < 0.5 * (o.size.X + size.X) then return refuse("on another cloud") end
	end
	return true
end
if protoBox then
	local across0 = math.max(protoBox.X, protoBox.Z)
	local function dims(s: number): Vector3
		return protoBox * (s / across0)
	end
	local function try(kind: string, c: Vector3, yaw: number, s: number): boolean
		local size = dims(s)
		if cloudFits(c, yaw, size, kind) then
			table.insert(cloudPlan, { kind = kind, c = c, yaw = yaw, across = s, size = size })
			return true
		end
		return false
	end
	-- the outer belt: 30 slots round the ring, between radius 820 and 1,100, y 330 .. 440 (top under 470)
	for k = 1, CLOUDS.outer do
		local placed = false
		for _ = 1, 14 do
			local th = math.rad(360 * (k - 0.5) / CLOUDS.outer + cloudRng.num(-3.5, 3.5))
			local s = cloudRng.num(130, 240)
			local size = dims(s)
			local rMin, rMax = TUBE.r1 + 6 + size.Z / 2, 1100 - size.Z / 2 - (size.X / 2) ^ 2 / 2000 - 3
			if rMax >= rMin then
				local r = cloudRng.num(rMin, rMax)
				local yTop = math.min(440, 470 - size.Y / 2 - 1)
				if yTop >= 330 then
					local c = V3(CX + r * math.cos(th), cloudRng.num(330, yTop), CZ + r * math.sin(th))
					if try("outer", c, th + math.rad(90 * math.floor(cloudRng.num(0, 3.999))), s) then
						placed = true
						break
					end
				end
			end
		end
		if not placed then cloudWhy["(an outer slot left empty)"] = (cloudWhy["(an outer slot left empty)"] or 0) + 1 end
	end
	-- between the rim and the road's ring: smaller ones, on the north and south sides (only there is there room)
	local got, tries = 0, 0
	while got < CLOUDS.inner and tries < 400 do
		tries += 1
		local side = if cloudRng.num(0, 1) < 0.5 then -1 else 1
		local th = math.rad(90 * side + cloudRng.num(-48, 48))
		local s = cloudRng.num(90, 140)
		local size = dims(s)
		local r = cloudRng.num(480, TUBE.r0 - 4 - size.Z / 2)
		local yTop = math.min(440, 470 - size.Y / 2 - 1)
		if yTop >= 330 then
			local c = V3(CX + r * math.cos(th), cloudRng.num(330, yTop), CZ + r * math.sin(th))
			if try("inner", c, th, s) then got += 1 end
		end
	end
	-- under the rock
	got, tries = 0, 0
	while got < CLOUDS.under and tries < 600 do
		tries += 1
		local th = cloudRng.num(0, 2 * math.pi)
		local k = math.sqrt(cloudRng.num(0.05, 0.6))
		local s = cloudRng.num(90, 170)
		local size = dims(s)
		local x, z = ell(th, k, 0)
		local y0 = lowestAbove(rock, CX + x, CZ + z)
		if y0 then
			local hi = y0 - 10 - size.Y / 2
			local lo = math.max(40 + size.Y / 2, hi - 90)
			if hi > lo then
				local c = V3(CX + x, cloudRng.num(lo, hi), CZ + z)
				if try("under", c, cloudRng.num(0, 2 * math.pi), s) then got += 1 end
			end
		end
	end
end

----------------------------------------------------------------------------------------
-- WHAT THE PLAN COUNTS
----------------------------------------------------------------------------------------
local function countBy(): ({ [string]: number }, number, number)
	local by, total, lights = {}, 0, 0
	for _, s in specs do
		by[s.piece] = (by[s.piece] or 0) + 1
		total += 1
		if s.extra.range then lights += 1 end
	end
	return by, total, lights
end
local function planText(): string
	local by, total, lights = countBy()
	local out = {}
	local function line(s: string)
		table.insert(out, s)
	end
	line(("PARTS (clouds aside): %d (asked: at most 300); lights %d (at most 16); rock %d (at most 140); clouds %d (36 .. 44)"):format(total, lights, by.Rock or 0, #cloudPlan))
	line(("  slab %d (%d blocks, %d triangles; their area %.1f, the outline's %.1f: difference %.3f), rim %d, rock %d, runway %d, islet %d, target %d, night strips %d, cables %d"):format(
		by.Slab or 0, slabRects, slabTris, slabArea, outlineArea, slabArea - outlineArea, by.Rim or 0, by.Rock or 0, by.Runway or 0, by.Islet or 0, by.Target or 0, by.Lights or 0, by.Cables or 0))
	local lo, hi = math.huge, -math.huge
	for _, l in rimLens do lo, hi = math.min(lo, l), math.max(hi, l) end
	line(("RIM: %d pieces of %.1f .. %.1f (a centre line of %.0f), top %.2f / %.2f, foot %.2f; openings: the notch x %.0f .. %.0f, the mouth x %.0f .. %.0f"):format(
		#rimLens, lo, hi, 2 * rimArc.total, TOP + RIM.h, TOP + RIM.h - RIM.alt, TOP - RIM.down, CX - NOTCH.half, CX + NOTCH.half, CX - RUN.half, CX + RUN.half))
	line("ROCK (strata: blocks, the oval's scale, lean, top outer edge y, keel y):")
	for k, st in strata do
		local R = RINGS[k]
		line(("  S%d: %d blocks, scale %.2f, lean %g .. %g, depth %d, tops %.1f .. %.1f, keels %.1f .. %.1f, %s"):format(k, #st.list, R.s, R.lean[1], R.lean[2], R.D,
			st.tops[1], st.tops[2], st.keels[1], st.keels[2], if R.look == "dark" then "Basalt (dark)" else "Slate"))
	end
	line(("  the point: 5 blocks, its lowest corner at y %.1f (the chain's heights x %.2f); spurs' tips at %s; ledges at %s; prow 3 wedges; the notch's floor y %.1f .. %.1f"):format(
		pointInfo.tip, pointInfo.scale,
		table.concat((function()
			local t = {}
			for _, sp in spurInfo do table.insert(t, ("(%.0f, %.0f) y %.0f"):format(sp.x, sp.z, sp.tip)) end
			return t
		end)(), ", "),
		table.concat((function()
			local t = {}
			for _, l in ledgeInfo do table.insert(t, ("(%.0f, %.0f) y %.0f"):format(l.x, l.z, l.y)) end
			return t
		end)(), ", "), NFLOOR.y0, NFLOOR.y1))
	line(("RUNWAY: from %s to z %d, 30 wide, top %.1f; kerbs; lit edge"):format(runFrom, RUN.z1, DECK))
	line(("ISLET: a plateau r %d (top %.1f) and its flat top at %.1f in %d parts (area %.0f) but the recess x <= %.0f, |dz| <= %d round the spur deck's end; 6 terraces to y %d; sand: %s; target rings 76 / 48 / 20 across"):format(
		ISLET.r, ISLET.top - 0.1, ISLET.top, by.Islet - 7, isletArea, ISLET.x + RECESS_X, SPUR.half + 2, SEA_FLOOR, sandFrom))
	line(("NIGHT: %d strips, %d PointLights (+ the bull's-eye and the runway's end)"):format(lightInfo.strips, lightInfo.lights))
	if #cableInfo == 0 then
		line(if type(_G.MX_SKY_HANG) == "table" then ("CABLES: none hung (%d dropped)"):format(cablesDropped) else "CABLES: none (_G.MX_SKY_HANG is not set)")
	else
		line(("CABLES: %d hung, %d dropped; the road's tube from %s"):format(#cableInfo, cablesDropped, if ROAD then ("_G.MX_SKY_ROAD (%d segments)"):format(#(ROAD :: { any })) else "the turn's bounds (no _G.MX_SKY_ROAD)"))
		for i, c in cableInfo do line(("  cable %d: (%.1f, %.1f, %.1f) up to (%.1f, %.1f, %.1f), %.0f long, rising %.0f degrees"):format(i, c.P.X, c.P.Y, c.P.Z, c.Q.X, c.Q.Y, c.Q.Z, c.len,
			math.deg(math.atan2(c.Q.Y - c.P.Y, math.sqrt((c.Q.X - c.P.X) ^ 2 + (c.Q.Z - c.P.Z) ^ 2))))) end
	end
	line("CLOUDS: " .. cloudNote)
	local kinds = {}
	for _, c in cloudPlan do kinds[c.kind] = (kinds[c.kind] or 0) + 1 end
	line(("  %d placed: outer belt %d, between rim and ring %d, under the rock %d"):format(#cloudPlan, kinds.outer or 0, kinds.inner or 0, kinds.under or 0))
	local why = {}
	for w, n in cloudWhy do table.insert(why, ("%s x%d"):format(w, n)) end
	table.sort(why)
	if #why > 0 then line("  candidates refused: " .. table.concat(why, "; ")) end
	for i, c in cloudPlan do
		line(("  cloud %02d %-5s (%.0f, %.0f, %.0f) %.0f across, %.0f tall"):format(i, c.kind, c.c.X, c.c.Y, c.c.Z, c.across, c.size.Y))
	end
	for _, w in warnings do line("WARNING: " .. w) end
	return table.concat(out, "\n")
end

----------------------------------------------------------------------------------------
-- THE CHECKS ("apply" ends with them; "check" runs them on what stands)
----------------------------------------------------------------------------------------
local function facesOf(r: any): { { number } }
	if r.class == "WedgePart" then return { { 1, 1 }, { 1, -1 }, { 2, -1 }, { 3, 1 } } end
	if r.shape == "Cylinder" then return { { 1, 1 }, { 1, -1 } } end
	return { { 1, 1 }, { 1, -1 }, { 2, 1 }, { 2, -1 }, { 3, 1 }, { 3, -1 } }
end
-- 9 points of face fa of A (0.08 in from its edges) that lie on face fb of B (0.05 in), as 62_roadstunts.lua's check
local function sharedPoints(a: any, fa: { number }, b: any, fb: { number }): number
	local ha, hb = { a.size.X / 2, a.size.Y / 2, a.size.Z / 2 }, { b.size.X / 2, b.size.Y / 2, b.size.Z / 2 }
	local n = 0
	for u = -1, 1 do
		for v = -1, 1 do
			local la = { 0, 0, 0 }
			la[fa[1]] = ha[fa[1]] * fa[2]
			local o1, o2 = fa[1] % 3 + 1, (fa[1] + 1) % 3 + 1
			la[o1], la[o2] = (ha[o1] - 0.08) * u, (ha[o2] - 0.08) * v
			local lA = V3(la[1], la[2], la[3])
			if inLocal(a, lA, -0.02) then
				local q = b.cf:PointToObjectSpace(a.cf:PointToWorldSpace(lA))
				local lb = { q.X, q.Y, q.Z }
				local p1, p2 = fb[1] % 3 + 1, (fb[1] + 1) % 3 + 1
				if math.abs(lb[fb[1]] - hb[fb[1]] * fb[2]) < 0.02 and math.abs(lb[p1]) < hb[p1] - 0.05 and math.abs(lb[p2]) < hb[p2] - 0.05 and inLocal(b, q, -0.02) then
					n += 1
				end
			end
		end
	end
	return n
end
local function runChecks(f: Instance): string
	local out = {}
	local function line(s: string)
		table.insert(out, s)
	end
	local bad = 0
	local function verdict(ok: boolean): string
		if not ok then bad += 1 end
		return if ok then "ok" else "<-- LOOK"
	end
	local folders = {}
	for _, c in f:GetChildren() do folders[c.Name] = c end
	-- rays at some of this file's folders only (what U1 lays on the slab never answers them)
	local function params(list: { Instance }): RaycastParams
		local p = RaycastParams.new()
		p.FilterType = Enum.RaycastFilterType.Include
		p.FilterDescendantsInstances = list
		return p
	end
	-- 1 COUNTS
	local recs, byPiece, lights, loose, touch, cloudsN, cloudFlags = {}, {}, 0, 0, 0, 0, 0
	local cloudBoxes = {}
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") then
			if not d.Anchored then loose += 1 end
			if d.CanTouch then touch += 1 end
			local piece = d.Parent and d.Parent.Name or "?"
			local cloud = d:FindFirstAncestor("Clouds") ~= nil
			if cloud then
				if d.CanCollide or d.CanQuery or d.CastShadow then cloudFlags += 1 end
			else
				byPiece[piece] = (byPiece[piece] or 0) + 1
				local r = recOf(d)
				r.piece = piece
				table.insert(recs, r)
			end
		elseif d:IsA("Light") then
			lights += 1
		elseif d:IsA("Model") and d.Parent == folders.Clouds then
			cloudsN += 1
			local bcf, bsize = d:GetBoundingBox()
			table.insert(cloudBoxes, { cf = bcf, size = bsize, name = d.Name, kind = d:GetAttribute("Kind") })
		end
	end
	local rockN = byPiece.Rock or 0
	line(("COUNTS: %d parts without the clouds %s (at most 300); lights %d %s (at most 16); the rock %d %s (at most 140); clouds %d %s (36 .. 44)"):format(
		#recs, verdict(#recs <= 300), lights, verdict(lights <= 16), rockN, verdict(rockN <= 140), cloudsN, verdict(cloudsN >= 36 and cloudsN <= 44)))
	local pl = {}
	for k, v in byPiece do table.insert(pl, ("%s %d"):format(k, v)) end
	table.sort(pl)
	line("  by piece: " .. table.concat(pl, ", "))
	line(("FLAGS: unanchored %d, CanTouch on %d, clouds solid / queried / shadowed %d %s"):format(loose, touch, cloudFlags, verdict(loose == 0 and touch == 0 and cloudFlags == 0)))
	-- 2 ZONES: a lattice through every part (cables aside: they start on the road by design) and every cloud's box
	local runway = folders.Runway and folders.Runway:FindFirstChild("Runway")
	local z0 = (runway and runway:GetAttribute("Start")) or RUN.z0
	local tube, notch, line_ = {}, {}, {}
	local function note(list: { string }, what: string)
		if #list < 6 then table.insert(list, what) end
	end
	local nTube, nRing, nNotch, nRun, ring = 0, 0, 0, 0, {}
	local nBend, nSouth, nLot, nLand, bend, south, lot, land, landIn = 0, 0, 0, 0, {}, {}, {}, {}, {}
	for _, r in recs do
		if r.piece == "Cables" then continue end
		local own = r.piece == "Runway"
		-- (the real road's tube only for parts whose sphere comes within 60 of one of its segments)
		local near = true
		if ROAD then near = nearRoad(r.cf.Position, r.size.Magnitude / 2) end
		local hitT, hitG, hitN, hitR, hitB, hitS, hitL, hitA, hitAin = false, false, false, false, false, false, false, false, false
		for _, p in lattice(r, 10) do
			if not hitT and near and inRoadTube(p) then hitT = true end
			if not hitG and inRing(p) then hitG = true end
			if not hitN and inNotch(p) then hitN = true end
			if not own and not hitR and inRunwayLine(p, z0) then hitR = true end
			if not hitB and inBend(p) then hitB = true end
			if not hitS and inSouth(p) then hitS = true end
			if not hitL and onLot(p) then hitL = true end
			if not hitA and inLandingOut(p) then hitA = true end
			if not hitAin and inBox(p, LANDING) and p.Y > LANDING.y0 and p.Y < LANDING.y1 then hitAin = true end
		end
		if hitT then nTube += 1; note(tube, r.name) end
		if hitG then nRing += 1; note(ring, r.name) end
		if hitN then nNotch += 1; note(notch, r.name) end
		if hitR then nRun += 1; note(line_, r.name) end
		if hitB then nBend += 1; note(bend, r.name) end
		if hitS then nSouth += 1; note(south, r.name) end
		if hitL then nLot += 1; note(lot, r.name) end
		if hitA then nLand += 1; note(land, r.name) end
		if hitAin then landIn[r.piece] = (landIn[r.piece] or 0) + 1 end
	end
	local cTube, cArr, cRun, cOther = 0, 0, 0, 0
	for _, c in cloudBoxes do
		local rr = { class = "Part", shape = "Block", cf = c.cf, size = c.size }
		local t, o = false, false
		for _, p in lattice(rr, 20) do
			if inRing(p) or (ROAD and nearRoad(p)) then t = true end
			if inBend(p) or inSouth(p) or onLot(p) or inLandingOut(p) then o = true end
		end
		if t then cTube += 1; note(tube, "cloud " .. c.name) end
		if o then cOther += 1; note(land, "cloud " .. c.name) end
		if footprintCrosses(c.cf, c.size, CX - NOTCH.half, CX + NOTCH.half, NOTCH.z0, NOTCH.z1) then cArr += 1; note(notch, "cloud " .. c.name) end
		if footprintCrosses(c.cf, c.size, CX - RUN.half, CX + RUN.half, z0, CZ + 1100) then cRun += 1; note(line_, "cloud " .. c.name) end
	end
	line(("ZONES: in the road's tube (%s) %d parts (cables aside: they hang it); clouds in the whole ring r 700 .. 820 at any height%s %d %s%s"):format(
		if ROAD then "60 round _G.MX_SKY_ROAD's centre lines, its straight in the notch aside" else "60 round the clockwise turn at every height its rules leave it there",
		nTube, if ROAD then " or near the road" else "", cTube, verdict(nTube + cTube == 0), if #tube > 0 then " (" .. table.concat(tube, ", ") .. ")" else ""))
	line(("  (parts in that whole ring at any height: %d%s; the runway's end stands at r 700, over the turn's deck at 223)"):format(nRing, if #ring > 0 then ": " .. table.concat(ring, ", ") else ""))
	line(("  the low bend's box (x 1960 .. 2300, z 3570 .. 4030, under y 100) %d, under the runway's line where the turn passes (x 1940 .. 2060, z 5340 .. 5530, under y 400) %d, over the shop's lot (x 2046 .. 2106, z 4660 .. 4720, over the slab) %d, the landing's box (x 1900 .. 2100, z 3900 .. 4320, y 400 .. 440) more than 15 outside the rock %d; clouds in any of them %d %s%s"):format(
		nBend, nSouth, nLot, nLand, cOther, verdict(nBend + nSouth + nLot + nLand + cOther == 0),
		(function()
			local all = {}
			for _, l in { bend, south, lot, land } do
				for _, s in l do table.insert(all, s) end
			end
			return if #all > 0 then " (" .. table.concat(all, ", ") .. ")" else ""
		end)()))
	local li = {}
	for k, v in landIn do table.insert(li, ("%s %d"):format(k, v)) end
	table.sort(li)
	line(("  (in the landing's box at y 400 .. 440 at all, the rock's own rim by the notch: %s)"):format(if #li > 0 then table.concat(li, ", ") else "nothing"))
	-- THE CLOUDS' OWN RULES: 90 .. 260 across, none over y 470, inside radius 1,100; the belt's middles at y 330 .. 440 and
	-- 40 or more outside the oval; the low ones under the oval and 7 or more under the rock over them
	local rockP = params({ folders.Rock })
	local cOut, cNotes2, aLo, aHi, kinds = 0, {}, math.huge, -math.huge, {}
	for _, c in cloudBoxes do
		local why = nil
		local across = math.max(c.size.X, c.size.Z)
		aLo, aHi = math.min(aLo, across), math.max(aHi, across)
		local p0 = c.cf.Position
		local under = c.kind == "under"
		kinds[tostring(c.kind)] = (kinds[tostring(c.kind)] or 0) + 1
		if across < 89.5 or across > 260.5 then why = ("%.0f across"):format(across) end
		if p0.Y + c.size.Y / 2 > 470.01 then why = "over y 470" end
		if not under and (p0.Y < 329.99 or p0.Y > 440.01) then why = ("its middle at y %.0f"):format(p0.Y) end
		for i = 0, 15 do
			local u = i / 16
			local sx, sz
			if u < 0.25 then sx, sz = -1 + 8 * u, -1 elseif u < 0.5 then sx, sz = 1, -1 + 8 * (u - 0.25) elseif u < 0.75 then sx, sz = 1 - 8 * (u - 0.5), 1 else sx, sz = -1, 1 - 8 * (u - 0.75) end
			local q = c.cf:PointToWorldSpace(V3(sx * c.size.X / 2, 0, sz * c.size.Z / 2))
			local x, z = q.X - CX, q.Z - CZ
			if math.sqrt(x * x + z * z) > 1100.01 then why = "past radius 1,100" end
			if not under and (inOval(x, z) or ovalDist(x, z) < 39.9) then why = "within 40 of the oval" end
			if under and not inOval(x, z, 0.93) then why = "not under the rock" end
		end
		if under then
			for _, sx in { -1, 0, 1 } do
				for _, sz in { -1, 0, 1 } do
					local q = c.cf:PointToWorldSpace(V3(sx * c.size.X / 2, c.size.Y / 2, sz * c.size.Z / 2))
					local r = workspace:Raycast(q, V3(0, 200, 0), rockP)
					if r and r.Position.Y - q.Y < 6.9 then why = "into the rock's underside" end
				end
			end
		end
		if why then
			cOut += 1
			if #cNotes2 < 5 then table.insert(cNotes2, c.name .. ": " .. why) end
		end
	end
	local kl = {}
	for k, v in kinds do table.insert(kl, ("%s %d"):format(k, v)) end
	table.sort(kl)
	line(("CLOUDS: %d (%s), %.0f .. %.0f across; out of their rules %d %s%s"):format(#cloudBoxes, table.concat(kl, ", "), if #cloudBoxes > 0 then aLo else 0,
		if #cloudBoxes > 0 then aHi else 0, cOut, verdict(cOut == 0), if #cNotes2 > 0 then " (" .. table.concat(cNotes2, "; ") .. ")" else ""))
	line(("  over the arrival (x 1955 .. 2045, z 3940 .. 4300, over the notch's floor) %d parts + %d clouds %s%s"):format(nNotch, cArr, verdict(nNotch + cArr == 0), if #notch > 0 then " (" .. table.concat(notch, ", ") .. ")" else ""))
	line(("  over the runway's line (x 1985 .. 2015, z %.1f .. 5460, over its top) %d parts + %d clouds over it %s%s"):format(z0, nRun, cRun, verdict(nRun + cRun == 0), if #line_ > 0 then " (" .. table.concat(line_, ", ") .. ")" else ""))
	-- 3 THE SLAB: level at 200 points; a ray grid every 20 over the oval meets slab, rim or runway
	local slabP = params({ folders.Slab })
	local chk = newRng(7)
	local lo, hi, miss, n = math.huge, -math.huge, 0, 0
	while n < 200 do
		local x, z = chk.num(-A, A), chk.num(-B, B)
		if inOval(x, z, 0.985) and not (math.abs(x) < NOTCH.half + 1 and z < NOTCH_END + 1) and not (math.abs(x) < RUN.half + 0.5 and z > z0 - CZ - 0.5) then
			n += 1
			local r = workspace:Raycast(V3(CX + x, 480, CZ + z), V3(0, -100, 0), slabP)
			if r then lo, hi = math.min(lo, r.Position.Y), math.max(hi, r.Position.Y) else miss += 1 end
		end
	end
	line(("SLAB LEVEL: 200 points, top %.3f .. %.3f, no slab under %d %s"):format(lo, hi, miss, verdict(miss == 0 and lo > TOP - 0.01 and hi < TOP + 0.01)))
	local gridP = params({ folders.Slab, folders.Rim, folders.Runway })
	local gN, gMiss, gLow, where = 0, 0, 0, {}
	for x = -A, A, 20 do
		for z = -B, B, 20 do
			if inOval(x, z) and not (math.abs(x) < NOTCH.half and z < NOTCH_END) then
				gN += 1
				local r = workspace:Raycast(V3(CX + x, 480, CZ + z), V3(0, -100, 0), gridP)
				if not r then
					gMiss += 1
					if #where < 5 then table.insert(where, ("(%d, %d)"):format(CX + x, CZ + z)) end
				elseif r.Position.Y < TOP - 0.01 then
					gLow += 1
				end
			end
		end
	end
	line(("NO GAP: %d rays every 20 over the oval (the notch aside): missed %d, under the slab's top %d %s%s"):format(gN, gMiss, gLow, verdict(gMiss + gLow == 0), if #where > 0 then " at " .. table.concat(where, " ") else ""))
	-- 4 FACES IN ONE PLANE (two faces in one plane, looking the same way, covering each other)
	local fights, fnotes = 0, {}
	for i = 1, #recs do
		local a = recs[i]
		if a.inst.Transparency >= 1 then continue end
		local axA = { a.cf.RightVector, a.cf.UpVector, -a.cf.LookVector }
		local rA = a.size.Magnitude / 2
		for j = i + 1, #recs do
			local b = recs[j]
			if b.inst.Transparency >= 1 or (a.cf.Position - b.cf.Position).Magnitude > rA + b.size.Magnitude / 2 then continue end
			local axB = { b.cf.RightVector, b.cf.UpVector, -b.cf.LookVector }
			local hit = 0
			for _, fa in facesOf(a) do
				local nA = axA[fa[1]] * fa[2]
				for _, fb in facesOf(b) do
					if nA:Dot(axB[fb[1]] * fb[2]) < 0.9995 then continue end
					hit += sharedPoints(a, fa, b, fb) + sharedPoints(b, fb, a, fa)
				end
			end
			if hit >= 2 then
				fights += 1
				if #fnotes < 6 then
					local pa, pb = a.cf.Position, b.cf.Position
					table.insert(fnotes, ("%s (%.1f, %.2f, %.1f) / %s (%.1f, %.2f, %.1f)"):format(a.name, pa.X, pa.Y, pa.Z, b.name, pb.X, pb.Y, pb.Z))
				end
			end
		end
	end
	line(("FACES IN ONE PLANE: %d pairs %s%s"):format(fights, verdict(fights == 0), if #fnotes > 0 then ": " .. table.concat(fnotes, "; ") else ""))
	-- 5 THE RIM: whole along its centre line but at its two openings, and the openings' widths
	local rimP = params({ folders.Rim })
	local rimParts = {}
	for _, p in (if folders.Rim then folders.Rim:GetChildren() else {}) do
		if p:IsA("BasePart") and p:GetAttribute("Order") then table.insert(rimParts, p) end
	end
	table.sort(rimParts, function(p, q) return p:GetAttribute("Order") < q:GetAttribute("Order") end)
	local joins, broken, samples, holes = 0, 0, 0, 0
	for i, p in rimParts do
		local a, b = p:GetAttribute("A"), p:GetAttribute("B")
		local nxt = rimParts[i + 1]
		if nxt and not p:GetAttribute("OpenAfter") then
			joins += 1
			if (nxt:GetAttribute("A") - b).Magnitude > 0.01 then broken += 1 end
		end
		local len = (b - a).Magnitude
		-- (a piece at an opening ends RIM.trim short of its corner: sampled from there)
		local s0 = if p:GetAttribute("OpenBefore") then RIM.trim + 0.05 else 0
		local s1 = len - (if p:GetAttribute("OpenAfter") then RIM.trim + 0.05 else 0)
		for s = s0, s1, (s1 - s0) / math.ceil((s1 - s0) / 2) do
			local q = a:Lerp(b, s / len)
			samples += 1
			local r = workspace:Raycast(q + V3(0, 10, 0), V3(0, -20, 0), rimP)
			if not r or r.Position.Y < TOP + RIM.h - RIM.alt - 0.02 then holes += 1 end
		end
	end
	local function gap(a: BasePart?, b: BasePart?): number
		if not (a and b) then return -1 end
		local function innerX(p: BasePart, sign: number): number
			local best = -sign * math.huge
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local w = p.CFrame:PointToWorldSpace(V3(sx * p.Size.X / 2, 0, sz * p.Size.Z / 2))
					best = if sign > 0 then math.max(best, w.X) else math.min(best, w.X)
				end
			end
			return best
		end
		return innerX(b, -1) - innerX(a, 1)
	end
	local nR = #rimParts
	local notchW = gap(rimParts[nR], rimParts[1])
	local mouthW = gap(rimParts[nR // 2 + 1], rimParts[nR // 2])
	line(("RIM: %d pieces, %d joins (%d not meeting), centre line sampled every 2: %d points, %d without the parapet; openings: the notch %.2f wide, the mouth %.2f %s"):format(
		nR, joins, broken, samples, holes, notchW, mouthW, verdict(broken == 0 and holes == 0 and notchW >= 90 and notchW < 91.5 and mouthW >= 30 and mouthW < 31.5)))
	-- 6 THE ISLET: its flat top at 0.4 at 20 points; under the spur deck's last 30 studs and 2 round them at 0.3 or lower
	-- (25 points); the 0.4 top begins 2 past the deck's end, nothing between (a car drives straight on)
	local isletP = params({ folders.Islet })
	local iLo, iHi, iMiss = math.huge, -math.huge, 0
	for k = 0, 19 do
		local a = math.rad(18 * k + 9)
		local rr = if k % 2 == 0 then 62 else 98
		local x, z = ISLET.x + rr * math.cos(a), ISLET.z + rr * math.sin(a)
		if x < SPUR.x + 3 and math.abs(z - SPUR.z) < SPUR.half + 3 then x += 2 * rr * math.abs(math.cos(a)) end
		local r = workspace:Raycast(V3(x, 20, z), V3(0, -40, 0), isletP)
		if r then iLo, iHi = math.min(iLo, r.Position.Y), math.max(iHi, r.Position.Y) else iMiss += 1 end
	end
	local uHi, uMiss = -math.huge, 0
	for i = 0, 4 do
		for j = 0, 4 do
			local x = (ISLET.x - ISLET.r + 0.5) + (SPUR.x + 1.9 - (ISLET.x - ISLET.r + 0.5)) * i / 4
			local z = SPUR.z + (SPUR.half + 1.9) * (j / 2 - 1)
			local r = workspace:Raycast(V3(x, 20, z), V3(0, -40, 0), isletP)
			if r then uHi = math.max(uHi, r.Position.Y) else uMiss += 1 end
		end
	end
	local edge = workspace:Raycast(V3(SPUR.x + 2.1, 20, SPUR.z), V3(0, -40, 0), isletP)
	local roadsF = map:FindFirstChild("Roads")
	local deck = roadsF and workspace:Raycast(V3(SPUR.x - 5, 20, SPUR.z), V3(0, -40, 0), params({ roadsF }))
	line(("ISLET: flat top %.3f .. %.3f at 20 points (none under %d); under the spur deck and 2 round it at most %.3f (25 points, %d with no islet) ; the 0.4 top 2.1 past the deck's end: %s %s; a road deck at (2175, 3300): %s"):format(
		iLo, iHi, iMiss, uHi, uMiss, if edge then ("%.3f"):format(edge.Position.Y) else "none",
		verdict(iMiss == 0 and iLo > ISLET.top - 0.01 and iHi < ISLET.top + 0.01 and uMiss == 0 and uHi <= ISLET.top - 0.1 + 0.001 and edge ~= nil and math.abs(edge.Position.Y - ISLET.top) < 0.01),
		if deck then ("its top y %.2f (%s)"):format(deck.Position.Y, deck.Instance:GetFullName()) else "none yet"))
	-- THE RUNWAY'S HEAD: on a street deck's south edge, flush (its top 420.4), or no deck yet (then "apply" again after U1's)
	local roadsP = roadsF and params({ roadsF })
	local head = roadsP and workspace:Raycast(V3(CX, DECK + 10, z0 - 0.3), V3(0, -20, 0), roadsP)
	local headInside = roadsP and workspace:Raycast(V3(CX, DECK + 10, z0 + 0.3), V3(0, -20, 0), roadsP)
	local headOk = head ~= nil and math.abs(head.Position.Y - DECK) < 0.02 and not (headInside and headInside.Position.Y > DECK - 0.15)
	line(("RUNWAY HEAD: starts at z %.2f; %s %s"):format(z0, if head then ("a street deck ends there, its top %.3f (the runway's %.1f)%s"):format(head.Position.Y, DECK,
		if headInside and headInside.Position.Y > DECK - 0.15 then ", BUT A DECK GOES ON OVER THE RUNWAY" else "") else "no street deck at its head yet: run \"apply\" again after U1's roads",
		verdict(headOk)))
	-- THE CABLES' LINES: each from its point (attribute From) to the rock (To), not across the road's tube past its first 70
	-- studs, the low bend, the landing or the lot
	local cBad, cNotes = 0, {}
	for _, p in (if folders.Cables then folders.Cables:GetChildren() else {}) do
		local P, Q = p:GetAttribute("From"), p:GetAttribute("To")
		if typeof(P) == "Vector3" and typeof(Q) == "Vector3" then
			local why = cableCrosses(P, Q)
			if why then
				cBad += 1
				if #cNotes < 4 then table.insert(cNotes, p.Name .. ": " .. why) end
			end
		end
	end
	line(("CABLES: %d, crossing what they must not %d %s%s"):format(byPiece.Cables or 0, cBad, verdict(cBad == 0), if #cNotes > 0 then " (" .. table.concat(cNotes, "; ") .. ")" else ""))
	-- 7 THE SHELL: rays from inside the rock's hollow outward (2,000 directions from each point that is not in a part):
	-- none may get out without meeting rock, slab or rim
	local shellP = params({ folders.Rock, folders.Slab, folders.Rim, folders.Runway })
	local shellRecs = {}
	for _, r in recs do
		if r.piece == "Rock" or r.piece == "Slab" or r.piece == "Rim" then table.insert(shellRecs, r) end
	end
	local origins, escaped, cast = 0, 0, 0
	for _, o in { V3(CX, 400, CZ), V3(CX, 360, CZ), V3(CX, 320, CZ), V3(CX, 290, CZ), V3(CX, 255, CZ), V3(CX + 300, 395, CZ), V3(CX - 300, 395, CZ), V3(CX, 395, CZ + 250), V3(CX, 395, CZ - 250), V3(CX + 200, 340, CZ + 120), V3(CX - 180, 320, CZ - 90) } do
		local inside = false
		for _, r in shellRecs do
			if inRec(r, o, 0.01) then inside = true break end
		end
		if inside then continue end
		origins += 1
		local m = 2000
		for i = 0, m - 1 do
			local yy = 1 - 2 * (i + 0.5) / m
			local rad = math.sqrt(1 - yy * yy)
			local ph = i * 2.399963229728653
			local d = V3(math.cos(ph) * rad, yy, math.sin(ph) * rad)
			cast += 1
			if not workspace:Raycast(o, d * 3000, shellP) then escaped += 1 end
		end
	end
	line(("SHELL: %d rays from %d points inside the hollow of the rock: %d got out %s"):format(cast, origins, escaped, verdict(escaped == 0)))
	-- 8 the densest spot: every part and light of the place within 1,024 of the city's centre
	local near, nearL = 0, 0
	local c0 = V3(CX, TOP, CZ)
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			if (d.CFrame.Position - c0).Magnitude <= 1024 then near += 1 end
		elseif d:IsA("Light") and d.Parent and d.Parent:IsA("BasePart") then
			if (d.Parent.CFrame.Position - c0).Magnitude <= 1024 then nearL += 1 end
		end
	end
	line(("NEAR: %d parts and %d lights of the whole place within 1,024 of (2000, 419.8, 4700) (Downtown's: 14,816 / 228)"):format(near, nearL))
	table.insert(out, 1, ("CHECKS: %s"):format(if bad == 0 then "all ok" else ("%d to look at"):format(bad)))
	return table.concat(out, "\n")
end
if mode == "check" then
	local f = land and land:FindFirstChild(NAME)
	state.phase = "checks"
	return done(if f then runChecks(f) else "Map.MXLand." .. NAME .. " does not stand")
end
if mode == "dry" then
	return done("DRY RUN (nothing built)\n" .. planText())
end
state.phase = "build"

----------------------------------------------------------------------------------------
-- BUILDING ("apply")
----------------------------------------------------------------------------------------
C.waypoint("Before MX sky rock (apply)")
local undone = undo()
land = L.folder(map, "MXLand")
local root = Instance.new("Folder")
root.Name = NAME
root:SetAttribute("MX", true)
local folders = {}
for _, n in { "Slab", "Rim", "Rock", "Runway", "Islet", "Target", "Lights", "Cables", "Clouds" } do
	local f = Instance.new("Folder")
	f.Name = n
	f.Parent = root
	folders[n] = f
end
-- a lit part the game's way (no Neon: DayNightController swaps colour by the NightLight tag), built in its night look;
-- `range` adds a PointLight (as 62_roadstunts.lua's lit)
local function lit(p: BasePart, color: Color3, range: number?)
	local night = color:Lerp(Color3.new(1, 1, 1), 0.3)
	p.Material, p.Color = MAT.SmoothPlastic, night
	p:SetAttribute("NightMaterial", "SmoothPlastic")
	p:SetAttribute("NightColor", night)
	p:SetAttribute("NightTransparency", 0)
	p:SetAttribute("DayMaterial", "SmoothPlastic")
	p:SetAttribute("DayColor", color:Lerp(GREY, 0.45))
	CS:AddTag(p, "NightLight")
	if range then
		local pl = Instance.new("PointLight")
		pl.Range, pl.Brightness, pl.Color, pl.Shadows = range, 1.3, color, false
		pl.Parent = p
		CS:AddTag(pl, "NightLight")
	end
end
local SMOOTH = Enum.SurfaceType.Smooth
for _, s in specs do
	local p = Instance.new(s.class) :: BasePart
	p.Anchored = true
	p.CanTouch = false
	-- (CanQuery can be off only once CanCollide is: one statement each, in this order)
	p.CanCollide = s.solid
	p.CanQuery = s.solid
	p.CastShadow = s.shadow
	p.TopSurface, p.BottomSurface = SMOOTH, SMOOTH
	if s.shape == "Cylinder" then (p :: Part).Shape = Enum.PartType.Cylinder end
	p.Material, p.Color = s.look.Material, s.look.Color
	if s.look.MaterialVariant then p.MaterialVariant = s.look.MaterialVariant end
	p.Name, p.Size, p.CFrame = s.name, s.size, s.cf
	p:SetAttribute("MX", true)
	for k, v in s.extra.attrs or {} do p:SetAttribute(k, v) end
	if s.extra.lit then lit(p, s.extra.lit, s.extra.range) end
	p.Parent = folders[s.piece]
end
-- the clouds: copies of the model, scaled, set down, made not solid
local cloudScripts = 0
if proto and protoBox then
	local across0 = math.max(protoBox.X, protoBox.Z)
	for i, c in cloudPlan do
		local m = proto:Clone() :: Model
		for _, d in m:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
				cloudScripts += 1
			end
		end
		m.Name = ("Cloud_%02d"):format(i)
		m:ScaleTo(m:GetScale() * c.across / across0)
		local bcf = m:GetBoundingBox()
		m:PivotTo(CFrame.new(c.c) * CFrame.Angles(0, c.yaw, 0) * bcf:ToObjectSpace(m:GetPivot()))
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
				d.CastShadow = false
			end
		end
		m:SetAttribute("MX", true)
		m:SetAttribute("Kind", c.kind)
		m.Parent = folders.Clouds
	end
end
root:SetAttribute("RunwayStart", runZ0)
root.Parent = land
C.waypoint("MX sky rock (apply)")
state.phase = "checks"
return done(("APPLIED into Map.MXLand.%s (before: %s)%s\n%s\n%s"):format(NAME, undone, if cloudScripts > 0 then ("; %d scripts found in the cloud copies and destroyed"):format(cloudScripts) else "",
	planText(), runChecks(root)))
