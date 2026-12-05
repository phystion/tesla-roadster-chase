-- map-expansion/70_border.lua: the region's border in the sea along W.Border (the unseen walls' centre line; closed
-- round the world when W.BorderClosed), per straight run of at most 2,000:
--   * one unseen wall as build/map/bounds.lua makes them (24 thick, y -60 .. 960, a thickness longer than its run so the
--     corners close) in Map.Bounds;
--   * in front of it, inside, one visible concrete sea wall (C.WALL, 6 thick, from 2 under the sea floor to 12 over the
--     water) in Map.EdgeWall (AChassis/WallFaces never climbs that folder). At the border's corners the sea walls are
--     carried on until the faces on the corner's outer side meet; they overlap inside, so their tops alternate 0.04
--     from one stretch of the border to the next.
-- Each piece carries attribute MX = the region's tag. A piece any region laid that stands exactly where this line wants
-- one is kept (south's sea border where the mainland's line runs on along it); this region's other pieces go, another
-- region's go to ServerStorage.MXRemoved.<W.Records.bounds> (attribute MXParent). The old walls this region opens
-- (W.OldWalls: south's old south bound; the mainland's west, north and east walls and bounds in Map.EdgeWall,
-- EdgeWallNorth, EdgeBlock and Bounds) go to ServerStorage.MXRemoved.<W.Records.walls>; the Map attributes WorldMin /
-- WorldMax follow W.Bounds, their old values kept on the bounds record folder.
--   mode "dry" | "apply" | "undo" (this region's pieces gone, everything it took out back, WorldMin / WorldMax as they were)
local C, mode = ...
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local map = C.map
local bounds, edge = map.Bounds, map.EdgeWall
local TAG, REC = C.tag, W.Records
local T, Y0, Y1 = 24, -60, 960 -- bounds.lua's thickness, foot and top
local BACK, THICK = T / 2 + 0.04, 6 -- the sea wall's back face off the line (0.04 clear of the unseen wall), its thickness

if mode == "undo" then
	C.waypoint("Before " .. C.label .. " border (undo)")
	local gone, back = 0, 0
	for _, f in { bounds, edge } do
		for _, p in f:GetChildren() do
			if p:GetAttribute("MX") == TAG then
				p:Destroy()
				gone += 1
			end
		end
	end
	local held = C.removed(REC.bounds)
	for _, name in { REC.walls, REC.bounds } do
		for _, p in C.removed(name):GetChildren() do
			C.putBack(p)
			back += 1
		end
	end
	if held:GetAttribute("WorldMin") then
		map:SetAttribute("WorldMin", held:GetAttribute("WorldMin"))
		map:SetAttribute("WorldMax", held:GetAttribute("WorldMax"))
		held:SetAttribute("WorldMin", nil)
		held:SetAttribute("WorldMax", nil)
	end
	C.waypoint(C.label .. " border (undo)")
	return ("undo: %d border pieces removed, %d old pieces back; WorldMax %s"):format(gone, back, tostring(map:GetAttribute("WorldMax")))
end
assert(mode == "dry" or mode == "apply", "mode: dry | apply | undo")

-- the old walls the region opens: the folders' own children standing in one of the boxes
local old = {}
for _, name in W.OldWalls.folders do
	local f = map:FindFirstChild(name)
	for _, p in (if f then f:GetChildren() else {}) do
		local at = if p:IsA("BasePart") then p.Position elseif p:IsA("Model") then p:GetPivot().Position else nil
		if at and not p:GetAttribute("MX") then
			for _, b in W.OldWalls.boxes do
				if at.X >= b.x0 and at.X <= b.x1 and at.Z >= b.z0 and at.Z <= b.z1 then
					table.insert(old, p)
					break
				end
			end
		end
	end
end
-- the runs: each stretch of the border cut into equal runs of at most 2,000
local nSeg = if W.BorderClosed then #W.Border else #W.Border - 1
local function point(i: number): Vector3
	return W.Border[(i - 1) % #W.Border + 1]
end
local function dirOf(seg: number): Vector3
	return (point(seg + 1) - point(seg)).Unit
end
local runs, length = {}, 0
for seg = 1, nSeg do
	local a, b = point(seg), point(seg + 1)
	length += (b - a).Magnitude
	local n = math.ceil((b - a).Magnitude / 2000)
	for k = 1, n do table.insert(runs, { a = a:Lerp(b, (k - 1) / n), b = a:Lerp(b, k / n), seg = seg, first = k == 1, last = k == n }) end
end
-- tan of half the turn from d0 to d1 (left positive: the sea wall stands on the left of the border's way)
local function tanHalf(d0: Vector3, d1: Vector3): number
	return math.tan(math.atan2(d1:Dot(V3(d0.Z, 0, -d0.X)), d1:Dot(d0)) / 2)
end
-- each run's two pieces: where they stand and how big
local want = {}
for _, r in runs do
	local d = dirOf(r.seg)
	local left = V3(d.Z, 0, -d.X)
	local mid = (r.a + r.b) / 2
	table.insert(want, { name = "BoundaryWall", size = V3(T, Y1 - Y0, (r.b - r.a).Magnitude + T),
		cf = CFrame.lookAt(V3(mid.X, (Y0 + Y1) / 2, mid.Z), V3(r.b.X, (Y0 + Y1) / 2, r.b.Z)) })
	-- the sea wall's two ends along the border: square, or carried to the corner's meeting point
	local prev = if r.seg > 1 then r.seg - 1 elseif W.BorderClosed then nSeg else nil
	local nxt = if r.seg < nSeg then r.seg + 1 elseif W.BorderClosed then 1 else nil
	local t0 = if r.first and prev then tanHalf(dirOf(prev), d) else 0
	local t1 = if r.last and nxt then tanHalf(d, dirOf(nxt)) else 0
	local p0 = r.a + d * math.min(BACK * t0, (BACK + THICK) * t0)
	local p1 = r.b + d * math.max(-BACK * t1, -(BACK + THICK) * t1)
	local bottom, top = W.FLOOR - 2, W.SEA + 12 + (r.seg % 2) * 0.04
	local c = (p0 + p1) / 2 + left * (BACK + THICK / 2) + V3(0, (bottom + top) / 2, 0)
	table.insert(want, { name = "SeaWall", size = V3(THICK, top - bottom, (p1 - p0).Magnitude), cf = CFrame.lookAt(c, c + d) })
end
-- the pieces already there: one standing exactly where a wanted one stands is kept
local keep, stale, foreign = 0, {}, {}
for _, f in { bounds, edge } do
	for _, p in f:GetChildren() do
		local tag = p:IsA("BasePart") and p:GetAttribute("MX")
		if not tag then continue end
		local hit
		for _, w in want do
			if not w.there and w.name == p.Name and (p.Position - w.cf.Position).Magnitude < 0.05 and (p.Size - w.size).Magnitude < 0.05
				and p.CFrame.LookVector:Dot(w.cf.LookVector) > 0.9999 then
				hit = w
				break
			end
		end
		if hit then
			hit.there = true
			keep += 1
		elseif tag == TAG then
			table.insert(stale, p)
		else
			table.insert(foreign, p)
		end
	end
end
local out = {}
for _, p in old do
	local at = if p:IsA("Model") then p:GetPivot().Position else p.Position
	table.insert(out, ("old wall %s at (%.0f, %.0f)"):format(p:GetFullName(), at.X, at.Z))
end
for _, p in foreign do table.insert(out, ("%s's border piece %s at (%.0f, %.0f) is off this line"):format(tostring(p:GetAttribute("MX")), p:GetFullName(), p.Position.X, p.Position.Z)) end
table.insert(out, ("%d runs along %.0f studs: %d unseen walls, %d sea walls (%d pieces standing already); WorldMin / WorldMax x %d .. %d, z %d .. %d"):format(
	#runs, length, #runs, #runs, keep, W.Bounds.x0, W.Bounds.x1, W.Bounds.z0, W.Bounds.z1))
if mode == "dry" then
	table.insert(out, 1, ("DRY RUN (nothing built): %d old pieces to move, %d border pieces of another region off the line"):format(#old, #foreign))
	return table.concat(out, "\n")
end

C.waypoint("Before " .. C.label .. " border")
for _, p in stale do p:Destroy() end
local held = C.removed(REC.bounds)
if held:GetAttribute("WorldMin") == nil then
	held:SetAttribute("WorldMin", map:GetAttribute("WorldMin"))
	held:SetAttribute("WorldMax", map:GetAttribute("WorldMax"))
end
for _, p in foreign do C.takeOut(p, REC.bounds) end
for _, p in old do C.takeOut(p, REC.walls) end
for _, w in want do
	if w.there then continue end
	local p
	if w.name == "BoundaryWall" then
		p = L.part({
			Name = "BoundaryWall", Size = w.size, CFrame = w.cf,
			Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.SmoothPlastic, Parent = bounds,
		})
		p.Locked = true
	else
		p = L.part(C.with(C.WALL, { Name = "SeaWall", Size = w.size, CFrame = w.cf, Parent = edge }))
	end
	p:SetAttribute("MX", TAG)
end
map:SetAttribute("WorldMin", V3(W.Bounds.x0, Y0, W.Bounds.z0))
map:SetAttribute("WorldMax", V3(W.Bounds.x1, Y1, W.Bounds.z1))
C.waypoint(C.label .. " border")
table.insert(out, 1, ("APPLIED: %d old pieces to ServerStorage.MXRemoved.%s, %d border pieces of another region to %s"):format(#old, REC.walls, #foreign, REC.bounds))
return table.concat(out, "\n")
