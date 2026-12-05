--!strict
-- AdminAbuse/EventConfig: THE MONEY RUN (2026-11-13), every number of it. What happens on every server after Admin Abuse's drop film:
-- players flee the police while collecting money bags, with one bar for the whole game and their own survival timer.
-- User: "i actually am not a big fan of the money bag drop, it can be part of it ... But we have a bar fill like the last one. So the
-- players need to collect bags to get more items while fleeing the cops . Instead of making it x amount of time, its x amount of time
-- and they need to get bags. Police difficulty should increase the same, but obviously dont make the timer itself like freeze if a
-- player gets caught under 1 min still make it so they cant get caught but keep the timer running", then "make it shared so the amount
-- collected counts for everyone in every server. So have shared rewards and an exclusive admin abuse wing at the end. and individual
-- rewards if players last longer times without being caught ... players that join should get the animation if they havent. Players
-- that rejoin should not get the animation twice. And timer should be same overall for all players, and then individual timers should
-- be separatte. If a player gets caught they pay a fine and keep going in another police chase right away without the cinematic
-- playing again of course."
--
-- THE RULES (server: Lib/AdminEvent; the count across servers: Lib/EventTally; the bags: Lib/AdminDrop's supply; rules as plain
-- functions: Shared/AdminAbuse/EventRules; the bar: UI/AdminEventBar; the client: Controllers/AdminAbuseController):
--   * ONE CLOCK: the event lasts Total s from one start time on every server (server time), whenever a server or a player joins.
--   * WHO: every player in the world (driving or on foot) who is not in the tutorial, once their film is over; not while they are in a
--     race lobby or race, the garage or the menu.
--   * THE POLICE: a chase of the event's whenever they have none, the last event's cops (Config.Run.Stages / Bar / Teleports / Box /
--     Power / WeakUnits) by their OWN go time: a stage harder every StageEvery s, the first stage the gentle opening (nobody is
--     caught). The own timer is real seconds since the go began: it never stops.
--   * CAUGHT: the fine of the game's own mode that stage is taken from, no chase pot (bags are the money); the timer back to 0:00 and
--     a new chase Restart s later. No film again.
--   * OWN REWARDS: Own.Marks, each paid once per event the first time any of their goes reaches it.
--   * BAGS: one every Bags.Every s per player in the event on a server; a bag pays the taker a random amount by its kind and adds 1
--     to the count of the whole game.
--   * THE SHARED BAR: Shared.Marks at their share of goal(), each paid once to everyone in the event when it is reached and to anyone
--     who comes into it later.
--   * THE FILM FOR JOINERS (Film): a player who comes into the world while the event is on and has not seen its film gets it once.
-- Saved: profile.adminEvent = { id, from, film, own, shared, bags, cash, best } (Lib/AdminEvent; another id = a fresh record).

local EventConfig = {}

EventConfig.Title = "MONEY RUN"
-- the words on top of its bar, as the last event's said RUN FROM THE CIA (user, 2026-11-14: "like in the first run from cia make it
-- say COLLECT THE MONEYBAGS")
EventConfig.BarTitle = "COLLECT THE MONEYBAGS"
-- s the event lasts (user: "make the Clock icon and Event ends In: [time] make it 30 minutes", then 2026-11-14 after playing it:
-- "make it 20m", then 2026-11-21 after playing it: "collect the moneybags needs to be 5 minutes not 20"); the panel's STOP ends it
-- sooner. Everything timed for the 20 minutes was moved with it on 2026-11-21: the own ladder (Own), the catch-up (CatchUp), the
-- film for joiners (Film.MinLeft)
EventConfig.Total = 5 * 60
-- The world is night for a player while they are in the event (user, 2026-11-14: "make it at night"), exactly as in the last event's
-- run: Controllers/AdminAbuseController puts the DayNightConfig override "AdminRun" on (the game's own night) once their film is over
-- and drops it when the event ends or they are out of it: their own time of day again. The film itself keeps its own light.
EventConfig.Night = true
-- The chase's music (user, 2026-11-14: "add music to the chase"), as the last event's run (Shared/AdminAbuse/RunMusic; the same
-- fields as Config.Run.Music): sound = a Config.CineSounds row (the score, a 30 s loop), volume, fadeIn / fadeOut s, radio = how
-- loud the car radios stay under it (0 = silent). The same track and levels as the run's: nobody has asked for others. It plays
-- while a go of theirs is on, fades out at a catch (the busted screen), when they are out of the event or the world, and never
-- plays during a film. nil = no music.
EventConfig.Music = { sound = "score", volume = 0.5, fadeIn = 1.5, fadeOut = 2, radio = 0 }
-- The same song in the film before it (user, 2026-11-14: "for the animation when in car add a song that plays before chase and during
-- chase -> we hae one thats good in actual chase but make it in animation too"): from the film's first shot in the viewer's car
-- (`from`, a shot id of the film named `film`) it comes in under the film's own sound at `volume`, plays on through the crash and the
-- film's end, and when the chase's first go begins it is still playing: the level only eases up to Music.volume (RunMusic), the song
-- never starts again. `bridge` = s after the film's end it waits for that go before it fades out. nil = no music in the film.
EventConfig.FilmMusic = { film = "drop", from = "fly", sound = "score", volume = 0.3, fadeIn = 1.2, fadeOut = 2, radio = 0, bridge = 14 }
-- After their first catch in an event a player pays no more fines in it (user, 2026-11-14: "after getting caught once make the fine
-- $0"): the first catch takes the stage's fine as before, every later one $0. false = every catch is fined.
EventConfig.FineOnce = true
EventConfig.Tick = 0.25 -- s between the server's looks at each player (the last event's: Config.Run.Tick)
-- s of a go per stage of the police (Config.Run.Stages rows 1..10 = stages 0..9: 0:00, 0:24 .. 3:36). 24 since 2026-11-21, with
-- the own ladder (below) cut from 5:00 to 4:00 so its last mark can be reached in the 5:00 event: still a stage a mark, so the same
-- ten stages are met on the way to the paint (the coordinator's). 30 from 2026-11-20 (the ladder cut from 10:00 to 5:00, the same
-- rule, after the user's for the last event's cut from 30 to 10 minutes: "still keep the same hardness"), 60 until then. The gentle
-- opening is stage 0, so nobody is caught in a go's first 0:24 (Config.Run.Opening's first part, its cops held 150 back, runs to
-- 0:30 and so is cut at 0:24 now; its second part, to 1:00, has not been reached since 11-20).
EventConfig.StageEvery = 24
-- s from a catch to the next chase (the game's own wait is ChaseConfig.Chase.Restart, 15; the cuffs come off Chase.ReleaseDelay,
-- 3.4, after the catch, and no chase starts before that). User: "keep going in another police chase right away"
EventConfig.Restart = 4
-- leaving the game mid-chase: the game takes a chase's fine then ("quitting must never beat being caught"). Not in the event (my
-- choice): the user's words are "If a player gets caught they pay a fine", the event chases everyone without their asking, and a
-- server closing would fine every player on it. true = the game's own rule
EventConfig.LeaveFine = false
EventConfig.FineScale = 1 -- x the mode's own fine (ChaseConfig Difficulty.<mode>.Fine: NORMAL 125, HARD 1,000, EXTREME 2,500, INSANE 10,000)
-- the client's word "I'm in the world and free": said on every change and again every ReadyEvery s; ReadyStale s without one counts
-- as not in the world
EventConfig.ReadyEvery = 4
EventConfig.ReadyStale = 12
-- s after the end a server still reads the count: the last pick-ups of every server land (Count.Flush) and are counted
-- (Count.Fresh, Count.Read) in that time, and a shared mark they reach is still paid to the players who were in the event at its end
EventConfig.Settle = 30
-- The own timer counts real seconds, parked or not (user: "keep the timer running"). The game already sends the cops after a car
-- PARKED on a stunt piece; one that keeps moving on one (round a bowl) isn't pulled over. on = true: the own timer waits while they
-- have been on a stunt piece for more than `grace` s in a row (the last event's bar did not count there at all). Off: never waits
EventConfig.StuntPause = { on = false, grace = 5 }

---------------------------------------------------------------------------------------------
-- OWN REWARDS: marks on a player's own timer (s of one go), the last event's ladder. Never a Premium crate.
-- In all: $56,000, 2 Street crates, 2 Pro crates, the exclusive paint.
-- 4:00 since 2026-11-21, the coordinator's: the event itself became 5:00 (user: "collect the moneybags needs to be 5 minutes not 20"),
-- and a ladder ending at 5:00 could not be finished in it (a go starts after the film and the first chase's start, and every catch
-- starts it again): the same ten rewards, one every 24 s (0:24 .. 4:00), a police stage with each (StageEvery). Until then 5:00, one
-- every 30 s, from 2026-11-20 (user: "make it 5 minutes not 10"; asked which timer, they chose "Each player's own survival ladder in
-- the Money Run goes from 10:00 to 5:00 (same ten rewards, one every 30 seconds)"); 1:00 .. 10:00 before that.
---------------------------------------------------------------------------------------------
EventConfig.Own = {
	Total = 4 * 60, -- the last mark
	Marks = {
		{ at = 24, cash = 1000 },
		{ at = 48, cash = 2500 },
		{ at = 72, crate = "Street" },
		{ at = 96, cash = 7500 },
		{ at = 120, crate = "Street" },
		{ at = 144, cash = 15000 },
		{ at = 168, crate = "Pro" },
		{ at = 192, cash = 30000 },
		{ at = 216, crate = "Pro" },
		{ at = 240, paint = true },
	},
}
-- The exclusive prizes: three kinds, a mark's paint, wing or boost (isPrize, at the end); which ladder ends in which is set by the
-- marks. Since 2026-11-20 (user: "for the final reward make a skin for the client one thats green and then a boost thats green for
-- the group one") a player's own ladder ends in the paint Admin Green and the shared bar in the BOOST Admin Green. Until then (user:
-- "an exclusive admin abuse wing at the end", "A new exclusive paint") they ended in the paint "AdminGold" and the wing "AdminWing":
-- those two are no longer given, their rows stay, so everyone who earned one keeps it. Granted as profile.owned[<Slot>][<Id>] =
-- true, as the last event's paint. The cosmetics themselves (the Shared/Config Cosmetics rows, the car's look, the garage cards)
-- are another module's (Shared/EventCosmetics): where a row or its art isn't there the ids are still kept in the profile
-- (DataService keeps owned ids this build doesn't know) and the pictures of them here come from Icons below (paintLayers /
-- wingPicture / boostImage, at the end).
-- ADMIN RED 2026-11-28, A NEW EDITION (user: "for the group reward admin abuse item -> just give me a different color trail for it a
-- special one like the admin trail but a red color ... since no 2 admin abuse events can give the same items"): a player's own
-- ladder ends in the paint ADMIN PURPLE (the same paint as RUN FROM THE CIA's, as Admin Green was both events' since 2026-11-21:
-- "this goes for both admin abuse"), the shared bar in the TRAIL ADMIN RED (a fourth prize kind, `trail`). Admin Green's paint and
-- BOOST are no longer given by any event: their rows, art and ids stay, so everyone who earned them keeps them (the boost kind and
-- BoostSlot / BoostId stay too: a mark with `boost = true` would still work).
EventConfig.PaintSlot = "Paint"
EventConfig.PaintId = "AdminPurple" -- ADMIN RED 2026-11-28 ("AdminGreen" 2026-11-20 .. 11-28)
EventConfig.PaintColor = Color3.fromRGB(78, 8, 128) -- the paint in its bucket on the results card where the build has no Cosmetics row for it (that row's violet; Admin Green's 6, 58, 26 until 2026-11-28)
EventConfig.WingSlot = "Wing"
EventConfig.WingId = "AdminWing"
EventConfig.BoostSlot = "BoostColor"
EventConfig.BoostId = "AdminGreen"
-- ADMIN RED 2026-11-28: the trail prize (Shared/Config Cosmetics.Trail row AdminRed); TrailColor = its ribbons in the stand-in picture
-- where the build has no row for it (that row's red)
EventConfig.TrailSlot = "Trail"
EventConfig.TrailId = "AdminRed"
EventConfig.TrailColor = Color3.fromRGB(255, 48, 40)
EventConfig.PrizeLabel = "EXCLUSIVE" -- under each, as the last event's paint

---------------------------------------------------------------------------------------------
-- MONEY BAGS in the event (Lib/AdminDrop's supply; the look, the fall and the pick-up check are the MONEY DROP's: DropConfig).
-- One bag every `Every` s for each player in the event on a server (so the rate grows with the players), at most `MaxLive` lying
-- on a server, a bag gone `Life` s after it fell. A bag is the first taker's. It pays its own amount: no cash pass, VIP or CASH x.
-- Kinds: share of the bags, cash from..to in whole `step`s (the kind's size and colour: DropConfig.Kinds by id).
-- Mean bag: 0.60 x 42.5 + 0.27 x 120 + 0.10 x 375 + 0.03 x 1,750 = $147.90.
-- 2026-11-14 (user, after playing it: "make it so theres more moneybags that spawni n world"): twice the supply, Every 5 -> 2.5 s
-- and MaxLive 200 -> 400; a bag still lies 45 s, so up to 18 lie for each player (it was 9) and 120 fall for each in the 5:00 event
-- (480 in the 20 minutes until 2026-11-21; the supply unchanged since).
---------------------------------------------------------------------------------------------
EventConfig.Bags = {
	Every = 2.5,
	MaxLive = 400,
	Life = 45,
	PerStep = 6, -- at most this many fall in one look (0.2 s)
	-- tries for a bag's spot near players (each the next player's in turn, each looking further out: DropConfig.Widen) before it
	-- lands anywhere on the roads. A drop's own is 6; at this density that left a bag in 30 scattered over the map when eight
	-- parked players' roads were filling, so the supply tries more
	NearTries = 14,
	Kinds = {
		{ id = "small", share = 0.60, cash = { 25, 60 }, step = 5 },
		{ id = "mid", share = 0.27, cash = { 80, 160 }, step = 5 },
		{ id = "big", share = 0.10, cash = { 250, 500 }, step = 10 },
		{ id = "jackpot", share = 0.03, cash = { 1000, 2500 }, step = 50 },
	},
}

---------------------------------------------------------------------------------------------
-- THE SHARED BAR: every bag picked up on any server. goal() = Goal.Bags.
-- User, 2026-11-14 after playing it: "For the money bags make it so its exactly a 1M goal". (Until then it was a formula, from
-- "3/4th how much i collect in 30 minutes and then make it for 7k players": floor(0.75 x 240 x 7,000) = 1,260,000, 240 being an
-- estimate of one good player's 30 minutes.) 200,000 since 2026-11-21 (user, after playing: "for the 1m moneybags make it so its
-- actually 200k moneybags", with the event cut to 5:00): at 2.5 s a bag 120 fall for each player in the 5 minutes; with two thirds
-- of them picked up (80 each) the 200,000 take 2,500 players' whole events: 7,000 players reach it about 1:47 in, 20,000 about
-- 0:38. (The million in the 20 minutes: 480 a player, 3,125 players' events, 7,000 players about 9 minutes in.)
-- Marks (user, 2026-11-14: "add more rewards throughout chase"): ten, one at every tenth of the goal; at = share of the goal. Never a
-- Premium crate. In all: $67,500, 2 Street crates, 2 Pro crates, the exclusive TRAIL Admin Red (ADMIN RED 2026-11-28; the BOOST 11-20 .. 11-28, the wing before). (Five until
-- 2026-11-14: $5,000 at 10 %, a Street crate at 25 %, $20,000 at 45 %, a Pro crate at 70 %, the wing.)
---------------------------------------------------------------------------------------------
-- (2026-11-14, user, after the first live event: "make it 100k not 1m too"; 1,000,000 before. The marks are shares of it: one every 10,000)
-- (later the same day: "make moneybag chase 1m not 100" / "100k": my reading = 1M again, not the 100K of a few hours before)
-- (2026-11-21, user: "for the 1m moneybags make it so its actually 200k moneybags": 200,000, the marks one every 20,000; the bar
-- reads "/ 200K")
EventConfig.Goal = { Bags = 200000 }
EventConfig.Shared = {
	Marks = {
		{ at = 0.10, cash = 2500 },
		{ at = 0.20, crate = "Street" },
		{ at = 0.30, cash = 5000 },
		{ at = 0.40, crate = "Street" },
		{ at = 0.50, cash = 10000 },
		{ at = 0.60, crate = "Pro" },
		{ at = 0.70, cash = 20000 },
		{ at = 0.80, crate = "Pro" },
		{ at = 0.90, cash = 30000 },
		{ at = 1.00, trail = true }, -- ADMIN RED 2026-11-28: the Admin Red trail (the BOOST Admin Green 2026-11-20 .. 11-28: `boost = true`)
	},
}

---------------------------------------------------------------------------------------------
-- THE EVENT'S COLOURS (user, 2026-11-14: "make it orange yellow themed"): its bar (UI/AdminEventBar) and its results screen
-- (UI/AdminRunResults) in the money bags' gold and a warm orange, this one table to tune. The last event's bar keeps its reds.
-- The UI rules: a fill runs from Orange to Yellow on a white background; an outline is a darker shade of the fill it goes round
-- (ambers and browns, never black or grey); a darker lip under a fill gives it depth; words are light with a dark brown edge over
-- the world and on the dark track, and dark brown where they sit on a gold fill (the results' OK), so they read at both ends of it.
---------------------------------------------------------------------------------------------
EventConfig.Theme = {
	Yellow = Color3.fromRGB(255, 198, 44), -- the bags' gold (DropConfig.Gold): the light end of a fill, a reached mark, the numbers
	Orange = Color3.fromRGB(255, 140, 30), -- the deep end of a fill
	Edge = Color3.fromRGB(96, 44, 4), -- round the gold and orange fills and the gold words: a dark amber
	Lip = Color3.fromRGB(64, 30, 4), -- the lip under a fill
	Track = Color3.fromRGB(48, 29, 12), -- the bar's empty track, a mark's circle not reached yet: a dark brown
	TrackEdge = Color3.fromRGB(22, 13, 5), -- round those
	Text = Color3.fromRGB(255, 240, 206), -- words over the world and on the track: a warm white
	TextEdge = Color3.fromRGB(62, 31, 6), -- round those words, and the words on a gold fill: a dark brown
	Dim = Color3.fromRGB(196, 164, 122), -- what isn't reached yet
	Ring = Color3.fromRGB(255, 226, 150), -- the ring of a mark not reached yet: a pale gold
	Panel = Color3.fromRGB(56, 33, 13), -- the results panel
	PanelEdge = Color3.fromRGB(26, 15, 5), -- round it
	-- the results' cards: each plate's fill, its glow (the burst behind it) and its words' colour (4.5 : 1 or more against the fill:
	-- light on the deep plates, dark brown on the prizes' bright gold); a card's outline is a darker shade of its fill
	Cards = {
		cash = { fill = Color3.fromRGB(150, 96, 12), glow = Color3.fromRGB(255, 214, 90), text = Color3.fromRGB(255, 240, 206) },
		Street = { fill = Color3.fromRGB(140, 70, 22), glow = Color3.fromRGB(255, 190, 110), text = Color3.fromRGB(255, 240, 206) },
		Pro = { fill = Color3.fromRGB(176, 74, 14), glow = Color3.fromRGB(255, 170, 80), text = Color3.fromRGB(255, 240, 206) },
		prize = { fill = Color3.fromRGB(214, 150, 20), glow = Color3.fromRGB(255, 232, 150), text = Color3.fromRGB(62, 31, 6), plain = true },
		none = { fill = Color3.fromRGB(70, 48, 28), glow = Color3.fromRGB(150, 122, 90), text = Color3.fromRGB(196, 164, 122) },
	},
}

---------------------------------------------------------------------------------------------
-- THE COUNT ACROSS SERVERS (Lib/EventTally): two MemoryStore hash maps per event, never one hot key.
--   * <Map>_<id>_S: `Shards` counter keys. Each server adds its own pick-ups to ONE shard (by its JobId) every `Flush` s (+ up to
--     `Jitter`), only when it has some, and once more as the event ends or the server closes. A shard holds each of its servers'
--     own running count (so a write repeated after a lost answer, or a callback run twice, never counts twice) and their sum.
--   * <Map>_<id>_T: `Totals` keys holding the game's total. Each server reads ONE of them (by its JobId) every `Read` s (+ jitter):
--     one request unit. When the total it reads is older than `Fresh` s, that server takes the key's claim (`Claim` s) and counts
--     the shards itself (one ListItemsAsync of up to `Page` items, `Pages` pages at most) and writes the total back: one server per
--     key does that every Fresh s, whatever the number of servers.
--   * A failed write keeps what it had to add; failed reads and writes wait Backoff s (2, 4, then 8).
-- Roblox's limits (create.roblox.com/docs/cloud-services/memory-stores, read 2026-11-13): 1,000 + 120 x players request units a
-- minute for the game; about 30,000 a minute per partition, 5,000 writes and 15,000 reads a minute per key; UpdateAsync 2+ units,
-- ListItemsAsync = partitions scanned + items returned, the rest 1.
-- At 2,000 servers: 24,000 units of shard writes (375 per key), 12,000 of total reads (1,500 per key), about 11,000 for the 96
-- counts: about 47,000 units a minute, 2 % of the 2,401,000 the game has at 20,000 players. (Every server listing the 64 shards
-- itself every 10 s would be 1,200,000: half the game's quota and past the partitions' limit.)
-- Studio and place 0 never touch MemoryStore: a table stands in, the same code path.
---------------------------------------------------------------------------------------------
EventConfig.Count = {
	Map = "TRC_MR",
	-- (2026-11-14: 64 / 8 before. The count now reads every shard by its own key, so a count costs Shards + 2 request units; with
	-- 4 total keys counted every Fresh s that is at most 4 x 12 x 10 = 480 units a minute for the whole game, whatever the number
	-- of servers, + 12 a minute a server for its own write and read. The game's allowance is 1,000 + 100 a player a minute.)
	Shards = 8,
	Totals = 4,
	Flush = 10,
	Read = 10,
	Jitter = 2,
	Fresh = 5,
	Claim = 4,
	Backoff = { 2, 4, 8 },
	Ttl = 3 * 3600, -- s a key lives after its last write (longer than the event): the maps empty themselves
	Page = 200,
	Pages = 8,
	CloseTries = 3, -- tries for the last write as the event ends / the server closes
}

---------------------------------------------------------------------------------------------
-- THE CATCH-UP (2026-11-14, user: "make it so after 20 minutes, the bar fills entirely. so let it have a detection every 5 minutes.
-- If lets say by 5 minutes, its not at 20%, slowly and consistently fill it ... while also adding the amount whatever players are
-- collecting. If by 10 minutes its not 50%, do the same. and then for 100% detect by 18 minutes, if not filled by then with the
-- adjustments fill it to 100 over the last 2 minutes. There typically shouldnt be a need for this ... in case we overshot").
-- Steps: at `at` s of the event the game's count should be `share` of the goal. If it is short, the gap is added to the count
-- little by little over `Over` s (the last step: over what is left of the event), on top of what players keep picking up; the
-- shared marks it reaches are paid as any other. The 15:00 row is mine ("every 5 minutes"; the user named 5:00, 10:00 and 18:00).
-- ONE decision for the whole game (Lib/EventTally): the server that has just counted every shard for a total key writes the gap
-- and its two times into one key, first writer wins; every server reads it with the total it already reads, and adds the same
-- share of it at the same server time. `Lead`: s between the decision and the fill's start, so every server knows of it before
-- it begins (a total is read every Count.Read s). `EndPad`: the last fill is whole this long before the event ends. `Late`: a
-- server that still hasn't heard of a step this long after it was due (its total key's counts kept failing) reads that one key
-- itself, and decides the step from the count it knows if nobody has. `Margin`: the last step aims this share of the goal past
-- it: a server's own read of the count runs up to 20 s behind, and its bar must be full at the end all the same.
-- 2026-11-21, the event cut to 5:00 (user: "collect the moneybags needs to be 5 minutes not 20"): the coordinator's numbers, the
-- user's rule scaled to a quarter and kept from overlapping: steps at 1:15 (20 %), 2:30 (50 %), 3:30 (75 %), 4:15 (100 %, filled
-- over what is left), each fill `Over` 30 s from `Lead` 12 s after its decision (a total is read every Count.Read 10 s + up to
-- Jitter 2), so 1:27-1:57, 2:42-3:12, 3:42-4:12, 4:27-4:55; `Late` 15. Until then (the 20 minutes): 5:00, 10:00, 15:00, 18:00,
-- Over 120, Lead 20, Late 30.
---------------------------------------------------------------------------------------------
EventConfig.CatchUp = {
	Steps = {
		{ at = 75, share = 0.2 },
		{ at = 150, share = 0.5 },
		{ at = 210, share = 0.75 },
		{ at = 255, share = 1 },
	},
	Over = 30,
	Lead = 12,
	EndPad = 5,
	Late = 15,
	Margin = 0.02,
}

---------------------------------------------------------------------------------------------
-- THE FILM (Shared/AdminAbuse/CineFilms `Name`): the panel's PLAY shows it on every server; a player who comes into the world later
-- while the event is on, and has not seen THIS event's film, gets it once (the server's order: player attribute EventCine), then
-- the event. Saved in the profile as their film starts, so it never plays twice, on any server.
--   Grace: s past the film's real length the server holds a player whose client never says it's done (= Config.Cine.Grace)
--   MinLeft: no film for a joiner when less than the film + this is left of the event
--   Tries / Retry: a client that sits its film out (it left the world as it was ordered) is asked again at most Tries times, Retry s apart
---------------------------------------------------------------------------------------------
-- (MinLeft 120 until 2026-11-21; 45 since, the coordinator's, for the 5:00 event: the drop film runs 25.3 s (DropFilm.Length, Rate 1),
-- so a joiner gets it while 1:10 or more is left)
EventConfig.Film = { Name = "drop", Grace = 35, MinLeft = 45, Tries = 2, Retry = 5 }

---------------------------------------------------------------------------------------------
-- Pictures (UI/AdminEventBar, UI/AdminRunResults). "" = none uploaded: the stand-in named beside it. New art is made with the image
-- tool, never drawn in code.
---------------------------------------------------------------------------------------------
EventConfig.Icons = {
	clock = "", -- the game has no clock art: ShopIcons' drawn clock (the QUESTS panel's PLAY time) stands in
	-- the bar's count (user, 2026-11-14: "for the money bags, use a moneybag icon instead of cash for the top"): NC_TRC_Icon_MoneyBag,
	-- uploaded 2026-11-14 to North & Co. Games (512 x 512, Astra art, outline 0.026 of its width; assets\event\money_run\money_bag_512.png).
	-- "" = the cash icon (ProgressConfig.Icons.cash) stands in
	bag = "rbxassetid://126867525645262",
	-- the prizes' own reward art (one picture each, "rbxassetid://..."), once the cosmetics have it; "" = the stand-ins below
	wingArt = "",
	paintArt = "",
	boostArt = "",
	wing = "rbxassetid://109741466404628", -- stand-in: the garage's WING tab icon (MenuKit.TabIcons.wing)
	-- stand-in: the shop's paint bucket (MenuKit.Bucket), the can and its paint layer tinted PaintColor
	paintCan = "rbxassetid://122253967811150",
	paintLayer = "rbxassetid://121741065889829",
	boost = "rbxassetid://96538154987005", -- stand-in: the shop's JETS icon (ProgressConfig.Icons.flame), a jet nozzle with a blue flame
	-- ADMIN RED 2026-11-28: the trail's reward art ("rbxassetid://..."), once it has some; "" = its picture from Shared/EventCosmetics by
	-- TrailIconKey, else the stand-in: the shop's own TRAIL card art (UI/CardArt.Ids trail_base / trail_fx / trail_top: the car's tail
	-- and two ribbons, the ribbons tinted the trail's red, the white cores on top)
	trailArt = "",
	trailBase = "rbxassetid://72775359745098",
	trailFx = "rbxassetid://90096093698152",
	trailTop = "rbxassetid://88088256506914",
}

---------------------------------------------------------------------------------------------
-- The prizes as pictures, for the bar and the results card (clients). 2026-11-13: the cosmetics came with their own
-- (Shared/EventCosmetics: the paint's bucket art by id once it is uploaded, the wing in 3D; 2026-11-20 the boost's art by id), so
-- they are asked first; every way falls back to the stand-ins above, so a build without those modules or rows still draws each.
---------------------------------------------------------------------------------------------
-- the paint's bucket art in Shared/EventCosmetics.Images (0 there = not uploaded). Since 2026-11-21 EventCosmetics.paintPrize finds it
-- (and the paint's own picture) by PaintId; this key is read only where a build's EventCosmetics has no paintPrize
EventConfig.PaintBucketKey = "AdminPurpleBucket" -- ADMIN RED 2026-11-28 ("AdminGreenBucket" until then)

-- A module beside Shared/AdminAbuse (Shared/Config, Shared/EventCosmetics): nil where it isn't there or doesn't load.
local function sharedModule(name: string): any
	local ok, mod = pcall(function(): any
		local m = (script :: any).Parent.Parent:FindFirstChild(name)
		return if m then (require :: any)(m) else nil
	end)
	return if ok then mod else nil
end

-- An image of Shared/EventCosmetics.Images by its key ("rbxassetid://..."), or "" while it isn't uploaded or this build has no
-- such module.
local function cosmeticImage(key: string): string
	local EC = sharedModule("EventCosmetics")
	if type(EC) == "table" and type(EC.image) == "function" then
		local ok, id = pcall(EC.image, key)
		if ok and type(id) == "string" then
			return id
		end
	end
	return ""
end

-- The paint as a prize's picture, bottom to top, as { image, tint? } rows. Icons.paintArt, if set, is the whole picture. Else the
-- cosmetics' own (Shared/EventCosmetics.paintPrize, 2026-11-21: the ONE helper RUN FROM THE CIA's bar and results use too): the
-- paint's own whole picture once that is uploaded (EventCosmetics.Images.AdminPurplePaintIcon since ADMIN RED 2026-11-28), else the can with its bucket layer,
-- untinted. Until that is uploaded too (or where this build has no such helper: its bucket by PaintBucketKey), the can and the shop's
-- plain layer in the paint's own colour (its Shared/Config Cosmetics row, as the shop's card; PaintColor where this build has no row).
function EventConfig.paintLayers(): { any }
	local I = EventConfig.Icons
	if I.paintArt ~= "" then
		return { { I.paintArt } }
	end
	local EC = sharedModule("EventCosmetics")
	if type(EC) == "table" and type(EC.paintPrize) == "function" then
		local ok, rows = pcall(EC.paintPrize, EventConfig.PaintId)
		if ok and type(rows) == "table" and #rows > 0 then
			return rows
		end
	else
		local art = cosmeticImage(EventConfig.PaintBucketKey)
		if art ~= "" then
			return { { I.paintCan }, { art } }
		end
	end
	local color = EventConfig.PaintColor
	local GC = sharedModule("Config")
	if type(GC) == "table" and type(GC.findCosmetic) == "function" then
		local ok, row = pcall(GC.findCosmetic, EventConfig.PaintSlot, EventConfig.PaintId)
		local c = if ok and type(row) == "table" then row.color else nil
		if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number" then
			color = Color3.fromRGB(c[1], c[2], c[3])
		end
	end
	return { { I.paintCan }, { I.paintLayer, color } }
end

EventConfig.WingIconKey = "AdminWingIcon" -- the wing's own picture in Shared/EventCosmetics.Images (0 there = not uploaded)

-- The wing's own picture as a prize ("rbxassetid://..."), drawn as a plain image, or "" while it has none (2026-11-14, user: "add an
-- icon for the end thats astra generated"): the cosmetics' art of it once that is uploaded, else Icons.wingArt.
function EventConfig.wingImage(): string
	local art = cosmeticImage(EventConfig.WingIconKey)
	return if art ~= "" then art else EventConfig.Icons.wingArt
end

-- The wing as a picture inside `parent` while it has no image of its own (wingImage() == ""): the real wing in 3D (UI/ItemPreview's
-- "WingOnly", which the cosmetics made for this: a ViewportFrame that fills parent; the answer's .viewport), or nil where this
-- build can't make it (it has an image, no such module, no Wing row for WingId, an error): the caller draws an image then (its own,
-- else the stand-in Icons.wing). ui: the client's UI folder.
function EventConfig.wingPicture(parent: Instance, ui: Instance?): any
	if EventConfig.wingImage() ~= "" or ui == nil then
		return nil
	end
	local ok, p = pcall(function(): any
		local m = (ui :: any):FindFirstChild("ItemPreview")
		return if m then (require :: any)(m).attach(parent, "WingOnly", { WingFinish = EventConfig.WingId }) else nil
	end)
	return if ok and type(p) == "table" and p.viewport ~= nil then p else nil
end

EventConfig.BoostIconKey = "AdminGreenBoostIcon" -- the boost's own picture in Shared/EventCosmetics.Images (0 there = not uploaded)

-- The boost's picture as a prize ("rbxassetid://..."), always a plain image (2026-11-20): the cosmetics' art of it once that is
-- uploaded, else Icons.boostArt, else the stand-in Icons.boost.
function EventConfig.boostImage(): string
	local art = cosmeticImage(EventConfig.BoostIconKey)
	if art ~= "" then
		return art
	end
	local I = EventConfig.Icons
	return if I.boostArt ~= "" then I.boostArt else I.boost
end

EventConfig.TrailIconKey = "AdminRedTrailIcon" -- ADMIN RED 2026-11-28: the trail's own picture in Shared/EventCosmetics.Images (0 there = not uploaded)

-- ADMIN RED 2026-11-28: the trail as a prize's picture, bottom to top as { image, tint? } rows (as paintLayers): its own whole picture
-- (Icons.trailArt, else the cosmetics' art by TrailIconKey once uploaded); else the stand-in: the shop's TRAIL card art, its ribbons
-- in the trail's own colour (its Shared/Config Cosmetics row; TrailColor where this build has no row).
function EventConfig.trailLayers(): { any }
	local I = EventConfig.Icons
	if I.trailArt ~= "" then
		return { { I.trailArt } }
	end
	local art = cosmeticImage(EventConfig.TrailIconKey)
	if art ~= "" then
		return { { art } }
	end
	local color = EventConfig.TrailColor
	local GC = sharedModule("Config")
	if type(GC) == "table" and type(GC.findCosmetic) == "function" then
		local ok, row = pcall(GC.findCosmetic, EventConfig.TrailSlot, EventConfig.TrailId)
		local c = if ok and type(row) == "table" then row.color else nil
		if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number" then
			color = Color3.fromRGB(c[1], c[2], c[3])
		end
	end
	return { { I.trailBase }, { I.trailFx, color }, { I.trailTop } }
end

-- A mark that gives one of the exclusive prizes (its paint, wing, boost or trail), not cash or a crate.
function EventConfig.isPrize(mark: any): boolean
	return mark.paint == true or mark.wing == true or mark.boost == true or mark.trail == true -- (trail: ADMIN RED 2026-11-28)
end

-- The whole game's goal, in bags.
function EventConfig.goal(): number
	return math.max(1, math.floor(tonumber(EventConfig.Goal.Bags) or 1))
end

-- A count in short: 950, 12.3K, 312.4K, 1.26M (cut, never rounded up: the bar never shows more than there is). fixed = true keeps
-- the decimals of a round number (312.0K, 1.20M), so a count that is running doesn't change its width.
function EventConfig.short(n: number, fixed: boolean?): string
	n = math.max(0, math.floor(n))
	if n >= 1000000 then
		local s = string.format("%.2f", math.floor(n / 10000) / 100)
		if not fixed then
			s = (string.gsub(s, "0+$", ""))
			s = (string.gsub(s, "%.$", ""))
		end
		return s .. "M"
	elseif n >= 1000 then
		local s = string.format("%.1f", math.floor(n / 100) / 10)
		if not fixed then
			s = (string.gsub(s, "%.0$", ""))
		end
		return s .. "K"
	end
	return tostring(n)
end

-- "29:59", "2:41"
function EventConfig.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

return EventConfig
