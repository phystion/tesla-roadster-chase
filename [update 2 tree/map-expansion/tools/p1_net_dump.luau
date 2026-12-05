--!nocheck
-- tools/p1_net_dump.luau (contract P1, 2026-11-24; PEDS EVERYWHERE 2026-11-24): the game's own RoadNetwork module
-- (src/Shared/RoadNetwork.lua, read only) loaded offline in Lune through tools/z2_harness.luau (read only), dumped as
-- plain tables for the Python geometry tools: nodes, edges (with their chain), chains, lights, highway junctions,
-- slip sides.  lune run tools/p1_net_dump.luau [RoadNetwork path] [out json]
local H = require("./z2_harness")
local fs, serde, process = H.fs, H.serde, H.process

local path = process.args[1] or (H.ROOT .. "src/Shared/RoadNetwork.lua")
local out = process.args[2] or (H.WORK .. "tools/p1_data/net.json")
local RN = H.roadNetwork(H.read(path))

local nodes = {}
for name, p in RN.Nodes do
	nodes[name] = { p.X, p.Y, p.Z }
end
local chainOf = {}
local chains = {}
for ci, c in RN.Chains do
	table.insert(chains, { name = c.name, nodes = c.nodes, kind = c.kind, width = c.width, lanes = c.lanes, flyover = c.flyover == true, sidewalk = c.sidewalk, district = c.district })
end
local edges = {}
for _, e in RN.Edges do
	table.insert(edges, { a = e.a, b = e.b, road = e.road, kind = e.kind, width = e.width, lanes = e.lanes, traffic = e.traffic, length = e.length, index = e.index })
end
local hj = {}
local ctl = {}
for name in RN.Nodes do
	local k = RN.highwayJunction(name)
	if k then
		hj[name] = k
	end
end
local slips = {}
for _, s in RN.slipSides() do
	table.insert(slips, { node = s.node, street = s.street, edge = s.edge.index, reach = s.reach })
end
local sig = {}
for _, n in RN.Signals do
	table.insert(sig, n)
end
fs.writeFile(out, serde.encode("json", { nodes = nodes, edges = edges, chains = chains, highwayJunction = hj, slips = slips, signals = sig, SIDEWALK = RN.SIDEWALK, ROAD_TOP = RN.ROAD_TOP }))
print(("nodes %d edges %d chains %d slips %d signals %d -> %s"):format(#(function() local t = {} for k in nodes do table.insert(t, k) end return t end)(), #edges, #chains, #slips, #sig, out))
