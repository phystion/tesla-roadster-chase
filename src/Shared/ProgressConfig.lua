--!strict
-- ProgressConfig: crates, daily rewards, quests, Robux products and player settings (2026-10-20,
-- user: "give a ui option for player to use for better engines -> robux upgrade or a lot of
-- cash, money to purchase for different changes of car, add quests, daily rewards, settings";
-- then "have players get items from crates and some form just purchasing" and "add robux
-- purchases for higher tier items or items that progress like engine, wing"). The car items
-- themselves (slots, prices, rarities, engine / wing stats) are rows in Config.Cosmetics.
-- Server (ShopService, ProgressionService) and UI read the same numbers and helpers here.
--
-- Paid random items: crates are bought with cash (earned in game) or Robux (Crate_* products) and
-- every crate shows its drop odds before purchase. Robux also buys specific items (engines,
-- Gull-Wing doors), cash packs, the one-time Starter Pack and five game passes (Passes below).
-- Because cash and Robux both buy crates, the cash packs, the Robux crates and the Starter Pack
-- (it holds a crate) are hidden for players whose PolicyService.ArePaidRandomItemsRestricted is
-- true (ShopService sets the player attribute PaidRandomRestricted).
--
-- 2026-10-28 income rework (user-approved; the start calibrated to the reference game Kukirin Life,
-- ~2.4 h of driving for its $20k scooter; the whole climb ~6-7 h, the level 5s ~2 h): the beginning
-- is cut (ChaseConfig: driving MaxPerSecond 6 -> 3, stunts 150 / 120 / 80 -> 50 / 40 / 25, air roll
-- 10 -> 3, takedown 60 -> 30, NORMAL 12/s -> 4/s; fines unchanged: 400 / 1,200, the new EXTREME /
-- INSANE 2,500 / 5,000), HARD / EXTREME / INSANE pay as before the cut (25 / 50 / 100 per s; since
-- 2026-10-29 6 / 12 / 25, user: "I made 100k super fast ... make it 4/s, 6/s 12/s, 25/s": the climb
-- below is now slower);
-- upgrades 500 / 3,000 / 25,000 / 85,000 / 185,000 (Config). Model (a new player without passes,
-- typical skill): casual free roam ~$7.6k/h ($20k in ~2.6 h); stock car to Speed / Handling / Boost 5
-- + Hyper ~7 h, the three level 5s ~2 h. Quests, daily, FREE, starters, career and the Robux packs
-- are unchanged. The v3 model below is out of date.
--
-- Economy model (2026-10-23 economy pass, then v2 the same day, both user-approved; every
-- multiplier included, from the code):
--   sources   driving $/s = 3 x min(v/top, 1.3)^1 (v3; was ^2) x 0.5^(fatigue/120) x IncomeMulti, 0 under
--             30 % of top; fatigue +1/s earning, -1/s not, -20 per paid trick / near miss;
--             IncomeMulti = min(AirMulti x NearMulti, 3) (ChaseConfig.Rewards); in a chase
--             x StuntMult (1.5 / 2) into the pot.
--             chase pot P x (1 + G x min(t, 300)/60) per s while moving 20+ with a cop <= 200
--             studs (NORMAL 12 -> 27/s, HARD 25 -> 68.75/s; to T <= 300 s: P.T + P.G.T^2/120);
--             caught = pot - Fine (400 / 1,200).
--             stunts $70-150 x 23 features (once per 12-15 s each, repeats in 60 s x 0.5^n),
--             capped by ChaseConfig.Rewards.CashBucket (900 + 12/s = $720/min free roam).
--             near miss (70+ studs/s, side gap ChaseConfig.Traffic.NearMissMin..Max, token bucket
--             NearMissBurst / NearMissRate): no cash since 2026-10-23 (user: "make near misses a x
--             multiplier"); NearMulti x1.6 / 1.84 / 1.94 -> x2, held 6 s, then -0.3/s. It also
--             resets driving fatigue: a casual's ~3.5/min averages x1.23 and keeps fatigue low
--             (with none, driving income decays to ~1/6 over an hour). Air: x1.1 from ~0.1 s.
--             Props pay nothing; takedown $60 x StuntMult. No offline income; idle = $0; a
--             W-hold macro is fatigue-capped ($520 per endless hold, <= ~$90/min on / off).
--             Cash passes (v2): 2x Cash x2, VIP x1.25 (both x2.5) on everything above (cash
--             earned in play); never on packs, refunds, quests / daily / FREE / Starter Pack.
--   v3 rescale (2026-10-24, user: "we need to lower the ceiling price of things ... it should max
--             out at a much lower amount", reference game: $1 / $2 / $3 per s slow / mid / top, a
--             $2.5k-$20k cash ladder, $1k daily; "ours should take longer but not 2 months longer").
--             Every cash price and lump-sum reward / 10-30 (cheap things less), driving income
--             linear in speed (DriveIncome.Exponent 2 -> 1), chase pot / stunts / fines unchanged.
--             Saved cash, owned items and levels were NOT touched (user: "do not touch anyones data").
--   players   ($/min of play, x1) casual free roam ~$164 (~$9.8k/h); NORMAL chaser ~$550 (~$33k/h;
--             ~$1.1k once upgraded); typical = 75 % free roam + 25 % chases ~$15.6k/h; adversarial
--             stock NORMAL ring chases ~$1.9k/min, maxed HARD ~$4.3k/min (ceiling ~$6.3k).
--             Cash passes (2x Cash x2, VIP x1.25, both x2.5) multiply cash earned in play only.
--   times     (hours of play, 1 h a day, crates' drops included; econ_loadout4.py) realistic best
--             loadout = all 15 upgrades ($72,325) + Hyper + Sport wing ($43k) + top looks ($21.4k)
--             = $136,725: typical 6.1 h (upgrades done at 3.8 h), casual 11 h, chaser 2.8 h,
--             farmer 0.9 h; with 2x Cash 3.2 / 6.0 / 1.4 h. Everything cash-buyable $233,225:
--             typical 9.5 h, casual 18 h, chaser 4.1 h, farmer 1.3 h. (v2 was 75 / 115 / 37 h.)
--   first     tutorial chase pot $1-5k (NORMAL rates), FREE $1.5k, daily $400, starters $1.35k:
--   session   a Sport engine / Signature Red at once, the Race engine inside the first hour,
--             Hyper (the top cash item, $25k) after ~1.3 h typical / 2 h casual of saving.
--   prices    paint $300-3k, rims $800-3k, tint $400-1.2k, cabin $1.2-2k, glow $1.5-5.5k, jets
--             $1.2-4.2k, trail $3.2-5.5k, Gull-Wing $4k; engines $2.5k / $9k / $25k, wings $3.5k /
--             $11k / $18k; upgrades Boost / Speed 100 / 400 / 1,800 / 6,000 / 18,000, Handling x0.75
--             (looks are the cheap part, performance the slow part).
--   crates    Street $5,000 (fresh EV ~$6.1k = 1.2x), Pro $20,000 (~$17k = 0.86x) since 2026-10-27; refund EV
--             23 % / 15 % (Rarity.refund), so buy-open-refund stays a loss loop.
--   robux     packs 49 / 199 / 799 R$ = $3,000 / $20,000 / $100,000 (1.63 / 1.00 / 0.80 R$ per $100);
--             items cheaper than through a pack: engines 25 / 79 / 179, Gull-Wing 35, crates 12 /
--             25 (a Robux crate's refund EV ~32-35 cash per R$, under every pack); Starter Pack 49 R$
--             ($8k + Pro crate + Signature Red ~ $13k; once, first 3 days). Passes: Roadster Aurora
--             199 (the hero offer), 2x Cash 199, VIP 149, Galaxy Violet / Rose 79 (unchanged). Every `robux` number is a reference
--             only (managed pricing; the UI reads live prices).
--   daily     server UTC day, one claim per day, streak resets after a missed day: a week is
--             $6.1k + 1 Street + 2 Pro crates.
--   quests    3 per UTC day picked from the user id + day (rejoining never rerolls), counted
--             on the server from server events only; $1.75k + 1 Street crate per day max.
--   starter   six one-step missions shown before the daily quests and career: each pays once
--             ever ($1.35k total); PLAY counts only seconds in which you actually moved (car or
--             character, 2+ studs per half second within the last 8 s), never idling. Since
--             2026-10-31 a seventh, first, for tutorial players only: the tutorial's police chase,
--             $1,500 (level 1 of JETS, Speed and Handling), claimed in the tutorial right after the catch.
--             The career chain pays once ($17.6k + a Pro crate over many hours).
--   (v1 / v2 history: CLAUDE.md "Economy pass".)
local ProgressConfig = {}

-- Rarity: colour + glow in every card (no rarity words on the cards).
-- (Exotic: 2026-11-06, the Roadster V2 alone, the rarest crate drop, above Mythic)
ProgressConfig.Rarities = { "Common", "Rare", "Epic", "Legendary", "Mythic", "Exotic", "Exclusive", "Career" }
-- refund = the cash a duplicate pays (~20-25 % of the rarity's average crate-item price; v3
-- 2026-10-24: 200 / 500 / 1,000 / 2,000, was 4,000 / 10,000 / 25,000 / 60,000). Collector refund
-- EV stays well under the crate price (header).
ProgressConfig.Rarity = {
	Common = { color = { 170, 178, 190 }, refund = 600 },
	Rare = { color = { 70, 160, 255 }, refund = 1500 },
	Epic = { color = { 175, 100, 255 }, refund = 3000 },
	Legendary = { color = { 255, 190, 60 }, refund = 6000 },
	-- Mythic (2026-10-27, user: "rainbow glow and trail are rarest"): the Pulse glow and the Rainbow
	-- trail only, above every priced item; its strips show a flowing rainbow (gradient, like
	-- Exclusive's aurora: Garage.rarityPaint). color = the flat fallback (odds dots, reveal border).
	Mythic = { color = { 255, 70, 190 }, refund = 10000, gradient = { { 255, 70, 70 }, { 255, 190, 50 }, { 80, 230, 110 }, { 70, 170, 255 }, { 190, 90, 255 } } },
	-- Exotic (2026-11-06, user: "Should be its own rarity"; the rarest crate item): the Roadster V2 (and, since 2026-11-21, Devlo X, sold for cash /
	-- Robux, user: "make devlo x the rarest"; the V2 is still the only Exotic in crates). Racing red flowing into white and silver; a duplicate pays 50,000.
	Exotic = { color = { 255, 40, 60 }, refund = 50000, gradient = { { 255, 40, 60 }, { 255, 255, 255 }, { 190, 196, 210 }, { 255, 40, 60 } } },
	-- Exclusive (2026-10-24, user: "it shouldnt be legendary, it needs to be its own rarity"): the
	-- ROADSTER AURORA pass set only, never in a crate (no crate lists it in odds, so it never rolls).
	-- color = the strip's flat fallback; gradient = the aurora palette that flows across every
	-- strip / border it fills (Garage.rarityPaint). refund only for completeness (no duplicates).
	Exclusive = { color = { 40, 235, 190 }, refund = 20000, gradient = { { 40, 235, 190 }, { 90, 255, 140 }, { 160, 90, 255 } } },
	-- Career (2026-11-01, user: "The last career quest should give like a sepcial yellow/career color"): Career
	-- Yellow only, the career's last reward (Config.Cosmetics.Paint), never in a crate or for sale. Its strips
	-- flow gold like Exclusive's aurora.
	Career = { color = { 255, 196, 40 }, refund = 20000, gradient = { { 255, 226, 96 }, { 255, 170, 20 }, { 255, 238, 140 } } },
	-- Event (2026-11-05): Admin Abuse's run prize (Admin Blue), never in a crate or for sale; blue and cyan like the paint (11-06; was orange).
	Event = { color = { 60, 150, 255 }, refund = 20000, gradient = { { 18, 70, 220 }, { 70, 225, 255 }, { 30, 110, 255 } } },
}

-- Crates: cash (cost) or Robux (product = a Products key: opened right away, the same roll).
-- odds = rarity -> percent (sums to 100). Items: every Config.Cosmetics row with crate = true,
-- uniform within its rarity. A duplicate pays Rarity.refund in cash.
ProgressConfig.CrateOrder = { "Street", "Pro", "Premium" }
-- 2026-10-27 (user: "crates, street needs to be 5000, pro crate needs to be 20k ... make it so that
-- the rarities match based on pricing. rainbow glow and trail are rarest"): items are ranked by
-- their cash price (Config.Cosmetics), Mythic = the rainbow glow / trail only. In both crates each
-- item of a tier is rarer than one of the tier below (Street per item 4.6 / 2.7 / 0.85 / 0.33 / 0.1 %,
-- Pro 4.0 / 3.9 / 3.5 / 1.5 % from Rare up), so the rainbows are the rarest drop of both. Fresh EV
-- ~$6.1k (Street, 1.2x its price) / ~$17k (Pro, 0.86x; with per-item odds falling by tier a Pro
-- crate can't pass ~$19.5k). Were $3,000 / $9,000 with Street 62 / 28 / 8.5 /
-- 1.5 and Pro 0 / 50 / 38 / 12 (Common / Rare / Epic / Legendary).
-- 2026-10-28 (user: "make street crate 10k and pro 25k, adjust robux prices too"): Street 5,000 ->
-- 10,000, Pro 20,000 -> 25,000, odds unchanged (the EV figures above are at the old prices).
-- 2026-10-30 (user: "make glow jets and trail prices scale up more. Max should be around 35-50k. consider
-- the crates and rarities to get these too"), then "make trails 7k 12k, 12k 18k and 20k 25k", then "jets
-- make white the 3k. jets make 8.5k 8k. and jets max make it 30k, glow max should be 35k, 25k, 20k, 12k
-- etc.", then "Move Ion Green" (to 20k): glow 4k .. 35k, jets 3k .. 30k, trails 12k / 18k / 25k, rarity by
-- price (Config.Cosmetics), so the crate tiers follow: Common 12, Rare 10 -> 7, Epic 12 -> 14, Legendary
-- 4 -> 5 (Street 0.33 -> 0.26 % each, Pro 3.5 -> 2.8 %); odds unchanged. Fresh EV at today's prices (crate-
-- only items at their tier's median, Mythic 60k): Street ~$6.1k -> ~$6.2k (0.62x), Pro ~$17.1k -> ~$17.2k
-- (0.69x).
ProgressConfig.Crates = {
	-- (2026-11-06, user: ".01% in 10k crate and .05% in the 25k crate": the Roadster V2, Exotic; taken from Common / Rare, so each still sums to 100;
	-- 2026-11-11, user: "pro crate and street crate have 10x odds for the roadster v2": 0.01 -> 0.1, 0.05 -> 0.5, again from Common / Rare;
	-- then "for pro crates, it takes around 1m dollars to get, for street make it adjusted accordingly": Pro 2.5 % = 40 crates = $1M on average;
	-- Street keeps its 1 / 5 of Pro: 0.5 % = 200 crates = $2M;
	-- then "make it .75% for pro and .05% for street": Pro 0.75 % (~133 crates, ~$3.3M), Street 0.05 % (2,000 crates, $20M);
	-- then, after the publish, "make pro .25 not .75": Pro 0.25 % (400 crates, $10M), then "keep it .75": Pro back to 0.75 %)
	Street = { name = "Street", cost = 10000, product = "Crate_Street", color = { 95, 227, 255 }, odds = { Common = 59.95, Rare = 30, Epic = 8.5, Legendary = 1.3, Mythic = 0.2, Exotic = 0.05 } },
	Pro = { name = "Pro", cost = 25000, product = "Crate_Pro", color = { 255, 190, 60 }, odds = { Common = 0, Rare = 41.5, Epic = 39, Legendary = 14, Mythic = 5, Exotic = 0.5 } },
	-- (2026-11-21, user: "for pro and street crates, adjust the roadster v2 to be the same it is now, .5% for pro, as for the pinks they need to be a
	-- higher percent than .75, like at least 1.25 or something": Pro Exotic 0.75 -> 0.5 (the V2: 200 crates, $5M on average); Pro Mythic 3 -> 5 =
	-- 1.25 % for each of its four pinks (Lambro Solo, Neon Rider, the Pulse glow, the Rainbow trail; they were 0.75 % each); Rare 43.25 -> 41.5.
	-- Street unchanged: the V2 0.05 %, Mythic 0.2 %. The Premium crate unchanged.)
	-- PREMIUM (2026-11-06, user: "Add a Premium Crate -> use Astra to make it look cool and make it so its a 1% chance of the Roadster V2, 4% of the rainbow pulse, 10%
	-- of the rainbow trail, 25% of the Plasma Pink Jet, 60% of the 24k Gold wheels. Each crate should cost 129 robux, and 499 for x5"): Robux only (no cash cost), odds
	-- per ITEM (`items`: slot, id, percent; they sum to 100), `odds` per rarity made from them below for the odds dots. product = one crate, product5 = five.
	-- (2026-11-07, user: "For premum adjust it so its 60% is the blue, 25% is purple etc, even if it doesnt match their rarities": a row's 4th value is the
	-- colour it shows in this crate, by its odds; the item keeps its own rarity everywhere else, and a duplicate pays its own rarity's refund)
	-- NEVER FREE (user, 2026-11-07: "we should NEVER give premium crates for free"): `neverFree` = only a Robux purchase puts one in the
	-- inventory (ShopService.grantProduct); ShopService:giveCrate refuses it for everyone else (codes, quests, career and daily rewards,
	-- missions, Admin Abuse's run, owner grants, anything later) and CodeService refuses a code row that names it.
	-- (2026-11-21, user, after playing the new cars: "update premium so the cars are the 4% solo and 10% for lambro cyclone , 25% for bike, and 60 %
	-- for orbit": the V2 1 %, Lambro Solo 4, Lambro Cyclone 10, Neon Rider 25, Orbit 60. Was V2 1, Pulse glow 4, Rainbow trail 10, Plasma Pink jets
	-- 25, 24k Gold rims 60; those stay in the Street / Pro crates by their rarity.)
	Premium = { name = "Premium", neverFree = true, product = "Crate_Premium", product5 = "Crate_Premium5", color = { 255, 80, 200 },
		items = { { "Body", "V2", 1, "Exotic" }, { "Body", "Solo", 4, "Mythic" }, { "Body", "Cyclone", 10, "Legendary" }, { "Body", "NeonRider", 25, "Epic" },
			{ "Body", "Orbit", 60, "Rare" } } },
}

-- A crate only a Robux purchase may give (Crates[id].neverFree: the Premium crate, user 2026-11-07). Unknown ids: false.
function ProgressConfig.neverFree(crateId: any): boolean
	local c = if type(crateId) == "string" then ProgressConfig.Crates[crateId] else nil
	return c ~= nil and c.neverFree == true
end

-- Daily rewards: claim once per UTC day; a missed day resets the streak to day 1; after day 7
-- the cycle starts again (the streak keeps counting).
ProgressConfig.Daily = {
	{ cash = 880 },
	{ cash = 1500 },
	{ crate = "Street" },
	{ cash = 2200 },
	{ cash = 3300 },
	{ crate = "Pro" },
	{ cash = 5500, crate = "Pro" },
}

-- Quest metrics (server-counted). kind count = adds up; best = highest value reached.
-- text = the quest's words, %s = the target (time words for unit "s": "5 minutes"); one = the words for a
-- target of 1 (user, 2026-11-01: "be more descriptive like Drive x miles, or play x Minutes"). group = goals
-- that never show at the same time (rollQuest; user: "If play x minutes is a quest then there shouldnt also
-- be a Drive x miles one"). Metrics without text are lifetime records only (no quest uses them).
--   miles / flyMiles   distance driven in your own car (server-sampled, teleports ignored) / while the FLY
--                      jets are on; fly = seconds on the jets
--   stunts             any paid stunt except AIR ROLL (a loop, wall ride, half-pipe, Creek Jump, Roof Gap; "Do x tricks"
--                      until 2026-11-01, user: "theres no "tricks" in this game"); loops / wallrides the named ones
--   nearMiss           near misses; flips = your own flips (double tap FLY, reported by your client, the server
--                      checks the spin; crash tumbles don't count); flipOvers = flips right over a car (the
--                      FLIP OVER near miss, TrafficService)
--   bumps              traffic cars hit hard enough to fly (user: "Bump Cars ... not slow speed bumps but enough
--                      speed to make a car fly and despawn": ChaseConfig.Traffic.Hits.Fly+, 95 MPH; the client
--                      reports it, TrafficService checks it)
--   takedowns          cops crashed in your chase: one you rammed so it flew, or one that hit traffic near you
--   climbs             building roofs reached up their walls (user: "Climb x buildings"; a RideWall building's
--                      roof, on the ground below a moment before, no FLY on the way; ProgressionService)
--   height             metres above street level (Config.MphPerStud: 2.5 studs = 1 m, the speedometer's scale).
--                      The FLY jets rise 60 studs (24 m) over whatever is under the car, so 50 m / 100 m mean a
--                      hill or a tall roof first (the tallest building, Uptown K, 244 studs)
--   props / trees / lamps   things you broke: anything / PropConfig kinds Tree / Lamp
--   coins              coins picked up (Shared/CoinConfig; CoinService checks)
--   fines              police chases that ended in a catch (each one fines you)
--   chaseTime / chaseHardTime / chaseExtremeTime / chaseInsaneTime   seconds spent in police chases, adding up
--                      over chases (a catch keeps what you have): any mode / HARD or harder / EXTREME or harder /
--                      INSANE (user: "Escape police on Hard for 10 minutes is medium, hard is 10 minutes for 4 or
--                      5 star - use names instead of 4 or 5 star")
--   chase / chaseHard  longest single chase (records only); crates = crates bought with cash (record only)
--   opens              crates opened (ShopService); active = seconds of active play (not AFK)
--   chases             police chases played to the catch (the tutorial's starter mission)
ProgressConfig.Metrics = {
	miles = { kind = "count", icon = "road", text = "Drive %s miles", one = "Drive 1 mile", group = "pace", decimals = true },
	active = { kind = "count", icon = "clock", unit = "s", text = "Play %s", group = "pace" },
	stunts = { kind = "count", icon = "stunt", text = "Do %s stunts", one = "Do a stunt" },
	loops = { kind = "count", icon = "loopPath", text = "Do %s loops", one = "Do a loop" },
	wallrides = { kind = "count", icon = "wall", text = "Do %s wall rides", one = "Do a wall ride" },
	nearMiss = { kind = "count", icon = "near", text = "Get %s near misses", one = "Get a near miss" },
	fly = { kind = "count", icon = "fly", unit = "s", text = "Fly for %s", group = "fly" },
	flyMiles = { kind = "count", icon = "fly", text = "Fly %s miles", one = "Fly 1 mile", group = "fly", decimals = true },
	height = { kind = "best", icon = "height", text = "Reach %s m high" },
	mph = { kind = "best", icon = "speed", text = "Reach %s MPH" },
	bumps = { kind = "count", icon = "crash", text = "Bump %s cars", one = "Bump a car" },
	flips = { kind = "count", icon = "flip", text = "Flip %s times", one = "Do a flip", group = "flips" },
	flipOvers = { kind = "count", icon = "flip", text = "Flip over %s cars", one = "Flip over a car", group = "flips" },
	climbs = { kind = "count", icon = "building", text = "Climb %s buildings", one = "Climb a building" },
	props = { kind = "count", icon = "prop", text = "Break %s objects", one = "Break an object", group = "breaks" },
	trees = { kind = "count", icon = "fir", text = "Break %s trees", one = "Break a tree", group = "breaks" },
	lamps = { kind = "count", icon = "lamp", text = "Break %s light posts", one = "Break a light post", group = "breaks" },
	coins = { kind = "count", icon = "coin", text = "Collect %s coins", one = "Collect a coin" },
	fines = { kind = "count", icon = "cash", text = "Pay %s fines", one = "Pay a fine" },
	takedowns = { kind = "count", icon = "takedown", text = "Take down %s cops", one = "Take down a cop" },
	chaseTime = { kind = "count", icon = "police", unit = "s", text = "Survive police chases for %s", group = "police" },
	chaseHardTime = { kind = "count", icon = "police", unit = "s", text = "Survive HARD chases for %s", group = "police" },
	chaseExtremeTime = { kind = "count", icon = "police", unit = "s", text = "Survive EXTREME chases for %s", group = "police" },
	chaseInsaneTime = { kind = "count", icon = "police", unit = "s", text = "Survive INSANE chases for %s", group = "police" },
	opens = { kind = "count", icon = "crate", text = "Open %s crates", one = "Open a crate" },
	chases = { kind = "count", icon = "police", text = "Finish %s police chases", one = "Finish a police chase" }, -- (caught; any police mode)
	chase = { kind = "best", icon = "police", unit = "s" },
	chaseHard = { kind = "best", icon = "police", unit = "s" },
	crates = { kind = "count", icon = "crate" },
}
ProgressConfig.StudsPerMile = 2880 -- 3600 s x (1 / Config.MphPerStud 1.25) studs per mph-hour

-- The quests after the starter missions: one Easy, one Medium and one Hard slot. Until 2026-11-01 they
-- were the day's three quests (fixed per user and UTC day). Since then (user: "instead of daily quests make a
-- quest once someone completes it reset after 2 hours, after 24 then the quests auto reset completed or
-- not") each slot gets a new quest QuestRenew.AfterClaim s after its quest was claimed, and QuestRenew.Life s
-- after it was given, claimed or not (ProgressionService; random from the slot's pool, rollQuest). Each quest
-- has its own cash, $20,000 at most (user: "Make quests scale up but no quest should go above $20k MAX thats
-- for the hardest ones"). `mode` = only offered once that police mode is unlocked (ChaseConfig.locked). Ids
-- are never reused for another goal (a saved quest keeps its progress by id).
-- User's tiers (2026-11-01): "pay 5 fines is medium. take down 5 cops is medium, loops should be medium max,
-- dont do 10 loops quest. 50 near misses is medium, bump x cars is medium max same with flip over x cars. no
-- bump quest for hard, or flip over 50 cars for hard. climb 5 buildings is easy, 15 is medium, 40 is hard ...
-- Escape police on Hard for 10 minutes is medium, hard is 10 minutes for 4 or 5 star ... Survive a police chase
-- for x minutes should be medium max - and should be 10 mins medium and 5 on easy. remove shop quests."
-- `needsCrate` = only offered to a player with an unopened crate, so it never means buying one (user: "in quests
-- remove buy crate quests"). AfterStarter = the quest the Easy slot gets as the starter list is finished, if it is on
-- offer then (user: "Open a crate should not be a starter quest, it should be a daily quest after starter quests are
-- complete": the crate is PLAY 10:00's reward).
ProgressConfig.QuestTiers = { "Easy", "Medium", "Hard" }
ProgressConfig.AfterStarter = "e_open"
ProgressConfig.QuestRenew = { AfterClaim = 2 * 3600, Life = 24 * 3600 }
ProgressConfig.QuestPool = {
	Easy = {
		{ id = "e_play", metric = "active", target = 300, cash = 1000 },
		{ id = "e_drive", metric = "miles", target = 3, cash = 1000 },
		{ id = "e_tricks", metric = "stunts", target = 3, cash = 1000 },
		{ id = "e_near", metric = "nearMiss", target = 15, cash = 1000 },
		{ id = "e_fly", metric = "fly", target = 60, cash = 1000 },
		{ id = "e_high", metric = "height", target = 20, cash = 1000 },
		{ id = "e_mph", metric = "mph", target = 100, cash = 1000 },
		{ id = "e_flip", metric = "flips", target = 3, cash = 1000 },
		{ id = "e_loop", metric = "loops", target = 1, cash = 1000 },
		{ id = "e_fines", metric = "fines", target = 2, cash = 1000 },
		{ id = "e_props", metric = "props", target = 10, cash = 800 },
		{ id = "e_trees", metric = "trees", target = 3, cash = 800 },
		{ id = "e_lamps", metric = "lamps", target = 3, cash = 800 },
		{ id = "e_bump", metric = "bumps", target = 3, cash = 1500 },
		{ id = "e_over", metric = "flipOvers", target = 1, cash = 1500 },
		{ id = "e_climb", metric = "climbs", target = 5, cash = 1500 },
		{ id = "e_coins", metric = "coins", target = 5, cash = 1000 },
		{ id = "e_open", metric = "opens", target = 1, cash = 1000, needsCrate = true },
		{ id = "e_cops", metric = "takedowns", target = 2, cash = 1500 },
		{ id = "e_chase", metric = "chaseTime", target = 300, cash = 1500 },
	},
	Medium = {
		{ id = "m_props", metric = "props", target = 40, cash = 2500 },
		{ id = "m_trees", metric = "trees", target = 10, cash = 2500 },
		{ id = "m_lamps", metric = "lamps", target = 10, cash = 2500 },
		{ id = "m_play", metric = "active", target = 900, cash = 3000 },
		{ id = "m_drive", metric = "miles", target = 10, cash = 3000 },
		{ id = "m_tricks", metric = "stunts", target = 10, cash = 3000 },
		{ id = "m_fly", metric = "fly", target = 180, cash = 3000 },
		{ id = "m_flip", metric = "flips", target = 10, cash = 3000 },
		{ id = "m_mph", metric = "mph", target = 130, cash = 3000 },
		{ id = "m_fines", metric = "fines", target = 5, cash = 3000 },
		{ id = "m_near", metric = "nearMiss", target = 50, cash = 3500 },
		{ id = "m_loops", metric = "loops", target = 3, cash = 3500 },
		{ id = "m_walls", metric = "wallrides", target = 5, cash = 3500 },
		{ id = "m_flymi", metric = "flyMiles", target = 2, cash = 3500 },
		{ id = "m_high", metric = "height", target = 50, cash = 3500 },
		{ id = "m_bump", metric = "bumps", target = 10, cash = 4000 },
		{ id = "m_over", metric = "flipOvers", target = 3, cash = 4000 },
		{ id = "m_coins", metric = "coins", target = 20, cash = 4000 },
		{ id = "m_climb", metric = "climbs", target = 15, cash = 5000 },
		{ id = "m_cops", metric = "takedowns", target = 5, cash = 5000 },
		{ id = "m_chase", metric = "chaseTime", target = 600, cash = 5000 },
		{ id = "m_hard", metric = "chaseHardTime", target = 600, cash = 8000 },
	},
	Hard = {
		{ id = "h_play", metric = "active", target = 2700, cash = 8000 },
		{ id = "h_fly", metric = "fly", target = 600, cash = 8000 },
		{ id = "h_drive", metric = "miles", target = 40, cash = 9000 },
		{ id = "h_tricks", metric = "stunts", target = 30, cash = 9000 },
		{ id = "h_near", metric = "nearMiss", target = 150, cash = 10000 },
		{ id = "h_flymi", metric = "flyMiles", target = 8, cash = 10000 },
		{ id = "h_high", metric = "height", target = 100, cash = 10000 },
		{ id = "h_coins", metric = "coins", target = 60, cash = 10000 },
		{ id = "h_climb", metric = "climbs", target = 40, cash = 12000 },
		{ id = "h_cops", metric = "takedowns", target = 15, cash = 12000 },
		{ id = "h_extreme", metric = "chaseExtremeTime", target = 600, cash = 18000, mode = "Extreme" },
		{ id = "h_insane", metric = "chaseInsaneTime", target = 600, cash = 20000, mode = "Insane" },
	},
}
-- The bottom row of QUESTS, once (user: "in bottom have a quest that gives a pro crate that says, Invite a
-- friend. and somewhere when clicked it opens friend api roblox call"): its button opens Roblox's invite
-- window; done when that window closes (Roblox no longer tells a game whether anyone was invited:
-- SocialService.GameInvitePromptClosed's list is always empty). profile.invite = { sent, claimed }.
ProgressConfig.Invite = { crate = "Pro" }
-- Starter missions (user: "for missions make it so its simple missions at first like play 10
-- minutes, get x close calls, and buy a crate"): one-step goals, paid once each. The QUESTS
-- panel shows the first 3 unclaimed; the daily quests and the career appear once all are
-- claimed. Claim key "s<index>". Every mission counts from 0 from the moment it is shown (user:
-- "new quests player gets should be reset even if they have done it"): profile.starter =
-- { claimed = { [id] = true }, prog = { [id] = number } }, filled only while shown; the career
-- step likewise counts in profile.careerProg from 0 when the step starts.
-- 2026-10-31 (user: "For tutorial too make it so when player gets caught it prompts them to claim a quest,
-- then to shop, and then to upgrades and makes them upgrade jets. that means make a quest thats like play 1
-- normal police chase or something so they are guaranteed to finish a quest. And then make it so even if
-- player doesnt make any money from chase they get enough from the quest claim to purchase jets, also give
-- them 1500 so they can purchase other 2 upgrades if they want"): s7, first in the list, = the tutorial's
-- police chase (ChaseService counts a chase played to the catch, any police mode). Pays 1,500 = level 1 of
-- JETS, Speed and Handling (Config.UpgradePrices: 500 each); 2,000 (JETS + 1,500) for an hour, then the user:
-- "you made claim $1,500 not $2,000 right?". `tutorial` = only for players in the tutorial: shown while
-- profile.tutorial isn't done (or once complete, until claimed), so players who finished or skipped it before
-- never see it (starterOpen). Claim keys are "s<index>" (s1 = s7).
-- 2026-11-01 (user: "in quests remove buy crate quests. Make it so play 10 minutes you get a crate as a
-- reward. Then in the quest after, make 1 of the quests open a crate"; "Keep all starter quests the same"):
-- PLAY 10:00 pays a Street crate (was $440) and BUY CRATE (s3) is gone. OPEN CRATE (s8, $880) followed it for
-- a few hours, then left for the Easy quests (e_open, AfterStarter). A claim or count of s3 / s8 in an old profile is
-- simply dropped (ProgressionService's sanitizer keeps only the rows below).
ProgressConfig.Starter = {
	{ id = "s7", metric = "chases", target = 1, cash = 1500, tutorial = true },
	{ id = "s1", metric = "active", target = 600, crate = "Street" },
	{ id = "s2", metric = "nearMiss", target = 5, cash = 330 },
	{ id = "s4", metric = "miles", target = 2, cash = 330 },
	{ id = "s5", metric = "fly", target = 30, cash = 440 },
	{ id = "s6", metric = "wallrides", target = 1, cash = 550 },
}
ProgressConfig.StarterShown = 6 -- all of them at once (user: "quests should show 6 quests if its 6 quests not 3")

-- Is this starter mission there for this profile at all? Every one is, except the tutorial's own
-- (def.tutorial): only while the profile's tutorial runs, or once it is complete (kept until claimed).
function ProgressConfig.starterOpen(profile: any, def: any): boolean
	if not def.tutorial then
		return true
	end
	local t = type(profile) == "table" and profile.tutorial
	if type(t) == "table" and t.done ~= true then
		return true
	end
	return ProgressConfig.starterProgress(profile, def.id) >= def.target
end

-- The tutorial's own starter mission: (index, def), or nil.
function ProgressConfig.tutorialStarter(): (number?, any)
	for i, def in ProgressConfig.Starter do
		if def.tutorial then
			return i, def
		end
	end
	return nil, nil
end

-- The starter missions to show now: up to StarterShown unclaimed ones, in order, as
-- { index, def }; empty once every one is claimed.
function ProgressConfig.starterView(profile: any): { any }
	local st = type(profile) == "table" and type(profile.starter) == "table" and profile.starter or {}
	local claimed = type(st.claimed) == "table" and st.claimed or {}
	local out = {}
	for i, def in ProgressConfig.Starter do
		if not claimed[def.id] and ProgressConfig.starterOpen(profile, def) then
			table.insert(out, { index = i, def = def })
			if #out >= ProgressConfig.StarterShown then
				break
			end
		end
	end
	return out
end

-- Every starter mission for the QUESTS panel, claimed ones included (marked), as
-- { index, def, claimed }; empty once every one is claimed (the daily quests take over). The
-- tutorial's own one is listed only when it is (or was) this player's (starterOpen / claimed).
function ProgressConfig.starterAll(profile: any): { any }
	local st = type(profile) == "table" and type(profile.starter) == "table" and profile.starter or {}
	local claimed = type(st.claimed) == "table" and st.claimed or {}
	local out, open = {}, 0
	for i, def in ProgressConfig.Starter do
		local c = claimed[def.id] == true
		if c or ProgressConfig.starterOpen(profile, def) then
			if not c then
				open += 1
			end
			table.insert(out, { index = i, def = def, claimed = c })
		end
	end
	return if open > 0 then out else {}
end

-- A starter mission's progress (its own counter, from 0 when it was first shown).
function ProgressConfig.starterProgress(profile: any, id: string): number
	local st = type(profile) == "table" and type(profile.starter) == "table" and profile.starter or {}
	local prog = type(st.prog) == "table" and st.prog or {}
	local v = prog[id]
	return if type(v) == "number" then v else 0
end

-- The Roblox event players are asked to RSVP to (2026-11-03, user: "in game when someone re-joins the game, prompt them
-- with "7977781329217585726" event, thats after they click play into game. For first time players dont prompt them until
-- 1.5s after they claim the play 10 minutes quest."): Client/Controllers/EventPromptController. `id` is a string (too big
-- for a Luau number); EventRsvp = nil turns the prompt off. An id stops working when its event starts (SocialService then
-- errors, so nobody is prompted): a new event needs its own id here. This one: "ADMIN ABUSE", starts 2026-11-07 20:00.
ProgressConfig.EventRsvp = {
	-- (2026-11-18, user: "make the event popup \"8410536076529238667\""; before: 7209148906354115180 since 2026-11-07 ("make the event
	-- popup now \"7209148906354115180\" instead of old one", "make admin abuse event button have \"7209148906354115180\" in it"), and
	-- 7977781329217585726 before that. The Admin Abuse event button reads this id too.)
	-- 2026-11-24, user: "make the new event popup \"8590722656526008980\"" (before: 8410536076529238667 since 2026-11-18)
	-- 2026-11-28, user: "make it so the event popup also is \"6563404465345528373\"" (before: 8590722656526008980 since 2026-11-24)
	id = "6563404465345528373",
	mission = "s1", -- the Starter row Play 10 minutes (its id; its claim key is "s2")
	AfterPlay = 0.5, -- s after the world opens on PLAY (the fade clears 0.4 s after that)
	AfterClaim = 1.5, -- s after the mission's claim reaches this client
	-- s of play already on this join's first profile that make it a re-join (2026-11-04, a test account's return visit with
	-- under 10 minutes played asked nothing; user: "i dont see the event popup either"). Above 0 so a first visit's own
	-- first seconds can never read as an earlier visit
	PlayedBefore = 5,
}

-- Career: one step at a time; each step counts from 0 when it starts (profile.careerProg). 2026-11-01 (user:
-- "career quests should give more cash", then "adjust career so career quests are much harder to complete. The
-- last career quest should give like a sepcial yellow/career color. Add in shop /garage too. It can only be
-- unlocked completing career quests", and no quest above $20,000): was 10 steps of 330 .. 13,000 up to 500
-- miles / a 5-minute HARD chase. About 25-30 h of play now if chased straight (my estimate, not played).
-- `mode` = needs that police mode unlocked first (QUESTS shows a padlock until then). `item` = { slot, id }
-- granted and put on with the last claim (Config.Cosmetics.Paint Career). CareerWas = each step's metric before
-- this, so a profile mid-step whose step changed goal starts it again from 0 (ProgressionService's sanitizer,
-- profile.careerMetric).
ProgressConfig.Career = {
	{ metric = "miles", target = 50, cash = 2000 },
	{ metric = "stunts", target = 100, cash = 3000 },
	{ metric = "chaseTime", target = 1800, cash = 4000 },
	{ metric = "bumps", target = 100, cash = 5000 },
	{ metric = "takedowns", target = 50, cash = 6000 },
	{ metric = "climbs", target = 100, cash = 7000 },
	{ metric = "chaseHardTime", target = 3600, cash = 9000 },
	{ metric = "miles", target = 500, cash = 11000 },
	{ metric = "coins", target = 500, cash = 13000 },
	{ metric = "stunts", target = 1000, cash = 15000 },
	{ metric = "chaseExtremeTime", target = 3600, cash = 18000, crate = "Pro", mode = "Extreme" },
	{ metric = "chaseInsaneTime", target = 3600, cash = 20000, mode = "Insane", item = { "Paint", "Career" } },
}
ProgressConfig.CareerWas = { "miles", "stunts", "chase", "props", "miles", "chaseHard", "stunts", "takedowns", "miles", "chaseHard" }

-- Robux: Developer Products, created on the published experience (universe 10772217708)
-- through Open Cloud: the first 9 on 2026-10-21, Crate_Street / Crate_Pro / StarterPack on
-- 2026-10-24 (economy v2 step D); no descriptions, Codex icons (assets/products/<key>.png),
-- for sale. Managed pricing is ON for all (Roblox regional pricing + price tests), so a
-- player may pay less than `robux`. NEVER show `robux` on screen (a "hard-coded
-- price"): every Robux number comes from the client module UI/RobuxPrices (the local player's
-- PriceInRobux, read at runtime). `robux` is only the default reference price and sort order;
-- changing a price is done on the Creator Dashboard / Open Cloud, never here.
-- Economy v2 (2026-10-23, user-approved: "...we need to adjust prices of $ amount and $ obtained
-- from robux. This is why we have 200 players and no robux purchasese"): cash packs 49 / 199 / 799
-- R$ = $30k / $160k / $900k (612 / 804 / 1,126 cash per R$, ~3.6 / 19 / 108 h of casual play,
-- bulk bonus +31 % / +84 %); every Robux item is a little better than buying its cash through a
-- pack: crates 19 / 49 R$ (Street 789, Pro 1,020 cash per R$), engines 49 / 179 / 699 (was 79 /
-- 299 / 999 planned), Gull-Wing 99 (was 149). The wing products are retired (wings are cash
-- only; owners keep them).
-- id 0 = not created yet: the purchase prompt stays silent until the real id is pasted.
-- retired = off sale: never shown, but ProcessReceipt still grants a late receipt for it.
ProgressConfig.Products = {
	-- engines 25 / 75 / 215 R$ since 2026-10-28 (Open Cloud, user-approved; were 9 / 33 / 78), with the
	-- cash prices $15k / $45k / $150k: about the same cash per R$ as before
	Engine_Sport = { id = 3720694930, robux = 25, item = { "Engine", "Sport" } },
	Engine_Race = { id = 3720694944, robux = 75, item = { "Engine", "Race" } },
	Engine_Hyper = { id = 3720694961, robux = 215, item = { "Engine", "Hyper" } },
	Wing_Carbon = { id = 3720694966, robux = 99, item = { "Wing", "Carbon" }, retired = true },
	Wing_Gold = { id = 3720694974, robux = 299, item = { "Wing", "Gold" }, retired = true },
	Doors_GullWing = { id = 3720694989, robux = 35, item = { "Doors", "GullWing" } },
	-- Devlo X for Robux (2026-11-21, user: "put it at 3mil dollars and make it the robux amount instead of the bike" = 1,250, the bike's pass price
	-- until then): beside its $3,000,000 (Config.Cosmetics.Body). Product "Devlo X" 3734205900, made 2026-11-21 17:27Z through Open Cloud with the user's key:
	-- 1,250 Robux flat (regional / managed pricing off, unlike the other products), for sale, its icon the car's card art. (id 0 = no Robux card, button or prompt.)
	Body_Devlo = { id = 3734205900, robux = 1250, item = { "Body", "Devlo" } },
	-- crates for Robux: the same server roll as a cash crate, `count` of them put in the inventory,
	-- the first opened at once by the client (ProgressConfig.Crates[id].product points back here).
	-- Five a purchase since 2026-10-27 (user: "make crates 10 robux and 30 robux not 20, but give x5
	-- crates. mention in top right say x5"; the CRATES card's Robux button carries an x5 badge)
	-- 17 / 67 R$ since 2026-10-27 (cash crates 5,000 / 20,000; user: "adjust robux amounts"; were 10 / 30):
	-- the same ~1,490 cash per R$ (set on Roblox at 12:20Z with the user's key, managed pricing kept)
	-- 34 / 84 R$ from 2026-10-28 (cash crates 10,000 / 25,000; user: "adjust robux prices too"): the same
	-- ~1,480 cash per R$ for five ($50,000 / $125,000 of crates). Set on Roblox at 10:52Z with the user's
	-- key (Open Cloud PATCH price, read back 34 / 84; managed / regional pricing kept).
	Crate_Street = { id = 3721816634, robux = 34, crate = "Street", count = 5 },
	Crate_Pro = { id = 3721819000, robux = 84, crate = "Pro", count = 5 },
	-- the Premium crate (2026-11-06, user: "Each crate should cost 129 robux, and 499 for x5"): one, and five ("Premium Crate", "x5 Premium Crates";
	-- made through Open Cloud 2026-11-06 17:15Z, managed pricing on; Roblox's default icon until the crate art is uploaded)
	Crate_Premium = { id = 3728936538, robux = 129, crate = "Premium", count = 1 },
	Crate_Premium5 = { id = 3728936560, robux = 499, crate = "Premium", count = 5 },
	-- STARTER PACK (economy v2 option, user-approved): $100k + 1 Pro crate (into the inventory) +
	-- Signature Red (equipped; its cash price instead when already owned). Once per player
	-- (profile.starterPack), offered only for the first StarterPack.days days after
	-- profile.firstJoin: the server prompts it (remote BuyStarterPack) and publishes the player
	-- attribute StarterPackUntil while it is on offer. Not multiplied by the cash passes.
	StarterPack = { id = 3721819230, robux = 49, name = "Starter Pack", bundle = { cash = 18000, crate = "Pro", item = { "Paint", "Red" } }, icon = "rbxassetid://136367726023659" },
	-- The packs' product NAMES on Roblox carry the amount and the purchase prompt shows that
	-- name. v2 amounts from 2026-10-24 (main's call): main renames the products "$15,000 Cash" /
	-- "$75,000 Cash" / "$400,000 Cash" to "$30,000 Cash" / "$160,000 Cash" / "$900,000 Cash" right
	-- after the user publishes this build; in those minutes buyers get more than the old name.
	-- Four packs since 2026-10-27 (user: "for money add 4 options, 12 robux, 39 for 49,999, etc
	-- adjust others", then "129 and 499"): 1,083 / 1,282 / 1,395 / 1,603 cash per R$, the bigger the
	-- better; each with its own art (`icon`, Codex). Products renamed "$12,999 Cash" ... with the
	-- prices right after the user publishes (until then live servers grant the old amounts).
	Cash_S = { id = 3720694896, robux = 12, cash = 12999, icon = "rbxassetid://94962959612809" },
	Cash_M = { id = 3720694913, robux = 39, cash = 49999, icon = "rbxassetid://129608429609149" },
	Cash_L = { id = 3720694920, robux = 129, cash = 179999, icon = "rbxassetid://79424683340546" },
	Cash_XL = { id = 3722831132, robux = 499, cash = 799999, icon = "rbxassetid://113418231329091" },
	-- 2x CASH FOR 30 MINUTES (2026-11-21, user: "also as a roblox gamepass, add a 30 minute 2x cash dev product for 29 robux"):
	-- a consumable: `boost` = CashBoostService:give(player, mult, seconds), the same timed boost the reward codes give (play
	-- time, saved in profile.cashBoost; bought again while one runs = 30 more minutes, at most CashBoost.MaxSeconds in all:
	-- the client doesn't prompt it when the 30 minutes wouldn't fit whole, ShopService doesn't grant it then either).
	-- Multiplies with the 2x Cash / VIP passes and Admin Abuse's x (Shared/CashBoost). Its card sits right after the 2x Cash
	-- pass in the ROBUX tab (Garage.robuxKeys); not shown while id is 0. icon = its art ("" = the drawn cash bill + x2).
	-- Created 2026-11-21 10:49Z through Open Cloud with the user's key: "2x Cash (30 Minutes)", 29 R$, for sale, managed pricing on
	-- (RegionalPricing), its own art as the product's image on Roblox (assets\products\Boost_2x30.png; that image, 97735822794755,
	-- belongs to the user's account, not the group, so `icon` stays "" until the art is uploaded to North & Co. like the others).
	Boost_2x30 = { id = 3734120722, robux = 29, boost = { mult = 2, seconds = 1800 }, name = "2x Cash (30 Minutes)", icon = "rbxassetid://88902970392191" }, -- icon: NC_TRC_Product_2xCash30, uploaded 2026-11-22 to North & Co. Games (512 x 512; assets/products/Boost_2x30_512.png)
}
-- The ROBUX tab / CASH sheet order. The crate products live on the CRATES page (Crates.product);
-- the Starter Pack has its own card on top of the ROBUX tab while it is on offer. A `boost` product is drawn right after
-- the 2x Cash pass (Garage.robuxKeys); the CASH sheet lists only `cash` rows.
ProgressConfig.ProductOrder = { "Engine_Sport", "Engine_Race", "Engine_Hyper", "Doors_GullWing", "Body_Devlo", "Cash_S", "Cash_M", "Cash_L", "Cash_XL", "Boost_2x30" }

-- Robux game passes (2026-10-23, user-approved; created 2026-10-24 in step D, managed pricing
-- on). Each grants every Config.Cosmetics row whose `pass` is its key (ProgressConfig.passItems),
-- Robux only: never cash or crates. id 0 = not created yet (the prompt stays silent; no "coming
-- soon"). ShopService checks ownership on join
-- (UserOwnsGamePassAsync) and grants a purchase live (PromptGamePassPurchaseFinished, equipping
-- the whole set); items are never taken away. Managed pricing like the products: `robux` is a
-- reference only, the UI reads PriceInRobux (InfoType.GamePass).
--   Premium        ROADSTER AURORA: one look nobody can buy for cash (paint, rims, glow, jets,
--                  trail, tint, cabin) and, since 2026-10-28, its own ENGINE (Config.Cosmetics
--                  Engine "Aurora": Hyper + exactly 10 MPH, the electric voice; user: "Make it so the
--                  aurora pack gives an additional MPH boost", "make sure in shop you indicate somehow
--                  the aurora pack comes with a special engine")
--   Galaxy_Violet  / Galaxy_Rose: the animated galaxy paints (ids Purple / Pink), out of crates
--   Cash2x / VIP   perk passes (economy v2 options, user-approved): no items; `perk.cash`
--                  multiplies the cash EARNED in play (ChaseService: driving income, the chase
--                  pot, stunts, takedowns): 2x Cash x2, VIP x1.5, both x3 (ProgressConfig.
--                  cashMulti; VIP's perk.cash is 1.5 since 2026-10-24, the x1.25 / x2.5 here were stale). Never Robux packs, refunds, quests / daily / FREE or the Starter
--                  Pack. `perk.plate` = a VIP badge on the owner's licence plate (Visuals.setPlate,
--                  player attribute VIP). Owned passes are kept in profile.passes.
-- icon = the pass's own art for the shop card and PurchaseScreen (North & Co., each user-checked
-- on roblox.com: NC_TRC_Pass_RoadsterAurora, NC_TRC_Pass_2xCash, NC_TRC_Pass_VIP; "" = a drawn
-- stand-in, Garage.drawOffer); the galaxy passes draw their galaxy paint bucket.
-- tag = a word top-right on the shop card in the set's own flowing gradient (Garage.renderRobuxGrid;
-- Roadster Aurora "OP!" since 2026-10-28, user: "add a OP! text to top right card of roadster aurora
-- in the same gradient color scheme").
ProgressConfig.Passes = {
	Premium = { id = 2055503270, robux = 825, name = "Roadster Aurora", icon = "rbxassetid://82632237303674", tag = "OP!" },
	Cash2x = { id = 2052545372, robux = 199, name = "2x Cash", icon = "rbxassetid://131251946970408", perk = { cash = 2 } },
	-- VIP (2026-10-24, user: "make vip give a cash bonus too and 1.5x cash ... like 200 but 100k cash and 1.5x"):
	-- gift = one-time cash, paid once per player (ShopService.grantPass, remembered as passes.VIP_gift)
	VIP = { id = 2052221387, robux = 200, name = "VIP", icon = "rbxassetid://82223668069290", perk = { cash = 1.5, plate = true, gift = 100000 } },
	-- galaxy passes: 79 -> 125 each -> Violet 499 / Rose 429 -> 149 each (2026-10-26, user: "drop value
	-- ... to what it was before , but make it a little bit more expensive than that but cheaper than
	-- what it is now")
	-- Violet 299 since 2026-10-27 12:20Z (user: "make galaxy violet more expensive like 299 robux"); Rose stays 149
	Galaxy_Violet = { id = 2054249313, robux = 299, name = "Galaxy Violet" },
	Galaxy_Rose = { id = 2053583375, robux = 149, name = "Galaxy Rose" },
	-- QuickOpen (2026-10-24, user: "add a quick open gamepass for crates"): a perk pass, no items;
	-- `perk.quickOpen` = player attribute QuickOpen (ShopService) -> UI/ShopCrates skips the roll
	-- and shows the result card at once. Odds / payouts unchanged (the server rolls the same way).
	QuickOpen = { id = 2053253554, robux = 49, name = "Quick Open", icon = "rbxassetid://101329485696804", perk = { quickOpen = true }, hidden = true }, -- hidden: not in the ROBUX tab (user 2026-10-24: "dont add quick open in shop"); sold from the crate reveal's button
	-- (the Neon Rider bike's pass NeonRider, 2093789132, made 2026-11-21 not for sale, is out since the same day: the bike is a Mythic crate car,
	-- user: "make it the robux amount instead of the bike"; the pass stays on Roblox, unused)
}
ProgressConfig.PassOrder = { "Premium", "Cash2x", "VIP", "QuickOpen", "Galaxy_Violet", "Galaxy_Rose" }

-- The Starter Pack's offer window (days after profile.firstJoin; Products.StarterPack).
-- (no Starter Pack offer since 2026-10-24, user: "people are not buying starter pack ... remove starter
-- pack"; Products.StarterPack stays so a receipt still in flight is granted)
ProgressConfig.StarterPack = nil

-- The multiplier on cash earned in play from the perk passes in `passes` (profile.passes):
-- 2x Cash x2, VIP x1.5, both x3 (Shared/CashBoost multiplies a timed boost and Admin Abuse's x on top).
-- The extra top speed in MPH from the passes in `passes` (profile.passes): a pass row's `mph`
-- (none at the moment: the Roadster Aurora's +10 MPH became its engine the same day it was added).
-- (Roadster Aurora +10). Config.stats turns it into studs/s; owners keep it with any engine.
function ProgressConfig.passMph(passes: any): number
	local mph = 0
	if type(passes) == "table" then
		for key, on in passes do
			local p = ProgressConfig.Passes[key]
			if on == true and p and type(p.mph) == "number" then
				mph += p.mph
			end
		end
	end
	return mph
end

function ProgressConfig.cashMulti(passes: any): number
	local m = 1
	if type(passes) == "table" then
		for key, on in passes do
			local p = ProgressConfig.Passes[key]
			if on == true and p and p.perk and type(p.perk.cash) == "number" then
				m *= p.perk.cash
			end
		end
	end
	return m
end

-- The items a pass grants: { { slot, item } } in Config.SlotOrder order.
-- A pass's engine (the Aurora's) comes last: the look leads (previews, the purchase screen, set cards).
function ProgressConfig.passItems(key: string, Config: any): { any }
	local out, engines = {}, {}
	for _, slot in Config.SlotOrder do
		for _, item in Config.Cosmetics[slot] or {} do
			if item.pass == key then
				table.insert(if slot == "Engine" then engines else out, { slot = slot, item = item })
			end
		end
	end
	for _, e in engines do
		table.insert(out, e)
	end
	return out
end

-- The pass key whose game pass id this is (nil for 0 / unknown).
function ProgressConfig.passKey(passId: number): string?
	if type(passId) ~= "number" or passId <= 0 then
		return nil
	end
	for key, p in ProgressConfig.Passes do
		if p.id == passId then
			return key
		end
	end
	return nil
end
-- FREE REWARD in the CASH sheet (user 2026-10-21: "add a Free Reward button ... [group icon] Join
-- Group, and under that [Like icon] Like The Game, and then a cash reward under that, and a
-- Claim button"; the user accepted that rewarding likes may break Roblox rules). Once per profile
-- (profile.freeReward = { stage, claimed }), server-checked group membership (the game's owner,
-- North & Co. Games), staged: join -> "like the game" ask -> granted.
ProgressConfig.FreeReward = { group = 427251353, cash = 3300 }
ProgressConfig.ReceiptMemory = 60 -- newest purchase ids kept in the profile (idempotent grants)

-- UI icon images (Codex-generated PNGs in assets/icons/, uploaded 2026-10-20 at 512 px to North &
-- Co. Games, group 427251353, as "NC_RE_Icon_<key>"; the user checked the first). "" = not
-- uploaded yet: UI/ShopIcons draws its frame icon instead.
ProgressConfig.Icons = {
	shop = "rbxassetid://132278632160935", quests = "rbxassetid://118291581002783",
	daily = "rbxassetid://90010795896713", settings = "rbxassetid://96959873674608",
	crate_street = "rbxassetid://138233090155263", crate_pro = "rbxassetid://93583881586298",
	crate_premium = "rbxassetid://105128485570932", -- (2026-11-06, Astra: assets\icons\crate_premium.png, NC_TRC_Icon_CratePremium on North & Co.)
	cash = "rbxassetid://116757469597173", engine = "rbxassetid://131449703270366",
	underglow = "rbxassetid://119013420592128", trail = "rbxassetid://118333765247029",
	flame = "rbxassetid://96538154987005", tint = "rbxassetid://97524423526364",
	paint = "rbxassetid://136902181322812",
	callCar = "rbxassetid://126435812299152", -- the CALL CAR button: NC_RE_Icon_callCar (menu agent, North & Co.)
	-- the car slot's icon (2026-11-07, user: "the roadser v2 car icon is a claude made one -> make it an astra image"): the round CAR badge on
	-- crate roll / reveal cards and the odds list's car rows (ShopCrates SLOT_ICON.Body), and Garage's / ShopCrates' "car" fallbacks.
	-- NC_TRC_Icon_Car, Codex / Astra art of the Roadster V2 in the set's style (34 px #101318 outline, build/tools/finish_set_icon.py),
	-- assets/icons/car.png (raw assets/icons/raw/car_v2.png), North & Co. "" = ShopIcons' drawn coupe again (DRAW.car, still drawn inside the
	-- quest pictures: stunt, wall, near, flip)
	car = "rbxassetid://117175192780416",
	like = "rbxassetid://104392763960552", -- FREE REWARD "LIKE THE GAME": NC_TRC_Icon_Like (art agent, user-approved; assets/icons/like.png)
	-- the padlock on a locked police mode (Hud picker; 2026-10-28, user: "put lock -> use astra"): NC_TRC_Icon_Lock,
	-- Codex / Astra art in the set's style, assets/icons/lock.png (raw assets/icons/raw/lock.png), uploaded to North & Co.
	lock = "rbxassetid://108805211959656",
	-- QUESTS' "Climb x buildings" (2026-11-01, user: "Climb buildings should be a building icon"): NC_TRC_Icon_Building,
	-- Codex / Astra art in the set's style, assets/icons/building.png (raw assets/icons/raw/building.png), North & Co.
	building = "rbxassetid://132523423343086",
	-- HUD second column (races local copy, 2026-11-06; user: "hud needs to be astra images", then "upload north and co"):
	-- Codex / Astra art in the set's style (style ref settings.png; outline by build/tools/finish_set_icon.py, 34 px #101318),
	-- assets/icons/races.png (raw assets/icons/raw/races.png) = a racing helmet (QUESTS already uses the checkered flag),
	-- assets/icons/crew.png (raw assets/icons/raw/crew.png) = three people. Uploaded one at a time to North & Co., each read
	-- back (GetProductInfo: Image, Group 427251353; pixel sums equal the local 512 px pack): NC_TRC_Icon_Helmet, NC_TRC_Icon_Crew.
	races = "rbxassetid://84576933182569",
	crew = "rbxassetid://105899331059417",
	-- the RACE INVITES settings row (races local copy, 2026-11-06): the lobby's INVITE art, NC_TRC_Icon_Invite (assets/icons/invite.png,
	-- also MenuKit.Icons.invite), so ShopIcons.draw("invite") shows it like the other set icons
	invite = "rbxassetid://136334399732753",
	-- V5 2026-11-28: the shop's GLIDER tab and the YOU NEED A GLIDER notice (NC_TRC_Icon_Glider, Astra art, reports/V5_art.md
	-- row 1; uploaded 2026-11-28, assets/icons/glider_512.png). "" = the tab draws its fallback (the game's FLY icon) and the
	-- notice the SHOP button's art.
	glider = "rbxassetid://140027575541177",
	-- (Near misses wore NC_TRC_Icon_CloseCall 98143886290192, assets/icons/closecall.png, until the user: "Near miss icon
	-- should be like other quest. icons not like ui icons": ShopIcons draws them now, the same picture in lines.)
}

-- Menu / loading branding: a Codex-made logo and background image ("" = the type wordmark
-- and the dark gradient drawn in code). Paste "rbxassetid://<id>" once uploaded.
-- logo: "NC_TRC_Menu_Logo_Police" (assets/menu/logo_trc_police.png, 1024x462, North & Co. Games;
-- user 10-21 night: "Make name Tesla Roadster Chase again"): TESLA white, ROADSTER police blue,
-- CHASE red, red|blue light-bar underline.
-- Unused: 98345979643191 (ROADSTER ESCAPE, assets/menu/logo_re_police.png, 1024x370),
-- 134265256785767 (old ROADSTER ESCAPE), 124693246411742 (all chrome), 125363074679909
-- (three-tone), 86187613858090 (TESLA ROADSTER LIFE).
-- Loading screen (ReplicatedFirst/LoadingScreen), 10-21 late (user: "make loading screen more
-- simple ... dark grey, black colors", then "remove texture in loading screens"): a charcoal-to-black
-- gradient with code-drawn diagonal streaks, no image. Retired / unused: the photo background
-- 95762453998766, the Codex art band 90104998861988 and the hatch tile NC_TRC_Loading_Pattern
-- 80530095287744 (assets/menu/loading_pattern.png).
-- barTrack = the smoked-glass frame (NC_RE_Menu_BtnSecondary), barFill = the red tail-light fill
-- (barFillPx = its image height, barFillSlice = { left, top, right, bottom } SliceCenter in px).
ProgressConfig.Branding = {
	logo = "rbxassetid://88394598956948",
	barTrack = "rbxassetid://135292939159108",
	barFill = "rbxassetid://135386857438502", barFillPx = 129, barFillSlice = { 64, 40, 960, 89 },
}

-- UI sounds (UI/UISounds; Roblox-made "Roblox_UI_*" sounds, checked to load in Studio). Swap
-- an id here to change it everywhere. Played through the SFX volume.
ProgressConfig.UISounds = {
	hover = { id = "rbxassetid://15675032796", volume = 0.12, speed = 1.35 }, -- Roblox_UI_Small_Click, soft and high
	click = { id = "rbxassetid://15675059323", volume = 0.35, speed = 1 }, -- Roblox_UI_Bright_Click
	back = { id = "rbxassetid://15675032796", volume = 0.3, speed = 0.8 }, -- Small_Click, lower
	-- confirm (a purchase went through, ACCEPT on a quest / a quest starting, race JOIN, crew done ...): user 2026-11-07, "add a
	-- sfx after starting a quest", "use "112636789514894" for confirm" = "Ui Confirm New" (Rxteee, public audio, 3.72 s: 0.285 s of
	-- silence, then a 0.35 s chime; start 0.25 skips the silence). Measured K-weighted 5.1 dB under the old pop at the same
	-- volume, so 0.6 sits where the pop sat at 0.35. (Was Roblox_UI_Cute_Pop 15675055424 at 0.35 / x1.1.)
	confirm = { id = "rbxassetid://112636789514894", volume = 0.6, speed = 1, start = 0.25 },
	-- ring: going through a ring that doesn't push the car (user 2026-11-07: "going through the rings should give you a sfx when
	-- going through each one", then "make non speed boost ring "125811601210646" and make it pitch up if you get more in a row
	-- up to a certain amount it stays at that pitch if going through rings fast enough"): the Sky Park's air rings
	-- (Controllers/RingSoundController; x0.5 while that ring's pay is on cooldown; OPENING NIGHT's rings are these) and CLOUD
	-- RINGS' (MissionController), its pitch the ring streak's (UI/RingStreak: a semitone up a ring passed within 4 s of the last,
	-- up to +7). "UI synth_coin" (WillShockwave, user 247342034, public audio, a "CoreKit UI sound", 2026-10-03): 0.42 s, no
	-- lead-in (its peak in the first 50 ms, 40 dB under it by 0.30 s); K-weighted, its 400 ms is -19.49 LUFS in the file, so 0.47
	-- = -26.05 as played (at the streak's cap, x1.498 and 0.28 s long, -27.06), where the rings sat before ("Confirm" at 0.43,
	-- petal_get at 0.9: -26.0 by the same measure) and the reward stinger (-26.0). The race hoops keep their boost pair
	-- (Race/FeatureConfig.Effects). (Was "Confirm" 119718024272620 at 0.43 from 13:32Z, "petal_get" 138976303209671 at 0.9
	-- before it, the Cute Pop 15675055424 `tick` before that.)
	ring = { id = "rbxassetid://125811601210646", volume = 0.47, speed = 1 },
	error = { id = "rbxassetid://15675062723", volume = 0.3, speed = 0.9 }, -- Roblox_UI_Whistle_Low (can't afford)
	-- swatch: picking a crew colour in CREATE (user 2026-11-07: "use a different sfx when changing the crew color"; it played
	-- the button click, then "confirm" from the server's answer): Roblox_UI_Cute_Pop, the game's confirm until 11-07 (a short
	-- pop), a little higher
	swatch = { id = "rbxassetid://15675055424", volume = 0.35, speed = 1.15 },
	reward = { id = "rbxassetid://15675043410", volume = 0.4, speed = 1 }, -- Roblox_UI_Tonal_Stinger (claims, crate reveals)
	-- A coin pick-up plays both (user: "actually use sfx "135192579587427" amd "8646410774" for coin collect"; CoinController). Together
	-- they are as loud as the first coin sound was: "Retro Coin Collect" 138309872562566 at 0.35, measured by waveform.
	coin = { id = "rbxassetid://135192579587427", volume = 1.7, speed = 1 }, -- "Gold Collect" (ijjkeq241, public audio)
	coin2 = { id = "rbxassetid://8646410774", volume = 2.1, speed = 1 }, -- "Coin collect" (theblu_ejay, public audio)
	-- (the drive mode switch's "mode" = 127105730240202 "Keyboard Click" at volume 1.1, 2026-10-28, left
	-- with the drive modes the same day)
}
-- The menu (lobby): music through the music volume, looped by MenuController, and the chase's
-- police siren (3D)
ProgressConfig.MenuAudio = {
	-- user 2026-10-23: "make lobby music "71317326420730" and make it loop" ("mix_1", North & Co.
	-- Games, 39.6 s); was 15675069601 Roblox_UI_Loop_Calm_Music
	music = { id = "rbxassetid://71317326420730", volume = 0.35 },
	siren = { id = "rbxassetid://4832498807", volume = 0.55 }, -- "WaiI Police Siren" (public, looped)
}

-- Settings (profile.settings; applied live by SettingsController). kind:
--   steps  0..1 in `steps` notches; choice one of options; toggle boolean
-- The SETTINGS panel rows (user, 2026-10-21: music moved to the RADIO popup, "hints you can
-- remove and buttons you can remove from settings -> add remove Hud as an option"; everything else
-- stays): SOUND, CAMERA, BLUR, GRAPHICS, HIDE HUD (FOV until 2026-10-27). HINTS / BUTTONS keep their stored values
-- but have no row (hints are always on; phones use a fixed touch size).
-- NIGHT (2026-10-23, user: "in settings add a Night time section that turns it into nighttime"):
-- per player, local only (DayNightController, SettingNight).
-- DAY / NIGHT CYCLE (2026-11-20, user: "in settings make it so players can turn on/off day/night sequence and if off they can
-- adjust whether they want it day or night"): dayCycle on (default) = this player's world plays the cycle; off = it holds
-- still, and NIGHT (the row right under it, shown only while the cycle is off: `showIf`, SettingsPanel) picks night or day.
-- A profile saved with NIGHT on before this row existed keeps its night (DataService: dayCycle = false once).
-- `showIf = { key = value }`: the row shows only while every listed setting has that value.
-- VIBRATION (2026-10-26, user: "make it on controller only you can turn off controller vibrations"):
-- the row shows only while a controller is connected (`gamepadOnly`, SettingsPanel); off = no
-- rumble at all (PadRumbleController reads SettingVibration).
-- No FOV row since 2026-10-27 (user: "for pc make it so you can scroll wheel zoom ... adjust fov ...
-- pinching on tablet/mobile ... right stick click on controller can go through different fov options
-- so i guess no need to have it in any settings for fov"): the driving camera zooms itself
-- (CameraController) and keeps the zoom here, `fovThird` for the chase view, `fovFirst` for the cockpit.
-- radioVolume = MUSIC (2026-11-03, user: "add music slider in settings too"; also the RADIO popup's bar, the same setting)
-- RACES (2026-11-06, races local copy; user: "races can also be custom races with friends or inviting random people in the
-- lobby. Players can turn this off in settings"; then "for races in settings add option for Race Invites, and also Next Race
-- Notification -> put that over Race Invites"): two rows.
--   races       = RACE NOTIFICATION (was NEXT RACE NOTIFICATION until the user's "make next race notification in settings
--                 say Race Notification"): on = the "soon" heads-up 30 s before each 15-minute scheduled race; off = none.
--                 Scheduled races are opt-in (JOIN, 2026-11-06): nobody is taken in unless they joined, and anyone may
--                 join from RACES with this off.
--   raceInvites = RACE INVITES (right under it): on = other players' race invites reach you; off = none (player attribute
--                 RaceInvites = false while off). You can still start or join a race yourself from RACES with either off.
-- RaceService reads `profile.settings.races ~= false` / `profile.settings.raceInvites ~= false` (an old profile without the
-- keys has both on).
ProgressConfig.SettingOrder = { "sfxVolume", "radioVolume", "camera", "blur", "graphics", "dayCycle", "night", "hideHud", "races", "raceInvites", "vibration", "flyBoost", "ballCamKey" }
ProgressConfig.Settings = {
	-- (their icons are drawn like the other settings icons, ShopIcons.DRAW.raceLights / raceInvite; user: "make the 2 icons not
	-- like astra images but in the style of the other settings icons". Icons.races / Icons.invite stay the HUD's and lobby's art)
	races = { kind = "toggle", default = true, icon = "raceLights" },
	raceInvites = { kind = "toggle", default = true, icon = "raceInvite" },
	radioVolume = { kind = "steps", steps = 20, default = 0.5, icon = "music" }, -- sliders: 5 % steps; the middle by default (user 10-24, was full)
	radioMuted = { kind = "toggle", default = false, icon = "music" }, -- the RADIO popup's speaker (keeps the volume)
	sfxVolume = { kind = "steps", steps = 20, default = 1, icon = "sfx" },
	hideHud = { kind = "toggle", default = false, icon = "eye" },
	dayCycle = { kind = "toggle", default = true, icon = "dayCycle" },
	night = { kind = "toggle", default = false, icon = "moon", showIf = { dayCycle = false } },
	vibration = { kind = "toggle", default = true, icon = "vibration", gamepadOnly = true },
	-- FLY BOOST (2026-11-04, user: "mobile and tablet only pressing the fly button also activates boost", "Add a option on tablet and mobile only
	-- to turn this off - it should be auto on though"): the row shows only on a phone or tablet (`touchOnly`, SettingsPanel); DriveController
	flyBoost = { kind = "toggle", default = true, icon = "fly", touchOnly = true },
	camera = { kind = "choice", options = { "Third", "First" }, default = "Third", icon = "camera" },
	-- no rows: the driving camera's zoom (CameraController ZOOM): the chase view's FOV (the middle of
	-- its range by default; user 2026-10-27: "make defailt fov the middle one of range. Make it go to
	-- 100 fov top end") and the cockpit's FOV offset. `fov` was the old FOV row's (60 / 70 / 80 / 90);
	-- no longer read, kept so stored values stay valid.
	-- 2026-10-27 later (user: "in 3rd person you can zoom a little bit more out. and in 1st make it so
	-- you can zoom more out and make most zoomed in what i have now"): the chase view out to 110, the
	-- cockpit 0 .. +24 (was -12 .. +12; a stored -12 .. -3 is no option now, so it reads as 0).
	-- Then (user: "zoom in a little more in 3rd person. and zoom out a little more in 1st person"):
	-- the chase view in to 50, the cockpit out to +30; the defaults stay.
	fovThird = { kind = "choice", options = { 50, 55, 60, 65, 70, 75, 80, 85, 90, 95, 100, 105, 110 }, default = 80, icon = "fov" },
	fovFirst = { kind = "choice", options = { 0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30 }, default = 0, icon = "fov" },
	fov = { kind = "choice", options = { 60, 70, 80, 90 }, default = 70, icon = "fov" },
	blur = { kind = "toggle", default = true, icon = "blur" },
	graphics = { kind = "choice", options = { "Low", "Medium", "High" }, default = "High", icon = "graphics" },
	-- no row: true once the player picks GRAPHICS in the panel. Until then a saved "High" (the old
	-- default every profile has) means the device default (GraphicsDefault), so no saved value is
	-- rewritten; a saved Low / Medium was a choice and stays.
	graphicsPicked = { kind = "toggle", default = false, icon = "graphics" },
	blurPicked = { kind = "toggle", default = false, icon = "blur" }, -- until true, a saved blur = true is the device default (phones off)
	hints = { kind = "toggle", default = true, icon = "keys" },
	buttonSize = { kind = "choice", options = { 0.85, 1, 1.15, 1.3 }, default = 1, icon = "touch" },
	-- The soccer field's BALL CAM key (2026-11-14, user: "in settings add a place to change the key bind for ball cam"): kind "key" =
	-- a keyboard key by its Enum.KeyCode name, one of `keys` (the letters and digits no other part of the game listens to: W A S D,
	-- E F Q R T C V B G H J L M N, Z X (the free cam) and 1-5 are taken). The row shows only with a keyboard (keysOnly); a controller
	-- keeps R3, touch its button. SettingsController puts it on the player as attribute SettingBallCamKey, SoccerController reads that.
	ballCamKey = { kind = "key", default = "K", icon = "camera", keysOnly = true, keys = { "K", "I", "O", "P", "U", "Y", "Six", "Seven", "Eight", "Nine", "Zero" } },
}
-- Graphics levels: shadows, particle rate multiplier, light shadows
ProgressConfig.Graphics = {
	Low = { shadows = false, particles = 0.35, lightShadows = false },
	Medium = { shadows = true, particles = 0.7, lightShadows = false },
	High = { shadows = true, particles = 1, lightShadows = true },
}
-- The graphics level until the player picks one: High on every device since 2026-10-25 (user: "For
-- the mobile view and tablet, keep graphics at high, seems like turning it to low while improving
-- some fps, is not worth it in game quality experience"). From 07:30Z that day phones (touch, short
-- side under 520 GUI px) were Low and tablets Medium. A level the player picked stays.
ProgressConfig.GraphicsDefault = { phone = "High", tablet = "High", other = "High" }
-- Auto-Low (2026-11-03; user: "auto low if game freezes like the detection needs to be not lenient so
-- decent devices shouldnt get low"): a phone or tablet whose player picked no level goes to Low for the
-- session when Window seconds of straight driving, after the first Skip, average under MinFps, or under
-- FreezeFps with Freezes frames of Freeze seconds or longer. A 40 FPS device reaches neither.
ProgressConfig.AutoLow = {
	Skip = 30,
	Window = 30,
	MinFps = 18,
	FreezeFps = 28,
	Freeze = 0.45,
	Freezes = 5,
	MaxGap = 5, -- s: one frame longer than this is the app back from the background, not a freeze
}

-- A valid stored value for a setting, or nil.
function ProgressConfig.validSetting(key: string, value: any): any
	local def = ProgressConfig.Settings[key]
	if not def then
		return nil
	end
	if def.kind == "toggle" then
		return if type(value) == "boolean" then value else nil
	elseif def.kind == "steps" then
		if type(value) ~= "number" or value ~= value then
			return nil
		end
		return math.clamp(math.floor(value * def.steps + 0.5) / def.steps, 0, 1)
	elseif def.kind == "choice" then
		for _, o in def.options do
			if o == value then
				return o
			end
		end
	elseif def.kind == "key" then
		for _, k in def.keys do
			if k == value then
				return k
			end
		end
	end
	return nil
end

-- Server time helpers --------------------------------------------------------------------
function ProgressConfig.dayOf(t: number): number
	return math.floor(t / 86400)
end

-- A new quest for a slot (QuestRenew): random from the tier's pool, not `avoid` (the quest it replaces) and no
-- goal the other slots show now (`taken`: same metric or same Metrics group, so Play and Drive never show
-- together); `allowed(def)` false = not on offer for this player (a police mode still locked). If nothing is
-- left the rule about the other slots goes first; a locked quest is never given.
function ProgressConfig.rollQuest(tier: string, rng: Random, avoid: string?, taken: { any }?, allowed: ((any) -> boolean)?): any
	local pool = ProgressConfig.QuestPool[tier] or {}
	local usedMetric, usedGroup = {}, {}
	for _, e in (taken or {}) do
		usedMetric[e.metric] = true
		local m = ProgressConfig.Metrics[e.metric]
		if m and m.group then
			usedGroup[m.group] = true
		end
	end
	local open, free = {}, {}
	for _, q in pool do
		if not allowed or allowed(q) then
			table.insert(open, q)
			local m = ProgressConfig.Metrics[q.metric]
			if q.id ~= avoid and not usedMetric[q.metric] and not (m and m.group and usedGroup[m.group]) then
				table.insert(free, q)
			end
		end
	end
	local picks = if #free > 0 then free elseif #open > 0 then open else pool
	local q = picks[rng:NextInteger(1, #picks)]
	return { id = q.id, tier = tier, metric = q.metric, target = q.target }
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	while true do
		local out, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
		s = out
		if k == 0 then
			return s
		end
	end
end

local function timeWords(s: number): string
	if s >= 3600 and s % 3600 == 0 then
		local h = s // 3600
		return if h == 1 then "1 hour" else h .. " hours"
	elseif s >= 60 then
		local m = math.floor(s / 60 + 0.5)
		return if m == 1 then "1 minute" else m .. " minutes"
	end
	return s .. " seconds"
end

-- What a quest asks, in words: "Drive 3 miles", "Play 5 minutes", "Survive HARD chases for 10 minutes".
function ProgressConfig.questText(metric: string, target: number): string
	local m = ProgressConfig.Metrics[metric]
	if not m or not m.text then
		return string.upper(metric)
	end
	if m.unit == "s" then
		return string.format(m.text, timeWords(target))
	elseif target == 1 and m.one then
		return m.one
	end
	return string.format(m.text, commas(target))
end

function ProgressConfig.questDef(id: string): (any, string?)
	for tier, pool in ProgressConfig.QuestPool do
		for _, q in pool do
			if q.id == id then
				return q, tier
			end
		end
	end
	return nil, nil
end

-- Is a quest on this metric on the player's list right now, and not finished yet? The list QUESTS shows: the starter
-- missions while any is open, else the three slots and the career step. (Coins exist only for this, user: "make coins
-- only spawn in when the player has the quest for it": CoinController, CoinService.)
function ProgressConfig.questOpen(profile: any, metric: string): boolean
	if type(profile) ~= "table" then
		return false
	end
	local starter = ProgressConfig.starterAll(profile)
	if #starter > 0 then
		for _, e in starter do
			if not e.claimed and e.def.metric == metric and ProgressConfig.starterProgress(profile, e.def.id) < e.def.target then
				return true
			end
		end
		return false
	end
	local q = type(profile.quests) == "table" and profile.quests.list
	for _, e in (type(q) == "table" and q or {}) do
		if e.metric == metric and e.claimed ~= true and (tonumber(e.progress) or 0) < (tonumber(e.target) or 0) then
			return true
		end
	end
	local step = ProgressConfig.Career[tonumber(profile.career) or 0]
	return step ~= nil and step.metric == metric and (tonumber(profile.careerProg) or 0) < step.target
end

-- Streak state for display and claims. daily = { last = day of last claim, streak = n }.
-- Returns the reward index (1..7) available today, whether it can be claimed, and the streak
-- that a claim today would make.
function ProgressConfig.dailyState(daily: any, today: number): (number, boolean, number)
	local last = type(daily) == "table" and tonumber(daily.last) or nil
	local streak = type(daily) == "table" and tonumber(daily.streak) or 0
	if last == today then
		local idx = ((math.max(1, streak :: number) - 1) % #ProgressConfig.Daily) + 1
		return idx, false, streak :: number
	end
	local nextStreak = if last == today - 1 then (streak :: number) + 1 else 1
	return ((nextStreak - 1) % #ProgressConfig.Daily) + 1, true, nextStreak
end

-- Percent odds per item for a crate, for the odds list: { {slot, item, rarity, pct} }, rarest
-- first (2026-10-24, user: "why is rainbow not in the expensive crate": the Rainbow trail was in
-- the Pro crate all along, 3 %, but as the last of 27 rows, below the fold; the Legendaries now
-- lead the list). The crate roll's filler cards draw from the same table (order-free).
function ProgressConfig.crateTable(crateId: string, Config: any): { any }
	local crate = ProgressConfig.Crates[crateId]
	local out = {}
	if not crate then
		return out
	end
	-- a crate with odds per item (Premium, 2026-11-06): those rows as they are, the rarest first
	if crate.items then
		for _, row in crate.items do
			local item = Config.findCosmetic(row[1], row[2])
			if item then
				table.insert(out, { slot = row[1], item = item, rarity = row[4] or item.rarity, pct = row[3] }) -- (row[4]: its colour in this crate)
			end
		end
		local rank = {}
		for i, r in ProgressConfig.Rarities do
			rank[r] = i
		end
		table.sort(out, function(a, b)
			local ra, rb = rank[a.rarity] or 0, rank[b.rarity] or 0
			if ra ~= rb then
				return ra > rb
			end
			return a.pct < b.pct
		end)
		return out
	end
	local byRarity: { [string]: { any } } = {}
	for _, slot in Config.SlotOrder do
		for _, item in Config.Cosmetics[slot] or {} do
			if item.crate and item.rarity then
				byRarity[item.rarity] = byRarity[item.rarity] or {}
				table.insert(byRarity[item.rarity], { slot = slot, item = item })
			end
		end
	end
	for i = #ProgressConfig.Rarities, 1, -1 do
		local r = ProgressConfig.Rarities[i]
		local list = byRarity[r] or {}
		local pct = crate.odds[r] or 0
		if pct > 0 then
			for _, e in list do
				table.insert(out, { slot = e.slot, item = e.item, rarity = r, pct = pct / #list })
			end
		end
	end
	return out
end

-- All money earned in play x Config.MoneyScale (2026-11-03; Config's note): the rows above keep the numbers before it, and
-- what quests, daily rewards and the free reward pay (and show) is those x the scale, to 2 significant figures.
do
	local Config = require(script.Parent:WaitForChild("Config"))
	local function nice(v: number): number
		local unit = 10 ^ (math.floor(math.log10(v)) - 1)
		return math.floor(v / unit + 0.5) * unit
	end
	local function scale(rows: any)
		for _, row in rows do
			if type(row.cash) == "number" then
				row.cash = nice(row.cash * Config.MoneyScale)
			end
		end
	end
	scale(ProgressConfig.Daily)
	for _, tier in ProgressConfig.QuestPool do
		scale(tier)
	end
	scale(ProgressConfig.Starter)
	scale(ProgressConfig.Career)
	ProgressConfig.FreeReward.cash = nice(ProgressConfig.FreeReward.cash * Config.MoneyScale)
	-- a crate with odds per item (Premium): its odds per rarity, for the odds dots and anything else that reads `odds`
	for _, crate in ProgressConfig.Crates do
		if crate.items and not crate.odds then
			crate.odds = {}
			for _, row in crate.items do
				local item = Config.findCosmetic(row[1], row[2])
				local shown = row[4] or (item and item.rarity) -- (its colour in this crate)
				if item and shown then
					crate.odds[shown] = (crate.odds[shown] or 0) + row[3]
				end
			end
		end
	end
end

return ProgressConfig
