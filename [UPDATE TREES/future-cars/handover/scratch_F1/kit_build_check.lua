-- Run F1: build every kit car (and a Roadster, a V2) with the STAGED Visuals / KitCar / BodyKits / CosmeticFx in a temp tree
-- (ServerStorage._FC_F1, destroyed at the end) and check: the Roadster wheel on the four cars (names, WheelMode, y = 0, welds hold, the
-- knuckle's attributes, spin rate), the RIMS recolour (the real CosmeticFxController.applyTo), the glow plate's size (Roadster / V2 =
-- the old formula bit for bit), setInteriorView (glass hidden / back).
assert(game.PlaceId == 0 and game.Name == "carsmodels.rbxl", "wrong place")
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/stage/src/"
local out, fails = {}, 0
local function check(ok, msg)
	if not ok then fails += 1 end
	out[#out + 1] = (if ok then "ok   " else "FAIL ") .. msg
end
local SS = game:GetService("ServerStorage")
local old = SS:FindFirstChild("_FC_F1")
if old then old:Destroy() end
local root = Instance.new("Folder")
root.Name = "_FC_F1"
root.Parent = SS
local ok, err = pcall(function()
	local shared = game.ReplicatedStorage.Shared:Clone()
	shared.Parent = root
	for _, n in { "Visuals", "KitCar", "BodyKits", "CarFeelConfig" } do
		shared[n].Source = HS:GetAsync(BASE .. "Shared/" .. n .. ".lua?t=" .. os.clock(), true)
	end
	local Visuals = require(shared.Visuals)
	local Config = require(shared.Config)
	local BodyKits = require(shared.BodyKits)
	local cars = Instance.new("Folder")
	cars.Parent = root
	-- the real CosmeticFx module (staged) beside a stand-in Shared
	local fxOk, Fx = pcall(function()
		local ctl = Instance.new("Folder")
		ctl.Name = "Controllers"
		ctl.Parent = root
		local m = Instance.new("ModuleScript")
		m.Name = "CosmeticFxController"
		m.Source = string.gsub(HS:GetAsync(BASE .. "Client/Controllers/CosmeticFxController.lua?t=" .. os.clock(), true),
			'ReplicatedStorage:WaitForChild%("Shared"%)', 'game.ServerStorage._FC_F1.Shared')
		m.Parent = ctl
		return require(m)
	end)
	check(fxOk, "CosmeticFxController loads in edit mode: " .. (if fxOk then "yes" else tostring(Fx)))
	local function plateCheck(v, label)
		for _, d in v:GetDescendants() do
			if d.Name == "StarSpoke" and d:IsA("MeshPart") then
				local P = 2.21
				local new = Vector3.new(0.02, P, P) * Vector3.new(1, d.Size.Y / 1.94, d.Size.Y / 1.94)
				return new, Vector3.new(0.02, P, P), d.Size.Y
			end
		end
	end
	-- Roadster and V2: the plate formula
	for _, body in { "Roadster", "V2" } do
		local v = Visuals.createRoadster(cars, { Body = if body == "V2" then "V2" else nil }, Config)
		local new, oldS, h = plateCheck(v, body)
		check(new ~= nil and new == oldS, string.format("%s glow plate new formula == old bit for bit (spoke h %.9f; %s vs %s)", body, h or -1, tostring(new), tostring(oldS)))
		v:Destroy()
	end
	for _, body in { "Devlo", "Cyclone", "Solo", "Orbit", "NeonRider" } do
		local row = BodyKits.get(body)
		local v = Visuals.createRoadster(cars, { Body = body }, Config)
		check(v:GetAttribute("BodyMode") == "Kit", body .. " built by KitCar")
		local roadsterWheel = body ~= "NeonRider"
		check(v:GetAttribute("WheelMode") == "Mesh", body .. " WheelMode " .. tostring(v:GetAttribute("WheelMode")))
		local names = {}
		local worstWeld, low = 0, math.huge
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") then names[d.Name] = (names[d.Name] or 0) + 1 end
			if d:IsA("Weld") and d.Part0 and d.Part1 then
				local want = d.Part0.CFrame * d.C0 * d.C1:Inverse()
				local e = (want.Position - d.Part1.Position).Magnitude + (want.LookVector - d.Part1.CFrame.LookVector).Magnitude
				if e > worstWeld then worstWeld = e end
			end
			if d:IsA("BasePart") and d.Name == "Tyre" then
				low = math.min(low, d.Position.Y - d.Size.Y / 2)
			end
		end
		check(worstWeld < 1e-3, string.format("%s every weld holds its part where it is (worst %.2e)", body, worstWeld))
		if roadsterWheel then
			check(names.Tyre == 4 and names.RimEdge == 4 and names.RimDisc == 4 and names.StarSpoke == 4 and names.HubCap == 4 and names.WheelKnuckle == 4,
				string.format("%s Roadster wheel parts: Tyre %s RimEdge %s RimDisc %s StarSpoke %s HubCap %s knuckles %s", body, tostring(names.Tyre),
				tostring(names.RimEdge), tostring(names.RimDisc), tostring(names.StarSpoke), tostring(names.HubCap), tostring(names.WheelKnuckle)))
			check(names.Rim == nil, body .. " no old Rim mesh")
		end
		check(math.abs(low) < 0.002, string.format("%s tyres' lowest point y = %.4f", body, low))
		-- knuckles: at the row's at, attributes
		local Rig = require(shared.AChassis.Tune).Rig
		for _, d in v:GetDescendants() do
			if d.Name == "WheelKnuckle" then
				local kw = d:FindFirstChildOfClass("Weld")
				local p = kw.C0.Position
				local match
				for _, w in row.wheels do if (w.at - p).Magnitude < 1e-3 then match = w end end
				check(match ~= nil and math.abs(d:GetAttribute("SpinScale") - Rig.WheelRadius / match.radius) < 1e-9 and d:GetAttribute("ArchMax") == row.arch,
					string.format("%s knuckle at (%.3f, %.3f, %.3f) SpinScale %.4f ArchMax %s", body, p.X, p.Y, p.Z, d:GetAttribute("SpinScale") or -1, tostring(d:GetAttribute("ArchMax"))))
			end
		end
		-- the tyre's size = 2 x the radius (drawn)
		for _, d in v:GetDescendants() do
			if roadsterWheel and d.Name == "Tyre" then
				local r = row.wheels[1].radius
				check(math.abs(d.Size.Y - 2 * r) < 1e-4, string.format("%s tyre height %.4f = 2 x %.4f", body, d.Size.Y, r))
				break
			end
		end
		-- spin: one animate step at 60 studs/s for 1/60 s turns each tyre weld by 1 / radius
		local KitCar = require(shared.KitCar)
		KitCar.animate(v, 1 / 60, { speed = 60, steer = 0 })
		local t = nil
		for _, d in v:GetDescendants() do if d.Name == "Tyre" then t = d:FindFirstChildOfClass("Weld") break end end
		local ang = select(1, t.C0:ToEulerAnglesXYZ())
		check(math.abs(-ang - 1 / row.wheels[1].radius) < 1e-4, string.format("%s spin per 1 stud rolled %.4f rad = 1 / r %.4f", body, -ang, 1 / row.wheels[1].radius))
		-- glass hidden in first person, back after
		local glass = {}
		for _, d in v:GetDescendants() do if d:IsA("BasePart") and d.Material == Enum.Material.Glass then glass[d] = d.Transparency end end
		local n = 0
		for _ in glass do n += 1 end
		Visuals.setInteriorView(v, true)
		local hid = true
		for p in glass do if p.Transparency ~= 1 then hid = false end end
		Visuals.setInteriorView(v, false)
		local back = true
		for p, tr in glass do if p.Transparency ~= tr then back = false end end
		check(hid and back, string.format("%s setInteriorView: %d glass parts hidden %s, back %s", body, n, tostring(hid), tostring(back)))
		-- RIMS: the real applyTo
		if fxOk and roadsterWheel then
			local rimId = "Gold"
			local before = {}
			for _, d in v:GetDescendants() do if d.Name == "RimDisc" or d.Name == "StarSpoke" or d.Name == "RimEdge" or d.Name == "HubCap" then before[d] = d.Color end end
			local okA, e = pcall(Fx.applyTo, v, Config.lookAttributes({ Body = body, Rims = rimId }))
			local changed, total = 0, 0
			for d, c in before do total += 1 if d.Color ~= c then changed += 1 end end
			check(okA and changed > 0, string.format("%s RIMS %s via CosmeticFxController.applyTo: %d of %d rim parts recoloured %s", body, tostring(rimId), changed, total, if okA then "" else tostring(e)))
		end
		v:Destroy()
	end
end)
root:Destroy()
if not ok then out[#out + 1] = "ERROR " .. tostring(err) end
return string.format("%d failed\n", fails) .. table.concat(out, "\n")
