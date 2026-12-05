-- mounts1 (MOUNTS 2026-11-24): stands the Devlo X, the Lambro Solo and the Lambro Cyclone with their wing / plate mounts in the LOCAL COPY
-- cars2's Workspace.CarPreview, in a NEW folder "Mounts" on a free lane (z -2692, 36 behind the Screens lane; nothing that stands is
-- moved), 20 studs apart, built through the game's own path (Visuals.createRoadster -> KitCar) from the real templates and the place's
-- rows, default look (Liquid Silver) + the Sport wing (raised, as a wing item stands in the world), the plate "PLAYER", anchored:
--   Devlo_Mounts (x -5600: it has no `wing`, so the Sport item shows nothing), Solo_Mounts (x -5580), Cyclone_Mounts (x -5560)
-- _G.MNT1_STAND_ARGS = { mode = "pose", p = 0 | 1 } poses the stood cars' wings (0 stowed, 1 raised) and puts every part where its welds
-- say; { mode = "rejected" } stands Devlo_Mounts_RejectedWing (x -5540: the Devlo with the best REJECTED wing try, at (0, 2.63, 4.5), width
-- 3.4, in a clone row only) for the stills; { mode = "unrejected" } removes it; { mode = "remove" } removes all; { mode = "clean" } deletes
-- the module clone ServerStorage._Mounts1Stand (the module tables stay alive in _G.MNT1_STAND for this session). Waypoints round each write.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local A = if type(_G.MNT1_STAND_ARGS) == "table" then _G.MNT1_STAND_ARGS else {}
local ORIGIN = Vector3.new(-5600, -0.22, -2800)
local LANE_Z, STEP = 108, 20
local CARS = { { id = "Devlo", name = "Devlo_Mounts", slot = 0 }, { id = "Solo", name = "Solo_Mounts", slot = 1 }, { id = "Cyclone", name = "Cyclone_Mounts", slot = 2 } }
local REJECTED = { id = "Devlo", name = "Devlo_Mounts_RejectedWing", slot = 3, wing = { at = Vector3.new(0, 2.63, 4.5), normal = Vector3.new(0, 1, 0), width = 3.4 } }

local function placeByJoints(model, rootCF)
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
local function folder()
	local f = workspace.CarPreview:FindFirstChild("Mounts")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Mounts"
		f.Parent = workspace.CarPreview
	end
	return f
end

if A.mode == "clean" then
	local f = SS:FindFirstChild("_Mounts1Stand")
	if f then f:Destroy() return "removed ServerStorage._Mounts1Stand" end
	return "nothing to remove"
end
if A.mode == "remove" or A.mode == "unrejected" then
	CH:SetWaypoint("Before mounts1 unstand")
	local f = workspace.CarPreview:FindFirstChild("Mounts")
	local n = 0
	if f then
		for _, c in f:GetChildren() do
			if A.mode == "remove" or c.Name == REJECTED.name then c:Destroy() n += 1 end
		end
		if A.mode == "remove" then f:Destroy() end
	end
	CH:SetWaypoint("mounts1 unstand")
	return "removed " .. n
end
local S = _G.MNT1_STAND
if A.mode == "pose" then
	assert(S, "stand first")
	CH:SetWaypoint("Before mounts1 pose")
	local out = {}
	for _, c in S.cars do
		if c.model and c.model.Parent then
			pcall(S.Visuals.poseWingAt, c.model, A.p)
			placeByJoints(c.model, c.cf)
			table.insert(out, c.model.Name)
		end
	end
	CH:SetWaypoint("mounts1 pose " .. tostring(A.p))
	return "posed " .. tostring(A.p) .. ": " .. table.concat(out, ", ")
end

local function standOne(mods, C, wingOverride)
	local f = folder()
	local cf = CFrame.new(ORIGIN + Vector3.new(C.slot * STEP, 0, LANE_Z))
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace.Terrain }
	for _, h in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 2.6, 0), Vector3.new(9, 5, 17), params) do
		assert(h:FindFirstAncestor(C.name) and h:IsDescendantOf(f), "the spot of " .. C.name .. " is not free: " .. h:GetFullName())
	end
	local old = f:FindFirstChild(C.name)
	if old then old:Destroy() end
	local BK = mods.BodyKits
	local kept = BK.Rows[C.id]
	if wingOverride then
		local r = table.clone(kept)
		r.wing = wingOverride
		BK.Rows[C.id] = r
	end
	local eq = mods.Config.lookAttributes({ Wing = "Sport" })
	eq.Body = C.id
	local holder = Instance.new("Folder")
	local ok, v = pcall(mods.Visuals.createRoadster, holder, eq, mods.Config)
	BK.Rows[C.id] = kept
	assert(ok, tostring(v))
	v.Name = C.name
	pcall(mods.Visuals.setPlate, v, "PLAYER", false)
	pcall(mods.Visuals.poseWingAt, v, 1)
	placeByJoints(v, cf)
	v.Parent = f
	holder:Destroy()
	local parts, noId, scripts = 0, 0, 0
	for _, d in v:GetDescendants() do
		if d:IsA("LuaSourceContainer") then scripts += 1 end
		if d:IsA("BasePart") then
			parts += 1
			if d:IsA("MeshPart") and d.MeshId == "" then noId += 1 end
		end
	end
	local paint = v:FindFirstChild("Paint", true)
	return v, cf, string.format("stood %s at (%.0f, %.2f, %.0f): %d parts, %d MeshParts without an id, %d scripts, Wing %s, LicensePlate %s, Paint %s",
		C.name, cf.X, cf.Y, cf.Z, parts, noId, scripts, tostring(v:GetAttribute("Wing")), tostring(v:FindFirstChild("LicensePlate", true) ~= nil), paint and paint.Color:ToHex() or "-")
end

local lines = {}
local ok, err = pcall(function()
	CH:SetWaypoint("Before mounts1 stand")
	local mods = S and S.mods
	if not (mods and mods.folder and mods.folder.Parent) then
		local prev = SS:FindFirstChild("_Mounts1Stand")
		if prev then prev:Destroy() end
		local fo = RS.Shared:Clone()
		fo.Name = "_Mounts1Stand"
		fo.Parent = SS
		mods = { folder = fo, Visuals = require(fo.Visuals), Config = require(fo.Config), BodyKits = require(fo.BodyKits) }
		local w = mods.Visuals.createRoadster(Instance.new("Folder"), mods.Config.lookAttributes({}), mods.Config)
		local t0 = os.clock()
		while os.clock() - t0 < 20 and not (mods.Visuals.ensureCabin() and mods.Visuals.ensureWheels()) do task.wait(0.25) end
		w:Destroy()
	end
	S = S or { cars = {} }
	S.mods, S.Visuals = mods, mods.Visuals
	if A.mode == "rejected" then
		local v, cf, line = standOne(mods, REJECTED, REJECTED.wing)
		S.cars.Rejected = { model = v, cf = cf, id = "Devlo" }
		table.insert(lines, line)
	else
		for _, C in CARS do
			local v, cf, line = standOne(mods, C)
			S.cars[C.id] = { model = v, cf = cf, id = C.id }
			table.insert(lines, line)
		end
	end
	_G.MNT1_STAND = S
	CH:SetWaypoint("mounts1 stand")
end)
return (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
