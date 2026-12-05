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
-- People: id -> { name, role, spot (Places.Spots id), color (name tag / accents) }
-- Missions: id -> { giver, kind = "tokens" | "rings" | "talk" | "reach" | "escape" | "deliver", course? (Places.Courses
--   id), target? (person id), zone? (Places.Zones id), time? (s, nil = untimed), reward (first clear, $), after? (mission
--   id that must be done first), title (HUD word), icon (MapIcons name), iconAlt? (the MapIcons name drawn until MAP
--   has `icon`), convo = { offer, progress, done, arrive?, ending? } }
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
--   fullJets = true: FLY never runs out while this mission is active (MissionService sets the TutorialFly player
--   attribute, which DriveController and VehicleService already honour; cleared however the mission ends).
-- One linear chain: every mission after the first needs the one before it (`after`), in Config.Order.
-- Hello: person id -> convo key, when nothing else applies (target-only people, locked givers: their Hello hints who
--   to see first, i.e. the giver of the mission before theirs)
-- Convos: key -> { { who = "npc" | <person id>, text, emote?, shot? }, ... }  (1-4 lines, ~6-14 words)
--   Only NPCs talk: no "player" lines (user, 2026-11-06: "for your player dont have dialogue actually only npcs").
--   emote = a Cast.Emotes name (wave, point, cheer, laugh, shrug, nod, think, hello, salute, clap, happy, beckon,
--   confused, disagree).
-- Rewards total 28,900 for the sixteen first clears; none above $20k (user: "no quest should go above $20k MAX").

local C3 = Color3.fromRGB

local Config = {}

Config.People = {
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
	boss = { name = "THE BOSS", role = "Inventor", spot = "spot_boss", color = C3(255, 205, 60) },
}

-- The chain, in story order (each needs the one before; also the order a giver's missions are offered in).
-- (2026-11-06, user: "for the pier quests anyways put them as a later quest since its kind of hard to get to": ROADBLOCKS
-- and HARBOUR HOPS moved from 3-4 to just after SKYLINE; Iris's roadblock map and Marv's water route lead into the
-- police chases that start at THE GALA)
Config.Order = {
	"firstflight", "groceries", "meetnova", "cloudring", "skyline", "delivery", "harbour",
	"highsociety", "yard", "losethem", "overlook", "vip", "keyrun", "testdrive", "meetboss", "getaway",
}

Config.Missions = {
	firstflight = { giver = "rosa", kind = "tokens", course = "course_firstflight", reward = 1000, title = "FIRST FLIGHT", icon = "m_firstflight",
		convo = { offer = "rosa_offer", progress = "rosa_progress", done = "rosa_done" } },
	groceries = { giver = "sal", kind = "talk", target = "rosa", time = 120, reward = 800, after = "firstflight", title = "TIP-OFF", icon = "m_tipoff",
		convo = { offer = "sal_offer", progress = "sal_progress", arrive = "rosa_groceries", done = "sal_done" } },
	delivery = { giver = "theo", kind = "talk", target = "iris", time = 150, reward = 1200, after = "skyline", title = "ROADBLOCKS", icon = "m_roadblock",
		convo = { offer = "theo_offer", progress = "theo_progress", arrive = "iris_delivery", done = "theo_done" } },
	harbour = { giver = "marv", kind = "tokens", course = "course_harbour", reward = 2000, after = "delivery", title = "HARBOUR HOPS", icon = "m_harbour",
		convo = { offer = "marv_offer", progress = "marv_progress", done = "marv_done" } },
	meetnova = { giver = "vix", kind = "talk", target = "nova", reward = 600, after = "groceries", title = "THE ENGINEER", icon = "m_engineer",
		convo = { offer = "vix_offer", progress = "vix_progress", arrive = "nova_meet", done = "vix_done" } },
	cloudring = { giver = "nova", kind = "rings", course = "course_cloudring", time = 120, fullJets = true, reward = 3000, after = "meetnova", title = "CLOUD RINGS", icon = "m_cloudring",
		convo = { offer = "nova_offer", progress = "nova_progress", done = "nova_done" } },
	-- (its ping: Places course_skyline.approach, the foot of the tower's east wall; user, 2026-11-06: "Drive up tower I")
	skyline = { giver = "juno", kind = "tokens", course = "course_skyline", reward = 2500, after = "cloudring", title = "SKYLINE", icon = "m_skyline",
		convo = { offer = "juno_offer", progress = "juno_progress", done = "juno_done" } },
	-- (a DELIVER since 2026-11-06: Skye's drone plans to Ms. Vale, The Boss's security on your tail)
	highsociety = { giver = "skye", kind = "deliver", target = "vale", time = 150, reward = 2500, after = "harbour", title = "THE GALA", icon = "m_gala",
		chase = { from = 0, to = 2, every = 40, grace = 15 },
		convo = { offer = "skye_offer", progress = "skye_progress", arrive = "vale_invite", done = "skye_done" } },
	yard = { giver = "ray", kind = "tokens", course = "course_yard", time = 150, reward = 1500, after = "highsociety", title = "CRUSHER", icon = "m_crusher",
		convo = { offer = "ray_offer", progress = "ray_progress", done = "ray_done" } },
	-- an ESCAPE (2026-11-06): The Boss heard who wrecked his crusher
	losethem = { giver = "ray", kind = "escape", escape = 120, reward = 2000, after = "yard", title = "LOSE THEM", icon = "m_escape", iconAlt = "m_getaway",
		chase = { from = 1, to = 3, every = 40, grace = 8 },
		convo = { offer = "ray_escape_offer", progress = "ray_escape_progress", done = "ray_escape_done" } },
	overlook = { giver = "hank", kind = "reach", zone = "zone_overlook", time = 120, reward = 1200, after = "losethem", title = "LOOKOUT", icon = "m_lookout",
		convo = { offer = "hank_offer", progress = "hank_progress", done = "hank_done" } },
	vip = { giver = "dex", kind = "talk", target = "kenji", time = 90, reward = 800, after = "overlook", title = "SPARE KEY", icon = "m_key",
		convo = { offer = "dex_offer", progress = "dex_progress", arrive = "kenji_vip", done = "dex_done" } },
	-- a DELIVER (2026-11-06): Kenji hands over the spare key for Margo; The Boss's limo called the cops
	keyrun = { giver = "kenji", kind = "deliver", target = "margo", time = 120, reward = 1500, after = "vip", title = "KEY RUN", icon = "m_key",
		chase = { from = 2, to = 4, every = 30, grace = 8 },
		convo = { offer = "kenji_offer", progress = "kenji_progress", arrive = "margo_key", done = "kenji_done" } },
	testdrive = { giver = "margo", kind = "reach", zone = "zone_penthouse", time = 100, reward = 1800, after = "keyrun", title = "TEST DRIVE", icon = "m_testdrive",
		convo = { offer = "margo_offer", progress = "margo_progress", done = "margo_done" } },
	meetboss = { giver = "margo", kind = "talk", target = "boss", reward = 1500, after = "testdrive", title = "THE BOSS", icon = "m_boss",
		convo = { offer = "margo_boss_offer", progress = "margo_boss_progress", arrive = "boss_meet", done = "margo_boss_done" } },
	-- Sky Deck (y 300) to the Home lot: 1,452 studs by road + the drop (RoadNetwork.route), ~30 s for a stock car at a
	-- steady 80 studs/s. A DELIVER under The Boss's police since 2026-11-06, no time limit (the cops are the clock;
	-- it was 50 s with no police)
	getaway = { giver = "boss", kind = "deliver", zone = "zone_home", reward = 5000, after = "meetboss", title = "GETAWAY", icon = "m_getaway",
		chase = { from = 3, to = 5, every = 20, grace = 8 },
		convo = { offer = "boss_offer", progress = "boss_progress", done = "boss_done", ending = "boss_done" } },
}

Config.Hello = {
	rosa = "rosa_hello", theo = "theo_hello", marv = "marv_hello", iris = "iris_hello", dex = "dex_hello",
	kenji = "kenji_hello", margo = "margo_hello", sal = "sal_hello", juno = "juno_hello", ray = "ray_hello",
	vix = "vix_hello", hank = "hank_hello", vale = "vale_hello", skye = "skye_hello", nova = "nova_hello",
	boss = "boss_hello",
}

-- who: "npc" = the person you are talking to, or another person's id (never "player": only NPCs talk).
Config.Convos = {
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
		{ who = "npc", text = "Vix at the stunt park wants to see those jets.", emote = "point" },
	},

	-- THEO, cafe owner: warm, everything is about coffee
	theo_hello = {
		{ who = "npc", text = "Everyone's talking about the Roadster heist. Biggest news since my new muffins.", emote = "wave", shot = "close" },
		{ who = "npc", text = "Juno the street painter could use you first.", emote = "point" },
	},
	theo_offer = {
		{ who = "npc", text = "Iris up the lighthouse sees every police roadblock in the bay.", emote = "think", shot = "close" },
		{ who = "npc", text = "She'll even help a car thief, if they bring soup. Fly it up hot!", emote = "point" },
	},
	theo_progress = {
		{ who = "npc", text = "The lighthouse deck, up top! Soup first, roadblocks second.", emote = "point", shot = "close" },
	},
	theo_done = {
		{ who = "npc", text = "Iris mapped every roadblock? Then you're one step ahead. Coffee's free!", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Marv at the fish market knows the sneaky harbour way.", emote = "point" },
	},

	-- MARV, fisherman: slow, salty sea talk
	marv_hello = {
		{ who = "npc", text = "Saw The Boss on telly, shouting at a seagull. Poor seagull.", emote = "laugh", shot = "close" },
		{ who = "npc", text = "Theo at the pier cafe sends me his friends. Start there.", emote = "point" },
	},
	marv_offer = {
		{ who = "npc", text = "Cops watch every dock road. But nobody watches the water.", emote = "think", shot = "close" },
		{ who = "npc", text = "Roadsters don't float, but they hop! Grab the tokens on my lighthouse pads.", emote = "point" },
	},
	marv_progress = {
		{ who = "npc", text = "Pads over the harbour. Hop light, land soft, stay dry.", emote = "point", shot = "close" },
	},
	marv_done = {
		{ who = "npc", text = "Not one cop spotted you! You'd make a fine smuggler. Of fish.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "The Boss's assistant Skye is fed up. She might help you.", emote = "point" },
	},

	-- IRIS, lighthouse keeper: calm, a little poetic (a target only)
	iris_hello = {
		{ who = "npc", text = "From up here, every police light looks like a tiny firefly.", emote = "wave", shot = "close" },
		{ who = "npc", text = "Roadblocks every day lately. The Boss keeps calling in more.", emote = "nod" },
	},
	iris_delivery = {
		{ who = "npc", text = "Theo's soup! And you flew it up. You must be the thief.", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Roadblocks on every main road. Stay off them and stay high.", emote = "point" },
	},

	-- VIX, stunt coach: hype, all caps energy
	vix_hello = {
		{ who = "npc", text = "Stole it AND flew it off the stage? Legendary! Love it!", emote = "cheer", shot = "close" },
		{ who = "npc", text = "Sal at the corner shop has news for you first.", emote = "point" },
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
		{ who = "npc", text = "Juno the painter wants a peek at his Sky Deck. Go see her.", emote = "point" },
	},

	-- JUNO, street painter: artsy, sees colour in everything, paints The Boss very unflatteringly
	juno_hello = {
		{ who = "npc", text = "I'm painting The Boss with a tiny mustache. Very accurate.", emote = "laugh", shot = "close" },
		{ who = "npc", text = "Nova the engineer knows how those jets really work. Find her first.", emote = "point" },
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
		{ who = "npc", text = "Theo at the pier cafe knows a lighthouse keeper. Useful friend.", emote = "point" },
	},

	-- SKYE, The Boss's fed-up assistant: dry, overworked, secretly on your side
	skye_hello = {
		{ who = "npc", text = "Welcome to the Sky Deck. His ego takes up most of it.", emote = "shrug", shot = "close" },
		{ who = "npc", text = "Marv the fisherman wants a word with you first.", emote = "point" },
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
		{ who = "npc", text = "Bad news though. He ordered something to Big Ray's yard.", emote = "think" },
	},

	-- MS. VALE, tycoon: posh, very polite (a target only)
	vale_hello = {
		{ who = "npc", text = "A roadster on my roof. How delightfully unexpected, dear.", emote = "nod", shot = "close" },
		{ who = "npc", text = "Everyone wants my money. The Boss most of all.", emote = "shrug" },
	},
	vale_invite = {
		{ who = "npc", text = "Drone plans to catch one little car? With MY money? Absolutely not.", emote = "disagree", shot = "close" },
		{ who = "npc", text = "Tell Skye thank you. And do wipe your tyres, dear.", emote = "laugh" },
	},

	-- BIG RAY, foreman: loud, cheerful, construction talk
	ray_hello = {
		{ who = "npc", text = "HARD HATS ON! Oh, it's the famous car thief. Carry on!", emote = "wave", shot = "close" },
		{ who = "npc", text = "Skye on the Sky Deck called me. Talk to her, champ.", emote = "point" },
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
		{ who = "npc", text = "Hank the ranger saw trucks heading to the forest. Suspicious!", emote = "think" },
	},

	-- HANK, ranger: folksy, nature lover
	hank_hello = {
		{ who = "npc", text = "Howdy. Even the owls are gossiping about that Roadster.", emote = "wave", shot = "close" },
		{ who = "npc", text = "Big Ray down at the yard needs a hand first.", emote = "point" },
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
		{ who = "npc", text = "Dex on the club door knows what. Ask him.", emote = "point" },
	},

	-- DEX, club door: cool, few words
	dex_hello = {
		{ who = "npc", text = "The Boss tried to get in last week. Not on the list.", emote = "shrug", shot = "close" },
		{ who = "npc", text = "Hank the ranger is watching the forest. See him first.", emote = "point" },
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
		{ who = "npc", text = "Talk to me again, quick. That key can't stay here!", emote = "think" },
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
		{ who = "npc", text = "Now talk to me again. I have a little plan.", emote = "point" },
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
	boss_meet = {
		{ who = "npc", text = "So YOU took my Roadster! My brilliant, beautiful, me-invented Roadster!", emote = "disagree", shot = "close" },
		{ who = "npc", text = "And don't you dare say Nova built the jets. Details!", emote = "shrug" },
		{ who = "npc", text = "Talk to me again. I have a CHALLENGE for you.", emote = "point" },
	},
	boss_offer = {
		{ who = "npc", text = "My police are coming for you. All of them, right now!", emote = "point", shot = "close" },
		{ who = "npc", text = "Get it to the Home lot and keep it. Get caught? MINE!", emote = "laugh" },
	},
	boss_progress = {
		{ who = "npc", text = "Still here? My police are coming! Drive home, if you can!", emote = "point", shot = "close" },
	},
	boss_done = {
		{ who = "npc", text = "Impossible! Beaten by my own invention! And a little by Nova.", emote = "disagree", shot = "close" },
		{ who = "npc", text = "Keep it, for now. My NEXT Roadster will be even faster!", emote = "point" },
	},
}

-- Repeats (DESIGN.md): a repeat clear pays share x reward, once per cooldown s per mission (server clock, saved).
-- Rules.Repeat is this same table; Rules.payout() is the one formula.
Config.Repeat = { share = 0.25, cooldown = 600 }

return Config
