--!strict
-- RoadNetwork: the town's roads as data. The map builder lays asphalt from this,
-- the GPS draws routes on it and the AI buddy drives along it, so all three can
-- never disagree. Ground level is Y = 0 (road surface sits at ROAD_TOP).

local RoadNetwork = {}

RoadNetwork.ROAD_WIDTH = 36
RoadNetwork.SIDEWALK = 10
RoadNetwork.ROAD_TOP = 0.4
RoadNetwork.LANE_OFFSET = 9 -- centre of a lane from the road centre line

local V = Vector3.new

RoadNetwork.Nodes = {
	A1 = V(-420, 0, -360), B1 = V(-160, 0, -360), V1 = V(-30, 0, -360), C1 = V(100, 0, -360), D1 = V(360, 0, -360),
	A2 = V(-420, 0, -110), B2 = V(-160, 0, -110), C2 = V(100, 0, -110), D2 = V(360, 0, -110),
	A3 = V(-420, 0, 140), B3 = V(-160, 0, 140), C3 = V(100, 0, 140), D3 = V(360, 0, 140),
	A4 = V(-420, 0, 390), B4 = V(-160, 0, 390), C4 = V(100, 0, 390), D4 = V(360, 0, 390),
	VG = V(-30, 0, -470), -- the Glam Gala venue gate
}

-- kind: "road" (asphalt) or "dirt" (bumpy shortcut through the park)
RoadNetwork.Edges = {
	{ "A1", "B1" }, { "B1", "V1" }, { "V1", "C1" }, { "C1", "D1" },
	{ "A2", "B2" }, { "B2", "C2" }, { "C2", "D2" },
	{ "A3", "B3" }, { "B3", "C3" }, { "C3", "D3" },
	{ "A4", "B4" }, { "B4", "C4" }, { "C4", "D4" },
	{ "A1", "A2" }, { "A2", "A3" }, { "A3", "A4" },
	{ "B1", "B2" }, { "B2", "B3" }, { "B3", "B4" },
	{ "C1", "C2" }, { "C2", "C3" }, { "C3", "C4" },
	{ "D1", "D2" }, { "D2", "D3" }, { "D3", "D4" },
	{ "V1", "VG" },
	{ "B2", "C3", kind = "dirt" },
}

-- Speed bumps: fraction t along an edge (from the first node). They are real
-- geometry, so the car actually hops — and the passenger's brush jumps.
RoadNetwork.Bumps = {
	{ "C2", "D2", 0.62 },
	{ "D2", "D3", 0.5 },
	{ "A2", "B2", 0.45 },
	{ "B4", "C4", 0.5 },
	{ "B1", "B2", 0.55 },
	{ "C3", "D3", 0.3 },
}

local adjacency: { [string]: { { node: string, cost: number } } } = {}
for _, e in RoadNetwork.Edges do
	local a, b = e[1], e[2]
	local len = (RoadNetwork.Nodes[a] - RoadNetwork.Nodes[b]).Magnitude
	local cost = if e.kind == "dirt" then len * 1.6 else len
	adjacency[a] = adjacency[a] or {}
	adjacency[b] = adjacency[b] or {}
	table.insert(adjacency[a], { node = b, cost = cost })
	table.insert(adjacency[b], { node = a, cost = cost })
end
RoadNetwork.Adjacency = adjacency

function RoadNetwork.edgeKind(a: string, b: string): string
	for _, e in RoadNetwork.Edges do
		if (e[1] == a and e[2] == b) or (e[1] == b and e[2] == a) then
			return e.kind or "road"
		end
	end
	return "road"
end

function RoadNetwork.nearestNode(pos: Vector3): string
	local best, bestD = "A1", math.huge
	for name, p in RoadNetwork.Nodes do
		local d = (Vector3.new(pos.X, 0, pos.Z) - p).Magnitude
		if d < bestD then
			best, bestD = name, d
		end
	end
	return best
end

-- Closest point on any edge (for GPS start / AI recovery). Returns point, edge a, edge b.
function RoadNetwork.nearestOnRoad(pos: Vector3): (Vector3, string, string)
	local flat = Vector3.new(pos.X, 0, pos.Z)
	local bestP, bestD, ba, bb = flat, math.huge, "A1", "B1"
	for _, e in RoadNetwork.Edges do
		local p1, p2 = RoadNetwork.Nodes[e[1]], RoadNetwork.Nodes[e[2]]
		local d = p2 - p1
		local t = math.clamp((flat - p1):Dot(d) / d:Dot(d), 0, 1)
		local q = p1 + d * t
		local dist = (flat - q).Magnitude
		if dist < bestD then
			bestP, bestD, ba, bb = q, dist, e[1], e[2]
		end
	end
	return bestP, ba, bb
end

-- A* over the node graph. Returns a list of node names (inclusive) or nil.
function RoadNetwork.path(from: string, to: string): { string }?
	if from == to then
		return { from }
	end
	local nodes = RoadNetwork.Nodes
	local open = { [from] = true }
	local came: { [string]: string } = {}
	local g: { [string]: number } = { [from] = 0 }
	local function h(n: string): number
		return (nodes[n] - nodes[to]).Magnitude
	end
	while next(open) do
		local current, bestF = nil, math.huge
		for n in open do
			local f = g[n] + h(n)
			if f < bestF then
				current, bestF = n, f
			end
		end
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
		for _, link in adjacency[current] or {} do
			local tentative = g[current] + link.cost
			if g[link.node] == nil or tentative < g[link.node] then
				came[link.node] = current
				g[link.node] = tentative
				open[link.node] = true
			end
		end
	end
	return nil
end

-- A list of world points (lane-centre, right-hand side) from a position to a target point.
function RoadNetwork.route(fromPos: Vector3, toPos: Vector3): { Vector3 }
	local _, a1, b1 = RoadNetwork.nearestOnRoad(fromPos)
	local _, a2, b2 = RoadNetwork.nearestOnRoad(toPos)
	-- pick the best pair of entry/exit nodes
	local bestList, bestLen = nil, math.huge
	for _, s in { a1, b1 } do
		for _, t in { a2, b2 } do
			local p = RoadNetwork.path(s, t)
			if p then
				local len = (RoadNetwork.Nodes[s] - Vector3.new(fromPos.X, 0, fromPos.Z)).Magnitude
				for i = 1, #p - 1 do
					len += (RoadNetwork.Nodes[p[i]] - RoadNetwork.Nodes[p[i + 1]]).Magnitude
				end
				len += (RoadNetwork.Nodes[t] - Vector3.new(toPos.X, 0, toPos.Z)).Magnitude
				if len < bestLen then
					bestLen, bestList = len, p
				end
			end
		end
	end
	local pts = {}
	for _, n in bestList or {} do
		table.insert(pts, RoadNetwork.Nodes[n])
	end
	table.insert(pts, Vector3.new(toPos.X, 0, toPos.Z))
	-- drop a first node that is behind us (we are already past it on the same edge)
	if #pts >= 2 then
		local flat = Vector3.new(fromPos.X, 0, fromPos.Z)
		local d1 = (pts[1] - flat).Magnitude
		local d12 = (pts[2] - pts[1]).Magnitude
		local d2 = (pts[2] - flat).Magnitude
		if d2 < d12 and d1 < d12 then
			table.remove(pts, 1)
		end
	end
	return pts
end

return RoadNetwork
