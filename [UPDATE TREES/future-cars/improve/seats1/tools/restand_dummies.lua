-- seats1 (SEATS 2026-11-24): the Lambro Cyclone's stood dummy car (cyclone1's Workspace.CarPreview.Screens.Cyclone_Screens_Dummy) gets
-- its two seated R15 dummies again, seated THE GAME'S WAY with this round's code: the real texts of the staged VehicleService
-- (addSeats + placeSeats on a stand-in chassis 1.85 over the car's ground frame, Body = "Cyclone") and CharacterService (Seat:Sit, then
-- fitSeat: the exact head cap, the scaling), then every part drawn by the rig's joints in DriverPose's seated pose from the root the
-- SeatWeld holds (what every client draws). The rigs are the default R15 (Players:CreateHumanoidModelFromDescription), first stood on
-- their joints as a simulated character stands. Replaces "SeatedDummy" / "SeatedDummyPassenger" in that car and _G.CYC1_STAND's
-- references, so cyclone1\tools\measure_heads.lua measures them. LOCAL COPY cars2 only; two undo waypoints; the stand-in chassis and
-- ServerStorage._Seats1R are deleted before it returns.
-- Options (_G.SEATS1_RESTAND): headTop = number (try another cap: overrides the seats' HeadTop attribute; nil = the staged row's),
-- desc = { HeightScale = ..., ... } (another HumanoidDescription for both), bk = path of the BodyKits to read (nil = seats1's staged).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local HS = game:GetService("HttpService")
local SS = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local CH = game:GetService("ChangeHistoryService")
local O = if type(_G.SEATS1_RESTAND) == "table" then _G.SEATS1_RESTAND else {}
local I = "%5BUPDATE%20TREES/future-cars/improve/"
local function get(p)
	return (HS:GetAsync("http://127.0.0.1:58761/" .. p:gsub(" ", "%%20") .. "?t=" .. os.clock(), true):gsub("\r", ""))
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
local C = _G.CYC1_STAND and _G.CYC1_STAND.cars.Cyclone
assert(C, "run cyclone1\\tools\\stand_cyclone.lua first")
local B = C.built.Cyclone_Screens_Dummy
assert(B and B.model and B.model.Parent, "no Cyclone_Screens_Dummy")
local carCF = B.cf

local box = SS:FindFirstChild("_Seats1R")
if box then
	box:Destroy()
end
box = Instance.new("Folder")
box.Name = "_Seats1R"
box.Parent = SS
local lines = {}
local ok, err = pcall(function()
	local bkSrc = get(O.bk or (I .. "seats1/stage/src/Shared/BodyKits.lua"))
	local a = Instance.new("ModuleScript")
	a.Name = "BodyKits"
	a.Source = bkSrc
	a.Parent = box
	local b = Instance.new("ModuleScript")
	b.Name = "DriverPose"
	b.Source = get(I .. "seats1/stage/src/Shared/DriverPose.lua")
	b.Parent = box
	local BK, DP = require(a), require(b)
	local VS = get(I .. "seats1/stage/src/Server/Services/VehicleService.lua")
	local CS = get(I .. "seats1/stage/src/Server/Services/CharacterService.lua")
	local V = chunk(cut(VS, "local SEATS = {", "-- Chassis CFrame for a ground-level CFrame.") .. "\nreturn { addSeats = addSeats, placeSeats = placeSeats }",
		{ GROUP = "Default", BodyKits = BK }, "VS")
	local measureCS = chunk("return function(char)\n" .. cut(CS, "\t-- how far the head reaches above the root", "\tlocal function sitDown()")
		.. "\nreturn headUp, hipDrop, thighHalf\nend", {}, "measure")
	local fitSeat = chunk(cut(CS, "type Fit =", "function CharacterService:seat(") .. "\nreturn fitSeat",
		{ DriverPose = DP, SEAT_MIN_SCALE = BK.Seat.MinScale }, "fitSeat")

	CH:SetWaypoint("Before seats1 restand dummies")
	-- the stand-in car: a chassis 1.85 over the car's ground frame, the game's seats on it for the Cyclone body
	local car = Instance.new("Model")
	car.Name = "_Seats1Car"
	local ch = Instance.new("Part")
	ch.Name = "Chassis"
	ch.Anchored = true
	ch.CanCollide, ch.CanTouch, ch.CanQuery = false, false, false
	ch.Transparency = 1
	ch.Size = Vector3.new(1, 1, 1)
	ch.CFrame = carCF * CFrame.new(0, 1.85, 0)
	ch.Parent = car
	car.PrimaryPart = ch
	car.Parent = workspace
	V.addSeats(car, ch)
	for _, n in { "DriverSeat", "PassengerSeat" } do
		car[n].Anchored = true -- (in edit mode a weld moves its unanchored part; in game the chassis holds the seat still)
	end
	car:SetAttribute("Body", "Cyclone")
	local changed = V.placeSeats(car)
	table.insert(lines, "placeSeats changed: " .. table.concat(changed, ", "))
	if type(O.headTop) == "number" then
		for _, n in { "DriverSeat", "PassengerSeat" } do
			car[n]:SetAttribute("HeadTop", O.headTop - 1.85)
		end
		table.insert(lines, string.format("HeadTop overridden: %.3f", O.headTop))
	end
	local function jointsOf(rig)
		local list = {}
		for _, d in rig:GetDescendants() do
			if d:IsA("Motor6D") and d.Part0 and d.Part1 then
				table.insert(list, { d.Part0, d.C0, d.Part1, d.C1, d.Name })
			elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
				table.insert(list, { d.Attachment0.Parent, d.Attachment0.CFrame, d.Attachment1.Parent, d.Attachment1.CFrame, d.Name })
			end
		end
		return list
	end
	local function draw(rig, rootCF, pose)
		local at = { [rig.HumanoidRootPart] = rootCF }
		local js = jointsOf(rig)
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
	for _, who in { { "DriverSeat", "SeatedDummy", "dummy", "dummyMeasure" }, { "PassengerSeat", "SeatedDummyPassenger", "passenger", "passengerMeasure" } } do
		local desc = Instance.new("HumanoidDescription")
		for k, v in O.desc or {} do
			desc[k] = v
		end
		local rig = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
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
		draw(rig, carCF * CFrame.new(0, 40, 0), nil) -- stood on its joints first, as a simulated character
		local seat = car[who[1]]
		local hu, hd, th = measureCS(rig)
		rig:PivotTo(seat.CFrame * CFrame.new(0, 2.5, 0))
		seat.Disabled = false
		seat:Sit(rig:FindFirstChildOfClass("Humanoid"))
		local sw = seat:FindFirstChild("SeatWeld")
		assert(sw, "Seat:Sit made no weld")
		local sit0 = sw.C0 * sw.C1:Inverse()
		fitSeat(rig, seat, sw, ch, { base = sw.C0, c1 = sw.C1, headUp = hu, hipDrop = hd, thighHalf = th }, who[1] == "PassengerSeat")
		local rootCF = seat.CFrame * sw.C0 * sw.C1:Inverse()
		table.insert(lines, string.format("  %s: measured headUp %.3f hipDrop %.3f thighHalf %.3f; weld root over the seat at the sit %s, after the fit %s",
			who[2], hu, hd, th, tostring(sit0.Position), tostring((sw.C0 * sw.C1:Inverse()).Position)))
		local R = tonumber(seat:GetAttribute("Recline")) or 0
		draw(rig, rootCF, DP.pose(false, R, who[1] == "PassengerSeat"))
		-- the driver on a seat with `elbow`: the hands on the yoke (straight) as DriverPoseController draws them for everyone else
		local spec = BK.seat("Cyclone", who[1] == "PassengerSeat")
		if spec.elbow and O.fixedArms ~= true then
			local arm = DP.armRig(rig, R, carCF, BK.yokeFrame(BK.Rows.Cyclone), spec.elbow)
			if arm then
				draw(rig, rootCF, DP.armPose(arm, 0))
				local g = { }
				for _, side in { "Left", "Right" } do
					local p = carCF:PointToObjectSpace(rig[side .. "Hand"][side .. "GripAttachment"].WorldPosition)
					local grip = BK.yokeFrame(BK.Rows.Cyclone) * Vector3.new(if side == "Right" then 0.43 else -0.43, -0.01, 0)
					table.insert(g, string.format("%s hand %.3f off its grip", side, (p - grip).Magnitude))
				end
				table.insert(lines, "  held yoke (elbow " .. tostring(spec.elbow) .. "): " .. table.concat(g, ", "))
			end
		end
		local own = rig:GetAttribute("RE_SeatScale") or rig:GetScale()
		sw:Destroy()
		local old = B.model:FindFirstChild(who[2])
		if old then
			old:Destroy()
		end
		rig.Parent = B.model
		local hum = rig:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		B[who[3]] = rig
		B[who[4]] = { scale = rig:GetScale() / own, headTopUnscaled = -1 }
		local hc = carCF:ToObjectSpace(rig.Head.CFrame)
		local rc = carCF:ToObjectSpace(rig.HumanoidRootPart.CFrame)
		table.insert(lines, string.format("%s: seated by the game's code, scale x%.4f, head centre (%.3f, %.3f, %.3f) top %.4f, root (%.3f, %.3f, %.3f); HeadTop attr %.4f (car %.4f)",
			who[2], rig:GetScale() / own, hc.X, hc.Y, hc.Z, hc.Y + rig.Head.Size.Y / 2, rc.X, rc.Y, rc.Z, seat:GetAttribute("HeadTop") or -1, (seat:GetAttribute("HeadTop") or -1.85) + 1.85))
	end
	car:Destroy()
	CH:SetWaypoint("seats1 restand dummies")
end)
pcall(function()
	box:Destroy()
end)
local w = workspace:FindFirstChild("_Seats1Car")
if w then
	w:Destroy()
end
return (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
