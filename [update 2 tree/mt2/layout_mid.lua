-- mt2/layout_mid.lua: the MID-MAP plan's one new road (user, 2026-11-14: "dont add them to the edjes add it to the
-- middle open sections ... expand a little more too in terms of the road seeing the shuto expressway").
--   SouthLink  a Shuto-style raised expressway, 66 wide: off the Western Viaduct (the Coast highway's raised west
--              side, node C038 at y 30), east at deck height 30 on piers over the open land south of the Ring, then
--              down a ramp to the suburbs' north road (node BC_1 at x -160). The ground under it stays open.
-- Same shape as layout.lua for the builders (10_clear, 40_roads, 60_world "net"): W.Chains, W.TOP, flags.
local V3 = Vector3.new
local W = {}
W.TOP = 0.4
W.KeepEdge = true -- 10_clear: the old north edge stays
W.KeepBounds = true -- 60_world "net": WorldBounds stays
W.Bounds = { x0 = -2300, x1 = 3600, z0 = -1550, z1 = 2950 }
W.Tunnel = { x = 1e9 }
W.Existing = { C038 = true, BC_1 = true }

local function perp(ux, uz) return -uz, ux end
local function path(verts, maxLine, maxChord)
	maxLine, maxChord = maxLine or 120, maxChord or 50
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
		local v, nxt = verts[i], verts[i + 1]
		if nxt and v[3] then
			local ux, uz = v[1] - verts[i - 1][1], v[2] - verts[i - 1][2]
			local ul = math.sqrt(ux * ux + uz * uz); ux, uz = ux / ul, uz / ul
			local wx, wz = nxt[1] - v[1], nxt[2] - v[2]
			local wl = math.sqrt(wx * wx + wz * wz); wx, wz = wx / wl, wz / wl
			local cross = ux * wz - uz * wx
			local theta = math.acos(math.clamp(ux * wx + uz * wz, -1, 1))
			local t = v[3] * math.tan(theta / 2)
			assert(t < ul and t < wl, "fillet " .. i .. " does not fit")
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

-- the line: straight off the viaduct, a long S, the ramp's straight into BC_1 (the suburbs' road runs north-south)
local flat = path({ { -2000, 1252 }, { -1150, 1252, 700 }, { -760, 1205, 700 }, { -440, 1300, 420 }, { -160, 1300 } }, 110)
local total, arc = 0, { 0 }
for i = 2, #flat do
	total += (flat[i] - flat[i - 1]).Magnitude
	arc[i] = total
end
-- deck level: 30 (the viaduct's), down over the last RAMP studs (a smooth step: 6.4 % mean, 9.6 % at its steepest)
local RAMP, HIGH = 470, 30
local pts = {}
for i, p in flat do
	local u = math.clamp((total - arc[i]) / RAMP, 0, 1) -- 0 at the end .. 1 where the ramp starts
	local y = HIGH * (u * u * (3 - 2 * u))
	pts[i] = V3(p.X, y, p.Z)
end
local names = {}
for i = 1, #pts do
	names[i] = if i == 1 then "C038" elseif i == #pts then "BC_1" else string.format("SL_%02d", i)
end
W.Chains = {
	{ name = "SouthLink", kind = "highway", width = 66, lanes = 6, speed = 95, pts = pts, nodes = names, trim0 = 33, trim1 = 18,
		traffic = false }, -- (with AI traffic on it Traffic.build dropped one of the old tours: 449 cars for 500)
}
W.Length = total
-- the Western Viaduct's east barrier, again, up to the new mouth (its two pieces between C037 .. C039 are taken out)
W.Stubs = { { -1966, 1172, -1966, 1217, 30 }, { -1966, 1287, -1966, 1332, 30 } }
return W
