-- map-expansion/45_signals.lua: City C's traffic lights and stop signs, by City 2's own builder (city2/45_signals.lua:
-- the old city's pole, arm and lensed heads, TrafficSignal tags, breakable poles) run on this layout: lights at every
-- junction of W.Signals, a STOP sign on every approach RoadNetwork.approachControl puts under "stop" at the city's own
-- crossings (nodes MXC_; none at the ring, whose shoulders are wider than its road data, nor at the bridges' ends).
-- Run after 60_world.lua "net". Owns Map.MXLand.SignalsC and Map.MXLand.StopSignsC.
--   "dry": what it would build, nothing touched; "apply": builds (re-running replaces); "undo": both folders gone.
local C, mode = ...
local O = { root = C.rootName, prefix = "MXC_", signals = "SignalsC", stops = "StopSignsC", dry = mode == "dry" }
if mode == "undo" then
	local land = C.map:FindFirstChild("MXLand")
	C.waypoint("Before MX signals (undo)")
	local n = 0
	for _, name in { O.signals, O.stops } do
		local f = land and land:FindFirstChild(name)
		if f then
			f:Destroy()
			n += 1
		end
	end
	C.waypoint("MX signals (undo)")
	return ("%d of Map.MXLand.%s / %s removed"):format(n, O.signals, O.stops)
end
assert(mode == "dry" or mode == "apply", "mode: dry | apply | undo")
-- (City 2's builder sets its first waypoint after it has cleared its folders: this one is the way back to the old ones)
if mode == "apply" then C.waypoint("Before MX signals") end
return C.city2("45_signals.lua", O)
