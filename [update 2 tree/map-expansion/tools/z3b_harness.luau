--!nocheck
-- tools/z3b_harness.luau (contract Z3b; a copy of tools/z2_harness.luau, itself the traffic harness of contract G / L, unchanged but for this line and SCRATCH): a helper of the z3b tools, read only.
-- Offline harness (Lune 0.10.5): runs the game's own Shared/Traffic (old = stage_traffic/pre, new = stage_traffic/src) on
-- the game's own RoadNetwork in a Luau VM with Roblox's datatypes (@lune/roblox). NOT Roblox: `Random` is a stand-in
-- (xorshift32), so car numbers differ from Studio's; identity and locality between two plans built here are exact.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local process = require("@lune/process")

local ROOT = "C:/Users/physt/Desktop/Roblox Games/Fast Games/Roadster Escape/"
local WORK = ROOT .. "[update 2 tree/map-expansion/"
local SCRATCH = "C:/Users/physt/AppData/Local/Temp/claude/b07dc0221fa454cb/18d21277-e879-46bb-a3e8-6c2c4369aa42/scratchpad/"

local V3 = roblox.Vector3
local Vector3 = setmetatable({ xAxis = V3.new(1, 0, 0), yAxis = V3.new(0, 1, 0), zAxis = V3.new(0, 0, 1) }, { __index = V3 })

-- stand-in for Roblox's Random (deterministic; not Roblox's numbers)
local Random = {}
Random.__index = Random
function Random.new(seed)
	local s = math.floor(seed or 0) % 4294967296
	if s == 0 then
		s = 2463534242
	end
	local self = setmetatable({ s = s }, Random)
	for _ = 1, 16 do
		self:_next()
	end
	return self
end
function Random:_next()
	local x = self.s
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	self.s = x
	return x
end
function Random:NextNumber(a, b)
	local u = self:_next() / 4294967296
	if a then
		return a + (b - a) * u
	end
	return u
end
function Random:NextInteger(a, b)
	return a + math.floor(self:_next() / 4294967296 * (b - a + 1))
end

-- Lune 0.10.5's CFrame.lookAt negates the look's Z (looking +Z it returns LookVector -Z: measured, diag_lookat.luau);
-- Roblox's: look = (target - at).Unit, right = look x up, up' = right x look, back = -look
local CF = roblox.CFrame
local CFrame = setmetatable({
	lookAt = function(at, target, up)
		local look = (target - at).Unit
		local right = look:Cross(up or V3.new(0, 1, 0))
		assert(right.Magnitude > 1e-6, "lookAt straight up or down (not needed here)")
		right = right.Unit
		return CF.fromMatrix(at, right, right:Cross(look), -look)
	end,
}, { __index = CF })

local GLOBALS = {
	Vector3 = Vector3,
	Vector2 = roblox.Vector2,
	CFrame = CFrame,
	Color3 = roblox.Color3,
	ColorSequence = roblox.ColorSequence,
	ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
	NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	Random = Random,
	task = { wait = function() end },
}

local function read(path)
	return (string.gsub(fs.readFile(path), "\r", ""))
end

-- a module from source text; its requires resolved by deps(name)
local function loadSource(name, src, deps)
	-- (raw fields: Lune's load puts its own globals behind the environment)
	local env = {
		script = { Name = name, Parent = {
			WaitForChild = function(_, n) return { __mod = n } end,
			FindFirstChild = function(_, n) return { __mod = n } end,
		} },
		require = function(m)
			assert(type(m) == "table" and m.__mod, name .. ": bad require")
			return deps(m.__mod)
		end,
	}
	for k, v in GLOBALS do
		env[k] = v
	end
	setmetatable(env, { __index = _G })
	local fn = luau.load(src, { debugName = name, environment = env })
	return fn()
end

-- shared data modules (read only)
local shared = {}
local function sharedDep(n)
	if shared[n] == nil then
		shared[n] = loadSource(n, read(ROOT .. "src/Shared/" .. n .. ".lua"), sharedDep)
	end
	return shared[n]
end

local function chaseConfig(maxCars)
	local src = read(ROOT .. "src/Shared/ChaseConfig.lua")
	if maxCars then
		local a, b = string.find(src, "\tMaxCars = %d+,")
		assert(a, "MaxCars line")
		src = string.sub(src, 1, a - 1) .. "\tMaxCars = " .. maxCars .. "," .. string.sub(src, b + 1)
	end
	return loadSource("ChaseConfig", src, sharedDep)
end

local function trafficModule(path, CC)
	return loadSource("Traffic", read(path), function(n)
		if n == "ChaseConfig" then
			return CC
		end
		return sharedDep(n)
	end)
end

local function roadNetwork(src)
	return loadSource("RoadNetwork", src, function(n) error("RoadNetwork requires " .. n) end)
end

-- g1_traffic.lua's planned block, ported: plan json + options -> RoadNetwork source
local function withPlan(rnSrc, plan, o)
	local RN0 = roadNetwork(rnSrc)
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
						if d < best then
							best, name = d, n
						end
					end
				end
			end
		end
		assert(name and RN0.Nodes[name], "no node to attach " .. a.node)
		alias[a.node] = name
	end
	local lines = { "-- MX TEST BEGIN\ndo\n" }
	local names = {}
	for name in plan.nodes do
		table.insert(names, name)
	end
	table.sort(names)
	for _, name in names do
		local p = plan.nodes[name]
		if not alias[name] then
			table.insert(lines, ('\tnode("%s", %.2f, 0, %.2f)\n'):format(name, p[1], p[2]))
		end
	end
	for _, c in plan.chains do
		local q = {}
		for i, n in c.nodes do
			q[i] = '"' .. (alias[n] or n) .. '"'
		end
		local function propsOf(noT)
			local extra = if noT then ", traffic = false" else ""
			local kind = c.kind
			return if kind == "highway" then ('{ kind = "highway"%s }'):format(extra)
				else ('{ kind = "road", lanes = %d, width = %d, speed = %d%s }'):format(math.min(c.lanes, 4), if c.kind == "highway" then 44 else c.width, c.speed, extra)
		end
		local noT = c.traffic == false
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
	end
	table.insert(lines, "end\n-- MX TEST END\n")
	local _, a1 = string.find(rnSrc, "-- CITY2 END\n", 1, true)
	assert(a1, "CITY2 END")
	rnSrc = string.sub(rnSrc, 1, a1) .. table.concat(lines) .. string.sub(rnSrc, a1 + 1)
	local s0 = string.find(rnSrc, "RoadNetwork.Signals = {", 1, true)
	local s1 = string.find(rnSrc, "}", s0, true)
	local sig = {}
	for _, n in plan.signals do
		table.insert(sig, '"' .. n .. '"')
	end
	rnSrc = string.sub(rnSrc, 1, s1 - 1) .. ", " .. table.concat(sig, ", ") .. " " .. string.sub(rnSrc, s1)
	return rnSrc
end

-- the plan as lines: every tour's timetable, every car (exact numbers)
local function num(x)
	if x == nil then
		return "-"
	end
	return ("%.17g"):format(x)
end
local function planLines(wire)
	local out = { ("wire v=%s cycle=%s tours=%d"):format(num(wire.v), num(wire.cycle), #wire.tours) }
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
		table.insert(out, ("tour %d n=%s h=%s o=%s K=%s cars=%d keys=%s slow=%s stop=%s"):format(ti, num(w.n), num(w.h), num(w.o), num(w.K), #w.cars, table.concat(keys, ","), table.concat(slow, ","), table.concat(stop, ",")))
		for ci, c in w.cars do
			table.insert(out, ("car %d.%d slot=%s model=%s set=%s k=%s lag=%s gap=%s off=%s"):format(ti, ci, num(c[1]), num(c[2]), num(c[3]), num(c[4]), num(c[5]), num(c[6]), num(c[7])))
		end
	end
	return out
end
local function compareLines(A, B)
	local n = math.max(#A, #B)
	for i = 1, n do
		if A[i] ~= B[i] then
			return false, ("first difference at line %d of %d / %d:\n  old: %s\n  new: %s"):format(i, #A, #B, tostring(A[i]), tostring(B[i]))
		end
	end
	return true, ("identical: %d lines"):format(#A)
end

-- every car's pose at moments ts, by each plan's own module
local function comparePoses(TA, pA, TB, pB, ts)
	if #pA.cars ~= #pB.cars then
		return false, ("car counts differ: %d / %d"):format(#pA.cars, #pB.cars)
	end
	local worst = 0
	for _, t in ts do
		for i = 1, #pA.cars do
			local a = { TA.at(pA.cars[i], t):GetComponents() }
			local b = { TB.at(pB.cars[i], t):GetComponents() }
			for k = 1, 12 do
				local d = math.abs(a[k] - b[k])
				if d > worst then
					worst = d
				end
				if d ~= 0 then
					return false, ("car %d differs at t=%s (component %d: %s vs %s)"):format(i, num(t), k, num(a[k]), num(b[k]))
				end
			end
		end
	end
	return true, ("poses identical: %d cars x %d moments (largest component difference %s)"):format(#pA.cars, #ts, num(worst))
end

-- cars per road: a tour's cars counted on its roads by their share of its lane length
local function perRoad(Traffic, RN, wire)
	local g = Traffic.graph(RN)
	local byI = {}
	for _, e in g.edges do
		byI[e.i] = e
	end
	local roads, tours = {}, {}
	for ti, t in wire.tours do
		local len, total = {}, 0
		for _, k in t.keys do
			local e = byI[k // 64]
			local road = (e and e.src and e.src.road) or "?"
			local l = (e and e.len) or 0
			len[road] = (len[road] or 0) + l
			total += l
		end
		for road, l in len do
			roads[road] = (roads[road] or 0) + #t.cars * l / math.max(total, 1e-9)
			tours[road] = (tours[road] or 0) + 1
		end
	end
	return roads, tours
end

-- which tours drive a road carrying a share (RN edges' own `density`), and the share the planner's rule gives them
local function tourShares(Traffic, RN, wire)
	local g = Traffic.graph(RN)
	local byI = {}
	for _, e in g.edges do
		byI[e.i] = e
	end
	local out = {}
	for ti, t in wire.tours do
		local touches, share = false, 0
		for _, k in t.keys do
			local e = byI[k // 64]
			local d = e and e.src and e.src.density
			if type(d) == "number" and d < 1 then
				touches = true
			end
			share = math.max(share, if type(d) == "number" then d else 1)
		end
		out[ti] = { touches = touches, share = math.clamp(share, 0.05, 1) }
	end
	return out
end

-- the planner's own spacing on every express (band) tour: consecutive clusters (front car to the next one's last car)
-- at least Gap.Min / share apart, two cars of one lane at least LaneGap apart (wire numbers are rounded: 0.002 s slack)
local function bandSpacing(Traffic, CC, RN, wire, shares)
	local XL = CC.Traffic.Express
	local g = Traffic.graph(RN)
	Traffic.inflate(RN, wire) -- (builds the lanes)
	local worstCl, worstLane, checked = math.huge, math.huge, 0
	local bad = {}
	for ti, t in wire.tours do
		local lane = g.laneByKey and g.laneByKey[t.keys[1]]
		if lane and lane.express and #t.cars > 1 then
			checked += 1
			local v = math.max(1, lane.speed)
			local T = t.n * t.h
			local share = shares[ti].share
			local minCl = XL.Gap.Min / share
			-- clusters: a car with k = 0 starts one (wire order)
			local cl = {}
			for _, c in t.cars do
				local front = c[1] * t.h - (c[5] or 0)
				local at = front - (c[6] or 0) / v
				if c[4] == 0 or #cl == 0 then
					table.insert(cl, { front = front, last = at, cars = {} })
				end
				local cur = cl[#cl]
				cur.last = math.min(cur.last, at)
				table.insert(cur.cars, { at = at % T, off = c[7] or 0 })
			end
			for _, x in cl do
				x.front = x.front % T
				x.ext = 0
				for _, car in x.cars do
					local d = (x.front - car.at) % T
					if d > x.ext then
						x.ext = d
					end
				end
			end
			table.sort(cl, function(a, b) return a.front < b.front end)
			for i, A in cl do
				local B = cl[i % #cl + 1]
				local gap = ((B.front - B.ext) - A.front) % T
				if #cl == 1 then
					gap = T - A.ext
				end
				if gap < worstCl then
					worstCl = gap / minCl
				end
				if gap < minCl - 0.002 then
					table.insert(bad, ("tour %d: clusters %.3f s apart < %.3f"):format(ti, gap, minCl))
				end
			end
			-- per lane
			local lanes = {}
			for _, x in cl do
				for _, car in x.cars do
					lanes[car.off] = lanes[car.off] or {}
					table.insert(lanes[car.off], car.at)
				end
			end
			for _, list in lanes do
				table.sort(list)
				for i = 1, #list do
					local d = if #list == 1 then T else (list[i % #list + 1] - list[i]) % T
					if d / XL.LaneGap < worstLane then
						worstLane = d / XL.LaneGap
					end
					if d < XL.LaneGap - 0.002 then
						table.insert(bad, ("tour %d: one lane %.3f s apart < %.3f"):format(ti, d, XL.LaneGap))
					end
				end
			end
		end
	end
	return checked, bad, worstCl, worstLane
end

-- box overlaps between any two cars over `seconds` at `dt` (tests/chase/traffic_test.lua's measure: 92 % / 95 % boxes)
local function overlaps(Traffic, plan, t0, seconds, dt)
	local CELL = 40
	local count, pairs, first = 0, 0, {}
	for step = 0, math.floor(seconds / dt) do
		local t = t0 + step * dt
		local grid, poses = {}, {}
		for i, car in plan.cars do
			local cf = Traffic.at(car, t)
			poses[i] = cf
			local key = (math.floor(cf.X / CELL) + 32768) * 65536 + (math.floor(cf.Z / CELL) + 32768)
			local list = grid[key]
			if not list then
				list = {}
				grid[key] = list
			end
			table.insert(list, i)
		end
		for i, cf in poses do
			local cx, cz = math.floor(cf.X / CELL) + 32768, math.floor(cf.Z / CELL) + 32768
			for dx = -1, 1 do
				for dz = -1, 1 do
					for _, j in grid[(cx + dx) * 65536 + (cz + dz)] or {} do
						if j > i then
							local a, b = plan.cars[i], plan.cars[j]
							pairs += 1
							if Traffic.overlap(cf, roblox.Vector2.new(a.width / 2 * 0.92, a.length / 2 * 0.95), poses[j], roblox.Vector2.new(b.width / 2 * 0.92, b.length / 2 * 0.95)) then
								count += 1
								if #first < 6 then
									table.insert(first, ("cars %d/%d tours %d/%d at (%.0f, %.0f) t+%.1f"):format(i, j, a.tour.index, b.tour.index, cf.X, cf.Z, step * dt))
								end
							end
						end
					end
				end
			end
		end
	end
	return count, pairs, first
end

local function fmtRoads(before, after, filter)
	local names = {}
	for r in after do
		if not filter or filter(r) then
			table.insert(names, r)
		end
	end
	for r in before or {} do
		if not after[r] and (not filter or filter(r)) then
			table.insert(names, r)
		end
	end
	table.sort(names, function(a, b) return (after[a] or 0) > (after[b] or 0) end)
	local out = {}
	for _, r in names do
		if before then
			table.insert(out, ("%s %d -> %d"):format(r, math.floor((before[r] or 0) + 0.5), math.floor((after[r] or 0) + 0.5)))
		else
			table.insert(out, ("%s %d"):format(r, math.floor(after[r] + 0.5)))
		end
	end
	return table.concat(out, ", ")
end

return {
	GLOBALS = GLOBALS,
	read = read,
	loadSource = loadSource,
	chaseConfig = chaseConfig,
	trafficModule = trafficModule,
	roadNetwork = roadNetwork,
	withPlan = withPlan,
	planLines = planLines,
	compareLines = compareLines,
	comparePoses = comparePoses,
	perRoad = perRoad,
	tourShares = tourShares,
	bandSpacing = bandSpacing,
	overlaps = overlaps,
	fmtRoads = fmtRoads,
	sharedDep = sharedDep,
	Random = Random,
	ROOT = ROOT,
	WORK = WORK,
	SCRATCH = SCRATCH,
	serde = serde,
	fs = fs,
	process = process,
}
