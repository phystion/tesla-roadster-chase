-- map-update/build/40_edge.lua: the world's new edge.
--   * INVISIBLE: Map.Bounds, the same construction as build/map/bounds.lua (walls on the four planes of
--     RoadNetwork.WorldBounds, 24 thick, from y -60 to 960, Transparency 1, CanCollide, CanQuery / CanTouch off, no
--     shadow, pieces under 2,000 studs, in a Persistent model: a client-owned car must always have them), on the NEW
--     bounds x -3700..4700, z -4700..2950. The old Map.Bounds (12 walls on the old bounds) is kept in
--     ServerStorage.MapUpdateRemoved.OldEdge with RevertParent, as 00_clear.lua keeps the old walls.
--   * VISIBLE: the mountain rim (terrain, 10_terrain.lua): its foot starts 140 studs inside the bounds on the west,
--     north and east; the sea stays the south edge.
--   * Map attributes WorldMin / WorldMax / SeaLevel (VehicleService's safety net and the flight ceiling read them).
-- "Bounds" is in AChassis/WallFaces NEVER_CLIMB already. Modes: "apply" (default), "undo" (the old walls back).
local G, MODE = ...
MODE = MODE or "apply"
G.check("40_edge")
local ServerStorage = game:GetService("ServerStorage")
local L = G.lib()
local RN = G.roads()
local V3 = L.V3
local map = L.map()
local OLD = RN.Expansion.OldBounds

local function store(): Folder
	local r = ServerStorage:FindFirstChild("MapUpdateRemoved")
	if not r then
		r = Instance.new("Folder")
		r.Name = "MapUpdateRemoved"
		r.Parent = ServerStorage
	end
	local f = r:FindFirstChild("OldEdge")
	if not f then
		f = Instance.new("Folder")
		f.Name = "OldEdge"
		f.Parent = r
	end
	return f
end

G.waypoint("Before map update edge (" .. MODE .. ")")
local cur = map:FindFirstChild("Bounds")
if MODE == "undo" then
	local kept = store():FindFirstChild("Bounds")
	if cur and cur:GetAttribute("MapUpdate") then
		cur:Destroy()
	end
	if kept then
		kept:SetAttribute("RevertParent", nil)
		kept.Parent = map
	end
	map:SetAttribute("WorldMin", OLD.min)
	map:SetAttribute("WorldMax", OLD.max)
	G.waypoint("Map update edge undone")
	return string.format("edge undo: old Bounds back %s; WorldMin %s, WorldMax %s", tostring(kept ~= nil), tostring(OLD.min), tostring(OLD.max))
end

local keptNow = false
if cur then
	if cur:GetAttribute("MapUpdate") then
		cur:Destroy() -- an earlier run's
	else
		cur:SetAttribute("RevertParent", map:GetFullName())
		cur.Parent = store()
		keptNow = true
	end
end

local f = Instance.new("Model")
f.Name = "Bounds"
f.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
f:SetAttribute("MapUpdate", true)
local lo, hi = RN.WorldBounds.min, RN.WorldBounds.max
local T = 24
local MAXLEN = 2000
local walls = 0
local function wall(a: Vector3, b: Vector3)
	local len = (L.flat(b - a)).Magnitude
	local n = math.ceil(len / MAXLEN)
	for k = 0, n - 1 do
		local p0, p1 = a:Lerp(b, k / n), a:Lerp(b, (k + 1) / n)
		local mid = (p0 + p1) / 2
		local w = L.part({
			Name = "BoundaryWall", Size = V3(T, hi.Y - lo.Y, (p1 - p0).Magnitude + T),
			CFrame = CFrame.lookAt(V3(mid.X, (lo.Y + hi.Y) / 2, mid.Z), V3(p1.X, (lo.Y + hi.Y) / 2, p1.Z)),
			Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.SmoothPlastic, Parent = f,
		})
		w.Locked = true
		walls += 1
	end
end
local x0, x1, z0, z1 = lo.X - T / 2, hi.X + T / 2, lo.Z - T / 2, hi.Z + T / 2
wall(V3(x0, 0, z0), V3(x1, 0, z0)) -- north
wall(V3(x1, 0, z0), V3(x1, 0, z1)) -- east
wall(V3(x1, 0, z1), V3(x0, 0, z1)) -- south (out at sea)
wall(V3(x0, 0, z1), V3(x0, 0, z0)) -- west
f.Parent = map
map:SetAttribute("WorldMin", lo)
map:SetAttribute("WorldMax", hi)
map:SetAttribute("SeaLevel", RN.SeaLevel)
G.waypoint("Map update edge")
return string.format("Bounds: %d wall pieces on x %d..%d, z %d..%d (was x %d..%d, z %d..%d; old model %s); WorldMin %s, WorldMax %s, SeaLevel %s",
	walls, lo.X, hi.X, lo.Z, hi.Z, OLD.min.X, OLD.max.X, OLD.min.Z, OLD.max.Z, if keptNow then "moved to MapUpdateRemoved.OldEdge" else "already kept", tostring(lo), tostring(hi), tostring(RN.SeaLevel))
