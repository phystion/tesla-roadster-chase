-- round 13a: Solara's pointed-prow preview stood beside Solara as it is, in the LOCAL COPY cars2's Workspace.CarPreview.SolaraFront
-- (nothing else new in Workspace). Built the game's way (Visuals.createRoadster with Config.lookAttributes), anchored, every car facing -Z,
-- Paint parts set directly to (176, 148, 104) (attribute PaintSetTo), at z +120 from round 2's ORIGIN (the old lanes are at -36 / 0 / 36):
--   x 0   Solara_NOW                 the real row (Solara), no wing
--   x 10  Solara_PROW_PREVIEW        the preview row (SolaraNew, template RoadsterAssets.BodiesPreview.Solara), no wing
--   x 30  Solara_PROW_PREVIEW_Wing   the preview with the Track wing
--   x 45  Solara_PROW_PREVIEW_Dummy  the preview, no wing, a seated R15 dummy (DriverPose's seat, as stand_cars.lua)
-- (round9\tools\stand_modern.lua's helpers, copied.) Registers _G.R2_STAND.cars.SolaraNew (id "SolaraNew") with the labels
-- preview_check.lua and stills_camera.lua read: "SolaraNew_New_Wing" = the wing copy, "SolaraNew_New" = the dummy copy, and every car under
-- its own name. The game's modules: a fresh clone of ReplicatedStorage.Shared in ServerStorage._Round13Front (delete after the checks and
-- stills). The PROW_PREVIEW cars hold EditableMesh parts: NOT SAVE-SAFE (delete CarPreview.SolaraFront and RoadsterAssets.BodiesPreview
-- before a save). Run this file; poll _G.R13_STAND (nil = running).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local CH = game:GetService("ChangeHistoryService")
local ORIGIN = Vector3.new(-5600, -0.22, -2800) -- as stand_cars.lua
local CAR, NEW, Z, RGB = "Solara", "SolaraNew", 120, { 176, 148, 104 }

local function placeByJoints(model, rootCF) -- (as stand_cars.lua)
	local joint = {}
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") and d.Part1 and d.Part0 and d.Part0 ~= d.Part1 and d.Enabled ~= false then
			joint[d.Part1] = d
		end
	end
	local placed = {}
	local root = model.PrimaryPart
	local function place(p)
		if placed[p] then return placed[p] end
		local j = joint[p]
		local cf
		if p == root or not j then
			cf = root.CFrame:ToObjectSpace(p.CFrame)
		else
			cf = place(j.Part0) * j.C0 * j.C1:Inverse()
		end
		placed[p] = cf
		return cf
	end
	local list = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then list[#list + 1] = { d, place(d) } end
	end
	for _, e in list do
		e[1].CFrame = rootCF * e[2]
		e[1].Anchored = true
	end
end

local function seatDummy(DP, carCF) -- (as stand_cars.lua: DriverPose's seated body, hips at x -1.30, z 0.60, scripts stripped)
	local char = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	char.Name = "SeatedDummy"
	for _, d in char:GetDescendants() do
		if d:IsA("LuaSourceContainer") then d:Destroy() end
	end
	local m = DP.measure(char)
	local k = DP.fitScale(m)
	m.scale, m.headTopUnscaled = k, DP.CUSHION_Y + m.thighHalf + (m.hipDrop + m.headUp) * math.cos(math.rad(DP.RECLINE))
	if k < 1 then
		char:ScaleTo(k)
		local m2 = DP.measure(char)
		m2.scale, m2.headTopUnscaled = k, m.headTopUnscaled
		m = m2
	end
	local R = math.rad(DP.RECLINE)
	local hip = Vector3.new(-1.3, DP.CUSHION_Y + m.thighHalf, 0.6)
	local rootCar = CFrame.new(hip) * CFrame.Angles(R, 0, 0) * CFrame.new(0, m.hipDrop, 0)
	local pose = DP.pose(false, DP.RECLINE)
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local joints = {}
	for _, d in char:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			joints[#joints + 1] = { d.Part0, d.C0, d.Part1, d.C1, d.Name }
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			joints[#joints + 1] = { d.Attachment0.Parent, d.Attachment0.CFrame, d.Attachment1.Parent, d.Attachment1.CFrame, d.Name }
		end
	end
	local at = { [hrp] = carCF * rootCar }
	local changed = true
	while changed do
		changed = false
		for _, j in joints do
			if at[j[1]] and not at[j[3]] then
				at[j[3]] = at[j[1]] * j[2] * (pose[j[5]] or CFrame.identity) * j[4]:Inverse()
				changed = true
			end
		end
	end
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			if at[d] then d.CFrame = at[d] end
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	return char, m
end

_G.R13_STAND = nil
task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		CH:SetWaypoint("Before round13 SolaraFront row")
		local top = workspace:FindFirstChild("CarPreview")
		assert(top, "no Workspace.CarPreview")
		local old = top:FindFirstChild("SolaraFront")
		if old then old:Destroy() end
		local prev = SS:FindFirstChild("_Round13Front")
		if prev then prev:Destroy() end
		local sh = RS.Shared:Clone()
		sh.Name = "_Round13Front"
		sh.Parent = SS
		local Visuals = require(sh.Visuals)
		local Config = require(sh.Config)
		local BodyKits = require(sh.BodyKits)
		local DP = require(sh.DriverPose)
		assert(BodyKits.Rows[CAR] and BodyKits.Rows[NEW], "rows " .. CAR .. " / " .. NEW .. " not in the place")
		do -- the cabin and wheel meshes in first (as stand_cars.lua)
			local w = Visuals.createRoadster(Instance.new("Folder"), Config.lookAttributes({}), Config)
			local t0 = os.clock()
			while os.clock() - t0 < 20 and not (Visuals.ensureCabin() and Visuals.ensureWheels()) do task.wait(0.25) end
			w:Destroy()
		end
		local row = Instance.new("Folder")
		row.Name = "SolaraFront"
		row:SetAttribute("Round13", "Solara's pointed prow (EditableMesh preview) beside Solara as it is: NOT SAVE-SAFE, delete before a save")
		_G.R2_STAND = _G.R2_STAND or { origin = ORIGIN, slot = 13, cars = {} }
		local built = {}
		local function build(label, body, wing, x)
			local eq = Config.lookAttributes({ Wing = wing })
			eq.Body = body
			local holder = Instance.new("Folder")
			local v = Visuals.createRoadster(holder, eq, Config)
			v.Name = label
			pcall(Visuals.setPlate, v, "PREVIEW", false)
			local cf = CFrame.new(ORIGIN + Vector3.new(x, 0, Z))
			placeByJoints(v, cf)
			local parts, paint, noId = 0, 0, 0
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
					if d:GetAttribute("KitRole") == "Paint" then
						d.Color = Color3.fromRGB(RGB[1], RGB[2], RGB[3])
						paint += 1
					end
					if d:IsA("MeshPart") and d.MeshId == "" then noId += 1 end
				end
			end
			v:SetAttribute("PaintSetTo", table.concat(RGB, ","))
			v.Parent = row
			holder:Destroy()
			local e = { model = v, cf = cf, body = body, parts = parts }
			built[label] = e
			table.insert(lines, string.format("built %s (row %s, BodyMode %s, Wing %s): %d parts, %d Paint set to %s, %d EditableMesh parts",
				label, body, tostring(v:GetAttribute("BodyMode")), tostring(v:GetAttribute("Wing")), parts, paint, table.concat(RGB, ","), noId))
			return e
		end
		build(CAR .. "_NOW", CAR, "None", 0)
		build(CAR .. "_PROW_PREVIEW", NEW, "None", 10)
		local W = build(CAR .. "_PROW_PREVIEW_Wing", NEW, "Track", 30)
		local N = build(CAR .. "_PROW_PREVIEW_Dummy", NEW, "None", 45)
		local okD, dummy, m = pcall(seatDummy, DP, N.cf)
		if okD then
			dummy.Parent = N.model
			N.dummy, N.dummyMeasure = dummy, m
		else
			table.insert(lines, "FAIL dummy: " .. tostring(dummy))
		end
		built[NEW .. "_New_Wing"] = W
		built[NEW .. "_New"] = N
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { top }
		local lo, hi, n = math.huge, -math.huge, 0
		for _, x in { 0, 10, 30, 45 } do
			for _, dz in { -8, 0, 8 } do
				local r = workspace:Raycast(ORIGIN + Vector3.new(x, 30, Z + dz), Vector3.new(0, -80, 0), params)
				if r then lo, hi, n = math.min(lo, r.Position.Y), math.max(hi, r.Position.Y), n + 1 end
			end
		end
		table.insert(lines, string.format("row at z %+d: ground under its cars y %.2f .. %.2f (%d rays; ORIGIN y %.2f)", Z, lo, hi, n, ORIGIN.Y))
		row.Parent = top
		_G.R2_STAND.cars[NEW] = { name = NEW, id = NEW, z = Z, built = built, Visuals = Visuals, Config = Config, BodyKits = BodyKits, DriverPose = DP }
		CH:SetWaypoint("round13 SolaraFront row")
		table.insert(lines, "-> " .. row:GetFullName())
	end)
	_G.R13_STAND = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
