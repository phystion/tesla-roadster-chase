--!strict
-- RadioService: every ride car has a radio. The driver turns it on, flips
-- stations, skips songs and queues the song they want next ("add music"). The
-- song is a Sound in the car's Radio part, played by the server so everyone near
-- the car hears the same thing; each client scales its own volume (Music setting).
-- Car attributes RadioOn / RadioStation / RadioSong / RadioNext drive the UI.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)

local Services = script.Parent
local CarService = require(Services.CarService)

local RadioService = {}

type Radio = {
	car: Model,
	sound: Sound,
	station: number,
	index: number,
	queue: { { station: number, song: number } },
	conn: RBXScriptConnection?,
}

local radios: { [Model]: Radio } = {}
local listeners: { (Model, Player?, string) -> () } = {}

-- fn(car, player, what) — what: "station" | "skip" | "request" | "off"
function RadioService:OnChanged(fn: (Model, Player?, string) -> ())
	table.insert(listeners, fn)
end

local function emit(car: Model, player: Player?, what: string)
	for _, fn in listeners do
		task.spawn(fn, car, player, what)
	end
end

local function songAt(station: number, index: number)
	local st = Config.Radio[station]
	return st and st.songs[index]
end

local function paintScreen(r: Radio)
	local car = r.car
	local radioPart = car:FindFirstChild("Radio", true)
	local screen = radioPart and radioPart:FindFirstChild("RadioScreen")
	local on = car:GetAttribute("RadioOn") == true
	if screen then
		local st = screen:FindFirstChild("Station", true) :: TextLabel?
		local sg = screen:FindFirstChild("Song", true) :: TextLabel?
		if st then
			st.Text = if on then (Config.Radio[r.station] :: any).name else "RADIO OFF"
		end
		if sg then
			sg.Text = if on then (car:GetAttribute("RadioSong") or "") else "tap to play"
		end
	end
end

local function play(r: Radio)
	local song = songAt(r.station, r.index)
	if not song then
		return
	end
	r.sound:Stop()
	r.sound.SoundId = "rbxassetid://" .. song.id
	r.sound.TimePosition = 0
	r.sound:Play()
	r.car:SetAttribute("RadioOn", true)
	r.car:SetAttribute("RadioStation", r.station)
	r.car:SetAttribute("RadioSong", song.name)
	local nxt = r.queue[1]
	local nextSong = if nxt then songAt(nxt.station, nxt.song) else songAt(r.station, r.index % #Config.Radio[r.station].songs + 1)
	r.car:SetAttribute("RadioNext", nextSong and nextSong.name or nil)
	paintScreen(r)
end

local function advance(r: Radio)
	local nxt = table.remove(r.queue, 1)
	if nxt then
		r.station = nxt.station
		r.index = nxt.song
	else
		r.index = r.index % #Config.Radio[r.station].songs + 1
	end
	play(r)
end

function RadioService:Attach(car: Model)
	if radios[car] then
		return
	end
	local radioPart = car:FindFirstChild("Radio", true)
	local holder: Instance = radioPart or car.PrimaryPart :: BasePart
	local sound = holder:FindFirstChild("Music") :: Sound?
	if not sound then
		local s = Instance.new("Sound")
		s.Name = "Music"
		s.Parent = holder
		sound = s
	end
	assert(sound)
	sound.Looped = false
	sound.Volume = Config.RadioVolume
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 12
	sound.RollOffMaxDistance = 90
	local r: Radio = { car = car, sound = sound, station = 1, index = 1, queue = {}, conn = nil }
	r.conn = sound.Ended:Connect(function()
		if radios[car] and car:GetAttribute("RadioOn") then
			advance(r)
		end
	end)
	radios[car] = r
	car:SetAttribute("RadioOn", false)
	paintScreen(r)
	car.Destroying:Connect(function()
		self:Detach(car)
	end)
end

function RadioService:Detach(car: Model)
	local r = radios[car]
	if not r then
		return
	end
	radios[car] = nil
	if r.conn then
		r.conn:Disconnect()
	end
	r.sound:Stop()
end

function RadioService:SetStation(car: Model, station: number, player: Player?)
	local r = radios[car]
	if not r then
		return
	end
	if station == 0 then
		r.sound:Stop()
		car:SetAttribute("RadioOn", false)
		car:SetAttribute("RadioSong", nil)
		paintScreen(r)
		emit(car, player, "off")
		return
	end
	if not Config.Radio[station] then
		return
	end
	r.station = station
	r.index = math.random(1, #Config.Radio[station].songs)
	table.clear(r.queue)
	play(r)
	emit(car, player, "station")
end

-- Who may touch this car's radio: its driver, or the artist when an AI friend drives.
local function controllableCar(player: Player): Model?
	local car = CarService:CarOfPlayer(player)
	if not car or not radios[car] then
		return nil
	end
	local role = CarService:RoleOf(player)
	if role == "Driver" then
		return car
	end
	if role == "Artist" and car:GetAttribute("DriverUserId") == -1 then
		return car
	end
	return nil
end

local function tellCrew(car: Model, text: string)
	for _, attr in { "DriverUserId", "ArtistUserId" } do
		local id = car:GetAttribute(attr)
		local p = if type(id) == "number" and id > 0 then Players:GetPlayerByUserId(id) else nil
		if p then
			Net.fire(p, "Notify", "Music", text)
		end
	end
end

function RadioService:Init()
	Net.on("RadioStation", function(player, station)
		local car = controllableCar(player)
		if not car then
			return
		end
		station = math.floor(station)
		if station < 0 or station > #Config.Radio then
			return
		end
		self:SetStation(car, station, player)
		if station > 0 then
			tellCrew(car, ("%s turned on %s"):format(player.DisplayName, Config.Radio[station].name))
		end
	end)
	Net.on("RadioSkip", function(player)
		local car = controllableCar(player)
		local r = car and radios[car]
		if not car or not r or car:GetAttribute("RadioOn") ~= true then
			return
		end
		advance(r)
		emit(car, player, "skip")
	end)
	Net.on("RadioRequest", function(player, station, song)
		local car = controllableCar(player)
		local r = car and radios[car]
		if not car or not r then
			return
		end
		station, song = math.floor(station), math.floor(song)
		local s = songAt(station, song)
		if not s or #r.queue >= 5 then
			return
		end
		table.insert(r.queue, { station = station, song = song })
		if car:GetAttribute("RadioOn") ~= true then
			advance(r)
		else
			car:SetAttribute("RadioNext", (songAt(r.queue[1].station, r.queue[1].song) :: any).name)
		end
		tellCrew(car, ("%s added %s"):format(player.DisplayName, s.name))
		emit(car, player, "request")
	end)
end

function RadioService:Start() end

return RadioService
