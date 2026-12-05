-- The film's sound as data, for tools\film_loudness.py (11-06, user: "For the cinematic make it volume leveled a lot better. It starts out REALLY loud"):
-- the REAL CineAudio, CineShots and Config (this folder's src) run start to end on a fake clock with fake Sounds, nothing audible, edit mode. Every
-- frame (60 a second, kept 30 a second) each playing sound's volume, speed, place in its file and EQ; posted as JSON to a local save server.
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/film_timeline.lua", true))()({ post = "http://127.0.0.1:58799/timeline.json" })
-- The engine is the STOCK car's (CarFeelConfig: 1853832702 at 6000 rpm, Volume 0.8); the far siren the game's (Config.Sounds.Siren 9112871822).
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/ReplicatedStorage/Shared/AdminAbuse/"

local function source(name)
	return (string.gsub(HS:GetAsync(BASE .. name .. ".luau", true), "\r", ""))
end

return function(opts)
	opts = opts or {}
	local clock = 0
	local errors = {}
	local sounds = {}
	local sched = {} -- { at, co }
	local Meta = {}
	Meta.__index = function(_, k)
		return rawget(Meta, k)
	end
	Meta.__newindex = function(t, k, v)
		rawset(t, k, v)
		if k == "Parent" and rawget(t, "ClassName") == "EqualizerSoundEffect" and type(v) == "table" then
			rawset(v, "eq", t)
		end
	end
	function Meta:Play()
		self.IsPlaying = true
	end
	function Meta:Stop()
		self.IsPlaying = false
		self.TimePosition = if self.PlaybackRegionsEnabled and self.PlaybackRegion then self.PlaybackRegion.Min else 0
	end
	function Meta:Destroy() end
	local function fakeInstance(class)
		local o = setmetatable({ ClassName = class, Name = class }, Meta)
		if class == "Sound" then
			rawset(o, "Volume", 0.5)
			rawset(o, "PlaybackSpeed", 1)
			rawset(o, "TimePosition", 0)
			rawset(o, "IsPlaying", false)
			table.insert(sounds, o)
		elseif class == "EqualizerSoundEffect" then
			rawset(o, "LowGain", 0)
			rawset(o, "MidGain", 0)
			rawset(o, "HighGain", 0)
		end
		return o
	end
	local function resume(co, ...)
		local ok, err = coroutine.resume(co, ...)
		if not ok then
			table.insert(errors, tostring(err))
		end
	end
	local fakeTask = {
		spawn = function(f, ...)
			resume(coroutine.create(f), ...)
		end,
		delay = function(d, f)
			table.insert(sched, { at = clock + (d or 0), co = coroutine.create(f) })
		end,
		wait = function(d)
			table.insert(sched, { at = clock + (d or 0), co = coroutine.running() })
			return coroutine.yield()
		end,
	}
	local function env(extra)
		local e = {
			Instance = { new = fakeInstance },
			task = fakeTask,
			os = { clock = function()
				return clock
			end, time = os.time, date = os.date },
			warn = function(...)
				table.insert(errors, "warn: " .. tostring((...)))
			end,
		}
		for k, v in extra do
			e[k] = v
		end
		return setmetatable(e, { __index = getfenv(0) })
	end
	local function loadPure(name)
		local chunk = assert(loadstring(source(name), name))
		setfenv(chunk, env({}))
		return chunk()
	end
	local Config = loadPure("Config")
	local Shots = loadPure("CineShots")
	local gameFake = { GetService = function(_, n)
		if n == "ReplicatedStorage" then
			return { WaitForChild = function()
				return { WaitForChild = function()
					return { WaitForChild = function() return {} end }
				end }
			end }
		elseif n == "SoundService" then
			return fakeInstance("SoundService")
		elseif n == "ContentProvider" then
			return { PreloadAsync = function() end }
		end
		return game:GetService(n)
	end }
	local chunk = assert(loadstring(source("CineAudio"), "CineAudio"))
	local order = {
		Config,
		Shots,
		{ Engines = { Stock = { on = { { "rbxassetid://1853832702", 6000 } }, Volume = 0.8 } } },
		{ Sounds = { Siren = "rbxassetid://9112871822" } },
	}
	local i = 0
	setfenv(chunk, env({
		game = gameFake,
		require = function()
			i += 1
			return order[i]
		end,
	}))
	local Audio = chunk()
	local a = Audio.new({ Engine = "Stock" })
	a:prepare()
	local index = {}
	local list = {}
	for k, s in sounds do
		index[s] = k
		local region = if s.PlaybackRegionsEnabled and s.LoopRegion then { s.LoopRegion.Min, s.LoopRegion.Max } else nil
		table.insert(list, { name = string.gsub(s.Name, "^Cine_", ""), id = tonumber(string.match(tostring(s.SoundId), "%d+")) or 0, looped = s.Looped == true, region = region })
	end
	local frames = {}
	local dt = 1 / 60
	local t = 0
	local n = 0
	local ok, err = pcall(function()
		while t < Shots.Length do
			local shot = Shots.shotAt(t)
			a:update(t, shot, dt)
			-- what was waiting (a one-shot's fade after its `dur`)
			table.sort(sched, function(x, y)
				return x.at < y.at
			end)
			while sched[1] and sched[1].at <= clock do
				local job = table.remove(sched, 1)
				resume(job.co)
			end
			n += 1
			if n % 2 == 0 then
				local row = {}
				for _, s in sounds do
					if s.IsPlaying and s.Volume > 0.0005 then
						local eq = rawget(s, "eq")
						table.insert(row, {
							index[s], math.floor(s.Volume * 10000 + 0.5) / 10000, math.floor(s.PlaybackSpeed * 1000 + 0.5) / 1000,
							math.floor(s.TimePosition * 1000 + 0.5) / 1000,
							if eq then eq.LowGain else 0, if eq then eq.MidGain else 0, if eq then eq.HighGain else 0,
						})
					end
				end
				table.insert(frames, { math.floor(t * 1000 + 0.5) / 1000, row })
			end
			-- the files play on
			for _, s in sounds do
				if s.IsPlaying then
					s.TimePosition += dt * s.PlaybackSpeed
					if s.PlaybackRegionsEnabled and s.LoopRegion and s.Looped then
						local lo, hi = s.LoopRegion.Min, s.LoopRegion.Max
						if s.TimePosition > hi then
							s.TimePosition = lo + (s.TimePosition - hi) % (hi - lo)
						end
					end
				end
			end
			t += dt
			clock += dt
		end
	end)
	if not ok then
		table.insert(errors, "update: " .. tostring(err))
	end
	local shots = {}
	for _, s in Shots.List do
		table.insert(shots, { s.id, s.t, s.len or s.length or 0, s.kind or "" })
	end
	local voices = {}
	for k, v in Config.Voices do
		table.insert(voices, { k, v.key, v.text or "", v.volume or 1, v.length or 0, v.from or 0, v.pitch or 1 })
	end
	-- posted in parts (a post is at most 1 MB): <post>timeline_head.json, then timeline_frames_<k>.json, 300 frames each
	local parts = math.ceil(#frames / 300)
	local head = { length = Shots.Length, fps = 30, sounds = list, shots = shots, voices = voices, voiceAt = Shots.Voices, errors = errors, parts = parts }
	local bytes = 0
	if opts.post then
		local body = HS:JSONEncode(head)
		bytes += #body
		HS:PostAsync(opts.post .. "timeline_head.json", body, Enum.HttpContentType.ApplicationJson)
		for k = 1, parts do
			local chunk = table.move(frames, (k - 1) * 300 + 1, math.min(#frames, k * 300), 1, {})
			local b = HS:JSONEncode(chunk)
			bytes += #b
			HS:PostAsync(opts.post .. "timeline_frames_" .. k .. ".json", b, Enum.HttpContentType.ApplicationJson)
		end
	end
	return { bytes = bytes, parts = parts, sounds = #list, frames = #frames, errors = errors }
end
