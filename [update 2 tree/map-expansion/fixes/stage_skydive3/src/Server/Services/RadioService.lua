--!strict
-- RadioService: every player's Roadster has a radio (ported from the user's driving
-- game). The owner flips stations, skips songs and turns it off; the song is a Sound
-- in the car's chassis, played by the server so players nearby hear the same track,
-- and each client scales its own volume. Car attributes RadioOn / RadioStation /
-- RadioSong / RadioNext drive the UI. The last station is remembered in settings; a new car's
-- radio is always off until its driver turns it on. Clients play it centred (2D) for the
-- people inside the car (RadioController); outside it stays positional from the chassis.
-- Song order (2026-10-25, user: "randomize the order afterwards in the genre and other genre ...
-- just randomize the songs once, and then after they stay in that order until the person like
-- leaves and comes back"): each player gets every station's songs shuffled once per visit, kept
-- across their cars (a rejoin shuffles again). A station with keepFirst (Late Night) keeps its
-- first song first, so power on always starts on Game Over Restart (user: "the song that should
-- play the first time someone turns on the radio is game over restart"). r.index and memory[] are
-- positions in that order: < / >, >> and the end of a song step through it, and after the last
-- song it starts over. A radio turned on with a controller's radio key (D-pad up) moves on to the
-- next station instead (2026-10-27, user: "make it for controller/console too if they turn on the
-- radio when its done with the playlist of night time it moves to the next genre. thats just for
-- console and just when they press the keybind for the radio"), and that key turning it back on
-- plays the song after the one heard last, not Game Over Restart again (user: "turning off and on
-- radio using button on console should play a different song"); the first time in a visit it still
-- starts on Game Over Restart.
-- Never silent (2026-10-25, user: "never stop the radio songs all together"): the next song starts
-- a frame after Ended (started inside it, it stayed silent: the radio died after every song that
-- played to its end), and a song that still isn't loaded LOAD_WAIT s after it started (a failed or
-- removed asset) or is loaded but not playing is skipped (checked once a second).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local DataService = require(script.Parent.DataService)

local RadioService = {}

type Radio = {
	car: Model,
	sound: Sound,
	station: number,
	index: number, -- position in the owner's order for this station
	memory: { [number]: number }, -- the position each station was on (station -> position)
	orders: { [number]: { number } }, -- the owner's song order per station (station -> song indices)
	startedAt: number, -- os.clock() of the last play()
	quietAt: number?, -- the watchdog first saw it stuck (nil = playing fine)
	conn: RBXScriptConnection?,
	nextGenre: boolean?, -- turned on with a controller's radio key: a station's last song leads to the next station
}

local radios: { [Model]: Radio } = {}
local LOAD_WAIT = 12
local rng = Random.new()
-- every player's orders (UserId -> station -> song indices), made the first time a station plays
local orders: { [number]: { [number]: { number } } } = {}
-- A radio that was ON when its car went away (respawn, garage, new car): the next car of that
-- player carries on with the same station, song and position (user: "unless it was already on").
-- Turning the radio off forgets it; turning it on from off always starts on Late Night.
local LATE_NIGHT = 2
local carryOn: { [number]: { station: number, index: number, at: number, nextGenre: boolean? } } = {}
-- the song each player heard last this visit, in any of their cars (UserId -> station + position):
-- a controller's radio key turning the radio back on plays the one after it
local heard: { [number]: { station: number, index: number } } = {}

local function ordersOf(owner: any): { [number]: { number } }
	if type(owner) ~= "number" then
		return {} -- a car with no player: its own orders
	end
	local o = orders[owner]
	if not o then
		o = {}
		orders[owner] = o
	end
	return o
end

-- A station's songs shuffled (Fisher-Yates); keepFirst leaves song 1 in front.
local function shuffled(station: number): { number }
	local st = Config.Radio[station]
	local n = #st.songs
	local order = table.create(n)
	for i = 1, n do
		order[i] = i
	end
	local from = if st.keepFirst then 2 else 1
	for i = n, from + 1, -1 do
		local j = rng:NextInteger(from, i)
		order[i], order[j] = order[j], order[i]
	end
	return order
end

-- The song at position pos of this radio's order for the station.
local function songAt(r: Radio, station: number, pos: number)
	local st = Config.Radio[station]
	if not st then
		return nil
	end
	local order = r.orders[station]
	if not order or #order ~= #st.songs then
		order = shuffled(station)
		r.orders[station] = order
	end
	return st.songs[order[pos]]
end

local function play(r: Radio)
	local song = songAt(r, r.station, r.index)
	if not song then
		return
	end
	r.sound:Stop()
	r.sound.SoundId = "rbxassetid://" .. song.id
	r.sound.Volume = Config.RadioVolume * (song.volume or 1) -- per-song level (synced: a server Sound)
	r.sound.TimePosition = 0
	r.sound:Play()
	r.startedAt, r.quietAt = os.clock(), nil
	r.memory[r.station] = r.index
	local owner = r.car:GetAttribute("Owner")
	if type(owner) == "number" then
		heard[owner] = { station = r.station, index = r.index }
	end
	r.car:SetAttribute("RadioOn", true)
	r.car:SetAttribute("RadioStation", r.station)
	r.car:SetAttribute("RadioSong", song.name)
	local nextSong = songAt(r, r.station, r.index % #Config.Radio[r.station].songs + 1)
	r.car:SetAttribute("RadioNext", nextSong and nextSong.name or nil)
end

-- The end of a song (or a skip): the next song in the order, after the last one the first again;
-- a controller radio key's radio goes to the next station there (setStation below).
local setStation: (r: Radio, station: number, nextSong: boolean?) -> ()
local function advance(r: Radio)
	local n = #Config.Radio[r.station].songs
	if r.nextGenre and r.index >= n and #Config.Radio > 1 then
		setStation(r, r.station % #Config.Radio + 1, true)
		return
	end
	r.index = r.index % n + 1
	play(r)
end

-- nextSong: the >> genre button (2026-10-24, user: "when player presses >> it gives the next song
-- in that genre instead of circling around to the same one"): a station visited before plays
-- the song AFTER the one heard there last (wrapping after its last song); a first visit plays
-- its first song. Without nextSong (power on, carry-over) the station resumes on its last song.
function setStation(r: Radio, station: number, nextSong: boolean?)
	if station == 0 or not Config.Radio[station] then
		r.sound:Stop()
		r.car:SetAttribute("RadioOn", false)
		r.car:SetAttribute("RadioSong", nil)
		return
	end
	r.station = station
	local n = #Config.Radio[station].songs
	local last = r.memory[station]
	if nextSong and last then
		r.index = last % n + 1
	else
		r.index = math.clamp(last or 1, 1, n)
	end
	play(r)
end

-- Gives a car a radio; station 0 means off.
function RadioService:attach(car: Model, station: number?)
	if radios[car] then
		return
	end
	local holder = car.PrimaryPart or car:FindFirstChildWhichIsA("BasePart")
	if not holder then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = "Music"
	sound.Looped = false
	sound.Volume = Config.RadioVolume
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 14
	sound.RollOffMaxDistance = 110
	sound.Parent = holder
	local r: Radio = {
		car = car,
		sound = sound,
		station = 2,
		index = 1,
		memory = {},
		orders = ordersOf(car:GetAttribute("Owner")),
		startedAt = 0,
		quietAt = nil,
		conn = nil,
	}
	r.conn = sound.Ended:Connect(function()
		-- the next song a frame later: started inside Ended, Roblox finishes ending the old song
		-- after the handler and switches the new one off, loaded but silent with the radio still
		-- on (2026-10-25, measured on a server; the radio went quiet after every song that played
		-- to its end, only the arrows moved it on)
		task.delay(0, function()
			-- (SKYDIVE 2 2026-11-23: r.car, not the car it was made in: a radio that went with a skydiver has a stand-in there)
			if radios[r.car] == r and r.car:GetAttribute("RadioOn") == true and not sound.IsPlaying then
				advance(r)
			end
		end)
	end)
	radios[car] = r
	car:SetAttribute("RadioOn", false)
	car.Destroying:Connect(function()
		self:detach(car)
	end)
	if station and station > 0 then
		setStation(r, station)
	end
end

function RadioService:detach(car: Model)
	local r = radios[car]
	if not r then
		return
	end
	radios[car] = nil
	if r.conn then
		r.conn:Disconnect()
	end
	local owner = car:GetAttribute("Owner")
	if type(owner) == "number" and Players:GetPlayerByUserId(owner) then
		carryOn[owner] = if car:GetAttribute("RadioOn") == true
			then { station = r.station, index = r.index, at = r.sound.TimePosition, nextGenre = r.nextGenre }
			else nil
	end
	r.sound:Stop()
end

-- SKYDIVE 2 2026-11-23 (contract V2, the user: "music raido should follow"): THE RADIO GOES WITH A SKYDIVER. It used to stop because
-- the song is a Sound in the car's chassis and a bail-out takes the car away. RadioService:carry(player) (SkydiveService
-- calls it at the bail, before the car goes): if that player's car radio is on, its Sound moves into the character's
-- root part (still positional for everyone near; attribute Radio = it stays in the radio volume group, Carried = the
-- owner's RadioController plays its 2D copy from it) and the radio lives on under a stand-in for the car (a Model that
-- only holds the attributes), so songs still follow one another and the watchdog still guards it. The player's next car
-- (onCar: the islet's, the put-back's) takes it back: same station, song and second (carryOn). RadioService:uncarry
-- (player) ends it without a car (the dive was dropped). Nothing is carried when the radio is off; no new sound.
local carried: { [number]: Radio } = {}

local ownCar: (player: Player) -> Radio?

function RadioService:carry(player: Player): boolean
	local r = ownCar(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not r or r.car:GetAttribute("RadioOn") ~= true or not root or not root:IsA("BasePart") or carried[player.UserId] then
		return false
	end
	local holder = Instance.new("Model")
	holder.Name = "RadioCarry"
	for _, name in { "Owner", "RadioOn", "RadioStation", "RadioSong", "RadioNext" } do
		holder:SetAttribute(name, r.car:GetAttribute(name))
	end
	radios[r.car] = nil -- (the car's Destroying -> detach then finds nothing: no carryOn row, no Stop)
	r.car = holder
	radios[holder] = r
	carried[player.UserId] = r
	r.sound:SetAttribute("Radio", true)
	r.sound:SetAttribute("Carried", true)
	r.sound.Parent = root
	return true
end

function RadioService:uncarry(player: Player, keep: boolean?)
	local r = carried[player.UserId]
	if not r then
		return
	end
	carried[player.UserId] = nil
	radios[r.car] = nil
	if r.conn then
		r.conn:Disconnect()
	end
	if keep ~= false and r.car:GetAttribute("RadioOn") == true and Players:GetPlayerByUserId(player.UserId) then
		carryOn[player.UserId] = { station = r.station, index = r.index, at = r.sound.TimePosition, nextGenre = r.nextGenre }
	end
	pcall(function()
		r.sound:Stop()
		r.sound:Destroy()
	end)
	r.car:Destroy()
end

-- SKYDIVE 3 2026-11-26 (contract V3): THE ISLET'S CAR IS PUT DOWN AS THE DIVE STARTS and waits there for the player, so a
-- car spawns while the radio is still with the diver. While the player is in the skydive (attribute Skydive "Fall" /
-- "Canopy", SkyIntro or SkyCar set) a new car does NOT take the carried radio (onCar: skyHolds); SkydiveService hands it
-- back with RadioService:handBack(player, car) when they are in their car again or the dive is over in any other way.
local function skyHolds(player: Player): boolean
	local d = player:GetAttribute("Skydive")
	return d == "Fall" or d == "Canopy" or player:GetAttribute("SkyIntro") ~= nil or player:GetAttribute("SkyCar") ~= nil
end
-- (the part of onCar that puts what the last car was playing into this one: same station, song and second)
local function applyKeep(player: Player, car: Model)
	local keep = carryOn[player.UserId]
	local r = radios[car]
	if r then
		r.orders = ordersOf(player.UserId) -- this visit's song order, whatever car they're in
	end
	if keep and r and Config.Radio[keep.station] then
		r.memory[keep.station] = keep.index
		r.nextGenre = keep.nextGenre
		setStation(r, keep.station)
		if keep.at and keep.at > 0 then
			r.sound.TimePosition = keep.at
		end
	end
end
function RadioService:handBack(player: Player, car: Model?)
	if not carried[player.UserId] then
		return
	end
	self:uncarry(player) -- (keeps what was playing in carryOn)
	if car and car.Parent and radios[car] then
		applyKeep(player, car)
	end
end

function ownCar(player: Player): Radio?
	for car, r in radios do
		if car.Parent and car:GetAttribute("Owner") == player.UserId then
			return r
		end
	end
	return nil
end

local function remember(player: Player, station: number)
	local profile = DataService:get(player)
	if profile then
		profile.settings.radioStation = station
	end
end

function RadioService:Init()
	Net.on("RadioStation", function(player, station)
		local r = ownCar(player)
		station = math.floor(station)
		if not r or station < 0 or station > #Config.Radio then
			return
		end
		setStation(r, station, true)
		remember(player, station)
	end)
	Net.on("RadioSkip", function(player)
		local r = ownCar(player)
		if r and r.car:GetAttribute("RadioOn") == true then
			advance(r)
		end
	end)
	Net.on("RadioSong", function(player, dir)
		local r = ownCar(player)
		if not r or r.car:GetAttribute("RadioOn") ~= true then
			return
		end
		local n = #Config.Radio[r.station].songs
		r.index = (r.index - 1 + (if dir < 0 then -1 else 1)) % n + 1
		play(r)
	end)
	-- (padKey: true when a controller's radio key sent it: RadioPanel.togglePower)
	Net.on("RadioPower", function(player, on, padKey)
		local r = ownCar(player)
		if not r then
			return
		end
		if on then
			if r.car:GetAttribute("RadioOn") == true then
				return -- already playing: keep the station and song
			end
			local last = heard[player.UserId]
			if padKey == true and last and Config.Radio[last.station] then
				-- a controller's radio key turning it back on: the song after the one heard last (user:
				-- "turning off and on radio using button on console should play a different song");
				-- after a station's last song the next station, as when a song ends
				r.nextGenre = true
				r.station, r.index = last.station, last.index
				advance(r)
			else
				-- on from off: always Late Night, its FIRST song (user: "make radio always start on late
				-- night when opening unless it was already on"; 10-24: "keep the radio start always on
				-- that first song since its really good with the poliece chase")
				r.memory[LATE_NIGHT] = 1
				r.nextGenre = padKey == true
				setStation(r, LATE_NIGHT)
			end
			remember(player, r.station)
		else
			r.nextGenre = nil
			setStation(r, 0)
			carryOn[player.UserId] = nil
		end
	end)
end

function RadioService:Start()
	-- Attach to every player's car as VehicleService spawns it (drive agent's module).
	local ok, VehicleService = pcall(require, script.Parent:FindFirstChild("VehicleService") :: any)
	local function onCar(player: Player, car: Model)
		-- SKYDIVE 2 2026-11-23: a radio that went with this player on a skydive comes back into the new car (carryOn, below)
		local holding = carried[player.UserId] ~= nil and skyHolds(player) -- SKYDIVE 3 2026-11-26: the islet's car waits off
		if carried[player.UserId] and not holding then
			self:uncarry(player)
		end
		-- the radio starts off (user: "dont make the car default play music"), unless it was
		-- playing in this player's previous car: then the same station / song / position
		self:attach(car, 0)
		if holding then -- SKYDIVE 3 2026-11-26: the song stays with the diver (handBack brings it here later)
			local r = radios[car]
			if r then
				r.orders = ordersOf(player.UserId)
			end
			return
		end
		applyKeep(player, car) -- SKYDIVE 3 2026-11-26: (the same lines as before, now a function handBack shares)
	end
	Players.PlayerRemoving:Connect(function(player)
		self:uncarry(player, false) -- (SKYDIVE 2 2026-11-23)
		carryOn[player.UserId] = nil -- a new session starts with the radio off
		orders[player.UserId] = nil -- and with new song orders
		heard[player.UserId] = nil -- (its first power on is Game Over Restart again)
	end)
	-- the never-silent watchdog: a radio that is on but stuck moves on: its song still not loaded
	-- LOAD_WAIT s after it started, or loaded and not playing. It has to look stuck for 1.5 s, so a
	-- song that has just ended (Ended's next song on the way) isn't skipped twice.
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for car, r in radios do
				local s = r.sound
				local stuck = car:GetAttribute("RadioOn") == true
					and ((not s.IsLoaded and now - r.startedAt > LOAD_WAIT) or (s.IsLoaded and not s.IsPlaying))
				if not stuck then
					r.quietAt = nil
				elseif not r.quietAt then
					r.quietAt = now
				elseif now - r.quietAt >= 1.5 then
					warn("[RadioService] skipping a song that won't play:", s.SoundId, "loaded", s.IsLoaded)
					advance(r)
				end
			end
		end
	end)
	if ok and type(VehicleService) == "table" and VehicleService.CarSpawned then
		VehicleService.CarSpawned:Connect(onCar)
	else
		-- Fallback: watch workspace.Cars for player cars.
		local cars = workspace:WaitForChild("Cars", 30)
		if cars then
			cars.ChildAdded:Connect(function(car)
				task.wait(0.2)
				local owner = car:GetAttribute("Owner")
				local player = type(owner) == "number" and Players:GetPlayerByUserId(owner) or nil
				if player and car:IsA("Model") then
					onCar(player, car)
				end
			end)
		end
	end
end

return RadioService
