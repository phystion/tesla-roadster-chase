--!strict
-- Config: every tunable number in the game, plus the functions derived from them.
-- Server logic, client display and the tutorial all read the same values here.

local Config = {}

Config.GameName = "DIVA ROADTRIP"
Config.GameNameLine2 = "MAKEOVER!"
Config.Tagline = "road trip makeovers with friends"

-- Cars --------------------------------------------------------------------------
Config.Cars = {
	RangeRover = { displayName = "Red Range Rover", rideHeight = 2.7, order = 1 },
	Jeep = { displayName = "Red Jeep", rideHeight = 2.9, order = 2 },
}
Config.CarOrder = { "RangeRover", "Jeep" }
Config.DefaultCar = "RangeRover"

Config.Drive = {
	MaxSpeed = 76, -- studs/s
	ReverseSpeed = 24,
	Accel = 30,
	Brake = 80,
	Coast = 12,
	TurnRate = 1.85, -- rad/s at low/medium speed
	TurnRateAtMax = 1.05,
	SteerResponse = 7, -- how fast the steering input eases in
	Grip = 140, -- LinearVelocity force per unit mass when grounded
	AirGrip = 12,
	HoverK = 70, -- suspension spring (1/s^2)
	HoverC = 13, -- suspension damping (1/s)
	ProbeLength = 9,
	Lean = 0.0035, -- body roll per (rad/s * stud/s)
	Squat = 0.0016, -- body pitch per stud/s^2
	MphPerStud = 0.65,
	HornCooldown = 0.8,
	AiSpeed = 44, -- AI friends drive a little slower than a good human driver
}

-- Where the glam head's stand sits in each car (chassis space): on the dash top,
-- turned to face the passenger seat (+Z in car space).
Config.HeadMount = {
	RangeRover = CFrame.new(1.65, 2.55, -2.2) * CFrame.Angles(0, math.pi, 0),
	Jeep = CFrame.new(1.65, 2.30, -2.0) * CFrame.Angles(0, math.pi, 0),
}

-- Match -------------------------------------------------------------------------
Config.Match = {
	MaxTeams = 8,
	QueueCountdown = 12, -- seconds after the first ready crew before a ride starts
	FullCountdown = 4,
	IntroSeconds = 7,
	RideSeconds = 240,
	WrapUpWarning = 30,
	FinalLookWait = 3, -- seconds the server waits for every artist's final look
	AiStopDwell = 6, -- AI drivers park at a stop this long (+0-3 s) before heading on, so humans can win firsts
}

Config.Sounds = {
	Horn = "rbxassetid://124134291878251", -- "car horn beep beep"
	Engine = "rbxassetid://91466488581733", -- soft flat-six loop; EngineSoundController pitches it with speed
}

Config.Show = {
	WalkSeconds = 6,
	RateSeconds = 9,
	ResultsSeconds = 16,
	PodiumSeconds = 6,
	Judges = {
		{ name = "Coco", glyph = "crown", likes = "theme" },
		{ name = "Lulu", glyph = "sparkle", likes = "sparkle" },
		{ name = "Pip", glyph = "heart", likes = "bold" },
	},
}

Config.Scoring = {
	StarPoints = 100, -- per average star (0..5)
	JudgeWeight = 0.35, -- share of the final star score from the AI judges (when players rated too)
}

-- Rewards / progression --------------------------------------------------------
Config.Rewards = {
	RideCoins = 40,
	RankCoins = { 120, 80, 50, 30 },
	StarCoins = 12, -- per average star
	FirstPlaceCoins = 15, -- per first arrival
	RideXP = 60,
	StarXP = 25,
	TutorialCoins = 250,
	TutorialXP = 60,
}

function Config.xpForLevel(level: number): number
	return 120 + (level - 1) * 60
end

function Config.levelFromXP(totalXP: number): (number, number, number)
	local level = 1
	local remaining = totalXP
	while remaining >= Config.xpForLevel(level) and level < 200 do
		remaining -= Config.xpForLevel(level)
		level += 1
	end
	return level, remaining, Config.xpForLevel(level)
end

Config.Titles = {
	{ level = 1, name = "Glam Rookie" },
	{ level = 4, name = "Brush Babe" },
	{ level = 8, name = "Road Trip Diva" },
	{ level = 12, name = "Makeup Maven" },
	{ level = 18, name = "Glam Icon" },
}

function Config.titleFor(level: number): string
	local t = Config.Titles[1].name
	for _, row in Config.Titles do
		if level >= row.level then
			t = row.name
		end
	end
	return t
end

-- Daily gift streak (7 days, loops). A missed day resets the streak.
Config.DailyGift = {
	{ coins = 100 },
	{ coins = 150, item = "stickers_star" },
	{ coins = 200 },
	{ coins = 250 },
	{ coins = 300 },
	{ coins = 400 },
	{ coins = 750 },
}
Config.DailySeconds = 20 * 3600 -- can claim again after this long
Config.DailyStreakBreak = 48 * 3600 -- streak resets if you wait longer than this

-- Shop: makeup goodies, bought with coins. kind/unlock say what owning it gives.
Config.Shop = {
	{ id = "palette_pastel", name = "Pastel Palette", price = 400, glyph = "palette", kind = "palette", unlock = "Pastel" },
	{ id = "palette_neon", name = "Neon Palette", price = 600, glyph = "palette", kind = "palette", unlock = "Neon" },
	{ id = "palette_chrome", name = "Chrome Palette", price = 900, glyph = "palette", kind = "palette", unlock = "Chrome" },
	{ id = "stickers_star", name = "Rhinestone Stickers", price = 250, glyph = "star", kind = "sticker", unlock = 8 },
	{ id = "stickers_gem", name = "Gem Stickers", price = 350, glyph = "gem", kind = "sticker", unlock = 3 },
	{ id = "stickers_flower", name = "Flower Stickers", price = 300, glyph = "flower", kind = "sticker", unlock = 4 },
	{ id = "stickers_butterfly", name = "Butterfly Stickers", price = 350, glyph = "sparkle", kind = "sticker", unlock = 6 },
	{ id = "lashes_pack", name = "Lash Pack", price = 450, glyph = "eye", kind = "lashes", unlock = 0 },
}
Config.ShopById = {}
for _, item in Config.Shop do
	Config.ShopById[item.id] = item
end

-- Glam Pass: one reward per level, claimed from the PASS menu.
Config.Pass = {
	[2] = { coins = 100 },
	[3] = { item = "palette_pastel" },
	[4] = { coins = 150 },
	[5] = { item = "stickers_gem" },
	[6] = { coins = 200 },
	[7] = { item = "lashes_pack" },
	[8] = { coins = 250 },
	[9] = { item = "stickers_butterfly" },
	[10] = { item = "palette_neon" },
	[11] = { coins = 300 },
	[12] = { item = "stickers_flower" },
	[13] = { coins = 350 },
	[14] = { item = "palette_chrome" },
	[15] = { coins = 500 },
	[16] = { coins = 550 },
	[17] = { coins = 600 },
	[18] = { coins = 700 },
	[19] = { coins = 800 },
	[20] = { coins = 1500 },
}
Config.PassMax = 20

-- Makeup themes -------------------------------------------------------------------
Config.Themes = {
	{ id = "pastel", name = "Pastel Princess", glyph = "crown", tip = "Soft pinks, lilac lids, a little sparkle.", colors = { Color3.fromRGB(255, 196, 214), Color3.fromRGB(226, 196, 255), Color3.fromRGB(255, 240, 170), Color3.fromRGB(255, 150, 175) } },
	{ id = "beach", name = "Beach Babe", glyph = "umbrella", tip = "Sun-kissed bronze, coral lips, freckles.", colors = { Color3.fromRGB(247, 112, 92), Color3.fromRGB(235, 196, 110), Color3.fromRGB(176, 120, 86), Color3.fromRGB(255, 186, 140) } },
	{ id = "galaxy", name = "Galaxy Glam", glyph = "sparkle", tip = "Deep purples, blue liner, lots of glitter.", colors = { Color3.fromRGB(120, 70, 170), Color3.fromRGB(90, 140, 230), Color3.fromRGB(180, 120, 220), Color3.fromRGB(25, 18, 22) } },
	{ id = "candy", name = "Candy Pop", glyph = "heart", tip = "Bright pinks and blues, bold lips, stickers!", colors = { Color3.fromRGB(255, 92, 140), Color3.fromRGB(60, 180, 200), Color3.fromRGB(255, 200, 90), Color3.fromRGB(255, 30, 160) } },
	{ id = "fairy", name = "Fairy Core", glyph = "flower", tip = "Mint, blush, flowers and dewy highlight.", colors = { Color3.fromRGB(110, 190, 120), Color3.fromRGB(255, 150, 175), Color3.fromRGB(250, 246, 240), Color3.fromRGB(200, 240, 190) } },
	{ id = "sunset", name = "Sunset Glow", glyph = "star", tip = "Orange to pink shadow, warm blush, gold.", colors = { Color3.fromRGB(247, 112, 92), Color3.fromRGB(255, 150, 0), Color3.fromRGB(214, 46, 78), Color3.fromRGB(235, 196, 110) } },
}

function Config.themeById(id: string?)
	for _, t in Config.Themes do
		if t.id == id then
			return t
		end
	end
	return nil
end

-- Radio: licensed songs from the Creator Store (APM + DistroKid music partners).
-- The driver changes station, skips, and picks songs to play next.
Config.RadioVolume = 0.55
Config.Radio = {
	{
		name = "Pop Hits",
		color = Color3.fromRGB(255, 79, 163),
		songs = {
			{ id = 140175169828824, name = "Kawaii Future Pop" },
			{ id = 128586592071511, name = "Galaxy Girl" },
			{ id = 132764607139692, name = "Sunshine State of Mind" },
			{ id = 118271124436049, name = "Electric Butterfly" },
			{ id = 1837416712, name = "Crazy in Love" },
			{ id = 137550455031751, name = "Upbeat Pop" },
		},
	},
	{
		name = "Party Mix",
		color = Color3.fromRGB(169, 131, 255),
		songs = {
			{ id = 79433762776773, name = "Neon Pulse" },
			{ id = 75932703143909, name = "Velocity" },
			{ id = 121330252311604, name = "Carbon Copy" },
			{ id = 82877098600931, name = "Satellite Soul" },
			{ id = 1847760598, name = "Tonight All Right" },
			{ id = 1847758889, name = "We Go Round And Round" },
			{ id = 1847780124, name = "Looking At Me" },
		},
	},
	{
		name = "Chill Drive",
		color = Color3.fromRGB(63, 211, 234),
		songs = {
			{ id = 9046862941, name = "Sunset Chill" },
			{ id = 9046863253, name = "Poolside" },
			{ id = 9046864489, name = "Violet Clouds" },
			{ id = 9046863579, name = "City Lights" },
			{ id = 140722099430139, name = "Morning" },
			{ id = 104382975723896, name = "Sun on the Porch" },
			{ id = 90754430620200, name = "Midnight Rendezvous" },
			{ id = 125196472927573, name = "Paradise Motel" },
		},
	},
}
Config.LobbyStation = 3 -- the lobby plays this station quietly on each client
Config.LobbyMusicVolume = 0.25

-- Lobby -------------------------------------------------------------------------
Config.Lobby = {
	InviteTimeout = 25,
	FindPairDelay = 1.5,
}

Config.StudioSoloWithAI = true -- Studio only: a solo tester can queue with an AI friend

-- AI friends: catalog hair + outfit ids (HumanoidDescription), skin tone.
-- They are the tutorial partner, a solo Studio tester's partner, and AI rival crews.
Config.Friends = {
	{ name = "Mia", hair = 15643521632, shirt = 17258609460, pants = 6096436043, skin = Color3.fromRGB(241, 199, 166) },
	{ name = "Zoe", hair = 96267390588984, shirt = 77015443816854, pants = 6488481519, skin = Color3.fromRGB(176, 120, 86) },
	{ name = "Ivy", hair = 131188924747288, shirt = 121010911555093, pants = 6150557319, skin = Color3.fromRGB(255, 220, 196) },
	{ name = "Ava", hair = 120109488286438, shirt = 18719548293, pants = 10953016663, skin = Color3.fromRGB(120, 80, 58) },
	{ name = "Lily", hair = 108693068773695, shirt = 14009660630, pants = 5187956030, skin = Color3.fromRGB(255, 214, 186) },
	{ name = "Nia", hair = 14997583422, shirt = 15374270037, pants = 6603162554, skin = Color3.fromRGB(150, 100, 72) },
	{ name = "Ruby", hair = 103730328850173, shirt = 78490293973651, pants = 11697192955, skin = Color3.fromRGB(230, 180, 140) },
	{ name = "Bella", hair = 5645317235, shirt = 7014719890, pants = 7527076277, skin = Color3.fromRGB(250, 210, 180) },
}
Config.TutorialFriend = "Mia"
Config.AiCrewsWhenQuiet = 3 -- AI crews join a ride until there are this many crews

return Config
