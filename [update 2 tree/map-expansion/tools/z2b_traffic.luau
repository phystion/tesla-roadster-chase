--!nocheck
-- tools/z2b_traffic.luau (contract Z2b, 2026-11-23): the game's own traffic planner (src/Shared/Traffic.lua, Traffic.build)
-- run offline in Lune on a road network over a range of seeds (the pilot's method, tools/z1b_traffic.luau: the harness's
-- Random is a stand-in (xorshift32), not Roblox's, so one seed's counts are not Studio's; what this measures is how
-- often the first attempts schedule every tour, against the same measure for today's network).
--   lune run tools/z2b_traffic.luau <network> <first seed> <how many> [out file]
--     network "src" = src/Shared/RoadNetwork.lua as it stands (today); else a file (tools/z2b_out/RoadNetwork_z2b_A.lua.txt
--     as tools/z2b_network.luau wrote it)
local fs = require("@lune/fs")
local process = require("@lune/process")
local H = require("./z2_harness")
local ROOT = H.ROOT
local which = process.args[1] or "src"
local seed0 = tonumber(process.args[2] or "1") or 1
local count = tonumber(process.args[3] or "1") or 1
local outPath = process.args[4]
local rnText = if which == "src" then string.gsub(fs.readFile(ROOT .. "src/Shared/RoadNetwork.lua"), "\r", "") else string.gsub(fs.readFile(which), "\r", "")
local CC = H.chaseConfig(nil)
local out = {}
local function say(fmt: string, ...)
	local s = string.format(fmt, ...)
	table.insert(out, s)
	print(s)
	if outPath then fs.writeFile(outPath, table.concat(out, "\n") .. "\n") end
end
local WATCH = { "JStarN", "JStarS", "JStarCircus", "JStarOutEa", "JStarOutEb", "JStarOutWa", "JStarOutWb", "JStarFeedE", "JStarFeedW", "JStrip", "JSt0_0", "JSt2_0" }
local all, within3 = 0, 0
for k = 0, count - 1 do
	local seed = seed0 + k
	local T = H.trafficModule(ROOT .. "src/Shared/Traffic.lua", CC)
	local RN = H.roadNetwork(rnText)
	local t0 = os.clock()
	local wire, info = T.build(RN, 20261019 + seed)
	local cpu = os.clock() - t0
	local empty = 0
	for _, t in wire.tours do
		if #t.cars == 0 then empty += 1 end
	end
	local drops = {}
	local dbg = T.lastDebug
	for ti, d in (if dbg and dbg.drops then dbg.drops else {}) do
		local why = d.why
		if type(why) == "table" then
			local parts = {}
			for kk, v in why do table.insert(parts, ("%s x%s"):format(tostring(kk), tostring(v))) end
			table.sort(parts)
			why = table.concat(parts, "; ")
		end
		table.insert(drops, ("tour %d len %.0f express %s: %s"):format(ti, d.len or 0, tostring(d.express), tostring(why)))
	end
	local roads = H.perRoad(T, RN, wire)
	local onD = {}
	for _, r in WATCH do
		if roads[r] then table.insert(onD, ("%s %.1f"):format(r, roads[r])) end
	end
	if info.droppedTours == 0 then all += 1 end
	if info.droppedTours == 0 and info.attempt <= 3 then within3 += 1 end
	say("%s seed %d: %d cars, %d tours (%d empty), %d dropped, %d forced, attempt %d, %.1f s | %s", which, seed, info.cars, info.tours, empty,
		info.droppedTours, info.forcedTurns, info.attempt, cpu, table.concat(onD, ", "))
	for _, d in drops do say("    DROP %s", d) end
end
say("SUMMARY %s seeds %d .. %d: every tour scheduled in %d of %d, within 3 attempts in %d", which, seed0, seed0 + count - 1, all, count, within3)
