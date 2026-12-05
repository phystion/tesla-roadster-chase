-- neon_rider_check.lua: Run E (the Neon Rider bike) checked by code in the LOCAL COPY's edit DataModel (carsmodels.rbxl, PlaceId 0).
-- The STAGED scripts from disk (relay), their baselines beside them (pushed\src where the copy holds a changed file, else pre\src).
-- Temp tree ServerStorage._FC_E: a clone of ReplicatedStorage.Shared with the staged modules' Source set (fresh ModuleScripts: no cached
-- require), test rigs, built cars; destroyed before the call returns. Returns a report; "FAIL" lines are failures.
--   return loadstring(source)()(part)   part = "template" | "build" | "rider" | "stats"
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/"
local STAGED_SHARED = { "BodyKits", "Config", "ProgressConfig", "DriverPose" } -- the Shared modules this run changed

local function get(path)
	return (HttpService:GetAsync(BASE .. path .. "?t=" .. tostring(os.clock()), true):gsub("\r", ""))
end

return function(part)
	assert(game.PlaceId == 0 and game.Name == "carsmodels.rbxl", "local copy only")
	local out, pass, fail = {}, 0, 0
	local function check(name, ok, detail)
		if ok then
			pass += 1
		else
			fail += 1
		end
		table.insert(out, (if ok then "ok   " else "FAIL ") .. name .. (if detail ~= nil then " :: " .. tostring(detail) else ""))
	end
	local function note(s)
		table.insert(out, "     " .. s)
	end
	local holder = Instance.new("Folder")
	holder.Name = "_FC_E"
	holder.Parent = game:GetService("ServerStorage")
	local function sharedTree()
		local t = game:GetService("ReplicatedStorage").Shared:Clone()
		for _, n in STAGED_SHARED do
			t[n].Source = get("stage/src/Shared/" .. n .. ".lua")
		end
		t.Parent = holder
		return t
	end
	local function countParts(m)
		local n = 0
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then n += 1 end
		end
		return n
	end
	-- the lowest point of a part's box
	local function lowY(p)
		local cf, h = p.CFrame, p.Size / 2
		return cf.Y - (math.abs(cf.XVector.Y) * h.X + math.abs(cf.YVector.Y) * h.Y + math.abs(cf.ZVector.Y) * h.Z)
	end

	local ok, err = pcall(function()
		if part == "template" then
			------------------------------------------------------------------ compile + the template in the place
			for _, p in { "stage/src/Shared/BodyKits.lua", "stage/src/Shared/Config.lua", "stage/src/Shared/ProgressConfig.lua", "stage/src/Shared/DriverPose.lua",
				"stage/src/Client/Controllers/DriverPoseController.lua", "stage/src/Server/Services/ChaseService.lua", "tools/bike_intake.lua", "tools/kit_template.lua",
				"rows/NeonRider.intake.lua", "rows/NeonRider.lua" } do
				local f, e = loadstring(get(p), p)
				check("compiles " .. p, f ~= nil, e)
			end
			local t = game:GetService("ReplicatedStorage").RoadsterAssets.Bodies:FindFirstChild("NeonRider")
			check("template RoadsterAssets.Bodies.NeonRider", t ~= nil)
			local KEEP = { Model = true, Part = true, MeshPart = true, WedgePart = true, CornerWedgePart = true, UnionOperation = true, SpecialMesh = true,
				CylinderMesh = true, BlockMesh = true, Decal = true, Texture = true, SurfaceAppearance = true, Weld = true }
			local classes, bad, scripts, parts, welds, wrongWeld, anchored, touchy, tags = {}, {}, 0, 0, 0, 0, 0, 0, 0
			local roles, wheels = {}, {}
			for _, d in t:GetDescendants() do
				classes[d.ClassName] = (classes[d.ClassName] or 0) + 1
				if not KEEP[d.ClassName] then table.insert(bad, d.ClassName) end
				if d:IsA("LuaSourceContainer") then scripts += 1 end
				tags += #d:GetTags()
				if d:IsA("Weld") then
					welds += 1
					if d.Part1 ~= d.Parent then wrongWeld += 1 end
				end
				if d:IsA("BasePart") then
					parts += 1
					if d.Anchored then anchored += 1 end
					if d.CanCollide or d.CanTouch or d.CanQuery then touchy += 1 end
					local r = d:GetAttribute("KitRole")
					if r then roles[r] = (roles[r] or 0) + 1 end
					if d:GetAttribute("KitWheel") then wheels[d:GetAttribute("KitWheel")] = d end
				end
			end
			check("template: only whitelisted classes", #bad == 0, table.concat(bad, ","))
			check("template: 0 scripts, 0 tags", scripts == 0 and tags == 0, scripts .. " / " .. tags)
			check("template: 28 parts, 27 welds each a child of its Part1", parts == 28 and welds == 27 and wrongWeld == 0, parts .. " / " .. welds .. " / " .. wrongWeld)
			check("template: only the root anchored, nothing collides / touches / queries", anchored == 1 and t.PrimaryPart.Anchored and touchy == 0, anchored .. " / " .. touchy)
			check("template: roles Paint 17, Accent 5", roles.Paint == 17 and roles.Accent == 5, HttpService:JSONEncode(roles))
			check("template: wheels FL + RL hubs named Tyre", wheels.FL and wheels.RL and wheels.FL.Name == "Tyre" and wheels.RL.Name == "Tyre" and not wheels.FR and not wheels.RR)
			local box, size = t:GetBoundingBox()
			note(string.format("template bounds centre (%.3f, %.3f, %.3f) size (%.3f, %.3f, %.3f) (the root's 0.4 cube reaches y -0.2)", box.X, box.Y, box.Z, size.X, size.Y, size.Z))
			note("template classes " .. HttpService:JSONEncode(classes))
			for _, d in t:GetDescendants() do
				if d:GetAttribute("KitRole") == "Paint" then
					local tex = d:FindFirstChildWhichIsA("SpecialMesh")
					check("Paint part shows its Color: " .. d:GetFullName(), not d:FindFirstChildWhichIsA("SurfaceAppearance") and not d:FindFirstChildWhichIsA("Texture")
						and not d:FindFirstChildWhichIsA("Decal") and (tex == nil or tex.TextureId == ""))
				end
			end
		elseif part == "build" then
			------------------------------------------------------------------ the bike and the six bodies built from the staged scripts
			local Shared = sharedTree()
			local Visuals = require(Shared.Visuals)
			local KitCar = require(Shared.KitCar)
			local Config = require(Shared.Config)
			local BK = require(Shared.BodyKits)
			local Rig = require(Shared.AChassis.Tune).Rig
			for body, want in { Roadster = 181, V2 = 138, Devlo = 20, Cyclone = 18, Solo = 20, Orbit = 19 } do
				local m = Visuals.createRoadster(holder, { Body = body }, Config)
				check(body .. " builds with " .. want .. " parts", countParts(m) == want, countParts(m))
				m:Destroy()
			end
			local row = BK.Rows.NeonRider
			local m = Visuals.createRoadster(holder, { Body = "NeonRider" }, Config)
			check("NeonRider owned by KitCar", KitCar.owns(m))
			check("attrs Body / BodyMode / WheelMode", m:GetAttribute("Body") == "NeonRider" and m:GetAttribute("BodyMode") == "Kit" and m:GetAttribute("WheelMode") == "Mesh")
			check("attrs Width / Height / Length = row size", m:GetAttribute("Width") == row.size.X and m:GetAttribute("Height") == row.size.Y and m:GetAttribute("Length") == row.size.Z)
			check("PrimaryPart ChassisRoot", m.PrimaryPart and m.PrimaryPart.Name == "ChassisRoot")
			local anchored, touchy, scripts = {}, 0, 0
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					if d.Anchored then table.insert(anchored, d.Name) end
					if d.CanCollide or d.CanTouch or d.CanQuery then touchy += 1 end
				elseif d:IsA("LuaSourceContainer") then
					scripts += 1
				end
			end
			check("only the root anchored", #anchored == 1 and anchored[1] == "ChassisRoot", table.concat(anchored, ","))
			check("nothing collides / touches / queries, 0 scripts", touchy == 0 and scripts == 0, touchy .. " / " .. scripts)
			note(string.format("NeonRider: %d parts, %d instances", countParts(m), #m:GetDescendants()))
			-- the wheels as CarVisualController pairs them (:610-624): corner from the knuckle weld's C0, its Tyre by the tyre weld's Part0
			local tyreOf = {}
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "Tyre" then
					local w = d:FindFirstChildOfClass("Weld")
					if w and w.Part0 then tyreOf[w.Part0] = d end
				end
			end
			local knuckles = {}
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "WheelKnuckle" then table.insert(knuckles, d) end
			end
			check("2 knuckles", #knuckles == 2, #knuckles)
			for _, k in knuckles do
				local kw = k:FindFirstChildOfClass("Weld")
				local p = kw.C0.Position
				local name = (if p.Z < 0 then "F" else "R") .. (if p.X < 0 then "L" else "R")
				local tyre = tyreOf[k]
				local off = k:GetAttribute("WheelOffset")
				local side = if p.X > 0 then 1 else -1 -- (the flip CarVisualController reads: p.X > 0)
				local phys = Vector3.new(side * Rig.WheelX, Rig.WheelRadius, if p.Z < 0 then Rig.FrontZ else Rig.RearZ)
				local drawn = phys + off
				check(name .. ": knuckle weld Part0 root, a Tyre welded to it", kw.Part0 == m.PrimaryPart and tyre ~= nil)
				check(name .. ": the left physics wheel (x < 0, no flip)", string.sub(name, 2, 2) == "L" and p.X < 0)
				note(string.format("%s knuckle at (%.3f, %.3f, %.3f), WheelOffset (%.3f, %.3f, %.3f) -> drawn axle at rest (%.3f, %.3f, %.3f), SpinScale %.4f, ArchMax %s",
					name, p.X, p.Y, p.Z, off.X, off.Y, off.Z, drawn.X, drawn.Y, drawn.Z, k:GetAttribute("SpinScale"), tostring(k:GetAttribute("ArchMax"))))
				check(name .. ": drawn axle on the centre line, on the knuckle", math.abs(drawn.X) <= 0.011 and (drawn - p).Magnitude < 1e-3, string.format("x %.4f", drawn.X))
				-- the wheel's pieces: the Tyre and every part welded to it; their lowest point
				local low = lowY(tyre)
				local pieces = 1
				for _, d in m:GetDescendants() do
					local w = d:IsA("BasePart") and d:FindFirstChildOfClass("Weld")
					if w and w.Part0 == tyre then
						pieces += 1
						low = math.min(low, lowY(d))
					end
				end
				check(string.format("%s: %d pieces turn with the Tyre, lowest point y %.4f (within 0.03 of 0)", name, pieces, low), pieces == 4 and math.abs(low) <= 0.03)
				local r = BK.Rows.NeonRider.wheels[if name == "FL" then 1 else 2].radius
				check(name .. ": SpinScale = physics radius / its radius", math.abs(k:GetAttribute("SpinScale") - Rig.WheelRadius / r) < 1e-6)
				note(string.format("%s in game at 60 studs/s: physics %.3f rad/s x SpinScale = %.3f rad/s, 60 / r = %.3f", name, 60 / Rig.WheelRadius,
					60 / Rig.WheelRadius * k:GetAttribute("SpinScale"), 60 / r))
			end
			-- paint: two paints, exactly the Paint parts change
			local paints = {}
			for _, it in Config.Cosmetics.Paint do
				if not it.galaxy and #paints < 2 and it.color then table.insert(paints, it.id) end
			end
			local function colours()
				local c = {}
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then c[d] = d.Color end
				end
				return c
			end
			Visuals.applyCustomization(m, { Body = "NeonRider", Paint = paints[1] }, Config)
			local a = colours()
			Visuals.applyCustomization(m, { Body = "NeonRider", Paint = paints[2] }, Config)
			local b = colours()
			local changed, wrong = 0, 0
			for d, c in a do
				local isPaint = d:GetAttribute("KitRole") == "Paint"
				if c ~= b[d] then
					changed += 1
				end
				if (c ~= b[d]) ~= isPaint then
					wrong += 1
				end
			end
			check(string.format("paints %s -> %s: %d parts change, all and only the Paint parts", paints[1], paints[2], changed), changed == 17 and wrong == 0, wrong)
			local acc, accOk = 0, true
			for d in a do
				if d:GetAttribute("KitRole") == "Accent" then
					acc += 1
					accOk = accOk and d.Color == Color3.fromRGB(table.unpack(row.accent)) and d.Material == Enum.Material.Neon
				end
			end
			check(string.format("%d glow parts: accent (%d, %d, %d), Neon", acc, row.accent[1], row.accent[2], row.accent[3]), acc == 5 and accOk)
			-- displays: 1 s at 60 studs/s, full steer
			local kw, tw = {}, {}
			for _, k in knuckles do
				kw[k] = { w = k:FindFirstChildOfClass("Weld"), base = k:FindFirstChildOfClass("Weld").C0 }
				tw[k] = tyreOf[k]:FindFirstChildOfClass("Weld")
			end
			local turned, last = {}, {}
			for k in kw do
				turned[k], last[k] = 0, select(1, tw[k].C0:ToEulerAnglesXYZ())
			end
			for _ = 1, 60 do
				Visuals.animate(m, 1 / 60, { speed = 60, steer = 1 })
				for k in kw do
					local x = select(1, tw[k].C0:ToEulerAnglesXYZ())
					turned[k] += math.abs((x - last[k] + math.pi) % (2 * math.pi) - math.pi)
					last[k] = x
				end
			end
			for k, w in kw do
				local front = w.base.Position.Z < 0
				local r = BK.Rows.NeonRider.wheels[if front then 1 else 2].radius
				local steer = math.deg(select(2, (w.base:Inverse() * w.w.C0):ToEulerAnglesYXZ()))
				check(string.format("%s: turned %.3f rad in 1 s at 60 studs/s (60 / r = %.3f)", if front then "front" else "rear", turned[k], 60 / r), math.abs(turned[k] / (60 / r) - 1) <= 0.02)
				check(string.format("%s: steer %.2f deg", if front then "front" else "rear", steer), if front then math.abs(steer) > 10 else math.abs(steer) < 1e-3)
			end
			local noz = Visuals.nozzleOffsets(m)
			local down = true
			for _, cf in noz do
				down = down and cf.LookVector:FuzzyEq(Vector3.new(0, -1, 0), 1e-4)
			end
			check("nozzleOffsets: 4, looking down", #noz == 4 and down, #noz)
			check("Thruster1 / Exhaust1 on the root", m.PrimaryPart:FindFirstChild("Thruster1") ~= nil and m.PrimaryPart:FindFirstChild("Exhaust1") ~= nil)
			m:Destroy()
		elseif part == "rider" then
			------------------------------------------------------------------ the rider: DriverPose + DriverPoseController, old vs new
			local BK = loadstring(get("stage/src/Shared/BodyKits.lua"))()
			local DP = loadstring(get("stage/src/Shared/DriverPose.lua"))()
			local DP0 = loadstring(get("pre/src/Shared/DriverPose.lua"))()
			local srcNew = get("stage/src/Client/Controllers/DriverPoseController.lua")
			local srcOld = get("pre/src/Client/Controllers/DriverPoseController.lua")
			local R = BK.Rows.NeonRider.rider
			-- the seated pose itself unchanged
			local same = true
			for _, r6 in { false, true } do
				for _, rr in { 0, 18 } do
					for _, p in { false, true } do
						local a, b = DP.pose(r6, rr, p), DP0.pose(r6, rr, p)
						for k, v in b do
							if a[k] ~= v then same = false end
						end
						for k in a do
							if b[k] == nil then same = false end
						end
					end
				end
			end
			check("DriverPose.pose identical to before (R15 / R6, recline 0 / 18, driver / passenger)", same)

			local function joints(m)
				local list = {}
				for _, d in m:GetDescendants() do
					if d:IsA("Motor6D") and d.Part0 and d.Part1 then
						table.insert(list, { j = d, p0 = d.Part0, p1 = d.Part1, c0 = d.C0, c1 = d.C1 })
					elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
						table.insert(list, { j = d, p0 = d.Attachment0.Parent, p1 = d.Attachment1.Parent, c0 = d.Attachment0.CFrame, c1 = d.Attachment1.CFrame })
					end
				end
				return list
			end
			-- every part's CFrame from the root through the joints' Transforms (written to the parts too)
			local function fk(m, rootCF)
				local cf = { [m.HumanoidRootPart] = rootCF }
				local js = joints(m)
				local moved = true
				while moved do
					moved = false
					for _, j in js do
						if cf[j.p0] and not cf[j.p1] then
							cf[j.p1] = cf[j.p0] * j.c0 * j.j.Transform * j.c1:Inverse()
							moved = true
						end
					end
				end
				for p, c in cf do
					p.CFrame = c
				end
				return cf
			end
			local function jointAt(m, cf, name)
				for _, j in joints(m) do
					if j.j.Name == name then return (cf[j.p0] * j.c0).Position end
				end
			end
			local function makeRig(kind, scale)
				local m = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), kind)
				if scale and scale ~= 1 then m:ScaleTo(scale) end
				m.Parent = holder
				return m
			end

			local GROUND = CFrame.new(40, 12, -25) * CFrame.Angles(0.05, math.rad(37), -0.03) -- the car's ground frame
			local RIDE = 1.85
			local cars = Instance.new("Folder")
			cars.Name = "Cars"
			cars.Parent = holder
			local car = Instance.new("Model")
			car.Name = "Car_1"
			local chassis = Instance.new("Part")
			chassis.Name = "Chassis"
			chassis.CFrame = GROUND * CFrame.new(0, RIDE, 0)
			chassis.Parent = car
			car.PrimaryPart = chassis
			car:SetAttribute("RideHeight", RIDE)
			local seats = {}
			for _, n in { "DriverSeat", "PassengerSeat" } do
				local s = Instance.new("Seat")
				s.Name = n
				s:SetAttribute("Recline", DP.RECLINE)
				s.Parent = car
				seats[n] = s
			end
			car.Parent = cars
			local visual = Instance.new("Model")
			local vroot = Instance.new("Part")
			vroot.CFrame = GROUND
			vroot.Parent = visual
			visual.PrimaryPart = vroot
			visual.Parent = holder
			local yokeCF = CFrame.new(-1.3, 2.6, -0.36)
			local cam = { CFrame = GROUND * CFrame.new(0, 5, 14) }
			local me = { Character = nil, attrs = { ClientMode = "Driving" } }
			function me:GetAttribute(k)
				return self.attrs[k]
			end
			local camMode = "Third"
			local stubs = {
				DriveController = { state = function() return { camera = camMode } end },
				CarVisualController = { visualOf = function(c) return if c == car then visual else nil end },
				-- a Roadster's yoke; a kit body (KitCar.yoke) has none
				Visuals = { yoke = function(v)
					if v == visual and BK.get(car:GetAttribute("Body")).module ~= "KitCar" then return yokeCF, 0 end
					return nil, 0
				end },
				BodyKits = BK,
			}
			local function loadController(source, driverPose)
				local stepFn, visFn
				local fakeShared = { WaitForChild = function(_, n) return n end }
				local env = setmetatable({
					game = { GetService = function(_, n)
						if n == "Players" then
							return { LocalPlayer = me }
						elseif n == "RunService" then
							return { PreSimulation = { Connect = function(_, f) stepFn = f end }, BindToRenderStep = function(_, _, _, f) visFn = f end }
						elseif n == "ReplicatedStorage" then
							return { WaitForChild = function() return fakeShared end }
						end
						return game:GetService(n)
					end },
					workspace = { FindFirstChild = function(_, n) return if n == "Cars" then cars else nil end, CurrentCamera = cam },
					script = { Parent = fakeShared },
					require = function(x)
						if x == "DriverPose" then return driverPose end
						return stubs[x] or error("no stub " .. tostring(x))
					end,
				}, { __index = getfenv(1) })
				local f = assert(loadstring(source))
				setfenv(f, env)
				local mod = f()
				mod:Start()
				return { mod, stepFn, visFn }
			end
			local NEW = loadController(srcNew, DP)
			local OLD = loadController(srcOld, DP0)
			local function seat(char, s)
				for _, x in seats do
					local w = x:FindFirstChild("SeatWeld")
					if w and w.Part1 and w.Part1.Parent == char then w:Destroy() end
				end
				if s then
					local w = Instance.new("Weld")
					w.Name = "SeatWeld"
					w.Part0 = s
					w.Part1 = char.HumanoidRootPart
					w.Parent = s
				end
			end
			local function snapshot(chars)
				local t = {}
				for _, ch in chars do
					for _, d in ch:GetDescendants() do
						if d:IsA("BasePart") or d:IsA("Decal") then
							t[ch.Name .. "/" .. d:GetFullName()] = d.LocalTransparencyModifier
						elseif d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
							t[ch.Name .. "/" .. d:GetFullName() .. "#T"] = d.Transform
						end
					end
				end
				return t
			end
			local function reset(chars)
				for _, ch in chars do
					for _, d in ch:GetDescendants() do
						if d:IsA("BasePart") or d:IsA("Decal") then
							d.LocalTransparencyModifier = 0
						elseif d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
							d.Transform = CFrame.identity
						end
					end
				end
			end
			local function run(ctrl, frames)
				for _ = 1, frames or 2 do
					ctrl[2]()
					ctrl[3]()
				end
			end
			-- shown parts (LocalTransparencyModifier 0) of a rig
			local function shown(ch)
				local n, all = 0, 0
				for _, d in ch:GetDescendants() do
					if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
						all += 1
						n += if d.LocalTransparencyModifier == 0 then 1 else 0
					end
				end
				return n, all
			end
			-- the root where the seat holds it (the menu's seated root, as fp_arms_check), measured once per rig while it stands upright
			-- (DriverPose.measure reads the head's live place)
			local seated = {}
			local function seatRoot(ch, shift)
				seated[ch] = seated[ch] or DP.rootIn(DP.measure(ch))
				return GROUND * CFrame.new(shift or Vector3.zero) * seated[ch]
			end

			for _, kind in { Enum.HumanoidRigType.R15, Enum.HumanoidRigType.R6 } do
				local mine = makeRig(kind)
				mine.Name = "Me"
				local other = makeRig(Enum.HumanoidRigType.R15)
				other.Name = "Other"
				local r6 = mine:FindFirstChild("Torso") ~= nil
				local tag = if r6 then "R6" else "R15"
				local chars = { mine, other }
				fk(mine, seatRoot(mine))
				fk(other, seatRoot(other))
				me.Character = mine
				-- car bodies: old and new controllers write exactly the same in the same scenes
				for _, body in { "Roadster", "Devlo" } do
					seat(mine, nil)
					seat(other, nil)
					run(OLD, 1)
					run(NEW, 1)
					car:SetAttribute("Body", body)
					local scenes = {
						{ "me driving, third person", function()
							seat(mine, seats.DriverSeat)
							camMode, me.attrs.ClientMode = "Third", "Driving"
							cam.CFrame = GROUND * CFrame.new(0, 5, 14)
						end },
						{ "me driving, first person", function()
							camMode = "First"
							cam.CFrame = GROUND * CFrame.new(BK.eye(body))
						end },
						{ "me passenger, first person", function()
							seat(mine, seats.PassengerSeat)
							seat(other, seats.DriverSeat)
							cam.CFrame = GROUND * CFrame.new(BK.eye(body, true))
						end },
						{ "other driver from outside", function()
							seat(mine, nil)
							me.attrs.ClientMode = "OnFoot"
							cam.CFrame = GROUND * CFrame.new(0, 5, 14)
						end },
						{ "other driver from inside the cabin", function()
							cam.CFrame = GROUND * CFrame.new(1.3, 3.45, 1.05)
						end },
					}
					for _, sc in scenes do
						sc[2]()
						reset(chars)
						run(OLD)
						local a = snapshot(chars)
						reset(chars)
						run(NEW, 3)
						local b = snapshot(chars)
						local diffs, first = 0, nil
						for k, v in a do
							if b[k] ~= v then
								diffs += 1
								first = first or k
							end
						end
						check(string.format("%s %s, %s: new = old", tag, body, sc[1]), diffs == 0, if first then diffs .. " first " .. first else nil)
					end
				end

				-- the bike
				seat(mine, nil)
				seat(other, nil)
				me.attrs.ClientMode = "Driving"
				run(NEW, 1)
				car:SetAttribute("Body", "NeonRider")
				reset(chars)
				camMode = "Third"
				cam.CFrame = GROUND * CFrame.new(0, 5, 14)
				seat(mine, seats.DriverSeat)
				local rootCF = seatRoot(mine)
				fk(mine, rootCF)
				run(NEW, 2)
				local n, all = shown(mine)
				if r6 then
					check("R6 on the bike: hidden as in a car (no rider pose)", n == 0, n .. " / " .. all)
				else
					check(string.format("R15 me on the bike, third person: shown (%d / %d parts)", n, all), n == all)
					for _, shift in { Vector3.zero, Vector3.new(0.3, -0.2, 0.25) } do
						for _, scale in { 0.82, 1, 1.15 } do
							local rig = mine
							if scale ~= 1 then
								seat(mine, nil)
								run(NEW, 1)
								rig = makeRig(Enum.HumanoidRigType.R15, scale)
								rig.Name = "Me"
								me.Character = rig
								seat(rig, seats.DriverSeat)
							end
							fk(rig, seatRoot(rig, shift))
							task.wait(0.55) -- (the pose is re-read from the root every 0.5 s)
							run(NEW, 2)
							local cf = fk(rig, seatRoot(rig, shift))
							local function car_(p)
								return GROUND:PointToObjectSpace(p)
							end
							local hip = car_((jointAt(rig, cf, "RightHip") + jointAt(rig, cf, "LeftHip")) / 2)
							local lean = math.deg(math.acos(math.clamp(GROUND:VectorToObjectSpace(cf[rig.UpperTorso].UpVector).Y, -1, 1)))
							local fwd = GROUND:VectorToObjectSpace(cf[rig.UpperTorso].UpVector).Z < 0
							local lbl = string.format("x%.2f root %s", scale, if shift == Vector3.zero then "at the seat" else "moved (0.3, -0.2, 0.25)")
							check(string.format("%s: hip (%.3f, %.3f, %.3f), %.3f from the row's", lbl, hip.X, hip.Y, hip.Z, (hip - R.hip).Magnitude), (hip - R.hip).Magnitude <= 0.1)
							check(string.format("%s: torso leans %.2f deg forward (row %d)", lbl, lean, R.lean), fwd and math.abs(lean - R.lean) <= 0.5)
							local head = cf[rig.Head]
							check(string.format("%s: head level (up . y = %.4f), head at (%.2f, %.2f, %.2f)", lbl, GROUND:VectorToObjectSpace(head.UpVector).Y,
								car_(head.Position).X, car_(head.Position).Y, car_(head.Position).Z), GROUND:VectorToObjectSpace(head.UpVector).Y > 0.999)
							for _, side in { "Right", "Left" } do
								local mir = Vector3.new(if side == "Right" then 1 else -1, 1, 1)
								local hand = rig[side .. "Hand"]
								local g = car_((cf[hand] * hand[side .. "GripAttachment"].CFrame).Position)
								local ankle = car_(jointAt(rig, cf, side .. "Ankle"))
								local foot = GROUND:ToObjectSpace(cf[rig[side .. "Foot"]])
								check(string.format("%s %s hand %.3f from its grip", lbl, side, (g - R.grip * mir).Magnitude), (g - R.grip * mir).Magnitude <= 0.15)
								check(string.format("%s %s ankle %.3f from its peg, foot level (%.4f)", lbl, side, (ankle - R.foot * mir).Magnitude, foot.UpVector.Y),
									(ankle - R.foot * mir).Magnitude <= 0.25 and foot.UpVector.Y > 0.999)
							end
							if rig ~= mine then
								seat(rig, nil)
								run(NEW, 1)
								rig:Destroy()
								me.Character = mine
								seat(mine, seats.DriverSeat)
							end
						end
					end
				end
				-- first person on the bike: my body hidden (the plain eye; no first-person arms on a kit body)
				fk(mine, seatRoot(mine))
				camMode = "First"
				cam.CFrame = GROUND * CFrame.new(BK.eye("NeonRider"))
				run(NEW, 2)
				check(tag .. " me on the bike, first person: hidden", (shown(mine)) == 0, (shown(mine)))
				-- another rider on the bike seen from outside, me its passenger: the rider shows, the passenger never
				camMode = "Third"
				seat(mine, nil)
				run(NEW, 1)
				seat(mine, seats.PassengerSeat)
				seat(other, seats.DriverSeat)
				fk(other, seatRoot(other))
				run(NEW, 2)
				local no = shown(other)
				check(tag .. " me passenger on the bike: hidden; the other rider shown", (shown(mine)) == 0 and no > 0, (shown(mine)) .. " / " .. no)
				cam.CFrame = GROUND * CFrame.new(1.3, 3.45, 1.05) -- inside the car's old cabin box
				run(NEW, 2)
				check(tag .. " passenger still hidden with the camera in the cabin box", (shown(mine)) == 0, (shown(mine)))
				-- the body becomes a car again while seated (next check, 0.5 s): the root joint back, hidden again
				seat(mine, nil)
				me.attrs.ClientMode = "OnFoot"
				cam.CFrame = GROUND * CFrame.new(0, 5, 14)
				run(NEW, 2)
				check(tag .. " other rider seen from outside: shown", (shown(other)) > 0)
				car:SetAttribute("Body", "Roadster")
				task.wait(0.55)
				run(NEW, 2)
				local root = other:FindFirstChild("Root", true)
				check(tag .. " body swap to the Roadster: root joint back, rider hidden again", root.Transform == CFrame.identity and (shown(other)) == 0)
				-- leaving the bike: the root joint back
				car:SetAttribute("Body", "NeonRider")
				task.wait(0.55)
				run(NEW, 2)
				check(tag .. " back on the bike: rider pose again", root.Transform ~= CFrame.identity)
				seat(other, nil)
				run(NEW, 1)
				check(tag .. " out of the seat: root joint back, shown", root.Transform == CFrame.identity and (shown(other)) > 0)
				run(OLD, 1)
				mine:Destroy()
				other:Destroy()
			end
		elseif part == "stats" then
			------------------------------------------------------------------ Config.stats and the chase ease, old vs new
			local Shared = sharedTree()
			local old = Instance.new("ModuleScript")
			old.Name = "ConfigOld"
			old.Source = get("pushed/src/Shared/Config.lua")
			old.Parent = Shared
			local C1, C0 = require(Shared.Config), require(old)
			local PC = require(Shared.ProgressConfig)
			local max = {}
			for id, prices in C1.UpgradePrices do
				max[id] = #prices
			end
			local function deq(a, b)
				for k, v in a do
					if b[k] ~= v then return false, k end
				end
				for k in b do
					if a[k] == nil then return false, k end
				end
				return true
			end
			for _, body in C0.Cosmetics.Body do
				for _, lv in { { "stock", {}, "Stock" }, { "maxed", max, "Aurora" } } do
					local a, b = C0.stats(lv[2], { Body = body.id, Engine = lv[3] }), C1.stats(lv[2], { Body = body.id, Engine = lv[3] })
					local same, k = deq(a, b)
					check(string.format("Config.stats %s %s (%s) equal before and after", body.id, lv[1], lv[3]), same, k)
				end
			end
			for _, lv in { { "stock", {}, "Stock" }, { "maxed", max, "Aurora" } } do
				local s = C1.stats(lv[2], { Body = "NeonRider", Engine = lv[3] })
				local r = C1.stats(lv[2], { Body = "Roadster", Engine = lv[3] })
				local v = C1.stats(lv[2], { Body = "V2", Engine = lv[3] })
				note(string.format("%s %s: NeonRider top %.1f accel %.1f grip %.2f traction %d | Roadster %.1f / %.1f | V2 %.1f / %.1f", lv[1], lv[3], s.topSpeed, s.accel,
					s.grip, s.traction, r.topSpeed, r.accel, v.topSpeed, v.accel))
			end
			local bike = C1.findCosmetic("Body", "NeonRider")
			check("NeonRider row: pass NeonRider, ownedOnly, no cost / crate / robux", bike.pass == "NeonRider" and C1.ownedOnly(bike) and not bike.cost and not bike.crate and not bike.robux)
			check("pass row: id 0, 1250, hidden, in PassOrder; passKey(0) = nil", PC.Passes.NeonRider.id == 0 and PC.Passes.NeonRider.robux == 1250 and PC.Passes.NeonRider.hidden
				and table.find(PC.PassOrder, "NeonRider") ~= nil and PC.passKey(0) == nil)
			check("passItems(NeonRider) = the bike only", #PC.passItems("NeonRider", C1) == 1 and PC.passItems("NeonRider", C1)[1].item.id == "NeonRider")

			-- the real ChaseService (pre and staged) on fakes: startChase, then escalate; the ease it publishes (ChaseEase)
			local srcs = { old = get("pre/src/Server/Services/ChaseService.lua"), new = get("stage/src/Server/Services/ChaseService.lua") }
			local NetStub = { fire = function() end, on = function() end }
			local function loadChase(src, profile)
				local DS = { get = function() return profile end, push = function() end }
				local CS = { bodyOf = function() return { Position = Vector3.new(0, 0, 0) } end }
				local fakeParent = { FindFirstChild = function(_, n)
					return if n == "DataService" or n == "CharacterService" then n else nil
				end }
				local rs = { WaitForChild = function(_, n) return if n == "Shared" then Shared else nil end }
				local env = setmetatable({
					game = { GetService = function(_, n)
						if n == "ReplicatedStorage" then return rs end
						return game:GetService(n)
					end },
					script = { Parent = fakeParent },
					require = function(x)
						if x == "DataService" then return DS end
						if x == "CharacterService" then return CS end
						if typeof(x) == "Instance" and x.Name == "Net" then return NetStub end
						if typeof(x) == "Instance" and x.Name == "SafeZone" then return { stopsPolice = function() return false end } end
						return require(x)
					end,
				}, { __index = getfenv(1) })
				local f = assert(loadstring(src))
				setfenv(f, env)
				return f()
			end
			local function fakePlayer()
				local attrs = {}
				return { Parent = holder, Name = "P", UserId = 1, GetAttribute = function(_, k) return attrs[k] end, SetAttribute = function(_, k, v) attrs[k] = v end }, attrs
			end
			for _, body in { "Roadster", "V2", "NeonRider" } do
				for _, lv in { { "stock", { Speed = 0, Handling = 0, Boost = 0 }, "Stock" }, { "maxed", max, "Aurora" } } do
					local got = {}
					for which, src in srcs do
						local profile = { levels = lv[2], equipped = { Body = body, Engine = lv[3] }, chases = 3, settings = {}, tutorial = { done = true } }
						local CSvc = loadChase(src, profile)
						local p, attrs = fakePlayer()
						local started = CSvc:startChase(p, "Normal")
						local e1 = attrs.ChaseEase or 0
						local raised = CSvc:escalate(p, "Hard")
						got[which] = { started, e1, raised, attrs.ChaseEase or 0 }
					end
					local o, n = got.old, got.new
					note(string.format("%s %s: started %s/%s, NORMAL ease old %.4f new %.4f, raised %s/%s, HARD ease old %.4f new %.4f", body, lv[1], tostring(o[1]), tostring(n[1]),
						o[2], n[2], tostring(o[3]), tostring(n[3]), o[4], n[4]))
					if body == "NeonRider" then
						check(string.format("NeonRider %s: ease = before + 0.04 (NORMAL and after escalate to HARD)", lv[1]), n[1] and math.abs(n[2] - o[2] - 0.04) < 1e-9 and math.abs(n[4] - o[4] - 0.04) < 1e-9)
					else
						check(string.format("%s %s: ease equal before and after (NORMAL, HARD)", body, lv[1]), n[1] and o[1] and n[2] == o[2] and n[4] == o[4])
					end
				end
			end
		end
	end)
	if not ok then
		fail += 1
		table.insert(out, "FAIL error :: " .. tostring(err))
	end
	holder:Destroy()
	table.insert(out, 1, string.format("neon_rider_check %s: %d passed, %d failed", tostring(part), pass, fail))
	return table.concat(out, "\n")
end
