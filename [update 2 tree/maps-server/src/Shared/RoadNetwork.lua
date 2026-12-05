--!strict
--[[
	RoadNetwork (map agent): every drivable road of the open world as data.

	The map builders lay asphalt from this file, and the GPS, minimap, traffic and police AI
	all read it, so they can never disagree. Pure data and maths: no Instances.

	Coordinates: ground is Y = 0. A node's Y is the ground level of the road there (the
	overpass rises to Y = 24); the driving surface is node.Y + ROAD_TOP.

	Nodes  = { [name] = Vector3 }
	Edges  = { Edge }, where an Edge is
	  { [1] = a, [2] = b, a = a, b = b,         -- node names (both forms, for old readers)
	    kind = "highway" | "road" | "dirt",
	    lanes = 2 | 6,                          -- total lanes, both directions
	    width = studs of surface,
	    speed = traffic cruise speed (studs/s),
	    bank = degrees at a, bank2 = degrees at b (+ raises the right side looking a -> b),
	    traffic = false on dead-end stubs (traffic generators should skip them; police may use them),
	    road = "Ring" | "City" | "North" | ... (display name),
	    index = position in Edges }
	Lanes: lane 1 is the leftmost looking from a to b. The right half (lanes/2+1 .. lanes)
	drives a -> b, the left half drives b -> a (right-hand traffic).

	Helpers
	  nearestNode(pos) -> name                    (3D, so the underpass and the overpass differ)
	  nearestOnRoad(pos) -> (point, a, b, edge)   (closest point on any edge centre line)
	  neighbours(name) -> { {node, edge, length, cost} }
	  path(from, to, opts?) -> {names}?           (A*, cost = travel seconds; opts.trafficOnly)
	  route(fromPos, toPos) -> {Vector3}          (node points from a position to a position)
	  edgeBetween(a, b) -> (edge?, forward)
	  edgeLength(edge) -> studs
	  laneOffset(edge, lane) -> studs right of the centre line (looking a -> b)
	  laneForward(edge, lane) -> true when the lane drives a -> b
	  edgeFrame(edge, t, lane?) -> CFrame         (t 0..1 from a to b; on the lane surface,
	                                               facing the lane's travel direction, banked)
	  edgeKind(a, b) -> kind                      (reference compatibility)
	  Traffic controls (2026-10-27; the lights and stop signs build/map/streetfurniture.lua placed):
	  Signals = {junction}                        (the junctions with lights)
	  signalOffset(jn) -> s                       (the poles' SignalOffset attribute)
	  signalPhase(jn, from) -> 0 | 1              (the poles' SignalPhase attribute)
	  approachControl(jn, from) -> "signal" | "stop" | nil
	  highwayJunction(jn) -> "ramps" | "bend" | "terminus" | nil   (how traffic may turn there)
	  trafficLanes(edge) -> {lane}                (lanes per direction AI traffic uses, 1 = inner)

	Chains = ordered polylines the builders lay as continuous ribbons (Ring is closed and has
	a gap at the old open drawbridge between RW_BS and RW_BN: build/map/bridgedeck.lua decks it
	over since 2026-10-27, and the edge RW_BS-RW_BN is the last one added; stunt pieces are not in
	the network).
	The coast (2026-10-20): chains Coast (6-lane highway loop outside the ring, RW_W ->
	west hills -> beach -> east side -> RE_E), Beach, Marina, and the suburb streets Maple,
	Oak, Elm, Birch, Pine. RoadNetwork.CoastBounds and RoadNetwork.coastZ(x) describe the
	beach stretch (the coast builders read them). RoadNetwork.WorldBounds {min, max},
	RoadNetwork.SeaLevel and RoadNetwork.shoreZ(x) describe the playable world (bounds.lua).
	2026-10-21: North and East are 4-lane boulevards (lanes = 4, width 52); Uptown (chains
	Grand, UptownNorth, UptownAve1, UptownAve3, UptownCrossW/E; RoadNetwork.Uptown) north of
	East; flyovers Skyway (CO_SK on the Coast -> over the ring's NE corner -> SKJ) and
	EastViaduct (RE_HS on the ring -> CO_HS on the Coast), elevated to 24 (node Y), chain flag
	flyover; West3 (A3 -> rail crossing -> DT_1, no AI traffic). Chains carry lanes /
	flyover / sidewalk / district when set.
]]

local RoadNetwork = {}

RoadNetwork.ROAD_TOP = 0.4
RoadNetwork.LANE_WIDTH = 11 -- highway lane
RoadNetwork.ROAD_WIDTH = 36 -- city street and connectors (2 lanes)
RoadNetwork.HIGHWAY_WIDTH = 66 -- ring (6 lanes)
RoadNetwork.DIRT_WIDTH = 28
RoadNetwork.SIDEWALK = 10
RoadNetwork.LANE_OFFSET = 9 -- city lane centre from the centre line (reference compatibility)
RoadNetwork.OVERPASS_HEIGHT = 24

RoadNetwork.Width = { highway = 66, road = 36, dirt = 28 }
RoadNetwork.Speed = { highway = 95, road = 60, dirt = 45 }
local MAX_SPEED = 95

local function flatUnit(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-6 then f.Unit else Vector3.new(0, 0, -1)
end

local V = Vector3.new
local Nodes: { [string]: Vector3 } = {}
RoadNetwork.Nodes = Nodes
local Edges: { any } = {}
RoadNetwork.Edges = Edges
local Chains: { any } = {}
RoadNetwork.Chains = Chains

local function node(name: string, x: number, y: number, z: number)
	assert(Nodes[name] == nil, "duplicate node " .. name)
	Nodes[name] = V(x, y, z)
end

local function addEdge(a: string, b: string, o: { [string]: any })
	assert(Nodes[a] and Nodes[b], "edge to unknown node " .. a .. "-" .. b)
	local kind = o.kind or "road"
	local e = {
		a, b, a = a, b = b,
		kind = kind,
		lanes = o.lanes or (if kind == "highway" then 6 else 2),
		width = o.width or RoadNetwork.Width[kind],
		speed = o.speed or RoadNetwork.Speed[kind],
		bank = o.bank or 0,
		bank2 = o.bank2 or 0,
		traffic = if o.traffic == false then false else true,
		road = o.road or "Road",
	}
	table.insert(Edges, e)
	e.index = #Edges
	return e
end

-- A named polyline of existing nodes: one edge per consecutive pair.
local function chain(name: string, list: { string }, o: { [string]: any })
	for i = 1, #list - 1 do
		local eo = table.clone(o)
		eo.road = name
		addEdge(list[i], list[i + 1], eo)
	end
	table.insert(Chains, {
		name = name, nodes = list, kind = o.kind or "road", width = o.width or RoadNetwork.Width[o.kind or "road"],
		lanes = o.lanes, flyover = o.flyover, sidewalk = o.sidewalk, district = o.district,
	})
end

----------------------------------------------------------------------------------------
-- ([MAPS] Testing Server) THIS map's roads, in place of the main game's own (everything between here and the lookup tables is
-- cut by maps-server/tools/patches.py). ReplicatedStorage.MapsRoads (made per map by maps-server/tools/mapscan.lua from its
-- scan of the drivable ground): return { speed, nodes = "x,y,z;...", edges = "a,b,width,k;..." }, nodes on the road surface,
-- k = r a road the street cars drive, x a dead end (no street cars; the police may use it). No such module in the place: no
-- roads at all (Shared/MapsServer then keeps "roads" and "traffic" off). kind = "road" (street cars, one lane each way) or
-- "highway" (the express traffic: dense, never stops; two lanes each way where the road is 40+ wide).
----------------------------------------------------------------------------------------
do
	local src = game:GetService("ReplicatedStorage"):FindFirstChild("MapsRoads")
	local okData, data = pcall(function(): any
		return if src and src:IsA("ModuleScript") then require(src) else nil
	end)
	-- (the text is in child modules N1, N2 .. and E1, E2 .., each a piece: joined before reading)
	local function gather(prefix: string): string
		local t = {}
		local i = 1
		while src do
			local c = src:FindFirstChild(prefix .. i)
			if not c or not c:IsA("ModuleScript") then
				break
			end
			table.insert(t, require(c) :: any)
			i += 1
		end
		return table.concat(t)
	end
	if okData and type(data) == "table" then
		if type(data.nodes) ~= "string" then
			data.nodes = gather("N")
		end
		if type(data.edges) ~= "string" then
			data.edges = gather("E")
		end
		local speed = tonumber(data.speed) or 60
		local kind = if data.kind == "highway" then "highway" else "road"
		local count = 0
		for x, y, z in string.gmatch(data.nodes, "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)") do
			count += 1
			node("M" .. count, tonumber(x) :: number, (tonumber(y) :: number) - RoadNetwork.ROAD_TOP, tonumber(z) :: number)
		end
		for a, b, w, k in string.gmatch(if type(data.edges) == "string" then data.edges else "", "(%d+),(%d+),(%d+),(%a)") do
			if Nodes["M" .. a] and Nodes["M" .. b] then
				-- (a highway 40+ wide: two lanes each way. The express traffic never puts two single cars behind each other in one
				-- lane, so with one lane each way a whole route holds ONE car)
				local width = tonumber(w) :: number
				addEdge("M" .. a, "M" .. b, {
					kind = kind, lanes = if kind == "highway" and width >= 40 then 4 else 2, width = width, speed = speed, traffic = k == "r", road = "Road",
				})
			end
		end
	end
	local map = workspace:FindFirstChild("Map")
	local mn, mx = map and map:GetAttribute("WorldMin"), map and map:GetAttribute("WorldMax")
	RoadNetwork.WorldBounds = {
		min = if typeof(mn) == "Vector3" then mn else V(-100000, -2000, -100000),
		max = if typeof(mx) == "Vector3" then mx else V(100000, 4000, 100000),
	}
	RoadNetwork.SeaLevel = -100000
end

----------------------------------------------------------------------------------------
-- Lookup tables
----------------------------------------------------------------------------------------
local adjacency: { [string]: { any } } = {}
local edgeIndex: { [string]: any } = {}
for _, e in Edges do
	local len = (Nodes[e.a] - Nodes[e.b]).Magnitude
	e.length = len
	local cost = len / e.speed
	adjacency[e.a] = adjacency[e.a] or {}
	adjacency[e.b] = adjacency[e.b] or {}
	table.insert(adjacency[e.a], { node = e.b, edge = e, length = len, cost = cost })
	table.insert(adjacency[e.b], { node = e.a, edge = e, length = len, cost = cost })
	edgeIndex[e.a .. "|" .. e.b] = e
end
RoadNetwork.Adjacency = adjacency

local function toEdge(edge: any): any
	if type(edge) == "number" then
		return Edges[edge]
	end
	return edge
end

function RoadNetwork.edgeBetween(a: string, b: string): (any, boolean)
	local e = edgeIndex[a .. "|" .. b]
	if e then
		return e, true
	end
	e = edgeIndex[b .. "|" .. a]
	return e, false
end

function RoadNetwork.edgeKind(a: string, b: string): string
	local e = RoadNetwork.edgeBetween(a, b)
	return if e then e.kind else "road"
end

function RoadNetwork.edgeLength(edge: any): number
	return toEdge(edge).length
end

function RoadNetwork.neighbours(name: string): { any }
	return adjacency[name] or {}
end

function RoadNetwork.nearestNode(pos: Vector3): string
	local best, bestD = "A1", math.huge
	for name, p in Nodes do
		local d = (pos - p).Magnitude
		if d < bestD then
			best, bestD = name, d
		end
	end
	return best
end

-- Closest point on any edge centre line (3D). Returns point, a, b, edge.
function RoadNetwork.nearestOnRoad(pos: Vector3): (Vector3, string, string, any)
	local bestP, bestD, bestE = pos, math.huge, Edges[1]
	for _, e in Edges do
		local p1, p2 = Nodes[e.a], Nodes[e.b]
		local d = p2 - p1
		local t = math.clamp((pos - p1):Dot(d) / d:Dot(d), 0, 1)
		local q = p1 + d * t
		local dist = (pos - q).Magnitude
		if dist < bestD then
			bestP, bestD, bestE = q, dist, e
		end
	end
	return bestP, bestE.a, bestE.b, bestE
end

-- A* over the node graph; cost is travel time at each edge's speed.
function RoadNetwork.path(from: string, to: string, opts: { trafficOnly: boolean? }?): { string }?
	if not Nodes[from] or not Nodes[to] then
		return nil
	end
	if from == to then
		return { from }
	end
	local trafficOnly = opts and opts.trafficOnly
	local goal = Nodes[to]
	local open: { [string]: boolean } = { [from] = true }
	local came: { [string]: string } = {}
	local g: { [string]: number } = { [from] = 0 }
	local closed: { [string]: boolean } = {}
	while next(open) do
		local current, bestF = nil, math.huge
		for n in open do
			local f = g[n] + (Nodes[n] - goal).Magnitude / MAX_SPEED
			if f < bestF then
				current, bestF = n, f
			end
		end
		assert(current)
		if current == to then
			local out = { to }
			local c = to
			while came[c] do
				c = came[c]
				table.insert(out, 1, c)
			end
			return out
		end
		open[current] = nil
		closed[current] = true
		for _, link in adjacency[current] or {} do
			if not closed[link.node] and (not trafficOnly or link.edge.traffic) then
				local tentative = g[current] + link.cost
				if g[link.node] == nil or tentative < g[link.node] then
					came[link.node] = current
					g[link.node] = tentative
					open[link.node] = true
				end
			end
		end
	end
	return nil
end

-- How cars may turn at a node (2026-10-27, the median): where a road meets a highway
-- (highwayJunction) right in / right out only, U-turns only where a highway's traffic ends;
-- elsewhere anything but a U-turn (unless it is a dead end).
local hwjCache: { [string]: any } = {}
local function turnOk(prev: string, node: string, nxt: string, eIn: any, eOut: any): boolean
	local rule = hwjCache[node]
	if rule == nil then
		rule = RoadNetwork.highwayJunction(node) or false
		hwjCache[node] = rule
	end
	if not rule then
		return nxt ~= prev or #(adjacency[node] or {}) <= 1
	end
	local ah, bh = eIn.kind == "highway", eOut.kind == "highway"
	if nxt == prev then
		return rule == "terminus" and ah
	elseif rule == "terminus" then
		return true
	end
	local dIn, dOut = flatUnit(Nodes[node] - Nodes[prev]), flatUnit(Nodes[nxt] - Nodes[node])
	local ang = math.atan2(dIn:Cross(dOut).Y, dIn:Dot(dOut)) -- < 0 = right turn
	local straight, right = math.abs(ang) < 0.6, ang < -0.6
	if ah and bh then
		return straight or right or rule == "bend"
	elseif ah then
		return right or (rule == "bend" and straight)
	elseif bh then
		return right
	end
	return false
end

-- A* like path(), but only along turns turnOk allows: its states are (came from, node), so a
-- junction is entered knowing the way the car comes in. `prev` = the node the car comes from.
function RoadNetwork.pathTurns(from: string, to: string, prev: string?): { string }?
	if not Nodes[from] or not Nodes[to] then
		return nil
	end
	if from == to then
		return { from }
	end
	local goal = Nodes[to]
	local startKey = (prev or "") .. "|" .. from
	local open: { [string]: boolean } = { [startKey] = true }
	local nodeOf: { [string]: string } = { [startKey] = from }
	local prevOf: { [string]: string } = { [startKey] = prev or "" }
	local came: { [string]: string } = {}
	local g: { [string]: number } = { [startKey] = 0 }
	local closed: { [string]: boolean } = {}
	while next(open) do
		local cur, bestF = nil, math.huge
		for k in open do
			local f = g[k] + (Nodes[nodeOf[k]] - goal).Magnitude / MAX_SPEED
			if f < bestF then
				cur, bestF = k, f
			end
		end
		assert(cur)
		open[cur] = nil
		closed[cur] = true
		local n = nodeOf[cur]
		if n == to then
			local out = { to }
			local k = cur
			while came[k] do
				k = came[k]
				table.insert(out, 1, nodeOf[k])
			end
			return out
		end
		local p = prevOf[cur]
		local eIn = if p ~= "" then (RoadNetwork.edgeBetween(p, n)) else nil
		for _, link in adjacency[n] or {} do
			if p == "" or not eIn or turnOk(p, n, link.node, eIn, link.edge) then
				local key = n .. "|" .. link.node
				if not closed[key] then
					local tentative = g[cur] + link.cost
					if g[key] == nil or tentative < g[key] then
						g[key] = tentative
						came[key] = cur
						nodeOf[key] = link.node
						prevOf[key] = n
						open[key] = true
					end
				end
			end
		end
	end
	return nil
end

-- The lane a car keeps to on the right (patrolling police): studs right of a road's centre line
-- to the middle of the first lane right of it (a street's only lane; a highway's lane 1, where AI
-- traffic drives too since 2026-10-27: PoliceService.patrolSpeed keeps a patrol at its speed there).
function RoadNetwork.rightLaneOffset(edge: any): number
	local e = toEdge(edge)
	return e.width / math.max(1, e.lanes) * 0.5
end

-- Points (node positions) from a position to a position along the roads. With `heading` (the
-- driver's look; police autopilot) a route on a highway starts toward the node ahead, ends on
-- the target's carriageway, takes only the turns junctions allow (pathTurns) and keeps right:
-- each point on a highway moves onto the carriageway it drives. keepLane (patrolling police,
-- 2026-10-27, user: "make poliece when driving on street drive on right side and within lines,
-- obviously if there are not chasing you or someone"): on every road the route starts toward the
-- node ahead (no U-turn) and each point moves into the lane right of the middle (rightLaneOffset).
function RoadNetwork.route(fromPos: Vector3, toPos: Vector3, heading: Vector3?, keepLane: boolean?): { Vector3 }
	local _, a1, b1, e1 = RoadNetwork.nearestOnRoad(fromPos)
	local q2, a2, b2, e2 = RoadNetwork.nearestOnRoad(toPos)
	local starts, ends = { a1, b1 }, { a2, b2 }
	local prevOf: { [string]: string } = { [a1] = b1, [b1] = a1 }
	if heading and (keepLane or e1.kind == "highway") then
		starts = { if (Nodes[b1] - Nodes[a1]):Dot(flatUnit(heading)) >= 0 then b1 else a1 }
	end
	if heading and e2.kind == "highway" and not keepLane then
		-- a target right of a2 -> b2 is on the carriageway driven a2 -> b2: arrive through a2
		local side = (toPos - q2):Dot(flatUnit(Nodes[b2] - Nodes[a2]):Cross(Vector3.yAxis))
		ends = { if side >= 0 then a2 else b2 }
	end
	local bestList, bestLen = nil, math.huge
	for _, s in starts do
		for _, t in ends do
			local p = if heading then (RoadNetwork.pathTurns(s, t, prevOf[s]) or RoadNetwork.path(s, t)) else RoadNetwork.path(s, t)
			if p then
				local len = (Nodes[s] - fromPos).Magnitude
				for i = 1, #p - 1 do
					len += (Nodes[p[i]] - Nodes[p[i + 1]]).Magnitude
				end
				len += (Nodes[t] - toPos).Magnitude
				if len < bestLen then
					bestLen, bestList = len, p
				end
			end
		end
	end
	local pts = {}
	for _, n in bestList or {} do
		table.insert(pts, Nodes[n])
	end
	if heading and bestList then
		-- keep right: in the lane right of the middle (keepLane), else on a highway's carriageway
		for i, n in bestList do
			local before = if i > 1 then Nodes[bestList[i - 1]] else fromPos
			local after = if i < #bestList then Nodes[bestList[i + 1]] else toPos
			local eIn = if i > 1 then (RoadNetwork.edgeBetween(bestList[i - 1], n)) else e1
			local eOut = if i < #bestList then (RoadNetwork.edgeBetween(n, bestList[i + 1])) else nil
			if keepLane then
				local din, dout = Nodes[n] - before, after - Nodes[n]
				din, dout = V(din.X, 0, din.Z), V(dout.X, 0, dout.Z)
				local d = (if din.Magnitude > 1 then din.Unit else Vector3.zero) + (if dout.Magnitude > 1 then dout.Unit else Vector3.zero)
				local e = eOut or eIn
				if e and d.Magnitude > 0.1 then
					pts[i] = pts[i] + d.Unit:Cross(Vector3.yAxis) * RoadNetwork.rightLaneOffset(e)
				end
			else
				local e = if eOut and eOut.kind == "highway" then eOut elseif eIn and eIn.kind == "highway" then eIn else nil
				if e then
					pts[i] = RoadNetwork.carriagewayPoint(e, pts[i], flatUnit(Nodes[n] - before) + flatUnit(after - Nodes[n]))
				end
			end
		end
	end
	-- slip roads: a turn between a highway and a road with slip roads drives the ramp's curve,
	-- not through the junction (its old mouth is closed by a barrier)
	if heading and bestList then
		local turns = RoadNetwork.slipTurns()
		local out = {}
		for i, n in bestList do
			local pv = bestList[i - 1] or (if i == 1 then prevOf[n] else nil)
			local nx = bestList[i + 1] or (if i == #bestList then (if n == a2 then b2 elseif n == b2 then a2 else nil) else nil)
			local curve = if pv and nx then turns[pv .. ">" .. n .. ">" .. nx] else nil
			if curve then
				table.move(curve, 1, #curve, #out + 1, out)
			else
				table.insert(out, pts[i])
			end
		end
		pts = out
	end
	table.insert(pts, toPos)
	-- drop a first node that is behind us (already past it on the same edge)
	if #pts >= 2 then
		local d1 = (pts[1] - fromPos).Magnitude
		local d12 = (pts[2] - pts[1]).Magnitude
		local d2 = (pts[2] - fromPos).Magnitude
		if d2 < d12 and d1 < d12 then
			table.remove(pts, 1)
		end
	end
	return pts
end

----------------------------------------------------------------------------------------
-- Traffic controls (2026-10-27, user: "Make npc cars stop at red lights and go on green, and
-- also stop and slowly turn on stop signs"). The same rules build/map/streetfurniture.lua used
-- to place the poles, so AI traffic (Shared/Traffic) obeys exactly what players see; the lights'
-- timing is ChaseConfig.Traffic.Signal (TrafficSignalController).
----------------------------------------------------------------------------------------
RoadNetwork.Signals = {} -- ([MAPS] Testing Server: no lights known for this map)
local signalIndex: { [string]: number } = {}
for i, n in RoadNetwork.Signals do
	signalIndex[n] = i
end

-- Seconds added to server time at a junction with lights (so junctions don't all switch
-- together): the poles' SignalOffset attribute.
function RoadNetwork.signalOffset(jn: string): number?
	local i = signalIndex[jn]
	return if i then (i * 7.3) % 33 else nil
end

-- The light phase of the approach into junction jn from neighbour node `from`: 0 = the axis of
-- jn's first neighbour, 1 = the crossing one (opposing approaches share a phase); the poles'
-- SignalPhase attribute.
function RoadNetwork.signalPhase(jn: string, from: string): number
	local adj = adjacency[jn]
	local c = Nodes[jn]
	local ref = flatUnit(Nodes[adj[1].node] - c)
	local d = flatUnit(Nodes[from] - c)
	return if math.abs(d:Dot(ref)) > 0.7 then 0 else 1
end

-- What controls the approach into junction jn from neighbour `from`: "signal" (lights), "stop"
-- (a stop sign: every approach without a straight-through partner at a 3+ way junction, and every
-- road or ramp end where it joins a highway) or nil.
function RoadNetwork.approachControl(jn: string, from: string): string?
	if signalIndex[jn] then
		return "signal"
	end
	local adj = adjacency[jn]
	if not adj or #adj < 3 then
		return nil
	end
	local approach, highway = nil, false
	for _, a in adj do
		if a.edge.kind == "highway" then
			highway = true
		end
		if a.node == from then
			approach = a.edge
		end
	end
	if not approach then
		return nil
	end
	if highway then
		-- (a road with slip roads merges onto the highway: no stop sign)
		return if approach.kind ~= "highway" and not RoadNetwork.isSlipSide(jn, from) then "stop" else nil
	end
	local d = flatUnit(Nodes[from] - Nodes[jn])
	for _, b in adj do
		if b.node ~= from and flatUnit(Nodes[b.node] - Nodes[jn]):Dot(d) < -0.9 then
			return nil
		end
	end
	return "stop"
end

-- How traffic may turn where a road meets a highway (2026-10-27, user: "For the intersection
-- between highway and street, cars can not go straight. instead if cars want to go out make it
-- so its an exit"; a median runs down the highways' middle): "ramps" = right in / right out only
-- (no left turns, no U-turns, nothing straight across), "bend" = the highway turns here (two
-- highways meeting at an angle with no third one; RW_W was one until the drawbridge was decked
-- over on 2026-10-27), "terminus" = the highway's traffic ends here (cars turn round; RW_D was one
-- while the drawbridge was open, so the median stopped short of it). nil = no highway.
function RoadNetwork.highwayJunction(jn: string): string?
	local hw, other = {}, 0
	for _, a in adjacency[jn] or {} do
		if a.edge.traffic then
			if a.edge.kind == "highway" then
				table.insert(hw, flatUnit(Nodes[a.node] - Nodes[jn]))
			else
				other += 1
			end
		end
	end
	if #hw == 0 then
		return nil
	elseif #hw == 1 then
		return if other > 0 then "terminus" else nil
	elseif #hw == 2 and hw[1]:Dot(hw[2]) > -0.9 then
		return "bend"
	end
	return if other > 0 or #hw > 2 then "ramps" else nil
end

-- Lanes (per direction, 1 = next to the centre line) AI traffic drives on: every lane (the
-- highways' three are one band in Shared/Traffic since 2026-10-27, user: "put highway cars in all
-- 3 lanes"; they kept lanes 2 / 3 and left lane 1 free before) except where an edge is flagged
-- trafficLanes = 1: only its outer lane (the boulevards' last stretch before a highway junction).
function RoadNetwork.trafficLanes(edge: any): { number }
	local e = toEdge(edge)
	local n = math.max(1, e.lanes // 2)
	if e.trafficLanes == 1 then
		return { n }
	end
	local out = {}
	for i = 1, n do
		out[i] = i
	end
	return out
end

-- The grass median down the highways' middle (2026-10-27, build/map/median.lua lays it; user: "in
-- the center of the highway add this boarder between the streets", then "the middle is way too
-- wide. should not be a cars length": 23 -> 9 studs): from -Half to +Half, from Start studs past
-- RW_W to TerminusPad short of RW_D on the Ring and to CoastEndPad short of RE_E on the Coast,
-- outside the Coast tunnel (+-TunnelPad). The rest of the old inner lane is an inner shoulder: its
-- dashed line at +-EdgeLine is painted solid. Lane = the middle of a carriageway (between traffic
-- lanes 2 and 3), studs from the centre line.
RoadNetwork.Median = { Half = 4.5, EdgeLine = 11, Start = 50, TerminusPad = 55, CoastEndPad = 47, TunnelPad = 40, Lane = 22 }

-- Where a car heading `dir` drives when `point` is on a highway's centre line (the median is
-- there): the middle of its own carriageway (right-hand traffic). Other roads: the point itself.
function RoadNetwork.carriagewayPoint(edge: any, point: Vector3, dir: Vector3): Vector3
	local e = if edge then toEdge(edge) else nil
	if not e or e.kind ~= "highway" then
		return point
	end
	local f = Vector3.new(dir.X, 0, dir.Z)
	if f.Magnitude < 1e-3 then
		return point
	end
	return point + f.Unit:Cross(Vector3.yAxis) * RoadNetwork.Median.Lane
end

function RoadNetwork.laneOffset(edge: any, lane: number): number
	local e = toEdge(edge)
	local w = e.width / e.lanes
	return (lane - (e.lanes + 1) / 2) * w
end

function RoadNetwork.laneForward(edge: any, lane: number): boolean
	local e = toEdge(edge)
	return lane > e.lanes / 2
end

-- CFrame on the driving surface at fraction t (0..1 from a to b) of the edge, on the lane
-- (default: the first a -> b lane), facing the lane's travel direction, rolled by the bank.
function RoadNetwork.edgeFrame(edge: any, t: number, lane: number?): CFrame
	local e = toEdge(edge)
	local l = lane or (e.lanes // 2 + 1)
	local pa, pb = Nodes[e.a], Nodes[e.b]
	local top = V(0, RoadNetwork.ROAD_TOP, 0)
	local p = pa:Lerp(pb, t) + top
	local bank = math.rad(e.bank + (e.bank2 - e.bank) * t)
	local base = CFrame.lookAt(p, p + (pb - pa)) * CFrame.Angles(0, 0, bank)
	local cf = base * CFrame.new(RoadNetwork.laneOffset(e, l), 0, 0)
	if not RoadNetwork.laneForward(e, l) then
		cf = cf * CFrame.Angles(0, math.pi, 0)
	end
	return cf
end

----------------------------------------------------------------------------------------
-- Slip roads where a road meets a highway (2026-10-27, user: "if cars want to go out make it
-- so its an exit and not an intersection between highway"). Per side (node + the road's
-- neighbour `street`, or the road's chain name `road`): the highway's curb lane leaves `exit`
-- studs before the node and curves into the road (reaching its lane `reach` studs along it);
-- the road's lane curves out and joins the curb lane `merge` studs after the node. lanes = 2:
-- both of the highway's traffic lanes turn (the Coast meeting the Ring). Lengths are capped
-- to 80 % of the edges they run on. build/map/sliproads.lua lays the asphalt along
-- slipCurves(), Shared/Traffic drives exactly those curves (and stops at no sign there), police
-- routes follow them. RW_W (the bend) and RW_D (the Ring's traffic end) keep their junctions.
----------------------------------------------------------------------------------------
-- OFF since 2026-10-27 (user: "okay some change of plans, no middle section, revert to prior map,
-- new npcs is fine"): no slip roads, roads join the highways at their junctions again (stop sign,
-- right in / right out). The sides as built: RoadNetwork.SlipRoadsBuilt; SlipRoads = SlipRoadsBuilt
-- (+ build/map/sliproads.lua) brings them back.
RoadNetwork.SlipRoads = {}
local SLIP_ROADS_BUILT = {} -- ([MAPS] Testing Server: none)

RoadNetwork.SlipRoadsBuilt = SLIP_ROADS_BUILT

-- the RoadNetwork lane number (1 = leftmost looking a -> b) of traffic lane idx (1 = next to the
-- centre line) of edge e for a car driving it toward node `to`
local function laneNumber(e: any, idx: number, to: string): number
	local half = e.lanes // 2
	return if e.b == to then half + idx else half + 1 - idx
end

-- the point / frame on lane idx of edge e, `dist` studs from its end node `at`, facing the travel
-- toward (inbound = true) or away from `at`
local function laneFrameAt(e: any, idx: number, at: string, dist: number, inbound: boolean): CFrame
	local t = math.clamp(dist / e.length, 0, 1)
	local frac = if e.b == at then 1 - t else t
	local towardNode = if inbound then at else (if e.a == at then e.b else e.a)
	return RoadNetwork.edgeFrame(e, frac, laneNumber(e, idx, towardNode))
end

local slipSpecCache: any = nil
local slipSet: { [string]: boolean } = {}
-- The sides resolved: { node, street (node), edge (to the street), exit, merge, reach (capped),
-- lanes = { {highway idx, street idx} }, inEdge / outEdge (highway edges the exit / merge run on) }.
function RoadNetwork.slipSides(): { any }
	if slipSpecCache then
		return slipSpecCache
	end
	local out = {}
	for _, spec in RoadNetwork.SlipRoads do
		local J = spec.node
		local street, eS = spec.street, nil
		for _, a in adjacency[J] or {} do
			if (street and a.node == street) or (spec.road and a.edge.road == spec.road) then
				street, eS = a.node, a.edge
				break
			end
		end
		if not eS then
			continue
		end
		local s = flatUnit(Nodes[street] - Nodes[J])
		local inEdge, outEdge = nil, nil
		for _, a in adjacency[J] do
			if a.edge ~= eS and a.edge.kind == "highway" and a.edge.traffic then
				local dIn = flatUnit(Nodes[J] - Nodes[a.node]) -- driving toward J on it
				if s:Dot(dIn:Cross(Vector3.yAxis)) > 0.2 then
					inEdge = a.edge -- the street is on that carriageway's right: it exits here
				end
				local dOut = flatUnit(Nodes[a.node] - Nodes[J])
				if s:Dot(dOut:Cross(Vector3.yAxis)) > 0.2 then
					outEdge = a.edge -- leaving J with the street on its right: it merges here
				end
			end
		end
		if not inEdge or not outEdge then
			continue
		end
		local cap = function(v: number, e: any): number
			return math.min(v, e.length * 0.8 - 2)
		end
		local sLanes = RoadNetwork.trafficLanes(eS)
		local lanePairs = {}
		if spec.lanes == 2 then
			for _, i in sLanes do
				table.insert(lanePairs, { i, i })
			end
		else
			table.insert(lanePairs, { 3, sLanes[#sLanes] })
		end
		local side = {
			node = J,
			street = street,
			edge = eS,
			inEdge = inEdge,
			outEdge = outEdge,
			exit = cap(spec.exit, inEdge),
			merge = cap(spec.merge, outEdge),
			reach = cap(spec.reach, eS),
			lanes = lanePairs,
		}
		table.insert(out, side)
		slipSet[J .. "|" .. street] = true
	end
	slipSpecCache = out
	return out
end

-- Is the road from `from` into junction jn a slip-road side (no stop sign: it merges)?
function RoadNetwork.isSlipSide(jn: string, from: string): boolean
	RoadNetwork.slipSides()
	return slipSet[jn .. "|" .. from] == true
end

-- A Bezier from p0 (heading d0) to p3 (heading d3), its handles from where the two headings'
-- lines cross (a circle-like curve that never bulges toward the median); points every ~3 studs.
local function slipBezier(p0: Vector3, d0: Vector3, p3: Vector3, d3: Vector3): { Vector3 }
	local f0, f3 = flatUnit(d0), flatUnit(d3)
	local chord = (p3 - p0).Magnitude
	local h0, h3 = chord * 0.5, chord * 0.5
	local den = f0.X * f3.Z - f0.Z * f3.X
	if math.abs(den) > 0.05 then
		-- p0 + f0 * s = p3 - f3 * u (Cramer's rule on f0 * s + f3 * u = p3 - p0)
		local dx, dz = p3.X - p0.X, p3.Z - p0.Z
		local sAlong = (dx * f3.Z - dz * f3.X) / den
		local uAlong = (f0.X * dz - f0.Z * dx) / den
		if sAlong > 0 and uAlong > 0 then
			h0, h3 = sAlong * 0.55, uAlong * 0.55
		end
	end
	local c1, c2 = p0 + f0 * h0, p3 - f3 * h3
	local n = math.clamp(math.ceil(chord / 3), 4, 60)
	local pts = {}
	for k = 0, n do
		local t = k / n
		local q = 1 - t
		local p = p0 * (q * q * q) + c1 * (3 * q * q * t) + c2 * (3 * q * t * t) + p3 * (t * t * t)
		pts[k + 1] = Vector3.new(p.X, p0.Y + (p3.Y - p0.Y) * t, p.Z)
	end
	return pts
end

local slipCurveCache: any = nil
-- Every slip road's centre line: { node, street, kind = "exit" | "merge", hw (highway lane idx),
-- st (road lane idx), fromEdge / toEdge, pts = { Vector3 } (lane end -> lane start, every ~3
-- studs), width (studs of asphalt) }.
function RoadNetwork.slipCurves(): { any }
	if slipCurveCache then
		return slipCurveCache
	end
	local out = {}
	for _, side in RoadNetwork.slipSides() do
		local J = side.node
		for _, pr in side.lanes do
			local hw, st = pr[1], pr[2]
			-- exit: highway lane (inEdge, toward J, `exit` out) -> road lane (away from J, `reach` out)
			local a = laneFrameAt(side.inEdge, hw, J, side.exit, true)
			local b = laneFrameAt(side.edge, st, J, side.reach, false)
			table.insert(out, {
				node = J, street = side.street, kind = "exit", hw = hw, st = st,
				fromEdge = side.inEdge, toEdge = side.edge,
				pts = slipBezier(a.Position, a.LookVector, b.Position, b.LookVector), width = 14,
			})
			-- merge: road lane (toward J, `reach` out) -> highway lane (outEdge, away from J, `merge` out)
			local c = laneFrameAt(side.edge, st, J, side.reach, true)
			local d = laneFrameAt(side.outEdge, hw, J, side.merge, false)
			table.insert(out, {
				node = J, street = side.street, kind = "merge", hw = hw, st = st,
				fromEdge = side.edge, toEdge = side.outEdge,
				pts = slipBezier(c.Position, c.LookVector, d.Position, d.LookVector), width = 14,
			})
		end
	end
	slipCurveCache = out
	return out
end

local slipTurnCache: any = nil
-- The slip roads as turns for routes: "came from>junction>going to" -> the curve's points (on a
-- side where two lanes turn, the curb lane's curve).
function RoadNetwork.slipTurns(): { [string]: { Vector3 } }
	if slipTurnCache then
		return slipTurnCache
	end
	local out = {}
	for _, c in RoadNetwork.slipCurves() do
		local J = c.node
		local fromFar = if c.fromEdge.a == J then c.fromEdge.b else c.fromEdge.a
		local toFar = if c.toEdge.a == J then c.toEdge.b else c.toEdge.a
		local key = fromFar .. ">" .. J .. ">" .. toFar
		if not out[key] or c.hw == 3 then
			out[key] = c.pts
		end
	end
	slipTurnCache = out
	return out
end

-- Stats for reports.
function RoadNetwork.stats(): { [string]: number }
	local n, len = 0, 0
	for _ in Nodes do
		n += 1
	end
	local byKind = {}
	for _, e in Edges do
		len += e.length
		byKind[e.kind] = (byKind[e.kind] or 0) + e.length
	end
	return { nodes = n, edges = #Edges, length = len, highway = byKind.highway or 0, road = byKind.road or 0, dirt = byKind.dirt or 0 }
end

return RoadNetwork
