-- map-update/tools/export_rail.lua: READ ONLY. Posts the copy's RailLine (from disk) as JSON to the receiver (rail.json).
local HttpService = game:GetService("HttpService")
local src = HttpService:GetAsync("http://127.0.0.1:58761/%5Bupdate%202%20tree/map-update/src/ReplicatedStorage/Shared/RailLine.lua", true)
local fn, err = loadstring(src, "=RailLine")
assert(fn, err)
local RL = fn()
local function v(p: Vector3)
	return { math.round(p.X * 100) / 100, math.round(p.Y * 100) / 100, math.round(p.Z * 100) / 100 }
end
local out = { points = {}, dist = RL.Dist, length = RL.Length, gauge = RL.Gauge, stations = {}, tunnels = {}, crossings = {}, viaduct = RL.Viaduct }
for i, p in RL.Points do
	out.points[i] = v(p)
end
for i, s in RL.Stations do
	out.stations[i] = { name = s.name, d = s.d, pos = v(s.pos), side = s.side, length = s.length, width = s.width }
end
for i, t in RL.Tunnels do
	out.tunnels[i] = { name = t.name, d0 = t.d0, d1 = t.d1, a = v(t.a), b = v(t.b) }
end
for i, c in RL.Crossings do
	out.crossings[i] = { kind = c.kind, name = c.name, road = c.road, d = c.d, pos = v(c.pos) }
end
local body = HttpService:JSONEncode(out)
local ok, res = pcall(function()
	return HttpService:PostAsync("http://127.0.0.1:58763/rail.json", body, Enum.HttpContentType.ApplicationJson)
end)
return string.format("rail.json: %d bytes, post %s %s; %d points, length %.1f", #body, tostring(ok), tostring(res), #RL.Points, RL.Length)
