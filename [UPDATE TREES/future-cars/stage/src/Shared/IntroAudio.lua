--[[
	IntroAudio (client): the premiere intro's sound pass and voice-over, driven by the
	director in Shared/Cinematic through its cue clock. Data in Shared/IntroAudioConfig.

	  local audio = IntroAudio.new()
	  audio:prepare(director)      -- anchors + voice lines (TTS generated here; yields <= VoiceWait once)
	  audio:start(director)        -- every play(): reset, schedule, duck the music
	  audio:update(director, t)    -- every played frame (never for pose() previews)
	  audio:fadeOut(seconds?)      -- skip: everything fades with the screen
	  audio:stop(reason)           -- finish / cancel: fade out fast, stop, un-duck
	  audio:destroy()

	Sounds (Sound instances) go through SettingsController's RoadsterSfx group; positional ones
	sit on stage anchors, the stolen car and the cruisers ("flyCops": one per flying cruiser of
	the last scene, from its lift-off when `launch`; "copPass": a 2D one-shot as each cruiser
	passes the lens). `doppler` sounds get their pitch from the real closing speed between the
	camera and their part, every frame. A cue or voice with `scene` plays only while the director
	says that scene is on (Cinematic:sceneOn: the cut Shock scene's rage, kettle and sting stay in
	the config for a revival). Voices use the Audio API:
	AudioTextToSpeech segments (or one AudioPlayer when an ElevenLabs id is pasted) -> chain
	(Hall: reverb + echo) -> AudioFader (follows RoadsterSfx.Volume) -> AudioDeviceOutput.
	If a line fails to generate, its subtitle still shows and nothing else changes.
	audio.log lists what started when (for tests): {name, cue, at}.
]]

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent:WaitForChild("IntroAudioConfig"))

local IntroAudio = {}
IntroAudio.__index = IntroAudio

local LINEAR = Enum.EasingStyle.Linear
local FETCH_OK = Enum.AssetFetchStatus.Success

-- The premiere's speed (Cinematic.Rate, 11-07: "make the intro animation play a little faster"): the director's times stay the cut's, and
-- its clock runs at Cinematic.rateAt(t) (Rate; x1 over the presenter's shot). Every sound plays exactly as it did before the speed-up
-- (11-07 later, user: "why is the first two intro and voice over in the animation sound so weird", "we had it correct in previous versions",
-- "Yes, fix it"): its own speed (its `pitch`), no pitch shifter, the same routing; the voice at x1 with the director at x1 under it. Only the
-- times move with the picture: each sound starts on its cue, and every fade / duck lasts the real seconds its stretch of the cut takes
-- (Cinematic.realBetween). Doppler reads the cruisers' real speed (their closing speed per cut second x the clock's speed).
local function rateOf(director): number
	local r = director and tonumber(director.Rate)
	return if r and r >= 0.25 and r <= 4 then r else 1
end

-- The director's clock at the cut's time t (Cinematic.rateAt), or its one Rate (an older director).
function IntroAudio:_rateAt(t: number): number
	local f = self.dir and self.dir.rateAt
	if type(f) == "function" then
		local ok, r = pcall(f, t)
		if ok and type(r) == "number" and r >= 0.25 and r <= 4 then return r end
	end
	return self.rate or 1
end

-- Real seconds the cut's stretch a .. b takes (Cinematic.realBetween).
function IntroAudio:_real(a: number, b: number): number
	local f = self.dir and self.dir.realBetween
	if type(f) == "function" then
		local ok, r = pcall(f, a, b)
		if ok and type(r) == "number" then return math.max(0, r) end
	end
	return math.max(0, b - a)/(self.rate or 1)
end

-- The cut's time `real` seconds after the cut's time t (Cinematic.advance).
function IntroAudio:_advance(t: number, real: number): number
	local f = self.dir and self.dir.advance
	if type(f) == "function" then
		local ok, r = pcall(f, t, real)
		if ok and type(r) == "number" then return r end
	end
	return t + real*(self.rate or 1)
end

local function assetString(a: any): string
	if type(a) == "number" then return "rbxassetid://" .. a end
	if type(a) ~= "string" or a == "" then return "" end
	if a:match("^%d+$") then return "rbxassetid://" .. a end
	return a
end

local function sfxGroup(): SoundGroup?
	local g = SoundService:FindFirstChild("RoadsterSfx")
	return if g and g:IsA("SoundGroup") then g else nil
end

-- an effect's level: its own volume x the intro's effects fader (the voice lines skip it)
local function sfxVolume(cfg): number
	return (cfg.volume or 1)*(Config.SfxMaster or 1)
end

local function wire(from: Instance, to: Instance, parent: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = parent
end

local function setProps(inst: Instance, props: {[string]: any}?)
	for k, v in props or {} do
		(inst :: any)[k] = v
	end
end

function IntroAudio.new()
	local self = setmetatable({}, IntroAudio)
	self.token = 0
	self.sounds = {} -- key -> Sound
	self.tweens = {} -- inst -> Tween
	self.log = {}
	self.voices = {}
	self.rate = 1 -- (the director's Rate, from prepare / start)
	self.dir = nil -- (the director, for its clock: rateAt / realBetween / advance)
	self.folder = Instance.new("Folder")
	self.folder.Name = "RoadsterIntroAudio"
	self.folder.Parent = SoundService
	IntroAudio.last = self
	return self
end

-- One shared instance for every director (MenuController builds a new director per intro):
-- replays reuse the generated voices and loaded sounds instead of piling up new copies.
function IntroAudio.get()
	local a = IntroAudio.last
	if a and a.folder and a.folder.Parent then return a end
	return IntroAudio.new()
end

------------------------------------------------------------------------------------------
-- Voices
------------------------------------------------------------------------------------------
-- Subtitle window of a line from the director's CUES: its start and the next subtitle cue.
local function windowOf(cues: {any}, text: string): (number?, number?)
	for i, cue in cues do
		if cue[2] == "subtitle" and cue[3] == text then
			for j = i + 1, #cues do
				if cues[j][2] == "subtitle" then return cue[1], cues[j][1] end
			end
			return cue[1], cue[1] + 2
		end
	end
	return nil, nil
end

function IntroAudio:_voiceChain(v, cfg)
	local folder = Instance.new("Folder")
	folder.Name = cfg.key
	folder.Parent = self.folder
	v.folder = folder
	local chain = Config.Chains[cfg.chain] or {}
	local stages = {}
	for _, fx in {{"eq", "AudioEqualizer"}, {"distortion", "AudioDistortion"}, {"reverb", "AudioReverb"}, {"echo", "AudioEcho"}} do
		if chain[fx[1]] then
			local inst = Instance.new(fx[2])
			setProps(inst, chain[fx[1]])
			table.insert(stages, inst)
		end
	end
	if cfg.gain and cfg.gain ~= 1 then
		local g = Instance.new("AudioFader")
		g.Name = "Gain"
		g.Volume = cfg.gain
		table.insert(stages, g)
	end
	local fader = Instance.new("AudioFader")
	fader.Name = "SfxVolume"
	table.insert(stages, fader)
	v.fader = fader
	local out = Instance.new("AudioDeviceOutput")
	table.insert(stages, out)
	for _, s in stages do s.Parent = folder end
	for i = 1, #stages - 1 do wire(stages[i], stages[i + 1], folder) end
	v.entry = stages[1]
end

-- The pasted recording (an AudioPlayer), or nil.
function IntroAudio:_loadFile(v, cfg): Instance?
	local asset = assetString(cfg.asset)
	if asset == "" then return nil end
	local p = Instance.new("AudioPlayer")
	p.Name = "File"
	p.Asset = asset
	p.Parent = v.folder
	local deadline = os.clock() + 6
	while not p.IsReady and os.clock() < deadline do task.wait(0.1) end
	v.loadLog = (v.loadLog or "") .. string.format("[file %s ready=%s %.2fs] ", asset, tostring(p.IsReady), p.TimeLength)
	if p.IsReady and p.TimeLength > 0 then return p end
	warn("[IntroAudio] voice file " .. asset .. " for " .. cfg.key .. " did not load; using text-to-speech")
	p:Destroy()
	return nil
end

-- One TTS segment, ready to play, or nil.
function IntroAudio:_loadTts(v, cfg, seg, speed: number): Instance?
	local tts = Instance.new("AudioTextToSpeech")
	tts.Name = "Speech"
	tts.Text = seg.say or cfg.text
	tts.VoiceId = seg.voiceId or cfg.voiceId
	tts.Speed = math.clamp(speed, 0.5, 2) -- (its own speed: the director runs at x1 while the line is on)
	tts.Pitch = seg.pitch or 0
	tts.AutoLocalize = true
	tts.Parent = v.folder
	local t0 = os.clock()
	local ok, status = pcall(tts.LoadAsync, tts)
	v.loadLog = (v.loadLog or "") .. string.format("[%q v%s speed %.2f: %s %.2fs in %.2fs] ", tts.Text, tts.VoiceId, tts.Speed, tostring(ok and status or "error"), tts.TimeLength, os.clock() - t0)
	if ok and status == FETCH_OK and tts.TimeLength > 0 then return tts end
	warn("[IntroAudio] text-to-speech failed for " .. cfg.key .. ": " .. tostring(status))
	tts:Destroy()
	return nil
end

local function length(src: Instance): number
	return (src :: any).TimeLength / math.max(0.01, (src :: any).PlaybackSpeed or 1)
end

-- Where each part starts (seconds after the line's cue): one after the other with `gap`, a
-- segment with `at` no earlier than that beat. Returns the starts and the line's length.
function IntroAudio:_layout(v)
	local starts, pos = {}, 0
	for i, part in v.parts do
		local start = pos
		if part.at and v.at and self.beatsCache then
			start = math.max(start, (self.beatsCache[part.at[1]] or 0) + (part.at[2] or 0) - v.at)
		end
		starts[i] = start
		-- (the cut's time it takes: played at its own speed, on the director's clock from where it starts)
		local from = (v.at or 0) + start
		pos = start + (self:_advance(from, length(part.src)) - from) + (v.cfg.gap or 0.1)
	end
	return starts, pos - (v.cfg.gap or 0.1)
end

function IntroAudio:_loadVoice(v, cfg)
	local file = self:_loadFile(v, cfg)
	if file then
		-- at its own speed, no pitch shifter (the director runs at x1 over the presenter's shot)
		file.PlaybackSpeed = 1
		v.parts = {{src = file, volume = cfg.volume or 2}}
		if cfg.envelope then
			-- loudness envelope (RMS per 1/30 s, normalised) so the cinematic can act to it
			local okW, w = pcall(file.GetWaveformAsync, file, NumberRange.new(0, file.TimeLength), math.max(60, math.ceil(file.TimeLength*30)*48))
			if okW and #w > 0 then
				local env, peak = {}, 1e-6
				for i = 1, #w, 48 do
					local e, n = 0, 0
					for j = i, math.min(#w, i + 47) do e += w[j]*w[j]; n += 1 end
					local r = math.sqrt(e/n)
					table.insert(env, r)
					peak = math.max(peak, r)
				end
				for i, r in env do env[i] = r/peak end
				v.envelope = {dt = file.TimeLength/#env, values = env}
			end
		end
	elseif cfg.fileOnly then
		v.parts = {}
	else
		local segs = cfg.segments or {{say = cfg.text, speed = cfg.speed, pitch = cfg.pitch, volume = cfg.volume}}
		v.parts = {}
		for n, seg in segs do
			if n > 1 then task.wait(0.3) end -- one request at a time (the TTS throttle)
			local src = self:_loadTts(v, cfg, seg, seg.speed or 1)
			if not src then
				task.wait(1.2) -- throttled or a hiccup: one more try
				src = self:_loadTts(v, cfg, seg, seg.speed or 1)
			end
			if src then table.insert(v.parts, {src = src, volume = seg.volume or 2, at = seg.at, seg = seg}) end
		end
		-- Longer than its subtitle window (+ slack): regenerate every segment faster once and
		-- keep the first takes where that fails.
		if #v.parts > 0 and v.window then
			local _, total = self:_layout(v)
			local allowed = v.window + (cfg.slack or 0)
			if total > allowed then
				local factor = total/allowed*1.03
				for _, part in v.parts do
					task.wait(0.3)
					local refit = self:_loadTts(v, cfg, part.seg, (part.seg.speed or 1)*factor)
					if refit then
						part.src:Destroy()
						part.src = refit
					end
				end
			end
		end
	end
	for _, part in v.parts do wire(part.src, v.entry, v.folder) end
	v.ready = #v.parts > 0
	v.failed = not v.ready
	v.loading = false
end

-- Is this cue's scene in the intro (Cinematic:sceneOn; no `scene` = always)?
local function sceneOn(director, cfg): boolean
	if not cfg.scene or not director or type(director.sceneOn) ~= "function" then
		return true
	end
	local ok, on = pcall(director.sceneOn, director, cfg.scene)
	return ok and on == true
end

function IntroAudio:_prepareVoices(cues, director)
	local queue = {}
	for i, cfg in Config.Voice do
		if not sceneOn(director, cfg) then
			continue -- a cut scene's line: never generated, never scheduled
		end
		local v = self.voices[i]
		if not v then
			v = {cfg = cfg}
			self.voices[i] = v
			if cfg.at then
				v.at = (self.beatsCache and self.beatsCache[cfg.at[1]] or 0) + (cfg.at[2] or 0)
			else
				v.at, v.until_ = windowOf(cues, cfg.text)
			end
			if not v.at then
				warn("[IntroAudio] no subtitle cue matches voice line " .. cfg.key)
			end
			v.window = v.at and v.until_ and (v.until_ - v.at)
			self:_voiceChain(v, cfg)
			v.loading = true
			table.insert(queue, v)
		end
	end
	if #queue > 0 then
		-- One request at a time: parallel LoadAsync calls trip the TTS throttle (measured:
		-- three at once, two failed; one by one, all succeed in ~0.1 s each).
		task.spawn(function()
			for n, v in queue do
				if n > 1 then task.wait(0.3) end
				self:_loadVoice(v, v.cfg)
			end
		end)
	end
	local deadline = os.clock() + Config.VoiceWait
	while os.clock() < deadline do
		local busy = false
		for _, v in self.voices do
			if v.loading then busy = true end
		end
		if not busy then break end
		task.wait(0.05)
	end
end

function IntroAudio:_syncVolume()
	local g = sfxGroup()
	local vol = g and g.Volume or 1
	for _, v in self.voices do
		if v.fader then v.fader.Volume = vol end
	end
end

------------------------------------------------------------------------------------------
-- Sounds
------------------------------------------------------------------------------------------
function IntroAudio:_anchorPart(director)
	local part = self.anchorPart
	if not part then
		part = Instance.new("Part")
		part.Name = "IntroAudioAnchor"
		part.Size = Vector3.one
		part.Transparency = 1
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.CastShadow = false
		self.anchorPart = part
		self.anchors = {}
		-- stage-local spots (the director's origin frame): the crowd, the light rig, the curtain
		for name, offset in {crowd = Vector3.new(0, 5, 25), stage = Vector3.new(0, 24, 13.5), curtain = Vector3.new(0, 10, 3.2)} do
			local a = Instance.new("Attachment")
			a.Name = name
			a.Position = offset
			a.Parent = part
			self.anchors[name] = a
		end
	end
	if director.folder and part.Parent ~= director.folder then part.Parent = director.folder end
	if director.origin then part.CFrame = director.origin end
end

function IntroAudio:_sound(key: string, cfg, parent: Instance): Sound
	local s = self.sounds[key]
	if not s then
		s = Instance.new("Sound")
		s.Name = "Intro" .. cfg.name
		s.SoundId = cfg.id
		s.Looped = cfg.loop == true
		s.SoundGroup = sfxGroup()
		if cfg.rolloff then
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMinDistance = cfg.rolloff[1]
			s.RollOffMaxDistance = cfg.rolloff[2]
		end
		self.sounds[key] = s
	end
	if s.Parent ~= parent then s.Parent = parent end
	return s
end

function IntroAudio:_tween(inst: Instance, seconds: number, volume: number, after: (() -> ())?)
	local old = self.tweens[inst]
	if old then old:Cancel() end
	if seconds <= 0 then
		(inst :: any).Volume = volume
		self.tweens[inst] = nil
		if after then after() end
		return
	end
	local tw = TweenService:Create(inst, TweenInfo.new(seconds, LINEAR), {Volume = volume})
	self.tweens[inst] = tw
	if after then
		local token = self.token
		tw.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed and self.token == token then after() end
		end)
	end
	tw:Play()
end

local function halt(inst: Instance)
	if inst:IsA("Sound") then
		inst:Stop()
	elseif inst:IsA("AudioPlayer") then
		inst:Stop()
		inst.TimePosition = 0
	elseif inst:IsA("AudioTextToSpeech") then
		inst:Pause()
		inst.TimePosition = 0
	end
end

------------------------------------------------------------------------------------------
-- Schedule
------------------------------------------------------------------------------------------
local function beatTime(beats, at): number
	return (beats[at[1]] or 0) + (at[2] or 0)
end

function IntroAudio:_schedule(director, beats)
	local events = {}
	local function add(t: number, kind: string, data)
		table.insert(events, {t = t, kind = kind, data = data, seq = #events})
	end
	for _, cfg in Config.Sfx do
		if not sceneOn(director, cfg) then
			continue -- a cut scene's sound
		end
		if cfg.pos == "flyCops" then
			-- one per flying cruiser of the last scene, on its root; from its lift-off with `launch`
			for _, cop in director.flyCops or {} do
				local root = cop.model and cop.model.PrimaryPart
				if root and (not cfg.cops or table.find(cfg.cops, cop.i)) then
					local key = cfg.name .. cop.i
					add(beatTime(beats, cfg.at) + (if cfg.launch then cop.delay or 0 else 0), "sfx", {cfg = cfg, key = key, parent = root, cop = cop.i})
					if cfg.stop then
						add(beatTime(beats, cfg.stop), "sfxStop", {cfg = cfg, key = key})
					end
				end
			end
		elseif cfg.pos == "copPass" then
			-- 2D, as each flying cruiser goes past the lens (Cinematic:copPassAt)
			for _, cop in director.flyCops or {} do
				local okP, passAt = pcall(director.copPassAt, director, cop.i)
				if okP and type(passAt) == "number" then
					add(beatTime(beats, cfg.at) + passAt, "sfx", {cfg = cfg, key = cfg.name .. cop.i, parent = self.folder, cop = cop.i})
				end
			end
		elseif cfg.pos == "cops" then
			for _, cop in director.cops or {} do
				local root = cop.model and (cop.model.PrimaryPart or cop.model:FindFirstChildWhichIsA("BasePart", true))
				-- A cruiser with its own siren (Shared/PoliceCar) already sounds: don't double it.
				local own = cop.model and cop.model:FindFirstChild("Siren", true)
				if root and not (own and own:IsA("Sound")) then
					local _, goAt = director:_copPlan(cop.i)
					add(beats.run + goAt + beatTime(beats, cfg.at), "sfx", {cfg = cfg, key = cfg.name .. cop.i, parent = root})
				end
			end
		else
			local parent: Instance = self.folder
			if cfg.pos == "car" then
				parent = director.car and director.car.PrimaryPart or self.folder
			elseif cfg.pos then
				parent = self.anchors[cfg.pos] or self.folder
			end
			add(beatTime(beats, cfg.at), "sfx", {cfg = cfg, key = cfg.name, parent = parent})
			if cfg.stop then
				add(beatTime(beats, cfg.stop), "sfxStop", {cfg = cfg, key = cfg.name})
			end
		end
	end
	for i, v in self.voices do
		if v.at and sceneOn(director, v.cfg) then
			add(v.at, "voice", v)
		end
	end
	local outro = Config.Outro
	if outro and beats.total then
		add(beats.total - outro.BedLead, "outro", outro)
		add(beats.total - outro.VoiceTailLead, "voiceTail", outro)
	end
	table.sort(events, function(a, b)
		if a.t == b.t then return a.seq < b.seq end
		return a.t < b.t
	end)
	return events
end

------------------------------------------------------------------------------------------
-- API
------------------------------------------------------------------------------------------
-- Create every Sound up front so they load while the screen is black (a Sound created and
-- played on its cue starts late: measured loaded=false at Play for most of them).
function IntroAudio:_preloadSounds(director)
	local ok, events = pcall(self._schedule, self, director, director:beats())
	if not ok then return end
	for _, e in events do
		if e.kind == "sfx" then
			self:_sound(e.data.key, e.data.cfg, e.data.parent)
		elseif e.kind == "click" then
			self:_sound(e.data.key, {name = e.data.key, id = e.data.cfg.id}, self.folder)
		end
	end
	-- Positional sounds sit in the director's set, which is outside the DataModel until play():
	-- one silent copy per id in SoundService fetches each asset now (shared asset cache).
	self.preload = self.preload or {}
	for _, s in self.sounds do
		local id = s.SoundId
		if not self.preload[id] then
			local p = Instance.new("Sound")
			p.Name = "Preload"
			p.SoundId = id
			p.Volume = 0
			p.Parent = self.folder
			self.preload[id] = p
		end
	end
end

function IntroAudio:prepare(director)
	self.rate = rateOf(director)
	self.dir = director
	self:_anchorPart(director)
	self.beatsCache = director:beats()
	self:_preloadSounds(director)
	self:_prepareVoices(director.Cues or {}, director)
	-- the sounds load in parallel with the voices; give stragglers a moment more
	local deadline = os.clock() + 1.5
	while os.clock() < deadline do
		local pending = false
		for _, s in self.preload or {} do
			if not s.IsLoaded then pending = true break end
		end
		if not pending then break end
		task.wait(0.05)
	end
	if not self.volumeConn then
		local g = sfxGroup()
		if g then
			self.volumeConn = g:GetPropertyChangedSignal("Volume"):Connect(function() self:_syncVolume() end)
		end
	end
	self:_syncVolume()
end

-- Loudness 0..1 of a voice (by key) at `t` seconds into it, from its pre-sampled envelope.
function IntroAudio:envelope(name: string, t: number): number?
	for _, v in self.voices do
		local e = v.cfg.key == name and v.envelope
		if e then
			local x = t/e.dt + 1
			local i = math.clamp(math.floor(x), 1, #e.values)
			local j = math.min(i + 1, #e.values)
			local f = math.clamp(x - math.floor(x), 0, 1)
			return e.values[i] + (e.values[j] - e.values[i])*f
		end
	end
	return nil
end

-- Length (s) of a voice (by key) or a sound (by name), once loaded; nil if unknown.
function IntroAudio:lengthOf(name: string): number?
	for _, v in self.voices do
		if v.cfg.key == name and v.ready then
			local _, total = self:_layout(v)
			return total
		end
	end
	local s = self.sounds[name]
	if s and s.IsLoaded then return s.TimeLength/math.max(0.01, s.PlaybackSpeed) end
	return nil
end

-- The shared instance answers only the director that started it last.
function IntroAudio:_foreign(director): boolean
	return director ~= nil and self.owner ~= nil and director ~= self.owner
end

function IntroAudio:start(director)
	self.owner = director
	self.rate = rateOf(director)
	self.dir = director
	self:_halt()
	self.token += 1
	self.log = {}
	self.fading = false
	self:_anchorPart(director)
	self:_syncVolume()
	self.beats = director:beats()
	self.events = self:_schedule(director, self.beats)
	self.nextEvent = 1
	self.playingKeys = {}
	self.pitchBase = {}
	self.dop, self.dopT, self.dopEye = {}, nil, nil
	-- music (car radio / menu music) ducks under the intro
	local music = SoundService:FindFirstChild("RoadsterMusic")
	if music and not music:FindFirstChild("IntroDuck") then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.Name = "IntroDuck"
		eq.LowGain, eq.MidGain, eq.HighGain = Config.MusicDuck, Config.MusicDuck, Config.MusicDuck
		eq.Priority = 100
		eq.Parent = music
		self.duck = eq
	end
end

function IntroAudio:_note(name: string, cue: number, t: number, extra: string?)
	table.insert(self.log, {name = name, cue = math.floor(cue*100 + 0.5)/100, at = math.floor(t*100 + 0.5)/100, extra = extra})
end

function IntroAudio:_fire(e, t: number, director)
	local kind, d = e.kind, e.data
	if kind == "sfx" then
		local cfg = d.cfg
		local s = self:_sound(d.key, cfg, d.parent)
		-- per-cruiser copies differ a little in pitch and phase (no comb filtering)
		local n = (d.cop or 1) - 1
		local pitch = (cfg.pitch or 1)*(1 + n*(cfg.pitchStep or 0))
		self.pitchBase[d.key] = pitch
		s.PlaybackSpeed = pitch
		s.TimePosition = (cfg.timePos or 0) + n*(cfg.timeStep or 0)
		local target = sfxVolume(cfg)*((self.voicePlaying and cfg.duck) or 1) -- starts ducked under a voice
		s.Volume = if cfg.fadeIn then 0 else target
		s:Play()
		if cfg.fadeIn then self:_tween(s, self:_real(t, t + cfg.fadeIn), target) end
		self.playingKeys[d.key] = cfg
		self:_note(cfg.name .. (d.key ~= cfg.name and (" " .. d.key:sub(#cfg.name + 1)) or ""), e.t, t, if s.IsLoaded then nil else "NOT LOADED at Play")
	elseif kind == "sfxStop" then
		local s = self.sounds[d.key]
		if s and s.IsPlaying then
			local token = self.token
			self:_tween(s, self:_real(t, t + (d.cfg.fadeOut or 0)), 0, function()
				if self.token == token then s:Stop() end
			end)
		end
		self.playingKeys[d.key] = nil
	elseif kind == "click" then
		local cfg = d.cfg
		local s = self:_sound(d.key, {name = d.key, id = cfg.id}, self.folder)
		s.TimePosition = cfg.timePos or 0
		s.Volume = sfxVolume(cfg)
		s:Play()
		self:_note(d.key, e.t, t)
	elseif kind == "voice" then
		local v = d
		if not v.ready then
			if v.loading and t - e.t < Config.VoiceLate then
				return false -- still generating: try again next frame
			end
			self:_note(v.cfg.key, e.t, t, v.failed and "FAILED (subtitle only)" or "NOT READY (skipped)")
			return true
		end
		-- the parts (TTS segments or the one pasted file) on their layout, from now
		local starts, total = self:_layout(v)
		for i, part in v.parts do
			self:_insert({t = t + starts[i], kind = "voicePart", data = {v = v, part = part, i = i}})
		end
		self:_note(v.cfg.key, e.t, t, string.format("%d part(s) len=%.2f window=%.2f", #v.parts, total, v.window or 0))
		self.voicePlaying = v
		-- the crowd / hum loops step back while someone speaks
		for key, cfg in self.playingKeys do
			local s = self.sounds[key]
			if cfg.duck and s then self:_tween(s, self:_real(t, t + 0.25), sfxVolume(cfg)*cfg.duck) end
		end
		self:_insert({t = t + total, kind = "voiceEnd", data = v})
	elseif kind == "voicePart" then
		local src = d.part.src
		src.TimePosition = 0
		src.Volume = d.part.volume
		src:Play()
		self:_note(d.v.cfg.key .. "." .. d.i, e.t, t, string.format("%s %.2fs %q", src.ClassName, length(src), if src:IsA("AudioTextToSpeech") then (src :: any).Text else "file"))
	elseif kind == "outro" then
		-- every sound still playing glides out with the picture
		local token = self.token
		for key, s in self.sounds do
			local cfg = self.playingKeys[key]
			if cfg and cfg.ownEnd then
				continue -- it ends on its own cue (the kettle with the rage)
			end
			if s.IsPlaying then
				self:_tween(s, self:_real(t, t + d.BedFade), 0, function()
					if self.token == token then s:Stop() end
				end)
			end
			self.playingKeys[key] = nil
		end
	elseif kind == "voiceTail" then
		-- the presenter's reverb / echo tails die with the picture too
		local seconds = self:_real(t, t + d.VoiceTailLead)
		for _, v in self.voices do
			if v.fader then
				local old = self.tweens[v.fader]
				if old then old:Cancel() end
				local tw = TweenService:Create(v.fader, TweenInfo.new(seconds, LINEAR), {Volume = 0})
				self.tweens[v.fader] = tw
				tw:Play()
			end
		end
	elseif kind == "voiceEnd" then
		for key, cfg in self.playingKeys do
			local s = self.sounds[key]
			if cfg.duck and s then self:_tween(s, self:_real(t, t + 0.5), sfxVolume(cfg)) end
		end
		if self.voicePlaying == d then self.voicePlaying = nil end
	end
	return true
end

function IntroAudio:_insert(e)
	local events = self.events
	local i = self.nextEvent
	while i <= #events and events[i].t <= e.t do i += 1 end
	table.insert(events, i, e)
end

function IntroAudio:update(director, t: number)
	if self:_foreign(director) then return end
	if self.fading or not self.events or director.finishing then return end
	while self.nextEvent <= #self.events do
		local e = self.events[self.nextEvent]
		if e.t > t then break end
		if self:_fire(e, t, director) == false then break end
		self.nextEvent += 1
	end
	-- engine loop: high revs in the wheelspin, then pitch by speed
	local eng = self.sounds.Engine
	if eng and eng.IsPlaying and director.path then
		local ec = Config.Engine
		local tau = t - self.beats.run
		local pitch = ec.burnPitch
		if tau >= self.beats.burn then
			local _, v = director:_carAt(tau)
			local u = math.clamp(v/math.max(1, director.vmax or 1), 0, 1)
			pitch = ec.minPitch + (ec.maxPitch - ec.minPitch)*u
		end
		eng.PlaybackSpeed = pitch
	end
	self:_doppler(t)
end

-- Doppler for `doppler` sounds on moving parts (the fly-out's sirens, engines, jets): pitch x
-- c / (c - closing speed) from the real distance change to the lens, low-passed so a frame hitch
-- never makes the pitch jump (Config.Doppler: SoundSpeed studs/s, Min / Max factor).
function IntroAudio:_doppler(t: number)
	local cam = workspace.CurrentCamera
	local lastT = self.dopT
	self.dopT = t
	if not cam or not self.dop then
		return
	end
	local D = Config.Doppler or {}
	local c = D.SoundSpeed or 1100
	local eye = cam.CFrame.Position
	local dt = if lastT then t - lastT else 0
	-- a camera cut is not motion: start the closing speeds afresh (no pitch blip at the cut)
	if self.dopEye and (eye - self.dopEye).Magnitude > 8 then
		table.clear(self.dop)
	end
	self.dopEye = eye
	for key, cfg in self.playingKeys do
		if cfg.doppler then
			local s = self.sounds[key]
			local p = s and s.Parent
			if s and p and p:IsA("BasePart") then
				local d = (p.Position - eye).Magnitude
				local st = self.dop[key]
				local closing = 0
				if st and dt > 1e-3 then
					closing = st.c + ((st.d - d)/dt - st.c)*math.min(1, dt*12)
				end
				self.dop[key] = {d = d, c = closing}
				-- (closing is per second of the cut's time: x the clock's speed there for real seconds)
				local rate = self:_rateAt(t)
				local k = math.clamp(c/(c - math.clamp(closing*rate, -c*0.5, c*0.5)), D.Min or 0.8, D.Max or 1.25)
				s.PlaybackSpeed = (self.pitchBase[key] or cfg.pitch or 1)*k
			end
		end
	end
end

-- Every sound / voice still playing fades to silence, then stops.
function IntroAudio:fadeOut(seconds: number?, director)
	if self:_foreign(director) then return end
	seconds = seconds or Config.SkipFade
	self.fading = true
	local token = self.token
	local function fade(inst: Instance)
		self:_tween(inst, seconds :: number, 0, function()
			if self.token == token then halt(inst) end
		end)
	end
	for _, s in self.sounds do
		if s.IsPlaying then fade(s) end
	end
	for _, v in self.voices do
		for _, part in v.parts or {} do
			if part.src.IsPlaying then fade(part.src) end
		end
	end
end

function IntroAudio:_halt()
	for inst, tw in self.tweens do tw:Cancel() end
	table.clear(self.tweens)
	for _, s in self.sounds do halt(s) end
	for _, v in self.voices do
		for _, part in v.parts or {} do halt(part.src) end
	end
	self.voicePlaying = nil
end

function IntroAudio:_releaseDuck()
	local duck = self.duck
	if not duck then return end
	self.duck = nil
	local seconds = Config.Outro and Config.Outro.DuckRelease or 0
	if seconds <= 0 then duck:Destroy() return end
	local tw = TweenService:Create(duck, TweenInfo.new(seconds, Enum.EasingStyle.Sine), {LowGain = 0, MidGain = 0, HighGain = 0})
	tw.Completed:Connect(function() duck:Destroy() end)
	tw:Play()
end

function IntroAudio:stop(reason: string?, director)
	if self:_foreign(director) then return end
	self:_releaseDuck()
	if reason == "cancel" then
		-- the set is leaving the workspace (tweens on its sounds would stall): stop now; the
		-- caller's fade already covers the screen
		self.token += 1
		self.fading = true
		self:_halt()
		return
	end
	if self.fading and reason == "skipped" then return end -- the skip fade finishes on its own
	local anyPlaying = false
	for _, s in self.sounds do
		if s.IsPlaying then anyPlaying = true end
	end
	if not anyPlaying and not self.voicePlaying then
		self.fading = true
		return
	end
	self:fadeOut(if reason == "cancel" then 0.15 else Config.EndFade)
end

function IntroAudio:destroy(director)
	if self:_foreign(director) then return end
	self.token += 1
	self:_halt()
	if self.volumeConn then self.volumeConn:Disconnect() end
	if self.duck then self.duck:Destroy() end
	self.folder:Destroy()
	if self.anchorPart then self.anchorPart:Destroy() end
	for _, s in self.sounds do s:Destroy() end
	if IntroAudio.last == self then IntroAudio.last = nil end
end

return IntroAudio
