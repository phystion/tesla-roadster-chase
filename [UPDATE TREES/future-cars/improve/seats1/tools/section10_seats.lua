-- SEATS 2026-11-24, section 10 of seats1\tools\kit_systems_check.lua (make_check.py splices it in; never run alone): the per-car seats
-- (user: "Yes, per-car seats") with the NEW rows (seats1's BodyKits) and NEW DriverPose (seats1's), BASE = src's.
--   10.1 every row but the Cyclone has no `seat` and gets the Roadster's seat tables; those = BASE DriverPose's HIP / CUSHION_Y / ROOF_Y /
--        RECLINE and VehicleService's old SEATS numbers; NEW DriverPose's constants = BASE's
--   10.2 the Cyclone's seat: custom, headTop 3.6, the Roadster's seat place, the driver's held yoke (elbow), none for the passenger
--   10.3 every row's seats (hips, head cap) inside the cabin box the cameras test (Visuals CABIN_BOX, DriverPoseController CABIN_VIEW)
--   10.4 the NEW Cyclone as built + the default R15 seated on its seat by DriverPose (fitScale / rootIn), drawn by its joints: the head's box
--        top on headTop; the driver's hands on the yoke's grips (DriverPose.armRig with the seat's elbow, the built car's Visuals.yoke); the
--        same for the Roadster's seat with no elbow: BASE and NEW place the body the same
local function seatSection(N, B, Config, check, note)
	local V3 = Vector3.new
	local NB = N.BodyKits
	local ND, BD = N.DriverPose, B.DriverPose
	-- 10.1
	local D, P = NB.Seat.Driver, NB.Seat.Passenger
	for id, row in NB.Rows do
		if id ~= "Cyclone" then
			check(row.seat == nil and NB.seat(id) == D and NB.seat(id, true) == P, "10. " .. id .. ": no `seat`, the Roadster's seat tables")
		end
	end
	check(NB.seat(nil) == D and NB.seat("NoSuchBody", true) == P, "10. no body / an unknown body: the Roadster's seat tables")
	check(D.hip == BD.HIP and D.cushion == BD.CUSHION_Y and D.roof == BD.ROOF_Y and D.recline == BD.RECLINE and P.hip == V3(1.3, 1.35, 0.75),
		"10. the Roadster's seat = BASE DriverPose's HIP / CUSHION_Y / ROOF_Y / RECLINE (passenger mirrored)")
	check(D.at == V3(-1.3, -1.25, 0.6) and P.at == V3(1.3, -1.25, 0.6) and D.maxHead == 1.98 and P.maxHead == 1.98 and D.minButt == -1.02
		and P.minButt == -1.02 and D.recline == 18, "10. the Roadster's seat = VehicleService's old SEATS (offsets, MaxHead 1.98, Recline 18, MinButt -1.02)")
	check(ND.HIP == BD.HIP and ND.CUSHION_Y == BD.CUSHION_Y and ND.ROOF_Y == BD.ROOF_Y and ND.RECLINE == BD.RECLINE, "10. NEW DriverPose constants = BASE's")
	-- 10.2
	local c, cp = NB.seat("Cyclone"), NB.seat("Cyclone", true)
	check(c.custom and cp.custom and c.headTop == 3.6 and cp.headTop == 3.6 and c.at == D.at and cp.at == P.at and c.hip == D.hip and cp.hip == P.hip
		and c.minButt == D.minButt and math.abs(c.maxHead - 1.75) < 1e-9 and c.recline == 18 and c.elbow == V3(0, -1, 0) and cp.elbow == nil
		and c.minScale == NB.Seat.MinScale and NB.Seat.MinScale == 0.6,
		string.format("10. Cyclone seat: custom, headTop %s (HeadTop attribute %.4f), the Roadster's place, recline %s, driver's elbow %s, passenger's %s, floor x%s",
			tostring(c.headTop), c.maxHead, tostring(c.recline), tostring(c.elbow), tostring(cp.elbow), tostring(c.minScale)))
	-- 10.3 (Visuals.lua / VisualsV2.lua CABIN_BOX; DriverPoseController CABIN_VIEW is larger)
	local BOX = { x = 2.7, y0 = 0.9, y1 = 4.2, z0 = -3.7, z1 = 4.2 }
	for id in NB.Rows do
		for _, pas in { false, true } do
			local s = NB.seat(id, pas)
			local top = s.headTop or s.roof
			local inside = math.abs(s.hip.X) < BOX.x and s.hip.Y > BOX.y0 and top < BOX.y1 and s.hip.Z > BOX.z0 and s.hip.Z < BOX.z1
			check(inside, string.format("10. %s %s seat: hips %s and head cap %.2f inside the camera's cabin box", id, if pas then "passenger" else "driver", tostring(s.hip), top))
		end
	end
	-- 10.4
	local Players = game:GetService("Players")
	local function rig()
		local r = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		for _, d in r:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			end
		end
		r.Parent = N.cars
		return r
	end
	local function draw(r, rootCF, pose)
		local js = {}
		for _, d in r:GetDescendants() do
			if d:IsA("Motor6D") and d.Part0 and d.Part1 then
				js[#js + 1] = { d.Part0, d.C0, d.Part1, d.C1, d.Name }
			elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
				js[#js + 1] = { d.Attachment0.Parent, d.Attachment0.CFrame, d.Attachment1.Parent, d.Attachment1.CFrame, d.Name }
			end
		end
		local at = { [r.HumanoidRootPart] = rootCF }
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
	local function headTop(r, frame)
		local h, top = r.Head, -math.huge
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					top = math.max(top, frame:PointToObjectSpace(h.CFrame:PointToWorldSpace(Vector3.new(sx, sy, sz) * h.Size / 2)).Y)
				end
			end
		end
		return top
	end
	local eq = Config.lookAttributes({})
	eq.Body = "Cyclone"
	local v = N.Visuals.createRoadster(N.cars, eq, Config)
	local carF = v.PrimaryPart.CFrame
	local frame = N.Visuals.yoke(v)
	for _, pas in { false, true } do
		local s = NB.seat("Cyclone", pas)
		local r = rig()
		draw(r, CFrame.new(0, 900, 0), nil) -- stood on its joints
		local m = ND.measure(r)
		local k = ND.fitScale(m, s)
		r:ScaleTo(k)
		local rootCF = carF * ND.rootIn(m, k, s)
		draw(r, rootCF, ND.pose(false, s.recline, pas))
		local top = headTop(r, carF)
		check(math.abs(top - s.headTop) < 0.003, string.format("10. Cyclone %s: the default R15 at x%.4f, its head's box top %.4f = headTop %.2f (drawn by its joints)",
			if pas then "passenger" else "driver", k, top, s.headTop))
		if s.elbow then
			local arm = frame and ND.armRig(r, s.recline, carF, frame, s.elbow)
			if arm then
				draw(r, rootCF, ND.armPose(arm, 0))
			end
			local worst = 0
			for _, side in { "Left", "Right" } do
				local g = r[side .. "Hand"]:FindFirstChild(side .. "GripAttachment")
				local grip = carF * frame * V3(if side == "Right" then 0.43 else -0.43, -0.01, 0)
				worst = math.max(worst, (g.WorldPosition - grip).Magnitude)
			end
			check(arm ~= nil and worst < 0.15, string.format("10. Cyclone driver: the hands on the built car's yoke with the seat's elbow, the farther %.3f from its grip (the arms all but straight)", worst))
			-- the arms run forward to the yoke and never out toward the door (left arm: no -X): the upper arm's middle to the forearm's
			local sh = r.LeftUpperArm.Position
			local el = r.LeftLowerArm.Position
			local d = carF:VectorToObjectSpace(el - sh)
			check(d.Z < 0 and d.X > -0.05, string.format("10. Cyclone driver: the left arm runs forward, not out to the door (upper arm to forearm (%.2f, %.2f, %.2f), car axes)", d.X, d.Y, d.Z))
		end
		r:Destroy()
	end
	v:Destroy()
	-- the Roadster's seat: BASE and NEW put the same body in the same place, the same size
	for _, pas in { false, true } do
		local r = rig()
		draw(r, CFrame.new(0, 900, 0), nil)
		local mb, mn = BD.measure(r), ND.measure(r)
		local kb, kn = BD.fitScale(mb), ND.fitScale(mn, NB.seat("Roadster", pas))
		local rb, rn = BD.rootIn(mb, kb), ND.rootIn(mn, kn, NB.seat("Roadster", pas))
		check(kb == kn and rb == rn, string.format("10. the Roadster's %s seat: BASE / NEW DriverPose fit x%.4f / x%.4f, the same root frame", if pas then "passenger" else "driver", kb, kn))
		r:Destroy()
	end
end
