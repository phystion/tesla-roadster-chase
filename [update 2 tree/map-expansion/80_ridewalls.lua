-- map-expansion/80_ridewalls.lua: the game's ride-walls pass with City C in its set, so its buildings get their ride
-- faces (tag RideWall, attribute RideFaces) and nothing else loses its tag. The stock build/map/ridewalls.lua takes the
-- tag and the faces off everything outside its fixed list; City 2's run of it (city2/80_ridewalls.lua) keeps City 2,
-- the Summit Tunnel and the map-test pieces; this is City 2's run told to pick Map.MXBuildings.CityC and .Sample too.
-- From now on this is the one to run on the main place: City 2's alone would un-tag City C.
--   "dry": what it would measure; "apply": the pass, in the background (_G.MX_RideWalls). No "undo": the pass rewrites
--   the tags and faces of the whole map, and its own waypoint "Before ride-walls pass (with City 2)" is the way back.
local C, mode = ...
local MORE = { { "MXBuildings", "CityC" }, { "MXBuildings", "Sample" }, { "MXBuildings", "FillJ" }, { "MXBuildings", "FillC" }, { "MXBuildings", "FillTW" }, { "MXBuildings", "FillTE" }, { "MXBuildings", "FillTN" }, { "MXBuildings", "FillNH" }, { "MXBuildings", "FillEW" }, { "MXBuildings", "FillEE" },
	{ "MXBuildings", "FillSK" }, { "MXBuildings", "Rural" }, { "MXBuildings", "StructNH" }, { "MXBuildings", "StructJ", "Buildings" }, { "MXBuildings", "StructJ", "Landmarks" }, { "MXBuildings", "StructJ", "OldTown" }, { "MXBuildings", "StructJ", "ResortRow" }, { "MXBuildings", "StructJ", "DesertEdge" }, { "MXBuildings", "StructJ", "SouthGate" }, -- (2026-11-23: StructJ's buildings stand one folder down; the plain { "MXBuildings", "StructJ" } picked nothing: 38 bodies had no ride walls)
	{ "MXBuildings", "DistrictNH" }, { "MXBuildings", "DistrictE" }, { "MXBuildings", "DistrictJ" }, { "MXBuildings", "DistrictC" }, { "MXBuildings", "DistrictH" }, -- (DistrictH: Halo City's DOUBLE HELIX, 72_district_H.lua, 2026-11-24)
	{ "MXBuildings", "Activities", "LABS" }, { "MXBuildings", "Activities", "TT_MUDLARK" }, { "MXBuildings", "Activities", "TT_DOCKSIDE" }, { "MXBuildings", "Activities", "TT_FROSTBITE" }, { "MXBuildings", "Activities", "GOLF_UPLAND" }, { "MXBuildings", "Activities", "BOWL_ICE" } } -- (Activities: 77_activities.lua's six kit buildings, one folder per place, 2026-11-23) -- (Rural: 68_rural_places.lua's buildings, contract X, 2026-11-22) -- (Fill<tag>: 57_fill.lua; FillSK: Cloud Nine, the sky city (2026-11-22, contract U1))
if mode == "dry" then
	local CollectionService = game:GetService("CollectionService")
	local out = {}
	for _, p in MORE do
		local f: Instance? = C.map
		for _, name in p do f = f and f:FindFirstChild(name) end
		local n, tagged, faced = 0, 0, 0
		for _, m in (if f then f:GetChildren() else {}) do
			if m:IsA("Model") then
				n += 1
				if CollectionService:HasTag(m, "RideWall") then tagged += 1 end
				if m:GetAttribute("RideFaces") then faced += 1 end
			end
		end
		table.insert(out, ("Map.%s: %d buildings to measure (now %d tagged, %d with faces)"):format(table.concat(p, "."), n, tagged, faced))
	end
	return table.concat(out, "\n")
end
assert(mode == "apply", "mode: dry | apply")
local state = { finished = false, err = nil, report = "" }
_G.MX_RideWalls = state
task.spawn(function()
	local ok, res = pcall(C.city2, "80_ridewalls.lua", MORE)
	state.err = if ok then nil else tostring(res)
	state.report = if ok then res else ""
	state.finished = true
end)
return "ride-walls pass started; poll _G.MX_RideWalls"
