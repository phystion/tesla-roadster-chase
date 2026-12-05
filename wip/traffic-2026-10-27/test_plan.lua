-- wip/traffic-2026-10-27/test_plan.lua (traffic agent, 2026-10-27): edit-mode check of the v3
-- traffic plan WITHOUT pushing anything: loads the wip modules over the project's HTTP server
-- (injecting their requires), builds and inflates a plan, then checks over sampled times:
--   * no two cars overlap (Traffic.overlap, every pair within 26 studs)
--   * every car crosses a light's line while it is green (or AmberGrace into amber)
--   * a car never stands at a line while its light is green (beyond React + 0.5 s)
--   * stop signs: every leader waits >= SignWait at the line
-- Run with execute_luau (returns a text report). Read-only: creates no instances.
-- Set _G.TrafficTestBase to test another folder (default: the wip copy).
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local BASE = _G.TrafficTestBase or "http://127.0.0.1:58761/wip/traffic-2026-10-27/new/src/Shared/"

local function load(name, deps)
	local src = HS:GetAsync(BASE .. name .. ".lua", true)
	local fn, err = loadstring(src, "=" .. name)
	assert(fn, err)
	local fakeScript = {
		Parent = {
			WaitForChild = function(_, n)
				return { __fake = n }
			end,
		},
	}
	local env = setmetatable({
		script = fakeScript,
		require = function(m)
			if type(m) == "table" and m.__fake then
				return assert(deps[m.__fake], "missing dep " .. tostring(m.__fake))
			end
			return require(m)
		end,
	}, { __index = getfenv(0) })
	setfenv(fn, env)
	return fn()
end

local out = {}
local function say(fmt, ...)
	table.insert(out, string.format(fmt, ...))
end

local ChaseConfig = load("ChaseConfig", {})
local RN = load("RoadNetwork", {})
local Traffic = load("Traffic", {
	ChaseConfig = ChaseConfig,
	TrafficCars = require(Shared.TrafficCars),
	TrafficAtlases = require(Shared.TrafficAtlases),
})
local TC = ChaseConfig.Traffic
local SG, ST = TC.Signal, TC.Stop
local HALF = SG.Green + SG.Amber + SG.AllRed
local CYCLE = HALF * 2

-- 0. the signal rules match the poles in the map
do
	local poles, bad = 0, 0
	local sig = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("StreetFurniture")
	sig = sig and sig:FindFirstChild("Signals")
	for _, m in (sig and sig:GetChildren() or {}) do
		local jn = m:GetAttribute("SignalJunction")
		if jn and RN.Nodes[jn] then
			poles += 1
			local off = RN.signalOffset(jn)
			if not off or math.abs(off - (m:GetAttribute("SignalOffset") or -1)) > 1e-6 then
				bad += 1
			end
			-- the approach a pole serves: its signal heads look at the approaching driver (+d,
			-- towards the approach's far node)
			local head = m:FindFirstChild("SignalHead", true)
			local c = RN.Nodes[jn]
			if head and head:IsA("BasePart") then
				local look = head.CFrame.LookVector * Vector3.new(1, 0, 1)
				local best, bestDot = nil, 0.8
				for _, a in RN.Adjacency[jn] do
					local d = ((RN.Nodes[a.node] - c) * Vector3.new(1, 0, 1)).Unit
					local dot = d:Dot(look.Unit)
					if dot > bestDot then
						best, bestDot = a.node, dot
					end
				end
				local ph = m:GetAttribute("SignalPhase")
				if not best then
					say("  pole at %s: no approach matches its heads", jn)
				elseif RN.signalPhase(jn, best) ~= ph then
					bad += 1
					say("  pole phase differs at %s (pole %s, approach from %s rule %d)", jn, tostring(ph), best, RN.signalPhase(jn, best))
				end
			end
		end
	end
	say("poles %d, offset / phase mismatches %d", poles, bad)
end

-- 1. build + inflate
local t0 = os.clock()
local wire, info = Traffic.build(RN)
say("build %.2f s CPU (%.2f s wall): %d cars (%d express in %d tours), %d tours (%d empty, share %.3f), conflicts %d, forced turns %d, mismatches %d, light stops %d, sign stops %d, period err %.4f",
	info.seconds, info.wall or (os.clock() - t0), info.cars, info.expressCars, info.expressTours, info.tours, info.droppedTours, info.droppedShare,
	info.conflicts, info.forcedTurns, info.mismatches, info.stopsAtLights, info.stopSigns, info.periodError)
local dbg = Traffic.lastDebug
if dbg then
	for ti, d in dbg.drops do
		local reasons = {}
		for r, n in d.why do
			table.insert(reasons, { r, n })
		end
		table.sort(reasons, function(a, b)
			return a[2] > b[2]
		end)
		local txt = {}
		for i = 1, math.min(5, #reasons) do
			table.insert(txt, reasons[i][1] .. " x" .. reasons[i][2])
		end
		say("  EMPTY tour %d: %.0f lane studs, express %s, %d boundaries: %s", ti, d.len, tostring(d.express), d.nb, table.concat(txt, "; "))
	end
	for ti, d in dbg.tours do
		say("  tour %d: %.0f lane studs, express %s, %d boundaries, %d slots, green wait %.1f s", ti, d.len, tostring(d.express), d.nb, d.n, d.greenWait)
	end
end
-- slip roads: sides, curves and how many slip transitions the plan drives
if RN.slipSides then
	local g = Traffic.graph(RN)
	local total, used = 0, 0
	for _, ln in g.lanes do
		if ln.slip then
			total += 1
		end
	end
	for _, w in wire.tours do
		local keys = w.keys
		for i = 1, #keys do
			local a = g.laneByKey[keys[i]]
			local b = g.laneByKey[keys[i % #keys + 1]]
			if a.slip and a.slip.toKey == b.key then
				used += 1
			end
		end
	end
	local sides = {}
	for _, s in RN.slipSides() do
		table.insert(sides, string.format("%s<%s %.0f/%.0f/%.0f", s.node, s.street, s.exit, s.merge, s.reach))
	end
	say("slip sides %d: %s", #sides, table.concat(sides, " "))
	say("slip curves %d; lanes with a slip curve %d, driven in the plan %d", #RN.slipCurves(), total, used)
end
t0 = os.clock()
local plan = Traffic.inflate(RN, wire)
say("inflate %.2f s, %d cars, wire %d bytes", os.clock() - t0, #plan.cars, #HS:JSONEncode(wire))

-- 2. overlaps over sampled times
local rng = Random.new(7)
local overlaps, samples, worst = 0, 0, {}
local CELL = 30
for _ = 1, 160 do
	local t = rng:NextNumber() * 7200
	samples += 1
	local cells = {}
	local poses = {}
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
								table.insert(worst, string.format("t=%.1f car %d (tour %d slot %d k %d) x car %d (tour %d slot %d k %d) at (%.0f, %.0f)",
									t, car.id, car.tour.index, car.slot, car.k, other.id, other.tour.index, other.slot, other.k, cf.X, cf.Z))
							end
						end
					end
				end
			end
		end
	end
end
say("overlaps: %d in %d samples", overlaps, samples)
for _, w in worst do
	say("  %s", w)
end

-- 3. lights and stop signs, per car, from its tour's turn records
local function lightAt(t, phase, offset)
	local u = (t + offset - phase * HALF) % CYCLE
	if u < SG.Green then
		return "Green", u
	elseif u < SG.Green + SG.Amber then
		return "Amber", u - SG.Green
	end
	return "Red", u
end
local crossings, redCross, greenWaits, signShort = 0, 0, 0, 0
local maxHes = 0
local examples, reds = {}, {}
for _, tour in plan.tours do
	local trans = tour.trans
	if trans then
		for _, car in plan.cars do
			if car.tour == tour then
				for _, tr in trans do
					if tr.ctl then
						-- leader-profile times at the line (arrive / leave), shifted to this car
						local arrive, leave = tour.ct[tr.line], tour.ct[tr.dep]
						local shift = -tour.o - car.slot * tour.h + car.lag
						-- a follower reaches the line when its leader is Gap studs past it
						if car.gap > 0 then
							local s = tour.cs[tr.dep] + car.gap
							local i = 1
							while i < tour.nV - 1 and tour.cs[i + 1] <= s do
								i += 1
							end
							local f = (s - tour.cs[i]) / math.max(1e-6, tour.cs[i + 1] - tour.cs[i])
							leave = tour.ct[i] + (tour.ct[i + 1] - tour.ct[i]) * f
							arrive = leave - (tour.ct[tr.dep] - tour.ct[tr.line])
						end
						local tLeave = leave + shift
						local wait = tour.ct[tr.dep] - tour.ct[tr.line]
						if tr.ctl == "signal" then
							crossings += 1
							local st, u = lightAt(tLeave, tr.phase, tr.offset)
							if st == "Red" or (st == "Amber" and u > ST.AmberGrace + 0.05) then
								redCross += 1
								if #reds < 10 then
									table.insert(reds, string.format("red cross: tour %d car %d slot %d k %d at %s (%s %.1f, wait %.1f, leave %.1f)", tour.index, car.id, car.slot, car.k, tr.node, st, u, wait, tLeave % CYCLE))
								end
							end
							if wait > ST.React + 0.5 and car.k == 0 then
								-- hesitation: how long after its green (+ React) a stopped car still stands
								local G0 = (tr.phase * HALF - tr.offset) % CYCLE
								local rel = (tLeave - G0) % CYCLE
								if rel < SG.Green then
									local hes = rel - ST.React
									maxHes = math.max(maxHes, hes)
									if hes > 3 then
										greenWaits += 1
										if #examples < 10 then
											table.insert(examples, string.format("hesitates %.1f s after green: tour %d car %d at %s (wait %.1f)", hes, tour.index, car.id, tr.node, wait))
										end
									end
								end
							end
						elseif car.k == 0 and wait < ST.SignWait - 1e-3 then
							signShort += 1
						end
					end
				end
			end
		end
	end
end
say("light crossings %d: red %d, hesitations > 3 s after green %d (max %.1f s); short stop-sign stops %d", crossings, redCross, greenWaits, maxHes, signShort)
for _, e in reds do
	say("  %s", e)
end
for _, e in examples do
	say("  %s", e)
end

-- 4. density: cars per 1000 studs of lane by road kind (from each car's place at t = 0)
local perKind = {}
for _, car in plan.cars do
	local tour = car.tour
	perKind.all = (perKind.all or 0) + 1
	local cf = Traffic.state(car, 0)
	local _, e = Traffic.nearestOnRoad(Traffic.graph(RN), cf.Position)
	if e then
		perKind[e.kind] = (perKind[e.kind] or 0) + 1
	end
	local _ = tour
end
local parts = {}
for k, n in perKind do
	table.insert(parts, k .. " " .. n)
end
say("cars by road kind at t=0: %s", table.concat(parts, ", "))

-- 5. per-frame cost: Traffic.state for every car over 300 consecutive 60 Hz frames (cached
-- indices, as TrafficController calls it), and Traffic.query (the server's near-miss check)
do
	local t = 1000
	local calls = 0
	local c0 = os.clock()
	for _ = 1, 300 do
		t += 1 / 60
		for _, car in plan.cars do
			Traffic.state(car, t)
			calls += 1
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
	local perQuery = (os.clock() - q0) / 1000 * 1e6
	say("per frame: Traffic.state %.2f us per car (%d cars = %.3f ms per frame for all); Traffic.query r32 %.1f us per call (%.1f cars found on average)", perCar, #plan.cars, perCar * #plan.cars / 1000, perQuery, found / 1000)
end
return table.concat(out, "\n")
