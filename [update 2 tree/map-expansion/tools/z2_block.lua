
----------------------------------------------------------------------------------------
-- JACKPOT CITY'S STRUCTURE (contract Z2, 2026-11-22: contracts/Z_city_structure.md; the user: "cities seem structurally
-- basic", "roads of cities can be more complex"; the references Night City and Big USA City, refs/). ROADS ADDED to the
-- grid above; nothing that stands moves: every chain before this block keeps its nodes, names, places and options, and
-- the towns, the trunks, the beds, the ground and the maps come out as before (tools/z2_dump.luau proves it chain by
-- chain). This block's roads come after every other chain of the mainland, so every older edge of the road data keeps
-- its index. Every chain here: no AI traffic, district "Jackpot", no street lamps unless it says so, nodes MXJ_... (so
-- 45_signals.lua's Jackpot pass lays their stop signs). 71_structure_J.lua builds the rest from W.Z2 (below): the
-- junction plates, the cut sidewalks' corners, the sidewalks of these streets, the places, buildings and landmarks.
--   THE SKYWAY: leaves the North Spur at MXNS_32 by an exit and a merge lane (the game's slip-road path), climbs at 10 %
--     at most over the frontage street AvWest, runs level at y 21 over the west blocks, over the Strip at z -5,800 (106
--     from the two nearest NEON MILE gates), round to x 1,060 behind the east resorts and north over two cross streets,
--     then down at 10 % at most into the north-east block: 32 wide, on piers, barriers both sides (a neon line on their
--     tops: 71), 18+ clear over every street it crosses (16 asked); over four streets (AvWest, the Strip, the cross
--     streets z -6,120 and -6,760) and a court street. Its foot runs on as a street to a court, and a leg from AvEast.
--   TWO CIRCUSES at the Strip's ends: TOWER CIRCLE (north) and WELCOME CIRCLE (south): a ring 30 wide round an island,
--     its spoke the Strip run on 52 wide from its end T (lights: every approach there is under them already).
--   OLD TOWN (the north-west block): a street at the North Spur's north-east angle (38.7 degrees off the grid: a second
--     direction) from AvWest's corner MXJ_m300_m6760, two square crossings with side streets ending in courts (one the
--     market lane, 24 wide), ending in a square on the Strip.
--   THE CRESCENT (the block south of it): from that corner (south-east, the same angle) round to AvWest's next corner.
--   COURT STREETS: from AvEast's T's MXJ_1300_m6120 and MXJ_1300_m4840 (west-north-west: each stem's stop sign stands on
--     the other side) to courts, the first under the Skyway; a drive from AvWest's corner MXJ_m300_m4840 to a forecourt.
-- A street leaving the grid at a corner leaves it skew: its deck starts where it clears the decks met there (`trim0`),
-- the gap between (its mouth) is a junction plate 0.05 under the roads' top (71), the sidewalk strips the mouth, the
-- deck and the street's own sidewalks cross are cut (the grid's `diagonal.cuts`, read by 50_sidewalks.lua; 57_fill.lua's
-- kerb plan keeps off `diagonal.legs`) and what of each cut lies beside the street is laid again at the sidewalk's height
-- (71: W.Z2.fills).
----------------------------------------------------------------------------------------
do
	local Z = { chains = {}, order = {}, raised = {}, plates = {}, cuts = {}, fills = {}, circles = {}, legs = {}, pads = {}, walks = {} }
	W.Z2 = Z
	local JG
	for _, g in W.Grids do
		if g.tag == "J" then JG = g end
	end
	assert(JG, "Z2: the Jackpot grid is not in W.Grids")
	local SEP = 0.05 -- a plate's top under the road's top (the slip roads' own step)
	local WALKZ = 10 -- the sidewalks 71 lays along these streets
	Z.SEP, Z.WALK = SEP, WALKZ
	local where = {}
	for _, ch in W.Chains do
		for i, n in ch.nodes do where[n] = ch.pts[i] end
	end
	local function flat(v: Vector3): Vector3
		return V3(v.X, 0, v.Z)
	end
	local function perp(u: Vector3): Vector3
		return V3(u.Z, 0, -u.X)
	end
	-- the convex hull of flat points, counter-clockwise in (x, z) (its inside left of each edge: (-dz, dx))
	local function hull(pts: { Vector3 }): { Vector3 }
		local p = table.clone(pts)
		table.sort(p, function(a, b) return if a.X ~= b.X then a.X < b.X else a.Z < b.Z end)
		local function cross(o, a, b) return (a.X - o.X) * (b.Z - o.Z) - (a.Z - o.Z) * (b.X - o.X) end
		local lower, upper = {}, {}
		for _, q in p do
			while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], q) <= 1e-9 do table.remove(lower) end
			table.insert(lower, q)
		end
		for i = #p, 1, -1 do
			local q = p[i]
			while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], q) <= 1e-9 do table.remove(upper) end
			table.insert(upper, q)
		end
		table.remove(lower)
		table.remove(upper)
		for _, q in upper do table.insert(lower, q) end
		return lower
	end
	-- a convex polygon cut to the side of the line through a where nrm points (Sutherland-Hodgman)
	local function clipHalf(poly: { Vector3 }, a: Vector3, nrm: Vector3): { Vector3 }
		local out = {}
		for i, p in poly do
			local q = poly[i % #poly + 1]
			local dp, dq = (p - a):Dot(nrm), (q - a):Dot(nrm)
			if dp >= 0 then table.insert(out, p) end
			if (dp >= 0) ~= (dq >= 0) then table.insert(out, p:Lerp(q, dp / (dp - dq))) end
		end
		return out
	end
	local function area(poly: { Vector3 }): number
		local s = 0
		for i, p in poly do
			local q = poly[i % #poly + 1]
			s += p.X * q.Z - q.X * p.Z
		end
		return math.abs(s) / 2
	end
	-- a convex polygon less a convex one: convex pieces (inside the obstacle's edges 1 .. k-1, outside its edge k)
	local function minus(poly: { Vector3 }, obs: { Vector3 }): { { Vector3 } }
		if #poly < 3 or area(poly) < 0.05 then return {} end
		if #obs < 3 then return { poly } end
		local out, rest = {}, poly
		for i, a in obs do
			local d = (obs[i % #obs + 1] - a).Unit
			local inward = V3(-d.Z, 0, d.X)
			local outside = clipHalf(rest, a, -inward)
			if #outside >= 3 and area(outside) > 0.05 then table.insert(out, outside) end
			rest = clipHalf(rest, a, inward)
			if #rest < 3 or area(rest) < 0.05 then break end
		end
		return out
	end
	local function bbox(q: { Vector3 }): (number, number, number, number)
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, p in q do
			x0, x1, z0, z1 = math.min(x0, p.X), math.max(x1, p.X), math.min(z0, p.Z), math.max(z1, p.Z)
		end
		return x0, x1, z0, z1
	end
	local function overlapArea(p: { Vector3 }, q: { Vector3 }): number
		local part = p
		for i, a in q do
			local d = (q[i % #q + 1] - a).Unit
			part = clipHalf(part, a, V3(-d.Z, 0, d.X))
			if #part < 3 then return 0 end
		end
		return area(part)
	end
	-- (an obstacle that only touches a piece, or lies beside it, leaves the piece whole: no needless cuts into wedges)
	local function minusAll(pieces: { { Vector3 } }, obstacles: { { Vector3 } }): { { Vector3 } }
		for _, obs in obstacles do
			local ox0, ox1, oz0, oz1 = bbox(obs)
			local nxt = {}
			for _, p in pieces do
				local px0, px1, pz0, pz1 = bbox(p)
				if px1 <= ox0 + 0.01 or ox1 <= px0 + 0.01 or pz1 <= oz0 + 0.01 or oz1 <= pz0 + 0.01 or overlapArea(p, obs) < 0.05 then
					table.insert(nxt, p)
				else
					for _, q in minus(p, obs) do table.insert(nxt, q) end
				end
			end
			pieces = nxt
		end
		return pieces
	end
	Z.hull, Z.clipHalf, Z.area, Z.minus, Z.minusAll = hull, clipHalf, area, minus, minusAll
	-- a chain's deck as 40_roads.lua lays it: its trims applied (a trim longer than the first piece swallows that piece's
	-- far point), a section at each point with its mitre (lib's L.sections), one flat quad a piece
	local UPV = V3(0, 1, 0)
	local function quadsOf(ch: any): { { Vector3 } }
		local pts = table.clone(ch.pts)
		local n = #pts
		while ch.trim0 and n > 2 and (pts[2] - pts[1]).Magnitude < ch.trim0 + 0.5 do
			table.remove(pts, 2)
			n -= 1
		end
		while ch.trim1 and n > 2 and (pts[n - 1] - pts[n]).Magnitude < ch.trim1 + 0.5 do
			table.remove(pts, n - 1)
			n -= 1
		end
		if ch.trim0 then pts[1] += (pts[2] - pts[1]).Unit * ch.trim0 end
		if ch.trim1 then pts[n] += (pts[n - 1] - pts[n]).Unit * ch.trim1 end
		local function sec(prev: Vector3?, p: Vector3, nxt: Vector3?): any
			local tin = if prev then flat(p - prev).Unit else nil
			local tout = if nxt then flat(nxt - p).Unit else nil
			local t = if tin and tout then tin + tout else (tin or tout) :: Vector3
			if t.Magnitude < 1e-4 then t = (tout or tin) :: Vector3 end
			t = t.Unit
			local r = t:Cross(UPV).Unit
			local m = 1
			if tin and tout then m = 1 / math.max(0.5, r:Dot(tin:Cross(UPV).Unit)) end
			return { c = flat(p), r = r, m = m }
		end
		local secs = {}
		for i = 1, n do secs[i] = sec(pts[i - 1], pts[i], pts[i + 1]) end
		if ch.closed then
			local j = sec(pts[n - 1], pts[1], pts[2])
			secs[1] = j
			secs[n] = { c = flat(pts[n]), r = j.r, m = j.m }
		end
		local out = {}
		local h = ch.width / 2
		for i = 1, n - 1 do
			if (pts[i + 1] - pts[i]).Magnitude >= 0.05 then
				local a, b = secs[i], secs[i + 1]
				table.insert(out, hull({ a.c + a.r * (h * a.m), a.c - a.r * (h * a.m), b.c + b.r * (h * b.m), b.c - b.r * (h * b.m) }))
			end
		end
		return out
	end
	Z.quadsOf = quadsOf
	-- the decks laid so far of every chain through a node: each piece's quad { poly, ch }
	local function decksAt(node: string): { any }
		local out = {}
		for _, ch in W.Chains do
			if table.find(ch.nodes, node) then
				for _, q in quadsOf(ch) do table.insert(out, { poly = q, ch = ch.name }) end
			end
		end
		return out
	end
	local function inPoly(q: { Vector3 }, p: Vector3): boolean
		for i, a in q do
			local b = q[i % #q + 1]
			if (b.X - a.X) * (p.Z - a.Z) - (b.Z - a.Z) * (p.X - a.X) < -1e-9 then return false end
		end
		return true
	end
	-- where a street from c along u, h half wide, clears the decks `rects`: the least t past which its end (11 points
	-- across) lies outside them all, to 150 further
	local function clearT(rects: { any }, c: Vector3, u: Vector3, h: number): number
		local n = perp(u)
		local function clear(t: number): boolean
			for k = -5, 5 do
				local p = c + u * t + n * (h * k / 5)
				for _, r in rects do
					if inPoly(r.poly, p) then return false end
				end
			end
			return true
		end
		local t = 0
		while true do
			assert(t < 400, "Z2: a street never clears the decks it leaves")
			if clear(t) then
				local ok = true
				for s = t, t + 150, 0.5 do
					if not clear(s) then
						ok = false
						break
					end
				end
				if ok then return math.ceil(t * 4) / 4 + 0.25 end
			end
			t += 0.25
		end
	end
	-- a street's band from t0 to t1 along u from c, h each side
	local function bandPoly(c: Vector3, u: Vector3, h: number, t0: number, t1: number): { Vector3 }
		local n = perp(u)
		return hull({ c + u * t0 + n * h, c + u * t0 - n * h, c + u * t1 + n * h, c + u * t1 - n * h })
	end
	-- the mouth: the part of a street's band from its node to t0 that no deck there covers (convex pieces)
	local function mouth(rects: { any }, c: Vector3, u: Vector3, h: number, t0: number): { { Vector3 } }
		if t0 < 0.5 then return {} end
		local obs = {}
		for _, r in rects do table.insert(obs, r.poly) end
		return minusAll({ bandPoly(c, u, h, 0, t0) }, obs)
	end
	-- the grid's sidewalk strips as lines (50_sidewalks.lua's linesOf), for the cuts
	local lines = {}
	for k, list in { JG.runs, JG.crosses } do
		for _, l in list do
			table.insert(lines, { ew = (JG.axis == "z") == (k == 2), at = l.at, lo = math.min(l.from, l.to), hi = math.max(l.from, l.to),
				h = (if l.wide then JG.widths.wide else JG.widths.narrow) / 2, w = if l.wide then JG.sidewalk.wide else JG.sidewalk.narrow })
		end
	end
	-- a strip's rect over [lo, hi] along its line, side s
	local function stripRect(l: any, s: number, lo: number, hi: number): { Vector3 }
		local c0, c1 = l.at + s * l.h, l.at + s * (l.h + l.w)
		local a0, a1 = math.min(c0, c1), math.max(c0, c1)
		local function P2(along: number, across: number): Vector3
			return if l.ew then V3(along, 0, across) else V3(across, 0, along)
		end
		return hull({ P2(lo, a0), P2(hi, a0), P2(hi, a1), P2(lo, a1) })
	end
	Z.lines, Z.stripRect = lines, stripRect
	-- THE STREETS' MAKER: a chain of this block (in W.Chains after every older one)
	local function road(ch: any): any
		ch.kind, ch.root, ch.district, ch.traffic = "road", ROOT, "Jackpot", false
		ch.lampStep = ch.lampStep or 1e6 -- (no street lamps: the light budget; the neon is by material)
		table.insert(W.Chains, ch)
		Z.chains[ch.name] = ch
		table.insert(Z.order, ch.name)
		return ch
	end
	-- A LEG from a node that stands (a corner of the grid) or of this block: its trim0, its mouth (a junction plate)
	local function leg(node: string, u: Vector3, h: number, walk: number?, only: string?): (number, any)
		local c = flat(where[node])
		local rects = {}
		for _, r in decksAt(node) do
			if not only or r.ch == only then table.insert(rects, r) end
		end
		local t0 = clearT(rects, c, u, h)
		local plate = mouth(rects, c, u, h, t0)
		local info = { node = node, c = c, u = u, h = h, t0 = t0, plate = plate, walk = walk or 0 }
		table.insert(Z.legs, info)
		for _, p in plate do table.insert(Z.plates, { at = node, poly = p }) end
		return t0, info
	end
	-- every grid strip a leg's mouth, deck and own sidewalks cross: cut along its line; what of the cut lies beside the
	-- street (not under its mouth or deck, nor under any other deck: a cut's range can reach a crossing street near its
	-- corner) is laid again at the sidewalk's height (W.Z2.fills, worked out at the end of the block)
	local pendingFills = {}
	local function cutsFor(info: any)
		local cover = table.clone(info.plate)
		table.insert(cover, bandPoly(info.c, info.u, info.h + info.walk, info.t0, info.t0 + 200))
		local road = table.clone(info.plate)
		table.insert(road, bandPoly(info.c, info.u, info.h, info.t0 - 0.01, info.t0 + 400))
		for _, l in lines do
			for _, s in { -1, 1 } do
				local lo, hi = math.huge, -math.huge
				local full = stripRect(l, s, l.lo - 60, l.hi + 60)
				for _, poly in cover do
					local part = full
					for i, a in poly do
						local d = (poly[i % #poly + 1] - a).Unit
						part = clipHalf(part, a, V3(-d.Z, 0, d.X))
						if #part < 3 then break end
					end
					if #part >= 3 and area(part) > 0.01 then
						for _, p in part do
							local along = if l.ew then p.X else p.Z
							lo, hi = math.min(lo, along), math.max(hi, along)
						end
					end
				end
				if lo < hi then
					lo, hi = math.max(math.floor(lo * 4) / 4 - 0.25, l.lo), math.min(math.ceil(hi * 4) / 4 + 0.25, l.hi)
					table.insert(Z.cuts, { ew = l.ew, at = l.at, side = s, lo = lo, hi = hi, by = info.node })
					table.insert(pendingFills, { rect = stripRect(l, s, lo, hi), road = road, at = info.node })
				end
			end
		end
	end
	local D = 1000 / math.sqrt(1000 * 1000 + 800 * 800) -- (the North Spur's north-east leg: (1000, -800))
	local NE = V3(D, 0, -0.8 * D) -- (0.7809, 0, -0.6247)
	local NW = V3(-0.8 * D, 0, -D) -- (-0.6247, 0, -0.7809: square to NE)

	----------------------------------------------------------------------------------------
	-- THE TWO CIRCUSES: a ring of 16 straight pieces (radius 50 on its centre line, 30 wide: 35 .. 65), its first node
	-- toward the city; its spoke the Strip run on from its end T, 52 wide, from the cross street's far edge (the Strip's own
	-- deck reaches over the crossing) to where it clears the ring's deck (the mouth between: a plate); no lamps, no paint
	-- across the spoke's mouth
	----------------------------------------------------------------------------------------
	local RING = { R = 50, w = 30, n = 16 }
	local function circus(key: string, prefix: string, centre: Vector3, strip: string)
		local s = flat(where[strip])
		local toCity = (s - centre).Unit
		local th0 = math.atan2(toCity.Z, toCity.X)
		local pts, nodes = {}, {}
		for k = 0, RING.n - 1 do
			local th = th0 + 2 * math.pi * k / RING.n
			pts[k + 1] = V3(centre.X + RING.R * math.cos(th), 0, centre.Z + RING.R * math.sin(th))
			nodes[k + 1] = ("%s%02d"):format(prefix, k)
		end
		table.insert(pts, pts[1])
		table.insert(nodes, nodes[1])
		local total = 0
		for i = 2, #pts do total += (pts[i] - pts[i - 1]).Magnitude end
		local m = WIDE.width / 2 + 6
		local ring = road({ name = "J" .. key .. "Ring", width = RING.w, lanes = 2, speed = 40, pts = pts, nodes = nodes, closed = true,
			noPaint = { { -1, m }, { total - m, total + 1 } } })
		for i, n in nodes do where[n] = pts[i] end
		local t1, info = leg(nodes[1], toCity, WIDE.width / 2, 0, ring.name)
		road({ name = "J" .. key .. "Spoke", width = WIDE.width, lanes = 4, speed = 45, pts = { V3(s.X, 0, s.Z), pts[1] }, nodes = { strip, nodes[1] },
			trim0 = NARROW.width / 2, trim1 = t1, stop1 = true })
		table.insert(Z.circles, { key = key, centre = centre, R = RING.R, w = RING.w, n = RING.n, ring = ring.name, spoke = "J" .. key .. "Spoke",
			toCity = toCity, node = nodes[1], island = RING.R - RING.w / 2 - 1, start = s })
	end
	circus("Tower", "MXJ_TC", V3(400, 0, -7545), "MXJ_400_m7400")
	circus("Welcome", "MXJ_WC", V3(400, 0, -4055), "MXJ_400_m4200")
	-- (each spoke leaves the grid's outer street straight: the strip on its far side broken by the spoke's width)
	JG.links.n = { { at = 400, width = WIDE.width } }
	JG.links.s = { { at = 400, width = WIDE.width } }

	----------------------------------------------------------------------------------------
	-- THE SKYWAY. Its link on the ground from the North Spur's node MXNS_32 (-700, -5906.667: JLink1's merge lane ends 317
	-- south of it, JLink2's exit lane begins 103 north: this side's merge lane is 80, its end 23 short of that exit) east to
	-- x -510, the first 30 of the climb on it (so the ground under it is capped as under any level deck); then the deck,
	-- raised: 2.4 at x -510, 6.4 at -470, 17.4 at -360 (10 %), 20.2 at -320 (7 %), 21 at -280 (2 %): over AvWest at 20.2 ..
	-- 21; level east, an S of radius 300 to z -5,800, over the Strip there, a bend of radius 300 to x 1,060 and north over
	-- the cross streets z -6,120 and -6,760, then down the same way to 2.4 at z -7,030. Its foot on the ground: JSkyFoot
	-- north to its court at z -7,270, met at z -7,160 by JSkyLeg from AvEast's T MXJ_1300_m6760.
	----------------------------------------------------------------------------------------
	local SKY = { w = 32, y = 21 }
	local spur = "MXNS_32"
	local zs = where[spur].Z
	road({ name = "JSkyLink", width = SKY.w, lanes = 2, speed = 55, pts = { V3(-700, 0, zs), V3(-560, 0, zs), V3(-540, 0.6, zs), V3(-510, 2.4, zs) },
		nodes = { spur, "MXJ_K00", "MXJ_K01", "MXJ_K02" }, trim0 = HALF })
	table.insert(W.Slips, { node = spur, street = "MXJ_K00", exit = SLIP.exit, merge = 80, reach = SLIP.reach })
	local climb = { { -510, 2.4 }, { -470, 6.4 }, { -360, 17.4 }, { -320, 20.2 }, { -280, 21 } }
	local fall = { { -6800, 21 }, { -6840, 20.2 }, { -6880, 17.4 }, { -6990, 6.4 }, { -7030, 2.4 } }
	local pins = {}
	for _, k in climb do table.insert(pins, V3(k[1], 0, zs)) end
	for _, k in fall do table.insert(pins, V3(1060, 0, k[1])) end
	local line = fillet({ V3(-510, 0, zs), V3(-60, 0, zs), V3(240, 0, -5800), V3(1060, 0, -5800), V3(1060, 0, -7030) }, 300, 240, 30, pins)
	local function yAt(p: Vector3): number
		if math.abs(p.Z - zs) < 0.01 and p.X <= -280 + 0.01 then
			for i = 2, #climb do
				local a, b = climb[i - 1], climb[i]
				if p.X <= b[1] + 0.01 then return a[2] + (b[2] - a[2]) * (p.X - a[1]) / (b[1] - a[1]) end
			end
		end
		if math.abs(p.X - 1060) < 0.01 and p.Z <= -6800 + 0.01 then
			for i = 2, #fall do
				local a, b = fall[i - 1], fall[i]
				if p.Z >= b[1] - 0.01 then return a[2] + (b[2] - a[2]) * (p.Z - a[1]) / (b[1] - a[1]) end
			end
		end
		return SKY.y
	end
	local skyPts, skyNodes = {}, {}
	for i, p in line do
		skyPts[i] = V3(p.X, yAt(p), p.Z)
		skyNodes[i] = ("MXJ_K%02d"):format(i + 1)
	end
	-- (pierStep 71.2: the middle of the steps, 70.8 .. 71.6, at which no pier or pier cap 40_roads.lua stands meets a
	-- sidewalk or another deck: tools/z2_piers.py. No lamps: the city's densest 1,024 circle is at its light limit; the
	-- barriers' tops carry a neon line instead (71: by material, no light))
	road({ name = "JSkyway", width = SKY.w, lanes = 2, speed = 60, pts = skyPts, nodes = skyNodes, raised = true, piers = true, pierStep = 71.2,
		barriers = true })
	Z.raised.JSkyway = true
	Z.sky = { line = skyPts, zs = zs, y = SKY.y, w = SKY.w }
	local footTop = skyNodes[#skyNodes]
	-- (the leg meets the foot at KF3, 80 past the foot's last slope: its skew mouth, 62 along the foot's east edge, stays
	-- on the level; the foot runs through the T as a through road: no junction box on it, the leg's stop line its own)
	local footPts = { V3(1060, 2.4, -7030), V3(1060, 0.6, -7060), V3(1060, 0, -7080), V3(1060, 0, -7160), V3(1060, 0, -7270) }
	road({ name = "JSkyFoot", width = SKY.w, lanes = 2, speed = 40, pts = footPts, nodes = { footTop, "MXJ_KF1", "MXJ_KF2", "MXJ_KF3", "MXJ_KF4" } })
	for i, n in { footTop, "MXJ_KF1", "MXJ_KF2", "MXJ_KF3", "MXJ_KF4" } do where[n] = footPts[i] end
	table.insert(Z.pads, { name = "JSkyFoot", at = V3(1060, 0, -7270), r = 30 })
	do
		local a, b = flat(where["MXJ_1300_m6760"]), V3(1060, 0, -7160)
		local u = (b - a).Unit
		local t0, info = leg("MXJ_1300_m6760", u, 16, 0)
		local t1 = leg("MXJ_KF3", -u, 16, 0, "JSkyFoot")
		road({ name = "JSkyLeg", width = 32, lanes = 2, speed = 40, pts = { a, b }, nodes = { "MXJ_1300_m6760", "MXJ_KF3" }, trim0 = t0, trim1 = t1,
			stop0 = true, stop1 = true })
		cutsFor(info)
	end

	----------------------------------------------------------------------------------------
	-- OLD TOWN: Main (36 wide) from AvWest's corner MXJ_m300_m6760 north-east at the North Spur's angle: square crossings
	-- at 260 and 440 along (side streets 28 wide, the market lane 24, each ending in a court's turning pad), its end at 620
	-- in the square on the Strip (71 lays the square 0.05 under the road's top: Main runs into it)
	----------------------------------------------------------------------------------------
	local OT = { corner = "MXJ_m300_m6760", main = 36, side = 28, market = 24 }
	do
		local c = flat(where[OT.corner])
		local t0, info = leg(OT.corner, NE, OT.main / 2, WALKZ)
		local J1, J2, E = c + NE * 260, c + NE * 440, c + NE * 620
		road({ name = "JOldMain", width = OT.main, lanes = 2, speed = 45, pts = { c, J1, J2, E }, nodes = { OT.corner, "MXJ_OT1", "MXJ_OT2", "MXJ_OT3" },
			trim0 = t0, junctions = { { i = 2, half = OT.side / 2 }, { i = 3, half = OT.side / 2 } } })
		cutsFor(info)
		Z.oldTown = { corner = c, J1 = J1, J2 = J2, E = E, u = NE, v = NW, t0 = t0, main = OT.main, side = OT.side, market = OT.market }
		local function side(name: string, from: Vector3, fromName: string, dir: Vector3, len: number, width: number, node: string)
			road({ name = name, width = width, lanes = 2, speed = 35, pts = { from, from + dir * len }, nodes = { fromName, node }, trim0 = OT.main / 2,
				stop0 = true })
			table.insert(Z.pads, { name = name, at = from + dir * len, r = width / 2 + 12 })
		end
		side("JOldNW1", J1, "MXJ_OT1", NW, 190, OT.side, "MXJ_OC1")
		side("JOldSE1", J1, "MXJ_OT1", -NW, 110, OT.side, "MXJ_OC2")
		side("JOldMarket", J2, "MXJ_OT2", NW, 230, OT.market, "MXJ_OC3")
		side("JOldSE2", J2, "MXJ_OT2", -NW, 170, OT.side, "MXJ_OC4")
	end

	----------------------------------------------------------------------------------------
	-- THE CRESCENT: from the same corner south-east (the same angle the other way) round to AvWest's corner MXJ_m300_m6120
	-- (it bows 240 into the block), 32 wide, fillets of radius 160; lamps every 240
	----------------------------------------------------------------------------------------
	do
		local a, b = flat(where[OT.corner]), flat(where["MXJ_m300_m6120"])
		local pts = fillet({ a, V3(-150, 0, -6640), V3(-60, 0, -6440), V3(-150, 0, -6240), b }, 160, 240, 30, {})
		local nodes = {}
		for i in pts do nodes[i] = ("MXJ_CR%02d"):format(i) end
		nodes[1], nodes[#nodes] = OT.corner, "MXJ_m300_m6120"
		local t0, i0 = leg(OT.corner, (pts[2] - pts[1]).Unit, 16, WALKZ)
		local t1, i1 = leg("MXJ_m300_m6120", (pts[#pts - 1] - pts[#pts]).Unit, 16, WALKZ)
		road({ name = "JCrescent", width = 32, lanes = 2, speed = 40, pts = pts, nodes = nodes, trim0 = t0, trim1 = t1, lampStep = 480 })
		cutsFor(i0)
		cutsFor(i1)
	end

	----------------------------------------------------------------------------------------
	-- COURT STREETS: two from AvEast's T's (west-north-west, 28 wide), one from AvWest's corner MXJ_m300_m4840 (north-east,
	-- 32 wide) to a resort's forecourt; each ends in a court's turning pad
	----------------------------------------------------------------------------------------
	local function court(name: string, node: string, dir: Vector3, len: number, width: number, pad: string)
		local a = flat(where[node])
		local t0, info = leg(node, dir, width / 2, 0)
		road({ name = name, width = width, lanes = 2, speed = 35, pts = { a, a + dir * len }, nodes = { node, pad }, trim0 = t0, stop0 = true })
		table.insert(Z.pads, { name = name, at = a + dir * len, r = width / 2 + 14 })
		cutsFor(info)
	end
	local WNW = V3(-0.8, 0, -0.6)
	court("JCourtE4", "MXJ_1300_m6120", WNW, 480, 28, "MXJ_CE4")
	court("JCourtE2", "MXJ_1300_m4840", WNW, 300, 28, "MXJ_CE2")
	court("JDriveW2", "MXJ_m300_m4840", NE, 250, 32, "MXJ_DW2")

	-- THE PLACES' WAYS OVER THE KERB (71 lays each level with the road over its cut): Lucky Star Square onto the Strip
	-- (its west sidewalk), the Skyway car park's lane (the wide street's north sidewalk), the parking deck's lane (the
	-- south sidewalk of the cross street z -6,760), the service alley through the south-east block (both its ends)
	Z.placeCuts = {
		{ ew = false, at = 400, side = -1, lo = -7256, hi = -7088, by = "Lucky Star Square" },
		{ ew = true, at = -5480, side = -1, lo = 700, hi = 726, by = "the Skyway car park's lane" },
		{ ew = true, at = -6760, side = 1, lo = 625, hi = 651, by = "the parking deck's lane" },
		{ ew = true, at = -4200, side = -1, lo = 1150, hi = 1174, by = "the service alley" },
		{ ew = true, at = -4840, side = 1, lo = 1150, hi = 1174, by = "the service alley" },
	}
	for _, c in Z.placeCuts do table.insert(Z.cuts, c) end

	-- THE FILLS (every leg's cuts: the strip less the leg's mouth and deck, every plate and every deck near the city)
	do
		local obs = {}
		for _, ch in W.Chains do
			local near = false
			for _, p in ch.pts do
				if p.X > -1200 and p.X < 2300 and p.Z > -8200 and p.Z < -3400 then
					near = true
					break
				end
			end
			if near then
				for _, q in quadsOf(ch) do table.insert(obs, q) end
			end
		end
		for _, p in Z.plates do table.insert(obs, p.poly) end
		for _, f in pendingFills do
			local list = table.clone(f.road)
			for _, q in obs do table.insert(list, q) end
			for _, p in minusAll({ f.rect }, list) do
				if area(p) > 0.5 then table.insert(Z.fills, { at = f.at, poly = p }) end
			end
		end
	end

	-- the grid's kit data: the cuts for 50_sidewalks.lua; the legs for 57_fill.lua's kerb plan (no kerb tree within their
	-- half width + 6)
	local legs = {}
	for _, i in Z.legs do
		local a = i.c + i.u * i.t0
		table.insert(legs, { x0 = a.X, z0 = a.Z, x1 = a.X + i.u.X * 300, z1 = a.Z + i.u.Z * 300 })
	end
	JG.diagonal = { cuts = Z.cuts, legs = legs, width = 2 * (18 + WALKZ) }

	-- (the layout's own check, below: this block's raised chain may lie over another deck in plan where it passes 18 or
	-- more over it, its underside 16 over that deck's top; every other pair is checked as before)
	function Z.over(p: any, q: any): boolean
		local r, g = p, q
		if Z.raised[q.ch.name] then r, g = q, p end
		if not Z.raised[r.ch.name] or Z.raised[g.ch.name] then return false end
		local len = (flat(r.b) - flat(r.a)).Magnitude
		local n = math.max(2, math.ceil(len))
		for k = 0, n do
			local pr = r.a:Lerp(r.b, k / n)
			local d, u = segD(g.a.X, g.a.Z, g.b.X, g.b.Z, pr.X, pr.Z)
			if d < r.half + g.half then
				local pg = g.a:Lerp(g.b, u)
				if pr.Y - pg.Y < 18 then return false end
			end
		end
		return true
	end
end
