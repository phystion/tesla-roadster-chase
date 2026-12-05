-- systems3 (SCREEN 2026-11-24): round15\tools\restand_solara_row.lua made general, so the stood cars of the LOCAL COPY cars2 show their
-- centre screens. For every car of _G.S3_RESTAND.rows (nil = Orbit, Nightfall, Solara) each KIT car of its Workspace.CarPreview.<Car> row
-- (the built entries whose body is the row's: <Car>_New, <Car>_New_Wing, the colour copy, <Car>_Pair) is built again where it stands
-- from the real template and the place's rows; the new car takes the old one's name, place, wing, paint colour (and PaintSetTo) and
-- seated dummy, the old one is destroyed. The Roadsters / V2s of the rows are left as they are.
-- _G.S3_RESTAND.extra (nil = Devlo, Cyclone, Solo): one copy of each, default look, anchored, in a new folder
-- Workspace.CarPreview.Screens (a lane 72 studs behind the Solara row's; rebuilt whole on a re-run), named "<Car>_Screens"; they are
-- kept in _G.S3_STAND.cars[<Car>] = { model, cf, id, Visuals, BodyKits } (NOT in _G.R2_STAND: preview_check.lua's default list stays
-- the three remodelled cars).
-- The game's modules: a fresh clone of ReplicatedStorage.Shared in ServerStorage._Systems3Row (delete it after the checks and stills:
-- the module tables stay alive in _G.R2_STAND / _G.S3_STAND for this Studio session). Run this file; poll _G.S3_RESTAND_TEXT (nil = running).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local A = if type(_G.S3_RESTAND) == "table" then _G.S3_RESTAND else {}
local ROWS = A.rows or { "Orbit", "Nightfall", "Solara" }
local EXTRA = A.extra or { "Devlo", "Cyclone", "Solo" }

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

_G.S3_RESTAND_TEXT = nil
task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		local S = _G.R2_STAND
		assert(S and S.cars, "no _G.R2_STAND in this Studio session")
		for _, car in ROWS do
			local c = S.cars[car]
			assert(c and c.built, "no _G.R2_STAND.cars." .. car)
			assert(workspace.CarPreview:FindFirstChild(car), "no Workspace.CarPreview." .. car)
		end
		CH:SetWaypoint("Before systems3 restand (centre screens)")
		local prev = SS:FindFirstChild("_Systems3Row")
		if prev then prev:Destroy() end
		local sh = RS.Shared:Clone()
		sh.Name = "_Systems3Row"
		sh.Parent = SS
		local Visuals = require(sh.Visuals)
		local Config = require(sh.Config)
		local BodyKits = require(sh.BodyKits)
		local DP = require(sh.DriverPose)
		assert(type(BodyKits.screenFrame) == "function", "the place's BodyKits is not systems3's (no screenFrame)")
		do -- the cabin and wheel meshes in first (as stand_cars.lua)
			local w = Visuals.createRoadster(Instance.new("Folder"), Config.lookAttributes({}), Config)
			local t0 = os.clock()
			while os.clock() - t0 < 20 and not (Visuals.ensureCabin() and Visuals.ensureWheels()) do task.wait(0.25) end
			w:Destroy()
		end
		for _, car in ROWS do
			local c = S.cars[car]
			local row = workspace.CarPreview[car]
			local labels = {}
			for label, e in c.built do
				if e.body == c.id and e.model and e.model.Parent == row then labels[#labels + 1] = label end
			end
			table.sort(labels)
			for _, label in labels do
				local e = c.built[label]
				local old = e.model
				local wing = old:GetAttribute("Wing") or "None"
				local setTo = old:GetAttribute("PaintSetTo")
				local oldPaint
				for _, d in old:GetDescendants() do
					if d:IsA("BasePart") and d:GetAttribute("KitRole") == "Paint" then oldPaint = d.Color end
				end
				local eq = Config.lookAttributes({ Wing = wing })
				eq.Body = c.id
				local holder = Instance.new("Folder")
				local v = Visuals.createRoadster(holder, eq, Config)
				assert(v:GetAttribute("BodyMode") == "Kit", label .. ": not built by KitCar (the Roadster came back)")
				v.Name = label
				pcall(Visuals.setPlate, v, "PREVIEW", false)
				placeByJoints(v, e.cf)
				if oldPaint then
					for _, d in v:GetDescendants() do
						if d:IsA("BasePart") and d:GetAttribute("KitRole") == "Paint" then d.Color = oldPaint end
					end
				end
				if setTo then v:SetAttribute("PaintSetTo", setTo) end
				local dummy = old:FindFirstChild("SeatedDummy")
				if dummy then dummy.Parent = v end
				v.Parent = row
				holder:Destroy()
				old:Destroy()
				local parts, noId, screens = countParts(v)
				e.model, e.parts, e.body = v, parts, c.id
				table.insert(lines, string.format("rebuilt %s (Wing %s): %d parts, %d CenterScreen, %d MeshParts without an id%s%s", label, tostring(v:GetAttribute("Wing")),
					parts, screens, noId, if setTo then ", PaintSetTo " .. setTo else "", if dummy then ", the dummy moved in" else ""))
			end
			c.Visuals, c.Config, c.BodyKits, c.DriverPose = Visuals, Config, BodyKits, DP
		end
		-- the three reduced Creator Store cars, one copy each
		local folder = workspace.CarPreview:FindFirstChild("Screens")
		if folder then folder:Destroy() end
		_G.S3_STAND = { cars = {} }
		if #EXTRA > 0 then
			folder = Instance.new("Folder")
			folder.Name = "Screens"
			for i, car in EXTRA do
				local eq = Config.lookAttributes({})
				eq.Body = car
				local holder = Instance.new("Folder")
				local v = Visuals.createRoadster(holder, eq, Config)
				assert(v:GetAttribute("BodyMode") == "Kit", car .. ": not built by KitCar")
				v.Name = car .. "_Screens"
				local cf = CFrame.new(S.origin + Vector3.new((i - 1) * S.slot, 0, 72))
				placeByJoints(v, cf)
				v.Parent = folder
				holder:Destroy()
				local parts, noId, screens = countParts(v)
				_G.S3_STAND.cars[car] = { model = v, cf = cf, id = car, Visuals = Visuals, BodyKits = BodyKits }
				table.insert(lines, string.format("stood %s at (%.0f, %.2f, %.0f): %d parts, %d CenterScreen, %d MeshParts without an id", v.Name, cf.X, cf.Y, cf.Z, parts, screens, noId))
			end
			folder.Parent = workspace.CarPreview
		end
		CH:SetWaypoint("systems3 restand (centre screens)")
	end)
	_G.S3_RESTAND_TEXT = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
