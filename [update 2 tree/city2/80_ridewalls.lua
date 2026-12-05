-- city2/80_ridewalls.lua: the game's own ride-walls pass (build/map/ridewalls.lua: tag RideWall + attribute RideFaces
-- on every building a car can drive up) WITH CITY 2 IN ITS SET. The stock pass tags a fixed list of folders and takes
-- the tag (and the faces) off everything else, so run as it is on this copy it un-tags City 2's buildings, the Summit
-- Tunnel's two walls and the map-test session's stunt walls (it did, once: 58 untagged). This runs the same file with
-- three additions made to its text in memory (nothing is written to build/):
--   * Map.City2Buildings.Core / Market / Lower / Shore / Outer, as Downtown's and Uptown's buildings are picked;
--   * Map.CityStunts.BaylineTunnel's TunnelWalls, exactly as the Coast tunnel's (RideOnly: from outside);
--   * the Backing parts under Map.MidPark (the map-test session's copies of the game's stunt walls);
--   * after the pass: every Model "RampBack" under Map.MidPark is tagged RideWall again (the skate park's own tags).
-- Use this instead of build/map/ridewalls.lua on this copy. Returns the pass's first line.
--   more (nil = City 2's own run; map-expansion/80_ridewalls.lua passes it): more building folders, each a path under
--   Map such as { "MXBuildings", "CityC" }, picked as City 2's are and counted after them in the report.
local C, more = ...
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local src = C.fetch(C.ROOT .. "build/map/ridewalls.lua")
local function rep(old: string, new: string)
	local a, b = string.find(src, old, 1, true)
	assert(a, "ridewalls.lua changed: not found: " .. old)
	src = string.sub(src, 1, a - 1) .. new .. string.sub(src, b + 1)
end
local extra = ""
for _, p in more or {} do
	extra ..= ('models(path({ "%s" }))\n'):format(table.concat(p, '", "'))
end
rep('models(path({ "Uptown", "Buildings" }))\n',
	'models(path({ "Uptown", "Buildings" }))\nfor _, n in { "Core", "Market", "Lower", "Shore", "Outer" } do models(path({ "City2Buildings", n })) end\n' .. extra)
rep('backings(path({ "SkyPark" }))', 'backings(path({ "SkyPark" }))\nbackings(path({ "MidPark" }))')
rep('local tunnel = path({ "CityStunts", "CoastTunnel" })\n', 'for _, tunnelName in { "CoastTunnel", "BaylineTunnel" } do\nlocal tunnel = path({ "CityStunts", tunnelName })\n')
rep("end\n\n-- the sky quests' platforms", "end\nend\n\n-- the sky quests' platforms")
local fn, err = loadstring(src, "=ridewalls+city2")
assert(fn, err)
local before = #CollectionService:GetTagged("RideWall")
C.waypoint("Before ride-walls pass (with City 2)")
local report = fn()
-- the skate park's RampBack walls (mt2/skate3.lua tags each Model RideWall itself; the stock pass takes the tag off):
-- tagged again
local rampBacks = 0
local midPark = C.map:FindFirstChild("MidPark")
for _, d in (midPark and midPark:GetDescendants() or {}) do
	if d:IsA("Model") and d.Name == "RampBack" then
		CollectionService:AddTag(d, "RideWall")
		rampBacks += 1
	end
end
C.waypoint("Ride-walls pass (with City 2)")
-- the tagged buildings under a folder: how many, their faces in all, how many have none
local function tally(root: Instance?): (number, number, number)
	local n, faces, none = 0, 0, 0
	for _, d in (if root then root:GetDescendants() else {}) do
		if d:IsA("Model") and CollectionService:HasTag(d, "RideWall") then
			n += 1
			local a = d:GetAttribute("RideFaces")
			if typeof(a) == "string" then
				local ok, t = pcall(function() return HttpService:JSONDecode(a) end)
				if ok and t.f and #t.f > 0 then faces += #t.f else none += 1 end
			else
				none += 1
			end
		end
	end
	return n, faces, none
end
local n, faces, none = tally(C.map:FindFirstChild("City2Buildings"))
local tw = 0
local tun = C.map.CityStunts:FindFirstChild("BaylineTunnel")
if tun then
	for _, d in tun:GetChildren() do
		if d.Name == "TunnelWall" and CollectionService:HasTag(d, "RideWall") then tw += 1 end
	end
end
local out = ("%s\nRideWall tags %d -> %d; City 2 buildings tagged %d, with %d faces in all, %d with none; Summit Tunnel walls tagged %d"):format(
	string.match(report, "^[^\n]*"), before, #CollectionService:GetTagged("RideWall"), n, faces, none, tw)
for _, p in more or {} do
	local f: Instance? = C.map
	for _, name in p do f = f and f:FindFirstChild(name) end
	out ..= ("; Map.%s tagged %d, with %d faces in all, %d with none"):format(table.concat(p, "."), tally(f))
end
return out
