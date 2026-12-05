-- wip diag (traffic agent, 2026-10-27): geometry of a slip transition vs a nearby straight one.
-- Loads src modules over HTTP like test_plan.lua; returns the closest approach of the two
-- turn records' polylines (the part the conflict check samples) and where it is.
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local BASE = "http://127.0.0.1:58761/src/Shared/"
local function load(name, deps)
	local fn = assert(loadstring(HS:GetAsync(BASE .. name .. ".lua", true), "=" .. name))
	local env = setmetatable({
		script = { Parent = { WaitForChild = function(_, n) return { __fake = n } end } },
		require = function(m)
			if type(m) == "table" and m.__fake then return assert(deps[m.__fake]) end
			return require(m)
		end,
	}, { __index = getfenv(0) })
	setfenv(fn, env)
	return fn()
end
local ChaseConfig = load("ChaseConfig", {})
local RN = load("RoadNetwork", {})
local Traffic = load("Traffic", { ChaseConfig = ChaseConfig, TrafficCars = require(Shared.TrafficCars), TrafficAtlases = require(Shared.TrafficAtlases) })
local g = Traffic.graph(RN)
-- populate g.lanes via any geometry build
local any
local out = {}
local function laneOf(from, to, idx)
	for _, l in g.lanes do
		if l.from == from and l.to == to and l.idx == idx then return l end
	end
end
-- first call to fill g.lanes: a dummy 1-lane build on the first lane we can find
Traffic._buildGeom(g, { (function()
	local key
	for k, e in g.edges do
		if e.traffic and e.len > 4 then key = e.i * 64 + 32 + 1 break end
	end
	return key
end)() })
local function poly(a, b)
	local G = Traffic._buildGeom(g, { a.key, b.key })
	local tr = G.trans[1]
	local pts = {}
	local s0 = G.cs[tr.ref] - 16
	local s1 = G.cs[tr.last] + 16
	for i = 1, G.nV do
		if G.cs[i] >= s0 and G.cs[i] <= s1 then
			table.insert(pts, Vector3.new(G.px[i], G.py[i], G.pz[i]))
		end
	end
	return pts, a, b
end
local cases = _G.SlipDiagCases or {
	{ { "C169", "CO_HS", 3 }, { "CO_HS", "EV57", 1 }, { "C169", "CO_HS", 2 }, { "CO_HS", "C167", 2 } },
	{ { "EV02", "RE_HS", 1 }, { "RE_HS", "R062", 3 }, { "R064", "RE_HS", 2 }, { "RE_HS", "R062", 2 } },
	{ { "SK02", "CO_SK", 1 }, { "CO_SK", "C179", 3 }, { "C177", "CO_SK", 2 }, { "CO_SK", "C179", 2 } },
}
for _, cs in cases do
	local a1, b1 = laneOf(table.unpack(cs[1])), laneOf(table.unpack(cs[2]))
	local a2, b2 = laneOf(table.unpack(cs[3])), laneOf(table.unpack(cs[4]))
	if not (a1 and b1 and a2 and b2) then
		table.insert(out, "missing lane in case " .. cs[1][2])
		continue
	end
	local p1 = poly(a1, b1)
	local p2 = poly(a2, b2)
	local best, bp, bq = math.huge, nil, nil
	local function dense(p)
		local d = {}
		for i = 1, #p - 1 do
			local n = math.max(1, math.ceil((p[i + 1] - p[i]).Magnitude))
			for k = 0, n - 1 do table.insert(d, p[i]:Lerp(p[i + 1], k / n)) end
		end
		table.insert(d, p[#p])
		return d
	end
	local d1, d2 = dense(p1), dense(p2)
	for _, x in d1 do
		for _, y in d2 do
			local dd = ((x - y) * Vector3.new(1, 0, 1)).Magnitude
			if dd < best then best, bp, bq = dd, x, y end
		end
	end
	table.insert(out, string.format("%s: slip lane a ends (%.1f, %.1f) slip=%s, curve %s; b starts (%.1f, %.1f); straight a ends (%.1f, %.1f), b starts (%.1f, %.1f); closest %.2f at (%.1f, %.1f) vs (%.1f, %.1f); poly1 %d pts first (%.1f,%.1f) last (%.1f,%.1f)",
		cs[1][2], a1.p1.X, a1.p1.Z, tostring(a1.slip and a1.slip.toKey == b1.key), a1.slip and string.format("(%.1f,%.1f)->(%.1f,%.1f)", a1.slip.curve.pts[1].X, a1.slip.curve.pts[1].Z, a1.slip.curve.pts[#a1.slip.curve.pts].X, a1.slip.curve.pts[#a1.slip.curve.pts].Z) or "-",
		b1.p0.X, b1.p0.Z, a2.p1.X, a2.p1.Z, b2.p0.X, b2.p0.Z, best, bp.X, bp.Z, bq.X, bq.Z, #p1, p1[1].X, p1[1].Z, p1[#p1].X, p1[#p1].Z))
end
return table.concat(out, "\n")
