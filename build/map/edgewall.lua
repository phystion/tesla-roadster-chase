-- build/map/edgewall.lua: the WORLD-EDGE WALLS beside the Coast highway's outer sides
-- (user, 2026-10-21: "make it so theres a barrier and car cant go outside the right side
-- wall going out of the map on the highway thats the end"). Where the Coast highway runs
-- along the world's east and west edges (RoadNetwork.WorldBounds), its outer barrier has
-- openings for the stunt walls (citystunts.lua) and the land behind ran on to the invisible
-- bounds. A continuous DP VEXA-style wall now closes that land off: a jersey barrier at the
-- foot and a corrugated sound wall on posts above it, 18 studs tall, 44 behind the stunt
-- wall rides and beside the elevated viaduct (cars launched off them). It follows the
-- ground from the north bound to the sea (x 3380 east, x -2190 west), so the strips
-- between the highway and the bounds are closed off end to end.
-- Rockets and flying stay capped by bounds.lua's 1020-stud walls.
-- Owns Map.EdgeWall. Run after roads.lua and citystunts.lua (reads Map.CityStunts to know
-- where the tall sections go).

local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local V3 = L.V3
local MAT = Enum.Material

local map = L.map()
local f = L.folder(map, "EdgeWall", true)
local report = {}

local COAST = RN.CoastBounds
local HALF = 33 -- Coast half width
local OFFSET = 80 -- east wall line from the Coast centre line (the east wall ride reaches x 3360)

-- tall where a stunt wall ride or the viaduct is close
local TALL_ZONES = {}
local cs = map:FindFirstChild("CityStunts")
for _, n in { "CoastEastWall", "ViaductRun" } do
	local m = cs and cs:FindFirstChild(n)
	if m then
		local cf, size = m:GetBoundingBox()
		table.insert(TALL_ZONES, { cf.Z - size.Z / 2 - 40, cf.Z + size.Z / 2 + 40 })
	end
end
local VIA = RN.Viaduct
table.insert(TALL_ZONES, { VIA.z0 - 40, VIA.z3 + 40 })
local function tallAt(z: number): boolean
	for _, t in TALL_ZONES do
		if z > t[1] and z < t[2] then
			return true
		end
	end
	return false
end

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { workspace.Terrain }
terrainParams.IgnoreWater = false
local function groundY(x: number, z: number): number
	local r = workspace:Raycast(V3(x, 300, z), V3(0, -400, 0), terrainParams)
	return if r then r.Position.Y else 0
end

local BARRIER = Color3.fromRGB(181, 181, 185)
local PANEL = Color3.fromRGB(122, 118, 108)
local segs, tallSegs = 0, 0
-- one wall piece from a to b (ground points), `tall` = 44 instead of 18
local function piece(a: Vector3, b: Vector3, tall: boolean)
	local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local len = d.Magnitude
	if len < 0.5 then
		return
	end
	local mid = (a + b) / 2
	local gy = math.min(groundY(a.X, a.Z), groundY(b.X, b.Z), groundY(mid.X, mid.Z))
	local top = math.max(groundY(a.X, a.Z), groundY(b.X, b.Z), groundY(mid.X, mid.Z))
	-- on a slope the piece runs from below its lowest ground to H above its highest, so it
	-- stays a full wall over Lighthouse Hill's flank too
	local H = (if tall then 44 else 18) + (top - gy)
	local base = gy - 2 -- sunk into the ground so slopes never open a gap underneath
	local cf = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Z), Vector3.new(mid.X, 0, mid.Z) + d)
	-- jersey barrier foot
	L.part({ Name = "EdgeBarrier", Size = V3(2.4, 4.4 + (gy - base), len + 0.6), CFrame = cf + Vector3.new(0, base + (4.4 + gy - base) / 2, 0),
		Material = MAT.Concrete, MaterialVariant = "DP Barrier", Color = BARRIER, Parent = f })
	-- sound wall panel above it (collidable: it is the wall)
	local ph = H - 4.4
	L.part({ Name = "EdgeWallPanel", Size = V3(0.6, ph, len + 0.6), CFrame = cf * CFrame.new(0.6, 0, 0) + Vector3.new(0, gy + 4.4 + ph / 2, 0),
		Material = MAT.Metal, MaterialVariant = L.MV.MetalSheet, Color = PANEL, Parent = f, CastShadow = true })
	-- a post at the start of every piece
	L.part({ Name = "EdgeWallPost", Size = V3(1.6, H + 1, 1.6), CFrame = CFrame.new(a.X, gy + (H + 1) / 2, a.Z) * cf.Rotation * CFrame.new(1.2, 0, 0),
		Material = MAT.Metal, Color = Color3.fromRGB(70, 72, 76), Parent = f })
	segs += 1
	if tall then
		tallSegs += 1
	end
end

-- a polyline in pieces of ~40 studs
local function wall(points: { Vector3 })
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local len = (b - a).Magnitude
		local n = math.max(1, math.ceil(len / 30))
		for k = 0, n - 1 do
			local p0, p1 = a:Lerp(b, k / n), a:Lerp(b, (k + 1) / n)
			piece(p0, p1, tallAt((p0.Z + p1.Z) / 2))
		end
		L.breathe(10)
	end
end
local function arc(c: Vector3, r: number, a0: number, a1: number, steps: number): { Vector3 }
	local out = {}
	for k = 0, steps do
		local a = math.rad(a0 + (a1 - a0) * k / steps)
		table.insert(out, c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
	end
	return out
end

local seaEnd = RN.shoreZ(COAST.X1) + 160
local WB = RN.WorldBounds
-- EAST: a straight line from the north bound to the sea, just outside the Coast's east side
-- and its wall ride (x <= 3360): the strip to the east bound is closed off end to end
wall({ Vector3.new(COAST.E + OFFSET, 0, WB.min.Z + 10), Vector3.new(COAST.E + OFFSET, 0, seaEnd) })
-- WEST: the same behind the Western Viaduct's skirt walls (x >= -2156)
wall({ Vector3.new(COAST.W - 190, 0, WB.min.Z + 10), Vector3.new(COAST.W - 190, 0, seaEnd) })

L.sanitize(f)
table.insert(report, string.format("edge walls: %d pieces (%d tall), %d parts", segs, tallSegs, L.count(f)))
return table.concat(report, "\n")
