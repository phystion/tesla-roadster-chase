--!strict
-- Missions.Cast (heist copy, TALK agent): how each person of EMBER BAY looks and moves. Data, plus the one builder
-- that turns a row into a HumanoidDescription. Read by NpcController (builds them on each client) and TalkController.
-- Contract: heist/DESIGN.md (people ids = Missions.Config.People).
--
-- Looks: Roblox's "Robloxian 2.0" body (real arms, hands, boots) + a dynamic head with a real face + hair + clothes, all
-- catalog items, nothing uploaded, nothing bought: Players:CreateHumanoidModelFromDescription renders any catalog item
-- on a model. Clothes and hair are Roblox's own items, nearly all price-0 (they can't be taken down by another
-- creator); faces are Roblox's free heads plus Roblox-made heads, and the role hats, THE BOSS's tie and his slacks are
-- Roblox-made catalog items that cost Robux in the catalog (nobody buys them, they only show on these models).
-- Every id here was checked to build in Studio (port/TALK.md).
--   head        dynamic head asset id (the face)
--   hair, hat, face, neck, waist, back   rigid accessory ids (strings of ids, "a,b" for several)
--   layered     { { id, kind, order } } layered clothing (kind = Enum.AccessoryType name), inner first
--   tint        { [kind] = Color3 } shades that layered piece on these models (SurfaceAppearance.Color, set by
--               Cast.dress after a build; the catalog item itself is untouched)
--   shirt, pants   classic clothing ids (0 = none)
--   skin, torso, legs   body colours (torso / legs show only where no clothing covers them)
--   height, width  body scales (1 = default)
--   idle        a Cast.Idles style; extras = emotes they do now and then on their own
--   jaw         how far this head's mouth opens per JawDrop (faces differ)
--   gender      "f" | "m": their voice (TalkPanel.VOICE.pitch: every woman higher than every man, both a little over
--               the recordings; user, 2026-11-06: "slightly higher pitch use for girls and slightly lower pitch use for
--               guys", then "make girl npcs pitched higher then they are now and guy npcs should be pitched like the
--               girl ones are"; the same pitch for everyone in a group)
-- Animations: Roblox's OWN R15 animations only (the default Animate set, the catalog animation packs' idles, and the
-- Roblox-made catalog emotes' inner animation ids), all checked to load as R15 KeyframeSequences in Studio.
local Cast = {}

local C3 = Color3.fromRGB

-- The body every person has (Roblox "Robloxian 2.0"): real arms, hands with fingers, boots.
Cast.Body = { Torso = 27112025, LeftArm = 27112039, RightArm = 27112056, LeftLeg = 27112052, RightLeg = 27112068 }

-- Idle styles: main loops, alt plays once now and then (Roblox's own: the default R15 Animate idles and the catalog
-- animation packs' idles, Animation1 / Animation2 of each pack).
Cast.Idles = {
	default = { main = 507766388, alt = 507766666 }, -- Animate's idle (weight 9) and its look-around (weight 1)
	stylish = { main = 10921272275, alt = 10921273958 }, -- Stylish Animation Pack
	elder = { main = 10921101664, alt = 10921102574 }, -- Elder Animation Package
	superhero = { main = 10921288909, alt = 10921290167 }, -- Superhero Animation Pack
	knight = { main = 10921117521, alt = 10921118894 }, -- Knight Animation Package
	cartoony = { main = 10921071918, alt = 10921072875 }, -- Cartoony Animation Package
	rthro = { main = 10921259953, alt = 10921258489 }, -- Rthro Animation Package
	bubbly = { main = 10921054344, alt = 10921055107 }, -- Bubbly Animation Package
	robot = { main = 10921248039, alt = 10921248831 }, -- Robot Animation Pack
	toy = { main = 10921301576, alt = 10921302207 }, -- Toy Animation Pack
}

-- Emotes by name (Config.Convos `emote`). id = an R15 animation; hold = seconds before a looping clip fades out
-- (a one-shot plays to its end); speed = playback rate; face = a Cast.Faces preset while it plays.
Cast.Emotes = {
	wave = { id = 507770239, hold = 1.7, face = "smile" }, -- Animate's wave
	point = { id = 507770453, hold = 1.6 }, -- Animate's point
	cheer = { id = 507770677, face = "laugh" }, -- Animate's cheer
	laugh = { id = 507770818, hold = 2.2, face = "laugh" }, -- Animate's laugh
	shrug = { id = 10714374484, face = "shrug" }, -- catalog emote "Shrug" (3576968026)
	nod = { id = 10713954623, face = "smile" }, -- catalog emote "Agree" (4849487550)
	think = { id = 10714338461, hold = 2.6, face = "think" }, -- catalog emote "Tilt" (3360692915)
	hello = { id = 10714359093, face = "smile" }, -- catalog emote "Hello" (3576686446)
	salute = { id = 10714389988, face = "smile" }, -- catalog emote "Salute" (3360689775)
	clap = { id = 10713966026, hold = 2.2, face = "laugh" }, -- catalog emote "Applaud" (5915779043)
	happy = { id = 10714352626, hold = 2.6, face = "laugh" }, -- catalog emote "Happy" (4849499887)
	beckon = { id = 10713984554, hold = 2.2, face = "smile" }, -- catalog emote "Beckon" (5230615437)
	confused = { id = 4940561610, hold = 2.6, face = "think" }, -- catalog emote "Confused" (4940592718)
	disagree = { id = 10714065135, face = "shrug" }, -- catalog emote "Disagree" (4849495710)
	fishing = { id = 10714101749 }, -- catalog emote "Fishing" (3994129128)
}

-- Face presets (FaceControls, 0..1). A name without Left / Right sets both sides.
Cast.Faces = {
	smile = { LipCornerPuller = 0.5, CheekRaiser = 0.25 },
	laugh = { LipCornerPuller = 0.75, CheekRaiser = 0.45, JawDrop = 0.22 },
	think = { LeftOuterBrowRaiser = 0.55, RightBrowLowerer = 0.35, Pucker = 0.15 },
	shrug = { InnerBrowRaiser = 0.55, LipCornerDown = 0.22 },
	talk = { LipCornerPuller = 0.12 }, -- while they are in a conversation
}

local SKIN = {
	C3(255, 214, 172), C3(236, 190, 150), C3(208, 152, 114), C3(170, 116, 82), C3(128, 86, 60), C3(96, 64, 46),
}

local J = Enum.AccessoryType

-- The people. Clothes: Roblox's free layered clothing (Knit Sweater, Zip Hoodie, Parka, Business Coat...) and free
-- classic jeans; hair: Roblox's free hair; heads: see the header.
Cast.People = {
-- MX SKYDIVE BEGIN (generated by [update 2 tree/map-expansion/66b_quests_skydive.lua)
	-- JETT, jump instructor (Cloud Nine): Fearless (VIX's), heat-vision goggles (NOVA's), the orange zip hoodie (ROSA's) shaded
	-- jump-suit red, motorcycle pants (VIX's, BRAM's), short black hair (MARV's)
	jett = {
		head = 140710522436831,
		hair = "9243992729",
		hat = "10748238",
		layered = { { 6984765766, "Jacket", 2 }, { 8721985925, "Pants", 1 } },
		tint = { Jacket = C3(214, 64, 52) },
		skin = SKIN[4], torso = C3(214, 64, 52), legs = C3(84, 60, 44),
		height = 1.03, width = 1.0, idle = "superhero", extras = { "salute" }, jaw = 1, gender = "m",
	},
-- MX SKYDIVE END
-- MX QUESTS 3 BEGIN (generated by [update 2 tree/map-expansion/67_quests_cities.lua)
	-- NIKO, crane operator (Neon Harbor): hard hat (BIG RAY's), brown parka (MARV's) over a grey T-shirt, brown cargo pants
	niko = {
		head = 11236434712,
		hair = "9243992729",
		hat = "11844853",
		layered = { { 9112474888, "TShirt", 1 }, { 8648397446, "Jacket", 2 }, { 6984740059, "Pants", 1 } },
		skin = SKIN[6], torso = SKIN[6], legs = SKIN[6],
		height = 1.05, width = 1.1, idle = "default", extras = { "nod" }, jaw = 0.9, gender = "m",
	},
	-- OPAL, night-market cook (Neon Harbor): freckles, wavy brown hair, black knit sweater under a light denim jacket, black jeans
	opal = {
		head = 11244608373,
		hair = "7193448258",
		layered = { { 9240757332, "Sweater", 1 }, { 8516609675, "Jacket", 2 } },
		pants = 382538503,
		skin = SKIN[4], torso = SKIN[4], legs = SKIN[4],
		height = 0.97, width = 0.97, idle = "bubbly", extras = { "happy" }, jaw = 1, gender = "f",
	},
	-- BRAM, ski patrol (Summit City): goggles (ZED's), teal zip hoodie (NOVA's), brown motorcycle pants, side-parted hair
	bram = {
		head = 107792872043245,
		hair = "7193419595",
		hat = "29296054",
		layered = { { 8648389231, "Jacket", 2 }, { 8721985925, "Pants", 1 } },
		skin = SKIN[1], torso = SKIN[1], legs = SKIN[1],
		height = 1.04, width = 1.02, idle = "superhero", extras = { "salute" }, jaw = 0.9, gender = "m",
	},
	-- ELKE, hut keeper (Summit City): blonde side part (MS. VALE's), grey knit sweater under a white trench coat, black jeans
	elke = {
		head = 10723855306,
		hair = "7193386173",
		layered = { { 9240758221, "Sweater", 1 }, { 8648380153, "Jacket", 2 } },
		pants = 382537569,
		skin = SKIN[2], torso = SKIN[2], legs = SKIN[2],
		height = 0.98, width = 0.97, idle = "default", extras = { "think" }, jaw = 0.95, gender = "f",
	},
-- MX QUESTS 3 END
-- MX QUESTS 2 BEGIN (generated by [update 2 tree/map-expansion/66_quests_mx.lua)
	-- FINN, ferry captain (Coral Key): captain's hat, beard, black leather jacket over a striped T-shirt, white trousers
	finn = {
		head = 97709344552035,
		hair = "9244021842",
		hat = "1098283",
		layered = { { 9119670803, "TShirt", 1 }, { 7192549218, "Jacket", 2 }, { 7192681239, "Pants", 1 } },
		skin = SKIN[3], torso = SKIN[3], legs = SKIN[3],
		height = 1.03, width = 1.06, idle = "elder", extras = { "salute" }, jaw = 0.95, gender = "m",
	},
-- MX QUESTS 2 END
-- MX QUESTS BEGIN (backups/2026-11-21-getup-radio-admin/tools/mx_quests.py)
	-- ACE, card dealer (Jackpot City): dark business coat over a shirt, white trousers, short black hair
	ace = {
		head = 10687288296,
		hair = "9243992729",
		layered = { { 7178740556, "Shirt", 1 }, { 8516638468, "Jacket", 2 }, { 7192681239, "Pants", 1 } },
		skin = SKIN[3], torso = SKIN[3], legs = SKIN[3],
		height = 1.01, width = 0.98, idle = "stylish", extras = { "nod" }, jaw = 1, gender = "m",
	},
	-- DICE, high roller (Jackpot City): red jacket over a dress skirt, long hair
	dice = {
		head = 111385667345306,
		hair = "9244089488",
		layered = { { 8516655378, "Jacket", 2 }, { 9240776381, "DressSkirt", 1 } },
		skin = SKIN[2], torso = SKIN[2], legs = SKIN[2],
		height = 0.99, width = 0.95, idle = "superhero", extras = { "laugh" }, jaw = 1, gender = "f",
	},
	-- REEF, surf shop owner (Coral Key): T-shirt and cargo trousers, tousled hair
	reef = {
		head = 12954264879,
		hair = "7193419595",
		layered = { { 9119670803, "TShirt", 1 }, { 9120251003, "Pants", 1 } },
		skin = SKIN[4], torso = SKIN[4], legs = SKIN[4],
		height = 1.02, width = 1, idle = "cartoony", extras = { "hello" }, jaw = 1, gender = "m",
	},
	-- KAI, lifeguard (Coral Key): T-shirt and light trousers, hair tied up
	kai = {
		head = 10725626210,
		hair = "7193450455",
		layered = { { 9112474888, "TShirt", 1 }, { 8721985925, "Pants", 1 } },
		skin = SKIN[5], torso = SKIN[5], legs = SKIN[5],
		height = 0.98, width = 0.96, idle = "bubbly", extras = { "happy" }, jaw = 0.95, gender = "f",
	},
-- MX QUESTS END
-- CITY2 QUESTS BEGIN (generated by [update 2 tree/city2/65_quests.lua)
	-- PIPER, balloon pilot (City 2): brown leather jacket, cargo pants, goggles, red ponytail
	piper = {
		head = 13682064263,
		hair = "7193444640",
		hat = "10748238",
		layered = { { 7192547628, "Jacket", 2 }, { 6984740059, "Pants", 1 } },
		skin = SKIN[2], torso = C3(120, 84, 56), legs = C3(84, 64, 46),
		height = 0.98, width = 0.96, idle = "bubbly", extras = { "hello" }, jaw = 1, gender = "f",
	},
	-- ARIA, Spire keeper (City 2): white denim jacket, white leather trousers, brown bangs
	aria = {
		head = 11163789916,
		hair = "7193449810",
		layered = { { 8516612751, "Jacket", 2 }, { 7192681239, "Pants", 1 } },
		skin = SKIN[4], torso = C3(236, 238, 242), legs = C3(236, 236, 236),
		height = 1, width = 0.95, idle = "stylish", extras = { "think" }, jaw = 0.95, gender = "f",
	},
	-- ZED, charge attendant (City 2): teal zip hoodie, black sweats, blue goggles, top knot
	zed = {
		head = 13692975981,
		hair = "9174354743",
		hat = "29296054",
		layered = { { 8648389231, "Jacket", 2 }, { 6984763785, "Pants", 1 } },
		skin = SKIN[3], torso = C3(40, 150, 160), legs = C3(26, 26, 30),
		height = 1.02, width = 1, idle = "cartoony", extras = { "nod" }, jaw = 1, gender = "m",
	},
-- CITY2 QUESTS END
	-- ROSA, mechanic: orange zip hoodie, work cargo pants, ponytail
	rosa = {
		head = 10723855306, -- Devon Default (free)
		hair = "7193444640", -- Pony Tail - Red
		layered = { { 6984765766, "Jacket", 2 }, { 6984740059, "Pants", 1 } }, -- Zip Hoodie - Orange, Cargo Pants - Brown
		skin = SKIN[3], torso = C3(60, 62, 70), legs = C3(84, 64, 46),
		height = 0.98, width = 1, idle = "default", extras = { "think" }, jaw = 0.9, gender = "f",
	},
	-- THEO, cafe owner: beige knit sweater, black jeans
	theo = {
		head = 13692975981, -- Friendly Smile
		hair = "7193419595", -- Side Part - Brown
		layered = { { 6984769289, "Sweater", 2 } }, -- Knit Sweater - Beige
		pants = 382537569, -- Black Jeans
		skin = SKIN[2], torso = C3(214, 196, 168), legs = C3(30, 32, 38),
		height = 1.02, width = 1.04, idle = "default", extras = { "nod" }, jaw = 1, gender = "m",
	},
	-- MARV, fisherman: brown parka, wetsuit trousers, beard
	marv = {
		head = 97709344552035, -- Daring Beard
		hair = "9243992729", -- Short and Sleek - Black
		layered = { { 8648397446, "Jacket", 2 }, { 9120251003, "Pants", 1 } }, -- Parka - Brown, Wetsuit Pants - Black
		skin = SKIN[4], torso = C3(90, 70, 52), legs = C3(26, 28, 32),
		height = 1.04, width = 1.08, idle = "default", extras = { "fishing" }, jaw = 0.9, gender = "m",
	},
	-- IRIS, lighthouse keeper: black knit sweater, white coat, navy captain's hat
	iris = {
		head = 10725626210, -- Woman Face (free)
		hair = "7193448258", -- Wavy Middle Part - Brown
		hat = "1098283", -- Navy Captain Hat (Roblox)
		layered = { { 9240757332, "Sweater", 1 }, { 8648380153, "Jacket", 2 } }, -- Knit Sweater - Black, Trench Coat - White
		pants = 382538503, -- Black Jeans with Sneakers
		skin = SKIN[1], torso = C3(236, 238, 242), legs = C3(28, 30, 36),
		height = 0.97, width = 0.95, idle = "default", extras = {}, jaw = 1, gender = "f",
	},
	-- DEX, club door: black leather jacket, aviators, big frame
	dex = {
		head = 11236434712, -- Chill
		face = "376526673", -- Stylish Aviators (free)
		layered = { { 7192549218, "Jacket", 2 } }, -- Leather Jacket - Black
		pants = 382537569, -- Black Jeans
		skin = SKIN[6], torso = C3(24, 24, 28), legs = C3(20, 20, 24),
		height = 1.06, width = 1.14, idle = "knight", extras = {}, jaw = 0.85, gender = "m",
	},
	-- KENJI, valet: red long sleeve, black jeans, neat side part
	kenji = {
		head = 10687288296, -- Dylan Default (free)
		hair = "9244021842", -- Side Part - Black
		layered = { { 7178740556, "Shirt", 1 } }, -- Baseball Long Sleeve - Red
		pants = 382537569, -- Black Jeans
		skin = SKIN[2], torso = C3(200, 50, 60), legs = C3(24, 24, 30),
		height = 0.98, width = 0.96, idle = "cartoony", extras = { "beckon" }, jaw = 1, gender = "m",
	},
	-- MARGO, car dealer: salmon business coat, white leather trousers
	margo = {
		head = 11163789916, -- The Winning Smile
		hair = "9244089488", -- Medium Middle Part - Black
		layered = { { 8516655378, "Jacket", 2 }, { 7192681239, "Pants", 1 } }, -- Business Coat - Salmon, Textured Leather Pants - White
		skin = SKIN[3], torso = C3(232, 150, 140), legs = C3(236, 236, 236),
		height = 1, width = 0.96, idle = "stylish", extras = { "clap" }, jaw = 0.95, gender = "f",
	},
	-- SAL, shopkeeper: grey knit sweater, green jeans, a chatty grandpa
	sal = {
		head = 113124428065996, -- Old Timer
		layered = { { 9240758221, "Sweater", 2 } }, -- Knit Sweater - Gray
		pants = 144076760, -- Dark Green Jeans
		skin = SKIN[1], torso = C3(140, 144, 150), legs = C3(46, 70, 54),
		height = 0.95, width = 1.04, idle = "elder", extras = { "nod" }, jaw = 0.9, gender = "m",
	},
	-- JUNO, street painter: light denim jacket, cargo pants, curly hair, freckles
	juno = {
		head = 11244608373, -- Freckles
		hair = "7193450455", -- Curly Afro - Black
		layered = { { 9119670803, "TShirt", 1 }, { 8516609675, "Jacket", 2 }, { 6984740059, "Pants", 1 } }, -- Striped T-Shirt - Black, Denim Jacket - Light Wash, Cargo Pants - Brown
		skin = SKIN[5], torso = C3(40, 42, 48), legs = C3(84, 64, 46),
		height = 0.97, width = 0.95, idle = "rthro", extras = { "think" }, jaw = 1, gender = "f",
	},
	-- BIG RAY, foreman: hard hat, brown leather jacket, cargo pants, big frame
	ray = {
		head = 12954264879, -- Joyful Smile
		hat = "11844853", -- Turbo Builders Club Hard Hat (Roblox, free)
		layered = { { 9112474888, "TShirt", 1 }, { 6984767443, "Jacket", 2 }, { 6984740059, "Pants", 1 } }, -- Basic T-Shirt - Gray, Leather Jacket - Brown, Cargo Pants - Brown
		skin = SKIN[4], torso = C3(120, 120, 124), legs = C3(84, 64, 46),
		height = 1.08, width = 1.18, idle = "superhero", extras = { "clap" }, jaw = 1, gender = "m",
	},
	-- VIX, stunt coach: black collared leather jacket, moto trousers, dirt-bike goggles, top knot
	vix = {
		head = 140710522436831, -- Fearless
		hair = "9174354743", -- Top Knot - Black
		hat = "29296054", -- Blue Dirt Bike Goggles (Roblox)
		layered = { { 7192546798, "Jacket", 2 }, { 8721985925, "Pants", 1 } }, -- Collared Leather Jacket - White, Motorcycle Pants - Brown
		skin = SKIN[2], torso = C3(230, 230, 232), legs = C3(84, 60, 44),
		height = 1, width = 0.98, idle = "rthro", extras = { "happy" }, jaw = 1, gender = "f",
	},
	-- HANK, ranger: park ranger hat, brown collared jacket, cargo pants
	hank = {
		head = 107792872043245, -- Sigmund
		hat = "22960222", -- Park Ranger (Roblox)
		layered = { { 7192547628, "Jacket", 2 }, { 6984740059, "Pants", 1 } }, -- Collared Leather Jacket - Brown, Cargo Pants - Brown
		skin = SKIN[3], torso = C3(110, 120, 80), legs = C3(84, 64, 46),
		height = 1.02, width = 1.04, idle = "elder", extras = { "salute" }, jaw = 0.9, gender = "m",
	},
	-- MS. VALE, tycoon: striped grey business coat, white skirt, aviators, blonde side part
	vale = {
		head = 111385667345306, -- Smug
		hair = "7193386173", -- Side Part - Blonde
		face = "376526673", -- Stylish Aviators (free)
		layered = { { 8516648620, "Jacket", 2 }, { 9240776381, "DressSkirt", 1 } }, -- Business Coat - Striped Gray, Long Ruffle Skirt - White
		skin = SKIN[1], torso = C3(120, 124, 132), legs = SKIN[1],
		height = 1, width = 0.94, idle = "stylish", extras = {}, jaw = 0.9, gender = "f",
	},
	-- SKYE, sky deck host: white denim jacket over a white top, blonde ponytail
	skye = {
		head = 13682064263, -- Happy :D
		hair = "9244095135", -- Pony Tail - Blonde
		layered = { { 9240752338, "Shirt", 1 }, { 8516612751, "Jacket", 2 } }, -- Tie-Front Top - White, Denim Jacket - White
		pants = 398634487, -- Beautiful You Jeans
		skin = SKIN[5], torso = C3(236, 238, 242), legs = C3(60, 84, 130),
		height = 0.99, width = 0.95, idle = "bubbly", extras = { "hello" }, jaw = 1, gender = "f",
	},
	-- NOVA, drone racer: teal zip hoodie, black sweats, goggles
	nova = {
		head = 10638267973, -- Stevie Standard (free)
		hair = "7193449810", -- Straight Bangs - Brown
		hat = "10748238", -- Heat Vision Goggles (Roblox, free)
		layered = { { 8648389231, "Jacket", 2 }, { 6984763785, "Pants", 1 } }, -- Zip Hoodie - Teal, Casual Sweats - Black
		skin = SKIN[2], torso = C3(40, 150, 160), legs = C3(26, 26, 30),
		height = 0.96, width = 0.94, idle = "robot", extras = { "think" }, jaw = 1, gender = "f",
	},
	-- THE BOSS, the inventor (the storyline's villain): dressed like the premiere's presenter (Shared.Cinematic: dark
	-- suit, white shirt, red tie, short dark hair, light skin), so the man who unveiled the Roadster and raged when it
	-- was stolen is the one you meet on the Sky Deck. Everything he wears is Roblox's own, so no other creator can take
	-- it down (user, 2026-11-06, "Yes, switch it"; until then a community classic suit): the head "Furious George" (his
	-- angry brow suits the man whose car you took), the free hair, Roblox's suit coat shaded dark navy over a white shirt
	-- (the torso colour shows in the coat's V), a red striped tie, black slacks. Roblox makes that coat in three
	-- colours: Margo wears the salmon one, Ms. Vale the pinstripe, and the plain gray reads light beige in the Sky
	-- Deck's sun, so his is the plain one with `tint` (dark navy, like the presenter's suit). A head taller and broader
	-- than most; the Superhero idle: chest out, fists on hips.
	boss = {
		head = 85263717490387, -- "Furious George" (Roblox)
		hair = "9243992729", -- Short and Sleek - Black (Roblox, free)
		neck = "28554622", -- Red Striped Tie (Roblox)
		layered = { { 8516638468, "Jacket", 2 } }, -- Business Coat - Gray (Roblox, free)
		tint = { Jacket = C3(84, 92, 118) }, -- the coat shaded dark navy
		pants = 129459077, -- Black Slacks (Roblox, classic)
		skin = C3(232, 186, 146), torso = C3(236, 238, 242), legs = C3(22, 24, 30),
		height = 1.06, width = 1.04, idle = "superhero", extras = { "laugh" }, jaw = 0.9, gender = "m",
	},
}


-- NpcController's numbers (studs, seconds). Phone = touch and no keyboard.
Cast.Npc = {
	-- every person is scaled by this after building (Model:ScaleTo): the Robloxian 2.0 body is only ~3.7 studs tall,
	-- a head shorter than a default player and than the shop counters WORLD built (2.7 - 3.3 studs: they hid everything
	-- below the chin); at 1.3 it is ~4.8, the head's centre ~4.1 over the floor
	Scale = 1.3,
	BuildIn = 260, BuildOut = 340, -- build within this of the camera, remove past that (hysteresis)
	AnimIn = 160, -- animate only this close and on screen
	PhoneBuildIn = 170, PhoneBuildOut = 230, PhoneAnimIn = 90,
	MaxBuilding = 3, -- builds in flight at once
	Tick = 0.25, -- LOD / prompt / marker pass
	LookRange = 18, -- they turn their head to a player this close (studs from their feet to the player)
	LookBehind = math.rad(115), -- a player further round than this: they look ahead again
	NeckYaw = math.rad(62), NeckPitchUp = math.rad(22), NeckPitchDown = math.rad(28), WaistYaw = math.rad(22), WaistShare = 0.3,
	LookRate = 5.5, -- 1/s easing of the head and torso
	-- the head's aim over the idle's own neck motion (0 = the idle only, 1 = straight at the target): in a talk they
	-- look at the player's head; during an emote less, so a nod or a head tilt still shows; a passer-by glance in between
	LookTalk = 0.92, LookEmote = 0.4, LookCasual = 0.75, LookWRate = 4, -- (1/s easing of that weight)
	TurnRate = 4.5, -- 1/s easing of the body turning to face the player in a talk
	WaveRange = 14, WaveEvery = 45, -- a wave to a player who walks up (not again for WaveEvery s)
	AltEvery = { 9, 18 }, -- s between idle variants
	ExtraEvery = { 16, 32 }, -- s between their own extras (only with nobody near)
	BlinkEvery = { 2.4, 5.2 }, BlinkTime = 0.16,
	FaceRange = 45, -- blinks / mouths / eyes only this close to the camera
	FaceRate = 7, -- 1/s easing of expressions
	MarkerRange = 260, NameRange = 55,
	-- the "!" over someone with a quest you can start (2026-11-07, the arcs: "visible from a distance"): drawn out to MarkFar
	-- studs from the camera (phones PhoneMarkFar; the last 18 % fading), built or not, MarkStuds tall in the world on every
	-- device at every distance (2026-11-07, user: "make the ! mark icons over npc heads not scale up and down for its
	-- billboard gui in world"): no growing with distance (the rule that kept it 3 % of the screen, phones 5 %, up to 40 x is
	-- gone), so further off it simply looks smaller. 2 studs reads as the old one did at 20-40 studs (it was 1.45 near and
	-- grew from ~35 studs on PC, ~20 on a phone, on foot; from ~17 / ~10 in the chase view).
	MarkFar = 1100, PhoneMarkFar = 800, MarkStuds = 2,
	SlowRoll = 8, -- studs/s: a car faster than this gets no talk prompt
}

-- Body parts that cast a shadow (PC / console only): the big ones, so a person stands on the ground; the rest don't.
Cast.Shadow = { UpperTorso = true, LowerTorso = true, LeftUpperLeg = true, RightUpperLeg = true, LeftLowerLeg = true, RightLowerLeg = true }

-- A HumanoidDescription for person `id` (nil if there's no such person). A new instance each call: callers cache it.
function Cast.describe(id: string): HumanoidDescription?
	local p = Cast.People[id]
	if not p then
		return nil
	end
	local d = Instance.new("HumanoidDescription")
	for part, assetId in Cast.Body do
		(d :: any)[part] = assetId
	end
	d.Head = p.head or 0
	d.Shirt = p.shirt or 0
	d.Pants = p.pants or 0
	d.HairAccessory = p.hair or ""
	d.HatAccessory = p.hat or ""
	d.FaceAccessory = p.face or ""
	d.NeckAccessory = p.neck or ""
	d.WaistAccessory = p.waist or ""
	d.BackAccessory = p.back or ""
	local skin = p.skin or SKIN[2]
	d.HeadColor = skin
	d.LeftArmColor = skin
	d.RightArmColor = skin
	d.TorsoColor = p.torso or C3(60, 64, 72)
	d.LeftLegColor = p.legs or C3(36, 38, 44)
	d.RightLegColor = p.legs or C3(36, 38, 44)
	d.HeightScale = p.height or 1
	d.WidthScale = p.width or 1
	d.DepthScale = p.width or 1
	local layered = {}
	for _, l in p.layered or {} do
		local kind = (J :: any)[l[2]]
		if kind then
			table.insert(layered, { AssetId = l[1], AccessoryType = kind, IsLayered = true, Order = l[3] or 1 })
		end
	end
	if #layered > 0 then
		pcall(function()
			d:SetAccessories(layered, false) -- (false: the rigid ones set above stay)
		end)
	end
	return d
end

-- After a person's model is built from Cast.describe: shade the layered pieces their row tints (THE BOSS's coat).
-- SurfaceAppearance.Color is a plain script property, so this runs on any client.
function Cast.dress(id: string, model: Model)
	local p = Cast.People[id]
	local tint = p and p.tint
	if not tint then
		return
	end
	for _, acc in model:GetChildren() do
		if acc:IsA("Accessory") then
			local c = tint[acc.AccessoryType.Name]
			local handle = c and acc:FindFirstChild("Handle")
			local sa = handle and handle:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				sa.Color = c
			end
		end
	end
end

-- The emote's definition by name (nil = no such emote: TalkController skips it).
function Cast.emote(name: string?): any
	return if name then Cast.Emotes[name] else nil
end

return Cast
