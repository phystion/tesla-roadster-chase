-- round 8a: two Orbits side by side in the LOCAL COPY cars2's Workspace.CarPreview.OrbitBonnet, for the bonnet comparison:
--   Orbit_Bonnet_OLD          row "Orbit"    (the real template, the twin louvred vents)
--   Orbit_Bonnet_NEW_PREVIEW  row "OrbitNew" (RoadsterAssets.BodiesPreview.Orbit: Paint + Trim from the round-5 OBJs, one cowl vent panel)
-- Built the game's way (Visuals.createRoadster with Config.lookAttributes, Wing None), anchored, both facing -Z, centres 10 studs apart
-- along +X at ORIGIN + (0, 0, 72) (the lane after round 2's Orbit / Nightfall / Solara rows); each car's Paint parts set directly to
-- Orbit Yellow (255, 198, 26), attribute PaintSetTo. The game's modules: a fresh clone of ReplicatedStorage.Shared in
-- ServerStorage._Round8Bonnet (delete it after the stills; the built cars do not need it). Registers the pair as
-- _G.R2_STAND.cars.OrbitBonnet (id "OrbitNew") for round2\tools\stills_camera.lua `target`. Poll _G.R8_STAND (nil = running).
-- The NEW_PREVIEW car holds EditableMesh parts: NOT SAVE-SAFE, delete CarPreview.OrbitBonnet before a save.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local CH = game:GetService("ChangeHistoryService")
local ORIGIN = Vector3.new(-5600, -0.22, -2800) -- as stand_cars.lua
local Z = 72
local GAP = 10
local YELLOW = { 255, 198, 26 }
local CARS = { { label = "Orbit_Bonnet_OLD", row = "Orbit", x = 0 }, { label = "Orbit_Bonnet_NEW_PREVIEW", row = "OrbitNew", x = GAP } }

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

_G.R8_STAND = nil
task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		CH:SetWaypoint("Before round8 Orbit bonnet pair")
		local top = workspace:FindFirstChild("CarPreview")
		assert(top, "no Workspace.CarPreview")
		local old = top:FindFirstChild("OrbitBonnet")
		if old then old:Destroy() end
		local prev = SS:FindFirstChild("_Round8Bonnet")
		if prev then prev:Destroy() end
		local sh = RS.Shared:Clone()
		sh.Name = "_Round8Bonnet"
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
		local lane = Instance.new("Folder")
		lane.Name = "OrbitBonnet"
		lane:SetAttribute("Lane", Z)
		lane:SetAttribute("Round8", "Orbit's bonnet, old (real template) vs new (EditableMesh preview): NOT SAVE-SAFE, delete before a save")
		local built = {}
		for _, c in CARS do
			local row = BodyKits.Rows[c.row]
			assert(row and row.module == "KitCar", "no KitCar row " .. c.row)
			local eq = Config.lookAttributes({ Wing = "None" })
			eq.Body = c.row
			local holder = Instance.new("Folder")
			local v = Visuals.createRoadster(holder, eq, Config)
			v.Name = c.label
			pcall(Visuals.setPlate, v, "PREVIEW", false)
			local cf = CFrame.new(ORIGIN + Vector3.new(c.x, 0, Z))
			placeByJoints(v, cf)
			local n, parts, noId = 0, 0, 0
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
					if d:GetAttribute("KitRole") == "Paint" then
						d.Color = Color3.fromRGB(YELLOW[1], YELLOW[2], YELLOW[3])
						n += 1
					end
					if d:IsA("MeshPart") and d.MeshId == "" then noId += 1 end
				end
			end
			v:SetAttribute("PaintSetTo", table.concat(YELLOW, ","))
			v.Parent = lane
			holder:Destroy()
			built[c.label] = { model = v, cf = cf, body = c.row, parts = parts }
			table.insert(lines, string.format("built %s (row %s, BodyMode %s, Wing %s): %d parts, %d Paint parts set to %s, %d MeshParts without an asset id",
				c.label, c.row, tostring(v:GetAttribute("BodyMode")), tostring(v:GetAttribute("Wing")), parts, n, table.concat(YELLOW, ","), noId))
		end
		lane.Parent = top
		_G.R2_STAND = _G.R2_STAND or { cars = {} }
		_G.R2_STAND.cars.OrbitBonnet = { name = "OrbitBonnet", id = "OrbitNew", z = Z, built = built, Visuals = Visuals, Config = Config,
			BodyKits = BodyKits, DriverPose = DP }
		CH:SetWaypoint("round8 Orbit bonnet pair")
		table.insert(lines, "-> " .. lane:GetFullName() .. string.format(" (z %+d, centres %d apart)", Z, GAP))
	end)
	_G.R8_STAND = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
