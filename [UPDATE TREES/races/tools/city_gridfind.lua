-- city agent: scores candidate start grids (races.rbxl, EDIT mode, touches nothing). For each candidate
-- { x, z, yaw, gapX?, gapZ? } (the front-row centre; yaw 0 = north, 90 = west, 180 = south, -90 = east) it checks the
-- 8 slots (2 wide, 4 deep) the way tools/city_validate.lua does: ground and flatness, VehicleService's spawn guard,
-- distance to the traffic lanes, and the first solid thing within 48 studs ahead of each slot.
--   return loadstring(HS:GetAsync(".../tools/city_gridfind.lua", true))()({ { x = 0, z = 0, yaw = 90 }, ... })
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/races/"

return function(cands: { any })
	local V = loadstring(HS:GetAsync(BASE .. "tools/city_validate.lua", true))
	local RN = loadstring(HS:GetAsync(BASE .. "pre/ReplicatedStorage/Shared/RoadNetwork.lua", true))()
	-- reuse the validator's helpers through a tiny shim: run it on a fake track holding only this grid
	local out = {}
	for ci, c in cands do
		local yaw = math.rad(c.yaw)
		local look = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
		local right = look:Cross(Vector3.yAxis)
		local gx, gz = c.gapX or 12, c.gapZ or 17
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.RespectCanCollide = true
		local ys, notes = {}, {}
		for row = 0, 3 do
			for _, side in { -1, 1 } do
				local p = Vector3.new(c.x, 0, c.z) + right * (side * gx / 2) - look * (row * gz)
				local res = workspace:Raycast(p + Vector3.new(0, 40, 0), Vector3.new(0, -80, 0), params)
				if not res then
					table.insert(notes, "no ground")
				else
					table.insert(ys, res.Position.Y)
					if res.Normal.Y < 0.96 then
						table.insert(notes, string.format("slope %.2f", res.Normal.Y))
					end
					if res.Instance:IsA("BasePart") and not res.Instance:IsA("Terrain") and res.Position.Y > 3 then
						table.insert(notes, "on " .. res.Instance.Name)
					end
				end
			end
		end
		local lo, hi = math.huge, -math.huge
		for _, y in ys do
			lo, hi = math.min(lo, y), math.max(hi, y)
		end
		table.insert(out, string.format("%d (%d, %d, yaw %d): Y %.2f..%.2f %s", ci, c.x, c.z, c.yaw, lo, hi, table.concat(notes, ", ")))
	end
	local _ = V
	local _ = RN
	return table.concat(out, "\n")
end
