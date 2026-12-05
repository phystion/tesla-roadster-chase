--!nocheck
-- tools/z2b_network.luau (contract Z2b, 2026-11-23): STARBURST's road network offline. src/Shared/RoadNetwork.lua as it
-- stands (today's: MX RURAL, Bowline), its MX MAIN block written again from a layout as 60_world.lua "net" and "slip"
-- write it (tools/z2_netlib.luau, ported line for line and proven on the built layout first), then the rural's "net"
-- again (trap 1: its WorldBounds line back), the module RUN; what stays, what goes, every old approach's control, the
-- slip sides, the light phases at the seam's lit crossings, the new traffic edges (none under 6, each continued at both
-- ends), the junctions' angles, every new node reached. Writes the network of each traffic set for z2b_traffic.luau.
--   lune run tools/z2b_network.luau [out dir] [layout A [layout B layout C]]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local L = require("./z2_lib")
local N = require("./z2_netlib")
local H = require("./z2_harness")
local V3 = roblox.Vector3
local OUT = process.args[1] or (L.WORK .. "tools/z2b_out")
pcall(fs.writeDir, OUT)
local base = (string.gsub(fs.readFile(L.ROOT .. "src/Shared/RoadNetwork.lua"), "\r", ""))
local lines = {}
local fails = 0
local function say(fmt: string, ...)
	local s = string.format(fmt, ...)
	print(s)
	table.insert(lines, s)
end
local function fail(fmt: string, ...)
	fails += 1
	say("FAIL: " .. fmt, ...)
end
local function boundsLine(t: string): string
	local w0 = string.find(t, "RoadNetwork.WorldBounds = ", 1, true)
	local w1 = string.find(t, "\n", w0, true)
	return string.sub(t, w0, w1)
end
local TODAY_BOUNDS = boundsLine(base)
local function withBounds(t: string): string
	local w0 = string.find(t, "RoadNetwork.WorldBounds = ", 1, true)
	local w1 = string.find(t, "\n", w0, true)
	return string.sub(t, 1, w0 - 1) .. TODAY_BOUNDS .. string.sub(t, w1 + 1)
end
local function write(W: any): string
	-- "net", then "slip", then the rural's "net" (its WorldBounds line: today's)
	return withBounds(N.slip(N.net(base, W), W))
end

-- 1. the port, proven: today's text from the built layout
local W0 = L.loadFile(L.WORK .. "layouts/main.lua", "main", {})
local again = write(W0)
say("today's RoadNetwork written again from the built layouts/main.lua (net, slip, the rural's net): the same text: %s", tostring(again == base))
if again ~= base then
	-- (the slip rows' blocks may stand in another order: compare as sets)
	local function sorted(t: string): string
		local ls = string.split(t, "\n")
		table.sort(ls)
		return table.concat(ls, "\n")
	end
	say("  ... the same lines in another order: %s", tostring(sorted(again) == sorted(base)))
	if sorted(again) ~= sorted(base) then fail("the port does not give today's network") end
end

local RN0 = H.roadNetwork(base)
local DISTRICT = function(p: Vector3): boolean
	return p.X > -300 + 0.5 and p.X < 1300 - 0.5 and p.Z > -5480 + 0.5 and p.Z < -4200 - 0.5
end
local SETS = { A = L.WORK .. "layouts/main_z2b.lua", B = L.WORK .. "tools/z2b_data/main_z2b_traffic_B.lua", C = L.WORK .. "tools/z2b_data/main_z2b_traffic_C.lua" }
-- (lune run tools/z2b_network.luau <out dir> <layout A> [<layout B> <layout C>]: another layout's networks, e.g. the flat design's)
if process.args[2] then SETS.A = process.args[2] end
if process.args[3] then SETS.B = process.args[3] end
if process.args[4] then SETS.C = process.args[4] end
for _, set in { "A", "B", "C" } do
	local W = L.loadFile(SETS[set], "main", {})
	assert(W.Z2b and W.Z2b.Set == string.sub(set, 1, 1), "the layout's set")
	local text = write(W)
	fs.writeFile(OUT .. "/RoadNetwork_z2b_" .. set .. ".lua.txt", text)
	local RN = H.roadNetwork(text)
	say("")
	say("=== SET %s (%s): RoadNetwork %d bytes", set, SETS[set], #text)
	if set == "A" then
		-- 2. nodes: every old node outside the district where it stood; the old nodes inside gone
		local moved, goneIn, goneOut = 0, {}, {}
		for n, p in RN0.Nodes do
			local q = RN.Nodes[n]
			if not q then
				if DISTRICT(p) then table.insert(goneIn, n) else table.insert(goneOut, n) end
			elseif (q - p).Magnitude > 1e-6 then
				moved += 1
				fail("node %s moved", n)
			end
		end
		table.sort(goneIn)
		say("old nodes: %d moved; gone inside the district %d (%s); gone outside %d", moved, #goneIn, table.concat(goneIn, " "), #goneOut)
		if #goneOut > 0 then fail("old nodes gone outside: %s", table.concat(goneOut, " ")) end
		local newN = 0
		for n, p in RN.Nodes do
			if not RN0.Nodes[n] then
				newN += 1
				if not DISTRICT(p) then fail("new node %s outside the district (%.1f, %.1f)", n, p.X, p.Z) end
			end
		end
		say("new nodes %d, all inside the district", newN)
		-- 3. edges: every old edge by its two nodes with the same options, but those inside
		local function same(e, f)
			return f and f.kind == e.kind and f.traffic == e.traffic and f.road == e.road and f.width == e.width and f.lanes == e.lanes and f.density == e.density
				and f.speed == e.speed
		end
		local byPair = {}
		for _, f in RN.Edges do
			byPair[f.a .. "|" .. f.b] = f
			byPair[f.b .. "|" .. f.a] = f
		end
		local kept, goneE, changedE = 0, {}, {}
		for _, e in RN0.Edges do
			local f = byPair[e.a .. "|" .. e.b]
			if same(e, f) then
				kept += 1
			elseif f then
				table.insert(changedE, e.a .. "-" .. e.b)
			else
				table.insert(goneE, ("%s-%s (%s)"):format(e.a, e.b, tostring(e.road)))
			end
		end
		say("old edges: %d of %d the same by their two nodes and options; gone %d: %s", kept, #RN0.Edges, #goneE, table.concat(goneE, ", "))
		if #changedE > 0 then fail("old edges with other options: %s", table.concat(changedE, " ")) end
		-- 4. every old approach's control (stop / signal / free) where both the junction and the approach stand
		local checked, changed = 0, 0
		for jn, adj in RN0.Adjacency do
			if RN.Nodes[jn] then
				for _, a in adj do
					if RN.Nodes[a.node] then
						local still = false
						for _, b in RN.Adjacency[jn] or {} do
							if b.node == a.node then still = true end
						end
						if still then
							checked += 1
							local c0, c1 = RN0.approachControl(jn, a.node), RN.approachControl(jn, a.node)
							if c0 ~= c1 then
								changed += 1
								fail("the approach into %s from %s: %s -> %s", jn, a.node, tostring(c0), tostring(c1))
							end
						end
					end
				end
			end
		end
		say("old approaches whose junction and neighbour both stand: %d, control changed: %d", checked, changed)
		-- the seam's junctions: every approach, old and new, its control (and at a lit one its light phase, by direction)
		for _, jn in { "MXJ_400_m4200", "MXJ_400_m5480", "MXJ_m300_m4840", "MXJ_1300_m4840" } do
			local function row(R)
				local t = {}
				for _, a in R.Adjacency[jn] do
					if a.node == "MXJ_CE2" or a.node == "MXJ_DW2" then continue end -- (contract Z2's court streets: gone with them)
					local d = (R.Nodes[a.node] - R.Nodes[jn]).Unit
					local dir = if math.abs(d.X) > math.abs(d.Z) then (if d.X > 0 then "E" else "W") else (if d.Z > 0 then "S" else "N")
					local ph = if R.approachControl(jn, a.node) == "signal" then (" phase " .. R.signalPhase(jn, a.node)) else ""
					table.insert(t, dir .. " " .. tostring(R.approachControl(jn, a.node)) .. ph)
				end
				table.sort(t)
				return table.concat(t, "; ")
			end
			local r0, r1 = row(RN0), row(RN)
			say("  %s: today [%s]; Starburst [%s]%s", jn, r0, r1, if r0 == r1 then " SAME" else "")
			if r0 ~= r1 then fail("the seam junction %s's approaches differ", jn) end
		end
		-- 5. slip sides
		local s0, s1 = RN0.slipSides(), RN.slipSides()
		local function key(s) return s.node .. ">" .. tostring(s.street or s.road) end
		local k0, k1 = {}, {}
		for _, s in s0 do table.insert(k0, key(s)) end
		for _, s in s1 do table.insert(k1, key(s)) end
		table.sort(k0)
		table.sort(k1)
		say("slip sides: today %d, Starburst %d, the same: %s", #s0, #s1, tostring(table.concat(k0, ",") == table.concat(k1, ",")))
		if table.concat(k0, ",") ~= table.concat(k1, ",") then fail("the slip sides differ") end
		-- 6. lights: the list and the offsets (a junction's place in the sorted list sets its offset)
		local idx0, idx1 = {}, {}
		for i, s in RN0.Signals do idx0[s] = i end
		for i, s in RN.Signals do idx1[s] = i end
		local shifted, goneS = 0, {}
		for s, i in idx0 do
			if not idx1[s] then table.insert(goneS, s) elseif idx1[s] ~= i then shifted += 1 end
		end
		say("lit junctions: today %d, Starburst %d; gone: %s; %d keep their light but move one place in the list (their offset %s)", #RN0.Signals,
			#RN.Signals, table.concat(goneS, " "), shifted, "changes: (i x 7.3) mod 33")
	end
	-- 7. the district's traffic edges (this set)
	local mine = {}
	for _, n in W.Z2b.chains do mine[n] = true end
	local tadj, nT, short, minLen = {}, 0, 0, math.huge
	for _, e in RN.Edges do
		if e.traffic then
			tadj[e.a] = (tadj[e.a] or 0) + 1
			tadj[e.b] = (tadj[e.b] or 0) + 1
		end
	end
	local ends = {}
	for _, e in RN.Edges do
		if e.traffic and mine[e.road] then
			nT += 1
			local len = (RN.Nodes[e.a] - RN.Nodes[e.b]).Magnitude
			minLen = math.min(minLen, len)
			if len < 6 then
				short += 1
				fail("set %s: traffic edge %s-%s is %.2f long", set, e.a, e.b, len)
			end
			for _, n in { e.a, e.b } do
				if (tadj[n] or 0) < 2 then table.insert(ends, n) end
			end
		end
	end
	local roads = {}
	for n in mine do
		for _, e in RN.Edges do
			if e.road == n and e.traffic then
				roads[n] = true
				break
			end
		end
	end
	local rl = {}
	for n in roads do table.insert(rl, n) end
	table.sort(rl)
	say("set %s: %d traffic edges on %d of the district's chains (%s); the shortest %.2f; under 6: %d; ends not continued: %d %s", set, nT, #rl,
		table.concat(rl, " "), minLen, short, #ends, table.concat(ends, " "))
	if #ends > 0 then fail("set %s: traffic edges not continued at %s", set, table.concat(ends, " ")) end
	-- 8. angles where traffic meets traffic (3 or more traffic edges): the crossing pairs' angle off square
	local worst, wn = 0, ""
	for n, k in tadj do
		if k >= 3 and string.sub(n, 1, 5) == "MXJ_S" then
			local dirs = {}
			for _, a in RN.Adjacency[n] do
				if a.edge.traffic then table.insert(dirs, (RN.Nodes[a.node] - RN.Nodes[n]).Unit) end
			end
			for i = 1, #dirs do
				for j = i + 1, #dirs do
					local ang = math.deg(math.acos(math.clamp(dirs[i]:Dot(dirs[j]), -1, 1)))
					-- (a pair either runs on, ~180, or crosses, ~90)
					local off = math.min(math.abs(ang - 90), math.abs(ang - 180))
					if off > worst then worst, wn = off, n end
				end
			end
		end
	end
	say("set %s: where traffic meets traffic, the worst angle off square or straight: %.1f degrees (at %s)", set, worst, wn)
	-- 9. every node of the district reached from Downtown's D1 and back
	local reach, miss = 0, {}
	for n, p in RN.Nodes do
		if not RN0.Nodes[n] then
			if RN.path("D1", n) and RN.path(n, "D1") then reach += 1 else table.insert(miss, n) end
		end
	end
	say("set %s: new nodes reached from D1 and back: %d, not: %d %s", set, reach, #miss, table.concat(miss, " "))
	if #miss > 0 then fail("set %s: unreached nodes", set) end
	if set == "A" then
		-- 10. the controls at the district's own junctions (what 45_signals' Jackpot pass stands: a STOP sign per "stop")
		local stops, lit, free = 0, 0, 0
		for n in RN.Nodes do
			if string.sub(n, 1, 5) == "MXJ_S" and #(RN.Adjacency[n] or {}) >= 3 then
				for _, a in RN.Adjacency[n] do
					local c = RN.approachControl(n, a.node)
					if c == "stop" then stops += 1 elseif c == "signal" then lit += 1 else free += 1 end
				end
			end
		end
		say("the district's own junctions' approaches: %d stop (a STOP sign each), %d lit, %d free", stops, lit, free)
	end
end
say("")
say("RESULT: %d failed", fails)
fs.writeFile(L.WORK .. "tools/z2b_network_last.txt", table.concat(lines, "\n") .. "\n")
