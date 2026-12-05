--!strict
-- Planner (content bot, CONTENT PLACE ONLY): picks the next few seconds of driving for one bot car
-- on the Road (Frenet: s along, d right). Traffic is deterministic (Shared/Traffic: every car's pose
-- at any server time is pure maths), so the planner knows where every car WILL be, not just where it
-- is: each plan samples the cars near the bots over the horizon (tracks). The decision is a LANE
-- TIMELINE (laneSearch): for the fastest speed first (BOOST while the meter has it, then top speed,
-- then holding, then slower), which lane the car is in at every sample over the next H s, moving one
-- lane at a time and only into lanes free all through the move; the first speed with a path all the
-- way wins (users: "use boost and make car go much faster and weaving sohuldnt brake much"), so it
-- brakes only when no weave exists. Its first move becomes the planned line: a quintic lane change /
-- lane hold to that lane's centre with the speed profile, checked against every car for T_HARD s.
-- If that check fails, a fallback scores every smooth move to this lane or the next ones.
-- The car's centre stays within D_LO .. D_HI (the yellow centre line, the sound walls).
-- No path at any speed = boxed in (the caller may flip).
-- Flips (back over the car ahead in my lane, side over the car beside in the middle lane) are
-- checked as ballistic hops in WORLD space (the car flies straight while the road may bend under it),
-- projected onto the road against the same tracks: low parts of the arc and the landing clear, on
-- near-straight road only.
-- Every s here is relative to one reference point (sRef, the bot car's s when the tracks were made);
-- a bot's own place on that scale is ego.base.
-- API: Planner.tracks(road, plan, sRef, center, t0, radius, ahead, behind, hints, egoD) -> tracks
--      Planner.agentTrack(road, other, t0, sRef, id) -> a track from another bot's plan
--      Planner.carTrack(base, d, vs, id) -> a track for a car driven by hand (straight on)
--      Planner.plan(road, ego, tracks, ctx) -> plan (plan.boxed: nothing good got through)
--      Planner.sAt / dAt / vAt (plan, t)  -> along / across / speed t s after the plan's start
--      Planner.backFlip(road, ego, tracks, g) / Planner.sideFlip(...) -> flip? (flip.push: world, flat)
--      Planner.P: every number (tests change them live)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Traffic = require(Shared:WaitForChild("Traffic"))

local Planner = {}

local P = {
	H = 4.0, -- s planned ahead
	DT = 0.25, -- s between samples
	CHANGE_T = 0.9, -- s a lane change takes in the lane timeline
	T_MIN = 2.0, -- s a speed's weave must stay clear for to be picked
	T_HARD = 1.6, -- s: a conflict sooner than this rules a candidate out
	W_LATE = 22, -- a conflict at T_HARD costs this, falling to W_LATE_END at H
	W_LATE_END = 4,
	-- lane changes: quintic durations tried, the peak sideways acceleration allowed
	DURATIONS = { 0.85, 1.1, 1.45, 1.9 },
	A_LAT = 80, -- studs/s^2 (peak of the quintic; the corner's own pull comes on top)
	-- where the car's centre may be (d): its side ~1.4 studs off the yellow centre line, ~2.5 off the
	-- sound walls (users: "car should not cross over yellow line", "stop bumping into right wall")
	D_LO = 5.0,
	D_HI = 26.5,
	W_REVERSE = 1.2, -- per stud/s of sideways speed thrown away by turning back mid lane change
	A_CORNER = 80, -- studs/s^2: v^2 x curvature ahead stays under this (the Ring's corners)
	A_UP = 40, -- studs/s^2 speeding up (engine) at low speed, less toward the top (measured ~30 at 150)
	BOOST_UP = 40, -- (measured ~38 over the engine's at the top speed)
	A_DOWN = 70, -- studs/s^2 braking (planned)
	-- clearances (studs) beyond both car boxes
	M_LAT = 1.15,
	M_LAT_V = 0.006, -- + per stud/s of speed difference
	M_LON = 3.0,
	M_LON_T = 0.22, -- + seconds x closing speed
	-- costs
	W_SPEED = 10, -- per 10 studs/s of average speed under the wanted speed
	W_LAT = 2.2, -- per lane of sideways travel, x (1.6 s / duration)
	W_CHANGE = 3.5, -- a different lane at the end
	W_OFFLANE = 6, -- per half lane the target sits off a lane centre (threading between lanes)
	W_HYST = 12, -- per lane away from the last plan's target
	W_GAP = 9, -- the target lane closes within GAP_FULL studs past the horizon
	GAP_FULL = 260,
	W_BOOST = 6, -- (the fallback's cost of a BOOST burn)
	W_BRAKE = 8, -- x the planned deceleration / A_DOWN
	W_FOLLOW_S = 4, -- following the lead car: per 10 studs from the follow spot at the horizon
	W_FOLLOW_D = 9, -- ... per lane off the lead car's lane
	BOOST_MIN = 0.15, -- the meter needed to plan a new BOOST burn (DriveConfig MinStart 0.12)
	-- boxed in: nothing through T_HARD, or the best plan's speed over T_HARD under this share of mine
	BOXED_SHARE = 0.86,
	-- flips (Arcade.flip with an `over` push: hop HopOver, push flat, at most PushOverMax)
	HOP = 55,
	PUSH_OVER_MAX = 48, -- DriveConfig.AChassis.Flip.PushOverMax
	FLIP_LOW = 7.5, -- studs over the road: under this the car can touch a traffic car
	FLIP_AFTER = 1.1, -- s after touchdown kept clear
	FLIP_TURN = 0.45, -- radians the road may bend under the whole hop (~25 degrees; the landing check decides)
	PUSH_MAX = 47, -- (Arcade.flip gives at most PushOverMax 48)
	PUSH_BACK = 22,
	FLIP_MARGIN = 1.6,
}
Planner.P = P

local EGO_HW, EGO_HL = 3.6, 8.5
Planner.EGO_HW, Planner.EGO_HL = EGO_HW, EGO_HL

-- our lane centres: the outer one 1.5 studs in from traffic's 27.5 (the sound walls stand at d 32-33:
-- centred at 27.5 the car's side was 1-2 studs off them; user: "car needs to stop bumping into right wall")
local LANES = { 5.5, 16.5, 26 }
local D_LAND_MIN, D_LAND_MAX = 5.0, 26.0

export type Track = { s: { number }, d: { number }, v: number, hw: number, hl: number, n: number, kind: string, id: any }

local function samples(): number
	return math.floor(P.H / P.DT + 0.5) + 1
end
Planner.samples = samples

local function laneOf(d: number): number
	if d < 11 then
		return 1
	elseif d < 21.75 then
		return 2
	end
	return 3
end
Planner.laneOf = laneOf

local function nearestLane(d: number): number
	return LANES[laneOf(d)]
end

-- Traffic near the bots, sampled over the horizon in Frenet (s relative to sRef at t0), within
-- [-behind, ahead] studs of sRef: our side of the road, plus the oncoming inner lane while a bot is
-- near the centre line (egoD = the smallest bot d). hints: car id -> road index.
function Planner.tracks(road: any, plan: any, sRef: number, center: Vector3, t0: number, radius: number, ahead: number, behind: number, hints: { [any]: number }, egoD: number?): { Track }
	local out: { Track } = {}
	if not plan then
		return out
	end
	local list = Traffic.query(plan, center, radius, t0)
	local n = samples()
	local minD = if egoD and egoD < 14 then -12 else -1.5
	if egoD and egoD < 1 then
		minD = -40
	end
	for _, q in list do
		local car = q.car
		local s0, d0, i0 = road:project(q.cf.Position, hints[car.id])
		local rel = road:ds(sRef, s0)
		if d0 > minD and rel > -behind and rel < ahead then
			local ss, dd = table.create(n), table.create(n)
			ss[1], dd[1] = rel, d0
			local hint = i0
			-- exact every other sample (traffic keeps its lane at a steady speed: the ones between are
			-- the average of their neighbours), half the cost
			for k = 3, n + 1, 2 do
				local kk = math.min(k, n)
				local cf = Traffic.state(car, t0 + (kk - 1) * P.DT)
				local s, d, i = road:project(cf.Position, hint)
				hint = i
				ss[kk] = rel + road:ds(s0, s)
				dd[kk] = d
				if kk - 1 >= 2 and ss[kk - 1] == nil then
					ss[kk - 1] = (ss[kk - 2] + ss[kk]) / 2
					dd[kk - 1] = (dd[kk - 2] + dd[kk]) / 2
				end
			end
			hints[car.id] = hint
			table.insert(out, {
				s = ss,
				d = dd,
				v = (ss[n] - ss[1]) / P.H,
				hw = (car.width or 7) / 2,
				hl = (car.length or 16) / 2,
				n = n,
				kind = if d0 > 0 then "traffic" else "oncoming",
				id = car.id,
			})
		end
	end
	return out
end

-- Along / across / speed of a plan t s after its start (t0); along from the plan's own start.
local function sAt(c: any, t: number): number
	if t <= c.t1 then
		return c.vs0 * t + 0.5 * c.acc * t * t
	end
	return c.s1 + c.vT * (t - c.t1)
end
local function vAt(c: any, t: number): number
	return if t <= c.t1 then c.vs0 + c.acc * t else c.vT
end
local function dAt(c: any, t: number): (number, number)
	if t >= c.T then
		return c.dT, 0
	end
	if t <= 0 then
		return c.d0, c.vd0
	end
	local t2 = t * t
	local t3 = t2 * t
	local d = c.d0 + c.vd0 * t + 0.5 * c.ad0 * t2 + c.c3 * t3 + c.c4 * t3 * t + c.c5 * t3 * t2
	local v = c.vd0 + c.ad0 * t + 3 * c.c3 * t2 + 4 * c.c4 * t3 + 5 * c.c5 * t3 * t
	return d, v
end
Planner.sAt, Planner.vAt, Planner.dAt = sAt, vAt, dAt

-- sideways acceleration of a plan t s after its start
function Planner.ddAt(c: any, t: number): number
	if t >= c.T or t < 0 then
		return 0
	end
	local t2 = t * t
	return c.ad0 + 6 * c.c3 * t + 12 * c.c4 * t2 + 20 * c.c5 * t2 * t
end

-- A track from another bot's current plan (its own s0 / t0), on this sample clock and sRef scale.
function Planner.agentTrack(road: any, other: any, t0: number, sRef: number, id: any): Track?
	if not other then
		return nil
	end
	local n = samples()
	local ss, dd = table.create(n), table.create(n)
	local base = road:ds(sRef, other.s0)
	for k = 1, n do
		local t = t0 + (k - 1) * P.DT - other.t0
		ss[k] = base + sAt(other, t)
		dd[k] = (dAt(other, t))
	end
	return { s = ss, d = dd, v = vAt(other, t0 - other.t0), hw = EGO_HW, hl = EGO_HL, n = n, kind = "agent", id = id }
end

-- A car driven by hand: straight on at its speed and offset.
function Planner.carTrack(base: number, d: number, vs: number, id: any): Track
	local n = samples()
	local ss, dd = table.create(n), table.create(n)
	for k = 1, n do
		ss[k] = base + vs * (k - 1) * P.DT
		dd[k] = d
	end
	return { s = ss, d = dd, v = vs, hw = EGO_HW, hl = EGO_HL, n = n, kind = "agent", id = id }
end

local function quintic(c: any)
	local T = c.T
	local D = c.dT - c.d0
	local v0, a0 = c.vd0, c.ad0
	local T2 = T * T
	local T3 = T2 * T
	c.c3 = (20 * D - 12 * v0 * T - 3 * a0 * T2) / (2 * T3)
	c.c4 = (-30 * D + 16 * v0 * T + 3 * a0 * T2) / (2 * T3 * T)
	c.c5 = (12 * D - 6 * v0 * T - a0 * T2) / (2 * T3 * T2)
end

local function speedProfile(c: any, vT: number, aUp: number, aDown: number)
	local dv = vT - c.vs0
	local a = if dv >= 0 then aUp else -aDown
	c.acc = a
	c.vT = vT
	c.t1 = if math.abs(a) > 1e-3 then math.max(0, dv / a) else 0
	c.s1 = c.vs0 * c.t1 + 0.5 * a * c.t1 * c.t1
end

-- The peak sideways acceleration of a candidate's quintic (sampled).
local function peakLat(c: any): number
	local m = 0
	for k = 0, 8 do
		local t = c.T * k / 8
		local t2 = t * t
		local a = c.ad0 + 6 * c.c3 * t + 12 * c.c4 * t2 + 20 * c.c5 * t2 * t
		m = math.max(m, math.abs(a))
	end
	return m
end

-- First time (s) the candidate comes within the clearances of a track, or goes past the road's limits
-- (d D_LO .. D_HI; a car already outside may not go further out), or nil.
local function firstHit(c: any, tracks: { Track }): number?
	local n = samples()
	local DT = P.DT
	local base = c.base or 0
	local out0 = math.max(0, P.D_LO - c.d0, c.d0 - P.D_HI) + 0.05
	for k = 2, n do
		local t = (k - 1) * DT
		local sE = base + sAt(c, t)
		local dE, vdE = dAt(c, t)
		if dE < P.D_LO - out0 or dE > P.D_HI + out0 then
			return t
		end
		local vsE = vAt(c, t)
		local slip = math.min(math.abs(vdE) / math.max(vsE, 12), 0.5)
		local hwE = EGO_HW + EGO_HL * slip
		for _, tr in tracks do
			local ds = tr.s[k] - sE
			local closing = if ds > 0 then vsE - tr.v else tr.v - vsE
			local lon = EGO_HL + tr.hl + P.M_LON + P.M_LON_T * math.max(0, closing)
			if ds < lon and ds > -lon then
				local lat = hwE + tr.hw + P.M_LAT + P.M_LAT_V * math.abs(vsE - tr.v)
				local dd = dE - tr.d[k]
				if dd < lat and dd > -lat then
					return t
				end
			end
		end
	end
	return nil
end
Planner.firstHit = firstHit

-- Free road ahead (studs) in each lane at the horizon, from where I would be at my speed now.
local function gapsAhead(ego: any, tracks: { Track }): { number }
	local n = samples()
	local me = (ego.base or 0) + ego.vs * P.H
	local g = { 1e4, 1e4, 1e4 }
	for _, tr in tracks do
		if tr.kind == "traffic" then
			local s, d = tr.s[n], tr.d[n]
			local lane = laneOf(d)
			local gap = s - tr.hl - (me + EGO_HL)
			if gap > -12 and gap < g[lane] then
				g[lane] = math.max(0, gap)
			end
		end
	end
	return g
end
Planner.gapsAhead = gapsAhead

-- The lane centre ahead of d in the direction of vd (a lane change under way), or nil.
local function heading(d: number, vd: number): (number?, number?)
	if math.abs(vd) < 2 then
		return nil, nil
	end
	local nearest = laneOf(d)
	if math.abs(d - LANES[nearest]) < 1.5 then
		return nil, nil
	end
	if vd > 0 then
		for L = 1, 3 do
			if LANES[L] > d + 0.5 then
				return L, L - 1
			end
		end
	else
		for L = 3, 1, -1 do
			if LANES[L] < d - 0.5 then
				return L, L + 1
			end
		end
	end
	return nil, nil
end

-- LANE TIMELINE (the decision; users: "weaving shouldnt brake much", "use boost"): for one speed
-- profile, which lane the car is in at each sample over the horizon, moving one lane at a time (a
-- change takes CHANGE_T and needs both lanes free all through it), never in a lane a car blocks at
-- that time (within the clearances of my car along the road). Returns: a path to the horizon exists,
-- the furthest sample any path reached, the lane of the first move (the lane it is in = stay), the
-- path's cost (lane changes, the lane's open road past the horizon).
local function laneSearch(prof: any, ego: any, tracks: { Track }, gaps: { number }, prefLane: number?): (boolean, number, number, number)
	local n = samples()
	local DT = P.DT
	local base = ego.base or 0
	local blocked = { table.create(n, false), table.create(n, false), table.create(n, false) }
	for k = 2, n do
		local t = (k - 1) * DT
		local sE = base + sAt(prof, t)
		local vsE = vAt(prof, t)
		for _, tr in tracks do
			local ds = tr.s[k] - sE
			local closing = if ds > 0 then vsE - tr.v else tr.v - vsE
			local lon = EGO_HL + tr.hl + P.M_LON + P.M_LON_T * math.max(0, closing)
			if ds < lon and ds > -lon then
				local d = tr.d[k]
				local reach = EGO_HW + tr.hw + P.M_LAT + P.M_LAT_V * math.abs(vsE - tr.v)
				for L = 1, 3 do
					local dd = d - LANES[L]
					if dd < reach and dd > -reach then
						blocked[L][k] = true
					end
				end
			end
		end
	end
	local INF = math.huge
	local cost = { table.create(n, INF), table.create(n, INF), table.create(n, INF) }
	local first = { table.create(n, 0), table.create(n, 0), table.create(n, 0) }
	local function relax(L: number, k: number, c: number, f: number)
		if c < cost[L][k] then
			cost[L][k] = c
			first[L][k] = f
		end
	end
	-- the start: settled in its lane, or part way through a lane change (on to the new lane, or back)
	local dest, orig = heading(ego.d, ego.vd)
	local lane0 = laneOf(ego.d)
	if dest and orig and orig >= 1 and orig <= 3 then
		local function arrive(L: number, other: number, speedAcross: number, extra: number)
			local steps = math.max(1, math.ceil(math.abs(LANES[L] - ego.d) / math.max(speedAcross, 8) / DT))
			for j = 2, math.min(1 + steps, n) do
				if blocked[L][j] or blocked[other][j] then
					return
				end
			end
			relax(L, math.min(1 + steps, n), extra, L)
		end
		arrive(dest, orig, math.abs(ego.vd), 0)
		arrive(orig, dest, 8, P.W_REVERSE * math.abs(ego.vd) / 4 + P.W_CHANGE)
		lane0 = dest
	else
		cost[lane0][1] = 0
		first[lane0][1] = lane0
	end
	local m = math.max(1, math.ceil(P.CHANGE_T / DT))
	for k = 1, n - 1 do
		for L = 1, 3 do
			local c = cost[L][k]
			if c < INF then
				local f = first[L][k]
				if not blocked[L][k + 1] then
					relax(L, k + 1, c, f)
				end
				for _, L2 in { L - 1, L + 1 } do
					if L2 >= 1 and L2 <= 3 then
						local k2 = math.min(k + m, n)
						local ok = true
						-- (a smooth change is in the old lane's way for its first ~2/3 and in the new
						-- lane's for its last ~2/3: quintic past a quarter / three quarters of the way)
						for j = k + 1, k2 do
							local u = (j - k) / m
							if (u <= 0.66 and blocked[L][j]) or (u >= 0.34 and blocked[L2][j]) then
								ok = false
								break
							end
						end
						if ok then
							relax(L2, k2, c + P.W_CHANGE, if k == 1 then L2 else f)
						end
					end
				end
			end
		end
	end
	local reach, bestL, bestC = 1, lane0, INF
	for k = n, 1, -1 do
		for L = 1, 3 do
			if cost[L][k] < INF then
				reach = math.max(reach, k)
			end
		end
	end
	for L = 1, 3 do
		local c = cost[L][reach]
		if c < INF then
			c += P.W_GAP * math.max(0, 1 - gaps[L] / P.GAP_FULL)
			if prefLane and L ~= prefLane then
				c += P.W_FOLLOW_D
			end
			if c < bestC then
				bestL, bestC = L, c
			end
		end
	end
	local move = if bestC < INF then first[bestL][reach] else lane0
	if move == 0 then
		move = lane0
	end
	return reach >= n, reach, move, bestC
end
Planner.laneSearch = laneSearch

-- ego = { s, base, d, vs, vd, ad?, top, cap, boostMeter, boosting, curve (1/studs ahead) }
-- ctx = { t0, prevDT?, follow? = { track = the lead car's track, gap = studs }, wantSpeed? }
function Planner.plan(_road: any, ego: any, tracks: { Track }, ctx: any): any
	local vs0 = math.max(0, ego.vs)
	local base = ego.base or 0
	-- corner speed: v^2 x curvature under A_CORNER
	local curve = ego.curve or 0
	local vCurve = if curve > 1e-5 then math.sqrt(P.A_CORNER / curve) else math.huge
	local top = math.min(ego.top, vCurve)
	local cap = math.min(ego.cap, vCurve)
	local canBoost = ((ego.boosting and ego.boostMeter > 0.05) or ego.boostMeter >= P.BOOST_MIN) and cap > top + 4
	local want = if canBoost then cap else top
	if ctx.wantSpeed then
		want = math.min(want, ctx.wantSpeed)
	end
	local gaps = gapsAhead(ego, tracks)
	local lane0 = laneOf(ego.d)
	local follow = ctx.follow
	local aUp = P.A_UP * math.clamp(1.15 - vs0 / math.max(ego.top, 1) * 0.6, 0.3, 1)

	-- 1) the lane timeline at the fastest speed a weave exists for (BOOST first while the meter has it)
	local opts: { { number } } = {}
	local vf: number? = nil
	if follow and follow.track then
		local ft = follow.track
		local gapNow = ft.s[1] - base - ft.hl - EGO_HL
		vf = math.clamp(ft.v + (gapNow - follow.gap) * 0.9, 0, if canBoost then cap else top)
		table.insert(opts, { vf :: number, if (vf :: number) > top + 2 then 1 else 0 })
	end
	if canBoost and want > top + 4 then
		table.insert(opts, { want, 1 })
	end
	table.insert(opts, { math.min(top, want), 0 })
	-- tucked in right behind the car ahead in my lane (a little faster than it): boxed in, that is
	-- where a flip over it reaches from
	local aheadV: number? = nil
	do
		local nearest = math.huge
		for _, tr in tracks do
			local gap = tr.s[1] - base
			if tr.kind == "traffic" and gap > 0 and gap < nearest and math.abs(tr.d[1] - ego.d) < 4.5 then
				nearest, aheadV = gap, tr.v
			end
		end
	end
	if aheadV and aheadV + 4 < math.min(top, want) - 2 then
		table.insert(opts, { aheadV + 4, 0 })
	end
	for _, dv in { 0, -25, -50, -90 } do
		local v = math.max(0, math.min(vs0, top) + dv)
		if v < math.min(top, want) - 2 then
			table.insert(opts, { v, 0 })
		end
	end
	if vf then
		local f = vf :: number
		table.sort(opts, function(a, b)
			return math.abs(a[1] - f) < math.abs(b[1] - f)
		end)
	end
	local prefLane = if follow and follow.track then laneOf(follow.track.d[follow.track.n]) else nil
	-- each speed: how far a weave gets before something blocks every lane (all the way = full). The
	-- most road covered by then wins, as long as it is clear for T_MIN s (plans every 0.1 s take care
	-- of what comes after); following the lead car, the speed nearest the follow speed that is clear
	local pick, pickMove, bestScore = nil, lane0, -math.huge
	local longest, longestOpt, longestMove = -1, nil, lane0
	for i, o in opts do
		local prof = { vs0 = vs0, base = base }
		speedProfile(prof, o[1], aUp + (if o[2] == 1 then P.BOOST_UP else 0), P.A_DOWN)
		local full, reach, move = laneSearch(prof, ego, tracks, gaps, prefLane)
		local tReach = (reach - 1) * P.DT
		if tReach > longest then
			longest, longestOpt, longestMove = tReach, o, move
		end
		if tReach >= P.T_MIN or full then
			local score = if vf then -i else sAt(prof, tReach) + (if full then 60 else 0)
			if score > bestScore then
				pick, pickMove, bestScore = o, move, score
			end
		end
	end
	-- boxed in: no speed gets a weave through, or only one well under the wanted speed (stuck behind a
	-- wall of cars all lanes wide: the caller flips over it when it can)
	local boxed = pick == nil or (not vf and (pick :: any)[1] < math.min(top, want) * 0.8)
	if not pick then
		pick, pickMove = longestOpt or opts[#opts], longestMove
	end
	-- the decided move as a planned line: on to / stay in that lane (the quickest smooth lane change)
	local dest = heading(ego.d, ego.vd)
	local dT = LANES[pickMove]
	local decided = nil
	local durations = P.DURATIONS
	for _, T in durations do
		local c = { d0 = ego.d, vd0 = ego.vd, ad0 = ego.ad or 0, dT = dT, T = T, base = base, vs0 = vs0 }
		quintic(c)
		if math.abs(dT - ego.d) <= 1.5 or peakLat(c) <= P.A_LAT or T == durations[#durations] then
			c.boost = pick[2] == 1
			speedProfile(c, pick[1], aUp + (if c.boost then P.BOOST_UP else 0), P.A_DOWN)
			local hit = firstHit(c, tracks)
			if not hit or hit > P.T_HARD then
				decided = c
				c.hitAt = hit
				break
			end
		end
	end
	if decided then
		decided.t0 = ctx.t0
		decided.s0 = ego.s
		decided.boxed = boxed
		decided.lane = pickMove
		decided.dest = dest
		decided.via = "lanes"
		return decided
	end

	-- 2) fallback: every smooth move to this lane or the next ones, cheapest that clears T_HARD
	-- (every speed held to top: a car going faster than that, after BOOST, slows to it)
	local speeds: { { number } } = {}
	table.insert(speeds, { math.min(top, want), 0 })
	if canBoost and want > top + 4 then
		table.insert(speeds, { want, 1 })
	end
	table.insert(speeds, { math.min(vs0, top), 0 })
	table.insert(speeds, { math.clamp(vs0 - 35, 0, top), 0 })
	table.insert(speeds, { math.clamp(vs0 - 80, 0, top), 0 })
	if vf then
		table.insert(speeds, { vf :: number, if (vf :: number) > top + 2 then 1 else 0 })
	end
	-- the speed of the nearest car ahead in each lane (tucking in behind it)
	for lane = 1, 3 do
		local best: Track? = nil
		for _, tr in tracks do
			if tr.kind == "traffic" and laneOf(tr.d[1]) == lane and tr.s[1] > base and (not best or tr.s[1] < best.s[1]) then
				best = tr
			end
		end
		if best and best.v < vs0 - 3 then
			table.insert(speeds, { math.max(0, best.v - 2), 0 })
		end
	end
	local targets = { LANES[lane0] }
	if lane0 > 1 then
		table.insert(targets, LANES[lane0 - 1])
	end
	if lane0 < 3 then
		table.insert(targets, LANES[lane0 + 1])
	end
	local cands = {}
	for _, dT in targets do
		for _, T in P.DURATIONS do
			local c = { d0 = ego.d, vd0 = ego.vd, ad0 = ego.ad or 0, dT = dT, T = T, base = base, vs0 = vs0 }
			quintic(c)
			if math.abs(dT - ego.d) > 1.5 and peakLat(c) > P.A_LAT and T < P.DURATIONS[#P.DURATIONS] then
				continue -- too quick for this sideways distance
			end
			local lane = laneOf(dT)
			for _, sp in speeds do
				local boost = sp[2] == 1
				local cc = table.clone(c)
				cc.boost = boost
				speedProfile(cc, sp[1], aUp + (if boost then P.BOOST_UP else 0), P.A_DOWN)
				local sH = base + sAt(cc, P.H)
				local vAvg = (sH - base) / P.H
				local J = 0
				if follow and follow.track then
					local ft = follow.track
					local n = ft.n
					local spot = ft.s[n] - ft.hl - EGO_HL - follow.gap
					J += P.W_FOLLOW_S * math.abs(sH - spot) / 10
					J += P.W_FOLLOW_D * math.abs(dT - nearestLane(ft.d[n])) / 11
				else
					J += P.W_SPEED * math.max(0, want - vAvg) / 10
				end
				local side = math.abs(dT - ego.d)
				J += P.W_LAT * side / 11 * (1.6 / T)
				if lane ~= lane0 then
					J += P.W_CHANGE
				end
				J += P.W_OFFLANE * math.abs(dT - nearestLane(dT)) / 5.5
				if ctx.prevDT then
					J += P.W_HYST * math.abs(dT - ctx.prevDT) / 11
				end
				J += P.W_GAP * math.max(0, 1 - gaps[lane] / P.GAP_FULL)
				if boost then
					J += P.W_BOOST
				end
				if cc.acc < -5 then
					J += P.W_BRAKE * (-cc.acc / P.A_DOWN) * math.min(1, cc.t1 / 0.6)
				end
				cc.base0 = J
				table.insert(cands, cc)
			end
		end
	end
	table.sort(cands, function(a, b)
		return a.base0 < b.base0
	end)
	-- cheapest first; a late conflict adds to the cost; stop once no base cost can beat the best
	local chosen, bestJ = nil, math.huge
	local latest, latestT = nil, -1
	local checked = 0
	local span = P.H - P.T_HARD
	for _, c in cands do
		if c.base0 >= bestJ then
			break
		end
		checked += 1
		local hit = firstHit(c, tracks)
		local J = c.base0
		if hit and hit <= P.T_HARD then
			if hit > latestT or (hit == latestT and c.acc < (latest and latest.acc or 0)) then
				latest, latestT = c, hit
			end
			continue
		elseif hit then
			local u = (hit - P.T_HARD) / span
			J += P.W_LATE + (P.W_LATE_END - P.W_LATE) * u
		end
		if J < bestJ then
			chosen, bestJ = c, J
			c.cost = J
			c.hitAt = hit
		end
	end
	local boxed = false
	if not chosen then
		boxed = true
		chosen = latest or cands[1]
		chosen.cost = chosen.base0
		chosen.hitAt = latestT
	elseif not follow and sAt(chosen, P.T_HARD) / P.T_HARD < vs0 * P.BOXED_SHARE and vs0 > 40 then
		boxed = true
	end
	chosen.t0 = ctx.t0
	chosen.s0 = ego.s
	chosen.boxed = boxed
	chosen.checked = checked
	chosen.count = #cands
	chosen.via = "fallback"
	return chosen
end

-- Position along / across a track t s after its t0 (linear between samples, straight on after).
local function trackAt(tr: Track, t: number): (number, number)
	local f = t / P.DT
	local k = math.floor(f)
	if k >= tr.n - 1 then
		local last = tr.n
		return tr.s[last] + tr.v * (t - (last - 1) * P.DT), tr.d[last]
	end
	if k < 0 then
		return tr.s[1], tr.d[1]
	end
	local u = f - k
	return tr.s[k + 1] + (tr.s[k + 2] - tr.s[k + 1]) * u, tr.d[k + 1] + (tr.d[k + 2] - tr.d[k + 1]) * u
end
Planner.trackAt = trackAt

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- A ballistic hop (Arcade.flip with an `over` push) from the car's world position and velocity with a
-- flat world push: the flight is straight in the world (the road may bend under it), projected onto the
-- road; clear of every track while low and for FLIP_AFTER s after touchdown, landing on our side.
-- ego.pos / ego.vel: world; ego.sRef: the tracks' s origin; ego.hint: road index.
local function hopClear(road: any, ego: any, tracks: { Track }, push: Vector3, g: number, target: any?): (boolean, number, number)
	local hop = P.HOP
	local tLand = 2 * hop / g
	local V = flat(ego.vel) + push
	local P0 = flat(ego.pos)
	local hint = ego.hint
	local landS, landD, landVs, landVd = 0, 0, 0, 0
	local t = 0.05
	local stop = tLand + P.FLIP_AFTER
	while t <= stop + 1e-6 do
		local h = hop * t - 0.5 * g * t * t
		local sE, dE
		if t <= tLand then
			local s, d, i = road:project(P0 + V * t, hint)
			hint = i
			sE, dE = road:ds(ego.sRef, s), d
			landS, landD = sE, dE
			local _, tx, tz = road:at(s)
			landVs, landVd = V.X * tx + V.Z * tz, -V.X * tz + V.Z * tx
		else
			-- after touchdown: on at that speed, the sideways slide dying out within ~0.3 s
			local u = math.min(t - tLand, 0.3)
			sE = landS + landVs * (t - tLand)
			dE = landD + landVd * (u - u * u / 0.6)
		end
		if t <= tLand + 0.06 and (dE < 2.5 or dE > 28.5) and h < P.FLIP_LOW then
			return false, tLand, landD -- low over the centre line / by the wall
		end
		if t > tLand or h < P.FLIP_LOW then
			for _, tr in tracks do
				if t <= tLand and tr == target and h > 3 then
					continue -- (going up and over it)
				end
				local s, d = trackAt(tr, t)
				-- (after touchdown: room to the car ahead for the speed I close on it; one behind
				-- that I outrun needs none)
				local closing = if s > sE then landVs - tr.v else tr.v - landVs
				local lon = EGO_HL + tr.hl + P.FLIP_MARGIN + (if t > tLand then 2 + 0.2 * math.max(0, closing) else 0)
				if math.abs(s - sE) < lon and math.abs(d - dE) < EGO_HW + tr.hw + P.FLIP_MARGIN then
					return false, tLand, landD
				end
			end
		end
		t += 0.05
	end
	if landD < D_LAND_MIN or landD > D_LAND_MAX then
		return false, tLand, landD
	end
	return true, tLand, landD
end
Planner.hopClear = hopClear

-- The flat world push that puts the car over a track's car at the top of the hop (time tA), or nil
-- when Arcade.flip couldn't give it (PushOverMax, and never past BOOST's top speed that way).
-- aimD: across, the point over it to aim at (default its centre line).
local function pushOver(road: any, ego: any, tr: Track, tA: number, aimD: number?): (Vector3?, number, number)
	local sC, dC = trackAt(tr, tA)
	local targetW = flat(road:world(ego.sRef + sC, aimD or dC))
	local P0, V0 = flat(ego.pos), flat(ego.vel)
	local push = (targetW - (P0 + V0 * tA)) / tA
	local _, tx, tz = road:at(ego.s)
	local pLong = push.X * tx + push.Z * tz
	local pLat = -push.X * tz + push.Z * tx
	local m = push.Magnitude
	if m > 1e-3 then
		local u = push / m
		local allowed = math.min(m, P.PUSH_OVER_MAX, math.max(0, ego.cap - V0:Dot(u)))
		if allowed < m * 0.97 then
			return nil, pLong, pLat
		end
	end
	return push, pLong, pLat
end

-- The road may bend under the hop (the car flies straight and lands still pointing the old way, the
-- flight check above sees where it comes down): at most FLIP_TURN radians of bend over the flight,
-- so it lands near enough along the road to drive on (a wall of cars in a corner gets flipped too).
local function straightEnough(road: any, ego: any, g: number): boolean
	local reach = (math.max(ego.vs, 0) + P.PUSH_MAX) * (2 * P.HOP / g) + 40
	return road:curvature(ego.s, reach) * reach < P.FLIP_TURN
end

-- BACK FLIP over the car ahead in my lane (user: "backflips are the coolest for a car in front"): the
-- push puts my car over it at the top of the hop; nil when none fits.
function Planner.backFlip(road: any, ego: any, tracks: { Track }, g: number): any
	if not straightEnough(road, ego, g) then
		return nil
	end
	local tA = P.HOP / g
	local base = ego.base or 0
	local best = nil
	for _, tr in tracks do
		local ahead = tr.s[1] - base
		if tr.kind ~= "traffic" or math.abs(tr.d[1] - ego.d) > 4.5 or ahead <= EGO_HL + tr.hl or ahead > 140 then
			continue
		end
		local push, pLong, pLat = pushOver(road, ego, tr, tA)
		if not push or pLong > P.PUSH_MAX or pLong < -P.PUSH_BACK or math.abs(pLat) > 10 then
			continue
		end
		local ok, _, landD = hopClear(road, ego, tracks, push :: Vector3, g, tr)
		if ok and (not best or math.abs(pLong) < math.abs(best.pLong)) then
			best = { kind = "back", fwd = -1, side = 0, push = push, pLong = pLong, pLat = pLat, landD = landD, target = tr }
		end
	end
	return best
end

-- SIDE FLIP over the car beside me (user: "side flipps too for cards on side"): from an outer lane
-- over a car in the middle lane, landing in the other outer lane; nil when none fits. The hop goes
-- as far again past the top as up to it, so the aim over the car is set for the landing: outer ->
-- inner over its centre (lands at ~7), inner -> outer a little short of it (lands at ~25.5, clear
-- of the wall).
function Planner.sideFlip(road: any, ego: any, tracks: { Track }, g: number): any
	if not straightEnough(road, ego, g) then
		return nil
	end
	local tA = P.HOP / g
	local base = ego.base or 0
	local lane = laneOf(ego.d)
	if lane == 2 or math.abs(ego.d - LANES[lane]) > 2.5 then
		return nil
	end
	local landWant = if lane == 1 then 25.5 else 7
	local best = nil
	for _, tr in tracks do
		if tr.kind ~= "traffic" or laneOf(tr.d[1]) ~= 2 or math.abs(tr.s[1] - base) > 30 then
			continue
		end
		local aim = (ego.d + landWant) / 2
		local _, dC = trackAt(tr, tA)
		if math.abs(aim - dC) > tr.hw - 0.5 then
			continue -- the top of the hop would not be over it
		end
		local push, pLong, pLat = pushOver(road, ego, tr, tA, aim)
		if not push or math.abs(pLong) > 18 or math.abs(pLat) > 24 then
			continue
		end
		local ok, _, landD = hopClear(road, ego, tracks, push :: Vector3, g, tr)
		if ok and (not best or math.abs(pLong) < math.abs(best.pLong)) then
			best = { kind = "side", fwd = 0, side = if pLat > 0 then 1 else -1, push = push, pLong = pLong, pLat = pLat, landD = landD, target = tr }
		end
	end
	return best
end

return Planner
