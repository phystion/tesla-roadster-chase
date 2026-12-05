	---------------------------------------------------------------- I (CABIN2 2026-11-24: the REAL Devlo X / Lambro Solo rows of cabins2)
	-- (cabins2\tools\make_seats_check.py splices this into seats2's check; never run alone. NEW of A .. H stays seats2's stage; here
	-- cBK = cabins2's staged BodyKits = what cars2 holds, with seats2's VehicleService / CharacterService / DriverPoseController texts.)
	local V3 = Vector3.new
	local cBK = select(1, modules("C2", T.cabBK, T.newDP))
	local SES = game:GetService("ScriptEditorService")
	local placeBK = (SES:GetEditorSource(game:GetService("ReplicatedStorage").Shared.BodyKits):gsub("\r", ""))
	check(placeBK == T.cabBK, string.format("I: the place's Shared.BodyKits = cabins2's staged file (%d bytes)", #T.cabBK))
	local TWO = { Devlo = true, Solo = true }
	local NEWF = { "eye", "eyePassenger", "yoke", "screen", "seat" }
	for id, row in nBK.Rows do
		if TWO[id] then
			local a, b = table.clone(row), table.clone(cBK.Rows[id])
			for _, k in NEWF do
				a[k], b[k] = nil, nil
			end
			local okk, where = same(a, b, id)
			check(okk, "I " .. id .. ": every field but eye / eyePassenger / yoke / screen / seat = seats2's row (" .. tostring(where) .. ")")
		else
			local okk, where = same(row, cBK.Rows[id], id)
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
