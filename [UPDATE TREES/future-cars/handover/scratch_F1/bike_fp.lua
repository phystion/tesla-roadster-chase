-- Neon Rider first-person view: rays from the row's eye over the camera's frame (as fp.py) against the template's parts (a copy in
-- workspace._FC_F1 with CanQuery on; file / cylinder meshes count as their whole box: a conservative test). Destroyed after.
assert(game.PlaceId == 0 and game.Name == "carsmodels.rbxl", "wrong place")
local eye = (_G.BIKE_FP and _G.BIKE_FP.eye) or Vector3.new(0, 4.9, -2.9)
local f = Instance.new("Folder")
f.Name = "_FC_F1"
f.Parent = workspace
local out = {}
local ok, err = pcall(function()
	local m = game.ReplicatedStorage.RoadsterAssets.Bodies.NeonRider:Clone()
	m.Parent = f
	local list = {}
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then p.CanQuery = true list[#list + 1] = p end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { m }
	local function vfov(a)
		local narrow = math.clamp((16 / 9 - a) / (16 / 9 - 4 / 3), 0, 1)
		return math.clamp(math.deg(2 * math.atan(math.tan(math.rad(50)) / a)), 56, 74 + 10 * narrow)
	end
	local nearestAll = math.huge
	for _, p in list do
		local lp = p.CFrame:PointToObjectSpace(eye)
		local h = p.Size / 2
		local c = Vector3.new(math.clamp(lp.X, -h.X, h.X), math.clamp(lp.Y, -h.Y, h.Y), math.clamp(lp.Z, -h.Z, h.Z))
		nearestAll = math.min(nearestAll, (lp - c).Magnitude)
	end
	out[#out + 1] = string.format("eye (%.2f, %.2f, %.2f): nearest part box %.2f", eye.X, eye.Y, eye.Z, nearestAll)
	for _, a in { 2.17, 16 / 9, 4 / 3 } do
		for _, extra in { 0, 36 } do
			local V = vfov(a) + extra
			local tv = math.tan(math.rad(V / 2))
			local th = tv * a
			local cam = CFrame.new(eye) * CFrame.Angles(math.rad(-5), 0, 0)
			local near, up, upHit, all, allHit = math.huge, 0, 0, 0, 0
			for i = 0, 63 do for j = 0, 35 do
				local d = cam:VectorToWorldSpace(Vector3.new(-th + 2 * th * i / 63, -tv + 2 * tv * j / 35, -1).Unit)
				local r = workspace:Raycast(eye, d * 60, params)
				all += 1
				if r then allHit += 1 near = math.min(near, r.Distance) end
				if d.Y > 0 then up += 1 if r then upHit += 1 end end
			end end
			out[#out + 1] = string.format("  aspect %.2f V%.1f: nearest %.2f, above-horizon blocked %.1f%% (%d), all %.0f%%", a, V, near, 100 * upHit / math.max(up, 1), up, 100 * allHit / all)
		end
	end
end)
f:Destroy()
if not ok then out[#out + 1] = "ERROR " .. tostring(err) end
return table.concat(out, "\n")
