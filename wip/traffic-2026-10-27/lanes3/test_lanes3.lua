-- wip/traffic-2026-10-27/lanes3/test_lanes3.lua (traffic session, 2026-10-27): edit-mode check of
-- the highway bands (all 3 lanes, clusters at random spots) WITHOUT pushing anything. Loads
-- ChaseConfig / RoadNetwork / Traffic from _G.TrafficTestBase (default: this wip copy) over the
-- project's HTTP server, builds + inflates a plan (same seed as the server) and reports:
--   build numbers, empty tours, which highway (band) tours had to be scheduled around conflicts,
--   overlaps over sampled moments, light crossings in red, per-frame cost,
--   and per highway direction: cars per lane, same-lane gaps, gaps between cars / clusters,
--   cluster sizes. With an old (lane 2 only) plan it reports the same so the two compare.
-- Yields between samples so a play test running in the same Studio keeps its frames.
-- Read-only: creates no instances. Run with execute_luau; returns a text report.
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local BASE = _G.TrafficTestBase or "http://127.0.0.1:58761/wip/traffic-2026-10-27/lanes3/src/Shared/"

local function load(name, deps)
	local src = HS:GetAsync(BASE .. name .. ".lua", true)
	local fn, err = loadstring(src, "=" .. name)
	assert(fn, err)
	local fakeScript = { Parent = { WaitForChild = function(_, n)
		return { __fake = n }
	end } }
	setfenv(fn, setmetatable({
		script = fakeScript,
		require = function(m)
			if type(m) == "table" and m.__fake then
				return assert(deps[m.__fake], "missing dep " .. tostring(m.__fake))
			end
			return require(m)
		end,
	}, { __index = getfenv(0) }))
	return fn()
end

local out = {}
local function say(fmt, ...)
	table.insert(out, string.format(fmt, ...))
end

local ChaseConfig = load("ChaseConfig", {})
local RN = load("RoadNetwork", {})
local Traffic = load("Traffic", { ChaseConfig = ChaseConfig, TrafficCars = require(Shared.TrafficCars), TrafficAtlases = require(Shared.TrafficAtlases) })
local TC = ChaseConfig.Traffic
local SG, ST = TC.Signal, TC.Stop
local HALF = SG.Green + SG.Amber + SG.AllRed
local CYCLE = HALF * 2
say("base %s, Traffic v%s", BASE, tostring(Traffic.Version))

-- 1. build + inflate (the build yields every 10 ms by itself)
local wire, info = Traffic.build(RN)
local cl = info.clusters or {}
say("build %.2f s CPU (%.2f s wall): %d cars (%d express in %d tours), %d tours (%d empty, share %.3f), conflicts %d, forced turns %d, mismatches %d, light stops %d, sign stops %d, period err %.4f; clusters 1/2/3 = %d / %d / %d",
	info.seconds, info.wall or 0, info.cars, info.expressCars, info.expressTours, info.tours, info.droppedTours, info.droppedShare,
	info.conflicts, info.forcedTurns, info.mismatches, info.stopsAtLights, info.stopSigns, info.periodError, cl[1] or 0, cl[2] or 0, cl[3] or 0)
local dbg = Traffic.lastDebug
if dbg then
	for ti, d in dbg.drops do
		local reasons = {}
		for r, n in d.why do
			table.insert(reasons, r .. " x" .. n)
		end
		say("  EMPTY tour %d: %.0f lane studs, express %s, %d boundaries: %s", ti, d.len, tostring(d.express), d.nb, table.concat(reasons, "; "))
	end
	for ti, d in dbg.tours do
		if d.express then
			say("  band tour %d: %.0f lane studs, %d boundaries (0 = cars anywhere), %d slots", ti, d.len, d.nb, d.n)
		end
	end
end
local plan = Traffic.inflate(RN, wire)
say("inflate: %d cars, wire %d bytes", #plan.cars, #HS:JSONEncode(wire))
task.wait()

-- which wire tours are highway tours: a band car carries its own offset (c[7]); an old plan's
-- express tours have the short headway
local isBand, isOldExpress = {}, {}
for i, w in wire.tours do
	for _, c in w.cars do
		if c[7] ~= nil then
			isBand[i] = true
			break
		end
	end
	if not isBand[i] and w.h < CYCLE / 4 then
		isOldExpress[i] = true
	end
end

-- 2. overlaps over sampled moments
local rng = Random.new(7)
local overlaps, worst = 0, {}
local CELL = 30
for _ = 1, 160 do
	local t = rng:NextNumber() * 7200
	local cells, poses = {}, {}
	for _, car in plan.cars do
		local cf = Traffic.state(car, t)
		poses[car.id] = cf
		local key = math.floor(cf.X / CELL) .. "," .. math.floor(cf.Z / CELL)
		cells[key] = cells[key] or {}
		table.insert(cells[key], car)
	end
	for _, car in plan.cars do
		local cf = poses[car.id]
		local cx, cz = math.floor(cf.X / CELL), math.floor(cf.Z / CELL)
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, other in cells[(cx + dx) .. "," .. (cz + dz)] or {} do
					if other.id > car.id then
						local cf2 = poses[other.id]
						if (cf2.Position - cf.Position).Magnitude < 26 and Traffic.overlap(cf, Vector2.new(car.width / 2, car.length / 2), cf2, Vector2.new(other.width / 2, other.length / 2)) then
							overlaps += 1
							if #worst < 8 then
								table.insert(worst, string.format("t=%.1f car %d (tour %d off %s) x car %d (tour %d off %s) at (%.0f, %.0f)", t, car.id, car.tour.index, tostring(car.off), other.id, other.tour.index, tostring(other.off), cf.X, cf.Z))
							end
						end
					end
				end
			end
		end
	end
	task.wait()
end
say("overlaps: %d in 160 samples", overlaps)
for _, w in worst do
	say("  %s", w)
end

-- 3. light crossings in red (the street tours: unchanged rules)
local function lightAt(t, phase, offset)
	local u = (t + offset - phase * HALF) % CYCLE
	if u < SG.Green then
		return "Green", u
	elseif u < SG.Green + SG.Amber then
		return "Amber", u - SG.Green
	end
	return "Red", u
end
local crossings, redCross, signShort = 0, 0, 0
for _, tour in plan.tours do
	for _, car in plan.cars do
		if car.tour == tour then
			for _, tr in tour.trans or {} do
				if tr.ctl then
					local leave = tour.ct[tr.dep]
					local wait = tour.ct[tr.dep] - tour.ct[tr.line]
					if car.gap > 0 then
						local s = tour.cs[tr.dep] + car.gap
						local i = 1
						while i < tour.nV - 1 and tour.cs[i + 1] <= s do
							i += 1
						end
						local f = (s - tour.cs[i]) / math.max(1e-6, tour.cs[i + 1] - tour.cs[i])
						leave = tour.ct[i] + (tour.ct[i + 1] - tour.ct[i]) * f
					end
					local tLeave = leave - tour.o - car.slot * tour.h + car.lag
					if tr.ctl == "signal" then
						crossings += 1
						local st, u = lightAt(tLeave, tr.phase, tr.offset)
						if st == "Red" or (st == "Amber" and u > ST.AmberGrace + 0.05) then
							redCross += 1
						end
					elseif car.k == 0 and wait < ST.SignWait - 1e-3 then
						signShort += 1
					end
				end
			end
		end
	end
end
say("light crossings %d: red %d; short stop-sign stops %d", crossings, redCross, signShort)
task.wait()

-- 4. highway directions: each band (or old express) tour at t = 0, cars along its loop
local function arcAt(car, t)
	local tour = car.tour
	local tau = (t - car.lag + tour.o + car.slot * tour.h) % tour.T
	local ct, cs, vs = tour.ct, tour.cs, tour.vs
	local lo, hi = 1, tour.nV - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if ct[mid] <= tau then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local i = lo
	local t0, t1 = ct[i], ct[i + 1]
	local seg = cs[i + 1] - cs[i]
	local s
	if seg < 1e-6 or t1 <= t0 then
		s = cs[i]
	else
		local dt, Dt = tau - t0, t1 - t0
		local v0, v1 = vs[i], vs[i + 1]
		s = cs[i] + math.clamp(v0 * dt + (v1 - v0) * dt * dt / (2 * Dt), 0, seg)
	end
	return (s - car.gap) % tour.L
end
local function stats(list)
	table.sort(list)
	local n = #list
	if n == 0 then
		return "-"
	end
	local sum = 0
	for _, v in list do
		sum += v
	end
	return string.format("min %.0f / median %.0f / mean %.0f (n %d)", list[1], list[(n + 1) // 2], sum / n, n)
end
local laneCount, sameLane, nextCar, clusterGap, clusterSizes = {}, {}, {}, {}, {}
local sameLaneSingles = 0
local loopLen = 0
for ti, w in wire.tours do
	if isBand[ti] or isOldExpress[ti] then
		local tour = plan.tours[ti]
		loopLen += tour.L
		local cars = {}
		for _, car in plan.cars do
			if car.tour == tour then
				table.insert(cars, { s = arcAt(car, 0), off = math.floor((car.off or 0) + 0.5), len = car.length })
			end
		end
		table.sort(cars, function(a, b)
			return a.s < b.s
		end)
		local byLane = {}
		for _, c in cars do
			laneCount[c.off] = (laneCount[c.off] or 0) + 1
			byLane[c.off] = byLane[c.off] or {}
			table.insert(byLane[c.off], c)
		end
		-- same lane: bumper to bumper to the car ahead in that lane (round the loop)
		for _, list in byLane do
			for i, c in list do
				local nx = list[i % #list + 1]
				local d = (nx.s - c.s) % tour.L
				if #list > 1 then
					table.insert(sameLane, d - (c.len + nx.len) / 2)
				end
			end
		end
		-- any lane: centre to centre to the next car; clusters = cars within 40 studs of the one behind
		local cluster, groups = {}, {}
		for i, c in cars do
			local nx = cars[i % #cars + 1]
			local d = (nx.s - c.s) % tour.L
			table.insert(nextCar, d)
			table.insert(cluster, c)
			if d > 40 or i == #cars then
				clusterSizes[#cluster] = (clusterSizes[#cluster] or 0) + 1
				table.insert(clusterGap, d)
				table.insert(groups, cluster)
				cluster = {}
			end
		end
		-- two single cars in a row (round the loop) in one lane: the user's "2 cars behind each other"
		for i, gr in groups do
			local nx = groups[i % #groups + 1]
			if #groups > 1 and #gr == 1 and #nx == 1 and gr[1].off == nx[1].off then
				sameLaneSingles += 1
			end
		end
		task.wait()
	end
end
local lanes = {}
for off, n in laneCount do
	table.insert(lanes, string.format("offset %+d: %d", off, n))
end
table.sort(lanes)
say("highway tours: %.0f studs of loop; cars per lane (offset from the band's middle / lane 2): %s", loopLen, table.concat(lanes, ", "))
say("  same-lane gaps (bumper to bumper): %s", stats(sameLane))
say("  next car any lane (centre to centre): %s", stats(nextCar))
say("  between clusters (front of one to the next, centre to centre): %s", stats(clusterGap))
local cs = {}
for size, n in clusterSizes do
	table.insert(cs, size .. ": " .. n)
end
table.sort(cs)
say("  clusters by size (cars within 40 studs): %s", table.concat(cs, ", "))
say("  two single cars in a row in one lane: %d", sameLaneSingles)

-- 5. per-frame cost: Traffic.state for every car over 300 frames, Traffic.query r32
do
	local t = 1000
	local calls = 0
	local c0 = os.clock()
	for f = 1, 300 do
		t += 1 / 60
		for _, car in plan.cars do
			Traffic.state(car, t)
			calls += 1
		end
		if f % 30 == 0 then
			task.wait()
		end
	end
	local perCar = (os.clock() - c0) / calls * 1e6
	local qrng = Random.new(3)
	local q0 = os.clock()
	local found = 0
	for i = 1, 1000 do
		local car = plan.cars[qrng:NextInteger(1, #plan.cars)]
		local cf = Traffic.state(car, t + i * 0.05)
		found += #Traffic.query(plan, cf.Position + Vector3.new(qrng:NextNumber(-10, 10), 0, qrng:NextNumber(-10, 10)), 32, t + i * 0.05)
	end
	say("per frame: Traffic.state %.2f us per car (%d cars = %.3f ms for all); Traffic.query r32 %.1f us (%.1f found)", perCar, #plan.cars, perCar * #plan.cars / 1000, (os.clock() - q0) / 1000 * 1e6, found / 1000)
end
return table.concat(out, "\n")
