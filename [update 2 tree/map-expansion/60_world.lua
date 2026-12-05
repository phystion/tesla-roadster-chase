-- map-expansion/60_world.lua: makes the region part of the game's road data (and south its traffic).
--   "net":  ReplicatedStorage.Shared.RoadNetwork gets the layout's nodes and chains as the region's block (W.net: south's
--           -- MX SOUTH BEGIN .. END right after -- CITY2 END, the mainland's -- MX MAIN BEGIN .. END right after
--           -- MX SOUTH END; every older edge keeps its index; a city chain writes its sidewalk and district),
--           RoadNetwork.WorldBounds = W.Bounds, and the region's junctions with lights in RoadNetwork.Signals (a
--           junction's place there sets its lights' offset: the others keep theirs, a new one goes at the end). City 2's
--           writer (city2/60_world.lua, C.netBlock) compiles the result before writing it (the mainland's also runs it:
--           its block names other blocks' nodes); re-running replaces the block.
--   "net-undo": the block and the region's junctions out, the WorldBounds line back as it stood.
--   "slip": RoadNetwork.SlipRoads gets the region's exits and merges (W.Slips): south's rows stand bare in the list, as
--           they did before there were regions (the old map's own nine are not switched on: the user, 2026-11-21, "New
--           roads only"), a later region's between its own two comment lines; each region rewrites only its own. Then
--           build/map/sliproads.lua lays them. "slip-undo": the region's rows out (an empty list: {} again).
--   "traffic": (south) ChaseConfig.Traffic.MaxCars 900 -> 1,600 (gate G1: stage 1 plans about 1,430 cars), the way
--           city2/62_traffic.lua raised it to 900; "traffic-undo": back to 900. (The mainland has none: its cap is set
--           after its own traffic gate.)
--   "dry":  what "net" would write; nothing written.
local C, mode = ...
local W = C.world()
if mode == "net" or mode == "net-undo" then
	C.netBlock = C.with(W.net, { by = "[update 2 tree/map-expansion/60_world.lua" })
	return C.city2("60_world.lua", mode)
elseif mode == "dry" then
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
	local rows = {}
	if mode == "slip" then
		for _, s in W.Slips do
			table.insert(rows, ('\t{ node = "%s", %s = "%s", exit = %d, merge = %d, reach = %d },\n'):format(s.node, if s.street then "street" else "road", s.street or s.road, s.exit, s.merge, s.reach))
		end
	end
	local OFF = "RoadNetwork.SlipRoads = {}\n"
	local ON0, ON1 = "RoadNetwork.SlipRoads = { -- MX SOUTH (was {}: the old map's slip roads stay off)\n", "} -- MX SOUTH SLIP END\n"
	local road = game.ReplicatedStorage.Shared.RoadNetwork
	local text = string.gsub(road.Source, "\r", "")
	local l0, l1, body
	local a = string.find(text, ON0, 1, true)
	if a then
		local b0, b1 = string.find(text, ON1, a, true)
		assert(b0, "RoadNetwork: the SlipRoads list is not closed")
		l0, l1, body = a, b1, string.sub(text, a + #ON0, b0 - 1)
	else
		l0, l1 = string.find(text, OFF, 1, true)
		assert(l0, "RoadNetwork: the SlipRoads line was not found")
		body = ""
	end
	-- the later regions' rows out of the list (each between "-- <name> SLIP" and "-- <name> SLIP END"): what is left is
	-- the bare rows
	local blocks = {}
	while true do
		local s0, s1, name = string.find(body, "\t%-%- ([^\n]-) SLIP\n")
		if not s0 then break end
		local e0, e1 = string.find(body, "\t-- " .. name .. " SLIP END\n", s1 + 1, true)
		assert(e0, "RoadNetwork.SlipRoads: the rows of " .. name .. " are not closed")
		if name ~= W.net.name then table.insert(blocks, string.sub(body, s0, e1)) end
		body = string.sub(body, 1, s0 - 1) .. string.sub(body, e1 + 1)
	end
	if W.net.slipBare then
		body = table.concat(rows)
	elseif #rows > 0 then
		table.insert(blocks, "\t-- " .. W.net.name .. " SLIP\n" .. table.concat(rows) .. "\t-- " .. W.net.name .. " SLIP END\n")
	end
	body ..= table.concat(blocks)
	text = string.sub(text, 1, l0 - 1) .. (if body == "" then OFF else ON0 .. body .. ON1) .. string.sub(text, l1 + 1)
	assert(loadstring(text, "=RoadNetwork"), "the new RoadNetwork does not compile")
	C.waypoint("Before " .. C.label .. " slip roads data (" .. mode .. ")")
	game:GetService("ScriptEditorService"):UpdateSourceAsync(road, function() return text end)
	C.waypoint(C.label .. " slip roads data (" .. mode .. ")")
	return ("RoadNetwork.SlipRoads: %d sides"):format(#rows)
end
assert(mode == "traffic" or mode == "traffic-undo", "mode: net | net-undo | slip | slip-undo | traffic | traffic-undo | dry")
local cap = W.TrafficCap
assert(cap, C.label .. " has no traffic cap of its own (the planning session sets it after its traffic gate)")
local module = game.ReplicatedStorage.Shared.ChaseConfig
local from, to = if mode == "traffic" then cap.from else cap.to, if mode == "traffic" then cap.to else cap.from
local src = module.Source
local a, b = string.find(src, from, 1, true)
if not a then
	assert(string.find(src, to, 1, true), "ChaseConfig: the MaxCars line was not found")
	return "MaxCars already " .. (if mode == "traffic" then cap.now else cap.was)
end
C.waypoint("Before " .. C.label .. " traffic cap (" .. mode .. ")")
game:GetService("ScriptEditorService"):UpdateSourceAsync(module, function()
	return string.sub(src, 1, a - 1) .. to .. string.sub(src, b + 1)
end)
C.waypoint(C.label .. " traffic cap (" .. mode .. ")")
return ("ChaseConfig.Traffic.MaxCars %d -> %d"):format(if mode == "traffic" then cap.was else cap.now, if mode == "traffic" then cap.now else cap.was)
