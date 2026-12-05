-- wip/traffic-2026-10-28-fill/time_fill.lua (fill session, 2026-10-28): server build and per-frame
-- cost before (src) vs after (this wip copy), interleaved _G.TrafficTimeRuns times (edit-mode
-- timing is noisy: compare the min / median). Every run loads fresh module copies (no cached
-- graph), like a server start. Slices = CPU between two of the build's own yields (its breathe()
-- -> task.wait): the longest a server frame is held by it. Per-frame timings exclude the yields.
-- Read-only: creates no instances. Run with execute_luau; returns a text report.
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local SETS = {
	{ "before", "http://127.0.0.1:58761/src/Shared/" },
	{ "after", "http://127.0.0.1:58761/wip/traffic-2026-10-28-fill/src/Shared/" },
}
local N = _G.TrafficTimeRuns or 5

local slices = { longest = 0, n = 0, last = os.clock(), where = "" }
local timedTask = setmetatable({
	wait = function(...)
		local d = os.clock() - slices.last
		if d > slices.longest then
			slices.longest = d
			slices.where = debug.traceback("", 2)
		end
		slices.n += 1
		local r = task.wait(...)
		slices.last = os.clock()
		return r
	end,
}, { __index = task })

local sources = {}
local function load(base, name, deps)
	local url = base .. name .. ".lua"
	sources[url] = sources[url] or HS:GetAsync(url, true)
	local fn, err = loadstring(sources[url], "=" .. name)
	assert(fn, err)
	local fakeScript = { Parent = { WaitForChild = function(_, n)
		return { __fake = n }
	end } }
	setfenv(fn, setmetatable({
		script = fakeScript,
		task = timedTask,
		require = function(m)
			if type(m) == "table" and m.__fake then
				return assert(deps[m.__fake], "missing dep " .. tostring(m.__fake))
			end
			return require(m)
		end,
	}, { __index = getfenv(0) }))
	return fn()
end

local function run(base)
	local ChaseConfig = load(base, "ChaseConfig", {})
	local RN = load(base, "RoadNetwork", {})
	local Traffic = load(base, "Traffic", { ChaseConfig = ChaseConfig, TrafficCars = require(Shared.TrafficCars), TrafficAtlases = require(Shared.TrafficAtlases) })
	task.wait()
	slices.longest, slices.n, slices.where = 0, 0, ""
	slices.last = os.clock()
	local wire, info = Traffic.build(RN)
	local lastSlice = os.clock() - slices.last
	local longest, where = slices.longest, slices.where
	if lastSlice > longest then
		longest, where = lastSlice, "(the last slice: the wire stage)"
	end
	local plan = Traffic.inflate(RN, wire)
	task.wait()
	-- every car's pose for 120 frames (yields outside the timed part)
	local t, calls, busy = 1000, 0, 0
	for f = 1, 120 do
		t += 1 / 60
		local c0 = os.clock()
		for _, car in plan.cars do
			Traffic.state(car, t)
			calls += 1
		end
		busy += os.clock() - c0
		if f % 30 == 0 then
			task.wait()
		end
	end
	-- 600 queries r32 at cars' spots (what nearMisses / copsInTraffic do on the server)
	local qrng = Random.new(3)
	local qBusy = 0
	for i = 1, 600 do
		local car = plan.cars[qrng:NextInteger(1, #plan.cars)]
		local tq = t + i * 0.05
		local p = Traffic.state(car, tq).Position + Vector3.new(qrng:NextNumber(-10, 10), 0, qrng:NextNumber(-10, 10))
		local c0 = os.clock()
		Traffic.query(plan, p, 32, tq)
		qBusy += os.clock() - c0
		if i % 200 == 0 then
			task.wait()
		end
	end
	return {
		cars = info.cars,
		cpu = info.seconds * 1000,
		slices = slices.n + 1,
		longest = longest * 1000,
		last = lastSlice * 1000,
		where = where,
		perCar = busy / calls * 1e6,
		allCars = busy / 120 * 1000,
		query = qBusy / 600 * 1e6,
	}
end

local results = { before = {}, after = {} }
for _ = 1, N do
	for _, s in SETS do
		table.insert(results[s[1]], run(s[2]))
		task.wait()
	end
end
local function col(list, key)
	local v = {}
	for _, r in list do
		table.insert(v, r[key])
	end
	table.sort(v)
	return v
end
local out = { ("%d interleaved runs each (min / median / max)"):format(N) }
for _, s in SETS do
	local list = results[s[1]]
	local function mmm(key, fmt)
		local v = col(list, key)
		return (fmt .. " / " .. fmt .. " / " .. fmt):format(v[1], v[(#v + 1) // 2], v[#v])
	end
	table.insert(out, ("%s: %d cars; build CPU %s ms in ~%d slices, longest slice %s ms, the last (wire) slice %s ms; all cars' poses per frame %s ms (%s us a car); query r32 %s us"):format(
		s[1], list[1].cars, mmm("cpu", "%.0f"), list[1].slices, mmm("longest", "%.1f"), mmm("last", "%.1f"), mmm("allCars", "%.3f"), mmm("perCar", "%.2f"), mmm("query", "%.0f")))
	-- where the longest slice ended (the yield after it), in the run with the longest one
	local worst = list[1]
	for _, r in list do
		if r.longest > worst.longest then
			worst = r
		end
	end
	local frames = {}
	for line in string.gmatch(worst.where, "[^\n]+") do
		if string.find(line, "^Traffic:") or string.find(line, "wire stage") then
			table.insert(frames, line)
		end
	end
	table.insert(out, ("  longest slice (%.1f ms) ended at: %s"):format(worst.longest, table.concat(frames, " < ")))
end
return table.concat(out, "\n")
