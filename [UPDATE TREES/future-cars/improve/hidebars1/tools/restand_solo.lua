-- hidebars1 (HIDEBARS 2026-11-24): re-stands the three stood Lambro Solo cars in cars2's Workspace.CarPreview from the NEW template (the
-- Interior split into Interior + CanopyFrame), each at exactly its old pivot, same name and parent, built the game's way (a fresh clone of
-- ReplicatedStorage.Shared: Visuals.createRoadster -> KitCar), anchored; nothing else is moved:
--   Screens.Solo_Cabin2        default look, plate "PREVIEW" (as stand_cabins2.lua)
--   Screens.Solo_Cabin2_Dummy  default look, plate "PREVIEW"; its seated dummy ("SeatedDummy", tinted: Torso blue, Leg / Foot green, the
--                              rest yellow) is MOVED over from the old car as it stands (the seat place is unchanged)
--   Mounts.Solo_Mounts         default look + the Sport wing raised, plate "PLAYER" (as stand_mounts1.lua)
-- Registers _G.HB1_STAND = { Visuals, cars = { [name] = { model, cf } } } for the stills (stills_hidebars1.lua). The module clone
-- ServerStorage._HideBars1Stand stays until `_G.HB1_RESTAND = { mode = "clean" }`. Two undo waypoints.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local A = if type(_G.HB1_RESTAND) == "table" then _G.HB1_RESTAND else {}
if A.mode == "clean" then
	local f = SS:FindFirstChild("_HideBars1Stand")
	if f then f:Destroy() return "removed ServerStorage._HideBars1Stand" end
	return "nothing to remove"
end
local CARS = {
	{ path = { "Screens", "Solo_Cabin2" }, wing = nil, plate = "PREVIEW" },
	{ path = { "Screens", "Solo_Cabin2_Dummy" }, wing = nil, plate = "PREVIEW", dummies = true },
	{ path = { "Mounts", "Solo_Mounts" }, wing = "Sport", plate = "PLAYER", raise = true },
}
local function placeByJoints(model, rootCF)
	local joint = {}
	for _, d in model:GetDescendants() do
		if d:IsA("JointInstance") and d.Part1 and d.Part0 and d.Part0 ~= d.Part1 and d.Enabled ~= false then joint[d.Part1] = d end
	end
	local placed = {}
	local root = model.PrimaryPart
	local function place(p)
		if placed[p] then return placed[p] end
		local j = joint[p]
		local cf
		if p == root or not j then cf = root.CFrame:ToObjectSpace(p.CFrame) else cf = place(j.Part0) * j.C0 * j.C1:Inverse() end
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
local lines = {}
local ok, err = pcall(function()
	local prev = SS:FindFirstChild("_HideBars1Stand")
	if prev then prev:Destroy() end
	local fo = RS.Shared:Clone()
	fo.Name = "_HideBars1Stand"
	fo.Parent = SS
	local V, Config = require(fo.Visuals), require(fo.Config)
	do
		local w = V.createRoadster(Instance.new("Folder"), Config.lookAttributes({}), Config)
		local t0 = os.clock()
		while os.clock() - t0 < 20 and not (V.ensureCabin() and V.ensureWheels()) do task.wait(0.25) end
		w:Destroy()
	end
	CH:SetWaypoint("Before hidebars1 restand")
	_G.HB1_STAND = { Visuals = V, Config = Config, cars = {} }
	for _, C in CARS do
		local parent = workspace.CarPreview:FindFirstChild(C.path[1])
		local old = parent and parent:FindFirstChild(C.path[2])
		assert(old and old.PrimaryPart, "no CarPreview." .. table.concat(C.path, "."))
		local cf = old.PrimaryPart.CFrame
		local eq = Config.lookAttributes(if C.wing then { Wing = C.wing } else {})
		eq.Body = "Solo"
		local holder = Instance.new("Folder")
		local v = V.createRoadster(holder, eq, Config)
		assert(v:GetAttribute("BodyMode") == "Kit", "not built by KitCar")
		v.Name = old.Name
		pcall(V.setPlate, v, C.plate, false)
		if C.raise then pcall(V.poseWingAt, v, 1) end
		placeByJoints(v, cf)
		local moved = {}
		if C.dummies then
			for _, d in old:GetChildren() do
				if d:IsA("Model") and d:FindFirstChildOfClass("Humanoid") then
					d.Parent = v
					moved[#moved + 1] = d.Name
				end
			end
		end
		old:Destroy()
		v.Parent = parent
		holder:Destroy()
		_G.HB1_STAND.cars[v.Name] = { model = v, cf = cf }
		local frame = v:FindFirstChild("CanopyFrame", true)
		local parts, noId = 0, 0
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				if d:IsA("MeshPart") and d.MeshId == "" then noId += 1 end
			end
		end
		table.insert(lines, string.format("re-stood %s at %s: %d parts, %d MeshParts without an id, CanopyFrame %s (HideInside %s), Wing %s, moved over [%s]",
			v:GetFullName(), tostring(cf.Position), parts, noId, tostring(frame ~= nil), tostring(frame and frame:GetAttribute("HideInside")),
			tostring(v:GetAttribute("Wing")), table.concat(moved, ", ")))
	end
	CH:SetWaypoint("hidebars1 restand")
end)
return (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
