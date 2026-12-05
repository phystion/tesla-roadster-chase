--!nocheck
-- tools/f2_net.luau (contract F2, offline, Lune 0.10.5): the game's road data as the place's builders read it
-- (src/Shared/RoadNetwork.lua, a pure module, loaded the way tools/x_lib.luau loads it) written out as JSON for the F2
-- geometry checks (tools/f2_geom.py): every node, edge and chain, every slip side as RoadNetwork.slipSides() resolves it
-- and every slip curve (RoadNetwork.slipCurves(): the exact lines build/map/sliproads.lua lays and Shared/Traffic drives).
-- Read only; writes one file.
--   lune run tools/f2_net.luau <out.json>
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local M = require("./f2_env")
local out = process.args[1] or "f2_net.json"

local RN = M.roads()
local function v(p)
	return { p.X, p.Y, p.Z }
end
local function e(edge)
	return { a = edge.a, b = edge.b, kind = edge.kind, width = edge.width, lanes = edge.lanes, road = edge.road,
		traffic = edge.traffic, index = edge.index, length = RN.edgeLength(edge) }
end
local nodes = {}
for name, p in RN.Nodes do
	nodes[name] = v(p)
end
local edges = {}
for _, edge in RN.Edges do
	table.insert(edges, e(edge))
end
local chains = {}
for _, ch in RN.Chains do
	table.insert(chains, { name = ch.name, nodes = ch.nodes, kind = ch.kind, width = ch.width, lanes = ch.lanes,
		flyover = ch.flyover, district = ch.district })
end
local sides = {}
for i, s in RN.slipSides() do
	local lanes = {}
	for _, pr in s.lanes do
		table.insert(lanes, { pr[1], pr[2] })
	end
	table.insert(sides, { i = i, node = s.node, street = s.street, edge = e(s.edge), inEdge = e(s.inEdge), outEdge = e(s.outEdge),
		exit = s.exit, merge = s.merge, reach = s.reach, lanes = lanes, J = v(RN.Nodes[s.node]), S = v(RN.Nodes[s.street]) })
end
local curves = {}
for _, c in RN.slipCurves() do
	local pts = {}
	for _, p in c.pts do
		table.insert(pts, v(p))
	end
	table.insert(curves, { node = c.node, street = c.street, kind = c.kind, hw = c.hw, st = c.st, width = c.width, pts = pts,
		fromEdge = e(c.fromEdge), toEdge = e(c.toEdge) })
end
local specs = {}
for _, sp in RN.SlipRoads do
	table.insert(specs, { node = sp.node, street = sp.street, road = sp.road, exit = sp.exit, merge = sp.merge, reach = sp.reach })
end
local doc = { ROAD_TOP = RN.ROAD_TOP, nodes = nodes, edges = edges, chains = chains, sides = sides, curves = curves, specs = specs,
	WorldBounds = RN.WorldBounds and { v(RN.WorldBounds.min or RN.WorldBounds[1]), v(RN.WorldBounds.max or RN.WorldBounds[2]) } or nil }
fs.writeFile(out, serde.encode("json", doc, false))
print(("f2_net: %d nodes, %d edges, %d chains, %d slip specs, %d sides resolved, %d curves -> %s"):format(
	(function() local n = 0 for _ in nodes do n += 1 end return n end)(), #edges, #chains, #specs, #sides, #curves, out))
