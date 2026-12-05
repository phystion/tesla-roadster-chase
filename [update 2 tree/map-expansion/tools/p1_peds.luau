--!nocheck
-- tools/p1_peds.luau (contract P1, 2026-11-24; PEDS EVERYWHERE 2026-11-24): the game's own Shared/Peds (today's =
-- src/Shared/Peds.lua, staged = fixes/stage_peds/src/Shared/Peds.lua) on the game's own RoadNetwork and a real
-- Traffic.build + inflate, offline in Lune through tools/z2_harness.luau (read only). Its `Random` is a stand-in
-- (xorshift32), NOT Roblox's: the traffic plan and the people differ from Studio's, but the old and the staged module
-- get the SAME stand-in, so "identical" between them is exact, and every rule is checked on a real plan of this network.
--   lune run tools/p1_peds.luau identity            today's Peds vs the staged one with PedWalks empty / full (group 0)
--   lune run tools/p1_peds.luau build [walks]       build time per group, Peds.near cost, memory; dumps the routes
--                                                   (tools/p1_data/routes.json) for the coverage / height proof
--   lune run tools/p1_peds.luau sim <from> <to> [groups]   the never-hit + lights check (the original ped_check "sim")
--   [walks] = a PedWalks file (default fixes/stage_peds/src/Shared/PedWalks.lua)
local H = require("./z2_harness")
local fs, serde, process = H.fs, H.serde, H.process
local roblox = require("@lune/roblox")
local V3 = roblox.Vector3

local ROOT, WORK = H.ROOT, H.WORK
local STAGE = WORK .. "fixes/stage_peds/src/Shared/"
local DATA = WORK .. "tools/p1_data/"
local mode = process.args[1] or "build"

local RNsrc = H.read(ROOT .. "src/Shared/RoadNetwork.lua")
local RN = H.roadNetwork(RNsrc)
local CC = H.chaseConfig(nil)
-- (the game's Traffic, with its local carArc handed out for the sim's car grid: one line added in memory, the file untouched)
local Traffic = (function()
	local src = H.read(ROOT .. "src/Shared/Traffic.lua")
	local a = string.find(src, "\nreturn Traffic%s*$")
	assert(a, "Traffic's last line")
	src = string.sub(src, 1, a) .. "Traffic.carArcForTests = carArc\nreturn Traffic\n"
	return H.loadSource("Traffic", src, function(n)
		if n == "ChaseConfig" then
			return CC
		end
		return H.sharedDep(n)
	end)
end)()

-- the traffic plan: built once and kept (its wire) for this exact network
local function wirePath()
	-- (ROUND 5: the key carries Traffic.Seed too: 20261020 -> 20261028 left ChaseConfig's size the same)
	local ccSrc = H.read(ROOT .. "src/Shared/ChaseConfig.lua")
	local key = #RNsrc .. "_" .. #H.read(ROOT .. "src/Shared/Traffic.lua") .. "_" .. #ccSrc .. "_" .. (string.match(ccSrc, "Seed = (%d+)") or "x")
	return DATA .. "wire_" .. key .. ".json"
end
local function trafficPlan()
	local path = wirePath()
	local wire
	if fs.isFile(path) then
		wire = serde.decode("json", fs.readFile(path))
		print("traffic wire from " .. path)
	else
		local t0 = os.clock()
		local w, info = Traffic.build(RN)
		print(("Traffic.build: %d cars, %d tours, %d dropped, attempt %d, %.1f s CPU (Lune)"):format(info.cars, info.tours, info.droppedTours, info.attempt, os.clock() - t0))
		fs.writeFile(path, serde.encode("json", w))
		wire = serde.decode("json", fs.readFile(path)) -- (the same numbers either way)
	end
	local t0 = os.clock()
	local plan = Traffic.inflate(RN, wire)
	print(("Traffic.inflate: %d cars, %d tours, %.2f s"):format(#plan.cars, #plan.tours, os.clock() - t0))
	return plan
end

local function pedsModule(pedsPath, cfgPath, walksPath)
	local cfg = H.loadSource("PedConfig", H.read(cfgPath), function(n) error("PedConfig requires " .. n) end)
	local walks = walksPath and H.loadSource("PedWalks", H.read(walksPath), function(n) error("PedWalks requires " .. n) end)
	local Peds = H.loadSource("Peds", H.read(pedsPath), function(n)
		if n == "ChaseConfig" then
			return CC
		elseif n == "PedConfig" then
			return cfg
		elseif n == "PedWalks" then
			return walks
		end
		error("Peds requires " .. n)
	end)
	return Peds, cfg, walks
end

local function v(p)
	return ("%.17g,%.17g,%.17g"):format(p.X, p.Y, p.Z)
end
local function pedLines(plan, Peds, ids, moments)
	local out = {}
	for _, ped in plan.peds do
		if not ids or ids[ped.id] then
			table.insert(out, ("ped %d run %s speed %.17g look %d lo %s hi %s P %.17g phase %.17g seed %d steps %d"):format(ped.id, tostring(ped.run), ped.speed, ped.look, v(ped.lo), v(ped.hi), ped.P, ped.phase, ped.seed, #ped.steps))
			for _, st in ped.steps do
				table.insert(out, ("  %s %s %s %.17g %s %s"):format(st.kind, v(st.p0), v(st.p1), st.len, tostring(st.x), tostring(st.rest)))
			end
			for _, t in moments do
				local p, d, m = Peds.at(plan, ped, t)
				table.insert(out, ("  at %.17g %s %s %s"):format(t, v(p), v(d), m))
			end
		end
	end
	return out
end

-- (tests: each group's place in plan.peds, which holds the groups' people in build order while nothing is dropped)
local function indexGroups(plan)
	local i = 0
	for _, g in plan.groups do
		g.first = i + 1
		i += #g.peds
		g.last = i
	end
end

if mode == "identity" then
	local tp = trafficPlan()
	local walksFull = process.args[2] or (STAGE .. "PedWalks.lua")
	local moments = {}
	for k = 0, 39 do
		table.insert(moments, 1000 + k * 61.7)
	end
	-- (today's = the Peds before P1 (fixes/stage_peds/phase2_pre); src now holds P1's phase 2, pushed)
	local Old = pedsModule(WORK .. "fixes/stage_peds/phase2_pre/src/Shared/Peds.lua", WORK .. "fixes/stage_peds/phase2_pre/src/Shared/PedConfig.lua", nil)
	local New0 = pedsModule(STAGE .. "Peds.lua", STAGE .. "PedConfig.lua", DATA .. "PedWalks_empty.lua")
	local t0 = os.clock()
	local pOld = Old.build(RN, tp)
	local cOld = os.clock() - t0
	t0 = os.clock()
	local pNew = New0.build(RN, tp)
	local cNew = os.clock() - t0
	local A, B = pedLines(pOld, Old, nil, moments), pedLines(pNew, New0, nil, moments)
	local ok, msg = H.compareLines(A, B)
	print(("EMPTY PedWalks: %s; peds %d / %d, corners %d / %d, crossings %d / %d; build %.3f / %.3f s"):format(if ok then "IDENTICAL" else "DIFFERENT", pOld.n, pNew.n, #pOld.corners, #pNew.corners, #pOld.crossings, #pNew.crossings, cOld, cNew))
	print("  " .. msg)
	local openOld, openNew = 0, 0
	for i, x in pOld.crossings do
		if x.open then openOld += 1 end
		if pNew.crossings[i].open ~= x.open or pNew.crossings[i].node ~= x.node then
			print("  crossing " .. i .. " differs")
		end
		if pNew.crossings[i].open then openNew += 1 end
	end
	print(("  open crossings %d / %d"):format(openOld, openNew))
	if fs.isFile(walksFull) then
		local NewF = pedsModule(STAGE .. "Peds.lua", STAGE .. "PedConfig.lua", walksFull)
		-- (a fresh traffic plan object: Peds caches per plan)
		local tp2 = Traffic.inflate(RN, serde.decode("json", fs.readFile(wirePath() --[[ ROUND 5: this network's own wire, not the first in the folder ]])))
		local pF = NewF.build(RN, tp2)
		while NewF.grow(pF, RN, tp2) do end
		local ids = {}
		for i = 1, 90 do ids[i] = true end
		local A2 = pedLines(pOld, Old, nil, moments)
		local B2 = pedLines(pF, NewF, ids, moments)
		local ok2, msg2 = H.compareLines(A2, B2)
		print(("FULL PedWalks, group 0 (ids 1..90): %s; whole plan %d peds in %d groups"):format(if ok2 then "IDENTICAL" else "DIFFERENT", pF.n, #pF.groups))
		print("  " .. msg2)
		-- the cities built in the opposite order (as another client, arriving elsewhere, would): every ped the same
		local NewR = pedsModule(STAGE .. "Peds.lua", STAGE .. "PedConfig.lua", walksFull)
		local tp3 = Traffic.inflate(RN, serde.decode("json", fs.readFile(wirePath() --[[ ROUND 5: this network's own wire, not the first in the folder ]])))
		local pR = NewR.build(RN, tp3)
		local rev = {}
		for i = #pR.pending, 1, -1 do table.insert(rev, pR.pending[i]) end
		pR.pending = rev
		while NewR.grow(pR, RN, tp3) do end
		local function byId(plan, P)
			local sorted = table.clone(plan.peds)
			table.sort(sorted, function(a, b) return a.id < b.id end)
			local fake = { peds = sorted }
			local out = {}
			for _, ped in sorted do
				table.insert(out, ("ped %d run %s speed %.17g look %d P %.17g phase %.17g seed %d steps %d"):format(ped.id, tostring(ped.run), ped.speed, ped.look, ped.P, ped.phase, ped.seed, #ped.steps))
				for _, st in ped.steps do
					table.insert(out, ("  %s %s %s %.17g"):format(st.kind, v(st.p0), v(st.p1), st.len))
				end
				for k = 0, 5 do
					local p, dd, m = P.at(plan, ped, 1000 + k * 397.1)
					table.insert(out, ("  at %s %s %s"):format(v(p), v(dd), m))
				end
			end
			return out
		end
		local ok3, msg3 = H.compareLines(byId(pF, NewF), byId(pR, NewR))
		print(("CITIES BUILT IN THE OPPOSITE ORDER: %s (every one of %d peds: route, timing, 6 moments)"):format(if ok3 then "IDENTICAL" else "DIFFERENT", pR.n))
		print("  " .. msg3)
	end
	return
end

if mode == "groupsame" then
	-- ROUND 6 (P1b): every ped of the groups two PedWalks files share, built from each (all cities), compared by id:
	-- route, timing and 6 moments. lune run p1_peds.luau groupsame <walksA> <walksB>
	local A, B = process.args[2], process.args[3]
	local function built(path)
		local P = pedsModule(STAGE .. "Peds.lua", STAGE .. "PedConfig.lua", path)
		local tpx = Traffic.inflate(RN, serde.decode("json", fs.readFile(wirePath())))
		local plan = P.build(RN, tpx)
		while P.grow(plan, RN, tpx) do end
		return plan, P
	end
	local pA, PA = built(A)
	local pB, PB = built(B)
	local groupsA = {}
	for _, g in pA.groups do
		groupsA[g.id] = true
	end
	local function lines(plan, P)
		local sorted = {}
		for _, ped in plan.peds do
			if groupsA[math.floor(ped.id / 1000)] or ped.id <= 999 then
				table.insert(sorted, ped)
			end
		end
		table.sort(sorted, function(a, b) return a.id < b.id end)
		local out = {}
		for _, ped in sorted do
			table.insert(out, ("ped %d run %s speed %.17g look %d P %.17g phase %.17g seed %d steps %d"):format(ped.id, tostring(ped.run), ped.speed, ped.look, ped.P, ped.phase, ped.seed, #ped.steps))
			for _, st in ped.steps do
				table.insert(out, ("  %s %s %s %.17g"):format(st.kind, v(st.p0), v(st.p1), st.len))
			end
			for k = 0, 5 do
				local p, dd, m = P.at(plan, ped, 1000 + k * 397.1)
				table.insert(out, ("  at %s %s %s"):format(v(p), v(dd), m))
			end
		end
		return out, #sorted
	end
	local la, na = lines(pA, PA)
	local lb, nb = lines(pB, PB)
	local ok, msg = H.compareLines(la, lb)
	print(("GROUPS OF %s (%d peds) in %s (%d peds): %s"):format(A, na, B, nb, if ok then "IDENTICAL" else "DIFFERENT"))
	print("  " .. msg)
	print(("  whole plans: %d / %d peds, %d / %d groups"):format(pA.n, pB.n, #pA.groups, #pB.groups))
	return
end

local walksPath = process.args[2] or (STAGE .. "PedWalks.lua")
if mode == "sim" then
	walksPath = process.args[5] or (STAGE .. "PedWalks.lua")
end
if mode == "slices" then
	-- (Peds' task.wait hands the frame back: the harness resumes it once a "frame" and times each resume = one slice)
	H.GLOBALS.task = { wait = function() coroutine.yield() end }
end
local Peds, PedConfig, Walks = pedsModule(STAGE .. "Peds.lua", STAGE .. "PedConfig.lua", walksPath)
local tp = trafficPlan()

if mode == "build" then
	local mem0 = collectgarbage("count")
	local t0 = os.clock()
	local plan = Peds.build(RN, tp)
	local cpuCore = os.clock() - t0
	print(("Peds.build (Downtown + Uptown only, as the client starts): %.3f s CPU, %d peds"):format(cpuCore, plan.n))
	while true do
		local g0 = os.clock()
		local grp = Peds.grow(plan, RN, tp)
		if not grp then break end
		print(("  Peds.grow %-13s %.3f s CPU"):format(grp.name, os.clock() - g0))
	end
	local cpu = os.clock() - t0
	local mem1 = collectgarbage("count")
	indexGroups(plan)
	-- the plan's size by structure, at Roblox Luau's sizes (a table ~64 B + 16 B an array slot + 32 B a hash slot; a
	-- Vector3 / number / boolean is a 16 B value in its slot; strings shared): every table reachable from the plan once,
	-- the traffic plan and the road network's own tables left out (they exist anyway)
	local function sizeOf(root)
		local seen = { [tp] = true, [RN] = true, [RN.Nodes] = true, [RN.Edges] = true, [RN.Adjacency] = true }
		for _, e in RN.Edges do seen[e] = true end
		local tables, slots = 0, 0
		local stack = { root }
		while #stack > 0 do
			local t = table.remove(stack)
			if not seen[t] then
				seen[t] = true
				tables += 1
				local na = #t
				for k, val in t do
					local isArr = type(k) == "number" and k >= 1 and k <= na and k == math.floor(k)
					slots += if isArr then 16 else 32
					if type(val) == "table" then table.insert(stack, val) end
					if type(k) == "table" then table.insert(stack, k) end
				end
			end
		end
		return tables * 64 + slots, tables
	end
	local bytes, ntab = sizeOf(plan)
	-- per city: its own peds, corners and crossings
	local memOf = {}
	do
		for _, g in plan.groups do
			memOf[g.name] = sizeOf({ peds = g.peds, corners = g.cornerList, crossings = g.crossingList })
		end
	end
	-- a lap's schedule (each drawn or picked ped keeps its current one): per ped, at Roblox's sizes
	local lapBytes = 0
	do
		local n = 0
		for i = 1, plan.n, 13 do
			local lap = Peds.lap(plan, plan.peds[i], 5)
			lapBytes += sizeOf(lap)
			n += 1
		end
		lapBytes /= n
	end
	print(("  a lap's schedule (kept per ped once it has been picked or drawn): %.1f KB on average"):format(lapBytes / 1024))
	print(("Peds.build: %d peds, %d corners, %d crossings, %.3f s CPU (Lune); plan %.0f KB by structure (%d tables), Lune heap +%.0f KB (with garbage)"):format(plan.n, #plan.corners, #plan.crossings, cpu, bytes / 1024, ntab, mem1 - mem0))
	local core = plan.groups[1]
	local dens = PedConfig.Count / core.walked * 1000
	print(("  group 0 density: %d peds on %.0f studs of sidewalk side = %.3f per 1,000 studs"):format(PedConfig.Count, core.walked, dens))
	for _, g in plan.groups do
		print(("  group %-14s id %d: peds %4d (ids %d..%d), walked %7.0f studs (%5.1f at core density), corners %4d, crossings %4d open %4d (lights %d), CPU %.3f s, %.0f KB"):format(
			g.name, g.id, g.last - g.first + 1, plan.peds[g.first] and plan.peds[g.first].id or 0, plan.peds[g.last] and plan.peds[g.last].id or 0, g.walked, g.walked * dens / 1000, g.corners, g.crossings, g.open, g.lights, g.cpu, memOf[g.name] / 1024))
	end
	-- Peds.near: the pick (every Draw.PickEvery s), at each group's busiest-looking spot (a ped's position) and far away
	local function nearCost(pos, radius, reps)
		local t = 5000
		local c0 = os.clock()
		local n = 0
		for r = 1, reps do
			n = #Peds.near(plan, pos, radius, t + r * 0.25)
		end
		return (os.clock() - c0) / reps * 1e6, n
	end
	for _, g in plan.groups do
		local ped = plan.peds[g.first]
		if ped then
			local p = Peds.at(plan, ped, 5000)
			local us, n = nearCost(p, 280, 200)
			local us2, n2 = nearCost(p, 200, 200)
			print(("  Peds.near at %s's first ped: r 280 -> %d peds, %.0f us; r 200 (phone) -> %d, %.0f us"):format(g.name, n, us, n2, us2))
		end
	end
	local usFar = nearCost(V3.new(0, 0, 20000), 280, 200)
	print(("  Peds.near far from everyone: %.0f us"):format(usFar))
	-- Peds.at per drawn ped per frame (a cached lap), 14 peds x 600 frames
	local some = {}
	for i = 1, 14 do
		some[i] = plan.peds[(i * 97) % plan.n + 1]
	end
	for _, ped in some do Peds.at(plan, ped, 7000) end
	local c0 = os.clock()
	local calls = 0
	for f = 1, 600 do
		for _, ped in some do
			Peds.at(plan, ped, 7000 + f / 60)
			calls += 1
		end
	end
	print(("  Peds.at: %.2f us a call (cached lap), 14 drawn = %.3f ms a frame"):format((os.clock() - c0) / calls * 1e6, (os.clock() - c0) / 600 * 1000))
	-- a lap's schedule (each ped once a lap)
	c0 = os.clock()
	local nl = 0
	for i = 1, plan.n, 7 do
		Peds.lap(plan, plan.peds[i], 3)
		nl += 1
	end
	print(("  Peds.lap: %.3f ms a lap"):format((os.clock() - c0) / nl * 1000))
	-- dump the routes for the proof: every step's ends, per ped, with its group; and the crossings
	local routes = {}
	for gi, g in plan.groups do
		for i = g.first, g.last do
			local ped = plan.peds[i]
			local st = {}
			for _, s in ped.steps do
				table.insert(st, { s.kind, s.p0.X, s.p0.Y, s.p0.Z, s.p1.X, s.p1.Y, s.p1.Z, s.along == true, s.x or 0 })
			end
			table.insert(routes, { id = ped.id, g = gi - 1, run = ped.run, steps = st })
		end
	end
	local xs = {}
	for _, x in plan.crossings do
		table.insert(xs, { id = x.id, node = x.node, other = x.leg.other, open = x.open == true, lights = x.lights, q0 = { x.q0.X, x.q0.Y, x.q0.Z }, q1 = { x.q1.X, x.q1.Y, x.q1.Z } })
	end
	local cs = {}
	for _, c in plan.corners do
		local p = c.at
		table.insert(cs, { id = c.id, node = c.node, x = p.X, z = p.Z, moves = #c.moves })
	end
	local gs = {}
	for _, g in plan.groups do
		table.insert(gs, { name = g.name, id = g.id, first = g.first, last = g.last, walked = g.walked, open = g.open, lights = g.lights, crossings = g.crossings, corners = g.corners, cpu = g.cpu })
	end
	fs.writeFile(DATA .. "routes.json", serde.encode("json", { routes = routes, crossings = xs, corners = cs, groups = gs, density = dens, buildCpu = cpu, memKB = bytes / 1024 }))
	-- each group's walked length, for p1_walks.py's head counts
	local wk = {}
	for _, g in plan.groups do
		wk[g.name] = g.walked
	end
	fs.writeFile(DATA .. "walked.json", serde.encode("json", wk))
	print("  routes -> " .. DATA .. "routes.json")
	return
end

if mode == "segments" then
	-- every walk any ped of a city group could take, through the staged module's own routeSteps, at the sideways offsets
	-- -Lateral, 0, +Lateral. Pass 1: each move out of each corner alone: its along piece (tagged with its LEG: chain, the
	-- edge's place in its chain, the chain side) or the pieces to and from its crossing's kerbs (tagged with the CROSSING:
	-- "node>other"). Pass 2: each move followed by each next move: the pieces not seen in pass 1 are the TURN round the
	-- corner between them (tagged with the CORNER: "node>A.other>B.other").
	local plan = Peds.build(RN, tp)
	while Peds.grow(plan, RN, tp) do end
	indexGroups(plan)
	-- ROUND 4 (P1b, 2026-11-24): EVERY crossing of a city, open or not. Which crossings are open (Peds' tryCrossing) depends
	-- on the traffic plan, and Lune's stand-in Random gives a different plan from Studio's: round 3 proved only the
	-- crossings open HERE, and the Studio survey found signal poles on crossings closed here but open there. The closed
	-- ones' moves are put back (as addGroup made them before it took them out) for these pieces only.
	local reopened = 0
	for _, g in plan.groups do
		if g.id ~= 0 then
			for _, x in g.crossingList do
				if not x.open then
					local A = x.leg
					local c1, c2 = A.side[1], A.side[-1]
					if c1 and c2 then
						table.insert(c1.moves, { x = x.id, side = 1, to = c2, leg = A, toLeg = A })
						table.insert(c2.moves, { x = x.id, side = -1, to = c1, leg = A, toLeg = A })
						reopened += 1
					end
				end
			end
		end
	end
	print(("segments: %d city crossings closed by this traffic plan put back for the proof"):format(reopened))
	local Lat = PedConfig.Route.Lateral
	local posOf = {}
	for _, ch in RN.Chains do
		for i = 1, #ch.nodes - 1 do
			local e = RN.edgeBetween(ch.nodes[i], ch.nodes[i + 1])
			if e and e.road == ch.name then
				posOf[e] = i
			end
		end
	end
	local ranges = {}
	do
		local c0 = 1
		for gi, g in plan.groups do
			ranges[gi] = { c0, c0 + g.corners - 1, g }
			c0 += g.corners
		end
	end
	local function legTag(c, leg)
		-- the chain side the leg's walk is on: the corner is on the leg's left (side 1) when c == leg.side[1]
		local s = if leg.side[1] == c then 1 else -1
		local e = leg.edge
		local atA = c.node == e.a
		local chainSide = if (s == 1) == atA then "L" else "R"
		return ("%s|%s|%d"):format(e.road, chainSide, posOf[e] or 0)
	end
	local segs, seen = {}, {}
	local function key(p0, p1)
		return ("%.2f,%.2f,%.2f|%.2f,%.2f,%.2f"):format(p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z), ("%.2f,%.2f,%.2f|%.2f,%.2f,%.2f"):format(p1.X, p1.Y, p1.Z, p0.X, p0.Y, p0.Z)
	end
	local function add(kind, p0, p1, tag, gid)
		local k1, k2 = key(p0, p1)
		if seen[k1] or seen[k2] then
			return
		end
		seen[k1] = true
		table.insert(segs, { kind, p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, tag, gid })
	end
	local nRoutes = 0
	for pass = 1, 2 do
		for _, rg in ranges do
			local g = rg[3]
			if g.id ~= 0 then
				for cid = rg[1], rg[2] do
					local c = plan.corners[cid]
					for _, mv in c.moves do
						local nexts = { false }
						if pass == 2 then
							nexts = {}
							for _, mv2 in mv.to.moves do
								if mv2.to ~= c then
									table.insert(nexts, mv2)
								end
							end
						end
						for _, lat in { -Lat, 0, Lat } do
							for _, mv2 in nexts do
								local moves = { mv }
								if mv2 then
									table.insert(moves, mv2)
								end
								nRoutes += 1
								for _, st in Peds.routeSteps(plan, c, moves, lat, 0) do
									if st.kind == "rest" then
										break
									end
									if st.kind == "cross" and pass == 1 then
										-- (ROUND 3: the crossing line itself, tested as the survey does)
										add("cross", st.p0, st.p1, c.node .. ">" .. plan.crossings[mv.x].leg.other, g.id)
									end
									if st.kind == "walk" then
										if pass == 1 then
											if st.along then
												add("along", st.p0, st.p1, legTag(c, mv.leg), g.id)
											else
												add("kerb", st.p0, st.p1, c.node .. ">" .. plan.crossings[mv.x].leg.other, g.id)
											end
										else
											local t = mv.to
											add("turn", st.p0, st.p1, t.node .. ">" .. t.A.other .. ">" .. t.B.other, g.id)
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end
	fs.writeFile(DATA .. "segments.json", serde.encode("json", segs))
	print(("segments: %d walk pieces from %d trial routes -> %s"):format(#segs, nRoutes, DATA .. "segments.json"))
	return
end

if mode == "sim" then
	-- The original ped_check "sim", per moment instead of per ped (every car placed once a moment in a 32-stud grid, then
	-- each ped's neighbours read from it: the same cars Traffic.query(plan, pos, 20, t) returns, by the same position
	-- maths, then Traffic.state + Traffic.overlapCar as there). Every ped of the chosen groups at dt 0.1 s over [from, to):
	-- never hit while crossing (every moment) and on a sidewalk (every 10th moment); lights recomputed from RoadNetwork;
	-- continuity; laps, overruns, waits.
	local from, to = tonumber(process.args[2]) or 0, tonumber(process.args[3]) or 600
	local only = {}
	for gname in string.gmatch(process.args[4] or "all", "[^,]+") do
		only[gname] = true
	end
	local plan = Peds.build(RN, tp)
	while Peds.grow(plan, RN, tp) do end
	indexGroups(plan)
	local SG = CC.Traffic.Signal
	local HALF = SG.Green + SG.Amber + SG.AllRed
	local CYCLE = HALF * 2
	local T0 = 100000
	local dt = 0.1
	local R = 20
	local CELL = 32
	local box = roblox.Vector2.new(1, 1)
	local carArc = Traffic.carArcForTests
	local peds = {}
	local perGroup = {}
	for _, g in plan.groups do
		if only.all or only[g.name] or only[tostring(g.id)] then
			for i = g.first, g.last do
				table.insert(peds, plan.peds[i])
			end
			perGroup[g.name] = { cross = 0, overlaps = 0, side = 0, sideOverlaps = 0, minGap = math.huge, lights = 0, lightsBad = 0, laps = 0, overruns = 0, stuck = 0 }
		end
	end
	local groupOf = {}
	for _, g in plan.groups do
		for i = g.first, g.last do
			groupOf[plan.peds[i]] = g.name
		end
	end
	local st = { steps = 0, crossMoments = 0, sideMoments = 0, overlaps = 0, sideOverlaps = 0, minGap = math.huge, lightsChecked = 0, lightsBad = 0, laps = 0, overruns = 0, stuck = 0, jumps = 0, badJumps = 0, waitL = 0, nL = 0, waitN = 0, nN = 0, maxL = 0, maxN = 0, modeTime = {} }
	local fails = {}
	local prevP, prevLap, seenLap = {}, {}, {}
	local c0 = os.clock()
	local nSteps = math.floor((to - from) / dt + 0.5)
	local cars = tp.cars
	for j = 0, nSteps - 1 do
		local t = T0 + from + j * dt
		-- the cars this moment: Traffic.query's cheap position (its lane offset included)
		local grid = {}
		local cx, cy, cz = {}, {}, {}
		for ci, car in cars do
			local tour = car.tour
			local s, _, i = carArc(car, t)
			local cs = tour.cs
			local s0, s1 = cs[i], cs[i + 1]
			local a = if s1 > s0 then (s - s0) / (s1 - s0) else 0
			local px, py, pz = tour.px, tour.py, tour.pz
			local x = px[i] + (px[i + 1] - px[i]) * a
			local y = py[i] + (py[i + 1] - py[i]) * a
			local z = pz[i] + (pz[i + 1] - pz[i]) * a
			local off = car.off
			if off and off ~= 0 then
				local tx, tz = tour.tx[i], tour.tz[i]
				local l = math.sqrt(tx * tx + tz * tz)
				if l > 1e-6 then
					x -= tz / l * off
					z += tx / l * off
				end
			end
			cx[ci], cy[ci], cz[ci] = x, y, z
			local k = (math.floor(x / CELL) + 4096) * 8192 + (math.floor(z / CELL) + 4096)
			local list = grid[k]
			if not list then
				list = {}
				grid[k] = list
			end
			table.insert(list, ci)
		end
		local check = (j % 10 == 0)
		for pi, ped in peds do
			local pos, _, m = Peds.at(plan, ped, t)
			local lap = ped.lapCache
			local gs = perGroup[groupOf[ped]]
			st.steps += 1
			st.modeTime[m] = (st.modeTime[m] or 0) + dt
			local lk = ped.id * 100000 + lap.k
			if not seenLap[lk] then
				seenLap[lk] = true
				st.laps += 1
				gs.laps += 1
				if lap.overrun then st.overruns += 1; gs.overruns += 1 end
				if lap.stuck then st.stuck += 1; gs.stuck += 1 end
				for _, w in lap.waits do
					if w.lights then
						st.waitL += w.wait; st.nL += 1; st.maxL = math.max(st.maxL, w.wait)
					else
						st.waitN += w.wait; st.nN += 1; st.maxN = math.max(st.maxN, w.wait)
					end
				end
				local wi = 0
				for k = 1, lap.n do
					if lap.mode[k] == "cross" or lap.mode[k] == "crossrun" then
						wi += 1
						local x = plan.crossings[lap.waits[wi].x]
						if x.lights then
							st.lightsChecked += 1
							gs.lights += 1
							local ts, te = lap.start + lap.t0[k], lap.start + lap.t1[k]
							local offs = RN.signalOffset(x.node)
							local p = RN.signalPhase(x.node, x.leg.other)
							local q = 1 - p
							local uq = (ts + offs - q * HALF) % CYCLE
							local okStart = uq >= PedConfig.Cross.WalkLead - 1e-6 and uq <= SG.Green + 1e-6
							local okEnd = uq + (te - ts) + PedConfig.Cross.ClearBy <= HALF + 1e-6
							local greenSeen = false
							local n = math.ceil((te - ts) / 0.05)
							for s = 0, n do
								local tt = ts + (te - ts) * s / n
								if (tt + offs - p * HALF) % CYCLE < SG.Green then greenSeen = true end
							end
							if not (okStart and okEnd and not greenSeen) then
								st.lightsBad += 1
								gs.lightsBad += 1
								if #fails < 20 then table.insert(fails, ("lights: ped %d at %s->%s"):format(ped.id, x.node, x.leg.other)) end
							end
						end
					end
				end
			end
			local pp = prevP[pi]
			if pp then
				local jump = (pos - pp).Magnitude
				if jump > ped.speed * dt + 0.5 then
					st.jumps += 1
					local pl = prevLap[pi]
					local allowed = pl and pl.k ~= lap.k and (pl.overrun or pl.stuck)
					if not allowed then
						st.badJumps += 1
						if #fails < 20 then table.insert(fails, ("continuity: ped %d at +%.1f s: %.2f studs (%s)"):format(ped.id, t - T0, jump, m)) end
					end
				end
			end
			prevP[pi], prevLap[pi] = pos, lap
			local crossing = m == "cross" or m == "crossrun"
			if crossing or check then
				if crossing then st.crossMoments += 1; gs.cross += 1 else st.sideMoments += 1; gs.side += 1 end
				local cf = nil
				local x, y, z = pos.X, pos.Y, pos.Z
				local gx, gz = math.floor(x / CELL) + 4096, math.floor(z / CELL) + 4096
				for ddx = -1, 1 do
					for ddz = -1, 1 do
						local list = grid[(gx + ddx) * 8192 + (gz + ddz)]
						if list then
							for _, ci in list do
								local dx, dy, dz = cx[ci] - x, cy[ci] - y, cz[ci] - z
								if dx * dx + dy * dy + dz * dz <= R * R then
									local car = cars[ci]
									local ccf, speed = Traffic.state(car, t)
									local gap = math.sqrt((ccf.Position.X - x) ^ 2 + (ccf.Position.Z - z) ^ 2)
									if crossing and gap < st.minGap then
										st.minGap = gap
										st.minGapAt = ("ped %d at +%.1f s, car %d, %.1f studs/s"):format(ped.id, t - T0, car.id, speed)
									end
									if crossing and gap < gs.minGap then
										gs.minGap = gap
									end
									cf = cf or roblox.CFrame.new(pos)
									if Traffic.overlapCar(cf, box, ccf, car) then
										if crossing then st.overlaps += 1; gs.overlaps += 1 else st.sideOverlaps += 1; gs.sideOverlaps += 1 end
										if #fails < 20 then table.insert(fails, ("never hit: ped %d (%s) at +%.1f s: car %d, %.2f away, (%.1f, %.1f, %.1f)"):format(ped.id, m, t - T0, car.id, gap, x, y, z)) end
									end
								end
							end
						end
					end
				end
			end
		end
		if j % 600 == 0 then
			print(("  +%d s simulated (%.0f s CPU)"):format(math.floor(j * dt), os.clock() - c0))
		end
	end
	print(("SIM [%d, %d) s at 0.1 s, %d peds: %d ped steps; crossing moments %d, overlaps %d; sidewalk moments %d, overlaps %d; smallest gap to a car's centre while crossing %.2f (%s)"):format(from, to, #peds, st.steps, st.crossMoments, st.overlaps, st.sideMoments, st.sideOverlaps, st.minGap, tostring(st.minGapAt)))
	print(("  lights: %d crossings at lights checked, %d wrong; laps %d, overrun %d (%.2f %%), stuck %d; jumps %d (%d not at an overrun)"):format(st.lightsChecked, st.lightsBad, st.laps, st.overruns, st.overruns / math.max(st.laps, 1) * 100, st.stuck, st.jumps, st.badJumps))
	print(("  waits: at lights %.1f s on average (%.1f most), without %.1f s (%.1f most)"):format(st.waitL / math.max(st.nL, 1), st.maxL, st.waitN / math.max(st.nN, 1), st.maxN))
	local mt = {}
	local tot = 0
	for k, v in st.modeTime do tot += v end
	for k, v in st.modeTime do table.insert(mt, ("%s %.1f %%"):format(k, v / tot * 100)) end
	table.sort(mt)
	print("  time by mode: " .. table.concat(mt, ", "))
	for _, g in plan.groups do
		local gs = perGroup[g.name]
		if gs then
			print(("  %-13s crossing moments %7d overlaps %d | sidewalk moments %7d overlaps %d | min gap %.2f | lights %d wrong %d | laps %d overrun %d (%.2f %%) stuck %d"):format(g.name, gs.cross, gs.overlaps, gs.side, gs.sideOverlaps, gs.minGap, gs.lights, gs.lightsBad, gs.laps, gs.overruns, gs.overruns / math.max(gs.laps, 1) * 100, gs.stuck))
		end
	end
	for _, f in fails do print("  FAIL " .. f) end
	print(("  %.0f s CPU"):format(os.clock() - c0))
	return
end

if mode == "slices" then
	-- The build as a client runs it: group 0 at start (Peds.build, 10 ms slices), then every city one at a time,
	-- nearest to Downtown first, in Walks.ClientSlice slices. Each resume of the build's thread = one frame's slice.
	-- Also: the longest stretch between two chances to yield (Peds.slices), the pick's first Peds.near in a freshly
	-- built city (its laps not yet worked out: the pick is not sliced), a drop, and the server's side.
	local function runSliced(fn)
		local co = coroutine.create(fn)
		local slices = {}
		while true do
			local c0 = os.clock()
			local ok, err = coroutine.resume(co)
			local dt = os.clock() - c0
			assert(ok, err)
			table.insert(slices, dt)
			if coroutine.status(co) == "dead" then
				break
			end
		end
		return slices
	end
	local function stats(sl)
		local mx, sum = 0, 0
		for _, d in sl do
			mx = math.max(mx, d)
			sum += d
		end
		return mx, sum, #sl
	end
	local out = {}
	local function say(fmt, ...)
		local line = string.format(fmt, ...)
		print(line)
		table.insert(out, line)
	end
	local plan
	Peds.slices.longest = 0
	local sl = runSliced(function()
		plan = Peds.build(RN, tp)
	end)
	local mx, sum, n = stats(sl)
	say("group 0 (Downtown + Uptown, Peds.build, slice %.0f ms): %d slices, %.2f s CPU, longest slice %.2f ms, longest stretch without a yield %.2f ms (%s)", 10, n, sum, mx * 1000, Peds.slices.longest * 1000, Peds.slices.where)
	local here = V3.new(100, 0, 0)
	local CS = PedConfig.Walks.ClientSlice
	local worstSlice, worstStretch, worstWhere = 0, 0, ""
	local rows = {}
	while true do
		local row = Peds.pending(plan, here, nil)
		if not row then
			break
		end
		Peds.slices.longest = 0
		Peds.slices.over1ms = 0
		local sl2 = runSliced(function()
			Peds.grow(plan, RN, tp, here, nil, CS)
		end)
		local m2, s2, n2 = stats(sl2)
		worstSlice = math.max(worstSlice, m2)
		if Peds.slices.longest > worstStretch then
			worstStretch, worstWhere = Peds.slices.longest, row.name .. ": " .. Peds.slices.where
		end
		-- slices over the budget: how many and by how much
		local over = 0
		for _, d in sl2 do
			if d > CS * 1.5 then
				over += 1
			end
		end
		table.insert(rows, { name = row.name, frames = n2, cpu = s2, longest = m2, stretch = Peds.slices.longest, where = Peds.slices.where, over = over })
		local over2 = 0
		for _, d in sl2 do
			if d > 0.002 then
				over2 += 1
			end
		end
		rows[#rows].over2 = over2
		rows[#rows].stretchesOver1 = Peds.slices.over1ms
		say("  %-13s %5d slices = %5.1f s at 60 fps, %5.1f s at 30 fps; %.2f s CPU; longest slice %.2f ms; slices over 2 ms %d; longest stretch without a yield %.2f ms (%s), stretches over 1 ms %d", row.name, n2, n2 / 60, n2 / 30, s2, m2 * 1000, over2, Peds.slices.longest * 1000, Peds.slices.where, Peds.slices.over1ms)
	end
	say("ALL CITIES: longest slice %.2f ms; longest stretch without a yield %.2f ms (%s)", worstSlice * 1000, worstStretch * 1000, worstWhere)
	-- the pick's Peds.near in a freshly built city: every 10th ped's place as the camera, laps cold at the first call
	for _, g in plan.groups do
		if g.row then
			local worst, calls, t, most = 0, 0, 20000, 0
			for i = 1, #g.peds, 10 do
				local p = Peds.at(plan, g.peds[i], t) -- (this ped's own lap: the camera stands where it walks)
				-- picks 0.25 s apart, each with the lap budget, until one finds everyone an uncapped call finds
				local k = 0
				while true do
					k += 1
					local tt = t + (k - 1) * 0.25
					local c0 = os.clock()
					local got = #Peds.near(plan, p, 280, tt, PedConfig.Walks.PickLaps)
					worst = math.max(worst, os.clock() - c0)
					if got == #Peds.near(plan, p, 280, tt) or k > 40 then
						break
					end
				end
				most = math.max(most, k)
				calls += 1
			end
			say("  first picks in %-13s %d camera spots: the slowest Peds.near %.2f ms (lap budget %.1f ms); everyone near found within %d picks (%.2f s)", g.name, calls, worst * 1000, PedConfig.Walks.PickLaps * 1000, most, (most - 1) * 0.25)
		end
	end
	-- a drop and the same city built again: identical people
	local nh
	for _, g in plan.groups do
		if g.name == "Neon Harbor" then
			nh = g
		end
	end
	local before = {}
	for _, ped in nh.peds do
		local p = Peds.at(plan, ped, 31234.5)
		before[ped.id] = ("%.17g %.17g %.17g %.17g"):format(p.X, p.Y, p.Z, ped.P)
	end
	local c0 = os.clock()
	Peds.drop(plan, nh.row)
	say("Peds.drop(Neon Harbor): %.2f ms; plan %d peds after", (os.clock() - c0) * 1000, plan.n)
	runSliced(function()
		Peds.grow(plan, RN, tp, V3.new(-13000, 0, -1800), 2, CS)
	end)
	local same, diff = 0, 0
	for _, g in plan.groups do
		if g.name == "Neon Harbor" then
			for _, ped in g.peds do
				local p = Peds.at(plan, ped, 31234.5)
				if before[ped.id] == ("%.17g %.17g %.17g %.17g"):format(p.X, p.Y, p.Z, ped.P) then
					same += 1
				else
					diff += 1
				end
			end
		end
	end
	say("Neon Harbor dropped and built again: %d people the same, %d different", same, diff)
	-- the server: it only needs Peds.groupOf (WantedService); loading the modules and checking ids, nothing built
	local r0 = os.clock()
	local P2 = pedsModule(STAGE .. "Peds.lua", STAGE .. "PedConfig.lua", walksPath)
	local loadT = os.clock() - r0
	local g0 = os.clock()
	local okIds = 0
	for id = 1, 9999 do
		if P2.groupOf(id) then
			okIds += 1
		end
	end
	say("server: require Peds + PedConfig + PedWalks %.2f ms (once); Peds.groupOf %.2f us a call; %d valid ids of 1..9999 (= 90 + the cities' %d)", loadT * 1000, (os.clock() - g0) / 9999 * 1e6, okIds, okIds - 90)
	local rowsJson = {}
	for _, r in rows do
		table.insert(rowsJson, r)
	end
	fs.writeFile(DATA .. "slices.json", serde.encode("json", { rows = rowsJson, clientSlice = CS, worstSlice = worstSlice, worstStretch = worstStretch, worstWhere = worstWhere }))
	fs.writeFile(DATA .. "slices_last.txt", table.concat(out, "\n") .. "\n")
	return
end
