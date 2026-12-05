--!nocheck
-- Z2 offline: src/Shared/RoadNetwork.lua as it stands, its MX MAIN block written again from the new layout as
-- 60_world.lua "net" and "slip" write it (netlib.luau, ported line for line), the module RUN; then the game's own
-- Shared/Traffic on today's text and on the new one, the plans compared line for line; the slip side at MXNS_32, every
-- approach into this block's junctions, the stop signs city2/45_signals.lua would stand and where.
-- lune run tools/z2_net.luau <new layout file> <out dir>   (writes <out dir>/z2_RoadNetwork_new.lua.txt, the module as the
-- mainland's "net" + "slip" would write it, and <out dir>/z2_signs.txt, the new stop signs / poles, for z2_check.py)
local fs = require("@lune/fs")
local process = require("@lune/process")
local L = require("./z2_lib")
local N = require("./z2_netlib")
local H = require("./z2_harness")
local Vector3 = require("@lune/roblox").Vector3
local SRC = L.ROOT .. "src/Shared/RoadNetwork.lua"
local base = (string.gsub(fs.readFile(SRC), "\r", ""))
local W0 = L.loadFile(L.WORK .. "pre/Z2/layouts/main.lua", "main", {})
local W = L.loadFile(process.args[1], "main", {})
-- 1. today's text from the old layout must be today's file (the port is exact)
local netOnly = N.net(base, W0)
local again = N.slip(netOnly, W0)
print("today's RoadNetwork written again from the old layout: the same text: " .. tostring(again == base))
do
	-- "net": the mainland's writes ITS WorldBounds line over the one the sky's "net" wrote last: the only line expected
	-- to differ (the sky's "net" run after it writes it back)
	local a, b = string.split(netOnly, "\n"), string.split(base, "\n")
	local diff, other = 0, {}
	for i = 1, math.max(#a, #b) do
		if a[i] ~= b[i] then
			diff += 1
			if not (string.find(a[i] or "", "^RoadNetwork%.WorldBounds") and string.find(b[i] or "", "^RoadNetwork%.WorldBounds")) then
				table.insert(other, i)
			end
		end
	end
	print(("  \"net\" alone: lines that differ %d of %d, other than the WorldBounds line: %d%s"):format(diff, #b, #other, if #other > 0 then " (first at " .. other[1] .. ")" else ""))
	-- "slip": 60_world.lua takes every region's block of rows out and writes the mainland's back LAST: the same rows, the
	-- blocks in another order
	local function rows(text: string): { string }
		local s0 = string.find(text, "RoadNetwork.SlipRoads = {", 1, true)
		local e0 = string.find(text, "SLIP END\n}", s0, true) or #text
		local out = {}
		for line in string.gmatch(string.sub(text, s0, e0), "[^\n]+") do
			if string.find(line, "^%s*{ node = ") then table.insert(out, line) end
		end
		table.sort(out)
		return out
	end
	local ra, rb = rows(again), rows(base)
	print(("  \"slip\": rows written %d, today %d, the same rows: %s (the mainland's block of rows now stands last)"):format(#ra, #rb,
		tostring(table.concat(ra, "\n") == table.concat(rb, "\n"))))
end
local src, nodes, chains, bytes = N.net(base, W)
src = N.slip(src, W)
local OUTDIR = process.args[2] or "."
fs.writeFile(OUTDIR .. "/z2_RoadNetwork_new.lua.txt", src)
print(("RoadNetwork %d -> %d bytes; the MX MAIN block %d bytes, %d new nodes, %d chains, %d slip rows"):format(#base, #src, bytes, nodes, chains, #W.Slips))
local RN0 = H.roadNetwork(base)
local RN = H.roadNetwork(src)
local function count(R)
	local n = 0
	for _ in R.Nodes do n += 1 end
	return n, #R.Edges
end
local n0, e0 = count(RN0)
local n1, e1 = count(RN)
print(("the module runs: today %d nodes / %d edges; with Z2 %d / %d"):format(n0, e0, n1, e1))
-- every old edge: at its own index up to the first one that moved (the regions written after the mainland's block, west,
-- east and sky, move on by this block's new edges), and every one by its two nodes with the same options
local function sameEdge(e, f)
	return f and f.a == e.a and f.b == e.b and f.kind == e.kind and f.traffic == e.traffic and f.road == e.road and f.width == e.width and f.lanes == e.lanes
		and f.density == e.density
end
local firstMoved = nil
for i, e in RN0.Edges do
	if not sameEdge(e, RN.Edges[i]) then
		firstMoved = i
		break
	end
end
local byPair = {}
for _, f in RN.Edges do byPair[f.a .. "|" .. f.b] = f end
local found, lost = 0, {}
for _, e in RN0.Edges do
	if sameEdge(e, byPair[e.a .. "|" .. e.b]) then found += 1 else table.insert(lost, e.a .. "-" .. e.b) end
end
print(("old edges at their own index: %s; old edges found by their two nodes with the same options: %d of %d%s")
	:format(if firstMoved then "1 .. " .. (firstMoved - 1) .. " (from " .. firstMoved .. " on, moved on by " .. (#RN.Edges - #RN0.Edges) .. ")" else "all", found, #RN0.Edges,
		if #lost > 0 then " LOST: " .. table.concat(lost, " ", 1, math.min(#lost, 8)) else ""))
if firstMoved then
	local e = RN0.Edges[firstMoved]
	print(("  (the first edge that moved: %s-%s, %s)"):format(e.a, e.b, tostring(e.road)))
end
local samePos = true
for n, p in RN0.Nodes do
	if (RN.Nodes[n] - p).Magnitude > 1e-6 then samePos = false end
end
print("every old node keeps its place: " .. tostring(samePos))
-- the slip sides
local s0, s1 = #RN0.slipSides(), #RN.slipSides()
print(("slip sides the module resolves: today %d, with Z2 %d"):format(s0, s1))
for _, s in RN.slipSides() do
	if s.node == "MXNS_32" then
		print(("  MXNS_32 -> %s: exit %.1f on %s-%s, merge %.1f on %s-%s, reach %.1f, lanes %d"):format(s.street, s.exit, s.inEdge.a, s.inEdge.b, s.merge, s.outEdge.a, s.outEdge.b, s.reach, #s.lanes))
	end
end
print("MXNS_32 highwayJunction: " .. tostring(RN.highwayJunction("MXNS_32")))
-- approaches into every junction of this block's chains (ends and junctions), old approaches compared with today
local Z = W.Z2
local junctions = {}
for name, ch in Z.chains do
	for _, nm in { ch.nodes[1], ch.nodes[#ch.nodes] } do junctions[nm] = true end
	for _, j in ch.junctions or {} do junctions[ch.nodes[j.i]] = true end
end
local changed = 0
for jn in junctions do
	for _, a in RN0.Adjacency[jn] or {} do
		if RN0.approachControl(jn, a.node) ~= RN.approachControl(jn, a.node) then
			changed += 1
			print(("  CHANGED: %s <- %s: %s -> %s"):format(jn, a.node, tostring(RN0.approachControl(jn, a.node)), tostring(RN.approachControl(jn, a.node))))
		end
	end
end
print("old approaches whose control changed: " .. changed)
-- the stop signs and lights city2/45_signals.lua makes at this block's junctions (its own rules, ported)
local NN = RN.Nodes
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local isSignal = {}
for _, s in RN.Signals do isSignal[s] = true end
local signs = {}
for jn in junctions do
	if string.sub(jn, 1, 4) ~= "MXJ_" then continue end
	local c, adj = NN[jn], RN.Adjacency[jn]
	if c.Y > 6 then continue end
	if isSignal[jn] then
		for _, a in adj do
			local new = RN0.Adjacency[jn] == nil
			local isNew = true
			for _, b in RN0.Adjacency[jn] or {} do if b.node == a.node then isNew = false end end
			if isNew then
				local d = flat(NN[a.node] - c).Unit
				local h = -d
				local r = h:Cross(Vector3.new(0, 1, 0)).Unit
				local cross, ahead = 0, 0
				for _, b in adj do
					local dot = flat(NN[b.node] - c).Unit:Dot(h)
					if math.abs(dot) < 0.5 then cross = math.max(cross, b.edge.width / 2) elseif dot > 0.9 then ahead = b.edge.width / 2 end
				end
				local side = math.max(a.edge.width / 2, ahead)
				local spot = c + h * (cross + 3.5) + r * (side + 3.5)
				table.insert(signs, { kind = "pole", jn = jn, from = a.node, spot = spot, d = d })
			end
		end
	else
		for _, a in adj do
			if RN.approachControl(jn, a.node) ~= "stop" then continue end
			local d = flat(NN[a.node] - c).Unit
			local h = -d
			local r = h:Cross(Vector3.new(0, 1, 0)).Unit
			local cross = 0
			for _, b in adj do
				if b.node ~= a.node then cross = math.max(cross, b.edge.width / 2) end
			end
			local spot = c + d * (cross + 4) + r * (a.edge.width / 2 + 3)
			table.insert(signs, { kind = "stop", jn = jn, from = a.node, spot = spot, d = d })
		end
	end
end
table.sort(signs, function(a, b) return a.jn .. a.from < b.jn .. b.from end)
for _, s in signs do print(("  %s at %s from %s: (%.1f, %.1f)"):format(s.kind, s.jn, s.from, s.spot.X, s.spot.Z)) end
print(("this block's new poles %d, stop signs %d"):format(#(function() local t = {} for _, s in signs do if s.kind == "pole" then table.insert(t, s) end end return t end)(), #(function() local t = {} for _, s in signs do if s.kind == "stop" then table.insert(t, s) end end return t end)()))
fs.writeFile(OUTDIR .. "/z2_signs.txt", (function()
	local t = {}
	for _, s in signs do table.insert(t, ("%s %s %s %.3f %.3f %.4f %.4f"):format(s.kind, s.jn, s.from, s.spot.X, s.spot.Z, s.d.X, s.d.Z)) end
	return table.concat(t, "\n") .. "\n"
end)())
-- every chain end of the block reached from Downtown's D1 and back (RoadNetwork.path)
local reach, miss = 0, {}
for jn in junctions do
	if RN.path("D1", jn) and RN.path(jn, "D1") then reach += 1 else table.insert(miss, jn) end
end
print(("this block's ends and junctions reached from D1 and back: %d, not: %d %s"):format(reach, #miss, table.concat(miss, " ")))
-- the planner
local CC = H.chaseConfig(nil)
local T1 = H.trafficModule(L.ROOT .. "src/Shared/Traffic.lua", CC)
local T2 = H.trafficModule(L.ROOT .. "src/Shared/Traffic.lua", CC)
local function run(T, name, R)
	local t0 = os.clock()
	local wire, info = T.build(R)
	print(("%s: %d cars (%d express), %d tours, %d dropped, %d forced turns, %.2f s"):format(name, info.cars, info.expressCars, info.tours, info.droppedTours, info.forcedTurns, os.clock() - t0))
	return wire
end
local RA, RB = H.roadNetwork(base), H.roadNetwork(src)
local wA = run(T1, "the planner today", RA)
local wB = run(T2, "the planner with Z2", RB)
local ok, msg = H.compareLines(H.planLines(wA), H.planLines(wB))
print("the plans, line for line (edge indices as they are): " .. msg)
-- the same with every key's edge index read as its two nodes (the regions after the mainland's block, west, east and
-- sky, have their edges' indices moved on by this block's new edges: the same roads)
local function translate(R, wire)
	local lines = H.planLines(wire)
	local out = {}
	for i, l in lines do
		out[i] = string.gsub(l, "keys=([%d,%.e%+%-]*)", function(list)
			local t = {}
			for k in string.gmatch(list, "[^,]+") do
				local key = tonumber(k)
				local e = R.Edges[key // 64]
				table.insert(t, (if e then e.a .. "|" .. e.b else "?") .. "/" .. tostring(key % 64))
			end
			return "keys=" .. table.concat(t, ",")
		end)
	end
	return out
end
local ok2, msg2 = H.compareLines(translate(RA, wA), translate(RB, wB))
print("the plans, line for line, each key read as its edge's two nodes: " .. msg2)
local pA, pB = T1.inflate(RA, wA), T2.inflate(RB, wB)
local ok3, msg3 = H.comparePoses(T1, pA, T2, pB, { 0, 137.25, 1000.5 })
print(msg3)
