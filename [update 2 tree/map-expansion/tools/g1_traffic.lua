-- map-expansion/tools/g1_traffic.lua: GATE G1. Runs the game's own traffic planner (Shared/Traffic) on today's road
-- network + the planned one (tools/g1_network.json), on modules loaded from their Source with a changed copy of the road
-- data. READ ONLY: nothing is written to the place, no instance is made. Edit mode only. Background job: _G.MX_G1.
--   local run = loadstring(game:GetService("HttpService"):GetAsync(ROOT .. "%5Bupdate%202%20tree/map-expansion/tools/g1_traffic.lua", true))()
--   run({ maxCars = 4000, noTraffic = { "NorthernCauseway" }, base = false })   base = true: today's network only
-- Contract G (2026-11-21): a road's share of today's AI traffic (RoadNetwork chain option `density`, read by Shared/Traffic;
-- reports\G.md). The old options work as before; added:
--   traffic = "studio" | "stage" | "pre" | "<path>"   the Traffic the run uses: Studio's script (default), the staged one
--                                       (stage_traffic/src), its untouched original (stage_traffic/pre), or a file under
--                                       the project root, through the relay
--   rn = "studio" | "stage" | "<path>"  the RoadNetwork, the same way (stage = stage_traffic/src's copy, 2026-11-21)
--   density = { [chain] = share }, densityKind = { [kind] = share }   what-if shares, set on the loaded road data's edges
--                                       (a chain's own wins over its kind's; the data's own `density` stays otherwise)
--   compare = true, old = "studio", new = "stage"   the plan of the old and of the new Traffic on the same data with NO
--                                       share anywhere: line by line (every route's timetable, every car), then every
--                                       car's pose at three moments. "identical" or the first difference
--   overlap = { seconds = 120, dt = 0.25 }   box overlaps between any two cars of the run's plan over that time
--                                       (tests/chase/traffic_test.lua's measure: boxes of 92 % x 95 %)
--   With a share in effect the same Traffic is also built with every share cleared: cars per road before -> after, and
--   which routes changed (a route on no road with a share must be identical, car for car; a thinned one keeps its timetable).
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ROOT = "http://127.0.0.1:58761/"
local STAGE = "[update 2 tree/map-expansion/stage_traffic/"
local MOMENTS = { 1795000000.37, 1795000123.71, 1795003600.05 } -- server times the poses are compared at
local Shared = game.ReplicatedStorage.Shared

-- a file under the project root through the relay (its "[", "]" and spaces encoded)
local function fetch(path: string): string
	local enc = string.gsub(path, "[%[%] \\]", { ["["] = "%5B", ["]"] = "%5D", [" "] = "%20", ["\\"] = "/" })
	return (string.gsub(HttpService:GetAsync(ROOT .. enc, true), "\r", ""))
end

-- Shared.<name>'s source by an option's word
local function source(which: string, name: string): string
	if which == "studio" then
		return (string.gsub(Shared[name].Source, "\r", ""))
	elseif which == "stage" then
		return fetch(STAGE .. "src/Shared/" .. name .. ".lua")
	elseif which == "pre" then
		return fetch(STAGE .. "pre/src/Shared/" .. name .. ".lua")
	end
	return fetch(which)
end

-- a plan as lines: every route's timetable (keys, slots, start, slowed lane middles, waits), then every car of it; exact
-- numbers, so two plans are the same car for car only when every line is
local function num(x: number?): string
	return if x == nil then "-" else ("%.17g"):format(x)
end
local function planLines(wire: any): { string }
	local out = { ("wire v=%s cycle=%s routes=%s"):format(num(wire.v), num(wire.cycle), num(#wire.tours)) }
	for ti, w in wire.tours do
		local keys, slow, stop = {}, {}, {}
		for _, k in w.keys do
			table.insert(keys, num(k))
		end
		for _, p in w.slow do
			table.insert(slow, num(p[1]) .. ":" .. num(p[2]))
		end
		for _, p in w.stop do
			table.insert(stop, num(p[1]) .. ":" .. num(p[2]))
		end
		table.insert(out, ("route %s cars=%s n=%s h=%s o=%s K=%s keys=%s slow=%s stop=%s"):format(num(ti), num(#w.cars), num(w.n), num(w.h), num(w.o),
			num(w.K), table.concat(keys, ","), table.concat(slow, ","), table.concat(stop, ",")))
		for ci, c in w.cars do
			table.insert(out, ("car %s.%s slot=%s model=%s set=%s k=%s lag=%s gap=%s off=%s"):format(num(ti), num(ci), num(c[1]), num(c[2]), num(c[3]),
				num(c[4]), num(c[5]), num(c[6]), num(c[7])))
		end
	end
	return out
end
local function compareLines(A: { string }, B: { string }): string
	for i = 1, math.max(#A, #B) do
		if A[i] ~= B[i] then
			return ("DIFFERENT: first at line %d of %d / %d\n  old: %s\n  new: %s"):format(i, #A, #B, tostring(A[i]), tostring(B[i]))
		end
	end
	return ("identical: %d lines"):format(#A)
end

-- cars per road: a route's cars counted on its roads by their share of its lane length
local function perRoad(Traffic: any, RN: any, wire: any): { [string]: number }
	local byI = {}
	for _, e in Traffic.graph(RN).edges do
		byI[e.i] = e
	end
	local out = {}
	for _, t in wire.tours do
		local len, total = {}, 0
		for _, k in t.keys do
			local e = byI[k // 64]
			local road = (e and e.src and e.src.road) or "?"
			len[road] = (len[road] or 0) + ((e and e.len) or 0)
			total += (e and e.len) or 0
		end
		for road, l in len do
			out[road] = (out[road] or 0) + #t.cars * l / math.max(total, 1e-9)
		end
	end
	return out
end
local function roadsText(after: { [string]: number }, before: { [string]: number }?): string
	local names = {}
	for r in after do
		table.insert(names, r)
	end
	for r in before or {} do
		if after[r] == nil then
			table.insert(names, r)
		end
	end
	table.sort(names, function(a, b)
		return (after[a] or 0) > (after[b] or 0)
	end)
	local out, same = {}, 0
	for _, r in names do
		local a, b = math.floor((after[r] or 0) + 0.5), math.floor(((before or after)[r] or 0) + 0.5)
		if not before then
			table.insert(out, ("%s %d"):format(r, a))
		elseif a ~= b then
			table.insert(out, ("%s %d -> %d"):format(r, b, a))
		else
			same += 1
		end
	end
	return table.concat(out, ", ") .. (if before then (" (%d roads unchanged)"):format(same) else "")
end

return function(opts: { [string]: any }?)
	local o = opts or {}
	assert(RunService:IsEdit() and not RunService:IsRunning(), "G1 refused: a test is running")
	local state = { phase = "start", finished = false, err = nil, report = nil }
	_G.MX_G1 = state
	local function load(name: string, src: string, deps: { [string]: any })
		local fn = assert(loadstring(src, "=" .. name))
		local fakeScript = { Parent = { WaitForChild = function(_, n) return { __fake = n } end } }
		setfenv(fn, setmetatable({ script = fakeScript, require = function(m)
			if type(m) == "table" and m.__fake then return deps[m.__fake] or require(Shared[m.__fake]) end
			return require(m)
		end }, { __index = getfenv(0) }))
		return fn()
	end
	local rnSrc = source(o.rn or "studio", "RoadNetwork")
	local ccSrc = string.gsub(Shared.ChaseConfig.Source, "\r", "")
	local added = { nodes = 0, chains = 0, studs = 0 }
	if not o.base then
		local plan = HttpService:JSONDecode(HttpService:GetAsync(ROOT .. "%5Bupdate%202%20tree/map-expansion/tools/g1_network.json", true))
		local RN0 = load("RoadNetwork", rnSrc, {})
		-- a new trunk's first node becomes the existing node it joins (by name, or the nearest of a chain)
		local alias = {}
		for _, a in plan.attach do
			local name = a.name
			if not name then
				local best = math.huge
				for _, c in RN0.Chains do
					if c.name == a.chain then
						for _, n in c.nodes do
							local p = RN0.Nodes[n]
							local d = (p.X - a.x) ^ 2 + (p.Z - a.z) ^ 2
							if d < best then best, name = d, n end
						end
					end
				end
			end
			assert(name and RN0.Nodes[name], "no node to attach " .. a.node)
			alias[a.node] = name
		end
		local off = {}
		for _, n in o.noTraffic or {} do off[n] = true end
		local lines = { "-- MX TEST BEGIN\ndo\n" }
		for name, p in plan.nodes do
			if not alias[name] then
				table.insert(lines, ('\tnode("%s", %.2f, 0, %.2f)\n'):format(name, p[1], p[2]))
				added.nodes += 1
			end
		end
		for _, c in plan.chains do
			local q = {}
			for i, n in c.nodes do
				q[i] = '"' .. (alias[n] or n) .. '"'
				if i > 1 then
					local a, b = plan.nodes[c.nodes[i - 1]], plan.nodes[n]
					added.studs += math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
				end
			end
			local function propsOf(noT: boolean): string
				local extra = if noT then ", traffic = false" else ""
				local kind = (o.kindOf and o.kindOf[c.name]) or c.kind
				return if kind == "highway" then ('{ kind = "highway"%s }'):format(extra)
					else ('{ kind = "road", lanes = %d, width = %d, speed = %d%s }'):format(math.min(c.lanes, 4), if c.kind == "highway" then 44 else c.width, c.speed, extra)
			end
			-- options: cut / cutEnd = { [chain] = k }: the chain's first / last k edges carry no traffic (their own chain,
			-- "<name>Stub0" / "Stub1"), so the old highway it joins keeps its closed loop of traffic
			local noT = off[c.name] or c.traffic == false
			local k0 = (o.cut and o.cut[c.name]) or 0
			local k1 = (o.cutEnd and o.cutEnd[c.name]) or 0
			local from, to = 1, #q
			if k0 > 0 and not noT then
				table.insert(lines, ('\tchain("%sStub0", { %s }, %s)\n'):format(c.name, table.concat(q, ", ", 1, k0 + 1), propsOf(true)))
				from = k0 + 1
			end
			if k1 > 0 and not noT then
				table.insert(lines, ('\tchain("%sStub1", { %s }, %s)\n'):format(c.name, table.concat(q, ", ", #q - k1, #q), propsOf(true)))
				to = #q - k1
			end
			table.insert(lines, ('\tchain("%s", { %s }, %s)\n'):format(c.name, table.concat(q, ", ", from, to), propsOf(noT)))
			added.chains += 1
		end
		table.insert(lines, "end\n-- MX TEST END\n")
		local _, a1 = string.find(rnSrc, "-- CITY2 END\n", 1, true)
		assert(a1, "CITY2 END not found")
		rnSrc = string.sub(rnSrc, 1, a1) .. table.concat(lines) .. string.sub(rnSrc, a1 + 1)
		local s0 = string.find(rnSrc, "RoadNetwork.Signals = {", 1, true)
		local s1 = string.find(rnSrc, "}", s0, true)
		local sig = {}
		for _, n in plan.signals do table.insert(sig, '"' .. n .. '"') end
		if not o.noSignals then
			rnSrc = string.sub(rnSrc, 1, s1 - 1) .. ", " .. table.concat(sig, ", ") .. " " .. string.sub(rnSrc, s1)
		end
	end
	-- GATE G5 (2026-11-21, the user: "just lane merging onto highways and exits like actual highways"): the game's own
	-- slip roads (RoadNetwork.SlipRoads: an exit lane and a merge lane where a road meets a highway) switched on at the
	-- new junctions only. o.slip = { links = true (the island's CLink roads at the ring), bridges = true (each bridge's
	-- last piece carries traffic and merges into the ring, both lanes), exit =, merge =, reach = }
	if o.slip then
		local RN0 = load("RoadNetwork", rnSrc, {})
		local rows = {}
		for _, c in RN0.Chains do
			local n = #c.nodes
			if o.slip.links and string.match(c.name, "^CLink%d+$") then
				table.insert(rows, ('{ node = "%s", street = "%s", exit = %d, merge = %d, reach = %d }'):format(c.nodes[n], c.nodes[n - 1], o.slip.exit or 110, o.slip.merge or 110, o.slip.reach or 80))
			elseif o.slip.bridges and string.match(c.name, "BridgeStub1$") then
				table.insert(rows, ('{ node = "%s", road = "%s", exit = %d, merge = %d, reach = %d, lanes = 2 }'):format(c.nodes[n], c.name, o.slip.exit or 110, o.slip.merge or 110, o.slip.reach or 105))
				local a, b = string.find(rnSrc, 'chain("' .. c.name .. '", ', 1, true)
				local e = string.find(rnSrc, "\n", b, true)
				local line = string.sub(rnSrc, a, e)
				rnSrc = string.sub(rnSrc, 1, a - 1) .. (string.gsub(line, ", traffic = false", "")) .. string.sub(rnSrc, e + 1)
			end
		end
		local a, b = string.find(rnSrc, "RoadNetwork.SlipRoads = {}", 1, true)
		assert(a, "the SlipRoads line was not found")
		rnSrc = string.sub(rnSrc, 1, a - 1) .. "RoadNetwork.SlipRoads = { " .. table.concat(rows, ", ") .. " }" .. string.sub(rnSrc, b + 1)
		added.slip = #rows
	end
	if o.maxCars then
		local a, b = string.find(ccSrc, "\tMaxCars = %d+,")
		assert(a, "MaxCars line not found")
		ccSrc = string.sub(ccSrc, 1, a - 1) .. "\tMaxCars = " .. o.maxCars .. "," .. string.sub(ccSrc, b + 1)
	end
	task.spawn(function()
		local ok, err = pcall(function()
			state.phase = "load"
			local ChaseConfig = load("ChaseConfig", ccSrc, {})
			local function traffic(which: string): any
				return load("Traffic", source(which, "Traffic"), { ChaseConfig = ChaseConfig })
			end
			-- the road data as a module, each time a fresh one. keep = false: every edge's `density` cleared (no share
			-- anywhere); true: the data's own, then the what-if ones (a chain's own wins over its kind's). Returns the
			-- module and the shares in effect by road
			local function roads(keep: boolean): (any, { [string]: number })
				local RN = load("RoadNetwork", rnSrc, {})
				local given = {}
				for _, e in RN.Edges do
					local d = nil
					if keep then
						d = (o.density and o.density[e.road]) or (o.densityKind and o.densityKind[e.kind]) or e.density
					end
					e.density = d
					if d ~= nil then
						given[e.road] = d
					end
				end
				return RN, given
			end
			local Traffic = traffic(o.traffic or "studio")
			local RN, given = roads(true)
			local nodes, studs, tstuds = 0, 0, 0
			for _ in RN.Nodes do nodes += 1 end
			for _, e in RN.Edges do
				local len = (RN.Nodes[e.a] - RN.Nodes[e.b]).Magnitude
				studs += len
				if e.traffic then tstuds += len end
			end
			state.phase = "build"
			local t0 = os.clock()
			local wire, info = Traffic.build(RN, o.seed) -- (o.seed: nil = ChaseConfig's Traffic.Seed, the server's; 2026-11-23: a seed search)
			local wall = os.clock() - t0
			-- cars per road: a tour's keys -> lanes -> edges
			state.phase = "count"
			local g = Traffic.graph(RN)
			local empty, emptyX = 0, 0
			local perTour = {}
			local byI = {}
			for _, e in g.edges do byI[e.i] = e end
			for i, t in wire.tours do
				local n = #t.cars
				if n == 0 then
					empty += 1
					if t.h < 3 then emptyX += 1 end
				end
				-- the roads a tour drives, by length (the three longest)
				local len, total = {}, 0
				for _, k in t.keys do
					local e = byI[k // 64]
					local road = (e and e.src and e.src.road) or "?"
					local l = (e and e.len) or 0
					len[road] = (len[road] or 0) + l
					total += l
				end
				local names = {}
				for r, l in len do table.insert(names, { r, l }) end
				table.sort(names, function(x, y) return x[2] > y[2] end)
				local top = {}
				for q = 1, math.min(3, #names) do top[q] = names[q][1] end
				table.insert(perTour, ("%d%s[%s %d]"):format(n, if t.h < 3 then "x" else "", table.concat(top, "+"), math.floor(total)))
			end
			-- why a route got no place in the timetable (the planner's own record)
			local dbg = Traffic.lastDebug
			if dbg and dbg.drops then
				for ti, dr in dbg.drops do
					local w = {}
					for reason, k in dr.why do table.insert(w, reason .. " x" .. k) end
					table.insert(perTour, ("\nDROP tour %s: len %d express %s blockers %d: %s"):format(tostring(ti), math.floor(dr.len), tostring(dr.express), dr.nb, table.concat(w, "; ")))
				end
			end
			local t1 = os.clock()
			local plan2 = Traffic.inflate(RN, wire)
			local inflate = os.clock() - t1
			local bytes = #HttpService:JSONEncode(wire)
			local shares = {}
			for road, d in given do table.insert(shares, ("%s %s"):format(road, tostring(d))) end
			table.sort(shares)
			local roadCars = perRoad(Traffic, RN, wire)
			state.report = {
				nodes = nodes, edges = #RN.Edges, studs = math.floor(studs), trafficStuds = math.floor(tstuds), added = added,
				cars = info.cars, expressCars = info.expressCars, tours = info.tours, expressTours = info.expressTours, dropped = info.droppedTours,
				emptyTours = empty, emptyExpress = emptyX, cpu = info.seconds, wall = wall, inflateWall = inflate, wireBytes = bytes,
				conflicts = info.conflicts, attempt = info.attempt, forcedTurns = info.forcedTurns, mismatches = info.mismatches,
				stopsAtLights = info.stopsAtLights, stopSigns = info.stopSigns, lanes = info.lanes, cap = ChaseConfig.Traffic.MaxCars,
				perTour = table.concat(perTour, " "),
				-- contract G
				traffic = o.traffic or "studio", rn = o.rn or "studio",
				shares = table.concat(shares, ", "), -- (roads with a share in effect: the data's own + the what-if ones)
				thinned = info.thinned, -- (routes the planner thinned; nil = this Traffic has no `density` option)
				perRoad = roadsText(roadCars),
			}
			local report = state.report
			-- with a share in effect: the same Traffic and data with every share cleared, per road and route by route
			local cleared: any = nil
			if #shares > 0 then
				state.phase = "no share"
				local R0 = roads(false)
				local w0, i0 = Traffic.build(R0)
				cleared = { RN = R0, wire = w0 }
				report.before = ("%d cars, %d routes, %d dropped, %d forced turns; per road: %s"):format(i0.cars, i0.tours, i0.droppedTours, i0.forcedTurns, roadsText(roadCars, perRoad(Traffic, R0, w0)))
				local A, B = planLines(w0), planLines(wire)
				local function byRoute(lines: { string }): { [string]: { head: string, cars: string } }
					local out, cur = {}, nil
					for _, l in lines do
						local ti = string.match(l, "^route (%d+) ")
						if ti then
							cur = { head = (string.gsub(l, " cars=%d+", "")), cars = {} }
							out[ti] = cur
						elseif cur then
							table.insert(cur.cars, l)
						end
					end
					for _, r in out do
						r.cars = table.concat(r.cars, "\n")
					end
					return out
				end
				local a, b = byRoute(A), byRoute(B)
				-- a route on a road with a share below 1 (the planner gives it the largest of its roads' shares)
				local onShare = {}
				for ti, t in wire.tours do
					for _, k in t.keys do
						local e = byI[k // 64]
						local d = e and e.src and e.src.density
						if type(d) == "number" and d < 1 then
							onShare[tostring(ti)] = true
						end
					end
				end
				local same, thinned, heads, other, c0, c1 = 0, 0, 0, {}, 0, 0
				for ti, x in a do
					local y = b[ti]
					if y and x.head == y.head and x.cars == y.cars then
						same += 1
					elseif y and onShare[ti] then
						thinned += 1
						if x.head ~= y.head then
							heads += 1
						end
						c0 += #w0.tours[tonumber(ti)].cars
						c1 += #wire.tours[tonumber(ti)].cars
					else
						table.insert(other, ti)
					end
				end
				report.locality = ("%d routes identical; %d on a road with a share changed, cars %d -> %d, timetables changed %d; %d other routes changed%s"):format(
					same, thinned, c0, c1, heads, #other, if #other > 0 then " (" .. table.concat(other, ", ") .. ")" else "")
			end
			-- the identity check: old and new Traffic, the same data, no share anywhere
			if o.compare then
				state.phase = "compare"
				local TA, TB = traffic(o.old or "studio"), traffic(o.new or "stage")
				local RA, RB = roads(false), roads(false)
				local wA, iA = TA.build(RA)
				local wB, iB = TB.build(RB)
				report.compare = ("old (%s) %d cars, %d routes, %d dropped; new (%s) %d cars, %d routes, %d dropped; %s"):format(o.old or "studio", iA.cars, iA.tours,
					iA.droppedTours, o.new or "stage", iB.cars, iB.tours, iB.droppedTours, compareLines(planLines(wA), planLines(wB)))
				-- every car's pose at the moments, each plan by its own module: the 12 numbers of its CFrame, exactly
				local function poses(pA: any, pB: any): string
					if #pA.cars ~= #pB.cars then
						return ("DIFFERENT: %d / %d cars"):format(#pA.cars, #pB.cars)
					end
					for _, t in MOMENTS do
						for i, car in pA.cars do
							local ca, cb = { TA.at(car, t):GetComponents() }, { TB.at(pB.cars[i], t):GetComponents() }
							for k = 1, 12 do
								if ca[k] ~= cb[k] then
									return ("DIFFERENT: car %d at t = %s (component %d: %s / %s)"):format(i, num(t), k, num(ca[k]), num(cb[k]))
								end
							end
						end
						task.wait()
					end
					return ("identical: %d cars x %d moments"):format(#pA.cars, #MOMENTS)
				end
				report.poses = poses(TA.inflate(RA, wA), TB.inflate(RB, wB))
				report.studioTrafficIsPre = source("studio", "Traffic") == source("pre", "Traffic")
			end
			-- box overlaps between any two cars over seconds at dt (and the same without a share, when one is in effect)
			if o.overlap then
				state.phase = "overlap"
				local function overlaps(T: any, p: any): string
					local CELL, count, checked, first = 40, 0, 0, {}
					local seconds, dt = o.overlap.seconds or 120, o.overlap.dt or 0.25
					for step = 0, math.floor(seconds / dt) do
						local t = MOMENTS[1] + step * dt
						local grid, poses = {}, {}
						for i, car in p.cars do
							local cf = T.at(car, t)
							poses[i] = cf
							local key = (math.floor(cf.X / CELL) + 32768) * 65536 + math.floor(cf.Z / CELL) + 32768
							grid[key] = grid[key] or {}
							table.insert(grid[key], i)
						end
						for i, cf in poses do
							local cx, cz = math.floor(cf.X / CELL) + 32768, math.floor(cf.Z / CELL) + 32768
							for dx = -1, 1 do
								for dz = -1, 1 do
									for _, j in grid[(cx + dx) * 65536 + cz + dz] or {} do
										if j > i then
											local a, b = p.cars[i], p.cars[j]
											checked += 1
											if T.overlap(cf, Vector2.new(a.width / 2 * 0.92, a.length / 2 * 0.95), poses[j], Vector2.new(b.width / 2 * 0.92, b.length / 2 * 0.95)) then
												count += 1
												if #first < 6 then
													table.insert(first, ("routes %d / %d at (%d, %d) t+%s"):format(a.tour.index, b.tour.index, math.floor(cf.X), math.floor(cf.Z), num(step * dt)))
												end
											end
										end
									end
								end
							end
						end
						task.wait()
					end
					return ("%d overlapping (car pair, moment) of %d pairs checked over %s s%s"):format(count, checked, num(seconds), if #first > 0 then ": " .. table.concat(first, "; ") else "")
				end
				report.overlap = overlaps(Traffic, plan2)
				if cleared then
					report.overlapNoShare = overlaps(Traffic, Traffic.inflate(cleared.RN, cleared.wire))
				end
			end
		end)
		state.err = if ok then nil else tostring(err)
		state.finished = true
	end)
	return "G1 started; poll _G.MX_G1"
end
