-- Traffic plan test (Edit VM via execute_luau; needs tests/chase/loadmods.lua prepended).
-- Builds the plan, inflates it, then simulates SECONDS of traffic at DT steps and counts
-- overlapping car pairs (ground-plane OBB) plus the minimum gap seen.
local SECONDS, DT = __SECONDS__, __DT__
local RN = M("RoadNetwork")
local Traffic = M("Traffic")
local t0 = os.clock()
local wire, info = Traffic.build(RN)
local buildT = os.clock() - t0
local plan = Traffic.inflate(RN, wire)
local overlaps, worst = 0, {}
local samples = 0
local startT = 1792400000
local CELL = 40
for step = 0, math.floor(SECONDS / DT) do
	local t = startT + step * DT
	local grid = {}
	local poses = {}
	for i, car in plan.cars do
		local cf = Traffic.at(car, t)
		poses[i] = cf
		local key = math.floor(cf.X / CELL) .. "," .. math.floor(cf.Z / CELL)
		grid[key] = grid[key] or {}
		table.insert(grid[key], i)
	end
	for i, cf in poses do
		local cx, cz = math.floor(cf.X / CELL), math.floor(cf.Z / CELL)
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, j in grid[(cx + dx) .. "," .. (cz + dz)] or {} do
					if j > i then
						local a, b = plan.cars[i], plan.cars[j]
						samples += 1
						if Traffic.overlap(cf, Vector2.new(a.width / 2 * 0.92, a.length / 2 * 0.95), poses[j], Vector2.new(b.width / 2 * 0.92, b.length / 2 * 0.95)) then
							overlaps += 1
							local key = i .. "-" .. j
							if not worst[key] then
								worst[key] = string.format("%d/%d tours %d/%d at (%.0f,%.0f,%.0f) t=%.1f", i, j, a.tour.index, b.tour.index, cf.X, cf.Y, cf.Z, step * DT)
							end
						end
					end
				end
			end
		end
	end
end
local list = {}
for _, v in worst do
	table.insert(list, v)
	if #list >= 12 then
		break
	end
end
local s = {}
for k, v in info do
	table.insert(s, k .. "=" .. (type(v) == "number" and string.format("%.3g", v) or tostring(v)))
end
local speeds = {}
local kinds = {}
return table.concat(s, " ") .. string.format("\nbuild %.2fs, sim %.2fs, overlapSteps=%d pairsChecked=%d\n", buildT, os.clock() - t0 - buildT, overlaps, samples) .. table.concat(list, "\n")
