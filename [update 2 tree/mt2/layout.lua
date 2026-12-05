-- mt2/layout.lua: the DESIGN of maptest2's Loop 1 (no Instances made here). Local copy maptest2.rbxl only.
-- Shuto's structure (long expressway loops joined at junctions) at a size where every side is real ground:
--   Loop1       66-wide expressway from the Coast highway's NW corner (node C011) north, round, back to its NE corner (C169)
--   CrossLink   66-wide expressway across the loop (L1_JW -> X1_JC -> L1_JE)
--   CenterLink  52-wide 4-lane road from the Ring's north side (RN_N) through the gap in the old mountains to X1_JC
-- The east leg tunnels through the old north-east mountain (x 3300). Everything is at grade (node level 0).
local V3 = Vector3.new
local W = {}
W.TOP = 0.4
W.SURF = -0.2
W.Bounds = { x0 = -5700, x1 = 6900, z0 = -14900, z1 = -1562 } -- the new north world; joins the old one along z -1562
W.OldBounds = { x0 = -2312, x1 = 3612 } -- the old world's west / east bounds (kept south of z -1562)
W.Old = { x0 = -2800, x1 = 4100, z0 = -2400, z1 = 3600 } -- the old terrain slab (never written here)
W.Skate = { x0 = -900, x1 = 200, z0 = -3800, z1 = -3000 } -- the skate park monument's plaza (flat, kept clear)

-- A path of straights joined by arcs. verts = { { x, z, r? } } -> points { Vector3 } (y 0), sampled.
local function perp(ux, uz) return -uz, ux end
function W.path(verts: { any }, maxLine: number?, maxChord: number?): { Vector3 }
	maxLine, maxChord = maxLine or 120, maxChord or 60
	local pts = { V3(verts[1][1], 0, verts[1][2]) }
	local px, pz = verts[1][1], verts[1][2]
	local function line(bx, bz)
		local len = math.sqrt((bx - px) ^ 2 + (bz - pz) ^ 2)
		if len < 0.5 then return end
		local n = math.max(1, math.ceil(len / maxLine))
		for k = 1, n do
			table.insert(pts, V3(px + (bx - px) * k / n, 0, pz + (bz - pz) * k / n))
		end
		px, pz = bx, bz
	end
	for i = 2, #verts do
		local v = verts[i]
		local nxt = verts[i + 1]
		if nxt and v[3] then
			local ux, uz = v[1] - verts[i - 1][1], v[2] - verts[i - 1][2]
			local ul = math.sqrt(ux * ux + uz * uz); ux, uz = ux / ul, uz / ul
			local wx, wz = nxt[1] - v[1], nxt[2] - v[2]
			local wl = math.sqrt(wx * wx + wz * wz); wx, wz = wx / wl, wz / wl
			local cross = ux * wz - uz * wx
			local theta = math.acos(math.clamp(ux * wx + uz * wz, -1, 1))
			local t = v[3] * math.tan(theta / 2)
			assert(t < ul and t < wl, ("fillet %d does not fit (t %.0f, legs %.0f / %.0f)"):format(i, t, ul, wl))
			local sx, sz = v[1] - ux * t, v[2] - uz * t
			line(sx, sz)
			local sign = if cross >= 0 then 1 else -1
			local nx, nz = perp(ux, uz)
			local cx, cz = sx + nx * v[3] * sign, sz + nz * v[3] * sign
			local rx, rz = sx - cx, sz - cz
			local n = math.max(2, math.ceil(v[3] * theta / maxChord))
			for k = 1, n do
				local a = sign * theta * k / n
				local c, s = math.cos(a), math.sin(a)
				table.insert(pts, V3(cx + rx * c - rz * s, 0, cz + rx * s + rz * c))
			end
			px, pz = v[1] + wx * t, v[2] + wz * t
		else
			line(v[1], v[2])
		end
	end
	return pts
end

local function nearestIndex(pts, x, z, pred)
	local best, bd = 1, math.huge
	for i, p in pts do
		if pred(p) then
			local d = (p.X - x) ^ 2 + (p.Z - z) ^ 2
			if d < bd then best, bd = i, d end
		end
	end
	return best
end

-- Loop1 -------------------------------------------------------------------------------------------
local loop = W.path({
	{ -2000, 190 }, { -2000, -2300, 900 }, { -3400, -4200, 900 }, { -4600, -6400, 1200 }, { -4300, -9600, 1500 },
	{ -2700, -12600, 1500 }, { 300, -13800, 1500 }, { 3600, -13000, 1500 }, { 5600, -10200, 1500 }, { 5800, -6600, 1500 },
	{ 4700, -4200, 1200 }, { 3300, -2700, 900 }, { 3300, 190 },
})
local iJW = nearestIndex(loop, -4500, -7600, function(p) return p.X < 0 end)
local iJE = nearestIndex(loop, 5750, -7600, function(p) return p.X > 0 end)
local function inward(i)
	local t = (loop[i + 1] - loop[i - 1]).Unit
	local n = V3(-t.Z, 0, t.X)
	if (V3(700, 0, -7600) - loop[i]):Dot(n) < 0 then n = -n end
	return n
end
local JW, JE, JC = loop[iJW], loop[iJE], V3(700, 0, -7600)
local aW, aE = JW + inward(iJW) * 500, JE + inward(iJE) * 500
local crossW = W.path({ { JW.X, JW.Z }, { aW.X, aW.Z, 600 }, { -2400, -8400, 900 }, { -600, -7600, 900 }, { JC.X, JC.Z } })
local crossE = W.path({ { JC.X, JC.Z }, { 2000, -7600, 900 }, { 3800, -6800, 900 }, { aE.X, aE.Z, 600 }, { JE.X, JE.Z } })
local cross = table.clone(crossW)
local iJC = #cross
for i = 2, #crossE do table.insert(cross, crossE[i]) end
local center = W.path({ { 359, -1150 }, { 359, -2700, 1000 }, { 1100, -4500, 1000 }, { 700, -6500, 1000 }, { JC.X, JC.Z } })

local function names(prefix, n, fixed)
	local t = {}
	for i = 1, n do t[i] = fixed[i] or string.format("%s_%03d", prefix, i) end
	return t
end
W.Chains = {
	{ name = "Loop1", kind = "highway", width = 66, lanes = 6, speed = 95, pts = loop,
		nodes = names("L1", #loop, { [1] = "C011", [#loop] = "C169", [iJW] = "L1_JW", [iJE] = "L1_JE" }),
		oldEnds = true, mouths = { { i = iJW, half = 35 }, { i = iJE, half = 35 } } },
	{ name = "CrossLink", kind = "highway", width = 66, lanes = 6, speed = 95, pts = cross,
		nodes = names("X1", #cross, { [1] = "L1_JW", [#cross] = "L1_JE", [iJC] = "X1_JC" }),
		trim0 = 33, trim1 = 33, mouths = { { i = iJC, half = 30 } } },
	{ name = "CenterLink", kind = "road", width = 52, lanes = 4, speed = 75, pts = center,
		nodes = names("CL", #center, { [1] = "RN_N", [#center] = "X1_JC" }), trim0 = 33, trim1 = 33 },
}
W.Junctions = { JW = JW, JE = JE, JC = JC }
-- the east leg's tunnel through the old mountain: the exact mouths are measured by the tunnel builder
W.Tunnel = { x = 3300, zSouth = -1500, zNorth = -2280, clearW = 72, clearH = 28 }
function W.inTunnelSpan(p: Vector3, z0: number, z1: number): boolean
	return math.abs(p.X - 3300) < 1 and p.Z < z0 and p.Z > z1
end

-- distance from (x, z) to the nearest new road's centre line (a grid of segments)
local CELL = 512
local grid = {}
for _, ch in W.Chains do
	for i = 1, #ch.pts - 1 do
		local a, b = ch.pts[i], ch.pts[i + 1]
		local gx0, gx1 = math.floor((math.min(a.X, b.X) - 700) / CELL), math.floor((math.max(a.X, b.X) + 700) / CELL)
		local gz0, gz1 = math.floor((math.min(a.Z, b.Z) - 700) / CELL), math.floor((math.max(a.Z, b.Z) + 700) / CELL)
		for gx = gx0, gx1 do
			for gz = gz0, gz1 do
				local k = gx * 4096 + gz
				local l = grid[k]
				if not l then l = {}; grid[k] = l end
				table.insert(l, { a.X, a.Z, b.X, b.Z, ch.width })
			end
		end
	end
end
-- -> distance to the nearest centre line within 700 (else 700), that road's width
function W.roadDist(x: number, z: number): (number, number)
	local l = grid[math.floor(x / CELL) * 4096 + math.floor(z / CELL)]
	local best, bw = 700, 66
	if l then
		for _, s in l do
			local dx, dz = s[3] - s[1], s[4] - s[2]
			local u = math.clamp(((x - s[1]) * dx + (z - s[2]) * dz) / (dx * dx + dz * dz), 0, 1)
			local d = math.sqrt((x - s[1] - dx * u) ^ 2 + (z - s[2] - dz * u) ^ 2)
			if d < best then best, bw = d, s[5] end
		end
	end
	return best, bw
end
local function skateDist(x, z)
	local s = W.Skate
	local dx = math.max(s.x0 - x, 0, x - s.x1)
	local dz = math.max(s.z0 - z, 0, z - s.z1)
	return math.sqrt(dx * dx + dz * dz)
end
W.skateDist = skateDist

-- Mountains (the old map's own: steep-footed domes, grass low, rock above, snow on top) and hills, seeded.
local B = W.Bounds
local rng = Random.new(20261114)
W.Mountains, W.Hills = {}, {}
local function clearOf(list, x, z, r, k)
	for _, m in list do
		if (m.x - x) ^ 2 + (m.z - z) ^ 2 < (k * (m.r + r)) ^ 2 then return false end
	end
	return true
end
local tries = 0
while #W.Mountains < 34 and tries < 6000 do
	tries += 1
	local r, h = rng:NextNumber(300, 420), rng:NextNumber(220, 340)
	local x, z = rng:NextNumber(B.x0 + 520, B.x1 - 520), rng:NextNumber(B.z0 + 520, -2440 - r)
	if W.roadDist(x, z) >= math.min(699, r + 150) and skateDist(x, z) > r + 120 and clearOf(W.Mountains, x, z, r, 0.62) then
		table.insert(W.Mountains, { x = x, z = z, r = r, h = h, p = 0.75 })
	end
end
tries = 0
while #W.Hills < 64 and tries < 8000 do
	tries += 1
	local r, h = rng:NextNumber(180, 340), rng:NextNumber(30, 110)
	local x, z = rng:NextNumber(B.x0 + 420, B.x1 - 420), rng:NextNumber(B.z0 + 420, -2440 - r)
	if W.roadDist(x, z) >= r + 50 and skateDist(x, z) > r + 60 and clearOf(W.Mountains, x, z, r, 0.9) and clearOf(W.Hills, x, z, r, 0.8) then
		table.insert(W.Hills, { x = x, z = z, r = r, h = h, p = 1.5 })
	end
end
-- (user, 2026-11-14, on seeing them: "stop doing these random weirld looking grass balls": the seeded mountains and
-- hills are OUT. The list is kept only so 20_terrain.lua "flatten" finds the tiles they stood on.)
W.RemovedBumps = {}
for _, src in { W.Mountains, W.Hills } do
	for _, m in src do table.insert(W.RemovedBumps, m) end
end
W.Mountains, W.Hills = {}, {}
W.Rim = { width = 320, low = 150, high = 230, past = 132 }
-- how far inside the new world's edge (x, z) is (negative: outside). The south edge counts only beside the old world.
function W.edgeDist(x: number, z: number): number
	local d = math.min(x - B.x0, B.x1 - x, z - B.z0)
	if x < W.OldBounds.x0 or x > W.OldBounds.x1 then
		d = math.min(d, B.z1 - z)
	end
	return d
end
local function bump(m, x, z)
	local q = ((x - m.x) ^ 2 + (z - m.z) ^ 2) / (m.r * m.r)
	return if q >= 1 then 0 else m.h * (1 - q) ^ m.p
end
-- the features that can touch a box (for the terrain builder's tiles)
function W.featuresIn(x0: number, x1: number, z0: number, z1: number): ({ any }, boolean)
	local list = {}
	for _, src in { W.Mountains, W.Hills } do
		for _, m in src do
			if m.x + m.r > x0 and m.x - m.r < x1 and m.z + m.r > z0 and m.z - m.r < z1 then table.insert(list, m) end
		end
	end
	local rim = math.min(W.edgeDist(x0, z0), W.edgeDist(x1, z0), W.edgeDist(x0, z1), W.edgeDist(x1, z1)) < W.Rim.width
	return list, rim
end
-- the new land's surface height over the plain at (x, z), and what it is: "m" mountain share 0..1 of its height, or nil
function W.heightAt(x: number, z: number, list: { any }?, rim: boolean?): (number, number?)
	local h, share = 0, nil
	for _, m in list or W.Mountains do
		local v = bump(m, x, z)
		if v > h then
			h = v
			share = if m.p < 1 then v / m.h else nil
		end
	end
	if not list then
		for _, m in W.Hills do
			local v = bump(m, x, z)
			if v > h then h, share = v, nil end
		end
	end
	if rim ~= false then
		local d = W.edgeDist(x, z)
		if d < W.Rim.width then
			local top = W.Rim.low + (W.Rim.high - W.Rim.low) * (0.5 + 0.5 * math.noise(x / 900, z / 900, 7.3))
			local q = math.max(d, 0) / W.Rim.width
			local v = top * (1 - q * q) ^ 0.75
			if v > h then h, share = v, v / top * 0.75 end
		end
	end
	return W.SURF + h, share
end
return W
