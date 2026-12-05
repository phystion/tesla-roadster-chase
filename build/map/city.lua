-- build/map/city.lua: DOWNTOWN, the dark modern city in fall, plus the premiere venue.
-- Source: the reference town's street grid and lot layout, kept pristine in
-- ServerStorage.MapSource.Town (if missing, import assets\ReferenceTown.rbxm there).
--   * real-facade buildings (buildings.lua: Roblox's Modular Building Kit prefabs and City
--     Building Pack) line every block, fronts on the streets, towers near the centre; window
--     glow panels for the night (L.windowGlow, tagged by finish.lua); exteriors only
--   * streets: PBR asphalt, snow-dusted paving, modern lamps (every other one lit)
--   * the central park: pond, leafy lawns, a gazebo, autumn trees and bushes
--   * set pieces: the police HQ, the parking garage (hideout), the nightlife alley
--   * Venue: the premiere plaza (StageAnchor) with light masts and a glass showroom behind
-- Owns Map.Downtown, Map.Roads.City and Map.Venue (and removes the old Map.City).
-- Run after materials.lua and npprops.lua.

local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local C, V3, CF = L.C, L.V3, L.CF
local MAT = Enum.Material
local TOP = RN.ROAD_TOP

local map = L.map()
local source = L.folder(ServerStorage, "MapSource")
local pristine = source:FindFirstChild("Town")
assert(pristine, "no reference town: import assets/ReferenceTown.rbxm into ServerStorage.MapSource")
local FALL = ServerStorage:FindFirstChild("MapProps") and ServerStorage.MapProps:FindFirstChild("Fall")
assert(FALL, "ServerStorage.MapProps.Fall missing: run build/map/fallprops.lua")
local town = pristine:Clone()

local old = map:FindFirstChild("City")
if old then
	old:Destroy()
end
local report = {}
local cityF = L.folder(map, "Downtown", true)
local roadsCity = L.folder(map.Roads, "City", true)
local venue = L.folder(map, "Venue", true)
local rng = Random.new(42)

-- 1. drop what doesn't belong
for _, n in { "Ground", "Hills", "Beach", "Bounds", "Markers", "Sky", "Stops", "Venue" } do
	local f = town:FindFirstChild(n)
	if f then
		f:Destroy()
	end
end
for _, m in town.Roads:GetChildren() do
	-- speed bumps, and the reference town's diagonal dirt track B2-C3 (not a RoadNetwork edge;
	-- it cut straight through the park, two intersections and four streets)
	if string.find(m.Name, "SpeedBump") or m.Name == "Road_B2_C3" then
		m:Destroy()
	end
end

-- 2. clear corridors for the connectors and lots for the set pieces
local CLEAR = {
	{ 380, 570, -650, -425 }, -- police HQ
	{ 120, 345, -345, -125 }, -- garage + alley block
	{ -160, 110, -710, -470 }, -- venue plaza
}
-- home.lua's ground: the Home lot's stalls, the tuning shop and the residences' lane. No town
-- building may reach into them, as placed (2026-10-21: after the respacing a deeper building
-- on an old lot put a spawn stall inside its facade)
local HOME_CLEAR = {
	{ -148, -14, 442, 602 }, -- Home lot (stalls + 2-stud margin)
	{ -328, -194, 464, 608 }, -- tuning shop and its pad
	{ -14, 286, 486, 556 }, -- residences' lane and front yards
}
for _, e in RN.Edges do
	if e.road ~= "City" and e.road ~= "Ring" then
		local a, b = RN.Nodes[e.a], RN.Nodes[e.b]
		local h = e.width / 2 + 6
		table.insert(CLEAR, { math.min(a.X, b.X) - h, math.max(a.X, b.X) + h, math.min(a.Z, b.Z) - h, math.max(a.Z, b.Z) + h })
	end
end
local function hits(cf: CFrame, size: Vector3, r: { number }): boolean
	local p = cf.Position
	return p.X + size.X / 2 > r[1] and p.X - size.X / 2 < r[2] and p.Z + size.Z / 2 > r[3] and p.Z - size.Z / 2 < r[4]
end
local cleared = 0
for _, folderName in { "Buildings", "StreetProps", "Greenery" } do
	for _, m in town[folderName]:GetChildren() do
		local cf, size
		if m:IsA("Model") then
			cf, size = m:GetBoundingBox()
		else
			cf, size = m.CFrame, m.Size
		end
		for _, r in CLEAR do
			if hits(cf, size, r) then
				m:Destroy()
				cleared += 1
				break
			end
		end
	end
end
table.insert(report, "cleared " .. cleared .. " town models from corridors/lots")

----------------------------------------------------------------------------------------
-- 3. streets
----------------------------------------------------------------------------------------
-- the template's line parts (EdgeLine, Crosswalk, Stripe, Dash) become paint (step 7)
local marks = {}
for _, p in town.Roads:GetDescendants() do
	if p:IsA("BasePart") then
		if p.Name == "Asphalt" then
			p.Material = MAT.Concrete -- DP VEXA's road surface
			p.MaterialVariant = "DP Road Wet" -- smooth wet asphalt (user: the road looked "bumpy")
			p.Color = Color3.fromRGB(82, 82, 84)
		elseif p.Name == "Sidewalk" or p.Name == "Corner" then
			p.Material = MAT.Cobblestone
			p.MaterialVariant = L.MV.Path
			p.Color = C.Sidewalk
		elseif p.Name == "EdgeLine" or p.Name == "Crosswalk" or p.Name == "Stripe" then
			p.CanCollide = false -- painted onto the asphalt below once the streets are in place
			table.insert(marks, { p, C.LineWhite })
		elseif p.Name == "Dash" then
			p.CanCollide = false
			table.insert(marks, { p, C.LineYellow })
		elseif p.Material == MAT.Ground then
			p.Color = C.Dirt
		end
	end
end

----------------------------------------------------------------------------------------
-- 4. buildings: real-facade buildings (buildings.lua) lining every city block, plus one on
-- each old lot outside the block grid. Blocks are filled edge by edge, each building's front
-- on its street; the centre blocks lean to the tall towers.
----------------------------------------------------------------------------------------
local CORE = V3(-30, 0, 15) -- the park in the middle; towers rise around it
local BL = ServerStorage.MapProps:FindFirstChild("Buildings")
assert(BL, "ServerStorage.MapProps.Buildings missing: run build/map/buildings.lua")
local bfolder = L.folder(cityF, "Buildings")
local placedBoxes = {} -- { x0, x1, z0, z1 }
local nPack, nPrefab, nParts, tallest = 0, 0, 0, 0

-- catalogue: proto, scale range; width = along the front (source X), depth = source Z
local CAT = {}
for _, n in { "building_01", "building_02", "building_03", "building_04", "building_05", "building_07", "building_08", "building_09", "building_12" } do
	table.insert(CAT, { proto = BL.Pack[n], s0 = 0.58, s1 = 0.68, weight = 3 })
end
for _, n in { "A", "B", "C", "E", "F", "G", "M" } do
	table.insert(CAT, { proto = BL.Prefab[n], s0 = 0.95, s1 = 1.1, weight = 1 })
end
for _, n in { "H", "I", "J", "K" } do
	table.insert(CAT, { proto = BL.Prefab[n], s0 = 0.8, s1 = 0.95, weight = 0.7 })
end

local function choose(maxW: number, maxD: number, tallBias: number): any?
	local options, total = {}, 0
	for _, c in CAT do
		local s = rng:NextNumber(c.s0, c.s1)
		local w = (c.proto:GetAttribute("Width") :: number) * s
		local d = (c.proto:GetAttribute("Depth") :: number) * s
		local h = (c.proto:GetAttribute("Height") :: number) * s
		if w <= maxW and d <= maxD then
			local wt = c.weight * (if h > 110 then 0.3 + 2.5 * tallBias else 1.2 - tallBias * 0.6)
			table.insert(options, { c = c, s = s, w = w, d = d, h = h, wt = wt })
			total += wt
		end
	end
	if #options == 0 then
		return nil
	end
	local r = rng:NextNumber(0, total)
	for _, o in options do
		r -= o.wt
		if r <= 0 then
			return o
		end
	end
	return options[#options]
end

local function place(o: any, base: Vector3, front: Vector3, alongX: boolean)
	local m = L.realBuilding(o.c.proto, base, front, o.s, bfolder, rng)
	local hw, hd = o.w / 2, o.d / 2
	if alongX then
		table.insert(placedBoxes, { base.X - hw, base.X + hw, base.Z - hd, base.Z + hd })
	else
		table.insert(placedBoxes, { base.X - hd, base.X + hd, base.Z - hw, base.Z + hw })
	end
	if o.c.proto:GetAttribute("Kind") == "Pack" then
		nPack += 1
	else
		nPrefab += 1
	end
	tallest = math.max(tallest, o.h)
	nParts += L.count(m)
	return m
end

-- one street edge: from a to b along `dir`, buildings' fronts facing `front`. Spread out
-- (user, 2026-10-21: "more space between buildings"): set back SETBACK studs from the
-- sidewalk, 8-18 studs between neighbours (was 1-4, flush with the sidewalk).
local SETBACK = 6
local function fillEdge(a: Vector3, dir: Vector3, length: number, front: Vector3, maxD: number, tallBias: number): number
	local cursor, deepest = rng:NextNumber(0, 6), 0
	local alongX = math.abs(dir.X) > 0.5
	while length - cursor > 28 do
		local o = choose(length - cursor, maxD - SETBACK, tallBias)
		if not o then
			break
		end
		local c = a + dir * (cursor + o.w / 2) - front * (SETBACK + o.d / 2)
		place(o, V3(c.X, 0, c.Z), front, alongX)
		deepest = math.max(deepest, o.d + SETBACK)
		cursor += o.w + rng:NextNumber(8, 18)
		L.breathe(3)
	end
	return deepest
end

local COLS, ROWS = { -420, -160, 100, 360 }, { -360, -110, 140, 390 }
local EDGE = 18 + 10 + 2 -- street half width + sidewalk + a step
local SKIP_BLOCK = { ["2,2"] = true, ["3,1"] = true } -- the park; the garage and alley block
local blocks = {}
for i = 1, 3 do
	for j = 1, 3 do
		local b = { x0 = COLS[i] + EDGE, x1 = COLS[i + 1] - EDGE, z0 = ROWS[j] + EDGE, z1 = ROWS[j + 1] - EDGE }
		table.insert(blocks, b)
		if not SKIP_BLOCK[i .. "," .. j] then
			local centre = V3((b.x0 + b.x1) / 2, 0, (b.z0 + b.z1) / 2)
			local tall = math.clamp(1 - (centre - CORE).Magnitude / 420, 0, 1)
			local halfD = (b.z1 - b.z0) / 2 - 2
			local dN = fillEdge(V3(b.x0, 0, b.z0), V3(1, 0, 0), b.x1 - b.x0, V3(0, 0, -1), halfD, tall)
			local dS = fillEdge(V3(b.x1, 0, b.z1), V3(-1, 0, 0), b.x1 - b.x0, V3(0, 0, 1), halfD, tall)
			local halfW = (b.x1 - b.x0) / 2 - 2
			local z0, z1 = b.z0 + dN + 3, b.z1 - dS - 3
			if z1 - z0 > 30 then
				fillEdge(V3(b.x0, 0, z1), V3(0, 0, -1), z1 - z0, V3(-1, 0, 0), halfW, tall)
				fillEdge(V3(b.x1, 0, z0), V3(0, 0, 1), z1 - z0, V3(1, 0, 0), halfW, tall)
			end
		end
	end
end
local function inBlock(p: Vector3, pad: number): boolean
	for _, b in blocks do
		if p.X > b.x0 - pad and p.X < b.x1 + pad and p.Z > b.z0 - pad and p.Z < b.z1 + pad then
			return true
		end
	end
	return false
end
local function overlapsPlaced(x0: number, x1: number, z0: number, z1: number): boolean
	for _, r in placedBoxes do
		if x1 > r[1] and x0 < r[2] and z1 > r[3] and z0 < r[4] then
			return true
		end
	end
	return false
end
L.insidePlaced = function(p: Vector3, pad: number): boolean
	return overlapsPlaced(p.X - pad, p.X + pad, p.Z - pad, p.Z + pad)
end

-- the old lots outside the grid's blocks: one building each, fitted to the lot
for _, b in town.Buildings:GetChildren() do
	local body, door
	for _, p in b:GetDescendants() do
		if p:IsA("BasePart") then
			if p.Name == "Body" then
				body = p
			elseif p.Name == "Door" then
				door = p
			end
		end
	end
	if body and not inBlock(body.Position, 10) then
		local front = if door then L.flat(door.Position - body.Position) else V3(0, 0, -1)
		local lv = body.CFrame:VectorToObjectSpace(front)
		local alongXlocal = math.abs(lv.X) > math.abs(lv.Z)
		local w = if alongXlocal then body.Size.Z else body.Size.X
		local d = if alongXlocal then body.Size.X else body.Size.Z
		local axis = L.flat(if alongXlocal then body.CFrame.RightVector * math.sign(lv.X) else body.CFrame.LookVector * -math.sign(lv.Z)).Unit
		local o = choose(w + 8, d + 30, 0)
		if o then
			local base = V3(body.Position.X, 0, body.Position.Z) + axis * (d / 2 - o.d / 2)
			local alongX = math.abs(axis.Z) > 0.5 -- front faces z, so the width runs along x
			local hw, hd = o.w / 2, o.d / 2
			local box = if alongX then { base.X - hw, base.X + hw, base.Z - hd, base.Z + hd } else { base.X - hd, base.X + hd, base.Z - hw, base.Z + hw }
			local homeHit = false
			for _, r in HOME_CLEAR do
				if box[2] > r[1] and box[1] < r[2] and box[4] > r[3] and box[3] < r[4] then
					homeHit = true
				end
			end
			if not overlapsPlaced(box[1], box[2], box[3], box[4]) and not homeHit then
				place(o, base, axis, alongX)
			end
		end
	end
	b:Destroy()
end
table.insert(report, string.format("buildings: %d City Building Pack + %d Modular Kit prefabs, %d parts, tallest %d", nPack, nPrefab, nParts, tallest))

----------------------------------------------------------------------------------------
-- 5. street lamps (replace the old lamps where they stood), pines and bushes
----------------------------------------------------------------------------------------
local lampsF = L.folder(cityF, "StreetLamps")
local nLamps = 0
for _, lamp in town.StreetProps:GetChildren() do
	local cf = lamp:GetBoundingBox()
	local gnd = V3(cf.X, TOP + 0.2, cf.Z)
	local q = RN.nearestOnRoad(gnd)
	local inward = L.flat(q - gnd)
	if inward.Magnitude < 1 then
		inward = V3(0, 0, 1)
	end
	L.lamp(lampsF, gnd, inward, { height = 20, arm = 6, color = C.LampCool, light = nLamps % 2 == 0, range = 46 })
	nLamps += 1
	lamp:Destroy()
end
local green = L.folder(cityF, "Greenery")
local pines = 0
local function placePine(pos: Vector3, scale: number, parent: Instance)
	local proto = if rng:NextNumber() < 0.6 then FALL.Tree1 else FALL.Tree3
	L.fallTree(proto, pos, rng, scale, parent)
	pines += 1
end
for _, folderName in { "Greenery", "Park" } do
	for _, m in town[folderName]:GetChildren() do
		local mcf = if m:IsA("Model") then m:GetBoundingBox() elseif m:IsA("BasePart") then m.CFrame else CFrame.identity
		if mcf.Z > 425 and (m.Name == "Tree" or m.Name == "Bush") then
			m:Destroy() -- south of the grid is the Home district (home.lua plants its own)
		elseif L.insidePlaced(mcf.Position, 6) then
			m:Destroy() -- a building stands here now
		elseif m.Name == "Tree" then
			local cf, size = m:GetBoundingBox()
			placePine(V3(cf.X, cf.Y - size.Y / 2, cf.Z), rng:NextNumber(0.65, 0.85), green)
			m:Destroy()
		elseif m.Name == "Bush" then
			local cf, size = m:GetBoundingBox()
			L.fallTree(FALL.Bush, V3(cf.X, cf.Y - size.Y / 2, cf.Z), rng, rng:NextNumber(1.2, 1.6), green)
			m:Destroy()
		end
	end
end
table.insert(report, string.format("street lamps %d (half lit), pines %d", nLamps, pines))

----------------------------------------------------------------------------------------
-- 6. the park: pond, leafy lawns, gazebo
----------------------------------------------------------------------------------------
for _, p in town.Park:GetDescendants() do
	if p:IsA("BasePart") then
		if p.Name == "Bloom" or p.Name == "LilyPad" then
			p:Destroy()
		elseif p.Name == "Soil" or p.Material == MAT.Grass or p.Material == MAT.LeafyGrass then
			p.Material = MAT.Ground -- not Grass: the DP Grass override tinted the leaf colour magenta
			p.MaterialVariant = ""
			p.Color = Color3.fromRGB(104, 84, 58)
		elseif p.Name == "Rim" or p.Name == "PondRim" then
			p.Material = MAT.Brick
			p.MaterialVariant = L.MV.Stone
			p.Color = C.Concrete
		elseif p.Name == "PondHole" then
			p.Color = Color3.fromRGB(40, 60, 76)
		elseif p.Name == "PondWater" then
			p.Material = MAT.Glass
			p.MaterialVariant = ""
			p.Color = C.Water
			p.Transparency = 0.15
			p.Reflectance = 0.35
		elseif p.Name == "Path" then
			p.Material = MAT.Cobblestone
			p.MaterialVariant = L.MV.Path
			p.Color = C.Sidewalk
		elseif p.Name == "Roof" then
			p.Material = MAT.Metal
			p.MaterialVariant = L.MV.MetalSheet
			p.Color = C.DarkMetal
		elseif p.Name == "Post" or p.Name == "GazeboFloor" or p.Name == "Bench" then
			p.Material = MAT.Wood
			p.MaterialVariant = L.MV.Spruce
			p.Color = Color3.fromRGB(96, 74, 58)
		end
	end
end
for _, bed in town.Park:GetChildren() do
	if bed.Name == "FlowerBed" then
		local cf = bed:GetBoundingBox()
		L.fallTree(FALL.Bush, V3(cf.X, 0.4, cf.Z), rng, 1.4, green)
		bed:Destroy()
	end
end
-- warm path lamps around the pond (low posts)
for k = 0, 5 do
	local a = k / 6 * math.pi * 2
	local p = V3(-90 + math.cos(a) * 40, 0.3, -40 + math.sin(a) * 40)
	L.lamp(green, p, V3(-90, 0, -40) - p, { height = 11, arm = 2, color = C.Lamp, light = k % 2 == 0, range = 30, brightness = 1.2, name = "ParkLamp" })
end

-- 7. move into place
for _, m in town.Roads:GetChildren() do
	m.Parent = roadsCity
end
town.Park.Parent = cityF
town:Destroy()
-- street markings painted on the asphalt (L.paintPart: SurfaceGui strokes, the line parts go;
-- user, 2026-10-20: "make street lines painted not parts on top of road")
do
	local painted = 0
	for i, m in marks do
		if m[1].Parent then
			painted += L.paintPart(m[1], m[2])
		end
		if i % 150 == 0 then
			task.wait()
		end
	end
	table.insert(report, string.format("street markings: %d template line parts -> %d painted strokes", #marks, painted))
end

----------------------------------------------------------------------------------------
-- Sidewalk cuts (driveways): split Sidewalk parts across a box and pave the gap.
----------------------------------------------------------------------------------------
local function cutSidewalk(x0: number, x1: number, z0: number, z1: number)
	-- (2026-10-21: in the sidewalk's own frame. The template's street sidewalks are rotated
	-- parts; cutting them on world axes made 100-stud slabs that ran across the block, under
	-- the parking garage and out into the street.)
	for _, p in roadsCity:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Sidewalk" then
			local cf, s = p.CFrame, p.Size
			-- the cut box's corners in the part's frame
			local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, c in { V3(x0, cf.Y, z0), V3(x1, cf.Y, z0), V3(x0, cf.Y, z1), V3(x1, cf.Y, z1) } do
				local q = cf:PointToObjectSpace(c)
				lo, hi = lo:Min(q), hi:Max(q)
			end
			local alongX = s.X > s.Z
			local half = if alongX then s.X / 2 else s.Z / 2
			local a0, a1 = if alongX then lo.X else lo.Z, if alongX then hi.X else hi.Z -- along
			local b0, b1 = if alongX then lo.Z else lo.X, if alongX then hi.Z else hi.X -- across
			local w = if alongX then s.Z / 2 else s.X / 2
			if a1 > -half and a0 < half and b1 > -w and b0 < w then
				local pieces = {}
				if a0 > -half then
					table.insert(pieces, { -half, a0 })
				end
				if a1 < half then
					table.insert(pieces, { a1, half })
				end
				local function piece(u0: number, u1: number, props: BasePart?)
					local mid, len = (u0 + u1) / 2, u1 - u0
					local off = if alongX then V3(mid, 0, 0) else V3(0, 0, mid)
					local size = if alongX then V3(len, s.Y, s.Z) else V3(s.X, s.Y, len)
					return cf * CFrame.new(off), size
				end
				for _, pc in pieces do
					local c = p:Clone()
					c.CFrame, c.Size = piece(pc[1], pc[2])
					c.Parent = p.Parent
				end
				local dcf, dsize = piece(math.max(a0, -half), math.min(a1, half))
				L.part({ Name = "Driveway", Size = V3(dsize.X, TOP, dsize.Z), CFrame = dcf - V3(0, cf.Y - TOP / 2, 0), Material = MAT.Asphalt, MaterialVariant = L.MV.Asphalt, Color = C.Asphalt, Parent = p.Parent })
				p:Destroy()
			end
		end
	end
end

----------------------------------------------------------------------------------------
-- Premiere venue plaza (north of the city, gate VG). The Cinematic's stage set goes on
-- StageAnchor: centre of the deck at ground level, LookVector toward the audience and the
-- exit street (+Z). It needs ~120 x 100 clear; the getaway leaves along the anchor's
-- -RightVector (+X) onto the venue drive (x = 65) -> VG -> V1 -> IntroExit.
----------------------------------------------------------------------------------------
do
	local PLAZA_TOP = 0.3
	L.part({ Name = "Plaza", Size = V3(270, 1, 225), CFrame = CF(-25, PLAZA_TOP - 0.5, -592.5), Material = MAT.Cobblestone, MaterialVariant = L.MV.Path, Color = Color3.fromRGB(176, 182, 192), Parent = venue })
	for k = -5, 5 do
		L.deco({ Name = "Band", Size = V3(1.5, 0.06, 225), CFrame = CF(-25 + k * 24, PLAZA_TOP + 0.03, -592.5), Material = MAT.SmoothPlastic, Color = Color3.fromRGB(70, 74, 82), Parent = venue })
	end
	local anchor = L.zone({ Name = "StageAnchor", Size = V3(4, 1, 4), CFrame = CFrame.lookAt(V3(-30, PLAZA_TOP, -640), V3(-30, PLAZA_TOP, -600)), Parent = venue })
	anchor:SetAttribute("Note", "Stage deck centre; LookVector to the audience/exit street; getaway along -RightVector")
	-- light masts around the plaza edge (outside the 120 x 100 set and the drive lane)
	local masts = { { -150, -700 }, { -150, -620 }, { -150, -540 }, { 103, -700 }, { 103, -540 }, { -110, -500 } }
	for i, p in masts do
		local gnd = V3(p[1], PLAZA_TOP, p[2])
		L.lamp(venue, gnd, V3(-30, 0, -620) - gnd, { height = 30, arm = 4, color = if i % 2 == 0 then C.LampCool else C.Lamp, light = true, range = 70, brightness = 2, name = "LightMast" })
	end
	for _, z in { -690, -650, -610, -570, -530 } do
		L.fallTree(if z % 20 == 10 then FALL.Tree1 else FALL.Tree3, V3(-140, PLAZA_TOP, z + 20), rng, rng:NextNumber(0.85, 1.05), venue)
	end
	-- the Roadster showroom behind the stage: a long black glass hall, lit inside
	local hall = L.building(venue, CFrame.lookAt(V3(-40, 0, -742), V3(-40, 0, -600)), 150, 40, 48, rng, { style = "glass", lit = 0.5, crown = true, name = "Showroom" })
	hall:SetAttribute("Note", "backdrop behind the premiere stage")
	table.insert(report, "Venue parts " .. L.count(venue))
end

----------------------------------------------------------------------------------------
-- Police HQ (east of the north connector, at x 380..560, z -650..-425)
----------------------------------------------------------------------------------------
do
	local hq = L.model(cityF, "PoliceHQ")
	L.part({ Name = "Lot", Size = V3(180, 1, 225), CFrame = CF(470, 0.3 - 0.5, -537.5), Material = MAT.Asphalt, MaterialVariant = L.MV.Asphalt, Color = C.Asphalt, Parent = hq })
	for k = 0, 6 do
		L.paintPart(L.deco({ Name = "Stall", Size = V3(22, 0.06, 0.5), CFrame = CF(415, 0.33, -620 + k * 16), Material = MAT.SmoothPlastic, Color = C.LineWhite, Parent = hq })) -- painted, no part
	end
	local b = CF(500, 0, -585)
	local body = L.part({ Name = "Body", Size = V3(100, 34, 70), CFrame = b * CF(0, 17, 0), Material = MAT.Brick, MaterialVariant = L.MV.Bricks, Color = Color3.fromRGB(70, 72, 78), Parent = hq })
	L.tag(body, "RideWall") -- the car can drive on its walls (ridewalls.lua stores the faces)
	L.deco({ Name = "GlassBand", Size = V3(100.4, 8, 70.4), CFrame = b * CF(0, 22, 0), Material = MAT.Glass, Color = Color3.fromRGB(40, 48, 58), Reflectance = 0.25, Parent = hq })
	local roof = L.part({ Name = "Roof", Size = V3(104, 2, 74), CFrame = b * CF(0, 35, 0), Material = MAT.Concrete, Color = C.DarkMetal, Parent = hq })
	L.snowTop(roof, hq, 1)
	L.part({ Name = "Entrance", Size = V3(4, 14, 30), CFrame = b * CF(-51, 7, 0), Material = MAT.Glass, Color = Color3.fromRGB(40, 48, 58), Reflectance = 0.25, Parent = hq })
	local canopy = L.part({ Name = "Canopy", Size = V3(14, 1.2, 40), CFrame = b * CF(-57, 15, 0), Material = MAT.Metal, Color = C.DarkMetal, Parent = hq })
	L.snowTop(canopy, hq)
	for k = 0, 9 do
		L.sign({ Name = "LightBar", Size = V3(0.8, 1.6, 7), CFrame = b * CF(-52.4, 31, -31.5 + k * 7), Color = if k % 2 == 0 then C.Red else C.Police, Parent = hq })
	end
	L.part({ Name = "Mast", Size = V3(2, 40, 2), CFrame = b * CF(30, 56, 20), Material = MAT.Metal, Color = C.Metal, Parent = hq })
	L.sign({ Name = "MastLight", Size = V3(2.6, 2, 2.6), CFrame = b * CF(30, 77, 20), Color = C.Red, Parent = hq })
	for _, z in { -610, -530, -460 } do
		L.lamp(hq, V3(392, 0.3, z), V3(1, 0, 0), { height = 20, arm = 5, light = z == -530, range = 50 })
	end
	table.insert(report, "PoliceHQ parts " .. L.count(hq))
	local _ = body
end

----------------------------------------------------------------------------------------
-- Parking garage (hideout, block C1-D1-C2-D2) and the nightlife alley beside it
----------------------------------------------------------------------------------------
do
	local g = L.model(cityF, "ParkingGarage")
	local X0, X1, Z0, Z1 = 140, 270, -320, -150
	local L1, L2 = 14.4, 28.4
	local deck = { Material = MAT.Concrete, MaterialVariant = L.MV.OldConcrete, Color = Color3.fromRGB(96, 98, 104), Parent = g }
	local function slab(x0, x1, z0, z1, top, name)
		local p = table.clone(deck)
		p.Name = name
		p.Size = V3(x1 - x0, 1.2, z1 - z0)
		p.CFrame = CF((x0 + x1) / 2, top - 0.6, (z0 + z1) / 2)
		return L.part(p)
	end
	slab(X0, X1, Z0, Z1, TOP, "Ground")
	slab(X0, 228, Z0, Z1, L1, "Level1")
	slab(256, X1, Z0, Z1, L1, "Level1")
	slab(228, 256, Z0, -270, L1, "Level1")
	slab(182, X1, Z0, Z1, L2, "Level2")
	slab(X0, 154, Z0, Z1, L2, "Level2")
	slab(154, 182, -160, Z1, L2, "Level2")
	slab(154, 182, Z0, -270, L2, "Level2")
	local rampP = { Name = "Ramp", Material = MAT.Concrete, MaterialVariant = L.MV.OldConcrete, Color = Color3.fromRGB(88, 90, 96), Parent = g }
	L.beam(V3(242, TOP, -160), V3(242, L1, -270), 28, 1.2, Vector3.yAxis, rampP, 0.6)
	L.beam(V3(168, L1, -270), V3(168, L2, -160), 28, 1.2, Vector3.yAxis, rampP, 0.6)
	for _, x in { X0 + 1.5, 205, X1 - 1.5 } do
		for _, z in { Z0 + 1.5, -235, Z1 - 1.5 } do
			L.part({ Name = "Column", Size = V3(3, L2, 3), CFrame = CF(x, L2 / 2, z), Material = MAT.Concrete, Color = C.Concrete, Parent = g })
		end
	end
	local wallP = { Name = "Wall", Material = MAT.Concrete, MaterialVariant = L.MV.DarkConcrete, Color = Color3.fromRGB(52, 54, 60), Parent = g }
	local function wall(x0, x1, z0, z1, y0, y1)
		local p = table.clone(wallP)
		p.Size = V3(x1 - x0, y1 - y0, z1 - z0)
		p.CFrame = CF((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		return L.part(p)
	end
	wall(X0, X1, Z0 - 1, Z0, 0, L1 - 1.2)
	wall(X0 - 1, X0, Z0, Z1, 0, L1 - 1.2)
	wall(X1, X1 + 1, Z0, Z1, 0, L2 + 3.5)
	for _, top in { L1, L2 } do
		L.snowTop(wall(X0, X1, Z0 - 1, Z0, top, top + 3.5), g)
		L.snowTop(wall(X0 - 1, X0, Z0, Z1, top, top + 3.5), g)
		L.snowTop(wall(X0, X1, Z1, Z1 + 1, top, top + 3.5), g)
		L.lens({ Name = "StripLight", Size = V3(X1 - X0, 0.5, 0.5), CFrame = CF((X0 + X1) / 2, top - 1.6, Z1 + 1.3), Color = C.LampCool, Transparency = 0.2, Parent = g })
	end
	-- ceiling lights inside (one per level)
	for _, y in { L1 - 1.4, L2 - 1.4 } do
		local lp = L.lens({ Name = "CeilingLight", Size = V3(40, 0.3, 1.2), CFrame = CF(205, y, -235), Color = C.LampCool, Parent = g })
		local pl = Instance.new("PointLight")
		pl.Range, pl.Brightness, pl.Color, pl.Shadows = 45, 1.2, C.LampCool, false
		pl.Parent = lp
	end
	wall(X0, 196, Z1, Z1 + 1, 0, 3)
	L.sign({ Name = "Blade", Size = V3(1, 26, 6), CFrame = CF(X0 + 3, 16, Z1 + 3.5), Color = C.Police, Parent = g })
	cutSidewalk(196, 262, -140, -126)
	L.part({ Name = "Apron", Size = V3(66, TOP, 12), CFrame = CF(229, TOP / 2, -144), Material = MAT.Asphalt, MaterialVariant = L.MV.Asphalt, Color = C.Asphalt, Parent = g })
	table.insert(report, "ParkingGarage parts " .. L.count(g))

	-- the alley: 16 wide between the garage and a row of narrow bars and clubs
	local a = L.model(cityF, "Alley")
	L.part({ Name = "AlleyFloor", Size = V3(18, TOP, 194), CFrame = CF(290, TOP / 2, -235), Material = MAT.Asphalt, MaterialVariant = L.MV.WornAsphalt, Color = Color3.fromRGB(36, 38, 42), Parent = a })
	L.part({ Name = "AlleyWall", Size = V3(9, 22, 194), CFrame = CF(275.5, 11, -235), Material = MAT.Brick, MaterialVariant = L.MV.RedBricks, Color = Color3.fromRGB(96, 70, 62), Parent = a })
	local shops = { { -322, -262 }, { -258, -200 }, { -196, -140 } }
	for i, s in ipairs(shops) do
		local h = 26 + i * 6
		L.building(a, CFrame.lookAt(V3(315, 0, (s[1] + s[2]) / 2), V3(0, 0, (s[1] + s[2]) / 2)), s[2] - s[1], 32, h, rng, { style = "block", lit = 0.45, name = "Club" })
		L.sign({ Name = "Sign", Size = V3(0.6, 0.8, s[2] - s[1] - 8), CFrame = CF(298.4, 11, (s[1] + s[2]) / 2), Color = ({ Color3.fromRGB(255, 90, 180), C.Cyan, C.Red })[i], Transparency = 0.1, Parent = a })
	end
	cutSidewalk(281, 299, -345, -330)
	cutSidewalk(281, 299, -140, -126)
	table.insert(report, "Alley parts " .. L.count(a))
end

----------------------------------------------------------------------------------------
-- Sidewalk tidy (2026-10-21, user: "the sidewalk has a lot of clipping issues"):
--   * the 4-lane boulevards (North at D1, East at D2) are wider than the 36 x 36 city
--     intersections: their footprint is cut out of the sidewalks and corner pieces, so no
--     kerb sits in an outer lane
--   * corner pieces sit 0.03 above the sidewalks they overlap (no z-fighting)
--   * sidewalk slabs that overlap (end to end, or at block corners) are trimmed back to meet
----------------------------------------------------------------------------------------
local tidy = { boulevard = 0, corners = 0, trimmed = 0 }
do
	local CITYN = {}
	for _, c in { "A", "B", "C", "D" } do
		for r = 1, 4 do
			CITYN[c .. r] = true
		end
	end
	for _, ch in RN.Chains do
		if ch.width > 36 then
			for _, e in { { 1, 2 }, { #ch.nodes, #ch.nodes - 1 } } do
				local nm = ch.nodes[e[1]]
				if CITYN[nm] then
					local a, b = RN.Nodes[nm], RN.Nodes[ch.nodes[e[2]]]
					local d = L.flat(b - a).Unit
					local far = a + d * 40
					local hw = ch.width / 2 + 0.5
					local side = d:Cross(Vector3.yAxis) * hw
					local p1, p2 = a + side, far - side
					local x0, x1 = math.min(p1.X, p2.X, a.X - side.X, far.X + side.X), math.max(p1.X, p2.X, a.X - side.X, far.X + side.X)
					local z0, z1 = math.min(p1.Z, p2.Z, a.Z - side.Z, far.Z + side.Z), math.max(p1.Z, p2.Z, a.Z - side.Z, far.Z + side.Z)
					-- only beyond the intersection's own 36 x 36 square
					cutSidewalk(x0, x1, z0, z1)
					for _, q in roadsCity:GetDescendants() do
						if q:IsA("BasePart") and (q.Name == "Corner" or q.Name == "Curb") then
							local qp = q.Position
							if qp.X > x0 - q.Size.Magnitude / 2 and qp.X < x1 + q.Size.Magnitude / 2 and qp.Z > z0 - q.Size.Magnitude / 2 and qp.Z < z1 + q.Size.Magnitude / 2 then
								-- is any of it inside the boulevard footprint?
								local lp = CFrame.lookAt(a, far):PointToObjectSpace(qp)
								if math.abs(lp.X) < hw + q.Size.Magnitude / 2 - 1 and -lp.Z > 18 - q.Size.Magnitude / 2 and -lp.Z < 40 then
									q:Destroy()
									tidy.boulevard += 1
								end
							end
						end
					end
				end
			end
		end
	end
	for _, q in roadsCity:GetDescendants() do
		if q:IsA("BasePart") and q.Name == "Corner" then
			q.CFrame += V3(0, 0.03, 0)
			tidy.corners += 1
		end
	end
	-- end-to-end overlaps between sidewalk slabs (same direction, side by side on one line)
	local walks = {}
	for _, q in roadsCity:GetDescendants() do
		if q:IsA("BasePart") and q.Name == "Sidewalk" then
			table.insert(walks, q)
		end
	end
	for i, p in walks do
		if p.Parent then
			local cf, s = p.CFrame, p.Size
			local alongX = s.X > s.Z
			local half = if alongX then s.X / 2 else s.Z / 2
			local w = if alongX then s.Z / 2 else s.X / 2
			for j = i + 1, #walks do
				local q = walks[j]
				if q.Parent then
					local lq = cf:ToObjectSpace(q.CFrame)
					local qs = q.Size
					-- q's extent in p's frame
					local qx = math.abs(lq.RightVector.X) * qs.X / 2 + math.abs(lq.LookVector.X) * qs.Z / 2
					local qz = math.abs(lq.RightVector.Z) * qs.X / 2 + math.abs(lq.LookVector.Z) * qs.Z / 2
					local qa, qw = if alongX then lq.Position.X else lq.Position.Z, if alongX then lq.Position.Z else lq.Position.X
					local qha, qhw = if alongX then qx else qz, if alongX then qz else qx
					local lateral = math.abs(qw) < w + qhw - 0.5
					local overlap = math.min(half, qa + qha) - math.max(-half, qa - qha)
					if lateral and overlap > 0.05 and math.abs(lq.Position.Y) < 0.2 then
						-- end to end on one line, or meeting at a block corner: shorten p at the end
						-- q covers (only when the overlap is at p's end, never through its middle)
						local atEnd = (qa + qha >= half - 0.5) or (qa - qha <= -half + 0.5)
						if atEnd and overlap < half * 2 - 1 then
							local newHalf = half - overlap / 2
							local shift = if qa > 0 then -overlap / 2 else overlap / 2
							local off = if alongX then V3(shift, 0, 0) else V3(0, 0, shift)
							p.CFrame = cf * CFrame.new(off)
							p.Size = if alongX then V3(newHalf * 2, s.Y, s.Z) else V3(s.X, s.Y, newHalf * 2)
							cf, s, half = p.CFrame, p.Size, newHalf
							tidy.trimmed += 1
						end
					end
				end
			end
		end
	end
end
table.insert(report, string.format("sidewalk tidy: %d corner/kerb pieces cleared from the boulevards, %d corners lifted, %d overlapping slabs trimmed", tidy.boulevard, tidy.corners, tidy.trimmed))

local s = L.sanitize(cityF)
L.sanitize(roadsCity)
L.sanitize(venue)
table.insert(report, string.format("sanitize: faces %d, decals %d, scripts %d", s.faces, s.decals, s.scripts))
table.insert(report, string.format("parts: Downtown %d, Roads.City %d, Venue %d", L.count(cityF), L.count(roadsCity), L.count(venue)))
return table.concat(report, "\n")
