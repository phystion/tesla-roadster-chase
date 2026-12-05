--!strict
-- CineFilms: Admin Abuse's films, by name (2026-11-13: a second film, the MONEY DROP's, comes next to the chase). A film is a table; CineDirector
-- plays whichever it's given (Director.new({ id, film = Films.get(name) })), CineAudio and CineStage read the same table, and the server reads
-- its clock for how long it runs (Config.cineSeconds(film)). So a new film is one module returning such a table and a row here.
--   Films.get(name?) -> film?      (no name = Films.default; nil = no film of that name here)
--   Films.default = "chase"
--
-- A FILM (everything optional but name, Shots and Length; a film that leaves a part out gets none of it):
--   name      its name here ("chase", "drop"): the state attribute CineFilm, the packet's Film
--   Shots     the film as data, CineShots' shape: List (rows { id, len, t, place, hero, cam, cops, civ, people, rigs, fx, mix, pitch, kind, ... };
--             t = its start, worked out from the lengths), ById, Length, shotAt(t) -> shot, index; placeCF(name) -> CFrame (a shot's place on the
--             map), Places, Spots { [name] = { place, at, width? } }; Voices { { t, row } } (rows of film.Voices, in time order), Cues
--             { { t, sound, volume, pitch, from, length, fade } } (rows of film.Sounds, in time order), Steps { { t, volume } } (sounds step1 /
--             step2 / heel), Captions { { from, to, text } }, Settle { t, ... } (moments drawn behind the black before it opens),
--             YokePull { from, to, back, backTo, studs }, naturalWindows(voices) (checked against Natural)
--   Length    s of picture (film time) = Shots.Length;  Rate: the clock's speed (1 = as cut);  Natural { { from, to } }: film-time windows
--             the clock runs at x1 (voice rows with natural = true play there at their own speed)
--   Voices    voice rows, Config.Voices' shape: { key, who, id (0 / none = text-to-speech says `text`), length, volume, pitch, from, natural,
--             text, voiceId, ttsPitch, lines { { from, to, subtitle } }, envRate, env { 0..1 mouth by loudness }, mouth }. who = whose mouth
--             moves: "chief" (the default), "friend", "driver", or any name in director.rigs (people rows, rigs a film's build adds)
--   Sounds    sound rows by name, Config.CineSounds' shape ({ id, volume, loop, pitch, timePos, dur, region, eq, muffle, voices, voice (words
--             in a one-shot: its own level, its pitch kept), keepPitch (music: its pitch kept at the film's Rate; a loop called "score" always) });
--             Loops: the names a shot's mix can level (none = engine, engineIn, sirenFar + every row with loop = true);
--             Bed { [shot id] = level of everything but the voices };  Levels { engine, engineIn, sirenFar }
--   Look      the lighting while it plays, a DayNightConfig override row: { Clock, Sky, Look = a DayNightConfig.Looks name ("Day") or a look
--             table of its own (the chase's night) }
--   Clips     its own clips by name (CineClips' shape); a name not in it is looked up in CineClips
--   cast      { driver = true (the player's avatar in the driver's seat), friend = true (a friend beside them),
--             people = { { name, make = "chief" | "officer" | function(parent, director) -> rig, look = a Config.CastLooks key } } }: who stands
--             about, posed by a shot's people[name] keys and rigs[name] clip
--   cars      { cops = n (cruisers, posed by a shot's cops[i]), street = { { name, kind ("sedan" | "suv" | ...), Color3 } } (a shot's civ[name]) }
--   paths     { [name] = function(t, u, shot) -> CFrame }: a shot's hero = "name" takes the car's pose (in its place's frame) from it
--   stage     { smoke = { Spot names }, debris = a Spot name, plates = { { name, material, x0, z0, x1, z1, top } } (none = the map's own
--             ground), set = the copied streets' name (none = "AdminAbuseSet") }
--   Hooks, each called if it's there, an error in one is a warning and the film goes on:
--     build(director)     after the streets, the cars and the cast are built, before the downloads: props into director.props (preloaded with
--                         the rest, destroyed with the film), more rigs into director.rigs / director.people, more cars into director.civ
--     assets(director)    -> { Instance | content id string }: more to download behind the black
--     settle(director)    behind the black, after the film's Settle moments were drawn
--     frame(director, shot, t, u, dt, newShot)   every frame, after the Director's own posing (props, a dash screen, more cars)
--     restore(director)   as the world is put back (director.props goes by itself)
-- A film module is required on the SERVER too (its clock): nothing in it may need a client at require time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local Shots = require(AA:WaitForChild("CineShots"))

local Films = {}

Films.default = "chase"

-- The chase (2026-11-04 .. 11-07): the film as it was while it was the only one, from the modules and Config rows it always read. Nothing of it
-- lives here but who and what to build (CineDirector had these in its code).
local chase = {
	name = "chase",
	Shots = Shots,
	Length = Config.Cine.Length,
	Rate = Config.Cine.Rate,
	Natural = Config.Cine.Natural,
	Voices = Config.Voices,
	Sounds = Config.CineSounds,
	Bed = Config.CineBed,
	Levels = Config.CineLevels,
	Loops = { "engine", "engineIn", "siren", "yelp", "sirenFar", "jet", "heart", "score", "air", "road", "wind", "fire", "idle", "scene", "heli", "weightless" },
	Look = { Clock = Config.Night.Clock, Sky = Config.Night.Sky, Look = Config.Night.Look },
	cast = {
		driver = true,
		friend = true,
		people = {
			{ name = "chief", make = "chief" },
			{ name = "off1", make = "officer", look = "officer1" },
			{ name = "off2", make = "officer", look = "officer2" },
		},
	},
	cars = {
		cops = 3, -- three whole (the barricade is close up); one model each, moved shot to shot
		street = {
			{ "red", "sedan", Color3.fromRGB(170, 40, 40) },
			{ "dark", "sedan", Color3.fromRGB(30, 32, 36) },
			{ "suv", "suv", Color3.fromRGB(60, 70, 60) },
		},
	},
	-- the flip's own path: one curve across its shots, so the cuts stay continuous
	paths = { flip = Shots.flipPose, land = Shots.landPose },
	-- smoke over the crash and over the barricade, what flies off the crash (CineShots.Spots)
	stage = { smoke = { "Junction", "Block" }, debris = "Debris" },
}

local list: { [string]: any } = { chase = chase }
local looked: { [string]: boolean } = {}

-- A film that is its own module in this folder: "drop" = DropFilm, there or not (looked for once).
local MODULES: { [string]: string } = { drop = "DropFilm" }

function Films.get(name: string?): any
	local key = name or Films.default
	local film = list[key]
	if film == nil and MODULES[key] and not looked[key] then
		looked[key] = true
		local m = AA:FindFirstChild(MODULES[key])
		if m then
			local ok, mod = pcall(require, m)
			if ok and type(mod) == "table" then
				mod.name = mod.name or key
				list[key] = mod
				film = mod
			else
				warn("[AdminCine] film " .. key .. ":", mod)
			end
		end
	end
	return film
end

return Films
