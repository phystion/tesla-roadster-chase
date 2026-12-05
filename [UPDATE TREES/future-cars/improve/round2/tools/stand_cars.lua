-- round 2 (improve\BRIEF_Round2.md, part B.3): stands remodelled cars in the LOCAL COPY cars2's Workspace.CarPreview, built through the
-- game's own path (Visuals.createRoadster = the dispatcher -> KitCar, with an equipped table from Config.lookAttributes). Needs, per car,
-- its template where its BodyKits row says (`folder`: a preview's in BodiesPreview from build_preview_templates.lua, this Studio
-- session; a real car's in Bodies, round 6) and that row pushed.
-- Per car one row along +X, every car facing -Z, in the folder Workspace.CarPreview.<name>:
--   [new + the wing item] [new, no wing, a seated R15 dummy] [the old car, if `old`] [a Roadster for scale]
-- Everything anchored. Re-running a car replaces only that car's row (and any old flat "<name>_..." models from the first round-2 run);
-- other cars' rows stay. The game's modules: a fresh clone of ReplicatedStorage.Shared per car in ServerStorage._Round2Previews.<name>
-- (kept while the previews are looked at: the built cars' state lives in those module copies).
-- ARGUMENTS (generic: one entry per car):
--   _G.R2_STAND_ARGS = { { name = "Nightfall", row = "NightfallNew", old = "Nightfall", paint = "Black", wing = "Track", z = 0 }, ... }
--     name   the car's label (= its template name; the folder and model names)
--     row    the BodyKits row id the new car is built from
--     old    the old car's body id to stand beside it (nil = none)
--     paint  a Config.Cosmetics.Paint id (nil = the default look's)
--     wing   a Config.Cosmetics.Wing id for the first copy (nil = "Track")
--     z      the row's z offset from ORIGIN (nil = the row's old lane, else the first free of 0, -36, 36, -72, 72 ...)
--     colors optional { Paint = {r,g,b}, Interior = {r,g,b} }: the car's palette set on the built new cars' KitRole parts (and Paint on
--            the old car), for when no shop paint / cabin colour matches it (the build itself takes `paint`)
--     pair   true = also the new car (no wing) parked right beside a Roadster (slots 5 and 5 + 9 studs)
--     painted { label =, rgb = {r,g,b}, wing = } = also one copy at slot 2 named "<name>_<label>" with its Paint parts set to rgb (round 7b)
--     bare   true = no Roadster / V2 in the row (round 8a)
--     offstage true = the row is built but never put in the world (kept in _G.R2_STAND.cars[name].lane): for preview_check.lua only (round 8a)
--     lifted a number = also one copy of the new car that many studs up at slot -3 (39 studs before the row, behind the cameras), for a view from below
-- The row's slots (13 studs apart along +X): 0 new + wing, 1 new + dummy, 2 old, 3 Roadster, 4 Roadster V2, [5 pair], [-3 lifted].
-- Run this file; it starts a thread; poll _G.R2_STAND_TEXT (nil = running). _G.R2_STAND.cars[name] keeps each car's models and modules
-- for preview_check.lua and stills_camera.lua.
-- Remove all of it: Workspace.CarPreview, ServerStorage._Round2Previews (and _Round2Shared from the first run),
-- ReplicatedStorage.RoadsterAssets.BodiesPreview.
assert(game.PlaceId == 0 and game.Name == "cars2.rbxl", "wrong place: " .. game.Name)
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local CH = game:GetService("ChangeHistoryService")

local ORIGIN = Vector3.new(-5600, -0.22, -2800) -- open flat grass, nothing within 45 x 65 studs (probed 2026-11-23)
local SLOT = 13 -- studs between the cars of a row
local LANE = 36 -- studs between rows
local ARGS = _G.R2_STAND_ARGS
assert(type(ARGS) == "table" and #ARGS > 0, "set _G.R2_STAND_ARGS = { { name =, row =, old =, paint =, wing =, z = }, ... }")

_G.R2_STAND_TEXT = nil
_G.R2_STAND = _G.R2_STAND or {}
_G.R2_STAND.origin, _G.R2_STAND.slot = ORIGIN, SLOT
-- (keyed by car name; the first round-2 run kept a list here: started afresh then)
if type(_G.R2_STAND.cars) ~= "table" or _G.R2_STAND.cars[1] ~= nil then
	_G.R2_STAND = { origin = ORIGIN, slot = SLOT, cars = {} }
end

local function placeByJoints(model, rootCF)
	-- every part where its joint chain from the root puts it (a model outside the world doesn't solve its welds), then moved to rootCF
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
			cf = root.CFrame:ToObjectSpace(p.CFrame) -- (relative to the root as built)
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

-- the R15 seat: DriverPose's seated body with the hips at x -1.30, z 0.60 (VehicleService's DriverSeat), on the cushion
local function seatDummy(DP, carCF)
	local char = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	char.Name = "SeatedDummy"
	-- (no script rides along: the built rig carries an "Animate" LocalScript a posed, anchored dummy never needs)
	for _, d in char:GetDescendants() do
		if d:IsA("LuaSourceContainer") then d:Destroy() end
	end
	local m = DP.measure(char)
	-- a driver too tall for the seat is scaled down as the game does it (DriverPose.fitScale: CineCast's / Cinematic's way;
	-- CharacterService's own fit is the same idea against MaxHead 1.98 over the chassis = 3.83 over the road)
	local k = DP.fitScale(m)
	m.scale, m.headTopUnscaled = k, DP.CUSHION_Y + m.thighHalf + (m.hipDrop + m.headUp) * math.cos(math.rad(DP.RECLINE))
	if k < 1 then
		char:ScaleTo(k)
		local m2 = DP.measure(char)
		m2.scale, m2.headTopUnscaled = k, m.headTopUnscaled
		m = m2
	end
	local R = math.rad(DP.RECLINE)
	local hip = Vector3.new(-1.3, DP.CUSHION_Y + m.thighHalf, 0.6)
	local rootCar = CFrame.new(hip) * CFrame.Angles(R, 0, 0) * CFrame.new(0, m.hipDrop, 0)
	local pose = DP.pose(false, DP.RECLINE)
	local hrp = char:FindFirstChild("HumanoidRootPart")
	-- joints as { p0, c0, p1, c1, name } (Motor6D or the joint-upgrade AnimationConstraint)
	local joints = {}
	for _, d in char:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			joints[#joints + 1] = { d.Part0, d.C0, d.Part1, d.C1, d.Name }
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			joints[#joints + 1] = { d.Attachment0.Parent, d.Attachment0.CFrame, d.Attachment1.Parent, d.Attachment1.CFrame, d.Name }
		end
	end
	local at = { [hrp] = carCF * rootCar }
	local changed = true
	while changed do
		changed = false
		for _, j in joints do
			if at[j[1]] and not at[j[3]] then
				at[j[3]] = at[j[1]] * j[2] * (pose[j[5]] or CFrame.identity) * j[4]:Inverse()
				changed = true
			end
		end
	end
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") then
			if at[d] then d.CFrame = at[d] end
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	return char, m
end

local function folderOf(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end

task.spawn(function()
	local lines = {}
	local ok, err = pcall(function()
		CH:SetWaypoint("Before round2 CarPreview")
		local top = workspace:FindFirstChild("CarPreview")
		if not top then
			top = Instance.new("Folder")
			top.Name = "CarPreview"
			top:SetAttribute("Round2", "local preview of the remodels; EditableMesh templates, not saved; remove with BodiesPreview and ServerStorage._Round2Previews")
			top.Parent = workspace
		end
		local store = folderOf(SS, "_Round2Previews")
		for _, a in ARGS do
			local name = a.name
			assert(type(name) == "string" and type(a.row) == "string", "each entry needs name and row")
			-- this car's lane, then its old row out (the folder, or flat "<name>_..." models of the first run)
			local z = a.z
			local mine = top:FindFirstChild(name)
			if z == nil and mine then z = mine:GetAttribute("Lane") end
			for _, c in top:GetChildren() do
				if c.Name == name or string.sub(c.Name, 1, #name + 1) == name .. "_" then
					if z == nil and c:IsA("Model") then z = c:GetPivot().Z - ORIGIN.Z end
					c:Destroy()
				end
			end
			if z == nil then
				local used = {}
				for _, c in top:GetDescendants() do
					if c:IsA("Model") and c.Parent and (c.Parent == top or c.Parent.Parent == top) then
						used[math.round((c:GetPivot().Z - ORIGIN.Z) / LANE)] = true
					end
				end
				for _, i in { 0, -1, 1, -2, 2, -3, 3, -4, 4 } do
					if not used[i] then z = i * LANE break end
				end
			end
			-- this car's own copy of the game's modules
			local oldSh = store:FindFirstChild(name)
			if oldSh then oldSh:Destroy() end
			local sh = RS.Shared:Clone()
			sh.Name = name
			sh.Parent = store
			local Visuals = require(sh.Visuals)
			local Config = require(sh.Config)
			local BodyKits = require(sh.BodyKits)
			local DP = require(sh.DriverPose)
			local row = BodyKits.Rows[a.row]
			assert(row and row.module == "KitCar", "no KitCar row " .. a.row .. " in the place's BodyKits (push it first)")
			-- its template where the row says (round 6: a real car's is in RoadsterAssets.Bodies, a preview's in BodiesPreview)
			local tf = RS.RoadsterAssets:FindFirstChild(row.folder or "Bodies")
			assert(tf and tf:FindFirstChild(row.template), "no RoadsterAssets." .. tostring(row.folder or "Bodies") .. "." .. tostring(row.template))
			-- the cabin and wheel meshes in first (as kit_systems_check.lua does), so the car gets the mesh yoke the game ends up with
			-- (CarVisualController rebuilds a car built before they load)
			do
				local w = Visuals.createRoadster(Instance.new("Folder"), Config.lookAttributes({}), Config)
				local t0 = os.clock()
				while os.clock() - t0 < 20 and not (Visuals.ensureCabin() and Visuals.ensureWheels()) do
					task.wait(0.25)
				end
				w:Destroy()
			end
			local lane = Instance.new("Folder")
			lane.Name = name
			lane:SetAttribute("Lane", z)
			local built = {}
			local function build(label, body, wing, slot, up, dz)
				local eq = Config.lookAttributes({ Paint = a.paint, Wing = wing })
				eq.Body = body
				local holder = Instance.new("Folder")
				local okB, v = pcall(Visuals.createRoadster, holder, eq, Config)
				if not okB then
					table.insert(lines, "FAIL build " .. label .. ": " .. tostring(v))
					return nil
				end
				v.Name = label
				pcall(Visuals.setPlate, v, "PREVIEW", false)
				local carCF = CFrame.new(ORIGIN + Vector3.new(slot * SLOT, up or 0, z + (dz or 0)))
				placeByJoints(v, carCF)
				v.Parent = lane
				holder:Destroy()
				local parts = 0
				for _, d in v:GetDescendants() do
					if d:IsA("BasePart") then parts += 1 end
				end
				table.insert(lines, string.format("built %s (Body %s, BodyMode %s, Wing %s, CabinMode %s): %d parts", label, tostring(body),
					tostring(v:GetAttribute("BodyMode")), tostring(v:GetAttribute("Wing")), tostring(v:GetAttribute("CabinMode")), parts))
				built[label] = { model = v, cf = carCF, body = body, parts = parts }
				return v, carCF
			end
			-- the car's palette where no shop paint / cabin colour matches it (round 5): set on the built preview car's own parts
			local function palette(v, withInterior)
				if not (v and a.colors) then return end
				for _, d in v:GetDescendants() do
					local role = d:IsA("BasePart") and d:GetAttribute("KitRole")
					local rgb = role and a.colors[role]
					if rgb and (role == "Paint" or withInterior) then
						d.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
					end
				end
			end
			palette(build(name .. "_New_Wing", a.row, a.wing or "Track", 0), true)
			local v, cf = build(name .. "_New", a.row, "None", 1)
			palette(v, true)
			if v then
				local okD, dummy, m = pcall(seatDummy, DP, cf)
				if okD then
					dummy.Parent = v
					built[name .. "_New"].dummy = dummy
					built[name .. "_New"].dummyMeasure = m
				else
					table.insert(lines, "FAIL dummy in " .. name .. ": " .. tostring(dummy))
				end
			end
			if a.old then
				palette(build(name .. "_Old", a.old, "None", 2), false)
			end
			if not a.bare then
				build(name .. "_Roadster", nil, "None", 3)
				build(name .. "_V2", "V2", "None", 4)
			end
			-- `pair`: the new car (no wing) parked right beside a Roadster, 9 studs apart, for a same-angle comparison
			if a.pair then
				palette(build(name .. "_Pair", a.row, "None", 5), true)
				local r = build(name .. "_PairRoadster", nil, "None", 5 + 9 / SLOT)
				if r then built[name .. "_PairRoadster"].pairOffset = 9 end
			end
			-- `painted` (round 7b): one extra copy of the new car at slot 2 (where `old` would stand: not both), its Paint parts set
			-- directly to { label, rgb = {r,g,b}, wing? }: named "<name>_<label>", attribute PaintSetTo = "r,g,b"; the other copies keep
			-- the game's default paint
			if type(a.painted) == "table" then
				assert(not a.old, "painted and old share slot 2")
				local p = a.painted
				local label = name .. "_" .. tostring(p.label or "Painted")
				local pv = build(label, a.row, p.wing or "None", 2)
				if pv then
					local n = 0
					for _, d in pv:GetDescendants() do
						if d:IsA("BasePart") and d:GetAttribute("KitRole") == "Paint" then
							d.Color = Color3.fromRGB(p.rgb[1], p.rgb[2], p.rgb[3])
							n += 1
						end
					end
					pv:SetAttribute("PaintSetTo", table.concat(p.rgb, ","))
					table.insert(lines, string.format("painted %s: %d Paint parts set to %s", label, n, table.concat(p.rgb, ",")))
				end
			end
			-- `lifted`: one more copy of the new car (no wing) that many studs up, to be seen from below
			if type(a.lifted) == "number" then
				-- (at slot -3, behind every camera stills_camera.lua points at the row)
				local lv = build(name .. "_Lifted", a.row, "None", -3, a.lifted)
				palette(lv, true)
			end
			if not a.offstage then lane.Parent = top end
			_G.R2_STAND.cars[name] = { name = name, id = a.row, old = a.old, z = z, built = built, Visuals = Visuals, Config = Config,
				BodyKits = BodyKits, DriverPose = DP, lane = lane }
			table.insert(lines, string.format("%s: lane z %+d -> %s", name, z, if a.offstage then "(offstage: not in the world)" else lane:GetFullName()))
		end
		CH:SetWaypoint("round2 CarPreview")
	end)
	_G.R2_STAND_TEXT = (if ok then "OK\n" else "ERROR " .. tostring(err) .. "\n") .. table.concat(lines, "\n")
end)
return "started"
