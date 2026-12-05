-- city2/70_wall.lua: THE MAP'S EDGE WALL ROUND THE PLATFORM (user, 2026-11-14: "adjust and add a barrier to the map
-- too"; asked which: "Full edge wall like the old map"; then, of the island the first build made: "dont make it a
-- cricle, expand the entire platform too not just a section making it an island"). The old map's own wall
-- (build/map/edgewall.lua: a DP Barrier jersey foot, a corrugated panel on posts above it, 18 tall, following the
-- ground) carried on in two straight runs: the old north wall's line (z -1540) east from the old north-east corner
-- (x 3380) to x 11150, then south down x 11150 into the sea (to z 2493, as far out as the old east wall went).
-- THE OLD EAST WALL (x 3380, z -1540 .. 2493) and its invisible block are moved out to
-- ServerStorage.City2Removed.OldEastWall (attribute C2Parent = where each was): the old map and the new land are one
-- platform. Behind the new wall the invisible full-height block (build/map/edgeblock.lua's), 5 studs out.
-- The pieces go into the game's own folders, Map.EdgeWall and Map.EdgeBlock (AChassis/WallFaces never climbs those),
-- each with attribute City2. Old forest trees standing in the wall's line go to ServerStorage.City2Removed.Wall.
--   mode "dry" (the line only) | "apply" | "undo" (the new wall gone, the old east wall and the trees back)
local C, mode = ...
local W = C.world()
local L = C.lib()
local V3 = Vector3.new
local MAT = Enum.Material
local map = C.map
local wallF, blockF = map.EdgeWall, map.EdgeBlock
local function clearOld(): number
	local n = 0
	for _, f in { wallF, blockF } do
		for _, p in f:GetChildren() do
			if p:GetAttribute("City2") then p:Destroy() n += 1 end
		end
	end
	return n
end
if mode == "undo" then
	local n = clearOld()
	local back = 0
	local r = game:GetService("ServerStorage"):FindFirstChild("City2Removed")
	for _, fname in { "Wall", "OldEastWall" } do
		local f = r and r:FindFirstChild(fname)
		if f then
			for _, c in f:GetChildren() do
				local parent: Instance = game
				for _, seg in string.split(c:GetAttribute("C2Parent"), "/") do parent = parent:FindFirstChild(seg) or parent end
				c.Parent = parent
				back += 1
			end
		end
	end
	return ("wall undone: %d pieces removed, %d trees / old east wall pieces put back"):format(n, back)
end

-- the line: two straight runs, a point every 40 studs
local STOPX = 4000 -- the old slab's edge: west of it the old forest stands in the line
local OLDX, SOUTH, SOUTH_BLOCK = 3380, 2493, 2962
local corners = { V3(OLDX, 0, W.WallZ), V3(W.WallX, 0, W.WallZ), V3(W.WallX, 0, SOUTH) }
local line = {}
for c = 1, #corners - 1 do
	local a, b = corners[c], corners[c + 1]
	local n = math.ceil((b - a).Magnitude / 40)
	for k = (if c == 1 then 0 else 1), n do table.insert(line, a:Lerp(b, k / n)) end
end
local length = 0
for i = 2, #line do length += (line[i] - line[i - 1]).Magnitude end
local summary = ("wall line: %d points, %.0f studs: (%d, %d) east to x %d, then south to z %d"):format(#line, length, OLDX, W.WallZ, W.WallX, SOUTH)
if mode == "dry" then return summary end
assert(mode == "apply", "mode?")

C.waypoint("Before City 2 edge wall")
clearOld()
-- the old east wall and its invisible block: out (kept, with where each was)
local oldEast = C.removed("OldEastWall")
local oldMoved = 0
for _, f in { wallF, blockF } do
	local tol = if f == wallF then 8 else 16
	for _, p in f:GetChildren() do
		if p:IsA("BasePart") and math.abs(p.Position.X - OLDX) < tol and p.Position.Z > W.WallZ + 2 then
			p:SetAttribute("C2Parent", "Workspace/Map/" .. f.Name)
			p.Parent = oldEast
			oldMoved += 1
		end
	end
end
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { workspace.Terrain }
terrainParams.IgnoreWater = false
local function groundY(x: number, z: number): number
	local r = workspace:Raycast(V3(x, 400, z), V3(0, -500, 0), terrainParams)
	return if r then r.Position.Y else 0
end
local BARRIER = Color3.fromRGB(181, 181, 185)
local PANEL = Color3.fromRGB(122, 118, 108)
local segs = 0
local function mark(p: BasePart): BasePart
	p:SetAttribute("City2", true)
	return p
end
-- one wall piece from a to b (build/map/edgewall.lua's piece, 18 tall)
local function piece(a: Vector3, b: Vector3)
	local d = V3(b.X - a.X, 0, b.Z - a.Z)
	local len = d.Magnitude
	if len < 0.5 then return end
	local mid = (a + b) / 2
	local g1, g2, g3 = groundY(a.X, a.Z), groundY(b.X, b.Z), groundY(mid.X, mid.Z)
	local gy, top = math.min(g1, g2, g3), math.max(g1, g2, g3)
	local H = 18 + (top - gy)
	local base = gy - 2
	local cf = CFrame.lookAt(V3(mid.X, 0, mid.Z), V3(mid.X, 0, mid.Z) + d)
	mark(L.part({ Name = "EdgeBarrier", Size = V3(2.4, 4.4 + (gy - base), len + 0.6), CFrame = cf + V3(0, base + (4.4 + gy - base) / 2, 0),
		Material = MAT.Concrete, MaterialVariant = "DP Barrier", Color = BARRIER, Parent = wallF }))
	local ph = H - 4.4
	mark(L.part({ Name = "EdgeWallPanel", Size = V3(0.6, ph, len + 0.6), CFrame = cf * CFrame.new(0.6, 0, 0) + V3(0, gy + 4.4 + ph / 2, 0),
		Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = PANEL, Parent = wallF, CastShadow = true }))
	mark(L.part({ Name = "EdgeWallPost", Size = V3(1.6, H + 1, 1.6), CFrame = CFrame.new(a.X, gy + (H + 1) / 2, a.Z) * cf.Rotation * CFrame.new(1.2, 0, 0),
		Material = MAT.Metal, Color = Color3.fromRGB(70, 72, 76), Parent = wallF }))
	segs += 1
end
-- old forest trees standing in the line
local removed = C.removed("Wall")
local op = OverlapParams.new()
op.FilterType = Enum.RaycastFilterType.Include
op.FilterDescendantsInstances = { map.Forest }
local trees = 0
local function clearTrees(a: Vector3, b: Vector3)
	local mid = (a + b) / 2
	local d = V3(b.X - a.X, 0, b.Z - a.Z)
	local cf = CFrame.lookAt(V3(mid.X, 20, mid.Z), V3(mid.X, 20, mid.Z) + d)
	for _, part in workspace:GetPartBoundsInBox(cf, V3(34, 80, d.Magnitude + 4), op) do
		local m = part:FindFirstAncestorOfClass("Model")
		if m and m:IsDescendantOf(map.Forest) then
			local pv = m:GetPivot().Position
			local rel = V3(pv.X - mid.X, 0, pv.Z - mid.Z)
			if math.abs(rel:Dot(d.Unit:Cross(Vector3.yAxis))) < 9 then
				local t, q = {}, m.Parent
				while q and q ~= game do table.insert(t, 1, q.Name) q = q.Parent end
				m:SetAttribute("C2Parent", table.concat(t, "/"))
				m.Parent = removed
				trees += 1
			end
		end
	end
end
for i = 1, #line - 1 do
	local a, b = line[i], line[i + 1]
	local len = (b - a).Magnitude
	local n = math.max(1, math.ceil(len / 44))
	if a.X < STOPX + 1 or b.X < STOPX + 1 then clearTrees(a, b) end
	for k = 0, n - 1 do
		piece(a:Lerp(b, k / n), a:Lerp(b, (k + 1) / n))
	end
	if i % 12 == 0 then task.wait() end
end
-- the invisible block behind it: its inner face 5 studs out of the wall's line, two wall lengths a piece
local Y0, Y1 = -60, 960
local T, OUT = 24, 5
local blocks = 0
local bc = { corners[1], corners[2], V3(W.WallX, 0, SOUTH_BLOCK) }
for c = 1, #bc - 1 do
	local n = math.ceil((bc[c + 1] - bc[c]).Magnitude / 1500)
	for k = 0, n - 1 do
		local a, b = bc[c]:Lerp(bc[c + 1], k / n), bc[c]:Lerp(bc[c + 1], (k + 1) / n)
		local d = V3(b.X - a.X, 0, b.Z - a.Z)
		local out = -d.Unit:Cross(Vector3.yAxis) -- left of travel: away from the land
		local p0, p1 = a + out * OUT, b + out * OUT
		local mid = (p0 + p1) / 2 + out * (T / 2)
		local w = mark(L.part({
			Name = "EdgeBlockWall", Size = V3(T, Y1 - Y0, (p1 - p0).Magnitude + T),
			CFrame = CFrame.lookAt(V3(mid.X, (Y0 + Y1) / 2, mid.Z), V3(mid.X + d.X, (Y0 + Y1) / 2, mid.Z + d.Z)),
			Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = MAT.SmoothPlastic, Tags = { "EdgeBlock2026_10_27" }, Parent = blockF,
		}))
		w.Locked = true
		blocks += 1
	end
end
C.waypoint("City 2 edge wall")
return ("%s\nbuilt: %d wall pieces (%d parts in Map.EdgeWall), %d invisible blocks in Map.EdgeBlock, %d old trees moved out of the line, %d pieces of the old east wall moved out"):format(summary, segs, segs * 3, blocks, trees, oldMoved)
