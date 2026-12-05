-- round 9a: the modern restyle stood beside the cars as they are, in the LOCAL COPY cars2's Workspace.CarPreview.Modern (nothing else in
-- Workspace). Per car one group (a Folder Modern.<Car>), every car facing -Z, built the game's way (Visuals.createRoadster with
-- Config.lookAttributes), anchored, Paint parts set directly to the car's proposed default colour (attribute PaintSetTo):
--   x 0   <Car>_NOW                    the real row (<Car>), no wing
--   x 10  <Car>_MODERN_PREVIEW         the preview row (<Car>New, template RoadsterAssets.BodiesPreview.<Car>), no wing
--   x 30  <Car>_MODERN_PREVIEW_Wing    the preview with the Track wing
--   x 45  <Car>_MODERN_PREVIEW_Dummy   the preview, no wing, a seated R15 dummy (DriverPose's seat, as stand_cars.lua)
--   (Orbit only) x -30, 10 up: Orbit_MODERN_PREVIEW_Lifted, for the view from below (stills_camera.lua hides it in every other view)
-- The groups stand at z +120 / +175 / +230 from round 2's ORIGIN (the three old lanes are at -36 / 0 / 36): 39+ studs between groups.
-- Registers _G.R2_STAND.cars["<Car>New"] (id "<Car>New") with the labels preview_check.lua and stills_camera.lua read:
-- "<Car>New_New_Wing" = the wing copy, "<Car>New_New" = the dummy copy, "<Car>New_Lifted", and every car under its own name.
-- The game's modules: a fresh clone of ReplicatedStorage.Shared in ServerStorage._Round9Modern (delete after the checks and stills).
-- The MODERN_PREVIEW cars hold EditableMesh parts: NOT SAVE-SAFE (delete CarPreview.Modern and RoadsterAssets.BodiesPreview before a save).
-- Run this file; poll _G.R9_STAND (nil = running).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local CH = game:GetService("ChangeHistoryService")
local ORIGIN = Vector3.new(-5600, -0.22, -2800) -- as stand_cars.lua
-- (round 10a) _G.R9_STAND_CARS = a list of these rows to rebuild only those cars' groups; the row's other groups stay as they are
local CARS = _G.R9_STAND_CARS or {
	{ car = "Orbit", z = 120, rgb = { 255, 198, 26 }, lifted = 10 },
	{ car = "Nightfall", z = 175, rgb = { 34, 22, 58 } },
	{ car = "Solara", z = 230, rgb = { 176, 148, 104 } },
}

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

_G.R9_STAND = nil
task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		CH:SetWaypoint("Before round9 Modern row")
		local top = workspace:FindFirstChild("CarPreview")
		assert(top, "no Workspace.CarPreview")
		local old = top:FindFirstChild("Modern")
		if old and not _G.R9_STAND_CARS then old:Destroy() end
		if old and _G.R9_STAND_CARS then
			for _, c in CARS do
				local g = old:FindFirstChild(c.car)
				if g then g:Destroy() end
			end
		end
		local prev = SS:FindFirstChild("_Round9Modern")
		if prev then prev:Destroy() end
		local sh = RS.Shared:Clone()
		sh.Name = "_Round9Modern"
		sh.Parent = SS
		local Visuals = require(sh.Visuals)
		local Config = require(sh.Config)
		local BodyKits = require(sh.BodyKits)
		local DP = require(sh.DriverPose)
		do -- the cabin and wheel meshes in first (as stand_cars.lua)
			local w = Visuals.createRoadster(Instance.new("Folder"), Config.lookAttributes({}), Config)
			local t0 = os.clock()
			while os.clock() - t0 < 20 and not (Visuals.ensureCabin() and Visuals.ensureWheels()) do task.wait(0.25) end
			w:Destroy()
		end
		local row = (_G.R9_STAND_CARS and top:FindFirstChild("Modern")) or Instance.new("Folder")
		row.Name = "Modern"
		row:SetAttribute("Round9", "the modern restyle (EditableMesh previews) beside the cars as they are: NOT SAVE-SAFE, delete before a save")
		_G.R2_STAND = _G.R2_STAND or { origin = ORIGIN, slot = 13, cars = {} }
		for _, c in CARS do
			local group = Instance.new("Folder")
			group.Name = c.car
			local newId = c.car .. "New"
			assert(BodyKits.Rows[c.car] and BodyKits.Rows[newId], "rows " .. c.car .. " / " .. newId .. " not in the place")
			local built = {}
			local function build(label, body, wing, x, up)
				local eq = Config.lookAttributes({ Wing = wing })
				eq.Body = body
				local holder = Instance.new("Folder")
				local v = Visuals.createRoadster(holder, eq, Config)
				v.Name = label
				pcall(Visuals.setPlate, v, "PREVIEW", false)
				local cf = CFrame.new(ORIGIN + Vector3.new(x, up or 0, c.z))
				placeByJoints(v, cf)
				local parts, paint, noId = 0, 0, 0
				for _, d in v:GetDescendants() do
					if d:IsA("BasePart") then
						parts += 1
						if d:GetAttribute("KitRole") == "Paint" then
							d.Color = Color3.fromRGB(c.rgb[1], c.rgb[2], c.rgb[3])
							paint += 1
						end
						if d:IsA("MeshPart") and d.MeshId == "" then noId += 1 end
					end
				end
				v:SetAttribute("PaintSetTo", table.concat(c.rgb, ","))
				v.Parent = group
				holder:Destroy()
				local e = { model = v, cf = cf, body = body, parts = parts }
				built[label] = e
				table.insert(lines, string.format("built %s (row %s, BodyMode %s, Wing %s): %d parts, %d Paint set to %s, %d EditableMesh parts",
					label, body, tostring(v:GetAttribute("BodyMode")), tostring(v:GetAttribute("Wing")), parts, paint, table.concat(c.rgb, ","), noId))
				return e
			end
			build(c.car .. "_NOW", c.car, "None", 0)
			build(c.car .. "_MODERN_PREVIEW", newId, "None", 10)
			local W = build(c.car .. "_MODERN_PREVIEW_Wing", newId, "Track", 30)
			local N = build(c.car .. "_MODERN_PREVIEW_Dummy", newId, "None", 45)
			local okD, dummy, m = pcall(seatDummy, DP, N.cf)
			if okD then
				dummy.Parent = N.model
				N.dummy, N.dummyMeasure = dummy, m
			else
				table.insert(lines, "FAIL dummy in " .. c.car .. ": " .. tostring(dummy))
			end
			built[newId .. "_New_Wing"] = W
			built[newId .. "_New"] = N
			if c.lifted then
				built[newId .. "_Lifted"] = build(c.car .. "_MODERN_PREVIEW_Lifted", newId, "None", -30, c.lifted)
			end
			-- the ground under each car (terrain / parts other than our cars), to see that the group stands on flat ground
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { top }
			local hs = {}
			for _, x in { 0, 10, 30, 45 } do
				for _, dz in { -7, 0, 7 } do
					local r = workspace:Raycast(ORIGIN + Vector3.new(x, 30, c.z + dz), Vector3.new(0, -80, 0), params)
					if r then hs[#hs + 1] = r.Position.Y end
				end
			end
			local lo, hi = math.huge, -math.huge
			for _, h in hs do lo, hi = math.min(lo, h), math.max(hi, h) end
			table.insert(lines, string.format("%s group at z %+d: ground under its cars y %.2f .. %.2f (%d rays; ORIGIN y %.2f)", c.car, c.z, lo, hi, #hs, ORIGIN.Y))
			group.Parent = row
			_G.R2_STAND.cars[newId] = { name = newId, id = newId, z = c.z, built = built, Visuals = Visuals, Config = Config, BodyKits = BodyKits,
				DriverPose = DP }
		end
		row.Parent = top
		CH:SetWaypoint("round9 Modern row")
		table.insert(lines, "-> " .. row:GetFullName())
	end)
	_G.R9_STAND = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
