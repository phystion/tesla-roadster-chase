-- train_check.lua: Shared/Train, Shared/TrainConfig and Services/TrainService checked by code (edit mode; nothing is made in
-- the place; the state between calls lives in _G.TrainCheck: `run({ part = "clear" })` drops it).
-- Train, TrainConfig and TrainService come from disk through the relay (http://127.0.0.1:58761/ = the project root),
-- under opts.root (default "backups/2026-11-21-train/stage/"; "" = the real src/). Studio's RoadNetwork / Traffic /
-- ChaseConfig are loaded by loadstring of their .Source with a fake script / require (never a plain require: in edit mode
-- that can return the result cached from before the last push), and a real Traffic.build + inflate is made once and
-- cached in _G.TrainCheck (opts.fresh = true makes it again).
--   local run = loadstring(source)()
--   run({ part = "timetable" })                 compile, Travel + Delay.Max < Period, build cost and slicing,
--                                               determinism, continuity over 40 minutes, reach / window / gate vs at
--   run({ part = "traffic", from = 0, to = 600 })   no traffic car's box in the train's box (grown 1) over [from, to) s of
--                                               the 40 minutes; the zone rule; the scan against the real cars; delays
--   run({ part = "contact" })                   Train.contact / respond on a fake point-mass car (240 Hz, 4 s a case)
--   run({ part = "cops" })                      TrainService on a fake PoliceService and fake chassis tables
-- Returns a report string; lines starting "FAIL" are failures (at most 4 shown per kind, all counted).
local HttpService = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/"
local T0 = 1795000000.37 -- the simulated server clock's start (a non-round moment)
local MINUTES = 40
local GRAVITY = 196.2 -- the place's

local function get(path)
	return (HttpService:GetAsync(BASE .. path .. "?t=" .. tostring(os.clock()), true):gsub("\r", ""))
end

local function deepCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local c = {}
	for k, x in v do
		c[k] = deepCopy(x)
	end
	return c
end

return function(opts)
	opts = opts or {}
	local root = opts.root or "backups/2026-11-21-train/stage/"
	local out, pass, fail = {}, 0, 0
	local shown = {}
	local function check(name, ok, detail)
		if ok then
			pass += 1
		else
			fail += 1
			local kind = name:gsub("[%d%.%-]+", "#")
			shown[kind] = (shown[kind] or 0) + 1
			if shown[kind] <= 4 then
				table.insert(out, "FAIL " .. name .. (if detail ~= nil then " :: " .. tostring(detail) else ""))
			end
		end
	end
	local function note(s)
		table.insert(out, s)
	end
	local function finish()
		table.insert(out, 1, ("%s: %d passed, %d failed"):format(tostring(opts.part), pass, fail))
		return table.concat(out, "\n")
	end
	local slice = os.clock()
	local function breathe()
		if os.clock() - slice > 0.25 then
			task.wait()
			slice = os.clock()
		end
	end

	if opts.part == "clear" then
		_G.TrainCheck = nil
		return "clear: _G.TrainCheck dropped"
	end

	local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")

	-- Studio's modules through loadstring of their Source; their own requires resolved the same way
	local function studioLoader()
		local loaded = {}
		local function load(name)
			local got = loaded[name]
			if got ~= nil then
				return got
			end
			local m = Shared:FindFirstChild(name)
			assert(m and m:IsA("ModuleScript"), "no ModuleScript Shared." .. name)
			local fn, err = loadstring(m.Source, "=" .. name)
			assert(fn, err)
			local parent = {}
			parent.WaitForChild = function(_, n)
				return { __studioModule = n }
			end
			parent.FindFirstChild = parent.WaitForChild
			setfenv(fn, setmetatable({
				script = { Name = name, Parent = parent },
				require = function(x)
					if type(x) == "table" and x.__studioModule then
						return load(x.__studioModule)
					end
					return require(x)
				end,
			}, { __index = getfenv() }))
			local r = fn()
			loaded[name] = r
			return r
		end
		return load
	end

	-- disk modules (under root) with a fake script / require; `mods` = what script.Parent hands out by name
	local srcCache = {}
	local function source(rel)
		if not srcCache[rel] then
			srcCache[rel] = get(root .. rel)
		end
		return srcCache[rel]
	end
	local function loadDisk(rel, name, mods, extra)
		local fn, err = loadstring(source(rel), "=" .. name)
		assert(fn, err)
		local parent = {
			WaitForChild = function(_, n)
				return mods[n] or error(name .. ": no module " .. n)
			end,
			FindFirstChild = function(_, n)
				return mods[n]
			end,
		}
		local env = { script = { Name = name, Parent = parent }, require = function(m)
			return m
		end }
		for k, v in extra or {} do
			env[k] = v
		end
		setfenv(fn, setmetatable(env, { __index = getfenv() }))
		return fn()
	end
	local CFG_REL, TRAIN_REL, SVC_REL = "src/Shared/TrainConfig.lua", "src/Shared/Train.lua", "src/Server/Services/TrainService.lua"
	local function loadConfig()
		local fn, err = loadstring(source(CFG_REL), "=TrainConfig")
		assert(fn, err)
		return fn()
	end
	-- a fresh Train module; its yields are timed (waits: waited, yields, longest stretch between two)
	local function loadTrain(cfg, Traffic, waits)
		waits = waits or { waited = 0, yields = 0, longest = 0, last = os.clock() }
		local fakeTask = setmetatable({
			wait = function()
				local c = os.clock()
				waits.longest = math.max(waits.longest, c - waits.last)
				waits.yields += 1
				task.wait()
				waits.last = os.clock()
				waits.waited += waits.last - c
			end,
		}, { __index = task })
		return loadDisk(TRAIN_REL, "Train", { TrainConfig = cfg, Traffic = Traffic or {} }, { task = fakeTask }), waits
	end

	-- the real traffic plan, once
	local S = _G.TrainCheck
	if not S or opts.fresh then
		local load = studioLoader()
		local RN, Traffic = load("RoadNetwork"), load("Traffic")
		local c = os.clock()
		local wire = Traffic.build(RN)
		local plan = Traffic.inflate(RN, wire)
		S = { RN = RN, Traffic = Traffic, wire = wire, plan = plan, planSeconds = os.clock() - c, traffic = nil }
		local diffs = {}
		for _, name in { "RoadNetwork", "Traffic", "ChaseConfig" } do
			local ok, disk = pcall(get, "src/Shared/" .. name .. ".lua")
			local studio = (Shared[name].Source:gsub("\r", ""))
			if not ok or disk ~= studio then
				table.insert(diffs, name)
			end
		end
		S.studioVsDisk = diffs
		_G.TrainCheck = S
	end
	local RN, Traffic, plan = S.RN, S.Traffic, S.plan
	if #S.studioVsDisk > 0 then
		note("NOTE Studio's source differs from src/ on disk for: " .. table.concat(S.studioVsDisk, ", ") .. " (the plan here is Studio's)")
	end
	note(("traffic plan: %d cars, %d tours (build + inflate %.2f s, made once per _G.TrainCheck)"):format(#plan.cars, #plan.tours, S.planSeconds))

	local cfg = loadConfig()
	local TK, G, CT, PO = cfg.Track, cfg.Gates, cfg.Contact, cfg.Police
	local L, HW = cfg.Length, cfg.HalfWidth
	local TOP = TK.RailY + cfg.Height + CT.TopClear

	-- the timetable used by the traffic part (made by the timetable part, or here untimed)
	local function mainTT()
		if not S.tt then
			local Train = loadTrain(cfg, Traffic)
			S.Train, S.tt = Train, Train.new(plan)
		end
		return S.Train, S.tt
	end

	---------------------------------------------------------------------------------------------------------------------
	if opts.part == "timetable" then
		-- compile
		for _, rel in { CFG_REL, TRAIN_REL, SVC_REL } do
			local fn, err = loadstring(source(rel), "=" .. rel)
			check("compiles: " .. rel, fn ~= nil, err)
		end
		for _, rel in { CFG_REL, TRAIN_REL, SVC_REL } do
			local nonAscii = source(rel):find("[\128-\255]")
			check("ASCII only: " .. rel, nonAscii == nil, nonAscii)
		end

		-- build, timed, in a thread that can yield
		local Train, waits = loadTrain(cfg, Traffic)
		check("Travel + Delay.Max < Period", Train.Travel + cfg.Delay.Max < cfg.Period, ("%.3f + %.2f vs %.2f"):format(Train.Travel, cfg.Delay.Max, cfg.Period))
		note(("profile: ZN %.2f, ZS %.2f, distance %.2f, Travel %.3f s, ramps %.3f s each"):format(Train.ZN, Train.ZS, Train.Distance, Train.Travel, Train.Ramp))
		local done, tt, errm = false, nil, nil
		local c0 = os.clock()
		waits.last = c0
		task.spawn(function()
			local ok, r = pcall(Train.new, plan)
			waits.longest = math.max(waits.longest, os.clock() - waits.last)
			waits.wall = os.clock() - c0
			if ok then
				tt = r
			else
				errm = r
			end
			done = true
		end)
		while not done do
			task.wait()
		end
		check("Train.new on the real plan", tt ~= nil, errm)
		if not tt then
			return finish()
		end
		local cpu = waits.wall - waits.waited
		local st = tt.stats
		note(("build: %.3f s CPU (%.3f s wall), %d yields, longest unsliced stretch %.2f ms; %d Traffic.at calls, %d tours near a traffic crossing, %d gap / off groups, %d merged blocked stretches"):format(cpu, waits.wall, waits.yields, waits.longest * 1000, st.calls, st.tours, st.groups, st.intervals))
		check("build: longest unsliced stretch under 3 x Build.Slice", waits.longest < 3 * cfg.Build.Slice, ("%.2f ms"):format(waits.longest * 1000))
		check("build: it yielded (its thread could)", cpu < cfg.Build.Slice or waits.yields > 0, waits.yields)
		check("build: cached per plan", Train.new(plan) == tt)
		check("Train.new(nil) has no blocks", Train.new(nil).blocks == nil)
		for ci, blocks in tt.blocks do
			local tours, n, share = {}, 0, 0
			for _, b in blocks do
				table.insert(tours, b.tour)
				for j = 1, #b.iv, 2 do
					n += 1
					share += (b.iv[j + 1] - b.iv[j]) / b.T
				end
			end
			note(("traffic crossing #%d: %d tours (%s), %d stretches, blocked %.1f %% of the time summed over tours"):format(ci, #blocks, table.concat(tours, " "), n, 100 * share))
		end

		-- determinism: a second module (its own cache) on the same plan, and a third on a second inflate of the same wire
		local TrainB = loadTrain(cfg, Traffic)
		local ttB = TrainB.new(plan)
		local TrainC = loadTrain(cfg, Traffic)
		local ttC = TrainC.new(Traffic.inflate(RN, S.wire))
		local function sameBlocks(x, y)
			if #x.blocks ~= #y.blocks then
				return false
			end
			for ci, bx in x.blocks do
				local by = y.blocks[ci]
				if #bx ~= #by then
					return false
				end
				for i, b in bx do
					local c = by[i]
					if b.T ~= c.T or b.tour ~= c.tour or #b.iv ~= #c.iv then
						return false
					end
					for j, v in b.iv do
						if c.iv[j] ~= v then
							return false
						end
					end
				end
			end
			return true
		end
		check("determinism: blocked stretches identical (same plan, second module)", sameBlocks(tt, ttB))
		check("determinism: blocked stretches identical (second inflate)", sameBlocks(tt, ttC))
		local rng = Random.new(7)
		local diffs = 0
		local site = G.Sites[1]
		for _ = 1, 2000 do
			local t = T0 + (rng:NextNumber() * 2 - 0.5) * MINUTES * 60
			local z1, v1, d1, k1 = Train.at(tt, t)
			local z2, v2, d2, k2 = TrainB.at(ttB, t)
			local z3, v3, d3, k3 = TrainC.at(ttC, t)
			local w1, a1, i1 = Train.gate(tt, t, site.z, site.w)
			local w2, a2, i2 = TrainB.gate(ttB, t, site.z, site.w)
			if z1 ~= z2 or v1 ~= v2 or d1 ~= d2 or k1 ~= k2 or z1 ~= z3 or v1 ~= v3 or d1 ~= d3 or k1 ~= k3 or w1 ~= w2 or a1 ~= a2 or i1 ~= i2 then
				diffs += 1
			end
		end
		check("determinism: Train.at / gate identical at 2000 random moments", diffs == 0, diffs)

		-- trip parity and negative k
		local _, _, dm1 = Train.trip(tt, -1)
		local _, _, dm2 = Train.trip(tt, -2)
		local _, _, d0 = Train.trip(tt, 0)
		check("trip directions: k 0 south, -1 north, -2 south", d0 == 1 and dm1 == -1 and dm2 == 1, ("%d %d %d"):format(d0, dm1, dm2))

		-- continuity, standing, trips, windows and gates along a stretch of time
		local ZN, ZS, RAMP, TRAVEL = Train.ZN, Train.ZS, Train.Ramp, Train.Travel
		local stats = { steps = 0, trips = 0, passes = 0, gateSteps = 0, overSteps = 0, worstLead = 0, worstTrail = 0, delays = 0, maxDelay = 0, forced = 0 }
		local isCrossing = {}
		for _, cr in cfg.Crossings do
			isCrossing[cr.z] = true
		end
		local function corners(k)
			local dep, arr = Train.trip(tt, k)
			return dep, dep + RAMP, arr - RAMP, arr
		end
		local function cornerIn(k, a, b)
			local c1, c2, c3, c4 = corners(k)
			return (c1 > a and c1 <= b) or (c2 > a and c2 <= b) or (c3 > a and c3 <= b) or (c4 > a and c4 <= b)
		end
		local function tripChecks(k)
			stats.trips += 1
			local dep, arr, dir = Train.trip(tt, k)
			local d2 = Train.trip(tt, k + 1)
			check(("trip %d arrives before trip %d leaves"):format(k, k + 1), arr < d2, ("%.3f vs %.3f"):format(arr, d2))
			local delay, forced = Train.delay(tt, k)
			stats.delays += delay
			stats.maxDelay = math.max(stats.maxDelay, delay)
			if forced then
				stats.forced += 1
			end
			check(("trip %d: departure = t0 + delay"):format(k), dep == cfg.Phase + k * cfg.Period + delay)
			for _, s in G.Sites do
				local half = s.w / 2 + G.Edge
				local a, b = Train.window(tt, k, s.z, s.w)
				if a == math.huge then
					check(("trip %d passes the crossing at z %d"):format(k, s.z), not isCrossing[s.z])
					check(("trip %d: no pass, tOut huge too (z %d)"):format(k, s.z), b == math.huge)
				else
					stats.passes += 1
					check(("trip %d: a pass at z %d is on a listed crossing"):format(k, s.z), isCrossing[s.z] == true)
					local za = Train.at(tt, a)
					local lead = if dir == 1 then za else za - L
					local near = s.z - dir * half
					stats.worstLead = math.max(stats.worstLead, math.abs(lead - near))
					check(("trip %d z %d: leading end at the near edge at tIn"):format(k, s.z), math.abs(lead - near) <= 1e-3, ("%.5f vs %.5f"):format(lead, near))
					check(("trip %d z %d: reach(near edge) = tIn"):format(k, s.z), math.abs(Train.reach(tt, k, near) - a) <= 1e-6)
					check(("trip %d z %d: tIn within the trip"):format(k, s.z), a >= dep and a <= arr)
					if b < math.huge then
						local zb = Train.at(tt, b)
						local trail = if dir == 1 then zb - L else zb
						local far = s.z + dir * half
						stats.worstTrail = math.max(stats.worstTrail, math.abs(trail - far))
						check(("trip %d z %d: trailing end at the far edge at tOut"):format(k, s.z), math.abs(trail - far) <= 1e-3, ("%.5f vs %.5f"):format(trail, far))
						check(("trip %d z %d: tIn < tOut"):format(k, s.z), a < b)
					end
					local e = 1e-3
					local w1, arm1 = Train.gate(tt, a - G.Warn - e, s.z, s.w)
					check(("trip %d z %d: quiet just before tIn - Warn"):format(k, s.z), not w1 and arm1 == 0, ("%s %.3f"):format(tostring(w1), arm1))
					local w2, _, ti2 = Train.gate(tt, a - G.Warn + e, s.z, s.w)
					check(("trip %d z %d: warning from tIn - Warn, for this pass"):format(k, s.z), w2 and ti2 == a)
					local w3, arm3 = Train.gate(tt, a, s.z, s.w)
					check(("trip %d z %d: arms down and warning at tIn"):format(k, s.z), w3 and arm3 == 1, arm3)
					if b < math.huge then
						local w4, arm4 = Train.gate(tt, b, s.z, s.w)
						check(("trip %d z %d: arms down and warning at tOut"):format(k, s.z), w4 and arm4 == 1, arm4)
						local w5, arm5 = Train.gate(tt, b + G.ClearAfter + G.ArmTime + e, s.z, s.w)
						check(("trip %d z %d: quiet after the arms are up"):format(k, s.z), not w5 and arm5 == 0, ("%s %.3f"):format(tostring(w5), arm5))
					end
				end
			end
		end
		local function run(tStart, seconds)
			local dt = 0.05
			local n = math.floor(seconds / dt + 0.5)
			local tp, zp, vp, kp = nil, nil, nil, nil
			local seen = {}
			for j = 0, n do
				local t = tStart + j * dt
				local z, v, dir, k = Train.at(tt, t)
				stats.steps += 1
				if not seen[k] then
					seen[k] = true
					tripChecks(k)
				end
				local dep, arr, tdir = Train.trip(tt, k)
				check("at: dir = the trip's", dir == tdir)
				check("at: z within [ZN, ZS]", z >= ZN and z <= ZS, z)
				if t <= dep then
					check("standing before departure at its start end, exactly", v == 0 and z == (if dir == 1 then ZN else ZS), ("%.6f %.6f"):format(z, v))
				elseif t >= arr then
					check("standing after arrival at its far end, exactly", v == 0 and z == (if dir == 1 then ZS else ZN), ("%.6f %.6f"):format(z, v))
				else
					check("moving: v has the trip's sign", v * dir >= 0)
				end
				if v == 0 then
					check("v = 0 only at an end", z == ZN or z == ZS, z)
				end
				if tp then
					local h = t - tp
					local dz = z - zp
					check(("continuity |dz| <= Cruise dt at +%.2f"):format(t - tStart), math.abs(dz) <= cfg.Cruise * h + 1e-6, ("%.6f in %.4f s"):format(dz, h))
					if not cornerIn(k, tp, t) and not cornerIn(kp, tp, t) then
						local err = math.abs(dz / h - (v + vp) / 2)
						check(("v = dz/dt at +%.2f"):format(t - tStart), err <= 1e-3 * cfg.Cruise, ("%.5f off"):format(err))
					end
				end
				for _, s in G.Sites do
					stats.gateSteps += 1
					local warn, arm, ti = Train.gate(tt, t, s.z, s.w)
					local over = z - L < s.z + s.w / 2 and z > s.z - s.w / 2
					if over then
						stats.overSteps += 1
						check(("gate z %d: arms down and warning while the train is over the road"):format(s.z), warn and arm == 1, ("%s %.3f at +%.2f"):format(tostring(warn), arm, t - tStart))
					end
					if warn then
						check(("gate z %d: warning no more than Warn ahead of its pass"):format(s.z), ti <= t + G.Warn + 1e-9, ti - t)
					end
					if not isCrossing[s.z] then
						check(("gate z %d (no crossing on the run): never warns, arms never move"):format(s.z), not warn and arm == 0)
					end
				end
				tp, zp, vp, kp = t, z, v, k
				breathe()
			end
		end
		run(T0, MINUTES * 60)
		run(cfg.Phase - 300.13, 600) -- (negative trip indices: Luau's % and floor on negatives)
		note(("continuity: %d steps of 0.05 s over %d minutes from %.2f and 10 minutes round Phase; %d trips, %d passes; leading end off its edge at tIn at most %.2e, trailing end at tOut %.2e; %d gate samples, %d of them with the train over a road"):format(stats.steps, MINUTES, T0, stats.trips, stats.passes, stats.worstLead, stats.worstTrail, stats.gateSteps, stats.overSteps))
		note(("delays (these trips, real plan): mean %.2f s, longest %.2f s, %d with no free delay"):format(stats.delays / math.max(stats.trips, 1), stats.maxDelay, stats.forced))
		check("delays: every trip found a free delay on the real plan", stats.forced == 0, stats.forced)

		-- cost of the hot calls on a cached trip
		local N = 100000
		local tc = T0 + 3.3
		Train.at(tt, tc)
		local c1 = os.clock()
		for j = 1, N do
			Train.at(tt, tc + j * 1e-5)
		end
		local atUs = (os.clock() - c1) / N * 1e6
		local c2 = os.clock()
		for j = 1, N do
			Train.gate(tt, tc + j * 1e-5, site.z, site.w)
		end
		local gateUs = (os.clock() - c2) / N * 1e6
		local c3 = os.clock()
		for j = 1, N do
			Train.contact(-560 + j * 1e-6, 0, 3.5, 7.3, 2, 100, 61, 1)
		end
		local conUs = (os.clock() - c3) / N * 1e6
		note(("cost: Train.at %.2f us, Train.gate %.2f us, Train.contact %.2f us a call (cached trips)"):format(atUs, gateUs, conUs))

		S.Train, S.tt = Train, tt
		return finish()
	end

	---------------------------------------------------------------------------------------------------------------------
	if opts.part == "traffic" then
		local Train, tt = mainTT()
		local from, to = opts.from or 0, opts.to or MINUTES * 60
		local tr = S.traffic
		if not tr or opts.reset then
			tr = { steps = 0, moving = 0, overlaps = 0, minSep = math.huge, minSepAt = "", zoneSteps = 0, zoneHits = 0, scanMiss = 0, carSeen = 0, trips = {}, covered = 0 }
			S.traffic = tr
		end
		-- the cars that can come near the track at all (their tour's box within reach of the corridor)
		local PAD = 30
		if not S.corridor then
			local x0, x1 = TK.X - HW - PAD, TK.X + HW + PAD
			local z0, z1 = Train.ZN - L - PAD, Train.ZS + PAD
			local list = {}
			for _, car in plan.cars do
				local tour = car.tour
				if tour.hi.X >= x0 and tour.lo.X <= x1 and tour.hi.Z >= z0 and tour.lo.Z <= z1 then
					table.insert(list, car)
				end
			end
			S.corridor = { cars = list }
		end
		local corridor = S.corridor
		local traffic = {}
		for _, cr in cfg.Crossings do
			if cr.traffic then
				table.insert(traffic, cr)
			end
		end
		local half = HW + 1
		local function separation(cf, car, zc)
			-- SAT on the ground plane: the train's box (grown 1) against the car's; > 0 = apart by at least that
			local p = cf.Position
			local r, f = cf.RightVector, cf.LookVector
			local rl = math.sqrt(r.X * r.X + r.Z * r.Z)
			local fl = math.sqrt(f.X * f.X + f.Z * f.Z)
			local rx, rz = r.X / rl, r.Z / rl
			local fx, fz = f.X / fl, f.Z / fl
			local hw, hl = car.width / 2, car.length / 2
			local tz = L / 2 + 1
			local dx, dz = p.X - TK.X, p.Z - zc
			local best = -math.huge
			-- world X
			best = math.max(best, math.abs(dx) - (half + math.abs(rx) * hw + math.abs(fx) * hl))
			-- world Z
			best = math.max(best, math.abs(dz) - (tz + math.abs(rz) * hw + math.abs(fz) * hl))
			-- the car's right
			best = math.max(best, math.abs(dx * rx + dz * rz) - (hw + math.abs(rx) * half + math.abs(rz) * tz))
			-- the car's look
			best = math.max(best, math.abs(dx * fx + dz * fz) - (hl + math.abs(fx) * half + math.abs(fz) * tz))
			return best
		end
		local function blockedAt(blocks, tourIndex, t)
			for _, b in blocks do
				if b.tour == tourIndex then
					local T, iv = b.T, b.iv
					for j = 1, #iv, 2 do
						local a, bb = iv[j], iv[j + 1]
						local r = math.floor((t - a) / T)
						for rr = r - 1, r do
							if t >= a + rr * T and t <= bb + rr * T then
								return true
							end
						end
					end
				end
			end
			return false
		end
		local dt = 0.1
		local n = math.floor((to - from) / dt + 0.5)
		local localOver, localSteps = 0, 0
		for j = 0, n - 1 do
			local t = T0 + from + j * dt
			local z, v = Train.at(tt, t)
			tr.steps += 1
			localSteps += 1
			if v ~= 0 then
				tr.moving += 1
			end
			local zc = z - L / 2
			for _, r in Traffic.query(corridor, Vector3.new(TK.X, TK.RailY, zc), L / 2 + PAD, t) do
				local y = r.cf.Position.Y
				if y < TK.RailY + cfg.Height + 1 and y + (r.car.height or 5) > TK.RailY - 1 then
					local sep = separation(r.cf, r.car, zc)
					if sep < tr.minSep then
						tr.minSep = sep
						tr.minSepAt = ("+%.1f s, car %d (%s), train z %.1f v %.1f"):format(t - T0, r.car.id, tostring(r.car.model), z, v)
					end
					if sep <= 0 then
						tr.overlaps += 1
						localOver += 1
						check(("no car in the train's box at +%.1f s"):format(t - T0), false, ("car %d %s at %s, %.2f in; train z %.2f v %.2f"):format(r.car.id, tostring(r.car.model), tostring(r.cf.Position), -sep, z, v))
					end
				end
			end
			-- the zone rule and the scan, per traffic crossing
			for ci, cr in ipairs(traffic) do
				local zone = cr.w / 2 + cfg.Traffic.ZonePast
				local k = math.floor((t - cfg.Phase) / cfg.Period)
				local overIt = false
				for kk = k - 1, k + 1 do
					local a, b = Train.window(tt, kk, cr.z, cr.w)
					if a < math.huge and t >= a - cfg.Traffic.Margin and t <= b + cfg.Traffic.Margin then
						overIt = true
					end
				end
				local near = Traffic.query(corridor, Vector3.new(TK.X, TK.RailY, cr.z), cfg.Traffic.ZoneX + zone + 2, t)
				for _, r in near do
					local p = r.cf.Position
					if math.abs(p.X - TK.X) <= cfg.Traffic.ZoneX and math.abs(p.Z - cr.z) <= zone then
						tr.carSeen += 1
						if not blockedAt(tt.blocks[ci], r.car.tour.index, t) then
							tr.scanMiss += 1
							check(("scan: car %d in the zone at +%.1f s is in its blocked stretches"):format(r.car.id, t - T0), false, tostring(p))
						end
						if overIt then
							tr.zoneHits += 1
							check(("zone rule: no car in the zone while the train is over the crossing at +%.1f s"):format(t - T0), false, ("car %d at %s"):format(r.car.id, tostring(p)))
						end
					end
				end
				if overIt then
					tr.zoneSteps += 1
				end
			end
			breathe()
		end
		tr.covered += to - from
		-- delays of the trips that may leave in [from, to)
		local k0 = math.floor((T0 + from - cfg.Phase) / cfg.Period)
		local k1 = math.floor((T0 + to - cfg.Phase) / cfg.Period)
		for k = k0, k1 do
			if not tr.trips[k] then
				local d, forced = Train.delay(tt, k)
				tr.trips[k] = { d = d, forced = forced }
			end
		end
		local cnt, sum, mx, atMax, forced = 0, 0, 0, 0, 0
		for _, x in tr.trips do
			cnt += 1
			sum += x.d
			mx = math.max(mx, x.d)
			if x.d >= cfg.Delay.Max then
				atMax += 1
			end
			if x.forced then
				forced += 1
			end
		end
		check("no car's box in the train's box (grown 1 stud) in this slice", localOver == 0, localOver)
		check("no trip without a free delay (so far)", forced == 0, forced)
		check("the scan's stretches hold every car seen in a zone (so far)", tr.scanMiss == 0, tr.scanMiss)
		check("the zone rule (so far)", tr.zoneHits == 0, tr.zoneHits)
		note(("slice [%d, %d) s: %d steps of %.1f s"):format(from, to, localSteps, dt))
		note(("so far (%d s of the %d minutes, %d near-track cars): %d steps (%d moving), overlaps %d, closest box gap %.2f studs (%s); %d steps with the train over a traffic crossing (+Margin), %d car-in-zone sightings, %d not in the scan's stretches"):format(tr.covered, MINUTES, #corridor.cars, tr.steps, tr.moving, tr.overlaps, tr.minSep, tr.minSepAt, tr.zoneSteps, tr.carSeen, tr.scanMiss))
		note(("delays (trips so far): %d trips, mean %.2f s, longest %.2f s, %d at Delay.Max, %d with no free delay"):format(cnt, sum / math.max(cnt, 1), mx, atMax, forced))
		return finish()
	end

	---------------------------------------------------------------------------------------------------------------------
	-- the moments the fake cases run at (no traffic plan: every delay 0)
	local function moments(Train, tt)
		local k = math.floor((T0 - cfg.Phase) / cfg.Period)
		if k % 2 ~= 0 then
			k += 1
		end
		local depS = Train.trip(tt, k)
		local depN = Train.trip(tt, k + 1)
		return {
			{ name = "south at cruise", t = depS + Train.Ramp + 1 },
			{ name = "north at cruise", t = depN + Train.Ramp + 1 },
			{ name = "standing", t = depS - 10 },
		}, depS
	end
	-- the cases: { name, px, pz, py, vx, vz, hx, hz (heading) } built for a box of half width hw / half length hl
	local function cases(Train, tt, hw, hl)
		local list = {}
		local ms, depS = moments(Train, tt)
		local function proj(hx, hz)
			local hlen = math.sqrt(hx * hx + hz * hz)
			hx, hz = hx / hlen, hz / hlen
			return math.abs(hz) * hw + math.abs(hx) * hl, math.abs(hx) * hw + math.abs(hz) * hl
		end
		local ground = TK.RailY + 2
		for _, m in ms do
			local z, _, dir = Train.at(tt, m.t)
			local mid = z - L / 2
			for _, s in { 1, -1 } do
				for _, speed in { 10, 30, 100, 250 } do
					for _, ang in { { 90, 1 }, { 20, 1 }, { 20, -1 } } do
						local a = math.rad(ang[1])
						local hx, hz = -s * math.sin(a), ang[2] * math.cos(a)
						local ex = proj(hx, hz)
						table.insert(list, { name = ("%s: side %d at %d studs/s, %d deg (%s)"):format(m.name, s, speed, ang[1], if ang[2] == 1 then "+Z" else "-Z"), t = m.t, px = TK.X + s * (HW + ex + 0.25), pz = mid, py = ground, vx = speed * hx, vz = speed * hz, hx = hx, hz = hz, speed = speed })
					end
				end
				local exP = proj(0, 1)
				table.insert(list, { name = ("%s: parked beside, side %d, 0.5 in"):format(m.name, s), t = m.t, px = TK.X + s * (HW + exP - 0.5), pz = mid, py = ground, vx = 0, vz = 0, hx = 0, hz = 1, speed = 0 })
			end
			table.insert(list, { name = m.name .. ": dropped onto its roof", t = m.t, px = TK.X, pz = mid, py = TOP + 4, vx = 0, vz = 0, hx = 0, hz = 1, speed = 0 })
			if m.name ~= "standing" then
				local _, ez = proj(0, 1)
				for _, off in { 0, 1, -1 } do
					local pz = if dir == 1 then z + ez + 2 else z - L - ez - 2
					table.insert(list, { name = ("%s: standing on the track ahead, %d off centre"):format(m.name, off), t = m.t, px = TK.X + off, pz = pz, py = ground, vx = 0, vz = 0, hx = 0, hz = 1, speed = 0 })
				end
			end
		end
		local _, ez = proj(0, 1)
		table.insert(list, { name = "ahead of a train about to leave (centred)", t = depS - 1, px = TK.X, pz = Train.ZN + ez + 1, py = ground, vx = 0, vz = 0, hx = 0, hz = 1, speed = 0 })
		return list, ground, proj
	end

	if opts.part == "contact" then
		local Train = loadTrain(cfg, nil)
		local Ref = loadTrain(cfg, nil)
		local tt, ttRef = Train.new(nil), Ref.new(nil)
		local hw, hl = CT.CarHalfWidth, CT.CarHalfLength
		local list, ground, proj = cases(Train, tt, hw, hl)
		local limit = cfg.Cruise + CT.OutMax + CT.FrontShove
		local dt = 1 / 240
		local worstOut, nCases = 0, 0
		for _, c in list do
			nCases += 1
			local ex, ez = proj(c.hx, c.hz)
			local px, py, pz, vx, vy, vz = c.px, c.py, c.pz, c.vx, 0, c.vz
			local firstHit, outAt, backIn, upward, maxFlat, zSame = nil, nil, false, false, 0, true
			local startFlat = math.sqrt(vx * vx + vz * vz)
			for i = 0, 960 do
				local t = c.t + i * dt
				local z, v, dir = Train.at(tt, t)
				local z2, v2, d2 = Ref.at(ttRef, t)
				if z ~= z2 or v ~= v2 or dir ~= d2 then
					zSame = false
				end
				local hit, side, depth, front = Train.contact(px, pz, ex, ez, py, z, v, dir)
				if hit then
					if not firstHit then
						firstHit = t
					elseif outAt then
						backIn = true
					end
					local outSpeed, carry = Train.respond(vx, vz, side, depth, front, v, "car")
					-- what the callers do: block(-side X, -outSpeed), block(-dir Z, -carry); Y untouched
					if vx * side < outSpeed then
						vx = side * outSpeed
					end
					if vz * dir < carry then
						vz = dir * carry
					end
				elseif firstHit and not outAt then
					outAt = t
				end
				-- gravity and the ground (the fake's own physics)
				vy -= GRAVITY * dt
				if vy > 0 then
					upward = true
				end
				px, py, pz = px + vx * dt, py + vy * dt, pz + vz * dt
				if py <= ground then
					py, vy = ground, 0
				end
				maxFlat = math.max(maxFlat, math.sqrt(vx * vx + vz * vz))
			end
			check(c.name .. ": touched the train", firstHit ~= nil)
			if firstHit then
				local took = (outAt or math.huge) - firstHit
				worstOut = math.max(worstOut, took)
				check(c.name .. ": out of the train's box within 1.0 s", took <= 1.0, took)
				check(c.name .. ": never back in", not backIn)
			end
			check(c.name .. ": never any upward speed", not upward)
			check(c.name .. ": flat speed never above max(start, Cruise + OutMax + FrontShove)", maxFlat <= math.max(startFlat, limit) + 1e-4, maxFlat) -- (1e-4: a Vector3 holds 32-bit floats, so 250 reads 250.0000013)
			check(c.name .. ": the train's z(t) unchanged", zSame)
		end
		-- the functions' corners
		local z, v, dir = 0, 61, 1
		local h1, s1 = Train.contact(TK.X, z - 100, 3.5, 7.3, 2, z, v, dir)
		check("contact: exactly on the centre line leaves by side 1", h1 and s1 == 1)
		local h2 = Train.contact(TK.X + HW + 3.5, z - 100, 3.5, 7.3, 2, z, v, dir)
		check("contact: a box just touching the side is not in", not h2)
		local h3 = Train.contact(TK.X, z - 100, 3.5, 7.3, TOP, z, v, dir)
		check("contact: at RailY + Height + TopClear it flies over", not h3)
		local _, _, _, f4 = Train.contact(TK.X, z + 3, 3.5, 7.3, 2, z, v, 1)
		local _, _, _, f5 = Train.contact(TK.X, z - L - 3, 3.5, 7.3, 2, z, -v, -1)
		local _, _, _, f6 = Train.contact(TK.X, z + 3, 3.5, 7.3, 2, z, 0, 1)
		check("contact: front for both directions, never while standing", f4 and f5 and not f6)
		local o1, c1 = Train.respond(0, 0, 1, 2, false, 0, "car")
		local o2, c2 = Train.respond(0, 0, 1, 20, true, -61, "car")
		local o3, c3 = Train.respond(0, 0, 1, 2, false, 61, "foot")
		local o4, c4 = Train.respond(0, 0, 1, 2, true, 61, "cop")
		check("respond car: OutMin + OutPerStud x depth, no carry standing", o1 == CT.OutMin + 2 * CT.OutPerStud and c1 == 0, ("%.2f %.2f"):format(o1, c1))
		check("respond car in front: at most OutMax or FrontShove, FrontCarry x |v|", o2 == math.max(CT.OutMax, CT.FrontShove) and c2 == CT.FrontCarry * 61, ("%.2f %.2f"):format(o2, c2))
		check("respond foot / cop", o3 == CT.OnFoot.Out and c3 == CT.OnFoot.Carry * 61 and o4 == PO.Out and c4 == PO.Carry * 61)
		note(("contact: %d cases of 4 s at 240 Hz; the slowest out of the box %.3f s after first contact"):format(nCases, worstOut))
		return finish()
	end

	---------------------------------------------------------------------------------------------------------------------
	if opts.part == "cops" then
		local svcSrcOk = loadstring(source(SVC_REL), "=TrainService") ~= nil
		check("TrainService compiles", svcSrcOk)
		if not svcSrcOk then
			return finish()
		end
		-- one fresh TrainService on fakes; returns the service and its fake world
		local function makeService(c)
			local world = { now = T0, copsCalls = 0, hits = {}, cops = {}, beats = {}, warns = {} }
			local TrainM = loadTrain(c, nil)
			local Police = {
				cops = function()
					world.copsCalls += 1
					return world.cops
				end,
				trafficHit = function(_, cop, speed)
					table.insert(world.hits, { cop = cop, t = world.now, speed = speed })
				end,
			}
			local TrafficS = {
				plan = function()
					return nil
				end,
			}
			local sharedFake = {
				WaitForChild = function(_, n)
					return ({ TrainConfig = c, Train = TrainM })[n] or error("no shared module " .. n)
				end,
			}
			local fakeGame = {
				GetService = function(_, n)
					if n == "RunService" then
						return { Heartbeat = { Connect = function(_, fn)
							table.insert(world.beats, fn)
							return { Disconnect = function() end }
						end } }
					elseif n == "ReplicatedStorage" then
						return { WaitForChild = function(_, x)
							assert(x == "Shared")
							return sharedFake
						end }
					end
					return game:GetService(n)
				end,
			}
			local fakeWorkspace = { GetServerTimeNow = function()
				return world.now
			end }
			local svc = loadDisk(SVC_REL, "TrainService", { PoliceService = Police, TrafficService = TrafficS }, {
				game = fakeGame,
				workspace = fakeWorkspace,
				warn = function(...)
					table.insert(world.warns, table.concat({ ... }, " "))
				end,
			})
			return svc, world, TrainM
		end
		local function chassisAt(p, hx, hz, vel, anchored)
			local look = Vector3.new(hx, 0, hz).Unit
			local cf = CFrame.lookAt(p, p + look)
			return { CFrame = cf, Position = p, AssemblyLinearVelocity = vel, Anchored = anchored or false, rot = cf - cf.Position }
		end

		-- off switches
		for _, which in { "Enabled", "Police.Enabled" } do
			local c = deepCopy(cfg)
			if which == "Enabled" then
				c.Enabled = false
			else
				c.Police.Enabled = false
			end
			local svc, world = makeService(c)
			local ch = chassisAt(Vector3.new(TK.X, 2, 0), 0, 1, Vector3.new(0, 0, 0))
			table.insert(world.cops, { chassis = ch, model = { Name = "Cop" } })
			svc:Init()
			svc:Start()
			for i = 1, 20 do
				world.now = T0 + i * 0.1
				svc._step(world.now)
			end
			check(which .. " = false: no Heartbeat connected", #world.beats == 0, #world.beats)
			check(which .. " = false: PoliceService:cops() never called", world.copsCalls == 0, world.copsCalls)
			check(which .. " = false: no trafficHit, chassis untouched", #world.hits == 0 and ch.AssemblyLinearVelocity == Vector3.zero)
		end

		-- the Heartbeat wiring
		do
			local svc, world = makeService(cfg)
			svc:Init()
			svc:Start()
			check("Start connects one Heartbeat", #world.beats == 1, #world.beats)
			if #world.beats == 1 then
				local hb = world.beats[1]
				if PO.Rate > 0 then
					hb(PO.Rate / 2)
					local after1 = world.copsCalls
					hb(PO.Rate / 2)
					check("a police pass every Police.Rate s of Heartbeat dt", after1 == 0 and world.copsCalls == 1, ("%d %d"):format(after1, world.copsCalls))
				else -- (Rate 0 = a pass on every Heartbeat)
					hb(1 / 60)
					local after1 = world.copsCalls
					hb(1 / 60)
					check("Police.Rate 0: a police pass on every Heartbeat", after1 == 1 and world.copsCalls == 2, ("%d %d"):format(after1, world.copsCalls))
				end
			end
		end

		-- anchored cop inside a moving train: untouched
		do
			local svc, world, TrainM = makeService(cfg)
			local tt = TrainM.new(nil)
			local ms = moments(TrainM, tt)
			local t = ms[1].t
			local z = TrainM.at(tt, t)
			local vel = Vector3.new(3, -1, 2)
			local ch = chassisAt(Vector3.new(TK.X + 1, 2, z - L / 2), 0, 1, vel, true)
			local cf0 = ch.CFrame
			table.insert(world.cops, { chassis = ch, model = { Name = "Anchored" } })
			for i = 0, 40 do
				world.now = t + i * PO.Rate
				svc._step(world.now)
			end
			check("anchored cop: velocity and CFrame untouched", ch.AssemblyLinearVelocity == vel and ch.CFrame == cf0)
			check("anchored cop: no trafficHit", #world.hits == 0, #world.hits)
			check("anchored cop: PoliceService:cops() was asked", world.copsCalls > 0)
		end

		-- the contact cases with cops (service at Police.Rate, the cop integrated at 240 Hz)
		local hw, hl = PO.HalfWidth, PO.HalfLength
		local dt = 1 / 240
		local passThrough, unseen, nCases, totalHits = 0, 0, 0, 0
		local limit = cfg.Cruise + CT.OutMax + CT.FrontShove
		local TrainProbe = loadTrain(cfg, nil)
		local list, ground, proj = cases(TrainProbe, TrainProbe.new(nil), hw, hl)
		for _, c in list do
			nCases += 1
			local svc, world, TrainM = makeService(cfg)
			local tt = TrainM.new(nil)
			local ex, ez = proj(c.hx, c.hz)
			local p = Vector3.new(c.px, c.py, c.pz)
			local ch = chassisAt(p, c.hx, c.hz, Vector3.new(c.vx, 0, c.vz))
			local cop = { chassis = ch, model = { Name = "Cop" } }
			table.insert(world.cops, cop)
			local startSide = if c.px >= TK.X then 1 else -1
			local firstIn, outAt, backIn, upward, maxFlat = nil, nil, false, false, 0
			local startFlat = c.speed
			local acc = PO.Rate -- (a pass on the first step)
			local zMoving = false
			for i = 0, 960 do
				local t = c.t + i * dt
				world.now = t
				acc += dt
				if acc >= PO.Rate then
					acc = 0
					svc._step(t)
				end
				local z, v, dir = TrainM.at(tt, t)
				if v ~= 0 then
					zMoving = true
				end
				local pos = ch.Position
				local inBox = TrainM.contact(pos.X, pos.Z, ex, ez, pos.Y, z, v, dir)
				if inBox then
					if not firstIn then
						firstIn = t
					elseif outAt then
						backIn = true
					end
				elseif firstIn and not outAt then
					outAt = t
				end
				-- the fake's physics: gravity on Y, the velocity the service left
				local vel = ch.AssemblyLinearVelocity
				local vy = vel.Y - GRAVITY * dt
				if vy > 0 then
					upward = true
				end
				local np = pos + Vector3.new(vel.X, vy, vel.Z) * dt
				if np.Y <= ground then
					np, vy = Vector3.new(np.X, ground, np.Z), 0
				end
				ch.AssemblyLinearVelocity = Vector3.new(vel.X, vy, vel.Z)
				ch.Position = np
				ch.CFrame = ch.rot + np
				maxFlat = math.max(maxFlat, math.sqrt(vel.X * vel.X + vel.Z * vel.Z))
			end
			check(c.name .. " (cop): touched the train", firstIn ~= nil)
			if firstIn then
				local took = (outAt or math.huge) - firstIn
				check(c.name .. " (cop): out of the train's box within 1.0 s", took <= 1.0, took)
				check(c.name .. " (cop): never back in", not backIn)
			end
			check(c.name .. " (cop): never any upward speed", not upward)
			check(c.name .. " (cop): flat speed never above max(start, Cruise + OutMax + FrontShove)", maxFlat <= math.max(startFlat, limit) + 1e-4, maxFlat) -- (1e-4: a Vector3 holds 32-bit floats, so 250 reads 250.0000013)
			-- trafficHit: once per cooldown at most
			local last = -math.huge
			local ok = true
			for _, h in world.hits do
				if h.t - last < PO.HitCooldown - 1e-9 then
					ok = false
				end
				last = h.t
				check(c.name .. " (cop): trafficHit speed at least MinHitSpeed", h.speed >= PO.MinHitSpeed, h.speed)
			end
			check(c.name .. " (cop): trafficHit at most once per HitCooldown", ok, #world.hits)
			totalHits += #world.hits
			local dbg = svc.debug()
			check(c.name .. " (cop): debug().hits = trafficHit calls", dbg.hits == #world.hits, ("%d vs %d"):format(dbg.hits, #world.hits))
			local _, vStart = TrainM.at(tt, c.t)
			if zMoving and math.abs(vStart) >= PO.MinHitSpeed and dbg.shoves > 0 then
				check(c.name .. " (cop): a train at speed gives a trafficHit", #world.hits >= 1, #world.hits)
			end
			if firstIn and dbg.shoves == 0 and #world.hits == 0 then
				unseen += 1
			end
			if c.speed > 0 and firstIn and math.sign(ch.Position.X - TK.X) == -startSide then
				passThrough += 1
			end
		end
		note(("cops: %d cases (service every %.2f s, the cop at 240 Hz), %d trafficHit calls in all; %d cases the service never saw it inside (it passed between two passes); %d cases it left by the far side (driven through between passes: at Police.Rate %.2f s a cop faster than about (2 x HalfWidth + its own width) / Rate is not stopped)"):format(nCases, PO.Rate, totalHits, unseen, passThrough, PO.Rate))
		return finish()
	end

	return "unknown part " .. tostring(opts.part)
end
