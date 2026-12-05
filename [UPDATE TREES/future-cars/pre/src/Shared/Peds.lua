--!strict
--[[
	Peds (2026-11-20, user: "add running npc's in the game, have them abide by rules like no going when cars are going in
	a green light. Npc cars on road should never hit walking npc's"): who walks where and when. Pure maths on the
	RoadNetwork and the inflated traffic plan (Shared/Traffic), the same on the server and every client, like Traffic:
	nothing is replicated. Every number is in Shared/PedConfig; the design contract is
	backups\2026-11-20-peds-wanted-daynight\SPEC.md (section A).

	How it works
	  * Corner graph: at every node of a road with sidewalks (the Downtown grid's "City" edges, the Uptown chains with a
	    `sidewalk` width) the legs (every road leaving the node) are sorted by angle; a corner sits between two
	    neighbouring legs where their walking lines meet (kerb + Route.Line's share of the sidewalk, a ped's own sideways
	    offset scaled by its other share, so Uptown's peds keep to the kerb half clear of the planters; a leg without a
	    sidewalk: half its width + Cross.NoWalkOut, the whole offset, crossable but never walked along). Corners between
	    two legs without a sidewalk are left out.
	    A wide corner (the outside of a bend, a straight side) is walked round the node on an arc.
	  * Moves: ALONG a sidewalk leg to the far node's corner on the same side, or ACROSS a leg (no highway, no flyover,
	    nothing wider than Cross.MaxWidth, no short stub between two junctions) on a line Cross.Past outside the kerb of
	    the widest road beside it. A crossing that traffic turning in on the walk phase blocks every cycle is closed.
	  * A ped: a seeded walk of Route.MovesMin..MovesMax moves out from a start corner (spread evenly by sidewalk length),
	    the far rest, the same moves back, then standing at the start until the lap's period P is up. P is fixed per ped
	    (walking + rest + Cross.BudgetBase + Cross.Budget per crossing), so lap k starts at phase + k * P and anyone can
	    work out where a ped is at any time without history. A lap that waits longer than its budget is cut short by the
	    next one (the ped jumps to its start: PedController fades it).
	  * Crossing: the ped steps off at the earliest moment from its arrival (+ a seeded look where there are no lights)
	    when (1) at lights the crossed road is red for the whole walk with Cross.WalkLead / ClearBy to spare, and (2) no
	    traffic car's centre comes within Cross.Zone of the crossing line from Cross.Margin before it steps off until
	    Margin after it is across. (2) is exact interval arithmetic on the traffic timetable, worked out once per
	    (crossing, tour) at build: the stretches of each tour's polyline within the zone -> tour-time intervals (a wait at
	    a line included) -> every car's blocked times modulo its tour's period (its lag, slot and, for a follower, its gap).
	    No free moment within Cross.MaxWait: the ped stays at the kerb for the rest of the lap.

	API (the contract Controllers/PedController codes against)
	  Peds.build(RoadNetwork, trafficPlan) -> plan     sliced (hands the frame back every 10 ms when it can yield);
	                                                    cached per trafficPlan. plan = { peds = { ped }, n = number, ... }
	  ped = { id, run, speed, look (1..2^20, a stable seed for its looks), lo, hi (bounds of its route) }
	  Peds.at(plan, ped, t) -> (pos, dir, mode)        server time t; pos.Y = road level (node Y + ROAD_TOP); dir = unit flat
	                                                    heading; mode "walk" | "run" | "wait" | "rest" | "cross" | "crossrun"
	  Peds.near(plan, pos, radius, t) -> { ped }       peds within radius of pos at t (bounds first)
	Test hooks (Studio checks): plan.corners, plan.crossings, Peds.lap(plan, ped, k) -> that lap's schedule.
]]

local ChaseConfig = require(script.Parent:WaitForChild("ChaseConfig"))
local PedConfig = require(script.Parent:WaitForChild("PedConfig"))

local Peds = {}

local SG = ChaseConfig.Traffic.Signal
local HALF = SG.Green + SG.Amber + SG.AllRed
local CYCLE = HALF * 2
local W, R, X = PedConfig.Walk, PedConfig.Route, PedConfig.Cross
local TIME_PAD = 0.05 -- s added round every blocked interval (float residue of the timetable's maths)

local V3 = Vector3.new
local abs, max, min, floor, sqrt = math.abs, math.max, math.min, math.floor, math.sqrt

-- The build hands the frame back every SLICE s when its thread can yield (as Traffic's breathe).
local SLICE = 0.01
local sliceStart = os.clock()
local function breathe()
	if os.clock() - sliceStart >= SLICE and coroutine.isyieldable() then
		task.wait()
		sliceStart = os.clock()
	end
end

local function flatUnit(v: Vector3): Vector3
	local f = V3(v.X, 0, v.Z)
	return if f.Magnitude > 1e-6 then f.Unit else V3(0, 0, -1)
end

-- +90 / -90 degrees in the angle order the legs are sorted by (atan2(z, x))
local function left(u: Vector3): Vector3
	return V3(-u.Z, 0, u.X)
end
local function right(u: Vector3): Vector3
	return V3(u.Z, 0, -u.X)
end

-- index i with arr[i] <= x < arr[i+1] (n = #arr)
local function search(arr: { number }, x: number, n: number): number
	local lo, hi = 1, n - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if arr[mid] <= x then
			lo = mid
		else
			hi = mid - 1
		end
	end
	return lo
end

-- Corner graph ----------------------------------------------------------------------------

-- A corner's walking point for a ped `lat` studs outside the walking lines: p . nA = oA + lat, p . nB = oB + lat.
-- A wide corner (SPLIT_ANGLE+: the outside of a bend, a straight side) has no meeting point near the node: a ped walks each
-- leg's line up to the node and round it on an arc (the sidewalk stops short of the junction, and past the node's end
-- there is none). `leg` = the leg the ped walks in or out by.
local SPLIT_ANGLE = math.rad(150)
local ARC_STEP = math.rad(30)

-- A ped's walking line along a leg: the leg's line + its own sideways offset, scaled by the leg's Route.Line share.
local function line(leg: any, lat: number): number
	return leg.o + lat * leg.ls
end

local function cornerPoint(c: any, lat: number, leg: any): Vector3
	if c.split then
		return c.at + (if leg == c.A then c.nA * line(c.A, lat) else c.nB * line(c.B, lat))
	end
	local nA, nB = c.nA, c.nB
	local oA, oB = line(c.A, lat), line(c.B, lat)
	local det = nA.X * nB.Z - nB.X * nA.Z
	return c.at + V3((oA * nB.Z - oB * nA.Z) / det, 0, (nA.X * oB - nB.X * oA) / det)
end

-- The walk round a split corner from one leg's line to the other's: the points after the first.
local function cornerTurn(c: any, lat: number, fromLeg: any, toLeg: any): { Vector3 }
	if not c.split or fromLeg == toLeg then
		return {}
	end
	local pts = {}
	local span = c.wedge - math.pi -- (the arc from nA round to nB; none for a wedge under 180 degrees)
	local m = if span > 0 then math.ceil(span / ARC_STEP) else 1
	local a0 = math.atan2(c.nA.Z, c.nA.X)
	for j = 1, m - 1 do
		local f = j / m
		local a = a0 + span * f
		local r = line(c.A, lat) + (line(c.B, lat) - line(c.A, lat)) * f
		table.insert(pts, c.at + V3(math.cos(a) * r, 0, math.sin(a) * r))
	end
	if fromLeg == c.B then
		local rev = {}
		for j = #pts, 1, -1 do
			table.insert(rev, pts[j])
		end
		pts = rev
	end
	table.insert(pts, cornerPoint(c, lat, toLeg))
	return pts
end

local function buildCorners(RN: any): ({ any }, { any })
	local walkW: { [string]: number } = {} -- chain name -> sidewalk width
	local flyover: { [string]: boolean } = {}
	for _, ch in RN.Chains do
		if ch.sidewalk then
			walkW[ch.name] = ch.sidewalk
		end
		if ch.flyover then
			flyover[ch.name] = true
		end
	end
	local function sidewalk(e: any): number?
		return if e.road == "City" then RN.SIDEWALK else walkW[e.road]
	end
	local inSet: { [string]: boolean } = {}
	for _, e in RN.Edges do
		if sidewalk(e) then
			inSet[e.a], inSet[e.b] = true, true
		end
	end
	local names = {}
	for name in inSet do
		table.insert(names, name)
	end
	table.sort(names)

	local corners, crossings = {}, {}
	local legsAt: { [string]: { any } } = {}
	for _, name in names do
		local J = RN.Nodes[name]
		local legs = {}
		for _, a in RN.Adjacency[name] do
			local e = a.edge
			local u = flatUnit(RN.Nodes[a.node] - J)
			local sw = sidewalk(e)
			local hw = e.width / 2
			-- where the walking line runs across the sidewalk (Uptown's planters fill its building half)
			local share = if e.road == "City" then R.Line.City else R.Line.Chain
			table.insert(legs, {
				edge = e,
				other = a.node,
				u = u,
				ang = math.atan2(u.Z, u.X),
				hw = hw,
				walk = sw ~= nil,
				o = if sw then hw + sw * share[1] else hw + X.NoWalkOut,
				ls = if sw then share[2] else 1, -- share of a ped's Route.Lateral offset used on this leg
				crossable = e.kind ~= "highway" and e.width <= X.MaxWidth and not flyover[e.road],
				side = {}, -- [1] = the corner on its left (+90), [-1] = on its right
			})
		end
		table.sort(legs, function(p, q)
			return if p.ang ~= q.ang then p.ang < q.ang else p.other < q.other
		end)
		legsAt[name] = legs
		local n = #legs
		if n >= 2 then
			for i = 1, n do
				local A, B = legs[i], legs[i % n + 1]
				local wedge = (B.ang - A.ang) % (2 * math.pi)
				-- (a split corner between walking lines at different distances, a street running on into a wider road with
				-- no sidewalk as D2 into the North road at D1, would take a ped round the node through the wider road: none)
				if (A.walk or B.walk) and not (wedge > SPLIT_ANGLE and (abs(A.o - B.o) > 1e-6 or A.ls ~= B.ls)) then
					local c = { id = #corners + 1, node = name, at = J + V3(0, RN.ROAD_TOP, 0), A = A, B = B, nA = left(A.u), nB = right(B.u), wedge = wedge, split = wedge > SPLIT_ANGLE, moves = {} }
					table.insert(corners, c)
					A.side[1], B.side[-1] = c, c
				end
			end
		end
	end

	-- moves out of each corner: along a sidewalk leg, or across a leg
	for _, name in names do
		for i, A in legsAt[name] do
			for _, s in { 1, -1 } do
				local c = A.side[s]
				if c and A.walk then
					-- the same side seen from the far node: its leg back here, the other way round
					for _, B in legsAt[A.other] or {} do
						if B.edge == A.edge and B.side[-s] then
							local to = B.side[-s]
							table.insert(c.moves, { to = to, leg = A, toLeg = B, len = (cornerPoint(to, 0, B) - cornerPoint(c, 0, A)).Magnitude })
						end
					end
				end
			end
			local c1, c2 = A.side[1], A.side[-1]
			local legs = legsAt[name]
			local n = #legs
			local nextLeg, prevLeg = legs[i % n + 1], legs[(i - 2) % n + 1]
			local d = max(nextLeg.hw, prevLeg.hw) + X.Past
			-- the far junction's roads keep Past clear of the line too (a short stub between two junctions has no crossing)
			local farHw = 0
			for _, a in RN.Adjacency[A.other] do
				if a.edge ~= A.edge then
					farHw = max(farHw, a.edge.width / 2)
				end
			end
			if A.crossable and c1 and c2 and c1 ~= c2 and A.edge.length - d >= farHw + X.Past then
				local J = c1.at
				local nrm = left(A.u)
				local reach = line(A, R.Lateral)
				local x = {
					id = #crossings + 1,
					node = name,
					leg = A,
					d = d,
					mid = J + A.u * d,
					n = nrm,
					q0 = J + A.u * d + nrm * reach, -- the crossing line, widest ped to widest ped (the zone's segment)
					q1 = J + A.u * d - nrm * reach,
					lights = RN.signalOffset(name) ~= nil,
					offset = RN.signalOffset(name) or 0,
					phase = RN.signalPhase(name, A.other), -- the crossed approach (into this node from A.other)
					block = {},
				}
				table.insert(crossings, x)
				table.insert(c1.moves, { x = x.id, side = 1, to = c2, leg = A, toLeg = A })
				table.insert(c2.moves, { x = x.id, side = -1, to = c1, leg = A, toLeg = A })
			end
		end
		breathe()
	end
	return corners, crossings
end

-- Traffic on the crossings ----------------------------------------------------------------

-- The part [u0, u1] of segment P0 -> P1 within r of segment Q0 -> Q1 (flat), or nil: the line against the capsule
-- round Q (a rectangle and two discs; the union of the three intervals, the capsule being convex).
local function capsuleHit(p0: Vector3, p1: Vector3, q0: Vector3, q1: Vector3, r: number): (number?, number?)
	local dx, dz = p1.X - p0.X, p1.Z - p0.Z
	local lo, hi = math.huge, -math.huge
	-- the discs
	for _, q in { q0, q1 } do
		local fx, fz = p0.X - q.X, p0.Z - q.Z
		local a = dx * dx + dz * dz
		local b = 2 * (fx * dx + fz * dz)
		local c = fx * fx + fz * fz - r * r
		if a < 1e-12 then
			if c <= 0 then
				lo, hi = 0, 1
			end
		else
			local disc = b * b - 4 * a * c
			if disc >= 0 then
				local sq = sqrt(disc)
				lo, hi = min(lo, (-b - sq) / (2 * a)), max(hi, (-b + sq) / (2 * a))
			end
		end
	end
	-- the rectangle: along Q in [0, len], across in [-r, r] (Liang-Barsky)
	local ex, ez = q1.X - q0.X, q1.Z - q0.Z
	local len = sqrt(ex * ex + ez * ez)
	ex, ez = ex / len, ez / len
	local ax, az = p0.X - q0.X, p0.Z - q0.Z
	local a0, a1 = ax * ex + az * ez, dx * ex + dz * ez -- along(u) = a0 + a1 u
	local b0, b1 = -ax * ez + az * ex, -dx * ez + dz * ex -- across(u) = b0 + b1 u
	local t0, t1 = 0, 1
	local ok = true
	for _, lim in { { a1, a0, 0, len }, { b1, b0, -r, r } } do
		local k, c, l0, l1 = lim[1], lim[2], lim[3], lim[4]
		if abs(k) < 1e-12 then
			if c < l0 or c > l1 then
				ok = false
			end
		else
			local u0, u1 = (l0 - c) / k, (l1 - c) / k
			if u0 > u1 then
				u0, u1 = u1, u0
			end
			t0, t1 = max(t0, u0), min(t1, u1)
		end
	end
	if ok and t0 <= t1 then
		lo, hi = min(lo, t0), max(hi, t1)
	end
	lo, hi = max(lo, 0), min(hi, 1)
	if lo > hi then
		return nil, nil
	end
	return lo, hi
end

-- Tour time at which a car (of no lag, no gap) is first (first = true) / last at arc x: Traffic's carArc turned round.
local function arcTime(tour: any, x: number, first: boolean): number
	if x <= 0 then
		return 0
	elseif x >= tour.L then
		return tour.T
	end
	local cs, ct, vs = tour.cs, tour.ct, tour.vs
	local i = search(cs, x, tour.nV)
	local dx = x - cs[i]
	if dx < 1e-9 then
		if first then
			while i > 1 and cs[i] - cs[i - 1] < 1e-9 do -- (it arrived before its wait there)
				i -= 1
			end
		end
		return ct[i]
	end
	local Dt = ct[i + 1] - ct[i]
	local v0, v1 = vs[i], vs[i + 1]
	local acc = (v1 - v0) / Dt
	local dt = if abs(acc) < 1e-9 then dx / max(v0, 1e-6) else (-v0 + sqrt(max(0, v0 * v0 + 2 * acc * dx))) / acc
	return ct[i] + math.clamp(dt, 0, Dt)
end

-- Every crossing's blocked times: per tour near it, { T, iv = { a, b, a, b ... } } = the moments (mod T) some car of that
-- tour has its centre within the zone (a in [0, T), b may pass T).
local function buildBlocks(trafficPlan: any, crossings: { any })
	local CELL = 64
	local reachMax = X.Zone
	local spread: { [any]: number } = {} -- a band car's sideways offset widens its tour's zone
	local carsOf: { [any]: { any } } = {}
	for _, car in trafficPlan.cars do
		local tour = car.tour
		spread[tour] = max(spread[tour] or 0, abs(car.off or 0))
		carsOf[tour] = carsOf[tour] or {}
		table.insert(carsOf[tour], car)
		reachMax = max(reachMax, X.Zone + abs(car.off or 0))
	end
	-- the grid cells round the crossings, then the tour segments in them
	local function key(cx: number, cz: number): number
		return cx * 65536 + cz
	end
	local want: { [number]: { any } } = {}
	for _, x in crossings do
		for cx = floor((min(x.q0.X, x.q1.X) - reachMax) / CELL), floor((max(x.q0.X, x.q1.X) + reachMax) / CELL) do
			for cz = floor((min(x.q0.Z, x.q1.Z) - reachMax) / CELL), floor((max(x.q0.Z, x.q1.Z) + reachMax) / CELL) do
				want[key(cx, cz)] = want[key(cx, cz)] or {}
			end
		end
	end
	for ti, tour in trafficPlan.tours do
		if carsOf[tour] then
			local px, pz = tour.px, tour.pz
			for i = 1, tour.nV - 1 do
				for cx = floor(min(px[i], px[i + 1]) / CELL), floor(max(px[i], px[i + 1]) / CELL) do
					for cz = floor(min(pz[i], pz[i + 1]) / CELL), floor(max(pz[i], pz[i + 1]) / CELL) do
						local list = want[key(cx, cz)]
						if list then
							table.insert(list, ti * 1048576 + i)
						end
					end
				end
			end
		end
		breathe()
	end
	for _, x in crossings do
		local yc = x.mid.Y
		local seen: { [number]: boolean } = {}
		local arcs: { [number]: { { number } } } = {} -- tour index -> { {s0, s1} } within the zone
		for cx = floor((min(x.q0.X, x.q1.X) - reachMax) / CELL), floor((max(x.q0.X, x.q1.X) + reachMax) / CELL) do
			for cz = floor((min(x.q0.Z, x.q1.Z) - reachMax) / CELL), floor((max(x.q0.Z, x.q1.Z) + reachMax) / CELL) do
				for _, k in want[key(cx, cz)] do
					if not seen[k] then
						seen[k] = true
						local ti, i = k // 1048576, k % 1048576
						local tour = trafficPlan.tours[ti]
						local py = tour.py
						-- (the overpass over a street is not on its crossing: Traffic.overlap ignores 8+ studs of height)
						if min(abs(py[i] - yc), abs(py[i + 1] - yc)) <= 10 then
							local p0 = V3(tour.px[i], 0, tour.pz[i])
							local p1 = V3(tour.px[i + 1], 0, tour.pz[i + 1])
							local u0, u1 = capsuleHit(p0, p1, x.q0, x.q1, X.Zone + (spread[tour] or 0))
							if u0 and u1 then
								local s0, seg = tour.cs[i], tour.cs[i + 1] - tour.cs[i]
								arcs[ti] = arcs[ti] or {}
								table.insert(arcs[ti], { s0 + u0 * seg, s0 + u1 * seg })
							end
						end
					end
				end
			end
		end
		local tis = {}
		for ti in arcs do
			table.insert(tis, ti)
		end
		table.sort(tis)
		for _, ti in tis do
			local tour = trafficPlan.tours[ti]
			local L, T = tour.L, tour.T
			local byGap: { [number]: { { number } } } = {} -- a car's gap -> tour-time intervals it is in the zone
			local raw = {}
			for _, car in carsOf[tour] do
				local g = car.gap or 0
				local taus = byGap[g]
				if not taus then
					taus = {}
					-- a follower is in the zone while the drive it repeats is gap studs further on
					for _, a in arcs[ti] do
						local s0, s1 = a[1] + g, a[2] + g
						local pieces = if s0 >= L then { { s0 - L, s1 - L } } elseif s1 > L then { { s0, L }, { 0, s1 - L } } else { { s0, s1 } }
						for _, pc in pieces do
							table.insert(taus, { arcTime(tour, pc[1], true) - TIME_PAD, arcTime(tour, pc[2], false) + TIME_PAD })
						end
					end
					byGap[g] = taus
				end
				-- tau = (t - lag + o + slot * h) % T: the car is there at t = tau + c0 (mod T)
				local c0 = car.lag - tour.o - car.slot * tour.h
				for _, iv in taus do
					local a = (iv[1] + c0) % T
					table.insert(raw, { a, a + iv[2] - iv[1] })
				end
			end
			table.sort(raw, function(p, q)
				return p[1] < q[1]
			end)
			local iv = {}
			for _, r in raw do
				local n = #iv
				if n > 0 and r[1] <= iv[n] then
					iv[n] = max(iv[n], r[2])
				else
					table.insert(iv, r[1])
					table.insert(iv, r[2])
				end
			end
			table.insert(x.block, { T = T, iv = iv })
		end
		breathe()
	end
end

-- The earliest step-off ts in [tmin, limit] for a walk of D seconds over crossing x (nil = none).
local function stepOff(x: any, tmin: number, limit: number, D: number): number?
	local M = X.Margin
	-- forbidden step-off times: (a - D - M, b + M) round every blocked interval [a, b] that meets [tmin - M, limit + D + M]
	local lo, hi = tmin - M, limit + D + M
	local forb = {}
	for _, b in x.block do
		local T, iv = b.T, b.iv
		for j = 1, #iv, 2 do
			local a, bb = iv[j], iv[j + 1]
			for k = math.ceil((lo - bb) / T), floor((hi - a) / T) do
				table.insert(forb, { a + k * T - D - M, bb + k * T + M })
			end
		end
	end
	table.sort(forb, function(p, q)
		return p[1] < q[1]
	end)
	-- at lights: the walk window of each cycle (the other phase's green; the crossed road red until ClearBy after the walk)
	local s0 = (1 - x.phase) * HALF - x.offset
	local wEnd = min(SG.Green, HALF - X.ClearBy - D)
	if x.lights and wEnd < X.WalkLead then
		return nil
	end
	local c = tmin
	local j = 1
	for _ = 1, 10000 do
		if x.lights then
			local m = floor((c - s0) / CYCLE)
			local ws, we = s0 + m * CYCLE + X.WalkLead, s0 + m * CYCLE + wEnd
			if c > we then
				c = ws + CYCLE
			elseif c < ws then
				c = ws
			end
		end
		if c > limit then
			return nil
		end
		while j <= #forb and forb[j][2] <= c do
			j += 1
		end
		local moved = false
		local k = j
		while k <= #forb and forb[k][1] < c do
			if forb[k][2] > c then
				c = forb[k][2]
				moved = true
			end
			k += 1
		end
		if not moved then
			return c
		end
	end
	return nil
end

-- A crossing where traffic turning in on the walk phase takes every chance (a turn each light cycle at the same moment)
-- would hold a ped at the kerb for good: tried by the slowest walker arriving TRY_COUNT times TRY_EVERY s apart, it must
-- be crossable within MaxWait every time, else no route uses it (x.open).
local TRY_COUNT, TRY_EVERY = 24, 37.7
local function tryCrossing(x: any): boolean
	local D = 2 * line(x.leg, R.Lateral) / (W.Speed * (1 - W.Jitter))
	for k = 0, TRY_COUNT - 1 do
		local ta = k * TRY_EVERY
		if not stepOff(x, ta, ta + X.MaxWait, D) then
			return false
		end
	end
	return true
end

-- Routes -----------------------------------------------------------------------------------

-- A ped's lap as steps: { kind = "walk" | "cross" | "rest", p0, p1, len, x (crossing id), along (a sidewalk move) }
local function routeSteps(plan: any, start: any, moves: { any }, lat: number, rest: number): { any }
	local steps = {}
	local function walk(p0: Vector3, p1: Vector3, along: boolean)
		local len = (p1 - p0).Magnitude
		if len > 0.01 then
			table.insert(steps, { kind = "walk", p0 = p0, p1 = p1, len = len, along = along })
		end
	end
	local function go(from: any, mv: any, side: number)
		local p0, p1 = cornerPoint(from, lat, mv.leg), cornerPoint(mv.to, lat, mv.toLeg)
		if not mv.x then
			walk(p0, p1, true)
			return
		end
		local x = plan.crossings[mv.x]
		local o = line(x.leg, lat)
		local k0, k1 = x.mid + x.n * (o * side), x.mid - x.n * (o * side)
		walk(p0, k0, false)
		table.insert(steps, { kind = "cross", p0 = k0, p1 = k1, len = (k1 - k0).Magnitude, x = mv.x })
		walk(k1, p1, false)
	end
	-- round a split corner from the leg it came by to the leg it leaves by
	local function turn(c: any, fromLeg: any, toLeg: any)
		local p = cornerPoint(c, lat, fromLeg)
		for _, q in cornerTurn(c, lat, fromLeg, toLeg) do
			walk(p, q, false)
			p = q
		end
	end
	local at, came = start, nil
	local visited = { start }
	for _, mv in moves do
		if came then
			turn(at, came, mv.leg)
		end
		go(at, mv, mv.side or 0)
		at, came = mv.to, mv.toLeg
		table.insert(visited, at)
	end
	local far = cornerPoint(at, lat, came)
	table.insert(steps, { kind = "rest", p0 = far, p1 = far, len = 0, rest = rest })
	for i = #moves, 1, -1 do
		local mv = moves[i]
		turn(visited[i + 1], came, mv.toLeg)
		go(visited[i + 1], { to = visited[i], leg = mv.toLeg, toLeg = mv.leg, x = mv.x }, -(mv.side or 0))
		came = mv.leg
	end
	return steps
end

local function pickRoute(rng: Random, start: any): { any }
	local n = rng:NextInteger(R.MovesMin, R.MovesMax)
	local moves = {}
	local at, last = start, nil
	for _ = 1, n do
		local along, cross, back = {}, {}, nil
		for _, mv in at.moves do
			if last and mv.to == last.from and mv.x == last.x then
				back = mv
			elseif mv.x then
				if not (last and last.x) then
					table.insert(cross, mv)
				end
			else
				table.insert(along, mv)
			end
		end
		local mv
		if #cross > 0 and (#along == 0 or rng:NextNumber() < R.CrossShare) then
			mv = cross[rng:NextInteger(1, #cross)]
		elseif #along > 0 then
			mv = along[rng:NextInteger(1, #along)]
		elseif back and not back.x then
			mv = back -- (a dead end: back along the way it came)
		else
			break
		end
		table.insert(moves, { to = mv.to, leg = mv.leg, toLeg = mv.toLeg, x = mv.x, side = mv.side })
		last = { from = at, x = mv.x }
		at = mv.to
	end
	return moves
end

-- Build ------------------------------------------------------------------------------------

local cache: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

function Peds.build(RN: any, trafficPlan: any): any
	local cached = cache[trafficPlan]
	if cached then
		return cached
	end
	sliceStart = os.clock()
	local corners, crossings = buildCorners(RN)
	buildBlocks(trafficPlan, crossings)
	for _, x in crossings do
		x.open = tryCrossing(x)
	end
	for _, c in corners do
		for j = #c.moves, 1, -1 do
			if c.moves[j].x and not crossings[c.moves[j].x].open then
				table.remove(c.moves, j)
			end
		end
	end
	local plan = { peds = {}, n = 0, corners = corners, crossings = crossings }

	-- start corners spread evenly over the sidewalks by length: ped i at (i - 0.5) / n of the whole length
	local sides, total = {}, 0
	for _, c in corners do
		for _, mv in c.moves do
			if not mv.x then
				total += mv.len
				table.insert(sides, { c = c, upTo = total })
			end
		end
	end
	local rng = Random.new(PedConfig.Seed)
	local count = if #sides > 0 then PedConfig.Count else 0
	local si = 1
	for id = 1, count do
		local pos = (id - 0.5) / count * total
		while sides[si].upTo < pos do
			si += 1
		end
		local start = sides[si].c
		local run = rng:NextNumber() < W.RunShare
		local speed = (if run then W.RunSpeed else W.Speed) * (1 + W.Jitter * (2 * rng:NextNumber() - 1))
		local lat = R.Lateral * (2 * rng:NextNumber() - 1)
		local look = rng:NextInteger(1, 2 ^ 20)
		local moves = pickRoute(rng, start)
		local rest = R.Rest[1] + (R.Rest[2] - R.Rest[1]) * rng:NextNumber()
		local steps = routeSteps(plan, start, moves, lat, rest)
		local walkTime, nCross = 0, 0
		local lo, hi = steps[1].p0, steps[1].p0
		for _, st in steps do
			walkTime += st.len / speed
			if st.kind == "cross" then
				nCross += 1
			end
			lo, hi = lo:Min(st.p0):Min(st.p1), hi:Max(st.p0):Max(st.p1)
		end
		local P = walkTime + rest + X.BudgetBase + X.Budget * nCross
		table.insert(plan.peds, {
			id = id,
			run = run,
			speed = speed,
			look = look,
			lo = lo,
			hi = hi,
			steps = steps,
			P = P,
			phase = rng:NextNumber() * P,
			seed = rng:NextInteger(1, 2 ^ 30),
		})
		breathe()
	end
	plan.n = #plan.peds
	cache[trafficPlan] = plan
	return plan
end

-- Laps -------------------------------------------------------------------------------------

-- Lap k of a ped: pieces (times from the lap's start) t0 / t1 / p0 / p1 / mode / dir, plus overrun (it needs more than P)
-- and stuck (it gave up at a kerb).
function Peds.lap(plan: any, ped: any, k: number): any
	local start = ped.phase + k * ped.P
	local rng = Random.new((ped.seed + k * 7919) % 2147483647)
	local t0s, t1s, p0s, p1s, modes, dirs = {}, {}, {}, {}, {}, {}
	local waits = {}
	local u, dir = 0, V3(0, 0, -1)
	local stuck = false
	local function piece(dur: number, p0: Vector3, p1: Vector3, mode: string, d: Vector3)
		table.insert(t0s, u)
		table.insert(t1s, u + dur)
		table.insert(p0s, p0)
		table.insert(p1s, p1)
		table.insert(modes, mode)
		table.insert(dirs, d)
		u += dur
	end
	local moving = if ped.run then "run" else "walk"
	for _, st in ped.steps do
		if st.kind == "rest" then
			piece(st.rest, st.p0, st.p0, "rest", dir)
		else
			dir = flatUnit(st.p1 - st.p0)
			local D = st.len / ped.speed
			if st.kind == "cross" then
				local x = plan.crossings[st.x]
				local ta = start + u
				local tmin = if x.lights then ta else ta + X.Look[1] + (X.Look[2] - X.Look[1]) * rng:NextNumber()
				local ts = stepOff(x, tmin, ta + X.MaxWait, D)
				if not ts then
					stuck = true
					piece(max(ped.P - u, 0), st.p0, st.p0, "wait", dir)
					break
				end
				if ts > ta then
					piece(ts - ta, st.p0, st.p0, "wait", dir)
				end
				table.insert(waits, { x = st.x, wait = ts - ta, lights = x.lights })
				piece(D, st.p0, st.p1, if ped.run then "crossrun" else "cross", dir)
			else
				piece(D, st.p0, st.p1, moving, dir)
			end
		end
	end
	local overrun = u > ped.P
	if u < ped.P then
		local home = ped.steps[1].p0
		piece(ped.P - u, home, home, "rest", dir)
	end
	return { k = k, start = start, t0 = t0s, t1 = t1s, p0 = p0s, p1 = p1s, mode = modes, dir = dirs, n = #t0s, overrun = overrun, stuck = stuck, waits = waits, used = u }
end

function Peds.at(plan: any, ped: any, t: number): (Vector3, Vector3, string)
	local k = floor((t - ped.phase) / ped.P)
	local lap = ped.lapCache
	if not lap or lap.k ~= k then
		lap = Peds.lap(plan, ped, k)
		ped.lapCache = lap
	end
	local u = t - lap.start
	local t0 = lap.t0
	local i = lap.ix
	if not (i and t0[i] <= u and u < lap.t1[i]) then
		i = if u <= 0 then 1 else search(t0, u, lap.n + 1) -- (t0[n + 1] is nil: search never reads past n)
		lap.ix = i
	end
	local d = lap.t1[i] - t0[i]
	local a = if d > 1e-6 then math.clamp((u - t0[i]) / d, 0, 1) else 0
	return lap.p0[i]:Lerp(lap.p1[i], a), lap.dir[i], lap.mode[i]
end

function Peds.near(plan: any, pos: Vector3, radius: number, t: number): { any }
	local out = {}
	local x, z = pos.X, pos.Z
	for _, ped in plan.peds do
		if x >= ped.lo.X - radius and x <= ped.hi.X + radius and z >= ped.lo.Z - radius and z <= ped.hi.Z + radius then
			local p = Peds.at(plan, ped, t)
			if (p - pos).Magnitude <= radius then
				table.insert(out, ped)
			end
		end
	end
	return out
end

return Peds
