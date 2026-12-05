-- Run G: build Nightfall and Solara (and a Devlo for comparison) with the STAGED Shared modules in a temp tree (ServerStorage._FC_G, destroyed
-- at the end; F1's kit_build_check pattern) and check: built by KitCar, parts, tyres (Solara: 4 Roadster wheels on y = 0, knuckles, spin;
-- Nightfall: none), every weld holds, lamps (lens parts + their lights), paint on the Paint parts, setInteriorView, nozzles / BOOST anchors,
-- the underglow kit. Returns the text and, last, Solara's wheel parts' boxes in the root frame (for handover\scratch_G\wheel_gap.py).
assert(game.PlaceId == 0 and game.Name == "carsmodels.rbxl", "wrong place")
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/future-cars/stage/src/"
local out, fails = {}, 0
local function check(ok, msg)
	if not ok then fails += 1 end
	out[#out + 1] = (if ok then "ok   " else "FAIL ") .. msg
end
local SS = game:GetService("ServerStorage")
local old = SS:FindFirstChild("_FC_G")
if old then old:Destroy() end
local root = Instance.new("Folder")
root.Name = "_FC_G"
root.Parent = SS
local boxes = {}
local ok, err = pcall(function()
	local shared = game.ReplicatedStorage.Shared:Clone()
	shared.Parent = root
	for _, n in { "Visuals", "KitCar", "BodyKits", "CarFeelConfig", "Config", "CosmeticTiers" } do
		shared[n].Source = HS:GetAsync(BASE .. "Shared/" .. n .. ".lua?t=" .. os.clock(), true)
	end
	local Visuals = require(shared.Visuals)
	local Config = require(shared.Config)
	local BodyKits = require(shared.BodyKits)
	local KitCar = require(shared.KitCar)
	local CosmeticTiers = require(shared.CosmeticTiers)
	local Rig = require(shared.AChassis.Tune).Rig
	local cars = Instance.new("Folder")
	cars.Parent = root
	local paintRow
	for _, p in Config.Cosmetics.Paint do
		if p.color and not p.galaxy and not p.default then paintRow = p break end
	end
	for _, body in { "Nightfall", "Solara" } do
		local row = BodyKits.get(body)
		check(Config.findCosmetic("Body", body) ~= nil, body .. " has a Config.Cosmetics.Body row")
		local v = Visuals.createRoadster(cars, { Body = body, Paint = paintRow.id }, Config)
		check(v:GetAttribute("BodyMode") == "Kit" and v:GetAttribute("Body") == body, body .. " built by KitCar")
		local names, parts, meshes, worstWeld, low = {}, 0, 0, 0, math.huge
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				names[d.Name] = (names[d.Name] or 0) + 1
				if d:IsA("MeshPart") then meshes += 1 end
				if d.Name == "Tyre" then low = math.min(low, d.Position.Y - d.Size.Y / 2) end
				if d ~= v.PrimaryPart and (d.Anchored or d.CanCollide or d.CanTouch or d.CanQuery) then
					check(false, body .. " " .. d.Name .. " anchored / collides / touches / queried")
				end
			end
			if d:IsA("Weld") and d.Part0 and d.Part1 then
				local want = d.Part0.CFrame * d.C0 * d.C1:Inverse()
				local e = (want.Position - d.Part1.Position).Magnitude + (want.LookVector - d.Part1.CFrame.LookVector).Magnitude
				worstWeld = math.max(worstWeld, e)
			end
			if d:IsA("LuaSourceContainer") then check(false, body .. " has a script " .. d:GetFullName()) end
		end
		out[#out + 1] = string.format("info %s: %d parts (%d MeshParts), WheelMode %s, size attr %s x %s x %s", body, parts, meshes,
			tostring(v:GetAttribute("WheelMode")), tostring(v:GetAttribute("Width")), tostring(v:GetAttribute("Height")), tostring(v:GetAttribute("Length")))
		check(worstWeld < 1e-3, string.format("%s every weld holds (worst %.2e)", body, worstWeld))
		if row.hover then
			check(names.Tyre == nil and names.WheelKnuckle == nil, body .. " no tyres, no knuckles (hover)")
		else
			check(names.Tyre == 4 and names.RimEdge == 4 and names.RimDisc == 4 and names.StarSpoke == 4 and names.HubCap == 4 and names.WheelKnuckle == 4,
				string.format("%s Roadster wheel parts: Tyre %s RimEdge %s RimDisc %s StarSpoke %s HubCap %s knuckles %s", body, tostring(names.Tyre),
				tostring(names.RimEdge), tostring(names.RimDisc), tostring(names.StarSpoke), tostring(names.HubCap), tostring(names.WheelKnuckle)))
			check(math.abs(low) < 0.002, string.format("%s tyres' lowest point y = %.4f", body, low))
			for _, d in v:GetDescendants() do
				if d.Name == "WheelKnuckle" then
					local p = d:FindFirstChildOfClass("Weld").C0.Position
					local match
					for _, w in row.wheels do if (w.at - p).Magnitude < 1e-3 then match = w end end
					check(match ~= nil and math.abs(d:GetAttribute("SpinScale") - Rig.WheelRadius / match.radius) < 1e-9 and d:GetAttribute("ArchMax") == row.arch,
						string.format("%s knuckle at (%.3f, %.3f, %.3f) SpinScale %.4f ArchMax %s", body, p.X, p.Y, p.Z, d:GetAttribute("SpinScale") or -1, tostring(d:GetAttribute("ArchMax"))))
				end
			end
			-- spin: one step at 60 studs/s for 1/60 s turns each tyre weld by 1 / radius, the right way (the Roadster's: -X angle forward)
			KitCar.animate(v, 1 / 60, { speed = 60, steer = 0 })
			local t
			for _, d in v:GetDescendants() do if d.Name == "Tyre" then t = d:FindFirstChildOfClass("Weld") break end end
			local ang = select(1, t.C0:ToEulerAnglesXYZ())
			check(math.abs(-ang - 1 / row.wheels[1].radius) < 1e-4, string.format("%s spin per stud rolled %.4f rad = 1 / r %.4f", body, -ang, 1 / row.wheels[1].radius))
			KitCar.animate(v, 0, { speed = 0, steer = 0 })
			-- the wheel parts' boxes, in the root's frame, at rest (for the gap test)
			local rootCF = v.PrimaryPart.CFrame
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") and (d.Name == "Tyre" or d.Name == "RimEdge" or d.Name == "RimDisc" or d.Name == "StarSpoke" or d.Name == "HubCap") then
					local cf = rootCF:ToObjectSpace(d.CFrame)
					local rx, ry, rz = cf:ToEulerAnglesXYZ()
					boxes[#boxes + 1] = string.format("%s %s %.4f %.4f %.4f %.4f %.4f %.4f %.3f %.3f %.3f %s", d.Name, d.ClassName, cf.X, cf.Y, cf.Z,
						d.Size.X, d.Size.Y, d.Size.Z, math.deg(rx), math.deg(ry), math.deg(rz), if d:IsA("Part") then d.Shape.Name else "-")
				end
			end
		end
		-- lamps: the lenses lit in the lamp colours, each with its light on the root
		local head, tail, lights = 0, 0, 0
		for _, d in v:GetDescendants() do
			if d:GetAttribute("KitRole") == "HeadLamp" then head += 1 end
			if d:GetAttribute("KitRole") == "TailLamp" then tail += 1 end
			if d.Name == "LampLight" then lights += 1 end
		end
		check(head >= 1 and tail >= 1 and lights == head + tail, string.format("%s lamps: %d head, %d tail lenses, %d lights", body, head, tail, lights))
		-- paint on the Paint parts, accent colour on Accent
		local paintOk, accOk, nPaint, nAcc = true, true, 0, 0
		local want = Color3.fromRGB(paintRow.color[1], paintRow.color[2], paintRow.color[3])
		for _, d in v:GetDescendants() do
			if d:GetAttribute("KitRole") == "Paint" then
				nPaint += 1
				if (Vector3.new(d.Color.R, d.Color.G, d.Color.B) - Vector3.new(want.R, want.G, want.B)).Magnitude > 0.01 then paintOk = false end
			elseif d:GetAttribute("KitRole") == "Accent" then
				nAcc += 1
				if d.Color ~= Color3.fromRGB(row.accent[1], row.accent[2], row.accent[3]) or d.Material ~= Enum.Material.Neon then accOk = false end
			end
		end
		check(nPaint >= 1 and paintOk, string.format("%s paint %s on %d Paint parts", body, paintRow.id, nPaint))
		check(nAcc >= 1 and accOk, string.format("%s accent (%d, %d, %d) Neon on %d Accent parts", body, row.accent[1], row.accent[2], row.accent[3], nAcc))
		-- glass hidden in first person, back after
		local glass, n = {}, 0
		for _, d in v:GetDescendants() do if d:IsA("BasePart") and d.Material == Enum.Material.Glass then glass[d] = d.Transparency n += 1 end end
		Visuals.setInteriorView(v, true)
		local hid = true
		for p in glass do if p.Transparency ~= 1 then hid = false end end
		Visuals.setInteriorView(v, false)
		local back = true
		for p, tr in glass do if p.Transparency ~= tr then back = false end end
		local tr0
		for _, t0 in glass do tr0 = t0 end
		check(n >= 1 and hid and back, string.format("%s setInteriorView: %d glass parts (Transparency %s) hidden %s, back %s", body, n, tostring(tr0), tostring(hid), tostring(back)))
		-- FLY nozzles (4, looking down) and BOOST anchors (Exhaust<i> / Thruster<i>)
		local noz = Visuals.nozzleOffsets(v)
		local downOk = #noz == 4
		for i, cf in noz do if (cf.LookVector - Vector3.new(0, -1, 0)).Magnitude > 1e-6 or (cf.Position - row.jets[i]).Magnitude > 1e-6 then downOk = false end end
		local anchors = 0
		for _, d in v.PrimaryPart:GetChildren() do if d:IsA("Attachment") and (string.match(d.Name, "^Exhaust%d") or string.match(d.Name, "^Thruster%d")) then anchors += 1 end end
		check(downOk and anchors == 2 * #row.thrusters, string.format("%s %d FLY nozzles down at the row's jets, %d BOOST anchors", body, #noz, anchors))
		-- the no-ops a kit car answers (CarVisualController / DriverPose / camera call them on any body)
		local okNo, eNo = pcall(function()
			Visuals.setPlate(v, "X")
			Visuals.setFlight(v, true)
			Visuals.animateJets(v, 0.016, {})
			Visuals.setDoors(v, true)
			Visuals.setWing(v, "None")
			Visuals.animate(v, 1 / 60, { speed = 30, steer = 0.5 })
			Visuals.applyCustomization(v, { Body = body }, Config)
			assert(Visuals.yoke(v) == nil)
		end)
		check(okNo, body .. " Visuals' per-frame / customise calls run on it" .. (if okNo then "" else ": " .. tostring(eNo)))
		local kit = CosmeticTiers.kitFor(body)
		check(kit ~= CosmeticTiers.Kit and kit.outline.halfX == row.glow.halfX, string.format("%s underglow kit from its row (lap %.2f)", body, kit.lap))
		v:Destroy()
	end
end)
root:Destroy()
if not ok then out[#out + 1] = "ERROR " .. tostring(err) end
return string.format("%d failed\n", fails) .. table.concat(out, "\n") .. "\nBOXES\n" .. table.concat(boxes, "\n")
