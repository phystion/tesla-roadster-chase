-- map-expansion/59_fun.lua: THINGS TO DO BESIDE THE NEW HIGHWAYS (the user, 2026-11-21: "what about the open space,
-- what about the loops, and the fun things , and jumps we said we were going to add, why so empty near roads"; "and the
-- boosts too, use what we have"). The game's own stunt pieces (Map.StuntPark, Map.CityStunts, Map.MidPark: loops, jump
-- ramps, half pipes, the bowl, wall-ride tunnels; their Stick / Ramp / RideWall / NightLight / Breakable tags come with
-- the copy) set down on level ground beside the region's open highways, and the game's ground boost (Map.LoopBoosts'
-- BoostPad, tag RaceBoost) laid on the highways' decks, one for each direction, every BOOST_EVERY studs.
-- Written directly by the planning session under the user's deadline. New pieces of the land's own are a later job.
--   C.run("59_fun.lua", mode)   mode "dry" | "apply" | "undo"; owns Map.MXLand.Fun<tag>. Progress: _G.MX_Fun.
local C, mode = ...
assert(mode == "dry" or mode == "apply" or mode == "undo", "mode: dry | apply | undo")
local map = C.map
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local NAME = "Fun" .. tostring(W.tag)
local land = L.folder(map, "MXLand")
if mode ~= "dry" then
	C.waypoint("Before MX fun spots (" .. mode .. ")")
	local f = land:FindFirstChild(NAME)
	if f then f:Destroy() end
	if mode == "undo" then return "Map.MXLand." .. NAME .. " removed" end
end
local SP, CST, MID = map:FindFirstChild("StuntPark"), map:FindFirstChild("CityStunts"), map:FindFirstChild("MidPark")
-- what is copied, how often, and the least clear ground it wants round it
local WANT = {
	{ SP and SP:FindFirstChild("Loop"), 3 }, { CST and CST:FindFirstChild("PlazaLoop"), 2 }, { SP and SP:FindFirstChild("Ramps"), 3 },
	{ SP and SP:FindFirstChild("HalfPipe"), 2 }, { SP and SP:FindFirstChild("WallRideTunnel"), 2 }, { SP and SP:FindFirstChild("Bowl"), 2 },
	{ MID and MID:FindFirstChild("JumpLane"), 2 }, { CST and CST:FindFirstChild("BeachStunts"), 1 }, { CST and CST:FindFirstChild("IndustrialStunts"), 1 },
}
local BOOST_EVERY, APART, NEAR_ROAD = 1500, 900, 520
local OLD = { x0 = -2700, x1 = 4000, z0 = -1900, z1 = 2700 } -- the old map: nothing new is set down in it
local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Include
rp.FilterDescendantsInstances = { workspace.Terrain }
rp.IgnoreWater = true
local function ground(x: number, z: number): (number, Enum.Material?)
	local hit = workspace:Raycast(V3(x, 700, z), V3(0, -1400, 0), rp)
	return if hit then hit.Position.Y else -99, if hit then hit.Material else nil
end
local function boxOf(inst: Instance): (CFrame, Vector3)
	if inst:IsA("Model") then return inst:GetBoundingBox() end
	local lo, hi = V3(math.huge, math.huge, math.huge), V3(-math.huge, -math.huge, -math.huge)
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			local p, h = d.Position, d.Size / 2
			local r = math.max(h.X, h.Y, h.Z)
			lo = V3(math.min(lo.X, p.X - r), math.min(lo.Y, p.Y - h.Y), math.min(lo.Z, p.Z - r))
			hi = V3(math.max(hi.X, p.X + r), math.max(hi.Y, p.Y + h.Y), math.max(hi.Z, p.Z + r))
		end
	end
	return CFrame.new((lo + hi) / 2), hi - lo
end
-- the open highways of the layout: ground-level, with AI traffic or not, not behind a road block
local blocks = {}
local rb = land:FindFirstChild("RoadBlocks")
for _, b in (if rb then rb:GetChildren() else {}) do table.insert(blocks, b.Position) end
local function closed(x: number, z: number): boolean
	-- (the Westway beyond its block; the Eastway beyond its own)
	for _, b in blocks do
		if b.X < 0 and x < b.X then return true end
		if b.X > 0 and x > b.X and math.abs(z - b.Z) < 900 then return true end
	end
	return false
end
local roadPts = {}
for _, ch in W.Chains do
	if ch.kind == "highway" and not ch.raised and not ch.district then
		for i = 2, #ch.pts do
			local a, b = ch.pts[i - 1], ch.pts[i]
			local len = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Magnitude
			for s = 0, len, 60 do
				local p = a:Lerp(b, if len > 0 then s / len else 0)
				if not closed(p.X, p.Z) then table.insert(roadPts, { p = p, dir = (V3(b.X, 0, b.Z) - V3(a.X, 0, a.Z)).Unit, width = ch.width, name = ch.name }) end
			end
		end
	end
end
-- the plan: per piece, the most level free spot beside an open highway
local everything = OverlapParams.new()
everything.FilterType = Enum.RaycastFilterType.Exclude
local skip = { workspace.Terrain }
for _, f in land:GetChildren() do
	if string.find(f.Name, "^Roadside") then table.insert(skip, f) end
end
everything.FilterDescendantsInstances = skip
local taken, plan, notes = {}, {}, {}
local rng = Random.new(59021)
for _, w in WANT do
	local src, copies = w[1], w[2]
	if src then
		local cf, size = boxOf(src)
		local sx, sz = size.X, size.Z
		for n = 1, copies do
			local best, bestRange = nil, 3.5
			for try = 1, 260 do
				local rpnt = roadPts[rng:NextInteger(1, #roadPts)]
				local side = if rng:NextNumber() < 0.5 then -1 else 1
				local off = rpnt.width / 2 + 70 + math.max(sx, sz) / 2 + rng:NextNumber(0, NEAR_ROAD - 70)
				local across = V3(-rpnt.dir.Z, 0, rpnt.dir.X)
				local c = V3(rpnt.p.X, 0, rpnt.p.Z) + across * (side * off)
				local ok = not (c.X > OLD.x0 and c.X < OLD.x1 and c.Z > OLD.z0 and c.Z < OLD.z1) and W.sdf(c.X, c.Z) < -(math.max(sx, sz) / 2 + 80)
					and W.roadGap(c.X, c.Z) > math.max(sx, sz) / 2 + 30 and not closed(c.X, c.Z)
				for _, t in taken do
					if ok and (t - c).Magnitude < APART then ok = false end
				end
				if ok then
					local lo, hi = math.huge, -math.huge
					for i = -2, 2 do
						for j = -2, 2 do
							local g, m = ground(c.X + i * sx / 4, c.Z + j * sz / 4)
							lo, hi = math.min(lo, g), math.max(hi, g)
							if g < -1.5 or m == Enum.Material.Pavement then hi = math.huge end
						end
					end
					if hi - lo < bestRange and #workspace:GetPartBoundsInBox(CFrame.new(c.X, lo + 60, c.Z), V3(sx + 40, 260, sz + 40), everything) == 0 then
						best, bestRange = { c = c, lo = lo, road = rpnt.name }, hi - lo
						if bestRange < 0.3 then break end
					end
				end
			end
			if best then
				table.insert(taken, best.c)
				table.insert(plan, { src = src, cf = cf, size = size, at = best.c, lo = best.lo, road = best.road })
				table.insert(notes, ("%s by the %s at (%.0f, %.0f), ground within %.1f"):format(src.Name, best.road, best.c.X, best.c.Z, bestRange))
			else
				table.insert(notes, src.Name .. " #" .. n .. ": no level free spot found")
			end
		end
	end
end
-- the boosts: on the deck, one in each direction's lanes, every BOOST_EVERY along each open highway
local pad
local lb = map:FindFirstChild("LoopBoosts")
for _, d in (if lb then lb:GetDescendants() else {}) do
	if d:IsA("BasePart") and d.Name == "BoostPad" then pad = d break end
end
local boosts, along, lastName = {}, 0, nil
for _, r in roadPts do
	if r.name ~= lastName then along, lastName = BOOST_EVERY * 0.6, r.name end
	along += 60
	if along >= BOOST_EVERY and pad and not string.find(r.name, "Stub") then
		along = 0
		local across = V3(-r.dir.Z, 0, r.dir.X)
		table.insert(boosts, { p = r.p + across * (r.width / 4), dir = r.dir })
		table.insert(boosts, { p = r.p - across * (r.width / 4), dir = -r.dir })
	end
end
local head = ("%s: %d stunt pieces, %d boost pads\n  %s"):format(NAME, #plan, #boosts, table.concat(notes, "\n  "))
if mode == "dry" then return "DRY RUN (nothing built)\n" .. head end
local folder = L.folder(land, NAME)
local parts, trees = 0, 0
for n, p in plan do
	local m = p.src:Clone()
	-- the copy keeps its height over the ground: the source's ground under its middle against the new spot's
	local srcGround = ground(p.cf.Position.X, p.cf.Position.Z)
	local delta = V3(p.at.X - p.cf.Position.X, p.lo - srcGround, p.at.Z - p.cf.Position.Z)
	if m:IsA("Model") then
		m:PivotTo(m:GetPivot() + delta)
	else
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then d.CFrame += delta end
		end
	end
	m.Name = ("%s_%02d"):format(p.src.Name, n)
	m:SetAttribute("MX", true)
	m.Parent = folder
	parts += C.count(m)
	for _, f in land:GetChildren() do
		if string.find(f.Name, "^Roadside") then
			for _, t in f:GetChildren() do
				local q = t:GetPivot().Position
				if math.abs(q.X - p.at.X) < p.size.X / 2 + 10 and math.abs(q.Z - p.at.Z) < p.size.Z / 2 + 10 then
					t:Destroy()
					trees += 1
				end
			end
		end
	end
end
local bf = L.folder(folder, "Boosts")
for _, b in boosts do
	local c = pad:Clone()
	local at = V3(b.p.X, b.p.Y + W.TOP + c.Size.Y / 2 + 0.02, b.p.Z)
	c.CFrame = CFrame.lookAt(at, at + b.dir) * (pad.CFrame - pad.CFrame.Position):ToObjectSpace(CFrame.lookAt(Vector3.zero, pad.CFrame.LookVector))
	c.CFrame = CFrame.lookAt(at, at + b.dir)
	c.Anchored = true
	c:SetAttribute("MX", true)
	c.Parent = bf
end
C.waypoint("MX fun spots " .. NAME)
return ("%s\nbuilt: %d parts in the stunt pieces, %d boost pads, %d roadside trees made way"):format(head, parts, #boosts, trees)
