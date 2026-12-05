-- cabins2 (CABIN2 2026-11-24): stands the Devlo X and the Lambro Solo with their per-car seat cabins in the LOCAL COPY cars2's
-- Workspace.CarPreview.Screens lane, BESIDE what stands there (nothing there is moved or rebuilt), built through the game's own path
-- (Visuals.createRoadster -> KitCar) from the real templates and the place's rows, in the default look (Config.lookAttributes({}): the
-- default paint Liquid Silver), anchored, as cyclone1\tools\stand_cyclone.lua stands its cars:
--   Devlo_Cabin2        slot 4 of the lane (x -5548)   the car alone (first-person stills)
--   Devlo_Cabin2_Dummy  slot 5 (x -5535)               the same car with the real seated R15 dummies "SeatedDummy" (driver) and
--                                                      "SeatedDummyPassenger", seated THE GAME'S WAY (the place's VehicleService addSeats +
--                                                      placeSeats on a stand-in chassis, Seat:Sit + CharacterService fitSeat: the per-car
--                                                      seat and the head cap), drawn by their joints in DriverPose's seated pose from the
--                                                      root the SeatWeld holds, the driver's arms on the BUILT yoke (DriverPose.armRig with
--                                                      the seat's elbow: what other players see), as seats1\tools\restand_dummies.lua
--   Solo_Cabin2         slot 6 (x -5522)
--   Solo_Cabin2_Dummy   slot 7 (x -5509)               the driver only (a one-seat car: no PassengerSeat)
-- The game's modules: a fresh clone of ReplicatedStorage.Shared in ServerStorage._Cabins2Stand (DELETE it after the checks and stills:
-- `_G.CAB2_STAND_ARGS = { mode = "clean" }`; the module tables stay alive in _G.CAB2_STAND for this Studio session). Two undo waypoints.
-- _G.CAB2_STAND_ARGS = { mode = "remove" } deletes the four stood cars again.
-- Registers _G.CAB2_STAND (cyclone1's stand shape: cars.<Car> = { name, id, labels = { wing = <car alone>, new = <dummy car> }, built, Visuals,
-- Config, BodyKits, DriverPose }) for cabins2\tools\preview_check.lua and stills_cabins2.lua. Run this file; poll _G.CAB2_STAND_TEXT.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local SSS = game:GetService("ServerScriptService")
local SES = game:GetService("ScriptEditorService")
local Players = game:GetService("Players")
local CH = game:GetService("ChangeHistoryService")
local A = if type(_G.CAB2_STAND_ARGS) == "table" then _G.CAB2_STAND_ARGS else {}
local ORIGIN = Vector3.new(-5600, -0.22, -2800) -- stand_cars.lua's
local SLOT = 13
local LANE_Z = 72 -- the Screens lane
local CARS = {
	{ id = "Devlo", main = "Devlo_Cabin2", dummy = "Devlo_Cabin2_Dummy", slots = { 4, 5 } },
	{ id = "Solo", main = "Solo_Cabin2", dummy = "Solo_Cabin2_Dummy", slots = { 6, 7 } },
}

if A.mode == "clean" then
	local f = SS:FindFirstChild("_Cabins2Stand")
	if f then
		f:Destroy()
		return "removed ServerStorage._Cabins2Stand"
	end
	return "nothing to remove"
end
if A.mode == "remove" then
	CH:SetWaypoint("Before cabins2 unstand")
	local n = 0
	for _, C in CARS do
		for _, nm in { C.main, C.dummy } do
			local m = workspace.CarPreview.Screens:FindFirstChild(nm)
			if m then
				m:Destroy()
				n += 1
			end
		end
	end
	CH:SetWaypoint("cabins2 unstand")
	_G.CAB2_STAND = nil
	return "removed " .. n .. " stood cars"
end

local function cut(text, a, b)
	local i = assert(string.find(text, a, 1, true), a)
	local j = assert(string.find(text, b, i + #a, true), b)
	return string.sub(text, i, j - 1)
end
local function chunk(src, env, name)
	local fn = assert(loadstring(src, name))
	setfenv(fn, setmetatable(env, { __index = getfenv(1) }))
	return fn()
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
local function draw(rig, rootCF, pose)
	local js = {}
	for _, d in rig:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			js[#js + 1] = { d.Part0, d.C0, d.Part1, d.C1, d.Name }
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			js[#js + 1] = { d.Attachment0.Parent, d.Attachment0.CFrame, d.Attachment1.Parent, d.Attachment1.CFrame, d.Name }
		end
	end
	local at = { [rig.HumanoidRootPart] = rootCF }
	local more = true
	while more do
		more = false
		for _, j in js do
			if at[j[1]] and not at[j[3]] then
				at[j[3]] = at[j[1]] * j[2] * (pose and pose[j[5]] or CFrame.identity) * j[4]:Inverse()
				more = true
			end
		end
	end
	for p, cf in at do
		p.CFrame = cf
	end
end
local function countParts(v)
	local parts, noId, screens, scripts = 0, 0, 0, 0
	for _, d in v:GetDescendants() do
		if d:IsA("LuaSourceContainer") then scripts += 1 end
		if d:IsA("BasePart") then
			parts += 1
			if d:IsA("MeshPart") and d.MeshId == "" then noId += 1 end
			if d.Name == "CenterScreen" then screens += 1 end
		end
	end
	return parts, noId, screens, scripts
end

_G.CAB2_STAND_TEXT = nil
task.spawn(function()
	local lines = {}
	local box
	local ok, err = pcall(function()
		local folder = workspace.CarPreview:FindFirstChild("Screens")
		assert(folder, "no Workspace.CarPreview.Screens")
		-- every spot is free (nothing but the ground within the car's box, CarPreview's own earlier cabins2 cars aside)
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { workspace.Terrain }
		for _, C in CARS do
			for i, s in C.slots do
				local cf = CFrame.new(ORIGIN + Vector3.new(s * SLOT, 0, LANE_Z))
				for _, h in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 2.6, 0), Vector3.new(9, 5, 17), params) do
					local mine = h:IsDescendantOf(folder) and (h:FindFirstAncestor(C.main) or h:FindFirstAncestor(C.dummy))
					assert(mine, "the spot of " .. (if i == 1 then C.main else C.dummy) .. " is not free: " .. h:GetFullName())
				end
			end
		end
		CH:SetWaypoint("Before cabins2 stand")
		local prev = SS:FindFirstChild("_Cabins2Stand")
		if prev then prev:Destroy() end
		box = RS.Shared:Clone()
		box.Name = "_Cabins2Stand"
		box.Parent = SS
		local Visuals = require(box.Visuals)
		local Config = require(box.Config)
		local BK = require(box.BodyKits)
		local DP = require(box.DriverPose)
		local VS = SES:GetEditorSource(SSS.Services.VehicleService):gsub("\r", "")
		local CS = SES:GetEditorSource(SSS.Services.CharacterService):gsub("\r", "")
		local V = chunk(cut(VS, "local SEATS = {", "-- Chassis CFrame for a ground-level CFrame.") .. "\nreturn { addSeats = addSeats, placeSeats = placeSeats }",
			{ GROUP = "Default", BodyKits = BK }, "VS")
		local measureCS = chunk("return function(char)\n" .. cut(CS, "\t-- how far the head reaches above the root", "\tlocal function sitDown()")
			.. "\nreturn headUp, hipDrop, thighHalf\nend", {}, "measure")
		local fitSeat = chunk(cut(CS, "type Fit =", "function CharacterService:seat(") .. "\nreturn fitSeat",
			{ DriverPose = DP, SEAT_MIN_SCALE = BK.Seat.MinScale }, "fitSeat")
		do -- the cabin and wheel meshes in first (as stand_cars.lua)
			local w = Visuals.createRoadster(Instance.new("Folder"), Config.lookAttributes({}), Config)
			local t0 = os.clock()
			while os.clock() - t0 < 20 and not (Visuals.ensureCabin() and Visuals.ensureWheels()) do task.wait(0.25) end
			w:Destroy()
		end
		_G.CAB2_STAND = { origin = ORIGIN, slot = SLOT, cars = {} }
		for _, C in CARS do
			local row = BK.Rows[C.id]
			assert(row and row.seat and row.yoke and row.screen, "the place's BodyKits has no cabins2 row for " .. C.id)
			for _, n in { C.main, C.dummy } do
				local old = folder:FindFirstChild(n)
				if old then
					old:Destroy()
					table.insert(lines, "removed the earlier " .. n)
				end
			end
			local function build(name, slot)
				local cf = CFrame.new(ORIGIN + Vector3.new(slot * SLOT, 0, LANE_Z))
				local eq = Config.lookAttributes({})
				eq.Body = C.id
				local holder = Instance.new("Folder")
				local v = Visuals.createRoadster(holder, eq, Config)
				assert(v:GetAttribute("BodyMode") == "Kit", name .. ": not built by KitCar")
				v.Name = name
				pcall(Visuals.setPlate, v, "PREVIEW", false)
				placeByJoints(v, cf)
				v.Parent = folder
				holder:Destroy()
				local paint = v:FindFirstChild("Paint", true)
				local parts, noId, screens, scripts = countParts(v)
				table.insert(lines, string.format("stood %s at (%.0f, %.2f, %.0f): %d parts, %d CenterScreen, %d MeshParts without an id, %d scripts, CabinMode %s, Paint colour %s (attr Paint %s)",
					name, cf.X, cf.Y, cf.Z, parts, screens, noId, scripts, tostring(v:GetAttribute("CabinMode")), paint and paint.Color:ToHex() or "-", tostring(eq.Paint)))
				return v, cf, parts
			end
			local vMain, cfMain, pMain = build(C.main, C.slots[1])
			local vD, cfD, pD = build(C.dummy, C.slots[2])
			-- the seats on a stand-in chassis 1.85 over the dummy car's ground frame, Body = the car
			local car = Instance.new("Model")
			car.Name = "_Cabins2Car"
			local ch = Instance.new("Part")
			ch.Name = "Chassis"
			ch.Anchored = true
			ch.CanCollide, ch.CanTouch, ch.CanQuery = false, false, false
			ch.Transparency = 1
			ch.Size = Vector3.new(1, 1, 1)
			ch.CFrame = cfD * CFrame.new(0, 1.85, 0)
			ch.Parent = car
			car.PrimaryPart = ch
			car.Parent = workspace
			V.addSeats(car, ch)
			for _, n in { "DriverSeat", "PassengerSeat" } do
				car[n].Anchored = true
			end
			car:SetAttribute("Body", C.id)
			local evicted = {}
			V.placeSeats(car, function(n) table.insert(evicted, n) end)
			local yf = Visuals.yoke(vD) -- the BUILT yoke's frame (car frame)
			local rec = { dummy = nil, passenger = nil }
			for _, who in { { "DriverSeat", "SeatedDummy", "dummy" }, { "PassengerSeat", "SeatedDummyPassenger", "passenger" } } do
				local seat = car:FindFirstChild(who[1])
				if not seat then
					table.insert(lines, string.format("  %s: no %s on this body (evict asked for [%s]): nobody seated there", C.dummy, who[1], table.concat(evicted, ", ")))
					continue
				end
				local rig = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
				rig.Name = who[2]
				for _, d in rig:GetDescendants() do
					if d:IsA("LuaSourceContainer") then
						d:Destroy()
					elseif d:IsA("BasePart") then
						d.Anchored = true
						d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
					end
				end
				rig.Parent = car
				draw(rig, cfD * CFrame.new(0, 40, 0), nil)
				local hu, hd, th = measureCS(rig)
				rig:PivotTo(seat.CFrame * CFrame.new(0, 2.5, 0))
				seat.Disabled = false
				seat:Sit(rig:FindFirstChildOfClass("Humanoid"))
				local sw = assert(seat:FindFirstChild("SeatWeld"), "Seat:Sit made no weld")
				fitSeat(rig, seat, sw, ch, { base = sw.C0, c1 = sw.C1, headUp = hu, hipDrop = hd, thighHalf = th }, who[1] == "PassengerSeat")
				local rootCF = seat.CFrame * sw.C0 * sw.C1:Inverse()
				local R = tonumber(seat:GetAttribute("Recline")) or 0
				draw(rig, rootCF, DP.pose(false, R, who[1] == "PassengerSeat"))
				local spec = BK.seat(C.id, who[1] == "PassengerSeat")
				local held = ""
				if spec.elbow and yf then
					local arm = DP.armRig(rig, R, cfD, yf, spec.elbow)
					if arm then
						draw(rig, rootCF, DP.armPose(arm, 0))
						local off = 0
						for _, side in { "Left", "Right" } do
							local g = rig[side .. "Hand"][side .. "GripAttachment"].WorldPosition
							off = math.max(off, (cfD:PointToObjectSpace(g) - yf * Vector3.new(if side == "Right" then 0.43 else -0.43, -0.01, 0)).Magnitude)
						end
						held = string.format(", hands on the built yoke (up to %.3f off the grips)", off)
					end
				end
				local own = rig:GetAttribute("RE_SeatScale") or rig:GetScale()
				sw:Destroy()
				rig.Parent = vD
				local hum = rig:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				end
				rec[who[3]] = rig
				rec[who[3] .. "Measure"] = { scale = rig:GetScale() / own, headTopUnscaled = -1 }
				local hc = cfD:ToObjectSpace(rig.Head.CFrame)
				table.insert(lines, string.format("  %s.%s: seated by the game's code at x%.4f, head box top %.4f (cap %.2f), head centre (%.3f, %.3f, %.3f)%s",
					C.dummy, who[2], rig:GetScale() / own, hc.Y + rig.Head.Size.Y / 2, spec.headTop or -1, hc.X, hc.Y, hc.Z, held))
			end
			car:Destroy()
			_G.CAB2_STAND.cars[C.id] = {
				name = C.id, id = C.id, labels = { wing = C.main, new = C.dummy },
				built = {
					[C.main] = { model = vMain, cf = cfMain, body = C.id, parts = pMain },
					[C.dummy] = { model = vD, cf = cfD, body = C.id, parts = pD, dummy = rec.dummy, dummyMeasure = rec.dummyMeasure,
						passenger = rec.passenger, passengerMeasure = rec.passengerMeasure },
				},
				Visuals = Visuals, Config = Config, BodyKits = BK, DriverPose = DP,
			}
		end
		CH:SetWaypoint("cabins2 stand")
	end)
	if not ok then
		pcall(function()
			if box then box:Destroy() end
		end)
	end
	local w = workspace:FindFirstChild("_Cabins2Car")
	if w then w:Destroy() end
	_G.CAB2_STAND_TEXT = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
