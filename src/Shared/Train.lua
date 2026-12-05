--!strict
--[[
	Train (2026-11-21, user: "also add a train on the traintracks -> train cant be device intensiuve or be hit off tracks
	either"): the freight train's timetable and its contact maths. Pure: the same answers on the server and every client
	from the same server time and the same traffic plan, so nothing is replicated (like Shared/Traffic and Shared/Peds).
	Every number is in Shared/TrainConfig; the design contract is backups\2026-11-21-train\SPEC.md (section 2).

	How it works
	  * One train shuttles on the straight track at x = Track.X. Its place is the z of its SOUTH end; it covers
	    [z - Length, z]. Ends: ZN = NorthStop + Length (standing at the north end), ZS = SouthStop.
	  * Trip k = floor((t - Phase) / Period), any integer. Even k runs south (dir 1, ZN -> ZS), odd k north (dir -1).
	    It may leave at t0 = Phase + k * Period plus a delay, takes Travel s on a trapezoid profile (Accel up to Cruise,
	    Cruise, Accel down; a triangle if the run were too short for Cruise) and stands at the far end until trip k + 1
	    leaves. A trip's delay depends on k and the traffic plan only, so anyone can work out any moment without history.
	  * delay(k) = the least n * Delay.Step in [0, Delay.Max] for which no traffic car is in the zone of a crossing with
	    `traffic = true` while the train is over it (leading end at the near edge cz -/+ (w/2 + Gates.Edge) until the
	    trailing end has left the far edge, Traffic.Margin s either side). None free: Delay.Max (Train.delay says so).
	  * The cars' blocked times come from a one-time scan in Train.new (as Peds.buildBlocks, but by sampling, as the
	    contract asks): a car's place depends only on tau = (t - lag + tour.o + slot * tour.h) % tour.T, so per (crossing,
	    tour, distinct gap / off among that tour's cars) a probe car (slot 0, lag 0) is stepped through one whole period
	    with Traffic.at every Traffic.Sample s, each edge bisected to Traffic.Refine s (widened: the last sample outside
	    to the first outside again). Tours whose polyline never comes within the zone (grown by the tour's largest
	    sideways offset) are skipped. Each car's real blocked times = those tau stretches shifted by
	    lag - tour.o - slot * tour.h, repeating every T; per (crossing, tour) they are merged into one sorted list.
	    delay(k) is then interval arithmetic on those lists (no sampling per trip, no tables made).

	Choices the contract left open (they matter to callers):
	  * Train.at returns k = floor((t - Phase) / Period) also while trip k has not left yet (the train then stands at
	    trip k's start end, v = 0; dir is trip k's).
	  * Train.window returns (math.huge, math.huge) when trip k's leading end never reaches the crossing's near edge, or
	    the crossing lies wholly behind the train (the Desert road at z 800 on both trips); tOut = math.huge if the
	    trailing end never clears its far edge. A crossing the train would START on (near edge behind the leading end at
	    departure) gets tIn = depart: not supported, and asserted out for every entry of TrainConfig.Crossings.
	  * Train.gate's third value: the tIn of the pass it is warning for (the earliest, if two overlap); while not
	    warning, the next tIn among trip k - 1 .. k + 1 still to come, math.huge if none.
	  * Train.contact when there is no hit: (false, side, 0, false); side is still the box's side.
	  * Train.respond: "car" = depth rule (OutMin + OutPerStud x depth, at most OutMax) and SideCarry; in front of a
	    moving train max(that, FrontShove) and FrontCarry. "cop" = Police.Out / Police.Carry, "foot" = OnFoot.Out /
	    OnFoot.Carry, front or not. carry = share x |v|, so 0 while the train stands: apply the "along" rule only when
	    carry > 0 (else a car driving the other way along a standing train would be stopped dead). vx, vz are not used
	    (the callers compare their own velocity with the two minimums).
	  * os.clock is read only by the build's slicer (when to hand the frame back), never for a result.

	API (the contract the callers code against: several return values, no tables made in the hot calls)
	  Train.Config                                   TrainConfig
	  Train.ZN, Train.ZS, Train.Travel               numbers (also Train.Distance, Train.Ramp = s of each accel / brake)
	  Train.new(trafficPlan: any?) -> tt             builds the blocked-time tables (yields in slices when it can);
	                                                 cached per plan; nil plan = every delay 0
	  Train.at(tt, t) -> (z, v, dir, k)              south end's z, signed velocity along +Z (0 standing), dir, trip index
	  Train.trip(tt, k) -> (depart, arrive, dir)     cached for the last Build.TripCache trips
	  Train.reach(tt, k, zLead) -> t                 the LEADING end of trip k at zLead (clamped to depart .. arrive)
	  Train.window(tt, k, cz, w) -> (tIn, tOut)      leading end at the near edge; trailing end has left the far edge
	  Train.gate(tt, t, cz, w) -> (warning, arm, tIn)    lamps / bell on; 0 up .. 1 down; see above
	  Train.contact(px, pz, ex, ez, py, z, v, dir) -> (hit, side, depth, front)
	  Train.respond(vx, vz, side, depth, front, v, kind) -> (outSpeed, carry)
	Test hooks: Train.delay(tt, k) -> (delay, forced) (worked out afresh); tt.blocks[i] = the merged blocked lists of the
	i-th traffic crossing ({ T, iv = { a, b, ... }, tour }), tt.stats = { calls (Traffic.at), tours, groups, intervals }.
]]

local TrainConfig = require(script.Parent:WaitForChild("TrainConfig"))

local Train = {}
Train.Config = TrainConfig

local C = TrainConfig
local TK, G, TR, CT, PO, DL, BU = C.Track, C.Gates, C.Traffic, C.Contact, C.Police, C.Delay, C.Build
local floor, ceil, sqrt, abs, min, max = math.floor, math.ceil, math.sqrt, math.abs, math.min, math.max
local HUGE = math.huge
local EPS = 1e-9 -- float residue only (whole delay steps, a flat segment)

local L = C.Length
local TX = TK.X
local HW = C.HalfWidth
local TOP = TK.RailY + C.Height + CT.TopClear -- a box centred higher than this flies over the train
local ZN = TK.NorthStop + L
local ZS = TK.SouthStop
local DIST = ZS - ZN
local ACC = C.Accel
local PERIOD, PHASE = C.Period, C.Phase
local STEP, DMAX = DL.Step, DL.Max
local NSTEPS = floor(DMAX / STEP + EPS)
local MARGIN = TR.Margin
local WARN, ARM_DELAY, ARM_TIME, CLEAR = G.Warn, G.ArmDelay, G.ArmTime, G.ClearAfter
local CACHE = BU.TripCache

-- The profile: up at Accel to the peak speed, the peak, down at Accel (a triangle when the run is too short for Cruise).
local VP = min(C.Cruise, sqrt(ACC * DIST))
local TA = VP / ACC
local DA = VP * VP / (2 * ACC)
local TC = max((DIST - 2 * DA) / VP, 0)
local TRAVEL = 2 * TA + TC

Train.ZN, Train.ZS, Train.Travel = ZN, ZS, TRAVEL
Train.Distance, Train.Ramp = DIST, TA

-- distance s from the trip's start and speed, u s after it left
local function profile(u: number): (number, number)
	if u <= 0 then
		return 0, 0
	elseif u >= TRAVEL then
		return DIST, 0
	elseif u < TA then
		return 0.5 * ACC * u * u, ACC * u
	elseif u <= TA + TC then
		return DA + VP * (u - TA), VP
	end
	local r = TRAVEL - u
	return DIST - 0.5 * ACC * r * r, ACC * r
end

-- its exact inverse: s after it left at distance s (clamped to 0 .. Travel)
local function invProfile(s: number): number
	if s <= 0 then
		return 0
	elseif s >= DIST then
		return TRAVEL
	elseif s < DA then
		return sqrt(2 * s / ACC)
	elseif s <= DIST - DA then
		return TA + (s - DA) / VP
	end
	return TRAVEL - sqrt(2 * (DIST - s) / ACC)
end

-- trip k's direction: even k south (1), odd north (-1); k - 2 * floor(k / 2) is 0 / 1 for negative k too
local function dirOf(k: number): number
	return if k - 2 * floor(k / 2) == 0 then 1 else -1
end

-- distances from the trip's start at which the leading end reaches the crossing's near edge (sIn) and the trailing end
-- has left its far edge (sOut)
local function spans(dir: number, cz: number, w: number): (number, number)
	local half = w / 2 + G.Edge
	if dir == 1 then
		return cz - half - ZN, cz + half + L - ZN -- (leading = south end z; trailing = north end z - Length)
	end
	return ZS - (cz + half + L), ZS - (cz - half) -- (leading = north end z - Length; trailing = south end z)
end

-- The crossings with traffic, with the offsets from departure of their "over it" stretch per direction.
type Cross = { z: number, w: number, zone: number, in1: number, out1: number, inN: number, outN: number }
local TCROSS: { Cross } = {}
for _, cr in C.Crossings do
	for _, dir in { 1, -1 } do
		local sIn, sOut = spans(dir, cr.z, cr.w)
		assert(sIn >= 0 and sOut <= DIST, ("[Train] the train standing at an end would be over the crossing at z %s"):format(tostring(cr.z)))
	end
	if cr.traffic then
		local a1, b1 = spans(1, cr.z, cr.w)
		local aN, bN = spans(-1, cr.z, cr.w)
		table.insert(TCROSS, {
			z = cr.z,
			w = cr.w,
			zone = cr.w / 2 + TR.ZonePast,
			in1 = invProfile(a1),
			out1 = invProfile(b1),
			inN = invProfile(aN),
			outN = invProfile(bN),
		})
	end
end

assert(TRAVEL + DMAX < PERIOD, ("[Train] Travel %.2f + Delay.Max %.2f must be under Period %.2f"):format(TRAVEL, DMAX, PERIOD))
-- (Train.gate looks at trip k - 1 .. k + 1 only)
assert(WARN < PERIOD and CLEAR + ARM_TIME <= PERIOD, "[Train] Gates.Warn / ClearAfter + ArmTime must be under Period")
assert(CACHE >= 3, "[Train] Build.TripCache must hold a trip and both neighbours")

-- Build -----------------------------------------------------------------------------------------

-- The scan hands the frame back every Build.Slice s when its thread can yield (as Peds' breathe).
local sliceStart = os.clock()
local function breathe()
	if os.clock() - sliceStart >= BU.Slice and coroutine.isyieldable() then
		task.wait()
		sliceStart = os.clock()
	end
end

-- does segment A -> B (flat) meet the rectangle [x0, x1] x [z0, z1]? (slab clipping)
local function segHitsRect(ax: number, az: number, bx: number, bz: number, x0: number, x1: number, z0: number, z1: number): boolean
	local t0, t1 = 0, 1
	local dx, dz = bx - ax, bz - az
	if abs(dx) < EPS then
		if ax < x0 or ax > x1 then
			return false
		end
	else
		local u0, u1 = (x0 - ax) / dx, (x1 - ax) / dx
		if u0 > u1 then
			u0, u1 = u1, u0
		end
		t0, t1 = max(t0, u0), min(t1, u1)
		if t0 > t1 then
			return false
		end
	end
	if abs(dz) < EPS then
		if az < z0 or az > z1 then
			return false
		end
	else
		local u0, u1 = (z0 - az) / dz, (z1 - az) / dz
		if u0 > u1 then
			u0, u1 = u1, u0
		end
		t0, t1 = max(t0, u0), min(t1, u1)
		if t0 > t1 then
			return false
		end
	end
	return true
end

local function tourNear(tour: any, x0: number, x1: number, z0: number, z1: number): boolean
	if tour.hi.X < x0 or tour.lo.X > x1 or tour.hi.Z < z0 or tour.lo.Z > z1 then
		return false
	end
	local px, pz = tour.px, tour.pz
	for i = 1, tour.nV - 1 do
		if segHitsRect(px[i], pz[i], px[i + 1], pz[i + 1], x0, x1, z0, z1) then
			return true
		end
	end
	return false
end

-- The tau stretches (flat { a, b, ... }, a in [0, T), b may pass T) in which a car of this tour with this gap / off has its
-- centre in the zone: a probe car stepped through one whole period.
local function scan(at: any, tour: any, gap: number, off: number, x0: number, x1: number, z0: number, z1: number, stats: any): { number }
	local probe: any = { id = 0, tour = tour, slot = 0, k = 0, lag = 0, gap = gap, off = off }
	local o, T = tour.o, tour.T
	local function inside(tau: number): boolean
		stats.calls += 1
		local p = at(probe, tau - o).Position
		return p.X >= x0 and p.X <= x1 and p.Z >= z0 and p.Z <= z1
	end
	local n = ceil(T / TR.Sample)
	local step = T / n
	local iv: { number } = {}
	local first = inside(0)
	local prev, prevTau = first, 0
	local openAt = if first then 0 else -1
	for j = 1, n do
		local tau = if j == n then T else j * step
		local now = inside(tau)
		if now ~= prev then
			local lo, hi = prevTau, tau
			while hi - lo > TR.Refine do
				local mid = (lo + hi) * 0.5
				if inside(mid) == prev then
					lo = mid
				else
					hi = mid
				end
			end
			if now then
				openAt = lo -- (widened: from the last moment seen outside)
			elseif openAt >= 0 then
				table.insert(iv, openAt)
				table.insert(iv, hi) -- (to the first moment seen outside again)
				openAt = -1
			end
		end
		prev, prevTau = now, tau
		breathe()
	end
	if openAt >= 0 then
		-- in the zone at the period's end: the stretch runs on into the next period
		if first and #iv >= 2 then
			iv[1], iv[2] = openAt, iv[2] + T -- (joined to the stretch the period began in)
		else
			table.insert(iv, openAt) -- (in it all period long: [0, T]; or it came in at the very end)
			table.insert(iv, T)
		end
	end
	return iv
end

local function makeTT(plan: any): any
	return {
		plan = plan,
		blocks = if plan ~= nil then {} else nil,
		ck = table.create(CACHE, HUGE), -- trip cache: k, departure, forced (no free delay)
		cd = table.create(CACHE, 0),
		cf = table.create(CACHE, false),
		cnext = 1,
		stats = { calls = 0, tours = 0, groups = 0, intervals = 0 },
	}
end

local function build(plan: any): any
	local at = (require(script.Parent:WaitForChild("Traffic")) :: any).at
	sliceStart = os.clock()
	local tt = makeTT(plan)
	local stats = tt.stats
	-- each tour's cars (in plan order) and its largest sideways offset
	local carsOf: { [any]: { any } } = {}
	local spread: { [any]: number } = {}
	for _, car in plan.cars do
		local tour = car.tour
		local list = carsOf[tour]
		if not list then
			list = {}
			carsOf[tour] = list
			spread[tour] = 0
		end
		table.insert(list, car)
		spread[tour] = max(spread[tour], abs(car.off or 0))
	end
	for ci, cr in TCROSS do
		local blocks = {}
		local x0, x1 = TX - TR.ZoneX, TX + TR.ZoneX
		local z0, z1 = cr.z - cr.zone, cr.z + cr.zone
		for _, tour in plan.tours do
			local cars = carsOf[tour]
			local sp = spread[tour] or 0
			if cars and tourNear(tour, x0 - sp, x1 + sp, z0 - sp, z1 + sp) then
				stats.tours += 1
				-- the distinct gap / off pairs among its cars, in plan order
				local gaps: { number }, offs: { number } = {}, {}
				for _, car in cars do
					local g, o = car.gap or 0, car.off or 0
					local seen = false
					for i = 1, #gaps do
						if gaps[i] == g and offs[i] == o then
							seen = true
							break
						end
					end
					if not seen then
						table.insert(gaps, g)
						table.insert(offs, o)
					end
				end
				local T = tour.T
				local raw: { { number } } = {}
				for gi = 1, #gaps do
					stats.groups += 1
					local g, o = gaps[gi], offs[gi]
					local iv = scan(at, tour, g, o, x0, x1, z0, z1, stats)
					if #iv > 0 then
						for _, car in cars do
							if (car.gap or 0) == g and (car.off or 0) == o then
								-- tau = (t - lag + o + slot * h) % T: the car is at tau at t = tau + c0 (mod T)
								local c0 = car.lag - tour.o - car.slot * tour.h
								for j = 1, #iv, 2 do
									local a = (iv[j] + c0) % T
									table.insert(raw, { a, a + iv[j + 1] - iv[j] })
								end
							end
						end
					end
				end
				if #raw > 0 then
					table.sort(raw, function(p, q)
						return p[1] < q[1]
					end)
					local merged: { number } = {}
					for _, r in raw do
						local m = #merged
						if m > 0 and r[1] <= merged[m] then
							merged[m] = max(merged[m], r[2])
						else
							table.insert(merged, r[1])
							table.insert(merged, r[2])
						end
					end
					stats.intervals += #merged // 2
					table.insert(blocks, { T = T, iv = merged, tour = tour.index })
				end
			end
			breathe()
		end
		tt.blocks[ci] = blocks
	end
	return tt
end

local cache: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
local building: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local NONE = makeTT(nil)

function Train.new(trafficPlan: any?): any
	if trafficPlan == nil then
		return NONE
	end
	local plan: any = trafficPlan
	local done = cache[plan]
	if done then
		return done
	end
	if building[plan] and coroutine.isyieldable() then
		-- another thread is building this plan: wait for it
		while building[plan] and not cache[plan] do
			task.wait()
		end
		if cache[plan] then
			return cache[plan]
		end
	end
	building[plan] = true
	local ok, tt = pcall(build, plan)
	building[plan] = nil
	if not ok then
		error(tt, 0)
	end
	cache[plan] = tt
	return tt
end

-- Delays ----------------------------------------------------------------------------------------

-- For a departure at D0 in direction dir: the latest departure time at which a blocked stretch that the train's "over
-- it" window (widened by Margin) meets would be clear of it; -math.huge = the window meets none (D0 is free).
local function blockedUntil(tt: any, D0: number, dir: number): number
	local best = -HUGE
	local all = tt.blocks
	for ci, cr in TCROSS do
		local blocks = all[ci]
		if blocks then
			local uIn = if dir == 1 then cr.in1 else cr.inN
			local uOut = if dir == 1 then cr.out1 else cr.outN
			local w0, w1 = D0 + uIn - MARGIN, D0 + uOut + MARGIN
			for _, b in blocks do
				local T, iv = b.T, b.iv
				for j = 1, #iv, 2 do
					local a, bb = iv[j], iv[j + 1]
					for r = floor((w0 - bb) / T), ceil((w1 - a) / T) do
						local A, B = a + r * T, bb + r * T
						if A < w1 and B > w0 then
							local e = B - uIn + MARGIN -- (the window then starts as this stretch ends)
							if e > best then
								best = e
							end
						end
					end
				end
			end
		end
	end
	return best
end

-- trip k's delay: the least n * Step free, else Delay.Max (forced = true)
local function delayOf(tt: any, k: number): (number, boolean)
	if not tt.blocks then
		return 0, false
	end
	local t0 = PHASE + k * PERIOD
	local dir = dirOf(k)
	local n = 0
	while n <= NSTEPS do
		local e = blockedUntil(tt, t0 + n * STEP, dir)
		if e == -HUGE then
			return n * STEP, false
		end
		local m = ceil((e - t0) / STEP)
		if m > n + 1 and t0 + (m - 1) * STEP >= e then
			m -= 1 -- (float residue in the division)
		end
		n = max(n + 1, m)
	end
	return DMAX, true
end

function Train.delay(tt: any, k: number): (number, boolean)
	return delayOf(tt, k)
end

-- Timetable -------------------------------------------------------------------------------------

function Train.trip(tt: any, k: number): (number, number, number)
	local ck = tt.ck
	for i = 1, CACHE do
		if ck[i] == k then
			local d = tt.cd[i]
			return d, d + TRAVEL, dirOf(k)
		end
	end
	local delay, forced = delayOf(tt, k)
	local i = tt.cnext
	tt.cnext = i % CACHE + 1
	local d = PHASE + k * PERIOD + delay
	ck[i], tt.cd[i], tt.cf[i] = k, d, forced
	return d, d + TRAVEL, dirOf(k)
end

function Train.at(tt: any, t: number): (number, number, number, number)
	local k = floor((t - PHASE) / PERIOD)
	local dep, arr, dir = Train.trip(tt, k)
	if t <= dep then
		return (if dir == 1 then ZN else ZS), 0, dir, k
	elseif t >= arr then
		return (if dir == 1 then ZS else ZN), 0, dir, k
	end
	local s, sp = profile(t - dep)
	if dir == 1 then
		return min(ZN + s, ZS), sp, 1, k
	end
	return max(ZS - s, ZN), -sp, -1, k
end

function Train.reach(tt: any, k: number, zLead: number): number
	local dep, _, dir = Train.trip(tt, k)
	local s = if dir == 1 then zLead - ZN else ZS - L - zLead
	return dep + invProfile(s)
end

function Train.window(tt: any, k: number, cz: number, w: number): (number, number)
	local dep, _, dir = Train.trip(tt, k)
	local sIn, sOut = spans(dir, cz, w)
	if sIn >= DIST or sOut <= 0 then
		return HUGE, HUGE -- (this trip never passes it)
	end
	return dep + invProfile(sIn), if sOut > DIST then HUGE else dep + invProfile(sOut)
end

local function clamp01(x: number): number
	return if x < 0 then 0 elseif x > 1 then 1 else x
end

function Train.gate(tt: any, t: number, cz: number, w: number): (boolean, number, number)
	local k = floor((t - PHASE) / PERIOD)
	local warning, arm, tWarn, tNext = false, 0, HUGE, HUGE
	for kk = k - 1, k + 1 do
		local a, b = Train.window(tt, kk, cz, w)
		if a < HUGE then
			if t >= a - WARN and t < b + CLEAR then
				warning = true
				if a < tWarn then
					tWarn = a
				end
			end
			-- down from Warn - ArmDelay before tIn over ArmTime; up from ClearAfter after tOut over ArmTime
			local p = min(clamp01((t - (a - WARN + ARM_DELAY)) / ARM_TIME), 1 - clamp01((t - (b + CLEAR)) / ARM_TIME))
			if p > arm then
				arm = p
			end
			if a > t and a < tNext then
				tNext = a
			end
		end
	end
	return warning, arm, if warning then tWarn else tNext
end

-- Contact ---------------------------------------------------------------------------------------

function Train.contact(px: number, pz: number, ex: number, ez: number, py: number, z: number, v: number, dir: number): (boolean, number, number, boolean)
	local dx = px - TX
	local side = if dx >= 0 then 1 else -1
	local depth = HW + ex - abs(dx)
	if depth <= 0 or py >= TOP or pz - ez >= z or pz + ez <= z - L then
		return false, side, 0, false
	end
	local front = v ~= 0 and (if dir == 1 then pz > z else pz < z - L)
	return true, side, depth, front
end

function Train.respond(vx: number, vz: number, side: number, depth: number, front: boolean, v: number, kind: string): (number, number)
	local sp = abs(v)
	if kind == "foot" then
		return CT.OnFoot.Out, CT.OnFoot.Carry * sp
	elseif kind == "cop" then
		return PO.Out, PO.Carry * sp
	end
	local out = min(CT.OutMax, CT.OutMin + CT.OutPerStud * max(depth, 0))
	if front then
		return max(out, CT.FrontShove), CT.FrontCarry * sp
	end
	return out, CT.SideCarry * sp
end

return Train
