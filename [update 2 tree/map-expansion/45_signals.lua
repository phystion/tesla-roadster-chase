-- map-expansion/45_signals.lua: the traffic lights and stop signs of each of the region's street grids (W.Grids: south's
-- City C; the mainland's Jackpot City and three towns), by City 2's own builder (city2/45_signals.lua: the old city's
-- pole, arm and lensed heads, TrafficSignal tags, breakable poles), once per grid: lights at the grid's junctions in
-- W.Signals (its node prefix), a STOP sign on every approach RoadNetwork.approachControl puts under "stop" at its other
-- crossings (the grid's own nodes: none where a street meets a highway by an exit and a merge lane, whose node is the
-- highway's). Run after 60_world.lua "net". Owns Map.MXLand.Signals<tag> and StopSigns<tag> of each grid (south's:
-- SignalsC / StopSignsC).
--   "dry": what it would build, nothing touched; "apply": builds (re-running replaces); "undo": the folders gone.
-- (2026-11-22, contract U1: a region with no terrain under its streets, W.noTerrain: the sky city on its rock) City 2's
-- builder stands each pole on C.groundY, a ray at the terrain, which there finds the sea floor 440 under the streets (and
-- so it would also take every junction for "up on a raised deck" and lay no stop sign): for such a region C.groundY is
-- the layout's W.height for this run. And where a street meets a curved street askew (the sky's ring street), City 2's
-- rule (the sign 4 past the crossing street's half width) can stand a sign on that street's deck: each such sign is moved
-- on, away from the junction along its own street, until it stands 1.5 or more off every deck (W.roadGap).
local C, mode = ...
local W = C.world()
if W.noTerrain then
	C.groundY = function(x: number, z: number): number?
		return (W.height(x, z))
	end
end
if mode == "undo" then
	local land = C.map:FindFirstChild("MXLand")
	C.waypoint("Before " .. C.label .. " signals (undo)")
	local n = 0
	for _, g in W.Grids do
		for _, name in { "Signals" .. g.tag, "StopSigns" .. g.tag } do
			local f = land and land:FindFirstChild(name)
			if f then
				f:Destroy()
				n += 1
			end
		end
	end
	C.waypoint(C.label .. " signals (undo)")
	return ("%d folders of Map.MXLand removed"):format(n)
end
assert(mode == "dry" or mode == "apply", "mode: dry | apply | undo")
-- (City 2's builder sets its first waypoint after it has cleared its folders: this one is the way back to the old ones)
if mode == "apply" then C.waypoint("Before " .. C.label .. " signals") end
local out = {}
for _, g in W.Grids do
	local lights = {}
	for _, jn in W.Signals do
		if string.sub(jn, 1, #g.prefix) == g.prefix then table.insert(lights, jn) end
	end
	local report = C.city2("45_signals.lua", { root = C.rootName, prefix = g.prefix, lights = lights, signals = "Signals" .. g.tag,
		stops = "StopSigns" .. g.tag, dry = mode == "dry" })
	-- (2026-11-22, contract U1) a stop sign standing on a deck (W.noTerrain regions: the skew junctions of a curved street)
	-- moved on along its street (its pivot looks away from the junction, toward the drivers it stops), 0.5 at a time
	if W.noTerrain and mode == "apply" then
		local land = C.map:FindFirstChild("MXLand")
		local signs = land and land:FindFirstChild("StopSigns" .. g.tag)
		local moved, worst = 0, 0
		for _, m in (if signs then signs:GetChildren() else {}) do
			local base = m:GetAttribute("Base")
			if not (m:IsA("Model") and typeof(base) == "Vector3") then continue end
			local look = m:GetPivot().LookVector
			local d = Vector3.new(look.X, 0, look.Z).Unit
			local step = 0
			while W.roadGap(base.X + d.X * step, base.Z + d.Z * step) < 1.5 and step < 60 do step += 0.5 end
			if step > 0 then
				assert(step < 60, "a stop sign of grid " .. g.tag .. " finds no room off the decks: " .. m:GetFullName())
				m:PivotTo(m:GetPivot() + d * step)
				m:SetAttribute("Base", base + d * step)
				moved += 1
				worst = math.max(worst, step)
			end
		end
		report ..= ("; %d stop signs moved off a deck (at most %.1f along their street)"):format(moved, worst)
	end
	table.insert(out, ("grid %s: %s"):format(g.tag, report))
end
return table.concat(out, "\n")
