-- map-expansion/70_border.lua: STAGE1's border round the south sea, along W.Border (the unseen walls' centre line), per
-- straight run of at most 2,000:
--   * one unseen wall as build/map/bounds.lua makes them (24 thick, y -60 .. 960, a thickness longer than its run so the
--     corners close) in Map.Bounds;
--   * in front of it, inside, one visible concrete sea wall (C.WALL, 6 thick, from 2 under the sea floor to 12 over the
--     water) in Map.EdgeWall (AChassis/WallFaces never climbs that folder). At the border's corners the sea walls are
--     carried on until the faces on the corner's outer side meet; they overlap inside, so their tops alternate 0.04
--     from one stretch of the border to the next.
-- Each piece carries attribute MX = "south". The old south bound (Map.Bounds' pieces on z 2,962) goes to
-- ServerStorage.MXRemoved.Bounds (attribute MXParent); the Map attributes WorldMin / WorldMax follow W.Bounds, their old
-- values kept on that folder.
--   mode "dry" | "apply" | "undo" (the pieces gone, the old south bound and WorldMin / WorldMax back)
local C, mode = ...
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local map = C.map
local bounds, edge = map.Bounds, map.EdgeWall
local T, Y0, Y1 = 24, -60, 960 -- bounds.lua's thickness, foot and top
local BACK, THICK = T / 2 + 0.04, 6 -- the sea wall's back face off the line (0.04 clear of the unseen wall), its thickness
local SOUTH = W.OldBounds.z1 + T / 2 -- the old south bound's centre line
local function ours(f: Instance): { Instance }
	local list = {}
	for _, p in f:GetChildren() do
		if p:GetAttribute("MX") == "south" then table.insert(list, p) end
	end
	return list
end

if mode == "undo" then
	C.waypoint("Before " .. C.label .. " border (undo)")
	local gone, back = 0, 0
	for _, f in { bounds, edge } do
		for _, p in ours(f) do
			p:Destroy()
			gone += 1
		end
	end
	local held = C.removed("Bounds")
	for _, p in held:GetChildren() do
		C.putBack(p)
		back += 1
	end
	if held:GetAttribute("WorldMin") then
		map:SetAttribute("WorldMin", held:GetAttribute("WorldMin"))
		map:SetAttribute("WorldMax", held:GetAttribute("WorldMax"))
		held:SetAttribute("WorldMin", nil)
		held:SetAttribute("WorldMax", nil)
	end
	C.waypoint(C.label .. " border (undo)")
	return ("undo: %d border pieces removed, %d old bound pieces back; WorldMax %s"):format(gone, back, tostring(map:GetAttribute("WorldMax")))
end
assert(mode == "dry" or mode == "apply", "mode: dry | apply | undo")

local old = {}
for _, p in bounds:GetChildren() do
	if p:IsA("BasePart") and not p:GetAttribute("MX") and math.abs(p.Position.Z - SOUTH) < 1 then table.insert(old, p) end
end
-- the runs: each stretch of the border cut into equal runs of at most 2,000
local nSeg = #W.Border - 1
local function dirOf(seg: number): Vector3
	return (W.Border[seg + 1] - W.Border[seg]).Unit
end
local runs, length = {}, 0
for seg = 1, nSeg do
	local a, b = W.Border[seg], W.Border[seg + 1]
	length += (b - a).Magnitude
	local n = math.ceil((b - a).Magnitude / 2000)
	for k = 1, n do table.insert(runs, { a = a:Lerp(b, (k - 1) / n), b = a:Lerp(b, k / n), seg = seg, first = k == 1, last = k == n }) end
end
local out = {}
for _, p in old do table.insert(out, ("old south bound %s at (%.0f, %.0f), %.0f long"):format(p:GetFullName(), p.Position.X, p.Position.Z, p.Size.Z)) end
table.insert(out, ("%d runs along %.0f studs: %d unseen walls, %d sea walls; WorldMin / WorldMax x %d .. %d, z %d .. %d"):format(
	#runs, length, #runs, #runs, W.Bounds.x0, W.Bounds.x1, W.Bounds.z0, W.Bounds.z1))
if mode == "dry" then
	table.insert(out, 1, ("DRY RUN (nothing built): %d old south bound pieces to move"):format(#old))
	return table.concat(out, "\n")
end

C.waypoint("Before " .. C.label .. " border")
for _, f in { bounds, edge } do
	for _, p in ours(f) do p:Destroy() end
end
local held = C.removed("Bounds")
if held:GetAttribute("WorldMin") == nil then
	held:SetAttribute("WorldMin", map:GetAttribute("WorldMin"))
	held:SetAttribute("WorldMax", map:GetAttribute("WorldMax"))
end
for _, p in old do C.takeOut(p, "Bounds") end
-- tan of half the turn from d0 to d1 (left positive: the sea wall stands on the left of the border's way)
local function tanHalf(d0: Vector3, d1: Vector3): number
	return math.tan(math.atan2(d1:Dot(V3(d0.Z, 0, -d0.X)), d1:Dot(d0)) / 2)
end
for _, r in runs do
	local d = dirOf(r.seg)
	local left = V3(d.Z, 0, -d.X)
	local mid = (r.a + r.b) / 2
	local w = L.part({
		Name = "BoundaryWall", Size = V3(T, Y1 - Y0, (r.b - r.a).Magnitude + T),
		CFrame = CFrame.lookAt(V3(mid.X, (Y0 + Y1) / 2, mid.Z), V3(r.b.X, (Y0 + Y1) / 2, r.b.Z)),
		Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.SmoothPlastic, Parent = bounds,
	})
	w.Locked = true
	w:SetAttribute("MX", "south")
	-- the sea wall's two ends along the border: square, or carried to the corner's meeting point
	local t0 = if r.first and r.seg > 1 then tanHalf(dirOf(r.seg - 1), d) else 0
	local t1 = if r.last and r.seg < nSeg then tanHalf(d, dirOf(r.seg + 1)) else 0
	local p0 = r.a + d * math.min(BACK * t0, (BACK + THICK) * t0)
	local p1 = r.b + d * math.max(-BACK * t1, -(BACK + THICK) * t1)
	local bottom, top = W.FLOOR - 2, W.SEA + 12 + (r.seg % 2) * 0.04
	local c = (p0 + p1) / 2 + left * (BACK + THICK / 2) + V3(0, (bottom + top) / 2, 0)
	local s = L.part(C.with(C.WALL, { Name = "SeaWall", Size = V3(THICK, top - bottom, (p1 - p0).Magnitude), CFrame = CFrame.lookAt(c, c + d), Parent = edge }))
	s:SetAttribute("MX", "south")
end
map:SetAttribute("WorldMin", V3(W.Bounds.x0, Y0, W.Bounds.z0))
map:SetAttribute("WorldMax", V3(W.Bounds.x1, Y1, W.Bounds.z1))
C.waypoint(C.label .. " border")
table.insert(out, 1, ("APPLIED: %d old south bound pieces to ServerStorage.MXRemoved.Bounds"):format(#old))
return table.concat(out, "\n")
