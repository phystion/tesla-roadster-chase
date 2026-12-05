--!strict
-- Stops: the places the driver can take the car. Each is data — the map builder
-- puts the shop and its glowing drive-in pad here, the server awards the
-- first-arrival bonus, and the makeup studio unlocks the perk for that crew.
--
-- unlocks: what the crew's glam artist gets for the rest of the ride
--   palette = "Neon" | "Chrome" | "Pastel"   sticker = MakeupData sticker id
--   accessory = accessory id (STYLE tab)
--   steady = seconds of calmer brush hands

local Stops = {}

local V = Vector3.new
local C = Color3.fromRGB

Stops.List = {
	{
		id = "cafe", name = "Cloud Cafe", glyph = "coffee", color = C(47, 201, 226),
		zone = V(-30, 0, 131), building = V(-30, 0, 92), facing = V(0, 0, 1), size = V(56, 26, 40),
		wall = C(255, 244, 214), roof = C(110, 200, 230), awning = C(47, 201, 226),
		perk = "Calm latte: steady hands", unlocks = { steady = 60 },
	},
	{
		id = "beauty", name = "Glow Beauty", glyph = "lipstick", color = C(255, 79, 163),
		zone = V(230, 0, -101), building = V(230, 0, -60), facing = V(0, 0, -1), size = V(60, 30, 42),
		wall = C(255, 222, 236), roof = C(255, 120, 180), awning = C(255, 79, 163),
		perk = "Neon colours", unlocks = { palette = "Neon" },
	},
	{
		id = "boutique", name = "Sparkle Boutique", glyph = "gem", color = C(169, 131, 255),
		zone = V(-290, 0, -351), building = V(-290, 0, -310), facing = V(0, 0, -1), size = V(58, 30, 40),
		wall = C(236, 228, 255), roof = C(150, 120, 240), awning = C(169, 131, 255),
		perk = "Chrome colours + gem stickers", unlocks = { palette = "Chrome", sticker = 3 },
	},
	{
		id = "flowers", name = "Petal Flowers", glyph = "flower", color = C(110, 216, 182),
		zone = V(-411, 0, 15), building = V(-370, 0, 15), facing = V(-1, 0, 0), size = V(52, 24, 38),
		wall = C(226, 255, 240), roof = C(90, 190, 150), awning = C(255, 150, 190),
		perk = "Pastel colours + flower crown", unlocks = { palette = "Pastel", sticker = 4, accessory = 3 },
	},
	{
		id = "icecream", name = "Sprinkle Ice Cream", glyph = "icecream", color = C(255, 184, 0),
		zone = V(91, 0, 265), building = V(50, 0, 265), facing = V(1, 0, 0), size = V(50, 24, 36),
		wall = C(255, 246, 220), roof = C(255, 160, 190), awning = C(255, 196, 60),
		perk = "Butterfly stickers", unlocks = { sticker = 6 },
	},
	{
		id = "beach", name = "Sunny Beach", glyph = "umbrella", color = C(255, 140, 90),
		zone = V(369, 0, 265), building = V(418, 0, 265), facing = V(-1, 0, 0), size = V(34, 18, 26),
		wall = C(255, 236, 200), roof = C(70, 200, 220), awning = C(255, 140, 90),
		perk = "Heart sunnies", unlocks = { accessory = 6 },
	},
	{
		id = "salon", name = "Curl Salon", glyph = "scissors", color = C(255, 120, 120),
		zone = V(-290, 0, 381), building = V(-290, 0, 340), facing = V(0, 0, 1), size = V(56, 28, 40),
		wall = C(255, 232, 226), roof = C(240, 110, 120), awning = C(255, 120, 120),
		perk = "Sparkly star clips", unlocks = { accessory = 5 },
	},
	{
		id = "mall", name = "Star Mall", glyph = "bag", color = C(255, 200, 60),
		zone = V(109, 0, -235), building = V(220, 0, -235), facing = V(-1, 0, 0), size = V(150, 40, 170),
		wall = C(255, 250, 238), roof = C(255, 200, 60), awning = C(255, 200, 60),
		perk = "Tiara + big bonus", unlocks = { accessory = 2 }, bonusMult = 1.4,
	},
}

Stops.ById = {}
for i, s in Stops.List do
	s.order = i
	Stops.ById[s.id] = s
end

Stops.ZONE_RADIUS = 22 -- studs from the pad centre
Stops.ARRIVE_SPEED = 16 -- must be slower than this (studs/s) to count as parked
Stops.BONUS_BY_RANK = { 150, 100, 70, 50, 30, 20, 20, 20 }

function Stops.bonusFor(stopId: string, rank: number): number
	local s = Stops.ById[stopId]
	local base = Stops.BONUS_BY_RANK[rank] or 20
	return math.floor(base * ((s and s.bonusMult) or 1) + 0.5)
end

return Stops
