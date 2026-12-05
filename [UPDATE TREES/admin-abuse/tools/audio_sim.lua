-- The film's sound, by code: the REAL CineAudio, CineShots and Config run start to end on a fake clock with fake Sounds, nothing audible. Says what fires when,
-- at what level, and catches a cue with no sound row, a loop that never plays, a shot with a mix naming no loop. Edit mode, no test. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/audio_sim.lua", true))()()
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/ReplicatedStorage/Shared/AdminAbuse/"

local function source(name)
	return (string.gsub(HS:GetAsync(BASE .. name .. ".luau", true), "\r", ""))
end

return function()
	local clock = 0
	local fired = {}
	local plays = {}
	local maxVol = {}
	local speeds = {}
	local errors = {}
	local Meta = {}
	Meta.__index = function(t, k)
		local m = rawget(Meta, k)
		if m then
			return m
		end
		return nil
	end
	Meta.__newindex = function(t, k, v)
		rawset(t, k, v)
	end
	function Meta:Play()
		self.IsPlaying = true
		plays[self.Name] = (plays[self.Name] or 0) + 1
		table.insert(fired, { t = clock, name = self.Name, vol = self.Volume, speed = self.PlaybackSpeed, from = self.TimePosition })
	end
	function Meta:Stop()
		self.IsPlaying = false
	end
	function Meta:Destroy() end
	local function fakeInstance(class)
		return setmetatable({ ClassName = class, Volume = 1, PlaybackSpeed = 1, TimePosition = 0, IsPlaying = false }, Meta)
	end
	local function env(extra)
		local e = {
			Instance = { new = fakeInstance },
			task = {
				spawn = function(f, ...)
					local co = coroutine.create(f)
					local ok, err = coroutine.resume(co, ...)
					if not ok then
						table.insert(errors, tostring(err))
					end
				end,
				delay = function() end,
				wait = function() return coroutine.yield() end,
			},
			os = { clock = function() return clock end, time = os.time, date = os.date },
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
	local Clips = loadPure("CineClips")
	local gameFake = { GetService = function(_, n)
		if n == "ReplicatedStorage" then
			return { WaitForChild = function()
				return { WaitForChild = function(_, m)
					if m == "AdminAbuse" then
						return { WaitForChild = function(_, x) return { __module = x } end }
					end
					return { __module = m }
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
	setfenv(chunk, env({
		game = gameFake,
		require = function(m)
			if m.__module == "Config" and m ~= nil then
				return nil
			end
			return nil
		end,
	}))
	-- its requires, in the order the file asks: AdminAbuse Config, CineShots, CarFeelConfig, the game's Config
	local order = {
		Config,
		Shots,
		{ Engines = { Stock = { on = { { "rbxassetid://1", 6000 } }, Volume = 0.8 } } },
		{ Sounds = { Siren = "rbxassetid://9112871822" } },
	}
	local i = 0
	getfenv(chunk).require = function()
		i += 1
		return order[i]
	end
	local Audio = chunk()
	local a = Audio.new({ Engine = "Stock" })
	a:prepare()
	-- every clip a shot names, every mix and pitch name, every cue name
	local problems = {}
	local loops = { engine = true, engineIn = true, siren = true, yelp = true, sirenFar = true, jet = true, heart = true, score = true, air = true, road = true, wind = true, fire = true, idle = true, scene = true, heli = true, weightless = true }
	for _, shot in Shots.List do
		for who, clip in shot.rigs or {} do
			if not Clips[clip] then
				table.insert(problems, shot.id .. ": no clip " .. tostring(clip))
			end
		end
		for name in shot.mix or {} do
			if not loops[name] then
				table.insert(problems, shot.id .. ": mix names " .. name)
			end
		end
		for name in shot.pitch or {} do
			if not loops[name] then
				table.insert(problems, shot.id .. ": pitch names " .. name)
			end
		end
	end
	for _, c in Shots.Cues do
		if not Config.CineSounds[c[2]] then
			table.insert(problems, "cue with no sound row: " .. tostring(c[2]))
		end
	end
	if math.abs(Config.Cine.Length - Shots.Length) > 0.01 then
		table.insert(problems, "Config.Cine.Length " .. Config.Cine.Length .. " isn't " .. Shots.Length)
	end
	-- the film, 60 frames a second
	local dt = 1 / 60
	local t = 0
	local ok, err = pcall(function()
		while t < Shots.Length do
			local shot = Shots.shotAt(t)
			a:update(t, shot, dt)
			for name, s in a.sounds do
				if s.IsPlaying then
					maxVol[name] = math.max(maxVol[name] or 0, s.Volume)
				end
				speeds[name] = speeds[name] or { s.PlaybackSpeed, s.PlaybackSpeed }
				speeds[name][1] = math.min(speeds[name][1], s.PlaybackSpeed)
				speeds[name][2] = math.max(speeds[name][2], s.PlaybackSpeed)
			end
			t += dt
			clock += dt
		end
	end)
	if not ok then
		table.insert(problems, "update: " .. tostring(err))
	end
	local neverPlayed = {}
	for name in Config.CineSounds do
		if not plays["Cine_" .. name] then
			table.insert(neverPlayed, name)
		end
	end
	table.sort(neverPlayed)
	-- the cue sheet: only the one-shots
	local sheet = {}
	for _, f in fired do
		local name = string.gsub(f.name, "Cine_", "")
		if not loops[name] then
			table.insert(sheet, string.format("%.2f %s v%.2f", f.t, name, f.vol))
		end
	end
	local lv = {}
	for _, name in { "engine", "engineIn", "siren", "yelp", "sirenFar", "jet", "heart", "score", "air", "road", "wind", "fire", "idle", "scene", "heli", "weightless" } do
		local s = speeds[name]
		table.insert(lv, string.format("%s max v%.2f, speed %.2f-%.2f", name, maxVol[name] or 0, s and s[1] or 0, s and s[2] or 0))
	end
	return {
		problems = problems, errors = errors, neverPlayed = neverPlayed, loops = lv, sheet = table.concat(sheet, " | "),
		steps = #Shots.Steps, length = Shots.Length,
	}
end
