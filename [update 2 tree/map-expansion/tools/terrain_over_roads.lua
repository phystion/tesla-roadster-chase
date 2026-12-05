-- map-expansion/tools/terrain_over_roads.lua: NO TERRAIN THROUGH OR ABOVE A ROAD SURFACE, on the whole road network
-- (every edge of RoadNetwork: old map, Halo City, every region of this job), read only. Run after every stage that
-- writes terrain or lays roads: 90_check "road" looks only at the region's own decks, and the fault of 2026-11-21 (a
-- grass fill beside a new road standing 1.4 over the OLD Coast highway's deck at the Coast fork; the user: "the ground
-- sticks out and it shouldnt") was on a road no region owned.
-- Along every edge, every STEP studs, across the deck and SIDE beyond each edge (the slip lanes): a ray from 14 over the
-- node line down 22 at Map.Roads; where it meets a road part, the same ray at the terrain: a point counts when the
-- terrain's top is within NEAR under the road surface or over it. Background job: _G.MX_TerrScan (done, total, rays,
-- hits, finished, err, report).
--   local run = loadstring(game:GetService("HttpService"):GetAsync(ROOT .. "%5Bupdate%202%20tree/map-expansion/tools/terrain_over_roads.lua", true))()
--   run()   -- then poll _G.MX_TerrScan.finished; .report
local STEP, SIDE, NEAR = 6, 22, 0.25

return function(): string
	local map = workspace.Map
	local RN = require(game.ReplicatedStorage.Shared.RoadNetwork:Clone())
	local roads = RaycastParams.new()
	roads.FilterType = Enum.RaycastFilterType.Include
	roads.FilterDescendantsInstances = { map.Roads }
	local terr = RaycastParams.new()
	terr.FilterType = Enum.RaycastFilterType.Include
	terr.FilterDescendantsInstances = { workspace.Terrain }
	terr.IgnoreWater = true
	local function pos(name: string): Vector3
		local n = RN.Nodes[name]
		return if typeof(n) == "Vector3" then n else (n.pos or n.p)
	end
	local state = { done = 0, total = #RN.Edges, rays = 0, hits = 0, finished = false, err = nil, report = nil }
	_G.MX_TerrScan = state
	task.spawn(function()
		local byRoad = {}
		local ok, err = pcall(function()
			local t0 = os.clock()
			for i, e in RN.Edges do
				local a, b = pos(e.a), pos(e.b)
				local d = b - a
				local len = d.Magnitude
				if len > 1 then
					local u = d / len
					local r = Vector3.new(-u.Z, 0, u.X).Unit
					local half = (e.width or 36) / 2 + SIDE
					for s = 0, len, STEP do
						local c = a + u * s
						for w = -half, half, STEP do
							local from = c + r * w + Vector3.new(0, 14, 0)
							state.rays += 1
							local hit = workspace:Raycast(from, Vector3.new(0, -22, 0), roads)
							if hit then
								local t = workspace:Raycast(from, Vector3.new(0, -22, 0), terr)
								if t and t.Position.Y > hit.Position.Y - NEAR then
									state.hits += 1
									local name = tostring(e.road)
									local f = byRoad[name] or { n = 0, worst = -1, at = hit.Position }
									f.n += 1
									if t.Position.Y - hit.Position.Y > f.worst then f.worst, f.at = t.Position.Y - hit.Position.Y, hit.Position end
									byRoad[name] = f
								end
							end
						end
					end
				end
				state.done = i
				if os.clock() - t0 > 0.05 then
					task.wait()
					t0 = os.clock()
				end
			end
		end)
		local lines = {}
		for name, f in byRoad do
			table.insert(lines, ("%s: %d points, the worst %+.1f at (%.0f, %.1f, %.0f)"):format(name, f.n, f.worst, f.at.X, f.at.Y, f.at.Z))
		end
		table.sort(lines)
		state.err = if ok then nil else tostring(err)
		state.report = ("terrain at or over a road surface: %d points on %d roads (%d edges, %d rays)\n"):format(state.hits, #lines, state.done, state.rays) .. table.concat(lines, "\n")
		state.finished = true
	end)
	return ("scan started: %d edges; poll _G.MX_TerrScan"):format(state.total)
end
