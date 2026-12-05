--!nonstrict
-- WeavePlan (content bot, CONTENT PLACE ONLY): AUTO's (AutoWeave's) plan for the next few seconds.
-- Not reactive: traffic is deterministic, so Planner.tracks knows where every car near you WILL be over
-- the next H s (user: "can you like hack the game so you have more context too like have full context of
-- the road and based on that have a more accurate input", "rather than being reactive").
--   For each speed it could drive (BOOST, full throttle, holding, easing off, down to the car ahead's
--   speed) it searches the lane timeline over H s in DT steps: a dynamic programme over (lane, time)
--   where the car holds its lane or moves one or two lanes over along a smooth quintic (as quick as A_LAT
--   sideways allows: one lane ~0.6 s, two ~0.9, like the user's own quick swerves), its swept box (wider
--   while it is yawed) checked at every sample against every car with hard margins (never closer).
--   Costs: each lane change, time near another car (soft margins: it moves over early and passes with
--   room), time away from the home lane, a lane that closes past the horizon, the side it would rather
--   not pass on this time (sideBias).
--   The fastest speed with a clear path all the way wins unless a slower one is clearly cleaner (W_PROG
--   per stud covered); no clear path at any speed near the top = boxed in (the caller flips over the car
--   ahead, or the plan brakes).
--   The first move is the line the car steers along: a quintic from where it is (across, sideways speed
--   and acceleration) to that lane's centre; a move already under way is kept as it was planned.
-- API: WeavePlan.plan(ego, tracks, ctx) -> plan
--        ego = { d, vd, ad, vs, top, cap, canBoost, vBend }
--        ctx = { lanes, home, lane (the lane it is in / moving to), ref (the line it follows, if it is on
--                it), t (s into that line), aheadV (the car ahead in its lane), holdLane (a flip wanted),
--                sideBias (+ = it would rather pass on the right this time, - = left: costs a move the other
--                way this much, so a close call goes either way; user: "dont always go to the right lane
--                sometimes go to left if theres 2 options") }
--        plan = { lane, ref, keep (the line kept), t0, prof, boost, full, reach (s), boxed, cost, results }
--      WeavePlan.lateral(ref, t) -> d, vd, ad      WeavePlan.vAt(prof, t) -> speed
--      WeavePlan.quintic(d0, vd0, ad0, dT, T) -> ref
--      WeavePlan.P: every number (tests change them live)
local Planner = require(script.Parent:WaitForChild("Planner"))

local WeavePlan = {}

local P = {
	DT = 0.1, -- s between samples
	H = 4.0, -- s ahead (Planner.tracks' own horizon)
	-- lane changes: the quintic's peak sideways acceleration (studs/s^2), the sharpest heading it may take
	-- at low speed (rad), none started under V_CHANGE (studs/s), the quickest move from a move under way
	-- (at 170 the car's counter-steer saturated at the end of a quick move at speed and it slid past the
	-- lane)
	-- (150 / 125 before the steering assist kept the car on its line within ~0.3 studs; user: "make player
	-- boost now and drive faster")
	A_LAT = 185,
	A_LAT2 = 160, -- two lanes in one move (its sideways speed peaks higher)
	HEAD_MAX = 0.32,
	V_CHANGE = 50,
	T_MIN = 0.3,
	T_RESTART = 0.6, -- s: the quickest move planned from where the car is (off its line)
	-- margins beyond both car boxes: hard (never closer) and soft (costs, falling to 0 at their edge)
	M_LAT = 0.9, -- studs
	M_LAT_V = 0.006, -- + per stud/s of speed difference
	M_LON = 2.5, -- studs
	-- + s x closing speed (a move made a little late still clears the car it leaves; at 0.25 s the road
	-- looked shut ~60 % of the time and it braked behind cars it could have passed)
	M_LON_T = 0.12,
	SOFT_LAT = 2.5,
	SOFT_LON = 12,
	SOFT_LON_T = 0.35,
	-- costs
	W_NEAR = 1.5, -- per s right at a hard margin
	-- (user: "why are you going left and right so much now": at 1.5 / 0.35 / 0.8 / 2.5 it changed lanes
	-- every ~2.7 s, back to the middle after every car)
	W_CHANGE = 2.0, -- a lane change
	W_CHANGE2 = 3.0, -- two lanes in one move
	W_SWITCH = 0.8, -- a new move while one is under way
	W_HOLD = 2.5, -- moving over now while a flip is wanted (ctx.holdLane: it stays behind the car to flip)
	W_REVERSE = 0.06, -- per stud/s of sideways speed thrown away by turning back
	W_HOME = 0.2, -- per s per lane off the home lane
	W_HOME_END = 0.4, -- per lane off it at the horizon
	W_GAP = 1.2, -- the lane closes within GAP_FULL studs past the horizon
	GAP_FULL = 300,
	-- per stud covered over H (+ TAIL s more at the speed it ends on): how much quicker beats cleaner. At
	-- 0.04 with no tail it "held on" at traffic's speed for 28 s: every 0.1 s, holding a moment longer before
	-- full throttle pushed the next cars to pass out past the horizon and looked cheaper
	W_PROG = 0.12,
	TAIL = 1.0,
	-- a speed counts once its path is clear for T_SAFE s (plans every 0.1 s see the rest coming: asking for
	-- all H s at full throttle, where it meets the most cars, kept it under traffic's speed half the time);
	-- each s short of H costs W_SHORT
	T_SAFE = 2.5,
	W_SHORT = 6,
	W_BOOST = 2, -- a BOOST burn (user: "make player boost now and drive faster": whenever its path stays clear)
	-- speeds (studs/s^2)
	-- (a little over what the car does: arriving at a car sooner than planned is the dangerous mistake.
	-- At 40 / 40 BOOST took it from 51 to 134 studs/s in 0.9 s, ~92 studs/s^2, and a swerve came late)
	A_UP = 45, -- the engine's at low speed, less near the top
	BOOST_UP = 55,
	A_COAST = 25, -- over the top speed (after BOOST) with the gas on: drag
	A_DOWN = 50, -- braking (measured ~57 at full brake; planned at 70 it came up beside cars it meant to stay behind)
	WAITS = { 0.6, 1.2, 2.0 }, -- s holding the speed before full throttle
	DIPS = { 0.4, 0.8, 1.2 }, -- s easing off (A_DOWN) before full throttle
	BOXED_DROP = 20, -- studs/s: a plan slower than this under the top speed is boxed in
}
WeavePlan.P = P

local EGO_HW, EGO_HL = Planner.EGO_HW, Planner.EGO_HL
local trackAt = Planner.trackAt
local laneOf = Planner.laneOf
local INF = math.huge
local QPEAK = 10 / math.sqrt(3) -- peak acceleration of a rest-to-rest quintic, per D / T^2
local QVEL = 1.875 -- its peak speed, per D / T
local NEXT = { { 2, 3 }, { 1, 3 }, { 2, 1 } }

-- The quintic from (d0, vd0, ad0) to rest at dT after T s.
local function quintic(d0: number, vd0: number, ad0: number, dT: number, T: number): any
	local D = dT - d0
	local T2 = T * T
	local T3 = T2 * T
	return {
		d0 = d0,
		vd0 = vd0,
		ad0 = ad0,
		dT = dT,
		T = T,
		c3 = (20 * D - 12 * vd0 * T - 3 * ad0 * T2) / (2 * T3),
		c4 = (-30 * D + 16 * vd0 * T + 3 * ad0 * T2) / (2 * T3 * T),
		c5 = (12 * D - 6 * vd0 * T - ad0 * T2) / (2 * T3 * T2),
	}
end
WeavePlan.quintic = quintic

-- across, sideways speed and acceleration t s into a line
local function lateral(c: any, t: number): (number, number, number)
	if t >= c.T then
		return c.dT, 0, 0
	end
	t = math.max(t, 0)
	local t2 = t * t
	local t3 = t2 * t
	return c.d0 + c.vd0 * t + 0.5 * c.ad0 * t2 + c.c3 * t3 + c.c4 * t3 * t + c.c5 * t3 * t2,
		c.vd0 + c.ad0 * t + 3 * c.c3 * t2 + 4 * c.c4 * t3 + 5 * c.c5 * t3 * t,
		c.ad0 + 6 * c.c3 * t + 12 * c.c4 * t2 + 20 * c.c5 * t3
end
WeavePlan.lateral = lateral

local function peaks(c: any): (number, number)
	local a, v = 0, 0
	for k = 0, 10 do
		local _, vd, ad = lateral(c, c.T * k / 10 * 0.999)
		a = math.max(a, math.abs(ad))
		v = math.max(v, math.abs(vd))
	end
	return a, v
end

-- The quickest move from (d0, vd0, ad0) to dT within A_LAT and the heading limit at speed v (T in DT
-- steps, so it ends on a sample).
local function quickest(d0: number, vd0: number, ad0: number, dT: number, v: number, slower: number, tMin: number): any
	local maxV = math.max(math.max(v, 20) * P.HEAD_MAX, math.abs(vd0))
	local T = tMin
	while T < 2.5 do
		local c = quintic(d0, vd0, ad0, dT, T)
		local a, vv = peaks(c)
		if a <= P.A_LAT * 1.1 and vv <= maxV * 1.05 then
			break
		end
		T += P.DT
	end
	T += slower * P.DT
	return quintic(d0, vd0, ad0, dT, math.floor(T / P.DT + 0.5) * P.DT)
end

-- A speed plan: first t1 s at a1 (holding: 0; easing off: -A_DOWN; never under 0), then on to vT
-- (speeding up at aUp, slowing at aDown), then on at vT. Pieces of constant acceleration.
local function profile(vs0: number, a1: number, t1: number, vT: number, aUp: number, aDown: number, boost: boolean, name: string): any
	local segs = {}
	local t, s, v = 0, 0, vs0
	local function push(a: number, dur: number)
		if dur <= 1e-4 then
			return
		end
		table.insert(segs, { t0 = t, s0 = s, v0 = v, a = a })
		s += v * dur + 0.5 * a * dur * dur
		v += a * dur
		t += dur
	end
	if t1 > 0 then
		local dur = if a1 < 0 then math.min(t1, v / -a1) else t1
		push(a1, dur)
		push(0, t1 - dur)
	end
	local dv = vT - v
	if math.abs(dv) > 0.01 then
		local a = if dv > 0 then aUp else -aDown
		push(a, dv / a)
	end
	table.insert(segs, { t0 = t, s0 = s, v0 = v, a = 0 })
	return { segs = segs, vs0 = vs0, vT = vT, boost = boost, name = name }
end
local function piece(p: any, t: number): any
	local segs = p.segs
	for i = #segs, 2, -1 do
		if t >= segs[i].t0 then
			return segs[i]
		end
	end
	return segs[1]
end
local function sAt(p: any, t: number): number
	local sg = piece(p, t)
	local u = t - sg.t0
	return sg.s0 + sg.v0 * u + 0.5 * sg.a * u * u
end
local function vAt(p: any, t: number): number
	local sg = piece(p, t)
	return sg.v0 + sg.a * (t - sg.t0)
end
WeavePlan.vAt = vAt
-- the plan's acceleration t s in (< 0: braking)
function WeavePlan.accAt(p: any, t: number): number
	return piece(p, t).a
end

-- samples a lane change from rest to rest over D studs takes at speed v
local function changeSteps(D: number, v: number): number
	local aLat = if D > 15 then P.A_LAT2 else P.A_LAT
	local T = math.max(math.sqrt(QPEAK * D / aLat), QVEL * D / (math.max(v, 20) * P.HEAD_MAX))
	return math.max(1, math.ceil(T / P.DT - 1e-6))
end

-- the share of the way across and the sideways speed per stud of it at each sample of an m-sample move
local shapes = {}
local function shapeOf(m: number): (any, any)
	local key = m * 1000 + math.floor(P.DT * 1000 + 0.5)
	local s = shapes[key]
	if not s then
		local T = m * P.DT
		local share, speed = table.create(m), table.create(m)
		for i = 1, m do
			local u = i / m
			share[i] = u * u * u * (10 - 15 * u + 6 * u * u)
			speed[i] = 30 * u * u * (1 - u) * (1 - u) / T
		end
		s = { share, speed }
		shapes[key] = s
	end
	return s[1], s[2]
end

-- The car's box at one sample (centre d, sideways speed vd, speed v) against the cars near it then:
-- clear? and what being near them costs.
local function check(list: any, d: number, vd: number, v: number): (boolean, number)
	local widen = EGO_HL * math.min(math.abs(vd) / math.max(v, 12), 0.5) -- (yawed: its corners stick out)
	local soft = 0
	for _, e in list do
		local hard = EGO_HW + widen + e.hw + P.M_LAT + P.M_LAT_V * math.min(math.abs(v - e.v), 100) -- (oncoming: 100)
		local lat = math.abs(d - e.d)
		if lat < hard then
			if e.hard then
				return false, 0
			end
			soft += e.fLon
		elseif lat < hard + P.SOFT_LAT then
			soft += e.fLon * (hard + P.SOFT_LAT - lat) / P.SOFT_LAT
		end
	end
	return true, soft * P.W_NEAR * P.DT
end

-- One speed: the cheapest lane timeline over the horizon from the starts (the first moves).
local function search(ctx: any, tracks: any, TS: any, TD: any, K: number, prof: any, starts: any): any
	local DT = P.DT
	local LANE = ctx.lanes
	local home = ctx.home
	-- (which side it would rather pass on this time: ctx.sideBias > 0 = right, < 0 = left)
	local bias = ctx.sideBias or 0
	local biasL, biasR = math.max(0, bias), math.max(0, -bias)
	local sE, vE = table.create(K), table.create(K)
	for k = 1, K do
		local t = (k - 1) * DT
		sE[k], vE[k] = sAt(prof, t), vAt(prof, t)
	end
	-- the cars near me at each sample (along the road, with this speed's margins)
	local near = table.create(K)
	near[1] = {}
	for k = 2, K do
		local list = {}
		local sk, vk = sE[k], vE[k]
		for i, tr in tracks do
			local ds = TS[i][k] - sk
			local closing = math.max(0, if ds > 0 then vk - tr.v else tr.v - vk)
			local lonHard = EGO_HL + tr.hl + P.M_LON + P.M_LON_T * closing
			local lonSoft = lonHard + P.SOFT_LON + P.SOFT_LON_T * closing
			local a = math.abs(ds)
			if a < lonSoft then
				table.insert(list, { d = TD[i][k], hw = tr.hw, v = tr.v, hard = a < lonHard, fLon = math.min(1, (lonSoft - a) / (lonSoft - lonHard)) })
			end
		end
		near[k] = list
	end
	-- each lane, held
	local okL, softL = {}, {}
	for L = 1, 3 do
		local ok, sc = table.create(K, true), table.create(K, 0)
		for k = 2, K do
			ok[k], sc[k] = check(near[k], LANE[L], 0, vE[k])
		end
		okL[L], softL[L] = ok, sc
	end
	local cost = { table.create(K, INF), table.create(K, INF), table.create(K, INF) }
	local first = { table.create(K, 0), table.create(K, 0), table.create(K, 0) }
	local function relax(L: number, k: number, c: number, f: number)
		if c < cost[L][k] then
			cost[L][k] = c
			first[L][k] = f
		end
	end
	-- the first moves (from where the car is now)
	for f, st in starts do
		local ok, sc = true, 0
		for i = 1, st.m do
			local k = 1 + i
			if k > K then
				break
			end
			local d, vd = lateral(st.ref, st.t0 + i * DT)
			local clear, s = check(near[k], d, vd, vE[k])
			if not clear then
				ok = false
				break
			end
			sc += s + P.W_HOME * math.abs(laneOf(d) - home) * DT
		end
		if ok then
			relax(st.lane, math.min(1 + st.m, K), st.cost + sc, f)
		end
	end
	-- then hold or move over at every sample (moves starting now are first moves of their own)
	for k = 1, K - 1 do
		for L = 1, 3 do
			local c = cost[L][k]
			if c < INF then
				local f = first[L][k]
				local hc = P.W_HOME * math.abs(L - home) * DT
				if okL[L][k + 1] then
					relax(L, k + 1, c + softL[L][k + 1] + hc, f)
				end
				if k > 1 and vE[k] >= P.V_CHANGE then
					for _, L2 in NEXT[L] do
						local D = LANE[L2] - LANE[L]
						local m = changeSteps(math.abs(D), vE[k])
						local share, speed = shapeOf(m)
						local last = math.min(k + m, K)
						local ok, sc = true, 0
						for kk = k + 1, last do
							local i = kk - k
							local clear, s = check(near[kk], LANE[L] + D * share[i], D * speed[i], vE[kk])
							if not clear then
								ok = false
								break
							end
							sc += s
						end
						if ok then
							local w = (if math.abs(L2 - L) == 2 then P.W_CHANGE2 else P.W_CHANGE) + (if L2 < L then biasL else biasR)
							local hm = P.W_HOME * (math.abs(L - home) + math.abs(L2 - home)) / 2 * DT * (last - k)
							relax(L2, last, c + w + sc + hm, f)
						end
					end
				end
			end
		end
	end
	local reach = 0
	for k = K, 1, -1 do
		if cost[1][k] < INF or cost[2][k] < INF or cost[3][k] < INF then
			reach = k
			break
		end
	end
	if reach == 0 then
		return { prof = prof, full = false, reach = 0, cost = INF, first = nil, sEnd = 0 }
	end
	local full = reach == K
	-- past the horizon: the free road ahead in each lane, and home
	local gaps = { INF, INF, INF }
	if full then
		for i, tr in tracks do
			if tr.kind == "traffic" then
				local gap = TS[i][K] - tr.hl - (sE[K] + EGO_HL)
				if gap > -12 then
					local L = laneOf(TD[i][K])
					gaps[L] = math.min(gaps[L], math.max(0, gap))
				end
			end
		end
	end
	local bestL, bestC = nil, INF
	for L = 1, 3 do
		local c = cost[L][reach]
		if c < INF then
			if full then
				c += P.W_GAP * (1 - math.min(gaps[L], P.GAP_FULL) / P.GAP_FULL) + P.W_HOME_END * math.abs(L - home)
			end
			if c < bestC then
				bestL, bestC = L, c
			end
		end
	end
	return { prof = prof, full = full, reach = reach, cost = bestC, first = first[bestL][reach], endLane = bestL, sEnd = sE[reach] }
end

function WeavePlan.plan(ego: any, tracks: any, ctx: any): any
	local DT = P.DT
	local K = math.floor(P.H / DT + 0.5) + 1
	local LANE = ctx.lanes
	-- every car at every sample (the same for every speed)
	local TS, TD = table.create(#tracks), table.create(#tracks)
	for i, tr in tracks do
		local ss, dd = table.create(K), table.create(K)
		for k = 1, K do
			ss[k], dd[k] = trackAt(tr, (k - 1) * DT)
		end
		TS[i], TD[i] = ss, dd
	end
	local vs0 = math.max(0, ego.vs)
	local L0, best0 = 1, INF
	for L = 1, 3 do
		if math.abs(ego.d - LANE[L]) < best0 then
			L0, best0 = L, math.abs(ego.d - LANE[L])
		end
	end
	local lane = ctx.lane or L0
	-- the first moves. The line the car is on stays its line (a new move starts where that line is, never
	-- where the car happens to be: restarted from the car every 0.1 s mid-swerve, the line ran away with
	-- the car and swerves overshot into the next lane): a move under way (keep it, or a new one from where
	-- the line has got to), or in its lane at the line's end (hold it, or move over now); off its line (a
	-- bump, a landing, the start) from where the car is.
	local starts = {}
	local hold = if ctx.holdLane then P.W_HOLD else 0
	local bias = ctx.sideBias or 0
	local biasL, biasR = math.max(0, bias), math.max(0, -bias)
	local function sideCost(to: number, from: number): number
		return (if to < from then biasL else biasR)
	end
	local ref, t = ctx.ref, ctx.t or 0
	if ref and t < ref.T then
		local d0, vd0, ad0 = lateral(ref, t)
		table.insert(starts, { lane = lane, m = math.max(1, math.ceil((ref.T - t) / DT - 1e-6)), ref = ref, t0 = t, cost = 0, keep = true })
		for L2 = 1, 3 do
			if L2 ~= lane then
				for slower = 0, 2, 2 do
					local c = quickest(d0, vd0, ad0, LANE[L2], vs0, slower, P.T_MIN)
					local w = (if math.abs(L2 - L0) == 2 then P.W_CHANGE2 else P.W_CHANGE) + P.W_SWITCH + hold + sideCost(LANE[L2], d0)
					if math.abs(vd0) > 3 and (LANE[L2] - d0) * vd0 < 0 then
						w += P.W_REVERSE * math.abs(vd0)
					end
					table.insert(starts, { lane = L2, m = math.max(1, math.floor(c.T / DT + 0.5)), ref = c, t0 = 0, cost = w })
				end
			end
		end
	elseif ref then
		table.insert(starts, { lane = lane, m = 0, ref = ref, t0 = t, cost = 0, keep = true })
		if vs0 >= P.V_CHANGE then
			for _, L2 in NEXT[lane] do
				for slower = 0, 2, 2 do
					local m = changeSteps(math.abs(LANE[L2] - LANE[lane]), vs0) + slower
					local c = quintic(ref.dT, 0, 0, LANE[L2], m * DT)
					local w = (if math.abs(L2 - lane) == 2 then P.W_CHANGE2 else P.W_CHANGE) + hold + sideCost(L2, lane)
					table.insert(starts, { lane = L2, m = m, ref = c, t0 = 0, cost = w })
				end
			end
		end
	else
		for L2 = 1, 3 do
			for slower = 0, 2, 2 do
				local c = quickest(ego.d, ego.vd, 0, LANE[L2], vs0, slower, P.T_RESTART)
				local w = 0
				if L2 ~= L0 then
					w = (if math.abs(L2 - L0) == 2 then P.W_CHANGE2 else P.W_CHANGE) + hold + sideCost(L2, L0)
				end
				table.insert(starts, { lane = L2, m = math.max(1, math.floor(c.T / DT + 0.5)), ref = c, t0 = 0, cost = w })
			end
		end
	end
	-- the speeds: BOOST, full throttle; holding or easing off for a moment, then full throttle (drop back
	-- behind the car beside, slip into the gap, then go: with one speed for the whole horizon it sat at
	-- traffic's speed in a pack, 59 % of the time "holding"); holding, easing off, the car ahead's
	local top = math.min(ego.top, ego.vBend or INF)
	local cap = math.min(ego.cap, ego.vBend or INF)
	local aUp = P.A_UP * math.clamp(1.15 - vs0 / math.max(ego.top, 1) * 0.6, 0.3, 1)
	-- (over the top speed after BOOST it coasts down; over a bend's speed it brakes)
	local down = if vs0 > top and top >= ego.top - 1 then P.A_COAST else P.A_DOWN
	local profs = {}
	if ego.canBoost and cap > top + 4 then
		table.insert(profs, profile(vs0, 0, 0, cap, aUp + P.BOOST_UP, P.A_COAST, true, "boost"))
	end
	table.insert(profs, profile(vs0, 0, 0, top, aUp, down, false, "top"))
	if vs0 < top - 5 then
		for _, t1 in P.WAITS do
			table.insert(profs, profile(vs0, 0, t1, top, aUp, down, false, "wait"))
		end
	end
	if vs0 > 40 then
		for _, t1 in P.DIPS do
			table.insert(profs, profile(vs0, -P.A_DOWN, t1, top, aUp, down, false, "dip"))
		end
	end
	for _, dv in { 0, -20, -40, -70 } do
		local v = math.min(vs0, top) + dv
		if v > 5 and v < top - 4 then
			table.insert(profs, profile(vs0, 0, 0, v, aUp, P.A_DOWN, false, if dv == 0 then "hold" else "ease"))
		end
	end
	if ctx.aheadV and ctx.aheadV < math.min(vs0, top) - 6 then
		table.insert(profs, profile(vs0, 0, 0, math.max(0, ctx.aheadV - 2), aUp, P.A_DOWN, false, "follow"))
	end
	local results = {}
	local best, bestScore = nil, -INF
	local kSafe = math.floor(P.T_SAFE / DT + 0.5) + 1
	for _, prof in profs do
		local r = search(ctx, tracks, TS, TD, K, prof, starts)
		table.insert(results, r)
		if r.first then
			local score
			if r.reach >= kSafe then
				-- (the road covered by H, at the speed it has where its path ends, + TAIL s more)
				local tR = (r.reach - 1) * DT
				local prog = r.sEnd + vAt(prof, tR) * (P.H - tR + P.TAIL)
				score = P.W_PROG * prog - r.cost - (if prof.boost then P.W_BOOST else 0) - P.W_SHORT * (P.H - tR)
			else
				score = -1e7 + r.reach * 1e4 + P.W_PROG * r.sEnd - r.cost
			end
			if score > bestScore then
				best, bestScore = r, score
			end
		end
	end
	if not best then
		-- (every first move blocked at once: hold the lane at the slowest speed)
		local prof = profs[#profs]
		return {
			lane = lane,
			ref = quintic(ego.d, ego.vd, 0, LANE[lane], 0.5),
			t0 = 0,
			prof = prof,
			boost = false,
			full = false,
			reach = 0,
			boxed = true,
			cost = INF,
			results = results,
		}
	end
	local st = starts[best.first]
	return {
		lane = st.lane,
		ref = st.ref,
		keep = st.keep == true,
		t0 = st.t0,
		prof = best.prof,
		boost = best.prof.boost,
		full = best.full,
		reach = (best.reach - 1) * DT,
		boxed = best.reach < kSafe or best.prof.vT < top - P.BOXED_DROP,
		cost = best.cost,
		results = results,
	}
end

return WeavePlan
