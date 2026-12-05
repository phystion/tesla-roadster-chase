--!strict
-- CineAudio: the film's sound. All flat (2D) Sounds in SoundService, so WorldQuiet's fade of the world's own sounds leaves them
-- alone and SettingsController's RoadsterSfx group (the SOUND slider) carries them. It is a film mix, not positional: each shot
-- sets the loops' levels (Shots mix), one-shots fire on their cues (Shots.Cues), every cut moves the levels in CUT_RAMP s.
-- Voice: Config.Voices. An uploaded id plays as a Sound; while it's 0, Roblox text-to-speech says the same words at the same
-- moment (AudioTextToSpeech -> AudioDeviceOutput, the IntroAudio way).
-- 2026-11-13: the film is a table (Shared/AdminAbuse/CineFilms): its Sounds, Voices, Bed, Levels, Loops, its clock (Rate, Natural) and its
-- Shots' Cues / Steps / Voices are read from the one the Director plays; none given = the first film, as before.
--   local a = Audio.new(look, film?); a:prepare(); a:update(t, shot, dt); a:stop(fade?)

local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AA = Shared:WaitForChild("AdminAbuse")
local Config = require(AA:WaitForChild("Config"))
local Films = require(AA:WaitForChild("CineFilms"))
local CarFeel = require(Shared:WaitForChild("CarFeelConfig"))
local GameConfig = require(Shared:WaitForChild("Config"))

local Audio = {}
Audio.__index = Audio

local CUT_RAMP = 18 -- /s: how fast a loop reaches its level (under 0.1 s at a cut)
-- The loops a shot's mix can level: the film's own list (the first film's: CineFilms), else the three every film has (the car's engine outside
-- and inside, the game's far siren) and each of its sound rows with loop = true.
local function loopsOf(film: any): { string }
	if film.Loops then
		return film.Loops
	end
	local out = { "engine", "engineIn", "sirenFar" }
	local names = {}
	for name, row in film.Sounds or {} do
		if row.loop and not table.find(out, name) then
			table.insert(names, name)
		end
	end
	table.sort(names)
	for _, name in names do
		table.insert(out, name)
	end
	return out
end
-- The film's speed (Config.Cine.Rate, 11-07: "a little faster"): every sound plays that much faster so it stays on its picture; a cue's own length
-- and fade are film time, so they're that much shorter in real time. The voices, the voices played as one-shots and the score keep their pitch
-- (PitchShiftSoundEffect at 1 / Rate); engines, crashes and wind may rise with it, as they would.
-- 11-07 later (user: "in general the boss' voice sounds weird", "Yes, fix it"): the chief's two lines (Config.Voices `natural`) play at their own
-- speed with no pitch shifter, and the film's clock runs at x1 over them (Config.Cine.Natural). A one-shot plays at the clock's speed where its cue
-- is (Config.cineRateAt) and lasts the real seconds of its film time (Config.cineReal); the loops (the score, engines, sirens, the air) stay at
-- Rate throughout, so their pitch never jumps at a cut.
-- (2026-11-13: the rate is the film's own, self.rate; it was one constant)
local function keepPitch(s: Sound, rate: number)
	if math.abs(rate - 1) > 0.001 then
		local p = Instance.new("PitchShiftSoundEffect")
		p.Name = "KeepPitch"
		p.Octave = math.clamp(1 / rate, 0.5, 2)
		p.Parent = s
	end
end

-- A shot's number, or its keys { { u, value }, ... } at u.
local function keyed(v: any, u: number, default: number): number
	if v == nil then
		return default
	end
	if type(v) ~= "table" then
		return v
	end
	if u <= v[1][1] then
		return v[1][2]
	end
	for i = 2, #v do
		if u <= v[i][1] then
			local a, b = v[i - 1], v[i]
			return a[2] + (b[2] - a[2]) * (u - a[1]) / (b[1] - a[1])
		end
	end
	return v[#v][2]
end

function Audio.new(look: any, film: any?)
	local self = setmetatable({}, Audio) :: any
	self.look = look
	self.film = film or Films.get()
	self.rate = math.max(0.25, self.film.Rate or 1)
	self.loops = loopsOf(self.film)
	self.sounds = {} :: { [string]: Sound }
	self.extra = {} :: { [string]: { Sound } } -- one-shots that can overlap themselves
	self.base = {} :: { [string]: number } -- a loop's own speed
	self.muffled = {} :: { [string]: EqualizerSoundEffect }
	self.muffle = 0
	self.takeOf = {} :: { [string]: number }
	self.level = {} :: { [string]: number }
	self.cue = 1
	self.step = 1
	self.voice = 1
	self.fired = {}
	self.tts = {} :: { [number]: any }
	self.t = -1
	self.stopped = false
	local f = Instance.new("Folder")
	f.Name = "AdminCineSound"
	f.Parent = SoundService
	self.folder = f
	return self
end

local function newSound(parent: Instance, name: string, row: any, rate: number, keep: boolean?): Sound
	local s = Instance.new("Sound")
	s.Name = "Cine_" .. name
	s.SoundId = row.id
	s.Volume = row.volume or 1
	s.PlaybackSpeed = (row.pitch or 1) * rate
	s.Looped = row.loop == true
	if keep then
		keepPitch(s, rate)
	end
	if row.timePos then
		s.TimePosition = row.timePos
	end
	if row.region then
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(row.region[1], row.region[2]) -- Stop puts a Sound back at 0: this way a loop that stops and comes back in a later shot starts in its steady part too
		s.LoopRegion = NumberRange.new(row.region[1], row.region[2])
		s.TimePosition = row.region[1]
	end
	if row.eq then
		local e = Instance.new("EqualizerSoundEffect")
		e.LowGain, e.MidGain, e.HighGain = row.eq[1], row.eq[2], row.eq[3]
		e.Parent = s
	end
	s.Parent = parent
	return s
end

function Audio:prepare()
	local film = self.film
	local rows = film.Sounds or {}
	local voices = film.Voices or {}
	local RATE = self.rate
	local list = {}
	-- the engine: the car's own (its top load layer), through the door when we're inside
	local tier = CarFeel.Engines[self.look.Engine or "Stock"] or CarFeel.Engines.Stock
	local layer = tier.on[#tier.on]
	local engineId = layer[1]
	local pitch = math.clamp(6000 / (layer[2] or 6000), 0.7, 1.3)
	self.engineVolume = tier.Volume or 0.8
	local function add(name: string, row: any, keep: boolean?)
		local s = newSound(self.folder, name, row, RATE, keep)
		self.sounds[name] = s
		table.insert(list, s)
		return s
	end
	add("engine", { id = engineId, volume = 0, loop = true, pitch = pitch })
	add("engineIn", { id = engineId, volume = 0, loop = true, pitch = pitch * 0.92, eq = { 2, -8, -26 } })
	add("sirenFar", { id = GameConfig.Sounds.Siren, volume = 0, loop = true })
	self.base.engine, self.base.engineIn = pitch, pitch * 0.92
	for name, row in rows do
		if not self.sounds[name] then
			-- (its pitch kept at the film's rate: words, the score, and any row a film marks keepPitch, 2026-11-13: its own music)
			local keep = row.voice == true or name == "score" or row.keepPitch == true
			local s = add(name, row, keep)
			if row.loop then
				self.base[name] = row.pitch or 1
				s.Volume = 0
			end
			if row.muffle then
				local e = Instance.new("EqualizerSoundEffect")
				e.LowGain, e.MidGain, e.HighGain = 0, 0, 0
				e.Parent = s
				self.muffled[name] = e
			end
			if row.voices and row.voices > 1 then
				local more = {}
				for _ = 2, row.voices do
					table.insert(more, newSound(self.folder, name, row, RATE, keep))
				end
				self.extra[name] = more
			end
		end
	end
	for i, v in voices do
		local asset = Config.voiceAsset(i, voices)
		if asset ~= "" then
			add(v.key, { id = asset, volume = v.volume, pitch = v.pitch }, not v.natural) -- (the chief's: no pitch shifter)
		end
	end
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)
	-- text-to-speech for a line with no uploaded id
	for i, v in voices do
		if Config.voiceAsset(i, voices) == "" then
			task.spawn(function()
				self:_prepareTts(i, v)
			end)
		end
	end
end

function Audio:_prepareTts(i: number, v: any)
	local ok, err = pcall(function()
		local tts = Instance.new("AudioTextToSpeech")
		tts.Name = "Cine_" .. v.key
		tts.Text = v.text
		tts.VoiceId = v.voiceId or "3"
		tts.Pitch = v.ttsPitch or 0
		tts.Speed = 1
		tts.Parent = self.folder
		local out = Instance.new("AudioDeviceOutput")
		out.Parent = self.folder
		local fader = Instance.new("AudioFader")
		fader.Volume = 2
		fader.Parent = self.folder
		local w1 = Instance.new("Wire")
		w1.SourceInstance = tts
		w1.TargetInstance = fader
		w1.Parent = self.folder
		local w2 = Instance.new("Wire")
		w2.SourceInstance = fader
		w2.TargetInstance = out
		w2.Parent = self.folder
		local status = tts:LoadAsync()
		if status == Enum.AssetFetchStatus.Success and tts.TimeLength > 0 then
			-- fits the file's length, so the cuts still land (x the film's rate: its length is film time; the chief's at x1, the clock's speed over them)
			tts.PlaybackSpeed = math.clamp(tts.TimeLength / math.max(0.5, v.length - 0.1), 0.8, 1.6) * (if v.natural then 1 else self.rate)
			self.tts[i] = { player = tts, fader = fader }
		else
			warn("[CineAudio] text-to-speech did not load:", v.key, status)
		end
	end)
	if not ok then
		warn("[CineAudio] text-to-speech:", err)
	end
end

-- (at = the cue's film time: it plays at the film clock's speed there, Config.cineRateAt; a KeepPitch shifter follows it, off at x1)
local function fireOneShot(film: any, s: Sound, at: number, vol: number?, row: any, pitch: number?, from: number?, length: number?, fade: number?)
	local volume = (row.volume or 1) * (vol or 1)
	local rate = Config.cineRateAt(at, film)
	s.Volume = volume
	s.PlaybackSpeed = (row.pitch or 1) * (pitch or 1) * rate
	local keep = s:FindFirstChild("KeepPitch") :: any
	if keep and keep:IsA("PitchShiftSoundEffect") then
		keep.Octave = math.clamp(1 / rate, 0.5, 2)
		keep.Enabled = math.abs(rate - 1) > 0.001
	end
	s.TimePosition = from or row.timePos or 0
	s:Play()
	-- a cue's own length and fade override the row's (11-06: the crash's tails faded out by the next cut); film time, so on the film's clock in real time
	local dur = length or row.dur
	if dur then
		local steps = math.max(4, math.floor(Config.cineReal(at + dur, at + dur + (fade or 0.08), film) / 0.02 + 0.5))
		task.delay(Config.cineReal(at, at + dur, film), function()
			-- out in a moment, not a click (unless the same sound has started over meanwhile)
			for k = 1, steps do
				if not s.Parent or s.Volume > volume then
					return
				end
				s.Volume = volume * (1 - k / steps)
				task.wait(0.02)
			end
			if s.Parent then
				s:Stop()
			end
		end)
	end
end

-- A free copy of a one-shot that can overlap itself.
function Audio:_voice(name: string): Sound?
	local s = self.sounds[name]
	local more = self.extra[name]
	if s and more and s.IsPlaying then
		for _, m in more do
			if not m.IsPlaying then
				return m
			end
		end
	end
	return s
end

-- Levels for this frame; every cue past t fires once (a client running late skips what it missed by over 0.25 s).
function Audio:update(t: number, shot: any, dt: number)
	if self.stopped then
		return
	end
	local film = self.film
	local Shots = film.Shots
	local rows = film.Sounds or {}
	local levels = film.Levels or Config.CineLevels
	local RATE = self.rate
	local mix = shot and shot.mix or {}
	local u = t - (if shot then shot.t or 0 else 0)
	local pitches = shot and shot.pitch
	-- the shot's level for everything but the voices (Config.CineBed, the 11-06 leveling): its loops, and the one-shots and steps fired in it
	local bed = (if shot and film.Bed then film.Bed[shot.id] else nil) or 1
	-- inside the car the sirens lose their highs
	local inside = if shot and shot.kind == "INT" then 1 else 0
	if math.abs(self.muffle - inside) > 0.01 then
		self.muffle += (inside - self.muffle) * math.clamp(dt * CUT_RAMP, 0, 1)
		for _, e in self.muffled do
			e.MidGain = -9 * self.muffle
			e.HighGain = -30 * self.muffle
		end
	end
	for _, name in self.loops do
		local s = self.sounds[name]
		if s then
			local row = rows[name]
			local gain = if name == "engine" or name == "engineIn" then self.engineVolume * levels[name] elseif row then row.volume else levels.sirenFar
			local want = keyed(mix[name], u, 0) * gain * bed
			local cur = self.level[name] or 0
			cur += (want - cur) * math.clamp(dt * CUT_RAMP, 0, 1)
			self.level[name] = cur
			s.Volume = cur
			local speed = (self.base[name] or 1) * keyed(pitches and pitches[name], u, 1) * RATE
			if math.abs(s.PlaybackSpeed - speed) > 0.002 then
				s.PlaybackSpeed = speed
			end
			if want > 0.001 and not s.IsPlaying then
				s:Play()
			elseif cur < 0.001 and want <= 0.001 and s.IsPlaying then
				s:Stop()
			end
		end
	end
	local cues = Shots.Cues or {}
	while self.cue <= #cues and cues[self.cue][1] <= t do
		local c = cues[self.cue]
		self.cue += 1
		if t - c[1] < 0.25 then
			local s, row = self:_voice(c[2]), rows[c[2]]
			if s and row then
				-- (a voice heard as a one-shot, row.voice, keeps its own level: the shot's leveling is for the rest)
				fireOneShot(film, s, c[1], (c[3] or 1) * (if row.voice then 1 else bed), row, c[4], c[5], c[6], c[7])
			end
		end
	end
	local steps = Shots.Steps or {}
	while self.step <= #steps and steps[self.step][1] <= t do
		local i = self.step
		self.step += 1
		if t - steps[i][1] < 0.25 then
			local name = if i % 2 == 0 then "step2" else "step1"
			local s, row = self.sounds[name], rows[name]
			if s and row then
				fireOneShot(film, s, steps[i][1], (steps[i][2] or 1) * bed, row)
			end
			-- the heel: a different take each time
			local heel, heelRow = self.sounds.heel, rows.heel
			if heel and heelRow then
				fireOneShot(film, heel, steps[i][1], (steps[i][2] or 1) * bed, heelRow, nil, heelRow.takes[(i % #heelRow.takes) + 1])
			end
		end
	end
	local voices = Shots.Voices or {}
	local voiceRows = film.Voices or {}
	while self.voice <= #voices and voices[self.voice][1] <= t do
		local at, which = voices[self.voice][1], voices[self.voice][2]
		self.voice += 1
		local v = voiceRows[which]
		local late = t - at
		if v and late < v.length * 0.5 then
			local s = self.sounds[v.key]
			if s then
				-- (a row's times are played time: a clip sped up (pitch) runs through its file that much quicker; the film's rate on top, its
				-- pitch kept by KeepPitch; `late` is film time, so where in the file is the same. The chief's (`natural`): x1, the clock at x1 over them)
				s.PlaybackSpeed = (v.pitch or 1) * (if v.natural then 1 else RATE)
				s.TimePosition = (v.from or 0) + late * (v.pitch or 1)
				s:Play()
			elseif self.tts[which] then
				pcall(function()
					-- the SOUND slider: a voice from the Audio API doesn't go through its SoundGroup
					local group = SoundService:FindFirstChild("RoadsterSfx")
					self.tts[which].fader.Volume = 2 * (if group and group:IsA("SoundGroup") then group.Volume else 1)
					self.tts[which].player:Play()
				end)
			end
		end
	end
end

-- Everything down over `fade` s, then gone.
function Audio:stop(fade: number?)
	if self.stopped then
		return
	end
	self.stopped = true
	local folder = self.folder
	local t = fade or 0
	if t > 0 then
		local start = {}
		for _, s in self.sounds do
			start[s] = s.Volume
		end
		local t0 = os.clock()
		task.spawn(function()
			while os.clock() - t0 < t do
				local k = 1 - (os.clock() - t0) / t
				for s, v in start do
					s.Volume = v * k
				end
				task.wait()
			end
			folder:Destroy()
		end)
	else
		folder:Destroy()
	end
end

return Audio
