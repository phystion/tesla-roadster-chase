-- seats2 (SEATS2 2026-11-24): seats1's check (seats1\tools\seats_check.lua) run again on the NEW files of this round, plus the one-seat
-- car (`seat.passenger = false`) and the centred driver. Real code texts in a sandbox, on fake cars and real R15 / R6 rigs. LOCAL COPY
-- cars2 only (it makes and deletes ServerStorage._Seats1 and Workspace._Seats1Sandbox; nothing else is written).
--   A .. F  seats1's sections, OLD = before seats1 (cyclone1's BodyKits, the main place's pre-seats1 DriverPose / VehicleService /
--           CharacterService: backups\2026-11-24-cyclone-seats-port\pre\src\), NEW = this round's (seats2's stage; DriverPose = src's =
--           seats1's, unchanged here): every seats1 proof again on the new files
--   G       seats1 (= src now) against seats2 for every body WITHOUT passenger = false: BodyKits.seat tables, addSeats + placeSeats
--           (seats, welds, attributes, the changed lists; the evict callback never called), the seat fit / refit texts, the ride
--           request (the real RideCar text on stubs: the same calls), DriverPoseController's seat look-up (infoOf) on fake cars
--   H       a TEST ROW "__OneSeat" (a sandbox copy of the staged BodyKits; the Solo / Devlo rows are not touched): spawn on it (no
--           PassengerSeat, the driver's seat centred); a ride request refused with the "busy" notice and no door / seat; a body change
--           to it with a driver and a passenger seated (the passenger put out by their door through vacateSeat, the seat gone, the
--           driver refitted) and back (the seat made again as spawn makes it, the driver as at the first sit); the centred driver's fit
--           and pose (server and DriverPose), the held yoke on a centred yoke (both hands on their grips, mirrored); infoOf for it
--   I       (cabins2, CABIN2 2026-11-24; user: "Yes, per-car seats", "go") the REAL Devlo X / Lambro Solo rows of cabins2's staged
--           BodyKits (= the place's): every other row, seat table and seat bit for bit as seats2's; the Devlo's two seats at its own
--           hips (spawn, fresh sits, the ride request); the Solo a real one-seat row (spawn without a PassengerSeat, a ride request
--           refused, body changes Roadster / Devlo -> Solo with a passenger seated and back, fresh sits centred); the held yoke on both
--           (hands within 0.10 of the grips); infoOf; the cameras' cabin box. Made by cabins2\tools\make_seats_check.py.
--   (mounts1, MOUNTS 2026-11-24: section I reads mounts1's staged BodyKits = the place's; the Devlo's / Solo's / Cyclone's `wing` and `plate`
--           are let through and checked to be the staged numbers. Made by mounts1\tools\make_checks.py.)
--   (hidebars1, HIDEBARS 2026-11-24: a copy of mounts1's, unchanged but for this line and the result's name: this round changes KitCar and the
--           Solo template, which this check never reads. Made by hidebars1\tools\make_checks.py.)
-- Run: loadstring(HttpService:GetAsync(<this file>))() -> the text (also _G.HIDEBARS1_SEATS_CHECK).
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "cars2 only")
assert(not game:GetService("RunService"):IsRunning(), "a play test is running: no writes")
local HS = game:GetService("HttpService")
local SS = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local BASE = "http://127.0.0.1:58761/"
local I = "%5BUPDATE%20TREES/future-cars/improve/"
local function get(p)
	return (HS:GetAsync(BASE .. p:gsub(" ", "%%20") .. "?t=" .. os.clock(), true):gsub("\r", ""))
end
local PRE = "backups/2026-11-24-cyclone-seats-port/pre/src/" -- the main place before seats1 (the port's own backup)
local FILES = {
	newBK = I .. "seats2/stage/src/Shared/BodyKits.lua",
	cabBK = I .. "mounts1/stage/src/Shared/BodyKits.lua", -- MOUNTS 2026-11-24 (was cabins2's; section I)
	newDP = "src/Shared/DriverPose.lua", -- (seats1's; seats2 does not change it)
	newVS = I .. "seats2/stage/src/Server/Services/VehicleService.lua",
	newCS = I .. "seats2/stage/src/Server/Services/CharacterService.lua",
	newDPC = I .. "seats2/stage/src/Client/Controllers/DriverPoseController.lua",
	oldBK = I .. "cyclone1/stage/src/Shared/BodyKits.lua",
	oldDP = PRE .. "Shared/DriverPose.lua",
	oldVS = PRE .. "Server/Services/VehicleService.lua",
	oldCS = PRE .. "Server/Services/CharacterService.lua",
	s1BK = "src/Shared/BodyKits.lua", -- seats1 = src since the port of 08:17Z (checked below against seats1's stage)
	s1VS = "src/Server/Services/VehicleService.lua",
	s1CS = "src/Server/Services/CharacterService.lua",
	s1DPC = "src/Client/Controllers/DriverPoseController.lua",
	s1BKs = I .. "seats1/stage/src/Shared/BodyKits.lua",
	s1VSs = I .. "seats1/stage/src/Server/Services/VehicleService.lua",
	s1CSs = I .. "seats1/stage/src/Server/Services/CharacterService.lua",
	s1DPCs = I .. "seats1/stage/src/Client/Controllers/DriverPoseController.lua",
}
local T = {}
for k, p in FILES do
	T[k] = get(p)
end

local pass, fail, lines = 0, 0, {}
local function check(ok, what)
	if ok then
		pass += 1
		if string.sub(what, 1, 2) == "H " or string.sub(what, 1, 2) == "I " then -- (cabins2: section I listed too)
			table.insert(lines, "ok   " .. what) -- (seats2: the one-seat cases are listed with their numbers)
		end
	else
		fail += 1
		table.insert(lines, "FAIL " .. what)
	end
end
local function note(s)
	table.insert(lines, s)
end
local function f3(x)
	return string.format("%.4f", x)
end

-- sandbox modules
local box = SS:FindFirstChild("_Seats1")
if box then
	box:Destroy()
end
box = Instance.new("Folder")
box.Name = "_Seats1"
box.Parent = SS
local wsBox = workspace:FindFirstChild("_Seats1Sandbox")
if wsBox then
	wsBox:Destroy()
end
wsBox = Instance.new("Folder")
wsBox.Name = "_Seats1Sandbox"
wsBox.Parent = workspace
local function modules(name, bk, dp)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = box
	local a = Instance.new("ModuleScript")
	a.Name = "BodyKits"
	a.Source = bk
	a.Parent = f
	local b = Instance.new("ModuleScript")
	b.Name = "DriverPose"
	b.Source = dp
	b.Parent = f
	return require(a), require(b)
end

local function cut(text, a, b, plainA, plainB)
	local i = string.find(text, a, 1, true)
	assert(i, "marker not found: " .. a)
	local j = string.find(text, b, i + #a, true)
	assert(j, "marker not found: " .. b)
	return string.sub(text, i, j - 1)
end
local function chunk(src, env, name)
	local fn, err = loadstring(src, name)
	assert(fn, tostring(name) .. ": " .. tostring(err))
	setfenv(fn, setmetatable(env, { __index = getfenv(1) }))
	return fn()
end

local result = nil
local ok, err = pcall(function()
	local oBK, oDP = modules("Old", T.oldBK, T.oldDP)
	local nBK, nDP = modules("New", T.newBK, T.newDP)

	---------------------------------------------------------------- A
	local EIGHT = { "Roadster", "V2", "Orbit", "Nightfall", "Solara", "Solo", "Devlo", "NeonRider" }
	for _, id in EIGHT do
		check(nBK.Rows[id] ~= nil and nBK.Rows[id].seat == nil, "A: " .. id .. " has no `seat`")
	end
	local ids = { "Nope" }
	for id in nBK.Rows do
		table.insert(ids, id)
	end
	local D, P = nBK.Seat.Driver, nBK.Seat.Passenger
	check(D.at == Vector3.new(-1.3, -1.25, 0.6) and D.maxHead == 1.98 and D.recline == 18 and D.minButt == -1.02, "A: Seat.Driver = VehicleService's old DriverSeat spec")
	check(P.at == Vector3.new(1.3, -1.25, 0.6) and P.maxHead == 1.98 and P.recline == 18 and P.minButt == -1.02, "A: Seat.Passenger = old PassengerSeat spec")
	check(D.hip == oDP.HIP and D.cushion == oDP.CUSHION_Y and D.roof == oDP.ROOF_Y and D.recline == oDP.RECLINE, "A: Seat.Driver = DriverPose's old HIP / CUSHION_Y / ROOF_Y / RECLINE")
	check(nDP.HIP == oDP.HIP and nDP.CUSHION_Y == oDP.CUSHION_Y and nDP.ROOF_Y == oDP.ROOF_Y and nDP.RECLINE == oDP.RECLINE, "A: new DriverPose constants = old")
	for _, id in ids do
		local row = nBK.get(id)
		if row.seat == nil then
			check(nBK.seat(id, false) == D and nBK.seat(id, true) == P and nBK.seat(id) == D, "A: seat(" .. id .. ") = the default tables")
		end
	end
	check(nBK.seat(nil) == D, "A: seat(nil) = default")
	-- rows equal old but the Cyclone's seat
	local function same(a, b, path)
		if type(a) ~= type(b) or typeof(a) ~= typeof(b) then
			return false, path
		end
		if type(a) == "table" then
			for k, v in a do
				local okk, p = same(v, b[k], path .. "." .. tostring(k))
				if not okk then
					return false, p
				end
			end
			for k in b do
				if a[k] == nil then
					return false, path .. "." .. tostring(k)
				end
			end
			return true
		end
		return a == b, path
	end
	for id, row in oBK.Rows do
		local nr = table.clone(nBK.Rows[id])
		if id == "Cyclone" then
			nr.seat = nil
		end
		local okk, where = same(row, nr, id)
		check(okk, "A: row " .. id .. " unchanged (" .. tostring(where) .. ")")
	end
	for id in nBK.Rows do
		check(oBK.Rows[id] ~= nil, "A: no new row " .. id)
	end
	local cyc, cycP = nBK.seat("Cyclone"), nBK.seat("Cyclone", true)
	check(cyc.custom and cycP.custom and cyc.headTop == nBK.Rows.Cyclone.seat.headTop, "A: Cyclone custom")
	check(cyc.at == D.at and cycP.at == P.at and cyc.hip == D.hip and cycP.hip == P.hip and cyc.cushion == D.cushion and cyc.minButt == D.minButt, "A: Cyclone keeps the Roadster's seat place")
	check(math.abs(cyc.maxHead - (cyc.headTop - 1.85)) < 1e-9 and cyc.recline == 18, "A: Cyclone maxHead = headTop - 1.85")
	check(nBK.seat("Cyclone") == cyc, "A: cached")
	note(string.format("A: Cyclone seat: hip %s, headTop %.3f, HeadTop attribute (chassis) %.4f, recline %d", tostring(cyc.hip), cyc.headTop, cyc.maxHead, cyc.recline))

	---------------------------------------------------------------- rigs
	local function jointsOf(rig)
		local list = {}
		for _, d in rig:GetDescendants() do
			if d:IsA("Motor6D") or (d:IsA("Weld") and d.Part0 and d.Part1) then
				if d.Part0 and d.Part1 then
					table.insert(list, { d.Part0, d.C0, d.Part1, d.C1, d.Name })
				end
			elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
				table.insert(list, { d.Attachment0.Parent, d.Attachment0.CFrame, d.Attachment1.Parent, d.Attachment1.CFrame, d.Name })
			end
		end
		return list
	end
	-- every part placed by its joints from the root at rootCF, `pose` on the named joints (nil = upright); parts anchored
	local function draw(rig, rootCF, pose)
		local root = rig:FindFirstChild("HumanoidRootPart")
		local at = { [root] = rootCF }
		local js = jointsOf(rig)
		local changed = true
		while changed do
			changed = false
			for _, j in js do
				if at[j[1]] and not at[j[3]] then
					at[j[3]] = at[j[1]] * j[2] * (pose and pose[j[5]] or CFrame.identity) * j[4]:Inverse()
					changed = true
				end
			end
		end
		for p, cf in at do
			p.CFrame = cf
		end
		return at
	end
	local function boxTop(part, frame)
		local h = part.Size / 2
		local top = -math.huge
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					top = math.max(top, frame:PointToObjectSpace(part.CFrame:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z))).Y)
				end
			end
		end
		return top
	end
	local function newRig(kind)
		local desc = Instance.new("HumanoidDescription")
		if kind == "tall" then
			desc.HeightScale = 1.1
			desc.HeadScale = 1.05
		end
		local rig = Players:CreateHumanoidModelFromDescription(desc, if kind == "r6" then Enum.HumanoidRigType.R6 else Enum.HumanoidRigType.R15)
		rig.Name = "Rig_" .. kind
		for _, d in rig:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
			end
		end
		rig.Parent = wsBox
		-- as a simulated character stands: every part on its joints
		draw(rig, CFrame.new(0, 1000, 0), nil)
		if kind == "tall" then
			rig:ScaleTo(1.15)
		end
		return rig
	end
	local function addHat(rig)
		local head = rig:FindFirstChild("Head")
		local acc = Instance.new("Accessory")
		acc.Name = "TestHat"
		local h = Instance.new("Part")
		h.Name = "Handle"
		h.Size = Vector3.new(1.4, 0.8, 1.4)
		h.Anchored = true
		h.CanCollide = false
		h.Parent = acc
		local w = Instance.new("Weld")
		w.Name = "AccessoryWeld"
		w.Part0 = head
		w.Part1 = h
		w.C0 = CFrame.new(0, head.Size.Y / 2 + 0.25, 0)
		w.Parent = h
		acc.Parent = rig
		return h
	end

	---------------------------------------------------------------- B
	local KINDS = { "r15", "tall", "r6" }
	for _, kind in KINDS do
		local rig = newRig(kind)
		addHat(rig)
		local mo, mn = oDP.measure(rig), nDP.measure(rig)
		check(mo.headUp == mn.headUp and mo.hipDrop == mn.hipDrop and mo.thighHalf == mn.thighHalf and mo.r6 == mn.r6, "B " .. kind .. ": measure equal")
		check(mn.headChain ~= nil, "B " .. kind .. ": the head followed through the joints")
		for _, pas in { false, true } do
			for _, R in { 18, 0, 32 } do
				local po, pn = oDP.pose(mo.r6, R, pas), nDP.pose(mn.r6, R, pas)
				local eq = true
				for k, v in po do
					if pn[k] ~= v then
						eq = false
					end
				end
				for k in pn do
					if po[k] == nil then
						eq = false
					end
				end
				check(eq, "B " .. kind .. ": pose R" .. R .. (if pas then " passenger" else "") .. " equal")
			end
			local seat = nBK.seat("Roadster", pas)
			local ko, kn, ks = oDP.fitScale(mo), nDP.fitScale(mn), nDP.fitScale(mn, seat)
			check(ko == kn and kn == ks, "B " .. kind .. ": fitScale equal (" .. ko .. ")")
			for _, k in { 1, ko, 0.8 } do
				local a, b, c = oDP.rootIn(mo, k), nDP.rootIn(mn, k), nDP.rootIn(mn, k, seat)
				check(a == b and b == c, "B " .. kind .. ": rootIn equal at x" .. f3(k))
			end
			-- accessories: the rig seated in a car frame (drawn by its joints in the pose), the hat checked old / new / new + seat
			local carF = CFrame.new(40, 1000, 0) * CFrame.Angles(0, 0.4, 0)
			for _, lift in { 0, 0.15, 0.3, 0.6 } do
				local root = carF * oDP.rootIn(mo, ko) * CFrame.new(0, lift, 0)
				if pas then
					local r = oDP.rootIn(mo, ko)
					root = carF * CFrame.new(-r.X, r.Y + lift, r.Z) * r.Rotation
				end
				draw(rig, root, oDP.pose(mo.r6, 18, pas))
				local A, B, C = oDP.accessoriesOutside(rig, carF), nDP.accessoriesOutside(rig, carF), nDP.accessoriesOutside(rig, carF, seat)
				local eq, n = true, 0
				for h, v in A do
					n += 1
					if B[h] ~= v or C[h] ~= v then
						eq = false
					end
				end
				check(eq and n > 0, "B " .. kind .. ": accessoriesOutside equal (lift " .. lift .. ")")
			end
		end
		rig:Destroy()
	end
	-- B2: the custom seat in DriverPose (menu chase, films): fitScale + rootIn put the head as drawn exactly on headTop
	for _, kind in KINDS do
		for _, pas in { false, true } do
			local rig = newRig(kind)
			local s = nBK.seat("Cyclone", pas)
			local m = nDP.measure(rig)
			local k = nDP.fitScale(m, s)
			local own = rig:GetScale()
			rig:ScaleTo(own * k)
			local carF = CFrame.new(120, 1000, 0) * CFrame.Angles(0, -0.7, 0)
			draw(rig, carF * nDP.rootIn(m, k, s), nDP.pose(m.r6, s.recline, pas))
			local top = boxTop(rig:FindFirstChild("Head"), carF)
			local floored = k <= s.minScale + 1e-6
			check(math.abs(top - s.headTop) < 0.003 or (floored and top > s.headTop) or (k == 1 and top <= s.headTop),
				string.format("B2 %s%s: fitScale x%.4f puts the drawn head at %.4f (headTop %.3f)", kind, if pas then " passenger" else "", k, top, s.headTop))
			local hipW = carF:PointToObjectSpace(rig:FindFirstChild(if m.r6 then "Torso" else "LowerTorso").Position)
			check(math.abs(hipW.X - s.hip.X) < 0.05, "B2 " .. kind .. ": on its own side (x " .. f3(hipW.X) .. ")")
			note(string.format("B2 %s%s: DriverPose.fitScale on the Cyclone x%.4f (of x%.2f), head as drawn %.4f", kind, if pas then " passenger" else "", k, own, top))
			rig:Destroy()
		end
	end

	---------------------------------------------------------------- C
	local function vsOf(text, env)
		local src = cut(text, "local SEATS = {", "-- Chassis CFrame for a ground-level CFrame.")
		return chunk(src .. "\nreturn { addSeats = addSeats, placeSeats = placeSeats }", env, "VS")
	end
	local oVS = vsOf(T.oldVS, { GROUP = "Default" })
	local nVS = vsOf(T.newVS, { GROUP = "Default", BodyKits = nBK })
	check(oVS.placeSeats == nil and nVS.placeSeats ~= nil, "C: texts cut")
	local function car(id, at)
		local m = Instance.new("Model")
		m.Name = "Car_" .. tostring(id)
		local ch = Instance.new("Part")
		ch.Name = "Chassis"
		ch.Anchored = true
		ch.CanCollide = false
		ch.Size = Vector3.new(6, 1, 14)
		ch.CFrame = at
		ch.Parent = m
		m.PrimaryPart = ch
		m.Parent = wsBox
		return m, ch
	end
	-- the game's seats, then anchored: in edit mode a weld moves whichever of its parts is not anchored, and in game the seat is held by
	-- the chassis (the assembly's root), never moved by its rider; anchored, it stays where VehicleService put it here too
	local function seats(V, m)
		V.addSeats(m, m.PrimaryPart)
		for _, n in { "DriverSeat", "PassengerSeat" } do
			m[n].Anchored = true
		end
	end
	local function seatState(m)
		local s = {}
		for _, n in { "DriverSeat", "PassengerSeat" } do
			local seat = m:FindFirstChild(n)
			local w = seat and seat:FindFirstChild("SeatMount")
			s[n] = { cf = m.PrimaryPart.CFrame:ToObjectSpace(seat.CFrame), c0 = w.C0, mh = seat:GetAttribute("MaxHead"), rc = seat:GetAttribute("Recline"),
				mb = seat:GetAttribute("MinButt"), ht = seat:GetAttribute("HeadTop"), attrs = seat:GetAttributes() }
		end
		return s
	end
	local function sameSeats(a, b)
		for n, x in a do
			local y = b[n]
			if not y or x.c0 ~= y.c0 or x.mh ~= y.mh or x.rc ~= y.rc or x.mb ~= y.mb or x.ht ~= y.ht then
				return false
			end
			if (x.cf.Position - y.cf.Position).Magnitude > 1e-4 then
				return false
			end
			for k in x.attrs do
				if y.attrs[k] ~= x.attrs[k] then
					return false
				end
			end
			for k in y.attrs do
				if x.attrs[k] == nil then
					return false
				end
			end
		end
		return true
	end
	local at = CFrame.new(80, 1000, 0) * CFrame.Angles(0.05, 1.1, -0.03)
	local allIds = table.clone(EIGHT)
	table.insert(allIds, "Nope")
	for _, id in allIds do
		local mo = car(id, at)
		seats(oVS, mo)
		local mn = car(id, at)
		seats(nVS, mn)
		check(sameSeats(seatState(mo), seatState(mn)), "C " .. id .. ": addSeats = old")
		mn:SetAttribute("Body", id)
		local ch = nVS.placeSeats(mn)
		check(#ch == 0 and sameSeats(seatState(mo), seatState(mn)), "C " .. id .. ": placeSeats changes nothing")
		mo:Destroy()
		mn:Destroy()
	end
	do
		local mo = car("Roadster", at)
		seats(oVS, mo)
		local mn = car("Roadster", at)
		seats(nVS, mn)
		mn:SetAttribute("Body", "Cyclone")
		local ch = nVS.placeSeats(mn)
		local s = seatState(mn)
		check(#ch == 2 and s.DriverSeat.ht == cyc.maxHead and s.PassengerSeat.ht == cycP.maxHead and s.DriverSeat.mh == cyc.maxHead, "C Roadster->Cyclone: both seats changed, HeadTop set")
		check(s.DriverSeat.c0.Position == cyc.at and (s.DriverSeat.cf.Position - cyc.at).Magnitude < 1e-4, "C Cyclone: driver's seat at its place")
		mn:SetAttribute("Body", "Roadster")
		ch = nVS.placeSeats(mn)
		check(#ch == 2 and sameSeats(seatState(mo), seatState(mn)), "C Cyclone->Roadster: equal to old again (HeadTop gone)")
		check(#nVS.placeSeats(mn) == 0, "C: a second placeSeats writes nothing")
		mo:Destroy()
		mn:Destroy()
	end

	---------------------------------------------------------------- D
	local measureSrc = cut(T.newCS, "\t-- how far the head reaches above the root", "\tlocal function sitDown()")
	check(measureSrc == cut(T.oldCS, "\t-- how far the head reaches above the root", "\tlocal function sitDown()"), "D: :seat's measuring lines unchanged")
	local measureCS = chunk("return function(char)\n" .. measureSrc .. "\nreturn headUp, hipDrop, thighHalf\nend", {}, "measure")
	local oldFit = chunk("return function(char, s, sw, chassis, headUp, hipDrop, thighHalf)\n"
		.. cut(T.oldCS, "\tlocal function fit(w: Weld, base: CFrame): number", "\tlocal sw = sitDown()")
		.. cut(T.oldCS, "\tif chassis then\n\t\tlocal base = sw.C0", "\tsetRiding(char, true)") .. "\nend", {}, "oldFit")
	local fitSeat = chunk(cut(T.newCS, "type Fit =", "function CharacterService:seat(") .. "\nreturn fitSeat",
		{ DriverPose = nDP, SEAT_MIN_SCALE = nBK.Seat.MinScale }, "fitSeat")
	-- (SEATS2 2026-11-24: CharacterService now keeps BodyKits itself and reads the floor from it)
	check(string.find(T.newCS, "local BodyKits = require(Shared:WaitForChild(\"BodyKits\"))", 1, true) ~= nil
		and string.find(T.newCS, "local SEAT_MIN_SCALE = BodyKits.Seat.MinScale", 1, true) ~= nil, "D: CharacterService's floor is BodyKits.Seat.MinScale")
	local rides = {}
	local CSr = chunk("local CharacterService = {}\n" .. cut(T.newCS, "function CharacterService:refit(", "function CharacterService:unseat(") .. "\nreturn CharacterService",
		{ rides = rides, fitSeat = fitSeat }, "refit")
	local function sit(rig, seat)
		local hum = rig:FindFirstChildOfClass("Humanoid")
		rig:PivotTo(seat.CFrame * CFrame.new(0, 2.5, 0))
		seat.Disabled = false
		seat:Sit(hum)
		local w = seat:FindFirstChild("SeatWeld")
		return if w and w:IsA("Weld") then w else nil
	end
	local function fitOld(rig, m, seatName)
		local seat = m:FindFirstChild(seatName)
		local hu, hd, th = measureCS(rig)
		local sw = sit(rig, seat)
		oldFit(rig, seat, sw, m.PrimaryPart, hu, hd, th)
		return sw
	end
	local function fitNew(rig, m, seatName)
		local seat = m:FindFirstChild(seatName)
		local hu, hd, th = measureCS(rig)
		local sw = sit(rig, seat)
		local ft = { base = sw.C0, c1 = sw.C1, headUp = hu, hipDrop = hd, thighHalf = th }
		fitSeat(rig, seat, sw, m.PrimaryPart, ft, seatName == "PassengerSeat")
		return sw, ft
	end
	-- the head as every client draws it: the rig placed by its joints in the seat's pose, from the root the weld holds; -> its box top, car frame
	local function drawnTop(rig, m, seatName, sw)
		local seat = m:FindFirstChild(seatName)
		local rootCF = seat.CFrame * sw.C0 * sw.C1:Inverse()
		draw(rig, rootCF, nDP.pose(rig:FindFirstChild("Torso") ~= nil, tonumber(seat:GetAttribute("Recline")) or 0, seatName == "PassengerSeat"))
		local ground = m.PrimaryPart.CFrame * CFrame.new(0, -1.85, 0)
		return boxTop(rig:FindFirstChild("Head"), ground)
	end
	local legacy = {}
	for _, kind in { "r15", "tall", "r6", "huge" } do
		for _, sn in { "DriverSeat", "PassengerSeat" } do
			local ra, rb = newRig(if kind == "huge" then "tall" else kind), newRig(if kind == "huge" then "tall" else kind)
			if kind == "huge" then
				ra:ScaleTo(1.35)
				rb:ScaleTo(1.35)
				draw(ra, CFrame.new(0, 1000, 0), nil)
				draw(rb, CFrame.new(0, 1000, 0), nil)
			end
			local ma = car("Roadster", at)
			seats(oVS, ma)
			local mb = car("Roadster", at)
			seats(nVS, mb)
			mb:SetAttribute("Body", "Roadster")
			nVS.placeSeats(mb)
			local wa = fitOld(ra, ma, sn)
			local wb = fitNew(rb, mb, sn)
			check(wa.C0 == wb.C0 and wa.C1 == wb.C1 and ra:GetScale() == rb:GetScale() and ra:GetAttribute("RE_SeatScale") == rb:GetAttribute("RE_SeatScale"),
				string.format("D %s %s: weld and scale = old (scale %s / %s)", kind, sn, f3(ra:GetScale()), f3(rb:GetScale())))
			local top = drawnTop(rb, mb, sn, wb)
			legacy[kind .. sn] = { scale = rb:GetScale(), top = top }
			note(string.format("D %s %s: today's fit: scale x%.4f of x%.4f, the head as drawn tops at %.3f (MaxHead 1.98 = 3.830 in the car frame)",
				kind, sn, rb:GetScale(), (rb:GetAttribute("RE_SeatScale") or rb:GetScale()), top))
			ra:Destroy()
			rb:Destroy()
			ma:Destroy()
			mb:Destroy()
		end
	end

	---------------------------------------------------------------- E
	do
		local m = car("Roadster", at)
		seats(nVS, m)
		m:SetAttribute("Body", "Roadster")
		nVS.placeSeats(m)
		local who = {}
		for _, x in { { "DriverSeat", "r15" }, { "PassengerSeat", "tall" } } do
			local rig = newRig(x[2])
			local sw, ft = fitNew(rig, m, x[1])
			local seat = m:FindFirstChild(x[1])
			local p = { Character = rig, Name = x[1] }
			rides[p] = { car = m, seat = seat, name = x[1], fit = ft }
			who[x[1]] = { rig = rig, sw = sw, c0 = sw.C0, c1 = sw.C1, scale = rig:GetScale(), p = p }
		end
		m:SetAttribute("Body", "Cyclone")
		local ch = nVS.placeSeats(m)
		check(#ch == 2, "E: the body change moved / changed both seats")
		CSr:refitCar(m)
		for sn, w in who do
			local seat = m:FindFirstChild(sn)
			local s = nBK.seat("Cyclone", sn == "PassengerSeat")
			local top = drawnTop(w.rig, m, sn, w.sw)
			local atFloor = w.rig:GetScale() / (w.rig:GetAttribute("RE_SeatScale") or w.rig:GetScale()) <= nBK.Seat.MinScale + 1e-4
			check(top <= s.headTop + 0.005 or atFloor, string.format("E Cyclone %s: the head as drawn %.4f <= headTop %.3f (or at the floor)", sn, top, s.headTop))
			check(top >= s.headTop - 0.02 or w.rig:GetAttribute("RE_SeatScale") == nil, string.format("E Cyclone %s: scaled only as far as needed (%.4f)", sn, top))
			check(seat:GetAttribute("HeadTop") == s.maxHead, "E Cyclone " .. sn .. ": HeadTop attribute")
			note(string.format("E Cyclone %s (%s): scale x%.4f of x%.4f, the head as drawn tops at %.4f (cap %.3f)", sn, w.rig.Name,
				w.rig:GetScale(), w.rig:GetAttribute("RE_SeatScale") or w.rig:GetScale(), top, s.headTop))
		end
		m:SetAttribute("Body", "Roadster")
		ch = nVS.placeSeats(m)
		CSr:refitCar(m)
		for sn, w in who do
			local dc0 = (w.sw.C0.Position - w.c0.Position).Magnitude + (w.sw.C0.LookVector - w.c0.LookVector).Magnitude
			local dc1 = (w.sw.C1.Position - w.c1.Position).Magnitude
			check(#ch == 2 and dc0 < 1e-4 and dc1 < 1e-4 and math.abs(w.rig:GetScale() - w.scale) < 1e-5,
				string.format("E back to Roadster %s: as the first sit (C0 off %.2e, C1 off %.2e, scale %.5f / %.5f)", sn, dc0, dc1, w.rig:GetScale(), w.scale))
		end
		-- the refit of a seat whose rider was never scaled and is not now: nothing moves
		CSr:refitCar(m)
		for sn, w in who do
			check(math.abs(w.rig:GetScale() - w.scale) < 1e-5, "E a second refit on the Roadster changes nothing (" .. sn .. ")")
			w.rig:Destroy()
		end
		m:Destroy()
		-- a fresh sit in the Cyclone = the refit's result
		for _, x in { { "DriverSeat", "r15" }, { "PassengerSeat", "tall" }, { "DriverSeat", "r6" }, { "DriverSeat", "huge" } } do
			local mc = car("Cyclone", at)
			seats(nVS, mc)
			mc:SetAttribute("Body", "Cyclone")
			nVS.placeSeats(mc)
			local rig = newRig(if x[2] == "huge" then "tall" else x[2])
			if x[2] == "huge" then
				rig:ScaleTo(1.35)
				draw(rig, CFrame.new(0, 1000, 0), nil)
			end
			local sw = fitNew(rig, mc, x[1])
			local s = nBK.seat("Cyclone", x[1] == "PassengerSeat")
			local top = drawnTop(rig, mc, x[1], sw)
			local floor = (rig:GetScale() / (rig:GetAttribute("RE_SeatScale") or rig:GetScale())) <= nBK.Seat.MinScale + 1e-4
			check(top <= s.headTop + 0.005 or floor, string.format("E fresh Cyclone %s %s: head %.4f under %.3f", x[2], x[1], top, s.headTop))
			note(string.format("E fresh Cyclone %s %s: scale x%.4f of x%.4f (%s), head as drawn %.4f", x[2], x[1], rig:GetScale(),
				rig:GetAttribute("RE_SeatScale") or rig:GetScale(), if floor then "at the MinScale floor" else "fits", top))
			rig:Destroy()
			mc:Destroy()
		end
	end

	---------------------------------------------------------------- F
	-- the held-yoke arms: armRig without an elbow = old armRig (bit for bit), every row's seat elbow (only the Cyclone driver's),
	-- chainTo / partAt against the parts drawn by their joints
	check(cyc.elbow == nBK.Rows.Cyclone.seat.elbow and cycP.elbow == nil, "F: the Cyclone driver's seat holds the yoke, the passenger's not")
	for id in nBK.Rows do
		if id ~= "Cyclone" then
			check(nBK.seat(id).elbow == nil and nBK.seat(id, true).elbow == nil, "F: " .. id .. ": no held arms")
		end
	end
	for _, kind in KINDS do
		local rig = newRig(kind)
		local m = nDP.measure(rig)
		local carF = CFrame.new(160, 1000, 0) * CFrame.Angles(0, 0.9, 0)
		local rootCF = carF * nDP.rootIn(m, 1)
		draw(rig, rootCF, nDP.pose(m.r6, 18))
		local yf = CFrame.new(-1.3, 2.6, -0.36) * CFrame.Angles(math.rad(-20), 0, 0)
		local a, b = oDP.armRig(rig, 18, carF, yf), nDP.armRig(rig, 18, carF, yf)
		local eq = a ~= nil and b ~= nil
		if eq then
			for _, ang in { 0, 0.4, -0.9 } do
				local pa, pb = oDP.armPose(a, ang), nDP.armPose(b, ang)
				for k, v in pa do
					if pb[k] ~= v then
						eq = false
					end
				end
			end
		end
		check(eq, "F " .. kind .. ": armRig / armPose without an elbow = old")
		local torso = rig:FindFirstChild("UpperTorso") or rig:FindFirstChild("Torso")
		local t = nDP.partAt(rig, torso, rootCF, nDP.pose(m.r6, 18))
		check(t ~= nil and (t.Position - torso.Position).Magnitude < 1e-3, "F " .. kind .. ": partAt = the torso drawn by its joints")
		local hb = nDP.headTopAt(m, rootCF, 18, false, 1)
		check(hb ~= nil and math.abs(hb - boxTop(rig:FindFirstChild("Head"), CFrame.new())) < 1e-3, "F " .. kind .. ": headTopAt = the drawn head's box top")
		rig:Destroy()
	end

	---------------------------------------------------------------- G (SEATS2 2026-11-24: seats1 -> seats2 for every body as it is)
	for _, pair in { { "s1BK", "s1BKs" }, { "s1VS", "s1VSs" }, { "s1CS", "s1CSs" }, { "s1DPC", "s1DPCs" } } do
		check(T[pair[1]] == T[pair[2]], "G: src = seats1's stage (the port of 08:17Z): " .. FILES[pair[1]])
	end
	local s1BK = select(1, modules("S1", T.s1BK, T.newDP))
	local gIds = table.clone(allIds)
	table.insert(gIds, "Cyclone")
	for _, id in gIds do
		for _, pas in { false, true } do
			local a, b = s1BK.seat(id, pas), nBK.seat(id, pas)
			local okk, where = same(a, b, tostring(id))
			check(okk and b.none == nil, string.format("G %s %s: BodyKits.seat = seats1's (%s)", id, if pas then "passenger" else "driver", tostring(where)))
		end
		check(nBK.hasPassenger(id) == true, "G " .. id .. ": hasPassenger")
	end
	local s1V = vsOf(T.s1VS, { GROUP = "Default", BodyKits = s1BK })
	for _, id in gIds do
		local m1 = car(id, at)
		seats(s1V, m1)
		m1:SetAttribute("Body", id)
		local c1 = s1V.placeSeats(m1)
		local m2 = car(id, at)
		seats(nVS, m2)
		m2:SetAttribute("Body", id)
		local evicted = 0
		local c2 = nVS.placeSeats(m2, function()
			evicted += 1
		end)
		table.sort(c1)
		table.sort(c2)
		check(sameSeats(seatState(m1), seatState(m2)) and table.concat(c1, ",") == table.concat(c2, ",") and evicted == 0,
			"G " .. id .. ": addSeats + placeSeats = seats1's (changed: " .. table.concat(c2, ",") .. "), nobody evicted")
		m1:Destroy()
		m2:Destroy()
	end
	do
		local m1, m2 = car("Roadster", at), car("Roadster", at)
		seats(s1V, m1)
		seats(nVS, m2)
		local evicted = 0
		for _, body in { "Roadster", "Cyclone", "Roadster", "Cyclone" } do
			m1:SetAttribute("Body", body)
			m2:SetAttribute("Body", body)
			local c1, c2 = s1V.placeSeats(m1), nVS.placeSeats(m2, function()
				evicted += 1
			end)
			check(#c1 == #c2 and sameSeats(seatState(m1), seatState(m2)), "G Roadster / Cyclone changes, now " .. body .. ": = seats1's")
		end
		check(evicted == 0, "G: two-seat bodies never evict")
		m1:Destroy()
		m2:Destroy()
	end
	-- CharacterService: the fit, the seat, the refit unchanged; RideCar = seats1's + the one-seat block only
	for _, mk in { { "type Fit =", "function CharacterService:seat(" }, { "function CharacterService:seat(", "function CharacterService:refit(" },
		{ "function CharacterService:refit(", "function CharacterService:unseat(" }, { "function CharacterService:unseat(", "function CharacterService:vacate(" } } do
		check(cut(T.s1CS, mk[1], mk[2]) == cut(T.newCS, mk[1], mk[2]), "G CharacterService: " .. mk[1] .. " .. unchanged")
	end
	local RIDE_A, RIDE_B = "local PASSENGER_DOOR", "-- Call the car (user"
	local BLOCK = '\t-- SEATS2 2026-11-24: a one-seat car (its body\'s BodyKits row: `seat.passenger = false`) has no seat to offer: say so\n'
		.. '\tif not BodyKits.hasPassenger(car:GetAttribute("Body")) then\n\t\ttell(player, "busy")\n\t\treturn\n\tend\n'
	local r1, r2 = cut(T.s1CS, RIDE_A, RIDE_B), cut(T.newCS, RIDE_A, RIDE_B)
	local found = string.find(r2, BLOCK, 1, true)
	check(found ~= nil and (string.sub(r2, 1, found - 1) .. string.sub(r2, found + #BLOCK)) == r1, "G RideCar: seats1's text + the one-seat block, nothing else")
	-- the ride request itself, on stubs: seats1's and seats2's texts make the same calls on two-seat cars
	local function rideRun(text, BKx, body, occupied, withSeat)
		local calls = {}
		local m = car(body, at)
		seats(nVS, m)
		m:SetAttribute("Body", body)
		if not withSeat and m:FindFirstChild("PassengerSeat") then
			m.PassengerSeat:Destroy()
		end
		if occupied then
			local w = Instance.new("Weld")
			w.Name = "SeatWeld"
			w.Parent = m.PassengerSeat
		end
		local root = Instance.new("Part")
		root.Anchored = true
		root.CFrame = m.PrimaryPart.CFrame * CFrame.new(3.4, 0, 0.2)
		root.Parent = wsBox
		local owner = { UserId = 9 }
		local plr = { UserId = 7, Parent = wsBox, GetAttribute = function()
			return nil
		end }
		local env = {
			BodyKits = BKx, rides = {}, pending = {},
			blocked = function()
				return false
			end,
			racing = function()
				return false
			end,
			diving = function()
				return false
			end,
			Players = { GetPlayerByUserId = function(_, id)
				return if id == 9 then owner else nil
			end },
			svc = function(n)
				return if n == "VehicleService" then { getCar = function()
					return m
				end } else nil
			end,
			CharacterService = {
				root = function()
					return root
				end,
				seat = function(_, _, _, n)
					table.insert(calls, "seat " .. n)
					return true
				end,
			},
			tell = function(_, key)
				table.insert(calls, "tell " .. tostring(key))
			end,
			openDoor = function(_, w)
				table.insert(calls, "open " .. tostring(w))
			end,
			closeDoor = function(_, _, w)
				table.insert(calls, "close " .. tostring(w))
			end,
			R = { ExitMaxSpeed = 12 }, DOOR_LEAD = 0, DOOR_HOLD = 0,
		}
		local onRide = chunk(text .. "\nreturn onRide", env, "onRide")
		onRide(plr, 9)
		task.wait(0.1)
		m:Destroy()
		root:Destroy()
		return table.concat(calls, ", ")
	end
	for _, case in { { "Roadster", false, true }, { "Cyclone", false, true }, { "Roadster", true, true }, { "Roadster", false, false } } do
		local a, b = rideRun(r1, s1BK, case[1], case[2], case[3]), rideRun(r2, nBK, case[1], case[2], case[3])
		check(a == b, string.format("G RideCar on a %s (%s): seats2 = seats1 [%s]", case[1],
			if not case[3] then "no seat part" elseif case[2] then "seat taken" else "seat free", b))
	end
	-- DriverPoseController's seat look-up
	local INFO_A, INFO_B = "local carInfo", "local function drivers("
	local function infoFn(text, BKx)
		return chunk(cut(text, INFO_A, INFO_B) .. "\nreturn infoOf", { SEAT_NAMES = { "DriverSeat", "PassengerSeat" }, BodyKits = BKx }, "infoOf")
	end
	local i1, i2 = infoFn(T.s1DPC, s1BK), infoFn(T.newDPC, nBK)
	for _, id in gIds do
		for _, withP in { true, false } do
			local m = Instance.new("Model")
			for _, n in { "DriverSeat", "PassengerSeat" } do
				if n == "DriverSeat" or withP then
					local s = Instance.new("Seat")
					s.Name = n
					s.Anchored = true
					s.Parent = m
				end
			end
			m:SetAttribute("Body", id)
			local a, b = i1(m, 100), i2(m, 100)
			local eq = a.at == b.at and a.police == b.police and #a.seats == #b.seats and b.oneSeat == nil
			for k, e in a.seats do
				eq = eq and b.seats[k].seat == e.seat and b.seats[k].passenger == e.passenger
			end
			check(eq, string.format("G infoOf %s %s: = seats1's (next look +%.0f s)", id, if withP then "two seats" else "no passenger seat", b.at - 100))
			m:Destroy()
		end
	end

	---------------------------------------------------------------- H (SEATS2 2026-11-24: the one-seat car, a TEST row)
	local tBK, tDP = modules("T1", T.newBK, T.newDP)
	local ONE = "__OneSeat"
	local row1 = table.clone(tBK.Rows.Solo)
	row1.eye, row1.eyePassenger = Vector3.new(0, 3.76, -0.9), nil
	row1.yoke = { at = Vector3.new(0, 2.6, -2.1), tilt = 20 }
	row1.seat = { hip = Vector3.new(0, 1.85, -1.0), headTop = 4.05, passenger = false, elbow = Vector3.new(0, -1, 0) }
	tBK.Rows[ONE] = row1
	local bad = table.clone(tBK.Rows.Solo)
	bad.seat = { headTop = 3.6, passenger = "no" }
	tBK.Rows.__BadSeat = bad
	local d1, p1 = tBK.seat(ONE), tBK.seat(ONE, true)
	check(tBK.hasPassenger(ONE) == false and p1.none == true and d1.none == nil and d1.custom and d1.hip == Vector3.new(0, 1.85, -1.0)
		and d1.at == Vector3.new(0, -0.75, -1.15) and d1.elbow == Vector3.new(0, -1, 0) and p1.elbow == nil and p1.hip.X == 0,
		string.format("H BodyKits: one-seat row: hasPassenger false, driver at %s (seat part), passenger none", tostring(d1.at)))
	check(tBK.seat("__BadSeat") == tBK.Seat.Driver and tBK.hasPassenger("__BadSeat") == true, "H BodyKits: passenger = \"no\" (not a Vector3 / false): the Roadster's seat, with a warning")
	for id in nBK.Rows do
		check(tBK.hasPassenger(id) == true, "H " .. id .. ": still offers a passenger seat")
	end
	local tV = vsOf(T.newVS, { GROUP = "Default", BodyKits = tBK })
	-- spawn
	do
		local m = car(ONE, at)
		seats(tV, m)
		m:SetAttribute("Body", ONE)
		local ev = {}
		local ch = tV.placeSeats(m, function(n)
			table.insert(ev, n)
		end)
		local ds = m:FindFirstChild("DriverSeat")
		check(m:FindFirstChild("PassengerSeat") == nil and ds and ds.SeatMount.C0.Position == d1.at and ds:GetAttribute("HeadTop") == d1.maxHead
			and table.find(ch, "PassengerSeat") and table.concat(ev, ",") == "PassengerSeat",
			"H spawn on the one-seat body: no PassengerSeat (evict asked for it), the driver's seat centred at " .. tostring(ds and ds.SeatMount.C0.Position))
		local ch2 = tV.placeSeats(m, function(n)
			table.insert(ev, n)
		end)
		check(#ch2 == 0 and #ev == 1, "H spawn: a second placeSeats changes nothing")
		m:Destroy()
	end
	-- the ride request
	local rideOne = rideRun(r2, tBK, ONE, false, false)
	check(rideOne == "tell busy", "H RideCar on the one-seat car: refused with the \"busy\" notice (NOT RIGHT NOW), no door, no seat [" .. rideOne .. "]")
	local rideOneOld = rideRun(r1, tBK, ONE, false, false)
	note("H RideCar on the one-seat car with seats1's text: [" .. rideOneOld .. "] (silent)")
	-- a body change to the one-seat body with a driver and a passenger seated, and back
	do
		local rides2 = {}
		local CS2 = chunk("local CharacterService = {}\n" .. cut(T.newCS, "function CharacterService:refit(", "function CharacterService:unseat(")
			.. cut(T.newCS, "function CharacterService:vacateSeat(", "\nlocal PLACE_CHECKS") .. "\nreturn CharacterService", { rides = rides2, fitSeat = fitSeat }, "CS2")
		local unseated = {}
		CS2.unseat = function(_, p) -- (the game's unseat, as far as the seat goes: the weld off, the ride over)
			table.insert(unseated, p.Name)
			local r = rides2[p]
			local w = r and r.seat:FindFirstChild("SeatWeld")
			if w then
				w:Destroy()
			end
			rides2[p] = nil
		end
		local m = car("Roadster", at)
		seats(tV, m)
		m:SetAttribute("Body", "Roadster")
		tV.placeSeats(m)
		local who = {}
		for _, x in { { "DriverSeat", "r15" }, { "PassengerSeat", "tall" } } do
			local rig = newRig(x[2])
			local sw, ft = fitNew(rig, m, x[1])
			local p = { Character = rig, Name = x[1] }
			rides2[p] = { car = m, seat = m[x[1]], name = x[1], fit = ft }
			who[x[1]] = { rig = rig, sw = sw, c0 = sw.C0, c1 = sw.C1, scale = rig:GetScale(), p = p }
		end
		m:SetAttribute("Body", ONE)
		local ev = {}
		local ch = tV.placeSeats(m, function(n)
			table.insert(ev, n)
			CS2:vacateSeat(m, n)
		end)
		if #ch > 0 then
			CS2:refitCar(m)
		end
		local w = who.DriverSeat
		check(table.concat(unseated, ",") == "PassengerSeat" and rides2[who.PassengerSeat.p] == nil and rides2[w.p] ~= nil and m:FindFirstChild("PassengerSeat") == nil,
			"H to the one-seat body: the passenger put out (vacateSeat -> unseat, once), the PassengerSeat gone, the driver still seated")
		local top = drawnTop(w.rig, m, "DriverSeat", w.sw)
		local lt = (m.PrimaryPart.CFrame * CFrame.new(0, -1.85, 0)):PointToObjectSpace(w.rig.LowerTorso.Position)
		local floor = w.rig:GetScale() / (w.rig:GetAttribute("RE_SeatScale") or w.rig:GetScale()) <= tBK.Seat.MinScale + 1e-4
		check((top <= d1.headTop + 0.005 or floor) and math.abs(lt.X) < 0.05 and m.DriverSeat.SeatMount.C0.Position == d1.at,
			string.format("H to the one-seat body: the driver refitted on the centred seat (x%.4f, head as drawn %.4f under %.2f, hips at x %.3f)",
				w.rig:GetScale(), top, d1.headTop, lt.X))
		m:SetAttribute("Body", "Roadster")
		ev = {}
		ch = tV.placeSeats(m, function(n)
			table.insert(ev, n)
		end)
		if #ch > 0 then
			CS2:refitCar(m)
		end
		local f = car("Roadster", at)
		seats(tV, f)
		f:SetAttribute("Body", "Roadster")
		tV.placeSeats(f)
		check(#ev == 0 and m:FindFirstChild("PassengerSeat") ~= nil and sameSeats(seatState(m), seatState(f)),
			"H back to the Roadster: the PassengerSeat back, both seats exactly as a fresh spawn's, nobody evicted")
		local dc0 = (w.sw.C0.Position - w.c0.Position).Magnitude + (w.sw.C0.LookVector - w.c0.LookVector).Magnitude
		check(dc0 < 1e-4 and (w.sw.C1.Position - w.c1.Position).Magnitude < 1e-4 and math.abs(w.rig:GetScale() - w.scale) < 1e-5,
			string.format("H back to the Roadster: the driver as at the first sit (C0 off %.1e, scale %.5f / %.5f)", dc0, w.rig:GetScale(), w.scale))
		for _, x in who do
			x.rig:Destroy()
		end
		m:Destroy()
		f:Destroy()
	end
	-- the centred driver: the server's fit and DriverPose's (menu chase, films), the held yoke on a centred yoke
	for _, kind in { "r15", "tall", "r6", "huge" } do
		local mc = car(ONE, at)
		seats(tV, mc)
		mc:SetAttribute("Body", ONE)
		tV.placeSeats(mc)
		local rig = newRig(if kind == "huge" then "tall" else kind)
		if kind == "huge" then
			rig:ScaleTo(1.35)
			draw(rig, CFrame.new(0, 1000, 0), nil)
		end
		local sw = fitNew(rig, mc, "DriverSeat")
		local top = drawnTop(rig, mc, "DriverSeat", sw)
		local hipPart = rig:FindFirstChild("LowerTorso") or rig:FindFirstChild("Torso")
		local lt = (mc.PrimaryPart.CFrame * CFrame.new(0, -1.85, 0)):PointToObjectSpace(hipPart.Position)
		local floor = rig:GetScale() / (rig:GetAttribute("RE_SeatScale") or rig:GetScale()) <= tBK.Seat.MinScale + 1e-4
		check((top <= d1.headTop + 0.005 or floor) and math.abs(lt.X) < 0.05,
			string.format("H centred driver (server) %s: x%.4f of x%.2f%s, head as drawn %.4f, hips at x %.3f", kind, rig:GetScale(),
				rig:GetAttribute("RE_SeatScale") or rig:GetScale(), if floor then " (the floor)" else "", top, lt.X))
		rig:Destroy()
		mc:Destroy()
	end
	for _, kind in KINDS do
		local rig = newRig(kind)
		local m = tDP.measure(rig)
		local k = tDP.fitScale(m, d1)
		rig:ScaleTo(rig:GetScale() * k)
		local carF = CFrame.new(200, 1000, 0) * CFrame.Angles(0, 0.3, 0)
		local rootCF = carF * tDP.rootIn(m, k, d1)
		draw(rig, rootCF, tDP.pose(m.r6, d1.recline))
		local top = boxTop(rig:FindFirstChild("Head"), carF)
		local hipPart = rig:FindFirstChild("LowerTorso") or rig:FindFirstChild("Torso")
		local hx = carF:PointToObjectSpace(hipPart.Position).X
		check((math.abs(top - d1.headTop) < 0.003 or (k == 1 and top <= d1.headTop) or k <= d1.minScale + 1e-6) and math.abs(hx) < 0.05,
			string.format("H centred driver (DriverPose) %s: x%.4f, head as drawn %.4f, hips at x %.3f", kind, k, top, hx))
		local yf = tBK.yokeFrame(row1)
		local arm = tDP.armRig(rig, d1.recline, carF, yf, d1.elbow)
		if arm then
			draw(rig, rootCF, tDP.armPose(arm, 0))
			local off, xs = 0, {}
			for _, side in { "Left", "Right" } do
				local hand = rig:FindFirstChild(side .. "Hand") or rig:FindFirstChild(side .. " Arm")
				local g = hand:FindFirstChild(side .. "GripAttachment")
				local gp = carF:PointToObjectSpace(g.WorldPosition)
				off = math.max(off, (gp - yf * Vector3.new(if side == "Right" then 0.43 else -0.43, -0.01, 0)).Magnitude)
				xs[side] = gp.X
			end
			local la = rig:FindFirstChild("LeftUpperArm") or rig:FindFirstChild("Left Arm")
			local ra = rig:FindFirstChild("RightUpperArm") or rig:FindFirstChild("Right Arm")
			local lx, rx = carF:PointToObjectSpace(la.Position).X, carF:PointToObjectSpace(ra.Position).X
			check(off < 0.2 and math.abs(xs.Left + xs.Right) < 0.05 and math.abs(lx + rx) < 0.05,
				string.format("H centred held yoke %s: hands up to %.3f off the grips, mirrored (hands x %.3f / %.3f, upper arms %.3f / %.3f)",
					kind, off, xs.Left, xs.Right, lx, rx))
		else
			check(false, "H centred held yoke " .. kind .. ": no arm rig")
		end
		rig:Destroy()
	end
	-- DriverPoseController's look-up on the one-seat car
	do
		local iT = infoFn(T.newDPC, tBK)
		local iO = infoFn(T.s1DPC, tBK)
		local m = Instance.new("Model")
		local s = Instance.new("Seat")
		s.Name = "DriverSeat"
		s.Anchored = true
		s.Parent = m
		m:SetAttribute("Body", ONE)
		local a, b = iO(m, 100), iT(m, 100)
		check(#b.seats == 1 and b.at == 105 and b.oneSeat == ONE and a.at == 101,
			string.format("H infoOf on the one-seat car: 1 seat, looked at again in %.0f s (seats1: %.0f s, every second for a 'missing' seat)", b.at - 100, a.at - 100))
		local ps = Instance.new("Seat")
		ps.Name = "PassengerSeat"
		ps.Anchored = true
		ps.Parent = m
		m:SetAttribute("Body", "Roadster")
		local b2 = iT(m, 100.1)
		check(#b2.seats == 2 and b2.oneSeat == nil, "H infoOf: the body changed back: both seats seen at once (not after 5 s)")
		m:Destroy()
	end
	-- the cameras' cabin box (Visuals CABIN_BOX, symmetric): the centred seat inside
	check(math.abs(d1.hip.X) < 2.7 and d1.hip.Y > 0.9 and d1.headTop < 4.2 and d1.hip.Z > -3.7 and d1.hip.Z < 4.2, "H the centred seat (hips, head cap) inside the cameras' cabin box")
	---------------------------------------------------------------- I (CABIN2 2026-11-24: the REAL Devlo X / Lambro Solo rows of cabins2)
	-- (cabins2\tools\make_seats_check.py splices this into seats2's check; never run alone. NEW of A .. H stays seats2's stage; here
	-- cBK = cabins2's staged BodyKits = what cars2 holds, with seats2's VehicleService / CharacterService / DriverPoseController texts.)
	local V3 = Vector3.new
	local cBK = select(1, modules("C2", T.cabBK, T.newDP))
	local SES = game:GetService("ScriptEditorService")
	local placeBK = (SES:GetEditorSource(game:GetService("ReplicatedStorage").Shared.BodyKits):gsub("\r", ""))
	check(placeBK == T.cabBK, string.format("I: the place's Shared.BodyKits = cabins2's staged file (%d bytes)", #T.cabBK))
	local TWO = { Devlo = true, Solo = true }
	local NEWF = { "eye", "eyePassenger", "yoke", "screen", "seat", "wing", "plate" } -- MOUNTS 2026-11-24: + wing, plate
	for id, row in nBK.Rows do
		if TWO[id] then
			local a, b = table.clone(row), table.clone(cBK.Rows[id])
			for _, k in NEWF do
				a[k], b[k] = nil, nil
			end
			local okk, where = same(a, b, id)
			check(okk, "I " .. id .. ": every field but eye / eyePassenger / yoke / screen / seat = seats2's row (" .. tostring(where) .. ")")
		else
			local ra, rb = row, cBK.Rows[id]
			if id == "Cyclone" then -- MOUNTS 2026-11-24: its wing / plate let through (checked below)
				ra, rb = table.clone(ra), table.clone(rb)
				ra.wing, ra.plate, rb.wing, rb.plate = nil, nil, nil, nil
			end
			local okk, where = same(ra, rb, id)
			check(okk, "I " .. id .. ": the row = seats2's, bit for bit (" .. tostring(where) .. ")")
		end
	end
	for id in cBK.Rows do
		check(nBK.Rows[id] ~= nil, "I: no new row " .. id)
	end
	-- the two rows hold the modeller's numbers (row.json) exactly
	do
		local d, s = cBK.Rows.Devlo, cBK.Rows.Solo
		local okD = d.eye == V3(-1, 3.35, -1.4) and d.eyePassenger == V3(1, 3.35, -1.4) and d.yoke.at == V3(-1, 2.5, -2.5) and d.yoke.tilt == 20
			and d.screen.at == V3(0.45, 2.34, -3.3) and d.screen.yaw == 20 and d.screen.tilt == 18 and d.screen.width == 1.1 and d.screen.stalk == V3(0.45, 2.72, -3.98)
			and d.seat.hip == V3(-1, 1.35, -1.5) and d.seat.headTop == 3.55 and d.seat.elbow == V3(-1, -1, 0) and d.seat.passenger == nil and d.seat.recline == nil
		check(okD, "I Devlo row = Devlo\\export_seat\\row.json: eye, eyePassenger, yoke, screen, seat")
		local okS = s.eye == V3(0, 3.759, -0.9) and s.eyePassenger == nil and s.yoke.at == V3(0, 3, -1.95) and s.yoke.tilt == 20
			and s.screen.at == V3(0, 3.02, -2.78) and s.screen.yaw == 0 and s.screen.tilt == 36 and s.screen.width == 0.8 and s.screen.stalk == V3(0, 2.68, -2.88)
			and s.seat.hip == V3(0, 1.85, -1) and s.seat.passenger == false and s.seat.headTop == 4.05 and s.seat.elbow == V3(-1.5, -1, 0) and s.seat.recline == nil
		check(okS, "I Solo row = Solo\\export_solo\\row.json: eye (no eyePassenger), yoke, screen, seat with passenger = false")
	end
	-- MOUNTS 2026-11-24: the mounts are the staged numbers; the Devlo has no wing; the other rows carry none they did not have
	do
		local d, s, c = cBK.Rows.Devlo, cBK.Rows.Solo, cBK.Rows.Cyclone
		check(d.wing == nil and d.plate and d.plate.at == V3(2.3, 1.65, 6.5765) and d.plate.normal == V3(-0.1645, 0.0013, 0.9864),
			"I Devlo mounts: no `wing`, the plate at (2.3, 1.65, 6.5765) facing (-0.1645, 0.0013, 0.9864)")
		check(s.wing and s.wing.at == V3(0, 3.335, 6.75) and s.wing.normal == V3(0, 1, 0) and s.wing.width == 2.6 and s.plate and s.plate.at == V3(0, 1.265, 5.4389)
			and s.plate.normal == V3(0, 0, 1), "I Solo mounts: the wing at (0, 3.335, 6.75) up, 2.6 wide; the plate at (0, 1.265, 5.4389) facing back")
		check(c.wing and c.wing.at == V3(0, 2.96, 6.45) and c.wing.normal == V3(0, 1, 0) and c.wing.width == 3.0 and c.plate and c.plate.at == V3(0, 1.96, 6.8978)
			and c.plate.normal == V3(0, -0.3891, 0.9212), "I Cyclone mounts: the wing at (0, 2.96, 6.45) up, 3.0 wide; the plate at (0, 1.96, 6.8978) facing (0, -0.3891, 0.9212)")
		for id, row in cBK.Rows do
			if id ~= "Devlo" and id ~= "Solo" and id ~= "Cyclone" then
				check((same(row.wing, nBK.Rows[id].wing, id)) and (same(row.plate, nBK.Rows[id].plate, id)), "I " .. id .. ": wing / plate as before (by value)")
			end
		end
	end
	-- every other body: the same seat tables and the same seats as with seats2's rows
	local iIds = table.clone(allIds)
	table.insert(iIds, "Cyclone")
	local cV = vsOf(T.newVS, { GROUP = "Default", BodyKits = cBK })
	for _, id in iIds do
		if TWO[id] then
			continue
		end
		local eqT = true
		for _, pas in { false, true } do
			local okk = same(nBK.seat(id, pas), cBK.seat(id, pas), tostring(id))
			eqT = eqT and okk
		end
		local m1 = car(id, at)
		seats(nVS, m1)
		m1:SetAttribute("Body", id)
		local c1 = nVS.placeSeats(m1)
		local m2 = car(id, at)
		seats(cV, m2)
		m2:SetAttribute("Body", id)
		local evicted = 0
		local c2 = cV.placeSeats(m2, function()
			evicted += 1
		end)
		table.sort(c1)
		table.sort(c2)
		check(eqT and cBK.hasPassenger(id) == true and sameSeats(seatState(m1), seatState(m2)) and table.concat(c1, ",") == table.concat(c2, ",") and evicted == 0,
			"I " .. id .. ": BodyKits.seat, hasPassenger, addSeats + placeSeats = with seats2's rows (bit for bit), nobody evicted")
		m1:Destroy()
		m2:Destroy()
	end

	-- the Devlo: its own seat place for both seats
	local dd, dp = cBK.seat("Devlo"), cBK.seat("Devlo", true)
	local wantD, wantP = D.at + (V3(-1, 1.35, -1.5) - D.hip), P.at + (V3(1, 1.35, -1.5) - P.hip)
	check(cBK.hasPassenger("Devlo") and dd.custom and dp.custom and dd.none == nil and dp.none == nil and (dd.hip - V3(-1, 1.35, -1.5)).Magnitude < 1e-5
		and (dp.hip - V3(1, 1.35, -1.5)).Magnitude < 1e-5 and (dd.at - wantD).Magnitude < 1e-4 and (dp.at - wantP).Magnitude < 1e-4
		and math.abs(dd.maxHead - (3.55 - 1.85)) < 1e-6 and math.abs(dp.maxHead - (3.55 - 1.85)) < 1e-6 and dd.elbow == V3(-1, -1, 0) and dp.elbow == nil and dd.recline == 18,
		string.format("I Devlo BodyKits.seat: two seats, driver hips %s seat part %s, passenger hips %s seat part %s, HeadTop attribute %.4f (3.55 in the car frame), the driver's elbow %s, recline %s",
			tostring(dd.hip), tostring(dd.at), tostring(dp.hip), tostring(dp.at), dd.maxHead, tostring(dd.elbow), tostring(dd.recline)))
	local function hipsOf(rig, m)
		local hp = rig:FindFirstChild("LowerTorso") or rig:FindFirstChild("Torso")
		return (m.PrimaryPart.CFrame * CFrame.new(0, -1.85, 0)):PointToObjectSpace(hp.Position)
	end
	local function floorOf(rig)
		return rig:GetScale() / (rig:GetAttribute("RE_SeatScale") or rig:GetScale()) <= cBK.Seat.MinScale + 1e-4
	end
	do -- spawn
		local m = car("Devlo", at)
		seats(cV, m)
		m:SetAttribute("Body", "Devlo")
		local ev = {}
		local ch = cV.placeSeats(m, function(n)
			table.insert(ev, n)
		end)
		local ds, ps = m:FindFirstChild("DriverSeat"), m:FindFirstChild("PassengerSeat")
		check(ds and ps and (ds.SeatMount.C0.Position - dd.at).Magnitude < 1e-5 and (ps.SeatMount.C0.Position - dp.at).Magnitude < 1e-5
			and (m.PrimaryPart.CFrame:ToObjectSpace(ds.CFrame).Position - dd.at).Magnitude < 1e-4 and (m.PrimaryPart.CFrame:ToObjectSpace(ps.CFrame).Position - dp.at).Magnitude < 1e-4
			and ds:GetAttribute("HeadTop") == dd.maxHead and ps:GetAttribute("HeadTop") == dp.maxHead and #ch == 2 and #ev == 0,
			string.format("I Devlo spawn: both seat parts at its own hips (driver %s, passenger %s), HeadTop %.4f on both, nobody evicted",
				tostring(ds and ds.SeatMount.C0.Position), tostring(ps and ps.SeatMount.C0.Position), ds and ds:GetAttribute("HeadTop") or -1))
		check(#cV.placeSeats(m) == 0, "I Devlo spawn: a second placeSeats changes nothing")
		m:Destroy()
	end
	-- fresh sits in the Devlo (the server's fit)
	for _, x in { { "DriverSeat", "r15" }, { "PassengerSeat", "r15" }, { "DriverSeat", "tall" }, { "PassengerSeat", "tall" }, { "DriverSeat", "r6" }, { "DriverSeat", "huge" } } do
		local mc = car("Devlo", at)
		seats(cV, mc)
		mc:SetAttribute("Body", "Devlo")
		cV.placeSeats(mc)
		local rig = newRig(if x[2] == "huge" then "tall" else x[2])
		if x[2] == "huge" then
			rig:ScaleTo(1.35)
			draw(rig, CFrame.new(0, 1000, 0), nil)
		end
		local sw = fitNew(rig, mc, x[1])
		local s = cBK.seat("Devlo", x[1] == "PassengerSeat")
		local top = drawnTop(rig, mc, x[1], sw)
		local hp = hipsOf(rig, mc)
		local fl = floorOf(rig)
		-- (z only for R15: LowerTorso holds the hips; an R6's "Torso" centre stands up the reclined back, behind the hips)
		check((top <= s.headTop + 0.005 or fl) and math.abs(hp.X - s.hip.X) < 0.05 and (rig:FindFirstChild("LowerTorso") == nil or math.abs(hp.Z - s.hip.Z) < 0.1),
			string.format("I Devlo fresh %s %s: x%.4f of x%.2f%s, head as drawn %.4f (cap %.2f), hips at (%.3f, %.3f, %.3f) (seat hips %s)", x[2], x[1], rig:GetScale(),
				rig:GetAttribute("RE_SeatScale") or rig:GetScale(), if fl then " (the floor)" else "", top, s.headTop, hp.X, hp.Y, hp.Z, tostring(s.hip)))
		rig:Destroy()
		mc:Destroy()
	end
	-- the ride request on the Devlo: as on any two-seat car
	do
		local a, b = rideRun(r2, nBK, "Devlo", false, true), rideRun(r2, cBK, "Devlo", false, true)
		check(a == b and string.find(b, "seat PassengerSeat", 1, true) ~= nil, "I RideCar on the Devlo (seat free): offered as before [" .. b .. "]")
	end

	-- the Solo: a REAL one-seat row
	local sd, sp = cBK.seat("Solo"), cBK.seat("Solo", true)
	check(cBK.hasPassenger("Solo") == false and sp.none == true and sd.none == nil and sd.custom and (sd.hip - V3(0, 1.85, -1)).Magnitude < 1e-5
		and (sd.at - V3(0, -0.75, -1.15)).Magnitude < 1e-4 and math.abs(sd.maxHead - (4.05 - 1.85)) < 1e-6 and sd.elbow == V3(-1.5, -1, 0) and sp.elbow == nil,
		string.format("I Solo BodyKits.seat: hasPassenger false, the driver's seat part centred at %s, HeadTop %.4f, elbow %s; the passenger table marked none",
			tostring(sd.at), sd.maxHead, tostring(sd.elbow)))
	do -- spawn
		local m = car("Solo", at)
		seats(cV, m)
		m:SetAttribute("Body", "Solo")
		local ev = {}
		local ch = cV.placeSeats(m, function(n)
			table.insert(ev, n)
		end)
		local ds = m:FindFirstChild("DriverSeat")
		check(m:FindFirstChild("PassengerSeat") == nil and ds and (ds.SeatMount.C0.Position - sd.at).Magnitude < 1e-5 and ds:GetAttribute("HeadTop") == sd.maxHead
			and table.find(ch, "PassengerSeat") ~= nil and table.concat(ev, ",") == "PassengerSeat",
			"I Solo spawn: NO PassengerSeat (evict asked for it once), the driver's seat centred at " .. tostring(ds and ds.SeatMount.C0.Position))
		local ch2 = cV.placeSeats(m, function(n)
			table.insert(ev, n)
		end)
		check(#ch2 == 0 and #ev == 1, "I Solo spawn: a second placeSeats changes nothing")
		m:Destroy()
	end
	-- the ride request on the Solo: refused
	do
		local r = rideRun(r2, cBK, "Solo", false, false)
		check(r == "tell busy", "I RideCar on the Solo: refused with the \"busy\" notice, no door, no seat [" .. r .. "]")
		local r3 = rideRun(r2, cBK, "Solo", false, true)
		check(r3 == "tell busy", "I RideCar on the Solo even if a stray PassengerSeat part stood on it: refused [" .. r3 .. "]")
	end
	-- body changes TO the Solo with a driver and a passenger seated, and back (from the Roadster and from the Devlo)
	for _, from in { "Roadster", "Devlo" } do
		local rides2 = {}
		local CS2 = chunk("local CharacterService = {}\n" .. cut(T.newCS, "function CharacterService:refit(", "function CharacterService:unseat(")
			.. cut(T.newCS, "function CharacterService:vacateSeat(", "\nlocal PLACE_CHECKS") .. "\nreturn CharacterService", { rides = rides2, fitSeat = fitSeat }, "CS2")
		local unseated = {}
		CS2.unseat = function(_, p)
			table.insert(unseated, p.Name)
			local r = rides2[p]
			local w = r and r.seat:FindFirstChild("SeatWeld")
			if w then
				w:Destroy()
			end
			rides2[p] = nil
		end
		local m = car(from, at)
		seats(cV, m)
		m:SetAttribute("Body", from)
		cV.placeSeats(m)
		local who = {}
		for _, x in { { "DriverSeat", "r15" }, { "PassengerSeat", "tall" } } do
			local rig = newRig(x[2])
			local sw, ft = fitNew(rig, m, x[1])
			local p = { Character = rig, Name = x[1] }
			rides2[p] = { car = m, seat = m[x[1]], name = x[1], fit = ft }
			who[x[1]] = { rig = rig, sw = sw, c0 = sw.C0, c1 = sw.C1, scale = rig:GetScale(), p = p }
		end
		m:SetAttribute("Body", "Solo")
		local ch = cV.placeSeats(m, function(n)
			CS2:vacateSeat(m, n)
		end)
		if #ch > 0 then
			CS2:refitCar(m)
		end
		local w = who.DriverSeat
		check(table.concat(unseated, ",") == "PassengerSeat" and rides2[who.PassengerSeat.p] == nil and rides2[w.p] ~= nil and m:FindFirstChild("PassengerSeat") == nil,
			"I " .. from .. " -> Solo with both seated: the passenger put out (vacateSeat -> unseat, once), the PassengerSeat gone, the driver still seated")
		local top = drawnTop(w.rig, m, "DriverSeat", w.sw)
		local hp = hipsOf(w.rig, m)
		check((top <= sd.headTop + 0.005 or floorOf(w.rig)) and math.abs(hp.X) < 0.05 and math.abs(hp.Z - sd.hip.Z) < 0.1 and (m.DriverSeat.SeatMount.C0.Position - sd.at).Magnitude < 1e-5,
			string.format("I %s -> Solo: the driver refitted on the centred seat (x%.4f, head as drawn %.4f under %.2f, hips at (%.3f, %.3f, %.3f))",
				from, w.rig:GetScale(), top, sd.headTop, hp.X, hp.Y, hp.Z))
		m:SetAttribute("Body", from)
		local ev = {}
		ch = cV.placeSeats(m, function(n)
			table.insert(ev, n)
		end)
		if #ch > 0 then
			CS2:refitCar(m)
		end
		local f = car(from, at)
		seats(cV, f)
		f:SetAttribute("Body", from)
		cV.placeSeats(f)
		check(#ev == 0 and m:FindFirstChild("PassengerSeat") ~= nil and sameSeats(seatState(m), seatState(f)),
			"I Solo -> " .. from .. ": the PassengerSeat back, both seats exactly as a fresh " .. from .. " spawn's, nobody evicted")
		local dc0 = (w.sw.C0.Position - w.c0.Position).Magnitude + (w.sw.C0.LookVector - w.c0.LookVector).Magnitude
		check(dc0 < 1e-4 and (w.sw.C1.Position - w.c1.Position).Magnitude < 1e-4 and math.abs(w.rig:GetScale() - w.scale) < 1e-5,
			string.format("I Solo -> %s: the driver as at the first sit (C0 off %.1e, scale %.5f / %.5f)", from, dc0, w.rig:GetScale(), w.scale))
		for _, x in who do
			x.rig:Destroy()
		end
		m:Destroy()
		f:Destroy()
	end
	-- fresh sits in the Solo (the server's fit)
	for _, kind in { "r15", "tall", "r6", "huge" } do
		local mc = car("Solo", at)
		seats(cV, mc)
		mc:SetAttribute("Body", "Solo")
		cV.placeSeats(mc)
		local rig = newRig(if kind == "huge" then "tall" else kind)
		if kind == "huge" then
			rig:ScaleTo(1.35)
			draw(rig, CFrame.new(0, 1000, 0), nil)
		end
		local sw = fitNew(rig, mc, "DriverSeat")
		local top = drawnTop(rig, mc, "DriverSeat", sw)
		local hp = hipsOf(rig, mc)
		local fl = floorOf(rig)
		check((top <= sd.headTop + 0.005 or fl) and math.abs(hp.X) < 0.05,
			string.format("I Solo fresh %s: x%.4f of x%.2f%s, head as drawn %.4f (cap %.2f), hips at x %.3f", kind, rig:GetScale(),
				rig:GetAttribute("RE_SeatScale") or rig:GetScale(), if fl then " (the floor)" else "", top, sd.headTop, hp.X))
		rig:Destroy()
		mc:Destroy()
	end
	-- the held yoke (what other players see; DriverPose's fit, as the menu chase): both cars, three rigs
	for _, id in { "Devlo", "Solo" } do
		local s = cBK.seat(id)
		local yf = cBK.yokeFrame(cBK.Rows[id])
		for _, kind in KINDS do
			local rig = newRig(kind)
			local m = nDP.measure(rig)
			local k = nDP.fitScale(m, s)
			rig:ScaleTo(rig:GetScale() * k)
			local carF = CFrame.new(240, 1000, 0) * CFrame.Angles(0, 0.5, 0)
			local rootCF = carF * nDP.rootIn(m, k, s)
			draw(rig, rootCF, nDP.pose(m.r6, s.recline))
			local top = boxTop(rig:FindFirstChild("Head"), carF)
			local arm = nDP.armRig(rig, s.recline, carF, yf, s.elbow)
			local off = math.huge
			if arm then
				draw(rig, rootCF, nDP.armPose(arm, 0))
				off = 0
				for _, side in { "Left", "Right" } do
					local hand = rig:FindFirstChild(side .. "Hand") or rig:FindFirstChild(side .. " Arm")
					local g = hand:FindFirstChild(side .. "GripAttachment")
					off = math.max(off, (carF:PointToObjectSpace(g.WorldPosition) - yf * V3(if side == "Right" then 0.43 else -0.43, -0.01, 0)).Magnitude)
				end
			end
			check(arm ~= nil and off <= 0.1 and (math.abs(top - s.headTop) < 0.003 or (k == 1 and top <= s.headTop) or k <= s.minScale + 1e-6),
				string.format("I %s held yoke %s (DriverPose x%.4f, head %.4f): both hands within %.3f of their grips (limit 0.10)", id, kind, k, top, off))
			rig:Destroy()
		end
	end
	-- DriverPoseController's look-up on the real Solo, and the Devlo with both seats
	do
		local iC = infoFn(T.newDPC, cBK)
		local m = Instance.new("Model")
		local s = Instance.new("Seat")
		s.Name = "DriverSeat"
		s.Anchored = true
		s.Parent = m
		m:SetAttribute("Body", "Solo")
		local b = iC(m, 100)
		check(#b.seats == 1 and b.at == 105 and b.oneSeat == "Solo", string.format("I infoOf on the Solo: 1 seat, looked at again in %.0f s", b.at - 100))
		local ps = Instance.new("Seat")
		ps.Name = "PassengerSeat"
		ps.Anchored = true
		ps.Parent = m
		m:SetAttribute("Body", "Devlo")
		local b2 = iC(m, 100.1)
		check(#b2.seats == 2 and b2.oneSeat == nil, "I infoOf: the body changed to the Devlo: both seats seen at once")
		m:Destroy()
	end
	-- the cameras' cabin box (Visuals CABIN_BOX)
	for _, id in { "Devlo", "Solo" } do
		for _, pas in { false, true } do
			local s = cBK.seat(id, pas)
			if s.none then
				continue
			end
			check(math.abs(s.hip.X) < 2.7 and s.hip.Y > 0.9 and s.headTop < 4.2 and s.hip.Z > -3.7 and s.hip.Z < 4.2,
				string.format("I %s %s seat (hips %s, head cap %.2f) inside the cameras' cabin box", id, if pas then "passenger" else "driver", tostring(s.hip), s.headTop))
		end
	end
end)
if not ok then
	fail += 1
	table.insert(lines, "ERROR " .. tostring(err))
end
pcall(function()
	box:Destroy()
end)
pcall(function()
	wsBox:Destroy()
end)
result = string.format("hidebars1 seats_check (seats2's A .. H + I): %d passed, %d failed\n%s", pass, fail, table.concat(lines, "\n"))
_G.HIDEBARS1_SEATS_CHECK = result
return result
