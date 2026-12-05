--[[
	IntroAudioConfig: the premiere intro's sound pass and voice-over (played by Shared/IntroAudio
	from Shared/Cinematic's director). All times are seconds of intro time, written as
	{beat, offset} against Cinematic:beats() so they move with the director's own constants.

	VOICE-OVER (ElevenLabs drop-in): paste each uploaded recording's id into `asset` below
	("rbxassetid://123" or just the number). Empty = Roblox text-to-speech speaks the line live.
	A pasted file replaces the whole line (all its TTS segments) and goes through the same Hall
	chain (reverb + echo), so upload CLEAN takes, no effects. Line 1 is the user's recording
	since 2026-10-25: the presenter shot, the crowd's cheer and the subtitle are timed to its
	words (Cinematic LINE_AT / LINE_ROADSTER / LINE_END); a new take needs those re-measured.
	The second beat is the user's rage sound (no line 2 any more).
	`text` must equal the subtitle in Cinematic's CUES (it is how a line finds its cue); `say`
	is what TTS speaks (same words, emphasis only).
]]

local function id(n: number): string
	return "rbxassetid://" .. tostring(n)
end

local C = {}

-- TTS "United States male #1" (VoiceId 3, measured F0 ~113 Hz). The "Host voice" 11 measured
-- ~282 Hz (female); the user asked for a male presenter.
C.Voice = {
	{
		key = "Presenter1",
		text = "Ladies and gentlemen... the all-new Roadster!", -- = Cinematic CUES line 1
		-- the user's recording "intro1" (North & Co., 3.32 s; user 2026-10-25: "use
		-- "88287541526348" for the intro ladies and gentlemen ... voiceline instead of the ai
		-- generated one"). The text-to-speech below is only the fallback if it can't load.
		asset = id(88287541526348),
		-- its level: gated RMS 0.132 at volume 1, what the text-to-speech measured after "so quiet
		-- i cant hear it" (~0.13 avg), so 0.5 x the gain 2 below = 1 (the segments keep their own)
		volume = 0.5,
		envelope = true, -- the presenter's mouth follows this recording's loudness
		voiceId = "3", chain = "Hall",
		-- two segments for some showmanship (user: "more soul"): a slow, low build, then the
		-- reveal faster, higher and louder, landing on the crowd's cheer
		segments = {
			{ say = "Ladies and gentlemen...", speed = 0.9, pitch = -1, volume = 3 },
			{ say = "the all-new Roadster!", speed = 1.08, pitch = 2, volume = 3, at = { "cheer", -0.35 } },
		},
		-- user: "the man talking ladies and gentlemen is so quiet i cant hear it". Measured with an
		-- AudioAnalyzer: TTS at volume 1.6 = RMS 0.05 vs the cheer 0.15 and the horn 0.25. Now
		-- volume 3 (the max) x gain 2 = RMS ~0.19, the loudest thing while he speaks (the cheer
		-- starts ducked under him, the murmur ducks).
		gain = 2,
		gap = 0.12, -- s between segments (at least)
		slack = 0.35, -- may run this far past its subtitle window before TTS is sped up to fit
	},
	{
		-- The presenter's second beat is a RAGE, not a line (user 2026-10-21: "instead of oh wait
		-- no wheres the car - make him rage ... and tea kettle sound on top"). No subtitle, no
		-- ElevenLabs slot (the old "Wait... where is the car?!" line 2 is unused now). It goes
		-- through the presenter's mic (Hall); its length sets the end of the intro.
		-- 2026-10-23: the Shock scene is cut (Cinematic RAGE = false; user: "remove very last scene
		-- where man gets angry and instead have cops come out"): kept for a revival, never loaded.
		scene = "Shock",
		key = "Rage",
		asset = "rbxassetid://137107666928991", -- the user's rage sound (1.91 s)
		fileOnly = true, -- no text-to-speech fallback
		at = { "rage", 0 },
		volume = 3, gain = 1.4, -- a quiet file (peak 0.12): AudioPlayer max 3 + a 1.4x fader
		chain = "Hall",
		envelope = true, -- the presenter's rage pose follows this sound's loudness
	},
}

-- Effect chains (new Audio API). Hall = the presenter's mic in a big venue: reverb + a slap echo.
C.Chains = {
	Hall = {
		reverb = { DecayTime = 2.2, DryLevel = 0, WetLevel = -14, EarlyDelayTime = 0.04, LateDelayTime = 0.04, Density = 0.95, Diffusion = 0.9, HighCutFrequency = 6500 },
		echo = { DelayTime = 0.24, Feedback = 0.15, DryLevel = 0, WetLevel = -22 },
	},
}

-- Sound effects. pos: nil = 2D (stingers, whooshes, PA), "crowd" / "stage" / "curtain" (stage
-- anchors), "car" (the stolen Roadster), "cops" (one per cruiser, from its pull-out time; unused
-- since the chase was cut).
-- stop = {beat, offset} with fadeOut; loops run until stop or the end of the intro.
-- duck = the voice lines pull this loop down to volume x duck while they speak.
-- keepPitch = at the premiere's faster rate (Cinematic.Rate, 11-07) it keeps its own pitch (the music, the people); the rest rise with it.
C.Sfx = {
	-- 1 Establish
	-- no futuristic startup cue (99276388193132 removed, user 2026-10-21: "it happens during the
	-- cinematic which isnt needed")
	{ name = "Horn", id = id(9043234854), at = { "start", 0.4 }, volume = 0.6, keepPitch = true, stop = { "start", 2.6 }, fadeOut = 0.9 }, -- "Champion Fanfare" (Bruton, licensed library): the show opens
	{ name = "Murmur", id = id(9119995636), at = { "start", 0.5 }, pos = "crowd", loop = true, keepPitch = true, volume = 1.2, fadeIn = 1.8, stop = { "run", 1.2 }, fadeOut = 1.4, duck = 0.45, rolloff = { 30, 260 } }, -- PSE "Theater Walla 4", swells after the horn
	{ name = "LightHum", id = id(9112889082), at = { "start", 0 }, pos = "stage", loop = true, volume = 0.22, fadeIn = 1.0, stop = { "run", 0.4 }, fadeOut = 0.8, rolloff = { 25, 180 } }, -- PSE "Transformer Hum 1", the rig's buzz
	{ name = "Crane", id = id(9126228629), at = { "start", 0.05 }, volume = 0.3, pitch = 0.62 }, -- PSE "Whoosh Back Zoom Swoosh Fast Camera", slowed: the crane move
	{ name = "SpotSweep", id = id(9126229255), at = { "start", 1.6 }, volume = 0.16, pitch = 0.55 }, -- PSE "Whoosh By Fast Airy", slowed: a beam passing
	-- 2 Presenter
	{ name = "MicThump", id = id(96146353437735), at = { "line1", -0.22 }, volume = 0.9, pitch = 0.92 }, -- "microphone tap sfx"
	{ name = "Cheer", id = id(6167954153), at = { "cheer", 0 }, pos = "crowd", keepPitch = true, volume = 1.0, duck = 0.45, fadeIn = 0.7, stop = { "cheerEnd", 0 }, fadeOut = 1.0, rolloff = { 35, 300 } }, -- "Concert Cheering Sound Effect"
	-- 3 Reveal
	{ name = "Curtain", id = id(101142396819475), at = { "curtain", -0.05 }, pos = "curtain", volume = 1.3, pitch = 0.78, rolloff = { 40, 260 } }, -- "slow cloth whoosh cinematic sfx", heavier
	{ name = "CurtainRig", id = id(9114018695), at = { "curtain", 0 }, pos = "curtain", volume = 0.45, pitch = 0.8, rolloff = { 40, 260 } }, -- PSE "Curtains Curtain Hardware Rattle 5"
	{ name = "SnapLow", id = id(9119727134), at = { "snap", -0.02 }, volume = 2.6, pitch = 0.48 }, -- PSE "Switch Impact On Flip Up Large Metal 2", way down: the big clunk
	{ name = "SnapHigh", id = id(9119727134), at = { "snap", 0 }, volume = 1.1, pitch = 0.82 },
	{ name = "Gasp", id = id(88495424108255), at = { "recoil", -0.4 }, timePos = 0.3, pos = "crowd", keepPitch = true, volume = 2.0, pitch = 0.96, rolloff = { 35, 300 } }, -- "Crowd GaspShock - Sound Effect (HD)"
	{ name = "GaspLayer", id = id(88495424108255), at = { "recoil", -0.34 }, timePos = 0.3, pos = "crowd", keepPitch = true, volume = 1.2, pitch = 1.07, rolloff = { 35, 300 } },
	-- (Shock, cut 2026-10-23 with the rage: scene = "Shock" keeps these for a revival)
	{ scene = "Shock", name = "Sting", id = id(9040257121), at = { "shock", 0 }, volume = 0.75, stop = { "run", 0.3 }, fadeOut = 0.8 }, -- "Creeping Tension - Sting 1" (licensed library)
	-- the user's tea-kettle whistle on top of the rage, only for the rage's length: the file's
	-- first ~5 s are near silent, so it starts in the full whistle (6.0 s of 9.98)
	{ scene = "Shock", name = "Kettle", id = id(90024321478614), at = { "rage", 0 }, timePos = 6.0, volume = 0.8, stop = { "rageEnd", -0.15 }, fadeOut = 0.15, ownEnd = true }, -- ownEnd: the outro fade leaves it alone
	-- 4 Cops (2026-10-23, user: "cops playing sound "127714289075929" - a siren sound, come out
	-- flying with the jets under them and speed off past camera as we hear the engine go past the
	-- camera as they speed fast"): per flying cruiser (pos "flyCops", on its root, positional) a
	-- siren from just before the cut (under the reveal's last half second, while they are still
	-- behind the stage), and from its lift-off an engine and a jet hum; all three doppler from the
	-- real closing speed, so the pass-by sweeps across the stereo field and drops in pitch. A
	-- whoosh as each one goes past the lens (pos "copPass", 2D). pitchStep / timeStep: each
	-- cruiser's copy a little higher and later (no phasing between identical loops).
	-- sirens on the first four of the six cruisers only (2026-10-25), so the extra cars add engines
	-- and jets without stacking two more siren loops
	{ scene = "Cops", name = "CopSiren", id = id(127714289075929), pos = "flyCops", at = { "cops", -0.5 }, loop = true, doppler = true, cops = { 1, 2, 3, 4 },
		volume = 0.9, pitchStep = 0.035, timeStep = 1.3, rolloff = { 30, 600 } }, -- "Police Siren Sound Effect - No Copyright" (4.46 s, public)
	{ scene = "Cops", name = "CopEngine", id = id(107926721142093), pos = "flyCops", launch = true, at = { "cops", 0 }, loop = true, doppler = true,
		volume = 1.0, pitch = 0.82, pitchStep = 0.05, timeStep = 0.37, fadeIn = 0.35, rolloff = { 10, 320 } }, -- "Lamborghini Huracan Twin Turbo Revloop" (the SPORT engine), pitched down: a heavy V8 scream
	{ scene = "Cops", name = "CopJet", id = id(10185333704), pos = "flyCops", launch = true, at = { "cops", 0 }, loop = true, doppler = true,
		volume = 0.8, pitch = 0.9, pitchStep = 0.04, timeStep = 0.5, fadeIn = 0.25, rolloff = { 10, 240 } }, -- the FLY hum (EngineSoundController's FlyLoop): their jets
	{ scene = "Cops", name = "CopWhoosh", id = id(9126229255), pos = "copPass", at = { "cops", -0.3 }, volume = 0.55, pitch = 0.82, pitchStep = 0.06 }, -- PSE "Whoosh By Fast Airy": each pass
	-- (5 Getaway: cut, the intro ends at 12.0 s after line 2. Its sounds, if it comes back:
	-- Ignite 112954561712691, tyre screech 2458731104, Huracan rev loop 107926721142093 with
	-- C.Engine pitch-by-speed, backfire pops 17865169434, swing whoosh 9126229255.)
}

-- Every sound effect above plays at its volume x SfxMaster; the voice lines don't
-- (2026-10-25, user: "intro sfx for animation is still really loud"): one fader keeps the mix.
C.SfxMaster = 0.35
C.Engine = { burnPitch = 1.3, minPitch = 0.78, maxPitch = 1.32 } -- rev loop pitch: wheelspin, then by speed / top speed
-- `doppler` sounds: pitch x SoundSpeed / (SoundSpeed - closing speed), clamped (studs/s; ~1225 is
-- real air at 0.28 m per stud, a little lower exaggerates the drop: 190 studs/s = x1.21 / x0.85)
C.Doppler = { SoundSpeed = 1100, Min = 0.8, Max = 1.25 }
C.MusicDuck = -24 -- dB on the RoadsterMusic group (radio / menu music) while the intro plays
C.SkipFade = 0.25 -- s: skip fades everything out with the screen
C.EndFade = 0.6 -- s: finish / cancel
-- The ending (user: "at end make music and sfx fade out"): every sound fades over BedFade from
-- `total - BedLead`, the voice chain (reverb / echo tails) over the last VoiceTailLead s, the
-- picture fades to black over the last PictureLead s (Cinematic CUES), the music duck eases
-- back over DuckRelease s. Nothing is left playing when gameplay starts.
C.Outro = { BedLead = 1.45, BedFade = 1.6, VoiceTailLead = 0.6, DuckRelease = 1.5 }
C.VoiceWait = 3 -- s the first prepare() waits for the TTS lines (the screen is black then)
C.VoiceLate = 0.35 -- s a line may start after its cue if it was still generating; later = skipped

return C
