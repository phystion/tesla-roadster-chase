--!nocheck
-- tools/z5_traffic.luau (contract Z5, phase 2): the game's own traffic planner (src/Shared/Traffic.lua, Traffic.build) offline
-- in Lune on today's network or DOUBLE HELIX's (tools/z5_net.luau's tools/z5_data/RoadNetwork_z5_<set>.lua.txt), for the
-- seeds given (absolute: ChaseConfig.Traffic.Seed is 20261020). The harness's Random is a stand-in (xorshift32,
-- tools/z2_harness.luau), so a seed's counts here are not Studio's: what this compares is the same seeds on the networks,
-- and how often the first attempts schedule every tour.
--   lune run tools/z5_traffic.luau <src | A | B | C> <seed> [<seed> ...]   (one line per seed: stdout and tools/z5_data/)
local fs = require("@lune/fs")
local process = require("@lune/process")
local H = require("./z2_harness")
local ROOT = H.ROOT
local which = process.args[1] or "src"
local path = if which == "src" then ROOT .. "src/Shared/RoadNetwork.lua" else ROOT .. "[update 2 tree/map-expansion/tools/z5_data/RoadNetwork_z5_" .. which .. ".lua.txt"
local rnText = string.gsub(fs.readFile(path), "\r", "")
local tag = if which == "src" then "today" else "set" .. which
local CC = H.chaseConfig(nil)
for i = 2, #process.args do
	local seed = tonumber(process.args[i])
	local T = H.trafficModule(ROOT .. "src/Shared/Traffic.lua", CC)
	local RN = H.roadNetwork(rnText)
	local t0 = os.clock()
	local wire, info = T.build(RN, seed)
	local cpu = os.clock() - t0
	local drops = {}
	for ti, d in (if T.lastDebug and T.lastDebug.drops then T.lastDebug.drops else {}) do
		local why = d.why
		if type(why) == "table" then
			local parts = {}
			for k, v in why do table.insert(parts, ("%s x%s"):format(tostring(k), tostring(v))) end
			table.sort(parts)
			why = table.concat(parts, "; ")
		end
		table.insert(drops, ("tour %d: %s"):format(ti, tostring(why)))
	end
	-- the district's roads: cars on them (by their share of each tour's lane length)
	local roads = H.perRoad(T, RN, wire)
	local mine = {}
	for road, n in roads do
		if string.sub(road, 1, 5) == "Helix" then table.insert(mine, ("%s %.1f"):format(road, n)) end
	end
	table.sort(mine)
	local line = ("%s seed %d: %d cars, %d tours, %d dropped, %d forced, attempt %d, %.1f s%s | helix: %s"):format(tag, seed, info.cars, info.tours, info.droppedTours,
		info.forcedTurns, info.attempt, cpu, if #drops > 0 then " | " .. table.concat(drops, " | ") else "", table.concat(mine, ", "))
	print(line)
	fs.writeFile(ROOT .. "[update 2 tree/map-expansion/tools/z5_data/traffic/" .. tag .. "_" .. seed .. ".txt", line .. "\n")
end
