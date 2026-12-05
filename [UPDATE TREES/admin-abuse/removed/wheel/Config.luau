--!strict
-- AdminAbuse/Config: every number, id and row of the Admin Abuse feature (2026-11-04, user: "add admin abuse panel that
-- will apply to all servers ... a wheel spin ... it either lands on a timer that has a $ multi, a crate, or something
-- else"). Read by the server (Services/AdminAbuseService) and the client (Controllers/AdminAbuseController, UI/AdminWheel,
-- UI/AdminAbusePanel, Shared/AdminAbuse/Cine*): nothing here is secret, the server re-checks everything.
-- Adding a wheel slice or a panel row is a table row here, nothing else.

local Config = {}

-- WHO: user ids. Jump Verity's admin check is one user id and no group rank, so this has no group rule either
-- (AdminGroup = { id = 427251353, rank = 254 } turns a rank check on for North & Co.).
Config.Admins = {
	[79943553] = true, -- Cedar_RB
}
Config.AdminGroup = nil :: { id: number, rank: number }?

-- ALL SERVERS: MessagingService topic and MemoryStore map. Studio and place 0 never touch them: a local loopback stands in.
Config.Topic = "TRC_AdminAbuse_v1"
Config.StateMap = "TRC_AdminAbuse_State_v1"
Config.StateTtl = 6 * 3600 -- s a state row lives in the MemoryStore
Config.PollEvery = 8 -- s between a server's reads of that row (+ up to 2 s random)
Config.PublishRetries = 6

Config.CommandGap = 0.4 -- s between two panel commands from one admin
Config.MessageMax = 160 -- characters
Config.MessageTime = 7 -- s an announcement stays up
Config.MaxCashMulti = 10
Config.MaxBoostSeconds = 2 * 3600
Config.MaxCountdownSeconds = 24 * 3600

---------------------------------------------------------------------------------------------
-- The wheel. 8 slices, slice 1 on top at angle 0, then clockwise. kind:
--   "cash"   every dollar earned in play x mult for secs (HUD timer; Shared/AdminAbuse/State.cashMulti)
--   "crate"  n crates into the inventory (ShopService:giveCrate)
--   "drop"   cash straight away (DataService:addCash)
-- weight: chance relative to the others. fill: the slice's colour. A row's look is its own: icon + one short number.
---------------------------------------------------------------------------------------------
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

Config.Wheel = {
	Lead = 1.6, -- s from the packet to the spin: every server has heard by then (a late one joins mid spin)
	SlideIn = 0.6, -- s after its start it has arrived; it starts coming at SlideAfter, once the HUD has begun to clear
	SlideAfter = 0.12,
	Spin = 5.6, -- the pack's Quint-out spin, a bit longer since this one reads from across the screen
	Turns = 8, -- whole turns before the landing
	Settle = 0.3, -- the last nudge onto the slice's centre (the pack's Back ease)
	Hold = 2.6, -- s the result stays up
	SlideOut = 0.35,
	-- The left HUD: out as the wheel comes in, back as it leaves (UI/AdminWheel; the cash bar never moves)
	HudOut = 0.32,
	HudBackAfter = 0.08, -- s after the hold ends
	HudBack = 0.42,
	-- HALF a wheel shows: its centre on the screen's left edge. Radius: this share of the whole screen's height, capped by this
	-- share of its width (so a phone gets the same proportion as a monitor; one rule for every device). CentreY: where its centre
	-- stands up the screen. DisplayOrder: under everything (the HUD 50, Roblox's own thumbstick 0), so the touch controls and the
	-- cash bar stay drawn over it.
	RadiusH = 0.47,
	RadiusW = 0.40,
	CentreY = 0.5,
	DisplayOrder = -1,
	GrantGrace = 60, -- s after the landing a player who has just joined still gets a crate or a cash drop
	Slices = {
		{ id = "x2", kind = "cash", mult = 2, secs = 300, weight = 26, fill = rgb(30, 104, 62), text = "x2", sub = "5:00" },
		{ id = "street", kind = "crate", crate = "Street", n = 1, weight = 20, fill = rgb(44, 74, 128), icon = "crate_street", text = "x1" },
		{ id = "drop5", kind = "drop", cash = 5000, weight = 18, fill = rgb(20, 86, 96), icon = "cash", text = "5K" },
		{ id = "x3", kind = "cash", mult = 3, secs = 180, weight = 12, fill = rgb(116, 84, 18), text = "x3", sub = "3:00" },
		{ id = "pro", kind = "crate", crate = "Pro", n = 1, weight = 6, fill = rgb(84, 44, 132), icon = "crate_pro", text = "x1" },
		{ id = "drop10", kind = "drop", cash = 10000, weight = 10, fill = rgb(20, 86, 96), icon = "cash", text = "10K" },
		{ id = "x5", kind = "cash", mult = 5, secs = 60, weight = 3, fill = rgb(146, 28, 38), text = "x5", sub = "1:00" },
		{ id = "street2", kind = "crate", crate = "Street", n = 2, weight = 5, fill = rgb(44, 74, 128), icon = "crate_street", text = "x2" },
	},
}

function Config.sliceById(id: string): (any, number?)
	for i, s in Config.Wheel.Slices do
		if s.id == id then
			return s, i
		end
	end
	return nil, nil
end

-- A weighted pick (server only). rng: a Random.
function Config.rollSlice(rng: Random): string
	local total = 0
	for _, s in Config.Wheel.Slices do
		total += s.weight
	end
	local x = rng:NextNumber() * total
	for _, s in Config.Wheel.Slices do
		x -= s.weight
		if x <= 0 then
			return s.id
		end
	end
	return Config.Wheel.Slices[1].id
end

-- When the wheel's spin ends, seconds after its start.
function Config.wheelLands(): number
	return Config.Wheel.SlideIn + Config.Wheel.Spin + Config.Wheel.Settle
end

---------------------------------------------------------------------------------------------
-- The cinematic. Times of its shots are in Shared/AdminAbuse/CineShots.
---------------------------------------------------------------------------------------------
Config.Cine = {
	Lead = 10, -- s from the packet to the picture: every client builds the stage and every server has heard by then
	BarsClose = 0.9, -- s the bars take to close before the picture starts
	BarsOpen = 0.8, -- s they take to part onto the first shot
	BarShare = 0.128, -- each bar's height on 16:9: the master every shot is framed on
	-- The picture is 2.39:1 on every screen, as in the reference (the bars take what's left, at least MinBar a side), and the lens
	-- follows, so a phone and a tablet see the very same picture as a monitor (CineDirector: fovK).
	Aspect = 2.39,
	MinBar = 0.035,
	HeroLights = 0.45, -- the Roadster's own lamps x this in the film: at full strength they burn the wet road white
	Grace = 6, -- s past its end the server holds a player frozen if their client never says it's done
	StageAt = Vector3.new(12000, 300, -12000), -- far off the map (x -1624..2924, z -2274..3674): nothing there to see
	Length = 51.2, -- s of picture: Shared/AdminAbuse/CineShots.Length (it checks)
	-- The world's own sounds fade this fast as the bars close (WorldQuiet: radio included)
	WorldFade = 0.7,
}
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
		hair = 9243992729, -- "Short and Sleek - Black" (Roblox, free)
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
		hair = 9243976603, -- "Short Fringe - Brown" (Roblox, free)
		skin = rgb(236, 190, 150), suit = rgb(110, 26, 30), legs = rgb(30, 34, 46), shoes = rgb(24, 24, 28),
	},
}
-- The stage's buildings: which low-part map buildings AdminAbuseService copies to ReplicatedStorage (CineStage places them).
Config.StageKit = { "building_01", "building_02", "building_03", "building_04", "building_09", "building_12" }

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
Config.Voice1Id = 0
Config.Voice2Id = 0
Config.Voices = {
	{
		key = "Voice1", length = 3.32, volume = 1.2, voiceId = "3", ttsPitch = -1,
		text = "ARH! You idiots still haven't got that car!",
		lines = { { 0.13, 0.75, "ARH!" }, { 0.88, 3.05, "You idiots still haven't got that car!" } },
		-- the mouth: the file's loudness, 15 values a second (0 shut, 1 wide)
		envRate = 15,
		env = { 0, 0.06, 0.61, 0.89, 1, 0.98, 0.63, 0.24, 0.13, 0.1, 0.02, 0.04, 0.04, 0.05, 0.29, 0.52, 0.06, 0.02, 0.27, 0.66, 0.77, 0.79, 0.29, 0.04, 0.04, 0.03, 0.66, 0.75, 0.85, 0.57, 0.51, 0.64, 0.29, 0.73, 0.17, 0.4, 0.38, 0.09, 0.36, 0.77, 0.86, 0.84, 0.66, 0.26, 0.06, 0.02, 0, 0, 0, 0 },
	},
	{
		key = "Voice2", length = 4.44, volume = 1.2, voiceId = "3", ttsPitch = -1,
		text = "Call backup and get the CIA! You guys will get me that car!",
		lines = { { 0.13, 2.02, "Call backup and get the CIA!" }, { 2.21, 4.24, "You guys will get me that car!" } },
		envRate = 15,
		env = { 0, 0.17, 0.46, 1, 0.85, 0.66, 0.57, 0.76, 0.43, 0.52, 0.81, 0.42, 0.73, 0.34, 0.08, 0.81, 0.48, 0.25, 0.62, 0.04, 0.13, 0.67, 0.8, 0.71, 0.61, 0.67, 0.57, 0.39, 0.13, 0.07, 0.02, 0.05, 0.06, 0.07, 0.15, 0.88, 0.93, 0.4, 0.77, 0.69, 0.35, 0.87, 0.5, 0.07, 0.8, 0.5, 0.38, 0.77, 0.5, 0.7, 0.29, 0.07, 0.28, 0.47, 0.98, 0.97, 0.92, 0.89, 0.77, 0.54, 0.26, 0.12, 0.06, 0.01, 0, 0, 0 },
	},
}
function Config.voiceAsset(i: number): string
	local id = if i == 1 then Config.Voice1Id else Config.Voice2Id
	return if type(id) == "number" and id > 0 then "rbxassetid://" .. id else ""
end

---------------------------------------------------------------------------------------------
-- Admin panel, as data (as Jump Verity's PanelConfig). UI/AdminAbusePanel draws exactly this.
--   fields: { kind = "text" | "number", id, hint, row (same row = side by side), wide }
--   actions: { label, cmd, args ("$field" = that field's value), style = "danger" | nil, needs = { field ids } }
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
			{ kind = "number", id = "mins", hint = "Min", row = 1 },
			{ kind = "number", id = "secs", hint = "Sec", row = 1 },
		},
		actions = {
			{ label = "START", cmd = "countdown", args = { "$mins", "$secs" } },
			{ label = "CLEAR", cmd = "countdown", args = { "stop" }, style = "danger" },
		},
	},
	{
		id = "boost", title = "CASH",
		fields = {
			{ kind = "number", id = "mult", hint = "x", row = 1 },
			{ kind = "number", id = "mins", hint = "Min", row = 1 },
			{ kind = "number", id = "secs", hint = "Sec", row = 1 },
		},
		actions = {
			{ label = "START", cmd = "boost", args = { "$mult", "$mins", "$secs" }, needs = { "mult" } },
			{ label = "STOP", cmd = "boost", args = { "stop" }, style = "danger" },
		},
	},
	{
		id = "wheel", title = "WHEEL",
		options = "slices", -- one chip per Wheel.Slices row, blank = weighted random
		actions = { { label = "SPIN", cmd = "wheel", args = { "$slice" } } },
	},
	{
		id = "cine", title = "CINEMATIC",
		actions = {
			{ label = "PLAY", cmd = "cine", args = { "play" } },
			{ label = "STOP", cmd = "cine", args = { "stop" }, style = "danger" },
		},
	},
}
Config.PanelKey = Enum.KeyCode.P

---------------------------------------------------------------------------------------------
-- Sound. Every id loaded in this place in edit mode (AudioPlayer IsReady) and its level is set from its waveform: see
-- NOTES.md. Wheel: the pack's Tick and Chosen, RewardScreen's Unlock.
---------------------------------------------------------------------------------------------
-- The pack's own Tick / Chosen / Popup (fallback: the game's licensed UI sounds while they don't load: UI/AdminWheel checks).
Config.WheelSounds = {
	Tick = { id = "rbxassetid://74556331040234", volume = 1.2, fallback = "rbxassetid://15675032796", fallbackVolume = 2.4 },
	Chosen = { id = "rbxassetid://134824774833630", volume = 0.5, fallback = "rbxassetid://15675043410", fallbackVolume = 0.9 },
	Unlock = { id = "rbxassetid://107961216061061", volume = 0.5, fallback = "rbxassetid://128460880879263", fallbackVolume = 0.7 },
	Announce = { id = "rbxassetid://15675043410", volume = 0.5 }, -- Roblox_UI_Tonal_Stinger, the game's own claim sound
}

-- The film's sounds. volume = the row's level (read from its waveform; peaks land about RMS 0.25-0.35, the reference's mix sits
-- about 0.18). timePos skips a file's silence; dur stops a long file. Every id loads in this place (AudioPlayer IsReady).
Config.CineSounds = {
	-- loops, levelled shot by shot (CineShots mix). The engine and the siren aren't here: the car's own, Config.Sounds.Siren.
	score = { id = "rbxassetid://137653609245859", volume = 0.5, loop = true }, -- "Iron Horizon (Action Movie Drum Sounds)"; runner-up 96879968020213 "Siege Protocol"
	air = { id = "rbxassetid://9112759541", volume = 3, loop = true, timePos = 4 }, -- PSE "City Night Ambience 1": distant traffic wash
	-- pass-bys
	whoosh = { id = "rbxassetid://9126229255", volume = 0.7 }, -- PSE "Whoosh By Fast Airy" (the premiere's)
	whooshLow = { id = "rbxassetid://9126228629", volume = 0.9, pitch = 0.8, timePos = 0.3 }, -- PSE "Whoosh Back Zoom Swoosh Fast Camera" (the premiere's)
	passBy = { id = "rbxassetid://9113080188", volume = 1.2, timePos = 0.5 }, -- PSE "Airy Pass By Fast Breathing Rush Of Air 4"
	-- tyres
	tyres = { id = "rbxassetid://9120079072", volume = 0.9 }, -- PSE "Tire Swerve Multiple Variations 1"
	drift = { id = "rbxassetid://9120400216", volume = 1.0 }, -- PSE "Vehicle Swerve Twice 1"
	brake = { id = "rbxassetid://9113661285", volume = 1.3, timePos = 0.45 }, -- PSE "Cadillac Peel Out Tire Screech 2"
	-- the crash
	crash = { id = "rbxassetid://9116546358", volume = 1, timePos = 0.25, dur = 2.2 }, -- PSE "Metal Crash 3": huge impact, debris
	crashLow = { id = "rbxassetid://9114063800", volume = 0.8, timePos = 0.12 }, -- PSE "Destroying A Car Metal Dinging Hits 4"
	glass = { id = "rbxassetid://9118763010", volume = 2.5, timePos = 0.8, dur = 1.5 }, -- PSE "Safety Glass 1"
	-- the flip
	jets = { id = "rbxassetid://10185333704", volume = 0.9, pitch = 0.9 }, -- the game's FLY hum (EngineSoundController)
	floatAir = { id = "rbxassetid://9043345004", volume = 0.6, timePos = 0.6, dur = 1.3 }, -- "Reverse Noise Verb Tail 10" (Epic Score)
	landing = { id = "rbxassetid://9113433414", volume = 1.6, timePos = 0.15 }, -- PSE "Bicycle Tire Impact Truck Body 3": booming hits
	landingLow = { id = "rbxassetid://9113805607", volume = 3, timePos = 0.26 }, -- PSE "Cinder Block Impact Falling To Dirt 5": deep thump
	scrape = { id = "rbxassetid://9116893799", volume = 1.6, timePos = 0.2, dur = 1.1 }, -- PSE "Metal Tank Scrape 3"
	thud = { id = "rbxassetid://9113805607", volume = 2, timePos = 0.26 },
	-- the chief
	radio = { id = "rbxassetid://9112851363", volume = 6, timePos = 30, dur = 1.3 }, -- PSE "Radio Light Chatter 1"
	cloth = { id = "rbxassetid://79022491459208", volume = 0.8, timePos = 1.35, dur = 0.55 }, -- "Cloth Sounds"
	beep = { id = "rbxassetid://15675032796", volume = 2.6, pitch = 1.7 }, -- Roblox_UI_Small_Click, high: a phone's keys
	ring = { id = "rbxassetid://9119452433", volume = 2.4, timePos = 0.4, dur = 0.44 }, -- PSE "Speaker Phone Pick Up Dial Tone Ring 2"
	step1 = { id = "rbxassetid://73316535929963", volume = 3.2 }, -- "Step_Concrete_L3" (bare name: the likeliest here to be wrong; runner-up 73733511508838 "Concrete Footsteps")
	step2 = { id = "rbxassetid://73316535929963", volume = 3.2, pitch = 0.93 },
}
-- Loops set by the film: engine x its tier's own volume x this, siren = this
Config.CineLevels = { engine = 1.4, engineIn = 1.2, siren = 10 } -- the game's siren is a quiet file (RMS 0.011): 10 is Sound's limit

return Config
