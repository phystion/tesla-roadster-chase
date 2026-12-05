--!nocheck
-- tools/s1_guard_check.luau (contract S1, phase 2): THE GUARD'S MATHS. The staged Shared/StoreGuard on the staged
-- Shared/StoreShops, held to the numbers of the Python sim that proved the floors (tools/s1_data/s1_fingerprint.json,
-- written by s1_emit.py from s1_sim.py's own classes):
--   the floor's grid (free cells), the round (period, length, his pose at 24 moments), what he lights (the count of lit
--   cells at 12 moments), 60 sight spot checks a floor (seen / clear line, the sim's answer), where each item can be
--   taken from; then, by its own construction on every floor: SEEN IN THE OPEN, UNSEEN BEHIND A TALL SHELF, SEEN OVER A
--   LOW COUNTER, seen over a shelf with the feet high, his round COVERS EVERY AISLE (each side of every tall block a
--   body can stand at, and every item, is lit at some moment of a round), and the door, the light's reach and the path.
--   lune run tools/s1_guard_check.luau
local H = require("./s1_host")
local T = H.tally()
local W = H.world({ stage = true })
local Shops = W:shared("StoreShops")
local G = W:shared("StoreGuard")
local FP = H.json(H.DATA .. "s1_fingerprint.json")
local R = G.Rules

local function wrap(a) return (a + 180) % 360 - 180 end
local count = 0
for key, fp in FP do
	count += 1
	local shop = Shops.Shops[key]
	T.ok(shop ~= nil, key .. ": the shop is in StoreShops")
	if not shop then continue end
	T.ok(shop.id == fp.id and shop.N == fp.N and #shop.items == fp.N, key .. ": id and N")
	local g = G.grid(shop)
	local free = 0
	for k = 1, g.W * g.H do
		if g.free[k] then free += 1 end
	end
	T.ok(g.W == fp.W and g.H == fp.H and free == fp.free, string.format("%s: the grid %d x %d with %d free cells (the sim: %d x %d, %d)", key, g.W, g.H, free, fp.W, fp.H, fp.free))
	local P = G.patrol(shop)
	T.near(P.period, fp.period, 2e-3, key .. ": the round's period")
	T.near(P.length, fp.length, 2e-2, key .. ": the round's length")
	local worst, worstH = 0, 0
	for _, row in fp.poses do
		local u, d, h, walking = G.pose(shop, row[1])
		worst = math.max(worst, math.abs(u - row[2]), math.abs(d - row[3]))
		worstH = math.max(worstH, math.abs(wrap(h - row[4])))
		T.ok(walking == row[5], string.format("%s: walking / standing at t %.2f", key, row[1]))
	end
	T.ok(worst < 2e-3 and worstH < 0.02, string.format("%s: his pose at 24 moments (worst %.5f studs, %.4f degrees)", key, worst, worstH))
	-- what he lights
	local function litAt(t)
		local gu, gd, h = G.pose(shop, t)
		local n = 0
		for j = 0, g.H - 1 do
			for i = 0, g.W - 1 do
				if g.free[j * g.W + i + 1] and G.seen(shop, gu, gd, h, g.u0 + i + 0.5, g.d0 + j + 0.5) then
					n += 1
				end
			end
		end
		return n
	end
	local off = 0
	for _, row in fp.lit do
		off = math.max(off, math.abs(litAt(row[1]) - row[2]))
	end
	T.ok(off <= 2, string.format("%s: the lit cells at 12 moments (worst %d cells off the sim's)", key, off))
	local bad = 0
	for _, row in fp.spots do
		local gu, gd, h = G.pose(shop, row[1])
		if G.seen(shop, gu, gd, h, row[2], row[3]) ~= row[4] or G.los(shop, gu, gd, row[2], row[3]) ~= row[5] then
			bad += 1
		end
	end
	T.ok(bad <= 1, string.format("%s: 60 sight spot checks (%d not the sim's answer)", key, bad))
	-- coverage: lit at some moment of a round, sampled as the sim samples it
	local ever = table.create(g.W * g.H, false)
	local n = math.floor(P.period / 0.1) + 1
	for k = 0, 2 * n - 1 do
		local gu, gd, h = G.pose(shop, k * 0.1)
		for j = 0, g.H - 1 do
			for i = 0, g.W - 1 do
				local c = j * g.W + i + 1
				if g.free[c] and not ever[c] and G.seen(shop, gu, gd, h, g.u0 + i + 0.5, g.d0 + j + 0.5) then
					ever[c] = true
				end
			end
		end
	end
	local never = 0
	for c = 1, g.W * g.H do
		if g.free[c] and not ever[c] then never += 1 end
	end
	T.ok(math.abs(never - fp.never_cells) <= 3, string.format("%s: cells never lit %d (the sim: %d)", key, never, fp.never_cells))
	T.ok(1 - never / free >= 0.9, string.format("%s: his round lights %.1f %% of the standing floor at some moment (90 at least)", key, 100 * (1 - never / free)))
	-- every item: where it can be taken from (the sim's count), and at least one such spot is lit at some moment
	for i, it in shop.items do
		local cells, lit = 0, 0
		for j = 0, g.H - 1 do
			for ii = 0, g.W - 1 do
				local c = j * g.W + ii + 1
				if g.free[c] and G.canTake(shop, i, g.u0 + ii + 0.5, it.y, g.d0 + j + 0.5, Shops.Take.Reach) then
					cells += 1
					if ever[c] then lit += 1 end
				end
			end
		end
		T.ok(cells == fp.takes[i][1], string.format("%s item %d: taken from %d cells (the sim: %d)", key, i, cells, fp.takes[i][1]))
		T.ok(cells > 0 and lit > 0, string.format("%s item %d: a spot it is taken from is lit at some moment (%d of %d)", key, i, lit, cells))
	end
	-- EVERY AISLE: each side of every tall block where a body can stand within 2.5 studs has a lit cell
	for _, b in shop.blocks do
		if b.h >= R.Tall then
			for _, side in { { "south", b.u0, b.u1, b.d0 - 2.5, b.d0 }, { "north", b.u0, b.u1, b.d1, b.d1 + 2.5 }, { "west", b.u0 - 2.5, b.u0, b.d0, b.d1 }, { "east", b.u1, b.u1 + 2.5, b.d0, b.d1 } } do
				local stand, lit = 0, 0
				for j = 0, g.H - 1 do
					for i = 0, g.W - 1 do
						local c = j * g.W + i + 1
						local cu, cd = g.u0 + i + 0.5, g.d0 + j + 0.5
						if g.free[c] and cu > side[2] and cu < side[3] and cd > side[4] and cd < side[5] then
							stand += 1
							if ever[c] then lit += 1 end
						end
					end
				end
				T.ok(stand == 0 or lit > 0, string.format("%s: the aisle %s of %s is lit at some moment (%d of %d cells)", key, side[1], b.name, lit, stand))
			end
		end
	end
	-- SEEN IN THE OPEN / UNSEEN BEHIND A TALL SHELF / SEEN OVER A LOW COUNTER, by construction: for each block, a guard
	-- 3 studs off one face looking straight across it at a body 3 studs off the far face
	local tallDone, lowDone = 0, 0
	for _, b in shop.blocks do
		local mu, md = (b.u0 + b.u1) / 2, (b.d0 + b.d1) / 2
		for _, try in { { mu, b.d0 - 3, mu, b.d1 + 3, 90 }, { b.u0 - 3, md, b.u1 + 3, md, 0 } } do
			local gu, gd, pu, pd, h = try[1], try[2], try[3], try[4], try[5]
			local ci, cj = G.cellOf(shop, gu, gd)
			local pi, pj = G.cellOf(shop, pu, pd)
			local dist = math.sqrt((pu - gu) ^ 2 + (pd - gd) ^ 2)
			if G.inRoom(shop, gu, gd) and G.inRoom(shop, pu, pd) and g.free[cj * g.W + ci + 1] and g.free[pj * g.W + pi + 1] and dist <= R.Range then
				-- no OTHER tall block may lie on the line: test with this block taken out
				local keep = shop._tall
				local others = {}
				for _, o in keep do
					if o ~= b then others[#others + 1] = o end
				end
				shop._tall = others
				local clearOfOthers = G.los(shop, gu, gd, pu, pd)
				shop._tall = keep
				if clearOfOthers then
					local s = G.seen(shop, gu, gd, h, pu, pd)
					if b.h >= R.Tall then
						tallDone += 1
						T.ok(s == false, string.format("%s: unseen behind %s (%.1f tall)", key, b.name, b.h))
						T.ok(G.seen(shop, gu, gd, h, pu, pd, true) == true, string.format("%s: seen over %s with the feet high", key, b.name))
					else
						lowDone += 1
						T.ok(s == true, string.format("%s: seen over %s (%.1f tall: low)", key, b.name, b.h))
					end
				end
			end
		end
	end
	T.ok(tallDone > 0, key .. ": a tall block was tried (" .. tallDone .. ")")
	-- in the open: from each stop of his round, a body 8 studs along the way he looks is seen; one 8 studs behind is not
	for _, w in shop.route do
		if w.look then
			local h = w.look[1][1]
			local a = math.rad(h)
			local pu, pd = w.u + 8 * math.cos(a), w.d + 8 * math.sin(a)
			if G.inRoom(shop, pu, pd) and G.los(shop, w.u, w.d, pu, pd) then
				T.ok(G.seen(shop, w.u, w.d, h, pu, pd), key .. ": seen in the open, 8 studs along his look")
			end
			local bu, bd = w.u - 8 * math.cos(a), w.d - 8 * math.sin(a)
			if G.inRoom(shop, bu, bd) then
				T.ok(not G.seen(shop, w.u, w.d, h, bu, bd), key .. ": unseen 8 studs behind him")
			end
			T.ok(G.seen(shop, w.u, w.d, h, w.u - 3 * math.cos(a), w.d - 3 * math.sin(a)) == G.los(shop, w.u, w.d, w.u - 3 * math.cos(a), w.d - 3 * math.sin(a)), key .. ": within 5 all round him a clear line is enough")
		end
	end
	-- the door, the light, the way
	local du, dd = G.door(shop)
	T.near(du, fp.door[1], 0.51, key .. ": the door's u")
	T.near(dd, fp.door[2], 0.01, key .. ": the door cell's d")
	local di, dj = G.cellOf(shop, du, dd)
	T.ok(g.free[dj * g.W + di + 1], key .. ": the door's cell is free")
	local worstLight = 0
	for k = 0, 71 do
		local gu, gd, h = G.pose(shop, P.period * k / 72)
		local r = G.lightRange(shop, gu, gd, h)
		for _, o in { -R.HalfAngle, 0, R.HalfAngle } do
			local a = math.rad(h + o)
			local eu, ed = gu + r * math.cos(a), gd + r * math.sin(a)
			worstLight = math.max(worstLight, math.abs(eu) - shop.U, shop.d0 - ed, ed - shop.D)
		end
		T.ok(r <= R.LightRange + 1e-9, key .. ": the light's range never over " .. R.LightRange)
	end
	T.ok(worstLight <= 1e-6, string.format("%s: the hand light never reaches past a wall's inner face (worst %.4f)", key, worstLight))
	-- the path: from the door's cell every free cell is reached; walking the field from the far corner ends at the door
	local field = G.field(shop, di, dj)
	local unreached, far, farC = 0, 0, 1
	for c = 1, g.W * g.H do
		if g.free[c] then
			if field[c] == math.huge then
				unreached += 1
			elseif field[c] > far then
				far, farC = field[c], c
			end
		end
	end
	T.ok(unreached == 0, string.format("%s: every free cell has a way to the door (%d without)", key, unreached))
	local pu, pd = g.u0 + (farC - 1) % g.W + 0.5, g.d0 + (farC - 1) // g.W + 0.5
	local steps = 0
	for _ = 1, 2000 do
		local nu, nd = G.walk(shop, field, pu, pd, 2.1)
		if nu == pu and nd == pd then break end
		pu, pd = nu, nd
		steps += 1
		local i, j = G.cellOf(shop, pu, pd)
		if not g.free[j * g.W + i + 1] then
			T.ok(false, key .. ": the walk left the free floor")
			break
		end
	end
	T.ok(math.abs(pu - (g.u0 + di + 0.5)) < 0.01 and math.abs(pd - (g.d0 + dj + 0.5)) < 0.01, string.format("%s: the walk from the far corner (%.0f studs) ends at the door in %d steps", key, far, steps))
	T.near(steps * 2.1, far, far * 0.12 + 3, key .. ": the walked way is the field's distance")
	-- the round's nearest moment to a point on it is that moment
	local tj, dist = G.nearestOnRound(shop, du, dd)
	local ju, jd = G.pose0(shop, tj)
	T.ok(dist < 30 and math.abs(math.sqrt((ju - du) ^ 2 + (jd - dd) ^ 2) - dist) < 0.01, key .. ": the round's nearest moment to the door")
	print(string.format("  %-12s %-15s grid %d x %d, %d free; round %.1f s / %.0f studs; lit at some moment %.1f %% (%d cells never); careful thief %.1f s (%.1f .. %.1f), quickest %.1f s", key, shop.name, g.W, g.H, free, P.period, P.length, 100 * (1 - never / free), never, fp.careful.mean, fp.careful.min, fp.careful.max, fp.perfect.mean))
end
T.ok(count == 11, "eleven floors (" .. count .. ")")
local fails = T.done("s1_guard_check")
if fails > 0 then
	error("s1_guard_check failed")
end
