-- wip/traffic-2026-10-28-fill/near_straight.lua (fill session, 2026-10-28): highway (band) cars
-- within 520 studs of a spot on the Ring south straight (500, 1050), before (pre/) vs after (src),
-- at the same 120 server times. Read-only; run with execute_luau; returns a text report.
local HS = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local function load(base, name, deps)
	local fn = assert(loadstring(HS:GetAsync(base .. name .. ".lua", true), "=" .. name))
	setfenv(fn, setmetatable({
		script = { Parent = { WaitForChild = function(_, n)
			return { __fake = n }
		end } },
		require = function(m)
			if type(m) == "table" and m.__fake then
				return assert(deps[m.__fake])
			end
			return require(m)
		end,
	}, { __index = getfenv(0) }))
	return fn()
end
local out = {}
for _, s in { { "before", "http://127.0.0.1:58761/wip/traffic-2026-10-28-fill/pre/" }, { "after", "http://127.0.0.1:58761/src/Shared/" } } do
	local CC = load(s[2], "ChaseConfig", {})
	local RN = load(s[2], "RoadNetwork", {})
	local Traffic = load(s[2], "Traffic", { ChaseConfig = CC, TrafficCars = require(Shared.TrafficCars), TrafficAtlases = require(Shared.TrafficAtlases) })
	local wire = Traffic.build(RN)
	local plan = Traffic.inflate(RN, wire)
	local rng = Random.new(11)
	local counts, sum = {}, 0
	for i = 1, 120 do
		local t = rng:NextNumber() * 7200
		local n = 0
		for _, hit in Traffic.query(plan, Vector3.new(500, 0.3, 1050), 520, t) do
			if hit.car.off ~= nil then
				n += 1
			end
		end
		table.insert(counts, n)
		sum += n
		if i % 30 == 0 then
			task.wait()
		end
	end
	table.sort(counts)
	table.insert(out, ("%s: highway cars within 520 studs of (500, 1050), 120 moments: mean %.1f, min %d / median %d / max %d"):format(s[1], sum / #counts, counts[1], counts[(#counts + 1) // 2], counts[#counts]))
end
return table.concat(out, "\n")
