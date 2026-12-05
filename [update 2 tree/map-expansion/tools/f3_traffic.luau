--!nocheck
-- tools/f3_traffic.luau (contract F3, wider lanes, 2026-11-23): the game's own RoadNetwork + Traffic planner run offline in
-- Lune (the z2 harness, read only: its `Random` is a stand-in, so a seed's car count is not Studio's; identity between two
-- plans built here is exact).
--   lune run tools/f3_traffic.luau identity <today-folder> [out]
--       src/ (as it stands) against the staged edits made with TODAY's numbers (tools/f3_patch.py --today <folder>):
--       every lane offset, edge frame, right-lane offset, lane line, slip curve point, slip turn, Median.Lane, police
--       route (sampled), and the planner's whole plan line for line and every car's pose at three moments.
--   lune run tools/f3_traffic.luau plan <src|stage> <first seed> <count> [overlapSeconds] [out]
--       the planner on src/ (today) or fixes/stage_lanes/src (the new numbers): cars, express (highway) cars, tours,
--       dropped, forced turns, attempt, CPU; the band spacing rules; the highway cars' sideways places (which lane);
--       box overlaps between any two cars over overlapSeconds at 0.25 s (0 = skip).
--   lune run tools/f3_traffic.luau dump <src|stage> <node> <out.json>
--       one slip junction for the picture: highway lanes, lane lines, slip curves, AI cars near it at three moments.
local H = require("./z2_harness")
local fs, process, serde = H.fs, H.process, H.serde
local Vector3 = H.GLOBALS.Vector3
local ROOT = H.ROOT
local STAGE = ROOT .. "[update 2 tree/map-expansion/fixes/stage_lanes/src/Shared/"

local mode = process.args[1] or "plan"
local out = {}
local function say(fmt, ...)
	local s = string.format(fmt, ...)
	table.insert(out, s)
	print(s)
end

local function rnText(variant, folder)
	if variant == "src" then
		return H.read(ROOT .. "src/Shared/RoadNetwork.lua")
	elseif variant == "stage" then
		return H.read(STAGE .. "RoadNetwork.lua")
	end
	return H.read(folder .. "/Shared/RoadNetwork.lua")
end
local function trPath(variant, folder)
	if variant == "src" then
		return ROOT .. "src/Shared/Traffic.lua"
	elseif variant == "stage" then
		return STAGE .. "Traffic.lua"
	end
	return folder .. "/Shared/Traffic.lua"
end

local function num(x)
	return ("%.17g"):format(x)
end
local function cfStr(cf)
	local c = { cf:GetComponents() }
	for i, v in c do
		c[i] = num(v)
	end
	return table.concat(c, ",")
end
local function v3(v)
	return num(v.X) .. "," .. num(v.Y) .. "," .. num(v.Z)
end

-- every RoadNetwork lane answer as text lines (exact numbers)
local function rnLines(RN)
	local L = {}
	for i, e in RN.Edges do
		local parts = { ("edge %d %s|%s %s lanes=%d w=%s"):format(i, e.a, e.b, e.kind, e.lanes, num(e.width)) }
		for l = 1, e.lanes do
			table.insert(parts, ("L%d=%s/%s"):format(l, num(RN.laneOffset(e, l)), tostring(RN.laneForward(e, l))))
		end
		table.insert(parts, "right=" .. num(RN.rightLaneOffset(e)))
		local tl = RN.trafficLanes(e)
		table.insert(parts, "tl=" .. table.concat(tl, "/"))
		table.insert(parts, "f0=" .. cfStr(RN.edgeFrame(e, 0.37)))
		table.insert(parts, "fL1=" .. cfStr(RN.edgeFrame(e, 0.61, 1)))
		table.insert(L, table.concat(parts, " "))
	end
	table.insert(L, "Median.Lane=" .. num(RN.Median.Lane))
	for i, c in RN.slipCurves() do
		local pts = {}
		for _, p in c.pts do
			table.insert(pts, v3(p))
		end
		table.insert(L, ("slip %d %s %s %s hw=%d st=%d w=%s %s"):format(i, c.node, c.street, c.kind, c.hw, c.st, num(c.width), table.concat(pts, ";")))
	end
	local keys = {}
	for k in RN.slipTurns() do
		table.insert(keys, k)
	end
	table.sort(keys)
	for _, k in keys do
		local pts = {}
		for _, p in RN.slipTurns()[k] do
			table.insert(pts, v3(p))
		end
		table.insert(L, "turn " .. k .. " " .. table.concat(pts, ";"))
	end
	for _, s in RN.slipSides() do
		table.insert(L, ("side %s %s exit=%s merge=%s reach=%s pairs=%d:%d"):format(s.node, s.street, num(s.exit), num(s.merge), num(s.reach), s.lanes[1][1], s.lanes[1][2]))
	end
	return L
end

-- police routes (RoadNetwork.route with a heading, both ways of keeping lanes) between seeded points near roads
local function routeLines(RN, n)
	local L = {}
	local names = {}
	for name in RN.Nodes do
		table.insert(names, name)
	end
	table.sort(names)
	local rng = H.Random.new(20261123)
	for i = 1, n do
		local a = RN.Nodes[names[rng:NextInteger(1, #names)]] + Vector3.new(rng:NextNumber(-12, 12), 0, rng:NextNumber(-12, 12))
		local b = RN.Nodes[names[rng:NextInteger(1, #names)]] + Vector3.new(rng:NextNumber(-12, 12), 0, rng:NextNumber(-12, 12))
		local hd = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
		for _, keep in { false, true } do
			local pts = RN.route(a, b, hd, keep)
			local s = {}
			for _, p in pts do
				table.insert(s, v3(p))
			end
			table.insert(L, ("route %d keep=%s %s"):format(i, tostring(keep), table.concat(s, ";")))
		end
	end
	return L
end

local function build(variant, folder, seed)
	local CC = H.chaseConfig(nil)
	local T = H.trafficModule(trPath(variant, folder), CC)
	local RN = H.roadNetwork(rnText(variant, folder))
	local t0 = os.clock()
	local wire, info = T.build(RN, if seed and seed ~= 0 then 20261019 + seed else nil)
	return T, RN, wire, info, os.clock() - t0, CC
end

if mode == "identity" then
	local folder = process.args[2]
	assert(folder, "identity <today-folder>")
	say("== identity: src/ against the staged edits with TODAY's numbers (%s)", folder)
	local RA = H.roadNetwork(rnText("src"))
	local RB = H.roadNetwork(rnText("today", folder))
	say("today's numbers in the copy: Lanes.highway = { count = %d, width = %s, centre = %s, slip = %s }", RB.Lanes.highway.count, num(RB.Lanes.highway.width), num(RB.Lanes.highway.centre), num(RB.Lanes.highway.slip))
	local la, lb = rnLines(RA), rnLines(RB)
	local ok, msg = H.compareLines(la, lb)
	say("RoadNetwork lane answers (%d edges x every lane, frames, right offset, traffic lanes, %d slip curves, turns, sides, Median.Lane): %s", #RA.Edges, #RA.slipCurves(), msg)
	-- (laneLines exists only in the staged copy: against the offsets the road builders paint, roads.lua / city2 40_roads.lua)
	local llBad, llN = 0, 0
	for _, e in RB.Edges do
		local ll = RB.laneLines(e)
		local want = if e.kind == "highway" then { 11, 22 } elseif e.lanes == 4 then { e.width / 4 } else {}
		llN += 1
		if #ll ~= #want then
			llBad += 1
		else
			for i = 1, #ll do
				if ll[i] ~= want[i] then
					llBad += 1
					break
				end
			end
		end
	end
	say("laneLines (new) on today's numbers against the painted dashes (highway 11 / 22, boulevard width / 4): %d of %d edges differ", llBad, llN)
	local ra, rb = routeLines(RA, 40), routeLines(RB, 40)
	local ok2, msg2 = H.compareLines(ra, rb)
	say("police routes (40 seeded pairs x keepLane false / true): %s", msg2)
	ok2 = ok2 and llBad == 0
	local TA, _, wA, iA, cA = build("src", nil, 0)
	say("planner on src/: %d cars (%d express), %d tours, %d dropped, %d forced, attempt %d, %.1f s", iA.cars, iA.expressCars or -1, iA.tours, iA.droppedTours, iA.forcedTurns, iA.attempt, cA)
	local TB, RB2, wB, iB, cB = build("today", folder, 0)
	say("planner on the staged edits, today's numbers: %d cars (%d express), %d tours, %d dropped, %d forced, attempt %d, %.1f s", iB.cars, iB.expressCars or -1, iB.tours, iB.droppedTours, iB.forcedTurns, iB.attempt, cB)
	local ok3, msg3 = H.compareLines(H.planLines(wA), H.planLines(wB))
	say("the plans, line for line: %s", msg3)
	local pA = TA.inflate(H.roadNetwork(rnText("src")), wA)
	local pB = TB.inflate(RB2, wB)
	local ok4, msg4 = H.comparePoses(TA, pA, TB, pB, { 0, 137.25, 1000.5 })
	say("%s", msg4)
	say("IDENTITY %s", if ok and ok2 and ok3 and ok4 then "PASSED" else "FAILED")
elseif mode == "plan" then
	local variant = process.args[2] or "src"
	local seed0 = tonumber(process.args[3] or "0") or 0
	local count = tonumber(process.args[4] or "1") or 1
	local ovSec = tonumber(process.args[5] or "0") or 0
	for k = 0, count - 1 do
		local seed = seed0 + k
		local T, RN, wire, info, cpu, CC = build(variant, nil, seed)
		local empty = 0
		for _, t in wire.tours do
			if #t.cars == 0 then
				empty += 1
			end
		end
		say("%s seed %d: %d cars (%d express = highway), %d tours (%d empty), %d dropped, %d forced, attempt %d, %.1f s",
			variant, seed, info.cars, info.expressCars or -1, info.tours, empty, info.droppedTours, info.forcedTurns, info.attempt, cpu)
		local dbg = T.lastDebug
		for ti, d in (if dbg and dbg.drops then dbg.drops else {}) do
			local why = d.why
			if type(why) == "table" then
				local parts = {}
				for kk, v in why do
					table.insert(parts, ("%s x%s"):format(tostring(kk), tostring(v)))
				end
				table.sort(parts)
				why = table.concat(parts, "; ")
			end
			say("    DROP tour %d len %.0f express %s: %s", ti, d.len or 0, tostring(d.express), tostring(why))
		end
		-- the planner's own band rules (cluster gap, one lane's gap)
		local shares = H.tourShares(T, RN, wire)
		local checked, bad, worstCl, worstLane = H.bandSpacing(T, CC, RN, wire, shares)
		say("    band rules on %d highway tours: %d broken (worst cluster gap %.3f x its minimum, worst same-lane gap %.3f x LaneGap)", checked, #bad, worstCl, worstLane)
		for i = 1, math.min(5, #bad) do
			say("      %s", bad[i])
		end
		-- clusters by size, and every highway car's lane: its sideways place from the highway's centre line at t = 600
		local plan = T.inflate(RN, wire)
		local g = T.graph(RN)
		local hw = {}
		for _, e in g.edges do
			if e.kind == "highway" then
				table.insert(hw, e)
			end
		end
		local hist, onHw, offLane = {}, 0, 0
		local lanesAt = {}
		local e0 = nil
		for _, e in RN.Edges do
			if e.kind == "highway" and e.traffic then
				e0 = e
				break
			end
		end
		for l = 1, e0.lanes do
			lanesAt[l] = math.abs(RN.laneOffset(e0, l))
		end
		for _, car in plan.cars do
			local lane = g.laneByKey[car.tour.keys[1]]
			if lane and lane.express then
				local cf = T.at(car, 600)
				local p = cf.Position
				local best, bs = math.huge, 0
				for _, e in hw do
					local pa, pb = g.nodes[e.a], g.nodes[e.b]
					local d = pb - pa
					local dd = d.X * d.X + d.Z * d.Z
					if dd > 1e-6 then
						local t = math.clamp(((p.X - pa.X) * d.X + (p.Z - pa.Z) * d.Z) / dd, 0, 1)
						local q = pa + d * t
						local dist = math.sqrt((p.X - q.X) ^ 2 + (p.Z - q.Z) ^ 2)
						if dist < best and math.abs(p.Y - q.Y) < 12 then
							best, bs = dist, dist
						end
					end
				end
				if best < 40 then
					onHw += 1
					local key = math.floor(bs * 2 + 0.5) / 2
					hist[key] = (hist[key] or 0) + 1
					local near = math.huge
					for _, s in lanesAt do
						near = math.min(near, math.abs(bs - s))
					end
					if near > 1.0 then
						offLane += 1
					end
				end
			end
		end
		local keys = {}
		for k2 in hist do
			table.insert(keys, k2)
		end
		table.sort(keys)
		local hs = {}
		for _, k2 in keys do
			if hist[k2] >= 3 then
				table.insert(hs, ("%s: %d"):format(tostring(k2), hist[k2]))
			end
		end
		local ls = {}
		for _, s in lanesAt do
			table.insert(ls, ("%.2f"):format(s))
		end
		say("    highway cars at t=600 on a straight-enough stretch: %d; studs out from the centre line (0.5 bins, 3+ cars): %s", onHw, table.concat(hs, ", "))
		say("    the lanes' middles (laneOffset): %s; cars more than 1 stud from any lane middle: %d (corners, slip ends, curve chords)", table.concat(ls, " "), offLane)
		if ovSec > 0 then
			-- (tests/chase/traffic_test.lua's measure, as H.overlaps; each overlap also sorted by whether a highway car is in it,
			-- and the places, rounded to 50 studs)
			local CELLO = 40
			local count, hwCount, pairs = 0, 0, 0
			local where = {}
			local Vector2 = H.GLOBALS.Vector2
			for step = 0, math.floor(ovSec / 0.25) do
				local t = 1000 + step * 0.25
				local grid, poses = {}, {}
				for i, car in plan.cars do
					local cf = T.at(car, t)
					poses[i] = cf
					local key = (math.floor(cf.X / CELLO) + 32768) * 65536 + (math.floor(cf.Z / CELLO) + 32768)
					grid[key] = grid[key] or {}
					table.insert(grid[key], i)
				end
				for i, cf in poses do
					local cx, cz = math.floor(cf.X / CELLO) + 32768, math.floor(cf.Z / CELLO) + 32768
					for dx = -1, 1 do
						for dz = -1, 1 do
							for _, j in grid[(cx + dx) * 65536 + (cz + dz)] or {} do
								if j > i then
									local a, b = plan.cars[i], plan.cars[j]
									pairs += 1
									if T.overlap(cf, Vector2.new(a.width / 2 * 0.92, a.length / 2 * 0.95), poses[j], Vector2.new(b.width / 2 * 0.92, b.length / 2 * 0.95)) then
										count += 1
										local la, lb = g.laneByKey[a.tour.keys[1]], g.laneByKey[b.tour.keys[1]]
										local hwCar = (la and la.express) or (lb and lb.express)
										if hwCar then
											hwCount += 1
										end
										local k = ("(%d, %d)%s"):format(math.floor(cf.X / 50 + 0.5) * 50, math.floor(cf.Z / 50 + 0.5) * 50, if hwCar then " HIGHWAY" else "")
										where[k] = (where[k] or 0) + 1
									end
								end
							end
						end
					end
				end
			end
			local ws = {}
			for k2, v in where do
				table.insert(ws, k2 .. " x" .. v)
			end
			table.sort(ws)
			say("    box overlaps (92 %% x 95 %% boxes) over %d s at 0.25 s: %d (car pair, moment) of %d pairs checked, %d with a highway car; places: %s", ovSec, count, pairs, hwCount, table.concat(ws, ", "))
		end
	end
elseif mode == "dump" then
	local variant = process.args[2] or "src"
	local J = process.args[3] or "MXCR_02"
	local path = process.args[4]
	local T, RN, wire = build(variant, nil, 0)
	local plan = T.inflate(RN, wire)
	local c = RN.Nodes[J]
	local o = { node = J, centre = { c.X, c.Z }, edges = {}, slips = {}, cars = {}, lanes = {}, lines = {} }
	for _, e in RN.Edges do
		local pa, pb = RN.Nodes[e.a], RN.Nodes[e.b]
		local mid = (pa + pb) / 2
		if (Vector3.new(mid.X, 0, mid.Z) - Vector3.new(c.X, 0, c.Z)).Magnitude < 420 or (pa - c).Magnitude < 1 or (pb - c).Magnitude < 1 then
			local lanes = {}
			for l = 1, e.lanes do
				lanes[l] = RN.laneOffset(e, l)
			end
			table.insert(o.edges, { a = { pa.X, pa.Z }, b = { pb.X, pb.Z }, kind = e.kind, width = e.width, lanes = lanes, lines = RN.laneLines and RN.laneLines(e) or nil })
		end
	end
	for _, s in RN.slipCurves() do
		if s.node == J then
			local pts = {}
			for _, p in s.pts do
				table.insert(pts, { p.X, p.Z })
			end
			table.insert(o.slips, { kind = s.kind, pts = pts, width = s.width })
		end
	end
	for _, t in { 300, 311, 322 } do
		for _, car in plan.cars do
			local cf = T.at(car, t)
			local p = cf.Position
			if (Vector3.new(p.X, 0, p.Z) - Vector3.new(c.X, 0, c.Z)).Magnitude < 380 then
				local lk = cf.LookVector
				table.insert(o.cars, { t = t, x = p.X, z = p.Z, lx = lk.X, lz = lk.Z, w = car.width, l = car.length })
			end
		end
	end
	local e0 = nil
	for _, e in RN.Edges do
		if e.kind == "highway" and e.traffic then
			e0 = e
			break
		end
	end
	for l = 1, e0.lanes do
		o.lanes[l] = RN.laneOffset(e0, l)
	end
	o.lines = RN.laneLines and RN.laneLines(e0) or { 11, 22 }
	o.median = RN.Median.Lane
	fs.writeFile(path, serde.encode("json", o, true))
	print("written " .. path .. ": " .. #o.edges .. " edges, " .. #o.slips .. " slips, " .. #o.cars .. " cars")
end
local outPath = if mode == "identity" then process.args[3] elseif mode == "plan" then process.args[6] else nil
if outPath then
	fs.writeFile(outPath, table.concat(out, "\n") .. "\n")
end
