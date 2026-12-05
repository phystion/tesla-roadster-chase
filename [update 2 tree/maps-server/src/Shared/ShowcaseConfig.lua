--!strict
--[[
	ShowcaseConfig: the main menu's backdrop (2026-10-23, user: "every 2 seconds or so, for intro
	title animation, make it so the tesla roadster with the wing is in a parking lot with it being
	bright and add camera cuts like referenced video"; the reference is a black car parked in an
	open lot in soft overcast daylight, filmed in slow drifting detail shots joined by hard cuts).

	LobbyScene picks what plays behind the TESLA ROADSTER CHASE logo and PLAY / GARAGE / SETTINGS
	(user, 10-23: "for intro animatiom we may eventually change back to what we have now so keep in
	mind": switching back is this ONE line):
	  "Showcase"  Shared/LobbyShowcase: your Roadster (your look, always with a wing) parked in a
	              real lot of the map, bright lobby look, hard cuts on the song's bars
	  "Chase"     Cinematic.MenuChase exactly as before: the police chase on the ring with your
	              avatar at the wheel, its six shots, engine / siren sounds and the traffic
	              hiding, in the world's own look (the 10-21 backdrop, untouched)
	MenuController reads it each time the menu opens (a change at runtime takes effect on the
	next menu open).
	The bright look is DayNightConfig.Overrides[Look] (DayNightController.setOverride), switched
	on and off by MenuController with the showcase, so the world's own look comes back on the
	frame the showcase stops (PLAY, GARAGE, the intro).

	Cuts on the beat (user, 10-23: "try to match cuts in intro to the beat of song", then "cuts are
	a little behind"): the showcase's clock IS the lobby song (ProgressConfig.MenuAudio.music,
	"mix_1", looped by MenuController): every frame it reads the Sound's TimePosition (a smoothed
	clock locked to it, so a late load, the loop wrap or a frame hitch never drifts it; a free clock
	only while no song plays; the song at volume 0 still drives it). Beat = the song's grid; the
	Sequence lists the shots in beats and adds up to exactly one song loop (16 bars), so every
	loop of the song plays the same cut list. BeatLead fires every cut that many seconds BEFORE its
	beat in the song's time (the picture appears a little after the frame is drawn and the beat is
	heard a little after TimePosition passes it: tune by ear here, one number).

	Shots are in the parked car's frame (origin on the ground under the car's centre, -Z = the
	car's nose, +X = the car's right): eye / aim from -> to over the shot (linear unless eased),
	fov from -> to (vertical degrees), and where the aim point lands on screen (sx, sy: fractions
	of the half width / half height from the centre, + = right / up). The menu column covers the
	left of the screen (user, 10-21: "the hud covers it on left"), so every subject sits right of
	centre; phones (short side under 520) add PhoneShiftX because the column is wider there.
	Side: the car's side the camera is on (L / R / C); the sequence alternates so no two cuts in a
	row look at the same side (user, 10-21: "the camera angles where its the same angle twice on
	same side we cant do that"). A sequence entry with reverse = true runs its shot's move
	backwards (the second half of the song: the same framings, the camera drifting the other way).
	Shots whose camera would sit in or look through the map are skipped (LobbyShowcase checks
	every shot against the map when it builds; the shot before holds through its beats; user, 10-21:
	"theres a angle where it looks straight into the brick").
]]

local ShowcaseConfig = {}

ShowcaseConfig.LobbyScene = "Showcase" -- "Showcase" (parked Roadster, bright lot) | "Chase" (the police chase)
ShowcaseConfig.Look = "Lobby" -- DayNightConfig.Overrides key while the showcase runs

-- Seconds each cut fires before its beat (see the header). + = earlier.
ShowcaseConfig.BeatLead = 0.1

-- The lobby song's beat grid ("mix_1" 71317326420730, Music\Intro\mix_1.wav, 39.621 s): measured
-- 2026-10-23 from the wav (spectral-flux onsets, tempo / phase fit): 97 BPM (the FL project's
-- tempo: 64 beats from the first one end 6 ms from the file's end), the first beat at 0.039 s, the
-- strong hits on the grid within 5 ms on average (2.508, 5.602, 6.223, 11.790, 17.984, 19.226,
-- 28.497, 37.152, 37.773 s); 64 beats = 16 bars = one loop of the file.
ShowcaseConfig.Beat = {
	bpm = 97,
	firstBeat = 0.039, -- s into the song
	loopBeats = 64, -- one song loop (16 bars of 4)
	freeLoop = 39.62, -- s: the loop of the free clock used while no song plays
	waitLoad = 3, -- s the clock holds on its first frame while the song is still loading
}

-- The cut list, one song loop: { shot, beats } in order, 64 beats in all. A bar = 4 beats =
-- 2.474 s (user: "every 2 seconds or so"); every shot is one bar, the first cut lands on the
-- song's first big hit (2.508 s, bar 1); bar 7 (17.36-19.83 s) is the song's busiest bar (hits at
-- 17.98, 18.30, 18.76, 19.23 s): two half-bar shots there.
ShowcaseConfig.Sequence = {
	{ shot = "Opening", beats = 4 }, -- bar 0
	{ shot = "HoodHigh", beats = 4 }, -- bar 1
	{ shot = "NoseLight", beats = 4 }, -- bar 2
	{ shot = "FrontWheel", beats = 4 }, -- bar 3
	{ shot = "Canopy", beats = 4 }, -- bar 4
	{ shot = "RearWing", beats = 4 }, -- bar 5
	{ shot = "WingClose", beats = 4 }, -- bar 6
	{ shot = "TailLight", beats = 2 }, -- bar 7, first half
	{ shot = "WheelRear", beats = 2 }, -- bar 7, second half
	{ shot = "Wide", beats = 4 }, -- bar 8
	{ shot = "HoodHigh", beats = 4, reverse = true }, -- bar 9
	{ shot = "NoseLight", beats = 4, reverse = true }, -- bar 10
	{ shot = "FrontWheel", beats = 4, reverse = true }, -- bar 11
	{ shot = "Canopy", beats = 4, reverse = true }, -- bar 12
	{ shot = "RearWing", beats = 4, reverse = true }, -- bar 13
	{ shot = "WingClose", beats = 4, reverse = true }, -- bar 14
	{ shot = "Wide", beats = 4, reverse = true }, -- bar 15
}

-- The wing the showcase car wears when the player has none equipped (user: "the tesla roadster
-- with the wing"): Config.Cosmetics.Wing id; a missing id falls back to the first wing item.
ShowcaseConfig.Wing = "Sport"

-- Where the car is parked: a point on a map part (its local X / Z, so a map edit that moves the
-- lot carries the car along), the car's heading (degrees about Y in the part's frame, 0 = the
-- car's nose along the part's -Z), and a fallback world frame for when the lot is not streamed in.
-- The Home lot (the spawn lot: always streamed in at join, since your character starts there):
-- in its east aisle between stall rows B and C, nose toward -Z, so the shots of the car's front
-- look across the lot to the pine forest beyond it (the reference's trees behind the car) and the
-- rear shots toward the downtown skyline.
ShowcaseConfig.Spot = {
	part = { "Home", "HomeLot", "LotSurface" },
	x = 22,
	z = 36,
	heading = 0,
	fallback = CFrame.new(-59, 0.36, 556),
	stream = 2, -- s: RequestStreamAroundAsync around the spot before building (bounded)
	restream = 15, -- s: asked again while the menu is up (the character may be far away)
}

-- Hidden on this client while the showcase runs (Shared/LocalHide; everything is put back on
-- stop): every player car (workspace.Cars), the AI traffic, police and effects, roadblocks, tyre
-- marks, nameplates and every player's character (yours too, it stands by your car in the lot).
ShowcaseConfig.Hide = {
	workspace = { "Cars", "LocalTraffic", "LocalEffects", "ChaseFx", "Wrecks", "_TyreMarks" },
	camera = { "Nameplates" },
	characters = true,
	checksPerFrame = 200, -- entries re-checked per frame (another script may have shown them again)
}

-- The world's sounds while the showcase runs (user, 10-23: "make sure in intro title you dont
-- hear any sounds in background in the menu"): Shared/WorldQuiet fades every world sound out on
-- this client (traffic, every car's engine / tyres / radio, yours too, the police sirens,
-- characters, props, the map's ambience, the in-car radio copy) and back in when the showcase
-- stops (PLAY, the first PLAY's intro, GARAGE / SHOP: those screens sound as before). The lobby
-- song and the menu's UI clicks are never touched. The "Chase" scene is not quieted (its own
-- engines and sirens are part of it).
ShowcaseConfig.Quiet = {
	enabled = true,
	fadeOut = 0.4, -- s: the world fading out as the menu opens
	fadeIn = 1.0, -- s: back in after PLAY (under the fade into the world)
}

ShowcaseConfig.PhoneShiftX = 0.1 -- added to every sx on phone screens (wider menu column)

-- The shots (the Sequence above times them).
ShowcaseConfig.Shots = {
	{
		-- the opening: one angle on the car, a straight push-in (user, 10-23: "make the initial
		-- camera not sway like that, just have it an angle on the car", then "it shouldnt start
		-- static, start on a cut moving toward camera like other cuts"; it was a tilt-up from the
		-- asphalt). A front-right three-quarter, 7 degrees up: the lens slides 5.5 studs straight
		-- along its line to the car (32 -> 26.5 studs), so nothing turns: the car just grows in
		-- frame, right of the menu (PC x 0.46-0.91 -> 0.42-0.97 of the width, phone 0.54 -> 0.51-0.98)
		name = "Opening", side = "R",
		eye = { Vector3.new(17.8, 5.6, -26.8), Vector3.new(14.7, 4.9, -22.3) },
		aim = { Vector3.new(0, 1.7, -0.5), Vector3.new(0, 1.7, -0.5) },
		fov = { 34, 34 }, sx = 0.3, sy = 0,
	},
	{
		-- high front three-quarter over the hood (front-left), drifting in
		name = "HoodHigh", side = "L",
		eye = { Vector3.new(-7.0, 8.2, -15.0), Vector3.new(-5.6, 8.0, -14.2) },
		aim = { Vector3.new(0.3, 2.3, -4.6), Vector3.new(0.3, 2.3, -4.4) },
		fov = { 44, 44 }, sx = 0.28, sy = -0.05,
	},
	{
		-- the nose LED bar close (front-right, low): its right-hand end where it wraps the corner,
		-- the bar running off to the right of the frame; the lens drifts across the nose
		name = "NoseLight", side = "R",
		eye = { Vector3.new(6.6, 1.95, -12.4), Vector3.new(5.4, 1.85, -12.9) },
		aim = { Vector3.new(3.2, 1.4, -7.95), Vector3.new(3.2, 1.4, -7.95) },
		fov = { 30, 30 }, sx = 0.18, sy = 0,
	},
	{
		-- the front-left wheel, low from the side, pushing in
		name = "FrontWheel", side = "L",
		eye = { Vector3.new(-9.2, 1.05, -9.0), Vector3.new(-8.2, 1.1, -8.4) },
		aim = { Vector3.new(-3.6, 1.25, -4.8), Vector3.new(-3.6, 1.25, -4.8) },
		fov = { 40, 40 }, sx = 0.22, sy = 0.02,
	},
	{
		-- the right door mirror close (replaces the side dolly; user, 10-23: "the camera that looks
		-- at side of car moving left to right looks weird, do a different cut for that. maybe on
		-- mirror or something", then "make camera rotate around mirror not straight at it"): a
		-- slow level orbit round the black pod (Visuals' MirrorHousing, plain glass, never a live
		-- view), 4.6 studs out and 13 degrees up, from 34.25 to 52.75 degrees off straight ahead of
		-- it (front-right toward the side) over the bar, the pod held at the same spot in the frame
		-- while the A-pillar, canopy and door swing behind it; reversed it orbits back. Half the
		-- first sweep's turn rate (it was 25 -> 62 over the same bar; user, 10-23: "make it so the
		-- rear view mirror cut rotates slower"), centred on the same middle angle (43.5)
		-- (2026-10-25, user: "if we remove the side mirrors which we will do, then adjust the camera cut
		-- in intro when its around the mirror to something else around either front or somewhere else"):
		-- now the same slow 18.5 degree orbit round the canopy's right front (A-pillar base), 8 studs
		-- out and 12 degrees up: the canopy, the door and its shut lines, the wing behind and the
		-- front arch at the bottom right. (A first try round the front-right headlight corner, 6 studs
		-- out and 20 up, filled the frame with blown-out white hood.)
		name = "Canopy", side = "R",
		orbit = { center = Vector3.new(1.8, 2.9, -2.2), radius = 8, elevation = 12, from = 34, to = 52.5 },
		fov = { 34, 34 }, sx = 0.2, sy = 0.02,
	},
	{
		-- low rear three-quarter (rear-left) with the wing against the sky, rising slowly
		name = "RearWing", side = "L",
		eye = { Vector3.new(-8.6, 0.8, 16.0), Vector3.new(-8.0, 1.6, 15.4) },
		aim = { Vector3.new(-0.6, 3.6, 7.2), Vector3.new(-0.6, 3.7, 7.2) },
		fov = { 40, 40 }, sx = 0.25, sy = 0.08,
	},
	{
		-- the wing's right end close (endplate, blade, the red bar under it), sliding inward
		name = "WingClose", side = "R",
		eye = { Vector3.new(6.4, 5.2, 12.0), Vector3.new(5.0, 5.0, 12.4) },
		aim = { Vector3.new(3.0, 3.75, 7.6), Vector3.new(2.2, 3.7, 7.6) },
		fov = { 34, 34 }, sx = 0.22, sy = 0,
	},
	{
		-- the red tail bar close from the rear-left, low: its left end, the bar running off to the
		-- right across the tail
		name = "TailLight", side = "L",
		eye = { Vector3.new(-6.2, 2.6, 12.8), Vector3.new(-5.4, 2.5, 13.2) },
		aim = { Vector3.new(-3.3, 2.95, 7.9), Vector3.new(-3.3, 2.95, 7.9) },
		fov = { 30, 30 }, sx = 0.18, sy = 0,
	},
	{
		-- the rear-right wheel close and low, the flank running off to the right, pushing in
		name = "WheelRear", side = "R",
		eye = { Vector3.new(9.33, 1.09, 10.1), Vector3.new(8.44, 1.12, 9.29) },
		aim = { Vector3.new(3.7, 1.3, 5.0), Vector3.new(3.7, 1.3, 5.0) },
		fov = { 40, 40 }, sx = 0.22, sy = 0,
	},
	{
		-- wide: the whole car in the lot from high and far in front, drifting sideways
		name = "Wide", side = "C",
		eye = { Vector3.new(10, 10.5, -46), Vector3.new(4, 10.0, -45) },
		aim = { Vector3.new(0, 1.4, 0), Vector3.new(0, 1.4, 0) },
		fov = { 36, 36 }, sx = 0.3, sy = -0.05,
	},
}

-- The look the showcase car wears: the equipped look (Config.lookAttributes) with a wing on it
-- when none is equipped. attrs: { Wing = shape | "None", WingFinish = id, ... }.
function ShowcaseConfig.look(Config: any, attrs: { [string]: any }?): { [string]: any }
	local out = table.clone(attrs or {})
	if out.Wing == nil or out.Wing == "None" or out.Wing == "Clean" then
		local wings = (Config.Cosmetics and Config.Cosmetics.Wing) or {}
		local item = Config.findCosmetic and Config.findCosmetic("Wing", ShowcaseConfig.Wing) or nil
		if not (item and item.shape) then
			item = nil
			for _, it in wings do
				if it.shape then
					item = it
					break
				end
			end
		end
		if item then
			out.Wing = item.shape
			out.WingFinish = item.id
		end
	end
	return out
end

-- Seconds per beat.
function ShowcaseConfig.beatLength(): number
	return 60 / ShowcaseConfig.Beat.bpm
end

-- The cut list in song time: { { shot, at (s into the song, before the lead), reverse } } (tests,
-- the report).
function ShowcaseConfig.cutList(): { any }
	local out, beat = {}, 0
	local len = ShowcaseConfig.beatLength()
	for _, e in ShowcaseConfig.Sequence do
		table.insert(out, { shot = e.shot, at = ShowcaseConfig.Beat.firstBeat + beat * len, beat = beat, reverse = e.reverse == true })
		beat += e.beats
	end
	return out
end

return ShowcaseConfig
