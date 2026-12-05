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
			if not case[3] then "no seat part" elseif case[2] then "seat taken" else "seat free" end, b))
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
