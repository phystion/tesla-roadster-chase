--!nocheck
-- Contract X, offline: everything the side-road design reads, as one JSON file and two binary grids, from the standing
-- layouts (south, main, west, east, sky) and the game's road data in src.
--   lune run x_dump.luau <out folder>
-- <out>/world.json: per region its chains (name, kind, width, lanes, flags, pts, nodes), slips, grids' boxes, spots,
--   land outline; the road data's nodes and edges; the quest spots, course points and zones (src Missions/Places).
-- <out>/land32.f32: for x -19,200 .. 24,192 and z -10,304 .. 10,720 every 32 studs (1357 x 658, x fastest): the least
--   signed shore distance over the four lands (negative on land); <out>/height32.f32: the ground's height there (the
--   region whose land it is: its W.height), the sea floor elsewhere; <out>/region32.u8: 0 sea, 1 south, 2 main, 3 west,
--   4 east.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local L = require("./x_lib")
local out = process.args[1]
assert(out, "lune run x_dump.luau <out folder>")
local t0 = os.clock()
local REG = { "south", "main", "west", "east", "sky" }
local W = {}
for _, r in REG do
	W[r] = L.load(r)
	print(("%s loaded (%.1f s)"):format(r, os.clock() - t0))
end
local function v3(p) return { p.X, p.Y, p.Z } end
local world = { regions = {}, roads = {}, places = {} }
for _, r in REG do
	local w = W[r]
	local chains = {}
	for _, ch in w.Chains do
		local pts = {}
		for i, p in ch.pts do pts[i] = v3(p) end
		table.insert(chains, { name = ch.name, kind = ch.kind, width = ch.width, lanes = ch.lanes, raised = ch.raised == true, piers = ch.piers == true,
			pierStep = ch.pierStep, traffic = ch.traffic ~= false, closed = ch.closed == true, trim0 = ch.trim0, trim1 = ch.trim1, root = ch.root,
			district = ch.district, pts = pts, nodes = ch.nodes, lowStart = ch.lowStart == true })
	end
	local grids = {}
	for _, g in w.Grids or {} do
		table.insert(grids, { tag = g.tag, prefix = g.prefix, box = g.box, paved = g.paved })
	end
	local spots = {}
	for _, s in w.Spots or {} do table.insert(spots, { s[1], v3(s[2]) }) end
	local slips = {}
	for _, s in w.Slips or {} do table.insert(slips, { node = s.node, street = s.street, road = s.road }) end
	local land = w.Land or w.Island
	world.regions[r] = { chains = chains, grids = grids, spots = spots, slips = slips, bounds = w.Bounds,
		land = if land then { corners = land.corners, round = land.round } else nil, existing = w.Existing }
end
print(("chains dumped (%.1f s)"):format(os.clock() - t0))
-- the road data as built
local RN = L.roads()
local nodes = {}
for n, p in RN.Nodes do nodes[n] = v3(p) end
local edges = {}
for _, e in RN.Edges do
	table.insert(edges, { e.a, e.b, e.kind, e.width, e.traffic, e.road, e.lanes })
end
world.roads = { nodes = nodes, edges = edges, signals = RN.Signals, slips = RN.SlipRoads, bounds = { v3(RN.WorldBounds.min), v3(RN.WorldBounds.max) } }
print(("road data: %d edges (%.1f s)"):format(#edges, os.clock() - t0))
-- the quest places (data only)
do
	local src = string.gsub(fs.readFile(L.ROOT .. "src/Shared/Missions/Places.lua"), "\r", "")
	local ok, P = pcall(function()
		return luau.load(src, { debugName = "Places", environment = L.envOf() })()
	end)
	if ok and type(P) == "table" then
		local spots = {}
		for id, s in P.Spots or {} do
			local cf = s.cf
			if typeof(cf) == "CFrame" then spots[id] = v3(cf.Position) end
		end
		local courses = {}
		for id, c in P.Courses or {} do
			local pts = {}
			for _, p in c.points or {} do
				if typeof(p) == "Vector3" then table.insert(pts, v3(p)) elseif typeof(p) == "CFrame" then table.insert(pts, v3(p.Position)) end
			end
			local st = c.start
			courses[id] = { points = pts, start = if typeof(st) == "CFrame" then v3(st.Position) elseif typeof(st) == "Vector3" then v3(st) else nil }
		end
		local zones = {}
		for id, z in P.Zones or {} do
			if typeof(z.cf) == "CFrame" then zones[id] = { c = v3(z.cf.Position), size = if typeof(z.size) == "Vector3" then v3(z.size) else nil } end
		end
		world.places = { spots = spots, courses = courses, zones = zones }
		print("places: read")
	else
		print("places: NOT read: " .. tostring(P))
	end
end
fs.writeFile(out .. "/world.json", serde.encode("json", world, false))
-- the grids
local X0, Z0, STEP, NX, NZ = -19200, -10304, 32, 1357, 658
local land = buffer.create(NX * NZ * 4)
local height = buffer.create(NX * NZ * 4)
local region = buffer.create(NX * NZ)
local LANDS = { "south", "main", "west", "east" }
local n = 0
for k = 0, NZ - 1 do
	local z = Z0 + STEP * k
	for i = 0, NX - 1 do
		local x = X0 + STEP * i
		local best, who = math.huge, 0
		for ri, r in LANDS do
			local d = W[r].sdf(x, z)
			if d < best then best, who = d, ri end
		end
		local idx = k * NX + i
		buffer.writef32(land, idx * 4, best)
		local h = -22
		if best < 150 then
			h = (W[LANDS[who]].height(x, z))
		end
		buffer.writef32(height, idx * 4, h)
		buffer.writeu8(region, idx, if best <= 0 then who else 0)
		n += 1
	end
	if k % 100 == 0 then print(("grid row %d / %d (%.1f s)"):format(k, NZ, os.clock() - t0)) end
end
fs.writeFile(out .. "/land32.f32", buffer.tostring(land))
fs.writeFile(out .. "/height32.f32", buffer.tostring(height))
fs.writeFile(out .. "/region32.u8", buffer.tostring(region))
print(("done: %d grid points, %.1f s"):format(n, os.clock() - t0))
