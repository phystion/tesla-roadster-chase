--!nocheck
-- tools/z5_tourdebug.luau (contract Z5, phase 2): why the planner drops a tour. Runs the game's Traffic.build offline (as
-- tools/z5_traffic.luau) on today's network or a DOUBLE HELIX set, with the module's text patched IN MEMORY to keep its
-- tours and turn records (src is not touched), and prints every dropped tour: its boundaries in order (node, control,
-- how many turns of other tours it meets, which), and each stretch between two boundaries (lanes, studs, lanes with a
-- middle the scheduler can slow, their slowing room in seconds). With "all" it prints that for every tour through the
-- district (a node named MXDH_* or one of the two lit crossings).
--   lune run tools/z5_tourdebug.luau <src | A | B | C> <seed> [all]
local fs = require("@lune/fs")
local process = require("@lune/process")
local H = require("./z2_harness")
local ROOT = H.ROOT
local which = process.args[1] or "A"
local seed = tonumber(process.args[2] or "20261020")
local all = process.args[3] == "all"
local path = if which == "src" then ROOT .. "src/Shared/RoadNetwork.lua" else ROOT .. "[update 2 tree/map-expansion/tools/z5_data/RoadNetwork_z5_" .. which .. ".lua.txt"
local rnText = string.gsub(fs.readFile(path), "\r", "")
local CC = H.chaseConfig(nil)
local src = H.read(ROOT .. "src/Shared/Traffic.lua")
local A0 = "\tTraffic.lastDebug = debug\n\treturn result, droppedLen, mismatches"
local a, b = string.find(src, A0, 1, true)
assert(a, "the schedule's end not found in Traffic.lua")
src = string.sub(src, 1, a - 1) .. "\tdebug.sched = { tours = tours, recs = recs, recIndex = recIndex }\n" .. string.sub(src, a)
local T = H.loadSource("Traffic", src, function(n)
	if n == "ChaseConfig" then return CC end
	return H.sharedDep(n)
end)
local RN = H.roadNetwork(rnText)
local wire, info = T.build(RN, seed)
print(("%s seed %d: %d cars, %d tours, %d dropped, %d forced, attempt %d"):format(which, seed, info.cars, info.tours, info.droppedTours, info.forcedTurns, info.attempt))
local D = T.lastDebug
local S = D.sched
local tours, recs, recIndex = S.tours, S.recs, S.recIndex
local function mine(n: string): boolean
	return string.sub(n, 1, 5) == "MXDH_" or n == "C2G9800_576" or n == "C2G10250_576"
end
local function show(ti: number, why: any)
	local tour = tours[ti]
	local G = tour.geom
	local m = G.m
	local B = {}
	for k, tr in G.trans do
		local ri = recIndex[ti][k]
		if tr.ctl or #recs[ri].conflicts > 0 then table.insert(B, k) end
	end
	local wtxt = ""
	if type(why) == "table" then
		local parts = {}
		for k, v in why do table.insert(parts, ("%s x%s"):format(k, tostring(v))) end
		table.sort(parts)
		wtxt = table.concat(parts, "; ")
	end
	print(("TOUR %d: %d lanes, %.0f studs, h %.2f s, K %d, express %s, %d boundaries %s"):format(ti, m, tour.laneLen, tour.h, tour.K, tostring(tour.express), #B,
		if why then "DROPPED: " .. wtxt else "placed"))
	for i, k in B do
		local tr = G.trans[k]
		local ri = recIndex[ti][k]
		local others = {}
		for _, c in recs[ri].conflicts do
			local R = recs[c.other]
			table.insert(others, ("t%d@%s"):format(R.tour, tostring(tours[R.tour].geom.trans[R.k].node)))
		end
		-- the stretch after this boundary up to the next
		local kb = B[i % #B + 1]
		local kk, n, len, mids, slow, fast = k % m + 1, 0, 0, 0, 0, 0
		local names = {}
		while true do
			local ln = G.lanes[kk]
			local L = tour.geom.trans[kk].inLane
			n += 1
			len += L.len
			if ln.mid then mids += 1 end
			slow += ln.slowCap
			fast += ln.fastCap
			if #names < 6 then table.insert(names, ("%s>%s %.0f%s"):format(L.from, L.to, L.len, if ln.mid then "*" else "")) end
			if kk == kb then break end
			kk = kk % m + 1
		end
		print(("  B%-2d %-16s %-6s conflicts %2d [%s]"):format(i, tostring(tr.node), tr.ctl or "turn", #recs[ri].conflicts, table.concat(others, " ", 1, math.min(#others, 8))))
		print(("       stretch to the next: %d lanes, %.0f studs, %d with a middle, room +%.2f / %.2f s  (%s%s)"):format(n, len, mids, slow, fast, table.concat(names, ", "),
			if n > #names then ", ..." else ""))
	end
end
local shown = 0
for ti, d in D.drops do
	show(ti, d.why)
	shown += 1
end
if all then
	for ti, tour in tours do
		if D.drops[ti] then continue end
		local hit = false
		for _, tr in tour.geom.trans do
			if mine(tostring(tr.node)) then hit = true break end
		end
		if hit then show(ti, nil) shown += 1 end
	end
end
print(("(%d tours shown)"):format(shown))
