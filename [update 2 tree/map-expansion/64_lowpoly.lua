-- map-expansion/64_lowpoly.lua: ONE-PART TOWERS FROM THE USER'S CITY KIT ON A CITY'S EMPTY LOTS (the user, 2026-11-21:
-- "use assets in \"103067503889697\"", and an hour later: "you used referenced low poly kit too?"). The kit (Creator
-- Store 103067503889697 "Massive Low Poly City Kit", 0 scripts, in ServerStorage.MXKitIntake.Intake_LowPolyCityKit) is a
-- city-builder's set of 4 .. 24 stud tiles: each building ONE MeshPart with box collision. Only two mesh families
-- render right with the kit's texture (seen in stills\lowpoly_kit_towers_x12.jpg): CityBuildings_SC_Bld_<nn>_* (towers)
-- and CityBuildings_SPW_Urban_Bldg_<nn>* (city blocks); its houses, shops and mall (CityBuildings2_*, *Fixes_*) come out
-- with rainbow smears and are NOT used. A tower is scaled x8 .. x14 onto a lot of the grid's box that holds nothing:
-- no part from 4 over the ground up (buildings, palms, lamps, poles) and no road, sidewalk or pad under it.
--   C.run("64_lowpoly.lua", mode, tag)   mode "dry" | "apply" | "undo"; tag = a grid's tag ("J", "C", ...);
--   owns Map.MXBuildings.LowPoly<tag> and (made once) ServerStorage.MXKit.LowPoly.
local C, mode, tag = ...
assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
assert(type(tag) == "string", "arg: a grid's tag")
local map = C.map
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local SS = game:GetService("ServerStorage")
local NAME = "LowPoly" .. tag
local root = L.folder(map, "MXBuildings")
if mode == "undo" or (mode == "apply" and root:FindFirstChild(NAME)) then
	C.waypoint("Before MX low poly towers (" .. mode .. ")")
	local f = root:FindFirstChild(NAME)
	if f then f:Destroy() end
	if mode == "undo" then
		C.waypoint("MX low poly towers (undo)")
		return if f then "Map.MXBuildings." .. NAME .. " removed" else "nothing to remove"
	end
end
local grid
for _, g in W.Grids or {} do
	if g.tag == tag then grid = g end
end
assert(grid and grid.box, "no grid with a box for tag " .. tag)
local STYLES = {
	-- (want = towers at most; foot = the footprint's longer side in studs; maxH; prefer = a word in the mesh's name that
	-- is taken twice as often; tint multiplies the kit's texture)
	J = { want = 70, foot = { 70, 110 }, maxH = 430, prefer = "Dark", tint = Color3.fromRGB(205, 200, 225), step = 64 },
	C = { want = 50, foot = { 56, 84 }, maxH = 210, prefer = "Bright", tint = Color3.fromRGB(255, 246, 232), step = 60 },
}
local S = STYLES[tag] or { want = 20, foot = { 50, 70 }, maxH = 150, prefer = "Brown", tint = Color3.new(1, 1, 1), step = 70 }

-- the prototypes: one MeshPart per mesh of the two clean families
local function clean(name: string): boolean
	return string.match(name, "^Meshes/CityBuildings_SC_Bld_%d+") ~= nil or string.match(name, "^Meshes/CityBuildings_SPW_Urban_Bldg_%d+") ~= nil
end
local kit = SS:FindFirstChild("MXKit")
local store = kit and kit:FindFirstChild("LowPoly")
local protos = {}
if store then
	protos = store:GetChildren()
else
	local intake = SS.MXKitIntake.Intake_LowPolyCityKit
	local seen = {}
	for _, q in intake:GetDescendants() do
		if q:IsA("MeshPart") and q.TextureID ~= "" and clean(q.Name) and not seen[q.MeshId] then
			seen[q.MeshId] = true
			table.insert(protos, q)
		end
	end
	if mode == "apply" then
		store = Instance.new("Folder")
		store.Name = "LowPoly"
		local made = {}
		for i, q in protos do
			local c = q:Clone()
			for _, d in c:GetChildren() do d:Destroy() end
			c.Name = string.gsub(q.Name, "^Meshes/CityBuildings_", "")
			c.CFrame = q.CFrame.Rotation
			c.Anchored, c.CanTouch, c.Locked = true, false, false
			c.Parent = store
			made[i] = c
		end
		store.Parent = kit or L.folder(SS, "MXKit")
		protos = made
	end
end
assert(#protos > 20, "too few clean prototypes: " .. #protos)
table.sort(protos, function(a, b) return a.Name < b.Name end)

-- a prototype's box in the world when stood upright as the kit has it
local function extents(p: MeshPart): Vector3
	local r, s = p.CFrame.Rotation, p.Size
	local x = math.abs(r.XVector.X) * s.X + math.abs(r.YVector.X) * s.Y + math.abs(r.ZVector.X) * s.Z
	local y = math.abs(r.XVector.Y) * s.X + math.abs(r.YVector.Y) * s.Y + math.abs(r.ZVector.Y) * s.Z
	local z = math.abs(r.XVector.Z) * s.X + math.abs(r.YVector.Z) * s.Y + math.abs(r.ZVector.Z) * s.Z
	return V3(x, y, z)
end
local rng = Random.new(64021 + string.byte(tag))
local x0, x1 = math.min(grid.box[1], grid.box[3]), math.max(grid.box[1], grid.box[3])
local z0, z1 = math.min(grid.box[2], grid.box[4]), math.max(grid.box[2], grid.box[4])
local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = {}
local plan, placed, why, lowNames = {}, {}, { road = 0, high = 0, low = 0, slope = 0, own = 0, shore = 0, small = 0 }, {}
local cands = {}
for x = x0 + 40, x1 - 40, S.step do
	for z = z0 + 40, z1 - 40, S.step do
		table.insert(cands, { x + rng:NextNumber(-8, 8), z + rng:NextNumber(-8, 8) })
	end
end
for i = #cands, 2, -1 do
	local j = rng:NextInteger(1, i)
	cands[i], cands[j] = cands[j], cands[i]
end
for _, c in cands do
	if #plan >= S.want then break end
	local x, z = c[1], c[2]
	-- a prototype, its scale and its quarter turn
	local p = protos[rng:NextInteger(1, #protos)]
	if not string.find(p.Name, S.prefer, 1, true) and rng:NextNumber() < 0.5 then p = protos[rng:NextInteger(1, #protos)] end
	local e = extents(p)
	local s = math.clamp(rng:NextNumber(S.foot[1], S.foot[2]) / math.max(e.X, e.Z), 8, 14)
	if e.Y * s > S.maxH then s = S.maxH / e.Y end
	local turn = rng:NextInteger(0, 3)
	local w, d = e.X * s, e.Z * s
	if turn % 2 == 1 then w, d = d, w end
	if math.max(w, d) < 40 then
		why.small += 1
		continue
	end
	if W.sdf(x, z) > -60 then
		why.shore += 1
		continue
	end
	if W.roadGap(x, z) < math.max(w, d) / 2 + 10 then
		why.road += 1
		continue
	end
	local hs = { W.height(x, z), W.height(x - w / 2, z - d / 2), W.height(x + w / 2, z - d / 2), W.height(x - w / 2, z + d / 2), (W.height(x + w / 2, z + d / 2)) }
	local lo, hi = math.min(table.unpack(hs)), math.max(table.unpack(hs))
	if hi - lo > 2.5 then
		why.slope += 1
		continue
	end
	local clash = false
	for _, r in placed do
		if math.abs(r.x - x) < (r.w + w) / 2 + 14 and math.abs(r.z - z) < (r.d + d) / 2 + 14 then clash = true break end
	end
	if clash then
		why.own += 1
		continue
	end
	if #workspace:GetPartBoundsInBox(CFrame.new(x, hi + 154, z), V3(w + 18, 300, d + 18), params) > 0 then
		why.high += 1
		continue
	end
	local low = workspace:GetPartBoundsInBox(CFrame.new(x, hi + 1.5, z), V3(w + 6, 5, d + 6), params)
	if #low > 0 then
		why.low += 1
		lowNames[low[1].Name] = (lowNames[low[1].Name] or 0) + 1
		continue
	end
	table.insert(placed, { x = x, z = z, w = w, d = d })
	table.insert(plan, { p = p, s = s, turn = turn, x = x, z = z, y = lo, w = w, d = d, h = e.Y * s })
end
local tall, sumH = 0, 0
for _, q in plan do
	tall = math.max(tall, q.h)
	sumH += q.h
end
local lows = {}
for n, ct in lowNames do table.insert(lows, n .. " x" .. ct) end
local head = ("%s: %d towers of %d prototypes on %d spots tried (want %d); height mean %.0f, tallest %.0f; refused: road %d, something standing %d, something low %d (%s), slope %d, shore %d, own %d, small %d"):format(
	NAME, #plan, #protos, #cands, S.want, if #plan > 0 then sumH / #plan else 0, tall, why.road, why.high, why.low, table.concat(lows, ", "), why.slope, why.shore, why.own, why.small)
if mode == "dry" then return "DRY RUN (nothing built)\n" .. head end

C.waypoint("Before MX low poly towers " .. NAME)
local f = Instance.new("Folder")
f.Name = NAME
f:SetAttribute("MX", true)
for i, q in plan do
	local c = q.p:Clone()
	c.Name = ("%s_%03d"):format(tag, i)
	c.Size = q.p.Size * q.s
	c.Color = S.tint
	-- (sunk 1.5 into the ground so no slope shows under an edge)
	c.CFrame = CFrame.new(q.x, q.y - 1.5 + q.h / 2, q.z) * CFrame.Angles(0, q.turn * math.pi / 2, 0) * q.p.CFrame.Rotation
	c.Anchored, c.CanCollide, c.CanTouch, c.CanQuery, c.CastShadow = true, true, false, true, true
	c:SetAttribute("MX", true)
	c:SetAttribute("Height", q.h)
	c:SetAttribute("Source", q.p.Name)
	c.Parent = f
end
f.Parent = root
C.waypoint("MX low poly towers " .. NAME)
return head
