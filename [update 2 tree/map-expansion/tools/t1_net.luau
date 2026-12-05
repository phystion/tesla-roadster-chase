--!nocheck
-- tools/t1_net.luau (contract T1b): THE LOOP pilot's road network offline. src/Shared/RoadNetwork.lua as it stands today,
-- its MX MAIN block written again from layouts/main_t1.lua as 60_world.lua "net" and "slip" write it (tools/z2_netlib.luau,
-- contract Z2's port, proven again here on today's layouts/main.lua first), the rural's "net" again (trap 1: its
-- WorldBounds line back), then 79_tunnels.lua "apply"'s TUNNELS block (W.T1b.underBlock, at the same anchor), the
-- module RUN. Checks: nothing old moved or gone but the two frontage edges the gates split; no traffic edge under 6; every
-- old approach's control the same; the T's' controls; the slip sides; the lit junctions and their order (no light added,
-- none moved); the pilot's edges: no AI traffic, `under` on exactly the four underground chains; every new node reached
-- from Downtown's D1 and back (the police route in by road). Writes the network for tools/t1_traffic.luau.
--   lune run tools/t1_net.luau
local fs = require("@lune/fs")
local L = require("./z2_lib")
local N = require("./z2_netlib")
local H = require("./z2_harness")
local OUT = L.WORK .. "tools/t1_data/"
local base = (string.gsub(fs.readFile(L.ROOT .. "src/Shared/RoadNetwork.lua"), "\r", ""))
local lines, fails = {}, 0
local function say(fmt, ...)
	local s = string.format(fmt, ...)
	print(s)
	table.insert(lines, s)
end
local function fail(fmt, ...)
	fails += 1
	say("FAIL: " .. fmt, ...)
end
local function boundsLine(t)
	local w0 = string.find(t, "RoadNetwork.WorldBounds = ", 1, true)
	local w1 = string.find(t, "\n", w0, true)
	return string.sub(t, w0, w1)
end
local TODAY_BOUNDS = boundsLine(base)
local function withBounds(t)
	local w0 = string.find(t, "RoadNetwork.WorldBounds = ", 1, true)
	local w1 = string.find(t, "\n", w0, true)
	return string.sub(t, 1, w0 - 1) .. TODAY_BOUNDS .. string.sub(t, w1 + 1)
end
local function write(W)
	return withBounds(N.slip(N.net(base, W), W))
end
-- 79_tunnels.lua "apply"'s block, the same way it puts it in (before the lookup tables; again = replaced)
local function withUnder(t, T)
	local b0 = string.find(t, T.BLOCK_BEGIN, 1, true)
	if b0 then
		local _, e1 = string.find(t, T.BLOCK_END, b0, true)
		t = string.sub(t, 1, b0 - 1) .. string.sub(t, e1 + 1)
	end
	local a = string.find(t, T.BLOCK_ANCHOR, 1, true)
	assert(a, "the lookup tables' anchor is not in RoadNetwork")
	return string.sub(t, 1, a - 1) .. T.underBlock() .. string.sub(t, a)
end
local function sorted(t)
	local ls = string.split(t, "\n")
	table.sort(ls)
	return table.concat(ls, "\n")
end
-- 1. the port, proven on today's layout
local W0 = L.loadFile(L.WORK .. "layouts/main.lua", "main", {})
local again = write(W0)
say("today's RoadNetwork written again from layouts/main.lua (net, slip, the rural's net): the same text %s, the same lines %s", tostring(again == base), tostring(sorted(again) == sorted(base)))
if sorted(again) ~= sorted(base) then fail("the port does not give today's network") end
-- 2. the pilot's network
local W = L.loadFile(L.WORK .. "layouts/main_t1.lua", "main", {})
local T = W.T1b
local text = withUnder(write(W), T)
local text2 = withUnder(text, T)
say("the TUNNELS block put in again replaces itself: %s", tostring(text2 == text))
if text2 ~= text then fail("the block is not replaced in place") end
fs.writeFile(OUT .. "RoadNetwork_t1.lua.txt", text)
local RN0 = H.roadNetwork(base)
local RN = H.roadNetwork(text)
say("RoadNetwork: today %d bytes, %d nodes, %d edges; with the pilot %d bytes, %d nodes, %d edges", #base, (function() local n = 0 for _ in RN0.Nodes do n += 1 end return n end)(), #RN0.Edges,
	#text, (function() local n = 0 for _ in RN.Nodes do n += 1 end return n end)(), #RN.Edges)
-- 3. nodes
local moved, gone, newN = 0, {}, {}
for n, p in RN0.Nodes do
	local q = RN.Nodes[n]
	if not q then table.insert(gone, n) elseif (q - p).Magnitude > 1e-6 then moved += 1 fail("node %s moved", n) end
end
for n in RN.Nodes do
	if not RN0.Nodes[n] then table.insert(newN, n) end
end
table.sort(newN)
local mineN = {}
for _, name in T.chains do
	for _, c in W.Chains do
		if c.name == name then
			for _, n in c.nodes do mineN[n] = true end
		end
	end
end
local stray = {}
for _, n in newN do
	if not mineN[n] then table.insert(stray, n) end
end
say("old nodes: %d moved, %d gone; new nodes %d, all the pilot's: %s", moved, #gone, #newN, tostring(#stray == 0))
if #gone > 0 then fail("old nodes gone: %s", table.concat(gone, " ")) end
if #stray > 0 then fail("new nodes not the pilot's: %s", table.concat(stray, " ")) end
-- 4. edges: the old ones by their two nodes and options
local function same(e, f)
	return f and f.kind == e.kind and f.traffic == e.traffic and f.road == e.road and f.width == e.width and f.lanes == e.lanes and f.density == e.density and f.speed == e.speed
end
local byPair = {}
for _, f in RN.Edges do
	byPair[f.a .. "|" .. f.b] = f
	byPair[f.b .. "|" .. f.a] = f
end
local kept, goneE = 0, {}
for _, e in RN0.Edges do
	if same(e, byPair[e.a .. "|" .. e.b]) then kept += 1 else table.insert(goneE, ("%s-%s (%s)"):format(e.a, e.b, tostring(e.road))) end
end
say("old edges: %d of %d the same; not: %d: %s", kept, #RN0.Edges, #goneE, table.concat(goneE, ", "))
local split = { ["MXJ_m300_m5480-MXJ_m300_m6120 (JAvWest)"] = true, ["MXJ_1300_m5480-MXJ_1300_m6120 (JAvEast)"] = true }
for _, g in goneE do
	if not split[g] then fail("an old edge changed: %s", g) end
end
-- the split edges' halves: traffic as before, lengths
for _, t in T.tees do
	local parts = {}
	for _, a in RN.Adjacency[t.node] do
		table.insert(parts, ("%s %.1f %s traffic %s"):format(a.node, a.length, a.edge.road, tostring(a.edge.traffic)))
		if a.edge.traffic and a.length < 6 then fail("a traffic edge at %s under 6", t.node) end
	end
	table.sort(parts)
	say("  T %s: %s", t.node, table.concat(parts, "; "))
end
-- every traffic edge's length (none under 6 anywhere it was not before)
local short = 0
for _, e in RN.Edges do
	if e.traffic and (RN.Nodes[e.a] - RN.Nodes[e.b]).Magnitude < 6 and not byPair[e.a .. "|" .. e.b] then short += 1 end
end
local short0, short1 = 0, 0
for _, e in RN0.Edges do
	if e.traffic and (RN0.Nodes[e.a] - RN0.Nodes[e.b]).Magnitude < 6 then short0 += 1 end
end
for _, e in RN.Edges do
	if e.traffic and (RN.Nodes[e.a] - RN.Nodes[e.b]).Magnitude < 6 then short1 += 1 end
end
say("traffic edges under 6 studs: today %d, with the pilot %d", short0, short1)
if short1 ~= short0 then fail("a new traffic edge under 6") end
-- 5. every old approach's control where both its junction and neighbour stand (the split edges: their old ends' controls
-- now through the T node, checked at the T)
local checked, changedC = 0, 0
for jn, adj in RN0.Adjacency do
	for _, a in adj do
		local still = false
		for _, b in RN.Adjacency[jn] or {} do
			if b.node == a.node then still = true end
		end
		if still then
			checked += 1
			if RN0.approachControl(jn, a.node) ~= RN.approachControl(jn, a.node) then
				changedC += 1
				fail("the approach into %s from %s: %s -> %s", jn, a.node, tostring(RN0.approachControl(jn, a.node)), tostring(RN.approachControl(jn, a.node)))
			end
		end
	end
end
-- the split edges' ends: their approaches now come from the T nodes
for _, pr in { { "MXJ_m300_m5480", "MXJ_m300_m6120", "MXJ_m300_m5720" }, { "MXJ_m300_m6120", "MXJ_m300_m5480", "MXJ_m300_m5720" },
	{ "MXJ_1300_m5480", "MXJ_1300_m6120", "MXJ_1300_m5720" }, { "MXJ_1300_m6120", "MXJ_1300_m5480", "MXJ_1300_m5720" } } do
	local c0, c1 = RN0.approachControl(pr[1], pr[2]), RN.approachControl(pr[1], pr[3])
	checked += 1
	if c0 ~= c1 then fail("the approach into %s from the split edge: %s -> %s", pr[1], tostring(c0), tostring(c1)) end
end
say("old approaches checked: %d, control changed: %d", checked, changedC)
for _, t in T.tees do
	local row = {}
	for _, a in RN.Adjacency[t.node] do table.insert(row, a.node .. " " .. tostring(RN.approachControl(t.node, a.node))) end
	table.sort(row)
	say("  the T %s's approaches: %s", t.node, table.concat(row, "; "))
end
-- 6. slip sides, lights
local function keys(R)
	local k = {}
	for _, s in R.slipSides() do table.insert(k, s.node .. ">" .. tostring(s.street or s.road)) end
	table.sort(k)
	return table.concat(k, ",")
end
say("slip sides the same: %s", tostring(keys(RN0) == keys(RN)))
if keys(RN0) ~= keys(RN) then fail("slip sides differ") end
local sameS = #RN0.Signals == #RN.Signals
for i, s in RN0.Signals do
	if RN.Signals[i] ~= s then sameS = false end
end
say("lit junctions: today %d, with the pilot %d, the same list in the same order (every pole's offset as it is): %s", #RN0.Signals, #RN.Signals, tostring(sameS))
if not sameS then fail("the lights list moved") end
-- 7. the pilot's edges
local byRoad, underN, wrongUnder, trafficN, minLen = {}, 0, 0, 0, math.huge
for _, e in RN.Edges do
	if T.mine[e.road] then
		byRoad[e.road] = (byRoad[e.road] or 0) + 1
		if e.traffic then trafficN += 1 end
		minLen = math.min(minLen, (RN.Nodes[e.a] - RN.Nodes[e.b]).Magnitude)
	end
	if e.under then
		underN += 1
		if not T.UNDER[e.road] then wrongUnder += 1 end
	elseif T.UNDER[e.road] then
		wrongUnder += 1
	end
end
local rl = {}
for r, n in byRoad do table.insert(rl, ("%s %d"):format(r, n)) end
table.sort(rl)
say("the pilot's edges: %s; with AI traffic: %d; `under`: %d (wrong %d); the shortest %.2f (the spiral's square-ended first and last)", table.concat(rl, ", "), trafficN, underN, wrongUnder, minLen)
if trafficN > 0 then fail("a pilot's edge carries traffic") end
if wrongUnder > 0 then fail("`under` on the wrong edges") end
say("RoadNetwork.Under: %s", (function() local t = {} for k in RN.Under or {} do table.insert(t, k) end table.sort(t) return table.concat(t, " ") end)())
-- 8. reached from Downtown and back
local reach, miss = 0, {}
for _, n in newN do
	if RN.path("D1", n) and RN.path(n, "D1") then reach += 1 else table.insert(miss, n) end
end
say("new nodes reached from D1 and back by road: %d, not: %d %s", reach, #miss, table.concat(miss, " "))
if #miss > 0 then fail("unreached nodes") end
-- the way through: from the west T to the east T, by road, through the hall and the spiral
local through = RN.path("MXJ_m300_m5720", "MXJ_1300_m5720")
local via = {}
for _, n in through or {} do
	if n == "MXT_V12" or n == "MXT_V00" or n == "MXT_SF" or n == "MXT_ST" then table.insert(via, n) end
end
say("the shortest way from the west T to the east T: %d nodes, through %s", if through then #through else 0, table.concat(via, " "))
say("")
say("RESULT: %d failed", fails)
fs.writeFile(OUT .. "t1_net_last.txt", table.concat(lines, "\n") .. "\n")
