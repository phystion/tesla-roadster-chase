-- build/map/edgeblock.lua (traffic agent, 2026-10-27; user: "the invisible barrier wall right? i
-- put the car past the wall which shouldnt be accesible since theres nothing on the other side"):
-- invisible full-height walls right behind the visible edge walls (Map.EdgeWall's east and west
-- walls, Map.EdgeWallNorth), so nothing past them can be reached by driving or flying. The world
-- bounds (bounds.lua) stand 10 (north) to 220 (east) studs further out and stay as they are (the
-- server safety net reads them). Nothing of the game lies past these lines (checked: no spawns,
-- stunt pieces, garages, ride walls or road nodes; only scenery trees).
-- Same construction as bounds.lua's walls: Transparency 1, CanCollide, CanQuery / CanTouch off
-- (cameras and probes ignore them), no shadow, Smooth, under the 2048-stud part limit, in a
-- Persistent model so a client-owned car always has them whatever streams.
-- Owns Map.EdgeBlock (tag EdgeBlock2026_10_27). Revert: delete Map.EdgeBlock.
-- Run after edgewall.lua and northwall.lua (it follows their lines).

local HttpService = game:GetService("HttpService")
local L = loadstring(HttpService:GetAsync("http://127.0.0.1:58761/build/map/lib.lua", true))()
local RN = L.roads()
local V3 = L.V3

local TAG = "EdgeBlock2026_10_27"
local COAST, WB = RN.CoastBounds, RN.WorldBounds
local EAST, WEST = COAST.E + 80, COAST.W - 190 -- edgewall.lua's east / west wall lines
local NORTH = WB.min.Z + 10 -- northwall.lua's line
local OUT = 1.5 -- from a wall's line to the inner face of its invisible wall (the barrier foot is 2.4 wide)
local T = 24 -- thickness
local MAXLEN = 2000
local Y0, Y1 = WB.min.Y, WB.max.Y

local map = L.map()
local old = map:FindFirstChild("EdgeBlock")
if old then
	old:Destroy()
end
local f = Instance.new("Model")
f.Name = "EdgeBlock"
f.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
f.Parent = map
L.tag(f, TAG)

local count = 0
-- an invisible wall whose inner face runs a -> b (flat points), T thick on the outward side
local function block(a: Vector3, b: Vector3, outward: Vector3)
	local len = (b - a).Magnitude
	local n = math.ceil(len / MAXLEN)
	for k = 0, n - 1 do
		local p0, p1 = a:Lerp(b, k / n), a:Lerp(b, (k + 1) / n)
		local mid = (p0 + p1) / 2 + outward * (T / 2)
		L.part({
			Name = "EdgeBlockWall", Size = V3(T, Y1 - Y0, (p1 - p0).Magnitude + T),
			CFrame = CFrame.lookAt(V3(mid.X, (Y0 + Y1) / 2, mid.Z), V3(mid.X + (p1.X - p0.X), (Y0 + Y1) / 2, mid.Z + (p1.Z - p0.Z))),
			Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = Enum.Material.SmoothPlastic, Tags = { TAG }, Parent = f,
		})
		count += 1
	end
end

-- north: behind Map.EdgeWallNorth, corner to corner (overlapping the east / west ones)
block(V3(WEST - OUT - T, 0, NORTH - OUT), V3(EAST + OUT + T, 0, NORTH - OUT), V3(0, 0, -1))
-- east and west: behind Map.EdgeWall, from the north wall to the south bound (over the sea too)
block(V3(EAST + OUT, 0, NORTH - OUT - T), V3(EAST + OUT, 0, WB.max.Z), V3(1, 0, 0))
block(V3(WEST - OUT, 0, NORTH - OUT - T), V3(WEST - OUT, 0, WB.max.Z), V3(-1, 0, 0))

return string.format("edge block: %d invisible walls (north z %.1f, east x %.1f, west x %.1f; y %.0f .. %.0f)",
	count, NORTH - OUT, EAST + OUT, WEST - OUT, Y0, Y1)
