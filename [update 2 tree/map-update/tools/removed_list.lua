-- map-update/tools/removed_list.lua: READ ONLY. Lists what 00_clear.lua / 40_edge.lua moved to
-- ServerStorage.MapUpdateRemoved (nothing was destroyed), with why each prop was in the way, and posts the list to the
-- receiver as removed_props.txt (copy it to map-update/removed_props.txt).
local G = ...
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local RN = G.roads()
local W = G.load("build/world.lua", G)
local RL = G.load("src/ReplicatedStorage/Shared/RailLine.lua")
local XP = RN.Expansion
local N = RN.Nodes
local root = ServerStorage:FindFirstChild("MapUpdateRemoved")
assert(root, "nothing removed")
local lines = {}
local counts = {}
local function why(p: Vector3): string
	local site = W.siteAt(p.X, p.Z, 6)
	if site and site.old then
		return "stunt site " .. site.id .. " " .. site.name
	end
	if math.abs(p.X - RL.OldSpur.x) < 12 and p.Z > RL.OldSpur.z0 and p.Z < RL.OldSpur.z1 then
		return "on the old railway's clearance"
	end
	-- nearest new road
	local best, name = math.huge, "?"
	for i = XP.FirstEdge, XP.LastEdge do
		local e = RN.Edges[i]
		local a, b = N[e.a], N[e.b]
		local v = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local t = math.clamp(((p.X - a.X) * v.X + (p.Z - a.Z) * v.Z) / v:Dot(v), 0, 1)
		local d = math.sqrt((p.X - a.X - v.X * t) ^ 2 + (p.Z - a.Z - v.Z * t) ^ 2) - e.width / 2
		if d < best then
			best, name = d, e.road
		end
	end
	if best < 14 then
		return string.format("on %s's bed (%.0f from its edge)", name, math.max(best, 0))
	end
	if W.ridge(p.X, p.Z) > 2.7 then
		return string.format("on a new ridge (the ground rises %.0f there)", W.ridge(p.X, p.Z))
	end
	if math.abs(p.X - RL.OldSpur.x) < 40 and p.Z < RL.OldSpur.z0 and p.Z > -1800 then
		return "on the new railway's embankment"
	end
	return string.format("near %s (%.0f from its edge)", name, best)
end
local props = root:FindFirstChild("Props")
if props then
	local list = props:GetChildren()
	table.sort(list, function(a, b)
		local pa, pb = a:GetPivot().Position, b:GetPivot().Position
		return if pa.Z ~= pb.Z then pa.Z < pb.Z else pa.X < pb.X
	end)
	for _, m in list do
		local p = m:GetPivot().Position
		local w = why(p)
		table.insert(lines, string.format("%-10s from %-34s at (%6.0f, %6.0f)  %s", m.Name, (m:GetAttribute("RevertParent") or "?"), p.X, p.Z, w))
		local key = m.Name
		counts[key] = (counts[key] or 0) + 1
	end
end
local head = {}
table.insert(head, "ServerStorage.MapUpdateRemoved (the copy \"map update.rbxl\"): everything the map update took out. Nothing was destroyed;")
table.insert(head, "each instance keeps attribute RevertParent; build/00_clear.lua \"undo\" puts all of it back.")
for _, name in { "OldEdge", "Cut", "Props", "TerrainBefore" } do
	local f = root:FindFirstChild(name)
	if f then
		table.insert(head, string.format("  %s: %d children, %d descendants", name, #f:GetChildren(), #f:GetDescendants()))
	end
end
local cs = {}
for k, v in counts do
	table.insert(cs, k .. " " .. v)
end
table.sort(cs)
table.insert(head, "Props by name: " .. table.concat(cs, ", "))
table.insert(head, "")
local body = table.concat(head, "\n") .. "\n" .. table.concat(lines, "\n") .. "\n"
local ok, res = pcall(function()
	return HttpService:PostAsync("http://127.0.0.1:58763/removed_props.txt", body, Enum.HttpContentType.TextPlain)
end)
return table.concat(head, "\n") .. string.format("\nposted %s %s (%d lines)", tostring(ok), tostring(res), #lines)
