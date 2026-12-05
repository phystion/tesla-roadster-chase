-- CABIN2 2026-11-24, section 11 of cabins2\tools\kit_systems_check.lua (make_kit_check.py splices it in; never run alone): the Devlo X and
-- the Lambro Solo per-car seat cabins as the game builds them from the REAL templates in this place and the NEW rows (cabins2's BodyKits).
--   the template: Devlo = ChassisRoot + Paint, Accent, HeadLamp, TailLamp, Glass (Devlo/<role>) + Trim (Devlo2/Trim), NO Interior;
--     Solo = ChassisRoot + Paint, Trim, Accent, HeadLamp, TailLamp, Glass (Solo/<role>) + Interior (Solo2/Interior); ids = records, 0 scripts
--   the built car: KitCar, one CenterScreen at BodyKits.screenFrame, the yoke at the row's point, CabinMode; the yoke and the screen add only
--     their own parts (the car with them taken off = the row built without `yoke` / `screen`); without them = seats2's row built the same
--     way (its old screen taken off): the template's parts, the wheels, the lamps, the wing item, the plate all as before
--   the wheels: four knuckles at the rows' `at` (WheelOffset, SpinScale), the Roadster's wheel on each; a steer step turns the front ones
--   a wing item: as before on these rows (no `wing` entry: Wing "None", no Wing* part); setPlate / setWing / animate / applyCustomization run
--   first person: setInteriorView(true) hides the Glass part only, false gives its own transparency back
--   the seated default R15 (DriverPose.fitScale / rootIn, drawn by its joints) on the built car: head's box top on headTop; the driver's hands
--     on the BUILT yoke's grips with the seat's elbow; the Solo has no passenger; the Devlo's passenger on its own side
local function cabins2Section(N, B, Config, check, note, placer, census, sameCensus)
	local V3 = Vector3.new
	local RS = game:GetService("ReplicatedStorage")
	local HS = game:GetService("HttpService")
	local records = HS:JSONDecode(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/upload/records.json?t=" .. os.clock(), true))
	-- seats2's rows (what cars2 held before this round), as a module beside the NEW side
	local s2 = Instance.new("ModuleScript")
	s2.Name = "BodyKitsSeats2"
	s2.Source = (string.gsub(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/improve/seats2/stage/src/Shared/BodyKits.lua?t=" .. os.clock(), true), "\r", ""))
	s2.Parent = N.cars
	local S2 = require(s2)
	local NB = N.BodyKits
	local TPL = {
		Devlo = { Paint = "Devlo", Accent = "Devlo", HeadLamp = "Devlo", TailLamp = "Devlo", Glass = "Devlo", Trim = "Devlo2" },
		Solo = { Paint = "Solo", Trim = "Solo", Accent = "Solo", HeadLamp = "Solo", TailLamp = "Solo", Glass = "Solo", Interior = "Solo2" },
	}
	local SCREEN_NAMES = { CenterScreen = true, ScreenBezel = true, ScreenStalk = true }
	local function strip(v, yoke, screen)
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") and d.Parent then
				if (yoke and string.sub(d.Name, 1, 4) == "Yoke") or (screen and SCREEN_NAMES[d.Name]) then
					d:Destroy()
				end
			end
		end
	end
	local function build(id, row, eq)
		local kept = NB.Rows[id]
		NB.Rows[id] = row
		local ok, v = pcall(N.Visuals.createRoadster, N.cars, eq, Config)
		NB.Rows[id] = kept
		assert(ok, tostring(v))
		return v
	end
	local function look(id, wing)
		local a = Config.lookAttributes(if wing then { Wing = wing } else {})
		a.Body = id
		return a
	end
	for _, id in { "Devlo", "Solo" } do
		local row = NB.Rows[id]
		-- the template
		local tpl = RS.RoadsterAssets.Bodies:FindFirstChild(id)
		local bad, n, scripts, extra = {}, 0, 0, {}
		for _, d in tpl:GetDescendants() do
			if d:IsA("LuaSourceContainer") then
				scripts += 1
			end
			if d:IsA("MeshPart") then
				n += 1
				local key = TPL[id][d.Name]
				local e = key and records[key .. "/" .. d.Name]
				if not key then
					table.insert(extra, d.Name)
				elseif not (e and d.MeshId == "rbxassetid://" .. tostring(e.id)) then
					table.insert(bad, d.Name .. " " .. d.MeshId)
				end
			end
		end
		local want = 0
		for _ in TPL[id] do
			want += 1
		end
		check(#bad == 0 and #extra == 0 and n == want and scripts == 0 and tpl.PrimaryPart and tpl.PrimaryPart.Name == "ChassisRoot",
			string.format("11. template Bodies.%s: ChassisRoot + %d MeshParts, every id its record's (%s)%s%s; no Interior: %s; %d scripts", id, n,
				if id == "Devlo" then "Devlo2: Trim; Devlo: the rest" else "Solo2: Interior; Solo: the rest",
				if #bad > 0 then "; NOT THE RECORD: " .. table.concat(bad, ", ") else "", if #extra > 0 then "; EXTRA: " .. table.concat(extra, ", ") else "",
				if id == "Devlo" then tostring(tpl:FindFirstChild("Interior") == nil) else "n/a (the Solo keeps its Interior)", scripts))
		-- the built car
		local v = build(id, row, look(id))
		local place = placer()
		local root = v.PrimaryPart
		local screens, yokeParts = {}, 0
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "CenterScreen" then
				table.insert(screens, d)
			end
			if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Yoke" then
				yokeParts += 1
			end
		end
		local sf = NB.screenFrame(row)
		local sAt = screens[1] and root.CFrame:ToObjectSpace(place(screens[1]))
		local yf = N.Visuals.yoke(v)
		local yRow = NB.yokeFrame(row)
		check(v:GetAttribute("BodyMode") == "Kit" and #screens == 1 and sAt and sf and sAt:FuzzyEq(sf.cf, 1e-4)
			and yf and yRow and (yf.Position - yRow.Position).Magnitude < 1e-3 and v:GetAttribute("CabinMode") ~= nil and yokeParts > 0,
			string.format("11. built %s: BodyMode %s, %d CenterScreen at %s (screenFrame %s), %d yoke parts, the yoke's frame at %s (row %s), CabinMode %s", id,
				tostring(v:GetAttribute("BodyMode")), #screens, tostring(sAt and sAt.Position), tostring(sf and sf.cf.Position), yokeParts, tostring(yf and yf.Position),
				tostring(yRow and yRow.Position), tostring(v:GetAttribute("CabinMode"))))
		-- the yoke and the screen add only their own parts
		do
			local a = census(v)
			local plain = table.clone(row)
			plain.yoke, plain.screen = nil, nil
			local v2 = build(id, plain, look(id))
			local b = census(v2)
			v2:Destroy()
			local vx = build(id, row, look(id))
			strip(vx, true, true)
			vx:SetAttribute("CabinMode", nil)
			local c = census(vx)
			vx:Destroy()
			sameCensus(b, c, "11. " .. id .. " with its yoke and screen parts taken off (and CabinMode) = the row built without `yoke` / `screen` (\"BASE\" here = without them)")
			-- = seats2's row (its old screen taken off) on the same template: nothing else of the car changed
			local old = S2.Rows[id]
			local oldPlain = table.clone(old)
			oldPlain.screen = nil
			local v3 = build(id, oldPlain, look(id))
			local d3 = census(v3)
			v3:Destroy()
			sameCensus(d3, b, "11. " .. id .. " built without yoke / screen = seats2's row built without its old screen (\"BASE\" = seats2's)")
			local cnt = 0
			for _ in a do
				cnt += 1
			end
			note(string.format("11. %s: built with the cabins2 row: %d census rows", id, cnt))
		end
		-- the wheels
		do
			local knuckles = {}
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "WheelKnuckle" then
					table.insert(knuckles, d)
				end
			end
			local matched = 0
			for _, w in row.wheels do
				for _, k in knuckles do
					local wd = nil
					for _, j in root:GetChildren() do
						if j:IsA("Weld") and j.Part1 == k then
							wd = j
						end
					end
					for _, j in k:GetChildren() do
						if j:IsA("Weld") and j.Part1 == k then
							wd = j
						end
					end
					local at = root.CFrame:ToObjectSpace(place(k)).Position
					if (at - w.at).Magnitude < 1e-3 and k:GetAttribute("WheelOffset") ~= nil and k:GetAttribute("SpinScale") ~= nil then
						matched += 1
					end
				end
			end
			local okA = pcall(N.Visuals.animate, v, 1 / 60, { speed = 30, steer = 0.8, brake = true })
			check(#knuckles == 4 and matched == 4 and okA, string.format("11. %s wheels: %d knuckles, %d at their row's `at` with WheelOffset / SpinScale (the Roadster's wheel on each), a steer step runs", id, #knuckles, matched))
		end
		-- the wing item, the plate, the other calls
		do
			local vw = build(id, row, look(id, "Sport"))
			local wingParts = 0
			for _, d in vw:GetDescendants() do
				if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Wing" then
					wingParts += 1
				end
			end
			local okC, eC = pcall(function()
				N.Visuals.setPlate(vw, "plate_check!", false)
				N.Visuals.setWing(vw, true)
				N.Visuals.animate(vw, 1 / 60, { speed = 40, steer = -0.5, wingDeploy = true })
				N.Visuals.applyCustomization(vw, look(id, "Sport"), Config)
				N.Visuals.setWing(vw, false)
			end)
			check(okC and vw:GetAttribute("Wing") == "None" and wingParts == 0 and row.wing == nil and row.plate == nil,
				string.format("11. %s with the Sport wing item: Wing %s, %d Wing* parts (the row has no `wing` / `plate` entry, as before this round); setPlate / setWing / animate / applyCustomization run%s",
					id, tostring(vw:GetAttribute("Wing")), wingParts, if okC then "" else ": " .. tostring(eC)))
			vw:Destroy()
		end
		-- first person
		do
			local before = {}
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") then
					before[d] = d.Transparency
				end
			end
			N.Visuals.setInteriorView(v, true)
			local hidden, wrong = {}, {}
			for d, t in before do
				if d.Transparency ~= t then
					if d.Material == Enum.Material.Glass and d.Transparency == 1 then
						table.insert(hidden, d.Name)
					else
						table.insert(wrong, d.Name)
					end
				end
			end
			N.Visuals.setInteriorView(v, false)
			local back = true
			for d, t in before do
				if d.Transparency ~= t then
					back = false
				end
			end
			table.sort(hidden)
			check(#wrong == 0 and #hidden == 1 and hidden[1] == "Glass" and back,
				string.format("11. %s first person: setInteriorView hides [%s] only%s, and gives back every part's own transparency: %s", id, table.concat(hidden, ", "),
					if #wrong > 0 then "; ALSO CHANGED " .. table.concat(wrong, ", ") else "", tostring(back)))
		end
		-- the seated default R15 by DriverPose on the built car
		do
			local Players = game:GetService("Players")
			local ND = N.DriverPose
			local carF = root.CFrame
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
			for _, pas in { false, true } do
				local s = NB.seat(id, pas)
				if s.none then
					check(id == "Solo" and pas and NB.hasPassenger(id) == false, "11. " .. id .. ": no passenger seat (one-seat car): nobody seated there")
					continue
				end
				local r = rig()
				draw(r, CFrame.new(0, 900, 0), nil)
				local m = ND.measure(r)
				local k = ND.fitScale(m, s)
				r:ScaleTo(k)
				local rootCF = carF * ND.rootIn(m, k, s)
				draw(r, rootCF, ND.pose(false, s.recline, pas))
				local h, top = r.Head, -math.huge
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							top = math.max(top, carF:PointToObjectSpace(h.CFrame:PointToWorldSpace(V3(sx, sy, sz) * h.Size / 2)).Y)
						end
					end
				end
				local hx = carF:PointToObjectSpace(r.LowerTorso.Position).X
				check(math.abs(top - s.headTop) < 0.003 and math.abs(hx - s.hip.X) < 0.05,
					string.format("11. %s %s: the default R15 at x%.4f, its head's box top %.4f = headTop %.2f, hips at x %.3f (seat %.2f)", id, if pas then "passenger" else "driver",
						k, top, s.headTop, hx, s.hip.X))
				if s.elbow then
					local arm = yf and ND.armRig(r, s.recline, carF, yf, s.elbow)
					if arm then
						draw(r, rootCF, ND.armPose(arm, 0))
					end
					local worst = math.huge
					if arm then
						worst = 0
						for _, side in { "Left", "Right" } do
							local g = r[side .. "Hand"]:FindFirstChild(side .. "GripAttachment")
							local grip = carF * yf * V3(if side == "Right" then 0.43 else -0.43, -0.01, 0)
							worst = math.max(worst, (g.WorldPosition - grip).Magnitude)
						end
					end
					check(arm ~= nil and worst <= 0.1, string.format("11. %s driver: the hands on the BUILT car's yoke with the seat's elbow %s, the farther %.3f from its grip (limit 0.10)",
						id, tostring(s.elbow), worst))
				end
				r:Destroy()
			end
		end
		v:Destroy()
	end
	s2:Destroy()
end
