--!nocheck
-- tools/s2_check.luau (contract S2, 2026-11-24; Lune, run by tools/s2_checks.py from tools/s2_data/run/): the STORES 3
-- data and the lit patch's maths on the real staged Shared/StoreShops and Shared/StoreGuard:
--   * StoreShops.Take: Word "Steal", FirstShare 0.75 (data), holdFor (first 0.75 x 24 / N, any later 0, nil = 0 = first)
--   * StoreGuard.Rules: no FanBeams / FanUpAxis / fanMid left; FanRays, PatchLift, PatchAlpha, PatchMove
--   * THE FAN POLYGON for a guard IN THE OPEN (no shelf cuts a ray), AT A SHELF'S END (some rays cut by it, some pass
--     it) and AGAINST A WALL (every ray ends at the wall within 3), printed: apex + n + 1 rim points; each rim point
--     where StoreGuard.ray says; none past a wall, none inside a tall block; every triangle wound one way (its normal up
--     in Roblox's world, through the shop's frame: u = +X, d = -Z), and (ROUND 2) the fallback's fan of right triangles (rightTris): it covers the polygon, no two overlap, none out
--   * the same on every free cell of all nine shops, at 8 headings each
--   lune run s2_check.luau
local H = require("./s1_host")
local T = H.tally()
local V3, CF = H.Vector3, H.CFrame

local W = H.world({ stage = true })
local Shops = W:shared("StoreShops")
local G = W:shared("StoreGuard")
local R = G.Rules
local n = R.FanRays

-- the data
T.ok(Shops.Take.Word == "Steal", "Take.Word is \"Steal\"")
T.ok(Shops.Take.FirstShare == 0.75 and Shops.Take.GapShare == 0.8 and Shops.Take.All == 24, "Take.FirstShare 0.75 (data), GapShare 0.8, All 24 as before")
local holds = 0
for _, shop in Shops.Shops do
	local h = Shops.hold(shop)
	if math.abs(h - 24 / shop.N) < 1e-12 and math.abs(Shops.holdFor(shop, 0) - 0.75 * h) < 1e-12 and math.abs(Shops.holdFor(shop, nil) - 0.75 * h) < 1e-12
		and Shops.holdFor(shop, 1) == 0 and Shops.holdFor(shop, 2 ^ shop.N - 1) == 0 then
		holds += 1
	end
end
T.ok(holds == 11, "holdFor in all eleven shops: nothing held = 0.75 x 24 / N, anything held = 0 (" .. holds .. ")")
T.ok(R.FanBeams == nil and R.FanUpAxis == nil and G.fanMid == nil, "the beams are gone: no FanBeams, FanUpAxis or fanMid")
T.ok(R.FanRays == 24 and R.PatchLift == 0.08 and R.PatchAlpha == 0.55 and R.PatchMove == 0.05, "FanRays 24, PatchLift 0.08, PatchAlpha 0.55, PatchMove 0.05")
T.ok(type(G.newPatch) == "function" and type(G.patch) == "function" and type(G.patchTris) == "function" and type(G.rightTris) == "function" and G.wedgeTri == nil and R.PatchMin == nil, "newPatch, patch, patchTris, rightTris are there; ROUND 2: wedgeTri and PatchMin are gone")

local function tallOf(shop)
	local t = {}
	for _, b in shop.blocks do
		if b.h >= R.Tall then table.insert(t, b) end
	end
	return t
end
-- the world point of (u, d) in a shop frame at the origin (u = +X, d = -Z)
local function world(u, d)
	return V3.new(u, R.PatchLift, -d)
end
-- (ROUND 2) plane geometry for the fan's checks: points are { x, y }
local function triArea(a, b, c)
	return math.abs((b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1])) / 2
end
local function polyArea(p)
	local s = 0
	for i = 1, #p do
		local q, r = p[i], p[i % #p + 1]
		s += q[1] * r[2] - r[1] * q[2]
	end
	return math.abs(s) / 2
end
-- Sutherland-Hodgman: the polygon `subject` clipped to the convex polygon `clip` (both counter-clockwise or both
-- clockwise is not needed: the clip polygon is made counter-clockwise here)
local function ccw(p)
	local s = 0
	for i = 1, #p do
		local q, r = p[i], p[i % #p + 1]
		s += q[1] * r[2] - r[1] * q[2]
	end
	if s < 0 then
		local out = {}
		for i = #p, 1, -1 do table.insert(out, p[i]) end
		return out
	end
	return p
end
local function clipTo(subject, clip)
	local out = subject
	clip = ccw(clip)
	for i = 1, #clip do
		local a, b = clip[i], clip[i % #clip + 1]
		local function inside(p)
			return (b[1] - a[1]) * (p[2] - a[2]) - (b[2] - a[2]) * (p[1] - a[1]) >= -1e-12
		end
		local function cut(p, q)
			local x1, y1, x2, y2 = p[1], p[2], q[1], q[2]
			local x3, y3, x4, y4 = a[1], a[2], b[1], b[2]
			local den = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
			if math.abs(den) < 1e-15 then return { x1, y1 } end
			local t = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / den
			return { x1 + t * (x2 - x1), y1 + t * (y2 - y1) }
		end
		local input = out
		out = {}
		if #input == 0 then break end
		local s = input[#input]
		for _, e in input do
			if inside(e) then
				if not inside(s) then table.insert(out, cut(s, e)) end
				table.insert(out, e)
			elseif inside(s) then
				table.insert(out, cut(s, e))
			end
			s = e
		end
	end
	return out
end
local function overlapArea(p, q)
	local c = clipTo(p, q)
	return if #c >= 3 then polyArea(c) else 0
end
-- the area of a triangle inside the shop's tall blocks
local function inTall(shop, tri)
	local s = 0
	for _, b in shop.blocks do
		if b.h >= R.Tall then
			s += overlapArea(tri, { { b.u0, b.d0 }, { b.u1, b.d0 }, { b.u1, b.d1 }, { b.u0, b.d1 } })
		end
	end
	return s
end

-- the largest area two of the wedges share (pairwise)
local function pairOverlap(wedges)
	local worst = 0
	for i = 1, #wedges do
		for j = i + 1, #wedges do
			worst = math.max(worst, overlapArea(wedges[i], wedges[j]))
		end
	end
	return worst
end

-- every property of one polygon; returns a table of counts
local function judge(shop, gu, gd, heading)
	local poly = G.patch(shop, gu, gd, heading, n)
	local out = { points = #poly // 2, past = 0, inBlock = 0, off = 0, down = 0, flat0 = 0, wedgeOut = 0 }
	if poly[1] ~= gu or poly[2] ~= gd then out.off += 1 end
	local lens = G.fan(shop, gu, gd, heading, n)
	for k = 0, n do
		local u, d = poly[2 * k + 3], poly[2 * k + 4]
		local a = math.rad(heading - R.HalfAngle + 2 * R.HalfAngle * k / n)
		local want = G.ray(shop, gu, gd, math.deg(a))
		if math.abs(math.sqrt((u - gu) ^ 2 + (d - gd) ^ 2) - want) > 1e-6 or math.abs(lens[k + 1] - want) > 1e-9 then out.off += 1 end
		if u > shop.U + 1e-6 or u < -shop.U - 1e-6 or d < shop.d0 - 1e-6 or d > shop.D + 1e-6 then out.past += 1 end
		for _, b in tallOf(shop) do
			if u > b.u0 + 1e-6 and u < b.u1 - 1e-6 and d > b.d0 + 1e-6 and d < b.d1 - 1e-6 then out.inBlock += 1 end
		end
	end
	for _, t in G.patchTris(n) do
		local p1 = world(poly[2 * t[1] - 1], poly[2 * t[1]])
		local p2 = world(poly[2 * t[2] - 1], poly[2 * t[2]])
		local p3 = world(poly[2 * t[3] - 1], poly[2 * t[3]])
		local nrm = (p2 - p1):Cross(p3 - p1)
		if nrm.Magnitude < 1e-9 then
			out.flat0 += 1
		elseif nrm.Y <= 0 then
			out.down += 1
		end
	end
	out.tris = #G.patchTris(n)
	-- (ROUND 2) THE FALLBACK'S FAN: every triangle as StoreGuard.rightTris' right triangles: they cover the polygon (the
	-- areas add up), each is right-angled, none has a corner past a wall; their area inside tall blocks is the
	-- polygon's own (the same triangles: the fan's sampling at a shelf's end, the mesh's too)
	local area, wsum, wedges, notRight = 0, 0, {}, 0
	local cross, crossW = 0, 0
	for _, t in G.patchTris(n) do
		local a = { poly[2 * t[1] - 1], poly[2 * t[1]] }
		local b = { poly[2 * t[2] - 1], poly[2 * t[2]] }
		local c = { poly[2 * t[3] - 1], poly[2 * t[3]] }
		area += triArea(a, b, c)
		cross += inTall(shop, { a, b, c })
		for _, r in G.rightTris(a[1], a[2], b[1], b[2], c[1], c[2]) do
			local F, U, V = { r[1], r[2] }, { r[3], r[4] }, { r[5], r[6] }
			wsum += triArea(F, U, V)
			crossW += inTall(shop, { F, U, V })
			local dot = (U[1] - F[1]) * (V[1] - F[1]) + (U[2] - F[2]) * (V[2] - F[2])
			local lu = math.sqrt((U[1] - F[1]) ^ 2 + (U[2] - F[2]) ^ 2)
			local lv = math.sqrt((V[1] - F[1]) ^ 2 + (V[2] - F[2]) ^ 2)
			if math.abs(dot) > 1e-6 * math.max(1, lu * lv) then notRight += 1 end
			for _, p in { F, U, V } do
				if p[1] > shop.U + 1e-6 or p[1] < -shop.U - 1e-6 or p[2] < shop.d0 - 1e-6 or p[2] > shop.D + 1e-6 then out.wedgeOut += 1 end
			end
			table.insert(wedges, { F, U, V })
		end
	end
	out.area, out.wsum, out.notRight, out.cross, out.crossW = area, wsum, notRight, cross, crossW
	out.cover = if area > 1e-9 then math.abs(wsum - area) / area else math.abs(wsum)
	out.wedges = wedges
	out.poly = poly
	out.lens = lens
	return out
end
local function clean(o)
	return o.points == n + 2 and o.past == 0 and o.inBlock == 0 and o.off == 0 and o.down == 0 and o.tris == n and o.wedgeOut == 0
		and o.cover <= 0.01 and o.notRight == 0 and #o.wedges <= 2 * n and math.abs(o.crossW - o.cross) <= 1e-6
end

-- THE THREE CASES (the Mini Mart, then any shop that has the case)
local function free(shop, u, d)
	local g = G.grid(shop)
	local i, j = math.floor(u - g.u0), math.floor(d - g.d0)
	return i >= 0 and i < g.W and j >= 0 and j < g.H and g.free[j * g.W + i + 1]
end
local cases = { open = nil, shelf = nil, wall = nil }
for _, key in { "minimart", "chips", "jeweler", "pawn", "surf", "fish", "electronics", "ski", "aviator" } do
	local shop = Shops.Shops[key]
	local g = G.grid(shop)
	for j = 0, g.H - 1 do
		for i = 0, g.W - 1 do
			if g.free[j * g.W + i + 1] then
				local u, d = g.u0 + i + 0.5, g.d0 + j + 0.5
				for hk = 0, 35 do
					local h = hk * 10
					local lens = G.fan(shop, u, d, h, n)
					local byBlock, byWall, short = 0, 0, 0
					for k = 0, n do
						local a = h - R.HalfAngle + 2 * R.HalfAngle * k / n
						local all, walls = lens[k + 1], G.ray(shop, u, d, a, true)
						if all < walls - 1e-6 then byBlock += 1 elseif walls < R.Range - 1e-6 then byWall += 1 end
						if walls <= 3 then short += 1 end
					end
					if not cases.open and byBlock == 0 and byWall == 0 then
						cases.open = { key = key, u = u, d = d, h = h, note = "no ray cut: every one 26 long" }
					elseif not cases.open and byBlock == 0 and key == "minimart" and h == 90 and math.abs(u) < 1 then
						-- (a room of 41 x 34 has no spot where the whole 26 cone misses every wall: the open case is "no
						-- shelf cuts a ray", the walls may)
						cases.open = { key = key, u = u, d = d, h = h, note = "no shelf cuts a ray (the walls do)" }
					end
					if not cases.shelf and byBlock >= 3 and byBlock <= n - 2 and key == "minimart" then
						cases.shelf = { key = key, u = u, d = d, h = h, note = byBlock .. " rays cut by a shelf, the rest pass its end" }
					end
					if not cases.wall and short == n + 1 and byBlock == 0 then
						cases.wall = { key = key, u = u, d = d, h = h, note = "every ray ends at the wall within 3" }
					end
				end
			end
		end
	end
	if cases.open and cases.shelf and cases.wall then break end
end
for _, name in { "open", "shelf", "wall" } do
	local c = cases[name]
	T.ok(c ~= nil, "a guard " .. name .. " was found")
	if c then
		local shop = Shops.Shops[c.key]
		local o = judge(shop, c.u, c.d, c.h)
		local worstPair = pairOverlap(o.wedges)
		local msg = string.format("%s: %s at (%.1f, %.1f) facing %d (%s): apex + %d rim points, %d past a wall, %d in a shelf, %d off the ray, %d facing down of %d; the fallback fan %d wedges, area %.2f of the polygon's %.2f (%.4f %%), largest overlap of two %.2e, %d corners out, in tall blocks %.4f (the polygon's %.4f)",
			name, c.key, c.u, c.d, c.h, c.note, o.points - 1, o.past, o.inBlock, o.off, o.down, o.tris, #o.wedges, o.wsum, o.area, 100 * o.cover, worstPair, o.wedgeOut, o.crossW, o.cross)
		T.ok(clean(o) and worstPair <= 1e-6, msg)
		print("  " .. msg)
		local parts = {}
		for k = 1, o.points do
			table.insert(parts, string.format("(%.2f, %.2f)", o.poly[2 * k - 1], o.poly[2 * k]))
		end
		print(string.format("  %s polygon, %s at (%.1f, %.1f) facing %d, (u, d), %d points: %s", name, c.key, c.u, c.d, c.h, o.points, table.concat(parts, " ")))
	end
end

-- EVERY FREE CELL OF ALL NINE SHOPS, 8 HEADINGS
local polys, bad, worst = 0, 0, nil
local worstCover, pairsTested, worstPair = 0, 0, 0
local crossing, crossMax, crossAt, crossSum = 0, 0, nil, 0
for key, shop in Shops.Shops do
	local g = G.grid(shop)
	local cell = 0
	for j = 0, g.H - 1 do
		for i = 0, g.W - 1 do
			if g.free[j * g.W + i + 1] then
				cell += 1
				local u, d = g.u0 + i + 0.5, g.d0 + j + 0.5
				for hk = 0, 7 do
					local o = judge(shop, u, d, hk * 45 + 7)
					polys += 1
					worstCover = math.max(worstCover, o.cover)
					if o.cross > 1e-6 then
						crossing += 1
						crossSum += o.cross
						if o.cross > crossMax then
							crossMax, crossAt = o.cross, string.format("%s (%.1f, %.1f) facing %d", key, u, d, hk * 45 + 7)
						end
					end
					-- pairwise overlap (1,128 pairs a polygon) on every 9th cell, two headings
					if cell % 9 == 0 and hk % 4 == 0 then
						pairsTested += 1
						worstPair = math.max(worstPair, pairOverlap(o.wedges))
					end
					if not clean(o) then
						bad += 1
						worst = worst or string.format("%s (%.1f, %.1f) h %d: past %d block %d off %d down %d wedge out %d cover %.4f notRight %d cross %.4f / %.4f", key, u, d, hk * 45 + 7, o.past, o.inBlock, o.off, o.down, o.wedgeOut, o.cover, o.notRight, o.crossW, o.cross)
					end
				end
			end
		end
	end
end
print(string.format("  %d polygons over every free cell of the nine shops x 8 headings, %d bad; the fan's area off the polygon's by at most %.5f %%; %d polygons tested pairwise, largest overlap of two wedges %.2e", polys, bad, 100 * worstCover, pairsTested, worstPair))
print(string.format("  in tall blocks: %d of %d polygons (mesh and fan alike) clip a shelf's corner between two rays; the most %.3f studs2 (%s), %.4f studs2 a polygon on average where it happens", crossing, polys, crossMax, tostring(crossAt), if crossing > 0 then crossSum / crossing else 0))
T.ok(polys > 20000 and bad == 0, string.format("%d polygons (every free cell of the nine shops x 8 headings): %d with a point past a wall or in a shelf, off its ray, a triangle facing down, the fan not covering the polygon within 1 %%, a wedge not right-angled or out, or the fan in a tall block more than the polygon%s", polys, bad, if worst then " (" .. worst .. ")" else ""))
T.ok(pairsTested > 500 and worstPair <= 1e-6, string.format("the fallback fan: no two wedges overlap (%d polygons, every pair; the largest shared area %.2e)", pairsTested, worstPair))

local fails = T.done("s2_check")
if fails > 0 then
	error("s2_check failed")
end
