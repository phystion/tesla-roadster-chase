--!strict
-- AdminAbuse/Config: every number, id and row of the Admin Abuse feature (2026-11-04, user: "add admin abuse panel that
-- will apply to all servers"). Read by the server (Services/AdminAbuseService) and the client (Controllers/AdminAbuseController,
-- UI/AdminAbusePanel, Shared/AdminAbuse/Cine*): nothing here is secret, the server re-checks everything.
-- Adding a panel row is a table row here, nothing else.

local Config = {}

-- WHO: user ids. Jump Verity's admin check is one user id and no group rank, so this has no group rule either
-- (AdminGroup = { id = 427251353, rank = 254 } turns a rank check on for North & Co.).
Config.Admins = {
	[79943553] = true, -- Cedar_RB
}
Config.AdminGroup = nil :: { id: number, rank: number }?
-- EVERYONE, BUT ONLY IN THE [TEST] GAME (user 11-06: "make so players in the [TEST] game which its in now can use the admin panel. When this is
-- ported to the actual game there should ABSOLUTELY no way be everyone that can use it ONLY me Cedar_rb. This is VERY important."):
--   * it needs BOTH ids: game.PlaceId == placeId AND game.GameId == gameId ([TEST] Tesla Roadster Game, North & Co.). Any other place or game,
--     a local file (place 0), a copy of these scripts in the live game, the live place published from this file: Config.Admins only.
--   * NeverOpenGames: the live game, Tesla Roadster Chase (universe 10772217708, place 122379697375766), is shut out by name as well, so even a
--     wrong id typed above can't open it there. Put the live game's ids in OpenToAll and it still stays Config.Admins only.
-- To turn it off in [TEST] too: Config.OpenToAll = nil.
Config.OpenToAll = nil :: { placeId: number, gameId: number }? -- THE LIVE GAME: never open to everyone (user 11-06: "ONLY me Cedar_rb")
Config.NeverOpenGames = { [10772217708] = true } :: { [number]: boolean }
Config.NeverOpenPlaces = { [122379697375766] = true } :: { [number]: boolean }

-- Who the panel is open to here: true only in the [TEST] game (above). Read by the server's admin check and the tests.
function Config.openToAll(placeId: number, gameId: number): boolean
	local o = Config.OpenToAll
	if not o or placeId == 0 or gameId == 0 then
		return false
	end
	if Config.NeverOpenGames[gameId] or Config.NeverOpenPlaces[placeId] then
		return false
	end
	return placeId == o.placeId and gameId == o.gameId
end

-- TOOLS FOR TESTING, IN THE [TEST] GAME ONLY (user 11-06: "make it so you can set cash amount in the [test] game via admin panel. not in live game
-- though the admin panel shouldnt do that"): the panel's MY CASH row (Config.Panel, testOnly: not even drawn anywhere else) and its command (the
-- server refuses it anywhere else, from Cedar_RB too). The same rule as OpenToAll: both ids, and the live game shut out by name (NeverOpenGames /
-- NeverOpenPlaces) even if its ids were typed here. nil = off everywhere; when porting to the live game, set it nil there too.
Config.TestTools = nil :: { placeId: number, gameId: number }? -- THE LIVE GAME: no testing tools, the panel gives no money (user 11-06)
Config.SetCashMax = 100000000 -- the most MY CASH sets (DataService takes at most this much in one credit)
function Config.testTools(placeId: number, gameId: number): boolean
	local o = Config.TestTools
	if not o or placeId == 0 or gameId == 0 then
		return false
	end
	if Config.NeverOpenGames[gameId] or Config.NeverOpenPlaces[placeId] then
		return false
	end
	return placeId == o.placeId and gameId == o.gameId
end

-- ALL SERVERS: MessagingService topic and MemoryStore map. Studio and place 0 never touch them: a local loopback stands in.
Config.Topic = "TRC_AdminAbuse_v1"
Config.StateMap = "TRC_AdminAbuse_State_v1"
-- s a state row lives in the MemoryStore: longer than the longest countdown (MaxCountdownSeconds) and an hour (11-07: it was 6 h, so a server
-- opened 6 h after a 24 h countdown's press showed no countdown). What's in it says itself when it's over (Until, the run's hour, RowNews).
Config.StateTtl = 26 * 3600
Config.PollEvery = 4 -- s between a server's reads of that row (+ up to 2 s random): how late a server that lost a message can be
Config.PublishRetries = 6
Config.RowNews = 20 -- s a message or event prompt in that row still counts, for a server that missed the broadcast

Config.CommandGap = 0.4 -- s between two panel commands from one admin
Config.MessageMax = 160 -- bytes
Config.MessageTime = 7 -- s an announcement stays up from its first letter...
Config.MessageHold = 3.5 -- ...and at least this long after its last
-- How it's typed (UI/AdminBanner): letters a second, the shortest and longest it may take, how long a letter stays scrambled after
-- it lands, how long the name takes
Config.Typing = { PerSecond = 26, MinTime = 0.9, MaxTime = 4.2, Scramble = 0.2, NameTime = 0.4 }
Config.MaxCashMulti = 10
Config.MaxBoostSeconds = 2 * 3600
Config.MaxCountdownSeconds = 24 * 3600

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

---------------------------------------------------------------------------------------------
-- The cinematic. Times of its shots are in Shared/AdminAbuse/CineShots.
---------------------------------------------------------------------------------------------
Config.Cine = {
	-- No wait after PLAY (user: "why 10s, make it no delay"). The screen starts going black at once; each client builds the stage behind it
	-- and its film starts when it's ready, whole, on its own clock (the film shows nothing of other players, so nothing needs them in step).
	FadeBlack = 0.9, -- s from the press to a black screen: all of it at once, no bars yet. And at the end, from black back to the game
	ArrestWait = 8, -- s at most a player being arrested as it starts gets to finish that first
	ReadyLimit = 25, -- s from the press: a client still not ready then gives up on the film
	-- (11-06, user: "also takes way too long to load unless thats how long it takes to load and wait for all assets") the five people are fetched side
	-- by side, at most CastWait s; each wait for the whole game's download queue to go quiet is at most QuietMax s once the film's own files are in
	-- (a busy game's queue may never go quiet, and those waits could run to LoadBy and SettleMax). The log says where the time went:
	-- "[AdminCine] picture opened ... s after the press: streets, people, downloads, queue, settle".
	CastWait = 10,
	FriendWait = 1.5, -- s the friend pick waits for "is this player a friend?" answers (all asked at once)
	QuietMax = 1,
	SettleMax = 5, -- s at most, once it's all downloaded, the film's people and places are drawn behind the black before it opens (Director:_settle)
	LoadBy = 20, -- s from the press at most the black waits for everything the film shows to download (user 11-06: "keep screen black until it fully
	-- loads"); a device still downloading then starts with what it has. Under ReadyLimit
	-- Then the black opens (user: "make it fade black then smooth out like cc-jaws to the black bars on top and bottom", "cc jaws black bars are straight not spiked"): it
	-- splits along a straight line across the middle and the two halves ease out to the top and bottom, where they stay as the bars. It closes the same way on the
	-- last shot (user: "close the same way"), which starts right after his last word.
	JawsOpen = 1.3, -- s of the first shot, and of the last: the film's clock is running, no time added
	BarShare = 0.128, -- each bar's height on 16:9: the master every shot is framed on
	-- The picture is 2.39:1, as in the reference (the bars take what's left), but a bar is never under MinBar of the screen: the
	-- subtitle lives in the bottom one. So a phone's picture is a little wider than 2.39:1, and shows more at its sides. The lens
	-- follows, so the picture's height shows the same on every screen (CineDirector: fovK).
	Aspect = 2.39,
	MinBar = 0.095,
	SubtitleShare = 0.042, -- the subtitle's size, a share of the screen's height
	HeroLights = 0.45, -- the Roadster's own lamps x this in the film: at full strength they burn the wet road white
	Grace = 35, -- s past its length the server waits for a slow client (ReadyLimit + ArrestWait) and lets go of one that never says it's done
	LateWindow = 30, -- s after PLAY: later than this a server that heard late doesn't play it at all
	TwinWindow = 3, -- s: two PLAYs pressed closer than this (two admins at once) are one film on every server, the newer one's run
	StageAt = Vector3.new(12000, 300, -12000), -- far off the map (x -1624..2924, z -2274..3674): nothing there to see
	Length = 51.94, -- s of picture: Shared/AdminAbuse/CineShots.Length (CineDirector warns if they differ). 11-06: + the pull close-up, the bye cut at the laugh, the officer's line, the bye's twinkle (+1.1, then +0.4), the beat after the officer's line (+0.9), the gasp close-up (+1.6)
	-- The film plays this much faster than it's cut (11-07, user: "make the intro animation play a little faster same with the admin cinematic too"):
	-- its clock, every sound's speed, the voices (their pitch kept by a PitchShiftSoundEffect), the captions, all together, so nothing drifts. Every
	-- time in CineShots / Config.Voices stays film time; Config.cineSeconds() is how long it really runs. 1 = as cut.
	Rate = 1.12,
	-- ...except while the chief speaks (11-07 later: "in general the boss' voice sounds weird", through the pitch shifter; asked, the user: "Yes,
	-- fix it"): his two lines (Config.Voices `natural`) play at their own speed with no pitch shifter, and the clock runs at x1 over these windows of
	-- film time { from, to } (in order, apart), each from the cut his line starts on to the cut after it ends, so the speed changes only on cuts:
	-- Voice1 41.80-43.99 in the rant shot -> 41.80-44.06 (its cut to the phone); Voice2 46.26-50.70 over the call and point shots -> 46.26-51.94 (the
	-- film's end; the last shot is his). = CineShots.naturalWindows(Config.Voices) (CineDirector warns if they differ). The phone shot between, the
	-- other voices, the score and the loops: as before (Rate, their pitch kept).
	Natural = { { 41.80, 44.06 }, { 46.26, 51.94 } },
	-- The world's own sounds fade this fast as the screen goes black (WorldQuiet: radio included)
	WorldFade = 0.7,
	-- (2026-11-13) the MONEY RUN row's PLAY: the drop film first, then the event (the MONEY DROP row's PLAY for a few hours). s after the film's
	-- own real length, from the press, that the event starts on every server: a client builds the film behind the black for a few seconds
	-- before its picture opens, so its film ends that much after press + length (AdminAbuseService handlers.Cine)
	DropAfter = 8,
}
-- The film's shape on a screen of this size: each bar's share of its height, the lens's factor, the subtitle's size in px.
function Config.filmShape(w: number, h: number): (number, number, number)
	local C = Config.Cine
	local f = math.min((w / math.max(h, 1)) / C.Aspect, 1 - 2 * C.MinBar)
	local bar = (1 - f) / 2
	return bar, (1 - 2 * C.BarShare) / f, math.floor(math.min(h * C.SubtitleShare, bar * h * 0.62))
end
-- Soft at both ends: how the black's edges and the foot shot's focus move.
function Config.soft(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * x * (x * (x * 6 - 15) + 10)
end
-- How far a bar reaches from its side of the screen (a share of its height) at x: 0 shut, the two meeting in the middle .. 1 at rest, on a screen whose bars are this share.
function Config.jawEdge(bar: number, x: number): number
	return bar + (0.5 - bar) * (1 - Config.soft(x))
end
-- Who's in the film when it isn't a player's own avatar (user: "Keep all models r15", "faces look good"). Heads are Roblox's own
-- dynamic heads: real faces, and their mouths and brows move (FaceControls: CineCast, CineClips). Clothes and the police cap come
-- from the catalog through a HumanoidDescription, so no upload; if one is ever taken down the body's colours are still a dark suit.
-- Body: Roblox's "Robloxian 2.0" R15 (real arms, hands and boots; the default body's block arms fill a close shot).
Config.CastBody = { Torso = 27112025, LeftArm = 27112039, RightArm = 27112056, LeftLeg = 27112052, RightLeg = 27112068 }
Config.CastLooks = {
	chief = { -- the man who opens the game's premiere: dark suit, white shirt, red tie, short dark hair
		head = 85263717490387, -- "Furious George"
		shirt = 18520922678, -- "Black Suit with Red Tie"
		pants = 6276658612, -- "Suit [-]"
		hair = 9243992729, -- "Short and Sleek - Black" (Roblox, free). Layered hair: fitted only once drawn, so the film draws him behind the black first
		-- (Director:_settle). (11-06: swapped for an ordinary hair for an hour; user: "why did you change the guy speaking character - should have been same guy")
		skin = rgb(232, 186, 146), suit = rgb(28, 32, 44), legs = rgb(22, 24, 30), shoes = rgb(14, 14, 16),
	},
	officer1 = {
		head = 96229607001945, -- "Bad News Face"
		shirt = 7879918693, pants = 480837364, -- "Police Uniform", "Police -"
		hat = 108976348042112, -- "Traditional Navy Police Hat w/ Gold"
		skin = rgb(214, 168, 132), suit = rgb(20, 30, 56), legs = rgb(24, 26, 32), shoes = rgb(14, 14, 16),
	},
	officer2 = {
		head = 108310669562716, -- "Nervous"
		shirt = 7879918693, pants = 480837364,
		hat = 108976348042112,
		skin = rgb(150, 100, 70), suit = rgb(20, 30, 56), legs = rgb(24, 26, 32), shoes = rgb(14, 14, 16),
	},
	-- the passenger when the player has nobody to take along
	friend = {
		head = 11308945948, -- "Check It" (Roblox, free)
		hair = 9243976603, -- "Short Fringe - Brown" (Roblox, free; layered, drawn behind the black first like the chief's)
		skin = rgb(236, 190, 150), suit = rgb(110, 26, 30), legs = rgb(30, 34, 46), shoes = rgb(24, 24, 28),
	},
}
-- The film's world is the real map (user: "make the backdrop based on the current map not the map you used"). A client far from a street hasn't got it
-- (streaming), so AdminAbuseService copies what the film sees off the server's whole map as the server starts, and sends it to everyone when a film
-- or a countdown is ordered, not before (it'd cost every player at every join). CineStage shows the copy, far off the map.
Config.FilmSet = {
	-- what to walk in workspace.Map; a Model or part in here that touches a rect is copied
	Sources = {
		"Downtown", "Uptown", "StreetFurniture",
		"Roads/City", "Roads/Uptown", "Roads/Junctions", "Roads/Connectors",
		"Forest/Pines", "Forest/Undergrowth",
	},
	-- { x0, z0, x1, z1 } in the map's coordinates. tools/set_check.lua says what each shot can see.
	-- ONE set for every film (2026-11-13): another film's streets are more rows here (and in NearRects where its lens comes close, in Sources if
	-- it needs another folder of the map); a row = one more rectangle of the map copied, nothing else to change (AdminFilmSet walks them all).
	Rects = {
		-- the chase
		{ 20, -110, 240, 480 }, -- C Street, down to the buildings closing its south end
		{ -40, -470, 340, 110 }, -- C2: C Street and 2nd, and on up C Street to the buildings closing that end
		{ -500, -190, -40, -20 }, -- 2nd westward, the far end of the crash's long lens
		{ 340, -140, 1100, -60 }, -- the boulevard
		{ 360, -660, 560, -420 }, -- the police HQ
		{ 640, -720, 1120, -140 }, -- Uptown, round Grand
		{ 640, -830, 1240, -700 }, -- the road along its top
		-- the drop film (2026-11-13, Shared/AdminAbuse/DropFilm): C Street between 3rd and 4th is in the chase's first row; its high
		-- shots down the block also see tower H on the west side
		{ -30, 150, 20, 260 },
	},
	-- a big building out of these is only ever seen far off: only its parts this long go
	NearRects = {
		{ 20, -110, 200, 470 }, { -100, -240, 320, 70 }, { 770, -790, 1050, -140 }, -- the chase
		{ -30, 150, 20, 260 }, -- the drop film: tower H whole (193 tall, a fifth of its first shot's picture)
	},
	FarMinSize = 14,
	-- small things that only count close up
	NearOnly = { TrafficSignal = true, SpeedSign = true, StopSign = true, GuideSign = true, Bench = true, Bush = true, Grass4 = true, ParkLamp = true, Post = true },
	-- tags the copies keep: the game's own night switch and traffic lights work on them; everything else (Breakable, ...) is the real map's
	KeepTags = { NightLight = true, TrafficSignal = true },
	WaitMax = 15, -- s a client waits for it to arrive
}

-- The night look (DayNightController.setOverride with a row added at runtime, nothing edited there)
Config.Night = {
	Clock = 0.5,
	Sky = "Night",
	Look = {
		Night = 1,
		Lighting = {
			Brightness = 2, Ambient = rgb(70, 76, 92), OutdoorAmbient = rgb(110, 118, 140),
			ColorShift_Top = rgb(80, 90, 120), ColorShift_Bottom = rgb(0, 0, 0),
			EnvironmentDiffuseScale = 0.2, EnvironmentSpecularScale = 0.6, ExposureCompensation = 0.6, ShadowSoftness = 0.2,
		},
		Atmosphere = { Density = 0.22, Offset = 0.25, Color = rgb(38, 42, 58), Decay = rgb(26, 30, 44), Glare = 0, Haze = 0 },
		Bloom = { Intensity = 1, Size = 24, Threshold = 1.6 },
		SunRays = { Intensity = 0, Spread = 0.8 },
		ColorCorrection = { Brightness = 0, Contrast = 0.12, Saturation = 0.05, TintColor = rgb(235, 240, 255) },
	},
}

---------------------------------------------------------------------------------------------
-- Voice lines. THE USER UPLOADS THESE (Studio can't): refernece/audio/1.mp3 and 2.mp3. Paste the two ids here. While an id
-- is 0 Roblox text-to-speech says the line instead (same words, same moment), so the scene never goes silent.
-- Word times are read from the files (ffmpeg silencedetect at -35 dB): the shots are timed to them, and the subtitles too.
---------------------------------------------------------------------------------------------
-- 2026-11-05: NEVER USE 127884610510150 (the user's first upload of line 1): Roblox took it for Harassment (the insult in it) and suspended the
-- user's account. The user recorded line 1 again ("Ugh! You still haven't got that car!?", 2.19 s) and uploaded both again (22:45Z, North & Co.);
-- line 2's new upload reads the same as the old 111173900108078, so its times and mouth stay.
Config.Voice1Id = 93077849944457
Config.Voice2Id = 129762351498917
-- LEVELED 11-06 (user: "For the cinematic make it volume leveled a lot better. It starts out REALLY loud ... The dialogue on average is lower and
-- not needed to adjust lower -> but still some volume is either too low ... the poliiceman talking volume is perfect for dialogue"), by numbers
-- (tools\film_timeline.lua + film_measure.lua + film_loudness.py: the real CineAudio on a fake clock x every played 0.1 s of every file, K-weighted
-- like a loudness meter): every line now speaks at the policeman's level (CopBoss, volume 4) - Voice1 1.2 -> 1.35, Voice2 1.2 -> 1.55, FriendOhNo
-- 1.2 -> 2.4, FriendPhew 0.35 -> 0.86, FriendBye 0.6 -> 0.89, FriendLaugh 0.55 -> 1.45 (they were 1 to 8 dB under it; CopStop, 2 dB over it,
-- stays) - and the rest is under it by shot (Config.CineBed).
-- The chief (the boss) a little over that since 11-07 (user: "make his voice in the cinematic admin abuse a little louder"): Voice1 and Voice2
-- x1.4, about +3 dB (1.35 -> 1.9, 1.55 -> 2.2); the other lines as leveled.
Config.Voices = {
	{
		key = "Voice1", length = 2.19, volume = 1.9, voiceId = "3", ttsPitch = -1,
		-- its own speed, no pitch shifter, the film's clock at x1 over it (Cine.Natural; 11-07 later, user: "Yes, fix it")
		natural = true,
		text = "You guys let them get away again?!",
		-- what the recording says (user 11-06: "You guys let them get away again?! is what he says in the first dialogue"; the script's "Ugh! You
		-- still haven't got that car!?" was never what's on it): one subtitle over the voice, 0.09-1.87 by its loudness
		lines = { { 0.09, 1.97, "You guys let them get away again?!" } },
		-- the mouth: the file's loudness, 15 values a second (0 shut, 1 wide): RMS^0.7 over each 1/15 s, the loudest = 1 (line 2's values fit that within 0.02)
		envRate = 15,
		env = { 0.03, 0.18, 0.76, 0.83, 0.36, 0.81, 0.66, 0.47, 0.41, 0.56, 0.27, 0.71, 0.54, 0.73, 0.78, 0.78, 0.7, 0.81, 0.64, 0.49, 0.21, 0.15, 0.86, 0.7, 0.7, 0.98, 1, 0.53, 0.06, 0.01, 0, 0, 0 },
	},
	{
		key = "Voice2", length = 4.44, volume = 2.2, voiceId = "3", ttsPitch = -1,
		-- its own speed, no pitch shifter, the film's clock at x1 over it (Cine.Natural; 11-07 later, user: "Yes, fix it")
		natural = true,
		text = "Call backup and get the CIA! You guys will get me that car!",
		lines = { { 0.13, 2.02, "Call backup and get the CIA!" }, { 2.21, 4.24, "You guys will get me that car!" } },
		envRate = 15,
		env = { 0, 0.17, 0.46, 1, 0.85, 0.66, 0.57, 0.76, 0.43, 0.52, 0.81, 0.42, 0.73, 0.34, 0.08, 0.81, 0.48, 0.25, 0.62, 0.04, 0.13, 0.67, 0.8, 0.71, 0.61, 0.67, 0.57, 0.39, 0.13, 0.07, 0.02, 0.05, 0.06, 0.07, 0.15, 0.88, 0.93, 0.4, 0.77, 0.69, 0.35, 0.87, 0.5, 0.07, 0.8, 0.5, 0.38, 0.77, 0.5, 0.7, 0.29, 0.07, 0.28, 0.47, 0.98, 0.97, 0.92, 0.89, 0.77, 0.54, 0.26, 0.12, 0.06, 0.01, 0, 0, 0 },
	},
	-- The friend's three (user 11-06: "the passenger makes a face keep the squeeky voice and make him say oh no!", "when they land say 'fhew'", "when they
	-- leave they need to say '109141386783978' bye as they fade away"). Other people's public clips (Creator Store, free), nothing uploaded. His voice is
	-- squeaky like his scream and the user's bye (Work at a Pizza Place's, about 400 Hz by tools/voice_probe.lua): "Oh no!" (327 Hz) and "Phew!" (333 Hz)
	-- play x1.3, so about 425 and 433 Hz, and that much quicker. id / pitch / from: the file, its speed, where in it. who: whose mouth moves, x `mouth`.
	-- Their times (length, lines, env) are played time; env is read off the file played at that speed, as the chief's.
	{
		key = "FriendOhNo", who = "friend", id = 129017022022696, pitch = 1.3, mouth = 0.85, -- Kat_WildClaw "Voice Line: \"Oh no\"" (1.54 s; runner-up 138503230526760 "oh noooo", 262 Hz)
		length = 1.19, volume = 1.5, -- (11-06 later: 4 dB under the dialogue, user: "the voicelines also of the passenger need to be quieter") (its voice 0.02-0.98 played, -18 dB at its loudest, about the scream and the woah)
		text = "Oh no!",
		lines = { { 0.02, 1.02, "Oh no!" } },
		envRate = 15,
		env = { 0.5, 0.95, 1, 0.8, 0.5, 0.4, 0.72, 0.93, 0.69, 0.86, 0.91, 0.58, 0.48, 0.18, 0.14, 0.05, 0.02, 0.01 },
	},
	{
		key = "FriendPhew", who = "friend", id = 110193355920242, pitch = 1.3, mouth = 0.5, -- santipansy "phew" (0.67 s; runner-up 98579950970772 "Phew", 239 Hz, -24 dB)
		length = 0.52, volume = 0.54, -- (11-06 later: 4 dB under the dialogue) (its voice 0.08-0.46 played; -7 dB at its loudest, so lower)
		text = "Phew!",
		lines = { { 0.06, 0.52, "Phew!" } },
		envRate = 15,
		env = { 0, 0.46, 0.97, 1, 0.37, 0.32, 0.19, 0.05 },
	},
	{
		key = "FriendBye", who = "friend", id = 109141386783978, pitch = 1, mouth = 0.85, -- the user's pick: nylneraa "work at a pizza place bye sound" (0.58 s, 400 Hz)
		length = 0.58, volume = 0.56, -- (11-06 later: 4 dB under the dialogue) (its voice 0-0.55, -11 dB at its loudest; the car's far off by then, so no mouth to see)
		text = "Bye!",
		lines = { { 0, 0.62, "Bye!" } },
	},
	-- (user 11-06: "for the bye have *Laughs* and play '154157543'": right after the bye)
	{
		key = "FriendLaugh", who = "friend", id = 154157543, pitch = 1, -- the user's pick: Dued1 "Laugh - Pizza Place" (0.91 s, 356 Hz)
		length = 0.91, volume = 0.91, -- (11-06 later: 4 dB under the dialogue) (its voice 0-0.58 and two little ones to 0.88, -9 dB at its loudest)
		text = "*Laughs*",
		lines = { { 0, 0.9, "*Laughs*" } },
	},
	-- The cops at the barricade as the Roadster comes at them (user 11-06: "animate the cops and make them say '76369592350467' police stop your
	-- car"). Seen from behind there, so no mouth; the line runs on into the next shot (inside the car).
	{
		key = "CopStop", who = "cops", id = 76369592350467, pitch = 1, -- the user's pick: scordovazanini "Police, stop your car" (2.83 s)
		length = 2.7, volume = 0.5, -- (its voice 0.10-2.58, -4 dB at its loudest: loud, so low; about the pull-over's level)
		text = "Police, stop your car!",
		lines = { { 0.1, 2.6, "Police, stop your car!" } },
	},
	-- The officer on his radio after they got away (user 11-06: "cop should say '119001653758473' in scene when he speaks. he says 'oh no, the boss is not
	-- going to like this...'"): the `officer` shot, close on him, so his mouth moves with it (who = "off1"). Measured by tools/voice_probe.lua: 3.47 s,
	-- voice 0.08-1.07 ("Oh no,"), 1.30-3.30, about 98 Hz, -21 dB at its loudest (quiet, so up).
	{
		key = "CopBoss", who = "off1", id = 119001653758473, pitch = 1, mouth = 0.8,
		-- volume: the file peaks at -21 dB, the chief's lines at -12 to -13 (at 1.2): 3.3 matches them, a little over that (user 11-06: "oh no the boss
		-- is not going to like this is way too quiet"; it was 1.6)
		length = 3.47, volume = 4,
		text = "Oh no, the boss is not going to like this...",
		lines = { { 0.08, 3.38, "Oh no, the boss is not going to like this..." } },
		envRate = 15,
		env = {
			0.03, 0.37, 0.66, 0.66, 0.67, 0.59, 0.73, 0.92, 0.99, 0.99, 1, 0.8, 0.67, 0.34, 0.16, 0.12, 0.09, 0.08, 0.04, 0.18, 0.35, 0.18, 0.43, 0.61, 0.7,
			0.62, 0.6, 0.62, 0.48, 0.54, 0.52, 0.75, 0.64, 0.59, 0.25, 0.61, 0.59, 0.71, 0.6, 0.59, 0.64, 0.82, 0.37, 0.13, 0.53, 0.6, 0.6, 0.56, 0.54, 0.2,
			0.03, 0.01, 0,
		},
	},
	-- (row 9, 11-06, user: "when driving at the cops have the passenget say "78401223414948" quietly though"): his scream as the Roadster drives at the
	-- barricade, in the in-car beat once the cops' "Police, stop your car!" is over (CineShots, Voices). "AHHH sr pelo", Military Expedition's group,
	-- 1.28 s, all voice (tools/voice_probe.lua), peak -11 dB; quiet: under the other passenger lines (tools/film_loudness.py)
	{
		key = "FriendScream", who = "friend", id = 78401223414948, pitch = 1, mouth = 0.85,
		length = 1.28, volume = 0.45, -- (about 5 dB under the dialogue, like his other lines; the in-car beat under it is down to CineBed.set 0.5)
		text = "AHHH!",
		lines = { { 0, 1.28, "AHHH!" } },
		envRate = 15,
		env = { 0.42, 0.5, 0.49, 0.51, 0.54, 0.49, 0.54, 0.54, 0.69, 0.77, 0.83, 0.86, 0.87, 0.86, 0.95, 0.96, 1, 0.92, 0.89, 0.13 },
	},
	-- (row 10, 11-06 later, user: "add a little wait before next scene ... Maybe add a scene between them where its a closeup of the cop ghasping. gasp
	-- sfx '9125572450'"): the officer hears the first footstep and gasps, close on his face (CineShots `gasp`). tools/voice_probe.lua: 1.44 s, the
	-- breath 0.03-0.58, 246 Hz, -15.3 dB at its loudest. Volume: -20.6 LUFS momentary at 1 against his line's -24.0 at 1 (played at 4), so 2.15 puts
	-- it 2 dB under his line. env: the measured curve up to the breath's peak, then his mouth held a little open (shocked) to the file's end, where his
	-- clip's face (officerGasp, jaw 0.35) takes over.
	{
		key = "CopGasp", who = "off1", id = 9125572450, pitch = 1, mouth = 1,
		length = 1.44, volume = 2.15,
		text = "*Gasps*",
		lines = { { 0, 0.9, "*Gasps*" } },
		envRate = 15,
		env = { 0.12, 0.4, 0.96, 1, 0.82, 0.7, 0.58, 0.5, 0.45, 0.41, 0.38, 0.36, 0.35, 0.35, 0.35, 0.35, 0.35, 0.35, 0.35, 0.35, 0.35, 0.35 },
	},
}
-- The film's clock (11-07 later): Cine.Rate times the real time, x1 inside Cine.Natural's windows (the chief's lines).
-- 2026-11-13: a second film has its own clock. Each of these takes the film last (a CineFilms table: its Rate, Natural, Length); none = the
-- first film, Config.Cine, as before.
local function clockOf(film: any?): any
	return film or Config.Cine
end
local function cineRate(film: any?): number
	return math.max(0.25, clockOf(film).Rate or 1)
end
-- How fast the film's clock runs at film time t.
function Config.cineRateAt(t: number, film: any?): number
	for _, w in clockOf(film).Natural or {} do
		if t >= w[1] and t < w[2] then
			return 1
		end
	end
	return cineRate(film)
end
-- Real seconds between film times a and b.
function Config.cineReal(a: number, b: number, film: any?): number
	if b <= a then
		return 0
	end
	local rate = cineRate(film)
	local real = (b - a) / rate
	for _, w in clockOf(film).Natural or {} do
		local lo, hi = math.max(a, w[1]), math.min(b, w[2])
		if hi > lo then
			real += (hi - lo) * (1 - 1 / rate)
		end
	end
	return real
end
-- Film time `real` seconds after the picture opened.
function Config.cineFilmAt(real: number, film: any?): number
	local rate = cineRate(film)
	local t, left = 0, math.max(0, real)
	for _, w in clockOf(film).Natural or {} do
		local before = math.max(0, w[1] - t) / rate
		if left <= before then
			return t + left * rate
		end
		left -= before
		local span = w[2] - math.max(t, w[1])
		if left <= span then
			return math.max(t, w[1]) + left
		end
		left -= span
		t = w[2]
	end
	return t + left * rate
end
-- How long the film really runs, in seconds (its film time on that clock): the server's window for it and the panel's PLAY light
function Config.cineSeconds(film: any?): number
	return Config.cineReal(0, clockOf(film).Length, film)
end

-- A voice row's sound ("" = none uploaded: text-to-speech says it). voices: a film's own rows (2026-11-13); none = Config.Voices, whose first two
-- rows take the ids above.
function Config.voiceAsset(i: number, voices: { any }?): string
	local list = voices or Config.Voices
	local own = list == Config.Voices
	local row = list[i]
	local id = if row and row.id then row.id elseif own and i == 1 then Config.Voice1Id elseif own and i == 2 then Config.Voice2Id else 0
	return if type(id) == "number" and id > 0 then "rbxassetid://" .. id else ""
end

---------------------------------------------------------------------------------------------
-- Admin panel, as data (as Jump Verity's PanelConfig). UI/AdminAbusePanel draws exactly this.
--   fields: { kind = "text" | "number", id, hint }: side by side, on the buttons' line
--   actions: { label, cmd, args ("$field" = that field's value), style = "danger" | nil, needs = { field ids }, live = "cine" | "dropFilm"
--   (says PLAYING while that film is up: the chase, the drop film), width }
---------------------------------------------------------------------------------------------
Config.Panel = {
	{
		id = "message", title = "MESSAGE",
		fields = { { kind = "text", id = "text", hint = "Message" } },
		actions = { { label = "SEND", cmd = "message", args = { "$text" }, needs = { "text" }, clear = { "text" } } },
	},
	{
		id = "rsvp", title = "EVENT",
		fields = { { kind = "text", id = "event", hint = "Event id (blank = ADMIN ABUSE)" } },
		actions = { { label = "PROMPT", cmd = "rsvp", args = { "$event" } } },
	},
	{
		id = "countdown", title = "COUNTDOWN",
		fields = {
			{ kind = "number", id = "mins", hint = "Min" },
			{ kind = "number", id = "secs", hint = "Sec" },
		},
		actions = {
			{ label = "START", cmd = "countdown", args = { "$mins", "$secs" } },
			{ label = "CLEAR", cmd = "countdown", args = { "stop" }, style = "danger" },
		},
	},
	{
		id = "boost", title = "CASH",
		fields = {
			{ kind = "number", id = "mult", hint = "x" },
			{ kind = "number", id = "mins", hint = "Min" },
			{ kind = "number", id = "secs", hint = "Sec" },
		},
		actions = {
			{ label = "START", cmd = "boost", args = { "$mult", "$mins", "$secs" }, needs = { "mult" } },
			{ label = "STOP", cmd = "boost", args = { "stop" }, style = "danger" },
		},
	},
	{
		id = "cine", title = "CINEMATIC",
		actions = {
			{ label = "PLAY", cmd = "cine", args = { "play" }, live = "cine", width = 104 },
			{ label = "STOP", cmd = "cine", args = { "stop" }, style = "danger" },
		},
	},
	{
		-- the run starts by itself as the film ends; START runs it without a film, STOP ends it on every server
		id = "run", title = "RUN FOR REWARDS",
		actions = {
			{ label = "START", cmd = "run", args = { "start" } },
			{ label = "STOP", cmd = "run", args = { "stop" }, style = "danger" },
		},
	},
	{
		-- MONEY RUN (2026-11-13; Shared/AdminAbuse/EventConfig): players flee the police collecting money bags for EventConfig.Total (5 minutes since 2026-11-21), one bar for the
		-- whole game. PLAY = the drop film on every server (CineFilms "drop"), then the event as it ends; START = the event at once, no film;
		-- STOP ends it on every server (the CINEMATIC row's STOP stops only the film: the event still comes). PLAY's button says PLAYING while
		-- that film is up (live = "dropFilm")
		id = "event", title = "MONEY RUN",
		actions = {
			{ label = "PLAY", cmd = "event", args = { "play" }, live = "dropFilm", width = 104 },
			{ label = "START", cmd = "event", args = { "start" } },
			{ label = "STOP", cmd = "event", args = { "stop" }, style = "danger" },
		},
	},
	{
		-- RING RUN 2026-11-27 (Lib/AdminSky, Shared/AdminAbuse/SkyConfig): the third event. PLAY = the skydive's "event" film for every
		-- free player on every server (the drive up to Cloud Nine, then the skydive's opening), then SkyConfig.Total s of dives through
		-- the rings, every ring the server counts toward the SKY RING rims; START = the same with the short "run" film; STOP ends it on
		-- every server. PLAY's button says PLAYING while the film is up (live = "skyFilm")
		id = "sky", title = "RING RUN",
		actions = {
			{ label = "PLAY", cmd = "sky", args = { "play" }, live = "skyFilm", width = 104 },
			{ label = "START", cmd = "sky", args = { "start" } },
			{ label = "STOP", cmd = "sky", args = { "stop" }, style = "danger" },
		},
	},
	{
		-- MONEY DROP (Shared/AdminAbuse/DropConfig): every server drops the amount typed as money bags near its players over the minutes typed
		-- (blank = DropConfig.DefaultSeconds); START drops at once, STOP ends it on every server. A tool of its own, beside the MONEY RUN too.
		-- (Its PLAY, the drop film and then the drop, was here for a few hours on 2026-11-13: the film opens the MONEY RUN now.)
		id = "drop", title = "MONEY DROP",
		fields = {
			{ kind = "number", id = "amount", hint = "$" },
			{ kind = "number", id = "mins", hint = "Min" },
		},
		actions = {
			{ label = "START", cmd = "drop", args = { "start", "$amount", "$mins" }, needs = { "amount" } },
			{ label = "STOP", cmd = "drop", args = { "stop" }, style = "danger" },
		},
	},
	{
		-- your own cash set to what you type, in the [TEST] game only (Config.testTools: testOnly rows aren't drawn anywhere else, and the server
		-- refuses the command there)
		id = "mycash", title = "MY CASH", testOnly = true,
		fields = { { kind = "number", id = "amount", hint = "Cash" } },
		actions = { { label = "SET", cmd = "cash", args = { "$amount" }, needs = { "amount" } } },
	},
}
Config.PanelKey = Enum.KeyCode.P

---------------------------------------------------------------------------------------------
-- RUN FOR REWARDS (2026-11-05, user: "at the end of the chase, make sure players spawn back wherever they are , turn it to night if its not already.
-- Remove hud, and add a top bar that says "RUN FOR REWARDS" ... Have rewards increasing as the bar increases, and make the maximum reward after
-- 30minutes. 30 minutes the player gets an exclusive car paint. For the beginning of the chase it should start out with 1 cop and easy, and then scale
-- up a lot as time goes on after each reward. Add lines in the bar with rewards that start with more rewards and scale up over time. always make sure
-- its like ends in :00 ... make it almost impossible for people with normal car no upgrades, and much easier for people with max upgrades and easy for
-- people to complete that have every upgrade + aurora engine all of that").
-- As a player's film ends (or as they come into the world while it's on) the police come after them: one slow cop. Each mark passed makes the cops a
-- stage harder. The bar counts only while they're chased and driving (MinSpeed+, not on a stunt piece the cops don't follow onto), so hiding or
-- parking never fills it. ONE GO (user: "once the run for rewards is done its done"): caught, that player's run is over: what the marks paid stays,
-- nothing starts again, saved, so rejoining doesn't start it again either. The last mark gives the exclusive paint and ends it too. No fine, no chase
-- pot in the run. Nothing of it shows before the film is over (user: "make the ui only show up ... after cinematic ends").
-- Server: Lib/AdminRun; rules: Shared/AdminAbuse/RunRules; the bar: UI/AdminRunBar.
---------------------------------------------------------------------------------------------
Config.Run = {
	Window = 60 * 60, -- s from PLAY (or START) the run lasts on every server: the event's hour; the panel's STOP ends it sooner
	-- s, the bar end to end: the last mark. 10 minutes since 11-06 (user: "make timer 10mins total not 30. still keep the same hardness": the same ten
	-- stages and rewards, a minute each)
	Total = 10 * 60,
	MinSpeed = 12, -- studs/s over the ground: slower than this the bar doesn't count (so on foot it doesn't either). 20 until 11-06
	SlowGrace = 3, -- s it still counts after dropping under MinSpeed (a corner, a crash, a knock-down); parked longer, it stops (11-06: "not counting properly")
	-- The exclusive paint (a Config.Cosmetics.Paint row): only the last mark gives it. ADMIN GREEN since 2026-11-21 (user, after playing: "for the run
	-- from cia admin abuse i still see same icon for exclusive as before ... change the icon and color too using astra image", "this goes for both admin
	-- abuse"; asked what its last reward should be: "admin green paint + astra icon for that"): the same item as the Money Run's own ladder's last
	-- reward (Shared/AdminAbuse/EventConfig.PaintId). Until then "Blaze", shown as "Admin Blue": no longer given by the run, its row, art and moving
	-- tile stay, so everyone who earned it keeps it.
	-- ADMIN PURPLE 2026-11-28 (user: "do the run for rewards again -> instead of admin green, do a different admin color -> actually a diffferent
	-- texture too", then of three storm candidates "the purple thunder paint looks good"): "AdminPurple", a moving paint of purple storm arcs
	-- (Shared/Config Paint row AdminPurple), the Money Run's own-ladder paint too (EventConfig.PaintId, ADMIN RED 2026-11-28: "no 2 admin abuse
	-- events can give the same items" = a new edition of both events' prizes). No event gives Admin Green any more: its row, art and tile stay,
	-- everyone who earned it keeps it, and an Admin Green owner who finishes this run gets Admin Purple too.
	PaintId = "AdminPurple",
	-- The paint's own colours, for its last circle and results card (ADMIN PURPLE 2026-11-28, the builder's purples): PaintColor = its row's colour
	-- (78, 8, 128), PaintLabelColor = its door lines (220, 100, 255; the EXCLUSIVE word, the light of its ring and glow), PaintShine = a bright violet
	-- (150, 45, 240; the deeper waves in the word and the ring's middle, so the word reads purple and not the row's dark violet), PaintPlate = the
	-- results card's plate (86, 26, 148; its outline a darker shade of it). Admin Green's until 2026-11-28: 6, 58, 26 / 110, 255, 140 / 40, 235, 70,
	-- plate 14, 84, 38. Admin Blue's until 2026-11-21: 18, 70, 220 and 110, 205, 255 (its word's waves were a mix of those two).
	PaintColor = Color3.fromRGB(78, 8, 128),
	PaintShine = Color3.fromRGB(150, 45, 240),
	PaintLabelColor = Color3.fromRGB(220, 100, 255),
	PaintPlate = Color3.fromRGB(86, 26, 148),
	-- The paint as a reward (the bar's last circle, the results card): Config.runPaintLayers() below, the same picture as the Money Run's
	-- (Shared/EventCosmetics.paintPrize by PaintId: its own Astra picture once uploaded, else the shop's can with its bucket layer); where this build has
	-- none of those, the stand-in: PaintCan (the shop's can, NC_TRC_Icon_PaintBucket_Body) with PaintLayer (the shop's plain paint layer,
	-- NC_TRC_Icon_PaintBucket_Paint) tinted PaintColor. (Admin Blue's pictures until 2026-11-21: the can with its hex layer 119100638954746, = MenuKit
	-- .BucketGalaxy.AdminBlue, and its bucket NC_TRC_Icon_EventBucket 114612721228949: both still the shop's and garage's for Admin Blue.)
	PaintCan = 122253967811150,
	PaintLayer = 121741065889829,
	-- under it in place of its cash (that mark pays no cash since 11-06: user, "Drop the $50K"; "make it say EXCLUSIVE instead of 50k")
	PaintLabel = "EXCLUSIVE",
	-- the Roadster riding the end of the fill (user: "use a astra image for the top bar [roadster] car"): NC_TRC_Icon_RunCar, made with Codex (Astra) from
	-- the car's reference sheet, uploaded to North & Co. (assets/icons/runcar_512.png); 0 = the real car drawn in a ViewportFrame instead
	CarIcon = 129347045714000,
	CarIconAspect = 512 / 161,
	-- the marks, all on whole minutes, one a minute (11-06: the run is 10 minutes; they were at 1, 3, 5, 7, 10, 13, 16, 20, 25 and 30), the rewards as before.
	-- A crate mark gives its crate alone since 11-06 (the bar says "1 Crate" under it; asked whether its cash stays, the user: "Crate only"; they paid
	-- $5,000 / $10,000 / $20,000 / $40,000 too). The run pays $56,000 in all, 2 Street crates, 2 Pro crates and the paint.
	Marks = {
		{ at = 60, cash = 1000 },
		{ at = 120, cash = 2500 },
		{ at = 180, crate = "Street" },
		{ at = 240, cash = 7500 },
		{ at = 300, crate = "Street" },
		{ at = 360, cash = 15000 },
		{ at = 420, crate = "Pro" },
		{ at = 480, cash = 30000 },
		{ at = 540, crate = "Pro" },
		{ at = 600, paint = true }, -- the paint only (11-06, user: "Drop the $50K"; it paid $50,000 too)
	},
	-- The cops at each stage (stage = marks passed in this go, 0..9; row 1 is stage 0). from: the game's own police mode and level everything else comes
	-- from (the pull-over, flying cops, cops coming the other way, roadblocks, how hard they block). top: their top speed (studs/s), set against the cars
	-- (Config.stats): stock 120, Speed 5 160, + Hyper 180, + Aurora about 191, BOOST x 1.35 for a few seconds. A cop slower than your car can't pass it to
	-- block you. catchUp: how much faster they drive to close a gap. units: cops after you (the server's cap of 22 is shared out between everyone chased).
	-- own = true: that mode as the game plays it outside the run (its own cops, speeds, catch-up and caught bar), nothing for the car. The first minute is
	-- plain NORMAL (user 11-06: "first minute player gets chased but getting caught is very easy like regular medium mode for first minute"; was 1 slow
	-- cop at 90). The police code under all of it is the main game's (synced 11-06: "make police system like tesla roadster chase current system").
	Stages = {
		{ from = { "Normal", 1 }, own = true },
		{ from = { "Normal", 3 }, units = 2, top = 100, accel = 32, catchUp = 1.1 },
		{ from = { "Normal", 5 }, units = 3, top = 112, accel = 36, catchUp = 1.12 },
		{ from = { "Hard", 2 }, units = 4, top = 124, accel = 40, catchUp = 1.15 },
		-- (11-07 ~19:3xZ, user: "make the exclusive paint a little easier to get so make cops a little bit easier meaning less scale + tp at end": from
		-- the 4:00 stage on fewer, slower cops, closing in more gently; the stages before as they were. Until then: units 5 / 6 / 7 / 8 / 9 / 10,
		-- top 134 / 142 / 150 / 157 / 163 / 168, accel 44 / 48 / 52 / 56 / 60 / 64, catchUp 1.18 / 1.2 / 1.22 / 1.25 / 1.27 / 1.3)
		{ from = { "Hard", 4 }, units = 4, top = 132, accel = 43, catchUp = 1.17 },
		{ from = { "Extreme", 1 }, units = 5, top = 138, accel = 46, catchUp = 1.18 },
		{ from = { "Extreme", 3 }, units = 6, top = 144, accel = 49, catchUp = 1.2 },
		{ from = { "Extreme", 5 }, units = 6, top = 149, accel = 52, catchUp = 1.21 },
		{ from = { "Insane", 2 }, units = 7, top = 154, accel = 55, catchUp = 1.23 },
		{ from = { "Insane", 4 }, units = 8, top = 158, accel = 58, catchUp = 1.25 },
	},
	-- Teleports late in the run (11-07, the same ask: "tp at end"): from stage `from` on (5 = the 5:00 stage, EXTREME's and INSANE's cops), a cop left
	-- behind waits `after` x longer before it is teleported closer (ChaseConfig Recycle.After), only once `far` x further off (Recycle.Far), lands
	-- `land` x further back (Recycle.Land), one per `every` x as long (Recycle.Every); `share` x as many of the oncoming cops come teleported into your
	-- path (Oncoming.Teleport.Share), their waves `oncoming` x further apart (Oncoming.Every). 1 = the mode's own; RunRules.difficulty.
	Teleports = { from = 5, after = 1.6, far = 1.2, land = 1.25, every = 1.6, share = 0.5, oncoming = 1.5 },
	-- Boxed in late in the run (the same ask): from stage `from` on, the mode's box rule (two cops within PullOver.BoxRadius of a car slower than
	-- BoxSpeed fill the caught bar: EXTREME / INSANE 70 studs/s, a car slowing for a corner) counts only under `speed` x BoxSpeed. 1 = the mode's own
	Box = { from = 5, speed = 0.8 },
	-- The first minute (stage 0), on the game's own "first ever chase" rules (ChaseConfig.FirstChase: the cops hold a gap behind you, never ram, nothing
	-- in front of you, the caught bar slow and never full): `gap` studs back until `upTo` s of the run (user 11-06: "First 30s of the chase police spawn
	-- but far away -> 30s after that its very easy they still dont get you"). RunRules sets the table's RunGentle; ChaseService / PoliceService hooks.
	Opening = { { upTo = 30, gap = 150 }, { upTo = 60, gap = 22 } },
	-- The car on top of that (RunRules.power: 0 stock .. 1 every upgrade maxed with the Aurora engine; top speed counts most, then the Handling and JETS
	-- levels): a weaker car gets up to WeakUnits more cops.
	Power = { TopFrom = 120, TopTo = 191, Top = 0.7, Handling = 0.15, Jets = 0.15 },
	WeakUnits = 2,
	-- The time to pull you out (the caught bar's three times: the pull-over hold, the officer's run, his wait at the door) x this, by stage (row 1 =
	-- stage 0, the gentle minute: as the game's), from a stock car's row to a maxed car's by RunRules.power: slower than the game's at first, far
	-- quicker by the end, quickest for a stock car (user 11-06: "make the timer to pull out player initially slower, obviously it should scale up lots
	-- especially for default car"; until then a weak car's hold alone went x 0.6 - 1, WeakHold). The game's own times under it: NORMAL 4.6 s in all,
	-- HARD 2.95, EXTREME 2.05, INSANE 1.3 (ChaseConfig PullOver).
	Bar = {
		-- (11-07 ~19:3xZ, "a little easier": a little slower from the 4:00 stage on; until then stock 0.85 / 0.7 / 0.55 / 0.45 / 0.4 / 0.35,
		-- maxed 1.3 / 1.15 / 1 / 0.9 / 0.8 / 0.7)
		stock = { 1, 1.8, 1.4, 1.1, 0.9, 0.8, 0.66, 0.56, 0.52, 0.46 },
		maxed = { 1, 1.8, 1.6, 1.45, 1.35, 1.25, 1.12, 1.02, 0.94, 0.86 },
	},
	Tick = 0.25, -- s between the server's looks at each runner
	-- The film's music under the run (user: "play that audio using in the animation in game until the player gets caught"; Shared/AdminAbuse/RunMusic):
	-- sound = a Config.CineSounds row (the score: a 30 s loop, so it repeats). volume 0.5 = the radio's loudness at the default MUSIC setting (the score
	-- about -14 dB a window; the Late Night songs -17 to -19 at their own levels, the radio group at half). The car radios go to `radio` under it (0 =
	-- silent) and come back as it fades out: caught, the last mark, STOP, or out of the world.
	Music = { sound = "score", volume = 0.5, fadeIn = 1.5, fadeOut = 2, radio = 0 },
}

-- The run's paint as a reward's picture (the bar's last circle, the results card), bottom to top as { image, tint? } rows (2026-11-21): the same
-- picture as the Money Run's (Shared/EventCosmetics.paintPrize: the paint's own Astra picture once uploaded, else the shop's can with its bucket
-- layer), else the stand-in: PaintCan with PaintLayer tinted PaintColor. Never empty.
function Config.runPaintLayers(): { any }
	local R = Config.Run
	local ok, rows = pcall(function(): any
		local m = (script :: any).Parent.Parent:FindFirstChild("EventCosmetics")
		local EC = if m then (require :: any)(m) else nil
		return if type(EC) == "table" and type(EC.paintPrize) == "function" then EC.paintPrize(R.PaintId) else nil
	end)
	if ok and type(rows) == "table" and #rows > 0 then
		return rows
	end
	return { { "rbxassetid://" .. tostring(R.PaintCan) }, { "rbxassetid://" .. tostring(R.PaintLayer), R.PaintColor } }
end

---------------------------------------------------------------------------------------------
-- Sound. Every id loaded in this place in edit mode (AudioPlayer IsReady) and its level is set from its waveform: see
-- NOTES.md.
---------------------------------------------------------------------------------------------
-- An announcement's sound
Config.AnnounceSound = { id = "rbxassetid://15675043410", volume = 0.5 } -- Roblox_UI_Tonal_Stinger, the game's own claim sound
-- A key tick as it types (every second letter): the film's phone keys, Roblox_UI_Small_Click. Level by its waveform, not heard.
Config.TypeSound = { id = "rbxassetid://15675032796", volume = 0.7, pitch = 1.7 }

-- The film's sounds (user: "sfx overall need to be better"). volume = the row's level, set from its waveform (tools/audio_probe.lua: nobody here can
-- listen; the numbers in the comments are RMS at volume 1). timePos skips a file's silence; dur stops a long file, with a short fade; region loops a part
-- of it; muffle: its highs go on an INT shot; voices: it can overlap itself. Licensed library sounds wherever one fits (Pro Sound Effects "PSE", APM).
Config.CineSounds = {
	-- loops, levelled shot by shot (CineShots mix). The engine and the far siren aren't here: the car's own, the game's Sounds.Siren.
	score = { id = "rbxassetid://137653609245859", volume = 0.5, loop = true }, -- "Iron Horizon (Action Movie Drum Sounds)"; runner-up 96879968020213 "Siege Protocol"
	air = { id = "rbxassetid://9112759541", volume = 3, loop = true, timePos = 4 }, -- PSE "City Night Ambience 1": distant traffic wash
	siren = { id = "rbxassetid://9117810961", volume = 1.5, loop = true, region = { 0.2, 4.4 }, muffle = true }, -- PSE "Police Siren Slow Vehicle Away 2": close, wailing, -21 dB (the game's own loop is -38 dB and far off)
	yelp = { id = "rbxassetid://9119165420", volume = 1, loop = true, region = { 0.5, 2.5 }, muffle = true }, -- PSE "Siren Yelp 1": the second cruiser, -19 dB
	jet = { id = "rbxassetid://9116930984", volume = 1.3, loop = true, timePos = 5 }, -- PSE "Mini Jet Car": rumble, whistle and air, -18 dB, under the game's FLY hiss
	heart = { id = "rbxassetid://9043365842", volume = 1.5, loop = true }, -- "HEARTBEAT 02 96BPM" (Epic Score): -8 dB peaks, all under 300 Hz: a phone's speaker won't carry it, headphones will
	-- pass-bys
	whoosh = { id = "rbxassetid://9126229255", volume = 0.7, voices = 3 }, -- PSE "Whoosh By Fast Airy" (the premiere's)
	whooshLow = { id = "rbxassetid://9126228629", volume = 0.9, pitch = 0.8, timePos = 0.3, voices = 2 }, -- PSE "Whoosh Back Zoom Swoosh Fast Camera" (the premiere's)
	passHero = { id = "rbxassetid://9114833254", volume = 1.3, timePos = 0.75, voices = 2 }, -- PSE "Hot Rod Fast Maneuvers 6": up to -13 dB at 1.79-1.97 s, then away
	passCop = { id = "rbxassetid://9114831500", volume = 0.9, timePos = 0.4, voices = 2 }, -- PSE "Hot Rod Fast Maneuvers 8": -15 dB at 0.87 s, for a cruiser
	zoom = { id = "rbxassetid://9116413655", volume = 0.55, timePos = 0.6 }, -- PSE "Magic Swoosh Fast Zooming Pass Bys 11": -7 dB at 1.31 s, an engine-like hum: the fly-off
	-- rises
	hookRise = { id = "rbxassetid://1843084040", volume = 0.7, timePos = 6.1, dur = 2.25 }, -- APM "Speed Rise": up to -12 dB at 8.2 s: the first frame into the pass
	jetRise = { id = "rbxassetid://1837834486", volume = 0.95, timePos = 5.4, dur = 3.7 }, -- APM "RISER-Jet Engine Riser": -26 dB up to -10 dB at 8.9 s, a hard stop at 9: peaks as the jets fire
	-- big hits
	hit = { id = "rbxassetid://1842491883", volume = 1, dur = 3 }, -- APM "Trailer Hit 1": -11 dB, almost all low
	crashHit = { id = "rbxassetid://9040553272", volume = 1.1, dur = 3 }, -- "Stealth Mode Crash Hit": -14 dB, full range
	metalHit = { id = "rbxassetid://1842491541", volume = 1, dur = 2.5 }, -- APM "Metallic Hit 8": -15 dB
	whomp = { id = "rbxassetid://9116907950", volume = 1 }, -- PSE "Metal Whomps Deep Pounding Impacts 8": -10 dB, short, low
	-- tyres
	tyres = { id = "rbxassetid://9120079072", volume = 0.9 }, -- PSE "Tire Swerve Multiple Variations 1"
	drift = { id = "rbxassetid://9120400216", volume = 1.0 }, -- PSE "Vehicle Swerve Twice 1"
	brake = { id = "rbxassetid://9113661285", volume = 1.3, timePos = 0.45 }, -- PSE "Cadillac Peel Out Tire Screech 2"
	skid = { id = "rbxassetid://9120398310", volume = 1.2, timePos = 2.2, dur = 1.7 }, -- PSE "Vehicle Skids In Fast 2": long corner skids, -15 to -25 dB from 2.3 s
	skidStop = { id = "rbxassetid://9120397746", volume = 0.8, voices = 2 }, -- PSE "Vehicle Skid In Fast Long Skid Stop Cu 1": multiple tyres, -13 dB
	-- the crash
	crash = { id = "rbxassetid://9116546358", volume = 1, timePos = 0.25, dur = 2.2 }, -- PSE "Metal Crash 3": huge impact, debris
	crashLow = { id = "rbxassetid://9114063800", volume = 0.8, timePos = 0.12 }, -- PSE "Destroying A Car Metal Dinging Hits 4"
	glass = { id = "rbxassetid://9118763010", volume = 2.5, timePos = 0.8, dur = 1.5 }, -- PSE "Safety Glass 1"
	burn = { id = "rbxassetid://9113215181", volume = 0.7, timePos = 0.6, dur = 1.3 }, -- PSE "Auto Metal Burn 1": rattling, flaming
	-- the barricade
	door = { id = "rbxassetid://9113205534", volume = 6, timePos = 0.15, dur = 0.5, voices = 2 }, -- PSE "Audi Car Trunk Opening Closing 1": the thunk, -36 dB
	-- the flip
	jets = { id = "rbxassetid://10185333704", volume = 0.9, pitch = 0.9 }, -- the game's FLY hum (EngineSoundController): nearly all hiss
	floatAir = { id = "rbxassetid://9043345004", volume = 0.6, timePos = 0.6, dur = 1.3 }, -- "Reverse Noise Verb Tail 10" (Epic Score)
	landing = { id = "rbxassetid://9113433414", volume = 1.6, timePos = 0.15 }, -- PSE "Bicycle Tire Impact Truck Body 3": booming hits
	landingLow = { id = "rbxassetid://9113805607", volume = 3, timePos = 0.26, voices = 2 }, -- PSE "Cinder Block Impact Falling To Dirt 5": deep thump
	scrape = { id = "rbxassetid://9116893799", volume = 1.6, timePos = 0.2, dur = 1.1, voices = 2 }, -- PSE "Metal Tank Scrape 3"
	thud = { id = "rbxassetid://9113805607", volume = 2, timePos = 0.26, voices = 2 },
	-- the police
	radio = { id = "rbxassetid://9117172133", volume = 10, timePos = 0.8, dur = 2.85 }, -- PSE "Oregon Police 7": real police radio voices, -50 dB (so the limit, 10); the words can't be made out
	squelch = { id = "rbxassetid://9114311190", volume = 1, timePos = 1.0, dur = 0.4, voices = 2 }, -- PSE "Emergency Radio 2": the squelch, -23 dB
	-- the chief
	cloth = { id = "rbxassetid://79022491459208", volume = 0.8, timePos = 1.35, dur = 0.55 }, -- "Cloth Sounds"
	beep = { id = "rbxassetid://15675032796", volume = 2.6, pitch = 1.7, voices = 2 }, -- Roblox_UI_Small_Click, high: a phone's keys
	ring = { id = "rbxassetid://9119452433", volume = 2.4, timePos = 0.4, dur = 0.44 }, -- PSE "Speaker Phone Pick Up Dial Tone Ring 2"
	-- his steps: a thud and a heel on concrete. Bare names, no PSE footstep found: the likeliest here to be wrong; runner-up 73733511508838 "Concrete Footsteps"
	step1 = { id = "rbxassetid://73316535929963", volume = 3.2 }, -- "Step_Concrete_L3": -24 dB, half of it low
	step2 = { id = "rbxassetid://73316535929963", volume = 3.2, pitch = 0.93 },
	heel = { id = "rbxassetid://90239756821422", volume = 4, dur = 0.22, takes = { 0, 1.74, 4.04 } }, -- "Concrete footstep": three clean steps in the file, -36 dB, the click

	-- MORE LAYERS (user, 11-05: "add as many sfx from toolbox on your own now"). Same rule as above: levels from their waveforms, nobody has heard them.
	-- beds, levelled shot by shot (CineShots mix); each loops a steady part of its file (region), so it starts there again after a stop
	road = { id = "rbxassetid://9112734197", volume = 0.55, loop = true, region = { 20, 40 }, muffle = true }, -- PSE "1964 Cadillac Convertible, Constant Drive, Air Rumble": -18 dB, 95 % low: what's under a car at speed
	wind = { id = "rbxassetid://9116938734", volume = 0.8, loop = true, region = { 2, 26 }, muffle = true }, -- PSE "Missile Air, Air Rushing By": -25 dB
	fire = { id = "rbxassetid://9112906846", volume = 4, loop = true, region = { 8, 32 } }, -- PSE "Wind Whipped Fire 1": roar and gusts, -36 dB: the wreck
	idle = { id = "rbxassetid://9112734734", volume = 0.3, loop = true, region = { 44, 54 } }, -- PSE "1969 Chevrolet Chevelle, Long Idle": a V8 standing, -20 dB: the cruisers
	scene = { id = "rbxassetid://9112737023", volume = 0.5, loop = true, region = { 4, 34 } }, -- PSE "Accident Scene 3": sirens, walla, police radios, footsteps, far helicopter, -26 dB: round the police
	heli = { id = "rbxassetid://9113417360", volume = 0.5, loop = true, region = { 8, 40 } }, -- PSE "Bell Huey Helicopter Hover, Hovering Fly By 1": chop and whine, -29 dB: far overhead, nearer by the last word
	weightless = { id = "rbxassetid://9112795295", volume = 1, loop = true, region = { 16, 44 } }, -- PSE "Hollow Rumble 1": deep steady drone, -26 dB, 94 % low: the float
	-- the car going by
	elecPass = { id = "rbxassetid://9114239752", volume = 0.7, timePos = 1.35, voices = 2 }, -- PSE "Electric Car Pass By Airy Whirring Whine 10": -16 dB, 0.5 s in: the Roadster's own whine under its pass-bys
	whooshBig = { id = "rbxassetid://9120697840", volume = 0.6, timePos = 0.6, dur = 2, voices = 2 }, -- PSE "Whoosh By Howling Wind Light Rumbling 3": -15 dB, 0.7 s in
	hornPass = { id = "rbxassetid://9114825446", volume = 0.5, timePos = 1.5, dur = 1.3 }, -- PSE "Horn Pass By 1, Doppler": -12 dB, 0.5 s in: the street car by the lens
	drag = { id = "rbxassetid://9116531936", volume = 0.6, timePos = 2.7, dur = 0.5 }, -- PSE "Metal Bumper Drag 1": gritty on pavement, -18 dB: sparks
	-- BOOST and the jets
	flame = { id = "rbxassetid://9117983331", volume = 0.6, timePos = 0.5, voices = 3 }, -- PSE "Pyro Fire Ball Burst 5": a gas whoof, -8 dB, 0.12 s in, 97 % low
	flameBy = { id = "rbxassetid://9114463208", volume = 0.7, timePos = 0.25, voices = 2 }, -- PSE "Flame Licks 7": thick fire whoosh by, -18 dB
	thruster = { id = "rbxassetid://9120010568", volume = 0.9, voices = 2 }, -- PSE "Thruster Blast 23": fiery, air pressure, hissing decay, -17 dB
	whine = { id = "rbxassetid://9125390323", volume = 0.4, timePos = 0.25, dur = 1.2 }, -- PSE "Bell Huey Helicopter Wind Ups Whine Fast Rise 2": up to -17 dB, 0.9 s in: something winding up
	blowoff = { id = "rbxassetid://9116496074", volume = 2, dur = 0.35 }, -- PSE "Medium Pressure Air Release 6": a hiss, -31 dB: BOOST letting go
	-- tyres
	chirp = { id = "rbxassetid://9126104014", volume = 0.9, timePos = 1.18, dur = 0.3, voices = 2 }, -- PSE "Tire Chirp Engine Car In Short Punchy Skids 1": -19 dB
	-- the crash
	rolling = { id = "rbxassetid://1841354543", volume = 0.6, timePos = 0.35, dur = 2 }, -- APM "Deep Gaia Rolling Impact 3": -9 dB, 0.3 s in, 95 % low
	sub = { id = "rbxassetid://9119661508", volume = 0.8, timePos = 0.08, dur = 1.6, voices = 2 }, -- PSE "Sub Boom Slapback Element 2": -10 dB, 0.1 s in, 96 % low: a phone's speaker won't carry it
	junk = { id = "rbxassetid://9116714072", volume = 0.3, timePos = 0.45, dur = 1.4 }, -- PSE "Metal Junk 1": pieces bouncing on concrete, -13 dB
	glassFall = { id = "rbxassetid://9118763999", volume = 0.6, timePos = 2.55, dur = 1 }, -- PSE "Safety Glass 1, Debris Fall Off Auto": -19 dB
	hubcap = { id = "rbxassetid://9116741903", volume = 0.6, timePos = 5.2, dur = 1.3 }, -- PSE "Metal Lid Wobble Spin Settle" ("Hubcap Wobble"): -20 dB, spins out by itself at 6.45 s
	hornStuck = { id = "rbxassetid://9120382617", volume = 0.3, timePos = 1.12, dur = 0.9 }, -- PSE "Vehicle Horn 3": one long blast, -19 dB: the wreck's horn stuck on
	-- inside the car
	gear = { id = "rbxassetid://9112940977", volume = 2.5, timePos = 0.22, dur = 0.3 }, -- PSE "1963 Porsche, Interior, Shift Lever": a clunk, -24 dB
	seat = { id = "rbxassetid://9118896854", volume = 2.5, timePos = 0.08, dur = 0.9, voices = 2 }, -- PSE "Seat Movement 2": shifting, thuds, squeaks, -29 dB
	leather = { id = "rbxassetid://9116257394", volume = 1.5, timePos = 3.95, dur = 0.45 }, -- PSE "Leather Strain 3": -28 dB: hands tight on the wheel (the snap at 4.5 s stays out)
	pedal = { id = "rbxassetid://9125571873", volume = 0.8, timePos = 0.95, dur = 0.5 }, -- PSE "Gas Pedal CU": -26 dB
	cabinHit = { id = "rbxassetid://9114850018", volume = 0.8, timePos = 0.98, dur = 0.5 }, -- PSE "Human Body Impact On Vehicle 8": -19 dB: thrown into the seats
	springs = { id = "rbxassetid://9120367386", volume = 0.7, timePos = 0.85, dur = 0.8, voices = 2 }, -- PSE "Vehicle Brake Squeaks Ronks 6": a deep metal groan, -14 dB: bottoming out
	-- swells that stop dead on the moment
	reverse = { id = "rbxassetid://9043343290", volume = 0.5, timePos = 2.6 }, -- Epic Score "REVERSE NOISE HARD END 08": ends dead at 3.68 s, -12 dB: into the shock
	reverseLand = { id = "rbxassetid://1837834257", volume = 0.55, timePos = 1.9 }, -- APM "REVERSE HARD STOP-Noise Build 01": ends dead at 3.40 s, -12 dB: into the landing
	braam = { id = "rbxassetid://1835341617", volume = 0.8, timePos = 0.05 }, -- APM "Annihilation Begins Hit": -12 dB with a long tail: the last word
	-- the police
	boots = { id = "rbxassetid://79094616383085", volume = 1.5, pitch = 1.5, dur = 0.75 }, -- "run1 Asphalt", a bare upload: no library running feet found: -27 dB
	blat = { id = "rbxassetid://9119159510", volume = 0.35 }, -- PSE "Siren Blat 1": a cruiser's whoop, -13 dB
	whistle = { id = "rbxassetid://9117817730", volume = 0.35 }, -- PSE "Police Whistle Long Short 8": -18 dB
	radioFar = { id = "rbxassetid://9117772624", volume = 1, timePos = 1.2, dur = 1.1 }, -- PSE "Police Radio 1": short bursts of jargon, -26 dB: another radio, in the background
	radioFar2 = { id = "rbxassetid://9117804713", volume = 4, timePos = 0.8, dur = 1.4 }, -- PSE "Police Radio Operators 14": -40 dB
	keys = { id = "rbxassetid://9116177077", volume = 0.2, timePos = 0.3, dur = 0.65, voices = 2 }, -- PSE "Keys Movement 2": jingling, -12 dB, 91 % high: belts on the move, loose things in the float
	dogTags = { id = "rbxassetid://9125490846", volume = 0.7, timePos = 0.15, dur = 1.1 }, -- PSE "Dog Tags Rattles Metal Jingle 2": -26 dB
	phoneClick = { id = "rbxassetid://9125986421", volume = 6, timePos = 0.1, dur = 0.25 }, -- PSE "Speaker Phone, Pick Up": the click, 0.1 s in, -41 dB

	-- THE USER'S PICKS (11-05), other people's public uploads. Levels from their waveforms (tools/audio_probe.lua); nobody here has heard them.
	-- (voice = true: a voice played as a one-shot keeps its own level; CineBed's leveling by shot leaves it alone. 11-06, user: "check if one of the
	-- lines might be way too quiet or not firing": the leveling had cut the friend's "Woah!" 7.5 dB under the landing, 21 dB under what was round it)
	scream = { id = "rbxassetid://75049633628598", volume = 1.2, timePos = 0.4, voice = true }, -- "Work at a pizza place scream": silence to 0.43 s, the scream to 1.25 (-18 to -26 dB), then nothing
	pullOver = { id = "rbxassetid://1114347480", volume = 0.7, eq = { 0, 0, -8 }, voice = true }, -- "LCPD 'Pull over!'": a loudspeaker, the words 0-0.7 s at -10 to -15 dB (peaks at full scale), gone by 1.1 s; highs down a little: heard from inside the car
	woah = { id = "rbxassetid://89349263625057", volume = 1, timePos = 0.2, voice = true }, -- "woah": silence to 0.25 s, the voice to 1.1 (-22 to -33 dB); its own level (user: "dont make this one quieter this is good volume")
	-- the star's twinkle as the Roadster goes (user 11-06: "make sparkle sound '118315466257318'"; CineShots GONE_TWINKLE): a 696 Hz chime, 2.32 s, ringing
	-- out over about 1.1 s; -16.1 LUFS momentary at 1, by the same meter as the dialogue (the officer's line -24.0 at 1, played at 4): 1 = 4 dB under
	-- the dialogue, the passenger's level. Its own level, not the shot's (voice)
	sparkle = { id = "rbxassetid://118315466257318", volume = 1, voice = true },
}
-- Loops set by the film: engine x its tier's own volume x this, siren = this
Config.CineLevels = { engine = 1.4, engineIn = 1.2, sirenFar = 10 } -- the game's siren is a quiet, far-off file (RMS 0.011): 10 is Sound's limit; the chief's scenes only
-- Everything but the voices, by shot (11-06 leveling; CineAudio multiplies a shot's loops and the one-shots and steps fired in it): the opening chase
-- peaked about 8 dB over the dialogue and the crash, jets, landing and fly-off 6-7 dB; now no moment of a shot is more than about 3 dB over the
-- dialogue, a shot of 1.2 s or more averages at it or under, and under a line the rest is 5-10 dB below the words. A shot not named = 1.
-- (11-06 later: the passenger 4 dB under the dialogue, user "the voicelines also of the passenger need to be quieter", and his new scream: whoa 0.62 -> 0.42,
-- slam 0.58 -> 0.42, set 0.85 -> 0.5, so each of his lines is still 2-5 dB over the rest; tools/film_loudness.py)
Config.CineBed = {
	hook = 0.6, eyes = 0.84, turn = 0.68, copturn = 0.6, impact = 0.6, wreck = 0.7, whoa = 0.42, roof = 0.94, behind = 0.47, set = 0.5,
	pull = 0.69, jets = 0.68, over = 0.76, upside = 0.88, land = 0.71, slam = 0.42, flyoff = 0.69, gone = 0.75,
}

return Config
