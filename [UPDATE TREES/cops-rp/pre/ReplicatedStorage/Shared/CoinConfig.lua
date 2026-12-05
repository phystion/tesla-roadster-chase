--!strict
-- CoinConfig (2026-11-01, user: "Collect x coins across the map and then have floating rotated coins that play a
-- sfx when collected and maybe just +1 Coin in the notification container"; ProgressConfig.Metrics.coins): where
-- the coins float and every number about them. Clients draw them and notice a pick-up (Controllers/CoinController),
-- the server checks it and counts it (Services/CoinService); both get the same spots from points(): OnRoads coins
-- spread evenly along the road list with a fixed seed, plus the roofs below, so a few reward a climb or a flight.
-- Coins are per player: yours comes back RespawnAfter s after you took it, for you only; nobody else's are touched.
local RoadNetwork = require(script.Parent:WaitForChild("RoadNetwork"))

local CoinConfig = {
	OnRoads = 60,
	Seed = 20261101,
	Lift = 5.5, -- studs the coin's centre floats over the road
	EdgeMargin = 8, -- never closer to the road's edge than this
	Reach = 9, -- pick-up: your car or character's centre within this flat distance of the coin ...
	ReachY = 12, -- ... and this high
	RespawnAfter = 600,
	ServerReach = 70, -- the server's check (it sees a car late): flat studs + ServerPerSpeed x its speed
	ServerPerSpeed = 0.3,
	Size = 5.5, -- across
	Thick = 0.8,
	Spin = 2.4, -- rad/s
	Bob = 0.5, -- studs up and down
	BobRate = 2,
	Color = Color3.fromRGB(255, 198, 44),
	Face = Color3.fromRGB(255, 214, 80),
	Mark = Color3.fromRGB(196, 128, 10),
	DrawWithin = 450, -- studs from you
	Pool = 12, -- at most this many on screen (phones PoolPhone)
	PoolPhone = 8,
	FaceWithin = 260, -- the faces' SurfaceGuis stop drawing past this (the gold disc stays)
	-- Roofs of tall buildings across the map (scanned 2026-11-01: the middle of the roof, nothing above it)
	Roofs = {
		Vector3.new(1270, 250.2, -496), -- Uptown K
		Vector3.new(815, 246.0, -490), -- Uptown K
		Vector3.new(-234, 218.4, 79), -- Downtown K
		Vector3.new(512, 113.2, 2061), -- Coast Beachfront
		Vector3.new(1462, 108.7, 2123), -- Coast Beachfront
		Vector3.new(108, 105.9, 444), -- Downtown A
		Vector3.new(-190, 105.1, -411), -- Downtown G
		Vector3.new(284, 74.4, 60), -- Downtown building_01
		Vector3.new(1112, 71.9, 2087), -- Coast Beachfront
		Vector3.new(2056, 61.9, 2135), -- Coast Beachfront
		Vector3.new(-40, 54.0, -741), -- Showroom
		Vector3.new(313, 36.0, -292), -- Downtown Club
	},
}

local cached: { Vector3 }? = nil

-- Every coin's centre; the index is its id (the same on the server and every client).
function CoinConfig.points(): { Vector3 }
	if cached then
		return cached
	end
	local rng = Random.new(CoinConfig.Seed)
	local out = {}
	local total = 0
	for _, e in RoadNetwork.Edges do
		total += RoadNetwork.edgeLength(e)
	end
	local step = total / CoinConfig.OnRoads
	local nextAt = step * 0.5
	local run = 0
	for _, e in RoadNetwork.Edges do
		local len = RoadNetwork.edgeLength(e)
		local a, b = RoadNetwork.Nodes[e.a], RoadNetwork.Nodes[e.b]
		while nextAt < run + len do
			local p = a:Lerp(b, (nextAt - run) / len)
			local d = b - a
			local side = Vector3.new(-d.Z, 0, d.X).Unit
			local half = math.max(0, e.width / 2 - CoinConfig.EdgeMargin)
			p += side * rng:NextNumber(-half, half)
			table.insert(out, Vector3.new(p.X, p.Y + RoadNetwork.ROAD_TOP + CoinConfig.Lift, p.Z))
			nextAt += step * rng:NextNumber(0.75, 1.25)
		end
		run += len
	end
	for _, r in CoinConfig.Roofs do
		table.insert(out, r)
	end
	cached = out
	return out
end

return CoinConfig
