--!nocheck
-- tools/t1_layout.luau (contract T1b): layouts/main_t1.lua loaded as layout.lua loads it (its own checks run at load: no
-- two decks overlapping but round a shared node or by the pilot's height rule), against today's layouts/main.lua: every
-- chain the same but JAvWest / JAvEast (one node each, on their line) and the pilot's six; the pilot's chains' lengths,
-- grades, heights, the cover rule at every tube point, the spiral's numbers.
--   lune run tools/t1_layout.luau
local L = require("./z2_lib")
local fs = require("@lune/fs")
local out, fails = {}, 0
local function say(fmt, ...)
	local s = string.format(fmt, ...)
	print(s)
	table.insert(out, s)
end
local function fail(fmt, ...)
	fails += 1
	say("FAIL: " .. fmt, ...)
end
local W0 = L.loadFile(L.WORK .. "layouts/main.lua", "main", {})
local W1 = L.loadFile(L.WORK .. "layouts/main_t1.lua", "main", {})
say("both layouts load (main_t1.lua's own checks passed at load)")
local T = W1.T1b
assert(T, "no W.T1b")
local by0, by1 = {}, {}
for _, c in W0.Chains do by0[c.name] = c end
for _, c in W1.Chains do by1[c.name] = c end
local same, changed, new = 0, {}, {}
for name, c in by0 do
	local d = by1[name]
	if not d then
		fail("chain %s gone", name)
	else
		local eq = #c.nodes == #d.nodes
		if eq then
			for i, n in c.nodes do
				if d.nodes[i] ~= n or (d.pts[i] - c.pts[i]).Magnitude > 1e-9 then eq = false end
			end
		end
		if eq then same += 1 else table.insert(changed, name) end
	end
end
for name in by1 do
	if not by0[name] then table.insert(new, name) end
end
table.sort(changed)
table.sort(new)
say("chains: %d the same, changed %d (%s), new %d (%s)", same, #changed, table.concat(changed, " "), #new, table.concat(new, " "))
if #changed ~= 2 or changed[1] ~= "JAvEast" or changed[2] ~= "JAvWest" then fail("only JAvWest and JAvEast may change") end
for _, name in { "JAvWest", "JAvEast" } do
	local c, d = by0[name], by1[name]
	local extra = {}
	for i, n in d.nodes do
		if not table.find(c.nodes, n) then table.insert(extra, ("%s at %d (%.1f, %.1f, %.1f)"):format(n, i, d.pts[i].X, d.pts[i].Y, d.pts[i].Z)) end
	end
	-- the new node on the line between its neighbours, the rest in order, the junction indices moved with them
	local okLine = true
	for i, n in d.nodes do
		if not table.find(c.nodes, n) then
			local a, b = d.pts[i - 1], d.pts[i + 1]
			if math.abs(d.pts[i].X - a.X) > 1e-6 or math.abs(d.pts[i].X - b.X) > 1e-6 or not (d.pts[i].Z < a.Z and d.pts[i].Z > b.Z) then okLine = false end
			say("  %s: the new node's neighbours %s (%.0f from it) and %s (%.0f)", name, d.nodes[i - 1], (d.pts[i] - a).Magnitude, d.nodes[i + 1], (d.pts[i] - b).Magnitude)
		end
	end
	local js = {}
	for k, j in d.junctions or {} do
		local jo = c.junctions[k]
		if c.nodes[jo.i] ~= d.nodes[j.i] or jo.half ~= j.half then fail("%s: junction %d moved off its node", name, k) end
		table.insert(js, d.nodes[j.i])
	end
	say("  %s: %s; on the street's line: %s; junction nodes still %s", name, table.concat(extra, ", "), tostring(okLine), table.concat(js, " "))
	if #extra ~= 1 or not okLine then fail("%s: not one node on the line", name) end
end
-- the rest of the layout as before: the ground (sampled), the beds, the slips, the signals, the maps' rows but the six
for _, k in { "Slips", "Signals", "Beds" } do
	local a, b = W0[k] or {}, W1[k] or {}
	if #a ~= #b then fail("W.%s: %d -> %d", k, #a, #b) end
end
local gdiff = 0
for x = -600, 1600, 40 do
	for z = -6200, -5300, 40 do
		local h0, m0 = W0.height(x, z)
		local h1, m1 = W1.height(x, z)
		if math.abs(h0 - h1) > 1e-9 or m0 ~= m1 then gdiff += 1 end
	end
end
say("the layout's ground over the pilot's area (x -600 .. 1,600, z -6,200 .. -5,300 every 40): %d points differ", gdiff)
if gdiff > 0 then fail("the ground changed") end
say("the maps' road names: %d -> %d rows; spots %d -> %d", #W0.Map.roads, #W1.Map.roads, #W0.Spots, #W1.Spots)
-- the pilot's chains
local S = T.S
local function F(deckTop) return 4 * math.floor((deckTop - S.margin) / 4) end
local function Cc(deckTop, clear) return 4 * math.ceil((deckTop + clear + S.margin) / 4) end
for _, name in T.chains do
	local c = by1[name]
	local len, steep, lo, hi = 0, 0, math.huge, -math.huge
	for i = 2, #c.pts do
		local a, b = c.pts[i - 1], c.pts[i]
		local f = math.sqrt((b.X - a.X) ^ 2 + (b.Z - a.Z) ^ 2)
		len += f
		if f > 0.01 then steep = math.max(steep, math.abs(b.Y - a.Y) / f) end
	end
	for _, p in c.pts do
		lo, hi = math.min(lo, p.Y), math.max(hi, p.Y)
	end
	say("  %-14s root %-9s %2d nodes, %6.1f studs (flat), steepest %.2f %%, y %.2f .. %.2f, %s .. %s", name, c.root, #c.nodes, len, 100 * steep, lo, hi, c.nodes[1], c.nodes[#c.nodes])
end
-- the cover rule along the tubes: C (the cleared range's top) at most -8 = one full cell under the city's surface cell
local worst = -math.huge
for _, t in T.pieces.vault.tubes do
	local c = by1[t.chain]
	for _, p in c.pts do
		local top = p.Y + S.deckTop
		worst = math.max(worst, Cc(top, S.clear))
	end
end
say("tubes: the highest top of the cleared range %d (the rule: -8 or lower: a full cell [-8, -4) under the surface cell [-4, 0))", worst)
if worst > -8 then fail("a tube point too near the surface") end
local hallC = Cc(-36 + S.deckTop, S.hallClear)
say("the hall: floor -35.6, ceiling %.1f, cleared to %d, F %d", -36 + S.deckTop + S.hallClear, hallC, F(-36 + S.deckTop))
if hallC > -8 then fail("the hall's ceiling too near the surface") end
-- the spiral
local SH = T.shaft
local sp = by1.LoopSpiral
local turnLen = 2 * math.pi * SH.rc
say("the spiral: radius %d, one turn %.1f studs, grade %.2f %%, between the foot and the top over it %.1f (deck to deck)", SH.rc, turnLen, 100 * 36 / turnLen, sp.pts[#sp.pts].Y - sp.pts[1].Y)
say("  its first and last chords: %.2f and %.2f studs; the gate's first chord heads (%.3f, %.3f)", (sp.pts[2] - sp.pts[1]).Magnitude, (sp.pts[#sp.pts] - sp.pts[#sp.pts - 1]).Magnitude, 1, 0)
local wt = by1.LoopWestTube
say("the west portal: x %.1f, deck node %.2f; the west gate's T at (%.0f, %.0f)", wt.pts[#wt.pts].X, wt.pts[#wt.pts].Y, by1.LoopWestGate.pts[#by1.LoopWestGate.pts].X, by1.LoopWestGate.pts[#by1.LoopWestGate.pts].Z)
-- the under block compiles
local blk = T.underBlock()
local ok, err = pcall(function() return require("@lune/luau").compile("local RoadNetwork, Edges = {}, {}\n" .. blk) end)
say("the RoadNetwork block (%d bytes) compiles: %s %s", #blk, tostring(ok), if ok then "" else tostring(err))
if not ok then fail("the block does not compile") end
say("RESULT: %d failed", fails)
fs.writeFile(L.WORK .. "tools/t1_data/t1_layout_last.txt", table.concat(out, "\n") .. "\n")
