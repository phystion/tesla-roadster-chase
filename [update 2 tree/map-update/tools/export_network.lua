-- map-update/tools/export_network.lua: READ ONLY. Posts a RoadNetwork as JSON to the receiver.
--   _G.MU_Export = { url = <module url>, name = "network.json" }
-- Defaults: the copy's module from disk (map-update/src/ReplicatedStorage/Shared/RoadNetwork.lua) -> network.json
local HttpService = game:GetService("HttpService")
local o = _G.MU_Export or {}
local url = o.url or "http://127.0.0.1:58761/%5Bupdate%202%20tree/map-update/src/ReplicatedStorage/Shared/RoadNetwork.lua"
local name = o.name or "network.json"
local src = HttpService:GetAsync(url, true)
local fn, err = loadstring(src, "=RoadNetwork")
assert(fn, err)
local RN = fn()
local out = { nodes = {}, edges = {}, chains = {} }
for n, p in RN.Nodes do
	out.nodes[n] = { math.round(p.X * 100) / 100, math.round(p.Y * 100) / 100, math.round(p.Z * 100) / 100 }
end
for i, e in RN.Edges do
	out.edges[i] = { a = e.a, b = e.b, kind = e.kind, lanes = e.lanes, width = e.width, speed = e.speed, bank = e.bank, bank2 = e.bank2,
		traffic = e.traffic, road = e.road, trafficLanes = e.trafficLanes, tunnel = e.tunnel, new = e.new }
end
for i, c in RN.Chains do
	out.chains[i] = { name = c.name, nodes = c.nodes, kind = c.kind, width = c.width, lanes = c.lanes, flyover = c.flyover, sidewalk = c.sidewalk,
		district = c.district, closed = c.closed, new = c.new, style = c.style }
end
local wb = RN.WorldBounds
out.bounds = { wb.min.X, wb.min.Y, wb.min.Z, wb.max.X, wb.max.Y, wb.max.Z }
out.stats = RN.stats()
local function plain(v: any, depth: number): any
	if typeof(v) == "Vector3" then
		return { v.X, v.Y, v.Z }
	elseif type(v) == "table" and depth < 8 then
		local t = {}
		for k, x in v do
			local p = plain(x, depth + 1)
			if p ~= nil then
				t[if type(k) == "number" then k else tostring(k)] = p
			end
		end
		return t
	elseif type(v) == "number" or type(v) == "string" or type(v) == "boolean" then
		return v
	end
	return nil
end
if RN.Expansion then
	out.expansion = plain(RN.Expansion, 0)
end
for i, e in RN.Edges do
	out.edges[i].deck = e.deck
end
local body = HttpService:JSONEncode(out)
local ok, res = pcall(function()
	return HttpService:PostAsync("http://127.0.0.1:58763/" .. name, body, Enum.HttpContentType.ApplicationJson)
end)
return string.format("export %s: %d bytes, post %s %s; nodes %d edges %d length %.0f", name, #body, tostring(ok), tostring(res), out.stats.nodes, out.stats.edges, out.stats.length)
