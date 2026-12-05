-- build/map/bounds.lua: the world boundary. Invisible walls on the four planes of
-- RoadNetwork.WorldBounds, from below the sea floor to 960 (far above anything a rocket can
-- reach from a highway), so no car can leave the map. Walls: Transparency 1, CanCollide
-- true, CanQuery false (cameras and probes ignore them), CanTouch false, anchored, Smooth,
-- no shadow; split into pieces under the 2048-stud part limit.
-- Publishes workspace.Map attributes WorldMin / WorldMax (Vector3) and SeaLevel (number) for
-- the server safety net (the same values as RoadNetwork.WorldBounds / SeaLevel).
-- Owns Map.Bounds. Run any time after lib is loadable.

local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local V3, CF = L.V3, L.CF

local map = L.map()
local old = map:FindFirstChild("Bounds")
if old then
	old:Destroy()
end
-- a Persistent model: client-owned cars must always have the walls, whatever streams
local f = Instance.new("Model")
f.Name = "Bounds"
f.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
f.Parent = map
local lo, hi = RN.WorldBounds.min, RN.WorldBounds.max
local T = 24 -- wall thickness
local MAXLEN = 2000
local walls = 0

local function wall(a: Vector3, b: Vector3)
	-- a vertical wall on the segment a -> b (y ignored), outside face away from the world
	local len = (L.flat(b - a)).Magnitude
	local n = math.ceil(len / MAXLEN)
	for k = 0, n - 1 do
		local p0, p1 = a:Lerp(b, k / n), a:Lerp(b, (k + 1) / n)
		local mid = (p0 + p1) / 2
		local h = hi.Y - lo.Y
		local w = L.part({
			Name = "BoundaryWall", Size = V3(T, h, (p1 - p0).Magnitude + T), CFrame = CFrame.lookAt(V3(mid.X, (lo.Y + hi.Y) / 2, mid.Z), V3(p1.X, (lo.Y + hi.Y) / 2, p1.Z)),
			Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.SmoothPlastic, Parent = f,
		})
		w.Locked = true
		walls += 1
	end
end
-- the walls stand just outside the bounds
local x0, x1, z0, z1 = lo.X - T / 2, hi.X + T / 2, lo.Z - T / 2, hi.Z + T / 2
wall(V3(x0, 0, z0), V3(x1, 0, z0)) -- north
wall(V3(x1, 0, z0), V3(x1, 0, z1)) -- east
wall(V3(x1, 0, z1), V3(x0, 0, z1)) -- south (out at sea)
wall(V3(x0, 0, z1), V3(x0, 0, z0)) -- west

map:SetAttribute("WorldMin", lo)
map:SetAttribute("WorldMax", hi)
map:SetAttribute("SeaLevel", RN.SeaLevel)
return string.format("Bounds: %d wall pieces; WorldMin %s, WorldMax %s, SeaLevel %s", walls, tostring(lo), tostring(hi), tostring(RN.SeaLevel))
