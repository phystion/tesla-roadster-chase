-- !! HALO CITY MOVED (map-expansion/35_halo_move.lua, contracts/D_halo_move.md): once that file's "apply" has run (what
-- !! moved carries attribute MXHaloMoved), everything inside the beltway stands T = (2048, 0, -5120) from where this
-- !! layout puts it, and after its "data" so do RoadNetwork's CITY2 nodes there. So City 2's own builders must NOT be run
-- !! again for anything inside the beltway: they would build it back here. (The Bayline, the mountain, the Summit Road,
-- !! the charge plaza, the balloon field and the Midway stay where this layout puts them.)
-- city2/layout.lua: the City 2 plan as data (user, 2026-11-14: "add a new city as well -> reference night city map for
-- road for the "highway" connecting the two cities ..."; then "for city 2 like in gta add more depth interms of roads not
-- all being flat going up and down/ up mountains/down etc. make sure to keep lights and cars that follow traffic laws").
-- Stage 1 = the BAYLINE highway: straight on from the East Viaduct's end (node CO_HS, the viaduct's own heading), through
-- the middle east mountain in a copy of the game's own Coast tunnel, over a rolling land bridge to City 2's West Gate.
-- Same shape as mt2/layout*.lua for the builders: W.Chains, W.TOP, plus the new land's shape (W.sdf / W.height).
local V3 = Vector3.new
local W = {}
W.TOP = 0.4
W.SURF = -0.2 -- the visible ground level of the old plain
W.SEA = -3
W.FLOOR = -22 -- sea floor (the old sea's)

-- the axis: from CO_HS along the viaduct's last heading; it passes through the mountain's centre (3850, 450)
W.A = V3(3300, 0, 300)
local ul = math.sqrt(550 * 550 + 150 * 150)
local ux, uz = 550 / ul, 150 / ul
W.U = V3(ux, 0, uz)
W.R = V3(-uz, 0, ux) -- right of travel (south-west side going east)
W.Tunnel = { t0 = 314, t1 = 826, half = 62 } -- along the axis from A; the mountain's sides are at t ~310 and ~828
W.AxisZ = 576 -- the highway's east leg and City 2's west boulevard run due east on this line
W.City = { x = 8900, z = 576, r = 800 } -- the core's middle (until 2026-11-14: 5500; the user: "needs to be furthur away and way bigger")
W.Bridge = { cx = 4445, cz = 576, hx = 455, hz = 480, corner = 140 }
W.Mainland = 4000 -- the old slab's east edge
W.Slab = { x0 = 4000, x1 = 11424, z0 = -2400, z1 = 3744 } -- the new terrain (29 x 24 tiles of 256)
W.WallZ, W.WallX = -1540, 11150 -- the edge wall's two lines: along the north, down the east
W.Shore = 2290 -- the south shore's line (the old map's own, carried east): land north of it, the sea south
W.MergeX = 4192 -- tiles west of this hold the old mountains' overhang: existing solid voxels are kept
W.Bounds = { x0 = -2300, x1 = 11150, z0 = -1550, z1 = 2950 }
W.OldBounds = { x0 = -2300, x1 = 3600, z0 = -1550, z1 = 2950 }
W.Existing = { CO_HS = true }
W.EndX = 4800

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
local function smin(a: number, b: number, k: number): number
	local h = math.clamp(0.5 + 0.5 * (b - a) / k, 0, 1)
	return b + (a - b) * h - k * h * (1 - h)
end
-- signed distance to the land's edge (negative on land). ONE PLATFORM since 2026-11-14 (the user: "dont make it a
-- cricle, expand the entire platform too not just a section making it an island"): the old map's ground carried east as
-- far as the slab goes, the sea only along the south as on the old map. (Until then: an island joined by a land bridge.)
function W.sdf(x: number, z: number): number
	return z - W.Shore
end
-- the mountain's peninsula, north of the land bridge
W.Peak = { cx = 4560, cz = -135, hx = 410, hz = 335, corner = 140 } -- x 4150..4970, z -470..200 (a sea channel to City 2)
local function boxD(B: any, x: number, z: number): number
	local qx, qz = math.abs(x - B.cx) - (B.hx - B.corner), math.abs(z - B.cz) - (B.hz - B.corner)
	return math.sqrt(math.max(qx, 0) ^ 2 + math.max(qz, 0) ^ 2) + math.min(math.max(qx, qz), 0) - B.corner
end
-- the new land alone (bridge + city + mountain peninsula): the edge wall follows its shore
function W.sdfNew(x: number, z: number): number
	return z - W.Shore
end
-- THE BELTWAY's corners (x, z, corner radius), clockwise from the west junction: an irregular loop, not a circle
W.Belt = {
	{ 6950, 576 }, { 6950, -350, 450 }, { 7900, -1050, 450 }, { 10300, -1050, 500 }, { 10850, 0, 450 }, { 10850, 576 },
	{ 10850, 1500, 450 }, { 9800, 2050, 500 }, { 7700, 2050, 500 }, { 6950, 1500, 450 },
}
-- signed distance to the beltway's polygon (negative inside it)
function W.beltD(x: number, z: number): number
	local B = W.Belt
	local best, inside = math.huge, false
	local n = #B
	for i = 1, n do
		local a2, b2 = B[i], B[i % n + 1]
		local dx, dz = b2[1] - a2[1], b2[2] - a2[2]
		local u = math.clamp(((x - a2[1]) * dx + (z - a2[2]) * dz) / (dx * dx + dz * dz), 0, 1)
		local px, pz = a2[1] + dx * u - x, a2[2] + dz * u - z
		best = math.min(best, px * px + pz * pz)
		if (a2[2] > z) ~= (b2[2] > z) and x < a2[1] + dx * (z - a2[2]) / dz then inside = not inside end
	end
	local d = math.sqrt(best)
	return if inside then -d else d
end
-- THE HILLS between the old map and City 2 and round the beltway (GTA's countryside, not domes): long rolling ridges up
-- to ~60, level valleys between; none inside the beltway or within 120 of it, on the old bridge's places, on the
-- mountain's own ground, near the shore, the north wall or the east edge
function W.hills(x: number, z: number): number
	local m = smooth((W.beltD(x, z) - 120) / 500)
	if m <= 0 then return 0 end
	m *= smooth((boxD(W.Bridge, x, z) - 60) / 300) * smooth((boxD(W.Peak, x, z) - 40) / 250)
	m *= smooth((x - 4040) / 260) * smooth((W.Shore - z - 120) / 400)
	-- (level where the edge walls stand, z -1540 and x 11150; hills again behind them: the horizon)
	m *= smooth((math.abs(z - W.WallZ) - 36) / 200) * smooth((math.abs(x - W.WallX) - 36) / 200)
	if m <= 0 then return 0 end
	local f = 0.55 * math.sin(x / 430 + 1.3) * math.cos(z / 390 - 0.4) + 0.3 * math.sin((x + z) / 250 + 0.7) + 0.15 * math.cos((x - 1.7 * z) / 170)
	local v = math.max(0, f + 0.3) / 1.3
	return 62 * v ^ 1.4 * m
end
-- THE MOUNTAIN (user: "up mountains"): one long face climbing north at 33 % from z 170 to a 150-high top, flat for 40
-- studs inside its shore (the edge wall stands there), a steep back; a little crag on it
function W.peakY(x: number, z: number): number
	if z > 170 then return 0 end
	local f = smooth((-boxD(W.Peak, x, z) - 40) / 110)
	if f <= 0 then return 0 end
	local m = math.min(0.33 * (170 - z), 150)
	local crag = if m > 14 then 4.5 * math.sin(x / 37) * math.sin(z / 29) else 0
	return (m + crag) * f
end
-- the land bridge's roll: the ground (and the road on it) climbs to a level top and comes down again (crests at both
-- ends of the top; the two roadside places stand on it, level with the road)
local HUMP = { x0 = 4130, x1 = 4360, x2 = 4530, x3 = 4760, h = 16 }
W.Hump = HUMP
function W.roadY(x: number): number
	if x <= HUMP.x0 or x >= HUMP.x3 then return 0 end
	if x >= HUMP.x1 and x <= HUMP.x2 then return HUMP.h end
	local u = if x < HUMP.x1 then (x - HUMP.x0) / (HUMP.x1 - HUMP.x0) else (HUMP.x3 - x) / (HUMP.x3 - HUMP.x2)
	local s = math.sin(math.pi / 2 * u)
	return HUMP.h * s * s
end
-- how far a point is from the highway's centre line east of the tunnel (for the road bed's ground)
local T = 600 * math.tan(math.atan2(150, 550) / 2)
local tv = (W.AxisZ - W.A.Z) / uz -- the vertex where the axis meets z = AxisZ
W.Vertex = { t = tv, x = W.A.X + ux * tv, tangent = T, radius = 600 }
function W.offRoad(x: number, z: number): number
	if x >= W.Vertex.x then return math.abs(z - W.AxisZ) end
	return math.abs((x - W.A.X) * -uz + (z - W.A.Z) * ux)
end
-- visible ground height and material of the new land at (x, z): "Grass" | "Sand" | "Ground"
function W.height(x: number, z: number): (number, string)
	local d = W.sdf(x, z)
	if d <= 0 then
		local r = math.sqrt((x - W.City.x) ^ 2 + (z - W.City.z) ^ 2)
		-- under a deck: bare ground, 1.2 lower (the voxels' steps on the climbs would show through the road)
		local lvl = W.roadLevel(x, z)
		if lvl then return W.SURF + lvl - 1.2, "Ground" end
		local peak = W.peakY(x, z)
		local hill = W.hills(x, z)
		local plate = 1 - smooth(math.min(boxD(W.Bridge, x, z), boxD(W.Peak, x, z)) / 250)
		local h = W.SURF + W.roadY(x) * plate * smooth(-d / 90) + W.cityY(r) + peak + hill
		-- a road's bench in a hillside: level with the road beside it, back to the hillside over 36 (highways 70) studs
		local bl, bt = W.bench(x, z)
		if bl then
			h += (W.SURF + bl - h) * (1 - smooth(bt))
		end
		if r < W.PavedR then return h, "Pavement" end
		if peak > 95 or (bl and bt < 1 and peak + hill > 30) then return h, "Rock" end
		return h, if d > -14 then "Sand" else "Grass"
	elseif d < 36 then
		return W.SURF + (-4.6 - W.SURF) * (d / 36), "Sand"
	elseif d < 150 then
		return -4.6 + (W.FLOOR + 4.6) * smooth((d - 36) / 114), "Sand"
	end
	return W.FLOOR, "Sand"
end

-- the Bayline's points: leg 1 along the axis (t from A), the 600-radius bend, leg 2 due east to the West Gate; a point
-- every 20-28 studs where the road climbs or falls, so no joint turns the deck by more than ~4 %
local ts = { 0, 60, 130, 222, 314, 442, 570, 698, 826, 846, 866, 886, 906, 926, 946 }
local flat, tOf = {}, {}
for _, t in ts do
	table.insert(flat, V3(W.A.X + ux * t, 0, W.A.Z + uz * t))
	table.insert(tOf, t)
end
local t0 = tv - T
table.insert(flat, V3(W.A.X + ux * t0, 0, W.A.Z + uz * t0))
table.insert(tOf, t0)
local theta = math.atan2(150, 550)
local cxA, czA = W.Vertex.x + T, W.AxisZ - 600
for k = 1, 6 do
	local a = theta * (1 - k / 6)
	table.insert(flat, V3(cxA - 600 * math.sin(a), 0, czA + 600 * math.cos(a)))
	table.insert(tOf, t0 + 600 * theta * k / 6)
end
for _, x in { 4420, 4445, 4470, 4500, 4530 } do table.insert(flat, V3(x, 0, W.AxisZ)) end
local steps = math.ceil((HUMP.x3 - HUMP.x2) / 26)
for k = 1, steps do
	table.insert(flat, V3(HUMP.x2 + (HUMP.x3 - HUMP.x2) * k / steps, 0, W.AxisZ))
end
table.insert(flat, V3(W.EndX, 0, W.AxisZ))
local pts, widths, names = {}, {}, {}
local iT0, iT1
for i, p in flat do
	pts[i] = V3(p.X, W.roadY(p.X), p.Z)
	local t = tOf[i]
	-- (2026-11-21, the user: "for the highhways dont add a breakdown lane": 66 all the way; until then it widened to 96
	-- past the tunnel, the six lanes + a paved shoulder each side)
	widths[i] = 66
	names[i] = if i == 1 then "CO_HS" else string.format("BL_%02d", i)
	if t == W.Tunnel.t0 then iT0 = i end
	if t == W.Tunnel.t1 then iT1 = i end
end
W.Chains = {
	{ name = "Bayline", kind = "highway", width = 66, widths = widths, lanes = 6, speed = 95, pts = pts, nodes = names,
		trim0 = 22, lowStart = true, tunnel = { i0 = iT0, i1 = iT1 }, ground = true, lampStep = 112,
		-- openings in the barriers on the level top: south = the charge plaza, north = the balloon field
		mouths = { { side = 1, x = 4445, half = 34 }, { side = -1, x = 4445, half = 34 } },
		barrierGaps = { [1] = { { -1, 23.6 } }, [-1] = { { -1, 5 } } }, noPaint = { { -1, 28 } }, lampGaps = { { -1, 50 } },
		-- NO AI TRAFFIC on the Bayline (measured with Traffic.build on the copy, 2026-11-14): AI cars never enter a
		-- highway from a road, they turn round at the junction. As a "highway" the Bayline's cars turned round at the West
		-- Gate and emptied the old Coast highway's tour (360 cars for 504); as a 4-lane "road" (net = { kind = "road",
		-- lanes = 4, width = 44 }, one lane on its first edges) they turned round at CO_HS across the Coast highway and
		-- emptied it again (359 cars). Police, GPS and players use it. City 2's own streets carry AI traffic.
		traffic = false },
}
-- the two roadside places on the level top (50_sides.lua)
W.Charge = { x0 = 4365, x1 = 4525, z0 = 650, z1 = 780 } -- south of the road
W.Field = { x0 = 4365, x1 = 4525, z0 = 380, z1 = 502 } -- north of the road
W.Level = HUMP.h

----------------------------------------------------------------------------------------
-- CITY 2, stage 2: the streets. A round hill in three level terraces (the shore at 0, the mid terrace at 22, the top at
-- 32), climbed by six boulevards; three hexagonal ring streets, each crossing every boulevard square on a level terrace
-- (so every crossing is level and every climb ends in a crest). User: "like in gta ... not all being flat going up and
-- down ... make sure to keep lights and cars that follow traffic laws".
--   Spoke k (k = 0..5, 0 = west, towards the highway): 52 wide, 4 lanes, from the Spire ring out to Shore Drive; the
--              west one runs on to the Bayline's end (the West Gate), widening to the highway's 96.
--   Spire ring (apothem 100, level 32), Orbit (apothem 300, level 22; lights at all six crossings), Shore Drive
--              (apothem 620, level 0; lights at the West Gate crossing): 36 wide, 2 lanes; a side runs from one spoke's
--              crossing to the next through a rounded corner.
----------------------------------------------------------------------------------------
local CX, CZ = W.City.x, W.City.z
local TR = { r0 = 140, r1 = 240, r2 = 360, r3 = 600, top = 32, mid = 22 }
W.Terraces = TR
function W.cityY(r: number): number
	if r <= TR.r0 then return TR.top end
	if r <= TR.r1 then return TR.top - (TR.top - TR.mid) * smooth((r - TR.r0) / (TR.r1 - TR.r0)) end
	if r <= TR.r2 then return TR.mid end
	if r <= TR.r3 then return TR.mid * (1 - smooth((r - TR.r2) / (TR.r3 - TR.r2))) end
	return 0
end
W.PavedR = 372 -- inside this the ground is pavement (the upper city), outside grass
local function ang(k: number): number
	return math.pi + k * math.pi / 3
end
local function polar(a: number, r: number): (number, number)
	return CX + r * math.cos(a), CZ + r * math.sin(a)
end
local endName = names[#names] -- the Bayline's last node: the West Gate
W.Signals = {}
local SPOKE_R = { 100, 140, 165, 190, 215, 240, 300, 360 }
for r = 384, 576, 24 do table.insert(SPOKE_R, r) end
table.insert(SPOKE_R, 600)
table.insert(SPOKE_R, 620)
local function junctionName(r: number, k: number): string?
	return if r == 100 then "C2P" .. k elseif r == 300 then "C2O" .. k elseif r == 620 then "C2H" .. k else nil
end
for k = 0, 5 do
	local list = table.clone(SPOKE_R)
	local cp, cw, cn, junctions = {}, {}, {}, {}
	for i, r in list do
		local x, z = polar(ang(k), r)
		cp[i] = V3(x, W.cityY(r), z)
		cw[i] = 52
		cn[i] = junctionName(r, k) or string.format("C2S%d_%d", k, r)
		if r == 300 then
			table.insert(junctions, { i = i, half = 18 })
			table.insert(W.Signals, cn[i])
		elseif r == 620 then
			table.insert(W.Signals, cn[i]) -- (every boulevard runs on from here into the outer city: a crossing with lights)
		end
	end
	table.insert(W.Chains, { name = "Spoke" .. k, root = "City2", kind = "road", width = 52, widths = cw, lanes = 4, speed = 70, pts = cp, nodes = cn,
		trim0 = 18, stop0 = true, trim1 = 18, stop1 = true, junctions = junctions, lampStep = 150, newLand = true })
end
-- a hexagonal ring: side k from spoke k's crossing to spoke k + 1's, through a corner of radius R
local function ring(prefix: string, apothem: number, R: number, chords: number, step: number, opts: { [string]: any })
	local y = W.cityY(apothem)
	for k = 0, 5 do
		local a0, a1 = ang(k), ang(k + 1)
		local half = apothem * math.tan(math.pi / 6) -- the crossing to the corner's vertex
		local T = R * math.tan(math.pi / 6)
		local mx, mz = polar(a0, apothem)
		local tx, tz = -math.sin(a0), math.cos(a0) -- along side k, towards spoke k + 1
		local flatPts = { V3(mx, y, mz) }
		local straight = half - T
		local n = math.max(1, math.ceil(straight / step))
		for i = 1, n do
			table.insert(flatPts, V3(mx + tx * straight * i / n, y, mz + tz * straight * i / n))
		end
		local sx, sz = mx + tx * straight, mz + tz * straight
		local ccx, ccz = sx - math.cos(a0) * R, sz - math.sin(a0) * R -- the corner's centre (inside the ring)
		for i = 1, chords do
			local a = a0 + (math.pi / 3) * i / chords
			table.insert(flatPts, V3(ccx + R * math.cos(a), y, ccz + R * math.sin(a)))
		end
		local ex, ez = polar(a1, apothem)
		local ux2, uz2 = -math.sin(a1), math.cos(a1)
		for i = n - 1, 0, -1 do
			table.insert(flatPts, V3(ex - ux2 * straight * i / n, y, ez - uz2 * straight * i / n))
		end
		local cn = {}
		for i = 1, #flatPts do
			cn[i] = if i == 1 then opts.junction(k) elseif i == #flatPts then opts.junction((k + 1) % 6)
				elseif opts.apex and i == 1 + n + chords / 2 then opts.apex(k) else string.format("%s%d_%02d", prefix, k, i)
		end
		local t0, t1 = opts.trim(k), opts.trim((k + 1) % 6)
		table.insert(W.Chains, { name = opts.name .. k, root = "City2", kind = "road", width = 36, lanes = 2, speed = opts.speed, pts = flatPts, nodes = cn,
			trim0 = t0, stop0 = t0 ~= nil, trim1 = t1, stop1 = t1 ~= nil, lampStep = opts.lampStep, newLand = true })
	end
end
ring("C2A", 100, 30, 4, 60, { name = "SpireRing", speed = 40, lampStep = 150, junction = function(k) return "C2P" .. k end, trim = function(k) return nil end,
	apex = function(k) return "C2Q" .. k end })
ring("C2B", 300, 60, 3, 140, { name = "Orbit", speed = 55, lampStep = 150, junction = function(k) return "C2O" .. k end, trim = function(k) return 26 end })
ring("C2C", 620, 100, 4, 130, { name = "ShoreDrive", speed = 60, lampStep = 160, junction = function(k) return "C2H" .. k end,
	trim = function(k) return nil end })

----------------------------------------------------------------------------------------
-- CITY 2, stage 2b: the raised HALO, its three skyways and the Gate Flyover; the mountain's SUMMIT ROAD.
--   Halo        a level hexagonal expressway (the game's highway: 66 wide, barriers, lamps on the barriers) on piers
--               at 40, apothem 430: over the six boulevards (22 clear) and the outer hillside. Six chains, corner to corner.
--   Skyway j    (j = 0, 2, 4: the corners between spokes 0-1, 2-3, 4-5) from the Spire ring's corner on the hilltop (32)
--               straight out over the Orbit's corner to the Halo's corner (40): 36 wide, barriers, piers.
--   GateFlyover off the Bayline's south side at the east end of the bridge's level top (x 4530, 16), east beside the
--               west boulevard, up to the Halo's west side (40): the highway's own way onto the Halo.
--   SummitRoad  off the Bayline's north side through the balloon field, round to the mountain's foot and up its face
--               in three legs and two hairpins at 12 % to a pad near the top.
-- None of these carries AI traffic (the Halo is tried with it in 60_world's check; see NOTES).
----------------------------------------------------------------------------------------
local function blNode(x: number): string
	for i, q in pts do
		if math.abs(q.X - x) < 0.01 and math.abs(q.Z - W.AxisZ) < 0.01 then return names[i] end
	end
	error("no Bayline node at x " .. x)
end
-- a polyline through `verts` ({ x, z, radius? }), corners rounded (mt2/layout_mid.lua's)
local function pathF(verts, maxLine: number, maxChord: number): { Vector3 }
	local out = { V3(verts[1][1], 0, verts[1][2]) }
	local px, pz = verts[1][1], verts[1][2]
	local function line(bx, bz)
		local len = math.sqrt((bx - px) ^ 2 + (bz - pz) ^ 2)
		if len < 0.5 then return end
		local n = math.max(1, math.ceil(len / maxLine))
		for k = 1, n do
			table.insert(out, V3(px + (bx - px) * k / n, 0, pz + (bz - pz) * k / n))
		end
		px, pz = bx, bz
	end
	for i = 2, #verts do
		local v, nxt = verts[i], verts[i + 1]
		if nxt and v[3] then
			local ax, az = v[1] - verts[i - 1][1], v[2] - verts[i - 1][2]
			local al = math.sqrt(ax * ax + az * az); ax, az = ax / al, az / al
			local wx, wz = nxt[1] - v[1], nxt[2] - v[2]
			local wl = math.sqrt(wx * wx + wz * wz); wx, wz = wx / wl, wz / wl
			local cross = ax * wz - az * wx
			local th = math.acos(math.clamp(ax * wx + az * wz, -1, 1))
			local t = v[3] * math.tan(th / 2)
			assert(t < al and t < wl, "fillet " .. i .. " does not fit")
			local sx, sz = v[1] - ax * t, v[2] - az * t
			line(sx, sz)
			local sign = if cross >= 0 then 1 else -1
			local cx, cz = sx + -az * v[3] * sign, sz + ax * v[3] * sign
			local rx, rz = sx - cx, sz - cz
			local n = math.max(2, math.ceil(v[3] * th / maxChord))
			for k = 1, n do
				local a = sign * th * k / n
				local c, sn = math.cos(a), math.sin(a)
				table.insert(out, V3(cx + rx * c - rz * sn, 0, cz + rx * sn + rz * c))
			end
			px, pz = v[1] + wx * t, v[2] + wz * t
		else
			line(v[1], v[2])
		end
	end
	return out
end
-- a corner of a hexagonal ring: the point at fraction f (0..1) of the rounded corner between sides j and j + 1
local function cornerPoint(apothem: number, R: number, j: number, f: number): (number, number)
	local a0 = ang(j)
	local straight = apothem * math.tan(math.pi / 6) - R * math.tan(math.pi / 6)
	local mx, mz = polar(a0, apothem)
	local sx, sz = mx - math.sin(a0) * straight, mz + math.cos(a0) * straight
	local a = a0 + (math.pi / 3) * f
	return sx - math.cos(a0) * R + R * math.cos(a), sz - math.sin(a0) * R + R * math.sin(a)
end
local HALO = { apothem = 430, y = 40, R = 120, chords = 6, flyOff = 94 }
W.Halo = HALO
local SKY = { [0] = true, [2] = true, [4] = true }
for k = 0, 5 do
	local prev = (k + 5) % 6
	local hp, hn = {}, {}
	local function add(x: number, z: number, name: string)
		table.insert(hp, V3(x, HALO.y, z))
		table.insert(hn, name)
	end
	for i = 3, 6 do
		local x, z = cornerPoint(HALO.apothem, HALO.R, prev, i / HALO.chords)
		add(x, z, if i == 3 then "C2X" .. prev else string.format("C2D%d_%d", prev, i))
	end
	local mx, mz = polar(ang(k), HALO.apothem)
	local tx, tz = -math.sin(ang(k)), math.cos(ang(k))
	local flyI
	if k == 0 then
		add(mx - tx * HALO.flyOff, mz - tz * HALO.flyOff, "C2XF")
		flyI = #hp
	end
	add(mx, mz, "C2XM" .. k)
	for i = 0, 3 do
		local x, z = cornerPoint(HALO.apothem, HALO.R, k, i / HALO.chords)
		add(x, z, if i == 3 then "C2X" .. k else string.format("C2D%d_%d", k, i))
	end
	table.insert(W.Chains, { name = "Halo" .. k, root = "City2", kind = "highway", width = 66, lanes = 6, speed = 95, pts = hp, nodes = hn,
		raised = true, piers = true, deckLamps = true, lampStep = 112, newLand = true, traffic = false,
		-- the inner barrier (right of travel) is open where a skyway lands, the outer one where the flyover does
		gapStart = if SKY[prev] then { side = 1, len = 22 } else nil, gapEnd = if SKY[k] then { side = 1, len = 22 } else nil,
		mouths = if flyI then { { side = -1, i = flyI, half = 21 } } else nil })
end
for j = 0, 4, 2 do
	local a = ang(j) + math.pi / 6
	local x1, z1 = cornerPoint(100, 30, j, 0.5)
	local x2, z2 = cornerPoint(HALO.apothem, HALO.R, j, 0.5)
	local r1 = math.sqrt((x1 - CX) ^ 2 + (z1 - CZ) ^ 2)
	local r2 = math.sqrt((x2 - CX) ^ 2 + (z2 - CZ) ^ 2)
	local sp, sn = {}, {}
	local rs = { r1, 140, 175, 210, 245, 280, 320, 360, 400, 440, r2 }
	for i, r in rs do
		sp[i] = V3(CX + r * math.cos(a), TR.top + (HALO.y - TR.top) * smooth((r - 150) / 150), CZ + r * math.sin(a))
		sn[i] = if i == 1 then "C2Q" .. j elseif i == #rs then "C2X" .. j else string.format("C2K%d_%d", j, i)
	end
	table.insert(W.Chains, { name = "Skyway" .. j, root = "City2", kind = "road", width = 36, lanes = 2, speed = 55, pts = sp, nodes = sn,
		raised = true, piers = true, barriers = true, deckLamps = true, lampStep = 170, newLand = true, traffic = false,
		trim0 = 18, stop0 = true, trim1 = 33, stop1 = true, barrierGaps = { [1] = { { -1, 26 } }, [-1] = { { -1, 26 } } } })
end
-- (the Gate Flyover from the Bayline up to the Halo is gone: since 2026-11-14 the city is 3,400 further east)
do
	local flat3 = pathF({ { 4445, W.AxisZ }, { 4445, 484, 36 }, { 4730, 484, 60 }, { 4730, 150, 45 }, { 4300, 40, 32 }, { 4760, -110, 32 }, { 4330, -250 } }, 50, 22)
	local arcs = { 0 }
	for i = 2, #flat3 do arcs[i] = arcs[i - 1] + (flat3[i] - flat3[i - 1]).Magnitude end
	local s0 -- the climb starts where the road, going north along x 4730, reaches the mountain's foot
	for i, q in flat3 do
		if q.Z <= 172 then s0 = arcs[i] break end
	end
	local total = arcs[#flat3]
	local GRADE, EASE = 0.12, 40
	local function rise(d: number): number
		if d <= 0 then return 0 end
		-- (the last 52 studs are level: the summit pad, 46 in radius, lies on them)
		local L = total - s0 - 52
		d = math.min(d, L)
		local up = if d < EASE then GRADE * d * d / (2 * EASE) else GRADE * (d - EASE / 2)
		local left = L - d
		if left < EASE then up -= GRADE * (EASE - left) ^ 2 / (2 * EASE) end
		return up
	end
	local mp, mn = {}, {}
	local y0 = W.roadY(4730)
	for i, q in flat3 do
		local y = if arcs[i] <= s0 then W.roadY(q.X) else y0 + rise(arcs[i] - s0)
		mp[i] = V3(q.X, y, q.Z)
		mn[i] = if i == 1 then blNode(4445) else string.format("C2M_%02d", i)
	end
	W.Summit = { pos = mp[#mp], r = 46 }
	table.insert(W.Chains, { name = "SummitRoad", root = "City2", kind = "road", width = 36, lanes = 2, speed = 45, pts = mp, nodes = mn,
		bench = true, lampStep = 190, newLand = true, traffic = false, trim0 = 33, stop0 = true, endPad = 46 })
end

----------------------------------------------------------------------------------------
-- THE PLATFORM (2026-11-14): the highway on to City 2 and its BELTWAY, Night City's layout (the user: "see nnight city
-- map for the highway layout to this new city"): a highway that sweeps to the city and becomes a ring road round it.
--   Midway    the Bayline carried on from its old end (x 4800) through the hills in long curves (radius 400-550) to the
--             beltway's west junction; it rolls 12 up and down; the game's highway, 96 wall to wall; no AI traffic.
--   BeltN / BeltS  the beltway, two halves between the west and east junctions; the game's highway look, 96 wall to
--             wall; in the road data a 4-lane road 44 wide (AI traffic on its two inner lanes each way: a "highway"
--             there makes every car from a street turn round at the junction, which emptied the Coast's tour twice).
--   AeroWest / AeroEast  the main boulevard: the core's west and east boulevards carried out to the beltway.
----------------------------------------------------------------------------------------
do
	local JW, JE = "C2JW", "C2JE"
	local function chainOf(flatPts: { Vector3 }, yAt: (number, Vector3) -> number, first: string, last: string, prefix: string): ({ Vector3 }, { string })
		local arcs = { 0 }
		for i = 2, #flatPts do arcs[i] = arcs[i - 1] + (flatPts[i] - flatPts[i - 1]).Magnitude end
		local cp, cn = {}, {}
		for i, q in flatPts do
			cp[i] = V3(q.X, yAt(arcs[i] / arcs[#flatPts], q), q.Z)
			cn[i] = if i == 1 then first elseif i == #flatPts then last else string.format("%s_%02d", prefix, i)
		end
		return cp, cn
	end
	local B = W.Belt
	-- Midway: in from the Bayline's end heading east, two long bends, into the west junction heading east
	local mid = pathF({ { W.EndX, W.AxisZ }, { 5000, W.AxisZ, 500 }, { 5500, 300, 550 }, { 6250, 880, 400 }, { 6700, W.AxisZ, 450 }, { B[1][1], B[1][2] } }, 45, 40)
	local mp, mn = chainOf(mid, function(u) -- level at both ends, three gentle rises between
		local e = smooth(u / 0.08) * smooth((1 - u) / 0.1)
		return 12 * math.sin(math.pi * u * 3) ^ 2 * e
	end, endName, JW, "C2MW")
	table.insert(W.Chains, { name = "Midway", root = "City2", kind = "highway", width = 66, lanes = 6, speed = 95, pts = mp, nodes = mn,
		lampStep = 150, newLand = true, traffic = false, bench = true, benchAll = true, blend = 70, trim1 = 33, stop1 = true })
	-- the beltway's two halves (clockwise: the city on the right of travel)
	-- THE OUTER CITY's streets (inside the beltway, round the core; level ground):
	--   AeroWest / AeroEast  the main boulevard: the core's west and east boulevards carried out to the beltway's two
	--                        junctions (52 wide, 4 lanes), lights where the avenues cross.
	--   OuterN / OuterS      the Outer Avenue, a rounded rectangle x 7500..10250, z -550..1702, in two halves between
	--                        its crossings of the main boulevard (40 wide, 2 lanes).
	--   Av8000 / Av9800 N, S cross avenues from the main boulevard to the Outer Avenue; St0 / St1152 W, E short streets.
	--   Radial1, 2, 4, 5     the core's other four boulevards carried out from Shore Drive (lights there), bending to
	--                        meet the Outer Avenue square on; Link1, 2, 4, 5 on from there to the beltway (an opening
	--                        in its inner barrier).
	local function G(x: number, z: number): string
		return (string.gsub(string.format("C2G%d_%d", x, z), "-", "m"))
	end
	local function with(base: any, extra: any): any
		local t = table.clone(base)
		for k, v in extra do t[k] = v end
		return t
	end
	-- a chain along `verts` ({ x, z, radius?, n = node name?, j = half a crossing's box?, m = half a barrier opening? });
	-- every vertex without a radius is a named node of the road data (n, else by its place)
	local function lay(name: string, verts: { any }, prefix: string, props: any)
		local flat = pathF(verts, 150, 50)
		local cn, junctions, mouths = {}, {}, {}
		for i in flat do cn[i] = string.format("%s_%02d", prefix, i) end
		for _, v in verts do
			if v[3] then continue end
			local idx
			for i, q in flat do
				if math.abs(q.X - v[1]) < 0.01 and math.abs(q.Z - v[2]) < 0.01 then idx = i break end
			end
			assert(idx, name .. ": a vertex is not on its line")
			cn[idx] = v.n or G(v[1], v[2])
			if v.j then table.insert(junctions, { i = idx, half = v.j }) end
			if v.m then table.insert(mouths, { side = 1, i = idx, half = v.m }) end
		end
		local ch = table.clone(props)
		ch.name, ch.root, ch.pts, ch.nodes, ch.newLand = name, "City2", flat, cn, true
		if #junctions > 0 then ch.junctions = junctions end
		if #mouths > 0 then ch.mouths = mouths end
		table.insert(W.Chains, ch)
	end
	local X = { 7500, 8000, 9800, 10250 } -- the avenues
	local LX = { 8370, 9430 } -- where the radial boulevards meet the Outer Avenue, and the links on to the beltway
	local ZN, ZS, ZA = -550, 1702, { 0, 1152 }
	W.Outer = { x = X, lx = LX, zn = ZN, zs = ZS, za = ZA }
	-- the beltway's two halves (clockwise: the city on the right of travel)
	local NET = { kind = "highway", lanes = 6, width = 66, speed = 95 } -- (TRIAL 2026-11-14: a closed loop of highway; was road, 4 lanes, 44)
	-- (66 wide since 2026-11-21: no breakdown lane; the openings at the two junctions = the meeting road's half width + 4)
	local HW = { kind = "highway", width = 66, lanes = 6, speed = 95, lampStep = 220, net = NET, bench = true, benchAll = true, blend = 70 }
	lay("BeltN", { { B[1][1], B[1][2], n = JW }, B[2], B[3], { LX[1], B[3][2], m = 26 }, { LX[2], B[3][2], m = 26 }, B[4], B[5], { B[6][1], B[6][2], n = JE } },
		"C2BN", with(HW, { gapStart = { side = -1, len = 37 }, gapStart2 = { side = 1, len = 30 }, gapEnd = { side = 1, len = 30 } }))
	lay("BeltS", { { B[6][1], B[6][2], n = JE }, B[7], B[8], { LX[2], B[8][2], m = 26 }, { LX[1], B[8][2], m = 26 }, B[9], B[10], { B[1][1], B[1][2], n = JW } },
		"C2BS", with(HW, { gapStart = { side = 1, len = 30 }, gapEnd = { side = -1, len = 37 }, gapEnd2 = { side = 1, len = 30 } }))
	local ST = { kind = "road", width = 40, lanes = 2, speed = 60, lampStep = 170, stop0 = true, stop1 = true }
	local BV = { kind = "road", width = 52, lanes = 4, speed = 70, lampStep = 170, stop0 = true, stop1 = true }
	lay("AeroWest", { { CX - 620, CZ, n = "C2H0" }, { X[2], CZ, j = 22 }, { X[1], CZ, j = 22 }, { B[1][1], CZ, n = JW } }, "C2AW", with(BV, { trim0 = 18, trim1 = 33 }))
	lay("AeroEast", { { CX + 620, CZ, n = "C2H3" }, { X[3], CZ, j = 22 }, { X[4], CZ, j = 22 }, { B[6][1], CZ, n = JE } }, "C2AE", with(BV, { trim0 = 18, trim1 = 33 }))
	lay("OuterN", { { X[1], CZ }, { X[1], ZA[1], j = 22 }, { X[1], ZN, 120 }, { X[2], ZN, j = 22 }, { LX[1], ZN, j = 28 }, { LX[2], ZN, j = 28 }, { X[3], ZN, j = 22 },
		{ X[4], ZN, 120 }, { X[4], ZA[1], j = 22 }, { X[4], CZ } }, "C2ON", with(ST, { trim0 = 26, trim1 = 26 }))
	lay("OuterS", { { X[4], CZ }, { X[4], ZA[2], j = 22 }, { X[4], ZS, 120 }, { X[3], ZS, j = 22 }, { LX[2], ZS, j = 28 }, { LX[1], ZS, j = 28 }, { X[2], ZS, j = 22 },
		{ X[1], ZS, 120 }, { X[1], ZA[2], j = 22 }, { X[1], CZ } }, "C2OS", with(ST, { trim0 = 26, trim1 = 26 }))
	for _, x in { X[2], X[3] } do
		lay("Av" .. x .. "N", { { x, CZ }, { x, ZA[1], j = 22 }, { x, ZN } }, "C2V" .. x .. "N", with(ST, { trim0 = 26, trim1 = 20 }))
		lay("Av" .. x .. "S", { { x, CZ }, { x, ZA[2], j = 22 }, { x, ZS } }, "C2V" .. x .. "S", with(ST, { trim0 = 26, trim1 = 20 }))
	end
	for _, z in ZA do
		lay("St" .. z .. "W", { { X[1], z }, { X[2], z } }, "C2T" .. z .. "W", with(ST, { trim0 = 20, trim1 = 20 }))
		lay("St" .. z .. "E", { { X[3], z }, { X[4], z } }, "C2T" .. z .. "E", with(ST, { trim0 = 20, trim1 = 20 }))
	end
	for _, k in { 1, 2, 4, 5 } do
		local hx, hz = polar(ang(k), 620)
		local dx, dz = math.cos(ang(k)), math.sin(ang(k))
		local lx = if k == 1 or k == 5 then LX[1] else LX[2]
		local zEnd = if k <= 2 then ZN else ZS
		local t = (lx - hx) / dx
		lay("Radial" .. k, { { hx, hz, n = "C2H" .. k }, { lx, hz + dz * t, 200 }, { lx, zEnd } }, "C2R" .. k, with(BV, { trim0 = 18, trim1 = 20 }))
		lay("Link" .. k, { { lx, zEnd }, { lx, if k <= 2 then B[3][2] else B[8][2] } }, "C2L" .. k, with(ST, { trim0 = 20, trim1 = 33 }))
	end
	for _, x in X do table.insert(W.Signals, G(x, CZ)) end
	-- (no lights at the beltway's two junctions: a highway there keeps its dense traffic only with no light on it;
	-- the boulevards and the Midway give way at them)
end

-- every laid segment on the new land that lies ON the ground, in a 128-stud grid: the terrain is bare and 1.2 lower
-- under a deck. Raised decks (the Halo, the skyways, the flyover) are not in it. BENCH: the mountain road's segments
-- with 40 studs each side, for the bench cut into the hillside.
local GRID, BENCH, NEAR = {}, {}, {}
local function register(grid, s, reach)
	for gx = math.floor((math.min(s.ax, s.bx) - reach) / 128), math.floor((math.max(s.ax, s.bx) + reach) / 128) do
		for gz = math.floor((math.min(s.az, s.bz) - reach) / 128), math.floor((math.max(s.az, s.bz) + reach) / 128) do
			local key = gx * 4096 + gz
			grid[key] = grid[key] or {}
			table.insert(grid[key], s)
		end
	end
end
for _, ch in W.Chains do
	for i = 1, #ch.pts - 1 do
		if ch.tunnel and i >= ch.tunnel.i0 and i < ch.tunnel.i1 then continue end
		local a, b = ch.pts[i], ch.pts[i + 1]
		if math.max(a.X, b.X) < W.Mainland then continue end
		local w = math.min(if ch.widths then ch.widths[i] else ch.width, if ch.widths then ch.widths[i + 1] else ch.width)
		local s = { ax = a.X, az = a.Z, ay = a.Y, bx = b.X, bz = b.Z, by = b.Y, half = w / 2 - 5, full = w / 2, blend = ch.blend or 36 }
		register(NEAR, s, w / 2 + 48)
		if not ch.raised then register(GRID, s, s.half) end
		if ch.bench and (ch.benchAll or math.min(a.Z, b.Z) < 200) then register(BENCH, s, w / 2 + (ch.blend or 36) + 4) end
	end
	if ch.endPad then
		local e = ch.pts[#ch.pts]
		local s = { ax = e.X, az = e.Z, ay = e.Y, bx = e.X + 0.01, bz = e.Z, by = e.Y, half = ch.endPad - 4, full = ch.endPad, blend = 36 }
		register(GRID, s, s.half)
		register(BENCH, s, ch.endPad + 40)
		register(NEAR, s, ch.endPad + 48)
	end
end
local function nearest(list, x: number, z: number): (number, number, number)
	local bestD, bestY, bestB = math.huge, 0, 36
	for _, s in list do
		local dx, dz = s.bx - s.ax, s.bz - s.az
		local u = math.clamp(((x - s.ax) * dx + (z - s.az) * dz) / (dx * dx + dz * dz), 0, 1)
		local px, pz = s.ax + dx * u - x, s.az + dz * u - z
		local d = math.sqrt(px * px + pz * pz) - s.full
		if d < bestD then bestD, bestY, bestB = d, s.ay + (s.by - s.ay) * u, s.blend end
	end
	return bestD, bestY, bestB
end
-- the level of the lowest ground-level deck over (x, z), or nil
function W.roadLevel(x: number, z: number): number?
	local list = GRID[math.floor(x / 128) * 4096 + math.floor(z / 128)]
	if not list then return nil end
	local best
	for _, s in list do
		local dx, dz = s.bx - s.ax, s.bz - s.az
		local u = math.clamp(((x - s.ax) * dx + (z - s.az) * dz) / (dx * dx + dz * dz), 0, 1)
		local px, pz = s.ax + dx * u - x, s.az + dz * u - z
		if px * px + pz * pz < s.half * s.half then
			local y = s.ay + (s.by - s.ay) * u
			if not best or y < best then best = y end
		end
	end
	return best
end
-- the mountain road's bench at (x, z): its level and 0 (at the deck's edge) .. 1 (36 studs out), or nil
function W.bench(x: number, z: number): (number?, number?)
	local list = BENCH[math.floor(x / 128) * 4096 + math.floor(z / 128)]
	if not list then return nil, nil end
	local d, y, blend = nearest(list, x, z)
	if d > blend then return nil, nil end
	return y, math.clamp(d / blend, 0, 1)
end
-- how far (x, z) is from the edge of the nearest deck of any kind (up to ~48; math.huge beyond)
function W.roadGap(x: number, z: number): number
	local list = NEAR[math.floor(x / 128) * 4096 + math.floor(z / 128)]
	if not list then return math.huge end
	return (nearest(list, x, z))
end
return W
