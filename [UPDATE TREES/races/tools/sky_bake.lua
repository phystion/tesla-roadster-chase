-- tools/sky_bake.lua (sky agent): the catch pads each sky track needs (TrackKit/Catch.compute on its src road),
-- posted as JSON to the local receiver (scratch/in/pads.json) for tools/sky_bake.py, which writes them into the track
-- modules as road.pads. Re-run after any change to a sky track's road (tools/sky_check.lua "resolve" flags stale pads).
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"

return function(ids: { string })
	local H = loadstring(HS:GetAsync(BASE .. "tools/sky_harness.lua", true))()
	local Spine = H.load("ReplicatedStorage/Shared/Race/TrackKit/Spine")
	local Catch = H.load("ReplicatedStorage/Shared/Race/TrackKit/Catch")
	local out = {}
	for _, id in ids do
		local track = H.load("ReplicatedStorage/Shared/Race/Tracks/" .. id)
		local road = table.clone(track.road)
		road.pads = nil
		local closed = if road.closed ~= nil then road.closed == true else (track.laps or 1) > 1
		out[id] = Catch.compute(Spine.build(road, closed))
	end
	local json = HS:JSONEncode(out)
	HS:PostAsync("http://127.0.0.1:58763/pads", json)
	local n = {}
	for id, p in out do
		table.insert(n, id .. " " .. #p)
	end
	return table.concat(n, ", ")
end
