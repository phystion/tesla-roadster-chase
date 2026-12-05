-- kit_systems_check.lua (improve\BRIEF_Systems.md, "Checks"): the template cars take part in the Roadster's systems (the deck wing,
-- the yoke, the licence plate) through Visuals' own code, and nothing changes for the Roadster, the V2 or a row without the new fields.
-- LOCAL COPY ONLY, edit mode (the command bar or an MCP run). Writes nothing that stays: two copies of ReplicatedStorage.Shared go into
-- ServerStorage._KitSys (destroyed at the end); every car is built there, detached (never in Workspace), and nothing is played.
--   BASE = the game's files as on disk  (src/Shared/Visuals.lua, KitCar.lua, BodyKits.lua)
--   NEW  = the staged files              (KitCar, BodyKits: [UPDATE TREES/future-cars/improve/systems2/stage/src/Shared/...; Visuals:
--                                         improve/systems/stage/src/Shared/Visuals.lua, which systems2 does not change)
-- both from the project's file server (http://127.0.0.1:58761/, as build\tools\push_files.lua); every other Shared module is the place's.
-- (systems2, 2026-11-23: section 7 added for the hover cars' flat wheels; user: "remember each car even floating ones need to have the
-- same tieres". The real CosmeticFxController from src is loaded beside the NEW Shared for its RIMS part.)
-- Checks:
--   1. The Roadster and the V2: BASE and NEW build the same instance tree (class, name, parent, sizes, CFrames, colours, materials,
--      welds, guis, attributes), for the plain look, a shop wing, the Admin wing; after setPlate (two names), a steer step, the wing
--      posed in / out. (The VIP plate is tried on the test row only: its shine starts a Heartbeat loop that stays for the Studio session.)
--   2. Every existing kit row (none carries the new fields): BASE and NEW build the same tree (plain look and a wing item).
--   3. A test row = a wheeled kit row + `wing` (flat, the Roadster's span), `yoke` (the Roadster's point) and `plate`: every shop WING
--      item gives the Roadster's wing placed on the mount exactly as the Roadster's stands on its deck (each Wing* part's frame in the
--      mount's frame = the Roadster's in its deck frame, out and in), the Wing attribute, the accent colour, the blade shown / hidden;
--      the Admin wing the same way; the yoke at the row's point (= the Roadster's yoke relative to its frame), Visuals.yoke returns its
--      frame, setYokeShake turns the drawn yoke by the shake (the logical turn unchanged), full lock = DriverPose.YOKE.max; the plate at
--      its frame, the owner's name, the VIP plate; CabinMode set; Interior parts Detail.
--   4. A second test row: a tilted deck normal and a narrower span: the stowed wing square to the normal, its span = the row's width.
--   5. The same kit row without the fields and every Wing item: no Wing* part, attribute Wing "None".
--   6. Every hover row (and a hover test row with the new fields): no wheel parts, and every function the controllers call runs.
--   7. Flat wheels: a hover test row with four `flat` wheels (two tilted) builds; each wheel has the Roadster wheel's parts and names
--      (the same counts as the Roadster's four), its centre at its `at`, its tyre 2 x radius across, its axle vertical within its tilt
--      and its outer face down; no part is named "WheelKnuckle" (CarVisualController pairs only that name), the row stays `hover`
--      (TireFx), steering never moves a flat wheel, hoverSpin turns each tyre about its axle (0 = never written); every shop RIMS item
--      paints its rim parts exactly as on the Roadster (the real CosmeticFxController.applyTo), the glowing rims put as many lit plates
--      on it as on the Roadster, each under its wheel; WheelMode as the Roadster's; hover rows without `wheels` are in section 2.
assert(game.PlaceId == 0, "local copy only: never run this in the live game's place")
local HS = game:GetService("HttpService")
local SS = game:GetService("ServerStorage")
local RS = game:GetService("ReplicatedStorage")
local BASE_URL = "http://127.0.0.1:58761/"
local SYS = "%5BUPDATE%20TREES/future-cars/improve/systems/stage/src/Shared/"
local SYS2 = "%5BUPDATE%20TREES/future-cars/improve/systems2/stage/src/Shared/"
local PATHS = {
	base = { Visuals = "src/Shared/", KitCar = "src/Shared/", BodyKits = "src/Shared/" },
	new = { Visuals = SYS, KitCar = SYS2, BodyKits = SYS2 },
}
-- (round 6, 2026-11-23: the rows the place holds may be a later stage's: _G.KIT_SYS_NEW_BODYKITS = the folder path (URL form, under the
-- project root, ending in "/") of the BodyKits.lua to check as NEW; nil = systems2's. Round 6 runs it with round6's, where Orbit and
-- Nightfall are the real remodelled cars and the preview rows OrbitNew / NightfallNew are gone.)
if type(_G.KIT_SYS_NEW_BODYKITS) == "string" then
	PATHS.new.BodyKits = _G.KIT_SYS_NEW_BODYKITS
end
local FILES = { "Visuals", "KitCar", "BodyKits" }

local out, fails, passes = {}, 0, 0
local function check(ok, msg)
	if ok then
		passes += 1
	else
		fails += 1
	end
	out[#out + 1] = (if ok then "ok   " else "FAIL ") .. msg
end
local function note(msg)
	out[#out + 1] = "     " .. msg
end
local function get(path)
	return (string.gsub(HS:GetAsync(BASE_URL .. path .. "?t=" .. tostring(os.clock()), true), "\r", ""))
end

-- a part's place from its weld chain (a detached model doesn't solve its welds; ItemVisual's bake does the same)
local function placer()
	local placed = {}
	local function place(p)
		local cf = placed[p]
		if cf then
			return cf
		end
		local w = p:FindFirstChildOfClass("Weld")
		if w and w.Part1 == p and w.Part0 and w.Part0 ~= p then
			cf = place(w.Part0) * w.C0 * w.C1:Inverse()
		else
			cf = p.CFrame
		end
		placed[p] = cf
		return cf
	end
	return place
end

local function cfText(c)
	local p = c.Position
	local x, y, z = c:ToEulerAnglesXYZ()
	return string.format("%.3f,%.3f,%.3f|%.4f,%.4f,%.4f", p.X, p.Y, p.Z, x, y, z)
end
local function v3Text(v)
	return string.format("%.3f,%.3f,%.3f", v.X, v.Y, v.Z)
end

-- one line per descendant, in tree order
local function census(m)
	local rows = {}
	local place = placer()
	for _, d in m:GetDescendants() do
		local s = d.ClassName .. " " .. d.Name .. " < " .. (if d.Parent then d.Parent.Name else "-")
		if d:IsA("BasePart") then
			s ..= " size " .. v3Text(d.Size) .. " at " .. cfText(place(d)) .. " col " .. d.Color:ToHex() .. " t " .. string.format("%.3f", d.Transparency)
				.. " " .. d.Material.Name .. " " .. d.MaterialVariant .. string.format(" r %.3f", d.Reflectance)
		elseif d:IsA("JointInstance") then
			s ..= " C0 " .. cfText(d.C0) .. " C1 " .. cfText(d.C1) .. " p0 " .. (if d.Part0 then d.Part0.Name else "nil")
		elseif d:IsA("SurfaceGui") then
			s ..= " face " .. d.Face.Name .. " on " .. tostring(d.Enabled)
		elseif d:IsA("TextLabel") then
			s ..= " text " .. d.Text .. " vis " .. tostring(d.Visible)
		elseif d:IsA("GuiObject") then
			s ..= " vis " .. tostring(d.Visible)
		elseif d:IsA("Attachment") then
			s ..= " at " .. cfText(d.CFrame)
		elseif d:IsA("Light") then
			s ..= " on " .. tostring(d.Enabled)
		end
		local keys = {}
		for k in d:GetAttributes() do
			keys[#keys + 1] = k
		end
		table.sort(keys)
		for _, k in keys do
			s ..= " @" .. k .. "=" .. tostring(d:GetAttribute(k))
		end
		rows[#rows + 1] = s
	end
	local keys = {}
	for k in m:GetAttributes() do
		keys[#keys + 1] = k
	end
	table.sort(keys)
	for _, k in keys do
		rows[#rows + 1] = "model @" .. k .. "=" .. tostring(m:GetAttribute(k))
	end
	return rows
end
local function sameCensus(a, b, label)
	local n = math.max(#a, #b)
	for i = 1, n do
		if a[i] ~= b[i] then
			check(false, string.format("%s: BASE and NEW differ at row %d of %d / %d\n       BASE %s\n       NEW  %s", label, i, #a, #b,
				tostring(a[i]), tostring(b[i])))
			return false
		end
	end
	check(true, string.format("%s: BASE = NEW, %d rows", label, #a))
	return true
end

local work = SS:FindFirstChild("_KitSys")
if work then
	work:Destroy()
end
work = Instance.new("Folder")
work.Name = "_KitSys"
work.Parent = SS

local ok, err = pcall(function()
	-- the two sides
	local side = {}
	for _, key in { "base", "new" } do
		local f = Instance.new("Folder")
		f.Name = key
		f.Parent = work
		local shared = RS.Shared:Clone()
		shared.Parent = f
		for _, n in FILES do
			local src = get(PATHS[key][n] .. n .. ".lua")
			local fn, e = loadstring(src, "=" .. key .. "/" .. n)
			check(fn ~= nil, key .. " " .. n .. ".lua compiles" .. (if fn then "" else ": " .. tostring(e)))
			shared[n].Source = src
		end
		local cars = Instance.new("Folder")
		cars.Name = "Cars"
		cars.Parent = f
		side[key] = {
			shared = shared, cars = cars,
			Visuals = require(shared.Visuals), BodyKits = require(shared.BodyKits), Config = require(shared.Config),
			DriverPose = require(shared.DriverPose),
		}
	end
	local B, N = side.base, side.new
	local Config = N.Config
	local K = N.Visuals.Kit
	check(type(K.WING) == "table" and type(K.YOKE) == "table" and type(K.REAR) == "table" and type(K.builder) == "function",
		"NEW Visuals.Kit exports the wing, yoke and plate pieces")

	-- the downloads (cabin meshes, wheel meshes) in on both sides before anything is compared
	for key, S in side do
		local w = S.Visuals.createRoadster(S.cars, Config.lookAttributes({}), Config)
		local t0 = os.clock()
		while os.clock() - t0 < 40 and not (S.Visuals.ensureCabin() and S.Visuals.ensureWheels()) do
			task.wait(0.25)
		end
		note(string.format("%s: cabin meshes %s, wheel meshes %s after %.1f s", key, tostring(S.Visuals.ensureCabin()), tostring(S.Visuals.ensureWheels()),
			os.clock() - t0))
		w:Destroy()
	end

	local wingItems = Config.Cosmetics.Wing
	local function look(body, wingId)
		local a = Config.lookAttributes(if wingId then { Wing = wingId } else {})
		a.Body = body
		return a
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 1. The Roadster and the V2: the same tree
	for _, body in { "Roadster", "V2" } do
		for _, wingId in { "None", "Sport", "AdminWing" } do
			local trees = {}
			for key, S in side do
				local v = S.Visuals.createRoadster(S.cars, look(if body == "V2" then "V2" else nil, wingId), Config)
				local rows = census(v)
				S.Visuals.setPlate(v, "plate_check!", false)
				S.Visuals.animate(v, 1 / 60, { speed = 30, steer = 0.6, brake = true, wingDeploy = true })
				for _, r in census(v) do rows[#rows + 1] = "after plate + step: " .. r end
				-- (the VIP plate only on the test row in section 3: its shine starts a Heartbeat loop per Visuals copy that lives on in edit mode)
				S.Visuals.setPlate(v, "second_name", false)
				S.Visuals.setWing(v, false)
				S.Visuals.poseWingAt(v, 0.5, true)
				for _, r in census(v) do rows[#rows + 1] = "after rename + wing: " .. r end
				S.Visuals.poseWingAt(v, nil)
				rows[#rows + 1] = "wingOn " .. tostring(S.Visuals.wingOn(v)) .. " yoke " .. tostring((S.Visuals.yoke(v)))
				trees[key] = rows
				v:Destroy()
			end
			sameCensus(trees.base, trees.new, body .. " with wing item " .. wingId)
		end
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 2. Every existing kit row (no new fields today): the same tree
	local kitRows, hoverRows, wheeled = {}, {}, nil
	-- (a row's template folder: `folder`, nil = Bodies; round 2's preview rows live in BodiesPreview)
	local assets = RS:FindFirstChild("RoadsterAssets")
	for id, row in N.BodyKits.Rows do
		if row.module == "KitCar" then
			local bodies = assets and assets:FindFirstChild(row.folder or "Bodies")
			if not (bodies and bodies:FindFirstChild(row.template)) then
				check(false, id .. ": template RoadsterAssets." .. tostring(row.folder or "Bodies") .. "." .. tostring(row.template)
					.. " is not in this place (run this where the templates are)")
				continue
			end
			local flat = false
			for _, w in row.wheels or {} do
				if w.flat then
					flat = true
				end
			end
			local fields = row.wing ~= nil or row.yoke ~= nil or row.plate ~= nil or flat or row.folder ~= nil
			if fields then
				-- (a remodel's numbers are in: BASE builds it without them, so the two trees are meant to differ)
				note(id .. " carries the new fields: left out of the BASE = NEW compare and of the test rows")
			else
				table.insert(kitRows, id)
			end
			if row.hover then
				table.insert(hoverRows, id)
			elseif not fields and row.wheels and #row.wheels == 4 and (wheeled == nil or id == "Solara") then
				wheeled = id
			end
		end
	end
	table.sort(kitRows)
	for _, id in kitRows do
		for _, wingId in { "None", "Track" } do
			local trees = {}
			for key, S in side do
				local v = S.Visuals.createRoadster(S.cars, look(id, wingId), Config)
				local rows = census(v)
				S.Visuals.setPlate(v, "plate_check", false)
				S.Visuals.animate(v, 1 / 60, { speed = 30, steer = 0.6, wingDeploy = true })
				for _, r in census(v) do rows[#rows + 1] = "after plate + step: " .. r end
				trees[key] = rows
				v:Destroy()
			end
			sameCensus(trees.base, trees.new, id .. " (no new fields) with wing item " .. wingId)
		end
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 3. A test row with the three fields: the Roadster's pieces, placed on the row's points
	assert(wheeled, "no wheeled kit row with a template in this place")
	local YOKE_AT = Vector3.new(-1.3, 2.6, -0.36) -- the Roadster's yoke hub (Visuals YOKE_CF)
	local base = N.BodyKits.Rows[wheeled]
	local sizeZ = base.size and base.size.Z or 16
	local testA = table.clone(base)
	testA.wing = { at = Vector3.new(0, 3.1, sizeZ / 2 - 1.2) }
	testA.yoke = { at = YOKE_AT }
	testA.plate = { at = Vector3.new(0, 1.9, sizeZ / 2 + 0.05) }
	N.BodyKits.Rows.__SysA = testA
	local testB = table.clone(base)
	testB.wing = { at = Vector3.new(0, 3.0, sizeZ / 2 - 1.3), normal = Vector3.new(0, 1, 0.18).Unit, width = 6.0 }
	N.BodyKits.Rows.__SysB = testB
	note("test rows on " .. wheeled .. "'s template: __SysA (flat deck, the Roadster's span, the Roadster's yoke point, a plate), __SysB (tilted deck, 6.0 span)")

	-- the Roadster's wing parts in its deck frame (from its hinge: the pivot is the blade's leading edge, thick / 2 + 0.01 over the deck)
	local W = K.WING
	-- (measured stowed: out, the hinge stands `lift` higher; the car's own pose is put back after)
	local function deckOfRoadster(v)
		N.Visuals.poseWingAt(v, 0)
		local p = placer()(v:FindFirstChild("WingHinge", true)).Position
		N.Visuals.poseWingAt(v, nil)
		return CFrame.new(p.X, p.Y - W.thick / 2 - 0.01, p.Z + W.chord / 2)
	end
	local function wingParts(v, prefix)
		local list = {}
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") and string.sub(d.Name, 1, #prefix) == prefix then
				list[#list + 1] = d
			end
		end
		return list
	end
	-- each part's frame in `frame` (and its size, transparency), in tree order
	local function rel(v, frame, prefix)
		local place, list = placer(), {}
		for _, p in wingParts(v, prefix) do
			list[#list + 1] = { name = p.Name, cf = frame:ToObjectSpace(place(p)), size = p.Size, t = p.Transparency }
		end
		return list
	end
	local function sameRel(a, b, label, sx)
		sx = sx or 1
		if #a ~= #b or #a == 0 then
			check(false, string.format("%s: %d parts on the kit, %d on the Roadster", label, #a, #b))
			return
		end
		local worst, worstName, t = 0, "", true
		for i = 1, #a do
			local A, R = a[i], b[i]
			local want = CFrame.new(R.cf.X * sx, R.cf.Y, R.cf.Z) * R.cf.Rotation
			local e = (A.cf.Position - want.Position).Magnitude + (A.cf.LookVector - want.LookVector).Magnitude + (A.cf.UpVector - want.UpVector).Magnitude
			if A.name ~= R.name then
				e = math.huge
			end
			if e > worst then
				worst, worstName = e, A.name
			end
			if A.t ~= R.t then
				t = false
			end
		end
		check(worst < 2e-3 and t, string.format("%s: %d parts, worst %.2e (%s), shown / hidden alike %s", label, #a, worst, worstName, tostring(t)))
	end

	local mountA = N.BodyKits.wingMount(testA).cf
	for _, item in wingItems do
		local vR = N.Visuals.createRoadster(N.cars, look(nil, item.id), Config)
		local vK = N.Visuals.createRoadster(N.cars, look("__SysA", item.id), Config)
		local deckR = deckOfRoadster(vR)
		local wantAttr = if item.shape == nil or item.id == "None" then "None" elseif item.shape == "Track" then "Track" else item.shape
		check(vK:GetAttribute("BodyMode") == "Kit" and vK:GetAttribute("Wing") == wantAttr and vR:GetAttribute("Wing") == wantAttr,
			string.format("__SysA wing item %s: built by KitCar, Wing attribute %s (Roadster %s, want %s)", item.id, tostring(vK:GetAttribute("Wing")),
			tostring(vR:GetAttribute("Wing")), wantAttr))
		check(N.Visuals.wingOn(vK) == N.Visuals.wingOn(vR), string.format("__SysA wing item %s: wingOn %s = the Roadster's", item.id, tostring(N.Visuals.wingOn(vK))))
		-- out (as it stands in the world), then stowed, then out again (the turntable's loop), each against the Roadster
		sameRel(rel(vK, mountA, "Wing"), rel(vR, deckR, "Wing"), "__SysA wing item " .. item.id .. ", out: every Wing* part on the mount as the Roadster's on its deck")
		N.Visuals.poseWingAt(vK, 0)
		N.Visuals.poseWingAt(vR, 0)
		sameRel(rel(vK, mountA, "Wing"), rel(vR, deckR, "Wing"), "__SysA wing item " .. item.id .. ", stowed")
		N.Visuals.poseWingAt(vK, nil)
		N.Visuals.poseWingAt(vR, nil)
		if item.shape == "Track" then
			local accent = vK:FindFirstChild("WingAccent", true)
			check(accent ~= nil and accent.Color == N.Visuals.wingAccent(item.id), "__SysA wing item " .. item.id .. ": the accent line in the finish's colour")
			local blade = vK:FindFirstChild("WingBlade", true)
			check(blade ~= nil and blade.Transparency == 0 and blade:GetAttribute("CosmeticRole") == "WingPaint",
				"__SysA wing item " .. item.id .. ": blade shown, CosmeticRole WingPaint (CosmeticFxController paints the finish)")
		elseif item.shape ~= nil and item.id ~= "None" then
			-- an event's fixed wing: its parts placed as the Roadster's, the deck wing hidden
			sameRel(rel(vK, mountA, "WingAdmin"), rel(vR, deckR, "WingAdmin"), "__SysA wing item " .. item.id .. ": the fixed wing's parts on the mount as the Roadster's")
			local blade = vK:FindFirstChild("WingBlade", true)
			check(blade ~= nil and blade.Transparency == 1, "__SysA wing item " .. item.id .. ": the deck wing hidden under the fixed wing")
		else
			local blade = vK:FindFirstChild("WingBlade", true)
			check(blade ~= nil and blade.Transparency == 1 and #wingParts(vK, "WingAdmin") == 0, "__SysA wing item None: the deck wing built and hidden, no fixed wing")
		end
		vR:Destroy()
		vK:Destroy()
	end
	-- an item change on a built car (the garage: applyCustomization again) takes the fixed wing off and the deck wing back
	do
		local vK = N.Visuals.createRoadster(N.cars, look("__SysA", "AdminWing"), Config)
		local n0 = #wingParts(vK, "WingAdmin")
		N.Visuals.applyCustomization(vK, look("__SysA", "Gold"), Config)
		local blade = vK:FindFirstChild("WingBlade", true)
		check(n0 > 0 and #wingParts(vK, "WingAdmin") == 0 and blade.Transparency == 0 and vK:GetAttribute("Wing") == "Track",
			string.format("__SysA AdminWing -> Gold on the built car: fixed wing %d -> %d parts, the deck wing back", n0, #wingParts(vK, "WingAdmin")))
		vK:Destroy()
	end

	-- the yoke
	do
		local vR = N.Visuals.createRoadster(N.cars, look(nil, "None"), Config)
		local vK = N.Visuals.createRoadster(N.cars, look("__SysA", "None"), Config)
		local frame, angle = N.Visuals.yoke(vK)
		local want = N.BodyKits.yokeFrame(testA)
		check(frame ~= nil and (frame.Position - YOKE_AT).Magnitude < 1e-6 and frame:FuzzyEq(want, 1e-6) and angle == 0,
			"__SysA Visuals.yoke returns the row's frame (" .. (if frame then cfText(frame) else "nil") .. "), turn 0")
		local fR = N.Visuals.yoke(vR)
		check(fR ~= nil and fR:FuzzyEq(frame, 1e-5), "__SysA the yoke frame at the Roadster's point = the Roadster's own yoke frame")
		local modeK, modeR = vK:GetAttribute("CabinMode"), vR:GetAttribute("CabinMode")
		check(modeK == "Mesh" or modeK == "Parts", "__SysA CabinMode " .. tostring(modeK) .. " (the Roadster's " .. tostring(modeR) .. ")")
		if modeK == modeR then
			sameRel(rel(vK, frame, "Yoke"), rel(vR, fR, "Yoke"), "__SysA every Yoke* part in the yoke frame as the Roadster's")
		else
			note("__SysA yoke mode differs from the Roadster's build (cabin meshes loaded between the builds?): part-by-part compare skipped")
		end
		local yokeParts = wingParts(vK, "Yoke")
		local detail = #yokeParts > 0
		for _, p in yokeParts do
			if p:GetAttribute("Detail") ~= true then
				detail = false
			end
		end
		check(detail, string.format("__SysA %d Yoke* parts, all Detail (hidden far away, as the Roadster's cabin)", #yokeParts))
		-- the turning piece: YokeSoft (mesh) or YokeHub (parts)
		local turning = vK:FindFirstChild("YokeSoft", true) or vK:FindFirstChild("YokeHub", true)
		local function at()
			return placer()(turning)
		end
		N.Visuals.animate(vK, 1 / 60, { speed = 0, steer = 0 })
		local c0 = at()
		check((c0.Position - YOKE_AT).Magnitude < 0.05, string.format("__SysA the yoke's %s at the row's point (off by %.3f)", turning.Name, (c0.Position - YOKE_AT).Magnitude))
		N.Visuals.setYokeShake(vK, 0.2)
		N.Visuals.animate(vK, 1 / 60, { speed = 0, steer = 0 })
		local c1 = at()
		local _, turned = (c0:Inverse() * c1):ToAxisAngle()
		local _, logical = N.Visuals.yoke(vK)
		check(math.abs(turned - 0.2) < 1e-3 and logical == 0, string.format("__SysA setYokeShake 0.2: the drawn yoke turned %.4f rad, the logical turn %s", turned, tostring(logical)))
		N.Visuals.setYokeShake(vK, 0)
		for _ = 1, 30 do
			N.Visuals.animate(vK, 1 / 60, { speed = 20, steer = 1 })
		end
		local _, lock = N.Visuals.yoke(vK)
		check(math.abs(lock + N.DriverPose.YOKE.max) < 1e-6, string.format("__SysA full right lock: the yoke's turn %.4f = -YOKE.max %.4f", lock, N.DriverPose.YOKE.max))
		check(type(N.Visuals.cameraInside(vK)) == "boolean", "__SysA cameraInside answers (" .. tostring(N.Visuals.cameraInside(vK)) .. ")")
		local interior, marked = 0, 0
		for _, d in vK:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("KitRole") == "Interior" then
				interior += 1
				if d:GetAttribute("Detail") == true then
					marked += 1
				end
			end
		end
		-- (round 2: with 0 Interior parts this proved nothing and printed "ok"; the old templates made by kit_from_meshes.lua give
		-- their Interior mesh no KitRole, so it is said plainly and the real cars are checked in round2\tools\preview_check.lua)
		if interior == 0 then
			note("__SysA Interior parts Detail: NOT TESTED here (" .. wheeled .. "'s template has no KitRole Interior part)")
		else
			check(interior == marked, string.format("__SysA Interior parts Detail: %d of %d", marked, interior))
		end
		vR:Destroy()
		vK:Destroy()
	end

	-- the plate
	do
		local vK = N.Visuals.createRoadster(N.cars, look("__SysA", "None"), Config)
		local plate = vK:FindFirstChild("LicensePlate", true)
		local want = N.BodyKits.plateFrame(testA)
		check(plate ~= nil and placer()(plate):FuzzyEq(want, 1e-4), "__SysA LicensePlate at the row's plate frame")
		N.Visuals.setPlate(vK, "plate_check!", false)
		local gui = plate and plate:FindFirstChild("PlateText")
		local label = gui and gui:FindFirstChildOfClass("TextLabel")
		check(label ~= nil and label.Text == "PLATE_CHEC", "__SysA setPlate writes the name (" .. (if label then label.Text else "nil") .. ")")
		N.Visuals.setPlate(vK, "plate_check", true)
		local badge = gui and gui:FindFirstChild("VipBadge")
		check(badge ~= nil and badge.Visible and plate.Color ~= Color3.fromRGB(196, 199, 205), "__SysA the VIP plate (badge shown, gold plate)")
		N.Visuals.setPlate(vK, "plate_check", false)
		check(badge ~= nil and not badge.Visible and plate.Color == Color3.fromRGB(196, 199, 205), "__SysA back to the plain plate")
		vK:Destroy()
		local vPlain = N.Visuals.createRoadster(N.cars, look(wheeled, "None"), Config)
		local okP = pcall(N.Visuals.setPlate, vPlain, "plate_check", true)
		check(okP and vPlain:FindFirstChild("LicensePlate", true) == nil, wheeled .. " (no plate field): no plate, setPlate a no-op")
		vPlain:Destroy()
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 4. A tilted deck and a narrower span
	do
		local mB = N.BodyKits.wingMount(testB)
		local s = mB.half / W.half
		local vR = N.Visuals.createRoadster(N.cars, look(nil, "Sport"), Config)
		local vK = N.Visuals.createRoadster(N.cars, look("__SysB", "Sport"), Config)
		local deckR = deckOfRoadster(vR)
		N.Visuals.poseWingAt(vK, 0)
		N.Visuals.poseWingAt(vR, 0)
		sameRel(rel(vK, mB.cf, "Wing"), rel(vR, deckR, "Wing"), string.format("__SysB stowed on a deck tilted %.1f deg, span x%.3f", math.deg(math.acos(testB.wing.normal.Y)), s), s)
		local flat = nil
		for _, p in wingParts(vK, "WingBlade") do
			if p.Shape == Enum.PartType.Block then
				flat = p
			end
		end
		check(flat ~= nil and math.abs(flat.Size.X - testB.wing.width) < 1e-3, string.format("__SysB the blade %.3f wide = the row's width %.3f", flat and flat.Size.X or -1, testB.wing.width))
		check(flat ~= nil and placer()(flat).UpVector:Dot(testB.wing.normal) > 0.9999, "__SysB the stowed blade lies square to the deck's normal")
		vR:Destroy()
		vK:Destroy()
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 5. No field, no wing
	for _, item in wingItems do
		local v = N.Visuals.createRoadster(N.cars, look(wheeled, item.id), Config)
		check(#wingParts(v, "Wing") == 0 and v:GetAttribute("Wing") == "None" and N.Visuals.wingOn(v) == false and N.Visuals.yoke(v) == nil,
			wheeled .. " (no wing field) wing item " .. item.id .. ": no Wing* part, Wing None, wingOn false, no yoke")
		v:Destroy()
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 6. Hover rows: no wheels, and every function the controllers call
	local WHEEL_NAMES = { WheelKnuckle = true, Tyre = true, RimEdge = true, RimDisc = true, StarSpoke = true, HubCap = true, WheelRim = true, WheelDisc = true,
		WheelHub = true }
	local hoverTest = {}
	for _, id in hoverRows do
		table.insert(hoverTest, id)
		local t = table.clone(N.BodyKits.Rows[id])
		local sz = t.size and t.size.Z or 16
		t.wing = { at = Vector3.new(0, 3.2, sz / 2 - 1.2) }
		t.yoke = { at = YOKE_AT }
		t.plate = { at = Vector3.new(0, 1.9, sz / 2 + 0.05) }
		N.BodyKits.Rows["__SysHover" .. id] = t
		table.insert(hoverTest, "__SysHover" .. id)
	end
	check(#hoverRows > 0, "hover rows found: " .. table.concat(hoverRows, ", "))
	for _, id in hoverTest do
		local v = N.Visuals.createRoadster(N.cars, look(id, "Sport"), Config)
		local wheels = 0
		for _, d in v:GetDescendants() do
			if d:IsA("BasePart") and WHEEL_NAMES[d.Name] then
				wheels += 1
			end
		end
		-- (a hover row may carry flat wheels: section 7 checks those; a row without `wheels` has none at all)
		local rowWheels = N.BodyKits.Rows[id].wheels
		local want0 = rowWheels == nil or #rowWheels == 0
		check(v:GetAttribute("BodyMode") == "Kit" and (wheels == 0 or not want0),
			string.format("%s (hover) built by KitCar with %d wheel parts%s", id, wheels, if want0 then "" else " (flat wheels: section 7)"))
		local calls = {
			{ "setPlate", function() N.Visuals.setPlate(v, "plate_check") end },
			{ "applyCustomization", function() N.Visuals.applyCustomization(v, look(id, "AdminWing"), Config) end },
			{ "setFlight", function() N.Visuals.setFlight(v, true, false); N.Visuals.setFlight(v, false) end },
			{ "setDoors", function() N.Visuals.setDoors(v, "Open", "GullWing"); N.Visuals.setDoors(v, nil) end },
			{ "setWing / wingOn / poseWingAt", function() N.Visuals.setWing(v, true, true); N.Visuals.wingOn(v); N.Visuals.poseWingAt(v, 0.5, true); N.Visuals.poseWingAt(v, nil) end },
			{ "animate", function()
				N.Visuals.animate(v, 1 / 60, { speed = 40, steer = -0.5, thrust = 1, time = os.clock(), height = 2, brake = true, reverse = false, doors = "Open", wingDeploy = true, skipWheels = false })
				N.Visuals.animate(v, 1 / 60, { speed = -5, steer = 0.5, reverse = true, skipWheels = true })
			end },
			{ "animateJets", function() N.Visuals.animateJets(v, 1 / 60, {}) end },
			{ "setInteriorView", function() N.Visuals.setInteriorView(v, true); N.Visuals.setInteriorView(v, false) end },
			{ "yoke / setYokeShake / cameraInside", function() N.Visuals.yoke(v); N.Visuals.setYokeShake(v, 0.1); N.Visuals.setYokeShake(v, 0); N.Visuals.cameraInside(v) end },
			{ "nozzleOffsets / driftGalaxy", function() assert(#N.Visuals.nozzleOffsets(v) == #(N.BodyKits.Rows[id].jets or {})); N.Visuals.driftGalaxy(v) end },
			{ "ensureMesh / ensureCabin / ensureWheels / ready / prefetch", function()
				N.Visuals.ensureMesh(id); N.Visuals.ensureCabin(id); N.Visuals.ensureWheels(id); N.Visuals.ready(id); N.Visuals.prefetch(id)
			end },
		}
		local bad = {}
		for _, c in calls do
			local okC, e = pcall(c[2])
			if not okC then
				bad[#bad + 1] = c[1] .. ": " .. tostring(e)
			end
		end
		check(#bad == 0, id .. " (hover): every controller call runs" .. (if #bad > 0 then "\n       " .. table.concat(bad, "\n       ") else ""))
		v:Destroy()
	end

	------------------------------------------------------------------------------------------------------------------------------
	-- 7. Flat wheels on a hover car (user: "remember each car even floating ones need to have the same tieres")
	do
		-- a hover row to build on: one without the new fields if there is one
		local hoverBase = nil
		for _, id in hoverRows do
			if hoverBase == nil or table.find(kitRows, id) then
				hoverBase = id
			end
		end
		assert(hoverBase, "no hover row with a template in this place")
		local RIM_NAMES = { RimEdge = true, RimDisc = true, StarSpoke = true, HubCap = true }
		local NAMES = { Tyre = true, RimEdge = true, RimDisc = true, StarSpoke = true, HubCap = true }
		local R = 0.9
		local flatRow = table.clone(N.BodyKits.Rows[hoverBase])
		flatRow.wheels = {
			{ corner = "FL", at = Vector3.new(-2.5, 0.9, -4.6), radius = R, flat = true },
			{ corner = "FR", at = Vector3.new(2.5, 0.9, -4.6), radius = R, flat = true },
			{ corner = "RL", at = Vector3.new(-2.5, 0.95, 4.6), radius = R, flat = true, tilt = 15 },
			{ corner = "RR", at = Vector3.new(2.5, 0.95, 4.6), radius = R, flat = true, tilt = 15 },
		}
		flatRow.hoverSpin = 0.5
		N.BodyKits.Rows.__SysFlat = flatRow
		local stillRow = table.clone(flatRow)
		stillRow.hoverSpin = 0
		N.BodyKits.Rows.__SysFlatStill = stillRow
		note("flat-wheel test rows on " .. hoverBase .. "'s template: __SysFlat (four flat wheels, the rear two tilted 15, hoverSpin 0.5), __SysFlatStill (hoverSpin 0)")

		local vR = N.Visuals.createRoadster(N.cars, look(nil, "None"), Config)
		local vF = N.Visuals.createRoadster(N.cars, look("__SysFlat", "None"), Config)
		local function count(v)
			local c = {}
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") then
					c[d.Name] = (c[d.Name] or 0) + 1
				end
			end
			return c
		end
		local cR, cF = count(vR), count(vF)
		check(vF:GetAttribute("BodyMode") == "Kit" and vF:GetAttribute("WheelMode") == vR:GetAttribute("WheelMode"),
			string.format("__SysFlat built by KitCar, WheelMode %s (the Roadster's %s)", tostring(vF:GetAttribute("WheelMode")), tostring(vR:GetAttribute("WheelMode"))))
		local same, list = true, {}
		for n in NAMES do
			list[#list + 1] = string.format("%s %d/%d", n, cF[n] or 0, cR[n] or 0)
			if (cF[n] or 0) ~= (cR[n] or 0) or (cF[n] or 0) == 0 then
				same = false
			end
		end
		table.sort(list)
		check(same, "__SysFlat the Roadster wheel's parts and names, as many as on the Roadster's four wheels: " .. table.concat(list, ", "))
		check((cF.WheelKnuckle or 0) == 0 and (cF.HoverWheel or 0) == 4,
			string.format("__SysFlat no part named WheelKnuckle (%d: CarVisualController pairs only that name), 4 HoverWheel (%d)", cF.WheelKnuckle or 0, cF.HoverWheel or 0))
		check(N.BodyKits.get("__SysFlat").hover == true, "__SysFlat stays `hover` (TireFx: no tyre marks, smoke or tyre sounds; no rumble)")

		-- each wheel: its centre at `at`, 2 x radius across, the axle vertical within its tilt, the outer face (the rim pieces) down
		local function wheelsOf(v)
			local list = {}
			for _, d in v:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "HoverWheel" then
					local tyre, rims = nil, {}
					for _, p in v:GetDescendants() do
						local w = p:IsA("BasePart") and p:FindFirstChildOfClass("Weld")
						if w and w.Part0 == d and p.Name == "Tyre" then
							tyre = p
						end
					end
					for _, p in v:GetDescendants() do
						local w = p:IsA("BasePart") and p:FindFirstChildOfClass("Weld")
						if w and tyre and w.Part0 == tyre and RIM_NAMES[p.Name] then
							rims[#rims + 1] = p
						end
					end
					list[#list + 1] = { mount = d, tyre = tyre, rims = rims }
				end
			end
			return list
		end
		local place = placer()
		for _, e in wheelsOf(vF) do
			local m = place(e.mount).Position
			local row = nil
			for _, w in flatRow.wheels do
				if (w.at - m).Magnitude < 1e-3 then
					row = w
				end
			end
			if not (row and e.tyre) then
				check(false, string.format("__SysFlat a HoverWheel at (%.3f, %.3f, %.3f) matches no row wheel or has no tyre", m.X, m.Y, m.Z))
				continue
			end
			local t = place(e.tyre)
			local tilt = math.deg(math.acos(math.clamp(math.abs(t.XVector:Dot(Vector3.yAxis)), 0, 1)))
			local below = #e.rims > 0
			for _, p in e.rims do
				if place(p).Position.Y > t.Position.Y - 0.05 then
					below = false
				end
			end
			check((t.Position - row.at).Magnitude < 1e-3 and math.abs(e.tyre.Size.Y - 2 * row.radius) < 1e-3
				and math.abs(tilt - (row.tilt or 0)) < 0.05 and below,
				string.format("__SysFlat %s: tyre centre off %.4f, %.3f across (want %.3f), axle %.2f deg from vertical (want %s), %d rim pieces all under the tyre's centre %s",
					row.corner, (t.Position - row.at).Magnitude, e.tyre.Size.Y, 2 * row.radius, tilt, tostring(row.tilt or 0), #e.rims, tostring(below)))
		end

		-- steering never moves a flat wheel; hoverSpin turns each tyre about its axle by hoverSpin x 2 pi x dt
		local function snap(v)
			local p, s = placer(), {}
			for _, e in wheelsOf(v) do
				s[#s + 1] = { mount = p(e.mount), tyre = p(e.tyre) }
			end
			return s
		end
		local s0 = snap(vF)
		N.Visuals.animate(vF, 0.1, { speed = 60, steer = 1, skipWheels = false })
		local s1 = snap(vF)
		local still, turned = true, true
		for i = 1, #s0 do
			if not s0[i].mount:FuzzyEq(s1[i].mount, 1e-5) then
				still = false
			end
			local axis, ang = (s0[i].tyre:Inverse() * s1[i].tyre):ToAxisAngle()
			if math.abs(ang - 0.5 * 2 * math.pi * 0.1) > 1e-3 or math.abs(math.abs(axis.X) - 1) > 1e-3 then
				turned = false
			end
		end
		check(#s0 == 4 and still, "__SysFlat steer 1 at 60 studs/s: no flat wheel's mount moved (not steered, not rolled, not paired)")
		check(#s0 == 4 and turned, "__SysFlat hoverSpin 0.5: each tyre turned 0.314 rad in 0.1 s about its own axle")
		local vS = N.Visuals.createRoadster(N.cars, look("__SysFlatStill", "None"), Config)
		local a0 = snap(vS)
		N.Visuals.animate(vS, 0.1, { speed = 60, steer = 1 })
		local a1 = snap(vS)
		local unmoved = #a0 == 4
		for i = 1, #a0 do
			if not a0[i].tyre:FuzzyEq(a1[i].tyre, 1e-6) then
				unmoved = false
			end
		end
		check(unmoved, "__SysFlatStill hoverSpin 0: the tyres never turn")
		vS:Destroy()

		-- (round 11b, 2026-11-23: the place's own rows now carry TILTED flat wheels (Orbit: tilt 37 on all four). The test rows above
		-- (tilt 0 / 15) never met that, and the real rows were only noted in section 2 and built in section 6. So each real row with flat
		-- wheels is built too, and its wheels get the same per-wheel check (centre at `at`, 2 x radius across, the axle's tilt = the row's,
		-- the rim pieces under the tyre's centre), plus the rim face's direction (tyre centre -> the rim pieces' centroid) against
		-- BodyKits.flatFrame's (side sin t, -cos t, 0), and the row's own hoverSpin (nil = BodyKits.HoverSpin) turning each tyre about its
		-- own tilted axle while steering moves no mount.)
		for _, id in hoverRows do
			local rrow = N.BodyKits.Rows[id]
			local nFlat = 0
			for _, w in rrow.wheels or {} do
				if w.flat then
					nFlat += 1
				end
			end
			if nFlat == 0 then
				continue
			end
			local vX = N.Visuals.createRoadster(N.cars, look(id, "None"), Config)
			local cX = count(vX)
			check((cX.WheelKnuckle or 0) == 0 and (cX.HoverWheel or 0) == nFlat,
				string.format("%s (real row) %d HoverWheel for %d flat wheels, %d WheelKnuckle", id, cX.HoverWheel or 0, nFlat, cX.WheelKnuckle or 0))
			local pl = placer()
			for _, e in wheelsOf(vX) do
				local m = pl(e.mount).Position
				local row = nil
				for _, w in rrow.wheels do
					if (w.at - m).Magnitude < 1e-3 then
						row = w
					end
				end
				if not (row and e.tyre) then
					check(false, string.format("%s a HoverWheel at (%.3f, %.3f, %.3f) matches no row wheel or has no tyre", id, m.X, m.Y, m.Z))
					continue
				end
				local t = pl(e.tyre)
				local tilt = math.deg(math.acos(math.clamp(math.abs(t.XVector:Dot(Vector3.yAxis)), 0, 1)))
				local below, c = #e.rims > 0, Vector3.zero
				for _, p in e.rims do
					local pp = pl(p).Position
					c += pp
					if pp.Y > t.Position.Y - 0.05 then
						below = false
					end
				end
				local tr = math.rad(row.tilt or 0)
				local want = Vector3.new(math.sign(row.at.X) * math.sin(tr), -math.cos(tr), 0)
				local off = 180
				if #e.rims > 0 then
					local nrm = (c / #e.rims - t.Position).Unit
					off = math.deg(math.acos(math.clamp(nrm:Dot(want), -1, 1)))
				end
				check((t.Position - row.at).Magnitude < 1e-3 and math.abs(e.tyre.Size.Y - 2 * row.radius) < 1e-3
					and math.abs(tilt - (row.tilt or 0)) < 0.05 and below and off < 0.5,
					string.format("%s %s (real row): tyre centre off %.4f, %.3f across (want %.3f), axle %.2f deg from vertical (want %s), rim face %.2f deg off (side sin t, -cos t, 0), %d rim pieces all under the tyre's centre %s",
						id, row.corner, (t.Position - row.at).Magnitude, e.tyre.Size.Y, 2 * row.radius, tilt, tostring(row.tilt or 0), off, #e.rims, tostring(below)))
			end
			local spin = if type(rrow.hoverSpin) == "number" then rrow.hoverSpin else N.BodyKits.HoverSpin
			local x0 = snap(vX)
			N.Visuals.animate(vX, 0.1, { speed = 60, steer = 1, skipWheels = false })
			local x1 = snap(vX)
			local stillX, turnedX = #x0 == nFlat, #x0 == nFlat
			for i = 1, #x0 do
				if not x0[i].mount:FuzzyEq(x1[i].mount, 1e-5) then
					stillX = false
				end
				local axis, ang = (x0[i].tyre:Inverse() * x1[i].tyre):ToAxisAngle()
				if math.abs(ang - spin * 2 * math.pi * 0.1) > 1e-3 or (spin ~= 0 and math.abs(math.abs(axis.X) - 1) > 1e-3) then
					turnedX = false
				end
			end
			check(stillX and turnedX, string.format("%s (real row) steer 1 at 60 studs/s: no mount moved %s; hoverSpin %s: each tyre turned %.3f rad in 0.1 s about its own tilted axle %s",
				id, tostring(stillX), tostring(spin), spin * 2 * math.pi * 0.1, tostring(turnedX)))
			vX:Destroy()
		end

		-- RIMS: the real CosmeticFxController paints the flat wheels' rim pieces exactly as the Roadster's, lit plates under the wheels
		local fxOk, Fx = pcall(function()
			local ctl = Instance.new("Folder")
			ctl.Name = "Controllers"
			ctl.Parent = work
			local m = Instance.new("ModuleScript")
			m.Name = "CosmeticFxController"
			m.Source = (string.gsub(get("src/Client/Controllers/CosmeticFxController.lua"), 'ReplicatedStorage:WaitForChild%("Shared"%)',
				'game:GetService("ServerStorage")._KitSys.new.Shared'))
			m.Parent = ctl
			return require(m)
		end)
		check(fxOk, "CosmeticFxController (src) loads beside the NEW Shared: " .. (if fxOk then "yes" else tostring(Fx)))
		if fxOk then
			local function rimLook(v)
				local rows = {}
				for _, d in v:GetDescendants() do
					if d:IsA("BasePart") and RIM_NAMES[d.Name] then
						rows[#rows + 1] = d.Name .. " " .. d.Color:ToHex() .. " " .. d.Material.Name .. string.format(" %.3f", d.Reflectance)
					end
				end
				return rows
			end
			local function plates(v)
				local n, under = 0, true
				local p = placer()
				for _, d in v:GetDescendants() do
					if d:IsA("BasePart") and d.Name == "RimGlowPlate" then
						n += 1
						local w = d:FindFirstChildOfClass("Weld")
						local tyre = w and w.Part0
						if v == vF and tyre and p(d).Position.Y > p(tyre).Position.Y - 0.05 then
							under = false
						end
					end
				end
				return n, under
			end
			for _, item in Config.Cosmetics.Rims do
				local okR, eR = pcall(Fx.applyTo, vR, Config.lookAttributes({ Rims = item.id }))
				local aF = Config.lookAttributes({ Rims = item.id })
				aF.Body = "__SysFlat"
				local okF, eF = pcall(Fx.applyTo, vF, aF)
				local lR, lF = rimLook(vR), rimLook(vF)
				local same = okR and okF and #lR == #lF and #lF > 0
				for i = 1, #lR do
					if lR[i] ~= lF[i] then
						same = false
					end
				end
				local nR, _ = plates(vR)
				local nF, under = plates(vF)
				check(same and nR == nF and under, string.format("RIMS %s on the flat wheels: %d rim pieces painted as the Roadster's %s, lit plates %d (Roadster %d), all under their wheels %s%s",
					item.id, #lF, tostring(same), nF, nR, tostring(under), if okR and okF then "" else " ERROR " .. tostring(eR) .. " / " .. tostring(eF)))
			end
		end
		vR:Destroy()
		vF:Destroy()
		-- a hover row without `wheels`: section 2 compares it BASE = NEW
		local plain = {}
		for _, id in hoverRows do
			if table.find(kitRows, id) then
				plain[#plain + 1] = id
			end
		end
		-- (round 6: a check while such a row exists; once every hover row carries flat wheels (the remodelled Orbit; the old hover Nightfall
		-- gone) there is nothing left for it to look at, and it says so instead of passing or failing on nothing)
		if #plain > 0 then
			check(true, "hover rows without the new fields or wheels, built BASE = NEW in section 2: " .. table.concat(plain, ", "))
		else
			note("hover rows without the new fields or wheels: NONE LEFT in these rows (every hover row has flat wheels): nothing to compare")
		end
	end
end)
work:Destroy()
if not ok then
	fails += 1
	out[#out + 1] = "ERROR " .. tostring(err)
end
return string.format("%d passed, %d failed\n", passes, fails) .. table.concat(out, "\n")
