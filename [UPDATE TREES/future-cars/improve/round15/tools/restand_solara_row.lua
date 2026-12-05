-- round 15: the four Solara cars of the LOCAL COPY cars2's Workspace.CarPreview.Solara row (Solara_New, Solara_New_Wing, Solara_Champagne,
-- Solara_Pair) built again where they stand from the REAL template as it is now (the wedge prow: Solara4 Paint / Trim / Accent / HeadLamp)
-- and the round-15 row. Each new car takes the old one's name, place, wing, PaintSetTo colour and seated dummy; the old one is destroyed.
-- The Roadsters and the V2 of the row are left as they are. The game's modules: a fresh clone of ReplicatedStorage.Shared in
-- ServerStorage._Round15Row (delete after the checks and stills); _G.R2_STAND.cars.Solara's modules and `built` entries are replaced, so
-- preview_check.lua and stills_camera.lua read the new cars. Needs _G.R2_STAND.cars.Solara from this Studio session.
-- Run this file; poll _G.R15_STAND (nil = running).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local CAR = "Solara"
local LABELS = { "Solara_New", "Solara_New_Wing", "Solara_Champagne", "Solara_Pair" }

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

_G.R15_STAND = nil
task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		local S = _G.R2_STAND
		local c = S and S.cars and S.cars[CAR]
		assert(c and c.built, "no _G.R2_STAND.cars." .. CAR .. " in this Studio session")
		local row = workspace.CarPreview:FindFirstChild(CAR)
		assert(row, "no Workspace.CarPreview." .. CAR)
		for _, label in LABELS do
			local e = c.built[label]
			assert(e and e.model and e.model.Parent == row and e.cf, "no stood car " .. label)
		end
		CH:SetWaypoint("Before round15 Solara row restand")
		local prev = SS:FindFirstChild("_Round15Row")
		if prev then prev:Destroy() end
		local sh = RS.Shared:Clone()
		sh.Name = "_Round15Row"
		sh.Parent = SS
		local Visuals = require(sh.Visuals)
		local Config = require(sh.Config)
		local BodyKits = require(sh.BodyKits)
		local DP = require(sh.DriverPose)
		assert(BodyKits.Rows[CAR] and BodyKits.Rows[CAR].size.Z > 16.9, "the place's Solara row is not round 15's")
		do -- the cabin and wheel meshes in first (as stand_cars.lua)
			local w = Visuals.createRoadster(Instance.new("Folder"), Config.lookAttributes({}), Config)
			local t0 = os.clock()
			while os.clock() - t0 < 20 and not (Visuals.ensureCabin() and Visuals.ensureWheels()) do task.wait(0.25) end
			w:Destroy()
		end
		for _, label in LABELS do
			local e = c.built[label]
			local old = e.model
			local wing = old:GetAttribute("Wing") or "None"
			local setTo = old:GetAttribute("PaintSetTo")
			local oldPaint
			for _, d in old:GetDescendants() do
				if d:IsA("BasePart") and d:GetAttribute("KitRole") == "Paint" then oldPaint = d.Color end
			end
			local eq = Config.lookAttributes({ Wing = wing })
			eq.Body = CAR
			local holder = Instance.new("Folder")
			local v = Visuals.createRoadster(holder, eq, Config)
			v.Name = label
			pcall(Visuals.setPlate, v, "PREVIEW", false)
			placeByJoints(v, e.cf)
			local parts, noId, paintId = 0, 0, "?"
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
					if d:GetAttribute("KitRole") == "Paint" then
						if oldPaint then d.Color = oldPaint end
						paintId = (d :: any).MeshId
					end
					if d:IsA("MeshPart") and d.MeshId == "" then noId += 1 end
				end
			end
			if setTo then v:SetAttribute("PaintSetTo", setTo) end
			local dummy = old:FindFirstChild("SeatedDummy")
			if dummy then dummy.Parent = v end
			v.Parent = row
			holder:Destroy()
			old:Destroy()
			e.model, e.parts, e.body = v, parts, CAR
			table.insert(lines, string.format("rebuilt %s (Wing %s, BodyMode %s): %d parts, Paint %s, %d parts without an id%s%s",
				label, tostring(v:GetAttribute("Wing")), tostring(v:GetAttribute("BodyMode")), parts, paintId, noId,
				if setTo then ", PaintSetTo " .. setTo else "", if dummy then ", the dummy moved in" else ""))
		end
		c.Visuals, c.Config, c.BodyKits, c.DriverPose = Visuals, Config, BodyKits, DP
		CH:SetWaypoint("round15 Solara row restand")
	end)
	_G.R15_STAND = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
