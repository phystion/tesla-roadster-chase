--!strict
-- AdminAbuse/DropConfig: the MONEY DROP (2026-11-13, user: "it starts where players collect money bags over a certain x
-- amount of time. and i drop a certain amount over a server , like 1mil cash, 5mil cash ,etc which lasts x time. The
-- collect should be like the coin collect but with random money bags amounts").
-- An admin types an amount and a time; every server drops that amount as money bags that fall from the sky near its
-- players for the first Rain share of the time and lie there until the time is up. A bag is one player's: the first
-- to drive or walk into it gets what is in it (the server checks, Lib/AdminDrop); nobody knows what a bag holds until
-- it is taken. Bags pay their own amount: no cash pass, VIP or CASH x multiplier on them, so a server never gives out
-- more than was typed. Clients draw them (Controllers/MoneyDropController). Every number is here.

local DropConfig = {
	DefaultSeconds = 180, -- when no time is typed
	MinSeconds = 20,
	MaxSeconds = 30 * 60,
	MinAmount = 1000,
	MaxAmount = 100000000, -- a server's whole drop
	Rain = 0.8, -- bags fall during this share of the time; the rest is for picking up what still lies there
	PerSecond = 1.2, -- bags a second while it rains ...
	MinBags = 20, -- ... but never fewer than this ...
	MaxBags = 400, -- ... or more than this in one drop
	MinValue = 50, -- no bag holds less (fewer bags instead: at most one per MinValue x Spread of the amount)
	Spread = 5,
	-- Kinds of bag: share = how many of the bags, weight = how much of the money one holds against a small one,
	-- size = how big it is drawn, color = its cloth. The last kind takes what rounding leaves over.
	-- Every bag is golden (user, 2026-11-13: "make the money bags all golden too"; they were canvas, green, gold and
	-- bright gold by kind): the coins' gold, in metal (Gold / Material / Reflectance below); a kind shows by its size.
	Kinds = {
		{ id = "small", share = 0.6, weight = 1, size = 1, color = Color3.fromRGB(255, 198, 44) },
		{ id = "mid", share = 0.27, weight = 3, size = 1.3, color = Color3.fromRGB(255, 198, 44) },
		{ id = "big", share = 0.1, weight = 8, size = 1.7, color = Color3.fromRGB(255, 198, 44) },
		{ id = "jackpot", share = 0.03, weight = 24, size = 2.3, color = Color3.fromRGB(255, 198, 44) },
	},
	Jitter = 0.35, -- a bag's share of the money varies by this much either way

	-- where a bag lands: on a road near one of the players in turn
	Near = { 40, 190 }, -- studs from them when they stand or crawl
	Ahead = { 110, 330 }, -- studs ahead of them when they drive faster than AheadSpeed, within AheadAngle either side
	AheadSpeed = 25,
	AheadAngle = 65, -- degrees
	EdgeMargin = 7, -- never closer to the road's edge
	Apart = 16, -- studs between two bags lying there (tries again a few times)
	Widen = 0.5, -- each further try for a spot looks this much further out (x1, x1.5 .. x3.5): the roads round a parked player fill up
	Stray = 1.3, -- a bag aimed this far from a player lands at most x this far from them (the nearest road may be further: tries again)
	Lift = 3.2, -- a bag's centre over the road (x its size)

	-- the fall
	FallHeight = 150,
	FallTime = 1.7,

	-- pick-up, as the coins': the client notices, the server checks
	Reach = 9, -- flat studs from the bag (+ its size) ...
	ReachY = 13, -- ... and this high
	ServerReach = 60, -- the server's check (it sees a car late): studs + ServerPerSpeed x its speed
	ServerPerSpeed = 0.3,

	-- the look
	Mesh = "rbxassetid://4667191660", -- a plain sack ("NOT_TILTED_MONEY_BAG", TheOfficialFuzionrbx, public), 1.44 x 1.91 x 1.07
	MeshSize = Vector3.new(1.436, 1.907, 1.065),
	Height = 5.6, -- studs tall at size 1
	Gold = Color3.fromRGB(255, 198, 44), -- every bag's colour (= CoinConfig.Color)
	Material = Enum.Material.Metal, -- as the coins
	Reflectance = 0.15,
	Spin = 1.6, -- rad/s
	Bob = 0.45,
	BobRate = 2,
	Sign = Color3.fromRGB(34, 110, 52), -- the $ on it
	SignEdge = Color3.fromRGB(16, 56, 26),
	DrawWithin = 520, -- studs from you
	Pool = 18, -- at most this many drawn (phones PoolPhone)
	PoolPhone = 11,
	Popup = Color3.fromRGB(120, 230, 130),
	-- The bags' effects (AdminAbuse/BagGlow): a golden version of the LEVEL-UP burst in the user's game Dive For Eggs (user,
	-- 2026-11-14: "make it the vfx a golden version of what it looks like when someone levels up in dive for eggs"; the first
	-- try that day, that game's rare-egg glow at full strength: "the shine for the money bags is way too bright and large").
	-- On a bag: the burst's shine aura, always on. Picked up: the whole burst once (shine + confetti), in place of the sparkles.
	-- Enabled = false: neither (the plain sparkles come back).
	Glow = {
		Enabled = true,
		-- gold: that game's colours keep their brightness; their hue goes to Hue (+- HueSpread / 2 by how far round the wheel
		-- they were), their strength is capped at Sat
		Hue = 0.115,
		HueSpread = 0.05,
		Sat = 0.85,
		Ref = 5, -- that game's burst is sized for a character about this tall (studs): a bag's is x its height / Ref
		-- the aura on a bag, against the level-up's own (1 = as it is there): size, brightness, how solid, how many
		Scale = 0.7,
		Bright = 0.6,
		Alpha = 0.55,
		Rate = 0.6,
		LiteRate = 0.6, -- phones: x this many again
		-- the burst at a pick-up
		BurstScale = 0.8,
		BurstBright = 0.7,
		BurstAlpha = 0.7, -- its shine flash
		LiteBurst = 0.5, -- phones: x this many ribbons, stars and specks
	},

	-- the clock in the banner (UI/AdminBanner)
	Title = "MONEY DROP",
	TitleColor = Color3.fromRGB(120, 230, 130),
	TitleEdge = Color3.fromRGB(14, 60, 22),
	EndHold = 6, -- s your total stays up after the time is over

	-- (2026-11-13) the MONEY RUN's bags (Lib/AdminDrop's supply; their numbers are Shared/AdminAbuse/EventConfig.Bags) are numbered
	-- from here up, a drop's own 1 .. MaxBags: "I took bag n" says which is meant, and a client draws the two side by side
	SupplyBase = 1000000,
}

local function kind(id: string): any
	for _, k in DropConfig.Kinds do
		if k.id == id then
			return k
		end
	end
	return DropConfig.Kinds[1]
end
DropConfig.kind = kind

-- Rounded down to two leading digits (4,567 -> 4,500; 123,456 -> 120,000), never under MinValue.
local function nice(v: number): number
	v = math.max(DropConfig.MinValue, math.floor(v))
	local step = 10 ^ math.max(0, math.floor(math.log10(v)) - 1)
	return math.max(DropConfig.MinValue, math.floor(v / step) * step)
end
DropConfig.nice = nice

function DropConfig.clampAmount(amount: number): number
	return math.clamp(math.floor(amount), DropConfig.MinAmount, DropConfig.MaxAmount)
end

function DropConfig.clampSeconds(seconds: number): number
	return math.clamp(math.floor(seconds), DropConfig.MinSeconds, DropConfig.MaxSeconds)
end

-- How many bags a drop of this amount over this long is.
function DropConfig.count(amount: number, seconds: number): number
	local n = math.floor(seconds * DropConfig.Rain * DropConfig.PerSecond)
	n = math.clamp(n, DropConfig.MinBags, DropConfig.MaxBags)
	return math.max(1, math.min(n, amount // (DropConfig.MinValue * DropConfig.Spread)))
end

-- The bags of one drop: { { kind = id, value = $, at = seconds after its start } }, in the order they fall. Their
-- values add up to `amount` exactly. The same seed gives the same bags.
function DropConfig.bags(amount: number, seconds: number, seed: number): { any }
	local rng = Random.new(seed)
	local n = DropConfig.count(amount, seconds)
	-- kinds by share, the biggest kinds first so a small drop still has one of each it can
	local list: { any } = {}
	local kinds = DropConfig.Kinds
	local given = 0
	for i = #kinds, 2, -1 do
		local c = math.floor(n * kinds[i].share + 0.5)
		if i == #kinds and n >= 8 then
			c = math.max(1, c)
		end
		c = math.min(c, n - given)
		for _ = 1, c do
			table.insert(list, { kind = kinds[i].id, w = kinds[i].weight * (1 + rng:NextNumber(-DropConfig.Jitter, DropConfig.Jitter)) })
		end
		given += c
	end
	for _ = given + 1, n do
		table.insert(list, { kind = kinds[1].id, w = kinds[1].weight * (1 + rng:NextNumber(-DropConfig.Jitter, DropConfig.Jitter)) })
	end
	local sum = 0
	for _, b in list do
		sum += b.w
	end
	local paid = 0
	local top, topW = list[1], -1
	for _, b in list do
		b.value = nice(amount * b.w / sum)
		paid += b.value
		if b.w > topW then
			top, topW = b, b.w
		end
		b.w = nil
	end
	-- what rounding left: the biggest bag carries it; if rounding took too much (small bags held up at MinValue), the
	-- biggest bags give it back
	local diff = amount - paid
	if diff >= 0 then
		top.value += diff
	else
		local byValue = table.clone(list)
		table.sort(byValue, function(a, b)
			return a.value > b.value
		end)
		for _, b in byValue do
			local take = math.min(-diff, b.value - DropConfig.MinValue)
			b.value -= take
			diff += take
			if diff >= 0 then
				break
			end
		end
	end
	-- shuffled, then spread over the rain
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	local rain = seconds * DropConfig.Rain
	for i, b in list do
		b.at = rain * (i - 1 + rng:NextNumber(0.1, 0.9)) / #list
	end
	return list
end

-- "$1,234,567"
function DropConfig.money(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. out
end

-- "$1M", "$2.5M", "$750K", "$1,250" (an announcement's short form)
function DropConfig.short(n: number): string
	if n >= 1000000 then
		local m = n / 1000000
		return "$" .. (if m == math.floor(m) then tostring(math.floor(m)) else string.format("%.1f", m)) .. "M"
	elseif n >= 10000 and n % 1000 == 0 then
		return "$" .. tostring(n // 1000) .. "K"
	end
	return DropConfig.money(n)
end

return DropConfig
