--!strict
--[[
	Traffic (chase agent; v3 2026-10-27 traffic agent): deterministic traffic shared by the server
	and every client.

	Nobody replicates traffic positions. TrafficService builds a plan once from the
	RoadNetwork (Traffic.build), sends its small wire form (TrafficPlan remote), and every
	machine inflates the same wire into the same geometry (Traffic.inflate). Any car's pose at
	server time t is then pure maths: Traffic.state(car, t) (t = workspace:GetServerTimeNow()).

	How it works
	  * Lanes: every directed lane AI traffic drives (RoadNetwork.trafficLanes) belongs to
	    exactly one tour: at each node the incoming lanes are matched to the outgoing lanes
	    (Hungarian assignment), which splits the network into closed tours. A highway's lanes per
	    direction are one band (below), a lane of its own in this matching. Where a road meets a
	    highway (RoadNetwork.highwayJunction) street cars turn round before the junction (they
	    used to turn right onto the curb lane: user 2026-10-27 "cars can not go straight ... make
	    it so its an exit"; since the band took every highway lane there is nothing to merge into).
	  * Within a tour every car drives the same profile, slot x h seconds apart. Main tours (city,
	    roads, the highways' curb lanes) use h = the light cycle, so every car of a tour meets a
	    given light at the same moment of its cycle: arriving in green it drives through, else it
	    stops at the line and pulls away when its light turns green (user: "stop at red lights
	    and go on green"; TrafficSignalController's timing, ChaseConfig.Traffic.Signal, and the
	    poles' phases / offsets via RoadNetwork.signalPhase / signalOffset). At a stop sign
	    (RoadNetwork.approachControl) every car stops, waits for a gap if it has to, and turns
	    slowly.
	  * Express tours (a highway band, ChaseConfig.Traffic.Express) never meet a light or leave
	    the highways. They close to whole slots of cycle / ExpressDiv, but their cars sit anywhere:
	    clusters of 1-3 cars at random spots, each car of a cluster in its own lane (a sideways
	    offset from the band's middle; user 2026-10-27: "put highway cars in all 3 lanes at random
	    spots ... mostly single cars with sometimes 2 or 3 near each other in different lanes"),
	    and one single car in each of the longest gaps between clusters (2026-10-28).
	  * A main slot holds 0-3 cars (ChaseConfig.Traffic.Platoon; user: spaced out "except sometimes
	    there can be 2 cars kind of close, or sometimes 3"). A follower repeats the car ahead's
	    drive Lag s later and Gap studs back (Newell's car following), so a group queues at a
	    light and pulls away one after another.
	  * Across tours: each turn's occupancy repeats every h; where two tours' paths come within a
	    car width (the whole group counted), the scheduler picks phases so their windows never
	    overlap, by slowing lane middles, waiting longer at a stop sign, or stopping at a light.
	    Lights are hard limits: no car crosses its line in red. Tours that cannot fit are left
	    empty.
	  * Timing: speeds at the polyline's vertices with constant acceleration between them (smooth
	    stops and starts); a wait at a line is a zero-length segment.
	  * A thinner road (2026-11-21, the map expansion's long trunks between cities): a chain's
	    `density` in the road data (0 < share <= 1) asks for that share of the cars it carries
	    today. A tour's cars drive its whole loop, so a tour has one share: the largest of its
	    roads' (a road without the option counts as 1, so no road gets fewer cars than it asks
	    for). Only the cars change, never a tour or its timetable: a band's clusters, and the gaps
	    the fill looks for, are 1 / share as far apart (LaneGap and Stagger stay), a street's slots
	    are filled share as often. Such a tour's cars come from a stream of its own after today's
	    are drawn and dropped, so every other tour keeps its cars, car for car (Traffic.build).

	API
	  Traffic.Models / ModelList / SetNames / Tints     the cars of ChaseConfig.Traffic.Pack (TrafficLowPoly / TrafficCars data)
	  Traffic.Cycle                                      the light cycle (s)
	  Traffic.graph(RoadNetwork) -> graph                normalised roads (cached per module)
	  Traffic.build(RoadNetwork, seed?) -> (wire, info)  server: solve a plan (1-3 s of CPU in 10 ms slices)
	  Traffic.inflate(RoadNetwork, wire) -> plan         every machine: wire -> geometry
	  Traffic.at(car, t) -> CFrame                       pose on the road surface (wheels at y=0)
	  Traffic.state(car, t) -> (CFrame, speed)           pose and speed along the heading
	  Traffic.query(plan, pos, radius, t) -> { {car, cf, speed, dist} }
	  Traffic.nearestOnRoad(graph, pos) -> (point, edge, t, dist)
	  Traffic.ahead(graph, pos, heading, dist, clearance?) -> {point, dir, edge, width}?
	  Traffic.overlapCar(cfA, halfA, cfB, car) -> boolean  a box against a traffic car's real outline (Models[name].hull)
	  Traffic.raceOff(player) -> boolean                 racing on a ground track: their traffic is gone (ChaseConfig.Traffic.RaceOff)
	A plan car: { id, tour, slot, k (place in its group, 0 = first), lag, gap, off (studs right of
	its tour's lane: a band car's own lane), model (name), set (paint index), length, width, height }.
]]

local ChaseConfig = require(script.Parent:WaitForChild("ChaseConfig"))
local CarsData = require(script.Parent:WaitForChild(if ChaseConfig.Traffic.Pack == "LowPoly" then "TrafficLowPoly" else "TrafficCars")) :: any
local Atlases = require(script.Parent:WaitForChild("TrafficAtlases"))
-- each CarPack car's real outline from above (2026-11-12; build/tools/traffic_hulls.lua). The LowPoly pack has none: its box.
local Hulls = (if ChaseConfig.Traffic.Pack == "LowPoly" then nil else require(script.Parent:WaitForChild("TrafficHulls"))) :: any

local TC = ChaseConfig.Traffic
local XL = TC.Express -- optional express-lane layer (see ChaseConfig.Traffic.Express)
local SG = TC.Signal
local ST = TC.Stop
local PL = TC.Platoon

local Traffic = {}
Traffic.Version = 4 -- (4: a car may carry its own lag / gap / sideways offset: the highway bands)

local V3 = Vector3.new
local Y = Vector3.yAxis
local abs, max, min, floor, sqrt = math.abs, math.max, math.min, math.floor, math.sqrt

-- TrafficSignalController shows green while (t + offset - phase * HALF) % CYCLE < Green
local HALF = SG.Green + SG.Amber + SG.AllRed
local CYCLE = HALF * 2
Traffic.Cycle = CYCLE
local FORBID = 1e6 -- the cost of a turn the junction rules never allow
local BLOCKED = { blocked = true } -- a timing pair that never fits (a car stopped in another's path)
local MIN_DENSITY = 0.05 -- a tour's share of today's cars is never below this (0 would divide by zero)

-- The one-time builds (the server's plan, every machine's inflate) hand the frame back every
-- SLICE s when their thread can yield, so nobody's game freezes for the whole build (2026-10-27,
-- user: "npc scripts you need to optimize to not lag"). `busy` = CPU seconds spent so far.
local SLICE = 0.01
local sliceStart, busy = os.clock(), 0
local function breathe()
	local now = os.clock()
	if now - sliceStart >= SLICE and coroutine.isyieldable() then
		busy += now - sliceStart
		task.wait()
		sliceStart = os.clock()
	end
end
local function busyStart()
	sliceStart, busy = os.clock(), 0
end
local function busyTotal(): number
	return busy + (os.clock() - sliceStart)
end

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
Traffic.Scale = CarsData.Scale or TC.Scale -- the catalog's studs -> game studs (ChaseConfig.Traffic.Pack)

-- A car's hit outline (2026-11-12, user: "make the cars on road have more accurate collision systems, some cars have hitboxes
-- bigger than their models"): until then every hit was tested against the model's whole bounding box, wing mirrors and
-- aerials included, square at the corners where the noses and tails taper. list = TrafficHulls' { x, z, x, z ... } round the
-- car's bounding-box centre (catalog studs, +x its right, +z its back), a convex outline of the body and wheels. Built once
-- per model: the corners in game studs, the axes to test (the outline's edge normals, none twice, and the car's own two) and
-- the outline's reach along each.
local function buildHull(list: any, S: number): any
	if type(list) ~= "table" or #list < 6 then
		return nil
	end
	local n = #list // 2
	local xs, zs = table.create(n), table.create(n)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for i = 1, n do
		local x, z = list[2 * i - 1] * S, list[2 * i] * S
		xs[i], zs[i] = x, z
		minX, maxX, minZ, maxZ = min(minX, x), max(maxX, x), min(minZ, z), max(maxZ, z)
	end
	local ax, az, lo, hi = {}, {}, {}, {}
	local function add(nx: number, nz: number)
		for k = 1, #ax do
			if abs(ax[k] * nx + az[k] * nz) > 0.999999 then
				return
			end
		end
		local a, b = math.huge, -math.huge
		for i = 1, n do
			local p = xs[i] * nx + zs[i] * nz
			a, b = min(a, p), max(b, p)
		end
		table.insert(ax, nx)
		table.insert(az, nz)
		table.insert(lo, a)
		table.insert(hi, b)
	end
	add(1, 0)
	add(0, 1)
	for i = 1, n do
		local j = i % n + 1
		local ex, ez = xs[j] - xs[i], zs[j] - zs[i]
		local len = sqrt(ex * ex + ez * ez)
		if len > 1e-4 then
			add(ez / len, -ex / len)
		end
	end
	return { n = n, x = xs, z = zs, ax = ax, az = az, lo = lo, hi = hi, width = maxX - minX, length = maxZ - minZ }
end

do
	local S = Traffic.Scale
	for name, d in CarsData.Cars do
		Traffic.Models[name] = {
			name = name,
			length = d.size[3] * S,
			width = d.size[1] * S,
			height = d.size[2] * S,
			half = Vector2.new(d.size[1] * S / 2, d.size[3] * S / 2), -- (the bounding box: the quick test before the outline)
			hull = buildHull(Hulls and Hulls.Hulls and Hulls.Hulls[name], S),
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
	local g = { nodes = {}, edges = {}, adj = {}, hwj = {}, top = RN.ROAD_TOP or 0.4, RN = RN }
	local quiet = {} -- ChaseConfig.Traffic.NoTrafficRoads
	for _, name in TC.NoTrafficRoads or {} do
		quiet[name] = true
	end
	for name, p in RN.Nodes do
		g.nodes[name] = p
		g.hwj[name] = if RN.highwayJunction then RN.highwayJunction(name) else nil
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
				traffic = e.traffic ~= false and not quiet[e.road],
				-- the share of today's AI traffic this road asks for (RoadNetwork chain option; Traffic.build)
				density = if type(e.density) == "number" then e.density else 1,
				len = (pb - pa).Magnitude,
				laneSet = if RN.trafficLanes then RN.trafficLanes(e) else nil,
				-- (contract F3: RoadNetwork.Lanes) studs a lane, and the centre strip's half in lane widths; nil = the deck
				-- filled with its lanes (width / lanes), as before
				laneW = e.laneWidth,
				c0 = if e.laneWidth then (e.centre or 0) / 2 / e.laneWidth else nil,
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

-- How far a lane stops short of a node so the turn curve fits. A street meeting an express road
-- turns round there (it never joins the band): its lanes end earlier by the U-turn's bulge (the
-- curve's reach past them, turnCurve) + TurnBack, so the turn stays off the highway.
local function pullBack(g: any, node: string, e: any): number
	local links = {}
	local back = 0
	for _, l in g.tadj[node] or {} do
		table.insert(links, l)
		if XL and XL.TurnBack and l.edge.kind == XL.Kind and e.kind ~= XL.Kind and back == 0 then
			local outer = 1
			for _, idx in e.laneSet or {} do
				outer = max(outer, idx)
			end
			if not e.laneSet or #e.laneSet == 0 then
				outer = max(1, e.lanes // 2)
			end
			local chord = 2 * (outer - 0.5) * e.width / max(1, e.lanes) -- (a U-turn between the outer lanes)
			back = 0.75 * max(chord * 0.9, 10) + XL.TurnBack
		end
	end
	local deg = #links
	if deg >= 3 then
		local hw = 0
		for _, l in links do
			hw = max(hw, l.edge.width / 2)
		end
		return hw + TC.StopLineClear + back
	elseif deg == 2 then
		local other = if links[1].edge == e then links[2] else links[1]
		local p = g.nodes[node]
		local dIn = flat(p - g.nodes[if e.a == node then e.b else e.a])
		local dOut = flat(g.nodes[other.other] - p)
		local ang = math.acos(math.clamp(dIn:Dot(dOut), -1, 1))
		local hw = max(e.width, other.edge.width) / 2
		return math.clamp(hw * math.tan(min(ang, 2.6) / 2) + 1.5, 1, 60) + back
	end
	return 4
end

local function laneKey(e: any, fwd: boolean, idx: number): number
	return e.i * 64 + (if fwd then 32 else 0) + idx
end

-- Builds every directed traffic lane (deterministic order), each with the control at its end.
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
	local RN = g.RN
	-- slip roads (RoadNetwork.slipSides / slipCurves): a lane's pull-back at a node where it runs
	-- onto or off a slip road, and the curve a source lane drives to its successor. Keyed
	-- "edge index:node:lane idx:in|out" (in = the lane drives toward that node).
	local function spec(eRN: any, node: string, idx: number, inbound: boolean): string
		return tostring(eRN.index) .. ":" .. node .. ":" .. idx .. ":" .. (if inbound then "in" else "out")
	end
	local slipPull: { [string]: number } = {}
	local slipFrom: { [string]: any } = {}
	if RN.slipSides then
		for _, side in RN.slipSides() do
			for _, pr in side.lanes do
				slipPull[spec(side.inEdge, side.node, pr[1], true)] = side.exit
				slipPull[spec(side.edge, side.node, pr[2], false)] = side.reach
				slipPull[spec(side.edge, side.node, pr[2], true)] = side.reach
				slipPull[spec(side.outEdge, side.node, pr[1], false)] = side.merge
			end
		end
		for _, c in RN.slipCurves() do
			local fromIdx = if c.kind == "exit" then c.hw else c.st
			local toIdx = if c.kind == "exit" then c.st else c.hw
			slipFrom[spec(c.fromEdge, c.node, fromIdx, true)] = { curve = c, to = spec(c.toEdge, c.node, toIdx, false) }
		end
	end
	local keyBySpec: { [string]: number } = {}
	local lanes, byKey = {}, {}
	for _, e in g.edges do
		if e.traffic and e.len > 4 then
			local n = max(1, e.lanes // 2)
			local w = e.laneW or e.width / max(1, e.lanes)
			local c0 = e.c0 or 0 -- (contract F3: lanes from the centre strip's edge; 0 = as before, the same numbers)
			local set = e.laneSet
			if not set or #set == 0 then
				set = {}
				for i = 1, n do
					set[i] = i
				end
			end
			local pullA, pullB = pullBack(g, e.a, e), pullBack(g, e.b, e)
			local speed = max(TC.MinSpeed, e.speed * TC.SpeedFactor)
			-- { lane index (its key), lanes from the centre line to its middle }: one per traffic
			-- lane, or on an express road one band down the middle of them all (a second layer of
			-- tours that never leaves such roads), band = each lane's offset from that middle
			-- (studs, + = right of the driving direction)
			local rows, band = {}, nil
			if XL and e.kind == XL.Kind then
				local mid = 0
				for _, idx in set do
					mid += (c0 + idx - 0.5) / #set
				end
				band = {}
				for _, idx in set do
					table.insert(band, (c0 + idx - 0.5 - mid) * w)
				end
				rows[1] = { set[1], mid }
			else
				for _, idx in set do
					table.insert(rows, { idx, c0 + idx - 0.5 })
				end
			end
			for _, fwd in { true, false } do
				local from, to = if fwd then e.a else e.b, if fwd then e.b else e.a
				local ctl, sphase, soffset = nil, 0, 0
				if RN.approachControl then
					ctl = RN.approachControl(to, from)
					if ctl == "signal" then
						sphase, soffset = RN.signalPhase(to, from), RN.signalOffset(to) or 0
					end
				end
				for _, row in rows do
					local idx = row[1]
					local off = row[2] * w * (if fwd then 1 else -1)
					-- this lane's pull-backs at a and b (a slip road's own, else the junction's)
					local sA = spec(e.src, e.a, idx, not fwd)
					local sB = spec(e.src, e.b, idx, fwd)
					local pa, pb = slipPull[sA] or pullA, slipPull[sB] or pullB
					local sum = pa + pb
					if sum > e.len * 0.8 then
						pa, pb = pa * e.len * 0.8 / sum, pb * e.len * 0.8 / sum
					end
					local tA, tB = pa / e.len, 1 - pb / e.len
					local p0, u0 = lanePoint(g, e, if fwd then tA else tB, off)
					local p1, u1 = lanePoint(g, e, if fwd then tB else tA, off)
					keyBySpec[if fwd then spec(e.src, e.a, idx, false) else spec(e.src, e.b, idx, false)] = laneKey(e, fwd, idx)
					local lane = {
						endSpec = if fwd then sB else sA,
						key = laneKey(e, fwd, idx),
						edge = e,
						fwd = fwd,
						idx = idx,
						n = n,
						from = from,
						to = to,
						p0 = p0,
						p1 = p1,
						u0 = u0,
						u1 = u1,
						dir = (p1 - p0).Unit,
						speed = speed,
						len = (p1 - p0).Magnitude,
						express = band ~= nil,
						band = band,
						ctl = ctl,
						sigPhase = sphase,
						sigOffset = soffset,
					}
					table.insert(lanes, lane)
					byKey[lane.key] = lane
				end
			end
		end
	end
	-- a lane ending onto a slip road drives its curve to the lane it starts
	for _, lane in lanes do
		local sf = slipFrom[lane.endSpec]
		if sf and keyBySpec[sf.to] then
			lane.slip = { toKey = keyBySpec[sf.to], curve = sf.curve }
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
	local node = a.to
	local deg = #(g.tadj[node] or {})
	local uturn = b.edge == a.edge
	local dIn, dOut = flat(a.dir), flat(b.dir)
	local ang = math.atan2(dIn:Cross(dOut).Y, dIn:Dot(dOut)) -- < 0 = right turn
	local rule = g.hwj[node]
	if rule then
		-- a road meets a highway: right in / right out only. A street car may also turn round
		-- before it (the only way left where the highway's lanes are the express band, a layer of
		-- its own); a highway car only where the highway's traffic ends
		local ah, bh = a.edge.kind == "highway", b.edge.kind == "highway"
		local straight, right = abs(ang) < 0.6, ang < -0.6
		local ok
		if uturn then
			ok = not ah or rule == "terminus"
		elseif rule == "terminus" then
			ok = true
		elseif ah and bh then
			ok = straight or right or rule == "bend"
		elseif ah then
			ok = right or (rule == "bend" and straight)
		elseif bh then
			ok = right
		else
			ok = false
		end
		if not ok then
			return FORBID
		end
		if uturn then
			return if ah then 5 else 40 -- (a street car: only when no turn onto the highway is left)
		end
	elseif uturn then
		return if deg <= 1 then 0 else 60
	end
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

-- Pairs incoming with outgoing lanes at every node and returns the lane cycles (lane keys) and
-- how many pairings had to break the junction rules (0 when the network is consistent).
local function makeCycles(g: any, rng: Random): ({ { number } }, number)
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
	local forced = 0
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
				if cost[r][assign[r]] >= FORBID then
					forced += 1
				end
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
	return cycles, forced
end

-- Tours -------------------------------------------------------------------------------

-- Rotate a cycle so it starts with its longest lane.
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

-- The turn curve from lane a's end to lane b's start (cubic Bezier samples, end points
-- excluded) with each sample's speed cap; sign = a stop sign at a's end (a slow turn).
local function turnCurve(a: any, b: any, va: number, vb: number, sign: boolean): ({ Vector3 }, { Vector3 }, { number })
	local pts, ups, caps = {}, {}, {}
	local P0, P3 = a.p1, b.p0
	local d0, d3 = a.dir, b.dir
	local chord = (P3 - P0).Magnitude
	if chord <= 0.5 then
		return pts, ups, caps
	end
	local ang = math.acos(math.clamp(flat(d0):Dot(flat(d3)), -1, 1))
	local uturn = flat(d0):Dot(flat(d3)) < -0.7
	local h = if uturn then max(chord * 0.9, 10) else max(chord * 0.5, 2)
	local C1, C2 = P0 + d0 * h, P3 - d3 * h
	local samples = math.clamp(math.ceil(chord / 3), 2, 14)
	if uturn then
		samples = max(samples, 10)
	end
	local vMid = min(va, vb) * (1 - 0.55 * ang / math.pi)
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
		local endV = if s < 0.5 then va else vb
		local w = abs(2 * s - 1)
		local cap = vMid + (endV - vMid) * w * w
		if sign then
			cap = min(cap, ST.SignTurnSpeed)
		end
		table.insert(pts, p)
		table.insert(ups, up)
		table.insert(caps, cap)
	end
	return pts, ups, caps
end

-- The same for a slip road (RoadNetwork.slipCurves): its own curve's points between the two
-- lanes, each capped by the curve's own tightness there (radius through it and its neighbours).
local function slipSamples(a: any, b: any, va: number, vb: number, curve: any): ({ Vector3 }, { Vector3 }, { number })
	local pts, ups, caps = {}, {}, {}
	local cp = curve.pts
	local n = #cp
	for j = 2, n - 1 do
		local s = (j - 1) / (n - 1)
		local d1, d2 = cp[j] - cp[j - 1], cp[j + 1] - cp[j]
		local f1, f2 = V3(d1.X, 0, d1.Z), V3(d2.X, 0, d2.Z)
		local l1, l2 = f1.Magnitude, f2.Magnitude
		local cap = if s < 0.5 then va else vb
		if l1 > 1e-3 and l2 > 1e-3 then
			local bend = math.acos(math.clamp((f1 / l1):Dot(f2 / l2), -1, 1))
			if bend > 1e-3 then
				cap = min(cap, max(TC.MinSpeed, sqrt(TC.TurnAccel * (l1 + l2) / (2 * bend))))
			end
		end
		table.insert(pts, cp[j])
		table.insert(ups, a.u1:Lerp(b.u0, s).Unit)
		table.insert(caps, cap)
	end
	return pts, ups, caps
end

-- A slowed (or sped-up) lane middle: the share of the change at its six vertices.
local DIP_W = { 0, 0.55, 1, 1, 0.55, 0 }

local function dipExtra(lens: { number }, v: number, depth: number): number
	local t = 0
	for j = 1, 5 do
		local v0, v1 = v * (1 - depth * DIP_W[j]), v * (1 - depth * DIP_W[j + 1])
		t += 2 * lens[j] / (v0 + v1) - lens[j] / v
	end
	return t
end

-- The dip depth that adds `extra` seconds (negative: a speed-up) to a lane middle.
local function dipDepth(lens: { number }, v: number, extra: number): number
	local lo, hi = -(TC.FastFactor - 1), 1 - TC.SlowFactor
	if extra >= dipExtra(lens, v, hi) then
		return hi
	elseif extra <= dipExtra(lens, v, lo) then
		return lo
	end
	for _ = 1, 60 do
		local mid = (lo + hi) / 2
		if dipExtra(lens, v, mid) < extra then
			lo = mid
		else
			hi = mid
		end
	end
	return (lo + hi) / 2
end

-- Geometry of one closed tour, the same for every timing: the polyline (lanes, the turn curves,
-- the stop line and its wait vertex at every controlled lane end, extra vertices where cars
-- brake and pull away, six vertices over each lane's middle for slowing it), every vertex's
-- speed cap and the turn records. Vertex N + 1 repeats vertex 1.
local function buildGeom(g: any, keys: { number }): any
	local _, byKey = buildLanes(g)
	local E = TC.ConflictExtend
	local m = #keys
	local L = table.create(m)
	for k = 1, m do
		L[k] = byKey[keys[k]]
	end
	local function lineOf(a: any): number
		return if a.ctl then max(1, a.len - ST.Back) else a.len
	end
	-- 1. lane speeds: braking for a controlled line, and pulling away from the one before, fit
	-- inside the lane (clear of its turn records), so the timings of the stretch between two
	-- controlled turns never reach past them
	local spd = table.create(m)
	for k = 1, m do
		local a = L[k]
		local prev = L[(k - 2) % m + 1]
		local s = a.speed
		if a.ctl then
			s = min(s, sqrt(2 * ST.Decel * max(1, lineOf(a) - E)))
		end
		if prev.ctl then
			s = min(s, sqrt(2 * min(ST.Accel, ST.SignAccel) * max(1, a.len - E + ST.Back)))
		end
		spd[k] = max(TC.MinSpeed * 0.5, s)
	end
	-- 2. the turn curves
	local turns = table.create(m)
	for k = 1, m do
		local a, b = L[k], L[k % m + 1]
		local pts, ups, caps
		if a.slip and a.slip.toKey == b.key then
			pts, ups, caps = slipSamples(a, b, spd[k], spd[k % m + 1], a.slip.curve)
		else
			pts, ups, caps = turnCurve(a, b, spd[k], spd[k % m + 1], a.ctl == "stop")
		end
		local len, prevP = 0, a.p1
		for _, p in pts do
			len += (p - prevP).Magnitude
			prevP = p
		end
		len += (b.p0 - prevP).Magnitude
		turns[k] = { pts = pts, ups = ups, caps = caps, len = len }
	end
	-- 3. vertices
	local px, py, pz, ux, uy, uz, cap, acc = {}, {}, {}, {}, {}, {}, {}, {}
	local trans, lanesInfo = {}, {}
	local laneLen, kindLen = 0, { road = 0, highway = 0, dirt = 0 }
	local function push(p: Vector3, u: Vector3, v: number, ar: number): number
		local n = #px + 1
		px[n], py[n], pz[n] = p.X, p.Y, p.Z
		ux[n], uy[n], uz[n] = u.X, u.Y, u.Z
		cap[n], acc[n] = v, ar
		return n
	end
	for k = 1, m do
		local a = L[k]
		local kp = (k - 2) % m + 1
		local prev = L[kp]
		local s = spd[k]
		local lineS = lineOf(a)
		-- lane studs where pulling away from the previous line ends / braking for this one starts
		-- (no credit for the turn: its curve and a stop sign's slow turn can cap the speed again)
		local za = if prev.ctl then s * s / (2 * ST.Accel) + 4 else 0
		local zb = if a.ctl then s * s / (2 * ST.Decel) + 4 else 0
		local marks: { { number } } = { { 0, 0 } } -- { lane studs, middle vertex number (0 = none) }
		local x = 4
		while x < min(za, lineS - 1) do
			table.insert(marks, { x, 0 })
			x += 4
		end
		local midA, midB = E + za, lineS - E - zb
		local hasMid = midB - midA > 10
		if hasMid then
			for j = 0, 5 do
				table.insert(marks, { midA + (midB - midA) * j / 5, j + 1 })
			end
		end
		if a.ctl then
			x = max(1, lineS - zb)
			while x < lineS - 0.5 do
				table.insert(marks, { x, 0 })
				x += 4
			end
		end
		table.sort(marks, function(p, q)
			return p[1] < q[1]
		end)
		local clean = {}
		for _, mk in marks do
			local last = clean[#clean]
			if mk[1] >= 0 and mk[1] < lineS - 0.3 then
				if last and mk[1] - last[1] < 0.4 then
					if mk[2] > 0 and last[2] == 0 then
						clean[#clean] = mk -- a middle vertex wins
					end
				else
					table.insert(clean, mk)
				end
			end
		end
		local info: any = { first = 0, len = a.len, speed = s, slowCap = 0, fastCap = 0 }
		local mids = {}
		for ci, mk in clean do
			local f = mk[1] / a.len
			local idx = push(a.p0:Lerp(a.p1, f), a.u0:Lerp(a.u1, f).Unit, s, ST.Accel)
			if ci == 1 then
				info.first = idx
			end
			if mk[2] > 0 then
				mids[mk[2]] = idx
			end
		end
		if hasMid and #mids == 6 then
			info.mid = mids
		end
		local lineIdx, depIdx = nil, nil
		if a.ctl then
			local f = lineS / a.len
			local p, u = a.p0:Lerp(a.p1, f), a.u0:Lerp(a.u1, f).Unit
			lineIdx = push(p, u, s, ST.Accel)
			depIdx = push(p, u, s, ST.Accel)
		end
		local turnAcc = if a.ctl == "stop" then ST.SignAccel else ST.Accel
		local firstIdx
		if not a.ctl or lineS < a.len - 0.3 then
			firstIdx = push(a.p1, a.u1, s, turnAcc)
		else
			firstIdx = depIdx
		end
		local tc = turns[k]
		for j, p in tc.pts do
			push(p, tc.ups[j], tc.caps[j], turnAcc)
		end
		info.endIdx = lineIdx or firstIdx -- where a pull-away from the previous line must end
		laneLen += a.len
		kindLen[a.edge.kind] = (kindLen[a.edge.kind] or 0) + a.len
		lanesInfo[k] = info
		trans[k] = {
			node = a.to,
			lane = k,
			inLane = a, -- (the lanes it joins: debug reports)
			outLane = L[k % m + 1],
			first = firstIdx,
			line = lineIdx,
			dep = depIdx,
			ref = depIdx or firstIdx, -- the moment the scheduler places: leaving the line / the turn's start
			last = #px + 1,
			ctl = a.ctl,
			phase = a.sigPhase,
			offset = a.sigOffset,
		}
	end
	-- close the loop
	push(V3(px[1], py[1], pz[1]), V3(ux[1], uy[1], uz[1]), cap[1], acc[1])
	local nV = #px
	local N = nV - 1
	local cs, seg = { 0 }, {}
	for i = 2, nV do
		local d = sqrt((px[i] - px[i - 1]) ^ 2 + (py[i] - py[i - 1]) ^ 2 + (pz[i] - pz[i - 1]) ^ 2)
		seg[i - 1] = d
		cs[i] = cs[i - 1] + d
	end
	-- the middle vertices' piece lengths and how much each lane can be slowed / sped up
	for _, info in lanesInfo do
		if info.mid then
			local lens = {}
			for j = 1, 5 do
				lens[j] = cs[info.mid[j + 1]] - cs[info.mid[j]]
			end
			info.midLens = lens
			info.slowCap = dipExtra(lens, info.speed, 1 - TC.SlowFactor)
			info.fastCap = dipExtra(lens, info.speed, -(TC.FastFactor - 1))
		end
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
			t = if d2.Magnitude > 1e-4 then d2 elseif d1.Magnitude > 1e-4 then d1 else V3(0, 0, -1)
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
		m = m,
		N = N,
		nV = nV,
		px = px,
		py = py,
		pz = pz,
		ux = ux,
		uy = uy,
		uz = uz,
		tx = tx,
		ty = ty,
		tz = tz,
		cap = cap,
		acc = acc,
		cs = cs,
		seg = seg,
		L = cs[nV],
		trans = trans,
		lanes = lanesInfo,
		lo = lo,
		hi = hi,
		laneLen = laneLen,
		kindLen = kindLen,
	}
end

-- A tour's timing for one set of decisions: dec.stop[k] = seconds waited at lane k's line (a
-- light: only when listed; a stop sign: always, at least SignWait), dec.slow[k] = seconds added
-- to lane k's middle (negative: a speed-up). Returns vertex speeds and cumulative times.
local function buildProfile(G: any, dec: any): ({ number }, { number })
	local N = G.N
	local v = table.clone(G.cap)
	for k, extra in dec.slow or {} do
		local info = G.lanes[k]
		if info and info.mid and extra ~= 0 then
			local depth = dipDepth(info.midLens, info.speed, extra)
			for j = 1, 6 do
				v[info.mid[j]] = info.speed * (1 - depth * DIP_W[j])
			end
		end
	end
	local waits = {}
	local stopped = {}
	for k, tr in G.trans do
		if tr.ctl then
			local w = dec.stop and dec.stop[k]
			if tr.ctl == "stop" then
				w = w or ST.SignWait
			end
			if w then
				v[tr.line], v[tr.dep] = 0, 0
				waits[tr.dep] = w
				table.insert(stopped, k)
			end
		end
	end
	-- pull away from every stopped line (forward) ...
	local m = G.m
	for _, k in stopped do
		local tr = G.trans[k]
		local i = tr.dep
		local stopAt = G.lanes[k % m + 1].endIdx
		while i ~= stopAt do
			local j = i % N + 1
			local lim = sqrt(v[i] * v[i] + 2 * G.acc[j] * G.seg[i])
			if v[j] <= lim then
				break
			end
			v[j] = lim
			i = j
		end
	end
	-- ... then brake into it (backward)
	for _, k in stopped do
		local tr = G.trans[k]
		local i = tr.line
		local stopAt = G.lanes[k].first
		while i ~= stopAt do
			local j = (i - 2) % N + 1
			local lim = sqrt(v[i] * v[i] + 2 * ST.Decel * G.seg[j])
			if v[j] <= lim then
				break
			end
			v[j] = lim
			i = j
		end
	end
	v[N + 1] = v[1]
	local ct = { 0 }
	for i = 1, N do
		local d = G.seg[i]
		ct[i + 1] = ct[i] + (if d < 1e-6 then (waits[i + 1] or 0) else 2 * d / max(v[i] + v[i + 1], 1e-6))
	end
	return v, ct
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

-- The same on arc length, for a follower's place (Gap studs behind the drive it repeats).
local function arcIndexAt(car: any, cs: { number }, s: number, n: number): number
	local i = car.jx
	if i then
		if cs[i] <= s and s < cs[i + 1] then
			return i
		end
		local j = i + 1
		if j < n and cs[j] <= s and s < cs[j + 1] then
			car.jx = j
			return j
		end
	end
	i = search(cs, s, n)
	car.jx = i
	return i
end

-- Position and (unwrapped) time at arc s of a tour's timing (v, ct).
local function atArc(G: any, v: { number }, ct: { number }, s: number): (Vector3, number)
	local Lt = G.L
	local T = ct[G.N + 1]
	local base = floor(s / Lt)
	local sw = s - base * Lt
	local i = search(G.cs, sw, G.nV)
	local d = G.seg[i]
	local p0 = V3(G.px[i], G.py[i], G.pz[i])
	if d < 1e-6 then
		return p0, ct[i + 1] + base * T
	end
	local x = sw - G.cs[i]
	local p = p0:Lerp(V3(G.px[i + 1], G.py[i + 1], G.pz[i + 1]), x / d)
	local v0, v1 = v[i], v[i + 1]
	local Dt = ct[i + 1] - ct[i]
	local dt
	if abs(v1 - v0) < 1e-9 then
		dt = x / max(v0, 1e-6)
	else
		local a = (v1 - v0) / Dt
		dt = (-v0 + sqrt(max(0, v0 * v0 + 2 * a * x))) / a
	end
	return p, ct[i] + math.clamp(dt, 0, Dt) + base * T
end

-- Plan building (server) --------------------------------------------------------------

-- Conflict zones between turn paths (each extended by ConflictExtend studs of lane on both
-- sides). Times are relative to each turn's reference (leaving its line, or the turn's start)
-- and cover the whole group: a follower passes a point when its leader passed Gap studs
-- further on, Lag s later. A turn at a light has two timings (1 = drives through, 2 = stopped at
-- the line); a turn at a stop sign is always stopped. A stopped car may stand in another path
-- for as long as it waits, so a stopped timing whose approach meets another path is BLOCKED.
-- Returns records { tour, k, conflicts = { {other, w = { [ownTiming] = { [otherTiming] =
-- {a1, a2, b1, b2} | BLOCKED } } } } }.
local function findConflicts(tours: { any }): ({ any }, number)
	local E = TC.ConflictExtend
	local step = 2
	local thr = TC.ConflictGap
	local maxLen = 0
	for _, md in Traffic.Models do
		maxLen = max(maxLen, md.length)
	end
	local pad = maxLen / 2 + TC.ConflictMargin
	local recs = {}
	for ti, tour in tours do
		local G = tour.geom
		-- (a band tour: its clusters' length instead of a group's)
		local gapK, lagK = tour.K * PL.Gap + (tour.extent or 0), tour.K * PL.Lag
		for k, tr in G.trans do
			breathe()
			local vars = { { v = tour.rawV, ct = tour.rawCt, stopped = tr.ctl == "stop" } }
			if tr.ctl == "signal" then
				local sv, sct = buildProfile(G, { stop = { [k] = 0 } })
				vars[2] = { v = sv, ct = sct, stopped = true }
			end
			local sRef = G.cs[tr.ref]
			local sLine = G.cs[tr.line or tr.ref]
			local s0, s1 = sRef - E, G.cs[tr.last] + E
			local rec = { tour = ti, k = k, pts = {}, arcs = {}, appr = {}, t = {}, te = {}, stopped = {}, nv = #vars, conflicts = {}, spread = tour.spread or 0 }
			local tRef = {}
			rec.tail = {}
			for vi, var in vars do
				rec.t[vi], rec.te[vi] = {}, {}
				rec.stopped[vi] = var.stopped
				tRef[vi] = var.ct[tr.ref]
				-- the group's last car leaves the line when its leader is K x Gap past it, K x Lag later
				local _, tGap = atArc(G, var.v, var.ct, G.cs[tr.ref] + gapK)
				rec.tail[vi] = lagK + (tGap - tRef[vi])
			end
			local lo, hi = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
			local s = s0
			while s <= s1 + 1e-6 do
				local p = atArc(G, tour.rawV, tour.rawCt, s)
				table.insert(rec.pts, p)
				table.insert(rec.arcs, s)
				table.insert(rec.appr, s < sLine - 0.5)
				for vi, var in vars do
					local _, t = atArc(G, var.v, var.ct, s)
					local _, te = atArc(G, var.v, var.ct, s + gapK)
					table.insert(rec.t[vi], t - tRef[vi])
					table.insert(rec.te[vi], te - tRef[vi] + lagK)
				end
				lo, hi = lo:Min(p), hi:Max(p)
				s += step
			end
			-- (a band tour's cars drive up to `spread` studs either side of its path)
			rec.lo = lo - V3(thr + rec.spread, 8, thr + rec.spread)
			rec.hi = hi + V3(thr + rec.spread, 8, thr + rec.spread)
			table.insert(recs, rec)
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
	local function speedAt(R: any, vi: number, idx: number): number
		local n = #R.pts
		local i2 = math.clamp(idx, 1, n - 1)
		local dt = R.t[vi][i2 + 1] - R.t[vi][i2]
		return max(TC.MinSpeed, if dt > 0 then step / dt else TC.MinSpeed)
	end
	local done: { [number]: boolean } = {}
	local count = 0
	for _, list in cells do
		for x = 1, #list do
			for y = x + 1, #list do
				local i, j = list[x], list[y]
				local key = min(i, j) * 100000 + max(i, j)
				if not done[key] then
					done[key] = true
					breathe()
					local A, B = recs[i], recs[j]
					if A.lo.X <= B.hi.X and B.lo.X <= A.hi.X and A.lo.Z <= B.hi.Z and B.lo.Z <= A.hi.Z and A.lo.Y <= B.hi.Y and B.lo.Y <= A.hi.Y then
						local same = A.tour == B.tour
						local thr2 = (thr + A.spread + B.spread) ^ 2
						local Ls = tours[A.tour].geom.L
						local acc: { [number]: { [number]: { any } } } = {}
						for ia, pa in A.pts do
							for ib, pb in B.pts do
								local dx, dz = pa.X - pb.X, pa.Z - pb.Z
								local near = dx * dx + dz * dz < thr2 and abs(pa.Y - pb.Y) < 6
								if near and same then
									local ds = abs(A.arcs[ia] - B.arcs[ib]) % Ls
									near = min(ds, Ls - ds) > TC.SelfArcGap
								end
								if near then
									for va = 1, A.nv do
										local row = acc[va]
										if not row then
											row = {}
											acc[va] = row
										end
										for vb = 1, B.nv do
											local w = row[vb]
											if not w then
												w = { math.huge, -math.huge, math.huge, -math.huge, 1, 1, false }
												row[vb] = w
											end
											if (A.stopped[va] and A.appr[ia]) or (B.stopped[vb] and B.appr[ib]) then
												w[7] = true
											else
												local ta, tb = A.t[va][ia], B.t[vb][ib]
												if ta < w[1] then
													w[1], w[5] = ta, ia
												end
												if A.te[va][ia] > w[2] then
													w[2] = A.te[va][ia]
												end
												if tb < w[3] then
													w[3], w[6] = tb, ib
												end
												if B.te[vb][ib] > w[4] then
													w[4] = B.te[vb][ib]
												end
											end
										end
									end
								end
							end
						end
						if next(acc) then
							local cA, cB = { other = j, w = {} }, { other = i, w = {} }
							for va, row in acc do
								for vb, w in row do
									local entry: any = nil
									if w[7] then
										entry = BLOCKED
									elseif w[2] >= w[1] then
										local sa, sb = speedAt(A, va, w[5]), speedAt(B, vb, w[6])
										entry = { w[1] - pad / sa, w[2] + pad / sa, w[3] - pad / sb, w[4] + pad / sb }
									end
									if entry then
										cA.w[va] = cA.w[va] or {}
										cA.w[va][vb] = entry
										cB.w[vb] = cB.w[vb] or {}
										cB.w[vb][va] = if entry == BLOCKED then BLOCKED else { entry[3], entry[4], entry[1], entry[2] }
									end
								end
							end
							table.insert(A.conflicts, cA)
							table.insert(B.conflicts, cB)
							count += 1
						end
					end
				end
			end
		end
	end
	for _, r in recs do
		r.pts, r.arcs, r.appr, r.t, r.te = nil, nil, nil, nil, nil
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
	while d <= limit and guard < 400 do
		guard += 1
		local x = (g + d) % H
		local pushTo = nil
		for _, iv in intervals do
			-- interval (lo, hi) mod H
			local width = iv[2] - iv[1]
			if width >= H then
				return nil
			end
			local rel = (x - iv[1]) % H
			if rel > 0 and rel < width then
				local need = width - rel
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

-- When a light lets a car cross its line (as forbidden phases mod the cycle): timing 1 drives
-- through in green, timing 2 leaves the line React s after green starts; the group's last car
-- (tail s after the leader: the record's own profile, findConflicts) must cross before amber is
-- AmberGrace s old.
local TAIL_MARGIN = 0.1
local function signalForbid(tr: any, timing: number, tail: number): { number }
	local G0 = (tr.phase * HALF - tr.offset) % CYCLE
	local open = if timing == 1 then G0 else G0 + ST.React
	local close = G0 + SG.Green + ST.AmberGrace - tail - TAIL_MARGIN
	if close <= open then
		return { -1, CYCLE * 4 } -- never
	end
	return { close, open + CYCLE }
end

-- Sequential scheduler: places tours one by one (longest first). A tour's boundaries are its
-- controlled turns (lights, stop signs) and its conflicting turns; walking them in order it
-- picks each one's moment so it avoids every turn already placed: a light is crossed in green
-- (slowing an earlier lane middle if that's enough) or the car stops at the line until it is
-- free; a stop sign waits for a gap; a free turn slows earlier lane middles. The loop closes on
-- the first boundary's wait (or slack) so the tour lasts a whole number of slots.
-- Returns per-tour { o, n, slow, stop } or nil when a tour does not fit (left empty).
local function schedule(tours: { any }, recs: { any }, rng: Random): ({ any }, number, number)
	local margin = TC.ConflictTimeMargin
	local recIndex: { [number]: { [number]: number } } = {}
	for ri, r in recs do
		recIndex[r.tour] = recIndex[r.tour] or {}
		recIndex[r.tour][r.k] = ri
	end
	local phase: { [number]: number } = {} -- placed record -> global phase (mod its tour's h) of its reference
	local timing: { [number]: number } = {} -- placed record -> 1 drives through / 2 stopped at its line
	local mismatches = 0

	-- (debug: which placed turn made the last forbidden() call return nil, for the fail reasons)
	local lastBlock = ""
	local function describe(tr: any): string
		local a, b = tr.inLane, tr.outLane
		if not a or not b then
			return tostring(tr.node)
		end
		local slip = a.slip and a.slip.toKey == b.key
		return string.format("%s>%s>%s %s%d->%s%d%s%s", a.from, a.to, if b.to == a.to then b.from else b.to, a.edge.kind:sub(1, 1), a.idx,
			b.edge.kind:sub(1, 1), b.idx, if slip then " slip" else "", if a.ctl then " " .. a.ctl else "")
	end
	local function blocker(other: number, why: string, ri: number?): string
		local R = recs[other]
		local tr = tours[R.tour].geom.trans[R.k]
		local own = if ri then describe(tours[recs[ri].tour].geom.trans[recs[ri].k]) .. " vs " else ""
		return string.format(" by tour %d at %s (%s%s, %s)", R.tour, tostring(tr.node), own, describe(tr), why)
	end

	local function forbidden(ri: number, t: number, own: { [number]: number }, ownT: { [number]: number }, hA: number): { { number } }?
		local list = {}
		for _, c in recs[ri].conflicts do
			local gB = own[c.other] or phase[c.other]
			if gB then
				local tB = ownT[c.other] or timing[c.other] or 1
				local row = c.w[t]
				local w = row and row[tB]
				if w == BLOCKED then
					lastBlock = blocker(c.other, "blocked", ri)
					return nil
				end
				if w then
					local hB = tours[recs[c.other].tour].h
					local hAB = min(hA, hB) -- (both divide the cycle)
					local lo = gB + w[3] - w[2] - margin
					local hi = gB + w[4] - w[1] + margin
					if hi - lo >= hAB then
						lastBlock = blocker(c.other, string.format("%.1f s of %.1f", hi - lo, hAB), ri)
						return nil
					end
					for r = 0, max(1, floor(hA / hAB + 0.5)) - 1 do
						table.insert(list, { lo + r * hAB, hi + r * hAB })
					end
				end
			end
		end
		return list
	end

	-- a tour with no boundaries: pad it to whole slots anywhere
	local function closeFree(tour: any): any
		local G = tour.geom
		local h = tour.h
		local Traw = tour.rawCt[G.N + 1]
		local slowCap, fastCap = 0, 0
		for _, info in G.lanes do
			slowCap += info.slowCap
			fastCap += info.fastCap
		end
		local n = max(1, floor(Traw / h + 0.5))
		local need = n * h - Traw
		if need > slowCap or need < fastCap then
			n = if need > 0 then n - 1 else n + 1
			need = n * h - Traw
			if n < 1 or need > slowCap or need < fastCap then
				return nil
			end
		end
		local slow = {}
		local total = if need >= 0 then slowCap else fastCap
		if abs(need) > 1e-9 and total ~= 0 then
			for k, info in G.lanes do
				local c = if need >= 0 then info.slowCap else info.fastCap
				if c ~= 0 then
					slow[k] = need * c / total
				end
			end
		end
		return { o = rng:NextNumber() * h, n = n, slow = slow, stop = {} }
	end

	-- seconds a stopped car would stand at its line while its light is already green (a car
	-- waiting for a gap: the scheduler keeps the attempt with the least of it)
	local function greenWait(tr: any, depart: number, wait: number): number
		local G0 = (tr.phase * HALF - tr.offset) % CYCLE
		local a, b = depart - wait, depart - ST.React - 0.3
		local total = 0
		local c = floor((a - G0) / CYCLE) - 1
		while G0 + c * CYCLE < b do
			local g0, g1 = G0 + c * CYCLE, G0 + c * CYCLE + SG.Green
			total += max(0, min(b, g1) - max(a, g0))
			c += 1
		end
		return total
	end

	local function placeTour(tour: any, ti: number, B0: { number }, why: { [string]: number }): any
		local G = tour.geom
		local h, K, m = tour.h, tour.K, G.m
		local trans = G.trans
		local nb = #B0
		local function fail(reason: string)
			why[reason] = (why[reason] or 0) + 1
		end
		-- candidates for the first boundary: a light (the tour stops there and any arrival in red
		-- closes the loop), then a stop sign (its wait), then the boundaries after the stretches
		-- with the most slack
		local function segSlack(i: number): number
			local ka, kb = B0[i], B0[i % nb + 1]
			local k, total = ka % m + 1, 0
			while true do
				total += G.lanes[k].slowCap - G.lanes[k].fastCap
				if k == kb then
					break
				end
				k = k % m + 1
			end
			return total
		end
		local cands = {}
		for i, k in B0 do
			local ctl = trans[k].ctl
			local score = if ctl == "signal" then 1e6 elseif ctl == "stop" then 1e5 else 0
			table.insert(cands, { i = i, score = score + segSlack((i - 2) % nb + 1) })
		end
		table.sort(cands, function(x, y)
			return x.score > y.score
		end)
		for ci = 1, min(3, #cands) do
			local start = cands[ci].i
			local B = table.create(nb)
			for j = 0, nb - 1 do
				B[j + 1] = B0[(start - 1 + j) % nb + 1]
			end
			-- lanes of stretch i (after boundary B[i]'s turn up to the lane ending at B[i+1])
			local segLanes = {}
			for i = 1, nb do
				local ka, kb = B[i], B[i % nb + 1]
				local list, k = {}, ka % m + 1
				while true do
					table.insert(list, k)
					if k == kb then
						break
					end
					k = k % m + 1
				end
				segLanes[i] = list
			end
			-- stretch i's motion time from leaving B[i] to reaching B[i+1] (its line or turn
			-- start), for each timing of the two ends; lane middles not slowed, waits not counted
			local Mc = {}
			local function M(i: number, ta: number, tb: number): number
				local key = (i * 2 + ta - 1) * 2 + tb - 1
				local c = Mc[key]
				if c then
					return c
				end
				local ka, kb = B[i], B[i % nb + 1]
				local dec = { stop = {} }
				if trans[ka].ctl == "signal" and ta == 2 then
					dec.stop[ka] = 0
				end
				if trans[kb].ctl == "signal" and tb == 2 then
					dec.stop[kb] = 0
				end
				local _, ct = buildProfile(G, dec)
				local from, to = trans[ka].ref, trans[kb].line or trans[kb].ref
				local t
				if nb == 1 then
					t = ct[G.N + 1] - (ct[from] - ct[to]) -- the whole loop, minus its own wait
				else
					t = ct[to] - ct[from]
					if t < 0 then
						t += ct[G.N + 1] -- (the stretch runs past vertex 1)
					end
				end
				Mc[key] = t
				return t
			end
			local function room(i: number, used: { [number]: number }): number
				local r = 0
				for _, k in segLanes[i] do
					r += max(0, G.lanes[k].slowCap - (used[k] or 0))
				end
				return r
			end
			local function spend(i: number, d: number, used: { [number]: number }, slow: { [number]: number })
				local lanes = segLanes[i]
				for j = #lanes, 1, -1 do
					if d <= 1e-9 then
						break
					end
					local k = lanes[j]
					local use = min(d, max(0, G.lanes[k].slowCap - (used[k] or 0)))
					if use > 0 then
						used[k] = (used[k] or 0) + use
						slow[k] = (slow[k] or 0) + use
						d -= use
					end
				end
			end
			local k1 = B[1]
			local tr1 = trans[k1]
			local ri1 = recIndex[ti][k1]
			local best: any = nil
			for _ = 1, TC.PhaseTries do
				breathe()
				local own, ownT = {}, {}
				local used, slow, stops = {}, {}, {}
				local phi, tim = {}, {}
				local ok = true
				-- the first boundary
				if tr1.ctl == "signal" then
					local G0 = (tr1.phase * HALF - tr1.offset) % CYCLE
					local base = G0 + ST.React + rng:NextNumber() * 1.5
					local f = forbidden(ri1, 2, own, ownT, h)
					local d = nil
					if f then
						table.insert(f, signalForbid(tr1, 2, recs[ri1].tail[2]))
						d = firstFree(f, base, h, h)
					end
					if d then
						phi[1], tim[1] = base + d, 2
					else
						ok = false
						fail(if f then "first light: no free green" else "first light: blocked" .. lastBlock)
					end
				else
					local f = forbidden(ri1, 1, own, ownT, h)
					local base = rng:NextNumber() * h
					local d = if f then firstFree(f, base, h, h) else nil
					if d then
						phi[1], tim[1] = base + d, 1
					else
						ok = false
						fail(if f then "first: no free moment" else "first: blocked" .. lastBlock)
					end
				end
				if ok then
					own[ri1], ownT[ri1] = phi[1] % h, tim[1]
				end
				-- the rest, in order
				for i = 2, nb do
					if not ok then
						break
					end
					local k = B[i]
					local tr = trans[k]
					local ri = recIndex[ti][k]
					local tp = tim[i - 1]
					local placed = false
					if tr.ctl == "signal" then
						-- drive through in green (slowing earlier lane middles if that's enough) ...
						local arr = phi[i - 1] + M(i - 1, tp, 1)
						local f = forbidden(ri, 1, own, ownT, h)
						if f then
							table.insert(f, signalForbid(tr, 1, recs[ri].tail[1]))
							local d = firstFree(f, arr, h, room(i - 1, used))
							if d then
								spend(i - 1, d, used, slow)
								phi[i], tim[i], placed = arr + d, 1, true
							end
						end
						-- ... else stop at the line and leave when it is green and free
						if not placed then
							local arrS = phi[i - 1] + M(i - 1, tp, 2)
							local fs = forbidden(ri, 2, own, ownT, h)
							if fs then
								table.insert(fs, signalForbid(tr, 2, recs[ri].tail[2]))
								local d = firstFree(fs, arrS, h, max(0, min(h, tour.maxWait)))
								if d then
									stops[k] = d
									phi[i], tim[i], placed = arrS + d, 2, true
								end
							end
						end
					elseif tr.ctl == "stop" then
						-- a full stop, then a gap
						local arrS = phi[i - 1] + M(i - 1, tp, 1) + ST.SignWait
						local fs = forbidden(ri, 1, own, ownT, h)
						if fs then
							local d = firstFree(fs, arrS, h, max(0, min(ST.SignMaxWait, tour.maxWait - ST.SignWait)))
							if d then
								stops[k] = ST.SignWait + d
								phi[i], tim[i], placed = arrS + d, 1, true
							end
						end
					else
						local arr = phi[i - 1] + M(i - 1, tp, 1)
						local f = forbidden(ri, 1, own, ownT, h)
						if f then
							local d = firstFree(f, arr, h, room(i - 1, used))
							if d then
								spend(i - 1, d, used, slow)
								phi[i], tim[i], placed = arr + d, 1, true
							end
						end
					end
					if placed then
						own[ri], ownT[ri] = phi[i] % h, tim[i]
					else
						ok = false
						local blocked = forbidden(ri, 1, own, ownT, h) == nil
						fail(string.format("%s at %s%s", tr.ctl or "turn", tr.node, if blocked then " (blocked)" .. lastBlock else ""))
					end
				end
				-- close the loop on the first boundary: shift the arrival there by d (> 0 slows the
				-- wrap stretch's lane middles, < 0 speeds them up) so its wait / moment fits
				if ok then
					local arr = phi[nb] + M(nb, tim[nb], tim[1])
					local r = room(nb, used)
					local fr = 0 -- (negative: how much sooner the wrap stretch can be driven)
					for _, k in segLanes[nb] do
						fr += G.lanes[k].fastCap
					end
					local cands = {}
					if tr1.ctl == "signal" then
						-- arrive any time it isn't green any more (or right at green's start), then wait
						-- for phi[1]: never in (phi1, phi1 + bad) (still green after the planned start),
						-- and never more than maxWait before it
						local G0 = (tr1.phase * HALF - tr1.offset) % CYCLE
						local rel = (phi[1] - G0) % CYCLE
						local bad = max(SG.Green - rel, CYCLE - tour.maxWait)
						local x = (arr - phi[1]) % CYCLE
						if x <= 1e-9 or x >= bad then
							table.insert(cands, 0)
						else
							table.insert(cands, bad - x + 1e-3) -- later: once its green is over
							table.insert(cands, -x) -- sooner: by the planned start
						end
					elseif tr1.ctl == "stop" then
						local SW = ST.SignWait
						local maxW = max(0, min(ST.SignMaxWait, h - SW - 0.05, tour.maxWait - SW))
						local w0 = (phi[1] - arr) % h
						if w0 >= SW - 1e-9 and w0 <= SW + maxW then
							table.insert(cands, 0)
						else
							table.insert(cands, (w0 - SW - maxW) % h) -- later: the wait shrinks to SW + maxW
							table.insert(cands, (w0 - SW) % h - h) -- sooner: the wait grows to SW
						end
					else
						local d = (phi[1] - arr) % h
						table.insert(cands, d)
						table.insert(cands, d - h)
					end
					local pick = nil
					for _, d in cands do
						if (d >= 0 and d <= r + 1e-9) or (d < 0 and d >= fr - 1e-9) then
							if pick == nil or abs(d) < abs(pick) then
								pick = d
							end
						end
					end
					if pick == nil then
						ok = false
						fail(string.format("closing at %s (%s)", tr1.node, tr1.ctl or "turn"))
					else
						if pick > 0 then
							spend(nb, pick, used, slow)
						elseif pick < 0 then
							for _, k in segLanes[nb] do
								local c = G.lanes[k].fastCap
								if c < 0 then
									slow[k] = (slow[k] or 0) + pick * c / fr
								end
							end
						end
						if tr1.ctl then
							local w = (phi[1] - (arr + pick)) % h
							if tr1.ctl == "stop" and w < ST.SignWait - 1e-6 then
								w += h
							end
							stops[k1] = w
						end
					end
				end
				if ok then
					-- build it and check every boundary lands on its moment
					local dec = { stop = stops, slow = slow }
					local _, ct = buildProfile(G, dec)
					local T = ct[G.N + 1]
					local n = max(1, floor(T / h + 0.5))
					local o = (ct[trans[k1].ref] - phi[1]) % h
					local good = abs(T - n * h) < 0.05
					if good then
						for i, k in B do
							local got = (ct[trans[k].ref] - o) % h
							local err = abs(got - phi[i] % h)
							if min(err, h - err) > 0.02 then
								good = false
								break
							end
						end
					end
					if good then
						local gw = 0
						for i, k in B do
							if trans[k].ctl == "signal" and stops[k] then
								gw += greenWait(trans[k], phi[i], stops[k])
							end
						end
						if not best or gw < best.gw then
							best = { gw = gw, own = own, ownT = ownT, res = { o = o, n = n, slow = slow, stop = stops, err = abs(T - n * h), greenWait = gw, nb = nb } }
						end
						if gw <= 0.5 then
							break
						end
					else
						mismatches += 1
						fail("check")
					end
				end
			end
			if best then
				for ri, g in best.own do
					phase[ri] = g
					timing[ri] = best.ownT[ri]
				end
				return best.res
			end
		end
		return nil
	end

	-- tours with more free (uncontrolled) conflicting turns go first: those can only be shifted by
	-- slowing lane middles, while a stop sign or a light can simply wait for them
	local rigid = {}
	for i, tour in tours do
		local n = 0
		for k, tr in tour.geom.trans do
			if not tr.ctl and #recs[recIndex[i][k]].conflicts > 0 then
				n += 1
			end
		end
		rigid[i] = n
	end
	local order = {}
	for i in tours do
		table.insert(order, i)
	end
	table.sort(order, function(x, y)
		if rigid[x] ~= rigid[y] then
			return rigid[x] > rigid[y]
		end
		return tours[x].laneLen > tours[y].laneLen
	end)
	local result = {}
	local droppedLen = 0
	local debug = { drops = {}, tours = {} }
	for _, ti in order do
		breathe()
		local tour = tours[ti]
		local B = {}
		for k, tr in tour.geom.trans do
			if tr.ctl or #recs[recIndex[ti][k]].conflicts > 0 then
				table.insert(B, k)
			end
		end
		local why = {}
		local res = if #B == 0 then closeFree(tour) else placeTour(tour, ti, B, why)
		if res then
			result[ti] = res
			debug.tours[ti] = { len = tour.laneLen, express = tour.express, nb = #B, n = res.n, greenWait = res.greenWait or 0 }
		else
			droppedLen += tour.laneLen
			debug.drops[ti] = { len = tour.laneLen, express = tour.express, nb = #B, why = why }
		end
	end
	Traffic.lastDebug = debug
	return result, droppedLen, mismatches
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

-- How many cars a slot holds (0 = empty), from a layer's Platoon weights, at most K + 1.
local function groupSize(rng: Random, cfg: any, K: number): number
	if rng:NextNumber() < cfg.Empty then
		return 0
	end
	local n = min(#cfg.Sizes, K + 1)
	local total = 0
	for i = 1, n do
		total += cfg.Sizes[i]
	end
	local r = rng:NextNumber() * total
	for i = 1, n do
		r -= cfg.Sizes[i]
		if r <= 0 then
			return i
		end
	end
	return n
end

-- A band tour's cars (ChaseConfig.Traffic.Express; user 2026-10-27: "put highway cars in all 3
-- lanes at random spots, spaced like now, mostly single cars with sometimes 2 or 3 near each
-- other in different lanes", then "close the gaps and add more cars between gaps. we have enough
-- 2/3 cars so just do singular"): clusters of 1-3 cars (XL.Cluster weights), each car in its own
-- lane of `band`, XL.Stagger studs apart along the road. From one cluster's front car to the next
-- one's last car XL.Gap seconds, and at least XL.LaneGap seconds between two cars of one lane: a
-- cluster takes lanes that are free that far back (picked at random among them), else it waits
-- for them. Two single cars in a row never share a lane (user: "dont put 2 cars behind each
-- other ... unless its a 2+ car line"). Round the loop too (period T; v studs/s turns studs into
-- seconds). aligned (the tour
-- was scheduled around conflicts, so only its slots are clear): every cluster's front car sits on
-- a slot of h.
-- Then the long gaps (XL.Fill; user 2026-10-28: "on highways add more single cars between gaps.
-- not too much more than now, but just make the places typically with bigger gaps have singular
-- cars"): a gap of Fill.Over s or more from one cluster's front car to the next one's last car gets
-- one single car near its middle (Fill.Jitter), G.Min clear of both clusters, in a lane that keeps
-- LaneGap both ways and isn't the lane of a single car beside it. It draws from `fill`, not rng,
-- so the clusters stay exactly where they were.
-- A thinner road (density < 1, the road data's `density`: Traffic.build): every gap between
-- clusters, and the gap the fill looks for, is 1 / density as long (Gap Min, its random share and
-- that share's cap, Fill.Over); LaneGap and Stagger, which keep two cars apart, stay.
-- Returns { {slot, lag, gap, off, k, filled} } (a car's place: Traffic.state; filled = 1 for a
-- gap's single), the count per cluster size (the clusters only) and the number of gaps filled.
local function clusterCars(rng: Random, T: number, h: number, v: number, band: { number }, aligned: boolean, fill: Random?, density: number): ({ { number } }, { number }, number)
	local G, S, W = XL.Gap, XL.Stagger, XL.Cluster
	local laneGap = XL.LaneGap or G.Min
	-- (x / 1 is exactly x: at density 1 every number here is today's)
	local gapMin = G.Min / density
	local scale = max(0, G.Mean - G.Min) / density
	local nMax = min(#W, #band)
	local total = 0
	for i = 1, nMax do
		total += W[i]
	end
	v = max(1, v)
	local NONE = -math.huge
	local list = {}
	local newest, oldest = {}, {} -- per lane (index in band): its newest / first car's time
	local wrapAt = math.huge -- the first cluster's last car, one loop on
	while true do
		local r, size = rng:NextNumber() * total, nMax
		for i = 1, nMax do
			r -= W[i]
			if r <= 0 then
				size = i
				break
			end
		end
		local gaps = { 0 }
		for i = 2, size do
			gaps[i] = gaps[i - 1] + S[1] + rng:NextNumber() * (S[2] - S[1])
		end
		local ext = gaps[size] / v
		local front = ext
		if #list > 0 then
			local e = if scale > 0 then -scale * math.log(1 - rng:NextNumber() * 0.999999) else 0
			front = list[#list].front + gapMin + min(e, scale * (XL.GapCap or 4)) + ext
		end
		-- the lanes it may take (a single: not the lane of a single just behind it), no earlier than
		-- `size` of them are free (their newest car LaneGap behind this cluster's last)
		local prev = list[#list]
		local avoid = if size == 1 and #band > 1 and prev and #prev.cars == 1 then prev.cars[1][3] else nil
		local cand = {}
		for i = 1, #band do
			if i ~= avoid then
				table.insert(cand, i)
			end
		end
		table.sort(cand, function(a, b)
			return (newest[a] or NONE) < (newest[b] or NONE)
		end)
		front = max(front, (newest[cand[size]] or NONE) + laneGap + ext)
		if aligned then
			front = math.ceil(front / h - 1e-6) * h
		end
		local free = {}
		for _, i in cand do
			if (newest[i] or NONE) + laneGap + ext <= front + 1e-9 then
				table.insert(free, i)
			end
		end
		for i = #free, 2, -1 do
			local j = rng:NextInteger(1, i)
			free[i], free[j] = free[j], free[i]
		end
		-- round the loop: clear of the first cluster (Gap) and of each lane's first car (LaneGap)
		if front > wrapAt - gapMin then
			break
		end
		local fits = true
		for k = 1, size do
			local first = oldest[free[k]]
			if first and front - gaps[k] / v > first + T - laneGap then
				fits = false
			end
		end
		if not fits then
			break
		end
		local cl = { front = front, cars = {}, fill = false }
		for k = 1, size do
			local li = free[k]
			local t = front - gaps[k] / v
			cl.cars[k] = { gaps[k], band[li], li }
			newest[li] = t
			oldest[li] = oldest[li] or t
		end
		if #list == 0 then
			wrapAt = T + front - ext
		end
		table.insert(list, cl)
	end
	-- (the loop's seam: the last cluster is the one behind the first)
	while #list > 1 and #list[#list].cars == 1 and #list[1].cars == 1 and list[#list].cars[1][3] == list[1].cars[1][3] do
		table.remove(list)
	end
	-- the long gaps: one single car near the middle of each
	local F = XL.Fill
	local fills = 0
	if F and fill and #list > 0 then
		local times: { { number } } = {} -- per lane: its cars' times
		for i = 1, #band do
			times[i] = {}
		end
		for _, cl in list do
			for _, car in cl.cars do
				table.insert(times[car[3]], cl.front - car[1] / v)
			end
		end
		local withFills = {}
		for i, A in list do
			table.insert(withFills, A)
			local B = list[i % #list + 1]
			local a = A.front
			local b = B.front - B.cars[#B.cars][1] / v + (if i == #list then T else 0)
			if b - a >= F.Over / density then
				local want = a + (b - a) * (0.5 + (fill:NextNumber() * 2 - 1) * F.Jitter)
				local opts = {}
				for li = 1, #band do
					if not ((#A.cars == 1 and A.cars[1][3] == li) or (#B.cars == 1 and B.cars[1][3] == li)) then
						-- between this lane's nearest car at or behind a and at or ahead of b (round the loop)
						local lo, hi = a + gapMin, b - gapMin
						for _, t in times[li] do
							lo = max(lo, a - (a - t) % T + laneGap)
							hi = min(hi, b + (t - b) % T - laneGap)
						end
						if aligned then
							local k0, k1 = math.ceil(lo / h - 1e-6), floor(hi / h + 1e-6)
							if k0 <= k1 then
								table.insert(opts, { li, math.clamp(floor(want / h + 0.5), k0, k1) * h })
							end
						elseif lo <= hi then
							table.insert(opts, { li, math.clamp(want, lo, hi) })
						end
					end
				end
				if #opts > 0 then
					local o = opts[fill:NextInteger(1, #opts)]
					local li, at = o[1], if o[2] >= T then o[2] - T else o[2]
					table.insert(withFills, { front = at, cars = { { 0, band[li], li } }, fill = true })
					table.insert(times[li], at)
					fills += 1
				end
			end
		end
		list = withFills
	end
	local out, sizes = {}, {}
	for _, cl in list do
		local slot = floor(cl.front / h + 1e-6)
		local lag = -(cl.front - slot * h) -- (a car x s along the tour: x = slot x h - lag)
		for k, car in cl.cars do
			local c = { slot, floor(lag * 1000 + 0.5) / 1000, floor(car[1] * 100 + 0.5) / 100, car[2], k - 1 }
			if cl.fill then
				c[6] = 1
			end
			table.insert(out, c)
		end
		if not cl.fill then
			sizes[#cl.cars] = (sizes[#cl.cars] or 0) + 1
		end
	end
	return out, sizes, fills
end

-- Server: solve a plan. Returns the wire table (send it with the TrafficPlan remote) and a
-- report table for logs/tests.
function Traffic.build(RN: any, seed: number?): (any, any)
	local clock = os.clock()
	busyStart()
	local g = Traffic.graph(RN)
	local rng = Random.new(seed or TC.Seed)
	-- the highway gap fill (XL.Fill) draws from its own stream: every other car stays as without it
	local fillRng = Random.new((seed or TC.Seed or 0) + 1)
	local hMain = CYCLE
	local hX = CYCLE / (TC.ExpressDiv or 5)
	local kMain = #PL.Main.Sizes - 1
	-- a band tour's longest cluster, front car to last (studs): its conflict windows cover it
	local bandExtent = if XL and XL.Cluster and XL.Stagger then (#XL.Cluster - 1) * XL.Stagger[2] else 0
	local best: any = nil
	for attempt = 1, TC.PairingAttempts do
		local cycles, forced = makeCycles(g, rng)
		local tours = {}
		for _, keys in cycles do
			breathe()
			local rk = rotateLongest(g, keys)
			local G = buildGeom(g, rk)
			local express = g.laneByKey[keys[1]].express
			local rawV, rawCt = buildProfile(G, {})
			-- only a tour that meets a light needs whole light cycles between its slots; one with
			-- stop signs half a cycle (room for a wait); the rest the express spacing (easy to close).
			-- Sparser fills keep the same cars per minute (groupSize)
			local lights, signs = false, false
			for _, tr in G.trans do
				if tr.ctl == "signal" then
					lights = true
				elseif tr.ctl == "stop" then
					signs = true
				end
			end
			local div = if express then (TC.ExpressDiv or 5) elseif lights then 1 elseif signs then 2 else (TC.FreeDiv or TC.ExpressDiv or 5)
			local K = if express then 0 else kMain
			local h = CYCLE / div
			-- a band tour's cars drive up to `spread` studs either side of its path
			local spread = 0
			if express then
				for _, key in rk do
					for _, off in g.laneByKey[key].band or {} do
						spread = max(spread, abs(off))
					end
				end
			end
			-- its share of today's cars (a thinner road: the road data's `density`): the largest of its roads'
			local density = 0
			for _, key in rk do
				density = max(density, g.laneByKey[key].edge.density)
			end
			table.insert(tours, {
				keys = rk,
				geom = G,
				express = express,
				div = div,
				h = h,
				K = K,
				spread = spread,
				extent = if express then bandExtent else 0,
				density = math.clamp(density, MIN_DENSITY, 1),
				-- the longest a group may stand at a line: the next slot's car must find it gone
				maxWait = h - (K * PL.Lag + sqrt(2 * K * PL.Gap / min(ST.Accel, ST.SignAccel)) + 2),
				rawV = rawV,
				rawCt = rawCt,
				laneLen = G.laneLen,
			})
		end
		local recs, nConf = findConflicts(tours)
		local res, droppedLen, mismatches = schedule(tours, recs, rng)
		local totalLen = 0
		for _, tour in tours do
			totalLen += tour.laneLen
		end
		local share = droppedLen / max(1, totalLen)
		local score = -share - forced * 0.01
		if not best or score > best.score then
			best = { score = score, tours = tours, res = res, droppedShare = share, conflicts = nConf, attempt = attempt, forced = forced, mismatches = mismatches, debug = Traffic.lastDebug }
		end
		if droppedLen == 0 and forced == 0 then
			break
		end
	end
	assert(best, "Traffic.build: no plan")
	Traffic.lastDebug = best.debug -- (the kept attempt's, not the last one tried)
	local wire = { v = Traffic.Version, cycle = CYCLE, tours = {} }
	local carCount, dropped, maxErr = 0, 0, 0
	local xCount, xTours, stopsAtLights, stopSigns = 0, 0, 0, 0
	local clusterSizes = {} -- band clusters per size
	local fillCount = 0 -- band gaps given a single car (XL.Fill)
	local thinned = 0 -- tours on a thinner road (the road data's `density`)
	local setWeights = Traffic.SetWeights
	local setIndices = {}
	for k in setWeights do
		setIndices[k] = k
	end
	for i, tour in best.tours do
		breathe()
		local r = best.res[i]
		if not r then
			dropped += 1
		else
			maxErr = max(maxErr, r.err or 0)
			-- the tour's cars: `main` draws the groups, the clusters, the models and paints, `fill` XL.Fill's singles;
			-- `density` = the share of today's cars (1 = today's)
			local function place(main: Random, fill: Random, density: number): ({ any }, { number }, number)
				local cars, sizes, fills = {}, {}, 0
				local function addCar(slot: number, kk: number, own: { number }?, pick: Random?)
					if carCount + #cars >= TC.MaxCars then
						return
					end
					local model = pickWeighted(pick or main, Traffic.ModelList, function(name)
						return Traffic.Models[name].weight
					end)
					local setIdx = pickWeighted(pick or main, setIndices, function(k)
						return setWeights[k]
					end)
					local c = { slot, table.find(Traffic.ModelList, model), setIdx, kk }
					if own then
						c[5], c[6], c[7] = own[1], own[2], own[3] -- lag, gap, sideways offset
					end
					table.insert(cars, c)
				end
				if tour.express then
					-- a highway band: clusters at random spots, each car in its own lane
					local lane = g.laneByKey[tour.keys[1]]
					local list, bySize, filled = clusterCars(main, r.n * tour.h, tour.h, lane.speed, lane.band or { 0 }, (r.nb or 0) > 0, fill, density)
					sizes, fills = bySize, filled
					for _, c in list do
						addCar(c[1], c[5], { c[2], c[3], c[4] }, if c[6] then fill else nil)
					end
				else
					local cfg = PL.Main
					if tour.div > 1 then
						-- slots a fraction of a cycle apart: emptier, the same cars per minute as a lit street
						cfg = { Empty = 1 - (1 - PL.Main.Empty) / tour.div, Sizes = PL.Main.Sizes }
					end
					if density < 1 then
						-- a thinner road: each slot filled `density` as often (the slots, and so the timetable, stay)
						cfg = { Empty = 1 - (1 - cfg.Empty) * density, Sizes = cfg.Sizes }
					end
					for slot = 0, r.n - 1 do
						for kk = 0, groupSize(main, cfg, tour.K) - 1 do
							addCar(slot, kk)
						end
					end
				end
				return cars, sizes, fills
			end
			local cars, sizes, fills = place(rng, fillRng, 1)
			if tour.density < 1 then
				-- a thinner road: its cars placed again from a stream of their own (seeded by the tour's place in the plan)
				-- and today's dropped. Today's were drawn only so rng and fillRng move on exactly as without the option:
				-- every other tour keeps its cars, car for car
				local own = Random.new((seed or TC.Seed or 0) + 2 + i)
				cars, sizes, fills = place(own, own, tour.density)
				thinned += 1
			end
			for size, count in sizes do
				clusterSizes[size] = (clusterSizes[size] or 0) + count
			end
			fillCount += fills
			carCount += #cars
			if tour.express then
				xCount += #cars
				xTours += 1
			end
			local slow, stop = {}, {}
			for k, d in r.slow do
				if abs(d) > 1e-9 then
					table.insert(slow, { k, d })
				end
			end
			for k, w in r.stop do
				table.insert(stop, { k, w })
				if tour.geom.trans[k].ctl == "signal" then
					stopsAtLights += 1
				else
					stopSigns += 1
				end
			end
			table.insert(wire.tours, { keys = tour.keys, n = r.n, h = tour.h, o = r.o, slow = slow, stop = stop, K = tour.K, cars = cars })
		end
	end
	local info = {
		cars = carCount,
		tours = #best.tours,
		droppedTours = dropped,
		expressCars = xCount,
		clusters = clusterSizes,
		fills = fillCount,
		thinned = thinned,
		expressTours = xTours,
		droppedShare = best.droppedShare,
		headway = CYCLE, -- (the main slot spacing: one light cycle)
		expressHeadway = hX,
		conflicts = best.conflicts,
		attempt = best.attempt,
		forcedTurns = best.forced,
		mismatches = best.mismatches,
		stopsAtLights = stopsAtLights,
		stopSigns = stopSigns,
		lanes = #(g.lanes or {}),
		periodError = maxErr,
		seconds = busyTotal(), -- (CPU time; `wall` includes the frames it gave back)
		wall = os.clock() - clock,
	}
	return wire, info
end

-- Every machine: wire -> plan with geometry. Deterministic (same RoadNetwork, same maths).
function Traffic.inflate(RN: any, wire: any): any
	local g = Traffic.graph(RN)
	buildLanes(g)
	local plan = { tours = {}, cars = {}, v = wire.v, cycle = wire.cycle or CYCLE }
	for ti, w in wire.tours do
		breathe()
		local G = buildGeom(g, w.keys)
		local dec = { slow = {}, stop = {} }
		for _, pair in w.slow or {} do
			dec.slow[pair[1]] = pair[2]
		end
		for _, pair in w.stop or {} do
			dec.stop[pair[1]] = pair[2]
		end
		local v, ct = buildProfile(G, dec)
		local T = w.n * w.h
		local k = T / ct[G.nV] -- removes float residue only (the scheduler made it whole)
		for i = 1, G.nV do
			ct[i] *= k
		end
		local tour = {
			px = G.px,
			py = G.py,
			pz = G.pz,
			ux = G.ux,
			uy = G.uy,
			uz = G.uz,
			tx = G.tx,
			ty = G.ty,
			tz = G.tz,
			vs = v,
			ct = ct,
			cs = G.cs,
			nV = G.nV,
			L = G.L,
			T = T,
			h = w.h,
			o = w.o,
			lo = G.lo,
			hi = G.hi,
			index = ti,
			keys = w.keys,
			trans = G.trans, -- (turn records: tests, the cockpit screen's lights)
		}
		table.insert(plan.tours, tour)
		local spread = 0
		for _, c in w.cars do
			local name = Traffic.ModelList[c[2]] or Traffic.ModelList[1]
			local m = Traffic.Models[name]
			local kk = c[4] or 0
			local off = c[7] or 0
			spread = max(spread, abs(off))
			table.insert(plan.cars, {
				id = #plan.cars + 1,
				tour = tour,
				slot = c[1],
				k = kk,
				lag = c[5] or kk * PL.Lag,
				gap = c[6] or kk * PL.Gap,
				off = off,
				model = name,
				set = c[3] or 1,
				length = m.length,
				width = m.width,
				height = m.height,
			})
		end
		if spread > 0 then
			-- (Traffic.query's quick test: a band car may drive `spread` studs off the tour's path)
			tour.lo -= V3(spread, 0, spread)
			tour.hi += V3(spread, 0, spread)
		end
	end
	return plan
end

-- Pose ---------------------------------------------------------------------------------

-- Arc position and speed of a car (its own place: a follower is Gap studs behind the drive it
-- repeats Lag s later), and the vertex segment it is on.
local function carArc(car: any, t: number): (number, number, number)
	local tour = car.tour
	local tau = (t - car.lag + tour.o + car.slot * tour.h) % tour.T
	local ct, cs, vs = tour.ct, tour.cs, tour.vs
	local nV = tour.nV
	local i = indexAt(car, ct, tau, nV)
	local t0, t1 = ct[i], ct[i + 1]
	local seg = cs[i + 1] - cs[i]
	local s, speed
	if seg < 1e-6 or t1 <= t0 then
		s, speed = cs[i], 0
	else
		local dt, Dt = tau - t0, t1 - t0
		local v0, v1 = vs[i], vs[i + 1]
		s = cs[i] + math.clamp(v0 * dt + (v1 - v0) * dt * dt / (2 * Dt), 0, seg)
		speed = v0 + (v1 - v0) * dt / Dt
	end
	if car.gap > 0 then
		s -= car.gap
		if s < 0 then
			s += tour.L
		end
		return s, speed, arcIndexAt(car, cs, s, nV)
	end
	return s, speed, i
end

function Traffic.state(car: any, t: number): (CFrame, number)
	local tour = car.tour
	local s, speed, i = carArc(car, t)
	local cs = tour.cs
	local s0, s1 = cs[i], cs[i + 1]
	local a = if s1 > s0 then (s - s0) / (s1 - s0) else 0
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
	local off = car.off
	if off and off ~= 0 then
		pos += right * off -- (a band car's own lane: off studs right of the band's middle)
	end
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
			local s, _, i = carArc(car, t)
			local cs = tour.cs
			local s0, s1 = cs[i], cs[i + 1]
			local a = if s1 > s0 then (s - s0) / (s1 - s0) else 0
			local px, py, pz = tour.px, tour.py, tour.pz
			local dx = px[i] + (px[i + 1] - px[i]) * a - x
			local dy = py[i] + (py[i + 1] - py[i]) * a - y
			local dz = pz[i] + (pz[i + 1] - pz[i]) * a - z
			local off = car.off
			if off and off ~= 0 then
				local tx, tz = tour.tx[i], tour.tz[i]
				local l = sqrt(tx * tx + tz * tz)
				if l > 1e-6 then
					dx -= tz / l * off
					dz += tx / l * off
				end
			end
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

-- Box A (cf, half extents: my car, a cop) against a traffic car (a plan car, its pose cfB): its bounding box first, then its
-- real outline (the model's hull, above), in the car's own flat frame. Separated on any of the outline's axes or on the box's
-- two: no hit. A model with no outline (the LowPoly pack): its box, as before.
function Traffic.overlapCar(cfA: CFrame, halfA: Vector2, cfB: CFrame, car: any): boolean
	local m = car and Traffic.Models[car.model]
	if not m then
		return Traffic.overlap(cfA, halfA, cfB, Vector2.new(((car and car.width) or 7) / 2, ((car and car.length) or 15) / 2))
	end
	if not Traffic.overlap(cfA, halfA, cfB, m.half) then
		return false
	end
	local h = m.hull
	if not h then
		return true
	end
	local bR, bB = flat(cfB.RightVector), -flat(cfB.LookVector)
	local aR, aL = flat(cfA.RightVector), flat(cfA.LookVector)
	local d = cfA.Position - cfB.Position
	local cx, cz = d.X * bR.X + d.Z * bR.Z, d.X * bB.X + d.Z * bB.Z -- box A's centre in the car's frame
	local rx, rz = aR:Dot(bR), aR:Dot(bB) -- its right
	local lx, lz = aL:Dot(bR), aL:Dot(bB) -- its forward
	local hw, hl = halfA.X, halfA.Y
	local hax, haz, hlo, hhi = h.ax, h.az, h.lo, h.hi
	for k = 1, #hax do
		local nx, nz = hax[k], haz[k]
		local c = cx * nx + cz * nz
		local r = abs(rx * nx + rz * nz) * hw + abs(lx * nx + lz * nz) * hl
		if c - r > hhi[k] or c + r < hlo[k] then
			return false
		end
	end
	local xs, zs = h.x, h.z
	for pass = 1, 2 do
		local nx, nz = if pass == 1 then rx else lx, if pass == 1 then rz else lz
		local c = cx * nx + cz * nz
		local r = abs(rx * nx + rz * nz) * hw + abs(lx * nx + lz * nz) * hl
		local a, b = math.huge, -math.huge
		for i = 1, h.n do
			local p = xs[i] * nx + zs[i] * nz
			a, b = min(a, p), max(b, p)
		end
		if c - r > b or c + r < a then
			return false
		end
	end
	return true
end

-- Ground races (2026-11-07, ChaseConfig.Traffic.RaceOff): whether `player` is racing on a ground track now (RaceState one of
-- RaceOff.States, RaceTrack matching RaceOff.Track), so their traffic is gone: their client draws and meets none (TrafficController),
-- the server counts no near miss, FLIP OVER or BUMP over it for them (TrafficService). Only the player's own attributes are read
-- (no race: one read).
function Traffic.raceOff(player: any): boolean
	local R = TC.RaceOff
	if not R or not player then
		return false
	end
	local st = player:GetAttribute("RaceState")
	if type(st) ~= "string" or not (R.States :: any)[st] then
		return false
	end
	local id = player:GetAttribute("RaceTrack")
	return type(id) == "string" and string.find(id, R.Track) ~= nil
end

-- Test hooks: one tour's geometry and timing for checks (Studio scripts).
Traffic._buildGeom = buildGeom
Traffic._buildProfile = buildProfile

return Traffic
