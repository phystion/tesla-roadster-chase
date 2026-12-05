-- The premiere's sound at its faster rate (11-07, user: "make the intro animation play a little faster"), by code: the REAL Shared/IntroAudio and
-- IntroAudioConfig from disk (the patched copies in port_live\intro_rate\, made by tools\intro_rate.py; opts.pre = the main game's before) on a fake
-- director (Cinematic's beats, Rate from the patched Cinematic) and fake sounds, stepped through the whole premiere on its own clock. Checks every
-- sound's speed, which ones keep their pitch, the voice's chain and length, the fades' real seconds. Edit mode, any Studio, nothing in the place
-- touched (the sounds are tables). Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/intro_audio_check.lua", true))()()
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/port_live/intro_rate/"

local function noop() end

return function(opts)
	opts = opts or {}
	local dir = BASE .. (if opts.pre then "pre/" else "")
	local function src(name)
		return (string.gsub(HS:GetAsync(dir .. name .. ".lua", true), "\r", ""))
	end
	local fails, oks, notes = {}, 0, {}
	local current = ""
	local function ok(cond, label, detail)
		if cond then
			oks += 1
		else
			table.insert(fails, current .. ": " .. label .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
		end
	end
	local function near(a, b, e)
		return type(a) == "number" and math.abs(a - b) <= (e or 0.002)
	end

	-- the director's rate: what the patched Cinematic says
	local cineText = src("Cinematic")
	local RATE = tonumber(string.match(cineText, "\nCinematic%.Rate = ([%d%.]+)")) or 1

	-- fake instances: tables with the properties and calls IntroAudio uses
	local all = {}
	local plays = {}
	local clock = 0
	local Inst = {}
	Inst.__index = Inst
	local function new(class: string)
		local o = setmetatable({ ClassName = class, Name = class, _kids = {}, Volume = 1, PlaybackSpeed = 1, TimePosition = 0, IsPlaying = false,
			IsLoaded = true, TimeLength = 4 }, Inst)
		if class == "AudioPlayer" then
			o.IsReady, o.TimeLength = true, 3.32 -- the user's recording "intro1", 3.32 s
		end
		table.insert(all, o)
		return o
	end
	function Inst:IsA(c)
		if c == self.ClassName or c == "Instance" then
			return true
		end
		return c == "BasePart" and self.ClassName == "Part"
	end
	function Inst:Play()
		self.IsPlaying = true
		table.insert(plays, { inst = self, at = clock, speed = self.PlaybackSpeed })
	end
	function Inst:Stop()
		self.IsPlaying = false
	end
	function Inst:Pause()
		self.IsPlaying = false
	end
	function Inst:Destroy()
		self._gone = true
	end
	function Inst:FindFirstChild(name)
		for _, k in self._kids do
			if k.Name == name then
				return k
			end
		end
		return nil
	end
	function Inst:GetPropertyChangedSignal()
		return { Connect = function() return { Disconnect = noop } end }
	end
	function Inst:GetWaveformAsync()
		error("fake: no waveform")
	end
	function Inst:LoadAsync()
		self.TimeLength = 2 / math.max(0.1, self.Speed or 1)
		return Enum.AssetFetchStatus.Success
	end
	local mt = getmetatable(new("Folder"))
	mt.__newindex = function(t, k, v)
		if k == "Parent" then
			local old = rawget(t, "_parent")
			if old then
				local i = table.find(old._kids, t)
				if i then
					table.remove(old._kids, i)
				end
			end
			rawset(t, "_parent", v)
			if v and v._kids then
				table.insert(v._kids, t)
			end
			return
		end
		rawset(t, k, v)
	end
	local oldIndex = mt.__index
	mt.__index = function(t, k)
		if k == "Parent" then
			return rawget(t, "_parent")
		end
		return oldIndex[k]
	end
	local soundService = new("Folder")
	local sfx = new("SoundGroup")
	sfx.Name = "RoadsterSfx"
	sfx.Parent = soundService
	local tweens = {}
	local TweenService = {
		Create = function(_, inst, info, props)
			local tw = { Completed = { Connect = function() return { Disconnect = noop } end } }
			function tw:Play()
				table.insert(tweens, { name = inst.Name, time = info.Time, props = props, at = clock })
				for k, v in props do
					inst[k] = v
				end
			end
			function tw:Cancel() end
			return tw
		end,
	}
	local fakeGame = {
		GetService = function(_, n)
			if n == "SoundService" then
				return soundService
			elseif n == "TweenService" then
				return TweenService
			end
			error("check: no service " .. n)
		end,
	}
	local env = setmetatable({
		game = fakeGame,
		Instance = { new = new },
		workspace = { CurrentCamera = { CFrame = CFrame.new(0, 5, 40) } },
		warn = function(...)
			table.insert(notes, "warn: " .. table.concat(table.pack(tostring((...))), " "))
		end,
	}, { __index = getfenv(0) })
	local function load(name, extra)
		local chunk = assert(loadstring(src(name), "=" .. name))
		local e = setmetatable(extra or {}, { __index = env })
		setfenv(chunk, e)
		return chunk()
	end
	local Config = load("IntroAudioConfig")
	local IntroAudio = load("IntroAudio", {
		script = { Parent = { WaitForChild = function() return "CFG" end } },
		require = function(m)
			if m == "CFG" then
				return Config
			end
			error("check: no module " .. tostring(m))
		end,
	})

	-- the director: Cinematic's beats (LINE_AT 3.45, LATER 0.15), its cues, two flying cruisers
	local function cop(i)
		local root = new("Part")
		root.Position = Vector3.new(-40 + i * 10, 20, 0)
		return { i = i, delay = 0.2 * i, model = { PrimaryPart = root, FindFirstChild = function() return nil end } }
	end
	local director = {
		Rate = if opts.pre then nil else RATE,
		Cues = { { 3.45, "subtitle", "Ladies and gentlemen... the all-new Roadster!", "Presenter" }, { 6.45, "subtitle", nil } },
		folder = new("Folder"),
		origin = CFrame.new(),
		flyCops = { cop(1), cop(2) },
		cops = {},
		path = nil,
	}
	function director:beats()
		return { start = 0, line1 = 3.45, cheer = 5.85, cheerEnd = 8.8, curtain = 7.05, curtainTime = 1.8, snap = 8.15, recoil = 9.15, shock = 9.95,
			rage = 10.2, rageEnd = 12.11, cops = 9.95, copsEnd = 13.75, run = 12.15, burn = 0.55, launch = 12.7, swing = 14.15, total = 13.75 }
	end
	function director:sceneOn(name)
		return name ~= "Shock" and name ~= "Getaway"
	end
	function director:copPassAt(i)
		return 1 + 0.4 * i
	end
	function director:_copPlan()
		return nil, 0
	end

	local audio = IntroAudio.new()
	audio:prepare(director)
	audio:start(director)
	local dt = 1 / 60 -- of the cut's time
	local t = 0
	local dopLow, dopHigh, dopSeen = math.huge, -math.huge, 0
	while t <= 13.75 do
		clock = t
		-- the cruisers fly past the lens (doppler from their real distance change)
		for _, c in director.flyCops do
			-- 190 studs/s across the lens at (0, 5, 40), 12 studs off it, from the cut to the cops
			c.model.PrimaryPart.Position = Vector3.new(-300 + 190 * math.max(0, t - 9.95 - 0.2 * c.i), 17, 52 + c.i * 4)
		end
		audio:update(director, t)
		for key, cfg in audio.playingKeys or {} do
			local s, base = audio.sounds[key], audio.pitchBase[key]
			if cfg.doppler and s and base then
				local k = s.PlaybackSpeed / base
				dopLow, dopHigh, dopSeen = math.min(dopLow, k), math.max(dopHigh, k), dopSeen + 1
			end
		end
		t += dt
	end

	local rate = if opts.pre then 1 else RATE
	table.insert(notes, string.format("Cinematic.Rate %.2f (the director's: %s)", RATE, tostring(director.Rate)))
	-- every effect: its speed = its pitch (+ a cruiser's pitchStep) x the rate
	current = "the effects' speed"
	do
		local byName = {}
		for _, cfg in Config.Sfx do
			byName[cfg.name] = cfg
		end
		local checked, wrong = 0, {}
		for _, p in plays do
			local inst = p.inst
			if inst.ClassName == "Sound" then
				local name = string.gsub(inst.Name, "^Intro", "")
				local cfg = byName[name]
				if cfg and not cfg.doppler then
					checked += 1
					local n = 0
					local want = (cfg.pitch or 1) * (1 + n * (cfg.pitchStep or 0)) * rate
					if cfg.pos == "copPass" then
						want = nil -- (per cruiser: checked by its base below)
					end
					if want and not near(p.speed, want) then
						table.insert(wrong, name .. " " .. string.format("%.3f", p.speed) .. " want " .. string.format("%.3f", want))
					end
				end
			end
		end
		ok(checked >= 12, "the effects played", checked)
		ok(#wrong == 0, "each at its pitch x the rate", wrong[1])
		local bases = 0
		for key, base in audio.pitchBase do
			bases += 1
		end
		local copOk = true
		for key, base in audio.pitchBase do
			local cfgName = string.match(key, "^(%a+)")
			local cfg = byName[cfgName]
			local n = tonumber(string.match(key, "(%d+)$"))
			if cfg and n then
				copOk = copOk and near(base, (cfg.pitch or 1) * (1 + (n - 1) * (cfg.pitchStep or 0)) * rate)
			end
		end
		ok(bases > 0 and copOk, "the cruisers' copies: their base pitch x the rate", bases)
	end
	current = "doppler"
	do
		local D = Config.Doppler
		ok(dopSeen > 0 and dopLow >= D.Min - 1e-6 and dopHigh <= D.Max + 1e-6, "the doppler factor stays in its range, on top of the rate's speed",
			string.format("%d frames, %.3f .. %.3f", dopSeen, dopLow, dopHigh))
		ok(dopHigh > 1.02 and dopLow < 0.98, "and it sweeps as they pass", string.format("%.3f .. %.3f", dopLow, dopHigh))
		table.insert(notes, string.format("doppler over the pass: x%.3f .. x%.3f", dopLow, dopHigh))
	end
	current = "kept pitch"
	do
		local keep, others = {}, {}
		for _, o in all do
			if o.ClassName == "Sound" then
				local k = o:FindFirstChild("KeepPitch")
				if k then
					keep[string.gsub(o.Name, "^Intro", "")] = k.Octave
				else
					table.insert(others, o.Name)
				end
			end
		end
		if opts.pre then
			ok(next(keep) == nil, "none before")
		else
			local want = { Horn = true, Murmur = true, Cheer = true, Gasp = true, GaspLayer = true }
			local exact = true
			for name in want do
				exact = exact and near(keep[name], 1 / rate)
			end
			for name in keep do
				exact = exact and want[name] == true
			end
			ok(exact, "the fanfare and the crowd keep their pitch (Octave 1 / rate), nothing else", HS:JSONEncode(keep))
		end
	end
	current = "the voice"
	do
		local file, shifter = nil, nil
		for _, o in all do
			if o.ClassName == "AudioPlayer" then
				file = o
			elseif o.ClassName == "AudioPitchShifter" then
				shifter = o
			end
		end
		ok(file ~= nil and near(file.PlaybackSpeed, rate), "the recording at the rate", file and file.PlaybackSpeed)
		if not opts.pre then
			ok(shifter ~= nil and shifter.Name == "KeepPitch" and near(shifter.Pitch, 1 / rate), "through a pitch shifter at 1 / rate", shifter and shifter.Pitch)
			local fromFile, toChain = false, false
			for _, w in all do
				if w.ClassName == "Wire" then
					fromFile = fromFile or (w.SourceInstance == file and w.TargetInstance == shifter)
					toChain = toChain or (w.SourceInstance == shifter and w.TargetInstance ~= nil and w.TargetInstance ~= file)
				end
			end
			ok(fromFile and toChain, "wired file -> shifter -> the Hall chain")
		end
		local len = audio:lengthOf("Presenter1")
		ok(near(len, 3.32, 0.005), "its length in the cut's time: the recording's 3.32 s (its words on their beats)", len)
		local started = nil
		for _, e in audio.log do
			if e.name == "Presenter1.1" then
				started = e.at
			end
		end
		ok(near(started, 3.45, 1 / 60 + 0.006), "it starts on its cue, 3.45 s of the cut (the first step past it; the log rounds to 0.01)", started)
		table.insert(notes, string.format("the line: %.2f s of the cut, %.2f real s", len or -1, (len or 0) / rate))
	end
	current = "fades"
	do
		local function tw(name)
			for _, x in tweens do
				if x.name == name then
					return x.time
				end
			end
			return nil
		end
		ok(near(tw("IntroMurmur"), 1.8 / rate), "the crowd's fade in: 1.8 s of the cut", tw("IntroMurmur"))
		local outro = nil
		for _, x in tweens do
			if x.at >= 13.75 - Config.Outro.BedLead - 0.02 and x.props.Volume == 0 and string.sub(x.name, 1, 5) == "Intro" then
				outro = x.time
				break
			end
		end
		ok(near(outro, Config.Outro.BedFade / rate), "the ending's fade: BedFade of the cut", outro)
		ok(near(tw("SfxVolume"), Config.Outro.VoiceTailLead / rate), "the voice's tail with the picture", tw("SfxVolume"))
	end
	return { passed = oks, failed = #fails, fails = fails, notes = notes, rate = RATE }
end
