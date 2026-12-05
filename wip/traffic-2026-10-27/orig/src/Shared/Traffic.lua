--!strict
--[[
	Traffic (chase agent): deterministic dense traffic shared by the server and every client.

	Nobody replicates traffic positions. TrafficService builds a plan once from the
	RoadNetwork (Traffic.build), sends its small wire form (TrafficPlan remote), and every
	machine inflates the same wire into the same geometry (Traffic.inflate). Any car's pose
	at server time t is then pure maths: Traffic.at(car, t) (t = workspace:GetServerTimeNow()).

	How the plan avoids overlaps
	  * Lanes: every directed lane of every traffic edge (RoadNetwork lane offsets, banking,
	    right-hand traffic) belongs to exactly one tour. At each node the incoming lanes are
	    matched to the outgoing lanes (Hungarian assignment: lane-correct turns, right turns
	    from the outer lane, left turns from the inner lane, no U-turns except at dead ends),
	    which splits the network into closed tours.
	  * Within a tour all cars move on one timetable, H seconds apart (headway), so they keep
	    their order and gap: no rear-ending.
	  * Across tours: each tour's period is a whole number of headways, so every tour's
	    occupancy of an intersection repeats every H seconds. Where two tours' paths come
	    within a car width, their time offsets are chosen (constraint search) so their
	    occupancy windows never overlap. Tours that cannot fit are left empty.
	  * Express layer (ChaseConfig.Traffic.Express): the inner lanes of highways are paired
	    only with each other (straight on, else right), so they form highway-only tours on
	    the same timetable. Those are filled at every slot and not scaled into MaxCars,
	    which makes the highways about 1.7x as busy without touching city density.

	API
	  Traffic.Models / ModelList / SetNames / Tints     CarPack catalog (TrafficCars data)
	  Traffic.graph(RoadNetwork) -> graph                normalised roads (cached per module)
	  Traffic.build(RoadNetwork, seed?) -> (wire, info)  server: solve a plan (about 0.5-2 s)
	  Traffic.inflate(RoadNetwork, wire) -> plan         every machine: wire -> geometry
	  Traffic.at(car, t) -> CFrame                       pose on the road surface (wheels at y=0)
	  Traffic.state(car, t) -> (CFrame, speed)           pose and speed along the heading
	  Traffic.query(plan, pos, radius, t) -> { {car, cf, speed, dist} }
	  Traffic.nearestOnRoad(graph, pos) -> (point, edge, t, dist)
	  Traffic.ahead(graph, pos, heading, dist, clearance?) -> {point, dir, edge, width}?
	A plan car: { id, tour, slot, model (name), set (paint index), length, width, height }.
]]

local ChaseConfig = require(script.Parent:WaitForChild("ChaseConfig"))
local CarsData = require(script.Parent:WaitForChild("TrafficCars"))
local Atlases = require(script.Parent:WaitForChild("TrafficAtlases"))

local TC = ChaseConfig.Traffic
local XL = TC.Express -- optional express-lane layer (see ChaseConfig.Traffic.Express)

local Traffic = {}
Traffic.Version = 2

local V3 = Vector3.new
local Y = Vector3.yAxis
local abs, max, min, floor, sqrt = math.abs, math.max, math.min, math.floor, math.sqrt

-- Catalog -----------------------------------------------------------------------------

-- A car's "set" indexes ChaseConfig.Traffic.Paints: the tint on its stud-free atlas.
Traffic.SetNames = {} :: { string }
Traffic.Tints = {} :: { [string]: Color3 }
Traffic.SetWeights = {} :: { number }
for i, p in TC.Paints do
	Traffic.SetNames[i] = p[1]
	Traffic.Tints[p[1]] = Color3.fromRGB(p[2], p[3], p[4])
	Traffic.SetWeights[i] = p[5]
end

Traffic.Models = {} :: { [string]: any }
Traffic.ModelList = {} :: { string }
do
	local S = TC.Scale
	for name, d in CarsData.Cars do
		Traffic.Models[name] = {
			name = name,
			length = d.size[3] * S,
			width = d.size[1] * S,
			height = d.size[2] * S,
			raw = d,
			atlas = Atlases[name], -- stud-free colour map (never the pack's studded ones)
			weight = TC.ModelWeights[name] or 1,
		}
		table.insert(Traffic.ModelList, name)
	end
	table.sort(Traffic.ModelList)
end

local function flat(v: Vector3): Vector3
	local f = V3(v.X, 0, v.Z)
	if f.Magnitude < 1e-6 then
		return V3(0, 0, -1)
	end
	return f.Unit
end

-- Graph -------------------------------------------------------------------------------

local graphCache: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

function Traffic.graph(RN: any): any
	local cached = graphCache[RN]
	if cached then
		return cached
	end
	local g = { nodes = {}, edges = {}, adj = {}, top = RN.ROAD_TOP or 0.4, RN = RN }
	for name, p in RN.Nodes do
		g.nodes[name] = p
	end
	for _, e in RN.Edges do
		local a, b = e.a or e[1], e.b or e[2]
		local pa, pb = g.nodes[a], g.nodes[b]
		if a and b and a ~= b and pa and pb then
			local kind = e.kind or "road"
			local lanes = e.lanes or 2
			local width = e.width or (RN.Width and RN.Width[kind]) or RN.ROAD_WIDTH or lanes * (RN.LANE_WIDTH or 12)
			local ed = {
				i = #g.edges + 1,
				a = a,
				b = b,
				kind = kind,
				lanes = lanes,
				width = width,
				speed = e.speed or TC.Speed[kind] or 46,
				bank = e.bank or 0,
				bank2 = e.bank2 or 0,
				traffic = e.traffic ~= false,
				len = (pb - pa).Magnitude,
				src = e,
			}
			table.insert(g.edges, ed)
			g.adj[a] = g.adj[a] or {}
			g.adj[b] = g.adj[b] or {}
			table.insert(g.adj[a], { edge = ed, other = b })
			table.insert(g.adj[b], { edge = ed, other = a })
		end
	end
	graphCache[RN] = g
	return g
end

-- Closest point on any edge centre line (flat distance, height differences weighted so the
-- overpass and the road under it are told apart).
function Traffic.nearestOnRoad(g: any, pos: Vector3): (Vector3, any, number, number)
	local best, bestE, bestT, bestD = pos, nil, 0, math.huge
	for _, e in g.edges do
		local pa, pb = g.nodes[e.a], g.nodes[e.b]
		local d = pb - pa
		local dd = d.X * d.X + d.Z * d.Z
		local t = if dd > 1e-6 then math.clamp(((pos.X - pa.X) * d.X + (pos.Z - pa.Z) * d.Z) / dd, 0, 1) else 0
		local q = pa + d * t
		local dist = sqrt((pos.X - q.X) ^ 2 + (pos.Z - q.Z) ^ 2) + abs(pos.Y - (q.Y + g.top)) * 2
		if dist < bestD then
			best, bestE, bestT, bestD = q + V3(0, g.top, 0), e, t, dist
		end
	end
	return best, bestE, bestT, bestD
end

local function nodeDegree(g: any, name: string): number
	return #(g.adj[name] or {})
end

-- Walk `dist` studs along the road from pos in the heading's direction, going as straight as
-- possible at junctions. The result keeps `clearance` studs away from junctions (degree 3+).
function Traffic.ahead(g: any, pos: Vector3, heading: Vector3, dist: number, clearance: number?): any
	local _, e, t = Traffic.nearestOnRoad(g, pos)
	if not e then
		return nil
	end
	local pa, pb = g.nodes[e.a], g.nodes[e.b]
	local fwd = flat(pb - pa):Dot(flat(heading)) >= 0
	local remaining = dist
	local cur, along = e, if fwd then t * e.len else (1 - t) * e.len
	local from = if fwd then e.a else e.b
	local guard = 0
	local clear = clearance or 0
	while guard < 64 do
		guard += 1
		local to = if cur.a == from then cur.b else cur.a
		local left = cur.len - along
		if remaining <= left then
			local s = along + remaining
			-- keep clear of junctions at either end of this edge
			if nodeDegree(g, to) >= 3 and cur.len - s < clear then
				s = cur.len - clear
			end
			if nodeDegree(g, from) >= 3 and s < clear then
				s = clear
			end
			if s < 0 or s > cur.len or cur.len < 2 * clear then
				remaining = left + clear -- edge too short: continue onto the next one
			else
				local p0, p1 = g.nodes[from], g.nodes[to]
				local k = s / cur.len
				return {
					point = p0:Lerp(p1, k) + V3(0, g.top, 0),
					dir = flat(p1 - p0),
					edge = cur,
					width = cur.width,
					forward = cur.a == from,
				}
			end
		end
		remaining -= left
		-- pick the straightest continuation
		local inDir = flat(g.nodes[to] - g.nodes[from])
		local bestN, bestDot = nil, -2
		for _, link in g.adj[to] or {} do
			if link.edge ~= cur then
				local d = flat(g.nodes[link.other] - g.nodes[to]):Dot(inDir)
				if d > bestDot then
					bestN, bestDot = link, d
				end
			end
		end
		if not bestN then
			return nil
		end
		from, cur, along = to, bestN.edge, 0
	end
	return nil
end

-- Lanes -------------------------------------------------------------------------------

-- Surface point and up vector at fraction t of an edge, `off` studs right of the centre
-- line looking a -> b (the same frame RoadNetwork.edgeFrame uses, banking included).
local function lanePoint(g: any, e: any, t: number, off: number): (Vector3, Vector3)
	local top = V3(0, g.top, 0)
	local pa, pb = g.nodes[e.a] + top, g.nodes[e.b] + top
	local p = pa:Lerp(pb, t)
	local bank = math.rad(e.bank + (e.bank2 - e.bank) * t)
	local cf = CFrame.lookAt(p, p + (pb - pa)) * CFrame.Angles(0, 0, bank) * CFrame.new(off, 0, 0)
	return cf.Position, cf.UpVector
end

-- How far a lane stops short of a node so the turn curve fits.
local function pullBack(g: any, node: string, e: any): number
	local links = {}
	for _, l in g.tadj[node] or {} do
		table.insert(links, l)
	end
	local deg = #links
	if deg >= 3 then
		local hw = 0
		for _, l in links do
			hw = max(hw, l.edge.width / 2)
		end
		return hw + TC.StopLineClear
	elseif deg == 2 then
		local other = if links[1].edge == e then links[2] else links[1]
		local p = g.nodes[node]
		local dIn = flat(p - g.nodes[if e.a == node then e.b else e.a])
		local dOut = flat(g.nodes[other.other] - p)
		local ang = math.acos(math.clamp(dIn:Dot(dOut), -1, 1))
		local hw = max(e.width, other.edge.width) / 2
		return math.clamp(hw * math.tan(min(ang, 2.6) / 2) + 1.5, 1, 60)
	end
	return 4
end

local function laneKey(e: any, fwd: boolean, idx: number): number
	return e.i * 64 + (if fwd then 32 else 0) + idx
end

-- Builds every directed traffic lane (deterministic order).
local function buildLanes(g: any): ({ any }, { [number]: any })
	if g.lanes then
		return g.lanes, g.laneByKey
	end
	-- traffic-only adjacency
	g.tadj = {}
	for _, e in g.edges do
		if e.traffic then
			g.tadj[e.a] = g.tadj[e.a] or {}
			g.tadj[e.b] = g.tadj[e.b] or {}
			table.insert(g.tadj[e.a], { edge = e, other = e.b })
			table.insert(g.tadj[e.b], { edge = e, other = e.a })
		end
	end
	local lanes, byKey = {}, {}
	for _, e in g.edges do
		if e.traffic and e.len > 4 then
			local n = max(1, e.lanes // 2)
			local w = e.width / max(1, e.lanes)
			local pullA, pullB = pullBack(g, e.a, e), pullBack(g, e.b, e)
			local sum = pullA + pullB
			if sum > e.len * 0.8 then
				pullA, pullB = pullA * e.len * 0.8 / sum, pullB * e.len * 0.8 / sum
			end
			local tA, tB = pullA / e.len, 1 - pullB / e.len
			local speed = max(TC.MinSpeed, e.speed * TC.SpeedFactor)
			-- express lanes: the inner XL.Lanes lanes of an XL.Kind road (a second layer of
			-- tours that never leaves them, with XL.Mult cars per headway)
			local nX = if XL and e.kind == XL.Kind and n > XL.Lanes then XL.Lanes else 0
			for _, fwd in { true, false } do
				for idx = 1, n do
					local off = (idx - 0.5) * w * (if fwd then 1 else -1)
					local p0, u0 = lanePoint(g, e, if fwd then tA else tB, off)
					local p1, u1 = lanePoint(g, e, if fwd then tB else tA, off)
					local lane = {
						key = laneKey(e, fwd, idx),
						edge = e,
						fwd = fwd,
						idx = idx,
						n = n,
						from = if fwd then e.a else e.b,
						to = if fwd then e.b else e.a,
						p0 = p0,
						p1 = p1,
						u0 = u0,
						u1 = u1,
						dir = (p1 - p0).Unit,
						speed = speed,
						len = (p1 - p0).Magnitude,
						express = idx <= nX,
					}
					table.insert(lanes, lane)
					byKey[lane.key] = lane
				end
			end
		end
	end
	g.lanes, g.laneByKey = lanes, byKey
	return lanes, byKey
end

-- Hungarian assignment (minimise cost), n x n, returns assign[row] = col.
local function hungarian(cost: { { number } }, n: number): { number }
	local INF = math.huge
	local u, v, p, way = {}, {}, {}, {}
	for i = 0, n do
		u[i], v[i], p[i], way[i] = 0, 0, 0, 0
	end
	for i = 1, n do
		p[0] = i
		local j0 = 0
		local minv, used = {}, {}
		for j = 0, n do
			minv[j], used[j] = INF, false
		end
		repeat
			used[j0] = true
			local i0, delta, j1 = p[j0], INF, 0
			for j = 1, n do
				if not used[j] then
					local cur = cost[i0][j] - u[i0] - v[j]
					if cur < minv[j] then
						minv[j], way[j] = cur, j0
					end
					if minv[j] < delta then
						delta, j1 = minv[j], j
					end
				end
			end
			for j = 0, n do
				if used[j] then
					u[p[j]] += delta
					v[j] -= delta
				else
					minv[j] -= delta
				end
			end
			j0 = j1
		until p[j0] == 0
		repeat
			local j1 = way[j0]
			p[j0] = p[j1]
			j0 = j1
		until j0 == 0
	end
	local assign = {}
	for j = 1, n do
		if p[j] ~= 0 then
			assign[p[j]] = j
		end
	end
	return assign
end

local function turnCost(g: any, a: any, b: any, rng: Random): number
	local deg = #(g.tadj[a.to] or {})
	if b.edge == a.edge then
		return if deg <= 1 then 0 else 60
	end
	local dIn, dOut = flat(a.dir), flat(b.dir)
	local ang = math.atan2(dIn:Cross(dOut).Y, dIn:Dot(dOut)) -- < 0 = right turn
	local c
	if a.express then
		-- express lanes never cross each other: straight on, else right; a left turn (across
		-- the other express lanes at an at-grade junction) only when nothing else fits
		c = if abs(ang) < 0.6 then 0 elseif ang < 0 then 1 else 1.8 + (XL.LeftTurnCost or 50)
	elseif abs(ang) < 0.6 then
		c = abs((a.idx - 0.5) / a.n - (b.idx - 0.5) / b.n) * 8
	elseif ang < 0 then
		c = ((a.n - a.idx) + (b.n - b.idx)) * 4 + 1.0
	else
		c = ((a.idx - 1) + (b.idx - 1)) * 4 + 1.8
	end
	if deg >= 3 then
		c += rng:NextNumber() * 2.6 -- variety in the turns tours take
	end
	return c
end

-- Pairs incoming with outgoing lanes at every node and returns the lane cycles (lane keys).
local function makeCycles(g: any, rng: Random): { { number } }
	local lanes = buildLanes(g)
	-- lanes are paired per node AND layer: express lanes only ever join express lanes
	local ins, outs = {}, {}
	for _, l in lanes do
		local tag = if l.express then "\0x" else ""
		local to, from = l.to .. tag, l.from .. tag
		ins[to] = ins[to] or {}
		outs[from] = outs[from] or {}
		table.insert(ins[to], l)
		table.insert(outs[from], l)
	end
	local names = {}
	for name in ins do
		table.insert(names, name)
	end
	table.sort(names)
	local succ: { [number]: any } = {}
	for _, name in names do
		local I, O = ins[name], outs[name] or {}
		local n = #I
		if n > 0 and #O == n then
			local cost = {}
			for r = 1, n do
				cost[r] = {}
				for c = 1, n do
					cost[r][c] = turnCost(g, I[r], O[c], rng)
				end
			end
			local assign = hungarian(cost, n)
			for r = 1, n do
				succ[I[r].key] = O[assign[r]]
			end
		end
	end
	local cycles, seen = {}, {}
	for _, l in lanes do
		if not seen[l.key] and succ[l.key] then
			local cyc, cur, guard = {}, l, 0
			while cur and not seen[cur.key] and guard < 100000 do
				seen[cur.key] = true
				table.insert(cyc, cur.key)
				cur = succ[cur.key]
				guard += 1
			end
			if cur and cur.key == l.key and #cyc > 0 then
				table.insert(cycles, cyc)
			end
		end
	end
	return cycles
end

-- Tours -------------------------------------------------------------------------------

-- Rotate a cycle so it starts with its longest lane (most room for the closing slow-down).
local function rotateLongest(g: any, keys: { number }): { number }
	local _, byKey = buildLanes(g)
	local bestI, bestLen = 1, -1
	for i, k in keys do
		local l = byKey[k]
		if l.len > bestLen then
			bestI, bestLen = i, l.len
		end
	end
	local out = {}
	for i = 0, #keys - 1 do
		out[i + 1] = keys[(bestI - 1 + i) % #keys + 1]
	end
	return out
end

-- Slow-down profile over a lane's middle stretch: five pieces, extra time weighted 1-2-3-2-1.
local SLOW_W = { 1 / 9, 2 / 9, 3 / 9, 2 / 9, 1 / 9 }

-- Geometry of one closed tour: polyline with up vectors, vertex speeds, cumulative time and
-- arc length. dwell[k] = extra seconds spent on lane k's middle stretch (gentle slow-down,
-- never a stop), used by the scheduler to time intersections.
local function buildTour(g: any, keys: { number }, dwell: { [number]: number }?): any
	local _, byKey = buildLanes(g)
	local E = TC.ConflictExtend
	local px, py, pz, ux, uy, uz, vs = {}, {}, {}, {}, {}, {}, {}
	local extra: { [number]: number } = {}
	local trans, lanesInfo = {}, {}
	local laneLen, kindLen = 0, { road = 0, highway = 0, dirt = 0 }
	local function push(p: Vector3, u: Vector3, v: number)
		table.insert(px, p.X)
		table.insert(py, p.Y)
		table.insert(pz, p.Z)
		table.insert(ux, u.X)
		table.insert(uy, u.Y)
		table.insert(uz, u.Z)
		table.insert(vs, v)
	end
	local m = #keys
	for k = 1, m do
		local a = byKey[keys[k]]
		local b = byKey[keys[k % m + 1]]
		local info = { first = #px + 1, mid = nil :: number?, cap = 0, len = a.len, v = a.speed }
		push(a.p0, a.u0, a.speed)
		local midLen = a.len - 2 * E
		if midLen > 10 then
			-- p0 .. p0+E | five middle pieces | p1-E .. p1
			local d = k
			info.mid = #px + 1
			for j = 0, 5 do
				local f = (E + midLen * j / 5) / a.len
				push(a.p0:Lerp(a.p1, f), a.u0:Lerp(a.u1, f).Unit, a.speed)
			end
			local piece = midLen / 5
			local vMin = max(a.speed * TC.SlowFactor, TC.SlowMinGap / TC.Headways[1])
			info.cap = if vMin < a.speed then 3 * piece * (1 / vMin - 1 / a.speed) else 0
			local dw = dwell and dwell[d]
			if dw and dw > 0 then
				for j = 1, 5 do
					extra[info.mid + j - 1] = dw * SLOW_W[j]
				end
			end
		end
		push(a.p1, a.u1, a.speed)
		laneLen += a.len
		kindLen[a.edge.kind] = (kindLen[a.edge.kind] or 0) + a.len
		lanesInfo[k] = info
		local startIdx = #px
		local P0, P3 = a.p1, b.p0
		local d0, d3 = a.dir, b.dir
		local chord = (P3 - P0).Magnitude
		local ang = math.acos(math.clamp(flat(d0):Dot(flat(d3)), -1, 1))
		if chord > 0.5 then
			local uturn = flat(d0):Dot(flat(d3)) < -0.7
			local h = if uturn then max(chord * 0.9, 10) else max(chord * 0.5, 2)
			local C1, C2 = P0 + d0 * h, P3 - d3 * h
			local samples = math.clamp(math.ceil(chord / 3), 2, 14)
			if uturn then
				samples = max(samples, 10)
			end
			local vMid = min(a.speed, b.speed) * (1 - 0.55 * ang / math.pi)
			if ang > 0.05 then
				local radius = chord / (2 * math.sin(ang / 2))
				vMid = min(vMid, sqrt(TC.TurnAccel * radius))
			end
			vMid = max(TC.MinSpeed, vMid)
			for j = 1, samples - 1 do
				local s = j / samples
				local q = 1 - s
				local p = P0 * (q * q * q) + C1 * (3 * q * q * s) + C2 * (3 * q * s * s) + P3 * (s * s * s)
				local up = a.u1:Lerp(b.u0, s).Unit
				local endV = if s < 0.5 then a.speed else b.speed
				local w = abs(2 * s - 1)
				push(p, up, vMid + (endV - vMid) * w * w)
			end
		end
		table.insert(trans, { node = a.to, first = startIdx, last = #px + 1, lane = k })
	end
	-- close the loop
	push(V3(px[1], py[1], pz[1]), V3(ux[1], uy[1], uz[1]), vs[1])
	local nV = #px
	local ct, cs = { 0 }, { 0 }
	for i = 2, nV do
		local d = sqrt((px[i] - px[i - 1]) ^ 2 + (py[i] - py[i - 1]) ^ 2 + (pz[i] - pz[i - 1]) ^ 2)
		local v = max(TC.MinSpeed * 0.5, (vs[i] + vs[i - 1]) / 2)
		cs[i] = cs[i - 1] + d
		ct[i] = ct[i - 1] + d / v + (extra[i - 1] or 0)
	end
	-- vertex tangents (smooth headings through the curves)
	local tx, ty, tz = {}, {}, {}
	for i = 1, nV do
		local iPrev = if i == 1 then nV - 1 else i - 1
		local iNext = if i == nV then 2 else i + 1
		local d1 = V3(px[i] - px[iPrev], py[i] - py[iPrev], pz[i] - pz[iPrev])
		local d2 = V3(px[iNext] - px[i], py[iNext] - py[i], pz[iNext] - pz[i])
		local t = (if d1.Magnitude > 1e-4 then d1.Unit else Vector3.zero) + (if d2.Magnitude > 1e-4 then d2.Unit else Vector3.zero)
		if t.Magnitude < 1e-4 then
			t = if d2.Magnitude > 1e-4 then d2 else V3(0, 0, -1)
		end
		t = t.Unit
		tx[i], ty[i], tz[i] = t.X, t.Y, t.Z
	end
	local lo, hi = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
	for i = 1, nV do
		local p = V3(px[i], py[i], pz[i])
		lo, hi = lo:Min(p), hi:Max(p)
	end
	return {
		keys = keys,
		px = px,
		py = py,
		pz = pz,
		ux = ux,
		uy = uy,
		uz = uz,
		tx = tx,
		ty = ty,
		tz = tz,
		vs = vs,
		ct = ct,
		cs = cs,
		Traw = ct[nV],
		L = cs[nV],
		trans = trans,
		lanes = lanesInfo,
		lo = lo,
		hi = hi,
		laneLen = laneLen,
		kindLen = kindLen,
		nV = nV,
	}
end

-- index i with arr[i] <= x < arr[i+1]
local function search(arr: { number }, x: number, n: number): number
	local lo, hi = 1, n - 1
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if arr[mid] <= x then
			lo = mid
		else
			hi = mid - 1
		end
	end
	return lo
end

-- A car's vertex index at tour time tau: the one it was at last time, or the next (cars only move
-- on), else the full search. ct never decreases, so a cached i with ct[i] <= tau < ct[i+1] is
-- exactly search()'s answer (2026-10-25 perf pass: a full search per rendered car per frame).
local function indexAt(car: any, ct: { number }, tau: number, n: number): number
	local i = car.ix
	if i then
		if ct[i] <= tau and tau < ct[i + 1] then
			return i
		end
		local j = i + 1
		if j < n and ct[j] <= tau and tau < ct[j + 1] then
			car.ix = j
			return j
		end
	end
	i = search(ct, tau, n)
	car.ix = i
	return i
end

-- position and time at arc length s (wrapped, time unwrapped)
local function sampleArc(tour: any, s: number): (Vector3, number)
	local L = tour.L
	local base = floor(s / L)
	local sw = s - base * L
	local i = search(tour.cs, sw, tour.nV)
	local s0, s1 = tour.cs[i], tour.cs[i + 1]
	local a = if s1 > s0 then (sw - s0) / (s1 - s0) else 0
	local p = V3(tour.px[i], tour.py[i], tour.pz[i]):Lerp(V3(tour.px[i + 1], tour.py[i + 1], tour.pz[i + 1]), a)
	local t = tour.ct[i] + (tour.ct[i + 1] - tour.ct[i]) * a + base * tour.Traw
	return p, t
end

-- Plan building (server) --------------------------------------------------------------

-- Conflict zones between turn paths (each extended by ConflictExtend studs of lane on both
-- sides). Times are relative to each turn's start, so they survive the scheduler's
-- slow-downs (which only touch lane middles). Returns a list of transition records
-- { tour, k, conflicts = { {other, aRel1, aRel2, bRel1, bRel2} } }.
local function findConflicts(tours: { any }): { any }
	local E = TC.ConflictExtend
	local step = 2
	local thr = TC.ConflictGap
	local maxLen = 0
	for _, m in Traffic.Models do
		maxLen = max(maxLen, m.length)
	end
	local pad = maxLen / 2 + TC.ConflictMargin
	local recs = {}
	for ti, tour in tours do
		for k, tr in tour.trans do
			local sStart = tour.cs[tr.first]
			local s0 = sStart - E
			local s1 = tour.cs[tr.last] + E
			local _, tStart = sampleArc(tour, sStart)
			local pts, times, arcs = {}, {}, {}
			local lo, hi = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
			local s = s0
			while s <= s1 + 1e-6 do
				local p, t = sampleArc(tour, s)
				table.insert(pts, p)
				table.insert(times, t - tStart)
				table.insert(arcs, s)
				lo, hi = lo:Min(p), hi:Max(p)
				s += step
			end
			table.insert(recs, {
				tour = ti,
				k = k,
				pts = pts,
				times = times,
				arcs = arcs,
				lo = lo - V3(thr, 8, thr),
				hi = hi + V3(thr, 8, thr),
				conflicts = {},
			})
		end
	end
	local CELL = 200
	local cells: { [string]: { number } } = {}
	for ri, r in recs do
		for cx = floor(r.lo.X / CELL), floor(r.hi.X / CELL) do
			for cz = floor(r.lo.Z / CELL), floor(r.hi.Z / CELL) do
				local key = cx .. "," .. cz
				cells[key] = cells[key] or {}
				table.insert(cells[key], ri)
			end
		end
	end
	local done: { [number]: boolean } = {}
	local thr2 = thr * thr
	local count = 0
	for _, list in cells do
		for x = 1, #list do
			for y = x + 1, #list do
				local i, j = list[x], list[y]
				local key = min(i, j) * 100000 + max(i, j)
				if not done[key] then
					done[key] = true
					local A, B = recs[i], recs[j]
					if A.lo.X <= B.hi.X and B.lo.X <= A.hi.X and A.lo.Z <= B.hi.Z and B.lo.Z <= A.hi.Z and A.lo.Y <= B.hi.Y and B.lo.Y <= A.hi.Y then
						local a1, a2, b1, b2 = math.huge, -math.huge, math.huge, -math.huge
						local same = A.tour == B.tour
						local L = tours[A.tour].L
						local ia1, ib1 = 1, 1
						for ia, pa in A.pts do
							for ib, pb in B.pts do
								local dx, dz = pa.X - pb.X, pa.Z - pb.Z
								local near = dx * dx + dz * dz < thr2 and abs(pa.Y - pb.Y) < 6
								if near and same then
									local ds = abs(A.arcs[ia] - B.arcs[ib]) % L
									near = min(ds, L - ds) > TC.SelfArcGap
								end
								if near then
									local ta, tb = A.times[ia], B.times[ib]
									if ta < a1 then
										a1, ia1 = ta, ia
									end
									if ta > a2 then a2 = ta end
									if tb < b1 then
										b1, ib1 = tb, ib
									end
									if tb > b2 then b2 = tb end
								end
							end
						end
						if a2 >= a1 then
							-- local speeds from neighbouring samples
							local function speedAt(R: any, idx: number): number
								local n = #R.pts
								local i2 = math.clamp(idx, 1, n - 1)
								local dt = R.times[i2 + 1] - R.times[i2]
								return max(TC.MinSpeed, if dt > 0 then step / dt else TC.MinSpeed)
							end
							local va, vb = speedAt(A, ia1), speedAt(B, ib1)
							local c = { other = j, a1 = a1 - pad / va, a2 = a2 + pad / va, b1 = b1 - pad / vb, b2 = b2 + pad / vb }
							table.insert(A.conflicts, c)
							table.insert(B.conflicts, { other = i, a1 = c.b1, a2 = c.b2, b1 = c.a1, b2 = c.a2 })
							count += 1
						end
					end
				end
			end
		end
	end
	for _, r in recs do
		r.pts, r.times, r.arcs = nil, nil, nil
	end
	return recs, count
end

-- Free phase search: smallest d >= 0 so (g + d) mod H avoids every forbidden interval.
local function firstFree(intervals: { { number } }, g: number, H: number, limit: number): number?
	if #intervals == 0 then
		return 0
	end
	local d = 0
	local guard = 0
	while d <= limit and guard < 200 do
		guard += 1
		local x = (g + d) % H
		local pushTo = nil
		for _, iv in intervals do
			-- interval (lo, hi) mod H, width < H
			local rel = (x - iv[1]) % H
			if rel > 0 and rel < iv[2] - iv[1] then
				local need = (iv[2] - iv[1]) - rel
				if not pushTo or need > pushTo then
					pushTo = need
				end
			end
		end
		if not pushTo then
			return d
		end
		d += pushTo + 1e-4
	end
	return nil
end

-- Sequential scheduler: places tours one by one. For each tour it picks the phase of its
-- first conflicting turn, then walks its turns in order, slowing earlier lanes (within their
-- capacity) so every turn meets a free phase against the turns already placed.
-- Returns per-tour { o, n, dwell } or nil when a tour does not fit (left empty).
local function schedule(g: any, tours: { any }, recs: { any }, H: number, rng: Random): ({ any }, number)
	local margin = TC.ConflictTimeMargin
	local recIndex: { [number]: { [number]: number } } = {}
	for ri, r in recs do
		recIndex[r.tour] = recIndex[r.tour] or {}
		recIndex[r.tour][r.k] = ri
	end
	local phase: { [number]: number } = {} -- placed transition record -> global phase of its start
	local order = {}
	for i in tours do
		table.insert(order, i)
	end
	table.sort(order, function(x, y)
		return tours[x].laneLen > tours[y].laneLen
	end)
	local result = {}
	local droppedLen = 0
	for _, ti in order do
		local tour = tours[ti]
		local M = #tour.trans
		local rawStart = {}
		for k, tr in tour.trans do
			rawStart[k] = tour.ct[tr.first]
		end
		local firstC = nil
		for k = 1, M do
			local r = recs[recIndex[ti][k]]
			if #r.conflicts > 0 then
				firstC = firstC or k
			end
		end
		local function forbiddenFor(ri: number, own: { [number]: number }): { { number } }
			local list = {}
			for _, c in recs[ri].conflicts do
				local gB = own[c.other] or phase[c.other]
				if gB then
					local lo = gB + c.b1 - c.a2 - margin
					local hi = gB + c.b2 - c.a1 + margin
					if hi - lo >= H then
						return { { 0, H * 2 } } -- nothing fits
					end
					table.insert(list, { lo, hi })
				end
			end
			return list
		end
		local placed: { [number]: number }? = nil
		local dwell: { [number]: number } = {}
		if not firstC then
			placed = {}
		else
			local tries = TC.PhaseTries
			for attempt = 1, tries do
				local own: { [number]: number } = {}
				local cap = {}
				for k = 1, M do
					cap[k] = tour.lanes[k].cap
				end
				local dw: { [number]: number } = {}
				local ok = true
				-- phase of the first conflicting turn
				local ri0 = recIndex[ti][firstC]
				local base = rng:NextNumber() * H
				local ivs = forbiddenFor(ri0, own)
				local d0 = firstFree(ivs, base, H, H)
				if not d0 or (ivs[1] and ivs[1][2] - ivs[1][1] >= H) then
					ok = false
				else
					own[ri0] = (base + d0) % H
				end
				local shift = 0 -- dwell added since firstC
				local lastC = firstC
				if ok then
					for k = firstC + 1, M do
						local ri = recIndex[ti][k]
						if #recs[ri].conflicts > 0 then
							local gk = (own[recIndex[ti][firstC]] + (rawStart[k] - rawStart[firstC]) + shift) % H
							local room = 0
							for j = lastC + 1, k do
								room += cap[j]
							end
							local iv = forbiddenFor(ri, own)
							local d = firstFree(iv, gk, H, room)
							if not d then
								ok = false
								break
							end
							-- spend d on lanes k, k-1, ... back to the previous conflicting turn
							local left = d
							local j = k
							while left > 1e-9 and j > lastC do
								local use = min(left, cap[j])
								if use > 0 then
									dw[j] = (dw[j] or 0) + use
									cap[j] -= use
									left -= use
								end
								j -= 1
							end
							shift += d
							own[ri] = (gk + d) % H
							lastC = k
						end
					end
				end
				if ok then
					-- close the loop: total time must be a whole number of headways; the extra
					-- goes on lanes up to the first conflicting turn (shifts every turn alike)
					local total = tour.Traw + shift
					local n = max(1, math.ceil(total / H - 1e-9))
					local padNeed = n * H - total
					local room = 0
					for j = 1, firstC do
						room += cap[j]
					end
					if padNeed > room + 1e-9 then
						-- try one more headway is never smaller; give up this attempt
						ok = false
					else
						local left = padNeed
						for j = firstC, 1, -1 do
							local use = min(left, cap[j])
							if use > 0 then
								dw[j] = (dw[j] or 0) + use
								cap[j] -= use
								left -= use
							end
						end
						placed = own
						dwell = dw
						break
					end
				end
			end
		end
		if placed then
			for ri, gph in placed do
				phase[ri] = gph
			end
			-- offset: actual tour time of the first conflicting turn minus its phase
			local built = buildTour(g, tour.keys, dwell)
			local n = max(1, floor(built.Traw / H + 0.5))
			local o
			if firstC then
				o = (built.ct[built.trans[firstC].first] - placed[recIndex[ti][firstC]]) % H
			else
				o = rng:NextNumber() * H
			end
			if not firstC then
				-- no conflicts: pad the first lane so the period is whole headways
				local need = math.ceil(built.Traw / H - 1e-9) * H - built.Traw
				dwell = {}
				for k = 1, M do
					if need <= 1e-9 then
						break
					end
					local use = min(need, tour.lanes[k].cap)
					if use > 0 then
						dwell[k] = use
						need -= use
					end
				end
				built = buildTour(g, tour.keys, dwell)
				n = max(1, floor(built.Traw / H + 0.5))
			end
			result[ti] = { o = o, n = n, dwell = dwell, err = abs(built.Traw - n * H) }
		else
			droppedLen += tour.laneLen
		end
	end
	return result, droppedLen
end

local function desiredCars(tour: any): number
	if XL and tour.express then
		return tour.laneLen / XL.Spacing
	end
	local n = 0
	for kind, len in tour.kindLen do
		n += len / (TC.Spacing[kind] or 120)
	end
	return n
end

local function pickWeighted(rng: Random, list: { any }, weightOf: (any) -> number): any
	local total = 0
	for _, v in list do
		total += weightOf(v)
	end
	local r = rng:NextNumber() * total
	for _, v in list do
		r -= weightOf(v)
		if r <= 0 then
			return v
		end
	end
	return list[#list]
end

-- Server: solve a plan. Returns the wire table (send it with the TrafficPlan remote) and a
-- report table for logs/tests.
function Traffic.build(RN: any, seed: number?): (any, any)
	local clock = os.clock()
	local g = Traffic.graph(RN)
	local rng = Random.new(seed or TC.Seed)
	local best: any = nil
	for attempt = 1, TC.PairingAttempts do
		local cycles = makeCycles(g, rng)
		local tours = {}
		for _, keys in cycles do
			local tour = buildTour(g, rotateLongest(g, keys))
			tour.express = g.laneByKey[keys[1]].express
			table.insert(tours, tour)
		end
		local recs, nConf = findConflicts(tours)
		local totalLen, mainLen = 0, 0
		for _, tour in tours do
			totalLen += tour.laneLen
			if not tour.express then
				mainLen += tour.laneLen
			end
		end
		for _, H in TC.Headways do
			local res, droppedLen = schedule(g, tours, recs, H, rng)
			-- express tours are filled on their own (not scaled into MinCars..MaxCars). The main
			-- layer comes first: an empty main tour costs XL.DropWeight x its share of MaxCars,
			-- an express car scores XL.CarWeight, so express density never buys empty streets.
			local cars, xCars, mainDropped = 0, 0, 0
			for i, tour in tours do
				if res[i] then
					if tour.express then
						xCars += min(res[i].n, desiredCars(tour))
					else
						cars += min(res[i].n, desiredCars(tour))
					end
				elseif not tour.express then
					mainDropped += tour.laneLen
				end
			end
			local share = droppedLen / max(1, totalLen)
			local score
			if XL then
				score = min(cars, TC.MaxCars) - mainDropped / max(1, mainLen) * TC.MaxCars * XL.DropWeight + xCars * XL.CarWeight + H * 0.01
			else
				score = min(cars, TC.MaxCars) - share * TC.MaxCars + H * 0.01
			end
			if not best or score > best.score then
				best = { score = score, H = H, tours = tours, res = res, droppedShare = share, conflicts = nConf, attempt = attempt }
			end
		end
		if best and best.droppedShare == 0 and best.score >= TC.MaxCars then
			break
		end
	end
	assert(best, "Traffic.build: no plan")
	local H = best.H
	local want, totalWant = {}, 0
	for i, tour in best.tours do
		local r = best.res[i]
		if r then
			want[i] = min(r.n, desiredCars(tour))
			if not tour.express then
				totalWant += want[i]
			end
		end
	end
	local target = math.clamp(totalWant, TC.MinCars, TC.MaxCars)
	local factor = if totalWant > 0 then target / totalWant else 0
	local wire = { v = Traffic.Version, H = H, tours = {} }
	local carCount, carry, dropped, maxErr = 0, 0, 0, 0
	local xCarry, xCount, xTours = 0, 0, 0
	local setWeights = Traffic.SetWeights
	local setIndices = {}
	for k in setWeights do
		setIndices[k] = k
	end
	for i, tour in best.tours do
		local r = best.res[i]
		if not r then
			dropped += 1
		else
			if r.err <= 0.05 then
				maxErr = max(maxErr, r.err)
			end
			local slots = r.n
			local exact = if tour.express then min(slots, want[i]) + xCarry else min(slots, want[i] * factor) + carry
			local count = min(slots, floor(exact))
			if r.err > 0.05 then
				count = 0 -- could not be made a whole number of headways: leave it empty
			end
			if tour.express then
				xCarry = exact - count
				xCount += count
				xTours += 1
			else
				carry = exact - count
			end
			local cars = {}
			if count > 0 then
				local phase = rng:NextNumber()
				local used = {}
				for c = 0, count - 1 do
					local slot = floor((c + phase) * slots / count) % slots
					while used[slot] do
						slot = (slot + 1) % slots
					end
					used[slot] = true
					local model = pickWeighted(rng, Traffic.ModelList, function(name)
						return Traffic.Models[name].weight
					end)
					local setIdx = pickWeighted(rng, setIndices, function(k)
						return setWeights[k]
					end)
					table.insert(cars, { slot, table.find(Traffic.ModelList, model), setIdx })
				end
			end
			carCount += #cars
			local dw = {}
			for k, d in r.dwell do
				table.insert(dw, { k, d })
			end
			table.insert(wire.tours, { keys = tour.keys, n = slots, o = r.o, dwell = dw, cars = cars })
		end
	end
	local info = {
		cars = carCount,
		tours = #best.tours,
		droppedTours = dropped,
		expressCars = xCount,
		expressTours = xTours,
		droppedShare = best.droppedShare,
		headway = H,
		conflicts = best.conflicts,
		attempt = best.attempt,
		lanes = #(g.lanes or {}),
		periodError = maxErr,
		seconds = os.clock() - clock,
	}
	return wire, info
end

-- Every machine: wire -> plan with geometry. Deterministic (same RoadNetwork, same maths).
function Traffic.inflate(RN: any, wire: any): any
	local g = Traffic.graph(RN)
	buildLanes(g)
	local H = wire.H
	local plan = { H = H, tours = {}, cars = {}, v = wire.v }
	for ti, w in wire.tours do
		local dwell = {}
		for _, pair in w.dwell or {} do
			dwell[pair[1]] = pair[2]
		end
		local tour = buildTour(g, w.keys, dwell)
		local T = w.n * H
		local k = T / tour.Traw -- removes float residue only (the scheduler made it whole)
		for i = 1, tour.nV do
			tour.ct[i] *= k
		end
		tour.T = T
		tour.o = w.o
		tour.index = ti
		tour.trans = nil
		tour.lanes = nil
		table.insert(plan.tours, tour)
		for _, c in w.cars do
			local name = Traffic.ModelList[c[2]] or Traffic.ModelList[1]
			local m = Traffic.Models[name]
			table.insert(plan.cars, {
				id = #plan.cars + 1,
				tour = tour,
				slot = c[1],
				model = name,
				set = c[3] or 1,
				length = m.length,
				width = m.width,
				height = m.height,
				H = H,
			})
		end
	end
	return plan
end

-- Pose ---------------------------------------------------------------------------------

function Traffic.state(car: any, t: number): (CFrame, number)
	local tour = car.tour
	local T = tour.T
	local tau = (t + tour.o + car.slot * car.H) % T
	local ct = tour.ct
	local i = indexAt(car, ct, tau, tour.nV)
	local t0, t1 = ct[i], ct[i + 1]
	local a = if t1 > t0 then (tau - t0) / (t1 - t0) else 0
	local px, py, pz = tour.px, tour.py, tour.pz
	local pos = V3(px[i] + (px[i + 1] - px[i]) * a, py[i] + (py[i + 1] - py[i]) * a, pz[i] + (pz[i + 1] - pz[i]) * a)
	local tx, ty, tz = tour.tx, tour.ty, tour.tz
	local look = V3(tx[i] + (tx[i + 1] - tx[i]) * a, ty[i] + (ty[i + 1] - ty[i]) * a, tz[i] + (tz[i + 1] - tz[i]) * a)
	local ux, uy, uz = tour.ux, tour.uy, tour.uz
	local up = V3(ux[i] + (ux[i + 1] - ux[i]) * a, uy[i] + (uy[i + 1] - uy[i]) * a, uz[i] + (uz[i + 1] - uz[i]) * a)
	if look.Magnitude < 1e-4 then
		look = V3(0, 0, -1)
	end
	look = look.Unit
	local right = look:Cross(if up.Magnitude > 1e-4 then up.Unit else Y)
	if right.Magnitude < 1e-4 then
		right = look:Cross(Y)
	end
	right = right.Unit
	local up2 = right:Cross(look)
	local seg = sqrt((px[i + 1] - px[i]) ^ 2 + (py[i + 1] - py[i]) ^ 2 + (pz[i + 1] - pz[i]) ^ 2)
	local speed = if t1 > t0 then seg / (t1 - t0) else 0
	return CFrame.fromMatrix(pos, right, up2, -look), speed
end

function Traffic.at(car: any, t: number): CFrame
	local cf = Traffic.state(car, t)
	return cf
end

-- Cars within radius of pos at time t (tour bounding boxes skip far tours).
function Traffic.query(plan: any, pos: Vector3, radius: number, t: number): { any }
	local out = {}
	local r2 = radius * radius
	local x, y, z = pos.X, pos.Y, pos.Z
	for _, car in plan.cars do
		local tour = car.tour
		if x >= tour.lo.X - radius and x <= tour.hi.X + radius and z >= tour.lo.Z - radius and z <= tour.hi.Z + radius then
			-- cheap position first (no CFrame); the full pose only for cars in range
			local tau = (t + tour.o + car.slot * car.H) % tour.T
			local ct = tour.ct
			local i = indexAt(car, ct, tau, tour.nV)
			local t0, t1 = ct[i], ct[i + 1]
			local a = if t1 > t0 then (tau - t0) / (t1 - t0) else 0
			local px, py, pz = tour.px, tour.py, tour.pz
			local dx = px[i] + (px[i + 1] - px[i]) * a - x
			local dy = py[i] + (py[i + 1] - py[i]) * a - y
			local dz = pz[i] + (pz[i + 1] - pz[i]) * a - z
			local d2 = dx * dx + dy * dy + dz * dz
			if d2 <= r2 then
				local cf, speed = Traffic.state(car, t)
				table.insert(out, { car = car, cf = cf, speed = speed, dist = sqrt(d2) })
			end
		end
	end
	return out
end

-- Oriented-box overlap on the ground plane: box A (cf, half extents) vs traffic car.
function Traffic.overlap(cfA: CFrame, halfA: Vector2, cfB: CFrame, halfB: Vector2): boolean
	local axes = { flat(cfA.RightVector), flat(cfA.LookVector), flat(cfB.RightVector), flat(cfB.LookVector) }
	local d = cfB.Position - cfA.Position
	if abs(d.Y) > 8 then
		return false
	end
	d = V3(d.X, 0, d.Z)
	local aR, aL, bR, bL = axes[1], axes[2], axes[3], axes[4]
	for _, ax in axes do
		local ra = abs(aR:Dot(ax)) * halfA.X + abs(aL:Dot(ax)) * halfA.Y
		local rb = abs(bR:Dot(ax)) * halfB.X + abs(bL:Dot(ax)) * halfB.Y
		if abs(d:Dot(ax)) > ra + rb then
			return false
		end
	end
	return true
end

return Traffic
