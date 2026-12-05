--!nocheck
-- tools/t1_traffic.luau (contract T1b): the game's own traffic planner (src/Shared/Traffic.lua, Traffic.build) offline in
-- Lune on today's network or the pilot's (tools/t1_net.luau's tools/t1_data/RoadNetwork_t1.lua.txt), for the seeds given
-- (absolute: ChaseConfig.Traffic.Seed is 20261020). The harness's Random is a stand-in (xorshift32, tools/z2_harness.luau),
-- so a seed's counts here are not Studio's: what this compares is the same seed on the two networks, and how often the
-- first attempts schedule every tour.
--   lune run tools/t1_traffic.luau <src | file> <seed> [<seed> ...]   (one line per seed to stdout and tools/t1_data/)
local fs = require("@lune/fs")
local process = require("@lune/process")
local H = require("./z2_harness")
local ROOT = H.ROOT
local which = process.args[1] or "src"
local rnText = if which == "src" then string.gsub(fs.readFile(ROOT .. "src/Shared/RoadNetwork.lua"), "\r", "") else string.gsub(fs.readFile(which), "\r", "")
local tag = if which == "src" then "today" else "pilot"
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
	local line = ("%s seed %d: %d cars, %d tours, %d dropped, %d forced, attempt %d, %.1f s%s"):format(tag, seed, info.cars, info.tours, info.droppedTours,
		info.forcedTurns, info.attempt, cpu, if #drops > 0 then " | " .. table.concat(drops, " | ") else "")
	print(line)
	fs.writeFile(ROOT .. "[update 2 tree/map-expansion/tools/t1_data/traffic_" .. tag .. "_" .. seed .. ".txt", line .. "\n")
end
