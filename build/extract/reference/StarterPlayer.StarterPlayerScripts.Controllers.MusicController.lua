--!strict
-- MusicController: what you hear. In the lobby a quiet station plays just for
-- you; in a car the radio (a server-played Sound in the car) is scaled by your
-- Music setting; the show gets its own party track. UI clicks follow the SFX
-- setting.

local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local Store = require(script.Parent.Parent.UI.Store)

local MusicController = {}

local lobbySound: Sound
local showSound: Sound
local order: { number } = {}
local index = 0

local function setting(name: string, default: number): number
	local profile = Store.get("profile")
	local v = profile and profile.settings and profile.settings[name]
	return if type(v) == "number" then v else default
end

local function shuffle(n: number): { number }
	local list = {}
	for i = 1, n do
		list[i] = i
	end
	for i = n, 2, -1 do
		local j = math.random(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

local function nextLobbySong()
	local station = Config.Radio[Config.LobbyStation]
	if not station then
		return
	end
	index += 1
	if index > #order then
		order = shuffle(#station.songs)
		index = 1
	end
	lobbySound.SoundId = "rbxassetid://" .. station.songs[order[index]].id
	lobbySound.TimePosition = 0
	lobbySound:Play()
end

function MusicController:Init()
	lobbySound = Instance.new("Sound")
	lobbySound.Name = "LobbyMusic"
	lobbySound.Volume = 0
	lobbySound.Parent = SoundService
	showSound = Instance.new("Sound")
	showSound.Name = "ShowMusic"
	showSound.Looped = true
	showSound.Volume = 0
	showSound.SoundId = "rbxassetid://" .. Config.Radio[2].songs[1].id
	showSound.Parent = SoundService
end

function MusicController:Start()
	lobbySound.Ended:Connect(nextLobbySong)
	nextLobbySong()
	RunService.Heartbeat:Connect(function(dt)
		local music = setting("Music", 0.6)
		local phase = Store.get("phase")
		local inCar = Store.get("car") ~= nil
		local wantLobby = if (phase == "title" or phase == "lobby" or phase == "loading") and not inCar then Config.LobbyMusicVolume * music * 1.6 else 0
		local wantShow = if phase == "show" then 0.35 * music else 0
		lobbySound.Volume += (wantLobby - lobbySound.Volume) * math.clamp(dt * 1.5, 0, 1)
		showSound.Volume += (wantShow - showSound.Volume) * math.clamp(dt * 1.5, 0, 1)
		if wantShow > 0 and not showSound.IsPlaying then
			showSound:Play()
		elseif wantShow == 0 and showSound.Volume < 0.01 and showSound.IsPlaying then
			showSound:Stop()
		end
		if wantLobby == 0 and lobbySound.Volume < 0.01 and lobbySound.IsPlaying then
			lobbySound:Pause()
		elseif wantLobby > 0 and not lobbySound.IsPlaying then
			lobbySound:Resume()
		end
		-- every car radio follows your Music volume (a local-only change)
		for _, car in CollectionService:GetTagged("GlamCar") do
			local radio = car:FindFirstChild("Radio", true)
			local s = radio and radio:FindFirstChild("Music") :: Sound?
			if s then
				s.Volume = Config.RadioVolume * music * 1.4
			end
		end
		local click = SoundService:FindFirstChild("UIClick") :: Sound?
		if click then
			click.Volume = 0.35 * setting("Sfx", 0.8) / 0.8
		end
	end)
end

return MusicController
