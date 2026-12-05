-- map-expansion/60_world.lua: makes stage 1 part of the game's road data and its traffic.
--   "net":  ReplicatedStorage.Shared.RoadNetwork gets this layout's nodes and chains as the block -- MX SOUTH BEGIN ..
--           -- MX SOUTH END right after -- CITY2 END (every old edge keeps its index; a city chain writes its sidewalk
--           and district), RoadNetwork.WorldBounds = W.Bounds, and City C's junctions with lights at the end of
--           RoadNetwork.Signals (a junction's place there sets its lights' offset: the old ones keep theirs). City 2's
--           writer (city2/60_world.lua, C.netBlock) compiles the result before writing it; re-running replaces the block.
--   "net-undo": the block and City C's junctions out, the old WorldBounds line back as it stood.
--   "traffic": ChaseConfig.Traffic.MaxCars 900 -> 1,600 (gate G1: stage 1 plans about 1,430 cars), the way
--           city2/62_traffic.lua raised it to 900; "traffic-undo": back to 900.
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
assert(mode == "traffic" or mode == "traffic-undo", "mode: net | net-undo | traffic | traffic-undo | dry")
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
