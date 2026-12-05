-- map-expansion/60_world.lua: makes stage 1 part of the game's road data and its traffic.
--   "net":  ReplicatedStorage.Shared.RoadNetwork gets this layout's nodes and chains as the block -- MX SOUTH BEGIN ..
--           -- MX SOUTH END right after -- CITY2 END (every old edge keeps its index; a city chain writes its sidewalk
--           and district), RoadNetwork.WorldBounds = W.Bounds, and City C's junctions with lights at the end of
--           RoadNetwork.Signals (a junction's place there sets its lights' offset: the old ones keep theirs). City 2's
--           writer (city2/60_world.lua, C.netBlock) compiles the result before writing it; re-running replaces the block.
--   "net-undo": the block and City C's junctions out, the old WorldBounds line back as it stood.
--   "traffic": ChaseConfig.Traffic.MaxCars 900 -> 1,600 (gate G1: stage 1 plans about 1,430 cars), the way
--           city2/62_traffic.lua raised it to 900; "traffic-undo": back to 900.
--   "slip": RoadNetwork.SlipRoads = this layout's exits and merges (W.Slips), in place of the empty list the game has
--           had since 2026-10-27 (the old map's own nine are not switched on: the user, 2026-11-21, "New roads only");
--           then build/map/sliproads.lua lays them. "slip-undo": the empty list back.
--   "dry":  what "net" would write; nothing written.
local C, mode = ...
if mode == "net" or mode == "net-undo" then
	-- (wasNote: the comment City 2's port left on the WorldBounds line)
	C.netBlock = { name = "MX SOUTH", by = "[update 2 tree/map-expansion/60_world.lua", after = "-- CITY2 END\n", prefix = "MXC_",
		wasNote = " -- CITY2: max x was 3600" }
	return C.city2("60_world.lua", mode)
elseif mode == "dry" then
	local W = C.world()
	local nodes, seen = 0, {}
	for _, ch in W.Chains do
		for _, name in ch.nodes do
			if not W.Existing[name] and not seen[name] then
				seen[name] = true
				nodes += 1
			end
		end
	end
	local B = W.Bounds
	return ("DRY RUN: the block would hold %d new nodes and %d chains; %d junctions with lights; WorldBounds x %d .. %d, z %d .. %d"):format(
		nodes, #W.Chains, #W.Signals, B.x0, B.x1, B.z0, B.z1)
end
if mode == "slip" or mode == "slip-undo" then
	local W = C.world()
	local rows = {}
	for _, s in W.Slips do
		table.insert(rows, ('\t{ node = "%s", %s = "%s", exit = %d, merge = %d, reach = %d },\n'):format(s.node, if s.street then "street" else "road", s.street or s.road, s.exit, s.merge, s.reach))
	end
	local OFF = "RoadNetwork.SlipRoads = {}\n"
	local ON0, ON1 = "RoadNetwork.SlipRoads = { -- MX SOUTH (was {}: the old map's slip roads stay off)\n", "} -- MX SOUTH SLIP END\n"
	local road = game.ReplicatedStorage.Shared.RoadNetwork
	local text = string.gsub(road.Source, "\r", "")
	local a = string.find(text, ON0, 1, true)
	if a then
		local _, b = string.find(text, ON1, a, true)
		text = string.sub(text, 1, a - 1) .. OFF .. string.sub(text, b + 1)
	end
	local o0, o1 = string.find(text, OFF, 1, true)
	assert(o0, "RoadNetwork: the SlipRoads line was not found")
	if mode == "slip" then
		text = string.sub(text, 1, o0 - 1) .. ON0 .. table.concat(rows) .. ON1 .. string.sub(text, o1 + 1)
	end
	assert(loadstring(text, "=RoadNetwork"), "the new RoadNetwork does not compile")
	C.waypoint("Before " .. C.label .. " slip roads data (" .. mode .. ")")
	game:GetService("ScriptEditorService"):UpdateSourceAsync(road, function() return text end)
	C.waypoint(C.label .. " slip roads data (" .. mode .. ")")
	return ("RoadNetwork.SlipRoads: %d sides"):format(if mode == "slip" then #rows else 0)
end
assert(mode == "traffic" or mode == "traffic-undo", "mode: net | net-undo | slip | slip-undo | traffic | traffic-undo | dry")
local module = game.ReplicatedStorage.Shared.ChaseConfig
local OLD, NEW = "\tMaxCars = 900, -- CITY2: was 700;", "\tMaxCars = 1600, -- MX SOUTH: was 900; CITY2: was 700;"
local from, to = if mode == "traffic" then OLD else NEW, if mode == "traffic" then NEW else OLD
local src = module.Source
local a, b = string.find(src, from, 1, true)
if not a then
	assert(string.find(src, to, 1, true), "ChaseConfig: the MaxCars line was not found")
	return "MaxCars already " .. (if mode == "traffic" then "1600" else "900")
end
C.waypoint("Before " .. C.label .. " traffic cap (" .. mode .. ")")
game:GetService("ScriptEditorService"):UpdateSourceAsync(module, function()
	return string.sub(src, 1, a - 1) .. to .. string.sub(src, b + 1)
end)
C.waypoint(C.label .. " traffic cap (" .. mode .. ")")
return "ChaseConfig.Traffic.MaxCars " .. (if mode == "traffic" then "900 -> 1600" else "1600 -> 900")
