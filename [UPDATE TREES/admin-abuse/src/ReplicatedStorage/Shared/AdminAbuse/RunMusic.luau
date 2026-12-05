--!strict
-- RunMusic: the film's music under the run (user, 2026-11-05: "play that audio using in the animation in game until the player gets caught"). Client only.
-- While this player's run is on (AdminAbuseController: the bar is up) the film's score (Config.Run.Music.sound, a Config.CineSounds row) loops through
-- the game's music group (RoadsterMusic: the MUSIC and SOUND sliders), fading in, and the car radios (RoadsterRadio) go quiet under it. It fades out
-- and the radios come back when the run ends for this player (caught, the last mark, STOP) or they leave the world (menu, garage); back in the run it
-- carries on where it was.
-- The radios: no Sound's volume is written (RadioController writes its copy's every 0.15 s) and SettingsController keeps the volumes it gives its groups:
-- each radio Sound moves into a "RunMusicDuck" group nested in RoadsterRadio (nested groups multiply), only that group fades, then each Sound goes back.
--   RunMusic.start()   RunMusic.stop()   RunMusic.step(dt) (every frame)   RunMusic.state() (tests)

local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AdminAbuse"):WaitForChild("Config"))

local RunMusic = {}

local DUCK = "RunMusicDuck"

local music: Sound? = nil
local level = 0 -- 0 = silent (the radios as ever) .. 1 = the music full (the radios at Music.radio)
local goal = 0
local duck: SoundGroup? = nil
local own: { [Sound]: SoundGroup } = {} -- each quieted radio -> the group it was in
local conns: { RBXScriptConnection } = {}

local function radioGroup(): SoundGroup?
	local g = SoundService:FindFirstChild("RoadsterRadio")
	return if g and g:IsA("SoundGroup") then g else nil
end

local function gains(): (number, number)
	local m = Config.Run.Music
	local quiet = 1 - level
	-- squared, an even-sounding fade (as WorldQuiet)
	return m.volume * level * level, m.radio + (1 - m.radio) * quiet * quiet
end

local function apply()
	local musicGain, radioGain = gains()
	if music then
		music.Volume = musicGain
	end
	if duck then
		duck.Volume = radioGain
	end
end

-- A radio Sound (in RoadsterRadio) into the nested group.
local function take(d: Instance)
	if goal <= 0 or not d:IsA("Sound") then
		return
	end
	local s = d :: Sound
	local radio = radioGroup()
	if not radio or own[s] or s.SoundGroup ~= radio then
		return
	end
	if not duck or duck.Parent ~= radio then
		local g = Instance.new("SoundGroup")
		g.Name = DUCK
		g.Parent = radio
		duck = g
		apply()
	end
	own[s] = radio
	s.SoundGroup = duck
end

-- Every radio back in its own group. The nested group stays, at full volume: a film's WorldQuiet may have nested a radio under it meanwhile
-- and gives it back to it later, so taking it away would leave that radio in a group that's gone.
local function giveBack()
	for s, g in own do
		pcall(function()
			if s.SoundGroup == duck then
				s.SoundGroup = g
			end
		end)
	end
	table.clear(own)
	if duck then
		duck.Volume = 1
	end
end

local finished = true
local function finish()
	if music and music.IsPlaying then
		music:Pause() -- (keeps its place for the next time the run's on)
	end
	giveBack()
	finished = true
end

function RunMusic.start()
	local m = Config.Run.Music
	local row = m and Config.CineSounds[m.sound]
	if not row then
		return
	end
	goal = 1
	finished = false
	if not music then
		local s = Instance.new("Sound")
		s.Name = "AdminRunMusic"
		s.SoundId = row.id
		s.Looped = true
		s.Volume = 0
		-- the music group, set before it's parented so SettingsController leaves it there
		local g = SoundService:FindFirstChild("RoadsterMusic")
		if g and g:IsA("SoundGroup") then
			s.SoundGroup = g
		end
		s.Parent = SoundService
		music = s
	end
	local s = music :: Sound
	if s.IsPaused then
		s:Resume()
	elseif not s.IsPlaying then
		s:Play()
	end
	if #conns == 0 then
		-- the radios: the in-car copy in SoundService, every car's own in workspace.Cars; now and each that appears (deferred: SettingsController
		-- puts a new Sound in its group first)
		local function added(d: Instance)
			if d:IsA("Sound") then
				task.defer(take, d)
			end
		end
		local roots: { Instance } = { SoundService }
		local cars = workspace:FindFirstChild("Cars")
		if cars then
			table.insert(roots, cars)
		end
		for _, root in roots do
			table.insert(conns, root.DescendantAdded:Connect(added))
			for _, d in root:GetDescendants() do
				take(d)
			end
		end
	end
end

function RunMusic.stop()
	goal = 0
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
end

function RunMusic.step(dt: number)
	if level == goal then
		if goal <= 0 and not finished then
			finish()
		end
		return
	end
	local m = Config.Run.Music
	local time = if goal > level then m.fadeIn else m.fadeOut
	local k = if time > 0 then dt / time else 1
	level = if goal > level then math.min(goal, level + k) else math.max(goal, level - k)
	apply()
	if level <= 0 and goal <= 0 then
		finish()
	end
end

function RunMusic.state(): { [string]: any }
	local n = 0
	for _ in own do
		n += 1
	end
	return {
		level = level, goal = goal, playing = music ~= nil and music.IsPlaying, volume = if music then music.Volume else 0,
		radio = if duck then duck.Volume else 1, quieted = n, listening = #conns > 0, finished = finished,
	}
end

return RunMusic
