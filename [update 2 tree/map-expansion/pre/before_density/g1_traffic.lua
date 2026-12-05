-- map-expansion/tools/g1_traffic.lua: GATE G1. Runs the game's own traffic planner (Shared/Traffic) on today's road
-- network + the planned one (tools/g1_network.json), on modules loaded from their Source with a changed copy of the road
-- data. READ ONLY: nothing is written to the place, no instance is made. Edit mode only. Background job: _G.MX_G1.
--   local run = loadstring(game:GetService("HttpService"):GetAsync(ROOT .. "%5Bupdate%202%20tree/map-expansion/tools/g1_traffic.lua", true))()
--   run({ maxCars = 4000, noTraffic = { "NorthernCauseway" }, base = false })   base = true: today's network only
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ROOT = "http://127.0.0.1:58761/"
local Shared = game.ReplicatedStorage.Shared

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
	local rnSrc = string.gsub(Shared.RoadNetwork.Source, "\r", "")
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
			local RN = load("RoadNetwork", rnSrc, {})
			local Traffic = load("Traffic", Shared.Traffic.Source, { ChaseConfig = ChaseConfig, RoadNetwork = RN })
			local nodes, studs, tstuds = 0, 0, 0
			for _ in RN.Nodes do nodes += 1 end
			for _, e in RN.Edges do
				local len = (RN.Nodes[e.a] - RN.Nodes[e.b]).Magnitude
				studs += len
				if e.traffic then tstuds += len end
			end
			state.phase = "build"
			local t0 = os.clock()
			local wire, info = Traffic.build(RN)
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
			state.report = {
				nodes = nodes, edges = #RN.Edges, studs = math.floor(studs), trafficStuds = math.floor(tstuds), added = added,
				cars = info.cars, expressCars = info.expressCars, tours = info.tours, expressTours = info.expressTours, dropped = info.droppedTours,
				emptyTours = empty, emptyExpress = emptyX, cpu = info.seconds, wall = wall, inflateWall = inflate, wireBytes = bytes,
				conflicts = info.conflicts, attempt = info.attempt, forcedTurns = info.forcedTurns, mismatches = info.mismatches,
				stopsAtLights = info.stopsAtLights, stopSigns = info.stopSigns, lanes = info.lanes, cap = ChaseConfig.Traffic.MaxCars,
				perTour = table.concat(perTour, " "),
			}
			local _ = plan2
			local _ = g
		end)
		state.err = if ok then nil else tostring(err)
		state.finished = true
	end)
	return "G1 started; poll _G.MX_G1"
end
