-- city2/62_traffic.lua: AI traffic's safety cap for the bigger world (this copy only).
-- ChaseConfig.Traffic.MaxCars is "a safety cap on the whole plan" (700). With City 2 and its beltway (a closed loop of
-- highway: 254 express cars of its own) Traffic.build wants 832 cars; at 700 the beltway's second direction and the last
-- street routes come out empty (the cap cuts whatever is planned last). This raises the cap to 900.
--   mode "apply" | "undo" | "check" (Traffic.build on the copy's own modules: cars per route, nothing written)
local C, mode = ...
local Shared = game.ReplicatedStorage.Shared
local module = Shared.ChaseConfig
local OLD = "\tMaxCars = 700, -- safety cap on the whole plan"
local NEW = "\tMaxCars = 900, -- CITY2: was 700; safety cap on the whole plan"
if mode == "apply" or mode == "undo" then
	local src = module.Source
	local from, to = if mode == "apply" then OLD else NEW, if mode == "apply" then NEW else OLD
	local a, b = string.find(src, from, 1, true)
	if not a then
		assert(string.find(src, to, 1, true), "ChaseConfig: the MaxCars line was not found")
		return "MaxCars already " .. (if mode == "apply" then "900" else "700")
	end
	C.waypoint("Before City 2 traffic cap (" .. mode .. ")")
	game:GetService("ScriptEditorService"):UpdateSourceAsync(module, function()
		return string.sub(src, 1, a - 1) .. to .. string.sub(src, b + 1)
	end)
	C.waypoint("City 2 traffic cap (" .. mode .. ")")
	return "ChaseConfig.Traffic.MaxCars " .. (if mode == "apply" then "700 -> 900" else "900 -> 700")
end
assert(mode == "check", "mode?")
local function load(name: string, deps: { [string]: any })
	local fn = assert(loadstring(Shared[name].Source, "=" .. name))
	local fakeScript = { Parent = { WaitForChild = function(_, n) return { __fake = n } end } }
	setfenv(fn, setmetatable({ script = fakeScript, require = function(m)
		if type(m) == "table" and m.__fake then return deps[m.__fake] or require(Shared[m.__fake]) end
		return require(m)
	end }, { __index = getfenv(0) }))
	return fn()
end
local ChaseConfig = load("ChaseConfig", {})
local RN = load("RoadNetwork", {})
local Traffic = load("Traffic", { ChaseConfig = ChaseConfig, RoadNetwork = RN })
local wire, info = Traffic.build(RN)
local line, empty = {}, 0
for i, t in wire.tours do
	table.insert(line, ("%d:%d%s"):format(i, #t.cars, if t.h < 3 then "x" else ""))
	if #t.cars == 0 then empty += 1 end
end
return ("Traffic.build: %d cars (%d express), %d routes, %d dropped, %d with no car; cap %d\ncars per route (x = highway): %s"):format(
	info.cars, info.expressCars, info.tours, info.droppedTours or -1, empty, ChaseConfig.Traffic.MaxCars, table.concat(line, " "))
