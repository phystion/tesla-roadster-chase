-- races-tracks (tracks2, 2026-11-06): what of a SKY race track is built under its road (user: "still see the platforms on
-- ground under neath the sky maps"). Builds each sky track with TrackKit (from src via tools/sky_harness.lua; opts.studio =
-- the pushed modules) into workspace.RacePreview_tracks2 between undo waypoints, then lists every built part whose top is
-- more than opts.below (6) studs under the sky road nearest to it (by XZ), every part lower than the lowest road minus
-- that, and every part wider than 30 x 30 that is flat (thinner than 4): a floor. Also the resolved route data: laps,
-- closed, catch boxes, killY, length. Deletes the preview unless opts.keep. Edit mode; nothing in the map is touched.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/races/tools/tracks2_sky_floor.lua", true))()({})
local HS = game:GetService("HttpService")
local CHS = game:GetService("ChangeHistoryService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"
local IDS = { "SkyLoop", "SkyHalo", "SkySpiral", "SkyForge", "SkySwitchback", "SkyCoaster", "SkyLeap", "SkyStratos" }

return function(opts: any?)
	opts = opts or {}
	local below = opts.below or 6
	local TrackKit, tracks
	if opts.studio then
		local Race = game:GetService("ReplicatedStorage").Shared.Race
		TrackKit = require(Race.TrackKit)
		tracks = function(id: string)
			return require(Race.Tracks[id])
		end
	else
		local H = loadstring(HS:GetAsync(BASE .. "tools/sky_harness.lua", true))()
		TrackKit = H.load("ReplicatedStorage/Shared/Race/TrackKit")
		tracks = function(id: string)
			return H.load("ReplicatedStorage/Shared/Race/Tracks/" .. id)
		end
	end
	CHS:SetWaypoint("Before tracks2 sky floor preview")
	local root = workspace:FindFirstChild("RacePreview_tracks2")
	if root then
		root:Destroy()
	end
	root = Instance.new("Folder")
	root.Name = "RacePreview_tracks2"
	root.Parent = workspace
	local lines = {}
	local totals = { under = 0, flat = 0, low = 0 }
	for _, id in opts.ids or IDS do
		task.wait()
		local track = tracks(id)
		TrackKit.clearCache(id)
		local R = TrackKit.resolve(track)
		local I = TrackKit.internal(track)
		local m = TrackKit.build(track, root)
		local sp = I.sp
		local st = if sp then sp.stations else {}
		local lowest = math.huge
		for _, a in st do
			lowest = math.min(lowest, a.p.Y)
		end
		-- the road Y nearest a point (by XZ), every 4th station is plenty
		local function roadUnder(p: Vector3): (number, number)
			local best, by = math.huge, lowest
			for i = 1, #st, 2 do
				local a = st[i]
				local d = (Vector3.new(a.p.X, 0, a.p.Z) - Vector3.new(p.X, 0, p.Z)).Magnitude - a.w / 2
				if d < best then
					best, by = d, a.p.Y
				end
			end
			return by, best
		end
		local folders = {}
		local under, flat, low = {}, {}, {}
		local n = 0
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				n += 1
				local top = p.Position.Y + p.Size.Y / 2
				local ry, d = roadUnder(p.Position)
				local where = (p.Parent and p.Parent.Name or "?") .. "." .. p.Name
				local zone = p.Transparency >= 0.95
				if not zone and top < ry - below and d < 60 then
					table.insert(under, string.format("%s top %.0f under the road (%.0f) at (%.0f, %.0f)", where, ry - top, ry, p.Position.X, p.Position.Z))
				end
				if not zone and top < lowest - below then
					table.insert(low, string.format("%s top %.0f, the lowest road %.0f", where, top, lowest))
				end
				if not zone and p.Size.Y < 4 and p.Size.X > 30 and p.Size.Z > 30 and p.Name ~= "Road" then
					table.insert(flat, string.format("%s %.0f x %.0f at y %.0f", where, p.Size.X, p.Size.Z, p.Position.Y))
				end
			end
		end
		for _, c in m:GetChildren() do
			table.insert(folders, c.Name .. "=" .. #c:GetDescendants())
		end
		totals.under += #under
		totals.flat += #flat
		totals.low += #low
		table.insert(lines, string.format("%s: laps %d, closed %s, catch boxes %d, killY %s (lowest road %.0f), length %.0f, cps %d, %d parts [%s]",
			id, R.laps, tostring(R.closed), #R.catch, if R.killY then string.format("%.0f", R.killY) else "nil", lowest, R.length, #R.cps, n, table.concat(folders, " ")))
		for k = 1, math.min(#under, 6) do
			table.insert(lines, "  UNDER " .. under[k])
		end
		for k = 1, math.min(#low, 6) do
			table.insert(lines, "  LOW " .. low[k])
		end
		for k = 1, math.min(#flat, 6) do
			table.insert(lines, "  FLAT " .. flat[k])
		end
	end
	CHS:SetWaypoint("tracks2 sky floor preview built")
	if not opts.keep then
		root:Destroy()
		CHS:SetWaypoint("tracks2 sky floor preview removed")
	end
	return string.format("TOTAL %d parts more than %d under their road, %d under the lowest road, %d flat floors\n", totals.under, below, totals.low, totals.flat) .. table.concat(lines, "\n")
end
