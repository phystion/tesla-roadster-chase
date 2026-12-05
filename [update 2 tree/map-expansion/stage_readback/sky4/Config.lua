--!strict
-- Missions.Config (heist copy, MISSION agent): the people of EMBER BAY, their missions and every line they say.
-- Data only (numbers that drive the rules live in Missions.Rules). Read by MissionService (server), MissionController /
-- MissionHud (client) and TALK's TalkController / NpcController (Convos, People). Contract: heist/DESIGN.md.
--
-- THE STORY (user, 2026-11-06: "make the story line around stealing - stealing the Tesla Roadster from the showroom
-- running from cops/The Boss. The Boss is the one who invented the new Tesla Roadster"): at the premiere THE BOSS, the
-- vain genius who "invented" the new Roadster, unveiled it at the Venue showroom; the player stole it and flew off.
-- Now the police and The Boss are after it. Ember Bay's people help the player hide, learn the car's secrets (NOVA
-- really designed the jets), wreck The Boss's plans, and finally face him on the Sky Deck and race home.
-- Never "Tesla" in any line (say "the Roadster"); The Boss is a fictional cartoon villain: vain, theatrical, never cruel.
--
-- People: id -> { name, role, spot (Places.Spots id), color (name tag / accents), appears? (when this person is here at
--   all: "arcs" = once every arc is complete, while one of their missions runs or once one is cleared (THE BOSS, since
--   2026-11-07); a mission id = only while that mission is active or once it is cleared (the old rule); everyone else
--   always: Missions.Rules.personShown; user, 2026-11-06: "the boss should only spawn at the very end of task") }
-- Missions: id -> { giver, kind = "tokens" | "rings" | "talk" | "reach" | "escape" | "deliver", course? (Places.Courses
--   id), target? (person id), zone? (Places.Zones id), time? (s, nil = untimed), reward (first clear, $), arc? (the arc
--   it belongs to, below), after? (the mission of its own arc that must be done first; never one of another arc),
--   unlock? ("arcs" = only once every arc is complete: THE BOSS's GETAWAY), title (HUD word), icon (MapIcons name),
--   iconAlt? (the MapIcons name drawn until MAP has "icon"), convo = { offer, progress, done, arrive?, ending?, intro? },
--   crates?, cooldown?, again?, badge?, need?, pingGiver? }
--   need = (rings) how many of the course's rings it takes, any order, each once (Rules.goal); none = every ring.
--   pingGiver = true: every clear puts the ping back on the giver, the way the join ping does (MissionController giverPing;
--   CRUSHER, 2026-11-07, the user: "once you beat crusher add ping to his npc again"); no other clear puts a ping down.
--   intro = lines played before the offer's own while it has never been cleared (THE BOSS's meeting: his first talk is
--   the meeting, then his challenge, one conversation; once a server session).
--   again = true: the "!" over the giver comes back each time its cooldown ends (THE BOSS's daily run); other repeats show
--   no "!" (they pay 25 % and are there when you talk to the person).
--   badge = true: its clears award Config.BossBadgeId (MissionService).
--   crates = { [ProgressConfig.Crates id] = count }: given on EVERY clear, the first and each repeat, into the crate
--   inventory (ShopService:giveCrate; GETAWAY: 5 Pro, user: "give player 5 pro cases too if they reach the end").
--   cooldown = s before a repeat can start (default Config.Repeat.cooldown; GETAWAY 24 h: "in 24 hrs it can be done
--   again").
--   Chase quests (2026-11-06, user: "some quests make it where you either need to escape the police for x amount of
--   time ... Or lets say someone gives you and item and you have to go to a certain area/talk to person without getting
--   caught by the cops"): `chase = { from, to, every, grace }` = the police (Missions.ChaseRules: stage rows and cop
--   timers from Admin Abuse's run; stage = from + one per `every` s, never past `to`; grace = s with no pull-over at the
--   start). The chase starts as the offer talk ends (MissionAccept) and is the quest's own: no money (no pot, no fine),
--   the picker's other modes change nothing, NO POLICE quits. Caught (an arrest locked in) = MISSION FAILED.
--     escape: `escape` = s to count (chased, moving 12+ studs/s, not cuffed, not on a stunt piece); full = escaped:
--       the chase ends, reward, MISSION COMPLETE.
--     deliver: to a person (`target`: reaching them ends the chase, then their `arrive` lines play and it's done) or
--       a zone (`zone`: reaching it ends the chase and completes it); `time` optional.
--   ending = a convo the client may play the moment the mission is cleared, wherever the player is (sent in the
--   "complete" event as `ending`; the getaway's: The Boss gives up for now). The giver's `done` lines still play when
--   the player next talks to them.
--   direct = true: no giver and not in Config.Order; the server starts it (MissionService.startDirect: THE BANK JOB).
--   fullRepeat = true: every clear pays the whole reward, once per cooldown (Rules.payout; THE BANK JOB: "5k every 15 min", $25,000 every 30 min since 2026-11-21).
--   fullJets = true: FLY never runs out while this mission is active (MissionService sets the TutorialFly player
--   attribute, which DriveController and VehicleService already honour; cleared however the mission ends).
-- ARCS, not one chain (2026-11-07, user: "instead of a story mode -> since we have quests in their own arcs -> can we just
-- make each quest player have an exclamation over their head to start an arc -> if players complete every quest/arc -> then
-- the boss spawns and they get the boss quest"): every arc's first mission can be started from the start, in any order;
-- inside an arc each mission needs the one before it (`after`). THE BOSS's GETAWAY (`unlock = "arcs"`) opens, and he
-- appears, once every arc is complete (Missions.Rules.arcsDone). Config.Order is the order a giver's missions are offered
-- in and the arcs' order (the join ping's first arc under way). Until 2026-11-07 it was one chain, each mission needing the
-- one before it, with MARGO's THE BOSS (talk to him) before GETAWAY: that meeting is now his first talk (convo.intro).
-- Hello: person id -> convo key, when nothing else applies (target-only people, locked givers: their Hello hints who
--   to see first, i.e. the giver of the mission before theirs in their arc)
-- Convos: key -> { { who = "npc" | <person id>, text, emote?, shot? }, ... }  (1-4 lines, ~6-14 words)
--   Only NPCs talk: no "player" lines (user, 2026-11-06: "for your player dont have dialogue actually only npcs").
--   emote = a Cast.Emotes name (wave, point, cheer, laugh, shrug, nod, think, hello, salute, clap, happy, beckon,
--   confused, disagree).
-- Rewards total 30,400 for the seventeen first clears (ROADBLOCKS and HARBOUR HOPS taken out 2026-11-06; MARGO's THE BOSS,
-- $1,500, folded into THE BOSS's first talk 2026-11-07; the dock and Sky Park arcs, +$6,200, 2026-11-07); none above $20k
-- (user: "no quest should go above $20k MAX").

local C3 = Color3.fromRGB
local BankHeist = require(script.Parent.Parent:WaitForChild("BankHeist")) -- (THE BANK JOB's numbers: Missions.bankjob)

local Config = {}

Config.People = {
-- MX SKYDIVE BEGIN (generated by [update 2 tree/map-expansion/66b_quests_skydive.lua)
	-- CLOUD NINE's jump instructor (66b_quests_skydive.lua): sells the parachute, gives LEAP OF FAITH
	jett = { name = "JETT", role = "Jump Instructor", spot = "spot_cloud_chute", color = C3(224, 64, 52) },
-- MX SKYDIVE END
-- MX QUESTS 3 BEGIN (generated by [update 2 tree/map-expansion/67_quests_cities.lua)
	-- NEON HARBOR's and SUMMIT CITY's people (67_quests_cities.lua): two in each city
	niko = { name = "NIKO", role = "Crane Operator", spot = "spot_neon_docks", color = C3(255, 170, 40) },
	opal = { name = "OPAL", role = "Night Market Cook", spot = "spot_neon_park", color = C3(170, 110, 255) },
	bram = { name = "BRAM", role = "Ski Patrol", spot = "spot_summit_west", color = C3(235, 60, 60) },
	elke = { name = "ELKE", role = "Hut Keeper", spot = "spot_summit_east", color = C3(120, 210, 255) },
-- MX QUESTS 3 END
-- MX QUESTS 2 BEGIN (generated by [update 2 tree/map-expansion/66_quests_mx.lua)
	-- JACKPOT CITY's and CORAL KEY's second round of quests (66_quests_mx.lua): one more person in each city
	finn = { name = "FINN", role = "Ferry Captain", spot = "spot_coral_ferry", color = C3(96, 170, 255) },
-- MX QUESTS 2 END
-- CITY2 QUESTS BEGIN (generated by [update 2 tree/city2/65_quests.lua)
	piper = { name = "PIPER", role = "Balloon Pilot", spot = "spot_balloonfield", color = C3(255, 150, 60) },
	aria = { name = "ARIA", role = "Spire Keeper", spot = "spot_spire", color = C3(95, 227, 255) },
	zed = { name = "ZED", role = "Charge Attendant", spot = "spot_chargeplaza", color = C3(140, 255, 190) },
-- CITY2 QUESTS END
-- MX QUESTS BEGIN (backups/2026-11-21-getup-radio-admin/tools/mx_quests.py)
	-- JACKPOT CITY and CORAL KEY (2026-11-21): two people each, standing on the cities' sidewalks
	ace = { name = "ACE", role = "Card Dealer", spot = "spot_jackpot_strip", color = C3(255, 205, 70) },
	dice = { name = "DICE", role = "High Roller", spot = "spot_jackpot_east", color = C3(235, 80, 110) },
	reef = { name = "REEF", role = "Surf Shop Owner", spot = "spot_coral_north", color = C3(70, 220, 200) },
	kai = { name = "KAI", role = "Lifeguard", spot = "spot_coral_east", color = C3(255, 140, 90) },
-- MX QUESTS END
	rosa = { name = "ROSA", role = "Mechanic", spot = "spot_tuning", color = C3(255, 150, 60) },
	theo = { name = "THEO", role = "Cafe Owner", spot = "spot_piercafe", color = C3(196, 140, 96) },
	marv = { name = "MARV", role = "Fisherman", spot = "spot_fishmarket", color = C3(86, 170, 220) },
	iris = { name = "IRIS", role = "Lighthouse Keeper", spot = "spot_lighthouse", color = C3(255, 214, 110) },
	dex = { name = "DEX", role = "Club Door", spot = "spot_alley", color = C3(200, 90, 255) },
	kenji = { name = "KENJI", role = "Valet", spot = "spot_parking", color = C3(230, 70, 80) },
	margo = { name = "MARGO", role = "Showroom Dealer", spot = "spot_showroom", color = C3(240, 120, 190) },
	sal = { name = "SAL", role = "Shopkeeper", spot = "spot_cornershop", color = C3(120, 200, 110) },
	juno = { name = "JUNO", role = "Street Painter", spot = "spot_park", color = C3(255, 110, 160) },
	ray = { name = "BIG RAY", role = "Foreman", spot = "spot_yard", color = C3(255, 196, 40) },
	vix = { name = "VIX", role = "Stunt Coach", spot = "spot_stuntpark", color = C3(255, 80, 60) },
	hank = { name = "HANK", role = "Ranger", spot = "spot_ravine", color = C3(110, 160, 80) },
	vale = { name = "MS. VALE", role = "Tycoon", spot = "spot_penthouse", color = C3(220, 190, 255) },
	skye = { name = "SKYE", role = "The Boss's Assistant", spot = "spot_skydeck", color = C3(140, 220, 255) },
	nova = { name = "NOVA", role = "Jet Engineer", spot = "spot_cloudring", color = C3(95, 227, 255) },
	boss = { name = "THE BOSS", role = "Inventor", spot = "spot_boss", color = C3(255, 205, 60), appears = "arcs" },
}

-- THE BOSS's badge (2026-11-07, user: "make a badge image of it -> use a screenshot of the boss and when a player beats it the
-- first time, then they get the badge which I will make using that image and give you the id"): the badge's id once the user
-- has made it (its picture: assets/badges/boss_badge.png); 0 = no badge yet, nothing is awarded. A GETAWAY clear (`badge` on
-- its row) awards it, and so does joining after a clear (those who beat him before the id was set): MissionService.
Config.BossBadgeId = 3745194309340488 -- "Escape The Boss" (the user's, 11-07; BadgeService: enabled, icon 101860077260131)

-- Every mission, the arcs in turn, each arc's in its own order, THE BOSS's last (the order a giver's missions are offered in,
-- and the arcs' order).
-- (2026-11-06 in the live game, user: "the dock i dont like the placement of it since its so many talking and collecting
-- tasks in a row ... i say we remove the dock quests entirely we can keep the people there though": ROADBLOCKS (Theo's
-- soup to Iris) and HARBOUR HOPS (Marv's pads round the lighthouse) went; Theo, Marv and Iris stayed where they were.
-- 2026-11-07, the user, asked "Should Theo, Marv, Iris and Ms. Vale get quests of their own?": "Yes, give them quests":
-- the dock is an arc again, three new quests of three different kinds (a timed delivery, a climb, a police chase), and
-- MS. VALE has her own (a reach), all after the six arcs before them.)
Config.Order = {
	"firstflight", "groceries", "meetnova", "cloudring", "skyline",
	"highsociety", "yard", "losethem", "overlook", "vip", "keyrun", "testdrive",
	"coffee", "freshcatch", "pierlight", "opening", --[[CITY2]] "balloonstair", "summitrun", "needle", "halolap", "fullcharge", "borderrun", --[[/CITY2]] --[[CITY2B]] "popfest", "skyferry", --[[/CITY2B]] --[[MX]] "chiprun", "hotstreak", "riptide", "shoreleave", "islandhop", --[[/MX]] --[[MX2]] "neonmile", "longodds", "beachballs", "overthetop", "coralloop", --[[/MX2]] --[[MX3]] "cargospill", "marketrun", "broadway", "lightsout", "highpass", "switchback", "snowdrift", "longhaul", --[[/MX3]] --[[MXSKY]] "leapoffaith", --[[/MXSKY]] "getaway",
}

-- The arcs (2026-11-07), each a story of its own; who sends you to whom inside one:
--   hideout  ROSA's FIRST FLIGHT -> SAL's TIP-OFF (Rosa: "Sal ... Go say hi"; Sal sends you to warn Rosa)
--   jets     VIX's THE ENGINEER (meet NOVA) -> NOVA's CLOUD RINGS
--   skydeck  JUNO's SKYLINE (up to the Sky Deck) -> SKYE's THE GALA (his plans to Ms. Vale)
--   crusher  BIG RAY's CRUSHER -> his LOSE THEM ("The Boss just heard who wrecked his crusher")
--   convoy   HANK's LOOKOUT (where his convoy is headed)
--   key      DEX's SPARE KEY (to KENJI) -> KENJI's KEY RUN (the key to MARGO) -> MARGO's TEST DRIVE
--   dock     THEO's HOT COFFEE (to MARV, against the clock) -> MARV's FRESH CATCH (up to IRIS on the lighthouse by the old
--            harbour pads) -> IRIS's PIER LIGHT (her lantern back to THEO's pier, the police after you)  (2026-11-07)
--   skypark  MS. VALE's OPENING NIGHT (through all ten of the Sky Park's air rings)  (2026-11-07)
-- The lines that sent you on to the next arc's person (Sal -> Vix, Nova -> Juno, Skye -> Big Ray, Big Ray -> Hank,
-- Hank -> Dex) say something else now, so every arc reads right in any order.
Config.Missions = {
-- MX SKYDIVE BEGIN (generated by [update 2 tree/map-expansion/66b_quests_skydive.lua)
	-- CLOUD NINE (66b_quests_skydive.lua, 2026-11-22; SKYDIVE 3 2026-11-26; SKYDIVE 4 2026-11-27): JETT's skydive. Kind
	-- "skydive" (MissionService + Services/SkydiveService: the intro's film, the dive from 10,000 over the cloud sea, `need`
	-- of the 45 rings in one dive (a majority), the islet, back in your own car). NOT IN AN ARC: an arc would hold THE BOSS's GETAWAY back behind a
	-- $25,000 parachute (Rules.arcsDone needs every arc). needs = "parachute": it can't start without one (MissionService).
	leapoffaith = { giver = "jett", kind = "skydive", need = 23, reward = 9000, title = "LEAP OF FAITH", icon = "m_cloudring", needs = "parachute",
		convo = { offer = "jett_offer", progress = "jett_progress", done = "jett_done" } },
-- MX SKYDIVE END
-- MX QUESTS 3 BEGIN (generated by [update 2 tree/map-expansion/67_quests_cities.lua)
	-- NEON HARBOR (arc "neon") and SUMMIT CITY (arc "summit"), 67_quests_cities.lua (2026-11-22): two new arcs, each open
	-- from the start, each quest after the one before; four kinds in each city. Rewards on the scale of 2026-11-21 (story quests x3).
	cargospill = { giver = "niko", kind = "tokens", course = "course_cargospill", time = 200, reward = 6000, arc = "neon", title = "CARGO SPILL", icon = "m_harbour",
		convo = { offer = "niko_offer", progress = "niko_progress", done = "niko_done" } },
	marketrun = { giver = "niko", kind = "deliver", target = "opal", time = 75, reward = 5400, arc = "neon", after = "cargospill", title = "MARKET RUN", icon = "m_coffee",
		convo = { offer = "niko_run_offer", progress = "niko_run_progress", arrive = "opal_fish", done = "niko_run_done" } },
	broadway = { giver = "opal", kind = "rings", course = "course_broadway", time = 155, reward = 7500, arc = "neon", after = "marketrun", title = "BROADWAY", icon = "m_megajump",
		convo = { offer = "opal_ring_offer", progress = "opal_ring_progress", done = "opal_ring_done" } },
	lightsout = { giver = "opal", kind = "escape", escape = 150, reward = 9000, arc = "neon", after = "broadway", title = "LIGHTS OUT", icon = "m_escape", iconAlt = "m_getaway",
		chase = { from = 2, to = 4, every = 45, grace = 10 },
		convo = { offer = "opal_escape_offer", progress = "opal_escape_progress", done = "opal_escape_done" } },
	highpass = { giver = "bram", kind = "reach", zone = "zone_crestroad", time = 55, reward = 5400, arc = "summit", title = "HIGH PASS", icon = "m_lookout",
		convo = { offer = "bram_offer", progress = "bram_progress", done = "bram_done" } },
	switchback = { giver = "elke", kind = "rings", course = "course_switchback", time = 70, reward = 6600, arc = "summit", after = "highpass", title = "HAIRPINS", icon = "m_megajump",
		convo = { offer = "elke_switch_offer", progress = "elke_switch_progress", done = "elke_switch_done" } },
	snowdrift = { giver = "elke", kind = "tokens", course = "course_snowdrift", time = 100, reward = 6000, arc = "summit", after = "switchback", title = "SNOWDRIFT", icon = "m_firstflight",
		convo = { offer = "elke_snow_offer", progress = "elke_snow_progress", done = "elke_snow_done" } },
	longhaul = { giver = "bram", kind = "deliver", target = "niko", reward = 15000, arc = "summit", after = "snowdrift", title = "LONG HAUL", icon = "m_key",
		convo = { offer = "bram_haul_offer", progress = "bram_haul_progress", arrive = "niko_haul", done = "bram_haul_done" } },
-- MX QUESTS 3 END
-- MX QUESTS 2 BEGIN (generated by [update 2 tree/map-expansion/66_quests_mx.lua)
	-- JACKPOT CITY's and CORAL KEY's second round (66_quests_mx.lua, 2026-11-21): added to the arcs "jackpot" and "coral" after
	-- their quests, of the kinds those arcs did not have (rings, reach, tokens). Rewards on the scale of that day (story quests x3).
	neonmile = { giver = "ace", kind = "rings", course = "course_neonmile", time = 85, reward = 5400, arc = "jackpot", after = "hotstreak", title = "NEON MILE", icon = "m_megajump",
		convo = { offer = "ace_mile_offer", progress = "ace_mile_progress", done = "ace_mile_done" } },
	longodds = { giver = "dice", kind = "reach", zone = "zone_mesabay", time = 50, reward = 6600, arc = "jackpot", after = "neonmile", title = "LONG ODDS", icon = "m_lookout",
		convo = { offer = "dice_odds_offer", progress = "dice_odds_progress", done = "dice_odds_done" } },
	beachballs = { giver = "kai", kind = "tokens", course = "course_beachballs", time = 55, reward = 5400, arc = "coral", after = "islandhop", title = "BEACH BALLS", icon = "m_firstflight",
		convo = { offer = "kai_balls_offer", progress = "kai_balls_progress", done = "kai_balls_done" } },
	overthetop = { giver = "finn", kind = "reach", zone = "zone_bridgetop", time = 60, reward = 6600, arc = "coral", after = "beachballs", title = "OVER THE TOP", icon = "m_lookout",
		convo = { offer = "finn_offer", progress = "finn_progress", done = "finn_done" } },
	coralloop = { giver = "reef", kind = "rings", course = "course_coralloop", time = 280, reward = 9000, arc = "coral", after = "overthetop", title = "ISLAND RECORD", icon = "m_megajump",
		convo = { offer = "reef_loop_offer", progress = "reef_loop_progress", done = "reef_loop_done" } },
-- MX QUESTS 2 END
-- MX QUESTS BEGIN (backups/2026-11-21-getup-radio-admin/tools/mx_quests.py)
	-- JACKPOT CITY (arc "jackpot"): ACE's chips across the strip to DICE against the clock, then DICE's lucky night with the
	-- police on your tail. CORAL KEY (arc "coral"): REEF's rescue board to KAI's tower, KAI's chase round the island, then
	-- the long drive over the bridges and highways from Coral Key to ACE in Jackpot City (no clock: about 16,000 studs).
	-- Rewards on the 2026-11-21 scale (story quests x3). The times and the chase rows are the coordinator's.
	chiprun = { giver = "ace", kind = "deliver", target = "dice", time = 70, reward = 6000, arc = "jackpot", title = "CHIP RUN", icon = "m_coffee",
		convo = { offer = "ace_offer", progress = "ace_progress", arrive = "dice_chips", done = "ace_done" } },
	hotstreak = { giver = "dice", kind = "escape", escape = 90, reward = 9000, arc = "jackpot", after = "chiprun", title = "HOT STREAK", icon = "m_escape", iconAlt = "m_getaway",
		chase = { from = 2, to = 4, every = 30, grace = 8 },
		convo = { offer = "dice_offer", progress = "dice_progress", done = "dice_done" } },
	riptide = { giver = "reef", kind = "deliver", target = "kai", time = 50, reward = 6000, arc = "coral", title = "RIP TIDE", icon = "m_harbour",
		convo = { offer = "reef_offer", progress = "reef_progress", arrive = "kai_board", done = "reef_done" } },
	shoreleave = { giver = "kai", kind = "escape", escape = 120, reward = 9000, arc = "coral", after = "riptide", title = "SHORE LEAVE", icon = "m_escape", iconAlt = "m_getaway",
		chase = { from = 2, to = 4, every = 40, grace = 8 },
		convo = { offer = "kai_offer", progress = "kai_progress", done = "kai_done" } },
	islandhop = { giver = "kai", kind = "deliver", target = "ace", reward = 15000, arc = "coral", after = "shoreleave", title = "ISLAND HOP", icon = "m_key",
		convo = { offer = "kai_hop_offer", progress = "kai_hop_progress", arrive = "ace_island", done = "kai_hop_done" } },
-- MX QUESTS END
-- CITY2 CODE QUESTS BEGIN (generated by [update 2 tree/city2/66_codequests.lua)
	-- CITY 2's two quests with code behind them (66_codequests.lua)
	popfest = { giver = "piper", kind = "tokens", course = "course_popfest", time = 45, reward = 4500, arc = "balloons", after = "summitrun", title = "POP FESTIVAL", icon = "m_firstflight",
		convo = { offer = "piper_pop_offer", progress = "piper_pop_progress", done = "piper_pop_done" } },
	skyferry = { giver = "piper", kind = "reach", zone = "zone_spiredeck", reward = 4500, arc = "balloons", after = "popfest", title = "SKY FERRY", icon = "m_lookout",
		convo = { offer = "piper_ferry_offer", progress = "piper_ferry_progress", done = "piper_ferry_done" } },
-- CITY2 CODE QUESTS END
-- CITY2 QUESTS BEGIN (generated by [update 2 tree/city2/65_quests.lua)
	-- CITY 2's three arcs (2026-11-14; the user: "make it have unique quests, tasks, and layout. hot air balloons, futuristic")
	balloonstair = { giver = "piper", kind = "tokens", course = "course_balloonstair", fullJets = true, reward = 6000, arc = "balloons", title = "BALLOON STAIR", icon = "m_firstflight",
		convo = { offer = "piper_offer", progress = "piper_progress", done = "piper_done" } },
	summitrun = { giver = "piper", kind = "reach", zone = "zone_summit", time = 75, reward = 4500, arc = "balloons", after = "balloonstair", title = "SUMMIT RUN", icon = "m_lookout",
		convo = { offer = "piper_summit_offer", progress = "piper_summit_progress", done = "piper_summit_done" } },
	needle = { giver = "aria", kind = "rings", course = "course_needle", time = 60, fullJets = true, reward = 7500, arc = "spire", title = "THREAD THE NEEDLE", icon = "m_cloudring",
		convo = { offer = "aria_offer", progress = "aria_progress", done = "aria_done" } },
	halolap = { giver = "aria", kind = "rings", course = "course_halo", time = 90, reward = 6000, arc = "spire", after = "needle", title = "HALO LAP", icon = "m_megajump",
		convo = { offer = "aria_halo_offer", progress = "aria_halo_progress", done = "aria_halo_done" } },
	fullcharge = { giver = "zed", kind = "deliver", target = "kenji", time = 120, reward = 7500, arc = "charge", title = "FULL CHARGE", icon = "m_coffee",
		convo = { offer = "zed_offer", progress = "zed_progress", arrive = "kenji_charge", done = "zed_done" } },
	borderrun = { giver = "zed", kind = "escape", escape = 120, reward = 9000, arc = "charge", after = "fullcharge", title = "BORDER RUN", icon = "m_escape", iconAlt = "m_getaway",
		chase = { from = 2, to = 4, every = 40, grace = 8 },
		convo = { offer = "zed_escape_offer", progress = "zed_escape_progress", done = "zed_escape_done" } },
-- CITY2 QUESTS END
	firstflight = { giver = "rosa", kind = "tokens", course = "course_firstflight", reward = 3000, arc = "hideout", title = "FIRST FLIGHT", icon = "m_firstflight",
		convo = { offer = "rosa_offer", progress = "rosa_progress", done = "rosa_done" } },
	groceries = { giver = "sal", kind = "talk", target = "rosa", time = 120, reward = 2400, arc = "hideout", after = "firstflight", title = "TIP-OFF", icon = "m_tipoff",
		convo = { offer = "sal_offer", progress = "sal_progress", arrive = "rosa_groceries", done = "sal_done" } },
	meetnova = { giver = "vix", kind = "talk", target = "nova", reward = 1800, arc = "jets", title = "THE ENGINEER", icon = "m_engineer",
		convo = { offer = "vix_offer", progress = "vix_progress", arrive = "nova_meet", done = "vix_done" } },
	-- every one of its 10 rings, any order, each once (2026-11-07, the user: "for the cloud rings make it so you have to collect
	-- every single ring not just most of them in the air"; from 14:09Z any 7 of them, `need = 7`, after "for the ring quest
	-- ->: make it so you have to go through x amount of rings")
	cloudring = { giver = "nova", kind = "rings", course = "course_cloudring", time = 120, fullJets = true, reward = 9000, arc = "jets", after = "meetnova", title = "CLOUD RINGS", icon = "m_cloudring",
		convo = { offer = "nova_offer", progress = "nova_progress", done = "nova_done" } },
	-- (its ping: Places course_skyline.approach, on the tower: the top of its east wall, then the first platform's token;
	-- user, 2026-11-06: "Drive up tower I", then "make the ping for the climbing building be on that building you
	-- have to climb first then ping the first platform")
	skyline = { giver = "juno", kind = "tokens", course = "course_skyline", reward = 7500, arc = "skydeck", title = "SKYLINE", icon = "m_skyline",
		convo = { offer = "juno_offer", progress = "juno_progress", done = "juno_done" } },
	-- (a DELIVER since 2026-11-06: Skye's drone plans to Ms. Vale, The Boss's security on your tail)
	highsociety = { giver = "skye", kind = "deliver", target = "vale", time = 150, reward = 7500, arc = "skydeck", after = "skyline", title = "THE GALA", icon = "m_gala",
		chase = { from = 0, to = 2, every = 40, grace = 15 },
		convo = { offer = "skye_offer", progress = "skye_progress", arrive = "vale_invite", done = "skye_done" } },
	-- pingGiver: each clear puts the ping back on BIG RAY (2026-11-07, the user: "once you beat crusher add ping to his npc again")
	yard = { giver = "ray", kind = "tokens", course = "course_yard", time = 150, reward = 4500, arc = "crusher", title = "CRUSHER", icon = "m_crusher", pingGiver = true,
		convo = { offer = "ray_offer", progress = "ray_progress", done = "ray_done" } },
	-- an ESCAPE (2026-11-06): The Boss heard who wrecked his crusher
	losethem = { giver = "ray", kind = "escape", escape = 120, reward = 6000, arc = "crusher", after = "yard", title = "LOSE THEM", icon = "m_escape", iconAlt = "m_getaway",
		chase = { from = 1, to = 3, every = 40, grace = 8 },
		convo = { offer = "ray_escape_offer", progress = "ray_escape_progress", done = "ray_escape_done" } },
	overlook = { giver = "hank", kind = "reach", zone = "zone_overlook", time = 120, reward = 3600, arc = "convoy", title = "LOOKOUT", icon = "m_lookout",
		convo = { offer = "hank_offer", progress = "hank_progress", done = "hank_done" } },
	vip = { giver = "dex", kind = "talk", target = "kenji", time = 90, reward = 2400, arc = "key", title = "SPARE KEY", icon = "m_key",
		convo = { offer = "dex_offer", progress = "dex_progress", arrive = "kenji_vip", done = "dex_done" } },
	-- a DELIVER (2026-11-06): Kenji hands over the spare key for Margo; The Boss's limo called the cops
	keyrun = { giver = "kenji", kind = "deliver", target = "margo", time = 120, reward = 4500, arc = "key", after = "vip", title = "KEY RUN", icon = "m_key",
		chase = { from = 2, to = 4, every = 30, grace = 8 },
		convo = { offer = "kenji_offer", progress = "kenji_progress", arrive = "margo_key", done = "kenji_done" } },
	testdrive = { giver = "margo", kind = "reach", zone = "zone_penthouse", time = 100, reward = 5400, arc = "key", after = "keyrun", title = "TEST DRIVE", icon = "m_testdrive",
		convo = { offer = "margo_offer", progress = "margo_progress", done = "margo_done" } },
	-- THE DOCK (2026-11-07, the user: "Yes, give them quests"): THEO -> MARV -> IRIS and back to THEO's pier, a different kind
	-- each, one conversation at each arrival (the arrive lines, then that person's offer). Until 11-06 the dock was a talk and a
	-- token run in a row ("so many talking and collecting tasks in a row").
	-- HOT COFFEE: a timed DELIVER (no police) from the pier head down the pier and east along the coast road to the fish
	-- market, ~2,860 studs: ~30 s at a stock car's top speed, 35-40 s at an easy pace, 75 s to do it
	coffee = { giver = "theo", kind = "deliver", target = "marv", time = 75, reward = 3600, arc = "dock", title = "HOT COFFEE", icon = "m_coffee",
		convo = { offer = "theo_offer", progress = "theo_progress", arrive = "marv_coffee", done = "theo_done" } },
	-- FRESH CATCH: up to IRIS on the lighthouse deck (49.7) by HARBOUR HOPS' old decks round the lighthouse (Places climb_iris:
	-- the jetty, five decks 8.2 up each, her deck; a fall fades back onto the last deck stood on, the jets refill on each
	-- landing), or FLY straight up from the jetty
	freshcatch = { giver = "marv", kind = "deliver", target = "iris", reward = 4500, arc = "dock", after = "coffee", title = "FRESH CATCH", icon = "m_harbour",
		convo = { offer = "marv_offer", progress = "marv_progress", arrive = "iris_fish", done = "marv_done" } },
	-- PIER LIGHT: a DELIVER under a chase (the police saw the climb): IRIS's lantern back along the coast to THEO on the pier
	-- head, ~3,200 studs; NORMAL 3 up to HARD 2 a stage every 30 s, like LOSE THEM (the chase quests' fairness rule); 12 s with
	-- no pull-over while you get down off the lighthouse
	pierlight = { giver = "iris", kind = "deliver", target = "theo", time = 150, reward = 6000, arc = "dock", after = "freshcatch", title = "PIER LIGHT", icon = "m_lantern",
		chase = { from = 1, to = 3, every = 30, grace = 12 },
		convo = { offer = "iris_offer", progress = "iris_progress", arrive = "theo_lantern", done = "iris_done" } },
	-- THE SKY PARK (2026-11-07): MS. VALE's OPENING NIGHT, through all 10 of the Sky Park's own air rings (Places
	-- course_skypark = Map.SkyPark.Rings, any order, each once; the user: "you made the opening night still 1 ring i said make it
	-- like go through 10 rins"; until then a REACH through the big ring over the mega jump, zone_megajump, 75 s). Time: the way
	-- from her roof (off it onto UptownAve3, north into the park's east end, Ring04, west along the half pipes, round the west
	-- end, east along the jump line, the mega jump's Ring03 last) is ~1,980 studs: 41.3 s at 48 studs/s (40 % of a stock car's
	-- top speed), 45 s
	opening = { giver = "vale", kind = "rings", course = "course_skypark", time = 45, reward = 4500, arc = "skypark", title = "OPENING NIGHT", icon = "m_megajump",
		convo = { offer = "vale_offer", progress = "vale_progress", done = "vale_done" } },
	-- (MARGO's THE BOSS, a talk to him for $1,500 after her TEST DRIVE, is gone since 2026-11-07: he appears once every arc is
	-- complete, and his first talk is that meeting (GETAWAY's convo.intro = "boss_meet") followed by his challenge. Saved
	-- `done.meetboss` stays in profiles, harmless.)
	-- The finale, an ESCAPE since 2026-11-06 in the live game (user: "the final challenge is kind of weak should be 10mins
	-- of escaping"; it was a DELIVER from the Sky Deck to the Home lot under his police, ~30 s of driving): ten minutes
	-- counted (chased, moving, not caught: ChaseRules.Count), his police a stage stronger every 120 s, NORMAL 5 up to
	-- EXTREME 3 (the stage after it pulls a stock car out in under 1 s: the chase quests' fairness rule, mission_sim).
	-- Every clear gives 5 Pro crates ("give player 5 pro cases too if they reach the end"; 2026-11-07: "For the reward keep
	-- it 5 pro crates every 24h"), and it can be done again 24 h after the last clear ("in 24 hrs it can be done again": his
	-- ending lines say so). Open once every arc is complete (unlock "arcs"); the "!" over him each time it can start
	-- (again); its clears award THE BOSS's badge (badge, Config.BossBadgeId).
	-- roofs (2026-11-07, user: "make it so for boss quest make it so that so the cops can fly since you can sit on top of hte
	-- platform and they dont chase you up there"): his police fly up to the Sky Deck, SKYLINE's decks or any high spot as
	-- onto a roof (Shared/PoliceFlightConfig.HighRoofs; before, none ever got up there: parked or driving round up there,
	-- nobody was caught).
	getaway = { giver = "boss", kind = "escape", escape = 600, reward = 15000, unlock = "arcs", title = "GETAWAY", icon = "m_getaway",
		chase = { from = 2, to = 6, every = 120, grace = 8, roofs = true }, crates = { Pro = 5 }, cooldown = 86400, again = true, badge = true,
		convo = { intro = "boss_meet", offer = "boss_offer", progress = "boss_progress", done = "boss_done", ending = "boss_done" } },
	-- (THE BANK JOB's row `bankjob`, and every other robbery place's, is added right under this table: ROBBERY PLACES.)
}

-- ROBBERY PLACES BEGIN (v8a, 2026-11-21: one quest row per place of Shared/BankHeist.Places; nothing else is edited here)
-- THE BANK JOB (2026-11-20, user: "bank also needs a system where players have to go through a lazer obvstical course, take
-- a diamond , escape the building and escape police for x amount of time", "5k every 15 min"). Not a person's quest: no
-- giver, not in Config.Order (so no arc, no offer, no "!", no ping). `direct = true`: started by the server itself
-- (Services/BankHeistService, when a player carries a place's item out of its building: MissionService.startDirect).
-- `fullRepeat = true`: every clear pays the whole reward (Rules.payout), once per `cooldown` s. The numbers are
-- Shared/BankHeist's, by the place's kind (BankHeist.Rules). A bank: escape, reward and cooldown are the user's since
-- 2026-11-21: 5:00, $25,000, every 30 minutes (they picked "5:00, $25k / 30 min"; were 2:00, $5,000, 15 minutes); the
-- police ladder (LOSE THEM's) is still this session's. A store (none exists yet): the user's 2:00, $5,000, 10 minutes.
-- The title on screen (2026-11-21, user: "instead of bank job say bank rob"): "BANK ROB" (was "BANK JOB").
-- ONE ROW PER PLACE (user: "add several stores/banks that players can rob", "make it vary per city so 1 bank, and 1-3
-- stores per city"): each place has its own quest id (`place.mission`), so its own saved clock per player
-- (profile.missions.last is per quest id). Downtown's id is `bankjob` and stays (it is in players' saved profiles), as do
-- the attribute and file names; any other place's is "bankjob_<its id>". With the list holding Downtown alone this makes
-- the one row `bankjob`, field for field what was written here before.
local robberies: any = Config.Missions
for _, place in BankHeist.Places do
	local R = BankHeist.rules(place)
	robberies[place.mission] = { kind = "escape", escape = R.Escape, reward = R.Reward, cooldown = R.Cooldown, direct = true, fullRepeat = true,
		title = R.Title, icon = "m_escape", iconAlt = "m_getaway", chase = R.Chase, convo = {} }
end
-- ROBBERY PLACES END

Config.Hello = {
-- MX SKYDIVE BEGIN (generated by [update 2 tree/map-expansion/66b_quests_skydive.lua)
	jett = "jett_hello",
-- MX SKYDIVE END
-- MX QUESTS 3 BEGIN (generated by [update 2 tree/map-expansion/67_quests_cities.lua)
	niko = "niko_hello", opal = "opal_hello", bram = "bram_hello", elke = "elke_hello",
-- MX QUESTS 3 END
-- MX QUESTS 2 BEGIN (generated by [update 2 tree/map-expansion/66_quests_mx.lua)
	finn = "finn_hello",
-- MX QUESTS 2 END
-- CITY2 QUESTS BEGIN (generated by [update 2 tree/city2/65_quests.lua)
	piper = "piper_hello", aria = "aria_hello", zed = "zed_hello",
-- CITY2 QUESTS END
-- MX QUESTS BEGIN (backups/2026-11-21-getup-radio-admin/tools/mx_quests.py)
	ace = "ace_hello", dice = "dice_hello", reef = "reef_hello", kai = "kai_hello",
-- MX QUESTS END
	rosa = "rosa_hello", theo = "theo_hello", marv = "marv_hello", iris = "iris_hello", dex = "dex_hello",
	kenji = "kenji_hello", margo = "margo_hello", sal = "sal_hello", juno = "juno_hello", ray = "ray_hello",
	vix = "vix_hello", hank = "hank_hello", vale = "vale_hello", skye = "skye_hello", nova = "nova_hello",
	boss = "boss_hello",
}

-- who: "npc" = the person you are talking to, or another person's id (never "player": only NPCs talk).
Config.Convos = {
-- MX SKYDIVE BEGIN (generated by [update 2 tree/map-expansion/66b_quests_skydive.lua)
	jett_hello = {
		{ who = "npc", text = "Highest jump in the world: you start above the clouds.", emote = "wave", shot = "close" },
		{ who = "npc", text = "Grab a parachute and my bouncer throws you sky high.", emote = "point" },
	},
	jett_sell = {
		{ who = "npc", text = "Nobody leaves my runway without a parachute. Twenty-five grand.", emote = "disagree", shot = "close" },
		{ who = "npc", text = "Vest on, my bouncer does the rest. Twenty-three rings, then the islet!", emote = "point" },
	},
	jett_offer = {
		{ who = "npc", text = "Vest on. My bouncer sends you over the cloud sea.", emote = "point", shot = "close" },
		{ who = "npc", text = "Fall through twenty-three of my rings, then land on the islet.", emote = "point" },
	},
	jett_progress = {
		{ who = "npc", text = "Twenty-three of my rings, then back in your car on the islet!", emote = "point", shot = "close" },
		{ who = "npc", text = "Missed? My SKYDIVE pad by the bouncer sends you up again.", emote = "point" },
	},
	jett_done = {
		{ who = "npc", text = "Twenty-three rings from above the clouds. You were born to fall.", emote = "cheer", shot = "close" },
	},
-- MX SKYDIVE END
-- MX QUESTS 3 BEGIN (generated by [update 2 tree/map-expansion/67_quests_cities.lua)
	niko_hello = {
		{ who = "npc", text = "Biggest cranes on the coast, and I run every one of them.", emote = "wave", shot = "close" },
		{ who = "npc", text = "Busy night on the docks. It's always a busy night.", emote = "laugh" },
	},
	opal_hello = {
		{ who = "npc", text = "Best noodles in Neon Harbor, right here on the park's edge.", emote = "wave", shot = "close" },
		{ who = "npc", text = "Niko down by the docks always has work. Start with him.", emote = "point" },
	},
	bram_hello = {
		{ who = "npc", text = "Ski patrol. If it's snowing up here, I'm working.", emote = "salute", shot = "close" },
		{ who = "npc", text = "Watch the ice on the ridge roads. It bites.", emote = "point" },
	},
	elke_hello = {
		{ who = "npc", text = "My hut sits at the foot of the switchback. Tea's always on.", emote = "wave", shot = "close" },
		{ who = "npc", text = "Bram on the west side knows the ridge best. Ask him first.", emote = "point" },
	},
	niko_offer = {
		{ who = "npc", text = "A crane swung wide and dropped crates all over the docks.", emote = "confused", shot = "close" },
		{ who = "npc", text = "Three dock roads, cargo everywhere. Grab it before the tide does!", emote = "point" },
	},
	niko_progress = {
		{ who = "npc", text = "All three dock roads, right out to the quay and back!", emote = "point", shot = "close" },
	},
	niko_done = {
		{ who = "npc", text = "Every crate back on a pallet. You'd make a fine crane driver.", emote = "cheer", shot = "close" },
	},
	niko_run_offer = {
		{ who = "npc", text = "Opal's stall by the park needs this fish while it's fresh.", emote = "happy", shot = "close" },
		{ who = "npc", text = "Round the park to its west side. The ice is melting!", emote = "point" },
	},
	niko_run_progress = {
		{ who = "npc", text = "West side of the park, right by the grass. Hurry!", emote = "point", shot = "close" },
	},
	opal_fish = {
		{ who = "npc", text = "Fresh fish, still cold! The night market opens on time.", emote = "cheer", shot = "close" },
	},
	niko_run_done = {
		{ who = "npc", text = "Opal says the soup sold out in an hour. Nice driving.", emote = "laugh", shot = "close" },
	},
	opal_ring_offer = {
		{ who = "npc", text = "Broadway cuts across the whole city at a slant. Nobody drives it right.", emote = "think", shot = "close" },
		{ who = "npc", text = "Through every gate along it, on both sides of the park. Go!", emote = "point" },
	},
	opal_ring_progress = {
		{ who = "npc", text = "Every gate on Broadway, the slanted avenue, both sides of the park!", emote = "point", shot = "close" },
	},
	opal_ring_done = {
		{ who = "npc", text = "Corner to corner! The whole market was cheering for you.", emote = "clap", shot = "close" },
	},
	opal_escape_offer = {
		{ who = "npc", text = "The police shut my stall the minute the neon comes on.", emote = "disagree", shot = "close" },
		{ who = "npc", text = "Lead them round the ring road until they give up!", emote = "point" },
	},
	opal_escape_progress = {
		{ who = "npc", text = "Keep them busy out on the ring road. Don't stop moving!", emote = "point", shot = "close" },
	},
	opal_escape_done = {
		{ who = "npc", text = "Not a siren in sight. The market stays open all night!", emote = "cheer", shot = "close" },
	},
	bram_offer = {
		{ who = "npc", text = "My radio on the crest road went quiet an hour ago.", emote = "think", shot = "close" },
		{ who = "npc", text = "Get over the ridge and up to the crest road. Quick!", emote = "point" },
	},
	bram_progress = {
		{ who = "npc", text = "Up over the ridge, then along the crest road. Go!", emote = "point", shot = "close" },
	},
	bram_done = {
		{ who = "npc", text = "You made the crest that fast? The radio works fine now.", emote = "happy", shot = "close" },
		{ who = "npc", text = "Elke by the switchback needs a fast driver. Go see her.", emote = "point" },
	},
	elke_switch_offer = {
		{ who = "npc", text = "The switchback has no traffic, only hairpins. Perfect for a time trial.", emote = "think", shot = "close" },
		{ who = "npc", text = "Through every gate, all the way up to the crest. Go!", emote = "point" },
	},
	elke_switch_progress = {
		{ who = "npc", text = "Up the switchback, through every gate, round every hairpin!", emote = "point", shot = "close" },
	},
	elke_switch_done = {
		{ who = "npc", text = "Hairpin to hairpin, clean. That's the fastest climb I've seen.", emote = "clap", shot = "close" },
	},
	elke_snow_offer = {
		{ who = "npc", text = "The snow plough spilled its marker lights all through the cutting.", emote = "confused", shot = "close" },
		{ who = "npc", text = "Collect every one along the cutting before the snow buries them!", emote = "point" },
	},
	elke_snow_progress = {
		{ who = "npc", text = "Every light along the cutting, on the ring road's north side!", emote = "point", shot = "close" },
	},
	elke_snow_done = {
		{ who = "npc", text = "All of them! The plough can find its way home now.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Bram has a parcel going all the way to Neon Harbor.", emote = "point" },
	},
	bram_haul_offer = {
		{ who = "npc", text = "Niko in Neon Harbor ordered snow chains. Don't ask me why.", emote = "shrug", shot = "close" },
		{ who = "npc", text = "Over the Eastway, across the mainland, over the Westway. Long drive.", emote = "point" },
	},
	bram_haul_progress = {
		{ who = "npc", text = "Neon Harbor, far out west. Follow the highways over both bridges.", emote = "point", shot = "close" },
	},
	niko_haul = {
		{ who = "npc", text = "A parcel from Summit City? Bram finally sent my snow chains!", emote = "laugh", shot = "close" },
		{ who = "npc", text = "All the way over both sea bridges. That's a proper delivery.", emote = "happy" },
	},
	bram_haul_done = {
		{ who = "npc", text = "Niko radioed. He says the chains fit perfectly.", emote = "laugh", shot = "close" },
	},
-- MX QUESTS 3 END
-- MX QUESTS 2 BEGIN (generated by [update 2 tree/map-expansion/66_quests_mx.lua)
	finn_hello = {
		{ who = "npc", text = "Thirty years I ran the ferry. Then they built that bridge.", emote = "shrug", shot = "close" },
		{ who = "npc", text = "Kai the lifeguard might have work for you first.", emote = "point" },
	},
	ace_mile_offer = {
		{ who = "npc", text = "The Strip's lights went dark. Bad for business, worse for my mood.", emote = "think", shot = "close" },
		{ who = "npc", text = "Drive through every gate, both ways from my table. Light it up!", emote = "point" },
	},
	ace_mile_progress = {
		{ who = "npc", text = "Every gate on the Strip, north and south. The house is watching!", emote = "point", shot = "close" },
	},
	ace_mile_done = {
		{ who = "npc", text = "Look at that glow. The Strip hasn't shone like this in years.", emote = "happy", shot = "close" },
		{ who = "npc", text = "Dice has a wager with your name on it.", emote = "point" },
	},
	dice_odds_offer = {
		{ who = "npc", text = "I bet the whole table you'd reach the stunt bay in time.", emote = "laugh", shot = "close" },
		{ who = "npc", text = "It's out on the Mesa Road. Don't make me lose my shoes!", emote = "point" },
	},
	dice_odds_progress = {
		{ who = "npc", text = "East on the Mesa Road, then pull into the stunt bay. Go, go!", emote = "point", shot = "close" },
	},
	dice_odds_done = {
		{ who = "npc", text = "You made it! Double or nothing just paid double!", emote = "cheer", shot = "close" },
	},
	kai_balls_offer = {
		{ who = "npc", text = "A gust blew every beach ball off my beach. Every single one.", emote = "confused", shot = "close" },
		{ who = "npc", text = "They're bouncing down the boulevard. Pop them before the traffic does!", emote = "point" },
	},
	kai_balls_progress = {
		{ who = "npc", text = "Beach balls, all along the boulevard. Drive right through them!", emote = "point", shot = "close" },
	},
	kai_balls_done = {
		{ who = "npc", text = "All popped. My beach is officially ball free.", emote = "laugh", shot = "close" },
		{ who = "npc", text = "Finn by the north bridge keeps grumbling. Go cheer him up.", emote = "point" },
	},
	finn_offer = {
		{ who = "npc", text = "They say the bridge beats my old ferry. I timed that ferry.", emote = "disagree", shot = "close" },
		{ who = "npc", text = "Get to the very top of the bridge before my watch runs out!", emote = "point" },
	},
	finn_progress = {
		{ who = "npc", text = "North off the island, up to the top of the bridge. Hurry!", emote = "point", shot = "close" },
	},
	finn_done = {
		{ who = "npc", text = "Faster than my ferry ever was. Fine. It's a good bridge.", emote = "laugh", shot = "close" },
		{ who = "npc", text = "Reef times laps of the island road. Show him that speed.", emote = "point" },
	},
	reef_loop_offer = {
		{ who = "npc", text = "The Coral Loop runs right round the island. Nobody holds the record.", emote = "think", shot = "close" },
		{ who = "npc", text = "One full lap, through every gate, either way round. Go!", emote = "point" },
	},
	reef_loop_progress = {
		{ who = "npc", text = "Every gate on the loop road, all the way round!", emote = "point", shot = "close" },
	},
	reef_loop_done = {
		{ who = "npc", text = "A full lap! That's the island record, and it's all yours.", emote = "cheer", shot = "close" },
	},
-- MX QUESTS 2 END
-- MX QUESTS BEGIN (backups/2026-11-21-getup-radio-admin/tools/mx_quests.py)
	-- ACE, card dealer (Jackpot City): smooth, never rattled
	ace_hello = {
		{ who = "npc", text = "Welcome to Jackpot City. The house always wins, mostly.", emote = "wave", shot = "close" },
	},
	ace_offer = {
		{ who = "npc", text = "Dice left her chips on my table. Big ones.", emote = "think", shot = "close" },
		{ who = "npc", text = "She's across the strip. Get them to her before the game closes!", emote = "point" },
	},
	ace_progress = {
		{ who = "npc", text = "East side of the strip. The table closes in a minute!", emote = "point", shot = "close" },
	},
	dice_chips = {
		{ who = "npc", text = "My chips! I was about to bet my shoes.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Tell Ace he's still a terrible dealer.", emote = "laugh" },
	},
	ace_done = {
		{ who = "npc", text = "She made the table. You drive like you're counting cards.", emote = "happy", shot = "close" },
	},
	ace_island = {
		{ who = "npc", text = "All the way from Coral Key? Kai sends the strangest mail.", emote = "laugh", shot = "close" },
		{ who = "npc", text = "A lucky shell. It goes right on my table.", emote = "happy" },
	},
	-- DICE, high roller (Jackpot City): loud, loves a risk
	dice_hello = {
		{ who = "npc", text = "Double or nothing, that's how I do everything!", emote = "laugh", shot = "close" },
	},
	dice_offer = {
		{ who = "npc", text = "I won big tonight. A little too big.", emote = "think", shot = "close" },
		{ who = "npc", text = "Take the heat for me. Keep the police busy and I walk!", emote = "point" },
	},
	dice_progress = {
		{ who = "npc", text = "Keep moving! They can't catch what they can't see.", emote = "point", shot = "close" },
	},
	dice_done = {
		{ who = "npc", text = "Ha! They chased you right out of town. I owe you a jackpot.", emote = "cheer", shot = "close" },
	},
	-- REEF, surf shop owner (Coral Key): easy-going
	reef_hello = {
		{ who = "npc", text = "Waves are good, roads are empty. Welcome to Coral Key.", emote = "wave", shot = "close" },
	},
	reef_offer = {
		{ who = "npc", text = "Kai's rescue board cracked. I fixed it up good as new.", emote = "happy", shot = "close" },
		{ who = "npc", text = "The tide's turning. Run it to her tower, quick!", emote = "point" },
	},
	reef_progress = {
		{ who = "npc", text = "Her tower's on the east side. Go, before the tide does!", emote = "point", shot = "close" },
	},
	kai_board = {
		{ who = "npc", text = "My board! And before the tide. Reef picked the right driver.", emote = "cheer", shot = "close" },
	},
	reef_done = {
		{ who = "npc", text = "Kai radioed in. Board's back on the beach.", emote = "happy", shot = "close" },
	},
	-- KAI, lifeguard (Coral Key): sharp, sees everything from her tower
	kai_hello = {
		{ who = "npc", text = "No swimming in a Roadster. I've seen people try.", emote = "laugh", shot = "close" },
	},
	kai_offer = {
		{ who = "npc", text = "Police have been all over my beach looking for that car.", emote = "think", shot = "close" },
		{ who = "npc", text = "Lead them round the island so my swimmers get some peace!", emote = "point" },
	},
	kai_progress = {
		{ who = "npc", text = "Keep them off the sand! Two minutes of quiet is all I ask.", emote = "point", shot = "close" },
	},
	kai_done = {
		{ who = "npc", text = "Quietest the beach has been all week.", emote = "cheer", shot = "close" },
	},
	kai_hop_offer = {
		{ who = "npc", text = "I found a lucky shell. Ace in Jackpot City collects them.", emote = "happy", shot = "close" },
		{ who = "npc", text = "It's a long drive over the bridges. Take your time.", emote = "point" },
	},
	kai_hop_progress = {
		{ who = "npc", text = "Jackpot City, way up north. Follow the highway off the island.", emote = "point", shot = "close" },
	},
	kai_hop_done = {
		{ who = "npc", text = "Ace called. He says the shell is working already.", emote = "laugh", shot = "close" },
	},
-- MX QUESTS END
-- CITY2 CODE QUESTS BEGIN (generated by [update 2 tree/city2/66_codequests.lua)
	piper_pop_offer = {
		{ who = "npc", text = "Festival day! I let forty little balloons loose on my field.", emote = "laugh", shot = "close" },
		{ who = "npc", text = "Pop every one before they drift off. Drive right through them!", emote = "point" },
	},
	piper_pop_progress = {
		{ who = "npc", text = "Forty balloons on the field, friend. Pop them all!", emote = "point", shot = "close" },
	},
	piper_pop_done = {
		{ who = "npc", text = "Forty pops! The kids will talk about that for weeks.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "My ferry balloon runs to the Spire now. Want a ride?", emote = "point" },
	},
	piper_ferry_offer = {
		{ who = "npc", text = "The ferry waits by the West Gate, low over the road.", emote = "point", shot = "close" },
		{ who = "npc", text = "Land on its deck and ride it up to the Spire!", emote = "cheer" },
	},
	piper_ferry_progress = {
		{ who = "npc", text = "Park on the ferry's deck. It carries you to the Spire.", emote = "point", shot = "close" },
	},
	piper_ferry_done = {
		{ who = "npc", text = "You rode her all the way up! Smooth as a cloud.", emote = "clap", shot = "close" },
	},
-- CITY2 CODE QUESTS END
-- CITY2 QUESTS BEGIN (generated by [update 2 tree/city2/65_quests.lua)
	-- PIPER, balloon pilot (City 2): sunny, calls you "friend"
	piper_hello = {
		{ who = "npc", text = "Balloons up, engines off. Best view in the bay, friend.", emote = "wave", shot = "close" },
		{ who = "npc", text = "Land on a deck, if that Roadster really flies.", emote = "point" },
	},
	piper_offer = {
		{ who = "npc", text = "Is that the Roadster everyone's chasing? It flies, doesn't it?", emote = "laugh", shot = "close" },
		{ who = "npc", text = "Hop my balloons, deck to deck, right up to the summit!", emote = "point" },
	},
	piper_progress = {
		{ who = "npc", text = "Five decks, friend. Start on the low one and keep climbing!", emote = "point", shot = "close" },
	},
	piper_done = {
		{ who = "npc", text = "All five! My passengers scream on the second one.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "There's a road up that mountain too. Fancy a race?", emote = "laugh" },
	},
	piper_summit_offer = {
		{ who = "npc", text = "My spare burner is up on the summit pad. Weather's turning.", emote = "think", shot = "close" },
		{ who = "npc", text = "Get up the mountain road before the clock runs out!", emote = "point" },
	},
	piper_summit_progress = {
		{ who = "npc", text = "Up the switchbacks to the round pad on top. Hurry!", emote = "point", shot = "close" },
	},
	piper_summit_done = {
		{ who = "npc", text = "You made the summit! Nobody drives that road so fast.", emote = "clap", shot = "close" },
	},
	-- ARIA, Spire keeper (City 2): calm, proud of her city
	aria_hello = {
		{ who = "npc", text = "Welcome to Aero City. The Spire sees everything from here.", emote = "hello", shot = "close" },
		{ who = "npc", text = "Drive the ramp up to the deck. Mind the open side.", emote = "point" },
	},
	aria_offer = {
		{ who = "npc", text = "They say your Roadster flies. The Spire is where you prove it.", emote = "think", shot = "close" },
		{ who = "npc", text = "Thread my rings round the needle, all the way up!", emote = "point" },
	},
	aria_progress = {
		{ who = "npc", text = "Eight rings round the Spire, the last one on the deck.", emote = "point", shot = "close" },
	},
	aria_done = {
		{ who = "npc", text = "Clean through all eight. The Boss never came close.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Now look up. That ring road is the Halo.", emote = "point" },
	},
	aria_halo_offer = {
		{ who = "npc", text = "The Halo runs right round the city, up on its piers.", emote = "point", shot = "close" },
		{ who = "npc", text = "One lap, through every ring, before my timer ends!", emote = "cheer" },
	},
	aria_halo_progress = {
		{ who = "npc", text = "Take a skyway up and lap the Halo. Six rings!", emote = "point", shot = "close" },
	},
	aria_halo_done = {
		{ who = "npc", text = "A full lap! The whole city watched you go round.", emote = "clap", shot = "close" },
	},
	-- ZED, charge attendant (City 2): laid back, a bit of a techie
	zed_hello = {
		{ who = "npc", text = "Chargers are free today. Your Roadster drinks a lot, huh?", emote = "wave", shot = "close" },
		{ who = "npc", text = "The ramp goes over the roof. Don't tell my manager.", emote = "laugh" },
	},
	zed_offer = {
		{ who = "npc", text = "Kenji's garage back in town ran flat. He needs this power cell.", emote = "think", shot = "close" },
		{ who = "npc", text = "Through the tunnel, up his ramp, fast as you can!", emote = "point" },
	},
	zed_progress = {
		{ who = "npc", text = "Kenji, top of the parking garage downtown. Clock's running!", emote = "point", shot = "close" },
	},
	kenji_charge = {
		{ who = "npc", text = "A power cell from Zed? You crossed the whole bay for me!", emote = "cheer", shot = "close" },
		{ who = "npc", text = "The lifts work again. I owe you both.", emote = "happy" },
	},
	zed_done = {
		{ who = "npc", text = "Kenji called. The lights are back on at his garage!", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Careful, the cops saw you carry it through the tunnel.", emote = "think" },
	},
	zed_escape_offer = {
		{ who = "npc", text = "Bad news. The cops followed you back across the bridge.", emote = "confused", shot = "close" },
		{ who = "npc", text = "Lose them out here. Two minutes and they give up!", emote = "point" },
	},
	zed_escape_progress = {
		{ who = "npc", text = "Keep moving! They can't follow you forever.", emote = "point", shot = "close" },
	},
	zed_escape_done = {
		{ who = "npc", text = "Gone! They're back on the highway, empty handed.", emote = "laugh", shot = "close" },
		{ who = "npc", text = "You're welcome at my chargers any time.", emote = "wave" },
	},
-- CITY2 QUESTS END
	-- ROSA, mechanic: practical, calls you "rookie", hides the Roadster in her shop
	rosa_hello = {
		{ who = "npc", text = "Keep that Roadster under a tarp, rookie. Everyone's looking for it.", emote = "wave", shot = "close" },
		{ who = "npc", text = "The cops want it. The Boss wants it more. Way more.", emote = "shrug" },
	},
	rosa_offer = {
		{ who = "npc", text = "So you're the one who took The Boss's Roadster. Bold move!", emote = "laugh", shot = "close" },
		{ who = "npc", text = "Cops are on every road, so skip them. Hop my pads, grab every token!", emote = "point" },
	},
	rosa_progress = {
		{ who = "npc", text = "Pads out back, rookie. Tap FLY, short hops, no roads!", emote = "point", shot = "close" },
	},
	rosa_done = {
		{ who = "npc", text = "Look at you flying! The Boss never flew it that well.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Sal at the corner shop hears every rumour. Go say hi.", emote = "point" },
	},
	rosa_groceries = {
		{ who = "npc", text = "The Boss's men were asking about me? Thanks for the warning!", emote = "think", shot = "close" },
		{ who = "npc", text = "With clipboards, Sal says? Terrifying. I'll hide the spare parts.", emote = "laugh" },
	},

	-- SAL, shopkeeper: chatty grandpa, hears everything first
	sal_hello = {
		{ who = "npc", text = "A stolen Roadster in my bay? I need all the gossip!", emote = "wave", shot = "close" },
		{ who = "npc", text = "Rosa at the tuning shop helps runaway drivers, I hear.", emote = "point" },
	},
	sal_offer = {
		{ who = "npc", text = "The Boss's men came in asking who fixes fast cars.", emote = "think", shot = "close" },
		{ who = "npc", text = "That's Rosa at the tuning shop! Warn her before they find her!", emote = "point" },
	},
	sal_progress = {
		{ who = "npc", text = "Rosa, by Home! Warn her before The Boss's men get there!", emote = "point", shot = "close" },
	},
	sal_done = {
		{ who = "npc", text = "Rosa's safe? Wonderful. The Boss can buy his own gossip.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Half the bay wants a word with you now. Popular!", emote = "laugh" }, -- (was "Vix at the stunt park wants to see those jets.": another arc's person, 2026-11-07)
	},

	-- THEO, cafe owner: warm, everything is about coffee (the dock arc's first, 2026-11-07: HOT COFFEE; PIER LIGHT ends at him)
	theo_hello = { -- (never heard since 2026-11-07: his quest is always on offer or on its cooldown)
		{ who = "npc", text = "Everyone's talking about the Roadster heist. Biggest news since my new muffins.", emote = "wave", shot = "close" },
		{ who = "npc", text = "Coffee's on the house while The Boss's men aren't looking.", emote = "laugh" },
	},
	theo_offer = {
		{ who = "npc", text = "Marv's been out on his boat since dawn. Not one cup of coffee!", emote = "think", shot = "close" },
		{ who = "npc", text = "Rush him this pot down the coast, before it goes cold!", emote = "point" },
	},
	theo_progress = {
		{ who = "npc", text = "The fish market, east along the coast! Cold coffee is a crime.", emote = "point", shot = "close" },
	},
	theo_done = {
		{ who = "npc", text = "Marv says it was still hot? Fastest delivery this pier has ever seen.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Your coffee's on the house. Forever. Well, today.", emote = "laugh" },
	},
	theo_lantern = { -- (PIER LIGHT's arrival: IRIS's lantern reaches the pier)
		{ who = "npc", text = "Iris's lantern! The boats will find the pier tonight.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "With the police on your tail the whole way? Legendary.", emote = "laugh" },
	},

	-- MARV, fisherman: slow, salty sea talk (the dock arc's second, 2026-11-07: FRESH CATCH)
	marv_hello = { -- (before HOT COFFEE: the one before his in the arc)
		{ who = "npc", text = "Saw The Boss on telly, shouting at a seagull. Poor seagull.", emote = "laugh", shot = "close" },
		{ who = "npc", text = "Theo at the pier cafe owes me a coffee. Start there.", emote = "point" },
	},
	marv_coffee = { -- (HOT COFFEE's arrival)
		{ who = "npc", text = "Theo's coffee, still steaming? You drive faster than the tide.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "That warms an old sailor right through.", emote = "happy" },
	},
	marv_offer = {
		{ who = "npc", text = "Iris up the lighthouse hasn't had fresh fish all week.", emote = "think", shot = "close" },
		{ who = "npc", text = "The sea took her stairs again. Hop the old pads up to her deck.", emote = "point" },
	},
	marv_progress = {
		{ who = "npc", text = "Pads round the lighthouse, up and up. Hop light, land soft, stay dry.", emote = "point", shot = "close" },
	},
	marv_done = {
		{ who = "npc", text = "Iris got her fish? Then the lighthouse will keep an eye out for you.", emote = "nod", shot = "close" },
		{ who = "npc", text = "Not a fish dropped. You'd make a fine smuggler. Of fish.", emote = "laugh" },
	},

	-- IRIS, lighthouse keeper: calm, a little poetic (the dock arc's third, 2026-11-07: PIER LIGHT)
	iris_hello = { -- (before FRESH CATCH: the one before hers in the arc)
		{ who = "npc", text = "From up here, every police light looks like a tiny firefly.", emote = "wave", shot = "close" },
		{ who = "npc", text = "Marv at the fish market sends my supplies up. Ask him.", emote = "point" },
	},
	iris_fish = { -- (FRESH CATCH's arrival)
		{ who = "npc", text = "Fresh fish, all the way up here? You fly like a gull.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Then you're just the one I've been watching for.", emote = "think" },
	},
	iris_offer = {
		{ who = "npc", text = "The pier light went out. Theo's boats can't find their way home.", emote = "think", shot = "close" },
		{ who = "npc", text = "Take him my spare lantern. Quickly now, before dark.", emote = "point" },
		{ who = "npc", text = "Oh dear. Blue lights below. They saw you climb up here.", emote = "think" },
	},
	iris_progress = {
		{ who = "npc", text = "West along the coast to Theo's pier. Keep the lantern lit, keep moving!", emote = "point", shot = "close" },
	},
	iris_done = {
		{ who = "npc", text = "I watched it all from up here. Fireflies chasing a comet.", emote = "happy", shot = "close" },
		{ who = "npc", text = "The pier is lit, and every boat came home. Thank you.", emote = "nod" },
	},

	-- VIX, stunt coach: hype, all caps energy
	vix_hello = { -- (never heard since the arcs, 2026-11-07: her quest is always on offer or on its cooldown)
		{ who = "npc", text = "Stole it AND flew it off the stage? Legendary! Love it!", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Need a stunt coach? You know where to find me!", emote = "point" }, -- (was "Sal at the corner shop has news for you first.")
	},
	vix_offer = {
		{ who = "npc", text = "Those jets aren't The Boss's work. My friend Nova designed them!", emote = "point", shot = "close" },
		{ who = "npc", text = "He claims he invented sandwiches too! Find Nova's platform over the park.", emote = "laugh" },
	},
	vix_progress = {
		{ who = "npc", text = "Look up! Nova's platform, right over the park!", emote = "point", shot = "close" },
	},
	vix_done = {
		{ who = "npc", text = "Nova says you fly her jets better than The Boss ever could!", emote = "cheer", shot = "close" },
	},

	-- NOVA, jet engineer: techy, quick, counts everything; really designed the jets
	nova_hello = {
		{ who = "npc", text = "I build jets. Somebody else signs his name on them.", emote = "shrug", shot = "close" },
		{ who = "npc", text = "Vix sends me the good pilots. Talk to Vix first.", emote = "point" },
	},
	nova_meet = {
		{ who = "npc", text = "My jets! The Boss put his name on my design. Classic Boss.", emote = "disagree", shot = "close" },
		{ who = "npc", text = "Ninety-nine percent my genius, one percent his sticker. You fly them well!", emote = "laugh" },
	},
	nova_offer = {
		{ who = "npc", text = "The Boss built a private test course in the clouds. Ten rings.", emote = "point", shot = "close" },
		{ who = "npc", text = "He holds the record, with MY jets. Beat it and watch him turn purple!", emote = "cheer" },
		{ who = "npc", text = "I topped up your jets. Up there they won't run dry!", emote = "point" },
	},
	nova_progress = {
		{ who = "npc", text = "Next ring, pilot! In order, through the middle, beat that clock!", emote = "point", shot = "close" },
	},
	nova_done = {
		{ who = "npc", text = "New record! The Boss is going to throw his trophy in a lake.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Record logged, jets tuned. Go show off to the whole bay!", emote = "point" }, -- (was "Juno the painter wants a peek at his Sky Deck. Go see her.", 2026-11-07)
	},

	-- JUNO, street painter: artsy, sees colour in everything, paints The Boss very unflatteringly
	juno_hello = { -- (never heard since the arcs, 2026-11-07: her quest is always on offer or on its cooldown)
		{ who = "npc", text = "I'm painting The Boss with a tiny mustache. Very accurate.", emote = "laugh", shot = "close" },
		{ who = "npc", text = "Hold still. You'd look great in my next mural!", emote = "think" }, -- (was "Nova the engineer knows how those jets really work. Find her first.")
	},
	juno_offer = {
		{ who = "npc", text = "The Boss's lair is the Sky Deck. I need it for my mural!", emote = "think", shot = "close" },
		{ who = "npc", text = "Drive up the tall tower at your ping, then hop the platforms. Grab every token!", emote = "point" },
	},
	juno_progress = {
		{ who = "npc", text = "Up the tall tower at your ping first, then hop the platforms to the Sky Deck!", emote = "point", shot = "close" },
	},
	juno_done = {
		{ who = "npc", text = "Gold statues of himself? Ten of them? This mural paints itself!", emote = "laugh", shot = "close" },
		{ who = "npc", text = "The Boss's assistant Skye is fed up with him. She might help you.", emote = "point" },
	},

	-- SKYE, The Boss's fed-up assistant: dry, overworked, secretly on your side
	skye_hello = {
		{ who = "npc", text = "Welcome to the Sky Deck. His ego takes up most of it.", emote = "shrug", shot = "close" },
		{ who = "npc", text = "Juno the street painter wants a word with you first.", emote = "point" },
	},
	skye_offer = {
		{ who = "npc", text = "I fetch his coffee, he takes the credit. His gala is for investors.", emote = "disagree", shot = "close" },
		{ who = "npc", text = "He's selling them Roadster-catching drones! Take his plans to Ms. Vale.", emote = "point" },
		{ who = "npc", text = "Uh oh. His security just called the cops on you. Go!", emote = "think" },
	},
	skye_progress = {
		{ who = "npc", text = "Penthouse roof, tallest tower uptown! Shake those cops on the way!", emote = "point", shot = "close" },
	},
	skye_done = {
		{ who = "npc", text = "Ms. Vale cancelled her cheque. He's sulking in a bubble bath.", emote = "laugh", shot = "close" },
		{ who = "npc", text = "Best day I've had in this job. Thank you.", emote = "nod" }, -- (was "Bad news though. He ordered something to Big Ray's yard.", 2026-11-07)
	},

	-- MS. VALE, tycoon: posh, very polite (THE GALA's target; her own arc since 2026-11-07: OPENING NIGHT)
	vale_hello = { -- (never heard since 2026-11-07: her quest is always on offer or on its cooldown)
		{ who = "npc", text = "A roadster on my roof. How delightfully unexpected, dear.", emote = "nod", shot = "close" },
		{ who = "npc", text = "Everyone wants my money. The Boss most of all.", emote = "shrug" },
	},
	vale_invite = {
		{ who = "npc", text = "Drone plans to catch one little car? With MY money? Absolutely not.", emote = "disagree", shot = "close" },
		{ who = "npc", text = "Tell Skye thank you. And do wipe your tyres, dear.", emote = "laugh" },
	},
	vale_offer = { -- (2026-11-07: all ten of the park's rings; was "through the big ring over the mega jump")
		{ who = "npc", text = "I bought the new Sky Park, dear. A lady needs a hobby.", emote = "nod", shot = "close" },
		{ who = "npc", text = "Open it in style: through all ten of its rings. Quickly!", emote = "point" },
	},
	vale_progress = {
		{ who = "npc", text = "The Sky Park, just north of here. All ten rings, dear!", emote = "point", shot = "close" },
	},
	vale_done = {
		{ who = "npc", text = "All ten rings! The papers call it the opening of the year.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "My investors are delighted. The Boss, I'm told, is not.", emote = "laugh" },
	},

	-- BIG RAY, foreman: loud, cheerful, construction talk
	ray_hello = { -- (never heard since the arcs, 2026-11-07: one of his quests is always on offer or on its cooldown)
		{ who = "npc", text = "HARD HATS ON! Oh, it's the famous car thief. Carry on!", emote = "wave", shot = "close" },
		{ who = "npc", text = "Mind the forklifts, champ. They don't brake for anyone!", emote = "point" }, -- (was "Skye on the Sky Deck called me. Talk to her, champ.")
	},
	ray_offer = {
		{ who = "npc", text = "The Boss ordered a CAR CRUSHER to my yard! For your Roadster!", emote = "point", shot = "close" },
		{ who = "npc", text = "We can stop it! Grab its control chips off my containers, quick!", emote = "cheer" },
	},
	ray_progress = {
		{ who = "npc", text = "Chips on the containers, tanks and gantry! Hustle, champ!", emote = "point", shot = "close" },
	},
	ray_done = {
		{ who = "npc", text = "No chips, no crushing! I'll use it to squash soda cans instead.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Uh oh. The Boss just heard who wrecked his crusher.", emote = "think" },
	},
	ray_escape_offer = {
		{ who = "npc", text = "He's furious, champ! His cops are heading here right now!", emote = "point", shot = "close" },
		{ who = "npc", text = "Lose them for two whole minutes. Keep moving, never stop!", emote = "cheer" },
	},
	ray_escape_progress = {
		{ who = "npc", text = "Keep moving, champ! Two minutes and they'll give up!", emote = "point", shot = "close" },
	},
	ray_escape_done = {
		{ who = "npc", text = "You lost them all! No cop keeps up with a Roadster.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Drop by the yard anytime, champ. Hard hats optional!", emote = "wave" }, -- (was "Hank the ranger saw trucks heading to the forest. Suspicious!", 2026-11-07)
	},

	-- HANK, ranger: folksy, nature lover
	hank_hello = { -- (never heard since the arcs, 2026-11-07: his quest is always on offer or on its cooldown)
		{ who = "npc", text = "Howdy. Even the owls are gossiping about that Roadster.", emote = "wave", shot = "close" },
		{ who = "npc", text = "Mind the trails, now. The deer have right of way.", emote = "point" }, -- (was "Big Ray down at the yard needs a hand first.")
	},
	hank_offer = {
		{ who = "npc", text = "The Boss's convoy is rolling through my forest. Noisy fellas.", emote = "think", shot = "close" },
		{ who = "npc", text = "Climb the fire tower and see where they're headed. Quick as a squirrel!", emote = "point" },
	},
	hank_progress = {
		{ who = "npc", text = "Fire tower, up in the trees. Go on now!", emote = "point", shot = "close" },
	},
	hank_done = {
		{ who = "npc", text = "Heading downtown, are they? After something at the club, I bet.", emote = "nod", shot = "close" },
		{ who = "npc", text = "Thank you kindly, partner. Now the owls can get some sleep.", emote = "salute" }, -- (was "Dex on the club door knows what. Ask him.", 2026-11-07)
	},

	-- DEX, club door: cool, few words
	dex_hello = { -- (never heard since the arcs, 2026-11-07: his quest is always on offer or on its cooldown)
		{ who = "npc", text = "The Boss tried to get in last week. Not on the list.", emote = "shrug", shot = "close" },
		{ who = "npc", text = "You're not on the list either. Yet.", emote = "shrug" }, -- (was "Hank the ranger is watching the forest. See him first.")
	},
	dex_offer = {
		{ who = "npc", text = "The Roadster has a spare key. The Boss wants it back.", emote = "think", shot = "close" },
		{ who = "npc", text = "Kenji, garage roof. Get there before The Boss's limo does.", emote = "point" },
	},
	dex_progress = {
		{ who = "npc", text = "Key. Kenji. Garage roof. Go.", emote = "point", shot = "close" },
	},
	dex_done = {
		{ who = "npc", text = "Got the key? Nice. Kenji knows where it has to go.", emote = "nod", shot = "close" },
	},

	-- KENJI, valet: fast, polite (SPARE KEY's target; KEY RUN's giver since 2026-11-06)
	kenji_hello = {
		{ who = "npc", text = "A thousand cars parked, never one this famous. Wow, that paint!", emote = "wave", shot = "close" },
		{ who = "npc", text = "Dex at the club door might need you first.", emote = "point" },
	},
	kenji_vip = {
		{ who = "npc", text = "The spare key! Hold on, The Boss's limo just pulled in.", emote = "point", shot = "close" },
		{ who = "npc", text = "Uh oh. That key can't stay here, so listen close!", emote = "think" },
	},
	kenji_offer = {
		{ who = "npc", text = "His limo driver called the cops! They want that key back.", emote = "point", shot = "close" },
		{ who = "npc", text = "Take it to Margo at the showroom. Don't get caught!", emote = "cheer" },
	},
	kenji_progress = {
		{ who = "npc", text = "The showroom, fast! Margo's waiting for that key!", emote = "point", shot = "close" },
	},
	kenji_done = {
		{ who = "npc", text = "Margo got the key? You park faster than any valet!", emote = "cheer", shot = "close" },
	},

	-- MARGO, showroom dealer: salesy, calls everyone "darling"; it was HER showroom
	margo_hello = {
		{ who = "npc", text = "My showroom's shiny star, stolen right off the stage. Hmph.", emote = "disagree", shot = "close" },
		{ who = "npc", text = "Kenji the valet has something of mine, darling.", emote = "point" },
	},
	margo_key = {
		{ who = "npc", text = "My spare key! You outran the whole force, darling!", emote = "cheer", shot = "close" },
		{ who = "npc", text = "And now, darling, I have a little plan.", emote = "point" },
	},
	margo_offer = {
		{ who = "npc", text = "It was MY showroom, darling! You made me look terrible.", emote = "disagree", shot = "close" },
		{ who = "npc", text = "Park it on the tallest tower uptown, and I'll call it a test drive!", emote = "point" },
	},
	margo_progress = {
		{ who = "npc", text = "Tallest tower uptown, straight up the wall. Make it look planned!", emote = "point", shot = "close" },
	},
	margo_done = {
		{ who = "npc", text = "Sold! Everyone thinks it was a test drive. I'm a genius, darling.", emote = "cheer", shot = "close" },
	},
	-- (MARGO's THE BOSS lines: not played since 2026-11-07, that quest is folded into THE BOSS's first talk; kept for a return)
	margo_boss_offer = {
		{ who = "npc", text = "The Boss wants to meet you. On the Sky Deck. Alone.", emote = "think", shot = "close" },
		{ who = "npc", text = "A trap? Probably! But he'll talk your ear off first. Go, darling.", emote = "point" },
	},
	margo_boss_progress = {
		{ who = "npc", text = "Up to the Sky Deck, darling. He hates waiting almost as much as losing.", emote = "point", shot = "close" },
	},
	margo_boss_done = {
		{ who = "npc", text = "You met The Boss and lived? My showroom is famous now, darling!", emote = "cheer", shot = "close" },
	},

	-- THE BOSS, inventor: vain, theatrical cartoon villain, never cruel
	boss_hello = {
		{ who = "npc", text = "Who let you on my Sky Deck? Did Margo set this up?", emote = "confused", shot = "close" },
		{ who = "npc", text = "No? Then shoo! Come back when you have an appointment!", emote = "disagree" },
	},
	-- (since 2026-11-07 his first talk, before the GETAWAY offer: GETAWAY's convo.intro; it was MARGO's THE BOSS's arrival)
	boss_meet = {
		{ who = "npc", text = "So YOU took my Roadster! My brilliant, beautiful, me-invented Roadster!", emote = "disagree", shot = "close" },
		{ who = "npc", text = "And don't you dare say Nova built the jets. Details!", emote = "shrug" },
		{ who = "npc", text = "Now then. I have a CHALLENGE for you.", emote = "point" },
	},
	boss_offer = {
		{ who = "npc", text = "My police are coming for you. Every last one of them!", emote = "point", shot = "close" },
		{ who = "npc", text = "Stay ahead of them for ten whole minutes. Get caught? MINE!", emote = "laugh" },
	},
	boss_progress = {
		{ who = "npc", text = "Still here? Keep driving! My police never get tired!", emote = "point", shot = "close" },
	},
	-- (the ending call when the ten minutes are up, and what he says while the 24 h run out)
	boss_done = {
		{ who = "npc", text = "Ten whole minutes and nobody caught you? Impossible!", emote = "disagree", shot = "close" },
		{ who = "npc", text = "Fine. Keep my Roadster. For today.", emote = "shrug" },
		{ who = "npc", text = "Come back in 24 hours. Same challenge, and I won't lose twice!", emote = "point" },
	},
}

-- Repeats (DESIGN.md): a repeat clear pays share x reward, once per cooldown s per mission (server clock, saved); a
-- mission's own `cooldown` replaces it (GETAWAY: 24 h).
-- Rules.Repeat is this same table; Rules.payout() is the one formula.
-- 2026-11-21 (user: "make story quests give triple the amount of money"): every story quest's `reward` above is three times
-- what it was (the 25 with a giver: $600 .. $5,000 -> $1,800 .. $15,000; all first clears $46,900 -> $140,700). A repeat is
-- still `share` of the reward, so it tripled with it (the coordinator kept the share: the user said the quests, and the card
-- shows the same share). THE BANK JOB (no giver; the user's own "5k every 15 min" then; their $25,000 every 30 minutes since
-- later on 2026-11-21, Shared/BankHeist) is not a story quest and was not changed.
Config.Repeat = { share = 0.25, cooldown = 600 }

return Config
