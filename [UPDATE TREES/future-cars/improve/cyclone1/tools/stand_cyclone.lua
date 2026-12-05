-- cyclone1 (CABIN 2026-11-24): stands the Lambro Cyclone with its glass-roof cabin in the LOCAL COPY cars2's Workspace.CarPreview.Screens,
-- built through the game's own path (Visuals.createRoadster -> KitCar) from the real template and the place's rows:
--   Cyclone_Screens        in place of today's (same name, same spot: the Screens lane's slot 1), default look, anchored
--   Cyclone_Screens_Dummy  the same car one slot along (slot 3), with the real seated R15 dummies as round2\tools\stand_cars.lua seats
--                          them: "SeatedDummy" (the driver: hips x -1.30, z 0.60, DriverPose's seated body, scaled by DriverPose.fitScale
--                          as the game does) and "SeatedDummyPassenger" (the same, mirrored to x +1.30, DriverPose's passenger pose)
-- The game's modules: a fresh clone of ReplicatedStorage.Shared in ServerStorage._Cyclone1Stand (DELETE it after the checks and stills:
-- `_G.CYC1_STAND_ARGS = { mode = "clean" }`; the module tables stay alive in _G for this Studio session).
-- Registers: _G.S3_STAND.cars.Cyclone (the Screens car, for systems3's stills / stood checks) and .CycloneDummy (the dummy car), and
-- _G.CYC1_STAND (for cyclone1\tools\preview_check.lua: "_New_Wing" = Cyclone_Screens, "_New" = Cyclone_Screens_Dummy with the driver).
-- Run this file; poll _G.CYC1_STAND_TEXT (nil = running).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local CH = game:GetService("ChangeHistoryService")
local A = if type(_G.CYC1_STAND_ARGS) == "table" then _G.CYC1_STAND_ARGS else {}
local ORIGIN = Vector3.new(-5600, -0.22, -2800) -- stand_cars.lua's
local SLOT = 13
local LANE_Z = 72 -- the Screens lane (restand_rows.lua)

if A.mode == "clean" then
	local f = SS:FindFirstChild("_Cyclone1Stand")
	if f then
		f:Destroy()
		return "removed ServerStorage._Cyclone1Stand"
	end
	return "nothing to remove"
end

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

-- stand_cars.lua's seatDummy, with the side: x = -1.3 the driver, +1.3 the passenger (DriverPose's passenger pose: arms in the lap)
local function seatDummy(DP, carCF, passenger)
	local char = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	char.Name = if passenger then "SeatedDummyPassenger" else "SeatedDummy"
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
	local hip = Vector3.new(if passenger then 1.3 else -1.3, DP.CUSHION_Y + m.thighHalf, 0.6)
	local rootCar = CFrame.new(hip) * CFrame.Angles(R, 0, 0) * CFrame.new(0, m.hipDrop, 0)
	local pose = DP.pose(false, DP.RECLINE, passenger == true)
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

local function countParts(v)
	local parts, noId, screens = 0, 0, 0
	for _, d in v:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
			if d:IsA("MeshPart") and d.MeshId == "" then noId += 1 end
			if d.Name == "CenterScreen" then screens += 1 end
		end
	end
	return parts, noId, screens
end

_G.CYC1_STAND_TEXT = nil
task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		local folder = workspace.CarPreview:FindFirstChild("Screens")
		assert(folder, "no Workspace.CarPreview.Screens")
		local cfMain = CFrame.new(ORIGIN + Vector3.new(1 * SLOT, 0, LANE_Z))
		local cfDummy = CFrame.new(ORIGIN + Vector3.new(3 * SLOT, 0, LANE_Z))
		-- the dummy car's spot is free (nothing but the ground within its box, outside CarPreview)
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { workspace.CarPreview, workspace.Terrain }
		local hits = workspace:GetPartBoundsInBox(cfDummy * CFrame.new(0, 2.6, 0), Vector3.new(9, 5, 17), params)
		assert(#hits == 0, "the dummy car's spot is not free: " .. (hits[1] and hits[1]:GetFullName() or ""))
		CH:SetWaypoint("Before cyclone1 stand")
		local prev = SS:FindFirstChild("_Cyclone1Stand")
		if prev then prev:Destroy() end
		local sh = RS.Shared:Clone()
		sh.Name = "_Cyclone1Stand"
		sh.Parent = SS
		local Visuals = require(sh.Visuals)
		local Config = require(sh.Config)
		local BodyKits = require(sh.BodyKits)
		local DP = require(sh.DriverPose)
		local row = BodyKits.Rows.Cyclone
		assert(row and row.screen and row.yoke and row.eyePassenger, "the place's BodyKits is not cyclone1's (no Cyclone screen / yoke)")
		do -- the cabin and wheel meshes in first (as stand_cars.lua)
			local w = Visuals.createRoadster(Instance.new("Folder"), Config.lookAttributes({}), Config)
			local t0 = os.clock()
			while os.clock() - t0 < 20 and not (Visuals.ensureCabin() and Visuals.ensureWheels()) do task.wait(0.25) end
			w:Destroy()
		end
		for _, n in { "Cyclone_Screens", "Cyclone_Screens_Dummy" } do
			local old = folder:FindFirstChild(n)
			if old then
				old:Destroy()
				table.insert(lines, "removed the old " .. n)
			end
		end
		local function build(name, cf)
			local eq = Config.lookAttributes({})
			eq.Body = "Cyclone"
			local holder = Instance.new("Folder")
			local v = Visuals.createRoadster(holder, eq, Config)
			assert(v:GetAttribute("BodyMode") == "Kit", name .. ": not built by KitCar")
			v.Name = name
			pcall(Visuals.setPlate, v, "PREVIEW", false)
			placeByJoints(v, cf)
			v.Parent = folder
			holder:Destroy()
			local parts, noId, screens = countParts(v)
			table.insert(lines, string.format("stood %s at (%.0f, %.2f, %.0f): %d parts, %d CenterScreen, %d MeshParts without an id, CabinMode %s",
				name, cf.X, cf.Y, cf.Z, parts, screens, noId, tostring(v:GetAttribute("CabinMode"))))
			return v, parts
		end
		local vMain, pMain = build("Cyclone_Screens", cfMain)
		local vD, pD = build("Cyclone_Screens_Dummy", cfDummy)
		local driver, mDriver = seatDummy(DP, cfDummy, false)
		driver.Parent = vD
		local pass, mPass = seatDummy(DP, cfDummy, true)
		pass.Parent = vD
		table.insert(lines, string.format("seated the default R15 dummies (DriverPose.fitScale x%.3f; unscaled head top %.3f): driver and passenger", mDriver.scale or 1, mDriver.headTopUnscaled or -1))
		_G.S3_STAND = _G.S3_STAND or { cars = {} }
		_G.S3_STAND.cars.Cyclone = { model = vMain, cf = cfMain, id = "Cyclone", Visuals = Visuals, BodyKits = BodyKits }
		_G.S3_STAND.cars.CycloneDummy = { model = vD, cf = cfDummy, id = "Cyclone", Visuals = Visuals, BodyKits = BodyKits }
		_G.CYC1_STAND = { origin = ORIGIN, slot = SLOT, cars = { Cyclone = {
			name = "Cyclone", id = "Cyclone", labels = { wing = "Cyclone_Screens", new = "Cyclone_Screens_Dummy" },
			built = {
				Cyclone_Screens = { model = vMain, cf = cfMain, body = "Cyclone", parts = pMain },
				Cyclone_Screens_Dummy = { model = vD, cf = cfDummy, body = "Cyclone", parts = pD, dummy = driver, dummyMeasure = mDriver, passenger = pass, passengerMeasure = mPass },
			},
			Visuals = Visuals, Config = Config, BodyKits = BodyKits, DriverPose = DP,
		} } }
		CH:SetWaypoint("cyclone1 stand")
	end)
	_G.CYC1_STAND_TEXT = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
