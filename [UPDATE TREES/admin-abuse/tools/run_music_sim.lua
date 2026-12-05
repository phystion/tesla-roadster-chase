-- The run's music by code: the REAL Shared/AdminAbuse/RunMusic and Config from disk on fake Sounds, SoundGroups, a fake SoundService and workspace.Cars,
-- a fake clock (1/60 s frames). Says when the music plays and how loud, which radios go quiet and that every one gets its own group back. Nothing is
-- heard, nothing goes in the place. Edit mode, no test. Run with execute_luau:
--   local HS = game:GetService("HttpService")
--   return loadstring(HS:GetAsync("http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/tools/run_music_sim.lua", true))()()
local HS = game:GetService("HttpService")
local BASE = "http://127.0.0.1:58761/%5BUPDATE%20TREES/admin-abuse/src/ReplicatedStorage/Shared/AdminAbuse/"

local function source(name)
	return (string.gsub(HS:GetAsync(BASE .. name .. ".luau", true), "\r", ""))
end

---------------------------------------------------------------------------------------------
-- Fakes
---------------------------------------------------------------------------------------------
local function newSignal()
	local s = { fns = {} }
	function s:Connect(fn)
		local c = { on = true }
		s.fns[c] = fn
		function c:Disconnect()
			s.fns[c] = nil
		end
		return c
	end
	function s:fire(...)
		for _, fn in s.fns do
			fn(...)
		end
	end
	return s
end

local Methods = {}
local Meta = {}
Meta.__index = function(t, k)
	local m = Methods[k]
	if m then
		return m
	end
	if k == "DescendantAdded" then
		local sigs = rawget(t, "_sigs")
		sigs.added = sigs.added or newSignal()
		return sigs.added
	end
	return rawget(t, "_props")[k]
end
Meta.__newindex = function(t, k, v)
	local props = rawget(t, "_props")
	if k == "Parent" then
		local old = props.Parent
		if old then
			local kids = rawget(old, "_kids")
			for i, c in kids do
				if c == t then
					table.remove(kids, i)
					break
				end
			end
		end
		props.Parent = v
		if v then
			table.insert(rawget(v, "_kids"), t)
			-- as Roblox: DescendantAdded on every ancestor, for the object and each of its own descendants
			local list = { t }
			for _, d in t:GetDescendants() do
				table.insert(list, d)
			end
			local a = v
			while a do
				local sig = rawget(a, "_sigs").added
				if sig then
					for _, d in list do
						sig:fire(d)
					end
				end
				a = rawget(a, "_props").Parent
			end
		end
	else
		props[k] = v
	end
end
local function obj(class, name, parent, props)
	local o = setmetatable({ _class = class, _kids = {}, _sigs = {}, _attrs = {}, _props = { Name = name or class, Volume = 1, IsPlaying = false, IsPaused = false, TimePosition = 0 }, _plays = 0, _resumes = 0 }, Meta)
	for k, v in props or {} do
		o[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end
function Methods:IsA(c)
	return rawget(self, "_class") == c
end
function Methods:FindFirstChild(n)
	for _, c in rawget(self, "_kids") do
		if c.Name == n then
			return c
		end
	end
	return nil
end
function Methods:WaitForChild(n)
	return self:FindFirstChild(n) or error("fake: nothing named " .. n)
end
function Methods:GetDescendants()
	local out = {}
	local function walk(o)
		for _, c in rawget(o, "_kids") do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function Methods:GetAttribute(k)
	return rawget(self, "_attrs")[k]
end
function Methods:SetAttribute(k, v)
	rawget(self, "_attrs")[k] = v
end
function Methods:Play()
	self.IsPlaying, self.IsPaused, self.TimePosition = true, false, 0
	rawset(self, "_plays", rawget(self, "_plays") + 1)
end
function Methods:Pause()
	self.IsPlaying, self.IsPaused = false, true
end
function Methods:Resume()
	self.IsPlaying, self.IsPaused = true, false
	rawset(self, "_resumes", rawget(self, "_resumes") + 1)
end
function Methods:Stop()
	self.IsPlaying, self.IsPaused, self.TimePosition = false, false, 0
end
function Methods:Destroy()
	self.Parent = nil
	rawset(self, "_gone", true)
end

---------------------------------------------------------------------------------------------
return function()
	local fails, oks = {}, 0
	local current = ""
	local function ok(cond, label, detail)
		if cond then
			oks += 1
		else
			table.insert(fails, current .. ": " .. label .. (if detail ~= nil then " (" .. tostring(detail) .. ")" else ""))
		end
	end
	local function near(a, b)
		return type(a) == "number" and math.abs(a - b) < 0.02
	end

	local Config = loadstring(source("Config"), "=Config")()
	local runMusicSrc = source("RunMusic")
	local M = Config.Run.Music

	current = "the numbers"
	ok(M and Config.CineSounds[M.sound] ~= nil, "Music.sound is a film sound", M and M.sound)
	ok(M and M.fadeIn > 0 and M.fadeOut > 0 and M.radio >= 0 and M.radio <= 1 and M.volume > 0 and M.volume <= 1, "fades, radio level and volume make sense")

	-- a fresh world and a fresh module each time
	local function world()
		local W: any = { deferred = {} }
		W.SoundService = obj("SoundService", "SoundService")
		W.music = obj("SoundGroup", "RoadsterMusic", W.SoundService, { Volume = 1 })
		W.radio = obj("SoundGroup", "RoadsterRadio", W.SoundService, { Volume = 0.5 })
		W.sfx = obj("SoundGroup", "RoadsterSfx", W.SoundService, { Volume = 1 })
		W.workspace = obj("Workspace", "Workspace")
		W.Cars = obj("Folder", "Cars", W.workspace)
		-- the in-car radio copy (RadioController), a click, a car with its radio and engine
		W.copy = obj("Sound", "Music", W.SoundService, { SoundGroup = W.radio, IsPlaying = true })
		W.copy:SetAttribute("Radio", true)
		W.click = obj("Sound", "Click", W.SoundService, { SoundGroup = W.sfx })
		W.carA = obj("Model", "Roadster_1", W.Cars)
		W.carRadio = obj("Sound", "Music", W.carA, { SoundGroup = W.radio, IsPlaying = true })
		W.engine = obj("Sound", "Engine", W.carA, { SoundGroup = W.sfx, IsPlaying = true })
		local RS = obj("ReplicatedStorage", "ReplicatedStorage")
		local Shared = obj("Folder", "Shared", RS)
		local AA = obj("Folder", "AdminAbuse", Shared)
		obj("ModuleScript", "Config", AA)
		local services = { SoundService = W.SoundService, ReplicatedStorage = RS }
		local env = setmetatable({
			game = { GetService = function(_, n)
				return services[n] or error("fake: no service " .. n)
			end },
			workspace = W.workspace,
			Instance = { new = function(c)
				return obj(c)
			end },
			task = { defer = function(f, ...)
				table.insert(W.deferred, { f, table.pack(...) })
			end },
			require = function(m)
				return if m.Name == "Config" then Config else error("fake: no module " .. tostring(m.Name))
			end,
		}, { __index = getfenv() })
		local chunk = loadstring(runMusicSrc, "=RunMusic")
		setfenv(chunk, env)
		W.RM = chunk()
		function W.flush()
			local q = W.deferred
			W.deferred = {}
			for _, d in q do
				d[1](table.unpack(d[2], 1, d[2].n))
			end
		end
		function W.run(seconds)
			for _ = 1, math.floor(seconds * 60 + 0.5) do
				W.flush()
				W.RM.step(1 / 60)
			end
		end
		function W.song()
			return W.SoundService:FindFirstChild("AdminRunMusic")
		end
		function W.ducks()
			local n = 0
			for _, c in W.radio:GetDescendants() do
				if c.Name == "RunMusicDuck" then
					n += 1
				end
			end
			return n
		end
		return W
	end

	current = "the run starts"
	local W = world()
	W.RM.start()
	local song = W.song()
	ok(song ~= nil and song.SoundGroup == W.music, "the music in the game's music group (MUSIC and SOUND)")
	ok(song and song.SoundId == Config.CineSounds[M.sound].id and song.Looped == true and song.IsPlaying, "the film's score, looping, playing")
	ok(song and song.Volume == 0, "from silent")
	local duck = W.radio:FindFirstChild("RunMusicDuck")
	ok(duck ~= nil and W.copy.SoundGroup == duck and W.carRadio.SoundGroup == duck, "both radios under the run's group in RoadsterRadio")
	ok(W.click.SoundGroup == W.sfx and W.engine.SoundGroup == W.sfx, "nothing else touched")
	W.run(M.fadeIn / 2)
	ok(near(song.Volume, M.volume * 0.25) and near(duck.Volume, M.radio + (1 - M.radio) * 0.25), "half way in: music a quarter, radios a quarter down", string.format("%.3f / %.3f", song.Volume, duck.Volume))
	W.run(M.fadeIn / 2 + 0.05)
	ok(near(song.Volume, M.volume) and near(duck.Volume, M.radio), "in: the music at its volume, the radios at Music.radio", string.format("%.3f / %.3f", song.Volume, duck.Volume))

	current = "during the run"
	local carB = obj("Model", "Roadster_2")
	local radioB = obj("Sound", "Music", carB, { SoundGroup = W.radio, IsPlaying = true }) -- (SettingsController routes it as it arrives)
	carB.Parent = W.Cars
	local ui = obj("Sound", "Hover", nil, { SoundGroup = W.sfx })
	ui.Parent = W.SoundService
	W.run(0.1)
	ok(radioB.SoundGroup == duck, "a car that comes along: its radio goes quiet too")
	ok(ui.SoundGroup == W.sfx, "a new sound that isn't a radio: left alone")
	W.carA:Destroy() -- a car leaves while its radio is quiet
	W.run(1)
	ok(song.IsPlaying and near(song.Volume, M.volume), "still on")

	current = "caught"
	W.RM.stop()
	ok(W.RM.state().listening == false, "stops listening for new radios")
	W.run(M.fadeOut / 2)
	ok(near(song.Volume, M.volume * 0.25) and song.IsPlaying, "half way out", string.format("%.3f", song.Volume))
	local late = obj("Sound", "Music", nil, { SoundGroup = W.radio })
	late.Parent = W.SoundService
	W.run(M.fadeOut / 2 + 0.05)
	ok(song.IsPaused and not song.IsPlaying and song.Volume == 0, "out: paused, silent", song.Volume)
	ok(W.copy.SoundGroup == W.radio and radioB.SoundGroup == W.radio, "every radio back in RoadsterRadio")
	ok(late.SoundGroup == W.radio, "a radio that came during the fade-out: never touched")
	ok(duck.Parent == W.radio and duck.Volume == 1 and W.RM.state().quieted == 0, "the run's group left at full volume, nothing in it")
	local ok2 = pcall(W.run, 1)
	ok(ok2 and W.RM.state().finished, "the car that left didn't break anything, quiet afterwards")

	current = "back in the run (garage and out)"
	W.RM.start()
	W.run(M.fadeIn + 0.05)
	ok(rawget(song, "_resumes") == 1 and rawget(song, "_plays") == 1, "carries on where it was (resumed, not from the top)")
	ok(W.ducks() == 1 and W.copy.SoundGroup == duck and radioB.SoundGroup == duck, "the same group again, the radios quiet again", W.ducks())
	ok(W.SoundService:FindFirstChild("AdminRunMusic") == song, "one music sound")

	current = "stopped as it fades in"
	local W2 = world()
	W2.RM.start()
	W2.run(M.fadeIn / 3)
	local lv = W2.RM.state().level
	W2.RM.stop()
	W2.run(lv * M.fadeOut + 0.05)
	ok(W2.RM.state().level == 0 and W2.song().IsPaused and W2.copy.SoundGroup == W2.radio, "fades from where it was and gives the radios back", lv)

	current = "another fade nested a radio meanwhile (a film's WorldQuiet)"
	local W3 = world()
	W3.RM.start()
	W3.run(M.fadeIn + 0.05)
	local d3 = W3.radio:FindFirstChild("RunMusicDuck")
	local wq = obj("SoundGroup", "WorldQuiet", d3)
	W3.copy.SoundGroup = wq -- (WorldQuiet keeps "its own group" = the run's group, and gives it back to that later)
	W3.RM.stop()
	W3.run(M.fadeOut + 0.05)
	ok(W3.copy.SoundGroup == wq and wq.Parent == d3 and d3.Parent == W3.radio, "left in the chain: the run's group still there for WorldQuiet to give it back to")
	ok(d3.Volume == 1, "at full volume")

	current = "no film sound row"
	local W4 = world()
	local keep = M.sound
	M.sound = "nothing here"
	local ok4 = pcall(W4.RM.start)
	ok(ok4 and W4.song() == nil and W4.copy.SoundGroup == W4.radio, "no music, radios untouched, no error")
	M.sound = keep

	return { passed = oks, failed = #fails, fails = fails }
end
