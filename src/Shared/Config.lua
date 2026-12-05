--!strict
-- Config: economy, catalog, upgrades and the radio, shared by server and client.
-- Anything derived from these numbers is exported here once (Config.stats), so the
-- garage shows exactly what the car and the server use. Driving feel lives in
-- DriveConfig, police and rewards in ChaseConfig.
local Config = {}

Config.Version = 4
Config.Title = "TESLA ROADSTER CHASE" -- 2026-10-21 night (user: "Make name Tesla Roadster Chase again"; briefly Roadster Escape, earlier Tesla Roadster Life)
Config.MphPerStud = 0.9 -- display only: 100 studs/s reads as 90 MPH (1.25 until 2026-10-24, user: traffic read ~20 over the limit; city traffic now ~31, highway ~53)
Config.MaxPlayers = 8

-- Upgrades: each level is bought in the garage and saved in the profile.
-- 2026-10-21 (user: "performance upgrades in shop need to be a little more expensive but
-- definitely scale up a lot more in price as player gets more money"; approved table), then
-- 2026-10-24 (user: "make sure upgrades scale up a lot too", next to the wings and engines):
-- levels 1-2 unchanged (affordable in the first minutes), then x8 / x6.25 / x5: level 4 = the
-- Sport engine, level 5 between the Race and Hyper engines; all 15 levels $850,575 (was
-- $169,175). Owned levels are kept. v3 (2026-10-24, user: "lower the ceiling price of things"):
-- 100 / 400 / 1,800 / 6,000 / 18,000 (x4 / x4.5 / x3.3 / x3), Handling x0.75; all 15 $72,325,
-- about half of the realistic best loadout. Model: ProgressConfig header.
-- All money earned in play x this (2026-11-03, user: "make overall money all of it 1.8x"): chase pots, driving
-- income and stunts (ChaseConfig, ChaseService:reward), quests, daily rewards and the free reward (ProgressConfig,
-- the end of the file). Not: prices, fines, Robux cash packs, the Starter Pack and pass gifts. 1 = as before.
-- Back to 1 on 2026-11-04 (user: "we made all money 1.8x what it is now, keep it back to 1x"; 1.8 from 11-03, live since the 08:40:31Z publish).
-- 1.5 since 2026-11-06 (user: "overall make it so players make 1.5$/s what they make now", then "1.5x yes"): everything above x1.5
Config.MoneyScale = 1.5

Config.UpgradePrices = {
	-- v3.7 (2026-10-25, user: "lets make economy closer to what it was before, where it was all much
	-- cheaper but we do need some scaling to it"): 500 .. 60k per track (v3.3 was 220 .. 40k, v3.4-3.6 1k .. 199k)
	-- 2026-10-28 (user: "max upgrades need to be considering its 25k for 4 mins", then "still 185k
	-- for each max one, start at like 500 each, then a few thousand then scale up reasonably",
	-- then "even 12k too low like 3, 25, 85k"; income unchanged): 500 / 3,000 / 25,000 / 85,000 /
	-- 185,000 (level 5 ~30 min at $25k per 4 min); all 15 levels $895,500 (was $268,500).
	-- Owned levels are kept.
	Boost = { 500, 3000, 25000, 85000, 185000 },
	Speed = { 500, 3000, 25000, 85000, 185000 },
	Handling = { 500, 3000, 25000, 85000, 185000 },
}
Config.UpgradeDescriptions = {
	Boost = "Longer BOOST and FLY, quicker recharge",
	Speed = "Higher top speed and acceleration",
	Handling = "More grip and sharper steering",
}

-- Car items by slot (2026-10-20 progression pass; prices re-set by the 2026-10-23 economy pass,
-- user-approved: "increase prices of things that are more expensive cosmetic ... do math so cash
-- values are correct for all items considering how much you make from quests + driving around".
-- Economy v2 (2026-10-23, user-approved; user: "if you get another 2.5k free reward, keep it that
-- means we need to adjust prices of $ amount and $ obtained from robux"): every cash price here
-- x2 again (the free money stays; Robux cash packs got bigger instead). The model, player types
-- and times to afford are in ProgressConfig's header). v3 (2026-10-24): every price / 10-30
-- (user: "it should max out at a much lower amount"): looks are the cheap part ($300-5.5k),
-- performance the slow part (engines up to $25k = the top cash item, wings up to $18k).
-- Row fields: id, name, color {r,g,b}, rarity (Common / Rare / Epic / Legendary / Exclusive = the Aurora pass set, never in crates: colour in the
-- UI; inside every slot the price rises with the rarity), default = owned by everyone, cost =
-- cash price (nil = not sold for cash), crate = can drop from crates, robux =
-- ProgressConfig.Products key (a Developer Product sells the item), pass = ProgressConfig.Passes
-- key (a game pass grants it; Robux only, never cash or crates; owners keep it), stat =
-- performance (Engine: top / accel added to Config.stats; Wing: grip share; no other slot has a
-- stat), shape (Wing geometry the car model shows), galaxy (Paint: an animated tile, Visuals
-- GALAXY), material / reflectance / glow / spoke / ring / hub / anim (looks for
-- CosmeticFxController: glow = the rim spokes are self-lit faces, never Neon; spoke = the spoke
-- colour; ring = lit rings round the rim face edge, lip and hub cap too; hub = the hub cap
-- colour with ring; anim = "cycle" / "rainbow" / a Config.AnimPalettes key; fire = BoostColor
-- jets of real fire, a white-hot core graded into the colours of flame = a Config.FirePalettes
-- key (none = red), ExhaustFxController and UI/ItemVisual).
-- Every slot is a car attribute (Config.lookAttributes); Paint / BoostColor / Interior / Wing
-- are drawn by Visuals, Rims / Tint / Underglow / Trail / WingFinish by CosmeticFxController,
-- Engine is read by the engine sound / exhaust.
-- (Body: 2026-11-06, the car itself: the Roadster or the Roadster V2, the crate car; its car attribute "Body" picks the look, VisualsV2)
Config.SlotOrder = { "Engine", "Body", "Wing", "Paint", "Rims", "Doors", "Tint", "Underglow", "BoostColor", "Trail", "Interior" }
-- Rarity follows the cash price (2026-10-27, user: "make it so that the rarities match based on
-- pricing. rainbow glow and trail are rarest"): Common under $5,000, Rare $5,000-11,999, Epic
-- $12,000-29,999, Legendary $30,000+ (the engines and wings already fit). Crate-only items keep
-- theirs, except Pulse (the rainbow glow) and the Rainbow trail: Mythic, the rarest crate drop
-- (ProgressConfig.Crates). Rarity also sets how loud GLOW / JETS / TRAIL look (CosmeticTiers).
Config.Cosmetics = {
	Engine = {
		{ id = "Stock", name = "Stock", color = { 150, 156, 166 }, rarity = "Common", default = true, stat = { top = 0, accel = 0 } },
		-- 2026-10-28 (user: "increase engine a lot too. Engine updates should be 15,000, 45,000 and
		-- 150,000"; were 5,500 / 20,000 / 55,000). Rarity stays blue / purple / gold, not by price
		-- (user, the same day: "make engines blue purple and legendary"). Owners keep them.
		{ id = "Sport", name = "Sport", color = { 95, 227, 255 }, rarity = "Rare", cost = 15000, robux = "Engine_Sport", stat = { top = 6, accel = 3 } },
		{ id = "Race", name = "Race", color = { 175, 100, 255 }, rarity = "Epic", cost = 45000, robux = "Engine_Race", stat = { top = 12, accel = 6 } },
		{ id = "Hyper", name = "Hyper", color = { 255, 190, 60 }, rarity = "Legendary", cost = 150000, robux = "Engine_Hyper", stat = { top = 20, accel = 10 } },
		-- AURORA (2026-10-28, user: "Make it so the aurora pack gives an additional MPH boost", "for aurora
		-- engine make it futuristic", "make sure in shop you indicate somehow the aurora pack comes with a
		-- special engine"): the Roadster Aurora pass's own engine, never sold for cash or crates. Hyper's
		-- numbers + exactly 10 MPH of top speed; its sound is the electric voice (CarFeelConfig.Engines.Aurora).
		{ id = "Aurora", name = "Aurora", color = { 40, 235, 190 }, rarity = "Exclusive", pass = "Premium", stat = { top = 20 + 10 / Config.MphPerStud, accel = 10 } },
	},
	-- The car itself (2026-11-06, user: "add the car in upgrades as a crate item in live game. Should be named Roadster V2. It should be the rarest crate item",
	-- "Should be its own rarity, and it should have the accelaration, top speed addition, look, and hitting cars twice as far"): the Roadster everyone has, and the
	-- Roadster V2, the new body made in the car model local copy ([UPDATE TREES\car; VisualsV2 builds it), crate only, its own rarity Exotic. stat: topMul / accelMul
	-- on the whole top speed and acceleration, upgrades and engines included (Config.stats; the copy's Config.NewCar 1.13 / 2.5), throw = how much farther a traffic
	-- car I hit flies (TrafficController: its velocity x sqrt(throw)). Shown in the shop's BODY tab (UPGRADES until 2026-11-21).
	-- (2026-11-21, user: "v2 should have better traction - we need the higher traction to work better for v2 specifically so faster accelorating cars")
	-- grip = added to the car's grip (the tyres' friction, up to its 2.0 cap), traction = x the tyres' friction weight against the road
	-- (Tune.forCar). The V2's 0.45 / 7 bring its tyres to friction 2, weight 21, about 1.94 against the road: its whole stock launch.
	-- ease = added to the police chase's easing for its driver (ChaseService:bodyEase; 0 / none = the chase as for any car)
	Body = {
		{ id = "Roadster", name = "Roadster", color = { 185, 191, 202 }, rarity = "Common", default = true },
		-- the template cars (2026-11-21; built by Shared/KitCar from their Shared/BodyKits rows). `card` = each car's card picture (Astra art from a
		-- render of the car, uploaded 2026-11-21; UI/CardArt reads a row's `card` first). boost = x on BOOST's push and its top speed bonus (Config.stats
		-- boostScale; none = 1). The user, 2026-11-21, after playing them: "dont add the hover pod in the game" (its row is gone); "make devlo x the
		-- rarest and most expensive out of all of them -> and it boosts faster than other cars, lambo should have weaker boost speed but faster regular
		-- driving, lambro solo should be in the middle between these two, orbit should have fast 0-60 but not crazy top, devlo x should be the fastest.
		-- put it at 3mil dollars and make it the robux amount instead of the bike. make it so lambro solo and the bike are in crates at the pink %".
		-- The user's: Devlo X's $3,000,000, its 1,250 Robux (ProgressConfig.Products.Body_Devlo) and Exotic rarity, Solo and the bike Mythic (the pink)
		-- in crates, the ORDER of the stats (boosted top Devlo > Solo > Cyclone, regular top Cyclone > Solo > Devlo, Orbit the quickest 0-60 with the
		-- lowest top). The session's (Run F2): every stat number, Cyclone's $1,200,000 / Legendary and Orbit's $400,000 / Epic.
		-- CASH PRICES (2026-11-21, user, after first asking for Orbit, Nightfall, Solara and the bike to be removed: "actually just keep them its
		-- fine, but make the prices starting at 100k, then go up by a few hundred k, just keep that 1 3mil car and the 1.2 mil at 350k, adjust by cash
		-- prices, that meaans put the 800k to 250k each", then "make it 400k not 350k"): Orbit $100,000 (was 400,000: the cheapest, the coordinator's
		-- reading of "starting at 100k"), Nightfall and Solara $250,000 each (were 800,000), Lambro Cyclone $400,000 (was 1,200,000), Devlo X stays
		-- $3,000,000. All four cars stay in the game.
		-- CHANGED AGAIN (2026-11-21, ~19:3xZ, user: "actually keep it the same except 800k vehicles make them 400k, and the 400k one make it 200k,
		-- dont give refunds actually"): Nightfall and Solara $400,000 each, Orbit $200,000; "the same" read by the coordinator as the prices the live
		-- game had (the user names the cars by them): Lambro Cyclone back to $1,200,000, Devlo X $3,000,000. No refund: CarRefundService is removed.
		{ id = "Orbit", name = "Orbit", color = { 255, 198, 26 }, rarity = "Epic", card = "rbxassetid://88908767893903", cost = 200000,
			stat = { topMul = 1.0, accelMul = 2.6, grip = 0.45, traction = 7 } },
		-- Nightfall (the hover coupe) and Solara (the teardrop): the two cars after the user's reference images (2026-11-21: "then make car images
		-- referencing the following images provided" = [ new models\refs\), modelled in Blender on their "Model in Blender", uploaded on their
		-- "Upload them" / "Upload the rest". EVERYTHING here is the session's placeholder: the names (working names), colour, rarity, price and
		-- stats. Their `card` pictures: Astra art from a render of each, uploaded on the user's "Upload the cards". Not in a crate, no Robux.
		{ id = "Solara", name = "Solara", color = { 176, 148, 104 }, rarity = "Legendary", card = "rbxassetid://134103998890806", cost = 400000,
			stat = { topMul = 1.10, accelMul = 2.1, grip = 0.4, traction = 6 } },
		-- (2026-11-21, user: "if nightfall or solara one is better make it 650k not 400k": Nightfall is the better one by the coordinator's reading
		-- of the stats: top speed x1.14 against Solara's x1.10, which is what escapes a chase; Solara is ahead only on 0-60, x2.1 against x2.0, and
		-- traction. Nightfall $650,000, its row after Solara's to keep the price order; Solara stays $400,000.)
		{ id = "Nightfall", name = "Nightfall", color = { 34, 22, 58 }, rarity = "Legendary", card = "rbxassetid://94831089721100", cost = 650000,
			stat = { topMul = 1.14, accelMul = 2.0, grip = 0.4, traction = 5.5 } },
		-- ORDER (2026-11-21, user: "order cars by price with roadster v2 being second to last"): the rows are the shop's order: the Roadster, then
		-- by cash price (Orbit 200k, Nightfall and Solara 400k, Lambro Cyclone 1.2M: its row moved here from after Orbit), then the two crate-only
		-- cars with no price (the coordinator's place for them: after the priced ones, as they stood), the Roadster V2 second to last, Devlo X (3M) last.
		{ id = "Cyclone", name = "Lambro Cyclone", color = { 4, 175, 236 }, rarity = "Legendary", card = "rbxassetid://123132430593126", cost = 1200000,
			stat = { topMul = 1.20, accelMul = 1.8, boost = 0.6, grip = 0.3, traction = 5 } },
		-- Neon Rider, the bike (2026-11-21, user: "this should be a robux item only. 1250 and better than aurora", "the police chases should be easier
		-- than the aurora. acceleration should be a little slower than v2"; then, after playing, "make it so lambro solo and the bike are in crates at the
		-- pink %", update premium ... "25% for bike": a crate car since, its game pass 2093789132 unused and not for sale). Stats: the session's, unchanged.
		-- LOOK (2026-11-21, user: "roadster v2 and devlo should be rainbow up top and the bike and other car should be red"): `look` = the rarity
		-- whose colours the car's shop cards show (Garage.rarityColor / flowRarity): the V2 and Devlo X show Mythic's rainbow, the Neon Rider and
		-- Lambro Solo ("other car": the coordinator's reading, the other pink one) Exotic's red. Their `rarity` is unchanged: crate pools, odds
		-- and duplicate refunds go by it, and the crate screens still colour by it.
		{ id = "NeonRider", name = "Neon Rider", color = { 60, 220, 255 }, rarity = "Mythic", look = "Exotic", card = "rbxassetid://79859656421802", crate = true,
			stat = { topMul = 1.10, accelMul = 2.2, grip = 0.45, traction = 6, ease = 0.04 } },
		{ id = "Solo", name = "Lambro Solo", color = { 205, 205, 205 }, rarity = "Mythic", look = "Exotic", card = "rbxassetid://139553584931499", crate = true,
			stat = { topMul = 1.16, accelMul = 2.0, grip = 0.35, traction = 5.5 } },
		-- (2026-11-21, user: "put roadster v2 almost at end before devlo x": its row moved here from second place)
		{ id = "V2", name = "Roadster V2", color = { 255, 40, 60 }, rarity = "Exotic", look = "Mythic", crate = true, stat = { topMul = 1.13, accelMul = 2.5, throw = 2, grip = 0.45, traction = 7 } },
		{ id = "Devlo", name = "Devlo X", color = { 60, 220, 255 }, rarity = "Exotic", look = "Mythic", card = "rbxassetid://86254490213238", cost = 3000000, robux = "Body_Devlo",
			stat = { topMul = 1.12, accelMul = 2.2, boost = 1.5, grip = 0.45, traction = 6 } },
	},
	-- The base car has a clean rear deck; wings add downforce (grip) and share one shape. Every wing
	-- is bought with cash (user 2026-10-23: Carbon / Gold are no longer Robux items, owners keep
	-- them; the black (Sport) and white (Track) wings are the most expensive). Grip follows the
	-- price, no wing lost grip (Sport 0.02 / Track 0.03 -> 0.12).
	Wing = {
		{ id = "None", name = "Clean Deck", color = { 150, 156, 166 }, rarity = "Common", default = true },
		-- the reference sheet's big wing (model agent's Wing* parts), in four finishes
		-- black is the top wing, then white, then the gold one (2026-10-25, user: "wings are a little too
		-- expansive, and black should be best, then white, then the yellowish one"); best grip on top
		-- (2026-10-25 later: glow "lower price a little", jets "lower more", trail "10 20, 35", cabin "scale up to
		-- 20 but not all really expnsive"; all from the live v3.4 numbers)
		{ id = "Carbon", name = "Carbon Wing", color = { 40, 43, 50 }, rarity = "Rare", cost = 7500, shape = "Track", stat = { grip = 0.06 }, reflectance = 0.15 },
		{ id = "Gold", name = "Gold Wing", color = { 214, 172, 72 }, rarity = "Epic", cost = 20000, shape = "Track", stat = { grip = 0.1 }, material = "Metal", reflectance = 0.3 },
		{ id = "Track", name = "Track Wing", color = { 225, 229, 236 }, rarity = "Legendary", cost = 35000, shape = "Track", stat = { grip = 0.12 } },
		{ id = "Sport", name = "Sport Wing", color = { 26, 27, 30 }, rarity = "Legendary", cost = 50000, shape = "Track", stat = { grip = 0.14 }, reflectance = 0.08 },
		-- Admin Wing (2026-11-13, the MONEY RUN, user: "have shared rewards and an exclusive admin abuse wing at the end"): the whole game's shared bar gives it
		-- (Lib/AdminEvent); no price, crate or pass. Event like Admin Blue: its card shows only to those who have it (Config.ownedOnly). `shape` "Admin" = an
		-- event's FIXED wing, not the deck wing: a tall twin-element GT wing, carbon planes between gold endplates on gold swan necks, the admin shield and bolt
		-- raised on the endplates, in the car's own materials (Shared/EventCosmetics.Wings: its numbers and its build; Visuals WING.fixed). `color` = its gold.
		-- Looks only: no `stat`, so no grip (the game sells grip with the wings above; + grip here = one number in this row).
		{ id = "AdminWing", name = "Admin Wing", color = { 232, 178, 52 }, rarity = "Event", event = "Money Run event", shape = "Admin" },
	},
	Paint = {
		{ id = "Silver", name = "Liquid Silver", color = { 185, 191, 202 }, rarity = "Common", default = true },
		-- the paint ladder (2026-10-24, user: "it should go green, yellow, black, white, purple, blue,
		-- orange, red. and paint should be more scaled up and even start a little higher"; "red is the
		-- best for all of these"). 2026-10-25 (user: "make paints more expensive, like a little bit make
		-- red like 40"): +20 % at the bottom rising to +60 % at the top (was 1000 / 1600 / 2500 / 3600 /
		-- 5200 / 8000 / 13000 / 25000)
		{ id = "Green", name = "Racing Green", color = { 22, 74, 48 }, rarity = "Common", cost = 1200, crate = true },
		{ id = "Gold", name = "Champagne Gold", color = { 205, 168, 95 }, rarity = "Common", cost = 2000, crate = true },
		{ id = "Black", name = "Obsidian", color = { 27, 31, 40 }, rarity = "Common", cost = 3200, crate = true },
		{ id = "White", name = "Pearl White", color = { 235, 239, 244 }, rarity = "Common", cost = 4800, crate = true },
		{ id = "Royal", name = "Royal Purple", color = { 96, 42, 168 }, rarity = "Rare", cost = 7000, crate = true },
		{ id = "Blue", name = "Electric Blue", color = { 35, 107, 237 }, rarity = "Rare", cost = 11000, crate = true },
		{ id = "Orange", name = "Sunset Orange", color = { 236, 108, 38 }, rarity = "Epic", cost = 18000, crate = true },
		{ id = "Red", name = "Signature Red", color = { 198, 35, 45 }, rarity = "Legendary", cost = 40000, crate = true },
		-- animated galaxy skins (user, 2026-10-21; Visuals reads `galaxy` and drifts a nebula over the
		-- body; `color` is the dark space base). Game passes since 2026-10-23 (user: "make the 2
		-- colors game passes"): out of the crates, never sold for cash; ids kept so owners keep them.
		{ id = "Purple", name = "Galaxy Violet", galaxy = "Violet", color = { 16, 10, 34 }, rarity = "Epic", pass = "Galaxy_Violet" },
		{ id = "Pink", name = "Galaxy Rose", galaxy = "Rose", color = { 30, 10, 26 }, rarity = "Epic", pass = "Galaxy_Rose" },
		-- ROADSTER AURORA (the premium game pass, looks only): teal / green / violet aurora curtains
		-- drifting over midnight black (Visuals GALAXY key "Aurora"; the base colour until the tile is
		-- uploaded)
		-- (`accent`: the cabin's door light lines; other paints light them in their own colour)
		{ id = "Aurora", name = "Aurora", galaxy = "Aurora", color = { 8, 12, 22 }, accent = { 40, 235, 190 }, rarity = "Exclusive", pass = "Premium" },
		-- Career Yellow (2026-11-01, user: "The last career quest should give like a sepcial yellow/career color.
		-- Add in shop /garage too. It can only be unlocked completing career quests"): `career` = no price, no
		-- crate, no pass: only the career's last step grants it (ProgressConfig.Career); the shop shows it locked.
		-- Career Gold since 11-06 (user: "for the Career yellow make it shiny like have sparkles like gold. Name it career Gold"): a moving paint, Visuals
		-- GALAXY "CareerGold" (gold glitter: fine flakes and a soft sheen) drifting over a deeper gold; the id stays "Career", so owners keep it.
		-- Its star glints are an effect on the body since 11-07 (user: "make the stars like a vfx on top not in the decal itself"): `stars` = a
		-- Shared/PaintStars look (twinkles and glints that come up on the paint: CosmeticFxController in the world, UI/ItemVisual in the shop).
		{ id = "Career", name = "Career Gold", galaxy = "CareerGold", stars = "gold", color = { 232, 174, 36 }, accent = { 255, 214, 90 }, rarity = "Career", career = true },
		-- Admin Blue (2026-11-05, Admin Abuse's run: "30 minutes the player gets an exclusive car paint"; blue since 11-06: "blue paint special thats
		-- in admin abuse and add it to shop only for people that have it"): no price, no crate, no pass; only the run's last mark gives it (Lib/AdminRun).
		-- `event` = the garage's words for how you get it; its card shows only to those who have it. (id "Blaze": it was an orange Admin Blaze.)
		-- A moving paint since 11-06 ("that should be a moving rare texture ... have it have a cool blue color"): Visuals GALAXY "AdminBlue"
		-- (a hex energy field since 11-07, the user's pick of three after "definitely not that image": a blue honeycomb, charged cells glowing from inside,
		-- pulses running round their edges; shield badges with a lightning bolt 11-06 .. 11-07) drifting over this deep blue base, its shop bucket MenuKit.BucketGalaxy.AdminBlue.
		{ id = "Blaze", name = "Admin Blue", galaxy = "AdminBlue", color = { 8, 24, 78 }, accent = { 70, 225, 255 }, rarity = "Event", event = "Admin Abuse event" },
		-- Admin Gold (2026-11-13, the MONEY RUN; for the top individual reward the user chose "A new exclusive paint ... a new moving paint made for this
		-- event"): a player's own survival ladder ends in it (Lib/AdminEvent); no price, crate or pass. Event like Admin Blue: its card shows only to those who
		-- have it. A moving paint: Visuals GALAXY "AdminGold" (money in fine gold line, coins, bars and gems, over a deeper gold weave with a slow sheen across
		-- it: [UPDATE TREES\admin-abuse\tools\admin_gold_tile.py) drifting over this deep gold base; its door lines a warm bright gold; its shop bucket
		-- MenuKit.BucketGalaxy.AdminGold. Neither image is uploaded yet (Shared/EventCosmetics.Images, both 0): until then the car wears this plain gold with
		-- its door lines and the bucket is the plain one in this colour.
		{ id = "AdminGold", name = "Admin Gold", galaxy = "AdminGold", color = { 196, 142, 22 }, accent = { 255, 208, 84 }, rarity = "Event", event = "Money Run event" },
		-- Admin Green (2026-11-20, the MONEY RUN; user: "for the final reward make a skin for the client one thats green and then a boost thats green for
		-- the group one"): Event like Admin Gold. A moving paint, a green circuit board: bright green traces, pads and chips drifting over this dark board
		-- green (assets/paint/galaxy_admingreen_tile.png, made by backups/2026-11-20-admin-rewards/tools/admin_green_art.py from the circuit tile first
		-- drawn for Admin Blue); its image ids in Shared/EventCosmetics.Images (0 until uploaded: the plain colour till then).
		{ id = "AdminGreen", name = "Admin Green", galaxy = "AdminGreen", color = { 6, 58, 26 }, accent = { 110, 255, 140 }, rarity = "Event", event = "Admin Abuse event" }, -- (both events give it since 2026-11-21; "Money Run event" before)
		-- ADMIN PURPLE 2026-11-28 (RUN FROM THE CIA's last reward in place of Admin Green; user: "instead of admin green, do a different admin color ->
		-- actually a diffferent texture too", then "the purple thunder paint looks good"): Event like Admin Green. A moving paint, purple storm arcs
		-- drifting over this deep violet (assets/paint/galaxy_adminpurple_tile.png = the picked assets/paint/next/galaxy_adminviolet_tile.png); its image
		-- ids in Shared/EventCosmetics.Images (0 until uploaded: the plain colour till then). The door lines the arcs' magenta-violet.
		{ id = "AdminPurple", name = "Admin Purple", galaxy = "AdminPurple", color = { 78, 8, 128 }, accent = { 220, 100, 255 }, rarity = "Event", event = "Admin Abuse event" },
	},
	-- door style (model agent: car attribute DoorStyle; Visuals.setDoors for previews)
	Doors = {
		{ id = "Butterfly", name = "Butterfly", color = { 150, 156, 166 }, rarity = "Common", default = true },
		-- 2026-10-28 (user: "gull wing doors make at least 14999"; was 8,800 Rare): Epic by price
		{ id = "GullWing", name = "Gull-Wing", color = { 95, 227, 255 }, rarity = "Epic", cost = 14999, crate = true, robux = "Doors_GullWing" },
	},
	Rims = {
		{ id = "Silver", name = "Silver", color = { 196, 201, 210 }, rarity = "Common", default = true, material = "Metal" },
		-- (2026-11-03, the six-bar wheel from Blender, on both cars since 2026-11-07: was { 24, 25, 28 } SmoothPlastic 0.1, which mirrors the sky: on
		-- the new disc it read teal. Metal stays black; a shade lighter than the bars, so they still show)
		{ id = "Black", name = "Gloss Black", color = { 40, 42, 47 }, rarity = "Common", cost = 1800, crate = true, material = "Metal", reflectance = 0.14 },
		{ id = "Gunmetal", name = "Gunmetal", color = { 74, 79, 88 }, rarity = "Common", cost = 2600, crate = true, material = "Metal" },
		{ id = "Bronze", name = "Bronze", color = { 150, 104, 62 }, rarity = "Common", cost = 4400, crate = true, material = "Metal" },
		{ id = "Chrome", name = "Chrome", color = { 225, 230, 238 }, rarity = "Rare", cost = 6600, crate = true, material = "Metal", reflectance = 0.45 },
		{ id = "Gold", name = "24K Gold", color = { 214, 172, 72 }, rarity = "Epic", crate = true, material = "Metal", reflectance = 0.3 },
		-- glowing cyan spokes: self-lit faces (2026-10-23; was Neon, against the no-Neon rule)
		{ id = "Cyber", name = "Cyber", color = { 95, 227, 255 }, rarity = "Legendary", crate = true, material = "Metal", glow = true },
		-- ROADSTER AURORA (user 2026-10-23: "for robux car make the wheels look cooler"): smoked
		-- chrome face and hub, self-lit spokes, a lit ring round the face edge + lip and one round the
		-- hub (`ring`), all sweeping teal / green / violet with the underglow; no Neon
		{ id = "Aurora", name = "Aurora Chrome", color = { 16, 19, 24 }, rarity = "Exclusive", pass = "Premium", material = "Metal", reflectance = 0.3, glow = true, ring = true, spoke = { 40, 235, 190 }, hub = { 14, 16, 20 }, anim = "aurora" },
		-- RING RUN 2026-11-27 (Admin Abuse's third event's prize, Lib/AdminSky): SKY RING: a cloud-silver face, self-lit spokes
		-- and rings sweeping sky blue / white / gold (palette skyring), the 24K Gold rims' gold on the hub; no Neon. Shown only to
		-- its owners (`event`); no price, crate or pass
		{ id = "SkyRing", name = "Sky Ring", color = { 206, 222, 240 }, rarity = "Event", event = "Ring Run event", material = "Metal", reflectance = 0.35, glow = true, ring = true, spoke = { 120, 225, 255 }, hub = { 214, 172, 72 }, anim = "skyring" },
	},
	-- 2026-10-24 (user: "tint, do other colors, make black most expensive, instead of turqoise
	-- make it red. dont change prices much"): Smoke (black) is the top cash tint; the old
	-- Emerald (dark teal, read as turquoise) is a red tint now (id kept: owners keep it).
	Tint = {
		-- neutral dark smoky grey since 2026-10-24 (was 40, 28, 22, a warm brown; user: "is it brown?" ->
		-- "change the default Factory tint to a neutral dark smoky grey"); Smoke stays the near-black upgrade
		{ id = "Factory", name = "Factory", color = { 34, 36, 40 }, rarity = "Common", default = true },
		-- 2026-10-24 (user: "red tint needs to be most expensive ... black second best")
		{ id = "Blue", name = "Deep Blue", color = { 22, 38, 70 }, rarity = "Common", cost = 1000, crate = true },
		{ id = "Smoke", name = "Smoke", color = { 12, 12, 14 }, rarity = "Common", cost = 2800, crate = true },
		{ id = "Emerald", name = "Ruby Red", color = { 86, 20, 26 }, rarity = "Common", cost = 4200, crate = true },
		{ id = "Violet", name = "Violet", color = { 48, 24, 74 }, rarity = "Epic", crate = true },
		{ id = "Gold", name = "Mirror Gold", color = { 120, 92, 34 }, rarity = "Legendary", crate = true, reflectance = 0.5 },
		{ id = "Aurora", name = "Aurora Glass", color = { 14, 40, 44 }, rarity = "Exclusive", pass = "Premium", reflectance = 0.3 },
	},
	-- 2026-10-24 (user: "make jets and glow expensive to get. green should be cheapest. yellow
	-- should not be a crate item. instead yellow is one of tcheapest"): Gold (the yellow) left
	-- the crates and is sold for cash; owners keep it.
	Underglow = {
		{ id = "None", name = "None", color = { 60, 64, 72 }, rarity = "Common", default = true },
		-- 2026-10-24 (user: "glow needs to be a little bit more expensive scaling up, red is the best");
		-- 2026-10-27 (user: "glow should be 35k"): Red 25k -> 35k, the ladder stretched evenly from Green
		-- (x1.58 a step; was 5,000 / 7,000 / 10,000 / 15,000 / 25,000)
		-- 2026-10-30 (user: "make glow jets and trail prices scale up more. Max should be around 35-50k. consider
		-- the crates and rarities to get these too"): x1.65 a step up to Red 50k (was 3,600 / 5,700 / 9,000 /
		-- 14,000 / 22,000 / 35,000), rarity by price again (White Rare -> Epic, Violet Epic -> Legendary), so
		-- the crates' tiers follow (ProgressConfig.Crates). Then (user: "glow max should be 35k, 25k, 20k, 12k
		-- etc."): Red 50,000 -> 35,000, Violet 32,000 -> 25,000 (Legendary -> Epic); Cyan 20k, White 12k, Gold
		-- 7k, Green 4k as they were
		{ id = "Green", name = "Green", color = { 90, 255, 120 }, rarity = "Common", cost = 4000, crate = true },
		{ id = "Gold", name = "Gold", color = { 255, 190, 60 }, rarity = "Rare", cost = 7000 },
		{ id = "White", name = "White", color = { 235, 240, 255 }, rarity = "Epic", cost = 12000, crate = true },
		{ id = "Cyan", name = "Cyan", color = { 95, 227, 255 }, rarity = "Epic", cost = 20000, crate = true },
		{ id = "Violet", name = "Violet", color = { 160, 90, 255 }, rarity = "Epic", cost = 25000, crate = true },
		{ id = "Red", name = "Red", color = { 255, 26, 34 }, rarity = "Legendary", cost = 35000, crate = true },
		{ id = "Pulse", name = "Pulse", color = { 255, 90, 200 }, rarity = "Mythic", crate = true, anim = "cycle" },
		{ id = "Aurora", name = "Aurora", color = { 40, 235, 190 }, rarity = "Exclusive", pass = "Premium", anim = "aurora" },
	},
	BoostColor = {
		-- 2026-10-27 (user: "make jets a little more spensive, like red should be 20k"): every step about
		-- x1.4-1.5 up to Inferno 20k (was 2,600 / 3,500 / 4,800 / 6,500 / 9,000 / 13,000)
		-- 2026-10-30 (Underglow's note: "scale up more. Max should be around 35-50k"): x1.65-1.9 a step up to
		-- Inferno 45k (was 3,000 / 4,200 / 6,000 / 8,500 / 13,000 / 20,000), rarity by price (Gold Common ->
		-- Rare, Violet Rare -> Epic, Inferno Epic -> Legendary). Then (user: "jets make white the 3k. jets make
		-- 8.5k 8k. and jets max make it 30k"): White Hot 24,000 -> 3,000 (Common; listed first, the shop goes
		-- by this order), Afterburner 8,500 -> 8,000, Inferno 45,000 -> 30,000 (still Legendary); then (user:
		-- "Move Ion Green") Ion Green 3,000 -> 20,000 (Common -> Epic) into White Hot's old place between
		-- Ultraviolet and Inferno: 3k / 5k / 8k / 14k / 20k / 30k
		{ id = "Ice", name = "Ice Blue", color = { 112, 223, 255 }, rarity = "Common", default = true },
		{ id = "White", name = "White Hot", color = { 245, 250, 255 }, rarity = "Common", cost = 3000, crate = true },
		{ id = "Gold", name = "Solar Gold", color = { 255, 200, 80 }, rarity = "Rare", cost = 5000 },
		{ id = "Orange", name = "Afterburner", color = { 255, 144, 49 }, rarity = "Rare", cost = 8000, crate = true },
		{ id = "Violet", name = "Ultraviolet", color = { 166, 119, 255 }, rarity = "Epic", cost = 14000, crate = true },
		{ id = "Green", name = "Ion Green", color = { 136, 255, 105 }, rarity = "Epic", cost = 20000, crate = true },
		-- fiery red: ExhaustFxController keeps a hot yellow-white core and grades it into red-orange
		{ id = "Red", name = "Inferno", color = { 255, 60, 50 }, rarity = "Legendary", cost = 30000, crate = true, fire = true },
		{ id = "Pink", name = "Plasma Pink", color = { 255, 92, 200 }, rarity = "Rare", crate = true },
		{ id = "Aurora", name = "Aurora", color = { 60, 245, 200 }, rarity = "Exclusive", pass = "Premium" },
		-- Admin Green (2026-11-20, the MONEY RUN; the user's "a boost thats green for the group one", with the paint of that name): Event, no price,
		-- crate or pass, shown only to those who have it (Config.ownedOnly). Real green FIRE, burning as Inferno burns red (`fire`, `flame` =
		-- Config.FirePalettes.green), not Ion Green's green-tinted vapour; `color` = that fire's main green.
		{ id = "AdminGreen", name = "Admin Green", color = { 40, 235, 70 }, rarity = "Event", event = "Money Run event", fire = true, flame = "green" },
	},
	Trail = {
		{ id = "None", name = "None", color = { 60, 64, 72 }, rarity = "Common", default = true },
		-- 2026-10-30 (user: "make trails 7k 12k, 12k 18k and 20k 25k"): 7,000 / 12,000 / 20,000 -> 12,000 /
		-- 18,000 / 25,000 (9,000 / 20,000 / 40,000 for an hour before), rarity by price: all Epic (White Rare
		-- -> Epic at 12k)
		{ id = "White", name = "White", color = { 235, 240, 255 }, rarity = "Epic", cost = 12000, crate = true },
		{ id = "Cyan", name = "Cyan", color = { 95, 227, 255 }, rarity = "Epic", cost = 18000, crate = true },
		{ id = "Red", name = "Red", color = { 255, 50, 60 }, rarity = "Epic", cost = 25000, crate = true }, -- the top trail (user 2026-10-24)
		{ id = "Violet", name = "Violet", color = { 160, 90, 255 }, rarity = "Epic", crate = true },
		-- crate only, Mythic with the Pulse glow: the rarest drop of both crates (2026-10-27, user:
		-- "rainbow glow and trail are rarest"; was Legendary)
		{ id = "Rainbow", name = "Rainbow", color = { 255, 120, 80 }, rarity = "Mythic", crate = true, anim = "rainbow" },
		{ id = "Aurora", name = "Aurora", color = { 40, 235, 190 }, rarity = "Exclusive", pass = "Premium", anim = "aurora" },
		-- Admin Blue (2026-11-07, user: "ROADSTERADMIN1 ... Exclusive Admin Blue Trail", "admin blue trail like the admin paint make it
		-- only visible when obtained. Make it have cool sparkle vfx"): Event like Admin Blue's paint; no price, crate or pass: the
		-- reward code ROADSTERADMIN1 gives it (and Lib/OwnerGrants); shown only to those who have it (Config.ownedOnly). The paint's
		-- blues and cyan flow back along the ribbons (palette "adminblue"); `sparkle = "admin"` sheds twinkles and glints along and
		-- behind them (CosmeticTiers.Sparkle: CosmeticFxController, the shop's preview UI/ItemVisual)
		{ id = "AdminBlue", name = "Admin Blue", color = { 70, 225, 255 }, rarity = "Event", event = "Reward code", anim = "adminblue", sparkle = "admin" },
		-- ADMIN RED 2026-11-28 (the MONEY RUN's shared bar's last reward; user: "a different color trail for it a special one like the admin
		-- trail but a red color"): Admin Blue's trail in reds. Event, no price / crate / pass / code: only the event grants it (Lib/AdminEvent);
		-- shown only to owners. Palette "adminred" flows back along the ribbons; sparkle "adminred" = Admin Blue's twinkles and glints in red / white.
		{ id = "AdminRed", name = "Admin Red", color = { 255, 48, 40 }, rarity = "Event", event = "Admin Abuse event", anim = "adminred", sparkle = "adminred" },
	},
	Interior = {
		{ id = "Ivory", name = "Ivory", color = { 225, 220, 206 }, rarity = "Common", default = true },
		-- seat colours x2 on 2026-10-28 (user: "increase seat prices"; were 2,600 / 5,000 / 9,000), rarity by
		-- price: Carbon Black Common -> Rare, Sport Red Rare -> Epic
		{ id = "Black", name = "Carbon Black", color = { 34, 38, 45 }, rarity = "Rare", cost = 5000, crate = true },
		{ id = "Tan", name = "Saddle Tan", color = { 155, 103, 62 }, rarity = "Rare", cost = 10000, crate = true },
		{ id = "Red", name = "Sport Red", color = { 145, 34, 43 }, rarity = "Epic", cost = 18000, crate = true },
		{ id = "Aurora", name = "Aurora", color = { 24, 66, 70 }, rarity = "Exclusive", pass = "Premium" },
	},
	-- V5 2026-11-28 (GLIDERS; design [update 2 tree/map-expansion/reports/V5_design.md G1): THE GLIDER, a PLAYER'S item opened in
	-- every dive (Services/SkydiveService sets the player attribute SkyGlider; Shared/Gliders builds the `style`), NOT a car
	-- attribute: Glider is deliberately NOT in Config.SlotOrder (lookAttributes never sees it). Looks only (no `stat`), cash only
	-- (no crate, robux or pass), no `default` row (Config.newProfile gives a slot's item only when a row is `default`: nobody gets
	-- a glider for free). Fields: color = main, accent, third? (a third colour), style = a Shared/Gliders.Styles key (the shape),
	-- anim? = a Config.AnimPalettes key, card = the shop card's image id (0 = none yet: the swatch is drawn), event (the Admin row:
	-- shown only to its owner, Config.ownedOnly). Classic = the old parachute's canopy and price (SkydiveConfig.Shop.Price; owning
	-- the old parachute = owning Classic: SkydiveService's migration); its colours are the car's paint in turn with White in a
	-- dive (Red when the paint is a galaxy or unknown). Every other name, price, shape and colour is the design's [MINE].
	-- G6 2026-11-28 (the user: "gloder colors more vibrant"): every row's colours brighter and more saturated (the card pictures'
	-- colours); the old ones are in [update 2 tree/map-expansion/reports/G6.md
	Glider = {
		{ id = "Classic", name = "Classic", color = { 238, 30, 38 }, accent = { 252, 252, 250 }, rarity = "Epic", cost = 25000, style = "ram", card = 119758938639213 },
		{ id = "Dome", name = "Sunset Dome", color = { 255, 112, 0 }, accent = { 252, 252, 250 }, rarity = "Epic", cost = 28000, style = "dome", card = 130129666056976 },
		{ id = "Para", name = "Paraglider", color = { 110, 240, 20 }, accent = { 0, 160, 140 }, rarity = "Legendary", cost = 32000, style = "para", card = 130731314071339 },
		{ id = "Kite", name = "Diamond Kite", color = { 238, 24, 36 }, accent = { 255, 212, 0 }, rarity = "Legendary", cost = 36000, style = "kite", card = 115245256709476 },
		{ id = "Delta", name = "Delta Wing", color = { 18, 92, 255 }, accent = { 252, 252, 255 }, third = { 60, 64, 72 }, rarity = "Legendary", cost = 40000, style = "delta", card = 91239380631018 },
		{ id = "Twin", name = "Twin Arc", color = { 228, 18, 48 }, accent = { 252, 252, 255 }, rarity = "Legendary", cost = 45000, style = "twin", card = 114117691143650 },
		{ id = "Checker", name = "Checker", color = { 16, 18, 24 }, accent = { 252, 252, 250 }, rarity = "Legendary", cost = 50000, style = "checker", card = 90101529140935 },
		{ id = "Neon", name = "Neon Pulse", color = { 255, 30, 190 }, accent = { 140, 50, 255 }, third = { 20, 220, 255 }, rarity = "Legendary", cost = 60000, style = "ram", anim = "gliderNeon", card = 76848429047363 },
		-- RING RUN's landing prize (AdminAbuse/SkyConfig.Marks[10]): no price; shown only to its owner (G6 2026-11-28: a honeycomb
		-- of gold cells, Shared/Gliders "admin"; its card NC_TRC_Card_Glider_AdminHex since 11-28; the striped one was 85040798835750)
		{ id = "Admin", name = "Admin Glider", color = { 255, 184, 20 }, accent = { 40, 43, 50 }, third = { 14, 15, 18 }, rarity = "Event", event = "Ring Run event", style = "admin", card = 135840095724805 },
	},
}

-- Animated finishes (the `anim` field) share their palette here, so the car (CosmeticFxController)
-- and the shop cards draw the same sweep. A palette loops through its colours in `period` seconds.
Config.AnimPalettes = {
	-- ROADSTER AURORA: teal -> green -> violet
	aurora = { period = 8, colors = { { 40, 235, 190 }, { 90, 255, 120 }, { 150, 95, 255 } } },
	-- ADMIN BLUE (the Admin Blue trail, 2026-11-07): the Admin Blue paint's blues and cyan with an icy glint
	adminblue = { period = 3.2, colors = { { 24, 80, 235 }, { 70, 225, 255 }, { 170, 240, 255 }, { 40, 120, 255 } } },
	-- ADMIN RED 2026-11-28 (the Admin Red trail): adminblue's four steps in reds: deep crimson, hot red, a pale glint, red-orange
	adminred = { period = 3.2, colors = { { 190, 14, 30 }, { 255, 48, 40 }, { 255, 196, 176 }, { 255, 104, 44 } } },
	-- SKY RING (RING RUN 2026-11-27, the RING RUN's rims): sky blue -> ice white -> gold
	skyring = { period = 3.6, colors = { { 95, 215, 255 }, { 235, 248, 255 }, { 255, 206, 90 } } },
	-- NEON PULSE (V5 2026-11-28, the glider): magenta -> violet -> cyan; Shared/Gliders sweeps it across the canopy's cells
	gliderNeon = { period = 3.0, colors = { { 255, 30, 190 }, { 140, 50, 255 }, { 20, 220, 255 } } },
}

-- The colour of a palette anim at time t (nil for anims without a palette: "cycle" / "rainbow").
function Config.animColor(anim: string?, t: number): Color3?
	if type(anim) ~= "string" then
		return nil
	end
	local p = Config.AnimPalettes[anim]
	if not p then
		return nil
	end
	local list = p.colors
	local n = #list
	local x = ((t / p.period) % 1) * n
	local i = math.floor(x)
	local f = x - i
	f = f * f * (3 - 2 * f) -- ease between stops
	local a, b = list[i + 1], list[((i + 1) % n) + 1]
	return Color3.fromRGB(a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f)
end

-- A palette anim laid out along a ribbon (trails), first colour at both ends so it reads as a loop.
function Config.animSequence(anim: string?): ColorSequence?
	if type(anim) ~= "string" then
		return nil
	end
	local p = Config.AnimPalettes[anim]
	if not p then
		return nil
	end
	local n = #p.colors
	local keys = {}
	for i, c in p.colors do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / n, Color3.fromRGB(c[1], c[2], c[3])))
	end
	local c1 = p.colors[1]
	table.insert(keys, ColorSequenceKeypoint.new(1, Color3.fromRGB(c1[1], c1[2], c1[3])))
	return ColorSequence.new(keys)
end

-- Fire jets (BoostColor rows with `fire`) burn in a palette from here, the row's `flame` (none = red),
-- so the car (ExhaustFxController) and the shop's 3D preview (UI/ItemVisual) burn alike. The flame
-- from its white-hot core out to the tips: core, hot, main, dark, deep; the jets' lights: boostLight
-- (BOOST), glow (the ground under FLY), sideLight (the side jets), jetLight (under the car) and
-- underGlow (the underside while flying; none = CarFeelConfig.Fly.UnderGlowFire).
Config.FirePalettes = {
	-- Inferno
	red = {
		core = { 255, 240, 228 }, hot = { 255, 140, 110 }, main = { 255, 48, 36 }, dark = { 205, 16, 12 }, deep = { 130, 6, 4 },
		boostLight = { 255, 70, 55 }, glow = { 255, 60, 45 }, sideLight = { 255, 120, 100 }, jetLight = { 255, 95, 80 },
	},
	-- Admin Green (2026-11-20)
	green = {
		core = { 240, 255, 228 }, hot = { 170, 255, 120 }, main = { 40, 235, 70 }, dark = { 10, 170, 50 }, deep = { 2, 92, 30 },
		boostLight = { 70, 255, 100 }, glow = { 60, 255, 90 }, sideLight = { 140, 255, 150 }, jetLight = { 110, 255, 125 },
		underGlow = { 50, 255, 80 },
	},
}

-- A `fire` row's palette: its `flame`, none = red.
function Config.firePalette(item: any): any
	return Config.FirePalettes[item.flame] or Config.FirePalettes.red
end
Config.Catalog = Config.Cosmetics

-- Items the garage shows only to players who own them (2026-11-07, made general from Admin Blue's paint): any row with `event` (the
-- garage's words for how it is had: an event's prize, a reward code's) or `ownedOnly = true`. Such rows have no price, crate or pass:
-- only a grant gives them (Lib/AdminRun, CodeService and its Lib/OwnerGrants).
function Config.ownedOnly(item: any): boolean
	return type(item) == "table" and (item.ownedOnly == true or item.event ~= nil)
end

-- The default (free) item of a slot.
function Config.defaultItem(slot: string): any
	for _, item in Config.Cosmetics[slot] or {} do
		if item.default then
			return item
		end
	end
	return (Config.Cosmetics[slot] or {})[1]
end

-- Car attributes for an equipped table (VehicleService on the server, previews on clients).
-- Wing carries the geometry (shape) Visuals knows; WingFinish the item for its colour.
function Config.lookAttributes(equipped: any): { [string]: string }
	local out = {}
	for _, slot in Config.SlotOrder do
		local id = type(equipped) == "table" and equipped[slot] or nil
		local item = Config.findCosmetic(slot, id) or Config.defaultItem(slot)
		if item then
			if slot == "Wing" then
				out.Wing = item.shape or "None"
				out.WingFinish = item.id
			elseif slot == "Doors" then
				out.DoorStyle = item.id
			else
				out[slot] = item.id
			end
		end
	end
	return out
end

-- Traffic paint, shared by every client so cars look the same to everyone.
Config.TrafficColors = {
	{ 211, 220, 228 }, { 47, 64, 91 }, { 191, 66, 48 }, { 217, 170, 63 },
	{ 65, 105, 101 }, { 98, 92, 120 }, { 45, 49, 57 }, { 164, 171, 181 },
	{ 230, 120, 40 }, { 30, 120, 200 }, { 150, 30, 60 }, { 240, 240, 236 },
}

local function level(levels: any, name: string): number
	local value = if type(levels) == "table" then tonumber(levels[name]) else 0
	return math.clamp(math.floor(value or 0), 0, #Config.UpgradePrices[name])
end

local BOOST_BONUS = require(script.Parent:WaitForChild("DriveConfig")).AChassis.Boost.TopSpeedBonus

-- Every per-level number the car uses. DriveConfig holds the base feel; these are
-- the upgrade-dependent values the garage displays and the server enforces.
-- equipped (optional): the Engine adds top speed / accel, the Wing adds grip (Cosmetics stat).
-- extraMph (optional): top speed on top of everything, in MPH (ProgressConfig.passMph: the
-- Roadster Aurora pass +10, 2026-10-28), so the speedometer reads exactly that much more.
function Config.stats(levels: any, equipped: any?, extraMph: number?)
	local boost, speed, handling = level(levels, "Boost"), level(levels, "Speed"), level(levels, "Handling")
	local engine = type(equipped) == "table" and Config.findCosmetic("Engine", equipped.Engine) or nil
	local wing = type(equipped) == "table" and Config.findCosmetic("Wing", equipped.Wing) or nil
	local es = (engine and engine.stat) or {}
	local ws = (wing and wing.stat) or {}
	local bonus = if type(extraMph) == "number" and extraMph > 0 then extraMph / Config.MphPerStud else 0
	-- the Body (2026-11-06): the Roadster V2's own pace on the whole top speed and acceleration, upgrades and engines included; the Aurora pass's +10 MPH stays
	-- exactly that, on top
	local body = type(equipped) == "table" and Config.findCosmetic("Body", equipped.Body) or nil
	local bs = (body and body.stat) or {}
	local topSpeed = (120 + speed * 8 + (es.top or 0)) * (bs.topMul or 1) + bonus
	local accel = (38 + speed * 3 + (es.accel or 0)) * (bs.accelMul or 1)
	return {
		boostLevel = boost,
		speedLevel = speed,
		handlingLevel = handling,
		engine = if engine then engine.id else "Stock",
		topSpeed = topSpeed, -- studs/s on asphalt
		accel = accel, -- studs/s^2
		-- the car's power rating (2026-10-28, the 4 / 5 star police modes unlock at a power: ChaseConfig
		-- Difficulty MinKW): accel x top speed / 10, so the Speed upgrade and the engine raise it:
		-- stock 456, Speed 3 + Race 827, Speed 4 + Hyper 1,032, maxed 1,134 (the Aurora engine 1,204)
		kw = math.floor(accel * topSpeed / 10 + 0.5),
		grip = 1 + handling * 0.08 + (ws.grip or 0) + (bs.grip or 0), -- multiplier on DriveConfig grip and turn rate
		traction = bs.traction or 1, -- x the tyres' friction weight (the Body's; Tune.forCar)
		-- (2026-11-21, user: "devlo x ... boosts faster than other cars, lambo should have weaker boost speed") the Body's BOOST: x on
		-- DriveConfig Boost.Accel and TopSpeedBonus (the car attribute BoostScale; Tune.forCar, Arcade), and the boosted top speed it gives
		boostScale = bs.boost or 1,
		boostTop = topSpeed * (1 + BOOST_BONUS * (bs.boost or 1)),
		-- jet meters (base burn and recharge times are DriveConfig.AChassis.Boost / Fly: 3 s / 6 s
		-- and 4 s / 8 s); the Boost upgrade makes both burns longer and the recharge quicker
		boostSeconds = 3 * (1 + boost * 0.12),
		flySeconds = 4 * (1 + boost * 0.12),
		jetRecharge = 1 - boost * 0.06, -- multiplier on both recharge times
	}
end

function Config.findCosmetic(category: string, id: string?)
	local catalog = Config.Cosmetics[category]
	if catalog then
		for _, item in catalog do
			if item.id == id then
				return item
			end
		end
	end
	return nil
end

-- Engines whose sound plays in the shop and the garage: one rev when its card (an Engine card, an
-- engine product, or the Roadster Aurora set) is clicked (Garage "engineRev"; ItemVisual in the shop,
-- Showroom in the garage). Every engine since 2026-10-31 (user: "just make it play once like reved and
-- then stop. same for first two engines. same for aurora engine too"); from 2026-10-28 (user: "only
-- legendary should play the engine sfx. why does 2x cash play engine?") only Hyper and the Aurora's.
-- Non-engine picks (2x Cash, VIP, paints ...) never sound.
function Config.engineSoundInShop(id: string?): boolean
	return Config.findCosmetic("Engine", id) ~= nil
end

function Config.newProfile()
	local equipped, owned = {}, {}
	for slot in Config.Cosmetics do
		local item = Config.defaultItem(slot)
		-- V5 2026-11-28 (design G1): a slot's item is owned and equipped only when its row is `default = true`. Every car slot has
		-- one (its tables come out as before); the Glider has none, so a new profile owns no glider (defaultItem's first-row
		-- fallback would have handed CLASSIC to everyone). defaultItem itself is unchanged.
		if item and item.default ~= true then
			item = nil
		end
		equipped[slot] = item and item.id
		owned[slot] = if item then { [item.id] = true } else {}
	end
	return {
		-- progression (ProgressConfig): crates owned unopened, daily streak, quests, lifetime
		-- totals per quest metric, career step, Robux receipt ids already granted
		crates = {},
		daily = { last = -1, streak = 0 },
		quests = { day = -1, list = {} },
		life = {},
		career = 1,
		starter = { claimed = {}, prog = {} }, -- starter missions (ProgressConfig.Starter)
		careerProg = 0, -- the current career step's own progress (from 0 when it starts)
		invite = { sent = false, claimed = false }, -- the Invite a friend quest (ProgressConfig.Invite)
		receipts = {},
		cash = 0,
		bestEscape = 0,
		longestChase = 0,
		tutorialDone = false,
		bestChase = 0, -- most earned in one chase (leaderstats "Best Chase")
		chases = 0, -- chases played (each ends caught)
		levels = { Boost = 0, Speed = 0, Handling = 0 },
		equipped = equipped,
		owned = owned,
		settings = {
			camera = "Third", radioStation = 2, radioVolume = 0.5, musicOn = true, -- Late Night, slider in the middle (user 10-24)
			sfxVolume = 1, fov = 70, blur = true, graphics = "High", graphicsPicked = false, blurPicked = false, hints = true, buttonSize = 1,
		},
	}
end

-- Radio (2026-10-21, user: "neon pulse ... this ones Pop, we need Late Night, and Peaceful and
-- Sad"): four stations of the user's ids. Titles from GetProductInfo (tidied); every id was
-- checked to load in Studio (IsLoaded, TimeLength > 0) on 2026-10-21. The radio starts OFF
-- (user: "dont make the car default play music"); the driver turns it on. Default station Late
-- Night (2). A song may carry `volume` (x the radio volume, synced: user "even if i run make it a
-- little louder").
-- RadioVolume = the radio Sound's own volume; the music setting (0..1) scales it through the
-- RoadsterRadio SoundGroup (group volume = the setting). Default 0.5 since 2026-10-24 (user:
-- "maybe we put the radio in the middle"; was 1 = full, "make radio default max volume");
-- saved volumes are kept.
-- Per-song `volume` = loudness leveling (2026-10-24, user: "make sure all song audios are
-- level"; "lost phonk song is so loud", "game over restart is too low"): each song's gated
-- RMS loudness (0.4 s windows, -40 dB absolute + -10 dB relative gate, AudioPlayer:GetWaveformAsync
-- over the whole file) brought to -15.5 dB (the median of the first 34 songs): volume =
-- 10^((-15.5 - song dB) / 20). Keep the target; measure every new song the same way.
-- User trims on top of that (2026-10-24, after listening): Pop, Sad and Peaceful x2 (user: "the max
-- volume they are at now is good to be in the middle" = what the slider's max played is now its
-- middle; "infinite void should not be touched"), Late Night x1.1 ("a tiny bit louder"; "lost phonk
-- should be same exact volume it is now"), the songs the user called low another x1.25 (Even If I
-- Run x1.4). Removed (user): Rose from the Ashes, Afro Mbalax, Friday Evening Glow.
-- Order: the lists below are the catalogue; every player hears each station in their own order,
-- shuffled once per visit (RadioService; a station with keepFirst keeps its first song first).
Config.RadioVolume = 1
Config.Radio = {
	{
		name = "Pop",
		color = Color3.fromRGB(255, 92, 170),
		songs = {
			{ id = 79433762776773, name = "Neon Pulse", volume = 2.28 },
			{ id = 1846368080, name = "Stadium Rave", volume = 1.88 },
			{ id = 110843812349035, name = "Laughing in Neon Lights", volume = 2.20 },
			{ id = 103621106727876, name = "Heaven Is a Better Place", volume = 2.30 },
			{ id = 120631708414872, name = "Flying My Love", volume = 1.24 },
			{ id = 114087754570482, name = "Even If I Run, You Are Me", volume = 3.00 },
			{ id = 101615078413498, name = "Every Goodbye Hurts More", volume = 1.44 },
			-- "Red Alert" (1844469276) removed 2026-10-21: drug reference in the lyrics (user)
			{ id = 1837615887, name = "D.N.A.", volume = 1.50 },
			-- the user's own tracks (2026-10-24, North & Co. Games; named by the user)
			{ id = 114476531848128, name = "Fica Mais Um Pouco", volume = 1.62 },
			{ id = 71807708884433, name = "Stay for a Little While", volume = 1.88 },
			{ id = 74143886283064, name = "Choose a Color", volume = 1.62 },
			{ id = 105990259414741, name = "Come a Little Closer", volume = 1.93 },
			-- 2026-10-28 (named by the user; gated RMS -15.10 dB, x2 like the rest of Pop)
			{ id = 89361377283145, name = "Where The Change", volume = 1.91 },
		},
	},
	{
		name = "Late Night",
		-- the whole station x1.15 on 2026-10-24 (user: "overall make late night radio a little louder")
		color = Color3.fromRGB(150, 110, 255),
		-- song 1 stays first in every player's shuffled order (RadioService), so power on always
		-- starts on it
		keepFirst = true,
		songs = {
			-- the tutorial's song (power on = Late Night, song 1): 1.81 -> 0.2 on 2026-10-25 (user: "turn
			-- the initial tutorial song down a lot like .2"), back to 1.81 the same day (user: "its
			-- literally just game over restart thats quiet ... which is not good since its the first song")
			{ id = 130130829171288, name = "Game Over Restart", volume = 1.81 },
			{ id = 139266399633943, name = "Lost Phonk", volume = 0.44 },
			-- 0.57 -> 0.71 on 2026-11-03 (user: "make phonk slowed a little louder")
			{ id = 108154450229025, name = "Phonk (Slowed)", volume = 0.71 },
			{ id = 102866809292046, name = "Midnight Heat", volume = 1.29 },
			{ id = 134366188285514, name = "Gigachad Phonk", volume = 0.92 },
			{ id = 133872159686728, name = "Football Edit Phonk", volume = 1.63 },
			{ id = 140516901719649, name = "Twinkle Eve", volume = 0.68 },
			{ id = 1844770115, name = "Trance Machine", volume = 0.83 },
		},
	},
	{
		name = "Peaceful",
		color = Color3.fromRGB(110, 220, 170),
		songs = {
			{ id = 76887188225592, name = "Back to the 80's", volume = 1.96 },
			{ id = 79029575185337, name = "Emotional Phonk Brazil", volume = 2.65 },
			{ id = 121013346303842, name = "Electronic Palm Shadows", volume = 1.32 },
			{ id = 82171845607879, name = "Ambient Prestige", volume = 2.04 },
			{ id = 1842960025, name = "Infinite Void", volume = 0.69 },
			{ id = 114849313356210, name = "Whispers Through the Grass", volume = 3.60 }, -- moved from Late Night (user)
		},
	},
	{
		name = "Sad",
		color = Color3.fromRGB(95, 160, 255),
		songs = {
			{ id = 137682737059381, name = "Love Dance", volume = 1.30 },
			{ id = 77828549619458, name = "May I Have This Dance?", volume = 1.76 },
			{ id = 71883991257418, name = "Untitled", volume = 2.44 },
			{ id = 126764160668256, name = "For Real", volume = 2.80 },
			{ id = 128506550152312, name = "Already Yours", volume = 1.54 },
			{ id = 138915385850637, name = "Sad Song", volume = 3.33 },
			{ id = 90647809656755, name = "I Gave You Everything That Hurt", volume = 2.92 },
			{ id = 90503876404930, name = "I Let It End", volume = 2.92 },
			{ id = 84336324384147, name = "I Saw It", volume = 2.30 },
			{ id = 77683023858596, name = "Stay for a Minute", volume = 1.80 }, -- the user's own track (2026-10-24; named by the user)
		},
	},
}

-- On foot (2026-10-20): players walk around as characters and get in and out of their car.
Config.OnFoot = {
	EnterRange = 12, -- character to car centre
	ExitMaxSpeed = 30, -- can't get IN as a passenger (RIDE) faster than this; getting out works at any speed (2026-10-27)
	-- C / the car button (user: "make it so you can spawn in the vehicle when you get too far
	-- from it"): on foot, CallCarFar+ studs from your car, not in a chase / arrest / garage /
	-- menu: the car comes to the road next to you and you are seated (CharacterService onCall;
	-- player attributes CarFar, CallCarReadyAt)
	CallCarCooldown = 15,
	CallCarFar = 120,
	-- SPRINT 2026-11-28 (user: "add shift to sprint on ground", "mobile + ipad ... make it joystick based"; Controllers/SprintController):
	-- on foot, Shift held (keyboard) or the move stick held at its edge (touch, gamepad: Stick of its reach for StickHold s, until it
	-- is back under StickOff) runs at Speed studs/s (the walk is StarterPlayer.CharacterWalkSpeed, 16). Never inside a bank or a store
	-- (within PlaceWithin studs of one, in its Bounds), with its goods, arrested, in a dive or a talk. Rate = s between its looks.
	-- CharacterService.placeBeside reads Speed (how far a character can have gone by itself since it was placed).
	Sprint = { Speed = 24, Rate = 0.1, PlaceWithin = 160, Stick = 0.9, StickOff = 0.7, StickHold = 0.45 },
}

Config.Sounds = {
	Engine = "rbxassetid://91466488581733", -- soft flat-six loop, pitched with speed
	Horn = "rbxassetid://124134291878251",
	-- AI police siren while chasing (PoliceCar): Pro Sound Effects "Siren Composite 1 (SFX)",
	-- the licensed Creator Store library (verified partner, free), a wailing loop
	Siren = "rbxassetid://9112871822",
}

return Config
