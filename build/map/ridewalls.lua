-- build/map/ridewalls.lua: the buildings whose walls the car can drive on (2026-10-23, user:
-- "make it so the car can drive sideways on buildings too"; AChassis/WallRide on the client).
-- Run after every builder, after breakables.lua (order: ... finish -> breakables -> ridewalls
-- -> bounds -> verify). Re-running is safe: it tags whatever buildings stand now and
-- recomputes every face.
--
--   1. CollectionService tag "RideWall" on each building: the builders tag what they make
--      (lib.lua L.building / L.realBuilding / L.house, city.lua's Police HQ body,
--      industrial.lua's warehouse bodies); this pass tags the same set on the map as it is:
--        Downtown / Uptown Buildings, Coast Beachfront, Home Residences (Apartments, House),
--        Suburbs Houses (House), School, CornerShop, Downtown Alley Club, Venue Showroom,
--        Coast Harbour HarbourOffice / FishMarket, Pier PierCafe (Models), the Police HQ and
--        warehouse Body parts. Never: the tuning shop (the car drives into it), the parking
--        garage, anything tagged Stick / Ramp / Breakable.
--        Since 2026-11-02 (user: "some buildings in cities cant be climbed too which they should all be
--        able to be", "you should be able to climb this wall we have here") also: the tuning shop, the
--        parking garage and the car wash (RideDoors: never across their doors), the alley wall, the
--        backs of the stunt walls (their Backing parts; the front of each is the stunt) and the coast
--        tunnel's walls (RideOnly: from outside).
--   2. the decoration on them stops colliding (DECOR: fire escapes, balconies, awnings, window units,
--      entrance stoops, signs, ivy, poles): cars pass through it, so a flat wall with a fire escape on it
--      is a flat wall. (Rooftop units stay solid.)
--   3. attribute RideFaces on each: AChassis/WallFaces.analyse (the rideable faces in the
--      building's pivot space; the client builds the wall-ride pipe and wall from it).
-- The analysis code is src/Shared/AChassis/WallFaces.lua, numbers DriveConfig.AChassis.
-- BuildingRide, both fetched from the project's file server.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/"
local function load(path: string)
	local src = HttpService:GetAsync(BASE .. path, true)
	return assert(loadstring(src, "=" .. path))()
end
local DriveConfig = load("src/Shared/DriveConfig.lua")
local WallFaces = load("src/Shared/AChassis/WallFaces.lua")
local B = DriveConfig.AChassis.BuildingRide
local TAG = B.Tag

local map = workspace:FindFirstChild("Map")
assert(map, "no workspace.Map")

local function stunty(inst: Instance): boolean
	local cur: Instance? = inst
	while cur and cur ~= map do
		for _, t in { "Stick", "Ramp", "Breakable" } do
			if CollectionService:HasTag(cur, t) then
				return true
			end
		end
		cur = cur.Parent
	end
	return false
end

local function path(names: { string }): Instance?
	local cur: Instance? = map
	for _, n in names do
		cur = cur and cur:FindFirstChild(n)
	end
	return cur
end

local picked: { Instance } = {}
local function pick(inst: Instance?)
	if inst and not stunty(inst) then
		table.insert(picked, inst)
	end
end
local function models(container: Instance?, names: { [string]: boolean }?)
	if not container then
		return
	end
	for _, m in container:GetChildren() do
		if m:IsA("Model") and (names == nil or names[m.Name]) then
			pick(m)
		end
	end
end

models(path({ "Downtown", "Buildings" }))
models(path({ "Uptown", "Buildings" }))
models(path({ "Coast", "Beachfront" }))
models(path({ "Home", "Residences" }), { Apartments = true, House = true })
models(path({ "Suburbs", "Houses" }), { House = true })
pick(path({ "Suburbs", "School" }))
pick(path({ "Suburbs", "CornerShop" }))
models(path({ "Downtown", "Alley" }), { Club = true })
models(path({ "Venue" }), { Showroom = true })
models(path({ "Coast", "Harbour" }), { HarbourOffice = true, FishMarket = true })
models(path({ "Coast", "Pier" }), { PierCafe = true })
-- (the whole model: only the Body until 2026-11-02, so its Roof's eave was never measured and a car riding
-- up the wall stopped dead under it. PoliceRoof: a floor at street level inside one is no roof)
pick(path({ "Downtown", "PoliceHQ" }))
local sheds = path({ "Industrial", "Warehouses" })
if sheds then
	for _, w in sheds:GetChildren() do
		pick(w)
	end
end

-- places a car drives into: never a ramp across their doors
for _, names in { { "Upgrade", "TuningShop" }, { "Downtown", "ParkingGarage" }, { "Escapes", "CarWash" } } do
	local m = path(names)
	if m then
		m:SetAttribute("RideDoors", true)
		pick(m)
	end
end
pick(path({ "Downtown", "Alley", "AlleyWall" }))
-- the walls of the stunts: their backs (the front of each is the stunt: too close in front of it to be a face)
local function backings(container: Instance?)
	if container then
		for _, d in container:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Backing" then
				pick(d)
			end
		end
	end
end
backings(path({ "CityStunts" }))
backings(path({ "StuntPark", "HalfPipe" }))
backings(path({ "SkyPark" })) -- build/map/skypark.lua's two half pipes (2026-11-07)
local tunnel = path({ "CityStunts", "CoastTunnel" })
if tunnel and tunnel:IsA("Model") then
	local centre = tunnel:GetPivot().Position
	for _, d in tunnel:GetChildren() do
		if d:IsA("BasePart") and d.Name == "TunnelWall" then
			local out = Vector3.new(d.Position.X - centre.X, 0, d.Position.Z - centre.Z)
			if math.abs(d.Size.X) < math.abs(d.Size.Z) then
				out = d.CFrame.RightVector * math.sign(out:Dot(d.CFrame.RightVector))
			else
				out = d.CFrame.LookVector * math.sign(out:Dot(d.CFrame.LookVector))
			end
			d:SetAttribute("RideOnly", out)
			pick(d)
		end
	end
end

-- the sky quests' platforms (2026-11-07, climbs agent; user: "Make it so you can climb on side of platforms"): decks in
-- Map.Missions the heist builder tagged itself (`[UPDATE TREES\heist\tools\world_data.lua`, deck o.ride): their faces are
-- their own boxes, written exactly by the builder (attribute RideFacesFixed). Kept tagged, never re-analysed here.
local fixed = {}
local missionsFolder = path({ "Missions" })
if missionsFolder then
	for _, d in missionsFolder:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("RideFacesFixed") == true then
			fixed[d] = true
		end
	end
end

-- tag the set (and drop the tag from anything that is no longer in it)
local want = {}
for _, inst in picked do
	want[inst] = true
end
local untagged = 0
for _, inst in CollectionService:GetTagged(TAG) do
	if inst:IsDescendantOf(map) and not want[inst] and not fixed[inst] then
		CollectionService:RemoveTag(inst, TAG)
		inst:SetAttribute(WallFaces.ATTR, nil)
		untagged += 1
	end
end
for inst in want do
	CollectionService:AddTag(inst, TAG)
end

-- decoration doesn't collide (names of the kit's add-ons and of the mesh buildings' parts)
local DECOR = { "AwningFrame", "AwningGlass", "Awning_", "windowDeco", "Balcony_a_", "FireEscape", "WindowUnit", "Stairs_A", "Ivy_", "Sign_", "Meshes/awning", "Meshes/balcony", "Meshes/low_balcony", "Meshes/top_balcony", "Meshes/flag_pole", "Meshes/stairs" }
local function isDecor(part: BasePart): boolean
	if part.Name == "Pole" and part.Parent and part.Parent.Name == "School" then
		return true
	end
	-- (the Police HQ's portico)
	if (part.Name == "Canopy" or part.Name == "Entrance") and part.Parent and part.Parent.Name == "PoliceHQ" then
		return true
	end
	for _, d in DECOR do
		if string.find(part.Name, d, 1, true) then
			return true
		end
	end
	return false
end
local decorOff = 0
for inst in want do
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide and isDecor(d) then
			d.CanCollide = false
			decorOff += 1
		end
	end
end

-- analyse every face
local nRide, nSides, nNone, rays = 0, 0, 0, 0
local why = {}
local rows = {}
local noFace = {}
for _, inst in picked do
	local res = WallFaces.analyse(inst, B)
	if res then
		inst:SetAttribute(WallFaces.ATTR, WallFaces.encode(res))
		rays += res.rays
		local ride = 0
		local sides = {}
		for _, f in res.faces do
			if f.rideable then
				ride += 1
				nRide += 1
				if not sides[f.name] then
					sides[f.name] = true
					nSides += 1
				end
			else
				nNone += 1
				why[f.why] = (why[f.why] or 0) + 1
				local pv = WallFaces.pivot(inst)
				table.insert(noFace, string.format("%s/%s %s %s w%.0f (%.0f,%.0f)", inst.Parent and inst.Parent.Name or "?", inst.Name, f.name, f.why, f.hw * 2, pv.X, pv.Z))
			end
		end
		table.insert(rows, string.format("%s/%s: %d", inst.Parent and inst.Parent.Name or "?", inst.Name, ride))
	else
		inst:SetAttribute(WallFaces.ATTR, nil)
	end
	task.wait()
end
local whys = {}
for k, v in why do
	table.insert(whys, k .. " " .. v)
end
table.sort(noFace)
return string.format("ridewalls: %d buildings tagged (%d untagged), decoration off %d, %d sides with faces, %d faces, %d sides without (%s), %d rays\nno face:\n%s\n%s",
	#picked, untagged, decorOff, nSides, nRide, nNone, table.concat(whys, ", "), rays, table.concat(noFace, "\n"), table.concat(rows, "  "))
