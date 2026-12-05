-- The yoke-pull close-up's camera, by code: where the driver's head, hands and the yoke land in the picture (the 2.39:1 part of a 16:9 master) and
-- whether any part of the car stands between the lens and them (a ray to each through the real car, Visuals.createRoadster, in a WorldModel under
-- CoreGui). Two bodies seated as CineCast does (tools/rig_check.lua). Edit mode; nothing goes in the place.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/pull_cam.lua", true))()({ eye = { 1.4, -0.35, -0.65 }, at = { -0.15, -0.55, -1.25 }, fov = 50 })
local HS = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local CoreGui = game:GetService("CoreGui")
local check = loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/rig_check.lua", true))()
local AA = RS.Shared.AdminAbuse
local Rig = require(AA.CineRig)
local Cast = require(AA.CineCast)
local Visuals = require(RS.Shared.Visuals)
local GameConfig = require(RS.Shared.Config)

local YOKE_CF = CFrame.new(-1.3, 2.6, -0.36) * CFrame.Angles(math.rad(-20), 0, 0)

return function(opts)
	opts = opts or {}
	local eyeOff = Vector3.new(table.unpack(opts.eye or { 1.4, -0.35, -0.65 }))
	local atOff = Vector3.new(table.unpack(opts.at or { -0.15, -0.55, -1.25 }))
	local fov = opts.fov or 50
	local pull = opts.pull or 0
	local wm = Instance.new("WorldModel")
	wm.Name = "PullCam"
	wm.Parent = CoreGui
	local out = { bodies = {} }
	local okCar, car = pcall(Visuals.createRoadster, wm, GameConfig.lookAttributes(nil), GameConfig)
	if okCar and car then
		pcall(Visuals.place, car, CFrame.new())
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Driver" then
				d:Destroy()
			end
		end
	else
		out.carError = tostring(car)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { wm }
	local holder = Instance.new("Folder")
	holder.Name = "Seated"
	holder.Parent = CoreGui
	local tanV = math.tan(math.rad(fov) / 2)
	local tanH = tanV * 16 / 9
	local pic = 16 / 9 / 2.39 -- the visible picture's share of the master's height
	for _, b in { { "user", Rig.fromUser(opts.user or 79943553) }, { "stand-in", Cast.standIn() } } do
		if not b[2] then
			continue
		end
		local rig = check.seat(b[2], holder, false)
		rig:play(nil, 0)
		local cfs = check.solve(rig, rig.seat)
		local head = cfs[rig.model:FindFirstChild("Head")].Position
		local eye, at = head + eyeOff, head + atOff
		local cam = CFrame.lookAt(eye, at, Vector3.yAxis)
		local yoke = YOKE_CF * CFrame.new(0, 0, pull)
		local points = {
			head = head,
			rightHand = cfs[rig.model:FindFirstChild("RightHand")].Position,
			leftHand = cfs[rig.model:FindFirstChild("LeftHand")].Position,
			yoke = yoke.Position,
			gripR = (yoke * CFrame.new(0.43, 0, 0)).Position,
			gripL = (yoke * CFrame.new(-0.43, 0, 0)).Position,
			roadAhead = Vector3.new(-1.2, 3.0, -6),
		}
		local rows = {}
		for name, p in points do
			local l = cam:PointToObjectSpace(p)
			local depth = -l.Z
			local sx = if depth > 0 then l.X / (depth * tanH) else 99
			local sy = if depth > 0 then l.Y / (depth * tanV * pic) else 99
			local block = "clear"
			if okCar and car then
				local dir = p - eye
				local hit = wm:Raycast(eye, dir.Unit * math.max(0, dir.Magnitude - 0.12), params)
				if hit then
					block = hit.Instance.Name .. string.format(" at %.2f of %.2f", hit.Distance, dir.Magnitude)
				end
			end
			table.insert(rows, string.format("%s: x %.2f y %.2f (%s)", name, sx, sy, block))
		end
		table.sort(rows)
		-- what's at the lens itself (inside a part?)
		local inside = {}
		if okCar and car then
			for _, d in car:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 0.9 then
					local lp = d.CFrame:PointToObjectSpace(eye)
					local h = d.Size / 2
					if math.abs(lp.X) < h.X and math.abs(lp.Y) < h.Y and math.abs(lp.Z) < h.Z then
						table.insert(inside, d.Name)
					end
				end
			end
		end
		table.insert(out.bodies, { name = b[1], eye = { eye.X, eye.Y, eye.Z }, points = rows, lensInside = inside })
	end
	holder:Destroy()
	wm:Destroy()
	return out
end
