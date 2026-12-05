-- wip/traffic-2026-10-27/lanes3/diag_uturns.lua (traffic session): where street cars turn round
-- at a highway (2026-10-27 bands), how far each U-turn stays outside the highway's edge, and
-- cars per road kind at t = 0. Read-only. _G.TrafficTestBase picks the module folder.
local HS = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BASE = _G.TrafficTestBase or "http://127.0.0.1:58761/wip/traffic-2026-10-27/lanes3/src/Shared/"
local function load(name, deps)
	local fn = assert(loadstring(HS:GetAsync(BASE .. name .. ".lua", true), "=" .. name))
	setfenv(fn, setmetatable({
		script = { Parent = { WaitForChild = function(_, n)
			return { __fake = n }
		end } },
		require = function(m)
			if type(m) == "table" and m.__fake then
				return assert(deps[m.__fake])
			end
			return require(m)
		end,
	}, { __index = getfenv(0) }))
	return fn()
end
local ChaseConfig = load("ChaseConfig", {})
local RN = load("RoadNetwork", {})
local Traffic = load("Traffic", { ChaseConfig = ChaseConfig, TrafficCars = require(Shared.TrafficCars), TrafficAtlases = require(Shared.TrafficAtlases) })
local wire = Traffic.build(RN)
local plan = Traffic.inflate(RN, wire)
local g = Traffic.graph(RN)
local out = {}
-- distance from p to the nearest highway centre line (flat), minus its half width = outside its edge
local function outside(p)
	local best = math.huge
	for _, e in g.edges do
		if e.kind == "highway" then
			local a, b = g.nodes[e.a], g.nodes[e.b]
			local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			local t = math.clamp(((p.X - a.X) * d.X + (p.Z - a.Z) * d.Z) / math.max(1e-6, d.X * d.X + d.Z * d.Z), 0, 1)
			local q = a + (b - a) * t
			best = math.min(best, Vector3.new(p.X - q.X, 0, p.Z - q.Z).Magnitude - e.width / 2)
		end
	end
	return best
end
local seen = {}
for ti, tour in plan.tours do
	for k, tr in tour.trans do
		local a, b = tr.inLane, tr.outLane
		if a and b and a.edge == b.edge and g.hwj[tr.node] then
			local key = tr.node .. "<" .. (if a.from == tr.node then a.to else a.from)
			if not seen[key] then
				seen[key] = true
				local worst = math.huge
				for i = tr.first, tr.last - 1 do
					worst = math.min(worst, outside(Vector3.new(tour.px[i], tour.py[i], tour.pz[i])))
				end
				table.insert(out, string.format("U-turn at %s (%s) from %s: %s lane %d, lane %.0f studs long; its path stays %.1f studs outside the highway edge (car nose ~8 less)", tr.node, g.hwj[tr.node], a.from, a.edge.kind, a.idx, a.len, worst))
			end
		end
	end
end
table.sort(out)
local perKind, cars = {}, 0
for _, car in plan.cars do
	local cf = Traffic.state(car, 0)
	local _, e = Traffic.nearestOnRoad(g, cf.Position)
	if e then
		perKind[e.kind] = (perKind[e.kind] or 0) + 1
	end
	cars += 1
end
local parts = {}
for k, n in perKind do
	table.insert(parts, k .. " " .. n)
end
table.sort(parts)
table.insert(out, 1, string.format("%d cars; by road kind at t=0: %s", cars, table.concat(parts, ", ")))
return table.concat(out, "\n")
