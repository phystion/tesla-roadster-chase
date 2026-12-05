--!nocheck
-- tools/z5_layout_check.luau (contract Z5, phase 2): layouts/main_z5.lua loaded as layout.lua loads it (its own checks run
-- at load: the layout's, then the Z5 block's own: no two decks overlap but round a shared node or 18+ apart over and
-- under), against today's layouts/main.lua: every chain of today the same; the block's chains, their nodes, the ground
-- (W.height in the district = the block's, outside = today's); the two fallbacks the same but for their traffic. Writes
-- tools/z5_data/layout_dump.json (the block's data as loaded: for the picture and the checks).
--   lune run tools/z5_layout_check.luau
local L = require("./z2_lib")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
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
local t0 = os.clock()
local W0 = L.loadFile(L.WORK .. "layouts/main.lua", "main", {})
local W1 = L.loadFile(L.WORK .. "layouts/main_z5.lua", "main", {})
say("both layouts load (main_z5.lua's own checks passed at load) in %.1f s", os.clock() - t0)
local Z = W1.Z5
assert(Z, "no W.Z5")
local by0, by1 = {}, {}
for _, c in W0.Chains do by0[c.name] = c end
for _, c in W1.Chains do by1[c.name] = c end
local same, changed, new = 0, {}, {}
for name, c in by0 do
	local d = by1[name]
	if not d then
		fail("chain %s gone", name)
	else
		local eq = #c.nodes == #d.nodes and c.width == d.width and c.traffic == d.traffic and c.root == d.root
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
table.sort(new)
say("chains: today's %d: %d the same, %d changed %s; new %d (the block's: %d)", #W0.Chains, same, #changed, table.concat(changed, " "), #new, #Z.chains)
if #changed > 0 then fail("an old chain changed") end
if #new ~= #Z.chains then fail("new chains are not the block's") end
-- the rest of the layout as before
for _, k in { "Slips", "Signals", "Beds" } do
	local a, b = W0[k] or {}, W1[k] or {}
	if #a ~= #b then fail("W.%s: %d -> %d", k, #a, #b) end
end
local ex = {}
for n in W1.Existing do
	if not W0.Existing[n] then table.insert(ex, n) end
end
table.sort(ex)
say("W.Existing gains: %s; W.Slips %d, W.Signals %d, W.Beds %d (all as today)", table.concat(ex, " "), #W1.Slips, #W1.Signals, #W1.Beds)
-- the ground: outside the district today's, inside the block's
local diffOut, inside, samples = 0, 0, 0
for x = 11200, 13200, 16 do
	for z = -6400, -2800, 16 do
		samples += 1
		local h0, m0 = W0.height(x, z)
		local h1, m1 = W1.height(x, z)
		if Z.inDistrict(x, z) then
			inside += 1
			local g = Z.groundAt(x, z)
			if not g or math.abs(g - h1) > 1e-9 then fail("W.height in the district is not the block's at (%d, %d)", x, z) end
		elseif math.abs(h0 - h1) > 1e-9 or m0 ~= m1 then
			diffOut += 1
		end
	end
end
say("the ground every 16 studs over x 11,200 .. 13,200, z -6,400 .. -2,800: %d samples, %d in the district (the block's), outside %d differ from today", samples, inside, diffOut)
if diffOut > 0 then fail("the ground outside the district changed") end
-- far away: the same
local far = 0
for x = -9000, 14000, 500 do
	for z = -9000, 9000, 500 do
		if not Z.inDistrict(x, z) then
			local h0 = W0.height(x, z)
			local h1 = W1.height(x, z)
			if math.abs(h0 - h1) > 1e-9 then far += 1 end
		end
	end
end
say("the ground over the whole mainland every 500 outside the district: %d differ", far)
if far > 0 then fail("the ground elsewhere changed") end
-- the block's chains
local tot, onGrade, steep, lo, hi = 0, 0, 0, math.huge, -math.huge
for _, name in Z.chains do
	local c = by1[name]
	local len = 0
	for i = 2, #c.pts do
		local a, b = c.pts[i - 1], c.pts[i]
		local f = math.sqrt((b.X - a.X) ^ 2 + (b.Z - a.Z) ^ 2)
		len += f
		if math.abs(b.Y - a.Y) > 0.01 then onGrade += f end
		if f > 0.01 then steep = math.max(steep, math.abs(b.Y - a.Y) / f) end
	end
	for _, p in c.pts do
		lo, hi = math.min(lo, p.Y), math.max(hi, p.Y)
	end
	tot += len
end
say("the block's chains: %d, %.0f studs (flat), %.0f on a grade (%.1f %%), heights %.1f .. %.1f, the steepest chord %.2f %%", #Z.chains, tot, onGrade, 100 * onGrade / tot, lo, hi, 100 * steep)
say("its own deck check: %d segment pairs looked at, %d points where two decks pass 18+ apart (the bridges)", Z.ownCheck.pairs, Z.ownCheck.overPoints)
-- the fallbacks: the same but their traffic
for _, letter in { "A", "C" } do
	local Wf = L.loadFile(L.WORK .. "tools/z5_data/main_z5_traffic_" .. letter .. ".lua", "main", {})
	local diff, trafficOn = 0, {}
	for _, c in Wf.Chains do
		local d = by1[c.name]
		if not d or #d.nodes ~= #c.nodes then diff += 1 end
		if Wf.Z5.mine[c.name] and c.traffic ~= false then table.insert(trafficOn, c.name) end
	end
	table.sort(trafficOn)
	say("the other set %s loads: %d chains differ in nodes; carrying traffic: %s", letter, diff, table.concat(trafficOn, " "))
	if diff > 0 then fail("fallback %s differs in more than traffic", letter) end
end
local onA = {}
for _, name in Z.chains do
	if by1[name].traffic ~= false then table.insert(onA, name) end
end
table.sort(onA)
say("the delivered set %s (layouts/main_z5.lua) carrying traffic: %s", W1.Z5.Set, table.concat(onA, " "))
-- the dump for the picture and the checks
local function v3(p) return { p.X, p.Y, p.Z } end
local dump = { chains = {}, walkQ = Z.walkQ, walkP = Z.walkP, walls = Z.walls, parapets = Z.parapets, pavings = Z.pavings, lots = Z.lots,
	buildings = Z.buildings, trees = Z.trees, benches = Z.benches, plaza = Z.plaza, fountain = Z.fountain, paths = Z.paths, ring = Z.ring,
	bridges = Z.bridges, junctions = Z.junctions, circles = Z.circles, outline = Z.outline, mapCut = Z.mapCut, goesBuildings = Z.goesBuildings }
for _, name in Z.chains do
	local c = by1[name]
	local pts = {}
	for _, p in c.pts do table.insert(pts, v3(p)) end
	table.insert(dump.chains, { name = name, z5 = c.z5, width = c.width, walk = c.walk, nodes = c.nodes, pts = pts, trim0 = c.trim0, trim1 = c.trim1,
		widths = c.widths, traffic = c.traffic ~= false, lowStart = c.lowStart == true })
end
fs.writeFile(L.WORK .. "tools/z5_data/layout_dump.json", serde.encode("json", dump))
say("RESULT: %d failed", fails)
fs.writeFile(L.WORK .. "tools/z5_data/z5_layout_check_last.txt", table.concat(out, "\n") .. "\n")
