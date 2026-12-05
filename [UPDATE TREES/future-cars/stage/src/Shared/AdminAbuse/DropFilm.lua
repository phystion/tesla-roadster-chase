--!strict
-- DropFilm: the MONEY DROP's film (2026-11-13), Admin Abuse's second film: CineFilms "drop", played by CineDirector on every client when the
-- admin presses PLAY on the panel's MONEY RUN row; as it ends the event starts on every server (Config.Cine.DropAfter).
-- THE STORY (user): "we have it be day time, theres traffic we hear beeping and see it from a wide view of the traffic then this tesla
-- roadster flies by all of these cars above them and then we have a closeup of somoene s friend the clients friend in a car looking up
-- confused. Then we go back to the player flying closeup in the car and then in a spedometer closeup we see no gas error , then an error
-- sound and red flashes, and the car comically drops down then we see it crash into a bank and money bags go everywhere and its raining
-- money, then you coming out saying "I'm okay" and then it starts where players collect money bags".
--   jam     night; a traffic jam down C Street, lamps on, a lit bank closing its end; the Roadster comes in under the lens on its jets and away over the
--           roofs of the stuck cars, toward the bank
--   friend  the viewer's friend, stuck in the jam in their own Roadster: looks up, follows it, "Huh?"
--   fly     the viewer at the wheel, pleased with themself, a look down at the jam
--   dash    the centre screen: the gauge runs out, NO GAS blinks three times, three beeps, the cabin flashes red, the speed falls
--   uhoh    their face: the smile goes; the jets die: "Uh, oh"
--   hang    it hangs there a beat, over the junction in front of the bank
--   drop    and drops, nose first, onto the bank: a cartoon's falling whistle
--   crash   through the portico into the doors: the whole pediment and four columns blown apart, the doors out across the junction,
--           the BANK sign knocked loose, dust, glass, 42 golden money bags and banknotes everywhere; a moment later the sign drops again
--   burst   from high over the jam: dust over the hole, sirens, two police cars slide in from either side; the Roadster bursts back
--           out of the hole backward, through the rubble and the bags, spins round between them
--   chase   from the bank's steps: and tears away up the street between the stuck cars, the police swinging in after it. The picture
--           closes on the chase, which is where the event begins.
-- THE SECOND CUT (2026-11-14; user, after seeing the first: "for the animation the scene 2 can be removed, add "Oh no" before
-- falling, the wideshot of money falling scene remove. At end make it so instead of last scene player runs off and the police chase
-- him"): the low shot between the cars and the wide money rain went, "jam" shows the whole fly-over.
-- THE THIRD CUT (2026-11-14; user, after seeing the second: "use a different drop sound for the animation. use "170297200" while
-- falling and "8275560362",  instead of the same "oh no" use a higher pitched "73249537360691" which says Uh, oh. make the crash
-- more extreme. remove the im ok scene and sfx, and remove the running from cops animation at very last scene which doesnt make
-- sense since it should be with a car."): the fall's whistle is "Cartoon Falling" and the hit "Rock Smash" (both theirs), the driver
-- says "Uh, oh", the crash is bigger in every way, nobody gets out of the car: it backs out of the bank and the police chase it.
-- AT NIGHT since the third cut (user, the same day: "also make the animation at night"): the chase's own night look (Config.Night),
-- the event that follows is at night too. What each shot is lit by is in its fx (the Director's own lights: heroFill, fill /
-- fillAt, strobeFace / glowAt, the cabin's) and in DropFilmProps (the jam's lamps, the bank's, the fire in its doorway).
-- It reads with no sound and no subtitles: every beat is in the picture.
-- WHERE: C Street between 3rd and 4th, southbound, the T at 4th (place "cjam" = the junction's middle, heading south: -Z here is south,
-- +X is west, y 0 the road's top). The bank stands on the film's stage only, where building A's ground floor is (DropFilmProps).
-- THIS FILE is the film as data: shots, the Roadster's one path through them, the police cars' ways, sounds, voices, the look. What it
-- builds (the bank, the jam, the friend's car, the bags, the notes, the dash screen) and moves each frame is Shared/AdminAbuse/
-- DropFilmProps, loaded only when a film is played: the server requires this file for its clock (Config.cineSeconds), so nothing here
-- needs a client.
-- Keys, fx, mix, cues: CineShots' shapes (its header explains them); this film's own: a shot's cough { { from, to } } (jets flick on),
-- quakes { { at, k, decay } } (more jolts of the lens, each with its own length), pal (the friend's clip), palIn.

local Config = require(script.Parent:WaitForChild("Config")) :: any
local Clips = require(script.Parent:WaitForChild("DropFilmClips"))

local V3 = Vector3.new
local CF = CFrame.new
local RAD = math.rad

local S = {} :: any

---------------------------------------------------------------------------------------------
-- Where
---------------------------------------------------------------------------------------------
S.ROAD_TOP = 0.4 -- RoadNetwork.ROAD_TOP
-- { x, z, heading } on the map: C4's middle, driving south. Local (x, z) = map (100 - x, 390 - z).
S.Places = { cjam = { 100, 390, 180 } }
local PLACE_CF: { [string]: CFrame } = {}
function S.placeCF(name: string?): CFrame
	local key = name or "cjam"
	local cf = PLACE_CF[key]
	if not cf then
		local p = S.Places[key]
		cf = CF(p[1], S.ROAD_TOP, p[2]) * CFrame.Angles(0, RAD(p[3]), 0)
		PLACE_CF[key] = cf
	end
	return cf
end
S.Spots = {} -- (no stage smoke: the bank's dust is the film's own, DropFilmProps)

---------------------------------------------------------------------------------------------
-- Numbers the shots share
---------------------------------------------------------------------------------------------
-- The Roadster's flight: one path from the first frame to the wreck, so every cut finds it further along the same line.
local FLIGHT = {
	startZ = 273, -- where it is on the film's first frame: under the first shot's lens, out of its picture (it is in it from 1.5 s)
	hangZ = -7.4, -- where it stops in the air: over the junction, 20 studs short of the bank's steps
	low = 28, -- its height over the jam ("flies by all of these cars above them")
	high = 50, -- it climbs as it goes: room to fall
	x = 2.4, -- right of the street's middle over the jam, drifting to the bank's door
	weave = 1.1, -- studs side to side, lazily
	bob = 0.3,
}
-- Its speed, as shares of what it comes in at (the studs a second come out of the distance: 30): brisk over the jam, easing to a
-- cruise; from NO GAS the jets fade; in the air with dead jets it has all but stopped. { shot, seconds into it, share }
local SPEED = {
	{ "jam", 0, 1 }, { "friend", 0, 0.83 }, { "fly", 0, 0.67 }, { "dash", 0, 0.58 }, { "dash", 1.2, 0.58 }, { "uhoh", 0, 0.25 }, { "hang", 0, 0.04 },
}
-- NO GAS on the centre screen (seconds into "dash"): the gauge is empty at `at`, the warning blinks `blinks` times `every` s apart, lit
-- `on` s each, a beep and a red flash of the cabin with each; then it stays lit.
local NOGAS = { at = 1.2, every = 0.75, blinks = 3, on = 0.42, red = Color3.fromRGB(255, 46, 40), tint = 0.5 }
local JETS_OUT = 0.9 -- s into "uhoh": the jets die
-- "Uh, oh" (user, 2026-11-14: 'instead of the same "oh no" use a higher pitched "73249537360691" which says Uh, oh'): s into "uhoh"
-- (as their head comes up from the screen; the jets die under it)
local UHOH = { at = 0.72 }
-- The fall (from `lead` s into "drop"): straight down the line from where it hung to the bank's door, nose first; how far down that
-- line it is goes with the `power` of the time (3: it hangs, then plunges; the second cut's was 2), on the porch floor `toFloor` s
-- later. It meets the portico `share` of the way down (measured on the built bank: the check tool's "touch"), then settles into the
-- doorway over `settle` s, tail up. (2026-11-14, "make the crash more extreme": 54 studs a second at the portico and 86 at the floor;
-- they were 36 and 51.)
local FALL = { lead = 0.1, toFloor = 1.5, power = 3, share = 0.493, settle = 0.3 }
local FLOOR_HIT = { x = 0.6, y = 8.96, z = -22.58, pitch = -58, yaw = 3, roll = 4 } -- its nose on the porch floor at the door
local WRECK = { x = 0.6, y = 1.0, z = -27.5, pitch = -20, yaw = 4, roll = 5 } -- at rest: nose through the door and the floor, tail out over the steps
-- The falling whistle (the user's "Cartoon Falling"): it starts `lead` s before the fall does (as the nose tips) and is cut by the hit
local WHISTLE = { lead = 0.25 }
-- The crash's second beat: the BANK sign, knocked loose by the first hit, drops again (s into "crash")
local AFTER = { at = 1.95 }
-- The friend's Roadster in the jam: { x, z, yaw }, the southbound lane (DropFilmProps leaves the slot free and builds it there)
local FRIEND_CAR = { 9.2, 140.4, 0 }
-- A seated stand-in's head in a Roadster's frame (CineCast.seated measures each avatar's own: the friend's lens is set from it at build)
local SEAT_HEAD = V3(-1.3, 3.35, 1.45)

-- THE ENDING (2026-11-14, the third cut; user: "remove the running from cops animation at very last scene which doesnt make sense
-- since it should be with a car"), in the place's frame. The Roadster comes back out of the hole it made, tail first, spins round
-- in the junction and goes up the street between the two lanes of stuck cars; two police cars, come down 4th Street from either
-- side, go after it.
local PORCH = 2.4 -- the bank's porch floor over the road (DropFilmProps BANK.Floor)
local BURST = {
	at = 1.35, -- s into "burst": it comes out
	shake = 0.2, -- s before that its wheels spin in the doorway: it shudders
	rev = { up = 0.28, speed = 52, to = 1 }, -- backward: s to reach `speed` studs a second, then held, until its middle is at z `to` (between the police cars' noses)
	hop = { from = -23.5, to = -11.5, nose = 7, bounce = 0.3 }, -- off the porch: its middle's z as it leaves the floor and as it is down on the road; degrees its nose rides up on the way; how high it bounces after
	spin = { len = 0.6, to = 13, drift = 1.5, lean = 6 }, -- the turn: s; its middle's z as it ends, nose up the street; studs it slides west and degrees it leans in the middle of it
	launch = { accel = 90, top = 95 }, -- away: studs / s2, studs / s
}
-- The two police cars. Each comes down 4th Street in its lane from `from` (x), brakes to a stop at `stop` (x) skidded round to `yaw`
-- (noses a little toward the bank), waits; `go` s into "burst" it sets off after the Roadster: round a curve (its three points after
-- where it stood: x, z) into the gap between the lanes, then up it at x = the curve's last.
local COPS = {
	{ from = 80, lane = 2.5, stop = 17.5, yaw = 75, go = 2.72, way = { { 8.8, 0.2 }, { 1.2, 6 }, { 0.8, 20 } } }, -- from the west
	{ from = -84, lane = -2.5, stop = -17.5, yaw = -75, go = 3.02, way = { { -8.8, -4.8 }, { -1.4, 2 }, { -0.6, 16 } } }, -- from the east, after the first
}
-- how they come in: under way `lead` s before "burst" opens, stopped `len` s after they set off (fast, then hard on the brakes: the
-- ease's power), skidding round to their stop yaw over the last `slide` s
local ARRIVE = { lead = 0.25, len = 1.4, power = 2.2, slide = 0.45 }
-- how they go: `accel` studs / s2 round the curve until `round` studs / s, then `more` studs / s2 up to `top`
local PURSUE = { accel = 60, round = 60, more = 35, top = 84 }

---------------------------------------------------------------------------------------------
-- The shots
---------------------------------------------------------------------------------------------
-- (inside a car the street's sounds lose their highs: CineAudio muffles `muffle` rows on INT shots)
S.List = {
	-- EXT, high over C Street's crossing with 3rd, a long lens down the block: both lanes packed nose to tail, horns; the bank closes the
	-- end of the street. A slow push in. From 1.5 s the Roadster is in the picture: in under the lens on its jets and away over the
	-- roofs, 80 studs of the block, to just short of the friend's car (user: "see it from a wide view of the traffic then this tesla
	-- roadster flies by all of these cars above them"; 2026-11-14: the low shot that followed is gone, so this one shows all of it)
	{
		id = "jam", len = 4.5, kind = "EXT", hero = "flight",
		cam = { { 0, -9, 43, 284, 0, 8.5, -6, 27 }, { 4.5, -8.2, 41.6, 262, 0, 8.5, -6, 23 } },
		rigs = { driver = "driverIdle" },
		-- (night: the Roadster by its own jets and lamps and a soft light on it; a soft light on the nearest cars under the lens)
		fx = { jets = true, heroFill = 0.9, fill = 0.9, fillAt = { 0, 14, 208 } },
		mix = {
			hornBed = { { 0, 1 }, { 1.6, 1 }, { 3, 0.8 }, { 4.5, 0.7 } }, traffic = 0.8, idle = 0.7,
			jet = { { 0, 0 }, { 0.9, 0 }, { 1.5, 0.45 }, { 2.2, 0.6 }, { 3.2, 0.45 }, { 4.5, 0.3 } },
			wind = { { 0, 0 }, { 1.1, 0 }, { 1.7, 0.5 }, { 3, 0.3 }, { 4.5, 0.2 } },
		},
		pitch = { jet = { { 0.9, 1.12 }, { 1.6, 1.08 }, { 2.4, 0.94 }, { 4.5, 0.86 } } },
	},
	-- INT, the friend's Roadster in the jam, close on the friend from the dash: bored; it goes over (0.4 s); the head tips right back,
	-- then follows it away, one brow up: "Huh?" (the lens is set from their own head when the film is built)
	{
		id = "friend", len = 2.4, kind = "INT", hero = "flight",
		cam = {}, -- (from the friend's head: below, and DropFilmProps at build)
		rigs = { driver = "driverIdle" },
		pal = "dropFriendLook", palIn = true,
		fx = { jets = true }, -- (the Roadster is overhead, out of the picture: its jets stay lit)
		dof = { focus = 4.5, radius = 2.6, far = 0.45 },
		mix = { hornBed = 0.4, traffic = 0.35, idle = 0.6, jet = { { 0, 0.45 }, { 0.4, 0.6 }, { 1.4, 0.3 }, { 2.4, 0.15 } } },
		pitch = { jet = { { 0, 1.04 }, { 0.4, 1 }, { 0.8, 0.88 }, { 2.4, 0.82 } } },
	},
	-- INT, the Roadster, close on the viewer at the wheel from the dash, a little under their eyes: leaning back, a smile; a look out of the side
	-- window and down at the jam, a grin; back to the sky ahead
	{
		id = "fly", len = 2.6, kind = "INT", hero = "flight",
		camIn = true, camHead = "driver",
		cam = { { 0, 0.42, -0.2, -3.2, 0, 0.05, 0, 56 }, { 2.6, 0.42, -0.2, -3.05, 0, 0.05, 0, 54 } },
		rigs = { driver = "dropPleased" },
		fx = { jets = true },
		dof = { focus = 3.1, radius = 2.5, far = 0.45 },
		mix = { jet = 0.5, wind = 0.5, hornBed = 0.15, traffic = 0.1 },
	},
	-- INT, the centre screen: a big speed number, the gauge running out; at 1.2 s NO GAS, red, three blinks with a beep each, the cabin
	-- flashing red with them, the speed falling (user: "in a spedometer closeup we see no gas error , then an error sound and red flashes")
	{
		id = "dash", len = 3.2, kind = "INT", hero = "flight",
		camIn = true,
		cam = { { 0, -0.36, 3.08, 0.86, 0.32, 2.68, -0.81, 42 }, { 3.2, -0.27, 3.02, 0.65, 0.32, 2.68, -0.81, 39 } },
		rigs = { driver = "dropGauge" },
		fx = { jets = true }, -- (+ tint: the three red flashes, below)
		mix = { jet = { { 0, 0.5 }, { NOGAS.at, 0.5 }, { NOGAS.at + 0.4, 0.4 }, { 3.2, 0.3 } }, wind = 0.45, hornBed = 0.1 },
		pitch = { jet = { { 0, 1 }, { NOGAS.at, 1 }, { 3.2, 0.8 } } },
	},
	-- INT, close on the viewer from the dash: eyes on the screen, wide; then straight ahead, pressed back: "Uh, oh" (0.72 s). The jets
	-- sputter out under it at 0.9 s; near silence
	{
		id = "uhoh", len = 1.7, kind = "INT", hero = "flight",
		camIn = true, camHead = "driver",
		cam = { { 0, 0.3, 0.04, -3.25, 0, -0.08, 0, 50 }, { 1.4, 0.3, 0.04, -2.9, 0, 0.03, 0, 47 }, { 1.7, 0.3, 0.04, -2.86, 0, 0.03, 0, 46.6 } },
		rigs = { driver = "dropUhOh" },
		fx = { jetsTo = JETS_OUT },
		dof = { focus = 3.1, radius = 2.5, far = 0.5 },
		mix = { jet = { { 0, 0.3 }, { 0.6, 0.22 }, { JETS_OUT, 0.12 }, { JETS_OUT + 0.1, 0 } }, wind = { { 0, 0.4 }, { 1, 0.25 }, { 1.7, 0.1 } } },
		pitch = { jet = { { 0, 0.8 }, { JETS_OUT, 0.45 } } },
	},
	-- EXT, wide, from the far pavement of the cross street: the Roadster hanging in the air over the junction, the bank's front below it; the jets cough
	-- twice and give a puff of smoke; the nose starts to tip, and the whistle starts
	{
		id = "hang", len = 1.0, kind = "EXT", hero = "flight",
		cam = { { 0, 72, 5.5, 33, 0.2, 30.8, -16.3, 48 }, { 1.0, 71.4, 5.6, 32.8, 0.2, 30.5, -16.3, 47.5 } },
		rigs = { driver = "dropBrace" },
		-- (night: its jets are out, so a soft light on it, or it is a shadow against the sky)
		fx = { jetsTo = 0.08, cough = { { 0.2, 0.28 } }, smokeAt = { 0.08, 0.8 }, heroFill = 1.1 },
		mix = { wind = 0.1, traffic = 0.3, hornBed = 0.2 },
	},
	-- EXT, from the street, behind and below it: it hangs a moment more, then plunges, nose first, faster and faster; the lens tilts
	-- down with it and the bank's front comes up from below
	{
		id = "drop", len = 1.22, kind = "EXT", hero = "flight",
		cam = {}, -- (follows the car down: below)
		rigs = { driver = "dropBrace" },
		fx = { smoke = 24, heroFill = 1.1 },
		mix = { wind = { { 0, 0.1 }, { FALL.lead, 0.15 }, { 0.8, 0.5 }, { 1.22, 1 } }, traffic = 0.25 },
		pitch = { wind = { { FALL.lead, 0.9 }, { 1.22, 1.3 } } },
	},
	-- EXT, low on the junction in front of the bank: it comes down through the portico at 54 studs a second: the whole pediment, the
	-- entablature's middle and four columns blown apart, stone over and past the lens; into the doors at 86: the doors blown out across
	-- the junction, the windows out and dark, dust rolling down the steps at the lens (which is thrown back by it), 42 money bags
	-- and banknotes out of the hole in a wide fan; the BANK sign hangs crooked. A moment later (1.95 s) it drops again, stone with it
	{
		id = "crash", len = 3.1, kind = "EXT", hero = "flight",
		cam = {}, -- (the lens, and its recoil from the second hit: below)
		rigs = { driver = "dropBrace" },
		-- (night: the bank's own lights and the fire in its doorway are DropFilmProps'; a soft light over the junction for what lands there)
		fx = { smoke = 30, heroFill = 0.8, fill = 0.9, fillAt = { 2, 11, -3 } }, -- (+ the flashes, the jolt and the quakes of its hits, below)
		mix = {
			traffic = 0.15, -- (+ the notes' flutter coming up, below)
			siren = { { 0, 0 }, { 2.5, 0 }, { 3.1, 0.2 } }, yelp = { { 0, 0 }, { 2.75, 0 }, { 3.1, 0.1 } },
		},
	},
	-- EXT, from high over the jam's first cars, looking down the street at the junction and the bank's broken front: dust over the
	-- hole, two late bags thump onto the roofs under the lens; sirens: a police car slides in from either side and stops, nose to
	-- nose across the bank's front; tyres scream in the doorway and the Roadster comes back out between them, tail first, through the
	-- fallen beam and the bags, off the steps in one hop, spins right round in the junction and sets off up the street at the lens
	{
		id = "burst", len = 3.0, kind = "EXT", hero = "flight",
		cops = {}, cam = {}, -- (the police cars' ways and the lens: below)
		rigs = { driver = "dropFlee" },
		-- (night: the police lights wash the junction red and blue: the Director's flashing light, which DropFilmProps keeps over the
		-- first police car, with one of its own over the second; a soft light over the junction; one on the Roadster)
		fx = {
			smoke = 8, smokeAt = { BURST.at - BURST.shake, 1.7 }, sparksAt = { BURST.at, 0.5 }, jolt = 0.6, joltAt = BURST.at,
			strobeFace = 2.4, glowAt = { COPS[1].stop, 7, COPS[1].lane }, heroFill = 0.7, fill = 0.8, fillAt = { 0, 12, 6 },
			cop1Smoke = { 0.5, 1.2 }, -- (the first police car's tyres as it slides to a stop)
		},
		mix = {
			traffic = 0.2, paper = { { 0, 0.6 }, { 1.5, 0.3 }, { 3, 0.2 } },
			siren = { { 0, 0.2 }, { 0.9, 0.7 }, { 3, 0.75 } }, yelp = { { 0, 0.1 }, { 1, 0.55 }, { 3, 0.6 } },
			engine = { { 0, 0 }, { BURST.at - BURST.shake, 0 }, { BURST.at, 0.55 }, { BURST.at + 0.3, 0.68 }, { BURST.at + 0.7, 0.62 }, { BURST.at + 1, 0.45 }, { BURST.at + 1.28, 0.68 }, { 3, 0.75 } },
		},
		pitch = { engine = { { BURST.at - BURST.shake, 0.7 }, { BURST.at, 1.2 }, { BURST.at + 0.68, 1.25 }, { BURST.at + 1, 0.85 }, { BURST.at + 1.28, 0.9 }, { 3, 1.25 } } },
	},
	-- EXT, over the foot of the bank's steps, looking up the street and rising: the Roadster away between the two lanes of stuck cars, bags
	-- flying off its nose onto their roofs, banknotes peeling off it; the first police car swings into the gap after it, the second
	-- behind, lights going. The picture closes on the chase (the event that follows is that chase)
	{
		id = "chase", len = 2.6, kind = "EXT", hero = "flight",
		cops = {}, -- (their ways: below)
		-- (the lens rises as they go, 6.5 to 19 studs: from low down the police cars, on the Roadster's own line, hide it)
		cam = { { 0, -2.2, 6.5, -17, 0, 3.2, 40, 52 }, { 0.9, -2.1, 10, -16.2, 0, 3.4, 56, 50 }, { 2.6, -1.8, 19, -14.5, 0, 4, 120, 44 } },
		rigs = { driver = "dropChase" },
		fx = { smoke = 18, strobeFace = 2.4, glowAt = { COPS[1].stop, 7, COPS[1].lane }, heroFill = 0.6, fill = 0.8, fillAt = { 0, 10, 2 }, cop1Smoke = { 0, 0.7 } },
		mix = {
			traffic = 0.2, paper = 0.15,
			siren = { { 0, 0.75 }, { 1.2, 0.7 }, { 2.6, 0.5 } }, yelp = { { 0, 0.6 }, { 1.3, 0.55 }, { 2.6, 0.4 } },
			engine = { { 0, 0.75 }, { 0.8, 0.7 }, { 2.6, 0.35 } },
		},
		pitch = { engine = { { 0, 1.25 }, { 0.9, 1.5 }, { 2.6, 1.6 } } },
	},
}

-- Each shot's place and start, from the lengths before it
S.ById = {} :: { [string]: any }
do
	local t = 0
	for _, shot in S.List do
		shot.place = "cjam"
		shot.t = t
		t += shot.len
		S.ById[shot.id] = shot
	end
	S.Length = t
end

function S.shotAt(t: number): (any, number)
	local list = S.List
	for i = #list, 1, -1 do
		if t >= list[i].t then
			return list[i], i
		end
	end
	return list[1], 1
end

---------------------------------------------------------------------------------------------
-- The Roadster's path (film time -> its pose in the place's frame)
---------------------------------------------------------------------------------------------
local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- { time, value } keys, eased from each to the next
local function eased(keys: { { number } }, t: number): number
	if t <= keys[1][1] then
		return keys[1][2]
	end
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t <= b[1] then
			return a[2] + (b[2] - a[2]) * smooth((t - a[1]) / (b[1] - a[1]))
		end
	end
	return keys[#keys][2]
end

local T = S.ById
local fallFrom = T.drop.t + FALL.lead
local floorAt = fallFrom + FALL.toFloor
local contactAt = fallFrom + FALL.toFloor * FALL.share ^ (1 / FALL.power)
local restAt = floorAt + FALL.settle
local jetsOutAt = T.uhoh.t + JETS_OUT
local afterAt = T.crash.t + AFTER.at
local burstAt = T.burst.t + BURST.at
-- (the way back out: when its backing ends and the spin begins, when the spin ends and it sets off)
local spinAt = burstAt + BURST.rev.up + (BURST.rev.to - WRECK.z - 0.5 * BURST.rev.speed * BURST.rev.up) / BURST.rev.speed
local launchAt = spinAt + BURST.spin.len

-- speed keys in film time; the fly-by's speed from the distance it has to cover
local speedKeys: { { number } } = {}
for _, k in SPEED do
	table.insert(speedKeys, { T[k[1]].t + k[2], k[3] })
end
table.insert(speedKeys, { fallFrom, 0 })
local flightSpeed: number
do
	local area = 0
	for i = 2, #speedKeys do
		local a, b = speedKeys[i - 1], speedKeys[i]
		area += 0.5 * (a[2] + b[2]) * (b[1] - a[1])
	end
	flightSpeed = (FLIGHT.startZ - FLIGHT.hangZ) / area
end

-- its share of the fly-by's speed at t (the dash's number falls with it)
local function speedShare(t: number): number
	if t <= speedKeys[1][1] then
		return speedKeys[1][2]
	end
	for i = 2, #speedKeys do
		local a, b = speedKeys[i - 1], speedKeys[i]
		if t <= b[1] then
			return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])
		end
	end
	return 0
end

local function flightZ(t: number): number
	local first = speedKeys[1]
	if t <= first[1] then
		return FLIGHT.startZ + flightSpeed * first[2] * (first[1] - t)
	end
	local z = FLIGHT.startZ
	for i = 2, #speedKeys do
		local a, b = speedKeys[i - 1], speedKeys[i]
		if t <= b[1] then
			local x = t - a[1]
			local slope = (b[2] - a[2]) / (b[1] - a[1])
			return z - flightSpeed * (a[2] * x + 0.5 * slope * x * x)
		end
		z -= flightSpeed * 0.5 * (a[2] + b[2]) * (b[1] - a[1])
	end
	return z
end

local xKeys = { { 0, FLIGHT.x }, { T.fly.t, FLIGHT.x - 0.6 }, { T.uhoh.t, 0.5 }, { fallFrom, 0.3 } }
local yKeys = {
	{ 0, FLIGHT.low }, { T.friend.t + 0.5, FLIGHT.low }, { T.uhoh.t - 0.6, FLIGHT.high }, { jetsOutAt, FLIGHT.high },
	{ T.hang.t, FLIGHT.high - 0.3 }, { fallFrom, FLIGHT.high - 0.8 },
}
local weaveKeys = { { 0, 1 }, { T.dash.t, 1 }, { T.uhoh.t, 0 } } -- the lazy weave, gone by the time the jets go
local liveKeys = { { 0, 1 }, { jetsOutAt - 0.4, 1 }, { jetsOutAt + 0.2, 0 } } -- the jets' bob
-- nose up or down: level over the jam, up a little in the climb, sagging once the jets are out, tipping in the hang
local pitchKeys = {
	{ 0, 1.5 }, { T.friend.t + 0.5, 1.5 }, { T.fly.t + 0.6, 5 }, { T.dash.t + NOGAS.at, 5 }, { T.uhoh.t, 2 }, { jetsOutAt + 0.2, -2 },
	{ T.hang.t + 0.3, -4 }, { T.drop.t, -10 }, { fallFrom, -15 },
}

local function cruise(t: number): (number, number, number, number, number, number)
	local w = eased(weaveKeys, t)
	local phase = 0.8 * t + 0.6
	local x = eased(xKeys, t) + FLIGHT.weave * math.sin(phase) * w
	local y = eased(yKeys, t) + FLIGHT.bob * math.sin(2.1 * t) * eased(liveKeys, t)
	local z = flightZ(t)
	local yaw = -2.5 * math.cos(phase) * w
	local roll = 3 * math.sin(phase + 0.5) * w
	-- (the hang: a wobble as the jets cough)
	if t > T.hang.t then
		local s = t - T.hang.t
		roll += 2.2 * math.exp(-2.2 * s) * math.sin(9 * s)
	end
	return x, y, z, yaw, eased(pitchKeys, t), roll
end

local function pose(x: number, y: number, z: number, yaw: number, pitch: number, roll: number): CFrame
	return CF(x, y, z) * CFrame.Angles(0, RAD(yaw), 0) * CFrame.Angles(RAD(pitch), 0, RAD(roll))
end

-- how far down the line of its fall it is at t (0 where it hung, 1 on the porch floor)
local function fallShare(t: number): number
	return math.clamp((t - fallFrom) / FALL.toFloor, 0, 1) ^ FALL.power
end

-- Back out of the bank, round, and away (t from burstAt on)
local function getaway(t: number): CFrame
	local W = WRECK
	local R, H, P, L = BURST.rev, BURST.hop, BURST.spin, BURST.launch
	if t < spinAt then
		-- backward out of the doorway: level in a moment, across the porch, off it in one hop, down on the road
		local s = t - burstAt
		local dist = if s < R.up then 0.5 * (R.speed / R.up) * s * s else 0.5 * R.speed * R.up + R.speed * (s - R.up)
		local z = W.z + dist
		local level = smooth(s / 0.12)
		local onWay = math.clamp((z - H.from) / (H.to - H.from), 0, 1)
		local floor = PORCH * (1 - smooth(onWay))
		local after = math.clamp((z - H.to) / 7, 0, 1)
		local y = W.y + (floor - W.y) * level + H.bounce * math.sin(after * math.pi)
		local pitch = W.pitch * (1 - level) + H.nose * math.sin(onWay * math.pi)
		return pose(W.x * (1 - smooth(s / (spinAt - burstAt))), y, z, W.yaw * (1 - smooth(s / 0.2)), pitch, W.roll * (1 - smooth(s / 0.15)))
	elseif t < launchAt then
		-- the spin: still going up the street, slower and slower, its nose coming right round to face that way
		local s = (t - spinAt) / P.len
		local power = R.speed * P.len / (P.to - R.to) -- (so it enters the spin at the speed it backed out at)
		local z = R.to + (P.to - R.to) * (1 - (1 - s) ^ power)
		return pose(P.drift * math.sin(s * math.pi), 0, z, 180 * (1 - (1 - s) * (1 - s)), 0, P.lean * math.sin(s * math.pi))
	end
	-- away: its tail wags once, its nose is up while it pulls
	local s = t - launchAt
	local top = L.top / L.accel
	local z = P.to + (if s < top then 0.5 * L.accel * s * s else 0.5 * L.accel * top * top + L.top * (s - top))
	return pose(0, 0, z, 180 + 5 * math.exp(-3 * s) * math.sin(13 * s), 3.5 * math.exp(-2.2 * s), 0)
end

function S.flight(t: number): CFrame
	if t <= fallFrom then
		return pose(cruise(t))
	end
	local F = FLOOR_HIT
	if t < floorAt then
		-- down the line to the door, from rest, faster and faster; the nose swings down as it goes
		local x0, y0, z0, yaw0, pitch0, roll0 = cruise(fallFrom)
		local f = fallShare(t)
		local k = smooth(f / FALL.share)
		return pose(x0 + (F.x - x0) * f, y0 + (F.y - y0) * f, z0 + (F.z - z0) * f, yaw0 + (F.yaw - yaw0) * k, pitch0 + (F.pitch - pitch0) * k, roll0 + (F.roll - roll0) * k)
	end
	local W = WRECK
	if t < restAt then
		-- into the doorway: the tail comes down, a little too far, and back
		local s = math.clamp((t - floorAt) / FALL.settle, 0, 1)
		local k = 1 - (1 - s) ^ 3
		local over = 0.06 * math.sin(s * math.pi) * (1 - s)
		local e = k + over
		return pose(F.x + (W.x - F.x) * k, F.y + (W.y - F.y) * e, F.z + (W.z - F.z) * k, F.yaw + (W.yaw - F.yaw) * k, F.pitch + (W.pitch - F.pitch) * e, F.roll + (W.roll - F.roll) * k)
	end
	if t < burstAt then
		-- wrecked in the doorway; a shudder as its wheels spin
		local s = t - (burstAt - BURST.shake)
		local shake = if s > 0 then 0.06 * math.sin(s * 70) else 0
		return pose(W.x + shake, W.y, W.z, W.yaw, W.pitch, W.roll + shake * 8)
	end
	return getaway(t)
end

---------------------------------------------------------------------------------------------
-- The police cars' ways (film time -> x, z, yaw in the place's frame)
---------------------------------------------------------------------------------------------
-- the curve each takes after the Roadster, as points along it with how far along each is
local copCurve: { any } = {}
for i, c in COPS do
	local p0 = { c.stop, c.lane }
	local h = { -math.sin(RAD(c.yaw)), -math.cos(RAD(c.yaw)) } -- (the way its nose points where it stands)
	local span = math.sqrt((c.way[1][1] - p0[1]) ^ 2 + (c.way[1][2] - p0[2]) ^ 2)
	local p1 = { p0[1] + h[1] * span, p0[2] + h[2] * span } -- (it sets off the way it points)
	local p2, p3 = c.way[2], c.way[3]
	local pts, len = {}, 0
	local N = 32
	for k = 0, N do
		local w = k / N
		local a, b, cc, dd = (1 - w) ^ 3, 3 * (1 - w) ^ 2 * w, 3 * (1 - w) * w * w, w ^ 3
		local x = a * p0[1] + b * p1[1] + cc * p2[1] + dd * p3[1]
		local z = a * p0[2] + b * p1[2] + cc * p2[2] + dd * p3[2]
		if k > 0 then
			len += math.sqrt((x - pts[k][1]) ^ 2 + (z - pts[k][2]) ^ 2)
		end
		pts[k + 1] = { x, z, len }
	end
	copCurve[i] = { pts = pts, len = len }
end

function S.copAt(i: number, t: number): (number, number, number)
	local c = COPS[i]
	local along = if c.from > 0 then 90 else -90 -- (heading east or west down 4th)
	local t0 = T.burst.t - ARRIVE.lead
	local goAt = T.burst.t + c.go
	if t <= t0 then
		return c.from, c.lane, along
	elseif t < goAt then
		local s = math.clamp((t - t0) / ARRIVE.len, 0, 1)
		local p = 1 - (1 - s) ^ ARRIVE.power
		local round = smooth((t - (t0 + ARRIVE.len - ARRIVE.slide)) / ARRIVE.slide)
		return c.from + (c.stop - c.from) * p, c.lane, along + (c.yaw - along) * round
	end
	-- after the Roadster: how far it has gone, then where that is
	local s = t - goAt
	local tRound = PURSUE.round / PURSUE.accel
	local dist: number
	if s < tRound then
		dist = 0.5 * PURSUE.accel * s * s
	else
		local more = s - tRound
		local tTop = (PURSUE.top - PURSUE.round) / PURSUE.more
		local d0 = 0.5 * PURSUE.accel * tRound * tRound
		dist = if more < tTop then d0 + PURSUE.round * more + 0.5 * PURSUE.more * more * more else d0 + PURSUE.round * tTop + 0.5 * PURSUE.more * tTop * tTop + PURSUE.top * (more - tTop)
	end
	local curve = copCurve[i]
	local pts = curve.pts
	local north = if c.from > 0 then 180 else -180
	if dist >= curve.len then
		local last = pts[#pts]
		return last[1], last[2] + (dist - curve.len), north
	end
	for k = 2, #pts do
		if dist <= pts[k][3] then
			local a, b = pts[k - 1], pts[k]
			local w = (dist - a[3]) / math.max(1e-4, b[3] - a[3])
			local yaw = math.deg(math.atan2(-(b[1] - a[1]), -(b[2] - a[2])))
			-- (kept on its own side of half a turn: the first turns up through 90 to 180, the second down through -90 to -180)
			if c.from > 0 and yaw < 0 then
				yaw += 360
			elseif c.from < 0 and yaw > 0 then
				yaw -= 360
			end
			return a[1] + (b[1] - a[1]) * w, a[2] + (b[2] - a[2]) * w, yaw
		end
	end
	return pts[#pts][1], pts[#pts][2], north
end

-- What the props and the checks read: moments in film time, the friend's car, the wreck, the path's own numbers
S.Marks = {
	noGas = T.dash.t + NOGAS.at, jetsOut = jetsOutAt, fall = fallFrom, contact = contactAt, floor = floorAt, rest = restAt,
	after = afterAt, burst = burstAt, spin = spinAt, launch = launchAt,
	friendCar = FRIEND_CAR, wreck = WRECK, floorHit = FLOOR_HIT, fallSpec = FALL, noGasSpec = NOGAS, speed = flightSpeed,
	cops = COPS, burstSpec = BURST,
}
S.speedShare = speedShare
S.fallShare = fallShare

---------------------------------------------------------------------------------------------
-- Lenses worked out from the path
---------------------------------------------------------------------------------------------
-- A lens that stands at `eye` and follows the car: a key every `step` s, aimed at the car + `off`; `ease` = how much of the way from
-- a first aim `from` it has turned to the car by then (nil = on it from the first frame)
local function follow(shot: any, eye: Vector3, off: (number) -> Vector3, fov: (number) -> number, step: number, from: Vector3?, ease: ((number) -> number)?): { any }
	local keys = {}
	local n = math.floor(shot.len / step + 0.5)
	for i = 0, n do
		local u = math.min(shot.len, i * step)
		local aim = S.flight(shot.t + u).Position + off(u)
		if from and ease then
			aim = from:Lerp(aim, ease(u))
		end
		table.insert(keys, { u, eye.X, eye.Y, eye.Z, aim.X, aim.Y, aim.Z, fov(u) })
	end
	return keys
end

-- "drop": from the street behind it, over the first cars' roofs; the car in the picture's upper half all the way down, so the bank
-- comes up from below
T.drop.cam = follow(T.drop, V3(-8, 7, 36), function(_u: number)
	return V3(0, -8.5, -5)
end, function(_u: number)
	return 55
end, 0.1)

-- "friend": in their car's frame, from their head (a stand-in's until the film is built): from the far end of the dash, where the
-- chase has its lens on its passenger (the cabin's own width away), three quarters on; a slow push
function S.friendCam(head: Vector3): { any }
	local car = CF(FRIEND_CAR[1], 0, FRIEND_CAR[2]) * CFrame.Angles(0, RAD(FRIEND_CAR[3]), 0)
	local a, b = car * (head + V3(3.6, -0.05, -2.7)), car * (head + V3(3.45, -0.05, -2.6))
	local aim = car * (head + V3(0, 0.1, 0))
	return { { 0, a.X, a.Y, a.Z, aim.X, aim.Y, aim.Z, 46 }, { T.friend.len, b.X, b.Y, b.Z, aim.X, aim.Y, aim.Z, 44 } }
end
T.friend.cam = S.friendCam(SEAT_HEAD)

-- "dash": the cabin flashes red with each blink
do
	local rows = {}
	for i = 1, NOGAS.blinks do
		table.insert(rows, { NOGAS.at + (i - 1) * NOGAS.every, NOGAS.on, color = NOGAS.red, k = NOGAS.tint })
	end
	T.dash.fx.tint = rows
end

-- "crash": its hits, in the shot's own time: the portico (contact), the porch floor at the door (floor), the sign dropping (after).
-- (2026-11-14, "make the crash more extreme": the flashes were 0.5 and 0.3 of white, now 0.9 and 0.65; the first jolt x2.2; the
-- second and third are longer ones (the quakes: their own decay); the lens is thrown back by the second hit (2.2 studs: the first
-- stuck car's nose is right behind it) and opens out, 60 to 68 degrees)
do
	local c, f, a = contactAt - T.crash.t, floorAt - T.crash.t, AFTER.at
	local fx = T.crash.fx
	fx.flash = { { c, 0.3, 0.9 }, { f, 0.32, 0.65 }, { a, 0.22, 0.25 } }
	fx.jolt, fx.joltAt = 2.2, c
	fx.quakes = { { at = f, k = 2, decay = 2.6 }, { at = a, k = 1.1, decay = 3.5 } }
	fx.sparksAt = { c, 0.7 }
	T.crash.cam = {
		{ 0, 7, 1.7, 18, 0.5, 11, -24, 60 }, { f, 7, 1.7, 18, 0.5, 11, -24, 60 }, { f + 0.5, 4.8, 2.3, 20.1, 0.5, 10.4, -24, 68 },
		{ T.crash.len, 4.6, 2.4, 20.3, 0.5, 10, -24, 68 },
	}
	T.crash.mix.paper = { { 0, 0 }, { f, 0 }, { f + 0.7, 0.5 }, { T.crash.len, 0.8 } }
end

-- "burst" and "chase": the police cars' keys for the Director, a tenth of a second apart, from their ways above; and "burst"'s lens:
-- high over the jam's first cars, held, then down a little and in as the Roadster comes at it
do
	for _, shot in { T.burst, T.chase } do
		for i = 1, #COPS do
			local keys = {}
			local n = math.ceil(shot.len / 0.1 - 1e-6)
			for k = 0, n do
				local u = math.min(shot.len, k * 0.1)
				local x, z, yaw = S.copAt(i, shot.t + u)
				table.insert(keys, { math.floor(u * 1000 + 0.5) / 1000, x, z, yaw })
			end
			shot.cops[i] = keys
		end
	end
	T.burst.cam = {
		{ 0, 0, 30, 62, 0, 2, 6, 48 }, { BURST.at, 0, 30, 62, 0, 2, 6, 48 }, { BURST.at + 0.7, 0, 29.6, 61.5, 0, 2, 8, 46 },
		{ T.burst.len, 0, 29, 61, 0, 2, 12, 44 },
	}
end

-- Drawn behind the black before the picture opens, so everyone's face, hair and clothes are fitted: the police cars and the Roadster
-- on the street, the friend, the viewer at the wheel (no burst of dust or bags in any of them). The jam last: what is left standing
-- behind the black is the film's own first picture (the bank whole, no bags out)
S.Settle = { T.chase.t + 0.9, T.friend.t + 1.5, T.fly.t + 1.2, 0.05 }

---------------------------------------------------------------------------------------------
-- Sound
---------------------------------------------------------------------------------------------
-- One-shots: { shot, s into it, sound, volume x, pitch x, from (s into the file), length, fade }
local function cues(rows: { any }): { any }
	local out = {}
	for _, r in rows do
		table.insert(out, { T[r[1]].t + r[2], r[3], r[4], r[5], r[6], r[7], r[8] })
	end
	table.sort(out, function(a, b)
		return a[1] < b[1]
	end)
	return out
end
do
	local c, f, a = contactAt - T.crash.t, floorAt - T.crash.t, AFTER.at
	local b = BURST.at
	local rows = {
		-- the jam: single horns over the bed, each another car's; two more honk at what goes over
		{ "jam", 0.25, "horn2", 1 }, { "jam", 0.95, "hornBuzz", 1 }, { "jam", 2.05, "horn5", 0.9, 1.06 }, { "jam", 3.05, "hornLow", 0.9 },
		{ "jam", 3.75, "horn2", 0.8, 0.94 },
		-- it comes in under the lens and away over the roofs: a rush of air, the blast as it goes over, its whine going away
		{ "jam", 1.15, "whooshBig", 0.7 }, { "jam", 1.4, "thruster", 0.75 }, { "jam", 1.45, "whoosh", 0.75 }, { "jam", 1.55, "elecPass", 0.8, 0.95 },
		-- the friend: the seat as they lean back to look up, and forward after it
		{ "friend", 0.45, "seat", 0.7 }, { "friend", 1.45, "leather", 0.8 },
		-- pleased with themself: sinks into the seat
		{ "fly", 0.15, "seat", 0.6 }, { "fly", 0.85, "leather", 0.7 },
		-- the jets start to sputter after the first warning; the seat as the viewer leans to the screen
		{ "dash", NOGAS.at + 0.3, "seat", 0.5 }, { "dash", NOGAS.at + 0.55, "sputter", 1, nil, nil, 2.2, 0.3 },
		-- the jets wind down and die; pressed back into the seat
		{ "uhoh", 0.1, "powerDown", 1.0, nil, nil, 1.5, 0.4 }, { "uhoh", 0.68, "seat", 0.6 },
		-- hanging there: two coughs from the jets, a groan from the car as the nose tips
		{ "hang", 0.08, "blowoff", 1 }, { "hang", 0.2, "blowoff", 0.8, 1.2 }, { "hang", 0.55, "springs", 0.6 },
		-- down: the user's falling whistle, from the tip of the nose to the bank's roof, where the hit cuts it
		{ "drop", FALL.lead - WHISTLE.lead, "fall", 1, nil, nil, contactAt - fallFrom + WHISTLE.lead, 0.05 },
		-- through the portico: the user's rock smash, stone and timber coming down, a low roll
		{ "crash", c, "rockSmash", 1 }, { "crash", c, "crashRoof", 0.8, nil, nil, 1.5, 0.4 }, { "crash", c, "rolling", 0.7, nil, nil, 1.4, 0.4 },
		{ "crash", c + 0.02, "crashLow", 0.45 },
		-- the floor and the doors: metal, a boom, glass
		{ "crash", f, "crashBig", 0.65, nil, nil, 1.6, 0.4 }, { "crash", f, "crashCar", 0.7, nil, nil, 1.3, 0.4 }, { "crash", f, "sub", 0.75 },
		{ "crash", f + 0.04, "glass", 0.3, nil, nil, 1.0, 0.3 },
		-- what comes down after: stone on the steps and the road, glass, the brass $ rolling out; the money: coins
		{ "crash", f + 0.22, "junk", 0.8, nil, nil, 1.2, 0.3 }, { "crash", f + 0.4, "glassFall", 0.8 }, { "crash", f + 0.7, "hubcap", 0.6, nil, nil, 1.0, 0.3 },
		{ "crash", f + 0.25, "coins", 1 }, { "crash", f + 0.9, "coins2", 1 }, { "crash", f + 1.45, "coins", 0.8, 1.08 },
		-- stone landing in the junction (the columns, the pediment: the check tool's "lands"), bags after it
		{ "crash", c + 0.95, "thud", 0.8, 0.72 }, { "crash", c + 1.2, "thud", 0.9, 0.66 }, { "crash", c + 1.55, "thud", 1, 0.6 },
		{ "crash", f + 1.3, "thud", 0.6, 1.12 }, { "crash", f + 1.75, "thud", 0.7, 0.94 }, { "crash", f + 2.3, "thud", 0.5, 1.06 },
		-- the sign drops again: the rock smash, lower; stone and glass after it
		{ "crash", a + 0.02, "rockSmash", 0.55, 0.78 }, { "crash", a + 0.05, "junk", 0.6, 0.9, nil, 1.0, 0.3 }, { "crash", a + 0.3, "glassFall", 0.5 },
		-- two late bags onto the roofs under the lens
		{ "burst", 0.15, "thud", 0.7, 1.15 }, { "burst", 0.45, "thud", 0.6, 1.05 }, { "burst", 0.5, "coins2", 0.5 },
		-- the police: tyres as the two cars brake and skid round, one after the other
		{ "burst", 0.6, "skid", 0.9, nil, nil, 0.6, 0.2 }, { "burst", 0.72, "skid", 0.7, 1.12, 2.6, 0.5, 0.2 },
		-- the Roadster: tyres in the doorway, out through the beam and the bags, down off the steps, round on its tyres, away
		{ "burst", b - BURST.shake, "brake", 0.5, nil, nil, 0.75, 0.2 }, { "burst", b + 0.12, "junk", 0.55, 0.9, nil, 0.9, 0.3 },
		{ "burst", b + 0.15, "crashLow", 0.3 }, { "burst", b + 0.2, "coins2", 0.6 }, { "burst", b + 0.42, "thud", 0.6, 0.8 },
		{ "burst", spinAt - T.burst.t, "chirp", 1 }, { "burst", spinAt - T.burst.t + 0.26, "chirp", 0.9, 0.92 },
		{ "burst", launchAt - T.burst.t - 0.05, "brake", 0.6, 1.08, nil, 0.8, 0.25 },
		-- after it: the first police car's tyres, then the second's; bags off the Roadster's nose onto the cars' roofs
		{ "burst", COPS[1].go, "chirp", 0.8, 0.85 }, { "chase", COPS[2].go - T.burst.len, "chirp", 0.8, 0.8 },
		{ "chase", 0.3, "thud", 0.5, 1.2 }, { "chase", 0.55, "coins2", 0.5 }, { "chase", 0.62, "thud", 0.45, 1.1 }, { "chase", 0.95, "thud", 0.4, 1.2 },
		{ "chase", 1.25, "thud", 0.35, 1.1 },
	}
	-- NO GAS: a beep with each blink
	for i = 1, NOGAS.blinks do
		table.insert(rows, { "dash", NOGAS.at + (i - 1) * NOGAS.every, "beep", 1.5 })
	end
	S.Cues = cues(rows)
end

S.Captions = {} -- (every word heard is a voice row, with its own subtitle: Film.Voices and S.Voices, below)

---------------------------------------------------------------------------------------------
-- The film
---------------------------------------------------------------------------------------------
local Film = {} :: any
Film.name = "drop"
Film.Shots = S
Film.Length = S.Length -- s of picture
Film.Rate = 1 -- as cut: its speed is in the cut (the chase plays at 1.12)
Film.Natural = {}

-- Voice rows (Config.Voices' shape; who = whose mouth: a name in the Director's rigs), and when each is spoken (S.Voices).
Film.Voices = {
	-- the friend, squeaky like the chase's passenger (about 400 Hz): "huh1" (foerx_231, public), its voice 0.05-0.4 s of the file,
	-- 275-307 Hz rising, played x1.35. Their mouth by its loudness, then left a little open: confused. Level: -18 dB at its loudest at
	-- 1 by the scout's probe (the dialogue -10): x1.45, about 4 dB under the dialogue, where the chase has its passenger
	{
		key = "FriendHuh", who = "pal", id = 116510751842688, pitch = 1.35, from = 0.05, mouth = 0.8,
		length = 0.75, volume = 1.45,
		text = "Huh?",
		lines = { { 0, 0.75, "Huh?" } },
		envRate = 15,
		env = { 0.5, 0.9, 1, 0.8, 0.45, 0.35, 0.35, 0.35, 0.35, 0.35, 0.35, 0.35 },
	},
	-- the driver, as the jets die (user, 2026-11-14: 'instead of the same "oh no" use a higher pitched "73249537360691" which says
	-- Uh, oh'): "Uh Oh" (Requiem_diamondd, public; 1.09 s; "Uh" 0.20-0.35 s at 185 Hz, "oh" 0.43-0.98 s at 145 Hz: a low voice),
	-- played x2.6: 481 and 377 Hz, 397 on average, where the friend's lines are (the chase's "Oh no!" played at 442, "Huh?" at 408);
	-- it lasts 0.36 s from 0.15 s into the file. Their mouth by its loudness at that speed (backups\2026-11-14-film2-cut3\tools\
	-- cut3_probe.lua), then left as open as their face is (DropFilmClips dropUhOh); the words stay up 0.9 s. Level: x1.32 = 1.4 dB
	-- under the dialogue by the meter, which weighs the file at its own pitch: played x2.6 its energy sits 1.5 to 2.5 dB higher
	-- for the ear, so that is the dialogue level; the cabin's sounds are 7 dB under it (Bed.uhoh)
	{
		key = "UhOh", who = "driver", id = 73249537360691, pitch = 2.6, from = 0.15, mouth = 0.9,
		length = 0.9, volume = 1.32,
		text = "Uh, oh",
		lines = { { 0, 0.9, "Uh, oh" } },
		envRate = 15,
		env = { 0.91, 0.64, 1, 0.94, 0.56, 0.41, 0.41, 0.41, 0.41, 0.41, 0.41, 0.41, 0.41, 0.41 },
	},
}
S.Voices = { { T.friend.t + 1.2, 1 }, { T.uhoh.t + UHOH.at, 2 } }

-- Sound rows (Config.CineSounds' shape). Levels from their waveforms (the scout's probe, backups\2026-11-13-film2\SCOUT.md 5, and
-- tools\drop_loudness.py): nobody here has heard them. PSE = Pro Sound Effects, APM: Roblox's licensed libraries.
Film.Sounds = {
	-- beds, levelled shot by shot (the shots' mix)
	hornBed = { id = "rbxassetid://9117092168", volume = 3, loop = true, region = { 0.3, 10.3 }, muffle = true }, -- PSE "New York Auto Horns 5": many horns, far and near
	traffic = { id = "rbxassetid://9112888672", volume = 1, loop = true, region = { 0, 26 }, muffle = true }, -- PSE "Traffic New York City 1": the street's wash
	idle = { id = "rbxassetid://9112734734", volume = 0.3, loop = true, region = { 44, 54 } }, -- (the chase's) PSE "1969 Chevrolet Chevelle, Long Idle": engines standing
	jet = { id = "rbxassetid://9116930984", volume = 1.3, loop = true, timePos = 5 }, -- (the chase's) PSE "Mini Jet Car": the Roadster's jets
	wind = { id = "rbxassetid://9116938734", volume = 0.8, loop = true, region = { 2, 26 }, muffle = true }, -- (the chase's) PSE "Missile Air, Air Rushing By"
	paper = { id = "rbxassetid://9113726628", volume = 2.5, loop = true, region = { 0.4, 9.4 } }, -- PSE "Cash Flutter Throwing Paper Money Into Air 2"
	-- horns, each its own car (363, 186, 421 and 102 Hz)
	horn2 = { id = "rbxassetid://9120382656", volume = 0.5, timePos = 0.25, dur = 1.7, voices = 2 }, -- PSE "Vehicle Horn 2"
	horn5 = { id = "rbxassetid://9120382947", volume = 1.1, dur = 1.45, voices = 2 }, -- PSE "Vehicle Horn 5": two honks
	hornBuzz = { id = "rbxassetid://9120383448", volume = 0.8, dur = 0.3, voices = 2 }, -- PSE "... European Buzzing Whine 1": a short one
	hornLow = { id = "rbxassetid://9120386023", volume = 1.2, dur = 0.75 }, -- PSE "... Short Long Honks 9"
	-- the fly-by (the chase's rows)
	whoosh = { id = "rbxassetid://9126229255", volume = 0.7, voices = 2 }, -- PSE "Whoosh By Fast Airy"
	whooshBig = { id = "rbxassetid://9120697840", volume = 0.6, timePos = 0.6, dur = 2, voices = 2 }, -- PSE "Whoosh By Howling Wind Light Rumbling 3"
	elecPass = { id = "rbxassetid://9114239752", volume = 0.7, timePos = 1.35, voices = 2 }, -- PSE "Electric Car Pass By Airy Whirring Whine 10"
	thruster = { id = "rbxassetid://9120010568", volume = 0.9 }, -- PSE "Thruster Blast 23"
	-- inside the cars (the chase's rows)
	seat = { id = "rbxassetid://9118896854", volume = 2.5, timePos = 0.08, dur = 0.9, voices = 2 }, -- PSE "Seat Movement 2"
	leather = { id = "rbxassetid://9116257394", volume = 1.5, timePos = 3.95, dur = 0.45 }, -- PSE "Leather Strain 3"
	-- NO GAS
	beep = { id = "rbxassetid://9125359781", volume = 2.5, timePos = 0.98, dur = 0.22, voices = 2 }, -- PSE "Alarm Beep Slow Console Lower Pitch Constant": one beep, 1,560 Hz
	sputter = { id = "rbxassetid://9116376366", volume = 0.3, timePos = 3.1, dur = 1.9 }, -- PSE "Maggot Hard Start 4": a sputter petering out
	powerDown = { id = "rbxassetid://9117870559", volume = 0.9, timePos = 0.2, dur = 2.2 }, -- PSE "Power Down 1"
	blowoff = { id = "rbxassetid://9116496074", volume = 2, dur = 0.35, voices = 2 }, -- (the chase's) PSE "Medium Pressure Air Release 6": a jet's cough
	springs = { id = "rbxassetid://9120367386", volume = 0.7, timePos = 0.85, dur = 0.8 }, -- (the chase's) PSE "Vehicle Brake Squeaks Ronks 6": a metal groan
	-- the fall (user, 2026-11-14: 'use "170297200" while falling'): "Cartoon Falling" (Aurarus, public; 6.19 s): one pure whistle
	-- gliding down from 4,450 Hz (0.8 s in) to 1,950 (5.4 s), swelling to its loudest from 3.5 s. Played as it is, from 3.6 s: its
	-- loud last stretch, 2,550 down to 2,050 Hz over the fall, cut by the hit (the slide whistle of the first two cuts is gone)
	fall = { id = "rbxassetid://170297200", volume = 0.83, timePos = 3.6, dur = 1.44 },
	-- the crash
	-- (user: 'and "8275560362"') "Rock Smash Sound effect" (nabinetus_ban, public; 1.03 s): a hit, not a fall: loudest in its first
	-- 0.2 s, 70-80 % of it under 400 Hz, dying away over a second. So it is the landing: on the portico's stone, and again, lower,
	-- when the sign drops. A loud file (-2.6 dB, flat-topped): at 0.5 it is the first hit's loudest sound
	rockSmash = { id = "rbxassetid://8275560362", volume = 0.5, voices = 2 },
	crashRoof = { id = "rbxassetid://9120957463", volume = 0.3, timePos = 0.2, dur = 1.7 }, -- PSE "Wood Roof Crash 1": something heavy falls through
	crashCar = { id = "rbxassetid://9120369181", volume = 0.4, timePos = 0.2, dur = 1.5 }, -- PSE "Vehicle Crash 2": metal and glass
	crashBig = { id = "rbxassetid://9116546358", volume = 0.5, timePos = 0.25, dur = 2.2 }, -- (the chase's crash) PSE "Metal Crash 3": huge impact, debris
	crashLow = { id = "rbxassetid://9114063800", volume = 0.8, timePos = 0.12, voices = 2 }, -- (the chase's) PSE "Destroying A Car Metal Dinging Hits 4"
	rolling = { id = "rbxassetid://1841354543", volume = 0.6, timePos = 0.35, dur = 2 }, -- (the chase's) APM "Deep Gaia Rolling Impact 3"
	sub = { id = "rbxassetid://9119661508", volume = 0.8, timePos = 0.08, dur = 1.6 }, -- (the chase's) PSE "Sub Boom Slapback Element 2"
	glass = { id = "rbxassetid://9118763010", volume = 2.5, timePos = 0.8, dur = 1.5 }, -- (the chase's) PSE "Safety Glass 1"
	glassFall = { id = "rbxassetid://9118763999", volume = 0.6, timePos = 2.55, dur = 1, voices = 2 }, -- (the chase's) PSE "Safety Glass 1, Debris Fall Off Auto"
	junk = { id = "rbxassetid://9116714072", volume = 0.3, timePos = 0.45, dur = 1.4, voices = 2 }, -- (the chase's) PSE "Metal Junk 1": pieces on concrete
	hubcap = { id = "rbxassetid://9116741903", volume = 0.6, timePos = 5.2, dur = 1.3 }, -- (the chase's) PSE "Metal Lid Wobble Spin Settle": the bank's medallion rolling out
	-- the money
	coins = { id = "rbxassetid://9113849583", volume = 0.6, dur = 1.4, voices = 2 }, -- PSE "Coin Throws 2"
	coins2 = { id = "rbxassetid://9113849651", volume = 0.7, dur = 0.7, voices = 2 }, -- PSE "Coin Throws 3"
	thud = { id = "rbxassetid://9113805607", volume = 2, timePos = 0.26, voices = 3 }, -- (the chase's) PSE "Cinder Block Impact Falling To Dirt 5": a bag or a stone landing
	-- the police and the getaway (the chase's rows)
	siren = { id = "rbxassetid://9117810961", volume = 1.5, loop = true, region = { 0.2, 4.4 } }, -- PSE "Police Siren Slow Vehicle Away 2": the first police car, wailing
	yelp = { id = "rbxassetid://9119165420", volume = 1, loop = true, region = { 0.5, 2.5 } }, -- PSE "Siren Yelp 1": the second
	skid = { id = "rbxassetid://9120398310", volume = 1.2, timePos = 2.2, dur = 1.7, voices = 2 }, -- PSE "Vehicle Skids In Fast 2"
	brake = { id = "rbxassetid://9113661285", volume = 1.3, timePos = 0.45, voices = 2 }, -- PSE "Cadillac Peel Out Tire Screech 2": tyres spinning up
	chirp = { id = "rbxassetid://9126104014", volume = 0.9, timePos = 1.18, dur = 0.3, voices = 2 }, -- PSE "Tire Chirp Engine Car In Short Punchy Skids 1"
}
-- Everything but the voices, by shot (CineAudio multiplies a shot's loops and one-shots by it): set by numbers, tools\drop_loudness.py
-- (film 1's meter; its dialogue reads -13.9 there). The jam's horns up to the dialogue level (the street is what that shot is), the
-- cabin up a little, the street down under the friend's "Huh?", the dying jets down under "Uh, oh". A shot not named = 1.
-- (2026-11-14, the third cut: the crash and the ending are levelled by their own rows and cues, not here: no moment of the film
-- reads more than 3 dB over the dialogue.)
Film.Bed = { jam = 1.44, friend = 0.88, fly = 1.3, uhoh = 0.84 }

-- The light: NIGHT (2026-11-14, user: "also make the animation at night"; the first two cuts were at one in the afternoon): the
-- chase's own night look (Config.Night: its clock, sky and Lighting rows), so the Director's night things work as they do there:
-- the Roadster's lamps and their flares, the cabin's light in its close-ups, the police cars' bars. The event that follows is at
-- night as well, so nothing changes as the film hands over.
Film.Look = { Clock = Config.Night.Clock, Sky = Config.Night.Sky, Look = Config.Night.Look }

Film.Clips = Clips

-- What it builds and moves: loaded when a film is played (a client), never at require
local Props: any = nil
local function props(): any
	if not Props then
		Props = require(script.Parent:WaitForChild("DropFilmProps"))
	end
	return Props
end

-- Who: the viewer at the wheel (the Director's driver), in the Roadster all through: nobody gets out of it (2026-11-14: user:
-- "remove the im ok scene", "remove the running from cops animation"); the friend in their own Roadster ("pal": a friend in this
-- server, else a friend, else the chase's stand-in; seated as a driver, DropFilmProps puts them in their car). No passenger, nobody
-- on foot.
Film.cast = {
	driver = true,
	people = {
		{ name = "pal", make = function(parent: Instance, d: any): any
			return props().makePal(parent, d, Film)
		end },
	},
}
-- (the jam's cars are the game's real traffic models: DropFilmProps builds them; the two police cars are the Director's own)
Film.cars = { cops = #COPS }
Film.paths = {
	flight = function(t: number, _u: number, _shot: any): CFrame
		return S.flight(t)
	end,
}
Film.stage = nil -- the map's own ground, no stage smoke

function Film.build(d: any)
	props().build(d, Film)
end
function Film.assets(d: any): { any }
	return props().assets(d, Film)
end
function Film.settle(d: any)
	props().settle(d, Film)
end
function Film.frame(d: any, shot: any, t: number, u: number, dt: number, newShot: boolean)
	props().frame(d, Film, shot, t, u, dt, newShot)
end
function Film.restore(d: any)
	props().restore(d, Film)
end

return Film
